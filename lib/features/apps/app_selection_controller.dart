import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/data/repositories/app_labels_repository.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the user stands with the apps Sage counts.
enum AppsStatus {
  /// Not checked yet (app start).
  unknown,

  /// No Apple picker on this device (Windows, Android, Simulator, tests). Nothing to remind.
  unavailable,

  /// Apps picked and named. Nothing to do.
  ready,

  /// No apps picked on this phone yet: skipped in onboarding, new phone or reinstall.
  needsSetup,

  /// Apps picked, but some still need a name (e.g. old demo data).
  needsNames,

  /// Screen Time access was turned off after apps were picked. Sage can't count or limit.
  accessOff,

  /// Access is back on, but Apple voided the old picks: pick again (old names are offered as chips).
  repick,
}

/// What happened when the user tried to pick apps.
enum AppPickOutcome {
  /// Saved: [AppPickResult.summary] is set.
  saved,

  /// The user closed the sheet without saving. Nothing changed.
  cancelled,

  /// Screen Time access is missing: ask for it, then try again.
  needsPermission,

  /// This device can't do it (Simulator, App Group missing, not iOS).
  unavailable,

  /// Anything else (timeout, unexpected answer). Trying again is safe.
  failed,
}

@immutable
class AppPickResult {
  const AppPickResult(this.outcome, [this.summary]);
  final AppPickOutcome outcome;
  final AppSelectionSummary? summary;
}

// ── Pure rules (unit-tested) ─────────────────────────────────────────────────

/// The status from the facts. [repickRequired] is remembered once access was seen off.
AppsStatus computeAppsStatus({
  required bool available,
  required NativeAuthStatus? access,
  required AppSelectionSummary? summary,
  required bool repickRequired,
}) {
  if (!available || access == NativeAuthStatus.unsupported) {
    return AppsStatus.unavailable;
  }
  if (access == null || access == NativeAuthStatus.unknown) {
    return AppsStatus.unknown;
  }
  final noApps = summary == null || summary.isEmpty;
  if (access != NativeAuthStatus.approved) {
    return !noApps || repickRequired
        ? AppsStatus.accessOff
        : AppsStatus.needsSetup;
  }
  if (repickRequired) return AppsStatus.repick;
  if (summary == null || summary.isEmpty) return AppsStatus.needsSetup;
  if (!summary.isComplete) return AppsStatus.needsNames;
  return AppsStatus.ready;
}

/// True only for a clear "no": denied, or not asked (after a reset). Unknown / unsupported are not "off".
bool isAccessOff(NativeAuthStatus? access) =>
    access == NativeAuthStatus.denied ||
    access == NativeAuthStatus.notDetermined;

/// How long the reminder stays away after the user closes it: 1 h, 3 h, 12 h, then once a day.
Duration appsSnoozeAfterDismiss(int dismissCount) {
  const ladder = <Duration>[
    Duration(hours: 1),
    Duration(hours: 3),
    Duration(hours: 12),
    Duration(hours: 24),
  ];
  return ladder[dismissCount.clamp(0, ladder.length - 1)];
}

/// After "I'll do it later" in onboarding, the first reminder comes this much later.
const Duration kAppsFirstReminderDelay = Duration(hours: 1);

/// Whether the top reminder card should show now.
bool shouldShowAppsReminder({
  required AppsStatus status,
  required DateTime now,
  required DateTime? snoozeUntil,
}) {
  switch (status) {
    case AppsStatus.needsSetup:
    case AppsStatus.needsNames:
    case AppsStatus.accessOff:
    case AppsStatus.repick:
      return snoozeUntil == null || !now.isBefore(snoozeUntil);
    case AppsStatus.unknown:
    case AppsStatus.unavailable:
    case AppsStatus.ready:
      return false;
  }
}

/// A normalized account key (the sign-in email), so picks never leak between accounts on one phone.
String appsOwnerKey(String email) => email.trim().toLowerCase();

// ── Small saved state (this phone only) ──────────────────────────────────────

@immutable
class AppsLocalState {
  const AppsLocalState({
    this.owner,
    this.repickRequired = false,
    this.snoozeUntil,
    this.dismissCount = 0,
    this.pendingPush = false,
  });

  /// The account the saved picks belong to.
  final String? owner;

  /// Screen Time access was seen off while apps were saved: Apple voided them, pick again.
  final bool repickRequired;
  final DateTime? snoozeUntil;
  final int dismissCount;

  /// Names changed on this phone but could not be sent to the server yet (offline).
  final bool pendingPush;

  AppsLocalState copyWith({
    String? owner,
    bool? repickRequired,
    DateTime? snoozeUntil,
    bool clearSnooze = false,
    int? dismissCount,
    bool? pendingPush,
  }) =>
      AppsLocalState(
        owner: owner ?? this.owner,
        repickRequired: repickRequired ?? this.repickRequired,
        snoozeUntil: clearSnooze ? null : (snoozeUntil ?? this.snoozeUntil),
        dismissCount: dismissCount ?? this.dismissCount,
        pendingPush: pendingPush ?? this.pendingPush,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'owner': owner,
        'repickRequired': repickRequired,
        'snoozeUntil': snoozeUntil?.millisecondsSinceEpoch,
        'dismissCount': dismissCount,
        'pendingPush': pendingPush,
      };

  /// Damaged data never crashes: it falls back to defaults.
  factory AppsLocalState.fromJson(Object? raw) {
    if (raw is! Map) return const AppsLocalState();
    final snooze = raw['snoozeUntil'];
    final dismiss = raw['dismissCount'];
    final owner = raw['owner'];
    return AppsLocalState(
      owner: owner is String && owner.isNotEmpty ? owner : null,
      repickRequired: raw['repickRequired'] == true,
      snoozeUntil: snooze is int && snooze > 0
          ? DateTime.fromMillisecondsSinceEpoch(snooze)
          : null,
      dismissCount:
          dismiss is int && dismiss >= 0 && dismiss < 1000 ? dismiss : 0,
      pendingPush: raw['pendingPush'] == true,
    );
  }
}

/// Where [AppsLocalState] is kept. SharedPreferences in the app; replaceable in tests.
abstract class AppsStateStore {
  Future<AppsLocalState> load();
  Future<void> save(AppsLocalState state);
  Future<void> clear();
}

class PrefsAppsStateStore implements AppsStateStore {
  static const _key = 'sage_apps_v1';

  @override
  Future<AppsLocalState> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      return raw == null
          ? const AppsLocalState()
          : AppsLocalState.fromJson(jsonDecode(raw));
    } catch (_) {
      return const AppsLocalState();
    }
  }

  @override
  Future<void> save(AppsLocalState state) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode(state.toJson()));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(_key);
    } catch (_) {}
  }
}

// ── Controller ───────────────────────────────────────────────────────────────

/// Owns everything about the apps Sage counts:
/// - checks on every app open whether the picks are still usable (Screen Time access on/off);
/// - after access was off, asks the user to pick again (Apple voids the old picks);
/// - reminds a user who skipped setup, with a top card that comes back later if closed;
/// - keeps the names in sync with the server (they survive a reinstall and a new phone);
/// - clears this phone's picks on sign-out or when another account signs in.
/// Never throws to the UI.
class AppSelectionController extends GetxController
    with WidgetsBindingObserver {
  AppSelectionController({
    ScreenTimeRepository? screenTime,
    AppLabelsRepository? remote,
    AppsStateStore? store,
    UserController? user,
    DateTime Function()? clock,
    this.accessRecheckDelay = const Duration(milliseconds: 1500),
  })  : _st = screenTime ?? Get.find<ScreenTimeRepository>(),
        _remote = remote ?? Get.find<AppLabelsRepository>(),
        _store = store ?? PrefsAppsStateStore(),
        _user = user ?? Get.find<UserController>(),
        _clock = clock ?? DateTime.now;

  final ScreenTimeRepository _st;
  final AppLabelsRepository _remote;
  final AppsStateStore _store;
  final UserController _user;
  final DateTime Function() _clock;

  /// A "Screen Time is off" reading is checked again after this delay before anything is marked,
  /// because iOS can report a wrong status for a moment right after launch.
  final Duration accessRecheckDelay;

  final status = AppsStatus.unknown.obs;
  final summary = Rxn<AppSelectionSummary>();
  final access = Rxn<NativeAuthStatus>();
  final local = const AppsLocalState().obs;

  /// True while the sheet or Apple's permission prompt is open.
  final busy = false.obs;

  /// Changes when time passes a snooze end, so the reminder re-checks itself.
  final _tick = 0.obs;

  bool _loaded = false;
  Future<void>? _refreshing;
  Future<void>? _syncing;
  Timer? _snoozeTimer;

  bool get isNative => _st.isNative;

  /// Names used before: this phone's current names plus the names saved on the server.
  List<String> get knownNames => AppLabelRules.cleanList(<Object?>[
        ...?summary.value?.namedLabels,
        ..._user.profile.value.appLabels,
      ]);

  /// Whether the top reminder card should show right now.
  bool get reminderVisible {
    _tick.value; // registers the dependency for Obx
    return shouldShowAppsReminder(
        status: status.value,
        now: _clock(),
        snoozeUntil: local.value.snoozeUntil);
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_ensureLoaded().then((_) => recheck()));
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _snoozeTimer?.cancel();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Every time the app comes back: access may have been changed in iPhone Settings.
    if (state == AppLifecycleState.resumed && !busy.value) unawaited(recheck());
  }

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    local.value = await _store.load();
    _loaded = true;
    _armSnoozeTimer();
  }

  Future<void> _setLocal(AppsLocalState next) async {
    local.value = next;
    _armSnoozeTimer();
    await _store.save(next);
  }

  void _armSnoozeTimer() {
    _snoozeTimer?.cancel();
    final until = local.value.snoozeUntil;
    if (until == null) return;
    final wait = until.difference(_clock());
    if (wait.isNegative) return;
    _snoozeTimer =
        Timer(wait + const Duration(seconds: 1), () => _tick.value++);
  }

  // ── Checking ───────────────────────────────────────────────────────────────

  /// Re-reads the saved picks and Screen Time access, and updates [status]. Safe to call often.
  Future<void> recheck() =>
      _refreshing ??= _recheck().whenComplete(() => _refreshing = null);

  Future<void> _recheck() async {
    await _ensureLoaded();
    if (!_st.isNative) {
      status.value = AppsStatus.unavailable;
      return;
    }
    final saved = await _readSummary();
    summary.value = saved;
    var auth = await _readAccess();

    final hasApps = saved != null && !saved.isEmpty;
    final looksOff = isAccessOff(auth);
    if (looksOff && hasApps && !local.value.repickRequired) {
      // Confirm before marking: never act on a single, possibly stale reading.
      await Future<void>.delayed(accessRecheckDelay);
      auth = await _readAccess();
      if (isAccessOff(auth)) {
        // Apple voids saved picks when access is turned off. Nothing is deleted here: the names stay
        // (as chips), and the old picks are only replaced when the user saves new ones.
        await _setLocal(local.value.copyWith(
            repickRequired: true, clearSnooze: true, dismissCount: 0));
      }
    }
    access.value = auth;
    _updateStatus();
    if (local.value.pendingPush) unawaited(_pushNames());
  }

  void _updateStatus() {
    final next = computeAppsStatus(
      available: _st.isNative,
      access: access.value,
      summary: summary.value,
      repickRequired: local.value.repickRequired,
    );
    if (next == AppsStatus.ready &&
        (local.value.dismissCount != 0 || local.value.snoozeUntil != null)) {
      unawaited(
          _setLocal(local.value.copyWith(clearSnooze: true, dismissCount: 0)));
    }
    status.value = next;
  }

  Future<AppSelectionSummary?> _readSummary() async {
    try {
      return await _st.getAppSelection();
    } catch (_) {
      return null;
    }
  }

  Future<NativeAuthStatus?> _readAccess() async {
    try {
      return await _st.getAuthorizationStatus();
    } catch (_) {
      return null;
    }
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  /// Opens the native sheet. On save: names go to the profile and the server, reminders stop.
  Future<AppPickResult> pick(AppSetupMode mode) async {
    if (busy.value) return const AppPickResult(AppPickOutcome.cancelled);
    busy.value = true;
    try {
      await _ensureLoaded();
      final repick = local.value.repickRequired;
      final result = await _st.presentAppSetup(
        mode: repick ? AppSetupMode.repick : mode,
        theme: T,
        knownNames: knownNames,
        fresh: repick,
      );
      if (result == null) return const AppPickResult(AppPickOutcome.cancelled);
      await _onSaved(result);
      return AppPickResult(AppPickOutcome.saved, result);
    } on NativeException catch (e) {
      final outcome = _outcomeFor(e.code);
      if (outcome == AppPickOutcome.needsPermission) unawaited(recheck());
      return AppPickResult(outcome);
    } catch (_) {
      return const AppPickResult(AppPickOutcome.failed);
    } finally {
      busy.value = false;
    }
  }

  Future<void> _onSaved(AppSelectionSummary result) async {
    summary.value = result;
    access.value =
        NativeAuthStatus.approved; // saving is only possible with access on
    _user.up((p) => p.copyWith(
          appLabels: result.namedLabels,
          struggleApps: result.starredLabels,
          workApps: const <String>[],
        ));
    await _setLocal(local.value.copyWith(
        repickRequired: false,
        clearSnooze: true,
        dismissCount: 0,
        pendingPush: true));
    _updateStatus();
    await _pushNames();
  }

  /// Asks for Screen Time access (Apple's sheet). True only when approved. Never throws.
  Future<bool> requestAccess() async {
    if (busy.value) return false;
    busy.value = true;
    try {
      var auth = await _readAccess();
      if (auth != NativeAuthStatus.approved) {
        try {
          auth = await _st.requestAuthorization();
        } catch (_) {
          auth = null;
        }
      }
      return auth == NativeAuthStatus.approved;
    } finally {
      busy.value = false;
      await recheck();
    }
  }

  /// Opens SAGE's page in the iPhone Settings app. Never throws.
  Future<void> openSystemSettings() async {
    try {
      await _st.openSystemSettings();
    } catch (_) {}
  }

  /// "I'll do it later" in onboarding: the first reminder comes an hour later.
  Future<void> markSkipped() async {
    await _ensureLoaded();
    await _setLocal(local.value.copyWith(
        snoozeUntil: _clock().add(kAppsFirstReminderDelay), dismissCount: 0));
  }

  /// The user closed the reminder: it comes back later (1 h, 3 h, 12 h, then daily).
  Future<void> dismissReminder() async {
    await _ensureLoaded();
    final count = local.value.dismissCount;
    await _setLocal(local.value.copyWith(
      snoozeUntil: _clock().add(appsSnoozeAfterDismiss(count)),
      dismissCount: count + 1,
    ));
  }

  // ── Accounts and server ────────────────────────────────────────────────────

  /// After sign-in or app start with a saved session. If this phone's picks belong to another account,
  /// they are cleared first. Then the names are synced with the server.
  Future<void> onSignedIn(String email) async {
    await _ensureLoaded();
    final owner = appsOwnerKey(email);
    if (owner.isEmpty) return;
    final previous = local.value.owner;
    if (previous != null && previous != owner) {
      await _clearThisPhone();
    }
    if (local.value.owner != owner) {
      await _setLocal(local.value.copyWith(owner: owner));
    }
    await recheck();
    await syncWithServer();
  }

  /// Sign-out: this phone's picks and reminders are removed. The names stay on the server
  /// (they come back when the same account signs in again).
  Future<void> onSignedOut() async {
    await _ensureLoaded();
    await _clearThisPhone();
    status.value = _st.isNative ? AppsStatus.unknown : AppsStatus.unavailable;
  }

  Future<void> _clearThisPhone() async {
    try {
      await _st.clearAppSelection();
    } catch (_) {
      /* nothing saved, or the App Group is missing: nothing to clear */
    }
    summary.value = null;
    await _store.clear();
    local.value = const AppsLocalState();
    _armSnoozeTimer();
  }

  /// Brings phone and server together:
  /// - this phone has complete picks → the phone is right; the server is updated if different
  ///   (this is also how removed apps disappear from the server);
  /// - no picks on this phone (new phone, reinstall, access was off) → the server's names are kept
  ///   as "used before" chips for picking again.
  Future<void> syncWithServer() =>
      _syncing ??= _sync().whenComplete(() => _syncing = null);

  Future<void> _sync() async {
    if (!_st.isNative) return;
    final RemoteAppLabels remote;
    try {
      remote = await _remote.fetch();
    } catch (_) {
      return; // offline: tried again on the next sign-in or save
    }
    final mine = summary.value;
    if (mine != null && mine.isComplete && !local.value.repickRequired) {
      final phone = RemoteAppLabels.clean(mine.namedLabels, mine.starredLabels);
      if (!phone.sameAs(remote) || local.value.pendingPush) {
        await _pushNames();
      }
      return;
    }
    if (!remote.isEmpty) {
      _user.up((p) => p.copyWith(appLabels: remote.labels));
    }
  }

  Future<void> _pushNames() async {
    final mine = summary.value;
    if (mine == null || !mine.isComplete) return;
    try {
      await _remote
          .save(RemoteAppLabels.clean(mine.namedLabels, mine.starredLabels));
      if (local.value.pendingPush) {
        await _setLocal(local.value.copyWith(pendingPush: false));
      }
    } catch (_) {
      if (!local.value.pendingPush) {
        await _setLocal(local.value.copyWith(pendingPush: true));
      }
    }
  }

  static AppPickOutcome _outcomeFor(NativeErrorCode code) {
    switch (code) {
      case NativeErrorCode.notAuthorized:
        return AppPickOutcome.needsPermission;
      case NativeErrorCode.unsupportedEnvironment:
      case NativeErrorCode.unsupportedOs:
      case NativeErrorCode.unavailable:
      case NativeErrorCode.notImplemented:
        return AppPickOutcome.unavailable;
      case NativeErrorCode.invalidArgument:
      case NativeErrorCode.internal:
      case NativeErrorCode.timeout:
      case NativeErrorCode.invalidResponse:
      case NativeErrorCode.streamFailure:
      case NativeErrorCode.unknown:
        return AppPickOutcome.failed;
    }
  }
}

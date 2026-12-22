import 'dart:async';
import 'dart:convert';
import 'package:get/get.dart';
import 'package:sage/core/network/api_client.dart';
import 'package:sage/data/models/user_profile.dart';
import 'package:sage/data/repositories/onboarding_repository.dart';
import 'package:sage/data/repositories/profile_repository.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// App-wide user state. The phone keeps a local copy (fast start), but the server is the
/// source of truth for the onboarding answers and the "onboarding finished" flag.
class UserController extends GetxController {
  final OnboardingRepository _local = Get.find<OnboardingRepository>();
  final ProfileRepository _remote = Get.find<ProfileRepository>();

  final profile = const UserProfile().obs;
  final onboarded = false.obs;
  final themeKey = 'sage'.obs;

  /// Has the user agreed to share their messages and setup answers with the AI provider?
  final aiConsent = false.obs;

  bool _hydrated = false;
  bool _remoteLoaded = false;
  final Completer<void> _hydratedDone = Completer<void>();
  Future<bool>? _loadingRemote;
  Timer? _syncTimer;
  String _lastSynced = '';

  @override
  void onInit() {
    super.onInit();
    everAll([profile, onboarded, themeKey], (_) {
      if (_hydrated) {
        _local.saveState(PersistedState(
            user: profile.value,
            onboarded: onboarded.value,
            themeKey: themeKey.value));
      }
    });
    ever(profile, (_) => _scheduleSync());
  }

  @override
  void onClose() {
    _syncTimer?.cancel();
    super.onClose();
  }

  // ── local cache ────────────────────────────────────────────────────────────
  Future<void> hydrate() async {
    try {
      final s = await _local.loadState();
      if (s != null) {
        profile.value = s.user;
        onboarded.value = s.onboarded;
        if (SageColors.all.containsKey(s.themeKey) &&
            s.themeKey != themeKey.value) {
          SageColors.current = SageColors.all[s.themeKey]!;
          themeKey.value = s.themeKey;
          Get.forceAppUpdate();
        }
      }
    } finally {
      _hydrated = true;
      if (!_hydratedDone.isCompleted) _hydratedDone.complete();
    }
  }

  // ── server sync ────────────────────────────────────────────────────────────
  String _sig(UserProfile p) => jsonEncode([
        p.name,
        p.age,
        p.avgHours,
        p.limitHours,
        p.puck,
        p.workApps,
        p.struggleApps
      ]);

  /// Loads the account's saved setup. Returns false when the server could not be reached.
  Future<bool> loadRemote({Duration timeout = const Duration(seconds: 8)}) {
    return _loadingRemote ??=
        _loadRemote(timeout).whenComplete(() => _loadingRemote = null);
  }

  Future<bool> _loadRemote(Duration timeout) async {
    try {
      await _hydratedDone.future
          .timeout(const Duration(seconds: 3), onTimeout: () {});
      final r = await _remote.fetch().timeout(timeout);
      aiConsent.value = r.aiConsent;
      if (r.onboarded) {
        // Finished before (on any phone): restore the answers and never show onboarding again.
        final p = r.profile;
        profile.value = profile.value.copyWith(
          name: p.name.isNotEmpty ? p.name : null,
          age: p.age,
          avgHours: p.avgHours,
          limitHours: p.limitHours,
          puck: p.puck,
          workApps: p.workApps,
          struggleApps: p.struggleApps,
          perm: true,
        );
        onboarded.value = true;
        _lastSynced = _sig(profile.value);
        _remoteLoaded = true;
      } else if (onboarded.value) {
        // Finished on this phone before accounts were synced: upload it once.
        await _remote.save(profile.value, complete: true);
        _lastSynced = _sig(profile.value);
        _remoteLoaded = true;
      } else {
        if (profile.value.name.isEmpty && r.profile.name.isNotEmpty) {
          profile.value = profile.value.copyWith(name: r.profile.name);
        }
        _remoteLoaded = true;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Why the last [completeOnboardingRemote] failed (the server's own message), or null.
  /// Shown only in test builds, so a server problem is never hidden behind "check your connection".
  String? lastSaveError;

  /// Saves the finished onboarding to the server. Returns false if it could not be saved.
  Future<bool> completeOnboardingRemote() async {
    lastSaveError = null;
    try {
      await _remote.save(profile.value, complete: true);
      onboarded.value = true;
      _remoteLoaded = true;
      _lastSynced = _sig(profile.value);
      return true;
    } on ApiException catch (e) {
      lastSaveError = e.isNetwork
          ? 'network: ${e.message}'
          : 'server ${e.status ?? '?'}${e.code == null ? '' : ' (${e.code})'}: ${e.message}';
      return false;
    } catch (e) {
      lastSaveError = e.runtimeType.toString();
      return false;
    }
  }

  void _scheduleSync() {
    if (!_hydrated || !_remoteLoaded || !onboarded.value) return;
    if (_sig(profile.value) == _lastSynced) return;
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(seconds: 2), _pushNow);
  }

  Future<void> _pushNow() async {
    final snap = profile.value;
    final sig = _sig(snap);
    if (sig == _lastSynced) return;
    try {
      await _remote.save(snap, complete: true);
      _lastSynced = sig;
    } catch (_) {/* tried again on the next change or the next launch */}
  }

  // ── public helpers ─────────────────────────────────────────────────────────
  /// Equivalent of the React `up({...})` patch.
  void up(UserProfile Function(UserProfile p) change) =>
      profile.value = change(profile.value);

  void setTheme(String key) {
    final t = SageColors.all[key];
    if (t == null) return;
    SageColors.current = t;
    themeKey.value = key;
    Get.forceAppUpdate();
  }

  /// Sign-out: clears this phone's copy. The server keeps the account's answers.
  Future<void> resetAll() async {
    _syncTimer?.cancel();
    _hydrated = false;
    _remoteLoaded = false;
    _lastSynced = '';
    aiConsent.value = false;
    await _local.clearState();
    profile.value = const UserProfile();
    onboarded.value = false;
    _hydrated = true;
  }
}

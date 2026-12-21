import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/data/models/user_profile.dart';
import 'package:sage/data/repositories/app_labels_repository.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/data/repositories/onboarding_repository.dart';
import 'package:sage/data/repositories/profile_repository.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

AppSelectionSummary _sel(List<String> labels,
        {List<String> starred = const []}) =>
    AppSelectionSummary.tryParse(<String, Object?>{
      'schema': 1,
      'apps': labels.length,
      'categories': 0,
      'sites': 0,
      'items': [
        for (final l in labels)
          <String, Object?>{
            'kind': 'app',
            'label': l,
            'starred': starred.contains(l)
          },
      ],
    })!;

/// A native layer whose answers the test controls.
class _Native implements ScreenTimeRepository {
  NativeAuthStatus status = NativeAuthStatus.approved;

  /// Statuses returned one after another before falling back to [status] (to test re-checks).
  final List<NativeAuthStatus> nextStatuses = [];
  AppSelectionSummary? saved;
  AppSelectionSummary? pickResult;
  NativeException? pickError;
  NativeAuthStatus requestResult = NativeAuthStatus.approved;
  final picks = <({AppSetupMode mode, List<String> known, bool fresh})>[];
  int clears = 0;

  @override
  bool get isNative => true;

  @override
  Future<NativeAuthStatus> getAuthorizationStatus() async =>
      nextStatuses.isNotEmpty ? nextStatuses.removeAt(0) : status;

  @override
  Future<NativeAuthStatus> requestAuthorization() async {
    status = requestResult;
    return requestResult;
  }

  @override
  Future<AppSelectionSummary?> presentAppSetup({
    required AppSetupMode mode,
    required SageColors theme,
    List<String> knownNames = const <String>[],
    bool fresh = false,
  }) async {
    picks.add((mode: mode, known: knownNames, fresh: fresh));
    if (pickError != null) throw pickError!;
    if (pickResult != null) saved = pickResult;
    return pickResult;
  }

  @override
  Future<AppSelectionSummary?> getAppSelection() async => saved;

  @override
  Future<void> clearAppSelection() async {
    clears++;
    saved = null;
  }

  @override
  Future<bool> openSystemSettings() async => true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MemoryStore implements AppsStateStore {
  AppsLocalState value = const AppsLocalState();

  @override
  Future<AppsLocalState> load() async => value;

  @override
  Future<void> save(AppsLocalState state) async => value = state;

  @override
  Future<void> clear() async => value = const AppsLocalState();
}

class _NoRemoteProfile implements ProfileRepository {
  @override
  Future<RemoteProfile> fetch() async => const RemoteProfile(
      profile: UserProfile(), onboarded: false, aiConsent: false);

  @override
  Future<void> save(UserProfile p, {required bool complete}) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Native native;
  late FakeAppLabelsRepository remote;
  late _MemoryStore store;
  late UserController user;
  late DateTime now;

  AppSelectionController make() => AppSelectionController(
        screenTime: native,
        remote: remote,
        store: store,
        user: user,
        clock: () => now,
        accessRecheckDelay: Duration.zero,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    Get.reset();
    Get.put<OnboardingRepository>(OnboardingRepositoryImpl());
    Get.put<ProfileRepository>(_NoRemoteProfile());
    user = Get.put(UserController());
    native = _Native();
    remote = FakeAppLabelsRepository();
    store = _MemoryStore();
    now = DateTime(2026, 12, 21, 10);
  });

  tearDown(Get.reset);

  group('computeAppsStatus', () {
    final named = _sel(['TikTok', 'YouTube']);
    final half = _sel(['TikTok', '']);

    AppsStatus st(NativeAuthStatus? a, AppSelectionSummary? s,
            {bool repick = false, bool available = true}) =>
        computeAppsStatus(
            available: available,
            access: a,
            summary: s,
            repickRequired: repick);

    test('every case', () {
      expect(st(NativeAuthStatus.approved, named), AppsStatus.ready);
      expect(st(NativeAuthStatus.approved, half), AppsStatus.needsNames);
      expect(st(NativeAuthStatus.approved, null), AppsStatus.needsSetup);
      expect(st(NativeAuthStatus.notDetermined, null), AppsStatus.needsSetup);
      expect(st(NativeAuthStatus.denied, named), AppsStatus.accessOff);
      expect(st(NativeAuthStatus.denied, null, repick: true),
          AppsStatus.accessOff);
      expect(st(NativeAuthStatus.approved, named, repick: true),
          AppsStatus.repick);
      expect(st(NativeAuthStatus.unsupported, named), AppsStatus.unavailable);
      expect(st(null, named), AppsStatus.unknown);
      expect(st(NativeAuthStatus.unknown, named), AppsStatus.unknown);
      expect(st(NativeAuthStatus.approved, named, available: false),
          AppsStatus.unavailable);
    });
  });

  group('reminder timing', () {
    test('snooze ladder: 1 h, 3 h, 12 h, then daily', () {
      expect(appsSnoozeAfterDismiss(0), const Duration(hours: 1));
      expect(appsSnoozeAfterDismiss(1), const Duration(hours: 3));
      expect(appsSnoozeAfterDismiss(2), const Duration(hours: 12));
      expect(appsSnoozeAfterDismiss(3), const Duration(hours: 24));
      expect(appsSnoozeAfterDismiss(99), const Duration(hours: 24));
    });

    test('shows only for statuses that need the user, and not while snoozed',
        () {
      final t = DateTime(2026, 1, 1, 12);
      expect(
          shouldShowAppsReminder(
              status: AppsStatus.needsSetup, now: t, snoozeUntil: null),
          isTrue);
      expect(
          shouldShowAppsReminder(
              status: AppsStatus.ready, now: t, snoozeUntil: null),
          isFalse);
      expect(
          shouldShowAppsReminder(
              status: AppsStatus.unavailable, now: t, snoozeUntil: null),
          isFalse);
      expect(
          shouldShowAppsReminder(
              status: AppsStatus.accessOff,
              now: t,
              snoozeUntil: t.add(const Duration(minutes: 1))),
          isFalse);
      expect(
          shouldShowAppsReminder(
              status: AppsStatus.repick, now: t, snoozeUntil: t),
          isTrue);
    });

    test(
        'skipping in onboarding: reminder after 1 hour; closing it: 1 h, then 3 h',
        () async {
      native.status = NativeAuthStatus.notDetermined;
      final c = make();
      await c.markSkipped();
      await c.recheck();
      expect(c.status.value, AppsStatus.needsSetup);
      expect(c.reminderVisible, isFalse);
      now = now.add(const Duration(hours: 1));
      expect(c.reminderVisible, isTrue);
      await c.dismissReminder();
      expect(c.reminderVisible, isFalse);
      now = now.add(const Duration(hours: 1));
      expect(c.reminderVisible, isTrue);
      await c.dismissReminder();
      now = now.add(const Duration(hours: 2));
      expect(c.reminderVisible, isFalse, reason: 'second snooze is 3 hours');
    });

    test('the saved state survives damaged data', () {
      expect(AppsLocalState.fromJson('junk').repickRequired, isFalse);
      expect(
          AppsLocalState.fromJson(<String, Object?>{'dismissCount': -5})
              .dismissCount,
          0);
      final back = AppsLocalState.fromJson(const AppsLocalState(
              owner: 'a@b.c',
              repickRequired: true,
              dismissCount: 2,
              pendingPush: true)
          .toJson());
      expect(back.owner, 'a@b.c');
      expect(back.repickRequired, isTrue);
      expect(back.dismissCount, 2);
      expect(back.pendingPush, isTrue);
    });
  });

  group('Screen Time turned off and on again', () {
    test('a single "off" reading is checked again and ignored if it was wrong',
        () async {
      native.saved = _sel(['TikTok']);
      native.nextStatuses
          .addAll([NativeAuthStatus.denied, NativeAuthStatus.approved]);
      final c = make();
      await c.recheck();
      expect(c.local.value.repickRequired, isFalse);
      expect(c.status.value, AppsStatus.ready);
    });

    test(
        'confirmed off → access off; back on → pick again, fresh, with the old names',
        () async {
      native.saved = _sel(['TikTok', 'YouTube'], starred: ['TikTok']);
      native.status = NativeAuthStatus.denied;
      final c = make();
      await c.recheck();
      expect(c.status.value, AppsStatus.accessOff);
      expect(c.local.value.repickRequired, isTrue);
      expect(native.saved, isNotNull,
          reason: 'nothing is deleted until the user saves new picks');

      native.status = NativeAuthStatus.approved;
      await c.recheck();
      expect(c.status.value, AppsStatus.repick);

      native.pickResult = _sel(['TikTok', 'Instagram']);
      final r = await c.pick(AppSetupMode.settings);
      expect(r.outcome, AppPickOutcome.saved);
      expect(native.picks.single.mode, AppSetupMode.repick);
      expect(native.picks.single.fresh, isTrue);
      expect(native.picks.single.known,
          containsAll(<String>['TikTok', 'YouTube']));
      expect(c.status.value, AppsStatus.ready);
      expect(c.local.value.repickRequired, isFalse);
    });
  });

  group('saving and the server', () {
    test('a save updates the profile and the server, including removed apps',
        () async {
      final c = make();
      native.pickResult =
          _sel(['TikTok', 'YouTube', 'Reddit'], starred: ['YouTube']);
      await c.pick(AppSetupMode.onboarding);
      expect(user.profile.value.appLabels,
          <String>['TikTok', 'YouTube', 'Reddit']);
      expect(user.profile.value.struggleApps, <String>['YouTube']);
      expect(remote.value.labels, <String>['TikTok', 'YouTube', 'Reddit']);
      expect(remote.value.starred, <String>['YouTube']);

      native.pickResult = _sel(['TikTok']);
      await c.pick(AppSetupMode.settings);
      expect(remote.value.labels, <String>['TikTok'],
          reason: 'removed apps leave the server too');
      expect(remote.value.starred, isEmpty);
      expect(c.local.value.pendingPush, isFalse);
    });

    test('offline save is remembered and sent on the next check', () async {
      final c = make();
      remote.offline = true;
      native.pickResult = _sel(['TikTok', 'YouTube']);
      await c.pick(AppSetupMode.onboarding);
      expect(c.local.value.pendingPush, isTrue);
      expect(remote.saves, 0);

      remote.offline = false;
      await c.recheck();
      await pumpEventQueue();
      expect(remote.value.labels, <String>['TikTok', 'YouTube']);
      expect(c.local.value.pendingPush, isFalse);
    });

    test(
        'new phone / reinstall: server names become "used before" chips and setup is asked',
        () async {
      remote.value = RemoteAppLabels.clean(['TikTok', 'Instagram'], ['TikTok']);
      native.status = NativeAuthStatus.notDetermined;
      final c = make();
      await c.onSignedIn('Me@Example.com ');
      expect(c.status.value, AppsStatus.needsSetup);
      expect(c.knownNames, <String>['TikTok', 'Instagram']);
      expect(remote.saves, 0, reason: 'an empty phone never wipes the server');
    });

    test('this phone wins when its names differ from the server', () async {
      remote.value = RemoteAppLabels.clean(['Old'], const []);
      native.saved = _sel(['TikTok']);
      final c = make();
      await c.onSignedIn('me@example.com');
      expect(remote.value.labels, <String>['TikTok']);
    });

    test('incomplete picks (old demo data) are never sent', () async {
      native.saved = _sel(['TikTok', '']);
      final c = make();
      await c.onSignedIn('me@example.com');
      expect(c.status.value, AppsStatus.needsNames);
      expect(remote.saves, 0);
    });
  });

  group('accounts', () {
    test('sign-out clears this phone, not the server', () async {
      native.saved = _sel(['TikTok']);
      final c = make();
      await c.onSignedIn('a@example.com');
      await c.onSignedOut();
      expect(native.clears, 1);
      expect(native.saved, isNull);
      expect(c.summary.value, isNull);
      expect(store.value.owner, isNull);
      expect(remote.value.labels, <String>['TikTok']);
    });

    test(
        'another account on the same phone never sees the first account\'s picks',
        () async {
      native.saved = _sel(['TikTok']);
      final c = make();
      await c.onSignedIn('a@example.com');
      await c.onSignedIn(
          'A@Example.com'); // same account, other spelling: nothing cleared
      expect(native.clears, 0);
      await c.onSignedIn('b@example.com');
      expect(native.clears, 1);
      expect(c.status.value, AppsStatus.needsSetup);
      expect(store.value.owner, 'b@example.com');
    });
  });

  group('errors never reach the UI as crashes', () {
    test('missing access while picking', () async {
      native.pickError = const NativeException(NativeErrorCode.notAuthorized);
      final c = make();
      expect((await c.pick(AppSetupMode.onboarding)).outcome,
          AppPickOutcome.needsPermission);
      expect(c.busy.value, isFalse);
    });

    test('simulator / no App Group', () async {
      native.pickError =
          const NativeException(NativeErrorCode.unsupportedEnvironment);
      expect((await make().pick(AppSetupMode.settings)).outcome,
          AppPickOutcome.unavailable);
    });

    test('a cancelled sheet changes nothing', () async {
      native.saved = _sel(['TikTok']);
      final c = make();
      await c.recheck();
      final r = await c.pick(AppSetupMode.settings);
      expect(r.outcome, AppPickOutcome.cancelled);
      expect(c.status.value, AppsStatus.ready);
      expect(remote.saves, 0);
    });

    test('access request denied keeps the status honest', () async {
      native.status = NativeAuthStatus.notDetermined;
      native.requestResult = NativeAuthStatus.denied;
      final c = make();
      expect(await c.requestAccess(), isFalse);
      expect(c.status.value, AppsStatus.needsSetup);
    });
  });

  test('off iPhone everything is quiet', () async {
    final c = AppSelectionController(
      screenTime: FakeScreenTimeRepository(),
      remote: remote,
      store: store,
      user: user,
      clock: () => now,
    );
    await c.recheck();
    expect(c.status.value, AppsStatus.unavailable);
    expect(c.reminderVisible, isFalse);
    await c.onSignedIn('a@example.com');
    expect(remote.saves, 0);
    unawaited(c.onSignedOut());
  });
}

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/data/models/user_profile.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';

abstract class OnboardingRepository {
  Future<PersistedState?> loadState();
  Future<void> saveState(PersistedState state);
  Future<void> clearState();

  /// Permission screen button. True only when Screen Time access is approved.
  /// Never throws: a refusal, a timeout or a native error all return false.
  Future<bool> requestTrackingAuthorization();

  /// "Connect puck" step.
  Future<bool> pairPuck();
}

class OnboardingRepositoryImpl implements OnboardingRepository {
  OnboardingRepositoryImpl([this._screenTime]);

  static const _key = 'sage_state';

  /// The Screen Time layer. Null or not native (Windows, Android, tests): the permission step is simulated.
  final ScreenTimeRepository? _screenTime;

  @override
  Future<PersistedState?> loadState() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return PersistedState(
        user: UserProfile.fromJson(
            (j['user'] as Map?)?.cast<String, dynamic>() ?? {}),
        onboarded: (j['onboarded'] as bool?) ?? false,
        themeKey: (j['themeKey'] as String?) ?? 'sage',
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveState(PersistedState s) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(
          _key,
          jsonEncode({
            'user': s.user.toJson(),
            'onboarded': s.onboarded,
            'themeKey': s.themeKey
          }));
    } catch (_) {}
  }

  @override
  Future<void> clearState() async {
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (_) {}
  }

  @override
  Future<bool> requestTrackingAuthorization() async {
    final screenTime = _screenTime;
    if (screenTime == null || !screenTime.isNative) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      return true;
    }
    try {
      if (await screenTime.getAuthorizationStatus() ==
          NativeAuthStatus.approved) {
        return true;
      }
      return await screenTime.requestAuthorization() ==
          NativeAuthStatus.approved;
    } on NativeException {
      return false;
    }
  }

  @override
  Future<bool> pairPuck() async {
    // TODO(native): request Screen Time authorization / pair puck.
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return true;
  }
}

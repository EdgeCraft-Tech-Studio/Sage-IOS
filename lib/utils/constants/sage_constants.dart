import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class SageImages {
  SageImages._();
  static const String _dir = 'lib/assets/';
  static const String forest = '${_dir}forest-header.png';
  static const String welcome = '${_dir}welcome-bg.png';
  static const String breathe = '${_dir}breathe-bg.png';
  static const String puck = '${_dir}puck-real.png';
  static const String home = '${_dir}home-bg.png';
  static const String pond = '${_dir}trends-pond.png';
  static const String circle = '${_dir}circle-bg.png';
}

class Routes {
  Routes._();
  static const String splash = '/splash';
  static const String login = '/login';
  static const String signup = '/signup';
  static const String forgot = '/forgot-password';
  static const String verify = '/verify-code';
  static const String onboarding = '/onboarding';
  static const String main = '/main';

  /// Debug builds only (see app.dart).
  static const String nativeDebug = '/native-debug';
}

/// Single switch for the demo-only puck buttons ("demo: remove puck" etc.).
const bool kPuckNative = false;

/// Master switch for the native iOS layer (Screen Time, puck, usage report).
/// false = the app uses fake data and never calls Swift. Flip to true only for a Mac / iPhone test
/// session, and set it back to false before you commit (a unit test fails if it stays true).
const bool kNativeEnabled = false;

/// TODO: make sure these two pages exist on your website before submitting to the App Store.
const String kTermsUrl = 'https://sageband.co/terms';
const String kPrivacyUrl = 'https://sageband.co/privacy';

/// Top spacing for every screen: the device's real top safe area plus a 12px gap.
double get kTop {
  final views = WidgetsBinding.instance.platformDispatcher.views;
  if (views.isNotEmpty) {
    final v = views.first;
    final safe = v.padding.top / v.devicePixelRatio;
    if (safe > 0) return safe + 12;
  }
  return defaultTargetPlatform == TargetPlatform.iOS ? 56 : 34;
}

const EdgeInsets kPadH = EdgeInsets.symmetric(horizontal: 26);

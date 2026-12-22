import 'package:flutter/foundation.dart';
import 'package:sage/utils/constants/sage_constants.dart';

/// Every name shared with the Swift side lives here.
/// Swift twin: ios/Runner/Bridge/BridgeContract.swift.
/// Change a name in BOTH files, or the two sides stop understanding each other.
class NativeContract {
  NativeContract._();

  static const int bridgeVersion = 1;

  static const String screenTimeChannel = 'sage/screentime';
  static const String screenTimeEvents = 'sage/screentime/events';
  static const String puckChannel = 'sage/puck';
  static const String puckEvents = 'sage/puck/events';
  static const String reportViewType = 'sage/report';

  /// The picked apps with Apple's real icons (display only). See PickedAppsViewFactory.swift.
  static const String pickedAppsViewType = 'sage/pickedApps';

  /// Allowed range for timestamps: 2000-01-01 to 2100-01-01 (UTC), in milliseconds.
  static const int minTimestampMs = 946684800000;
  static const int maxTimestampMs = 4102444800000;
}

class ScreenTimeMethods {
  ScreenTimeMethods._();

  static const String ping = 'ping';
  static const String getBridgeInfo = 'getBridgeInfo';
  static const String getAuthorizationStatus = 'getAuthorizationStatus';
  static const String requestAuthorization = 'requestAuthorization';
  static const String openSystemSettings = 'openSystemSettings';
  static const String saveRules = 'saveRules';
  static const String getRules = 'getRules';
  static const String readEvents = 'readEvents';
  static const String getRoughUsage = 'getRoughUsage';

  // Step 3: app selection. Native returns labels and counts only, never tokens.
  static const String presentActivityPicker = 'presentActivityPicker';
  static const String getSelectionSummary = 'getSelectionSummary';
  static const String clearSelection = 'clearSelection';

  /// Part of the contract but not built yet: the bridge must answer E_NOT_IMPLEMENTED.
  static const List<String> planned = <String>[
    'startMonitoring',
    'stopMonitoring',
    'applyShield',
    'clearShield',
    'requestNotificationPermission',
    'reconcile',
  ];
}

class PuckMethods {
  PuckMethods._();

  static const String getState = 'getState';

  /// Part of the contract but not built yet: the bridge must answer E_NOT_IMPLEMENTED.
  static const List<String> planned = <String>[
    'presentPairingPicker',
    'connect',
    'disconnect',
    'forget',
    'sendCommand',
    'startBreath',
    'setConfig',
  ];
}

class NativeEventTypes {
  NativeEventTypes._();

  static const String bridgeReady = 'bridge_ready';
}

/// True on a real iOS build (never on web, even when a browser reports iOS).
bool get isNativeIos => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

/// True ONLY in an internal TestFlight test build made with:
///   flutter build ipa --release --dart-define=SAGE_TEST_BUILD=true
/// Never use that flag for an App Store submission. Normal builds and `flutter test` see false.
const bool kSageTestBuild = bool.fromEnvironment('SAGE_TEST_BUILD');

/// The native debug screen exists in debug builds and in internal test builds, never in store builds.
bool get showNativeDebug => kDebugMode || kSageTestBuild;

/// True only when native calls are allowed: (the build switch is on OR this is a test build) AND iOS.
/// kNativeEnabled stays false in committed code; the test build turns native on without editing it.
bool get nativeActive => (kNativeEnabled || kSageTestBuild) && isNativeIos;

/// Debug-only log. Never pass user data, tokens or payloads to it.
void nativeLog(String message) {
  if (kDebugMode) debugPrint('[sage.native] $message');
}

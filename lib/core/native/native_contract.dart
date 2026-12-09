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

  /// Allowed range for report timestamps: 2000-01-01 to 2100-01-01 (UTC), in milliseconds.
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

  /// Part of the contract but not built yet: the bridge must answer E_NOT_IMPLEMENTED.
  static const List<String> planned = <String>[
    'presentActivityPicker',
    'getSelectionSummary',
    'clearSelection',
    'saveRules',
    'startMonitoring',
    'stopMonitoring',
    'applyShield',
    'clearShield',
    'requestNotificationPermission',
    'readEvents',
    'getRoughUsage',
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

/// True only when native calls are allowed: the build switch is on AND we are on iOS.
bool get nativeActive => kNativeEnabled && isNativeIos;

/// Debug-only log. Never pass user data, tokens or payloads to it.
void nativeLog(String message) {
  if (kDebugMode) debugPrint('[sage.native] $message');
}

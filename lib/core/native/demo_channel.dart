import 'package:flutter/services.dart';
import 'package:sage/core/native/native_errors.dart';

/// TEST-BUILD DEMO. Dart side of the channel "sage/demo" (Swift: ios/Runner/Demo/DemoBridge.swift).
/// Only used by the buzz demo screen, which only exists when showNativeDebug is true.
class DemoChannel {
  DemoChannel({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(name);

  static const String name = 'sage/demo';

  static const String getStatusMethod = 'getStatus';
  static const String requestNotificationsMethod = 'requestNotifications';
  static const String pickAppsMethod = 'pickApps';
  static const String startDemoMethod = 'startDemo';
  static const String stopDemoMethod = 'stopDemo';
  static const String connectPuckMethod = 'connectPuck';
  static const String forgetPuckMethod = 'forgetPuck';
  static const String testBuzzMethod = 'testBuzz';
  static const String stopPuckMethod = 'stopPuck';

  /// Same range as Swift DemoSignal.minMinutes / maxMinutes.
  static const int minMinutes = 1;
  static const int maxMinutes = 60;

  final MethodChannel _channel;

  static const Duration _short = Duration(seconds: 10);

  Future<Map<String, Object?>> getStatus() async =>
      _map(await invokeNative(_channel, getStatusMethod, timeout: _short));

  Future<bool> requestNotifications() async =>
      await invokeNative(_channel, requestNotificationsMethod,
          timeout: const Duration(minutes: 2)) ==
      true;

  /// Opens Apple's app picker. Returns the counts, or null when the user pressed Cancel.
  Future<Map<String, Object?>?> pickApps() async {
    final raw = await invokeNative(_channel, pickAppsMethod,
        timeout: const Duration(minutes: 10));
    return raw == null ? null : _map(raw);
  }

  Future<void> startDemo(int minutes) async {
    if (minutes < minMinutes || minutes > maxMinutes) {
      throw const NativeException(NativeErrorCode.invalidArgument,
          method: startDemoMethod);
    }
    await invokeNative(_channel, startDemoMethod,
        arguments: <String, Object>{'minutes': minutes}, timeout: _short);
  }

  Future<void> stopDemo() =>
      invokeNative(_channel, stopDemoMethod, timeout: _short);

  Future<void> connectPuck() =>
      invokeNative(_channel, connectPuckMethod, timeout: _short);

  Future<void> forgetPuck() =>
      invokeNative(_channel, forgetPuckMethod, timeout: _short);

  /// "sent" or "not connected".
  Future<String> testBuzz() async =>
      (await invokeNative(_channel, testBuzzMethod, timeout: _short))
          ?.toString() ??
      'no answer';

  /// Sends Stop alert (02): the puck ends the alert or breathing and goes back to Idle.
  Future<String> stopPuck() async =>
      (await invokeNative(_channel, stopPuckMethod, timeout: _short))
          ?.toString() ??
      'no answer';

  static Map<String, Object?> _map(Object? raw) {
    if (raw is! Map) {
      throw const NativeException(NativeErrorCode.invalidResponse);
    }
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
}

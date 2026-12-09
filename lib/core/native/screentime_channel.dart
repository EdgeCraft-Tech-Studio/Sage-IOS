import 'dart:async';
import 'package:flutter/services.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';

/// Dart side of the Screen Time bridge (channels sage/screentime and sage/screentime/events).
/// Call it only when [nativeActive] is true. Every call has a timeout and throws only [NativeException].
class ScreenTimeChannel {
  ScreenTimeChannel({
    MethodChannel? methodChannel,
    Stream<dynamic> Function()?
        rawEventSource, // test seam: replaces the real event channel
    this.callTimeout = const Duration(seconds: 10),
    this.authPromptTimeout = const Duration(seconds: 120),
  })  : _method = methodChannel ??
            const MethodChannel(NativeContract.screenTimeChannel),
        _rawEventSource = rawEventSource ?? _platformEvents;

  static Stream<dynamic> _platformEvents() =>
      const EventChannel(NativeContract.screenTimeEvents)
          .receiveBroadcastStream();

  final MethodChannel _method;
  final Stream<dynamic> Function() _rawEventSource;
  final Duration callTimeout;

  /// requestAuthorization waits for the user to read Apple's sheet, so it gets a longer timeout.
  final Duration authPromptTimeout;

  Future<NativeAuthStatus>? _authInFlight;

  /// One shared, lazily created stream. Safe to listen to many times.
  late final Stream<NativeEvent> events = parseNativeEvents(_rawEventSource());

  Future<Object?> _call(String method, {Duration? timeout}) =>
      invokeNative(_method, method, timeout: timeout ?? callTimeout);

  Future<({bool ok, int bridgeVersion})> ping() async {
    final m = nativeStringMap(await _call(ScreenTimeMethods.ping));
    final version = m?['bridgeVersion'];
    if (m == null || m['ok'] != true || version is! int) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.ping);
    }
    return (ok: true, bridgeVersion: version);
  }

  Future<BridgeInfo> getBridgeInfo() async {
    final info =
        BridgeInfo.fromMap(await _call(ScreenTimeMethods.getBridgeInfo));
    if (info == null) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.getBridgeInfo);
    }
    return info;
  }

  Future<NativeAuthStatus> getAuthorizationStatus() async =>
      NativeAuthStatus.parse(
          await _call(ScreenTimeMethods.getAuthorizationStatus));

  /// Rapid repeated taps share the same in-flight call (the extra taps are ignored).
  Future<NativeAuthStatus> requestAuthorization() => _authInFlight ??=
      _requestAuthorization().whenComplete(() => _authInFlight = null);

  Future<NativeAuthStatus> _requestAuthorization() async =>
      NativeAuthStatus.parse(
        await _call(ScreenTimeMethods.requestAuthorization,
            timeout: authPromptTimeout),
      );

  Future<bool> openSystemSettings() async =>
      (await _call(ScreenTimeMethods.openSystemSettings)) == true;

  /// Calls a contract method that is not built yet. The bridge must answer E_NOT_IMPLEMENTED
  /// (thrown here as [NativeException]). Used by the debug screen and tests.
  Future<void> probePlanned(String method) async {
    if (!ScreenTimeMethods.planned.contains(method)) {
      throw NativeException(NativeErrorCode.invalidArgument, method: method);
    }
    await _call(method);
  }
}

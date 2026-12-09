import 'dart:async';
import 'package:flutter/services.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';

/// Dart side of the puck bridge (channels sage/puck and sage/puck/events). Stub: only getState works.
class PuckChannel {
  PuckChannel({
    MethodChannel? methodChannel,
    Stream<dynamic> Function()? rawEventSource,
    this.callTimeout = const Duration(seconds: 10),
  })  : _method =
            methodChannel ?? const MethodChannel(NativeContract.puckChannel),
        _rawEventSource = rawEventSource ?? _platformEvents;

  static Stream<dynamic> _platformEvents() =>
      const EventChannel(NativeContract.puckEvents).receiveBroadcastStream();

  final MethodChannel _method;
  final Stream<dynamic> Function() _rawEventSource;
  final Duration callTimeout;

  late final Stream<NativeEvent> events = parseNativeEvents(_rawEventSource());

  Future<PuckState> getState() async {
    final raw =
        await invokeNative(_method, PuckMethods.getState, timeout: callTimeout);
    final state = PuckState.fromMap(raw);
    if (state == null) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: PuckMethods.getState);
    }
    return state;
  }

  /// The bridge must answer E_NOT_IMPLEMENTED for these (thrown as [NativeException]).
  Future<void> probePlanned(String method) async {
    if (!PuckMethods.planned.contains(method)) {
      throw NativeException(NativeErrorCode.invalidArgument, method: method);
    }
    await invokeNative(_method, method, timeout: callTimeout);
  }
}

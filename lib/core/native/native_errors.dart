import 'dart:async';
import 'package:flutter/services.dart';

/// Error codes. The first six are sent by Swift (FlutterError.code); the rest exist only in Dart.
enum NativeErrorCode {
  notImplemented('E_NOT_IMPLEMENTED'),
  invalidArgument('E_INVALID_ARGUMENT'),
  unsupportedOs('E_UNSUPPORTED_OS'),
  unsupportedEnvironment('E_UNSUPPORTED_ENVIRONMENT'),
  notAuthorized('E_NOT_AUTHORIZED'),
  internal('E_INTERNAL'),

  // Dart-only
  timeout(null), // a Dart timeout. It does NOT cancel the native work.
  unavailable(
      null), // no Swift side (web, Android, Windows, tests) or method not found
  invalidResponse(null), // Swift answered something Dart does not understand
  streamFailure(null), // the native event stream reported an error
  unknown(null);

  const NativeErrorCode(this.wire);
  final String? wire;

  static NativeErrorCode fromWire(String? code) {
    if (code == null) return NativeErrorCode.unknown;
    for (final value in NativeErrorCode.values) {
      if (value.wire == code) return value;
    }
    return NativeErrorCode.unknown;
  }
}

/// The only exception the native layer throws into the rest of the app.
/// It carries a code and our own method name. It NEVER carries native messages or payloads.
class NativeException implements Exception {
  const NativeException(this.code, {this.method});

  final NativeErrorCode code;
  final String? method;

  /// Short, predefined text that is safe to show to users.
  String get userMessage {
    switch (code) {
      case NativeErrorCode.notImplemented:
        return "This feature isn't available yet.";
      case NativeErrorCode.invalidArgument:
        return 'The app sent an invalid request.';
      case NativeErrorCode.unsupportedOs:
        return 'This feature needs a newer version of iOS.';
      case NativeErrorCode.unsupportedEnvironment:
        return "This device isn't set up for this feature.";
      case NativeErrorCode.notAuthorized:
        return "Screen Time access hasn't been allowed.";
      case NativeErrorCode.timeout:
        return 'The request took too long. Please try again.';
      case NativeErrorCode.unavailable:
        return "This feature isn't available on this device.";
      case NativeErrorCode.internal:
      case NativeErrorCode.invalidResponse:
      case NativeErrorCode.streamFailure:
      case NativeErrorCode.unknown:
        return 'Something went wrong. Please try again.';
    }
  }

  @override
  String toString() =>
      'NativeException(${code.name}${method == null ? '' : ', $method'})';
}

/// Calls a native method with a timeout and turns every failure into a [NativeException].
/// Only the short error CODE of a PlatformException is used; its message and details are never read.
/// A timeout does not cancel the native work.
Future<Object?> invokeNative(
  MethodChannel channel,
  String method, {
  Object? arguments,
  required Duration timeout,
}) async {
  try {
    return await channel
        .invokeMethod<Object?>(method, arguments)
        .timeout(timeout);
  } on TimeoutException {
    throw NativeException(NativeErrorCode.timeout, method: method);
  } on PlatformException catch (e) {
    throw NativeException(NativeErrorCode.fromWire(e.code), method: method);
  } on MissingPluginException {
    throw NativeException(NativeErrorCode.unavailable, method: method);
  } on Exception {
    // Anything else that escapes the channel (for example a codec error). Nothing is copied from it.
    throw NativeException(NativeErrorCode.unknown, method: method);
  }
}

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';

/// Safe map conversion: returns null unless [raw] is a map whose keys are all Strings.
Map<String, Object?>? nativeStringMap(Object? raw) {
  if (raw is! Map) return null;
  final out = <String, Object?>{};
  for (final entry in raw.entries) {
    final key = entry.key;
    if (key is! String) return null;
    out[key] = entry.value;
  }
  return out;
}

String _clip(String s, [int max = 64]) =>
    s.length > max ? s.substring(0, max) : s;

/// Screen Time permission state. `unknown` exists only in Dart: the bridge answered something unexpected.
enum NativeAuthStatus {
  notDetermined('notDetermined'),
  denied('denied'),
  approved('approved'),
  unsupported('unsupported'),
  unknown('unknown');

  const NativeAuthStatus(this.wire);
  final String wire;

  /// Never throws. Anything unrecognised becomes [unknown].
  static NativeAuthStatus parse(Object? raw) {
    if (raw is String) {
      for (final value in NativeAuthStatus.values) {
        if (value != NativeAuthStatus.unknown && value.wire == raw) {
          return value;
        }
      }
    }
    return NativeAuthStatus.unknown;
  }
}

@immutable
class BridgeInfo {
  const BridgeInfo({
    required this.bridgeVersion,
    required this.platform,
    required this.osVersion,
    required this.isSimulator,
    required this.screenTimeAvailable,
  });

  final int bridgeVersion;
  final String platform;
  final String osVersion;
  final bool isSimulator;

  /// True when this device can run the Screen Time APIs at all (not a simulator).
  /// It does NOT mean the app has the entitlement or the user's permission.
  final bool screenTimeAvailable;

  /// True when the native side speaks the same contract version as this Dart code.
  bool get isCompatible => bridgeVersion == NativeContract.bridgeVersion;

  /// Unknown fields are ignored. Returns null if a required field is missing or has the wrong type.
  static BridgeInfo? fromMap(Object? raw) {
    final m = nativeStringMap(raw);
    if (m == null) return null;
    final v = m['bridgeVersion'];
    final p = m['platform'];
    final o = m['osVersion'];
    final s = m['isSimulator'];
    final f = m['familyControlsAvailable'];
    if (v is! int || p is! String || o is! String || s is! bool || f is! bool) {
      return null;
    }
    return BridgeInfo(
      bridgeVersion: v,
      platform: _clip(p),
      osVersion: _clip(o),
      isSimulator: s,
      screenTimeAvailable: f,
    );
  }

  @override
  String toString() =>
      'BridgeInfo(v$bridgeVersion, $platform $osVersion, simulator: $isSimulator, screenTimeAvailable: $screenTimeAvailable)';
}

@immutable
class PuckState {
  const PuckState(
      {required this.connected,
      this.battery,
      this.firmware,
      this.mode,
      this.docked});

  final bool connected;
  final int? battery;
  final String? firmware;
  final String? mode;
  final bool? docked;

  static PuckState? fromMap(Object? raw) {
    final m = nativeStringMap(raw);
    if (m == null) return null;
    final connected = m['connected'];
    if (connected is! bool) return null;
    final b = m['battery'];
    final fw = m['firmware'];
    final mode = m['mode'];
    final docked = m['docked'];
    return PuckState(
      connected: connected,
      battery: b is int ? (b < 0 ? 0 : (b > 100 ? 100 : b)) : null,
      firmware: fw is String ? _clip(fw) : null,
      mode: mode is String ? _clip(mode) : null,
      docked: docked is bool ? docked : null,
    );
  }

  @override
  String toString() =>
      'PuckState(connected: $connected, battery: $battery, firmware: $firmware, mode: $mode, docked: $docked)';
}

/// One message from the bridge: {id, ts (ms), type, data}.
@immutable
class NativeEvent {
  const NativeEvent(
      {required this.id,
      required this.tsMs,
      required this.type,
      this.data = const <String, Object?>{}});

  final int id;
  final int tsMs;
  final String type;
  final Map<String, Object?> data;

  /// Never throws. Returns null for anything that is not a well-formed event.
  static NativeEvent? tryParse(Object? raw) {
    try {
      final m = nativeStringMap(raw);
      if (m == null) return null;
      final id = m['id'];
      final ts = m['ts'];
      final type = m['type'];
      if (id is! int || ts is! int || type is! String) return null;
      if (type.isEmpty || type.length > 64) return null;
      final rawData = m['data'];
      final data = rawData == null
          ? const <String, Object?>{}
          : nativeStringMap(rawData);
      if (data == null) return null;
      return NativeEvent(id: id, tsMs: ts, type: type, data: data);
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'NativeEvent(#$id $type)';
}

/// Turns the raw event stream into typed events.
///  * Malformed events are dropped (a fixed debug-only log line, never the payload).
///  * Stream errors are NOT swallowed: each one is forwarded to the listener as a sanitized
///    [NativeException] that carries only a code. The raw error text never leaves this function.
///  * The stream keeps running after an error, so valid events that follow are still delivered.
Stream<NativeEvent> parseNativeEvents(Stream<dynamic> raw) {
  return raw.transform<NativeEvent>(
    StreamTransformer<dynamic, NativeEvent>.fromHandlers(
      handleData: (dynamic data, EventSink<NativeEvent> sink) {
        final event = NativeEvent.tryParse(data);
        if (event == null) {
          nativeLog('malformed native event dropped');
          return;
        }
        sink.add(event);
      },
      handleError:
          (Object error, StackTrace stackTrace, EventSink<NativeEvent> sink) {
        nativeLog('native event stream reported an error');
        sink.addError(_sanitizedStreamError(error), StackTrace.empty);
      },
    ),
  );
}

NativeException _sanitizedStreamError(Object error) {
  if (error is PlatformException) {
    // Only the short code is used. The message and details are never read.
    return NativeException(NativeErrorCode.fromWire(error.code));
  }
  return const NativeException(NativeErrorCode.streamFailure);
}

enum ReportScene {
  week('week'),
  day('day'),
  apps('apps');

  const ReportScene(this.wire);
  final String wire;
}

enum ReportSegment {
  daily('daily'),
  hourly('hourly');

  const ReportSegment(this.wire);
  final String wire;
}

/// Creation parameters of the usage-report platform view.
@immutable
class ReportParams {
  const ReportParams({
    required this.scene,
    required this.segment,
    required this.startMs,
    required this.endMs,
  });

  final ReportScene scene;
  final ReportSegment segment;
  final int startMs;
  final int endMs;

  bool get isValid =>
      startMs >= NativeContract.minTimestampMs &&
      endMs <= NativeContract.maxTimestampMs &&
      startMs <= endMs;

  Map<String, Object> toCreationParams() => <String, Object>{
        'scene': scene.wire,
        'segment': segment.wire,
        'startMs': startMs,
        'endMs': endMs,
      };

  @override
  bool operator ==(Object other) =>
      other is ReportParams &&
      other.scene == scene &&
      other.segment == segment &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(scene, segment, startMs, endMs);
}

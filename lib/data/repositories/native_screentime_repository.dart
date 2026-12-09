import 'dart:async';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/core/native/screentime_channel.dart';

/// What the app needs from the native Screen Time layer. Two implementations:
/// [NativeScreenTimeRepository] (real, iOS only) and [FakeScreenTimeRepository] (Windows, Android, tests).
abstract class ScreenTimeRepository {
  bool get isNative;
  Future<({bool ok, int bridgeVersion})> ping();
  Future<BridgeInfo> getBridgeInfo();
  Future<NativeAuthStatus> getAuthorizationStatus();

  /// A user denial or cancellation is a normal value, not an error. After this call, treat anything
  /// other than [NativeAuthStatus.approved] as "not approved".
  ///
  /// A timeout is reported as a timeout ([NativeException] with code timeout). A Dart timeout does NOT
  /// cancel the request running in Swift: the native layer keeps exactly one Apple request in flight and a
  /// later call joins it. Never show a status read after a timeout as if it were the result of the request.
  Future<NativeAuthStatus> requestAuthorization();
  Future<bool> openSystemSettings();

  /// Errors on this stream are sanitized [NativeException]s. A listener decides how to react.
  Stream<NativeEvent> get events;
}

class NativeScreenTimeRepository implements ScreenTimeRepository {
  NativeScreenTimeRepository([ScreenTimeChannel? channel])
      : _channel = channel ?? ScreenTimeChannel();

  final ScreenTimeChannel _channel;

  @override
  bool get isNative => true;

  @override
  Future<({bool ok, int bridgeVersion})> ping() => _channel.ping();

  @override
  Future<BridgeInfo> getBridgeInfo() => _channel.getBridgeInfo();

  @override
  Future<NativeAuthStatus> getAuthorizationStatus() =>
      _channel.getAuthorizationStatus();

  @override
  Future<NativeAuthStatus> requestAuthorization() =>
      _channel.requestAuthorization();

  @override
  Future<bool> openSystemSettings() => _channel.openSystemSettings();

  @override
  Stream<NativeEvent> get events => _channel.events;
}

/// Offline stand-in: no native calls at all.
class FakeScreenTimeRepository implements ScreenTimeRepository {
  FakeScreenTimeRepository({
    NativeAuthStatus status = NativeAuthStatus.notDetermined,
    this.requestResult = NativeAuthStatus.approved,
    this.latency = Duration.zero,
  }) : _status = status;

  NativeAuthStatus _status;
  final NativeAuthStatus requestResult;
  final Duration latency;
  Future<NativeAuthStatus>? _inFlight;

  @override
  bool get isNative => false;

  @override
  Future<({bool ok, int bridgeVersion})> ping() async =>
      (ok: true, bridgeVersion: NativeContract.bridgeVersion);

  @override
  Future<BridgeInfo> getBridgeInfo() async => const BridgeInfo(
        bridgeVersion: NativeContract.bridgeVersion,
        platform: 'fake',
        osVersion: 'n/a',
        isSimulator: true,
        screenTimeAvailable: false,
      );

  @override
  Future<NativeAuthStatus> getAuthorizationStatus() async => _status;

  @override
  Future<NativeAuthStatus> requestAuthorization() =>
      _inFlight ??= _request().whenComplete(() => _inFlight = null);

  Future<NativeAuthStatus> _request() async {
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    _status = requestResult;
    return _status;
  }

  @override
  Future<bool> openSystemSettings() async => false;

  @override
  Stream<NativeEvent> get events => Stream<NativeEvent>.multi((controller) {
        controller.add(NativeEvent(
          id: 1,
          tsMs: DateTime.now().millisecondsSinceEpoch,
          type: NativeEventTypes.bridgeReady,
        ));
      }, isBroadcast: true);
}

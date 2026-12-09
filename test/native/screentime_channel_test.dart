import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/core/native/puck_channel.dart';
import 'package:sage/core/native/screentime_channel.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/utils/constants/sage_constants.dart';

const MethodChannel _screenTime =
    MethodChannel(NativeContract.screenTimeChannel);
const MethodChannel _puck = MethodChannel(NativeContract.puckChannel);

const String _secret = 'SECRET-TOKEN-123';

void _mock(
    MethodChannel channel, Future<Object?> Function(MethodCall call)? handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, handler);
}

Matcher _nativeError(NativeErrorCode code) =>
    throwsA(isA<NativeException>().having((e) => e.code, 'code', code));

Map<String, Object?> _event(int id, String type,
        [Map<String, Object?> data = const <String, Object?>{}]) =>
    <String, Object?>{'id': id, 'ts': id * 1000, 'type': type, 'data': data};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    _mock(_screenTime, null);
    _mock(_puck, null);
  });

  group('defaults', () {
    test('native functionality is disabled by default', () {
      expect(kNativeEnabled, isFalse,
          reason:
              'Set kNativeEnabled back to false before committing or releasing.');
      expect(nativeActive, isFalse);
    });
  });

  group('ScreenTimeChannel', () {
    test('ping parses the bridge answer', () async {
      _mock(_screenTime, (call) async {
        expect(call.method, ScreenTimeMethods.ping);
        return <String, Object?>{'ok': true, 'bridgeVersion': 1};
      });
      final result = await ScreenTimeChannel().ping();
      expect(result.ok, isTrue);
      expect(result.bridgeVersion, 1);
    });

    test('getBridgeInfo parses and ignores unknown fields', () async {
      _mock(
          _screenTime,
          (call) async => <String, Object?>{
                'bridgeVersion': 1,
                'platform': 'ios',
                'osVersion': '18.4',
                'isSimulator': false,
                'familyControlsAvailable': true,
                'somethingNewLater': 'ignored',
              });
      final info = await ScreenTimeChannel().getBridgeInfo();
      expect(info.bridgeVersion, 1);
      expect(info.platform, 'ios');
      expect(info.isSimulator, isFalse);
      expect(info.screenTimeAvailable, isTrue);
      expect(info.isCompatible, isTrue);
    });

    test('getBridgeInfo rejects a malformed answer', () async {
      _mock(_screenTime,
          (call) async => <String, Object?>{'bridgeVersion': 'one'});
      await expectLater(ScreenTimeChannel().getBridgeInfo(),
          _nativeError(NativeErrorCode.invalidResponse));
    });

    test('getAuthorizationStatus parses all values and never throws on garbage',
        () async {
      for (final entry in <String, NativeAuthStatus>{
        'notDetermined': NativeAuthStatus.notDetermined,
        'denied': NativeAuthStatus.denied,
        'approved': NativeAuthStatus.approved,
        'unsupported': NativeAuthStatus.unsupported,
        'somethingElse': NativeAuthStatus.unknown,
      }.entries) {
        _mock(_screenTime, (call) async => entry.key);
        expect(await ScreenTimeChannel().getAuthorizationStatus(), entry.value);
      }
      _mock(_screenTime, (call) async => 42);
      expect(await ScreenTimeChannel().getAuthorizationStatus(),
          NativeAuthStatus.unknown);
    });

    test('openSystemSettings returns true only for true', () async {
      _mock(_screenTime, (call) async => true);
      expect(await ScreenTimeChannel().openSystemSettings(), isTrue);
      _mock(_screenTime, (call) async => 'yes');
      expect(await ScreenTimeChannel().openSystemSettings(), isFalse);
    });

    test('maps every native error code to a typed error', () async {
      const cases = <String, NativeErrorCode>{
        'E_NOT_IMPLEMENTED': NativeErrorCode.notImplemented,
        'E_INVALID_ARGUMENT': NativeErrorCode.invalidArgument,
        'E_UNSUPPORTED_OS': NativeErrorCode.unsupportedOs,
        'E_UNSUPPORTED_ENVIRONMENT': NativeErrorCode.unsupportedEnvironment,
        'E_NOT_AUTHORIZED': NativeErrorCode.notAuthorized,
        'E_INTERNAL': NativeErrorCode.internal,
        'E_SOMETHING_NEW': NativeErrorCode.unknown,
      };
      for (final entry in cases.entries) {
        _mock(_screenTime, (call) async {
          throw PlatformException(code: entry.key, message: 'x');
        });
        await expectLater(
            ScreenTimeChannel().ping(), _nativeError(entry.value));
      }
    });

    test('a missing native side becomes "unavailable"', () async {
      _mock(_screenTime, null); // nothing registered: MissingPluginException
      await expectLater(ScreenTimeChannel().ping(),
          _nativeError(NativeErrorCode.unavailable));
    });

    test('a call that never answers times out', () async {
      _mock(_screenTime, (call) => Completer<Object?>().future);
      final channel =
          ScreenTimeChannel(callTimeout: const Duration(milliseconds: 50));
      await expectLater(channel.getAuthorizationStatus(),
          _nativeError(NativeErrorCode.timeout));
    });

    test(
        'planned methods are probed; anything else is rejected before calling native',
        () async {
      var calls = 0;
      _mock(_screenTime, (call) async {
        calls++;
        throw PlatformException(code: 'E_NOT_IMPLEMENTED', message: 'x');
      });
      final channel = ScreenTimeChannel();
      await expectLater(channel.probePlanned('readEvents'),
          _nativeError(NativeErrorCode.notImplemented));
      expect(calls, 1);
      await expectLater(channel.probePlanned('deleteEverything'),
          _nativeError(NativeErrorCode.invalidArgument));
      expect(calls, 1);
    });
  });

  group('authorization', () {
    test(
        'an authorization timeout stays a timeout and never falls back to a status read',
        () async {
      final methods = <String>[];
      _mock(_screenTime, (call) {
        methods.add(call.method);
        if (call.method == ScreenTimeMethods.requestAuthorization) {
          return Completer<Object?>()
              .future; // the user is still looking at the sheet
        }
        return Future<Object?>.value(
            'approved'); // a stale status that must never be presented as the result
      });
      final repo = NativeScreenTimeRepository(
        ScreenTimeChannel(authPromptTimeout: const Duration(milliseconds: 50)),
      );

      await expectLater(
          repo.requestAuthorization(), _nativeError(NativeErrorCode.timeout));
      expect(methods, <String>[ScreenTimeMethods.requestAuthorization]);
    });

    test('a user denial or cancellation is a normal value, not an error',
        () async {
      for (final value in <String>['denied', 'notDetermined']) {
        _mock(_screenTime, (call) async => value);
        final repo = NativeScreenTimeRepository(ScreenTimeChannel());
        expect((await repo.requestAuthorization()).wire, value);
      }
    });

    test(
        'unexpected native authorization failures are reported with their agreed code',
        () async {
      const cases = <String, NativeErrorCode>{
        'E_INTERNAL': NativeErrorCode.internal,
        'E_NOT_AUTHORIZED': NativeErrorCode.notAuthorized,
        'E_UNSUPPORTED_ENVIRONMENT': NativeErrorCode.unsupportedEnvironment,
        'E_INVALID_ARGUMENT': NativeErrorCode.invalidArgument,
        'E_CODE_FROM_THE_FUTURE': NativeErrorCode.unknown,
      };
      for (final entry in cases.entries) {
        var calls = 0;
        _mock(_screenTime, (call) async {
          calls++;
          throw PlatformException(code: entry.key, message: 'x');
        });
        final repo = NativeScreenTimeRepository(ScreenTimeChannel());
        await expectLater(
            repo.requestAuthorization(), _nativeError(entry.value));
        expect(calls, 1,
            reason:
                'a failed request must not be retried or replaced by a status read');
      }
    });

    test('duplicate authorization calls do not create simultaneous requests',
        () async {
      var calls = 0;
      final gate = Completer<void>();
      _mock(_screenTime, (call) async {
        if (call.method == ScreenTimeMethods.requestAuthorization) {
          calls++;
          await gate.future;
          return 'approved';
        }
        return null;
      });
      final channel = ScreenTimeChannel();
      final a = channel.requestAuthorization();
      final b = channel.requestAuthorization();
      final c = channel.requestAuthorization();
      expect(identical(a, b), isTrue);
      expect(identical(b, c), isTrue);
      gate.complete();
      expect(await a, NativeAuthStatus.approved);
      expect(await b, NativeAuthStatus.approved);
      expect(await c, NativeAuthStatus.approved);
      expect(calls, 1);

      // Once the first request has finished, a new one may start.
      expect(await channel.requestAuthorization(), NativeAuthStatus.approved);
      expect(calls, 2);
    });
  });

  group('error safety', () {
    test('sensitive native error text never appears in exception output',
        () async {
      for (final code in <String>[
        'E_INTERNAL',
        'E_NOT_AUTHORIZED',
        'E_SOMETHING_ELSE'
      ]) {
        _mock(_screenTime, (call) async {
          throw PlatformException(
            code: code,
            message: _secret,
            details: <String, Object?>{'token': _secret},
          );
        });
        try {
          await ScreenTimeChannel().getAuthorizationStatus();
          fail('expected a NativeException');
        } on NativeException catch (e) {
          expect(e.toString(), isNot(contains(_secret)));
          expect(e.userMessage, isNot(contains(_secret)));
        }
      }
    });
  });

  group('events', () {
    test('event-stream errors are observable and sanitized', () async {
      final source = StreamController<dynamic>.broadcast();
      final channel = ScreenTimeChannel(rawEventSource: () => source.stream);
      final errors = <Object>[];
      final sub =
          channel.events.listen((_) {}, onError: (Object e) => errors.add(e));

      source.addError(PlatformException(
          code: 'E_INTERNAL', message: _secret, details: _secret));
      source.addError(StateError(_secret));
      await Future<void>.delayed(Duration.zero);

      expect(errors, hasLength(2));
      expect(errors[0], isA<NativeException>());
      expect((errors[0] as NativeException).code, NativeErrorCode.internal);
      expect(
          (errors[1] as NativeException).code, NativeErrorCode.streamFailure);
      for (final e in errors) {
        expect(e.toString(), isNot(contains(_secret)));
      }
      await sub.cancel();
      await source.close();
    });

    test('malformed events are rejected', () async {
      final source = StreamController<dynamic>.broadcast();
      final channel = ScreenTimeChannel(rawEventSource: () => source.stream);
      final received = <NativeEvent>[];
      final sub = channel.events.listen(received.add);

      source.add('garbage');
      source.add(42);
      source.add(<String, Object?>{'id': 'not-a-number'});
      source.add(<String, Object?>{'id': 1, 'ts': 1, 'type': ''});
      source.add(<String, Object?>{'id': 1, 'ts': 1, 'type': 'ok', 'data': 5});
      await Future<void>.delayed(Duration.zero);

      expect(received, isEmpty);
      await sub.cancel();
      await source.close();
    });

    test('valid events continue to arrive after a recoverable stream error',
        () async {
      final source = StreamController<dynamic>.broadcast();
      final channel = ScreenTimeChannel(rawEventSource: () => source.stream);
      final received = <NativeEvent>[];
      final errors = <Object>[];
      final sub = channel.events
          .listen(received.add, onError: (Object e) => errors.add(e));

      source.add(_event(1, NativeEventTypes.bridgeReady));
      source.addError(PlatformException(code: 'E_INTERNAL', message: _secret));
      source.add('garbage');
      source.add(_event(2, 'limit_warning', <String, Object?>{'k': 1}));
      await Future<void>.delayed(Duration.zero);

      expect(received.map((e) => e.id).toList(), <int>[1, 2]);
      expect(received.last.data['k'], 1);
      expect(errors, hasLength(1));
      await sub.cancel();
      await source.close();
    });
  });

  group('PuckChannel', () {
    test('getState parses nulls', () async {
      _mock(
          _puck,
          (call) async => <String, Object?>{
                'connected': false,
                'battery': null,
                'firmware': null,
                'mode': null,
                'docked': null,
              });
      final state = await PuckChannel().getState();
      expect(state.connected, isFalse);
      expect(state.battery, isNull);
      expect(state.docked, isNull);
    });

    test('other methods are probed as not implemented', () async {
      _mock(_puck, (call) async {
        throw PlatformException(code: 'E_NOT_IMPLEMENTED', message: 'x');
      });
      await expectLater(PuckChannel().probePlanned('connect'),
          _nativeError(NativeErrorCode.notImplemented));
      await expectLater(PuckChannel().probePlanned('nope'),
          _nativeError(NativeErrorCode.invalidArgument));
    });
  });

  group('models', () {
    test('bridge version compatibility', () {
      Map<String, Object?> info(int version) => <String, Object?>{
            'bridgeVersion': version,
            'platform': 'ios',
            'osVersion': '18.4',
            'isSimulator': false,
            'familyControlsAvailable': true,
          };
      expect(NativeContract.bridgeVersion, 1);
      expect(BridgeInfo.fromMap(info(1))!.isCompatible, isTrue);
      expect(BridgeInfo.fromMap(info(2))!.isCompatible, isFalse);
      expect(BridgeInfo.fromMap(info(0))!.isCompatible, isFalse);
    });

    test('NativeEvent.tryParse rejects bad input', () {
      expect(NativeEvent.tryParse(null), isNull);
      expect(NativeEvent.tryParse('x'), isNull);
      expect(
          NativeEvent.tryParse(<String, Object?>{'id': 1, 'ts': 1, 'type': ''}),
          isNull);
      expect(
          NativeEvent.tryParse(
              <String, Object?>{'id': 1, 'ts': 1, 'type': 'a' * 65}),
          isNull);
      expect(
          NativeEvent.tryParse(
              <String, Object?>{'id': 1, 'ts': 1, 'type': 'ok', 'data': 5}),
          isNull);
      expect(NativeEvent.tryParse(<int, Object?>{1: 2}), isNull);
      expect(
          NativeEvent.tryParse(
              <String, Object?>{'id': 1, 'ts': 1, 'type': 'ok'}),
          isNotNull);
    });

    test('ReportParams validates the time range', () {
      const ok = ReportParams(
          scene: ReportScene.week,
          segment: ReportSegment.daily,
          startMs: 1700000000000,
          endMs: 1700600000000);
      expect(ok.isValid, isTrue);
      expect(ok.toCreationParams(), <String, Object>{
        'scene': 'week',
        'segment': 'daily',
        'startMs': 1700000000000,
        'endMs': 1700600000000,
      });
      const backwards = ReportParams(
          scene: ReportScene.day,
          segment: ReportSegment.hourly,
          startMs: 1700600000000,
          endMs: 1700000000000);
      expect(backwards.isValid, isFalse);
      const tooOld = ReportParams(
          scene: ReportScene.apps,
          segment: ReportSegment.daily,
          startMs: 0,
          endMs: 1700000000000);
      expect(tooOld.isValid, isFalse);
      const tooFar = ReportParams(
          scene: ReportScene.apps,
          segment: ReportSegment.daily,
          startMs: 1700000000000,
          endMs: 9999999999999);
      expect(tooFar.isValid, isFalse);
    });
  });

  group('FakeScreenTimeRepository', () {
    test('behaves like a harmless offline stand-in', () async {
      final repo = FakeScreenTimeRepository();
      expect(repo.isNative, isFalse);
      expect(
          await repo.getAuthorizationStatus(), NativeAuthStatus.notDetermined);
      final a = repo.requestAuthorization();
      final b = repo.requestAuthorization();
      expect(identical(a, b), isTrue);
      expect(await a, NativeAuthStatus.approved);
      expect(await repo.getAuthorizationStatus(), NativeAuthStatus.approved);
      expect((await repo.ping()).ok, isTrue);
      expect((await repo.getBridgeInfo()).platform, 'fake');
      expect((await repo.events.first).type, NativeEventTypes.bridgeReady);
    });
  });
}

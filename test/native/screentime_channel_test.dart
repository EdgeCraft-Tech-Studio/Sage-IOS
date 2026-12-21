import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/native/models/native_results.dart';
import 'package:sage/core/native/models/rules.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/core/native/puck_channel.dart';
import 'package:sage/core/native/screentime_channel.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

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

Matcher _rulesError(RulesErrorCode code) =>
    throwsA(isA<RulesValidationError>().having((e) => e.code, 'code', code));

Map<String, Object?> _event(int id, String type,
        [Map<String, Object?> data = const <String, Object?>{}]) =>
    <String, Object?>{'id': id, 'ts': id * 1000, 'type': type, 'data': data};

Map<String, Object?> _logEvent(String writer, int id, String type,
        [Map<String, Object?> data = const <String, Object?>{}]) =>
    <String, Object?>{
      'writer': writer,
      'id': id,
      'ts': id * 1000,
      'type': type,
      'data': data
    };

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
      expect(kSageTestBuild, isFalse,
          reason:
              'Only an internal TestFlight build may pass SAGE_TEST_BUILD=true.');
      expect(showNativeDebug, isTrue,
          reason: 'flutter test runs in debug mode');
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
        'planned methods are probed; implemented or unknown methods are rejected before calling native',
        () async {
      var calls = 0;
      _mock(_screenTime, (call) async {
        calls++;
        throw PlatformException(code: 'E_NOT_IMPLEMENTED', message: 'x');
      });
      final channel = ScreenTimeChannel();
      await expectLater(channel.probePlanned('startMonitoring'),
          _nativeError(NativeErrorCode.notImplemented));
      expect(calls, 1);
      await expectLater(channel.probePlanned('readEvents'),
          _nativeError(NativeErrorCode.invalidArgument));
      await expectLater(channel.probePlanned('deleteEverything'),
          _nativeError(NativeErrorCode.invalidArgument));
      expect(calls, 1);
    });

    test(
        'the contract lists the Task 2 and Step 3 methods as implemented, not planned',
        () {
      for (final name in <String>[
        ScreenTimeMethods.saveRules,
        ScreenTimeMethods.getRules,
        ScreenTimeMethods.readEvents,
        ScreenTimeMethods.getRoughUsage,
        ScreenTimeMethods.presentActivityPicker,
        ScreenTimeMethods.getSelectionSummary,
        ScreenTimeMethods.clearSelection,
      ]) {
        expect(ScreenTimeMethods.planned, isNot(contains(name)));
      }
      expect(ScreenTimeMethods.planned.length, 6);
      expect(ScreenTimeMethods.planned, contains('startMonitoring'));
    });
  });

  group('saveRules', () {
    test('sends the validated rules map to native', () async {
      Object? received;
      _mock(_screenTime, (call) async {
        expect(call.method, ScreenTimeMethods.saveRules);
        received = call.arguments;
        return true;
      });
      final rules = Rules.standard(timeZone: 'UTC');
      await ScreenTimeChannel().saveRules(rules);
      final map = nativeStringMap(received);
      expect(map, isNotNull);
      expect(map!['dailyLimitMinutes'], 120);
      expect(map['warnPercent'], 80);
      expect(map['timeZone'], 'UTC');
      expect(map['graceMinutes'], <Object?>[5, 2]);
      expect(nativeStringMap(map['bedtime'])!['start'], '22:00');
    });

    test('invalid rules never reach native', () async {
      var calls = 0;
      _mock(_screenTime, (call) async {
        calls++;
        return true;
      });
      final bad = Rules(
        schema: 1,
        dailyLimitMinutes: 5,
        warnPercent: 80,
        bedtime:
            const RulesBedtime(enabled: false, start: '22:00', end: '06:00'),
        graceMinutes: const <int>[5],
        timeZone: 'UTC',
      );
      await expectLater(ScreenTimeChannel().saveRules(bad),
          _rulesError(RulesErrorCode.dailyLimitOutOfRange));
      expect(calls, 0);
    });

    test('a native refusal becomes a typed rules error', () async {
      _mock(_screenTime, (call) async {
        throw PlatformException(code: 'E_INVALID_ARGUMENT', message: _secret);
      });
      await expectLater(
        ScreenTimeChannel().saveRules(Rules.standard(timeZone: 'Mars/Phobos')),
        _rulesError(RulesErrorCode.rejectedByNative),
      );
    });

    test('other native failures stay native errors', () async {
      _mock(_screenTime, (call) async {
        throw PlatformException(code: 'E_INTERNAL', message: _secret);
      });
      await expectLater(
          ScreenTimeChannel().saveRules(Rules.standard(timeZone: 'UTC')),
          _nativeError(NativeErrorCode.internal));
    });

    test('an answer other than true is an invalid response', () async {
      _mock(_screenTime, (call) async => 'ok');
      await expectLater(
        ScreenTimeChannel().saveRules(Rules.standard(timeZone: 'UTC')),
        _nativeError(NativeErrorCode.invalidResponse),
      );
    });
  });

  group('readEvents', () {
    test(
        'sends the cursor and limit and parses the answer, dropping malformed events',
        () async {
      Object? received;
      _mock(_screenTime, (call) async {
        expect(call.method, ScreenTimeMethods.readEvents);
        received = call.arguments;
        return <String, Object?>{
          'events': <Object?>[
            _logEvent(
                'monitor', 5, 'limit_reached', <String, Object?>{'step': '4'}),
            _logEvent('nobody', 6, 'limit_reached'), // unknown writer
            _logEvent(
                'app', 2, 'secret_new_type'), // type not on the allow-list
            _logEvent('shield', 3, 'shield_button',
                <String, Object?>{'a': 1}), // value is not a string
            'garbage',
            _logEvent('app', 4, 'authorization_changed'),
          ],
          'cursor': <String, Object?>{'monitor': 5, 'shield': 0, 'app': 4},
          'eventsMissed': false,
        };
      });
      final batch = await ScreenTimeChannel().readEvents(
        afterCursor: const EventCursor(monitor: 4, shield: 0, app: 3),
        limit: 50,
      );

      final sent = nativeStringMap(received)!;
      expect(sent['limit'], 50);
      expect(nativeStringMap(sent['afterCursor']),
          <String, Object?>{'monitor': 4, 'shield': 0, 'app': 3});

      expect(batch.events.map((e) => '${e.writer.wire}#${e.id}').toList(),
          <String>['monitor#5', 'app#4']);
      expect(batch.events.first.data, <String, String>{'step': '4'});
      expect(batch.cursor, const EventCursor(monitor: 5, shield: 0, app: 4));
      expect(batch.eventsMissed, isFalse);
      expect(
          () => batch.events.add(batch.events.first), throwsUnsupportedError);
    });

    test('an out-of-range limit is rejected before calling native', () async {
      var calls = 0;
      _mock(_screenTime, (call) async {
        calls++;
        return <String, Object?>{};
      });
      for (final limit in <int>[0, -1, 201, 100000]) {
        await expectLater(ScreenTimeChannel().readEvents(limit: limit),
            _nativeError(NativeErrorCode.invalidArgument));
      }
      expect(calls, 0);
    });

    test(
        'an answer without a valid cursor or event list is an invalid response',
        () async {
      for (final bad in <Object?>[
        <String, Object?>{'events': <Object?>[], 'eventsMissed': false},
        <String, Object?>{
          'cursor': <String, Object?>{'monitor': 0, 'shield': 0, 'app': 0},
          'eventsMissed': false
        },
        <String, Object?>{
          'events': 'no',
          'cursor': <String, Object?>{'monitor': 0, 'shield': 0, 'app': 0},
          'eventsMissed': false
        },
        <String, Object?>{
          'events': <Object?>[],
          'cursor': <String, Object?>{'monitor': -1, 'shield': 0, 'app': 0},
          'eventsMissed': false
        },
        <String, Object?>{
          'events': <Object?>[],
          'cursor': <String, Object?>{'monitor': 0},
          'eventsMissed': false
        },
        // eventsMissed is required, and must be a real boolean
        <String, Object?>{
          'events': <Object?>[],
          'cursor': <String, Object?>{'monitor': 0, 'shield': 0, 'app': 0}
        },
        <String, Object?>{
          'events': <Object?>[],
          'cursor': <String, Object?>{'monitor': 0, 'shield': 0, 'app': 0},
          'eventsMissed': 1
        },
        <String, Object?>{
          'events': <Object?>[],
          'cursor': <String, Object?>{'monitor': 0, 'shield': 0, 'app': 0},
          'eventsMissed': 'false'
        },
        'text',
      ]) {
        _mock(_screenTime, (call) async => bad);
        await expectLater(ScreenTimeChannel().readEvents(),
            _nativeError(NativeErrorCode.invalidResponse));
      }
    });

    test('an empty log gives an empty batch and keeps the cursor', () async {
      _mock(
          _screenTime,
          (call) async => <String, Object?>{
                'events': <Object?>[],
                'cursor': <String, Object?>{
                  'monitor': 0,
                  'shield': 0,
                  'app': 0
                },
                'eventsMissed': false,
              });
      final batch = await ScreenTimeChannel().readEvents();
      expect(batch.events, isEmpty);
      expect(batch.cursor, EventCursor.zero);
    });

    test(
        'eventsMissed is passed on, and the events and cursor are still delivered',
        () async {
      _mock(
          _screenTime,
          (call) async => <String, Object?>{
                'events': <Object?>[
                  _logEvent('app', 1700000000, 'authorization_changed')
                ],
                'cursor': <String, Object?>{
                  'monitor': 0,
                  'shield': 0,
                  'app': 1700000000
                },
                'eventsMissed': true,
              });
      final batch = await ScreenTimeChannel().readEvents(
          afterCursor: const EventCursor(monitor: 0, shield: 0, app: 40));
      expect(batch.eventsMissed, isTrue);
      expect(batch.events.length, 1);
      expect(batch.cursor.app, 1700000000);
    });

    test('native errors are mapped without leaking text', () async {
      _mock(_screenTime, (call) async {
        throw PlatformException(
            code: 'E_INTERNAL', message: _secret, details: _secret);
      });
      try {
        await ScreenTimeChannel().readEvents();
        fail('expected a NativeException');
      } on NativeException catch (e) {
        expect(e.code, NativeErrorCode.internal);
        expect(e.toString(), isNot(contains(_secret)));
      }
    });
  });

  group('getRoughUsage', () {
    // Answers getAuthorizationStatus with [auth] and getRoughUsage with [usage].
    List<String> mockUsage(Object? usage,
        {String auth = 'approved', void Function(Object?)? onArgs}) {
      final methods = <String>[];
      _mock(_screenTime, (call) async {
        methods.add(call.method);
        if (call.method == ScreenTimeMethods.getAuthorizationStatus)
          return auth;
        if (call.method == ScreenTimeMethods.getRoughUsage) {
          onArgs?.call(call.arguments);
          return usage;
        }
        return null;
      });
      return methods;
    }

    Map<String, Object?> available(int atLeast, int below) => <String, Object?>{
          'status': 'available',
          'minutesAtLeast': atLeast,
          'minutesBelow': below,
          'resolution': 15,
          'updatedMs': 1700000000000,
        };

    test('sends the day and parses an available lower bound', () async {
      Object? received;
      mockUsage(available(60, 75), onArgs: (a) => received = a);
      final result =
          await ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000);
      expect(
          nativeStringMap(received), <String, Object?>{'dayMs': 1700000000000});
      expect(result.status, RoughUsageStatus.available);
      expect(result.minutesAtLeast, 60);
      expect(result.minutesBelow, 75);
      expect(result.updatedMs, 1700000000000);
      expect(result.isAvailable, isTrue);
    });

    test('"no data" is its own status and never looks like 0 to 15 minutes',
        () async {
      mockUsage(<String, Object?>{'status': 'noData'});
      final result =
          await ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000);
      expect(result.status, RoughUsageStatus.noData);
      expect(result.isAvailable, isFalse);
      expect(result.minutesAtLeast, isNull);
      expect(result.minutesBelow, isNull);
    });

    test('recorded-but-empty is available and means "at least 0"', () async {
      mockUsage(available(0, 15));
      final result =
          await ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000);
      expect(result.status, RoughUsageStatus.available);
      expect(result.minutesAtLeast, 0);
    });

    test(
        'denied authorization gives notAuthorized without asking native for usage',
        () async {
      final methods = mockUsage(available(60, 75), auth: 'denied');
      final result =
          await ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000);
      expect(result.status, RoughUsageStatus.notAuthorized);
      expect(result.minutesAtLeast, isNull);
      expect(methods, <String>[ScreenTimeMethods.getAuthorizationStatus]);
    });

    test(
        'other authorization states do not block, because the status can be stale',
        () async {
      for (final auth in <String>[
        'approved',
        'notDetermined',
        'unsupported',
        'weird'
      ]) {
        mockUsage(<String, Object?>{'status': 'noData'}, auth: auth);
        final result =
            await ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000);
        expect(result.status, RoughUsageStatus.noData, reason: auth);
      }
    });

    test('an out-of-range day is rejected before calling native', () async {
      var calls = 0;
      _mock(_screenTime, (call) async {
        calls++;
        return <String, Object?>{};
      });
      for (final day in <int>[
        0,
        -5,
        NativeContract.minTimestampMs - 1,
        NativeContract.maxTimestampMs + 1
      ]) {
        await expectLater(ScreenTimeChannel().getRoughUsage(dayMs: day),
            _nativeError(NativeErrorCode.invalidArgument));
      }
      expect(calls, 0);
    });

    test('implausible or old-style answers are invalid responses', () async {
      for (final bad in <Object?>[
        available(60, 60), // not a range
        available(-1, 15),
        available(1500, 1600),
        <String, Object?>{...available(0, 15), 'resolution': 0},
        <String, Object?>{...available(60, 75), 'minutesAtLeast': '60'},
        <String, Object?>{...available(60, 75), 'updatedMs': -1},
        <String, Object?>{'status': 'available'}, // no numbers
        <String, Object?>{
          'status': 'noData',
          'minutesAtLeast': 0,
          'minutesBelow': 15
        }, // "no data" with numbers
        <String, Object?>{
          'status': 'notAuthorized'
        }, // Dart-only status, native must never send it
        <String, Object?>{'status': 'whatever'},
        <String, Object?>{
          'minutesAtLeast': 0,
          'minutesBelow': 15,
          'resolution': 15
        }, // old shape, no status
        42,
      ]) {
        mockUsage(bad);
        await expectLater(
            ScreenTimeChannel().getRoughUsage(dayMs: 1700000000000),
            _nativeError(NativeErrorCode.invalidResponse));
      }
    });
  });

  group('getRules', () {
    Map<String, Object?> goodRules() => <String, Object?>{
          'schema': 1,
          'dailyLimitMinutes': 120,
          'warnPercent': 80,
          'bedtime': <String, Object?>{
            'enabled': true,
            'start': '22:00',
            'end': '06:00'
          },
          'graceMinutes': <Object?>[5, 2],
          'timeZone': 'Africa/Addis_Ababa',
        };

    test('returns the saved rules', () async {
      _mock(_screenTime, (call) async {
        expect(call.method, ScreenTimeMethods.getRules);
        return goodRules();
      });
      final rules = await ScreenTimeChannel().getRules();
      expect(rules, isNotNull);
      expect(rules!.dailyLimitMinutes, 120);
      expect(rules.graceMinutes, <int>[5, 2]);
    });

    test('nothing saved is null', () async {
      _mock(_screenTime, (call) async => null);
      expect(await ScreenTimeChannel().getRules(), isNull);
    });

    test('a malformed or invalid answer is an invalid response, never a guess',
        () async {
      for (final bad in <Object?>[
        'text',
        42,
        <String, Object?>{...goodRules(), 'dailyLimitMinutes': '120'},
        <String, Object?>{...goodRules(), 'dailyLimitMinutes': 5},
        <String, Object?>{...goodRules(), 'schema': 2},
        <String, Object?>{...goodRules(), 'bedtime': 'night'},
      ]) {
        _mock(_screenTime, (call) async => bad);
        await expectLater(ScreenTimeChannel().getRules(),
            _nativeError(NativeErrorCode.invalidResponse));
      }
    });

    test('an unavailable App Group is reported as an unsupported environment',
        () async {
      _mock(_screenTime, (call) async {
        throw PlatformException(
            code: 'E_UNSUPPORTED_ENVIRONMENT', message: _secret);
      });
      await expectLater(ScreenTimeChannel().getRules(),
          _nativeError(NativeErrorCode.unsupportedEnvironment));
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

    test('LogEvent.tryParse enforces the allow-list and the data caps', () {
      expect(LogEvent.tryParse(_logEvent('monitor', 1, 'limit_reached')),
          isNotNull);
      expect(LogEvent.tryParse(_logEvent('monitor', 0, 'limit_reached')),
          isNull); // ids start at 1
      expect(
          LogEvent.tryParse(_logEvent('monitor', 1, 'unknown_type')), isNull);
      expect(LogEvent.tryParse(_logEvent('other', 1, 'limit_reached')), isNull);
      expect(
        LogEvent.tryParse(_logEvent(
            'app', 1, 'limit_reached', <String, Object?>{
          'a': '1',
          'b': '2',
          'c': '3',
          'd': '4',
          'e': '5'
        })),
        isNull,
      );
      expect(
          LogEvent.tryParse(_logEvent(
              'app', 1, 'limit_reached', <String, Object?>{'k' * 25: 'v'})),
          isNull);
      expect(
          LogEvent.tryParse(_logEvent(
              'app', 1, 'limit_reached', <String, Object?>{'k': 'v' * 65})),
          isNull);
      expect(LogEvent.tryParse(null), isNull);
    });

    test('EventCursor parses only complete, non-negative cursors', () {
      expect(
          EventCursor.tryParse(
              <String, Object?>{'monitor': 1, 'shield': 2, 'app': 3}),
          const EventCursor(monitor: 1, shield: 2, app: 3));
      expect(EventCursor.tryParse(<String, Object?>{'monitor': 1, 'shield': 2}),
          isNull);
      expect(
          EventCursor.tryParse(
              <String, Object?>{'monitor': -1, 'shield': 2, 'app': 3}),
          isNull);
      expect(
          EventCursor.tryParse(
              <String, Object?>{'monitor': '1', 'shield': 2, 'app': 3}),
          isNull);
      expect(EventCursor.tryParse(null), isNull);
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

  group('app selection', () {
    Map<String, Object?> summary() => <String, Object?>{
          'schema': 1,
          'apps': 2,
          'categories': 1,
          'sites': 0,
          'items': <Object?>[
            <String, Object?>{
              'kind': 'app',
              'label': 'TikTok',
              'starred': true
            },
            <String, Object?>{'kind': 'app', 'label': '', 'starred': false},
            <String, Object?>{
              'kind': 'category',
              'label': 'Games',
              'starred': false
            },
          ],
        };

    test(
        'presentActivityPicker sends mode and theme colors and parses the summary',
        () async {
      Object? args;
      _mock(_screenTime, (call) async {
        expect(call.method, ScreenTimeMethods.presentActivityPicker);
        args = call.arguments;
        return summary();
      });
      final result = await ScreenTimeChannel().presentActivityPicker(
          mode: AppSetupMode.settings, theme: SageColors.current);
      final map = args! as Map;
      expect(map['mode'], 'settings');
      expect(map['fresh'], isFalse);
      expect(map['knownNames'], isEmpty);
      final theme = map['theme'] as Map;
      expect(
          theme.keys,
          containsAll(<String>[
            'bg',
            'card',
            'line',
            'text',
            'sub',
            'gold',
            'ink',
            'dark'
          ]));
      expect(theme['bg'], isA<int>());
      expect(theme['dark'], isA<bool>());
      expect(result!.apps, 2);
      expect(result.starredLabels, <String>['TikTok']);
      expect(result.namedLabels, <String>['TikTok', 'Games']);
    });

    test('known names are cleaned before they reach native, and fresh is sent',
        () async {
      Object? args;
      _mock(_screenTime, (call) async {
        args = call.arguments;
        return null;
      });
      await ScreenTimeChannel().presentActivityPicker(
          mode: AppSetupMode.repick,
          theme: SageColors.current,
          knownNames: <String>['TikTok', 'tiktok', r'Bad$', 'a', ' YouTube '],
          fresh: true);
      final map = args! as Map;
      expect(map['mode'], 'repick');
      expect(map['fresh'], isTrue);
      expect(map['knownNames'], <String>['TikTok', 'YouTube']);
    });

    test('a cancelled sheet returns null', () async {
      _mock(_screenTime, (call) async => null);
      expect(
          await ScreenTimeChannel().presentActivityPicker(
              mode: AppSetupMode.onboarding, theme: SageColors.current),
          isNull);
    });

    test('rapid repeated calls share one native call', () async {
      var calls = 0;
      final gate = Completer<Object?>();
      _mock(_screenTime, (call) {
        calls++;
        return gate.future;
      });
      final channel = ScreenTimeChannel();
      final a = channel.presentActivityPicker(
          mode: AppSetupMode.onboarding, theme: SageColors.current);
      final b = channel.presentActivityPicker(
          mode: AppSetupMode.onboarding, theme: SageColors.current);
      gate.complete(summary());
      expect((await a)!.total, 3);
      expect((await b)!.total, 3);
      expect(calls, 1);
    });

    test('notAuthorized is passed on as a typed error', () async {
      _mock(
          _screenTime,
          (call) async => throw PlatformException(
              code: 'E_NOT_AUTHORIZED', message: _secret));
      await expectLater(
          ScreenTimeChannel().presentActivityPicker(
              mode: AppSetupMode.onboarding, theme: SageColors.current),
          _nativeError(NativeErrorCode.notAuthorized));
    });

    test('a malformed summary is an invalid response', () async {
      _mock(_screenTime,
          (call) async => <String, Object?>{'schema': 1, 'apps': 5});
      await expectLater(ScreenTimeChannel().getSelectionSummary(),
          _nativeError(NativeErrorCode.invalidResponse));
    });

    test('getSelectionSummary returns null when nothing is saved', () async {
      _mock(_screenTime, (call) async {
        expect(call.arguments, isNull);
        return null;
      });
      expect(await ScreenTimeChannel().getSelectionSummary(), isNull);
    });

    test('clearSelection accepts only true', () async {
      _mock(_screenTime, (call) async => true);
      await ScreenTimeChannel().clearSelection();
      _mock(_screenTime, (call) async => 'yes');
      await expectLater(ScreenTimeChannel().clearSelection(),
          _nativeError(NativeErrorCode.invalidResponse));
    });

    test('the fake repository never opens anything', () async {
      final fake = FakeScreenTimeRepository();
      expect(fake.isNative, isFalse);
      expect(
          await fake.presentAppSetup(
              mode: AppSetupMode.onboarding, theme: SageColors.current),
          isNull);
      expect(await fake.getAppSelection(), isNull);
    });
  });
}

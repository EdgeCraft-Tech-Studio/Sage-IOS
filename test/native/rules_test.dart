import 'package:flutter_test/flutter_test.dart';
import 'package:sage/core/native/models/rules.dart';

// These tests mirror ios/SharedTests/RulesTests.swift: same limits, same boundaries, same order of checks.

Rules _valid({
  int schema = 1,
  int limit = 120,
  int warn = 80,
  RulesBedtime bedtime =
      const RulesBedtime(enabled: true, start: '22:00', end: '06:00'),
  List<int> grace = const <int>[5, 2],
  String zone = 'UTC',
}) =>
    Rules(
      schema: schema,
      dailyLimitMinutes: limit,
      warnPercent: warn,
      bedtime: bedtime,
      graceMinutes: grace,
      timeZone: zone,
    );

Matcher _fails(RulesErrorCode code) =>
    throwsA(isA<RulesValidationError>().having((e) => e.code, 'code', code));

Map<String, Object?> _validMap() => <String, Object?>{
      'schema': 1,
      'dailyLimitMinutes': 120,
      'warnPercent': 80,
      'bedtime': <String, Object?>{
        'enabled': true,
        'start': '22:00',
        'end': '06:00'
      },
      'graceMinutes': <Object?>[5, 2],
      'timeZone': 'UTC',
    };

void main() {
  test('valid rules pass', () {
    expect(() => _valid().validate(), returnsNormally);
    expect(() => Rules.standard(timeZone: 'Africa/Addis_Ababa').validate(),
        returnsNormally);
  });

  test('schema must be one', () {
    expect(() => _valid(schema: 0).validate(),
        _fails(RulesErrorCode.unsupportedSchema));
    expect(() => _valid(schema: 2).validate(),
        _fails(RulesErrorCode.unsupportedSchema));
    expect(() => _valid(schema: 1).validate(), returnsNormally);
  });

  test('daily limit boundaries', () {
    expect(() => _valid(limit: 14).validate(),
        _fails(RulesErrorCode.dailyLimitOutOfRange));
    expect(() => _valid(limit: 15).validate(), returnsNormally);
    expect(() => _valid(limit: 720).validate(), returnsNormally);
    expect(() => _valid(limit: 721).validate(),
        _fails(RulesErrorCode.dailyLimitOutOfRange));
    expect(() => _valid(limit: -1).validate(),
        _fails(RulesErrorCode.dailyLimitOutOfRange));
  });

  test('warn percent boundaries', () {
    expect(() => _valid(warn: 49).validate(),
        _fails(RulesErrorCode.warnPercentOutOfRange));
    expect(() => _valid(warn: 50).validate(), returnsNormally);
    expect(() => _valid(warn: 95).validate(), returnsNormally);
    expect(() => _valid(warn: 96).validate(),
        _fails(RulesErrorCode.warnPercentOutOfRange));
  });

  test('grace entry count boundaries', () {
    expect(() => _valid(grace: const <int>[]).validate(), returnsNormally);
    expect(
        () => _valid(grace: const <int>[5, 2, 1]).validate(), returnsNormally);
    expect(() => _valid(grace: const <int>[5, 2, 1, 1]).validate(),
        _fails(RulesErrorCode.tooManyGraceEntries));
  });

  test('grace value boundaries', () {
    expect(() => _valid(grace: const <int>[0]).validate(),
        _fails(RulesErrorCode.graceMinutesOutOfRange));
    expect(() => _valid(grace: const <int>[1]).validate(), returnsNormally);
    expect(() => _valid(grace: const <int>[30]).validate(), returnsNormally);
    expect(() => _valid(grace: const <int>[31]).validate(),
        _fails(RulesErrorCode.graceMinutesOutOfRange));
    expect(() => _valid(grace: const <int>[5, -2]).validate(),
        _fails(RulesErrorCode.graceMinutesOutOfRange));
  });

  test('bedtime parsing boundaries', () {
    expect(Rules.minuteOfDay('00:00'), 0);
    expect(Rules.minuteOfDay('23:59'), 23 * 60 + 59);
    expect(Rules.minuteOfDay('06:05'), 6 * 60 + 5);
    for (final bad in <String>[
      '24:00',
      '23:60',
      '9:00',
      '09:0',
      '0900',
      '09-00',
      'ab:cd',
      '',
      ' 09:00',
      '09:00 ',
      '09:000',
      '٠٩:٠٠',
      '+9:00'
    ]) {
      expect(Rules.minuteOfDay(bad), isNull, reason: bad);
    }
  });

  test('an invalid bedtime time is rejected even when bedtime is disabled', () {
    expect(
      () => _valid(
              bedtime: const RulesBedtime(
                  enabled: false, start: '25:00', end: '06:00'))
          .validate(),
      _fails(RulesErrorCode.invalidBedtimeTime),
    );
    expect(
      () => _valid(
              bedtime: const RulesBedtime(
                  enabled: false, start: '22:00', end: '6:00'))
          .validate(),
      _fails(RulesErrorCode.invalidBedtimeTime),
    );
  });

  test('bedtime start and end must differ', () {
    expect(
      () => _valid(
              bedtime: const RulesBedtime(
                  enabled: true, start: '22:00', end: '22:00'))
          .validate(),
      _fails(RulesErrorCode.bedtimeTimesEqual),
    );
    expect(
      () => _valid(
              bedtime: const RulesBedtime(
                  enabled: true, start: '00:00', end: '00:00'))
          .validate(),
      _fails(RulesErrorCode.bedtimeTimesEqual),
    );
    expect(
      () => _valid(
              bedtime: const RulesBedtime(
                  enabled: true, start: '22:00', end: '22:01'))
          .validate(),
      returnsNormally,
    );
  });

  test('time zone shape (Swift makes the authoritative database check)', () {
    for (final good in <String>[
      'UTC',
      'Africa/Addis_Ababa',
      'America/New_York',
      'America/Argentina/Buenos_Aires',
      'Etc/GMT+3'
    ]) {
      expect(() => _valid(zone: good).validate(), returnsNormally,
          reason: good);
    }
    for (final bad in <String>[
      '',
      'not a zone',
      '/UTC',
      'UTC/',
      'A//B',
      '1abc',
      '../etc',
      'a' * 65
    ]) {
      expect(() => _valid(zone: bad).validate(),
          _fails(RulesErrorCode.invalidTimeZone),
          reason: bad);
    }
  });

  test('checks run in the same order as Swift', () {
    final everythingWrong = Rules(
      schema: 2,
      dailyLimitMinutes: 1,
      warnPercent: 1,
      bedtime: const RulesBedtime(enabled: true, start: 'x', end: 'x'),
      graceMinutes: const <int>[0, 0, 0, 0],
      timeZone: '',
    );
    expect(() => everythingWrong.validate(),
        _fails(RulesErrorCode.unsupportedSchema));
  });

  test('graceMinutes cannot be changed after the rules are created', () {
    final source = <int>[5, 2];
    final rules = _valid(grace: source);
    source.add(99);
    expect(rules.graceMinutes, <int>[5, 2]);
    expect(() => rules.graceMinutes.add(1), throwsUnsupportedError);
  });

  test('toMap has exactly the keys the Swift side reads', () {
    final map = _valid().toMap();
    expect(map.keys.toSet(), <String>{
      'schema',
      'dailyLimitMinutes',
      'warnPercent',
      'bedtime',
      'graceMinutes',
      'timeZone'
    });
    expect((map['bedtime'] as Map<String, Object>).keys.toSet(),
        <String>{'enabled', 'start', 'end'});
    expect(map['graceMinutes'], <int>[5, 2]);
  });

  test('fromMap round trips and ignores unknown fields', () {
    expect(Rules.fromMap(_valid().toMap()), _valid());
    final withExtras = _validMap()
      ..['futureField'] = <String, Object?>{'x': 1}
      ..['bedtime'] = <String, Object?>{
        'enabled': true,
        'start': '22:00',
        'end': '06:00',
        'futureBedtimeField': 5
      };
    expect(Rules.fromMap(withExtras), _valid());
  });

  test('fromMap rejects wrong types and missing fields', () {
    expect(() => Rules.fromMap(null), _fails(RulesErrorCode.malformed));
    expect(() => Rules.fromMap('text'), _fails(RulesErrorCode.malformed));
    expect(() => Rules.fromMap(<String, Object?>{}),
        _fails(RulesErrorCode.malformed));
    expect(() => Rules.fromMap(_validMap()..['schema'] = '1'),
        _fails(RulesErrorCode.malformed));
    expect(() => Rules.fromMap(_validMap()..['dailyLimitMinutes'] = 120.5),
        _fails(RulesErrorCode.malformed));
    expect(() => Rules.fromMap(_validMap()..remove('bedtime')),
        _fails(RulesErrorCode.malformed));
    expect(
        () => Rules.fromMap(_validMap()..['graceMinutes'] = <Object?>[5, '2']),
        _fails(RulesErrorCode.malformed));
    expect(
        () => Rules.fromMap(
            _validMap()..['graceMinutes'] = List<Object?>.filled(17, 1)),
        _fails(RulesErrorCode.malformed));
    expect(
      () => Rules.fromMap(_validMap()
        ..['bedtime'] = <String, Object?>{
          'enabled': 1,
          'start': '22:00',
          'end': '06:00'
        }),
      _fails(RulesErrorCode.malformed),
    );
  });

  test('fromMap validates the values after parsing', () {
    expect(() => Rules.fromMap(_validMap()..['dailyLimitMinutes'] = 5),
        _fails(RulesErrorCode.dailyLimitOutOfRange));
  });

  test('error text is predefined and never contains values', () {
    for (final code in RulesErrorCode.values) {
      final error = RulesValidationError(code);
      expect(error.userMessage, isNotEmpty);
      expect(error.toString(), 'RulesValidationError(${code.name})');
    }
  });
}

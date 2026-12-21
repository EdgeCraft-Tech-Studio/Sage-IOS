import 'package:flutter/foundation.dart';
import 'package:sage/core/native/native_models.dart' show nativeStringMap;

/// Why rules were refused. The first nine mirror the Swift RulesError cases (same checks, same order).
/// `rejectedByNative` exists only in Dart: the native side refused rules that passed the Dart checks.
enum RulesErrorCode {
  unsupportedSchema,
  dailyLimitOutOfRange,
  warnPercentOutOfRange,
  tooManyGraceEntries,
  graceMinutesOutOfRange,
  invalidBedtimeTime,
  bedtimeTimesEqual,
  invalidTimeZone,
  malformed,
  rejectedByNative,
}

/// Thrown when rules are invalid. It carries only a code, never the rejected values.
class RulesValidationError implements Exception {
  const RulesValidationError(this.code);

  final RulesErrorCode code;

  /// Short, predefined text that is safe to show to users.
  String get userMessage {
    switch (code) {
      case RulesErrorCode.unsupportedSchema:
        return 'These settings are from a different version of the app.';
      case RulesErrorCode.dailyLimitOutOfRange:
        return 'Choose a daily limit between 15 minutes and 12 hours.';
      case RulesErrorCode.warnPercentOutOfRange:
        return 'Choose a warning between 50% and 95% of your limit.';
      case RulesErrorCode.tooManyGraceEntries:
        return 'You can have at most three grace periods.';
      case RulesErrorCode.graceMinutesOutOfRange:
        return 'Each grace period must be between 1 and 30 minutes.';
      case RulesErrorCode.invalidBedtimeTime:
        return 'Choose valid bedtime times.';
      case RulesErrorCode.bedtimeTimesEqual:
        return 'Bedtime start and end must be different.';
      case RulesErrorCode.invalidTimeZone:
        return 'The time zone is not valid.';
      case RulesErrorCode.malformed:
      case RulesErrorCode.rejectedByNative:
        return 'Those settings could not be saved. Please check them and try again.';
    }
  }

  @override
  String toString() => 'RulesValidationError(${code.name})';
}

@immutable
class RulesBedtime {
  const RulesBedtime(
      {required this.enabled, required this.start, required this.end});

  final bool enabled;

  /// "HH:mm", 24-hour.
  final String start;

  /// "HH:mm", 24-hour.
  final String end;

  Map<String, Object> toMap() =>
      <String, Object>{'enabled': enabled, 'start': start, 'end': end};

  @override
  bool operator ==(Object other) =>
      other is RulesBedtime &&
      other.enabled == enabled &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(enabled, start, end);
}

/// The user's daily rules. Same limits as the Swift side (ios/Runner/Shared/Rules.swift).
/// Swift is authoritative: for example only Swift can check that a time zone really exists, while Dart
/// checks its shape.
@immutable
class Rules {
  Rules({
    required this.schema,
    required this.dailyLimitMinutes,
    required this.warnPercent,
    required this.bedtime,
    required List<int> graceMinutes,
    required this.timeZone,
  }) : graceMinutes = List<int>.unmodifiable(graceMinutes);

  /// Starting rules. PROVISIONAL: the 80% warning, the 5- and 2-minute graces and the bedtime defaults are
  /// NOT confirmed client requirements (see PROJECT_STATE.md, "Pending client decisions"). They are plain
  /// data, so changing them is a one-line change here and needs no native change.
  /// Sensible starting rules. [timeZone] must be a valid IANA identifier such as "Africa/Addis_Ababa".
  factory Rules.standard(
          {required String timeZone, int dailyLimitMinutes = 120}) =>
      Rules(
        schema: currentSchema,
        dailyLimitMinutes: dailyLimitMinutes,
        warnPercent: 80,
        bedtime:
            const RulesBedtime(enabled: false, start: '22:00', end: '06:00'),
        graceMinutes: const <int>[5, 2],
        timeZone: timeZone,
      );

  /// Safe parsing of a map (for example one read back from storage). Throws [RulesValidationError].
  factory Rules.fromMap(Object? raw) {
    const malformed = RulesValidationError(RulesErrorCode.malformed);
    final m = nativeStringMap(raw);
    if (m == null) throw malformed;
    final schema = m['schema'];
    final limit = m['dailyLimitMinutes'];
    final warn = m['warnPercent'];
    final bedtimeMap = nativeStringMap(m['bedtime']);
    final graceRaw = m['graceMinutes'];
    final zone = m['timeZone'];
    if (schema is! int ||
        limit is! int ||
        warn is! int ||
        bedtimeMap == null ||
        graceRaw is! List ||
        zone is! String) {
      throw malformed;
    }
    final enabled = bedtimeMap['enabled'];
    final start = bedtimeMap['start'];
    final end = bedtimeMap['end'];
    if (enabled is! bool || start is! String || end is! String) throw malformed;
    if (graceRaw.length > 16) throw malformed; // bounded work before validation
    final grace = <int>[];
    for (final item in graceRaw) {
      if (item is! int) throw malformed;
      grace.add(item);
    }
    final rules = Rules(
      schema: schema,
      dailyLimitMinutes: limit,
      warnPercent: warn,
      bedtime: RulesBedtime(enabled: enabled, start: start, end: end),
      graceMinutes: grace,
      timeZone: zone,
    );
    rules.validate();
    return rules;
  }

  static const int currentSchema = 1;
  static const int minDailyLimitMinutes = 15;
  static const int maxDailyLimitMinutes = 720;
  static const int minWarnPercent = 50;
  static const int maxWarnPercent = 95;
  static const int maxGraceEntries = 3;
  static const int minGraceMinutes = 1;
  static const int maxGraceMinutes = 30;
  static const int maxTimeZoneLength = 64;

  /// Shape of an IANA identifier, for example UTC, Africa/Addis_Ababa, America/Argentina/Buenos_Aires.
  static final RegExp _zoneShape =
      RegExp(r'^[A-Za-z][A-Za-z0-9_+\-]*(/[A-Za-z0-9_+\-]+)*$');

  final int schema;
  final int dailyLimitMinutes;
  final int warnPercent;
  final RulesBedtime bedtime;
  final List<int> graceMinutes;
  final String timeZone;

  /// Checks every rule, in the same order as Swift, and throws [RulesValidationError] for the first problem.
  void validate() {
    if (schema != currentSchema)
      throw const RulesValidationError(RulesErrorCode.unsupportedSchema);
    if (dailyLimitMinutes < minDailyLimitMinutes ||
        dailyLimitMinutes > maxDailyLimitMinutes) {
      throw const RulesValidationError(RulesErrorCode.dailyLimitOutOfRange);
    }
    if (warnPercent < minWarnPercent || warnPercent > maxWarnPercent) {
      throw const RulesValidationError(RulesErrorCode.warnPercentOutOfRange);
    }
    if (graceMinutes.length > maxGraceEntries) {
      throw const RulesValidationError(RulesErrorCode.tooManyGraceEntries);
    }
    for (final grace in graceMinutes) {
      if (grace < minGraceMinutes || grace > maxGraceMinutes) {
        throw const RulesValidationError(RulesErrorCode.graceMinutesOutOfRange);
      }
    }
    final start = minuteOfDay(bedtime.start);
    final end = minuteOfDay(bedtime.end);
    if (start == null || end == null)
      throw const RulesValidationError(RulesErrorCode.invalidBedtimeTime);
    if (start == end)
      throw const RulesValidationError(RulesErrorCode.bedtimeTimesEqual);
    if (!hasValidTimeZoneShape(timeZone))
      throw const RulesValidationError(RulesErrorCode.invalidTimeZone);
  }

  /// Strict "HH:mm": exactly five characters, ASCII digits, hour 0...23, minute 0...59.
  static int? minuteOfDay(String text) {
    if (text.length != 5 || text.codeUnitAt(2) != 0x3A)
      return null; // 0x3A is ":"
    int? digit(int unit) => (unit >= 0x30 && unit <= 0x39) ? unit - 0x30 : null;
    final h1 = digit(text.codeUnitAt(0));
    final h2 = digit(text.codeUnitAt(1));
    final m1 = digit(text.codeUnitAt(3));
    final m2 = digit(text.codeUnitAt(4));
    if (h1 == null || h2 == null || m1 == null || m2 == null) return null;
    final hour = h1 * 10 + h2;
    final minute = m1 * 10 + m2;
    if (hour > 23 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// Dart cannot check the time zone database (no package is allowed), so it checks the shape only.
  /// Swift makes the authoritative check with TimeZone(identifier:).
  static bool hasValidTimeZoneShape(String value) =>
      value.isNotEmpty &&
      value.length <= maxTimeZoneLength &&
      _zoneShape.hasMatch(value);

  /// The map sent to the native side. Call [validate] first (ScreenTimeChannel.saveRules does).
  Map<String, Object> toMap() => <String, Object>{
        'schema': schema,
        'dailyLimitMinutes': dailyLimitMinutes,
        'warnPercent': warnPercent,
        'bedtime': bedtime.toMap(),
        'graceMinutes': graceMinutes,
        'timeZone': timeZone,
      };

  @override
  bool operator ==(Object other) =>
      other is Rules &&
      other.schema == schema &&
      other.dailyLimitMinutes == dailyLimitMinutes &&
      other.warnPercent == warnPercent &&
      other.bedtime == bedtime &&
      listEquals(other.graceMinutes, graceMinutes) &&
      other.timeZone == timeZone;

  @override
  int get hashCode => Object.hash(schema, dailyLimitMinutes, warnPercent,
      bedtime, Object.hashAll(graceMinutes), timeZone);
}

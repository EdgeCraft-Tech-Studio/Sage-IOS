import 'package:flutter/foundation.dart';
import 'package:sage/core/native/native_models.dart' show nativeStringMap;

/// Which process wrote an event. Mirrors the Swift EventWriter.
enum LogWriter {
  monitor('monitor'),
  shield('shield'),
  app('app');

  const LogWriter(this.wire);
  final String wire;

  static LogWriter? parse(Object? raw) {
    if (raw is String) {
      for (final value in LogWriter.values) {
        if (value.wire == raw) return value;
      }
    }
    return null;
  }
}

/// The closed list of event types the native log may contain. Mirrors the Swift EventType.
class LogEventTypes {
  LogEventTypes._();

  static const Set<String> all = <String>{
    'limit_warning',
    'limit_reached',
    'bedtime_started',
    'bedtime_ended',
    'grace_requested',
    'breath_requested',
    'shield_button',
    'authorization_changed',
    'monitoring_repaired',
  };
}

/// "The last event id I have seen" for each writer. Ids are only comparable within one writer.
@immutable
class EventCursor {
  const EventCursor(
      {required this.monitor, required this.shield, required this.app});

  static const EventCursor zero = EventCursor(monitor: 0, shield: 0, app: 0);

  final int monitor;
  final int shield;
  final int app;

  Map<String, Object> toMap() =>
      <String, Object>{'monitor': monitor, 'shield': shield, 'app': app};

  /// Returns null unless all three ids are present and not negative.
  static EventCursor? tryParse(Object? raw) {
    final m = nativeStringMap(raw);
    if (m == null) return null;
    final monitor = m['monitor'];
    final shield = m['shield'];
    final app = m['app'];
    if (monitor is! int || shield is! int || app is! int) return null;
    if (monitor < 0 || shield < 0 || app < 0) return null;
    return EventCursor(monitor: monitor, shield: shield, app: app);
  }

  @override
  bool operator ==(Object other) =>
      other is EventCursor &&
      other.monitor == monitor &&
      other.shield == shield &&
      other.app == app;

  @override
  int get hashCode => Object.hash(monitor, shield, app);

  @override
  String toString() =>
      'EventCursor(monitor: $monitor, shield: $shield, app: $app)';
}

/// One event read from the shared log. It never contains personal data: native keeps only the fields of each
/// event type's schema (a few numbers or fixed words), and this class caps the size again.
@immutable
class LogEvent {
  const LogEvent(
      {required this.writer,
      required this.id,
      required this.tsMs,
      required this.type,
      required this.data});

  final LogWriter writer;
  final int id;
  final int tsMs;
  final String type;
  final Map<String, String> data;

  /// Never throws. Returns null for anything that is not a well-formed event.
  static LogEvent? tryParse(Object? raw) {
    try {
      final m = nativeStringMap(raw);
      if (m == null) return null;
      final writer = LogWriter.parse(m['writer']);
      final id = m['id'];
      final ts = m['ts'];
      final type = m['type'];
      if (writer == null || id is! int || id < 1 || ts is! int || ts < 0)
        return null;
      if (type is! String || !LogEventTypes.all.contains(type)) return null;
      final dataMap = nativeStringMap(m['data']);
      if (dataMap == null || dataMap.length > 4) return null;
      final clean = <String, String>{};
      for (final entry in dataMap.entries) {
        final value = entry.value;
        if (value is! String ||
            entry.key.isEmpty ||
            entry.key.length > 24 ||
            value.length > 64) return null;
        clean[entry.key] = value;
      }
      return LogEvent(
          writer: writer,
          id: id,
          tsMs: ts,
          type: type,
          data: Map<String, String>.unmodifiable(clean));
    } catch (_) {
      return null;
    }
  }

  @override
  String toString() => 'LogEvent(${writer.wire} #$id $type)';
}

/// The answer to readEvents: new events (oldest first) and the cursor to use next time.
///
/// [eventsMissed] is true when events may have been lost before this read: the native log was reset,
/// wiped or corrupt, or it wrapped around while the app was away. The events returned are still correct.
/// Anything derived from earlier events (for example "the limit was reached today") should then be
/// re-checked from the rules and the rough usage, not assumed.
@immutable
class EventBatch {
  EventBatch(
      {required List<LogEvent> events,
      required this.cursor,
      required this.eventsMissed})
      : events = List<LogEvent>.unmodifiable(events);

  final List<LogEvent> events;
  final EventCursor cursor;
  final bool eventsMissed;
}

/// Whether a rough-usage estimate exists, and why not.
enum RoughUsageStatus {
  /// Monitoring reported for today. The numbers are a lower bound ("at least"), never exact.
  available,

  /// Nothing was recorded for today. This is NOT "low usage": nothing can be said about the use.
  noData,

  /// Dart only, never sent by native: Screen Time access was refused, so no estimate can be trusted.
  notAuthorized,
}

/// An approximation of today's use of the chosen apps. It is NEVER exact.
/// When [status] is [RoughUsageStatus.available]: "at least [minutesAtLeast], and less than
/// [minutesBelow]", with a precision of [resolution] minutes, last updated at [updatedMs].
/// For every other status there are no numbers: show "unavailable", never "0".
@immutable
class RoughUsageResult {
  const RoughUsageResult.available({
    required int this.minutesAtLeast,
    required int this.minutesBelow,
    required int this.resolution,
    required int this.updatedMs,
  }) : status = RoughUsageStatus.available;

  const RoughUsageResult.noData()
      : status = RoughUsageStatus.noData,
        minutesAtLeast = null,
        minutesBelow = null,
        resolution = null,
        updatedMs = null;

  const RoughUsageResult.notAuthorized()
      : status = RoughUsageStatus.notAuthorized,
        minutesAtLeast = null,
        minutesBelow = null,
        resolution = null,
        updatedMs = null;

  final RoughUsageStatus status;
  final int? minutesAtLeast;
  final int? minutesBelow;
  final int? resolution;
  final int? updatedMs;

  bool get isAvailable => status == RoughUsageStatus.available;

  /// Parses the native answer. Native sends only "available" or "noData"; anything else, or numbers
  /// that do not make sense, returns null (the caller reports an invalid response).
  static RoughUsageResult? tryParse(Object? raw) {
    final m = nativeStringMap(raw);
    if (m == null) return null;
    final status = m['status'];
    if (status == 'noData') {
      const numbers = <String>[
        'minutesAtLeast',
        'minutesBelow',
        'resolution',
        'updatedMs'
      ];
      if (numbers.any(m.containsKey))
        return null; // "no data" must not carry numbers
      return const RoughUsageResult.noData();
    }
    if (status != 'available') return null;
    final atLeast = m['minutesAtLeast'];
    final below = m['minutesBelow'];
    final resolution = m['resolution'];
    final updated = m['updatedMs'];
    if (atLeast is! int ||
        below is! int ||
        resolution is! int ||
        updated is! int) return null;
    if (atLeast < 0 || atLeast > 1440) return null;
    if (below <= atLeast || below > 1441) return null;
    if (resolution < 1 || resolution > 120) return null;
    if (updated < 0) return null;
    return RoughUsageResult.available(
      minutesAtLeast: atLeast,
      minutesBelow: below,
      resolution: resolution,
      updatedMs: updated,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RoughUsageResult &&
      other.status == status &&
      other.minutesAtLeast == minutesAtLeast &&
      other.minutesBelow == minutesBelow &&
      other.resolution == resolution &&
      other.updatedMs == updatedMs;

  @override
  int get hashCode =>
      Object.hash(status, minutesAtLeast, minutesBelow, resolution, updatedMs);

  @override
  String toString() => isAvailable
      ? 'RoughUsageResult(at least $minutesAtLeast, below $minutesBelow, step $resolution)'
      : 'RoughUsageResult(${status.name})';
}

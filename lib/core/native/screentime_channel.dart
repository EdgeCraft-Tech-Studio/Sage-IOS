import 'dart:async';
import 'package:flutter/services.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/core/native/models/native_results.dart';
import 'package:sage/core/native/models/rules.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// Dart side of the Screen Time bridge (channels sage/screentime and sage/screentime/events).
/// Call it only when [nativeActive] is true. Every call has a timeout and throws only
/// [NativeException] (or [RulesValidationError] for invalid rules).
class ScreenTimeChannel {
  ScreenTimeChannel({
    MethodChannel? methodChannel,
    Stream<dynamic> Function()?
        rawEventSource, // test seam: replaces the real event channel
    this.callTimeout = const Duration(seconds: 10),
    this.authPromptTimeout = const Duration(seconds: 120),
    this.pickerTimeout = const Duration(minutes: 30),
  })  : _method = methodChannel ??
            const MethodChannel(NativeContract.screenTimeChannel),
        _rawEventSource = rawEventSource ?? _platformEvents;

  static Stream<dynamic> _platformEvents() =>
      const EventChannel(NativeContract.screenTimeEvents)
          .receiveBroadcastStream();

  static const int defaultEventLimit = 100;
  static const int maxEventLimit = 200;

  final MethodChannel _method;
  final Stream<dynamic> Function() _rawEventSource;
  final Duration callTimeout;

  /// requestAuthorization waits for the user to read Apple's sheet, so it gets a longer timeout.
  /// A Dart timeout does NOT cancel the request in Swift.
  final Duration authPromptTimeout;

  /// The app-setup sheet stays open while the user picks and names apps, so it gets a long timeout.
  /// A Dart timeout does NOT close the sheet in Swift.
  final Duration pickerTimeout;

  Future<NativeAuthStatus>? _authInFlight;
  Future<AppSelectionSummary?>? _pickerInFlight;

  /// One shared, lazily created stream. Safe to listen to many times.
  /// Malformed events are dropped; stream errors reach the listener as sanitized [NativeException]s.
  late final Stream<NativeEvent> events = parseNativeEvents(_rawEventSource());

  Future<Object?> _call(String method,
          {Object? arguments, Duration? timeout}) =>
      invokeNative(_method, method,
          arguments: arguments, timeout: timeout ?? callTimeout);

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

  /// Saves the rules in the shared storage.
  /// The rules are validated here FIRST: invalid rules throw [RulesValidationError] and never reach native.
  /// If the native side still refuses them, that also becomes a [RulesValidationError] (rejectedByNative).
  Future<void> saveRules(Rules rules) async {
    rules.validate();
    try {
      final result =
          await _call(ScreenTimeMethods.saveRules, arguments: rules.toMap());
      if (result != true) {
        throw const NativeException(NativeErrorCode.invalidResponse,
            method: ScreenTimeMethods.saveRules);
      }
    } on NativeException catch (e) {
      if (e.code == NativeErrorCode.invalidArgument) {
        throw const RulesValidationError(RulesErrorCode.rejectedByNative);
      }
      rethrow;
    }
  }

  /// The rules saved in native storage, or null when nothing valid is saved (never saved, corrupt, or no
  /// longer valid). A malformed answer is an invalid response, never a guess.
  Future<Rules?> getRules() async {
    final raw = await _call(ScreenTimeMethods.getRules);
    if (raw == null) return null;
    try {
      return Rules.fromMap(raw);
    } on RulesValidationError {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.getRules);
    }
  }

  /// Reads events newer than [afterCursor] from the three native logs (monitor, shield, app).
  /// Malformed events are dropped; the returned cursor is the one to pass next time.
  Future<EventBatch> readEvents(
      {EventCursor afterCursor = EventCursor.zero,
      int limit = defaultEventLimit}) async {
    if (limit < 1 || limit > maxEventLimit) {
      throw const NativeException(NativeErrorCode.invalidArgument,
          method: ScreenTimeMethods.readEvents);
    }
    final m = nativeStringMap(await _call(
      ScreenTimeMethods.readEvents,
      arguments: <String, Object>{
        'afterCursor': afterCursor.toMap(),
        'limit': limit
      },
    ));
    final cursor = EventCursor.tryParse(m?['cursor']);
    final rawEvents = m?['events'];
    final missed = m?['eventsMissed'];
    if (m == null ||
        cursor == null ||
        rawEvents is! List ||
        rawEvents.length > maxEventLimit ||
        missed is! bool) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.readEvents);
    }
    final parsed = <LogEvent>[];
    for (final item in rawEvents) {
      final event = LogEvent.tryParse(item);
      if (event == null) {
        nativeLog('malformed log event dropped');
        continue;
      }
      parsed.add(event);
    }
    return EventBatch(events: parsed, cursor: cursor, eventsMissed: missed);
  }

  /// A rough, never exact, estimate of today's use of the chosen apps. [dayMs] is any timestamp of the day.
  ///
  /// The status says whether there is an estimate at all:
  /// - [RoughUsageStatus.notAuthorized]: Screen Time access was refused (only a definite "denied" counts;
  ///   "not determined" can be stale, so it does not block). Native is not asked.
  /// - [RoughUsageStatus.noData]: native has no record for today (monitoring has not reported).
  /// - [RoughUsageStatus.available]: a lower bound with its last-update time.
  /// A caller must never show "noData" or "notAuthorized" as zero usage.
  Future<RoughUsageResult> getRoughUsage({required int dayMs}) async {
    if (dayMs < NativeContract.minTimestampMs ||
        dayMs > NativeContract.maxTimestampMs) {
      throw const NativeException(NativeErrorCode.invalidArgument,
          method: ScreenTimeMethods.getRoughUsage);
    }
    if (await getAuthorizationStatus() == NativeAuthStatus.denied) {
      return const RoughUsageResult.notAuthorized();
    }
    final result = RoughUsageResult.tryParse(await _call(
      ScreenTimeMethods.getRoughUsage,
      arguments: <String, Object>{'dayMs': dayMs},
    ));
    if (result == null) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.getRoughUsage);
    }
    return result;
  }

  /// Opens the native app-setup sheet (Apple's picker, then name + star each pick).
  /// [knownNames]: names used before, shown as one-tap chips (invalid ones are dropped here).
  /// [fresh]: start with an empty picker (after Screen Time access was off).
  /// Returns the saved selection, or null when the user cancelled.
  /// Needs Screen Time access: otherwise throws [NativeException] with code notAuthorized.
  /// Rapid repeated taps share the same in-flight call, so only one sheet can ever open.
  Future<AppSelectionSummary?> presentActivityPicker({
    required AppSetupMode mode,
    required SageColors theme,
    List<String> knownNames = const <String>[],
    bool fresh = false,
  }) =>
      _pickerInFlight ??= _presentActivityPicker(mode, theme, knownNames, fresh)
          .whenComplete(() => _pickerInFlight = null);

  Future<AppSelectionSummary?> _presentActivityPicker(AppSetupMode mode,
      SageColors theme, List<String> knownNames, bool fresh) async {
    final raw = await _call(
      ScreenTimeMethods.presentActivityPicker,
      arguments: <String, Object>{
        'mode': mode.wire,
        'theme': nativeThemeArgs(theme),
        'knownNames': AppLabelRules.cleanList(knownNames),
        'fresh': fresh,
      },
      timeout: pickerTimeout,
    );
    if (raw == null) return null; // cancelled
    final summary = AppSelectionSummary.tryParse(raw);
    if (summary == null) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.presentActivityPicker);
    }
    return summary;
  }

  /// The saved selection, or null when nothing (usable) is saved.
  Future<AppSelectionSummary?> getSelectionSummary() async {
    final raw = await _call(ScreenTimeMethods.getSelectionSummary);
    if (raw == null) return null;
    final summary = AppSelectionSummary.tryParse(raw);
    if (summary == null) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.getSelectionSummary);
    }
    return summary;
  }

  /// Deletes the saved selection (tokens and names) from the phone.
  Future<void> clearSelection() async {
    if (await _call(ScreenTimeMethods.clearSelection) != true) {
      throw const NativeException(NativeErrorCode.invalidResponse,
          method: ScreenTimeMethods.clearSelection);
    }
  }

  /// Calls a contract method that is not built yet. The bridge must answer E_NOT_IMPLEMENTED
  /// (thrown here as [NativeException]). Used by the debug screen and tests.
  Future<void> probePlanned(String method) async {
    if (!ScreenTimeMethods.planned.contains(method)) {
      throw NativeException(NativeErrorCode.invalidArgument, method: method);
    }
    await _call(method);
  }
}

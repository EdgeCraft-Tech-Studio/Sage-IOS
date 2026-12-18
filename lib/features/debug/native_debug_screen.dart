import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:sage/core/native/models/native_results.dart';
import 'package:sage/core/native/models/rules.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/core/native/puck_channel.dart';
import 'package:sage/core/native/screentime_channel.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/features/debug/buzz_demo_screen.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// DEBUG ONLY. Lets you press each bridge method and see exactly what comes back.
/// Registered as a route only when showNativeDebug is true (debug builds, or a test build made with
/// --dart-define=SAGE_TEST_BUILD=true; see app.dart and native_contract.dart).
class NativeDebugScreen extends StatefulWidget {
  const NativeDebugScreen({super.key});

  @override
  State<NativeDebugScreen> createState() => _NativeDebugScreenState();
}

class _NativeDebugScreenState extends State<NativeDebugScreen> {
  final ScreenTimeRepository _repo = Get.find<ScreenTimeRepository>();

  // Direct channels for the methods the repository does not expose yet. Only created when native is allowed.
  final ScreenTimeChannel? _channel = nativeActive ? ScreenTimeChannel() : null;
  final PuckChannel? _puck = nativeActive ? PuckChannel() : null;

  final List<String> _log = <String>[];
  StreamSubscription<NativeEvent>? _sub;
  bool _busy = false;
  EventCursor _cursor = EventCursor.zero;

  @override
  void initState() {
    super.initState();
    _sub = _repo.events.listen(
      (e) => _add('EVENT #${e.id} ${e.type}'),
      onError: (Object e) => _add(
          'EVENT stream error (${e is NativeException ? e.code.name : 'unknown'})'),
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  String _stamp() {
    final t = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  void _add(String line) {
    if (!mounted) return;
    setState(() {
      _log.insert(0, '${_stamp()}  $line');
      if (_log.length > 80) _log.removeLast();
    });
  }

  /// One call at a time; every outcome is written to the log.
  Future<void> _run(String label, Future<Object?> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await job();
      _add('$label -> $result');
    } on RulesValidationError catch (e) {
      _add('$label !! rules rejected (${e.code.name})');
    } on NativeException catch (e) {
      final wire = e.code.wire;
      _add('$label !! ${e.code.name}${wire == null ? '' : ' ($wire)'}');
    } catch (e) {
      _add('$label !! unexpected ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _button(String label, VoidCallback onTap) => OutlinedButton(
        onPressed: _busy ? null : onTap,
        style: OutlinedButton.styleFrom(
            foregroundColor: T.gold,
            side: BorderSide(color: T.gold.withAlpha(120))),
        child: Text(label),
      );

  Rules _sampleRules() => Rules.standard(timeZone: 'UTC');

  /// Sends a rules map straight to Swift, SKIPPING the Dart validation, to prove that Swift refuses bad
  /// input by itself. Logs only the error code, never the native message.
  Future<String> _rawSaveToSwift(Map<String, Object> map) async {
    if (!nativeActive) return 'skipped (native disabled)';
    try {
      final answer = await const MethodChannel(NativeContract.screenTimeChannel)
          .invokeMethod<Object?>(ScreenTimeMethods.saveRules, map)
          .timeout(const Duration(seconds: 10));
      return 'UNEXPECTED: Swift accepted it ($answer)';
    } on PlatformException catch (e) {
      return e.code == 'E_INVALID_ARGUMENT'
          ? 'rejected by Swift (E_INVALID_ARGUMENT) - correct'
          : 'rejected with ${e.code}';
    }
  }

  Map<String, Object> _rawInvalidValues() =>
      <String, Object>{..._sampleRules().toMap(), 'dailyLimitMinutes': 5};

  Map<String, Object> _rawWrongTypes() => <String, Object>{
        ..._sampleRules().toMap(),
        'dailyLimitMinutes': '120', // text instead of a number
        'bedtime': <String, Object>{
          'enabled': 1,
          'start': '22:00',
          'end': '06:00'
        }, // 1 instead of true
      };

  Rules _invalidRules() => Rules(
        schema: 1,
        dailyLimitMinutes: 5, // below the 15 minute minimum
        warnPercent: 80,
        bedtime:
            const RulesBedtime(enabled: false, start: '22:00', end: '06:00'),
        graceMinutes: const <int>[5, 2],
        timeZone: 'UTC',
      );

  @override
  Widget build(BuildContext context) {
    if (!showNativeDebug) return const SizedBox.shrink();
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        title: const Text('Native bridge (debug)'),
        backgroundColor: T.bg2,
        foregroundColor: T.text,
      ),
      // Top: status + log, always visible (the log scrolls inside its own box, newest line first).
      // Bottom: the buttons, which scroll on their own. Nothing is ever pushed off screen.
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'test build: $kSageTestBuild   native active: $nativeActive   '
                'kNativeEnabled: $kNativeEnabled\n'
                'platform: ${defaultTargetPlatform.name}   repository: ${_repo.isNative ? 'native' : 'fake'}',
                style: TextStyle(color: T.sub, fontSize: 11, height: 1.5),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                height: MediaQuery.sizeOf(context).height * 0.32,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: T.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: T.line),
                ),
                child: _log.isEmpty
                    ? Text('Log is empty. Press a button below.',
                        style: TextStyle(color: T.sub, fontSize: 12))
                    : ListView.builder(
                        itemCount: _log.length,
                        itemBuilder: (_, i) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: SelectableText(
                            _log[i],
                            style: TextStyle(
                              color: i == 0 ? T.gold : T.text,
                              fontSize: 12,
                              fontFamily: 'Courier',
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _button('PUCK BUZZ DEMO',
                          () => Get.to(() => const BuzzDemoScreen())),
                      _button(
                          'Ping',
                          () => _run('ping', () async {
                                final p = await _repo.ping();
                                return 'ok=${p.ok} v=${p.bridgeVersion}';
                              })),
                      _button(
                          'Bridge info',
                          () => _run(
                              'getBridgeInfo', () => _repo.getBridgeInfo())),
                      _button(
                          'Auth status',
                          () => _run('getAuthorizationStatus',
                              () => _repo.getAuthorizationStatus())),
                      _button(
                          'Request auth',
                          () => _run('requestAuthorization',
                              () => _repo.requestAuthorization())),
                      _button(
                          'Open Settings',
                          () => _run('openSystemSettings',
                              () => _repo.openSystemSettings())),
                      _button(
                          'Save sample rules',
                          () => _run('saveRules (sample)', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                await c.saveRules(_sampleRules());
                                return 'saved';
                              })),
                      _button(
                          'Read saved rules',
                          () => _run('getRules', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                final r = await c.getRules();
                                // Numbers and times only: no personal data is stored in rules.
                                return r == null
                                    ? 'nothing saved'
                                    : 'limit ${r.dailyLimitMinutes} min, warn ${r.warnPercent}%, zone ${r.timeZone}';
                              })),
                      _button(
                          'Save INVALID rules',
                          () => _run('saveRules (invalid)', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                await c.saveRules(_invalidRules());
                                return 'UNEXPECTED: invalid rules were accepted';
                              })),
                      _button(
                          'Swift-only: invalid values',
                          () => _run('saveRules raw (invalid values)',
                              () => _rawSaveToSwift(_rawInvalidValues()))),
                      _button(
                          'Swift-only: wrong types',
                          () => _run('saveRules raw (wrong types)',
                              () => _rawSaveToSwift(_rawWrongTypes()))),
                      _button(
                          'Read events',
                          () => _run('readEvents', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                final batch =
                                    await c.readEvents(afterCursor: _cursor);
                                _cursor = batch.cursor;
                                return '${batch.events.length} new, ${batch.cursor}, eventsMissed=${batch.eventsMissed}';
                              })),
                      _button(
                          'Rough usage today',
                          () => _run('getRoughUsage', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                return c.getRoughUsage(
                                    dayMs:
                                        DateTime.now().millisecondsSinceEpoch);
                              })),
                      _button(
                          'Probe startMonitoring',
                          () => _run('probe startMonitoring', () async {
                                final c = _channel;
                                if (c == null)
                                  return 'skipped (native disabled)';
                                await c.probePlanned('startMonitoring');
                                return 'UNEXPECTED success (should be E_NOT_IMPLEMENTED)';
                              })),
                      _button(
                          'Puck state',
                          () => _run('puck.getState', () async {
                                final p = _puck;
                                if (p == null)
                                  return 'skipped (native disabled)';
                                return p.getState();
                              })),
                      _button('Clear log', () => setState(_log.clear)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

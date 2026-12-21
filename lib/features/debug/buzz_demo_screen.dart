import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/core/native/demo_channel.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// TEST-BUILD DEMO for the client video: pick TikTok, set a 1-minute limit, leave SAGE,
/// and the puck buzzes when the limit is reached, even with the phone locked.
/// Opened from the native debug screen, so it only exists when showNativeDebug is true.
class BuzzDemoScreen extends StatefulWidget {
  const BuzzDemoScreen({super.key});

  @override
  State<BuzzDemoScreen> createState() => _BuzzDemoScreenState();
}

class _BuzzDemoScreenState extends State<BuzzDemoScreen> {
  final ScreenTimeRepository _repo = Get.find<ScreenTimeRepository>();
  final DemoChannel? _demo = nativeActive ? DemoChannel() : null;

  final List<String> _log = <String>[];
  Map<String, Object?> _status = const <String, Object?>{};
  Timer? _timer;
  bool _busy = false;
  int _minutes = 1;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final demo = _demo;
    if (demo == null) return;
    try {
      final s = await demo.getStatus();
      if (mounted) setState(() => _status = s);
    } catch (_) {
      // The next tick tries again.
    }
  }

  String _clock(DateTime t) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  void _add(String line) {
    if (!mounted) return;
    setState(() {
      _log.insert(0, '${_clock(DateTime.now())}  $line');
      if (_log.length > 40) _log.removeLast();
    });
  }

  Future<void> _run(
      String label, Future<Object?> Function(DemoChannel d) job) async {
    final demo = _demo;
    if (demo == null) {
      _add('$label: skipped (native is off on this build)');
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await job(demo);
      _add('$label -> ${result ?? 'ok'}');
    } on NativeException catch (e) {
      _add('$label !! ${e.code.name}');
    } catch (e) {
      _add('$label !! ${e.runtimeType}');
    } finally {
      if (mounted) setState(() => _busy = false);
      unawaited(_refresh());
    }
  }

  // ---------------------------------------------------------------- status text

  String _time(Object? ms) =>
      ms is int ? _clock(DateTime.fromMillisecondsSinceEpoch(ms)) : 'not yet';

  String _ago(Object? ms) {
    if (ms is! int) return 'none yet';
    final s = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(ms))
        .inSeconds;
    return '${s < 0 ? 0 : s}s ago';
  }

  List<String> _statusLines() {
    if (_demo == null) {
      return <String>[
        'Native is off. Use a TestFlight test build (SAGE_TEST_BUILD=true).'
      ];
    }
    final s = _status;
    final puck =
        s['puck'] is Map ? (s['puck'] as Map) : const <Object?, Object?>{};
    final picked = s['picked'] is Map ? (s['picked'] as Map) : null;
    final yes = (Object? v) => v == true;
    return <String>[
      'Screen Time: ${yes(s['authorized']) ? 'allowed' : 'NOT allowed'}'
          '${s['appGroup'] == false ? '   App Group: MISSING' : ''}',
      'Apps picked: ${picked == null ? 'none' : '${picked['apps']} apps, ${picked['categories']} categories'}',
      'Demo: ${yes(s['monitoring']) ? 'RUNNING, limit ${s['minutes']} min' : 'off'}',
      'Limit reached: ${_time(s['reachedAtMs'])}   Buzz for it: ${_time(s['handledAtMs'])}',
      'Bluetooth: ${puck['bluetooth'] ?? '-'}   puck ${yes(puck['ready']) ? 'READY' : yes(puck['connected']) ? 'connected' : 'not connected'}   pairing: ${puck['pairing'] ?? '-'}',
      'Puck mode: ${puck['mode'] ?? '-'}${puck['mode'] != null && puck['mode'] != 'idle' ? '  (press "Stop puck" before Start demo)' : ''}',
      'Heartbeat: ${_ago(puck['lastHeartbeatMs'])}   battery: ${puck['battery'] ?? '-'}%   on phone: ${puck['onPhone'] ?? '-'}   clock synced: ${puck['timeSynced'] ?? '-'}',
      'Last puck event: ${puck['lastEvent'] ?? '-'}   alerts started: ${puck['alertsStarted'] ?? 0}'
          '${yes(puck['waitingForConfirm']) ? '   waiting for puck to confirm...' : ''}',
    ];
  }

  // ---------------------------------------------------------------- UI

  Widget _step(String number, String label, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: _busy ? null : onTap,
            style: OutlinedButton.styleFrom(
              foregroundColor: T.gold,
              side: BorderSide(color: T.gold.withAlpha(120)),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            child: Text('$number  $label'),
          ),
        ),
      );

  Widget _box(Widget child, {double? height}) => Container(
        width: double.infinity,
        height: height,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: T.line),
        ),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    if (!showNativeDebug) return const SizedBox.shrink();
    final mono = TextStyle(
        color: T.text, fontSize: 12, fontFamily: 'Courier', height: 1.4);
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        title: const Text('Puck buzz demo'),
        backgroundColor: T.bg2,
        foregroundColor: T.text,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _box(Text(_statusLines().join('\n'), style: mono)),
            const SizedBox(height: 12),
            _step('1', 'Allow Screen Time',
                () => _run('Screen Time', (_) => _repo.requestAuthorization())),
            _step('2', 'Allow notifications',
                () => _run('Notifications', (d) => d.requestNotifications())),
            _step(
                '3',
                'Connect puck (Apple pairing card)',
                () => _run('Connect puck', (d) async {
                      await d.connectPuck();
                      return 'tap the SAGE Puck card, then watch "puck READY" above';
                    })),
            _step('4', 'Test buzz (if iOS asks to pair, tap Pair)',
                () => _run('Test buzz', (d) => d.testBuzz())),
            _step('4b', 'Stop puck (back to idle)',
                () => _run('Stop puck', (d) => d.stopPuck())),
            _step(
                '5',
                'Pick apps (choose TikTok)',
                () => _run('Pick apps', (d) async {
                      final r = await d.pickApps();
                      return r == null
                          ? 'cancelled'
                          : '${r['apps']} apps, ${r['categories']} categories';
                    })),
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('6  Limit:', style: TextStyle(color: T.text)),
                  for (final m in const <int>[1, 2, 5])
                    ChoiceChip(
                      label: Text('$m min'),
                      selected: _minutes == m,
                      onSelected:
                          _busy ? null : (_) => setState(() => _minutes = m),
                    ),
                ],
              ),
            ),
            _step(
                '7',
                'Start demo ($_minutes min)',
                () => _run('Start demo', (d) async {
                      await d.startDemo(_minutes);
                      return 'running. Now press Home, open TikTok, use it $_minutes min';
                    })),
            const SizedBox(height: 4),
            _box(Text(
              'For the video: before step 7, "Puck mode" must say idle (else press 4b). '
              'After step 7 press Home (on iOS 18 do NOT swipe SAGE away; on iOS 26 a swipe is OK), '
              'open TikTok and keep scrolling with the phone unlocked: Screen Time only counts while '
              'TikTok is on screen. After the limit a SAGE notification appears and the puck buzzes '
              'within about 5 s. To repeat: 4b Stop puck, then 7 Start demo again.',
              style: TextStyle(color: T.sub, fontSize: 12, height: 1.4),
            )),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              OutlinedButton(
                onPressed:
                    _busy ? null : () => _run('Stop demo', (d) => d.stopDemo()),
                child: const Text('Stop demo'),
              ),
              OutlinedButton(
                onPressed: _busy
                    ? null
                    : () => _run('Forget puck', (d) => d.forgetPuck()),
                child: const Text('Forget puck'),
              ),
            ]),
            const SizedBox(height: 12),
            _box(
              _log.isEmpty
                  ? Text('Log is empty.',
                      style: TextStyle(color: T.sub, fontSize: 12))
                  : SelectableText(_log.join('\n'), style: mono),
            ),
          ],
        ),
      ),
    );
  }
}

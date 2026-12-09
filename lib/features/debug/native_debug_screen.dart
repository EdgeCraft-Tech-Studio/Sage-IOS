import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/core/native/native_contract.dart';
import 'package:sage/core/native/native_errors.dart';
import 'package:sage/core/native/native_models.dart';
import 'package:sage/core/native/puck_channel.dart';
import 'package:sage/core/native/screentime_channel.dart';
import 'package:sage/data/repositories/native_screentime_repository.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// DEBUG ONLY. Lets you press each bridge method and see exactly what comes back.
/// Registered as a route only when kDebugMode is true (see app.dart).
class NativeDebugScreen extends StatefulWidget {
  const NativeDebugScreen({super.key});

  @override
  State<NativeDebugScreen> createState() => _NativeDebugScreenState();
}

class _NativeDebugScreenState extends State<NativeDebugScreen> {
  final ScreenTimeRepository _repo = Get.find<ScreenTimeRepository>();
  final ScreenTimeChannel? _probe = nativeActive ? ScreenTimeChannel() : null;
  final PuckChannel? _puck = nativeActive ? PuckChannel() : null;
  final List<String> _log = <String>[];
  StreamSubscription<NativeEvent>? _sub;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _sub = _repo.events.listen(
      (e) => _add('EVENT #${e.id} ${e.type}'),
      onError: (Object e) => _add('EVENT stream error (${e.runtimeType})'),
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

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    return Scaffold(
      backgroundColor: T.bg,
      appBar: AppBar(
        title: const Text('Native bridge (debug)'),
        backgroundColor: T.bg2,
        foregroundColor: T.text,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'kNativeEnabled: $kNativeEnabled\n'
                'platform: ${defaultTargetPlatform.name}\n'
                'repository: ${_repo.isNative ? 'native' : 'fake'}',
                style: TextStyle(color: T.sub, fontSize: 12, height: 1.5),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _button(
                      'Ping',
                      () => _run('ping', () async {
                            final p = await _repo.ping();
                            return 'ok=${p.ok} v=${p.bridgeVersion}';
                          })),
                  _button('Bridge info',
                      () => _run('getBridgeInfo', () => _repo.getBridgeInfo())),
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
                      'Probe readEvents',
                      () => _run('probe readEvents', () async {
                            final c = _probe;
                            if (c == null) return 'skipped (native disabled)';
                            await c.probePlanned('readEvents');
                            return 'UNEXPECTED success (should be E_NOT_IMPLEMENTED)';
                          })),
                  _button(
                      'Puck state',
                      () => _run('puck.getState', () async {
                            final p = _puck;
                            if (p == null) return 'skipped (native disabled)';
                            return p.getState();
                          })),
                  _button('Clear log', () => setState(_log.clear)),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: T.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: T.line),
                  ),
                  child: ListView.builder(
                    itemCount: _log.length,
                    itemBuilder: (_, i) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        _log[i],
                        style: TextStyle(
                            color: T.text,
                            fontSize: 12,
                            fontFamily: 'Courier',
                            height: 1.35),
                      ),
                    ),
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

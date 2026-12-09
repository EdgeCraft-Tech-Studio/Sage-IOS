import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// The Unlock: the post-limit ritual, driven by the puck.
/// hit -> prep (take puck off) -> ready (tap to start) -> breathe -> choose / short -> done.
class LimitFlowScreen extends StatefulWidget {
  const LimitFlowScreen({super.key});

  @override
  State<LimitFlowScreen> createState() => _LimitFlowScreenState();
}

class _LimitFlowScreenState extends State<LimitFlowScreen> {
  final _m = Get.find<MainController>();
  final _u = Get.find<UserController>();

  String _step = 'hit';
  int _secs = 15;
  int _cd = 5;
  int _shortSecs = 0;
  Timer? _cdTimer;
  Worker? _worker;
  late final int _streak0 =
      _u.profile.value.streak; // the streak that is about to break

  int get _graceMin => _m.hits.value == 0 ? 5 : 2;
  int get _xp => _secs == 30 ? 5 : 3;
  bool get _attached => _u.profile.value.puckConnected;

  @override
  void initState() {
    super.initState();
    hap(Haptic.success); // one firm buzz when the limit lands
    // TODO(native): the puck channel updates puckConnected on real attach / detach events.
    _worker = ever(_u.profile, (_) {
      if (_step == 'prep' && !_attached && mounted) {
        setState(() => _step = 'ready');
      }
    });
  }

  @override
  void dispose() {
    _cdTimer?.cancel();
    _worker?.dispose();
    super.dispose();
  }

  void _goPrep() {
    _cdTimer?.cancel();
    setState(() {
      _step = _attached ? 'prep' : 'ready';
      _cd = 5;
    });
    _cdTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _cd = math.max(0, _cd - 1));
    });
  }

  void _attachPuck() => _u.up((p) => p.copyWith(puckConnected: true));
  void _breakStreak() => _u.up((p) => p.copyWith(streak: 0));

  void _finish() {
    _attachPuck();
    _m.close();
  }

  void _extend() {
    _breakStreak();
    _attachPuck();
    _m.onExtend();
  }

  @override
  Widget build(BuildContext context) {
    switch (_step) {
      case 'hit':
        return _hit();
      case 'prep':
        return _prep();
      case 'ready':
        return _ready();
      case 'breathe':
        return Obx(() => BreathAuto(
              secs: _secs,
              attached: _u.profile.value.puckConnected,
              onDone: () => setState(() => _step = 'choose'),
              onShort: (s) => setState(() {
                _shortSecs = s;
                _step = 'short';
              }),
            ));
      case 'short':
        return _short();
      case 'choose':
        return _choose();
      default:
        return _done();
    }
  }

  Widget _demoButton(String label, VoidCallback onTap) => Positioned(
        bottom: 46,
        left: 0,
        right: 0,
        child: Center(
          child: Tap(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                  color: Colors.white.withAlpha(31),
                  borderRadius: BorderRadius.circular(20)),
              child: Text(label,
                  style: ts(13, w: FontWeight.w700, c: Colors.white)),
            ),
          ),
        ),
      );

  // ── HIT ────────────────────────────────────────────────────────────────────
  Widget _hit() => FadeIn(
        child: Container(
          color: T.bg,
          child: Stack(children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Opacity(
                  opacity: 0.5,
                  child: CustomPaint(
                      size: Size(MediaQuery.sizeOf(context).width, 220),
                      painter: HorizonPainter())),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SageMark(size: 64),
                  const SizedBox(height: 22),
                  Text("TIME'S UP",
                      style: ts(12, w: FontWeight.w800, c: T.gold, ls: 2)),
                  const SizedBox(height: 10),
                  Text('Pick up SAGE.',
                      textAlign: TextAlign.center,
                      style: ts(32, w: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(
                      'You hit ${fmtH(_u.profile.value.limitHours)} today. A few seconds with your puck before the next scroll.',
                      textAlign: TextAlign.center,
                      style: ts(16, c: T.sub, lh: 24)),
                ]),
              ),
            ),
            Positioned(
              left: 34,
              right: 34,
              bottom: 50,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('How long do you want to breathe?',
                    style: ts(12.5, c: T.sub)),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(4),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                      color: T.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: T.line)),
                  child: Row(children: [
                    for (final s in const [15, 30])
                      Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            hap(Haptic.light);
                            setState(() => _secs = s);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                                color: _secs == s ? T.gold : Colors.transparent,
                                borderRadius: BorderRadius.circular(11)),
                            child: Column(children: [
                              Text('$s seconds',
                                  style: ts(15,
                                      w: FontWeight.w800,
                                      c: _secs == s ? kInk : T.sub)),
                              const SizedBox(height: 2),
                              Text('★ +2 XP bonus',
                                  style: ts(11,
                                      w: FontWeight.w800,
                                      c: s == 30
                                          ? (_secs == s ? kInk : T.gold)
                                          : Colors.transparent)),
                            ]),
                          ),
                        ),
                      ),
                  ]),
                ),
                SageButton(label: "I've got it — breathe", onPressed: _goPrep),
                Tap(
                    onTap: _m.close,
                    child: Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child:
                            Text('skip the ritual', style: ts(14, c: T.sub)))),
              ]),
            ),
          ]),
        ),
      );

  // ── PREP: a 5s get-ready while the puck is lifted off the phone ────────────
  Widget _prep() => FadeIn(
        child: Container(
          color: T.bg,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 240,
                    height: 206,
                    child: Stack(children: [
                      CustomPaint(
                          size: const Size(240, 206),
                          painter: _PalmPuckPainter()),
                      const Positioned(
                          top: 111, left: 105, child: SageMark(size: 30)),
                    ]),
                  ),
                  const SizedBox(height: 30),
                  Text('Place puck in hand to begin breathing exercise',
                      textAlign: TextAlign.center,
                      style: ts(30,
                          w: FontWeight.w900, c: kCream, lh: 37, ls: 0.2)),
                  const SizedBox(height: 16),
                  Text(
                      _cd > 0
                          ? 'Lift SAGE off your phone · starting in ${_cd}s'
                          : 'Lift your puck off now to begin.',
                      textAlign: TextAlign.center,
                      style: ts(14, c: T.sub)),
                ]),
              ),
            ),
            if (!kPuckNative)
              _demoButton('demo: remove puck',
                  () => _u.up((p) => p.copyWith(puckConnected: false))),
          ]),
        ),
      );

  // ── READY: puck is off; tap anywhere to start ──────────────────────────────
  Widget _ready() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          hap(Haptic.light);
          setState(() => _step = 'breathe');
        },
        child: FadeIn(
          child: Container(
            color: T.bg,
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SageMark(size: 58),
                const SizedBox(height: 22),
                Text('PUCK IN HAND',
                    style: ts(12, w: FontWeight.w800, c: T.gold, ls: 2)),
                const SizedBox(height: 10),
                Text('Tap anywhere to begin.',
                    textAlign: TextAlign.center,
                    style: ts(30, w: FontWeight.w800)),
                const SizedBox(height: 12),
                Text(
                    "Hold your puck, settle in, and tap when you're ready for your $_secs-second breath.",
                    textAlign: TextAlign.center,
                    style: ts(15, c: T.sub, lh: 22)),
              ]),
            ),
          ),
        ),
      );

  // ── SHORT: puck went back on before the breath ended ───────────────────────
  Widget _short() => FadeIn(
        child: Container(
          color: T.bg,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 90,
                    height: 90,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kOver.withAlpha(0x22),
                        border: Border.all(color: kOver, width: 2)),
                    child:
                        Text('!', style: ts(38, w: FontWeight.w800, c: kOver)),
                  ),
                  const SizedBox(height: 22),
                  Text('SHORT BREATH',
                      style: ts(12, w: FontWeight.w800, c: T.gold, ls: 2)),
                  const SizedBox(height: 10),
                  Text('You stopped early.',
                      textAlign: TextAlign.center,
                      style: ts(27, w: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(
                      'You breathed ${_shortSecs}s of ${_secs}s before putting SAGE back. No shame — but the full breath is where the reset happens.',
                      textAlign: TextAlign.center,
                      style: ts(15.5, c: T.sub, lh: 23)),
                ]),
              ),
            ),
            Positioned(
              left: 34,
              right: 34,
              bottom: 50,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SageButton(label: 'Try the full breath', onPressed: _goPrep),
                Tap(
                    onTap: () => setState(() => _step = 'choose'),
                    child: Padding(
                        padding: const EdgeInsets.only(top: 16),
                        child: Text("that's enough for now",
                            style: ts(14, c: T.sub)))),
              ]),
            ),
          ]),
        ),
      );

  // ── CHOOSE ─────────────────────────────────────────────────────────────────
  Widget _choose() => FadeIn(
        child: Container(
          color: T.bg,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SageMark(size: 54),
                  const SizedBox(height: 22),
                  Text('You went over your limit.',
                      textAlign: TextAlign.center,
                      style: ts(27, w: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(
                      "The breath still counts — but today's streak is done. What now?",
                      textAlign: TextAlign.center,
                      style: ts(15.5, c: T.sub, lh: 23)),
                ]),
              ),
            ),
            Positioned(
              left: 30,
              right: 30,
              bottom: 50,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Tap(
                  onTap: () {
                    _breakStreak();
                    setState(() => _step = 'done');
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                        color: T.gold, borderRadius: BorderRadius.circular(16)),
                    child: Column(children: [
                      Text("I'm done for now",
                          style: ts(17, w: FontWeight.w800, c: kInk)),
                      const SizedBox(height: 3),
                      Text(
                          '+$_xp points for the breath${_secs == 30 ? ' (incl. +2 bonus)' : ''} · streak resets to 0',
                          textAlign: TextAlign.center,
                          style: ts(12.5, c: kInk.withAlpha(184))),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                Tap(
                  onTap: _extend,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: T.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: T.line)),
                    child: Column(children: [
                      Text('$_graceMin more minutes',
                          style: ts(15.5, w: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text(
                        _m.hits.value == 0
                            ? 'your first grace today — it shrinks to 2 min next time'
                            : 'last grace — cross this and your top 3 apps lock till midnight',
                        textAlign: TextAlign.center,
                        style: ts(12, c: T.sub),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      );

  // ── DONE: honest, the limit was crossed so the streak resets ───────────────
  Widget _done() => FadeIn(
        child: Container(
          color: T.bg,
          child: Stack(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 96,
                    height: 96,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: kOver.withAlpha(0x22),
                        border: Border.all(color: kOver, width: 2)),
                    child:
                        Text('0', style: ts(40, w: FontWeight.w800, c: kOver)),
                  ),
                  const SizedBox(height: 24),
                  Text('Streak reset.',
                      textAlign: TextAlign.center,
                      style: ts(26, w: FontWeight.w800)),
                  const SizedBox(height: 12),
                  Text(
                      "You crossed your limit today, so your $_streak0-day streak is back to 0. The breath still built the muscle — stay under tomorrow and it's Day 1 again.",
                      textAlign: TextAlign.center,
                      style: ts(15.5, c: T.sub, lh: 23)),
                ]),
              ),
            ),
            Positioned(
              left: 34,
              right: 34,
              bottom: 50,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: kOver.withAlpha(0x18),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: kOver.withAlpha(0x66))),
                  child: Column(children: [
                    Text('⚠ NO FREE PASSES',
                        textAlign: TextAlign.center,
                        style: ts(12.5, w: FontWeight.w800, c: kOver, ls: 0.5)),
                    const SizedBox(height: 5),
                    Text(
                        "Going over your limit always resets the streak. That's what makes staying under it mean something.",
                        textAlign: TextAlign.center,
                        style: ts(13, lh: 19)),
                  ]),
                ),
                SageButton(label: 'Back home', onPressed: _finish),
              ]),
            ),
          ]),
        ),
      );
}

// ── BREATHE: the app breathes with the puck ──────────────────────────────────
/// Runs the full [secs] on its own. If the puck goes back on the phone early, that is a short breath.
class BreathAuto extends StatefulWidget {
  const BreathAuto(
      {super.key,
      required this.secs,
      required this.attached,
      required this.onDone,
      required this.onShort});
  final int secs;
  final bool attached;
  final VoidCallback onDone;
  final ValueChanged<int> onShort;

  @override
  State<BreathAuto> createState() => _BreathAutoState();
}

class _BreathAutoState extends State<BreathAuto> with TickerProviderStateMixin {
  late final AnimationController _scale = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 4000));
  late final Ticker _ticker = createTicker(_onTick);
  final AudioPlayer _player = AudioPlayer();
  late final ValueNotifier<double> _remain =
      ValueNotifier<double>(widget.secs.toDouble());
  final ValueNotifier<String> _phase = ValueNotifier<String>('Breathe in');
  Duration _last = Duration.zero;
  double _held = 0, _pt = 0;
  bool _inhale = true, _done = false;

  double get _total => widget.secs * 1000.0;

  @override
  void initState() {
    super.initState();
    _scale.animateTo(1,
        curve: Curves
            .easeInOut); // first inhale begins the moment the screen opens
    hap(Haptic.light);
    _ticker.start();
    _startAudio();
  }

  Future<void> _startAudio() async {
    try {
      await _player.setAsset('lib/assets/ambience.mp3');
      await _player.setLoopMode(LoopMode.one);
      await _player.setVolume(0.55);
      await _player.play();
    } catch (_) {}
  }

  void _onTick(Duration elapsed) {
    final dt = (elapsed - _last).inMilliseconds;
    _last = elapsed;
    if (_done) return;
    // puck went back on the phone before the breath finished: cut short
    if (widget.attached && _held > 400) {
      _done = true;
      widget.onShort(math.max(1, (_held / 1000).round()));
      return;
    }
    _held += dt;
    _pt += dt;
    if (_pt >= 4000) {
      _pt = 0;
      _inhale = !_inhale;
      _phase.value = _inhale ? 'Breathe in' : 'Breathe out';
      hap(Haptic.light);
      _scale.animateTo(_inhale ? 1 : 0, curve: Curves.easeInOut);
    }
    _remain.value = math.max(0, (_total - _held) / 1000);
    if (_held >= _total) {
      _done = true;
      hap(Haptic.success);
      widget.onDone();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scale.dispose();
    _remain.dispose();
    _phase.dispose();
    _player.stop();
    _player.dispose();
    return super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        color: T.bg,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(
              child: Image.asset(SageImages.breathe, fit: BoxFit.cover)),
          const Positioned.fill(
              child: ColoredBox(color: Color.fromRGBO(10, 12, 8, 0.5))),
          const Positioned.fill(child: FloatingLeaves(count: 4)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('BREATHE WITH SAGE',
                style: ts(12, w: FontWeight.w800, c: T.gold, ls: 2)),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 44),
              child: Text(
                  'Your puck is buzzing. Breathe in as it grows, out as it shrinks.',
                  textAlign: TextAlign.center,
                  style: ts(15, lh: 21)),
            ),
            const SizedBox(height: 26),
            ValueListenableBuilder<double>(
              valueListenable: _remain,
              builder: (_, r, __) => Ring(
                pct: (widget.secs - r) / widget.secs,
                size: 252,
                stroke: 6,
                child: AnimatedBuilder(
                  animation: _scale,
                  builder: (_, child) => Transform.scale(
                      scale: 0.62 + 0.38 * _scale.value, child: child),
                  child: Container(
                    width: 184,
                    height: 184,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: T.gold.withAlpha(0x2E),
                        border: Border.all(color: T.gold, width: 2)),
                    child: const SageMark(size: 52),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 32),
            ValueListenableBuilder<String>(
                valueListenable: _phase,
                builder: (_, p, __) =>
                    Text(p, style: ts(22, w: FontWeight.w600))),
            const SizedBox(height: 8),
            ValueListenableBuilder<double>(
              valueListenable: _remain,
              builder: (_, r, __) => Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: r.toStringAsFixed(1),
                      style: ts(34, w: FontWeight.w800, c: T.gold).copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()])),
                  TextSpan(
                      text: 's', style: ts(17, w: FontWeight.w700, c: T.gold)),
                ]),
              ),
            ),
            const SizedBox(height: 4),
            Text('pop SAGE back on when the ring fills',
                style: ts(12, c: T.sub)),
          ]),
          if (!kPuckNative)
            Positioned(
              bottom: 46,
              child: Tap(
                onTap: () {
                  if (!_done) {
                    _done = true;
                    widget.onShort(math.max(1, (_held / 1000).round()));
                  }
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                      color: Colors.white.withAlpha(31),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text('demo: put puck back early',
                      style: ts(13, w: FontWeight.w700, c: Colors.white)),
                ),
              ),
            ),
        ]),
      );
}

// ── Painters ─────────────────────────────────────────────────────────────────
/// Mountains + pines along the bottom edge (the original `Horizon`).
class HorizonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final (m2, tree) = switch (T.key) {
      'cream' => (const Color(0xFF9FB69C), const Color(0xFF5F7C60)),
      'life' => (const Color(0xFF245139), const Color(0xFF102A1D)),
      _ => (const Color(0xFF2A3527), const Color(0xFF161E17)),
    };
    final back = Path()
      ..moveTo(0, h * 0.5)
      ..lineTo(w * 0.2, h * 0.28)
      ..lineTo(w * 0.42, h * 0.46)
      ..lineTo(w * 0.62, h * 0.26)
      ..lineTo(w * 0.82, h * 0.44)
      ..lineTo(w, h * 0.32)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(back, Paint()..color = m2);
    const n = 13;
    final pw = w / n;
    final pine = Paint()..color = tree;
    for (var i = 0; i <= n; i++) {
      final x = i * pw, ph = 26 + ((i * 7) % 4) * 9;
      canvas.drawPath(
        Path()
          ..moveTo(x - pw * 0.6, h)
          ..lineTo(x, h - ph)
          ..lineTo(x + pw * 0.6, h)
          ..close(),
        pine,
      );
    }
  }

  @override
  bool shouldRepaint(HorizonPainter old) => true;
}

/// A cupped palm receiving the puck (viewBox 240 x 206).
class _PalmPuckPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 206);
    Paint line(Color c, double w) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    const skin = Color(0xFFE7CE92);

    canvas.drawCircle(
        const Offset(120, 8), 2.4, Paint()..color = T.gold.withAlpha(102));
    canvas.drawPath(
      Path()
        ..moveTo(110, 18)
        ..lineTo(120, 29)
        ..lineTo(130, 18),
      line(T.gold.withAlpha(191), 4),
    );
    final finger = line(skin.withAlpha(235), 13);
    canvas.drawLine(const Offset(78, 98), const Offset(74, 60), finger);
    canvas.drawLine(const Offset(104, 96), const Offset(102, 53), finger);
    canvas.drawLine(const Offset(136, 96), const Offset(138, 53), finger);
    canvas.drawLine(const Offset(162, 98), const Offset(166, 60), finger);
    canvas.drawLine(const Offset(52, 122), const Offset(34, 106), finger);

    final palm = Path()
      ..moveTo(40, 112)
      ..cubicTo(40, 100, 64, 96, 120, 96)
      ..cubicTo(176, 96, 200, 100, 200, 112)
      ..cubicTo(200, 160, 162, 188, 120, 188)
      ..cubicTo(78, 188, 40, 160, 40, 112)
      ..close();
    canvas.drawPath(
        palm, Paint()..color = const Color(0xFFF5F2EA).withAlpha(31));
    canvas.drawPath(palm, line(skin, 3));

    canvas.drawCircle(
        const Offset(120, 126), 52, Paint()..color = T.gold.withAlpha(36));
    canvas.drawCircle(
        const Offset(120, 126), 39, Paint()..color = const Color(0xFF1A1C14));
    canvas.drawCircle(const Offset(120, 126), 39, line(T.gold, 4));
    canvas.drawCircle(
        const Offset(120, 126), 28, line(T.gold.withAlpha(153), 2.5));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

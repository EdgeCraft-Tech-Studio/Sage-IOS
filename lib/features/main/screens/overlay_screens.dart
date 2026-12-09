import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/main_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

// ── Pillar detail ────────────────────────────────────────────────────────────
class PillarDetailScreen extends StatefulWidget {
  const PillarDetailScreen({super.key, required this.initial});
  final String initial;

  @override
  State<PillarDetailScreen> createState() => _PillarDetailScreenState();
}

class _PillarDetailScreenState extends State<PillarDetailScreen> {
  late String _cur = widget.initial;

  @override
  Widget build(BuildContext context) {
    final d = Get.find<DashboardController>();
    final m = Get.find<MainController>();
    final p = d.pillars[_cur]!;
    return FadeIn(
      child: Container(
        color: T.bg,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(26, kTop + 8, 26, 40),
          child: Column(children: [
            Align(
                alignment: Alignment.centerLeft,
                child: Tap(
                    onTap: m.close,
                    child: Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text('‹  Back', style: ts(15, c: T.sub))))),
            Container(
              padding: const EdgeInsets.all(4),
              margin: const EdgeInsets.only(bottom: 22),
              decoration: BoxDecoration(
                  color: T.bg2,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: T.line)),
              child: Row(children: [
                for (final k in const ['focus', 'sleep', 'balance'])
                  Expanded(
                    child: Tap(
                      pressedOpacity: 1,
                      onTap: () => setState(() => _cur = k),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                            color: k == _cur
                                ? d.pillars[k]!.accent
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(11)),
                        child: Text(d.pillars[k]!.label,
                            style: ts(13.5,
                                w: k == _cur
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                c: k == _cur ? kInk : T.text)),
                      ),
                    ),
                  ),
              ]),
            ),
            Ring(
              pct: p.score / 100,
              size: 152,
              stroke: 12,
              color: p.accent,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${p.score}', style: ts(42, w: FontWeight.w800)),
                Text('/ 100', style: ts(11, c: T.sub))
              ]),
            ),
            const SizedBox(height: 16),
            Text(p.label, style: ts(21, w: FontWeight.w800, c: p.accent)),
            const SizedBox(height: 6),
            Text(p.line,
                textAlign: TextAlign.center, style: ts(14.5, c: T.sub)),
            const SizedBox(height: 16),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < p.rows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(
                        border: Border(
                            bottom: BorderSide(
                                color: i == p.rows.length - 1
                                    ? Colors.transparent
                                    : T.line))),
                    child: Row(children: [
                      Expanded(
                          child: Text(p.rows[i].$1, style: ts(14.5, c: T.sub))),
                      Text(p.rows[i].$2, style: ts(15, w: FontWeight.w700))
                    ]),
                  ),
              ]),
            ),
            AppCard(
              margin: const EdgeInsets.only(top: 14),
              child: Row(children: [
                const SageMark(size: 26),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(pickDaily(kCoach),
                        style: ts(14, st: FontStyle.italic, lh: 20))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Achievements ─────────────────────────────────────────────────────────────
class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final d = Get.find<DashboardController>();
    final m = Get.find<MainController>();
    final next = d.rankNext;
    return FadeIn(
      child: Container(
        color: T.bg,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(22, kTop + 8, 22, 60),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Tap(
                onTap: m.close,
                child: Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text('‹  Back', style: ts(15, c: T.sub)))),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
              child: Column(children: [
                Row(children: [
                  Expanded(
                      child: Text('THE CLIMB',
                          style: ts(12, w: FontWeight.w700, c: T.sub, ls: 2))),
                  Text(d.rankNow.$1,
                      style: ts(15, w: FontWeight.w800, c: T.gold)),
                ]),
                const SizedBox(height: 6),
                const _RankTerrain(),
                const SizedBox(height: 8),
                Text(
                    '${d.points} SAGE points${next != null ? ' · ${next.$2 - d.points} to ${next.$1}' : ' · top of the mountain'}',
                    style: ts(12.5, c: T.sub)),
              ]),
            ),
            Padding(
                padding: const EdgeInsets.only(top: 22, bottom: 10),
                child: Text('BADGES',
                    style: ts(12, w: FontWeight.w700, c: T.sub, ls: 2))),
            for (final b in d.s.badges)
              Opacity(
                opacity: b.done ? 1 : 0.7,
                child: AppCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  child: Row(children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: b.done ? T.gold.withAlpha(0x22) : T.bg2,
                          border: Border.all(color: b.done ? T.gold : T.line)),
                      child: Text(b.done ? '✓' : '', style: ts(16)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(b.name, style: ts(15, w: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(b.how, style: ts(12.5, c: T.sub))
                        ])),
                    if (!b.done)
                      Text('${b.now}/${b.goal}', style: ts(12, c: T.sub)),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _RankTerrain extends StatelessWidget {
  const _RankTerrain();

  @override
  Widget build(BuildContext context) {
    final d = Get.find<DashboardController>();
    final idx = d.rankIndex;
    final next = d.rankNext;
    final now = d.rankNow;
    final prog = next != null ? (d.points - now.$2) / (next.$2 - now.$2) : 1.0;
    const rowH = 76.0;
    final h = kRanks.length * rowH + 24;
    return LayoutBuilder(builder: (_, box) {
      final w = box.maxWidth;
      double nx(int i) => i % 2 == 0 ? w * 0.26 : w * 0.74;
      double ny(int i) => h - 34 - i * rowH;
      var lx = nx(idx), ly = ny(idx);
      if (next != null && idx < kRanks.length - 1) {
        lx = nx(idx) + (nx(idx + 1) - nx(idx)) * prog;
        ly = ny(idx) + (ny(idx + 1) - ny(idx)) * prog;
      }
      return SizedBox(
        height: h,
        width: w,
        child: Stack(children: [
          CustomPaint(
              size: Size(w, h), painter: _TrailPainter(nx, ny, kRanks.length)),
          for (var i = 0; i < kRanks.length; i++)
            Positioned(
              left: nx(i) - 35,
              top: ny(i) - 22,
              width: 70,
              child: Column(children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= idx ? T.gold : T.bg2,
                      border: Border.all(
                          color: i <= idx ? T.gold : T.line, width: 2)),
                  child: Text('${i + 1}',
                      style: ts(14,
                          w: FontWeight.w800, c: i <= idx ? kInk : T.sub)),
                ),
                const SizedBox(height: 4),
                Text(kRanks[i].$1,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: ts(10,
                        w: i == idx ? FontWeight.w700 : FontWeight.w400,
                        c: i == idx ? T.gold : T.sub)),
              ]),
            ),
          Positioned(
              left: lx - 16, top: ly - 46, child: const FaceLeaf(size: 34)),
        ]),
      );
    });
  }
}

class _TrailPainter extends CustomPainter {
  _TrailPainter(this.nx, this.ny, this.n);
  final double Function(int) nx, ny;
  final int n;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(nx(0), ny(0));
    for (var i = 1; i < n; i++) {
      final my = (ny(i - 1) + ny(i)) / 2;
      path.cubicTo(nx(i - 1), my, nx(i), my, nx(i), ny(i));
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..color = T.line;
    for (final PathMetric pm in path.computeMetrics()) {
      for (double dist = 0; dist < pm.length; dist += 13) {
        canvas.drawPath(pm.extractPath(dist, math.min(dist + 2, pm.length)),
            paint); // dash 2, gap 11
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

// ── Weekly report ────────────────────────────────────────────────────────────
class WeeklyReportScreen extends StatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  State<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends State<WeeklyReportScreen> {
  int _pg = 0;

  @override
  Widget build(BuildContext context) {
    final m = Get.find<MainController>();
    final u = Get.find<UserController>();
    final d = Get.find<DashboardController>();
    final week = d.s.weekHours;
    final avg = week.fold<double>(0, (a, b) => a + b) / 7;
    final avgHours = u.profile.value.avgHours ?? 4;
    final pages = <({String k, String? big, String? t, String? s})>[
      (
        k: 'THIS WEEK',
        big: fmtH(avg),
        t: 'your daily average',
        s: 'Down 18% from last week. The line is bending the right way.'
      ),
      (
        k: 'BEST DAY',
        big: 'Saturday',
        t: 'only ${fmtH(week.reduce(math.min))}',
        s: 'Weekends used to be your worst. Something clicked.'
      ),
      (
        k: 'RECLAIMED',
        big: fmtH(math.max(0, avgHours - avg) * 7),
        t: 'given back this week',
        s: 'That’s a long dinner, a workout, and a phone call to someone who matters.'
      ),
      (k: "WHAT'S DRIVING IT", big: null, t: null, s: null),
    ];
    final p = pages[_pg];
    final drivers = p.big == null;
    return Container(
      color: T.bg,
      padding: EdgeInsets.fromLTRB(26, kTop + 8, 26, 0),
      child: Column(children: [
        Align(
            alignment: Alignment.centerRight,
            child:
                Tap(onTap: m.close, child: Text('✕', style: ts(22, c: T.sub)))),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 80),
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.k,
                      style: ts(12, w: FontWeight.w700, c: T.gold, ls: 3)),
                  if (drivers) ...[
                    const SizedBox(height: 16),
                    Text('What moved your week',
                        style: ts(21, w: FontWeight.w700)),
                    const SizedBox(height: 14),
                    for (final t in kTrackers)
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                            border: Border(bottom: BorderSide(color: T.line))),
                        child: Row(children: [
                          Expanded(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(t.$1, style: ts(15, w: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(t.$4,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(12.5, c: T.sub))
                              ])),
                          const SizedBox(width: 12),
                          Text(t.$2,
                              style: ts(18,
                                  w: FontWeight.w800,
                                  c: t.$3 ? T.good : T.bad)),
                        ]),
                      ),
                  ] else ...[
                    const SizedBox(height: 8),
                    Text(p.big!, style: ts(56, w: FontWeight.w800)),
                    const SizedBox(height: 8),
                    Text(p.t!, style: ts(19, w: FontWeight.w600)),
                    const SizedBox(height: 14),
                    Text(p.s!, style: ts(15.5, c: T.sub, lh: 24)),
                  ],
                ]),
          ),
        ),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var i = 0; i < pages.length; i++)
            Container(
                width: i == _pg ? 22 : 7,
                height: 7,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                    color: i == _pg ? T.gold : T.line,
                    borderRadius: BorderRadius.circular(4))),
        ]),
        const SizedBox(height: 18),
        Padding(
          padding: const EdgeInsets.only(bottom: 40),
          child: SageButton(
              label: _pg < pages.length - 1 ? 'Next' : 'Done',
              onPressed: () =>
                  _pg < pages.length - 1 ? setState(() => _pg++) : m.close()),
        ),
      ]),
    );
  }
}

// ── Share card ───────────────────────────────────────────────────────────────
class ShareCardScreen extends StatefulWidget {
  const ShareCardScreen({super.key});

  @override
  State<ShareCardScreen> createState() => _ShareCardScreenState();
}

class _ShareCardScreenState extends State<ShareCardScreen> {
  bool _shared = false;

  @override
  Widget build(BuildContext context) {
    final m = Get.find<MainController>();
    final d = Get.find<DashboardController>();
    final lvl = d.rankIndex + 1;
    final w = MediaQuery.sizeOf(context).width * 0.78;
    return Container(
      color: const Color.fromRGBO(0, 0, 0, 0.85),
      child: Stack(children: [
        Positioned(
            top: kTop,
            right: 24,
            child: Tap(
                onTap: m.close,
                child: Text('✕', style: ts(24, c: Colors.white)))),
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text("Preview — how it'd look on your story",
                style: ts(13, c: Colors.white.withAlpha(179))),
            const SizedBox(height: 14),
            SizedBox(
              width: w,
              child: AspectRatio(
                aspectRatio: 0.6,
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(color: Colors.white.withAlpha(38))),
                  child: Stack(children: [
                    Positioned.fill(
                        child:
                            Image.asset(SageImages.forest, fit: BoxFit.cover)),
                    const Positioned.fill(
                        child:
                            ColoredBox(color: Color.fromRGBO(12, 14, 10, 0.6))),
                    Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(children: [
                        Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                      color: const Color.fromRGBO(0, 0, 0, 0.4),
                                      borderRadius: BorderRadius.circular(100)),
                                  child: Text(d.rankNow.$1,
                                      style: ts(11,
                                          w: FontWeight.w700, c: kCream))),
                              Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                      color: T.gold,
                                      borderRadius: BorderRadius.circular(100)),
                                  child: Text('LVL $lvl',
                                      style:
                                          ts(11, w: FontWeight.w800, c: kInk))),
                            ]),
                        const SizedBox(height: 14),
                        const Wordmark(size: 40, color: kCream),
                        const SizedBox(height: 6),
                        Text("the device that proves your time's true value",
                            textAlign: TextAlign.center,
                            style: ts(12, c: T.goldSoft, st: FontStyle.italic)),
                        Expanded(
                          child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('12',
                                    style:
                                        ts(66, w: FontWeight.w800, c: T.gold)),
                                Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12),
                                    child: Text(
                                        'day streak staying under my screen-time limit',
                                        textAlign: TextAlign.center,
                                        style: ts(15,
                                            w: FontWeight.w700, c: kCream))),
                              ]),
                        ),
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                _FloatingPillar(id: 'focus', delay: 0, lift: 0),
                                _FloatingPillar(
                                    id: 'sleep', delay: 300, lift: 20),
                                _FloatingPillar(
                                    id: 'balance', delay: 600, lift: 0),
                              ]),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: w + 48,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SageButton(
                  label: _shared ? 'Shared ✓' : 'Share to my story',
                  onPressed: () async {
                    try {
                      await Share.share(
                          "I'm staying under my screen-time limit with SAGE — a mentor on my phone, not a cop. Take your time back 🌱 sageband.co");
                      if (mounted) setState(() => _shared = true);
                    } catch (_) {}
                  },
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _FloatingPillar extends StatefulWidget {
  const _FloatingPillar(
      {required this.id, required this.delay, required this.lift});
  final String id;
  final int delay;
  final double lift;

  @override
  State<_FloatingPillar> createState() => _FloatingPillarState();
}

class _FloatingPillarState extends State<_FloatingPillar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Get.find<DashboardController>().pillars[widget.id]!;
    return Padding(
      padding: EdgeInsets.only(bottom: widget.lift),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.translate(
            offset: Offset(0, -8 * Curves.easeInOut.transform(_c.value)),
            child: child),
        child: Column(children: [
          Ring(
              pct: p.score / 100,
              size: 60,
              stroke: 5,
              color: p.accent,
              track: Colors.white.withAlpha(56),
              child: Text('${p.score}',
                  style: ts(15, w: FontWeight.w800, c: Colors.white))),
          const SizedBox(height: 5),
          Text(p.label, style: ts(10, c: Colors.white.withAlpha(217))),
        ]),
      ),
    );
  }
}

// ── Milestone celebration ────────────────────────────────────────────────────
class Celebration extends StatefulWidget {
  const Celebration(
      {super.key,
      required this.title,
      required this.sub,
      required this.onDone});
  final String title, sub;
  final VoidCallback onDone;

  @override
  State<Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<Celebration>
    with TickerProviderStateMixin {
  late final AnimationController _pop =
      AnimationController.unbounded(vsync: this);
  late final AnimationController _spin = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 480))
    ..repeat(reverse: true);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    hap(Haptic.success);
    _pop.animateWith(SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 140, damping: 11),
        0,
        1,
        0));
    _timer = Timer(const Duration(milliseconds: 3400), widget.onDone);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pop.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onDone,
        child: Container(
          color: const Color.fromRGBO(12, 14, 10, 0.88),
          child: Stack(alignment: Alignment.center, children: [
            const Positioned.fill(child: FloatingLeaves(count: 16)),
            AnimatedBuilder(
              animation: Listenable.merge([_pop, _spin]),
              builder: (_, __) {
                final v = _pop.value;
                final opacity = v.clamp(0.0, 1.0).toDouble();
                final spin = (Curves.easeInOut.transform(_spin.value) * 2 - 1) *
                    12 *
                    math.pi /
                    180;
                return Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.rotate(
                      angle: spin,
                      child: Transform.scale(
                          scale: 0.4 + 0.6 * v,
                          child: const FaceLeaf(size: 124))),
                  const SizedBox(height: 26),
                  Opacity(
                      opacity: opacity,
                      child: Text(widget.title,
                          textAlign: TextAlign.center,
                          style: ts(34, w: FontWeight.w800, c: T.gold, sh: [
                            Shadow(
                                color: T.gold.withAlpha(0x66), blurRadius: 16)
                          ]))),
                  const SizedBox(height: 10),
                  Opacity(
                      opacity: opacity,
                      child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 44),
                          child: Text(widget.sub,
                              textAlign: TextAlign.center,
                              style: ts(15.5, c: kCream, lh: 22)))),
                ]);
              },
            ),
            Positioned(
                bottom: 56,
                child: Text('tap to continue',
                    style: ts(12, c: Colors.white.withAlpha(128)))),
          ]),
        ),
      );
}

// ── Lock mode ────────────────────────────────────────────────────────────────
/// Top-3 heaviest apps are locked until midnight; a 10-word reflection unlocks them.
class LockModeScreen extends StatefulWidget {
  const LockModeScreen({super.key});

  @override
  State<LockModeScreen> createState() => _LockModeScreenState();
}

class _LockModeScreenState extends State<LockModeScreen> {
  final _txt = TextEditingController();

  @override
  void initState() {
    super.initState();
    _txt.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _txt.dispose();
    super.dispose();
  }

  int get _words =>
      _txt.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  @override
  Widget build(BuildContext context) {
    final m = Get.find<MainController>();
    final d = Get.find<DashboardController>();
    final ok = _words >= 10;
    final apps = (d.s.apps.where((a) => !a.necessity).toList()
          ..sort((a, b) => b.d.compareTo(a.d)))
        .take(3)
        .toList();
    return Container(
      color: T.bg,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(
            28, 50, 28, 50 + MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(
              minHeight: MediaQuery.sizeOf(context).height - 100),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 70,
              height: 70,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: kOver.withAlpha(0x1F),
                  border: Border.all(color: kOver, width: 2)),
              child: const Text('🔒',
                  style:
                      TextStyle(fontSize: 32, decoration: TextDecoration.none)),
            ),
            const SizedBox(height: 18),
            Text('APPS LOCKED UNTIL MIDNIGHT',
                style: ts(12, w: FontWeight.w800, c: kOver, ls: 2)),
            const SizedBox(height: 10),
            Text('You crossed your last grace.',
                textAlign: TextAlign.center, style: ts(26, w: FontWeight.w800)),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                  'Your three heaviest apps are locked. Write a short, honest reflection and SAGE will unlock them.',
                  textAlign: TextAlign.center,
                  style: ts(15, c: T.sub, lh: 22)),
            ),
            const SizedBox(height: 22),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final a in apps)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 11),
                  child: Column(children: [
                    Opacity(
                        opacity: 0.4, child: AppIcon(name: a.name, size: 52)),
                    const SizedBox(height: 5),
                    Text('LOCKED', style: ts(10, w: FontWeight.w800, c: kOver)),
                  ]),
                ),
            ]),
            const SizedBox(height: 26),
            Align(
                alignment: Alignment.centerLeft,
                child: Text('What will you change? (10 words minimum)',
                    style: ts(13, w: FontWeight.w700))),
            const SizedBox(height: 8),
            TextField(
              controller: _txt,
              maxLines: null,
              minLines: 5,
              keyboardAppearance: T.dark ? Brightness.dark : Brightness.light,
              style: ts(15, lh: 21),
              decoration: InputDecoration(
                hintText:
                    'e.g. I will reduce my screen time on TikTok, since it is the app taking up the majority of my day.',
                hintStyle: ts(15, c: T.sub, lh: 21),
                filled: true,
                fillColor: T.card,
                contentPadding: const EdgeInsets.all(15),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: ok ? T.good : T.line, width: 1.5)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: ok ? T.good : T.line, width: 1.5)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide:
                        BorderSide(color: ok ? T.good : T.line, width: 1.5)),
              ),
            ),
            Align(
                alignment: Alignment.centerRight,
                child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('$_words / 10 words',
                        style: ts(12.5,
                            w: FontWeight.w700, c: ok ? T.good : T.sub)))),
            const SizedBox(height: 16),
            SageButton(
              label:
                  ok ? 'Unlock my apps' : '${10 - _words} more words to unlock',
              disabled: !ok,
              onPressed: () {
                hap(Haptic.success);
                m.unlock(); // TODO(native): remove the real app shield once native blocking exists
              },
            ),
          ]),
        ),
      ),
    );
  }
}

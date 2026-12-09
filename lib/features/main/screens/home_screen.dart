import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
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
import 'package:sage/features/authentication/controller/auth_controller.dart';

const _shadow = [Shadow(color: Color(0x8C000000), blurRadius: 6)];

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    return Obx(
        () => u.profile.value.paid ? const _PaidHome() : const _FreeHome());
  }
}

class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.darkAlpha});
  final double darkAlpha;

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: Stack(
          children: [
            Positioned.fill(
                child: Image.asset(SageImages.home, fit: BoxFit.cover)),
            Positioned.fill(
              child: ColoredBox(
                  color: T.dark
                      ? Color.fromRGBO(16, 18, 13, darkAlpha)
                      : const Color.fromRGBO(245, 242, 234, 0.45)),
            ),
          ],
        ),
      );
}

// ── Free mode: SAGE is asleep ────────────────────────────────────────────────
class _FreeHome extends StatelessWidget {
  const _FreeHome();

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    final d = Get.find<DashboardController>();
    final name = u.profile.value.name;
    final week = d.s.weekHours.fold<double>(0, (a, b) => a + b);
    return Stack(
      children: [
        Positioned.fill(
          child: Stack(children: [
            Positioned.fill(
                child: Image.asset(SageImages.home, fit: BoxFit.cover)),
            Positioned.fill(
                child: ColoredBox(
                    color: T.dark
                        ? const Color.fromRGBO(16, 18, 13, 0.62)
                        : const Color.fromRGBO(245, 242, 234, 0.55))),
          ]),
        ),
        Positioned.fill(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(22, kTop, 22, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const SageMark(size: 26),
                  const SizedBox(width: 10),
                  Text('${greet()}, ${name.isEmpty ? 'friend' : name}',
                      style: ts(22, w: FontWeight.w700)),
                ]),
                const SizedBox(height: 4),
                Text("Here's your screen time. That's all the free app does.",
                    style: ts(13.5, c: T.sub)),
                const SizedBox(height: 20),
                AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('TODAY',
                          style: ts(12, w: FontWeight.w700, c: T.sub, ls: 2)),
                      const SizedBox(height: 4),
                      Text(fmtH(d.s.usedToday),
                          style: ts(46, w: FontWeight.w800)),
                      Container(
                          height: 1,
                          color: T.line,
                          margin: const EdgeInsets.symmetric(vertical: 16)),
                      Row(children: [
                        Expanded(child: _stat('This week', fmtH(week))),
                        Expanded(child: _stat('Daily average', fmtH(week / 7))),
                      ]),
                      const SizedBox(height: 16),
                      Text(
                          'Tracking every app, always. Insights, limits and your mentor stay off until SAGE is active.',
                          style: ts(11.5, c: T.sub, lh: 17)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                LockCard(
                  title: 'SAGE is asleep.',
                  line:
                      "Hey ${name.isEmpty ? 'there' : name} — I'm your mentor, but I can't help until SAGE is active. Snap on your puck and start your membership to wake me up: the limit ritual, daily coaching, and the nudge that actually works.",
                  cta: 'Wake up SAGE',
                ),
                const _RestartLink(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stat(String k, String v) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(k, style: ts(12, c: T.sub)),
          const SizedBox(height: 2),
          Text(v, style: ts(20, w: FontWeight.w800))
        ],
      );
}

class _RestartLink extends StatelessWidget {
  const _RestartLink();

  @override
  Widget build(BuildContext context) => Center(
        child: Tap(
          onTap: () => Get.find<AuthController>().signOut(),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 26, 8, 8),
              child: Text('↺  Restart demo', style: ts(12.5, c: T.sub))),
        ),
      );
}

// ── Paid home ────────────────────────────────────────────────────────────────
class _PaidHome extends StatelessWidget {
  const _PaidHome();

  @override
  Widget build(BuildContext context) {
    final u = Get.find<UserController>();
    final m = Get.find<MainController>();
    final d = Get.find<DashboardController>();
    return Stack(
      children: [
        const _Backdrop(darkAlpha: 0.5),
        const Positioned.fill(child: FloatingLeaves(count: 5)),
        Positioned.fill(
          child: Obx(() {
            final p = u.profile.value;
            final used = d.s.usedToday;
            final limit = p.limitHours;
            final over = used > limit;
            final connected = p.puckConnected;
            final streak = p.streak;
            final left = m.extendLeft.value;
            return SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 120),
              child: Column(
                children: [
                  if (!connected)
                    Tap(
                      onTap: () => u.up((x) => x.copyWith(puckConnected: true)),
                      child: Container(
                        margin: EdgeInsets.fromLTRB(16, kTop, 16, 0),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            color: kOver,
                            borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          const Text('⚠️',
                              style: TextStyle(
                                  fontSize: 20,
                                  decoration: TextDecoration.none)),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('SAGE puck disconnected',
                                      style: ts(14.5,
                                          w: FontWeight.w800, c: Colors.white)),
                                  const SizedBox(height: 2),
                                  Text(
                                      "You're unprotected — your limit won't buzz. Snap the puck back on your phone.",
                                      style: ts(12.5,
                                          c: Colors.white.withAlpha(235),
                                          lh: 17)),
                                ]),
                          ),
                          const SizedBox(width: 8),
                          Text('Reconnect ›',
                              style:
                                  ts(13, w: FontWeight.w800, c: Colors.white)),
                        ]),
                      ),
                    ),
                  SizedBox(
                    height: connected ? 322 : 250,
                    child: Stack(children: [
                      Positioned(
                        top: kTop - 2,
                        left: 22,
                        right: 22,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${greet()},',
                                      style: ts(14, c: kCream, sh: _shadow)),
                                  Text(p.name.isEmpty ? 'friend' : p.name,
                                      style: ts(24,
                                          w: FontWeight.w700,
                                          c: kCream,
                                          sh: _shadow)),
                                ]),
                            Tap(
                              onTap: () => u.up(
                                  (x) => x.copyWith(puckConnected: !connected)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                    color: connected
                                        ? const Color.fromRGBO(0, 0, 0, 0.42)
                                        : kOver,
                                    borderRadius: BorderRadius.circular(16)),
                                child: Column(children: [
                                  TinyLeaf(
                                      size: 20,
                                      color: connected
                                          ? const Color(0xFF7CE0A0)
                                          : Colors.white),
                                  const SizedBox(height: 3),
                                  Text(
                                      connected ? '${d.s.puckBattery}%' : 'OFF',
                                      style: ts(13,
                                          w: FontWeight.w800, c: kCream)),
                                ]),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Positioned(
                        top: kTop + 46,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Tap(
                            onTap: () => m.celebrate.value = streak > 0
                                ? (
                                    title: 'Day $streak!',
                                    sub:
                                        'Another day under your limit. The leaf is proud of you.'
                                  )
                                : (
                                    title: 'Day 0',
                                    sub:
                                        'Streak reset — stay under your limit tomorrow to start again.'
                                  ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 15, vertical: 8),
                              decoration: BoxDecoration(
                                  color: const Color.fromRGBO(0, 0, 0, 0.42),
                                  borderRadius: BorderRadius.circular(100)),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text('🔥',
                                        style: TextStyle(
                                            fontSize: 14,
                                            decoration: TextDecoration.none)),
                                    const SizedBox(width: 7,),
                                    Text(
                                        streak > 0
                                            ? '$streak-day streak'
                                            : 'Streak reset',
                                        style: ts(13.5,
                                            w: FontWeight.w800, c: kCream)),
                                    const SizedBox(width: 8),
                                    Text(
                                        streak > 0
                                            ? 'keep going'
                                            : 'day 0 · start again',
                                        style: ts(12.5,
                                            w: FontWeight.w600,
                                            c: const Color(0xFFE7D6A8))),
                                  ]),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: 2,
                        left: 0,
                        right: 0,
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          _LeafChar(onTap: () => m.open(OverlayKind.mentor)),
                          const SizedBox(height: 4),
                          Tap(
                            onTap: () => m.open(OverlayKind.mentor),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                  color: T.card,
                                  border: Border.all(color: T.line),
                                  borderRadius: BorderRadius.circular(100)),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('Ask Sage',
                                        style: ts(11.5, w: FontWeight.w600)),
                                    const SizedBox(width: 5),
                                    Text('›', style: ts(12, c: T.gold)),
                                  ]),
                            ),
                          ),
                        ]),
                      ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(30, 18, 30, 0),
                    child: Text(pickDaily(kMentorLines),
                        textAlign: TextAlign.center,
                        style: ts(14.5,
                            c: T.goldSoft, st: FontStyle.italic, lh: 21)),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Column(children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Tap(
                            onTap: () => m.open(OverlayKind.share),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                  color: T.card,
                                  border: Border.all(color: T.line),
                                  borderRadius: BorderRadius.circular(100)),
                              child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('↗',
                                        style: ts(14,
                                            w: FontWeight.w700, c: T.gold)),
                                    const SizedBox(width: 6),
                                    Text('Share stats',
                                        style: ts(12.5, w: FontWeight.w600)),
                                  ]),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (left != null)
                        _extendRing(left)
                      else
                        _limitRing(m, used, limit, over),
                      const SizedBox(height: 22),
                      Row(children: [
                        for (final id in const ['focus', 'sleep', 'balance'])
                          Expanded(
                              child: _PillarBubble(
                                  id: id, onTap: () => m.openPillar(id)))
                      ]),
                      const SizedBox(height: 8),
                      const _SageNotes(),
                      const SizedBox(height: 14),
                      _DistractingWidget(items: d.s.distracting),
                      const SizedBox(height: 14),
                      _RankTrail(onTap: () => m.open(OverlayKind.achieve)),
                      const _RestartLink(),
                    ]),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _extendRing(int left) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(children: [
          Ring(
            pct: left / 900,
            size: 230,
            stroke: 16,
            color: kOver,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                  style: ts(44, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('extra time', style: ts(13, c: T.sub)),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                    color: kOver.withAlpha(0x22),
                    borderRadius: BorderRadius.circular(100)),
                child: Text('⚠ streak at risk',
                    style: ts(12, w: FontWeight.w800, c: kOver)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Text('put it down before the timer ends', style: ts(12, c: T.sub)),
        ]),
      );

  Widget _limitRing(MainController m, double used, double limit, bool over) {
    final col = over ? kOver : T.good;
    return Tap(
      onTap: m.triggerLimit,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(children: [
          Ring(
            pct: used / limit,
            size: 230,
            stroke: 16,
            color: over ? kOver : T.gold,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(fmtH(used), style: ts(46, w: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('of ${fmtH(limit)} today', style: ts(14, c: T.sub)),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                decoration: BoxDecoration(
                    color: col.withAlpha(0x22),
                    borderRadius: BorderRadius.circular(100)),
                child: Text(
                    over ? 'over your line' : '${fmtH(limit - used)} left',
                    style: ts(12.5, w: FontWeight.w700, c: col)),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Text('tap to preview the limit moment ›', style: ts(12, c: T.sub)),
        ]),
      ),
    );
  }
}

// ── Pieces ───────────────────────────────────────────────────────────────────
class _LeafChar extends StatefulWidget {
  const _LeafChar({required this.onTap});
  final VoidCallback onTap;

  @override
  State<_LeafChar> createState() => _LeafCharState();
}

class _LeafCharState extends State<_LeafChar> with TickerProviderStateMixin {
  late final AnimationController _sway = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat(reverse: true);
  late final AnimationController _float = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _sway.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: SizedBox(
          height: 118,
          child: Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_sway, _float]),
              builder: (_, child) {
                final s = Curves.easeInOut.transform(_sway.value) * 2 - 1;
                final f = Curves.easeInOut.transform(_float.value);
                return Transform.translate(
                  offset: Offset(0, -9 * f),
                  child: Transform.rotate(
                      angle: s * 7 * math.pi / 180, child: child),
                );
              },
              child: CustomPaint(
                  size: const Size(94, 104), painter: _LeafCharPainter()),
            ),
          ),
        ),
      );
}

class _LeafCharPainter extends CustomPainter {
  Paint _line(double w, int alpha) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = T.gold.withAlpha(alpha);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 110);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(50, 54), width: 92, height: 100),
        Paint()..color = T.gold.withAlpha(36));
    final leaf = Path()
      ..moveTo(50, 6)
      ..cubicTo(20, 30, 18, 72, 50, 102)
      ..cubicTo(82, 72, 80, 30, 50, 6)
      ..close();
    canvas.drawPath(leaf, Paint()..color = T.good);
    canvas.drawPath(leaf, _line(3, 255));
    canvas.drawLine(
        const Offset(50, 14), const Offset(50, 96), _line(2.5, 217));
    final veins = Path()
      ..moveTo(50, 40)
      ..lineTo(34, 30)
      ..moveTo(50, 54)
      ..lineTo(32, 48)
      ..moveTo(50, 68)
      ..lineTo(36, 66)
      ..moveTo(50, 40)
      ..lineTo(66, 30)
      ..moveTo(50, 54)
      ..lineTo(68, 48)
      ..moveTo(50, 68)
      ..lineTo(64, 66);
    canvas.drawPath(veins, _line(1.6, 153));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

class _PillarBubble extends StatelessWidget {
  const _PillarBubble({required this.id, required this.onTap});
  final String id;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Get.find<DashboardController>().pillars[id]!;
    const sh = [Shadow(color: Color(0x2E000000), blurRadius: 4)];
    return Tap(
      onTap: onTap,
      pressedScale: 0.96,
      pressedOpacity: 1,
      child: Column(children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: p.accent.withAlpha(90), blurRadius: 15)
          ]),
          child: Ring(
            pct: p.score / 100,
            size: 94,
            stroke: 7,
            color: p.accent,
            track: T.dark
                ? Colors.white.withAlpha(36)
                : Colors.white.withAlpha(140),
            child:
                Text('${p.score}', style: ts(22, w: FontWeight.w800, sh: sh)),
          ),
        ),
        const SizedBox(height: 10),
        Text(p.label, style: ts(12.5, w: FontWeight.w700, sh: sh)),
      ]),
    );
  }
}

class _SageNotes extends StatelessWidget {
  const _SageNotes();

  @override
  Widget build(BuildContext context) => AppCard(
        margin: const EdgeInsets.only(top: 14),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SageMark(size: 15),
            const SizedBox(width: 8),
            Text('SAGE NOTICED',
                style: ts(11, w: FontWeight.w800, c: T.sub, ls: 2)),
          ]),
          const SizedBox(height: 8),
          for (var i = 0; i < kInsights.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kInsights[i].$1,
                    style: const TextStyle(
                        fontSize: 13, decoration: TextDecoration.none)),
                const SizedBox(width: 9),
                Expanded(child: Text(kInsights[i].$2, style: ts(12.5, lh: 17))),
              ]),
            ),
        ]),
      );
}

class _DistractingWidget extends StatelessWidget {
  const _DistractingWidget({required this.items});
  final List<(String, double)> items;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(children: [
          Row(children: [
            Container(
                width: 6,
                height: 6,
                decoration:
                    const BoxDecoration(shape: BoxShape.circle, color: kOver)),
            const SizedBox(width: 8),
            Text('Pulling at you today', style: ts(15, w: FontWeight.w700)),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final (name, hrs) in items)
              Expanded(
                child: Column(children: [
                  AppIcon(name: name, size: 50),
                  const SizedBox(height: 7),
                  Text(fmtH(hrs), style: ts(12.5, w: FontWeight.w800)),
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(10, c: T.sub)),
                ]),
              ),
          ]),
        ]),
      );
}

class _RankTrail extends StatelessWidget {
  const _RankTrail({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = Get.find<DashboardController>();
    final idx = d.rankIndex;
    final next = d.rankNext;
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('YOUR PATH', style: ts(11, w: FontWeight.w700, c: T.sub, ls: 2)),
        const SizedBox(height: 16),
        Stack(children: [
          Positioned(
              left: 12,
              right: 12,
              top: 8,
              height: 3,
              child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: T.line, borderRadius: BorderRadius.circular(2)))),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < kRanks.length; i++)
              Expanded(
                child: Column(children: [
                  Container(
                    width: i == idx ? 20 : 16,
                    height: i == idx ? 20 : 16,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i <= idx ? T.gold : T.bg2,
                      border: Border.all(
                          color: i <= idx ? T.gold : T.line, width: 2),
                    ),
                    child: i == idx
                        ? Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                                shape: BoxShape.circle, color: kInk))
                        : null,
                  ),
                  const SizedBox(height: 7),
                  Text(kRanks[i].$1.split(' ').first,
                      maxLines: 1,
                      style: ts(9,
                          w: i == idx ? FontWeight.w700 : FontWeight.w400,
                          c: i == idx ? T.gold : T.sub)),
                ]),
              ),
          ]),
        ]),
        const SizedBox(height: 14),
        Text(
            '${next != null ? '${next.$2 - d.points} points to ${next.$1}' : 'Top rank reached'}  ›',
            style: ts(13)),
      ]),
    );
  }
}

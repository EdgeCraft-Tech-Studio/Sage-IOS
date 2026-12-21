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
                      : const Color.fromRGBO(245, 242, 234, 0.72)),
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
                        : const Color.fromRGBO(245, 242, 234, 0.72))),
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
                  Expanded(
                    child: Text('${greet()}, ${name.isEmpty ? 'friend' : name}',
                        style: ts(25, w: FontWeight.w700, lh: 31)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text("A little awareness goes a long way.",
                    style: ts(13.5, c: T.sub)),
                const SizedBox(height: 20),
                AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Screen time today',
                          style: ts(13, w: FontWeight.w600, c: T.sub)),
                      const SizedBox(height: 4),
                      Text(fmtH(d.s.usedToday),
                          style: ts(44, w: FontWeight.w700)),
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
                          'View your screen time here. Insights, limits and your mentor are available with an active membership.',
                          style: ts(13, c: T.sub, lh: 20)),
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
          Text(v, style: ts(20, w: FontWeight.w700))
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
              child: Text('Restart demo', style: ts(12, c: T.sub))),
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
        const _Backdrop(darkAlpha: 0.62),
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
            final name = p.name.isEmpty ? 'friend' : p.name;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(22, kTop, 22, 120),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _greeting(
                        name: name,
                        connected: connected,
                        batteryLabel: '${d.s.puckBattery}%',
                        onToggle: () => u.up(
                          (x) => x.copyWith(puckConnected: !connected),
                        ),
                      ),
                      if (!connected) ...[
                        const SizedBox(height: 16),
                        _connectionNotice(
                          () => u.up((x) => x.copyWith(puckConnected: true)),
                        ),
                      ],
                      const SizedBox(height: 22),
                      Center(child: _streakBadge(m, streak)),
                      const SizedBox(height: 12),
                      _LeafChar(onTap: () => m.open(OverlayKind.mentor)),
                      const SizedBox(height: 4),
                      Center(child: _mentorButton(m)),
                      const SizedBox(height: 14),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          pickDaily(kMentorLines),
                          textAlign: TextAlign.center,
                          style: ts(14, c: _mutedHero, lh: 21),
                        ),
                      ),
                      const SizedBox(height: 30),
                      Text('Daily screen time',
                          textAlign: TextAlign.center,
                          style: ts(16, w: FontWeight.w600, c: _heroInk)),
                      const SizedBox(height: 16),
                      if (left != null)
                        _extendRing(left)
                      else
                        _limitRing(m, used, limit, over),
                      const SizedBox(height: 30),
                      Text('Your balance',
                          style: ts(18, w: FontWeight.w700, c: _heroInk)),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final id in const ['focus', 'sleep', 'balance'])
                            Expanded(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 3),
                                child: _PillarBubble(
                                  id: id,
                                  onTap: () => m.openPillar(id),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const _SageNotes(),
                      const SizedBox(height: 14),
                      _DistractingWidget(items: d.s.distracting),
                      const SizedBox(height: 14),
                      _RankTrail(onTap: () => m.open(OverlayKind.achieve)),
                      const SizedBox(height: 20),
                      _ShareProgress(onTap: () => m.open(OverlayKind.share)),
                      const _RestartLink(),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Color get _heroInk => T.dark ? kCream : kInk;
  Color get _mutedHero => T.dark ? kCream.withAlpha(210) : kInk.withAlpha(205);

  Widget _greeting({
    required String name,
    required bool connected,
    required String batteryLabel,
    required VoidCallback onToggle,
  }) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${greet()},', style: ts(14, c: _mutedHero, lh: 20)),
                const SizedBox(height: 3),
                Text(name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: ts(19, w: FontWeight.w400, c: _heroInk, lh: 35)),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Semantics(
            button: true,
            label: connected
                ? 'Puck connected, battery $batteryLabel'
                : 'Puck disconnected',
            child: Tap(
              onTap: onToggle,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: T.card,
                  border: Border.all(color: T.line),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TinyLeaf(size: 19, color: connected ? T.good : kOver),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Puck', style: ts(11, c: T.sub)),
                        const SizedBox(height: 2),
                        Text(connected ? batteryLabel : 'Offline',
                            style: ts(14, w: FontWeight.w700)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

  Widget _connectionNotice(VoidCallback onReconnect) => Tap(
        onTap: onReconnect,
        child: AppCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.bluetooth_disabled_rounded,
                  color: kOver, size: 23),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Puck disconnected',
                        style: ts(14, w: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('Reconnect your puck to receive haptic reminders.',
                        style: ts(13, c: T.sub, lh: 19)),
                    const SizedBox(height: 9),
                    Text('Reconnect ›',
                        style: ts(13, w: FontWeight.w700, c: T.gold)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _streakBadge(MainController m, int streak) => Tap(
        onTap: () => m.celebrate.value = streak > 0
            ? (
                title: 'Day $streak!',
                sub: 'Another day under your limit. The leaf is proud of you.'
              )
            : (
                title: 'Day 0',
                sub:
                    'Streak reset — stay under your limit tomorrow to start again.'
              ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: T.card,
            border: Border.all(color: T.line),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.local_fire_department_rounded,
                  color: T.gold, size: 19),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                    streak > 0 ? '$streak-day streak' : 'Day 0 · Start again',
                    style: ts(13, w: FontWeight.w700)),
              ),
            ],
          ),
        ),
      );

  Widget _mentorButton(MainController m) => Tap(
        onTap: () => m.open(OverlayKind.mentor),
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 10),
          decoration: BoxDecoration(
            color: T.card,
            border: Border.all(color: T.line),
            borderRadius: BorderRadius.circular(100),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Ask Sage', style: ts(13, w: FontWeight.w600)),
              const SizedBox(width: 7),
              Icon(Icons.arrow_forward_rounded, size: 15, color: T.gold),
            ],
          ),
        ),
      );

  Widget _extendRing(int left) => Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Ring(
              pct: (left / 900).clamp(0.0, 1.0).toDouble(),
              size: 230,
              stroke: 15,
              color: kOver,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                      '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                      style: ts(43, w: FontWeight.w700, c: _heroInk)),
                  const SizedBox(height: 4),
                  Text('Extra time', style: ts(13, c: _mutedHero)),
                  const SizedBox(height: 12),
                  _statusLabel('Streak at risk', kOver),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Put it down before the timer ends.',
              textAlign: TextAlign.center,
              style: ts(12, c: _mutedHero, lh: 18)),
        ],
      );

  Widget _limitRing(MainController m, double used, double limit, bool over) {
    final col = over ? kOver : T.good;
    final pct = limit > 0 ? (used / limit).clamp(0.0, 1.0).toDouble() : 0.0;
    return Tap(
      onTap: m.triggerLimit,
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Ring(
              pct: pct,
              size: 230,
              stroke: 15,
              color: over ? kOver : T.gold,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(fmtH(used),
                      style: ts(42, w: FontWeight.w700, c: _heroInk)),
                  const SizedBox(height: 4),
                  Text('of ${fmtH(limit)} daily limit',
                      style: ts(13, c: _mutedHero)),
                  const SizedBox(height: 12),
                  _statusLabel(
                      over ? 'Over your limit' : '${fmtH(limit - used)} left',
                      col),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text('Tap to preview the limit moment ›',
              textAlign: TextAlign.center,
              style: ts(12, c: _mutedHero, lh: 18)),
        ],
      ),
    );
  }

  Widget _statusLabel(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: T.card,
          border: Border.all(color: color.withAlpha(110)),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(label, style: ts(12, w: FontWeight.w600)),
      );
}

// Sharing is a secondary action, not part of the daily progress hero.
class _ShareProgress extends StatelessWidget {
  const _ShareProgress({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: T.gold.withAlpha(26),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(Icons.ios_share_rounded, color: T.gold, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Share your progress',
                      style: ts(15, w: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Preview your personal stats card.',
                      style: ts(12.5, c: T.sub, lh: 18)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: T.sub, size: 21),
          ],
        ),
      );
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
    return Tap(
      onTap: onTap,
      pressedScale: 0.96,
      pressedOpacity: 1,
      child: Column(children: [
        Container(
          decoration: BoxDecoration(shape: BoxShape.circle, boxShadow: [
            BoxShadow(color: p.accent.withAlpha(34), blurRadius: 12)
          ]),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Ring(
              pct: p.score / 100,
              size: 94,
              stroke: 7,
              color: p.accent,
              track: T.dark
                  ? Colors.white.withAlpha(36)
                  : Colors.white.withAlpha(140),
              child: Text('${p.score}', style: ts(23, w: FontWeight.w700)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(p.label,
            textAlign: TextAlign.center, style: ts(13, w: FontWeight.w600)),
      ]),
    );
  }
}

class _SageNotes extends StatelessWidget {
  const _SageNotes();

  @override
  Widget build(BuildContext context) => AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const SageMark(size: 15),
            const SizedBox(width: 8),
            Expanded(
                child: Text('Sage noticed', style: ts(16, w: FontWeight.w700))),
          ]),
          const SizedBox(height: 12),
          for (var i = 0; i < kInsights.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kInsights[i].$1,
                    style: const TextStyle(
                        fontSize: 13, decoration: TextDecoration.none)),
                const SizedBox(width: 9),
                Expanded(child: Text(kInsights[i].$2, style: ts(13.5, lh: 21))),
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
            Expanded(
                child: Text('Pulling at you today',
                    style: ts(16, w: FontWeight.w700))),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (final (name, hrs) in items)
              Expanded(
                child: Column(children: [
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: AppIcon(name: name, size: 46)),
                  const SizedBox(height: 7),
                  Text(fmtH(hrs), style: ts(13, w: FontWeight.w700)),
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ts(11, c: T.sub)),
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
        Text('Your path', style: ts(16, w: FontWeight.w700)),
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
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: ts(10,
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

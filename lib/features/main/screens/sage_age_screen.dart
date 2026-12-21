import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/main/controller/dashboard_controller.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// SAGE-AGE: the years you're on pace to save, with a living pulse. Built for sharing.
class SageAgeScreen extends StatefulWidget {
  const SageAgeScreen({super.key});

  @override
  State<SageAgeScreen> createState() => _SageAgeScreenState();
}

class _SageAgeScreenState extends State<SageAgeScreen> {
  static const _daysReq = 30;
  final _u = Get.find<UserController>();
  final _d = Get.find<DashboardController>();
  bool _shared = false;

  @override
  void initState() {
    super.initState();
    _d.refreshSageAge(); // TODO(backend): recomputed from real usage by the sage-age function
  }

  Future<void> _share(String years) async {
    hap(Haptic.success);
    try {
      await Share.share(
          "I'm on track to save $years years of my life from the soul-sucking device, with SAGE 🌱 How many are you losing? sageband.co");
    } catch (_) {}
    if (!mounted) return;
    setState(() => _shared = true);
    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted) setState(() => _shared = false);
    });
  }

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF0F120C),
        child: Stack(children: [
          Positioned.fill(
              child: Image.asset(SageImages.forest, fit: BoxFit.cover)),
          const Positioned.fill(
              child: ColoredBox(color: Color.fromRGBO(12, 14, 10, 0.8))),
          const Positioned.fill(child: FloatingLeaves(count: 7)),
          Positioned(
              top: kTop + 6,
              left: 0,
              right: 0,
              child: Center(
                  child: Text('SAGE-AGE',
                      style: ts(13, w: FontWeight.w800, c: T.gold, ls: 4)))),
          Positioned.fill(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Obx(() {
                  final p = _u.profile.value;
                  final live = _d.sageAge.value;
                  final before = p.avgHours ?? 5;
                  final cut = math.max(0.4, before - 1.6);
                  final remaining = math.max(10, 82 - (p.age ?? 24));
                  final localYears =
                      math.max(0.5, (cut * remaining / 16 * 10).round() / 10);
                  final daysUsed = live?.daysTracked ?? 34;
                  final ready =
                      live != null ? live.ready : daysUsed >= _daysReq;
                  final years = fmtNum(live?.yearsSaved ?? localYears);
                  return ready
                      ? _reveal(years, live?.headline)
                      : _progress(daysUsed);
                }),
              ),
            ),
          ),
        ]),
      );

  Widget _progress(int daysUsed) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Ring(
          pct: daysUsed / _daysReq,
          size: 190,
          stroke: 10,
          track: Colors.white.withAlpha(36),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$daysUsed',
                style: ts(40, w: FontWeight.w800, c: Colors.white)),
            Text('of $_daysReq days',
                style: ts(13, c: Colors.white.withAlpha(179))),
          ]),
        ),
        const SizedBox(height: 26),
        Text('Almost there.', style: ts(23, w: FontWeight.w800, c: kCream)),
        const SizedBox(height: 10),
        Text(
            "${_daysReq - daysUsed} more days of real habits and SAGE can show the years you're winning back.",
            textAlign: TextAlign.center,
            style: ts(15, c: Colors.white.withAlpha(184), lh: 22)),
      ]);

  Widget _reveal(String years, String? headline) =>
      Column(mainAxisSize: MainAxisSize.min, children: [
        Text("You're on track to save",
            textAlign: TextAlign.center,
            style: ts(22, w: FontWeight.w600, c: kCream)),
        SizedBox(
          width: 240,
          height: 240,
          child: Stack(alignment: Alignment.center, children: [
            const PulseHalo(size: 224, delay: 0),
            const PulseHalo(size: 224, delay: 730),
            const PulseHalo(size: 224, delay: 1460),
            Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color.fromRGBO(199, 162, 78, 0.12),
                  border: Border.all(color: T.gold, width: 2.5)),
              child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(years,
                        style: ts(90,
                            w: FontWeight.w800,
                            c: T.gold,
                            lh: 94,
                            sh: [
                              const Shadow(
                                  color: Color.fromRGBO(199, 162, 78, 0.55),
                                  blurRadius: 22)
                            ])),
                    const SizedBox(height: 2),
                    Text('YEARS',
                        style: ts(16, w: FontWeight.w700, c: kCream, ls: 1)),
                  ]),
            ),
          ]),
        ),
        const SizedBox(height: 18),
        ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text('of your life, back from the\nsoul-sucking device.',
                textAlign: TextAlign.center,
                style: ts(22, w: FontWeight.w800, c: kCream, lh: 29))),
        if (headline != null && headline.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 300),
                child: Text('“$headline”',
                    textAlign: TextAlign.center,
                    style: ts(14.5, c: T.gold, st: FontStyle.italic, lh: 20))),
          ),
        const SizedBox(height: 34),
        Tap(
          onTap: () => _share(years),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 34, vertical: 14),
            decoration: BoxDecoration(
                color: T.gold, borderRadius: BorderRadius.circular(26)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(_shared ? 'Saved to share ✓' : 'Share my progress',
                  style: ts(16, w: FontWeight.w800, c: kInk)),
              if (!_shared)
                Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text('↗', style: ts(17, c: kInk))),
            ]),
          ),
        ),
      ]);
}

/// A radar-style ring that expands and fades forever.
class PulseHalo extends StatefulWidget {
  const PulseHalo({super.key, required this.size, required this.delay});
  final double size;
  final int delay;

  @override
  State<PulseHalo> createState() => _PulseHaloState();
}

class _PulseHaloState extends State<PulseHalo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delay), () {
      if (mounted) _c.repeat();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = Curves.easeOut.transform(_c.value);
          final raw = _c.value;
          final op = raw < 0.12
              ? 0.45 * (raw / 0.12)
              : 0.45 * (1 - (raw - 0.12) / 0.88);
          return Opacity(
            opacity: op.clamp(0.0, 1.0).toDouble(),
            child: Transform.scale(
              scale: 0.92 + 0.83 * t,
              child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: T.gold, width: 2))),
            ),
          );
        },
      );
}

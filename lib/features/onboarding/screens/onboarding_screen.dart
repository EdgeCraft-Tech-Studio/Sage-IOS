import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/onboarding/controller/onboarding_controller.dart';
import 'package:sage/features/onboarding/screens/onboarding_setup_steps.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// Hosts the whole onboarding flow. Each step fades in on mount (FadeIn).
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  Widget _page(ObStep s) {
    switch (s) {
      case ObStep.welcome:
        return const ObWelcome(key: ValueKey('welcome'));
      case ObStep.name:
        return const ObName(key: ValueKey('name'));
      case ObStep.age:
        return const ObAge(key: ValueKey('age'));
      case ObStep.hours:
        return const ObHours(key: ValueKey('hours'));
      case ObStep.reveal:
        return const ObReveal(key: ValueKey('reveal'));
      case ObStep.limit:
        return const ObLimit(key: ValueKey('limit'));
      case ObStep.permission:
        return const ObPermission(key: ValueKey('permission'));
      case ObStep.apps:
        return const ObApps(key: ValueKey('apps'));
      case ObStep.connect:
        return const ObConnect(key: ValueKey('connect'));
      case ObStep.guide:
        return const ObGuide(key: ValueKey('guide'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ob = Get.find<OnboardingController>();
    return Scaffold(
        backgroundColor: T.bg, body: Obx(() => _page(ob.step.value)));
  }
}

// ── Welcome ──────────────────────────────────────────────────────────────────
class ObWelcome extends StatelessWidget {
  const ObWelcome({super.key});

  @override
  Widget build(BuildContext context) {
    final ob = Get.find<OnboardingController>();
    final soft = kCream.withAlpha(209);
    return FadeIn(
      child: Stack(
        children: [
          Positioned.fill(
              child: Image.asset(SageImages.welcome, fit: BoxFit.cover)),
          const Positioned.fill(
              child: const ColoredBox(color: const Color.fromRGBO(12, 14, 10, 0.55))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 30),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Wordmark(size: 64, color: kCream),
                const SizedBox(height: 34),
                Text('A mentor for your screen time.',
                    textAlign: TextAlign.center,
                    style: ts(22, w: FontWeight.w600, c: kCream, lh: 30)),
                const SizedBox(height: 12),
                Text(
                    'Not a cop. Sage nudges, reflects, and hands the day back to you.',
                    textAlign: TextAlign.center,
                    style: ts(15.5, c: soft, lh: 23)),
              ],
            ),
          ),
          Positioned(
            left: 30,
            right: 30,
            bottom: 54,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SageButton(label: 'Begin', onPressed: ob.next),
                const SizedBox(height: 16),
                Text('Takes about a minute.',
                    textAlign: TextAlign.center, style: ts(12, c: soft)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Name ─────────────────────────────────────────────────────────────────────
class ObName extends StatefulWidget {
  const ObName({super.key});

  @override
  State<ObName> createState() => _ObNameState();
}

class _ObNameState extends State<ObName> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  late final TextEditingController _ctl =
      TextEditingController(text: _user.profile.value.name)
        ..addListener(() => setState(() {}));

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _ctl.text.trim();
    if (v.isEmpty) return;
    _user.up((p) => p.copyWith(name: v));
    _ob.next();
  }

  @override
  Widget build(BuildContext context) => StepShell(
        onBack: _ob.back,
        kicker: 'ABOUT YOU',
        title: 'What should\nSage call you?',
        bottom: SageButton(
            label: 'Continue',
            disabled: _ctl.text.trim().isEmpty,
            onPressed: _submit),
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 44),
            child: Center(
              child: UnderlineInput(
                  controller: _ctl,
                  hint: 'your name',
                  fontSize: 34,
                  lineWidth: 220,
                  onSubmitted: (_) => _submit()),
            ),
          ),
        ],
      );
}

// ── Age ──────────────────────────────────────────────────────────────────────
class ObAge extends StatefulWidget {
  const ObAge({super.key});

  @override
  State<ObAge> createState() => _ObAgeState();
}

class _ObAgeState extends State<ObAge> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  final _items = List<int>.generate(78, (i) => 13 + i); // 13..90
  late int _v = _user.profile.value.age ?? 22;

  @override
  Widget build(BuildContext context) => StepShell(
        onBack: _ob.back,
        kicker: 'ABOUT YOU',
        title: 'How old are you?',
        sub: 'Sage tailors your reflections to where you are in life.',
        bottom: SageButton(
          label: 'Continue',
          onPressed: () {
            _user.up((p) => p.copyWith(age: _v));
            _ob.next();
          },
        ),
        children: [
          const SizedBox(height: 60),
          Wheel(
              items: _items,
              value: _v,
              onChanged: (v) => setState(() => _v = v)),
        ],
      );
}

// ── Hours ────────────────────────────────────────────────────────────────────
class ObHours extends StatefulWidget {
  const ObHours({super.key});

  @override
  State<ObHours> createState() => _ObHoursState();
}

class _ObHoursState extends State<ObHours> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  final _items = List<int>.generate(14, (i) => i + 1); // 1..14
  late int _v = (_user.profile.value.avgHours ?? 4).round();

  @override
  Widget build(BuildContext context) => StepShell(
        onBack: _ob.back,
        kicker: 'THE TRUTH',
        title: 'On an average day,\nhow long on your phone?',
        sub: 'Be honest — Screen Time already knows.',
        bottom: SageButton(
          label: 'Continue',
          onPressed: () {
            _user.up((p) => p.copyWith(avgHours: _v.toDouble()));
            _ob.next();
          },
        ),
        children: [
          const SizedBox(height: 44),
          Wheel(
              items: _items,
              value: _v,
              onChanged: (v) => setState(() => _v = v),
              fmt: (n) => fmtH(n)),
          const SizedBox(height: 26),
          Center(
            child: Column(
              children: [
                Text("that's", style: ts(14, c: T.sub)),
                const SizedBox(height: 2),
                Text('${(_v * 365 / 24).round()} days a year',
                    style: ts(36, w: FontWeight.w800, c: T.goldSoft)),
              ],
            ),
          ),
        ],
      );
}

// ── Reveal ───────────────────────────────────────────────────────────────────
class ObReveal extends StatelessWidget {
  const ObReveal({super.key});

  @override
  Widget build(BuildContext context) {
    final user = Get.find<UserController>();
    final ob = Get.find<OnboardingController>();
    final avg = user.profile.value.avgHours ?? 4;
    final days = (avg * 365 / 24).round();
    final pctYear = ((avg / 24) * 100).round();

    return StepShell(
      onBack: ob.back,
      kicker: 'THE HONEST PART',
      scroll: false,
      bottom: SageButton(label: 'Set my limit', onPressed: ob.next),
      overlays: [
        Positioned(
          top: kTop + 34,
          right: 18,
          width: 164,
          child: WalkingLeaf(
              caption:
                  "hey — that's $pctYear% of your year, gone to a screen you won't even remember."),
        ),
      ],
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(26, 0, 26, 60),
            child: ObCenteredScroll(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("At ${fmtH(avg)} a day, you'll spend",
                      style: ts(16, c: T.sub)),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$days',
                          style: ts(80, w: FontWeight.w800, c: T.gold)),
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 16),
                        child: Text('days', style: ts(26, w: FontWeight.w700)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                        color: kOver, borderRadius: BorderRadius.circular(8)),
                    child: Text('WASTED THIS YEAR',
                        style: ts(13,
                            w: FontWeight.w800, c: Colors.white, ls: 1.5)),
                  ),
                  const SizedBox(height: 18),
                  Text('looking down at a screen.',
                      style: ts(20, w: FontWeight.w600, lh: 28)),
                  const SizedBox(height: 14),
                  Text(
                      "That's not a scold — it's the number Sage helps you shrink. Let's draw a line.",
                      style: ts(15, c: T.sub, lh: 23)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A little leaf that walks in, bobs, sways and speaks.
class WalkingLeaf extends StatefulWidget {
  const WalkingLeaf({super.key, required this.caption});
  final String caption;

  @override
  State<WalkingLeaf> createState() => _WalkingLeafState();
}

class _WalkingLeafState extends State<WalkingLeaf>
    with TickerProviderStateMixin {
  late final AnimationController _walk = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400))
    ..forward();
  late final AnimationController _bob = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 700))
    ..repeat(reverse: true);
  late final AnimationController _sway = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600))
    ..repeat();
  late final AnimationController _bubble = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));
  late final Animation<double> _walkC =
      CurvedAnimation(parent: _walk, curve: Curves.easeOutCubic);
  late final Animation<double> _bobC =
      CurvedAnimation(parent: _bob, curve: Curves.easeInOut);
  late final Animation<double> _bubbleC =
      CurvedAnimation(parent: _bubble, curve: Curves.easeInOut);

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) _bubble.forward();
    });
  }

  @override
  void dispose() {
    _walk.dispose();
    _bob.dispose();
    _sway.dispose();
    _bubble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FadeTransition(
            opacity: _bubbleC,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  constraints: const BoxConstraints(maxWidth: 172),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                      color: T.card,
                      border: Border.all(color: T.gold),
                      borderRadius: BorderRadius.circular(14)),
                  child: Text(widget.caption, style: ts(11.5, lh: 16)),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 30),
                  child: Transform.translate(
                    offset: const Offset(0, -1),
                    child: CustomPaint(
                        size: const Size(14, 10),
                        painter: _TailPainter(T.gold)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AnimatedBuilder(
              animation: Listenable.merge([_walkC, _bobC, _sway]),
              builder: (_, child) => Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..translate(50 * (1 - _walkC.value), -7 * _bobC.value)
                  ..rotateZ(
                      math.sin(2 * math.pi * _sway.value) * 9 * math.pi / 180)
                  ..scale(0.4 + 0.6 * _walkC.value),
                child: child,
              ),
              child: const FaceLeaf(size: 78),
            ),
          ),
        ],
      );
}

class _TailPainter extends CustomPainter {
  _TailPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(size.width, 0)
          ..lineTo(size.width / 2, size.height)
          ..close(),
        Paint()..color = color,
      );

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color;
}

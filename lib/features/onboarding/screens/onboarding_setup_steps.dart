import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/features/main/controller/user_controller.dart';
import 'package:sage/features/onboarding/controller/onboarding_controller.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// Centers its child when there is room and scrolls when there isn't.
/// This is what prevents "bottom overflowed by N pixels" on small screens.
class ObCenteredScroll extends StatelessWidget {
  const ObCenteredScroll({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, box) => SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: box.maxHeight),
            child:
                Center(child: SizedBox(width: double.infinity, child: child)),
          ),
        ),
      );
}

// ── Limit ────────────────────────────────────────────────────────────────────
class ObLimit extends StatefulWidget {
  const ObLimit({super.key});

  @override
  State<ObLimit> createState() => _ObLimitState();
}

class _ObLimitState extends State<ObLimit> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  final _items = List<int>.generate(6, (i) => i + 1); // whole hours 1..6
  late int _v = _user.profile.value.limitHours.round().clamp(1, 6);

  @override
  Widget build(BuildContext context) {
    final p = _user.profile.value;
    final avg = p.avgHours ?? 4;
    final saved = (avg - _v).clamp(0.0, 24.0).toDouble();
    final yearsLeft = ((84 - (p.age ?? 22)).clamp(1, 200)).toInt();
    final daysYear = (saved * 365 / 24).round();
    final daysLife = (saved * 365 * yearsLeft / 24).round();
    final yearsLife = (daysLife / 365).toStringAsFixed(1);

    return StepShell(
      onBack: _ob.back,
      kicker: 'YOUR LINE',
      title: 'Where should Sage\ndraw the line?',
      sub: 'Your daily budget. Move it anytime.',
      bottomInset: 38,
      bottom: SageButton(
        label: 'Lock it in',
        onPressed: () {
          _user.up((u) => u.copyWith(limitHours: _v.toDouble()));
          _ob.next();
        },
      ),
      children: [
        const SizedBox(height: 30),
        Wheel(
            items: _items,
            value: _v,
            onChanged: (v) => setState(() => _v = v),
            fmt: (n) => fmtH(n)),
        if (saved > 0)
          Padding(
            padding: const EdgeInsets.only(top: 30),
            child: Center(
              child: Column(
                children: [
                  Text("you'd reclaim", style: ts(13.5, c: T.sub, ls: 0.5)),
                  Pulse(
                    child: Text('$daysYear days',
                        style: ts(54, w: FontWeight.w800, c: T.gold, sh: [
                          Shadow(color: T.gold.withAlpha(0x77), blurRadius: 14)
                        ])),
                  ),
                  const SizedBox(height: 2),
                  Text('in the next year alone',
                      style: ts(15, w: FontWeight.w600, c: T.goldSoft)),
                  Container(
                      height: 1,
                      width: 130,
                      color: T.line,
                      margin: const EdgeInsets.symmetric(vertical: 22)),
                  Text('over the rest of your life', style: ts(13, c: T.sub)),
                  const SizedBox(height: 4),
                  Text('${groupDigits(daysLife)} days',
                      style: ts(26,
                          w: FontWeight.w800,
                          deco: TextDecoration.underline,
                          decoColor: T.gold)),
                  const SizedBox(height: 5),
                  Text('≈ $yearsLife years reclaimed',
                      style:
                          ts(16, w: FontWeight.w700, c: T.goldSoft, ls: 0.3)),
                ],
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text('a gentle place to start',
                textAlign: TextAlign.center, style: ts(14, c: T.sub)),
          ),
      ],
    );
  }
}

// ── Permission ───────────────────────────────────────────────────────────────
class ObPermission extends StatelessWidget {
  const ObPermission({super.key});

  @override
  Widget build(BuildContext context) {
    final ob = Get.find<OnboardingController>();
    final h = MediaQuery.sizeOf(context).height;
    final big = h < 700 ? 34.0 : 42.0; // smaller headline on short phones
    return FadeIn(
      child: Padding(
        padding: EdgeInsets.fromLTRB(30, kTop + 8, 30, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: ob.back,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('‹', style: ts(24, c: T.sub)),
              ),
            ),
            Expanded(
              child: ObCenteredScroll(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ONE RULE',
                        style: ts(12, w: FontWeight.w800, c: T.gold, ls: 3)),
                    const SizedBox(height: 18),
                    Text('TRACK ALL\nAPPS OR\nNOTHING\nAT ALL.',
                        style: ts(big,
                            w: FontWeight.w800, lh: big * 1.095, ls: -0.5)),
                    const SizedBox(height: 18),
                    Text(
                      "SAGE watches your whole phone — every app's screen time. No cherry-picking the easy ones, no cheating yourself. It's the only way your breakdown is real and your mentor can be honest.",
                      style: ts(16, c: T.sub, lh: 24),
                    ),
                    const SizedBox(height: 16),
                    Text.rich(
                      TextSpan(
                        style: ts(13, c: T.sub, lh: 20),
                        children: [
                          const TextSpan(text: 'We only ever see '),
                          TextSpan(
                              text: 'time per app',
                              style: ts(13, w: FontWeight.w700, lh: 20)),
                          const TextSpan(
                              text:
                                  " — never what's on your screen, never your messages. We never sell your data."),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.only(bottom: h < 700 ? 24 : 44, top: 8),
              child: Column(
                children: [
                  SageButton(
                    label: 'Track everything',
                    onPressed: () async {
                      await ob
                          .requestTrackingAccess(); // TODO(native): request Screen Time authorization / pair puck
                      ob.next();
                    },
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: ob.back,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text('not for me', style: ts(14, c: T.sub)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Apps ─────────────────────────────────────────────────────────────────────
class _Bubbles extends StatelessWidget {
  const _Bubbles({required this.selected, required this.onToggle});
  final List<String> selected;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (final a in kApps)
            _Bubble(
                label: a, on: selected.contains(a), onTap: () => onToggle(a)),
        ],
      );
}

class _Bubble extends StatefulWidget {
  const _Bubble({required this.label, required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  State<_Bubble> createState() => _BubbleState();
}

class _BubbleState extends State<_Bubble> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: Opacity(
          opacity: _down ? 0.85 : 1,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: widget.on ? T.gold : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
              border:
                  Border.all(color: widget.on ? T.gold : T.line, width: 1.5),
            ),
            child: Text(widget.label,
                style: ts(14.5,
                    w: widget.on ? FontWeight.w700 : FontWeight.w500,
                    c: widget.on ? kInk : T.text)),
          ),
        ),
      );
}

class ObApps extends StatefulWidget {
  const ObApps({super.key});

  @override
  State<ObApps> createState() => _ObAppsState();
}

class _ObAppsState extends State<ObApps> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  int _sub = 0; // 0 = work apps, 1 = struggle apps
  late final List<String> _work = List.of(_user.profile.value.workApps);
  late final List<String> _str = List.of(_user.profile.value.struggleApps);

  void _toggle(List<String> list, String a) =>
      setState(() => list.contains(a) ? list.remove(a) : list.add(a));

  Widget _scroller(List<String> list) => Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 110),
          child: _Bubbles(selected: list, onToggle: (a) => _toggle(list, a)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_sub == 0) {
      return StepShell(
        key: const ValueKey('work'),
        onBack: _ob.back,
        kicker: 'YOUR APPS',
        title: 'Which apps are for work?',
        sub:
            'These won’t count against your limit. Sage is watching — don’t pad the list. 😉',
        scroll: false,
        bottomInset: 40,
        bottom: SageButton(
          label:
              _work.isNotEmpty ? 'Continue (${_work.length})' : 'None of these',
          onPressed: () {
            _user.up((p) => p.copyWith(workApps: List.of(_work)));
            setState(() => _sub = 1);
          },
        ),
        children: [_scroller(_work)],
      );
    }
    return StepShell(
      key: const ValueKey('struggle'),
      onBack: () => setState(() => _sub = 0),
      kicker: 'YOUR APPS',
      title: 'Which do you struggle to put down?',
      sub:
          'The honest ones. Sage will track these hardest and tell you, week by week, if you’re winning.',
      scroll: false,
      bottomInset: 40,
      bottom: SageButton(
        label: _str.isNotEmpty ? 'That’s me (${_str.length})' : 'Skip for now',
        onPressed: () {
          _user.up((p) => p.copyWith(struggleApps: List.of(_str)));
          _ob.next();
        },
      ),
      children: [_scroller(_str)],
    );
  }
}

// ── Connect puck ─────────────────────────────────────────────────────────────
class PhonePuck extends StatefulWidget {
  const PhonePuck({super.key, required this.go});
  final bool go;

  @override
  State<PhonePuck> createState() => _PhonePuckState();
}

class _PhonePuckState extends State<PhonePuck> with TickerProviderStateMixin {
  late final AnimationController _depth = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 950));
  late final AnimationController _r1 = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500));
  late final AnimationController _r2 = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2250));
  late final Animation<double> _dC =
      CurvedAnimation(parent: _depth, curve: Curves.easeInOutCubic);
  late final Animation<double> _r1C =
      CurvedAnimation(parent: _r1, curve: Curves.easeOutCubic);
  late final Animation<double> _r2C = CurvedAnimation(
      parent: _r2,
      curve: const Interval(750 / 2250, 1, curve: Curves.easeOutCubic));
  Timer? _ringTimer;
  bool _done = false;

  @override
  void didUpdateWidget(covariant PhonePuck old) {
    super.didUpdateWidget(old);
    if (widget.go && !old.go) _start();
  }

  void _start() {
    _depth.forward().whenComplete(() {
      if (!mounted) return;
      setState(() => _done = true);
      hap(Haptic.success);
    });
    _ringTimer = Timer(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      _r1.repeat();
      _r2.repeat();
    });
  }

  @override
  void dispose() {
    _ringTimer?.cancel();
    _depth.dispose();
    _r1.dispose();
    _r2.dispose();
    super.dispose();
  }

  Widget _ring(Animation<double> a) => AnimatedBuilder(
        animation: a,
        builder: (_, __) => Opacity(
          opacity: 0.5 * (1 - a.value),
          child: Transform.scale(
            scale: 0.5 + 1.4 * a.value,
            child: Container(
              width: 104,
              height: 104,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: T.gold, width: 2)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 320,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 152,
              height: 306 - 30,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: T.card,
                borderRadius: BorderRadius.circular(36),
                border: Border.all(color: T.line, width: 2),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                          width: 46,
                          height: 6,
                          decoration: BoxDecoration(
                              color: T.line,
                              borderRadius: BorderRadius.circular(3))),
                    ),
                  ),
                  if (widget.go) ...[_ring(_r1C), _ring(_r2C)],
                  AnimatedBuilder(
                    animation: _dC,
                    builder: (_, child) => Opacity(
                      opacity: 1 - 0.5 * _dC.value,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..translate(0.0, -38 * (1 - _dC.value))
                          ..scale(1.42 - 0.64 * _dC.value),
                        child: child,
                      ),
                    ),
                    child: Container(
                      width: 92,
                      height: 92,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: T.bg2,
                        border: Border.all(color: T.gold, width: 2),
                        boxShadow: [
                          BoxShadow(
                              color: T.gold.withAlpha(128), blurRadius: 16)
                        ],
                      ),
                      child: const SageMark(size: 44),
                    ),
                  ),
                  // The phone's glass slides over the puck as it settles onto the back.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedBuilder(
                        animation: _dC,
                        builder: (_, __) {
                          final v = _dC.value;
                          final o = v <= 0.6 ? 0.0 : (v - 0.6) / 0.4 * 0.9;
                          return Opacity(
                            opacity: o,
                            child: ColoredBox(
                              color: T.dark
                                  ? const Color.fromRGBO(18, 20, 15, 0.5)
                                  : const Color.fromRGBO(245, 242, 234, 0.5),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(_done ? 'Connected ✓' : ' ',
                style: ts(14, w: FontWeight.w700, c: _done ? T.good : T.sub)),
          ],
        ),
      );
}

class ObConnect extends StatefulWidget {
  const ObConnect({super.key});

  @override
  State<ObConnect> createState() => _ObConnectState();
}

class _ObConnectState extends State<ObConnect> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  int _sub = 0; // 0 = attach, 1 = name it
  bool _go = false;
  late final TextEditingController _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _snap() async {
    setState(() => _go = true);
    await _ob
        .pairPuck(); // TODO(native): request Screen Time authorization / pair puck
    await Future<void>.delayed(const Duration(milliseconds: 1950));
    if (mounted) setState(() => _sub = 1);
  }

  @override
  Widget build(BuildContext context) {
    if (_sub == 0) {
      return StepShell(
        key: const ValueKey('attach'),
        onBack: _ob.back,
        kicker: 'CONNECT',
        scroll: false,
        bottom: !_go
            ? SageButton(label: 'It’s on', onPressed: _snap)
            : Text('Snapping in…',
                textAlign: TextAlign.center, style: ts(15, c: T.sub)),
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(26, 0, 26, 40),
              child: ObCenteredScroll(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PhonePuck(go: _go),
                    const SizedBox(height: 10),
                    Text('Attach Sage to the back of your phone.',
                        textAlign: TextAlign.center,
                        style: ts(24, w: FontWeight.w700)),
                    const SizedBox(height: 10),
                    Text(
                        'Hold it near the back — MagSafe pulls it in with a gentle click.',
                        textAlign: TextAlign.center,
                        style: ts(15, c: T.sub, lh: 22)),
                    // TODO(native): real attach detection replaces the "It's on" tap (kPuckNative)
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    return StepShell(
      key: const ValueKey('name-puck'),
      onBack: () => setState(() => _sub = 0),
      kicker: 'ALMOST THERE',
      title: 'Name your puck',
      sub: 'Give it something you’ll smile at when it buzzes.',
      bottom: SageButton(
        label: 'Finish setup',
        onPressed: () {
          final n = _name.text.trim();
          _user.up((p) => p.copyWith(puck: n.isEmpty ? 'Sage' : n, perm: true));
          _ob.next();
        },
      ),
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 40),
          child: Center(
            child: Column(
              children: [
                Container(
                  width: 118,
                  height: 118,
                  margin: const EdgeInsets.only(bottom: 24),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: T.gold, width: 2)),
                  child: Image.asset(SageImages.puck, fit: BoxFit.cover),
                ),
                UnderlineInput(
                    controller: _name,
                    hint: 'Sage',
                    fontSize: 30,
                    lineWidth: 200),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// ── Guide ────────────────────────────────────────────────────────────────────
class ObGuide extends StatelessWidget {
  const ObGuide({super.key});

  @override
  Widget build(BuildContext context) {
    final ob = Get.find<OnboardingController>();
    return FadeIn(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, kTop + 10, 24, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SageMark(size: 44),
            const SizedBox(height: 16),
            Text("YOU'RE ALL SET",
                style: ts(12, w: FontWeight.w800, c: T.gold, ls: 2)),
            const SizedBox(height: 6),
            Text('How SAGE works', style: ts(28, w: FontWeight.w800)),
            const SizedBox(height: 6),
            Text('A 30-second walkthrough so nothing surprises you.',
                style: ts(14.5, c: T.sub, lh: 21)),
            const SizedBox(height: 18),
            for (final (icon, title, desc) in kGuideSteps)
              SageCard(
                margin: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      margin: const EdgeInsets.only(right: 14),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: T.bg2,
                          border: Border.all(color: T.line)),
                      child: Text(icon,
                          style: const TextStyle(
                              fontSize: 20, decoration: TextDecoration.none)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: ts(16.5, w: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text(desc, style: ts(13.5, c: T.sub, lh: 19)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            SageButton(label: 'Enter SAGE', onPressed: ob.finish),
          ],
        ),
      ),
    );
  }
}

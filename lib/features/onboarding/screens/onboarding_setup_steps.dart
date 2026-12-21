import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sage/common/widgets/sage_painters.dart';
import 'package:sage/common/widgets/sage_visuals.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/core/native/models/app_selection.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/features/apps/app_selection_controller.dart';
import 'package:sage/features/apps/app_setup.dart';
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
class ObPermission extends StatefulWidget {
  const ObPermission({super.key});

  @override
  State<ObPermission> createState() => _ObPermissionState();
}

class _ObPermissionState extends State<ObPermission> {
  final _ob = Get.find<OnboardingController>();
  final _once = OnceAtATime();
  bool _busy = false;

  /// True after the user said no (or Apple's sheet failed): shows the friendly "later" options.
  bool _declined = false;

  /// Skipping is always allowed: Sage reminds the user later (top card + Settings).
  void _later() {
    fireAndForget(Get.find<AppSelectionController>().markSkipped);
    _ob.next();
  }

  Future<void> _allow() async {
    await _once.run(() async {
      setState(() => _busy = true);
      final ok = await _ob.requestTrackingAccess();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _declined = !ok;
      });
      if (ok) {
        hap(Haptic.success);
        _ob.next();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final big = h < 700 ? 34.0 : 40.0; // smaller headline on short phones
    return FadeIn(
      child: Padding(
        padding: EdgeInsets.fromLTRB(30, kTop + 8, 30, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _busy ? null : _ob.back,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text('‹  Back', style: ts(15, c: T.sub)),
              ),
            ),
            Expanded(
              child: ObCenteredScroll(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ONE QUICK YES',
                        style: ts(12, w: FontWeight.w800, c: T.gold, ls: 3)),
                    const SizedBox(height: 18),
                    Text('Let Sage see\nyour screen\ntime.',
                        style: ts(big,
                            w: FontWeight.w800, lh: big * 1.12, ls: -0.5)),
                    const SizedBox(height: 18),
                    Text(
                      'Apple will ask you once. Then you choose which apps Sage counts, and Sage helps you keep them in check.',
                      style: ts(16, c: T.sub, lh: 24),
                    ),
                    const SizedBox(height: 18),
                    const _PrivacyLine(
                        icon: Icons.lock_rounded,
                        text: 'Which apps you use stays on your iPhone.'),
                    const _PrivacyLine(
                        icon: Icons.visibility_off_rounded,
                        text: 'Never your screen, never your messages.'),
                    const _PrivacyLine(
                        icon: Icons.favorite_rounded,
                        text: 'We never sell your data.'),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      child: _declined
                          ? AppCard(
                              margin: const EdgeInsets.only(top: 14),
                              borderColor: T.gold.withAlpha(0x66),
                              child: Text(
                                'No worries. You can turn it on any time in iPhone Settings › Screen Time, or try again now.',
                                style: ts(14, c: T.sub, lh: 20),
                              ),
                            )
                          : const SizedBox(width: double.infinity),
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
                    label: _busy
                        ? 'Waiting for Apple…'
                        : (_declined ? 'Try again' : 'Allow Screen Time'),
                    disabled: _busy,
                    onPressed: _allow,
                  ),
                  if (_declined)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _TextLink(
                            label: 'Open Settings',
                            onTap: () => fireAndForget(
                                Get.find<AppSelectionController>()
                                    .openSystemSettings)),
                        Text('·', style: ts(14, c: T.sub)),
                        _TextLink(label: 'Set up later', onTap: _later),
                      ],
                    )
                  else
                    _TextLink(label: 'Not now', onTap: _busy ? null : _later),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PrivacyLine extends StatelessWidget {
  const _PrivacyLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          Icon(icon, size: 17, color: T.gold),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: ts(14, c: T.text, lh: 20))),
        ]),
      );
}

class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 4),
          child: Text(label, style: ts(14, c: T.sub)),
        ),
      );
}

// ── Apps ─────────────────────────────────────────────────────────────────────
// Real iPhone: Apple's picker in a native sheet (pick → name → star), see AppSelectionController.
// Windows / Android / tests: the old bubble list, so the flow can still be clicked through.
class ObApps extends StatelessWidget {
  const ObApps({super.key});

  @override
  Widget build(BuildContext context) =>
      Get.find<AppSelectionController>().isNative
          ? const _ObAppsNative()
          : const _ObAppsPreview();
}

class _ObAppsNative extends StatefulWidget {
  const _ObAppsNative();

  @override
  State<_ObAppsNative> createState() => _ObAppsNativeState();
}

class _ObAppsNativeState extends State<_ObAppsNative>
    with AppPickerActions<_ObAppsNative> {
  final _ob = Get.find<OnboardingController>();

  @override
  void initState() {
    super.initState();
    // Coming back to this step (or access just granted): show what is saved now.
    fireAndForget(apps.recheck);
  }

  void _later() {
    fireAndForget(apps.markSkipped);
    _ob.next();
  }

  @override
  Widget build(BuildContext context) => Obx(() {
        final summary = apps.summary.value;
        final busy = apps.busy.value;
        final shown = summary != null && summary.isComplete ? summary : null;
        final has = shown != null;
        return StepShell(
          onBack: busy ? null : _ob.back,
          kicker: 'YOUR APPS',
          title: has
              ? 'Nice. Sage will\ncount these.'
              : 'Which apps\npull you in?',
          sub: has
              ? 'Starred ones get Sage’s closest eye. You can change this any time in Settings.'
              : 'Pick the apps that eat your time. Only these count toward your daily limit.',
          bottomInset: 34,
          bottom: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SageButton(
                label:
                    busy ? 'Opening…' : (has ? 'Continue' : 'Choose my apps'),
                disabled: busy,
                onPressed: has
                    ? _ob.next
                    : () =>
                        fireAndForget(() => pickApps(AppSetupMode.onboarding)),
              ),
              _TextLink(
                label: has ? 'Change apps' : 'I’ll do it later',
                onTap: busy
                    ? null
                    : (has
                        ? () => fireAndForget(
                            () => pickApps(AppSetupMode.onboarding))
                        : _later),
              ),
            ],
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(26, 22, 26, 0),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: shown != null
                    ? _PickedCard(key: const ValueKey('picked'), summary: shown)
                    : const Column(
                        key: ValueKey('intro'),
                        children: [
                          AppsIntroArt(),
                          SizedBox(height: 8),
                          AppSetupSteps()
                        ],
                      ),
              ),
            ),
            if (issue != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: AppSetupNotice(
                  outcome: issue!,
                  busy: busy,
                  onAllow: () =>
                      fireAndForget(() => allowAccess(AppSetupMode.onboarding)),
                  onRetry: () =>
                      fireAndForget(() => pickApps(AppSetupMode.onboarding)),
                ),
              ),
            const SizedBox(height: 40),
          ],
        );
      });
}

class _PickedCard extends StatelessWidget {
  const _PickedCard({super.key, required this.summary});
  final AppSelectionSummary summary;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              TinyLeaf(size: 18, color: T.good),
              const SizedBox(width: 10),
              Expanded(
                child:
                    Text(summary.countText, style: ts(15, w: FontWeight.w800)),
              ),
              if (summary.items.any((i) => i.starred))
                Text('${summary.items.where((i) => i.starred).length}/3 ★',
                    style: ts(13, w: FontWeight.w700, c: T.gold)),
            ]),
            const SizedBox(height: 14),
            PickedAppsView(summary: summary),
          ],
        ),
      );
}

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

/// Off iPhone (Windows, Android, tests): a simple list so the flow can be clicked through.
class _ObAppsPreview extends StatefulWidget {
  const _ObAppsPreview();

  @override
  State<_ObAppsPreview> createState() => _ObAppsPreviewState();
}

class _ObAppsPreviewState extends State<_ObAppsPreview> {
  final _user = Get.find<UserController>();
  final _ob = Get.find<OnboardingController>();
  late final List<String> _picked = List.of(_user.profile.value.struggleApps);

  void _toggle(String a) =>
      setState(() => _picked.contains(a) ? _picked.remove(a) : _picked.add(a));

  @override
  Widget build(BuildContext context) => StepShell(
        onBack: _ob.back,
        kicker: 'YOUR APPS',
        title: 'Which apps pull you in?',
        sub: 'Preview list. On iPhone you pick them in Apple’s list instead.',
        scroll: false,
        bottomInset: 40,
        bottom: SageButton(
          label: _picked.isNotEmpty
              ? 'That’s me (${_picked.length})'
              : 'Skip for now',
          onPressed: () {
            _user.up((p) => p.copyWith(
                struggleApps: List.of(_picked),
                appLabels: List.of(_picked),
                workApps: const <String>[]));
            _ob.next();
          },
        ),
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 110),
              child: _Bubbles(selected: _picked, onToggle: _toggle),
            ),
          ),
        ],
      );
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

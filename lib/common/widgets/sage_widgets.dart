import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sage/utils/constants/sage_constants.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';
import 'package:sage/common/widgets/sage_painters.dart';

/// Text style helper. [lh] is the line height in px (like React Native lineHeight).
TextStyle ts(
  double size, {
  FontWeight w = FontWeight.w400,
  Color? c,
  double? lh,
  double ls = 0,
  FontStyle? st,
  List<Shadow>? sh,
  TextDecoration deco = TextDecoration.none,
  Color? decoColor,
}) =>
    TextStyle(
      fontSize: size,
      fontWeight: w,
      color: c ?? T.text,
      height: lh != null ? lh / size : 1.2,
      letterSpacing: ls,
      fontStyle: st,
      shadows: sh,
      decoration: deco,
      decorationColor: decoColor,
    );

// ── Button ───────────────────────────────────────────────────────────────────
class SageButton extends StatefulWidget {
  const SageButton(
      {super.key,
      required this.label,
      required this.onPressed,
      this.disabled = false,
      this.subtle = false,
      this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool disabled, subtle, danger;

  @override
  State<SageButton> createState() => _SageButtonState();
}

class _SageButtonState extends State<SageButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final bg =
        widget.subtle ? Colors.transparent : (widget.danger ? T.bad : T.gold);
    return IgnorePointer(
      ignoring: widget.disabled,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onPressed,
        child: Opacity(
          opacity: widget.disabled ? 0.35 : (_down ? 0.88 : 1),
          child: Transform.scale(
            scale: _down ? 0.98 : 1,
            child: Container(
              height: 56,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(28),
                border: widget.subtle
                    ? Border.all(color: T.line, width: 1.5)
                    : null,
              ),
              child: Text(widget.label,
                  style: ts(16,
                      w: FontWeight.w800,
                      c: widget.subtle ? T.text : kInk,
                      ls: 0.4)),
            ),
          ),
        ),
      ),
    );
  }
}

class SageCard extends StatelessWidget {
  const SageCard({super.key, required this.child, this.margin});
  final Widget child;
  final EdgeInsets? margin;

  @override
  Widget build(BuildContext context) => Container(
        margin: margin,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: T.line),
        ),
        child: child,
      );
}

// ── Animations ───────────────────────────────────────────────────────────────
/// Screen entrance: fade 460ms + rise 14px + scale .985 -> 1 (520ms, easeOutCubic).
class FadeIn extends StatefulWidget {
  const FadeIn({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  State<FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<FadeIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 520));
  late final Animation<double> _o = CurvedAnimation(
      parent: _c, curve: const Interval(0, 460 / 520, curve: Curves.easeInOut));
  late final Animation<double> _e =
      CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);

  @override
  void initState() {
    super.initState();
    if (widget.delay == Duration.zero) {
      _c.forward();
    } else {
      Future.delayed(widget.delay, () {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _o,
        child: AnimatedBuilder(
          animation: _e,
          child: widget.child,
          builder: (_, child) => Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..translate(0.0, 14 * (1 - _e.value))
              ..scale(0.985 + 0.015 * _e.value),
            child: child,
          ),
        ),
      );
}

/// Gentle looping scale pulse.
class Pulse extends StatefulWidget {
  const Pulse(
      {super.key, required this.child, this.amount = 0.06, this.speed = 1100});
  final Widget child;
  final double amount;
  final int speed;

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: Duration(milliseconds: widget.speed))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(
        scale: Tween<double>(begin: 1, end: 1 + widget.amount)
            .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
        child: widget.child,
      );
}

// ── Inputs ───────────────────────────────────────────────────────────────────
class SageTextField extends StatelessWidget {
  const SageTextField({
    super.key,
    required this.controller,
    required this.hint,
    this.obscure = false,
    this.keyboardType,
    this.capitalization = TextCapitalization.sentences,
    this.textInputAction,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String hint;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: T.line),
    );
    return TextField(
      controller: controller,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: !obscure,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      keyboardAppearance: T.dark ? Brightness.dark : Brightness.light,
      style: ts(16),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: ts(16, c: T.sub),
        filled: true,
        fillColor: T.card,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: border,
        enabledBorder: border,
        focusedBorder: border,
      ),
    );
  }
}

/// Large centered underlined input used by "name" and "name your puck".
class UnderlineInput extends StatelessWidget {
  const UnderlineInput({
    super.key,
    required this.controller,
    required this.hint,
    required this.fontSize,
    required this.lineWidth,
    this.autofocus = true,
    this.onSubmitted,
  });
  final TextEditingController controller;
  final String hint;
  final double fontSize, lineWidth;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: MediaQuery.sizeOf(context).width - 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: TextField(
                controller: controller,
                autofocus: autofocus,
                textAlign: TextAlign.center,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.done,
                onSubmitted: onSubmitted,
                keyboardAppearance: T.dark ? Brightness.dark : Brightness.light,
                style: ts(fontSize, w: FontWeight.w700),
                decoration: InputDecoration.collapsed(
                    hintText: hint,
                    hintStyle: ts(fontSize, w: FontWeight.w700, c: T.sub)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
              height: 2,
              width: lineWidth,
              decoration: BoxDecoration(
                  color: T.gold, borderRadius: BorderRadius.circular(2))),
        ],
      );
}

// ── Wheel picker ─────────────────────────────────────────────────────────────
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({super.parent});
  static const double extent = 76;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) =>
      _SnapPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
      ScrollMetrics position, double velocity) {
    final tol = toleranceFor(position);
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final projected = position.pixels + velocity * 0.2;
    final snapped = (projected / extent).round() * extent;
    final target = math
        .max(position.minScrollExtent,
            math.min(position.maxScrollExtent, snapped))
        .toDouble();
    if ((target - position.pixels).abs() < tol.distance) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity,
        tolerance: tol);
  }
}

/// Horizontal snapping number wheel (76px items, gold highlight in the center).
class Wheel extends StatefulWidget {
  const Wheel(
      {super.key,
      required this.items,
      required this.value,
      required this.onChanged,
      this.fmt});
  final List<int> items;
  final int value;
  final ValueChanged<int> onChanged;
  final String Function(int)? fmt;

  @override
  State<Wheel> createState() => _WheelState();
}

class _WheelState extends State<Wheel> {
  static const double _iw = 76;
  late final ScrollController _ctl = ScrollController(
      initialScrollOffset:
          math.max(0, widget.items.indexOf(widget.value)) * _iw);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  bool _onEnd(ScrollEndNotification n) {
    final i = math.max(
        0, math.min(widget.items.length - 1, (n.metrics.pixels / _iw).round()));
    final v = widget.items[i];
    if (v != widget.value) {
      widget.onChanged(v);
      hap(Haptic.select);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) {
          final pad = (box.maxWidth - _iw) / 2;
          return SizedBox(
            height: 128,
            child: Stack(
              children: [
                Positioned(
                  left: pad,
                  top: 16,
                  width: _iw,
                  height: 96,
                  child: IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        color: T.gold.withAlpha(0x1F),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                            color: T.gold.withAlpha(0x66), width: 1.5),
                      ),
                    ),
                  ),
                ),
                NotificationListener<ScrollEndNotification>(
                  onNotification: _onEnd,
                  child: ListView.builder(
                    controller: _ctl,
                    scrollDirection: Axis.horizontal,
                    physics:
                        const _SnapPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsets.symmetric(horizontal: pad),
                    itemExtent: _iw,
                    itemCount: widget.items.length,
                    itemBuilder: (_, i) {
                      final n = widget.items[i];
                      final on = n == widget.value;
                      return GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          widget.onChanged(n);
                          _ctl.animateTo(i * _iw,
                              duration: const Duration(milliseconds: 260),
                              curve: Curves.easeOut);
                        },
                        child: Center(
                          child: Text(
                            widget.fmt != null ? widget.fmt!(n) : '$n',
                            style: ts(on ? 36 : 22,
                                w: on ? FontWeight.w700 : FontWeight.w400,
                                c: on ? T.gold : T.sub),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      );
}

// ── Layout shells ────────────────────────────────────────────────────────────
/// Onboarding step layout. [children] are full-bleed (add [kPadH] yourself).
/// [bottom] sits below the content, [bottomInset] above the bottom edge (it rises above the keyboard,
/// never covering a text field). [overlays] are absolute layers.
class StepShell extends StatelessWidget {
  const StepShell({
    super.key,
    this.onBack,
    this.kicker,
    this.title,
    this.sub,
    this.children = const [],
    this.bottom,
    this.bottomInset = 46,
    this.scroll = true,
    this.overlays = const [],
  });
  final VoidCallback? onBack;
  final String? kicker, title, sub;
  final List<Widget> children;
  final Widget? bottom;
  final double bottomInset;
  final bool scroll;
  final List<Widget> overlays;

  @override
  Widget build(BuildContext context) {
    final header = Padding(
      padding: kPadH,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onBack != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onBack,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('‹  Back', style: ts(15, c: T.sub)),
                ),
              ),
            )
          else
            const SizedBox(height: 24),
          if (kicker != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(kicker!,
                  style: ts(11, w: FontWeight.w700, c: T.gold, ls: 3)),
            ),
          if (title != null)
            Text(title!, style: ts(30, w: FontWeight.w700, lh: 38)),
          if (sub != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(sub!, style: ts(15.5, c: T.sub, lh: 23)),
            ),
        ],
      ),
    );
    final body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [header, ...children]);
    // The bottom button sits BELOW the content (never on top of it). When the keyboard opens, the
    // screen shrinks, the button rides just above the keyboard, and the focused text field is
    // scrolled into the space above the button, so what the user types is always visible.
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final content = scroll
        ? SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.only(top: kTop + 8, bottom: 24),
            child: body,
          )
        : Padding(padding: EdgeInsets.only(top: kTop + 8), child: body);
    return FadeIn(
      child: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                Expanded(child: content),
                if (bottom != null)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        26, 8, 26, keyboardOpen ? 12 : bottomInset),
                    child: bottom!,
                  ),
              ],
            ),
          ),
          ...overlays,
        ],
      ),
    );
  }
}

/// Shared layout for login, signup and forgot password.
class AuthShell extends StatelessWidget {
  const AuthShell({super.key, required this.subtitle, required this.children});
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: T.bg,
        body: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Center(
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 30, vertical: 60),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: Wordmark(size: 44)),
                      const SizedBox(height: 12),
                      Text(subtitle,
                          textAlign: TextAlign.center, style: ts(14, c: T.sub)),
                      const SizedBox(height: 30),
                      ...children,
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Centers its child when there is room and scrolls when there isn't. Prevents "bottom overflowed" on small screens.
class CenteredScroll extends StatelessWidget {
  const CenteredScroll({super.key, required this.child});
  final Widget
      child; // usually a Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: start)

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

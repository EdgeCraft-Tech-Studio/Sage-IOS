import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:sage/common/widgets/sage_widgets.dart';
import 'package:sage/data/mock/mock_data.dart';
import 'package:sage/utils/constants/sage_theme.dart';
import 'package:sage/utils/helpers/helpers.dart';

/// Press feedback (opacity / scale) around any tappable widget.
class Tap extends StatefulWidget {
  const Tap(
      {super.key,
      required this.child,
      this.onTap,
      this.pressedOpacity = 0.9,
      this.pressedScale = 1.0});
  final Widget child;
  final VoidCallback? onTap;
  final double pressedOpacity, pressedScale;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: Opacity(
        opacity: _down ? widget.pressedOpacity : 1,
        child: Transform.scale(
            scale: _down ? widget.pressedScale : 1, child: widget.child),
      ),
    );
  }
}

/// Card with optional tap, custom padding and colors.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.color,
    this.borderColor,
    this.radius = 22,
  });
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final Color? color, borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? T.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? T.line),
      ),
      child: child,
    );
    return onTap == null ? box : Tap(onTap: onTap, child: box);
  }
}

class SageToggle extends StatelessWidget {
  const SageToggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Tap(
        onTap: () => onChanged(!value),
        child: Container(
          width: 48,
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            color: value ? T.gold : T.bg2,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: value ? T.gold : T.line),
          ),
          child: Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: value ? const Color(0xFF1E201B) : T.sub),
          ),
        ),
      );
}

/// Premium modal pop: backdrop fades, card springs up. Place inside Positioned.fill.
class Pop extends StatefulWidget {
  const Pop(
      {super.key,
      required this.onClose,
      required this.child,
      this.from = 0.86});
  final VoidCallback onClose;
  final Widget child;
  final double from;

  @override
  State<Pop> createState() => _PopState();
}

class _PopState extends State<Pop> with TickerProviderStateMixin {
  late final AnimationController _o = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 240))
    ..forward();
  late final AnimationController _s =
      AnimationController.unbounded(vsync: this);

  @override
  void initState() {
    super.initState();
    _s.animateWith(SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 170, damping: 16),
        0,
        1,
        0));
  }

  @override
  void dispose() {
    _o.dispose();
    _s.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: CurvedAnimation(parent: _o, curve: Curves.easeOutCubic),
        child: Container(
          color: const Color.fromRGBO(0, 0, 0, 0.72),
          padding: EdgeInsets.fromLTRB(
              26, 0, 26, MediaQuery.viewInsetsOf(context).bottom),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                  child: GestureDetector(
                      behavior: HitTestBehavior.opaque, onTap: widget.onClose)),
              AnimatedBuilder(
                animation: _s,
                builder: (_, child) => Transform.translate(
                  offset: Offset(0, 18 * (1 - _s.value)),
                  child: Transform.scale(
                      scale: widget.from + (1 - widget.from) * _s.value,
                      child: child),
                ),
                child: widget.child,
              ),
            ],
          ),
        ),
      );
}

class AppIcon extends StatelessWidget {
  const AppIcon({super.key, required this.name, this.size = 46});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            color: kBrand[name] ?? T.gold,
            borderRadius: BorderRadius.circular(size * 0.28)),
        child: Text(name[0],
            style: ts(size * 0.44,
                w: FontWeight.w800,
                c: name == 'Snapchat'
                    ? const Color(0xFF1E201B)
                    : Colors.white)),
      );
}

class TinyLeaf extends StatelessWidget {
  const TinyLeaf({super.key, this.size = 20, this.color});
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size(size, size * 1.08),
      painter: _TinyLeafPainter(color ?? T.good, T.bg));
}

class _TinyLeafPainter extends CustomPainter {
  _TinyLeafPainter(this.color, this.vein);
  final Color color, vein;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 108);
    canvas.drawPath(
      Path()
        ..moveTo(50, 6)
        ..cubicTo(20, 30, 18, 70, 50, 100)
        ..cubicTo(82, 70, 80, 30, 50, 6)
        ..close(),
      Paint()..color = color,
    );
    canvas.drawLine(
      const Offset(50, 16),
      const Offset(50, 90),
      Paint()
        ..color = vein.withAlpha(77)
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TinyLeafPainter old) =>
      old.color != color || old.vein != vein;
}

/// Leaves drifting down the screen. Place inside Positioned.fill.
class FloatingLeaves extends StatefulWidget {
  const FloatingLeaves({super.key, this.count = 5});
  final int count;

  @override
  State<FloatingLeaves> createState() => _FloatingLeavesState();
}

class _LeafSpec {
  _LeafSpec(math.Random r)
      : xf = r.nextDouble(),
        dur = 9000 + r.nextDouble() * 7000,
        size = 12 + r.nextDouble() * 12,
        delay = r.nextDouble() * 5000;
  final double xf, dur, size, delay;
}

class _FloatingLeavesState extends State<FloatingLeaves>
    with TickerProviderStateMixin {
  final _rnd = math.Random();
  late final List<_LeafSpec> _leaves =
      List.generate(widget.count, (_) => _LeafSpec(_rnd));
  late final List<AnimationController> _ctls = [
    for (final l in _leaves)
      AnimationController(
          vsync: this, duration: Duration(milliseconds: l.dur.round())),
  ];

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < _ctls.length; i++) {
      Future<void>.delayed(Duration(milliseconds: _leaves[i].delay.round()),
          () {
        if (mounted) _ctls[i].repeat();
      });
    }
  }

  @override
  void dispose() {
    for (final c in _ctls) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: LayoutBuilder(
          builder: (_, box) => SizedBox(
            width: box.maxWidth,
            height: box.maxHeight,
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (var i = 0; i < _leaves.length; i++)
                  AnimatedBuilder(
                    animation: _ctls[i],
                    builder: (_, __) {
                      final t = _ctls[i].value;
                      final x = _leaves[i].xf * box.maxWidth;
                      final tx = t < 0.5
                          ? x + 22 * (t / 0.5)
                          : x + 22 - 44 * ((t - 0.5) / 0.5);
                      final ty = -24 + (box.maxHeight + 24) * t;
                      final op = t < 0.12
                          ? 0.5 * (t / 0.12)
                          : t < 0.88
                              ? 0.5
                              : 0.5 * ((1 - t) / 0.12);
                      return Transform.translate(
                        offset: Offset(tx, ty),
                        child: Opacity(
                          opacity: op.clamp(0.0, 1.0).toDouble(),
                          child: Transform.rotate(
                              angle: t * 220 * math.pi / 180,
                              child: TinyLeaf(size: _leaves[i].size)),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      );
}

/// Shown in free mode where a paid feature would be. Purchases happen on the website.
class LockCard extends StatelessWidget {
  const LockCard(
      {super.key,
      required this.title,
      required this.line,
      this.cta = 'Unlock SAGE',
      this.compact = false});
  final String title, line, cta;
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: EdgeInsets.all(compact ? 18 : 22),
        decoration: BoxDecoration(
          color: T.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: T.gold.withAlpha(0x55)),
        ),
        child: Column(
          children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  shape: BoxShape.circle, color: T.gold.withAlpha(0x1F)),
              child: const Text('🔒',
                  style:
                      TextStyle(fontSize: 22, decoration: TextDecoration.none)),
            ),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center, style: ts(17, w: FontWeight.w800)),
            const SizedBox(height: 7),
            Text(line,
                textAlign: TextAlign.center, style: ts(13.5, c: T.sub, lh: 20)),
            const SizedBox(height: 16),
            Tap(
              onTap: openSageSite,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 13),
                decoration: BoxDecoration(
                    color: T.gold, borderRadius: BorderRadius.circular(24)),
                child: Text('$cta  ›',
                    style: ts(14.5, w: FontWeight.w800, c: kInk)),
              ),
            ),
            const SizedBox(height: 10),
            Text(
                'Puck \$79 · 1 month free, then \$149/yr. Cancel anytime · sageband.co',
                textAlign: TextAlign.center,
                style: ts(10.5, c: T.sub, lh: 15)),
          ],
        ),
      );
}

/// Reveals text word by word with a soft fade (flows like a chat assistant).
class Typewriter extends StatefulWidget {
  const Typewriter(
      {super.key, required this.text, required this.style, this.speed = 42});
  final String text;
  final TextStyle style;
  final int speed;

  @override
  State<Typewriter> createState() => _TypewriterState();
}

class _TypewriterState extends State<Typewriter>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this);

  void _go() {
    final total = widget.text.split(' ').length * widget.speed + 200;
    _c.duration = Duration(milliseconds: total);
    _c.forward(from: 0);
  }

  @override
  void initState() {
    super.initState();
    _go();
  }

  @override
  void didUpdateWidget(covariant Typewriter old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _go();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.text.split(' ');
    final base = widget.style.color ?? T.text;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, __) {
        final ms = _c.value * _c.duration!.inMilliseconds;
        return Text.rich(
          TextSpan(
            style: widget.style,
            children: [
              for (var i = 0; i < words.length; i++)
                TextSpan(
                  text: (i > 0 ? ' ' : '') + words[i],
                  style: TextStyle(
                      color: base.withAlpha((255 *
                              ((ms - i * widget.speed) / 200).clamp(0.0, 1.0))
                          .round())),
                ),
            ],
          ),
        );
      },
    );
  }
}

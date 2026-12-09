import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:sage/utils/constants/sage_theme.dart';

/// The signature "S" (SVG viewBox "20 10 76 82").
class SageMark extends StatelessWidget {
  const SageMark({super.key, this.size = 40, this.color, this.stroke = 7});
  final double size;
  final Color? color;
  final double stroke;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(size, size * 1.08),
        painter: _SageMarkPainter(color ?? T.gold, stroke),
      );
}

class _SageMarkPainter extends CustomPainter {
  _SageMarkPainter(this.color, this.stroke);
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 76, size.height / 82);
    canvas.translate(-20, -10);
    final path = Path()
      ..moveTo(67, 29)
      ..relativeQuadraticBezierTo(-25, -9, -25, 10)
      ..relativeQuadraticBezierTo(0, 15, 16.5, 15)
      ..relativeQuadraticBezierTo(16.5, 0, 16.5, 15)
      ..relativeQuadraticBezierTo(0, 19, -27, 8.5);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = color
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SageMarkPainter old) =>
      old.color != color || old.stroke != stroke;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 46, this.color, this.mark});
  final double size;
  final Color? color;
  final Color? mark;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SageMark(size: size, color: mark ?? T.gold, stroke: 7),
          Transform.translate(
            offset: Offset(-size * 0.1, 0),
            child: Text(
              'age',
              style: TextStyle(
                fontSize: size * 0.72,
                fontWeight: FontWeight.w700,
                color: color ?? T.text,
                letterSpacing: 0.5,
                height: 1.2,
                decoration: TextDecoration.none,
              ),
            ),
          ),
        ],
      );
}

/// The leaf character with a face (viewBox 100 x 110).
class FaceLeaf extends StatelessWidget {
  const FaceLeaf({super.key, this.size = 82});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size * 1.1), painter: _FaceLeafPainter());
}

class _FaceLeafPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 110);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(50, 54), width: 92, height: 100),
      Paint()..color = T.gold.withAlpha(41),
    );
    final leaf = Path()
      ..moveTo(50, 6)
      ..cubicTo(20, 30, 18, 72, 50, 102)
      ..cubicTo(82, 72, 80, 30, 50, 6)
      ..close();
    canvas.drawPath(leaf, Paint()..color = T.good);
    canvas.drawPath(
        leaf,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = T.gold);
    const eye = Color(0xFF12211A);
    canvas.drawCircle(const Offset(41, 52), 4.5, Paint()..color = eye);
    canvas.drawCircle(const Offset(59, 52), 4.5, Paint()..color = eye);
    canvas.drawPath(
      Path()
        ..moveTo(41, 66)
        ..quadraticBezierTo(50, 73, 59, 66),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = eye,
    );
    final cheek = Paint()..color = T.bad.withAlpha(128);
    canvas.drawCircle(const Offset(34, 61), 3.4, cheek);
    canvas.drawCircle(const Offset(66, 61), 3.4, cheek);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => true;
}

/// Circular progress ring (starts at 12 o'clock, round caps).
class Ring extends StatelessWidget {
  const Ring(
      {super.key,
      required this.pct,
      this.size = 224,
      this.stroke = 14,
      this.color,
      this.track,
      this.child});
  final double pct, size, stroke;
  final Color? color, track;
  final Widget? child;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size(size, size),
              painter: _RingPainter(pct.clamp(0.0, 1.0).toDouble(), stroke,
                  color ?? T.gold, track ?? T.line),
            ),
            if (child != null) child!,
          ],
        ),
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.p, this.stroke, this.color, this.track);
  final double p, stroke;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.width - stroke) / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = track);
    if (p > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        2 * math.pi * p,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.p != p ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}

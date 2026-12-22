import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A non-interactive greeting. Only its dismiss button captures pointer input.
class WelcomeCloud extends StatelessWidget {
  const WelcomeCloud({super.key, required this.name, required this.onDismiss});

  final String? name;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final greeting = name == null ? 'Hi there!' : 'Hi $name!';
    return SizedBox(
      width: compact ? 136 : 166,
      child: Stack(children: [
        IgnorePointer(
          child: Semantics(
            label: '$greeting Welcome back!',
            excludeSemantics: true,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8, right: 6),
              padding: EdgeInsets.fromLTRB(10, 6, 10, compact ? 10 : 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: dark
                        ? const [Color(0xf51c464e), Color(0xf509292f)]
                        : const [Color(0xf5ffffff), Color(0xf5cff9f2)]),
                border: Border.all(
                    color: Colors.white.withValues(alpha: dark ? .28 : .9)),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0x30005e65),
                      blurRadius: 20,
                      offset: Offset(0, 6))
                ],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                RepaintBoundary(
                    child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: reduced
                      ? Duration.zero
                      : const Duration(milliseconds: 4800),
                  builder: (_, t, __) => CustomPaint(
                    size: compact ? const Size(80, 58) : const Size(104, 76),
                    painter: _CloudPainter(reduced ? 1 : t),
                  ),
                )),
                Text(greeting,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: compact ? 13 : 15,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface)),
                const SizedBox(height: 2),
                Text('Welcome back!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: compact ? 11 : 13,
                        color: scheme.primary,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
        Positioned(
            top: 0,
            right: 0,
            child: IconButton(
              tooltip: 'Dismiss welcome',
              onPressed: onDismiss,
              style: IconButton.styleFrom(
                  minimumSize: const Size.square(44), padding: EdgeInsets.zero),
              icon: DecoratedBox(
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.surface,
                      border: Border.all(color: scheme.outlineVariant)),
                  child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(Icons.close_rounded,
                          size: 15, color: scheme.onSurface))),
            )),
      ]),
    );
  }
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120, size.height / 88);
    final phase = t * math.pi * 4;
    final lift = math.sin(phase);
    final paint = Paint();
    const ink = Color(0xff124754);
    void oval(double x, double y, double w, double h, Color color) {
      canvas.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          paint..color = color);
    }

    void sparkle(double x, double y, double r, Color color) {
      final star = Path()
        ..moveTo(x, y - r)
        ..quadraticBezierTo(x, y, x + r, y)
        ..quadraticBezierTo(x, y, x, y + r)
        ..quadraticBezierTo(x, y, x - r, y)
        ..quadraticBezierTo(x, y, x, y - r);
      canvas.drawPath(star, paint..color = color);
    }

    oval(58, 80, 58 + lift * 5, 6, const Color(0x2500777e));
    sparkle(12, 24, 7 + lift, const Color(0xff10b6b4));
    sparkle(87, 12, 6 - lift, const Color(0xffffba54));
    canvas.translate(0, 3 * lift);
    final cloud = Path()
      ..moveTo(34, 71)
      ..cubicTo(8, 71, 6, 35, 31, 33)
      ..cubicTo(33, 5, 72, 2, 79, 28)
      ..cubicTo(104, 22, 119, 67, 86, 71)
      ..quadraticBezierTo(60, 76, 34, 71)
      ..close();
    canvas.drawPath(
        cloud,
        Paint()
          ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0xfff4ffff), Color(0xff92ede3)],
              stops: [0, .62, 1]).createShader(cloud.getBounds()));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.4
      ..color = const Color(0xff39bcb7);
    canvas.drawPath(cloud, line);
    canvas.drawPath(
        Path()
          ..moveTo(38, 29)
          ..quadraticBezierTo(42, 18, 54, 18),
        line
          ..color = Colors.white
          ..strokeWidth = 4);
    for (final x in [42.0, 73.0]) {
      oval(x + (x < 50 ? -6 : 6), 55, 13, 7, const Color(0xffffacb4));
      final blink = math.min((t - .28).abs(), (t - .79).abs()) / .026;
      if (blink < 1) {
        canvas.drawPath(
            Path()
              ..moveTo(x - 4, 46)
              ..quadraticBezierTo(x, 49, x + 4, 46),
            line
              ..color = ink
              ..strokeWidth = 2.6);
      } else {
        oval(x, 45, 9, 12, ink);
        oval(x - 1.4, 42.8, 3.5, 3.5, Colors.white);
        oval(x + 1.8, 47.5, 1.7, 1.7, const Color(0xffa7f3e8));
      }
    }
    canvas.drawPath(
        Path()
          ..moveTo(52, 53)
          ..quadraticBezierTo(57.5, 61, 63, 53),
        line
          ..color = ink
          ..strokeWidth = 2.8);
    // Pivot the little mitten at the shoulder.
    canvas.save();
    canvas.translate(94, 62);
    canvas.rotate(.35 + math.sin(phase * 2) * .28);
    final hand = Path()
      ..moveTo(-5, 0)
      ..cubicTo(-14, -11, -8, -15, -5, -12)
      ..cubicTo(-6, -29, 12, -25, 8, -8)
      ..quadraticBezierTo(5, 3, -5, 0);
    canvas.drawPath(hand, paint..color = const Color(0xffefffff));
    canvas.drawPath(
        hand,
        line
          ..color = const Color(0xff39bcb7)
          ..strokeWidth = 2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CloudPainter oldDelegate) => t != oldDelegate.t;
}

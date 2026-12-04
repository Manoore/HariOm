import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A slowly turning golden mandala, drawn with petals and dotted rings.
class Mandala extends StatefulWidget {
  const Mandala({
    super.key,
    this.size = 260,
    this.color = AppColors.gold,
    this.opacity = 0.35,
    this.period = const Duration(seconds: 40),
  });

  final double size;
  final Color color;
  final double opacity;
  final Duration period;

  @override
  State<Mandala> createState() => _MandalaState();
}

class _MandalaState extends State<Mandala> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: widget.period,
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _MandalaPainter(
            turn: _c.value,
            color: widget.color.withValues(alpha: widget.opacity),
          ),
        ),
      ),
    );
  }
}

class _MandalaPainter extends CustomPainter {
  _MandalaPainter({required this.turn, required this.color});
  final double turn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fill = Paint()..color = color;

    canvas.save();
    canvas.translate(c.dx, c.dy);

    // Outer ring of petals, turning one way.
    canvas.save();
    canvas.rotate(turn * 2 * math.pi);
    _petals(canvas, count: 16, inner: r * 0.62, outer: r * 0.98, paint: stroke);
    for (var i = 0; i < 32; i++) {
      final a = i * 2 * math.pi / 32;
      canvas.drawCircle(
        Offset(math.cos(a), math.sin(a)) * (r * 0.58),
        1.8,
        fill,
      );
    }
    canvas.restore();

    // Inner ring turning the other way.
    canvas.save();
    canvas.rotate(-turn * 2 * math.pi * 1.5);
    _petals(canvas, count: 8, inner: r * 0.22, outer: r * 0.52, paint: stroke);
    canvas.drawCircle(Offset.zero, r * 0.2, stroke);
    canvas.drawCircle(Offset.zero, r * 0.56, stroke);
    canvas.restore();

    canvas.drawCircle(Offset.zero, r * 0.99, stroke..strokeWidth = 1);
    canvas.restore();
  }

  void _petals(
    Canvas canvas, {
    required int count,
    required double inner,
    required double outer,
    required Paint paint,
  }) {
    for (var i = 0; i < count; i++) {
      final a = i * 2 * math.pi / count;
      final w = math.pi / count * 0.9;
      final p = Path()
        ..moveTo(math.cos(a - w) * inner, math.sin(a - w) * inner)
        ..quadraticBezierTo(
          math.cos(a - w * 0.6) * outer * 0.92,
          math.sin(a - w * 0.6) * outer * 0.92,
          math.cos(a) * outer,
          math.sin(a) * outer,
        )
        ..quadraticBezierTo(
          math.cos(a + w * 0.6) * outer * 0.92,
          math.sin(a + w * 0.6) * outer * 0.92,
          math.cos(a + w) * inner,
          math.sin(a + w) * inner,
        );
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(_MandalaPainter old) =>
      old.turn != turn || old.color != color;
}

/// A clay diya with a softly flickering flame and a warm glow.
class Diya extends StatefulWidget {
  const Diya({super.key, this.size = 72});
  final double size;

  @override
  State<Diya> createState() => _DiyaState();
}

class _DiyaState extends State<Diya> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          size: Size(widget.size, widget.size * 1.1),
          painter: _DiyaPainter(_c.value),
        ),
      ),
    );
  }
}

class _DiyaPainter extends CustomPainter {
  _DiyaPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final a = t * 2 * math.pi;
    // Layered sines give an organic, non-repeating-looking flicker.
    final flicker = 1 + 0.06 * math.sin(a * 3) + 0.04 * math.sin(a * 7 + 1);
    final sway = 0.05 * math.sin(a * 2) + 0.03 * math.sin(a * 5 + 2);

    final bowlTop = h * 0.62;
    final flameBase = Offset(w / 2, bowlTop - h * 0.02);

    // Glow.
    canvas.drawCircle(
      flameBase.translate(0, -h * 0.18),
      w * 0.48 * flicker,
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                AppColors.gold.withValues(alpha: 0.55),
                AppColors.saffron.withValues(alpha: 0.18),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: flameBase.translate(0, -h * 0.18),
                radius: w * 0.48 * flicker,
              ),
            ),
    );

    // Flame.
    final fh = h * 0.42 * flicker;
    final fw = w * 0.15;
    canvas.save();
    canvas.translate(flameBase.dx, flameBase.dy);
    canvas.transform(Matrix4.skewX(sway).storage);
    final flame = Path()
      ..moveTo(0, 0)
      ..cubicTo(-fw * 1.3, -fh * 0.35, -fw * 0.2, -fh * 0.75, 0, -fh)
      ..cubicTo(fw * 0.2, -fh * 0.75, fw * 1.3, -fh * 0.35, 0, 0)
      ..close();
    canvas.drawPath(
      flame,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Color(0xFFFF5A1F), AppColors.saffron, AppColors.gold],
        ).createShader(Rect.fromLTWH(-fw * 1.3, -fh, fw * 2.6, fh)),
    );
    final core = Path()
      ..moveTo(0, -fh * 0.05)
      ..cubicTo(-fw * 0.55, -fh * 0.25, -fw * 0.1, -fh * 0.5, 0, -fh * 0.6)
      ..cubicTo(fw * 0.1, -fh * 0.5, fw * 0.55, -fh * 0.25, 0, -fh * 0.05)
      ..close();
    canvas.drawPath(core, Paint()..color = const Color(0xFFFFF4C2));
    canvas.restore();

    // Wick.
    canvas.drawLine(
      flameBase,
      flameBase.translate(0, h * 0.04),
      Paint()
        ..color = const Color(0xFF3A2416)
        ..strokeWidth = 2,
    );

    // Clay bowl.
    final bowl = Path()
      ..moveTo(w * 0.06, bowlTop)
      ..quadraticBezierTo(w * 0.5, bowlTop + h * 0.06, w * 0.94, bowlTop)
      ..quadraticBezierTo(w * 0.86, h * 0.95, w * 0.5, h * 0.96)
      ..quadraticBezierTo(w * 0.14, h * 0.95, w * 0.06, bowlTop)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE08A3C), Color(0xFFA34E1C), Color(0xFF6E2E10)],
        ).createShader(Rect.fromLTWH(0, bowlTop, w, h - bowlTop)),
    );
    // Rim highlight and a little decoration.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.06, bowlTop)
        ..quadraticBezierTo(w * 0.5, bowlTop + h * 0.06, w * 0.94, bowlTop),
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    final dot = Paint()..color = AppColors.gold.withValues(alpha: 0.85);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(w * (0.3 + i * 0.1), bowlTop + h * 0.14 + (i.isEven ? 0 : 2)),
        1.6,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_DiyaPainter old) => old.t != t;
}

/// Temple-style loading indicator: a diya over a turning mandala, with an
/// optional caption. Use for full-screen or "working on it" moments where
/// a skeleton doesn't fit.
class TempleLoader extends StatelessWidget {
  const TempleLoader({
    super.key,
    this.message,
    this.size = 120,
    this.onDark = false,
  });

  final String? message;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Mandala(
                  size: size,
                  period: const Duration(seconds: 14),
                  color: onDark ? AppColors.gold : AppColors.saffronDark,
                  opacity: onDark ? 0.45 : 0.3,
                ),
                Diya(size: size * 0.42),
              ],
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 14),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: onDark
                    ? Colors.white.withValues(alpha: 0.8)
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A draped marigold garland (toran) like the ones hung over temple doors.
class Toran extends StatelessWidget {
  const Toran({super.key, this.height = 70, this.swags = 4});
  final double height;
  final int swags;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(double.infinity, height),
      painter: _ToranPainter(swags),
    );
  }
}

class _ToranPainter extends CustomPainter {
  _ToranPainter(this.swags);
  final int swags;

  static const _flowers = [
    Color(0xFFFF9F1C),
    Color(0xFFFFC53D),
    Color(0xFFFF7A1A),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / swags;
    final sag = size.height * 0.45;
    final leaf = Paint()..color = const Color(0xFF2E9E5B);
    for (var s = 0; s < swags; s++) {
      final x0 = s * w;
      // Flowers along a parabola between two hooks.
      const n = 11;
      for (var i = 0; i <= n; i++) {
        final u = i / n;
        final x = x0 + u * w;
        final y = 6 + sag * 4 * u * (1 - u);
        canvas.drawCircle(
          Offset(x, y),
          5.2,
          Paint()..color = _flowers[(i + s) % _flowers.length],
        );
        canvas.drawCircle(
          Offset(x, y),
          2,
          Paint()..color = const Color(0xFFB34700).withValues(alpha: 0.6),
        );
      }
      // Hanging strand with a mango leaf from each hook.
      final hx = x0;
      for (var k = 1; k <= 4; k++) {
        canvas.drawCircle(
          Offset(hx, 6 + k * 9.0),
          4.2,
          Paint()..color = _flowers[k % _flowers.length],
        );
      }
      final tip = Offset(hx, 6 + 5 * 9.0 + 10);
      canvas.drawPath(
        Path()
          ..moveTo(hx, 6 + 4 * 9.0 + 4)
          ..quadraticBezierTo(hx - 7, tip.dy - 6, tip.dx, tip.dy)
          ..quadraticBezierTo(hx + 7, tip.dy - 6, hx, 6 + 4 * 9.0 + 4),
        leaf,
      );
    }
  }

  @override
  bool shouldRepaint(_ToranPainter old) => old.swags != swags;
}

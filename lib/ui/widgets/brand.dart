import 'package:flutter/material.dart';

import '../theme/tokens.dart';

const kAppName = 'ScaleX';

/// The ScaleX "Señal" mark: a two-tone X with a signal dot, on the graphite
/// tile. Same geometry as the launcher icon (assets/icon), drawn as vectors.
class ScaleXMark extends StatelessWidget {
  const ScaleXMark({super.key, this.size = 32, this.tile = true});
  final double size;

  /// Draw the rounded graphite tile behind the glyph.
  final bool tile;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$kAppName logo',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _MarkPainter(tile: tile),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.tile});
  final bool tile;

  static const _bg = Color(0xFF0E1012);
  static const _white = Color(0xFFF3F2EE);
  static const _lime = Color(0xFFC6F34A);

  @override
  void paint(Canvas canvas, Size size) {
    final f = size.width / 100;
    if (tile) {
      canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(23 * f)), Paint()..color = _bg);
    }
    Paint stroke(Color c) => Paint()
      ..color = c
      ..strokeWidth = 9 * f
      ..strokeCap = StrokeCap.round;
    Offset p(double x, double y) => Offset(x * f, y * f);
    canvas
      ..drawLine(p(28, 28), p(42, 42), stroke(_white))
      ..drawLine(p(58, 58), p(72, 72), stroke(_white))
      ..drawLine(p(72, 28), p(58, 42), stroke(_lime))
      ..drawLine(p(42, 58), p(28, 72), stroke(_lime))
      ..drawCircle(p(50, 50), 4.5 * f, Paint()..color = _lime);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.tile != tile;
}

/// Mark + wordmark, e.g. for report headers.
class ScaleXLogo extends StatelessWidget {
  const ScaleXLogo({super.key, this.height = 28, this.color});
  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ScaleXMark(size: height),
        SizedBox(width: height * 0.35),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Scale',
                style: Type.label.copyWith(fontSize: height * 0.68, color: color ?? c.text, letterSpacing: -0.3),
              ),
              TextSpan(
                text: 'X',
                style: Type.label.copyWith(fontSize: height * 0.68, color: c.isLight ? c.signalText : c.signal, letterSpacing: -0.3),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The mark assembling itself: arms slide in from the corners, then the
/// signal dot appears. [t] goes 0 → 1.
class AnimatedScaleXMark extends StatelessWidget {
  const AnimatedScaleXMark({super.key, required this.t, this.size = 120});
  final double t;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _AnimatedMarkPainter(t));
}

class _AnimatedMarkPainter extends CustomPainter {
  _AnimatedMarkPainter(this.t);
  final double t;

  static double _seg(double t, double a, double b) => Curves.easeOutCubic.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final f = size.width / 100;
    final tile = _seg(t, 0.0, 0.35);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(23 * f)), Paint()..color = _MarkPainter._bg.withValues(alpha: tile));
    canvas.drawRRect(
      RRect.fromRectAndRadius((Offset.zero & size).deflate(0.5), Radius.circular(23 * f)),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF2A2E33).withValues(alpha: tile),
    );
    // Each arm travels from 18 units outside its final place along its diagonal.
    void arm(Offset a, Offset b, Offset dir, Color c, double start) {
      final k = _seg(t, start, start + 0.4);
      if (k <= 0) return;
      final shift = dir * (18 * (1 - k));
      canvas.drawLine(
        (a + shift) * f,
        (b + shift) * f,
        Paint()
          ..color = c.withValues(alpha: k)
          ..strokeWidth = 9 * f
          ..strokeCap = StrokeCap.round,
      );
    }

    arm(const Offset(28, 28), const Offset(42, 42), const Offset(-1, -1), _MarkPainter._white, 0.15);
    arm(const Offset(72, 28), const Offset(58, 42), const Offset(1, -1), _MarkPainter._lime, 0.22);
    arm(const Offset(58, 58), const Offset(72, 72), const Offset(1, 1), _MarkPainter._white, 0.29);
    arm(const Offset(42, 58), const Offset(28, 72), const Offset(-1, 1), _MarkPainter._lime, 0.36);
    final dot = Curves.elasticOut.transform(((t - 0.62) / 0.38).clamp(0.0, 1.0));
    if (dot > 0) {
      final c = const Offset(50, 50) * f;
      canvas.drawCircle(
        c,
        14 * f * dot,
        Paint()
          ..color = _MarkPainter._lime.withValues(alpha: 0.18 * (1 - ((t - 0.62) / 0.38).clamp(0.0, 1.0)) + 0.04)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * f),
      );
      canvas.drawCircle(c, 4.5 * f * dot, Paint()..color = _MarkPainter._lime);
    }
  }

  @override
  bool shouldRepaint(_AnimatedMarkPainter old) => old.t != t;
}

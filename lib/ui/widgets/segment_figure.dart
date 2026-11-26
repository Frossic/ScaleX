import 'package:flutter/material.dart';

import '../../core/algorithms/wla37.dart';
import '../format.dart';
import '../theme/tokens.dart';
import 'body_shapes.dart';

enum SegmentKind { muscle, fat }

/// Front-view silhouette (subject's right on the viewer's left) with leader
/// lines from each value to its body zone. Drawn on a 358×420 design grid.
class SegmentFigure extends StatelessWidget {
  const SegmentFigure({super.key, required this.segments, required this.kind, required this.sex, this.footnote});
  final Segments segments;
  final Sex sex;
  final SegmentKind kind;
  final String? footnote;

  static const _w = 358.0, _h = 420.0;
  // Leader rows: each value sits on a straight horizontal line to its segment.
  static const _armY = 128.0, _trunkY = 196.0, _legY = 300.0;
  static const _labelEdge = 100.0;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final accent = kind == SegmentKind.muscle ? c.signal : c.fat;
    Color pctColor(double pct) {
      if (kind == SegmentKind.muscle) return pct < 90 ? c.low : c.signalText;
      if (pct > 200) return c.critical;
      if (pct > 160) return c.high;
      return pct < 80 ? c.low : c.signalText;
    }

    Widget label(String name, SegmentValues v, {required bool right}) => Column(
      crossAxisAlignment: right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(name, style: Type.caption.copyWith(color: c.textSecondary)),
        const SizedBox(height: 2),
        Text('${fmt(v.kg)} kg', style: Type.num(17)),
        const SizedBox(height: 2),
        Text('${fmt(v.percentOfStandard)} %', style: Type.num(13, strong: false).copyWith(color: pctColor(v.percentOfStandard))),
      ],
    );

    final figure = AspectRatio(
      aspectRatio: _w / _h,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = box.maxWidth / _w;
          Positioned at(double x, double y, Widget child, {bool right = false}) =>
              right ? Positioned(right: x * s, top: y * s, child: child) : Positioned(left: x * s, top: y * s, child: child);
          return Semantics(
            label: _semantics(),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _FigurePainter(
                      segments: segments,
                      kind: kind,
                      shapes: BodyShapes.of(sex),
                      accent: accent,
                      neutral: c.lineStrong,
                      hair: c.textTertiary.withValues(alpha: 0.55),
                      gap: c.surface,
                      line: c.textTertiary.withValues(alpha: 0.7),
                      dot: c.isLight && kind == SegmentKind.muscle ? c.signalText : accent,
                    ),
                  ),
                ),
                at(16, 16, Text('DERECHA', style: Type.micro.copyWith(color: c.textTertiary))),
                at(16, 16, Text('IZQUIERDA', style: Type.micro.copyWith(color: c.textTertiary)), right: true),
                at(16, _armY - 30, label('Brazo', segments.rightArm, right: false)),
                at(16, _armY - 30, label('Brazo', segments.leftArm, right: true), right: true),
                at(16, _trunkY - 30, label('Tronco', segments.trunk, right: true), right: true),
                at(16, _legY - 30, label('Pierna', segments.rightLeg, right: false)),
                at(16, _legY - 30, label('Pierna', segments.leftLeg, right: true), right: true),
              ],
            ),
          );
        },
      ),
    );
    if (footnote == null) return figure;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        figure,
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, Space.l),
          child: Text(
            footnote!,
            textAlign: TextAlign.center,
            style: Type.caption.copyWith(color: c.textTertiary),
          ),
        ),
      ],
    );
  }

  String _semantics() {
    String part(String n, SegmentValues v) => '$n ${fmt(v.kg)} kilos, ${fmt(v.percentOfStandard)} por ciento del estándar';
    final what = kind == SegmentKind.muscle ? 'Músculo' : 'Grasa';
    return '$what por segmento. ${part('brazo derecho', segments.rightArm)}; ${part('brazo izquierdo', segments.leftArm)}; '
        '${part('tronco', segments.trunk)}; ${part('pierna derecha', segments.rightLeg)}; ${part('pierna izquierda', segments.leftLeg)}.';
  }
}

class _FigurePainter extends CustomPainter {
  _FigurePainter({
    required this.segments,
    required this.kind,
    required this.shapes,
    required this.accent,
    required this.neutral,
    required this.hair,
    required this.gap,
    required this.line,
    required this.dot,
  });
  final Segments segments;
  final SegmentKind kind;
  final BodyShapes shapes;
  final Color accent, neutral, hair, gap, line, dot;

  double _alpha(SegmentValues v) {
    // Map % of standard to fill intensity so asymmetries and excess are visible.
    final p = v.percentOfStandard;
    final t = kind == SegmentKind.muscle ? ((p - 70) / 60) : ((p - 60) / 200);
    return 0.35 + 0.6 * t.clamp(0.0, 1.0);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / SegmentFigure._w;
    canvas.scale(s);
    final b = shapes;
    final fill = Paint()..isAntiAlias = true;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round
      ..color = gap;

    // Opaque base first so translucent fills don't reveal what's behind (hair).
    void part(Path p, Color c) {
      canvas.drawPath(p, fill..color = gap);
      canvas.drawPath(p, fill..color = c);
      canvas.drawPath(p, outline);
    }

    // Neutral anatomy first, segments on top so seams read as separations.
    if (b.hairBehind) canvas.drawPath(b.hair, fill..color = hair);
    part(b.neck, neutral);
    part(b.hands, neutral);
    part(b.feet, neutral);
    part(b.trunk, accent.withValues(alpha: _alpha(segments.trunk)));
    part(b.rightArm, accent.withValues(alpha: _alpha(segments.rightArm)));
    part(b.leftArm, accent.withValues(alpha: _alpha(segments.leftArm)));
    part(b.rightLeg, accent.withValues(alpha: _alpha(segments.rightLeg)));
    part(b.leftLeg, accent.withValues(alpha: _alpha(segments.leftLeg)));
    part(b.head, neutral);
    if (!b.hairBehind) canvas.drawPath(b.hair, fill..color = hair);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 / s
      ..color = line;
    final dotPaint = Paint()..color = dot;
    final ring = Paint()..color = gap;
    const lx = SegmentFigure._labelEdge, rx = SegmentFigure._w - SegmentFigure._labelEdge;
    void straight(double from, Offset to) {
      canvas.drawLine(Offset(from, to.dy), to, stroke);
      canvas.drawCircle(Offset(from, to.dy), 1.5, Paint()..color = line);
      canvas.drawCircle(to, 4.5, ring);
      canvas.drawCircle(to, 3, dotPaint);
    }

    straight(lx, b.armAnchorRight);
    straight(rx, b.armAnchorLeft);
    straight(rx, b.trunkAnchor);
    straight(lx, b.legAnchorRight);
    straight(rx, b.legAnchorLeft);
  }

  @override
  bool shouldRepaint(_FigurePainter old) => old.segments != segments || old.accent != accent || old.shapes != shapes || old.gap != gap;
}

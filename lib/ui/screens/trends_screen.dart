import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state.dart';
import '../../core/analysis.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'history_screen.dart';
import 'result_screen.dart';

enum TrendMetric { weight, fat, muscle, visceral }

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  TrendMetric _metric = TrendMetric.fat;
  int _days = 90;

  static double? valueOf(TrendMetric m, BodyReport r) => switch (m) {
    TrendMetric.weight => r.weight,
    TrendMetric.fat => r.hasComposition && !r.measurement.reusedImpedance ? r.fatPercent : null,
    TrendMetric.muscle => r.hasComposition && !r.measurement.reusedImpedance ? r.skeletalMuscle : null,
    TrendMetric.visceral => r.hasComposition ? (r.visceralAreaCm2 ?? r.wla.visceralFatLevel) : null,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final reports = ref.watch(reportsProvider(profile.id!)).value ?? const <BodyReport>[];
    final since = DateTime.now().subtract(Duration(days: _days));
    final points = [
      for (final r in reports.reversed)
        if (r.measurement.takenAt.isAfter(since) && valueOf(_metric, r) != null) (r.measurement.takenAt, valueOf(_metric, r)!, r),
    ];
    final series = points.map((p) => (p.$1, p.$2)).toList();
    final unit = switch (_metric) {
      TrendMetric.weight || TrendMetric.muscle => 'kg',
      TrendMetric.fat => '%',
      TrendMetric.visceral => '',
    };
    // Real change between the first and the last measurement shown.
    final change = points.length >= 2 ? roundedDiff(points.last.$2, points.first.$2) : null;
    final weeks = points.length >= 2 ? points.last.$1.difference(points.first.$1).inHours / (24 * 7) : 0.0;
    // With 4+ measurements, the weekly rate is the least-squares slope, which
    // is far less sensitive to one noisy reading than last − first.
    final slope = points.length >= 4 && weeks >= 1 ? _slopePerWeek(series) : null;

    return ListView(
      padding: EdgeInsets.fromLTRB(Space.l, MediaQuery.paddingOf(context).top + Space.xl, Space.l, Space.xxl),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          child: Text('Tendencias', style: Type.headline),
        ),
        const SizedBox(height: Space.l),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (m, label) in const [
                (TrendMetric.weight, 'Peso'),
                (TrendMetric.fat, 'Grasa %'),
                (TrendMetric.muscle, 'Músculo'),
                (TrendMetric.visceral, 'Visceral'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: Space.s),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: _metric == m,
                    showCheckmark: false,
                    labelStyle: Type.body.copyWith(color: _metric == m ? c.signalText : c.textSecondary),
                    side: BorderSide(color: _metric == m ? c.signal : c.lineStrong),
                    selectedColor: c.signal.withValues(alpha: 0.1),
                    backgroundColor: Colors.transparent,
                    shape: const StadiumBorder(),
                    onSelected: (_) {
                      HapticFeedback.selectionClick();
                      setState(() => _metric = m);
                    },
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Space.l),
        OhmCard(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.xl, Space.l, Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.s),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    NumText(points.isEmpty ? '—' : fmt(points.last.$2), unit: unit, size: 40),
                    const Spacer(),
                    if (change != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
                        decoration: BoxDecoration(color: c.low.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                        child: Text('${signed(change)} desde ${dayMonth(points.first.$1)}', style: Type.num(13, strong: false).copyWith(color: c.low)),
                      ),
                  ],
                ),
              ),
              if (slope != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(Space.s, Space.xs, Space.s, 0),
                  child: Text('Ritmo de la tendencia: ${signed(slope, 2)} $unit/sem', style: Type.caption.copyWith(color: c.textSecondary)),
                ),
              const SizedBox(height: Space.l),
              SizedBox(
                height: 200,
                child: points.length < 2
                    ? Center(
                        child: Text('Necesitas al menos 2 mediciones en este período.', style: Type.caption.copyWith(color: c.textSecondary)),
                      )
                    : Semantics(
                        label: 'Gráfico de ${points.length} mediciones. Valor actual ${fmt(points.last.$2)} $unit.',
                        child: CustomPaint(
                          painter: _ChartPainter(points: series, trend: slope == null ? null : _ema(series), c: c),
                        ),
                      ),
              ),
              const SizedBox(height: Space.l),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: c.inset, borderRadius: BorderRadius.circular(14)),
                child: Row(
                  children: [
                    for (final (d, label) in const [(7, '7 D'), (30, '30 D'), (90, '90 D'), (365, '1 A')])
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _days = d),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: _days == d ? c.lineStrong : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                            child: Text(label, style: Type.num(13, strong: false).copyWith(color: _days == d ? c.text : c.textSecondary)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Space.l),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          child: Text(
            'La línea une tus mediciones reales. Con 4 o más aparece una línea punteada con la tendencia suavizada: la bioimpedancia varía ±1 punto de grasa entre mediciones seguidas, así que fíjate en la tendencia de varias semanas. Se excluyen mediciones con impedancia reutilizada.',
            style: Type.caption.copyWith(color: c.textSecondary),
          ),
        ),
        SectionHeader('Mediciones', trailing: reports.isEmpty ? null : '${reports.length} en total'),
        for (final r in reports.take(5))
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s),
            child: OhmCard(
              radius: Radii.tile,
              padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.l),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: r))),
              child: Row(
                children: [
                  Expanded(child: Text('${dayMonth(r.measurement.takenAt)} · ${clock(r.measurement.takenAt)}', style: Type.body)),
                  Text('${fmt(r.weight)} kg', style: Type.num(15, strong: false)),
                  const SizedBox(width: Space.l),
                  SizedBox(
                    width: 60,
                    child: Text(
                      r.hasComposition ? '${fmt(r.fatPercent)} %' : '—',
                      textAlign: TextAlign.right,
                      style: Type.num(15, strong: false).copyWith(color: c.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (reports.isNotEmpty)
          OhmCard(
            radius: Radii.tile,
            padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.l),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const HistoryScreen())),
            child: Row(
              children: [
                Icon(Icons.history_rounded, color: c.signalText),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(
                    'Ver historial completo y comparar',
                    style: Type.body.copyWith(color: c.signalText, fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.signalText),
              ],
            ),
          ),
      ],
    );
  }

  static double _slopePerWeek(List<(DateTime, double)> pts) {
    final t0 = pts.first.$1;
    final xs = [for (final p in pts) p.$1.difference(t0).inMinutes / (1440 * 7)];
    final mx = xs.reduce((a, b) => a + b) / xs.length;
    final my = pts.map((p) => p.$2).reduce((a, b) => a + b) / pts.length;
    var num = 0.0, den = 0.0;
    for (var i = 0; i < pts.length; i++) {
      num += (xs[i] - mx) * (pts[i].$2 - my);
      den += (xs[i] - mx) * (xs[i] - mx);
    }
    return den == 0 ? 0 : num / den;
  }

  /// Time-aware exponential smoothing (half-life ≈ 7 days).
  static List<(DateTime, double)> _ema(List<(DateTime, double)> pts) {
    if (pts.isEmpty) return const [];
    final out = <(DateTime, double)>[pts.first];
    for (var i = 1; i < pts.length; i++) {
      final dtDays = pts[i].$1.difference(pts[i - 1].$1).inMinutes / 1440;
      final a = 1 - math.pow(0.5, dtDays / 7).toDouble();
      out.add((pts[i].$1, out.last.$2 + a.clamp(0.15, 1.0) * (pts[i].$2 - out.last.$2)));
    }
    return out;
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({required this.points, required this.trend, required this.c});
  final List<(DateTime, double)> points;
  final List<(DateTime, double)>? trend;
  final OhmColors c;

  /// Round axis step (1, 2, 5 × 10ⁿ) giving about [target] intervals.
  static double _niceStep(double span, int target) {
    final raw = span / target;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in const [1.0, 2.0, 5.0, 10.0]) {
      if (raw <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t0 = points.first.$1.millisecondsSinceEpoch.toDouble();
    final t1 = math.max(points.last.$1.millisecondsSinceEpoch.toDouble(), t0 + 1);
    final vMin = points.map((p) => p.$2).reduce(math.min), vMax = points.map((p) => p.$2).reduce(math.max);
    final step = _niceStep(math.max(vMax - vMin, 0.5), 3);
    // Gridlines sit on round values, so each label is exactly where it says.
    var lo = (vMin / step).floor() * step, hi = (vMax / step).ceil() * step;
    if (hi - vMax < step * 0.15) hi += step;
    if (vMin - lo < step * 0.15) lo -= step;
    final decimals = step >= 1 ? 0 : (step * 10 == (step * 10).roundToDouble() ? 1 : 2);
    const right = 40.0, bottom = 22.0, side = 6.0;
    final w = size.width - right - side * 2, h = size.height - bottom;
    Offset at(DateTime t, double v) => Offset(side + (t.millisecondsSinceEpoch - t0) / (t1 - t0) * w, h - (v - lo) / (hi - lo) * h);

    final grid = Paint()..color = c.line;
    for (var v = lo; v <= hi + step / 2; v += step) {
      final y = h - (v - lo) / (hi - lo) * h;
      canvas.drawLine(Offset(0, y), Offset(w + side * 2, y), grid);
      final tp = TextPainter(
        text: TextSpan(
          text: fmt(v, decimals),
          style: Type.num(11, strong: false).copyWith(color: c.textTertiary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(size.width - tp.width, y - tp.height / 2));
    }

    // Smoothed trend (dashed), only when there are enough points for it to mean something.
    final tr = trend;
    if (tr != null && tr.length >= 2) {
      final dash = Paint()
        ..color = c.textTertiary
        ..strokeWidth = 1.5
        ..style = PaintingStyle.stroke;
      for (var i = 1; i < tr.length; i++) {
        final a = at(tr[i - 1].$1, tr[i - 1].$2), b = at(tr[i].$1, tr[i].$2);
        final len = (b - a).distance;
        for (var d = 0.0; d < len; d += 8) {
          canvas.drawLine(Offset.lerp(a, b, d / len)!, Offset.lerp(a, b, math.min(d + 4, len) / len)!, dash);
        }
      }
    }

    // The measurements themselves, joined by straight segments.
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final o = at(points[i].$1, points[i].$2);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = c.signal
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    for (final p in points) {
      final o = at(p.$1, p.$2);
      canvas.drawCircle(o, 4, Paint()..color = c.surface);
      canvas.drawCircle(o, 2.8, Paint()..color = c.signal);
    }
    final last = at(points.last.$1, points.last.$2);
    canvas.drawCircle(last, 6.5, Paint()..color = c.surface);
    canvas.drawCircle(last, 5, Paint()..color = c.signal);

    for (final (t, align) in [(points.first.$1, 0.0), (points.last.$1, 1.0)]) {
      final tp = TextPainter(
        text: TextSpan(
          text: dayMonth(t),
          style: Type.num(11, strong: false).copyWith(color: c.textTertiary),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset((w + side * 2 - tp.width) * align, size.height - tp.height));
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.points != points || old.trend != trend || old.c != c;
}

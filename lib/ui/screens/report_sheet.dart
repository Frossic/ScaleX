import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/algorithms/evidence.dart';
import '../../core/algorithms/wla37.dart';
import '../../core/analysis.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/brand.dart';
import '../widgets/common.dart';
import '../widgets/segment_figure.dart';
import 'result_screen.dart';

/// Printable result sheet in the layout of a professional segmental BIA
/// result sheet (8 electrodes, 20/100 kHz): body composition, muscle-fat and
/// obesity bars, segmental lean, history on the left; score, weight control,
/// segmental fat, research parameters and raw impedance on the right.
/// One A4 page on a 1000×1414 grid, monochrome so it also prints well.
class ReportSheet extends StatelessWidget {
  const ReportSheet({super.key, required this.report, this.history = const []});
  final BodyReport report;

  /// Up to 8 measurements with composition, oldest first, ending with [report].
  final List<BodyReport> history;

  static const width = 1000.0, height = 1414.0;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final p = r.profile;
    final t = r.measurement.takenAt;
    final male = p.sex == Sex.male;

    return Material(
      color: _Ink.paper,
      child: SizedBox(
        width: width,
        height: height,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(40, 32, 40, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const ScaleXLogo(height: 30),
                  const Spacer(),
                  Text('INFORME DE COMPOSICIÓN CORPORAL', style: Type.overline.copyWith(color: _Ink.sub, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 14),
              _IdentityBar(
                cells: [
                  ('Nombre', p.name),
                  ('Estatura', '${p.heightCm} cm'),
                  ('Edad', '${r.age}'),
                  ('Sexo', male ? 'Hombre' : 'Mujer'),
                  ('Fecha / Hora', '${_date(t)}  ${clock(t)}'),
                ],
              ),
              const SizedBox(height: 18),
              Expanded(
                child: r.hasComposition
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 63,
                            child: _LeftColumn(report: r, history: history),
                          ),
                          const SizedBox(width: 26),
                          Expanded(flex: 37, child: _RightColumn(report: r)),
                        ],
                      )
                    : Center(
                        child: Text(
                          'Medición sin impedancia: solo hay peso (${fmt(r.weight)} kg). Súbete descalzo con las manos en los electrodos.',
                          style: Type.body.copyWith(color: _Ink.sub),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Container(height: 1, color: _Ink.rule),
              const SizedBox(height: 8),
              Text(
                '${r.measurement.reusedImpedance ? 'Impedancia repetida desde la caché de la báscula: la composición no se volvió a medir. ' : ''}'
                '8 electrodos, impedancia segmentaria a 20 y 100 kHz, algoritmo WLA37 del fabricante. *Agua, proteína y minerales: proporciones fijas de la masa libre de grasa. '
                'Barras: % del estándar para tu estatura y sexo (franja verde = normal). Grasa: Gallagher 2000; IMC: OMS; ASMI: EWGSOP2; gasto: FAO/OMS/UNU. No reemplaza una evaluación médica.',
                style: Type.caption.copyWith(fontSize: 10, height: 1.4, color: _Ink.faint),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _date(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

/// Fixed print palette: the sheet looks the same whatever the phone theme.
abstract final class _Ink {
  static const paper = Color(0xFFFFFFFF);
  static const ink = Color(0xFF15171A);
  static const sub = Color(0xFF555A60);
  static const faint = Color(0xFF8E9399);
  static const rule = Color(0xFFD5D7DA);
  static const track = Color(0xFFF4F5F6);

  // Colour coding, from the app's light palette.
  static const panel = Color(0xFF15170F);
  static const panelSub = Color(0xFFA6AB9E);
  static const lime = Color(0xFFB4E033);
  static const green = Color(0xFF7DB51F);
  static const greenText = Color(0xFF3D5A00);
  static const greenBand = Color(0xFFE5F2C4);
  static const low = Color(0xFF2F6FDB);
  static const high = Color(0xFFEE9A2E);
  static const highText = Color(0xFFA55A00);
  static const water = Color(0xFF4F86F0);
  static const protein = Color(0xFF9CCB2A);
  static const mineral = Color(0xFFA3A89C);
  static const fat = Color(0xFFF0A23A);

  /// Bar colour by zone: under → blue, normal → green, over → orange.
  static Color zone(double v, (double, double) normal, {bool highIsGood = false}) => v < normal.$1 ? low : (v > normal.$2 && !highIsGood ? high : green);
}

// ---------------------------------------------------------------------------
// Building blocks

class _IdentityBar extends StatelessWidget {
  const _IdentityBar({required this.cells});
  final List<(String, String)> cells;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: _Ink.panel, borderRadius: BorderRadius.circular(10)),
    child: IntrinsicHeight(
      child: Row(
        children: [
          for (var i = 0; i < cells.length; i++) ...[
            if (i > 0) Container(width: 1, margin: const EdgeInsets.symmetric(vertical: 10), color: const Color(0xFF2A3020)),
            Expanded(
              flex: i == 0 ? 3 : (i == cells.length - 1 ? 3 : 2),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(cells[i].$1, style: Type.caption.copyWith(fontSize: 11, color: _Ink.panelSub)),
                    const SizedBox(height: 2),
                    Text(
                      cells[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Type.num(15).copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.child, {this.trailing});
  final String title;
  final Widget child;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(title, style: Type.label.copyWith(fontSize: 15, color: _Ink.ink, letterSpacing: -0.1)),
          const Spacer(),
          if (trailing != null) Text(trailing!, style: Type.caption.copyWith(fontSize: 10, color: _Ink.faint)),
        ],
      ),
      const SizedBox(height: 5),
      Row(
        children: [
          Container(width: 44, height: 3, color: _Ink.lime),
          Expanded(child: Container(height: 2, color: _Ink.ink)),
        ],
      ),
      const SizedBox(height: 8),
      child,
    ],
  );
}

TextStyle _num(double size, {bool strong = true, Color color = _Ink.ink}) => Type.num(size, strong: strong).copyWith(color: color);
TextStyle _txt(double size, {Color color = _Ink.ink, FontWeight? weight}) => Type.caption.copyWith(fontSize: size, color: color, fontWeight: weight);

/// Horizontal bar on a piecewise-linear scale: [ticks] are evenly spaced
/// across the track, the shaded band marks [normal] (in tick units).
class _ScaleBar extends StatelessWidget {
  const _ScaleBar({required this.ticks, required this.normal, required this.value, this.decimals = 0, this.highIsGood = false});
  final List<double> ticks;
  final (double, double) normal;
  final double value;
  final int decimals;

  /// Muscle above normal is good news: keep it green instead of orange.
  final bool highIsGood;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 26),
    painter: _ScaleBarPainter(ticks, normal, value, true, decimals, highIsGood: highIsGood),
  );
}

class _ScaleBarPainter extends CustomPainter {
  _ScaleBarPainter(this.ticks, this.normal, this.value, this.showTicks, this.decimals, {this.highIsGood = false});
  final List<double> ticks;
  final (double, double) normal;
  final double value;
  final bool showTicks;
  final int decimals;
  final bool highIsGood;

  /// x of value v: ticks sit at (i + 1) / (n + 0.5) of the width, 0 at the left edge.
  double _x(double v, double w) {
    final n = ticks.length;
    double tx(int i) => w * (i + 1) / (n + 0.5);
    if (v <= ticks.first) return tx(0) * (v / ticks.first).clamp(0.0, 1.0);
    for (var i = 0; i < n - 1; i++) {
      if (v <= ticks[i + 1]) return tx(i) + (tx(i + 1) - tx(i)) * (v - ticks[i]) / (ticks[i + 1] - ticks[i]);
    }
    final over = tx(n - 1) + (tx(n - 1) - tx(n - 2)) * (v - ticks.last) / (ticks.last - ticks[n - 2]);
    return math.min(over, w);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final top = showTicks ? 12.0 : 4.0, barH = 11.0;
    final track = Rect.fromLTWH(0, top, w, barH);
    canvas.drawRect(track, Paint()..color = _Ink.track);
    canvas.drawRect(Rect.fromLTRB(_x(normal.$1, w), top - 2, _x(normal.$2, w), top + barH + 2), Paint()..color = _Ink.greenBand);
    final tickPaint = Paint()
      ..color = _Ink.rule
      ..strokeWidth = 1;
    for (var i = 0; i < ticks.length; i++) {
      final x = _x(ticks[i], w);
      canvas.drawLine(Offset(x, top + barH + 1), Offset(x, top + barH + 4), tickPaint);
      if (showTicks) {
        final tp = TextPainter(
          text: TextSpan(
            text: _tick(ticks[i]),
            style: _num(8.5, strong: false, color: _Ink.faint),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x - tp.width / 2, 0));
      }
    }
    final end = _x(value, w);
    final color = _Ink.zone(value, normal, highIsGood: highIsGood);
    canvas.drawRRect(RRect.fromLTRBR(0, top + 2, end, top + barH - 2, const Radius.circular(2)), Paint()..color = color);
    // Arrow tip when the value runs off the scale.
    if (end >= w - 0.5) {
      canvas.drawPath(
        Path()
          ..moveTo(w - 6, top)
          ..lineTo(w, top + barH / 2)
          ..lineTo(w - 6, top + barH)
          ..close(),
        Paint()..color = color,
      );
    }
  }

  String _tick(double v) => v == v.roundToDouble() && decimals == 0 ? v.toStringAsFixed(0) : fmt(v, decimals == 0 ? 1 : decimals);

  @override
  bool shouldRepaint(_ScaleBarPainter old) => old.value != value || old.ticks != ticks;
}

/// Label | bar | value column, the row unit of the bar sections.
class _BarRow extends StatelessWidget {
  const _BarRow({required this.label, required this.unit, required this.bar, required this.value, this.sub});
  final String label, unit, value;
  final String? sub;
  final Widget bar;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        SizedBox(
          width: 112,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: label,
                    style: _txt(12, weight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: '  $unit',
                    style: _txt(9.5, color: _Ink.faint),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(child: bar),
        SizedBox(
          width: 82,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 1),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (sub != null) Text(sub!, style: _num(9.5, strong: false, color: _Ink.faint)),
                Text(value, style: _num(13.5)),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// "Bajo · Normal · Alto" column header aligned with the bar zones.
class _ZoneHeader extends StatelessWidget {
  const _ZoneHeader({required this.ticks, required this.normal});
  final List<double> ticks;
  final (double, double) normal;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const SizedBox(width: 112),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) {
            final p = _ScaleBarPainter(ticks, normal, 0, false, 0);
            final a = p._x(normal.$1, box.maxWidth), b = p._x(normal.$2, box.maxWidth);
            Widget zone(String s, double l, double r, Color c) => Positioned(
              left: l,
              width: r - l,
              top: 0,
              child: Text(
                s,
                textAlign: TextAlign.center,
                style: _txt(10, color: c, weight: FontWeight.w700),
              ),
            );
            return SizedBox(
              height: 16,
              child: Stack(children: [zone('Bajo', 0, a, _Ink.low), zone('Normal', a, b, _Ink.greenText), zone('Alto', b, box.maxWidth, _Ink.highText)]),
            );
          },
        ),
      ),
      const SizedBox(width: 82),
    ],
  );
}

// ---------------------------------------------------------------------------
// Left column

class _LeftColumn extends StatelessWidget {
  const _LeftColumn({required this.report, required this.history});
  final BodyReport report;
  final List<BodyReport> history;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final w = r.wla;
    final male = r.profile.sex == Sex.male;
    final g = r.fatRanges;

    const wTicks = <double>[55.0, 70, 85, 100, 115, 130, 145, 160, 175, 190, 205];
    const mTicks = <double>[70.0, 80, 90, 100, 110, 120, 130, 140, 150, 160, 170];
    const fTicks = <double>[40.0, 60, 80, 100, 160, 220, 280, 340, 400, 460, 520];
    const bmiTicks = <double>[10.0, 15, 18.5, 21, 25, 30, 35, 40, 45, 50, 55];
    final pbfTicks = male ? const <double>[0.0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50] : const <double>[8.0, 13, 18, 23, 28, 33, 38, 43, 48, 53, 58];
    final pbfNormal = g != null ? (g.lowBelow, g.overweightFrom) : (male ? (10.0, 20.0) : (18.0, 28.0));

    final seg = w.segmentalMuscle;
    Widget segRow(String name, SegmentValues v, List<double> ticks) => _BarRow(
      label: name,
      unit: '%',
      bar: _ScaleBar(ticks: ticks, normal: (90, 110), value: v.percentOfStandard, highIsGood: true),
      value: '${fmt(v.kg, 2)} kg',
      sub: '${fmt(v.percentOfStandard)} %',
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section('Análisis de composición corporal', _CompositionTable(report: r)),
        const SizedBox(height: 22),
        _Section(
          'Análisis músculo-grasa',
          Column(
            children: [
              _ZoneHeader(ticks: wTicks, normal: (85, 115)),
              _BarRow(
                label: 'Peso',
                unit: '%',
                bar: _ScaleBar(ticks: wTicks, normal: (85, 115), value: r.weightBarPercent),
                value: '${fmt(r.weight)} kg',
              ),
              _BarRow(
                label: 'Músc. esquelético',
                unit: '%',
                bar: _ScaleBar(ticks: mTicks, normal: (90, 110), value: r.muscleBarPercent, highIsGood: true),
                value: '${fmt(r.skeletalMuscle)} kg',
              ),
              _BarRow(
                label: 'Masa grasa',
                unit: '%',
                bar: _ScaleBar(ticks: fTicks, normal: (80, 160), value: r.fatBarPercent),
                value: '${fmt(r.fatMass)} kg',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _Section(
          'Análisis de obesidad',
          Column(
            children: [
              _ZoneHeader(ticks: bmiTicks, normal: (18.5, 25)),
              _BarRow(
                label: 'IMC',
                unit: 'kg/m²',
                bar: _ScaleBar(ticks: bmiTicks, normal: (18.5, 25), value: w.bmi, decimals: 1),
                value: fmt(w.bmi),
              ),
              _BarRow(
                label: '% grasa corporal',
                unit: '%',
                bar: _ScaleBar(ticks: pbfTicks, normal: pbfNormal, value: r.fatPercent, decimals: 1),
                value: '${fmt(r.fatPercent)} %',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        _Section(
          'Análisis de masa magra segmentaria',
          Column(
            children: [
              _ZoneHeader(ticks: wTicks, normal: (90, 110)),
              segRow('Brazo derecho', seg.rightArm, wTicks),
              segRow('Brazo izquierdo', seg.leftArm, wTicks),
              segRow('Tronco', seg.trunk, mTicks),
              segRow('Pierna derecha', seg.rightLeg, mTicks),
              segRow('Pierna izquierda', seg.leftLeg, mTicks),
            ],
          ),
          trailing: 'kg de músculo · % del estándar',
        ),
        const SizedBox(height: 22),
        Expanded(
          child: _Section(
            'Historial de composición corporal',
            Expanded(child: _History(history: history.isEmpty ? [r] : history)),
            trailing: 'últimas ${math.min(8, history.isEmpty ? 1 : history.length)} mediciones',
          ),
        ),
      ],
    );
  }
}

class _CompositionTable extends StatelessWidget {
  const _CompositionTable({required this.report});
  final BodyReport report;

  static const _rowH = 44.0;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final w = r.wla;
    String range(Range x) => '${fmt(x.min)} – ${fmt(x.max)}';
    final ffmRange = Range(w.softLeanRange.min + w.boneRange.min, w.softLeanRange.max + w.boneRange.max);

    final rows = [
      ('Agua corporal total', 'L', r.water, range(w.waterRange), _Ink.water),
      ('Proteína', 'kg', r.protein, range(w.proteinRange), _Ink.protein),
      ('Minerales', 'kg', r.mineral, range(w.boneRange), _Ink.mineral),
      ('Masa grasa', 'kg', r.fatMass, range(w.fatMassRange), _Ink.fat),
    ];

    Widget head(String s, {TextAlign align = TextAlign.left}) => Text(
      s,
      textAlign: align,
      style: _txt(10, color: _Ink.sub, weight: FontWeight.w600),
    );

    /// A bracket cell spanning [span] rows (from the top) with a total and its range.
    Widget bracket(String name, double kg, String rng, int span, Color color) => SizedBox(
      height: _rowH * span,
      child: Container(
        margin: const EdgeInsets.only(left: 6, bottom: 3, top: 3),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: Color.alphaBlend(color.withValues(alpha: 0.13), _Ink.paper),
          border: Border(left: BorderSide(color: color, width: 3)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: _txt(10, color: _Ink.sub)),
            Text('${fmt(kg)} kg', style: _num(14)),
            Text(rng, style: _num(9, strong: false, color: _Ink.faint)),
          ],
        ),
      ),
    );

    return Column(
      children: [
        Row(
          children: [
            Expanded(flex: 30, child: head('Componente')),
            Expanded(flex: 26, child: head('Valor  (rango)', align: TextAlign.right)),
            const SizedBox(width: 6),
            Expanded(flex: 22, child: head('  Masa magra blanda')),
            Expanded(flex: 22, child: head('  Masa libre de grasa')),
            Expanded(flex: 20, child: head('  Peso')),
          ],
        ),
        const SizedBox(height: 4),
        Container(height: 1, color: _Ink.rule),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 56,
              child: Column(
                children: [
                  for (final row in rows)
                    Container(
                      height: _rowH,
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: _Ink.rule)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(color: row.$5, borderRadius: BorderRadius.circular(2)),
                          ),
                          Expanded(
                            flex: 30,
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: row.$1,
                                    style: _txt(12, weight: FontWeight.w600),
                                  ),
                                  TextSpan(
                                    text: ' (${row.$2})',
                                    style: _txt(9.5, color: _Ink.faint),
                                  ),
                                  if (row.$1 != 'Masa grasa')
                                    TextSpan(
                                      text: '*',
                                      style: _txt(10, color: _Ink.faint),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 26,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(fmt(row.$3), style: _num(14, color: row.$1 == 'Masa grasa' && row.$3 > w.fatMassRange.max ? _Ink.highText : _Ink.ink)),
                                Text(row.$4, style: _num(9, strong: false, color: _Ink.faint)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Expanded(flex: 22, child: Column(children: [bracket('Agua + proteína', r.softLean, range(w.softLeanRange), 2, _Ink.protein)])),
            Expanded(flex: 22, child: Column(children: [bracket('+ minerales', r.fatFreeMass, range(ffmRange), 3, _Ink.water)])),
            Expanded(flex: 20, child: Column(children: [bracket('+ grasa', r.weight, range(w.weightRange), 4, _Ink.fat)])),
          ],
        ),
      ],
    );
  }
}

/// Weight / skeletal muscle / % fat over the last measurements, one lane each.
class _History extends StatelessWidget {
  const _History({required this.history});
  final List<BodyReport> history;

  @override
  Widget build(BuildContext context) {
    final h = history.length > 8 ? history.sublist(history.length - 8) : history;
    final lanes = [
      ('Peso', 'kg', [for (final r in h) r.weight], _Ink.ink),
      ('Músc. esquelético', 'kg', [for (final r in h) r.skeletalMuscle], _Ink.green),
      ('% grasa', '%', [for (final r in h) r.fatPercent], _Ink.high),
    ];
    return Column(
      children: [
        for (final l in lanes)
          Expanded(
            child: Row(
              children: [
                SizedBox(
                  width: 112,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: l.$1,
                          style: _txt(12, weight: FontWeight.w600),
                        ),
                        TextSpan(
                          text: '  ${l.$2}',
                          style: _txt(9.5, color: _Ink.faint),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: CustomPaint(size: Size.infinite, painter: _LanePainter(l.$3, l.$4)),
                ),
              ],
            ),
          ),
        Container(height: 1, color: _Ink.rule),
        const SizedBox(height: 4),
        Row(
          children: [
            const SizedBox(width: 112),
            Expanded(
              child: Row(
                children: [
                  for (var i = 0; i < 8; i++)
                    Expanded(
                      child: i < h.length
                          ? Column(
                              children: [
                                Text(
                                  _d(h[i].measurement.takenAt),
                                  style: _num(8.5, strong: i == h.length - 1, color: i == h.length - 1 ? _Ink.ink : _Ink.sub),
                                ),
                                Text(clock(h[i].measurement.takenAt), style: _num(8, strong: false, color: _Ink.faint)),
                              ],
                            )
                          : const SizedBox(),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _d(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${(d.year % 100).toString().padLeft(2, '0')}';
}

class _LanePainter extends CustomPainter {
  _LanePainter(this.values, this.color);
  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final slot = size.width / 8;
    for (var i = 1; i < 8; i++) {
      canvas.drawLine(Offset(slot * i, 4), Offset(slot * i, size.height - 4), Paint()..color = _Ink.track);
    }
    if (values.isEmpty) return;
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final span = math.max(hi - lo, 0.001);
    // Plot band: room for value labels above high points and below low ones.
    const top = 20.0, bottom = 20.0;
    Offset pt(int i) => Offset(
      slot * (i + 0.5),
      values.length == 1 || hi - lo < 0.05 ? (top + size.height - bottom) / 2 : size.height - bottom - (values[i] - lo) / span * (size.height - top - bottom),
    );
    final line = Paint()
      ..color = color
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(pt(i).dx, pt(i).dy);
    }
    canvas.drawPath(path, line);
    for (var i = 0; i < values.length; i++) {
      final last = i == values.length - 1;
      final o = pt(i);
      canvas.drawCircle(o, last ? 4 : 3, Paint()..color = color);
      if (!last) canvas.drawCircle(o, 1.6, Paint()..color = _Ink.paper);
      final tp = TextPainter(
        text: TextSpan(
          text: fmt(values[i]),
          style: _num(9.5, strong: last, color: last ? _Ink.ink : _Ink.sub),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final below = values.length > 1 && hi - lo >= 0.05 && values[i] - lo < span / 2;
      tp.paint(canvas, Offset(o.dx - tp.width / 2, below ? o.dy + 6 : o.dy - tp.height - 5));
    }
  }

  @override
  bool shouldRepaint(_LanePainter old) => old.values != values;
}

// ---------------------------------------------------------------------------
// Right column

class _RightColumn extends StatelessWidget {
  const _RightColumn({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final r = report;
    final w = r.wla;
    final male = r.profile.sex == Sex.male;
    final target = r.healthyTarget();

    Widget kv(String k, String v, {String? note}) => Container(
      height: 27,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: _Ink.rule)),
      ),
      child: Row(
        children: [
          Expanded(child: Text(k, style: _txt(11.5))),
          if (note != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text(note, style: _num(9, strong: false, color: _Ink.faint)),
            ),
          Text(v, style: _num(12.5)),
        ],
      ),
    );

    final z = r.measurement.impedances;
    // Stored order: [trunk, left arm, right arm, left leg, right leg] × (20, 100 kHz).
    List<double> row(int f) => [z[f * 5 + 2], z[f * 5 + 1], z[f * 5], z[f * 5 + 4], z[f * 5 + 3]];

    final evals = evaluationItems(r);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Section(
          'Puntaje corporal',
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('${w.bodyScore}', style: _num(46, color: _Ink.greenText).copyWith(height: 1)),
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 4),
                child: Text('/100 puntos', style: _txt(12, color: _Ink.sub)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    'Puntaje total del algoritmo de la báscula según tu composición corporal.',
                    style: _txt(9.5, color: _Ink.faint).copyWith(height: 1.35),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Section(
          'Control de peso',
          Column(
            children: [
              if (target == null)
                Text('Rango sano de grasa definido solo entre 20 y 79 años.', style: _txt(11, color: _Ink.sub))
              else ...[
                kv('Peso objetivo', '${fmt(target.weight)} kg', note: 'grasa ${fmt(target.fatPercent)} %'),
                kv('Control de peso', '${signed(target.weight - r.weight)} kg'),
                kv('Control de grasa', '${signed(-target.fatToLose)} kg'),
                kv('Control de músculo', '${signed(w.muscleControl)} kg'),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Section(
          'Análisis de grasa segmentaria',
          SizedBox(
            height: 330,
            child: FittedBox(
              fit: BoxFit.contain,
              child: SizedBox(
                width: 358,
                child: SegmentFigure(segments: w.segmentalFat, kind: SegmentKind.fat, sex: r.profile.sex),
              ),
            ),
          ),
          trailing: 'kg · % del estándar',
        ),
        const SizedBox(height: 14),
        _Section(
          'Parámetros adicionales',
          Column(
            children: [
              kv('Metabolismo basal', '${w.bmr} kcal', note: '${w.bmrRange.min.toInt()}–${w.bmrRange.max.toInt()}'),
              kv('Gasto diario estimado', '${r.dailyEnergy} kcal', note: 'PAL ${fmt(palFor(r.profile.activity), 2)}'),
              kv('Masa libre de grasa', '${fmt(r.fatFreeMass)} kg'),
              kv('Grado de obesidad', '${w.obesityDegree} %', note: '90–110'),
              kv('Nivel de grasa visceral', fmt(w.visceralFatLevel, 0), note: '1–9'),
              kv('Índice muscular (ASMI)', '${fmt(r.asmi)} kg/m²', note: male ? '≥ 7,0' : '≥ 5,5'),
              kv('Índice de masa grasa', '${fmt(r.bmiSplit.fmi)} kg/m²', note: male ? '3–6' : '5–9'),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _Section(
          'Evaluación',
          Column(
            children: [
              for (final e in evals)
                Container(
                  height: 25,
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: _Ink.rule)),
                  ),
                  child: Row(
                    children: [
                      Expanded(child: Text(e.name, style: _txt(11.5))),
                      Text(
                        e.status,
                        style: _txt(11.5, weight: FontWeight.w700, color: _tone(e.tone)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const Spacer(),
        _Section(
          'Impedancia',
          r.measurement.hasImpedance
              ? Table(
                  columnWidths: const {0: FlexColumnWidth(1.5)},
                  children: [
                    TableRow(
                      children: [
                        for (final s in ['Z (Ω)', 'BD', 'BI', 'TR', 'PD', 'PI'])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              s,
                              textAlign: s == 'Z (Ω)' ? TextAlign.left : TextAlign.right,
                              style: _txt(9.5, color: _Ink.sub, weight: FontWeight.w600),
                            ),
                          ),
                      ],
                    ),
                    for (final (f, label) in [(0, '20 kHz'), (1, '100 kHz')])
                      TableRow(
                        children: [
                          Text(label, style: _txt(10, color: _Ink.sub)),
                          for (final v in row(f)) Text(fmt(v), textAlign: TextAlign.right, style: _num(10, strong: false)),
                        ],
                      ),
                  ],
                )
              : Text('Sin impedancia.', style: _txt(11, color: _Ink.sub)),
        ),
      ],
    );
  }

  static Color _tone(Tone t) => switch (t) {
    Tone.good || Tone.excellent => const Color(0xFF3F6B12),
    Tone.warn => const Color(0xFF9A5B00),
    Tone.bad => const Color(0xFFB3261E),
    Tone.low => const Color(0xFF1F5FBF),
    _ => _Ink.sub,
  };
}

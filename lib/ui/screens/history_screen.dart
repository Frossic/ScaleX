import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../app/state.dart';
import '../../core/algorithms/wla37.dart';
import '../../core/analysis.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'result_screen.dart';

/// Whether a rise in a metric is good, bad, or neither (weight).
enum _Dir { upGood, downGood, neutral }

Color _deltaColor(OhmColors c, double d, _Dir dir, {double eps = 0.05}) {
  if (d.abs() < eps || dir == _Dir.neutral) return c.textSecondary;
  final good = (d > 0) == (dir == _Dir.upGood);
  return good ? c.signalText : c.high;
}

bool _hasComp(BodyReport r) => r.hasComposition && !r.measurement.reusedImpedance;

/// Every measurement of the active profile, grouped by month, with the change
/// from the previous one. A compare mode picks any two for a side-by-side diff.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key, this.embedded = false});

  /// As a bottom-bar tab: no back button, opens in compare mode with the two
  /// latest measurements already picked.
  final bool embedded;

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  late bool _comparing = widget.embedded;
  bool _autoPicked = false;
  final _picked = <BodyReport>[];

  void _toggle(BodyReport r) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.contains(r)) {
        _picked.remove(r);
      } else {
        if (_picked.length == 2) _picked.removeAt(0);
        _picked.add(r);
      }
    });
  }

  void _openCompare() {
    final s = [..._picked]..sort((a, b) => a.measurement.takenAt.compareTo(b.measurement.takenAt));
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CompareScreen(older: s[0], newer: s[1]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const Scaffold();
    final reports = ref.watch(reportsProvider(profile.id!)).value ?? const <BodyReport>[];
    final month = DateFormat('MMMM yyyy', 'es');
    // Reports are rebuilt when data changes: keep the selection by identity of the measurement.
    _picked.removeWhere((p) => !reports.any((r) => r.measurement.id == p.measurement.id));
    for (var k = 0; k < _picked.length; k++) {
      _picked[k] = reports.firstWhere((r) => r.measurement.id == _picked[k].measurement.id);
    }
    if (widget.embedded && !_autoPicked && reports.length >= 2) {
      _autoPicked = true;
      _picked
        ..clear()
        ..addAll([reports[1], reports[0]]);
    }

    // Previous comparable measurement for each one (list is newest first).
    BodyReport? prevOf(int i) {
      for (var j = i + 1; j < reports.length; j++) {
        if (_hasComp(reports[j]) || !_hasComp(reports[i])) return reports[j];
      }
      return null;
    }

    final children = <Widget>[];
    String? lastMonth;
    for (var i = 0; i < reports.length; i++) {
      final r = reports[i];
      final m = month.format(r.measurement.takenAt).toUpperCase();
      if (m != lastMonth) {
        lastMonth = m;
        children.add(
          Padding(
            padding: EdgeInsets.fromLTRB(Space.s, children.isEmpty ? Space.s : Space.xl, Space.s, Space.m),
            child: Text(m, style: Type.overline.copyWith(color: c.textSecondary)),
          ),
        );
      }
      children.add(
        Padding(
          padding: const EdgeInsets.only(bottom: Space.s),
          child: _HistoryRow(
            report: r,
            previous: prevOf(i),
            comparing: _comparing,
            selected: _picked.contains(r),
            onTap: _comparing ? () => _toggle(r) : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: r))),
            onLongPress: () {
              if (!_comparing) setState(() => _comparing = true);
              _toggle(r);
            },
          ),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              SliverSafeArea(
                bottom: false,
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (!widget.embedded)
                              RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Volver', onPressed: () => Navigator.of(context).pop()),
                            const Spacer(),
                            if (reports.length >= 2)
                              TextButton(
                                style: TextButton.styleFrom(foregroundColor: _comparing ? c.text : c.signalText, textStyle: Type.label.copyWith(fontSize: 15)),
                                onPressed: () => setState(() {
                                  _comparing = !_comparing;
                                  _picked.clear();
                                }),
                                child: Text(_comparing ? 'Cancelar' : 'Comparar'),
                              ),
                          ],
                        ),
                        const SizedBox(height: Space.l),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Space.s),
                          child: Text(widget.embedded ? 'Comparar' : 'Historial', style: Type.headline),
                        ),
                        const SizedBox(height: Space.xs),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: Space.s),
                          child: Text(
                            _comparing
                                ? 'Elige dos mediciones para compararlas.'
                                : '${reports.length} ${reports.length == 1 ? 'medición' : 'mediciones'} · cambio respecto de la anterior. Mantén presionada una para comparar.',
                            style: Type.caption.copyWith(color: c.textSecondary),
                          ),
                        ),
                        const SizedBox(height: Space.l),
                      ],
                    ),
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(Space.l, 0, Space.l, 120),
                sliver: reports.isEmpty
                    ? SliverToBoxAdapter(
                        child: Center(
                          child: Text('Aún no tienes mediciones.', style: Type.body.copyWith(color: c.textSecondary)),
                        ),
                      )
                    : SliverList.list(children: children),
              ),
            ],
          ),
          if (_comparing)
            Positioned(
              left: Space.l,
              right: Space.l,
              bottom: Space.l + MediaQuery.paddingOf(context).bottom,
              child: PrimaryButton(
                label: _picked.length < 2 ? 'Elige ${2 - _picked.length} ${_picked.length == 1 ? 'más' : 'mediciones'}' : 'Comparar',
                icon: Icon(Icons.compare_arrows_rounded, color: c.onPrimaryButton),
                onPressed: _picked.length == 2 ? _openCompare : null,
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.report,
    required this.previous,
    required this.comparing,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });
  final BodyReport report;
  final BodyReport? previous;
  final bool comparing, selected;
  final VoidCallback onTap, onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report, p = previous;
    final comp = _hasComp(r);
    final pComp = p != null && _hasComp(p);
    final weekday = DateFormat('EEE', 'es').format(r.measurement.takenAt).replaceAll('.', '');

    Widget metric(String label, double? v, String unit, double? d, _Dir dir) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Type.micro.copyWith(color: c.textTertiary)),
          const SizedBox(height: 2),
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: v == null ? '—' : fmt(v), style: Type.num(17)),
                if (v != null)
                  TextSpan(
                    text: ' $unit',
                    style: Type.num(12, strong: false).copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Text(d == null ? ' ' : (d == 0 ? '±0' : signed(d)), style: Type.num(12, strong: false).copyWith(color: _deltaColor(c, d ?? 0, dir))),
        ],
      ),
    );

    return GestureDetector(
      onLongPress: onLongPress,
      child: OhmCard(
        radius: Radii.tile,
        padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.m),
        onTap: onTap,
        color: selected ? Color.alphaBlend(c.signal.withValues(alpha: 0.14), c.surface) : null,
        child: Row(
          children: [
            if (comparing) ...[
              Icon(selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, color: selected ? c.signalText : c.textTertiary, size: 22),
              const SizedBox(width: Space.m),
            ],
            SizedBox(
              width: 64,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${r.measurement.takenAt.day}', style: Type.num(22)),
                  Text('$weekday · ${clock(r.measurement.takenAt)}', style: Type.micro.copyWith(color: c.textSecondary, letterSpacing: 0)),
                  if (r.measurement.reusedImpedance) Text('imp. reutilizada', style: Type.micro.copyWith(color: c.high, letterSpacing: 0)),
                ],
              ),
            ),
            const SizedBox(width: Space.s),
            metric('PESO', r.weight, 'kg', p == null ? null : roundedDiff(r.weight, p.weight), _Dir.neutral),
            metric('GRASA', comp ? r.fatPercent : null, '%', comp && pComp ? roundedDiff(r.fatPercent, p.fatPercent) : null, _Dir.downGood),
            metric('MÚSCULO', comp ? r.skeletalMuscle : null, 'kg', comp && pComp ? roundedDiff(r.skeletalMuscle, p.skeletalMuscle) : null, _Dir.upGood),
            if (!comparing) Icon(Icons.chevron_right_rounded, color: c.textTertiary),
          ],
        ),
      ),
    );
  }
}

/// Side-by-side diff of two measurements.
class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key, required this.older, required this.newer});
  final BodyReport older, newer;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final a = older, b = newer;
    final comp = _hasComp(a) && _hasComp(b);
    final days = b.measurement.takenAt.difference(a.measurement.takenAt).inHours / 24;
    final span = days < 1 ? 'el mismo día' : '${days.round()} ${days.round() == 1 ? 'día' : 'días'} entre ambas';

    Widget head(BodyReport r) => Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(dayMonth(r.measurement.takenAt), style: Type.num(13)),
        Text(DateFormat('yyyy', 'es').format(r.measurement.takenAt), style: Type.num(11, strong: false).copyWith(color: c.textTertiary)),
      ],
    );

    Widget table(List<(String, double Function(BodyReport), String, _Dir, int)> rows) => OhmCard(
      padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, Space.m),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: c.line)),
              ),
              child: Builder(
                builder: (context) {
                  final (label, f, unit, dir, dec) = rows[i];
                  // Diff of the values as displayed, so each row adds up on screen.
                  final va = _round(f(a), dec), vb = _round(f(b), dec), d = _round(vb - va, dec);
                  return Row(
                    children: [
                      Expanded(flex: 5, child: Text(unit.isEmpty ? label : '$label ($unit)', style: Type.caption)),
                      Expanded(
                        flex: 3,
                        child: Text(
                          fmt(va, dec),
                          textAlign: TextAlign.right,
                          style: Type.num(14, strong: false).copyWith(color: c.textSecondary),
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(fmt(vb, dec), textAlign: TextAlign.right, style: Type.num(14)),
                      ),
                      Expanded(
                        flex: 4,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                            decoration: BoxDecoration(color: _deltaColor(c, d, dir, eps: 1e-9).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(6)),
                            child: Text(d == 0 ? '=' : signed(d, dec), style: Type.num(13).copyWith(color: _deltaColor(c, d, dir, eps: 1e-9))),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );

    double seg(Segments s, SegmentValues Function(Segments) pick) => pick(s).kg;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverSafeArea(
            bottom: false,
            sliver: SliverPadding(
              padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, 0),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    RoundIconButton(icon: Icons.arrow_back_rounded, label: 'Volver', onPressed: () => Navigator.of(context).pop()),
                    const SizedBox(width: Space.m),
                    Expanded(child: Text('Comparación', style: Type.label)),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.xxxl),
            sliver: SliverList.list(
              children: [
                PanelCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(span.toUpperCase(), style: Type.overline.copyWith(color: c.signal)),
                      const SizedBox(height: Space.m),
                      Row(
                        children: [
                          for (final (label, f, unit, dir) in [
                            ('Peso', (BodyReport r) => r.weight, 'kg', _Dir.neutral),
                            if (comp) ('Grasa', (BodyReport r) => r.fatMass, 'kg', _Dir.downGood),
                            if (comp) ('Músculo', (BodyReport r) => r.skeletalMuscle, 'kg', _Dir.upGood),
                          ])
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(label, style: Type.caption.copyWith(color: c.panelTextSecondary)),
                                  const SizedBox(height: Space.xs),
                                  NumText(
                                    _round(f(b), 1) == _round(f(a), 1) ? '±0' : signed(_round(_round(f(b), 1) - _round(f(a), 1), 1)),
                                    unit: unit,
                                    size: 26,
                                    color: _round(f(b), 1) == _round(f(a), 1) || dir == _Dir.neutral
                                        ? c.panelText
                                        : ((_round(f(b), 1) > _round(f(a), 1)) == (dir == _Dir.upGood) ? c.signal : OhmColors.dark.high),
                                    unitColor: c.panelTextSecondary,
                                  ),
                                  const SizedBox(height: Space.xs),
                                  Text('${fmt(f(a))} → ${fmt(f(b))}', style: Type.num(12, strong: false).copyWith(color: c.panelTextSecondary)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!comp) ...[
                  const SizedBox(height: Space.l),
                  Text(
                    'Una de las dos mediciones no tiene composición válida, así que solo se compara el peso.',
                    style: Type.caption.copyWith(color: c.textSecondary),
                  ),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Space.l, Space.xxl, Space.l, Space.m),
                    child: Row(
                      children: [
                        Expanded(flex: 5, child: Text('Composición', style: Type.label)),
                        Expanded(flex: 3, child: head(a)),
                        Expanded(flex: 3, child: head(b)),
                        Expanded(
                          flex: 4,
                          child: Text(
                            'Cambio',
                            textAlign: TextAlign.right,
                            style: Type.caption.copyWith(color: c.textSecondary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  table([
                    ('Peso', (r) => r.weight, 'kg', _Dir.neutral, 1),
                    ('Grasa corporal', (r) => r.fatPercent, '%', _Dir.downGood, 1),
                    ('Masa grasa', (r) => r.fatMass, 'kg', _Dir.downGood, 1),
                    ('Músculo esquelético', (r) => r.skeletalMuscle, 'kg', _Dir.upGood, 1),
                    ('Músculo esquelético', (r) => r.wla.skeletalMusclePercent, '%', _Dir.upGood, 1),
                    ('Masa libre de grasa', (r) => r.fatFreeMass, 'kg', _Dir.upGood, 1),
                    ('Agua*', (r) => r.water, 'kg', _Dir.neutral, 1),
                    ('Proteína*', (r) => r.protein, 'kg', _Dir.neutral, 1),
                    ('Minerales*', (r) => r.mineral, 'kg', _Dir.neutral, 2),
                  ]),
                  const SectionHeader('Índices'),
                  table([
                    ('IMC', (r) => r.wla.bmi, '', _Dir.neutral, 1),
                    ('Índice de masa grasa', (r) => r.bmiSplit.fmi, 'kg/m²', _Dir.downGood, 1),
                    ('ASMI', (r) => r.asmi, 'kg/m²', _Dir.upGood, 2),
                    if (a.visceralAreaCm2 != null && b.visceralAreaCm2 != null)
                      ('Grasa visceral', (r) => r.visceralAreaCm2!, 'cm²', _Dir.downGood, 0)
                    else
                      ('Nivel grasa visceral', (r) => r.wla.visceralFatLevel, '', _Dir.downGood, 0),
                    ('Metabolismo basal', (r) => r.wla.bmr.toDouble(), 'kcal', _Dir.neutral, 0),
                  ]),
                  const SectionHeader('Músculo por segmento', trailing: 'kg'),
                  table([
                    ('Brazo derecho', (r) => seg(r.wla.segmentalMuscle, (s) => s.rightArm), '', _Dir.upGood, 2),
                    ('Brazo izquierdo', (r) => seg(r.wla.segmentalMuscle, (s) => s.leftArm), '', _Dir.upGood, 2),
                    ('Tronco', (r) => seg(r.wla.segmentalMuscle, (s) => s.trunk), '', _Dir.upGood, 1),
                    ('Pierna derecha', (r) => seg(r.wla.segmentalMuscle, (s) => s.rightLeg), '', _Dir.upGood, 2),
                    ('Pierna izquierda', (r) => seg(r.wla.segmentalMuscle, (s) => s.leftLeg), '', _Dir.upGood, 2),
                  ]),
                  const SectionHeader('Grasa por segmento', trailing: 'kg'),
                  table([
                    ('Brazo derecho', (r) => seg(r.wla.segmentalFat, (s) => s.rightArm), '', _Dir.downGood, 2),
                    ('Brazo izquierdo', (r) => seg(r.wla.segmentalFat, (s) => s.leftArm), '', _Dir.downGood, 2),
                    ('Tronco', (r) => seg(r.wla.segmentalFat, (s) => s.trunk), '', _Dir.downGood, 1),
                    ('Pierna derecha', (r) => seg(r.wla.segmentalFat, (s) => s.rightLeg), '', _Dir.downGood, 2),
                    ('Pierna izquierda', (r) => seg(r.wla.segmentalFat, (s) => s.leftLeg), '', _Dir.downGood, 2),
                  ]),
                  const SizedBox(height: Space.l),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Space.s),
                    child: Text(
                      'Verde: cambio favorable · naranjo: desfavorable · gris: sin valoración. La bioimpedancia varía cerca de ±1 punto de grasa entre mediciones seguidas: compara mediciones a la misma hora y en condiciones parecidas. *Proporciones fijas de la masa libre de grasa.',
                      style: Type.caption.copyWith(color: c.textTertiary),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

double _pow10(int d) => d <= 0 ? 1 : (d == 1 ? 10 : 100);

/// Rounds like the on-screen formatting does.
double _round(double v, int dec) => (v * _pow10(dec)).roundToDouble() / _pow10(dec);

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/algorithms/evidence.dart';
import '../../core/algorithms/wla37.dart';
import '../../core/analysis.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/segment_figure.dart';
import 'share_screen.dart';

class ResultScreen extends ConsumerWidget {
  const ResultScreen({super.key, required this.report, this.fresh = false});
  final BodyReport report;

  /// True right after measuring: shows the "measurement complete" peak card.
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final r = report;
    final m = r.measurement;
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
                    Expanded(
                      child: Text(
                        '${dayMonth(m.takenAt)} · ${clock(m.takenAt)}',
                        textAlign: TextAlign.center,
                        style: Type.num(15, strong: false).copyWith(color: c.textSecondary),
                      ),
                    ),
                    RoundIconButton(
                      icon: Icons.ios_share_rounded,
                      label: 'Compartir informe',
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(report: r))),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.xxxl),
            sliver: SliverList.list(
              children: [
                _Summary(report: r, fresh: fresh),
                if (!r.hasComposition) ...[
                  const SizedBox(height: Space.l),
                  _NoComposition(report: r),
                ] else ...[
                  const SectionHeader('Composición corporal'),
                  CompositionCard(report: r),
                  const SectionHeader('Músculo y grasa', trailing: '% de tu estándar'),
                  MuscleFatCard(report: r),
                  const SectionHeader('Tu IMC, por dentro', trailing: 'kg/m²'),
                  BmiSplitCard(report: r),
                  const SectionHeader('Músculo por segmento', trailing: 'kg · % estándar'),
                  OhmCard(
                    padding: EdgeInsets.zero,
                    child: SegmentFigure(
                      segments: r.wla.segmentalMuscle,
                      kind: SegmentKind.muscle,
                      sex: r.profile.sex,
                      footnote: 'Estándar 90–110 % · brazos 80–115 %',
                    ),
                  ),
                  const SectionHeader('Grasa por segmento', trailing: 'kg · % estándar'),
                  OhmCard(
                    padding: EdgeInsets.zero,
                    child: SegmentFigure(
                      segments: r.wla.segmentalFat,
                      kind: SegmentKind.fat,
                      sex: r.profile.sex,
                      footnote: 'Estándar 80–160 % · la grasa segmentaria es inferida, no medida por separado',
                    ),
                  ),
                  const SectionHeader('Evaluación', trailing: 'criterio'),
                  EvaluationCard(report: r),
                  const SectionHeader('Peso objetivo', trailing: 'manteniendo tu masa magra'),
                  ControlCard(report: r),
                  SectionHeader('Energía y proteína', trailing: 'nivel: ${activityName(r.profile.activity).toLowerCase()}'),
                  EnergyCard(report: r),
                ],
                const SectionHeader('Calidad de la medición'),
                _Quality(report: r),
                const SizedBox(height: Space.s),
                _RawImpedance(report: r),
                const SizedBox(height: Space.l),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                  child: Text(
                    'Algoritmo WLA37 de tu báscula · 10 impedancias (20 y 100 kHz). Sin ángulo de fase ni agua extracelular: tu báscula no mide reactancia. No reemplaza una evaluación médica.',
                    style: Type.caption.copyWith(color: c.textTertiary),
                  ),
                ),
                const SizedBox(height: Space.xl),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 56,
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            shape: const StadiumBorder(),
                            side: BorderSide(color: c.lineStrong),
                            foregroundColor: c.text,
                            textStyle: Type.label.copyWith(fontSize: 15),
                          ),
                          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShareScreen(report: r))),
                          child: const Text('Compartir'),
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.s),
                    Expanded(
                      child: PrimaryButton(label: 'Listo', height: 56, onPressed: () => Navigator.of(context).pop()),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String activityName(ActivityLevel a) => switch (a) {
  ActivityLevel.sedentary => 'Sedentario',
  ActivityLevel.active => 'Activo',
  ActivityLevel.veryActive => 'Muy activo',
  ActivityLevel.athlete => 'Deportista',
};

String insight(BodyReport r) {
  if (!r.hasComposition) return 'Peso registrado. Esta vez la báscula no midió composición.';
  final muscleGood = r.skeletalMuscle >= r.wla.skeletalMuscleRange.min;
  final trunkHigh = r.wla.segmentalFat.trunk.percentOfStandard > 200;
  final fat = r.fatClass;
  if (!muscleGood) return 'Tu masa muscular está bajo tu estándar: es la prioridad, antes que bajar de peso.';
  if (fat == FatClass.healthy || fat == FatClass.low) {
    return 'Composición equilibrada: grasa en rango sano y músculo ${r.skeletalMuscle > r.wla.skeletalMuscleRange.max ? 'sobre' : 'dentro de'} tu estándar.';
  }
  return 'Tu músculo está ${r.skeletalMuscle > r.wla.skeletalMuscleRange.max ? 'sobre el rango óptimo' : 'en rango'}. '
      'La grasa${trunkHigh ? ', sobre todo en el tronco,' : ''} es lo que más se aleja de lo saludable.';
}

class _Summary extends StatelessWidget {
  const _Summary({required this.report, required this.fresh});
  final BodyReport report;
  final bool fresh;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final dw = r.previous == null ? null : roundedDiff(r.weight, r.previous!.weight);
    final df = r.previous == null || !r.previous!.hasComposition ? null : roundedDiff(r.fatPercent, r.previous!.fatPercent);
    final dm = r.previous == null || !r.previous!.hasComposition ? null : roundedDiff(r.skeletalMuscle, r.previous!.skeletalMuscle);
    Widget kpi(String label, String value, String? unit, double? delta, {bool goodWhenUp = false, String deltaUnit = ''}) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Type.caption.copyWith(color: c.panelTextSecondary)),
          const SizedBox(height: Space.xs),
          NumText(value, unit: unit, size: 28, color: c.panelText, unitColor: c.panelTextSecondary),
          const SizedBox(height: Space.xs),
          Text(
            delta == null ? ' ' : '${signed(delta, 1)}$deltaUnit',
            style: Type.num(
              13,
              strong: false,
            ).copyWith(color: delta == null || delta == 0 ? c.panelTextSecondary : ((delta > 0) == goodWhenUp ? c.signal : OhmColors.dark.low)),
          ),
        ],
      ),
    );
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (fresh) ...[
            Row(
              children: [
                Icon(Icons.check_rounded, size: 16, color: c.signal),
                const SizedBox(width: Space.s),
                Text('MEDICIÓN COMPLETA', style: Type.overline.copyWith(color: c.signal)),
              ],
            ),
            const SizedBox(height: Space.l),
          ],
          Text(insight(r), style: Type.title.copyWith(height: 1.35, color: c.panelText)),
          const SizedBox(height: Space.xl),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              kpi('Peso', fmt(r.weight), null, dw),
              if (r.hasComposition) kpi('Grasa', fmt(r.fatPercent), '%', df),
              if (r.hasComposition) kpi('Músculo', fmt(r.wla.skeletalMusclePercent), '%', dm, goodWhenUp: true, deltaUnit: ' kg'),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoComposition extends StatelessWidget {
  const _NoComposition({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) => OhmCard(
    child: Text(
      'La báscula no entregó impedancias válidas (por ejemplo, sin contacto con los electrodos, con calcetines, o un peso o altura fuera de su rango). Se guardó solo el peso.',
      style: Type.body.copyWith(color: context.c.textSecondary),
    ),
  );
}

class CompositionCard extends StatelessWidget {
  const CompositionCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final w = r.wla;
    TableRow row(String name, Color? dot, double v, Range? range, {bool strongDivider = false, bool dim = false, bool flag = false}) {
      final out = flag && range != null && !range.contains(v);
      return TableRow(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: strongDivider ? c.lineStrong : c.line)),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                if (dot != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(color: dot, borderRadius: BorderRadius.circular(2)),
                  ),
                  const SizedBox(width: Space.s),
                ],
                Flexible(
                  child: Text(name, style: Type.caption.copyWith(color: dim ? c.textSecondary : c.text)),
                ),
              ],
            ),
          ),
          Text(
            fmt(v),
            textAlign: TextAlign.right,
            style: Type.num(13).copyWith(color: out ? c.high : c.text),
          ),
          Text(
            range == null ? '—' : '${fmt(range.min)}–${fmt(range.max)}',
            textAlign: TextAlign.right,
            style: Type.num(13, strong: false).copyWith(color: c.textSecondary),
          ),
        ],
      );
    }

    return OhmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StackBar(
            semanticLabel: 'Grasa ${fmt(r.fatMass)} kilos, agua ${fmt(r.water)}, proteína ${fmt(r.protein)}, minerales ${fmt(r.mineral)}',
            parts: [(r.fatMass, c.fat), (r.water, c.water), (r.protein, c.protein), (r.mineral, c.mineral)],
          ),
          const SizedBox(height: Space.l),
          Table(
            columnWidths: const {0: FlexColumnWidth(2.2), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1.6)},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: [
              TableRow(
                children: [
                  Text('Componente', style: Type.caption.copyWith(color: c.textSecondary)),
                  Text(
                    'kg',
                    textAlign: TextAlign.right,
                    style: Type.caption.copyWith(color: c.textSecondary),
                  ),
                  Text(
                    'Rango',
                    textAlign: TextAlign.right,
                    style: Type.caption.copyWith(color: c.textSecondary),
                  ),
                ],
              ),
              row('Agua*', c.water, r.water, w.waterRange),
              row('Proteína*', c.protein, r.protein, w.proteinRange),
              row('Minerales*', c.mineral, r.mineral, w.boneRange),
              row('Masa grasa', c.fat, r.fatMass, w.fatMassRange, flag: true),
              row('Masa magra blanda', null, r.softLean, w.softLeanRange, strongDivider: true, dim: true),
              row('Masa libre de grasa', null, r.fatFreeMass, null, dim: true),
            ],
          ),
          const SizedBox(height: Space.m),
          Text(
            '* Estimados como proporción fija de la masa libre de grasa: suben junto con tu masa magra, no indican retención ni exceso.',
            style: Type.caption.copyWith(color: c.textTertiary),
          ),
        ],
      ),
    );
  }
}

class MuscleFatCard extends StatelessWidget {
  const MuscleFatCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final bars = [
      ('Peso', r.weightBarPercent, r.weight, c.text),
      ('Músc. esq.', r.muscleBarPercent, r.skeletalMuscle, c.signal),
      ('Masa grasa', r.fatBarPercent, r.fatMass, c.fat),
    ];
    // Scale grows with the data so no bar is silently clipped.
    final top = bars.map((b) => b.$2).reduce((a, b) => a > b ? a : b);
    final scaleMax = top <= 190 ? 190.0 : ((top + 15) / 30).ceil() * 30.0 + 10;
    const scaleMin = 40.0;
    double pos(double pct) => ((pct - scaleMin) / (scaleMax - scaleMin)).clamp(0.02, 1.0);
    final ticks = <double>[for (var t = 70.0; t <= scaleMax - 15; t += 30) t];

    Widget bar(String label, double pct, double kg, Color color) => Padding(
      padding: const EdgeInsets.only(top: Space.l),
      child: Row(
        children: [
          SizedBox(
            width: 84,
            child: Text(label, style: Type.caption.copyWith(color: c.textSecondary)),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                return SizedBox(
                  height: 12,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: c.inset, borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: box.maxWidth * pos(pct),
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                      Positioned(
                        left: box.maxWidth * pos(100),
                        top: -5,
                        bottom: -5,
                        width: 1.5,
                        child: ColoredBox(color: c.textTertiary),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          SizedBox(
            width: 64,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${fmt(pct, 0)} %', style: Type.num(13)),
                Text('${fmt(kg)} kg', style: Type.caption.copyWith(fontSize: 11, color: c.textTertiary)),
              ],
            ),
          ),
        ],
      ),
    );
    final (letter, text) = switch (r.shape) {
      MuscleFatShape.c => (
        'C',
        'Perfil tipo C: tu grasa está más lejos de su estándar que tu músculo. Prioridad: bajar grasa conservando el músculo que ya tienes.',
      ),
      MuscleFatShape.i => ('I', 'Perfil tipo I: peso, músculo y grasa están en proporción similar respecto de su estándar.'),
      MuscleFatShape.d => ('D', 'Perfil tipo D: tu músculo supera a la grasa respecto de su estándar. Es el perfil típico de quien entrena fuerza.'),
    };
    final tone = r.shape == MuscleFatShape.c ? c.high : c.signalText;
    return OhmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cada barra compara tu valor con el estándar para tu altura y sexo. 100 % = estándar.',
            style: Type.caption.copyWith(color: c.textSecondary, height: 1.5),
          ),
          const SizedBox(height: Space.l),
          Padding(
            padding: const EdgeInsets.only(left: 84, right: 64),
            child: LayoutBuilder(
              builder: (context, box) {
                return SizedBox(
                  height: 14,
                  child: Stack(
                    children: [
                      for (final t in ticks)
                        Positioned(
                          left: (box.maxWidth * pos(t) - 12).clamp(0, box.maxWidth - 24),
                          width: 24,
                          child: Text(
                            fmt(t, 0),
                            textAlign: TextAlign.center,
                            style: Type.num(11, strong: t == 100).copyWith(color: t == 100 ? c.text : c.textTertiary),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
          for (final b in bars) bar(b.$1, b.$2, b.$3, b.$4),
          const SizedBox(height: Space.xl),
          Container(
            padding: const EdgeInsets.all(Space.l),
            decoration: BoxDecoration(color: c.inset, borderRadius: BorderRadius.circular(Radii.control)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: tone.withValues(alpha: 0.5)),
                  ),
                  child: Text(letter, style: Type.num(15).copyWith(color: tone)),
                ),
                const SizedBox(width: Space.m),
                Expanded(
                  child: Text(text, style: Type.caption.copyWith(color: c.textSecondary, height: 1.5)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BmiSplitCard extends StatelessWidget {
  const BmiSplitCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final s = r.bmiSplit;
    final normal = kellyNormalFmi(r.profile.sex);
    const scaleMax = 35.0;
    final excessFmi = s.fmi - normal.max;
    final m2 = (r.profile.heightCm / 100) * (r.profile.heightCm / 100);
    final fmiClass = r.fmiClass;
    final (fmiText, fmiTone) = switch (fmiClass) {
      FmiClass.normal => ('Normal', Tone.good),
      FmiClass.excess => ('Exceso leve', Tone.warn),
      FmiClass.obese1 || FmiClass.obese2 || FmiClass.obese3 => ('Obesidad', Tone.bad),
      _ => ('Déficit', Tone.low),
    };
    return OhmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Space.s,
            children: [
              Text(fmt(r.wla.bmi), style: Type.num(28)),
              Text('=', style: Type.num(15).copyWith(color: c.textTertiary)),
              Text(fmt(s.fmi), style: Type.num(17).copyWith(color: c.fat)),
              Text('grasa', style: Type.caption.copyWith(color: c.textSecondary)),
              Text('+', style: Type.num(15).copyWith(color: c.textTertiary)),
              Text(fmt(s.ffmi), style: Type.num(17).copyWith(color: c.signalText)),
              Text('magra', style: Type.caption.copyWith(color: c.textSecondary)),
            ],
          ),
          const SizedBox(height: Space.l),
          Semantics(
            label: 'IMC ${fmt(r.wla.bmi)}: índice de masa magra ${fmt(s.ffmi)} más índice de masa grasa ${fmt(s.fmi)}',
            child: LayoutBuilder(
              builder: (context, box) {
                final w = box.maxWidth;
                final lean = w * (s.ffmi / scaleMax).clamp(0.0, 1.0);
                final fat = w * (s.fmi / scaleMax).clamp(0.0, 1.0 - s.ffmi / scaleMax);
                return SizedBox(
                  height: 56,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 8,
                        height: 20,
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: c.inset, borderRadius: BorderRadius.circular(6)),
                        ),
                      ),
                      Positioned(
                        left: 0,
                        top: 8,
                        width: lean,
                        height: 20,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.signal,
                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(6)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: lean + 2,
                        top: 8,
                        width: fat,
                        height: 20,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: c.fat,
                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(6)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: lean + w * normal.min / scaleMax,
                        top: 0,
                        width: 1,
                        height: 36,
                        child: ColoredBox(color: c.text),
                      ),
                      Positioned(
                        left: lean + w * normal.max / scaleMax,
                        top: 0,
                        width: 1,
                        height: 36,
                        child: ColoredBox(color: c.text),
                      ),
                      Positioned(
                        left: (lean + w * normal.min / scaleMax - 40).clamp(0.0, w - 120),
                        width: 120,
                        top: 38,
                        child: Text(
                          'grasa sana ${fmt(normal.min, 0)}–${fmt(normal.max, 0)}',
                          textAlign: TextAlign.center,
                          style: Type.caption.copyWith(fontSize: 11, color: c.textSecondary),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: Space.l),
          EvalRow(
            name: 'Índice de masa grasa',
            value: fmt(s.fmi),
            chip: StatusChip(fmiText, fmiTone),
            criterion: 'Kelly 2009 · ${r.profile.sex == Sex.male ? 'hombre' : 'mujer'} sano ${fmt(normal.min, 0)}–${fmt(normal.max, 0)}',
            divider: false,
          ),
          EvalRow(
            name: 'Índice de masa magra',
            value: fmt(s.ffmi),
            chip: StatusChip(r.ffmiAboveMedian ? 'Sobre la mediana' : 'Bajo la mediana', r.ffmiAboveMedian ? Tone.good : Tone.neutral),
            criterion: 'Schutz 2002 · mediana adultos jóvenes ${fmt(schutzMedianFfmi(r.profile.sex))}',
            divider: false,
          ),
          if (excessFmi > 0 && r.bmiInflatedByMuscle) ...[
            const SizedBox(height: Space.m),
            Container(
              padding: const EdgeInsets.all(Space.l),
              decoration: BoxDecoration(color: c.inset, borderRadius: BorderRadius.circular(Radii.control)),
              child: Text.rich(
                TextSpan(
                  style: Type.caption.copyWith(color: c.textSecondary, height: 1.5),
                  children: [
                    const TextSpan(text: 'Tu IMC está elevado en parte por músculo. El exceso real de grasa es de ~'),
                    TextSpan(
                      text: '${fmt(excessFmi)} kg/m²',
                      style: Type.num(13).copyWith(color: c.text),
                    ),
                    const TextSpan(text: ', unos '),
                    TextSpan(
                      text: '${fmt(excessFmi * m2)} kg',
                      style: Type.num(13).copyWith(color: c.text),
                    ),
                    const TextSpan(text: '.'),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class EvalRow extends StatelessWidget {
  const EvalRow({super.key, required this.name, required this.value, required this.chip, required this.criterion, this.divider = true});
  final String name, value, criterion;
  final Widget chip;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: divider
          ? BoxDecoration(
              border: Border(bottom: BorderSide(color: c.line)),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: '$name ', style: Type.body),
                      TextSpan(
                        text: value,
                        style: Type.num(15, strong: false).copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
              ),
              chip,
            ],
          ),
          const SizedBox(height: 2),
          Text(criterion, style: Type.caption.copyWith(color: c.textTertiary)),
        ],
      ),
    );
  }
}

/// One evaluation line; shared by the result screen and the share sheet.
class EvalItem {
  const EvalItem(this.name, this.value, this.status, this.tone, this.criterion);
  final String name, value, status, criterion;
  final Tone tone;
}

List<EvalItem> evaluationItems(BodyReport r) {
  final w = r.wla;
  final male = r.profile.sex == Sex.male;
  final items = <EvalItem>[];

  final bmiClass = whoBmiClass(w.bmi);
  items.add(
    r.bmiInflatedByMuscle
        ? EvalItem('IMC', fmt(w.bmi), 'Referencial', Tone.neutral, 'OMS lo marca como sobrepeso, pero tu masa magra es alta: mira el índice de masa grasa')
        : EvalItem(
            'IMC',
            fmt(w.bmi),
            const ['Bajo peso', 'Normal', 'Sobrepeso', 'Obesidad I', 'Obesidad II', 'Obesidad III'][bmiClass.index],
            bmiClass == BmiClass.normal ? Tone.good : (bmiClass == BmiClass.underweight ? Tone.low : (bmiClass == BmiClass.overweight ? Tone.warn : Tone.bad)),
            'OMS · normal 18,5–24,9',
          ),
  );

  final fr = r.fatRanges, fc = r.fatClass;
  items.add(
    fc == null
        ? EvalItem('Grasa corporal', '${fmt(r.fatPercent)} %', 'No aplica', Tone.neutral, 'Gallagher 2000 solo cubre 20–79 años')
        : EvalItem(
            'Grasa corporal',
            '${fmt(r.fatPercent)} %',
            const ['Bajo', 'Sano', 'Elevada', 'Muy alta'][fc.index],
            const [Tone.low, Tone.good, Tone.warn, Tone.bad][fc.index],
            'Gallagher 2000 · ${male ? 'hombre' : 'mujer'}: sano ${fmt(fr!.lowBelow)}–${fmt(fr.overweightFrom)} %',
          ),
  );

  final fmiC = r.fmiClass;
  final normal = kellyNormalFmi(r.profile.sex);
  items.add(
    EvalItem(
      'Índice de masa grasa',
      fmt(r.bmiSplit.fmi),
      switch (fmiC) {
        FmiClass.normal => 'Normal',
        FmiClass.excess => 'Exceso leve',
        FmiClass.obese1 || FmiClass.obese2 || FmiClass.obese3 => 'Obesidad',
        _ => 'Déficit',
      },
      switch (fmiC) {
        FmiClass.normal => Tone.good,
        FmiClass.excess => Tone.warn,
        FmiClass.obese1 || FmiClass.obese2 || FmiClass.obese3 => Tone.bad,
        _ => Tone.low,
      },
      'Kelly 2009 · sano ${fmt(normal.min, 0)}–${fmt(normal.max, 0)} kg/m²',
    ),
  );

  final trunk = w.segmentalFat.trunk.percentOfStandard;
  items.add(
    EvalItem(
      'Grasa del tronco',
      '${fmt(trunk, 0)} %',
      trunk > 200 ? 'Muy alta' : (trunk > 160 ? 'Alta' : 'Normal'),
      trunk > 200 ? Tone.bad : (trunk > 160 ? Tone.warn : Tone.good),
      'vs. estándar de la báscula · 80–160 %',
    ),
  );

  final vat = r.visceralAreaCm2;
  items.add(
    vat == null
        ? EvalItem(
            'Grasa visceral',
            fmt(w.visceralFatLevel, 0),
            'Referencial',
            Tone.neutral,
            'índice del fabricante ≈ 0,5 × masa grasa; sin validación publicada. Agrega cintura y muslo en tu perfil para una estimación validada.',
          )
        : EvalItem(
            'Grasa visceral',
            '${fmt(vat, 0)} cm²',
            vat >= kVisceralRiskCm2 ? 'Elevada' : 'Normal',
            vat >= kVisceralRiskCm2 ? Tone.warn : Tone.good,
            'Samouda 2013 (cintura y muslo) · riesgo desde 100 cm² (JASSO)',
          ),
  );

  final smm = r.skeletalMuscle, smmR = w.skeletalMuscleRange;
  items.add(
    EvalItem(
      'Músculo esquelético',
      '${fmt(smm)} kg',
      smm > smmR.max ? 'Excelente' : (smm >= smmR.min ? 'Normal' : 'Bajo'),
      smm > smmR.max ? Tone.excellent : (smm >= smmR.min ? Tone.good : Tone.low),
      'tu rango ${fmt(smmR.min)}–${fmt(smmR.max)} kg',
    ),
  );

  items.add(
    EvalItem(
      'Índice muscular (ASMI)',
      fmt(r.asmi),
      r.lowMuscleMass ? 'Bajo' : 'Bueno',
      r.lowMuscleMass ? Tone.low : Tone.good,
      'EWGSOP2 · masa baja < ${fmt(ewgsop2LowAsmi(r.profile.sex))} kg/m² en ${male ? 'hombres' : 'mujeres'}',
    ),
  );

  final sym = r.armSymmetry < r.legSymmetry ? r.armSymmetry : r.legSymmetry;
  items.add(
    EvalItem(
      'Simetría muscular',
      '${fmt(sym)} %',
      sym >= 95 ? 'Equilibrada' : 'Desbalance',
      sym >= 95 ? Tone.good : Tone.warn,
      'izquierda vs. derecha, brazos y piernas',
    ),
  );
  return items;
}

class EvaluationCard extends StatelessWidget {
  const EvaluationCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final items = evaluationItems(report);
    return OhmCard(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.xs),
      child: Column(
        children: [
          for (final i in items) EvalRow(name: i.name, value: i.value, chip: StatusChip(i.status, i.tone), criterion: i.criterion),
          const EvalRow(
            name: 'Agua, proteína, minerales',
            value: '',
            chip: StatusChip('Estimados', Tone.neutral),
            criterion: 'derivan de la masa magra; no se evalúan por separado',
            divider: false,
          ),
        ],
      ),
    );
  }
}

/// Evidence-based target: same fat-free mass, body fat at the top of the
/// healthy range.
class ControlCard extends StatelessWidget {
  const ControlCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final t = r.healthyTarget();
    if (t == null) {
      return OhmCard(
        child: Text('El rango sano de grasa (Gallagher 2000) solo está definido entre 20 y 79 años.', style: Type.body.copyWith(color: c.textSecondary)),
      );
    }
    final atTarget = t.fatToLose <= 0.05;
    return OhmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Peso objetivo', style: Type.caption.copyWith(color: c.textSecondary)),
                    const SizedBox(height: Space.xs),
                    NumText(fmt(t.weight), unit: 'kg', size: 34),
                  ],
                ),
              ),
              if (!atTarget)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('Grasa a perder', style: Type.caption.copyWith(color: c.textSecondary)),
                    const SizedBox(height: Space.xs),
                    NumText(signed(-t.fatToLose), unit: 'kg', size: 22, color: c.low),
                  ],
                ),
            ],
          ),
          const SizedBox(height: Space.l),
          Divider(height: 1, color: c.line),
          const SizedBox(height: Space.l),
          Row(
            children: [
              Expanded(child: _kv(context, 'Masa magra', '${fmt(r.fatFreeMass)} kg', 'se mantiene')),
              Expanded(child: _kv(context, 'Grasa', '${fmt(r.fatPercent)} → ${fmt(t.fatPercent)} %', 'límite sano')),
            ],
          ),
          const SizedBox(height: Space.l),
          Text(
            atTarget
                ? 'Tu grasa ya está en rango sano: no necesitas bajar de peso. Mantén tu masa magra.'
                : 'Calculado manteniendo tu masa magra y llevando la grasa al límite superior del rango sano (Gallagher 2000).',
            style: Type.caption.copyWith(color: c.textTertiary, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _kv(BuildContext context, String k, String v, String note) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(k, style: Type.caption.copyWith(color: context.c.textSecondary)),
      const SizedBox(height: 2),
      Text(v, style: Type.num(15)),
      Text(note, style: Type.caption.copyWith(fontSize: 11, color: context.c.textTertiary)),
    ],
  );
}

class EnergyCard extends StatelessWidget {
  const EnergyCard({super.key, required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final p = r.proteinTarget;
    Widget term(String label, String value, {Color? color, double size = 17, CrossAxisAlignment align = CrossAxisAlignment.start}) => Column(
      crossAxisAlignment: align,
      children: [
        Text(label, style: Type.micro.copyWith(color: c.textSecondary)),
        const SizedBox(height: 2),
        Text(value, style: Type.num(size).copyWith(color: color ?? c.text)),
      ],
    );
    return OhmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              term('METABOLISMO BASAL', '${r.wla.bmr} kcal'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Space.m),
                child: Text('×', style: Type.num(15).copyWith(color: c.textTertiary)),
              ),
              term('ACTIVIDAD (PAL)', fmt(palFor(r.profile.activity), 2)),
            ],
          ),
          const SizedBox(height: Space.l),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('Gasto diario estimado', style: Type.body.copyWith(color: c.textSecondary)),
              const Spacer(),
              NumText('${r.dailyEnergy}', unit: 'kcal', size: 28, color: c.signalText),
            ],
          ),
          const SizedBox(height: Space.l),
          Divider(height: 1, color: c.line),
          const SizedBox(height: Space.l),
          Row(
            children: [
              Expanded(child: Text('Proteína recomendada', style: Type.body)),
              Text(p.min == p.max ? '${p.min} g/día' : '${p.min}–${p.max} g/día', style: Type.num(17)),
            ],
          ),
          const SizedBox(height: Space.m),
          Text(
            r.profile.activity == ActivityLevel.sedentary
                ? 'Gasto: FAO/OMS/UNU 2004 (TMB × PAL). Proteína: 0,8 g/kg (requerimiento diario recomendado). Estimaciones poblacionales, no una prescripción.'
                : 'Gasto: FAO/OMS/UNU 2004 (TMB × PAL). Proteína: 1,4–2,0 g/kg para personas que entrenan (ISSN 2017). Estimaciones poblacionales, no una prescripción.',
            style: Type.caption.copyWith(color: c.textTertiary),
          ),
          if (r.profile.activity == ActivityLevel.athlete) ...[
            const SizedBox(height: Space.m),
            Text(
              'En personas que entrenan fuerza, la bioimpedancia con ecuaciones generales tiende a sobrestimar la masa magra (Campa 2022). Interpreta la tendencia más que el valor absoluto.',
              style: Type.caption.copyWith(color: c.high),
            ),
          ],
        ],
      ),
    );
  }
}

class _Quality extends StatelessWidget {
  const _Quality({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    Widget item(bool ok, String text, [String? trailing]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.m),
      child: Row(
        children: [
          Icon(ok ? Icons.check_rounded : Icons.error_outline_rounded, size: 20, color: ok ? c.signalText : c.high),
          const SizedBox(width: Space.m),
          Expanded(child: Text(text, style: Type.body)),
          if (trailing != null) Text(trailing, style: Type.num(13, strong: false).copyWith(color: c.textSecondary)),
        ],
      ),
    );
    return OhmCard(
      padding: const EdgeInsets.symmetric(horizontal: Space.xl, vertical: Space.xs),
      child: Column(
        children: [
          item(
            r.measurement.hasImpedance,
            r.measurement.hasImpedance ? 'Contacto correcto con los 8 electrodos' : 'Sin impedancia: revisa el contacto con los electrodos',
          ),
          Divider(height: 1, color: c.line),
          item(
            !r.issues.contains(QualityIssue.reusedImpedance),
            r.issues.contains(QualityIssue.reusedImpedance)
                ? 'Impedancia reutilizada por la báscula (medición muy seguida)'
                : 'Impedancia nueva, no reutilizada',
          ),
          Divider(height: 1, color: c.line),
          item(
            !r.issues.contains(QualityIssue.weightJump),
            r.issues.contains(QualityIssue.weightJump)
                ? 'Cambio de peso inusual vs. la medición anterior: ¿suelo desnivelado?'
                : 'Peso coherente con tus mediciones recientes',
          ),
        ],
      ),
    );
  }
}

class _RawImpedance extends StatelessWidget {
  const _RawImpedance({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final z = report.measurement.impedances;
    if (z.length != 10) return const SizedBox.shrink();
    const names = ['Tronco', 'Brazo izq.', 'Brazo der.', 'Pierna izq.', 'Pierna der.'];
    return OhmCard(
      padding: EdgeInsets.zero,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: Space.xl),
          childrenPadding: const EdgeInsets.fromLTRB(Space.xl, 0, Space.xl, Space.l),
          iconColor: c.textSecondary,
          collapsedIconColor: c.textSecondary,
          title: Text('Impedancia por segmento (Ω)', style: Type.body),
          children: [
            Table(
              columnWidths: const {0: FlexColumnWidth(1.6)},
              children: [
                TableRow(
                  children: [
                    const SizedBox(),
                    Text(
                      '20 kHz',
                      textAlign: TextAlign.right,
                      style: Type.caption.copyWith(color: c.textSecondary),
                    ),
                    Text(
                      '100 kHz',
                      textAlign: TextAlign.right,
                      style: Type.caption.copyWith(color: c.textSecondary),
                    ),
                  ],
                ),
                for (var i = 0; i < 5; i++)
                  TableRow(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(names[i], style: Type.caption),
                      ),
                      Text(fmt(z[i]), textAlign: TextAlign.right, style: Type.num(13, strong: false)),
                      Text(fmt(z[i + 5]), textAlign: TextAlign.right, style: Type.num(13, strong: false)),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

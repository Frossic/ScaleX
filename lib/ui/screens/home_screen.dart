import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state.dart';
import '../../core/algorithms/evidence.dart';
import '../../core/analysis.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'measure_screen.dart';
import 'profile_form_screen.dart';
import 'result_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final profile = ref.watch(activeProfileProvider);
    if (profile == null) return const SizedBox.shrink();
    final reports = ref.watch(reportsProvider(profile.id!)).value ?? const <BodyReport>[];
    final withComp = reports.where((r) => r.hasComposition).toList();
    final latest = withComp.isNotEmpty ? withComp.first : (reports.isEmpty ? null : reports.first);

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(Space.l, MediaQuery.paddingOf(context).top + Space.xl, Space.l, 112),
          children: [
            _Header(profile: profile),
            const SizedBox(height: Space.l),
            if (latest == null)
              const _EmptyState()
            else ...[
              _HeroCard(report: latest, history: reports),
              if (latest.hasComposition) ...[
                const SizedBox(height: Space.s),
                _Tiles(report: latest),
                const SectionHeader('Composición', trailing: 'kg'),
                _CompositionMini(report: latest),
                if (withComp.length >= 2) ...[const SectionHeader('Últimas 4 semanas'), _TrendMini(reports: withComp)],
                const SectionHeader('Para hoy', trailing: 'según tu actividad'),
                _Today(report: latest),
              ],
            ],
          ],
        ),
        Positioned(
          left: Space.l,
          right: Space.l,
          bottom: Space.l,
          child: PrimaryButton(
            label: 'Medir ahora',
            icon: Icon(Icons.monitor_weight_outlined, color: c.onPrimaryButton),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MeasureScreen())),
          ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});
  final Profile profile;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(longDay(DateTime.now()).toUpperCase(), style: Type.overline.copyWith(color: c.textSecondary)),
              const SizedBox(height: Space.xs),
              Text('Hola, ${profile.name.split(' ').first}', style: Type.title),
            ],
          ),
        ),
        ProfileSwitcher(active: profile),
      ],
    );
  }
}

/// Avatar that opens a compact menu to switch profile or add a new one.
class ProfileSwitcher extends ConsumerWidget {
  const ProfileSwitcher({super.key, required this.active});
  final Profile active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final profiles = ref.watch(profilesProvider).value ?? const <Profile>[];
    Widget avatar(Profile p, {double r = 22, bool selected = false}) => CircleAvatar(
      radius: r,
      backgroundColor: selected ? c.signal.withValues(alpha: 0.2) : c.surfaceRaised,
      child: Text(
        p.initials,
        style: Type.caption.copyWith(fontWeight: FontWeight.w600, color: selected ? c.signalText : c.text),
      ),
    );
    return MenuAnchor(
      alignmentOffset: const Offset(-196, Space.s),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surfaceRaised),
        elevation: const WidgetStatePropertyAll(8),
        shadowColor: WidgetStatePropertyAll(Colors.black.withValues(alpha: 0.3)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.tile),
            side: BorderSide(color: c.lineStrong),
          ),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(Space.s)),
      ),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.s),
          child: Text('¿QUIÉN SE VA A PESAR?', style: Type.micro.copyWith(color: c.textTertiary)),
        ),
        for (final p in profiles)
          MenuItemButton(
            onPressed: () {
              HapticFeedback.selectionClick();
              ref.read(activeProfileIdProvider.notifier).select(p.id!);
            },
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(220, 52),
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            leadingIcon: avatar(p, r: 16, selected: p.id == active.id),
            trailingIcon: p.id == active.id ? Icon(Icons.check_rounded, size: 18, color: c.signalText) : null,
            child: Text(p.name, style: Type.body),
          ),
        Divider(height: Space.l, color: c.line),
        MenuItemButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileFormScreen())),
          style: MenuItemButton.styleFrom(
            minimumSize: const Size(220, 52),
            padding: const EdgeInsets.symmetric(horizontal: Space.m),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          leadingIcon: CircleAvatar(
            radius: 16,
            backgroundColor: c.inset,
            child: Icon(Icons.add_rounded, size: 18, color: c.text),
          ),
          child: Text('Agregar perfil', style: Type.body),
        ),
      ],
      builder: (context, controller, _) => Semantics(
        button: true,
        label: 'Perfil activo: ${active.name}. Cambiar perfil',
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.selectionClick();
            controller.isOpen ? controller.close() : controller.open();
          },
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: controller.isOpen ? c.signal : c.lineStrong, width: 1.5),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                avatar(active),
                if (profiles.length > 1)
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: c.surfaceRaised,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.lineStrong),
                      ),
                      child: Icon(Icons.unfold_more_rounded, size: 12, color: c.textSecondary),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return PanelCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.sensors_rounded, color: c.signal, size: 28),
          const SizedBox(height: Space.l),
          Text('Tu primera medición', style: Type.title.copyWith(color: c.panelText)),
          const SizedBox(height: Space.s),
          Text(
            'Enciende la báscula y súbete descalzo, sujetando los mangos. La app se conecta sola, le envía tu perfil y guarda el resultado en este teléfono.',
            style: Type.body.copyWith(color: c.panelTextSecondary),
          ),
          const SizedBox(height: Space.l),
          for (final tip in const ['En ayunas y después de ir al baño', 'Siempre a la misma hora', 'Pies y manos secos'])
            Padding(
              padding: const EdgeInsets.only(top: Space.s),
              child: Row(
                children: [
                  Icon(Icons.check_rounded, size: 18, color: c.signal),
                  const SizedBox(width: Space.m),
                  Text(tip, style: Type.body.copyWith(color: c.panelText)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.report, required this.history});
  final BodyReport report;
  final List<BodyReport> history;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final m = report.measurement;
    final bmi = report.wla.bmi;
    final prev = report.previous;
    final delta = prev == null ? null : report.weight - prev.weight;
    final ok = report.issues.isEmpty;
    final low = OhmColors.dark.low;
    return PanelCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: report))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Última medición · ${dayMonth(m.takenAt)} ${clock(m.takenAt)}', style: Type.caption.copyWith(color: c.panelTextSecondary)),
              ),
              Icon(ok ? Icons.check_rounded : Icons.info_outline_rounded, size: 16, color: ok ? c.signal : OhmColors.dark.high),
              const SizedBox(width: Space.xs),
              Text(ok ? 'Válida' : 'Revisar', style: Type.caption.copyWith(color: ok ? c.signal : OhmColors.dark.high)),
            ],
          ),
          const SizedBox(height: Space.l),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              NumText(fmt(report.weight), unit: 'kg', size: 64, color: c.panelText, unitColor: c.panelTextSecondary),
              const Spacer(),
              if (delta != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s, vertical: Space.xs),
                  decoration: BoxDecoration(color: low.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(8)),
                  child: Text('${signed(delta)} kg', style: Type.num(13, strong: false).copyWith(color: low)),
                ),
            ],
          ),
          if (prev != null)
            Padding(
              padding: const EdgeInsets.only(top: Space.xs),
              child: Text('vs. ${dayMonth(prev.measurement.takenAt)}', style: Type.caption.copyWith(color: c.panelTextSecondary)),
            ),
          const SizedBox(height: Space.xl),
          Row(
            children: [
              Text('IMC', style: Type.caption.copyWith(color: c.panelTextSecondary)),
              if (report.bmiInflatedByMuscle) ...[
                const SizedBox(width: Space.s),
                Text('· elevado en parte por músculo', style: Type.caption.copyWith(color: c.panelTextSecondary)),
              ],
              const Spacer(),
              Text(fmt(bmi), style: Type.num(13, strong: false).copyWith(color: c.panelText)),
            ],
          ),
          const SizedBox(height: Space.s),
          RangeRuler(
            bands: [
              (18.5, low.withValues(alpha: 0.45)),
              (6.5, c.signal.withValues(alpha: 0.5)),
              (5, OhmColors.dark.high.withValues(alpha: 0.5)),
              (10, OhmColors.dark.critical.withValues(alpha: 0.5)),
            ],
            value: (bmi / 40).clamp(0, 1),
            markerColor: c.panelText,
            backdrop: c.panel,
            labelColor: c.panelTextSecondary,
            labels: const ['0', '18,5', '25', '30', '40'],
          ),
        ],
      ),
    );
  }
}

class _Tiles extends StatelessWidget {
  const _Tiles({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final fc = report.fatClass;
    final (fatText, fatColor) = switch (fc) {
      FatClass.low => ('bajo', c.low),
      FatClass.healthy => ('sano', c.signalText),
      FatClass.overweight => ('elevado', c.high),
      FatClass.obese => ('muy alto', c.critical),
      null => ('—', c.textSecondary),
    };
    final smmR = report.wla.skeletalMuscleRange;
    final smm = report.skeletalMuscle;
    final (smmText, smmColor) = smm > smmR.max ? ('excelente', c.signalText) : (smm >= smmR.min ? ('normal', c.signalText) : ('bajo', c.low));
    final vat = report.visceralAreaCm2;
    Widget tile(String label, String value, String unit, String status, Color sc) => Expanded(
      child: OhmCard(
        radius: Radii.tile,
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Type.caption.copyWith(color: c.textSecondary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: Space.s),
            NumText(value, unit: unit, size: 22),
            const SizedBox(height: Space.s),
            Text(status, style: Type.caption.copyWith(color: sc)),
          ],
        ),
      ),
    );
    return Row(
      children: [
        tile('Grasa', fmt(report.fatPercent), '%', fatText, fatColor),
        const SizedBox(width: Space.s),
        tile('Músculo esq.', fmt(smm), 'kg', smmText, smmColor),
        const SizedBox(width: Space.s),
        vat != null
            ? tile('Visceral', fmt(vat, 0), 'cm²', vat >= kVisceralRiskCm2 ? 'elevada' : 'normal', vat >= kVisceralRiskCm2 ? c.high : c.signalText)
            : tile('Visceral', fmt(report.wla.visceralFatLevel, 0), '', 'referencial', c.textSecondary),
      ],
    );
  }
}

class _CompositionMini extends StatelessWidget {
  const _CompositionMini({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final r = report;
    final parts = [('Grasa', r.fatMass, c.fat), ('Agua', r.water, c.water), ('Proteína', r.protein, c.protein), ('Minerales', r.mineral, c.mineral)];
    return OhmCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ResultScreen(report: r))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StackBar(parts: [for (final p in parts) (p.$2, p.$3)], height: 24, semanticLabel: parts.map((p) => '${p.$1} ${fmt(p.$2)} kilos').join(', ')),
          const SizedBox(height: Space.l),
          Row(
            children: [
              for (final p in parts)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: p.$3, borderRadius: BorderRadius.circular(2)),
                          ),
                          const SizedBox(width: Space.xs + 2),
                          Flexible(
                            child: Text(
                              p.$1,
                              style: Type.caption.copyWith(color: c.textSecondary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.xs),
                      Text(fmt(p.$2), style: Type.num(17)),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Weight, body-fat % and skeletal-muscle kg sparklines over the last 28 days.
class _TrendMini extends StatelessWidget {
  const _TrendMini({required this.reports});
  final List<BodyReport> reports;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final since = DateTime.now().subtract(const Duration(days: 28));
    final recent = reports.where((r) => r.measurement.takenAt.isAfter(since) && !r.measurement.reusedImpedance).toList().reversed.toList();
    Widget spark(String label, List<double> values, String unit, Color color, {bool goodWhenUp = false}) {
      final change = values.length >= 2 ? roundedDiff(values.last, values.first) : null;
      final changeColor = change == null || change == 0
          ? c.textTertiary
          : goodWhenUp
          ? (change > 0 ? c.signalText : c.high)
          : (change < 0 ? c.low : c.high);
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Type.caption.copyWith(color: c.textSecondary)),
            const SizedBox(height: Space.xs),
            Text(
              change == null ? '—' : '${signed(change)} $unit',
              style: Type.num(16).copyWith(color: changeColor),
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
            ),
            const SizedBox(height: Space.m),
            SizedBox(
              height: 44,
              child: values.length < 2 ? null : CustomPaint(size: Size.infinite, painter: _SparkPainter(values, color, c.surface)),
            ),
          ],
        ),
      );
    }

    return OhmCard(
      child: recent.length < 2
          ? Text('Necesitas al menos 2 mediciones en las últimas 4 semanas para ver la tendencia.', style: Type.caption.copyWith(color: c.textSecondary))
          : Row(
              children: [
                spark('Peso', [for (final r in recent) r.weight], 'kg', c.text),
                const SizedBox(width: Space.l),
                spark('Grasa', [for (final r in recent) r.fatPercent], '%', c.fat),
                const SizedBox(width: Space.l),
                spark('Músculo', [for (final r in recent) r.skeletalMuscle], 'kg', c.protein, goodWhenUp: true),
              ],
            ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.values, this.color, this.bg);
  final List<double> values;
  final Color color, bg;

  @override
  void paint(Canvas canvas, Size size) {
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    final span = math.max(hi - lo, 0.4);
    Offset at(int i) => Offset(size.width * i / (values.length - 1), size.height - 4 - (values[i] - lo) / span * (size.height - 8));
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i);
      final mx = (a.dx + b.dx) / 2;
      path.cubicTo(mx, a.dy, mx, b.dy, b.dx, b.dy);
    }
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.18), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );
    final end = at(values.length - 1);
    canvas.drawCircle(end, 4.5, Paint()..color = bg);
    canvas.drawCircle(end, 3, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.values != values || old.color != color;
}

class _Today extends StatelessWidget {
  const _Today({required this.report});
  final BodyReport report;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final p = report.proteinTarget;
    Widget item(IconData icon, String label, String value, String unit) => Expanded(
      child: OhmCard(
        radius: Radii.tile,
        padding: const EdgeInsets.all(Space.l),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: c.signalText),
            const SizedBox(height: Space.m),
            Text(label, style: Type.caption.copyWith(color: c.textSecondary)),
            const SizedBox(height: Space.xs),
            NumText(value, unit: unit, size: 22),
          ],
        ),
      ),
    );
    return Row(
      children: [
        item(Icons.local_fire_department_outlined, 'Gasto diario', '${report.dailyEnergy}', 'kcal'),
        const SizedBox(width: Space.s),
        item(Icons.egg_alt_outlined, 'Proteína', p.min == p.max ? '${p.min}' : '${p.min}–${p.max}', 'g'),
      ],
    );
  }
}

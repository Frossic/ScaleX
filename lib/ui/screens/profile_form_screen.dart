import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state.dart';
import '../../core/algorithms/evidence.dart';
import '../../core/algorithms/wla37.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import '../widgets/date_wheel_picker.dart';

const _activityInfo = {
  ActivityLevel.sedentary: ('Sedentario', 'Trabajo sentado, sin ejercicio regular'),
  ActivityLevel.active: ('Activo', 'Trabajo sentado y ~1 h diaria de ejercicio moderado, o trabajo de pie'),
  ActivityLevel.veryActive: ('Muy activo', '2 h diarias de ejercicio intenso o trabajo físico pesado'),
  ActivityLevel.athlete: ('Deportista', 'Entrenamiento de fuerza o competitivo, 5+ días por semana'),
};

class ProfileFormScreen extends ConsumerStatefulWidget {
  const ProfileFormScreen({super.key, this.existing, this.isOnboarding = false});
  final Profile? existing;
  final bool isOnboarding;

  @override
  ConsumerState<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends ConsumerState<ProfileFormScreen> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late int? _heightCm = widget.existing?.heightCm;
  late final _waist = TextEditingController(text: widget.existing?.waistCm == null ? '' : fmt(widget.existing!.waistCm!));
  late final _thigh = TextEditingController(text: widget.existing?.thighCm == null ? '' : fmt(widget.existing!.thighCm!));
  late Sex _sex = widget.existing?.sex ?? Sex.male;
  late DateTime? _birth = widget.existing?.birthDate;
  late ActivityLevel _activity = widget.existing?.activity ?? ActivityLevel.active;
  String? _error;

  double? _num(TextEditingController t) => double.tryParse(t.text.trim().replaceAll(',', '.'));

  Future<void> _save() async {
    final h = _heightCm;
    if (_name.text.trim().isEmpty || _birth == null || h == null || h < 50 || h > 250) {
      setState(() => _error = 'Completa nombre, fecha de nacimiento y una altura válida en centímetros.');
      return;
    }
    final waist = _num(_waist), thigh = _num(_thigh);
    final changedTape = waist != widget.existing?.waistCm || thigh != widget.existing?.thighCm;
    HapticFeedback.mediumImpact();
    await ref
        .read(profilesProvider.notifier)
        .save(
          Profile(
            id: widget.existing?.id,
            name: _name.text.trim(),
            sex: _sex,
            birthDate: _birth!,
            heightCm: h,
            activity: _activity,
            scaleUserId: widget.existing?.scaleUserId ?? 0,
            waistCm: waist,
            thighCm: thigh,
            circumferencesDate: (waist != null && thigh != null) ? (changedTape ? DateTime.now() : widget.existing?.circumferencesDate) : null,
          ),
        );
    if (mounted && !widget.isOnboarding) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    InputDecoration deco(String label, {String? suffix, String? helper}) => InputDecoration(
      labelText: label,
      suffixText: suffix,
      helperText: helper,
      helperMaxLines: 3,
      filled: true,
      fillColor: c.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Radii.control),
        borderSide: BorderSide(color: c.signal, width: 1.5),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.l, Space.l, Space.xxl),
          children: [
            Row(
              children: [
                if (!widget.isOnboarding) ...[
                  RoundIconButton(icon: Icons.close_rounded, label: 'Cancelar', onPressed: () => Navigator.of(context).pop()),
                  const SizedBox(width: Space.m),
                ],
                Text(widget.existing == null ? (widget.isOnboarding ? 'Crea tu perfil' : 'Nuevo perfil') : 'Editar perfil', style: Type.title),
              ],
            ),
            if (widget.isOnboarding) ...[
              const SizedBox(height: Space.m),
              Text(
                'La báscula necesita tu altura, edad y sexo para calcular tu composición. Todo queda en este teléfono.',
                style: Type.body.copyWith(color: c.textSecondary),
              ),
            ],
            const SizedBox(height: Space.xl),
            TextField(controller: _name, textCapitalization: TextCapitalization.words, decoration: deco('Nombre')),
            const SizedBox(height: Space.l),
            Text('Sexo biológico · lo usan las fórmulas', style: Type.caption.copyWith(color: c.textSecondary)),
            const SizedBox(height: Space.s),
            SegmentedButton<Sex>(
              segments: const [
                ButtonSegment(value: Sex.male, label: Text('Hombre')),
                ButtonSegment(value: Sex.female, label: Text('Mujer')),
              ],
              selected: {_sex},
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                selectedBackgroundColor: c.lineStrong,
                selectedForegroundColor: c.text,
                foregroundColor: c.textSecondary,
                side: BorderSide(color: c.lineStrong),
              ),
              onSelectionChanged: (s) => setState(() => _sex = s.first),
            ),
            const SizedBox(height: Space.l),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.control),
                    onTap: () async {
                      final now = DateTime.now();
                      final d = await showDateWheel(
                        context,
                        title: 'Fecha de nacimiento',
                        initial: _birth ?? DateTime(now.year - 30, 1, 1),
                        first: DateTime(1920),
                        last: now,
                        caption: (d) {
                          var age = now.year - d.year;
                          if (now.month < d.month || (now.month == d.month && now.day < d.day)) age--;
                          return '$age años';
                        },
                      );
                      if (d != null) setState(() => _birth = d);
                    },
                    child: InputDecorator(
                      decoration: deco('Nacimiento'),
                      child: Text(
                        _birth == null ? ' ' : '${_birth!.day.toString().padLeft(2, '0')}/${_birth!.month.toString().padLeft(2, '0')}/${_birth!.year}',
                        style: Type.num(17, strong: false),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(Radii.control),
                    onTap: () async {
                      final v = await showNumberWheel(
                        context,
                        title: 'Estatura',
                        initial: _heightCm ?? (_sex == Sex.male ? 172 : 160),
                        min: 50,
                        max: 230,
                        unit: 'cm',
                        caption: (cm) => '${(cm / 100).toStringAsFixed(2).replaceAll('.', ',')} m',
                      );
                      if (v != null) setState(() => _heightCm = v);
                    },
                    child: InputDecorator(
                      decoration: deco('Estatura'),
                      child: Text(_heightCm == null ? ' ' : '$_heightCm cm', style: Type.num(17, strong: false)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: Space.l),
            _ActivityField(value: _activity, onChanged: (a) => setState(() => _activity = a)),
            const SectionHeader('Medidas con cinta (opcional)'),
            Text(
              'Con cintura y muslo la app estima tu grasa visceral con una ecuación validada contra tomografía (Samouda 2013), en vez del índice sin respaldo de la báscula. Actualízalas cada 2–4 semanas.',
              style: Type.caption.copyWith(color: c.textSecondary, height: 1.5),
            ),
            const SizedBox(height: Space.l),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _waist,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: Type.num(17, strong: false),
                    decoration: deco('Cintura', suffix: 'cm', helper: 'Entre la última costilla y la cresta de la cadera'),
                  ),
                ),
                const SizedBox(width: Space.s),
                Expanded(
                  child: TextField(
                    controller: _thigh,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: Type.num(17, strong: false),
                    decoration: deco('Muslo', suffix: 'cm', helper: 'Justo bajo el pliegue del glúteo, de pie'),
                  ),
                ),
              ],
            ),
            if (_error != null) ...[const SizedBox(height: Space.l), Text(_error!, style: Type.caption.copyWith(color: c.critical))],
            const SizedBox(height: Space.xxl),
            PrimaryButton(label: 'Guardar perfil', height: 56, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _ActivityField extends StatelessWidget {
  const _ActivityField({required this.value, required this.onChanged});
  final ActivityLevel value;
  final ValueChanged<ActivityLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(c.surfaceRaised),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.tile),
            side: BorderSide(color: c.lineStrong),
          ),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(Space.s)),
      ),
      alignmentOffset: const Offset(0, Space.s),
      menuChildren: [
        for (final a in ActivityLevel.values)
          MenuItemButton(
            onPressed: () => onChanged(a),
            style: MenuItemButton.styleFrom(
              minimumSize: const Size(320, 64),
              padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: Space.m),
              backgroundColor: a == value ? c.signal.withValues(alpha: 0.08) : null,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: SizedBox(
              width: 300,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_activityInfo[a]!.$1, style: Type.body.copyWith(color: a == value ? c.signalText : c.text)),
                        const SizedBox(height: 2),
                        Text(_activityInfo[a]!.$2, style: Type.caption.copyWith(color: c.textSecondary)),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.m),
                  Text(fmt(palFor(a), 2), style: Type.num(13, strong: false).copyWith(color: a == value ? c.signalText : c.textTertiary)),
                ],
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.m, Space.s, Space.m, Space.xs),
          child: SizedBox(
            width: 300,
            child: Text(
              'Nivel de actividad física (PAL) según FAO/OMS/UNU 2004. Ajusta tu gasto diario y tu proteína recomendada; no altera el % de grasa.',
              style: Type.micro.copyWith(color: c.textTertiary, letterSpacing: 0),
            ),
          ),
        ),
      ],
      builder: (context, controller, _) => InkWell(
        borderRadius: BorderRadius.circular(Radii.control),
        onTap: () => controller.isOpen ? controller.close() : controller.open(),
        child: InputDecorator(
          isFocused: controller.isOpen,
          decoration: InputDecoration(
            labelText: 'Nivel de actividad física',
            filled: true,
            fillColor: c.surface,
            suffixIcon: Icon(controller.isOpen ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.textSecondary),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Radii.control),
              borderSide: BorderSide(color: c.lineStrong),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(Radii.control),
              borderSide: BorderSide(color: c.signal, width: 1.5),
            ),
          ),
          child: Text(_activityInfo[value]!.$1, style: Type.body),
        ),
      ),
    );
  }
}

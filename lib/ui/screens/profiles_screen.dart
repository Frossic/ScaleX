import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state.dart';
import '../../core/algorithms/wla37.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'profile_form_screen.dart';
import 'result_screen.dart' show activityName;

/// Manual profile selection: the active profile is the one sent to the scale.
class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.c;
    final profiles = ref.watch(profilesProvider).value ?? const <Profile>[];
    final active = ref.watch(activeProfileProvider);
    return ListView(
      padding: EdgeInsets.fromLTRB(Space.l, MediaQuery.paddingOf(context).top + Space.xl, Space.l, Space.xxl),
      children: [
        Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: Space.s),
                child: Text('Perfiles', style: Type.headline),
              ),
            ),
            RoundIconButton(
              icon: Icons.person_add_alt_rounded,
              label: 'Nuevo perfil',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileFormScreen())),
            ),
          ],
        ),
        const SizedBox(height: Space.s),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Space.s),
          child: Text(
            'Elige quién se va a pesar antes de medir. Cada perfil tiene su propio historial y su propia memoria en la báscula.',
            style: Type.caption.copyWith(color: c.textSecondary),
          ),
        ),
        const SizedBox(height: Space.xl),
        for (final p in profiles) ...[
          OhmCard(
            radius: Radii.tile,
            color: p.id == active?.id ? c.signal.withValues(alpha: 0.06) : null,
            padding: const EdgeInsets.all(Space.l),
            onTap: () {
              HapticFeedback.selectionClick();
              ref.read(activeProfileIdProvider.notifier).select(p.id!);
            },
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: p.id == active?.id ? c.signal.withValues(alpha: 0.18) : c.surfaceRaised,
                  child: Text(
                    p.initials,
                    style: Type.caption.copyWith(fontWeight: FontWeight.w600, color: p.id == active?.id ? c.signalText : c.text),
                  ),
                ),
                const SizedBox(width: Space.l),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, style: Type.label),
                      const SizedBox(height: 2),
                      Text(
                        '${p.sex == Sex.male ? 'Hombre' : 'Mujer'} · ${p.ageAt(DateTime.now())} años · ${p.heightCm} cm · ${activityName(p.activity)}'
                        '${p.waistCm != null ? ' · cintura ${fmt(p.waistCm!)}' : ''}',
                        style: Type.caption.copyWith(color: c.textSecondary),
                      ),
                    ],
                  ),
                ),
                if (p.id == active?.id) Icon(Icons.check_circle_rounded, color: c.signalText),
                IconButton(
                  tooltip: 'Editar ${p.name}',
                  icon: Icon(Icons.edit_outlined, color: c.textSecondary),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProfileFormScreen(existing: p))),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.s),
        ],
      ],
    );
  }
}

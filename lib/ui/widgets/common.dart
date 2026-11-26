import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';

class OhmCard extends StatelessWidget {
  const OhmCard({super.key, required this.child, this.padding = const EdgeInsets.all(Space.xl), this.radius = Radii.card, this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: c.line),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: c.isLight
            ? [
                BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8), spreadRadius: -8),
                BoxShadow(color: c.shadow.withValues(alpha: 0.06), blurRadius: 2, offset: const Offset(0, 1)),
              ]
            : null,
      ),
      child: Material(
        color: color ?? c.surface,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

/// Dark "instrument panel" used for hero cards in both themes; children use
/// the `panel*` color tokens.
class PanelCard extends StatelessWidget {
  const PanelCard({super.key, required this.child, this.padding = const EdgeInsets.all(Space.xl), this.onTap, this.glow = true});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final body = Padding(padding: padding, child: child);
    return Container(
      decoration: BoxDecoration(
        color: c.panel,
        borderRadius: BorderRadius.circular(Radii.hero),
        border: Border.all(color: c.panelLine),
        gradient: glow
            ? RadialGradient(center: const Alignment(1.1, -1.1), radius: 1.25, colors: [c.signal.withValues(alpha: 0.13), c.panel], stops: const [0, 0.62])
            : null,
        boxShadow: c.isLight ? [BoxShadow(color: c.shadow.withValues(alpha: 0.35), blurRadius: 32, offset: const Offset(0, 14), spreadRadius: -10)] : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: onTap == null
            ? body
            : InkWell(
                borderRadius: BorderRadius.circular(Radii.hero),
                onTap: () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
                child: body,
              ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing});
  final String title;
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Space.s, Space.xxl, Space.s, Space.m),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(header: true, child: Text(title, style: Type.label)),
        ),
        if (trailing != null) Text(trailing!, style: Type.caption.copyWith(color: context.c.textSecondary)),
      ],
    ),
  );
}

/// Number + unit, in tabular mono.
class NumText extends StatelessWidget {
  const NumText(this.value, {super.key, this.unit, this.size = 22, this.color, this.unitColor});
  final String value;
  final String? unit;
  final double size;
  final Color? color, unitColor;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: value,
          style: Type.num(size).copyWith(color: color ?? context.c.text),
        ),
        if (unit != null)
          TextSpan(
            text: ' $unit',
            style: Type.caption.copyWith(fontSize: (size * 0.42).clamp(13, 22), color: unitColor ?? context.c.textSecondary),
          ),
      ],
    ),
  );
}

enum Tone { good, excellent, neutral, warn, bad, low, info }

class StatusChip extends StatelessWidget {
  const StatusChip(this.text, this.tone, {super.key});
  final String text;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (fg, bg, border) = switch (tone) {
      Tone.excellent => (c.onSignal, c.signal, null),
      Tone.good => (c.signalText, c.signal.withValues(alpha: 0.12), null),
      Tone.warn => (c.high, c.high.withValues(alpha: 0.14), null),
      Tone.bad => (c.critical, c.critical.withValues(alpha: 0.14), null),
      Tone.low => (c.low, c.low.withValues(alpha: 0.12), null),
      Tone.neutral || Tone.info => (c.textSecondary, Colors.transparent, c.lineStrong),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.chip),
        border: border == null ? null : Border.all(color: border),
      ),
      child: Text(text, style: Type.caption.copyWith(color: fg)),
    );
  }
}

/// "MEDIDO" / "ESTIMADO" provenance tag.
class ProvenanceTag extends StatelessWidget {
  const ProvenanceTag({super.key, required this.measured});
  final bool measured;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: measured ? c.signal.withValues(alpha: 0.35) : c.lineStrong),
      ),
      child: Text(measured ? 'MEDIDO' : 'ESTIMADO', style: Type.micro.copyWith(color: measured ? c.signalText : c.textSecondary)),
    );
  }
}

/// A banded ruler with a marker, e.g. low / standard / high.
class RangeRuler extends StatelessWidget {
  const RangeRuler({super.key, required this.bands, required this.value, required this.markerColor, this.labels, this.backdrop, this.labelColor});

  /// (weight, color) for each band, left to right.
  final List<(double, Color)> bands;

  /// Marker position, 0..1.
  final double value;
  final Color markerColor;
  final List<String>? labels;

  /// Color behind the ruler (for the marker's cut-out); defaults to surface.
  final Color? backdrop;
  final Color? labelColor;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 16,
          child: LayoutBuilder(
            builder: (context, box) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 6,
                    height: 4,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < bands.length; i++) ...[
                          if (i > 0) const SizedBox(width: 2),
                          Expanded(
                            flex: (bands[i].$1 * 100).round(),
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: bands[i].$2, borderRadius: BorderRadius.circular(2)),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    left: (value.clamp(0.0, 1.0) * box.maxWidth) - 1,
                    top: 0,
                    width: 2,
                    height: 16,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: markerColor,
                        borderRadius: BorderRadius.circular(1),
                        boxShadow: [BoxShadow(color: backdrop ?? c.surface, spreadRadius: 3)],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        if (labels != null) ...[
          const SizedBox(height: Space.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (final l in labels!) Text(l, style: Type.num(13, strong: false).copyWith(color: labelColor ?? c.textTertiary))],
          ),
        ],
      ],
    );
  }
}

/// Horizontal stacked composition bar.
class StackBar extends StatelessWidget {
  const StackBar({super.key, required this.parts, this.height = 32, this.semanticLabel});
  final List<(double, Color)> parts;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    image: true,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < parts.length; i++) ...[
              if (i > 0) const SizedBox(width: 2),
              Expanded(
                flex: (parts[i].$1 * 100).round().clamp(1, 1 << 30),
                child: ColoredBox(color: parts[i].$2),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.icon, this.height = 64});
  final String label;
  final VoidCallback? onPressed;
  final Widget? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return SizedBox(
      height: height,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: c.primaryButton,
          foregroundColor: c.onPrimaryButton,
          shape: const StadiumBorder(),
          textStyle: Type.label,
        ),
        onPressed: onPressed == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                onPressed!();
              },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[icon!, const SizedBox(width: Space.m)],
            Text(label),
          ],
        ),
      ),
    );
  }
}

class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.label, required this.onPressed});
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.surface,
        shape: CircleBorder(side: BorderSide(color: c.lineStrong)),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 20, color: c.text)),
        ),
      ),
    );
  }
}

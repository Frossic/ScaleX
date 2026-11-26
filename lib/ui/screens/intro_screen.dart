import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import '../widgets/brand.dart';

/// Branded opening: the mark assembles, then name and tagline fade in.
/// Always on the dark graphite ground to continue the native splash.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _ac = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (MediaQuery.of(context).disableAnimations) {
        _ac.value = 1;
        Future.delayed(const Duration(milliseconds: 700), widget.onDone);
      } else {
        _ac.forward().whenComplete(widget.onDone);
      }
    });
  }

  @override
  void dispose() {
    _ac.dispose();
    super.dispose();
  }

  double _phase(double a, double b) => Curves.easeOutCubic.transform(((_ac.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    const dark = OhmColors.dark;
    return Scaffold(
      backgroundColor: dark.ground,
      body: AnimatedBuilder(
        animation: _ac,
        builder: (context, _) {
          final markT = (_ac.value / 0.6).clamp(0.0, 1.0);
          final name = _phase(0.45, 0.7);
          final tag = _phase(0.6, 0.85);
          return Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.15),
                      radius: 0.55,
                      colors: [Color.lerp(dark.ground, dark.signal, 0.06 * name)!, dark.ground],
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedScaleXMark(t: markT, size: 112),
                    const SizedBox(height: Space.xxl),
                    Opacity(
                      opacity: name,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - name)),
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'Scale',
                                style: Type.headline.copyWith(fontSize: 40, color: dark.text, letterSpacing: -1),
                              ),
                              TextSpan(
                                text: 'X',
                                style: Type.headline.copyWith(fontSize: 40, color: dark.signal, letterSpacing: -1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.m),
                    Opacity(
                      opacity: tag,
                      child: Text(
                        'Tu composición corporal,\nmedida con precisión.',
                        textAlign: TextAlign.center,
                        style: Type.body.copyWith(fontSize: 17, color: dark.textSecondary, height: 1.45),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: MediaQuery.paddingOf(context).bottom + Space.xxl,
                child: Opacity(
                  opacity: tag,
                  child: Text(
                    '8 ELECTRODOS · SIN CUENTA · SIN NUBE',
                    textAlign: TextAlign.center,
                    style: Type.micro.copyWith(color: dark.textTertiary, letterSpacing: 1.6),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

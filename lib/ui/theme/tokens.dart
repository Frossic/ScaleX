import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Semantic colors of the "precision instrument" design. One accent (signal
/// lime); low/high states use blue/amber so they also differ in lightness.
/// The "panel" tokens are the dark instrument panel used for hero cards in
/// both themes, so the brand reads the same in light mode.
@immutable
class OhmColors extends ThemeExtension<OhmColors> {
  const OhmColors({
    required this.ground,
    required this.surface,
    required this.surfaceRaised,
    required this.inset,
    required this.line,
    required this.lineStrong,
    required this.text,
    required this.textSecondary,
    required this.textTertiary,
    required this.signal,
    required this.onSignal,
    required this.signalText,
    required this.low,
    required this.high,
    required this.critical,
    required this.fat,
    required this.water,
    required this.protein,
    required this.mineral,
    required this.primaryButton,
    required this.onPrimaryButton,
    required this.panel,
    required this.panelLine,
    required this.panelText,
    required this.panelTextSecondary,
    required this.shadow,
  });

  final Color ground, surface, surfaceRaised, inset, line, lineStrong;
  final Color text, textSecondary, textTertiary;
  final Color signal, onSignal, signalText;
  final Color low, high, critical;
  final Color fat, water, protein, mineral;
  final Color primaryButton, onPrimaryButton;
  final Color panel, panelLine, panelText, panelTextSecondary;

  /// Tinted drop shadow; transparent in dark mode.
  final Color shadow;

  bool get isLight => ground.computeLuminance() > 0.5;

  static const dark = OhmColors(
    ground: Color(0xFF0B0C0E),
    surface: Color(0xFF141619),
    surfaceRaised: Color(0xFF1B1E22),
    inset: Color(0xFF0F1113),
    line: Color(0xFF1F2226),
    lineStrong: Color(0xFF2E3238),
    text: Color(0xFFF3F2EE),
    textSecondary: Color(0xFF9EA3AA),
    textTertiary: Color(0xFF7C828A),
    signal: Color(0xFFC6F34A),
    onSignal: Color(0xFF0B0C0E),
    signalText: Color(0xFFC6F34A),
    low: Color(0xFF6EA8FF),
    high: Color(0xFFFFB547),
    critical: Color(0xFFFF8A6B),
    fat: Color(0xFFFFB547),
    water: Color(0xFF6EA8FF),
    protein: Color(0xFFC6F34A),
    mineral: Color(0xFFB5BAC0),
    primaryButton: Color(0xFFC6F34A),
    onPrimaryButton: Color(0xFF0B0C0E),
    panel: Color(0xFF141619),
    panelLine: Color(0xFF23271F),
    panelText: Color(0xFFF3F2EE),
    panelTextSecondary: Color(0xFF9EA3AA),
    shadow: Color(0x00000000),
  );

  static const light = OhmColors(
    ground: Color(0xFFEFF0EA),
    surface: Color(0xFFFFFFFF),
    surfaceRaised: Color(0xFFFFFFFF),
    inset: Color(0xFFF2F3EC),
    line: Color(0xFFE3E5DC),
    lineStrong: Color(0xFFD3D6CB),
    text: Color(0xFF14160F),
    textSecondary: Color(0xFF575C52),
    textTertiary: Color(0xFF6A6F64),
    signal: Color(0xFFB4E033),
    onSignal: Color(0xFF14160F),
    signalText: Color(0xFF3D5A00),
    low: Color(0xFF1F5FCC),
    high: Color(0xFFA55A00),
    critical: Color(0xFFC0381A),
    fat: Color(0xFFF0A23A),
    water: Color(0xFF4F86F0),
    protein: Color(0xFF9CCB2A),
    mineral: Color(0xFFA3A89C),
    primaryButton: Color(0xFFC6F34A),
    onPrimaryButton: Color(0xFF14160F),
    panel: Color(0xFF15170F),
    panelLine: Color(0xFF2A3020),
    panelText: Color(0xFFF4F5EE),
    panelTextSecondary: Color(0xFFA6AB9E),
    shadow: Color(0x1A3B4220),
  );

  @override
  OhmColors copyWith() => this;

  @override
  OhmColors lerp(OhmColors? other, double t) => t < 0.5 ? this : (other ?? this);
}

/// 4/8-point spacing and radii.
abstract final class Space {
  static const xs = 4.0, s = 8.0, m = 12.0, l = 16.0, xl = 24.0, xxl = 32.0, xxxl = 40.0;
}

abstract final class Radii {
  static const chip = 10.0, control = 16.0, tile = 20.0, card = 24.0, hero = 28.0;
}

/// Type scale: 4 sizes for text (13/15/17/22) plus display sizes for numbers.
abstract final class Type {
  static const _sans = 'Geist';
  static const _mono = 'GeistMono';

  static TextStyle _t(double size, {bool strong = false, double height = 1.35, String family = _sans}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    height: height,
    fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
    fontVariations: [FontVariation('wght', strong ? 600 : 400)],
    letterSpacing: size >= 22 ? -0.2 : 0,
  );

  static final caption = _t(13);
  static final body = _t(15, height: 1.5);
  static final label = _t(17, strong: true);
  static final title = _t(22, strong: true);
  static final headline = _t(28, strong: true, height: 1.15);
  static final overline = _t(13).copyWith(letterSpacing: 1.0);
  static final micro = _t(11).copyWith(letterSpacing: 0.8);

  /// Tabular monospaced numbers.
  static TextStyle num(double size, {bool strong = true}) =>
      _t(size, strong: strong, height: 1.1, family: _mono).copyWith(fontFeatures: const [FontFeature.tabularFigures()], letterSpacing: -0.02 * size);
}

extension OhmTheme on BuildContext {
  OhmColors get c => Theme.of(this).extension<OhmColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? OhmColors.dark : OhmColors.light;
  final base = ThemeData(brightness: brightness, useMaterial3: true, fontFamily: 'Geist');
  return base.copyWith(
    scaffoldBackgroundColor: c.ground,
    colorScheme: base.colorScheme.copyWith(
      primary: c.signalText,
      onPrimary: c.surface,
      surface: c.surface,
      onSurface: c.text,
      secondary: c.signal,
      error: c.critical,
    ),
    textTheme: base.textTheme.apply(bodyColor: c.text, displayColor: c.text, fontFamily: 'Geist'),
    splashFactory: InkSparkle.splashFactory,
    dividerColor: c.line,
    extensions: [c],
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.signalText, selectionHandleColor: c.signalText),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: PredictiveBackPageTransitionsBuilder(), TargetPlatform.iOS: CupertinoPageTransitionsBuilder()},
    ),
  );
}

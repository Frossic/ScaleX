// Renders key screens to PNG (test/goldens/) with the real fonts and the
// user's measurement of 28 oct, to review layout without a device.
// Regenerate with: flutter test --update-goldens test/screens_render_test.dart

import 'dart:io';

import 'package:bodyscale/app/state.dart';
import 'package:bodyscale/core/algorithms/evidence.dart';
import 'package:bodyscale/core/algorithms/wla37.dart';
import 'package:bodyscale/core/analysis.dart';
import 'package:bodyscale/data/models.dart';
import 'package:bodyscale/ui/screens/home_screen.dart';
import 'package:bodyscale/ui/screens/intro_screen.dart';
import 'package:bodyscale/ui/screens/profile_form_screen.dart';
import 'package:bodyscale/ui/screens/result_screen.dart';
import 'package:bodyscale/ui/screens/share_screen.dart';
import 'package:bodyscale/ui/theme/tokens.dart';
import 'package:bodyscale/ui/widgets/date_wheel_picker.dart';
import 'package:bodyscale/ui/widgets/common.dart';
import 'package:bodyscale/ui/widgets/segment_figure.dart';
import 'package:bodyscale/ui/screens/history_screen.dart';
import 'package:bodyscale/ui/screens/trends_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

// Fictitious demo profile and measurements.
final profile = Profile(id: 1, name: 'Alex Demo', sex: Sex.male, birthDate: DateTime(1995, 6, 2), heightCm: 175, activity: ActivityLevel.active, scaleUserId: 1);

StoredMeasurement m(DateTime t, double w, List<double> z) =>
    StoredMeasurement(id: t.millisecondsSinceEpoch, profileId: 1, takenAt: t, weightKg: w, impedances: z, source: MeasurementSource.live);

final _today = DateTime.now();
final latest = m(DateTime(_today.year, _today.month, _today.day - 2, 7, 30), 72.4, [23.8, 286.4, 291.0, 247.5, 259.9, 17.0, 250.8, 255.1, 218.6, 230.7]);
final earlier = m(DateTime(_today.year, _today.month, _today.day - 9, 7, 45), 73.1, [24.5, 290.0, 295.3, 250.1, 262.8, 17.6, 254.2, 259.0, 221.4, 233.9]);

class _FakeProfiles extends ProfilesNotifier {
  @override
  Future<List<Profile>> build() async => [profile];
}

Future<void> _loadFonts() async {
  for (final (family, file) in [('Geist', 'assets/fonts/Geist.ttf'), ('GeistMono', 'assets/fonts/GeistMono.ttf')]) {
    final loader = FontLoader(family)..addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
    await loader.load();
  }
  final icons = File(
    '${Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/development/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  );
  if (icons.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

Widget _app(Widget child, Brightness b) => ProviderScope(
  overrides: [
    profilesProvider.overrideWith(_FakeProfiles.new),
    reportsProvider.overrideWith((ref, id) async => [BodyReport.build(profile, latest, previous: earlier), BodyReport.build(profile, earlier)]),
  ],
  child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildTheme(b), home: child),
);

Future<void> _shot(WidgetTester t, Widget w, String name, Size size, {Brightness b = Brightness.dark}) async {
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  await t.pumpWidget(_app(w, b));
  await t.pumpAndSettle();
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('es');
    await _loadFonts();
  });

  testWidgets('result dark', (t) async {
    await _shot(t, ResultScreen(report: BodyReport.build(profile, latest, previous: earlier), fresh: true), 'result_dark', const Size(390, 5200));
  });

  testWidgets('result light', (t) async {
    await _shot(
      t,
      ResultScreen(report: BodyReport.build(profile, latest, previous: earlier)),
      'result_light',
      const Size(390, 5200),
      b: Brightness.light,
    );
  });

  testWidgets('home dark', (t) async {
    await _shot(t, const Scaffold(body: HomeScreen()), 'home_dark', const Size(390, 844));
  });

  testWidgets('home light', (t) async {
    await _shot(t, const Scaffold(body: HomeScreen()), 'home_light', const Size(390, 1500), b: Brightness.light);
  });

  testWidgets('home dark full', (t) async {
    await _shot(t, const Scaffold(body: HomeScreen()), 'home_dark_full', const Size(390, 1500));
  });

  testWidgets('intro', (t) async {
    var done = false;
    await _shot(t, IntroScreen(onDone: () => done = true), 'intro', const Size(390, 844), b: Brightness.light);
    expect(done, isTrue);
  });

  testWidgets('height wheel', (t) async {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => showNumberWheel(
                  context,
                  title: 'Estatura',
                  initial: 175,
                  min: 50,
                  max: 230,
                  unit: 'cm',
                  caption: (v) => '${(v / 100).toStringAsFixed(2)} m',
                ),
              );
              return const SizedBox();
            },
          ),
        ),
        Brightness.dark,
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/height_wheel.png'));
  });

  testWidgets('date wheel', (t) async {
    t.view.physicalSize = const Size(390, 844) * 2;
    t.view.devicePixelRatio = 2;
    await t.pumpWidget(
      _app(
        Scaffold(
          body: Builder(
            builder: (context) {
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => showDateWheel(
                  context,
                  title: 'Fecha de nacimiento',
                  initial: DateTime(1995, 6, 2),
                  first: DateTime(1920),
                  last: DateTime(2026, 12, 31),
                  caption: (_) => '31 años',
                ),
              );
              return const SizedBox();
            },
          ),
        ),
        Brightness.dark,
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/date_wheel.png'));
  });

  testWidgets('body figures', (t) async {
    final r = BodyReport.build(profile, latest, previous: earlier);
    Widget fig(Sex sex, SegmentKind k) => Expanded(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: OhmCard(
          padding: EdgeInsets.zero,
          child: SegmentFigure(segments: k == SegmentKind.muscle ? r.wla.segmentalMuscle : r.wla.segmentalFat, kind: k, sex: sex),
        ),
      ),
    );
    await _shot(
      t,
      Scaffold(
        body: Row(
          children: [fig(Sex.male, SegmentKind.muscle), fig(Sex.male, SegmentKind.fat), fig(Sex.female, SegmentKind.muscle), fig(Sex.female, SegmentKind.fat)],
        ),
      ),
      'body_figures',
      const Size(1500, 470),
    );
  });

  testWidgets('profile form', (t) async {
    await _shot(t, const ProfileFormScreen(isOnboarding: true), 'profile_form', const Size(390, 1000));
  });

  testWidgets('report sheet export', (t) async {
    await _shot(
      t,
      ReportSheet(
        report: BodyReport.build(profile, latest, previous: earlier),
        history: [
          BodyReport.build(profile, earlier),
          BodyReport.build(profile, latest, previous: earlier),
        ],
      ),
      'report_sheet',
      const Size(1000, 1414),
      b: Brightness.light,
    );
  });

  testWidgets('trends', (t) async {
    await _shot(t, const Scaffold(body: TrendsScreen()), 'trends', const Size(390, 1300), b: Brightness.light);
  });

  testWidgets('history', (t) async {
    await _shot(t, const HistoryScreen(), 'history', const Size(390, 844));
  });

  testWidgets('compare tab', (t) async {
    await _shot(t, const HistoryScreen(embedded: true), 'compare_tab', const Size(390, 844));
  });

  testWidgets('compare', (t) async {
    await _shot(
      t,
      CompareScreen(
        older: BodyReport.build(profile, earlier),
        newer: BodyReport.build(profile, latest, previous: earlier),
      ),
      'compare',
      const Size(390, 1900),
      b: Brightness.light,
    );
  });

  testWidgets('share sheet', (t) async {
    await _shot(t, ShareScreen(report: BodyReport.build(profile, latest, previous: earlier)), 'share', const Size(390, 1400));
  });
}

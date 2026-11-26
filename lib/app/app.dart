import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/screens/history_screen.dart';
import '../ui/screens/home_screen.dart';
import '../ui/screens/intro_screen.dart';
import '../ui/screens/profile_form_screen.dart';
import '../ui/screens/profiles_screen.dart';
import '../ui/screens/trends_screen.dart';
import '../ui/theme/tokens.dart';
import 'state.dart';

class BodyScaleApp extends StatelessWidget {
  const BodyScaleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ScaleX',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: ThemeMode.system,
    locale: const Locale('es', 'CL'),
    supportedLocales: const [Locale('es', 'CL'), Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: const _IntroGate(),
  );
}

/// Shows the branded intro once per launch, then cross-fades into the app.
/// The database loads underneath, so the app is ready when the intro ends.
class _IntroGate extends StatefulWidget {
  const _IntroGate();

  @override
  State<_IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<_IntroGate> {
  bool _done = false;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 450),
    switchInCurve: Curves.easeOut,
    child: _done
        ? const _Root()
        : AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: Colors.transparent),
            child: IntroScreen(
              onDone: () {
                if (mounted) setState(() => _done = true);
              },
            ),
          ),
  );
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider);
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: profiles.when(
        loading: () => Scaffold(backgroundColor: context.c.ground),
        error: (e, _) => Scaffold(body: Center(child: Text('No se pudo abrir la base de datos.\n$e'))),
        data: (list) => list.isEmpty ? const ProfileFormScreen(isOnboarding: true) : const Shell(),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;

  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Inicio'),
    (Icons.show_chart_rounded, Icons.show_chart_rounded, 'Tendencias'),
    (Icons.compare_arrows_rounded, Icons.compare_arrows_rounded, 'Comparar'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Scaffold(
      body: IndexedStack(index: _tab, children: const [HomeScreen(), TrendsScreen(), HistoryScreen(embedded: true), ProfilesScreen()]),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.ground,
          border: Border(top: BorderSide(color: c.line)),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: Row(
              children: [
                for (var i = 0; i < _tabs.length; i++)
                  Expanded(
                    child: Semantics(
                      selected: i == _tab,
                      button: true,
                      child: InkResponse(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _tab = i);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(i == _tab ? _tabs[i].$2 : _tabs[i].$1, size: 24, color: i == _tab ? c.text : c.textTertiary),
                            const SizedBox(height: 4),
                            Text(_tabs[i].$3, style: Type.caption.copyWith(color: i == _tab ? c.text : c.textTertiary)),
                          ],
                        ),
                      ),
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

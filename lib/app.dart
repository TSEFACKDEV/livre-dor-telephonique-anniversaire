import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'screens/splash_screen.dart';
import 'state/app_scope.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

class SouffleApp extends StatefulWidget {
  const SouffleApp({super.key, required this.state});

  final AppState state;

  @override
  State<SouffleApp> createState() => _SouffleAppState();
}

class _SouffleAppState extends State<SouffleApp> {
  @override
  void initState() {
    super.initState();
    widget.state.init();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) {
        return AppStateScope(
          state: widget.state,
          child: AppThemeScope(
            theme: widget.state.theme,
            child: MaterialApp(
              title: 'Souffle',
              debugShowCheckedModeBanner: false,
              theme: buildMaterialTheme(),
              locale: const Locale('fr', 'FR'),
              supportedLocales: const [Locale('fr', 'FR'), Locale('en')],
              localizationsDelegates:
                  GlobalMaterialLocalizations.delegates,
              home: const _RootGate(),
            ),
          ),
        );
      },
    );
  }
}

class _RootGate extends StatelessWidget {
  const _RootGate();

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    if (!state.loaded) return const SplashScreen();
    if (!state.hasEvents) return const OnboardingScreen();
    return const HomeShell();
  }
}

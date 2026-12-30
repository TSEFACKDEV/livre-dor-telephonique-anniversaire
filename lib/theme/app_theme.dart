import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'typography.dart';

/// Palette d'ambiance d'un livre d'or.
///
/// Chaque ambiance habille le fond « nuit de fête », les accents et les
/// papiers des dédicaces. Le texte sur papier reste toujours l'encre violette.
class AppTheme {
  const AppTheme({
    required this.id,
    required this.name,
    required this.description,
    required this.bgTop,
    required this.bgBottom,
    required this.glow,
    required this.surface,
    required this.accent,
    required this.sun,
    required this.pop1,
    required this.pop2,
    required this.pop3,
    required this.papers,
  });

  final String id;
  final String name;
  final String description;
  final Color bgTop;
  final Color bgBottom;
  final Color glow;
  final Color surface;
  final Color accent;
  final Color sun;
  final Color pop1;
  final Color pop2;
  final Color pop3;
  final List<Color> papers;

  /// Encre utilisée sur les papiers clairs.
  static const Color ink = Color(0xFF2B1A45);
  static const Color inkSoft = Color(0xFF6B5A85);
  static const Color cream = Color(0xFFFFF6E7);

  LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [bgTop, bgBottom],
        stops: const [0.0, 1.0],
      );

  List<Color> get buntingColors => [accent, sun, pop1, pop2, pop3];

  Color paper(int index) => papers[index % papers.length];

  /// Couleurs proposées pour teinter une carte de dédicace.
  List<Color> get cardPapers => papers;

  static const List<AppTheme> all = [
    AppTheme(
      id: 'confetti',
      name: 'Confetti',
      description: 'Violet nuit, corail et jaune soleil',
      bgTop: Color(0xFF26164F),
      bgBottom: Color(0xFF140C2E),
      glow: Color(0xFF6B3FD4),
      surface: Color(0xFF31205F),
      accent: Color(0xFFFF6B57),
      sun: Color(0xFFFFC83D),
      pop1: Color(0xFF66E0BF),
      pop2: Color(0xFFB9A3FF),
      pop3: Color(0xFFFF93BD),
      papers: [
        Color(0xFFFFF6E7),
        Color(0xFFFFE6A3),
        Color(0xFFFFD3DE),
        Color(0xFFC9F1E3),
        Color(0xFFE3D9FF),
      ],
    ),
    AppTheme(
      id: 'soleil',
      name: 'Soleil couchant',
      description: 'Bordeaux chaud et orangé',
      bgTop: Color(0xFF4B1839),
      bgBottom: Color(0xFF250B24),
      glow: Color(0xFFC8446B),
      surface: Color(0xFF5B2146),
      accent: Color(0xFFFF8A47),
      sun: Color(0xFFFFD166),
      pop1: Color(0xFFFF9FB2),
      pop2: Color(0xFF8BD3DD),
      pop3: Color(0xFFC9B6FF),
      papers: [
        Color(0xFFFFF4E2),
        Color(0xFFFFE2B5),
        Color(0xFFFFCFCB),
        Color(0xFFFFEDB0),
        Color(0xFFF4D9F4),
      ],
    ),
    AppTheme(
      id: 'jardin',
      name: 'Jardin secret',
      description: 'Vert profond et notes fleuries',
      bgTop: Color(0xFF173F35),
      bgBottom: Color(0xFF0A1F1B),
      glow: Color(0xFF2E9A7A),
      surface: Color(0xFF1F5145),
      accent: Color(0xFFFF7A59),
      sun: Color(0xFFF2D272),
      pop1: Color(0xFF8EDB9E),
      pop2: Color(0xFFF6B0C8),
      pop3: Color(0xFFBFE3FF),
      papers: [
        Color(0xFFFAF5E4),
        Color(0xFFE9F2C4),
        Color(0xFFFFE0CF),
        Color(0xFFC7EDE0),
        Color(0xFFFBE3EC),
      ],
    ),
    AppTheme(
      id: 'nuitbleue',
      name: 'Nuit bleue',
      description: 'Bleu océan et bulles pastel',
      bgTop: Color(0xFF1B3877),
      bgBottom: Color(0xFF091633),
      glow: Color(0xFF2E66D0),
      surface: Color(0xFF21428C),
      accent: Color(0xFFFF7E6B),
      sun: Color(0xFFFFD166),
      pop1: Color(0xFF7FE3E0),
      pop2: Color(0xFFB9B8FF),
      pop3: Color(0xFFFFA9D2),
      papers: [
        Color(0xFFFFF6E7),
        Color(0xFFD9EEFF),
        Color(0xFFFFE2D6),
        Color(0xFFD8F6EF),
        Color(0xFFE6E0FF),
      ],
    ),
  ];

  static AppTheme byId(String? id) {
    return all.firstWhere((t) => t.id == id, orElse: () => all.first);
  }
}

ThemeData buildMaterialTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF140C2E),
    fontFamily: 'Manrope',
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    hoverColor: Colors.transparent,
    splashColor: Colors.transparent,
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFFFF6B57),
      secondary: Color(0xFFFFC83D),
      surface: Color(0xFF31205F),
      onSurface: AppTheme.cream,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppTheme.cream.withValues(alpha: 0.9),
      selectionColor: const Color(0xFFFFC83D).withValues(alpha: 0.35),
      selectionHandleColor: const Color(0xFFFFC83D),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _SoftPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      },
    ),
  );
}

/// Transition de page douce et rapide (fondu + léger glissement).
class _SoftPageTransitionsBuilder extends PageTransitionsBuilder {
  const _SoftPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: const Cubic(0.23, 1, 0.32, 1),
      reverseCurve: const Cubic(0.5, 0, 0.75, 0),
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.035),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}

extension ThemeContextX on BuildContext {
  AppTheme get appTheme => AppThemeScope.of(this);
}

/// Rend l'ambiance courante accessible à tout l'arbre.
class AppThemeScope extends InheritedWidget {
  const AppThemeScope({
    super.key,
    required this.theme,
    required super.child,
  });

  final AppTheme theme;

  static AppTheme of(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    return scope?.theme ?? AppTheme.all.first;
  }

  @override
  bool updateShouldNotify(AppThemeScope oldWidget) => oldWidget.theme != theme;
}

/// Raccourci pour les styles de texte de l'application.
class AppText {
  static TextStyle display(
    double size, {
    double weight = 700,
    Color color = AppTheme.cream,
    bool italic = false,
    double height = 1.04,
    double letterSpacing = 0,
    double soft = 100,
    double wonk = 1,
    TextDecoration? decoration,
  }) =>
      frauncesStyle(
        size: size,
        weight: weight,
        color: color,
        italic: italic,
        height: height,
        letterSpacing: letterSpacing,
        soft: soft,
        wonk: wonk,
        decoration: decoration,
      );

  static TextStyle body(
    double size, {
    double weight = 500,
    Color color = AppTheme.cream,
    double height = 1.4,
    double letterSpacing = 0,
    TextDecoration? decoration,
  }) =>
      manropeStyle(
        size: size,
        weight: weight,
        color: color,
        height: height,
        letterSpacing: letterSpacing,
        decoration: decoration,
      );
}

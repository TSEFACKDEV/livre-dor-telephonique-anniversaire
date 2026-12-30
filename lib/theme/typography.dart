import 'package:flutter/material.dart';

/// Fraunces est une serif variable : on pilote les axes `wght`, `opsz`,
/// `SOFT` (arrondi des courbes) et `WONK` (excentricité des lettres).
TextStyle frauncesStyle({
  required double size,
  double weight = 700,
  Color color = const Color(0xFFFFF6E7),
  bool italic = false,
  double height = 1.05,
  double letterSpacing = 0,
  double soft = 100,
  double wonk = 1,
  TextDecoration? decoration,
}) {
  return TextStyle(
    fontFamily: 'Fraunces',
    fontSize: size,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
    fontStyle: italic ? FontStyle.italic : FontStyle.normal,
    fontWeight: FontWeight.values[(weight ~/ 100).clamp(1, 9) - 1],
    decoration: decoration,
    fontVariations: [
      FontVariation('wght', weight),
      FontVariation('opsz', size.clamp(9, 144)),
      FontVariation('SOFT', soft),
      FontVariation('WONK', wonk),
    ],
  );
}

/// Manrope, sans-serif géométrique et chaleureuse, pour l'interface.
TextStyle manropeStyle({
  required double size,
  double weight = 500,
  Color color = const Color(0xFFFFF6E7),
  double height = 1.4,
  double letterSpacing = 0,
  TextDecoration? decoration,
}) {
  return TextStyle(
    fontFamily: 'Manrope',
    fontSize: size,
    height: height,
    letterSpacing: letterSpacing,
    color: color,
    fontWeight: FontWeight.values[(weight ~/ 100).clamp(1, 9) - 1],
    decoration: decoration,
    fontVariations: [FontVariation('wght', weight)],
  );
}

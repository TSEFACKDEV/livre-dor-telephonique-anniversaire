import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Bande de washi tape semi-transparente aux bords dentelés.
class WashiTape extends StatelessWidget {
  const WashiTape({
    super.key,
    required this.color,
    this.width = 66,
    this.height = 20,
    this.angle = -0.07,
    this.opacity = 0.9,
  });

  final Color color;
  final double width;
  final double height;
  final double angle;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: CustomPaint(
        size: Size(width, height),
        painter: _WashiPainter(color: color, opacity: opacity),
      ),
    );
  }
}

class _WashiPainter extends CustomPainter {
  _WashiPainter({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    const teeth = 5;
    const amp = 2.4;

    final path = Path()..moveTo(0, 0);
    path.lineTo(w, 0);
    // Bord droit dentelé (vers le bas)
    for (var i = 0; i < teeth; i++) {
      path.lineTo(w - amp, h * (i + 0.5) / teeth);
      path.lineTo(w, h * (i + 1) / teeth);
    }
    // Bord bas
    path.lineTo(0, h);
    // Bord gauche dentelé (vers le haut)
    for (var i = teeth - 1; i >= 0; i--) {
      path.lineTo(amp, h * (i + 0.5) / teeth);
      path.lineTo(0, h * i / teeth);
    }
    path.close();

    canvas.drawPath(path, Paint()..color = color.withValues(alpha: opacity));

    // Fines rayures diagonales pour l'effet papier washi.
    canvas.save();
    canvas.clipPath(path);
    final stripe = Paint()
      ..color = AppTheme.cream.withValues(alpha: 0.22)
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    for (var x = -h; x < w + h; x += 9) {
      canvas.drawLine(Offset(x, h + 2), Offset(x + h + 4, -2), stripe);
    }
    canvas.restore();

    // Léger liseré plus clair en haut.
    canvas.drawLine(
      const Offset(1, 0.8),
      Offset(w - 1, 0.8),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(_WashiPainter old) =>
      old.color != color || old.opacity != opacity;
}

/// Carte en papier façon scrapbook : ombre douce, coin replié, scotch décoratif.
class PaperCard extends StatelessWidget {
  const PaperCard({
    super.key,
    required this.color,
    required this.child,
    this.rotation = 0,
    this.radius = 18,
    this.padding = const EdgeInsets.all(16),
    this.tapeColor,
    this.showTape = false,
    this.tapeAngle = -0.07,
    this.tapeWidth = 62,
    this.tapeOffset = 0,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
  });

  final Color color;
  final Widget child;

  /// Rotation en degrés (très légère : -1.5 à 1.5 en général).
  final double rotation;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? tapeColor;
  final bool showTape;
  final double tapeAngle;
  final double tapeWidth;
  final double tapeOffset;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final card = Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(radius),
          topRight: Radius.circular(radius),
          bottomLeft: Radius.circular(radius),
          bottomRight: Radius.circular(radius * 0.32),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B0518).withValues(alpha: 0.34),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
          BoxShadow(
            color: const Color(0xFF0B0518).withValues(alpha: 0.16),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    Widget result = card;
    if (showTape && tapeColor != null) {
      result = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          result,
          Positioned(
            top: -10,
            child: Transform.translate(
              offset: Offset(tapeOffset, 0),
              child: WashiTape(
                color: tapeColor!,
                width: tapeWidth,
                angle: tapeAngle,
              ),
            ),
          ),
        ],
      );
    }

    if (rotation != 0) {
      result = Transform.rotate(
        angle: reduceMotion ? 0 : rotation * math.pi / 180,
        child: result,
      );
    }

    return Semantics(
      container: true,
      label: semanticLabel,
      child: result,
    );
  }
}

/// Écusson « soleil » en forme de sceau étoilé, pour afficher l'âge ou un label.
class StarburstBadge extends StatelessWidget {
  const StarburstBadge({
    super.key,
    required this.top,
    required this.bottom,
    this.size = 92,
    this.color,
    this.textColor = AppTheme.ink,
    this.angle = -8,
    this.points = 20,
  });

  final String top;
  final String bottom;
  final double size;
  final Color? color;
  final Color textColor;
  final double angle;
  final int points;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final fill = color ?? theme.sun;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Transform.rotate(
      angle: reduceMotion ? 0 : angle * math.pi / 180,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _StarburstPainter(fill: fill, points: points),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  top,
                  style: AppText.display(
                    size * 0.34,
                    weight: 800,
                    color: textColor,
                    height: 0.95,
                    soft: 60,
                    wonk: 1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  bottom,
                  style: AppText.body(
                    size * 0.125,
                    weight: 800,
                    color: textColor,
                    height: 1.0,
                    letterSpacing: 0.4,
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

class _StarburstPainter extends CustomPainter {
  _StarburstPainter({required this.fill, required this.points});

  final Color fill;
  final int points;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outer = size.width / 2;
    final inner = outer * 0.86;
    final path = Path();
    final total = points * 2;
    for (var i = 0; i < total; i++) {
      final radius = i.isEven ? outer : inner;
      final a = -math.pi / 2 + i * 2 * math.pi / total;
      final p = Offset(
        center.dx + radius * math.cos(a),
        center.dy + radius * math.sin(a),
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();

    canvas.drawShadow(path, const Color(0xFF0B0518), 6, false);
    canvas.drawPath(path, Paint()..color = fill);

    // Anneau intérieur en pointillés, comme un véritable sceau.
    final ringPaint = Paint()
      ..color = AppTheme.ink.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeCap = StrokeCap.round;
    const dashes = 26;
    final r = outer * 0.7;
    for (var i = 0; i < dashes; i++) {
      final a0 = i * 2 * math.pi / dashes;
      final a1 = a0 + (2 * math.pi / dashes) * 0.55;
      canvas.drawLine(
        center + Offset(r * math.cos(a0), r * math.sin(a0)),
        center + Offset(r * math.cos(a1), r * math.sin(a1)),
        ringPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_StarburstPainter old) =>
      old.fill != fill || old.points != points;
}

/// Petite étiquette arrondie (date, compteur, filtre…).
class PillTag extends StatelessWidget {
  const PillTag({
    super.key,
    required this.label,
    this.icon,
    this.background,
    this.foreground,
    this.border,
    this.fontSize = 12.5,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
  });

  final String label;
  final IconData? icon;
  final Color? background;
  final Color? foreground;
  final Color? border;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? AppTheme.cream;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: background ?? Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: border != null ? Border.all(color: border!, width: 1.2) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 3, color: fg),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: AppText.body(
              fontSize,
              weight: 700,
              color: fg,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

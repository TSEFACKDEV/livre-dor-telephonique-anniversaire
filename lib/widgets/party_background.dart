import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Fond « nuit de fête » : dégradé de l'ambiance, halos colorés et
/// confettis fixes très discrets. Utilisé par tous les écrans.
class PartyBackground extends StatelessWidget {
  const PartyBackground({
    super.key,
    required this.child,
    this.showBunting = false,
    this.showGlow = true,
    this.confettiOpacity = 1,
  });

  final Widget child;
  final bool showBunting;
  final bool showGlow;
  final double confettiOpacity;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: theme.backgroundGradient),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showGlow) ...[
            Positioned(
              top: -170,
              right: -130,
              width: 430,
              height: 430,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        theme.glow.withValues(alpha: 0.46),
                        theme.glow.withValues(alpha: 0.0),
                      ],
                      stops: const [0.0, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -190,
              left: -160,
              width: 420,
              height: 420,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        theme.accent.withValues(alpha: 0.14),
                        theme.accent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _BackgroundConfettiPainter(
                  theme: theme,
                  opacity: confettiOpacity,
                ),
              ),
            ),
          ),
          if (showBunting)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Bunting(
                  height: 66,
                  colors: theme.buntingColors,
                  flags: 9,
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

/// Guirlande de fanions colorés qui épouse une corde légèrement affaissée.
class Bunting extends StatelessWidget {
  const Bunting({
    super.key,
    this.height = 60,
    this.flags = 9,
    required this.colors,
  });

  final double height;
  final int flags;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _BuntingPainter(flags: flags, colors: colors),
      ),
    );
  }
}

class _BuntingPainter extends CustomPainter {
  _BuntingPainter({required this.flags, required this.colors});

  final int flags;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    if (colors.isEmpty || flags <= 0) return;
    final w = size.width;
    final topY = 8.0;
    final sag = math.min(size.height * 0.42, 24.0);

    // Corde : courbe de Bézier quadratique.
    final p0 = Offset(-10, topY);
    final p1 = Offset(w / 2, topY + sag * 2.15);
    final p2 = Offset(w + 10, topY);
    final stringPath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..quadraticBezierTo(p1.dx, p1.dy, p2.dx, p2.dy);
    canvas.drawPath(
      stringPath,
      Paint()
        ..color = AppTheme.cream.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    double bez(double t, double a, double b, double c) {
      final u = 1 - t;
      return u * u * a + 2 * u * t * b + t * t * c;
    }

    final flagWidth = math.min(38.0, w / (flags * 1.48));
    final flagLength = math.min(34.0, size.height - topY - sag - 6);

    for (var i = 0; i < flags; i++) {
      final t = (i + 0.5) / flags;
      final x = bez(t, p0.dx, p1.dx, p2.dx);
      final y = bez(t, p0.dy, p1.dy, p2.dy);
      // Tangente de la courbe pour orienter le fanion.
      final dx = 2 * (1 - t) * (p1.dx - p0.dx) + 2 * t * (p2.dx - p1.dx);
      final dy = 2 * (1 - t) * (p1.dy - p0.dy) + 2 * t * (p2.dy - p1.dy);
      final angle = math.atan2(dy, dx);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(angle);
      final path = Path()
        ..moveTo(-flagWidth / 2, -1.5)
        ..lineTo(flagWidth / 2, -1.5)
        ..quadraticBezierTo(flagWidth * 0.42, flagLength * 0.6,
            flagWidth * 0.06, flagLength)
        ..quadraticBezierTo(0, flagLength + 2, -flagWidth * 0.06, flagLength)
        ..quadraticBezierTo(-flagWidth * 0.42, flagLength * 0.6,
            -flagWidth / 2, -1.5)
        ..close();
      canvas.drawPath(path, Paint()..color = colors[i % colors.length]);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BuntingPainter old) =>
      old.flags != flags || old.colors != colors;
}

class _BackgroundConfettiPainter extends CustomPainter {
  _BackgroundConfettiPainter({required this.theme, required this.opacity});

  final AppTheme theme;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(11);
    final palette = theme.buntingColors;
    final count = (size.height / 38).clamp(12, 34).toInt();
    for (var i = 0; i < count; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final color = palette[rnd.nextInt(palette.length)]
          .withValues(alpha: (0.10 + rnd.nextDouble() * 0.14) * opacity);
      final paint = Paint()..color = color;
      final s = 4.5 + rnd.nextDouble() * 7;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rnd.nextDouble() * math.pi);
      switch (i % 4) {
        case 0:
          canvas.drawCircle(Offset.zero, s * 0.55, paint);
        case 1:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: s * 1.7, height: s * 0.75),
              Radius.circular(s * 0.2),
            ),
            paint,
          );
        case 2:
          final path = Path()
            ..moveTo(0, -s * 0.7)
            ..lineTo(s * 0.65, s * 0.5)
            ..lineTo(-s * 0.65, s * 0.5)
            ..close();
          canvas.drawPath(path, paint);
        default:
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: s * 0.7),
            -math.pi * 0.8,
            math.pi * 1.1,
            false,
            paint
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BackgroundConfettiPainter old) =>
      old.theme.id != theme.id || old.opacity != opacity;
}

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Explosion de confettis éphémère au-dessus de tout l'écran.
/// Retourne un Future complété à la fin de l'animation.
Future<void> showConfettiBurst(
  BuildContext context, {
  Alignment origin = const Alignment(0, 1.05),
  int count = 80,
  Duration duration = const Duration(milliseconds: 1700),
}) {
  if (MediaQuery.disableAnimationsOf(context)) return Future.value();
  final colors = context.appTheme.buntingColors;
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return Future.value();

  final completer = Completer<void>();
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _ConfettiBurst(
      colors: colors,
      origin: origin,
      count: count,
      duration: duration,
      onDone: () {
        entry.remove();
        if (!completer.isCompleted) completer.complete();
      },
    ),
  );
  overlay.insert(entry);
  return completer.future;
}

class _Particle {
  _Particle({
    required this.origin,
    required this.angle,
    required this.speed,
    required this.color,
    required this.size,
    required this.rotation,
    required this.rotationSpeed,
    required this.shape,
    required this.delay,
    required this.ribbon,
  });

  final Offset origin; // coordonnées normalisées (0..1)
  final double angle;
  final double speed; // px/s
  final Color color;
  final double size;
  final double rotation;
  final double rotationSpeed;
  final int shape;
  final double delay; // 0..0.25
  final bool ribbon;
}

class _ConfettiBurst extends StatefulWidget {
  const _ConfettiBurst({
    required this.colors,
    required this.origin,
    required this.count,
    required this.duration,
    required this.onDone,
  });

  final List<Color> colors;
  final Alignment origin;
  final int count;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<_ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<_ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random(24);
    _particles = List.generate(widget.count, (i) {
      // Trois canons : gauche, centre, droite.
      final cannon = i % 3;
      double originX;
      double baseAngle;
      if (cannon == 0) {
        originX = 0.02 + rnd.nextDouble() * 0.06;
        baseAngle = -math.pi / 2 + 0.55 + rnd.nextDouble() * 0.35;
      } else if (cannon == 1) {
        originX = 0.5 + (rnd.nextDouble() - 0.5) * 0.2;
        baseAngle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 0.8;
      } else {
        originX = 0.92 + rnd.nextDouble() * 0.06;
        baseAngle = -math.pi / 2 - 0.55 - rnd.nextDouble() * 0.35;
      }
      final ribbon = i % 5 == 0;
      return _Particle(
        origin: Offset(originX, 1.0 + rnd.nextDouble() * 0.03),
        angle: baseAngle,
        speed: 780 + rnd.nextDouble() * 980,
        color: widget.colors[i % widget.colors.length],
        size: 7 + rnd.nextDouble() * 8,
        rotation: rnd.nextDouble() * math.pi * 2,
        rotationSpeed: (rnd.nextDouble() - 0.5) * 14,
        shape: i % 3,
        delay: rnd.nextDouble() * 0.12,
        ribbon: ribbon,
      );
    });
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) widget.onDone();
          });
        }
      })
      ..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) => CustomPaint(
          size: MediaQuery.sizeOf(context),
          painter: _ConfettiPainter(
            particles: _particles,
            t: _controller.value,
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.particles, required this.t});

  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final p in particles) {
      final local = ((t - p.delay) / (1 - p.delay)).clamp(0.0, 1.0);
      if (local <= 0) continue;
      final time = local * 1.7; // secondes
      final gravity = 1500.0;
      final vx = math.cos(p.angle) * p.speed;
      final vy = math.sin(p.angle) * p.speed;
      final x = p.origin.dx * size.width + vx * time;
      final y = p.origin.dy * size.height + vy * time + 0.5 * gravity * time * time;
      final opacity = local < 0.72 ? 1.0 : (1 - (local - 0.72) / 0.28).clamp(0.0, 1.0);
      if (opacity <= 0 || y > size.height + 40) continue;

      paint.color = p.color.withValues(alpha: opacity);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.rotation + p.rotationSpeed * time);
      // Effet de retournement : la largeur perçue oscille.
      final flip = math.cos(time * 9 + p.rotation).abs();
      if (p.ribbon) {
        final path = Path()
          ..moveTo(-p.size * 1.5, 0)
          ..quadraticBezierTo(0, -p.size * 0.9 * (0.4 + flip), p.size * 1.6, 0)
          ..quadraticBezierTo(0, p.size * 0.9 * (0.4 + flip), -p.size * 1.5, 0);
        canvas.drawPath(path, paint);
      } else if (p.shape == 0) {
        canvas.drawCircle(Offset.zero, p.size * 0.42, paint);
      } else if (p.shape == 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size * 1.25 * (0.35 + flip * 0.65),
              height: p.size * 0.72,
            ),
            Radius.circular(2),
          ),
          paint,
        );
      } else {
        final path = Path()
          ..moveTo(0, -p.size * 0.55)
          ..lineTo(p.size * 0.55, p.size * 0.42)
          ..lineTo(-p.size * 0.55, p.size * 0.42)
          ..close();
        canvas.drawPath(path, paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.t != t || old.particles != particles;
}

/// Pluie de confettis lente et continue, pour le mode soirée.
class ConfettiRain extends StatefulWidget {
  const ConfettiRain({super.key, this.colors, this.count = 22});

  final List<Color>? colors;
  final int count;

  @override
  State<ConfettiRain> createState() => _ConfettiRainState();
}

class _ConfettiRainState extends State<ConfettiRain>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors ?? context.appTheme.buntingColors;
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) => CustomPaint(
          size: Size.infinite,
          painter: _RainPainter(
            t: _controller.value,
            colors: colors,
            count: widget.count,
          ),
        ),
      ),
    );
  }
}

class _RainPainter extends CustomPainter {
  _RainPainter({required this.t, required this.colors, required this.count});

  final double t;
  final List<Color> colors;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(5);
    for (var i = 0; i < count; i++) {
      final xBase = rnd.nextDouble();
      final speed = 0.45 + rnd.nextDouble() * 0.7;
      final offset = rnd.nextDouble();
      final phase = rnd.nextDouble() * math.pi * 2;
      final s = 5 + rnd.nextDouble() * 7;
      final color = colors[i % colors.length].withValues(alpha: 0.30 + rnd.nextDouble() * 0.22);
      final progress = (offset + t * speed) % 1.0;
      final x = xBase * size.width + math.sin(progress * math.pi * 3 + phase) * 26;
      final y = progress * (size.height + 60) - 30;
      final paint = Paint()..color = color;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * 9 + phase);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, s * 0.45, paint);
      } else if (i % 3 == 1) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: s * 1.4, height: s * 0.7),
            const Radius.circular(2),
          ),
          paint,
        );
      } else {
        final path = Path()
          ..moveTo(-s * 0.9, s * 0.4)
          ..quadraticBezierTo(0, -s * 0.7, s * 0.9, s * 0.4);
        canvas.drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_RainPainter old) => old.t != t;
}

/// Fait pleuvoir des confettis doucement depuis un point donné (usage ponctuel).
class SparkleBurst extends StatefulWidget {
  const SparkleBurst({super.key, this.size = 40, this.color});

  final double size;
  final Color? color;

  @override
  State<SparkleBurst> createState() => _SparkleBurstState();
}

class _SparkleBurstState extends State<SparkleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? AppTheme.ink;
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        return Transform.scale(
          scale: 0.75 + 0.45 * t,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _SparklePainter(color: color, opacity: 1 - _controller.value),
          ),
        );
      },
    );
  }
}

class _SparklePainter extends CustomPainter {
  _SparklePainter({required this.color, required this.opacity});

  final Color color;
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = color.withValues(alpha: opacity.clamp(0.0, 1.0))
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final r = size.width * 0.38;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawLine(
        c + Offset(math.cos(a) * r * 0.45, math.sin(a) * r * 0.45),
        c + Offset(math.cos(a) * r, math.sin(a) * r),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_SparklePainter old) =>
      old.opacity != opacity || old.color != color;
}

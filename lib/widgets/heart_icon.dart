import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

/// Cœur plein (dessiné au canvas) ou contour (icône Lucide), même grille 24.
class HeartIcon extends StatelessWidget {
  const HeartIcon({
    super.key,
    required this.size,
    required this.color,
    this.filled = true,
  });

  final double size;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    if (!filled) {
      return Icon(LucideIcons.heart, size: size, color: color);
    }
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FilledHeartPainter(color: color)),
    );
  }
}

class _FilledHeartPainter extends CustomPainter {
  _FilledHeartPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final path = Path()
      ..moveTo(12 * s, 20.6 * s)
      ..cubicTo(12 * s, 20.6 * s, 3.2 * s, 15.1 * s, 3.2 * s, 8.9 * s)
      ..cubicTo(3.2 * s, 5.7 * s, 5.7 * s, 3.3 * s, 8.6 * s, 3.3 * s)
      ..cubicTo(10.3 * s, 3.3 * s, 11.5 * s, 4.15 * s, 12 * s, 5.35 * s)
      ..cubicTo(12.5 * s, 4.15 * s, 13.7 * s, 3.3 * s, 15.4 * s, 3.3 * s)
      ..cubicTo(18.3 * s, 3.3 * s, 20.8 * s, 5.7 * s, 20.8 * s, 8.9 * s)
      ..cubicTo(20.8 * s, 15.1 * s, 12 * s, 20.6 * s, 12 * s, 20.6 * s)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_FilledHeartPainter old) => old.color != color;
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'pressable.dart';

/// Génère une waveform stable et organique à partir d'une graine (id du message).
List<double> waveformFor(String seed, {int bars = 24}) {
  final rnd = math.Random(seed.hashCode ^ 0x5f3759df);
  final raw = <double>[];
  var value = 0.55;
  for (var i = 0; i < bars; i++) {
    value = (value * 0.55 + (0.22 + rnd.nextDouble() * 0.78) * 0.45);
    // Atténue les extrémités pour un profil naturel.
    final edge = math.sin((i + 0.5) / bars * math.pi);
    raw.add((value * (0.55 + 0.45 * edge)).clamp(0.16, 1.0));
  }
  final maxValue = raw.reduce(math.max);
  return raw.map((v) => (v / maxValue).clamp(0.16, 1.0)).toList();
}

/// Barres de waveform dessinées au canvas (légères, sans widgets par barre).
class WaveformBars extends StatelessWidget {
  const WaveformBars({
    super.key,
    required this.values,
    this.progress = 0,
    required this.color,
    required this.playedColor,
    this.height = 30,
    this.barWidth = 3,
    this.gap = 3,
  });

  final List<double> values;
  final double progress;
  final Color color;
  final Color playedColor;
  final double height;
  final double barWidth;
  final double gap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _WaveformPainter(
          values: values,
          progress: progress.clamp(0.0, 1.0),
          color: color,
          playedColor: playedColor,
          barWidth: barWidth,
          gap: gap,
        ),
      ),
    );
  }
}

class _WaveformPainter extends CustomPainter {
  _WaveformPainter({
    required this.values,
    required this.progress,
    required this.color,
    required this.playedColor,
    required this.barWidth,
    required this.gap,
  });

  final List<double> values;
  final double progress;
  final Color color;
  final Color playedColor;
  final double barWidth;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final n = values.length;
    final totalGap = gap * (n - 1);
    final bw = math.min(barWidth, (size.width - totalGap) / n);
    final used = bw * n + totalGap;
    final startX = (size.width - used) / 2;
    final midY = size.height / 2;

    void drawBars(Color c) {
      final paint = Paint()..color = c;
      for (var i = 0; i < n; i++) {
        final h = (values[i] * size.height).clamp(4.0, size.height);
        final x = startX + i * (bw + gap);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, midY - h / 2, bw, h),
            Radius.circular(bw / 2),
          ),
          paint,
        );
      }
    }

    drawBars(color);
    if (progress > 0) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(0, 0, (used + startX) * progress + startX, size.height),
      );
      drawBars(playedColor);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_WaveformPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.playedColor != playedColor ||
      old.values != values;
}

/// Lecteur d'un message vocal : bouton lecture/pause + waveform animée.
class VoicePlayerBar extends StatelessWidget {
  const VoicePlayerBar({
    super.key,
    required this.message,
    this.onDark = false,
    this.compact = false,
  });

  final GuestMessage message;

  /// Variante sur fond sombre (mode soirée).
  final bool onDark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = themeOf(context);
    final player = state.player;
    final bars = waveformFor(message.id, bars: compact ? 18 : 24);

    final baseColor = onDark
        ? AppTheme.cream.withValues(alpha: 0.28)
        : AppTheme.ink.withValues(alpha: 0.18);
    final playedColor = onDark ? theme.sun : AppTheme.ink;

    return ListenableBuilder(
      listenable: Listenable.merge([
        player.currentMessageId,
        player.isPlaying,
        player.position,
        player.duration,
      ]),
      builder: (context, _) {
        final isCurrent = player.currentMessageId.value == message.id;
        final isPlaying = isCurrent && player.isPlaying.value;
        final totalMs = isCurrent && player.duration.value.inMilliseconds > 0
            ? player.duration.value.inMilliseconds
            : message.audioDurationMs;
        final posMs = isCurrent ? player.position.value.inMilliseconds : 0;
        final progress = totalMs > 0 ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;

        final buttonBg = onDark
            ? theme.accent
            : (isPlaying ? theme.accent : AppTheme.ink);
        final buttonFg = AppTheme.cream;

        final labelStyle = AppText.body(
          11.5,
          weight: 700,
          color: onDark
              ? AppTheme.cream.withValues(alpha: 0.72)
              : AppTheme.inkSoft,
          height: 1.1,
        );

        return Row(
          children: [
            Pressable(
              onTap: () async {
                await state.selectionHaptic();
                await state.togglePlayback(message);
              },
              scale: 0.9,
              semanticLabel: isPlaying
                  ? 'Mettre en pause le message vocal de ${message.author}'
                  : 'Écouter le message vocal de ${message.author}',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: buttonBg,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 140),
                  switchInCurve: Curves.easeOut,
                  transitionBuilder: (child, anim) => ScaleTransition(
                    scale: Tween(begin: 0.8, end: 1.0).animate(anim),
                    child: FadeTransition(opacity: anim, child: child),
                  ),
                  child: Icon(
                    isPlaying
                        ? LucideIcons.pause
                        : LucideIcons.play,
                    key: ValueKey(isPlaying),
                    size: 19,
                    color: buttonFg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  WaveformBars(
                    values: bars,
                    progress: progress,
                    color: baseColor,
                    playedColor: playedColor,
                    height: compact ? 22 : 28,
                    barWidth: compact ? 2.6 : 3,
                    gap: compact ? 2.4 : 3,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        isCurrent
                            ? formatDuration(Duration(milliseconds: posMs))
                            : (isPlaying ? 'Lecture…' : 'Écouter'),
                        style: labelStyle,
                      ),
                      const Spacer(),
                      Text(
                        formatMs(totalMs),
                        style: labelStyle,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  AppTheme themeOf(BuildContext context) => AppThemeScope.of(context);
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/buttons.dart';
import '../widgets/heart_icon.dart';
import '../widgets/paper.dart';
import '../widgets/party_background.dart';
import '../widgets/waveform.dart';

/// Onglet « Fête » : la carte héros de l'anniversaire et les derniers mots.
class PartyHomeScreen extends StatelessWidget {
  const PartyHomeScreen({
    super.key,
    required this.onRecord,
    required this.onSeeWall,
    required this.onOpenPartyMode,
  });

  final VoidCallback onRecord;
  final VoidCallback onSeeWall;
  final VoidCallback onOpenPartyMode;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final event = state.activeEvent;
    if (event == null) return const SizedBox.shrink();

    final cream = AppTheme.cream;
    final messages = state.messages;
    final latest = messages.take(4).toList();
    final today = daysUntil(event.date) == 0;
    final favCount = messages.where((m) => m.favorite).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 136),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Bunting(height: 50, flags: 9, colors: theme.buntingColors),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Marque + monogramme de la star du jour.
                Row(
                  children: [
                    Text(
                      'Souffle',
                      style: AppText.display(
                        26,
                        weight: 650,
                        italic: true,
                        color: cream,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      width: 7,
                      height: 7,
                      margin: const EdgeInsets.only(top: 10),
                      decoration: BoxDecoration(
                        color: theme.sun,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: theme.sun,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: theme.sun.withValues(alpha: 0.3),
                            blurRadius: 14,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Text(
                        initialOf(event.name),
                        style: AppText.display(
                          21,
                          weight: 800,
                          color: AppTheme.ink,
                          height: 1,
                          soft: 50,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // ------------------------------- Héros
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Joyeux anniversaire',
                            style: AppText.display(
                              21,
                              weight: 600,
                              italic: true,
                              color: theme.sun,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              event.name,
                              maxLines: 1,
                              style: AppText.display(
                                62,
                                weight: 800,
                                color: cream,
                                height: 0.98,
                                soft: 80,
                                wonk: 1,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (event.age != null)
                      Padding(
                        padding: const EdgeInsets.only(left: 6, bottom: 6, right: 2),
                        child: StarburstBadge(
                          top: '${event.age}',
                          bottom: 'ans',
                          size: 92,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    PillTag(
                      icon: LucideIcons.calendarHeart,
                      label: formatPartyDate(event.date),
                      background: cream.withValues(alpha: 0.08),
                      border: cream.withValues(alpha: 0.16),
                      foreground: cream.withValues(alpha: 0.92),
                    ),
                    PillTag(
                      icon: today
                          ? LucideIcons.partyPopper
                          : LucideIcons.clock,
                      label: countdownLabel(event.date),
                      background: today ? theme.sun : theme.accent,
                      foreground: today ? AppTheme.ink : cream,
                    ),
                  ],
                ),
                if (event.hostMessage.trim().isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    guillemets(event.hostMessage.trim()),
                    style: AppText.display(
                      17.5,
                      weight: 500,
                      italic: true,
                      color: cream.withValues(alpha: 0.88),
                      height: 1.42,
                      soft: 90,
                      wonk: 0,
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                PrimaryButton(
                  label: 'Faire circuler le téléphone',
                  icon: LucideIcons.micVocal,
                  height: 58,
                  fontSize: 16.5,
                  onTap: onRecord,
                ),
                const SizedBox(height: 10),
                OutlineButton(
                  label: 'Lancer le mode soirée',
                  icon: LucideIcons.circlePlay,
                  height: 50,
                  onTap: onOpenPartyMode,
                ),
                if (messages.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _StatsPanel(
                    messages: messages.length,
                    voices: state.voiceCount,
                    favorites: favCount,
                  ),
                ],
                const SizedBox(height: 26),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        messages.isEmpty
                            ? 'Le mur'
                            : 'Dernières dédicaces',
                        style: AppText.display(
                          22,
                          weight: 700,
                          color: cream,
                          height: 1.1,
                        ),
                      ),
                    ),
                    if (messages.isNotEmpty)
                      TextLink(
                        label: 'Tout le mur',
                        icon: LucideIcons.arrowRight,
                        color: theme.sun,
                        onTap: onSeeWall,
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (latest.isEmpty)
                  _EmptyHomeCard(
                    theme: theme,
                    onRecord: onRecord,
                  )
                else
                  SizedBox(
                    height: 228,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.fromLTRB(2, 12, 14, 12),
                      itemCount: math.min(latest.length, 4),
                      separatorBuilder: (_, _) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        return _MiniMessageCard(
                          message: latest[i],
                          index: i,
                          theme: theme,
                          onTap: onSeeWall,
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.messages,
    required this.voices,
    required this.favorites,
  });

  final int messages;
  final int voices;
  final int favorites;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppTheme.cream.withValues(alpha: 0.10)),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _Stat(value: '$messages', label: 'Dédicaces', color: theme.sun),
            _divider(),
            _Stat(value: '$voices', label: 'Vocaux', color: theme.pop1),
            _divider(),
            _Stat(
              value: '$favorites',
              label: 'Coups de cœur',
              color: theme.pop3,
            ),
          ],
        ),
      ),
    );
  }

  Widget _divider() => Container(
        width: 1,
        color: AppTheme.cream.withValues(alpha: 0.10),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, required this.color});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppText.display(
              27,
              weight: 750,
              color: color,
              height: 1.05,
              soft: 60,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.body(
              11.5,
              weight: 700,
              color: AppTheme.cream.withValues(alpha: 0.64),
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMessageCard extends StatelessWidget {
  const _MiniMessageCard({
    required this.message,
    required this.index,
    required this.theme,
    required this.onTap,
  });

  final GuestMessage message;
  final int index;
  final AppTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink;
    final paper = theme.paper(message.paperIndex);
    final tapeColors = theme.buntingColors;
    final hasText = message.text != null && message.text!.trim().isNotEmpty;
    return SizedBox(
      width: 258,
      child: PaperCard(
        color: paper,
        rotation: index.isEven ? -1.15 : 1.05,
        radius: 18,
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        showTape: true,
        tapeColor: tapeColors[(index + 1) % tapeColors.length],
        tapeAngle: index.isEven ? -0.08 : 0.07,
        tapeWidth: 56,
        onTap: onTap,
        semanticLabel: 'Dédicace de ${message.author}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Text(message.emoji, style: const TextStyle(fontSize: 17)),
                ),
                const Spacer(),
                if (message.favorite)
                  HeartIcon(size: 18, color: theme.accent)
                else
                  Text(
                    message.isVoice ? 'Vocal' : 'Mot',
                    style: AppText.body(
                      10.5,
                      weight: 800,
                      color: ink.withValues(alpha: 0.42),
                      letterSpacing: 0.3,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 9),
            if (message.isVoice) ...[
              VoicePlayerBar(message: message, compact: true),
              if (hasText) ...[
                const SizedBox(height: 8),
                Text(
                  typo(message.text!.trim()),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.display(
                    15.5,
                    weight: 500,
                    color: ink,
                    height: 1.32,
                    soft: 80,
                  ),
                ),
              ],
            ] else
              Text(
                typo(message.text?.trim() ?? ''),
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: AppText.display(
                  16.5,
                  weight: 500,
                  color: ink,
                  height: 1.36,
                  soft: 80,
                ),
              ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    safeName(message.author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      13,
                      weight: 800,
                      color: ink,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  timeAgo(message.createdAt),
                  style: AppText.body(
                    11,
                    weight: 600,
                    color: ink.withValues(alpha: 0.5),
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyHomeCard extends StatelessWidget {
  const _EmptyHomeCard({required this.theme, required this.onRecord});

  final AppTheme theme;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: PaperCard(
        color: AppTheme.cream,
        rotation: -0.9,
        radius: 22,
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
        showTape: true,
        tapeColor: theme.sun,
        tapeWidth: 70,
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.sun,
                shape: BoxShape.circle,
              ),
              child: const Text('🎤', style: TextStyle(fontSize: 26)),
            ),
            const SizedBox(height: 14),
            Text(
              'Le livre d\'or est encore vierge',
              textAlign: TextAlign.center,
              style: AppText.display(
                21,
                weight: 750,
                color: ink,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Confie le téléphone à un invité : son vocal ou son petit mot apparaîtra ici, comme par magie.',
              textAlign: TextAlign.center,
              style: AppText.body(
                13.5,
                weight: 600,
                color: ink.withValues(alpha: 0.68),
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Enregistrer le premier message',
              icon: LucideIcons.micVocal,
              height: 50,
              fontSize: 14.5,
              onTap: onRecord,
            ),
          ],
        ),
      ),
    );
  }
}

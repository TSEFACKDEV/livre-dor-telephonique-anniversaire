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
import '../widgets/pressable.dart';
import '../widgets/waveform.dart';

enum _WallFilter { all, voice, text, favorites }

/// Onglet « Le mur » : toutes les dédicaces épinglées en mosaïque.
class WallScreen extends StatefulWidget {
  const WallScreen({super.key, required this.onRecord});

  final VoidCallback onRecord;

  @override
  State<WallScreen> createState() => _WallScreenState();
}

class _WallScreenState extends State<WallScreen> {
  _WallFilter _filter = _WallFilter.all;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final all = state.messages;
    final favorites = all.where((m) => m.favorite).toList();
    final voices = all.where((m) => m.isVoice).toList();
    final texts = all.where((m) => !m.isVoice).toList();

    final filtered = switch (_filter) {
      _WallFilter.all => all,
      _WallFilter.voice => voices,
      _WallFilter.text => texts,
      _WallFilter.favorites => favorites,
    };

    final cream = AppTheme.cream;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 140),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Le mur des dédicaces',
                  style: AppText.display(
                    31,
                    weight: 750,
                    color: cream,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  all.isEmpty
                      ? 'Les mots laissés par ceux qui t\'aiment.'
                      : '${pluralize(all.length, 'dédicace')} · ${pluralize(voices.length, 'vocal', 'vocaux')} · ${favorites.length} ${favorites.length > 1 ? 'coups de cœur' : 'coup de cœur'}',
                  style: AppText.body(
                    13,
                    weight: 600,
                    color: cream.withValues(alpha: 0.62),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Toutes',
                  count: all.length,
                  icon: LucideIcons.partyPopper,
                  selected: _filter == _WallFilter.all,
                  color: theme.sun,
                  onTap: () => _setFilter(_WallFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Vocaux',
                  count: voices.length,
                  icon: LucideIcons.mic,
                  selected: _filter == _WallFilter.voice,
                  color: theme.sun,
                  onTap: () => _setFilter(_WallFilter.voice),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Textes',
                  count: texts.length,
                  icon: LucideIcons.pencil,
                  selected: _filter == _WallFilter.text,
                  color: theme.sun,
                  onTap: () => _setFilter(_WallFilter.text),
                ),
                const SizedBox(width: 8),
                _FilterChip(
                  label: 'Coups de cœur',
                  count: favorites.length,
                  icon: LucideIcons.heart,
                  selected: _filter == _WallFilter.favorites,
                  color: theme.sun,
                  onTap: () => _setFilter(_WallFilter.favorites),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (all.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _EmptyWall(
                theme: theme,
                title: 'Le mur attend sa première voix',
                body:
                    'Passe le téléphone à un invité : il enregistre un vocal ou écrit un petit mot, et la magie opère.',
                actionLabel: 'Enregistrer un message',
                onAction: widget.onRecord,
              ),
            )
          else if (filtered.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: _EmptyWall(
                theme: theme,
                emoji: '🔎',
                title: switch (_filter) {
                  _WallFilter.voice => 'Pas encore de vocal',
                  _WallFilter.text => 'Pas encore de texte',
                  _WallFilter.favorites => 'Aucun coup de cœur',
                  _WallFilter.all => 'Rien ici',
                },
                body: switch (_filter) {
                  _WallFilter.voice =>
                    'Les messages vocaux apparaîtront ici dès qu\'un invité s\'enregistre.',
                  _WallFilter.text =>
                    'Les petits mots écrits apparaîtront ici.',
                  _WallFilter.favorites =>
                    'Touche le cœur d\'une dédicace pour la retrouver ici.',
                  _WallFilter.all => '',
                },
                actionLabel: 'Voir toutes les dédicaces',
                onAction: () => _setFilter(_WallFilter.all),
              ),
            )
          else
            _Masonry(messages: filtered),
        ],
      ),
    );
  }

  void _setFilter(_WallFilter filter) {
    if (_filter == filter) return;
    AppStateScope.read(context).selectionHaptic();
    setState(() => _filter = filter);
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.count,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      semanticLabel: '$label, $count',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: selected ? color : cream.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? color : cream.withValues(alpha: 0.14),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected ? AppTheme.ink : cream.withValues(alpha: 0.8),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppText.body(
                13,
                weight: 800,
                color: selected ? AppTheme.ink : cream.withValues(alpha: 0.88),
                height: 1.1,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: AppText.body(
                12,
                weight: 800,
                color: selected
                    ? AppTheme.ink.withValues(alpha: 0.65)
                    : cream.withValues(alpha: 0.5),
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Masonry extends StatelessWidget {
  const _Masonry({required this.messages});

  final List<GuestMessage> messages;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth - 36;
        final colWidth = (totalWidth - 12) / 2;
        final columns = <List<int>>[[], []];
        final heights = [0.0, 0.0];
        for (var i = 0; i < messages.length; i++) {
          final c = heights[0] <= heights[1] ? 0 : 1;
          columns[c].add(i);
          heights[c] += _estimateHeight(messages[i], colWidth);
        }
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  children: [
                    for (var k = 0; k < columns[0].length; k++)
                      _StaggeredReveal(
                        key: ValueKey('L_${messages[columns[0][k]].id}'),
                        order: columns[0][k],
                        child: _MessageCard(
                          key: ValueKey(messages[columns[0][k]].id),
                          message: messages[columns[0][k]],
                          index: columns[0][k],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  children: [
                    for (var k = 0; k < columns[1].length; k++)
                      _StaggeredReveal(
                        key: ValueKey('R_${messages[columns[1][k]].id}'),
                        order: columns[1][k],
                        child: _MessageCard(
                          key: ValueKey(messages[columns[1][k]].id),
                          message: messages[columns[1][k]],
                          index: columns[1][k],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  double _estimateHeight(GuestMessage m, double colWidth) {
    final charsPerLine = math.max(10.0, (colWidth - 26) / (m.isVoice ? 7.4 : 8.1));
    double textHeight(String text, double lineHeight) {
      final lines = (text.length / charsPerLine).ceil().clamp(1, 14);
      return lines * lineHeight + 2;
    }

    var h = 22.0; // marges haut/bas de la carte dans la colonne
    h += 36 + 10; // ligne émoji + cœur
    if (m.isVoice) {
      h += 66; // lecteur audio compact
      final text = m.text?.trim() ?? '';
      if (text.isNotEmpty) {
        h += 8 + textHeight(text, 21.0);
      }
    } else {
      h += textHeight(m.text?.trim() ?? '', 23.0);
    }
    h += 12 + 18; // pied auteur
    h += 28; // padding vertical
    return h;
  }
}

class _StaggeredReveal extends StatefulWidget {
  const _StaggeredReveal({super.key, required this.order, required this.child});

  final int order;
  final Widget child;

  @override
  State<_StaggeredReveal> createState() => _StaggeredRevealState();
}

class _StaggeredRevealState extends State<_StaggeredReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final double _startFraction;

  @override
  void initState() {
    super.initState();
    final delayMs = math.min(widget.order, 7) * 42;
    _startFraction = delayMs / (delayMs + 320);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: delayMs + 320),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) && _controller.value < 1) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Interval(_startFraction, 1, curve: const Cubic(0.23, 1, 0.32, 1)),
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (context, child) {
        final t = curved.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * 16),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({super.key, required this.message, required this.index});

  final GuestMessage message;
  final int index;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final ink = AppTheme.ink;
    final paper = theme.paper(message.paperIndex);
    final tapeColors = theme.buntingColors;
    final hasText = message.text != null && message.text!.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.only(top: 10, bottom: 16, left: 3, right: 3),
      child: PaperCard(
        color: paper,
        rotation: index.isEven ? -0.85 : 0.75,
        radius: 18,
        padding: const EdgeInsets.fromLTRB(13, 13, 10, 12),
        showTape: true,
        tapeColor: tapeColors[(index + 1) % tapeColors.length],
        tapeAngle: index.isEven ? -0.08 : 0.07,
        tapeWidth: 50,
        onLongPress: () => _openActions(context, message),
        semanticLabel: 'Dédicace de ${message.author}',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Text(message.emoji, style: const TextStyle(fontSize: 18)),
                ),
                const Spacer(),
                _HeartButton(message: message),
                const SizedBox(width: 2),
                Pressable(
                  onTap: () => _openActions(context, message),
                  scale: 0.88,
                  semanticLabel: 'Options de la dédicace de ${message.author}',
                  child: SizedBox(
                    width: 32,
                    height: 40,
                    child: Icon(
                      LucideIcons.ellipsis,
                      size: 21,
                      color: ink.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (message.isVoice) ...[
              VoicePlayerBar(message: message, compact: true),
              if (hasText) ...[
                const SizedBox(height: 9),
                Text(
                  typo(message.text!.trim()),
                  style: AppText.display(
                    15,
                    weight: 500,
                    color: ink,
                    height: 1.38,
                    soft: 85,
                  ),
                ),
              ],
            ] else
              Text(
                typo(message.text?.trim() ?? ''),
                style: AppText.display(
                  16.5,
                  weight: 500,
                  color: ink,
                  height: 1.4,
                  soft: 85,
                ),
              ),
            const SizedBox(height: 11),
            Row(
              children: [
                Expanded(
                  child: Text(
                    safeName(message.author),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      13.5,
                      weight: 800,
                      color: ink,
                      height: 1.1,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  timeAgo(message.createdAt),
                  style: AppText.body(
                    11,
                    weight: 600,
                    color: ink.withValues(alpha: 0.48),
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

  void _openActions(BuildContext context, GuestMessage message) {
    AppStateScope.read(context).selectionHaptic();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _MessageActionsSheet(message: message),
    );
  }
}

class _HeartButton extends StatelessWidget {
  const _HeartButton({required this.message});

  final GuestMessage message;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final ink = AppTheme.ink;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final fav = message.favorite;

    return Pressable(
      onTap: () async {
        await state.lightHaptic();
        await state.toggleFavorite(message.id);
      },
      scale: 0.86,
      semanticLabel: fav
          ? 'Retirer des coups de cœur'
          : 'Ajouter aux coups de cœur',
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: TweenAnimationBuilder<double>(
            key: ValueKey(fav),
            tween: Tween(begin: fav && !reduceMotion ? 0.7 : 1.0, end: 1.0),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: HeartIcon(
              size: 23,
              color: fav ? theme.accent : ink.withValues(alpha: 0.36),
              filled: fav,
            ),
          ),
        ),
      ),
    );
  }
}

class _MessageActionsSheet extends StatelessWidget {
  const _MessageActionsSheet({required this.message});

  final GuestMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final cream = AppTheme.cream;
    final state = AppStateScope.read(context);
    final preview = message.text?.trim();

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        decoration: BoxDecoration(
          color: theme.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: cream.withValues(alpha: 0.12)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cream.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: cream.withValues(alpha: 0.08),
                    shape: BoxShape.circle,
                  ),
                  child: Text(message.emoji, style: const TextStyle(fontSize: 21)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Dédicace de ${safeName(message.author)}',
                        style: AppText.display(
                          20,
                          weight: 700,
                          color: cream,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${message.isVoice ? 'Message vocal' : 'Petit mot'} · ${timeAgo(message.createdAt)}',
                        style: AppText.body(
                          12.5,
                          weight: 600,
                          color: cream.withValues(alpha: 0.6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (preview != null && preview.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                guillemets(truncate(preview, 130)),
                style: AppText.display(
                  15.5,
                  weight: 500,
                  italic: true,
                  color: cream.withValues(alpha: 0.78),
                  height: 1.4,
                ),
              ),
            ],
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Supprimer la dédicace',
              icon: LucideIcons.trash2,
              color: const Color(0xFFE5484D),
              height: 52,
              onTap: () async {
                Navigator.of(context).pop();
                await state.lightHaptic();
                await state.deleteMessage(message.id);
              },
            ),
            const SizedBox(height: 8),
            OutlineButton(
              label: 'Annuler',
              height: 48,
              onTap: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyWall extends StatelessWidget {
  const _EmptyWall({
    required this.theme,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
    this.emoji = '🎤',
  });

  final AppTheme theme;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;
  final String emoji;

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: PaperCard(
        color: AppTheme.cream,
        rotation: -0.8,
        radius: 24,
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
        showTape: true,
        tapeColor: theme.sun,
        tapeWidth: 72,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.sun,
                shape: BoxShape.circle,
              ),
              child: Text(emoji, style: const TextStyle(fontSize: 28)),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppText.display(
                22,
                weight: 750,
                color: ink,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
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
              label: actionLabel,
              icon: LucideIcons.sparkles,
              height: 50,
              fontSize: 14.5,
              onTap: onAction,
            ),
          ],
        ),
      ),
    );
  }
}

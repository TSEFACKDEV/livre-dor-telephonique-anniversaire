import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../models/models.dart';
import '../services/pdf_service.dart';
import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/buttons.dart';
import '../widgets/heart_icon.dart';
import '../widgets/paper.dart';
import '../widgets/party_background.dart';

/// Onglet « Souvenirs » : statistiques, carte à partager et export PDF.
class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key, required this.onOpenPartyMode});

  final VoidCallback onOpenPartyMode;

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  final GlobalKey _posterKey = GlobalKey();
  bool _sharingCard = false;
  bool _sharingPdf = false;

  Future<void> _shareCard() async {
    if (_sharingCard) return;
    setState(() => _sharingCard = true);
    final state = AppStateScope.read(context);
    final event = state.activeEvent;
    final origin = _shareOrigin();
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary = _posterKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null || event == null) {
        throw StateError('Carte indisponible');
      }
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) throw StateError('Image vide');
      final dir = await getTemporaryDirectory();
      final file = File(p.join(dir.path, 'souffle_carte_souvenir.png'));
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);
      await state.lightHaptic();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: 'La carte souvenir de l\'anniversaire de ${event.name} ✨',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        showSouffleToast(
          context,
          'Impossible de partager la carte pour le moment.',
          icon: LucideIcons.circleAlert,
        );
      }
    } finally {
      if (mounted) setState(() => _sharingCard = false);
    }
  }

  Future<void> _sharePdf() async {
    if (_sharingPdf) return;
    setState(() => _sharingPdf = true);
    final state = AppStateScope.read(context);
    final event = state.activeEvent;
    final origin = _shareOrigin();
    try {
      if (event == null) throw StateError('Aucun livre');
      final bytes = await PdfService.buildGuestbook(
        event: event,
        messages: state.messages,
        generatedAt: DateTime.now(),
        appTheme: state.theme,
      );
      final dir = await getTemporaryDirectory();
      final safeName = event.name
          .replaceAll(RegExp(r'[^a-zA-Z0-9À-ÿ _-]'), '')
          .trim()
          .replaceAll(' ', '_');
      final file = File(
        p.join(dir.path, 'Souffle_livre_dor_${safeName.isEmpty ? 'anniversaire' : safeName}.pdf'),
      );
      await file.writeAsBytes(bytes, flush: true);
      await state.lightHaptic();
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'application/pdf')],
          subject: 'Le livre d\'or de ${event.name}',
          text: 'Le livre d\'or de ${event.name}, à conserver précieusement.',
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      if (mounted) {
        showSouffleToast(
          context,
          'L\'export PDF a échoué. Réessaie dans un instant.',
          icon: LucideIcons.circleAlert,
        );
      }
    } finally {
      if (mounted) setState(() => _sharingPdf = false);
    }
  }

  Rect? _shareOrigin() {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final event = state.activeEvent;
    if (event == null) return const SizedBox.shrink();
    final cream = AppTheme.cream;
    final messages = state.messages;
    final favorites = messages.where((m) => m.favorite).toList();
    final guest = state.mostActiveGuest;

    final featured = favorites.isNotEmpty
        ? favorites.first
        : (messages.isNotEmpty ? messages.first : null);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 140),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Souvenirs',
              style: AppText.display(
                32,
                weight: 750,
                color: cream,
                height: 1.08,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Tout ce qui a été dit, gardé précieusement.',
              style: AppText.body(
                13.5,
                weight: 600,
                color: cream.withValues(alpha: 0.62),
              ),
            ),
            const SizedBox(height: 18),
            // ------------------------------------------------ Statistiques
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _StatTicket(
                    value: '${messages.length}',
                    label: 'Dédicaces',
                    icon: LucideIcons.messageCircle,
                    color: theme.paper(0),
                    accent: theme.accent,
                    rotation: -1.1,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatTicket(
                    value: '${state.voiceCount}',
                    label: 'Messages vocaux',
                    icon: LucideIcons.micVocal,
                    color: theme.paper(1),
                    accent: AppTheme.ink,
                    rotation: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _StatTicket(
                    value: state.totalAudioMs > 0
                        ? formatTotalDuration(state.totalAudioMs)
                        : '—',
                    label: 'De voix enregistrée',
                    icon: LucideIcons.audioLines,
                    color: theme.paper(2),
                    accent: AppTheme.ink,
                    rotation: 0.9,
                    smaller: state.totalAudioMs >= 60000,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatTicket(
                    value: '${favorites.length}',
                    label: 'Coups de cœur',
                    icon: LucideIcons.heart,
                    color: theme.paper(3),
                    accent: theme.accent,
                    rotation: -1.0,
                  ),
                ),
              ],
            ),
            if (guest != null && guest.value > 1) ...[
              const SizedBox(height: 10),
              PillTag(
                icon: LucideIcons.crown,
                label:
                    '${guest.key} mène la danse avec ${pluralize(guest.value, 'dédicace')}',
                background: cream.withValues(alpha: 0.07),
                border: cream.withValues(alpha: 0.12),
                foreground: cream.withValues(alpha: 0.86),
              ),
            ],
            const SizedBox(height: 26),
            // ------------------------------------------------ Carte souvenir
            Text(
              'La carte souvenir',
              style: AppText.display(
                23,
                weight: 700,
                color: cream,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Un poster à envoyer à tous ceux qui n\'ont pas pu être là.',
              style: AppText.body(
                13,
                weight: 600,
                color: cream.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 26,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(26),
                child: RepaintBoundary(
                  key: _posterKey,
                  child: MemoryPoster(
                    event: event,
                    theme: theme,
                    messageCount: messages.length,
                    voiceCount: state.voiceCount,
                    favoriteCount: favorites.length,
                    featured: featured,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            PrimaryButton(
              label: 'Partager la carte',
              icon: LucideIcons.share2,
              loading: _sharingCard,
              onTap: _shareCard,
            ),
            const SizedBox(height: 22),
            // ------------------------------------------------ Export PDF
            _FeatureCard(
              theme: theme,
              icon: LucideIcons.fileText,
              iconBackground: theme.sun,
              iconColor: AppTheme.ink,
              title: 'Le livre d\'or en PDF',
              description:
                  'Toutes les dédicaces mises en page avec soin, prêtes à imprimer ou à envoyer sur la famille.',
              action: OutlineButton(
                label: 'Exporter en PDF',
                icon: LucideIcons.download,
                height: 48,
                fontSize: 14.5,
                onTap: _sharePdf,
              ),
              busy: _sharingPdf,
            ),
            const SizedBox(height: 12),
            // ------------------------------------------------ Mode soirée
            _FeatureCard(
              theme: theme,
              icon: LucideIcons.tv,
              iconBackground: theme.accent,
              iconColor: AppTheme.cream,
              title: 'Mode soirée',
              description:
                  'Branche ton téléphone sur une enceinte ou la télé : les dédicaces défilent en grand et les vocaux s\'enchaînent.',
              action: OutlineButton(
                label: 'Lancer le mode soirée',
                icon: LucideIcons.circlePlay,
                height: 48,
                fontSize: 14.5,
                onTap: widget.onOpenPartyMode,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatTicket extends StatelessWidget {
  const _StatTicket({
    required this.value,
    required this.label,
    required this.icon,
    required this.color,
    required this.accent,
    required this.rotation,
    this.smaller = false,
  });

  final String value;
  final String label;
  final IconData icon;
  final Color color;
  final Color accent;
  final double rotation;
  final bool smaller;

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink;
    return PaperCard(
      color: color,
      rotation: rotation,
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 14, 12, 12),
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
                  color: accent.withValues(alpha: accent == ink ? 0.1 : 0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 17, color: accent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: AppText.display(
                smaller ? 27 : 34,
                weight: 800,
                color: ink,
                height: 1.0,
                soft: 60,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: AppText.body(
              12,
              weight: 700,
              color: ink.withValues(alpha: 0.6),
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.theme,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.title,
    required this.description,
    required this.action,
    this.busy = false,
  });

  final AppTheme theme;
  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String title;
  final String description;
  final Widget action;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cream.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, size: 23, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.display(
                        19,
                        weight: 700,
                        color: cream,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: AppText.body(
                        12.5,
                        weight: 600,
                        color: cream.withValues(alpha: 0.64),
                        height: 1.42,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (busy)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: AppTheme.cream,
                  ),
                ),
              ),
            )
          else
            action,
        ],
      ),
    );
  }
}

/// Poster « carte souvenir » capturé en image puis partagé.
class MemoryPoster extends StatelessWidget {
  const MemoryPoster({
    super.key,
    required this.event,
    required this.theme,
    required this.messageCount,
    required this.voiceCount,
    required this.favoriteCount,
    required this.featured,
  });

  final BirthdayEvent event;
  final AppTheme theme;
  final int messageCount;
  final int voiceCount;
  final int favoriteCount;
  final GuestMessage? featured;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    final ink = AppTheme.ink;
    final quote = _quoteOf(featured);

    return AspectRatio(
      aspectRatio: 4 / 5,
        child: DecoratedBox(
          decoration: BoxDecoration(gradient: theme.backgroundGradient),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: -90,
                right: -70,
                width: 260,
                height: 260,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        theme.glow.withValues(alpha: 0.55),
                        theme.glow.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: -100,
                left: -80,
                width: 260,
                height: 260,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        theme.accent.withValues(alpha: 0.22),
                        theme.accent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Bunting(height: 48, flags: 7, colors: theme.buntingColors),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 56, 22, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Souffle',
                          style: AppText.display(
                            20,
                            weight: 650,
                            italic: true,
                            color: cream,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 6,
                          height: 6,
                          margin: const EdgeInsets.only(top: 7),
                          decoration: BoxDecoration(
                            color: theme.sun,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'Carte souvenir',
                          style: AppText.body(
                            11,
                            weight: 700,
                            color: cream.withValues(alpha: 0.62),
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      'Joyeux anniversaire,',
                      style: AppText.display(
                        22,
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
                          52,
                          weight: 800,
                          color: cream,
                          height: 0.98,
                          soft: 80,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: [
                        if (event.age != null)
                          PillTag(
                            label: '${event.age} ans',
                            background: theme.sun,
                            foreground: ink,
                            fontSize: 11.5,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 6,
                            ),
                          ),
                        PillTag(
                          label: formatShortDate(event.date),
                          foreground: cream,
                          border: cream.withValues(alpha: 0.25),
                          fontSize: 11.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (featured != null) ...[
                      Container(
                        padding: const EdgeInsets.only(left: 11),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: theme.accent, width: 2.6),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              guillemets(quote.text),
                              maxLines: 4,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(
                                15.5,
                                weight: 500,
                                italic: true,
                                color: cream.withValues(alpha: 0.94),
                                height: 1.42,
                                soft: 85,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '— ${safeName(featured!.author)}${quote.suffix}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(
                                11.5,
                                weight: 800,
                                color: cream.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else
                      Text(
                        event.hostMessage.trim().isNotEmpty
                            ? guillemets(event.hostMessage.trim())
                            : 'Le livre d\'or est encore vierge… pour quelques minutes.',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.display(
                          15.5,
                          weight: 500,
                          italic: true,
                          color: cream.withValues(alpha: 0.9),
                          height: 1.42,
                        ),
                      ),
                    const Spacer(),
                    Container(
                      height: 1,
                      color: cream.withValues(alpha: 0.14),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: theme.sun,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            messageCount == 0
                                ? 'Le livre d\'or qui se raconte à voix haute'
                                : '${pluralize(messageCount, 'dédicace')} · ${pluralize(voiceCount, 'vocal', 'vocaux')}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(
                              11.5,
                              weight: 700,
                              color: cream.withValues(alpha: 0.8),
                            ),
                          ),
                        ),
                        if (favoriteCount > 0) ...[
                          HeartIcon(size: 13, color: theme.accent),
                          const SizedBox(width: 4),
                          Text(
                            '$favoriteCount',
                            style: AppText.body(
                              11.5,
                              weight: 800,
                              color: cream.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
  }

  ({String text, String suffix}) _quoteOf(GuestMessage? message) {
    if (message == null) return (text: '', suffix: '');
    final text = message.text?.trim() ?? '';
    if (message.isVoice) {
      if (text.isNotEmpty) {
        return (text: text, suffix: ' · message vocal');
      }
      return (
        text: 'Un message vocal rien que pour toi, plein de tendresse.',
        suffix: ' · ${formatMs(message.audioDurationMs)}',
      );
    }
    return (text: text, suffix: '');
  }
}

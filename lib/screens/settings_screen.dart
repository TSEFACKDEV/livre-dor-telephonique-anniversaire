import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/buttons.dart';
import '../widgets/event_editor_sheet.dart';
import '../widgets/pressable.dart';

/// Onglet « Réglages » : événement, ambiances, livres d'or et données.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onGoHome});

  final VoidCallback onGoHome;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final event = state.activeEvent;
    if (event == null) return const SizedBox.shrink();
    final cream = AppTheme.cream;
    final ink = AppTheme.ink;
    final activeCount = state.messages.length;

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 140),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Réglages',
              style: AppText.display(
                32,
                weight: 750,
                color: cream,
                height: 1.08,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'Votre livre d\'or, à votre goût.',
              style: AppText.body(
                13.5,
                weight: 600,
                color: cream.withValues(alpha: 0.62),
              ),
            ),
            const SizedBox(height: 18),
            // ------------------------------------------------ Livre actif
            _Panel(
              theme: theme,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: theme.sun,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          initialOf(event.name),
                          style: AppText.display(
                            26,
                            weight: 800,
                            color: ink,
                            height: 1,
                            soft: 50,
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(
                                24,
                                weight: 750,
                                color: cream,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${event.age != null ? '${event.age} ans · ' : ''}${formatPartyDate(event.date)}',
                              style: AppText.body(
                                13,
                                weight: 600,
                                color: cream.withValues(alpha: 0.64),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  if (event.hostMessage.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      guillemets(event.hostMessage.trim()),
                      style: AppText.display(
                        15.5,
                        weight: 500,
                        italic: true,
                        color: cream.withValues(alpha: 0.76),
                        height: 1.42,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  OutlineButton(
                    label: 'Modifier l\'événement',
                    icon: LucideIcons.pencil,
                    height: 46,
                    fontSize: 14,
                    onTap: () async {
                      final saved = await showEventEditorSheet(
                        context,
                        event: event,
                      );
                      if (saved == true && context.mounted) {
                        showSouffleToast(
                          context,
                          'Événement mis à jour.',
                          icon: LucideIcons.circleCheck,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // ------------------------------------------------ Ambiance
            _SectionTitle('Ambiance', theme: theme),
            const SizedBox(height: 10),
            _Panel(
              theme: theme,
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final t in AppTheme.all)
                    Expanded(
                      child: _ThemeChoice(
                        theme: t,
                        selected: t.id == event.themeId,
                        onTap: () async {
                          if (t.id == event.themeId) return;
                          await state.selectionHaptic();
                          await state.setTheme(t.id);
                        },
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // ------------------------------------------------ Mes livres d'or
            _SectionTitle('Mes livres d\'or', theme: theme),
            const SizedBox(height: 10),
            for (final e in state.events) ...[
              _EventRow(
                eventId: e.id,
                isActive: e.id == event.id,
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 2),
            OutlineButton(
              label: 'Créer un nouveau livre d\'or',
              icon: LucideIcons.plus,
              height: 48,
              fontSize: 14,
              onTap: () async {
                final saved = await showEventEditorSheet(context);
                if (saved == true && context.mounted) {
                  onGoHome();
                  showSouffleToast(
                    context,
                    'Nouveau livre d\'or ouvert !',
                    icon: LucideIcons.sparkles,
                    iconColor: state.theme.sun,
                  );
                }
              },
            ),
            const SizedBox(height: 24),
            // ------------------------------------------------ Préférences
            _SectionTitle('Préférences', theme: theme),
            const SizedBox(height: 10),
            _Panel(
              theme: theme,
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.sun.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.heartHandshake,
                      size: 20,
                      color: theme.sun,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Retours vibrants',
                          style: AppText.body(
                            15,
                            weight: 800,
                            color: cream,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Un petit frisson quand une dédicace est déposée.',
                          style: AppText.body(
                            12.5,
                            weight: 600,
                            color: cream.withValues(alpha: 0.58),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: state.hapticsEnabled,
                    onChanged: (value) async {
                      await state.setHapticsEnabled(value);
                      if (value) await state.lightHaptic();
                    },
                    thumbColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? ink
                          : cream.withValues(alpha: 0.8),
                    ),
                    trackColor: WidgetStateProperty.resolveWith(
                      (states) => states.contains(WidgetState.selected)
                          ? theme.sun
                          : cream.withValues(alpha: 0.16),
                    ),
                    trackOutlineColor:
                        const WidgetStatePropertyAll(Colors.transparent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // ------------------------------------------------ Données
            _SectionTitle('Données', theme: theme),
            const SizedBox(height: 10),
            _Panel(
              theme: theme,
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  _DangerRow(
                    icon: LucideIcons.trash2,
                    title: 'Effacer toutes les dédicaces',
                    subtitle: activeCount == 0
                        ? 'Le livre est déjà vide.'
                        : '${pluralize(activeCount, 'dédicace')} seront supprimées de « ${event.name} ».',
                    enabled: activeCount > 0,
                    onTap: () async {
                      final ok = await _confirm(
                        context,
                        title: 'Tout effacer ?',
                        body:
                            'Les ${pluralize(activeCount, 'dédicace')} du livre de ${event.name} et leurs vocaux seront définitivement supprimés.',
                        confirmLabel: 'Tout effacer',
                      );
                      if (ok != true || !context.mounted) return;
                      await state.lightHaptic();
                      await state.clearActiveEventMessages();
                      if (context.mounted) {
                        showSouffleToast(
                          context,
                          'Le livre de ${event.name} est tout neuf.',
                          icon: LucideIcons.sparkles,
                          iconColor: state.theme.sun,
                        );
                      }
                    },
                  ),
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: cream.withValues(alpha: 0.08),
                  ),
                  _DangerRow(
                    icon: LucideIcons.circleX,
                    title: 'Supprimer ce livre d\'or',
                    subtitle:
                        'Le livre de ${event.name} et tout son contenu seront effacés.',
                    enabled: true,
                    onTap: () async {
                      final ok = await _confirm(
                        context,
                        title: 'Supprimer ce livre ?',
                        body:
                            'Le livre d\'or de ${event.name}, ses ${pluralize(activeCount, 'dédicace')} et ses fichiers audio seront définitivement supprimés.',
                        confirmLabel: 'Supprimer le livre',
                      );
                      if (ok != true || !context.mounted) return;
                      await state.lightHaptic();
                      final hadOthers = state.events.length > 1;
                      await state.deleteEvent(event.id);
                      if (hadOthers && context.mounted) {
                        onGoHome();
                        showSouffleToast(
                          context,
                          'Livre d\'or supprimé.',
                          icon: LucideIcons.circleCheck,
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 26),
            Center(
              child: Column(
                children: [
                  Text(
                    'Souffle · version 1.0.0',
                    style: AppText.body(
                      12.5,
                      weight: 700,
                      color: cream.withValues(alpha: 0.5),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Le livre d\'or qui se raconte à voix haute.',
                    style: AppText.display(
                      16,
                      weight: 500,
                      italic: true,
                      color: cream.withValues(alpha: 0.55),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tout reste sur votre téléphone, même sans réseau.',
                    style: AppText.body(
                      11.5,
                      weight: 600,
                      color: cream.withValues(alpha: 0.38),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool?> _confirm(
    BuildContext context, {
    required String title,
    required String body,
    required String confirmLabel,
  }) {
    final theme = context.appTheme;
    final cream = AppTheme.cream;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(26),
          side: BorderSide(color: cream.withValues(alpha: 0.12)),
        ),
        titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
        contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
        actionsPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        title: Text(
          title,
          style: AppText.display(23, weight: 750, color: cream, height: 1.1),
        ),
        content: Text(
          body,
          style: AppText.body(
            14,
            weight: 600,
            color: cream.withValues(alpha: 0.72),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Annuler',
              style: AppText.body(14.5, weight: 700, color: cream.withValues(alpha: 0.78)),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE5484D),
              foregroundColor: cream,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              shape: const StadiumBorder(),
              textStyle: AppText.body(14.5, weight: 800, color: cream),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label, {required this.theme});

  final String label;
  final AppTheme theme;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: AppText.display(
        21,
        weight: 700,
        color: AppTheme.cream,
        height: 1.1,
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.theme,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final AppTheme theme;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.cream.withValues(alpha: 0.10)),
      ),
      child: child,
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AppTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Pressable(
      onTap: onTap,
      scale: 0.93,
      semanticLabel: 'Ambiance ${theme.name}',
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? cream : Colors.transparent,
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [theme.bgTop, theme.accent, theme.sun],
                      stops: const [0.0, 0.65, 1.0],
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
                if (selected)
                  const Icon(
                    LucideIcons.check,
                    size: 18,
                    color: AppTheme.cream,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            theme.name.split(' ').first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.body(
              11.5,
              weight: selected ? 800 : 600,
              color: cream.withValues(alpha: selected ? 0.95 : 0.6),
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventRow extends StatelessWidget {
  const _EventRow({required this.eventId, required this.isActive});

  final String eventId;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final cream = AppTheme.cream;
    final ink = AppTheme.ink;
    final event = state.events.firstWhere((e) => e.id == eventId);
    final count = state.messages
        .where((m) => m.eventId == eventId)
        .length;

    return Container(
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: isActive ? 0.62 : 0.4),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isActive
              ? theme.sun.withValues(alpha: 0.45)
              : cream.withValues(alpha: 0.08),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.transparent,
          onTap: () async {
            if (isActive) return;
            await state.selectionHaptic();
            await state.switchEvent(eventId);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isActive
                        ? theme.sun
                        : cream.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    initialOf(event.name),
                    style: AppText.display(
                      19,
                      weight: 800,
                      color: isActive ? ink : cream,
                      height: 1,
                      soft: 50,
                    ),
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              event.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(
                                15,
                                weight: 800,
                                color: cream,
                                height: 1.15,
                              ),
                            ),
                          ),
                          if (isActive) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: theme.sun.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Ouvert',
                                style: AppText.body(
                                  10.5,
                                  weight: 800,
                                  color: theme.sun,
                                  height: 1.1,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatPartyDate(event.date)} · ${pluralize(count, 'dédicace')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(
                          12,
                          weight: 600,
                          color: cream.withValues(alpha: 0.56),
                        ),
                      ),
                    ],
                  ),
                ),
                Pressable(
                  onTap: () async {
                    await state.lightHaptic();
                    if (!context.mounted) return;
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        backgroundColor: theme.surface,
                        surfaceTintColor: Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                          side: BorderSide(
                            color: cream.withValues(alpha: 0.12),
                          ),
                        ),
                        title: Text(
                          'Supprimer « ${event.name} » ?',
                          style: AppText.display(
                            22,
                            weight: 750,
                            color: cream,
                            height: 1.1,
                          ),
                        ),
                        content: Text(
                          'Ses ${pluralize(count, 'dédicace')} et leurs vocaux seront définitivement supprimés.',
                          style: AppText.body(
                            14,
                            weight: 600,
                            color: cream.withValues(alpha: 0.72),
                            height: 1.45,
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: Text(
                              'Annuler',
                              style: AppText.body(
                                14.5,
                                weight: 700,
                                color: cream.withValues(alpha: 0.78),
                              ),
                            ),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFE5484D),
                              foregroundColor: cream,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 12,
                              ),
                              shape: const StadiumBorder(),
                              textStyle: AppText.body(
                                14.5,
                                weight: 800,
                                color: cream,
                              ),
                            ),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Supprimer'),
                          ),
                        ],
                      ),
                    );
                    if (ok != true) return;
                    final hadOthers = state.events.length > 1;
                    await state.deleteEvent(eventId);
                    if (context.mounted && hadOthers) {
                      showSouffleToast(
                        context,
                        'Livre d\'or supprimé.',
                        icon: LucideIcons.circleCheck,
                      );
                    }
                  },
                  scale: 0.88,
                  semanticLabel: 'Supprimer le livre d\'or de ${event.name}',
                  child: SizedBox(
                    width: 42,
                    height: 42,
                    child: Icon(
                      LucideIcons.trash2,
                      size: 19,
                      color: cream.withValues(alpha: 0.45),
                    ),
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

class _DangerRow extends StatelessWidget {
  const _DangerRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.enabled,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    const danger = Color(0xFFFF8E86);
    return Pressable(
      onTap: enabled ? onTap : null,
      enabled: enabled,
      scale: 0.985,
      semanticLabel: title,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: danger.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 19, color: danger),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.body(
                        14.5,
                        weight: 800,
                        color: cream,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppText.body(
                        12,
                        weight: 600,
                        color: cream.withValues(alpha: 0.56),
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                LucideIcons.chevronRight,
                size: 16,
                color: cream.withValues(alpha: 0.35),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import 'pressable.dart';

/// Contrôleurs du formulaire d'événement (création et édition).
class EventFormController {
  EventFormController({
    String name = '',
    String age = '',
    String hostMessage = '',
    DateTime? date,
    this.themeId = 'confetti',
  })  : nameController = TextEditingController(text: name),
        ageController = TextEditingController(text: age),
        messageController = TextEditingController(text: hostMessage),
        date = dateOnly(date ?? DateTime.now());

  final TextEditingController nameController;
  final TextEditingController ageController;
  final TextEditingController messageController;
  DateTime date;
  String themeId;

  int? get parsedAge {
    final n = int.tryParse(ageController.text.trim());
    if (n == null || n < 1 || n > 130) return null;
    return n;
  }

  bool get isValid => nameController.text.trim().isNotEmpty;

  void dispose() {
    nameController.dispose();
    ageController.dispose();
    messageController.dispose();
  }
}

/// Ouvre le sélecteur de date aux couleurs de Souffle.
Future<DateTime?> pickPartyDate(BuildContext context, DateTime initial) {
  final theme = context.appTheme;
  final now = DateTime.now();
  return showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(now.year - 5, 1, 1),
    lastDate: DateTime(now.year + 15, 12, 31),
    helpText: 'Date de la fête',
    cancelText: 'Annuler',
    confirmText: 'Choisir',
    builder: (ctx, child) {
      return Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.dark(
            primary: theme.sun,
            onPrimary: AppTheme.ink,
            surface: theme.surface,
            onSurface: AppTheme.cream,
            secondary: theme.accent,
            onSecondary: AppTheme.cream,
          ),
          datePickerTheme: DatePickerThemeData(
            backgroundColor: theme.surface,
            surfaceTintColor: Colors.transparent,
            headerForegroundColor: AppTheme.cream,
            headerBackgroundColor: theme.bgTop,
            dayForegroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.disabled)) {
                return AppTheme.cream.withValues(alpha: 0.25);
              }
              if (states.contains(WidgetState.selected)) {
                return AppTheme.ink;
              }
              return AppTheme.cream;
            }),
            dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return theme.sun;
              return null;
            }),
            todayForegroundColor: WidgetStateProperty.resolveWith((states) {
              if (states.contains(WidgetState.selected)) return AppTheme.ink;
              return theme.sun;
            }),
            todayBorder: BorderSide(color: theme.sun, width: 1.2),
            yearForegroundColor: WidgetStatePropertyAll(AppTheme.cream),
            dividerColor: AppTheme.cream.withValues(alpha: 0.12),
          ),
        ),
        child: child!,
      );
    },
  );
}

/// Champs de l'événement, posés sur une carte papier (onboarding & édition).
class EventFormFields extends StatelessWidget {
  const EventFormFields({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onThemeChanged,
    this.accentColor,
  });

  final EventFormController controller;
  final VoidCallback onChanged;
  final ValueChanged<String> onThemeChanged;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.byId(controller.themeId);
    final accent = accentColor ?? theme.accent;
    final ink = AppTheme.ink;
    final inkSoft = AppTheme.ink.withValues(alpha: 0.55);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label('La star du jour', inkSoft),
        const SizedBox(height: 2),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: controller.nameController,
                onChanged: (_) => onChanged(),
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                maxLength: 24,
                style: AppText.display(26, weight: 700, color: ink, height: 1.1),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: 'Léa',
                  hintStyle: AppText.display(
                    26,
                    weight: 500,
                    color: ink.withValues(alpha: 0.28),
                    height: 1.1,
                  ),
                  isDense: true,
                  contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
                  enabledBorder: UnderlineInputBorder(
                    borderSide:
                        BorderSide(color: ink.withValues(alpha: 0.16), width: 1.5),
                  ),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(color: accent, width: 2.2),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            SizedBox(
              width: 86,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Âge', inkSoft),
                  TextField(
                    controller: controller.ageController,
                    onChanged: (_) => onChanged(),
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    style: AppText.body(20, weight: 800, color: ink, height: 1.2),
                    decoration: InputDecoration(
                      hintText: '30',
                      hintStyle: AppText.body(
                        20,
                        weight: 700,
                        color: ink.withValues(alpha: 0.28),
                        height: 1.2,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.only(top: 4, bottom: 8),
                      enabledBorder: UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: ink.withValues(alpha: 0.16),
                          width: 1.5,
                        ),
                      ),
                      focusedBorder: UnderlineInputBorder(
                        borderSide: BorderSide(color: accent, width: 2.2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _label('La fête', inkSoft),
        const SizedBox(height: 8),
        Pressable(
          onTap: () async {
            final picked = await pickPartyDate(context, controller.date);
            if (picked != null) {
              controller.date = dateOnly(picked);
              onChanged();
            }
          },
          scale: 0.98,
          semanticLabel: 'Choisir la date de la fête',
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: ink.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: ink.withValues(alpha: 0.10)),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.calendarHeart, size: 19, color: accent),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    formatPartyDate(controller.date),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.body(
                      15,
                      weight: 800,
                      color: ink,
                      height: 1.1,
                    ),
                  ),
                ),
                Icon(
                  LucideIcons.chevronDown,
                  size: 17,
                  color: ink.withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _QuickDateChip(
              label: 'Aujourd\'hui',
              selected: daysUntil(controller.date) == 0,
              accent: accent,
              onTap: () {
                controller.date = dateOnly(DateTime.now());
                onChanged();
              },
            ),
            const SizedBox(width: 8),
            _QuickDateChip(
              label: 'Demain',
              selected: daysUntil(controller.date) == 1,
              accent: accent,
              onTap: () {
                final tomorrow = DateTime.now().add(const Duration(days: 1));
                controller.date = dateOnly(tomorrow);
                onChanged();
              },
            ),
          ],
        ),
        const SizedBox(height: 20),
        _label('L\'ambiance', inkSoft),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final t in AppTheme.all)
              Expanded(
                child: _ThemeSwatch(
                  theme: t,
                  selected: t.id == controller.themeId,
                  onTap: () {
                    controller.themeId = t.id;
                    onThemeChanged(t.id);
                    onChanged();
                  },
                ),
              ),
          ],
        ),
        const SizedBox(height: 18),
        _label('Un mot d\'accueil (facultatif)', inkSoft),
        const SizedBox(height: 2),
        TextField(
          controller: controller.messageController,
          onChanged: (_) => onChanged(),
          textCapitalization: TextCapitalization.sentences,
          maxLines: 2,
          minLines: 1,
          maxLength: 140,
          style: AppText.body(15.5, weight: 600, color: ink, height: 1.4),
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Un petit mot pour ouvrir le livre…',
            hintStyle: AppText.body(
              15.5,
              weight: 500,
              color: ink.withValues(alpha: 0.32),
              height: 1.4,
            ),
            isDense: true,
            contentPadding: const EdgeInsets.only(top: 6, bottom: 8),
            enabledBorder: UnderlineInputBorder(
              borderSide:
                  BorderSide(color: ink.withValues(alpha: 0.16), width: 1.5),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: accent, width: 2.2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _label(String text, Color color) {
    return Text(
      text,
      style: AppText.body(
        12,
        weight: 800,
        color: color,
        height: 1.2,
        letterSpacing: 0.3,
      ),
    );
  }
}

class _QuickDateChip extends StatelessWidget {
  const _QuickDateChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.94,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? accent : AppTheme.ink.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: AppText.body(
            12,
            weight: 800,
            color: selected ? AppTheme.cream : AppTheme.ink.withValues(alpha: 0.7),
            height: 1.1,
          ),
        ),
      ),
    );
  }
}

class _ThemeSwatch extends StatelessWidget {
  const _ThemeSwatch({
    required this.theme,
    required this.selected,
    required this.onTap,
  });

  final AppTheme theme;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.94,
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
                color: selected ? AppTheme.ink : Colors.transparent,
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
              11,
              weight: selected ? 800 : 600,
              color: AppTheme.ink.withValues(alpha: selected ? 0.9 : 0.55),
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

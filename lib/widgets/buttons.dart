import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';
import 'pressable.dart';

/// Bouton principal corail, pilule, avec icône optionnelle.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.foreground,
    this.height = 56,
    this.expand = true,
    this.enabled = true,
    this.loading = false,
    this.fontSize = 16,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;
  final Color? foreground;
  final double height;
  final bool expand;
  final bool enabled;
  final bool loading;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final bg = color ?? theme.accent;
    final fg = foreground ?? AppTheme.cream;
    final active = enabled && !loading;
    final button = AnimatedOpacity(
      opacity: active ? 1 : 0.45,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: expand ? 24 : 22),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(height / 2),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: bg.withValues(alpha: 0.28),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.18),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (loading)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
              )
            else if (icon != null)
              Icon(icon, size: 21, color: fg),
            if (icon != null || loading) const SizedBox(width: 9),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(
                  fontSize,
                  weight: 800,
                  color: fg,
                  height: 1.1,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Pressable(
      onTap: onTap,
      enabled: active,
      semanticLabel: label,
      child: button,
    );
  }
}

/// Bouton secondaire en contour, pour les actions complémentaires.
class OutlineButton extends StatelessWidget {
  const OutlineButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.height = 52,
    this.expand = true,
    this.color,
    this.fontSize = 15,
  });

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;
  final bool expand;
  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppTheme.cream;
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: expand ? 22 : 18),
        decoration: BoxDecoration(
          color: fg.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(height / 2),
          border: Border.all(color: fg.withValues(alpha: 0.28), width: 1.4),
        ),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: fg),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.body(
                  fontSize,
                  weight: 700,
                  color: fg,
                  height: 1.1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton rond à icône (fermer, précédent, options…). Cible tactile ≥ 44 px.
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.iconSize = 22,
    this.background,
    this.foreground,
    this.border,
    this.semanticLabel,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final Color? background;
  final Color? foreground;
  final Color? border;
  final String? semanticLabel;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final fg = foreground ?? AppTheme.cream;
    final button = Pressable(
      onTap: onTap,
      scale: 0.92,
      semanticLabel: semanticLabel ?? tooltip,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background ?? AppTheme.cream.withValues(alpha: 0.08),
          shape: BoxShape.circle,
          border: border != null ? Border.all(color: border!, width: 1.4) : null,
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: iconSize, color: fg),
      ),
    );
    return tooltip != null ? Tooltip(message: tooltip!, child: button) : button;
  }
}

/// Lien texte discret avec chevron, pour les actions tertiaires.
class TextLink extends StatelessWidget {
  const TextLink({
    super.key,
    required this.label,
    required this.onTap,
    this.color,
    this.icon,
    this.fontSize = 14,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? color;
  final IconData? icon;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppTheme.cream;
    return Pressable(
      onTap: onTap,
      scale: 0.96,
      semanticLabel: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppText.body(
                fontSize,
                weight: 700,
                color: c,
                decoration: TextDecoration.underline,
                height: 1.2,
              ),
            ),
            if (icon != null) ...[
              const SizedBox(width: 4),
              Icon(icon, size: fontSize + 3, color: c),
            ],
          ],
        ),
      ),
    );
  }
}

/// Affiche un petit message éphémère en bas de l'écran.
void showSouffleToast(
  BuildContext context,
  String message, {
  IconData icon = LucideIcons.circleCheck,
  Color? iconColor,
}) {
  final theme = context.appTheme;
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 96),
        elevation: 0,
        backgroundColor: Colors.transparent,
        padding: EdgeInsets.zero,
        duration: const Duration(milliseconds: 2600),
        content: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: theme.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.cream.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.3),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            children: [
              Icon(icon, color: iconColor ?? theme.sun, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: AppText.body(14.5, weight: 700, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),
    );
}

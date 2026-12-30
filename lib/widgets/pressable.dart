import 'package:flutter/material.dart';

/// Zone tactile avec retour au toucher : léger enfoncement (0.97) en 120 ms.
///
/// Le mouvement est désactivé si l'utilisateur a demandé « Réduire les
/// animations » ; l'opacité reste alors comme seul retour.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.enabled = true,
    this.semanticLabel,
    this.semanticValue,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool enabled;
  final String? semanticLabel;
  final String? semanticValue;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (!widget.enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final scale = (_pressed && widget.enabled && !reduceMotion) ? widget.scale : 1.0;
    return Semantics(
      button: true,
      enabled: widget.enabled,
      label: widget.semanticLabel,
      value: widget.semanticValue,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.enabled ? widget.onTap : null,
        onLongPress: widget.enabled ? widget.onLongPress : null,
        child: AnimatedScale(
          scale: scale,
          duration: const Duration(milliseconds: 120),
          curve: const Cubic(0.23, 1, 0.32, 1),
          child: AnimatedOpacity(
            opacity: (_pressed && reduceMotion && widget.enabled) ? 0.82 : 1,
            duration: const Duration(milliseconds: 120),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

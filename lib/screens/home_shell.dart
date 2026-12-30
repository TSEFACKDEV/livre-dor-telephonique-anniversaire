import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../state/app_scope.dart';
import '../theme/app_theme.dart';
import '../widgets/buttons.dart';
import '../widgets/confetti.dart';
import '../widgets/party_background.dart';
import '../widgets/pressable.dart';
import 'memories_screen.dart';
import 'party_home_screen.dart';
import 'party_mode_screen.dart';
import 'record_screen.dart';
import 'settings_screen.dart';
import 'wall_screen.dart';

/// Coquille principale : fond, onglets et barre de navigation flottante.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _tab = widget.initialTab.clamp(0, 3);

  void _selectTab(int index) {
    if (index == _tab) return;
    AppStateScope.read(context).selectionHaptic();
    setState(() => _tab = index);
  }

  Future<void> _openRecord() async {
    final state = AppStateScope.read(context);
    final navigator = Navigator.of(context);
    await state.stopPlayback();
    if (!mounted) return;
    final result = await navigator.push<RecordedResult>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const RecordScreen(),
      ),
    );
    if (!mounted || result == null) return;
    setState(() => _tab = 1);
    await state.successHaptic();
    if (!mounted) return;
    unawaited(showConfettiBurst(context, count: 72));
    showSouffleToast(
      context,
      'Merci ${result.author} ! Ta dédicace rejoint le mur.',
      icon: LucideIcons.partyPopper,
      iconColor: state.theme.sun,
    );
  }

  Future<void> _openPartyMode() async {
    final state = AppStateScope.read(context);
    await state.stopPlayback();
    if (!mounted) return;
    await Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, animation, _) => FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: const Cubic(0.23, 1, 0.32, 1),
          ),
          child: const PartyModeScreen(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Scaffold(
      backgroundColor: theme.bgBottom,
      body: PartyBackground(
        child: Stack(
          children: [
            Positioned.fill(
              child: SafeArea(
                bottom: false,
                child: IndexedStack(
                  index: _tab,
                  children: [
                    PartyHomeScreen(
                      onRecord: _openRecord,
                      onSeeWall: () => _selectTab(1),
                      onOpenPartyMode: _openPartyMode,
                    ),
                    WallScreen(onRecord: _openRecord),
                    MemoriesScreen(onOpenPartyMode: _openPartyMode),
                    SettingsScreen(onGoHome: () => _selectTab(0)),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _FloatingDock(
                index: _tab,
                onSelect: _selectTab,
                onRecord: _openRecord,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingDock extends StatelessWidget {
  const _FloatingDock({
    required this.index,
    required this.onSelect,
    required this.onRecord,
  });

  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onRecord;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final ink = AppTheme.ink;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: SizedBox(
          height: 86,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppTheme.cream,
                    borderRadius: BorderRadius.circular(26),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF07030F).withValues(alpha: 0.45),
                        blurRadius: 26,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _DockTab(
                        label: 'Fête',
                        icon: LucideIcons.house,
                        selected: index == 0,
                        onTap: () => onSelect(0),
                        activeColor: ink,
                        inactiveColor: ink.withValues(alpha: 0.5),
                        indicator: theme.sun,
                      ),
                      _DockTab(
                        label: 'Le mur',
                        icon: LucideIcons.bookOpenText,
                        selected: index == 1,
                        onTap: () => onSelect(1),
                        activeColor: ink,
                        inactiveColor: ink.withValues(alpha: 0.5),
                        indicator: theme.sun,
                      ),
                      const SizedBox(width: 84),
                      _DockTab(
                        label: 'Souvenirs',
                        icon: LucideIcons.images,
                        selected: index == 2,
                        onTap: () => onSelect(2),
                        activeColor: ink,
                        inactiveColor: ink.withValues(alpha: 0.5),
                        indicator: theme.sun,
                      ),
                      _DockTab(
                        label: 'Réglages',
                        icon: LucideIcons.settings,
                        selected: index == 3,
                        onTap: () => onSelect(3),
                        activeColor: ink,
                        inactiveColor: ink.withValues(alpha: 0.5),
                        indicator: theme.sun,
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 10,
                child: Pressable(
                  onTap: onRecord,
                  scale: 0.93,
                  semanticLabel: 'Laisser une dédicace',
                  child: Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: AppTheme.cream,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.cream.withValues(alpha: 0.18),
                          blurRadius: 16,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.accent,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: theme.accent.withValues(alpha: 0.45),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        LucideIcons.micVocal,
                        size: 28,
                        color: AppTheme.cream,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockTab extends StatelessWidget {
  const _DockTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    required this.activeColor,
    required this.inactiveColor,
    required this.indicator,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color activeColor;
  final Color inactiveColor;
  final Color indicator;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Pressable(
        onTap: onTap,
        scale: 0.94,
        semanticLabel: label,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: const Cubic(0.23, 1, 0.32, 1),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: selected
                  ? indicator.withValues(alpha: 0.34)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: selected ? activeColor : inactiveColor,
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                  style: AppText.body(
                    10.5,
                    weight: selected ? 800 : 700,
                    color: selected ? activeColor : inactiveColor,
                    height: 1.1,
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

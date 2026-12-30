import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/models.dart';
import '../state/app_scope.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/buttons.dart';
import '../widgets/confetti.dart';
import '../widgets/paper.dart';
import '../widgets/party_background.dart';
import '../widgets/pressable.dart';
import '../widgets/waveform.dart';

/// Mode soirée : les dédicaces défilent en grand, les vocaux s'enchaînent.
class PartyModeScreen extends StatefulWidget {
  const PartyModeScreen({super.key});

  @override
  State<PartyModeScreen> createState() => _PartyModeScreenState();
}

class _PartyModeScreenState extends State<PartyModeScreen> {
  final PageController _pageController = PageController();
  AppState? _state;
  bool _bootstrapped = false;
  bool _autoplay = true;
  int _index = 0;
  Timer? _timer;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!_bootstrapped) {
      _bootstrapped = true;
      _state = AppStateScope.read(context);
      _state!.onPlaybackCompleted = _handleAudioCompleted;
      unawaited(_enableWakelock());
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _activateSlide(0);
      });
    }
  }

  Future<void> _enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {
      // Le mode soirée reste utilisable même sans verrouillage d'écran.
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    final state = _state;
    if (state != null) {
      if (state.onPlaybackCompleted == _handleAudioCompleted) {
        state.onPlaybackCompleted = null;
      }
      unawaited(state.stopPlayback());
    }
    unawaited(WakelockPlus.disable().then((_) {}, onError: (_) {}));
    _pageController.dispose();
    super.dispose();
  }

  List<GuestMessage> _messagesOf(AppState state) => state.messages;

  // ---------------------------------------------------------------------------
  // Lecture automatique
  // ---------------------------------------------------------------------------

  Duration _readDuration(GuestMessage m) {
    final length = m.text?.trim().length ?? 0;
    final seconds = (7 + length / 13).clamp(7, 19).round();
    return Duration(seconds: seconds);
  }

  Future<void> _playVoice(GuestMessage message) async {
    final state = _state;
    if (state == null) return;
    if (state.player.currentMessageId.value == message.id) {
      await state.player.stop();
    }
    await state.togglePlayback(message);
  }

  void _activateSlide(int index) {
    _timer?.cancel();
    _timer = null;
    final state = _state;
    if (state == null) return;
    final messages = _messagesOf(state);
    if (messages.isEmpty) return;
    final safeIndex = index.clamp(0, messages.length - 1);
    final message = messages[safeIndex];
    final currentId = state.player.currentMessageId.value;
    if (currentId != null && currentId != message.id) {
      unawaited(state.stopPlayback());
    } else if (currentId == message.id && state.player.isPlaying.value) {
      // Même vocal déjà en lecture : on le laisse se terminer.
      return;
    }

    if (!_autoplay) return;

    if (message.isVoice) {
      _timer = Timer(const Duration(milliseconds: 450), () {
        if (!mounted || !_autoplay) return;
        final stillCurrent =
            _index.clamp(0, _messagesOf(state).length - 1) == safeIndex;
        if (!stillCurrent) return;
        unawaited(_playVoice(message));
      });
    } else {
      _timer = Timer(_readDuration(message), _nextAuto);
    }
  }

  void _handleAudioCompleted(String messageId) {
    if (!mounted || !_autoplay) return;
    final state = _state;
    if (state == null) return;
    final messages = _messagesOf(state);
    if (messages.isEmpty) return;
    final current = messages[_index.clamp(0, messages.length - 1)];
    if (current.id != messageId) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), _nextAuto);
  }

  void _nextAuto() {
    if (!mounted || !_autoplay) return;
    final messages = _messagesOf(_state!);
    if (messages.isEmpty) return;
    final target = (_index + 1) % messages.length;
    if (target == _index) {
      _activateSlide(_index);
      return;
    }
    _goTo(target);
  }

  void _goTo(int target, {bool manual = false}) {
    final state = _state;
    if (state == null) return;
    final count = _messagesOf(state).length;
    if (count == 0) return;
    final safeTarget = target.clamp(0, count - 1);
    _timer?.cancel();
    _timer = null;
    if (manual) {
      unawaited(state.stopPlayback());
    }
    if (_reduceMotion) {
      _pageController.jumpToPage(safeTarget);
      return;
    }
    _pageController.animateToPage(
      safeTarget,
      duration: const Duration(milliseconds: 520),
      curve: const Cubic(0.77, 0, 0.175, 1),
    );
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    _activateSlide(index);
  }

  Future<void> _toggleAutoplay() async {
    final state = _state;
    if (state == null) return;
    await state.selectionHaptic();
    setState(() => _autoplay = !_autoplay);
    if (!_autoplay) {
      _timer?.cancel();
      _timer = null;
      await state.stopPlayback();
    } else {
      _activateSlide(_index);
    }
  }

  void _manualStep(int delta) {
    final state = _state;
    if (state == null) return;
    final count = _messagesOf(state).length;
    if (count == 0) return;
    unawaited(state.selectionHaptic());
    final target = (_index + delta) % count;
    if ((target < 0 ? target + count : target) == _index) {
      _activateSlide(_index);
      return;
    }
    _goTo(target < 0 ? target + count : target, manual: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final event = state.activeEvent;
    final messages = state.messages;
    final cream = AppTheme.cream;
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;

    if (event == null) return const SizedBox.shrink();

    if (messages.isEmpty) {
      return _buildEmpty(context, theme);
    }

    final safeIndex = _index.clamp(0, messages.length - 1);

    return Scaffold(
      backgroundColor: theme.bgBottom,
      body: PartyBackground(
        showGlow: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(
              child: ConfettiRain(count: 18, colors: theme.buntingColors),
            ),
            SafeArea(
              child: Column(
                children: [
                  if (!landscape)
                    Bunting(height: 44, flags: 9, colors: theme.buntingColors),
                  Padding(
                    padding: EdgeInsets.fromLTRB(18, landscape ? 8 : 4, 14, 4),
                    child: Row(
                      children: [
                        Text(
                          'Souffle',
                          style: AppText.display(
                            24,
                            weight: 650,
                            italic: true,
                            color: cream,
                          ),
                        ),
                        const SizedBox(width: 8),
                        PillTag(
                          label: 'Soirée',
                          background: theme.sun,
                          foreground: AppTheme.ink,
                          fontSize: 11.5,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                        ),
                        const Spacer(),
                        PillTag(
                          label: '${safeIndex + 1} / ${messages.length}',
                          background: cream.withValues(alpha: 0.08),
                          border: cream.withValues(alpha: 0.16),
                          foreground: cream.withValues(alpha: 0.9),
                        ),
                        const SizedBox(width: 8),
                        CircleIconButton(
                          icon: LucideIcons.x,
                          size: 42,
                          iconSize: 18,
                          onTap: () => Navigator.of(context).pop(),
                          semanticLabel: 'Quitter le mode soirée',
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: messages.length,
                      onPageChanged: _onPageChanged,
                      itemBuilder: (context, i) {
                        final message = messages[i];
                        return _SlideView(
                          key: ValueKey(message.id),
                          message: message,
                          theme: theme,
                          landscape: landscape,
                        );
                      },
                    ),
                  ),
                  _AutoPlayControls(
                    autoplay: _autoplay,
                    onPrev: () => _manualStep(-1),
                    onNext: () => _manualStep(1),
                    onToggle: _toggleAutoplay,
                    theme: theme,
                  ),
                  SizedBox(height: landscape ? 6 : 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context, AppTheme theme) {
    final cream = AppTheme.cream;
    return Scaffold(
      backgroundColor: theme.bgBottom,
      body: PartyBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 14, 0),
                  child: CircleIconButton(
                    icon: LucideIcons.x,
                    onTap: () => Navigator.of(context).pop(),
                    semanticLabel: 'Fermer',
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 30),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 84,
                          height: 84,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.surface.withValues(alpha: 0.7),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: cream.withValues(alpha: 0.12),
                            ),
                          ),
                          child: const Text('🎬', style: TextStyle(fontSize: 36)),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Rien à projeter pour l\'instant',
                          textAlign: TextAlign.center,
                          style: AppText.display(
                            28,
                            weight: 750,
                            color: cream,
                            height: 1.1,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Déposez quelques dédicaces, puis revenez lancer la soirée : les mots et les voix défileront en grand.',
                          textAlign: TextAlign.center,
                          style: AppText.body(
                            14.5,
                            weight: 600,
                            color: cream.withValues(alpha: 0.68),
                            height: 1.5,
                          ),
                        ),
                        const SizedBox(height: 22),
                        PrimaryButton(
                          label: 'Retour au livre d\'or',
                          icon: LucideIcons.arrowLeft,
                          expand: false,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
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

class _SlideView extends StatelessWidget {
  const _SlideView({
    super.key,
    required this.message,
    required this.theme,
    required this.landscape,
  });

  final GuestMessage message;
  final AppTheme theme;
  final bool landscape;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    final ink = AppTheme.ink;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final rawText = message.text?.trim() ?? '';
    final text = typo(rawText);
    final hasText = text.isNotEmpty;

    if (message.isVoice) {
      final card = PaperCard(
        color: theme.paper(message.paperIndex),
        rotation: reduceMotion ? 0 : -1.2,
        radius: 26,
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        showTape: true,
        tapeColor: theme.sun,
        tapeWidth: 72,
        tapeAngle: -0.06,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink.withValues(alpha: 0.07),
                    shape: BoxShape.circle,
                  ),
                  child: Text(message.emoji, style: const TextStyle(fontSize: 23)),
                ),
                const Spacer(),
                PillTag(
                  label: 'Message vocal',
                  icon: LucideIcons.mic,
                  background: ink.withValues(alpha: 0.07),
                  foreground: ink.withValues(alpha: 0.72),
                  fontSize: 11.5,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
              ],
            ),
            SizedBox(height: landscape ? 10 : 16),
            VoicePlayerBar(message: message),
            if (hasText) ...[
              SizedBox(height: landscape ? 10 : 16),
              Text(
                text,
                style: AppText.display(
                  21,
                  weight: 500,
                  color: ink,
                  height: 1.4,
                  soft: 85,
                ),
              ),
            ],
            const SizedBox(height: 14),
            Text(
              '— ${safeName(message.author)}',
              style: AppText.body(
                14.5,
                weight: 800,
                color: ink,
                height: 1.2,
              ),
            ),
          ],
        ),
      );

      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 14, 28, 14),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: card,
          ),
        ),
      );
    }

    // Message écrit : grande citation éditoriale sur le fond nuit.
    final size = !hasText || rawText.length <= 110
        ? 33.0
        : (rawText.length <= 230 ? 28.0 : 23.5);
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(28, landscape ? 4 : 14, 28, 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: cream.withValues(alpha: 0.08),
                      shape: BoxShape.circle,
                      border: Border.all(color: cream.withValues(alpha: 0.12)),
                    ),
                    child: Text(message.emoji, style: const TextStyle(fontSize: 23)),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    '«',
                    style: AppText.display(
                      64,
                      weight: 800,
                      color: theme.sun,
                      height: 0.9,
                    ),
                  ),
                ],
              ),
              SizedBox(height: landscape ? 2 : 8),
              Text(
                text,
                style: AppText.display(
                  size,
                  weight: 550,
                  color: cream,
                  height: 1.32,
                  soft: 90,
                  wonk: 0,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Container(
                    width: 26,
                    height: 3,
                    decoration: BoxDecoration(
                      color: theme.accent,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      safeName(message.author),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.display(
                        22,
                        weight: 650,
                        italic: true,
                        color: theme.sun,
                        height: 1.2,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AutoPlayControls extends StatelessWidget {
  const _AutoPlayControls({
    required this.autoplay,
    required this.onPrev,
    required this.onNext,
    required this.onToggle,
    required this.theme,
  });

  final bool autoplay;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final VoidCallback onToggle;
  final AppTheme theme;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleIconButton(
              icon: LucideIcons.chevronLeft,
              size: 50,
              iconSize: 22,
              background: cream.withValues(alpha: 0.08),
              border: cream.withValues(alpha: 0.16),
              onTap: onPrev,
              semanticLabel: 'Dédicace précédente',
            ),
            const SizedBox(width: 18),
            Pressable(
              onTap: onToggle,
              scale: 0.93,
              semanticLabel: autoplay
                  ? 'Mettre le défilement automatique en pause'
                  : 'Relancer le défilement automatique',
              child: Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  color: autoplay ? theme.accent : theme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: autoplay
                        ? Colors.transparent
                        : cream.withValues(alpha: 0.2),
                  ),
                  boxShadow: autoplay
                      ? [
                          BoxShadow(
                            color: theme.accent.withValues(alpha: 0.42),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ]
                      : null,
                ),
                alignment: Alignment.center,
                child: Icon(
                  autoplay ? LucideIcons.pause : LucideIcons.play,
                  size: 25,
                  color: cream,
                ),
              ),
            ),
            const SizedBox(width: 18),
            CircleIconButton(
              icon: LucideIcons.chevronRight,
              size: 50,
              iconSize: 22,
              background: cream.withValues(alpha: 0.08),
              border: cream.withValues(alpha: 0.16),
              onTap: onNext,
              semanticLabel: 'Dédicace suivante',
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          autoplay ? 'Défilement automatique' : 'Défilement en pause',
          style: AppText.body(
            11.5,
            weight: 700,
            color: cream.withValues(alpha: 0.55),
          ),
        ),
      ],
    );
  }
}

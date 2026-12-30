import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../services/audio_service.dart';
import '../state/app_scope.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/buttons.dart';
import '../widgets/paper.dart';
import '../widgets/party_background.dart';
import '../widgets/pressable.dart';
import '../widgets/waveform.dart';

/// Résultat renvoyé à la fermeture de l'écran d'enregistrement.
class RecordedResult {
  const RecordedResult({required this.messageId, required this.author});

  final String messageId;
  final String author;
}

enum _RecordMode { voice, text }

enum _RecState { idle, recording, paused, recorded }

const Duration _kMaxDuration = Duration(minutes: 2);
const Duration _kMinDuration = Duration(milliseconds: 800);
const int _kMaxTextLength = 500;
const String _kPreviewId = 'souffle_preview';

/// Écran plein de création d'une dédicace : vocal ou petit mot.
class RecordScreen extends StatefulWidget {
  const RecordScreen({super.key});

  @override
  State<RecordScreen> createState() => _RecordScreenState();
}

class _RecordScreenState extends State<RecordScreen>
    with SingleTickerProviderStateMixin {
  _RecordMode _mode = _RecordMode.voice;
  _RecState _recState = _RecState.idle;

  final TextEditingController _authorController = TextEditingController();
  final TextEditingController _textController = TextEditingController();
  final FocusNode _textFocus = FocusNode();

  String _emoji = '🎉';
  int _paperIndex = 0;
  bool _submitting = false;
  String? _error;

  late final AnimationController _pulseController;
  Timer? _timer;
  final Stopwatch _stopwatch = Stopwatch();
  StreamSubscription<InputLevel>? _levelSub;
  final List<double> _liveLevels = [];
  List<double> _recordedBars = [];
  String? _tempPath;
  String? _audioFileName;
  Duration _elapsed = Duration.zero;

  AppState? _stateRef;
  bool _reduceMotion = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _stateRef = AppStateScope.read(context);
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_levelSub?.cancel());
    _authorController.dispose();
    _textController.dispose();
    _textFocus.dispose();
    _pulseController.dispose();
    _stopwatch.stop();
    final state = _stateRef;
    if (state != null) {
      if (state.player.currentMessageId.value == _kPreviewId) {
        unawaited(state.player.stop());
      }
      if (!_submitted) {
        if (_recState == _RecState.recording || _recState == _RecState.paused) {
          unawaited(state.recorder.cancel());
        }
        final path = _tempPath;
        if (path != null) {
          unawaited(File(path).delete().then((_) {}, onError: (_) {}));
        }
      }
    }
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Enregistrement vocal
  // ---------------------------------------------------------------------------

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (!mounted) return;
      setState(() => _elapsed = _stopwatch.elapsed);
      if (_stopwatch.elapsed >= _kMaxDuration) {
        unawaited(_stopRecording());
      }
    });
  }

  Future<void> _startRecording() async {
    if (_recState == _RecState.recording) return;
    final state = AppStateScope.read(context);
    setState(() => _error = null);

    bool granted = false;
    try {
      granted = await state.recorder.hasPermission();
    } catch (_) {
      granted = false;
    }
    if (!mounted) return;
    if (!granted) {
      setState(() {
        _error =
            'Micro indisponible. Autorise l\'accès au micro dans les réglages de ton téléphone, puis réessaie.';
      });
      return;
    }

    try {
      await state.stopPlayback();
      final fileName = state.newAudioFileName();
      final path = await state.audioPathFor(fileName);
      await state.recorder.start(path);

      _audioFileName = fileName;
      _tempPath = path;
      _liveLevels.clear();
      _recordedBars = [];
      _stopwatch
        ..reset()
        ..start();
      _elapsed = Duration.zero;
      _timer?.cancel();
      await _levelSub?.cancel();
      _levelSub = state.recorder.onLevel.listen((level) {
        if (!mounted) return;
        setState(() {
          _liveLevels.add(level.value.clamp(0.0, 1.0));
          if (_liveLevels.length > 34) _liveLevels.removeAt(0);
        });
      });
      _startTimer();
      if (!_reduceMotion) _pulseController.repeat();
      setState(() => _recState = _RecState.recording);
      await state.lightHaptic();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _recState = _RecState.idle;
        _error =
            'Impossible de démarrer l\'enregistrement. Vérifie l\'accès au micro.';
      });
    }
  }

  Future<void> _pauseRecording() async {
    if (_recState != _RecState.recording) return;
    final state = AppStateScope.read(context);
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
    _pulseController.stop();
    try {
      await state.recorder.pause();
    } catch (_) {}
    if (!mounted) return;
    await state.selectionHaptic();
    setState(() => _recState = _RecState.paused);
  }

  Future<void> _resumeRecording() async {
    if (_recState != _RecState.paused) return;
    final state = AppStateScope.read(context);
    try {
      await state.recorder.resume();
    } catch (_) {}
    _stopwatch.start();
    _startTimer();
    if (!_reduceMotion) _pulseController.repeat();
    if (!mounted) return;
    await state.lightHaptic();
    setState(() => _recState = _RecState.recording);
  }

  Future<void> _stopRecording() async {
    if (_recState != _RecState.recording && _recState != _RecState.paused) return;
    final state = AppStateScope.read(context);
    _timer?.cancel();
    _timer = null;
    _stopwatch.stop();
    _pulseController.stop();
    _pulseController.value = 0;

    String? returned;
    try {
      returned = await state.recorder.stop();
    } catch (_) {
      returned = null;
    }
    await _levelSub?.cancel();
    _levelSub = null;

    final elapsed = _stopwatch.elapsed;
    final path =
        (returned != null && returned.isNotEmpty) ? returned : _tempPath;

    if (path == null || elapsed < _kMinDuration) {
      if (path != null) {
        unawaited(File(path).delete().then((_) {}, onError: (_) {}));
      }
      if (!mounted) return;
      setState(() {
        _recState = _RecState.idle;
        _elapsed = Duration.zero;
        _tempPath = null;
        _audioFileName = null;
        _error = 'Trop court ! Enregistre au moins une seconde.';
      });
      return;
    }

    _tempPath = path;
    _recordedBars = _buildBars(_liveLevels);
    await state.successHaptic();
    if (!mounted) return;
    setState(() {
      _recState = _RecState.recorded;
      _elapsed = elapsed;
      _error = null;
    });
  }

  List<double> _buildBars(List<double> levels) {
    const count = 28;
    final source = levels.length >= 6
        ? levels
        : waveformFor('souffle_${DateTime.now().microsecondsSinceEpoch}',
            bars: count);
    final result = <double>[];
    for (var i = 0; i < count; i++) {
      final idx = (i * source.length / count).floor().clamp(0, source.length - 1);
      final left = source[math.max(0, idx - 1)];
      final right = source[math.min(source.length - 1, idx + 1)];
      final v = (source[idx] * 0.5 + left * 0.25 + right * 0.25);
      result.add(v.clamp(0.16, 1.0));
    }
    final maxV = result.reduce(math.max);
    if (maxV < 0.22) {
      // Enregistrement très discret : on garde une waveform lisible.
      return waveformFor('souffle_soft', bars: count)
          .map((v) => (0.3 + v * 0.5).clamp(0.2, 1.0))
          .toList();
    }
    return result.map((v) => (0.2 + (v / maxV) * 0.8).clamp(0.16, 1.0)).toList();
  }

  Future<void> _discardRecording() async {
    _timer?.cancel();
    _timer = null;
    _stopwatch
      ..stop()
      ..reset();
    _pulseController.stop();
    _pulseController.value = 0;
    final state = AppStateScope.read(context);
    if (_recState == _RecState.recording || _recState == _RecState.paused) {
      try {
        await state.recorder.cancel();
      } catch (_) {}
    }
    await _levelSub?.cancel();
    _levelSub = null;
    await _stopPreview();
    final path = _tempPath;
    if (path != null) {
      unawaited(File(path).delete().then((_) {}, onError: (_) {}));
    }
    if (!mounted) return;
    setState(() {
      _recState = _RecState.idle;
      _elapsed = Duration.zero;
      _liveLevels.clear();
      _recordedBars = [];
      _tempPath = null;
      _audioFileName = null;
      _error = null;
    });
  }

  Future<void> _togglePreview() async {
    final state = AppStateScope.read(context);
    final path = _tempPath;
    if (path == null) return;
    await state.selectionHaptic();
    if (state.player.currentMessageId.value == _kPreviewId) {
      if (state.player.isPlaying.value) {
        await state.player.pause();
      } else {
        await state.player.resume();
      }
    } else {
      await state.stopPlayback();
      await state.player.play(_kPreviewId, path);
    }
  }

  Future<void> _stopPreview() async {
    final state = AppStateScope.read(context);
    if (state.player.currentMessageId.value == _kPreviewId) {
      await state.player.stop();
    }
  }

  // ---------------------------------------------------------------------------
  // Navigation & dépôt
  // ---------------------------------------------------------------------------

  Future<void> _handleClose() async {
    if (_recState == _RecState.recording || _recState == _RecState.paused) {
      await _discardRecording();
    } else {
      await _stopPreview();
    }
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  Future<void> _switchMode(_RecordMode mode) async {
    if (mode == _mode) return;
    final state = AppStateScope.read(context);
    await state.selectionHaptic();
    if (_recState == _RecState.recording || _recState == _RecState.paused) {
      await _discardRecording();
    } else {
      await _stopPreview();
    }
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _mode = mode;
      _error = null;
    });
  }

  bool get _canSubmit {
    if (_submitting) return false;
    if (_authorController.text.trim().isEmpty) return false;
    if (_mode == _RecordMode.voice) {
      return _recState == _RecState.recorded && _tempPath != null;
    }
    return _textController.text.trim().isNotEmpty;
  }

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final state = AppStateScope.read(context);
    setState(() {
      _submitting = true;
      _error = null;
    });
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final author = _authorController.text.trim();
      late final GuestMessage created;
      if (_mode == _RecordMode.voice) {
        await _stopPreview();
        final fileName = _audioFileName;
        final tempPath = _tempPath;
        if (fileName == null || tempPath == null) {
          throw StateError('Aucun vocal enregistré.');
        }
        final finalPath = await state.audioPathFor(fileName);
        if (tempPath != finalPath) {
          await File(tempPath).copy(finalPath);
        }
        created = await state.addMessage(
          author: author,
          audioFile: fileName,
          audioDurationMs: _elapsed.inMilliseconds,
          emoji: _emoji,
          paperIndex: _paperIndex,
        );
      } else {
        created = await state.addMessage(
          author: author,
          text: _textController.text.trim(),
          emoji: _emoji,
          paperIndex: _paperIndex,
        );
      }
      _submitted = true;
      await state.successHaptic();
      if (!mounted) return;
      Navigator.of(context).pop(
        RecordedResult(messageId: created.id, author: safeName(author)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = 'Oups, la dédicace n\'a pas pu être déposée. Réessaie dans un instant.';
      });
    }
  }

  // ---------------------------------------------------------------------------
  // Interface
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final state = AppStateScope.of(context);
    final theme = context.appTheme;
    final event = state.activeEvent;
    final cream = AppTheme.cream;

    return Scaffold(
      backgroundColor: theme.bgBottom,
      resizeToAvoidBottomInset: true,
      body: PartyBackground(
        child: SafeArea(
          child: Column(
            children: [
              _TopBar(onClose: _handleClose),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'À toi de jouer',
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
                                    'Pour ${event?.name ?? ''}',
                                    maxLines: 1,
                                    style: AppText.display(
                                      32,
                                      weight: 750,
                                      color: cream,
                                      height: 1.05,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 56,
                            height: 56,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: theme.surface.withValues(alpha: 0.8),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: cream.withValues(alpha: 0.14),
                              ),
                            ),
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              transitionBuilder: (child, anim) => ScaleTransition(
                                scale: Tween(begin: 0.8, end: 1.0)
                                    .animate(CurvedAnimation(
                                  parent: anim,
                                  curve: Curves.easeOut,
                                )),
                                child: FadeTransition(opacity: anim, child: child),
                              ),
                              child: Text(
                                _emoji,
                                key: ValueKey(_emoji),
                                style: const TextStyle(fontSize: 27),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _ModeSwitch(mode: _mode, onChanged: _switchMode),
                      const SizedBox(height: 14),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        switchInCurve: Curves.easeOut,
                        switchOutCurve: Curves.easeOut,
                        transitionBuilder: (child, anim) => FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween(
                              begin: const Offset(0, 0.02),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        ),
                        child: _mode == _RecordMode.voice
                            ? KeyedSubtree(
                                key: const ValueKey('voice'),
                                child: _buildVoicePanel(theme, cream),
                              )
                            : KeyedSubtree(
                                key: const ValueKey('text'),
                                child: _buildTextPanel(theme),
                              ),
                      ),
                      const SizedBox(height: 14),
                      _buildDetailsPanel(theme, cream),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        _ErrorBanner(message: _error!),
                      ],
                    ],
                  ),
                ),
              ),
              _BottomBar(
                enabled: _canSubmit,
                loading: _submitting,
                onTap: _submit,
                theme: theme,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVoicePanel(AppTheme theme, Color cream) {
    final recording =
        _recState == _RecState.recording || _recState == _RecState.paused;
    final String status;
    final Color dotColor;
    switch (_recState) {
      case _RecState.idle:
        status = 'Appuie sur le micro pour enregistrer';
        dotColor = cream.withValues(alpha: 0.45);
        break;
      case _RecState.recording:
        status = 'Enregistrement en cours…';
        dotColor = theme.accent;
        break;
      case _RecState.paused:
        status = 'En pause';
        dotColor = theme.sun;
        break;
      case _RecState.recorded:
        status = 'Ton vocal est prêt !';
        dotColor = theme.pop1;
        break;
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cream.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                status,
                style: AppText.body(
                  12.5,
                  weight: 700,
                  color: cream.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                formatDuration(_elapsed),
                style: AppText.display(
                  46,
                  weight: 750,
                  color: cream,
                  height: 1.1,
                  soft: 60,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '/ 2:00',
                style: AppText.body(
                  14,
                  weight: 700,
                  color: cream.withValues(alpha: 0.48),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(height: 60, child: _buildWaveform(theme, cream)),
          const SizedBox(height: 12),
          _buildVoiceControls(theme, cream, recording),
          const SizedBox(height: 12),
          Text(
            _recState == _RecState.recorded
                ? 'Réécoute-toi, puis dépose ta dédicace en douceur.'
                : 'Un souvenir, un vœu, une blague… 2 minutes max.',
            textAlign: TextAlign.center,
            style: AppText.body(
              12.5,
              weight: 600,
              color: cream.withValues(alpha: 0.55),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWaveform(AppTheme theme, Color cream) {
    if (_recState == _RecState.recorded) {
      final bars = _recordedBars.isEmpty
          ? waveformFor('souffle_recorded', bars: 28)
          : _recordedBars;
      final totalMs = math.max(1, _elapsed.inMilliseconds);
      return ListenableBuilder(
        listenable: Listenable.merge([
          _stateRef!.player.currentMessageId,
          _stateRef!.player.isPlaying,
          _stateRef!.player.position,
        ]),
        builder: (context, _) {
          final player = _stateRef!.player;
          final active = player.currentMessageId.value == _kPreviewId;
          final posMs = active ? player.position.value.inMilliseconds : 0;
          final progress = active ? (posMs / totalMs).clamp(0.0, 1.0) : 0.0;
          return WaveformBars(
            values: bars,
            progress: progress,
            color: cream.withValues(alpha: 0.22),
            playedColor: theme.sun,
            height: 54,
            barWidth: 3.6,
            gap: 3.6,
          );
        },
      );
    }
    if (_recState == _RecState.recording || _recState == _RecState.paused) {
      final bars = <double>[
        ...List<double>.filled(math.max(0, 28 - _liveLevels.length), 0.14),
        ..._liveLevels.map((v) => (0.16 + v * 0.84).clamp(0.16, 1.0)),
      ];
      return WaveformBars(
        values: bars,
        progress: 1,
        color: cream.withValues(alpha: 0.2),
        playedColor: _recState == _RecState.recording
            ? theme.sun
            : theme.accent,
        height: 54,
        barWidth: 3.6,
        gap: 3.6,
      );
    }
    final idle = waveformFor('souffle_idle', bars: 28)
        .map((v) => 0.2 + v * 0.5)
        .toList();
    return WaveformBars(
      values: idle,
      progress: 0,
      color: cream.withValues(alpha: 0.18),
      playedColor: theme.sun,
      height: 54,
      barWidth: 3.6,
      gap: 3.6,
    );
  }

  Widget _buildVoiceControls(AppTheme theme, Color cream, bool recording) {
    switch (_recState) {
      case _RecState.idle:
        return _RecordButton(
          icon: LucideIcons.mic,
          onTap: _startRecording,
          color: theme.accent,
          pulse: false,
          pulseController: _pulseController,
          semanticLabel: 'Commencer l\'enregistrement',
        );
      case _RecState.recording:
      case _RecState.paused:
        final isPaused = _recState == _RecState.paused;
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SideRoundButton(
              icon: LucideIcons.trash2,
              semanticLabel: 'Recommencer l\'enregistrement',
              onTap: _discardRecording,
              cream: cream,
            ),
            const SizedBox(width: 22),
            _RecordButton(
              glyph: Container(
                width: 21,
                height: 21,
                decoration: BoxDecoration(
                  color: AppTheme.cream,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              onTap: _stopRecording,
              color: isPaused ? theme.pop1 : theme.accent,
              pulse: !isPaused,
              pulseController: _pulseController,
              pulseColor: theme.accent,
              semanticLabel: 'Terminer l\'enregistrement',
            ),
            const SizedBox(width: 22),
            _SideRoundButton(
              icon: isPaused
                  ? LucideIcons.play
                  : LucideIcons.pause,
              semanticLabel: isPaused ? 'Reprendre' : 'Mettre en pause',
              onTap: isPaused ? _resumeRecording : _pauseRecording,
              cream: cream,
            ),
          ],
        );
      case _RecState.recorded:
        return ListenableBuilder(
          listenable: Listenable.merge([
            _stateRef!.player.currentMessageId,
            _stateRef!.player.isPlaying,
          ]),
          builder: (context, _) {
            final player = _stateRef!.player;
            final active = player.currentMessageId.value == _kPreviewId;
            final playing = active && player.isPlaying.value;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _RecordButton(
                  icon: playing ? LucideIcons.pause : LucideIcons.play,
                  onTap: _togglePreview,
                  color: theme.accent,
                  pulse: false,
                  pulseController: _pulseController,
                  size: 68,
                  iconSize: 26,
                  semanticLabel: playing
                      ? 'Mettre en pause la réécoute'
                      : 'Réécouter mon message',
                ),
                const SizedBox(width: 16),
                OutlineButton(
                  label: 'Refaire',
                  icon: LucideIcons.rotateCcw,
                  expand: false,
                  height: 48,
                  fontSize: 14,
                  onTap: _discardRecording,
                ),
              ],
            );
          },
        );
    }
  }

  Widget _buildTextPanel(AppTheme theme) {
    final ink = AppTheme.ink;
    final text = _textController.text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PaperCard(
          color: AppTheme.cream,
          radius: 22,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _textController,
                focusNode: _textFocus,
                onChanged: (_) => setState(() {}),
                maxLines: 6,
                minLines: 5,
                maxLength: _kMaxTextLength,
                textCapitalization: TextCapitalization.sentences,
                keyboardType: TextInputType.multiline,
                cursorColor: ink,
                style: AppText.display(
                  19,
                  weight: 500,
                  color: ink,
                  height: 1.45,
                  soft: 85,
                ),
                decoration: InputDecoration(
                  counterText: '',
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.only(top: 10, bottom: 6),
                  hintText: 'Écris ton plus beau souhait…',
                  hintStyle: AppText.display(
                    19,
                    weight: 500,
                    italic: true,
                    color: ink.withValues(alpha: 0.34),
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  Icon(
                    LucideIcons.pencil,
                    size: 14,
                    color: ink.withValues(alpha: 0.45),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'Un petit mot qui restera',
                    style: AppText.body(
                      11.5,
                      weight: 700,
                      color: ink.withValues(alpha: 0.5),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${text.length}/$_kMaxTextLength',
                    style: AppText.body(
                      11.5,
                      weight: 700,
                      color: text.length >= _kMaxTextLength - 20
                          ? theme.accent
                          : ink.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'Besoin d\'un élan ?',
          style: AppText.body(
            12,
            weight: 800,
            color: AppTheme.cream.withValues(alpha: 0.58),
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final starter in SouffleContent.starters)
              _StarterChip(
                label: truncate(starter, 32),
                onTap: () {
                  final current = _textController.text.trim();
                  final next = current.isEmpty ? starter : '$current $starter';
                  _textController.value = TextEditingValue(
                    text: truncate(next, _kMaxTextLength),
                    selection: TextSelection.collapsed(
                      offset: truncate(next, _kMaxTextLength).length,
                    ),
                  );
                  AppStateScope.read(context).selectionHaptic();
                  setState(() {});
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildDetailsPanel(AppTheme theme, Color cream) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        color: theme.surface.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: cream.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _panelLabel('Ton prénom', cream),
          const SizedBox(height: 8),
          TextField(
            controller: _authorController,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            maxLength: 24,
            cursorColor: theme.sun,
            style: AppText.body(16.5, weight: 700, color: cream, height: 1.2),
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor: cream.withValues(alpha: 0.07),
              hintText: 'Comment tu t\'appelles ?',
              hintStyle: AppText.body(
                16,
                weight: 600,
                color: cream.withValues(alpha: 0.36),
                height: 1.2,
              ),
              prefixIcon: Icon(
                LucideIcons.user,
                size: 19,
                color: cream.withValues(alpha: 0.55),
              ),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 44, minHeight: 44),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              isDense: true,
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: cream.withValues(alpha: 0.12)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: theme.accent, width: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 16),
          _panelLabel('Ton humeur', cream),
          const SizedBox(height: 8),
          SizedBox(
            height: 46,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: SouffleContent.stickers.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final s = SouffleContent.stickers[i];
                final selected = s == _emoji;
                return Pressable(
                  onTap: () async {
                    await AppStateScope.read(context).selectionHaptic();
                    setState(() => _emoji = s);
                  },
                  scale: 0.9,
                  semanticLabel: 'Choisir l\'humeur $s',
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOut,
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: selected
                          ? theme.sun
                          : cream.withValues(alpha: 0.07),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected
                            ? cream.withValues(alpha: 0.9)
                            : Colors.transparent,
                        width: 1.8,
                      ),
                    ),
                    child: Text(s, style: const TextStyle(fontSize: 21)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          _panelLabel('La couleur de ta carte', cream),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < theme.papers.length; i++) ...[
                _PaperDot(
                  color: theme.paper(i),
                  selected: _paperIndex == i,
                  onTap: () async {
                    await AppStateScope.read(context).selectionHaptic();
                    setState(() => _paperIndex = i);
                  },
                ),
                if (i != theme.papers.length - 1) const SizedBox(width: 12),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _panelLabel(String text, Color cream) {
    return Text(
      text,
      style: AppText.body(
        12,
        weight: 800,
        color: cream.withValues(alpha: 0.6),
        letterSpacing: 0.3,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Sous-composants
// -----------------------------------------------------------------------------

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
      child: Row(
        children: [
          CircleIconButton(
            icon: LucideIcons.x,
            onTap: onClose,
            iconSize: 19,
            semanticLabel: 'Fermer',
          ),
          Expanded(
            child: Center(
              child: Text(
                'Nouvelle dédicace',
                style: AppText.body(
                  14,
                  weight: 800,
                  color: AppTheme.cream.withValues(alpha: 0.85),
                ),
              ),
            ),
          ),
          const SizedBox(width: 44),
        ],
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.mode, required this.onChanged});

  final _RecordMode mode;
  final ValueChanged<_RecordMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cream.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: cream.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModeButton(
              label: 'Vocal',
              icon: LucideIcons.micVocal,
              selected: mode == _RecordMode.voice,
              onTap: () => onChanged(_RecordMode.voice),
            ),
          ),
          Expanded(
            child: _ModeButton(
              label: 'Petit mot',
              icon: LucideIcons.pencil,
              selected: mode == _RecordMode.text,
              onTap: () => onChanged(_RecordMode.text),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.97,
      semanticLabel: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppTheme.cream : Colors.transparent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected
                  ? AppTheme.ink
                  : AppTheme.cream.withValues(alpha: 0.72),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: AppText.body(
                14.5,
                weight: selected ? 800 : 700,
                color: selected
                    ? AppTheme.ink
                    : AppTheme.cream.withValues(alpha: 0.78),
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordButton extends StatelessWidget {
  const _RecordButton({
    this.icon,
    this.glyph,
    required this.onTap,
    required this.color,
    required this.pulse,
    required this.pulseController,
    this.pulseColor,
    this.size = 84,
    this.iconSize = 30,
    this.semanticLabel,
  });

  final IconData? icon;
  final Widget? glyph;
  final VoidCallback onTap;
  final Color color;
  final bool pulse;
  final AnimationController pulseController;
  final Color? pulseColor;
  final double size;
  final double iconSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ringColor = pulseColor ?? color;
    return SizedBox(
      width: size + 40,
      height: size + 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (pulse)
            AnimatedBuilder(
              animation: pulseController,
              builder: (context, _) {
                final v = pulseController.value;
                return Container(
                  width: size + 36 * v,
                  height: size + 36 * v,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: ringColor.withValues(alpha: (1 - v) * 0.55),
                      width: 2.5,
                    ),
                  ),
                );
              },
            ),
          Pressable(
            onTap: onTap,
            scale: 0.93,
            semanticLabel: semanticLabel,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: color.withValues(alpha: 0.42),
                    blurRadius: 22,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: glyph ??
                  Icon(icon, size: iconSize, color: AppTheme.cream),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideRoundButton extends StatelessWidget {
  const _SideRoundButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
    required this.cream,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;
  final Color cream;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      semanticLabel: semanticLabel,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: cream.withValues(alpha: 0.08),
          shape: BoxShape.circle,
          border: Border.all(color: cream.withValues(alpha: 0.12)),
        ),
        alignment: Alignment.center,
        child: Icon(icon, size: 21, color: cream.withValues(alpha: 0.9)),
      ),
    );
  }
}

class _StarterChip extends StatelessWidget {
  const _StarterChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cream = AppTheme.cream;
    return Pressable(
      onTap: onTap,
      scale: 0.95,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: cream.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: cream.withValues(alpha: 0.12)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.plus,
              size: 13,
              color: cream.withValues(alpha: 0.6),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppText.body(
                12.5,
                weight: 700,
                color: cream.withValues(alpha: 0.86),
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaperDot extends StatelessWidget {
  const _PaperDot({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      scale: 0.9,
      semanticLabel: 'Choisir cette couleur de carte',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected
                ? AppTheme.cream
                : AppTheme.cream.withValues(alpha: 0.16),
            width: selected ? 2.4 : 1.2,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: selected
              ? Icon(LucideIcons.check, size: 16, color: AppTheme.ink)
              : null,
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE5484D).withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFF9A94).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              LucideIcons.circleAlert,
              size: 19,
              color: Color(0xFFFFB4AE),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: AppText.body(
                13,
                weight: 600,
                color: AppTheme.cream,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    required this.enabled,
    required this.loading,
    required this.onTap,
    required this.theme,
  });

  final bool enabled;
  final bool loading;
  final VoidCallback onTap;
  final AppTheme theme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            theme.bgBottom.withValues(alpha: 0.0),
            theme.bgBottom.withValues(alpha: 0.84),
            theme.bgBottom.withValues(alpha: 0.92),
          ],
          stops: const [0.0, 0.42, 1.0],
        ),
      ),
      child: SafeArea(
        top: false,
        child: PrimaryButton(
          label: 'Déposer dans le livre d\'or',
          icon: LucideIcons.partyPopper,
          enabled: enabled,
          loading: loading,
          onTap: onTap,
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// Niveau sonore normalisé (0 = silence, 1 = fort) pour dessiner la waveform.
class InputLevel {
  const InputLevel(this.value);
  final double value;
}

abstract class RecorderService {
  Future<bool> hasPermission();
  Future<void> start(String path);
  Future<String?> stop();
  Future<void> cancel();
  Future<void> pause();
  Future<void> resume();
  Stream<InputLevel> get onLevel;
  Future<void> dispose();
}

class DeviceRecorder implements RecorderService {
  DeviceRecorder() : _recorder = AudioRecorder();

  final AudioRecorder _recorder;
  StreamSubscription<Amplitude>? _ampSub;
  final _levels = StreamController<InputLevel>.broadcast();

  static const RecordConfig _config = RecordConfig(
    encoder: AudioEncoder.aacLc,
    bitRate: 96000,
    sampleRate: 44100,
    numChannels: 1,
    autoGain: true,
  );

  @override
  Future<bool> hasPermission() => _recorder.hasPermission();

  @override
  Future<void> start(String path) async {
    await _recorder.start(_config, path: path);
    await _ampSub?.cancel();
    _ampSub = _recorder
        .onAmplitudeChanged(const Duration(milliseconds: 110))
        .listen((amp) {
      // Les plateformes renvoient des dBFS (≈ -160 à 0).
      final raw = amp.current.isFinite ? amp.current : -60.0;
      final normalized = ((raw + 48) / 48).clamp(0.0, 1.0);
      _levels.add(InputLevel(raw <= -100 ? 0 : normalized));
    });
  }

  @override
  Future<String?> stop() async {
    await _ampSub?.cancel();
    _ampSub = null;
    return _recorder.stop();
  }

  @override
  Future<void> cancel() async {
    await _ampSub?.cancel();
    _ampSub = null;
    await _recorder.cancel();
  }

  @override
  Future<void> pause() => _recorder.pause();

  @override
  Future<void> resume() => _recorder.resume();

  @override
  Stream<InputLevel> get onLevel => _levels.stream;

  @override
  Future<void> dispose() async {
    await _ampSub?.cancel();
    await _levels.close();
    await _recorder.dispose();
  }
}

/// Lecteur audio unique partagé par le mur, les cartes et le mode soirée.
abstract class PlayerService {
  ValueListenable<String?> get currentMessageId;
  ValueListenable<bool> get isPlaying;
  ValueListenable<Duration> get position;
  ValueListenable<Duration> get duration;

  /// Appelé quand une piste se termine naturellement.
  void Function(String messageId)? onCompleted;

  Future<void> play(String messageId, String filePath);
  Future<void> pause();
  Future<void> resume();
  Future<void> stop();
  Future<void> dispose();
}

class DevicePlayer implements PlayerService {
  DevicePlayer() {
    _player.setReleaseMode(ReleaseMode.stop);
    _posSub = _player.onPositionChanged.listen((p) => position.value = p);
    _durSub = _player.onDurationChanged.listen((d) => duration.value = d);
    _completeSub = _player.onPlayerComplete.listen((_) {
      final id = currentMessageId.value;
      isPlaying.value = false;
      position.value = Duration.zero;
      if (id != null) onCompleted?.call(id);
      currentMessageId.value = null;
    });
  }

  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;
  StreamSubscription<void>? _completeSub;

  @override
  final ValueNotifier<String?> currentMessageId = ValueNotifier(null);
  @override
  final ValueNotifier<bool> isPlaying = ValueNotifier(false);
  @override
  final ValueNotifier<Duration> position = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> duration = ValueNotifier(Duration.zero);
  @override
  void Function(String messageId)? onCompleted;

  @override
  Future<void> play(String messageId, String filePath) async {
    if (currentMessageId.value == messageId && isPlaying.value) {
      await pause();
      return;
    }
    if (currentMessageId.value == messageId && !isPlaying.value) {
      // Reprend là où on s'était arrêté (ou depuis le début si terminé).
      await resume();
      return;
    }
    await _player.stop();
    currentMessageId.value = messageId;
    position.value = Duration.zero;
    duration.value = Duration.zero;
    await _player.play(DeviceFileSource(filePath));
    isPlaying.value = true;
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    isPlaying.value = false;
  }

  @override
  Future<void> resume() async {
    await _player.resume();
    isPlaying.value = true;
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    isPlaying.value = false;
    currentMessageId.value = null;
    position.value = Duration.zero;
  }

  @override
  Future<void> dispose() async {
    await _posSub?.cancel();
    await _durSub?.cancel();
    await _completeSub?.cancel();
    await _player.dispose();
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

import '../models/models.dart';
import '../services/audio_service.dart';
import '../services/storage.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// État global de Souffle : livres d'or, dédicaces, préférences et lecture audio.
class AppState extends ChangeNotifier {
  AppState({
    required this.storage,
    RecorderService? recorder,
    PlayerService? player,
    DateTime Function()? clock,
  })  : recorder = recorder ?? DeviceRecorder(),
        player = player ?? DevicePlayer(),
        _clock = clock ?? DateTime.now {
    this.player.onCompleted = _handlePlaybackCompleted;
  }

  final StorageAdapter storage;
  final RecorderService recorder;
  final PlayerService player;
  final DateTime Function() _clock;

  final BookData _data = BookData();
  bool _loaded = false;
  String? _audioDir;
  Future<void> _saveQueue = Future.value();
  final Random _random = Random();
  int _idCounter = 0;

  /// Écouteur privilégié (le mode soirée s'en sert pour enchaîner les vocaux).
  void Function(String messageId)? onPlaybackCompleted;

  bool get loaded => _loaded;
  bool get hasEvents => _data.events.isNotEmpty;
  List<BirthdayEvent> get events => List.unmodifiable(_data.events);
  bool get hapticsEnabled => _data.hapticsEnabled;
  AppTheme get theme => AppTheme.byId(activeEvent?.themeId);

  BirthdayEvent? get activeEvent {
    for (final e in _data.events) {
      if (e.id == _data.activeEventId) return e;
    }
    return _data.events.isEmpty ? null : _data.events.first;
  }

  /// Dédicaces du livre actif, de la plus récente à la plus ancienne.
  /// À horodatage égal, la dédicace ajoutée en dernier passe devant.
  List<GuestMessage> get messages {
    final event = activeEvent;
    if (event == null) return const [];
    final positions = <String, int>{};
    for (var i = 0; i < _data.messages.length; i++) {
      positions[_data.messages[i].id] = i;
    }
    final list = _data.messages.where((m) => m.eventId == event.id).toList()
      ..sort((a, b) {
        final byDate = b.createdAt.compareTo(a.createdAt);
        if (byDate != 0) return byDate;
        return (positions[b.id] ?? 0).compareTo(positions[a.id] ?? 0);
      });
    return list;
  }

  List<GuestMessage> get favoriteMessages =>
      messages.where((m) => m.favorite).toList();

  int get voiceCount => messages.where((m) => m.isVoice).length;
  int get textCount => messages.where((m) => !m.isVoice).length;
  int get totalAudioMs =>
      messages.fold<int>(0, (sum, m) => sum + (m.isVoice ? m.audioDurationMs : 0));

  /// Invité·e ayant laissé le plus de dédicaces (pour les souvenirs).
  MapEntry<String, int>? get mostActiveGuest {
    final counts = <String, int>{};
    for (final m in messages) {
      counts.update(safeName(m.author), (v) => v + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return null;
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }

  // ---------------------------------------------------------------------------
  // Cycle de vie
  // ---------------------------------------------------------------------------

  Future<void> init() async {
    try {
      _audioDir = await storage.audioDirectory();
      final raw = await storage.readBookJson();
      if (raw != null && raw.isNotEmpty) {
        final parsed = BookData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        _data.activeEventId = parsed.activeEventId;
        _data.events
          ..clear()
          ..addAll(parsed.events);
        _data.messages
          ..clear()
          ..addAll(parsed.messages);
        _data.hapticsEnabled = parsed.hapticsEnabled;
        if (_data.activeEventId == null && _data.events.isNotEmpty) {
          _data.activeEventId = _data.events.first.id;
        }
      }
    } catch (e) {
      debugPrint('Souffle: lecture du livre impossible ($e)');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() {
    final payload = jsonEncode(_data.toJson());
    _saveQueue = _saveQueue.then((_) async {
      try {
        await storage.writeBookJson(payload);
      } catch (e) {
        debugPrint('Souffle: sauvegarde impossible ($e)');
      }
    });
    return _saveQueue;
  }

  String _newId(String prefix) {
    _idCounter++;
    return '${prefix}_${_clock().millisecondsSinceEpoch}_${_idCounter}_${_random.nextInt(9999)}';
  }

  // ---------------------------------------------------------------------------
  // Livres d'or
  // ---------------------------------------------------------------------------

  Future<BirthdayEvent> createEvent({
    required String name,
    int? age,
    required DateTime date,
    required String themeId,
    String hostMessage = '',
  }) async {
    final event = BirthdayEvent(
      id: _newId('evt'),
      name: name.trim(),
      age: age,
      date: dateOnly(date),
      themeId: themeId,
      hostMessage: hostMessage.trim(),
      createdAt: _clock(),
    );
    _data.events.add(event);
    _data.activeEventId = event.id;
    notifyListeners();
    await _save();
    return event;
  }

  Future<void> updateEvent(
    String eventId, {
    String? name,
    int? age,
    bool clearAge = false,
    DateTime? date,
    String? themeId,
    String? hostMessage,
  }) async {
    final index = _data.events.indexWhere((e) => e.id == eventId);
    if (index == -1) return;
    _data.events[index] = _data.events[index].copyWith(
      name: name?.trim(),
      age: age,
      clearAge: clearAge,
      date: date != null ? dateOnly(date) : null,
      themeId: themeId,
      hostMessage: hostMessage?.trim(),
    );
    notifyListeners();
    await _save();
  }

  Future<void> setTheme(String themeId) async {
    final event = activeEvent;
    if (event == null) return;
    await updateEvent(event.id, themeId: themeId);
  }

  Future<void> switchEvent(String eventId) async {
    if (!_data.events.any((e) => e.id == eventId)) return;
    await stopPlayback();
    _data.activeEventId = eventId;
    notifyListeners();
    await _save();
  }

  Future<void> deleteEvent(String eventId) async {
    await stopPlayback();
    final removed = _data.messages.where((m) => m.eventId == eventId).toList();
    _data.messages.removeWhere((m) => m.eventId == eventId);
    _data.events.removeWhere((e) => e.id == eventId);
    for (final m in removed) {
      if (m.audioFile != null) {
        await storage.deleteAudio(m.audioFile!);
      }
    }
    if (_data.activeEventId == eventId) {
      _data.activeEventId = _data.events.isEmpty ? null : _data.events.first.id;
    }
    notifyListeners();
    await _save();
  }

  /// Crée le livre d'or d'exemple pour découvrir l'application.
  Future<void> createDemoEvent() async {
    final now = _clock();
    final eventId = _newId('evt');
    final demo = <GuestMessage>[
      _demoMessage(eventId, 'Maman', '😘', 0, true, now.subtract(const Duration(hours: 2)),
          'Trente ans déjà… et toujours la petite fille qui chantait plus fort que la radio. Je t\'aime, ma puce.'),
      _demoMessage(eventId, 'Thomas', '😂', 1, false, now.subtract(const Duration(hours: 5)),
          'On n\'oubliera jamais le road-trip de 2019, la carte perdue et le karaoké à 3 h du matin. Joyeux anniversaire, légende !'),
      _demoMessage(eventId, 'Inès', '🌟', 2, true, now.subtract(const Duration(hours: 9)),
          'Que cette nouvelle année te ressemble : lumineuse, généreuse et un peu imprévisible. Hâte de trinquer ce soir !'),
      _demoMessage(eventId, 'Papa', '🥂', 3, false, now.subtract(const Duration(days: 1, hours: 3)),
          'Fier de la personne que tu es devenue. Passe une merveilleuse journée, on remet ça autour d\'un gâteau.'),
      _demoMessage(eventId, 'Chloé', '❤️', 4, true, now.subtract(const Duration(days: 2, hours: 1)),
          'Ma plus belle rencontre de ces dix dernières années. Vivement le prochain voyage toutes les deux !'),
      _demoMessage(eventId, 'Kevin', '🎁', 0, false, now.subtract(const Duration(days: 3)),
          'Joyeux anniversaire ! On t\'a réservé une petite surprise… ne te retourne pas tout de suite 👀'),
    ];
    final event = BirthdayEvent(
      id: eventId,
      name: 'Léa',
      age: 30,
      date: dateOnly(now),
      themeId: 'confetti',
      hostMessage: 'Trente bougies, mille souvenirs — à toi de souffler !',
      createdAt: now,
    );
    _data.events.add(event);
    _data.messages.addAll(demo);
    _data.activeEventId = event.id;
    notifyListeners();
    await _save();
  }

  GuestMessage _demoMessage(
    String eventId,
    String author,
    String emoji,
    int paper,
    bool favorite,
    DateTime createdAt,
    String text,
  ) {
    return GuestMessage(
      id: _newId('msg'),
      eventId: eventId,
      author: author,
      text: text,
      emoji: emoji,
      paperIndex: paper,
      favorite: favorite,
      createdAt: createdAt,
    );
  }

  // ---------------------------------------------------------------------------
  // Dédicaces
  // ---------------------------------------------------------------------------

  String newAudioFileName() => '${_newId('audio')}.m4a';

  Future<String> audioPathFor(String fileName) async {
    final dir = _audioDir ??= await storage.audioDirectory();
    return p.join(dir, fileName);
  }

  Future<GuestMessage> addMessage({
    required String author,
    String? text,
    String? audioFile,
    int audioDurationMs = 0,
    String emoji = '🎉',
    int paperIndex = 0,
  }) async {
    final event = activeEvent;
    if (event == null) {
      throw StateError('Aucun livre d\'or actif.');
    }
    final message = GuestMessage(
      id: _newId('msg'),
      eventId: event.id,
      author: author.trim(),
      text: text?.trim(),
      audioFile: audioFile,
      audioDurationMs: audioDurationMs,
      emoji: emoji,
      paperIndex: paperIndex,
      createdAt: _clock(),
    );
    _data.messages.add(message);
    notifyListeners();
    await _save();
    return message;
  }

  Future<void> toggleFavorite(String messageId) async {
    final index = _data.messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;
    final m = _data.messages[index];
    _data.messages[index] = m.copyWith(favorite: !m.favorite);
    notifyListeners();
    await _save();
  }

  Future<void> deleteMessage(String messageId) async {
    final index = _data.messages.indexWhere((m) => m.id == messageId);
    if (index == -1) return;
    final m = _data.messages.removeAt(index);
    if (player.currentMessageId.value == messageId) {
      await stopPlayback();
    }
    if (m.audioFile != null) {
      await storage.deleteAudio(m.audioFile!);
    }
    notifyListeners();
    await _save();
  }

  Future<void> clearActiveEventMessages() async {
    final event = activeEvent;
    if (event == null) return;
    await stopPlayback();
    final removed = _data.messages.where((m) => m.eventId == event.id).toList();
    _data.messages.removeWhere((m) => m.eventId == event.id);
    for (final m in removed) {
      if (m.audioFile != null) {
        await storage.deleteAudio(m.audioFile!);
      }
    }
    notifyListeners();
    await _save();
  }

  // ---------------------------------------------------------------------------
  // Préférences & retours haptiques
  // ---------------------------------------------------------------------------

  Future<void> setHapticsEnabled(bool value) async {
    if (_data.hapticsEnabled == value) return;
    _data.hapticsEnabled = value;
    notifyListeners();
    await _save();
  }

  // Les retours haptiques ne bloquent jamais l'interface : on les déclenche
  // sans attendre la réponse de la plateforme.
  Future<void> lightHaptic() async {
    if (!_data.hapticsEnabled) return;
    unawaited(HapticFeedback.lightImpact().catchError((_) {}));
  }

  Future<void> selectionHaptic() async {
    if (!_data.hapticsEnabled) return;
    unawaited(HapticFeedback.selectionClick().catchError((_) {}));
  }

  Future<void> successHaptic() async {
    if (!_data.hapticsEnabled) return;
    unawaited(HapticFeedback.mediumImpact().catchError((_) {}));
  }

  // ---------------------------------------------------------------------------
  // Lecture audio
  // ---------------------------------------------------------------------------

  Future<void> togglePlayback(GuestMessage message) async {
    if (!message.isVoice || message.audioFile == null) return;
    final id = message.id;
    if (player.currentMessageId.value == id) {
      if (player.isPlaying.value) {
        await player.pause();
      } else {
        await player.resume();
      }
      return;
    }
    final path = await audioPathFor(message.audioFile!);
    await player.play(id, path);
  }

  Future<void> stopPlayback() async {
    if (player.currentMessageId.value != null) {
      await player.stop();
    }
  }

  void _handlePlaybackCompleted(String messageId) {
    onPlaybackCompleted?.call(messageId);
    // Notifie l'interface (le mode soirée écoute aussi ce signal).
    notifyListeners();
  }

  @override
  void dispose() {
    unawaited(player.dispose());
    unawaited(recorder.dispose());
    super.dispose();
  }
}

// Modèles de données de Souffle.

class BirthdayEvent {
  const BirthdayEvent({
    required this.id,
    required this.name,
    required this.date,
    required this.themeId,
    this.age,
    this.hostMessage = '',
    required this.createdAt,
  });

  final String id;
  final String name;
  final int? age;
  final DateTime date;
  final String themeId;
  final String hostMessage;
  final DateTime createdAt;

  BirthdayEvent copyWith({
    String? name,
    int? age,
    bool clearAge = false,
    DateTime? date,
    String? themeId,
    String? hostMessage,
  }) {
    return BirthdayEvent(
      id: id,
      name: name ?? this.name,
      age: clearAge ? null : (age ?? this.age),
      date: date ?? this.date,
      themeId: themeId ?? this.themeId,
      hostMessage: hostMessage ?? this.hostMessage,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'age': age,
        'date': date.toIso8601String(),
        'themeId': themeId,
        'hostMessage': hostMessage,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BirthdayEvent.fromJson(Map<String, dynamic> json) {
    return BirthdayEvent(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      age: (json['age'] as num?)?.toInt(),
      date: DateTime.tryParse(json['date'] as String? ?? '') ?? DateTime.now(),
      themeId: json['themeId'] as String? ?? 'confetti',
      hostMessage: json['hostMessage'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class GuestMessage {
  const GuestMessage({
    required this.id,
    required this.eventId,
    required this.author,
    this.text,
    this.audioFile,
    this.audioDurationMs = 0,
    this.emoji = '🎉',
    this.paperIndex = 0,
    this.favorite = false,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String author;
  final String? text;

  /// Nom du fichier audio dans le dossier `audio/` (null pour un message écrit).
  final String? audioFile;
  final int audioDurationMs;
  final String emoji;
  final int paperIndex;
  final bool favorite;
  final DateTime createdAt;

  bool get isVoice => audioFile != null && audioFile!.isNotEmpty;

  GuestMessage copyWith({
    String? text,
    String? audioFile,
    int? audioDurationMs,
    String? emoji,
    int? paperIndex,
    bool? favorite,
  }) {
    return GuestMessage(
      id: id,
      eventId: eventId,
      author: author,
      text: text ?? this.text,
      audioFile: audioFile ?? this.audioFile,
      audioDurationMs: audioDurationMs ?? this.audioDurationMs,
      emoji: emoji ?? this.emoji,
      paperIndex: paperIndex ?? this.paperIndex,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'eventId': eventId,
        'author': author,
        'text': text,
        'audioFile': audioFile,
        'audioDurationMs': audioDurationMs,
        'emoji': emoji,
        'paperIndex': paperIndex,
        'favorite': favorite,
        'createdAt': createdAt.toIso8601String(),
      };

  factory GuestMessage.fromJson(Map<String, dynamic> json) {
    return GuestMessage(
      id: json['id'] as String,
      eventId: json['eventId'] as String? ?? '',
      author: json['author'] as String? ?? '',
      text: json['text'] as String?,
      audioFile: json['audioFile'] as String?,
      audioDurationMs: (json['audioDurationMs'] as num?)?.toInt() ?? 0,
      emoji: json['emoji'] as String? ?? '🎉',
      paperIndex: (json['paperIndex'] as num?)?.toInt() ?? 0,
      favorite: json['favorite'] as bool? ?? false,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class BookData {
  BookData({
    this.schema = 1,
    this.activeEventId,
    List<BirthdayEvent>? events,
    List<GuestMessage>? messages,
    this.hapticsEnabled = true,
  })  : events = events ?? [],
        messages = messages ?? [];

  final int schema;
  String? activeEventId;
  final List<BirthdayEvent> events;
  final List<GuestMessage> messages;
  bool hapticsEnabled;

  Map<String, dynamic> toJson() => {
        'schema': schema,
        'activeEventId': activeEventId,
        'hapticsEnabled': hapticsEnabled,
        'events': events.map((e) => e.toJson()).toList(),
        'messages': messages.map((m) => m.toJson()).toList(),
      };

  factory BookData.fromJson(Map<String, dynamic> json) {
    return BookData(
      schema: (json['schema'] as num?)?.toInt() ?? 1,
      activeEventId: json['activeEventId'] as String?,
      hapticsEnabled: json['hapticsEnabled'] as bool? ?? true,
      events: (json['events'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(BirthdayEvent.fromJson)
          .toList(),
      messages: (json['messages'] as List? ?? [])
          .whereType<Map<String, dynamic>>()
          .map(GuestMessage.fromJson)
          .toList(),
    );
  }
}

/// Petites constantes éditoriales de l'application.
class SouffleContent {
  static const List<String> stickers = [
    '🎉',
    '🥳',
    '❤️',
    '😂',
    '🥂',
    '🌟',
    '🎁',
    '🎂',
    '😘',
    '🙌',
    '🍀',
    '💃',
  ];

  static const List<String> messagePrompts = [
    'Raconte ton meilleur souvenir avec {name}…',
    'Ton vœu le plus fou pour cette nouvelle année…',
    'La chose qui te fait sourire chez {name}…',
    'Une private joke que vous seuls comprenez…',
  ];

  static const List<String> starters = [
    'Je me souviens de…',
    'Joyeux anniversaire ! Cette année, je te souhaite…',
    'Ce que j\'adore chez toi, c\'est…',
    'On n\'oubliera jamais le jour où…',
  ];
}

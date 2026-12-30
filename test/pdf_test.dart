import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:souffle/models/models.dart';
import 'package:souffle/services/pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('génère un livre d\'or PDF complet', () async {
    final now = DateTime(2026, 12, 30, 18, 30);
    final event = BirthdayEvent(
      id: 'evt1',
      name: 'Léa',
      age: 30,
      date: DateTime(2026, 12, 30),
      themeId: 'confetti',
      hostMessage: 'Trente bougies, mille souvenirs — à toi de souffler !',
      createdAt: now,
    );
    final messages = [
      GuestMessage(
        id: 'm1',
        eventId: 'evt1',
        author: 'Maman',
        text:
            'Trente ans déjà… et toujours la petite fille qui chantait plus fort que la radio. Je t\'aime, ma puce.',
        emoji: '😘',
        paperIndex: 0,
        favorite: true,
        createdAt: now.subtract(const Duration(hours: 2)),
      ),
      GuestMessage(
        id: 'm2',
        eventId: 'evt1',
        author: 'Marc',
        audioFile: 'audio_test.m4a',
        audioDurationMs: 17000,
        emoji: '🥂',
        paperIndex: 3,
        createdAt: now.subtract(const Duration(minutes: 5)),
      ),
      for (var i = 0; i < 24; i++)
        GuestMessage(
          id: 'm${i + 3}',
          eventId: 'evt1',
          author: 'Invité ${i + 1}',
          text:
              'Un très joyeux anniversaire à toi ! Que cette nouvelle année soit douce, lumineuse et pleine de belles surprises. On t\'embrasse fort.',
          emoji: '🎉',
          paperIndex: i % 5,
          createdAt: now.subtract(Duration(hours: i + 3)),
        ),
    ];

    final bytes = await PdfService.buildGuestbook(
      event: event,
      messages: messages,
      generatedAt: now,
    );

    expect(bytes.length, greaterThan(10000));
    // En-tête PDF valide.
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    // Écriture dans le dossier temporaire du système (portable, CI comprise).
    final dir = Directory.systemTemp.createTempSync('souffle_pdf_test');
    final out = File('${dir.path}/souffle_test.pdf');
    await out.writeAsBytes(bytes);
    expect(await out.length(), bytes.length);
    await dir.delete(recursive: true);
  });
}

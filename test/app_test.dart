import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:souffle/app.dart';
import 'package:souffle/services/audio_service.dart';
import 'package:souffle/services/storage.dart';
import 'package:souffle/state/app_state.dart';
import 'package:souffle/utils/formatters.dart';

class FakeRecorder implements RecorderService {
  @override
  Future<bool> hasPermission() async => true;
  @override
  Future<void> start(String path) async {}
  @override
  Future<String?> stop() async => null;
  @override
  Future<void> cancel() async {}
  @override
  Future<void> pause() async {}
  @override
  Future<void> resume() async {}
  @override
  Stream<InputLevel> get onLevel => const Stream.empty();
  @override
  Future<void> dispose() async {}
}

class FakePlayer implements PlayerService {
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
    currentMessageId.value = messageId;
    isPlaying.value = true;
  }

  @override
  Future<void> pause() async => isPlaying.value = false;
  @override
  Future<void> resume() async => isPlaying.value = true;
  @override
  Future<void> stop() async {
    isPlaying.value = false;
    currentMessageId.value = null;
    position.value = Duration.zero;
  }

  @override
  Future<void> dispose() async {}
}

AppState makeState([MemoryStorage? storage]) {
  var tick = 0;
  return AppState(
    storage: storage ?? MemoryStorage(),
    recorder: FakeRecorder(),
    player: FakePlayer(),
    clock: () => DateTime(2026, 12, 30, 18, 0, tick++),
  );
}

Future<void> loadAppFonts() async {
  final fraunces = FontLoader('Fraunces')
    ..addFont(rootBundle.load('assets/fonts/Fraunces.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Fraunces-Italic.ttf'));
  await fraunces.load();
  final manrope = FontLoader('Manrope')
    ..addFont(rootBundle.load('assets/fonts/Manrope.ttf'));
  await manrope.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  group('Formatters', () {
    test('dates et durées en français', () {
      final d = DateTime(2026, 12, 30);
      expect(formatPartyDate(d), 'Mercredi 30 décembre');
      expect(formatFullDate(d), '30 décembre 2026');
      expect(countdownLabel(d, now: DateTime(2026, 12, 30, 9)), 'C\'est aujourd\'hui !');
      expect(countdownLabel(d, now: DateTime(2026, 12, 29)), 'C\'est demain !');
      expect(countdownLabel(d, now: DateTime(2026, 12, 27)), 'Dans 3 jours');
      expect(formatDuration(const Duration(seconds: 134)), '2:14');
      expect(formatTotalDuration(134000), '2 min 14 s');
      expect(pluralize(1, 'dédicace'), '1 dédicace');
      expect(pluralize(3, 'vocal', 'vocaux'), '3 vocaux');
    });

    test('typographie française', () {
      expect(typo('Bravo !'), 'Bravo\u202F!');
      expect(typo('Alors : oui'), 'Alors\u00A0: oui');
      expect(guillemets('Salut'), '«\u00A0Salut\u00A0»');
    });
  });

  group('AppState', () {
    test('crée un événement, ajoute et persiste des dédicaces', () async {
      final storage = MemoryStorage();
      final state = makeState(storage);
      await state.init();
      expect(state.loaded, true);
      expect(state.hasEvents, false);

      final event = await state.createEvent(
        name: 'Léa',
        age: 30,
        date: DateTime(2026, 12, 30),
        themeId: 'jardin',
        hostMessage: 'Bon anniversaire !',
      );
      expect(state.activeEvent?.id, event.id);
      expect(state.theme.id, 'jardin');

      final m1 = await state.addMessage(
        author: 'Maman',
        text: 'Trente ans déjà…',
        emoji: '😘',
        paperIndex: 1,
      );
      final m2 = await state.addMessage(
        author: 'Marc',
        audioFile: 'audio_1.m4a',
        audioDurationMs: 12000,
        emoji: '🥂',
      );
      expect(state.messages.length, 2);
      expect(state.voiceCount, 1);
      expect(state.textCount, 1);
      expect(state.totalAudioMs, 12000);
      expect(state.messages.first.id, m2.id);

      await state.toggleFavorite(m1.id);
      expect(state.favoriteMessages.length, 1);

      // Persistance : un nouvel état relit le même stockage.
      final reloaded = makeState(storage);
      await reloaded.init();
      expect(reloaded.activeEvent?.name, 'Léa');
      expect(reloaded.messages.length, 2);
      expect(reloaded.favoriteMessages.single.author, 'Maman');
      expect(reloaded.theme.id, 'jardin');
      final raw = jsonDecode((await storage.readBookJson())!) as Map<String, dynamic>;
      expect((raw['messages'] as List).length, 2);

      await state.deleteMessage(m2.id);
      expect(storage.deletedAudio, contains('audio_1.m4a'));
      expect(state.voiceCount, 0);
    });

    test('gère plusieurs livres d\'or et la suppression', () async {
      final state = makeState();
      await state.init();
      await state.createEvent(
        name: 'Léa',
        date: DateTime(2026, 12, 30),
        themeId: 'confetti',
      );
      await state.addMessage(author: 'Maman', text: 'Youpi');
      await state.createEvent(
        name: 'Papa',
        date: DateTime(2027, 3, 12),
        themeId: 'soleil',
      );
      expect(state.events.length, 2);
      expect(state.messages, isEmpty);
      expect(state.activeEvent?.name, 'Papa');

      await state.switchEvent(state.events.first.id);
      expect(state.activeEvent?.name, 'Léa');
      expect(state.messages.length, 1);

      await state.deleteEvent(state.events.first.id);
      expect(state.events.length, 1);
      expect(state.activeEvent?.name, 'Papa');
      expect(state.messages, isEmpty);
    });

    test('le livre d\'exemple contient des dédicaces prêtes à découvrir', () async {
      final state = makeState();
      await state.init();
      await state.createDemoEvent();
      expect(state.activeEvent?.name, 'Léa');
      expect(state.activeEvent?.age, 30);
      expect(state.messages.length, 6);
      expect(state.favoriteMessages.length, 3);
    });
  });

  group('Parcours application', () {
    testWidgets('onboarding → livre d\'exemple → mur → dépôt d\'un petit mot',
        (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = makeState();
      await tester.pumpWidget(SouffleApp(state: state));
      await tester.pumpAndSettle();

      // Onboarding
      expect(find.text('Ouvrir le livre d\'or'), findsOneWidget);
      expect(find.text('Découvrir avec un livre d\'exemple'), findsOneWidget);

      final demoLink = find.text('Découvrir avec un livre d\'exemple');
      await tester.ensureVisible(demoLink);
      await tester.pumpAndSettle();
      await tester.tap(demoLink);
      await tester.pumpAndSettle();

      // Accueil
      expect(find.text('Léa'), findsWidgets);
      expect(find.text('Faire circuler le téléphone'), findsOneWidget);
      expect(find.text('Dernières dédicaces'), findsOneWidget);

      // Le mur
      await tester.tap(find.text('Le mur'));
      await tester.pumpAndSettle();
      expect(find.text('Le mur des dédicaces'), findsOneWidget);
      expect(find.text('Maman'), findsWidgets);

      // Souvenirs & réglages
      await tester.tap(find.text('Souvenirs'));
      await tester.pumpAndSettle();
      expect(find.text('La carte souvenir'), findsOneWidget);
      expect(find.text('Le livre d\'or en PDF'), findsOneWidget);

      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();
      expect(find.text('Mes livres d\'or'), findsOneWidget);
      expect(find.text('Retours vibrants'), findsOneWidget);

      // Nouvelle dédicace écrite
      await tester.tap(find.bySemanticsLabel('Laisser une dédicace'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle dédicace'), findsOneWidget);

      await tester.tap(find.text('Petit mot'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(2));
      await tester.enterText(fields.at(0), 'Joyeux anniversaire Léa !');
      await tester.enterText(fields.at(1), 'Tata Jo');
      await tester.pumpAndSettle();

      final submit = find.text('Déposer dans le livre d\'or');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      // Retour sur le mur avec la nouvelle dédicace
      expect(find.text('Le mur des dédicaces'), findsOneWidget);
      expect(find.textContaining('Joyeux anniversaire Léa'), findsOneWidget);
      expect(find.text('Tata Jo'), findsWidgets);
      expect(state.messages.length, 7);
    });

    testWidgets('crée un livre depuis l\'onboarding', (tester) async {
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final state = makeState();
      await tester.pumpWidget(SouffleApp(state: state));
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Nina');
      await tester.enterText(fields.at(1), '12');
      await tester.pumpAndSettle();

      final cta = find.text('Ouvrir le livre d\'or');
      await tester.ensureVisible(cta);
      await tester.pumpAndSettle();
      await tester.tap(cta);
      await tester.pumpAndSettle();

      expect(state.activeEvent?.name, 'Nina');
      expect(state.activeEvent?.age, 12);
      expect(find.text('Nina'), findsWidgets);
      expect(find.text('Le livre d\'or est encore vierge'), findsOneWidget);
    });
  });
}

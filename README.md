<p align="center">
  <img src="assets/brand/icon.png" width="132" alt="Logo Souffle : une bougie minimaliste sur un disque soleil" />
</p>

<h1 align="center">Souffle</h1>
<p align="center"><strong>Le livre d'or téléphonique qui se raconte à voix haute.</strong></p>

<p align="center">
  <a href="https://github.com/TSEFACKDEV/livre-dor-telephonique-anniversaire/releases/latest"><img alt="Dernière release" src="https://img.shields.io/github/v/release/TSEFACKDEV/livre-dor-telephonique-anniversaire?color=FF6B57&label=release" /></a>
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.44.4-26164F?logo=flutter&logoColor=white" />
  <img alt="Android 7+" src="https://img.shields.io/badge/Android-7.0%2B-66E0BF" />
  <img alt="iOS 15+" src="https://img.shields.io/badge/iOS-15%2B-FFC83D" />
  <img alt="Licence MIT" src="https://img.shields.io/badge/licence-MIT-B9A3FF" />
</p>

---

**Souffle** transforme un simple téléphone en livre d'or d'anniversaire vivant. On fait circuler l'appareil
parmi les invités : chacun laisse **un message vocal** ou **un petit mot**, choisit son humeur et la couleur
de sa carte, puis la dédicace vient s'épingler sur le mur. On réécoute tout, on projette les messages en
mode soirée, et on repart avec une **carte souvenir** et un **livre d'or en PDF** à envoyer à ceux qui
n'ont pas pu être là.

Tout fonctionne **hors ligne** : les dédicaces, les audios et les réglages restent sur le téléphone.

> **Version web** : une réécriture installable (PWA), pensée mobile d'abord, se trouve dans [`webapp/`](webapp/README.md).

## Aperçu

| Accueil | Le mur des dédicaces | Nouvelle dédicace | Enregistrement vocal |
| --- | --- | --- | --- |
| ![Accueil](docs/screenshots/02-accueil.png) | ![Le mur](docs/screenshots/04-mur.png) | ![Nouvelle dédicace](docs/screenshots/05-nouvelle-dedicace.png) | ![Enregistrement](docs/screenshots/06-enregistrement.png) |

| Onboarding | Petit mot écrit | Mode soirée (vocal) | Mode soirée (citation) |
| --- | --- | --- | --- |
| ![Onboarding](docs/screenshots/01-onboarding.png) | ![Petit mot](docs/screenshots/08-petit-mot.png) | ![Soirée vocal](docs/screenshots/09-mode-soiree-vocal.png) | ![Soirée texte](docs/screenshots/10-mode-soiree-texte.png) |

| Souvenirs & carte | Export PDF | Réglages | Options d'une dédicace |
| --- | --- | --- | --- |
| ![Souvenirs](docs/screenshots/11-souvenirs.png) | ![Export](docs/screenshots/12-souvenirs-export.png) | ![Réglages](docs/screenshots/13-reglages.png) | ![Options](docs/screenshots/14-options-dedicace.png) |

## Téléchargements

Tous les fichiers sont publiés dans les **[Releases GitHub](../../releases/latest)**, accompagnés de leurs empreintes SHA-256 (`SHA256SUMS.txt`).

| Plateforme | Fichier | Taille | Notes |
| --- | --- | --- | --- |
| Android | `souffle-v1.0.0-android-arm64-v8a.apk` | ≈ 23,6 Mo | **Recommandé** pour tous les téléphones Android récents (64 bits) |
| Android | `souffle-v1.0.0-android-universal.apk` | ≈ 63 Mo | Compatible 32 / 64 bits et émulateurs |
| Android | `souffle-v1.0.0-android-armeabi-v7a.apk` | ≈ 21,7 Mo | Pour les appareils Android 32 bits plus anciens |
| Android | `souffle-v1.0.0-android-play-store.aab` | ≈ 61 Mo | Android App Bundle à déposer sur Google Play Console |
| iOS | `souffle-v1.0.0-ios-unsigned.ipa` | ≈ 12,3 Mo | **IPA non signé**, construit par GitHub Actions (macOS) |

> **À propos de l'iOS :** une version iOS signée pour l'App Store ou TestFlight exige un compte Apple
> Developer (certificat de distribution + profil de provisionnement), qui n'est pas disponible dans
> l'environnement de build Linux. L'IPA publié ici est donc **non signé** : il est produit sur un runner
> macOS par le workflow [`ios-unsigned.yml`](.github/workflows/ios-unsigned.yml) et peut être :
> - re-signé avec votre compte Apple (Xcode → *Product → Archive*, ou `xcodebuild` avec votre équipe) ;
> - installé sur un iPhone via AltStore / Sideloadly après re-signature avec votre identifiant Apple.
>
> Une fois le compte Apple Developer disponible, il suffit d'ouvrir le projet dans Xcode
> (`ios/Runner.xcworkspace`) et de lancer *Product → Archive → Distribute App* pour publier sur TestFlight.

### Installation Android

1. Télécharger l'APK (de préférence `arm64-v8a`).
2. Autoriser l'installation depuis cette source si Android le demande.
3. Ouvrir **Souffle**, créer le livre d'or ou toucher « Découvrir avec un livre d'exemple ».

L'APK de release est signé (RSA 2048, SHA-256 `13:35:f0:36:36:68:39:5f:01:e1:21:2f:e7:ec:e4:e3:f7:46:e4:0a:dd:f7:b9:0a:ea:3d:0d:6f:f7:7d:a0:fa`).
La clé de signature et `android/key.properties` ne sont pas versionnés.

## Fonctionnalités

- **Livre d'or d'anniversaire** : prénom de la star, âge (facultatif), date de la fête, mot d'accueil et ambiance.
- **4 ambiances** : *Confetti*, *Soleil couchant*, *Jardin secret* et *Nuit bleue*, appliquées en direct partout.
- **Dédicaces vocales** : enregistrement jusqu'à 2 minutes, chrono, pause/reprise, waveform vivante, réécoute avant dépôt.
- **Petits mots écrits** : 500 caractères, suggestions pour lancer l'inspiration, compteur.
- **Personnalisation** : prénom de l'invité, émotion (12 stickers), couleur de carte parmi 5 papiers.
- **Mur en mosaïque** : cartes en papier scotchées, filtres (*Toutes*, *Vocaux*, *Textes*, *Coups de cœur*), favoris, lecture audio intégrée, suppression avec confirmation.
- **Mode soirée** : projection plein écran, défilement automatique, lecture enchaînée des vocaux, pluie de confettis, contrôle lecture/pause, écran maintenu allumé.
- **Carte souvenir** : poster généré et partagé en image haute définition.
- **Livre d'or en PDF** : couverture illustrée, toutes les dédicaces mises en page (vocaux inclus), prêt à imprimer ou partager.
- **Plusieurs livres d'or** : créez et basculez entre plusieurs anniversaires, chacun avec ses dédicaces.
- **Réglages** : modification de l'événement, changement d'ambiance, retours haptiques, effacement sécurisé.
- **Respect de l'accessibilité** : cibles tactiles ≥ 44 px, sémantique, réduction des animations respectée, textes contrastés.
- **100 % local** : aucune inscription, aucun compte, aucune donnée envoyée sur Internet.

## Comment ça marche

1. **Préparez le livre** — prénom, âge, date, ambiance et petit mot d'accueil.
2. **Faites circuler le téléphone** — chaque invité enregistre un vocal ou écrit un mot, puis dépose sa dédicace (confettis garantis).
3. **Profitez** — réécoutez le mur, lancez le mode soirée sur une enceinte ou la télé, partagez la carte souvenir et exportez le PDF.

## Développement

### Stack

- **Flutter 3.44.4 / Dart 3.12** — Android (minSdk 24, targetSdk 36) et iOS 15+.
- **Polices embarquées** : [Fraunces](https://fonts.google.com/specimen/Fraunces) (titres, variable `wght`/`SOFT`/`WONK`/`opsz`)
  et [Manrope](https://fonts.google.com/specimen/Manrope) (interface) — aucune requête réseau.
- **Icônes** : [Lucide](https://lucide.dev) via `lucide_icons_flutter` (tree-shakées à 14 Ko).
- **Packages** : `record` (enregistrement m4a), `audioplayers` (lecture), `path_provider`, `share_plus` (partage image/PDF),
  `pdf` (génération du livre), `wakelock_plus` (mode soirée), `flutter_localizations`.
- **Architecture** : `ChangeNotifier` + `InheritedNotifier` (`AppStateScope`), services injectables
  (stockage JSON, enregistreur, lecteur) pour des tests sans dépendance native.

### Structure

```text
lib/
├── app.dart, main.dart          # amorçage, thème, navigation racine
├── models/models.dart           # BirthdayEvent, GuestMessage, BookData
├── state/                       # AppState (ChangeNotifier) + AppStateScope
├── services/
│   ├── storage.dart             # JSON + dossier audio (FileStorage / MemoryStorage)
│   ├── audio_service.dart       # DeviceRecorder, DevicePlayer (interfaces mockables)
│   └── pdf_service.dart         # livre d'or PDF (couverture, dédicaces)
├── screens/
│   ├── onboarding_screen.dart   # création du premier livre
│   ├── home_shell.dart          # onglets + dock flottant + bouton micro
│   ├── party_home_screen.dart   # héros, compte à rebours, statistiques, dernières dédicaces
│   ├── wall_screen.dart         # mosaïque, filtres, favoris, suppression
│   ├── record_screen.dart       # vocal (waveform, pause, réécoute) ou petit mot
│   ├── party_mode_screen.dart   # projection plein écran et lecture automatique
│   ├── memories_screen.dart     # statistiques, carte souvenir, export PDF
│   └── settings_screen.dart     # événement, ambiances, livres, préférences, données
├── theme/                       # ambiances, tokens, styles Fraunces/Manrope
├── widgets/                     # guirlande, confettis, cartes papier, waveform, formulaire…
└── utils/formatters.dart        # dates et durées en français, typographie (espaces insécables)
```

### Lancer le projet

```bash
flutter pub get
flutter run            # sur un appareil ou émulateur connecté
flutter test           # 8 tests (état, parcours UI, PDF)
flutter analyze        # 0 problème
```

### Compiler

```bash
# Android — APK universel
flutter build apk --release

# Android — APK par architecture (plus légers)
flutter build apk --release --split-per-abi

# Android — App Bundle pour Google Play
flutter build appbundle --release

# iOS — nécessite macOS + Xcode
flutter build ios --release --no-codesign   # IPA non signé (comme la CI)
flutter build ipa --release                 # IPA signé (avec compte Apple Developer)
```

**Signature Android** : créez `android/key.properties` (ignoré par Git) et déposez le keystore dans `android/app/` :

```properties
storePassword=motdepasse
keyPassword=motdepasse
keyAlias=souffle
storeFile=souffle-release.jks
```

Sans ce fichier, Gradle signe automatiquement la release avec la clé de debug (pratique pour les contributions,
jamais pour une publication).

### Intégration continue

- [`ci.yml`](.github/workflows/ci.yml) — `flutter analyze` + `flutter test` sur chaque push et pull request.
- [`ios-unsigned.yml`](.github/workflows/ios-unsigned.yml) — construit l'IPA iOS de release sans signature sur
  `macos-latest` et le publie comme artefact (`workflow_dispatch`).

### Générer les icônes et le splash

```bash
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

Les sources vectorielles du logo sont dans `assets/brand/` (`icon.svg`, `icon_foreground.svg`, `glyph.svg`).

## Licence

[MIT](LICENSE) © 2026 TSEFACKDEV

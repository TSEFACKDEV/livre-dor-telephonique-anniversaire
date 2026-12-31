# Souffle — application web

Réécriture web (PWA) de l'application Flutter du dossier parent : mobile d'abord, installable, utilisable
hors ligne. Les dédicaces et les voix sont gardées dans le navigateur de l'hôte (IndexedDB), sans compte.
Un petit serveur optionnel permet aux invités de déposer depuis leur propre téléphone, par QR code.

```bash
npm install
npm run dev        # développement (dans un second terminal : npm run dev:api, pour le QR code)
npm run build      # site dans dist/
npm start          # site et dépôt des invités sur http://localhost:8787
npm test           # tests unitaires
npx playwright install chromium && npm run build && npm run test:e2e
```

Sans le QR code, `dist/` suffit et se dépose sur n'importe quel hébergement statique.
**Le HTTPS est obligatoire** : les navigateurs refusent le micro sur une adresse non sécurisée (sauf `localhost`).

## Dépôt par QR code

1. L'hôte crée le QR code : le serveur garde la fiche de la fête (prénom, âge, date, ambiance, mot d'accueil) et rend un code public et une clé secrète.
2. L'invité ouvre `#/i/<code>` et envoie sa dédicace. Le code ne permet que de lire la fiche et de déposer.
3. L'appareil de l'hôte relève la boîte toutes les 7 secondes avec sa clé, enregistre, **puis** efface du serveur.

Pour imprimer un QR code avant d'avoir l'appareil de la fête : créer le livre avec `POST /api/books`, puis ouvrir
`#/h/<code>.<clé>` sur cet appareil. Ce lien est secret et ne s'ouvre que sur un seul appareil.

Un livre expire au bout de 90 jours. La clé n'existe que sur l'appareil de l'hôte et n'est pas dans la sauvegarde
`.zip` : si ses données de navigateur sont effacées, les dédicaces pas encore relevées sont perdues.

## Mise en ligne

`.github/workflows/webapp.yml` teste chaque demande de fusion ; sur `main`, il envoie aussi l'image Docker au VPS,
et revient à la version précédente si la nouvelle ne démarre pas. Réglages GitHub (Settings › Secrets and variables › Actions) :

| Nom | Type | Contenu |
|---|---|---|
| `VPS_HOST`, `VPS_USER` | variable | adresse et compte SSH (ce compte doit pouvoir lancer Docker) |
| `SOUFFLE_URL` | variable | adresse publique, vérifiée après chaque mise en ligne |
| `VPS_SSH_KEY` | secret | clé privée réservée au déploiement |
| `VPS_KNOWN_HOSTS` | secret | résultat vérifié de `ssh-keyscan <adresse>` |

Installation, une seule fois : copier `compose.yml` et `deploy.sh` dans `/opt/souffle` sur le VPS (à refaire à la main
s'ils changent), puis autoriser la clé dans le `~/.ssh/authorized_keys` du compte de déploiement, limitée à ce script :
`restrict,command="sh /opt/souffle/deploy.sh" ssh-ed25519 AAAA…`

L'application écoute sur `127.0.0.1:8787` (`SOUFFLE_BIND` et `SOUFFLE_PORT` dans `/opt/souffle/.env` pour changer). Un proxy
HTTPS se place devant : avec Caddy, `reverse_proxy 127.0.0.1:8787` ; avec nginx, ajouter `client_max_body_size 30m;` et
`proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;`.

## Organisation

- `src/lib` — logique sans interface : base (`db`), état (`store`), micro (`recorder`), lecture (`player`),
  sauvegardes (`backup`), PDF (`pdf`), carte souvenir (`poster`), navigation (`router`).
- `server` — site et boîte aux lettres des invités (Node et SQLite, sans dépendance). `src/lib/remote` en est le client.
- `src/ui` — composants partagés. `src/screens` — un fichier par écran.
- `tests` — unitaires (Vitest). `e2e` — parcours réels sur 320 px, 390 px et 1440 px (Playwright).

## Règles à garder

- On écrit en base **avant** de mettre l'écran à jour : ce qui est affiché comme sauvé l'est vraiment.
- Une base illisible affiche une erreur ; elle n'est jamais traitée comme un livre vide.
- Les dates de fête sont des jours civils (`AAAA-MM-JJ`), comptés en UTC pour ignorer les changements d'heure.

## Limites connues

- Les données sont liées à un navigateur sur un appareil : télécharger la sauvegarde `.zip` après la fête.
  Restaurer une archive fusionne les livres sans rien écraser.
- L'application Flutter n'a pas d'export : ses livres existants ne peuvent pas être repris automatiquement.
- Un vocal WebM (Firefox, certains Chrome) peut être illisible sur un iPhone ancien après restauration.

Les polices de `public/fonts` sont des versions allégées de `../assets/fonts` (fontTools, axes `SOFT` et `WONK` figés, italiques remplacées par leurs variantes simples `ss01`).

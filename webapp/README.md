# Souffle — application web

Réécriture web (PWA) de l'application Flutter du dossier parent : mobile d'abord, installable, utilisable
hors ligne. Les dédicaces et les voix restent dans le navigateur (IndexedDB) : pas de compte, pas de serveur.

```bash
npm install
npm run dev        # développement
npm run build      # site statique dans dist/
npm test           # tests unitaires
npx playwright install chromium && npm run build && npm run test:e2e
```

`dist/` se dépose sur n'importe quel hébergement statique, à la racine ou dans un sous-dossier.
**Le HTTPS est obligatoire** : les navigateurs refusent le micro sur une adresse non sécurisée (sauf `localhost`).

## Organisation

- `src/lib` — logique sans interface : base (`db`), état (`store`), micro (`recorder`), lecture (`player`),
  sauvegardes (`backup`), PDF (`pdf`), carte souvenir (`poster`), navigation (`router`).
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

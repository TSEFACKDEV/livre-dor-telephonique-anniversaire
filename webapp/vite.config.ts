import react from '@vitejs/plugin-react';
import { VitePWA } from 'vite-plugin-pwa';
import { defineConfig } from 'vitest/config';

export default defineConfig({
  // Chemins relatifs : le site fonctionne à la racine comme dans un sous-dossier.
  base: './',
  plugins: [
    react(),
    VitePWA({
      // « prompt » et non « autoUpdate » : un rechargement automatique pourrait
      // interrompre un enregistrement en cours.
      registerType: 'prompt',
      includeAssets: ['icons/*', 'fonts/*'],
      workbox: { globPatterns: ['**/*.{js,css,html,woff2,ttf,svg,png}'] },
      manifest: {
        id: './',
        name: "Souffle — livre d'or d'anniversaire",
        short_name: 'Souffle',
        description: "Le livre d'or qui se raconte à voix haute.",
        lang: 'fr',
        display: 'standalone',
        start_url: './',
        scope: './',
        background_color: '#1A1038',
        theme_color: '#26164F',
        categories: ['lifestyle', 'social'],
        icons: [
          { src: 'icons/icon-192.png', sizes: '192x192', type: 'image/png' },
          { src: 'icons/icon-512.png', sizes: '512x512', type: 'image/png' },
          { src: 'icons/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
        ],
        shortcuts: [{ name: 'Nouvelle dédicace', url: './#/nouvelle' }],
      },
    }),
  ],
  server: { proxy: { '/api': 'http://localhost:8787' } },
  test: { include: ['tests/**/*.test.ts'], environment: 'node' },
});

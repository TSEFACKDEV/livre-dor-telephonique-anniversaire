import { defineConfig } from '@playwright/test';

const chromium = {
  permissions: ['microphone'],
  launchOptions: { args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--autoplay-policy=user-gesture-required'] },
};

export default defineConfig({
  testDir: 'e2e',
  fullyParallel: true,
  forbidOnly: Boolean(process.env.CI),
  retries: 0,
  // Les tests sont indépendants : on occupe presque tous les cœurs, sans saturer la machine.
  workers: '75%',
  timeout: 40_000,
  reporter: 'list',
  use: { baseURL: 'http://localhost:4173', locale: 'fr-FR', timezoneId: 'Europe/Paris', trace: 'retain-on-failure' },
  webServer: { command: 'npm run preview -- --port 4173 --strictPort', url: 'http://localhost:4173', reuseExistingServer: false },
  projects: [
    { name: 'petit-mobile', use: { ...chromium, viewport: { width: 320, height: 568 }, hasTouch: true, isMobile: true } },
    { name: 'mobile', use: { ...chromium, viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true } },
    { name: 'ordinateur', use: { ...chromium, viewport: { width: 1440, height: 900 } } },
  ],
});

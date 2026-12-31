import { readFileSync } from 'node:fs';
import { expect, test, type Page } from '@playwright/test';

const errors: string[] = [];
test.beforeEach(({ page }) => {
  errors.length = 0;
  page.on('pageerror', (e) => errors.push(e.message));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });
});
test.afterEach(() => expect(errors).toEqual([]));

async function demo(page: Page) {
  await page.goto('/');
  await page.getByRole('button', { name: "Découvrir avec un livre d'exemple" }).click();
  await expect(page.getByRole('heading', { name: 'Léa' })).toBeVisible();
}
const tab = (page: Page, name: string) => page.getByRole('navigation').getByRole('link', { name }).click();

async function noOverflow(page: Page) {
  const extra = await page.evaluate(() => document.documentElement.scrollWidth - document.documentElement.clientWidth);
  expect(extra, `débordement horizontal sur ${page.url()}`).toBeLessThanOrEqual(0);
}

async function touchTargets(page: Page) {
  const small = await page.evaluate(() => [...document.querySelectorAll<HTMLElement>('button, a, .choice label')]
    .filter((e) => e.checkVisibility() && !e.closest('.toast-host'))
    .map((e) => ({ e, r: e.getBoundingClientRect() }))
    .filter(({ r }) => r.width > 0 && (r.width < 43.5 || r.height < 43.5))
    .map(({ e, r }) => `${e.getAttribute('aria-label') ?? e.textContent} ${Math.round(r.width)}x${Math.round(r.height)}`));
  expect(small, `cibles trop petites sur ${page.url()}`).toEqual([]);
}

test('crée un livre, refuse un âge absurde, survit au rechargement', async ({ page }) => {
  await page.goto('/');
  await noOverflow(page);
  await touchTargets(page);
  // Régressions vues à l'œil : libellés crème sur crème, décor caché par le fond.
  await expect(page.getByText('La star du jour')).toHaveCSS('color', 'rgb(93, 76, 119)');
  await expect(page.locator('body')).toHaveCSS('background-color', 'rgba(0, 0, 0, 0)');
  const open = page.getByRole('button', { name: "Ouvrir le livre d'or" });
  await expect(open).toBeDisabled();
  await page.getByLabel('La star du jour').fill('Nina');
  await page.getByLabel('Âge').fill('200');
  await expect(open).toBeDisabled();
  await page.getByLabel('Âge').fill('12');
  await page.getByRole('radio', { name: 'Ambiance Jardin secret' }).check();
  await open.click();
  await expect(page.getByRole('heading', { name: 'Nina' })).toBeVisible();
  await page.reload();
  await expect(page.getByRole('heading', { name: 'Nina' })).toBeVisible();
  await expect(page.getByText("Le livre d'or est encore vierge")).toBeVisible();
  expect(await page.evaluate(() => document.documentElement.style.getPropertyValue('--bgTop'))).toBe('#173F35');
});

test('aucun écran ne déborde et les cibles tactiles font 44 px', async ({ page }) => {
  await demo(page);
  for (const name of ['Fête', 'Le mur', 'Souvenirs', 'Réglages']) {
    await tab(page, name);
    await page.waitForTimeout(350);
    await noOverflow(page);
    await touchTargets(page);
  }
  for (const route of ['nouvelle', 'soiree']) {
    await page.goto(`/#/${route}`);
    await page.waitForTimeout(350);
    await noOverflow(page);
    await touchTargets(page);
  }
});

test('petit mot, puis invité suivant', async ({ page }) => {
  await demo(page);
  await page.getByRole('button', { name: 'Faire circuler le téléphone' }).click();
  await page.getByRole('radio', { name: 'Petit mot' }).check();
  const submit = page.getByRole('button', { name: "Déposer dans le livre d'or" });
  await submit.click();
  await expect(page.getByRole('alert')).toContainText('petit mot');
  await page.getByLabel('Un petit mot qui restera').fill('Joyeux trentenaire !');
  await submit.click();
  await expect(page.getByLabel('Ton prénom')).toBeFocused();
  await page.getByLabel('Ton prénom').fill('Tata Jo');
  await submit.click();
  await expect(page.getByRole('heading', { name: 'Tata Jo' })).toBeVisible();
  await page.getByRole('button', { name: 'Au suivant !' }).click();
  await expect(page.getByLabel('Ton prénom')).toHaveValue('');
  await page.getByRole('button', { name: 'Fermer' }).click();
  await tab(page, 'Le mur');
  await expect(page.getByRole('article', { name: 'Dédicace de Tata Jo' })).toBeVisible();
});

test('vocal : pause, réécoute, dépôt, lecture, avance rapide', async ({ page }) => {
  await demo(page);
  await page.goto('/#/nouvelle');
  await page.getByRole('button', { name: "Commencer l'enregistrement" }).click();
  await page.waitForTimeout(1800);
  await page.getByRole('button', { name: 'Mettre en pause' }).click();
  const frozen = await page.locator('.chrono strong').textContent();
  await page.waitForTimeout(1200);
  await expect(page.locator('.chrono strong')).toHaveText(frozen ?? '');
  await page.getByRole('button', { name: 'Reprendre' }).click();
  await page.waitForTimeout(2200);
  await page.getByRole('button', { name: "Terminer l'enregistrement" }).click();
  await expect(page.getByText('Ton vocal est prêt !')).toBeVisible();
  await page.getByRole('button', { name: 'Réécouter mon vocal' }).click();
  await expect(page.getByRole('button', { name: 'Mettre en pause la réécoute' })).toBeVisible();
  await page.getByLabel('Une légende ?').fill('Ma chanson');
  await page.getByLabel('Ton prénom').fill('Marc');
  await page.getByRole('button', { name: "Déposer dans le livre d'or" }).click();
  await page.getByRole('button', { name: 'Voir le mur' }).click();

  const card = page.getByRole('article', { name: 'Dédicace de Marc' });
  await expect(card).toContainText('Ma chanson');
  const peaks = await page.evaluate(() => new Promise<number[]>((resolve) => {
    const r = indexedDB.open('souffle');
    r.onsuccess = () => {
      const q = r.result.transaction('messages').objectStore('messages').getAll();
      q.onsuccess = () => resolve(q.result.find((m: { voice: unknown }) => m.voice).voice.peaks);
    };
  }));
  // Le faux micro émet des bips : l'onde stockée doit alterner crêtes et silences.
  expect(Math.max(...peaks)).toBeGreaterThan(0.6);
  expect(Math.min(...peaks)).toBeLessThan(0.4);

  await card.getByRole('button', { name: 'Écouter le vocal de Marc' }).click();
  await expect(card.getByRole('button', { name: 'Mettre en pause le vocal de Marc' })).toBeVisible();
  const seek = card.getByRole('slider');
  await expect.poll(async () => Number(await seek.inputValue())).toBeGreaterThan(200);
  await seek.fill('2500');
  expect(Number(await seek.inputValue())).toBeGreaterThanOrEqual(2400);
  await expect(card.getByRole('button', { name: 'Écouter le vocal de Marc' })).toBeVisible({ timeout: 6000 });
});

test("ne perd pas un brouillon sur un retour malheureux", async ({ page }) => {
  await demo(page);
  await page.getByRole('button', { name: 'Faire circuler le téléphone' }).click();
  await page.getByRole('radio', { name: 'Petit mot' }).check();
  await page.getByLabel('Un petit mot qui restera').fill('Brouillon précieux');
  await page.goBack();
  await page.getByRole('button', { name: 'Continuer' }).click();
  await expect(page.getByLabel('Un petit mot qui restera')).toHaveValue('Brouillon précieux');
  await page.getByRole('button', { name: 'Fermer' }).click();
  await page.getByRole('button', { name: 'Abandonner' }).click();
  await expect(page.getByRole('heading', { name: 'Léa' })).toBeVisible();
});

test('mur : filtre, recherche, modification, suppression annulable', async ({ page }) => {
  await demo(page);
  await tab(page, 'Le mur');
  await expect(page.getByRole('article')).toHaveCount(6);
  await page.getByRole('radio', { name: /Coups de cœur/ }).check();
  await expect(page.getByRole('article')).toHaveCount(3);
  await page.getByRole('radio', { name: /Toutes/ }).check();
  await page.getByLabel('Chercher une dédicace').fill('ines');
  await expect(page.getByRole('article')).toHaveCount(1);
  await page.getByLabel('Chercher une dédicace').fill('');
  await page.getByRole('button', { name: 'Options de la dédicace de Thomas' }).click();
  await page.getByRole('button', { name: 'Modifier' }).click();
  await page.getByLabel('Ton prénom').fill('Tom');
  await page.getByRole('button', { name: 'Enregistrer' }).click();
  await page.getByRole('button', { name: 'Options de la dédicace de Tom' }).click();
  await page.getByRole('button', { name: 'Supprimer la dédicace' }).click();
  await expect(page.getByRole('article')).toHaveCount(5);
  await page.getByRole('button', { name: 'Annuler' }).click();
  await expect(page.getByRole('article')).toHaveCount(6);
});

test('exports : carte, PDF, sauvegarde puis restauration', async ({ page }) => {
  await demo(page);
  await tab(page, 'Souvenirs');
  const save = async (button: string) => {
    await page.getByRole('button', { name: button }).click();
    const waiting = page.waitForEvent('download');
    await page.getByRole('button', { name: 'Télécharger', exact: true }).click();
    const file = await waiting;
    const path = await file.path();
    await page.getByRole('button', { name: 'Fermer' }).click({ timeout: 800 }).catch(() => {});
    return { name: file.suggestedFilename(), path, bytes: readFileSync(path) };
  };
  const card = await save('Partager la carte');
  expect(card.name).toBe('carte-souvenir-lea.png');
  expect(card.bytes.readUInt32BE(16)).toBe(1080);
  const pdf = await save('Exporter en PDF');
  expect(pdf.bytes.subarray(0, 5).toString()).toBe('%PDF-');
  const zip = await save('Tout télécharger (.zip)');

  await tab(page, 'Réglages');
  await page.getByRole('button', { name: "Supprimer ce livre d'or" }).click();
  await page.getByRole('button', { name: 'Supprimer le livre', exact: true }).click();
  const chooser = page.waitForEvent('filechooser');
  await page.getByRole('button', { name: 'Restaurer une sauvegarde' }).click();
  await (await chooser).setFiles(zip.path);
  await expect(page.getByText('6 dédicaces ajoutées')).toBeVisible();
});

test("réglages : annuler rend l'ambiance d'origine, comptes par livre exacts", async ({ page }) => {
  await demo(page);
  const top = () => page.evaluate(() => document.documentElement.style.getPropertyValue('--bgTop'));
  await tab(page, 'Réglages');
  await page.getByRole('button', { name: "Modifier l'événement" }).click();
  await page.getByRole('dialog').getByRole('radio', { name: 'Ambiance Nuit bleue' }).check();
  expect(await top()).toBe('#1B3877');
  await page.getByRole('button', { name: 'Fermer' }).click();
  expect(await top()).toBe('#26164F');
  await page.getByRole('button', { name: "Créer un nouveau livre d'or" }).click();
  await page.getByLabel('La star du jour').fill('Papa');
  await page.getByRole('button', { name: "Ouvrir ce livre d'or" }).click();
  await expect(page.getByRole('heading', { name: 'Papa' })).toBeVisible();
  await tab(page, 'Réglages');
  await expect(page.getByRole('button', { name: /Léa.*6 dédicaces/ })).toBeVisible();
  await page.getByRole('button', { name: /Léa.*6 dédicaces/ }).click();
  await expect(page.getByRole('heading', { name: 'Léa' })).toBeVisible();
});

test('mode soirée : navigation, pause, nouveaux mots en direct', async ({ page, context }) => {
  await demo(page);
  await page.getByRole('button', { name: 'Lancer le mode soirée' }).click();
  await expect(page.getByText('1 / 6')).toBeVisible();
  await page.keyboard.press('ArrowRight');
  await expect(page.getByText('2 / 6')).toBeVisible();
  await expect(page.locator('.slide')).toContainText('Thomas');
  await page.getByRole('button', { name: 'Mettre le défilement en pause' }).click();
  await expect(page.getByText('Défilement en pause')).toBeVisible();
  const phone = await context.newPage();
  await phone.goto('/#/nouvelle');
  await phone.getByRole('radio', { name: 'Petit mot' }).check();
  await phone.getByLabel('Un petit mot qui restera').fill('Depuis un autre onglet');
  await phone.getByLabel('Ton prénom').fill('Zoé');
  await phone.getByRole('button', { name: "Déposer dans le livre d'or" }).click();
  // Le nouveau mot s'ajoute sans remplacer celui affiché.
  await expect(page.getByText('3 / 7')).toBeVisible();
  await expect(page.locator('.slide')).toContainText('Thomas');
  await page.getByRole('button', { name: 'Quitter le mode soirée' }).click();
  await expect(page.getByRole('heading', { name: 'Léa' })).toBeVisible();
});

test('fonctionne hors ligne, PDF compris', async ({ page, context }) => {
  await demo(page);
  await page.evaluate(() => navigator.serviceWorker.ready);
  await page.reload();
  await page.waitForFunction(() => navigator.serviceWorker.controller !== null);
  await context.setOffline(true);
  await page.reload();
  await expect(page.getByRole('heading', { name: 'Léa' })).toBeVisible();
  await tab(page, 'Souvenirs');
  await page.getByRole('button', { name: 'Exporter en PDF' }).click();
  await expect(page.getByRole('heading', { name: 'Ton PDF est prêt' })).toBeVisible();
});

test("un invité dépose depuis son téléphone, l'hôte reçoit, puis ferme", async ({ page, browser }, info) => {
  await demo(page);
  await page.getByRole('button', { name: 'Inviter avec un QR code' }).click();
  await page.getByRole('button', { name: 'Créer le QR code' }).click();
  await expect(page.getByRole('img', { name: 'QR code du livre' })).toBeVisible();
  await noOverflow(page);
  await touchTargets(page);
  await page.screenshot({ path: info.outputPath('qr.png') });
  const url = await page.locator('.invite-link').getAttribute('href');

  const phone = await browser.newContext({ viewport: { width: 360, height: 700 }, isMobile: true, hasTouch: true, permissions: ['microphone'] });
  const guest = await phone.newPage();
  guest.on('pageerror', (e) => errors.push(e.message));
  await guest.goto(url ?? '');
  await expect(guest.getByRole('heading', { name: 'Pour Léa' })).toBeVisible();
  await expect(guest.getByRole('navigation')).toHaveCount(0);
  await noOverflow(guest);
  await touchTargets(guest);
  await guest.screenshot({ path: info.outputPath('invite.png') });

  // Réseau coupé pendant l'envoi : la dédicace reste, le second essai passe.
  await guest.getByRole('radio', { name: 'Petit mot' }).check();
  await guest.getByRole('textbox').first().fill('Bisous de Lyon');
  await guest.getByLabel('Ton prénom').fill('Zoé');
  const submit = guest.getByRole('button', { name: "Déposer dans le livre d'or" });
  await phone.setOffline(true);
  await submit.click();
  await expect(guest.getByText('Ta dédicace est toujours là')).toBeVisible();
  await phone.setOffline(false);
  await submit.click();
  await guest.getByRole('button', { name: 'Laisser une autre dédicace' }).click();
  await guest.getByRole('button', { name: "Commencer l'enregistrement" }).click();
  await guest.waitForTimeout(1500);
  await guest.getByRole('button', { name: "Terminer l'enregistrement" }).click();
  await guest.getByLabel('Ton prénom').fill('Yanis');
  await submit.click();
  await expect(guest.getByRole('button', { name: 'Laisser une autre dédicace' })).toBeVisible();

  await page.getByRole('button', { name: 'Fermer', exact: true }).click();
  await tab(page, 'Le mur');
  await expect(page.locator('.card', { hasText: 'Bisous de Lyon' })).toHaveCount(1, { timeout: 20_000 });
  const voice = page.locator('.card', { hasText: 'Yanis' });
  await expect(voice).toHaveCount(1, { timeout: 20_000 });
  await voice.getByRole('button', { name: /couter/ }).click();
  await expect(voice.getByRole('button', { name: /pause/i })).toBeVisible();

  await tab(page, 'Fête');
  await page.getByRole('button', { name: 'Inviter avec un QR code' }).click();
  await page.getByRole('button', { name: 'Fermer les dépôts à distance' }).click();
  await page.getByRole('button', { name: 'Fermer les dépôts', exact: true }).click();
  await expect(page.getByRole('button', { name: 'Créer le QR code' })).toBeVisible();
  await guest.reload();
  await expect(guest.getByText("Ce livre d'or est refermé")).toBeVisible();
  await phone.close();
});

test("le lien d'hôte relie un appareil à un livre préparé d'avance", async ({ page, request }) => {
  const info = { name: 'la star du jour', age: null, date: '2026-12-31', themeId: 'confetti', hostMessage: '' };
  const { code, key } = await (await request.post('/api/books', { data: info })).json();
  const meta = JSON.stringify({ id: 'b'.repeat(24), author: 'Zoé', text: 'Premier mot', emoji: '🎉', paperIndex: 0, voice: null });
  expect((await request.post(`/api/books/${code}/messages`, { multipart: { meta } })).status()).toBe(201);
  await page.goto(`/#/h/${code}.${key}`);
  await noOverflow(page);
  await page.getByRole('button', { name: "Oui, c'est cet appareil" }).click();
  await expect(page.getByRole('heading', { name: 'Réglages' })).toBeVisible();
  expect(page.url()).not.toContain(key);
  // Le prénom complété ensuite arrive chez les invités, sans changer le QR code.
  await page.getByRole('button', { name: "Modifier l'événement" }).click();
  await page.getByRole('textbox', { name: 'La star du jour' }).fill('Nina');
  await page.getByRole('button', { name: 'Enregistrer les modifications' }).click();
  await expect.poll(async () => (await (await request.get(`/api/books/${code}`)).json()).name, { timeout: 20_000 }).toBe('Nina');
  await tab(page, 'Le mur');
  await expect(page.locator('.card', { hasText: 'Premier mot' })).toHaveCount(1, { timeout: 20_000 });
});

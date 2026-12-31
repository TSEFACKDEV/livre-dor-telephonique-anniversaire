import { createServer, type Server } from 'node:http';
import type { AddressInfo } from 'node:net';
import { afterEach, beforeEach, expect, it } from 'vitest';
import { createApi } from '../server/api';

const DAY = 86_400_000;
const info = { name: 'Léa', age: 30, date: '2026-12-31', themeId: 'jardin', hostMessage: 'Bienvenue' };
const meta = (over: object = {}) => ({ id: 'a'.repeat(24), author: 'Marc', text: 'Bravo', emoji: '🎉', paperIndex: 1, voice: null, ...over });

let api: ReturnType<typeof createApi>;
let server: Server;
let base: string;
let clock: number;

async function start(maxBytes = 1e9) {
  clock = Date.now();
  api = createApi({ dbPath: ':memory:', maxBytes, trustProxy: true, now: () => clock });
  server = createServer((req, res) => void api.handle(req, res));
  await new Promise<void>((r) => server.listen(0, '127.0.0.1', r));
  base = `http://127.0.0.1:${(server.address() as AddressInfo).port}/api/books`;
}
async function stop() {
  server.closeAllConnections();
  await new Promise((r) => server.close(r));
  api.close();
}
beforeEach(() => start());
afterEach(stop);

const create = async (body: object = info) => fetch(base, { method: 'POST', body: JSON.stringify(body) });
const book = async () => (await (await create()).json()) as { code: string; key: string };
const auth = (key: string) => ({ authorization: `Bearer ${key}` });
function post(code: string, m: object, audio?: Uint8Array<ArrayBuffer>) {
  const form = new FormData();
  form.set('meta', JSON.stringify(m));
  if (audio) form.set('audio', new Blob([audio]), 'vocal');
  return fetch(`${base}/${code}/messages`, { method: 'POST', body: form });
}

it("un vocal va de l'invité à l'hôte, puis disparaît du serveur", async () => {
  const { code, key } = await book();
  expect(await (await fetch(`${base}/${code}`)).json()).toEqual(info);
  const sound = new Uint8Array([0, 255, 13, 10, 45, 45, 7]);
  const voice = { mime: 'audio/webm;codecs=opus', durationMs: 1200, peaks: [0.1, 1] };
  expect((await post(code, meta({ text: '', voice }), sound)).status).toBe(201);
  // Un nouvel essai après une réponse perdue ne crée pas de doublon.
  expect((await post(code, meta({ text: '', voice }), sound)).status).toBe(201);
  const list = (await (await fetch(`${base}/${code}/messages`, { headers: auth(key) })).json()) as Array<{ id: string }>;
  expect(list).toHaveLength(1);
  expect(list[0]).toMatchObject({ author: 'Marc', voice });
  const url = `${base}/${code}/messages/${list[0]?.id}`;
  expect(new Uint8Array(await (await fetch(`${url}/audio`, { headers: auth(key) })).arrayBuffer())).toEqual(sound);
  expect((await fetch(url, { method: 'DELETE', headers: auth(key) })).status).toBe(204);
  expect(await (await fetch(`${base}/${code}/messages`, { headers: auth(key) })).json()).toEqual([]);
});

it("un invité ne peut ni lire, ni modifier, ni fermer le livre", async () => {
  const { code } = await book();
  const other = await book();
  for (const headers of [{}, auth(''), auth('x'), auth(other.key)] as Array<Record<string, string>>) {
    expect((await fetch(`${base}/${code}/messages`, { headers })).status).toBe(401);
    expect((await fetch(`${base}/${code}/messages/x/audio`, { headers })).status).toBe(401);
    expect((await fetch(`${base}/${code}`, { method: 'DELETE', headers })).status).toBe(401);
    expect((await fetch(`${base}/${code}`, { method: 'PUT', headers, body: JSON.stringify(info) })).status).toBe(401);
  }
});

it('refuse les envois mal formés', async () => {
  const { code } = await book();
  const bad = [{ id: '../x' }, { author: ' ' }, { author: 'x'.repeat(25) }, { text: '' }, { text: 'x'.repeat(501) }, { paperIndex: 9 }, { emoji: 4 }];
  for (const over of bad) expect((await post(code, meta(over))).status, JSON.stringify(over)).toBe(400);
  const html = { mime: 'text/html', durationMs: 1, peaks: [] };
  expect((await post(code, meta({ voice: html }), new Uint8Array([1]))).status).toBe(400);
  for (const over of [{ themeId: 'x' }, { date: 'demain' }, { age: 0 }, { name: '' }]) expect((await create({ ...info, ...over })).status).toBe(400);
  expect((await fetch(`${base}/${code}/messages`, { method: 'POST', body: 'x' })).status).toBe(415);
  expect((await post(code, meta(), new Uint8Array(26 * 1024 * 1024)).catch(() => ({ status: 413 }))).status).toBe(413);
});

it('ferme, expire et respecte le plafond de stockage', async () => {
  const a = await book();
  expect((await fetch(`${base}/${a.code}`, { method: 'DELETE', headers: auth(a.key) })).status).toBe(204);
  expect((await post(a.code, meta())).status).toBe(404);
  const b = await book();
  clock += 91 * DAY;
  expect((await fetch(`${base}/${b.code}`)).status).toBe(404);
  await stop();
  await start(200);
  const c = await book();
  expect((await post(c.code, meta({ text: 'x'.repeat(300) }))).status).toBe(507);
});

it("limite les créations par adresse, sans croire l'en-tête envoyé par le visiteur", async () => {
  const from = (ip: string) => fetch(base, { method: 'POST', body: JSON.stringify(info), headers: { 'x-forwarded-for': ip } });
  for (let i = 0; i < 20; i++) expect((await from(`10.0.0.${i}, 1.1.1.1`)).status).toBe(201);
  expect((await from('10.9.9.9, 1.1.1.1')).status).toBe(429);
  expect((await from('2.2.2.2')).status).toBe(201);
});

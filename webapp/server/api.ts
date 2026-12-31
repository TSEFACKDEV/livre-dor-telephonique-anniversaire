import { createHash, randomBytes, timingSafeEqual } from 'node:crypto';
import type { IncomingMessage, ServerResponse } from 'node:http';
import { DatabaseSync } from 'node:sqlite';
import { THEMES } from '../src/lib/themes.ts';
import { LIMITS } from '../src/lib/types.ts';

/**
 * Boîte aux lettres des invités. Le serveur ne garde une dédicace que le temps
 * que l'appareil de l'hôte la récupère, puis l'efface.
 */

const DAY = 86_400_000;
const BOOK_TTL = 90 * DAY;
const MAX_PENDING = 500;
const MAX_UPLOADS = 24;
const ALPHABET = 'abcdefghjkmnpqrstuvwxyz23456789';

export interface ApiOptions {
  dbPath: string;
  /** Plafond total des dédicaces en attente, en octets. */
  maxBytes?: number;
  /** Lire l'adresse du visiteur dans X-Forwarded-For (derrière un proxy). */
  trustProxy?: boolean;
  now?: () => number;
}

class HttpError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

const hash = (s: string) => createHash('sha256').update(s).digest();
const code = () => Array.from(randomBytes(12), (b) => ALPHABET[b % ALPHABET.length]).join('');

const isObject = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
function text(v: unknown, max: number, required = false): string {
  if (typeof v !== 'string' || v.length > max || (required && v.trim() === '')) throw new HttpError(400, 'Champ invalide');
  return v.trim();
}
function integer(v: unknown, min: number, max: number): number {
  if (typeof v !== 'number' || !Number.isInteger(v) || v < min || v > max) throw new HttpError(400, 'Nombre invalide');
  return v;
}
function parse(raw: string): Record<string, unknown> {
  try {
    const v: unknown = JSON.parse(raw);
    if (isObject(v)) return v;
  } catch { /* même réponse que pour un JSON d'un autre type */ }
  throw new HttpError(400, 'JSON invalide');
}

function bookInfo(raw: string): string {
  const v = parse(raw);
  if (!THEMES.some((t) => t.id === v.themeId)) throw new HttpError(400, 'Ambiance inconnue');
  const date = text(v.date, 10, true);
  if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) throw new HttpError(400, 'Date invalide');
  return JSON.stringify({
    name: text(v.name, LIMITS.name, true),
    age: v.age === null ? null : integer(v.age, 1, LIMITS.maxAge),
    date, themeId: v.themeId, hostMessage: text(v.hostMessage, LIMITS.hostMessage),
  });
}

function dedication(raw: string, hasAudio: boolean): { id: string; meta: string } {
  const v = parse(raw);
  const id = text(v.id, 24, true);
  if (!/^[0-9a-f]{24}$/.test(id)) throw new HttpError(400, 'Identifiant invalide');
  const words = text(v.text, LIMITS.text);
  let voice = null;
  if (hasAudio) {
    if (!isObject(v.voice) || !Array.isArray(v.voice.peaks) || v.voice.peaks.length > 96) throw new HttpError(400, 'Vocal invalide');
    const mime = text(v.voice.mime, 80, true);
    if (!/^audio\/[\w.+-]+(;\s*codecs=[\w.,"-]+)?$/.test(mime)) throw new HttpError(400, 'Format audio invalide');
    voice = {
      mime,
      durationMs: integer(v.voice.durationMs, 0, LIMITS.importMs),
      peaks: v.voice.peaks.map((p: unknown) => (typeof p === 'number' && p >= 0 && p <= 1 ? p : 0)),
    };
  } else if (!words) throw new HttpError(400, 'Dédicace vide');
  return {
    id,
    meta: JSON.stringify({ author: text(v.author, LIMITS.author, true), text: words, emoji: text(v.emoji, 16, true), paperIndex: integer(v.paperIndex, 0, 4), voice }),
  };
}

async function readBody(req: IncomingMessage, max: number): Promise<Buffer<ArrayBuffer>> {
  if (Number(req.headers['content-length'] ?? 0) > max) throw new HttpError(413, 'Envoi trop volumineux');
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of req as AsyncIterable<Buffer>) {
    size += chunk.length;
    if (size > max) throw new HttpError(413, 'Envoi trop volumineux');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}

export function createApi({ dbPath, maxBytes = 5e9, trustProxy = false, now = Date.now }: ApiOptions) {
  const db = new DatabaseSync(dbPath);
  db.exec(`
    PRAGMA journal_mode = WAL; PRAGMA foreign_keys = ON; PRAGMA secure_delete = ON; PRAGMA busy_timeout = 4000;
    CREATE TABLE IF NOT EXISTS books (code TEXT PRIMARY KEY, key BLOB NOT NULL, info TEXT NOT NULL, created INTEGER NOT NULL) STRICT;
    CREATE TABLE IF NOT EXISTS messages (
      seq INTEGER PRIMARY KEY, book TEXT NOT NULL REFERENCES books(code) ON DELETE CASCADE, id TEXT NOT NULL,
      meta TEXT NOT NULL, audio BLOB, bytes INTEGER NOT NULL, created INTEGER NOT NULL, UNIQUE (book, id)) STRICT;
  `);
  const q = {
    addBook: db.prepare('INSERT INTO books VALUES (?, ?, ?, ?)'),
    book: db.prepare('SELECT key, info FROM books WHERE code = ? AND created > ?'),
    setInfo: db.prepare('UPDATE books SET info = ? WHERE code = ?'),
    dropBook: db.prepare('DELETE FROM books WHERE code = ?'),
    purge: db.prepare('DELETE FROM books WHERE created <= ?'),
    add: db.prepare('INSERT OR IGNORE INTO messages (book, id, meta, audio, bytes, created) VALUES (?, ?, ?, ?, ?, ?)'),
    list: db.prepare('SELECT id, meta, created FROM messages WHERE book = ? ORDER BY seq LIMIT 30'),
    count: db.prepare('SELECT COUNT(*) AS n FROM messages WHERE book = ?'),
    bytes: db.prepare('SELECT COALESCE(SUM(bytes), 0) AS n FROM messages'),
    audio: db.prepare('SELECT audio FROM messages WHERE book = ? AND id = ?'),
    drop: db.prepare('DELETE FROM messages WHERE book = ? AND id = ?'),
  };
  const hits = new Map<string, { n: number; until: number }>();
  let uploads = 0;

  const purge = () => {
    q.purge.run(now() - BOOK_TTL);
    for (const [k, h] of hits) if (h.until < now()) hits.delete(k);
  };
  purge();
  const timer = setInterval(purge, 3_600_000);
  timer.unref();

  function limit(req: IncomingMessage, bucket: string, max: number, windowMs: number): void {
    // Seule la dernière adresse est écrite par notre proxy ; le reste est falsifiable.
    const forwarded = trustProxy ? String(req.headers['x-forwarded-for'] ?? '').split(',').pop()?.trim() : '';
    const key = `${bucket}|${forwarded || req.socket.remoteAddress}`;
    const h = hits.get(key);
    if (!h || h.until < now()) hits.set(key, { n: 1, until: now() + windowMs });
    else if (++h.n > max) throw new HttpError(429, 'Trop de demandes, réessaie dans quelques minutes');
  }

  async function route(req: IncomingMessage, res: ServerResponse): Promise<void> {
    const json = (status: number, body?: unknown) => {
      res.writeHead(status, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
      res.end(body === undefined ? undefined : JSON.stringify(body));
    };
    const parts = new URL(req.url ?? '/', 'http://x').pathname.split('/').slice(2);
    const [root, bookCode = '', section, id = '', leaf] = parts;
    const is = (method: string, length: number) => req.method === method && parts.length === length;

    if (root === 'health' && is('GET', 1)) {
      q.bytes.get();
      return json(200, { ok: true });
    }
    if (root !== 'books') throw new HttpError(404, 'Introuvable');
    if (is('POST', 1)) {
      limit(req, 'create', 20, 3_600_000);
      const info = bookInfo((await readBody(req, 8192)).toString());
      const created = { code: code(), key: randomBytes(32).toString('base64url') };
      q.addBook.run(created.code, hash(created.key), info, now());
      return json(201, created);
    }

    const book = q.book.get(bookCode, now() - BOOK_TTL) as { key: Uint8Array; info: string } | undefined;
    if (!book) {
      limit(req, 'miss', 60, 600_000);
      throw new HttpError(404, "Ce livre d'or n'accepte plus de dédicaces");
    }
    if (is('GET', 2)) return json(200, JSON.parse(book.info));

    if (section === 'messages' && is('POST', 3)) {
      // Large : tous les invités d'une fête partagent souvent la même adresse.
      limit(req, 'post', 200, 600_000);
      if ((q.count.get(bookCode) as { n: number }).n >= MAX_PENDING) throw new HttpError(507, 'La boîte de ce livre est pleine');
      if (uploads >= MAX_UPLOADS) throw new HttpError(503, 'Beaucoup de monde en même temps, réessaie dans un instant');
      uploads++;
      try {
        const type = req.headers['content-type'] ?? '';
        if (!type.startsWith('multipart/form-data')) throw new HttpError(415, 'Format attendu : formulaire');
        const body = await readBody(req, LIMITS.importBytes + 20_000);
        const form = await new Response(body, { headers: { 'content-type': type } }).formData().catch(() => {
          throw new HttpError(400, 'Formulaire invalide');
        });
        const meta = form.get('meta');
        const file = form.get('audio');
        const audio = file && typeof file !== 'string' ? new Uint8Array(await file.arrayBuffer()) : null;
        if (typeof meta !== 'string' || audio?.length === 0) throw new HttpError(400, 'Formulaire incomplet');
        const m = dedication(meta, audio !== null);
        const bytes = m.meta.length + (audio?.length ?? 0);
        if ((q.bytes.get() as { n: number }).n + bytes > maxBytes) throw new HttpError(507, 'Le serveur est plein, réessaie plus tard');
        q.add.run(bookCode, m.id, m.meta, audio, bytes, now());
        return json(201, { ok: true });
      } finally {
        uploads--;
      }
    }

    // Tout ce qui suit est réservé à l'appareil de l'hôte.
    const given = hash(/^Bearer (.+)$/.exec(req.headers.authorization ?? '')?.[1] ?? '');
    if (!timingSafeEqual(given, book.key)) throw new HttpError(401, 'Accès refusé');
    if (is('PUT', 2)) {
      q.setInfo.run(bookInfo((await readBody(req, 8192)).toString()), bookCode);
      return json(204);
    }
    if (is('DELETE', 2)) {
      q.dropBook.run(bookCode);
      return json(204);
    }
    if (section === 'messages' && is('GET', 3)) {
      const rows = q.list.all(bookCode) as Array<{ id: string; meta: string; created: number }>;
      return json(200, rows.map((r) => ({ ...JSON.parse(r.meta), id: r.id, createdAt: r.created })));
    }
    if (section === 'messages' && leaf === 'audio' && is('GET', 5)) {
      const row = q.audio.get(bookCode, id) as { audio: Uint8Array | null } | undefined;
      if (!row?.audio) throw new HttpError(404, 'Son introuvable');
      res.writeHead(200, { 'content-type': 'application/octet-stream', 'content-length': row.audio.length, 'cache-control': 'no-store' });
      res.end(row.audio);
      return;
    }
    if (section === 'messages' && is('DELETE', 4)) {
      q.drop.run(bookCode, id);
      return json(204);
    }
    throw new HttpError(405, 'Action inconnue');
  }

  return {
    async handle(req: IncomingMessage, res: ServerResponse): Promise<void> {
      try {
        await route(req, res);
      } catch (e) {
        const known = e instanceof HttpError;
        if (!known) console.error(e);
        if (res.headersSent) return void res.destroy();
        // Le reste d'un envoi refusé n'est pas lu : on ferme la connexion.
        if (!req.complete) res.setHeader('connection', 'close');
        res.writeHead(known ? e.status : 500, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
        res.end(JSON.stringify({ error: known ? e.message : 'Erreur du serveur' }));
      }
    },
    close() {
      clearInterval(timer);
      db.close();
    },
  };
}

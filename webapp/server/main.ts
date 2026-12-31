import { mkdirSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import { dirname, extname, join, normalize, resolve } from 'node:path';
import { createApi } from './api.ts';

const env = process.env;
const root = resolve(import.meta.dirname, '../dist');
const dbPath = resolve(env.DATA_FILE ?? './data/souffle.db');
mkdirSync(dirname(dbPath), { recursive: true });
const api = createApi({ dbPath, trustProxy: env.TRUST_PROXY === '1', maxBytes: Number(env.MAX_BYTES ?? 5e9) });

const TYPES: Record<string, string> = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.woff2': 'font/woff2', '.ttf': 'font/ttf', '.webmanifest': 'application/manifest+json',
};

const server = createServer(async (req, res) => {
  res.setHeader('x-content-type-options', 'nosniff');
  res.setHeader('referrer-policy', 'no-referrer');
  res.setHeader('permissions-policy', 'microphone=(self), camera=(), geolocation=()');
  res.setHeader('content-security-policy', "default-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' blob: data:; media-src blob: data:; object-src 'none'; base-uri 'none'; form-action 'self'; frame-ancestors 'none'");
  let path: string;
  try {
    path = decodeURIComponent(new URL(req.url ?? '/', 'http://x').pathname);
  } catch {
    return void res.writeHead(400).end();
  }
  if (path.startsWith('/api/')) return api.handle(req, res);
  if (req.method !== 'GET' && req.method !== 'HEAD') return void res.writeHead(405).end();
  const file = join(root, normalize(path === '/' ? '/index.html' : path));
  const type = TYPES[extname(file)];
  if (!file.startsWith(root) || !type) return void res.writeHead(404).end('Introuvable');
  try {
    const body = await readFile(file);
    // Les fichiers de assets/ portent une empreinte : ils ne changent jamais.
    res.writeHead(200, { 'content-type': type, 'content-length': body.length, 'cache-control': path.startsWith('/assets/') ? 'public, max-age=31536000, immutable' : 'no-cache' });
    res.end(req.method === 'HEAD' ? undefined : body);
  } catch {
    res.writeHead(404).end('Introuvable');
  }
});
server.requestTimeout = 180_000;
server.listen(Number(env.PORT ?? 8787), env.HOST ?? '0.0.0.0', () => console.log(`Souffle écoute sur le port ${env.PORT ?? 8787}`));

for (const signal of ['SIGTERM', 'SIGINT'] as const) {
  process.on(signal, () => {
    server.close(() => {
      api.close();
      process.exit(0);
    });
    server.closeIdleConnections();
    setTimeout(() => process.exit(0), 8000).unref();
  });
}

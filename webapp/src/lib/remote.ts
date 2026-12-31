import { createEvent, getState, receive, setRemotes, type RemoteLink } from './store';
import type { BirthdayEvent, EventInput, GuestMessage, MessageInput, StoredAudio } from './types';
import type { VoicePayload } from './store';

/** Dépôt à distance : les invités postent au serveur, cet appareil relève la boîte. */

export class RemoteError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

async function call(path: string, init: RequestInit & { key?: string; ms?: number } = {}): Promise<Response> {
  const { key, ms = 15_000, ...rest } = init;
  let res: Response;
  try {
    res = await fetch(`./api/books${path}`, { ...rest, signal: AbortSignal.timeout(ms), headers: key ? { authorization: `Bearer ${key}` } : {} });
  } catch {
    throw new RemoteError(0, 'Pas de connexion. Vérifie le réseau, puis réessaie.');
  }
  if (res.ok) return res;
  const body = (await res.json().catch(() => ({}))) as { error?: unknown };
  throw new RemoteError(res.status, typeof body.error === 'string' ? body.error : 'Le service de dépôt à distance ne répond pas.');
}

const infoOf = ({ name, age, date, themeId, hostMessage }: EventInput): string => JSON.stringify({ name, age, date, themeId, hostMessage });

export const inviteUrl = (code: string): string => `${window.location.origin}${window.location.pathname}#/i/${code}`;

export async function openInvites(event: BirthdayEvent): Promise<void> {
  const pushed = infoOf(event);
  const { code, key } = (await (await call('', { method: 'POST', body: pushed })).json()) as { code: string; key: string };
  await setRemotes((r) => ({ ...r, [event.id]: { code, key, pushed } }));
}

/** Prend possession d'un livre préparé sur le serveur, grâce à la clé du lien d'hôte. */
export async function claimBook(code: string, key: string): Promise<void> {
  if (Object.values(getState().remotes).some((r) => r.code === code)) return;
  // Vérifie la clé avant de créer quoi que ce soit sur l'appareil.
  await call(`/${code}/messages`, { key });
  const event = await createEvent(await fetchInvite(code));
  await setRemotes((r) => ({ ...r, [event.id]: { code, key, pushed: infoOf(event) } }));
}

const forget = (eventId: string) => setRemotes((r) => Object.fromEntries(Object.entries(r).filter(([id]) => id !== eventId)));

/** Relève une dernière fois la boîte, puis ferme le lien. */
export async function closeInvites(eventId: string): Promise<void> {
  const link = getState().remotes[eventId];
  if (!link) return;
  while ((await collect(eventId, link)).length > 0);
  await call(`/${link.code}`, { method: 'DELETE', key: link.key });
  await forget(eventId);
}

export async function fetchInvite(code: string): Promise<EventInput> {
  return (await (await call(`/${code}`)).json()) as EventInput;
}

export async function sendDedication(code: string, id: string, input: MessageInput, voice?: VoicePayload): Promise<void> {
  const form = new FormData();
  form.set('meta', JSON.stringify({ ...input, id, voice: voice?.info ?? null }));
  if (voice) form.set('audio', voice.blob, 'vocal');
  await call(`/${code}/messages`, { method: 'POST', body: form, ms: 170_000 });
}

async function collect(eventId: string, link: RemoteLink): Promise<GuestMessage[]> {
  const base = `/${link.code}/messages`;
  const list = (await (await call(base, { key: link.key })).json()) as Array<Omit<GuestMessage, 'eventId' | 'favorite'>>;
  const received: GuestMessage[] = [];
  for (const item of list) {
    const message: GuestMessage = { ...item, eventId, favorite: false };
    let audio: StoredAudio | undefined;
    if (item.voice) {
      const res = await call(`${base}/${item.id}/audio`, { key: link.key, ms: 120_000 });
      audio = { messageId: item.id, mime: item.voice.mime, data: await res.arrayBuffer() };
    }
    if (await receive(message, audio)) received.push(message);
    // Effacé du serveur seulement une fois écrit sur cet appareil.
    await call(`${base}/${item.id}`, { method: 'DELETE', key: link.key });
  }
  return received;
}

async function syncAll(onNew: (messages: GuestMessage[]) => void, onExpired: () => void): Promise<void> {
  for (const [eventId, link] of Object.entries(getState().remotes)) {
    try {
      const event = getState().events.find((e) => e.id === eventId);
      if (!event) {
        await call(`/${link.code}`, { method: 'DELETE', key: link.key });
        await forget(eventId);
        continue;
      }
      const info = infoOf(event);
      if (info !== link.pushed) {
        await call(`/${link.code}`, { method: 'PUT', key: link.key, body: info });
        await setRemotes((r) => (r[eventId] ? { ...r, [eventId]: { ...link, pushed: info } } : r));
      }
      const received = await collect(eventId, link);
      if (received.length) onNew(received);
    } catch (e) {
      if (e instanceof RemoteError && e.status === 404) {
        await forget(eventId);
        onExpired();
      } else if (!(e instanceof RemoteError)) console.error(e);
    }
  }
}

/** Relève régulière, tant que l'application est à l'écran. */
export function startSync(onNew: (messages: GuestMessage[]) => void, onExpired: () => void, everyMs = 7000): () => void {
  let running = false;
  const run = async () => {
    if (running || document.hidden || !navigator.onLine || Object.keys(getState().remotes).length === 0) return;
    running = true;
    const work = () => syncAll(onNew, onExpired);
    try {
      // Un seul onglet relève la boîte à la fois.
      await (navigator.locks ? navigator.locks.request('souffle-sync', { ifAvailable: true }, (lock) => (lock ? work() : undefined)) : work());
    } catch (e) {
      console.error(e);
    } finally {
      running = false;
    }
  };
  const timer = setInterval(run, everyMs);
  document.addEventListener('visibilitychange', run);
  window.addEventListener('online', run);
  void run();
  return () => {
    clearInterval(timer);
    document.removeEventListener('visibilitychange', run);
    window.removeEventListener('online', run);
  };
}

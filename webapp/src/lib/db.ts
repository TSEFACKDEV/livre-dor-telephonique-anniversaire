import { openDB, type DBSchema, type IDBPDatabase } from 'idb';
import type { BirthdayEvent, GuestMessage, StoredAudio } from './types';

interface SouffleDB extends DBSchema {
  events: { key: string; value: BirthdayEvent };
  messages: { key: string; value: GuestMessage; indexes: { byEvent: string } };
  audio: { key: string; value: StoredAudio };
  settings: { key: string; value: unknown };
}

let handle: Promise<IDBPDatabase<SouffleDB>> | null = null;

function db(): Promise<IDBPDatabase<SouffleDB>> {
  handle ??= openDB<SouffleDB>('souffle', 1, {
    upgrade(d) {
      d.createObjectStore('events', { keyPath: 'id' });
      d.createObjectStore('messages', { keyPath: 'id' }).createIndex('byEvent', 'eventId');
      d.createObjectStore('audio', { keyPath: 'messageId' });
      d.createObjectStore('settings');
    },
    terminated() {
      handle = null;
    },
  }).catch((e: unknown) => {
    handle = null;
    throw e;
  });
  return handle;
}

export interface Snapshot {
  events: BirthdayEvent[];
  messages: GuestMessage[];
  activeEventId: string | null;
  haptics: boolean;
  remotes: Record<string, RemoteLink>;
}

/** Lien d'un livre avec sa boîte aux lettres ; `key` ne doit jamais quitter l'appareil. */
export interface RemoteLink {
  code: string;
  key: string;
  /** Dernière fiche envoyée au serveur, pour repérer les modifications. */
  pushed: string;
}

export async function loadAll(): Promise<Snapshot> {
  const tx = (await db()).transaction(['events', 'messages', 'settings']);
  const [events, messages, active, haptics, remotes] = await Promise.all([
    tx.objectStore('events').getAll(),
    tx.objectStore('messages').getAll(),
    tx.objectStore('settings').get('activeEventId'),
    tx.objectStore('settings').get('haptics'),
    tx.objectStore('settings').get('remotes'),
  ]);
  return {
    events: events.sort((a, b) => a.createdAt - b.createdAt),
    messages,
    activeEventId: typeof active === 'string' ? active : null,
    haptics: haptics !== false,
    remotes: (remotes ?? {}) as Snapshot['remotes'],
  };
}

export async function setSetting(key: 'activeEventId' | 'haptics' | 'remotes', value: unknown): Promise<void> {
  await (await db()).put('settings', value, key);
}

export async function putEvent(event: BirthdayEvent, activate = false): Promise<void> {
  const tx = (await db()).transaction(['events', 'settings'], 'readwrite');
  void tx.objectStore('events').put(event);
  if (activate) void tx.objectStore('settings').put(event.id, 'activeEventId');
  await tx.done;
}

/** Dédicaces et sons sont écrits ensemble : tout est enregistré, ou rien. */
export async function putBundle(
  events: BirthdayEvent[],
  messages: GuestMessage[],
  audio: StoredAudio[],
): Promise<void> {
  const tx = (await db()).transaction(['events', 'messages', 'audio'], 'readwrite');
  for (const e of events) void tx.objectStore('events').put(e);
  for (const m of messages) void tx.objectStore('messages').put(m);
  for (const a of audio) void tx.objectStore('audio').put(a);
  await tx.done;
}

export async function getAudio(messageId: string): Promise<StoredAudio | undefined> {
  return (await db()).get('audio', messageId);
}

export async function removeMessages(ids: string[], eventId?: string): Promise<void> {
  const tx = (await db()).transaction(['events', 'messages', 'audio'], 'readwrite');
  for (const id of ids) {
    void tx.objectStore('messages').delete(id);
    void tx.objectStore('audio').delete(id);
  }
  if (eventId) void tx.objectStore('events').delete(eventId);
  await tx.done;
}

import { useSyncExternalStore } from 'react';
import type { Bundle } from './backup';
import * as db from './db';
import type { RemoteLink } from './db';
import { toDay } from './format';
import { applyTheme, themeById, type Theme } from './themes';
import type { BirthdayEvent, EventInput, GuestMessage, MessageInput, StoredAudio, VoiceInfo } from './types';

export interface AppState {
  status: 'loading' | 'ready' | 'error';
  events: BirthdayEvent[];
  messages: GuestMessage[];
  activeEventId: string | null;
  haptics: boolean;
  remotes: Record<string, RemoteLink>;
}

export type { RemoteLink };

export interface VoicePayload {
  blob: Blob;
  info: VoiceInfo;
}

let state: AppState = { status: 'loading', events: [], messages: [], activeEventId: null, haptics: true, remotes: {} };
const listeners = new Set<() => void>();
// Synchronise les onglets : le mode soirée projeté voit arriver les nouveaux mots.
const channel = typeof BroadcastChannel === 'undefined' ? null : new BroadcastChannel('souffle');

function set(patch: Partial<AppState>, broadcast = true): void {
  state = { ...state, ...patch };
  for (const l of listeners) l();
  if (broadcast) channel?.postMessage('changed');
}

export const getState = (): AppState => state;

export function useApp(): AppState {
  return useSyncExternalStore((l) => {
    listeners.add(l);
    return () => listeners.delete(l);
  }, getState);
}

export const activeEvent = (s: AppState = state): BirthdayEvent | undefined =>
  s.events.find((e) => e.id === s.activeEventId) ?? s.events[0];

export const activeTheme = (s: AppState = state): Theme => themeById(activeEvent(s)?.themeId);

/** Dédicaces d'un livre, de la plus récente à la plus ancienne. */
export const messagesOf = (s: AppState, eventId: string | undefined): GuestMessage[] =>
  s.messages
    .filter((m) => m.eventId === eventId)
    .sort((a, b) => b.createdAt - a.createdAt || b.id.localeCompare(a.id));

/** Ne masque jamais un échec : une base illisible n'est pas une base vide. */
export async function init(): Promise<void> {
  try {
    set({ ...(await db.loadAll()), status: 'ready' }, false);
  } catch (e) {
    console.error('Souffle : lecture impossible', e);
    set({ status: 'error' }, false);
  }
}

channel?.addEventListener('message', () => {
  if (state.status !== 'ready') return;
  // Chaque onglet garde le livre qu'il affiche.
  db.loadAll().then((snap) => set({ ...snap, activeEventId: state.activeEventId ?? snap.activeEventId }, false), (e: unknown) => console.error(e));
});

export function newId(): string {
  // randomUUID n'existe pas hors HTTPS (test sur le réseau local par exemple).
  const bytes = crypto.getRandomValues(new Uint8Array(12));
  return Array.from(bytes, (b) => b.toString(16).padStart(2, '0')).join('');
}

/** Demande au navigateur de ne pas purger les souvenirs quand l'espace manque. */
export function requestPersistence(): void {
  if (typeof navigator !== 'undefined') void navigator.storage?.persist?.().catch(() => false);
}

// Règle commune : on écrit d'abord en base, puis on met l'écran à jour.
// Si l'écriture échoue, l'erreur remonte et rien n'est annoncé comme sauvé.

const cleanEvent = (input: EventInput): EventInput => ({
  ...input,
  name: input.name.trim(),
  hostMessage: input.hostMessage.trim(),
});

export async function createEvent(input: EventInput): Promise<BirthdayEvent> {
  const event: BirthdayEvent = { ...cleanEvent(input), id: newId(), createdAt: Date.now() };
  await db.putEvent(event, true);
  set({ events: [...state.events, event], activeEventId: event.id });
  requestPersistence();
  return event;
}

export async function updateEvent(id: string, patch: Partial<EventInput>): Promise<void> {
  const current = state.events.find((e) => e.id === id);
  if (!current) return;
  const next = { ...current, ...cleanEvent({ ...current, ...patch }) };
  await db.putEvent(next);
  set({ events: state.events.map((e) => (e.id === id ? next : e)) });
}

export async function switchEvent(id: string): Promise<void> {
  if (!state.events.some((e) => e.id === id)) return;
  await db.setSetting('activeEventId', id);
  // Le choix du livre reste propre à chaque onglet ouvert.
  set({ activeEventId: id }, false);
}

export async function deleteEvent(id: string): Promise<void> {
  const ids = state.messages.filter((m) => m.eventId === id).map((m) => m.id);
  await db.removeMessages(ids, id);
  const events = state.events.filter((e) => e.id !== id);
  set({
    events,
    messages: state.messages.filter((m) => m.eventId !== id),
    activeEventId: state.activeEventId === id ? (events[0]?.id ?? null) : state.activeEventId,
  });
}

const cleanText = (s: string) => s.trim().replace(/\n{3,}/g, '\n\n');

export async function addMessage(input: MessageInput, voice?: VoicePayload): Promise<GuestMessage> {
  const event = activeEvent();
  if (!event) throw new Error("Aucun livre d'or actif");
  const message: GuestMessage = {
    ...input,
    author: input.author.trim(),
    text: cleanText(input.text),
    id: newId(),
    eventId: event.id,
    voice: voice?.info ?? null,
    favorite: false,
    createdAt: Date.now(),
  };
  const audio: StoredAudio[] = voice
    ? [{ messageId: message.id, mime: voice.info.mime, data: await voice.blob.arrayBuffer() }]
    : [];
  await db.putBundle([], [message], audio);
  set({ messages: [...state.messages, message] });
  requestPersistence();
  return message;
}

export async function updateMessage(id: string, patch: Partial<MessageInput & { favorite: boolean }>): Promise<void> {
  const current = state.messages.find((m) => m.id === id);
  if (!current) return;
  const merged = { ...current, ...patch };
  const next = { ...merged, author: merged.author.trim(), text: cleanText(merged.text) };
  await db.putBundle([], [next], []);
  set({ messages: state.messages.map((m) => (m.id === id ? next : m)) });
}

/** Supprime une dédicace et renvoie de quoi l'annuler. */
export async function deleteMessage(id: string): Promise<() => Promise<void>> {
  const message = state.messages.find((m) => m.id === id);
  if (!message) return async () => {};
  const audio = await db.getAudio(id);
  await db.removeMessages([id]);
  set({ messages: state.messages.filter((m) => m.id !== id) });
  return async () => {
    if (!state.events.some((e) => e.id === message.eventId)) return;
    await db.putBundle([], [message], audio ? [audio] : []);
    set({ messages: [...state.messages.filter((m) => m.id !== id), message] });
  };
}

export async function clearMessages(eventId: string): Promise<void> {
  await db.removeMessages(state.messages.filter((m) => m.eventId === eventId).map((m) => m.id));
  set({ messages: state.messages.filter((m) => m.eventId !== eventId) });
}

export async function setHaptics(haptics: boolean): Promise<void> {
  await db.setSetting('haptics', haptics);
  set({ haptics });
}

export async function setRemotes(change: (r: AppState['remotes']) => AppState['remotes']): Promise<void> {
  const remotes = change(state.remotes);
  await db.setSetting('remotes', remotes);
  set({ remotes });
}

/** Range une dédicace venue d'un invité ; `false` si elle était déjà là. */
export async function receive(message: GuestMessage, audio?: StoredAudio): Promise<boolean> {
  if (state.messages.some((m) => m.id === message.id) || !state.events.some((e) => e.id === message.eventId)) return false;
  await db.putBundle([], [message], audio ? [audio] : []);
  set({ messages: [...state.messages, message] });
  return true;
}

export async function collectBundle(eventId: string): Promise<Bundle> {
  const messages = messagesOf(state, eventId);
  const audio: StoredAudio[] = [];
  for (const m of messages) {
    if (!m.voice) continue;
    const sound = await db.getAudio(m.id);
    if (sound) audio.push(sound);
  }
  return { events: state.events.filter((e) => e.id === eventId), messages, audio };
}

/** Fusionne une sauvegarde sans jamais écraser ce qui existe déjà ici. */
export async function mergeBundle(bundle: Bundle): Promise<{ events: number; messages: number }> {
  const knownEvents = new Set(state.events.map((e) => e.id));
  const knownMessages = new Set(state.messages.map((m) => m.id));
  const events = bundle.events.filter((e) => !knownEvents.has(e.id));
  const messages = bundle.messages.filter((m) => !knownMessages.has(m.id));
  const fresh = new Set(messages.map((m) => m.id));
  await db.putBundle(events, messages, bundle.audio.filter((a) => fresh.has(a.messageId)));
  set({ events: [...state.events, ...events], messages: [...state.messages, ...messages] });
  const target = bundle.events[0];
  if (target) await switchEvent(target.id);
  requestPersistence();
  return { events: events.length, messages: messages.length };
}

const DEMO: ReadonlyArray<[author: string, emoji: string, favorite: boolean, hoursAgo: number, text: string]> = [
  ['Maman', '😘', true, 2, "Trente ans déjà… et toujours la petite fille qui chantait plus fort que la radio. Je t'aime, ma puce."],
  ['Thomas', '😂', false, 5, "On n'oubliera jamais le road-trip de 2019, la carte perdue et le karaoké à 3 h du matin. Joyeux anniversaire, légende !"],
  ['Inès', '🌟', true, 9, 'Que cette nouvelle année te ressemble : lumineuse, généreuse et un peu imprévisible. Hâte de trinquer ce soir !'],
  ['Papa', '🥂', false, 27, "Fier de la personne que tu es devenue. Passe une merveilleuse journée, on remet ça autour d'un gâteau."],
  ['Chloé', '❤️', true, 49, 'Ma plus belle rencontre de ces dix dernières années. Vivement le prochain voyage toutes les deux !'],
  ['Kevin', '🎁', false, 72, "Joyeux anniversaire ! On t'a réservé une petite surprise… ne te retourne pas tout de suite 👀"],
];

export async function createDemo(): Promise<void> {
  const now = Date.now();
  const event: BirthdayEvent = {
    id: newId(), name: 'Léa', age: 30, date: toDay(new Date(now)), themeId: 'confetti',
    hostMessage: 'Trente bougies, mille souvenirs — à toi de souffler !', createdAt: now,
  };
  const messages = DEMO.map(([author, emoji, favorite, hoursAgo, text], i): GuestMessage => ({
    id: newId(), eventId: event.id, author, emoji, favorite, text, voice: null,
    paperIndex: i % 5, createdAt: now - hoursAgo * 3_600_000,
  }));
  await db.putBundle([event], messages, []);
  await db.setSetting('activeEventId', event.id);
  set({ events: [...state.events, event], messages: [...state.messages, ...messages], activeEventId: event.id });
}

export function syncTheme(): void {
  applyTheme(activeTheme());
}

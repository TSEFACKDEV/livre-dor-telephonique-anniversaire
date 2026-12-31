import { useSyncExternalStore } from 'react';
import { getAudio } from './db';

export interface Playback {
  playing: boolean;
  positionMs: number;
}

const IDLE: Playback = { playing: false, positionMs: 0 };
const SILENCE = 'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEARKwAAIhYAQACABAAZGF0YQAAAAA=';

let element: HTMLAudioElement | null = null;
let unlocked = false;
let currentId: string | null = null;
let playback = IDLE;
let url: string | null = null;
let ready = false;
let token = 0;
let frame = 0;
const listeners = new Set<() => void>();
const endListeners = new Set<(id: string) => void>();

function emit(next: Playback): void {
  playback = next;
  for (const l of listeners) l();
}

function tick(): void {
  if (!element || !playback.playing) return;
  if (ready) emit({ playing: true, positionMs: element.currentTime * 1000 });
  frame = requestAnimationFrame(tick);
}

function audio(): HTMLAudioElement {
  if (element) return element;
  element = new Audio();
  element.preload = 'auto';
  element.addEventListener('ended', () => {
    if (!ready || !currentId) return;
    const id = currentId;
    stop();
    for (const l of endListeners) l(id);
  });
  // Un casque débranché ou un appel met le son en pause sans passer par nous.
  element.addEventListener('pause', () => {
    if (ready && playback.playing && !element?.ended) emit({ ...playback, playing: false });
  });
  return element;
}

/**
 * Safari n'autorise le son que dans le geste de l'utilisateur, or la lecture en
 * base est asynchrone : on « déverrouille » l'élément tout de suite, au clic.
 */
export function unlock(): void {
  if (unlocked) return;
  unlocked = true;
  const el = audio();
  el.src = SILENCE;
  el.play().catch(() => {});
}

export function stop(): void {
  token++;
  cancelAnimationFrame(frame);
  ready = false;
  currentId = null;
  element?.pause();
  if (url) URL.revokeObjectURL(url);
  url = null;
  emit(IDLE);
}

/** Les WebM enregistrés n'ont pas de durée : ce détour rend l'avance possible. */
async function makeSeekable(el: HTMLAudioElement): Promise<void> {
  const wait = (type: string, ms: number) => new Promise<void>((resolve, reject) => {
    const done = (fn: () => void) => () => {
      clearTimeout(timer);
      el.removeEventListener(type, ok);
      el.removeEventListener('error', ko);
      fn();
    };
    const ok = done(resolve);
    const ko = done(() => reject(el.error ?? new Error('Son illisible')));
    const timer = setTimeout(ok, ms);
    el.addEventListener(type, ok);
    el.addEventListener('error', ko);
  });
  if (el.readyState < 1) await wait('loadedmetadata', 4000);
  if (el.duration !== Infinity) return;
  const settled = wait('durationchange', 1500);
  el.currentTime = 1e101;
  await settled;
  const back = wait('seeked', 1500);
  el.currentTime = 0;
  await back;
}

/** Lance un son depuis le début. `source` sert aux enregistrements non déposés. */
export async function play(id: string, source?: Blob): Promise<void> {
  stop();
  const mine = ++token;
  currentId = id;
  emit({ playing: true, positionMs: 0 });
  try {
    let blob = source;
    if (!blob) {
      const stored = await getAudio(id);
      if (!stored) throw new Error('Son introuvable');
      blob = new Blob([stored.data], { type: stored.mime });
    }
    if (mine !== token) return;
    const el = audio();
    url = URL.createObjectURL(blob);
    el.src = url;
    await makeSeekable(el);
    if (mine !== token) return;
    await el.play();
    if (mine !== token) return;
    ready = true;
    // L'utilisateur a pu mettre en pause pendant le chargement.
    if (!playback.playing) el.pause();
    else frame = requestAnimationFrame(tick);
  } catch (e) {
    if (mine !== token) return;
    stop();
    throw e;
  }
}

export function pause(): void {
  if (!currentId) return;
  emit({ ...playback, playing: false });
  cancelAnimationFrame(frame);
  if (ready) element?.pause();
}

export async function resume(): Promise<void> {
  if (!currentId || !element) return;
  emit({ ...playback, playing: true });
  if (!ready) return;
  try {
    await element.play();
    frame = requestAnimationFrame(tick);
  } catch (e) {
    emit({ ...playback, playing: false });
    throw e;
  }
}

export async function toggle(id: string, source?: Blob): Promise<void> {
  unlock();
  if (currentId !== id) return play(id, source);
  if (playback.playing) return pause();
  return resume();
}

export function seek(id: string, positionMs: number): void {
  if (currentId !== id || !ready || !element) return;
  element.currentTime = positionMs / 1000;
  emit({ ...playback, positionMs });
}

export const currentSound = (): string | null => currentId;

export function onEnded(listener: (id: string) => void): () => void {
  endListeners.add(listener);
  return () => endListeners.delete(listener);
}

/** État de lecture d'un son précis : les autres cartes ne sont pas redessinées. */
export function usePlayback(id: string): Playback {
  return useSyncExternalStore(
    (l) => {
      listeners.add(l);
      return () => listeners.delete(l);
    },
    () => (currentId === id ? playback : IDLE),
  );
}

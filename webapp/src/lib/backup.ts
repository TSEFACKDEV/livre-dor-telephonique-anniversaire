import { strFromU8, strToU8, unzip, zip, type AsyncZippable } from 'fflate';
import { fileSlug, isValidDay, safeName, toDay } from './format';
import { themeById } from './themes';
import { LIMITS, type BirthdayEvent, type GuestMessage, type StoredAudio } from './types';

const FORMAT = 'souffle-livre-dor';
const MANIFEST = 'livre.json';

export interface Bundle {
  events: BirthdayEvent[];
  messages: GuestMessage[];
  audio: StoredAudio[];
}

export function extensionFor(mime: string): string {
  const base = mime.split(';')[0]?.trim().toLowerCase() ?? '';
  const known: Record<string, string> = {
    'audio/mp4': 'm4a', 'audio/x-m4a': 'm4a', 'audio/aac': 'aac', 'audio/webm': 'webm',
    'audio/ogg': 'ogg', 'audio/mpeg': 'mp3', 'audio/wav': 'wav', 'audio/x-wav': 'wav',
  };
  return known[base] ?? 'audio';
}

/** Archive ZIP lisible sans Souffle : un JSON et un fichier audio par vocal. */
export async function createBackup(bundle: Bundle): Promise<Uint8Array> {
  const sounds = new Map(bundle.audio.map((a) => [a.messageId, a]));
  const files: AsyncZippable = {};
  const messages = [...bundle.messages]
    .sort((a, b) => a.createdAt - b.createdAt)
    .map((m, i) => {
      const sound = sounds.get(m.id);
      if (!sound) return { ...m, audioFile: null };
      const audioFile = `audio/${String(i + 1).padStart(3, '0')}-${fileSlug(safeName(m.author))}.${extensionFor(sound.mime)}`;
      // Déjà compressé : niveau 0 pour ne pas chauffer le téléphone inutilement.
      files[audioFile] = [new Uint8Array(sound.data), { level: 0 }];
      return { ...m, audioFile };
    });
  files[MANIFEST] = strToU8(JSON.stringify({ format: FORMAT, version: 1, events: bundle.events, messages }, null, 2));
  return new Promise((resolve, reject) => zip(files, (e, data) => (e ? reject(e) : resolve(data))));
}

type Json = Record<string, unknown>;
const isObject = (v: unknown): v is Json => typeof v === 'object' && v !== null && !Array.isArray(v);
const str = (v: unknown, max: number): string => (typeof v === 'string' ? v.slice(0, max) : '');
const num = (v: unknown, min: number, max: number, fallback: number): number =>
  typeof v === 'number' && Number.isFinite(v) ? Math.min(max, Math.max(min, v)) : fallback;
const list = (v: unknown): Json[] => (Array.isArray(v) ? v.filter(isObject) : []);

/** Relit une archive en ne gardant que des données valides et bornées. */
export async function readBackup(data: Uint8Array, now = Date.now()): Promise<Bundle> {
  const files = await new Promise<Record<string, Uint8Array>>((resolve, reject) =>
    unzip(data, (e, out) => (e ? reject(e) : resolve(out))));
  const manifest = files[MANIFEST];
  if (!manifest) throw new Error('Manifeste absent');
  const json: unknown = JSON.parse(strFromU8(manifest));
  if (!isObject(json) || json.format !== FORMAT || json.version !== 1) throw new Error('Format inconnu');

  const events = list(json.events).flatMap((e): BirthdayEvent[] => {
    const id = str(e.id, 80);
    const name = str(e.name, LIMITS.name).trim();
    if (!id || !name) return [];
    return [{
      id, name,
      age: typeof e.age === 'number' ? Math.round(num(e.age, 1, LIMITS.maxAge, 1)) : null,
      date: isValidDay(e.date) ? e.date : toDay(new Date(now)),
      themeId: themeById(str(e.themeId, 20)).id,
      hostMessage: str(e.hostMessage, LIMITS.hostMessage),
      createdAt: num(e.createdAt, 0, now, now),
    }];
  });
  if (events.length === 0) throw new Error('Aucun livre');

  const eventIds = new Set(events.map((e) => e.id));
  const audio: StoredAudio[] = [];
  const messages = list(json.messages).flatMap((m): GuestMessage[] => {
    const id = str(m.id, 80);
    const eventId = str(m.eventId, 80);
    if (!id || !eventIds.has(eventId)) return [];
    const text = str(m.text, LIMITS.text);
    const sound = typeof m.audioFile === 'string' ? files[m.audioFile] : undefined;
    let voice: GuestMessage['voice'] = null;
    if (sound && isObject(m.voice)) {
      const mime = /^audio\/[\w.+-]+(;\s*codecs=[\w.,"-]+)?$/.test(str(m.voice.mime, 80)) ? str(m.voice.mime, 80) : 'audio/mp4';
      const peaks = Array.isArray(m.voice.peaks) ? m.voice.peaks.slice(0, 96).map((p) => num(p, 0, 1, 0)) : [];
      voice = { durationMs: num(m.voice.durationMs, 0, LIMITS.importMs, 0), peaks, mime };
      audio.push({ messageId: id, mime, data: sound.slice().buffer });
    }
    if (!voice && !text.trim()) return [];
    return [{
      id, eventId, text, voice,
      author: str(m.author, LIMITS.author),
      emoji: str(m.emoji, 16) || '🎉',
      paperIndex: Math.round(num(m.paperIndex, 0, 4, 0)),
      favorite: m.favorite === true,
      createdAt: num(m.createdAt, 0, now, now),
    }];
  });
  return { events, messages, audio };
}

export interface BirthdayEvent {
  id: string;
  name: string;
  age: number | null;
  /** Date civile « AAAA-MM-JJ », sans heure ni fuseau. */
  date: string;
  themeId: string;
  hostMessage: string;
  createdAt: number;
}

export interface VoiceInfo {
  durationMs: number;
  /** Niveaux réels captés au micro (0 à 1), pour dessiner la forme d'onde. */
  peaks: number[];
  mime: string;
}

export interface GuestMessage {
  id: string;
  eventId: string;
  author: string;
  text: string;
  voice: VoiceInfo | null;
  emoji: string;
  paperIndex: number;
  favorite: boolean;
  createdAt: number;
}

/** L'audio est stocké à part pour ne pas charger tous les sons en mémoire. */
export interface StoredAudio {
  messageId: string;
  mime: string;
  data: ArrayBuffer;
}

export type EventInput = Pick<BirthdayEvent, 'name' | 'age' | 'date' | 'themeId' | 'hostMessage'>;
export type MessageInput = Pick<GuestMessage, 'author' | 'text' | 'emoji' | 'paperIndex'>;

export const LIMITS = {
  name: 24,
  author: 24,
  text: 500,
  caption: 140,
  hostMessage: 140,
  maxAge: 130,
  recordMs: 120_000,
  minRecordMs: 800,
  importMs: 600_000,
  importBytes: 25 * 1024 * 1024,
} as const;

export const STICKERS: ReadonlyArray<{ emoji: string; label: string }> = [
  { emoji: '🎉', label: 'Fête' },
  { emoji: '🥳', label: 'Euphorie' },
  { emoji: '❤️', label: 'Amour' },
  { emoji: '😂', label: 'Fou rire' },
  { emoji: '🥂', label: 'Santé' },
  { emoji: '🌟', label: 'Étoile' },
  { emoji: '🎁', label: 'Cadeau' },
  { emoji: '🎂', label: 'Gâteau' },
  { emoji: '😘', label: 'Bisou' },
  { emoji: '🙌', label: 'Bravo' },
  { emoji: '🍀', label: 'Chance' },
  { emoji: '💃', label: 'Danse' },
];

export const STARTERS = [
  'Je me souviens de…',
  'Joyeux anniversaire ! Cette année, je te souhaite…',
  "Ce que j'adore chez toi, c'est…",
  "On n'oubliera jamais le jour où…",
];

const WEEKDAYS = ['dimanche', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi'];
const MONTHS = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre',
];
const DAY_MS = 86_400_000;

const cap = (s: string) => s.charAt(0).toUpperCase() + s.slice(1);

/** Date civile locale au format « AAAA-MM-JJ ». */
export function toDay(d: Date): string {
  const pad = (n: number, l = 2) => String(n).padStart(l, '0');
  return `${pad(d.getFullYear(), 4)}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}

/**
 * Les jours sont comptés en UTC : entre deux minuits locaux il peut n'y avoir
 * que 23 h lors du passage à l'heure d'été, ce qui faussait le compte à rebours.
 */
function dayToUtc(day: string): Date {
  const [y = 1970, m = 1, d = 1] = day.split('-').map(Number);
  return new Date(Date.UTC(y, m - 1, d));
}

export function isValidDay(day: unknown): day is string {
  return typeof day === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(day)
    && dayToUtc(day).toISOString().slice(0, 10) === day;
}

export function addDays(day: string, n: number): string {
  return new Date(dayToUtc(day).getTime() + n * DAY_MS).toISOString().slice(0, 10);
}

export const daysBetween = (from: string, to: string): number =>
  Math.round((dayToUtc(to).getTime() - dayToUtc(from).getTime()) / DAY_MS);

const ordinal = (n: number) => (n === 1 ? '1er' : String(n));

/** « Mercredi 30 décembre », avec l'année si ce n'est pas l'année en cours. */
export function formatPartyDate(day: string, now = new Date()): string {
  const d = dayToUtc(day);
  const base = `${WEEKDAYS[d.getUTCDay()]} ${ordinal(d.getUTCDate())} ${MONTHS[d.getUTCMonth()]}`;
  return cap(d.getUTCFullYear() === now.getFullYear() ? base : `${base} ${d.getUTCFullYear()}`);
}

export function formatFullDate(day: string): string {
  const d = dayToUtc(day);
  return `${ordinal(d.getUTCDate())} ${MONTHS[d.getUTCMonth()]} ${d.getUTCFullYear()}`;
}

export function countdownLabel(day: string, now = new Date()): string {
  const days = daysBetween(toDay(now), day);
  if (days === 0) return "C'est aujourd'hui !";
  if (days === 1) return "C'est demain !";
  if (days > 1) return `Dans ${days} jours`;
  if (days === -1) return "C'était hier";
  return `C'était il y a ${-days} jours`;
}

export function timeAgo(ts: number, now = new Date()): string {
  const minutes = Math.floor((now.getTime() - ts) / 60_000);
  if (minutes < 1) return "à l'instant";
  if (minutes < 60) return `il y a ${minutes} min`;
  const day = toDay(new Date(ts));
  const days = daysBetween(day, toDay(now));
  if (days <= 0) return `il y a ${Math.floor(minutes / 60)} h`;
  if (days === 1) return 'hier';
  if (days < 7) return `il y a ${days} j`;
  const full = formatFullDate(day);
  return new Date(ts).getFullYear() === now.getFullYear() ? full.replace(/ \d{4}$/, '') : full;
}

/** « 0:07 », « 2:14 » */
export function formatMs(ms: number): string {
  const s = Math.max(0, Math.floor(ms / 1000));
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

/** « 45 s », « 2 min 14 s », « 1 h 05 min » */
export function formatTotal(ms: number): string {
  const total = Math.round(ms / 1000);
  if (total < 60) return `${total} s`;
  const minutes = Math.floor(total / 60);
  if (minutes >= 60) return `${Math.floor(minutes / 60)} h ${String(minutes % 60).padStart(2, '0')} min`;
  return total % 60 === 0 ? `${minutes} min` : `${minutes} min ${total % 60} s`;
}

export const plural = (n: number, one: string, many = `${one}s`): string =>
  `${n} ${n <= 1 ? one : many}`;

export const safeName = (name: string): string => name.trim() || 'Invité';

const segmenter = new Intl.Segmenter('fr', { granularity: 'grapheme' });
/** Découpe en caractères perçus : un émoji composé compte pour un seul. */
export const graphemes = (s: string): string[] => Array.from(segmenter.segment(s), (g) => g.segment);

export const initialOf = (name: string): string =>
  graphemes(name.trim())[0]?.toLocaleUpperCase('fr') ?? '♪';

export function truncate(s: string, max: number): string {
  const g = graphemes(s);
  return g.length <= max ? s : `${g.slice(0, max - 1).join('').trimEnd()}…`;
}

/** Espaces insécables de la typographie française. */
export const typo = (s: string): string =>
  s.replace(/ ([;!?])/g, '\u202F$1').replace(/ ([:%»])/g, '\u00A0$1').replace(/« /g, '«\u00A0');

export const quoted = (s: string): string => `«\u00A0${typo(s)}\u00A0»`;

export const normalize = (s: string): string =>
  s.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();

/** « de Léa », « d'Inès » */
export const de = (name: string): string =>
  /^[aeiouyœæ]/.test(normalize(name.trim())) ? `d'${name}` : `de ${name}`;

export const fileSlug = (s: string): string =>
  normalize(s).replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'anniversaire';

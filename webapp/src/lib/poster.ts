import { formatFullDate, formatMs, graphemes, plural, quoted, safeName } from './format';
import { CREAM, flagColors, INK, type Theme } from './themes';
import type { BirthdayEvent, GuestMessage } from './types';

export const POSTER = { width: 1080, height: 1350 } as const;
const SERIF = 'Fraunces, Georgia, serif';
const SANS = 'Manrope, system-ui, sans-serif';

const alpha = (hex: string, a: number) => `${hex}${Math.round(a * 255).toString(16).padStart(2, '0')}`;

function glow(c: CanvasRenderingContext2D, x: number, y: number, r: number, color: string, a: number): void {
  const g = c.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, alpha(color, a));
  g.addColorStop(1, alpha(color, 0));
  c.fillStyle = g;
  c.fillRect(x - r, y - r, r * 2, r * 2);
}

function bunting(c: CanvasRenderingContext2D, w: number, colors: string[]): void {
  const y = (t: number) => 24 + 4 * t * (1 - t) * 64;
  c.strokeStyle = alpha(CREAM, 0.55);
  c.lineWidth = 4;
  c.beginPath();
  for (let i = 0; i <= 40; i++) c.lineTo((w * i) / 40, y(i / 40));
  c.stroke();
  const count = 9;
  for (let i = 0; i < count; i++) {
    const t = (i + 0.5) / count;
    c.save();
    c.translate(w * t, y(t));
    c.rotate(Math.atan2(4 * (1 - 2 * t) * 64, w));
    c.fillStyle = colors[i % colors.length] ?? CREAM;
    c.beginPath();
    c.moveTo(-42, -3);
    c.lineTo(42, -3);
    c.quadraticCurveTo(34, 48, 5, 76);
    c.quadraticCurveTo(0, 80, -5, 76);
    c.quadraticCurveTo(-34, 48, -42, -3);
    c.fill();
    c.restore();
  }
}

/** Coupe un texte en lignes, avec des points de suspension si besoin. */
function wrap(c: CanvasRenderingContext2D, text: string, width: number, maxLines: number): string[] {
  const lines: string[] = [];
  let line = '';
  const push = (word: string) => {
    if (c.measureText(word).width <= width) {
      line = word;
      return;
    }
    for (const g of graphemes(word)) {
      if (line && c.measureText(line + g).width > width) {
        lines.push(line);
        line = '';
      }
      line += g;
    }
  };
  // Pas de \s ici : il couperait aussi sur les espaces insécables.
  for (const word of text.split(/[ \n\t]+/).filter(Boolean)) {
    if (!line) push(word);
    else if (c.measureText(`${line} ${word}`).width <= width) line += ` ${word}`;
    else {
      lines.push(line);
      line = '';
      push(word);
    }
  }
  if (line) lines.push(line);
  if (lines.length <= maxLines) return lines;
  const kept = lines.slice(0, maxLines);
  let last = kept[maxLines - 1] ?? '';
  while (last && c.measureText(`${last}…\u00A0»`).width > width) last = graphemes(last).slice(0, -1).join('');
  kept[maxLines - 1] = `${last.trimEnd()}…\u00A0»`;
  return kept;
}

function pill(c: CanvasRenderingContext2D, x: number, y: number, label: string, fill: string | null, color: string): number {
  c.font = `700 34px ${SANS}`;
  const w = c.measureText(label).width + 64;
  c.beginPath();
  c.roundRect(x, y, w, 70, 35);
  if (fill) {
    c.fillStyle = fill;
    c.fill();
  } else {
    c.strokeStyle = alpha(CREAM, 0.4);
    c.lineWidth = 3;
    c.stroke();
  }
  c.fillStyle = color;
  c.fillText(label, x + 32, y + 47);
  return x + w + 20;
}

export interface PosterData {
  event: BirthdayEvent;
  theme: Theme;
  messages: GuestMessage[];
}

/** Dessine la carte souvenir (1080 × 1350, format portrait des réseaux). */
export async function drawPoster(canvas: HTMLCanvasElement, { event, theme, messages }: PosterData): Promise<void> {
  await Promise.all([
    document.fonts.load(`800 150px Fraunces`, event.name),
    document.fonts.load(`italic 600 60px Fraunces`),
    document.fonts.load(`700 34px Manrope`),
  ]);
  const { width: w, height: h } = POSTER;
  canvas.width = w;
  canvas.height = h;
  const c = canvas.getContext('2d');
  if (!c) throw new Error('Canvas indisponible');

  const bg = c.createLinearGradient(0, 0, 0, h);
  bg.addColorStop(0, theme.bgTop);
  bg.addColorStop(1, theme.bgBottom);
  c.fillStyle = bg;
  c.fillRect(0, 0, w, h);
  glow(c, w - 60, 110, 560, theme.glow, 0.55);
  glow(c, 20, h - 40, 520, theme.accent, 0.24);
  bunting(c, w, flagColors(theme));

  const x = 84;
  const inner = w - x * 2;
  c.textBaseline = 'alphabetic';
  c.fillStyle = CREAM;
  c.font = `italic 650 62px ${SERIF}`;
  c.fillText('Souffle', x, 226);
  const brand = c.measureText('Souffle').width;
  c.fillStyle = theme.sun;
  c.beginPath();
  c.arc(x + brand + 20, 217, 9, 0, Math.PI * 2);
  c.fill();
  c.font = `700 32px ${SANS}`;
  c.fillStyle = alpha(CREAM, 0.72);
  c.textAlign = 'right';
  c.fillText('Carte souvenir', w - x, 224);
  c.textAlign = 'left';

  c.font = `italic 600 66px ${SERIF}`;
  c.fillStyle = theme.sun;
  c.fillText('Joyeux anniversaire,', x, 432);

  let size = 168;
  do {
    c.font = `800 ${size}px ${SERIF}`;
    size -= 4;
  } while (size > 48 && c.measureText(event.name).width > inner);
  c.fillStyle = CREAM;
  c.fillText(event.name, x, 588, inner);

  let px = x;
  if (event.age) px = pill(c, px, 640, `${event.age} ${event.age > 1 ? 'ans' : 'an'}`, theme.sun, INK);
  pill(c, px, 640, formatFullDate(event.date), null, CREAM);

  // On met en avant un coup de cœur qui a du texte, à défaut le dernier mot.
  const featured = messages.find((m) => m.favorite && m.text) ?? messages.find((m) => m.text) ?? messages[0];
  let quote = event.hostMessage;
  let signature = '';
  if (featured) {
    quote = featured.text || 'Un message vocal rien que pour toi, plein de tendresse.';
    signature = `— ${safeName(featured.author)}${featured.voice ? ` · vocal ${formatMs(featured.voice.durationMs)}` : ''}`;
  }
  c.font = `italic 500 47px ${SERIF}`;
  const lines = wrap(c, quoted(quote || "Le livre d'or est encore vierge… pour quelques minutes."), inner - 40, 5);
  const top = 804;
  c.fillStyle = theme.accent;
  c.fillRect(x, top - 6, 7, lines.length * 66 + (signature ? 62 : 0));
  c.fillStyle = CREAM;
  lines.forEach((l, i) => c.fillText(l, x + 40, top + 42 + i * 66));
  if (signature) {
    c.font = `800 34px ${SANS}`;
    c.fillStyle = alpha(CREAM, 0.8);
    c.fillText(signature, x + 40, top + 46 + lines.length * 66, inner - 40);
  }

  c.fillStyle = alpha(CREAM, 0.18);
  c.fillRect(x, 1240, inner, 2);
  const voices = messages.filter((m) => m.voice).length;
  const favorites = messages.filter((m) => m.favorite).length;
  const stats = [plural(messages.length, 'dédicace')];
  if (voices) stats.push(plural(voices, 'vocal', 'vocaux'));
  if (favorites) stats.push(plural(favorites, 'coup de cœur', 'coups de cœur'));
  c.font = `700 34px ${SANS}`;
  c.fillStyle = alpha(CREAM, 0.86);
  c.fillText(messages.length ? stats.join('  ·  ') : "Le livre d'or qui se raconte à voix haute", x, 1300, inner);
}

export const canvasToBlob = (canvas: HTMLCanvasElement): Promise<Blob> =>
  new Promise((resolve, reject) =>
    canvas.toBlob((b) => (b ? resolve(b) : reject(new Error('Image vide'))), 'image/png'));

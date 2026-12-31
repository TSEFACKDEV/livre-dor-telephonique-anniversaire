import fontkit from '@pdf-lib/fontkit';
import { PDFDocument, rgb, type PDFFont, type PDFImage, type PDFPage, type RGB } from 'pdf-lib';
import {
  de, formatFullDate, formatMs, formatPartyDate, formatTotal, graphemes, plural, quoted, safeName, toDay, typo,
} from './format';
import { CREAM, flagColors, INK, INK_SOFT, paperOf, themeById } from './themes';
import type { BirthdayEvent, GuestMessage } from './types';
import { resample } from './waveform';

export interface PdfFonts {
  serif: Uint8Array;
  display: Uint8Array;
  italic: Uint8Array;
  sans: Uint8Array;
}

/** Image d'un texte absent des polices ; `width` est exprimé en cadratins. */
export interface Raster {
  png: Uint8Array;
  width: number;
}
export type Rasterizer = (text: string, color: string) => Promise<Raster | null>;

const PAGE = { w: 595.28, h: 841.89 } as const;
const MARGIN = 42;
const RASTER_HEIGHT = 1.3;

const hex = (c: string): RGB =>
  rgb(parseInt(c.slice(1, 3), 16) / 255, parseInt(c.slice(3, 5), 16) / 255, parseInt(c.slice(5, 7), 16) / 255);

const mix = (a: string, b: string, t: number): RGB => {
  const [x, y] = [hex(a), hex(b)];
  return rgb(x.red + (y.red - x.red) * t, x.green + (y.green - x.green) * t, x.blue + (y.blue - x.blue) * t);
};

/** Rectangle arrondi ; `top` est le bord haut dans le repère PDF. */
function roundRect(page: PDFPage, x: number, top: number, w: number, h: number, r: number, color: RGB, border?: RGB): void {
  const k = Math.min(r, w / 2, h / 2);
  const path = `M${k} 0H${w - k}Q${w} 0 ${w} ${k}V${h - k}Q${w} ${h} ${w - k} ${h}H${k}Q0 ${h} 0 ${h - k}V${k}Q0 0 ${k} 0Z`;
  page.drawSvgPath(path, border
    ? { x, y: top, borderColor: border, borderWidth: 0.9 }
    : { x, y: top, color });
}

interface Piece {
  text: string;
  width: number;
  image?: PDFImage;
}
type Line = Piece[];

/** Compose du texte avec les polices embarquées, et en image tout le reste (émojis…). */
class Typesetter {
  private readonly glyphs = new Map<PDFFont, Set<number>>();
  private readonly images = new Map<string, Promise<{ image: PDFImage; width: number } | null>>();

  constructor(private readonly doc: PDFDocument, private readonly rasterize: Rasterizer) {}

  private supports(font: PDFFont, g: string): boolean {
    let set = this.glyphs.get(font);
    if (!set) {
      set = new Set(font.getCharacterSet());
      this.glyphs.set(font, set);
    }
    return Array.from(g).every((ch) => set.has(ch.codePointAt(0) ?? 0));
  }

  private async piece(text: string, known: boolean, font: PDFFont, size: number, color: string): Promise<Piece | null> {
    if (known) return { text, width: font.widthOfTextAtSize(text, size) };
    const key = `${color}|${text}`;
    let pending = this.images.get(key);
    if (!pending) {
      pending = this.rasterize(text, color).then(async (r) =>
        (r ? { image: await this.doc.embedPng(r.png), width: r.width } : null));
      this.images.set(key, pending);
    }
    const raster = await pending;
    return raster ? { text, width: raster.width * size, image: raster.image } : null;
  }

  private async pieces(word: string, font: PDFFont, size: number, color: string): Promise<Piece[]> {
    const runs: Array<{ text: string; known: boolean }> = [];
    for (const g of graphemes(word)) {
      const known = this.supports(font, g);
      const last = runs[runs.length - 1];
      if (last && last.known === known) last.text += g;
      else runs.push({ text: g, known });
    }
    const out = await Promise.all(runs.map((r) => this.piece(r.text, r.known, font, size, color)));
    return out.filter((p): p is Piece => p !== null);
  }

  async layout(text: string, font: PDFFont, size: number, width: number, color = INK): Promise<Line[]> {
    const space = font.widthOfTextAtSize(' ', size);
    const lines: Line[] = [];
    for (const paragraph of text.split('\n')) {
      let line: Line = [];
      let used = 0;
      const flush = () => {
        lines.push(line);
        line = [];
        used = 0;
      };
      const place = (pieces: Piece[]) => {
        const w = pieces.reduce((s, p) => s + p.width, 0);
        if (line.length > 0 && used + space + w > width) flush();
        if (line.length > 0) {
          line.push({ text: ' ', width: space });
          used += space;
        }
        line.push(...pieces);
        used += w;
      };
      for (const word of paragraph.split(/[ \t]+/).filter(Boolean)) {
        const pieces = await this.pieces(word, font, size, color);
        if (pieces.reduce((s, p) => s + p.width, 0) <= width) {
          if (pieces.length) place(pieces);
          continue;
        }
        // Mot plus large que la colonne : on le coupe.
        let chunk = '';
        for (const g of graphemes(word)) {
          const next = await this.pieces(chunk + g, font, size, color);
          if (chunk && next.reduce((s, p) => s + p.width, 0) > width) {
            place(await this.pieces(chunk, font, size, color));
            chunk = g;
          } else chunk += g;
        }
        if (chunk) place(await this.pieces(chunk, font, size, color));
      }
      flush();
    }
    return lines;
  }

  draw(page: PDFPage, line: Line, x: number, y: number, font: PDFFont, size: number, color: string): void {
    let cx = x;
    for (const p of line) {
      if (p.image) page.drawImage(p.image, { x: cx, y: y - size * 0.3, width: p.width, height: size * RASTER_HEIGHT });
      else if (p.text !== ' ') page.drawText(p.text, { x: cx, y, font, size, color: hex(color) });
      cx += p.width;
    }
  }

  /** Une seule ligne, rétrécie au besoin pour tenir dans la largeur. */
  async fit(page: PDFPage, text: string, x: number, y: number, font: PDFFont, size: number, width: number, color: string): Promise<number> {
    const [line = []] = await this.layout(text, font, size, Infinity, color);
    const natural = line.reduce((s, p) => s + p.width, 0);
    const scale = Math.min(1, width / Math.max(1, natural));
    this.draw(page, line.map((p) => ({ ...p, width: p.width * scale })), x, y, font, size * scale, color);
    return natural * scale;
  }
}

export interface PdfInput {
  event: BirthdayEvent;
  /** De la plus récente à la plus ancienne, comme sur le mur. */
  messages: GuestMessage[];
  fonts: PdfFonts;
  rasterize: Rasterizer;
  now?: Date;
}

export async function buildPdf({ event, messages, fonts, rasterize, now = new Date() }: PdfInput): Promise<Uint8Array> {
  const theme = themeById(event.themeId);
  const doc = await PDFDocument.create();
  doc.registerFontkit(fontkit);
  doc.setTitle(`Livre d'or — ${event.name}`);
  doc.setSubject(`Livre d'or d'anniversaire ${de(event.name)}`);
  doc.setCreator('Souffle');
  doc.setLanguage('fr-FR');
  doc.setCreationDate(now);
  // Séquentiel : pdf-lib partage son état pendant l'intégration des polices.
  const serif = await doc.embedFont(fonts.serif);
  const display = await doc.embedFont(fonts.display);
  const italic = await doc.embedFont(fonts.italic);
  const sans = await doc.embedFont(fonts.sans);
  const type = new Typesetter(doc, rasterize);

  const voices = messages.filter((m) => m.voice);
  const favorites = messages.filter((m) => m.favorite).length;
  const voiceMs = voices.reduce((s, m) => s + (m.voice?.durationMs ?? 0), 0);

  // ---------------------------------------------------------------- Couverture
  const cover = doc.addPage([PAGE.w, PAGE.h]);
  const bands = 64;
  for (let i = 0; i < bands; i++) {
    const height = PAGE.h / bands;
    cover.drawRectangle({
      x: 0, y: PAGE.h - (i + 1) * height, width: PAGE.w, height: height + 0.6,
      color: mix(theme.bgTop, theme.bgBottom, i / (bands - 1)),
    });
  }
  const colors = flagColors(theme);
  const confetti: Array<[number, number, number]> = [
    [0.84, 0.66, 11], [0.9, 0.54, 6], [0.78, 0.39, 7], [0.93, 0.44, 5], [0.72, 0.74, 5], [0.88, 0.27, 9],
  ];
  confetti.forEach(([x, y, r], i) =>
    cover.drawCircle({ x: PAGE.w * x, y: PAGE.h * y, size: r, color: hex(colors[i % colors.length] ?? CREAM) }));
  const flags = 11;
  for (let i = 0; i < flags; i++) {
    const t = (i + 0.5) / flags;
    cover.drawSvgPath('M-20 0H20Q16 24 2 38Q0 40 -2 38Q-16 24 -20 0Z', {
      x: PAGE.w * t, y: PAGE.h - 14 - 4 * t * (1 - t) * 26, color: hex(colors[i % colors.length] ?? CREAM),
    });
  }

  const left = 48;
  const inner = PAGE.w - left * 2;
  await type.fit(cover, 'Souffle', left, PAGE.h - 126, italic, 25, inner, CREAM);
  const stamp = `Livre d'or · ${formatFullDate(toDay(now))}`;
  cover.drawText(stamp, { x: PAGE.w - left - sans.widthOfTextAtSize(stamp, 9.5), y: PAGE.h - 122, font: sans, size: 9.5, color: hex(CREAM) });
  await type.fit(cover, 'Joyeux anniversaire,', left, 512, italic, 38, inner, theme.sun);
  await type.fit(cover, event.name, left, 428, display, 84, inner, CREAM);

  let x = left;
  if (event.age) {
    const label = `${event.age} ${event.age > 1 ? 'ans' : 'an'}`;
    const w = sans.widthOfTextAtSize(label, 13) + 28;
    roundRect(cover, x, 400, w, 30, 15, hex(theme.sun));
    cover.drawText(label, { x: x + 14, y: 380.5, font: sans, size: 13, color: hex(INK) });
    x += w + 10;
  }
  const date = formatPartyDate(event.date, now);
  roundRect(cover, x, 400, sans.widthOfTextAtSize(date, 12) + 28, 30, 15, hex(CREAM), hex(CREAM));
  cover.drawText(date, { x: x + 14, y: 381, font: sans, size: 12, color: hex(CREAM) });

  if (event.hostMessage) {
    const lines = (await type.layout(quoted(event.hostMessage), italic, 16, inner - 18, CREAM)).slice(0, 6);
    cover.drawRectangle({ x: left, y: 322 - lines.length * 23, width: 3, height: lines.length * 23 + 2, color: hex(theme.accent) });
    lines.forEach((l, i) => type.draw(cover, l, left + 18, 306 - i * 23, italic, 16, CREAM));
  }

  roundRect(cover, left, 142, inner, 62, 14, hex(theme.surface));
  const stats: Array<[string, string]> = [
    [String(messages.length), messages.length > 1 ? 'Dédicaces' : 'Dédicace'],
    [String(voices.length), voices.length > 1 ? 'Messages vocaux' : 'Message vocal'],
    [String(favorites), favorites > 1 ? 'Coups de cœur' : 'Coup de cœur'],
    [voiceMs ? formatTotal(voiceMs) : '—', 'Durée de voix'],
  ];
  stats.forEach(([value, label], i) => {
    const sx = left + 18 + (i * (inner - 20)) / 4;
    cover.drawText(value, { x: sx, y: 113, font: display, size: 19, color: hex(theme.sun) });
    cover.drawText(label, { x: sx, y: 96, font: sans, size: 8.5, color: hex(CREAM) });
  });
  cover.drawText("Le livre d'or qui se raconte à voix haute.", { x: left, y: 48, font: sans, size: 9.5, color: hex(CREAM) });

  // ----------------------------------------------------------------- Dédicaces
  const bottom = 58;
  const start = PAGE.h - 92;
  const width = PAGE.w - MARGIN * 2;
  let page: PDFPage = cover;
  let y = 0;
  const newPage = async () => {
    page = doc.addPage([PAGE.w, PAGE.h]);
    page.drawRectangle({ x: 0, y: 0, width: PAGE.w, height: PAGE.h, color: hex('#FFF9EE') });
    page.drawText('Souffle', { x: MARGIN, y: PAGE.h - 52, font: italic, size: 18, color: hex(theme.accent) });
    const title = `Livre d'or ${de(event.name)}`;
    const [line = []] = await type.layout(title, sans, 9, Infinity, INK_SOFT);
    type.draw(page, line, PAGE.w - MARGIN - line.reduce((s, p) => s + p.width, 0), PAGE.h - 49, sans, 9, INK_SOFT);
    y = start;
  };
  await newPage();

  await type.fit(page, messages.length ? 'Les dédicaces' : 'Le livre est encore vierge', MARGIN, y - 18, italic, 32, width, INK);
  const intro = messages.length
    ? `${plural(messages.length, 'message laissé', 'messages laissés')} avec le cœur pour ${event.name}.`
    : `Aucune dédicace n'a encore été déposée pour ${event.name}.`;
  await type.fit(page, intro, MARGIN, y - 40, sans, 11, width, INK_SOFT);
  y -= 64;

  const textX = MARGIN + 58;
  const textWidth = width - 76;
  const lineHeight = 18.5;
  for (const m of messages) {
    let lines = m.text ? await type.layout(typo(m.text), serif, 13, textWidth) : [];
    let first = true;
    while (first || lines.length > 0) {
      const head = first ? 36 + (m.voice ? 34 : 0) : 14;
      const room = y - bottom - head - 14;
      const full = lines.length * lineHeight;
      // Une carte n'est coupée en deux que si une page entière ne lui suffit pas.
      const fitsOnFresh = full <= start - bottom - head - 14;
      if (full > room && (fitsOnFresh || room < lineHeight * 4) && y < start) {
        await newPage();
        continue;
      }
      const shown = lines.slice(0, Math.max(full > room ? 1 : 0, Math.min(lines.length, Math.floor(room / lineHeight))));
      const height = head + shown.length * lineHeight + 12;
      roundRect(page, MARGIN, y, width, height, 14, hex(paperOf(theme, m.paperIndex)));
      roundRect(page, MARGIN, y, width, height, 14, hex(INK), hex('#EADFCB'));
      let ty = y - 24;
      if (first) {
        page.drawCircle({ x: MARGIN + 30, y: y - 27, size: 16, color: hex('#FFFFFF'), opacity: 0.6 });
        const [emoji = []] = await type.layout(m.emoji, sans, 17, Infinity);
        const ew = emoji.reduce((s, p) => s + p.width, 0);
        type.draw(page, emoji, MARGIN + 30 - ew / 2, y - 33, sans, 17, INK);
        const when = formatFullDate(toDay(new Date(m.createdAt)));
        const ww = sans.widthOfTextAtSize(when, 9);
        await type.fit(page, safeName(m.author), textX, ty, display, 13.5, textWidth - ww - 12, INK);
        page.drawText(when, { x: MARGIN + width - 18 - ww, y: ty + 1, font: sans, size: 9, color: hex(INK_SOFT) });
        ty -= 12;
        if (m.voice) {
          const bars = resample(m.voice.peaks, 48);
          bars.forEach((v, i) => {
            const bh = Math.max(2.4, v * 20);
            page.drawRectangle({ x: textX + i * 5, y: ty - 14 - bh / 2, width: 2.6, height: bh, color: hex(theme.accent) });
          });
          page.drawText(`Message vocal · ${formatMs(m.voice.durationMs)}`, { x: textX + 254, y: ty - 17.5, font: sans, size: 10, color: hex(INK) });
          ty -= 34;
        }
      }
      for (const line of shown) {
        type.draw(page, line, textX, ty - 13, serif, 13, INK);
        ty -= lineHeight;
      }
      lines = lines.slice(shown.length);
      first = false;
      y -= height + 11;
    }
  }

  if (messages.length) {
    if (y - 72 < bottom) await newPage();
    roundRect(page, MARGIN, y, width, 68, 16, hex(INK));
    page.drawText('Avec tout notre amour', { x: MARGIN + 18, y: y - 32, font: italic, size: 20, color: hex(theme.sun) });
    await type.fit(page, `Merci d'avoir été là pour ${event.name}.`, MARGIN + 18, y - 52, sans, 11, width - 36, CREAM);
  }

  const pages = doc.getPages();
  pages.forEach((p, i) => {
    if (i === 0) return;
    const label = `${i + 1} / ${pages.length}`;
    p.drawText(formatPartyDate(event.date, now), { x: MARGIN, y: 30, font: sans, size: 8.5, color: hex(INK_SOFT) });
    p.drawText(label, { x: PAGE.w - MARGIN - sans.widthOfTextAtSize(label, 8.5), y: 30, font: sans, size: 8.5, color: hex(INK_SOFT) });
  });
  return doc.save();
}

/** Dessine un texte dans un canvas : émojis en couleur, alphabets non latins… */
export const browserRasterizer: Rasterizer = async (text, color) => {
  const canvas = document.createElement('canvas');
  const c = canvas.getContext('2d');
  if (!c) return null;
  const em = 72;
  const font = `600 ${em}px Manrope, system-ui, sans-serif`;
  c.font = font;
  const width = Math.min(4000, c.measureText(text).width);
  if (width < 1) return null;
  canvas.width = Math.ceil(width);
  canvas.height = Math.ceil(em * RASTER_HEIGHT);
  c.font = font;
  c.fillStyle = color;
  c.textBaseline = 'alphabetic';
  c.fillText(text, 0, em);
  const blob = await new Promise<Blob | null>((resolve) => canvas.toBlob(resolve, 'image/png'));
  return blob ? { png: new Uint8Array(await blob.arrayBuffer()), width: width / em } : null;
};

export async function loadPdfFonts(): Promise<PdfFonts> {
  const load = async (name: string) => {
    const res = await fetch(`./fonts/pdf-${name}.ttf`);
    if (!res.ok) throw new Error(`Police ${name} introuvable`);
    return new Uint8Array(await res.arrayBuffer());
  };
  const [serif, display, italic, sans] = await Promise.all(['serif', 'display', 'italic', 'sans'].map(load));
  if (!serif || !display || !italic || !sans) throw new Error('Polices incomplètes');
  return { serif, display, italic, sans };
}

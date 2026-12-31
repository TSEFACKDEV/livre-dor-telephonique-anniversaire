import { readFileSync } from 'node:fs';
import { PDFDocument } from 'pdf-lib';
import { describe, expect, it } from 'vitest';
import { buildPdf, type PdfFonts } from '../src/lib/pdf';
import { INK, THEMES } from '../src/lib/themes';
import type { BirthdayEvent, GuestMessage } from '../src/lib/types';

const font = (n: string) => new Uint8Array(readFileSync(new URL(`../public/fonts/pdf-${n}.ttf`, import.meta.url)));
const fonts: PdfFonts = { serif: font('serif'), display: font('display'), italic: font('italic'), sans: font('sans') };
const event: BirthdayEvent = { id: 'e', name: 'Maximilienne-Élisabeth 🎂', age: 1, date: '2026-12-30', themeId: 'soleil', hostMessage: 'Souffle fort !', createdAt: 0 };
const message = (patch: Partial<GuestMessage>): GuestMessage => ({ id: 'm', eventId: 'e', author: 'Zoé', text: 'Coucou 👀 !', voice: null, emoji: '🎉', paperIndex: 2, favorite: false, createdAt: 0, ...patch });
const pages = async (messages: GuestMessage[]) =>
  (await PDFDocument.load(await buildPdf({ event, messages, fonts, rasterize: async () => null }))).getPageCount();

describe('PDF', () => {
  it('compose un livre vide et un livre court', async () => {
    expect(await pages([])).toBe(2);
    expect(await pages([message({}), message({ text: '', voice: { durationMs: 9000, peaks: [0.2, 1], mime: 'audio/mp4' } })])).toBe(2);
  });
  it('résiste aux textes extrêmes', async () => {
    expect(await pages([message({ text: 'x'.repeat(500) }), message({ text: 'a\n'.repeat(250) })])).toBeGreaterThan(5);
  });
  it('pagine un gros livre', async () => {
    expect(await pages(Array.from({ length: 60 }, () => message({ text: 'Un long souvenir partagé. '.repeat(15) })))).toBeGreaterThan(10);
  });
});

describe('contrastes (WCAG AA)', () => {
  const lum = (hex: string) => {
    const [r = 0, g = 0, b = 0] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255).map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  const ratio = (a: string, b: string) => (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05);
  it.each(THEMES.map((t) => [t.name, t] as const))('%s', (_, t) => {
    for (const bg of [t.accent, t.sun, ...t.papers]) expect(ratio(INK, bg)).toBeGreaterThan(4.5);
    for (const bg of [t.bgTop, t.bgBottom, t.surface]) {
      expect(ratio('#FFF6E7', bg)).toBeGreaterThan(4.5);
      expect(ratio(t.sun, bg)).toBeGreaterThan(4.5);
    }
  });
});

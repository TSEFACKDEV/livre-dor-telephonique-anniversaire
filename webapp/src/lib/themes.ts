export const INK = '#2B1A45';
export const INK_SOFT = '#5D4C77';
export const CREAM = '#FFF6E7';

export interface Theme {
  id: string;
  name: string;
  short: string;
  bgTop: string;
  bgBottom: string;
  glow: string;
  surface: string;
  accent: string;
  sun: string;
  pop1: string;
  pop2: string;
  pop3: string;
  papers: readonly [string, string, string, string, string];
}

export const THEMES: readonly [Theme, ...Theme[]] = [
  {
    id: 'confetti', name: 'Confetti', short: 'Confetti',
    bgTop: '#26164F', bgBottom: '#140C2E', glow: '#6B3FD4', surface: '#31205F',
    accent: '#FF6B57', sun: '#FFC83D', pop1: '#66E0BF', pop2: '#B9A3FF', pop3: '#FF93BD',
    papers: ['#FFF6E7', '#FFE6A3', '#FFD3DE', '#C9F1E3', '#E3D9FF'],
  },
  {
    id: 'soleil', name: 'Soleil couchant', short: 'Soleil',
    bgTop: '#4B1839', bgBottom: '#250B24', glow: '#C8446B', surface: '#5B2146',
    accent: '#FF8A47', sun: '#FFD166', pop1: '#FF9FB2', pop2: '#8BD3DD', pop3: '#C9B6FF',
    papers: ['#FFF4E2', '#FFE2B5', '#FFCFCB', '#FFEDB0', '#F4D9F4'],
  },
  {
    id: 'jardin', name: 'Jardin secret', short: 'Jardin',
    bgTop: '#173F35', bgBottom: '#0A1F1B', glow: '#2E9A7A', surface: '#1F5145',
    accent: '#FF7A59', sun: '#F2D272', pop1: '#8EDB9E', pop2: '#F6B0C8', pop3: '#BFE3FF',
    papers: ['#FAF5E4', '#E9F2C4', '#FFE0CF', '#C7EDE0', '#FBE3EC'],
  },
  {
    id: 'nuitbleue', name: 'Nuit bleue', short: 'Nuit',
    bgTop: '#1B3877', bgBottom: '#091633', glow: '#2E66D0', surface: '#21428C',
    accent: '#FF7E6B', sun: '#FFD166', pop1: '#7FE3E0', pop2: '#B9B8FF', pop3: '#FFA9D2',
    papers: ['#FFF6E7', '#D9EEFF', '#FFE2D6', '#D8F6EF', '#E6E0FF'],
  },
];

export const themeById = (id: string | undefined): Theme =>
  THEMES.find((t) => t.id === id) ?? THEMES[0];

export const paperOf = (theme: Theme, index: number): string =>
  theme.papers[Math.abs(Math.trunc(index)) % theme.papers.length] ?? CREAM;

export const flagColors = (t: Theme): string[] => [t.accent, t.sun, t.pop1, t.pop2, t.pop3];

const VARS = ['bgTop', 'bgBottom', 'glow', 'surface', 'accent', 'sun', 'pop1', 'pop2', 'pop3'] as const;

export function applyTheme(theme: Theme): void {
  const root = document.documentElement;
  for (const key of VARS) root.style.setProperty(`--${key}`, theme[key]);
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', theme.bgTop);
}

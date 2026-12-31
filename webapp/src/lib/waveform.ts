/** Convertit une amplitude RMS (0 à 1) en niveau visuel : -48 dB → 0, 0 dB → 1. */
export function rmsToLevel(rms: number): number {
  if (rms <= 0) return 0;
  return Math.min(1, Math.max(0, (20 * Math.log10(rms) + 48) / 48));
}

/** Réduit une série de niveaux à `count` barres, en gardant les crêtes. */
export function resample(levels: readonly number[], count: number): number[] {
  if (levels.length === 0) return Array.from({ length: count }, () => 0);
  return Array.from({ length: count }, (_, i) => {
    const from = Math.floor((i * levels.length) / count);
    const to = Math.max(from + 1, Math.floor(((i + 1) * levels.length) / count));
    return Math.max(...levels.slice(from, to));
  });
}

/** Barres prêtes à stocker : normalisées sur la crête, arrondies au centième. */
export function toPeaks(levels: readonly number[], count = 48): number[] {
  const bars = resample(levels, count);
  // Le plancher évite de transformer un souffle de micro en vacarme visuel.
  const max = Math.max(0.25, ...bars);
  return bars.map((v) => Math.round(Math.min(1, v / max) * 100) / 100);
}

/** Niveaux RMS d'un son décodé (import de fichier). */
export function levelsFromSamples(samples: Float32Array, windows = 240): number[] {
  const size = Math.max(1, Math.floor(samples.length / windows));
  const out: number[] = [];
  for (let start = 0; start + size <= samples.length; start += size) {
    let sum = 0;
    for (let i = start; i < start + size; i++) sum += (samples[i] ?? 0) ** 2;
    out.push(rmsToLevel(Math.sqrt(sum / size)));
  }
  return out;
}

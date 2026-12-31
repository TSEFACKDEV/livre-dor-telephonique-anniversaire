import { describe, expect, it } from 'vitest';
import * as f from '../src/lib/format';
import { resample, rmsToLevel, toPeaks } from '../src/lib/waveform';

describe('dates', () => {
  const at = (s: string) => new Date(s);
  it('formate en français', () => {
    expect(f.formatPartyDate('2026-12-30', at('2026-06-01T12:00'))).toBe('Mercredi 30 décembre');
    expect(f.formatPartyDate('2027-01-01', at('2026-06-01T12:00'))).toBe('Vendredi 1er janvier 2027');
    expect(f.countdownLabel('2026-12-30', at('2026-12-30T23:59'))).toBe("C'est aujourd'hui !");
    expect(f.countdownLabel('2026-12-30', at('2026-12-29T00:01'))).toBe("C'est demain !");
    expect(f.countdownLabel('2026-12-30', at('2027-01-04T10:00'))).toBe("C'était il y a 5 jours");
  });
  it("ne perd pas un jour au passage à l'heure d'été", () => {
    process.env.TZ = 'Europe/Paris';
    expect(f.countdownLabel('2027-03-29', at('2027-03-28T00:30'))).toBe("C'est demain !");
    expect(f.addDays('2027-03-27', 2)).toBe('2027-03-29');
  });
  it('refuse les dates impossibles', () => {
    expect(f.isValidDay('2026-02-30')).toBe(false);
    expect(f.isValidDay('')).toBe(false);
    expect(f.isValidDay('2028-02-29')).toBe(true);
  });
  it('exprime le temps écoulé', () => {
    const now = at('2026-12-30T18:00');
    expect(f.timeAgo(now.getTime() - 20_000, now)).toBe("à l'instant");
    expect(f.timeAgo(at('2026-12-30T13:00').getTime(), now)).toBe('il y a 5 h');
    expect(f.timeAgo(at('2026-12-29T23:00').getTime(), now)).toBe('hier');
    expect(f.timeAgo(at('2026-06-12T23:00').getTime(), now)).toBe('12 juin');
    expect(f.timeAgo(now.getTime() + 60_000, now)).toBe("à l'instant");
  });
});

describe('textes', () => {
  it('accorde et élide', () => {
    expect(f.plural(0, 'dédicace')).toBe('0 dédicace');
    expect(f.plural(3, 'vocal', 'vocaux')).toBe('3 vocaux');
    expect(f.de('Inès')).toBe("d'Inès");
    expect(f.de('Léa')).toBe('de Léa');
  });
  it('ne coupe jamais un émoji en deux', () => {
    expect(f.initialOf('👩‍🚀 Zoé')).toBe('👩‍🚀');
    expect(f.initialOf('éloïse')).toBe('É');
    expect(f.truncate('ab👨‍👩‍👧cd', 4)).toBe('ab👨‍👩‍👧…');
  });
  it('applique la typographie française', () => {
    expect(f.typo('Bravo ! Alors : oui')).toBe('Bravo\u202F! Alors\u00A0: oui');
    expect(f.fileSlug('Léa & Zoé !')).toBe('lea-zoe');
    expect(f.formatTotal(134_000)).toBe('2 min 14 s');
  });
});

describe("forme d'onde", () => {
  it('suit le son réel', () => {
    expect(rmsToLevel(0)).toBe(0);
    expect(rmsToLevel(1)).toBe(1);
    expect(resample([0, 1, 0, 0], 2)).toEqual([1, 0]);
    expect(toPeaks([0.5, 0.25], 2)).toEqual([1, 0.5]);
    expect(Math.max(...toPeaks([0.01, 0.02], 4))).toBeLessThan(0.1);
  });
});

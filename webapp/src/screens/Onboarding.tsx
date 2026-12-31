import { ArrowRight, Lock, Sparkles, Upload } from 'lucide-react';
import { useEffect, useState } from 'react';
import { haptic } from '../lib/device';
import { createDemo, createEvent } from '../lib/store';
import { applyTheme, themeById } from '../lib/themes';
import { burst } from '../ui/confetti';
import { emptyDraft, EventFields, parseDraft } from '../ui/fields';
import { Backdrop, Brand, Bunting, Button } from '../ui/kit';
import { attempt } from '../ui/toast';
import { pickBackup } from './backup-actions';

export function OnboardingScreen() {
  const [draft, setDraft] = useState(emptyDraft);
  const [busy, setBusy] = useState(false);
  const theme = themeById(draft.themeId);
  const input = parseDraft(draft);
  useEffect(() => applyTheme(theme), [theme]);

  const run = async (work: () => Promise<unknown>) => {
    setBusy(true);
    if (await attempt(work, "Le livre d'or n'a pas pu être créé.")) {
      haptic('success');
      burst(90);
    } else setBusy(false);
  };

  return (
    <>
      <Backdrop theme={theme} />
      <main className="onboarding">
        <Bunting theme={theme} />
        <div className="onboarding-grid">
          <section className="intro">
            <Brand />
            <h1>Un anniversaire,<em>mille voix réunies.</em></h1>
            <p>Fais circuler le téléphone : chaque invité laisse un vocal ou un petit mot, et le livre d'or se remplit de souvenirs.</p>
          </section>
          <form onSubmit={(e) => { e.preventDefault(); if (input && !busy) void run(() => createEvent(input)); }}>
            <div className="paper form-card"><i className="tape" aria-hidden /><EventFields value={draft} onChange={setDraft} /></div>
            <Button type="submit" icon={Sparkles} busy={busy} disabled={!input}>Ouvrir le livre d'or</Button>
            <div className="onboarding-links">
              <Button variant="link" icon={ArrowRight} disabled={busy} onClick={() => run(createDemo)}>Découvrir avec un livre d'exemple</Button>
              <Button variant="link" icon={Upload} disabled={busy} onClick={pickBackup}>Restaurer une sauvegarde</Button>
            </div>
            <p className="privacy"><Lock size={14} aria-hidden /> Tout reste sur cet appareil, même sans réseau.</p>
          </form>
        </div>
      </main>
    </>
  );
}

import { useEffect, useRef, useState } from 'react';
import { fetchInvite, RemoteError, sendDedication } from '../lib/remote';
import { newId } from '../lib/store';
import { applyTheme, themeById } from '../lib/themes';
import type { EventInput } from '../lib/types';
import { Backdrop, Button } from '../ui/kit';
import { RecordScreen } from './Record';

/** Page ouverte par le QR code, sur le téléphone de l'invité. */
export function GuestScreen({ code }: { code: string }) {
  const [event, setEvent] = useState<EventInput | null>(null);
  const [error, setError] = useState<RemoteError | null>(null);
  const [tries, setTries] = useState(0);
  // Le même identifiant sert à chaque nouvel essai : pas de doublon si la réponse s'est perdue.
  const pending = useRef(newId());

  useEffect(() => {
    let live = true;
    setError(null);
    fetchInvite(code).then(
      (e) => {
        if (!live) return;
        applyTheme(themeById(e.themeId));
        document.title = `Pour ${e.name} — Souffle`;
        setEvent(e);
      },
      (e: unknown) => live && setError(e instanceof RemoteError ? e : new RemoteError(0, 'Le livre ne répond pas.')),
    );
    return () => {
      live = false;
    };
  }, [code, tries]);

  const theme = themeById(event?.themeId);
  if (event) {
    return (
      <RecordScreen
        event={event} theme={theme} guest
        onDeposit={async (input, voice) => {
          await sendDedication(code, pending.current, input, voice);
          pending.current = newId();
        }}
      />
    );
  }
  return (
    <>
      <Backdrop theme={theme} />
      <main className="splash">
        {error ? (
          <>
            <h1>{error.status === 404 ? "Ce livre d'or est refermé" : 'Le livre ne répond pas'}</h1>
            <p className="muted">{error.status === 404 ? "Le lien a expiré ou les dépôts sont terminés. Demande un nouveau QR code à la personne qui organise." : error.message}</p>
            {error.status !== 404 && <Button onClick={() => setTries((n) => n + 1)}>Réessayer</Button>}
          </>
        ) : <img src="./icons/glyph.svg" alt="Ouverture du livre d'or" width="120" height="120" />}
      </main>
    </>
  );
}

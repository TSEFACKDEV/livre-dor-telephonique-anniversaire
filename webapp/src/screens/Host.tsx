import { useState } from 'react';
import { claimBook, RemoteError } from '../lib/remote';
import { navigate } from '../lib/router';
import { useApp } from '../lib/store';
import { themeById } from '../lib/themes';
import { Backdrop, Button } from '../ui/kit';
import { toast } from '../ui/toast';

/** Lien privé de l'hôte : relie cet appareil à un livre préparé à l'avance. */
export function HostScreen({ code, hostKey }: { code: string; hostKey: string }) {
  const ready = useApp().status === 'ready';
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');
  const claim = async () => {
    setBusy(true);
    setError('');
    try {
      await claimBook(code, hostKey);
      navigate('reglages', true);
      toast('Le livre est sur cet appareil. Complète le prénom et la date.');
    } catch (e) {
      console.warn(e);
      setError(e instanceof RemoteError ? e.message : "Le livre n'a pas pu être enregistré sur cet appareil.");
      setBusy(false);
    }
  };
  return (
    <>
      <Backdrop theme={themeById(undefined)} />
      <main className="splash">
        <h1>Recevoir les dédicaces ici ?</h1>
        <p className="muted">Les dédicaces déposées avec le QR code arriveront sur cet appareil, dans ce navigateur. Ouvre ce lien sur un seul appareil : celui que tu garderas pour la fête.</p>
        {error && <p role="alert">{error}</p>}
        <Button busy={busy} disabled={!ready} onClick={claim}>Oui, c'est cet appareil</Button>
      </main>
    </>
  );
}

import { Copy, Download, QrCode, Share2 } from 'lucide-react';
import { useState } from 'react';
import { download } from '../lib/device';
import { de } from '../lib/format';
import { closeInvites, inviteUrl, openInvites, RemoteError } from '../lib/remote';
import { useApp } from '../lib/store';
import type { BirthdayEvent } from '../lib/types';
import { Button, Sheet } from '../ui/kit';
import { Qr, qrPoster } from '../ui/Qr';
import { attempt, toast } from '../ui/toast';

export function InviteSheet({ event, onClose }: { event: BirthdayEvent; onClose: () => void }) {
  const link = useApp().remotes[event.id];
  const [busy, setBusy] = useState(false);
  const [closing, setClosing] = useState(false);
  const remote = async (work: () => Promise<void>) => {
    setBusy(true);
    try {
      await work();
    } catch (e) {
      console.warn(e);
      toast(e instanceof RemoteError ? e.message : "Le dépôt à distance n'a pas pu être modifié.");
    }
    setBusy(false);
  };

  if (!link) {
    return (
      <Sheet title="Inviter avec un QR code" onClose={onClose} footer={<Button icon={QrCode} busy={busy} onClick={() => remote(() => openInvites(event))}>Créer le QR code</Button>}>
        <div className="stack">
          <p>Chaque invité scanne le code et laisse sa dédicace depuis son propre téléphone, sur place ou à distance. Rien à installer.</p>
          <p className="muted">Les dédicaces envoyées ainsi passent par le serveur de Souffle, puis en sont effacées dès que cet appareil les a reçues. Garde l'application ouverte pendant la fête, ou rouvre-la dans les 90 jours pour les récupérer.</p>
        </div>
      </Sheet>
    );
  }
  const url = inviteUrl(link.code);
  if (closing) {
    return (
      <Sheet title="Fermer les dépôts ?" onClose={() => setClosing(false)} footer={<><Button variant="outline" onClick={() => setClosing(false)}>Annuler</Button><Button variant="danger" busy={busy} onClick={() => remote(async () => { await closeInvites(event.id); setClosing(false); toast('Les dépôts à distance sont fermés.'); })}>Fermer les dépôts</Button></>}>
        <p className="muted">Le QR code ne marchera plus, même s'il est déjà imprimé. Les dédicaces en attente seront d'abord récupérées ; celles du mur ne bougent pas.</p>
      </Sheet>
    );
  }
  return (
    <Sheet title="Scanne, et à toi de jouer !" onClose={onClose}>
      <div className="stack">
        <Qr text={url} label={`QR code du livre d'or ${de(event.name)}`} />
        <a className="invite-link" href={url} target="_blank" rel="noreferrer">{url.replace(/^https?:\/\//, '')}</a>
        {typeof navigator.share === 'function' && <Button icon={Share2} onClick={() => navigator.share({ title: `Livre d'or ${de(event.name)}`, text: `Laisse un vocal ou un petit mot à ${event.name} :`, url }).catch(() => {})}>Envoyer le lien</Button>}
        <Button variant="outline" icon={Copy} onClick={() => attempt(async () => { await navigator.clipboard.writeText(url); toast('Lien copié.'); }, "Le lien n'a pas pu être copié.")}>Copier le lien</Button>
        <Button variant="outline" icon={Download} onClick={() => attempt(async () => download(await qrPoster(url, event.name)), "L'affichette n'a pas pu être créée.")}>Affichette à imprimer</Button>
        <p className="muted small-print">Les dédicaces arrivent sur le mur en quelques secondes, tant que Souffle est ouvert sur cet appareil.</p>
        <Button variant="link" onClick={() => setClosing(true)}>Fermer les dépôts à distance</Button>
      </div>
    </Sheet>
  );
}

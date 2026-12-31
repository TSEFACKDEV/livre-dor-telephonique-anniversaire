import { Archive, AudioLines, CirclePlay, Crown, Download, FileText, Heart, MessageCircle, MicVocal, Share2, Tv, type LucideIcon } from 'lucide-react';
import { useEffect, useRef, useState, type ReactNode } from 'react';
import { canShareFile, download, haptic } from '../lib/device';
import { de, fileSlug, formatTotal, plural, safeName } from '../lib/format';
import { canvasToBlob, drawPoster } from '../lib/poster';
import { messagesOf, useApp } from '../lib/store';
import { paperOf, type Theme } from '../lib/themes';
import type { BirthdayEvent } from '../lib/types';
import { Button, Pill, Sheet } from '../ui/kit';
import { attempt } from '../ui/toast';
import { backupFile } from './backup-actions';
import { openParty } from './Home';

interface Ready {
  file: File;
  title: string;
  text: string;
}

export function MemoriesScreen({ event, theme }: { event: BirthdayEvent; theme: Theme }) {
  const app = useApp();
  const messages = messagesOf(app, event.id);
  const canvas = useRef<HTMLCanvasElement>(null);
  const [busy, setBusy] = useState<'card' | 'pdf' | 'zip' | null>(null);
  const [ready, setReady] = useState<Ready | null>(null);
  const voices = messages.filter((m) => m.voice);
  const favorites = messages.filter((m) => m.favorite).length;
  const voiceMs = voices.reduce((s, m) => s + (m.voice?.durationMs ?? 0), 0);

  const tally = new Map<string, number>();
  for (const m of messages) tally.set(safeName(m.author), (tally.get(safeName(m.author)) ?? 0) + 1);
  const [leader] = [...tally].sort((a, b) => b[1] - a[1]);

  useEffect(() => {
    if (canvas.current) drawPoster(canvas.current, { event, theme, messages: messagesOf(app, event.id) }).catch(console.error);
  }, [app, event, theme]);

  const prepare = async (kind: 'card' | 'pdf' | 'zip', failure: string, make: () => Promise<Ready>) => {
    setBusy(kind);
    await attempt(async () => {
      setReady(await make());
      haptic();
    }, failure);
    setBusy(null);
  };
  const slug = fileSlug(event.name);

  const card = () => prepare('card', "La carte n'a pas pu être créée.", async () => {
    if (!canvas.current) throw new Error('Carte absente');
    await drawPoster(canvas.current, { event, theme, messages });
    const file = new File([await canvasToBlob(canvas.current)], `carte-souvenir-${slug}.png`, { type: 'image/png' });
    return { file, title: 'Ta carte est prête', text: `La carte souvenir de l'anniversaire ${de(event.name)} ✨` };
  });
  const pdf = () => prepare('pdf', "L'export PDF a échoué. Réessaie dans un instant.", async () => {
    // Chargé à la demande : inutile d'alourdir l'ouverture de l'application.
    const { buildPdf, browserRasterizer, loadPdfFonts } = await import('../lib/pdf');
    const bytes = await buildPdf({ event, messages, fonts: await loadPdfFonts(), rasterize: browserRasterizer });
    const file = new File([bytes.slice()], `livre-dor-${slug}.pdf`, { type: 'application/pdf' });
    return { file, title: 'Ton PDF est prêt', text: `Le livre d'or ${de(event.name)}, à conserver précieusement.` };
  });
  const zip = () => prepare('zip', "La sauvegarde n'a pas pu être créée.", async () =>
    ({ file: await backupFile(event), title: 'Ta sauvegarde est prête', text: `Sauvegarde du livre d'or ${de(event.name)}` }));

  const tickets: Array<[LucideIcon, string, string]> = [
    [MessageCircle, String(messages.length), messages.length > 1 ? 'Dédicaces' : 'Dédicace'],
    [MicVocal, String(voices.length), voices.length > 1 ? 'Messages vocaux' : 'Message vocal'],
    [AudioLines, voiceMs ? formatTotal(voiceMs) : '—', 'De voix enregistrée'],
    [Heart, String(favorites), favorites > 1 ? 'Coups de cœur' : 'Coup de cœur'],
  ];

  return (
    <>
      <header className="page-head"><h1>Souvenirs</h1><p className="muted">Tout ce qui a été dit, gardé précieusement.</p></header>
      <dl className="tickets">
        {tickets.map(([Icon, value, label], i) => (
          <div className="paper" key={label} style={{ background: paperOf(theme, i) }}><Icon size={19} aria-hidden /><dd>{value}</dd><dt>{label}</dt></div>
        ))}
      </dl>
      {leader && leader[1] > 1 && <Pill icon={Crown}>{leader[0]} mène la danse avec {plural(leader[1], 'dédicace')}</Pill>}
      <div className="memories-grid">
        <section>
          <h2>La carte souvenir</h2>
          <p className="muted">Un poster à envoyer à tous ceux qui n'ont pas pu être là.</p>
          <canvas ref={canvas} className="poster" role="img" aria-label={`Carte souvenir de l'anniversaire ${de(event.name)}`} width={1080} height={1350} />
          <Button icon={Share2} busy={busy === 'card'} onClick={card}>Partager la carte</Button>
        </section>
        <section className="stack">
          <Feature icon={FileText} title="Le livre d'or en PDF" action={<Button variant="outline" icon={Download} busy={busy === 'pdf'} onClick={pdf}>Exporter en PDF</Button>}>
            Toutes les dédicaces mises en page avec soin, prêtes à imprimer ou à envoyer à la famille.
          </Feature>
          <Feature icon={Archive} title="Les voix et la sauvegarde" action={<Button variant="outline" icon={Download} busy={busy === 'zip'} onClick={zip}>Tout télécharger (.zip)</Button>}>
            Chaque vocal en fichier audio, plus de quoi restaurer le livre sur un autre appareil. À faire après la fête !
          </Feature>
          <Feature icon={Tv} title="Mode soirée" action={<Button variant="outline" icon={CirclePlay} onClick={openParty}>Lancer le mode soirée</Button>}>
            Sur la télé ou près d'une enceinte : les dédicaces défilent en grand et les vocaux s'enchaînent.
          </Feature>
        </section>
      </div>
      {ready && (
        <Sheet title={ready.title} onClose={() => setReady(null)}>
          <div className="stack">
            <p className="muted">{ready.file.name} · {(ready.file.size / 1_048_576).toLocaleString('fr', { maximumFractionDigits: 1, minimumFractionDigits: 1 })} Mo</p>
            {canShareFile(ready.file) && (
              <Button icon={Share2} onClick={() => navigator.share({ files: [ready.file], title: ready.text, text: ready.text }).catch((e: unknown) => {
                // Fermer la feuille de partage n'est pas une erreur.
                if (!(e instanceof DOMException && e.name === 'AbortError')) download(ready.file);
              })}>Partager</Button>
            )}
            <Button variant={canShareFile(ready.file) ? 'outline' : 'primary'} icon={Download} onClick={() => { download(ready.file); setReady(null); }}>Télécharger</Button>
          </div>
        </Sheet>
      )}
    </>
  );
}

function Feature({ icon: Icon, title, children, action }: { icon: LucideIcon; title: string; children: ReactNode; action: ReactNode }) {
  return (
    <article className="panel feature"><span className="feature-icon" aria-hidden><Icon size={23} /></span><div><h3>{title}</h3><p className="muted">{children}</p></div>{action}</article>
  );
}

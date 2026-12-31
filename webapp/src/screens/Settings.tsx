import { CircleX, Pencil, Plus, Smartphone, Trash2, Upload, Vibrate } from 'lucide-react';
import { useEffect, useState } from 'react';
import { canVibrate, haptic } from '../lib/device';
import { de, formatPartyDate, initialOf, plural, quoted } from '../lib/format';
import { navigate } from '../lib/router';
import { clearMessages, createEvent, deleteEvent, setHaptics, switchEvent, syncTheme, updateEvent, useApp } from '../lib/store';
import { applyTheme, themeById } from '../lib/themes';
import type { BirthdayEvent } from '../lib/types';
import { emptyDraft, EventFields, parseDraft, ThemeChoice, type EventDraft } from '../ui/fields';
import { Button, Confirm, Pill, Sheet } from '../ui/kit';
import { attempt, toast } from '../ui/toast';
import { pickBackup } from './backup-actions';

interface InstallPrompt extends Event {
  prompt(): Promise<unknown>;
}
let installPrompt: InstallPrompt | null = null;
window.addEventListener('beforeinstallprompt', (e) => {
  e.preventDefault();
  installPrompt = e as InstallPrompt;
});

type Dialog = { kind: 'edit' } | { kind: 'create' } | { kind: 'clear' } | { kind: 'delete'; event: BirthdayEvent };

export function SettingsScreen({ event }: { event: BirthdayEvent }) {
  const { events, messages, haptics } = useApp();
  const [dialog, setDialog] = useState<Dialog | null>(null);
  const [install, setInstall] = useState(installPrompt);
  const countOf = (id: string) => messages.filter((m) => m.eventId === id).length;
  const count = countOf(event.id);
  const shut = () => setDialog(null);

  return (
    <>
      <header className="page-head"><h1>Réglages</h1><p className="muted">Ton livre d'or, à ton goût.</p></header>
      <div className="settings">
        <section className="panel">
          <div className="who"><span className="monogram" aria-hidden>{initialOf(event.name)}</span>
            <div><h2>{event.name}</h2><p className="muted">{event.age ? `${plural(event.age, 'an')} · ` : ''}{formatPartyDate(event.date)}</p></div></div>
          {event.hostMessage && <p className="quote small">{quoted(event.hostMessage)}</p>}
          <Button variant="outline" icon={Pencil} onClick={() => setDialog({ kind: 'edit' })}>Modifier l'événement</Button>
        </section>
        <section>
          <h2>Ambiance</h2>
          <div className="panel"><ThemeChoice value={event.themeId} onChange={(themeId) => { haptic(); void attempt(() => updateEvent(event.id, { themeId }), "L'ambiance n'a pas été enregistrée."); }} /></div>
        </section>
        <section>
          <h2>Mes livres d'or</h2>
          <ul className="books">
            {events.map((e) => (
              <li key={e.id} data-active={e.id === event.id}>
                <button type="button" className="book" aria-current={e.id === event.id} onClick={() => void attempt(() => switchEvent(e.id), "Ce livre n'a pas pu être ouvert.")}>
                  <span className="monogram" aria-hidden>{initialOf(e.name)}</span>
                  <span className="book-text"><strong>{e.name}{e.id === event.id && <Pill tone="sun">Ouvert</Pill>}</strong><small>{formatPartyDate(e.date)} · {plural(countOf(e.id), 'dédicace')}</small></span>
                </button>
                <button type="button" className="icon-btn" aria-label={`Supprimer le livre ${de(e.name)}`} onClick={() => setDialog({ kind: 'delete', event: e })}><Trash2 size={19} aria-hidden /></button>
              </li>
            ))}
          </ul>
          <div className="stack">
            <Button variant="outline" icon={Plus} onClick={() => setDialog({ kind: 'create' })}>Créer un nouveau livre d'or</Button>
            <Button variant="outline" icon={Upload} onClick={pickBackup}>Restaurer une sauvegarde</Button>
          </div>
        </section>
        <section>
          <h2>Préférences et données</h2>
          <div className="panel rows">
            {canVibrate && (
              <label className="setting"><Vibrate size={20} aria-hidden /><span><strong>Retours vibrants</strong><small>Un petit frisson quand une dédicace est déposée.</small></span>
                <input type="checkbox" role="switch" checked={haptics} onChange={(e) => void attempt(() => setHaptics(e.target.checked), "Ce réglage n'a pas été enregistré.")} /></label>
            )}
            {install && (
              <button type="button" className="setting" onClick={() => { void install.prompt(); installPrompt = null; setInstall(null); }}><Smartphone size={20} aria-hidden /><span><strong>Installer Souffle</strong><small>Sur l'écran d'accueil, en plein écran et hors ligne.</small></span></button>
            )}
            <button type="button" className="setting danger" disabled={count === 0} onClick={() => setDialog({ kind: 'clear' })}><Trash2 size={20} aria-hidden /><span><strong>Effacer toutes les dédicaces</strong><small>{count === 0 ? 'Le livre est déjà vide.' : `${plural(count, 'dédicace')} dans le livre ${de(event.name)}.`}</small></span></button>
            <button type="button" className="setting danger" onClick={() => setDialog({ kind: 'delete', event })}><CircleX size={20} aria-hidden /><span><strong>Supprimer ce livre d'or</strong><small>Le livre {de(event.name)} et tout son contenu.</small></span></button>
          </div>
        </section>
      </div>
      <footer className="about"><p>Souffle · version 2.0.0</p><p className="quote small">Le livre d'or qui se raconte à voix haute.</p><p>Tout est gardé sur cet appareil. Pense à télécharger une sauvegarde depuis « Souvenirs ».</p></footer>

      {dialog?.kind === 'edit' && (
        <EventSheet title="Modifier l'événement" action="Enregistrer les modifications" initial={{ ...event, age: event.age?.toString() ?? '' }} onClose={shut}
          onSave={async ({ name, age, date, themeId, hostMessage }) => { await updateEvent(event.id, { name, age, date, themeId, hostMessage }); toast('Événement mis à jour.'); }} />
      )}
      {dialog?.kind === 'create' && (
        <EventSheet title="Nouveau livre d'or" action="Ouvrir ce livre d'or" initial={emptyDraft(event.themeId)} onClose={shut}
          onSave={async (input) => { await createEvent(input); navigate('fete'); toast("Nouveau livre d'or ouvert !"); }} />
      )}
      {dialog?.kind === 'clear' && (
        <Confirm title="Tout effacer ?" confirm="Tout effacer" onClose={shut} onConfirm={() => { shut(); void attempt(async () => { await clearMessages(event.id); toast(`Le livre ${de(event.name)} est tout neuf.`); }, "Les dédicaces n'ont pas pu être effacées."); }}>
          {plural(count, 'dédicace', 'dédicaces')} et leurs vocaux seront définitivement effacés du livre {de(event.name)}.
        </Confirm>
      )}
      {dialog?.kind === 'delete' && (
        <Confirm title="Supprimer ce livre ?" confirm="Supprimer le livre" onClose={shut} onConfirm={() => { shut(); void attempt(async () => { await deleteEvent(dialog.event.id); toast("Livre d'or supprimé."); }, "Le livre n'a pas pu être supprimé."); }}>
          Le livre d'or {de(dialog.event.name)} ({plural(countOf(dialog.event.id), 'dédicace')}) et ses vocaux seront définitivement supprimés de cet appareil.
        </Confirm>
      )}
    </>
  );
}

function EventSheet({ title, action, initial, onSave, onClose }: { title: string; action: string; initial: EventDraft; onSave: (v: NonNullable<ReturnType<typeof parseDraft>>) => Promise<void>; onClose: () => void }) {
  const [draft, setDraft] = useState(initial);
  const [busy, setBusy] = useState(false);
  const input = parseDraft(draft);
  // Aperçu en direct, sans rien enregistrer : annuler rend l'ambiance d'origine.
  useEffect(() => applyTheme(themeById(draft.themeId)), [draft.themeId]);
  useEffect(() => syncTheme, []);
  const save = async () => {
    if (!input) return;
    setBusy(true);
    if (await attempt(() => onSave(input), "Le livre n'a pas pu être enregistré.")) onClose();
    else setBusy(false);
  };
  return (
    <Sheet title={title} onClose={onClose} footer={<Button busy={busy} disabled={!input} onClick={save}>{action}</Button>}>
      <div className="paper form-card"><EventFields value={draft} onChange={setDraft} /></div>
    </Sheet>
  );
}

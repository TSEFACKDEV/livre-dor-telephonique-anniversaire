import { Download, Ellipsis, Heart, Pencil, Trash2 } from 'lucide-react';
import { useState, type CSSProperties } from 'react';
import { extensionFor } from '../lib/backup';
import { getAudio } from '../lib/db';
import { download, haptic } from '../lib/device';
import { fileSlug, quoted, safeName, timeAgo, truncate, typo } from '../lib/format';
import * as player from '../lib/player';
import { deleteMessage, updateMessage } from '../lib/store';
import { flagColors, paperOf, type Theme } from '../lib/themes';
import { LIMITS, type GuestMessage } from '../lib/types';
import { DetailsFields, TextArea } from './fields';
import { Button, IconButton, Sheet } from './kit';
import { attempt, toast } from './toast';
import { VoiceBar } from './Waveform';

export function paperStyle(theme: Theme, message: GuestMessage, index: number): CSSProperties {
  return {
    '--paper': paperOf(theme, message.paperIndex),
    '--tape': flagColors(theme)[(index + 1) % 5],
    '--tilt': index % 2 ? '0.75deg' : '-0.85deg',
  } as CSSProperties;
}

export function MessageCard({ message, theme, index }: { message: GuestMessage; theme: Theme; index: number }) {
  const [open, setOpen] = useState(false);
  const name = safeName(message.author);
  return (
    <article className="paper card" style={paperStyle(theme, message, index)} aria-label={`Dédicace de ${name}`}>
      <i className="tape" aria-hidden />
      <div className="card-top">
        <span className="mood" aria-hidden>{message.emoji}</span>
        <IconButton
          icon={Heart} size={22} className="heart" aria-pressed={message.favorite}
          label={message.favorite ? 'Retirer des coups de cœur' : 'Ajouter aux coups de cœur'}
          onClick={() => {
            haptic();
            void attempt(() => updateMessage(message.id, { favorite: !message.favorite }), "Le coup de cœur n'a pas été enregistré.");
          }}
        />
        <IconButton icon={Ellipsis} label={`Options de la dédicace de ${name}`} onClick={() => setOpen(true)} />
      </div>
      <VoiceBar message={message} />
      {message.text && <p className={message.voice ? 'card-text caption' : 'card-text'}>{typo(message.text)}</p>}
      <footer><strong>{name}</strong><time dateTime={new Date(message.createdAt).toISOString()}>{timeAgo(message.createdAt)}</time></footer>
      {open && <MessageSheet message={message} theme={theme} onClose={() => setOpen(false)} />}
    </article>
  );
}

function MessageSheet({ message, theme, onClose }: { message: GuestMessage; theme: Theme; onClose: () => void }) {
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState({ author: message.author, text: message.text, emoji: message.emoji, paperIndex: message.paperIndex });
  const name = safeName(message.author);
  const valid = draft.author.trim() !== '' && (message.voice !== null || draft.text.trim() !== '');

  const remove = () => attempt(async () => {
    if (player.currentSound() === message.id) player.stop();
    const undo = await deleteMessage(message.id);
    toast(`Dédicace de ${name} supprimée.`, {
      action: { label: 'Annuler', run: () => void attempt(undo, "La dédicace n'a pas pu être restaurée.") },
    });
  }, "La dédicace n'a pas pu être supprimée.");

  const save = () => attempt(async () => {
    await updateMessage(message.id, draft);
    onClose();
    toast('Dédicace mise à jour.');
  }, "La modification n'a pas été enregistrée.");

  const saveSound = () => attempt(async () => {
    const sound = await getAudio(message.id);
    if (!sound) throw new Error('Son introuvable');
    download(new File([sound.data], `vocal-${fileSlug(name)}.${extensionFor(sound.mime)}`, { type: sound.mime }));
  }, "Le vocal n'a pas pu être téléchargé.");

  if (editing) {
    return (
      <Sheet title="Modifier la dédicace" onClose={onClose} footer={<Button onClick={save} disabled={!valid}>Enregistrer</Button>}>
        <div className="stack">
          <TextArea
            label={message.voice ? 'Légende (facultative)' : 'Le petit mot'} rows={message.voice ? 2 : 5}
            max={message.voice ? LIMITS.caption : LIMITS.text} value={draft.text} onChange={(text) => setDraft({ ...draft, text })}
          />
          <DetailsFields theme={theme} value={draft} onChange={(d) => setDraft({ ...draft, ...d })} />
        </div>
      </Sheet>
    );
  }
  return (
    <Sheet title={`Dédicace de ${name}`} onClose={onClose}>
      <div className="stack">
        {message.text && <p className="quote">{quoted(truncate(message.text, 130))}</p>}
        <Button variant="outline" icon={Pencil} onClick={() => setEditing(true)}>Modifier</Button>
        {message.voice && <Button variant="outline" icon={Download} onClick={saveSound}>Télécharger le vocal</Button>}
        <Button variant="danger" icon={Trash2} onClick={remove}>Supprimer la dédicace</Button>
      </div>
    </Sheet>
  );
}

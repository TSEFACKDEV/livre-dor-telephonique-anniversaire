import { Check } from 'lucide-react';
import { useId, type CSSProperties, type Ref } from 'react';
import { addDays, formatPartyDate, isValidDay, toDay } from '../lib/format';
import { paperOf, THEMES, type Theme } from '../lib/themes';
import { LIMITS, STICKERS, type EventInput, type MessageInput } from '../lib/types';
import { Choice } from './kit';

export function TextArea({ label, value, onChange, max, rows, placeholder, inputRef }: {
  label: string; value: string; onChange: (v: string) => void; max: number; rows: number; placeholder?: string; inputRef?: Ref<HTMLTextAreaElement>;
}) {
  const id = useId();
  return (
    <div className="paper note">
      <label htmlFor={id}>{label}</label>
      <textarea id={id} ref={inputRef} rows={rows} maxLength={max} value={value} placeholder={placeholder} onChange={(e) => onChange(e.target.value)} />
      <span className="counter" data-near={value.length >= max - 20}>{value.length}/{max}</span>
    </div>
  );
}

type Details = Pick<MessageInput, 'author' | 'emoji' | 'paperIndex'>;

export function DetailsFields({ theme, value, onChange, authorRef, invalid = false }: {
  theme: Theme; value: Details; onChange: (v: Details) => void; authorRef?: Ref<HTMLInputElement>; invalid?: boolean;
}) {
  const id = useId();
  return (
    <div className="stack">
      <div>
        <label className="label" htmlFor={id}>Ton prénom</label>
        <input
          id={id} ref={authorRef} className="input" value={value.author} maxLength={LIMITS.author} placeholder="Comment tu t'appelles ?"
          autoComplete="off" autoCapitalize="words" enterKeyHint="done" aria-invalid={invalid}
          onChange={(e) => onChange({ ...value, author: e.target.value })}
        />
      </div>
      <div>
        <span className="label" aria-hidden>Ton humeur</span>
        <Choice
          className="stickers" legend="Ton humeur" value={value.emoji} onChange={(emoji) => onChange({ ...value, emoji })}
          options={STICKERS.map((s) => ({ value: s.emoji, label: s.label, content: <span aria-hidden>{s.emoji}</span> }))}
        />
      </div>
      <div>
        <span className="label" aria-hidden>La couleur de ta carte</span>
        <Choice
          className="papers" legend="La couleur de ta carte" value={value.paperIndex} onChange={(paperIndex) => onChange({ ...value, paperIndex })}
          options={theme.papers.map((_, i) => ({
            value: i, label: `Papier ${i + 1}`,
            content: <span style={{ background: paperOf(theme, i) }}><Check size={17} aria-hidden /></span>,
          }))}
        />
      </div>
    </div>
  );
}

export function ThemeChoice({ value, onChange }: { value: string; onChange: (id: string) => void }) {
  return (
    <Choice
      className="themes" legend="Ambiance" value={value} onChange={onChange}
      options={THEMES.map((t) => ({
        value: t.id, label: `Ambiance ${t.name}`,
        content: (
          <>
            <span className="swatch" style={{ '--swatch': `linear-gradient(135deg, ${t.bgTop}, ${t.accent} 65%, ${t.sun})` } as CSSProperties}><Check size={18} aria-hidden /></span>
            <small>{t.short}</small>
          </>
        ),
      }))}
    />
  );
}

export interface EventDraft extends Omit<EventInput, 'age'> {
  age: string;
}

export const emptyDraft = (themeId = 'confetti'): EventDraft =>
  ({ name: '', age: '', date: toDay(new Date()), themeId, hostMessage: '' });

const ageOf = (raw: string): number | null | undefined => {
  if (raw.trim() === '') return null;
  const n = Number(raw);
  return Number.isInteger(n) && n >= 1 && n <= LIMITS.maxAge ? n : undefined;
};

/** `null` tant que le formulaire est incomplet ou incohérent. */
export function parseDraft(d: EventDraft): EventInput | null {
  const age = ageOf(d.age);
  return d.name.trim() === '' || age === undefined || !isValidDay(d.date) ? null : { ...d, age };
}

export function EventFields({ value, onChange }: { value: EventDraft; onChange: (v: EventDraft) => void }) {
  const id = useId();
  const today = toDay(new Date());
  const badAge = ageOf(value.age) === undefined;
  const set = (patch: Partial<EventDraft>) => onChange({ ...value, ...patch });
  return (
    <div className="event-form">
      <div className="row">
        <div className="grow">
          <label htmlFor={`${id}n`}>La star du jour</label>
          <input id={`${id}n`} className="line big" value={value.name} maxLength={LIMITS.name} placeholder="Prénom" autoComplete="off" autoCapitalize="words" onChange={(e) => set({ name: e.target.value })} />
        </div>
        <div className="age">
          <label htmlFor={`${id}a`}>Âge</label>
          <input id={`${id}a`} className="line big" value={value.age} inputMode="numeric" maxLength={3} placeholder="—" autoComplete="off" aria-invalid={badAge} aria-describedby={`${id}ae`} onChange={(e) => set({ age: e.target.value.replace(/\D/g, '') })} />
        </div>
      </div>
      <p className="field-error" id={`${id}ae`} role="status">{badAge && `L'âge doit être compris entre 1 et ${LIMITS.maxAge} ans.`}</p>
      <div>
        <label htmlFor={`${id}d`}>La fête</label>
        <input id={`${id}d`} className="date" type="date" value={value.date} onChange={(e) => set({ date: e.target.value })} />
        <div className="quick">
          {[['Aujourd\'hui', 0], ['Demain', 1]].map(([label, n]) => {
            const day = addDays(today, Number(n));
            return <button key={label} type="button" aria-pressed={value.date === day} onClick={() => set({ date: day })}>{label}</button>;
          })}
          {isValidDay(value.date) && <span>{formatPartyDate(value.date)}</span>}
        </div>
      </div>
      <div>
        <span className="as-label" aria-hidden>L'ambiance</span>
        <ThemeChoice value={value.themeId} onChange={(themeId) => set({ themeId })} />
      </div>
      <div>
        <label htmlFor={`${id}m`}>Un mot d'accueil (facultatif)</label>
        <textarea id={`${id}m`} className="line" rows={2} value={value.hostMessage} maxLength={LIMITS.hostMessage} placeholder="Un petit mot pour ouvrir le livre…" onChange={(e) => set({ hostMessage: e.target.value })} />
      </div>
    </div>
  );
}

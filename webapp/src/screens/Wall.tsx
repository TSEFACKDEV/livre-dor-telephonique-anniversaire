import { Heart, Mic, PartyPopper, Pencil, Search, Sparkles, type LucideIcon } from 'lucide-react';
import { useState } from 'react';
import { normalize, plural } from '../lib/format';
import { navigate } from '../lib/router';
import { messagesOf, useApp } from '../lib/store';
import type { Theme } from '../lib/themes';
import type { BirthdayEvent, GuestMessage } from '../lib/types';
import { Button, Choice, EmptyCard } from '../ui/kit';
import { Masonry } from '../ui/Masonry';
import { MessageCard } from '../ui/MessageCard';

type Filter = 'all' | 'voice' | 'text' | 'favorite';

const FILTERS: ReadonlyArray<{ value: Filter; label: string; icon: LucideIcon; test: (m: GuestMessage) => boolean; empty: [string, string] }> = [
  { value: 'all', label: 'Toutes', icon: PartyPopper, test: () => true, empty: ['Rien ici', ''] },
  { value: 'voice', label: 'Vocaux', icon: Mic, test: (m) => m.voice !== null, empty: ['Pas encore de vocal', "Les messages vocaux apparaîtront ici dès qu'un invité s'enregistre."] },
  { value: 'text', label: 'Textes', icon: Pencil, test: (m) => m.voice === null, empty: ['Pas encore de texte', 'Les petits mots écrits apparaîtront ici.'] },
  { value: 'favorite', label: 'Coups de cœur', icon: Heart, test: (m) => m.favorite, empty: ['Aucun coup de cœur', "Touche le cœur d'une dédicace pour la retrouver ici."] },
];

export function WallScreen({ event, theme }: { event: BirthdayEvent; theme: Theme }) {
  const all = messagesOf(useApp(), event.id);
  const [filter, setFilter] = useState<Filter>('all');
  const [query, setQuery] = useState('');
  const active = FILTERS.find((f) => f.value === filter) ?? FILTERS[0]!;
  const needle = normalize(query.trim());
  const shown = all.filter((m) => active.test(m) && (!needle || normalize(`${m.author} ${m.text}`).includes(needle)));
  const count = (f: Filter) => all.filter(FILTERS.find((x) => x.value === f)!.test).length;

  return (
    <>
      <header className="page-head">
        <h1>Le mur des dédicaces</h1>
        <p className="muted">
          {all.length === 0
            ? 'Les mots laissés par tous ceux qui comptent.'
            : [plural(all.length, 'dédicace'), plural(count('voice'), 'vocal', 'vocaux'), plural(count('favorite'), 'coup de cœur', 'coups de cœur')].join(' · ')}
        </p>
      </header>
      {all.length === 0 ? (
        <EmptyCard emoji="🎤" title="Le mur attend sa première voix" action={<Button icon={Sparkles} onClick={() => navigate('nouvelle')}>Enregistrer un message</Button>}>
          Passe le téléphone à un invité : il enregistre un vocal ou écrit un petit mot, et la magie opère.
        </EmptyCard>
      ) : (
        <>
          <div className="wall-tools">
            <Choice
              className="filters" legend="Filtrer les dédicaces" value={filter} onChange={setFilter}
              options={FILTERS.map((f) => ({ value: f.value, label: `${f.label}, ${count(f.value)}`, content: <span><f.icon size={16} aria-hidden />{f.label}<b>{count(f.value)}</b></span> }))}
            />
            {all.length > 5 && (
              <label className="search"><Search size={18} aria-hidden /><input type="search" value={query} placeholder="Chercher un prénom, un mot…" aria-label="Chercher une dédicace" onChange={(e) => setQuery(e.target.value)} /></label>
            )}
          </div>
          {shown.length === 0 ? (
            <EmptyCard emoji="🔎" title={needle ? 'Aucun résultat' : active.empty[0]} action={<Button onClick={() => { setFilter('all'); setQuery(''); }}>Voir toutes les dédicaces</Button>}>
              {needle ? `Rien ne correspond à « ${query.trim()} ».` : active.empty[1]}
            </EmptyCard>
          ) : (
            <Masonry>{shown.map((m, i) => <MessageCard key={m.id} message={m} theme={theme} index={i} />)}</Masonry>
          )}
        </>
      )}
    </>
  );
}

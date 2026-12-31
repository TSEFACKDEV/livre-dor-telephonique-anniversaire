import { useState } from 'react';
import { ArrowRight, CalendarHeart, CirclePlay, Clock, Heart, MicVocal, PartyPopper, QrCode } from 'lucide-react';
import { countdownLabel, daysBetween, formatPartyDate, initialOf, quoted, safeName, timeAgo, toDay, typo } from '../lib/format';
import { unlock } from '../lib/player';
import { navigate } from '../lib/router';
import { messagesOf, useApp } from '../lib/store';
import type { Theme } from '../lib/themes';
import type { BirthdayEvent } from '../lib/types';
import { Brand, Bunting, Button, EmptyCard, Pill, Star } from '../ui/kit';
import { paperStyle } from '../ui/MessageCard';
import { InviteSheet } from './Invite';
import { VoiceBar } from '../ui/Waveform';

export function openParty(): void {
  unlock();
  navigate('soiree');
}

export function HomeScreen({ event, theme }: { event: BirthdayEvent; theme: Theme }) {
  const messages = messagesOf(useApp(), event.id);
  const [inviting, setInviting] = useState(false);
  const days = daysBetween(toDay(new Date()), event.date);
  const stats: Array<[number, string, string]> = [
    [messages.length, messages.length > 1 ? 'Dédicaces' : 'Dédicace', 'var(--sun)'],
    [messages.filter((m) => m.voice).length, 'Vocaux', 'var(--pop1)'],
    [messages.filter((m) => m.favorite).length, 'Coups de cœur', 'var(--pop3)'],
  ];
  return (
    <div className="home">
      <Bunting theme={theme} />
      <header className="home-top"><Brand /><span className="monogram" aria-hidden>{initialOf(event.name)}</span></header>
      <section className="hero">
        <div className="hero-title">
          <h1><small>{days > 0 ? 'Bientôt la fête de' : 'Joyeux anniversaire'}</small>{event.name}</h1>
          {event.age && <Star age={event.age} />}
        </div>
        <div className="pills">
          <Pill icon={CalendarHeart}>{formatPartyDate(event.date)}</Pill>
          <Pill icon={days === 0 ? PartyPopper : Clock} tone={days === 0 ? 'sun' : 'accent'}>{countdownLabel(event.date)}</Pill>
        </div>
        {event.hostMessage && <p className="quote">{quoted(event.hostMessage)}</p>}
        <div className="hero-actions">
          <Button icon={MicVocal} onClick={() => navigate('nouvelle')}>Faire circuler le téléphone</Button>
          <Button icon={QrCode} variant="outline" onClick={() => setInviting(true)}>Inviter avec un QR code</Button>
          <Button icon={CirclePlay} variant="outline" onClick={openParty}>Lancer le mode soirée</Button>
        </div>
        {messages.length > 0 && (
          <dl className="stats panel">
            {stats.map(([n, label, color]) => <div key={label}><dd style={{ color }}>{n}</dd><dt>{label}</dt></div>)}
          </dl>
        )}
      </section>
      {inviting && <InviteSheet event={event} onClose={() => setInviting(false)} />}
      <section className="latest">
        <div className="section-head">
          <h2>{messages.length ? 'Dernières dédicaces' : 'Le mur'}</h2>
          {messages.length > 0 && <a className="more" href="#/mur" onClick={(e) => { e.preventDefault(); navigate('mur'); }}>Tout le mur <ArrowRight size={17} aria-hidden /></a>}
        </div>
        {messages.length === 0 ? (
          <EmptyCard emoji="🎤" title="Le livre d'or est encore vierge" action={<Button icon={MicVocal} onClick={() => navigate('nouvelle')}>Enregistrer le premier message</Button>}>
            Confie le téléphone à un invité : son vocal ou son petit mot apparaîtra ici, comme par magie.
          </EmptyCard>
        ) : (
          <ul className="carousel" tabIndex={0} aria-label="Dernières dédicaces">
            {messages.slice(0, 6).map((m, i) => (
              <li key={m.id}>
                <article className="paper card mini" style={paperStyle(theme, m, i)}>
                  <i className="tape" aria-hidden />
                  <div className="card-top"><span className="mood" aria-hidden>{m.emoji}</span>{m.favorite && <Heart size={18} className="mini-heart" aria-label="Coup de cœur" />}</div>
                  <VoiceBar message={m} />
                  {m.text && <p className={m.voice ? 'card-text caption clamp2' : 'card-text clamp4'}>{typo(m.text)}</p>}
                  <footer><strong>{safeName(m.author)}</strong><time>{timeAgo(m.createdAt)}</time></footer>
                </article>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}

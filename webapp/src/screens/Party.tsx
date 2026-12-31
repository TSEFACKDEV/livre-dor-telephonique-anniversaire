import { ChevronLeft, ChevronRight, Clapperboard, Maximize, Mic, Minimize, Pause, Play, X } from 'lucide-react';
import { useCallback, useEffect, useRef, useState } from 'react';
import { keepAwake } from '../lib/device';
import { safeName, typo } from '../lib/format';
import * as player from '../lib/player';
import { close } from '../lib/router';
import { inviteUrl } from '../lib/remote';
import { messagesOf, useApp } from '../lib/store';
import type { Theme } from '../lib/themes';
import type { BirthdayEvent, GuestMessage } from '../lib/types';
import { Backdrop, Brand, Bunting, Button, IconButton, Pill } from '../ui/kit';
import { paperStyle } from '../ui/MessageCard';
import { Qr } from '../ui/Qr';
import { toast } from '../ui/toast';
import { VoiceBar } from '../ui/Waveform';

/** Temps de lecture à voix haute : environ 16 caractères par seconde. */
const readingMs = (m: GuestMessage) => Math.min(38_000, Math.max(7000, 4000 + m.text.length * 62));

export function PartyScreen({ event, theme }: { event: BirthdayEvent; theme: Theme }) {
  const app = useApp();
  const messages = messagesOf(app, event.id);
  const link = app.remotes[event.id];
  const [auto, setAuto] = useState(true);
  // On suit la dédicace par identifiant : un nouveau mot ne décale pas la projection.
  const [slide, setSlide] = useState({ id: messages[0]?.id, turn: 0, index: 0 });
  const found = messages.findIndex((m) => m.id === slide.id);
  const index = found >= 0 ? found : Math.min(slide.index, Math.max(0, messages.length - 1));
  const current = messages[index];
  const latest = useRef({ messages, index });
  useEffect(() => {
    latest.current = { messages, index };
  });

  const step = useCallback((delta: number) => {
    const { messages: list, index: from } = latest.current;
    if (list.length === 0) return;
    const to = (from + delta + list.length) % list.length;
    player.stop();
    setSlide((s) => ({ id: list[to]?.id, index: to, turn: s.turn + 1 }));
  }, []);

  useEffect(() => keepAwake(), []);
  useEffect(() => () => {
    if (document.fullscreenElement) void document.exitFullscreen().catch(() => {});
  }, []);

  const id = current?.id;
  useEffect(() => {
    const message = latest.current.messages.find((m) => m.id === id);
    if (!auto || !message) return;
    let timer: ReturnType<typeof setTimeout>;
    if (!message.voice) {
      timer = setTimeout(() => step(1), readingMs(message));
      return () => clearTimeout(timer);
    }
    const off = player.onEnded((ended) => {
      if (ended === message.id) timer = setTimeout(() => step(1), 1500);
    });
    const launch = () => (player.currentSound() === message.id ? player.resume() : player.play(message.id));
    timer = setTimeout(() => {
      launch().catch((e: unknown) => {
        if (e instanceof DOMException && e.name === 'NotAllowedError') {
          setAuto(false);
          toast('Touche « lecture » pour activer le son.');
        } else timer = setTimeout(() => step(1), 2500);
      });
    }, 500);
    return () => {
      clearTimeout(timer);
      off();
    };
  }, [auto, id, slide.turn, step]);

  const toggle = useCallback(() => {
    player.unlock();
    setAuto((a) => {
      if (a) player.pause();
      return !a;
    });
  }, []);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if (e.target instanceof HTMLInputElement) return;
      if (e.key === 'ArrowRight') step(1);
      else if (e.key === 'ArrowLeft') step(-1);
      else if (e.key === 'Escape' && !document.fullscreenElement) close();
      else if (e.key === ' ' && !(e.target instanceof HTMLButtonElement)) {
        e.preventDefault();
        toggle();
      }
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [step, toggle]);

  const [full, setFull] = useState(false);
  useEffect(() => {
    const sync = () => setFull(document.fullscreenElement !== null);
    document.addEventListener('fullscreenchange', sync);
    return () => document.removeEventListener('fullscreenchange', sync);
  }, []);
  const swipe = useRef<number | null>(null);

  return (
    <>
      <Backdrop theme={theme} rain />
      <main
        className="party"
        onPointerDown={(e) => { swipe.current = e.target instanceof HTMLInputElement ? null : e.clientX; }}
        onPointerUp={(e) => {
          const dx = swipe.current === null ? 0 : e.clientX - swipe.current;
          swipe.current = null;
          if (Math.abs(dx) > 60) step(dx < 0 ? 1 : -1);
        }}
        onPointerCancel={() => { swipe.current = null; }}
      >
        <Bunting theme={theme} />
        {link && <aside className="party-qr"><Qr text={inviteUrl(link.code)} label="QR code pour laisser une dédicace" /><p>À ton tour : scanne !</p></aside>}
        <header className="party-top">
          <Brand /><Pill tone="sun">Soirée</Pill><span className="grow" />
          {messages.length > 0 && <Pill>{index + 1} / {messages.length}</Pill>}
          {document.fullscreenEnabled && (
            <IconButton icon={full ? Minimize : Maximize} label={full ? 'Quitter le plein écran' : 'Plein écran'} onClick={() => {
              void (full ? document.exitFullscreen() : document.documentElement.requestFullscreen()).catch(() => {});
            }} />
          )}
          <IconButton icon={X} label="Quitter le mode soirée" onClick={close} />
        </header>
        {current ? (
          <>
            <div className="slide" key={`${current.id}-${slide.turn}`}>
              {current.voice ? (
                <article className="paper slide-voice" style={paperStyle(theme, current, 0)}>
                  <i className="tape" aria-hidden />
                  <div className="card-top"><span className="mood" aria-hidden>{current.emoji}</span><Pill icon={Mic} tone="ink">Message vocal</Pill></div>
                  <VoiceBar message={current} bars={40} />
                  {current.text && <p>{typo(current.text)}</p>}
                  <strong>— {safeName(current.author)}</strong>
                </article>
              ) : (
                <blockquote className={current.text.length > 230 ? 'long' : current.text.length > 110 ? 'medium' : ''}>
                  <span className="slide-mark" aria-hidden><span className="mood">{current.emoji}</span>«</span>
                  <p>{typo(current.text)}</p>
                  <footer>{safeName(current.author)}</footer>
                </blockquote>
              )}
            </div>
            <div className="party-controls">
              <IconButton icon={ChevronLeft} size={24} label="Dédicace précédente" onClick={() => step(-1)} />
              <button type="button" className="rec small" data-off={!auto} aria-label={auto ? 'Mettre le défilement en pause' : 'Relancer le défilement'} onClick={toggle}>
                {auto ? <Pause size={26} aria-hidden /> : <Play size={26} aria-hidden />}
              </button>
              <IconButton icon={ChevronRight} size={24} label="Dédicace suivante" onClick={() => step(1)} />
              <p>{auto ? 'Défilement automatique' : 'Défilement en pause'}</p>
            </div>
          </>
        ) : (
          <div className="splash">
            <Clapperboard size={44} aria-hidden />
            <h1>Rien à projeter pour l'instant</h1>
            <p className="muted">Dépose quelques dédicaces, puis reviens lancer la soirée : les mots et les voix défileront en grand.</p>
            <Button onClick={close}>Retour au livre d'or</Button>
          </div>
        )}
      </main>
    </>
  );
}

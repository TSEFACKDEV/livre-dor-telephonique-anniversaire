import { CircleAlert, FileAudio, Mic, MicVocal, PartyPopper, Pause, Pencil, Play, RotateCcw, Square, Trash2, UserPlus, X } from 'lucide-react';
import { useCallback, useEffect, useRef, useState } from 'react';
import { haptic } from '../lib/device';
import { formatMs, safeName } from '../lib/format';
import * as player from '../lib/player';
import { importVoice, RecorderError, VoiceRecorder, type RecorderErrorCode } from '../lib/recorder';
import { close, navigate, setGuard } from '../lib/router';
import { addMessage, type VoicePayload } from '../lib/store';
import { RemoteError } from '../lib/remote';
import type { Theme } from '../lib/themes';
import { LIMITS, STARTERS, type MessageInput } from '../lib/types';
import { burst } from '../ui/confetti';
import { DetailsFields, TextArea } from '../ui/fields';
import { Backdrop, Brand, Button, Choice, Confirm, IconButton } from '../ui/kit';
import { Bars, Seekable } from '../ui/Waveform';

type Phase = 'idle' | 'starting' | 'recording' | 'paused' | 'done';
const PREVIEW = 'preview';
const LIVE_BARS = 40;
const FRESH = { author: '', emoji: '🎉', paperIndex: 0 };

const MIC_ERRORS: Record<RecorderErrorCode, string> = {
  denied: "Le micro est bloqué. Autorise-le dans les réglages du site, puis réessaie. Tu peux aussi écrire un petit mot.",
  missing: "Aucun micro détecté. Branche-en un, importe un fichier audio ou écris un petit mot.",
  busy: 'Le micro est déjà utilisé par une autre application. Ferme-la, puis réessaie.',
  insecure: "L'enregistrement demande une adresse sécurisée (https). En attendant, importe un fichier audio ou écris un petit mot.",
  unsupported: "Ce navigateur ne sait pas enregistrer de son. Importe un fichier audio ou écris un petit mot.",
};

const STATUS: Record<Phase, string> = {
  idle: 'Appuie sur le micro pour enregistrer',
  starting: 'Autorise le micro…',
  recording: 'Enregistrement en cours…',
  paused: 'En pause',
  done: 'Ton vocal est prêt !',
};

export function RecordScreen({ event, theme, guest = false, onDeposit = addMessage }: {
  event: { name: string };
  theme: Theme;
  /** Sur le téléphone d'un invité : pas d'accès au reste de l'application. */
  guest?: boolean;
  onDeposit?: (input: MessageInput, voice?: VoicePayload) => Promise<unknown>;
}) {
  const [mode, setMode] = useState<'voice' | 'text'>('voice');
  const [phase, setPhase] = useState<Phase>('idle');
  const [elapsed, setElapsed] = useState(0);
  const [levels, setLevels] = useState<number[]>([]);
  const [voice, setVoice] = useState<VoicePayload | null>(null);
  const [text, setText] = useState('');
  const [caption, setCaption] = useState('');
  const [details, setDetails] = useState(FRESH);
  const [error, setError] = useState<{ message: string; field?: 'author' } | null>(null);
  const [saving, setSaving] = useState(false);
  const [thanks, setThanks] = useState<string | null>(null);
  const [leave, setLeave] = useState<{ go: () => void } | null>(null);

  const recorder = useRef<VoiceRecorder | null>(null);
  const mounted = useRef(true);
  const authorRef = useRef<HTMLInputElement>(null);
  const textRef = useRef<HTMLTextAreaElement>(null);
  const fileRef = useRef<HTMLInputElement>(null);

  const live = phase === 'recording' || phase === 'paused';
  const dirty = thanks === null && (live || voice !== null || text.trim() !== '');

  useEffect(() => {
    mounted.current = true;
    return () => {
      mounted.current = false;
      recorder.current?.cancel();
      recorder.current = null;
    };
  }, []);

  // Un vocal non déposé ne doit jamais disparaître sur un geste malheureux.
  useEffect(() => {
    if (!dirty) return;
    setGuard((go) => {
      setLeave({ go });
      return true;
    });
    const warn = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener('beforeunload', warn);
    return () => {
      setGuard(null);
      window.removeEventListener('beforeunload', warn);
    };
  }, [dirty]);

  const finish = useCallback(async (): Promise<VoicePayload | null> => {
    const current = recorder.current;
    if (!current) return null;
    recorder.current = null;
    const payload = await current.stop();
    if (!mounted.current) return null;
    if (payload.info.durationMs < LIMITS.minRecordMs || payload.blob.size === 0) {
      setPhase('idle');
      setElapsed(0);
      setError({ message: 'Trop court ! Enregistre au moins une seconde.' });
      return null;
    }
    haptic('success');
    setVoice(payload);
    setElapsed(payload.info.durationMs);
    setPhase('done');
    return payload;
  }, []);

  const pause = useCallback(() => {
    recorder.current?.pause();
    if (recorder.current) setPhase('paused');
  }, []);

  // Sur mobile, le micro est coupé en arrière-plan : on met en pause proprement.
  useEffect(() => {
    if (phase !== 'recording') return;
    const onHide = () => {
      if (document.hidden && window.matchMedia('(pointer: coarse)').matches) pause();
    };
    document.addEventListener('visibilitychange', onHide);
    return () => document.removeEventListener('visibilitychange', onHide);
  }, [phase, pause]);

  const start = async () => {
    player.unlock();
    player.stop();
    setError(null);
    setLevels([]);
    setElapsed(0);
    setPhase('starting');
    try {
      const started = await VoiceRecorder.start({
        onLevel: (level, ms) => {
          setLevels((l) => [...l, level].slice(-LIVE_BARS));
          setElapsed(ms);
        },
        onLimit: () => void finish(),
      });
      if (!mounted.current) return started.cancel();
      recorder.current = started;
      haptic();
      setPhase('recording');
    } catch (e) {
      if (!mounted.current) return;
      setPhase('idle');
      setError({ message: MIC_ERRORS[e instanceof RecorderError ? e.code : 'unsupported'] });
    }
  };

  const resume = () => {
    recorder.current?.resume();
    setPhase('recording');
  };

  const discard = () => {
    recorder.current?.cancel();
    recorder.current = null;
    player.stop();
    setVoice(null);
    setPhase('idle');
    setElapsed(0);
    setLevels([]);
    setError(null);
  };

  const onFile = async (file: File | undefined) => {
    if (!file) return;
    setError(null);
    try {
      const payload = await importVoice(file);
      if (!mounted.current) return;
      setVoice(payload);
      setElapsed(payload.info.durationMs);
      setPhase('done');
    } catch (e) {
      setError({ message: e instanceof Error ? e.message : 'Ce fichier est illisible.' });
    }
  };

  const switchMode = (next: 'voice' | 'text') => {
    if (phase === 'recording') pause();
    player.stop();
    setError(null);
    setMode(next);
  };

  const submit = async () => {
    if (saving || phase === 'starting') return;
    setError(null);
    let payload = voice;
    if (mode === 'voice') {
      if (live) {
        payload = await finish();
        if (!payload) return;
      }
      if (!payload) return setError({ message: "Enregistre d'abord ton vocal, ou choisis « Petit mot » pour écrire." });
    } else if (text.trim() === '') {
      setError({ message: "Il manque ton petit mot : quelques lignes suffisent." });
      return textRef.current?.focus();
    }
    if (details.author.trim() === '') {
      setError({ message: 'Il manque ton prénom, pour savoir qui a écrit ces jolis mots.', field: 'author' });
      return authorRef.current?.focus();
    }
    setSaving(true);
    player.stop();
    try {
      await onDeposit({ ...details, text: mode === 'voice' ? caption : text }, mode === 'voice' ? (payload ?? undefined) : undefined);
      haptic('success');
      setThanks(safeName(details.author));
      burst(80, theme);
      window.scrollTo(0, 0);
    } catch (e) {
      if (e instanceof RemoteError) return setError({ message: `${e.message}${/[.!?]$/.test(e.message) ? '' : '.'} Ta dédicace est toujours là.` });
      console.error(e);
      const full = e instanceof DOMException && e.name === 'QuotaExceededError';
      setError({ message: full ? "L'espace de stockage est plein : ta dédicace n'est pas encore sauvée. Libère de la place puis réessaie." : "Oups, la dédicace n'a pas pu être déposée. Elle est toujours là : réessaie." });
    } finally {
      setSaving(false);
    }
  };

  const nextGuest = () => {
    discard();
    setText('');
    setCaption('');
    setDetails(FRESH);
    setMode('voice');
    setThanks(null);
  };

  if (thanks !== null) {
    return (
      <>
        <Backdrop theme={theme} />
        <main className="thanks">
          <span className="thanks-emoji" aria-hidden>{details.emoji}</span>
          <h1><small>Merci</small>{thanks} !</h1>
          <p className="muted">{guest ? `Ta dédicace est en route vers le livre de ${event.name}.` : <>Ta dédicace rejoint le mur de {event.name}.<br />Passe le téléphone à la personne suivante.</>}</p>
          <Button icon={UserPlus} onClick={nextGuest}>{guest ? 'Laisser une autre dédicace' : 'Au suivant !'}</Button>
          {!guest && <Button variant="outline" onClick={() => navigate('mur', true)}>Voir le mur</Button>}
        </main>
      </>
    );
  }

  return (
    <>
      <Backdrop theme={theme} />
      <main className="record">
        <header className="record-top">
          {guest ? <Brand /> : <IconButton icon={X} label="Fermer" onClick={close} />}
          {!guest && <span>Nouvelle dédicace</span>}
          <span className="mood big" aria-hidden>{details.emoji}</span>
        </header>
        <h1><small>À toi de jouer</small>Pour {event.name}</h1>
        <div className="record-grid">
          <section className="stack">
            <Choice
              className="modes" legend="Type de dédicace" value={mode} onChange={switchMode}
              options={[
                { value: 'voice', label: 'Vocal', content: <span><MicVocal size={18} aria-hidden />Vocal</span> },
                { value: 'text', label: 'Petit mot', content: <span><Pencil size={18} aria-hidden />Petit mot</span> },
              ]}
            />
            {mode === 'voice' ? (
              <div className="panel studio" data-phase={phase}>
                <p className="status" role="status"><i aria-hidden />{STATUS[phase]}</p>
                <p className="chrono"><strong>{formatMs(elapsed)}</strong>{phase !== 'done' && <span>/ {formatMs(LIMITS.recordMs)}</span>}</p>
                <div className="studio-wave">
                  {phase === 'done' && voice
                    ? <Seekable id={PREVIEW} peaks={voice.info.peaks} durationMs={voice.info.durationMs} bars={LIVE_BARS} />
                    : <Bars values={[...Array.from({ length: LIVE_BARS - levels.length }, () => 0), ...levels]} progress={live ? 1 : 0} />}
                </div>
                <div className="studio-controls">
                  {(phase === 'idle' || phase === 'starting') && (
                    <button type="button" className="rec" aria-label="Commencer l'enregistrement" disabled={phase === 'starting'} onClick={start}><Mic size={32} aria-hidden /></button>
                  )}
                  {live && (
                    <>
                      <IconButton icon={Trash2} label="Effacer et recommencer" onClick={discard} />
                      <button type="button" className="rec" aria-label="Terminer l'enregistrement" onClick={() => void finish()}><Square size={25} fill="currentColor" aria-hidden /></button>
                      {phase === 'recording'
                        ? <IconButton icon={Pause} label="Mettre en pause" onClick={pause} />
                        : <IconButton icon={Play} label="Reprendre" onClick={resume} />}
                    </>
                  )}
                  {phase === 'done' && voice && <Preview blob={voice.blob} onError={() => setError({ message: 'La réécoute a échoué sur ce navigateur.' })} onRedo={discard} />}
                </div>
                {phase === 'idle' && (
                  <>
                    <p className="hint">Un souvenir, un vœu, une blague… 2 minutes max.</p>
                    <Button variant="link" icon={FileAudio} onClick={() => fileRef.current?.click()}>Importer un vocal reçu</Button>
                    <input ref={fileRef} type="file" accept="audio/*" hidden onChange={(e) => { void onFile(e.target.files?.[0]); e.target.value = ''; }} />
                  </>
                )}
                {phase === 'done' && (
                  <label className="caption-field">Une légende ? (facultatif)
                    <input className="input" value={caption} maxLength={LIMITS.caption} placeholder="Ma chanson ratée, juste pour toi" onChange={(e) => setCaption(e.target.value)} />
                  </label>
                )}
              </div>
            ) : (
              <>
                <TextArea inputRef={textRef} label="Un petit mot qui restera" rows={6} max={LIMITS.text} value={text} onChange={setText} placeholder="Écris ton plus beau souhait…" />
                <div className="starters">
                  <span className="label">Besoin d'un élan ?</span>
                  {STARTERS.map((s) => (
                    <button key={s} type="button" onClick={() => {
                      const next = `${text.trimEnd()}${text.trim() ? ' ' : ''}${s.replace(/…$/, ' ')}`;
                      setText(next.slice(0, LIMITS.text));
                      textRef.current?.focus();
                    }}>{s}</button>
                  ))}
                </div>
              </>
            )}
          </section>
          <section className="panel details">
            <DetailsFields theme={theme} value={details} onChange={setDetails} authorRef={authorRef} invalid={error?.field === 'author'} />
          </section>
        </div>
        <div className="record-foot">
          {error && <p className="error" role="alert"><CircleAlert size={19} aria-hidden />{error.message}</p>}
          <Button icon={PartyPopper} busy={saving} onClick={submit}>Déposer dans le livre d'or</Button>
        </div>
      </main>
      {leave && (
        <Confirm title="Abandonner cette dédicace ?" confirm="Abandonner" cancel="Continuer" onClose={() => setLeave(null)} onConfirm={() => { setGuard(null); setLeave(null); leave.go(); }}>
          Elle n'est pas encore déposée dans le livre : si tu pars maintenant, elle sera perdue.
        </Confirm>
      )}
    </>
  );
}

function Preview({ blob, onError, onRedo }: { blob: Blob; onError: () => void; onRedo: () => void }) {
  const { playing } = player.usePlayback(PREVIEW);
  const Icon = playing ? Pause : Play;
  return (
    <>
      <button type="button" className="rec small" aria-label={playing ? 'Mettre en pause la réécoute' : 'Réécouter mon vocal'} onClick={() => { player.toggle(PREVIEW, blob).catch(onError); }}>
        <Icon size={27} aria-hidden />
      </button>
      <Button variant="outline" icon={RotateCcw} onClick={onRedo}>Refaire</Button>
    </>
  );
}

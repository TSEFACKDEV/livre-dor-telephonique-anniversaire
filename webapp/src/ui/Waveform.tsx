import { Pause, Play } from 'lucide-react';
import { haptic } from '../lib/device';
import { formatMs, safeName } from '../lib/format';
import * as player from '../lib/player';
import type { GuestMessage } from '../lib/types';
import { resample } from '../lib/waveform';
import { attempt } from './toast';

export function Bars({ values, progress = 0 }: { values: readonly number[]; progress?: number }) {
  const layer = values.map((v, i) => <i key={i} style={{ height: `${Math.max(8, v * 100)}%` }} />);
  return (
    <div className="bars" aria-hidden>
      <div>{layer}</div>
      <div className="bars-played" style={{ clipPath: `inset(0 ${100 - progress * 100}% 0 0)` }}>{layer}</div>
    </div>
  );
}

export function Seekable({ id, peaks, durationMs, bars }: { id: string; peaks: readonly number[]; durationMs: number; bars: number }) {
  const { positionMs, playing } = player.usePlayback(id);
  const active = playing || positionMs > 0;
  return (
    <div className="seek">
      <Bars values={resample(peaks, bars)} progress={Math.min(1, positionMs / Math.max(1, durationMs))} />
      <input
        type="range" min={0} max={durationMs} step={100} value={Math.min(durationMs, positionMs)} disabled={!active}
        aria-label="Position dans le vocal" aria-valuetext={formatMs(positionMs)}
        onChange={(e) => player.seek(id, Number(e.target.value))}
      />
    </div>
  );
}

export function VoiceBar({ message, bars = 26 }: { message: GuestMessage; bars?: number }) {
  const { playing, positionMs } = player.usePlayback(message.id);
  const voice = message.voice;
  if (!voice) return null;
  const Icon = playing ? Pause : Play;
  return (
    <div className="voice">
      <button
        type="button" className="voice-btn" data-playing={playing}
        aria-label={`${playing ? 'Mettre en pause' : 'Écouter'} le vocal de ${safeName(message.author)}`}
        onClick={() => {
          haptic();
          void attempt(() => player.toggle(message.id), 'Ce vocal ne peut pas être lu sur cet appareil.');
        }}
      >
        <Icon size={19} aria-hidden />
      </button>
      <div className="voice-track">
        <Seekable id={message.id} peaks={voice.peaks} durationMs={voice.durationMs} bars={bars} />
        <div className="voice-time"><span>{positionMs > 0 ? formatMs(positionMs) : 'Écouter'}</span><span>{formatMs(voice.durationMs)}</span></div>
      </div>
    </div>
  );
}

import { levelsFromSamples, rmsToLevel, toPeaks } from './waveform';
import { LIMITS } from './types';
import type { VoicePayload } from './store';

// L'AAC d'abord : c'est le seul format lu partout, y compris sur les vieux iPhone.
const FORMATS = ['audio/mp4;codecs=mp4a.40.2', 'audio/webm;codecs=opus', 'audio/mp4', 'audio/webm', 'audio/ogg;codecs=opus'];
const SAMPLE_MS = 60;

export type RecorderErrorCode = 'insecure' | 'denied' | 'missing' | 'busy' | 'unsupported';

export class RecorderError extends Error {
  readonly code: RecorderErrorCode;
  constructor(code: RecorderErrorCode) {
    super(code);
    this.code = code;
  }
}

export interface RecorderEvents {
  onLevel(level: number, elapsedMs: number): void;
  /** Durée maximale atteinte ou micro coupé : il faut conclure. */
  onLimit(): void;
}

function toRecorderError(e: unknown): RecorderError {
  const name = e instanceof DOMException ? e.name : '';
  if (name === 'NotAllowedError' || name === 'SecurityError') return new RecorderError('denied');
  if (name === 'NotFoundError' || name === 'OverconstrainedError') return new RecorderError('missing');
  if (name === 'NotReadableError' || name === 'AbortError') return new RecorderError('busy');
  return new RecorderError('unsupported');
}

export class VoiceRecorder {
  private chunks: Blob[] = [];
  private levels: number[] = [];
  private accumulated = 0;
  private startedAt = 0;
  private timer: ReturnType<typeof setInterval> | undefined;

  private constructor(
    private readonly stream: MediaStream,
    private readonly media: MediaRecorder,
    private readonly context: AudioContext,
    private readonly analyser: AnalyserNode,
    private readonly events: RecorderEvents,
  ) {}

  static async start(events: RecorderEvents): Promise<VoiceRecorder> {
    if (!window.isSecureContext) throw new RecorderError('insecure');
    if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === 'undefined') {
      throw new RecorderError('unsupported');
    }
    // Créé avant toute attente, tant que le geste de l'utilisateur est valable.
    const context = new AudioContext();
    let stream: MediaStream | undefined;
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true, autoGainControl: true },
      });
      const mimeType = FORMATS.find((f) => MediaRecorder.isTypeSupported(f));
      const media = new MediaRecorder(stream, { audioBitsPerSecond: 96_000, ...(mimeType ? { mimeType } : {}) });
      const analyser = context.createAnalyser();
      analyser.fftSize = 2048;
      context.createMediaStreamSource(stream).connect(analyser);
      void context.resume();
      const recorder = new VoiceRecorder(stream, media, context, analyser, events);
      recorder.begin();
      return recorder;
    } catch (e) {
      stream?.getTracks().forEach((t) => t.stop());
      void context.close();
      throw toRecorderError(e);
    }
  }

  private begin(): void {
    this.media.addEventListener('dataavailable', (e) => {
      if (e.data.size > 0) this.chunks.push(e.data);
    });
    this.stream.getAudioTracks()[0]?.addEventListener('ended', () => this.events.onLimit());
    this.media.start(1000);
    this.run();
  }

  private run(): void {
    this.startedAt = performance.now();
    const buffer = new Float32Array(this.analyser.fftSize);
    this.timer = setInterval(() => {
      this.analyser.getFloatTimeDomainData(buffer);
      let sum = 0;
      for (const v of buffer) sum += v * v;
      const level = rmsToLevel(Math.sqrt(sum / buffer.length));
      this.levels.push(level);
      this.events.onLevel(level, this.elapsed);
      if (this.elapsed >= LIMITS.recordMs) this.events.onLimit();
    }, SAMPLE_MS);
  }

  private freeze(): void {
    if (this.timer === undefined) return;
    clearInterval(this.timer);
    this.timer = undefined;
    this.accumulated += performance.now() - this.startedAt;
  }

  get elapsed(): number {
    const live = this.timer === undefined ? 0 : performance.now() - this.startedAt;
    return Math.min(LIMITS.recordMs, this.accumulated + live);
  }

  pause(): void {
    if (this.media.state !== 'recording') return;
    this.media.pause();
    this.freeze();
  }

  resume(): void {
    if (this.media.state !== 'paused') return;
    this.media.resume();
    void this.context.resume();
    this.run();
  }

  async stop(): Promise<VoicePayload> {
    this.freeze();
    if (this.media.state !== 'inactive') {
      const stopped = new Promise<void>((resolve) => {
        this.media.addEventListener('stop', () => resolve(), { once: true });
      });
      this.media.stop();
      await stopped;
    }
    this.release();
    const mime = this.media.mimeType || this.chunks[0]?.type || 'audio/webm';
    return {
      blob: new Blob(this.chunks, { type: mime }),
      info: { durationMs: Math.round(this.elapsed), peaks: toPeaks(this.levels), mime },
    };
  }

  cancel(): void {
    this.freeze();
    if (this.media.state !== 'inactive') this.media.stop();
    this.release();
  }

  private release(): void {
    this.stream.getTracks().forEach((t) => t.stop());
    if (this.context.state !== 'closed') void this.context.close();
  }
}

/** Prépare un fichier audio existant (vocal reçu par messagerie, par exemple). */
export async function importVoice(file: File): Promise<VoicePayload> {
  if (file.size > LIMITS.importBytes) throw new Error('Ce fichier dépasse 25 Mo.');
  const context = new AudioContext();
  try {
    const decoded = await context.decodeAudioData(await file.arrayBuffer()).catch(() => {
      throw new Error("Ce fichier audio n'est pas lisible par ce navigateur.");
    });
    const durationMs = Math.round(decoded.duration * 1000);
    if (durationMs > LIMITS.importMs) throw new Error('Ce vocal dépasse 10 minutes.');
    if (durationMs < LIMITS.minRecordMs) throw new Error('Ce vocal est trop court.');
    const mime = file.type.startsWith('audio/') ? file.type : 'audio/mp4';
    return {
      blob: new Blob([file], { type: mime }),
      info: { durationMs, peaks: toPeaks(levelsFromSamples(decoded.getChannelData(0))), mime },
    };
  } finally {
    void context.close();
  }
}

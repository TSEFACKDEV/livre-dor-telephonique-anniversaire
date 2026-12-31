import { getState } from './store';

export const canVibrate = typeof navigator !== 'undefined' && 'vibrate' in navigator;

export function haptic(kind: 'light' | 'success' = 'light'): void {
  if (canVibrate && getState().haptics) navigator.vibrate(kind === 'success' ? [18, 40, 28] : 10);
}

export const reducedMotion = (): boolean =>
  window.matchMedia('(prefers-reduced-motion: reduce)').matches;

export function canShareFile(file: File): boolean {
  return typeof navigator.share === 'function' && navigator.canShare?.({ files: [file] }) === true;
}

export function download(file: File): void {
  const url = URL.createObjectURL(file);
  const a = document.createElement('a');
  a.href = url;
  a.download = file.name;
  document.body.append(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 60_000);
}

/** Garde l'écran allumé, y compris après un passage par une autre application. */
export function keepAwake(): () => void {
  let lock: WakeLockSentinel | null = null;
  let active = true;
  const acquire = async () => {
    if (!active || document.visibilityState !== 'visible' || !('wakeLock' in navigator)) return;
    try {
      lock = await navigator.wakeLock.request('screen');
      if (!active) void lock.release();
    } catch {
      // Batterie faible ou navigateur réticent : le mode soirée marche quand même.
    }
  };
  void acquire();
  document.addEventListener('visibilitychange', acquire);
  return () => {
    active = false;
    document.removeEventListener('visibilitychange', acquire);
    void lock?.release().catch(() => {});
  };
}

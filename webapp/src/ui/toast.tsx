import { useEffect, useRef, useSyncExternalStore, type ReactNode } from 'react';

interface Toast {
  key: number;
  message: string;
  icon?: ReactNode;
  action?: { label: string; run: () => void };
}

let current: Toast | null = null;
let timer: ReturnType<typeof setTimeout> | undefined;
let counter = 0;
const listeners = new Set<() => void>();

function publish(next: Toast | null): void {
  current = next;
  for (const l of listeners) l();
}

export function toast(message: string, options: { icon?: ReactNode; action?: Toast['action']; ms?: number } = {}): void {
  clearTimeout(timer);
  publish({ key: ++counter, message, icon: options.icon, action: options.action });
  timer = setTimeout(() => publish(null), options.ms ?? (options.action ? 7000 : 3600));
}

/** Exécute une action et signale clairement un échec au lieu de l'avaler. */
export async function attempt(work: () => Promise<unknown> | void, failure: string): Promise<boolean> {
  try {
    await work();
    return true;
  } catch (e) {
    console.error(e);
    const full = e instanceof DOMException && e.name === 'QuotaExceededError';
    toast(full ? "L'espace de stockage est plein : exporte puis efface un ancien livre." : failure);
    return false;
  }
}

export function ToastHost() {
  const t = useSyncExternalStore((l) => {
    listeners.add(l);
    return () => listeners.delete(l);
  }, () => current);
  const ref = useRef<HTMLDivElement>(null);
  const key = t?.key;
  useEffect(() => {
    const el = ref.current;
    if (!el?.showPopover) return;
    // Repasse au premier plan, même au-dessus d'une fenêtre modale.
    if (el.matches(':popover-open')) el.hidePopover();
    if (key) el.showPopover();
  }, [key]);
  return (
    <div ref={ref} popover="manual" className="toast-host" role="status" aria-live="polite">
      {t && (
        <div className="toast" key={t.key}>
          {t.icon}
          <span>{t.message}</span>
          {t.action && (
            <button type="button" onClick={() => { publish(null); t.action?.run(); }}>{t.action.label}</button>
          )}
        </div>
      )}
    </div>
  );
}

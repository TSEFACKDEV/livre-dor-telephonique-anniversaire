import { useSyncExternalStore } from 'react';

export const ROUTES = ['fete', 'mur', 'souvenirs', 'reglages', 'nouvelle', 'soiree', 'invite', 'hote'] as const;
export type Route = (typeof ROUTES)[number];

/** Renvoie `true` pour retenir l'utilisateur ; `leave` permet de partir ensuite. */
type Guard = (leave: () => void) => boolean;

/** Code du livre dans un lien d'invitation « #/i/… ». */
export const inviteCode = (): string | undefined => /^#\/i\/([a-z0-9]{6,20})$/.exec(window.location.hash)?.[1];

/** Lien privé de l'hôte « #/h/code.clé » : la clé reste après le #, elle n'est jamais envoyée dans l'adresse. */
export function hostLink(): { code: string; key: string } | undefined {
  const m = /^#\/h\/([a-z0-9]{6,20})\.([\w-]{43})$/.exec(window.location.hash);
  return m?.[1] && m[2] ? { code: m[1], key: m[2] } : undefined;
}

const parse = (): Route => inviteCode() ? 'invite' : hostLink() ? 'hote' : ROUTES.find((r) => r === window.location.hash.replace(/^#\/?/, '')) ?? 'fete';

let route: Route = parse();
let inAppSteps = 0;
let guard: Guard | null = null;
const listeners = new Set<() => void>();

function commit(next: Route): void {
  route = next;
  for (const l of listeners) l();
}

window.addEventListener('popstate', () => {
  const next = parse();
  if (next === route) return;
  if (guard?.(() => navigate(next, true))) {
    // Le bouton « retour » a déjà changé l'adresse : on la remet en place.
    window.history.pushState(null, '', `#/${route}`);
    return;
  }
  inAppSteps = Math.max(0, inAppSteps - 1);
  commit(next);
});

export function setGuard(next: Guard | null): void {
  guard = next;
}

export function navigate(next: Route, replace = false): void {
  if (next === route) return;
  if (guard?.(() => navigate(next, replace))) return;
  if (replace) window.history.replaceState(null, '', `#/${next}`);
  else {
    window.history.pushState(null, '', `#/${next}`);
    inAppSteps++;
  }
  commit(next);
}

/** Ferme un écran plein : retour réel si possible, sinon accueil. */
export function close(): void {
  const leave = () => {
    guard = null;
    if (inAppSteps > 0) window.history.back();
    else navigate('fete', true);
  };
  if (!guard?.(leave)) leave();
}

export function useRoute(): Route {
  return useSyncExternalStore((l) => {
    listeners.add(l);
    return () => listeners.delete(l);
  }, () => route);
}

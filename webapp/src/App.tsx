import { BookOpenText, House, Images, MicVocal, Settings, type LucideIcon } from 'lucide-react';
import { Component, useEffect, type ReactNode } from 'react';
import { haptic } from './lib/device';
import * as player from './lib/player';
import { startSync } from './lib/remote';
import { hostLink, inviteCode, navigate, useRoute, type Route } from './lib/router';
import { activeEvent, activeTheme, syncTheme, useApp } from './lib/store';
import { plural, safeName } from './lib/format';
import { GuestScreen } from './screens/Guest';
import { HomeScreen } from './screens/Home';
import { HostScreen } from './screens/Host';
import { MemoriesScreen } from './screens/Memories';
import { OnboardingScreen } from './screens/Onboarding';
import { PartyScreen } from './screens/Party';
import { RecordScreen } from './screens/Record';
import { SettingsScreen } from './screens/Settings';
import { WallScreen } from './screens/Wall';
import { Backdrop, Brand, Button } from './ui/kit';
import { toast, ToastHost } from './ui/toast';

const TABS: ReadonlyArray<{ route: Route; label: string; icon: LucideIcon }> = [
  { route: 'fete', label: 'Fête', icon: House },
  { route: 'mur', label: 'Le mur', icon: BookOpenText },
  { route: 'souvenirs', label: 'Souvenirs', icon: Images },
  { route: 'reglages', label: 'Réglages', icon: Settings },
];

function Dock({ route }: { route: Route }) {
  const tab = ({ route: r, label, icon: Icon }: (typeof TABS)[number]) => (
    <a
      key={r} href={`#/${r}`} aria-current={route === r ? 'page' : undefined}
      onClick={(e) => {
        e.preventDefault();
        haptic();
        navigate(r);
      }}
    >
      <Icon size={22} aria-hidden /><span>{label}</span>
    </a>
  );
  return (
    <nav className="dock" aria-label="Navigation principale">
      <Brand />
      {TABS.slice(0, 2).map(tab)}
      <button type="button" className="dock-mic" onClick={() => navigate('nouvelle')}>
        <MicVocal size={27} aria-hidden /><span>Laisser une dédicace</span>
      </button>
      {TABS.slice(2).map(tab)}
    </nav>
  );
}

function Root() {
  const route = useRoute();
  const code = route === 'invite' ? inviteCode() : undefined;
  const host = route === 'hote' ? hostLink() : undefined;
  if (host) return <HostScreen code={host.code} hostKey={host.key} />;
  return code ? <GuestScreen key={code} code={code} /> : <Shell />;
}

function Shell() {
  const state = useApp();
  const route = useRoute();
  const theme = activeTheme(state);
  const event = activeEvent(state);

  useEffect(syncTheme, [theme]);
  const ready = state.status === 'ready';
  useEffect(() => (ready ? startSync(
    (list) => toast(list.length === 1 ? `Nouvelle dédicace de ${safeName(list[0]?.author ?? '')} !` : `${plural(list.length, 'nouvelle dédicace', 'nouvelles dédicaces')} !`),
    () => toast('Le QR code de ce livre a expiré : crée-en un nouveau pour inviter.'),
  ) : undefined), [ready]);
  useEffect(() => {
    window.scrollTo(0, 0);
    return () => player.stop();
  }, [route, event?.id]);

  if (state.status === 'loading') return <div className="splash"><img src="./icons/glyph.svg" alt="Chargement de Souffle" width="120" height="120" /></div>;
  if (state.status === 'error') {
    return (
      <main className="splash">
        <h1>Le livre d'or ne s'ouvre pas</h1>
        <p className="muted">Ce navigateur bloque le stockage local (navigation privée, espace plein…). Rien n'a été effacé.</p>
        <Button onClick={() => window.location.reload()}>Réessayer</Button>
      </main>
    );
  }
  if (!event) return <OnboardingScreen />;
  if (route === 'nouvelle') return <RecordScreen key={event.id} event={event} theme={theme} />;
  if (route === 'soiree') return <PartyScreen event={event} theme={theme} />;
  return (
    <>
      <Backdrop theme={theme} />
      <div className="shell">
        <Dock route={route} />
        <main className="page" key={route}>
          {route === 'fete' && <HomeScreen event={event} theme={theme} />}
          {route === 'mur' && <WallScreen event={event} theme={theme} />}
          {route === 'souvenirs' && <MemoriesScreen event={event} theme={theme} />}
          {route === 'reglages' && <SettingsScreen event={event} />}
        </main>
      </div>
    </>
  );
}

class Boundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  override state = { failed: false };
  static getDerivedStateFromError() {
    return { failed: true };
  }
  override render() {
    if (!this.state.failed) return this.props.children;
    return (
      <main className="splash">
        <h1>Oups, un souffle de travers</h1>
        <p className="muted">Tes dédicaces sont en sécurité sur cet appareil. Recharge la page pour continuer.</p>
        <Button onClick={() => window.location.reload()}>Recharger</Button>
      </main>
    );
  }
}

export function App() {
  return <Boundary><Root /><ToastHost /></Boundary>;
}

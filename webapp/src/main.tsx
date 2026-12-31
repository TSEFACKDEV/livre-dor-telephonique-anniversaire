import { createRoot } from 'react-dom/client';
import { registerSW } from 'virtual:pwa-register';
import { App } from './App';
import { init } from './lib/store';
import './styles.css';
import { toast } from './ui/toast';

const update = registerSW({
  onNeedRefresh() {
    toast('Une nouvelle version de Souffle est prête.', { action: { label: 'Recharger', run: () => void update(true) }, ms: 20_000 });
  },
});

const root = document.getElementById('root');
if (!root) throw new Error('Racine absente');
createRoot(root).render(<App />);
void init();

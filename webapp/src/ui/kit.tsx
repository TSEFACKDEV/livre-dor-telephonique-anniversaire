import { LoaderCircle, X, type LucideIcon } from 'lucide-react';
import { useEffect, useId, useRef, type ButtonHTMLAttributes, type CSSProperties, type ReactNode } from 'react';
import { flagColors, type Theme } from '../lib/themes';

type ButtonProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  icon?: LucideIcon;
  variant?: 'primary' | 'outline' | 'danger' | 'link';
  busy?: boolean;
};

export function Button({ icon: Icon, variant = 'primary', busy = false, children, className = '', ...rest }: ButtonProps) {
  return (
    <button type="button" {...rest} className={`btn btn-${variant} ${className}`} aria-busy={busy} disabled={busy || rest.disabled}>
      {busy ? <LoaderCircle className="spin" size={19} aria-hidden /> : Icon && <Icon size={19} aria-hidden />}
      <span>{children}</span>
    </button>
  );
}

type IconButtonProps = ButtonHTMLAttributes<HTMLButtonElement> & { icon: LucideIcon; label: string; size?: number };

export function IconButton({ icon: Icon, label, size = 20, className = '', ...rest }: IconButtonProps) {
  return (
    <button type="button" {...rest} className={`icon-btn ${className}`} aria-label={label} title={label}>
      <Icon size={size} aria-hidden />
    </button>
  );
}

export function Pill({ icon: Icon, tone = 'ghost', children }: { icon?: LucideIcon; tone?: 'ghost' | 'sun' | 'accent' | 'ink'; children: ReactNode }) {
  return <span className={`pill pill-${tone}`}>{Icon && <Icon size={15} aria-hidden />}{children}</span>;
}

export function Brand() {
  return <span className="brand">Souffle<i aria-hidden /></span>;
}

/** Fenêtre modale native : feuille en bas sur mobile, boîte centrée sur grand écran. */
export function Sheet({ title, onClose, children, footer }: { title: string; onClose: () => void; children: ReactNode; footer?: ReactNode }) {
  const ref = useRef<HTMLDialogElement>(null);
  const id = useId();
  useEffect(() => {
    const el = ref.current;
    el?.showModal();
    return () => el?.close();
  }, []);
  return (
    <dialog
      ref={ref}
      className="sheet"
      aria-labelledby={id}
      onCancel={(e) => {
        if (e.target !== e.currentTarget) return;
        e.preventDefault();
        onClose();
      }}
      onPointerDown={(e) => {
        if (e.target === e.currentTarget) onClose();
      }}
    >
      <div className="sheet-body">
        <header className="sheet-head">
          <h2 id={id}>{title}</h2>
          <IconButton icon={X} label="Fermer" onClick={onClose} />
        </header>
        <div className="sheet-scroll">{children}</div>
        {footer && <footer className="sheet-foot">{footer}</footer>}
      </div>
    </dialog>
  );
}

export function Confirm({ title, children, confirm, cancel = 'Annuler', onConfirm, onClose }: {
  title: string; children: ReactNode; confirm: string; cancel?: string; onConfirm: () => void; onClose: () => void;
}) {
  return (
    <Sheet
      title={title}
      onClose={onClose}
      footer={<><Button variant="outline" onClick={onClose}>{cancel}</Button><Button variant="danger" onClick={onConfirm}>{confirm}</Button></>}
    >
      <p className="muted">{children}</p>
    </Sheet>
  );
}

export interface Option<T extends string | number> {
  value: T;
  label: string;
  content: ReactNode;
}

/** Groupe de boutons radio natifs : flèches du clavier et lecteurs d'écran inclus. */
export function Choice<T extends string | number>({ legend, options, value, onChange, className }: {
  legend: string; options: ReadonlyArray<Option<T>>; value: T; onChange: (v: T) => void; className: string;
}) {
  const name = useId();
  return (
    <fieldset className={`choice ${className}`}>
      <legend className="vh">{legend}</legend>
      {options.map((o) => (
        <label key={o.value} title={o.label}>
          <input type="radio" name={name} checked={o.value === value} onChange={() => onChange(o.value)} aria-label={o.label} />
          {o.content}
        </label>
      ))}
    </fieldset>
  );
}

export function Bunting({ theme, flags = 9 }: { theme: Theme; flags?: number }) {
  const colors = flagColors(theme);
  return (
    <div className="bunting" aria-hidden>
      <svg viewBox="0 0 100 20" preserveAspectRatio="none"><path d="M0 2Q50 34 100 2" vectorEffect="non-scaling-stroke" /></svg>
      {Array.from({ length: flags }, (_, i) => {
        const t = (i + 0.5) / flags;
        const style: CSSProperties = {
          left: `${t * 100}%`,
          top: `${2 + 64 * t * (1 - t)}px`,
          background: colors[i % colors.length],
          rotate: `${(0.5 - t) * 14}deg`,
        };
        return <i key={i} style={style} />;
      })}
    </div>
  );
}

const DOTS = Array.from({ length: 26 }, (_, i) => {
  // Suite quasi aléatoire mais stable : le décor ne saute pas d'un rendu à l'autre.
  const x = (i * 61.8034 + 7) % 100;
  const y = (i * 38.1966 + 13) % 100;
  return { x, y, shape: i % 4, color: i % 5, size: 6 + ((i * 7) % 8), turn: (i * 47) % 180 };
});

export function Backdrop({ theme, rain = false }: { theme: Theme; rain?: boolean }) {
  const colors = flagColors(theme);
  return (
    <div className="backdrop" aria-hidden>
      {DOTS.map((d, i) => (
        <i key={i} className={`dot dot-${d.shape}`} style={{ left: `${d.x}%`, top: `${d.y}%`, width: d.size, height: d.size, color: colors[d.color], rotate: `${d.turn}deg` }} />
      ))}
      {rain && DOTS.slice(0, 18).map((d, i) => (
        <i key={`r${i}`} className={`drop dot-${d.shape}`} style={{ left: `${d.y}%`, width: d.size + 3, height: d.size + 3, color: colors[d.color], animationDuration: `${11 + (i % 6) * 2}s`, animationDelay: `${-i * 1.7}s` }} />
      ))}
    </div>
  );
}

export function Star({ age }: { age: number }) {
  const points = Array.from({ length: 40 }, (_, i) => {
    const r = i % 2 ? 43 : 50;
    const a = (i * Math.PI) / 20;
    return `${(50 + r * Math.sin(a)).toFixed(2)},${(50 - r * Math.cos(a)).toFixed(2)}`;
  }).join(' ');
  return (
    <div className="star">
      <svg viewBox="0 0 100 100" aria-hidden><polygon points={points} /><circle cx="50" cy="50" r="35" /></svg>
      <strong>{age}</strong><span>{age > 1 ? 'ans' : 'an'}</span>
    </div>
  );
}

export function EmptyCard({ emoji, title, children, action }: { emoji: string; title: string; children: ReactNode; action: ReactNode }) {
  return (
    <div className="paper empty">
      <i className="tape" aria-hidden />
      <span className="empty-emoji" aria-hidden>{emoji}</span>
      <h3>{title}</h3>
      <p>{children}</p>
      {action}
    </div>
  );
}

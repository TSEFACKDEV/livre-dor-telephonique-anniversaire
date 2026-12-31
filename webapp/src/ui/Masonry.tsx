import { useLayoutEffect, useRef, type ReactNode } from 'react';

/**
 * Mosaïque à colonnes équilibrées. Les cartes gardent l'ordre chronologique dans
 * la page (clavier, lecteurs d'écran) ; seule leur position est calculée.
 */
export function Masonry({ children }: { children: ReactNode[] }) {
  const ref = useRef<HTMLUListElement>(null);
  useLayoutEffect(() => {
    const root = ref.current;
    if (!root) return;
    const place = () => {
      const width = root.clientWidth;
      if (!width) return;
      const gap = width < 560 ? 12 : 20;
      const columns = width < 560 ? (width < 290 ? 1 : 2) : Math.max(2, Math.floor((width + gap) / (270 + gap)));
      const column = (width - gap * (columns - 1)) / columns;
      const items = Array.from(root.children) as HTMLElement[];
      for (const item of items) item.style.width = `${column}px`;
      const heights = Array.from({ length: columns }, () => 0);
      const measured = items.map((item) => item.offsetHeight);
      items.forEach((item, i) => {
        const c = heights.indexOf(Math.min(...heights));
        item.style.transform = `translate(${c * (column + gap)}px, ${heights[c] ?? 0}px)`;
        heights[c] = (heights[c] ?? 0) + (measured[i] ?? 0) + gap + 12;
      });
      root.style.height = `${Math.max(0, ...heights)}px`;
    };
    place();
    const observer = new ResizeObserver(place);
    observer.observe(root);
    for (const item of root.children) observer.observe(item);
    return () => observer.disconnect();
  });
  return <ul className="masonry" ref={ref}>{children.map((c, i) => <li key={(c as { key?: string | null }).key ?? i}>{c}</li>)}</ul>;
}

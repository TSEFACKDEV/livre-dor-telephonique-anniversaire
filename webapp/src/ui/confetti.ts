import { reducedMotion } from '../lib/device';
import { activeTheme } from '../lib/store';
import { flagColors, type Theme } from '../lib/themes';

/** Explosion de confettis au-dessus de toute l'interface. */
export function burst(count = 80, theme: Theme = activeTheme()): void {
  if (reducedMotion()) return;
  const canvas = document.createElement('canvas');
  const ctx = canvas.getContext('2d');
  if (!ctx) return;
  const ratio = Math.min(2, window.devicePixelRatio || 1);
  const w = window.innerWidth;
  const h = window.innerHeight;
  canvas.className = 'burst';
  canvas.width = w * ratio;
  canvas.height = h * ratio;
  ctx.scale(ratio, ratio);
  document.body.append(canvas);
  const colors = flagColors(theme);
  const parts = Array.from({ length: count }, (_, i) => {
    const side = i % 2 ? 1 : -1;
    const angle = -Math.PI / 2 + side * Math.random() * 0.75;
    const speed = (0.75 + Math.random() * 0.65) * Math.min(1250, h * 1.35);
    return {
      x: w / 2 + side * w * 0.12, y: h * 0.72,
      vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed,
      size: 6 + Math.random() * 7, spin: (Math.random() - 0.5) * 14, turn: Math.random() * 6,
      color: colors[i % colors.length] ?? '#fff', shape: i % 3,
    };
  });
  const begin = performance.now();
  const life = 2.3;
  const draw = (now: number) => {
    const t = (now - begin) / 1000;
    ctx.clearRect(0, 0, w, h);
    if (t > life) return canvas.remove();
    ctx.globalAlpha = Math.min(1, (life - t) / 0.6);
    for (const p of parts) {
      ctx.save();
      ctx.translate(p.x + p.vx * t * 0.8, p.y + p.vy * t + 700 * t * t);
      ctx.rotate(p.turn + p.spin * t);
      ctx.fillStyle = p.color;
      ctx.beginPath();
      if (p.shape === 0) ctx.arc(0, 0, p.size * 0.5, 0, 7);
      else if (p.shape === 1) ctx.rect(-p.size * 0.7, -p.size * 0.35, p.size * 1.4 * Math.abs(Math.cos(t * 8 + p.turn)), p.size * 0.7);
      else {
        ctx.moveTo(0, -p.size * 0.6);
        ctx.lineTo(p.size * 0.6, p.size * 0.5);
        ctx.lineTo(-p.size * 0.6, p.size * 0.5);
      }
      ctx.fill();
      ctx.restore();
    }
    requestAnimationFrame(draw);
  };
  requestAnimationFrame(draw);
}

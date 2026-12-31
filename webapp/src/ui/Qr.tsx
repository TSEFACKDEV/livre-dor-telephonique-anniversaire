import qrcode from 'qrcode-generator';
import { useMemo } from 'react';

function matrix(text: string): { size: number; path: string } {
  const qr = qrcode(0, 'M');
  qr.addData(text);
  qr.make();
  const n = qr.getModuleCount();
  let path = '';
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (qr.isDark(y, x)) path += `M${x + 4} ${y + 4}h1v1h-1z`;
  return { size: n + 8, path };
}

/** Toujours sombre sur blanc, avec sa marge : c'est ce que les appareils photo lisent le mieux. */
export function Qr({ text, label }: { text: string; label: string }) {
  const { size, path } = useMemo(() => matrix(text), [text]);
  return <svg className="qr" viewBox={`0 0 ${size} ${size}`} role="img" aria-label={label} shapeRendering="crispEdges"><rect width={size} height={size} fill="#fff" /><path d={path} fill="#1a1038" /></svg>;
}

/** Affichette à imprimer ou à envoyer : prénom, QR code et consigne. */
export async function qrPoster(text: string, name: string): Promise<File> {
  await Promise.all([document.fonts.load('800 90px Fraunces', name), document.fonts.load('italic 600 50px Fraunces'), document.fonts.load('700 34px Manrope')]);
  const { size, path } = matrix(text);
  const canvas = document.createElement('canvas');
  canvas.width = 1080;
  canvas.height = 1440;
  const c = canvas.getContext('2d');
  if (!c) throw new Error('Canvas indisponible');
  c.fillStyle = '#fff';
  c.fillRect(0, 0, 1080, 1440);
  c.fillStyle = '#2B1A45';
  c.textAlign = 'center';
  c.font = 'italic 600 54px Fraunces, serif';
  c.fillText("Le livre d'or de", 540, 130);
  c.font = '800 104px Fraunces, serif';
  c.fillText(name, 540, 250, 960);
  const scale = Math.floor(860 / size);
  c.save();
  c.translate(540 - (size * scale) / 2, 300);
  c.scale(scale, scale);
  c.fill(new Path2D(path));
  c.restore();
  c.font = '700 42px Manrope, sans-serif';
  c.fillText('Scanne avec ton téléphone', 540, 1260);
  c.font = '600 36px Manrope, sans-serif';
  c.fillText('et laisse un vocal ou un petit mot', 540, 1318);
  const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, 'image/png'));
  if (!blob) throw new Error('Image vide');
  return new File([blob], 'qr-code-livre-dor.png', { type: 'image/png' });
}

import { createBackup, readBackup } from '../lib/backup';
import { fileSlug, plural, toDay } from '../lib/format';
import { collectBundle, mergeBundle } from '../lib/store';
import type { BirthdayEvent } from '../lib/types';
import { toast } from '../ui/toast';

export async function backupFile(event: BirthdayEvent): Promise<File> {
  const zip = await createBackup(await collectBundle(event.id));
  return new File([zip.slice()], `souffle-${fileSlug(event.name)}-${toDay(new Date())}.zip`, { type: 'application/zip' });
}

async function restore(file: File): Promise<void> {
  try {
    const bundle = await readBackup(new Uint8Array(await file.arrayBuffer()));
    const added = await mergeBundle(bundle);
    toast(added.events + added.messages === 0
      ? 'Cette sauvegarde est déjà dans tes livres.'
      : `Sauvegarde restaurée : ${plural(added.messages, 'dédicace ajoutée', 'dédicaces ajoutées')}.`);
  } catch (e) {
    console.error(e);
    toast(e instanceof DOMException && e.name === 'QuotaExceededError'
      ? "Pas assez d'espace sur cet appareil pour cette sauvegarde."
      : "Ce fichier n'est pas une sauvegarde Souffle valide.");
  }
}

export function pickBackup(): void {
  const input = document.createElement('input');
  input.type = 'file';
  input.accept = '.zip,application/zip';
  input.addEventListener('change', () => {
    const file = input.files?.[0];
    if (file) void restore(file);
  });
  input.click();
}

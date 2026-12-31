import 'fake-indexeddb/auto';
import { strToU8, zipSync } from 'fflate';
import { beforeAll, describe, expect, it, vi } from 'vitest';
import { createBackup, readBackup } from '../src/lib/backup';
import * as db from '../src/lib/db';
import * as store from '../src/lib/store';

const voice = () => ({
  blob: new Blob([new Uint8Array([1, 2, 3, 4])], { type: 'audio/webm;codecs=opus' }),
  info: { durationMs: 4200, peaks: [0.1, 1, 0.4], mime: 'audio/webm;codecs=opus' },
});
const event = (name: string) => ({ name, age: 30, date: '2026-12-30', themeId: 'jardin', hostMessage: '' });
const words = (author: string, text: string) => ({ author, text, emoji: '🎉', paperIndex: 1 });

describe('livre d\'or', () => {
  beforeAll(() => store.init());

  it('enregistre, relit et restaure tout, sons compris', async () => {
    const lea = await store.createEvent(event(' Léa '));
    expect(lea.name).toBe('Léa');
    const first = await store.addMessage(words('Maman', 'Bravo\n\n\n\nma puce'));
    expect(first.text).toBe('Bravo\n\nma puce');
    const sound = await store.addMessage(words('Marc', ''), voice());
    await store.updateMessage(first.id, { favorite: true });

    const snap = await db.loadAll();
    expect(snap.activeEventId).toBe(lea.id);
    expect(snap.messages).toHaveLength(2);
    expect(snap.messages.find((m) => m.id === sound.id)?.voice?.peaks).toEqual([0.1, 1, 0.4]);

    const zip = await createBackup(await store.collectBundle(lea.id));
    await store.deleteEvent(lea.id);
    expect(await db.getAudio(sound.id)).toBeUndefined();
    expect(store.activeEvent()).toBeUndefined();

    const bundle = await readBackup(zip);
    expect(await store.mergeBundle(bundle)).toEqual({ events: 1, messages: 2 });
    expect(await store.mergeBundle(bundle)).toEqual({ events: 0, messages: 0 });
    expect(new Uint8Array((await db.getAudio(sound.id))!.data)).toEqual(new Uint8Array([1, 2, 3, 4]));
    expect(store.activeEvent()?.name).toBe('Léa');
  });

  it('annule une suppression, son compris', async () => {
    const m = store.getState().messages.find((x) => x.voice)!;
    const undo = await store.deleteMessage(m.id);
    expect(await db.getAudio(m.id)).toBeUndefined();
    await undo();
    expect((await db.getAudio(m.id))?.data.byteLength).toBe(4);
  });

  it('sépare les livres', async () => {
    const papa = await store.createEvent(event('Papa'));
    expect(store.messagesOf(store.getState(), papa.id)).toHaveLength(0);
    await store.addMessage(words('Zoé', 'Coucou'));
    await store.deleteEvent(papa.id);
    expect(store.activeEvent()?.name).toBe('Léa');
    expect((await db.loadAll()).messages).toHaveLength(2);
  });

  it("n'annonce pas comme sauvée une dédicace qui ne l'est pas", async () => {
    const before = store.getState().messages.length;
    const spy = vi.spyOn(IDBObjectStore.prototype, 'put').mockImplementation(() => {
      throw new DOMException('plein', 'QuotaExceededError');
    });
    await expect(store.addMessage(words('Zoé', 'Perdu ?'))).rejects.toThrow('plein');
    spy.mockRestore();
    expect(store.getState().messages).toHaveLength(before);
  });
});

describe('sauvegardes étrangères', () => {
  const pack = (json: unknown) => zipSync({ 'livre.json': strToU8(JSON.stringify(json)) });
  it('rejette ce qui ne vient pas de Souffle', async () => {
    await expect(readBackup(strToU8('nope'))).rejects.toThrow();
    await expect(readBackup(pack({ format: 'autre' }))).rejects.toThrow('Format inconnu');
    await expect(readBackup(pack({ format: 'souffle-livre-dor', version: 1, events: [] }))).rejects.toThrow('Aucun livre');
  });
  it('borne et nettoie les valeurs', async () => {
    const b = await readBackup(pack({
      format: 'souffle-livre-dor', version: 1,
      events: [{ id: 'e', name: 'x'.repeat(99), age: 999, date: '2026-99-99', themeId: 'pirate' }],
      messages: [
        { id: 'a', eventId: 'e', text: 'ok', paperIndex: 77, createdAt: 9e99 },
        { id: 'b', eventId: 'inconnu', text: 'orphelin' },
        { id: 'c', eventId: 'e', text: '', audioFile: 'audio/absent.webm', voice: {} },
      ],
    }), 1000);
    expect(b.events[0]).toMatchObject({ age: 130, themeId: 'confetti', name: 'x'.repeat(24) });
    expect(b.messages).toHaveLength(1);
    expect(b.messages[0]).toMatchObject({ paperIndex: 4, createdAt: 1000, voice: null });
  });
});

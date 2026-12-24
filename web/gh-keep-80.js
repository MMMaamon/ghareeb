// Optional "stay signed in" for one browser. A record exists only after a
// member asks for it on the sign-in form. It is encrypted by a key that this
// browser can use but not export, so a copy of the stored text is not enough
// to open an account. Anyone using the unlocked device can still open it.
(() => {
  'use strict';
  const database = 'ghareeb-device', table = 'keep', record = 'session';
  const lifetime = 30 * 86400000;
  const encoder = new TextEncoder();
  const decoder = new TextDecoder('utf-8', {fatal: true});
  let queue = Promise.resolve();

  function done(request) {
    return new Promise((resolve, reject) => {
      request.onsuccess = () => resolve(request.result);
      request.onerror = () => reject(request.error);
    });
  }
  async function use(mode, action) {
    const opening = indexedDB.open(database, 1);
    opening.onupgradeneeded = () => opening.result.createObjectStore(table);
    const db = await done(opening);
    try {
      const change = db.transaction(table, mode);
      const finished = new Promise((resolve, reject) => {
        change.oncomplete = resolve;
        change.onabort = change.onerror = () => reject(change.error);
      });
      const result = await done(action(change.objectStore(table)));
      await finished;
      return result;
    } finally {
      db.close();
    }
  }
  const remove = () => use('readwrite', store => store.delete(record));

  function valid(value) {
    return value && typeof value.token === 'string' && /^[0-9a-f]{64}$/.test(value.token) &&
      typeof value.vault === 'string' && value.vault.length > 0 && value.vault.length <= 8192;
  }
  async function load() {
    const saved = await use('readonly', store => store.get(record));
    if (!saved) return null;
    try {
      if (!(saved.until > Date.now() && saved.until <= Date.now() + lifetime)) throw new Error();
      const plain = await crypto.subtle.decrypt({name: 'AES-GCM', iv: saved.iv}, saved.key, saved.box);
      const value = JSON.parse(decoder.decode(plain));
      if (!valid(value)) throw new Error();
      return value;
    } catch {
      await remove();
      return null;
    }
  }
  async function run({op, token, vault}) {
    if (op === 'load') return {value: await load()};
    if (op === 'save') {
      if (!valid({token, vault})) throw new Error();
      const key = await crypto.subtle.generateKey({name: 'AES-GCM', length: 256}, false, ['encrypt', 'decrypt']);
      const iv = crypto.getRandomValues(new Uint8Array(12));
      const box = await crypto.subtle.encrypt({name: 'AES-GCM', iv}, key,
        encoder.encode(JSON.stringify({token, vault})));
      await use('readwrite', store => store.put({key, iv, box, until: Date.now() + lifetime}, record));
      return {saved: true};
    }
    if (op === 'forget') {
      // A sign-out in an older tab must not remove a newer account's record.
      const current = await load();
      if (current?.token === token) await remove();
      return {};
    }
    throw new Error();
  }

  window.ghKeep80 = raw => {
    const next = queue.then(async () => {
      try { return JSON.stringify(await run(JSON.parse(raw))); }
      catch { return '{"error":true}'; }
    });
    queue = next;
    return next;
  };
})();

// The optional device session, with a small in-memory IndexedDB. No browser
// profile, network or account is used.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { webcrypto, randomBytes } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const vm = require('node:vm');
const { fixture, credentials } = require('./live_worker_fixture.cjs');
const source = readFileSync(join(__dirname, '..', 'web', 'gh-keep-80.js'), 'utf8');

function fakeStore() {
  const rows = new Map();
  let made = false;
  const later = (target, name) => setImmediate(() => target[name]?.());
  const answer = result => { const r = { result }; later(r, 'onsuccess'); return r; };
  return { rows, open() {
    const request = { result: {
      createObjectStore() { made = true; }, close() {},
      transaction() {
        const change = { objectStore: () => ({
          get: id => answer(rows.get(id)),
          put: (value, id) => answer(rows.set(id, value) && undefined),
          delete: id => answer(rows.delete(id) && undefined),
        }) };
        setImmediate(() => later(change, 'oncomplete'));
        return change;
      },
    } };
    setImmediate(() => { if (!made) request.onupgradeneeded(); request.onsuccess(); });
    return request;
  } };
}
function tab(indexedDB, clock = Date) {
  const window = {};
  vm.runInNewContext(source, { window, indexedDB, crypto: webcrypto, Date: clock,
    TextEncoder, TextDecoder, Uint8Array, setImmediate });
  return async (op, data) => JSON.parse(await window.ghKeep80(JSON.stringify({ op, ...data })));
}
const session = () => ({ token: randomBytes(32).toString('hex'), vault: JSON.stringify({ local: randomBytes(40).toString('hex') }) });

test('A new tab restores only what the member chose to keep, without readable secrets in storage', async () => {
  const db = fakeStore(), mine = session();
  assert.deepEqual(await tab(db)('load'), { value: null });
  assert.deepEqual(await tab(db)('save', mine), { saved: true });
  assert.deepEqual(await tab(db)('load'), { value: mine });
  const row = db.rows.get('session');
  assert.equal(row.key.extractable, false);
  await assert.rejects(webcrypto.subtle.exportKey('raw', row.key));
  assert.ok(!Buffer.from(row.box).toString('latin1').includes(mine.token));
  assert.deepEqual(Object.keys(row).sort(), ['box', 'iv', 'key', 'until']);
});

test('Signing out in an older tab never removes a newer account', async () => {
  const db = fakeStore(), before = session(), after = session();
  const a = tab(db), b = tab(db);
  await a('save', before);
  await b('save', after);
  await a('forget', { token: before.token });
  assert.deepEqual(await a('load'), { value: after });
  await b('forget', { token: after.token });
  assert.deepEqual(await a('load'), { value: null });
  assert.equal(db.rows.size, 0);
});

test('Expired, damaged and malformed records are removed and never signed in', async () => {
  const db = fakeStore(), mine = session();
  await tab(db)('save', mine);
  const month = class extends Date { static now() { return Date.now() + 31 * 86400000; } };
  assert.deepEqual(await tab(db, month)('load'), { value: null });
  assert.equal(db.rows.size, 0);
  await tab(db)('save', mine);
  new Uint8Array(db.rows.get('session').box)[3] ^= 1;
  assert.deepEqual(await tab(db)('load'), { value: null });
  assert.equal(db.rows.size, 0);
  for (const bad of [{ ...mine, token: 'x' }, { ...mine, vault: '' }, { token: mine.token }]) {
    assert.deepEqual(await tab(db)('save', bad), { error: true });
  }
  assert.deepEqual(await tab({ open() { throw new Error(); } })('load'), { error: true });
});

test('Only an explicit choice extends a server session, and recovery still ends it', async t => {
  const { client, db } = await fixture(t);
  const day = 86400000, login = credentials('stay');
  const left = async () => ((await db.prepare('SELECT MAX(expires_at) n FROM g48_sessions').first()).n - Date.now()) / day;
  const first = client();
  await first.account('register', login);
  assert.ok(Math.abs(await left() - 7) < .1);
  await client().account('login', { ...login, remember: 'yes' });
  assert.ok(Math.abs(await left() - 7) < .1);
  await client().account('login', { ...login, remember: true });
  assert.ok(Math.abs(await left() - 30) < .1);
  await client().recover(first.code, { username: login.username, password: 'Next!' + randomBytes(9).toString('hex') });
  assert.equal((await db.prepare('SELECT count(*) n FROM g48_sessions').first()).n, 0);
});

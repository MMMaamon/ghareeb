'use strict';

// Test the same standalone browser script in isolated tabs. No storage, HTTP
// client, network or server bindings are present in the VM.
const assert = require('node:assert/strict');
const {test} = require('node:test');
const {randomUUID, webcrypto} = require('node:crypto');
const {readFileSync} = require('node:fs');
const {join} = require('node:path');
const vm = require('node:vm');
const source = readFileSync(join(__dirname, '..', 'web', 'gh-vault-49.js'), 'utf8');
function tab(crypto = webcrypto) {
  const scope = vm.createContext({crypto, TextEncoder, TextDecoder});
  vm.runInContext(source, scope);
  return async (op, data) => JSON.parse(await scope.ghVault49(JSON.stringify({...data, op})));
}
const reject = action => assert.rejects(action, error => error.message === 'gh_vault');
const alter = hex => hex.slice(0, -1) + (hex.endsWith('0') ? '1' : '0');
const login = () => ({username: 'غريب_١', password: randomUUID()});
const thread = () => ({
  id: randomUUID(), sender: randomUUID(), recipient: randomUUID(),
  channel: randomUUID() + ':' + randomUUID(),
});
const example = 'كنت مُستعجل في حكمي. حقك عليّ. 🌱';

test('Independent tabs share a fingerprint and open authenticated Arabic messages both ways', async () => {
  const a = tab(), b = tab();
  const alice = await a('create', login());
  const bob = await b('create', {...login(), username: 'peer_1'});
  const fromA = {local: alice.local, peer: bob.vault.pub};
  const fromB = {local: bob.local, peer: alice.vault.pub};
  const safety = await a('fingerprint', fromA);
  assert.deepEqual(await b('fingerprint', fromB), safety);
  assert.match(safety.fingerprint, /^[A-F0-9]{4}( [A-F0-9]{4}){15}$/);

  const meta = thread();
  const {box} = await a('seal', {...fromA, ...meta, body: example});
  const second = await a('seal', {...fromA, ...meta, body: example});
  assert.notEqual(box, second.box);
  assert.match(box, /^[a-f0-9]+$/);
  assert.equal(box.length, 2 * (Buffer.byteLength(example) + 28));
  assert.deepEqual(await b('open', {...fromB, ...meta, box}), {body: example});
  assert.deepEqual(await a('open', {...fromA, ...meta, box}), {body: example});
  const reply = {sender: meta.recipient, recipient: meta.sender, channel: meta.channel, id: randomUUID()};
  const answer = '😊'.repeat(1200);
  const sent = await b('seal', {...fromB, ...reply, body: answer});
  assert.equal(sent.box.length, 9656);
  assert.deepEqual(await a('open', {...fromA, ...reply, ...sent}), {body: answer});
  await reject(a('seal', {...fromA, ...meta, body: answer + '!'}));
});

test('Changed message, direction, peer, channel or ID fails closed with no fallback to plaintext', async () => {
  const run = tab();
  const [a, b, c] = await Promise.all(['alice', 'bravo', 'charlie'].map(
    username => run('create', {...login(), username})));
  const meta = thread();
  const {box} = await run('seal', {...meta, local: a.local, peer: b.vault.pub, body: example});
  const receive = {...meta, box, local: b.local, peer: a.vault.pub};
  for (const change of [
    {id: randomUUID()}, {sender: randomUUID()}, {recipient: randomUUID()},
    {sender: meta.recipient, recipient: meta.sender},
    {channel: thread().channel}, {box: alter(box)}, {box: example}, {box: box.slice(2)},
    {local: c.local}, {peer: c.vault.pub}, {peer: b.vault.pub}, {peer: '04' + '00'.repeat(64)},
  ]) await reject(run('open', {...receive, ...change}));
  await reject(run('seal', {...receive, body: ' '}));
  await reject(run('seal', {...receive, body: 'invalid\ud800'}));
  await reject(run('seal', {...receive, local: 'null', body: example}));
  const stored = JSON.parse(a.local);
  await reject(run('fingerprint', {local: JSON.stringify({...stored, pub: c.vault.pub}), peer: b.vault.pub}));
  const pair = await run('fingerprint', receive);
  const other = await run('fingerprint', {...receive, peer: c.vault.pub});
  assert.notEqual(pair.fingerprint, other.fingerprint);
});

test('Password and recovery proofs stay separate from the client secrets and wrapped keys', async () => {
  const device = tab(), other = tab();
  const creds = {...login(), username: ' Home_1 '};
  const {vault, code, local, password} = await device('create', creds);
  const {pub, backup, wrapped, proof} = vault;
  assert.match(pub, /^04[a-f0-9]{128}$/);
  assert.match(password, /^[0-9a-f]{64}$/);
  assert.match(proof, /^[0-9a-f]{64}$/);
  assert.notEqual(proof, password);
  assert.notEqual(backup, wrapped);
  assert.match(code, /^[0-9a-f]{5}(-[0-9a-f]{5}){7}$/);
  const wire = JSON.stringify({password, vault});
  for (const secret of [creds.password, code, code.replaceAll('-', ''), local])
    assert.equal(wire.includes(secret), false);
  for (const secret of [creds.password, code, creds.username, password, proof])
    assert.equal(local.includes(secret), false);

  const username = 'home_1';
  assert.deepEqual(await other('credential', {...creds, username}), {password});
  assert.notDeepEqual(await other('credential', {...creds, username: 'home_2'}), {password});
  assert.deepEqual(await other('recoverProof', {
    username, code: code.toUpperCase().replaceAll('-', ' '),
  }), {proof});
  const unlocked = await other('unlock', {...creds, username, vault: {pub, wrapped}});
  assert.deepEqual(Object.keys(unlocked), ['local']);
  assert.notEqual(local, unlocked.local);
  await reject(other('unlock', {username, password: randomUUID(), vault}));
  await reject(other('unlock', {...creds, vault: {pub, wrapped: alter(wrapped)}}));
  await reject(other('unlock', {...creds, vault: {pub, wrapped: backup}}));
  await reject(other('recover', {...creds, vault, code: proof}));
  await reject(other('recover', {...creds, vault, code: alter(code)}));
  await reject(other('recover', {...creds, vault: {pub, backup: alter(backup)}, code}));
  await reject(other('recover', {...creds, vault: {pub, backup}, code, username: 'home_2'}));
});

test('Rotating the code and resetting the password preserves the message identity across devices', async () => {
  const a = tab(), b = tab(), fresh = tab();
  const creds = login(), {username} = creds;
  const previous = await a('create', creds);
  const peer = await b('create', {...login(), username: 'bravo'});
  const meta = thread();
  const envelope = await b('seal', {...meta, local: peer.local, peer: previous.vault.pub, body: example});
  const rotated = await a('rotate', {...creds, vault: previous.vault});
  assert.equal(rotated.vault.pub, previous.vault.pub);
  assert.equal(rotated.password, previous.password);
  assert.notEqual(rotated.vault.proof, previous.vault.proof);
  await reject(fresh('recover', {...creds, code: previous.code, vault: rotated.vault}));
  const password = randomUUID();
  const {pub, backup} = rotated.vault;
  const reset = await fresh('recover', {username, code: rotated.code, password, vault: {pub, backup}});
  assert.equal(reset.vault.pub, pub);
  assert.notEqual(reset.password, previous.password);
  assert.notEqual(reset.vault.proof, rotated.vault.proof);
  assert.deepEqual(await fresh('credential', {username, password}), {password: reset.password});
  await reject(fresh('unlock', {...creds, vault: reset.vault}));
  await reject(fresh('recover', {...creds, code: rotated.code, vault: reset.vault}));
  const unlocked = await tab()('unlock', {username, password, vault: reset.vault});
  for (const {local} of [previous, rotated, reset, unlocked]) {
    assert.deepEqual(await fresh('open', {...meta, local, peer: peer.vault.pub, ...envelope}), {body: example});
  }
});

test('No Web Crypto, unknown operations, or malformed account inputs produce only a generic error', async () => {
  const run = tab();
  await reject(tab(null)('create', login()));
  await reject(run('unknown', login()));
  await reject(run('create', {...login(), password: 'too-short'}));
  await reject(run('create', {...login(), username: ' bad name '}));
  await reject(run('recoverProof', {username: 'غريب', code: 'zzzzz'.repeat(8)}));
});

test('A revealed key opens one message, is the same for both people and never exposes the identity', async () => {
  const run = tab();
  const [a, b] = await Promise.all(['alice', 'bravo'].map(username => run('create', {...login(), username})));
  const meta = thread(), next = {...meta, id: randomUUID()};
  const mine = {local: a.local, peer: b.vault.pub}, theirs = {local: b.local, peer: a.vault.pub};
  const {box} = await run('seal', {...mine, ...meta, body: example});
  const {key} = await run('reveal', {...theirs, ...meta});
  assert.match(key, /^[0-9a-f]{64}$/);
  assert.deepEqual(await run('reveal', {...mine, ...meta}), {key});
  assert.notEqual((await run('reveal', {...theirs, ...next})).key, key);
  const aad = new TextEncoder().encode(JSON.stringify(['ghareeb-vault-v1', 'message',
    [a.vault.pub, b.vault.pub].sort(), meta.channel, meta.sender, meta.recipient, meta.id]));
  const open = async (sealed, extra) => {
    const raw = Buffer.from(sealed, 'hex');
    const secret = await webcrypto.subtle.importKey('raw', Buffer.from(key, 'hex'), 'AES-GCM', false, ['decrypt']);
    return Buffer.from(await webcrypto.subtle.decrypt({name: 'AES-GCM', iv: raw.subarray(0, 12), additionalData: extra},
      secret, raw.subarray(12))).toString();
  };
  assert.equal(await open(box, aad), example);
  const other = await run('seal', {...mine, ...next, body: example});
  await assert.rejects(open(other.box, aad));
  await reject(run('reveal', {...theirs, ...meta, id: 'x'}));
});

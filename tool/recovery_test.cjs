// Local Worker and in-memory SQLite only. No live requests or saved credentials.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomBytes, randomUUID, createHmac, pbkdf2Sync } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const hex = (n = 32) => randomBytes(n).toString('hex');
async function makeVault(pub) {
  // The server verifies the public point. The two encrypted wraps are opaque.
  if (!pub) {
    const pair = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits']);
    pub = Buffer.from(await crypto.subtle.exportKey('raw', pair.publicKey)).toString('hex');
  }
  return { pub, wrapped: hex(166), backup: hex(166), proof: hex() };
}

async function setup(t) {
  const { request, db } = await fixture(t);
  async function call(op, payload, status = 200, token) {
    const headers = {
      'Content-Type': 'application/json', 'X-Ghareeb': '1',
      'CF-Connecting-IP': '192.0.2.16', 'Sec-Fetch-Site': 'same-origin',
    };
    if (token) headers['X-Ghareeb-Session'] = token;
    const res = await request('/api/account', {
      method: 'POST', headers, body: JSON.stringify({ op, ...payload }),
    });
    assert.equal(res.status, status, op);
    assert.match(res.headers.get('Cache-Control') ?? '', /no-store/);
    const result = await res.json();
    if (status === 200) assert.equal(result.ok, true);
    else assert.deepEqual(Object.keys(result), ['error']);
    return result;
  }
  const active = async token => {
    const res = await request('/api/community', { headers: { 'X-Ghareeb-Session': token } });
    assert.equal(res.status, 200);
    return (await res.json()).signedIn;
  };
  const username = 'قارئ_' + hex(6), password = hex();
  const vault = await makeVault();
  const login = { username, password };
  const register = { ...login, vault };
  const start = { username, proof: vault.proof };
  const finish = { ...start, password: hex(), vault: await makeVault(vault.pub) };
  return { username, password, db, call, active, vault, login, register, start, finish };
}

test('Vault registration requires two opaque wraps and a valid public key', async t => {
  const { db, call, register, login, vault } = await setup(t);
  await call('register', login, 400);
  await call('register', { ...register, password: 'plaintext-not-supported' }, 400);
  for (const patch of [
    { pub: '04' + '00'.repeat(64) }, { wrapped: 'bad' }, { backup: vault.wrapped },
    { proof: login.password }, { proof: '123456' }, { backup: hex(257) },
  ]) await call('register', { ...register, vault: { ...vault, ...patch } }, 400);
  const result = await call('register', register);
  assert.deepEqual(Object.keys(result).sort(), ['ok', 'token', 'vault']);
  assert.deepEqual(Object.keys(result.vault).sort(), ['pub', 'wrapped']);
  assert.ok(result.vault.pub === vault.pub && result.vault.wrapped === vault.wrapped);
  const stored = JSON.stringify(await db.prepare('SELECT * FROM g48_accounts').all());
  for (const secret of [login.username, login.password, vault.proof, result.token]) {
    assert.ok(!stored.includes(secret), 'Account row contains a raw credential');
  }
});

test('Recovery preserves key identity, rotates code and revokes every earlier session', async t => {
  const { call, active, login, register, start, finish } = await setup(t);
  const a = await call('register', register), b = await call('login', login);
  const wrong = await call('recoverStart', { ...start, proof: hex() }, 401);
  const unknown = await call('recoverStart', { ...start, username: 'missing' }, 401);
  assert.deepEqual(wrong, unknown);
  const answer = await call('recoverStart', start);
  assert.deepEqual(Object.keys(answer).sort(), ['ok', 'vault']);
  assert.deepEqual(Object.keys(answer.vault).sort(), ['backup', 'pub']);
  assert.ok(answer.vault.backup === register.vault.backup && answer.vault.pub === register.vault.pub);
  await call('recoverFinish', { ...finish, proof: hex() }, 401);
  await call('recoverFinish', { ...finish, vault: await makeVault() }, 401);
  await call('recoverFinish', { ...finish, vault: register.vault }, 401);
  assert.ok(await active(a.token) && await active(b.token));
  assert.deepEqual(await call('recoverFinish', finish), { ok: true });
  assert.equal(await active(a.token), false);
  assert.equal(await active(b.token), false);
  await call('login', login, 401);
  const next = { username: login.username, password: finish.password };
  const fresh = await call('login', next);
  assert.ok(fresh.vault.pub === register.vault.pub && fresh.vault.wrapped === finish.vault.wrapped);
  await call('recoverStart', start, 401);
  await call('recoverFinish', finish, 401);
  assert.ok(await active(fresh.token), 'A replay revoked the new login');
  const rotated = await call('recoverStart', { username: login.username, proof: finish.vault.proof });
  assert.ok(rotated.vault.backup === finish.vault.backup);
  await call('closeEmpty', next, 200, fresh.token);
  assert.equal(await active(fresh.token), false);
});

test('Replacing a lost code requires both the active account and current credential', async t => {
  const { call, active, login, register, start, finish } = await setup(t);
  const a = await call('register', register);
  const b = await call('register', { username: 'another', password: hex(), vault: await makeVault() });
  const rotate = { ...login, vault: finish.vault };
  await call('rotate', rotate, 401);
  await call('rotate', rotate, 401, b.token);
  await call('rotate', { ...rotate, password: hex() }, 401, a.token);
  await call('rotate', { ...rotate, vault: await makeVault() }, 401, a.token);
  await call('rotate', rotate, 200, a.token);
  assert.ok(await active(a.token));
  const again = await call('login', login);
  assert.ok(again.vault.wrapped === register.vault.wrapped);
  await call('recoverStart', start, 401);
  const result = await call('recoverStart', { ...start, proof: finish.vault.proof });
  assert.ok(result.vault.backup === finish.vault.backup);
});

test('Recovery throttling does not lock normal sign-in', async t => {
  const { call, login, register, start } = await setup(t);
  await call('register', register);
  for (let i = 0; i < 12; ++i) await call('recoverStart', { ...start, proof: hex() }, 401);
  await call('recoverStart', start, 429);
  await call('login', login);
});

test('A sign-in verified before a concurrent reset cannot mint a session afterwards', async t => {
  const { call, db, login, register, finish } = await setup(t);
  await call('register', register);
  // Stop the local login just before its batch, after verifying the password.
  const original = db.batch.bind(db);
  let entered = false;
  t.mock.method(db, 'batch', async queries => {
    if (!entered) {
      entered = true;
      await call('recoverFinish', finish);
    }
    return original(queries);
  });
  await call('login', login, 401);
  assert.ok(entered);
  assert.equal((await db.prepare('SELECT count(*) AS n FROM g48_sessions').first()).n, 0);
});

test('An existing password-only account can initialize a vault exactly once', async t => {
  const { call, db, register, login } = await setup(t);
  // Construct an account in the documented previous schema using the fixture key.
  const mac = value => createHmac('sha256', 'locally-generated-example-for-testing-only-00000000')
    .update(value).digest('hex');
  const salt = hex(16), previousPassword = hex(16);
  const verifier = mac(pbkdf2Sync(previousPassword, 'ghareeb/password/v1/' + salt, 100000, 32, 'sha256'));
  await db.prepare('INSERT INTO g48_accounts(id,login_key,salt,verifier,rounds,created_at) VALUES(?,?,?,?,?,?)')
    .bind(randomUUID(), mac('login/v1/' + login.username), salt, verifier, 100000, Date.now()).run();
  await call('upgrade', { ...register, previousPassword: hex(16) }, 401);
  await call('upgrade', { ...register, previousPassword });
  await call('upgrade', { ...register, previousPassword: login.password }, 401);
  const result = await call('login', login);
  assert.ok(result.vault.pub === register.vault.pub);
});

test('A failed reset batch retains the original password, sessions and recovery code', async t => {
  const { db, call, register, login, active, start, finish } = await setup(t);
  const a = await call('register', register);
  // Simulate a transaction failure after updating the credential, so rollback
  // must undo the update and the subsequent session revocation together.
  const original = db.batch.bind(db);
  const fault = t.mock.method(db, 'batch', queries => original([
    ...queries, { execute() { throw new Error('Simulated unavailable storage'); } },
  ]));
  await call('recoverFinish', finish, 503);
  fault.mock.restore();
  assert.ok(await active(a.token));
  await call('login', login);
  await call('recoverStart', start);
  await call('recoverFinish', finish);
  assert.equal(await active(a.token), false);
});

test('Someone who forgot a password can recover immediately after repeated sign-in errors', async t => {
  const { call, register, login, start, finish } = await setup(t);
  await call('register', register);
  for (let i = 0; i < 12; ++i) await call('login', { ...login, password: hex() }, 401);
  await call('login', login, 429);
  await call('recoverStart', start);
  await call('recoverFinish', finish);
  await call('login', { username: login.username, password: finish.password });
});

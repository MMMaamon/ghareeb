// Private conversations inside a report. Synthetic members and words only.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const help = (user, task, args = {}, status = 200) => user.submit({ op:'safety67', choice:'help75', task, ...args }, status);
const report = (user, peer, message, thread, more = {}, status = 200) => help(user, 'create', { id:randomUUID(),
  scope:'direct', reason:'abuse', message, peer:peer.id, ...(thread ? { thread, disclose:true } : {}), ...more }, status);

async function pair(f) {
  const a = await f.member('abuser'), b = await f.member('reporter'), owner = await f.member('owner');
  await a.follow(b); await b.follow(a);
  f.admin(owner.id);
  const say = async (from, to, body) => { const id = randomUUID(); await from.direct(to, 'send', { id, body }); return id; };
  return { a, b, owner, say };
}

test('A report opens only the messages the reporter hands over, checked against the stored envelopes', async t => {
  const f = await fixture(t), { a, b, owner, say } = await pair(f);
  await say(a, b, 'كلام قديم مش داخل في البلاغ');
  await say(b, a, 'ممكن تسيبني في حالي؟');
  const bad = await say(a, b, 'لو ما ردّتش هزعّلك');
  await say(b, a, 'رسالة بعد البلاغ');
  const thread = await b.read(a);
  const by = Object.fromEntries(await Promise.all(thread.messages.map(async m => [m.id, m])));
  const [later, hit, before] = thread.messages;
  assert.equal(hit.id, bad);

  const keys = [await b.reveal(thread, by[bad]), await b.reveal(thread, before)];
  // The key of one message opens no other, and the reported message must open.
  await report(b, a, bad, [{ id:bad, key:keys[1].key }], {}, 400);
  await report(b, a, bad, [{ id:bad }], {}, 400);
  await report(b, a, bad, [keys[1]], {}, 400);
  await report(b, a, bad, keys, { disclose:undefined }, 400);
  await report(b, a, bad, keys, { copy:'نص تاني' }, 400);
  await report(b, a, bad, [{ ...keys[0], text:'نص مكتوب باليد' }], {}, 400);
  // Someone outside the conversation has nothing to report with those keys.
  await report(owner, a, bad, keys, {}, 404);

  const id = randomUUID();
  assert.equal((await owner.board()).safety67.help84, 0);
  await report(b, a, bad, keys, { id });
  await report(b, a, bad, keys, { id });
  const board = await owner.board();
  assert.equal(board.safety67.help84, 1);
  assert.ok(!JSON.stringify(board).includes('هزعّلك'));
  assert.equal((await a.board()).safety67.help84, undefined);

  const seen = await help(owner, 'read', { id, queue:true });
  assert.deepEqual(seen.thread.map(m => [m.who, m.text, m.hit === true]),
    [['reporter', 'ممكن تسيبني في حالي؟', false], ['reported', 'لو ما ردّتش هزعّلك', true]]);
  const text = JSON.stringify(seen);
  for (const hidden of [a.id, b.id, keys[0].key, later.id]) assert.ok(!text.includes(hidden));
  const stored = (await f.db.prepare("SELECT data FROM g72_items WHERE kind='support75'").first()).data;
  for (const k of keys) assert.ok(!stored.includes(k.key), 'A key is used once and never kept');
  // The person who was reported can't read it, as a member or as a reviewer.
  await help(a, 'read', { id }, 404);
  f.admin(owner.id, a.id);
  await help(a, 'read', { id, queue:true }, 404);
  assert.equal((await a.board()).safety67.help84, 0);

  // Closing the case removes the words and keeps the answer.
  await help(owner, 'resolve', { id, queue:true, answer:'اتراجع البلاغ' });
  assert.equal((await help(owner, 'read', { id, queue:true })).thread, undefined);
  assert.equal((await help(b, 'read', { id })).answer, 'اتراجع البلاغ');
  assert.ok(!(await f.db.prepare("SELECT data FROM g72_items WHERE kind='support75'").first()).data.includes('هزعّلك'));
  assert.equal((await owner.board()).safety67.help84, 0);
});

test('A message left out in the middle is marked, later ones never count, and words can be taken back', async t => {
  const f = await fixture(t), { a, b, owner, say } = await pair(f);
  for (const body of ['واحد من الأول', 'اتنين في النص', 'تلاتة هنا البلاغ', 'أربعة بعد كده']) await say(a, b, body);
  const thread = await b.read(a), [four, three, , one] = thread.messages;
  const keys = [await b.reveal(thread, three), await b.reveal(thread, one), await b.reveal(thread, four)];
  const id = randomUUID();
  await report(b, a, three.id, keys, { id });
  const seen = (await help(owner, 'read', { id, queue:true })).thread;
  assert.deepEqual(seen.map(m => m.text ?? m.missing), ['واحد من الأول', true, 'تلاتة هنا البلاغ']);
  assert.deepEqual((await help(b, 'read', { id })).thread, seen);
  await help(b, 'revoke', { id });
  assert.equal((await help(owner, 'read', { id, queue:true })).thread, undefined);
  await help(b, 'revoke', { id }, 404);
  // Without any words the report still arrives, as before.
  const quiet = randomUUID();
  await report(b, a, four.id, undefined, { id:quiet });
  assert.equal((await help(owner, 'read', { id:quiet, queue:true })).thread, undefined);
});

test('At most twenty messages of context, and the queue separates private reports from help', async t => {
  const f = await fixture(t), { a, b, owner, say } = await pair(f);
  for (let i = 0; i < 24; i++) await say(i % 2 ? a : b, i % 2 ? b : a, 'رسالة رقم ' + String(i).padStart(2, '0') + ' هنا');
  const thread = await b.read(a), last = thread.messages[0];
  const keys = await Promise.all(thread.messages.slice(0, 22).map(m => b.reveal(thread, m)));
  await report(b, a, last.id, keys, {}, 400);
  const id = randomUUID();
  await report(b, a, last.id, keys.slice(0, 21), { id });
  const seen = (await help(owner, 'read', { id, queue:true })).thread;
  assert.equal(seen.length, 21);
  assert.ok(seen.every(m => m.text) && seen.at(-1).hit);
  await help(b, 'create', { id:randomUUID(), scope:'support', reason:'idea', note:'اقتراح صغير' });
  const list = part => help(owner, 'list', { queue:true, part });
  assert.deepEqual((await list('private')).items.map(r => r.scope), ['direct']);
  assert.deepEqual((await list('support')).items.map(r => r.scope), ['support']);
  await help(owner, 'list', { queue:true, part:'other' }, 400);
  await help(b, 'list', { part:'private' }, 400);
  const panel = await owner.submit({ op:'safety67', choice:'owner83', action:'view' });
  assert.deepEqual([panel.attention.private, panel.attention.support], [1, 1]);
  assert.ok(panel.attention.privateSince);
  assert.ok(!JSON.stringify(panel).includes('رسالة رقم'));
});

test('A group report names nobody and opens only the reporter’s own copies', async t => {
  const f = await fixture(t);
  const a = await f.member('writer'), b = await f.member('reporter'), c = await f.member('third'), owner = await f.member('owner');
  f.admin(owner.id);
  const tie = (u, action, args) => u.submit({ op:'ties67', action, ...args });
  const audience = [];
  for (const u of [b, c]) {
    await a.follow(u); await u.follow(a);
    await tie(a, 'request', { member:u.id });
    const link = (await a.board()).ties67.peers.find(p => p.member === u.id || p.id === u.id)?.link ?? (await u.board()).ties67.peers[0].link;
    await tie(u, 'accept', { member:a.id, link });
    audience.push({ member:u.id, link });
  }
  const room = randomUUID();
  await tie(a, 'create', { id:room, mode:'group', audience, text:'أصحاب الشغل' });
  await tie(b, 'join', { room }); await tie(c, 'join', { room });
  const space = async u => (await u.board()).ties67.rooms[0];
  const send = async (u, body) => { const id = randomUUID(); await tie(u, 'send', await u.sealGroup(await space(u), { id, body })); return id; };
  await send(b, 'كلامي أنا في المجموعة'); await send(c, 'كلام عضو تاني خالص');
  const bad = await send(a, 'إهانة قدّام الناس كلها');
  const view = await space(b);
  const keys = await Promise.all(view.lines.map(line => b.revealGroup(view, line)));
  const id = randomUUID(), fields = { id, scope:'group', reason:'abuse', message:bad, room, peer:a.id, disclose:true };
  // The third member's own copy is sealed with another key.
  const other = await space(c), foreign = await c.revealGroup(other, other.lines.find(l => l.id === bad));
  await help(b, 'create', { ...fields, thread:[foreign] }, 400);
  await help(b, 'create', { ...fields, thread:keys });
  const seen = await help(owner, 'read', { id, queue:true });
  assert.deepEqual(seen.thread.map(m => [m.who, m.text]), [['reporter', 'كلامي أنا في المجموعة'],
    [1, 'كلام عضو تاني خالص'], ['reported', 'إهانة قدّام الناس كلها']]);
  for (const u of [a, b, c]) assert.ok(!JSON.stringify(seen).includes(u.id));
});

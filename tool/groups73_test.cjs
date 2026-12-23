// From the browser vault through the authenticated Worker to SQLite and back.
// These fixtures use independent local browser credentials and no network.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

const act = (viewer, action, args, status) => viewer.submit({ op: 'ties67', action, ...args }, status);
const space = async (viewer, room) => (await viewer.board()).ties67.rooms.find(r => r.id === room);
const join = (viewer, room) => act(viewer, 'join', { room });
async function invite(host, peers) {
  const audience = [];
  for (const person of peers) {
    await host.follow(person);
    await person.follow(host);
    await act(host, 'request', { member: person.id });
    const { link } = (await host.board()).ties67.peers.find(p => p.member === person.id);
    await act(person, 'accept', { member: host.id, link });
    audience.push({ link, member: person.id });
  }
  const id = randomUUID();
  await act(host, 'create', { id, mode: 'group', audience, text: 'نسمع بعض' });
  return id;
}
const copy = (envelope, member) => envelope.boxes.find(b => b.member === member.id).box;

test('private group copies require an exact live roster and never reveal earlier turns to new members', async t => {
  const { db, member } = await fixture(t);
  const a = await member('firstgroup'), b = await member('secondgroup');
  const c = await member('thirdgroup'), outsider = await member('othergroup');
  const room = await invite(a, [b, c]);
  await join(b, room);
  const initial = await space(a, room);
  assert.deepEqual(initial.keys, [{ member: a.id, pub: a.pub }, { member: b.id, pub: b.pub }]);
  const message = { id: randomUUID(), body: 'ساعدني لما سألني محتاج إيه قبل ما ينصحني' };
  const envelope = await a.sealGroup(initial, message);
  const [own, peer] = envelope.boxes;
  await act(a, 'send', { room, id: message.id, body: 'رسالة من عميل قديم' }, 400);
  await act(a, 'send', { ...envelope, body: 'نص خارج التشفير' }, 400);
  await act(a, 'send', { ...envelope, boxes: [own] }, 409);
  await act(a, 'send', { ...envelope, boxes: [peer, peer] }, 400);
  await act(a, 'send', { ...envelope, boxes: [own, { ...peer, member: c.id }] }, 409);
  await act(a, 'send', { ...envelope, boxes: [own, { ...peer, box: own.box }] }, 400);
  await act(a, 'send', { ...envelope, boxes: [own, { ...peer, box: 'zz' }] }, 400);
  await act(a, 'send', { ...envelope, boxes: [own, { ...peer, text: 'نص' }] }, 400);
  await act(c, 'send', envelope, 403);
  await act(outsider, 'send', envelope, 404);
  assert.deepEqual((await space(a, room)).lines, []);
  await act(a, 'send', envelope);
  await act(a, 'send', envelope);
  const changed = await a.sealGroup(initial, { ...message, body: 'كلمات مختلفة' });
  await act(a, 'send', changed, 409);
  for (const user of [a, b]) {
    const view = await space(user, room);
    assert.equal(view.lines.length, 1);
    const [line] = view.lines;
    assert.equal(line.box, copy(envelope, user));
    assert.equal(line.canReply, true);
    assert.equal(await user.openGroup(view, line), message.body);
    assert.ok(!JSON.stringify(await user.board()).includes(copy(envelope, user === b ? a : b)));
  }
  for (const user of [c, outsider]) {
    const data = JSON.stringify(await user.board());
    for (const value of [message.id, a.pub, b.pub, own.box, peer.box, initial.epoch]) assert.ok(!data.includes(value));
  }
  const rows = (await db.prepare('SELECT * FROM g72_items').all()).results;
  assert.ok(!JSON.stringify(rows).includes(message.body));
  assert.equal(rows.filter(r => r.kind === 'tiesParcel').length, 2);
  await join(c, room);
  const later = await space(c, room);
  assert.notEqual(initial.epoch, later.epoch);
  assert.deepEqual(later.lines, []);
  assert.equal((await space(b, room)).lines[0].canReply, false);
  const stale = await a.sealGroup(initial, { id: randomUUID(), body: 'اتغيرت قائمة الناس' });
  await act(a, 'send', stale, 409);
  const hiddenParent = await c.sealGroup(later, { id: randomUUID(), reply: message.id, body: 'رد غير متاح' });
  await act(c, 'send', hiddenParent, 404);
  const next = await c.sealGroup(later, { id: randomUUID(), body: 'بتتعاملوا إزاي مع اختلاف الآراء؟' });
  await act(c, 'send', { ...next, epoch: initial.epoch }, 409);
  await act(c, 'send', next);
  const current = await space(b, room);
  const answer = await b.sealGroup(current, { id: randomUUID(), body: 'بفهم وجهة النظر الأول', reply: next.id });
  await act(b, 'send', answer);
  const joined = await space(c, room);
  assert.deepEqual(joined.lines.map(l => l.id), [next.id, answer.id]);
  assert.equal(await c.openGroup(joined, joined.lines[1]), 'بفهم وجهة النظر الأول');
  await act(c, 'leave', { room });
  assert.equal(await space(c, room), undefined);
  const after = await space(b, room);
  assert.notEqual(after.epoch, initial.epoch);
  assert.deepEqual(after.lines.map(l => l.id), [message.id]);
  assert.equal(after.lines[0].canReply, true);
  assert.equal(await b.openGroup(after, after.lines[0]), message.body);
  await act(a, 'send', stale, 409); // Same identities as before, different membership epoch.
  await act(c, 'send', next, 404);
  assert.equal(await db.prepare("SELECT id FROM g72_items WHERE kind='tiesParcel' AND target=?").bind(c.id).first(), null);
});

test('existing unencrypted group history is labeled and remains readable only for existing participants', async t => {
  const { member, db } = await fixture(t);
  const a = await member('legacyhost'), b = await member('legacyguest'), c = await member('lateguest');
  const room = await invite(a, [b, c]);
  await join(b, room);
  // Reproduce the actual v72 storage format, including its pre-upgrade joined flag.
  await db.prepare("UPDATE g72_items SET data=json_remove(data,'$.keyEpoch','$.guests[0].after') WHERE kind='tiesRoom' AND id=?")
    .bind(room).run();
  const original = await space(a, room);
  const body = 'دي حكاية من قبل تفعيل تشفير محادثات المجموعات';
  const id = randomUUID(), at = Date.now();
  await db.prepare(`INSERT INTO g72_items(kind,id,actor,target,scope,data,created_at,updated_at)
    VALUES('tiesLine',?,?,?,?,?,?,?)`).bind(id, a.id, a.id, room, JSON.stringify({ body, epoch: original.epoch }), at, at).run();
  const guest = await space(b, room);
  const [legacy] = guest.lines;
  assert.equal(legacy.legacy, true);
  assert.equal(legacy.body, body);
  assert.ok(!('box' in legacy));
  const followup = await b.sealGroup(guest, { id: randomUUID(), reply: id, body: 'رد بعد التحديث' });
  await act(b, 'send', followup);
  const host = await space(a, room);
  assert.equal(await a.openGroup(host, host.lines[1]), 'رد بعد التحديث');
  assert.equal(host.lines[0].body, body);
  await join(c, room);
  const late = await space(c, room);
  assert.deepEqual(late.lines, []);
  assert.ok(!JSON.stringify(await c.board()).includes(body));
  assert.equal((await space(b, room)).lines[0].body, body);
  await act(a, 'withdraw', { room, id });
  assert.deepEqual((await space(b, room)).lines, []);
  assert.equal(await db.prepare("SELECT id FROM g72_items WHERE kind IN ('tiesLine','tiesParcel')").first(), null);
});

test('maximum-size multi-member group message survives vault recovery and keeps each copy isolated', async t => {
  const { client, member } = await fixture(t);
  const a = await member('maxhost'), b = client(), login = credentials('maxguest');
  await b.account('register', login);
  await b.join(2);
  const guests = [b, await member('maxthird'), await member('maxfourth')];
  const room = await invite(a, guests);
  for (const user of guests) await join(user, room);
  const body = '🌿'.repeat(600);
  const envelope = await a.sealGroup(await space(a, room), { id: randomUUID(), body });
  assert.ok(JSON.stringify(envelope).length > 16384);
  await act(a, 'send', envelope);
  const changed = credentials('maxguest');
  await b.recover(b.code, changed);
  const restored = client();
  await restored.account('login', changed);
  assert.equal(restored.id, b.id);
  guests[0] = restored;
  for (const user of [a, ...guests]) {
    const view = await space(user, room);
    assert.equal(view.lines[0].box, copy(envelope, user));
    assert.equal(await user.openGroup(view, view.lines[0]), body);
  }
});

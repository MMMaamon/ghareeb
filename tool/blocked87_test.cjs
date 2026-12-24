// Blocking the site owner is a choice about what two people see of each other.
// It must never decide which reports get read.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const safety = async u => (await u.board()).safety67;
const help = (u, task, more = {}, status = 200) => u.submit({ op: 'safety67', choice: 'help75', task, ...more }, status);
const panel = async u => (await u.submit({ op: 'safety67', choice: 'owner83', action: 'view', days: 7, offset: 0 })).attention;
const decide = (u, item, choice, status = 200, more = {}) =>
  u.submit({ op: 'safety67', choice, post: item.post, version: item.version, phase: item.status, ...more }, status);
const count = async (u, n) => assert.equal((await safety(u)).queue.length, n);

test('A member who blocks the owner cannot post out of reach', async t => {
  const f = await fixture(t);
  const boss = await f.member('blk_boss'), mod = await f.member('blk_mod');
  const rude = await f.member('blk_rude'), hurt = await f.member('blk_hurt');
  f.admin(boss.id, mod.id);
  await rude.block(boss);
  await rude.block(mod);
  const post = await rude.publish('كلام مؤذي وصاحبه عامل حظر للإدارة كلها.');
  await hurt.submit({ op: 'report', post, reason: 'abuse' });
  // An appointed reviewer still steps aside. The owner does not.
  await count(mod, 0);
  await count(boss, 1);
  assert.deepEqual([(await panel(boss)).reports, (await panel(boss)).others], [1, 0]);
  // The block itself stands: the post never comes back to the owner's feed.
  assert.ok(!(await boss.board()).posts.some(p => p.id === post));

  let [item] = (await safety(boss)).queue;
  await decide(boss, item, 'inspect');
  [item] = (await safety(boss)).queue;
  assert.equal(item.body, 'كلام مؤذي وصاحبه عامل حظر للإدارة كلها.');
  assert.ok(!JSON.stringify(item).includes(rude.id));
  await decide(boss, item, 'pause', 200, { hours: 24 });
  assert.equal((await safety(rude)).paused, true);
  assert.ok(!(await hurt.board()).posts.some(p => p.id === post));

  // An appeal still needs somebody other than whoever decided first.
  const [own] = (await safety(rude)).cases;
  await decide(rude, own, 'appeal');
  await count(boss, 0);
  await count(mod, 0);
  await rude.submit({ op: 'block', member: mod.id, enabled: false });
  await count(mod, 1);
});

test('A block the owner made, or a reporter’s block, does not close a case either', async t => {
  const f = await fixture(t);
  const boss = await f.member('own_boss'), a = await f.member('own_a'), b = await f.member('own_b');
  f.admin(boss.id);
  await boss.block(a);
  await b.block(boss);
  const post = await a.publish('مشاركة عليها بلاغ من عضو عامل حظر للمالك.');
  await b.submit({ op: 'report', post, reason: 'spam' });
  await count(boss, 1);
  const [item] = (await safety(boss)).queue;
  await decide(boss, item, 'inspect');
  await decide(boss, (await safety(boss)).queue[0], 'close');
  await count(boss, 0);
});

test('The owner never decides on their own words or their own report', async t => {
  const f = await fixture(t);
  const boss = await f.member('self_boss'), a = await f.member('self_a');
  f.admin(boss.id);
  const mine = await boss.publish('مشاركة من المالك نفسه.');
  await a.submit({ op: 'report', post: mine, reason: 'spam' });
  const theirs = await a.publish('مشاركة المالك هو اللي بلّغ عنها.');
  await boss.submit({ op: 'report', post: theirs, reason: 'spam' });
  await a.block(boss);
  await count(boss, 0);
  assert.equal((await panel(boss)).others, 2);
});

test('Private reports and requests for help reach the owner past a block', async t => {
  const f = await fixture(t);
  const boss = await f.member('prv_boss'), mod = await f.member('prv_mod');
  const rude = await f.member('prv_rude'), hurt = await f.member('prv_hurt');
  f.admin(boss.id, mod.id);
  await rude.follow(hurt);
  await hurt.follow(rude);
  const message = randomUUID(), ticket = randomUUID(), ask = randomUUID();
  await rude.direct(hurt, 'send', { id: message, body: 'رسالة خاصة مؤذية' });
  for (const u of [boss, mod]) await rude.block(u);
  await help(hurt, 'create', { id: ticket, scope: 'direct', reason: 'abuse', message, peer: rude.id });
  await help(rude, 'create', { id: ask, scope: 'support', reason: 'technical', note: 'محتاج مساعدة في حسابي' });
  assert.equal((await safety(mod)).help84, 0);
  assert.equal((await safety(boss)).help84, 2);
  const waiting = await panel(boss);
  assert.deepEqual([waiting.private, waiting.support], [1, 1]);
  assert.equal((await help(mod, 'list', { queue: true })).items.length, 0);
  assert.equal((await help(boss, 'list', { queue: true })).items.length, 2);
  for (const id of [ticket, ask]) await help(mod, 'read', { id, queue: true }, 404);
  assert.equal((await help(boss, 'read', { id: ask, queue: true })).note, 'محتاج مساعدة في حسابي');
  await help(mod, 'resolve', { id: ticket, queue: true, answer: 'لا' }, 404);
  await help(boss, 'resolve', { id: ticket, queue: true, answer: 'شكرًا، وقفنا الحساب.', suspend: 24 });
  assert.equal((await safety(rude)).paused, true);
  await help(boss, 'resolve', { id: ask, queue: true, answer: 'اتصلحت.' });
  assert.equal((await help(rude, 'read', { id: ask })).answer, 'اتصلحت.');
  assert.equal((await safety(boss)).help84, 0);

  // A report about the owner is still not the owner's to read.
  const about = randomUUID(), said = randomUUID();
  await boss.follow(hurt);
  await hurt.follow(boss);
  await boss.direct(hurt, 'send', { id: said, body: 'رسالة من المالك' });
  await help(hurt, 'create', { id: about, scope: 'direct', reason: 'abuse', message: said, peer: boss.id });
  await help(boss, 'read', { id: about, queue: true }, 404);
  assert.equal((await help(mod, 'read', { id: about, queue: true })).reason, 'abuse');
});

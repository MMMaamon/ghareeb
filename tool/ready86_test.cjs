// Invitations for a group, stopping an account after a private report, the
// owner's view of faults and usage, and a backup that really can be restored.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');
const restore = require('./restore86.cjs');

const launch = (u, action, more = {}, status) => u.submit({ op: 'safety67', choice: 'launch75', action, ...more }, status);
const panel = (u, action = 'view', more = {}, status) => u.submit({ op: 'safety67', choice: 'owner83', action, ...more }, status);
const help = (u, task, more = {}, status) => u.submit({ op: 'safety67', choice: 'help75', task, ...more }, status);

test('One link brings thirty friends in from one network, and not a thirty-first', async t => {
  const f = await fixture(t);
  const owner = await f.member('host86');
  f.admin(owner.id);
  await launch(owner, 'toggle', { enabled: true });
  await launch(owner, 'issue', { uses: 7 }, 400);
  const { issued, available } = await launch(owner, 'issue', { uses: 30 });
  assert.equal(available, 30);
  const same = { 'CF-Connecting-IP': '41.33.0.9' };
  for (let i = 0; i < 30; i++) {
    const friend = f.client(same);
    // Numbered names from one address used to look like one person's attempts.
    await friend.account('register', { ...credentials('friend' + i), invite75: issued.toUpperCase() });
    await friend.join(i % 8);
  }
  assert.equal((await launch(owner, 'status')).available, 0);
  assert.equal(await f.client(same).account('register', { ...credentials('late'), invite75: issued }, 403), 'gh_invite');
});

test('Without an invitation one network still cannot open accounts without end', async t => {
  const f = await fixture(t);
  const same = { 'CF-Connecting-IP': '41.33.0.10' };
  const names = 'abcdefghijklmnopqrstu';
  for (let i = 0; i < 20; i++) await f.client(same).account('register', credentials('solo_' + names[i].repeat(4)));
  assert.equal(await f.client(same).account('register', credentials('solo_' + 'zzzz'), 429), 'gh_limit');
});

async function reported(f) {
  const owner = await f.member('boss86'), a = await f.member('rude86'), b = await f.member('hurt86');
  f.admin(owner.id);
  await a.follow(b); await b.follow(a);
  const message = randomUUID();
  await a.direct(b, 'send', { id: message, body: 'كلام مؤذي في رسالة خاصة' });
  const id = randomUUID();
  await help(b, 'create', { id, scope: 'direct', reason: 'abuse', message, peer: a.id });
  return { owner, a, b, id };
}

test('Closing a private report can stop the account, everywhere it speaks', async t => {
  const f = await fixture(t);
  const { owner, a, b, id } = await reported(f);
  await help(owner, 'resolve', { id, queue: true, answer: 'شكرًا، وقفنا الحساب.', suspend: 5 }, 400);
  await help(b, 'resolve', { id, queue: true, answer: 'لا', suspend: 24 }, 403);
  await help(owner, 'resolve', { id, queue: true, answer: 'شكرًا، وقفنا الحساب.', suspend: 168 });
  const seen = (await a.board()).safety67;
  assert.equal(seen.paused, true);
  assert.equal(seen.cases[0].post, 'account');
  assert.ok(Date.parse(seen.cases[0].until) > Date.now() + 6 * 86400000);
  // The member learns that it happened, never who reported or decided.
  for (const other of [b.id, owner.id, id]) assert.ok(!JSON.stringify(seen).includes(other));
  await a.submit({ op: 'publish', id: randomUUID(), topic: 'life', kind: 'story', body: 'موقف جديد بعد الإيقاف مباشرة' }, 403);
  await a.direct(b, 'send', { id: randomUUID(), body: 'رسالة تانية بعد الإيقاف' }, 403);
  await help(a, 'create', { id: randomUUID(), scope: 'support', reason: 'technical', note: 'عندي اعتراض على إيقاف حسابي' });

  const view = await panel(owner);
  assert.equal(view.suspended.length, 1);
  assert.equal(view.log[0].what, 'suspend');
  assert.equal(view.log[0].hours, 168);
  await panel(b, 'lift', { id: view.suspended[0].id }, 403);
  await panel(owner, 'lift', { id: 'account:' + randomUUID() }, 404);
  assert.equal((await panel(owner, 'lift', { id: view.suspended[0].id })).suspended.length, 0);
  assert.equal((await a.board()).safety67.paused, false);
  await a.publish('رجعت أكتب تاني بعد ما الحساب رجع');
  await a.direct(b, 'send', { id: randomUUID(), body: 'آسف على الكلام اللي قلته' });
});

test('Two reports on one person stop one account, brought back by one decision', async t => {
  const f = await fixture(t);
  const { owner, a, b, id } = await reported(f);
  const again = randomUUID(), message = randomUUID();
  await a.direct(b, 'send', { id: message, body: 'كلام مؤذي تاني في رسالة خاصة' });
  await help(b, 'create', { id: again, scope: 'direct', reason: 'abuse', message, peer: a.id });
  await help(owner, 'resolve', { id, queue: true, answer: 'اتراجع', suspend: 168 });
  await help(owner, 'resolve', { id: again, queue: true, answer: 'اتراجع', suspend: 24 });
  const { suspended } = await panel(owner);
  assert.equal(suspended.length, 1);
  assert.ok(Date.parse(suspended[0].until) > Date.now() + 6 * 86400000);
  assert.equal((await a.board()).safety67.cases.filter(x => x.post === 'account').length, 1);
  assert.equal((await panel(owner, 'lift', { id: suspended[0].id })).suspended.length, 0);
  assert.equal((await a.board()).safety67.paused, false);
});

test('A reviewer cannot stop the owner or another reviewer', async t => {
  const f = await fixture(t);
  const { owner, a, b, id } = await reported(f);
  const second = await f.member('mate86');
  await panel(owner, 'staff', { member: second.id, enabled: true });
  await panel(owner, 'staff', { member: a.id, enabled: true });
  await help(second, 'resolve', { id, queue: true, answer: 'هنراجع', suspend: 24 }, 403);
  assert.equal((await help(second, 'read', { id, queue: true })).closed, false);
  await panel(owner, 'staff', { member: a.id, enabled: false });
  await help(second, 'resolve', { id, queue: true, answer: 'اتراجع', suspend: 24 });
  assert.equal((await a.board()).safety67.paused, true);
  assert.equal((await b.board()).safety67.paused, false);
  // A support request names nobody to stop.
  const plain = randomUUID();
  await help(b, 'create', { id: plain, scope: 'support', reason: 'technical', note: 'الصفحة بتفتح ببطء عندي' });
  await help(second, 'resolve', { id: plain, queue: true, answer: 'شكرًا', suspend: 24 }, 400);
});

test('A server fault reaches the owner without anybody’s words', async t => {
  const f = await fixture(t);
  const owner = await f.member('ops86'), b = await f.member('user86');
  f.admin(owner.id);
  assert.deepEqual((await panel(owner)).health.faults, { today: 0, items: [] });
  await f.db.prepare('ALTER TABLE g47_saved RENAME TO g47_saved_away').run();
  const post = randomUUID();
  await b.submit({ op: 'save', post, enabled: true }, 503);
  await b.board('').catch(() => {});
  await f.db.prepare('ALTER TABLE g47_saved_away RENAME TO g47_saved').run();
  await b.submit({ op: 'safety67', choice: 'fault86', version: '0.86.0', detail: `Null check at 'كلام خاص' ${post} 201012345678` });
  await b.submit({ op: 'safety67', choice: 'fault86', version: 'x', detail: 'y' }, 400);
  const { faults } = (await panel(owner)).health;
  assert.ok(faults.today >= 2);
  const text = JSON.stringify(faults);
  assert.match(text, /no such table/);
  assert.match(text, /app 0\.86\.0/);
  for (const secret of [post, post.slice(0, 8), 'كلام', '201012345678', b.id]) assert.ok(!text.includes(secret));
  await b.submit({ op: 'safety67', choice: 'owner83', action: 'view' }, 403);
});

test('A member downloads their own words and nobody else’s', async t => {
  const f = await fixture(t);
  const a = await f.member('mine86a'), b = await f.member('mine86b');
  const post = await a.publish('موقف كتبته بنفسي وعايز نسخة منه');
  await b.publish('ردّ من شخص تاني على الموقف ده', post);
  await a.follow(b); await b.follow(a);
  await b.direct(a, 'send', { id: randomUUID(), body: 'رسالة خاصة مقفولة' });
  const { file } = await a.submit({ op: 'safety67', choice: 'mine86' });
  assert.deepEqual(file.entries.map(e => e.id), [post]);
  assert.deepEqual(file.private_messages, { sent: 0, received: 1 });
  assert.ok(!JSON.stringify(file).includes('شخص تاني'));
});

test('A backup needs the owner and the password, and brings the whole site back', async t => {
  const f = await fixture(t);
  const headers = {};
  const owner = f.client(headers), login = credentials('keeper86');
  await owner.account('register', login); await owner.join(4);
  f.admin(owner.id);
  const a = f.client(), aLogin = credentials('alive86'), b = await f.member('buddy86');
  await a.account('register', aLogin); await a.join(5);
  const post = await a.publish("موقف فيه 'علامات' و\nسطرين");
  await b.publish('ردّ على الموقف قبل النسخة', post);
  await a.follow(b); await b.follow(a);
  await b.direct(a, 'send', { id: randomUUID(), body: 'رسالة لازم تفضل مقروءة بعد الرجوع' });

  // This reply carries sealed columns on purpose, so read it like the app does.
  const page = async (user, table, after, status) => user.raw({ op: 'safety67', choice: 'backup86', action: 'page', table, after }, status);
  await page(a, 'g48_accounts', 0, 403);
  await page(owner, 'g48_sessions', 0, 400);
  await page(owner, 'sqlite_master', 0, 400);
  const first = await page(owner, 'g48_accounts', 0), tables = [];
  for (const name of first.tables) {
    const rows = [];
    for (let after = 0; after !== null;) { const next = await page(owner, name, after); rows.push(...next.rows); after = next.after; }
    tables.push({ name, rows });
  }
  const file = await globalThis.ghArchive86('جملة سر طويلة للنسخة', JSON.stringify({ format: 1, made: 'now', tables }));
  await owner.submit({ op: 'safety67', choice: 'backup86', action: 'saved' });
  assert.ok((await panel(owner)).health.copied);
  assert.ok(!file.includes('موقف') && !file.includes(a.id));
  await assert.rejects(restore.open(file, 'جملة سر غلط خالص'));

  const fresh = await fixture(t);
  const data = await restore.open(file, 'جملة سر طويلة للنسخة');
  await fresh.db.batch(['PRAGMA defer_foreign_keys=ON', ...restore.statements(data)].map(sql => fresh.db.prepare(sql.replace(/;$/, ''))));
  assert.deepEqual(await fresh.db.prepare('PRAGMA foreign_key_check').all().then(r => r.results), []);
  const back = fresh.client();
  await back.account('login', aLogin);
  const board = await back.board();
  assert.ok(board.posts.some(p => p.id === post && p.body.includes("'علامات'")));
  assert.equal(board.hasUnreadDirect, true);
  const thread = await back.read(b);
  assert.equal(await back.open(thread, thread.messages[0]), 'رسالة لازم تفضل مقروءة بعد الرجوع');
});

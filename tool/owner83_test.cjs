// The owner's panel, appointed reviewers and site settings. Synthetic data only.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

const day = 86400000;
const ask = (user, fields, status) => user.submit({ op:'safety67', choice:'owner83', ...fields }, status);
const view = (user, fields = {}, status) => ask(user, { action:'view', ...fields }, status);
const report = (user, post, status) => user.submit({ op:'report', post, reason:'abuse' }, status);
const settle = db => db.prepare('UPDATE g47_members SET created_at=created_at-?').bind(2 * day).run();
const move = (db, id, ms) => db.prepare('UPDATE g47_entries SET created_at=created_at-? WHERE id=?').bind(ms, id).run();

test('Only the owner opens the panel, and it never carries private facts', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), second = await f.member('adminB'), other = await f.member('memberC');
  assert.equal((await view(owner, {}, 403)).error, 'gh_forbidden');
  f.admin(owner.id, second.id);
  for (const user of [second, other]) {
    assert.equal((await view(user, {}, 403)).error, 'gh_forbidden');
    assert.equal((await ask(user, { action:'pause', enabled:true }, 403)).error, 'gh_forbidden');
    assert.equal((await ask(user, { action:'staff', member:user.id, enabled:true }, 403)).error, 'gh_forbidden');
  }
  await owner.follow(other); await other.follow(owner);
  await other.submit({ op:'place69', task:'vote', scenario:'friend', vote:1 });
  const data = await view(owner);
  assert.equal(data.ok, true);
  const text = JSON.stringify(data);
  for (const secret of [other.id, 'memberC', 'login', 'seen', 'channel']) assert.ok(!text.includes(secret), secret);
  assert.equal(data.figures.current.choices, 1);
  // A quiet choice is counted as a choice. It doesn't reveal that someone was active.
  assert.equal(data.figures.current.people, 0);
  for (const wrong of [{ days:1 }, { days:'7' }, { offset:900 }, { offset:.5 }]) await view(owner, wrong, 400);
  await ask(owner, { action:'everything' }, 400);
});

test('Figures count public posts, first replies and whole local days', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), a = await f.member('writerB'), b = await f.member('writerC');
  f.admin(owner.id);
  await f.db.prepare('UPDATE g47_members SET created_at=created_at-?').bind(20 * day).run();
  const quick = await a.publish('موقف جاله ردّ بسرعة النهارده');
  const slow = await a.publish('موقف جاله ردّ بعد يومين كاملين');
  const open = await b.publish('موقف محدش ردّ عليه لحد دلوقتي');
  const old = await b.publish('موقف من الأسبوع اللي فات يا جماعة');
  const gone = await b.publish('موقف صاحبه شاله بعد شوية كده');
  await b.submit({ op:'withdraw', post:gone });
  const first = await b.publish('ردّ لطيف على الموقف ده', quick);
  const late = await b.publish('ردّ متأخر على الموقف ده', slow);
  await a.publish('صاحب الموقف بيكمّل كلامه هنا', open);
  await move(f.db, quick, 3 * day); await move(f.db, first, 3 * day - 1800000);
  await move(f.db, slow, 3 * day); await move(f.db, late, day);
  await move(f.db, open, 2 * day); await move(f.db, old, 9 * day);
  await f.db.prepare('DELETE FROM g47_entries WHERE parent_id=?').bind(open).run();
  const { figures, waiting, start } = await view(owner);
  assert.equal(figures.daily.length, 7);
  assert.equal(figures.daily.reduce((n, d) => n + d.posts, 0), 3);
  assert.equal(figures.current.posts, 3);
  assert.equal(figures.current.replies, 2);
  assert.equal(figures.current.people, 2);
  // One of three due posts was answered within a day. Half an hour and two days: median between.
  assert.deepEqual([figures.current.due, figures.current.prompt], [3, 1]);
  assert.equal(figures.current.wait, (30 + 2 * 1440) / 2);
  assert.equal(figures.previous.posts, 1);
  assert.equal(figures.current.members, 0);
  assert.deepEqual(figures.totals, { members:3, posts:4, replies:2 });
  // The author's own continuation is not an answer. Longest wait first.
  assert.deepEqual(waiting.items.map(r => r.id), [old, open]);
  assert.equal(waiting.count, 2);
  assert.deepEqual(start, { posts:0, members:2 });
  // The same moment belongs to another calendar day far enough east or west.
  const east = await view(owner, { offset:840 }), west = await view(owner, { offset:-840 });
  assert.notEqual(east.figures.daily.at(-1).day, west.figures.daily.at(-1).day);
  assert.equal((await view(owner, { days:30 })).figures.previous, null, 'A young site has nothing to compare with');
});

test('An appointed reviewer decides reports, closes appeals and cannot open the panel', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), helper = await f.member('helperB'), author = await f.member('authorC');
  const reader = await f.member('readerD');
  f.admin(owner.id);
  const post = await author.publish('موقف عادي هيتبلّغ عنه للتجربة');
  await report(reader, post);
  assert.equal((await helper.board()).safety67.admin, false);
  let data = await ask(owner, { action:'staff', member:helper.id, enabled:true });
  data = await ask(owner, { action:'staff', member:helper.id, enabled:true });
  assert.equal(data.staff.length, 1);
  assert.equal(data.log.length, 1, 'Appointing the same person twice is one decision');
  assert.deepEqual(data.staff.map(r => r.id), [helper.id]);
  assert.equal(data.attention.reports, 1);
  assert.equal(data.waiting.count, 0, 'A reported post is a decision, not a post to answer');
  const safety = (await helper.board()).safety67;
  assert.equal(safety.admin, true);
  assert.equal(safety.staff83, true);
  assert.equal(safety.operator75, undefined);
  assert.equal((await view(helper, {}, 403)).error, 'gh_forbidden');
  await helper.submit({ op:'safety67', choice:'help75', task:'list', queue:true });

  const act = async (user, choice) => {
    let row = (await user.board()).safety67.queue[0];
    await user.submit({ op:'safety67', choice:'inspect', post:row.post, version:row.version, phase:row.status });
    row = (await user.board()).safety67.queue[0];
    await user.submit({ op:'safety67', choice, post:row.post, version:row.version, phase:row.status });
  };
  await act(owner, 'hide');
  const mine = (await author.board()).safety67.cases[0];
  await author.submit({ op:'safety67', choice:'appeal', post:mine.post, version:mine.version, phase:mine.status });
  // The first decision was the owner's. Someone else has to judge the appeal.
  data = await view(owner);
  assert.deepEqual([data.attention.appeals, data.attention.others], [0, 1]);
  await act(helper, 'restore');
  data = await view(owner);
  assert.equal(data.attention.others, 0);
  assert.deepEqual(data.log.slice(0, 3).map(r => r.what), ['restore', 'hide', 'staffOn']);
  assert.match(data.log[0].by, /\d/);
  assert.equal(data.log[1].by, undefined);
  assert.ok(!JSON.stringify(data.log).includes(post));

  data = await ask(owner, { action:'staff', member:helper.id, enabled:false });
  assert.deepEqual(data.staff, []);
  assert.equal((await helper.board()).safety67.admin, false);
  assert.equal((await helper.submit({ op:'safety67', choice:'help75', task:'list', queue:true }, 403)).error, 'gh_forbidden');
  await ask(owner, { action:'staff', member:helper.id, enabled:false }, 404);
  await ask(owner, { action:'staff', member:owner.id, enabled:true }, 400);
  await ask(owner, { action:'staff', member:randomUUID(), enabled:true }, 404);

  // A different owner does not inherit anyone, and a closed account leaves no role.
  await ask(owner, { action:'staff', member:helper.id, enabled:true });
  f.admin(reader.id);
  assert.equal((await helper.board()).safety67.admin, false);
  f.admin(owner.id);
  assert.equal((await helper.board()).safety67.admin, true);
});

test('A notice reaches everyone until it ends, and follows the writing rules', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), a = await f.member('memberB');
  f.admin(owner.id);
  assert.equal((await a.board()).site83, undefined);
  const data = await ask(owner, { action:'notice', text:'أهلًا بيكم في غريب، ابدأوا بأول موقف.', days:3 });
  assert.equal(data.site.notice.text, 'أهلًا بيكم في غريب، ابدأوا بأول موقف.');
  const seen = (await a.board()).site83;
  assert.deepEqual(Object.keys(seen.notice).sort(), ['at','text']);
  assert.equal((await ask(owner, { action:'notice', text:'كلموني على 01012345678', days:3 }, 400)).error, 'gh_contact');
  for (const wrong of [{ text:'إعلان', days:2 }, { text:'', days:1 }, { text:'ا'.repeat(281), days:1 }]) {
    await ask(owner, { action:'notice', ...wrong }, 400);
  }
  await f.db.prepare("UPDATE g72_items SET data=json_set(data,'$.notice.until',1) WHERE kind='site83'").run();
  assert.equal((await a.board()).site83, undefined);
  await ask(owner, { action:'notice', text:'إعلان تاني', days:1 });
  await ask(owner, { action:'notice', text:null });
  assert.equal((await a.board()).site83, undefined);
});

test('Pausing public writing leaves reading, messages, reports and withdrawal open', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), a = await f.member('memberB'), b = await f.member('memberC');
  const helper = await f.member('helperD');
  f.admin(owner.id);
  await a.follow(b); await b.follow(a);
  const post = await a.publish('موقف قبل ما النشر يتوقف خالص');
  await ask(owner, { action:'staff', member:helper.id, enabled:true });
  assert.equal((await ask(owner, { action:'pause', enabled:true })).site.paused, true);
  assert.equal((await b.board()).site83.paused, true);
  const refused = [
    { op:'publish', id:randomUUID(), topic:'life', kind:'story', body:'موقف جديد وقت الإيقاف' },
    { op:'publish', id:randomUUID(), topic:'life', kind:'reply', body:'ردّ جديد وقت الإيقاف', parent:post },
    { op:'place69', task:'answer', scenario:'friend', vote:1, action:'هكلمه بهدوء', why:'عشان أفهم قصده' },
    { op:'place69', task:'create', id:randomUUID(), prompt:'لو كنت مكاني هتعمل إيه في الموقف ده؟', choices:['أستنى','أمشي'] },
    { op:'daily67', task:'post', id:randomUUID(), body:'يوم عادي' },
  ];
  for (const write of refused) assert.equal((await b.submit(write, 403)).error, 'gh_closed', write.op + ' ' + write.task);
  await b.submit({ op:'place69', task:'vote', scenario:'friend', vote:1 });
  await b.send(a, 'رسالة خاصة عادية وقت الإيقاف');
  await report(b, post);
  await owner.publish('توضيح من صاحب المكان للناس كلها');
  await helper.publish('مشرف بيوضّح للناس اللي حصل النهارده');
  await a.submit({ op:'withdraw', post });
  await ask(owner, { action:'pause', enabled:false });
  assert.equal((await b.board()).site83, undefined);
  await b.publish('رجعنا نكتب تاني من غير مشاكل');
});

test('The owner sets how many settled members hold a post', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), author = await f.member('authorB');
  const readers = [await f.member('readerC'), await f.member('readerD')];
  f.admin(owner.id);
  await settle(f.db);
  assert.equal((await view(owner)).site.hold, 3);
  for (const count of [1, 9, '3', null]) await ask(owner, { action:'hold', count }, 400);
  assert.equal((await ask(owner, { action:'hold', count:2 })).site.hold, 2);
  const post = await author.publish('موقف هياخد بلاغين من ناس قديمة');
  await report(readers[0], post);
  assert.ok((await owner.board()).posts.some(p => p.id === post));
  await report(readers[1], post);
  assert.ok(!(await owner.board()).posts.some(p => p.id === post));
  assert.equal((await view(owner)).attention.reports, 1);
});

test('A closed account leaves no reviewer role behind', async t => {
  const f = await fixture(t);
  const owner = await f.member('ownerA'), helper = f.client(), login = credentials('helperB');
  await helper.account('register', login);
  await helper.join(2);
  f.admin(owner.id);
  await ask(owner, { action:'staff', member:helper.id, enabled:true });
  await helper.account('closeAccount', login, 200, true);
  assert.equal((await f.db.prepare("SELECT count(*) n FROM g72_items WHERE kind='staff83'").first()).n, 0);
  assert.deepEqual((await view(owner)).staff, []);
});

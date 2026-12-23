// Simultaneous members, long questions and everyday wording. Synthetic data
// in an isolated database only.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const names = ['أحمد','سارة','منى','كريم','هدى','عمر','ليلى','ياسر','نور','طارق'];
const answer = (scenario, i) => ({ op:'place69', task:'answer', scenario, vote:i%3,
  action:`هكلم ${names[i%10]} لوحدنا بهدوء`, why:`عشان أفهم قصد ${names[i%10]} الأول` });
const story = body => ({ op:'publish', id:randomUUID(), kind:'story', topic:'mind', body });

async function crowd(member, size = 10) {
  const list = [];
  for (let i=0; i<size; i++) list.push(await member('crowd_'+'abcdefghij'[i]));
  return list;
}

test('Members can answer the same official or personal question at the same moment', async t => {
  const { member, db } = await fixture(t);
  const people = await crowd(member);
  await Promise.all(people.map((p,i) => p.submit(answer('friend',i))));
  assert.equal((await people[0].board()).place69.rounds.friend.length, 10);
  // A repeated tap still creates one answer only.
  const twice = await Promise.allSettled([1,2].map(() => people[0].submit(answer('work',0))));
  assert.equal(twice.filter(r => r.status==='fulfilled').length, 1);
  assert.equal((await db.prepare("SELECT count(*) n FROM g72_items WHERE kind='roundAnswer' AND scope='work'").first()).n, 1);

  const scenario = randomUUID();
  await people[0].submit({ op:'place69', task:'create', id:scenario,
    prompt:'لو صاحبك اتأخر عليك من غير ما يقول هتعمل إيه؟', choices:['هستناه','همشي'] });
  await Promise.all(people.slice(1).map((p,i) => p.submit(answer(scenario,i))));
  const rows = (await people[0].board()).place69.rounds[scenario];
  assert.equal(rows.length, 9);
  await Promise.all(people.slice(2).map((p,i) => p.submit({ op:'place69', task:'comment', scenario,
    answer:rows.find(r => r.member===people[1].id).id, body:`شكرًا يا ${names[i]} على التوضيح` })));
  const shown = (await people[1].board()).place69.rounds[scenario];
  assert.equal(shown.find(r => r.member===people[1].id).comments.length, 8);
});

test('Deleting a question while people answer never leaves an answer behind', async t => {
  const { member, db } = await fixture(t);
  const people = await crowd(member, 6);
  for (let turn=0; turn<4; turn++) {
    const scenario = randomUUID();
    await people[0].submit({ op:'place69', task:'create', id:scenario,
      prompt:'سؤال '+names[turn]+' عن موقف حصل النهارده في الشغل', choices:['هرد','هسكت'] });
    await Promise.allSettled([
      ...people.slice(1).map((p,i) => p.submit(answer(scenario,i+turn))),
      people[0].submit({ op:'place69', task:'delete', scenario }),
    ]);
    assert.equal((await db.prepare('SELECT count(*) n FROM g72_items WHERE scope=?').bind(scenario).first()).n, 0);
  }
});

test('Answers still respect blocks, limited replies and a second attempt', async t => {
  const { member } = await fixture(t);
  const host = await member('host'), other = await member('other'), third = await member('third');
  const scenario = randomUUID();
  await host.submit({ op:'place69', task:'create', id:scenario,
    prompt:'لو زميلك نسي اسمك في التقرير هتقول إيه؟', choices:['هكلمه','هعديها'] });
  await host.block(other);
  await other.submit(answer(scenario,1), 404);
  await third.submit(answer(scenario,1));
  await third.submit(answer(scenario,2), 409);
  await host.submit(answer(scenario,3), 403);
  await third.submit(answer('missing',1), 404);
});

test('A busy question sends exact totals, a short page and every linked answer', async t => {
  const { member, db } = await fixture(t);
  const reader = await member('reader'), friend = await member('friend'), guest = await member('guest');
  await friend.submit(answer('friend',1));
  await reader.submit(answer('friend',2));
  await reader.follow(friend);
  const start = Date.now();
  await db.prepare(`WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM s WHERE n<300)
    INSERT INTO g47_members(id,account_key,avatar,tag,created_at)
    SELECT printf('00000000-0000-4000-8000-%012x',n),'seed/'||n,n%8,n,? FROM s`).bind(start-1e6).run();
  await db.prepare(`WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM s WHERE n<300)
    INSERT INTO g72_items(kind,id,actor,scope,data,created_at,updated_at)
    SELECT 'roundAnswer',printf('10000000-0000-4000-8000-%012x',n),printf('00000000-0000-4000-8000-%012x',n),
      'friend',json_object('action','هسأله الأول','why','يمكن ما يقصدش','vote',n%4),?+n,?+n FROM s`).bind(start,start).run();
  // A reply on an old answer keeps that answer in the page.
  const deep = '10000000-0000-4000-8000-000000000005';
  await reader.submit({ op:'place69', task:'comment', scenario:'friend', answer:deep, body:'إيه اللي خلاك تسأله؟' });
  let board = await reader.board();
  let rows = board.place69.rounds.friend;
  assert.ok(rows.length <= 23, String(rows.length));
  assert.deepEqual(board.place69.totals.friend, { answers:302, counts:[75,76,76,75] });
  for (const id of [reader.id, friend.id]) assert.ok(rows.some(r => r.member===id));
  assert.ok(rows.some(r => r.id===deep && r.comments.length===1));
  assert.equal(new Set(rows.map(r => r.seat)).size, rows.length);
  assert.ok(rows.every(r => board.me.id===r.member || board.members.some(m => m.id===r.member)));
  assert.ok(board.members.length < 40);
  const seats = new Map(rows.map(r => [r.id,r.seat]));
  const person = '00000000-0000-4000-8000-000000000009';
  assert.ok((await reader.board('?person='+person)).place69.rounds.friend.some(r => r.member===person));

  board = await reader.board('?round=friend&take=100');
  rows = board.place69.rounds.friend;
  assert.ok(rows.length>=100 && rows.length<110);
  for (const [id,seat] of seats) assert.equal(rows.find(r => r.id===id).seat, seat);
  for (const bad of ['-1','nan','1e9']) {
    assert.ok((await reader.board('?round=friend&take='+bad)).place69.rounds.friend.length<=302);
  }
  // Nothing about the vote is visible before answering.
  const closed = (await guest.board('?round=friend&take=500')).place69;
  assert.deepEqual(closed.rounds, {});
  assert.equal(closed.totals, undefined);
  assert.ok(!JSON.stringify(await guest.board()).includes('يمكن ما يقصدش'));
});

test('Everyday words, dates and reported insults can be posted', async t => {
  const { member } = await fixture(t);
  const person = await member('writer');
  for (const body of ['أنا حاسس إني غبي ومش بفهم', 'معايا كلب صغير وعايز أربيه', 'كنا مع بعض 2019-2024',
    'جوزي قالي والله هقتلك', 'أنا وأخويا متناكفين من شهر']) await person.submit(story(body));
  const other = await member('second');
  for (const body of ['والله هقتلك لو شفتك', 'بقولك يا غبي', 'يا و.س.خ', 'اقتل نفسك']) {
    assert.equal((await other.submit(story(body),400)).error, 'gh_abuse', body);
  }
  for (const body of ['كلمني 010 12-10-2025', '010.123.456.789']) {
    assert.equal((await other.submit(story(body),400)).error, 'gh_contact', body);
  }
});

test('A post about self-harm is published and only its author is offered help', async t => {
  const { member } = await fixture(t);
  const writer = await member('writer'), reader = await member('reader');
  const post = story('تعبت خلاص وعايز انتحر');
  assert.equal((await writer.submit(post)).care, true);
  assert.equal((await writer.submit(story('تعبت من الشغل وعايز أنام'))).care, undefined);
  const board = JSON.stringify(await reader.board());
  assert.ok(board.includes(post.id));
  assert.ok(!board.includes('"care"'));
});

test('An ordinary post reads its own thread, not the whole community', async t => {
  const { member, db } = await fixture(t);
  const writer = await member('writer'), peer = await member('peer');
  const root = await peer.publish('إيه أكتر موقف علّمك تسمع للآخر؟');
  const start = Date.now();
  await db.prepare(`WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM s WHERE n<400)
    INSERT INTO g47_members(id,account_key,avatar,tag,created_at)
    SELECT printf('00000000-0000-4000-8000-%012x',n),'seed/'||n,n%8,n,? FROM s`).bind(start-1e6).run();
  await db.prepare(`WITH RECURSIVE s(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM s WHERE n<400)
    INSERT INTO g72_items(kind,id,actor,scope,data,created_at,updated_at)
    SELECT 'roundAnswer',printf('10000000-0000-4000-8000-%012x',n),printf('00000000-0000-4000-8000-%012x',n),
      'friend',json_object('action','هسأله الأول','why','يمكن ما يقصدش','vote',n%4),?,? FROM s`).bind(start,start).run();
  let rows = 0;
  const { prepare } = db;
  const counted = p => ({ bind: (...a) => counted(p.bind(...a)), first: c => p.first(c),
    execute() { const r = p.execute(); rows += r.results.length; return r; },
    async all() { return this.execute(); }, async run() { return this.execute(); } });
  db.prepare = (...a) => counted(prepare(...a));
  try {
    for (const action of [
      () => writer.publish('اتعلمت أسأل قبل ما أحكم على حد.', root),
      () => writer.submit({ op:'save', post:root, enabled:true }),
      () => writer.submit({ op:'impact', post:root, kind:'perspective' }),
      () => writer.follow(peer),
    ]) {
      rows = 0;
      await action();
      assert.ok(rows < 40, String(rows));
    }
  } finally { db.prepare = prepare; }
  // The shorter read still enforces the other person's choices.
  const reply = { op:'publish', id:randomUUID(), kind:'reply', topic:'life', body:'ممكن توضّح أكتر؟', parent:root };
  await peer.submit({ op:'safety67', choice:'limitedReplies', enabled:true });
  assert.equal((await writer.submit(reply, 403)).error, 'gh_limited_reply');
  await peer.submit({ op:'safety67', choice:'limitedReplies', enabled:false });
  await peer.block(writer);
  await writer.submit(reply, 404);
  await writer.submit({ op:'follow', member:peer.id, enabled:true }, 404);
});

// Quiet choices, temporary holds and page headers. Synthetic data only.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const day = 86400000;
const vote = (scenario, value) => ({ op:'place69', task:'vote', scenario, vote:value });
const answer = (scenario, value) => ({ op:'place69', task:'answer', scenario, vote:value,
  action:'هكلمه لوحدنا بهدوء', why:'عشان أفهم قصده الأول' });
const report = (user, post, status) => user.submit({ op:'report', post, reason:'abuse' }, status);
const settle = db => db.prepare('UPDATE g47_members SET created_at=created_at-?').bind(2*day).run();
const ballots = db => db.prepare("SELECT count(*) n FROM g72_items WHERE kind='roundBallot'").first('n');

test('A choice opens the results without words, and shows other people a total only', async t => {
  const { member, db } = await fixture(t);
  const a = await member('voterA'), b = await member('voterB'), c = await member('voterC');
  await b.submit(answer('friend', 2));
  assert.deepEqual((await a.board()).place69.rounds, {});
  await a.submit(vote('friend', 0));
  const view = (await a.board()).place69;
  assert.deepEqual(view.answered, ['friend']);
  assert.deepEqual(view.ballots81.friend, { counts:[1,0,0,0], mine:0 });
  assert.equal(view.rounds.friend.length, 1);
  assert.ok(view.details71.friend);

  // Another reader gets the count, never the person.
  const other = await b.board();
  assert.deepEqual(other.place69.ballots81.friend, { counts:[1,0,0,0], mine:null });
  assert.ok(!JSON.stringify(other.place69).includes(a.id));
  assert.equal((await c.board()).place69.ballots81, undefined);

  // One choice each. Replies and second thoughts still need reasons.
  assert.equal((await a.submit(vote('friend', 1), 409)).error, 'gh_answered');
  const id = view.rounds.friend[0].id;
  await a.submit({ op:'place69', task:'comment', scenario:'friend', answer:id, body:'رأي محترم وفكرة حلوة' }, 404);
  for (const wrong of [4, -1, '0', null]) await c.submit(vote('friend', wrong), 400);
  await c.submit(vote('nothing', 0), 404);

  // Words keep the original choice and replace the quiet record.
  assert.equal((await a.submit(answer('friend', 3), 409)).error, 'gh_answered');
  await a.submit(answer('friend', 0));
  const after = (await a.board()).place69;
  assert.equal(after.rounds.friend.length, 2);
  assert.equal(after.ballots81, undefined);
  assert.equal(await ballots(db), 0);
  assert.equal((await a.submit(vote('friend', 0), 409)).error, 'gh_answered');
});

test('A quiet choice can be taken back, and follows its question and its account', async t => {
  const { member, db } = await fixture(t);
  const host = await member('hostA'), a = await member('guestB'), b = await member('guestC');
  const scenario = randomUUID();
  await host.submit({ op:'place69', task:'create', id:scenario,
    prompt:'لو صاحبك اتأخر عليك من غير ما يقول هتعمل إيه؟', choices:['هستناه','همشي'] });
  assert.equal((await host.submit(vote(scenario, 0), 403)).error, 'gh_forbidden');
  await a.submit(vote(scenario, 1));
  await b.submit(vote(scenario, 1));
  assert.deepEqual((await host.board()).place69.ballots81[scenario], { counts:[0,2,0,0], mine:null });
  assert.equal((await a.submit(vote(scenario, 3), 409)).error, 'gh_answered');
  await a.submit({ op:'place69', task:'unvote', scenario });
  assert.equal((await a.board()).place69.rounds[scenario], undefined);
  await a.submit({ op:'place69', task:'unvote', scenario }, 404);
  await host.submit({ op:'block', member:a.id, enabled:true });
  await a.submit(vote(scenario, 0), 404);
  await host.submit({ op:'place69', task:'delete', scenario });
  assert.equal(await ballots(db), 0);
  await b.submit(vote(scenario, 0), 404);
  // A repeated tap keeps one record.
  await Promise.allSettled([0,1,2].map(i => b.submit(vote('work', i))));
  assert.equal(await ballots(db), 1);
});

test('A popular question adds a count to the feed instead of one row per choice', async t => {
  const { member, db } = await fixture(t);
  const a = await member('scaleA');
  await a.submit(vote('friend', 0));
  for (let i=0; i<300; i++) {
    await db.prepare("INSERT INTO g47_members(id,account_key,avatar,tag,created_at) VALUES(?,?,0,?,1)")
      .bind(randomUUID(), 'k'+i, 2000000+i).run();
  }
  await db.prepare(`INSERT INTO g72_items(kind,id,actor,scope,data,created_at,updated_at)
    SELECT 'roundBallot','friend/'||id,id,'friend','{"vote":2}',1,1 FROM g47_members WHERE tag>=2000000`).run();
  const board = await a.board();
  assert.deepEqual(board.place69.ballots81.friend, { counts:[1,0,300,0], mine:0 });
  assert.ok(JSON.stringify(board).length < 20000);
});

test('Three settled members hold a post until one moderator decision', async t => {
  const { member, db, admin } = await fixture(t);
  const author = await member('holdA'), reader = await member('holdB'), judge = await member('holdC');
  const people = [];
  for (const name of ['holdD','holdE','holdF','holdG']) people.push(await member(name));
  const seen = async (user, post) => (await user.board()).posts.some(p => p.id === post);

  // Accounts from the same day reach the queue but can't hide anything.
  const first = await author.publish('حكاية قديمة عن جاري والسلم.');
  for (const p of people.slice(0,3)) await report(p, first);
  assert.ok(await seen(reader, first));

  await settle(db);
  const post = await author.publish('كلام عليه بلاغات من كذا حد.');
  await report(people[0], post);
  await report(people[1], post);
  assert.ok(await seen(reader, post));
  await report(people[2], post);
  assert.ok(!await seen(reader, post));
  assert.ok(!await seen(author, post));
  const mine = (await author.board()).safety67;
  assert.equal(mine.paused, false);
  assert.deepEqual(mine.cases.map(r => [r.post, r.status, r.mine]), [[post, 'held', false]]);
  await author.publish('الحساب نفسه مش متوقف.');
  await author.submit({ op:'safety67', choice:'appeal', post, phase:'held', version:mine.cases[0].version }, 404);

  admin(judge.id);
  const decide = async choice => {
    const row = (await judge.board()).safety67.queue.find(r => r.status === 'held' || r.body);
    await judge.submit({ op:'safety67', choice, post:row.post, phase:row.status, version:row.version });
  };
  const stats = (await judge.board()).safety67.review73.stats;
  assert.equal(stats.open, 2);
  assert.equal(stats.hidden, 0);
  await decide('inspect');
  await decide('close');
  assert.ok(await seen(reader, post));
  // The decision stands. Another report can't hide it again.
  await report(people[3], post);
  assert.ok(await seen(reader, post));
});

test('Members whose reports are usually turned down do not count towards a hold', async t => {
  const { member, db } = await fixture(t);
  const author = await member('trustA'), reader = await member('trustB');
  const people = [];
  for (const name of ['trustC','trustD','trustE','trustF']) people.push(await member(name));
  await settle(db);
  for (let i=0; i<3; i++) {
    const old = await author.publish('حكاية عادية رقم ' + 'أبج'[i] + ' من غير مشاكل.');
    await report(people[0], old);
    await db.prepare(`INSERT INTO g72_items(kind,id,actor,target,data,created_at,updated_at)
      SELECT 'safetyCase',id,author_id,author_id,json_object('written',created_at,'first',?,'status','closed','until',0,'history',json('[]')),1,1
      FROM g47_entries WHERE id=?`).bind(reader.id, old).run();
  }
  const post = await author.publish('كلام عادي عن يومي النهارده.');
  for (const p of people.slice(0,3)) await report(p, post);
  assert.ok((await reader.board()).posts.some(p => p.id === post));
  await report(people[3], post);
  assert.ok(!(await reader.board()).posts.some(p => p.id === post));
});

test('Reports sent at the same moment are all kept and hold the post once', async t => {
  const { member, db } = await fixture(t);
  const author = await member('raceA');
  const people = [];
  for (const name of ['raceB','raceC','raceD','raceE','raceF']) people.push(await member(name));
  await settle(db);
  const post = await author.publish('كلام اتبلّغ عنه في نفس اللحظة.');
  const sent = await Promise.allSettled(people.map(p => report(p, post)));
  assert.ok(sent.filter(r => r.status === 'fulfilled').length >= 3);
  assert.equal(await db.prepare('SELECT moderated FROM g47_entries WHERE id=?').bind(post).first('moderated'), 1);
  assert.equal(await db.prepare("SELECT count(*) n FROM g72_items WHERE kind='safetyCase'").first('n'), 1);
});

test('Reported choices in a question are held in the same way', async t => {
  const { member, db } = await fixture(t);
  const author = await member('roundA');
  const people = [];
  for (const name of ['roundB','roundC','roundD','roundE']) people.push(await member(name));
  await settle(db);
  await author.submit(answer('street', 1));
  for (const p of people) await p.submit(vote('street', 0));
  const id = (await people[0].board()).place69.rounds.street[0].id;
  for (const p of people.slice(0,3)) {
    assert.equal((await people[3].board()).place69.rounds.street.length, 1);
    await p.submit({ op:'place69', task:'report', scenario:'street', id, reason:'abuse' });
  }
  assert.equal((await people[3].board()).place69.rounds.street.length, 0);
});

test('Someone who gives a present age under eighteen gets an explanation instead of a post', async t => {
  const { member } = await fixture(t);
  const a = await member('ageA');
  const send = (body, status) => a.submit({ op:'publish', id:randomUUID(), kind:'story', topic:'life', body }, status);
  for (const text of ['أنا عندي 15 سنة ومش عارف أتعامل مع أهلي','عمري ١٤ ومحتاج نصيحة','أنا عندي خمستاشر سنة',"I'm 16 years old and stuck"]) {
    assert.equal((await send(text, 400)).error, 'gh_minor', text);
  }
  for (const text of ['لما كان عندي 15 سنة سافرت لوحدي','ابني عنده 15 سنة ومش بيسمع الكلام','عندي 15 سنة خبرة في نفس الشغل','عندي 25 سنة ومش لاقي شغل']) {
    await send(text);
  }
});

test('Wrong passwords from one network do not lock the owner out on another', async t => {
  const { client } = await fixture(t);
  const login = { username:'quiet_owner', password:'Test!'+randomUUID() };
  await client().account('register', login);
  const wrong = { ...login, password:'Test!'+randomUUID() };
  const stranger = client({ 'CF-Connecting-IP':'198.51.100.4' });
  for (let i=0; i<12; i++) assert.equal(await stranger.account('login', wrong, 401), 'gh_login');
  assert.equal(await stranger.account('login', wrong, 429), 'gh_limit');
  await client({ 'CF-Connecting-IP':'203.0.113.9' }).account('login', login);
  // Guessing spread over many networks still stops.
  let blocked = 0;
  for (let i=0; i<60 && !blocked; i++) {
    const other = client({ 'CF-Connecting-IP':'203.0.113.'+(20+i) });
    try { await other.account('login', wrong, 401); } catch { blocked = i; }
  }
  assert.ok(blocked > 40);
});

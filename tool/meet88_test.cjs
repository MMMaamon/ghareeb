// Tonight's stranger: the page never gets an answer before the guess, one
// person a day, and nobody is met who did not open their card.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

const day = 86400000;
const api = (u, op, more = {}, status) => u.meet({ op, ...more }, status);
const home = u => api(u, 'home', { offset: 120 });
const start = (u, status) => api(u, 'start', { offset: 120 }, status);
const help = (u, task, more = {}, status = 200) => u.submit({ op: 'safety67', choice: 'help75', task, ...more }, status);
const scenes = ['official001', 'official002', 'official003', 'official004'];

/** A member with an open card: vote n % 3 on each situation. */
async function card(u, { why, count = 3, votes = i => i % 3 } = {}) {
  for (let i = 0; i < count; i++) {
    await api(u, 'pick', { scene: scenes[i], vote: votes(i), ...(why ? { why: why + ' ' + scenes[i].at(-1) } : {}) });
  }
  return (await api(u, 'open', { enabled: true })).card;
}
async function play(u, meet, choose = () => ({ mine: 0, guess: 0 })) {
  for (let round = meet.step; round < meet.of; round++) {
    meet = (await api(u, 'play', { meet: meet.id, round, ...choose(meet) })).meet;
  }
  return meet;
}
function skip(ms) {
  let now = Date.now() + ms;
  Date.now.mock.mockImplementation(() => now++);
}

test('A stranger appears one answer at a time, and only after the guess', async t => {
  const f = await fixture(t);
  const host = await f.member('fog_host'), guest = await f.member('fog_guest');
  await host.submit({ op: 'avatar69', avatar: 5 + 8 * (3 + 13 * (2 + 6 * 4)) });
  assert.equal((await home(guest)).ready, false);
  await start(guest, 404);
  assert.equal((await card(host, { why: 'عشان كده أريح للكل' })).picks.length, 3);
  assert.equal((await home(guest)).ready, true);

  let { meet } = await start(guest);
  const secret = JSON.stringify(meet);
  for (const word of [host.id, 'عشان', 'truth', 'person', 'avatar']) assert.ok(!secret.includes(word), word);
  assert.deepEqual([meet.step, meet.of, meet.look, meet.rounds], [0, 3, {}, []]);
  // Opening it again changes nothing.
  assert.equal((await start(guest)).meet.id, meet.id);
  assert.equal((await home(guest)).meet.scene, meet.scene);

  const truth = scene => scenes.indexOf(scene) % 3;
  const first = meet.scene;
  await api(guest, 'play', { meet: meet.id, round: 1, mine: 0, guess: 0 }, 409);
  await api(guest, 'play', { meet: meet.id, round: 0, mine: 3, guess: 0 }, 400);
  await api(host, 'play', { meet: meet.id, round: 0, mine: 0, guess: 0 }, 404);
  ({ meet } = await api(guest, 'play', { meet: meet.id, round: 0, mine: 1, guess: truth(first) }));
  assert.equal(meet.rounds[0].truth, truth(first));
  assert.equal(meet.rounds[0].why, 'عشان كده أريح للكل ' + first.at(-1));
  assert.deepEqual(meet.look, { sky: 2 });
  assert.equal(meet.hits, 1);
  // A repeated tap gets the same page. A different guess is too late.
  assert.equal((await api(guest, 'play', { meet: meet.id, round: 0, mine: 1, guess: truth(first) })).meet.step, 1);
  await api(guest, 'play', { meet: meet.id, round: 0, mine: 1, guess: (truth(first) + 1) % 3 }, 409);

  const second = meet.scene;
  ({ meet } = await api(guest, 'play', { meet: meet.id, round: 1, mine: truth(second), guess: (truth(second) + 1) % 3 }));
  assert.deepEqual(meet.look, { sky: 2, figure: 5, scene: 2 });
  assert.ok(!JSON.stringify(meet).includes(host.id));
  assert.deepEqual([meet.hits, meet.same], [1, first === 'official002' ? 2 : 1]);
  meet = await play(guest, meet);
  assert.equal(meet.done, true);
  assert.equal(meet.person.id, host.id);
  assert.equal(meet.rounds.length, 3);
  assert.equal((await home(guest)).meet.id, meet.id, 'the day keeps its stranger');

  // The other side sees the same rounds, and who came.
  const [came] = (await api(host, 'list', { who: 'came' })).people;
  assert.equal(came.person.id, guest.id);
  assert.deepEqual([came.hits, came.of, came.fresh], [meet.hits, 3, true]);
  const theirs = (await api(host, 'one', { meet: meet.id })).meet;
  assert.equal(theirs.side, 'host');
  assert.deepEqual(theirs.rounds.map(r => r.mine), meet.rounds.map(r => r.mine));
  const stranger = await f.member('fog_other');
  await api(stranger, 'one', { meet: meet.id }, 404);
});

test('One stranger a day, never the same one twice, and the least met come first', async t => {
  const f = await fixture(t);
  const guest = await f.member('day_guest'), hosts = [];
  for (const n of ['a', 'b', 'c', 'd']) { hosts.push(await f.member('day_' + n)); await card(hosts.at(-1)); }
  const seen = [];
  for (let i = 0; i < 3; i++) {
    const { meet } = await start(guest);
    const done = await play(guest, meet);
    seen.push(done.person.id);
    assert.equal((await start(guest)).meet.id, meet.id);
    skip(day);
  }
  assert.equal(new Set(seen).size, 3);
  // Somebody already followed is not a stranger.
  const last = hosts.find(h => !seen.includes(h.id));
  await guest.follow(last);
  assert.equal((await home(guest)).ready, false);
  await start(guest, 404);

  // The least met host gets the next visitor.
  const other = await f.member('day_other');
  assert.equal((await play(other, (await start(other)).meet)).person.id, last.id);
  // Moving the clock does not collect people.
  await api(other, 'start', { offset: 841 }, 400);
  for (const offset of [-840, 840, -840, 840]) {
    let result;
    try { result = await api(other, 'start', { offset }); } catch { continue; }
    if (!result.meet.done) await play(other, result.meet);
  }
  assert.ok((await f.db.prepare('SELECT COUNT(*) AS n FROM g88_meets WHERE guest=?').bind(other.id).first()).n <= 2);
});

test('A meeting left halfway waits for its visitor', async t => {
  const f = await fixture(t);
  const guest = await f.member('half_guest');
  for (const n of ['a', 'b']) await card(await f.member('half_' + n));
  let { meet } = await start(guest);
  ({ meet } = await api(guest, 'play', { meet: meet.id, round: 0, mine: 0, guess: 0 }));
  skip(3 * day);
  assert.equal((await home(guest)).meet.id, meet.id);
  assert.equal((await start(guest)).meet.step, 1);
  await play(guest, meet);
  skip(day);
  assert.notEqual((await start(guest)).meet.id, meet.id);
});

test('A card belongs to its owner: closed by default, three answers at least', async t => {
  const f = await fixture(t);
  const a = await f.member('own_a'), b = await f.member('own_b');
  assert.deepEqual((await home(a)).card, { open: false, met: 0, picks: [] });
  await api(a, 'open', { enabled: true }, 409);
  for (const bad of [{ scene: 'official999', vote: 0 }, { scene: 'toString', vote: 0 }, { scene: scenes[0], vote: 3 },
    { scene: scenes[0], vote: 1, why: 'x'.repeat(141) }, { scene: scenes[0], vote: 1, why: 'كلمني على 01012345678' }]) {
    await api(a, 'pick', bad, 400);
  }
  await card(a, { why: 'عشان مايزعلش' });
  assert.equal((await home(b)).ready, true);
  // Visiting fills the visitor's own card, and leaves it closed.
  const meet = await play(b, (await start(b)).meet, () => ({ mine: 2, guess: 1 }));
  const mine = (await home(b)).card;
  assert.equal(mine.open, false);
  assert.deepEqual(mine.picks.map(p => p.vote), [2, 2, 2]);
  assert.equal((await home(a)).ready, false, 'a closed card is never offered');
  // A reason leaves with the answer it explained.
  const [round] = meet.rounds;
  assert.ok(round.why);
  await api(a, 'pick', { scene: round.scene, vote: (round.truth + 1) % 3 });
  assert.equal((await api(b, 'one', { meet: meet.id })).meet.rounds[0].why, undefined);
  assert.equal((await api(b, 'one', { meet: meet.id })).meet.rounds[0].truth, round.truth);
  // Removing too much closes the card again.
  const { card: left } = await api(a, 'pick', { scene: scenes[1], vote: null });
  assert.deepEqual([left.open, left.picks.length], [false, 2]);
});

/** Two members who met: the guest finished the host's three situations. */
async function strangers(f, tag, options) {
  const host = await f.member(tag + '_host'), guest = await f.member(tag + '_guest');
  await card(host, options);
  const meet = await play(guest, (await start(guest)).meet);
  return { host, guest, meet };
}

test('A first message waits for an answer, and only the answer opens a conversation', async t => {
  const f = await fixture(t);
  const { host, guest, meet } = await strangers(f, 'talk');
  assert.deepEqual((await host.board()).meets, { asked: 0, told: 0, came: 1 });
  await guest.read(host, 403);
  await api(host, 'hello', { meet: meet.id, body: 'محدش كتبلي حاجة' }, 404);
  await api(host, 'reply', { meet: meet.id, body: 'محدش كتبلي حاجة' }, 404);
  await api(guest, 'hello', { meet: meet.id, body: 'ابعتلي على 01012345678' }, 400);
  await api(guest, 'hello', { meet: meet.id, body: 'ليه اخترت تسمعه للآخر؟' });
  // Until somebody answers it is one message, which can still be reworded.
  await api(guest, 'hello', { meet: meet.id, body: 'ليه اخترت تسمعه للآخر؟ حصل معايا كده.' });
  assert.deepEqual((await host.board()).meets, { asked: 1, told: 0, came: 1, hello: meet.id });
  const seen = (await api(host, 'one', { meet: meet.id })).meet;
  assert.equal(seen.hello.body, 'ليه اخترت تسمعه للآخر؟ حصل معايا كده.');
  assert.equal(seen.talk, undefined);
  for (const [a, b] of [[guest, host], [host, guest]]) await a.direct(b, 'send', { id: randomUUID(), body: 'محاولة من بره' }, 403);
  assert.equal((await host.read()).conversations.length, 0);

  await api(host, 'reply', { meet: meet.id, body: 'ابعتلي على 01012345678' }, 400);
  await api(host, 'reply', { meet: meet.id, body: 'عشان مرة محدش سمعني.' });
  assert.equal((await host.board()).meets, undefined);
  const board = await guest.board();
  assert.deepEqual([board.meets.told, board.meets.by, board.hasUnreadDirect], [1, host.id, true]);
  assert.deepEqual([board.talks, board.mutual], [[host.id], []]);
  assert.ok(board.members.some(m => m.id === host.id), 'the conversation has a name');
  assert.deepEqual((await host.board()).talks, [guest.id]);
  await api(guest, 'hello', { meet: meet.id, body: 'رسالة تانية' }, 409);
  await api(host, 'reply', { meet: meet.id, body: 'ردّ تاني' }, 409);

  const [row] = (await guest.read()).conversations;
  assert.deepEqual([row.member, row.unread, typeof row.lastAt], [host.id, true, 'string']);
  const page = await guest.read(host);
  assert.deepEqual(page.opening.lines.map(l => [l.mine, l.body]),
    [[true, 'ليه اخترت تسمعه للآخر؟ حصل معايا كده.'], [false, 'عشان مرة محدش سمعني.']]);
  assert.equal(page.opening.fresh, true);
  await api(guest, 'one', { meet: meet.id });
  assert.equal((await guest.board()).hasUnreadDirect, false);

  // From here on it is an ordinary sealed conversation.
  const id = randomUUID();
  await guest.direct(host, 'send', { id, body: 'فاهمك. أنا كمان.' });
  const theirs = await host.read(guest);
  assert.equal(await host.open(theirs, theirs.messages[0]), 'فاهمك. أنا كمان.');
  assert.deepEqual(theirs.opening.lines.map(l => l.mine), [false, true]);
  // Following each other afterwards does not start it over.
  await guest.follow(host);
  await host.follow(guest);
  const later = await guest.read(host);
  assert.deepEqual([later.channel, later.messages.length], [page.channel, 1]);
  assert.equal((await guest.read()).conversations.length, 1);
});

test('A conversation between strangers ends when either of them leaves', async t => {
  const f = await fixture(t);
  for (const [tag, end] of [
    ['leave', (a, b) => api(a, 'leave', { member: b.id })],
    ['unfollow', async (a, b) => { await a.follow(b); await a.submit({ op: 'follow', member: b.id, enabled: false }); }],
    ['wall', (a, b) => a.block(b)],
  ]) {
    const { host, guest, meet } = await strangers(f, tag);
    await api(guest, 'hello', { meet: meet.id, body: 'إيه اللي خلّاك تختار كده؟' });
    await api(host, 'reply', { meet: meet.id, body: 'حصلتلي قبل كده.' });
    await guest.direct(host, 'send', { id: randomUUID(), body: 'كمّل احكيلي' });
    await end(host, guest);
    await guest.read(host, 403);
    await host.read(guest, 403);
    await guest.direct(host, 'send', { id: randomUUID(), body: 'لسه هنا؟' }, 403);
    assert.equal((await guest.board()).talks, undefined, tag);
    // Nobody can be written to again by reopening the old meeting.
    if (tag !== 'wall') await api(guest, 'hello', { meet: meet.id, body: 'رسالة تانية' }, 409);
    await api(host, 'open', { enabled: false });
  }
});

test('A stranger can be passed over quietly, reported, or answered later', async t => {
  const f = await fixture(t);
  const boss = await f.member('pass_boss');
  f.admin(boss.id);
  const { host, guest, meet } = await strangers(f, 'pass', { why: 'سبب مؤذي في الكارت' });
  await api(guest, 'hello', { meet: meet.id, body: 'كلام مؤذي للي مستخبي' });
  await api(guest, 'pass', { meet: meet.id }, 404);
  await api(host, 'pass', { meet: meet.id });
  assert.equal((await host.board()).meets, undefined);
  // The guest sees a message without an answer, nothing more.
  assert.deepEqual(Object.keys((await api(guest, 'one', { meet: meet.id })).meet.hello).sort(), ['at', 'body']);
  assert.equal((await api(host, 'one', { meet: meet.id })).meet.hello.passed, true);

  // Each side reports only what the other one wrote.
  const hello = randomUUID(), why = randomUUID(), answer = randomUUID();
  await api(guest, 'report', { meet: meet.id, id: randomUUID(), part: 'hello', reason: 'abuse' }, 404);
  await api(host, 'report', { meet: meet.id, id: randomUUID(), part: 0, reason: 'abuse' }, 404);
  await api(host, 'reply', { meet: meet.id, body: 'ردّ مؤذي للي كتب' });
  await api(host, 'report', { meet: meet.id, id: hello, part: 'hello', reason: 'abuse' });
  assert.deepEqual([(await api(host, 'one', { meet: meet.id })).meet.hello.away, (await host.read(guest)).opening.lines.length], [true, 1]);
  await api(guest, 'report', { meet: meet.id, id: answer, part: 'answer', reason: 'abuse' });
  await api(guest, 'report', { meet: meet.id, id: why, part: 0, reason: 'abuse' });
  const seen = (await api(guest, 'one', { meet: meet.id })).meet;
  assert.deepEqual([seen.hello.answer, seen.hello.gone, seen.rounds[0].why], [undefined, true, undefined]);
  assert.ok(seen.rounds[1].why);
  assert.equal((await boss.board()).safety67.help84, 3);
  const item = await help(boss, 'read', { id: hello, queue: true });
  assert.deepEqual([item.scope, item.what, item.thread[0].text], ['meet', 'hello', 'كلام مؤذي للي مستخبي']);
  for (const u of [host, guest]) assert.ok(!JSON.stringify(item).includes(u.id));
  for (const id of [hello, answer, why]) await help(boss, 'resolve', { id, queue: true, answer: 'شكرًا، شلناها.', remove: true });
  const row = await f.db.prepare('SELECT hello,answer FROM g88_meets').first();
  assert.deepEqual([row.hello, row.answer], [null, null]);
  for (const p of [host, guest]) {
    const { hello } = (await api(p, 'one', { meet: meet.id })).meet;
    assert.deepEqual([hello.away, hello.gone, hello.body, hello.answer], [true, true, undefined, undefined]);
    assert.equal((await p.board()).meets?.asked ?? 0, 0);
  }
  assert.equal((await home(host)).card.picks.filter(p => p.why).length, 2);
});

test('Words between strangers can be taken back, and people who met are not offered again', async t => {
  const f = await fixture(t);
  const { host, guest, meet } = await strangers(f, 'back');
  await api(guest, 'hello', { meet: meet.id, body: 'رسالة هسحبها' });
  await api(guest, 'hello', { meet: meet.id, body: null });
  assert.equal((await host.board()).meets?.asked ?? 0, 0);
  assert.equal((await api(host, 'one', { meet: meet.id })).meet.hello, undefined);
  await api(host, 'reply', { meet: meet.id, body: 'ردّ على ولا حاجة' }, 404);
  await api(guest, 'hello', { meet: meet.id, body: 'رسالة أحسن' });
  await api(host, 'reply', { meet: meet.id, body: 'ردّ هسحبه' });
  await api(host, 'reply', { meet: meet.id, body: null });
  assert.equal((await api(guest, 'one', { meet: meet.id })).meet.hello.gone, true);
  assert.deepEqual((await guest.read(host)).opening.lines.map(l => l.body), ['رسالة أحسن']);
  // The host already knows this guest, so they are no stranger to them.
  await api(guest, 'open', { enabled: true });
  assert.equal((await home(host)).ready, false);
  const { file } = await guest.submit({ op: 'safety67', choice: 'mine86' });
  assert.deepEqual(file.messages_to_strangers.map(m => m.hello), ['رسالة أحسن']);
});

test('A block, a suspension and a closed account all end it cleanly', async t => {
  const f = await fixture(t);
  const boss = await f.member('end_boss');
  f.admin(boss.id);
  const login = credentials('end_host'), host = f.client();
  await host.account('register', login);
  await host.join(1);
  const guest = await f.member('end_guest'), other = await f.member('end_other');
  await card(host);
  await card(other);
  const met = await play(guest, (await start(guest)).meet);
  const first = met.person.id === host.id ? host : other, second = first === host ? other : host;
  await first.block(guest);
  assert.equal((await api(guest, 'list', { who: 'met' })).people.length, 0);
  assert.equal((await api(first, 'list', { who: 'came' })).people.length, 0);
  await api(guest, 'one', { meet: met.id }, 404);
  // The block also keeps them apart from then on.
  skip(day);
  const { meet } = await start(guest);
  assert.equal((await play(guest, meet)).person.id, second.id);

  const third = await f.member('end_third');
  await f.db.prepare(`INSERT INTO g72_items(kind,id,actor,target,data,created_at,updated_at)
    VALUES('safetyCase','stop',?1,?1,?2,1,1)`).bind(second.id, JSON.stringify({ status: 'hidden', until: Date.now() + day, history: [] })).run();
  assert.notEqual((await play(third, (await start(third)).meet)).person.id, second.id);
  await f.db.prepare("DELETE FROM g72_items WHERE id='stop'").run();

  const backup = await boss.raw({ op: 'safety67', choice: 'backup86', action: 'page', table: 'g88_picks', after: 0 });
  assert.ok(backup.rows.length >= 6);
  const { file } = await host.submit({ op: 'safety67', choice: 'mine86' });
  assert.equal(file.my_card.length, 3);
  await host.account('closeAccount', login);
  assert.equal((await f.db.prepare('SELECT COUNT(*) AS n FROM g88_talks WHERE a=?1 OR b=?1').bind(host.id).first()).n, 0);
  for (const table of ['g88_cards', 'g88_picks']) {
    assert.equal((await f.db.prepare(`SELECT COUNT(*) AS n FROM ${table} WHERE member=?`).bind(host.id).first()).n, 0, table);
  }
  assert.equal((await f.db.prepare('SELECT COUNT(*) AS n FROM g88_meets WHERE host=?1 OR guest=?1').bind(host.id).first()).n, 0);
});

test('A member sees how strangers pictured the answers now on the card', async t => {
  const f = await fixture(t);
  const boss = await f.member('mirror_boss');
  f.admin(boss.id);
  const host = await f.member('mirror_host');
  assert.deepEqual((await api(host, 'mirror')).mirror, { people: 0, of: 0, hits: 0, scenes: [] });
  await card(host, { why: 'سبب مكتوب' });   // votes 0, 1, 2
  // Four visitors all expect the first choice. Only one of them would do it.
  for (let i = 0; i < 4; i++) {
    const guest = await f.member('mirror_' + i);
    await play(guest, (await start(guest)).meet, () => ({ mine: i ? 1 : 0, guess: 0 }));
  }
  // Somebody who stopped halfway has not said enough.
  const half = await f.member('mirror_half');
  const { meet } = await start(half);
  await api(half, 'play', { meet: meet.id, round: 0, mine: 0, guess: 0 });

  const { mirror } = await api(host, 'mirror');
  assert.deepEqual([mirror.people, mirror.of, mirror.hits], [4, 12, 4]);
  const at = id => mirror.scenes.find(s => s.scene === id);
  assert.deepEqual(at(scenes[0]), { scene: scenes[0], vote: 0, people: 4, guess: [4, 0, 0], alike: 1 });
  assert.deepEqual(at(scenes[1]), { scene: scenes[1], vote: 1, people: 4, guess: [4, 0, 0], alike: 3 });
  assert.ok(!JSON.stringify(mirror).includes('سبب'));
  // Guesses about an old answer do not describe the new one.
  await api(host, 'pick', { scene: scenes[1], vote: 2 });
  await api(host, 'pick', { scene: scenes[2], vote: null });
  const later = (await api(host, 'mirror')).mirror;
  assert.deepEqual(later.scenes.map(s => s.scene), [scenes[0]]);
  assert.equal(later.people, 4);
  // The owner learns that people meet, never who.
  await api(host, 'pick', { scene: scenes[3], vote: 0 });
  await api(host, 'open', { enabled: true });
  const panel = (await boss.submit({ op: 'safety67', choice: 'owner83', action: 'view' })).strangers;
  assert.deepEqual(panel, { open: 1, met: 5 });
});

test('Earlier choices reach the card only when their owner asks', async t => {
  const f = await fixture(t);
  const a = await f.member('early_a'), b = await f.member('early_b');
  const vote = (u, scenario, value) => u.submit({ op: 'place69', task: 'vote', scenario, vote: value });
  await vote(a, 'friend', 2);
  await vote(a, 'official005', 0);
  await vote(b, 'work', 1);
  await a.submit({ op: 'place69', task: 'answer', scenario: 'official006', vote: 1, action: 'أسأل الأول قبل ما أقرر', why: 'عشان أفهم الموضوع كويس' });
  await api(a, 'pick', { scene: 'official005', vote: 1, why: 'غيّرت رأيي' });
  assert.equal((await api(a, 'earlier')).earlier, 2);
  assert.equal((await home(a)).card.picks.length, 1, 'nothing moves by itself');
  const { card: full } = await api(a, 'bring');
  assert.deepEqual(new Map(full.picks.map(p => [p.scene, p.vote])), new Map([['official005', 1], ['friend', 2], ['official006', 1]]));
  assert.deepEqual([full.open, full.picks.filter(p => p.why).length], [false, 1]);
  assert.equal((await api(a, 'earlier')).earlier, 0);
  await api(a, 'bring');

  // Playing an example again never erases a written reason.
  const why = async () => (await home(a)).card.picks.find(p => p.scene === 'official005').why;
  await api(a, 'pick', { scene: 'official005', vote: 1 });
  assert.equal(await why(), 'غيّرت رأيي');
  await api(a, 'pick', { scene: 'official005', vote: 1, why: null });
  assert.equal(await why(), undefined);
  await api(a, 'pick', { scene: 'official005', vote: 1, why: 'رجعت' });
  await api(a, 'pick', { scene: 'official005', vote: 2 });
  assert.equal(await why(), undefined);

  // A card has room for 24.
  const c = await f.member('early_c');
  for (let i = 11; i < 34; i++) await api(c, 'pick', { scene: 'official0' + i, vote: 0 });
  for (const s of ['friend', 'work', 'trust']) await vote(c, s, 0);
  assert.equal((await api(c, 'earlier')).earlier, 1);
  assert.equal((await api(c, 'bring')).card.picks.length, 24);
  assert.equal((await api(c, 'earlier')).earlier, 0);
});

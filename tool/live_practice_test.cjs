// The live Worker, isolated user sessions and an in-memory migration chain.
// No credentials, posts or notifications reach the hosted community.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const first = 'هسأله إذا كان حابب يتكلم دلوقتي.';
const action = 'استنيت بعد الاجتماع وسألته ينفع نتكلم.';
const result = 'اتفقنا إنه يطلب المساعدة بنفسه لما يحتاجها.';
const body = action + '\n\n' + result;
const step = (parent, replyTo, intent = 'moveHear', text = first) => ({
  op: 'publish', kind: 'reply', id: randomUUID(), topic: 'life', parent, replyTo, intent, body: text,
});
const practice = (quoteId, intent = 'didTry', text = body) => ({
  op: 'publish', id: randomUUID(), kind: 'story', topic: 'work', quoteId, intent, body: text,
});
const row = (view, id) => view.posts.find(p => p.id === id);
const credits = (view, id) => view.activity.filter(a => a.kind === 'quote' && a.post === id);
const reject = async (actor, draft, status, error) =>
  assert.deepEqual(await actor.submit(draft, status), { error });
const missing = (actor, draft) => reject(actor, draft, 404, 'gh_missing');
const report = (actor, post) => actor.submit({ op: 'report', post, reason: 'privacy' });
const withdraw = (actor, post) => actor.submit({ op: 'withdraw', post });
const unlink = (actor, post) => actor.submit({ op: 'unlink', post });

async function setup(t) {
  const { member, db } = await fixture(t);
  const host = await member('host', 0), guide = await member('guide', 1), reader = await member('reader', 2);
  const root = await host.publish('حد من الفريق اتلخبط في عرضه. لو مكاننا تبدأ بإيه؟');
  const choice = step(root);
  await guide.submit(choice);
  return { host, guide, reader, root, choice, member, db };
}

function detached(view, story) {
  const item = row(view, story.id);
  assert.equal(item.body, story.body);
  assert.equal(item.intent, story.intent);
  assert.equal(item.quote_id, undefined);
  assert.equal(item.quote_unavailable, true);
  assert.deepEqual(credits(view, story.id), []);
}

test('own and peer practice stories refer to an exact prior choice, with no self notification', async t => {
  const { host, guide, reader, root, choice, db } = await setup(t);
  const next = step(root, undefined, 'moveWait', 'هستنى إشارة قبل ما أعرض عليه مساعدة.');
  await guide.submit(next);
  const mine = practice(choice.id);
  const peer = practice(choice.id, 'didAdjust');
  const rethink = practice(next.id, 'didRethink');
  await guide.submit(mine);
  await Promise.all([reader.submit(peer), reader.submit(peer)]);
  await host.submit(rethink);
  for (const client of [guide, reader, host]) {
    const view = await client.board();
    for (const story of [mine, peer, rethink]) {
      assert.equal(view.posts.filter(p => p.id === story.id).length, 1);
      const item = row(view, story.id);
      assert.equal(item.kind, 'story');
      assert.equal(item.topic, 'work');
      assert.equal(item.parent_id, null);
      assert.equal(item.quote_id, story.quoteId);
      assert.equal(item.intent, story.intent);
      assert.equal(item.body, body);
      assert.ok(item.created_at > row(view, story.quoteId).created_at);
      const notices = credits(view, story.id);
      assert.equal(notices.length, client === guide && story !== mine ? 1 : 0);
      if (notices.length) assert.equal(notices[0].actor, item.author_id);
    }
  }
  assert.equal((await db.prepare('SELECT body FROM g47_entries WHERE id=?').bind(peer.id).first()).body, body);
  assert.ok(!body.includes(first));
  const reply = (await host.submit({
    ...step(peer.id, null, 'ask', 'إيه اللي خلاه يغيّر رأيه؟'), topic: peer.topic,
  })).id;
  await guide.submit({ op: 'impact', post: peer.id, kind: 'support' });
  await reader.submit({ op: 'save', post: mine.id, enabled: true });
  const view = await reader.board();
  assert.ok(view.activity.some(x => x.kind === 'reply' && x.post === reply && x.actor === host.id));
  assert.ok(view.activity.some(x => x.kind === 'impact' && x.post === peer.id && x.actor === guide.id));
  assert.ok(view.saved.includes(mine.id));
  await missing(reader, { op: 'unlink', post: peer.id });
  await unlink(guide, mine.id);
  await unlink(guide, peer.id);
  await unlink(guide, peer.id);
  await reader.submit(peer);
  const after = await guide.board();
  detached(after, mine);
  detached(after, peer);
  assert.equal(row(after, rethink.id).quote_id, next.id);
  assert.equal(row(after, reply).parent_id, peer.id);
  assert.equal(row(after, choice.id).body, first);
});

test('only a linked proposal can start a practice story, with two independently screened passages', async t => {
  const { host, guide, reader, root, choice } = await setup(t);
  const draft = practice(choice.id);
  const note = await host.publish('قعدنا شوية وسمعنا رأي باقي الفريق.', root);
  // Isolate shape and permission checks from the per-minute write limit.
  let clock = Date.now();
  Date.now.mock.mockImplementation(() => (clock += 65000));
  for (const invalid of [
    { ...draft, kind: 'reply', parent: root }, { ...draft, kind: 'ask' },
    { ...draft, parent: root }, { ...draft, replyTo: choice.id },
    { ...draft, intent: 'didUnknown' }, practice(undefined), practice(null),
    ...[action, action + '\n' + result, action + '\r\n\r\n' + result,
      action + '\n\n\n' + result, action + '\n\n' + result + '\n\n' + first,
      action + '\n\n  ' + action, action + '\n\n' + action + '\u200d',
      action + '\n\n......', action + '\u2028' + first + '\n\n' + result,
      'أ'.repeat(600) + '\n\n' + result, action + '\n\n' + 'أ'.repeat(600),
      'أسأل😀\n\n' + result, action + '\n\nأسأل😀',
    ].map(text => ({ ...draft, body: text })),
  ]) await reject(reader, invalid, 400, 'gh_invalid');
  for (const text of ['example.com\n\n' + result, action + '\n\nيوزر @اسم',
    'المعاد ١٢٣\n\n٤٥٦٧ الصبح']) {
    await reject(reader, { ...draft, body: text }, 400, 'gh_contact');
  }
  await reject(reader, { ...draft, body: action + '\n\nيا غبي' }, 400, 'gh_abuse');
  for (const id of [root, note, randomUUID()]) await missing(reader, practice(id));
  for (const text of [first + '\n\n' + result, action + '\n\n  ' + first]) {
    await missing(reader, { ...draft, body: text });
  }
  // No new permission for ordinary self-links, even without an intent.
  for (const intent of ['advice', null]) await missing(guide, practice(choice.id, intent));
  const small = practice(choice.id, 'didTry', 'أسأله😀  \n\n  أسمعه😀');
  await reader.submit(small);
  await reader.submit({ ...small, body: 'أسأله😀\n\nأسمعه😀' });
  const max = practice(choice.id, 'didTry', 'أ'.repeat(599) + '\n\n' + 'ب'.repeat(599));
  await reader.submit(max);
  await missing(host, practice(small.id));
  const view = await guide.board();
  assert.equal(row(view, small.id).body, 'أسأله😀\n\nأسمعه😀');
  assert.equal(row(view, max.id).body, max.body);
  assert.equal(row(view, draft.id), undefined);
});

test('blocking, reporting, unlinking or withdrawal removes stale attribution on every refresh', async t => {
  const { host, guide, reader, root, choice, member } = await setup(t);
  const observer = await member('observer', 3);
  const story = practice(choice.id);
  await reader.submit(story);
  await report(observer, choice.id);
  for (const query of ['', '?post=' + story.id, '?person=' + reader.id]) {
    const view = await observer.board(query);
    detached(view, story);
    assert.ok(!JSON.stringify(view).includes(choice.id));
  }
  await missing(observer, practice(choice.id));
  assert.equal(row(await host.board(), story.id).quote_id, choice.id);
  await reader.block(guide);
  detached(await host.board(), story);
  detached(await reader.board(), story);
  assert.equal(row(await guide.board(), story.id), undefined);
  await missing(reader, practice(choice.id));
  await reader.submit({ op: 'block', member: guide.id, enabled: false });
  await report(reader, root);
  detached(await guide.board(), story);
  detached(await host.board(), story);
  await missing(reader, practice(choice.id));
  const second = practice(choice.id);
  await host.submit(second);
  await withdraw(guide, choice.id);
  detached(await host.board(), second);
  detached(await reader.board(), second);
  await missing(host, practice(choice.id));
  await withdraw(host, second.id);
  await reject(host, second, 409, 'gh_invalid');
  assert.equal(row(await guide.board(), second.id), undefined);
});

test('a move on a reply cannot reconnect a blocked or withdrawn addressee through a third account', async t => {
  const { host, guide, reader, root, member } = await setup(t);
  const partner = await member('partner', 3);
  const comment = await partner.publish('الجملة اللي وقفت فيها عارفها كويس.', root);
  const choice = step(root, comment);
  await guide.submit(choice);
  const story = practice(choice.id);
  await reader.submit(story);
  assert.equal(row(await host.board(), story.id).quote_id, choice.id);
  await partner.block(reader);
  detached(await host.board(), story);
  detached(await guide.board(), story);
  await missing(reader, practice(choice.id));
  await partner.submit({ op: 'block', member: reader.id, enabled: false });
  assert.equal(row(await guide.board(), story.id).quote_id, choice.id);
  await report(guide, comment);
  detached(await host.board(), story);
  await missing(reader, practice(choice.id));
  await withdraw(partner, comment);
  detached(await reader.board(), story);
  await missing(host, practice(choice.id));
});

test('practice links restore old moves, credited replies and roots beyond the ordinary windows', async t => {
  const { host, guide, reader, root, db, member } = await setup(t);
  const earlier = await reader.publish('ممكن تسأله بعد ما يتكلم؟', root);
  const update = step(root, earlier, 'tried', 'سألته بعد ما خلص الاجتماع.');
  await host.submit(update);
  const choice = step(root, update.id, 'moveTalk');
  await guide.submit(choice);
  const story = practice(choice.id);
  await reader.submit(story);
  const filler = await host.publish('قصة تانية خالص.');
  // Populate the history over time, outside the rapid-copy window.
  let clock = Date.now();
  Date.now.mock.mockImplementation(() => clock++);
  for (let i = 0; i < 36; i++) {
    clock += 185000;
    await host.submit(step(filler, undefined, 'repaired'));
  }
  const flood = (count, id) => db.prepare(`WITH RECURSIVE seq(n) AS (
      VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<?
    ) INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at)
      SELECT lower(hex(randomblob(16))),?,'life',?,'موقف تاني',?,?+n FROM seq`)
    .bind(count, host.id, id ? 'reply' : 'story', id, Date.now()).run();
  await flood(1100, filler);
  await flood(90, null);
  const visitor = await member('visitor', 3);
  const view = await visitor.board();
  assert.equal(row(view, story.id).quote_id, choice.id);
  assert.equal(row(view, choice.id).reply_to, update.id);
  assert.equal(row(view, update.id).reply_to, earlier);
  assert.equal(row(view, earlier).parent_id, root);
  assert.ok(row(view, root));
  await withdraw(reader, earlier);
  detached(await visitor.board('?post=' + story.id), story);
  await missing(reader, practice(choice.id));
});

test('practice shares the daily story quota and idempotent retries survive source unavailability', async t => {
  const { reader, guide, choice, db } = await setup(t);
  const story = practice(choice.id);
  await reader.submit(story);
  await db.prepare(`WITH RECURSIVE seq(n) AS (
      VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<44
    ) INSERT INTO g47_entries(id,author_id,topic,kind,created_at)
      SELECT lower(hex(randomblob(16))),?,'work','story',? FROM seq`)
    .bind(reader.id, Date.now()).run();
  await reject(reader, practice(choice.id), 429, 'gh_limit');
  await reject(reader, { ...story, intent: 'didAdjust' }, 409, 'gh_invalid');
  await withdraw(guide, choice.id);
  await reader.submit(story);
  detached(await reader.board(), story);
  await withdraw(reader, story.id);
  await reject(reader, { ...practice(choice.id), quoteId: undefined, intent: null }, 429, 'gh_limit');
});

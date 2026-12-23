// Exercises a real Worker over a fresh in-memory database. GH_WORKER_FILE
// can point to the staged release. No requests go to a deployed site.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const react = (post, kind = 'understood') => ({ op: 'impact', post, kind });
const thank = (impact, enabled = true) => ({ op: 'thank', impact, enabled });
const event = (view, kind, post, actor) => view.activity.find(
  row => row.kind === kind && row.post === post && row.actor === actor.id);
const received = async (owner, post, reader) => event(await owner.board(), 'impact', post, reader);
const returned = async (reader, post, owner) => event(await reader.board(), 'thanks', post, owner);

async function setup(t) {
  const { member, db, client } = await fixture(t);
  const host = await member('host', 1);
  const owner = await member('writer', 2);
  const reader = await member('reader', 3);
  const root = await host.publish('إزاي بتواجه موقف مش سهل؟');
  const reply = await owner.publish('بسأل الأول، وباخد وقتي قبل الرد.', root);
  return { host, owner, reader, root, reply, db, client };
}

test('thanks are private to exactly two people on both posts and replies', async t => {
  const { host, owner, reader, root, reply, client } = await setup(t);
  await host.watch(root, true);
  await owner.watch(root, true);
  for (const [post, writer, other] of [[root, host, owner], [reply, owner, host]]) {
    await reader.submit(react(post));
    await other.submit(react(post, 'support'));
    const initial = await received(writer, post, reader);
    assert.equal(initial.thanked, false);
    const payload = thank(initial.id);
    await client().submit(payload, 401);
    await writer.submit(thank('not-an-impact'), 400);
    await writer.submit(thank(initial.id, 'true'), 400);
    await writer.submit({ op: 'thank', impact: initial.id }, 400);
    await writer.submit(thank(randomUUID()), 404);
    await writer.submit(thank(post), 404);
    for (const outsider of [reader, other]) {
      await outsider.submit({ ...payload, actor: writer.id, post }, 404);
    }
    assert.equal(await returned(reader, post, writer), undefined);
    await Promise.all([writer.submit(payload), writer.submit(payload)]);
    const view = await reader.board();
    const thanks = event(view, 'thanks', post, writer);
    assert.ok(thanks.created_at > initial.created_at);
    assert.deepEqual(thanks, {
      id: initial.id, kind: 'thanks', actor: writer.id, post,
      effect: initial.effect, created_at: thanks.created_at,
    });
    assert.deepEqual(view.impact_summary, []);
    assert.deepEqual(await received(writer, post, reader), { ...initial, thanked: true });
    assert.equal((await received(writer, post, other)).thanked, false);
    for (const scope of ['', '?post=' + post, '?person=' + writer.id, '?person=' + reader.id]) {
      const third = await other.board(scope);
      assert.ok(!JSON.stringify(third).includes(initial.id));
      assert.ok(!event(third, 'thanks', post, writer));
      assert.ok(third.posts.some(entry => entry.id === post));
    }
    for (const participant of [writer, reader, other]) {
      assert.doesNotMatch(JSON.stringify((await participant.board()).posts), /impact|thank/);
    }
    await reader.submit({ op: 'seen' });
    await writer.submit(payload);
    await reader.submit(react(post));
    const replay = await reader.board();
    assert.deepEqual(event(replay, 'thanks', post, writer), thanks);
    assert.ok(replay.seenAt >= thanks.created_at);
    assert.equal(replay.activity.filter(e => e.id === initial.id).length, 1);
    await writer.submit(thank(initial.id, false));
    await writer.submit(thank(initial.id, false));
    assert.equal(await returned(reader, post, writer), undefined);
    assert.deepEqual(await received(writer, post, reader), initial);
    assert.equal((await reader.board()).my_impacts[(post === root ? 'post:' : 'reply:') + post],
      'understood');
  }
});

test('changing, removing and recreating a reaction revoke stale thanks, including concurrent changes', async t => {
  const { owner, reader, reply } = await setup(t);
  await reader.submit(react(reply));
  const first = await received(owner, reply, reader);
  await owner.submit(thank(first.id));
  await reader.submit(react(reply, 'relief'));
  const second = await received(owner, reply, reader);
  assert.notEqual(second.id, first.id);
  assert.equal(second.thanked, false);
  assert.equal(await returned(reader, reply, owner), undefined);
  await owner.submit(thank(second.id));
  await owner.submit(thank(first.id, false), 404);
  assert.equal((await returned(reader, reply, owner)).effect, 'relief');
  await reader.submit(react(reply));
  const third = await received(owner, reply, reader);
  assert.ok(![first.id, second.id].includes(third.id));
  await owner.submit(thank(first.id), 404);
  // The stale operation can commit before the change or be rejected after it.
  // Neither ordering may acknowledge the replacement.
  const results = await Promise.allSettled([
    owner.submit(thank(third.id)),
    reader.submit(react(reply, 'support')),
  ]);
  assert.equal(results[1].status, 'fulfilled');
  if (results[0].status === 'rejected') assert.equal(results[0].reason.actual, 404);
  const fourth = await received(owner, reply, reader);
  assert.notEqual(fourth.id, third.id);
  assert.equal(fourth.thanked, false);
  assert.equal(await returned(reader, reply, owner), undefined);
  await owner.submit(thank(fourth.id));
  await reader.submit(react(reply, null));
  assert.equal(await received(owner, reply, reader), undefined);
  assert.equal(await returned(reader, reply, owner), undefined);
  await reader.submit(react(reply, 'support'));
  await owner.submit(thank(fourth.id), 404);
  assert.equal((await received(owner, reply, reader)).thanked, false);
});

test('blocks, reports and withdrawals prevent thank delivery even under a third-party root', async t => {
  const { host, owner, reader, root, reply } = await setup(t);
  await reader.submit(react(reply));
  const initial = await received(owner, reply, reader);
  await owner.submit(thank(initial.id));
  const checkHidden = async (post, id) => {
    for (const viewer of [owner, reader, host]) {
      const board = await viewer.board('?post=' + post);
      assert.ok(!JSON.stringify(board).includes(id));
    }
    await owner.submit(thank(id), 404);
    await owner.submit(thank(id, false), 404);
  };
  for (const [actor, peer] of [[reader, owner], [owner, reader], [host, owner], [reader, host]]) {
    await actor.block(peer);
    await checkHidden(reply, initial.id);
    await actor.submit({ op: 'block', member: peer.id, enabled: false });
  }
  await reader.submit({ op: 'report', post: reply, reason: 'privacy' });
  await checkHidden(reply, initial.id);
  const newReply = await owner.publish('رجعت اعتذرت.', root);
  await reader.submit(react(newReply));
  const next = await received(owner, newReply, reader);
  await owner.submit(thank(next.id));
  await owner.submit({ op: 'report', post: root, reason: 'privacy' });
  await checkHidden(newReply, next.id);

  const nextRoot = await host.publish('إيه اللي حصل بعد النقاش؟');
  const kept = await owner.publish('اتفقنا على طريقة جديدة.', nextRoot);
  const withdrawn = await owner.publish('حاولنا تاني.', nextRoot);
  await reader.submit(react(kept));
  await reader.submit(react(withdrawn));
  const visible = await received(owner, kept, reader);
  const removed = await received(owner, withdrawn, reader);
  await owner.submit(thank(visible.id));
  await owner.submit(thank(removed.id));
  await owner.submit({ op: 'withdraw', post: withdrawn });
  await checkHidden(withdrawn, removed.id);
  assert.equal((await returned(reader, kept, owner)).id, visible.id);
  await host.submit({ op: 'withdraw', post: nextRoot });
  await checkHidden(kept, visible.id);
});

test('private activity can reopen an exact nested reply beyond both public feed windows', async t => {
  const { host, owner, reader, root, reply, db } = await setup(t);
  const nested = await owner.publish('قابلته واتكلمنا بهدوء.', root, reply);
  await reader.submit(react(nested));
  const initial = await received(owner, nested, reader);
  // Age the thread out of both the public window and the author's own posts.
  const newer = await owner.publish('موقف مختلف.');
  const insert = db.prepare(`INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at)
    VALUES (?, ?, 'life', ?, 'another entry', ?, ?)`);
  for (let n = 0; n < 700; n++) {
    await insert.bind(randomUUID(), owner.id, n < 85 ? 'story' : 'reply',
      n < 85 ? null : newer, Date.now()).run();
  }
  assert.equal((await received(owner, nested, reader)).id, initial.id);
  assert.ok(!(await reader.board()).posts.some(row => row.id === nested));
  await owner.submit(thank(initial.id));
  const board = await reader.board();
  assert.equal(event(board, 'thanks', nested, owner).id, initial.id);
  assert.equal(board.posts.find(row => row.id === nested).reply_to, reply);
  assert.equal(board.posts.find(row => row.id === reply).parent_id, root);
  assert.equal(board.posts.find(row => row.id === root).author_id, host.id);
  assert.ok(board.activity.length <= 80);
  await owner.submit(thank(initial.id, false));
  assert.ok(!(await reader.board()).posts.some(row => row.id === nested));
});

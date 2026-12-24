// node --test tool/worker_integration_test.cjs
// Set GH_WORKER_FILE to the staged dist/server/index.js to verify the exact release.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

test('Only a server session grants access, and logout invalidates it across requests', async t => {
  const { client, member } = await fixture(t);
  const owner = client(), other = await member('other');
  const login = credentials('مالك');
  await owner.account('register', login);
  await owner.join(4);
  const publicId = owner.id;
  const story = await owner.publish('بسمع الأول قبل ما أحكم.');
  const unsigned = client({ 'oai-authenticated-user-id': publicId });
  assert.deepEqual(await unsigned.board(), { signedIn: false });
  await unsigned.submit({ op: 'join', avatar: 4, adult: true }, 401);
  await unsigned.read(undefined, 401);

  const visitor = client();
  assert.equal(await visitor.account('register', login, 409), 'gh_taken');
  const anotherPassword = credentials('temporary').password;
  assert.equal(await visitor.account('login', { ...login, password: anotherPassword }, 401), 'gh_login');
  assert.deepEqual(await visitor.board(), { signedIn: false });

  const [mine, theirs] = await Promise.all([owner.board(), other.board()]);
  assert.equal(mine.me.id, publicId);
  assert.equal(theirs.me.id, other.id);
  assert.notEqual(theirs.me.id, mine.me.id);
  assert.equal(theirs.posts.find(p => p.id === story).author_id, publicId);

  await owner.account('logout');
  assert.deepEqual(await owner.board(), { signedIn: false });
  await owner.submit({ op: 'withdraw', post: story }, 401);
  await owner.read(undefined, 401);
  assert.equal((await other.board()).me.id, other.id);
  await visitor.account('login', login);
  assert.equal(visitor.id, publicId);
  assert.ok((await visitor.board()).posts.some(p => p.id === story));
  assert.deepEqual(await owner.board(), { signedIn: false });
  await visitor.submit({ op: 'withdraw', post: story });
  assert.deepEqual((await other.board()).posts, []);
});

test('Empty-account cleanup requires proof, withdrawn messages and revoked access', async t => {
  const { client } = await fixture(t);
  const pending = client(), unused = credentials('unused');
  await pending.account('register', unused);
  await pending.account('closeEmpty', unused);
  assert.deepEqual(await pending.board(), { signedIn: false });

  const a = client(), b = client(), first = credentials('one'), second = credentials('two');
  await a.account('register', first);
  await b.account('register', second);
  await a.join(3);
  await b.join(5);
  const wrong = { ...first, password: credentials('temporary').password };
  assert.equal(await a.account('closeEmpty', wrong, 401), 'gh_login');
  await a.follow(b);
  await b.follow(a);
  const initial = { id: randomUUID(), body: 'ممكن أحكي لك عن موقف حصل لي؟' };
  const answer = { id: randomUUID(), body: 'طبعاً، أنا سامعك.' };
  await a.direct(b, 'send', initial);
  await b.direct(a, 'send', answer);
  assert.equal(await a.account('closeEmpty', first, 409), 'gh_not_empty');
  await a.direct(b, 'withdraw', { id: initial.id });
  await b.direct(a, 'withdraw', { id: answer.id });
  for (const [user, peer] of [[a, b], [b, a]]) {
    assert.deepEqual((await user.read(peer)).messages, []);
  }
  await a.submit({ op: 'follow', member: b.id, enabled: false });
  await b.submit({ op: 'follow', member: a.id, enabled: false });
  await a.account('closeEmpty', first);
  assert.deepEqual(await a.board(), { signedIn: false });
  assert.deepEqual((await b.board('?person=' + a.id)).members, []);
  await b.account('closeEmpty', second);
  assert.deepEqual(await b.board(), { signedIn: false });
  assert.equal(await client().account('login', first, 401), 'gh_login');
  assert.equal(await client().account('login', second, 401), 'gh_login');
});

test('Worker routes two independent accounts from public replies to mutual chat, then revokes access on block', async t => {
  const { request, client, member, db } = await fixture(t);
  const asset = await request('/version.json');
  assert.match(asset.headers.get('Cache-Control'), /^private, no-cache$/);
  assert.deepEqual(await asset.json(), { release: 'fixture' });
  const region = await request('/api/display-language', { headers: { 'CF-IPCountry': 'EG' } });
  assert.equal(await region.text(), 'ar');

  const guest = client();
  assert.deepEqual(await guest.board(), { signedIn: false });
  await guest.submit({ op: 'join', avatar: 2, adult: true }, 401);
  await guest.read(undefined, 401);
  const a = await member('first', 3), b = await member('second', 3);
  assert.notEqual(a.id, b.id);
  assert.deepEqual((await b.board()).posts, []);

  const story = {
    op: 'publish', id: randomUUID(), topic: 'work', kind: 'story', intent: 'listen',
    body: 'حاولت أتكلم في الاجتماع وكل مرة حد يقاطعني.',
  };
  await a.submit(story);
  assert.equal((await b.board()).posts[0].body, story.body);
  const answer = {
    op: 'publish', kind: 'reply', topic: story.topic, id: randomUUID(), parent: story.id,
    body: 'تحب أشاركك اقتراح؟',
  };
  await b.submit(answer);
  const boundary = { ...answer, id: randomUUID(), replyTo: answer.id, body: 'محتاج حد يسمعني بس.' };
  await a.submit(boundary);
  const followUp = { ...answer, id: randomUUID(), replyTo: boundary.id, body: 'تمام، أنا سامعك.' };
  await b.submit(followUp);
  const snapshot = await a.board();
  const rows = new Map(snapshot.posts.map(p => [p.id, p]));
  assert.equal(rows.get(followUp.id).reply_to, boundary.id);
  assert.equal(rows.get(boundary.id).reply_to, answer.id);
  assert.equal(rows.get(followUp.id).author_id, rows.get(answer.id).author_id);
  assert.ok(snapshot.activity.some(item => item.post === followUp.id && item.actor === b.id));

  await a.submit({ op: 'follow', member: b.id, enabled: true });
  await a.send(b, 'رسالة قبل المتابعة المتبادلة', 403);
  await b.submit({ op: 'follow', member: a.id, enabled: true });
  assert.deepEqual((await a.board()).mutual, [b.id]);
  const privateBody = 'شكراً إنك سمعتني النهارده.';
  await a.send(b, privateBody);
  const inbox = await b.read();
  assert.equal(inbox.conversations[0].unread, true);
  const thread = await b.read(a);
  assert.equal(thread.messages.length, 1);
  const incoming = thread.messages[0];
  assert.equal(incoming.mine, false);
  assert.ok(!('body' in incoming));
  assert.equal(await b.open(thread, incoming), privateBody);
  const outgoing = await a.read(b);
  assert.equal(await a.open(outgoing, outgoing.messages[0]), privateBody);
  const stored = await db.prepare('SELECT body FROM g47_direct WHERE id=?').bind(incoming.id).first();
  assert.ok(stored.body === 'v1.' + incoming.box && !stored.body.includes(privateBody));
  for (const view of [inbox, await a.board(), await b.board(), await guest.board()]) {
    const serialized = JSON.stringify(view);
    for (const hidden of [a.pub, b.pub, privateBody, incoming.box, incoming.id, thread.channel]) {
      assert.ok(!serialized.includes(hidden), 'Private conversation material in social data');
    }
  }
  await a.submit({ op: 'block', member: b.id, enabled: true });
  assert.deepEqual((await b.board()).posts, []);
  assert.deepEqual((await a.board()).posts.map(p => p.author_id), [a.id, a.id]);
  for (const [me, other] of [[a, b], [b, a]]) {
    assert.deepEqual((await me.read()).conversations, []);
    await me.read(other, 403);
    await me.send(other, 'رسالة بعد الحظر', 403);
  }
});


test('Recovery preserves encrypted history across fresh sessions and invalidates the original code', async t => {
  const { client, member, db } = await fixture(t);
  const before = credentials('history'), after = credentials('history');
  const sender = client(), peer = await member('recipient');
  await sender.account('register', before);
  await sender.join(2);
  const another = client();
  await another.account('login', before);
  assert.equal(another.id, sender.id);
  await sender.follow(peer);
  await peer.follow(sender);
  const initial = 'تعلمت إني أسأل قبل ما أحكم على الموقف.';
  const answer = 'وأنا اتعلمت أسمع الرد للآخر.';
  await sender.send(peer, initial);
  await peer.send(sender, answer);
  const original = await sender.read(peer);
  assert.equal(original.messages.length, 2);
  const originalKeys = [sender.pub, peer.pub];
  const originalCode = sender.code;
  const recovery = client();
  await recovery.recover(originalCode, after);
  assert.ok(recovery.code && recovery.code !== originalCode);
  assert.deepEqual(await recovery.board(), { signedIn: false });
  for (const oldSession of [sender, another]) {
    assert.deepEqual(await oldSession.board(), { signedIn: false });
    await oldSession.read(peer, 401);
  }
  assert.equal(await client().recover(originalCode, after, 401), 'gh_login');
  assert.equal(await client().account('login', before, 401), 'gh_login');

  const fresh = client();
  await fresh.account('login', after);
  assert.equal(fresh.id, sender.id);
  assert.deepEqual([fresh.pub, peer.pub], originalKeys);
  const thread = await fresh.read(peer);
  assert.equal(thread.channel, original.channel);
  assert.deepEqual(thread.messages.map(m => m.box), original.messages.map(m => m.box));
  assert.equal(await fresh.open(thread, thread.messages[0]), answer);
  assert.equal(await fresh.open(thread, thread.messages[1]), initial);
  const afterReset = 'خلينا نكمّل الحوار.';
  await fresh.send(peer, afterReset);
  const otherView = await peer.read(fresh);
  assert.equal(await peer.open(otherView, otherView.messages[0]), afterReset);
  assert.equal(await peer.open(otherView, otherView.messages[1]), answer);
  assert.equal(await peer.open(otherView, otherView.messages[2]), initial);
  const stored = (await db.prepare('SELECT body FROM g47_direct ORDER BY created_at DESC').all()).results;
  assert.equal(stored.length, 3);
  for (const [i, row] of stored.entries()) {
    assert.ok(row.body === 'v1.' + otherView.messages[i].box);
  }
});

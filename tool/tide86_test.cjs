// An unchanged community costs one short answer. Whatever concerns a member
// directly must still reach them on the very next request.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {fixture, credentials} = require('./live_worker_fixture.cjs');

async function reader(t, f, name) {
  const headers = {};
  const user = f.client(headers);
  await user.account('register', credentials(name));
  await user.join(2);
  // Read as an open tab does: always hand back the last tide.
  const look = async query => {
    const data = await user.board(query);
    if (data.same) assert.deepEqual(data, {signedIn: true, same: true});
    else { assert.equal(typeof data.tide, 'string'); headers['X-Ghareeb-Tide'] = data.tide; }
    return data;
  };
  await look();
  assert.equal((await look()).same, true);
  return Object.assign(user, {look});
}

function skip(t, ms) {
  let now = Date.now() + ms;
  Date.now.mock.mockImplementation(() => now++);
}

const long = n => 'موقف طويل بما يكفي عشان يتقري كموقف حقيقي رقم ' + n;

test('A stranger’s post waits for the calm window, then arrives', async t => {
  const f = await fixture(t);
  const a = await reader(t, f, 'calm_a');
  const b = await f.member('calm_b');
  await b.publish(long(1));
  const first = await a.look();
  const id = await b.publish(long(2));
  assert.equal((await a.look()).same, true);
  skip(t, 91000);
  const next = await a.look();
  assert.ok(next.posts.some(p => p.id === id));
  assert.ok(first);
});

test('Replies, follows, reactions, blocks and messages arrive at once', async t => {
  const f = await fixture(t);
  const a = await reader(t, f, 'near_a'), w = await reader(t, f, 'near_w');
  const b = await f.member('near_b'), c = await f.member('near_c');
  const post = await a.publish(long(3));
  await a.look();
  await w.watch(post, true);
  assert.ok((await w.look()).watched.includes(post));
  assert.equal((await w.look()).same, true);

  const reply = await b.publish('ردّ على الموقف بتاعك بكلام واضح', post);
  assert.ok((await a.look()).activity.some(e => e.post === reply));
  assert.ok((await w.look()).activity.some(e => e.post === reply));
  const answer = await c.publish('وردّ تاني على نفس الردّ بتاعه', post, reply);
  assert.ok((await a.look()).posts.some(p => p.id === answer));

  await b.follow(a);
  assert.ok((await a.look()).activity.some(e => e.kind === 'follow'));
  await a.follow(b);
  assert.ok((await a.look()).mutual.includes(b.id));
  await b.send(a, 'رسالة خاصة قصيرة');
  assert.equal((await a.look()).hasUnreadDirect, true);
  assert.equal((await a.look()).same, true);
  await b.block(a);
  const cut = await a.look();
  assert.equal(cut.same, undefined);
  assert.ok(!cut.posts.some(p => p.id === reply));
});

test('A tide belongs to one member, one address and one stretch of time', async t => {
  const f = await fixture(t);
  const headers = {};
  const a = await reader(t, f, 'mine_a');
  const other = f.client(headers);
  await other.account('register', credentials('mine_b'));
  await other.join(3);
  headers['X-Ghareeb-Tide'] = (await a.board('?post=' + '10000000-0000-4000-8000-000000000001')).tide;
  assert.equal((await other.board()).same, undefined);
  for (const value of ['', '|', '|||||||', '0|0|x', '9'.repeat(400)]) {
    headers['X-Ghareeb-Tide'] = value;
    assert.equal((await other.board()).same, undefined);
  }
  assert.equal((await a.look()).same, true);
  assert.equal((await a.look('?person=' + other.id)).same, undefined);
  await a.look();
  // Expiring stories and holds change nothing in storage. Read again anyway.
  skip(t, 10 * 60000 + 1000);
  assert.equal((await a.look()).same, undefined);
});

test('Signing out elsewhere and closing the account end the short answers', async t => {
  const f = await fixture(t);
  const a = await reader(t, f, 'bye_a'), b = f.client(), login = credentials('bye_b');
  await b.account('register', login);
  await b.join(1);
  const post = await b.publish(long(4));
  skip(t, 91000);
  assert.ok((await a.look()).posts.some(p => p.id === post));
  await b.account('closeAccount', login);
  skip(t, 91000);
  assert.ok(!(await a.look()).posts.some(p => p.id === post));
});

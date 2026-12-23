// node --test tool/live_connections_test.cjs
// GH_WORKER_FILE can point to the staged dist/server/index.js. All identities,
// requests and database writes stay local, even when testing the release.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

test('Profile and reply links restore context outside the feed without changing the default feed', async t => {
  const { member, client } = await fixture(t);
  const guest = client(), reader = await member('reader'), author = await member('author');
  const helper = await member('helper'), quiet = await member('quiet');
  const root = await author.publish('حصل خلاف وحاولت أسمع الرأيين قبل ما أقرر.');
  const answer = await helper.publish('إيه اللي اتغير لما سمعتهم؟', root);
  const followup = await author.publish('عرفت إن كل واحد فاهم حاجة مختلفة.', root, answer);
  // Push the discussion past the public 75-root window through normal writes.
  for (const name of ['first', 'second']) {
    const other = await member(name);
    // Populate the history over time, outside the rapid-copy window.
    let clock = Date.now();
    Date.now.mock.mockImplementation(() => clock++);
    for (let n = 0; n < 40; n++) {
      clock += 185000;
      await other.publish('حاولت أصلح موقف ضايق صاحبي ' + n);
    }
  }
  const feed = await reader.board();
  assert.ok(!feed.posts.some(p => p.id === root));
  assert.ok(!feed.members.some(m => [quiet.id, author.id, helper.id].includes(m.id)));
  assert.deepEqual(await guest.board('?post=' + followup), { signedIn: false });
  assert.deepEqual(await guest.board('?person=' + quiet.id), { signedIn: false });
  const profile = await reader.board('?person=' + quiet.id);
  assert.ok(profile.members.some(m => m.id === quiet.id && m.name));
  assert.ok((await reader.board('?person=' + author.id)).posts.some(p => p.id === root));
  assert.ok((await reader.board('?person=' + helper.id)).posts.some(p => p.id === answer));
  for (const target of [root, followup]) {
    const linked = await reader.board('?post=' + target);
    const rows = new Map(linked.posts.map(p => [p.id, p]));
    assert.equal(rows.get(root).author_id, author.id);
    assert.equal(rows.get(answer).parent_id, root);
    assert.equal(rows.get(followup).reply_to, answer);
    assert.ok(linked.members.some(m => m.id === helper.id));
  }
  for (const query of ['', '?post=missing', '?person=' + randomUUID(), '?post=' + answer + '&post=' + root]) {
    const snapshot = await reader.board(query);
    assert.deepEqual(snapshot.posts.map(p => p.id), feed.posts.map(p => p.id));
  }
  await reader.watch(root, true);
  assert.ok((await reader.board()).posts.some(p => p.id === root));
  await reader.watch(root, false);
  assert.ok(!(await reader.board()).posts.some(p => p.id === root));
  await author.block(reader);
  for (const query of ['?post=' + followup, '?person=' + author.id]) {
    const snapshot = await reader.board(query);
    for (const hidden of [author.id, root, answer, followup]) {
      assert.ok(!JSON.stringify(snapshot).includes(hidden));
    }
  }
  assert.ok(!(await author.board('?person=' + reader.id)).members.some(m => m.id === reader.id));
});

test('Watching starts at opt-in, prioritizes personal replies and stops on unwatch', async t => {
  const { member } = await fixture(t);
  const author = await member('author'), watcher = await member('watcher'), peer = await member('peer');
  const root = await author.publish('اتكلمت مع صاحبي في حاجة ضايقتني.');
  const old = await peer.publish('عرفت تقوله؟', root);
  await watcher.watch(old, true, 404);
  await watcher.watch(root, 'yes', 400);
  await watcher.watch(root, true);
  const mine = await watcher.publish('أهم حاجة نفهم بعض.', root);
  const update = await author.publish('سمعني للآخر.', root, old);
  await watcher.watch(root, true);
  const personal = await peer.publish('اتفق معاك.', root, mine);
  const general = await peer.publish('ممكن تحكوا لبعض أكتر.', root);
  const snapshot = await watcher.board();
  assert.deepEqual(snapshot.watched, [root]);
  assert.deepEqual(snapshot.saved, []);
  assert.deepEqual(snapshot.activity.map(a => [a.kind, a.post, a.actor]), [
    ['watch', general, peer.id], ['reply', personal, peer.id], ['watch', update, author.id],
  ]);
  assert.deepEqual((await peer.board()).watched, []);
  assert.ok((await author.board()).activity.some(a => a.post === general && a.kind === 'reply'));
  await watcher.watch(root, false);
  await peer.publish('إيه أخباركم دلوقتي؟', root);
  assert.deepEqual((await watcher.board()).watched, []);
  assert.deepEqual((await watcher.board()).activity.map(a => a.post), [personal]);
  await watcher.watch(root, true);
  assert.deepEqual((await watcher.board()).activity.map(a => a.post), [personal]);
  const latest = await author.publish('اتصالحنا النهارده.', root);
  assert.deepEqual((await watcher.board()).activity.map(a => a.post), [latest, personal]);
});

test('Reports, withdrawal and blocks hide linked discussions and their watch alerts', async t => {
  const { member } = await fixture(t);
  const author = await member('author'), reader = await member('reader'), peer = await member('peer');
  for (const action of ['report', 'withdraw', 'block']) {
    const root = await author.publish('لما غلطت قررت أعتذر.');
    await reader.watch(root, true);
    const answer = await peer.publish('الاعتذار بداية كويسة.', root);
    assert.ok((await reader.board()).activity.some(a => a.kind === 'watch' && a.post === answer));
    if (action === 'report') {
      await reader.submit({ op: 'report', post: root, reason: 'privacy' });
      assert.ok((await peer.board('?post=' + root)).posts.some(p => p.id === root));
    } else if (action === 'withdraw') {
      await author.submit({ op: 'withdraw', post: root });
    } else {
      await reader.block(author);
    }
    for (const target of [answer, root]) {
      const snapshot = await reader.board('?post=' + target);
      assert.ok(!JSON.stringify(snapshot).includes(root));
      assert.ok(!JSON.stringify(snapshot).includes(answer));
    }
    await reader.watch(root, true, 404);
  }
});

test('Private unread badges and the last outgoing receipt reflect explicit reading and active consent', async t => {
  const { member } = await fixture(t);
  const sender = await member('sender'), recipient = await member('recipient'), other = await member('other');
  await sender.follow(recipient);
  await recipient.follow(sender);
  assert.equal((await recipient.board()).hasUnreadDirect, false);
  const first = { id: randomUUID(), body: 'شكراً إنك سمعتني من غير أحكام.' };
  const next = { id: randomUUID(), body: 'ممكن نكمل كلام؟' };
  await sender.direct(recipient, 'send', first);
  await sender.direct(recipient, 'send', next);
  for (const user of [sender, recipient, other]) {
    const snapshot = await user.board('?person=' + sender.id);
    assert.equal(snapshot.hasUnreadDirect, user === recipient);
    for (const hidden of [first.id, first.body, next.id, next.body]) {
      assert.ok(!JSON.stringify(snapshot).includes(hidden));
    }
  }
  const conversation = await recipient.read(sender);
  const incoming = conversation.messages;
  assert.equal(incoming.length, 2);
  assert.ok(incoming.every(m => m.unread && !('seen' in m) && !('body' in m)));
  assert.equal(await recipient.open(conversation, incoming[0]), next.body);
  assert.equal(await recipient.open(conversation, incoming[1]), first.body);
  assert.equal((await recipient.board()).hasUnreadDirect, true);
  await recipient.direct(sender, 'seen', { id: first.id });
  assert.equal((await recipient.board()).hasUnreadDirect, true);
  const outgoing = (await sender.read(recipient)).messages;
  assert.deepEqual(outgoing.filter(m => 'seen' in m).map(m => [m.id, m.seen]), [[next.id, false]]);
  await recipient.direct(sender, 'seen', { id: next.id });
  assert.equal((await recipient.board()).hasUnreadDirect, false);
  const acknowledged = (await sender.read(recipient)).messages;
  assert.deepEqual(acknowledged.filter(m => 'seen' in m).map(m => [m.id, m.seen]), [[next.id, true]]);
  assert.ok(acknowledged.every(m => !('seenAt' in m)));
  const response = { id: randomUUID(), body: 'طبعاً، أنا سامعك.' };
  await recipient.direct(sender, 'send', response);
  assert.equal((await sender.board()).hasUnreadDirect, true);
  await sender.block(recipient);
  assert.equal((await sender.board()).hasUnreadDirect, false);
  await sender.read(recipient, 403);
  await sender.direct(recipient, 'seen', { id: response.id }, 404);
});

test('An existing verified membership needs explicit one-time consent to adopt a password', async t => {
 const {client,db}=await fixture(t);
 const subject=require('node:crypto').randomUUID();
 const legacyKey=require('node:crypto').createHash('sha256').update('ghareeb/identity/v1/'+subject).digest('hex');
 const memberId=require('node:crypto').randomUUID();
 await db.prepare('INSERT INTO g47_members(id,account_key,avatar,tag,created_at) VALUES(?,?,?,?,?)')
   .bind(memberId,legacyKey,3,912314,Date.now()).run();
 const old=client({'oai-authenticated-user-id':subject});
 assert.deepEqual(await old.board(), {signedIn:false,previousName:'موج 912314'});
 const username='migrate_'+Date.now(),password=require('node:crypto').randomUUID();
 const link={username,password,keepLegacy:true};
 await client().account('register', link,403);
 await old.account('register',{username:'other_account',password});
 assert.equal((await old.board()).me,null);
 await old.account('logout');
 await old.account('register',link);
 assert.equal(old.id,memberId);
 await old.account('logout');
 assert.deepEqual(await old.board(),{signedIn:false});
 await old.account('register',{...link,username:'not_again'},403);
 const fresh=client();
 await fresh.account('login',{username,password});
 assert.equal(fresh.id,memberId);
});

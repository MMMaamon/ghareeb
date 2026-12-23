// Public understanding checks, using the actual Worker with isolated sessions.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {fixture} = require('./live_worker_fixture.cjs');

const check = (parent, replyTo, body = 'قصدك إنك محتاج حد يسمعك للآخر؟') => ({
  op: 'publish', kind: 'reply', topic: 'life', id: randomUUID(), intent: 'echoCheck',
  parent, replyTo, body,
});
const answer = (question, intent = 'echoConfirm', body = 'أيوه، كنت عايز أكمّل فكرتي براحة.') => ({
  ...check(question.parent, question.id, body), intent,
});
const entry = (view, id) => view.posts.find(p => p.id === id);
const event = (view, id) => view.activity.find(e => e.post === id);
const withdraw = (member, post) => member.submit({op: 'withdraw', post});
const report = (member, post) => member.submit({op: 'report', post, reason: 'privacy'});
const reject = async (member, payload, status, error) =>
  assert.deepEqual(await member.submit(payload, status), {error});
const missing = (member, draft) => reject(member, draft, 404, 'gh_missing');
const duplicate = (member, draft) => reject(member, draft, 409, 'gh_duplicate');

async function setup(t) {
  const {member, db} = await fixture(t);
  const host = await member('speaker', 3), writer = await member('writer', 2);
  const reader = await member('reader', 1);
  const post = {op: 'publish', id: randomUUID(), kind: 'story', topic: 'life',
    intent: 'listen', body: 'كل ما أتكلم في الاجتماع حد يقاطعني.'};
  const root = (await host.submit(post)).id;
  const reply = await writer.publish('حصلت معايا وكنت محتاج أكمل كلامي.', root);
  return {host, writer, reader, post, root, reply, member, db};
}

test('listening on a post or an exact comment routes notifications to the addressed author', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  await host.watch(root, true);
  const first = check(root), second = check(root, reply);
  await reader.submit(first);
  await reader.submit(second);
  const yes = answer(first);
  const clarify = answer(second, 'echoClarify', 'كان نفسي يتناقشوا في الفكرة بعد ما أكمل.');
  await host.submit(yes);
  await writer.submit(clarify);
  const freely = await host.publish('استفدت من التوضيح ده.', root, clarify.id);
  const other = await reader.publish('تمام فهمت دلوقتي أكتر.', root, second.id);
  const h = await host.board(), w = await writer.board(), r = await reader.board();
  assert.equal(event(h, first.id).kind, 'reply');
  assert.equal(event(h, second.id).kind, 'watch');
  assert.equal(event(h, clarify.id).kind, 'watch');
  assert.equal(event(w, second.id).kind, 'reply');
  assert.equal(event(w, first.id), undefined);
  assert.equal(event(w, freely).kind, 'reply');
  assert.equal(entry(h, other).reply_to, second.id);
  for (const item of [yes, clarify]) {
    assert.equal(event(r, item.id).kind, 'reply');
    assert.equal(r.activity.filter(a => a.post === item.id).length, 1);
  }
  for (const item of [first, second, yes, clarify]) {
    const e = entry(r, item.id);
    assert.equal(e.intent, item.intent);
    assert.equal(e.body, item.body);
    assert.equal(e.parent_id, root);
    assert.equal(e.reply_to, item.replyTo ?? null);
    assert.ok(e.created_at > entry(r, item.replyTo ?? root).created_at);
  }
  await host.submit({op: 'save', post: clarify.id, enabled: true});
  await reader.submit({op: 'impact', post: clarify.id, kind: 'understood'});
  assert.ok((await host.board()).saved.includes(clarify.id));
  assert.equal(event(await writer.board(), clarify.id).effect, 'understood');
});

test('only the original speaker answers; no cross-thread, chained or self-directed claims', async t => {
  const {host, writer, reader, post, root, reply} = await setup(t);
  const other = await host.publish('نهارده اتكلمنا تاني.');
  const question = check(root, reply);
  await reader.submit(question);
  const yes = answer(question);
  for (const [actor, draft] of [
    [host, check(root)], [writer, check(root, reply)], [host, yes], [reader, yes],
    [writer, {...yes, replyTo: null}], [writer, {...yes, replyTo: reply}],
    [writer, {...yes, parent: other}], [writer, {...yes, topic: 'work'}],
    [writer, {...yes, body: question.body}], [reader, check(root, null, post.body)],
    [reader, check(root, root)], [reader, check(other, reply)], [host, check(root, question.id)],
    [writer, check(root, question.id)], [reader, {...check(root), topic: 'work'}],
  ]) await missing(actor, draft);
  await writer.submit(yes);
  await missing(reader, check(root, yes.id));
  await missing(reader, answer(yes));
  const ordinary = await host.publish('ممكن توضح أكتر؟', root, question.id);
  await missing(reader, answer({...question, id: ordinary}));
});

test('checks and responses require independent, screened words with 6–600 Unicode code points', async t => {
  const {host, reader, root, post} = await setup(t);
  const question = check(root, null, '   أسمعك😀  ');
  await reader.submit(question);
  assert.equal(entry(await host.board(), question.id).body, 'أسمعك😀');
  for (const [actor, draft] of [[host, answer(question)], [reader, check(root)]]) {
    for (const body of ['  أهلا😀\u200d ', 'أ'.repeat(601), '......']) {
      await reject(actor, {...draft, body}, 400, 'gh_invalid');
    }
    await reject(actor, {...draft, body: 'راسلني على www.example.com'}, 400, 'gh_contact');
    await reject(actor, {...draft, body: 'رد عليّ يا غبي'}, 400, 'gh_abuse');
    await reject(actor, {...draft, quoteId: root}, 400, 'gh_invalid');
    await reject(actor, {...post, id: randomUUID(), intent: draft.intent}, 400, 'gh_invalid');
  }
  await missing(host, answer(question, 'echoConfirm', post.body));
  await host.submit(answer(question, 'echoClarify', 'أ'.repeat(599) + '😀'));
});

test('parallel retries, duplicate checks and conflicting answers preserve a single active pair', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  const stamp = Date.now();
  Date.now.mock.mockImplementation(() => stamp);
  const one = check(root, reply), two = check(root, reply);
  await Promise.all([reader.submit(one), reader.submit(one), duplicate(reader, two)]);
  const confirm = answer(one), clarify = answer(one, 'echoClarify');
  await Promise.all([writer.submit(confirm), writer.submit(confirm), duplicate(writer, clarify)]);
  await reject(writer, {...confirm, intent: 'echoClarify'}, 409, 'gh_invalid');
  await host.submit(check(root, reply));
  await reader.submit(check(root));
  const before = await host.board();
  assert.equal(before.posts.filter(e => e.id === one.id || e.id === confirm.id).length, 2);
  assert.ok(entry(before, confirm.id).created_at > entry(before, one.id).created_at);
  await withdraw(writer, confirm.id);
  await writer.submit(clarify);
  await withdraw(reader, one.id);
  await writer.submit(clarify); // A successful retry never creates a replacement.
  await reader.submit(two);
  const after = await reader.board();
  assert.equal(entry(after, clarify.id).reply_target_unavailable, true);
  assert.equal(entry(after, clarify.id).reply_to, undefined);
  assert.equal(event(after, clarify.id), undefined);
  await writer.submit(answer(two));
  await reject(reader, one, 409, 'gh_invalid');
});

test('loss of a checked comment or its own addressee cannot redirect a question to the root', async t => {
  const {host, writer, reader, root, reply, member} = await setup(t);
  const visitor = await member('visitor', 6);
  const nested = await host.publish('أنا بتكلم عن اللي حصل في أول الاجتماع.', root, reply);
  const question = check(root, nested);
  const replyCheck = check(root, reply);
  await reader.submit(question);
  await reader.submit(replyCheck);
  const yes = answer(question);
  await host.submit(yes);
  await report(visitor, nested);
  for (const query of ['', '?post=' + yes.id, '?person=' + reader.id]) {
    const board = await visitor.board(query);
    assert.ok(!JSON.stringify(board).includes(nested));
    for (const id of [question.id, yes.id]) {
      assert.equal(entry(board, id).reply_target_unavailable, true);
      assert.equal(entry(board, id).reply_to, undefined);
    }
  }
  await withdraw(writer, reply);
  await missing(writer, answer(replyCheck));
  await missing(reader, check(root, nested));
  const remaining = await host.board();
  for (const id of [question.id, replyCheck.id, yes.id]) {
    assert.equal(entry(remaining, id).reply_target_unavailable, true);
    assert.equal(event(remaining, id), undefined);
  }
});

test('a block or a report revokes both links even in another member’s view', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  const question = check(root, reply);
  await reader.submit(question);
  const yes = answer(question);
  await writer.submit(yes);
  await reader.block(writer);
  await missing(writer, answer(question));
  assert.equal(entry(await reader.board(), yes.id), undefined);
  const observer = await host.board();
  for (const id of [question.id, yes.id]) assert.equal(entry(observer, id).reply_target_unavailable, true);
  await reader.submit({op: 'block', member: writer.id, enabled: false});
  assert.equal(entry(await host.board(), yes.id).reply_to, question.id);
  await report(writer, question.id);
  await missing(writer, answer(question));
  assert.equal(entry(await reader.board(), yes.id).reply_to, undefined);
  assert.equal(event(await reader.board(), yes.id), undefined);
  await report(reader, root);
  assert.equal(entry(await reader.board('?post=' + question.id), question.id), undefined);
});

test('deep links recover both speakers and the exact earlier reply past feed and comment limits', async t => {
  const {host, writer, reader, root, reply, db, member} = await setup(t);
  const visitor = await member('visitor', 5);
  const nested = await host.publish('هسمع الاقتراح في آخر النقاش.', root, reply);
  const question = check(root, nested), yes = answer(question);
  await reader.submit(question);
  await host.submit(yes);
  const pending = check(root, reply);
  await reader.submit(pending);
  const fill = async (count, parent) => db.prepare(`WITH RECURSIVE seq(n) AS (
    VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<?
  ) INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at)
    SELECT lower(hex(randomblob(16))),?,'life',?,'تعليق جانبي',?,?+n FROM seq`)
    .bind(count, writer.id, parent ? 'reply' : 'story', parent, Date.now()).run();
  await fill(90, null);
  await fill(1100, root);
  for (const board of [await visitor.board('?post=' + yes.id), await visitor.board('?post=' + question.id),
    await host.board(), await reader.board()]) {
    assert.equal(entry(board, yes.id).reply_to, question.id);
    assert.equal(entry(board, question.id).reply_to, nested);
    assert.equal(entry(board, nested).reply_to, reply);
    assert.ok(entry(board, reply));
    assert.ok(entry(board, root));
  }
  const recipient = await writer.board();
  assert.equal(entry(recipient, pending.id).reply_to, reply);
  assert.equal(event(recipient, pending.id).kind, 'reply');
  await reject(writer, check(root), 429, 'gh_limit');
});

test('watching a thread does not restore alerts for a detached exchange', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  await host.watch(root, true);
  const question = check(root, reply), yes = answer(question);
  await reader.submit(question);
  await writer.submit(yes);
  const freeReply = await reader.publish('أنا كمان جربت أستنى وأسمع للآخر.', root, reply);
  const before = await host.board();
  for (const id of [question.id, yes.id, freeReply]) {
    assert.equal(event(before, id).kind, 'watch');
  }
  await reader.block(writer);
  const after = await host.board();
  for (const id of [question.id, yes.id]) {
    assert.equal(event(after, id), undefined);
    assert.equal(entry(after, id).reply_target_unavailable, true);
    assert.equal(entry(after, id).reply_to, undefined);
  }
  assert.equal(event(after, freeReply).kind, 'watch');
});

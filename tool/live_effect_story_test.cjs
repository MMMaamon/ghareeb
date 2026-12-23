// Isolated accounts and the real Worker SQL. No social requests leave this process.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {fixture} = require('./live_worker_fixture.cjs');

const effect = (parent, replyTo, intent = 'effectUnderstood', body = 'لما سألتني حسيت إن حد فهمني.') => ({
  op: 'publish', kind: 'reply', topic: 'life', parent, replyTo, id: randomUUID(), intent, body,
});
const entry = (view, id) => view.posts.find(p => p.id === id);
const event = (view, id) => view.activity.find(e => e.post === id);
const withdraw = (actor, post) => actor.submit({op: 'withdraw', post});
const report = (actor, post) => actor.submit({op: 'report', post, reason: 'privacy'});
const reject = async (actor, draft, status = 404, error = 'gh_missing') =>
  assert.deepEqual(await actor.submit(draft, status), {error});
function detached(view, id) {
  assert.equal(entry(view, id).reply_target_unavailable, true);
  assert.equal(entry(view, id).reply_to, undefined);
  assert.equal(event(view, id), undefined);
}
async function setup(t) {
  const {member, db} = await fixture(t);
  const host = await member('host', 3), writer = await member('writer', 2);
  const reader = await member('reader', 1);
  const post = {op: 'publish', id: randomUUID(), kind: 'story', topic: 'life',
    intent: 'listen', body: 'كنت محتاج حد يسمعني في الاجتماع.'};
  const root = (await host.submit(post)).id;
  const reply = await writer.publish('تحب تحكي اللي حصل؟', root);
  return {host, writer, reader, post, root, reply, member, db};
}

test('public words are independent from private impacts and thanks in both directions', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  await host.watch(root, true);
  const first = effect(root), second = effect(root, reply, 'effectPerspective', 'سؤالك خلاني أشوف الموضوع بعينه.');
  await reader.submit(first);
  assert.deepEqual((await reader.board()).my_impacts, {});
  assert.deepEqual((await host.board()).impact_summary, []);
  await reader.submit({op: 'impact', post: reply, kind: 'laughter'});
  const impact = event(await writer.board(), reply);
  await writer.submit({op: 'thank', impact: impact.id, enabled: true});
  const before = await host.board();
  await reader.submit(second);
  const free = await writer.publish('إيه أكتر حاجة فكرت فيها؟', root, second.id);
  const h = await host.board(), w = await writer.board(), r = await reader.board();
  assert.equal(event(h, first.id).kind, 'reply');
  assert.equal(event(h, second.id).kind, 'watch');
  assert.equal(event(w, second.id).kind, 'reply');
  assert.equal(event(w, first.id), undefined);
  assert.equal(event(r, free).kind, 'reply');
  assert.equal(entry(r, free).reply_to, second.id);
  assert.equal(entry(h, second.id).reply_to, reply);
  assert.equal(entry(h, first.id).reply_to, null);
  assert.equal(entry(h, second.id).body, second.body);
  assert.equal(entry(h, second.id).intent, second.intent);
  assert.deepEqual(entry(h, reply), entry(before, reply));
  assert.deepEqual(r.my_impacts, {['reply:' + reply]: 'laughter'});
  assert.equal(event(r, reply).kind, 'thanks');
  assert.equal(event(w, reply).thanked, true);
  assert.ok(!JSON.stringify(h).includes(impact.id));
  assert.ok(!JSON.stringify(h).includes('laughter'));
  await reader.submit({op: 'impact', post: reply, kind: null});
  assert.deepEqual(entry(await host.board(), second.id), entry(h, second.id));
  assert.equal(event(await writer.board(), reply), undefined);
});

test('a visible target from someone else, independent screened words and reply limits are required', async t => {
  const {host, writer, reader, root, reply, post} = await setup(t);
  const other = await host.publish('اتناقشنا في الفكرة بعدها.');
  for (const [actor, draft] of [
    [host, effect(root)], [writer, effect(root, reply)], [reader, effect(other, reply)],
    [reader, effect(root, root)], [reader, {...effect(root), topic: 'work'}],
    [reader, {...effect(root), body: post.body}],
    [reader, {...effect(root, reply), body: '  تحب تحكي اللي حصل؟  '}],
  ]) await reject(actor, draft);
  for (const body of ['أهلا😀\u200d ', 'أ'.repeat(601), '......']) {
    await reject(reader, {...effect(root), body}, 400, 'gh_invalid');
  }
  for (const draft of [{...effect(root), quoteId: reply}, {...post, intent: 'effectRelief'},
    {...effect(root), intent: 'effectOther'}]) await reject(reader, draft, 400, 'gh_invalid');
  await reject(reader, {...effect(root), body: 'راسلني على www.example.com'}, 400, 'gh_contact');
  await reject(reader, {...effect(root), body: 'رد عليّ يا غبي'}, 400, 'gh_abuse');
  const short = effect(root, reply, 'effectLaughter', '  ضحكتني😀  ');
  await reader.submit(short);
  assert.equal(entry(await writer.board(), short.id).body, 'ضحكتني😀');
  await reject(host, effect(root, short.id));
  await reader.submit(effect(root, null, 'effectSupport', 'أ'.repeat(599) + '😀'));
});

test('one active effect across kinds per writer and exact target, with safe retries and withdrawal', async t => {
  const {host, writer, reader, root, reply} = await setup(t);
  const stamp = Date.now();
  Date.now.mock.mockImplementation(() => stamp);
  const one = effect(root, reply), two = effect(root, reply, 'effectRelief', 'كلامك هدى بالي شوية.');
  const check = effect(root, reply, 'echoCheck', 'تقصد إنك عايز تعرف اللي حصل؟');
  await reader.submit(check);
  await Promise.all([reader.submit(one), reader.submit(one), reject(reader, two, 409, 'gh_duplicate')]);
  await reject(reader, {...one, intent: two.intent}, 409, 'gh_invalid');
  await reader.submit(effect(root));
  await host.submit(effect(root, reply));
  const board = await writer.board();
  assert.equal(board.posts.filter(p => p.id === one.id || p.id === two.id).length, 1);
  assert.ok(entry(board, one.id).created_at > entry(board, reply).created_at);
  await withdraw(reader, one.id);
  await reader.submit(two);
  await reject(reader, one, 409, 'gh_invalid');
  assert.equal(event(await writer.board(), one.id), undefined);
  assert.equal(entry(await writer.board(), two.id).intent, 'effectRelief');
});

test('report, block and withdrawal detach exact targets without addressing the root or watchers', async t => {
  const {host, writer, reader, root, reply, member} = await setup(t);
  const visitor = await member('visitor', 4);
  await host.watch(root, true);
  const draft = effect(root, reply);
  await reader.submit(draft);
  await report(visitor, reply);
  const restricted = await visitor.board('?post=' + draft.id);
  detached(restricted, draft.id);
  assert.ok(!JSON.stringify(restricted).includes(reply));
  await reject(visitor, effect(root, reply));
  await reader.block(writer);
  detached(await host.board(), draft.id);
  assert.equal(entry(await writer.board(), draft.id), undefined);
  await reader.submit({op: 'block', member: writer.id, enabled: false});
  assert.equal(event(await writer.board(), draft.id).kind, 'reply');
  await report(reader, reply);
  detached(await writer.board(), draft.id);
  detached(await host.board(), draft.id);
  const next = await writer.publish('جربت تتكلم في وقت أهدى؟', root);
  const nested = await host.publish('اتكلمنا بعدها لوحدنا.', root, next);
  const another = effect(root, nested);
  await reader.submit(another);
  await withdraw(writer, next);
  detached(await host.board(), another.id);
  await reject(visitor, effect(root, nested));
  await withdraw(host, nested);
  detached(await host.board(), another.id);
  await withdraw(host, root);
  assert.equal(entry(await reader.board('?post=' + draft.id), draft.id), undefined);
});

test('exact answer context survives feed windows, then detaches when an earlier speaker withdraws', async t => {
  const {host, writer, reader, root, reply, member, db} = await setup(t);
  const visitor = await member('visitor', 5);
  const target = await host.publish('ماعرفتش أكمّل كلامي في الاجتماع.', root, reply);
  const question = effect(root, target, 'echoCheck', 'قصدك إن حد قاطعك؟');
  const answer = effect(root, question.id, 'echoConfirm', 'أيوه، وكنت محتاج أكمل.');
  await writer.submit(question);
  await host.submit(answer);
  const draft = effect(root, answer.id);
  await reader.submit(draft);
  const fill = (count, parent) => db.prepare(`WITH RECURSIVE seq(n) AS (
    VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<?
  ) INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,reply_to,created_at)
    SELECT lower(hex(randomblob(16))),?,'life',?,'تعليق جانبي',?,?,?+n FROM seq`)
    .bind(count, writer.id, parent ? 'reply' : 'story', parent, parent ? reply : null, Date.now()).run();
  await fill(90, null);
  await fill(1100, root);
  for (const view of [await visitor.board('?post=' + draft.id), await visitor.board('?person=' + reader.id),
    await reader.board(), await host.board()]) {
    assert.equal(entry(view, draft.id).reply_to, answer.id);
    assert.equal(entry(view, answer.id).reply_to, question.id);
    assert.equal(entry(view, question.id).reply_to, target);
    assert.equal(entry(view, target).reply_to, reply);
    assert.ok(entry(view, reply));
    assert.ok(entry(view, root));
  }
  await reject(writer, effect(root), 429, 'gh_limit');
  await report(reader, reply);
  detached(await visitor.board('?post=' + draft.id), draft.id);
  detached(await host.board(), draft.id);
  await withdraw(writer, reply);
  await reject(visitor, effect(root, answer.id));
  detached(await visitor.board('?post=' + draft.id), draft.id);
  detached(await host.board(), draft.id);
});

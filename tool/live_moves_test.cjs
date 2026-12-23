// Real account sessions and the release Worker's SQL, all isolated in memory.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const rootPost = (intent = 'invite', kind = 'ask') => ({
  op: 'publish', id: randomUUID(), kind, topic: 'life', intent,
  body: 'زميلي زعل من كلامي وساب القعدة. لو مكاني هتعمل إيه؟',
});
const move = (parent, intent = 'moveHear', replyTo, body = 'هسيبه يحكي عشان أفهم اللي ضايقه.') => ({
  op: 'publish', id: randomUUID(), topic: 'life', kind: 'reply', parent, replyTo, intent, body,
});
const row = (view, id) => view.posts.find(p => p.id === id);
const event = (view, id) => view.activity.find(e => e.post === id);
const withdraw = (client, post) => client.submit({ op: 'withdraw', post });
const report = (client, post) => client.submit({ op: 'report', post, reason: 'privacy' });
const reject = async (client, payload, status, error) =>
  assert.deepEqual(await client.submit(payload, status), { error });
const missing = (client, payload) => reject(client, payload, 404, 'gh_missing');
const duplicate = (client, payload) => reject(client, payload, 409, 'gh_same_move');

async function setup(t) {
  const { member, db } = await fixture(t);
  const host = await member('host', 1);
  const writer = await member('writer', 2);
  const reader = await member('reader', 3);
  const invitation = rootPost();
  const root = (await host.submit(invitation)).id;
  const reply = await writer.publish('أنا ساعات بحتاج وقت قبل ما أشرح.', root);
  return { host, writer, reader, db, invitation, root, reply, member };
}

test('moves are public replies on the exact post, reply or author update, with ordinary activity and reactions', async t => {
  const { host, writer, reader, root, reply } = await setup(t);
  const story = rootPost('invite', 'story');
  await host.submit(story);
  await host.watch(root, true);
  const update = move(root, 'tried', reply, 'سيبته يهدى واتكلمنا بعدها.');
  await host.submit(update);
  const direct = move(root);
  const addressed = move(root, 'moveHear', reply);
  const after = move(root, 'moveHear', update.id);
  for (const item of [direct, addressed, after]) await reader.submit(item);
  const view = await host.board();
  for (const id of [root, story.id]) assert.equal(row(view, id).intent, 'invite');
  for (const item of [direct, addressed, after]) {
    const entry = row(view, item.id);
    assert.equal(entry.kind, 'reply');
    assert.equal(entry.author_id, reader.id);
    assert.equal(entry.parent_id, root);
    assert.equal(entry.reply_to, item.replyTo ?? null);
    assert.equal(entry.intent, item.intent);
    assert.equal(entry.body, item.body);
    assert.ok(entry.created_at > row(view, item.replyTo ?? root).created_at);
  }
  assert.equal(event(view, direct.id).kind, 'reply');
  assert.equal(event(view, addressed.id).kind, 'watch');
  assert.equal(event(view, after.id).kind, 'reply');
  const received = await writer.board();
  assert.equal(event(received, addressed.id).kind, 'reply');
  assert.equal(event(received, after.id), undefined);
  assert.equal(event(received, update.id).kind, 'update');
  await host.submit(move(root, 'support', direct.id, 'شكرًا، هفكّر في كلامك.'));
  await writer.submit({ op: 'impact', post: addressed.id, kind: 'perspective' });
  assert.equal(event(await reader.board(), addressed.id).kind, 'impact');
  const quote = { ...rootPost('perspective', 'story'), quoteId: addressed.id, body: 'فكّرتني بموقف قديم.' };
  await writer.submit(quote);
  assert.equal(row(await reader.board(), quote.id).quote_id, addressed.id);
});

test('same-choice races, idempotent retries, independent targets, changes and withdrawals use strict chronology', async t => {
  const { host, writer, reader, root, reply } = await setup(t);
  const stamp = Date.now();
  Date.now.mock.mockImplementation(() => stamp);
  const first = move(root, 'moveHear', reply);
  const retry = { ...first, id: randomUUID(), body: 'أسمع أكتر قبل ما آخد قرار.' };
  await Promise.all([reader.submit(first), reader.submit(first), duplicate(reader, retry)]);
  await reject(reader, { ...first, intent: 'moveTalk' }, 409, 'gh_invalid');
  await reader.submit(move(root));
  await host.submit(move(root, 'moveHear', reply));
  await reader.publish('لسه عندي سؤال هنا.', root, reply);
  await duplicate(reader, retry);
  const choices = [first];
  for (const intent of ['moveTalk', 'moveHelp', 'moveBoundary', 'moveWait', 'moveOther', 'moveHear']) {
    const next = move(root, intent, reply, 'ممكن أجرّب خطوة تانية بعد اللي سمعته.');
    await reader.submit(next);
    await duplicate(reader, { ...next, id: randomUUID() });
    choices.push(next);
  }
  await reader.submit(first);
  const view = await writer.board();
  const history = view.posts.filter(p => p.reply_to === reply && p.author_id === reader.id && p.intent?.startsWith('move'));
  assert.deepEqual(history.map(p => p.id), choices.map(p => p.id).reverse());
  for (let i = 1; i < history.length; i++) assert.ok(history[i].created_at < history[i - 1].created_at);
  await withdraw(reader, choices.at(-1).id);
  await duplicate(reader, move(root, 'moveOther', reply));
  await reader.submit(retry);
  assert.equal(row(await host.board(), choices.at(-1).id), undefined);
  await reject(reader, choices.at(-1), 409, 'gh_invalid');
});

test('moves and invites enforce distinct shapes, length, screening, authorship and listening boundaries', async t => {
  const { host, writer, reader, invitation, root, reply } = await setup(t);
  // Isolate shape and permission checks from the per-minute write limit.
  let clock = Date.now();
  Date.now.mock.mockImplementation(() => (clock += 65000));
  for (const payload of [
    rootPost('moveHear'), rootPost('moveOther', 'story'), move(root, 'invite'),
    { ...rootPost('invite', 'story'), quoteId: root }, { ...move(root), quoteId: reply },
    move(root, 'moveUnknown'), move(root, 'moveHear', null, '  أهلا😀\u200d  '),
    move(root, 'moveHear', null, 'أ'.repeat(1201)),
  ]) await reject(reader, payload, 400, 'gh_invalid');
  await reject(reader, move(root, 'moveHear', null, 'www.example.com'), 400, 'gh_contact');
  await reject(reader, move(root, 'moveHear', null, 'يا غبي'), 400, 'gh_abuse');
  await missing(host, move(root));
  await missing(writer, move(root, 'moveWait', reply));
  await missing(reader, move(root, 'moveHear', null, '  ' + invitation.body + ' '));
  await missing(reader, move(root, 'moveHear', reply, row(await reader.board(), reply).body));
  await missing(reader, { ...move(root), topic: 'work' });
  await missing(reader, move(root, 'moveHelp', root));
  const six = move(root, 'moveTalk', null, '  أسمعه😀  ');
  await reader.submit(six);
  assert.equal(row(await writer.board(), six.id).body, 'أسمعه😀');
  await missing(writer, move(root, 'moveWait', six.id));
  const listen = rootPost('listen', 'story');
  await host.submit(listen);
  await missing(reader, move(listen.id));
  await missing(reader, move(listen.id, 'moveTalk', reply));
  const support = move(listen.id, 'support', null, 'أنا سامعك.');
  await writer.submit(support);
  await reader.submit(move(listen.id, 'moveHelp', support.id));
  for (const intent of [null, 'advice', 'perspective', 'kindness', 'confession', 'today']) {
    const post = rootPost(intent, 'story');
    await host.submit(post);
    await reader.submit(move(post.id));
  }
});

test('reported, blocked and withdrawn entries stay unavailable in writes, links and exact reply context', async t => {
  const { host, writer, reader, root, reply } = await setup(t);
  const first = move(root, 'moveWait', reply);
  await reader.submit(first);
  const nested = await host.publish('لما رجع اتفقنا ناخد وقتنا.', root, reply);
  await report(reader, reply);
  for (const id of [reply, nested]) await missing(reader, move(root, 'moveWait', id));
  for (const query of ['', '?post=' + first.id, '?person=' + writer.id]) {
    const board = await reader.board(query);
    assert.ok(!JSON.stringify(board).includes(reply));
    assert.equal(row(board, first.id).reply_target_unavailable, true);
  }
  assert.equal(row(await host.board(), first.id).reply_to, reply);
  const second = await writer.publish('هفكر في كلامك تاني.', root);
  await withdraw(writer, second);
  await missing(reader, move(root, 'moveBoundary', second));
  await writer.block(reader);
  await missing(reader, move(root, 'moveHelp', reply));
  assert.equal(row(await writer.board('?post=' + first.id), first.id), undefined);
  await reader.submit({ op: 'block', member: host.id, enabled: true });
  await missing(reader, move(root));
  assert.equal(row(await reader.board('?post=' + first.id), first.id), undefined);
  await report(writer, root);
  await missing(writer, move(root));
  await missing(writer, move(root, 'moveOther', nested));
  await withdraw(host, root);
  assert.equal(row(await host.board('?post=' + first.id), first.id), undefined);
});

test('recent choices restore an older exact target and prior choice without raising ordinary feed limits', async t => {
  const { host, writer, reader, root, reply, db, member } = await setup(t);
  const target = (await host.submit(move(root, 'tried', reply, 'سألته إيه اللي ضايقه.'))).id;
  const first = move(root, 'moveWait', target);
  await reader.submit(first);
  const invitation = rootPost('invite', 'story');
  await host.submit(invitation);
  const filler = await host.publish('حوار مختلف تمامًا.');
  const more = async (n, parent) => db.prepare(`WITH RECURSIVE seq(n) AS (
    VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<?
  ) INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at)
    SELECT lower(hex(randomblob(16))),?,'life',?,'حديث جانبي',?,?+n FROM seq`)
    .bind(n, host.id, parent ? 'reply' : 'story', parent, Date.now()).run();
  // Age the update out of its separate 35-entry window as well.
  // Populate the history over time, outside the rapid-copy window.
  let clock = Date.now();
  Date.now.mock.mockImplementation(() => clock++);
  for (let i = 0; i < 35; i++) {
    clock += 185000;
    await host.submit(move(filler, 'changed'));
  }
  await more(1100, filler);
  const newer = rootPost('invite', 'story');
  await host.submit(newer);
  const last = move(root, 'moveTalk', target);
  await reader.submit(last);
  await more(89, null);
  await more(605, filler);
  const outsider = await member('outsider', 4);
  await outsider.watch(filler, true);
  const visitor = await outsider.board();
  assert.equal(row(visitor, invitation.id), undefined);
  assert.equal(row(visitor, newer.id).intent, 'invite');
  assert.equal(row(visitor, first.id).reply_to, target);
  assert.equal(row(visitor, last.id).reply_to, target);
  assert.equal(row(visitor, target).reply_to, reply);
  assert.equal(row(visitor, reply).parent_id, root);
  assert.equal(visitor.posts.filter(p => p.body === 'حديث جانبي' && p.parent_id).length, 600);
  await withdraw(reader, first.id);
  assert.equal(row(await writer.board(), first.id), undefined);
});

test('moves share reply quota, including withdrawn replies, while exact retries remain safe', async t => {
  const { reader, root, db } = await setup(t);
  const first = move(root);
  await reader.submit(first);
  await db.prepare(`WITH RECURSIVE seq(n) AS (
    VALUES(1) UNION ALL SELECT n+1 FROM seq WHERE n<179
  ) INSERT INTO g47_entries(id,author_id,topic,kind,parent_id,created_at)
    SELECT lower(hex(randomblob(16))),?,'life','reply',?,? FROM seq`)
    .bind(reader.id, root, Date.now()).run();
  await reader.submit(first);
  await reject(reader, move(root, 'moveTalk'), 429, 'gh_limit');
  await withdraw(reader, first.id);
  await reject(reader, move(root, 'moveHelp'), 429, 'gh_limit');
});

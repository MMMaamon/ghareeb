// Runs API requests under independent account sessions, including an observer
// checking that private state cannot be learned from the feed or notifications.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const reply = (parent, intent, body, replyTo) => ({
  op: 'publish', id: randomUUID(), kind: 'reply', topic: 'life', parent, replyTo, intent, body,
});
const postById = (view,id) => view.posts.find(p => p.id === id);
const again = input => ({ ...input, id: randomUUID() });

test('Sentence replies retain the exact index, obey visibility, reject tampering and share quotas', async t => {
  const { member, db } = await fixture(t);
  const a = await member('source'), b = await member('reader'), c = await member('observer');
  const root = await a.publish('صاحبي زعل. إزاي أراضيه؟ جربت أسمعه.');
  const draft = { ...reply(root, 'support', 'ممكن تسمع منه الأول.'), passage: 1 };
  await b.submit(draft);
  await b.submit(draft);
  const feed = await a.board();
  assert.equal(postById(feed,draft.id).passage, 1);
  assert.equal(feed.activity.filter(e => e.kind === 'reply' && e.id === draft.id).length, 1);
  await b.submit({ ...draft, passage: 0 }, 409);
  await b.submit({ ...draft, passage: undefined }, 409);
  await b.submit({ ...again(draft), passage: 3 }, 400);
  await b.submit({ ...again(draft), passage: -1 }, 400);
  await b.submit({ ...again(draft), body: 'إزاي أراضيه؟' }, 400);
  await b.submit({ ...again(draft), intent: 'careAsk' }, 400);
  await a.submit(again(draft), 404);
  const effect = { ...again(draft), intent: 'effectSupport', body: 'حسيت إن فيه حد فاهمني.' };
  await b.submit(effect);
  await b.submit({ ...again(effect), intent: 'effectPerspective' }, 409);
  const marker = await db.prepare("SELECT data FROM g72_items WHERE kind='extraPassage' AND id=?").bind(draft.id).first();
  assert.ok(!marker.data.includes('صاحبي'));
  await a.block(b);
  const observer = await c.board();
  assert.equal(postById(observer,draft.id).passage, undefined);
  assert.equal(postById(observer,draft.id).reply_target_unavailable, true);
  assert.ok(!postById(await a.board(),draft.id));
  await db.batch(Array.from({length: 180}, (_,j) => db.prepare(
    "INSERT INTO g47_entries(id,author_id,kind,topic,body,parent_id,created_at) VALUES(?,?,'reply','life',NULL,?,?)"
  ).bind(randomUUID(), c.id, root, Date.now() - 1000 - j)));
  await c.submit(again(draft), 429);
});

test('Care and ground replies require the correct original speaker, and reminders stay private', async t => {
  const { member } = await fixture(t);
  const a = await member('author'), b = await member('friend'), c = await member('another');
  const root = await a.publish('رجعت أكلم صاحبي بعد خلاف.');
  const later = { op: 'later', post: root, enabled: true };
  await b.submit(later);
  await c.submit(later);
  assert.deepEqual((await b.board()).later, [root]);
  assert.deepEqual((await a.board()).later, []);
  const ask = reply(root, 'careAsk', 'طمني عليك، إيه اللي حصل؟');
  await b.submit({ ...ask, body: 'إيه؟' }, 400);
  assert.deepEqual((await b.board()).later, [root]);
  await b.submit(ask);
  await b.submit(ask);
  await b.submit(again(ask), 409);
  assert.deepEqual((await b.board()).later, []);
  assert.deepEqual((await c.board()).later, [root]);
  await b.submit(later, 404);
  const update = reply(root, 'careUpdate', 'اتكلمنا النهاردة وسمعنا بعض.', ask.id);
  await c.submit(update, 404);
  await a.submit(update);
  assert.equal(postById(await b.board(), update.id).intent, 'careUpdate');
  const ground = reply(root, 'groundSplit', 'متفقين إننا نسمع بعض.\n\nلسه مختلفين في وقت النقاش.');
  await b.submit({ ...ground, body: 'من غير سطرين' }, 400);
  await b.submit(ground);
  const follow = reply(root, 'groundFollow', 'حددنا معاد لما نهدا.', ground.id);
  await c.submit(follow, 404);
  await a.submit(follow);
  assert.equal(postById(await c.board(), follow.id).reply_to, ground.id);
  await b.submit({ op: 'withdraw', post: ground.id });
  assert.ok(postById(await c.board(), follow.id).reply_target_unavailable);
});

test('Voice and listening acknowledgments require A to B to A to B and lose labels on detachment', async t => {
  const { member } = await fixture(t);
  const a = await member('host'), b = await member('speaker'), c = await member('observer');
  const root = await a.publish('عايز أساعده وأحترم قراره.');
  const voice = reply(root, 'voiceLine', 'أنا موجود لو محتاجني.\n\nعشان أسيب له الاختيار.');
  await b.submit({ ...voice, body: 'موجود لو محتاجني.\n\nموجود لو محتاجني.' }, 400);
  await b.submit(voice);
  await b.submit(again(voice), 409);
  const note = reply(root, 'heardNote', 'فهمت إنك بتسيب له مساحة.\n\nهاجرب أقول له إني موجود.', voice.id);
  await c.submit(note, 404);
  await a.submit(note);
  const back = reply(root, 'heardAgain', 'فهمت قصدي فعلا.\n\nوممكن تسأله إيه اللي محتاجه.', note.id);
  await c.submit(back, 404);
  await b.submit(back);
  assert.equal(postById(await c.board(), back.id).intent, 'heardAgain');
  await b.submit({ op: 'withdraw', post: voice.id });
  for (const row of [note, back]) {
    const post = postById(await c.board(), row.id);
    assert.equal(post.intent, null);
    assert.equal(post.reply_target_unavailable, true);
    assert.equal(post.reply_to, undefined);
  }
});

test('Pins and profile highlights reject stale edits, preserve ordering and follow privacy changes', async t => {
  const { member } = await fixture(t);
  const a = await member('curator'), b = await member('other'), c = await member('observer');
  const root = await a.publish('موقف اتعلمت منه.');
  const answer = await b.publish('ده فكرني بحاجة حصلت لي.', root);
  const pin = { op: 'post69', root, reply: answer, enabled: true, previous: null };
  await b.submit(pin, 403);
  await a.submit(pin);
  await a.submit(pin, 404);
  assert.equal((await c.board()).post69[root], answer);
  const pick = { op: 'pick', post: root, lens: 'decision', note: 'اخترت إني أحاول مرة تانية.' };
  await b.submit(pick, 404);
  await a.submit(pick);
  const created = (await c.board()).picks[0].created_at;
  const two = await a.publish('موقف تاني مهم عندي.');
  const three = await a.publish('شخص قدر يساعدني.');
  const four = await a.publish('يوم مختلف.');
  await a.submit({ ...pick, post: two });
  await a.submit({ ...pick, post: three });
  await a.submit({ ...pick, post: four }, 429);
  await a.submit({ op: 'orderPicks', posts: [three, two, two] }, 400);
  await a.submit({ op: 'orderPicks', posts: [three, root, two] });
  await a.submit({ ...pick, lens: 'retry' });
  const reader = await c.board();
  assert.deepEqual(reader.picks.map(p => p.post), [three, root, two]);
  assert.equal(reader.picks[1].created_at, created);
  assert.equal(reader.picks[1].lens, 'retry');
  assert.deepEqual(reader.pickSources, []);
  await a.submit({ op: 'unpick', post: two });
  await b.submit({ op: 'pick', post: answer, lens: 'support' });
  assert.equal((await c.board()).picks.length, 3);
  await b.block(a);
  const after = await c.board();
  assert.equal(after.post69[root], undefined);
  assert.ok(!after.picks.some(p => p.post === answer));
  await b.submit({ op: 'block', member: a.id, enabled: false });
  assert.equal((await a.board()).post69[root], undefined);
});

test('Branch watches are private, pick the nearest ancestor and give direct notifications priority', async t => {
  const { member } = await fixture(t);
  const a = await member('poster'), b = await member('responder'), c = await member('subscriber');
  const root = await a.publish('اتعلمت أسأل قبل ما أرد.');
  const first = await b.publish('إيه أكتر حاجة فرقت معاك؟', root);
  const old = await a.publish('الهدوء في الكلام.', root, first);
  const watch = { op: 'watch71', post: first, enabled: true, previous: null };
  await c.submit(watch);
  await c.submit(watch, 404);
  assert.ok(!(await c.board()).activity.some(e => e.id === old));
  assert.ok(!(await a.board()).watch71?.[first]);
  const second = await a.publish('وبدأت أفهمهم أكتر.', root, first);
  const view = await c.board();
  assert.equal(view.activity.find(e => e.id === second).branch, first);
  await c.submit({ ...watch, post: second });
  const third = await b.publish('دي خطوة مهمة.', root, second);
  const notifications = (await c.board()).activity.filter(e => e.id === third);
  assert.equal(notifications.length, 1);
  assert.equal(notifications[0].branch, second);
  await c.submit({ ...watch, choice: 'mute', previous: view.watch71[first].changed });
  assert.equal((await c.board()).watch71[first].muted, true);
  const own = await c.publish('أنا جربت كمان.', root, third);
  const direct = await a.publish('طب حصل إيه؟', root, own);
  assert.deepEqual((await c.board()).activity.filter(e => e.id === direct).map(e => e.kind), ['reply']);
  await c.block(b);
  await c.submit({ op: 'block', member: b.id, enabled: false });
  assert.deepEqual((await c.board()).watch71 || {}, {});
});

test('Opinion invitations require mutual follows. Dismissal is private and survives cancellation', async t => {
  const { member } = await fixture(t);
  const a = await member('inviter'), b = await member('invited'), c = await member('bystander');
  const root = await c.publish('محتاج رأي من حد مر بالتجربة.');
  const invite = { op: 'inviteOpinion', post: root, member: b.id, enabled: true };
  await a.follow(b);
  await a.submit(invite, 404);
  await b.follow(a);
  await a.submit(invite);
  const reader = await b.board(), first = reader.opinionInvites[0];
  assert.ok(reader.activity.some(e => e.kind === 'opinion' && e.id === first.id));
  assert.deepEqual((await c.board()).opinionInvites, []);
  await c.submit({ op: 'dismissOpinion', id: first.id }, 404);
  await b.submit({ op: 'dismissOpinion', id: first.id });
  assert.deepEqual((await b.board()).opinionInvites, []);
  assert.deepEqual((await a.board()).opinionInvites, [first]);
  await a.submit({ ...invite, enabled: false });
  await a.submit(invite);
  assert.deepEqual((await b.board()).opinionInvites, []);
  assert.deepEqual((await a.board()).opinionInvites, [first]);
  const second = await a.publish('احكيلي عن تجربة حصلت معاك.');
  await a.submit({ ...invite, post: second });
  assert.equal((await b.board()).opinionInvites.length, 1);
  await b.submit({ op: 'follow', member: a.id, enabled: false });
  await b.follow(a);
  assert.deepEqual((await a.board()).opinionInvites, []);
  assert.deepEqual((await b.board()).opinionInvites, []);
});

test('Older threads stay available through private watches and highlights, respecting per-reader reports', async t => {
  const { member, db } = await fixture(t);
  const a = await member('host'), b = await member('guest'), c = await member('watcher');
  const root = await a.publish('سؤال لسه بفكر فيه.');
  const response = await b.publish('يمكن نبدأ بحاجة بسيطة.', root);
  await c.submit({ op:'watch71', enabled:true, post:response });
  await a.submit({ op:'pick', post:root, lens:'difference' });
  await a.submit({ op:'post69', root, reply:response, previous:null, enabled:true });
  await db.batch(Array.from({length: 78}, (_,j) => db.prepare(
    "INSERT INTO g47_entries(id,author_id,kind,topic,body,created_at) VALUES(?,?,'story','life','موقف عابر.',?)"
  ).bind(randomUUID(), a.id, Date.now() + j)));
  const after = await c.board();
  assert.ok(after.watch71[response]);
  assert.ok(postById(after,root));
  assert.equal((await b.board('?person=' + a.id)).picks[0].post, root);
  await c.submit({ op:'report', post:response, reason:'spam' });
  const reported = await c.board('?post=' + root);
  assert.ok(!reported.watch71?.[response]);
  assert.ok(!postById(reported, response));
  assert.ok(!reported.post69[root]);
  assert.equal((await a.board()).post69[root], response);
});

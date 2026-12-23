// node --test tool/live_api_test.cjs (Node 24). No network or real accounts.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { database } = require('./live_test_db.cjs');

const read = (path) => readFileSync(join(__dirname, '..', path), 'utf8');
const worker = import('data:text/javascript;base64,' +
  Buffer.from(read('edge/social.js')).toString('base64'));
const origin = 'https://community.example.test';
const endpoint = origin + '/api/community';
const uuid = /^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i;

function site(t) {
  const DB = database(t);
  // Model the verified session supplied by the Worker for each request.
  function visitor(identity = randomUUID()) {
    const env = { DB, accountKey: identity ? 'opaque-id-' + identity : null };
    let viewer;
    async function request(payload, options = {}) {
      const headers = new Headers({
        'content-type': 'application/json', origin, 'x-ghareeb': '1',
      });
      for (const [key, value] of Object.entries(options.headers || {})) {
        if (value === null) headers.delete(key);
        else headers.set(key, value);
      }
      const response = await (await worker).social(new Request(endpoint + (options.query || ''), {
        method: options.method ?? (payload == null ? 'GET' : 'POST'),
        headers,
        body: options.raw ?? (payload == null ? undefined : JSON.stringify(payload)),
      }), env);
      assert.match(response.headers.get('cache-control') || '', /no-store/);
      const text = await response.text();
      assert.doesNotMatch(text, /opaque-id-|private@example\.test|Private Legal Name/);
      assert.doesNotMatch(text, /"(?:account_key|user_id|email|full_name|birth|birthdate|ip_address)"\s*:/i);
      return { status: response.status, data: JSON.parse(text) };
    }
    async function board(query) {
      const { data, status } = await request(null, { query });
      assert.equal(status, 200);
      if (data.me) {
        assert.equal(data.signedIn, true);
        const people = [data.me, ...data.members, ...data.blocked];
        for (const person of people) {
          assert.match(person.id, uuid);
          assert.ok(Number.isInteger(person.avatar) && person.avatar >= 0 && person.avatar < 8);
          assert.match(person.name, /^(مدار|ورق|أفق|موج|قمر|نهر|وتر|سحاب) [0-9]{4,}$/);
          assert.ok(Number.isFinite(Date.parse(person.created_at)));
          assert.equal(person.points, 0);
        }
        const visible = new Set([data.me, ...data.members].map(person => person.id));
        const entries = new Map(data.posts.map(entry => [entry.id, entry]));
        assert.equal(entries.size, data.posts.length);
        for (const row of data.posts) {
          assert.ok(visible.has(row.author_id));
          assert.ok(Number.isFinite(Date.parse(row.created_at)));
          assert.equal(row.voted, false);
          assert.equal(row.helpful, 0);
          assert.equal(typeof row.body, 'string');
          if (row.parent_id) assert.ok(entries.has(row.parent_id));
          assert.ok(!Object.hasOwn(row, 'quote_hidden'));
          if (row.quote_id || row.quote_unavailable) {
            assert.equal(row.kind, 'story');
            assert.equal(row.parent_id, null);
            if (row.quote_unavailable) {
              assert.ok(!Object.hasOwn(row, 'quote_id'));
            } else {
              const src = entries.get(row.quote_id);
              assert.ok(src && !src.quote_id && !src.quote_unavailable && !src.reply_target_unavailable);
              assert.notEqual(src.author_id, row.author_id);
              assert.ok(row.created_at > src.created_at);
            }
          }
          if (row.reply_to) {
            assert.equal(entries.get(row.reply_to)?.parent_id, row.parent_id);
            assert.ok(!row.reply_target_unavailable);
          }
        }
        for (const event of data.activity) {
          assert.ok(visible.has(event.actor));
          assert.ok(['reply', 'follow', 'impact', 'thanks', 'watch', 'update', 'quote'].includes(event.kind));
          assert.ok(Number.isFinite(Date.parse(event.created_at)));
          if (event.kind === 'quote') {
            const shared = entries.get(event.post);
            assert.equal(shared.author_id, event.actor);
            assert.equal(event.created_at, shared.created_at);
            assert.equal(entries.get(shared.quote_id)?.author_id, data.me.id);
          }
          if (event.kind === 'update') {
            const item = entries.get(event.post);
            assert.ok(['tried', 'repaired', 'changed'].includes(item.intent));
            assert.equal(item.author_id, event.actor);
            assert.equal(entries.get(item.parent_id).author_id, event.actor);
            assert.ok(data.watched.includes(item.parent_id) || entries.get(item.reply_to)?.author_id === data.me.id);
          }
          if (event.kind === 'impact') {
            assert.equal(entries.get(event.post)?.author_id, data.me.id);
            assert.equal(typeof event.thanked, 'boolean');
            assert.ok(['understood', 'perspective', 'laughter', 'support', 'relief'].includes(event.effect));
          } else if (event.kind === 'thanks') {
            const item = entries.get(event.post);
            assert.equal(item.author_id, event.actor);
            const key = (item.parent_id ? 'reply:' : 'post:') + item.id;
            assert.equal(data.my_impacts[key], event.effect);
            assert.ok(!Object.hasOwn(event, 'thanked'));
          } else {
            assert.ok(!Object.hasOwn(event, 'effect'));
          }
        }
      }
      return data;
    }
    async function submit(payload, options) {
      const result = await request({ viewer, ...payload }, options);
      assert.equal(result.data.ok, true, JSON.stringify(result));
      assert.equal(result.status, 200);
      return result.data;
    }
    async function reject(payload, { code, status, ...options } = {}) {
      const result = await request({ viewer, ...payload }, options);
      assert.ok(result.status >= 400 && result.status < 500, JSON.stringify(result));
      if (status !== undefined) assert.equal(result.status, status);
      assert.match(result.data.error, /^gh_/);
      if (code) assert.equal(result.data.error, code);
    }
    async function register(avatar = 2) {
      await submit({ op: 'join', adult: true, avatar });
      const state = await board();
      viewer = state.me.id;
      assert.equal(state.me.avatar, avatar);
      return state.me;
    }
    return { request, board, register, submit, reject, get id() { return viewer; } };
  }
  return visitor;
}

async function members(t) {
  const visitor = site(t);
  const [a, b, c] = [visitor(), visitor(), visitor()];
  await Promise.all([a.register(2), b.register(4), c.register(2)]);
  return { a, b, c };
}

function story(body = 'في الاجتماع رجعت الفكرة لصاحبها.') {
  return { op: 'publish', id: randomUUID(), topic: 'work', kind: 'story', body, intent: 'listen' };
}
function reply(root, body, target) {
  return { op: 'publish', id: randomUUID(), topic: root.topic, kind: 'reply',
    body, parent: root.id, replyTo: target?.id ?? null };
}
function eventOf(board, actor, kind, post = null) {
  return board.activity.find(e => e.actor === actor.id && e.kind === kind && e.post === post);
}
function absent(board, ...values) {
  const raw = JSON.stringify(board);
  for (const value of values) assert.ok(!raw.includes(value), 'Unexpected reference: ' + value);
}

test('no identity, no membership and a stale browser session cannot write', async t => {
  const visitor = site(t);
  const guest = visitor(null), a = visitor(), b = visitor();
  assert.deepEqual(await guest.board(), { signedIn: false });
  const spoof = { headers: { 'oai-authenticated-user-id': 'opaque-id-fake' } };
  assert.deepEqual((await guest.request(null, spoof)).data, { signedIn: false });
  await guest.reject({ op: 'join', adult: true, avatar: 2 }, { ...spoof, status: 401, code: 'gh_login' });
  await guest.reject({ op: 'join', adult: true, avatar: 2 }, { status: 401, code: 'gh_login' });
  await a.reject({ op: 'join', adult: false, avatar: 1 });
  await a.reject({ op: 'join', adult: true, avatar: 8 });
  await a.register();
  await a.submit(story());
  assert.deepEqual(await b.board(), { signedIn: true, me: null });
  await b.reject({ ...story(), viewer: a.id });
  await b.register();
  await b.reject({ ...story(), viewer: a.id }, { status: 403, code: 'gh_session' });
  await b.reject({ ...story(), viewer: undefined }, { status: 403 });
  assert.equal((await b.board()).posts.length, 1);
});

test('write guards reject bad method, origin, content type, body or missing request header', async t => {
  const a = site(t)();
  await a.register();
  const post = story();
  await a.reject(post, { method: 'PUT', status: 405 });
  await a.reject(post, { headers: { origin: 'https://other.example.test' }, status: 403 });
  await a.reject(post, { headers: { 'x-ghareeb': null }, status: 403 });
  await a.reject(post, { headers: { 'content-type': 'text/plain' } });
  await a.reject(post, { raw: '{' });
  await a.reject(post, { raw: JSON.stringify({ ...post, viewer: a.id, ignored: 'x'.repeat(20000) }) });
  assert.deepEqual((await a.board()).posts, []);
});

test('the same account returns to its pseudonym on another client without demo content', async t => {
  const visitor = site(t);
  const a = visitor('device-owner'), other = visitor();
  const me = await a.register(3);
  const second = visitor('device-owner');
  assert.deepEqual((await second.board()).me, me);
  assert.deepEqual((await second.board()).posts, []);
  const peer = await other.register(3);
  assert.notEqual(peer.id, me.id);
  assert.notEqual(peer.name, me.name);
  await a.request({ op: 'join', adult: true, avatar: 6 });
  assert.deepEqual((await second.board()).me, me);
  const root = story();
  await second.submit({ ...root, viewer: me.id });
  const board = await other.board();
  assert.equal(board.post_intents, true);
  assert.equal(board.posts.length, 1);
  assert.equal(board.posts[0].author_id, me.id);
  assert.equal(board.posts[0].intent, root.intent);
  assert.equal(board.posts[0].body, root.body);
});

test('alternating direct replies preserve exact targets and notify the addressed person', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const first = reply(root, 'تحب تحكي إيه اللي حصل؟');
  const boundary = reply(root, 'أفضل ما نحكيش تفاصيل.', first);
  const next = reply(root, 'تمام، هنقف هنا.', boundary);
  await a.submit(root);
  await b.submit(first);
  await c.submit(boundary);
  await b.submit(next);
  const author = await a.board(), participant = await b.board(), third = await c.board();
  const rows = new Map(author.posts.map(p => [p.id, p]));
  assert.equal(rows.get(first.id).author_id, b.id);
  assert.equal(rows.get(boundary.id).reply_to, first.id);
  assert.equal(rows.get(next.id).reply_to, boundary.id);
  // Flutter recognizes a turn only when its timestamp follows its parent.
  const times = [root, first, boundary, next].map(row => Date.parse(rows.get(row.id).created_at));
  for (let i = 1; i < times.length; i++) assert.ok(times[i] > times[i - 1]);
  assert.ok(eventOf(author, b, 'reply', first.id));
  assert.ok(!eventOf(author, c, 'reply', boundary.id));
  assert.ok(eventOf(participant, c, 'reply', boundary.id));
  assert.ok(eventOf(third, b, 'reply', next.id));
  await b.submit({ op: 'seen' });
  assert.ok(Number.isFinite(Date.parse((await b.board()).seenAt)));
  assert.equal((await c.board()).seenAt, third.seenAt);
});

test('reply styles are optional public context with separate, retry-safe validation', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  await a.submit(root);
  const first = { ...reply(root, 'ممكن أفهم إيه اللي حصل قبلها؟'), intent: 'ask' };
  await b.submit(first);
  await b.submit(first);
  for (const intent of ['disagree', null]) {
    await b.reject({ ...first, intent }, { status: 409, code: 'gh_invalid' });
  }
  const turns = [
    { ...reply(root, 'أنا شايف إننا لازم نسمع لصاحب الفكرة الأول.', first), intent: 'disagree' },
    { ...reply(root, 'مريت بنفس الموقف واتكلمنا على انفراد.'), intent: 'relate' },
    { ...reply(root, 'أنا معاك، لازم نعرف رأيه.'), intent: 'support' },
    { ...reply(root, 'بعد اللي سمعته قررت أتكلم معاه الأول.', first), intent: 'rethink' },
    { ...reply(root, 'شكرًا للتوضيح.'), intent: null },
    reply(root, 'شكرًا على وقتك.'),
  ];
  for (const turn of turns) await c.submit(turn);
  for (const intent of ['listen', 'advice', 'perspective', 'kindness', 'confession', 'today',
                        'unknown', 'Ask', '', false, ['ask'], { style: 'ask' }]) {
    await c.reject({ ...reply(root, 'ردّ.'), intent }, { status: 400, code: 'gh_invalid' });
  }
  for (const intent of ['ask', 'disagree', 'relate', 'support', 'rethink']) {
    for (const kind of ['story', 'ask']) {
      await a.reject({ ...story(), kind, intent }, { status: 400, code: 'gh_invalid' });
    }
  }
  await c.reject({ ...first, id: randomUUID(), parent: null });
  for (const viewer of [a, b, c]) {
    const view = await viewer.board();
    const expected = [root, first, ...turns];
    assert.equal(view.posts.length, expected.length);
    for (const turn of expected) {
      const row = view.posts.find(p => p.id === turn.id);
      assert.equal(row.intent, turn.intent ?? null);
      assert.equal(row.reply_to, turn.replyTo ?? null);
    }
    assert.deepEqual(view.my_impacts, {});
    assert.deepEqual(view.impact_summary, []);
  }
  assert.ok(eventOf(await b.board(), c, 'reply', turns[0].id));
  assert.ok(!eventOf(await a.board(), c, 'reply', turns[0].id));
});

test('a publication retry cannot create two rows, change text or claim another member’s id', async t => {
  const { a, b } = await members(t);
  const post = story();
  await Promise.all([a.submit(post), a.submit(post)]);
  await a.submit(post);
  await a.reject({ ...post, body: 'نص مختلف' });
  await b.reject(post);
  await b.reject({ op: 'withdraw', post: post.id });
  const shared = await b.board();
  assert.equal(shared.posts.length, 1);
  assert.equal(shared.posts[0].body, post.body);
  assert.equal(shared.posts[0].author_id, a.id);
  await a.submit({ op: 'withdraw', post: post.id });
  await a.reject(post);
  assert.deepEqual((await b.board()).posts, []);
});

test('server enforces valid content, root topic and same-thread direct reply links', async t => {
  const { a, b } = await members(t);
  for (const body of ['  ', '\u200b', 'س'.repeat(1201), 'رقمي ٠١٠١٢٣٤٥٦٧٨', 'me@example.test', 'https://example.test/path']) {
    await a.reject(story(body));
  }
  await a.reject(story('يا غبي'), { code: 'gh_abuse' });
  await a.reject(story('اتصل على ٠١٠-١٢٣٤-٥٦٧٨'), { code: 'gh_contact' });
  await a.reject({ ...story(), id: 'invalid' });
  await a.reject({ ...story(), topic: 'unlisted' });
  await a.reject({ ...story(), kind: 'news' });
  await a.reject({ ...story(), intent: 'secret' });
  const one = story(), two = story('سمعت لزميلي للآخر.');
  await a.submit(one);
  await a.submit(two);
  const response = reply(one, 'ممكن أسأل سؤال؟');
  await b.submit(response);
  await a.reject(reply(two, 'في نقاش تاني.', response));
  await b.reject({ ...reply(one, 'عن موضوع تاني.'), topic: 'money' });
  await a.reject(reply(response, 'رد على رد من غير أصل.'));
  await a.reject(reply(story(), 'رد على موقف غايب.'));
  assert.equal((await b.board()).posts.length, 3);
});

test('follows, bookmarks and per-voice impact stay attributable only to the right accounts', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  await a.submit(root);
  const follow = { op: 'follow', member: a.id, enabled: true };
  const save = { op: 'save', post: root.id, enabled: true };
  const impact = { op: 'impact', post: root.id, kind: 'understood' };
  await a.reject(follow);
  await a.reject(impact);
  for (const operation of [follow, save, impact]) {
    await b.submit(operation);
    await b.submit(operation);
  }
  const own = await b.board(), recipient = await a.board(), unrelated = await c.board();
  assert.deepEqual(own.following, [a.id]);
  assert.deepEqual(own.mutual, []);
  assert.deepEqual(own.saved, [root.id]);
  assert.deepEqual(own.my_impacts, { ['post:' + root.id]: 'understood' });
  assert.ok(eventOf(recipient, b, 'follow'));
  assert.equal(eventOf(recipient, b, 'impact', root.id).effect, 'understood');
  assert.ok(recipient.impact_summary.includes('understood'));
  assert.deepEqual(unrelated.following, []);
  assert.deepEqual(unrelated.saved, []);
  assert.deepEqual(unrelated.my_impacts, {});
  assert.deepEqual(unrelated.activity, []);
  assert.deepEqual(unrelated.impact_summary, []);
  await a.submit({ ...follow, member: b.id });
  assert.deepEqual((await b.board()).mutual, [a.id]);
  await b.submit({ ...impact, kind: 'support' });
  assert.deepEqual((await a.board()).impact_summary, ['support']);
  await b.submit({ ...impact, kind: null });
  await b.submit({ ...save, enabled: false });
  await b.submit({ ...follow, enabled: false });
  assert.deepEqual((await a.board()).impact_summary, []);
  assert.deepEqual((await b.board()).following, []);
  assert.deepEqual((await b.board()).saved, []);
  assert.deepEqual((await a.board()).mutual, []);
});

test('a nested reply reaction is specific to the two parties, changeable and removable', async t => {
  let now = Date.now();
  t.mock.method(Date, 'now', () => now++);
  const { a, b, c } = await members(t);
  const root = story();
  const question = { ...reply(root, 'جربت تشرح له؟'), intent: 'ask' };
  const answer = { ...reply(root, 'رجعت له عشان أسمع كلامه.', question), intent: 'rethink' };
  await a.submit(root);
  await c.submit(question);
  await b.submit(answer);
  const react = kind => ({ op: 'impact', post: answer.id, kind });
  await b.reject(react('understood'));
  await c.reject(react('rethink'), { status: 400 });
  await c.submit(react('understood'));
  const initial = eventOf(await b.board(), c, 'impact', answer.id);
  assert.equal(initial.effect, 'understood');
  await c.submit(react('understood'));
  assert.deepEqual(eventOf(await b.board(), c, 'impact', answer.id), initial);
  const sender = await c.board();
  assert.deepEqual(sender.my_impacts, { ['reply:' + answer.id]: 'understood' });
  assert.deepEqual(sender.impact_summary, []);
  assert.equal(eventOf(sender, b, 'reply', answer.id).effect, undefined);
  for (const scope of ['', '?person=' + b.id, '?post=' + answer.id]) {
    const host = await a.board(scope);
    assert.ok(host.posts.some(row => row.id === answer.id && row.intent === 'rethink'));
    absent(host, initial.id, 'understood');
  }
  await c.submit(react('support'));
  const changed = await b.board();
  const impacts = changed.activity.filter(event => event.kind === 'impact');
  assert.equal(impacts.length, 1);
  assert.equal(impacts[0].effect, 'support');
  assert.ok(impacts[0].created_at > initial.created_at);
  assert.deepEqual(changed.impact_summary, ['support']);
  await a.submit(react('relief'));
  absent(await c.board(), 'relief');
  absent(await a.board(), 'support');
  await c.submit(react(null));
  await c.submit(react(null));
  const after = await b.board();
  assert.deepEqual(after.impact_summary, ['relief']);
  assert.ok(!eventOf(after, c, 'impact', answer.id));
  assert.equal(eventOf(after, a, 'impact', answer.id).effect, 'relief');
  assert.deepEqual((await c.board()).my_impacts, {});
});

test('reporting hides a styled reply from its reporter without revealing a private reaction', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const turn = { ...reply(root, 'أنا مختلف معاك في نقطة.'), intent: 'disagree' };
  const reaction = { op: 'impact', post: turn.id, kind: 'perspective' };
  await a.submit(root);
  await b.submit(turn);
  await a.submit(reaction);
  await c.submit({ op: 'report', post: turn.id, reason: 'privacy' });
  absent(await c.board('?post=' + turn.id), turn.id, turn.body, turn.intent, reaction.kind);
  await c.reject(reaction, { status: 404 });
  await c.reject({ ...reply(root, 'إيه هي؟', turn), intent: 'ask' }, { status: 404 });
  assert.equal(eventOf(await b.board(), a, 'impact', turn.id).effect, reaction.kind);
  await b.submit({ op: 'withdraw', post: turn.id });
  for (const viewer of [a, b, c]) {
    absent(await viewer.board(), turn.id, turn.body, turn.intent, reaction.kind);
  }
});

test('blocking is mutual, removes follows, and redacts reply targets under a third-party root', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const privateReply = { ...reply(root, 'ده رأيي في الموقف.'), intent: 'disagree' };
  const result = reply(root, 'شكرًا للتوضيح.', privateReply);
  await c.submit(root);
  await a.submit(privateReply);
  await b.submit(result);
  await b.submit({ op: 'follow', member: a.id, enabled: true });
  await a.submit({ op: 'follow', member: b.id, enabled: true });
  await b.submit({ op: 'impact', post: privateReply.id, kind: 'support' });
  await b.submit({ op: 'save', post: privateReply.id, enabled: true });
  await b.submit({ op: 'block', member: a.id, enabled: true });
  const blocker = await b.board(), blocked = await a.board();
  assert.deepEqual(blocker.blocked.map(m => m.id), [a.id]);
  assert.deepEqual(blocker.following, []);
  assert.deepEqual(blocked.following, []);
  assert.deepEqual(blocker.mutual, []);
  assert.deepEqual(blocked.mutual, []);
  assert.deepEqual(blocked.impact_summary, []);
  absent(blocker, privateReply.id, privateReply.body, privateReply.intent, 'support');
  absent(blocked, b.id, result.id, result.body, 'support');
  const redacted = blocker.posts.find(p => p.id === result.id);
  assert.equal(redacted.reply_target_unavailable, true);
  assert.ok(redacted.reply_to == null);
  assert.equal((await c.board()).posts.find(p => p.id === result.id).reply_to, privateReply.id);
  await a.reject(reply(root, 'رد جديد.', result));
  await b.reject({ op: 'follow', member: a.id, enabled: true });
  await b.submit({ op: 'block', member: a.id, enabled: false });
  assert.deepEqual((await b.board()).following, []);
  assert.equal((await b.board()).posts.find(p => p.id === result.id).reply_to, privateReply.id);
});

test('reports are private, non-duplicating and immediately hide the reported conversation', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const child = reply(root, 'حصل معايا كده كمان.');
  await a.submit(root);
  await c.submit(child);
  const report = { op: 'report', post: root.id, reason: 'privacy' };
  await b.reject({ ...report, reason: 'unknown' });
  await b.submit(report);
  await b.reject(report, { status: 409, code: 'gh_duplicate' });
  absent(await b.board(), root.id, root.body, child.id, child.body);
  assert.equal((await a.board()).posts.length, 2);
  assert.equal((await c.board()).posts.length, 2);
  await b.reject(reply(root, 'رد على نقاش مخفي.'));
});

test('withdrawn replies and roots cannot leak through saved items, impacts or activity', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const first = reply(root, 'إيه اللي شجعك؟');
  const second = reply(root, 'وجود زميل بيساعدني.', first);
  await a.submit(root);
  await b.submit(first);
  await a.submit(second);
  for (const post of [root, first, second]) {
    await c.submit({ op: 'save', post: post.id, enabled: true });
    await c.submit({ op: 'impact', post: post.id, kind: 'support' });
  }
  assert.equal((await c.board()).my_impacts['reply:' + first.id], 'support');
  await b.submit({ op: 'withdraw', post: first.id });
  for (const member of [a, b, c]) {
    const view = await member.board();
    absent(view, first.body, first.id);
    assert.equal(view.posts.find(p => p.id === second.id).reply_target_unavailable, true);
  }
  await a.submit({ op: 'withdraw', post: root.id });
  for (const member of [a, b, c]) {
    const view = await member.board();
    absent(view, root.id, second.id, root.body, second.body);
    assert.deepEqual(view.saved, []);
    assert.deepEqual(view.my_impacts, {});
    assert.deepEqual(view.impact_summary, []);
    assert.deepEqual(view.activity, []);
  }
  await c.reject(reply(root, 'وصلت متأخر.'));
});

test('retries do not consume posting limits and withdrawal does not reset them', async t => {
  const a = site(t)();
  await a.register();
  const first = story();
  await a.submit(first);
  for (let i = 1; i < 45; i++) await a.submit(story('موقف في الشغل رقم ' + i));
  await a.submit(first);
  await a.reject(story('تجربة اليوم.'), { status: 429, code: 'gh_limit' });
  await a.submit({ op: 'withdraw', post: first.id });
  await a.reject(story('مشاركة أخرى.'), { status: 429, code: 'gh_limit' });
});

test('an older saved discussion stays reachable as new posts fill the feed', async t => {
  const { a, b, c } = await members(t);
  const root = story('زميلي سألني عن رأيي في الاجتماع.');
  const response = reply(root, 'إيه اللي حصل بعدها؟');
  await a.submit(root);
  await b.submit(response);
  await c.submit({ op: 'save', post: response.id, enabled: true });
  for (let n = 0; n < 80; n++) {
    await (n % 2 ? a : b).submit(story('موقف تاني رقم ' + n));
  }
  const board = await c.board();
  assert.deepEqual(board.saved, [response.id]);
  assert.ok(board.posts.some(entry => entry.id === root.id && entry.body === root.body));
  assert.ok(board.posts.some(entry => entry.id === response.id && entry.parent_id === root.id));
});

test('watch limits are per member and inaccessible roots release their slots', async t => {
  const { a, b, c } = await members(t);
  const roots = Array.from({ length: 83 }, (_, index) => story('موقف ' + index));
  const watch = index => ({ op: 'watch', post: roots[index].id, enabled: true });
  for (const [i, root] of roots.entries()) await (i % 2 ? a : b).submit(root);
  for (let i = 0; i < 80; i++) await c.submit(watch(i));
  await c.submit(watch(0));
  await c.reject(watch(80), { status: 429, code: 'gh_limit' });
  assert.equal((await c.board()).watched.length, 80);
  await a.submit(watch(0));
  await a.reject({ op: 'withdraw', post: roots[0].id });
  assert.deepEqual((await a.board()).watched, [roots[0].id]);
  await b.submit({ op: 'withdraw', post: roots[0].id });
  await c.submit(watch(80));
  assert.deepEqual((await a.board()).watched, []);
  await c.submit({ op: 'report', post: roots[1].id, reason: 'spam' });
  await c.submit(watch(81));
  await c.reject(watch(82), { status: 429 });
  await a.submit({ op: 'block', member: c.id, enabled: true });
  await c.submit(watch(82));
  await a.submit({ op: 'block', member: c.id, enabled: false });
  assert.equal((await c.board()).watched.length, 41);
});

test('same-millisecond watch retries preserve the initial opt-in and never backfill earlier replies', async t => {
  const now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const { a, b, c } = await members(t);
  const root = story();
  const before = reply(root, 'فيه أمل نصلح الموقف.');
  const after = reply(root, 'هل جربت تسمع رأيه؟');
  const watch = { op: 'watch', post: root.id, enabled: true };
  await a.submit(root);
  await b.submit(before);
  await c.submit(watch);
  await b.submit(after);
  await c.submit(watch);
  const view = await c.board();
  assert.deepEqual(view.activity.map(e => [e.kind, e.actor, e.post]), [['watch', b.id, after.id]]);
  await c.submit({ ...watch, enabled: false });
  await c.submit(watch);
  assert.deepEqual((await c.board()).activity, []);
});

test('linked replies and personal alerts survive the global reply window', async t => {
  let now = Date.now();
  t.mock.method(Date, 'now', () => now++);
  const visitor = site(t);
  const [author, reader, helper, ...others] = Array.from({ length: 7 }, () => visitor());
  for (const client of [author, reader, helper, ...others]) await client.register();
  const root = story();
  const first = reply(root, 'حصل معايا موقف زي ده.');
  const second = reply(root, 'إيه اللي حصل معاك؟', first);
  const mine = reply(root, 'ممكن نتكلم عن الموقف؟');
  await author.submit(root);
  await author.submit(first);
  await helper.submit(second);
  await reader.submit(mine);
  await reader.submit({ op: 'watch', post: root.id, enabled: true });
  const earlier = story('نقاش قديم.');
  await author.submit(earlier);
  await helper.submit(reply(earlier, 'رد قديم خارج قائمة أحدث التعليقات.'));
  const active = story('في نقاش تاني.');
  await author.submit(active);
  for (const client of others) {
    for (let i = 0; i < 3; i++) await client.submit(reply(root, 'موقف تاني ' + i));
  }
  // Keep a personal reply newer than the other watched replies but outside
  // the main window. Its target predates the watched window as well.
  const last = reply(root, 'لسه حابب نتكلم؟', mine);
  await author.submit(last);
  for (const client of others) {
    for (let i = 0; i < 151; i++) await client.submit(reply(active, 'تعليق أخير ' + i));
  }
  const plain = await reader.board();
  absent(plain, first.id, second.id);
  assert.equal(plain.posts.find(p => p.id === earlier.id).has_peer_reply, true);
  assert.equal(plain.posts.some(p => p.parent_id === earlier.id), false);
  assert.ok(eventOf(plain, author, 'reply', last.id));
  assert.ok(!eventOf(plain, author, 'watch', last.id));
  for (const query of ['?post=' + second.id, '?person=' + helper.id]) {
    const view = await reader.board(query);
    assert.equal(view.posts.find(row => row.id === second.id)?.reply_to, first.id);
  }
});

test('Waiting for a reply ignores self clarifications, hidden and withdrawn comments', async t => {
  const visitor = site(t);
  const author = visitor(), responder = visitor(), reader = visitor();
  for (const person of [author, responder, reader]) await person.register();
  const root = story();
  const comment = reply(root, 'أنا شايف إننا ممكن نتفاهم.');
  const waiting = async person => !(await person.board()).posts.find(item => item.id === root.id).has_peer_reply;
  await author.submit(root);
  await author.submit(reply(root, 'أحب أوضح حاجة.'));
  assert.equal(await waiting(reader), true);
  await responder.submit(comment);
  assert.equal(await waiting(reader), false);
  await reader.submit({op:'block', member:responder.id, enabled:true});
  assert.equal(await waiting(reader), true);
  assert.equal(await waiting(author), false);
  await responder.submit({op:'withdraw', post:comment.id});
  assert.equal(await waiting(author), true);
});

test('only the author can update a visible thread, optionally crediting a peer on it', async t => {
  const { a, b, c } = await members(t);
  const root = story(), other = story('حصل موقف تاني.');
  const note = reply(root, 'فكرت أكلمه لوحدنا.');
  const source = reply(root, 'اسأله لو حابب تتكلموا.');
  const elsewhere = reply(other, 'هل جربت تسأله؟');
  await a.submit(root);
  await a.submit(other);
  await a.submit(note);
  await b.submit(source);
  await b.submit(elsewhere);
  const tried = { ...reply(root, 'سألته واتفقنا نقعد بكرة.', source), intent: 'tried' };
  const repaired = { ...reply(root, 'قعدنا واعتذرت له.'), intent: 'repaired' };
  const changed = { ...reply(root, 'بقيت أسأله قبل ما أتكلم باسمه.', source), intent: 'changed' };
  const missing = { status: 404, code: 'gh_missing' };
  for (const item of [tried, repaired, changed]) {
    await a.reject({ ...story(), intent: item.intent }, { status: 400 });
    await c.reject(item, missing);
  }
  for (const target of [root, note, elsewhere]) await a.reject({ ...tried, replyTo: target.id }, missing);
  await a.reject({ ...tried, topic: 'money' }, missing);
  await a.reject({ ...tried, parent: source.id }, missing);
  await Promise.all([a.submit(tried), a.submit(tried)]);
  await a.reject({ ...tried, intent: 'changed' }, { status: 409 });
  await a.reject({ ...tried, replyTo: null }, { status: 409 });
  assert.deepEqual((await b.board()).activity.map(e => [e.kind, e.post]), [['update', tried.id]]);
  assert.deepEqual((await c.board()).activity, []);
  const watch = { op: 'watch', post: root.id, enabled: true };
  await c.submit(watch);
  await a.submit(repaired);
  assert.ok(!eventOf(await b.board(), a, 'update', repaired.id));
  await b.submit(watch);
  await a.submit(changed);
  for (const [person, expected] of [[b, tried], [c, repaired]]) {
    const view = await person.board();
    assert.equal(view.activity.length, 2);
    assert.ok(eventOf(view, a, 'update', expected.id));
    assert.ok(eventOf(view, a, 'update', changed.id));
    for (const item of [tried, repaired, changed]) {
      const row = view.posts.find(p => p.id === item.id);
      assert.equal(row.intent, item.intent);
      assert.equal(row.reply_to, item.replyTo);
    }
  }
  assert.ok(!(await a.board()).activity.some(e => e.kind === 'update'));
  await c.submit({ ...watch, enabled: false });
  assert.deepEqual((await c.board()).activity, []);
});

test('hidden sources are redacted and withdrawing or blocking an update removes its event', async t => {
  const { a, b, c } = await members(t);
  const root = story();
  const source = reply(root, 'سمعت رأيه الأول؟');
  const update = { ...reply(root, 'سمعته وفهمت وجهة نظره.', source), intent: 'changed' };
  const missing = { status: 404, code: 'gh_missing' };
  await a.submit(root);
  await b.submit(source);
  await c.submit({ op: 'watch', post: root.id, enabled: true });
  await a.submit(update);
  const redacted = async viewer => {
    const view = await viewer.board('?post=' + update.id);
    absent(view, source.id, source.body);
    assert.equal(view.posts.find(p => p.id === update.id)?.reply_target_unavailable, true);
    return view;
  };
  await c.submit({ op: 'report', post: source.id, reason: 'privacy' });
  const watched = await redacted(c);
  absent(watched, b.id);
  assert.ok(eventOf(watched, a, 'update', update.id));
  await b.submit({ op: 'block', member: a.id, enabled: true });
  absent(await b.board('?post=' + update.id), root.id, update.id, update.body);
  absent(await redacted(a), b.id);
  await a.reject({ ...update, id: randomUUID() }, missing);
  await b.submit({ op: 'block', member: a.id, enabled: false });
  await b.submit({ op: 'withdraw', post: source.id });
  assert.deepEqual((await redacted(b)).activity, []);
  await a.reject({ ...update, id: randomUUID() }, missing);
  await a.submit({ op: 'withdraw', post: update.id });
  absent(await c.board('?post=' + update.id), update.id, update.body);
  const later = { ...reply(root, 'اتفقنا نجرب تاني.'), intent: 'tried' };
  await a.submit(later);
  await c.submit({ op: 'report', post: root.id, reason: 'privacy' });
  absent(await c.board('?post=' + later.id), root.id, later.id, later.body);
  await a.submit({ op: 'withdraw', post: root.id });
  await a.reject({ ...later, id: randomUUID() }, missing);
  absent(await b.board('?post=' + later.id), root.id, later.id, later.body);
});

test('updates keep the original story and exact source beyond both global windows', async t => {
  let now = Date.now();
  t.mock.method(Date, 'now', () => now++);
  const visitor = site(t);
  const [a, b, reader, ...others] = Array.from({ length: 7 }, () => visitor());
  for (const client of [a, b, reader, ...others]) await client.register();
  const root = story();
  const source = reply(root, 'ممكن ترد له حقه قدام الفريق؟');
  const update = { ...reply(root, 'رجعت له حقه قدامهم.', source), intent: 'repaired' };
  await a.submit(root);
  await b.submit(source);
  for (let i = 0; i < 6; i++) await b.submit(reply(root, 'باقي الحوار ' + i));
  await a.submit(update);
  for (let i = 0; i < 78; i++) await (i % 2 ? a : b).submit(story('موقف مختلف ' + i));
  const active = story('موقف النهارده.');
  await a.submit(active);
  for (const client of others) {
    for (let i = 0; i < 151; i++) await client.submit(reply(active, 'رأي تاني ' + i));
  }
  const view = await reader.board();
  assert.equal(view.posts.find(p => p.id === update.id)?.reply_to, source.id);
  assert.equal(view.posts.find(p => p.id === source.id)?.parent_id, root.id);
  assert.deepEqual(view.activity, []);
  assert.ok(eventOf(await b.board(), a, 'update', update.id));
  // Once the update ages out, a watcher can still see it with its original source.
  const newer = Array.from({ length: 35 }, (_, i) => ({
    ...reply(active, 'جربت خطوة تانية ' + i), intent: 'tried',
  }));
  for (const item of newer) await a.submit(item);
  absent(await reader.board(), update.id, root.id, source.id);
  await reader.submit({ op: 'watch', post: root.id, enabled: true });
  const watched = await reader.board();
  assert.equal(watched.posts.find(p => p.id === update.id)?.reply_to, source.id);
  assert.deepEqual(watched.activity, []);
  await reader.submit({ op: 'watch', post: root.id, enabled: false });
  await a.submit({ op: 'withdraw', post: newer[0].id });
  assert.equal((await reader.board()).posts.find(p => p.id === update.id)?.reply_to, source.id);
  await a.submit({ op: 'withdraw', post: update.id });
  absent(await reader.board(), update.id, root.id, source.id);
});

test('author updates share the reply quota and an exact retry remains safe at the limit', async t => {
  const a = site(t)();
  await a.register();
  const root = story();
  await a.submit(root);
  const update = { ...reply(root, 'جربت أتكلم معاه بصراحة.'), intent: 'tried' };
  await a.submit(update);
  await a.submit(update);
  for (let i = 0; i < 179; i++) await a.submit(reply(root, 'توضيح ' + i));
  await a.submit(update);
  await a.reject({ ...update, id: randomUUID() }, { status: 429, code: 'gh_limit' });
  await a.submit({ op: 'withdraw', post: update.id });
  await a.reject(reply(root, 'توضيح تاني.'), { status: 429, code: 'gh_limit' });
});

function bridge(source, body = 'أنا في موقف شبهه سألت صاحبي الأول هو محتاج إيه.') {
  return { ...story(body), topic: 'relations', quoteId: source.id };
}

function unlinked(view, linked) {
  const row = view.posts.find(x => x.id === linked.id);
  assert.equal(row?.body, linked.body);
  assert.equal(row.quote_unavailable, true);
  assert.ok(!Object.hasOwn(row, 'quote_id'));
  assert.ok(!view.activity.some(e => e.kind === 'quote' && e.post === linked.id));
}

test('linked stories are independent, retry-safe, and notify only the original speaker', async t => {
  const now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const { a, b, c } = await members(t);
  const root = { ...story('هو رأيكم إيه؟'), kind: 'ask' };
  const idea = reply(root, 'ممكن تتكلم معاه الأول وبعدها تقرر.');
  const update = { ...reply(root, 'كلمته وغيّرت رأيي.', idea), intent: 'changed' };
  await a.submit(root);
  await b.submit(idea);
  await a.submit(update);
  for (const [source, owner, peer] of [[root,a,b], [idea,b,a], [update,a,b]]) {
    const item = bridge(source);
    await peer.submit({ op:'watch', post:root.id, enabled:true });
    await Promise.all([c.submit(item), c.submit(item)]);
    await c.reject({ ...item, quoteId:null }, { status:409 });
    await c.reject({ ...item, quoteId:randomUUID() }, { status:409 });
    await peer.reject(bridge(item, 'قصة مرتبطة بقصة تانية.'), { status:404 });
    for (const viewer of [a, b, c]) {
      const view = await viewer.board();
      const visible = view.posts.filter(e => e.id === item.id);
      assert.equal(visible.length,1);
      assert.equal(visible[0].quote_id,source.id);
      assert.equal(visible[0].body,item.body);
      assert.equal(visible[0].topic,'relations');
      assert.equal(visible[0].reply_to,null);
      assert.equal(view.activity.filter(e => e.kind === 'quote' && e.post === item.id).length,
        viewer === owner ? 1 : 0);
    }
  }
  const current = (await b.board()).posts.find(x => x.quote_id === idea.id);
  const reaction = reply(current, 'أنا كمان سألت الأول.');
  await b.submit(reaction);
  const third = bridge(reaction, 'أنا كنت بسأل نفسي الأول.');
  await a.submit(third);
  assert.ok(eventOf(await b.board(),a,'quote',third.id));
  assert.ok(eventOf(await c.board(),b,'reply',reaction.id));
  await a.submit({ op:'withdraw', post:third.id });
  absent(await b.board(),third.id,third.body);
});

test('a quote must be a different personal story from a currently visible source', async t => {
  const { a, b, c } = await members(t);
  const root = story(), idea = reply(root,'اتكلموا مع بعض على انفراد.');
  await a.submit(root);
  await b.submit(idea);
  const draft = bridge(idea);
  for (const quoteId of ['bad', {}, [root.id], true, 42, draft.id]) {
    await c.reject({ ...draft, quoteId }, { status:400 });
  }
  await c.reject({ ...draft, kind:'ask' }, { status:400 });
  await c.reject({ ...reply(root,'جربت'), quoteId:idea.id }, { status:400 });
  await c.reject({ ...draft, parent:root.id }, { status:400 });
  await c.reject({ ...draft, replyTo:root.id }, { status:400 });
  await c.reject({ ...draft, body:'  '+idea.body+' ' });
  await c.reject({ ...draft, body:'' });
  await c.reject({ ...draft, quoteId:randomUUID() }, { status:404 });
  await b.reject(draft, { status:404 });
  await a.reject(bridge(root), { status:404 });
  await c.submit({ op:'report', post:root.id, reason:'privacy' });
  await c.reject(draft, { status:404 });
  await c.reject(bridge(root), { status:404 });
  await b.submit({ op:'block', member:a.id, enabled:true });
  await a.reject(draft, { status:404 });
  await b.reject(bridge(root), { status:404 });
  assert.equal((await c.board()).posts.length,0);
});

test('only the source speaker can unlink, with no removal or replay of the new story', async t => {
  const { a, b, c } = await members(t);
  const root = story(), source = reply(root,'إدّيه فرصة يحكي الأول.');
  const linked = bridge(source), more = bridge(source, 'عملتها في البيت كمان.');
  await a.submit(root);
  await b.submit(source);
  await c.submit(linked);
  await c.submit(more);
  const unlink = { op:'unlink', post:linked.id };
  for (const person of [a,c]) await person.reject(unlink, { status:404 });
  await b.reject({ ...unlink,post:source.id }, { status:404 });
  await b.reject({ ...unlink,viewer:c.id }, { status:403 });
  await b.submit(unlink);
  await b.submit(unlink);
  await c.submit(linked);
  await c.reject({ ...linked,quoteId:root.id }, { status:409 });
  for (const viewer of [a,b,c]) {
    const view = await viewer.board('?post='+linked.id);
    unlinked(view,linked);
    assert.equal(view.posts.find(e => e.id === more.id).quote_id,source.id);
    assert.equal(view.posts.find(e => e.id === source.id).body,source.body);
  }
  assert.ok(eventOf(await b.board(),c,'quote',more.id));
  await a.reject(bridge(linked, 'حصل معايا حاجة شبهها.'), {status:404});
  const followUp = reply(linked,'كملت كلامك مع صاحبك؟');
  await b.submit(followUp);
  assert.ok(eventOf(await c.board(),b,'reply',followUp.id));
});

test('source removal, private reports and blocks hide the exact link, including in focused views', async t => {
  const visitor = site(t);
  const [a,b,c,d] = Array.from({ length:4 }, () => visitor());
  for (const person of [a,b,c,d]) await person.register();
  const root = story(), idea = reply(root,'سمعت منه؟');
  const nested = reply(root,'خلّيته يشرحلي موقفه.',idea);
  const linked = bridge(nested);
  await a.submit(root);
  await b.submit(idea);
  await a.submit(nested);
  await c.submit(linked);
  const query = '?post=' + linked.id;
  await d.submit({ op:'report', post:idea.id, reason:'privacy' });
  const reported = await d.board(query);
  unlinked(reported,linked);
  absent(reported,idea.id,idea.body);
  await d.reject(bridge(nested),{status:404});
  assert.ok(eventOf(await a.board(),c,'quote',linked.id));
  await a.submit({ op:'block',member:c.id,enabled:true });
  unlinked(await b.board(query),linked);
  absent(await c.board(query),nested.id,nested.body,root.id,root.body);
  absent(await a.board(query),linked.id,linked.body);
  await a.submit({ op:'block',member:c.id,enabled:false });
  await b.submit({ op:'withdraw',post:idea.id });
  for (const reader of [a,b,c,d]) {
    const view = await reader.board(query);
    unlinked(view,linked);
    absent(view,idea.id,idea.body);
  }
  await c.reject(bridge(nested),{ status:404 });
  const second = bridge(root);
  await b.submit(second);
  await a.submit({ op:'withdraw',post:root.id });
  const view = await d.board(query);
  unlinked(view,second);
  unlinked(view,linked);
  absent(view,nested.id,nested.body,root.id,root.body);
});

test('older linked stories preserve their source, its target and root beyond both feed limits', async t => {
  let now = Date.now();
  t.mock.method(Date, 'now', () => now++);
  const visitor = site(t);
  const [a,b,c,d,...others] = Array.from({ length:8 }, () => visitor());
  for (const person of [a,b,c,d,...others]) await person.register();
  const root = story(), first = reply(root,'حصل معاك قبل كده؟');
  const second = reply(root,'اتعلمت من أول مرة.',first);
  const linked = bridge(second);
  await a.submit(root);
  await c.submit(first);
  await b.submit(second);
  await c.submit(linked);
  for (let i=0;i<78;i++) await (i%2 ? a : b).submit(story('موقف في البيت '+i));
  const active = story('موقف جديد.');
  await a.submit(active);
  for (const client of others) {
    for (let i=0;i<151;i++) await client.submit(reply(active,'رأي مختلف '+i));
  }
  const check = view => {
    assert.equal(view.posts.find(e => e.id === linked.id)?.quote_id,second.id);
    assert.equal(view.posts.find(e => e.id === second.id)?.reply_to,first.id);
    assert.equal(view.posts.find(e => e.id === first.id)?.parent_id,root.id);
  };
  check(await d.board());
  for (let i=0;i<35;i++) await others[0].submit(bridge(active,'موقف تاني '+i));
  absent(await d.board(),linked.id,root.id,first.id,second.id);
  check(await d.board('?post='+linked.id));
  check(await d.board('?post='+second.id));
  check(await d.board('?person='+b.id));
  assert.ok(eventOf(await b.board(),c,'quote',linked.id));
  await b.submit({ op:'unlink',post:linked.id });
  const hidden = await d.board('?post='+linked.id);
  unlinked(hidden,linked);
  absent(hidden,root.id,first.id,first.body,second.id,second.body);
});

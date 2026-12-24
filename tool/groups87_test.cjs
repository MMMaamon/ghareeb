// Open groups: any member makes one, finds one and joins it. Strangers meet
// there, so every limit is checked against the server and not the page.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const api = (u, op, more = {}, status) => u.groups({ op, ...more }, status);
const panel = (u, action = 'view', more = {}, status) => u.submit({ op: 'safety67', choice: 'owner83', action, ...more }, status);
const help = (u, task, more = {}, status) => u.submit({ op: 'safety67', choice: 'help75', task, ...more }, status);

async function group(u, more = {}, status) {
  const room = randomUUID();
  const reply = await api(u, 'create', { room, name: 'ناس بتشتغل من البيت', about: 'نحكي عن الشغل من البيت ونساعد بعض.',
    topic: 'work', mark: 14, entry: 'open', ...more }, status);
  return status ? reply : reply.group;
}
async function say(u, room, body, reply, status) {
  const id = randomUUID();
  const result = await api(u, 'send', { room: room.id, id, body, ...(reply ? { reply } : {}) }, status);
  return status ? result.error : id;
}
const read = (u, room, more = {}, status) => api(u, 'read', { room: room.id, ...more }, status);

/** The two counts kept on a group always match its rows. */
async function counted(f) {
  const { results } = await f.db.prepare(`SELECT g.name,g.lines,g.people,(SELECT COUNT(*) FROM g87_lines WHERE room=g.id) AS said,
    (SELECT COUNT(*) FROM g87_people WHERE room=g.id AND role IN ('owner','helper','member')) AS inside FROM g87_groups g`).all();
  for (const g of results) assert.deepEqual([g.lines, g.people], [g.said, g.inside], g.name);
}

function skip(ms) {
  let now = Date.now() + ms;
  Date.now.mock.mockImplementation(() => now++);
}

test('A brand new member makes a group, and a stranger finds it, joins and talks', async t => {
  const f = await fixture(t);
  const a = await f.member('maker'), b = await f.member('guest'), c = await f.member('third');
  const room = await group(a);
  assert.equal(room.role, 'owner');
  assert.equal(room.people, 1);

  const home = await api(b, 'home');
  assert.deepEqual(home.mine, []);
  assert.equal(home.found[0].id, room.id);
  assert.equal(home.found[0].owner.id, a.id);
  assert.equal(home.found[0].role, undefined);
  // What is said inside stays inside until someone joins.
  await say(a, room, 'أهلًا بيكم، كل واحد يحكي يومه بيبدأ إزاي');
  await read(b, room, {}, 404);
  await say(b, room, 'مش المفروض توصل', undefined, 404);
  assert.ok(!JSON.stringify(await api(b, 'card', { room: room.id })).includes('يومه بيبدأ'));

  assert.equal((await api(b, 'join', { room: room.id })).group.role, 'member');
  assert.equal((await api(b, 'join', { room: room.id })).group.people, 2);
  const page = await read(b, room);
  assert.equal(page.lines[0].body, 'أهلًا بيكم، كل واحد يحكي يومه بيبدأ إزاي');
  assert.equal(page.lines[0].opening, true);
  assert.equal(page.before, null);
  const first = await say(b, room, 'أنا ببدأ بالقهوة وبعدها أرد على الرسايل', page.lines[0].id);
  await say(b, room, 'وبعد الضهر الدنيا بتبقى أهدى');

  // The open page asks only for what is new.
  const seen = await read(a, room);
  assert.equal(seen.lines.length, 3);
  assert.deepEqual(seen.lines[1].reply, { id: page.lines[0].id, actor: a.id, body: 'أهلًا بيكم، كل واحد يحكي يومه بيبدأ إزاي' });
  assert.equal(seen.lines[1].opening, true);
  assert.equal(seen.lines[2].opening, undefined);
  assert.deepEqual(await read(a, room, { since: seen.version, after: seen.until }), { ok: true, same: true });
  const next = await say(b, room, 'حد تاني عنده روتين مختلف؟');
  const more = await read(a, room, { since: seen.version, after: seen.until });
  assert.equal(more.added, true);
  assert.deepEqual(more.lines.map(l => l.id), [next]);
  // Repeating a send after a lost answer never writes it twice.
  await api(b, 'send', { room: room.id, id: next, body: 'حد تاني عنده روتين مختلف؟' });
  assert.equal((await read(a, room)).lines.length, 4);
  await api(c, 'send', { room: room.id, id: next, body: 'حد تاني عنده روتين مختلف؟' }, 404);

  // Taking words back removes them from the page and from every quote.
  const quote = await say(a, room, 'القهوة أول حاجة برضه عندي', first);
  await api(a, 'remove', { room: room.id, id: next });
  await api(b, 'remove', { room: room.id, id: first });
  const after = await read(a, room, { since: more.version, after: more.until });
  assert.equal(after.added, undefined);
  assert.ok(!after.lines.some(l => l.id === first || l.id === next));
  assert.deepEqual(after.lines.find(l => l.id === quote).reply, { id: first });
  await api(b, 'remove', { room: room.id, id: quote }, 403);
  await counted(f);
});

test('Entry by request waits for the owner, and a refused member may ask again', async t => {
  const f = await fixture(t);
  const a = await f.member('gate_a'), b = await f.member('gate_b'), c = await f.member('gate_c');
  const room = await group(a, { entry: 'ask' });
  assert.equal((await api(b, 'join', { room: room.id })).group.role, 'asked');
  await read(b, room, {}, 404);
  await api(b, 'person', { room: room.id, member: b.id, act: 'accept' }, 404);
  assert.deepEqual((await a.board()).rooms, { fresh: 0, asked: 1 });
  assert.equal((await api(a, 'home')).mine[0].asked, 1);
  assert.equal((await api(a, 'people', { room: room.id })).people[0].role, 'asked');
  await api(a, 'person', { room: room.id, member: b.id, act: 'refuse' });
  assert.equal((await a.board()).rooms, undefined);
  await api(b, 'join', { room: room.id });
  const { people } = await api(a, 'person', { room: room.id, member: b.id, act: 'accept' });
  assert.equal(people.find(p => p.id === b.id).role, 'member');
  assert.equal((await api(b, 'card', { room: room.id })).group.people, 2);
  await read(b, room);
  // Members do not see who is waiting. Opening the door lets them in.
  await api(c, 'join', { room: room.id });
  assert.ok(!(await api(b, 'people', { room: room.id })).people.some(p => p.id === c.id));
  await api(b, 'edit', { room: room.id, name: 'اسم جديد', about: 'وصف جديد للمجموعة دي', topic: 'life', mark: 1, entry: 'open' }, 403);
  const { group: open } = await api(a, 'edit', { room: room.id, name: 'اسم جديد', about: 'وصف جديد للمجموعة دي',
    rules: 'احكي اللي حصل، من غير أسماء.', topic: 'life', mark: 1, entry: 'open' });
  assert.equal(open.people, 3);
  assert.equal(open.rules, 'احكي اللي حصل، من غير أسماء.');
  assert.equal((await api(c, 'card', { room: room.id })).group.role, 'member');
  await counted(f);
});

test('Helpers look after members, the owner looks after helpers', async t => {
  const f = await fixture(t);
  const [a, h, m, x] = await Promise.all(['own', 'aid', 'mem', 'rude'].map(n => f.member('role_' + n)));
  const room = await group(a);
  for (const u of [h, m, x]) await api(u, 'join', { room: room.id });
  const act = (u, who, what, status) => api(u, 'person', { room: room.id, member: who.id, act: what }, status);
  await act(m, x, 'out', 403);
  await act(m, m, 'helper', 403);
  await act(a, h, 'helper');
  await act(h, m, 'helper', 403);
  await act(h, a, 'out', 403);
  const line = await say(x, room, 'كلام مزعج في المجموعة'), own = await say(a, room, 'كلام صاحبة المجموعة هنا');
  await api(m, 'remove', { room: room.id, id: line }, 403);
  await api(h, 'remove', { room: room.id, id: own }, 403);
  await api(h, 'remove', { room: room.id, id: line });
  await act(h, x, 'out');
  await read(x, room, {}, 404);
  assert.equal((await api(x, 'join', { room: room.id }, 403)).error, 'gh_room_out');
  assert.ok(!(await api(x, 'find')).found.length);
  assert.ok(!(await api(x, 'home')).mine.length);
  assert.ok(!(await api(m, 'people', { room: room.id })).people.some(p => p.id === x.id));
  await act(h, x, 'return');
  await api(x, 'join', { room: room.id });

  // The group is handed over, never orphaned.
  await act(a, m, 'owner');
  assert.equal((await api(a, 'card', { room: room.id })).group.role, 'helper');
  assert.equal((await api(m, 'card', { room: room.id })).group.owner.id, m.id);
  await api(m, 'leave', { room: room.id });
  const left = (await api(x, 'card', { room: room.id })).group;
  assert.equal(left.owner.id, a.id, 'the longest-standing helper');
  assert.equal(left.people, 3);
  await api(x, 'end', { room: room.id }, 403);
  await api(a, 'end', { room: room.id });
  await api(h, 'card', { room: room.id }, 404);
  await counted(f);
});

test('Limits hold on names, contact details, pace and number of groups', async t => {
  const f = await fixture(t);
  const a = await f.member('limit_a'), b = await f.member('limit_b');
  assert.equal((await group(a, { name: 'كلموني 01012345678' }, 400)).error, 'gh_contact');
  assert.equal((await group(a, { about: 'ابعتلي على test@example.com' }, 400)).error, 'gh_contact');
  await group(a, { name: 'اب' }, 400);
  await group(a, { topic: 'sport' }, 400);
  await group(a, { mark: 144 }, 400);
  await group(a, { entry: 'hidden' }, 400);
  const room = await group(a);
  await group(a); await group(a);
  assert.equal((await group(a, {}, 429)).error, 'gh_room_limit');
  await api(b, 'join', { room: room.id });
  assert.equal(await say(b, room, 'رقمي 01012345678 كلموني', undefined, 400), 'gh_contact');
  await say(b, room, 'نفس الكلام'); await say(b, room, 'نفس الكلام');
  assert.equal(await say(b, room, 'نفس الكلااام!', undefined, 429), 'gh_slow');
  for (let i = 0; i < 39; i++) await say(b, room, 'رسالة مختلفة عن اللي قبلها ' + 'أبجدهوزحطيكلمنسعفصقرشتثخذضظغ'[i % 28].repeat(1 + i % 3) + i);
  assert.equal(await say(b, room, 'رسالة زيادة عن الحد', undefined, 429), 'gh_limit');
  skip(601000);
  await say(b, room, 'بعد شوية عادي');
  // Pages of forty, oldest last.
  const last = await read(a, room);
  assert.equal(last.lines.length, 40);
  const older = await read(a, room, { before: last.before });
  assert.equal(older.lines.length, 2);
  assert.equal(older.before, null);
  // An old page that missed more than one screen starts again.
  assert.equal((await read(a, room, { since: 1, after: 0 })).added, undefined);
  await counted(f);
});

test('A report carries the server’s own words, hides them for the reporter and can remove them', async t => {
  const f = await fixture(t);
  const boss = await f.member('site_boss');
  f.admin(boss.id);
  const a = await f.member('rep_a'), x = await f.member('rep_x');
  const crowd = await Promise.all([1, 2, 3].map(n => f.member('rep_c' + 'abc'[n - 1])));
  const room = await group(a);
  for (const u of [x, ...crowd]) await api(u, 'join', { room: room.id });
  await say(a, room, 'اتفضلوا احكوا براحتكم');
  const bad = await say(x, room, 'كلام مؤذي لحد في المجموعة');
  const ticket = randomUUID();
  await api(x, 'report', { room: room.id, id: randomUUID(), line: bad, reason: 'abuse' }, 403);
  await api(crowd[0], 'report', { room: room.id, id: ticket, line: bad, reason: 'abuse' });
  await api(crowd[0], 'report', { room: room.id, id: ticket, line: bad, reason: 'abuse' });
  assert.ok(!(await read(crowd[0], room)).lines.some(l => l.id === bad));
  assert.ok((await read(crowd[1], room)).lines.some(l => l.id === bad));

  // New accounts can report, and their reports alone never hide anything.
  await api(crowd[1], 'report', { room: room.id, id: randomUUID(), line: bad, reason: 'abuse' });
  await api(crowd[2], 'report', { room: room.id, id: randomUUID(), line: bad, reason: 'abuse' });
  assert.ok((await read(a, room)).lines.some(l => l.id === bad));
  skip(25 * 3600000);
  const second = await say(x, room, 'كلام مؤذي تاني لنفس الشخص');
  for (const u of crowd) await api(u, 'report', { room: room.id, id: randomUUID(), line: second, reason: 'abuse' });
  assert.ok(!(await read(a, room)).lines.some(l => l.id === second), 'held until a decision');

  const queue = (await help(boss, 'list', { queue: true })).items.filter(i => i.scope === 'room');
  assert.equal(queue.length, 6);
  const item = await help(boss, 'read', { id: ticket, queue: true });
  assert.equal(item.room, room.name);
  assert.equal(item.what, 'line');
  assert.deepEqual(item.thread.map(l => [l.who, l.text, !!l.hit]), [
    [1, 'اتفضلوا احكوا براحتكم', false], ['reported', 'كلام مؤذي لحد في المجموعة', true]]);
  for (const u of [a, x, crowd[0]]) assert.ok(!JSON.stringify(item).includes(u.id));
  await help(a, 'resolve', { id: ticket, queue: true, answer: 'لا', remove: true }, 403);
  await help(boss, 'resolve', { id: ticket, queue: true, answer: 'شكرًا، شلنا الرسالة ووقفنا الحساب.', remove: true, suspend: 24 });
  assert.ok(!(await read(a, room)).lines.some(l => l.id === bad));
  assert.equal(await say(x, room, 'هكتب تاني', undefined, 403), 'gh_paused');
  await read(x, room);
  assert.equal((await help(crowd[0], 'read', { id: ticket })).thread, undefined);

  // Keeping a held message brings it back, and reports cannot hide it again.
  const held = [];
  for (const i of queue) {
    const open = await help(boss, 'read', { id: i.id, queue: true });
    if (!open.closed && open.thread.at(-1).text === 'كلام مؤذي تاني لنفس الشخص') held.push(i.id);
  }
  assert.equal(held.length, 3);
  await help(boss, 'resolve', { id: held[0], queue: true, answer: 'الكلام ده مقبول.' });
  assert.ok((await read(a, room)).lines.some(l => l.id === second));
  await help(boss, 'resolve', { id: held[1], queue: true, answer: 'لا', remove: 'yes' }, 400);

  // A whole group can be reported from outside, and stopped.
  const outsider = await f.member('rep_out'), whole = randomUUID();
  await api(outsider, 'report', { room: room.id, id: whole, reason: 'spam' });
  assert.match((await help(boss, 'read', { id: whole, queue: true })).thread[0].text, /ناس بتشتغل من البيت/);
  await help(boss, 'resolve', { id: whole, queue: true, answer: 'وقفنا المجموعة.', remove: true });
  assert.equal((await api(outsider, 'join', { room: room.id }, 403)).error, 'gh_room_stopped');
  assert.equal(await say(a, room, 'لسه هنا؟', undefined, 403), 'gh_room_stopped');
  assert.equal((await read(a, room)).group.stopped, true);
  assert.ok(!(await api(outsider, 'find')).found.length);
  const view = await panel(boss);
  assert.deepEqual(view.groups.items.map(g => [g.id, g.stopped]), [[room.id, true]]);
  await panel(a, 'group', { group: room.id, stopped: false }, 403);
  const opened = await panel(boss, 'group', { group: room.id, stopped: false });
  assert.equal(opened.log[0].what, 'groupOpen');
  assert.equal(opened.log[0].name, room.name);
  await say(a, room, 'رجعنا نتكلم');
  await counted(f);
});

test('The site owner reads a whole group without joining, and nobody else can', async t => {
  const f = await fixture(t);
  const boss = await f.member('all_boss'), helper = await f.member('all_mod');
  f.admin(boss.id, helper.id);
  const a = await f.member('all_a'), b = await f.member('all_b'), c = await f.member('all_c');
  const room = await group(a);
  for (const u of [b, c]) await api(u, 'join', { room: room.id });
  const ids = [];
  for (let i = 0; i < 95; i++) {
    if (i % 20 === 0) skip(601000);
    ids.push(await say([a, b, c][i % 3], room, `سطر رقم ${i} من الكلام`));
  }
  const watch = (u, more = {}, status) => api(u, 'watch', { room: room.id, ...more }, status);
  // Members, the group's own owner and moderators do not get this page.
  for (const u of [a, b, helper]) await watch(u, {}, 403);
  await watch(boss, { room: randomUUID() }, 404);
  await watch(boss, { before: -1 }, 400);

  // A block is between two people. It never hides a group from the owner.
  await a.submit({ op: 'block', member: boss.id, enabled: true });
  let page = await watch(boss), seen = page.lines;
  assert.equal(page.total, 95);
  assert.equal(page.after, null);
  while (page.before !== null) seen = [...(page = await watch(boss, { before: page.before })).lines, ...seen];
  assert.deepEqual(seen.map(l => l.id), ids);
  assert.ok(seen.every(l => page.faces.length && l.body));

  // Reading leaves no trace inside the group.
  const people = await api(a, 'people', { room: room.id });
  assert.ok(!JSON.stringify(people).includes(boss.id));
  assert.equal((await api(a, 'card', { room: room.id })).group.people, 3);

  // From a report the page opens around those words, and goes both ways.
  const ticket = randomUUID();
  await api(b, 'report', { room: room.id, id: ticket, line: ids[30], reason: 'abuse' });
  const item = await help(boss, 'read', { id: ticket, queue: true });
  assert.deepEqual(item.whole, { room: room.id, line: ids[30] });
  assert.ok(!item.thread.some(l => l.who === 'reporter'), 'the reporter is not singled out');
  assert.equal((await help(helper, 'read', { id: ticket, queue: true })).whole, undefined);
  assert.equal((await help(b, 'read', { id: ticket })).whole, undefined);
  let around = await watch(boss, { line: ids[30] }), all = around.lines;
  assert.ok(around.lines.find(l => l.id === ids[30]).reported);
  let { before, after } = around;
  while (after !== null) { const next = await watch(boss, { after }); all = [...all, ...next.lines]; after = next.after; }
  while (before !== null) { const next = await watch(boss, { before }); all = [...next.lines, ...all]; before = next.before; }
  assert.deepEqual(all.map(l => l.id), ids);

  // Words that reports have hidden stay readable here, and can be removed.
  await f.db.prepare('UPDATE g87_lines SET moderated=1 WHERE id=?').bind(ids[30]).run();
  assert.equal((await watch(boss, { line: ids[30] })).lines.find(l => l.id === ids[30]).hidden, true);
  await api(boss, 'remove', { room: room.id, id: ids[30] }, 404);
  await api(helper, 'remove', { room: room.id, id: ids[30], watch: true }, 403);
  await api(boss, 'remove', { room: room.id, id: ids[30], watch: true });
  // The reported words are gone, so the page opens on the latest ones.
  const latest = await watch(boss, { line: ids[30] });
  assert.equal(latest.lines.at(-1).id, ids[94]);
  assert.equal(latest.total, 94);
  await help(boss, 'resolve', { id: ticket, queue: true, answer: 'شكرًا، اتشالت.', remove: true });
  assert.equal((await help(boss, 'read', { id: ticket, queue: true })).whole, undefined);
  await counted(f);
});

test('A block separates two people in a group, and an owner’s block ends a membership', async t => {
  const f = await fixture(t);
  const a = await f.member('wall_a'), b = await f.member('wall_b'), c = await f.member('wall_c');
  const room = await group(a);
  for (const u of [b, c]) await api(u, 'join', { room: room.id });
  const mine = await say(b, room, 'كلام من العضو التاني'), quote = await say(a, room, 'ردّ على الكلام ده', mine);
  await c.block(b);
  const page = await read(c, room);
  assert.ok(!page.lines.some(l => l.id === mine));
  assert.deepEqual(page.lines.find(l => l.id === quote).reply, { id: mine });
  assert.ok(!page.faces.some(p => p.id === b.id));
  assert.ok(!(await api(b, 'people', { room: room.id })).people.some(p => p.id === c.id));
  assert.ok((await read(a, room)).lines.some(l => l.id === mine));
  await a.block(b);
  await read(b, room, {}, 404);
  assert.ok(!(await api(b, 'find')).found.length);
  assert.equal((await api(a, 'card', { room: room.id })).group.people, 2);
  // The blocked member's own groups close to the one who blocked them too.
  const theirs = await group(b);
  await api(a, 'join', { room: theirs.id }, 404);
  await counted(f);
});

test('The badge travels beside the feed and costs a quiet tab nothing', async t => {
  const f = await fixture(t);
  const headers = {}, b = f.client(headers);
  const { credentials } = require('./live_worker_fixture.cjs');
  const a = await f.member('badge_a');
  await b.account('register', credentials('badge_b'));
  await b.join(3);
  const room = await group(a);
  await api(b, 'join', { room: room.id });
  const look = async () => { const d = await b.board(); if (!d.same) headers['X-Ghareeb-Tide'] = d.tide; return d; };
  await look();
  assert.deepEqual(await look(), { signedIn: true, same: true });
  await say(a, room, 'رسالة جديدة في المجموعة');
  assert.deepEqual(await look(), { signedIn: true, same: true, rooms: { fresh: 1, asked: 0 } });
  assert.equal((await api(b, 'home')).mine[0].fresh, true);
  await read(b, room);
  assert.deepEqual(await look(), { signedIn: true, same: true });
  // A quiet group stays quiet.
  assert.equal((await api(b, 'quiet', { room: room.id, enabled: true })).group.muted, true);
  await say(a, room, 'ورسالة كمان');
  assert.deepEqual(await look(), { signedIn: true, same: true });
  await counted(f);
});

test('Leaving, closing an account and a backup all keep groups whole', async t => {
  const f = await fixture(t);
  const boss = await f.member('keep_boss');
  f.admin(boss.id);
  const { credentials } = require('./live_worker_fixture.cjs');
  const login = credentials('keep_a'), a = f.client();
  await a.account('register', login);
  await a.join(1);
  const b = await f.member('keep_b'), c = await f.member('keep_c');
  const room = await group(a), alone = await group(a, { name: 'لوحدي هنا' });
  for (const u of [b, c]) await api(u, 'join', { room: room.id });
  const said = await say(a, room, 'كلام هيتمسح مع الحساب');
  await say(b, room, 'وكلام هيفضل');
  const { file } = await a.submit({ op: 'safety67', choice: 'mine86' });
  assert.equal(file.open_groups.length, 2);
  assert.equal(file.group_messages[0].body, 'كلام هيتمسح مع الحساب');

  const page = await boss.raw({ op: 'safety67', choice: 'backup86', action: 'page', table: 'g87_lines', after: 0 });
  assert.equal(page.rows.length, 2);
  assert.ok(page.tables.indexOf('g87_groups') < page.tables.indexOf('g87_people'));

  await api(c, 'leave', { room: room.id, wipe: true });
  assert.equal((await api(b, 'card', { room: room.id })).group.people, 2);
  await a.account('closeAccount', login);
  await counted(f);
  const left = await read(b, room);
  assert.equal(left.group.role, 'owner');
  assert.equal(left.group.people, 1);
  assert.ok(!left.lines.some(l => l.id === said));
  assert.equal(left.lines.length, 1);
  await api(b, 'card', { room: alone.id }, 404);
  await api(b, 'leave', { room: room.id });
  await api(b, 'card', { room: room.id }, 404);
  await counted(f);
});

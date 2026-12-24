// Members design their ghost from drawn parts. The alias stays, and a look
// settles for a week once the first hour of trying things out is over.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { fixture } = require('./live_worker_fixture.cjs');
const look = (figure, sky, scene, item) => figure + 8 * (sky + 13 * (scene + 6 * item));
const wear = (u, avatar, status) => u.submit({ op: 'avatar69', avatar }, status);
function skip(ms) { let now = Date.now() + ms; Date.now.mock.mockImplementation(() => now++); }

test('A look changes the drawing for everyone and never the alias', async t => {
  const f = await fixture(t);
  const a = await f.member('look_a', 6), b = await f.member('look_b');
  await a.publish('موقف عشان الناس التانية تشوف شخصيتي');
  const name = (await a.board()).me.name;
  const mine = look(3, 12, 5, 7);
  await wear(a, mine);
  const seen = (await b.board()).members.find(m => m.id === a.id);
  assert.equal(seen.avatar, mine);
  assert.equal(seen.avatar % 8, 3);
  assert.equal(seen.alias_avatar, 6);
  assert.equal(seen.name, name);
  assert.deepEqual((await b.board()).look86, undefined);
  for (const bad of [-1, 1.5, '5', null, look(0, 0, 0, 8), 1e9]) await wear(a, bad, 400);
  // Words, colours or files have no way in.
  await a.submit({ op: 'avatar69', avatar: mine, text: 'اسمي الحقيقي', image: 'x' });
  assert.ok(!JSON.stringify(await b.board()).includes('اسمي الحقيقي'));
});

test('The first hour is free, then the look settles for a week', async t => {
  const f = await fixture(t);
  const a = await f.member('settle_a');
  await wear(a, look(1, 2, 0, 0));
  const { until } = (await a.board()).look86;
  await wear(a, look(1, 3, 0, 0));
  // Trying more looks does not stretch the hour.
  assert.equal((await a.board()).look86.until, until);
  skip(3600000);
  await wear(a, look(1, 3, 0, 0));
  assert.equal(await wear(a, look(1, 4, 0, 0), 429).then(r => r.error), 'gh_look');
  const { next } = (await a.board()).look86;
  assert.ok(Date.parse(next) > Date.now() + 6.9 * 86400000);
  await f.db.prepare(`UPDATE g72_items SET data=json_set(data,'$.since',json_extract(data,'$.since')-604800000)
    WHERE kind='dailyAvatar'`).run();
  skip(11 * 60000);
  assert.deepEqual((await a.board()).look86, undefined);
  await wear(a, look(1, 4, 0, 0));
  assert.equal((await a.board()).me.avatar, look(1, 4, 0, 0));
});

test('A drawing chosen before this rule may change now', async t => {
  const f = await fixture(t);
  const a = await f.member('old_a');
  await wear(a, 4);
  await f.db.prepare(`UPDATE g72_items SET data='{"avatar":4}' WHERE kind='dailyAvatar'`).run();
  assert.equal((await a.board()).me.avatar, 4);
  assert.deepEqual((await a.board()).look86, undefined);
  await wear(a, look(2, 1, 1, 1));
  await wear(a, look(2, 1, 1, 2));
});

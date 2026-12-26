// From ghareeb/ with Node 24: node --test tool/load75.cjs
// Two authenticated local clients, a growing synthetic dataset, no network.
// SQLite here is synchronous and requests share one process. These are
// observed wall times, NOT simultaneous user counts, D1 throughput or SLAs.
'use strict';
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { performance } = require('node:perf_hooks');
const { DatabaseSync } = require('node:sqlite');
const { mkdtempSync, rmSync } = require('node:fs');
const { tmpdir } = require('node:os');
const { join } = require('node:path');
const { createHash } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const stages = [50, 100, 500, 1000, 5000];
const rounds = 3;
const ms = n => Math.round(n * 10) / 10;

// Seed directly, outside timed sections. Two full accounts come from the
// browser/Worker fixture. The others are inert profiles without sessions.
async function grow(db, current, total) {
  const epoch = Date.now() - 86400000;
  const seed = 'SELECT * FROM local75 WHERE n > ?';
  const exec = text => db.prepare(text).bind(current);
  const rows = await db.batch([
    db.prepare(`WITH RECURSIVE seq(n) AS (
      SELECT ? UNION ALL SELECT n+1 FROM seq WHERE n < ?
    ) INSERT INTO local75 SELECT n,printf('00000000-0000-4000-8000-%012x',n),
      printf('10000000-0000-4000-8000-%012x',n),
      printf('20000000-0000-4000-8000-%012x',n),
      printf('30000000-0000-4000-8000-%012x',n), ? + n*10 FROM seq`)
      .bind(current+1, total, epoch),
    exec(`INSERT INTO g47_members(id,account_key,avatar,tag,created_at)
      SELECT m,'seed/'||n,n%3,n,ts FROM (${seed})`),
    exec(`INSERT INTO g47_entries(id,author_id,topic,kind,body,created_at)
      SELECT p,m,'life','story','سمعت وجهة نظر زميلي وراجعنا القرار مع بعض.',ts+1 FROM (${seed})`),
    exec(`INSERT INTO g47_entries(id,author_id,topic,kind,body,parent_id,created_at)
      SELECT a.r,b.m,'life','reply','إيه اللي غيّر رأيك بعد الحوار؟',a.p,a.ts+2
      FROM (${seed}) a JOIN local75 b ON b.n=CASE WHEN a.n=3 THEN 4 ELSE a.n-1 END`),
    exec(`INSERT INTO g47_follows(id,actor,target,created_at)
      SELECT a.f,a.m,b.m,a.ts+3 FROM (${seed}) a
      JOIN local75 b ON b.n=CASE WHEN a.n=3 THEN 4 ELSE a.n-1 END`),
  ]);
  assert.ok(rows.every(row => row.meta.changes === total-current));
}

async function seen(db, clients) {
  return Promise.all(clients.map(c => db.prepare(
    'SELECT COALESCE(seen_at,0) FROM g47_members WHERE id=?'
  ).bind(c.id).first('COALESCE(seen_at,0)')));
}

async function timed(action) {
  const start = performance.now();
  await action();
  return performance.now()-start;
}

async function measure(db, clients, members, t) {
  const feed = [], writes = [], discovery = [];
  const view = '?history92='+encodeURIComponent(JSON.stringify([{key:'discover'}]));
  const size = await db.prepare(`SELECT (SELECT count(*) FROM g47_members) members,
    (SELECT count(*) FROM g47_entries) entries,(SELECT count(*) FROM g47_follows) follows`).first();
  assert.deepEqual(size, { members, entries: members*2-4, follows: members });
  for (let n=0; n<rounds; n++) {
    const before = await seen(db, clients);
    feed.push(await timed(() => Promise.all(clients.map(async c => {
      const board = await c.board();
      assert.equal(board.signedIn,true);
      assert.equal(board.me.id,c.id);
      assert.ok(board.posts.some(post => post.kind === 'story'));
      assert.ok(board.posts.some(post => post.kind === 'reply'));
    }))));
    discovery.push(await timed(() => Promise.all(clients.map(async c => {
      const snapshot = await c.board(view);
      const page = snapshot.history92.discover.voices;
      const authors = new Set(snapshot.posts.filter(p=>page.ids.includes(p.id)).map(p=>p.author_id));
      assert.equal(authors.size, 12);
      assert.ok(page.next);
    }))));
    writes.push(await timed(() => Promise.all(clients.map(c => c.submit({op:'seen'})))));
    const after = await seen(db, clients);
    assert.ok(after.every((value,i) => value > before[i]));
  }
  const stats = samples => {
    const ordered = [...samples].sort((a,b) => a-b);
    return { median: ms(ordered[1]), max: ms(ordered.at(-1)) };
  };
  t.diagnostic(JSON.stringify({...size, clients:clients.length, rounds,
    feedBatchMs:stats(feed), discoverBatchMs:stats(discovery), seenBatchMs:stats(writes)}));
}

// Verify every table including the synthetic auth/session records. The digests
// stay in memory, not in the benchmark output. Never read a supplied DB path.
async function inventory(all) {
  assert.deepEqual(await all('PRAGMA foreign_key_check'), []);
  assert.deepEqual(await all('PRAGMA integrity_check'), [{integrity_check:'ok'}]);
  const tables = await all("SELECT name FROM sqlite_schema WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name");
  const result = {};
  for (const {name} of tables) {
    assert.match(name, /^[a-zA-Z0-9_]+$/);
    const rows = await all('SELECT * FROM "'+name+'" ORDER BY rowid');
    result[name] = [rows.length, createHash('sha256').update(JSON.stringify(rows)).digest('hex')];
  }
  return result;
}

async function drill(db,t) {
  const directory = mkdtempSync(join(tmpdir(),'ghareeb-load75-'));
  const copy = join(directory,'copy.db'), restored = join(directory,'restored.db');
  try {
    const baseline = await inventory(async query => (await db.prepare(query).all()).results);
    const save = await timed(() => db.prepare('VACUUM INTO ?').bind(copy).run());
    // Restore to a separate file, then reopen independently of the backup.
    const restore = await timed(async () => {
      const snapshot = new DatabaseSync(copy,{readOnly:true});
      try { snapshot.prepare('VACUUM INTO ?').run(restored); }
      finally { snapshot.close(); }
    });
    const recovered = new DatabaseSync(restored,{readOnly:true});
    try {
      const checked = await inventory(async query => recovered.prepare(query).all().map(r=>({...r})));
      assert.deepEqual(checked,baseline);
      assert.equal(checked.g47_members[0],stages.at(-1));
      assert.equal(checked.g48_sessions[0],2);
      t.diagnostic(JSON.stringify({backupMs:ms(save),restoreMs:ms(restore),
        tablesMatched:Object.keys(checked).length,integrity:'ok',foreignKeyViolations:0}));
    } finally { recovered.close(); }
  } finally { rmSync(directory,{recursive:true,force:true}); }
}

test('Local Worker with two authorised sessions and synthetic profiles, then SQLite restore', async t => {
  let external = 0;
  t.mock.method(globalThis,'fetch',async () => {
    external++;
    throw new Error('External requests disabled during local test');
  });
  const {db,member} = await fixture(t);
  const clients = [await member('load_a'), await member('load_b')];
  await clients[0].follow(clients[1]);
  await clients[1].follow(clients[0]);
  await db.prepare('CREATE TEMP TABLE local75(n INTEGER PRIMARY KEY,m TEXT,p TEXT,r TEXT,f TEXT,ts INTEGER)').run();
  let current = clients.length;
  for (const count of stages) {
    await grow(db,current,count);
    await measure(db,clients,count,t);
    current=count;
  }
  await drill(db,t);
  assert.equal(external,0);
});

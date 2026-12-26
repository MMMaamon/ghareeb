// What a public launch needs behind the scenes: knowing when something broke,
// how much of the database a day uses, a copy the owner keeps elsewhere, and
// stopping an account after a private report.

// Counters live in g72_versions under a zero-padded hour or day, so a plain
// range finds the recent ones. They never name a member, an address or a post.
const faultHour86 = 3600000, faultKeep86 = 14 * 24;
const readsPlan86 = 5000000, readsWarn86 = .7;

/** Error text is written for programmers, but may still quote a value. */
function plainFault86(error) {
  const text = `${error?.name ?? 'Error'}: ${error?.message ?? error}`;
  return text.replace(/(['"`]).*?\1/gs, '*').replace(/[0-9a-f]{8,}(?:-[0-9a-f]{4,})*/gi, '#')
    .replace(/\d{3,}/g, '#').replace(/[^\x20-\x7e]+/g, ' ').replace(/[\s/]+/g, ' ').trim().slice(0, 110);
}

const bump86 = (db, id, by) => db.prepare(`INSERT INTO g72_versions(id,version) VALUES(?1,?2)
  ON CONFLICT(id) DO UPDATE SET version=version+?2 RETURNING version`).bind(id, by).first();

// The first one in an hour also reaches the owner's subscribed device.
async function noteFault86(env, place, error, now = Date.now()) {
  try {
    const hour = Math.floor(now / faultHour86);
    const known = await env.DB.prepare(`SELECT 1 FROM g72_versions WHERE id>=? AND id<? LIMIT 1`)
      .bind(`fault86/${hour}/`, `fault86/${hour}0`).first();
    await env.DB.batch([
      env.DB.prepare(`DELETE FROM g72_versions WHERE id>='fault86/' AND id<?`).bind(`fault86/${hour - faultKeep86}/`),
      env.DB.prepare(`INSERT INTO g72_versions(id,version) VALUES(?,1)
        ON CONFLICT(id) DO UPDATE SET version=version+1`).bind(`fault86/${hour}/${place}/${plainFault86(error)}`),
    ]);
    if (!known) await tellOwner86(env, 'fault/' + hour);
  } catch (_) { /* The database itself may be what failed. */ }
}

async function tellOwner86(env, identity) {
  const owner = launchOwner75(env);
  if (!owner) return;
  await socialPulse72(env.DB, [owner], false);
  if (env.GHAREEB_WEBPUSH) await fanout73(env, 'system86', [owner], 'activity', identity, async () => true);
}

// Rows read are what a D1 plan charges for. Each request adds up its own, and
// a running total is saved now and then. A restart may lose the last few.
let owed86 = 0, saved86 = 0;
const unwrap86 = new WeakMap();

function metered86(db) {
  const count = result => { owed86 += result?.meta?.rows_read ?? 0; return result; };
  const wrap = statement => {
    const shell = {
      bind: (...values) => wrap(statement.bind(...values)),
      all: async () => count(await statement.all()),
      run: async () => count(await statement.run()),
      first: async column => {
        const row = count(await statement.all()).results[0] ?? null;
        return column === undefined ? row : row?.[column] ?? null;
      },
    };
    unwrap86.set(shell, statement);
    return shell;
  };
  return {
    prepare: sql => wrap(db.prepare(sql)),
    batch: async list => {
      const results = await db.batch(list.map(item => unwrap86.get(item) ?? item));
      results.forEach(count);
      return results;
    },
  };
}

async function settle86(env, now = Date.now()) {
  if (!owed86 || (owed86 < 20000 && now - saved86 < 60000)) return;
  const amount = owed86, day = Math.floor(now / ghDay);
  owed86 = 0;
  saved86 = now;
  try {
    const { version } = await bump86(env.DB, 'reads86/' + day, amount);
    const limit = readsPlan86 * readsWarn86;
    if (version >= limit && version - amount < limit) await tellOwner86(env, 'reads/' + day);
  } catch (_) { owed86 += amount; }
}

/** Runs one API request, and remembers what it cost and whether it broke. */
async function watched86(env, execution, place, work) {
  const scope = { ...env, DB: metered86(env.DB) };
  const response = await work(scope);
  const after = (async () => {
    if (response.fault86) await noteFault86(env, place, response.fault86);
    await settle86(env);
  })();
  if (typeof execution?.waitUntil === 'function') execution.waitUntil(after);
  else await after;
  return response;
}

/** Health for the owner's panel: the last week's faults and today's reads. */
async function health86(db, now) {
  const hour = Math.floor(now / faultHour86), day = Math.floor(now / ghDay);
  const [faults, reads, backup] = await db.batch([
    db.prepare(`SELECT id,version FROM g72_versions WHERE id>=? AND id<'fault860' ORDER BY id DESC LIMIT 400`)
      .bind(`fault86/${hour - 7 * 24}/`),
    db.prepare(`SELECT id,version FROM g72_versions WHERE id IN (?,?)`).bind('reads86/' + day, 'reads86/' + (day - 1)),
    db.prepare(`SELECT version FROM g72_versions WHERE id='backup86'`),
  ]);
  const groups = new Map();
  let today = 0;
  for (const { id, version } of faults.results) {
    const [, at, place, ...rest] = id.split('/');
    const detail = rest.join('/'), key = place + '/' + detail;
    if (hour - Number(at) < 24) today += version;
    const group = groups.get(key) ?? { place, detail, hits: 0, at: ghDate(Number(at) * faultHour86) };
    group.hits += version;
    groups.set(key, group);
  }
  const used = id => reads.results.find(r => r.id === 'reads86/' + id)?.version ?? 0;
  return { faults: { today, items: [...groups.values()].slice(0, 8) },
    reads: { today: used(day), yesterday: used(day - 1), plan: readsPlan86, high: used(day) >= readsPlan86 * readsWarn86 },
    copied: backup.results[0] ? ghDate(backup.results[0].version) : null };
}

// A member's browser can fail while the server is fine. Only the program's own
// words arrive, cleaned like the server's, a few times a day per member.
async function clientFault86(env, me, input, now) {
  if (typeof input.detail !== 'string' || input.detail.length > 600 ||
      typeof input.version !== 'string' || !/^\d{1,3}\.\d{1,3}\.\d{1,3}$/.test(input.version)) ghFail('gh_invalid');
  await gaThrottle(env.DB, await gaSecret(env), 'fault86', me.id, ghDay, 12, now);
  await noteFault86(env, 'app ' + input.version, { name: 'App', message: input.detail }, now);
  return ghReply({ ok: true });
}

// The copy holds everything needed to start again on an empty database.
// Sign-ins, limits, push subscriptions and live signals are left behind.
const backupTables86 = ['g48_accounts', 'g47_members', 'g47_entries', 'g47_follows', 'g47_blocks', 'g47_saved',
  'g47_impacts', 'g47_reports', 'g47_direct', 'g47_direct_reports', 'g48_watch', 'g72_items', 'g72_versions',
  'g72_dm_meta', 'g72_dm_prefs', 'g87_groups', 'g87_people', 'g87_lines',
  'g88_cards', 'g88_picks', 'g88_meets', 'g88_talks'];

async function backup86(env, me, input, now) {
  if (launchOwner75(env) !== me.id) ghFail('gh_forbidden', 403);
  const db = env.DB;
  if (input.action === 'saved') {
    await db.prepare(`INSERT INTO g72_versions(id,version) VALUES('backup86',?1)
      ON CONFLICT(id) DO UPDATE SET version=?1`).bind(now).run();
    return ghReply({ ok: true });
  }
  if (input.action !== 'page' || !backupTables86.includes(input.table) ||
      !Number.isSafeInteger(input.after) || input.after < 0) ghFail('gh_invalid');
  if (input.table === backupTables86[0] && input.after === 0) {
    await gaThrottle(db, await gaSecret(env), 'backup86', me.id, ghDay, 12, now);
  }
  const [rows, mark] = await db.batch([
    db.prepare(`SELECT rowid AS row86,* FROM ${input.table} WHERE rowid>? ORDER BY rowid LIMIT 400`).bind(input.after),
    db.prepare(`SELECT group_concat(id||':'||version) AS mark FROM g72_versions WHERE id IN ('write','public')`),
  ]);
  const list = rows.results;
  return ghReply({ ok: true, tables: backupTables86, mark: mark.results[0].mark,
    after: list.length === 400 ? list.at(-1).row86 : null, rows: list.map(({ row86, ...row }) => row) });
}

// Suspension after a private report. It is an ordinary case on the account, so
// every place that already honours one stops the same things: publishing,
// answering, following and private messages. Reading and support stay open.
const suspendHours86 = [24, 72, 168, 720];

function suspendCase86(db, reviewer, ticket, hours, now) {
  const until = now + hours * faultHour86, id = 'account:' + ticket;
  const data = JSON.stringify({ written: now, first: reviewer, status: 'hidden', until,
    history: [{ choice: 'suspend', by: reviewer, at: now, hours }] });
  // Only together with the decision that has just closed this very report.
  return [
    db.prepare(`INSERT INTO g72_items(kind,id,actor,target,data,created_at,updated_at)
      SELECT 'safetyCase',?1,target,target,?2,?3,?3 FROM g72_items WHERE kind='support75' AND id=?4 AND target IS NOT NULL
        AND updated_at=?3 AND json_extract(data,'$.reviewer')=?5 AND json_extract(data,'$.closed')=1
      ON CONFLICT(kind,id) DO NOTHING`).bind(id, data, now, ticket, reviewer),
    db.prepare(`INSERT INTO g72_versions(id,version) VALUES('write',1) ON CONFLICT(id) DO UPDATE SET version=version+1`),
  ];
}

const accountCase86 = r => r.kind === 'safetyCase' && r.id.startsWith('account:');

// Two reports can stop the same account. It is one account to the owner and to
// the member, stopped until the later end, and one decision to bring back.
const stops86 = c => c.rows.filter(r => accountCase86(r) && r.data.until > c.now);

/** Accounts stopped now, for the owner. Any earlier end is the owner's call. */
function suspended86(c) {
  const latest = new Map();
  for (const row of stops86(c)) {
    if (!ghUuid.test(row.target) || !c.members.has(row.target)) continue;
    if (!(latest.get(row.target)?.data.until >= row.data.until)) latest.set(row.target, row);
  }
  return [...latest.values()].sort((a, b) => b.created_at - a.created_at)
    .map(r => ({ ...c.members.get(r.target), id: r.id, until: ghDate(r.data.until), at: ghDate(r.created_at) }));
}

/** The member's own notice, next to decisions about their posts. */
function ownSuspension86(c) {
  return stops86(c).filter(r => r.target === c.me).sort((a, b) => b.data.until - a.data.until).slice(0, 1)
    .map(r => ({ post: 'account', reason: 'private', reply: false, status: 'hidden', mine: false,
      date: ghDate(r.created_at), until: ghDate(r.data.until) }));
}

function lift86(c, id) {
  const chosen = stops86(c).find(r => r.id === id);
  if (!chosen) ghFail('gh_missing', 404);
  for (const row of stops86(c).filter(r => r.target === chosen.target)) {
    c.save({ ...row, data: { ...row.data, status: 'restored', until: 0,
      history: [...row.data.history, { choice: 'lift', by: c.me, at: c.now }] } });
  }
}

// Everything public the member wrote, and their choices, in one readable file.
// Private messages are sealed, and belong to two people. The file says so.
async function mine86(env, me, now) {
  const db = env.DB;
  await gaThrottle(db, await gaSecret(env), 'mine86', me.id, ghDay, 10, now);
  const [entries, items, follows, blocks, saved, impacts, direct, groups, said, picks, replies, hellos] = (await db.batch([
    db.prepare(`SELECT id,topic,kind,body,intent,parent_id,reply_to,created_at FROM g47_entries
      WHERE author_id=? AND body IS NOT NULL ORDER BY created_at`).bind(me.id),
    db.prepare(`SELECT kind,scope,data,created_at FROM g72_items WHERE actor=? AND kind IN ('roundQuestion','roundAnswer',
      'roundComment','roundBallot','dailyNote','dailyPrefs','dailyAvatar','safetyPrefs','extraLater','favorite93') ORDER BY created_at`).bind(me.id),
    db.prepare('SELECT target,created_at FROM g47_follows WHERE actor=? ORDER BY created_at').bind(me.id),
    db.prepare('SELECT target FROM g47_blocks WHERE actor=?').bind(me.id),
    db.prepare('SELECT post,created_at FROM g47_saved WHERE actor=? ORDER BY created_at').bind(me.id),
    db.prepare('SELECT post,kind,created_at FROM g47_impacts WHERE actor=? ORDER BY created_at').bind(me.id),
    db.prepare('SELECT COUNT(CASE WHEN sender=?1 THEN 1 END) AS sent, COUNT(CASE WHEN recipient=?1 THEN 1 END) AS received FROM g47_direct WHERE (sender=?1 OR recipient=?1) AND body IS NOT NULL').bind(me.id),
    db.prepare(`SELECT g.name,g.about,p.role,p.joined_at AS created_at FROM g87_people p JOIN g87_groups g ON g.id=p.room
      WHERE p.member=? AND p.role<>'out' ORDER BY p.joined_at`).bind(me.id),
    db.prepare(`SELECT g.name AS "group",l.body,l.created_at FROM g87_lines l JOIN g87_groups g ON g.id=l.room
      WHERE l.author=? ORDER BY l.created_at`).bind(me.id),
    db.prepare('SELECT scene,vote,why,at AS created_at FROM g88_picks WHERE member=? ORDER BY at').bind(me.id),
    db.prepare('SELECT answer,answered_at AS created_at FROM g88_meets WHERE host=? AND answer IS NOT NULL ORDER BY answered_at').bind(me.id),
    db.prepare('SELECT hello,asked_at AS created_at FROM g88_meets WHERE guest=? AND hello IS NOT NULL ORDER BY asked_at').bind(me.id),
  ])).map(r => r.results.map(row => row.created_at ? { ...row, created_at: ghDate(row.created_at) } : row));
  return ghReply({ ok: true, file: { app: 'Ghareeb', made: ghDate(now), me: ghProfile(me), entries,
    choices: items.map(r => ({ ...r, data: JSON.parse(r.data) })), follows, blocks, saved, reactions: impacts,
    open_groups: groups, group_messages: said, my_card: picks, messages_to_strangers: hellos, answers_to_strangers: replies, private_messages: direct[0] } });
}

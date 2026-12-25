// Tonight's stranger. Once a day a member meets one other member from three
// situations: what would I do, what did they do, and then the truth. Each
// answer clears a third of the fog around the other person, right or wrong,
// because the point is to learn and not to win. The guesses only break the ice:
// at the end the visitor may write one first message, and an answer to it opens
// a private conversation between the two. Research keeps finding the same
// thing: imagining someone's mind rarely helps, and asking them does.
//
// Nobody is met without having opened their card, and a card holds only the
// answers its owner put there. Both sides see the same rounds afterwards. The
// page never receives an answer before the guess that reveals it.
const meetRounds88 = 3, meetPicks88 = 24, meetWhy88 = 140, meetReply88 = 400, meetPage88 = 30;
const isScene88 = id => typeof id === 'string' && Object.hasOwn(questions86, id);
const isVote88 = value => Number.isInteger(value) && value >= 0 && value < 3;

const meetWalls88 = (guest, host) => `NOT EXISTS(SELECT 1 FROM g47_blocks b
  WHERE (b.actor=${guest} AND b.target=${host}) OR (b.actor=${host} AND b.target=${guest}))`;

async function meetCard88(db, me) {
  const [card, picks] = (await db.batch([
    db.prepare('SELECT open,met FROM g88_cards WHERE member=?').bind(me),
    db.prepare('SELECT scene,vote,why FROM g88_picks WHERE member=? ORDER BY at DESC,scene').bind(me),
  ])).map(r => r.results);
  return { open: card[0]?.open === 1, met: card[0]?.met ?? 0,
    picks: picks.map(p => ({ scene: p.scene, vote: p.vote, ...(p.why ? { why: p.why } : {}) })) };
}

// The day belongs to the visitor, so a new stranger comes at their midnight.
function meetDay88(offset, now) {
  if (!Number.isSafeInteger(offset) || Math.abs(offset) > 840) ghFail('gh_invalid');
  const shift = offset * 60000;
  return Math.floor((now + shift) / ghDay) * ghDay - shift;
}

/** The meeting on the page: one still open, or the one finished today. */
async function meetNow88(db, me, day) {
  const row = await db.prepare(`SELECT * FROM g88_meets m WHERE guest=?1 AND (done_at IS NULL OR done_at>=?2 OR started_at>=?2)
    ORDER BY started_at DESC LIMIT 1`).bind(me, day).first();
  return row;
}

const meetReady88 = `FROM g88_cards c WHERE c.open=1 AND c.member<>?1
  AND NOT EXISTS(SELECT 1 FROM g88_meets m WHERE m.guest=?1 AND m.host=c.member)
  AND NOT EXISTS(SELECT 1 FROM g88_meets m WHERE m.guest=c.member AND m.host=?1 AND m.done_at IS NOT NULL)
  AND NOT EXISTS(SELECT 1 FROM g47_follows f WHERE f.actor=?1 AND f.target=c.member)
  AND ${meetWalls88('?1', 'c.member')}
  AND NOT EXISTS(SELECT 1 FROM g72_items s WHERE s.kind='safetyCase' AND s.target=c.member
    AND json_extract(s.data,'$.status') IN ('hidden','appealed','kept','held') AND json_extract(s.data,'$.until')>?2)`;

// The least met come first, so everybody who opened a card gets a visitor.
async function meetFind88(db, me, now, limit = 1) {
  return (await db.prepare(`SELECT c.member ${meetReady88} ORDER BY c.met,c.met_at,c.member LIMIT ${limit}`)
    .bind(me, now).all()).results.map(r => r.member);
}

function meetShuffle88(list) {
  const pool = [...list], random = crypto.getRandomValues(new Uint32Array(pool.length));
  for (let i = pool.length - 1; i > 0; i--) { const j = random[i] % (i + 1); [pool[i], pool[j]] = [pool[j], pool[i]]; }
  return pool;
}

async function meetStart88(env, me, input, now) {
  const db = env.DB, day = meetDay88(input.offset, now);
  const held = await meetNow88(db, me, day);
  if (held) return held;
  // A moving clock cannot collect strangers.
  const recent = await db.prepare('SELECT COUNT(*) AS n FROM g88_meets WHERE guest=? AND started_at>?').bind(me, now - ghDay).first();
  if (recent.n > 1) ghFail('gh_meet_wait', 429);
  for (const host of await meetFind88(db, me, now, 6)) {
    const { results } = await db.prepare('SELECT scene,vote,why FROM g88_picks WHERE member=?').bind(host).all();
    if (results.length < meetRounds88) continue;
    // Answers with a reason say the most about a person.
    const picks = meetShuffle88(results).sort((a, b) => !!b.why - !!a.why).slice(0, meetRounds88);
    const id = crypto.randomUUID();
    const [made] = await db.batch([
      db.prepare(`INSERT OR IGNORE INTO g88_meets(id,guest,host,scenes,truth,started_at)
        SELECT ?1,?2,?3,?4,?5,?6 WHERE NOT EXISTS(SELECT 1 FROM g88_meets WHERE guest=?2 AND (done_at IS NULL OR started_at>=?7)) RETURNING id`)
        .bind(id, me, host, JSON.stringify(picks.map(p => p.scene)), JSON.stringify(picks.map(p => p.vote)), now, day),
      db.prepare('UPDATE g88_cards SET met=met+1,met_at=?2 WHERE member=?1 AND changes()=1').bind(host, now),
    ]);
    if (made.results.length) return db.prepare('SELECT * FROM g88_meets WHERE id=?').bind(id).first();
    // Another tab started today's meeting first.
    const other = await meetNow88(db, me, day);
    if (other) return other;
  }
  ghFail('gh_meet_none', 404);
}

async function meetOpen88(db, me, id) {
  const row = await db.prepare(`SELECT * FROM g88_meets m WHERE id=?2 AND (guest=?1 OR (host=?1 AND done_at IS NOT NULL))
    AND ${meetWalls88('m.guest', 'm.host')}`).bind(me, ghId(id)).first();
  return row ?? ghFail('gh_missing', 404);
}

/** What the fog lets through so far. A drawing is never a name. */
function meetLook88(code, step) {
  const rest = Math.floor(code / figures86), sky = rest % skies86;
  return step === 0 ? {} : { sky: sky === 0 ? code % figures86 : sky - 1,
    ...(step > 1 ? { figure: code % figures86, scene: Math.floor(rest / skies86) % scenes86 } : {}) };
}

async function meetView88(db, me, row) {
  const guest = row.guest === me, other = guest ? row.host : row.guest, done = row.done_at !== null;
  const scenes = JSON.parse(row.scenes), truth = JSON.parse(row.truth);
  const mine = JSON.parse(row.mine), guess = JSON.parse(row.guess);
  const [picks, own, flags, talk] = (await db.batch([
    db.prepare('SELECT scene,vote,why FROM g88_picks WHERE member=? AND scene IN (SELECT value FROM json_each(?))').bind(row.host, row.scenes),
    db.prepare('SELECT vote FROM g88_picks WHERE member=? AND scene=?').bind(me, scenes[row.step] ?? ''),
    db.prepare(`SELECT parent FROM g72_items WHERE actor=? AND kind='support75' AND scope='meet' AND parent IN (?,?,?,?,?)`)
      .bind(me, ...[0, 1, 2, 'answer', 'hello'].map(part => row.id + ':' + part)),
    db.prepare('SELECT 1 AS open FROM g88_talks t WHERE t.a=MIN(?1,?2) AND t.b=MAX(?1,?2)').bind(row.guest, row.host),
  ])).map(r => r.results);
  const face = (await roomFaces87(db, [other])).get(other);
  const told = new Set(flags.map(r => r.parent.split(':')[1]));
  // A reason belongs to the answer it was written for, and leaves with it.
  const why = i => told.has(String(i)) ? undefined
    : picks.find(p => p.scene === scenes[i] && p.vote === truth[i])?.why ?? undefined;
  const past = scenes.slice(0, done ? scenes.length : row.step);
  return {
    id: row.id, side: guest ? 'guest' : 'host', step: row.step, of: scenes.length, at: ghDate(row.done_at ?? row.started_at),
    rounds: past.map((scene, i) => ({ scene, truth: truth[i], mine: mine[i], guess: guess[i], ...(why(i) ? { why: why(i) } : {}) })),
    ...(done ? { done: true, person: face } : { scene: scenes[row.step], look: meetLook88(face.avatar, row.step),
      ...(own[0] ? { own: own[0].vote } : {}) }),
    hits: past.filter((_, i) => guess[i] === truth[i]).length, same: past.filter((_, i) => mine[i] === truth[i]).length,
    // What was reported stays away, and is not waited for again.
    ...(row.asked_at && (row.hello !== null || row.answered_at) ? { hello: { at: ghDate(row.asked_at),
      ...(told.has('hello') || row.hello === null ? { away: true } : { body: row.hello }),
      ...(row.answered_at ? { answered: ghDate(row.answered_at),
        ...(told.has('answer') || row.answer === null ? { gone: true } : { answer: row.answer }) } : {}),
      ...(!guest && row.passed ? { passed: true } : {}) } } : {}),
    ...(talk.length ? { talk: true } : {}),
  };
}

async function meetPlay88(env, me, input, now) {
  const db = env.DB, row = await meetOpen88(db, me, input.meet);
  if (row.guest !== me) ghFail('gh_missing', 404);
  const { round, mine, guess } = input;
  if (!Number.isInteger(round) || !isVote88(mine) || !isVote88(guess)) ghFail('gh_invalid');
  const saved = JSON.parse(row.guess);
  // The answer to a repeated request is the one already given.
  if (round < row.step) return saved[round] === guess ? row : ghFail('gh_invalid', 409);
  if (round !== row.step || row.done_at !== null) ghFail('gh_invalid', 409);
  const last = round + 1 === JSON.parse(row.scenes).length, scene = JSON.parse(row.scenes)[round];
  const [moved] = await db.batch([
    db.prepare(`UPDATE g88_meets SET step=step+1,mine=json_insert(mine,'$[#]',?3),guess=json_insert(guess,'$[#]',?4),
      done_at=CASE WHEN ?5 THEN ?6 END WHERE id=?1 AND step=?2 RETURNING *`).bind(row.id, round, mine, guess, last ? 1 : 0, now),
    // The visitor's own answer joins their card. It stays closed until they
    // open it, and a changed mind takes the old reason away with it.
    db.prepare(`INSERT INTO g88_picks(member,scene,vote,at) SELECT ?1,?2,?3,?4
      WHERE changes()=1 AND (SELECT COUNT(*) FROM g88_picks WHERE member=?1 AND scene<>?2)<${meetPicks88}
      ON CONFLICT(member,scene) DO UPDATE SET why=CASE WHEN vote=excluded.vote THEN why END,vote=excluded.vote`)
      .bind(me, scene, mine, now),
  ]);
  if (!moved.results.length) return db.prepare('SELECT * FROM g88_meets WHERE id=?').bind(row.id).first();
  if (last) await socialPulse72(db, [row.host], false);
  return moved.results[0];
}

// One first message, in the visitor's own words. It can be changed or taken
// back until it is answered, and there is never a second one.
async function meetHello90(env, me, input, now) {
  const db = env.DB, row = await meetOpen88(db, me, input.meet);
  if (row.guest !== me || row.done_at === null) ghFail('gh_missing', 404);
  if (row.answered_at) ghFail('gh_meet_answered', 409);
  const body = input.body === null ? null : ghText(input.body, meetReply88);
  if (body !== null) {
    if (defenseDirected73(body)) ghFail('gh_abuse');
    await roomVoice87(env, me, now);
  }
  const saved = await db.prepare(`UPDATE g88_meets SET hello=?2,asked_at=COALESCE(asked_at,?3),seen_host=CASE WHEN passed THEN seen_host ELSE 0 END
    WHERE id=?1 AND answered_at IS NULL RETURNING *`).bind(row.id, body, body === null ? null : now).first();
  if (!saved) ghFail('gh_meet_answered', 409);
  await socialPulse72(db, [row.host], false);
  // Rewriting a message does not ring twice.
  if (body !== null && !row.asked_at) await roomTell87(env, me, [row.host], 'ask88/' + row.id);
  return saved;
}

// Answering is what opens the conversation. Nothing private is possible
// between two strangers before the second of them has said yes this way.
async function meetReplyTo88(env, me, input, now) {
  const db = env.DB, row = await meetOpen88(db, me, input.meet);
  if (row.host !== me || !row.asked_at) ghFail('gh_missing', 404);
  if (input.body === null) {
    // Words can always be taken back. The conversation has its own way out.
    if (!row.answered_at) ghFail('gh_missing', 404);
    const taken = await db.prepare('UPDATE g88_meets SET answer=NULL,seen_guest=1 WHERE id=? RETURNING *').bind(row.id).first();
    await socialPulse72(db, [row.guest], false);
    return taken;
  }
  const body = ghText(input.body, meetReply88);
  if (row.answered_at) return row.answer === body ? row : ghFail('gh_meet_answered', 409);
  if (row.hello === null) ghFail('gh_missing', 404);
  if (defenseDirected73(body)) ghFail('gh_abuse');
  await roomVoice87(env, me, now);
  const [saved] = await db.batch([
    db.prepare(`UPDATE g88_meets SET answer=?2,answered_at=?3,seen_guest=0,seen_host=1,passed=0
      WHERE id=?1 AND answered_at IS NULL AND hello IS NOT NULL RETURNING *`).bind(row.id, body, now),
    db.prepare(`INSERT OR IGNORE INTO g88_talks(a,b,channel,meet,at)
      SELECT MIN(guest,host),MAX(guest,host),id||':'||id,id,?2 FROM g88_meets WHERE id=?1 AND answered_at=?2`).bind(row.id, now),
  ]);
  if (!saved.results.length) ghFail('gh_missing', 404);
  await socialPulse72(db, [row.guest, me], false);
  await roomTell87(env, me, [row.guest], 'told88/' + row.id);
  return saved.results[0];
}

/** Not now. The other side is never told. */
async function meetPass90(db, me, input) {
  const row = await meetOpen88(db, me, input.meet);
  if (row.host !== me || row.hello === null || row.answered_at) ghFail('gh_missing', 404);
  return db.prepare('UPDATE g88_meets SET passed=1,seen_host=1 WHERE id=? RETURNING *').bind(row.id).first();
}

const meetLeave90 = (db, me, other) => db.prepare('DELETE FROM g88_talks WHERE a=MIN(?1,?2) AND b=MAX(?1,?2)').bind(me, other);

/** The two messages a conversation between strangers grew from. */
async function meetOpening90(db, me, other) {
  const row = await db.prepare(`SELECT s.* FROM g88_talks t JOIN g88_meets s ON s.id=t.meet
    WHERE t.a=MIN(?1,?2) AND t.b=MAX(?1,?2)`).bind(me, other).first();
  if (!row) return null;
  const { hello, side } = await meetView88(db, me, row), guest = side === 'guest';
  return { meet: row.id, ...(guest && !row.seen_guest ? { fresh: true } : {}), lines: [
    ...(hello?.body ? [{ part: 'hello', mine: guest, body: hello.body, at: hello.at }] : []),
    ...(hello?.answer ? [{ part: 'answer', mine: !guest, body: hello.answer, at: hello.answered }] : []),
  ] };
}

/** People met, or people who came to meet me. The latest first. */
async function meetList88(db, me, input) {
  const { who, before } = input;
  if (!['met', 'came'].includes(who) || before !== undefined && (!Number.isSafeInteger(before) || before < 0)) ghFail('gh_invalid');
  const [self, other] = who === 'met' ? ['guest', 'host'] : ['host', 'guest'];
  const { results } = await db.prepare(`SELECT * FROM g88_meets m WHERE ${self}=?1 AND done_at<?2
    AND ${meetWalls88('m.guest', 'm.host')} ORDER BY done_at DESC LIMIT ${meetPage88 + 1}`).bind(me, before ?? 999999999999999).all();
  const page = results.slice(0, meetPage88), faces = await roomFaces87(db, page.map(r => r[other]));
  if (who === 'came' && page.some(r => !r.seen_host)) {
    await db.prepare(`UPDATE g88_meets SET seen_host=1 WHERE host=? AND done_at IS NOT NULL AND seen_host=0`).bind(me).run();
  }
  const tally = (a, b) => JSON.parse(a).filter((v, i) => v === JSON.parse(b)[i]).length;
  return { next: results.length > meetPage88 ? page.at(-1).done_at : null, people: page.map(r => ({
    id: r.id, person: faces.get(r[other]), at: ghDate(r.done_at), of: JSON.parse(r.scenes).length,
    hits: tally(r.guess, r.truth), same: tally(r.mine, r.truth),
    ...(who === 'met' ? r.answered_at && !r.seen_guest ? { fresh: true } : {} : r.seen_host ? {} : { fresh: true }),
    ...(r.answered_at ? { answered: true } : r.hello !== null ? { asked: true, ...(who === 'came' && r.passed ? { passed: true } : {}) } : {}) })) };
}

async function meetPick88(env, me, input, now) {
  const db = env.DB, { scene, vote } = input;
  if (!isScene88(scene)) ghFail('gh_invalid');
  if (vote === null) {
    // A card with too little on it closes by itself.
    await db.batch([
      db.prepare('DELETE FROM g88_picks WHERE member=? AND scene=?').bind(me, scene),
      db.prepare(`UPDATE g88_cards SET open=0 WHERE member=?1 AND (SELECT COUNT(*) FROM g88_picks WHERE member=?1)<${meetRounds88}`).bind(me),
    ]);
    return;
  }
  if (!isVote88(vote)) ghFail('gh_invalid');
  // Saying nothing about a reason leaves the one already written for the same
  // answer. Only null or empty words take it away.
  const kept = input.why === undefined ? 1 : 0;
  const why = input.why == null || input.why === '' ? null : ghText(input.why, meetWhy88);
  if (why) {
    if (/[\r\n]/.test(why)) ghFail('gh_invalid');
    if (defenseDirected73(why)) ghFail('gh_abuse');
    await roomVoice87(env, me, now);
  }
  const saved = await db.prepare(`INSERT INTO g88_picks(member,scene,vote,why,at) SELECT ?1,?2,?3,?4,?5
    WHERE (SELECT COUNT(*) FROM g88_picks WHERE member=?1 AND scene<>?2)<${meetPicks88}
    ON CONFLICT(member,scene) DO UPDATE SET vote=excluded.vote,
      why=CASE WHEN ?6=1 AND vote=excluded.vote THEN why ELSE excluded.why END RETURNING scene`)
    .bind(me, scene, vote, why, now, kept).first();
  if (!saved) ghFail('gh_meet_full', 409);
}

// Answers given in "If you were me" before there was a card. They were quiet
// choices, so only their owner is offered them, and nothing moves by itself.
async function meetEarlier89(db, me) {
  const [old, picks] = (await db.batch([
    db.prepare(`SELECT scope AS scene,COALESCE(json_extract(data,'$.second71.vote'),json_extract(data,'$.vote')) AS vote
      FROM g72_items WHERE actor=? AND kind IN ('roundAnswer','roundBallot') ORDER BY created_at DESC`).bind(me),
    db.prepare('SELECT scene FROM g88_picks WHERE member=?').bind(me),
  ])).map(r => r.results);
  const used = new Set(picks.map(p => p.scene));
  return old.filter(p => isScene88(p.scene) && isVote88(p.vote) && !used.has(p.scene)).slice(0, meetPicks88 - used.size);
}

async function meetBring89(db, me, now) {
  const found = await meetEarlier89(db, me);
  if (!found.length) return;
  await db.prepare(`INSERT INTO g88_picks(member,scene,vote,at)
    SELECT ?1,json_extract(value,'$.scene'),json_extract(value,'$.vote'),?3 FROM json_each(?2)
    WHERE (SELECT COUNT(*) FROM g88_picks WHERE member=?1)+json_array_length(?2)<=${meetPicks88}
    ON CONFLICT(member,scene) DO NOTHING`).bind(me, JSON.stringify(found), now).run();
}

// How strangers picture a member: what they expected, beside what the member
// chose. It counts guesses about everyday choices and never rates a person,
// and it follows the card: an answer that changed or left takes its guesses
// away with it.
const mirrorMeets89 = 200;
async function meetMirror89(db, me) {
  const [picks, meets] = (await db.batch([
    db.prepare('SELECT scene,vote FROM g88_picks WHERE member=?').bind(me),
    db.prepare(`SELECT scenes,truth,mine,guess FROM g88_meets WHERE host=? AND done_at>0
      ORDER BY done_at DESC LIMIT ${mirrorMeets89}`).bind(me),
  ])).map(r => r.results);
  const seen = new Map(picks.map(p => [p.scene, { scene: p.scene, vote: p.vote, people: 0, guess: [0, 0, 0], alike: 0 }]));
  let of = 0, hits = 0;
  for (const row of meets) {
    const [scenes, truth, mine, guess] = [row.scenes, row.truth, row.mine, row.guess].map(v => JSON.parse(v));
    for (const [i, scene] of scenes.entries()) {
      of++;
      if (guess[i] === truth[i]) hits++;
      const item = seen.get(scene);
      if (item?.vote !== truth[i]) continue;
      item.people++;
      item.guess[guess[i]]++;
      if (mine[i] === truth[i]) item.alike++;
    }
  }
  return { people: meets.length, of, hits,
    scenes: [...seen.values()].filter(s => s.people).sort((a, b) => b.people - a.people || (a.scene < b.scene ? -1 : 1)) };
}

/** Whether the daily stranger is alive, for the owner. The cards know both
 *  numbers, so counting never walks through people's meetings. */
const meetPanel89 = db => db.prepare(`SELECT COALESCE(SUM(open),0) AS open,COALESCE(SUM(met),0) AS met FROM g88_cards`).first();

async function meetShow88(env, me, input, now) {
  if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
  if (!input.enabled) {
    await env.DB.prepare('UPDATE g88_cards SET open=0 WHERE member=?').bind(me).run();
    return;
  }
  await roomVoice87(env, me, now);
  const saved = await env.DB.prepare(`INSERT INTO g88_cards(member,open) SELECT ?1,1
    WHERE (SELECT COUNT(*) FROM g88_picks WHERE member=?1)>=${meetRounds88}
    ON CONFLICT(member) DO UPDATE SET open=1 RETURNING member`).bind(me).first();
  if (!saved) ghFail('gh_meet_few', 409);
}

// Three free texts can be reported: a reason on a card, a first message, and
// the answer to it. The words come from the server's own copy, and leave the reporter's page at once.
async function meetReport88(env, me, input, now) {
  const db = env.DB, ticket = ghId(input.id), { part, reason } = input;
  if (!['abuse', 'privacy', 'spam', 'minor'].includes(reason)) ghFail('gh_invalid');
  const row = await meetOpen88(db, me, input.meet), view = await meetView88(db, me, row);
  if (part !== 'hello' && part !== 'answer' && ![0, 1, 2].includes(part)) ghFail('gh_invalid');
  // Each side can only report what the other one wrote.
  if ((part === 'hello') === (row.guest === me)) ghFail('gh_missing', 404);
  const text = part === 'hello' ? view.hello?.body : part === 'answer' ? view.hello?.answer : view.rounds[part]?.why;
  if (!text) ghFail('gh_missing', 404);
  await gaThrottle(db, await gaSecret(env), 'support75', me, 3600000, 16, now);
  const at = part === 'hello' ? row.asked_at : part === 'answer' ? row.answered_at : row.done_at;
  const data = { reason, closed: 0, what: typeof part === 'number' ? 'why' : part,
    thread: [{ who: 'reported', at: ghDate(at ?? now), hit: true, text: cleanWords84(text, meetReply88) ?? '' }] };
  await db.batch([
    db.prepare(`INSERT OR IGNORE INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
      VALUES('support75',?,?,?,'meet',?,?,?,?)`).bind(ticket, me, row.guest === me ? row.host : row.guest, row.id + ':' + part, JSON.stringify(data), now, now),
    ...(part === 'hello' ? [db.prepare('UPDATE g88_meets SET passed=1,seen_host=1 WHERE id=?').bind(row.id)] : []),
  ]);
  await reviewersPulse84(env, me);
}

/** What closing such a report changes. Kept words stay where they are. */
function meetDecision88(db, row, remove) {
  if (!remove) return [];
  const [id, part] = row.parent.split(':');
  if (part === 'hello') return [db.prepare('UPDATE g88_meets SET hello=NULL WHERE id=?').bind(id)];
  return part === 'answer'
    ? [db.prepare('UPDATE g88_meets SET answer=NULL,seen_guest=1 WHERE id=? AND answer IS NOT NULL').bind(id)]
    : [db.prepare(`UPDATE g88_picks SET why=NULL WHERE member=(SELECT host FROM g88_meets WHERE id=?1)
        AND scene=(SELECT json_extract(scenes,'$['||?2||']') FROM g88_meets WHERE id=?1)`).bind(id, part)];
}

/** Two people who part ways also part from the meeting between them. */
const meetBlock88 = (db, me, other) => db.prepare(
  'DELETE FROM g88_meets WHERE (guest=?1 AND host=?2) OR (guest=?2 AND host=?1)').bind(me, other);

const meetErase88 = (db, me) => [
  db.prepare('DELETE FROM g88_talks WHERE a=?1 OR b=?1').bind(me),
  db.prepare('DELETE FROM g88_meets WHERE guest=?1 OR host=?1').bind(me),
  db.prepare('DELETE FROM g88_picks WHERE member=?').bind(me),
  db.prepare('DELETE FROM g88_cards WHERE member=?').bind(me),
];

/** Small numbers for the mark, sent beside every answer about the feed. A
 *  popular card may have hundreds of visitors its owner never looked at, so
 *  each count stops early. */
const meetSome89 = 30;
const meetCount89 = where => `(SELECT COUNT(*) FROM (SELECT 1 FROM g88_meets WHERE ${where} LIMIT ${meetSome89}))`;
const meetNews88 = (db, me) => db.prepare(`SELECT
  ${meetCount89('host=?1 AND hello IS NOT NULL AND answered_at IS NULL AND passed=0')} AS asked,
  ${meetCount89('guest=?1 AND answered_at IS NOT NULL AND seen_guest=0')} AS told,
  ${meetCount89('host=?1 AND done_at IS NOT NULL AND seen_host=0')} AS came,
  (SELECT id FROM g88_meets WHERE host=?1 AND hello IS NOT NULL AND answered_at IS NULL AND passed=0 ORDER BY asked_at DESC LIMIT 1) AS hello,
  (SELECT host FROM g88_meets WHERE guest=?1 AND answered_at IS NOT NULL AND seen_guest=0 ORDER BY answered_at DESC LIMIT 1) AS from_`).bind(me);

/** One tap leads to the latest message, or to the latest answer. */
const meetTidings90 = ({ hello, from_: by, ...counts }) => Object.values(counts).some(Boolean)
  ? { meets: { ...counts, ...(hello ? { hello } : {}), ...(by ? { by } : {}) } } : {};

async function meets88(request, env) {
  const input = await ghPayload(request);
  const actor = await ghActor(request, env);
  if (!actor) ghFail('gh_login', 401);
  if (input.viewer !== actor.id) ghFail('gh_session', 403);
  const me = actor.id, db = env.DB, now = Date.now();
  const show = async row => ({ meet: await meetView88(db, me, row) });
  let reply = {};
  switch (input.op) {
    case 'home': {
      const day = meetDay88(input.offset, now), row = await meetNow88(db, me, day);
      reply = { card: await meetCard88(db, me), next: ghDate(day + ghDay),
        ...(row ? await show(row) : { ready: (await meetFind88(db, me, now)).length > 0 }) };
      break;
    }
    case 'start': reply = await show(await meetStart88(env, me, input, now)); break;
    case 'play': reply = await show(await meetPlay88(env, me, input, now)); break;
    case 'one': {
      const row = await meetOpen88(db, me, input.meet), side = row.guest === me ? 'seen_guest' : 'seen_host';
      if (!row[side] && row.done_at !== null) await db.prepare(`UPDATE g88_meets SET ${side}=1 WHERE id=?`).bind(row.id).run();
      reply = await show(row);
      break;
    }
    case 'hello': reply = await show(await meetHello90(env, me, input, now)); break;
    case 'pass': reply = await show(await meetPass90(db, me, input)); break;
    case 'leave': {
      const other = ghId(input.member), gone = await meetLeave90(db, me, other).run();
      if (gone.meta.changes) await socialPulse72(db, [me, other], false);
      break;
    }
    case 'reply':
      reply = await show(await meetReplyTo88(env, me, input, now));
      if (input.body !== null && ghNeedsCare(input.body)) reply.care = true;
      break;
    case 'list': reply = await meetList88(db, me, input); break;
    case 'pick': await meetPick88(env, me, input, now); reply = { card: await meetCard88(db, me) }; break;
    case 'open': await meetShow88(env, me, input, now); reply = { card: await meetCard88(db, me) }; break;
    case 'report': await meetReport88(env, me, input, now); break;
    case 'mirror': reply = { mirror: await meetMirror89(db, me) }; break;
    case 'earlier': reply = { earlier: (await meetEarlier89(db, me)).length }; break;
    case 'bring': await meetBring89(db, me, now); reply = { card: await meetCard88(db, me) }; break;
    default: ghFail('gh_invalid');
  }
  return ghReply({ ok: true, ...reply });
}

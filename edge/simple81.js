// Quiet choices and temporary holds. Both keep the smallest record that
// works: a choice with no words, and a case that waits for a moderator.

// The kind sorts between 'roundAnswer' and 'roundComment', outside the two
// ranges that a feed scans. A popular question costs a count, not a row each.
const ballotKind81 = 'roundBallot';
const ballotKey81 = (scenario, member) => scenario + '/' + member;

// Only totals leave the database. Nobody can read who made a quiet choice,
// and the totals need the reader's own choice or answer first.
const ballotTotals81 = (db, me) => db.prepare(`WITH mine(id) AS MATERIALIZED (${openRounds75})
  SELECT b.scope, json_extract(b.data,'$.vote') AS vote, COUNT(*) AS n, MAX(b.actor=?1) AS mine
  FROM mine CROSS JOIN g72_items b INDEXED BY g72_scope
  WHERE b.scope=mine.id AND b.kind='${ballotKind81}' GROUP BY 1,2`).bind(me);

const ownBallot81 = (db, me, scenario) => db.prepare(`SELECT scope, json_extract(data,'$.vote') AS vote,
  1 AS n, 1 AS mine FROM g72_items WHERE kind='${ballotKind81}' AND id=?`).bind(ballotKey81(scenario, me));

function ballots81(rows) {
  const totals = new Map();
  for (const { scope, vote, n, mine } of rows ?? []) {
    let item = totals.get(scope);
    if (!item) totals.set(scope, item = { counts: [0, 0, 0, 0], mine: null });
    item.counts[vote] += n;
    if (mine) item.mine = vote;
  }
  return totals;
}

function checkBallot81(c, scenario, input, host, answered) {
  if (host === c.me) ghFail('gh_forbidden', 403);
  guard72(c, 'publish');
  if (answered || c.ballots.get(scenario)?.mine != null) ghFail('gh_answered', 409);
  return roundVote72(scenario, input.vote);
}

// Like a written answer, a choice never competes for the shared version. The
// insert checks for an earlier answer, a deleted question and blocks.
async function castBallot81(c, input) {
  const { db, me, now } = c, scenario = input.scenario;
  const question = c.rows.find(r => r.kind === 'roundQuestion' && r.id === scenario);
  const saved = await db.prepare(`INSERT INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
    SELECT '${ballotKind81}',?1,?2,NULL,?3,NULL,?4,?5,?5
    WHERE NOT EXISTS(SELECT 1 FROM g72_items WHERE kind='roundAnswer' AND actor=?2 AND scope=?3)
      AND (?6 IS NULL OR (
        EXISTS(SELECT 1 FROM g72_items WHERE kind='roundQuestion' AND id=?3 AND actor=?6)
        AND NOT EXISTS(SELECT 1 FROM g47_blocks WHERE (actor=?2 AND target=?6) OR (actor=?6 AND target=?2))))
    ON CONFLICT(kind,id) DO NOTHING RETURNING id`)
    .bind(ballotKey81(scenario, me), me, scenario, JSON.stringify({ vote: input.vote }), now, question?.actor ?? null).first();
  if (saved) return;
  if (await ownBallot81(db, me, scenario).first()) ghFail('gh_answered', 409);
  ghFail('gh_missing', 404);
}

const dropBallot81 = (db, me, scenario) =>
  db.prepare(`DELETE FROM g72_items WHERE kind='${ballotKind81}' AND id=?`).bind(ballotKey81(scenario, me));

// Written answers replace the quiet choice in the same transaction.
const replaceBallot81 = (db, me, scenario) =>
  db.prepare(`DELETE FROM g72_items WHERE kind='${ballotKind81}' AND id=?1
    AND EXISTS(SELECT 1 FROM g72_items WHERE kind='roundAnswer' AND actor=?2 AND scope=?3)`)
    .bind(ballotKey81(scenario, me), me, scenario);

const dropRound81 = (db, scenario) =>
  db.prepare(`DELETE FROM g72_items WHERE scope=? AND kind='${ballotKind81}'`).bind(scenario);

const eraseBallots81 = (db, me) => [
  db.prepare(`DELETE FROM g72_items WHERE actor=? AND kind='${ballotKind81}'`).bind(me),
  db.prepare(`DELETE FROM g72_items WHERE kind='${ballotKind81}' AND scope IN
    (SELECT id FROM g72_items WHERE actor=? AND kind='roundQuestion')`).bind(me),
];

// Three members with settled accounts can take a post out of view until a
// moderator decides. New accounts, and members whose reports are usually
// turned down, still reach the queue but do not count towards a hold. Any
// decision is final: later reports cannot hide the same post again.
const holdReports81 = 3, holdAge81 = ghDay, holdStrikes81 = 3;

function trustedReporter81(c, id) {
  const member = c.members.get(id);
  if (!member || Date.parse(member.created_at) > c.now - holdAge81) return false;
  let refused = 0, upheld = 0;
  const decided = key => {
    const status = safetyCase72(c, key)?.data.status;
    if (status === 'closed' || status === 'restored') refused++;
    if (decided72.has(status)) upheld++;
  };
  for (const r of c.reports) if (r.actor === id) decided(r.post);
  for (const r of c.rows) if (r.kind === 'roundFlag' && r.actor === id) decided('round:' + r.parent);
  return refused < holdStrikes81 || upheld >= refused;
}

async function hold81(c, key) {
  if (safetyCase72(c, key)) return false;
  const item = (await safetyReports72(c, key, true))[0];
  if (!item || !c.members.has(item.author)) return false;
  const reporters = [...item.reporters].filter(id => id !== item.author && trustedReporter81(c, id));
  if (reporters.length < (site83(c.rows, c.admins[0]).hold ?? holdReports81)) return false;
  if (!key.startsWith('round:')) {
    c.write(c.db.prepare('UPDATE g47_entries SET moderated=1 WHERE id=? AND author_id=? AND created_at=?')
      .bind(key, item.author, item.written));
  }
  c.save({ kind: 'safetyCase', id: key, actor: item.author, target: item.author,
    data: { written: item.written, first: null, status: 'held', until: 0, history: [] } });
  delete c._suppressed;
  delete c._safetyCases;
  return true;
}

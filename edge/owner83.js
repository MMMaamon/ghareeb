// The owner's panel. The owner is the first configured administrator. Members
// the owner appoints can review reports and support requests, nothing else.
//
// Figures count public records only. Reading, visits, sign-in names, private
// messages, groups and individual quiet choices never reach this file.
const ownerHours83 = 3600000;
const staffMax83 = 12;
const holdRange83 = [2, 3, 4, 5, 8];
const noticeDays83 = [1, 3, 7, 30];
const logMax83 = 60;

const staffRow83 = (r, owner) => r.kind === 'staff83' && r.data.by === owner;

/** Members appointed by the present owner. A new owner starts without any. */
function staff83(c, owner) {
  return owner ? c.rows.filter(r => staffRow83(r, owner)).map(r => r.actor) : [];
}

function site83(rows, owner) {
  const row = rows.find(r => r.kind === 'site83' && r.id === 'site');
  return row && row.actor === owner ? row.data : {};
}

async function reviewer83(env, user) {
  const admins = (env.GHAREEB_ADMIN_MEMBER_ID || '').split(',').map(s => s.trim()).filter(Boolean);
  if (admins.includes(user)) return true;
  if (!admins.length) return false;
  return !!await env.DB.prepare(`SELECT 1 FROM g72_items WHERE kind='staff83' AND id=?
    AND json_extract(data,'$.by')=?`).bind(user, admins[0]).first();
}

// New public words can wait while the owner sorts something out. Reading,
// private messages, reports, blocking, withdrawing and appeals never stop.
const speaks83 = input => input.op === 'publish' || input.op === 'return70' ||
  (input.op === 'daily67' && input.task === 'post') ||
  (input.op === 'place69' && ['create', 'answer', 'second', 'comment'].includes(input.task));

async function guardSite83(env, user, input) {
  if (!speaks83(input) || input.withdraw === true) return;
  const owner = launchOwner75(env);
  if (!owner || owner === user) return;
  const row = await env.DB.prepare(`SELECT actor,data FROM g72_items WHERE kind='site83' AND id='site'`).first();
  if (row?.actor === owner && JSON.parse(row.data).paused === true && !await reviewer83(env, user)) {
    ghFail('gh_closed', 403);
  }
}

/** What every signed-in member may know about the site's own settings. */
function siteView83(c) {
  const site = site83(c.rows, c.admins[0]);
  const view = {};
  if (site.notice && site.notice.until > c.now) view.notice = { text: site.notice.text, at: site.notice.at };
  if (site.paused === true) view.paused = true;
  if (Object.keys(view).length) c.feed.site83 = view;
}

const median83 = list => {
  if (!list.length) return null;
  const sorted = [...list].sort((a, b) => a - b), middle = sorted.length >> 1;
  return sorted.length % 2 ? sorted[middle] : (sorted[middle - 1] + sorted[middle]) / 2;
};

const seen83 = alias => `${alias}.body IS NOT NULL AND ${alias}.moderated=0`;

async function figures83(db, now, days, offset) {
  const span = days * ghDay, shift = offset * 60000;
  // Whole local days, so the first column is not a part of a day.
  const today = Math.floor((now + shift) / ghDay);
  const start = (today - days + 1) * ghDay - shift, before = start - span;
  const [posts, people, joined, choices, waits, first] = (await db.batch([
    db.prepare(`SELECT CAST((created_at+?1)/${ghDay} AS INTEGER) AS day, parent_id IS NULL AS root, COUNT(*) AS n
      FROM g47_entries e WHERE created_at>=?2 AND ${seen83('e')} GROUP BY 1,2`).bind(shift, before),
    db.prepare(`SELECT recent, COUNT(DISTINCT actor) AS n FROM (
        SELECT author_id AS actor, created_at>=?1 AS recent FROM g47_entries e WHERE created_at>=?2 AND ${seen83('e')}
        UNION ALL SELECT actor, created_at>=?1 FROM g72_items
          WHERE kind IN ('roundQuestion','roundAnswer','roundComment') AND created_at>=?2
      ) GROUP BY recent`).bind(start, before),
    db.prepare(`SELECT CAST((created_at+?1)/${ghDay} AS INTEGER) AS day, COUNT(*) AS n
      FROM g47_members WHERE created_at>=?2 GROUP BY 1`).bind(shift, before),
    db.prepare(`SELECT created_at>=?1 AS recent, COUNT(*) AS n FROM g72_items
      WHERE kind IN ('roundAnswer','roundBallot') AND created_at>=?2 GROUP BY 1`).bind(start, before),
    db.prepare(`SELECT p.created_at AS at, MIN(r.created_at) AS reply FROM g47_entries p
      LEFT JOIN g47_entries r ON r.parent_id=p.id AND r.author_id<>p.author_id AND ${seen83('r')}
      WHERE p.parent_id IS NULL AND p.created_at>=? AND ${seen83('p')} GROUP BY p.id`).bind(before),
    db.prepare(`SELECT (SELECT MIN(created_at) FROM g47_members) AS since,
      (SELECT COUNT(*) FROM g47_members) AS members,
      (SELECT COUNT(*) FROM g47_entries e WHERE parent_id IS NULL AND ${seen83('e')}) AS posts,
      (SELECT COUNT(*) FROM g47_entries e WHERE parent_id IS NOT NULL AND ${seen83('e')}) AS replies`),
  ])).map(r => r.results);
  const daily = [];
  for (let day = today - days + 1; day <= today; day++) {
    const count = root => posts.find(r => r.day === day && r.root === root)?.n ?? 0;
    daily.push({ day: new Date(day * ghDay).toISOString().slice(0, 10), posts: count(1), replies: count(0),
      members: joined.find(r => r.day === day)?.n ?? 0 });
  }
  const period = recent => {
    const inside = r => (r.day > today - days) === recent;
    const total = list => list.reduce((n, r) => n + r.n, 0);
    const flag = Number(recent);
    const mine = waits.filter(r => (r.at >= start) === recent);
    // A post younger than a day still has time to get its first reply.
    const due = mine.filter(r => now - r.at >= ghDay || r.reply != null && r.reply - r.at <= ghDay);
    const prompt = due.filter(r => r.reply != null && r.reply - r.at <= ghDay).length;
    return {
      members: total(joined.filter(inside)), people: people.find(r => r.recent === flag)?.n ?? 0,
      posts: total(posts.filter(r => inside(r) && r.root === 1)),
      replies: total(posts.filter(r => inside(r) && r.root === 0)),
      choices: choices.find(r => r.recent === flag)?.n ?? 0,
      due: due.length, prompt,
      wait: median83(mine.filter(r => r.reply != null).map(r => Math.round((r.reply - r.at) / 60000))),
    };
  };
  const { since, ...totals } = first[0];
  return { days, daily, totals, current: period(true),
    // Comparing with days before the site existed would invent growth.
    previous: since != null && since <= before + ghDay ? period(false) : null };
}

/** Public posts nobody else has answered, longest wait first. A post with an
 *  open report is a decision to make, not a post to answer. */
async function waiting83(c, flagged) {
  const { results } = await c.db.prepare(`SELECT p.id, p.author_id, p.topic, p.body, p.created_at FROM g47_entries p
    WHERE p.parent_id IS NULL AND p.author_id<>?1 AND p.created_at>=?2 AND ${seen83('p')}
      AND NOT EXISTS (SELECT 1 FROM g47_entries r WHERE r.parent_id=p.id AND r.author_id<>p.author_id AND ${seen83('r')})
    ORDER BY p.created_at LIMIT 40`).bind(c.me, c.now - 14 * ghDay).all();
  const open = results.filter(r => c.visible(r.author_id) && !isHidden72(c, r.id) && !flagged.has(r.id));
  return { count: open.length, items: open.slice(0, 5).map(r => {
    const text = [...r.body.replace(/\s+/g, ' ')];
    return { id: r.id, topic: r.topic, at: ghDate(r.created_at),
      text: text.slice(0, 140).join('') + (text.length > 140 ? '…' : '') };
  }) };
}

function ownerLog83(c, site) {
  const log = (site.log || []).map(({ at, ...r }) => ({ ...r, at: ghDate(at) }));
  for (const row of c.rows) {
    if (row.kind !== 'safetyCase') continue;
    // Decisions say what was done and by whom, never whose post it was.
    for (const { choice, by, at, hours } of row.data.history) {
      if (choice === 'appeal') continue;
      log.push({ what: choice, at: ghDate(at), ...(hours ? { hours } : {}),
        ...(by === c.me ? {} : { by: c.members.get(by)?.name ?? null }) });
    }
  }
  return log.sort((a, b) => b.at.localeCompare(a.at)).slice(0, 30);
}

async function ownerView83(env, me, now, input) {
  const { days = 7, offset = 0 } = input;
  if (![7, 30].includes(days) || !Number.isSafeInteger(offset) || Math.abs(offset) > 840) ghFail('gh_invalid');
  const c = await context72(env, me, now);
  const db = env.DB, site = site83(c.rows, c.me);
  wearLooks86(c);
  const items = await safetyReports72(c);
  const flagged = new Set(items.filter(r => ['referred', 'held', 'appealed'].includes(r.phase)).map(r => r.key));
  const [figures, waiting, help, launch, own, health, groups, strangers, meetings92] = await Promise.all([
    figures83(db, now, days, offset), waiting83(c, flagged),
    helpWaiting84(db, c.me, true),
    db.prepare(`SELECT EXISTS(SELECT 1 FROM g72_items WHERE kind='gate75' AND actor=?1) AS gated,
      (SELECT COALESCE(SUM(COALESCE(json_extract(data,'$.left'),1)),0) FROM g72_items
        WHERE kind='invite75' AND actor=?1 AND updated_at>?2) AS available`)
      .bind(c.me, now).first(),
    db.prepare(`SELECT COUNT(*) AS n FROM g47_entries e WHERE author_id=? AND parent_id IS NULL AND ${seen83('e')}`)
      .bind(c.me).first(),
    health86(db, now), roomPanel87(db), meetPanel89(db),
    db.prepare(`SELECT COUNT(*) AS starts, COUNT(done_at) AS completed,
      COUNT(asked_at) AS sent, COUNT(answered_at) AS answered FROM g88_meets`).first(),
  ]);
  const stats = await reviewMetrics73(c, items);
  const mine = items.filter(item => safetyQueue72(c, item));
  const staff = c.rows.filter(r => staffRow83(r, c.me) && c.members.has(r.actor));
  return ghReply({ ok: true, now: ghDate(now), figures, waiting,
    attention: { reports: mine.filter(r => r.phase !== 'appealed').length,
      appeals: mine.filter(r => r.phase === 'appealed').length, overdue: stats.overdue,
      // Cases this owner may not judge: their own post, report or first decision.
      others: stats.open - mine.length,
      support: help.support, ...(help.supportSince ? { supportSince: ghDate(help.supportSince) } : {}),
      private: help.private, ...(help.privateSince ? { privateSince: ghDate(help.privateSince) } : {}) },
    site: { gated: !!launch.gated, codes: launch.available, paused: site.paused === true, hold: site.hold ?? holdReports81,
      ...(site.notice?.until > now ? { notice: { text: site.notice.text, at: site.notice.at, until: ghDate(site.notice.until) } } : {}) },
    staff: staff.map(r => ({ ...c.members.get(r.actor), since: ghDate(r.created_at) })),
    health, groups, strangers, meetings92, suspended: suspended86(c),
    start: { posts: own.n, members: figures.totals.members - 1 },
    log: ownerLog83(c, site) });
}

async function ownerAPI83(env, me, input, now) {
  if (launchOwner75(env) !== me.id) ghFail('gh_forbidden', 403);
  const { action } = input;
  if (action === 'view') return ownerView83(env, me, now, input);
  for (let attempt = 0; ; attempt++) {
    const c = await context72(env, me, now);
    // A suspended account can still look, not govern.
    if (paused72(c)) ghFail('gh_paused', 403);
    const site = { ...site83(c.rows, c.me) };
    // Pressing the same thing twice changes nothing and is logged once.
    let everyone = true, entry, same = false;
    if (action === 'notice') {
      if (input.text === null) {
        same = !site.notice;
        delete site.notice;
        entry = { what: 'noticeOff' };
      } else {
        if (!noticeDays83.includes(input.days)) ghFail('gh_invalid');
        site.notice = { text: ghText(input.text, 280), at: now, until: now + input.days * ghDay };
        entry = { what: 'noticeOn' };
      }
    } else if (action === 'pause') {
      if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
      same = (site.paused === true) === input.enabled;
      site.paused = input.enabled;
      entry = { what: input.enabled ? 'closed' : 'opened' };
    } else if (action === 'hold') {
      if (!holdRange83.includes(input.count)) ghFail('gh_invalid');
      same = (site.hold ?? holdReports81) === input.count;
      site.hold = input.count;
      entry = { what: 'hold', count: input.count };
      everyone = false;
    } else if (action === 'staff') {
      if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
      const member = ghId(input.member);
      const present = c.rows.find(r => r.kind === 'staff83' && r.id === member);
      if (input.enabled) {
        if (member === c.me) ghFail('gh_invalid');
        if (!c.visible(member)) ghFail('gh_missing', 404);
        same = present?.data.by === c.me;
        if (!same && staff83(c, c.me).length >= staffMax83) ghFail('gh_limit', 429);
        if (present) c.remove('staff83', member);
        c.save({ kind: 'staff83', id: member, actor: member, data: { by: c.me } });
      } else {
        if (!present) ghFail('gh_missing', 404);
        c.remove('staff83', member);
      }
      entry = { what: input.enabled ? 'staffOn' : 'staffOff', name: c.members.get(member)?.name ?? null };
      c.notify.add(member);
      everyone = false;
    } else if (action === 'group') {
      // An open group can be stopped without a report. Its members keep what
      // was said, and nobody can join or write until it is opened again.
      if (typeof input.stopped !== 'boolean') ghFail('gh_invalid');
      const id = ghId(input.group);
      const room = await env.DB.prepare('SELECT name,status FROM g87_groups WHERE id=?').bind(id).first();
      if (!room) ghFail('gh_missing', 404);
      same = (room.status === 'stopped') === input.stopped;
      c.write(env.DB.prepare('UPDATE g87_groups SET status=?,version=version+1 WHERE id=?')
        .bind(input.stopped ? 'stopped' : 'open', id));
      entry = { what: input.stopped ? 'groupStop' : 'groupOpen', name: room.name };
      everyone = false;
    } else if (action === 'lift') {
      // The case keeps its own history, so the log needs no second line.
      lift86(c, input.id);
      everyone = false;
    } else ghFail('gh_invalid');
    if (same) return ownerView83(env, me, now, { days: input.days83, offset: input.offset });
    if (entry) {
      site.log = [{ ...entry, at: now }, ...(site.log || [])].slice(0, logMax83);
      c.save({ kind: 'site83', id: 'site', actor: c.me, data: site });
    }
    try { await c.commit(); }
    catch (error) {
      if (!(error instanceof GhRequestError) || error.message !== 'gh_busy' || attempt >= 5) throw error;
      continue;
    }
    await socialPulse72(env.DB, c.notify, everyone);
    return ownerView83(env, me, now, { days: input.days83, offset: input.offset });
  }
}

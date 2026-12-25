// Bundled in the same module as social.js. Resolve access in each statement,
// including writes. Returning to a mutual follow starts a different channel.
//
// Two ways lead into a private channel: following each other, or a first
// message between strangers that was answered. The second one comes first and
// stays, so a follow later on never starts their conversation over.
const dmTalk = typeof meets88 === 'function';
const dmTalkOf = (x, y) => `t.a=MIN(${x},${y}) AND t.b=MAX(${x},${y})`;
function dmPairs(one) {
  const apart = (x, y) => `NOT EXISTS(SELECT 1 FROM g47_blocks b
      WHERE (b.actor=${x} AND b.target=${y}) OR (b.actor=${y} AND b.target=${x}))`;
  const talks = one
    ? `SELECT me.viewer, me.member, t.channel FROM me JOIN g88_talks t ON ${dmTalkOf('me.viewer','me.member')}
        WHERE ${apart('me.viewer','me.member')}`
    : ['a','b'].map((mine, i) => `SELECT me.viewer, t.${'ba'[i]} AS member, t.channel
        FROM me JOIN g88_talks t ON t.${mine}=me.viewer WHERE ${apart('t.a','t.b')}`).join(' UNION ALL ');
  return `WITH me AS (SELECT ? AS viewer${one ? ',? AS member' : ''}) SELECT f.actor AS viewer, f.target AS member,
    CASE WHEN f.actor < f.target THEN f.id || ':' || r.id ELSE r.id || ':' || f.id END AS channel
    FROM me JOIN g47_follows f ON f.actor=me.viewer ${one ? 'AND f.target=me.member' : ''}
      JOIN g47_follows r ON r.actor=f.target AND r.target=f.actor
    WHERE f.actor!=f.target AND ${apart('f.actor','f.target')}
    ${dmTalk ? `AND NOT EXISTS(SELECT 1 FROM g88_talks t WHERE ${dmTalkOf('f.actor','f.target')}) UNION ALL ${talks}` : ''}`;
}
const dmMutual = dmPairs(false);
// Only release a contact's public key inside the currently mutual channel.
// A new follow pair has a new id, so a stale tab cannot post into its history.
const dmContactKey = `(SELECT a.pub FROM g47_members u
   JOIN g48_accounts a ON a.id=u.account_key WHERE u.id=p.member
   AND EXISTS(SELECT 1 FROM g47_members self JOIN g48_accounts own ON self.account_key=own.id
      WHERE self.id=p.viewer AND own.pub IS NOT NULL))`;
function dmValidBox(box) {
  return typeof box==='string' && box.length>=58 && box.length<=9656 &&
    !(box.length%2) && /^[0-9a-f]+$/.test(box);
}
const dmPair = `WITH pair AS (${dmPairs(true)})`;
// A single SELECT projects preferences only from the current mutual channel.
// An older client can still use the original send/read actions, but cannot
// bypass privacy decisions made by the peer on a newer device.
const dm72 = typeof guardDirect72 === 'function';
const dmPair72 = `WITH mutual AS (${dmPairs(true)}), tick AS (SELECT ? AS at), pair AS (
  SELECT p.*, tick.at,
    COALESCE(a.pause_until>tick.at,0) AS byMe,
    (COALESCE(a.pause_until>tick.at,0) OR COALESCE(b.pause_until>tick.at,0)) AS paused,
    COALESCE(a.private_reads,0) AS privateMine, COALESCE(b.private_reads,0) AS privatePeer,
    COALESCE(a.share_presence,0) AS sharing,
    CASE WHEN a.share_presence AND b.share_presence THEN b.active_until>tick.at ELSE 0 END AS peerHere,
    CASE WHEN a.share_presence AND b.share_presence THEN b.typing_until>tick.at ELSE 0 END AS peerTyping
  FROM mutual p CROSS JOIN tick
  LEFT JOIN g72_dm_prefs a ON a.actor=p.viewer AND a.target=p.member AND a.channel=p.channel
  LEFT JOIN g72_dm_prefs b ON b.actor=p.member AND b.target=p.viewer AND b.channel=p.channel)`;
const dmCare72 = new Set(['heard','withYou','thanks','warmth']);
const dmVisible = `m.body IS NOT NULL AND NOT EXISTS(
  SELECT 1 FROM g47_direct_reports h WHERE h.actor=p.viewer AND h.message=m.id)`;
const dmWaiting = `EXISTS(SELECT 1 FROM g47_direct m WHERE m.channel=p.channel
  AND m.recipient=p.viewer AND m.seen_at IS NULL AND ${dmVisible})${dmTalk ? `
  OR EXISTS(SELECT 1 FROM g88_talks t JOIN g88_meets s ON s.id=t.meet
    WHERE ${dmTalkOf('p.viewer','p.member')} AND s.guest=p.viewer AND s.seen_guest=0)` : ''}`;
const dmIso = value => value == null ? null : new Date(value).toISOString();

async function dmUnread(db, viewer) {
  if (!viewer) return false;
  const found = await db.prepare(`WITH pairs AS (${dmMutual})
    SELECT 1 FROM pairs p WHERE (${dmWaiting}) LIMIT 1`).bind(viewer).first();
  return found != null;
}

async function dmRead(request, db, viewer) {
  if (request.headers.get('X-Ghareeb-Viewer') !== viewer) ghFail('gh_session', 403);
  const requested = request.headers.get('X-Ghareeb-Peer');
  if (!requested) {
    // Return only a timestamp and an unread flag. Message text stays out
    // of inbox previews, activity, the community feed and notifications.
    const entries = await db.prepare(`WITH pairs AS (${dmMutual})
      SELECT p.member,
        NULLIF(MAX(COALESCE((SELECT MAX(created_at) FROM g47_direct m WHERE m.channel=p.channel
          AND ${dmVisible}),0),${dmTalk ? `COALESCE((SELECT t.at FROM g88_talks t WHERE ${dmTalkOf('p.viewer','p.member')}),0)` : '0'}),0) AS latest,
        (${dmWaiting}) AS unread
      FROM pairs p ORDER BY latest DESC, p.member LIMIT 250`).bind(viewer).all();
    return ghReply({ viewer, conversations: entries.results.map(r => ({
      member: r.member, lastAt: dmIso(r.latest), unread: !!r.unread,
    })) });
  }
  const peer = ghId(requested);
  const raw = request.headers.get('X-Ghareeb-Before');
  if (raw != null && !/^\d{1,15}$/.test(raw)) ghFail('gh_invalid');
  // The left join distinguishes an empty conversation from lost consent.
  // Select the latest outgoing across pages, without sharing a read time.
  const now = Date.now();
  const extra = dm72 ? `p.byMe, p.paused, p.privateMine, p.sharing, p.peerHere, p.peerTyping,
      x.care, src.id AS linkId, src.sender AS linkSender, src.created_at AS linkTime,` : '';
  const links = dm72 ? `LEFT JOIN g72_dm_meta x ON x.message=m.id
    LEFT JOIN g47_direct src ON src.id=x.reply_to AND src.channel=p.channel
      AND src.created_at<m.created_at AND src.body IS NOT NULL
      AND NOT EXISTS (SELECT 1 FROM g47_direct_reports h WHERE h.actor=p.viewer AND h.message=src.id)` : '';
  const rows = (await db.prepare(`${dm72 ? dmPair72 : dmPair}, latest_mine AS (
      SELECT m.id FROM pair p JOIN g47_direct m ON p.channel=m.channel
      WHERE m.sender=p.viewer AND m.body IS NOT NULL ORDER BY m.created_at DESC LIMIT 1)
    SELECT p.channel, ${dmContactKey} AS pub, m.id, m.sender, m.body, m.created_at,
      ${extra}
      (m.recipient=p.viewer AND m.seen_at IS NULL) AS unread,
      CASE WHEN m.id=(SELECT id FROM latest_mine) THEN m.seen_at IS NOT NULL
        ${dm72 ? 'AND NOT p.privatePeer AND NOT COALESCE(x.private_read,0)' : ''} END AS seen
    FROM pair p LEFT JOIN g47_direct m ON p.channel=m.channel
      AND m.created_at < ? AND ${dmVisible}
    ${links}
    ORDER BY m.created_at DESC LIMIT 81`)
    .bind(viewer, peer, ...(dm72 ? [now] : []), raw == null ? 999999999999999 : Number(raw)).all()).results;
  if (!rows.length) ghFail('gh_forbidden', 403);
  if (!rows[0].pub) ghFail('gh_key',409);
  // Two strangers who started talking keep the words that started it.
  const opening = dmTalk && rows.length <= 80 ? await meetOpening90(db, viewer, peer) : null;
  return ghReply({ viewer, member: peer, ...(opening ? { opening } : {}), channel: rows[0].channel, pub: rows[0].pub,
    ...(dm72 ? {
      receipts: !rows[0].privateMine, paused: !!rows[0].paused, pausedByMe: !!rows[0].byMe,
      sharePresence: !!rows[0].sharing,
      active: !rows[0].paused && !!rows[0].peerHere,
      typing: !rows[0].paused && !!rows[0].peerHere && !!rows[0].peerTyping,
    } : {}),
    before: rows.length > 80 ? rows[79].created_at : null,
    messages: rows.slice(0, 80).filter(m => m.id).map(m => ({
      id: m.id, mine: m.sender === viewer, box: m.body.startsWith('v1.') && dmValidBox(m.body.slice(3)) ? m.body.slice(3) : null, createdAt: dmIso(m.created_at),
      unread: !!m.unread,
      ...(dmCare72.has(m.care) ? {care:m.care} : {}),
      ...(m.linkId ? {reply:{id:m.linkId, mine:m.linkSender===viewer, before:m.linkTime+1}} : {}),
      ...(m.seen != null ? {seen: !!m.seen} : {}),
    })),
  });
}


// The secret text lives only in the original sealed envelope. A reply
// stores one reference, and reporting/withdrawal removes its projection.
const dmAllowed72 = `NOT EXISTS (SELECT 1 FROM g72_items m
  WHERE m.kind='safetyCase' AND m.target=p.viewer
  AND json_extract(m.data,'$.status') IN ('hidden','appealed','kept')
  AND json_extract(m.data,'$.until')>p.at)`;

async function dmSettings72(db,viewer,member,now,payload) {
  if (typeof payload.channel!=='string' || typeof payload.enabled!=='boolean') ghFail('gh_invalid');
  const {op,enabled,channel}=payload;
  let result;
  if (op==='signal') {
    // No draft, keystroke or public "last seen" field. Both parties must
    // actively consent to see a short-lived presence within this thread.
    if (typeof payload.typing!=='boolean') ghFail('gh_invalid');
    result=await db.prepare(`${dmPair72}
      UPDATE g72_dm_prefs SET active_until=?, typing_until=?
      WHERE actor=? AND target=? AND channel=? AND share_presence=1
      AND EXISTS(SELECT 1 FROM pair p WHERE p.channel=? AND NOT p.paused AND ${dmAllowed72})`)
      .bind(viewer,member,now,enabled?now+30000:0,enabled&&payload.typing?now+6000:0,
        viewer,member,channel,channel).run();
  } else {
    const pause = op==='pause' ? (enabled?'CASE WHEN byMe THEN (SELECT pause_until FROM g72_dm_prefs WHERE actor=p.viewer AND target=p.member) ELSE at+3600000 END':'0') :
      'COALESCE((SELECT pause_until FROM g72_dm_prefs WHERE actor=p.viewer AND target=p.member AND channel=p.channel),0)';
    const hidden = op==='receipts' ? (enabled?'0':'1') : 'privateMine';
    const sharing = op==='presence' ? (enabled?'1':'0') : 'sharing';
    result=await db.prepare(`${dmPair72}
      INSERT INTO g72_dm_prefs(actor,target,channel,private_reads,pause_until,share_presence)
      SELECT p.viewer,p.member,p.channel,${hidden},${pause},${sharing} FROM pair p WHERE p.channel=?
      ON CONFLICT(actor,target) DO UPDATE SET channel=excluded.channel,private_reads=excluded.private_reads,
        pause_until=excluded.pause_until,share_presence=excluded.share_presence,active_until=0,typing_until=0`)
      .bind(viewer,member,now,channel).run();
  }
  if(!result.meta.changes) ghFail('gh_forbidden',403);
  return ghReply({ok:true});
}

async function dmReact72(db,viewer,member,now,id,payload) {
  const {care,channel}=payload;
  if(typeof channel!=='string' || (care!==null && !dmCare72.has(care))) ghFail('gh_invalid');
  const result=await db.batch([
    db.prepare(`${dmPair72}
      INSERT INTO g72_dm_meta(message,care)
      SELECT m.id,? FROM pair p JOIN g47_direct m ON m.channel=p.channel
      WHERE p.channel=? AND m.id=? AND m.recipient=p.viewer AND ${dmVisible}
        AND (? IS NULL OR (NOT p.paused AND ${dmAllowed72}))
      ON CONFLICT(message) DO UPDATE SET care=excluded.care`)
      .bind(viewer,member,now,care,channel,id,care),
    db.prepare(`${dmPair72} SELECT paused FROM pair WHERE channel=?`).bind(viewer,member,now,channel),
  ]);
  if(!result[0].meta.changes) {
    if(!result[1].results.length) ghFail('gh_forbidden',403);
    if(result[1].results[0].paused && care!==null) ghFail('gh_dm_pause',409);
    ghFail('gh_missing',404);
  }
  return ghReply({ok:true});
}

async function dmWrite(payload, db, viewer) {
  if (payload.viewer !== viewer) ghFail('gh_session', 403);
  const op = payload.op;
  const member = ghId(payload.member);
  const now = Date.now();
  if ('body' in payload) ghFail('gh_invalid');
  if (dm72 && ['pause','receipts','presence','signal'].includes(op)) {
    return dmSettings72(db,viewer,member,now,payload);
  }
  const id = ghId(payload.id);
  if (dm72 && op==='care') return dmReact72(db,viewer,member,now,id,payload);
  if (op === 'send') {
    // Ciphertext is opaque here. Plaintext screening happens on the sender's
    // device. D1 holds only a version marker, nonce, ciphertext and GCM tag.
    const box = payload.box;
    if ('body' in payload || !dmValidBox(box)) ghFail('gh_invalid');
    if (typeof payload.channel !== 'string' || payload.channel.length !== 73) ghFail('gh_forbidden',403);
    const body = 'v1.' + box;
    // Tombstones count towards the limit, and keep a retry from re-sending
    // a withdrawn message. Use ordered timestamps even for concurrent sends.
    const reply = payload.replyTo==null ? null : ghId(payload.replyTo);
    if (!dm72 && reply) ghFail('gh_invalid');
    const pair = dm72 ? dmPair72 : dmPair;
    const args = dm72 ? [viewer,member,now] : [viewer,member];
    const guard = dm72 ? `AND NOT p.paused AND ${dmAllowed72}
      AND (? IS NULL OR EXISTS(SELECT 1 FROM g47_direct m WHERE m.channel=p.channel AND m.id=? AND ${dmVisible}))` : '';
    const result = await db.batch([
      db.prepare(`${pair}
        INSERT OR IGNORE INTO g47_direct (id, channel, sender, recipient, body, created_at)
        SELECT ?, p.channel, p.viewer, p.member, ?,
          MAX(?, COALESCE((SELECT MAX(created_at)+1 FROM g47_direct WHERE channel=p.channel),0))
        FROM pair p WHERE p.channel=? AND ${dmContactKey} IS NOT NULL AND (SELECT COUNT(*) FROM g47_direct
          WHERE sender=p.viewer AND created_at>?) < 30 ${guard}`)
        .bind(...args, id, body, now, payload.channel, now - 600000, ...(dm72 ? [reply,reply] : [])),
      ...(dm72 && reply ? [db.prepare(`
        INSERT INTO g72_dm_meta(message,reply_to) SELECT ?,? WHERE changes()=1`).bind(id,reply)] : []),
      db.prepare(`${pair}
        SELECT p.channel, ${dmContactKey} AS pub, m.id, m.body,
          ${dm72 ? 'p.paused,(SELECT reply_to FROM g72_dm_meta x WHERE x.message=m.id) AS reply,' : ''} (SELECT COUNT(*) FROM g47_direct
          WHERE sender=p.viewer AND created_at>?) AS sent
        FROM pair p LEFT JOIN g47_direct m ON m.channel=p.channel AND m.id=? AND m.sender=p.viewer`)
        .bind(...args, now - 600000, id),
    ]);
    const row = result.at(-1).results[0];
    if (!row || row.channel !== payload.channel) ghFail('gh_forbidden', 403);
    if (!row.pub) ghFail('gh_key',409);
    if (row.id == null && row.paused) ghFail('gh_dm_pause',409);
    if (row.id == null && row.sent >= 30) ghFail('gh_limit', 429);
    if (row.id == null && reply) ghFail('gh_missing',404);
    if (row.id !== id || row.body !== body || (row.reply??null)!==reply) ghFail('gh_invalid');
  } else {
    let statement;
    if (op === 'withdraw') {
      statement = db.prepare(`${dmPair}
        UPDATE g47_direct SET body=NULL WHERE channel=(SELECT channel FROM pair)
        AND sender=(SELECT viewer FROM pair) AND id=? AND body IS NOT NULL`)
        .bind(viewer, member, id);
    } else if (op === 'report') {
      if (!['abuse', 'privacy', 'spam'].includes(payload.reason)) ghFail('gh_invalid');
      statement = db.prepare(`${dmPair}
        INSERT OR IGNORE INTO g47_direct_reports (actor, message, reason, created_at)
        SELECT p.viewer, m.id, ?, ? FROM pair p JOIN g47_direct m ON m.channel=p.channel
        WHERE m.recipient=p.viewer AND m.id=? AND m.body IS NOT NULL`)
        .bind(viewer, member, payload.reason, now, id);
    } else if (op === 'seen') {
      statement = db.prepare(`${dmPair}
        UPDATE g47_direct SET seen_at=? WHERE recipient=(SELECT viewer FROM pair)
        AND channel=(SELECT channel FROM pair) AND seen_at IS NULL AND body IS NOT NULL
        AND NOT EXISTS(SELECT 1 FROM g47_direct_reports h
          WHERE h.actor=g47_direct.recipient AND h.message=g47_direct.id)
        AND created_at <= (
          SELECT m.created_at FROM pair p JOIN g47_direct m ON m.channel=p.channel
          WHERE m.recipient=p.viewer AND m.id=? AND ${dmVisible})`)
        .bind(viewer, member, now, id);
    } else {
      ghFail('gh_invalid');
    }
    let change;
    if (dm72 && op==='seen') {
      // Record suppression and the read watermark in the same transaction.
      // Opting back in cannot disclose messages already read privately.
      const suppress = db.prepare(`${dmPair72}
        INSERT INTO g72_dm_meta(message,private_read)
        SELECT m.id,1 FROM pair p JOIN g47_direct m ON m.channel=p.channel
        WHERE p.privateMine AND m.recipient=p.viewer AND m.seen_at IS NULL AND ${dmVisible}
          AND m.created_at <= (SELECT m.created_at FROM pair p JOIN g47_direct m ON m.channel=p.channel
            WHERE m.recipient=p.viewer AND m.id=? AND ${dmVisible})
        ON CONFLICT(message) DO UPDATE SET private_read=1`).bind(viewer,member,now,id);
      [,change]=await db.batch([suppress,statement]);
    } else if (dm72 && op==='withdraw') {
      const clear = db.prepare(`${dmPair}
        DELETE FROM g72_dm_meta WHERE message IN (
          SELECT m.id FROM pair p JOIN g47_direct m ON m.channel=p.channel
          WHERE m.sender=p.viewer AND m.id=? AND m.body IS NULL)`).bind(viewer,member,id);
      [change]=await db.batch([statement,clear]);
    } else {
      change=await statement.run();
    }
    if (!change.meta.changes) ghFail('gh_missing', 404);
  }
  return ghReply({ok:true});
}

export async function chat(request, env) {
  try {
    if (request.method !== 'GET' && request.method !== 'POST') ghFail('gh_invalid', 405);
    const reading = request.method === 'GET';
    if (reading) await ghRead(request);
    const payload = reading ? null : await ghPayload(request);
    const actor = await ghActor(request, env);
    if (!actor) ghFail('gh_login', 401);
    if (dm72 && !reading && (payload.op==='send' || (payload.op==='care' && payload.care!=null))) {
      if (payload.viewer!==actor.id) ghFail('gh_session',403);
      await guardDirect72(env,actor.id,payload);
    }
    if (reading) return await dmRead(request, env.DB, actor.id);
    const result = await dmWrite(payload, env.DB, actor.id);
    if (dm72) await directPulse72(env.DB,actor.id,payload);
    if (typeof pushDirect73==='function')await pushDirect73(env,actor.id,payload);
    return result;
  } catch (error) {
    return ghFailure(error);
  }
}

// Private conversations inside a report.
//
// Nobody here can open a private message. The person who reports one can hand
// over the key of that single message, and of a few before it. Each key opens
// exactly one stored envelope, so the server reads the words from its own copy
// instead of trusting pasted text. The key is used once and never stored. The
// words are removed when the case is closed or the reporter takes them back.
const threadMax84 = 21;
const blockedHelp84 = `NOT EXISTS (SELECT 1 FROM g47_blocks b
    WHERE (b.actor=?1 AND b.target IN (g72_items.actor,g72_items.target))
      OR (b.target=?1 AND b.actor IN (g72_items.actor,g72_items.target)))`;
// Which requests a reviewer may read and answer. Never one of their own. A
// block with either side also bars an appointed reviewer, and never the site
// [owner]: blocking them must not be a way to keep a report from being read.
const helpAccess84 = owner => `actor<>?1 AND (target IS NULL OR target<>?1)${owner ? '' : ' AND ' + blockedHelp84}`;

const hexBytes84 = value => Uint8Array.from(value.match(/../g), v => parseInt(v, 16));

function threadKeys84(value) {
  if (!Array.isArray(value) || !value.length || value.length > threadMax84) ghFail('gh_invalid');
  const keys = new Map();
  for (const item of value) {
    const id = ghId(item?.id), key = item.key ?? null;
    if (keys.has(id) || Object.keys(item).some(k => k !== 'id' && k !== 'key') ||
        (key !== null && !(typeof key === 'string' && /^[0-9a-f]{64}$/.test(key)))) ghFail('gh_invalid');
    keys.set(id, key);
  }
  return keys;
}

/** The words inside one envelope, or null when the key belongs to another. */
async function openOne84(key, box, context, limit) {
  try {
    const raw = hexBytes84(box);
    const secret = await crypto.subtle.importKey('raw', hexBytes84(key), 'AES-GCM', false, ['decrypt']);
    const plain = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: raw.subarray(0, 12), tagLength: 128,
      additionalData: new TextEncoder().encode(JSON.stringify(['ghareeb-vault-v1', ...context])) }, secret, raw.subarray(12));
    return cleanWords84(new TextDecoder('utf-8', { fatal: true, ignoreBOM: true }).decode(plain), limit);
  } catch (_) {
    return null;
  }
}

// An abusive message must stay reportable whatever it contains. Codes that
// hide or reorder words are shown as a mark instead.
function cleanWords84(text, limit) {
  const words = [...text.replace(/[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\u202a-\u202e\u2066-\u2069]/g, '\ufffd')];
  return words.length && words.length <= limit ? words.join('') : null;
}

/** Newest first, from the reported message back. */
async function directRows84(db, user, peer, message) {
  const { results } = await db.prepare(`${dmPair} SELECT m.id,m.sender AS actor,m.recipient,m.body,m.created_at,p.channel,
      (SELECT a.pub FROM g47_members u JOIN g48_accounts a ON a.id=u.account_key WHERE u.id=p.viewer) AS mine,
      (SELECT a.pub FROM g47_members u JOIN g48_accounts a ON a.id=u.account_key WHERE u.id=p.member) AS theirs
    FROM pair p JOIN g47_direct m ON m.channel=p.channel
    WHERE m.body IS NOT NULL AND m.created_at<=(SELECT r.created_at FROM g47_direct r WHERE r.id=? AND r.channel=p.channel)
    ORDER BY m.created_at DESC LIMIT ${threadMax84}`).bind(user, peer, message).all();
  return results.map(r => ({ id: r.id, actor: r.actor, at: r.created_at, limit: 1200,
    box: r.body.startsWith('v1.') ? r.body.slice(3) : null,
    context: ['message', [r.mine, r.theirs].sort(), r.channel, r.actor, r.recipient, r.id] }));
}

async function groupRows84(db, user, room, lines, message) {
  const all = [...lines.values()], end = all.findIndex(line => line.id === message);
  const rows = all.slice(Math.max(0, end + 1 - threadMax84), end + 1).reverse();
  const [parcels, people] = await db.batch([
    db.prepare(`SELECT parent,json_extract(data,'$.box') AS box FROM g72_items WHERE kind='tiesParcel'
      AND target=? AND scope=? AND parent IN (SELECT value FROM json_each(?))`)
      .bind(user, room.id, JSON.stringify(rows.map(r => r.id))),
    tiesKeys73(db, new Set([user, ...rows.map(r => r.actor)])),
  ]);
  const boxes = new Map(parcels.results.map(r => [r.parent, r.box]));
  const pubs = new Map(people.results.map(r => [r.member, r.pub]));
  return rows.map(r => ({ id: r.id, actor: r.actor, at: Date.parse(r.at), limit: 600,
    ...(r.legacy ? { words: r.body } : { box: boxes.get(r.id) ?? null }),
    context: ['group-message', [pubs.get(user), pubs.get(r.actor)].sort(), room.id, r.epoch, r.actor, user, r.id, r.reply ?? null] }));
}

/**
 * What the reporter chose to show, oldest first. The server decides which
 * messages stand between the oldest one shown and the reported one, so a
 * message left out in the middle is marked rather than missing.
 */
async function thread84(rows, keys, user, target, message) {
  let oldest = -1;
  rows.forEach((row, i) => { if (keys.has(row.id)) oldest = i; });
  if (rows[0]?.id !== message || !keys.has(message)) ghFail('gh_invalid');
  const others = new Map();
  const shown = await Promise.all(rows.slice(0, oldest + 1).map(async row => {
    const key = keys.get(row.id);
    const text = row.words != null && keys.has(row.id) ? cleanWords84(row.words, row.limit)
      : key && dmValidBox(row.box) ? await openOne84(key, row.box, row.context, row.limit) : null;
    return { row, text };
  }));
  // The reported words themselves must be real, or this isn't evidence.
  if (shown[0].text === null) ghFail('gh_invalid');
  return shown.reverse().map(({ row, text }) => {
    if (row.actor !== user && row.actor !== target && !others.has(row.actor)) others.set(row.actor, others.size + 1);
    return { who: row.actor === user ? 'reporter' : row.actor === target ? 'reported' : others.get(row.actor),
      at: ghDate(row.at), ...(text === null ? { missing: true } : { text }), ...(row.id === message ? { hit: true } : {}) };
  });
}

/** Open private reports and requests this reviewer may decide. */
async function helpWaiting84(db, me, owner) {
  return db.prepare(`SELECT COUNT(CASE WHEN scope='support' THEN 1 END) AS support,
      MIN(CASE WHEN scope='support' THEN created_at END) AS supportSince,
      COUNT(CASE WHEN scope<>'support' THEN 1 END) AS private,
      MIN(CASE WHEN scope<>'support' THEN created_at END) AS privateSince
    FROM g72_items WHERE kind='support75' AND json_extract(data,'$.closed')=0 AND ${helpAccess84(owner)}`).bind(me).first();
}

/** Marks the reviewers' pages without naming the case. */
async function reviewersPulse84(env, user, others = []) {
  const admins = (env.GHAREEB_ADMIN_MEMBER_ID || '').split(',').map(s => s.trim()).filter(Boolean);
  if (!admins.length) return;
  const { results } = await env.DB.prepare(`SELECT id FROM g72_items WHERE kind='staff83'
    AND json_extract(data,'$.by')=?`).bind(admins[0]).all();
  const reviewers = new Set([...admins, ...results.map(r => r.id), ...others]);
  reviewers.delete(user);
  await socialPulse72(env.DB, reviewers, false);
}

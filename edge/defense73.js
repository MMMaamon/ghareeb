// Short-lived limits measure behavior, never the person's identity, avatar,
// report count, location or social popularity. The only network-based check
// below also requires a burst of near-identical numbered registrations.
const defenseMinute73 = 60000;
const defenseHour73 = 60 * defenseMinute73;
const defenseKinds73 = ['abuse', 'copy', 'reach', 'signup'];

// Store a single opaque quota key, an integer and expiry. No private content,
// submitted text, profile, login, IP or per-event journal is retained here.
// Updating the counter in one SQL statement also covers parallel requests.
async function defenseHit73(db, key, now, duration, weight = 1) {
  const row = await db.prepare(
    'INSERT INTO g48_quota(bucket,hits,until_at) VALUES(?,?,?) ' +
    'ON CONFLICT(bucket) DO UPDATE SET ' +
    'hits=CASE WHEN until_at<=? THEN excluded.hits ELSE hits+excluded.hits END, ' +
    'until_at=CASE WHEN until_at<=? THEN excluded.until_at ELSE until_at END RETURNING hits'
  ).bind(key, weight, now + duration, now, now).first();
  return row.hits;
}

async function defenseReject73(db, now, kind, code = 'gh_slow') {
  const hour = Math.floor(now / defenseHour73);
  await defenseHit73(db, 'd73/' + hour + '/' + kind, now, 24 * defenseHour73);
  ghFail(code, code === 'gh_abuse' ? 400 : 429);
}

// Current UTC hour plus 23 completed hours. Count rejected requests, not
// unique people. No drill-down, individual times or per-member counters.
async function defenseMetrics73(c) {
  if (!c.admin) return null;
  const totals = { abuse: 0, copy: 0, reach: 0, signup: 0 };
  const hour = Math.floor(c.now / defenseHour73);
  const keys = [];
  for (let i = 0; i < 24; i++) {
    for (const kind of defenseKinds73) keys.push('d73/' + (hour - i) + '/' + kind);
  }
  const counts = await c.db.prepare(
    'SELECT bucket,hits FROM g48_quota WHERE bucket IN (SELECT value FROM json_each(?)) AND until_at>?'
  ).bind(JSON.stringify(keys), c.now).all();
  for (const row of counts.results) totals[row.bucket.split('/')[2]] += row.hits;
  return totals;
}

async function enroll73(db, secret, request, name, now) {
  const network = request.headers.get('CF-Connecting-IP');
  if (!network || !/\p{Nd}/u.test(name)) return;
  const stem = name.replace(/[\p{Nd}_]+/gu, '');
  // A household or workplace can register unrelated names independently.
  // Ignore account-name collisions so a retry does not consume new slots.
  if (stem.length < 3 && stem.length !== 0) return;
  const login = await gaKey(secret, 'login/v1', name);
  if (await db.prepare('SELECT 1 FROM g48_accounts WHERE login_key=?').bind(login).first()) return;
  const key = await gaKey(secret, 'quota/signup-variants/v73', network + '/' + stem);
  if (await defenseHit73(db, key, now, 10 * defenseMinute73) > 4) {
    await defenseReject73(db, now, 'signup', 'gh_limit');
  }
}

// Fold Arabic spelling variants and diacritics, invisible formatting and
// stretched characters for comparisons only. Never rewrite the author's text.
function defenseWords73(value) {
  return value.normalize('NFKC').toLowerCase()
    .replace(/[\p{M}\p{Cf}\u0640]/gu, '')
    .replace(/[أإآٱ]/g, 'ا').replace(/[ىئی]/g, 'ي').replace(/ک/g, 'ك')
    .replace(/ؤ/g, 'و').replace(/ة/g, 'ه')
    .replace(/[٠-٩۰-۹]/g, ch => String(ch.charCodeAt(0) & 15));
}

function defenseCopy73(value) {
  return defenseWords73(value).replace(/[^\p{L}\p{Nd}]/gu, '').replace(/(.)\1+/gu, '$1');
}

// Restrict additional high-confidence phrases to direct address or threats
// at the beginning of a turn. Reports of what someone said, disagreement,
// criticism of actions and self-descriptions must remain possible.
function defenseDirected73(value) {
  const compact = defenseCopy73(value);
  return /^(?:يا|انتي?)(?:فاشل|تافه|حمار|كلب|حشره|عديمالقيمه|زباله|حيوان|حقير|مقرف|مالكشلا?زمه|تستاهلتموت)/u.test(compact) ||
    /^(?:انتافه|انتستاهلتموت)/u.test(compact) ||
    /^(?:هقتلك|هاقتلك|هفضحك|هافضحك|هموتك|هاموتك|اتمنيتموت|روحموت|اقتلنفسك|انتحرياب)/u.test(compact) ||
    /^(?:go(?:die|kilyourself)|kilyourself|i(?:wil|l)kilyou|you(?:are|re)(?:worthles|(?:an?)?(?:idiot|loser|moron)))/.test(compact);
}

// Only public submissions have a text path. Private notes, group chats and
// direct messages never enter this function's list of fields.
function defenseFields73(input) {
  const { op, task } = input;
  if (op === 'publish' || (op === 'daily67' && task === 'post')) return [input.body];
  if (op === 'pick' && typeof input.note === 'string' && input.note.trim()) return [input.note];
  if (op === 'return70' && !Object.hasOwn(input, 'withdraw')) return [input.action, input.result];
  if (op !== 'place69') return [];
  if (task === 'create' && Array.isArray(input.choices) && input.choices.length === 2) {
    return [input.prompt, ...input.choices, input.detail ?? ''];
  }
  if (task === 'answer') return [input.action, input.why];
  if (task === 'second') return [input.why];
  if (task === 'comment') return [input.body];
  return [];
}

function defenseRecent73(c) {
  const since = c.now - 3 * defenseMinute73;
  const texts = [];
  for (const row of c.rows) {
    if (row.actor !== c.me) continue;
    const d = row.data;
    if (row.kind === 'roundQuestion' && Date.parse(d.return70?.created_at) > since) {
      texts.push(d.return70.action + ' ' + d.return70.result);
    }
    if (row.kind === 'roundAnswer' && Date.parse(d.second71?.created_at) > since) texts.push(d.second71.why);
    if (row.created_at <= since) continue;
    if (row.kind === 'dailyNote' || row.kind === 'roundComment') texts.push(d.body);
    if (row.kind === 'roundQuestion') texts.push([d.prompt, ...d.choices, d.detail].join(' '));
    if (row.kind === 'roundAnswer') texts.push(d.action + ' ' + d.why);
    if (row.kind === 'extraPick' && d.note) texts.push(d.note);
  }
  return texts;
}

async function defensePublic73(c, input, fields, secret) {
  if (!fields.every(field => typeof field === 'string')) return;
  if (input.op === 'publish') {
    const id = ghId(input.id);
    // Let the original handler compare the entire accepted draft against
    // retries (including tombstones) without charging another attempt.
    if (await c.db.prepare('SELECT 1 FROM g47_entries WHERE id=? AND author_id=?').bind(id, c.me).first()) return;
  }
  if (input.op === 'place69' && input.task === 'create' &&
      c.rows.some(r => r.kind === 'roundQuestion' && r.actor === c.me && r.id === input.id)) return;
  if (input.op === 'pick' && c.rows.some(r => r.kind === 'extraPick' && r.actor === c.me &&
      r.scope === input.post && r.data.note === input.note.trim())) return;

  const submitted = fields.join(' ');
  const abuseKey = await gaKey(secret, 'quota/direct-abuse/v73', c.me);
  let abusive = fields.some(s => s.split(/[\r\n\u2028\u2029]+/).some(defenseDirected73)) ||
    defenseDirected73(submitted);
  if (!abusive) {
    try {
      // Apply the baseline profanity screen too, counting rejections without
      // duplicating its language list. Other errors retain their normal path.
      ghText(submitted);
    } catch (error) {
      abusive = error instanceof GhRequestError && error.message === 'gh_abuse';
    }
  }
  if (abusive) {
    await defenseHit73(c.db, abuseKey, c.now, 2 * defenseMinute73);
    await defenseReject73(c.db, c.now, 'abuse', 'gh_abuse');
  }
  const recent = await c.db.batch([
    c.db.prepare('SELECT hits FROM g48_quota WHERE bucket=? AND until_at>?').bind(abuseKey, c.now),
    c.db.prepare('SELECT body,intent FROM g47_entries WHERE author_id=? AND created_at>? AND body IS NOT NULL ' +
      'ORDER BY created_at DESC LIMIT 64').bind(c.me, c.now - 3 * defenseMinute73),
    // Reclaim expired counters even when a long-lived session rarely logs in.
    c.db.prepare('DELETE FROM g48_quota WHERE bucket IN ' +
      '(SELECT bucket FROM g48_quota WHERE until_at<=? LIMIT 16)').bind(c.now),
  ]);
  // Brief public-write cooldown for a sustained burst of explicit abuse.
  // Blocking, reporting, withdrawal, sign-in and appeals are never gated.
  if (recent[0].results[0]?.hits >= 5) await defenseReject73(c.db, c.now, 'abuse');
  const text = defenseCopy73(submitted);
  const prior = defenseRecent73(c);
  // In a structured choice the action is part of the answer. A changed
  // choice with an unchanged explanation isn't a duplicate. The common
  // per-author burst ceiling still spans all choices and conversations.
  const action = input.op === 'publish' && ghMoves.has(input.intent) ? input.intent : '';
  for (const row of recent[1].results) {
    if (!action || action === row.intent) prior.push(row.body);
  }
  const similar = prior.filter(body => defenseCopy73(body) === text).length;
  // Short acknowledgments such as "شكرا" have a wider allowance.
  if (similar >= (text.length < 10 ? 7 : 3)) await defenseReject73(c.db, c.now, 'copy');
  const burst = await gaKey(secret, 'quota/public-rate/v73', c.me);
  if (await defenseHit73(c.db, burst, c.now, defenseMinute73) > 20) {
    await defenseReject73(c.db, c.now, 'copy');
  }
  // A short-lived HMAC also catches simultaneous sends and rapid withdraw /
  // repost loops without retaining a second copy of anyone's words.
  if (text.length >= 10) {
    const repeat = await gaKey(secret, 'quota/public-repeat/v73', c.me + '/' + action + '/' + text);
    if (await defenseHit73(c.db, repeat, c.now, 3 * defenseMinute73) > 7) {
      await defenseReject73(c.db, c.now, 'copy');
    }
  }
}

async function defenseReach73(db, secret, actor, now, rule, minutes, max, weight = 1) {
  const key = await gaKey(secret, 'quota/reach/v73/' + rule, actor);
  if (weight > max || await defenseHit73(db, key, now, minutes * defenseMinute73, weight) > max) {
    await defenseReject73(db, now, 'reach');
  }
}

async function defense73(c, input, env) {
  // Standalone legacy fixtures omit the account module and its secret.
  if (typeof gaSecret !== 'function' && !env?.GHAREEB_PEPPER) return;
  const fields = defenseFields73(input);
  if (fields.length) return defensePublic73(c, input, fields, await gaSecret(env));
  const { op, action } = input;
  const fresh = Date.parse(c.members.get(c.me).created_at) > c.now - 2 * ghDay;
  if (op === 'follow' && input.enabled === true) {
    const peer = ghId(input.member);
    if (!c.visible(peer) || peer === c.me || c.follows.some(r => r.actor === c.me && r.target === peer)) return;
    guard72(c, 'follow', peer);
    const secret = await gaSecret(env);
    await defenseReach73(c.db, secret, c.me, c.now, 'follows', 1, fresh ? 6 : 12);
    await defenseReach73(c.db, secret, c.me, c.now, 'follow-wave', 15, fresh ? 24 : 60);
  } else if ((op === 'inviteOpinion' && input.enabled === true) || (op === 'ties67' && action === 'request')) {
    const peer = ghId(input.member);
    if (!c.visible(peer) || peer === c.me) return;
    const mutual = c.follows.some(f => f.actor === c.me && f.target === peer) &&
      c.follows.some(f => f.target === c.me && f.actor === peer);
    if (!mutual) return;
    if (op === 'inviteOpinion') {
      if (c.rows.some(r => r.kind === 'extraInvite' && r.actor === c.me && r.target === peer &&
          r.scope === input.post && !r.data.withdrawn)) return;
    } else if (c.rows.some(r => r.kind === 'tiesLink' &&
      ((r.actor === c.me && r.target === peer) || (r.actor === peer && r.target === c.me)))) return;
    await defenseReach73(c.db, await gaSecret(env), c.me, c.now, 'invites', 5, fresh ? 8 : 20);
  } else if (op === 'ties67' && action === 'create' && input.mode === 'group' &&
      Array.isArray(input.audience) && input.audience.length > 0 && input.audience.length <= 80) {
    const id = ghId(input.id);
    if (c.rows.some(r => r.kind === 'tiesRoom' && r.actor === c.me && r.id === id)) return;
    const guests = new Set(input.audience.map(g => ghId(g?.member)));
    await defenseReach73(c.db, await gaSecret(env), c.me, c.now, 'groups', 5, fresh ? 12 : 80, guests.size);
  }
}

async function defenseDirect73(db, actor, payload, now, env) {
  if (typeof gaSecret !== 'function' && !env?.GHAREEB_PEPPER) return;
  if (payload.op !== 'send' || typeof payload.channel !== 'string') return;
  const peer = ghId(payload.member);
  // Check channel metadata only. Replies in an existing conversation,
  // including a retry after withdrawal, do not count as first contact.
  const pending = await db.prepare(dmPair72 +
    ' SELECT m.created_at FROM pair p JOIN g47_members m ON m.id=p.viewer ' +
    'WHERE p.channel=? AND NOT p.paused AND NOT EXISTS ' +
    '(SELECT 1 FROM g47_direct d WHERE d.channel=p.channel)'
  ).bind(actor, peer, now, payload.channel).first();
  if (!pending) return;
  const fresh = pending.created_at > now - 2 * ghDay;
  await defenseReach73(db, await gaSecret(env), actor, now, 'new-chats', 5, fresh ? 4 : 10);
}

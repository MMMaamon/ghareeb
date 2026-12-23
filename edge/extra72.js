// References never convey access. Resolve each one against the authenticated
// snapshot and check every intermediate turn, including across a quote.
const extraIntents72 = new Set([
  'careAsk', 'careUpdate', 'groundSplit', 'groundFollow', 'voiceLine', 'heardNote', 'heardAgain',
]);
const extraLenses72 = new Set(['everyday', 'difference', 'support', 'decision', 'retry']);
const extraHeard72 = mode => mode === 'heardNote' || mode === 'heardAgain';
const extraCare72 = row => row && !['listen', 'careAsk', 'careUpdate'].includes(row.intent);
const extraGround72 = row => row && !['listen', 'groundSplit', 'groundFollow'].includes(row.intent);
const extraMissing72 = () => ghFail('gh_missing', 404);

// Use the same visibility gate as an explicit link, without changing the
// standalone v71 query. Retain a bounded window for private references as
// well as the selected account's public pins and highlights.
function extraWindow72(sql) {
  return sql.replace('/* extra-window */', `OR e.id IN (
    SELECT scope FROM g72_items WHERE
      (kind IN ('extraPin','extraPick') AND (actor IN (?1,?2) OR parent=?3))
      OR (kind IN ('extraWatch','extraLater') AND actor=?1)
      OR (kind='extraInvite' AND (actor=?1 OR
        (target=?1 AND json_extract(data,'$.dismissed')=0)) AND json_extract(data,'$.withdrawn')=0)
    ORDER BY CASE kind WHEN 'extraPick' THEN 0 WHEN 'extraWatch' THEN 1 ELSE 2 END,
             created_at DESC LIMIT 240
  )`);
}

function extraPublish72(input, c) {
  if (input.op !== 'publish') return false;
  if (input.passage != null || extraIntents72.has(input.intent)) return true;
  if (c && c.rows.some(r => r.kind === 'extraPassage' && r.id === ghId(input.id))) ghFail('gh_invalid', 409);
  return false;
}

function extraIndex72(c) {
  const posts = new Map(), traces = new Map(), asked = new Set(), follows = new Map();
  const reported = new Map();
  for (const row of c.feed.posts) {
    posts.set(row.id, row);
    if (row.author_id === c.me && row.intent === 'careAsk') asked.add(row.reply_to ?? row.parent_id);
  }
  for (const row of c.follows) follows.set(row.actor + ':' + row.target, row.id);
  for (const row of c.reports) {
    if (!reported.has(row.post)) reported.set(row.post, new Set());
    reported.get(row.post).add(row.actor);
  }
  const channel = (a, b) => {
    const first = follows.get(a + ':' + b), second = follows.get(b + ':' + a);
    return first && second && first + ':' + second;
  };
  const previous = post => posts.get(post.reply_to ?? post.parent_id ?? post.quote_id);
  function resolve(id) {
    const path = [], people = new Set([c.me]);
    let post = posts.get(id);
    if (!post) return null;
    while (true) {
      if (!c.visible(post.author_id) || isHidden72(c, post.id) || post.reply_target_unavailable ||
          post.quote_unavailable || post.quote_hidden) return null;
      people.add(post.author_id);
      path.push(post);
      if (!post.parent_id && !post.quote_id) break;
      const target = previous(post);
      // Strict timestamps also rule out cycles without recursion.
      if (!target || !(target.created_at < post.created_at)) return null;
      if (post.parent_id && (post.kind !== 'reply' || target.topic !== post.topic ||
          (target.parent_id ?? target.id) !== post.parent_id)) return null;
      post = target;
    }
    if (c.blocks.length || reported.size) for (const member of people) {
      if (path.some(p => c.blocked(member, p.author_id) || reported.get(p.id)?.has(member))) return null;
    }
    return path;
  }
  function trace(id) {
    if (!traces.has(id)) traces.set(id, resolve(id));
    return traces.get(id);
  }
  function source(id) {
    if (!trace(id)) extraMissing72();
    return posts.get(id);
  }
  function allows(actor, target, id) {
    const path = trace(id);
    if (!path || actor === target || path[0].author_id === target ||
        !c.visible(actor) || !c.visible(target) || !channel(actor, target) ||
        c.blocked(actor, target) || privacy72(c, target).invites) return false;
    return path.every(post => post.intent !== 'listen' &&
      !c.blocked(actor, post.author_id) && !c.blocked(target, post.author_id) &&
      !reported.get(post.id)?.has(actor) && !reported.get(post.id)?.has(target));
  }
  function current(row) {
    return row.data.channel === channel(row.actor, row.target) &&
      row.data.written === posts.get(row.scope)?.created_at &&
      row.data.speaker === posts.get(row.scope)?.author_id && allows(row.actor, row.target, row.scope);
  }
  // Keep only the private references needed to revoke a whole path even
  // when the affected conversation is no longer in the caller's feed window.
  function links(id) {
    const path = trace(id);
    return {
      written: path[0].created_at,
      speaker: path[0].author_id,
      turns: path.map(p => p.id),
      people: [...new Set(path.map(p => p.author_id))],
    };
  }
  return { posts, source, trace, allows, current, links, previous, channel, asked };
}

// Mirror lib/data/passage.dart. JS string indices, like Dart's, use UTF-16.
// A sentence reply retains just the index into its immutable source.
function extraSegments72(body) {
  const parts = [];
  function append(raw) {
    let part = raw.trim();
    while (part.length > 160) {
      let cut = 160;
      while (cut > 0 && !/\s/.test(part[cut])) cut--;
      if (!cut) {
        cut = 160;
        while (cut < part.length && !/\s/.test(part[cut])) cut++;
      }
      if (cut === part.length) break;
      parts.push(part.slice(0, cut).trimEnd());
      part = part.slice(cut).trimStart();
    }
    if (part) parts.push(part);
  }
  const boundary = /(?:[.!?؟؛;…。！？]+[»”’)"'\]]*(?=\s|$)|[。！？؟؛]+|[\r\n\u2028\u2029]+)/gu;
  let from = 0;
  for (const match of body.matchAll(boundary)) {
    const end = match.index + match[0].length;
    append(body.slice(from, end));
    from = end;
  }
  append(body.slice(from));
  return parts;
}

function extraWords72(value, max) {
  const text = ghText(value, max);
  if ([...text].length < 6) ghFail('gh_invalid');
  if (/ftp\s*:/i.test(text)) ghFail('gh_contact');
  return text;
}

function extraBody72(raw, mode) {
  if (!['voiceLine', 'heardAgain', 'heardNote', 'groundSplit'].includes(mode)) return extraWords72(raw, 600);
  const body = extraWords72(raw, 1200);
  const parts = body.split('\n\n');
  if (parts.length !== 2 || parts.some(s => /[\r\n\u2028\u2029]/.test(s))) ghFail('gh_invalid');
  const max = mode === 'groundSplit' ? 299 : 300;
  const first = extraWords72(parts[0].trim(), mode === 'voiceLine' ? 240 : max);
  const second = extraWords72(parts[1].trim(), max);
  if (first === second || (extraHeard72(mode) &&
      first.replace(/\s+/g,' ') === second.replace(/\s+/g,' '))) ghFail('gh_invalid');
  return first + '\n\n' + second;
}

function extraCopies72(body, source) {
  const key = s => s.trim().replace(/\s+/g, ' ');
  const originals = new Set([source, ...source.split(/[\n\r\u2028\u2029]/)].map(key));
  return [body, ...body.split('\n\n')].some(s => originals.has(key(s)));
}

function extraValidate72(c, index, root, target, body, intent, passage) {
  const previous = index.previous(target);
  if (target.author_id === c.me) extraMissing72();
  if (passage != null) {
    if (!Number.isInteger(passage) || passage < 0 ||
        (intent != null && !ghReplyStyles.has(intent) && !ghEffects.has(intent)) ||
        (target.intent === 'listen' && intent != null && intent !== 'support')) ghFail('gh_invalid');
    const part = extraSegments72(target.body)[passage];
    if (!part || body === part || body === target.body) ghFail('gh_invalid');
    if (ghEffects.has(intent) && ghEffects.has(target.intent)) extraMissing72();
    return;
  }
  if (body === target.body) extraMissing72();
  switch (intent) {
    case 'careAsk':
      if (!extraCare72(target)) extraMissing72();
      break;
    case 'groundSplit':
      if (!extraGround72(target) || body.split('\n\n').includes(target.body)) extraMissing72();
      break;
    case 'careUpdate':
    case 'groundFollow': {
      const care = intent === 'careUpdate';
      if (!target.parent_id || target.intent !== (care ? 'careAsk' : 'groundSplit') ||
          previous?.author_id !== c.me || previous.body === body ||
          !(care ? extraCare72(previous) : extraGround72(previous)) ||
          (!care && target.body.split('\n\n').includes(body))) extraMissing72();
      break;
    }
    case 'voiceLine':
      if (root.intent === 'listen' || target.intent === 'listen' || target.intent === 'voiceLine' ||
          extraCopies72(body, target.body)) extraMissing72();
      break;
    case 'heardAgain':
    case 'heardNote': {
      // Only the author of A can acknowledge B's answer; only B can answer
      // that acknowledgment. Resolve A from B's actual target, not the root.
      const again = intent === 'heardAgain';
      const answer = again ? previous : target;
      if (!answer?.parent_id || extraHeard72(answer.intent) || root.intent === 'listen' ||
          (again && (target.intent !== 'heardNote' || answer.author_id !== c.me ||
            extraCopies72(body, answer.body))) || extraCopies72(body, target.body)) extraMissing72();
      const original = index.previous(answer);
      if (original?.author_id !== (again ? target.author_id : c.me) || original.intent === 'listen') {
        extraMissing72();
      }
      break;
    }
    default: ghFail('gh_invalid');
  }
}

async function extraWriteReply72(c, input, index) {
  const id = ghId(input.id), parent = ghId(input.parent), reply = input.replyTo == null ? null : ghId(input.replyTo);
  const { topic } = input, intent = input.intent ?? null, passage = input.passage ?? null;
  if (input.quoteId != null || input.kind !== 'reply' || !ghTopics.has(topic) ||
      (extraHeard72(intent) && !reply)) ghFail('gh_invalid');
  const body = extraBody72(input.body, intent);
  const target = index.source(reply ?? parent), root = index.source(parent);
  if (root.parent_id || root.topic !== topic || target.topic !== topic ||
      (reply && (target.parent_id !== parent || target.kind !== 'reply'))) extraMissing72();
  extraValidate72(c, index, root, target, body, intent, passage);
  const old = await c.db.prepare('SELECT * FROM g47_entries WHERE id=?').bind(id).first();
  if (old) {
    const marker = c.rows.find(r => r.kind === 'extraPassage' && r.id === id && r.actor === c.me);
    if (old.author_id !== c.me || old.kind !== 'reply' || old.intent !== intent ||
        old.parent_id !== parent || old.reply_to !== reply || old.topic !== topic || old.body !== body ||
        (marker?.data.index ?? null) !== passage) ghFail('gh_invalid', 409);
    return;
  }
  guard72(c, 'reply', target.author_id);
  if (extraIntents72.has(intent) || ghEffects.has(intent)) {
    const existing = await c.db.prepare('SELECT intent FROM g47_entries WHERE author_id=? AND parent_id=? ' +
      'AND reply_to IS ? AND body IS NOT NULL').bind(c.me, parent, reply).all();
    if (existing.results.some(r => ghEffects.has(intent) ? ghEffects.has(r.intent) : r.intent === intent)) {
      ghFail('gh_duplicate', 409);
    }
  }
  const recent = await c.db.prepare(ghReplyQuota).bind(c.me, c.now - ghDay).first();
  if (Object.values(recent)[0] >= 180) ghFail('gh_limit', 429);
  const created = Math.max(c.now, Date.parse(target.created_at) + 1);
  // Recheck a concurrent withdrawal, block or quota change in the batch.
  // A failed check aborts the batch (author_id is NOT NULL), so the marker
  // and the removal of a personal reminder never commit without the reply.
  const sql = ghScope + ' INSERT INTO g47_entries ' +
    '(id,author_id,topic,kind,body,intent,parent_id,reply_to,created_at) ' +
    'VALUES (?,CASE WHEN (' + ghReplyQuota + ') < 180 AND EXISTS (' +
    'SELECT 1 FROM g47_entries root, g47_entries target WHERE root.id=? AND target.id=? AND ' +
    ghVisible('root') + ' AND ' + ghVisible('target') + ') THEN ?1 END,?,?,?,?,?,?,?)';
  c.write(c.db.prepare(sql).bind(c.me, id, c.me, c.now - ghDay, parent, target.id, topic,
    'reply', body, intent, parent, reply, created));
  if (passage != null) {
    c.save({ kind: 'extraPassage', id, actor: c.me, target: target.author_id, scope: target.id, parent,
      data: { index: passage, written: target.created_at }, created_at: created, updated_at: created });
  }
  if (intent === 'careAsk') {
    const later = c.rows.find(r => r.kind === 'extraLater' && r.actor === c.me && r.scope === target.id);
    if (later) c.remove(later.kind, later.id);
  }
}

function extraPin72(c, input, index) {
  const root = ghId(input.root), reply = ghId(input.reply);
  if (index.posts.get(root)?.author_id !== c.me) ghFail('gh_forbidden', 403);
  const old = c.rows.find(r => r.kind === 'extraPin' && r.id === root && r.actor === c.me);
  const current = old && index.trace(old.scope) ? old.scope : null;
  if (input.previous !== current) extraMissing72();
  if (!input.enabled) {
    if (current !== reply) extraMissing72();
    c.remove(old.kind, root);
    return;
  }
  guard72(c, 'publish');
  const turn = index.source(reply);
  if (index.source(root).parent_id || turn.parent_id !== root || turn.kind !== 'reply' ||
      turn.author_id === c.me) extraMissing72();
  c.save({ kind: 'extraPin', id: root, actor: c.me, target: turn.author_id, parent: root,
    scope: reply, data: index.links(reply) });
}

function extraWatch72(c, input, index) {
  const post = ghId(input.post), choice = input.choice ?? 'follow';
  const mine = c.rows.filter(r => r.kind === 'extraWatch' && r.actor === c.me);
  const old = mine.find(r => r.scope === post);
  if ('previous' in input && input.previous !== (old ? ghDate(old.updated_at) : null)) extraMissing72();
  if (choice === 'follow' && !input.enabled) {
    if (old) c.remove(old.kind, old.id);
    return;
  }
  const turn = index.source(post);
  if (!turn.parent_id || turn.kind !== 'reply') extraMissing72();
  if (choice === 'mute') {
    if (!old || old.data.written !== turn.created_at) extraMissing72();
    if (old.data.muted !== input.enabled) {
      c.save({ ...old, data: { ...old.data, muted: input.enabled },
        updated_at: Math.max(c.now, old.updated_at + 1) });
    }
    return;
  }
  if (choice !== 'follow') ghFail('gh_invalid');
  if (old) return;
  if (mine.length >= 80) ghFail('gh_limit', 429);
  const created = Math.max(c.now, Date.parse(turn.created_at) + 1);
  // Keep the speaker out of the recipient field. Subscribing to an answer
  // and setting a personal reminder must not trigger a pulse for its author.
  c.save({ kind: 'extraWatch', id: crypto.randomUUID(), actor: c.me,
    scope: post, parent: turn.parent_id, created_at: created, updated_at: created,
    data: { ...index.links(post), replyTo: turn.reply_to, muted: false } });
}

function extraLater72(c, input, index) {
  const post = ghId(input.post);
  const old = c.rows.find(r => r.kind === 'extraLater' && r.actor === c.me && r.scope === post);
  if (!input.enabled) {
    if (old) c.remove(old.kind, old.id);
    return;
  }
  const target = index.source(post);
  if (target.author_id === c.me || !extraCare72(target) || index.asked.has(post)) extraMissing72();
  if (!old) {
    c.save({ kind: 'extraLater', id: crypto.randomUUID(), actor: c.me,
      scope: post, parent: target.parent_id ?? post, data: index.links(post) });
  }
}

const extraPickOrder72 = (a,b) => a.actor.localeCompare(b.actor) ||
  a.data.position - b.data.position || a.created_at - b.created_at;

function extraCurate72(c, input, index) {
  if ('author' in input && input.author !== c.me) ghFail('gh_session', 403);
  const mine = c.rows.filter(r => r.kind === 'extraPick' && r.actor === c.me).sort(extraPickOrder72);
  if (input.op === 'orderPicks') {
    if (!Array.isArray(input.posts)) ghFail('gh_invalid');
    const ids = input.posts.map(ghId);
    const present = mine.filter(r => index.trace(r.scope));
    if (ids.length !== present.length || new Set(ids).size !== present.length) ghFail('gh_invalid');
    ids.forEach((id, position) => {
      const row = present.find(r => r.id === id);
      if (!row) ghFail('gh_invalid');
      c.save({ ...row, data: { ...row.data, position } });
    });
    return;
  }
  const post = ghId(input.post);
  if (index.posts.get(post)?.author_id !== c.me) extraMissing72();
  const old = mine.find(r => r.id === post);
  if (input.op === 'unpick') {
    if (old) c.remove(old.kind, old.id);
    return;
  }
  guard72(c, 'publish');
  const turn = index.source(post), lens = input.lens;
  if (!extraLenses72.has(lens) || (input.note != null && typeof input.note !== 'string')) ghFail('gh_invalid');
  const note = input.note?.trim() ? extraWords72(input.note.trim(), 180) : '';
  if (note === turn.body) ghFail('gh_invalid');
  if (!old && mine.length >= 3) ghFail('gh_limit', 429);
  const position = old?.data.position ?? ((mine.at(-1)?.data.position ?? -1) + 1);
  c.save({ kind: 'extraPick', id: post, actor: c.me, scope: post, parent: turn.parent_id ?? post,
    created_at: old?.created_at ?? c.now, data: { ...index.links(post), position, lens, note } });
}

function extraInvite72(c, input, index) {
  const invitations = c.rows.filter(r => r.kind === 'extraInvite');
  if (input.op === 'dismissOpinion') {
    const id = ghId(input.id);
    const item = invitations.find(r => r.id === id && r.target === c.me);
    if (!item || item.data.withdrawn || !index.current(item)) extraMissing72();
    c.save({ ...item, data: { ...item.data, dismissed: true } });
    c.notify.delete(item.actor);
    return;
  }
  const post = ghId(input.post), target = ghId(input.member);
  if (target === c.me) ghFail('gh_invalid');
  const old = invitations.find(r => r.actor === c.me && r.target === target && r.scope === post);
  if (!input.enabled) {
    if (old) c.save({ ...old, data: { ...old.data, withdrawn: true } });
    return;
  }
  if (!index.allows(c.me, target, post)) extraMissing72();
  guard72(c, 'inviteOpinion', target);
  if (old && index.current(old)) {
    // A retry or cancellation never changes the watermark, or overrides
    // the recipient's private dismissal.
    c.save({ ...old, data: { ...old.data, withdrawn: false } });
    return;
  }
  if (invitations.filter(r => r.actor === c.me && r.target === target &&
      r.created_at > c.now - 60000).length >= 4) ghFail('gh_slow', 429);
  const turn = index.source(post);
  if (old) c.remove(old.kind, old.id);
  const created = Math.max(c.now, Date.parse(turn.created_at) + 1);
  c.save({ kind: 'extraInvite', id: crypto.randomUUID(), actor: c.me, target, scope: post,
    parent: turn.parent_id ?? post, created_at: created, updated_at: created,
    data: { ...index.links(post), channel: index.channel(c.me, target),
      withdrawn: false, dismissed: old?.data.dismissed === true } });
}

async function extraAction72(c, input) {
  if ('viewer' in input && input.viewer !== c.me) ghFail('gh_session', 403);
  if (['post69', 'watch71', 'later', 'inviteOpinion'].includes(input.op) &&
      typeof input.enabled !== 'boolean') ghFail('gh_invalid');
  const index = extraIndex72(c);
  switch (input.op) {
    case 'publish': return extraWriteReply72(c, input, index);
    case 'watch71': return extraWatch72(c, input, index);
    case 'post69': return extraPin72(c, input, index);
    case 'later': return extraLater72(c, input, index);
    case 'pick':
    case 'unpick':
    case 'orderPicks': return extraCurate72(c, input, index);
    case 'inviteOpinion':
    case 'dismissOpinion': return extraInvite72(c, input, index);
    default: ghFail('gh_invalid');
  }
}

function extraPrune72(c, input) {
  const member = typeof input.member === 'string' ? input.member.toLowerCase() : null;
  const post = typeof input.post === 'string' ? input.post.toLowerCase() : null;
  for (const row of c.rows) {
    if (row.kind === 'extraPassage') {
      if (input.op === 'withdraw' && row.id === post && row.actor === c.me) c.remove(row.kind, row.id);
      continue;
    }
    if (!row.kind.startsWith('extra') || !row.data.turns) continue;
    const invite = row.kind === 'extraInvite';
    const includes = id => id === row.actor || (invite && id === row.target) || row.data.people.includes(id);
    const lost = (input.op === 'block' && input.enabled && includes(member) && includes(c.me)) ||
      (input.op === 'follow' && !input.enabled && invite &&
        ((row.actor === c.me && row.target === member) || (row.actor === member && row.target === c.me))) ||
      (['withdraw', 'unlink', 'report'].includes(input.op) && row.data.turns.includes(post) &&
        (input.op !== 'report' || includes(c.me)));
    if (!lost) continue;
    if (invite && !['withdraw', 'unlink'].includes(input.op)) {
      if (!row.data.withdrawn) c.save({ ...row, data: { ...row.data, withdrawn: true } });
    } else {
      c.remove(row.kind, row.id);
    }
  }
}

function extraProjectLinks72(c, index) {
  const detached = new Set(), passages = new Map();
  for (const row of c.rows) {
    if (row.kind === 'extraPassage') passages.set(row.id, row);
  }
  for (const post of c.feed.posts) {
    const marker = passages.get(post.id);
    if (!marker && !extraIntents72.has(post.intent)) continue;
    const target = index.previous(post);
    if (target && index.trace(post.id) && (!marker || (marker.actor === post.author_id &&
        marker.parent === post.parent_id && marker.scope === target.id && marker.target === target.author_id &&
        marker.data.written === target.created_at && Number.isInteger(marker.data.index) &&
        marker.data.index >= 0 && extraSegments72(target.body)[marker.data.index]))) {
      if (marker) post.passage = marker.data.index;
      continue;
    }
    detached.add(post.id);
    post.reply_target_unavailable = true;
    delete post.reply_to;
    delete post.passage;
    if (extraHeard72(post.intent) || post.intent === 'voiceLine') post.intent = null;
  }
  for (const post of c.feed.posts) {
    if (post.quote_id && detached.has(post.quote_id)) {
      post.quote_unavailable = true;
      delete post.quote_id;
      detached.add(post.id);
    }
  }
  c.feed.activity = c.feed.activity.filter(a => !detached.has(a.id));
}

function extraBranches72(c, index) {
  const watched = c.feed.watch71;
  if (!Object.keys(watched).length) return;
  const existing = new Set(c.feed.activity.map(e => e.id));
  for (const post of c.feed.posts) {
    if (!post.reply_to || post.author_id === c.me || existing.has(post.id) ||
        index.previous(post)?.author_id === c.me || !index.trace(post.id)) continue;
    for (let next = index.previous(post); next?.parent_id; next = index.previous(next)) {
      const branch = watched[next.id];
      if (branch && branch.created_at < post.created_at) {
        c.feed.activity.push({ id: post.id, post: post.id, actor: post.author_id, branch: next.id,
          kind: 'branch71', created_at: post.created_at });
        break;
      }
    }
  }
}

function extraView72(c) {
  const index = extraIndex72(c), f = c.feed;
  extraProjectLinks72(c, index);
  f.pickSources = f.posts.filter(p => p.author_id === c.me && index.trace(p.id)).map(p => p.id);
  f.post69 = {};
  f.watch71 = {};
  f.opinionInvites = [];
  const later = [], picks = [];
  for (const row of c.rows) {
    const { kind, actor, target, scope, data } = row;
    if (kind === 'extraInvite') {
      if (data.withdrawn || (actor !== c.me && (target !== c.me || data.dismissed)) || !index.current(row)) continue;
      const invite = { id: row.id, actor, member: target, post: scope, created_at: ghDate(row.created_at) };
      f.opinionInvites.push(invite);
      if (target === c.me) f.activity.push({ id: row.id, actor, post: scope,
        kind: 'opinion', created_at: invite.created_at });
      continue;
    }
    if (!['extraPick', 'extraPin', 'extraLater', 'extraWatch'].includes(kind) ||
        (actor !== c.me && (kind === 'extraLater' || kind === 'extraWatch'))) continue;
    const turn = index.posts.get(scope);
    if (!turn || (turn.parent_id ?? turn.id) !== row.parent || data.written !== turn.created_at ||
        data.speaker !== turn.author_id || !index.trace(scope)) continue;
    if (kind === 'extraPick') {
      if (turn.author_id === actor && extraLenses72.has(data.lens)) picks.push(row);
      continue;
    }
    if (kind === 'extraPin' && turn.parent_id === row.id && target === turn.author_id && actor !== target &&
        index.posts.get(row.id)?.author_id === actor) {
      f.post69[row.id] = scope;
    } else if (kind === 'extraWatch' && turn.parent_id && data.replyTo === turn.reply_to &&
        row.created_at > Date.parse(turn.created_at) && row.updated_at >= row.created_at) {
      f.watch71[scope] = { actor, created_at: ghDate(row.created_at), changed: ghDate(row.updated_at),
        muted: data.muted === true };
    } else if (kind === 'extraLater' && turn.author_id !== actor && extraCare72(turn) && !index.asked.has(scope)) {
      later.push(row);
    }
  }
  f.picks = picks.sort(extraPickOrder72).map(r => ({ post: r.scope, author: r.actor,
    lens: r.data.lens, note: r.data.note, created_at: ghDate(r.created_at) }));
  f.later = later.sort((a, b) => b.created_at - a.created_at).map(r => r.scope);
  f.opinionInvites.sort((a, b) => b.created_at.localeCompare(a.created_at));
  extraBranches72(c, index);
}

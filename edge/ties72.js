// Group titles and shared notes are screened by the server. Group chat
// uses the browser vault and an individual encrypted copy per joined member.
// Existing plaintext chat is read-only, marked legacy, and never re-broadcast.
function tiesRoster73(room, guests) {
  return [room.actor, ...[...guests.values()].filter(g => g.joined).map(g => g.member)];
}

function tiesKeys73(db, ids) {
  return db.prepare(`SELECT m.id AS member,a.pub FROM g47_members m
    JOIN g48_accounts a ON a.id=m.account_key
    WHERE m.id IN (SELECT value FROM json_each(?))
      AND a.pub IS NOT NULL AND a.wrapped IS NOT NULL`).bind(JSON.stringify([...ids]));
}

function tiesBox73(value) {
  // UTF-8, at most 600 code points, plus the vault's nonce and tag.
  return typeof value === 'string' && value.length >= 58 && value.length <= 4856 &&
    value.length % 2 === 0 && /^[0-9a-f]+$/.test(value);
}

function tiesEnvelope73(input, roster, epoch) {
  if (!Array.isArray(input.boxes) || Object.keys(input).some(k =>
    !['viewer','op','action','room','id','epoch','reply','boxes'].includes(k))) ghFail('gh_invalid');
  if (ghId(input.epoch) !== epoch || input.boxes.length !== roster.length) ghFail('gh_key', 409);
  const copies = new Map(), seen = new Set();
  for (const item of input.boxes) {
    const member = ghId(item?.member);
    if (Object.keys(item).length !== 2 || !tiesBox73(item.box) ||
        seen.has(item.box) || copies.has(member) || item.box.length !== input.boxes[0].box.length) {
      ghFail('gh_invalid');
    }
    if (!roster.includes(member)) ghFail('gh_key', 409);
    copies.set(member, item.box);
    seen.add(item.box);
  }
  return copies;
}

// Public keys and encrypted copies are accessible only within an accepted
// group. Fetch only MY copies, never the other participants' payloads.
async function tiesPrivate73(c, groups) {
  if (!groups.length) return;
  const people = new Set(groups.flatMap(r => r.members));
  const [keys, parcels] = await c.db.batch([
    tiesKeys73(c.db, people),
    c.db.prepare(`SELECT parent,scope,actor,json_extract(data,'$.box') AS box FROM g72_items
      WHERE kind='tiesParcel' AND target=? AND scope IN (SELECT value FROM json_each(?))`)
      .bind(c.me, JSON.stringify(groups.map(r => r.id))),
  ]);
  const byMember = new Map(keys.results.map(item => [item.member, item]));
  const byLine = new Map(parcels.results.map(item => [item.parent, item]));
  for (const room of groups) {
    room.keys = room.members.map(id => byMember.get(id)).filter(Boolean);
    const shown = new Set();
    room.lines = room.lines.filter(line => {
      if (line.reply && !shown.has(line.reply)) return false;
      if (!line.legacy) {
        const item = byLine.get(line.id);
        if (!item || item.actor !== line.actor || item.scope !== room.id || !tiesBox73(item.box)) return false;
        line.box = item.box;
      }
      shown.add(line.id);
      return true;
    });
  }
}

function tiesFlag72(value) {
  if (typeof value !== 'boolean') ghFail('gh_invalid');
  return value;
}

function tiesText72(value, max) {
  try {
    const text = ghText(value, max);
    return value === text ? text : null;
  } catch (_) {
    return null;
  }
}

function tiesRows72(c) {
  const outgoing = new Map(c.follows.map(f => [f.actor + ':' + f.target, f.id]));
  const channel = (a, b) => {
    if (a === b || !c.members.has(a) || !c.members.has(b) || c.blocked(a, b)) return null;
    const x = outgoing.get(a + ':' + b), y = outgoing.get(b + ':' + a);
    return x && y ? (a < b ? x + ':' + y : y + ':' + x) : null;
  };
  const links = new Map(), rooms = new Map(), messages = new Map();
  const key = (a, b) => a < b ? a + ':' + b : b + ':' + a;
  const pair = (a, b) => links.get(key(a, b));
  const close = (row, who) => row.data[who === row.actor ? 'mine' : 'theirs'] === true;
  for (const row of c.rows) {
    if (row.kind === 'tiesLink') {
      const epoch = channel(row.actor, row.target);
      if (epoch && epoch === row.data.channel && typeof row.data.ok === 'boolean') {
        links.set(key(row.actor, row.target), row);
      }
    } else if (row.kind === 'tiesLine') {
      if (!messages.has(row.scope)) messages.set(row.scope, []);
      messages.get(row.scope).push(row);
    } else if (row.kind === 'tiesRoom') {
      rooms.set(row.id, row);
    }
  }

  // The exact accepted link, not just the participant IDs, grants access.
  // A renewed mutual follow cannot reopen a shared note or prior discussion.
  function access(room) {
    const audience = new Map();
    const {mode, guests} = room.data;
    if (!c.members.has(room.actor) || !Array.isArray(guests) ||
        !['friends', 'close', 'group'].includes(mode)) return audience;
    for (const item of guests) {
      if (!item || typeof item.joined !== 'boolean') continue;
      const link = pair(room.actor, item.member);
      if (!link || !link.data.ok || link.id !== item.link ||
          (mode === 'close' && !close(link, room.actor))) continue;
      audience.set(item.member, item);
    }
    if (mode === 'group') {
      for (const b of c.blocks) {
        if (audience.has(b.target)) audience.delete(b.actor);
      }
    }
    return audience;
  }

  function lines(room, guests) {
    const shown = new Map();
    // Existing members retain v72 history. New grants have an exclusive
    // boundary, even if join and send share the same wall-clock timestamp.
    const since = guests.get(c.me)?.after ?? 0;
    const latest = Math.max(0, ...[...guests.values()].filter(g => g.joined).map(g => g.after ?? 0));
    const items = (messages.get(room.id) ?? []).slice().sort((a, b) => a.created_at - b.created_at);
    for (const row of items) {
      if (row.data.epoch !== room.data.epoch || !room.data.epoch ||
          (row.actor !== room.actor && !guests.get(row.actor)?.joined) ||
          row.created_at <= since || (row.parent != null && !shown.has(row.parent))) continue;
      const legacy = row.data.keyEpoch == null;
      if (legacy && !tiesText72(row.data.body, 600)) continue;
      shown.set(row.id, {
        id: row.id, actor: row.actor, at: ghDate(row.created_at),
        canReply: row.created_at > latest,
        ...(legacy ? {legacy: true, body: row.data.body} : {epoch: row.data.keyEpoch}),
        ...(row.parent ? {reply: row.parent} : {}),
      });
    }
    return shown;
  }
  return {channel, pair, close, rooms, messages, access, lines, revoked: []};
}

function tiesDropLines72(c, ids, index) {
  // A removal may take an entire reply tree with it. Keep these deletes
  // inside the same guarded batch even for a full group.
  if (index.revoked.length) {
    c.write(c.db.prepare(`DELETE FROM g72_items WHERE kind='tiesParcel' AND (scope,target) IN
      (SELECT json_extract(value,'$[0]'),json_extract(value,'$[1]') FROM json_each(?))`)
      .bind(JSON.stringify(index.revoked)));
  }
  if (!ids.size) return;
  c.write(c.db.prepare(`DELETE FROM g72_items WHERE
    (kind='tiesLine' AND id IN (SELECT value FROM json_each(?1))) OR
    (kind='tiesParcel' AND parent IN (SELECT value FROM json_each(?1)))`)
    .bind(JSON.stringify([...ids])));
}

function tiesCascade72(messages, removed, actor) {
  const children = new Map(), queue = [];
  for (const line of messages) {
    if (removed.has(line.id) || line.actor === actor) queue.push(line.id);
    if (!children.has(line.parent)) children.set(line.parent, []);
    children.get(line.parent).push(line.id);
  }
  while (queue.length) {
    const current = queue.pop();
    removed.add(current);
    for (const child of children.get(current) ?? []) {
      if (!removed.has(child)) queue.push(child);
    }
  }
}

function tiesNotify72(c, room, joinedOnly = false) {
  c.notify.add(room.actor);
  for (const guest of room.data.guests) {
    if (!joinedOnly || guest.joined) c.notify.add(guest.member);
  }
}

function tiesCut72(c, index, room, who, removed) {
  // Collect recipients before altering the audience. Otherwise removed
  // participants can keep seeing a stale room until they next refresh.
  if (room.actor === who || room.data.mode === 'group') tiesNotify72(c, room);
  else c.notify.add(who);
  const guests = room.data.guests.filter(g => g.member !== who);
  const lines = index.messages.get(room.id) ?? [];
  if (room.actor === who || !guests.length) {
    c.remove('tiesRoom', room.id);
    for (const line of lines) removed.add(line.id);
  } else {
    const data = {...room.data, guests};
    if (data.mode === 'group' && room.data.guests.some(g => g.member === who && g.joined)) {
      data.keyEpoch = crypto.randomUUID();
      index.revoked.push([room.id, who]);
    }
    c.save({...room, data});
    tiesCascade72(lines, removed, who);
  }
}

// Called in the same transaction as unfollow/block or friendship removal.
// On a guest-to-guest block the blocker leaves. A later unblock must never
// re-enrol them or restore their messages and the replies quoting them.
function tiesRevoke72(c, otherId, blocking) {
  const index = tiesRows72(c), removed = new Set();
  for (const row of c.rows) {
    if (row.kind === 'tiesLink' && (
        (row.actor === c.me && row.target === otherId) ||
        (row.actor === otherId && row.target === c.me))) c.remove(row.kind, row.id);
  }
  for (const room of index.rooms.values()) {
    if (!Array.isArray(room.data.guests)) continue;
    const has = id => room.data.guests.some(g => g.member === id);
    if (room.actor === c.me && has(otherId)) {
      tiesCut72(c, index, room, otherId, removed);
    } else if ((room.actor === otherId && has(c.me)) ||
               (blocking && room.data.mode === 'group' && has(c.me) && has(otherId))) {
      tiesCut72(c, index, room, c.me, removed);
    }
  }
  tiesDropLines72(c, removed, index);
}

// The actor FK covers the departing member's records, but their membership
// and quotes can also be stored by others. Remove them in the closing batch.
function tiesErase72(c) {
  const index = tiesRows72(c), removed = new Set();
  for (const row of c.rows) {
    if (row.kind === 'tiesLink' && (row.actor === c.me || row.target === c.me)) {
      c.remove(row.kind, row.id);
    } else if (row.kind === 'dailyPrefs' && row.actor !== c.me && row.data.muted?.includes(c.me)) {
      const muted = row.data.muted.filter(member => member !== c.me);
      c.save({...row, data: {...row.data, muted}});
    } else if (row.actor === c.me && ['dailyNote', 'dailyAvatar', 'dailyPrefs'].includes(row.kind)) {
      c.remove(row.kind, row.id);
    }
  }
  for (const room of index.rooms.values()) {
    if (room.actor === c.me || room.data.guests.some(g => g.member === c.me)) {
      tiesCut72(c, index, room, c.me, removed);
    }
  }
  tiesDropLines72(c, removed, index);
}

function tiesExpire72(c) {
  const cutoff = c.now - ghDay;
  if (!c.rows.some(r => r.kind === 'dailyNote' && r.data.start <= cutoff)) return;
  // Match on the original timestamp so a replacement is safe in either
  // execution order. The view also filters expired notes before any cleanup.
  c.write(c.db.prepare("DELETE FROM g72_items WHERE kind='dailyNote' AND json_extract(data,'$.start')<=?")
    .bind(cutoff));
}

async function tiesView72(c) {
  const {me, feed} = c;
  const peers = [], rooms = [], notes = [];
  let pending = 0;
  const index = tiesRows72(c);
  const preferences = c.rows.find(r => r.kind === 'dailyPrefs' && r.actor === me)?.data ?? {};
  const muted = new Set((preferences.muted ?? []).filter(x => c.visible(x)));
  const topics = (preferences.topics ?? []).filter(x => ghTopics.has(x));
  const avatars = new Map(c.rows.filter(r => r.kind === 'dailyAvatar').map(r => [r.actor, r.data.avatar]));
  function decorate(profile) {
    const avatar = avatars.get(profile.id);
    if (Number.isInteger(avatar) && avatar >= 0 && avatar < ghAliases.length) {
      profile.alias_avatar ??= profile.avatar;
      profile.avatar = avatar;
    }
  }
  for (const p of c.members.values()) decorate(p);
  for (const p of [feed.me, ...feed.members, ...feed.blocked]) decorate(p);
  const known = new Set([me, ...feed.members.map(m => m.id)]);
  function include(id) {
    if (!known.has(id) && c.visible(id) && c.members.has(id)) {
      feed.members.push(c.members.get(id));
      known.add(id);
    }
  }
  for (const id of muted) include(id);
  for (const member of feed.mutual) {
    if (!index.channel(me, member)) continue;
    const edge = index.pair(me, member);
    const state = !edge ? 'none' : edge.data.ok ? 'friend' : edge.actor === me ? 'sent' : 'received';
    if (state === 'received') pending++;
    peers.push({member, state, ...(edge ? {link: edge.id} : {}),
      ...(state === 'friend' ? {close: index.close(edge, me)} : {})});
  }
  for (const room of index.rooms.values()) {
    const owner = room.actor, group = room.data.mode === 'group';
    if (owner !== me && !c.visible(owner)) continue;
    const guests = index.access(room);
    const self = guests.get(me);
    if (!guests.size || (owner !== me && !self)) continue;
    const text = tiesText72(room.data.text, group ? 48 : 600);
    if (!text) continue;
    include(owner);
    const projected = {
      id: room.id, owner, text, at: ghDate(room.created_at),
      mode: group || owner === me ? room.data.mode : 'friends',
    };
    if (group) {
      projected.invited = self?.joined === false;
      projected.members = tiesRoster73(room, guests);
      if (projected.members.some(id => id !== me && !c.visible(id))) continue;
      for (const id of projected.members) include(id);
      if (projected.invited) pending++;
      else {
        projected.epoch = room.data.keyEpoch ?? room.data.epoch;
        projected.lines = [...index.lines(room, guests).values()];
      }
    }
    rooms.push(projected);
  }
  for (const row of c.rows) {
    if (row.kind !== 'dailyNote' || (row.actor !== me && !c.visible(row.actor)) ||
        muted.has(row.actor) || !Number.isSafeInteger(row.data.start) ||
        row.data.start > c.now || row.data.start <= c.now - ghDay ||
        !tiesText72(row.data.body, 240)) continue;
    include(row.actor);
    notes.push({member: row.actor, id: row.data.id, start: row.data.start, body: row.data.body});
  }
  await tiesPrivate73(c, rooms.filter(r => r.mode === 'group' && !r.invited));
  rooms.sort((a, b) => b.at.localeCompare(a.at));
  notes.sort((a, b) => b.start - a.start);
  feed.ties67 = {peers, rooms, pending};
  feed.daily67 = {notes, muted: [...muted], topics};
}

function dailyAction72(c, input) {
  const me = c.me;
  if (input.op === 'avatar69') {
    if (!Number.isInteger(input.avatar) || input.avatar < 0 ||
        input.avatar >= ghAliases.length) ghFail('gh_invalid');
    c.save({kind: 'dailyAvatar', id: me, actor: me, data: {avatar: input.avatar}});
    return;
  }
  if (input.task === 'post' || input.task === 'delete') {
    const existing = c.rows.find(r => r.kind === 'dailyNote' && r.actor === me && r.data.start > c.now - ghDay);
    if (input.task === 'delete') {
      if (existing?.data.id !== ghId(input.id)) ghFail('gh_missing', 404);
      c.remove('dailyNote', me);
      return;
    }
    guard72(c, 'publish');
    const body = ghText(input.body, 240);
    if ([...body].length < 6) ghFail('gh_invalid');
    if (existing) ghFail('gh_taken', 409);
    c.save({kind: 'dailyNote', id: me, actor: me,
      data: {body, start: c.now, id: crypto.randomUUID()}});
    return;
  }
  const prefs = c.rows.find(r => r.kind === 'dailyPrefs' && r.actor === me)?.data ?? {};
  const prop = input.task === 'topic' ? 'topics' : 'muted';
  let value;
  if (input.task === 'topic') {
    value = input.topic;
    if (!ghTopics.has(value)) ghFail('gh_invalid');
  } else if (input.task === 'mute') {
    value = ghId(input.member);
    if (value === me || !c.visible(value)) ghFail('gh_missing', 404);
  } else ghFail('gh_invalid');
  const set = new Set(prefs[prop] ?? []);
  if (tiesFlag72(input.enabled)) set.add(value);
  else set.delete(value);
  c.save({kind: 'dailyPrefs', id: me, actor: me, data: {...prefs, [prop]: [...set]}});
}

async function tiesAction72(c, input) {
  if (input.op === 'daily67' || input.op === 'avatar69') return dailyAction72(c, input);
  if (input.op !== 'ties67') ghFail('gh_invalid');
  const {me} = c;
  const verb = input.action;
  const index = tiesRows72(c);
  if (!['remove', 'leave', 'withdraw'].includes(verb)) guard72(c, 'send');
  if (['request', 'accept', 'remove', 'close'].includes(verb)) {
    const member = ghId(input.member);
    const channel = index.channel(me, member);
    if (!channel || !c.visible(member)) ghFail('gh_missing', 404);
    const edge = index.pair(me, member);
    if (verb === 'request') {
      if (!edge) c.save({kind: 'tiesLink', id: crypto.randomUUID(), actor: me, target: member,
        data: {channel, ok: false, mine: false, theirs: false}});
      return;
    }
    if (!edge || edge.id !== ghId(input.link)) ghFail('gh_missing', 404);
    if (verb === 'remove') return tiesRevoke72(c, member, false);
    if (verb === 'accept') {
      if (edge.target !== me) ghFail('gh_forbidden', 403);
      c.save({...edge, data: {...edge.data, ok: true}});
      return;
    }
    if (!edge.data.ok) ghFail('gh_forbidden', 403);
    const enabled = tiesFlag72(input.enabled);
    c.save({...edge, data: {...edge.data, [edge.actor === me ? 'mine' : 'theirs']: enabled}});
    // This choice is private. Only signal the other member if it revokes
    // access to a share they already have.
    c.notify.delete(member);
    if (!enabled) {
      for (const room of index.rooms.values()) {
        if (room.actor === me && room.data.mode === 'close' &&
            room.data.guests.some(g => g.member === member)) {
          tiesCut72(c, index, room, member, new Set());
        }
      }
    }
    return;
  }
  if (verb === 'create') {
    const id = ghId(input.id), mode = input.mode;
    if (!['group', 'friends', 'close'].includes(mode) || !Array.isArray(input.audience) ||
        !input.audience.length || input.audience.length > 80) ghFail('gh_invalid');
    const group = mode === 'group';
    const text = ghText(input.text, group ? 48 : 600);
    const audience = new Map();
    for (const raw of input.audience) {
      const member = ghId(raw?.member), link = ghId(raw.link);
      const edge = index.pair(me, member);
      if (member === me || !c.visible(member) || !edge?.data.ok || edge.id !== link ||
          (mode === 'close' && !index.close(edge, me)) ||
          (group && [...audience.keys()].some(id => c.blocked(id, member)))) ghFail('gh_missing', 404);
      audience.set(member, {member, link, joined: !group});
    }
    const guests = [...audience.values()];
    const old = index.rooms.get(id);
    if (old) {
      if (old.actor === me && old.data.mode === mode && old.data.text === text &&
          old.data.guests.length === guests.length &&
          old.data.guests.every(g => audience.get(g.member)?.link === g.link)) return;
      ghFail('gh_invalid', 409);
    }
    if (group && guests.length > 15) ghFail('gh_limit', 429);
    if ([...index.rooms.values()].filter(r => r.actor === me).length >= 60) ghFail('gh_limit', 429);
    const room = {kind: 'tiesRoom', id, actor: me, data: {mode, text, guests, epoch: crypto.randomUUID()}};
    c.save(room);
    tiesNotify72(c, room);
    return;
  }
  if (!['join', 'leave', 'send', 'withdraw'].includes(verb)) ghFail('gh_invalid');
  const room = index.rooms.get(ghId(input.room));
  if (!room) ghFail('gh_missing', 404);
  const guests = index.access(room);
  const self = guests.get(me);
  if (!guests.size || (room.actor !== me && !self)) ghFail('gh_missing', 404);
  const removed = new Set();
  if (verb === 'leave') {
    tiesCut72(c, index, room, me, removed);
    tiesDropLines72(c, removed, index);
    return;
  }
  if (room.data.mode !== 'group') ghFail('gh_invalid');
  if (verb === 'join') {
    if (!self) ghFail('gh_forbidden', 403);
    if (self.joined) return;
    const after = Math.max(0, ...(index.messages.get(room.id) ?? []).map(row => row.created_at));
    const audience = room.data.guests.map(g => g.member === me ? {...g, joined: true, after} : g);
    c.save({...room, data: {...room.data, guests: audience, keyEpoch: crypto.randomUUID()}});
    tiesNotify72(c, room);
    return;
  }
  if (room.actor !== me && !self?.joined) ghFail('gh_forbidden', 403);
  const id = ghId(input.id);
  const lines = index.lines(room, guests);
  const old = lines.get(id);
  if (verb === 'withdraw') {
    if (!old || old.actor !== me) ghFail('gh_forbidden', 403);
    removed.add(id);
    tiesCascade72(index.messages.get(room.id) ?? [], removed);
    tiesDropLines72(c, removed, index);
    tiesNotify72(c, room, true);
    return;
  }
  const roster = tiesRoster73(room, guests);
  const epoch = room.data.keyEpoch ?? room.data.epoch;
  const copies = tiesEnvelope73(input, roster, epoch);
  const parent = input.reply == null ? null : ghId(input.reply);
  if (parent && !lines.get(parent)?.canReply) ghFail('gh_missing', 404);
  const keys = (await tiesKeys73(c.db, roster).all()).results;
  if (new Set(keys.map(k => k.pub)).size !== roster.length) ghFail('gh_key', 409);
  if (old && old.actor === me && old.epoch === epoch && (old.reply ?? null) === parent) {
    const saved = (await c.db.prepare(`SELECT target,json_extract(data,'$.box') AS box FROM g72_items
      WHERE kind='tiesParcel' AND scope=? AND parent=? AND actor=?`).bind(room.id, id, me).all()).results;
    if (saved.length === copies.size && saved.every(r => copies.get(r.target) === r.box)) return;
  }
  if (c.rows.some(r => r.kind === 'tiesLine' && r.id === id)) ghFail('gh_invalid', 409);
  const history = index.messages.get(room.id) ?? [];
  if (history.length >= 300) ghFail('gh_limit', 429);
  const created_at = Math.max(c.now, ...history.map(row => row.created_at + 1),
    ...[...guests.values()].map(g => (g.after ?? 0) + 1));
  c.save({kind: 'tiesLine', id, actor: me, target: room.actor, scope: room.id, parent,
    data: {epoch: room.data.epoch, keyEpoch: epoch}, created_at});
  for (const [target, box] of copies) {
    c.save({kind: 'tiesParcel', id: id + ':' + target, actor: me, target, scope: room.id,
      parent: id, data: {box}, created_at});
  }
  tiesNotify72(c, room, true);
}

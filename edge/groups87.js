// Open groups. Any member can make one, find one and join it.
//
// They stand beside the private groups in ties72.js and never replace them. A
// private group is sealed, and only its friends know it. An open group can be
// joined by a stranger, so its words are ordinary text that can be reported
// and removed. The page says so before anyone joins or writes.
//
// Everything here reads one group at a time through its own indexes. Nothing
// is added to the community snapshot, which every open tab reads.
const roomMost87 = 200, roomOwn87 = 3, roomJoined87 = 30, roomPage87 = 40, roomFound87 = 20;
const roomBody87 = 600, roomMarks87 = 144;
const roomIn87 = `('owner','helper','member')`;
const isIn87 = role => role === 'owner' || role === 'helper' || role === 'member';

// The same conditions a public post meets: a stopped account and a paused
// site can still read, report, remove their own words and leave.
async function roomVoice87(env, me, now) {
  const owner = launchOwner75(env);
  const row = await env.DB.prepare(`SELECT EXISTS(SELECT 1 FROM g72_items WHERE kind='safetyCase' AND target=?1
      AND json_extract(data,'$.status') IN ('hidden','appealed','kept','held') AND json_extract(data,'$.until')>?2) AS stopped,
    EXISTS(SELECT 1 FROM g72_items WHERE kind='site83' AND id='site' AND actor=?3
      AND json_extract(data,'$.paused')=1) AS closed`).bind(me, now, owner ?? '').first();
  if (row.stopped) ghFail('gh_paused', 403);
  if (row.closed && owner !== me && !await reviewer83(env, me)) ghFail('gh_closed', 403);
}

const roomWalls87 = (db, me) => db.prepare(`SELECT target AS id FROM g47_blocks WHERE actor=?1
  UNION SELECT actor FROM g47_blocks WHERE target=?1`).bind(me);

/** Nicknames and drawings, as the rest of the site shows them. */
async function roomFaces87(db, ids) {
  const list = [...new Set(ids)].filter(Boolean);
  if (!list.length) return new Map();
  const { results } = await db.prepare(`SELECT m.id,m.avatar,m.tag,m.created_at,json_extract(d.data,'$.avatar') AS look
    FROM g47_members m LEFT JOIN g72_items d ON d.kind='dailyAvatar' AND d.id=m.id
    WHERE m.id IN (SELECT value FROM json_each(?))`).bind(JSON.stringify(list)).all();
  return new Map(results.map(row => {
    const face = ghProfile(row);
    return [row.id, isLook86(row.look) ? { ...face, alias_avatar: face.avatar, avatar: row.look } : face];
  }));
}

/** One group and this member's place in it. A block either way hides it. */
async function roomOpen87(db, me, id, inside = false) {
  const room = await db.prepare(`SELECT g.*,p.role,p.quiet,p.read_to,p.spoke FROM g87_groups g
    LEFT JOIN g87_people p ON p.room=g.id AND p.member=?1
    WHERE g.id=?2 AND NOT EXISTS(SELECT 1 FROM g47_blocks b
      WHERE (b.actor=?1 AND b.target=g.owner) OR (b.actor=g.owner AND b.target=?1))`).bind(me, id).first();
  if (!room || inside && !isIn87(room.role)) ghFail('gh_missing', 404);
  return room;
}

function roomCard87(room, faces, extra = {}) {
  const inside = isIn87(room.role);
  return {
    id: room.id, name: room.name, about: room.about, ...(room.rules ? { rules: room.rules } : {}),
    topic: room.topic, mark: room.mark, entry: room.entry, people: room.people, most: roomMost87,
    at: ghDate(room.last_at), quiet: room.lines === 0, owner: faces.get(room.owner) ?? null,
    ...(room.role ? { role: room.role } : {}),
    ...(room.status === 'stopped' ? { stopped: true } : {}),
    ...(inside && room.last_at > room.read_to ? { fresh: true } : {}),
    ...(inside && room.quiet ? { muted: true } : {}),
    // Not spoken yet: the page keeps the rules in sight.
    ...(inside && room.spoke === 0 ? { newcomer: true } : {}), ...extra,
  };
}

async function roomCardOf87(db, me, id) {
  const room = await roomOpen87(db, me, id);
  const asked = room.role === 'owner' || room.role === 'helper'
    ? (await db.prepare(`SELECT COUNT(*) AS n FROM g87_people WHERE room=? AND role='asked'`).bind(id).first()).n : 0;
  return roomCard87(room, await roomFaces87(db, [room.owner]), asked ? { asked } : {});
}

/** The groups this member belongs to or waits for, most recent words first. */
async function roomMine87(db, me) {
  const { results } = await db.prepare(`SELECT g.*,p.role,p.quiet,p.read_to,
      CASE WHEN p.role IN ('owner','helper') THEN (SELECT COUNT(*) FROM g87_people a WHERE a.room=g.id AND a.role='asked') ELSE 0 END AS asked
    FROM g87_people p CROSS JOIN g87_groups g ON g.id=p.room
    WHERE p.member=?1 AND p.role<>'out' AND NOT EXISTS(SELECT 1 FROM g47_blocks b
      WHERE (b.actor=?1 AND b.target=g.owner) OR (b.actor=g.owner AND b.target=?1))
    ORDER BY g.last_at DESC LIMIT 60`).bind(me).all();
  const faces = await roomFaces87(db, results.map(r => r.owner));
  return results.map(r => roomCard87(r, faces, r.asked ? { asked: r.asked } : {}));
}

/** Groups to join. The most recent conversations come first. */
async function roomFind87(db, me, input) {
  const { topic, text, before } = input;
  if (topic !== undefined && !ghTopics.has(topic)) ghFail('gh_invalid');
  if (before !== undefined && (!Number.isSafeInteger(before) || before < 0)) ghFail('gh_invalid');
  if (text !== undefined && (typeof text !== 'string' || [...text].length > 60)) ghFail('gh_invalid');
  const words = ghFold(text ?? '').trim();
  const rows = (await db.prepare(`SELECT g.* FROM g87_groups g INDEXED BY g87_recent
    WHERE g.status='open' AND g.last_at<?2 ${topic ? 'AND g.topic=?3' : ''}
      AND NOT EXISTS(SELECT 1 FROM g87_people p WHERE p.room=g.id AND p.member=?1)
      AND NOT EXISTS(SELECT 1 FROM g47_blocks b
        WHERE (b.actor=?1 AND b.target=g.owner) OR (b.actor=g.owner AND b.target=?1))
    ORDER BY g.last_at DESC LIMIT ${words ? 300 : roomFound87 + 1}`)
    .bind(me, before ?? 999999999999999, ...(topic ? [topic] : [])).all()).results
    .filter(r => !words || ghFold(r.name + ' ' + r.about).includes(words));
  const page = rows.slice(0, roomFound87);
  const faces = await roomFaces87(db, page.map(r => r.owner));
  return { found: page.map(r => roomCard87(r, faces)),
    next: rows.length > roomFound87 ? page.at(-1).last_at : null };
}

function roomFields87(input) {
  const { topic, mark, entry } = input;
  if (!ghTopics.has(topic) || !['open', 'ask'].includes(entry) ||
      !Number.isInteger(mark) || mark < 0 || mark >= roomMarks87) ghFail('gh_invalid');
  const name = ghText(input.name, 40), about = ghText(input.about, 240);
  if ([...name].length < 3 || [...about].length < 10 || /[\r\n]/.test(name)) ghFail('gh_invalid');
  const rules = input.rules == null || input.rules === '' ? null : ghText(input.rules, 200);
  for (const text of [name, about, rules ?? '']) if (text && defenseDirected73(text)) ghFail('gh_abuse');
  return [name, about, rules, topic, mark, entry];
}

async function roomCreate87(env, me, input, now) {
  const db = env.DB, id = ghId(input.room), fields = roomFields87(input);
  const old = await db.prepare('SELECT owner FROM g87_groups WHERE id=?').bind(id).first();
  // A repeated request after a lost answer finds the group it already made.
  if (old) return old.owner === me ? undefined : ghFail('gh_invalid', 409);
  await roomVoice87(env, me, now);
  await gaThrottle(db, await gaSecret(env), 'rooms87', me, ghDay, 5, now);
  const [made] = await db.batch([
    db.prepare(`INSERT INTO g87_groups(id,owner,name,about,rules,topic,mark,entry,last_at,created_at)
      SELECT ?1,?2,?3,?4,?5,?6,?7,?8,?9,?9
      WHERE (SELECT COUNT(*) FROM g87_people WHERE member=?2 AND role='owner')<${roomOwn87}
        AND (SELECT COUNT(*) FROM g87_people WHERE member=?2 AND role<>'out')<${roomJoined87} RETURNING id`)
      .bind(id, me, ...fields, now),
    db.prepare(`INSERT INTO g87_people(room,member,role,joined_at,read_to)
      SELECT id,owner,'owner',?1,?1 FROM g87_groups WHERE id=?2 AND owner=?3`).bind(now, id, me),
  ]);
  if (!made.results.length) ghFail('gh_room_limit', 429);
}

// The count is taken again from the rows, so it can never drift.
const roomCount87 = (db, id) => db.prepare(`UPDATE g87_groups SET version=version+1,
  people=(SELECT COUNT(*) FROM g87_people WHERE room=?1 AND role IN ${roomIn87}) WHERE id=?1`).bind(id);
// Removed words must leave every open page. A page older than this mark reads
// the conversation again instead of only what is new. Right after a DELETE in
// the same batch, [gone] takes off what it removed without counting the rest.
const roomClear87 = (db, id, gone = false) => db.prepare(`UPDATE g87_groups SET version=version+1,cleared=version+1
  ${gone ? ',lines=max(0,lines-changes())' : ''} WHERE id=?`).bind(id);

async function roomEdit87(env, me, input, now) {
  const db = env.DB, room = await roomOpen87(db, me, ghId(input.room), true);
  if (room.role !== 'owner') ghFail('gh_forbidden', 403);
  const fields = roomFields87(input);
  await roomVoice87(env, me, now);
  await db.batch([
    db.prepare(`UPDATE g87_groups SET name=?2,about=?3,rules=?4,topic=?5,mark=?6,entry=?7 WHERE id=?1`)
      .bind(room.id, ...fields),
    // Nobody keeps waiting at a door that is now open.
    ...(fields[5] === 'open' ? [db.prepare(`UPDATE g87_people SET role='member',joined_at=?2,
        read_to=(SELECT last_at FROM g87_groups WHERE id=?1)
      WHERE room=?1 AND role='asked' AND (SELECT COUNT(*) FROM g87_people WHERE room=?1 AND role<>'out')<=${roomMost87}`)
      .bind(room.id, now)] : []),
    roomCount87(db, room.id),
  ]);
}

async function roomJoin87(env, me, input, now) {
  const db = env.DB, room = await roomOpen87(db, me, ghId(input.room));
  if (isIn87(room.role)) return;
  if (room.role === 'out') ghFail('gh_room_out', 403);
  if (room.role === 'asked' && room.entry === 'ask') return;
  await roomVoice87(env, me, now);
  if (room.status !== 'open') ghFail('gh_room_stopped', 403);
  if (room.people >= roomMost87) ghFail('gh_room_full', 409);
  await gaThrottle(db, await gaSecret(env), 'join87', me, 3600000, 20, now);
  const [saved] = await db.batch([
    db.prepare(`INSERT INTO g87_people(room,member,role,joined_at,read_to)
      SELECT g.id,?2,CASE g.entry WHEN 'open' THEN 'member' ELSE 'asked' END,?3,g.last_at FROM g87_groups g
      WHERE g.id=?1 AND g.status='open' AND g.people<${roomMost87}
        AND (SELECT COUNT(*) FROM g87_people WHERE member=?2 AND role NOT IN ('out','asked'))<${roomJoined87}
        AND (g.entry='open' OR (SELECT COUNT(*) FROM g87_people WHERE room=?1 AND role='asked')<100)
      ON CONFLICT(room,member) DO UPDATE SET role=excluded.role,joined_at=excluded.joined_at,read_to=excluded.read_to
        WHERE g87_people.role='asked' RETURNING role`).bind(room.id, me, now),
    roomCount87(db, room.id),
  ]);
  const role = saved.results[0]?.role;
  if (!role) ghFail('gh_room_limit', 429);
  if (role === 'asked') await roomTell87(env, me, [room.owner], 'ask/' + room.id + '/' + now);
}

async function roomTell87(env, me, targets, identity) {
  if (typeof fanout73 === 'function') {
    await background73(env, () => fanout73(env, me, targets, 'activity', 'room/' + identity, async () => true));
  }
}

// The group outlives its owner. It goes to a helper, or to whoever has been
// there longest. A group left empty is removed with everything in it.
const roomHeir87 = `(SELECT h.member FROM g87_people h WHERE h.room=g87_groups.id AND h.member<>?1
  AND h.role IN ('helper','member') ORDER BY h.role='helper' DESC,h.joined_at,h.member LIMIT 1)`;

function roomHandover87(db, me, id = null) {
  const some = id ? 'AND id=?2' : '', args = id ? [me, id] : [me];
  return [
    db.prepare(`UPDATE g87_groups SET owner=${roomHeir87},version=version+1
      WHERE owner=?1 ${some} AND ${roomHeir87} IS NOT NULL`).bind(...args),
    db.prepare(`UPDATE g87_people SET role='owner' WHERE role<>'owner' ${id ? 'AND room=?2' : ''}
      AND room IN (SELECT room FROM g87_people WHERE member=?1 AND role='owner')
      AND member=(SELECT owner FROM g87_groups WHERE id=g87_people.room)`).bind(...args),
    db.prepare(`DELETE FROM g87_groups WHERE owner=?1 ${some}`).bind(...args),
  ];
}

async function roomLeave87(db, me, input) {
  const room = await roomOpen87(db, me, ghId(input.room));
  if (!room.role || room.role === 'out') return;
  const wipe = input.wipe === true;
  await db.batch([
    ...(room.role === 'owner' ? roomHandover87(db, me, room.id) : []),
    ...(wipe ? [db.prepare('DELETE FROM g87_lines WHERE room=? AND author=?').bind(room.id, me),
      roomClear87(db, room.id, true)] : []),
    db.prepare('DELETE FROM g87_people WHERE room=? AND member=?').bind(room.id, me),
    roomCount87(db, room.id),
  ]);
}

/** Statements for an account that closes for good. Its words go with it. */
function roomErase87(db, me) {
  return [
    db.prepare(`UPDATE g87_groups SET version=version+1,cleared=version+1,
        people=people-(SELECT COUNT(*) FROM g87_people p WHERE p.room=g87_groups.id AND p.member=?1 AND p.role IN ${roomIn87}),
        lines=lines-(SELECT COUNT(*) FROM g87_lines l WHERE l.room=g87_groups.id AND l.author=?1)
      WHERE id IN (SELECT room FROM g87_people WHERE member=?1 UNION SELECT room FROM g87_lines WHERE author=?1)`).bind(me),
    ...roomHandover87(db, me),
    db.prepare('DELETE FROM g87_lines WHERE author=?').bind(me),
    db.prepare('DELETE FROM g87_people WHERE member=?').bind(me),
  ];
}

/** A block between an owner and a member ends that membership. */
function roomBlock87(db, me, other) {
  const pairs = `((SELECT owner FROM g87_groups WHERE id=room)=?1 AND member=?2 AND role<>'owner')
    OR ((SELECT owner FROM g87_groups WHERE id=room)=?2 AND member=?1 AND role<>'owner')`;
  return [
    db.prepare(`UPDATE g87_groups SET version=version+1,people=people-1 WHERE id IN
      (SELECT room FROM g87_people WHERE member IN (?1,?2) AND role IN ('helper','member') AND (${pairs}))`).bind(me, other),
    db.prepare(`UPDATE g87_people SET role='out' WHERE member IN (?1,?2) AND (${pairs})`).bind(me, other),
  ];
}

async function roomRead87(db, me, input, now) {
  const { since, before } = input;
  for (const value of [since, before]) {
    if (value !== undefined && (!Number.isSafeInteger(value) || value < 0)) ghFail('gh_invalid');
  }
  const room = await roomOpen87(db, me, ghId(input.room), true);
  // Nothing moved since the page last asked. Two rows, and a short answer.
  if (since !== undefined && since === room.version) return { same: true };
  const after = input.after;
  const added = since !== undefined && since >= room.cleared && Number.isSafeInteger(after) && before === undefined;
  const [lines, walls, flags] = (await db.batch([
    db.prepare(`SELECT l.id,l.author,l.body,l.reply_to,l.opening,l.created_at,
        q.author AS quoted,q.body AS quote,q.moderated AS sealed
      FROM g87_lines l LEFT JOIN g87_lines q ON q.id=l.reply_to AND q.room=l.room
      WHERE l.room=?1 AND l.moderated<>1 AND ${added ? 'l.created_at>?2 ORDER BY l.created_at' : 'l.created_at<?2 ORDER BY l.created_at DESC'}
      LIMIT ${roomPage87 + 1}`).bind(room.id, added ? after : before ?? 999999999999999),
    roomWalls87(db, me),
    db.prepare(`SELECT parent FROM g72_items WHERE actor=? AND kind='support75' AND scope='room'`).bind(me),
  ])).map(r => r.results);
  const hidden = new Set(walls.map(r => r.id)), reported = new Set(flags.map(r => r.parent));
  // More than a page of new words: start again from the latest ones.
  if (added && lines.length > roomPage87) return roomRead87(db, me, { room: room.id }, now);
  const page = added ? lines : lines.slice(0, roomPage87).reverse();
  const shown = page.filter(l => !hidden.has(l.author) && !reported.has(l.id));
  // A quote never brings back words that were withdrawn, removed or hidden.
  const quotes = l => l.quote != null && l.sealed !== 1 && !hidden.has(l.quoted) && !reported.has(l.reply_to);
  const faces = await roomFaces87(db, [room.owner, ...shown.flatMap(l => quotes(l) ? [l.author, l.quoted] : [l.author])]);
  const newest = before === undefined ? page.at(-1)?.created_at ?? 0 : 0;
  if (newest > room.read_to) {
    await db.prepare('UPDATE g87_people SET read_to=?1 WHERE room=?2 AND member=?3 AND read_to<?1')
      .bind(newest, room.id, me).run();
    room.read_to = newest;
  }
  const asked = room.role !== 'member'
    ? (await db.prepare(`SELECT COUNT(*) AS n FROM g87_people WHERE room=? AND role='asked'`).bind(room.id).first()).n : 0;
  return {
    group: roomCard87(room, faces, asked ? { asked } : {}), version: room.version,
    ...(added ? { added: true } : { before: lines.length > roomPage87 ? page[0].created_at : null }),
    until: Math.max(newest, added ? after : 0),
    faces: [...faces.values()],
    lines: shown.map(l => ({
      id: l.id, actor: l.author, body: l.body, at: ghDate(l.created_at),
      ...(l.opening ? { opening: true } : {}),
      ...(l.reply_to ? { reply: { id: l.reply_to,
        ...(quotes(l) ? { actor: l.quoted, body: [...l.quote].slice(0, 160).join('') } : {}) } } : {}),
    })),
  };
}

// The site owner reads any open group from first word to last, a member of it
// or not. Members are told this before they join. It leaves no reading mark,
// passes over blocks, and shows words that reports have hidden. Moderators
// keep the few lines that come with a report, and sealed groups stay sealed.
async function roomSeen87(env, me, id) {
  if (launchOwner75(env) !== me) ghFail('gh_forbidden', 403);
  const room = await env.DB.prepare('SELECT * FROM g87_groups WHERE id=?').bind(id).first();
  return room ?? ghFail('gh_missing', 404);
}

async function roomWatch87(env, me, input) {
  const db = env.DB, { before, after, line } = input;
  for (const value of [before, after]) {
    if (value !== undefined && (!Number.isSafeInteger(value) || value < 0)) ghFail('gh_invalid');
  }
  const room = await roomSeen87(env, me, ghId(input.room));
  // Opened from a report, the page starts around the reported words.
  const middle = line === undefined ? undefined
    : (await db.prepare('SELECT created_at FROM g87_lines WHERE id=? AND room=?').bind(ghId(line), room.id).first())?.created_at;
  const rows = (newer, from, count) => db.prepare(`SELECT l.id,l.author,l.body,l.reply_to,l.opening,l.moderated,l.created_at,
      q.author AS quoted,q.body AS quote
    FROM g87_lines l LEFT JOIN g87_lines q ON q.id=l.reply_to AND q.room=l.room
    WHERE l.room=?1 AND l.created_at${newer ? '>?2 ORDER BY l.created_at' : '<?2 ORDER BY l.created_at DESC'} LIMIT ${count + 1}`)
    .bind(room.id, from);
  const half = roomPage87 / 2, end = 999999999999999;
  const wanted = after !== undefined ? [rows(true, after, roomPage87)]
    : before !== undefined || middle === undefined ? [rows(false, before ?? end, roomPage87)]
      : [rows(false, middle + 1, half), rows(true, middle, half)];
  const found = (await db.batch(wanted)).map(r => r.results);
  const size = found.length === 2 ? half : roomPage87;
  const [down, up] = after !== undefined ? [[], found[0]] : [found[0], found[1] ?? []];
  const lines = [...down.slice(0, size).reverse(), ...up.slice(0, size)];
  const [faces, flags] = await Promise.all([
    roomFaces87(db, [room.owner, ...lines.flatMap(l => [l.author, l.quoted])]),
    db.prepare(`SELECT DISTINCT parent FROM g72_items WHERE kind='support75' AND scope='room' AND target<>?1
      AND json_extract(data,'$.closed')=0 AND parent IN (SELECT value FROM json_each(?2))`)
      .bind(me, JSON.stringify(lines.map(l => l.id))).all(),
  ]);
  const waiting = new Set(flags.results.map(r => r.parent));
  return {
    group: roomCard87(room, faces), total: room.lines, faces: [...faces.values()],
    ...(after === undefined ? { before: down.length > size ? lines[0].created_at : null } : {}),
    ...(before === undefined ? { after: up.length > size ? lines.at(-1).created_at : null } : {}),
    lines: lines.map(l => ({
      id: l.id, actor: l.author, body: l.body, at: ghDate(l.created_at),
      ...(l.opening ? { opening: true } : {}), ...(l.moderated === 1 ? { hidden: true } : {}),
      ...(waiting.has(l.id) ? { reported: true } : {}),
      ...(l.reply_to ? { reply: { id: l.reply_to,
        ...(l.quote != null ? { actor: l.quoted, body: [...l.quote].slice(0, 160).join('') } : {}) } } : {}),
    })),
  };
}

async function roomSend87(env, me, input, now) {
  const db = env.DB, id = ghId(input.id), reply = input.reply == null ? null : ghId(input.reply);
  const body = ghText(input.body, roomBody87);
  if (defenseDirected73(body)) ghFail('gh_abuse');
  const room = await roomOpen87(db, me, ghId(input.room), true);
  await roomVoice87(env, me, now);
  if (room.status !== 'open') ghFail('gh_room_stopped', 403);
  const { results: recent } = await db.prepare(`SELECT id,body,created_at FROM g87_lines
    WHERE author=? AND created_at>? ORDER BY created_at DESC LIMIT 41`).bind(me, now - 600000).all();
  if (!recent.some(r => r.id === id)) {
    if (recent.length > 40) ghFail('gh_limit', 429);
    const copy = defenseCopy73(body);
    if (recent.filter(r => r.created_at > now - 120000 && defenseCopy73(r.body) === copy).length > 1) ghFail('gh_slow', 429);
  }
  const [saved, , , target] = await db.batch([
    db.prepare(`INSERT INTO g87_lines(id,room,author,body,reply_to,opening,created_at)
      SELECT ?1,g.id,?2,?3,?4,p.spoke=0,MAX(?5,g.last_at+1) FROM g87_groups g JOIN g87_people p ON p.room=g.id AND p.member=?2
      WHERE g.id=?6 AND g.status='open' AND p.role IN ${roomIn87} AND (?4 IS NULL OR EXISTS(
        SELECT 1 FROM g87_lines q WHERE q.id=?4 AND q.room=g.id AND q.moderated<>1 AND NOT EXISTS(SELECT 1 FROM g47_blocks b
          WHERE (b.actor=?2 AND b.target=q.author) OR (b.actor=q.author AND b.target=?2))))
      ON CONFLICT(id) DO NOTHING RETURNING id`).bind(id, me, body, reply, now, room.id),
    db.prepare(`UPDATE g87_groups SET version=version+1,lines=lines+1,
        last_at=(SELECT created_at FROM g87_lines WHERE id=?1) WHERE id=?2 AND changes()=1`).bind(id, room.id),
    db.prepare(`UPDATE g87_people SET spoke=1,read_to=MAX(read_to,(SELECT last_at FROM g87_groups WHERE id=?1))
      WHERE room=?1 AND member=?2 AND changes()=1`).bind(room.id, me),
    db.prepare(`SELECT l.author,l.body,l.room,(SELECT author FROM g87_lines WHERE id=l.reply_to) AS answered
      FROM g87_lines l WHERE l.id=?`).bind(id),
  ]);
  const line = target.results[0];
  if (!line) ghFail('gh_missing', 404);
  if (line.author !== me || line.body !== body || line.room !== room.id) ghFail('gh_invalid', 409);
  if (saved.results.length && line.answered && line.answered !== me) {
    const heard = await db.prepare(`SELECT 1 FROM g87_people WHERE room=? AND member=? AND quiet=0 AND role IN ${roomIn87}`)
      .bind(room.id, line.answered).first();
    if (heard) await roomTell87(env, me, [line.answered], 'reply/' + id);
  }
  return ghNeedsCare(body) ? { care: true } : {};
}

async function roomRemove87(env, me, input) {
  const db = env.DB, id = ghId(input.id);
  const room = input.watch === true ? await roomSeen87(env, me, ghId(input.room))
    : await roomOpen87(db, me, ghId(input.room), true);
  const line = await db.prepare('SELECT author FROM g87_lines WHERE id=? AND room=?').bind(id, room.id).first();
  if (!line) ghFail('gh_missing', 404);
  if (line.author !== me && room.role === 'member' && launchOwner75(env) !== me) ghFail('gh_forbidden', 403);
  // A helper looks after members, never the person who made the group.
  if (line.author === room.owner && line.author !== me && launchOwner75(env) !== me) ghFail('gh_forbidden', 403);
  await db.batch([
    db.prepare('DELETE FROM g87_lines WHERE id=? AND room=?').bind(id, room.id),
    roomClear87(db, room.id, true),
  ]);
}

async function roomPeople87(db, me, input) {
  const room = await roomOpen87(db, me, ghId(input.room), true), runs = room.role !== 'member';
  const [people, walls] = (await db.batch([
    db.prepare(`SELECT member,role,joined_at FROM g87_people WHERE room=? AND role IN (${runs ? `'asked','out',` : ''}'owner','helper','member')
      ORDER BY CASE role WHEN 'asked' THEN 0 WHEN 'owner' THEN 1 WHEN 'helper' THEN 2 WHEN 'member' THEN 3 ELSE 4 END,joined_at LIMIT 400`)
      .bind(room.id), roomWalls87(db, me),
  ])).map(r => r.results);
  const hidden = new Set(walls.map(r => r.id));
  const shown = people.filter(p => !hidden.has(p.member));
  const faces = await roomFaces87(db, shown.map(p => p.member));
  return { people: shown.map(p => ({ ...faces.get(p.member), role: p.role })) };
}

async function roomPerson87(env, me, input, now) {
  const db = env.DB, room = await roomOpen87(db, me, ghId(input.room), true), member = ghId(input.member);
  const { act } = input;
  if (room.role === 'member' || member === me) ghFail('gh_forbidden', 403);
  const other = await db.prepare('SELECT role FROM g87_people WHERE room=? AND member=?').bind(room.id, member).first();
  if (!other) ghFail('gh_missing', 404);
  const owner = room.role === 'owner';
  const change = (role, from, extra = '') => db.prepare(`UPDATE g87_people SET role=?3${extra}
    WHERE room=?1 AND member=?2 AND role IN (${from.map(r => `'${r}'`).join(',')})`).bind(room.id, member, role);
  const steps = [];
  if (act === 'accept') {
    if (room.people >= roomMost87) ghFail('gh_room_full', 409);
    steps.push(change('member', ['asked'], `,joined_at=${now},read_to=(SELECT last_at FROM g87_groups WHERE id=?1)`));
  } else if (act === 'refuse' || act === 'return') {
    // Refusing keeps nothing. The member can ask again on another day.
    steps.push(db.prepare(`DELETE FROM g87_people WHERE room=? AND member=? AND role=?`)
      .bind(room.id, member, act === 'refuse' ? 'asked' : 'out'));
  } else if (act === 'out') {
    if (other.role === 'owner' || other.role === 'helper' && !owner) ghFail('gh_forbidden', 403);
    steps.push(change('out', ['helper', 'member', 'asked']));
  } else if (act === 'helper' || act === 'member') {
    if (!owner) ghFail('gh_forbidden', 403);
    steps.push(change(act, [act === 'helper' ? 'member' : 'helper']));
  } else if (act === 'owner') {
    if (!owner || !['helper', 'member'].includes(other.role)) ghFail('gh_forbidden', 403);
    steps.push(db.prepare('UPDATE g87_groups SET owner=? WHERE id=? AND owner=?').bind(member, room.id, me),
      change('owner', ['helper', 'member']),
      db.prepare(`UPDATE g87_people SET role='helper' WHERE room=? AND member=?`).bind(room.id, me));
  } else ghFail('gh_invalid');
  await db.batch([...steps, roomCount87(db, room.id)]);
  if (act === 'accept' && other.role === 'asked') await roomTell87(env, me, [member], 'in/' + room.id + '/' + now);
}

// A report carries the words from the server's own copy, with a few before
// them, so a reviewer can judge without joining the group.
async function roomReport87(env, me, input, now) {
  const db = env.DB, ticket = ghId(input.id), { reason } = input;
  if (!['abuse', 'privacy', 'spam', 'minor'].includes(reason)) ghFail('gh_invalid');
  const line = input.line == null ? null : ghId(input.line);
  const room = await roomOpen87(db, me, ghId(input.room), line !== null);
  let target = room.owner, thread;
  if (line) {
    const { results } = await db.prepare(`SELECT id,author,body,created_at FROM g87_lines WHERE room=?1 AND moderated<>1
      AND created_at<=(SELECT created_at FROM g87_lines WHERE id=?2 AND room=?1) ORDER BY created_at DESC LIMIT 6`)
      .bind(room.id, line).all();
    if (results[0]?.id !== line) ghFail('gh_missing', 404);
    target = results[0].author;
    // The reporter is one of the others here. Whoever reads the group knows its
    // nicknames, so marking a line as the reporter's would name them.
    const others = new Map();
    thread = results.reverse().map(r => {
      if (r.author !== target && !others.has(r.author)) others.set(r.author, others.size + 1);
      return { who: r.author === target ? 'reported' : others.get(r.author),
        at: ghDate(r.created_at), text: cleanWords84(r.body, roomBody87) ?? '', ...(r.id === line ? { hit: true } : {}) };
    });
  } else {
    thread = [{ who: 'reported', at: ghDate(room.created_at), hit: true,
      text: [room.name, room.about, room.rules].filter(Boolean).join('\n') }];
  }
  if (target === me) ghFail('gh_forbidden', 403);
  const parent = line ?? room.id;
  await gaThrottle(db, await gaSecret(env), 'support75', me, 3600000, 16, now);
  const data = { reason, closed: 0, thread, room: { id: room.id, name: room.name }, what: line ? 'line' : 'group' };
  const saved = await db.prepare(`INSERT OR IGNORE INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
    SELECT 'support75',?1,?2,?3,'room',?4,?5,?6,?6 WHERE NOT EXISTS(
      SELECT 1 FROM g72_items WHERE kind='support75' AND actor=?2 AND scope='room' AND parent=?4) RETURNING id`)
    .bind(ticket, me, target, parent, JSON.stringify(data), now).first();
  if (!saved) return;
  if (line) {
    // The same rule as public posts: enough settled accounts hide a message
    // until someone decides. A message already decided on is not hidden again.
    const held = await db.prepare(`UPDATE g87_lines SET moderated=1 WHERE id=?1 AND moderated=0 AND
      (SELECT COUNT(DISTINCT r.actor) FROM g72_items r JOIN g47_members m ON m.id=r.actor
        WHERE r.scope='room' AND r.kind='support75' AND r.parent=?1 AND m.created_at<=?2)>=COALESCE(
        (SELECT json_extract(data,'$.hold') FROM g72_items WHERE kind='site83' AND id='site' AND actor=?3),${holdReports81})
      RETURNING id`).bind(line, now - holdAge81, launchOwner75(env) ?? '').first();
    if (held) await roomClear87(db, room.id).run();
  }
  await reviewersPulse84(env, me);
}

/** What closing a report about an open group changes there. */
function roomDecision87(db, row, remove) {
  const { what, room } = JSON.parse(row.data);
  if (what === 'group') {
    return remove ? [db.prepare(`UPDATE g87_groups SET status='stopped',version=version+1 WHERE id=?`).bind(room.id)] : [];
  }
  return [
    remove ? db.prepare('DELETE FROM g87_lines WHERE id=?').bind(row.parent)
      : db.prepare('UPDATE g87_lines SET moderated=2 WHERE id=?').bind(row.parent),
    roomClear87(db, room.id, remove),
  ];
}

/** Two small numbers for the badge, sent with every answer about the feed. */
const roomNews87 = (db, me) => db.prepare(`SELECT
  (SELECT COUNT(*) FROM g87_people p CROSS JOIN g87_groups g ON g.id=p.room
    WHERE p.member=?1 AND p.role IN ${roomIn87} AND p.quiet=0 AND g.last_at>p.read_to AND g.status='open') AS fresh,
  (SELECT COUNT(*) FROM g87_people o CROSS JOIN g87_people a ON a.room=o.room AND a.role='asked'
    WHERE o.member=?1 AND o.role IN ('owner','helper')) AS asked`).bind(me);

async function roomPanel87(db) {
  const [rows, totals] = (await db.batch([
    db.prepare(`SELECT id,name,people,lines,status,last_at FROM g87_groups ORDER BY last_at DESC LIMIT 200`),
    db.prepare(`SELECT COUNT(*) AS n FROM g87_groups`),
  ])).map(r => r.results);
  return { count: totals[0].n, items: rows.map(r => ({ id: r.id, name: r.name, people: r.people, lines: r.lines,
    at: ghDate(r.last_at), ...(r.status === 'stopped' ? { stopped: true } : {}) })) };
}

async function groups87(request, env) {
  const input = await ghPayload(request);
  const actor = await ghActor(request, env);
  if (!actor) ghFail('gh_login', 401);
  if (input.viewer !== actor.id) ghFail('gh_session', 403);
  const me = actor.id, db = env.DB, now = Date.now();
  let reply = {};
  switch (input.op) {
    case 'home': reply = { mine: await roomMine87(db, me), ...await roomFind87(db, me, {}) }; break;
    case 'find': reply = await roomFind87(db, me, input); break;
    case 'card': break;
    case 'create': await roomCreate87(env, me, input, now); break;
    case 'edit': await roomEdit87(env, me, input, now); break;
    case 'join': await roomJoin87(env, me, input, now); break;
    case 'leave': await roomLeave87(db, me, input); break;
    case 'read': reply = await roomRead87(db, me, input, now); break;
    case 'watch': reply = await roomWatch87(env, me, input); break;
    case 'send': reply = await roomSend87(env, me, input, now); break;
    case 'remove': await roomRemove87(env, me, input); break;
    case 'people': reply = await roomPeople87(db, me, input); break;
    case 'person': await roomPerson87(env, me, input, now); reply = await roomPeople87(db, me, input); break;
    case 'report': await roomReport87(env, me, input, now); break;
    case 'quiet': {
      if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
      const room = await roomOpen87(db, me, ghId(input.room), true);
      await db.prepare('UPDATE g87_people SET quiet=? WHERE room=? AND member=?').bind(+input.enabled, room.id, me).run();
      break;
    }
    case 'end': {
      const room = await roomOpen87(db, me, ghId(input.room), true);
      if (room.role !== 'owner') ghFail('gh_forbidden', 403);
      await db.prepare('DELETE FROM g87_groups WHERE id=? AND owner=?').bind(room.id, me).run();
      break;
    }
    default: ghFail('gh_invalid');
  }
  if (['card', 'create', 'edit', 'join', 'quiet'].includes(input.op)) reply.group = await roomCardOf87(db, me, ghId(input.room));
  return ghReply({ ok: true, ...reply });
}

// A tab asks for the community every few seconds in case the live stream is
// blocked by its network. Reading everything each time cost thousands of rows,
// even when nothing had happened. Each reply now carries a tide: what the
// member had seen. Sending it back costs three rows while it still holds.
//
// Stories expire, holds end and suspensions lift without any write, so a tide
// never outlives its slot. Members start their slots at different moments.
const tideSlot86 = 10 * 60000;
// Anything addressed to the member moves their own signal and arrives at
// once. Other people's public activity is collected for a short while.
const tideCalm86 = 90000;

async function readTide86(request, env, me, now) {
  const [signals, news, meets] = await env.DB.batch([env.DB.prepare(`SELECT
    (SELECT version FROM g72_versions WHERE id='public') AS open,
    (SELECT social FROM g72_signals WHERE member=?1) AS social,
    (SELECT direct FROM g72_signals WHERE member=?1) AS direct`).bind(me.id), roomNews87(env.DB, me.id), meetNews88(env.DB, me.id)]);
  const row = signals.results[0], { fresh, asked } = news.results[0];
  const url = new URL(request.url);
  const slot = Math.floor((now + parseInt(me.id.slice(0, 6), 16) % tideSlot86) / tideSlot86);
  const open = String(row.open ?? 0);
  // One opaque value. It names neither the signals nor the address asked for.
  const own = gaHex(await crypto.subtle.digest('SHA-256', gaText.encode(JSON.stringify(
    [me.id, row.social, row.direct, me.seen_at, slot, url.search])))).slice(0, 32);
  const [heldOpen, at, held] = (request.headers.get('X-Ghareeb-Tide') ?? '').split('|');
  const age = now - Number(at);
  const same = held === own &&
    (heldOpen === open || (age >= 0 && age < tideCalm86));
  // Open groups are busier than anything else here. Their mark travels beside
  // the tide, so a new message there never makes a tab read the feed again.
  return { same, tide: [open, now, own].join('|'), rooms: { ...(fresh || asked ? { rooms: { fresh, asked } } : {}),
    ...(Object.values(meets.results[0]).some(Boolean) ? { meets: meets.results[0] } : {}) } };
}

// People whose own conversation a public entry belongs to. They hear about it
// at once, like the member it answers.
async function concerned86(db, entry) {
  const rows = await db.prepare(`WITH post AS (SELECT id,author_id,parent_id,reply_to FROM g47_entries WHERE id=?1)
    SELECT e.author_id AS id FROM post p JOIN g47_entries e ON e.id IN (p.parent_id,p.reply_to)
    UNION SELECT actor FROM (SELECT w.actor FROM post p JOIN g48_watch w ON w.post=p.parent_id LIMIT 100)
    UNION SELECT actor FROM (SELECT w.actor FROM post p JOIN g72_items w ON w.kind='extraWatch' AND w.parent=p.parent_id LIMIT 100)
    LIMIT 200`).bind(entry).all();
  return rows.results.map(row => row.id);
}

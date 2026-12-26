// Private invitations, kept separate from social content. Only the first
// configured administrator manages intake. Removing them reopens intake.
const inviteUses86 = [1,5,10,30], inviteDays86 = 14;
function launchOwner75(env) {
  return (env.GHAREEB_ADMIN_MEMBER_ID||'').split(',').map(s=>s.trim()).find(Boolean);
}

async function inviteKey86(secret,code){
  const token=typeof code==='string'?code.trim().replace(/[- ]/g,'').toLowerCase():'';
  return gaKey(secret,'pilot-v75',/^[a-f0-9]{24}$/.test(token)?token:'');
}

/** A code that still has room. Asked before the slower limits are applied. */
async function invited86(env,secret,code,now){
  const owner=launchOwner75(env);
  if(!owner||!code)return false;
  return !!await env.DB.prepare(`SELECT 1 FROM g72_items WHERE kind='invite75' AND id=? AND actor=? AND updated_at>?`)
    .bind(await inviteKey86(secret,code),owner,now).first();
}

async function enrollAccount75(env,secret,code,values,now){
  const owner=launchOwner75(env), db=env.DB;
  const hash=await inviteKey86(secret,code);
  const gate="EXISTS(SELECT 1 FROM g72_items WHERE kind='gate75' AND id='registration' AND actor=?)";
  const permit="EXISTS(SELECT 1 FROM g72_items WHERE kind='invite75' AND id=? AND actor=? AND updated_at>?)";
  // Conditional insertion and consumption are one transaction. A username
  // collision cannot consume the invite or let two concurrent accounts in.
  const used="kind='invite75' AND id=? AND actor=? AND EXISTS(SELECT 1 FROM g48_accounts WHERE id=? AND verifier=?)";
  const left="COALESCE(json_extract(data,'$.left'),1)";
  const [insert,,,status]=await db.batch([
    db.prepare(`INSERT INTO g48_accounts(id,login_key,salt,verifier,rounds,created_at,pub,wrapped,backup,recovery)
       SELECT ?,?,?,?,?,?,?,?,?,? WHERE NOT ${gate} OR ${permit}
       ON CONFLICT DO NOTHING RETURNING id`).bind(...values,owner,hash,owner,now),
    // A link for a group counts down. The last place removes it.
    db.prepare(`DELETE FROM g72_items WHERE ${used} AND ${left}<=1`).bind(hash,owner,values[0],values[3]),
    db.prepare(`UPDATE g72_items SET data=json_set(data,'$.left',${left}-1) WHERE ${used}`).bind(hash,owner,values[0],values[3]),
    db.prepare(`SELECT ${gate} AS restricted, ${permit} AS valid`).bind(owner,hash,owner,now)
  ]);
  if(!insert.results.length && status.results[0].restricted && !status.results[0].valid)ghFail('gh_invite',403);
  return insert.results[0];
}

async function launchAPI75(env,me,input,now){
  const user=me.id, db=env.DB;
  const admin=launchOwner75(env);
  if(!admin || admin!==user)ghFail('gh_forbidden',403);
  const mode=input.action;
  if(!['status','issue','toggle','revoke'].includes(mode))ghFail('gh_invalid');
  let issued;
  if(mode==='toggle'){
    if(typeof input.enabled!=='boolean')ghFail('gh_invalid');
    if(input.enabled){
      await db.prepare(`INSERT INTO g72_items(kind,id,actor,data,created_at,updated_at)
        VALUES('gate75','registration',?,'{}',?,?) ON CONFLICT(kind,id) DO UPDATE SET actor=excluded.actor,updated_at=excluded.updated_at`).bind(user,now,now).run();
    }else await db.batch([db.prepare("DELETE FROM g72_items WHERE kind='gate75'"),db.prepare("DELETE FROM g72_items WHERE kind='invite75'")]);
  }else if(mode==='revoke'){
    await db.prepare("DELETE FROM g72_items WHERE kind='invite75' AND actor=?").bind(user).run();
  }else if(mode==='issue'){
    const uses=input.uses===undefined?1:input.uses;
    if(!inviteUses86.includes(uses))ghFail('gh_invalid');
    const secret=await gaSecret(env);
    await gaThrottle(db,secret,'issue75',user,ghDay,100,now);
    issued=gaRandom(12);
    const hash=await gaKey(secret,'pilot-v75',issued);
    await db.batch([
      db.prepare("DELETE FROM g72_items WHERE kind='invite75' AND updated_at<=?").bind(now),
      db.prepare(`INSERT INTO g72_items(kind,id,actor,data,created_at,updated_at)
        VALUES('invite75',?,?,?,?,?)`).bind(hash,user,JSON.stringify({left:uses}),now,now+inviteDays86*ghDay),
    ]);
  }
  const result=await db.prepare(`SELECT
    EXISTS(SELECT 1 FROM g72_items WHERE kind='gate75' AND actor=?) AS gated,
    (SELECT COALESCE(SUM(COALESCE(json_extract(data,'$.left'),1)),0) FROM g72_items
      WHERE kind='invite75' AND actor=? AND updated_at>?) AS available`).bind(user,user,now).first();
  const stats=await launchStats75(db);
  return ghReply({ok:true,gated:!!result.gated,available:result.available,...(issued?{issued}:{}),stats});
}

// Measure outcomes only for explicit new volunteers. No logged browsing,
// names, content, device IDs or messages. Derive outcomes from live public
// records, so withdrawn content stops contributing. No idle polling counts.
async function launchStats75(db){
  const tally=await db.prepare(`WITH group75 AS (
    SELECT actor AS m,created_at AS since,data FROM g72_items WHERE kind='journey75' AND actor=id
  ), own AS (
    SELECT e.author_id AS m,e.id,e.parent_id,e.created_at FROM g47_entries e
    JOIN group75 g ON g.m=e.author_id AND e.created_at>=g.since WHERE e.body IS NOT NULL AND e.moderated=0
  ), outcomes AS (
    SELECT g.m,
      COALESCE(json_extract(g.data,'$.saw92'),0) AS eligible92,
      COALESCE(json_extract(g.data,'$.opened92'),0) AS opened92,
      EXISTS(SELECT 1 FROM own p JOIN g47_entries r ON (r.reply_to=p.id OR (r.reply_to IS NULL AND r.parent_id=p.id))
        JOIN g47_entries q ON q.reply_to=r.id AND q.author_id=p.m AND q.body IS NOT NULL AND q.moderated=0
        WHERE p.m=g.m AND r.body IS NOT NULL AND r.moderated=0 AND r.author_id<>g.m
          AND r.created_at>=p.created_at AND q.created_at/86400000>r.created_at/86400000
          AND q.created_at<=r.created_at+604800000
          AND EXISTS(SELECT 1 FROM g47_entries root WHERE root.id=r.parent_id AND root.moderated=0 AND root.body IS NOT NULL)) AS returned92,
      EXISTS(SELECT 1 FROM own p WHERE p.m=g.m AND p.parent_id IS NULL) AS stories,
      EXISTS(SELECT 1 FROM own p WHERE p.m=g.m AND p.parent_id IS NOT NULL) AS replies,
      EXISTS(SELECT 1 FROM g72_items r WHERE r.actor=g.m AND r.kind IN ('roundAnswer','roundBallot') AND r.created_at>=g.since) AS choices,
      EXISTS(SELECT 1 FROM g47_follows f WHERE f.actor=g.m AND f.created_at>=g.since) AS follows,
      EXISTS(SELECT 1 FROM own p JOIN g47_entries r ON (r.reply_to=p.id OR (r.reply_to IS NULL AND r.parent_id=p.id))
        WHERE p.m=g.m AND r.body IS NOT NULL AND r.moderated=0 AND r.author_id<>g.m
          AND r.created_at>=p.created_at AND r.created_at<=p.created_at+86400000) AS answered,
      EXISTS(SELECT 1 FROM own p JOIN g47_entries r ON (r.reply_to=p.id OR (r.reply_to IS NULL AND r.parent_id=p.id))
        JOIN own q ON q.m=g.m AND q.id<>p.id AND q.created_at>r.created_at
        JOIN g47_entries e ON e.id=q.id AND e.reply_to=r.id
        WHERE p.m=g.m AND r.body IS NOT NULL AND r.moderated=0 AND r.author_id<>g.m) AS exchanged
    FROM group75 g
  ) SELECT COUNT(*) AS total,SUM(stories) AS stories,SUM(replies) AS replies,
    SUM(choices) AS choices,SUM(follows) AS follows,SUM(answered) AS answered,SUM(exchanged) AS exchanged,
    SUM(returned92) AS returned92,
    CASE WHEN SUM(eligible92)>=10 THEN SUM(eligible92) END AS eligible92,
    CASE WHEN SUM(eligible92)>=10 THEN SUM(opened92) END AS opened92
    FROM outcomes HAVING COUNT(*)>=10`).first();
  return tally || null;
}

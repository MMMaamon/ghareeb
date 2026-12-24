// Support is queried only from its dedicated authenticated action, never
// attached to a public feed. A submitted excerpt is an unverified copy supplied
// by the reporting member. It cannot be used for an automatic sanction.
async function hideReported75(c) {
  const rooms = c.feed.ties67?.rooms?.filter(r=>r.lines?.length) ?? [];
  if (!rooms.length) return;
  const hidden = await c.db.prepare("SELECT parent FROM g72_items WHERE kind='support75' AND actor=? AND scope='group'")
    .bind(c.me).all();
  if (!hidden.results.length) return;
  const ids = new Set(hidden.results.map(r=>r.parent));
  for (const room of rooms) {
    const shown = new Set();
    room.lines = room.lines.filter(line=>{
      if (ids.has(line.id) || (line.reply && !shown.has(line.reply))) return false;
      shown.add(line.id);
      return true;
    });
  }
}

function helpCopy75(text) {
  // Unlike an ordinary public post, the selected message can itself contain
  // abusive words. Do not accept control codes, hidden direction changes or
  // extra fields. No quotes or adjacent messages are requested by the client.
  if (typeof text !== 'string' || !text.trim() || [...text].length>1200 ||
      /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\u202a-\u202e\u2066-\u2069\uD800-\uDFFF]/u.test(text)) ghFail('gh_invalid');
  return text;
}

async function helpAPI75(env,me,input,now) {
  const db=env.DB, user=me.id;
  const {task,scope}=input;
  const queue=input.queue===true;
  const admins=(env.GHAREEB_ADMIN_MEMBER_ID||'').split(',').map(s=>s.trim()).filter(Boolean);
  if(queue){
    if(!await reviewer83(env,user))ghFail('gh_forbidden',403);
    const suspended=await db.prepare(`SELECT 1 FROM g72_items WHERE kind='safetyCase' AND target=?
      AND json_extract(data,'$.status') IN ('hidden','appealed','kept')
      AND json_extract(data,'$.until')>? LIMIT 1`).bind(user,now).first();
    if(suspended)ghFail('gh_forbidden',403);
  }
  // No moderator can inspect, reply to or resolve their own case. Blocking
  // either party also bars the reviewer. All reads and decisions use this scope.
  // An open group is the owner's to look after, so blocking the owner cannot
  // keep a report about one out of reach. Their own cases still are.
  const every=launchOwner75(env)===user?"scope='room' OR ":'';
  const access=queue ? `actor<>?1 AND (target IS NULL OR target<>?1) AND (${every}NOT EXISTS
    (SELECT 1 FROM g47_blocks b WHERE (b.actor=?1 AND b.target IN (g72_items.actor,g72_items.target))
      OR (b.target=?1 AND b.actor IN (g72_items.actor,g72_items.target))))` : 'actor=?1';
  const part=input.part;
  if(part!==undefined&&(!queue||!['private','support'].includes(part)))ghFail('gh_invalid');
  const where="kind='support75' AND "+access+(part===undefined?'':part==='support'?" AND scope='support'":" AND scope<>'support'");
  if(task==='list'){
    const page=input.page??0;
    if(!Number.isSafeInteger(page)||page<0||page>10000)ghFail('gh_invalid');
    const rows=await db.prepare(`SELECT id,scope,created_at,updated_at,json_extract(data,'$.reason') reason,
      json_extract(data,'$.closed') closed FROM g72_items WHERE ${where}
      ORDER BY closed ASC,CASE WHEN closed=0 THEN created_at ELSE -updated_at END ${queue?'ASC':'DESC'},id
      LIMIT 13 OFFSET ?`).bind(user,page*12).all();
    return ghReply({ok:true,more:rows.results.length>12,staffed:admins.length>0,items:rows.results.slice(0,12).map(r=>({
      id:r.id,scope:r.scope,reason:r.reason,closed:!!r.closed,at:ghDate(r.created_at)}))});
  }
  const id=ghId(input.id);
  if(task==='read'){
    const row=await db.prepare(`SELECT data,scope,parent FROM g72_items WHERE ${where} AND id=?`).bind(user,id).first();
    if(!row)ghFail('gh_missing',404);
    const data=JSON.parse(row.data);
    // The owner can go on from an open report to the whole conversation.
    const whole=queue&&row.scope==='room'&&!data.closed&&launchOwner75(env)===user;
    return ghReply({ok:true,scope:row.scope,reason:data.reason,closed:!!data.closed,
      ...(data.note?{note:data.note}:{}),...(data.copy?{copy:data.copy}:{}),...(data.thread?{thread:data.thread}:{}),
      ...(data.answer?{answer:data.answer}:{}),...(data.room?{room:data.room.name,what:data.what}:{}),
      ...(whole?{whole:{room:data.room.id,...(data.what==='line'?{line:row.parent}:{})}}:{})});
  }
  if(task==='resolve'&&queue){
    const answer=ghText(input.answer,500);
    const hours=input.suspend;
    if(hours!==undefined && !suspendHours86.includes(hours))ghFail('gh_invalid');
    const row=await db.prepare(`SELECT actor,target,scope,parent,data FROM g72_items WHERE ${where} AND id=? AND json_extract(data,'$.closed')=0`).bind(user,id).first();
    if(!row)ghFail('gh_missing',404);
    const {remove}=input;
    if(remove!==undefined&&(typeof remove!=='boolean'||row.scope!=='room'))ghFail('gh_invalid');
    if(hours!==undefined){
      if(row.scope==='support')ghFail('gh_invalid');
      // Reviewers are the owner's to remove, never each other's to stop.
      if(await reviewer83(env,row.target))ghFail('gh_forbidden',403);
    }
    const [done]=await db.batch([db.prepare(`UPDATE g72_items SET updated_at=?2,
      data=json_set(json_remove(data,'$.copy','$.thread'),'$.closed',1,'$.answer',?3,'$.reviewer',?1)
      WHERE ${where} AND id=?4 AND json_extract(data,'$.closed')=0 RETURNING id`)
      .bind(user,now,answer,id), ...(hours===undefined?[]:suspendCase86(db,user,id,hours,now)),
      ...(row.scope==='room'?roomDecision87(db,row,remove===true):[])]);
    if(!done.results.length)ghFail('gh_missing',404);
    await reviewersPulse84(env,null,[row.actor,...(hours===undefined?[]:[row.target])]);
    return ghReply({ok:true});
  }
  if(task==='revoke'&&!queue){
    const row=await db.prepare(`UPDATE g72_items SET updated_at=?2,data=json_remove(data,'$.copy','$.thread')
      WHERE ${where} AND id=?3 AND COALESCE(json_type(data,'$.copy'),json_type(data,'$.thread')) IS NOT NULL RETURNING id`).bind(user,now,id).first();
    if(!row)ghFail('gh_missing',404);
    return ghReply({ok:true});
  }
  if(task!=='create'||queue||!['support','group','direct'].includes(scope))ghFail('gh_invalid');
  await gaThrottle(db,await gaSecret(env),'support75',user,3600000,16,now);
  const data={reason:input.reason,closed:0};
  let target=null,parent=null,keys=null;
  if(scope==='support'){
    if(!['technical','idea','privacy','minor'].includes(input.reason)||input.copy!==undefined||input.thread!==undefined)ghFail('gh_invalid');
    data.note=ghText(input.note,500);
  } else {
    if(!['abuse','privacy','spam','minor'].includes(input.reason))ghFail('gh_invalid');
    parent=ghId(input.message);
    if(input.copy!==undefined){
      if(input.disclose!==true)ghFail('gh_invalid');
      data.copy=helpCopy75(input.copy);
    }
    if(input.thread!==undefined){
      if(input.disclose!==true||input.copy!==undefined)ghFail('gh_invalid');
      keys=threadKeys84(input.thread);
    }
    if(scope==='direct'){
      const row=await db.prepare(`WITH pair AS (${dmMutual}) SELECT m.sender FROM g47_direct m
        JOIN pair p ON m.channel=p.channel AND m.recipient=p.viewer AND m.sender=p.member
        WHERE m.id=? AND m.body IS NOT NULL`).bind(user,parent).first();
      if(!row)ghFail('gh_missing',404);
      target=row.sender;
      if(keys&&input.peer===target)data.thread=await thread84(await directRows84(db,user,target,parent),keys,user,target,parent);
    }else{
      const c=await context72(env,me,now), index=tiesRows72(c);
      const room=index.rooms.get(ghId(input.room));
      if(!room||room.data.mode!=='group')ghFail('gh_missing',404);
      const guests=index.access(room);
      if(room.actor!==user&&!guests.get(user)?.joined)ghFail('gh_missing',404);
      if(tiesRoster73(room,guests).some(person=>!c.visible(person)))ghFail('gh_missing',404);
      const lines=index.lines(room,guests), line=lines.get(parent);
      if(!line||line.actor===user||(!line.legacy&&!await db.prepare(`SELECT 1 FROM g72_items
        WHERE kind='tiesParcel' AND parent=? AND target=? AND actor=? AND scope=?`)
        .bind(parent,user,line.actor,room.id).first()))ghFail('gh_missing',404);
      target=line.actor;
      if(keys&&input.peer===target)data.thread=await thread84(await groupRows84(db,user,room,lines,parent),keys,user,target,parent);
    }
  }
  if(target!==null && input.peer!==target)ghFail('gh_missing',404);
  const statements=[db.prepare(`INSERT OR IGNORE INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
    SELECT 'support75',?,?,?,?,?,?,?,? WHERE NOT EXISTS(
      SELECT 1 FROM g72_items WHERE kind='support75' AND actor=? AND parent=? AND scope=?) RETURNING id`)
    .bind(id,user,target,scope,parent,JSON.stringify(data),now,now,user,parent,scope)];
  if(scope==='direct')statements.push(db.prepare(`INSERT OR IGNORE INTO g47_direct_reports(actor,message,reason,created_at)
    SELECT ?,?,?,? WHERE EXISTS(SELECT 1 FROM g72_items WHERE kind='support75' AND actor=? AND id=? AND parent=?)`)
    .bind(user,parent,input.reason,now,user,id,parent));
  const [result]=await db.batch(statements);
  if(result.results.length)await reviewersPulse84(env,user);
  if(!result.results.length){
    const old=await db.prepare("SELECT data FROM g72_items WHERE kind='support75' AND id=? AND actor=? AND parent IS ? AND scope=?")
      .bind(id,user,parent,scope).first();
    if(!old||old.data!==JSON.stringify(data))ghFail('gh_invalid',409);
  }
  return ghReply({ok:true,staffed:admins.length>0});
}

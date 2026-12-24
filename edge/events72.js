// Authenticated invalidations only. The client always fetches a fresh,
// access-controlled projection. No messages, member ids or tokens in frames.
async function socialPulse72(db,notify,broadcast) {
  const steps=[db.prepare(`INSERT INTO g72_signals(member,social)
    SELECT id,? FROM g47_members WHERE id IN (SELECT value FROM json_each(?))
    ON CONFLICT(member) DO UPDATE SET social=excluded.social`).bind(crypto.randomUUID(),JSON.stringify([...notify]))];
  if(broadcast)steps.push(db.prepare("INSERT INTO g72_versions(id,version) VALUES('public',1) ON CONFLICT(id) DO UPDATE SET version=version+1"));
  await db.batch(steps);
}
async function directPulse72(db,actor,p) {
  const ids=new Set([actor]);
  if(p.op==='signal') {
    const allowed=await db.prepare(`SELECT 1 FROM g72_dm_prefs a JOIN g72_dm_prefs b ON a.actor=b.target AND a.target=b.actor AND a.channel=b.channel
      WHERE a.actor=? AND a.target=? AND a.channel=? AND a.share_presence=1 AND b.share_presence=1 AND a.pause_until<=? AND b.pause_until<=?`).bind(actor,p.member,p.channel,Date.now(),Date.now()).first();
    if(!allowed)return;
    ids.clear();ids.add(p.member);
  } else if(p.op==='seen'){
    const visible=await db.prepare(`SELECT 1 FROM g47_direct d LEFT JOIN g72_dm_meta x ON x.message=d.id
      WHERE d.id=? AND d.recipient=? AND d.sender=? AND d.seen_at IS NOT NULL AND COALESCE(x.private_read,0)=0`).bind(p.id,actor,p.member).first();
    if(visible)ids.add(p.member);
  } else if(!['report','receipts'].includes(p.op))ids.add(p.member);
  await db.prepare(`INSERT INTO g72_signals(member,direct)
    SELECT id,? FROM g47_members WHERE id IN (SELECT value FROM json_each(?))
    ON CONFLICT(member) DO UPDATE SET direct=excluded.direct`).bind(crypto.randomUUID(),JSON.stringify([...ids])).run();
}
// Every open tab repeats this small query, so its pace is a standing cost.
const pulseEvery86=2000, pulseTicks86=14;
async function events72(request,env) {
  ghRead(request);
  if(!env.accountKey)ghFail('gh_login',401);
  const me=await ghActor(request,env);
  if(!me||request.headers.get('X-Ghareeb-Viewer')!==me.id)ghFail('gh_session',403);
  const fingerprint=await gaFingerprint(request);
  // The one group whose page is open. Only a member hears that it moved.
  const asked=request.headers.get('X-Ghareeb-Room');
  const room=asked&&ghUuid.test(asked)?asked.toLowerCase():null;
  const query=env.DB.prepare(`SELECT (SELECT version FROM g72_versions WHERE id='public') AS v, s.social,s.direct
    ${room?`,(SELECT g.version FROM g87_people p CROSS JOIN g87_groups g ON g.id=p.room
      WHERE p.room=?4 AND p.member=m.id AND p.role IN ${roomIn87}) AS room`:''}
    FROM g47_members m JOIN g48_sessions x ON x.account_id=m.account_key
    LEFT JOIN g72_signals s ON m.id=s.member
    WHERE m.id=?1 AND x.fingerprint=?2 AND x.expires_at>?3`);
  const check=()=>query.bind(me.id,fingerprint,Date.now(),...(room?[room]:[])).first();
  let last=await check(),closed=false,timer;
  if(!last)ghFail('gh_session',403);
  const encoder=new TextEncoder();
  const stream=new ReadableStream({
    start(out) {
      const send=kind=>out.enqueue(encoder.encode('data: '+kind+'\n\n'));
      send('ready');
      let ticks=0;
      async function tick() {
        try{
          const next=await check();
          if(closed)return;
          if(!next){send('revoked');out.close();return;}
          if(next.v!==last.v||next.social!==last.social)send('feed');
          if(next.direct!==last.direct)send('direct');
          if(next.room!==last.room)send('room');
          last=next;
          if(++ticks>=pulseTicks86){out.close();return;}
          if(ticks%4===0)out.enqueue(encoder.encode(': keepalive\n\n'));
          timer=setTimeout(tick,pulseEvery86);
        }catch(_){if(!closed)out.close();}
      }
      timer=setTimeout(tick,pulseEvery86);
    },cancel(){closed=true;clearTimeout(timer);}
  });
  return new Response(stream,{headers:{'Content-Type':'text/event-stream; charset=utf-8','Cache-Control':'no-store, no-transform','X-Content-Type-Options':'nosniff','X-Accel-Buffering':'no'}});
}

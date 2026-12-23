// Browser-owned Web Push, no payload. Sign each request with the site's VAPID
// key. A provider learns neither the notification category nor its content.
const pushCodec73=new TextEncoder();
function b6473(bytes) {
  return btoa(String.fromCharCode(...new Uint8Array(bytes))).replaceAll('+','-').replaceAll('/','_').replace(/=+$/,'');
}
function pushDecode73(text) {
  return Uint8Array.from(atob(text.replaceAll('-','+').replaceAll('_','/')),ch=>ch.charCodeAt(0));
}
function pushConfig73(env) {
  if(!env.GHAREEB_WEBPUSH)return null;
  try {
    const cfg=JSON.parse(env.GHAREEB_WEBPUSH);
    if(cfg?.vapid?.crv!=='P-256'||cfg.vapid.kty!=='EC'||
        ![cfg.vapid.x,cfg.vapid.y,cfg.vapid.d,cfg.storage].every(v=>typeof v==='string'&&/^[A-Za-z0-9_-]{43}$/.test(v)))return null;
    // Where a push provider can reach the people running this site.
    if(!/^https:\/\/[a-z0-9.-]+\/$/.test(cfg.site??''))cfg.site='https://ghareeb-community.lastinglapis1.chatgpt.site/';
    cfg.key=b6473(Uint8Array.of(4,...pushDecode73(cfg.vapid.x),...pushDecode73(cfg.vapid.y)));
    return cfg;
  } catch {return null;}
}
// Only standard browser push providers, no arbitrary callback origins,
// redirects, credentials or caller-defined headers.
function pushEndpoint73(raw){
  if(typeof raw!=='string'||raw.length>2048||
      !/^https:\/\/[a-z0-9.-]+\/[A-Za-z0-9_:=-]+(?:\/[A-Za-z0-9_:=-]+)*$/.test(raw))ghFail('gh_invalid');
  const url=new URL(raw);
  const valid = (url.hostname==='fcm.googleapis.com' && /^\/fcm\/send\/[\w:=\-]{16,}$/.test(url.pathname)) ||
    (url.hostname==='updates.push.services.mozilla.com' && /^\/wpush\/v[12]\/[\w=\-]{16,}$/.test(url.pathname)) ||
    (url.hostname==='web.push.apple.com' && /^\/[\w=\-]{16,}$/.test(url.pathname)) ||
    (/^(?:[a-z0-9-]+\.)?notify\.windows\.com$/.test(url.hostname)&&/^\/w\/\w+\/[\w=\-]{16,}$/.test(url.pathname));
  if(url.href!==raw||!valid)ghFail('gh_invalid');
  return url;
}
async function pushStorage73(cfg) {
  return crypto.subtle.importKey('raw',pushDecode73(cfg.storage),'AES-GCM',false,['encrypt','decrypt']);
}
async function sealEndpoint73(cfg,endpoint,owner){
  const iv=crypto.getRandomValues(new Uint8Array(12));
  const box=await crypto.subtle.encrypt({name:'AES-GCM',iv,additionalData:pushCodec73.encode(owner)},
    await pushStorage73(cfg),pushCodec73.encode(endpoint));
  return b6473(iv)+'.'+b6473(box);
}
async function openEndpoint73(cfg,row){
  const [iv,box]=row.sealed.split('.');
  const bytes=await crypto.subtle.decrypt({name:'AES-GCM',iv:pushDecode73(iv),
    additionalData:pushCodec73.encode(row.member+':'+row.session)},await pushStorage73(cfg),pushDecode73(box));
  return pushEndpoint73(new TextDecoder().decode(bytes));
}
async function pushAuth73(cfg,origin,now) {
  const key=await crypto.subtle.importKey('jwk',cfg.vapid,{name:'ECDSA',namedCurve:'P-256'},false,['sign']);
  const encode=value=>b6473(pushCodec73.encode(JSON.stringify(value)));
  const msg=encode({typ:'JWT',alg:'ES256'})+'.'+encode({aud:origin,exp:Math.floor(now/1000)+1800,
    sub:cfg.site});
  const sig=await crypto.subtle.sign({name:'ECDSA',hash:'SHA-256'},key,pushCodec73.encode(msg));
  return 'vapid t='+msg+'.'+b6473(sig)+', k='+cfg.key;
}

async function deliver73(db,cfg,row,test=false) {
  let status=0, retrySeconds=0;
  const now=Date.now();
  try {
    const url=await openEndpoint73(cfg,row);
    const token=await pushAuth73(cfg,url.origin,now);
    const active=await db.prepare(`SELECT 1 FROM g73_devices d JOIN g48_sessions s ON d.session=s.fingerprint
      WHERE d.id=? AND d.member=? AND d.session=? AND d.sealed=? AND s.expires_at>?
      AND (?=1 OR (?='messages' AND d.messages=1) OR (?='activity' AND d.activity=1))`)
      .bind(row.id,row.member,row.session,row.sealed,now,+test,row.category??'',row.category??'').first();
    if(!active)return false;
    const controller=new AbortController();
    const timer=setTimeout(()=>controller.abort(),6500);
    try {
      const response=await fetch(url.href,{method:'POST',redirect:'error',signal:controller.signal,
        headers:{Authorization:token,TTL:test?'60':'600',Urgency:'normal',Topic:'ghareeb'},
        body:new Uint8Array(0)});
      status=response.status;
      retrySeconds=Number(response.headers.get('Retry-After'))||0;
      if(response.body)await response.body.cancel().catch(()=>{});
    }finally{clearTimeout(timer);}
  } catch { /* Never log the endpoint, provider response body or signature. */ }
  const success=status>=200&&status<300;
  const args=[row.id,row.session,row.sealed];
  if(status===404||status===410){
    await db.prepare('DELETE FROM g73_devices WHERE id=? AND session=? AND sealed=?').bind(...args).run();
  }else if(success){
    await db.prepare('UPDATE g73_devices SET last_ok=?,failures=0,retry_at=0 WHERE id=? AND session=? AND sealed=?')
      .bind(now,...args).run();
  }else{
    const delay=Math.min(7200,Math.max(60*Math.pow(2,Math.min(row.failures||0,6)),retrySeconds));
    await db.prepare('UPDATE g73_devices SET failures=failures+1,retry_at=? WHERE id=? AND session=? AND sealed=?')
      .bind(now+delay*1000,...args).run();
  }
  return success;
}

async function pushAPI73(request,env){
  ghOrigin(request);
  if(!env.accountKey)ghFail('gh_login',401);
  const me=await ghActor(request,env);
  if(!me||request.headers.get('X-Ghareeb-Viewer')!==me.id)ghFail('gh_session',403);
  const cfg=pushConfig73(env);
  if(request.method==='GET')return ghReply({ok:true,enabled:!!cfg,key:cfg?.key??null});
  const data=await ghPayload(request);
  if(data.viewer!==me.id)ghFail('gh_session',403);
  const {op,endpoint}=data;
  if(!['status','subscribe','unsubscribe','test','preferences'].includes(op))ghFail('gh_invalid');
  pushEndpoint73(endpoint);
  const db=env.DB,now=Date.now(),fp=await gaFingerprint(request);
  const secret=await gaSecret(env);
  const id=await gaKey(secret,'push/device/v1',endpoint);
  const args=[id,me.id,fp];
  if(op==='unsubscribe'){
    await db.prepare('DELETE FROM g73_devices WHERE id=? AND member=? AND session=?').bind(...args).run();
    return ghReply({ok:true,subscribed:false});
  }
  if(!cfg)ghFail('gh_network',503);
  if(op==='subscribe'){
    await gaThrottle(db,secret,'webpush',me.id,3600000,16,now);
    const sealed=await sealEndpoint73(cfg,endpoint,me.id+':'+fp);
    const results=await db.batch([
      db.prepare('DELETE FROM g73_devices WHERE session IN (SELECT fingerprint FROM g48_sessions WHERE expires_at<=?)').bind(now),
      db.prepare('DELETE FROM g73_devices WHERE session=? AND id<>?').bind(fp,id),
      db.prepare('DELETE FROM g73_devices WHERE id=? AND session<>?').bind(id,fp),
      db.prepare(`INSERT INTO g73_devices(id,member,session,sealed,linked_at)
        SELECT ?,m.id,s.fingerprint,?,? FROM g47_members m JOIN g48_sessions s ON m.account_key=s.account_id
        WHERE m.id=? AND s.fingerprint=? AND s.expires_at>?
        ON CONFLICT(id) DO UPDATE SET sealed=excluded.sealed,retry_at=0
        RETURNING id`).bind(id,sealed,now,me.id,fp,now)
    ]);
    if(!results[3].results.length)ghFail('gh_session',403);
  } else if(op==='preferences'){
    if(typeof data.messages!=='boolean'||typeof data.activity!=='boolean'||!(data.messages||data.activity))ghFail('gh_invalid');
    const changed=await db.prepare('UPDATE g73_devices SET activity=?,messages=? WHERE id=? AND member=? AND session=? RETURNING id')
      .bind(+data.activity,+data.messages,...args).first();
    if(!changed)ghFail('gh_missing',404);
  }
  const row=await db.prepare('SELECT * FROM g73_devices WHERE id=? AND member=? AND session=?').bind(...args).first();
  if(op==='test'){
    if(!row)ghFail('gh_missing',404);
    if(row.retry_at>now)ghFail('gh_slow',429);
    const reserved=await db.prepare('UPDATE g73_devices SET last_test=? WHERE id=? AND member=? AND session=? AND last_test<? RETURNING id')
      .bind(now,...args,now-30000).first();
    if(!reserved)ghFail('gh_slow',429);
    if(!await deliver73(db,cfg,row,true))ghFail('gh_network',503);
    return ghReply({ok:true,accepted:true});
  }
  return ghReply({ok:true,subscribed:!!row,messages:row?.messages!==0,activity:row?.activity!==0});
}

function background73(env,work) {
  if(!env.GHAREEB_WEBPUSH)return;
  const job=Promise.resolve().then(work).catch(()=>{});
  if(typeof env.execution?.waitUntil==='function')env.execution.waitUntil(job);
  else return job;
}
async function fanout73(env,actor,targets,category,identity,allowed){
  const ids=[...new Set(targets)].filter(id=>id!==actor&&ghUuid.test(id));
  if(!ids.length)return;
  const cfg=pushConfig73(env);
  if(!cfg)return;
  const db=env.DB,now=Date.now();
  const event=await gaKey(await gaSecret(env),'push/delivery/v1',actor+'/'+identity);
  const rows=await db.prepare(`SELECT d.* FROM g73_devices d JOIN g48_sessions s ON s.fingerprint=d.session
    WHERE d.member IN (SELECT value FROM json_each(?)) AND s.expires_at>? AND d.retry_at<=?
      AND d.${category==='messages'?'messages':'activity'}=1
      AND NOT EXISTS(SELECT 1 FROM g47_blocks b WHERE (actor=? AND target=d.member) OR (target=? AND actor=d.member))
      AND NOT EXISTS(SELECT 1 FROM g73_delivery r WHERE r.device=d.id AND r.event=?)
    ORDER BY last_try, linked_at DESC LIMIT 36`)
    .bind(JSON.stringify(ids),now,now,actor,actor,event).all();
  if(!rows.results.length)return;
  const accepted=new Map();
  for(const r of rows.results) {
    if(!accepted.has(r.member))accepted.set(r.member,await allowed(r.member));
  }
  const selected=rows.results.filter(r=>accepted.get(r.member));
  if(!selected.length)return;
  const list=JSON.stringify(selected.map(r=>r.id));
  const batch=await db.batch([
    db.prepare('DELETE FROM g73_delivery WHERE stamp<?').bind(now-ghDay),
    db.prepare(`UPDATE g73_devices SET last_try=? WHERE id IN (SELECT value FROM json_each(?))
      AND last_try<=? RETURNING id`).bind(now,list,now-3500),
    db.prepare(`INSERT OR IGNORE INTO g73_delivery(device,event,stamp)
      SELECT id,?,? FROM g73_devices WHERE last_try=? AND id IN (SELECT value FROM json_each(?)) RETURNING device`)
      .bind(event,now,now,list)
  ]);
  const sent=new Set(batch[2].results.map(r=>r.device));
  const queue=selected.filter(r=>sent.has(r.id));
  // Keep simultaneous network requests below the Worker connection limit.
  for(let ix=0;ix<queue.length;ix+=4)await Promise.all(queue.slice(ix,ix+4).map(r=>deliver73(db,cfg,{...r,category})));
}
function pushDirect73(env,actor,p){
  if(p.op!=='send')return;
  return background73(env,async()=>{
    const found=await env.DB.prepare(`SELECT 1 FROM g47_direct m JOIN g47_follows f ON f.actor=m.sender AND f.target=m.recipient
      JOIN g47_follows b ON b.actor=m.recipient AND b.target=m.sender
      WHERE m.id=? AND m.sender=? AND m.recipient=? AND m.body IS NOT NULL AND m.seen_at IS NULL
        AND m.channel=? AND NOT EXISTS (SELECT 1 FROM g47_direct_reports x WHERE x.message=m.id)`)
      .bind(p.id,actor,p.member,p.channel).first();
    if(found)await fanout73(env,actor,[p.member],'messages','direct/'+p.id,async()=>true);
  });
}

function pushSocial73(env,c,p,published){
  if(!env.GHAREEB_WEBPUSH)return;
  const {me,db}=c;
  const relevant=(p.op==='follow'&&p.enabled)||(p.op==='publish'&&p.parent)||
    (p.op==='impact'&&p.kind)||(p.op==='thank'&&p.enabled)||
    (p.op==='ties67'&&['create','accept','request','send'].includes(p.action))||
    (p.op==='place69'&&['answer','comment'].includes(p.task))||
    (p.op==='return70'&&!p.withdraw)||(p.op==='inviteOpinion'&&p.enabled);
  if(!relevant)return;
  return background73(env,async()=>{
    const recipients=new Set(c.notify);
    // Read the whole community at most once, and only when somebody in this
    // conversation has a subscribed device.
    let complete;
    const community=()=>complete??=c.partial?context72(env,{id:me},c.now):Promise.resolve(c);
    let identity='',category='activity',quiet='',eligible=async()=>true;
    if(p.op==='follow'){
      const row=await db.prepare('SELECT id FROM g47_follows WHERE actor=? AND target=? AND created_at=?')
        .bind(me,p.member,c.now).first();
      if(!row)return;
      identity=row.id;quiet='quietFollowing';
    }else if(p.op==='impact'||p.op==='thank'){
      const item=p.op==='impact'
        ?await db.prepare('SELECT id FROM g47_impacts WHERE actor=? AND post=? AND created_at=?').bind(me,p.post,c.now).first()
        :await db.prepare('SELECT id FROM g47_impacts WHERE id=? AND thanked_at=?').bind(p.impact,c.now).first();
      if(!item)return;
      identity=item.id;quiet='quietReactions';
    }else if(p.op==='publish'){
      const target=await db.prepare(`SELECT target.author_id AS owner,post.parent_id AS root FROM g47_entries post
        JOIN g47_entries target ON target.id=COALESCE(post.reply_to,post.parent_id)
        WHERE post.id=? AND post.author_id=? AND post.body IS NOT NULL AND target.body IS NOT NULL
          AND target.moderated=0 AND post.moderated=0 AND post.created_at>=?`).bind(published,me,c.now).first();
      if(!target)return;
      identity=published;
      recipients.add(target.owner);
      // Restrict the query to opted-in devices and this thread. Verify the
      // complete visible path, muted subthreads and watch date in the same
      // projection the recipient would receive in-app.
      const watchers=await db.prepare(`SELECT DISTINCT member FROM g73_devices WHERE activity=1
        AND (member IN (SELECT actor FROM g48_watch WHERE post=?)
          OR member IN (SELECT actor FROM g72_items WHERE kind='extraWatch' AND parent=?)) LIMIT 20`)
        .bind(target.root,target.root).all();
      for(const w of watchers.results)recipients.add(w.member);
      eligible=async id=>{
        const member=await db.prepare('SELECT id,avatar,tag,created_at,seen_at FROM g47_members WHERE id=?').bind(id).first();
        if(!member)return false;
        const all=await community();
        const read={...all,me:id,visible:other=>all.members.has(other)&&!all.blocked(id,other),
          feed:await ghSnapshot(db,member,new URLSearchParams({post:published}))};
        extraView72(read);
        const hit=read.feed.activity.find(a=>a.post===published&&a.actor===me);
        if(!hit)return false;
        if(hit.kind==='branch71'&&read.feed.watch71[hit.branch]?.muted)return false;
        const watch=hit.kind==='watch'||hit.kind==='branch71';
        return !privacy72(all,id)[watch?'quietWatch':'quietReplies'];
      };
    }else if(p.op==='inviteOpinion'){
      const invitation=c.rows.find(r=>r.kind==='extraInvite'&&r.actor===me&&r.target===p.member&&r.scope===p.post&&
        !r.data.dismissed&&!r.data.withdrawn&&r.created_at>=c.now);
      if(!invitation)return;
      identity=invitation.id;quiet='quietReplies';
    }else if(p.op==='ties67'){
      if(p.action==='send'){
        if(!c.changed)return;
        category='messages';identity=p.id;
        // Only joined members with an encrypted copy, never a pending invite.
        const copies=await db.prepare("SELECT target FROM g72_items WHERE kind='tiesParcel' AND actor=? AND scope=? AND parent=?")
          .bind(me,p.room,p.id).all();
        recipients.clear();
        for(const row of copies.results)recipients.add(row.target);
      }else if(p.action==='create'){
        if(!c.changed)return;
        identity=p.id;quiet='quietFollowing';
      }else{
        const link=c.rows.find(r=>r.kind==='tiesLink'&&
          ((r.actor===me&&r.target===p.member)||(r.actor===p.member&&r.target===me)));
        if(!link||!c.changed)return;
        identity=link.id+'/'+p.action;quiet='quietFollowing';
      }
    }else{
      const entry=p.op==='return70'? c.rows.find(r=>r.kind==='roundQuestion'&&r.actor===me&&r.id===p.scenario)?.data?.return70
        : c.rows.find(r=>r.kind===(p.task==='answer'?'roundAnswer':'roundComment')&&r.scope===p.scenario&&r.actor===me&&r.created_at>=c.now);
      if(!entry)return;
      identity=entry.id;quiet='quietReplies';
      if(p.op==='return70'){
        for(const row of c.rows)if(row.kind==='roundAnswer'&&row.scope===p.scenario)recipients.add(row.actor);
      }
      eligible=async id=>{
        const read={...c,me:id,visible:other=>c.members.has(other)&&!c.blocked(id,other),feed:{members:[],activity:[]}};
        roundView72(read);
        return read.feed.activity.some(row=>row.actor===me&&row.id===entry.id);
      };
    }
    if(!identity)return;
    await fanout73(env,me,recipients,category,p.op+'/'+identity,
      async id=>{
        const all=await community();
        return all.visible(id)&&(!quiet||!privacy72(all,id)[quiet])&&await eligible(id);
      });
  });
}

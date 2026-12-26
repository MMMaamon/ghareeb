// One server projection for ordinary accounts. The demo store never crosses this boundary.
// Other people's answers are readable only after answering, or by the host.
const openRounds75 = `SELECT scope AS id FROM g72_items WHERE actor=?1 AND kind IN ('roundAnswer','roundBallot')
  UNION SELECT id FROM g72_items WHERE actor=?1 AND kind='roundQuestion'`;

// An answer needs its own author's history, the question and its host. It
// never needs the rest of the community.
function answerQueries(db, me, scenario) {
  const id = typeof scenario === 'string' ? scenario.slice(0, 64) : '';
  const parties = `(SELECT ?1 UNION SELECT actor FROM g72_items WHERE kind='roundQuestion' AND id=?2)`;
  const sql = text => db.prepare(text).bind(me.id, id);
  return [
    db.prepare("SELECT version FROM g72_versions WHERE id='write'"),
    sql(`SELECT * FROM g72_items WHERE actor=?1 AND kind IN
        ('roundQuestion','roundAnswer','roundComment','roundFlag','dailyNote','extraPick')
      UNION SELECT * FROM g72_items WHERE kind='roundQuestion' AND id=?2
      UNION SELECT * FROM g72_items WHERE kind='safetyPrefs' AND id IN ${parties}
      UNION SELECT * FROM g72_items WHERE kind='safetyCase' AND target=?1
      UNION SELECT * FROM g72_items WHERE kind='safetyCase' AND id='round:'||?2`),
    sql(`SELECT id,avatar,tag,created_at FROM g47_members WHERE id IN ${parties}`),
    sql(`SELECT id,actor,target,created_at FROM g47_follows WHERE actor IN ${parties} AND target IN ${parties}`),
    sql(`SELECT actor,target FROM g47_blocks WHERE actor IN ${parties} AND target IN ${parties}`),
    sql(`SELECT actor,post,reason,created_at FROM g47_reports WHERE actor=?1 AND post=?2`),
    ownBallot81(db, me.id, id),
  ];
}

// Ordinary posts, replies, reactions, bookmarks and new follows are checked
// again by their own INSERT. Before it they need only the author's history
// and limits, and the other person's preferences, follow and block edges.
// 'partial' tells the notification step to read the community itself.
function directQueries(db, me, input) {
  const text = value => typeof value === 'string' ? value.slice(0, 64).toLowerCase() : '';
  const args = [me.id, text(input.op === 'follow' ? input.member : ''),
    text(input.op === 'publish' ? input.replyTo ?? input.parent : ''), text(input.id)];
  const parties = `(SELECT ?1 UNION SELECT id FROM g47_members WHERE id=?2
    UNION SELECT author_id FROM g47_entries WHERE id=?3)`;
  const sql = query => {
    const used = Math.max(...query.match(/\?\d/g).map(p => Number(p[1])));
    return db.prepare(query).bind(...args.slice(0, used));
  };
  return [
    db.prepare("SELECT version FROM g72_versions WHERE id='write'"),
    sql(`SELECT * FROM g72_items WHERE actor=?1 AND kind IN
        ('roundQuestion','roundAnswer','roundComment','dailyNote','extraPick')
      UNION SELECT * FROM g72_items WHERE kind='safetyPrefs' AND id IN ${parties}
      UNION SELECT * FROM g72_items WHERE kind='safetyCase' AND target=?1
      UNION SELECT * FROM g72_items WHERE kind='extraPassage' AND id=?4`),
    sql(`SELECT id,avatar,tag,created_at FROM g47_members WHERE id IN ${parties}`),
    sql(`SELECT id,actor,target,created_at FROM g47_follows WHERE actor IN ${parties} AND target IN ${parties}`),
    sql(`SELECT actor,target FROM g47_blocks WHERE actor IN ${parties} AND target IN ${parties}`),
    sql(`SELECT actor,post,reason,created_at FROM g47_reports WHERE actor=?1 AND post=?3`),
  ];
}
const isDirect = input => ['save','impact','thank','watch'].includes(input.op) ||
  (input.op === 'follow' && input.enabled === true) ||
  (input.op === 'publish' && !extraPublish72(input));

// Independent answers must not compete for the community-wide version. The
// insert itself checks for an earlier answer, a deleted question and blocks.
// An answer to a member's question still advances the version, so a concurrent
// deletion of that question reads it again and removes the answer too.
async function commitAnswer(c, scenario) {
  const {db} = c;
  const row = c.rows.findLast(r => r.kind === 'roundAnswer' && r.actor === c.me && r.scope === scenario);
  const {host=null, asked=null} = row.data;
  const steps = [db.prepare(`INSERT INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
    SELECT 'roundAnswer',?1,?2,?3,?4,NULL,?5,?6,?6
    WHERE NOT EXISTS(SELECT 1 FROM g72_items WHERE kind='roundAnswer' AND actor=?2 AND scope=?4)
      AND (?3 IS NULL OR (
        EXISTS(SELECT 1 FROM g72_items WHERE kind='roundQuestion' AND id=?4 AND actor=?3 AND created_at=?7)
        AND NOT EXISTS(SELECT 1 FROM g47_blocks WHERE (actor=?2 AND target=?3) OR (actor=?3 AND target=?2))))
    RETURNING id`).bind(row.id, c.me, host, scenario, JSON.stringify(row.data), row.created_at, asked)];
  if (host) steps.push(db.prepare(`INSERT INTO g72_versions(id,version) VALUES('write',1)
    ON CONFLICT(id) DO UPDATE SET version=version+1`));
  steps.push(replaceBallot81(db, c.me, scenario));
  const [saved] = await db.batch(steps);
  if (saved.results.length) return;
  const mine = await db.prepare("SELECT 1 FROM g72_items WHERE kind='roundAnswer' AND actor=? AND scope=?")
    .bind(c.me, scenario).first();
  if (mine) ghFail('gh_answered', 409);
  ghFail('gh_missing', 404);
}

// A feed read only needs the visible window and the principals of its
// active discussions. Keep the entire authorisation graph for mutations.
// Scope room contents in SQL before parsing, then apply the existing
// membership, channel epoch and block checks in tiesView72.
// D1 allows at most five terms in one compound SELECT.
function feedQueries75(db, me, snapshot) {
  const people = new Set([me.id, ...snapshot.members.map(p=>p.id),
    ...snapshot.blocked.map(p=>p.id), ...snapshot.mutual, ...snapshot.posts.map(p=>p.author_id)]);
  const users = JSON.stringify([...people]);
  const posts = JSON.stringify(snapshot.posts.map(p=>p.id));
  return [
    db.prepare("SELECT version FROM g72_versions WHERE id='write'"),
    db.prepare(`WITH rooms(id) AS MATERIALIZED (
      SELECT id FROM g72_items r WHERE r.kind='tiesRoom' AND
        (r.actor=?1 OR EXISTS (SELECT 1 FROM json_each(r.data,'$.guests') j
                               WHERE json_extract(j.value,'$.member')=?1))),
      answered(id) AS MATERIALIZED (${openRounds75})
      SELECT * FROM g72_items WHERE kind<'roundAnswer' AND kind NOT IN ('gate75','invite75')
        AND (kind NOT IN ('journey75','dailyPrefs','extraLater','extraWatch','favorite93','myShelf94') OR actor=?1)
        AND (kind<>'extraInvite' OR actor=?1 OR target=?1)
      UNION ALL SELECT r.* FROM answered a CROSS JOIN g72_items r INDEXED BY g72_scope
        WHERE r.scope=a.id AND r.kind IN ('roundAnswer','roundComment')
      UNION ALL SELECT r.* FROM g72_items r INDEXED BY g72_actors
        WHERE r.actor=?1 AND r.kind IN ('roundAnswer','roundComment') AND r.scope NOT IN (SELECT id FROM answered)
      UNION ALL SELECT r.* FROM g72_items f INDEXED BY g72_actors CROSS JOIN g72_items r
        WHERE f.actor=?1 AND f.kind='roundFlag' AND r.id=f.parent AND r.kind IN ('roundAnswer','roundComment')
          AND r.actor<>?1 AND r.scope NOT IN (SELECT id FROM answered)
      UNION ALL SELECT * FROM g72_items WHERE kind>'roundComment' AND kind NOT IN ('tiesParcel','support75')
        AND (kind NOT IN ('safetyMeasure','safetyRead') OR actor=?1)
        AND (kind<>'tiesRoom' OR id IN (SELECT id FROM rooms))
        AND (kind<>'tiesLine' OR scope IN (SELECT id FROM rooms))`).bind(me.id),
    db.prepare(`WITH relevant(id) AS (
      SELECT value FROM json_each(?1)
      UNION SELECT r.actor FROM (${openRounds75.replaceAll('?1','?2')}) a CROSS JOIN g72_items r INDEXED BY g72_scope
        WHERE r.scope=a.id AND r.kind IN ('roundAnswer','roundComment')
      UNION SELECT actor FROM g72_items WHERE kind IN
        ('roundQuestion','dailyNote','tiesLink','tiesRoom','extraInvite','safetyCase')
      UNION SELECT target FROM g72_items WHERE kind IN ('tiesLink','extraInvite','safetyCase')
        OR (kind='roundFlag' AND actor=?2)
      UNION SELECT target FROM g72_items WHERE actor=?2 AND kind='favorite93'
      UNION SELECT j.value FROM g72_items r,json_each(r.data,'$.muted') j
        WHERE r.kind='dailyPrefs' AND r.actor=?2)
      SELECT id,avatar,tag,created_at FROM g47_members WHERE id IN (SELECT id FROM relevant)`).bind(users,me.id),
    db.prepare(`WITH parties(id) AS (
      SELECT ?1 UNION SELECT actor FROM g72_items WHERE kind='tiesLink'
      UNION SELECT target FROM g72_items WHERE kind='tiesLink')
      SELECT id,actor,target,created_at FROM g47_follows
        WHERE actor=?1 OR target=?1 OR (actor IN (SELECT id FROM parties) AND target IN (SELECT id FROM parties))`).bind(me.id),
    // Blocks between other members can still invalidate a quote or a room.
    db.prepare("SELECT actor,target FROM g47_blocks"),
    db.prepare(`SELECT actor,post,reason,created_at FROM g47_reports
      WHERE actor=?1 OR post IN (SELECT value FROM json_each(?2))`).bind(me.id,posts),
    ballotTotals81(db,me.id),
  ];
}

async function context72(env, me, now, snapshot=null, queries=null) {
  const db = env.DB;
  const [version, items, people, edges, blocked, flags, choices] = await db.batch(queries ?? (snapshot ? feedQueries75(db,me,snapshot) : [
    "SELECT version FROM g72_versions WHERE id='write'",
    db.prepare("SELECT * FROM g72_items WHERE kind<>'tiesParcel' AND kind<>'support75' AND kind NOT IN ('gate75','invite75','roundBallot') AND (kind NOT IN ('safetyMeasure','journey75') OR actor=?)").bind(me.id),
    "SELECT id,avatar,tag,created_at FROM g47_members",
    "SELECT id,actor,target,created_at FROM g47_follows",
    "SELECT actor,target FROM g47_blocks",
    "SELECT actor,post,reason,created_at FROM g47_reports",
    ballotTotals81(db,me.id),
  ].map(sql=>typeof sql==='string'?db.prepare(sql):sql)));
  const members = new Map(people.results.map(m=>[m.id,ghProfile(m)]));
  if(!members.has(me.id)) ghFail('gh_session',403);
  const blocks = new Set(blocked.results.map(b=>b.actor+':'+b.target));
  const masked = (a,b)=>blocks.has(a+':'+b)||blocks.has(b+':'+a);
  const rows = items.results.map(r=>({...r,data:JSON.parse(r.data)}));
  const index = new Map(rows.map(r=>[r.kind+':'+r.id,r]));
  const changes = new Map(), ops = [], notify = new Set([me.id]);
  const base = version.results[0]?.version ?? 0;
  const chosen = (env.GHAREEB_ADMIN_MEMBER_ID || '').split(',').map(s=>s.trim()).filter(Boolean);
  const admins = [...new Set([...chosen, ...staff83({rows}, chosen[0])])];
  const c = {
    db, now, me:me.id, members, rows, reviewSecret:env.GHAREEB_PEPPER, admin:admins.includes(me.id), admins,
    blocks:blocked.results, blocked:masked, follows:edges.results, reports:flags.results, ballots:ballots81(choices?.results),
    visible:id=>members.has(id)&&!masked(me.id,id), notify,
    write:op=>ops.push(op),
    save(row) {
      const {kind,id,actor,target=null,scope=null,parent=null,data}=row;
      const key=kind+':'+id, old=index.get(key);
      if(!members.has(actor)||!id||!kind||!data) ghFail('gh_invalid');
      if(JSON.stringify(data).length>65536) ghFail('gh_limit',429);
      const next={kind,id,actor,target,scope,parent,data,
        created_at:old?.created_at??row.created_at??now,updated_at:row.updated_at??now};
      if(old) Object.assign(old,next);
      else {index.set(key,next); c.rows.push(next);}
      changes.set(key,next);
      notify.add(actor);
      if(target) notify.add(target);
    },
    remove(kind,id) {
      const key=kind+':'+id, old=index.get(key);
      if(!old)return;
      index.delete(key); changes.set(key,{kind,id,deleted:true});
      notify.add(old.actor);
      if(old.target)notify.add(old.target);
      c.rows=c.rows.filter(r=>r!==old);
    },
    get changed() {return changes.size>0 || ops.length>0;},
    statements() {
      const steps=[db.prepare(`INSERT INTO g72_versions(id,version) VALUES('write',1)
        ON CONFLICT(id) DO UPDATE SET version=CASE WHEN version=? THEN version+1 ELSE NULL END`).bind(base), ...ops];
      const values=[...changes.values()];
      const deletes=values.filter(row=>row.deleted);
      if(deletes.length)steps.push(db.prepare(`DELETE FROM g72_items WHERE (kind,id) IN
        (SELECT json_extract(value,'$.kind'),json_extract(value,'$.id') FROM json_each(?))`).bind(JSON.stringify(deletes)));
      const writes=values.filter(row=>!row.deleted);
      for(let i=0;i<writes.length;i+=30){
        steps.push(db.prepare(`INSERT INTO g72_items(kind,id,actor,target,scope,parent,data,created_at,updated_at)
        SELECT json_extract(value,'$.kind'),json_extract(value,'$.id'),json_extract(value,'$.actor'),
        json_extract(value,'$.target'),json_extract(value,'$.scope'),json_extract(value,'$.parent'),
        json_extract(value,'$.data'),json_extract(value,'$.created_at'),json_extract(value,'$.updated_at')
        FROM json_each(?) WHERE 1 ON CONFLICT(kind,id) DO UPDATE SET actor=excluded.actor,
        target=excluded.target,scope=excluded.scope,parent=excluded.parent,data=excluded.data,updated_at=excluded.updated_at`)
          .bind(JSON.stringify(writes.slice(i,i+30))));
      }
      return steps;
    },
    async commit(prefix=[]) {
      try {return await db.batch([...prefix,...c.statements()]);}
      catch(error) {
        const latest=await db.prepare("SELECT version FROM g72_versions WHERE id='write'").first();
        if((latest?.version??0)!==base)ghFail('gh_busy',409);
        throw error;
      }
    }
  };
  return c;
}

async function erase72(db,me) {
  const c=await context72({DB:db},me,Date.now());
  tiesErase72(c);
  if(typeof roundErase72==='function')roundErase72(c);
  c.write(db.prepare("DELETE FROM g72_items WHERE target=? AND kind IN ('extraInvite','safetyRead')").bind(me.id));
  return [...eraseBallots81(db,me.id), ...c.statements()];
}

async function guardDirect72(env,actor,payload) {
  const records=await env.DB.prepare("SELECT kind,target,data FROM g72_items WHERE kind='safetyCase' AND target=?").bind(actor).all();
  guard72({me:actor, now:Date.now(), rows:records.results.map(r=>({...r,data:JSON.parse(r.data)}))},'send',payload.member);
  if(payload.op==='send' && typeof defenseDirect73==='function')await defenseDirect73(env.DB,actor,payload,Date.now(),env);
}

async function feed72(env,me,params) {
  const snapshot=await ghSnapshot(env.DB,me,params);
  // Moderation requires complete reports and population-wide counters.
  const isAdmin=(env.GHAREEB_ADMIN_MEMBER_ID||'').split(',').some(s=>s.trim()===me.id);
  let c=await context72(env,me,Date.now(),isAdmin?null:snapshot);
  // An appointed reviewer is only known after the first read.
  if(c.admin&&!isAdmin)c=await context72(env,me,Date.now());
  c.feed=snapshot;
  c.feed.extended72=true;
  await tiesView72(c);
  if(typeof hideReported75==='function')await hideReported75(c);
  roundView72(c);
  extraView72(c);
  await safetyView72(c);
  siteView83(c);
  c.feed.activity.sort((a,b)=>b.created_at.localeCompare(a.created_at));
  c.feed.activity=c.feed.activity.slice(0,80);
  roundTrim72(c,params);
  // A private bookmark is never a relationship, an alert or a message grant.
  const known=new Set(c.feed.members.map(m=>m.id));
  const shelf=c.rows.find(r=>r.kind==='myShelf94'&&r.actor===c.me)?.data??{};
  const allowed=new Set((c.feed.place69?.prompts??[]).map(q=>q.id));
  c.feed.safety67.shelf94=true;
  c.feed.safety67.places94=(shelf.places??[]).filter(k=>roundDetails72.has(k)||allowed.has(k));
  // A receipt is private and carries no post text. Return only receipts
  // for events still visible to this viewer.
  const read=new Set(shelf.events??[]);
  c.feed.safety67.read94=c.feed.activity.map(a=>a.kind+'/'+a.id+'/'+a.created_at).filter(key=>read.has(key));
  c.feed.safety67.favorites93=c.rows
    .filter(r=>r.kind==='favorite93'&&r.actor===c.me&&c.visible(r.target))
    .sort((a,b)=>b.created_at-a.created_at).map(r=>{
      if(!known.has(r.target))c.feed.members.push(c.members.get(r.target));
      return r.target;
    });
  return c.feed;
}

// Another member's change can land between reading the community and saving.
// The whole batch was rolled back, so read again and repeat it. Public-write
// counters are charged on the first attempt only.
async function mutate72(env,me,input) {
  for(let attempt=0;;attempt++) {
    try {return await mutateOnce72(env,me,input,Date.now(),attempt>0);}
    catch(error) {
      if(!(error instanceof GhRequestError)||error.message!=='gh_busy'||attempt>=9)throw error;
      await new Promise(done=>setTimeout(done,Math.random()*Math.min(400,20*2**attempt)));
    }
  }
}

async function mutateOnce72(env,me,input,now,repeated) {
  const db=env.DB, op=input.op, user=me.id;
  if(op==='safety67' && input.choice==='launch75')return launchAPI75(env,me,input,now);
  if(op==='safety67' && input.choice==='owner83')return ownerAPI83(env,me,input,now);
  if(op==='safety67' && input.choice==='help75')return helpAPI75(env,me,input,now);
  if(op==='safety67' && input.choice==='backup86')return backup86(env,me,input,now);
  if(op==='safety67' && input.choice==='mine86')return mine86(env,me,now);
  if(op==='safety67' && input.choice==='fault86')return clientFault86(env,me,input,now);
  if(op==='safety67' && input.choice==='compare92'){
    if(typeof input.second!=='boolean'||Object.keys(input).some(k=>!['viewer','op','choice','second'].includes(k)))ghFail('gh_invalid');
    // Consent is checked at write time. Withdrawal in a second tab wins.
    await db.prepare(`UPDATE g72_items SET data=json_set(data,'$.saw92',json('true'),
      '$.opened92',json(CASE WHEN ?2 OR json_extract(data,'$.opened92')=1 THEN 'true' ELSE 'false' END))
      WHERE actor=?1 AND id=?1 AND kind='journey75' AND json_extract(data,'$.compare92')=1
      AND (json_extract(data,'$.saw92') IS NULL OR (?2 AND json_extract(data,'$.opened92')=0))`)
      .bind(user,input.second?1:0).run();
    return ghReply({ok:true});
  }
  if(op==='safety67' && input.choice==='visit'){
    await acknowledgeVisit74(env,user,input,now);
    return ghReply({ok:true});
  }
  if(op==='seen') {
    await db.prepare('UPDATE g47_members SET seen_at=MAX(COALESCE(seen_at,0),?) WHERE id=?').bind(now,user).run();
    return ghReply({ok:true});
  }
  await guardSite83(env,user,input);
  const answering=op==='place69'&&['answer','vote'].includes(input.task);
  const direct=isDirect(input);
  const c=await context72(env,me,now,null,answering?answerQueries(db,me,input.scenario):
    direct?directQueries(db,me,input):null);
  c.partial=direct;
  async function extra(){
    const params=new URLSearchParams();
    const target=input.post??input.reply??input.replyTo??input.parent;
    if(target)params.set('post',ghId(target));
    c.feed=await ghSnapshot(db,me,params);
    return extraAction72(c,input);
  }
  if(!answering&&['ties67','daily67','avatar69','place69','safety67'].includes(op))tiesExpire72(c);
  if(op==='publish')await guardPost72(c,input);
  if(!repeated&&typeof defense73==='function')await defense73(c,input,env);
  let published, committed=false, broadcast=false;
  switch(op) {
    case 'publish':

      if(extraPublish72(input,c)) {
        await extra();
        published=input.id;
      } else published=await ghPublish(db,user,input,now);
      broadcast=true;
      break;
    case 'thank': {
      if(input.enabled)guard72(c,op);
      await ghThank(db,user,input,now);
      const hit=await db.prepare("SELECT actor FROM g47_impacts WHERE id=?").bind(input.impact).first();
      if(hit)c.notify.add(hit.actor);
      break;
    }
    case 'watch':await ghWatch(db,user,input);break;
    case 'block':
    case 'follow': {
      const member=ghId(input.member);
      if(op==='follow'&&input.enabled)guard72(c,op,member);
      const removing=op==='block'?input.enabled===true:input.enabled===false;
      if(removing){
        if(!c.members.has(member))ghFail('gh_missing',404);
        tiesRevoke72(c,member,op==='block');
        if(op==='block'){
          c.remove('favorite93',user+'/'+member);
          c.remove('favorite93',member+'/'+user);
        }
        if(op==='block')for(const step of [...roomBlock87(db,user,member),meetBlock88(db,user,member)])c.write(step);
        // Leaving somebody ends what they said in private too.
        c.write(meetLeave90(db,user,member));
        extraPrune72(c,input);
      }
      c.notify.add(member);
      await ghRelationship(db,user,input,now,c);
      committed=removing;
      break;
    }
    case 'save':case 'unlink':case 'withdraw':case 'report':case 'impact': {
      if(op==='impact'&&input.kind!=null)guard72(c,op);
      if(['withdraw','unlink','report'].includes(op)){
        const post=ghId(input.post);
        if(op!=='report'){
          const found=await db.prepare(`SELECT 1 FROM g47_entries e WHERE e.id=? AND `+
            (op==='withdraw'?'e.author_id=?':"e.parent_id IS NULL AND e.kind='story' AND EXISTS(SELECT 1 FROM g47_entries q WHERE q.id=e.quote_id AND q.author_id=?)")).bind(post,user).first();
          if(!found)ghFail('gh_missing',404);
        }
        extraPrune72(c,input);
      }
      try {await ghEntryAction(db,user,input,now,op==='report'?null:c);}
      catch(error) {
        // The first attempt already stored this report. Only the hold is due.
        if(!(repeated&&op==='report'&&error instanceof GhRequestError&&error.message==='gh_duplicate'))throw error;
      }
      committed=op==='withdraw'||op==='unlink';
      broadcast=committed;
      if(op==='impact') {
        const owner=await db.prepare("SELECT author_id FROM g47_entries WHERE id=?").bind(input.post).first();
        if(owner)c.notify.add(owner.author_id);
      }
      if(op==='report'){
        for(const admin of c.admins)c.notify.add(admin);
        broadcast=await hold81(c,ghId(input.post));
      }
      break;
    }
    case 'daily67':case 'ties67':case 'avatar69':
      await tiesAction72(c,input);
      broadcast=op==='avatar69'||(op==='daily67'&&['post','delete'].includes(input.task));
      break;
    case 'place69':case 'return70':
      await roundAction72(c,input);
      if(input.task==='answer'){await commitAnswer(c,input.scenario);committed=true;}
      if(input.task==='vote'){await castBallot81(c,input);committed=true;}
      broadcast=input.task==='report'?await hold81(c,'round:'+ghId(input.id??input.scenario))
        :!['hide','vote','unvote','result93'].includes(input.task);
      if(!broadcast){
        c.notify.clear();c.notify.add(user);
        if(input.task==='report')for(const id of c.admins)c.notify.add(id);
      }
      break;
    case 'safety67':
      await safetyAction72(c,input);
      broadcast=['hide','keep','restore','pause'].includes(input.choice);
      if(['appeal','close'].includes(input.choice))for(const id of c.admins)c.notify.add(id);
      break;
    case 'post69':case 'watch71':case 'pick':case 'unpick':case 'orderPicks':
    case 'later':case 'inviteOpinion':case 'dismissOpinion':
      await extra();
      broadcast=['post69','pick','unpick','orderPicks'].includes(op);
      break;
    default:ghFail('gh_invalid');
  }
  if(!committed && c.changed)await c.commit();
  if((op==='safety67' && ['favorite93','savePlace94','read94'].includes(input.choice)) ||
      (op==='place69' && input.task==='result93') ||
      ['watch71','later','dismissOpinion'].includes(op) ||
      (op==='safety67' && input.choice==='inspect')){
    c.notify.clear();c.notify.add(user);
  }
  if(broadcast&&published&&input.parent)for(const id of await concerned86(db,published))c.notify.add(id);
  await socialPulse72(db,c.notify,broadcast);
  if(typeof pushSocial73==='function')await pushSocial73(env,c,input,published);
  const care=typeof defenseFields73==='function'&&defenseFields73(input).some(ghNeedsCare);
  return ghReply({ok:true,...(published?{id:published}:{}),...(care?{care}:{})});
}

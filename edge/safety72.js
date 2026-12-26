// Account policies, independent moderation and voluntary return counts.
// Trust only the authenticated member and server-derived administrator flag.
// Every read is projected afresh. The feed never carries reporter identity,
// logins, other members' preferences or private conversation content.
const preferenceNames72 = [
  'followers', 'invites', 'limitedReplies',
  'quietReplies', 'quietReactions', 'quietFollowing', 'quietWatch',
];
const decided72 = new Set(['hidden','appealed','kept']);
// 'held' waits for a first decision. It never restricts the author's account.
const suppressed72 = new Set([...decided72,'held']);

function privacy72(c, id) {
  c._safetyPrefs ??= new Map(c.rows.filter(r => r.kind === 'safetyPrefs' && r.id === r.actor)
    .map(r=>[r.actor,r.data]));
  return c._safetyPrefs.get(id) || {};
}

function isHidden72(c, id, scope) {
  const key = scope === 'round' ? 'round:' + id : id;
  c._suppressed ??= new Set(c.rows.filter(r => r.kind === 'safetyCase' &&
    suppressed72.has(r.data.status)).map(r => r.id));
  return c._suppressed.has(key);
}

function paused72(c) {
  return c._paused ??= c.rows.some(r => r.kind === 'safetyCase' && r.target === c.me &&
    suppressed72.has(r.data.status) && r.data.until > c.now);
}

function guard72(c, feature, target) {
  if (paused72(c)) ghFail('gh_paused', 403);
  if (!target || target === c.me || !['reply','follow','inviteOpinion'].includes(feature)) return;
  if (!c.visible(target)) ghFail('gh_missing',404);
  const prefs = privacy72(c, target);
  if (feature === 'reply' && prefs.limitedReplies === true &&
      !c.follows.some(f => f.actor === target && f.target === c.me)) ghFail('gh_limited_reply',403);
  if (feature === 'follow' && prefs.followers === true &&
      !c.follows.some(f => f.actor === c.me && f.target === target)) ghFail('gh_forbidden',403);
  if (feature === 'inviteOpinion' && prefs.invites === true) ghFail('gh_missing',404);
}

async function guardPost72(c, input) {
  guard72(c, 'publish');
  if (input.parent == null || typeof input.body !== 'string') return;
  const target = ghId(input.replyTo ?? input.parent);
  // Do not reveal the preferences of an inaccessible person.
  const from = await c.db.prepare(`${ghScope} SELECT e.author_id FROM g47_entries e
    WHERE e.id=? AND COALESCE(e.parent_id,e.id)=? AND ${ghVisible('e')} AND ${ghRootReadable}`)
    .bind(c.me,target,ghId(input.parent)).first();
  if (!from || !c.visible(from.author_id) || from.author_id === c.me) return;
  guard72(c, 'reply', from.author_id);
  const recent = await c.db.prepare(`SELECT id, body, intent FROM g47_entries
    WHERE author_id=? AND parent_id IS NOT NULL AND created_at>? AND body IS NOT NULL
      AND COALESCE(reply_to,parent_id)=? ORDER BY created_at DESC LIMIT 32`)
    .bind(c.me, c.now-60000, target).all();
  if (recent.results.some(r=>r.id===input.id)) return;
  const normalize = s => s.normalize('NFKC').toLowerCase().replace(/[\s\p{Cf}\u0640\u064b-\u065f]/gu,'');
  const body = normalize(input.body);
  if (recent.results.length >= 12 || recent.results.filter(r => normalize(r.body) === body && (!ghMoves.has(input.intent) || r.intent === input.intent)).length >= 3) {
    // A daily cap takes precedence over the short burst guard. Waiting
    // one minute would not let a member over their daily cap publish.
    const quota=await c.db.prepare('SELECT ('+ghReplyQuota+') AS n').bind(c.me,c.now-ghDay).first();
    if(quota.n>=180)ghFail('gh_limit',429);
    ghFail('gh_slow',429);
  }
}

// UTC calendar days after consent. Reads, live updates and notification delivery
// never record visits. Only an explicit foreground acknowledgement can set a
// milestone. We keep one bit per milestone, with no interaction or visit log.
const returnDays72 = [1,7,30];
const minimum74 = 10;
function dueVisit74(data, today) {
  if (!Number.isSafeInteger(data?.start)) return null;
  const age = today - data.start;
  return returnDays72.includes(age) && data['d'+age] == null ? age : null;
}

async function visitTicket74(pepper, actor, created, start, today) {
  const secret = await gaSecret({GHAREEB_PEPPER:pepper});
  return gaKey(secret, 'foreground-visit/v74', JSON.stringify([actor,created,start,today]));
}

// This is deliberately independent of social signals and presence. The
// caller cannot specify a date, cohort, member, action text or return count.
// Retrying, crossing midnight, or revoking consent in another tab is safe.
async function acknowledgeVisit74(env, actor, input, now) {
  if (typeof input.ticket !== 'string' || !/^[\da-f]{64}$/.test(input.ticket) ||
      Object.keys(input).some(k=>!['op','viewer','choice','ticket'].includes(k))) ghFail('gh_invalid');
  const db = env.DB, today = Math.floor(now / ghDay);
  const row = await db.prepare("SELECT created_at,data FROM g72_items WHERE kind='safetyMeasure' AND actor=? AND id=?")
    .bind(actor,actor).first();
  if (!row) return;
  const data = JSON.parse(row.data);
  const day = dueVisit74(data,today);
  if (!day) return;
  const expected = await visitTicket74(env.GHAREEB_PEPPER,actor,row.created_at,data.start,today);
  if (input.ticket !== expected) return;
  const path = '$.d'+day;
  await db.prepare(`UPDATE g72_items SET data=json_set(data,?,1)
    WHERE kind='safetyMeasure' AND id=? AND actor=? AND created_at=?
      AND json_extract(data,'$.start')=? AND json_extract(data,?) IS NULL`)
    .bind(path,actor,actor,row.created_at,data.start,path).run();
}

// No administrator receives per-account rows. Separate older consents whose
// milestones may include passive reads. Keep them in the legacy aggregate
// only, subject to the same minimum, with active visits for future milestones.
async function retentionReport74(c, today) {
  const monday = today - ((today + 3) % 7);
  const totals = new Map(), historical = new Map(), groups = new Map();
  const {results} = await c.db.prepare(`WITH consents AS (
    SELECT json_extract(data,'$.version') IS 74 AS active,
      json_extract(data,'$.start') AS start,
      json_extract(data,'$.d1') IS 1 AS d1,
      json_extract(data,'$.d7') IS 1 AS d7,
      json_extract(data,'$.d30') IS 1 AS d30
    FROM g72_items WHERE kind='safetyMeasure' AND actor=id
      AND json_type(data,'$.start')='integer'
  ), days(day) AS (VALUES (1),(7),(30))
  SELECT day, active, CASE WHEN active AND start>=? AND start<?
      THEN start-((start+3)%7) ELSE NULL END AS week,
    COUNT(*) AS eligible, SUM(CASE day WHEN 1 THEN d1 WHEN 7 THEN d7 ELSE d30 END) AS returned
    FROM consents CROSS JOIN days
    WHERE start>=0 AND start+day<?
    GROUP BY active,week,day ORDER BY day,week DESC`)
    .bind(monday-56,monday,today).all();
  for (const {day,active,week,eligible,returned} of results) {
    const table = active ? totals : historical;
    const sums = table.get(day) || {day,eligible:0,returned:0};
    sums.eligible += eligible;
    sums.returned += returned;
    table.set(day,sums);
    // Even the last Sunday opt-in must have a complete observation day.
    if (week == null || week+7+day>today || eligible<minimum74) continue;
    if (!groups.has(week)) groups.set(week,[]);
    groups.get(week).push({day,eligible,returned});
  }
  const total = [...totals.values()].filter(r=>r.eligible>=minimum74);
  const legacy = [];
  for (const day of returnDays72) {
    const current = totals.get(day), old = historical.get(day);
    const released = [current,old].filter(r=>r && r.eligible>=minimum74);
    if (released.length) legacy.push({day,
      eligible:released.reduce((n,r)=>n+r.eligible,0),
      returned:released.reduce((n,r)=>n+r.returned,0)});
    // Never expose a tiny remainder by subtracting the displayed weeks
    // from the overall total. Withhold the oldest qualifying week if needed.
    let remainder = current?.eligible || 0, oldest;
    for (const [week,rows] of groups) {
      const row = rows.find(r=>r.day===day);
      if (row) {
        remainder -= row.eligible;
        if (oldest == null || week<oldest) oldest=week;
      }
    }
    if (oldest!=null && remainder>0 && remainder<minimum74) {
      groups.set(oldest,groups.get(oldest).filter(r=>r.day!==day));
    }
  }
  const cohorts = [...groups].filter(([,rows])=>rows.length).sort(([a],[b])=>b-a)
    .map(([week,rows])=>({start:new Date(week*ghDay).toISOString().slice(0,10),rows}));
  return {legacy, report:{minimum:minimum74,total,cohorts}};
}

async function measureReturns72(c, view) {
  const today = Math.floor(c.now / ghDay);
  const mine = c.rows.find(r=>r.kind==='safetyMeasure' && r.actor===c.me && r.id===c.me);
  view.measure = !!mine;
  if (mine && dueVisit74(mine.data,today)) {
    view.visit74 = await visitTicket74(c.reviewSecret,c.me,mine.created_at,mine.data.start,today);
  }
  if (!canReview73(c)) return;
  const {legacy,report} = await retentionReport74(c,today);
  view.retention = legacy;
  view.retention74 = report;
}

function safetyCase72(c, key) {
  c._safetyCases ??= new Map(c.rows.filter(r=>r.kind==='safetyCase').map(r=>[r.id,r]));
  return c._safetyCases.get(key);
}

// The site owner answers for every case, so a block in either direction never
// takes one away from them. Otherwise anyone could block the owner and post
// out of reach. Appointed reviewers step aside from people they have a block
// with, and nobody decides on their own words, report or first decision.
const operator72 = c => c.admins?.[0] === c.me;

function safetyQueue72(c, item) {
  if (!canReview73(c) || item.author === c.me || item.first === c.me || item.reportedByMe ||
      !c.members.has(item.author)) return false;
  if (!operator72(c) && (item.conflict || !c.visible(item.author))) return false;
  return ['referred','held','appealed'].includes(item.phase);
}

function inspected72(c, item) {
  const r = c.rows.find(r => r.kind === 'safetyRead' && r.actor === c.me && r.id === c.me);
  return r?.parent === item.key && r.target === item.author && r.data.phase === item.phase &&
    r.data.version === item.version && r.data.ticket === item.ticket && r.data.until > c.now
      ? r.data.until : null;
}

// One case per reported turn. The server re-resolves a report at decision
// time, excluding the author, reporters and first reviewer, and anyone but the
// site owner who has a block with the author or a reporter.
// A withdrawn text can't be recovered by a pending or stale inspection.
async function safetyReports72(c, forKey, everyone=false) {
  const admin = canReview73(c);
  const preview = admin ? c.rows.find(r=>r.kind==='safetyRead' && r.actor===c.me &&
    r.id===c.me && r.data.until>c.now)?.parent ?? null : null;
  const records = [];
  if (forKey == null || !forKey.startsWith('round:')) {
    const known = c.rows.some(r => r.kind === 'safetyCase' && r.target === c.me);
    if (admin || known || forKey || c.reports?.some(r => r.actor === c.me)) {
      // Never copy the entire body of every flagged post into a queue read.
      const sql = `SELECT e.id AS post, CASE WHEN e.id=? THEN e.body END AS body, e.author_id AS author, e.parent_id,
          e.created_at AS written, r.reason, r.actor, r.created_at AS stamp
        FROM g47_reports r JOIN g47_entries e ON e.id=r.post
        WHERE e.body IS NOT NULL AND e.author_id<>r.actor`;
      const rows = forKey ? await c.db.prepare(sql+' AND e.id=?').bind(preview,forKey).all()
        : admin ? await c.db.prepare(sql+' ORDER BY r.created_at DESC').bind(preview).all()
        : await c.db.prepare(sql+' AND (r.actor=? OR e.author_id=?) ORDER BY r.created_at DESC')
              .bind(preview,c.me,c.me).all();
      for (const row of rows.results) records.push(row);
    }
  }
  const rounds = new Map(c.rows.filter(r=>['roundQuestion','roundAnswer','roundComment'].includes(r.kind))
    .map(r=>[r.id,r]));
  for (const r of c.rows) {
    if (r.kind !== 'roundFlag' || r.data.reason === 'hide' ||
        (forKey && forKey !== 'round:'+r.parent)) continue;
    const turn = rounds.get(r.parent);
    if (!turn || turn.scope !== r.scope || turn.actor === r.actor || turn.actor !== r.target ||
        (!admin && !everyone && r.actor !== c.me && turn.actor !== c.me)) continue;
    const data = turn.data;
    const body = preview !== 'round:'+turn.id ? null
      : turn.kind === 'roundQuestion' ? [data.prompt,...data.choices].join('\n')
      : turn.kind === 'roundAnswer' ? [data.action, data.why].join('\n') : data.body;
    records.push({post:'round:'+turn.id, author:turn.actor, body, written:turn.created_at, actor:r.actor,
      reason:r.data.reason, stamp:r.created_at, parent_id:turn.kind !== 'roundQuestion'});
  }
  const grouped = new Map();
  for (const record of records) {
    const key = record.post;
    if (!['abuse','spam','privacy'].includes(record.reason)) continue;
    const current = safetyCase72(c,key);
    if (current && (current.target !== record.author || current.data.written !== record.written)) continue;
    let item = grouped.get(key);
    if (!item) {
      item = {
        key, author:record.author, first:current?.data.first, phase:current?.data.status || 'referred',
        version:current?.updated_at || record.written,
        body:record.body, written:record.written, reply:!!record.parent_id,
        reason:record.reason, date:current?.updated_at || record.stamp,
        reasons:new Set(), reporters:new Set(), oldest:record.stamp,
        until:current?.data.until || 0,
      };
      grouped.set(key,item);
    }
    item.oldest = Math.min(item.oldest,record.stamp);
    item.reasons.add(record.reason);
    item.reporters.add(record.actor);
    if (record.actor === c.me) {
      item.reportedByMe = true;
      item.reason = record.reason;
    }
    if (c.blocked(c.me,record.actor)) item.conflict = true;
  }
  return [...grouped.values()].sort((a,b)=>b.date-a.date);
}

function canReview73(c) {
  return c.admin === true && !paused72(c);
}

const reviewFilters73 = ['all','overdue','appeals','abuse','privacy','spam'];
const reviewSize73 = 24;
const hour73 = 3600000;

// A ticket is scoped to one reviewer and one version of the evidence.
// The public post id, timestamps, participant ids and other cases never
// accompany the ticket. A changed set of reports requires a fresh read.
async function reviewPage73(c, items) {
  const saved = c.rows.find(r=>r.kind==='safetyList' && r.id===c.me && r.actor===c.me)?.data;
  const filter = reviewFilters73.includes(saved?.filter) ? saved.filter : 'all';
  const counts = Object.fromEntries(reviewFilters73.map(key=>[key,0]));
  const visible = [];
  for (const item of items) {
    if (!safetyQueue72(c,item)) continue;
    const appeal = item.phase === 'appealed';
    item.since = appeal ? item.date : item.oldest;
    item.age = Math.max(0, Math.floor((c.now-item.since)/hour73));
    const groups = ['all',...item.reasons];
    if (item.age>=24) groups.push('overdue');
    if (appeal) groups.push('appeals');
    for(const key of groups) counts[key]++;
    if (groups.includes(filter)) visible.push(item);
  }
  visible.sort((a,b)=>a.since-b.since || a.key.localeCompare(b.key));
  const pages = Math.max(1,Math.ceil(visible.length/reviewSize73));
  const page = Math.min(pages-1, saved?.page || 0);
  const list = visible.slice(page*reviewSize73,(page+1)*reviewSize73);
  if (list.length) {
    const secret = await gaSecret({GHAREEB_PEPPER:c.reviewSecret});
    await Promise.all(list.map(async item=>{
      const snapshot = [item.key,item.phase,item.version,[...item.reasons].sort(),[...item.reporters].sort()];
      item.ticket = await gaKey(secret,'review-v73/'+c.me,JSON.stringify(snapshot));
    }));
  }
  return {list,summary:{counts,filter,page,pages}};
}

// Counts cover public content only. Never query the inbox or join message
// records, even for a moderator. Log entries expose no actor or text.
async function reviewMetrics73(c,items) {
  const blocked = new Set(c.blocks.map(r=>r.target));
  const paused = new Set(), abuse = new Set(), audit = [];
  const stats = {blocked:blocked.size,open:0,overdue:0,appeals:0,hidden:0,restored:0,closed:0};
  for (const item of items) {
    const appeal = item.phase==='appealed';
    if (item.phase==='referred' || item.phase==='held' || appeal) {
      stats.open++;
      if (c.now-(appeal?item.date:item.oldest)>=ghDay) stats.overdue++;
      if (appeal) stats.appeals++;
    }
    if (decided72.has(item.phase)) {
      stats.hidden++;
      if (item.reasons.has('abuse')) abuse.add(item.author);
    }
  }
  for (const row of c.rows) {
    if (row.kind!=='safetyCase') continue;
    if (suppressed72.has(row.data.status) && row.data.until>c.now) paused.add(row.target);
    if (row.data.status==='restored') stats.restored++;
    if (row.data.status==='closed') stats.closed++;
    for (const action of row.data.history) {
      const {choice,at}=action;
      if (choice==='appeal') continue;
      audit.push({choice,at,...(['pause','suspend'].includes(choice)?{hours:action.hours || 24}:{})});
    }
  }
  stats.paused=paused.size;
  stats.abuse=abuse.size;
  stats.audit=audit.sort((a,b)=>b.at-a.at).slice(0,8).map(({at,...r})=>
    ({...r,age:Math.max(0,Math.floor((c.now-at)/hour73))}));
  if(typeof defenseMetrics73==='function') stats.defense=await defenseMetrics73(c);
  return stats;
}

async function safetyAction72(c,input) {
  const choice = input.choice;
  if(choice==='savePlace94'||choice==='read94') {
    const row=c.rows.find(r=>r.kind==='myShelf94'&&r.actor===c.me);
    const data={...row?.data};
    if(choice==='savePlace94'){
      const key=input.scenario;
      if(typeof key!=='string'||typeof input.enabled!=='boolean')ghFail('gh_invalid');
      const visible=roundIndex72(c).questions;
      const valid=k=>roundDetails72.has(k)||visible.has(k);
      const kept=(data.places??[]).filter(k=>valid(k)&&k!==key);
      if(input.enabled){
        if(!valid(key))ghFail('gh_missing',404);
        if(kept.length>=100)ghFail('gh_limit',429);
        kept.unshift(key);
      }
      data.places=kept;
    } else {
      const key=input.receipt;
      if(typeof key!=='string'||key.length>240||!/^[a-zA-Z0-9_-]+\/[a-zA-Z0-9_.:/-]+\/[0-9T:.+Z-]+$/.test(key))ghFail('gh_invalid');
      data.events=[key,...(data.events??[]).filter(k=>k!==key)].slice(0,80);
    }
    c.save({kind:'myShelf94',id:c.me,actor:c.me,data});
    return;
  }
  if(choice==='favorite93'){
    const target=ghId(input.member);
    if(target===c.me || typeof input.enabled!=='boolean')ghFail('gh_invalid');
    const id=c.me+'/'+target;
    if(!input.enabled){c.remove('favorite93',id);return;}
    if(!c.visible(target))ghFail('gh_missing',404);
    const saved=c.rows.filter(r=>r.kind==='favorite93'&&r.actor===c.me);
    if(saved.some(r=>r.target===target))return;
    if(saved.filter(r=>c.visible(r.target)).length>=50)ghFail('gh_limit',429);
    c.save({kind:'favorite93',id,actor:c.me,target,scope:target,data:{}});
    return;
  }
  if(choice==='journey75'){
    if(typeof input.enabled!=='boolean')ghFail('gh_invalid');
    if(!input.enabled)c.remove('journey75',c.me);
    else c.save({kind:'journey75',id:c.me,actor:c.me,data:input.compare92===true?{compare92:true}:{}});
    return;
  }
  if (preferenceNames72.includes(choice) || choice === 'measure') {
    if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
    if (choice === 'measure') {
      const stored = c.rows.find(r=>r.kind==='safetyMeasure' && r.id===c.me);
      if (!input.enabled) {
        if (stored) c.remove('safetyMeasure', c.me);
      } else if (!stored) {
        c.save({kind:'safetyMeasure',id:c.me,actor:c.me,data:{ start:Math.floor(c.now/ghDay), version:74 }});
      }
      return;
    }
    const updated = {...privacy72(c,c.me),[choice]:input.enabled};
    c.save({kind:'safetyPrefs',id:c.me,actor:c.me,data:updated});
    delete c._safetyPrefs;
    if (choice === 'invites' && input.enabled) {
      for (const item of c.rows) {
        if (item.kind === 'extraInvite' && item.target === c.me && !item.data.withdrawn) {
          c.save({...item,data:{...item.data,withdrawn:true}});
        }
      }
    }
    return;
  }
  if (choice !== 'appeal' && !canReview73(c)) ghFail('gh_forbidden',403);
  if (choice === 'reviewFilter') {
    const {filter,page} = input;
    if (!reviewFilters73.includes(filter) || !Number.isSafeInteger(page) || page<0) ghFail('gh_invalid');
    c.save({kind:'safetyList',id:c.me,actor:c.me,data:{filter,page}});
    return;
  }
  if (typeof input.post !== 'string') ghFail('gh_invalid');
  const hours = input.hours === undefined ? 24 : input.hours;
  if (choice==='pause' && ![1,24,72].includes(hours)) ghFail('gh_invalid');
  let item;
  if (choice === 'appeal') {
    const key = input.post;
    ghId(key.startsWith('round:') ? key.slice(6) : key);
    item = (await safetyReports72(c,key))[0];
    if (!item || item.phase !== input.phase || item.version !== input.version ||
        item.phase !== 'hidden' || item.author !== c.me) ghFail('gh_missing',404);
  } else {
    const {list} = await reviewPage73(c,await safetyReports72(c));
    if (typeof input.version !== 'string' || input.post.length!==32 || input.version.length!==32) {
      ghFail('gh_missing',404);
    }
    item = list.find(r=>r.ticket===input.post+input.version && r.phase===input.phase);
    if (!item) ghFail('gh_missing',404);
    if (choice === 'inspect') {
      c.save({kind:'safetyRead',id:c.me,actor:c.me,parent:item.key,target:item.author,
        data:{phase:item.phase,version:item.version,ticket:item.ticket,until:c.now+120000}});
      c.notify.delete(item.author);
      return;
    }
    if (!inspected72(c,item)) ghFail('gh_missing',404);
    if (!(item.phase === 'appealed' ? ['restore','keep'] : ['close','hide','pause']).includes(choice)) {
      ghFail('gh_invalid');
    }
    c.remove('safetyRead',c.me);
  }
  const key = item.key;
  const current = safetyCase72(c,key);
  for (const reporter of item.reporters) c.notify.add(reporter);
  const status = {appeal:'appealed',hide:'hidden',pause:'hidden',keep:'kept',restore:'restored',close:'closed'}[choice];
  const prior = current?.data;
  const history = [...(prior?.history || []),{choice,by:c.me,at:c.now,...(choice==='pause'?{hours}:{})}];
  const until = choice === 'pause' ? c.now+hours*hour73 : choice === 'restore' ? 0 : (prior?.until || 0);
  if (!key.startsWith('round:')) {
    // Keep all existing SQL visibility checks in step with the case.
    // The decision and the read predicate change in the same transaction.
    c.write(c.db.prepare('UPDATE g47_entries SET moderated=? WHERE id=? AND author_id=? AND created_at=?')
      .bind(suppressed72.has(status) ? 1 : 0,key,item.author,item.written));
  }
  // Keep the record on the moderated account, not the reviewer's lifecycle.
  c.save({kind:'safetyCase',id:key,actor:item.author,target:item.author,
    data:{written:item.written,first:prior?.first || c.me,status,until,history}});
  delete c._suppressed;
  delete c._paused;
  delete c._safetyCases;
}

async function safetyView72(c) {
  const prefs = privacy72(c,c.me);
  const view = {admin:canReview73(c),paused:paused72(c),cases:[],queue:[]};
  for (const field of preferenceNames72) view[field] = prefs[field] === true;
  const journey=c.rows.find(r=>r.kind==='journey75' && r.actor===c.me);
  if(journey)view.journey75=true;
  if(journey?.data.compare92===true){
    view.compare92=true;
    view.saw92=journey.data.saw92===true;
    view.opened92=journey.data.opened92===true;
  }
  if(view.admin && operator72(c))view.operator75=true;
  // Owners and appointed reviewers read different explanations.
  if(view.admin && !view.operator75)view.staff83=true;
  await measureReturns72(c,view);
  const items = await safetyReports72(c);
  for (const item of items) {
    const row = {post:item.key,reason:item.reason,reply:item.reply,status:item.phase,
      date:ghDate(item.date),version:item.version};
    if (item.reportedByMe || (item.author === c.me && !['closed','referred'].includes(item.phase))) {
      // A reporter gets a status receipt without a link back to an item
      // they deliberately removed from their own view.
      if(item.reportedByMe) {
        row.post=item.key.startsWith('round:')?'round:reported':'reported';
        delete row.version;
      } else if (item.until>c.now) row.until=ghDate(item.until);
      view.cases.push({...row,mine:!!item.reportedByMe});
    }
  }
  if(typeof ownSuspension86==='function')view.cases.unshift(...ownSuspension86(c));
  if (view.admin) {
    const {list,summary}=await reviewPage73(c,items);
    view.review73={...summary,stats:await reviewMetrics73(c,items)};
    const help=await helpWaiting84(c.db,c.me,operator72(c));
    view.help84=help.support+help.private;
    for(const item of list) {
      const until=inspected72(c,item);
      view.queue.push({post:item.ticket.slice(0,32),version:item.ticket.slice(32),
        reason:item.reason,reasons:[...item.reasons].sort(),reports:item.reporters.size,
        round:item.key.startsWith('round:'),reply:item.reply,status:item.phase,age:item.age,
        ...(until?{body:item.body,previewUntil:ghDate(until)}:{})});
    }
  }
  c.feed.safety67 = view;
}

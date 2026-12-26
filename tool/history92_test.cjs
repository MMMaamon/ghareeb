// Regression checks for viewer-specific history. Synthetic rows vary the
// public feed volume without generating any production activity.
'use strict';
const assert = require('node:assert/strict');
const {test} = require('node:test');
const {randomUUID} = require('node:crypto');
const {fixture} = require('./live_worker_fixture.cjs');

async function setup(t) {
  t.mock.method(globalThis, 'fetch', async () => { throw Error('Network disabled for audit'); });
  const f = await fixture(t);
  const {db} = f;
  const writer = await f.member('audit_actor');
  const reader = await f.member('audit_viewer');
  const other = await f.member('audit_owner');
  const third = await f.member('audit_peer');
  let time = Date.now() - 2200000;
  const add = async (author,topic='life',parent=null) => {
    const id = randomUUID();
    time += 1000;
    await db.prepare('INSERT INTO g47_entries(id,author_id,topic,kind,body,created_at,parent_id) VALUES (?,?,?,?,?,?,?)')
      .bind(id,author.id,topic,parent?'reply':'story','مثال محلي لاختبار العرض رقم '+time,time,parent).run();
    return id;
  };
  const count = async (sql, id) => db.prepare(sql).bind(id).first('n');
  const save = post => reader.submit({op:'save',post,enabled:true});
  return {f,db,writer,reader,other,third,add,count,save};
}
const show = (t, name, data) => t.diagnostic(name+'  '+JSON.stringify(data));
const route = (key, arg={}) => '?history92='+encodeURIComponent(JSON.stringify([{key,...arg}]));
const view = (user,key,extra={}) => user.board(route(key,extra));


test('01 | المنشورات المتاحة لنفس الشخصية', async t => {
  const {writer,reader,other,third,add,count} = await setup(t);
  const profile = s => {
    const rows = s.posts.filter(p => !p.parent_id && p.author_id === writer.id);
    return {posts:rows.length,work:rows.filter(p=>p.topic==='work').length,life:rows.filter(p=>p.topic==='life').length};
  };
  for (let i=0;i<60;i++) await add(writer,i<50?'work':'life');
  show(t,'Before extra activity',profile(await reader.board()));
  for (let i=0;i<100;i++) await add(other);
  await add(writer);
  await third.follow(writer);
  const stored = await count('SELECT COUNT(*) AS n FROM g47_entries WHERE author_id=? AND parent_id IS NULL',writer.id);
  assert.equal(stored,61);
  show(t,'Stored', {posts:stored,work:50,life:11});
  show(t,'Home',profile(await reader.board()));
  show(t,'Member link',profile(await reader.board('?person='+writer.id)));
  show(t,'Follower',profile(await third.board()));
  const key='person:'+writer.id;
  for (const s of [await view(reader,key),await reader.board(route(key)+'&person='+writer.id),await view(third,key),await view(writer,key)]) {
    assert.deepEqual(profile(s),{posts:61,work:50,life:11});
    assert.equal(s.history92[key].postCount,61);
    assert.deepEqual(s.history92[key].topics,['work','life']);
  }
  await reader.block(writer);
  const blocked = await view(reader,key);
  assert.equal(blocked.history92[key].postCount,0);
  assert.deepEqual(blocked.history92[key].topics,[]);
  assert.equal(profile(blocked).posts,0);

});

test('02 | الردود والحفظ بعد نشاط في نقاشات أخرى', async t => {
  const {db,writer,reader,other,third,add,count,save} = await setup(t);
  const thread = await add(other);
  const old = await add(writer,'life',thread);
  for (let i=1;i<81;i++) await add([writer,other,third][i%3],'life',thread);
  await save(old);
  async function sample(label,query='') {
    const s = await reader.board(query);
    const stored = await count('SELECT COUNT(*) AS n FROM g47_entries WHERE parent_id=? AND body IS NOT NULL',thread);
    const bookmarks = await count('SELECT COUNT(*) AS n FROM g47_saved WHERE actor=?',reader.id);
    assert.equal(stored,81);
    show(t,label,{stored,replies:s.posts.filter(p=>p.parent_id===thread).length,
      storedSaved:bookmarks,shownSaved:s.saved.length,oldSavedShown:s.saved.includes(old)});
  }
  await sample('Before');
  const roots = [];
  for(let i=0;i<30;i++) roots.push(await add(i%2?other:third,'work'));
  for(let i=0;i<601;i++) await add([writer,third,other][(i+Math.floor(i/30))%3],'work',roots[i%30]);
  await sample('Home');
  await sample('Root link','?post='+thread);
  await sample('Reply link','?post='+old);
  const key='thread:'+thread;
  assert((await reader.board()).saved.includes(old));
  for(const via of ['', '&post='+thread, '&post='+old]){
    const s=await reader.board(route(key)+via);
    assert.equal(s.history92[key].total,81);
    assert.equal(s.history92[key].items.ids.length,81);
    assert.equal(s.posts.filter(r=>r.parent_id===thread).length,81);
    assert(s.saved.includes(old));
  }

  // A separate, larger collection checks how much of the archive gets returned.
  for(let i=0;i<105;i++){
    const post=await add(other,'work');
    await db.prepare('INSERT INTO g47_saved(actor,post,created_at) VALUES(?,?,?)').bind(reader.id,post,Date.now()).run();
  }
  for(let i=0;i<90;i++) await add(writer,'work');
  await sample('Expanded collection');
  const first=await view(reader,'saved');
  const saved=first.history92.saved.items;
  assert.equal(saved.ids.length,96);
  const next=await view(reader,'saved',{items:saved.next});
  assert.equal(next.history92.saved.items.next,null);
  assert.equal(new Set([...saved.ids,...next.history92.saved.items.ids]).size,106);
  assert(next.history92.saved.items.ids.includes(old));
  assert(next.posts.some(p=>p.id===old));
  await db.prepare("UPDATE g47_entries SET body=NULL WHERE id=?").bind(thread).run();
  const gone=await view(reader,'saved',{items:saved.next});
  assert(!gone.posts.some(p=>p.id===old));
  assert(!gone.history92.saved.items.ids.includes(old));
});

test('03 | سياقان مع شخصين في بيانات الاكتشاف', async t => {
  const {db,writer,reader,other,third,add,save} = await setup(t);
  const a = await add(other,'work');
  await add(writer,'work',a);
  const b = await add(third,'life');
  await add(writer,'life',b);
  const snapshot = async name => {
    const s = await reader.board();
    const ids = new Set(s.posts.map(p=>p.id));
    const rows = s.posts.filter(p=>p.author_id===writer.id && ids.has(p.parent_id));
    show(t,name,{rootCount:s.posts.filter(p=>!p.parent_id).length,
      replyContexts:new Set(rows.map(p=>p.parent_id)).size});
  };
  await snapshot('Initial');
  for (let i=0;i<74;i++) {
    const id=randomUUID();
    await db.prepare('INSERT INTO g47_members(id,account_key,avatar,tag,created_at) VALUES (?,?,?,?,?)')
      .bind(id,'synthetic-'+i,1,3000+i,Date.now()-86400000).run();
    await add({id},'life');
    if(i===72) await snapshot('73 other posts');
  }
  await snapshot('74 other posts');
  const discovered=await view(reader,'discover');
  assert.equal(discovered.posts.filter(p=>p.author_id===writer.id).length,2);
  assert(discovered.posts.some(p=>p.id===a));
  await save(a);
  await snapshot('After viewer saves first root');
});

test('Cursor ties, high volume, nested screens, new writes and viewer reports',async t=>{
 const {db,reader,writer,other,add}=await setup(t);
 const root=await add(other),key='thread:'+root,person='person:'+writer.id;
 const ids=[];
 for(let i=0;i<208;i++)ids.push(await add(writer,'life',root));
 await db.prepare('UPDATE g47_entries SET created_at=? WHERE parent_id=?').bind(Date.now()-5000,root).run();
 const anchor=[...ids].sort()[0];
 const snap=await reader.board('?history92='+encodeURIComponent(JSON.stringify([{key:person},{key,anchor}])));
 assert.equal(snap.history92[person].replyCount,208);
 assert.equal(snap.history92[key].total,208);
 const old=snap.history92[key].items;
 assert(old.ids.includes(anchor));
 await reader.publish('رسالة جديدة وقت القراءة',root);
 const middle=(await view(reader,key,{anchor,items:old.next})).history92[key].items;
 const tail=(await view(reader,key,{anchor,items:middle.next})).history92[key].items;
 const seen=[...old.ids,...middle.ids,...tail.ids];
 assert.equal(seen.length,ids.length);
 assert.deepEqual(new Set(seen),new Set(ids));
 assert.equal(tail.next,null);
 await db.prepare('INSERT INTO g47_reports(actor,post,reason,created_at) VALUES(?,?,?,?)').bind(reader.id,ids[2],'abuse',Date.now()).run();
 const after=await view(reader,person);
 assert.equal(after.history92[person].replyCount,207);
 assert(!after.posts.some(p=>p.id===ids[2]));
 assert.equal((await view(other,person)).history92[person].replyCount,208);
});

test('Meeting counts separate starts, completion and mutual contact',async t=>{
  const {f,writer:host,reader:visitor,other:owner}=await setup(t);
  f.admin(owner.id);
  for(let i=0;i<3;i++) await host.meet({op:'pick',scene:'official00'+(i+1),vote:i});
  await host.meet({op:'open',enabled:true});
  const panel=async()=> (await owner.submit({op:'safety67',choice:'owner83',action:'view'})).meetings92;
  const {meet}=await visitor.meet({op:'start',offset:120});
  assert.deepEqual(await panel(),{starts:1,completed:0,sent:0,answered:0});
  for(let round=0;round<3;round++)await visitor.meet({op:'play',meet:meet.id,round,mine:0,guess:1});
  assert.deepEqual(await panel(),{starts:1,completed:1,sent:0,answered:0});
  await visitor.meet({op:'hello',meet:meet.id,body:'سعيد بسماع وجهة نظرك، ليه اخترت ده؟'});
  assert.deepEqual(await panel(),{starts:1,completed:1,sent:1,answered:0});
  await host.meet({op:'reply',meet:meet.id,body:'القرار ده ريح ضميري وساعد صاحبي.'});
  assert.deepEqual(await panel(),{starts:1,completed:1,sent:1,answered:1});
});

test('Reading signals require new consent, keep two flags only and are revoked',async t=>{
 const {reader,db}=await setup(t);
 const signal=second=>reader.submit({op:'safety67',choice:'compare92',second});
 const consent=(enabled,compare92=false)=>reader.submit({op:'safety67',choice:'journey75',enabled,compare92});
 const bits=async()=>db.prepare("SELECT data FROM g72_items WHERE actor=? AND kind='journey75'").bind(reader.id).first('data');
 await signal(true);assert.equal(await bits(),null);
 await consent(true);await signal(true);assert.equal(await bits(),'{}');
 await consent(false);await consent(true,true);
 await signal(false);await signal(true);await signal(false);
 assert.deepEqual(JSON.parse(await bits()),{compare92:true,saw92:true,opened92:true});
 assert.equal((await reader.board()).safety67.opened92,true);
 await consent(false);await signal(true);assert.equal(await bits(),null);
});

test('93 | Private bookmarks survive an empty feed but never grant contact or cross a block',async t=>{
  const {writer,reader,third,db}=await setup(t);
  const mark=(user,member,enabled=true,status=200)=>
    user.submit({op:'safety67',choice:'favorite93',member:member.id,enabled},status);
  await mark(reader,writer);
  await mark(reader,writer);
  const feed=await reader.board();
  assert.deepEqual(feed.safety67.favorites93,[writer.id]);
  assert(feed.members.some(m=>m.id===writer.id));
  assert(!feed.activity.some(a=>a.actor===writer.id));
  assert.deepEqual((await writer.board()).safety67.favorites93,[]);
  assert.deepEqual((await third.board()).safety67.favorites93,[]);
  await mark(reader,writer,false);
  assert.deepEqual((await reader.board()).safety67.favorites93,[]);
  await mark(reader,writer);
  await mark(writer,reader);
  await writer.block(reader);
  assert.equal(await db.prepare("SELECT count(*) n FROM g72_items WHERE kind='favorite93'").first('n'),0);
  await mark(reader,writer,true,404);
  await writer.submit({op:'block',member:reader.id,enabled:false});
  assert.deepEqual((await reader.board()).safety67.favorites93,[]);
});

test('93 | Page distinct voices across a busy thread, preserving two contexts and excluding hidden turns',async t=>{
  const {db,reader,writer,other,third,add}=await setup(t);
  const one=await add(other),two=await add(third);
  const before=await add(writer,'life',one);
  const second=await add(writer,'life',two);
  const authors=new Set([writer.id]);
  for(let i=0;i<16;i++){
    const id=randomUUID();
    authors.add(id);
    await db.prepare('INSERT INTO g47_members(id,account_key,avatar,tag,created_at) VALUES (?,?,?,?,?)')
      .bind(id,'voice-'+i,1,4100+i,Date.now()-86400000).run();
    await add({id},'life',one);
  }
  for(let i=0;i<490;i++)await add(third,'life',one);
  authors.add(third.id);
  const first=await view(reader,'discover'), page=first.history92.discover.voices;
  assert.equal(page.ids.length,12);
  assert.equal(page.quiet.length,11);
  assert(page.next);
  const last=await view(reader,'discover',{voices:page.next}), next=last.history92.discover.voices;
  assert.equal(next.next,null);
  assert(next.ids.includes(before)&&next.ids.includes(second));
  const speakers=s=>new Set(s.posts.filter(p=>s.history92.discover.voices.ids.includes(p.id)).map(p=>p.author_id));
  assert.equal(speakers(first).intersection(speakers(last)).size,0);
  assert.deepEqual(speakers(first).union(speakers(last)),authors);
  await writer.block(reader);
  const blocked=await view(reader,'discover',{voices:page.next});
  assert(!blocked.history92.discover.voices.ids.includes(before));
  assert(!blocked.history92.discover.voices.ids.includes(second));
});

test('94 | Bookmark types, prompts and reading an individual alert stay private',async t=>{
  const {writer,reader,third,add,save}=await setup(t);
  const thread=await add(reader), first=await add(writer,'work',thread), second=await add(third,'life',thread);
  await save(thread);
  await save(first);
  const posts=await view(reader,'savedPosts94'), replies=await view(reader,'savedReplies94');
  assert.deepEqual(posts.history92.savedPosts94.items.ids,[thread]);
  assert.deepEqual(replies.history92.savedReplies94.items.ids,[first]);
  assert.deepEqual((await view(third,'savedReplies94')).history92.savedReplies94.items.ids,[]);
  const place=(enabled,scenario='friend',status=200)=>reader.submit({
    op:'safety67',choice:'savePlace94',scenario,enabled},status);
  await place(true);
  await place(true);
  await place(true,'unknown',404);
  const feed=await reader.board();
  assert.deepEqual(feed.safety67.places94,['friend']);
  assert(feed.safety67.shelf94);
  assert.deepEqual((await writer.board()).safety67.places94,[]);
  const notification=feed.activity.find(e=>e.post===first);
  assert(notification && feed.activity.some(e=>e.post===second));
  const receipt=[notification.kind,notification.id,notification.created_at].join('/');
  await reader.submit({op:'safety67',choice:'read94',receipt});
  const opened=await reader.board();
  assert.deepEqual(opened.safety67.read94,[receipt]);
  assert.equal(opened.seenAt,feed.seenAt);
  assert.deepEqual((await writer.board()).safety67.read94,[]);
  await place(false);
  assert.deepEqual((await reader.board()).safety67.places94,[]);
  await reader.block(writer);
  assert.deepEqual((await reader.board()).safety67.read94,[]);
  assert.deepEqual((await view(reader,'savedReplies94')).history92.savedReplies94.items.ids,[]);
});

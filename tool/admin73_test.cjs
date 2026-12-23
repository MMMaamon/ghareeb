const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const hour = 3600000;
const safety = async actor => (await actor.board()).safety67;
const report = (actor,post,reason) => actor.submit({op:'report',post,reason});
const filter = (actor,filter,page=0,status=200) =>
  actor.submit({op:'safety67',choice:'reviewFilter',filter,page},status);
const decide = (actor,ticket,choice,status=200,extras={}) =>
  actor.submit({op:'safety67',choice,post:ticket.post,version:ticket.version,phase:ticket.status,...extras},status);

test('Review filters group reports, prioritize older items, exclude conflicted reviewers and never expose identity', async t=>{
  const {member,db,admin}=await fixture(t);
  const author=await member('queueA'),one=await member('queueB'),two=await member('queueC');
  const first=await member('queueD'),second=await member('queueE');
  const body='غلطت في الشغل، وروحت وضّحت للمدير اللي حصل.';
  const older=await author.publish(body);
  const newer=await author.publish('كان ممكن أتعامل بهدوء أكتر في الموقف ده.');
  await report(one,older,'privacy');
  await db.prepare('UPDATE g47_reports SET created_at=? WHERE post=?').bind(Date.now()-26*hour,older).run();
  await report(two,older,'spam');
  await report(one,newer,'abuse');
  await two.block(author);
  assert.equal((await safety(author)).review73,undefined);
  await filter(two,'privacy',0,403);
  admin(author.id,one.id,first.id,second.id);
  assert.equal((await safety(author)).queue.length,0);
  assert.equal((await safety(one)).queue.length,0);
  const page=await safety(first);
  assert.deepEqual(page.review73.counts,{all:2,appeals:0,abuse:1,spam:1,privacy:1,overdue:1});
  assert.equal(page.review73.stats.blocked,1);
  assert.equal(page.review73.stats.open,2);
  assert.equal(page.review73.stats.overdue,1);
  assert.equal(page.queue[0].age,26);
  assert.equal(page.queue[0].reports,2);
  assert.deepEqual(page.queue[0].reasons,['privacy','spam']);
  for(const value of [one.id,two.id,author.id,older,newer,body]) {
    assert.ok(!JSON.stringify(page).includes(value));
  }
  const ticket=page.queue[0];
  assert.notEqual(ticket.post,(await safety(second)).queue[0].post);
  await decide(second,ticket,'inspect',404);
  await decide(first,{...ticket,post:older},'inspect',404);
  await filter(first,'abuse');
  assert.equal((await safety(first)).queue.length,1);
  await decide(first,ticket,'inspect',404);
  await filter(first,'overdue');
  await decide(first,ticket,'inspect');
  assert.equal((await safety(first)).queue[0].body,body);
  await two.block(first);
  await decide(first,ticket,'hide',404);
  assert.equal((await safety(first)).queue.length,0);
  assert.equal((await safety(second)).queue.length,2);
  admin(second.id);
  assert.equal((await safety(first)).review73,undefined);
  await decide(first,ticket,'inspect',403);
});

test('New evidence invalidates an old inspection, restrictions have finite durations and an independent appeal clears them', async t=>{
  const {member,db,admin}=await fixture(t);
  const author=await member('timedA'),one=await member('timedB'),two=await member('timedC');
  const first=await member('timedD'),second=await member('timedE');
  admin(first.id,second.id,author.id);
  const post=await author.publish('سألته عن اللي مضايقه وادّيته وقت يفكر.');
  await report(one,post,'abuse');
  const old=(await safety(first)).queue[0];
  await decide(first,old,'inspect');
  await report(two,post,'privacy');
  await decide(first,old,'hide',404);
  const ticket=(await safety(first)).queue[0];
  assert.equal(ticket.body,undefined);
  await decide(first,ticket,'hide',404);
  await decide(first,ticket,'inspect');
  for(const hours of [0,1.5,'24',null,168]) await decide(first,ticket,'pause',400,{hours});
  await decide(first,ticket,'pause',200,{hours:72});
  const own=await safety(author);
  assert.equal(own.admin,false);
  assert.equal(own.review73,undefined);
  assert.equal(own.paused,true);
  assert.ok(Date.parse(own.cases[0].until)>Date.now()+71*hour);
  await decide(author,own.cases[0],'appeal');
  assert.equal((await safety(first)).queue.length,0);
  await filter(second,'appeals');
  const page=await safety(second);
  assert.equal(page.review73.stats.appeals,1);
  assert.equal(page.review73.stats.abuse,1);
  assert.equal(page.review73.stats.paused,1);
  assert.equal(page.review73.stats.hidden,1);
  assert.deepEqual(page.review73.stats.audit,[{choice:'pause',hours:72,age:0}]);
  assert.equal(page.queue[0].age,0);
  await decide(second,page.queue[0],'inspect');
  await decide(second,page.queue[0],'restore');
  assert.equal((await safety(author)).admin,true);
  const after=(await safety(first)).review73.stats;
  assert.equal(after.restored,1);
  assert.equal(after.paused,0);
  assert.equal(after.abuse,0);
  assert.equal(after.hidden,0);
  assert.deepEqual(after.audit.map(x=>x.choice),['restore','pause']);
  assert.equal(await db.prepare('SELECT moderated FROM g47_entries WHERE id=?').bind(post).first('moderated'),0);
  const next=await author.publish('المرة دي اتكلمنا بصراحة وبقينا أوضح.');
  await report(one,next,'spam');
  const quick=(await safety(first)).queue[0];
  await decide(first,quick,'inspect');
  await decide(first,quick,'pause',200,{hours:1});
  assert.ok(Date.parse((await safety(author)).cases[0].until)<=Date.now()+hour);
  await db.prepare("UPDATE g72_items SET data=json_set(data,'$.until',0) WHERE kind='safetyCase' AND id=?").bind(next).run();
  assert.equal((await safety(author)).paused,false);
  assert.equal((await safety(first)).review73.stats.hidden,1);
});

test('Admin queue paginates real stored reports and rejects unsupported queries',async t=>{
  const {member,db,admin}=await fixture(t);
  const author=await member('batchA'),reporter=await member('batchB'),reviewer=await member('batchC');
  admin(reviewer.id);
  for(let i=0;i<25;i++) {
    const id=randomUUID(),now=Date.now()-1000000+i;
    await db.prepare("INSERT INTO g47_entries(id,author_id,topic,kind,body,created_at) VALUES(?,?,'life','story',?,?)")
      .bind(id,author.id,'موقف مختلف رقم '+i,now).run();
    await db.prepare("INSERT INTO g47_reports(actor,post,reason,created_at) VALUES(?,?,'abuse',?)")
      .bind(reporter.id,id,now+1).run();
  }
  const first=await safety(reviewer);
  assert.equal(first.queue.length,24);
  assert.equal(first.review73.pages,2);
  assert.equal(first.review73.counts.all,25);
  await filter(reviewer,'private',0,400);
  await filter(reviewer,'all',-1,400);
  await filter(reviewer,'all',1);
  const second=await safety(reviewer);
  assert.equal(second.queue.length,1);
  assert.ok(!first.queue.some(row=>row.post===second.queue[0].post));
  await decide(reviewer,second.queue[0],'inspect');
  await decide(reviewer,second.queue[0],'close');
  const done=await safety(reviewer);
  assert.equal(done.review73.pages,1);
  assert.equal(done.review73.page,0);
  assert.equal(done.review73.stats.closed,1);
  assert.equal(done.review73.counts.all,24);
});

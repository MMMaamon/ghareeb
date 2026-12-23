const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture } = require('./live_worker_fixture.cjs');

const view = async user => (await user.board()).safety67;
const preference = (user,choice,enabled) => user.submit({ op:'safety67', choice, enabled });
const decision = (user,row,choice,status=200) =>
  user.submit({ op:'safety67', choice, post:row.post, phase:row.status, version:row.version },status);

test('Live account policy applies to exact public reply target and new followers. Repeated replies are throttled.', async t => {
  const {member} = await fixture(t);
  const a=await member('privacyA'), b=await member('privacyB');
  const post=await a.publish('زميلي كان محتاج حد يسمعه فقعدت معاه.');
  for (const key of ['followers','limitedReplies','invites','quietReplies','quietWatch']) {
    await preference(a,key,true);
    assert.equal((await view(a))[key],true);
    assert.equal((await view(b))[key],false);
  }
  const follow={op:'follow',member:a.id,enabled:true};
  assert.equal((await b.submit(follow,403)).error,'gh_forbidden');
  await preference(a,'followers',false);
  await b.follow(a);
  await preference(a,'followers',true);
  assert.ok((await b.board()).following.includes(a.id));
  const reply=()=>({op:'publish',id:randomUUID(),topic:'life',kind:'reply',parent:post,
    body:'أنا كنت هاسمعه وأفهم منه الأول.'});
  const no=await b.submit(reply(),403);
  assert.equal(no.error,'gh_limited_reply');
  await a.follow(b);
  const yes=reply();
  await b.submit(yes);
  await b.submit(yes);
  await b.submit(reply());
  await b.submit(reply());
  assert.equal((await b.submit(reply(),429)).error,'gh_slow');
  await a.submit({op:'follow',member:b.id,enabled:false});
  assert.equal((await b.submit(reply(),403)).error,'gh_limited_reply');
});

test('Report privacy, read-on-demand, conflict checks, temporary restrictions and an independent appeal',async t=>{
  const {member,admin,db} = await fixture(t);
  const a=await member('caseA'),b=await member('caseB');
  const reviewer=await member('caseC'),second=await member('caseD');
  await a.follow(b);
  await b.follow(a);
  const text='كل ما أحاول أشرح وجهة نظري حد بيقاطعني.';
  const post=await a.publish(text);
  const reply=await reviewer.publish('هتتصرف إزاي لو حصل تاني بكرة؟',post);
  await b.submit({op:'report',post,reason:'abuse'});
  const ticket=(await view(b)).cases[0];
  assert.equal(ticket.post,'reported');
  assert.ok(!JSON.stringify(await b.board()).includes(post));
  assert.equal(ticket.body,undefined);
  assert.equal((await view(a)).cases.length,0);
  assert.equal((await view(reviewer)).queue.length,0);
  await decision(b,{...ticket,post},'hide',403);
  await decision(reviewer,{...ticket,post},'inspect',403);
  admin(a.id,b.id,reviewer.id,second.id);
  assert.equal((await view(a)).queue.length,0);
  assert.equal((await view(b)).queue.length,0);
  const first=(await view(reviewer)).queue[0];
  assert.equal(first.body,undefined);
  assert.ok(!JSON.stringify(first).includes(b.id));
  await decision(reviewer,first,'hide',404);
  await decision(reviewer,first,'inspect');
  assert.equal((await view(reviewer)).queue[0].body,text);
  assert.equal((await view(second)).queue[0].body,undefined);
  await db.prepare("UPDATE g72_items SET data=json_set(data,'$.until',0) WHERE kind='safetyRead' AND actor=?")
    .bind(reviewer.id).run();
  assert.equal((await view(reviewer)).queue[0].body,undefined);
  await decision(reviewer,first,'pause',404);
  await decision(reviewer,first,'inspect');
  await decision(reviewer,first,'pause');
  await decision(second,first,'close',404);
  const hidden=await second.board();
  assert.ok(!hidden.posts.some(p=>p.id===post||p.id===reply));
  assert.ok(!JSON.stringify(hidden).includes(text));
  const own=await view(a);
  assert.equal(own.paused,true);
  assert.equal(own.cases[0].status,'hidden');
  assert.ok(!JSON.stringify(own.cases).includes(b.id));
  assert.equal((await a.submit({op:'publish',id:randomUUID(),kind:'story',topic:'work',
    body:'أنا هاقول للمدير الحقيقة.'},403)).error,'gh_paused');
  assert.equal((await a.send(b,'رسالة موقوفة مؤقتًا',403)).error,'gh_paused');
  assert.equal(await db.prepare('SELECT id FROM g47_direct WHERE sender=?').bind(a.id).first(),null);
  await decision(a,own.cases[0],'appeal');
  assert.equal((await view(reviewer)).queue.length,0);
  const appeal=(await view(second)).queue[0];
  assert.equal(appeal.status,'appealed');
  await decision(reviewer,appeal,'inspect',404);
  await decision(second,appeal,'inspect');
  await decision(second,appeal,'restore');
  assert.equal((await view(a)).paused,false);
  await a.send(b,'رجع التواصل بعد الاعتراض');
  assert.ok((await second.board()).posts.some(p=>p.id===post));
  assert.ok(!(await b.board()).posts.some(p=>p.id===post));
  const row=await db.prepare("SELECT data FROM g72_items WHERE kind='safetyCase' AND id=?").bind(post).first();
  const history=JSON.parse(row.data).history;
  assert.deepEqual(history.map(e=>e.choice),['pause','appeal','restore']);
  assert.deepEqual(history.map(e=>e.by),[reviewer.id,a.id,second.id]);
});

test('A flagged member question hides the correct round without revealing its extra detail',async t=>{
  const {member,admin} = await fixture(t);
  const a=await member('askA'),b=await member('askB'),r=await member('askC');
  const id=randomUUID(),detail='تفصيلة مخفية عن أي شخص لسه ما ردش.';
  const prompt='لو زميلك اتظلم في الشغل هتتكلم ولا تستنى؟';
  await a.submit({op:'place69',task:'create',id,prompt,detail,choices:['أتكلم','أستنى']});
  await b.submit({op:'place69',task:'report',scenario:id,id,reason:'privacy'});
  admin(r.id);
  const row=(await view(r)).queue[0];
  assert.ok(row.round);
  assert.ok(!JSON.stringify(row).includes(id));
  await decision(r,row,'inspect');
  const preview=(await view(r)).queue[0];
  assert.ok(preview.body.includes(prompt));
  assert.ok(!JSON.stringify(preview).includes(detail));
  await decision(r,row,'hide');
  assert.ok(!JSON.stringify((await r.board()).place69).includes(prompt));
  assert.ok(!JSON.stringify((await a.board()).place69).includes(prompt));
});

test('Return measurement is opt-in, records only milestone flags, suppresses a small group and clears on opt-out',async t=>{
  const {member,admin,db}=await fixture(t);
  const a=await member('statsA'),r=await member('statsB');
  admin(r.id);
  const rows=()=>db.prepare("SELECT * FROM g72_items WHERE kind='safetyMeasure' AND actor=?").bind(a.id).first();
  assert.equal((await view(a)).measure,false);
  assert.equal(await rows(),null);
  await preference(a,'measure',true);
  const consent=await rows();
  assert.deepEqual(JSON.parse(consent.data),{start:Math.floor(Date.now()/86400000),version:74});
  for(const day of [1,7,30]) {
    await db.prepare("UPDATE g72_items SET data=json_set(data,'$.start',?) WHERE kind='safetyMeasure' AND actor=?")
      .bind(Math.floor(Date.now()/86400000)-day,a.id).run();
    const due=await view(a);
    assert.equal(due.measure,true);
    assert.equal(JSON.parse((await rows()).data)['d'+day],undefined);
    await a.submit({op:'safety67',choice:'visit',ticket:due.visit74});
    assert.equal(JSON.parse((await rows()).data)['d'+day],1);
    assert.equal((await view(a)).retention,undefined);
    assert.deepEqual((await view(r)).retention,[]);
  }
  await preference(a,'measure',false);
  assert.equal((await view(a)).measure,false);
  assert.equal(await rows(),null);
  // Artificial cohort to check the display threshold without registering
  // extra logins or raising account creation limits.
  const today=Math.floor(Date.now()/86400000);
  for(let n=1;n<=10;n++) {
    const id=randomUUID();
    await db.prepare('INSERT INTO g47_members (id,account_key,avatar,tag,created_at) VALUES(?,?,0,?,?)')
      .bind(id,randomUUID(),-n,Date.now()).run();
    await db.prepare("INSERT INTO g72_items(kind,id,actor,data,created_at,updated_at) VALUES('safetyMeasure',?,?,?,?,?)")
      .bind(id,id,JSON.stringify({start:today-8,...(n<=3?{d1:1}:{}),...(n===1?{d7:1}:{})}),Date.now(),Date.now()).run();
    if(n===9) assert.deepEqual((await view(r)).retention,[]);
  }
  assert.deepEqual((await view(r)).retention,[
    {day:1,eligible:10,returned:3},{day:7,eligible:10,returned:1},
  ]);
  assert.equal((await view(a)).retention,undefined);
});

// Only isolated sessions and a controlled server clock. No real enrollment.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {fixture,credentials} = require('./live_worker_fixture.cjs');

const dayMs = 86400000;
const monday = Date.UTC(2026,11,21)/dayMs;
const view = async user => (await user.board()).safety67;
const opt = (user,enabled) => user.submit({op:'safety67',choice:'measure',enabled});
const visit = ticket => ({op:'safety67',choice:'visit',ticket});
const measurement = async (db,user) => {
  const row = await db.prepare("SELECT data FROM g72_items WHERE kind='safetyMeasure' AND actor=?")
    .bind(user.id).first();
  return row ? JSON.parse(row.data) : null;
};
async function clock(t) {
  const release = await fixture(t);
  let now;
  const when = (day, offset=60_000) => { now=(monday+day)*dayMs+offset; };
  when(0);
  Date.now.mock.mockImplementation(() => now++);
  return {...release,when};
}

test('Opening the feed, background polling and viewing notifications cannot record visits',async t=>{
  const {member,db,when} = await clock(t);
  const a = await member('active'), b = await member('other');
  const pulse = () => db.prepare('SELECT * FROM g72_signals ORDER BY member').all();
  assert.equal((await view(a)).visit74,undefined);
  await a.submit(visit('f'.repeat(64)));
  assert.equal(await measurement(db,a),null);
  await opt(a,true);
  await opt(b,true);
  when(1,-5000);
  assert.equal((await view(a)).visit74,undefined);
  when(1,0);
  const ticket = (await view(a)).visit74;
  assert.match(ticket,/^[a-f0-9]{64}$/);
  assert.equal((await view(a)).visit74,ticket);
  assert.notEqual((await view(b)).visit74,ticket);
  await a.submit({op:'seen'});
  const before = await pulse();
  await b.submit(visit(ticket));
  assert.equal((await measurement(db,b)).d1,undefined);
  await a.submit({...visit(ticket),day:30},400);
  await a.submit(visit(null),400);
  await a.submit(visit('0'.repeat(64)));
  assert.deepEqual(await measurement(db,a),{start:monday,version:74});
  await Promise.all([a.submit(visit(ticket)),a.submit(visit(ticket))]);
  assert.deepEqual(await measurement(db,a),{start:monday,version:74,d1:1});
  assert.equal((await view(a)).visit74,undefined);
  assert.deepEqual(await pulse(),before,'A private measurement generated social signals');
  when(2);
  assert.equal((await view(b)).visit74,undefined);
  await b.submit(visit(ticket));
  assert.equal((await measurement(db,b)).d1,undefined);
});

test('Only the current milestone can be recorded, opt-out erases consent, stale requests cannot recreate it',async t=>{
  const {client,db,when} = await clock(t);
  const login = credentials('returns');
  const user = client();
  await user.account('register',login);
  await user.join(3);
  await opt(user,true);
  when(1);
  const d1 = (await view(user)).visit74;
  when(7);
  await user.account('login',login);
  const d7 = (await view(user)).visit74;
  assert.ok(d7 && d7!==d1);
  await user.submit(visit(d1));
  assert.deepEqual(await measurement(db,user),{start:monday,version:74});
  await user.submit(visit(d7));
  when(30);
  await user.account('login',login);
  const d30 = (await view(user)).visit74;
  await user.submit(visit(d30));
  assert.deepEqual(await measurement(db,user),{start:monday,version:74,d7:1,d30:1});
  await opt(user,false);
  await user.submit(visit(d30));
  assert.equal(await measurement(db,user),null);
  await opt(user,true);
  when(31);
  await user.submit(visit(d1));
  assert.deepEqual(await measurement(db,user),{start:monday+30,version:74});
  const fresh = (await view(user)).visit74;
  assert.ok(fresh && fresh!==d1);
  await Promise.all([opt(user,false),user.submit(visit(fresh))]);
  assert.equal(await measurement(db,user),null);
});

// Create synthetic consenting rows directly for the reporting tests. This
// avoids fake traffic, avoids raising signup quotas and never touches accounts.
function seed(db) {
  let serial = 0;
  return async (age, count, flags = {}, legacy=false) => {
    for (let i=0;i<count;i++) {
      const id = randomUUID(), start = monday-age, created = start*dayMs+10;
      const data = legacy ? {start} : {start,version:74};
      for(const [key,n] of Object.entries(flags)) if(i<n) data[key]=1;
      await db.prepare('INSERT INTO g47_members(id,account_key,avatar,tag,created_at) VALUES(?,?,0,?,?)')
        .bind(id,randomUUID(),--serial,created).run();
      await db.prepare("INSERT INTO g72_items(kind,id,actor,data,created_at,updated_at) VALUES('safetyMeasure',?,?,?,?,?)")
        .bind(id,id,JSON.stringify(data),created,created).run();
    }
  };
}

test('Only active measurements enter new totals. Every week closes after its final Sunday milestone ends UTC',async t=>{
  const {member,admin,db,when} = await clock(t);
  const reviewer = await member('release'), visitor = await member('normal');
  admin(reviewer.id);
  const report = async () => (await view(reviewer)).retention74;
  const insert = seed(db);
  await insert(50,10,{d1:10,d7:10,d30:10},true);
  await insert(42,9,{d1:4,d7:2,d30:1});
  assert.deepEqual(await report(),{minimum:10,total:[],cohorts:[]});
  await insert(42,1);
  await insert(14,10,{d1:5,d7:1});
  await insert(7,10,{d1:7,d7:4});
  await insert(1,10,{d1:2});
  const november = [{day:1,eligible:10,returned:4},{day:7,eligible:10,returned:2},{day:30,eligible:10,returned:1}];
  const december = [{day:1,eligible:10,returned:5},{day:7,eligible:10,returned:1}];
  assert.deepEqual(await report(),{minimum:10,
    total:[{day:1,eligible:30,returned:16},{day:7,eligible:20,returned:3},november[2]],
    cohorts:[{start:'2026-12-07',rows:december},{start:'2026-11-09',rows:november}]});
  when(1);
  const next = await report();
  assert.deepEqual(next.cohorts[0],{start:'2026-12-14',rows:[{day:1,eligible:20,returned:9}]});
  assert.deepEqual(next.total,[{day:1,eligible:40,returned:18},{day:7,eligible:30,returned:7},november[2]]);
  assert.equal((await view(visitor)).retention74,undefined);
  admin();
  assert.equal(await report(),undefined);
});

test('Small residual groups cannot be read by subtraction. Older consents count in totals beyond eight weeks',async t=>{
  const {member,admin,db} = await clock(t);
  const reviewer = await member('minimum');
  admin(reviewer.id);
  const insert = seed(db);
  await insert(42,10,{d1:3});
  await insert(70,1,{d1:1});
  const first = (await view(reviewer)).retention74;
  assert.deepEqual(first.total[0],{day:1,eligible:11,returned:4});
  assert.deepEqual(first.cohorts,[]);
  await insert(70,9);
  const next = (await view(reviewer)).retention74;
  assert.deepEqual(next.total[0],{day:1,eligible:20,returned:4});
  assert.deepEqual(next.cohorts.map(r=>r.start),['2026-11-09']);
});

test('Historical opt-in is preserved, but future reads require explicit acknowledgements',async t=>{
  const {member,db,when} = await clock(t);
  const a = await member('legacy');
  await db.prepare("INSERT INTO g72_items(kind,id,actor,data,created_at,updated_at) VALUES('safetyMeasure',?,?,?,?,?)")
    .bind(a.id,a.id,JSON.stringify({start:monday}),Date.now(),Date.now()).run();
  when(1);
  const active = await view(a);
  assert.ok(active.measure && active.visit74);
  assert.deepEqual(await measurement(db,a),{start:monday});
  await a.submit(visit(active.visit74));
  assert.deepEqual(await measurement(db,a),{start:monday,d1:1});
  await opt(a,false);
  assert.equal(await measurement(db,a),null);
});

test('A full month with independent password accounts uses only voluntary, foreground returns',async t=>{
  const {client,when,admin}=await clock(t);
  // No seeded measurements. Drive the real account API and advance only time.
  const sessions=[];
  for(let i=0;i<15;i++){
    const user=client({'CF-Connecting-IP':'192.0.2.'+(30+i)});
    const login=credentials('reader'+i);
    await user.account('register',login);
    await user.join(i%8);
    if(i<12) await opt(user,true);
    sessions.push({user,login});
  }
  const reviewer=sessions.at(-1);
  admin(reviewer.user.id);
  const signIn=({user,login})=>user.account('login',login);
  const report=async()=> (await view(reviewer.user)).retention74;
  const expected=[];
  for(const [day,count] of [[1,8],[7,6],[30,3]]){
    when(day);
    if(day>1) await signIn(reviewer);
    for(const [index,s] of sessions.slice(0,14).entries()){
      if(day>1) await signIn(s);
      const state=await view(s.user);
      assert.equal(state.retention74,undefined);
      if(index>=12) assert.equal(state.visit74,undefined);
      else assert.ok(state.visit74);
      if(index<count){
        await s.user.submit(visit(state.visit74));
        await s.user.submit(visit(state.visit74));
      }
    }
    assert.deepEqual((await report()).total,expected,'do not include partial observation periods');
    when(day+1);
    expected.push({day,eligible:12,returned:count});
    assert.deepEqual((await report()).total,expected);
  }
  when(37);
  await signIn(reviewer);
  assert.deepEqual((await report()).cohorts,[{start:'2026-12-21',rows:expected}]);
  for(const s of sessions.slice(0,3)){
    await signIn(s);
    await opt(s.user,false);
  }
  assert.deepEqual(await report(),{minimum:10,cohorts:[],total:[]});
});

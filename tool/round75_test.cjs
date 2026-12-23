// Real Worker test, isolated accounts and clock. No synthetic participants
// or sample votes are ever written to the published community.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {fixture}=require('./live_worker_fixture.cjs');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');

test('Every editorial continuation stays in sync with the on-device catalogue',()=>{
  const source=readFileSync(join(__dirname,'../lib/local/round75.dart'),'utf8');
  const worker=readFileSync(join(__dirname,'../edge/rounds72.js'),'utf8');
  const rows=[...worker.matchAll(/\['(official\d{3})', '([^']+)'\]/g)];
  assert.equal(rows.length,100);
  for(const [index,[,key,detail]] of rows.entries()){
    assert.equal(key,'official'+String(index+1).padStart(3,'0'));
    assert.ok(source.replace(/\s+/g,'').includes(("'" + key + "':'" + detail + "'").replace(/\s+/g,'')));
  }
});

test('Editorial prompts have no seeded answers and gate both reveals for each reader', async t=>{
  const {member}=await fixture(t);
  const a=await member('first'),b=await member('last');
  const answer=(scenario,vote)=>({op:'place69',task:'answer',scenario,vote,
    action:'هقابله عشان نقدر نتكلم لوحدنا.',why:'عشان أقدر أفهم منه اللي حصل الأول.'});
  const view=async user=>(await user.board()).place69;
  assert.deepEqual((await view(a)).rounds,{});
  await a.submit(answer('official101',1),404);
  await a.submit(answer('official001',4),400);
  await a.submit(answer('official001',3));
  const mine=await view(a);
  assert.equal(mine.rounds.official001.length,1);
  assert.ok(mine.details71.official001);
  await a.submit({op:'place69',task:'second',scenario:'official001',
    answer:mine.rounds.official001[0].id,vote:0,why:'هغيّر رأيي عشان عرفت حاجة جديدة.'});
  const unseen=await view(b);
  assert.equal(unseen.rounds.official001,undefined);
  assert.equal(unseen.details71?.official001,undefined);
  await b.submit(answer('official001',1));
  const revealed=await view(b);
  assert.equal(revealed.rounds.official001.length,2);
  assert.ok(revealed.rounds.official001.every(row=>!row.second71));
  await b.submit(answer('official100',2));
  assert.equal((await view(b)).rounds.official100.length,1);
  assert.equal((await view(a)).rounds.official100,undefined);
});

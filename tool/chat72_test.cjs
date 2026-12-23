// Register independent accounts and drive the actual encrypted browser client.
// Only the in-memory Worker fixture sees these requests.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {fixture} = require('./live_worker_fixture.cjs');

async function pair(t) {
  const {member,db} = await fixture(t);
  const a = await member('listener'), b = await member('writer');
  await a.follow(b);
  await b.follow(a);
  const {channel} = await a.read(b);
  return {a,b,db,channel,member};
}

test('A reply references a visible message in this channel only and does not copy its ciphertext', async t => {
  const {a,b,db,channel,member} = await pair(t);
  const id = randomUUID(), answer = randomUUID();
  const body = 'شكرًا على إنك سمعتني للنهاية', reply = 'خد الوقت اللي يناسبك';
  await a.direct(b,'send',{id,body});
  const root = await b.read(a);
  assert.equal(await b.open(root,root.messages[0]),body);
  await b.direct(a,'care',{id,channel,care:'heard'});
  assert.equal((await a.read(b)).messages[0].care,'heard');
  await b.direct(a,'care',{id,channel,care:'thanks'});
  assert.equal((await a.read(b)).messages[0].care,'thanks');
  await a.direct(b,'care',{id,channel,care:'thanks'},404);
  await b.direct(a,'care',{id,channel,care:'other'},400);
  await b.direct(a,'care',{id,channel,care:null});
  assert.ok(!('care' in (await a.read(b)).messages[0]));
  await b.direct(a,'care',{id,channel,care:'withYou'});
  await b.direct(a,'send',{id:answer,body:reply,replyTo:id});
  const page = await a.read(b);
  assert.equal(await a.open(page,page.messages[0]),reply);
  assert.deepEqual(page.messages[0].reply,{id,mine:true,before:Date.parse(page.messages[1].createdAt)+1});
  assert.equal((await b.read(a)).messages[0].reply.mine,false);
  for (const x of [await a.board(),await b.read()]) {
    assert.ok(!JSON.stringify(x).includes(id));
    assert.ok(!JSON.stringify(x).includes(answer));
  }
  const c = await member('another');
  await c.follow(b);
  await b.follow(c);
  await b.direct(c,'send',{id:randomUUID(),body:'رسالة لقناة مختلفة',replyTo:id},404);
  assert.deepEqual((await c.read(b)).messages,[]);
  await b.direct(a,'report',{id,reason:'privacy'});
  assert.ok(!('reply' in (await b.read(a)).messages[0]));
  await b.direct(a,'send',{id:randomUUID(),body:'محاولة إعادة الرد',replyTo:id},404);
  await b.direct(a,'care',{id,channel,care:'warmth'},404);
  await a.direct(b,'withdraw',{id});
  const after = await a.read(b);
  assert.ok(!('reply' in after.messages[0]));
  assert.equal(await a.open(after,after.messages[0]),reply);
  assert.equal(await db.prepare('SELECT * FROM g72_dm_meta WHERE message=?').bind(id).first(),null);
});

test('Messages seen privately stay private after restoring read receipts', async t => {
  const {a,b,channel} = await pair(t);
  const id = randomUUID();
  await b.direct(a,'receipts',{channel,enabled:false});
  assert.equal((await b.read(a)).receipts,false);
  await a.direct(b,'send',{id,body:'دي رسالة بإيصال خاص'});
  await b.direct(a,'care',{channel,id,care:'warmth'});
  await b.direct(a,'seen',{id});
  assert.equal((await b.read(a)).messages[0].unread,false);
  assert.equal((await a.read(b)).messages[0].seen,false);
  await b.direct(a,'receipts',{channel,enabled:true});
  const first = (await a.read(b)).messages[0];
  assert.equal(first.seen,false);
  assert.equal(first.care,'warmth');
  const next = randomUUID();
  await a.direct(b,'send',{id:next,body:'رسالة باتفاقنا على القراءة'});
  await b.direct(a,'seen',{id:next});
  assert.equal((await a.read(b)).messages[0].seen,true);
  await b.direct(a,'receipts',{channel,enabled:false});
  assert.equal((await a.read(b)).messages[0].seen,false);
  await b.direct(a,'receipts',{channel,enabled:true});
  assert.equal((await a.read(b)).messages[0].seen,true);
});

test('Either side can independently pause contact and a fresh follow pair has a fresh channel', async t => {
  const {a,b,channel} = await pair(t);
  const id = randomUUID();
  await a.direct(b,'send',{id,body:'قبل الاستراحة'});
  await a.direct(b,'pause',{channel,enabled:true});
  assert.equal((await b.read(a)).paused,true);
  assert.equal((await b.read(a)).pausedByMe,false);
  await b.direct(a,'care',{channel,id,care:'heard'},409);
  await b.send(a,'رسالة وقت الراحة',409);
  await a.send(b,'برضه في وقت الراحة',409);
  await b.direct(a,'pause',{channel,enabled:true});
  await a.direct(b,'pause',{channel,enabled:false});
  assert.equal((await a.read(b)).paused,true);
  await b.direct(a,'pause',{channel,enabled:false});
  await b.send(a,'رسالة بعد الراحة');
  await b.direct(a,'receipts',{channel,enabled:false});
  await a.submit({op:'follow',member:b.id,enabled:false});
  await b.read(a,403);
  await a.follow(b);
  const fresh = await b.read(a);
  assert.notEqual(fresh.channel,channel);
  assert.equal(fresh.receipts,true);
  assert.deepEqual(fresh.messages,[]);
  await b.direct(a,'care',{channel,id,care:'warmth'},403);
  await a.direct(b,'pause',{channel,enabled:true},403);
  await b.direct(a,'send',{id:randomUUID(),body:'رسالة للقناة القديمة',replyTo:id},404);
  await a.block(b);
  await b.direct(a,'presence',{channel:fresh.channel,enabled:true},403);
  await a.read(b,403);
});

test('Typing and presence need both consents, expire, and never publish times or drafts', async t => {
  const {a,b,channel,db} = await pair(t);
  const signal = {channel,enabled:true,typing:true};
  assert.equal((await a.read(b)).sharePresence,false);
  await a.direct(b,'signal',signal,403);
  await a.direct(b,'presence',{channel,enabled:true});
  await a.direct(b,'signal',{...signal,body:'unsubmitted draft'},400);
  await a.direct(b,'signal',signal);
  assert.equal((await b.read(a)).active,false);
  await b.direct(a,'presence',{channel,enabled:true});
  const active = await b.read(a);
  assert.equal(active.active,true);
  assert.equal(active.typing,true);
  assert.doesNotMatch(JSON.stringify(active),/activeUntil|typingUntil|lastSeen|_until/);
  for (const visible of [await a.board(),await b.read()]) {
    assert.doesNotMatch(JSON.stringify(visible),/"(typing|sharePresence|activeUntil|typingUntil|lastSeen)":/);
  }
  await db.prepare('UPDATE g72_dm_prefs SET typing_until=0 WHERE actor=?').bind(a.id).run();
  assert.equal((await b.read(a)).typing,false);
  assert.equal((await b.read(a)).active,true);
  await db.prepare('UPDATE g72_dm_prefs SET active_until=0 WHERE actor=?').bind(a.id).run();
  assert.equal((await b.read(a)).active,false);
  await a.direct(b,'signal',signal);
  await b.direct(a,'pause',{channel,enabled:true});
  assert.equal((await b.read(a)).active,false);
  await a.direct(b,'signal',signal,403);
  await b.direct(a,'pause',{channel,enabled:false});
  await a.direct(b,'signal',signal);
  await a.direct(b,'presence',{channel,enabled:false});
  assert.equal((await b.read(a)).typing,false);
  assert.equal((await b.read(a)).active,false);
});

test('An active safety restriction blocks outgoing messages, reactions and presence, but not removal', async t => {
  const {a,b,db,channel} = await pair(t);
  const id = randomUUID(), own = randomUUID();
  await a.direct(b,'send',{id,body:'رسالة من الطرف الأول'});
  await b.direct(a,'send',{id:own,body:'رسالة من الطرف التاني'});
  await b.direct(a,'care',{channel,id,care:'thanks'});
  await b.direct(a,'presence',{channel,enabled:true});
  const now = Date.now();
  await db.prepare(`INSERT INTO g72_items(kind,id,actor,target,data,created_at,updated_at)
    VALUES('safetyCase',?,?,?,?,?,?)`).bind(randomUUID(),a.id,b.id,
    JSON.stringify({status:'hidden',until:now+60000}),now,now).run();
  assert.equal((await b.send(a,'رسالة محظورة بسبب التقييد',403)).error,'gh_paused');
  assert.equal((await b.direct(a,'care',{channel,id,care:'warmth'},403)).error,'gh_paused');
  await b.direct(a,'signal',{channel,enabled:true,typing:true},403);
  await b.direct(a,'care',{channel,id,care:null});
  await b.direct(a,'withdraw',{id:own});
  const remaining = (await a.read(b)).messages;
  assert.equal(remaining.length,1);
  assert.equal(remaining[0].id,id);
  assert.ok(!('care' in remaining[0]));
});

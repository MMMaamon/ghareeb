// Drive authenticated SSE with deterministic ticks. The Worker, sessions,
// relationships, encrypted client and SQL are shared with the release tests.
const {test} = require('node:test');
const assert = require('node:assert/strict');
const {randomUUID} = require('node:crypto');
const {setImmediate: flush} = require('node:timers/promises');
const {fixture} = require('./live_worker_fixture.cjs');

async function observe(t,client) {
  const r = await client.events();
  assert.equal(r.status,200);
  assert.match(r.headers.get('Content-Type'),/^text\/event-stream/);
  assert.match(r.headers.get('Cache-Control'),/no-store/);
  const reader = r.body.pipeThrough(new TextDecoderStream()).getReader();
  const frames = [];
  let closed = false;
  const reading = (async()=>{
    while (true) {
      const {value,done} = await reader.read();
      if (done) { closed = true; return; }
      frames.push(value);
    }
  })();
  t.after(async()=>{ await reader.cancel(); await reading; });
  const expect = (...kinds) => {
    // Compare entire frames. No public member ids, event subjects, device
    // information, credentials or fragments of private messages can ride along.
    // A keepalive comment carries nothing and follows its own pace.
    assert.deepEqual(frames.splice(0).filter(frame=>frame!==': keepalive\n\n'),kinds.map(k=>'data: '+k+'\n\n'));
  };
  await flush();
  expect('ready');
  return {expect,get closed(){return closed;}};
}

function clock(t) {
  t.mock.timers.enable({apis:['setTimeout']});
  return async()=>{ t.mock.timers.tick(2000); await flush(); };
}

test('Events require a same-origin session for that viewer and end on revocation', async t=>{
  const {client,member} = await fixture(t);
  const a = await member('events');
  assert.equal((await client().events(a.id)).status,401);
  assert.equal((await a.events(null)).status,403);
  assert.equal((await a.events(randomUUID())).status,403);
  assert.equal((await a.events(a.id,{origin:'https://different.example.test'})).status,403);
  assert.equal((await a.events(a.id,{method:'POST'})).status,405);
  const advance = clock(t);
  const stream = await observe(t,a);
  await advance();
  stream.expect();
  await a.account('logout');
  await advance();
  stream.expect('revoked');
  assert.ok(stream.closed);
  assert.equal((await a.events()).status,401);
});

test('Follow invalidates the recipient feed and public posts refresh observers', async t=>{
  const {member} = await fixture(t);
  const a = await member('screen'), b = await member('writer'), c = await member('reader');
  const advance = clock(t);
  const receiver = await observe(t,a), observer = await observe(t,c);
  await b.follow(a);
  await advance();
  receiver.expect('feed');
  observer.expect();
  const id = await b.publish('جربت النهارده أسمع كلام صاحبي للآخر من غير مقاطعة');
  await advance();
  receiver.expect('feed');
  observer.expect('feed');
  assert.ok((await a.board()).posts.some(p=>p.id===id));
  await advance();
  receiver.expect();
  observer.expect();
});

test('Direct invalidations deliver encrypted chat, respect private reads, and stay scoped', async t=>{
  const {member} = await fixture(t);
  const a = await member('from'), b = await member('to'), c = await member('else');
  await a.follow(b);
  await b.follow(a);
  const {channel} = await a.read(b);
  await b.direct(a,'receipts',{channel,enabled:false});
  const advance = clock(t);
  const from = await observe(t,a), to = await observe(t,b), external = await observe(t,c);
  const id = randomUUID(), body = 'رسالة خاصة للتحقق من وصول التنبيه';
  await a.direct(b,'send',{id,body});
  await advance();
  from.expect('direct');
  to.expect('direct');
  external.expect();
  const page = await b.read(a);
  assert.equal(await b.open(page,page.messages[0]),body);
  await b.direct(a,'seen',{id});
  await advance();
  from.expect();
  to.expect('direct');
  external.expect();
  await b.direct(a,'receipts',{channel,enabled:true});
  await b.direct(a,'care',{channel,id,care:'heard'});
  await advance();
  from.expect('direct');
  to.expect('direct');
  external.expect();
  const next = randomUUID();
  await a.direct(b,'send',{id:next,body:'رسالة بإيصال قراءة عادي'});
  await advance();
  from.expect('direct');
  to.expect('direct');
  external.expect();
  await b.direct(a,'seen',{id:next});
  await advance();
  from.expect('direct');
  to.expect('direct');
  external.expect();
  assert.equal((await a.read(b)).messages[0].seen,true);
});

test('Typing only invalidates the consenting peer, and a block ends access immediately', async t=>{
  const {member} = await fixture(t);
  const a = await member('chat1'), b = await member('chat2');
  await a.follow(b);
  await b.follow(a);
  const {channel} = await a.read(b);
  await a.direct(b,'presence',{channel,enabled:true});
  const advance = clock(t), left = await observe(t,a), right = await observe(t,b);
  const signal = {channel,enabled:true,typing:true};
  await a.direct(b,'signal',signal);
  await advance();
  right.expect();
  left.expect();
  await b.direct(a,'presence',{channel,enabled:true});
  await advance();
  right.expect('direct');
  left.expect('direct');
  await a.direct(b,'signal',signal);
  await advance();
  left.expect();
  right.expect('direct');
  assert.equal((await b.read(a)).typing,true);
  await b.block(a);
  await advance();
  right.expect('feed');
  left.expect('feed');
  await a.direct(b,'signal',signal,403);
  await a.read(b,403);
  await advance();
  right.expect();
  left.expect();
});

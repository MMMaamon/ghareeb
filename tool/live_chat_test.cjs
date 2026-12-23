// D1 contract tests. Identities below exist only in this in-memory database.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { createECDH, randomBytes, randomUUID } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { database } = require('./live_test_db.cjs');
const origin='https://community.example.test';
const code=['social','chat'].map(name => readFileSync(join(__dirname,'..','edge',name+'.js'),'utf8')).join('\n');
const handlers=import('data:text/javascript;base64,'+Buffer.from(code+'\nexport { dmUnread };').toString('base64'));

// Wire-format contract tests use opaque random envelopes. Web Crypto runs
// in worker_integration_test.cjs with the real client vault.
const envelope = () => randomBytes(72).toString('hex');
const unusedChannel = () => randomUUID() + ':' + randomUUID();

async function group(t) {
  const env={ DB:database(t,'drizzle/0001_direct.sql') };
  const { social, chat, dmUnread }=await handlers;
  const entries = new Map();
  function browser(account) {
    const self={account};
    async function call(api,{member,payload,headers:extra={},status=200,method}={}) {
      const headers={
        origin, 'Content-Type':'application/json', 'X-Ghareeb':'1',
        ...(self.id ? {'X-Ghareeb-Viewer':self.id}:{}),
        ...(member ? {'X-Ghareeb-Peer':member.id}:{}),...extra,
      };
      const request=new Request(origin+(api===chat?'/api/direct':'/api/community'),{
        headers, method:method || (payload ? 'POST':'GET'),
        body:payload?JSON.stringify({viewer:self.id,...payload}):undefined,
      });
      const result=await api(request,{...env,accountKey:account || null});
      assert.match(result.headers.get('Cache-Control'),/no-store/);
      const data=await result.json();
      assert.equal(result.status,status,api===chat?'chat':'social');
      const serialized=JSON.stringify(data);
      assert.ok(!/person@example|site-subject-|account_key|seen_at|wrapped|backup|proof|recovery/.test(serialized));
      if(api===chat && member && status===200) {
        assert.equal(data.pub,member.pub);
        assert.match(data.channel,/^[a-f0-9-]{36}:[a-f0-9-]{36}$/);
        assert.ok(data.messages.every(m=>!('body' in m) && /^[a-f0-9]{58,9656}$/.test(m.box)));
      } else {
        assert.ok(!/"(?:channel|pub|box|vault)":/.test(serialized),'Peer material outside a private conversation');
      }
      if(status!==200) assert.deepEqual(Object.keys(data),['error']);
      return data;
    }
    self.join=async()=>{
      self.pub=createECDH('prime256v1').generateKeys('hex');
      await env.DB.prepare(`INSERT INTO g48_accounts
        (id,login_key,salt,verifier,rounds,created_at,pub,wrapped,backup,recovery)
        VALUES(?,?,?,?,?,?,?,?,?,?)`).bind(account,randomUUID(),randomUUID(),randomUUID(),100000,
          Date.now(),self.pub,randomBytes(166).toString('hex'),randomBytes(166).toString('hex'),
          randomBytes(32).toString('hex')).run();
      await call(social,{payload:{op:'join',avatar:0,adult:true}});
      self.id=(await call(social)).me.id;
      return self;
    };
    self.board=()=>call(social);
    self.unread=()=>dmUnread(env.DB,self.id);
    self.link=(member,enabled=true,op='follow')=>call(social,{payload:{op,member:member.id,enabled}});
    self.read=(member,status=200,headers)=>call(chat,{member,status,headers});
    self.post=(member,fields,status=200,headers)=>call(chat,{payload:{member:member.id,...fields},status,headers});
    self.send=async(member,body,id=randomUUID(),status=200)=>{
      // Retry the original payload and ID. A changed message must use a new ID.
      const channel=status===403?unusedChannel():(await self.read(member)).channel;
      const retry=entries.get(id);
      const box=retry?.body===body?retry.box:envelope();
      if(!retry) entries.set(id,{body,box});
      return self.post(member,{id,op:'send',box,channel},status);
    };
    self.again=()=>{const tab=browser(account);tab.id=self.id;tab.pub=self.pub;return tab;};
    return self;
  }
  const a=await browser('site-subject-A').join();
  const b=await browser('site-subject-B').join();
  const c=await browser('site-subject-C').join();
  await a.link(b);
  await b.link(a);
  return {a,b,c,db:env.DB,entries,anon:browser(null),pending:browser('site-subject-pending')};
}

test('Direct messages require an internal session, correct viewer and mutual follows',async t=>{
  const {a,b,c,anon,pending}=await group(t);
  await anon.read(b,401);
  await anon.read(b,401,{'oai-authenticated-user-id':a.account, 'X-Ghareeb-Viewer':a.id});
  await pending.read(b,401);
  await a.read(b,403,{'X-Ghareeb-Viewer':b.id});
  await a.read(c,403);
  await a.read(a,403);
  await c.link(b);
  await c.send(b,'ليلة سعيدة',randomUUID(),403);
  await b.read(c,403);
  const msg={op:'send',id:randomUUID(),box:envelope(),channel:(await a.read(b)).channel};
  await a.post(b,{...msg,viewer:b.id},403);
  await a.post(b,msg,403,{origin:'https://elsewhere.example.test'});
  await a.post(b,msg,403,{'X-Ghareeb':'0'});
  await a.post(b,msg,415,{'Content-Type':'text/plain'});
  await a.read(b,403,{origin:'https://elsewhere.example.test'});
  assert.deepEqual((await b.read(a)).messages,[]);
});

test('Retries, no inbox preview, asymmetric reports and deletion',async t=>{
  const {a,b,c,entries}=await group(t);
  const id=randomUUID(),body='اتعلمت منك كتير امبارح';
  await a.send(b,body,id);
  await a.again().send(b,body,id);
  await a.send(b,'تغيير الرسالة',id,400);
  const {box}=entries.get(id);
  assert.deepEqual((await b.again().read(a)).messages.map(m=>[m.id,m.box,m.mine,m.unread]),[[id,box,false,true]]);
  assert.deepEqual((await a.read(b)).messages.map(m=>[m.mine,m.unread]),[[true,false]]);
  const inbox=await b.read();
  assert.equal(inbox.conversations[0].unread,true);
  for(const view of [inbox,await a.board(),await b.board(),await c.board()]) {
    const wire=JSON.stringify(view);
    for(const field of [id,body,box,a.pub,b.pub,c.pub]) assert.ok(!wire.includes(field));
  }
  await c.link(a);
  await a.link(c);
  assert.deepEqual((await c.read(a)).messages,[]);
  for(const op of ['report','withdraw','seen']){
    await c.post(a,{op,id,reason:'abuse'},404);
  }
  await b.post(a,{op:'withdraw',id},404);
  await a.post(b,{op:'report',id,reason:'abuse'},404);
  await b.post(a,{op:'seen',id});
  assert.equal((await b.read()).conversations[0].unread,false);
  await b.post(a,{op:'report',id,reason:'bogus'},400);
  await b.post(a,{op:'report',id,reason:'privacy'});
  assert.equal((await b.read(a)).messages.length,0);
  assert.equal((await a.read(b)).messages.length,1);
  await a.post(b,{op:'withdraw',id});
  assert.equal((await a.read(b)).messages.length,0);
  await a.send(b,body,id,400);
});

test('A blocked member cannot read or send, refollow never restores the prior conversation',async t=>{
  const {a,b}=await group(t);
  const original=(await a.read(b)).channel;
  await a.send(b,'صباح الخير');
  await a.link(b,true,'block');
  for(const [me,peer] of [[a,b],[b,a]]){
    assert.deepEqual((await me.read()).conversations,[]);
    await me.read(peer,403);
    await me.send(peer,'مساء الخير',randomUUID(),403);
  }
  await a.link(b,false,'block');
  await a.read(b,403);
  await b.link(a);
  await a.link(b);
  assert.notEqual((await a.read(b)).channel,original);
  await a.post(b,{op:'send',id:randomUUID(),channel:original,box:envelope()},403);
  assert.deepEqual((await b.read(a)).messages,[]);
  await b.send(a,'فرصة جديدة');
  await b.link(a,false);
  await a.read(b,403);
  await b.link(a);
  assert.deepEqual((await a.read(b)).messages,[]);
});

test('A peer without a public key cannot silently downgrade a conversation',async t=>{
  const {a,b,db}=await group(t);
  const channel=(await a.read(b)).channel;
  await db.prepare('UPDATE g48_accounts SET pub=NULL WHERE id=?').bind(b.account).run();
  for(const [me,peer] of [[a,b],[b,a]]){
    await me.read(peer,409);
    await me.post(peer,{op:'send',id:randomUUID(),channel,box:envelope()},409);
  }
  assert.equal((await db.prepare('SELECT COUNT(*) AS n FROM g47_direct').first()).n,0);
});

test('Reject plaintext and malformed envelopes, even alongside a valid envelope',async t=>{
  const {a,b,db}=await group(t);
  const channel=(await a.read(b)).channel;
  const msg={op:'send',id:randomUUID(),channel};
  for(const body of ['رسالة عادية','٠١٠١٢٣٤٥٦٧٨','https://example.com','   ','يا غبي','ب'.repeat(1201)]){
    await a.post(b,{...msg,body},400);
    await a.post(b,{...msg,box:envelope(),body},400);
  }
  for(const box of [null,42,{},[],true,'', 'ab'.repeat(28),'ab'.repeat(4829),'gh'.repeat(30),'a'.repeat(59),'AB'.repeat(50)]){
    await a.post(b,{...msg,box},400);
  }
  assert.equal((await db.prepare('SELECT COUNT(*) AS n FROM g47_direct').first()).n,0);
  for(const size of [29,4828]){
    const box=randomBytes(size).toString('hex');
    await a.post(b,{...msg,id:randomUUID(),box});
    assert.equal((await b.read(a)).messages[0].box,box);
  }
});

test('The 30 per ten-minute cap also covers withdrawn encrypted messages',async t=>{
  const {a,b}=await group(t);
  const id=randomUUID();
  await a.send(b,'شكراً',id);
  await a.post(b,{op:'withdraw',id});
  const other=randomUUID();
  await a.send(b,'مساء الخير',other);
  for(let i=0;i<28;i++)await a.send(b,'رسالة '+i);
  await a.send(b,'مساء الخير',other);
  await a.send(b,'كلام جديد',randomUUID(),429);
  assert.equal((await b.read(a)).messages.length,29);
});

test('Equal-time sends paginate without duplicates and older receipts leave newer messages unread', async t => {
  const { a, b } = await group(t);
  let now = Date.now();
  t.mock.method(Date, 'now', () => now);
  const first = randomUUID();
  await b.send(a, 'فاكر أول يوم؟', first);
  await a.post(b, {op:'seen', id:first});
  const ids = [first];
  for (let i = 0; i < 84; i++) {
    if (i % 28 === 0) now += 601000;
    const id = randomUUID();
    ids.push(id);
    await a.send(b, 'موقف ' + i, id);
  }
  const page = await b.read(a);
  assert.equal(page.messages.length, 80);
  const older = await b.read(a, 200, {'X-Ghareeb-Before': String(page.before)});
  assert.equal(older.before, null);
  assert.deepEqual(older.messages.filter(m => m.seen).map(m => m.id), [first]);
  const outgoing = await a.read(b, 200, {'X-Ghareeb-Before': String(page.before)});
  assert.ok(outgoing.messages.every(m => !('seen' in m)));
  assert.deepEqual([...page.messages, ...older.messages].map(m => m.id), ids.reverse());
  await b.post(a, {op: 'seen', id: older.messages[0].id});
  assert.equal((await b.read()).conversations[0].unread, true);
  await b.post(a, {op: 'seen', id: page.messages[0].id});
  assert.equal((await b.read()).conversations[0].unread, false);
  await b.read(a, 400, {'X-Ghareeb-Before': 'invalid'});
});

test('Latest send in each direction exposes only a boolean receipt after an explicit read', async t => {
  const {a, b, c} = await group(t);
  const first = randomUUID(), latest = randomUUID(), reply = randomUUID();
  await a.send(b, 'إزيك؟', first);
  await a.send(b, 'أخبار صاحبك إيه؟', latest);
  assert.equal(await b.unread(), true);
  assert.equal(await a.unread(), false);
  assert.equal(await c.unread(), false);
  await b.read();
  const incoming = (await b.read(a)).messages;
  assert.ok(incoming.every(m => !('seen' in m)));
  await b.post(a, {op:'seen', id:first});
  assert.equal(await b.unread(), true);
  const sent = (await a.read(b)).messages;
  assert.equal(sent[0].seen, false);
  assert.ok(!('seen' in sent[1]));
  await b.again().post(a, {op:'seen', id:latest});
  assert.equal(await b.unread(), false);
  await b.send(a, 'اتصالحنا الحمد لله.', reply);
  assert.equal(await a.unread(), true);
  const refreshed = (await a.again().read(b)).messages;
  assert.deepEqual(refreshed.map(m => m.seen), [undefined, true, undefined]);
  assert.deepEqual(Object.keys(refreshed[1]).sort(), ['box','createdAt','id','mine','seen','unread']);
  assert.equal((await b.read(a)).messages[0].seen, false);
  await a.post(b, {op:'seen', id:reply});
  assert.equal((await b.read(a)).messages[0].seen, true);
  assert.equal(await a.unread(), false);
});

test('Badge excludes hidden, withdrawn and disconnected channels and rechecks active mutual pairs', async t => {
  const {a, b, c, anon} = await group(t);
  assert.equal(await anon.unread(), false);
  await c.link(b);
  await b.link(c);
  const reported = randomUUID(), deleted = randomUUID();
  await a.send(b, 'إزيك؟', reported);
  await b.post(a, {op:'report',id:reported,reason:'spam'});
  assert.equal(await b.unread(), false);
  await b.post(a, {op:'seen',id:reported},404);
  await a.send(b, 'ممكن سؤال؟', deleted);
  assert.equal(await b.unread(), true);
  await a.post(b, {op:'withdraw',id:deleted});
  assert.equal(await b.unread(), false);
  assert.equal((await a.read(b)).messages[0].seen, false);
  await a.send(b, 'صباح الخير');
  await c.send(b, 'مساء الخير');
  await b.link(a,false);
  assert.equal(await b.unread(), true);
  await b.link(c,true,'block');
  assert.equal(await b.unread(), false);
  await b.link(a);
  assert.equal(await b.unread(), false);
});

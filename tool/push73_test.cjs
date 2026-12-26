// Local Web Push interoperability and authorization. No external network.
const {test}=require('node:test');
const {randomUUID,randomBytes}=require('node:crypto');
const assert=require('node:assert/strict');
const {fixture}=require('./live_worker_fixture.cjs');
const endpoint='https://fcm.googleapis.com/fcm/send/test:abcdefghijk0123456789';
const endpoint2='https://web.push.apple.com/QAAAAA-abcdef0123456789';
const other='https://updates.push.services.mozilla.com/wpush/v2/abc-defghij0123456789';
async function setup(t) {
  const f=await fixture(t), requests=[];
  const keys=await crypto.subtle.generateKey({name:'ECDSA',namedCurve:'P-256'},true,['sign','verify']);
  const vapid=await crypto.subtle.exportKey('jwk',keys.privateKey);
  f.webPush({vapid,storage:randomBytes(32).toString('base64url')});
  let code=201;
  t.mock.method(globalThis,'fetch',async (url,options)=>{
    requests.push({url,options});
    return new Response(null,{status:code});
  });
  const {member}=f;
  const a=await member('push1'),b=await member('push2');
  const subscribe=(user,url=endpoint)=>user.push({op:'subscribe',endpoint:url});
  return {...f,a,b,subscribe,requests,keys,vapid,reply:value=>code=value};
}

test('Push requires a server session, matching viewer and a browser push provider; no callback URLs',async t=>{
  const {a,b,client,db,subscribe,requests}=await setup(t);
  assert.equal((await client().push(null,401)).error,'gh_login');
  await b.push({op:'subscribe',viewer:a.id,endpoint},403);
  await a.push(null,403,{'X-Ghareeb-Viewer':b.id});
  await a.push({op:'subscribe',endpoint},403,{origin:'https://other.example'});
  for(const url of ['https://example.org/push','http://fcm.googleapis.com/fcm/send/abcde012345678901',
    endpoint+'?q=other',endpoint+'#test',endpoint.replace('googleapis.com','googleapis.com.example'),
    endpoint.replace('https://','https://user@'),endpoint.replace('fcm/send/','x/'),endpoint.replace('.com/','.com:444/')]){
    await a.push({op:'subscribe',endpoint:url},400);
  }
  assert.equal(requests.length,0);
  assert.equal((await subscribe(a)).subscribed,true);
  const stored=await db.prepare('SELECT * FROM g73_devices').first();
  assert.ok(!JSON.stringify(stored).includes('abcdefghijk'));
  assert.equal((await b.push({op:'status',endpoint})).subscribed,false);
  await b.push({op:'test',endpoint},404);
  await b.push({op:'unsubscribe',endpoint});
  assert.equal((await a.push({op:'status',endpoint})).subscribed,true);
  await subscribe(b);
  assert.equal((await a.push({op:'status',endpoint})).subscribed,false);
  await b.account('logout');
  assert.equal(await db.prepare('SELECT 1 FROM g73_devices').first(),null);
  assert.equal(requests.length,0);
});

test('Empty Web Push uses the advertised VAPID key and a valid origin-specific ES256 authorization; test is opt-in and throttled',async t=>{
  const {a,requests,vapid,keys,subscribe}=await setup(t);
  const {key,enabled}=await a.push();
  assert.equal(enabled,true);
  assert.equal(key,Buffer.concat([Buffer.of(4),Buffer.from(vapid.x,'base64url'),Buffer.from(vapid.y,'base64url')]).toString('base64url'));
  await subscribe(a,endpoint2);
  assert.equal(requests.length,0);
  const data=await a.push({op:'test',endpoint:endpoint2});
  assert.equal(data.accepted,true);
  await a.push({op:'test',endpoint:endpoint2},429);
  assert.equal(requests.length,1);
  const [{url,options}]=requests;
  assert.equal(url,endpoint2);
  assert.equal(options.method,'POST');
  assert.equal(options.redirect,'error');
  assert.equal(options.body.byteLength,0);
  const match=options.headers.Authorization.match(/^vapid t=(.+)\.(.+)\.(.+), k=(.+)$/);
  assert.ok(match);assert.equal(match[4],key);
  const [header,claims]=match.slice(1,3).map(x=>JSON.parse(Buffer.from(x,'base64url')));
  assert.equal(header.alg,'ES256');
  assert.equal(claims.aud,'https://web.push.apple.com');
  assert.ok(claims.exp>Date.now()/1000&&claims.exp<Date.now()/1000+3600);
  assert.equal(await crypto.subtle.verify({name:'ECDSA',hash:'SHA-256'},keys.publicKey,
    Buffer.from(match[3],'base64url'),Buffer.from(match[1]+'.'+match[2])),true);
  assert.ok(!JSON.stringify(options).includes(a.id));
});

test('Private messages alert only the authorized recipient, not the sender or another session; withdrawal and read events do not push',async t=>{
  const {a,b,db,requests,subscribe}=await setup(t);
  await a.follow(b);await b.follow(a);
  await subscribe(a,other);await subscribe(b);
  const line='خلينا نقعد مع بعض بعد الشغل.';
  const id=randomUUID();await a.direct(b,'send',{id,body:line});
  assert.deepEqual(requests.map(r=>r.url),[endpoint]);
  assert.ok(!JSON.stringify(requests).includes(line));
  await b.direct(a,'seen',{id});
  await a.direct(b,'withdraw',{id});
  await db.prepare('UPDATE g73_devices SET last_try=0').run();
  await b.push({op:'preferences',endpoint,messages:false,activity:true});
  await a.send(b,'هاستنى لما تكون جاهز للكلام.');
  assert.equal(requests.length,1);
  await b.push({op:'unsubscribe',endpoint});
  assert.equal(await db.prepare('SELECT 1 FROM g73_delivery').first(),null);
});

test('Social alerts honor category switches, muted activity, recipient visibility and provider expiration',async t=>{
  const {a,b,requests,subscribe,db,reply}=await setup(t);
  await subscribe(b,other);
  await a.follow(b);await a.follow(b);
  assert.deepEqual(requests.map(r=>r.url),[other]);
  await db.prepare('UPDATE g73_devices SET last_try=0').run();
  const root=await b.publish('حد جه يساعدني النهارده من غير ما أطلب.');
  await a.publish('التصرف ده بيفرق معايا برضه.',root);
  assert.equal(requests.length,2);
  await db.prepare('UPDATE g73_devices SET last_try=0').run();
  await b.submit({op:'safety67',choice:'quietReplies',enabled:true});
  await a.publish('تفتكر إيه أكتر حاجة ساعدتك؟',root);
  assert.equal(requests.length,2);
  await b.submit({op:'safety67',choice:'quietReplies',enabled:false});
  await b.push({op:'preferences',endpoint:other,messages:true,activity:false});
  await a.publish('لو حبيت تحكي أكتر هاسمعك.',root);
  assert.equal(requests.length,2);
  await b.push({op:'preferences',endpoint:other,messages:true,activity:true});
  reply(410);
  await a.publish('حلو إنك افتكرت الموقف ده.',root);
  assert.equal(requests.length,3);
  assert.equal((await b.push({op:'status',endpoint:other})).subscribed,false);
});

test('Only joined members get group alerts. The provider never receives message text, ciphertext or the group title.',async t=>{
  const {a,b,member,subscribe,requests}=await setup(t);
  const third=await member('push3');
  const audience=[];
  const action=(u,action,data)=>u.submit({op:'ties67',action,...data});
  for(const user of [b,third]){
    await user.follow(a);await a.follow(user);
    await action(a,'request',{member:user.id});
    const link=(await user.board()).ties67.peers.find(p=>p.member===a.id).link;
    await action(user,'accept',{member:a.id,link});
    audience.push({member:user.id,link});
  }
  const id=randomUUID();
  await action(a,'create',{id,mode:'group',text:'أصحاب من زمان',audience});
  await action(b,'join',{room:id});
  const room=(await a.board()).ties67.rooms.find(r=>r.id===id);
  await subscribe(b);await subscribe(third,endpoint2);
  const body='مساء الخير، حابب أسمع رأيكم في موضوع.';
  const msg=await a.sealGroup(room,{id:randomUUID(),body});
  await action(a,'send',msg);
  assert.deepEqual(requests.map(r=>r.url),[endpoint]);
  for(const secret of [body,id,room.text,msg.boxes[0].box])assert.ok(!JSON.stringify(requests).includes(secret));
});

test('Unavailable delivery never rolls back the message; retries are bounded, expired sessions stop receiving',async t=>{
  const {a,b,db,subscribe,reply,requests}=await setup(t);
  await a.follow(b);await b.follow(a);await subscribe(b);reply(503);
  const id=randomUUID();await a.direct(b,'send',{id,body:'اتفقنا نكمّل كلامنا يوم الجمعة.'});
  assert.ok((await b.read(a)).messages.some(m=>m.id===id));
  assert.equal(requests.length,1);
  const stored=await db.prepare('SELECT * FROM g73_devices').first();
  assert.equal(stored.failures,1);
  assert.ok(stored.retry_at>Date.now());
  await db.prepare('UPDATE g48_sessions SET expires_at=1 WHERE fingerprint=?').bind(stored.session).run();
  await db.prepare('UPDATE g73_devices SET last_try=0,retry_at=0').run();
  await a.send(b,'لما ترجع بالسلامة ابقى طمّني.');
  assert.equal(requests.length,1);
});

test('Outcome push respects the per-answer switch and the discussion category independently',async t=>{
  const {a,b,member,subscribe,requests}=await setup(t);
  const c=await member('push3'),d=await member('push4');
  const scenario=randomUUID();
  await a.submit({op:'place69',task:'create',id:scenario,
    prompt:'لو صاحبك طلب رأيك في قراره هتتكلم معاه دلوقتي ولا هتستنى؟',
    choices:['هسأله عن ظروفه','هستنى شوية']});
  for(const actor of [b,c,d]){
    await actor.submit({op:'place69',task:'answer',scenario,vote:0,
      action:'هسأله عن ظروفه في الوقت اللي يناسبه',why:'عايز أسمع منه الأول'});
  }
  const id=(await b.board()).place69.rounds[scenario].find(r=>r.member===b.id).id;
  await subscribe(b,endpoint);await subscribe(c,other);await subscribe(d,endpoint2);
  await b.submit({op:'place69',task:'result93',scenario,id,enabled:false});
  await c.submit({op:'safety67',choice:'quietWatch',enabled:true});
  assert.equal(requests.length,0);
  const result='القرار اتغير لما اتكلمنا بالتفصيل';
  await a.submit({op:'return70',scenario,action:'اتقابلنا بعد الشغل وسمعته',result});
  assert.deepEqual(requests.map(r=>r.url),[endpoint2]);
  assert(!JSON.stringify(requests).includes(result));
});

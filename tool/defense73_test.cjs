// Integration checks use the packaged API, independent browser vaults and an
// isolated SQLite database. No test message, credential or contact leaves it.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { randomUUID } = require('node:crypto');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

const story = body => ({op:'publish', id:randomUUID(), kind:'story', topic:'life', body});
const reply = (parent,body) => ({...story(body), kind:'reply', parent});
const metrics = async account => (await account.board()).safety67.review73?.stats.defense;
const quota = async db => JSON.stringify((await db.prepare('SELECT * FROM g48_quota').all()).results);

test('Public abuse screening covers separated letters, secondary fields and direct threats without a permanent ban', async t => {
  const {member,admin,db} = await fixture(t);
  const a=await member('writer'), b=await member('reader'), reviewer=await member('reviewer');
  admin(reviewer.id);
  const mine=await a.publish('حد قال لي إنت فاشل، وكنت محتاج أتكلم.');
  const root=await b.publish('فيه حاجة أقدر أساعدك فيها؟');
  const attempts=[
    reply(root,'إ نْ ــ ت فَـاااشــل!'),
    {op:'daily67',task:'post',body:'Y.o.u  are  WORTHLESS!'},
    {op:'pick',post:mine,note:'هــفـضـحـك بكرة',lens:'decision'},
    {op:'place69',task:'create',id:randomUUID(),prompt:'لو حصل معاك موقف زي ده هتعمل إيه؟',
      choices:['هسمعه','هاعتذر'],detail:'You are an idiot.'},
    {...reply(root,'أنا هرد دلوقتي.\n\nإنت تافه.'),intent:'voiceLine'},
  ];
  for (const input of attempts) assert.equal((await a.submit(input,400)).error,'gh_abuse');
  assert.equal((await a.submit(story('ممكن أبدأ من جديد.'),429)).error,'gh_slow');
  assert.equal(await metrics(a),undefined);
  assert.deepEqual(await metrics(reviewer),{abuse:6,copy:0,reach:0,signup:0});
  const state=await quota(db);
  for(const phrase of [attempts[0].body, attempts[1].body, attempts[2].note,a.id,b.id]) {
    assert.ok(!state.includes(phrase));
  }
  assert.ok(!(await b.board()).posts.some(p => attempts.some(input => p.id === input.id)));
  await a.submit({op:'report',post:root,reason:'spam'});
  await a.submit({op:'withdraw',post:mine});
  await a.block(b);
  await db.prepare('UPDATE g48_quota SET until_at=0').run();
  await a.publish('رجعت للموقف وطلبت فرصة عشان أشرح.');
  assert.equal((await metrics(reviewer)).abuse,0);
});

test('Copy limits span public surfaces, preserve retry IDs and exempt different members', async t => {
  const {member,admin,db} = await fixture(t);
  const writer=await member('author'), peer=await member('peer');
  const source=await peer.publish('إيه اللي بيخليك تسمع للآخر؟');
  const draft=story('ممكن نفهم الموقف من الناحيتين.');
  await writer.submit(draft);
  await writer.submit({...reply(source, 'ممكن نِفهم المـــوقف من الناحيتين!')});
  await writer.submit({op:'daily67',task:'post',body:'ممكن نفهم الموقف من الناحيتين'});
  const spam=story('ممكن نفهــم... الموقف من النـــاحيتين؟؟');
  assert.equal((await writer.submit(spam,429)).error,'gh_slow');
  await writer.submit(draft);
  await writer.submit({...draft,body:'مش نفس الكلام.'},409);
  await peer.publish(spam.body);
  await writer.publish('اختلفت معاه بس سبت له فرصة يوضح وجهة نظره.');
  assert.equal((await writer.board()).posts.filter(p=>p.id===draft.id).length,1);
  assert.equal(await db.prepare('SELECT 1 FROM g47_entries WHERE id=?').bind(spam.id).first(),null);
  assert.ok(!(await quota(db)).includes('الناحيتين'));
  admin(peer.id);
  assert.equal((await metrics(peer)).copy,1);
});

test('Follow bursts include unfollow cycles, but do not punish retries or prevent removal', async t => {
  const {member,admin,db}=await fixture(t);
  const a=await member('sender'), b=await member('receiver');
  const off={op:'follow',member:b.id,enabled:false};
  for(let i=0;i<6;i++) {
    await a.follow(b);
    await a.follow(b);
    await a.submit(off);
  }
  assert.equal((await a.submit({...off,enabled:true},429)).error,'gh_slow');
  assert.ok(!(await a.board()).following.includes(b.id));
  await b.follow(a);
  await a.block(b);
  admin(a.id);
  assert.equal((await metrics(a)).reach,1);
  await a.submit({op:'block',member:b.id,enabled:false});
  await db.prepare("UPDATE g48_quota SET until_at=0 WHERE bucket NOT LIKE 'd73/%'").run();
  await a.follow(b);
});

test('Mutual-contact invitations share an outreach limit across targets and cancellation does not reset it',async t=>{
  const {member,admin}=await fixture(t);
  const a=await member('inviter'), b=await member('first'), c=await member('second');
  const post=await a.publish('محتاج رأي حد يعرف نوع المواقف دي.');
  for (const peer of [b,c]) { await a.follow(peer); await peer.follow(a); }
  for(let i=0;i<8;i++) {
    const invite={op:'inviteOpinion', post, member:i%2===0 ? b.id : c.id, enabled:true};
    await a.submit(invite);
    await a.submit(invite);
    await a.submit({...invite,enabled:false});
  }
  const edge={op:'ties67',action:'request',member:b.id};
  assert.equal((await a.submit(edge,429)).error,'gh_slow');
  assert.deepEqual((await c.board()).opinionInvites,[]);
  await b.submit({...edge,member:a.id});
  admin(b.id);
  assert.equal((await metrics(b)).reach,1);
});

test('New encrypted conversations are bounded, while existing channels stay available and unreadable to the server',async t=>{
  const {member,db,admin}=await fixture(t);
  const a=await member('origin');
  const peers=[];
  for(const name of ['mona','noor','farah','sara','ammar']) {
    const peer=await member(name);
    await a.follow(peer);
    await peer.follow(a);
    peers.push(peer);
  }
  const privateText='كلام خاص عن اللي حصل امبارح.';
  for(const peer of peers.slice(0,4)) await a.send(peer,privateText);
  assert.equal((await a.send(peers[4],privateText,429)).error,'gh_slow');
  assert.equal((await peers[4].read(a)).messages.length,0);
  await a.send(peers[0],'لسه موجود لو حابب تحكي.');
  await peers[4].send(a,'دلوقتي أقدر أتكلم.');
  await a.send(peers[4],privateText);
  const page=await peers[4].read(a);
  assert.equal(await peers[4].open(page,page.messages[0]),privateText);
  admin(peers[2].id);
  assert.equal((await metrics(peers[2])).reach,1);
  const state=await quota(db);
  for (const value of [privateText,page.channel,page.messages[0].box,a.id]) assert.ok(!state.includes(value));
});

test('Enrollment protects against numbered bursts without tying unrelated households or networks to an identity',async t=>{
  const {client,db,admin}=await fixture(t);
  const owner=client();
  const first=credentials('pattern01');
  await owner.account('register',first);
  await owner.join(1);
  admin(owner.id);
  assert.equal(await client().account('register',first,409),'gh_taken');
  for (const suffix of ['02','٣','۰۴']) await client().account('register',credentials('pattern'+suffix));
  assert.equal(await client().account('register',credentials('pattern05'),429),'gh_limit');
  await client().account('register',credentials('distinct05'));
  await client({'CF-Connecting-IP':'198.51.100.11'}).account('register',credentials('pattern05'));
  assert.equal((await metrics(owner)).signup,1);
  const state=await quota(db);
  for (const value of [first.username,first.password,'pattern','192.0.2.7','198.51.100.11']) {
    assert.ok(!state.includes(value));
  }
});

test('Group invitations count distinct guests and never charge an accepted request twice', async t => {
  const {member,admin,db}=await fixture(t);
  const host=await member('group_host');
  const guest=await member('group_guest');
  const peer=await member('group_peer');
  const audience=[];
  for(const account of [guest,peer]) {
    await host.follow(account);
    await account.follow(host);
    await host.submit({op:'ties67',action:'request',member:account.id});
    const {link}=(await account.board()).ties67.peers.find(p=>p.member===host.id);
    await account.submit({op:'ties67',action:'accept',member:host.id,link});
    audience.push({member:account.id,link});
  }
  const create=()=>({op:'ties67',action:'create',mode:'group',id:randomUUID(),
    audience:[...audience,audience[0]],text:'نتكلم بهدوء عن تجاربنا'});
  for(let n=0;n<6;n++) {
    const invitation=create();
    await host.submit(invitation);
    await host.submit(invitation);
  }
  const over=create();
  assert.equal((await host.submit(over,429)).error,'gh_slow');
  assert.equal((await guest.board()).ties67.rooms.length,6);
  assert.ok(!(await quota(db)).includes(over.text));
  admin(peer.id);
  assert.equal((await metrics(peer)).reach,1);
});

test('The author burst ceiling covers distinct posts, then resets without a ban', async t => {
  const {member} = await fixture(t);
  const a = await member('writer');
  let now = Date.now();
  Date.now.mock.mockImplementation(() => now++);
  for (let i = 0; i < 20; i++) await a.publish('سمعت رأي زميلي في الموقف ' + i);
  const pending = story('هسمع باقي الفريق بكرة.');
  assert.equal((await a.submit(pending,429)).error, 'gh_slow');
  now += 61000;
  assert.equal((await a.submit(pending)).id, pending.id);
});

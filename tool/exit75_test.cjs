// Local-only account lifecycle. Exercise the shipped API and browser vault,
// including two real sessions for one account and an unrelated third user.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {randomUUID}=require('node:crypto');
const {fixture,credentials}=require('./live_worker_fixture.cjs');

async function setup(t){
  const api=await fixture(t);
  const account=credentials('depart'), owner=api.client(), second=api.client();
  await owner.account('register',account);
  await owner.join(2);
  await second.account('login',account);
  const peer=await api.member('other');
  return {...api,owner,peer,second,account};
}

test('Closing requires current session, correct password, matching profile and explicit consent',async t=>{
  const {owner,peer,account,second,db}=await setup(t);
  await owner.account('closeAccount',account,400,false);
  await owner.account('closeAccount',account,403,true,peer.id);
  await owner.account('closeAccount',{...account,password:randomUUID()},401);
  await peer.account('closeAccount',account,401);
  await second.account('logout');
  await second.account('closeAccount',account,401);
  assert.equal((await owner.board()).me.id,owner.id);
  assert.equal((await peer.board()).me.id,peer.id);
  await owner.account('closeAccount',account);
  assert.equal((await db.prepare('SELECT COUNT(*) n FROM g47_members').first()).n,1);
  assert.equal((await owner.board()).signedIn,false);
});

test('Active closure removes access, posts, signals, subscriptions and consent; preserves detached report receipts',async t=>{
  const {owner,peer,second,account,db,admin,client}=await setup(t);
  const old=owner.id;
  admin(old);
  const publicText='هعمل ساندويتش وأروح أشوف زميلي.';
  const post=await owner.publish(publicText);
  const other=await peer.publish('عملت حاجة تساعد زميلي.');
  await owner.publish('ممكن أروح معاك؟',other);
  await peer.publish('طمني على صاحبك.',post);
  await peer.submit({op:'report',post,reason:'privacy'});
  await owner.submit({op:'report',post:other,reason:'abuse'});
  await owner.submit({op:'safety67',choice:'measure',enabled:true});
  await owner.follow(peer);
  await peer.follow(owner);
  const message=randomUUID();
  await owner.direct(peer,'send',{id:message,body:'أهلا يا صاحبي.'});
  await peer.direct(owner,'report',{id:message,reason:'privacy'});
  await peer.send(owner,'كل سنة وأنت طيب.');
  await db.prepare(`INSERT INTO g73_devices(id,member,session,sealed,linked_at)
    SELECT 'one',m.id,s.fingerprint,'test',1 FROM g47_members m
    JOIN g48_sessions s ON s.account_id=m.account_key WHERE m.id=? LIMIT 1`).bind(old).run();
  for (const [from,to] of [[peer.id,old],[old,peer.id]]) {
    await db.prepare(`INSERT INTO g72_items(kind,id,actor,target,scope,data,created_at,updated_at)
      VALUES('support75',?, ?, ?, 'direct', ?,1,1)`).bind(randomUUID(),from,to,
        JSON.stringify({reason:'privacy',copy:publicText})).run();
  }
  const key=await db.prepare('SELECT account_key FROM g47_members WHERE id=?').bind(old).first('account_key');
  await owner.account('closeEmpty',account,409);
  await owner.account('closeAccount',account);
  assert.equal((await owner.board()).signedIn,false);
  assert.equal((await second.board()).signedIn,false);
  await second.account('login',account,401);
  assert.equal((await db.prepare('SELECT COUNT(*) n FROM g48_accounts WHERE id=?').bind(key).first()).n,0);
  assert.equal((await db.prepare('SELECT COUNT(*) n FROM g48_sessions WHERE account_id=?').bind(key).first()).n,0);
  for (const table of ['g73_devices','g72_signals','g47_blocks','g47_follows','g47_members','g72_items',
    'g47_reports','g47_entries','g47_direct','g47_direct_reports']){
    const stored=JSON.stringify((await db.prepare('SELECT * FROM '+table).all()).results);
    assert.ok(!stored.includes(old),table+' retained member id');
    assert.ok(!stored.includes(publicText),table+' retained text');
  }
  assert.equal((await db.prepare('SELECT COUNT(*) n FROM g47_reports').first()).n,2);
  assert.equal((await db.prepare('SELECT COUNT(*) n FROM g47_direct_reports').first()).n,1);
  assert.equal((await db.prepare('SELECT body FROM g47_direct WHERE id=?').bind(message).first()).body,null);
  assert.equal((await db.prepare("SELECT COUNT(*) n FROM g72_items WHERE kind IN ('support75','safetyMeasure')").first()).n,0);
  assert.deepEqual((await db.prepare("SELECT id FROM g72_versions WHERE id LIKE 'reports75/%' ORDER BY id").all()).results.map(r=>r.id),
    ['reports75/0/direct/privacy/received','reports75/0/direct/privacy/sent']);
  const fresh=await peer.board('?person='+old);
  assert.ok(!JSON.stringify(fresh).includes(old));
  assert.ok(!JSON.stringify(fresh).includes('retired/'));
  assert.ok(fresh.posts.some(p=>p.id===other));
  const next=client();
  await next.account('register',account);
  await next.join(2);
  assert.notEqual(next.id,old);
  assert.equal((await next.board()).safety67.admin,false);
  assert.deepEqual((await next.board()).following,[]);
});

test('An active member can close a hosted encrypted room and revoke its envelopes',async t=>{
  const {owner,peer,account,db}=await setup(t);
  await owner.follow(peer);
  await peer.follow(owner);
  await owner.submit({op:'ties67',action:'request',member:peer.id});
  const {link}=(await peer.board()).ties67.peers.find(p=>p.member===owner.id);
  await peer.submit({op:'ties67',action:'accept',member:owner.id,link});
  const room=randomUUID();
  await owner.submit({op:'ties67',action:'create',id:room,mode:'group',
    audience:[{member:peer.id,link}],text:'نشوف بعض'});
  await peer.submit({op:'ties67',action:'join',room});
  const space=(await peer.board()).ties67.rooms.find(r=>r.id===room);
  const envelope=await peer.sealGroup(space,{id:randomUUID(),body:'هنسمع بعض.'});
  await peer.submit({op:'ties67',action:'send',...envelope});
  await owner.account('closeAccount',account);
  assert.deepEqual((await peer.board()).ties67.rooms,[]);
  assert.equal((await db.prepare("SELECT COUNT(*) n FROM g72_items WHERE kind LIKE 'ties%'").first()).n,0);
});

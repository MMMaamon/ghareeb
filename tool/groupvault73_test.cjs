// Independent sessions using the exact WebCrypto client shipped with Flutter.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const {randomUUID,webcrypto}=require('node:crypto');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const vm=require('node:vm');
const source=readFileSync(join(__dirname,'..','web','gh-vault-49.js'),'utf8');
const fail=action=>assert.rejects(action,e=>e.message==='gh_vault');

async function member(username) {
  const tab=vm.createContext({crypto:webcrypto,TextEncoder,TextDecoder});
  vm.runInContext(source,tab);
  const run=async (op,args)=>JSON.parse(await tab.ghVault49(JSON.stringify({op,...args})));
  const login={username,password:randomUUID()};
  const {local,vault}=await run('create',login);
  return {id:randomUUID(),run,pub:vault.pub,local,login,vault};
}

test('Owner, two joined readers and sender copy each obtain a separately authenticated envelope',async()=>{
  const [a,b,c]=await Promise.all(['alice','benny','carol'].map(member));
  const header={room:randomUUID(),epoch:randomUUID(),sender:a.id,id:randomUUID()};
  const body='سمعت رأي تاني، ورجعت اعتذرت. 🌱';
  const boxes=[];
  for(const user of [a,b,c]){
    const args={...header,recipient:user.id};
    const sealed=await a.run('sealGroup',{...args,body,local:a.local,peer:user.pub});
    assert.deepEqual(Object.keys(sealed),['box']);
    assert.match(sealed.box,/^[a-f0-9]+$/);
    assert.equal(sealed.box.length,2*(28+Buffer.byteLength(body)));
    assert.ok(!boxes.includes(sealed.box));
    boxes.push(sealed.box);
    const {local}=await user.run('unlock',{...user.login,vault:user.vault});
    const opened=await user.run('openGroup',{...args,...sealed,local,peer:a.pub});
    assert.deepEqual(opened,{body});
  }
  await fail(c.run('openGroup',{...header,recipient:c.id,local:c.local,peer:a.pub,box:boxes[1]}));
  await fail(c.run('openGroup',{...header,recipient:b.id,local:c.local,peer:a.pub,box:boxes[1]}));
  await fail(a.run('sealGroup',{...header,recipient:b.id,local:a.local,peer:a.pub,body}));
  await fail(a.run('sealGroup',{...header,recipient:a.id,local:a.local,peer:b.pub,body}));
});

test('Group replies authenticate room, membership version, message, direction and parent',async()=>{
  const [a,b]=await Promise.all(['writer','reader'].map(member));
  const msg={room:randomUUID(),epoch:randomUUID(),id:randomUUID(),reply:randomUUID(),sender:b.id,recipient:a.id};
  const args={...msg,local:b.local,peer:a.pub,body:'🤝'.repeat(600)};
  const {box}=await b.run('sealGroup',args);
  assert.equal(box.length,4856);
  const receive={...msg,box,local:a.local,peer:b.pub};
  assert.deepEqual(await a.run('openGroup',receive),{body:args.body});
  for (const change of [
    {id:randomUUID()},{room:randomUUID()},{epoch:randomUUID()},{reply:null},
    {reply:randomUUID()},{sender:randomUUID()},{recipient:randomUUID()},
    {sender:a.id,recipient:b.id},{box:box.slice(2)},{box:box.slice(0,-1)+(box.endsWith('0')?'1':'0')},
  ]) await fail(a.run('openGroup',{...receive,...change}));
  await fail(a.run('open',{...receive,channel:msg.room}));
  const direct=await b.run('seal',{...args,channel:msg.room});
  await fail(a.run('openGroup',{...receive,...direct}));
  for(const change of [
    {room:'wrong'},{epoch:null},{reply:msg.id},{body:''},{body:'س'.repeat(601)},
  ]) await fail(b.run('sealGroup',{...args,...change}));
});

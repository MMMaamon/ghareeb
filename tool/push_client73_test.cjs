// Browser API doubles only: no network, no permission prompt on a real device.
const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const vm=require('node:vm');
const read=name=>fs.readFileSync(path.join(__dirname,'../web/'+name),'utf8');
const script=read('gh-push-73.js');
const worker=read('gh-worker-73.js');
const origin='https://ghareeb.example';
const key=Buffer.from([4,...Array(64).fill(3)]).toString('base64url');
function storage(){
  const m=new Map();
  return {m, getItem:key=>m.get(key)||null,setItem:(k,v)=>m.set(k,v),removeItem:k=>m.delete(k)};
}
function platform(){
  const state={local:storage(),subscription:null,installed:false,enabled:0,removed:0,closed:0};
  const registration={
    active:{scriptURL:origin+'/gh-worker-73.js'},
    getNotifications:async()=>[{close:()=>state.closed++}],
    pushManager:{
      async getSubscription(){return state.subscription;},
      async subscribe(options){
        assert.equal(options.userVisibleOnly,true);
        assert.equal(options.applicationServerKey.length,65);
        assert.equal(options.applicationServerKey[0],4);
        state.enabled++;
        state.subscription={
          endpoint:'https://example.invalid/push/'+state.enabled,
          options:{applicationServerKey:options.applicationServerKey.buffer},
          async unsubscribe(){state.subscription=null;state.removed++;return true;}
        };
        if(state.beforeResult) await state.beforeResult();
        return state.subscription;
      }
    }
  };
  state.serviceWorker={
    async register(url,options){
      assert.equal(url,'/gh-worker-73.js');
      assert.equal(options.scope,'/');
      state.installed=true;
      return registration;
    },
    async getRegistration(){return state.installed?registration:null;},
    ready:Promise.resolve(registration)
  };
  return state;
}
function page(state,{ios=false,standalone=false,permission='default',support=true,request,session=storage()}={}){
  const navigator={
    userAgent:ios?'iPhone':'Desktop',standalone,
    serviceWorker:state.serviceWorker,locks:{request:(key,task)=>task()}
  };
  const counters={requests:0};
  const Notification={permission,requestPermission(){
    counters.requests++;
    if(request)return request();
    Notification.permission='granted';return Promise.resolve('granted');
  }};
  const context={isSecureContext:true,navigator,location:{origin},Notification,sessionStorage:session,
    localStorage:state.local,URL,crypto:globalThis.crypto,atob,matchMedia:()=>({matches:false})};
  if(support)context.PushManager={};
  context.window=context.top=context;
  vm.runInNewContext(script,context);
  async function call(op,args={}){return JSON.parse(await context.ghPush73(JSON.stringify({op,...args})));}
  return {call,counters,session};
}
async function turnOn(p){
  const before=await p.call('probe');
  assert.equal(before.mode,'push');
  assert.equal((await p.call('prepare',{key})).mode,'ready');
  const result=await p.call('enable',{key,lease:before.lease});
  assert.equal(result.mode,'subscribed');
  assert.equal((await p.call('commit',result)).mode,'subscribed');
  return result;
}

test('Detect iOS installation, blocked permission and unsupported push without prompting',async()=>{
  const state=platform();
  for(const [settings,expected] of [[{ios:true},'install'],[{permission:'denied'},'denied'],
      [{support:false},'foreground'],[{ios:true,standalone:true},'push']]){
    const p=page(state,settings);
    assert.equal((await p.call('probe')).mode,expected);
    assert.equal(p.counters.requests,0);
  }
  assert.equal(state.installed,false);
});

test('Registration uses an explicit gesture, decodes VAPID, and retains no endpoint in browser storage',async()=>{
  const state=platform(), p=page(state);
  const probe=await p.call('probe');
  assert.equal((await p.call('prepare',{key:'invalid'})).mode,'error');
  assert.equal((await p.call('prepare',{key})).mode,'ready');
  assert.equal(p.counters.requests,0);
  const pending=p.call('enable',{key,lease:probe.lease});
  assert.equal(p.counters.requests,1,'permission must run before the first async yield');
  const sub=await pending;
  assert.equal(sub.mode,'subscribed');
  assert.equal((await p.call('commit',sub)).mode,'subscribed');
  assert.equal(state.enabled,1);
  for(const s of [state.local,p.session]){
    assert.equal(s.m.size,1);
    assert.match([...s.m.values()][0],/^[0-9a-f]{32}$/);
  }
  const next=await p.call('probe');
  assert.equal(next.endpoint,sub.endpoint);
  assert.equal((await p.call('adopt',{endpoint:next.endpoint,lease:next.lease})).mode,'subscribed');
  assert.equal((await p.call('disable',{endpoint:sub.endpoint})).mode,'off');
  assert.equal(state.removed,1);
  assert.equal(state.closed,1);
  assert.equal(state.local.m.size,0);
});

test('A stale tab may not end another session’s subscription or claim it without consent',async()=>{
  const state=platform(), a=page(state), b=page(state,{permission:'granted'});
  const first=await turnOn(a);
  await b.call('probe');
  assert.equal(state.local.getItem('ghareeb.push.lease.v1'),first.lease);
  const second=await turnOn(b);
  assert.notEqual(first.lease,second.lease);
  assert.equal(first.endpoint,second.endpoint);
  assert.equal(state.enabled,1);
  assert.equal((await a.call('disable',{endpoint:first.endpoint})).mode,'stale');
  await a.call('release');
  assert.equal(state.removed,0);
  await b.call('release');
  assert.equal(state.removed,1);
});

test('Logout while awaiting a grant cancels enrolment',async()=>{
  let grant;
  const state=platform(),p=page(state,{request:()=>new Promise(resolve=>{grant=resolve;})});
  await p.call('prepare',{key});
  const enabling=p.call('enable',{key,lease:''});
  await p.call('release');
  grant('granted');
  assert.equal((await enabling).mode,'stale');
  assert.equal(state.enabled,0);
});
test('Dismissed permission creates no subscription',async()=>{
  const state=platform(),p=page(state,{request:async()=>'default'});
  assert.equal((await p.call('enable',{key,lease:''})).mode,'dismissed');
  assert.equal(state.enabled,0);
});

test('Worker ignores payload, groups notifications and opens only a same-origin live window',async()=>{
  const handlers={},sent=[],opened=[],focused=[];
  let tabs=[];
  const self={
    location:{origin},navigator:{language:'ar-EG'},
    registration:{showNotification:async(title,options)=>sent.push({title,options})},
    clients:{matchAll:async()=>tabs,openWindow:async url=>opened.push(url)},
    addEventListener:(type,fn)=>{handlers[type]=fn;}
  };
  vm.runInNewContext(worker,{self,URL});
  assert.equal(handlers.fetch,undefined);
  async function fire(type){
    let promise;
    handlers[type]({notification:{close(){}}, get data(){throw Error('payload');},
      waitUntil:v=>{promise=v;}});
    assert.ok(promise);
    await promise;
  }
  await fire('push');
  await fire('push');
  assert.equal(sent[0].title,'غريب · عندك نشاط جديد');
  assert.equal(sent[0].options.tag,sent[1].options.tag);
  assert.equal(sent[0].options.renotify,false);
  assert.equal(sent[0].options.body,undefined);
  const tab=url=>({url,focus:async()=>focused.push(url)});
  tabs=[tab('https://other.example/'),tab(origin+'/?demo=1'),tab(origin+'/admin')];
  await fire('notificationclick');
  assert.deepEqual(opened,[origin+'/']);
  tabs.push(tab(origin+'/'));
  await fire('notificationclick');
  assert.deepEqual(focused,[origin+'/']);
  const enrolled={...tab(origin+'/?lite=1'),id:'enrolled'};
  tabs.push(enrolled);
  handlers.message({source:enrolled,data:{type:'ghareeb-push-owner'}});
  await fire('notificationclick');
  assert.deepEqual(focused,[origin+'/',origin+'/?lite=1']);
});

test('An aborted transfer restores the previous tab. Aborted new endpoints are revoked.',async()=>{
  const state=platform(), a=page(state), b=page(state,{permission:'granted'});
  const first=await turnOn(a);
  const before=await b.call('probe');
  await b.call('prepare',{key});
  const second=await b.call('enable',{key,lease:before.lease});
  assert.equal((await b.call('abort',second)).mode,'off');
  await b.call('release');
  assert.equal(state.removed,0);
  assert.equal((await a.call('probe')).lease,first.lease);
  await a.call('release');
  assert.equal(state.removed,1);
  const third=await b.call('enable',{key,lease:''});
  assert.equal((await b.call('abort',third)).mode,'off');
  assert.equal(state.removed,2);
});

test('Logout during browser subscription removes the late endpoint',async()=>{
  const state=platform(), p=page(state,{permission:'granted'});
  let done,started;
  const startedPromise=new Promise(resolve=>{started=resolve;});
  state.beforeResult=()=>new Promise(resolve=>{done=resolve;started();});
  await p.call('prepare',{key});
  const sub=p.call('enable',{key,lease:''});
  await startedPromise;
  await p.call('release');
  done();
  assert.equal((await sub).mode,'stale');
  assert.equal(state.removed,1);
  assert.equal(state.subscription,null);
  assert.equal(state.local.m.size,0);
});
test('Declining permission never creates a subscription',async()=>{
  const state=platform(), p=page(state,{request:async()=>'denied'});
  await p.call('prepare',{key});
  assert.equal((await p.call('enable',{key,lease:''})).mode,'denied');
  assert.equal(state.enabled,0);
});

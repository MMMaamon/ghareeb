const { test } = require('node:test');
const { randomUUID } = require('node:crypto');
const assert = require('node:assert/strict');
const { fixture, credentials } = require('./live_worker_fixture.cjs');

const question = () => ({
  op: 'place69', task: 'create', id: randomUUID(),
  prompt: 'صاحبي طلب مني أعتذر بالنيابة عنه، أتصرف إزاي؟',
  choices: ['هعتذر بالنيابة عنه', 'هقترح نروح سوا'],
  detail: 'عرفت بعد كده إنه حاول يتكلم بس محدش رد عليه.',
});
const answer = scenario => ({
  op: 'place69', task: 'answer', scenario, vote: 1,
  action: 'هسأله لو محتاجني أكون موجود معاه',
  why: 'أفضل إنه يتكلم بكلامه هو',
});
const events = snapshot => snapshot.activity.filter(item => item.kind.startsWith('place'));

test('custom dilemma, private second decision and author follow-up survive reads by independent accounts', async t => {
  const { member } = await fixture(t);
  const host = await member('host'), a = await member('first'), b = await member('second');
  const draft = question(), scenario = draft.id;
  const respond = answer(scenario);
  const outcome = { op:'return70', scenario, action:'اتكلمنا مع بعض وروحنا سوا', result:'اتصالحوا ورجعت صداقتهم' };
  await host.submit(draft);
  await host.submit(draft);
  await host.submit(respond, 403);
  await host.submit(outcome, 404);
  await a.submit({ ...respond, vote:3 }, 400);
  await a.submit(respond);
  await a.submit(respond, 409);
  const first = (await a.board()).place69.rounds[scenario][0];
  const second = { op:'place69', task:'second', scenario, answer:first.id, vote:2, why:'دلوقتي شايف إنه محتاج فرصة تانية' };
  await a.submit(second);
  await a.submit(second, 409);
  const activity = await host.board();
  assert.equal(activity.place69.rounds[scenario][0].second71.why, second.why);
  assert.deepEqual(events(activity).map(e => [e.kind,e.id,e.actor]), [['placeAnswer',first.id,a.id]]);
  await host.block(a);
  assert.ok(!JSON.stringify(await a.board()).includes(draft.detail));
  assert.deepEqual((await host.board()).place69.rounds[scenario],[]);
  assert.deepEqual(events(await host.board()),[]);
  await host.submit({ op:'block', member:a.id, enabled:false });
  assert.equal((await host.board()).place69.rounds[scenario][0].second71.why,second.why);
  await a.submit(outcome, 404);
  await host.submit({ ...outcome, inspiredBy:randomUUID() }, 404);
  await host.submit({ ...outcome, inspiredBy:first.id });
  await host.submit(outcome, 409);
  const participated = await a.board();
  const returned = participated.place69.returns[scenario];
  assert.equal(returned.inspiredBy,first.id);
  assert.deepEqual(events(participated).map(e => [e.kind,e.id]), [['placeReturn',returned.id]]);
  await b.submit({ ...answer('work'), why:'مهم أحافظ على تعب زميلي' });
  const locked = await b.board('?person=' + a.id);
  assert.equal(locked.place69.prompts.length,1);
  assert.equal(locked.place69.prompts[0].prompt,draft.prompt);
  for (const secret of [draft.detail,respond.why,first.id,second.why,returned.id,outcome.result]) {
    assert.ok(!JSON.stringify(locked).includes(secret));
  }
  assert.equal(locked.place69.rounds[scenario],undefined);
  assert.deepEqual(events(locked),[]);
  await b.submit(second,404);
  await b.submit(respond);
  const unlocked = await b.board();
  assert.deepEqual(events(unlocked),[]); // No notice for an outcome predating participation.
  assert.equal(unlocked.place69.details71[scenario],draft.detail);
  assert.equal(unlocked.place69.returns[scenario].result,outcome.result);
  assert.ok(!JSON.stringify(unlocked).includes(second.why));
  const mine = unlocked.place69.rounds[scenario].find(row => row.member === b.id);
  await b.submit(second,404);
  await b.submit({ ...second, answer:mine.id, why:'هختار أساعده في التواصل' });
  const compared = (await b.board()).place69.rounds[scenario];
  assert.equal(compared.find(row => row.member === a.id).second71.why,second.why);
  const undo = { op:'place69', task:'withdrawSecond', scenario, answer:mine.id,
    created_at:compared.find(row => row.member === b.id).second71.created_at };
  await b.submit({ ...undo, created_at:'stale' },404);
  await b.submit(undo);
  assert.ok(!JSON.stringify(await b.board()).includes(second.why));
  await a.submit({ op:'place69', task:'withdraw', scenario, id:first.id });
  assert.equal(Object.hasOwn((await b.board()).place69.returns[scenario],'inspiredBy'),false);
  assert.ok(!JSON.stringify(await a.board()).includes(outcome.result));
  await host.submit({ op:'return70', scenario, withdraw:randomUUID() },404);
  await host.submit({ op:'return70', scenario, withdraw:returned.id });
  assert.ok(!JSON.stringify(await b.board()).includes(outcome.result));
  await b.submit({ op:'place69', task:'delete', scenario },403);
  await host.submit({ op:'place69', task:'delete', scenario });
  assert.ok(!JSON.stringify(await b.board()).includes(scenario));
  await host.submit(draft,400);
});

test('built-in dilemmas use no example votes, gate comments and alerts, and withdraw a whole conversation', async t => {
  const { member } = await fixture(t);
  const a = await member('actor'), b = await member('reader');
  const scenario = 'friend', base = { op:'place69', scenario };
  const respond = answer(scenario);
  assert.deepEqual((await a.board()).place69.rounds,{});
  await a.submit({ ...respond, vote:3 });
  const root = (await a.board()).place69.rounds.friend;
  assert.equal(root.length,1);
  assert.equal(root[0].vote,3);
  const comment = { ...base, task:'comment', answer:root[0].id, body:'ممكن تقول لي إيه خلاك تختار كده؟' };
  const report = { ...base, task:'report', id:root[0].id, reason:'privacy' };
  await a.submit(comment,404);
  await b.submit(comment,404);
  await b.submit(report,404);
  assert.ok(!JSON.stringify(await b.board()).includes(root[0].id));
  await b.submit(respond);
  await b.submit(comment);
  await b.submit(comment,409);
  const first = await a.board();
  const sub = first.place69.rounds.friend[0].comments[0];
  assert.equal(sub.body,comment.body);
  assert.deepEqual(events(first).map(e => [e.kind,e.id,e.actor]), [['placeComment',sub.id,b.id]]);
  const reply = { ...comment, target:sub.id, body:'جربت قبل كده والموقف كان أسهل' };
  await a.submit(reply);
  const received = await b.board();
  const nested = received.place69.rounds.friend[0].comments[1];
  assert.deepEqual(events(received).map(e => [e.kind,e.id,e.actor]), [['placeReply',nested.id,a.id]]);
  await b.submit({ ...reply, target:nested.id },404);
  await b.submit({ ...base, task:'withdraw', id:root[0].id },404);
  await b.submit({ ...base, task:'withdraw', id:received.place69.rounds.friend[1].id });
  const refreshed = await a.board();
  assert.deepEqual(events(refreshed),[]);
  assert.deepEqual(refreshed.place69.rounds.friend[0].comments,[]);
  assert.ok(!JSON.stringify(await b.board()).includes(root[0].id));
  await b.submit(respond);
  assert.deepEqual(events(await b.board()),[]);
  await b.submit(report);
  const reported = await b.board();
  assert.ok(!JSON.stringify(reported.place69).includes(root[0].id));
  assert.ok(!JSON.stringify(events(reported)).includes(root[0].id));
  assert.equal((await a.board()).place69.rounds.friend.length,2);
  await a.block(b);
  assert.equal((await a.board()).place69.rounds.friend.length,1);
  assert.equal((await b.board()).place69.rounds.friend.length,1);
});

test('dilemma validation covers split contact details, absent context, and per-viewer hiding', async t => {
  const { member } = await fixture(t);
  const host = await member('author'), peer = await member('visitor');
  const draft = { ...question(), detail:null }, scenario = draft.id;
  await host.submit({ ...draft, choices:['أستنى','أستنى!'] },400);
  await host.submit({ ...draft, choices:['تصرف تاني','هساعد'] },400);
  await host.submit({ ...draft, detail:draft.prompt },400);
  await host.submit(draft);
  const respond = answer(scenario);
  await host.submit({ op:'safety67', choice:'limitedReplies', enabled:true });
  assert.equal((await peer.submit(respond,403)).error,'gh_limited_reply');
  await host.follow(peer);
  assert.equal((await peer.submit({ ...respond, action:'اتصل على 0123', why:'4567 عشان نتكلم' },400)).error,'gh_contact');
  await peer.submit({ ...respond, why:respond.action },400);
  await peer.submit(respond);
  const first = (await peer.board()).place69.rounds[scenario][0];
  await peer.submit({ op:'place69',task:'second',scenario,answer:first.id,vote:1,why:respond.why },404);
  const comment = { op:'place69',task:'comment',scenario,answer:first.id,body:'فهمت قصدك، شكرًا ليك' };
  await peer.submit({ op:'safety67', choice:'limitedReplies', enabled:true });
  assert.equal((await host.submit(comment,403)).error,'gh_limited_reply');
  await peer.follow(host);
  await host.submit(comment);
  assert.equal(events(await peer.board()).length,1);
  await peer.submit({ op:'place69',task:'hide',scenario });
  const hidden = await peer.board();
  assert.ok(!JSON.stringify(hidden).includes(scenario));
  assert.deepEqual(events(hidden),[]);
  assert.equal((await host.board()).place69.rounds[scenario][0].member,peer.id);
});

test('account erasure drops dependent replies and retires a prompt without keeping the text or author', async t => {
  const { client, member, db } = await fixture(t);
  const owner = client(), login = credentials('round_owner');
  await owner.account('register',login);
  await owner.join(1);
  const peer = await member('round_peer');
  const draft = question();
  await owner.submit(draft);
  await peer.submit(answer(draft.id));
  await owner.submit(answer('street'));
  await peer.submit(answer('street'));
  const street = (await owner.board()).place69.rounds.street.find(row => row.member === owner.id);
  await peer.submit({ op:'place69', task:'comment', scenario:'street', answer:street.id, body:'هتختار كده حتى لو كنت مستعجل؟' });
  await owner.account('closeEmpty',login);
  const left = (await peer.board()).place69;
  assert.equal(left.rounds.street.length,1);
  assert.equal(left.rounds.street[0].member,peer.id);
  assert.ok(!JSON.stringify(left).includes(draft.id));
  const records = await db.prepare("SELECT * FROM g72_items WHERE kind LIKE 'round%'").all();
  assert.equal(records.results.length,1);
  assert.ok(!JSON.stringify(records).includes(owner.id));
  await peer.submit(draft,400);
});

test('93 | A participant controls their own result alert without losing the outcome or changing another answer',async t=>{
  const {member}=await fixture(t);
  const host=await member('author'), a=await member('first'), b=await member('peer');
  const draft=question(), scenario=draft.id;
  await host.submit(draft);
  await a.submit(answer(scenario));
  const id=(await a.board()).place69.rounds[scenario][0].id;
  await b.submit({...answer(scenario),vote:0,why:'الأهم إنهم يتكلموا بهدوء'});
  const set={op:'place69',task:'result93',scenario,id,enabled:false};
  await b.submit(set,404);
  await a.submit(set);
  assert.equal((await a.board()).place69.rounds[scenario].find(r=>r.id===id).quietResult93,true);
  assert(!JSON.stringify((await host.board()).place69).includes('quietResult93'));
  assert(!JSON.stringify((await b.board()).place69).includes('quietResult93'));
  await a.submit({...set,enabled:true});
  assert(!JSON.stringify((await a.board()).place69).includes('quietResult93'));
  await a.submit(set);
  await host.submit({op:'return70',scenario,action:'اتكلمنا مع بعض وروحنا سوا',result:'اتصالحوا ورجعت صداقتهم'});
  const [muted,active]=await Promise.all([a.board(),b.board()]);
  assert.equal(muted.place69.returns[scenario].result,active.place69.returns[scenario].result);
  assert(!events(muted).some(e=>e.kind==='placeReturn'));
  assert(events(active).some(e=>e.kind==='placeReturn'));
  await a.submit(set,404);
});

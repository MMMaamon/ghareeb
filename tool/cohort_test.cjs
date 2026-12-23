// Run node tool/cohort_test.cjs with no dependencies or browser.
// Exercise the exact calculation and review controls shipped in Pilot.html.
'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const vm=require('node:vm');
const html=readFileSync(join(__dirname,'../docs/Pilot.html'),'utf8');
const engine=html.match(/<script id="cohort-engine">([\s\S]*?)<\/script>/)[1];
const report=html.match(/<script>([\s\S]*?)<\/script>/)[1];
new vm.Script(report);
const summarize=vm.runInNewContext(engine+'\nsummarizeCohort');
const parse=s=>JSON.parse(JSON.stringify(summarize(s)));
const sample=html.match(/<pre dir="ltr" id="sample">([\s\S]*?)<\/pre>/)[1];
const fields=['joined','activated','mature','eligible','talked','returned'];
const stats=(s)=>fields.map(id=>parse(s).counts[id]);
const members='member,m1,1,1,pilot,yes\nmember,m2,3,3,pilot,yes';
const both=members+'\nanswer,m1,1,first,live\nanswer,m2,3,first,live';
const reply1='reply,m1,m2,t1,3,live';
const reply2='reply,m2,m1,t1,4,live';
const build=(...rows)=>['through,14',...rows].join('\n');

test('The worked example yields only six totals, through date and incomplete-session count',()=>{
 const expected={counts:{joined:2,activated:1,mature:2,eligible:1,talked:1,returned:1},through:14,pending:0};
 assert.deepEqual(parse(sample),expected);
 const rows=sample.split('\n').slice(1);
 assert.deepEqual(parse('\uFEFF'+build(...rows,...rows.reverse()).replace(/\n/g,'\r\n')+'\r\n'),expected);
 assert.deepEqual(parse(build(...rows)),expected);
});

test('Multiple partners, repeated replies and visits do not double count members',()=>{
 const other='member,m3,1,1,pilot,yes';
 const replies=['reply,m3,m1,t2,2,live','reply,m1,m3,t2,5,live'];
 assert.deepEqual(stats(build(both,other,reply1,reply2,reply2,...replies,'visit,m1,8,live','visit,m1,8,live')),[3,2,3,2,2,1]);
});

test('Both replies must involve the same people on the same thread in the same member window',()=>{
 const extra='member,m3,1,1,pilot,yes';
 for(const row of [reply1,'reply,m2,m1,t2,4,live','reply,m2,m3,t1,4,live','reply,m2,m1,t1,4,practice']){
  assert.equal(parse(build(both,extra,reply1,row)).counts.talked,0);
 }
 // Week of m1 is days 1..7, week of m2 days 3..9.
 for(const [day,expected] of [[7,2],[8,1],[9,1],[10,0]]){
  assert.equal(parse(build(both,reply1,'reply,m2,m1,t1,'+day+',live')).counts.talked,expected);
 }
 // Interactions before the first answer do not create an activation.
 assert.equal(parse(build(members,reply1,reply2)).counts.talked,0);
});

test('First session may cross midnight. Practice and later answers never activate',()=>{
 const roster='member,m1,1,2,pilot,yes\nmember,m2,1,1,pilot,yes';
 assert.deepEqual(stats(build(roster,'answer,m1,2,first,live','answer,m2,1,first,practice','answer,m2,1,later,live','visit,m2,8,live')),[2,1,2,1,0,1]);
 const waiting=parse(build('member,m4,14,open,pilot,yes','answer,m4,14,first,live'));
 assert.equal(waiting.pending,1);
 assert.equal(waiting.counts.joined,0);
});

test('Consent withdrawal, trial accounts and staff do not contribute as participants or reciprocal counterparts',()=>{
 for(const flag of ['pilot,no','team,yes','trial,yes','trial,no']){
  const excluded=build(both.replace('m2,3,3,pilot,yes','m2,3,3,'+flag),reply1,reply2,'visit,m2,10,live');
  assert.deepEqual(stats(excluded),[1,1,1,1,0,0]);
 }
});

test('Exact D7 and complete windows only, including the last intake day',()=>{
 const recent=build('member,m3,14,14,pilot,yes','answer,m3,14,first,live');
 assert.deepEqual(stats(recent),[1,1,0,0,0,0]);
 assert.deepEqual(stats(recent.replace('through,14','through,21')+'\nvisit,m3,21,live'),[1,1,1,1,0,1]);
 const interim=build(both,reply1,reply2,'visit,m1,8,live','visit,m2,8,live').replace('through,14','through,8');
 assert.deepEqual(stats(interim),[2,2,1,1,1,1]);
 for(const event of ['visit,m1,7,live','visit,m1,9,live','visit,m1,8,practice','reply,m1,m2,t1,8,live']){
  assert.equal(parse(build(both,event)).counts.returned,0);
 }
});

test('Reject ambiguous, impossible, oversized or private input without including the source in errors',()=>{
 const unsafe=['','through,0','through,22','through,1','through,04','private'.repeat(150000),sample.replace('through,14','through,2')];
 for(const row of [
  'member,m1,1,1,pilot,no','member,m3,15,15,pilot,yes','member,m3,2,1,pilot,yes',
  'member,m3,2,2,pilot','member,m3,2,2,pilot,maybe','member,m3,1,1,team,yes,private',
  'member,private,1,1,pilot,yes','member,m01012345678,1,1,pilot,yes','member,m3,1,1,private,yes',
  '=formula','<script>', 'visit,m1,8,live,private','answer,m1,2,first,live','answer,m1,1,first,live,private',
  'reply,m1,m1,t1,1,live','reply,m1,m2,t1,1,live','reply,m1,m3,t1,4,live',
  'reply,m1,m2,t0001,3,live','visit,m1,15,live','visit,m2,1,live','visit,m1,08,live',
  'visit,m1,1e1,live','visit,m1,1.5,live','visit,m1,8,unknown','message,m1,8,live','visit,M1,8,live',
  'visit,m1,8,live\u202e','visit,m1,8,live\n\nvisit,m1,8,live',
 ]) unsafe.push(build(both,row));
 unsafe.push(build('member,m3,1,open,pilot,yes','answer,m3,1,later,live'));
 unsafe.push('through,21\nmember,m3,15,15,pilot,yes');
 for(const source of unsafe) assert.throws(()=>parse(source),error=>{
  assert.doesNotMatch(error.message,/private|<script>|01012345678|formula/);
  return error.constructor.name==='CohortError';
 });
});

// Minimal UI fixture, not a browser. Verify the aggregate-only transfer boundary.
function fixture(){
 const nodes={},saves=[];
 const $=id=>nodes[id]??={value:'',textContent:'',hidden:true};
 const context={$,fmt:String,countIds:fields,checkIds:['ready','period','safety','quality'],
   decisionIds:['action','basis','owner','metric'],permit:false,window:{addEventListener(){}},
   confirm:()=>context.permit,update:()=>{},persist:()=>saves.push(fields.map(id=>$(id).value))};
 const binding=report.slice(report.indexOf('let fileRevision='),report.indexOf("$('print').onclick"));
 vm.runInNewContext(engine+'\n'+binding,context);
 function choose(source){
   $('events').files=[{size:source.length??1,text:async()=>source}];
   return $('events').onchange();
 }
 return {$,saves,choose,context};
}

test('Preview never commits a report by itself. On confirmation, previous approvals reset, unresolved safety remains',async()=>{
 const {$,saves,choose,context}=fixture();
 $('joined').value='50';
 $('action').value='expand';
 $('period').value='done';
 $('safety').value='block';
 await choose(sample);
 assert.equal($('applyCounts').disabled,false);
 assert.doesNotMatch($('preview').textContent,/m1|t1|m2/);
 $('applyCounts').onclick();
 assert.deepEqual(saves,[]);
 assert.equal($('joined').value,'50');
 context.permit=true;
 $('applyCounts').onclick();
 assert.deepEqual(saves,[['2','1','2','1','1','1']]);
 assert.equal($('action').value,'');
 assert.equal($('period').value,'');
 assert.equal($('safety').value,'block');
 assert.equal($('reviewCounts').hidden,true);
});

test('Cancel, pending, incomplete, empty and invalid files cannot overwrite. Out-of-order reads get dropped',async()=>{
 const {$,saves,choose,context}=fixture();
 context.permit=true;
 for(const source of [sample.replace('through,14','through,13'),build(both,'member,m3,14,open,pilot,yes'),build('member,m3,1,2,trial,yes')]){
  await choose(source);
  assert.equal($('applyCounts').disabled,true);
  $('applyCounts').onclick();
 }
 let resolve;
 const initial=choose(new Promise(r=>resolve=r));
 await choose('bad');
 resolve(sample);await initial;
 assert.equal($('reviewCounts').hidden,true);
 $('applyCounts').onclick();
 await choose(sample);
 $('cancelCounts').onclick();
 $('applyCounts').onclick();
 await choose(Promise.reject(new Error('private')));
 assert.doesNotMatch($('preview').textContent,/private/);
 assert.deepEqual(saves,[]);
});

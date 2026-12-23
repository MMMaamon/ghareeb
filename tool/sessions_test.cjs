// Run the exact in-document score sheet against a minimal in-memory form.
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const html = fs.readFileSync(path.join(__dirname,'../docs/Sessions.html'),'utf8');
const script = html.split('<script>')[1].split('</script>')[0];
const empty = 'GHR1:----:----:----:----:----';

function form(initial, noStorage=false) {
  const cells = {};
  class Control {
    value=''; children=[]; textContent=''; hidden=false;
    set id(id) { cells[id] = this; this.name=id; }
    get id() { return this.name; }
    append(...nodes){ this.children.push(...nodes); }
    appendChild(node){ this.append(node); }
    replaceChildren(){ this.children=[]; }
    insertRow(){ return new Control(); }
    insertCell(){ return new Control(); }
    setAttribute(){}
    add(){}
    focus(){}
    select(){ this.selected=true; }
  }
  for(const [,id] of html.matchAll(/ id="([a-zA-Z]+)"/g)) new Control().id=id;
  const state={cells, confirm:false, raw:initial, prompts:0};
  const document={
    createElement:()=>new Control(),
    getElementById:id=>cells[id],
  };
  const localStorage={
    getItem:()=>state.raw,
    setItem:(k,v)=>{ if(noStorage) throw Error('locked'); state.raw=v; }
  };
  vm.runInNewContext(script,{
    document,localStorage,Option:class {}, navigator:{},
    confirm:()=>{state.prompts++;return state.confirm}
  });
  state.inspect=code=>{
    cells.incoming.value=code;
    cells.incoming.oninput();
    cells.preview.onclick();
  };
  return state;
}

test('Partial scores travel both ways only after explicit review and consent',()=>{
  const x=form(), c=x.cells;
  assert.equal(c.outgoing.value, empty);
  c.r00.value='y'; c.r00.onchange();
  const original=c.outgoing.value;
  assert.equal(original,'GHR1:y---:----:----:----:----');
  const code='GHR1:yn--:yyyy:--yy:-n--:yyyy';
  x.inspect(' '+code+' ');
  assert.equal(c.incomingRows.children.length,5);
  assert.equal(c.pending.hidden,false);
  assert.equal(c.outgoing.value,original);
  c.apply.onclick();
  assert.equal(x.prompts,1);
  assert.equal(c.outgoing.value,original);
  x.confirm=true;c.apply.onclick();
  assert.equal(c.outgoing.value,code);
  assert.equal(form(x.raw).cells.outgoing.value,code);
  assert.match(c.verdict.textContent,/إرسال تقدير/);
  assert.equal(c.pending.hidden,true);
});

test('Malformed, stale and cancelled transfers never change accepted scores',()=>{
  const x=form(), c=x.cells;
  c.r11.value='n'; c.r11.onchange(); x.confirm=true;
  const before=x.raw;
  for(const invalid of ['','GHR1:yyyy','GHR2:yyyy:yyyy:yyyy:yyyy:yyyy',
    empty+'-','GHR1:yyyy:yyyy:yyyy:yyyy:yyyX',empty+'<img>']){
    x.inspect(invalid);
    assert.equal(c.pending.hidden,true);
    c.apply.onclick();
    assert.equal(x.raw,before);
  }
  x.inspect(empty);c.incoming.value='GHR1:yyyy:yyyy:yyyy:yyyy:yyyy';c.apply.onclick();
  x.inspect(empty);c.cancel.onclick();c.apply.onclick();
  x.inspect(empty);c.r11.onchange();c.apply.onclick();
  assert.equal(x.prompts,0);
  assert.equal(x.raw,before);
});

test('F1 requires five complete sessions with at least four full successes',()=>{
  const x=form(), c=x.cells;
  x.confirm=true;
  x.inspect('GHR1:yyyy:yyyy:yyyy:yyyy:yn--');c.apply.onclick();
  assert.match(c.verdict.textContent,/غير مكتملة/);
  x.inspect('GHR1:yyyy:yyyy:yyyy:yyyy:ynyy');c.apply.onclick();
  assert.match(c.verdict.textContent,/حقّقت/);
  x.inspect('GHR1:yyyy:yyyy:yyyy:nyyy:ynyy');c.apply.onclick();
  assert.match(c.verdict.textContent,/الهدف/);
  c.reset.onclick();
  assert.equal(c.outgoing.value,empty);
  assert.equal(c.incoming.value,'');
});

test('Failed storage and clipboard access preserve the manually selectable code', async()=>{
  const x=form('{bad',true), c=x.cells;
  c.r01.value='y';c.r01.onchange();
  assert.match(c.storage.textContent,/تعذّر الحفظ/);
  await c.copy.onclick();
  assert.ok(c.outgoing.selected);
  assert.equal(c.outgoing.value,'GHR1:-y--:----:----:----:----');
});

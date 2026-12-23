// Offline, fictional values only. Run node tool/budget_test.cjs
'use strict';
const {test}=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const {readFileSync}=require('node:fs');
const {join}=require('node:path');
const read=name=>readFileSync(join(__dirname,'../docs/',name+'.html'),'utf8');
const html=read('Budget');
const engine=html.match(/<script id="budget-engine">([\s\S]+?)<\/script>/)[1];
const ui=html.match(/<script>([\s\S]+?)<\/script>/)[1];
const {calculateBudget,price}=vm.runInNewContext(engine+'\n({calculateBudget,price})');
const example={currency:'EGP',limit:'600',fee:'155',cycles:'2',people:'40',attempts:'3',sms:'0.25',extra:'45'};
const calc=(overrides={})=>calculateBudget({...example,...overrides});
test('Multiple billing cycles, repeat sends and one allowance for the entire pilot',()=>{
 const result=calc();
 assert.equal(result.quantity,120n);
 assert.equal(result.hosting,310000000n);
 assert.equal(result.messages,30000000n);
 assert.equal(result.total,385000000n);
 assert.equal(result.lower,377500000n);
 assert.equal(result.upper,392500000n);
 assert.equal(result.balance,215000000n);
 assert.equal(calc({people:'30'}).total,result.lower);
 assert.equal(calc({people:'50'}).total,result.upper);
});
test('Arabic, Persian digits, fractional prices and no implicit conversion',()=>{
 const result=calc({currency:'USD',fee:'۱۵۵',cycles:'٢',people:'۴۰',attempts:'٣',sms:'٠٫٢۵',limit:'٣٨٥',extra:'٤٥'});
 assert.equal(result.balance,0n);
 assert.equal(result.total,calc().total);
 assert.match(price(1000001n,'USD'),/١٫٠٠٠٠٠١ دولار/);
 assert.match(price(500000n,'EGP'),/٠٫٥٠ ج/);
});
test('Exact comparison down to millionths and explicit zero charges',()=>{
 const free={fee:'0',extra:'0',sms:'0',limit:'0'};
 assert.equal(calc(free).total,0n);
 assert.equal(calc({...free,sms:'0.000001',limit:'0.000119'}).balance,-1n);
 assert.equal(calc({...free,sms:'0.000001',limit:'0.000120'}).balance,0n);
 assert.equal(calc({...free,sms:'0.000001',limit:'0.000121'}).balance,1n);
 assert.equal(calc({...free,fee:'999999999999.999999',cycles:'999'}).hosting,999999999999999999n*999n);
});
test('Reject missing values, unsupported currency, ambiguous prices and invalid counts',()=>{
 for(const field of Object.keys(example)) assert.ok(calc({[field]:''}).errors[field]);
 for(const field of ['sms','fee','limit','extra']){
  for(const value of ['0.0000001','2,00','-1','١٬٥٠٠','۱۲٫۳٫۴','1e5','Infinity','10.','1 000','9999999999999','hello']){
   assert.ok(calc({[field]:value}).errors[field]);
  }
 }
 for(const field of ['cycles','attempts','people']){
  for(const value of ['-1','۰','1.1','1000','1e1']) assert.ok(calc({[field]:value}).errors[field]);
 }
 for(const value of ['29','51']) assert.ok(calc({people:value}).errors.people);
 assert.ok(calc({currency:'XXX'}).errors.currency);
});
test('Self-contained navigation, no stored values, no prices filled in',()=>{
 for(const name of ['Sessions','Pilot']) assert.ok(html.includes('href="'+name+'.html"'));
 assert.ok(read('Pilot').includes('href="Budget.html"'));
 assert.doesNotMatch(html,/localStorage|sessionStorage|\bfetch\(|<input[^>]*value=/i);
});
test('Invalid input, edited numbers, currency changes and reset hide previous totals',()=>{
 const nodes={};
 const get=id=>nodes[id]??={value:example[id]??'',dataset:{},removeAttribute(){},setAttribute(){},focus(){this.focused=true},scrollIntoView(){}};
 vm.runInNewContext(engine+'\n'+ui,{document:{getElementById:get},window:{addEventListener(){}}});
 const form=get('quote');
 const submit=()=>form.onsubmit({preventDefault(){}});
 submit();
 assert.match(get('balance').textContent,/المتبقي/);
 get('limit').value='1';
 form.oninput();
 assert.equal(get('estimate').hidden,true);
 assert.equal(get('total').textContent,'');
 submit();
 assert.match(get('balance').textContent,/العجز/);
 get('currency').value='USD';
 form.onchange();
 assert.equal(get('estimate').hidden,true);
 submit();
 assert.match(get('total').textContent,/دولار/);
 get('limit').value='';
 submit();
 assert.equal(get('limit').focused,true);
 assert.equal(get('estimate').hidden,true);
 form.onreset();
 assert.equal(get('warning').textContent,'');
});

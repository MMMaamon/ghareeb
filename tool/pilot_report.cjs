// With Node and Playwright installed, run node tool/pilot_report.cjs.
// Uses a disposable offline context, with synthetic aggregate counts only.
'use strict';
const assert = require('node:assert/strict');
const { chromium } = require('playwright');
const { resolve } = require('node:path');
const { pathToFileURL } = require('node:url');

async function verify(browser) {
  const page = await browser.newPage({
    locale:'ar-EG', viewport:{width:390,height:844}, offline:true
  });
  page.setDefaultTimeout(5000);
  const errors = [];
  page.on('pageerror', error => errors.push(error.message));
  page.on('request', req => {
    if(!req.url().startsWith('file:')) errors.push(req.url());
  });
  const text = id => page.locator('#'+id).textContent();
  const pick = (id, value) => page.selectOption('#'+id,value);
  const fill = (id,value) => page.fill('#'+id,String(value));
  const cohort = async (...values) => {
    const fields=['joined','activated','mature','eligible','talked','returned'];
    for(const [index,value] of values.entries()) await fill(fields[index],value);
  };
  const level = () => page.locator('#gate').getAttribute('data-level');
  const canExpand = async () =>
    !await page.locator('#action option[value=expand]').evaluate(e=>e.disabled);
  const file = name => pathToFileURL(resolve(__dirname,'../docs/',name)).href;
  await page.goto(file('Sessions.html'));
  assert.equal(await page.locator('select').count(),20);
  await pick('r00','y'); await pick('r01','n'); await pick('r02','n');
  assert.match(await text('stop'),/إرسال تقدير/);
  assert.doesNotMatch(await text('stop'),/شرح الترشيح/);
  await pick('r11','n');
  assert.match(await text('verdict'),/إرسال تقدير/);
  await page.locator('a[href="Pilot.html"]').click();
  await page.waitForURL(file('Pilot.html'));
  assert.equal(await level(),'wait');
  assert.equal(await text('activation output'),'—');
  assert.equal(await canExpand(),false);

  // Use both Arabic and Persian digits. Partial follow-up never allows growth.
  await cohort('٥٠','۳۰',40,20,6,10);
  await pick('ready','yes'); await pick('period','done');
  await pick('safety','clear'); await pick('quality','ok');
  for(const [id,n] of [['activation','٦٠'],['dialogue','٣٠'],['return','٢٥']]){
    assert.equal(await text(id+' output'),n+'٪');
  }
  assert.equal(await level(),'wait');
  assert.match(await text('coverage'),/١٠/);
  await fill('eligible',19);
  assert.match(await text('errors'),/الحد الأدنى ٢٠/);
  assert.equal(await text('return output'),'—');
  await cohort(40,28,40,28,29,40);
  assert.match(await text('errors'),/تبادلوا/);
  await fill('talked',10);
  await fill('returned',41);
  assert.match(await text('errors'),/عادوا/);
  for(const bad of ['-1','2.5','e3','2000','اسم اختباري']){
    await fill('returned',bad);
    assert.match(await text('errors'),/صحيحة/);
    const value=await page.evaluate(()=>JSON.parse(localStorage.getItem('ghareeb.pilot.05')).returned);
    assert.equal(value,'');
  }
  await cohort(0,0,0,0,0,0);
  assert.equal(await canExpand(),false);
  assert.match(await text('dialogue'),/بيانات غير كافية/);
  await cohort(20,20,20,20,20,20);
  assert.equal(await canExpand(),false);
  assert.match(await text('reasons'),/خارج نطاق/);
  await cohort(40,30,40,30,8,9);
  assert.equal(await level(),'review');
  assert.match(await text('reasons'),/سؤال متابعة/);
  assert.match(await text('reasons'),/سبب ترك/);
  await pick('action','repeat'); await pick('owner','research'); await pick('metric','dialogue');
  assert.match(await text('record'),/لم يُوثّق/);
  await pick('basis','conversation');
  assert.match(await text('record'),/حوار أعمق/);
  await cohort(40,30,40,30,9,10);
  assert.equal(await canExpand(),true);
  await pick('quality','weak');
  assert.equal(await canExpand(),false);
  await pick('quality','ok');
  await pick('period','open');
  assert.equal(await canExpand(),false);
  await pick('period','done');
  await pick('ready','no');
  assert.equal(await canExpand(),false);
  await pick('ready','yes');
  assert.equal(await level(),'ready');
  assert.match(await text('record'),/لم يُوثّق/);
  await pick('action','expand'); await pick('owner','product'); await pick('metric','dialogue');
  await page.reload();
  assert.match(await text('record'),/توسّع محدود/);
  assert.match(await text('record'),/إدارة المنتج/);
  await pick('safety','stop');
  assert.equal(await level(),'stop');
  assert.equal(await canExpand(),false);
  assert.match(await text('record'),/لم يُوثّق/);
  await pick('safety','block');
  assert.equal(await level(),'stop');
  await pick('action','pause'); await pick('owner','moderation');
  assert.match(await text('record'),/سلامة الحظر/);

  for(const width of [320,390,770,1280]){
    await page.setViewportSize({width,height:844});
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),true);
  }
  await page.emulateMedia({media:'print'});
  assert.ok(await page.locator('#record').isVisible());
  assert.ok(await page.locator('#coverage').isVisible());
  await page.emulateMedia({media:'screen'});
  page.once('dialog',dialog=>dialog.dismiss()); await page.click('#reset');
  assert.equal(await level(),'stop');
  page.once('dialog',dialog=>dialog.accept()); await page.click('#reset');
  await page.reload();
  assert.equal(await level(),'wait');
  assert.equal(await page.inputValue('#joined'),'');
  await page.goto(file('Sessions.html'));
  assert.equal(await page.inputValue('#r01'),'n');
  assert.deepEqual(errors,[]);
  console.log('Sessions and pilot report passed in an offline browser.');
}

(async()=>{
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM_BINARY});
  try{await verify(browser)} finally{await browser.close()}
})().catch(error=>{console.error(error);process.exitCode=1});

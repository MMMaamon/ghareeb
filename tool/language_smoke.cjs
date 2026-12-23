// Exercise the two single-file demos without a network connection.
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const { chromium } = require('playwright');

const browserLocales = ['fr-FR','de-DE','zh-CN','ko-KR','es-MX','tr-TR','ru-RU','en-US','ar-EG'];
const languages = ['fr','de','zh-Hans-CN','ko-KR','es','tr','ru','en','ar'];

async function verify(browser, target, guest, index) {
  const language = languages[index];
  const page = await browser.newPage({viewport:{width:390,height:844},
    locale:browserLocales[index], offline:true, serviceWorkers:'block'});
  const errors = [];
  page.on('pageerror', err => errors.push(err.message));
  page.on('console', entry => {
    if (entry.type()==='error') errors.push(entry.text().slice(0,200));
  });
  page.on('request', req => {
    if (!/^(blob|data|file):/.test(req.url())) errors.push(req.url().slice(0,100));
  });
  const click = async locator => locator.evaluate(element => element.click());
  async function ready(expected) {
    await page.waitForSelector('#opening',{state:'detached'});
    await page.waitForSelector('flutter-view',{state:'attached'});
    const placeholder = page.locator('flt-semantics-placeholder');
    if (await placeholder.count()) await click(placeholder);
    await page.waitForTimeout(600);
    const html = page.locator('html');
    assert.equal(await html.getAttribute('lang'),expected);
    assert.equal(await html.getAttribute('dir'),expected==='ar'?'rtl':'ltr');
  }
  await page.goto(pathToFileURL(resolve(target)).href);
  await ready(language);
  if (index===0) {
    const trigger = page.getByRole('button',{name:/Français/}).first();
    await click(trigger);
    await page.waitForTimeout(550);
    const manual = page.getByRole('button',{name:/Deutsch/}).first();
    await click(manual);
    await page.waitForTimeout(1200);
    await page.waitForSelector('html[lang="de"]', {state:'attached',timeout:6000});
    await page.reload();
    await ready(guest?'fr':'de');
  }
  assert.deepEqual(errors,[]);
  console.log(guest?'guest':'device',language,'OK');
  await page.close();
}

(async () => {
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM_BINARY});
  try {
    for (const index of browserLocales.keys()) await verify(browser,process.argv[2],false,index);
    await verify(browser,process.argv[3],true,0);
  } finally { await browser.close(); }
})().catch(error=>{console.error(error);process.exitCode=1;});

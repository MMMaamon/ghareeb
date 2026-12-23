// Offline browser integration for the two standalone demos. No model download.
const assert = require('node:assert/strict');
const { resolve } = require('node:path');
const { pathToFileURL } = require('node:url');
const { chromium } = require('playwright');

async function check(browser, target, simulate) {
  const page = await browser.newPage({
    locale: 'ar-EG', viewport: {width: 390, height: 844},
    offline: true, serviceWorkers: 'block',
  });
  const errors = [];
  page.on('pageerror', e => errors.push(e.message));
  page.on('request', r => {
    if (!/^(blob|data|file):/.test(r.url())) errors.push('unexpected network');
  });
  await page.addInitScript(enabled => {
    window.calls = [];
    window.copied = null;
    Object.defineProperty(navigator, 'clipboard', {value: {
      async writeText(text) { window.copied = text; }
    }});
    const detector = {
      async availability() { return 'available'; },
      async create() {
        return {
          async detect() { return [{detectedLanguage: 'en', confidence: .99}]; },
          destroy() { window.calls.push('detector closed'); }
        };
      }
    };
    const translator = {
      async availability() { return 'available'; },
      async create({sourceLanguage, targetLanguage}) {
        window.calls.push([sourceLanguage, targetLanguage]);
        return {
          async translate(text) { window.calls.push(text); return 'سآخذ القطار غدًا.'; },
          destroy() { window.calls.push('translator closed'); }
        };
      }
    };
    for (const [name, value] of Object.entries({Translator: translator, LanguageDetector: detector})) {
      Object.defineProperty(window, name, {value: enabled ? value : undefined});
    }
  }, simulate);
  const tap = async loc => {
    await loc.first().evaluate(n => n.click(), null, {timeout: 6000});
    await page.waitForTimeout(550);
  };
  const button = name => page.getByRole('button', {name});
  await page.goto(pathToFileURL(resolve(target)).href);
  await page.waitForSelector('#opening', {state: 'detached'});
  await page.waitForSelector('flutter-view', {state: 'attached'});
  const trigger = page.locator('flt-semantics-placeholder');
  if (await trigger.count()) await tap(trigger);
  await tap(button(/ترجمة نص/));
  await tap(button(/عبارات جاهزة/));
  await tap(page.getByRole('textbox', {name: /ابحث عن عبارة/}));
  await page.keyboard.insertText('coffee or tea');
  await page.waitForTimeout(450);
  await tap(page.getByText(/Coffee or tea/));
  await tap(button(/نسخ الترجمة/));
  assert.equal(await page.evaluate(() => window.copied), 'Coffee or tea?');
  assert.deepEqual(await page.evaluate(() => window.calls), []);
  await tap(button(/إغلاق الترجمة/));
  await tap(button(/ترجمة نص/));
  const translate = async text => {
    await tap(page.getByRole('textbox', {name: /الصق/}));
    await page.keyboard.insertText(text);
    await page.waitForTimeout(400);
    await tap(button(/ترجمة إلى العربية/));
  };
  await translate('Hello everyone!');
  await tap(button(/نسخ الترجمة/));
  assert.equal(await page.evaluate(() => window.copied), 'أهلًا يا جماعة!');
  assert.deepEqual(await page.evaluate(() => window.calls), []);
  await tap(button(/مسح النص/));
  assert.equal(await button(/نسخ الترجمة/).count(), 0);
  const combined = '@samir I love reading. Can we talk tomorrow? 👋';
  await translate(combined);
  await tap(button(/نسخ الترجمة/));
  assert.equal(await page.evaluate(() => window.copied), '@samir بحب القراءة. ممكن نتكلم بكرة؟ 👋');
  await tap(button(/تبديل اللغتين/));
  await tap(button(/نسخ الترجمة/));
  assert.equal(await page.evaluate(() => window.copied), combined);
  assert.deepEqual(await page.evaluate(() => window.calls), []);
  await tap(button(/إغلاق الترجمة/));
  await tap(button(/ترجمة نص/));
  const free = 'I will catch the train tomorrow.';
  await translate(free);
  if (simulate) {
    await tap(button(/نسخ الترجمة/));
    assert.equal(await page.evaluate(() => window.copied), 'سآخذ القطار غدًا.');
    assert.deepEqual(await page.evaluate(() => window.calls),
      ['detector closed', ['en', 'ar'], free, 'translator closed']);
  } else {
    assert.match(await page.locator('body').ariaSnapshot(), /غير متاحة/);
    assert.equal(await button(/Google/).count(), 0);
  }
  await tap(button(/إغلاق الترجمة/));
  assert.equal(await button(/ترجمة نص/).count(), 1);
  assert.deepEqual(errors, []);
  console.log('Offline phrase search, translation, swap, copy, clear and close OK', simulate ? '(mock device)' : '(unsupported)');
  await page.close();
}

(async () => {
  const browser = await chromium.launch({executablePath: process.env.CHROMIUM_BINARY});
  try {
    await check(browser, process.argv[2], true);
    await check(browser, process.argv[3], false);
  } finally {
    await browser.close();
  }
})().catch(error => { console.error(error); process.exitCode = 1; });

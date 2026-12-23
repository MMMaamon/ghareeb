'use strict';

const assert = require('node:assert/strict');

function readBoard(saved) {
  const stored = JSON.parse(saved);
  return typeof stored === 'string' ? JSON.parse(stored) : stored;
}

// Use only the fresh local demo created by smoke.cjs. This check is independent
// of the regular highlight and bookmark flows so either can be repeated alone.
async function verifyInlineReply({ page, button, activate, savedIdentity }) {
  const message = 'هجرّب عرض بسيط وأعرضه على زمايلي.';
  const snapshot = () => page.locator('body').ariaSnapshot();
  const before = await savedIdentity();
  // The optional highlight check adds a fourth reply before this reader opens.
  const isReply = p => p.parent_id === 't0';
  const replyCount = readBoard(before).posts.filter(isReply).length;
  assert.ok(replyCount >= 3, 'Missing initial discussion replies');
  await activate(button(/عرض الترجمة/));
  assert.match(await snapshot(), /How do I switch careers/);
  assert.doesNotMatch(await snapshot(), /إغلاق الترجمة|المنشور الأصلي|إيقاف الترجمة التلقائية/);
  await activate(button(/عرض الأصل/));
  assert.match(await snapshot(), /إزاي أغيّر مجالي/);
  await activate(button(/عرض الترجمة/));
  await activate(button(/English/));
  await activate(button(/قارئ النقاش/));
  assert.match(await snapshot(), /المنشور الأصلي/);
  await activate(button(/المشاركة التالية/));
  assert.match(await snapshot(), new RegExp('الرد 1 من ' + replyCount + '(?![0-9])'));
  await activate(button(/عرض الأصل/));
  assert.match(await snapshot(), /النص الأصلي/);
  await activate(button(/المشاركة السابقة/));
  assert.match(await snapshot(), /المنشور الأصلي/);
  await activate(button(/إغلاق الترجمة/));
  assert.equal(await savedIdentity(), before, 'Reader changed the board');
  console.log('Inline translation, original and optional reader passed.');
  await activate(button(/ترجمة المنشورات إلى English/));
  await button(/إيقاف الترجمة التلقائية/).waitFor({ state: 'attached' });
  assert.match(await snapshot(), /How do I switch careers/);
  await activate(button(/عرض الأصل/));
  assert.match(await snapshot(), /إزاي أغيّر مجالي/);
  await activate(button(/عرض الترجمة/));
  assert.match(await snapshot(), /How do I switch careers/);
  assert.equal(await savedIdentity(), before, 'Reading changed the board');
  await page.reload();
  await page.waitForSelector('#opening', {state:'detached'});
  await page.waitForSelector('flutter-view', {state:'attached'});
  const semantics = page.locator('flt-semantics-placeholder');
  if (await semantics.count()) await activate(semantics);
  await button(/إيقاف الترجمة التلقائية/).waitFor({state:'attached'});
  await button(/عرض الأصل/).waitFor({state:'attached'});
  assert.match(await snapshot(), /How do I switch careers/);
  assert.match(await snapshot(), /شخصيتي|المحفوظات|الرئيسية/);
  await activate(button(/إيقاف الترجمة التلقائية/));
  assert.match(await snapshot(), /إزاي أغيّر مجالي/);
  assert.equal(await savedIdentity(), before);
  console.log('Automatic reading, original, translation, reload and reset passed.');

  await activate(button(/عرض آخر الردود هنا/));
  await activate(button(/^ردّ على نهر 7951$/));
  const editor = page.getByRole('textbox').first();
  await editor.waitFor({ state: 'attached' });
  assert.match(await snapshot(), /ردّ على تعليق/);
  await activate(editor);
  await page.waitForFunction(() => ['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName));
  const sample = 'أنا من مصر. بحب القراءة.';
  await page.keyboard.insertText(sample);
  await page.waitForFunction(text => document.activeElement?.value === text, sample);
  await activate(button(/ترجمة المسودة/));
  assert.doesNotMatch(await snapshot(), /Google/);
  await activate(button(/استخدم الترجمة/));
  await activate(button(/استرجاع النص السابق/));
  await activate(editor);
  await page.waitForFunction(text => document.activeElement?.value === text, sample);
  assert.equal(await savedIdentity(), before, 'Draft translation published a reply');
  await page.keyboard.press('Control+A');
  await page.keyboard.insertText(message);
  await page.waitForFunction(text => document.activeElement?.value === text, message);
  await activate(button(/نشر الرد/));
  await button(/نشر الرد/).waitFor({ state: 'detached' });
  const body = await snapshot();
  assert.match(body, /اتضاف ردّك للنقاش على جهازك/);
  assert.ok(body.includes(message));
  const board = readBoard(await savedIdentity());
  assert.equal(board.posts.filter(isReply).length, replyCount + 1);
  const replies = board.posts.filter(p => p.body === message);
  assert.equal(replies.length, 1);
  assert.equal(replies[0].parent_id, 't0');
  assert.equal(replies[0].reply_to, 't0-r1');

  await activate(button(/انتقل للتعليق الأصلي/));
  await button(/^المشاركون/).waitFor({state: 'attached'});
  await page.keyboard.press('Escape');
  await activate(button(/ردود أقدم/));
  assert.match(await snapshot(), /أنا بدأت بتصميم منيو/);
  // Showing older replies scrolls down. The newest one can now sit above
  // the visible semantics viewport, especially at phone widths.
  if (!(await snapshot()).includes(message)) {
    const {width, height} = page.viewportSize();
    await page.mouse.move(width / 2, height / 2);
    await page.mouse.wheel(0, -Math.round(height * 0.58));
    await page.waitForTimeout(800);
  }
  assert.ok((await snapshot()).includes(message));
  await activate(button(/طيّ الردود/));
  await button(/عرض آخر الردود هنا/).waitFor({state: 'attached'});
  console.log('Reader, draft translation, undo, inline reply and return passed.');
  if (process.env.TEST_READY_PACKS) {
    await verifyInstalledModels({page, button, activate, savedIdentity, message});
  }
}

// The last reply above is authored text outside the local phrasebook. A
// mock browser API allows testing both states in a completely offline page.
async function verifyInstalledModels({page, button, activate, savedIdentity, message}) {
  // Returning from the thread can leave the reading bar above the viewport.
  // Scroll to the feed header before interacting with that control.
  const { width, height } = page.viewportSize();
  await page.mouse.move(width / 2, height / 2);
  await page.mouse.wheel(0, -1800);
  await page.waitForTimeout(800);
  const original = await savedIdentity();
  const sample = 'I will try a short presentation with my colleagues.';
  for (const available of [false, true]) {
    await page.evaluate(({available, sample}) => {
      const calls = window.modelCalls = { checks: 0, opened: 0, closed: 0, inputs: [] };
      Object.defineProperty(window, 'Translator', { configurable: true, value: {
        async availability() {
          calls.checks++;
          return available ? 'available' : 'downloadable';
        },
        async create() {
          calls.opened++;
          return {
            async translate(text) { calls.inputs.push(text); return sample; },
            destroy() { calls.closed++; }
          };
        }
      }});
    }, { available, sample });
    await activate(button(/عرض الترجمة/));
    await activate(button(/English/));
    await activate(button(/ترجمة المنشورات إلى English/));
    await button(/إيقاف الترجمة التلقائية/).waitFor({state:'attached'});
    await page.waitForFunction(() => window.modelCalls.checks > 0);
    if (available) await page.waitForFunction(() => window.modelCalls.closed > 0);
    const stats = await page.evaluate(() => window.modelCalls);
    assert.equal(stats.opened, available ? 1 : 0);
    assert.equal(stats.closed, stats.opened);
    assert.deepEqual(stats.inputs, available ? [message] : []);
    assert.equal(await savedIdentity(), original);
    await activate(button(/إيقاف الترجمة التلقائية/));
  }
  console.log('Only installed models received the authored reply. No extra writes.');
}

module.exports = { verifyInlineReply };

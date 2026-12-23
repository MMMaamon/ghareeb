'use strict';

const assert = require('node:assert/strict');

// The caller supplies a new offline member demo. Only the demo board should
// survive leaving the room, even after the user switches questions or tables.
async function verifyCoffee({ page, button, activate }) {
  const answer = 'ممكن نتمشى شوية من غير ما نتكلم.';
  const draft = 'أجرب شغل مصور وثائقي في اسوان';
  const join = button(/دخول القهوة/);
  const consent = page.getByRole('checkbox', { name: /عمري|موافق/ }).first();
  const editor = page.getByRole('textbox').first();
  const snapshot = () => page.locator('body').ariaSnapshot();
  // Flutter can replace the whole semantics subtree during a route animation.
  async function waitForText(text) {
    const deadline = Date.now() + 30000;
    let body;
    do {
      body = await snapshot();
      if (body.includes(text)) return body;
      await page.waitForTimeout(150);
    } while (Date.now() < deadline);
    assert.fail('Missing coffee content: ' + text);
  }
  async function write(text) {
    await activate(editor);
    await page.waitForFunction(() => ['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName));
    await page.keyboard.insertText(text);
    await page.waitForFunction(value => document.activeElement?.value === value, text);
  }
  async function checkTemporary() {
    const stored = await page.evaluate(values =>
      [localStorage, sessionStorage].some(storage =>
        Object.keys(storage).some(key => values.some(value => storage.getItem(key)?.includes(value)))
      ), [answer, draft]);
    assert.equal(stored, false, 'Coffee text leaked to browser storage');
  }

  await page.waitForTimeout(450);
  await activate(button(/قهوة غريب/));
  await consent.waitFor({ state: 'attached' });
  assert.equal(await consent.isChecked(), false);
  await activate(consent);
  await activate(join);
  await join.waitFor({ state: 'detached' });
  await waitForText('صاحبك مش على طبيعته');
  await activate(button(/ترجمة المحادثة/));
  await waitForText('الرسالة 1 من');
  await activate(button(/الرسالة التالية/));
  await waitForText('الرسالة 2 من');
  await activate(button(/عرض الأصل/));
  await waitForText('النص الأصلي');
  assert.equal(await page.getByRole('button', {name: /Google/}).count(), 0);
  await activate(button(/إغلاق الترجمة/));

  await activate(button(/ترجمة أو اختيار عبارة/));
  await waitForText('عبارات جاهزة');
  await activate(page.getByText(/Hello/).first());
  await activate(button(/إدراج في الرسالة/));
  await waitForText('استرجاع النص السابق');
  await activate(button(/استرجاع النص السابق/));
  await waitForText('ترجمة أو اختيار عبارة');
  console.log('Café reader, original, phrase preview, manual insertion and undo passed.');
  await write(answer);
  await activate(button(/إضافة للجلسة فقط/));
  await page.waitForFunction(value => document.activeElement?.value !== value, answer);
  await waitForText(answer);
  await checkTemporary();

  await activate(button(/السؤال التالي/));
  const second = await waitForText('بقالك سنة ما كلمتش');
  assert.ok(!second.includes(answer), 'Answer appeared on a different question');
  await activate(button(/^بين أصحاب$/));
  await waitForText('كل ترابيزة هتفتكر مكانك');
  await activate(button(/شغل وحلم/));
  const work = await waitForText('لو تقدر تجرّب أي شغلانة');
  assert.ok(!work.includes(answer), 'Answer appeared at a different table');

  await write(draft);
  await activate(button(/السؤال التالي/));
  await activate(button(/^قعدتي$/));
  await activate(button(/مسوداتي/));
  await waitForText(draft);
  const erase = button(/مسح المسوّدة/);
  await erase.waitFor({ state: 'attached' });
  assert.equal(await erase.getByRole('button', { name: /مصور وثائقي/ }).count(), 0);
  const resume = button(/مصور وثائقي/);
  await resume.waitFor({ state: 'attached' });
  assert.equal(await resume.getByRole('button', { name: /مسح المسوّدة/ }).count(), 0);
  await activate(resume);
  await waitForText('لو تقدر تجرّب أي شغلانة');
  await activate(editor);
  await page.waitForFunction(value => document.activeElement?.value === value, draft);
  await checkTemporary();
  await activate(button(/^قعدتي$/));
  await activate(button(/مشاركاتي/));
  await waitForText(answer);
  await activate(button(/ممكن نتمشى/));
  await waitForText('صاحبك مش على طبيعته');
  await waitForText(answer);

  await activate(button(/مغادرة ومسح الجلسة/));
  await activate(button(/خروج ومسح/));
  await button(/أحدث مشاركة من ورق 2937/).waitFor({ state: 'attached' });
  await checkTemporary();
}

module.exports = { verifyCoffee };

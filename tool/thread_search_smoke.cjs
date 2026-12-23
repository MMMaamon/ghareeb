'use strict';

const assert = require('node:assert/strict');

// Run in the fresh, offline member demo before any check that adds a reply.
async function verifyThreadSearch({ page, button, activate }) {
  const present = control => control.waitFor({ state: 'attached' });
  const snapshot = () => page.locator('body').ariaSnapshot();
  const expand = button(/عرض آخر الردود هنا/);
  const search = button(/بحث في الردود/);
  const resume = button(/ارجع لمكان القراءة/);

  // Wait for the outgoing highlight route to release focus.
  await page.waitForTimeout(450);
  await activate(expand);
  await activate(button(/افتح النقاش كامل/));
  await present(search);
  if (page.viewportSize().width >= 880) {
    await page.keyboard.press('Control+k');
  } else {
    await activate(search);
  }
  await page.waitForFunction(() => document.activeElement?.tagName === 'INPUT');
  await page.keyboard.insertText('تصميم');
  await page.waitForFunction(() => document.activeElement?.value === 'تصميم');
  // The unfiltered sheet initially contains the same two matches as well.
  await button(/فكرة العرض قريبة/).waitFor({ state: 'detached' });
  const first = button(/الشيف/);
  await present(first);
  await present(button(/العملاء/));
  assert.doesNotMatch(await snapshot(), /فكرة العرض قريبة/);

  await activate(first);
  const next = button(/النتيجة التالية/);
  await present(next);
  assert.match(await snapshot(), /الشيف/);
  await activate(next);
  assert.match(await snapshot(), /شغلك في المبيعات/);
  await activate(resume);
  await present(search);
  assert.match(await snapshot(), /إزاي أغيّر مجالي/);
  await page.keyboard.press('Escape');
  await activate(button(/طيّ? الردود/));
  await present(expand);
  await activate(button(/^الرئيسية/));
  await present(button(/أحدث مشاركة من ورق 2937/));
}

module.exports = { verifyThreadSearch };

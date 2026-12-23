'use strict';
const assert = require('node:assert/strict');

// Run after the signed-in demo returns from a discussion. Reuse the offline
// browser and Flutter accessibility controls provided by smoke.cjs.
async function verifyNavigation({ page, button, activate }) {
  const present = control => control.waitFor({ state: 'attached' });
  const absent = control => control.waitFor({ state: 'detached' });
  const work = button(/مجتمع الشغل، عدد النقاشات/);
  const relations = button(/مجتمع العلاقات، عدد النقاشات/);
  const inline = button(/عرض آخر الردود هنا/);

  // Wait for the closing transition to release the outgoing route's focus.
  await page.waitForTimeout(450);
  if (page.viewportSize().width < 880) {
    await activate(button(/^بحث$/));
  } else {
    await page.keyboard.press('Control+k');
  }
  await present(work);
  await present(relations);
  await page.waitForFunction(() => document.activeElement?.tagName === 'INPUT');
  await page.keyboard.insertText('الشغل');
  await absent(relations);
  await activate(work);
  await present(button(/متابعة مجتمع الشغل|^متابعة$/));
  await activate(button(/رجوع/));
  await present(work);
  assert.equal(await relations.count(), 0, 'Search returned to all topics');
  await activate(button(/إغلاق البحث/));
  await present(inline);

  await activate(inline);
  await activate(button(/افتح النقاش كامل/));
  const latest = button(/أحدث رد/);
  await activate(latest);
  await activate(button(/ارجع لمكان القراءة/));
  await present(latest);
  await page.keyboard.press('Escape');
  const collapse = button(/طيّ? الردود/);
  await activate(collapse);
  await present(inline);
  await verifyInbox({ page, button, activate });
  await verifyBookmarks({ page, button, activate });
  await verifyReading({ page, button, activate });
}

// This runs in the same isolated local board, never in a signed-in session.
async function verifyInbox({ page, button, activate }) {
  const back = async () => {
    await page.keyboard.press('Escape');
    await page.waitForTimeout(450);
  };
  const snapshot = () => page.locator('body').ariaSnapshot();
  await activate(button(/^حفظ$/));
  await activate(button(/عرض آخر الردود هنا/));
  const next = button(/افتح أول ردّ غير مقروء|غير المقروء/);
  await activate(next);
  await next.waitFor({ state: 'attached' });
  await activate(next);
  await activate(button(/ارجع لمكان القراءة/));
  await back();
  await activate(button(/^النشاط/));
  assert.match(await snapshot(), /غير المقروءة\s*\(1\)/);
  await activate(button(/افتح شخصية ورق 2937/));
  assert.match(await snapshot(), /مشاركات وردود/);
  await activate(button(/ردّ في الشغل/));
  await button(/أحدث رد/).waitFor({state: 'attached'});
  await back();
  assert.match(await snapshot(), /مشاركات وردود/);
  await back();
  assert.match(await snapshot(), /غير المقروءة\s*\(1\)/);
  await activate(button(/تحديد كمقروء/));
  assert.equal(await button(/تحديد كمقروء/).count(), 0);
  await back();
  await activate(button(/^شخصيتي$/));
  await activate(button(/^مشاركاتي$/));
  assert.match(await snapshot(), /ابحث في كلامك/);
  await back();
  await back();
  await button(/إزالة من المحفوظات/).waitFor({ state: 'attached' });
  console.log('Unread replies, activity badge, contributor return and personal history passed.');
}

// The preceding inbox flow leaves a single bookmark with all replies read.
// Opening the grid, following a reply, then undoing removal must not
// regenerate the post or change the community board.
async function verifyBookmarks({ page, button, activate }) {
  const grid = button(/عرض كشبكة/);
  const bookmark = button(/إزالة من المحفوظات/);
  await activate(button(/^المحفوظات/));
  await activate(grid);
  await activate(button(/نقاشات فيها ردود جديدة/));
  assert.match(await page.locator('body').ariaSnapshot(), /قرأت كل الردود في محفوظاتك/);
  await activate(button(/^إلغاء تصفية الردود الجديدة$/));
  await activate(button(/افتح آخر ردّ|الردود\s*\(/));
  await button(/أحدث رد/).waitFor({ state: 'attached' });
  await page.keyboard.press('Escape');
  await page.waitForTimeout(450);
  await activate(bookmark);
  await activate(button(/^تراجع$/));
  await bookmark.waitFor({ state: 'attached' });
  await activate(button(/عرض كقائمة/));
  await grid.waitFor({ state: 'attached' });
  console.log('Saved grid, unread filter, reply return and undo passed.');
}

// A normal visit from the grid can be resumed from Home. Keep the viewport
// short enough for the original three demo replies to actually scroll.
async function verifyReading({ page, button, activate }) {
  const screen = page.viewportSize();
  const back = async () => {
    await page.keyboard.press('Escape');
    await page.waitForTimeout(850);
  };
  const clear = button(/امسح أماكن القراءة/);
  await page.setViewportSize({ width: screen.width, height: 640 });
  await activate(button(/عرض كشبكة/));
  await activate(button(/إزاي أغيّر مجالي/));
  await activate(button(/أحدث رد/));
  await button(/ارجع لمكان القراءة/).waitFor({state: 'attached'});
  await back();
  await activate(button(/^الرئيسية/));
  // Home restores the scroll offset of the expanded thread. On a phone
  // its reading shortcut belongs to the header, above that position.
  if (screen.width < 880 && !(await button(/كمّل القراءة/).count())) {
    await activate(button(/^الرئيسية/));
  }
  await activate(button(/كمّل القراءة/));
  await clear.waitFor({ state: 'attached' });
  // The featured card groups the tappable story and its separate forget control.
  await activate(page.getByRole('group', { name: /إزاي أغيّر مجالي/ }));
  await button(/^المشاركون/).waitFor({ state: 'attached' });
  await back();
  await activate(clear);
  await activate(button(/^امسح الكل$/));
  await button(/كمّل القراءة/).waitFor({ state: 'detached' });
  await page.setViewportSize(screen);
  console.log('Reading shortcut, round trip and clearing passed.');
}

// Run only inside the private offline demo after all read-only checks finish.
async function verifyHighlightReply({ page, button, activate }) {
  const message = 'جرب مشروع صغير مع حد تعرفه وشوف رأيه.';
  await page.waitForTimeout(750);
  await activate(button(/أحدث مشاركة من ورق 2937/));
  await activate(button(/اكتب ردّك/));
  const editor = page.getByRole('textbox').first();
  await activate(editor);
  await page.waitForFunction(() => ['INPUT','TEXTAREA'].includes(document.activeElement?.tagName));
  await page.keyboard.insertText(message);
  await page.waitForFunction(text => document.activeElement?.value === text, message);
  // Flutter may expose the new accessible label before the first editable
  // frame is committed. Wait for the enabled action, then for the editor to close.
  const save = button(/حفظ مسودة على الجهاز/);
  await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(() => done()))));
  assert.ok(await save.isEnabled());
  await activate(save);
  await editor.waitFor({ state: 'detached' });
  await activate(button(/كمّل ردّك/));
  await editor.waitFor({state: 'attached'});
  await activate(button(/نشر الرد/));
  const discussion = button(/افتح النقاش، عدد الردود 4/);
  await discussion.waitFor({ state: 'attached' });
  // The board's reply count and the editor's confirmation arrive separately.
  const deadline = Date.now() + 8000;
  const confirmation = /اتضاف ردّك للنقاش على جهازك/;
  let content = await page.locator('body').ariaSnapshot();
  while (!confirmation.test(content) && Date.now() < deadline) {
    await page.waitForTimeout(100);
    content = await page.locator('body').ariaSnapshot();
  }
  assert.match(content, confirmation);
  assert.match(await page.locator('body').ariaSnapshot(), /آخر ردّ/);
  await activate(discussion);
  await button(/^المشاركون/).waitFor({state:'attached'});
  await activate(button(/أحدث رد/));
  assert.ok((await page.locator('body').ariaSnapshot()).includes(message));
  return message;
}

module.exports = { verifyNavigation, verifyHighlightReply };

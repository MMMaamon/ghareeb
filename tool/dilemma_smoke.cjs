'use strict';

const assert = require('node:assert/strict');

// Exercise the fictional conversation before the daily prompt has a draft.
// Both the answer and changes of mind should live only on this open page.
async function verifyDilemma({ page, button, activate, savedIdentity, assertAnonymous }) {
  const storage = () => page.evaluate(() => JSON.stringify(
    [localStorage, sessionStorage].map(store =>
      Object.keys(store).sort().map(key => [key, store.getItem(key)]))
  ));
  const board = await savedIdentity();
  const before = await storage();
  const unchanged = async () => {
    assert.ok(await savedIdentity() === board, 'Practice changed the demo board');
    assert.ok(await storage() === before, 'Practice changed browser storage');
  };
  const inspect = async () => {
    await unchanged();
    const content = await page.locator('body').ariaSnapshot();
    assertAnonymous(content);
    return content;
  };
  const back = async target => {
    await page.keyboard.press('Escape');
    await target.waitFor({ state: 'attached' });
    await page.waitForTimeout(450);
  };

  const practice = button(/وقت الخلاف/);
  const apology = button(/ما كانش ينفع أحكيها/);
  const ask = button(/إيه اللي ضايقك أكتر/);
  await activate(practice);
  const opening = await inspect();
  assert.match(opening, /هزار قدّام الناس/);
  assert.match(opening, /اختياراتك مش بتتحفظ/);
  await activate(apology);
  assert.match(await inspect(), /أنا مسامحك، بس خايف/);
  await activate(button(/اكتب ردّك بطريقتك/));
  const draft = 'حقك عليّ. تحب أغيّر الموضوع لو حد فتحه؟';
  await page.waitForFunction(() => /^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName));
  await page.keyboard.insertText(draft);
  await page.waitForFunction(value => document.activeElement?.value === value, draft);
  await activate(button(/^شوف الحوار$/));
  assert.ok((await inspect()).includes(draft));
  await activate(button(/عدّل كلامك/));
  await page.waitForFunction(value => document.activeElement?.value === value, draft);
  await activate(button(/ارجع للاختيارات/));
  assert.ok(!(await inspect()).includes(draft));
  await activate(button(/لو حد جاب سيرتها/));
  const conversation = await inspect();
  assert.match(conversation, /الحوار بينكم/);
  assert.match(conversation, /ما كانش ينفع أحكيها/);
  assert.match(conversation, /لو حد جاب سيرتها/);
  await activate(button(/غيّر ردّك التاني/));
  assert.match(await inspect(), /أنا مسامحك، بس خايف/);
  await activate(button(/تحب نغيّر الموضوع سوا/));
  const revised = await inspect();
  assert.match(revised, /تحب نغيّر الموضوع سوا/);
  assert.doesNotMatch(revised, /لو حد جاب سيرتها/);

  await activate(button(/غيّر ردّك الأول/));
  await activate(ask);
  const alternate = await inspect();
  assert.match(alternate, /فجأة لقيت الكل عارفها/);
  assert.doesNotMatch(alternate, /أنا مسامحك، بس خايف|تحب نغيّر الموضوع سوا/);
  await back(apology);
  assert.doesNotMatch(await inspect(), /فجأة لقيت الكل عارفها/);
  await back(practice);
  await unchanged();

  // The first exchange in the fresh demo has two replies to the same post.
  // Choosing the second author must replace the reader's current person,
  // without exposing a profile or stacking an extra page on the way back.
  const browse = button(/تصفّح المواقف من غير أسماء/);
  await activate(browse);
  assert.match(await inspect(), /شغلك في المبيعات هيفيدك/);
  // Review several threads by the same writer before learning the alias.
  await activate(button(/شوف مواقف لنفس الشخص/));
  const collection = await inspect();
  assert.match(collection, /من مواقفه/);
  assert.match(collection, /شغلك في المبيعات هيفيدك/);
  const filter = page.getByRole('checkbox', {name: /حوارات فيها ردّ بعد التعقيب/});
  assert.equal(await filter.isChecked(), false);
  await activate(filter);
  assert.equal(await filter.isChecked(), true);
  const filtered = await inspect();
  assert.match(filtered, /تفاصيل المكالمة تخصّنا/);
  assert.match(filtered, /التفاصيل تفضل بينكم/);
  assert.doesNotMatch(filtered, /شغلك في المبيعات هيفيدك/);
  await activate(button(/اقرأ الموقف كامل/));
  assert.match(await inspect(), /لفتني إنك اتصلت/);
  await back(browse);
  await activate(browse);
  assert.match(await inspect(), /شغلك في المبيعات هيفيدك/);
  console.log('One author across discussions, filtering and opening the exact exchange passed.');
  await activate(button(/قارن الردود/));
  const comparison = await inspect();
  assert.match(comparison, /نفس الموقف، ردّين/);
  assert.match(comparison, /شغلك في المبيعات هيفيدك/);
  assert.match(comparison, /أنا بدأت بتصميم منيو/);
  await activate(button(/نفس الشخصين في موقف تاني/));
  const later = page.getByRole('button', {name: /شوف اللي حصل بعد الردّ/});
  assert.equal(await later.count(), 2);
  assert.doesNotMatch(await inspect(), /المرّة الجاية|التفاصيل تفضل بينكم/);
  await activate(later.first());
  assert.match(await inspect(), /التفاصيل تفضل بينكم/);
  assert.doesNotMatch(await inspect(), /هجرّب أكتب سطر/);
  await activate(later.first());
  assert.match(await inspect(), /هجرّب أكتب سطر/);
  await back(button(/نفس الشخصين في موقف تاني/));
  assert.doesNotMatch(await inspect(), /التفاصيل تفضل بينكم|هجرّب أكتب سطر/);
  const people = page.getByRole('button', { name: /شوف مواقف الشخص ده/ });
  assert.equal(await people.count(), 2);
  await activate(people.nth(1));
  const secondPerson = await inspect();
  assert.match(secondPerson, /مواقف وردود/);
  assert.match(secondPerson, /أنا بدأت بتصميم منيو/);
  assert.doesNotMatch(secondPerson, /شغلك في المبيعات هيفيدك|نفس الموقف، ردّين/);
  await activate(button(/الموقف التالي/));
  assert.match(await inspect(), /أنا محتاج أرتاح، ينفع بكرة/);
  await back(browse);
  await button(/اختار تصرّفك/).waitFor({ state: 'attached' });
  await unchanged();
  console.log('Dilemma revisions, anonymous comparison and return preserved local data.');
}

module.exports = { verifyDilemma };

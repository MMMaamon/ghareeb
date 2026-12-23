// Run in a fresh Chromium context, offline or limited to the local launcher.
// TEST_JOIN=1 node smoke.cjs ./Ghareeb.html
// TEST_JOIN=1 TEST_THREAD_SEARCH=1 node smoke.cjs ./Ghareeb.html
// TEST_JOIN=1 TEST_COFFEE=1 node smoke.cjs ./Ghareeb.html
// TEST_JOIN=1 TEST_DILEMMA=1 node smoke.cjs ./Ghareeb.html
// TEST_JOIN=1 TEST_SCENARIO=1 node smoke.cjs ./Ghareeb.html
// TEST_JOIN=1 node smoke.cjs --loopback
const assert = require('node:assert/strict');
const fs = require('node:fs/promises');
const os = require('node:os');
const paths = require('node:path');
const { pathToFileURL } = require('node:url');
const { chromium } = require('playwright');

const aliases = ['مدار', 'ورق', 'أفق', 'موج', 'قمر', 'نهر', 'وتر', 'سحاب'];
const generatedAlias = new RegExp('(?:' + aliases.join('|') + ')\\s+[0-9٠-٩]{4,}');

// Validate each pose, not just its frame. A missing CanvasKit texture still
// leaves a coloured circle. Compare the opaque parts of the real WebP to
// pixels on the composited screen, allowing for minor rounding differences.
async function verifyCharacters(page) {
  const boxes = await Promise.all(aliases.map(name =>
    page.getByRole('button', {name, exact: true}).boundingBox()));
  assert.ok(boxes.every(b => b && b.width >= 48 && b.height >= 48));
  const references = await Promise.all(aliases.map(async (_, i) => {
    const file = paths.join(__dirname, '../branding/characters', 'face-' + i + '.webp');
    return 'data:image/webp;base64,' + (await fs.readFile(file)).toString('base64');
  }));
  let missing;
  for (let attempt = 0; attempt < 4; attempt++) {
    const capture = await page.screenshot({scale: 'css'});
    const scores = await page.evaluate(async ({boxes, png, references}) => {
      async function decode(src) {
        const image = new Image();
        image.src = src;
        await image.decode();
        return image;
      }
      const screen = await decode('data:image/png;base64,' + png);
      const canvas = document.createElement('canvas');
      canvas.width = screen.naturalWidth;
      canvas.height = screen.naturalHeight;
      const ctx = canvas.getContext('2d', {willReadFrequently:true});
      ctx.drawImage(screen,0,0);
      const frames = boxes.map(({x,y,width,height}) =>
        ctx.getImageData(Math.round(x),Math.round(y),Math.round(width),Math.round(height)));
      const art = await Promise.all(references.map(decode));
      return frames.map(({data,width:w,height:h}, i) => {
        const src = art[i];
        // The initial choice is slightly larger. Account for the selection
        // border, inner padding, animation end scale and portrait inset.
        const dim = (Math.min(w,h)-12) * (i === 0 ? 1 : .91) * .92;
        const scale = dim/Math.max(src.width,src.height);
        const a = scale*src.width, b = scale*src.height;
        ctx.clearRect(0,0,w,h);
        ctx.drawImage(src,(w-a)/2,(h-b)/2,a,b);
        const expected = ctx.getImageData(0,0,w,h).data;
        let best = Infinity;
        for(let dy=-2; dy<=2; dy++) for(let dx=-2; dx<=2; dx++) {
          let count = 0, diff = 0;
          for(let j=0; j<expected.length; j+=4) {
            if(expected[j+3]<245) continue;
            const k=j+4*(dx+dy*w);
            for(let c=0;c<3;c++) diff+=Math.abs(expected[j+c]-data[k+c]);
            count++;
          }
          if(count>300) best=Math.min(best,diff/(3*count));
        }
        return Math.round(best);
      });
    }, {boxes, png:capture.toString('base64'), references});
    missing = aliases.filter((_,i) => !Number.isFinite(scores[i]) || scores[i]>22);
    if (!missing.length) {
      console.log('All eight Ghareeb poses rendered and matched the correct aliases.', scores.join('/'));
      return;
    }
    await page.waitForTimeout(400);
  }
  assert.fail('Missing or mismatched characters: ' + missing.join(', '));
}

function assertAnonymous(content) {
  assert.doesNotMatch(content, /مشاركات وردود|عرض مشاركات|افتح شخصية|أحدث مشاركة من/);
  assert.doesNotMatch(content, generatedAlias);
  // A tag can still identify a fictional author if the name alone was stripped.
  assert.doesNotMatch(content, /\b(?:1572|2937|1994|3078|2406|7951|4062|1389|5816)\b/);
}

async function verifyAnonymousAnswers({ page, button, activate, more, savedIdentity, after }) {
  const reveal = button(/اعرض اللقب والمشاركات/);
  const anonymous = async () => {
    await reveal.waitFor({ state: 'attached' });
    const content = await page.locator('body').ariaSnapshot();
    assert.match(content, /مواقف وردود/);
    assertAnonymous(content);
    return content.replace(/ \[(?:active|focused)\]/g, '');
  };
  await activate(more);
  const first = await anonymous();
  await activate(button(/الموقف التالي/));
  assert.notEqual(await anonymous(), first, 'Next did not change the anonymous answer');
  await activate(button(/الموقف السابق/));
  assert.equal(await anonymous(), first, 'Previous did not restore the original answer');
  assert.equal(await savedIdentity(), after, 'Browsing anonymous answers changed the board');

  await activate(reveal);
  const profile = await page.locator('body').ariaSnapshot();
  assert.match(profile, /مشاركات وردود/);
  assert.match(profile, generatedAlias);
  await page.keyboard.press('Escape');
  await reveal.waitFor({ state: 'attached' });
  await page.waitForTimeout(450);
  await anonymous();
  await page.keyboard.press('Escape');
  await more.waitFor({ state: 'attached' });
  assert.equal(await savedIdentity(), after, 'Author visit changed the board');
}

async function verify(browser, path, release) {
  const local = path === '--loopback';
  const entry = local ? 'http://127.0.0.1:56331/' : pathToFileURL(path).href;
  const page = await browser.newPage({
    viewport: process.env.TEST_DESKTOP ? { width: 1363, height: 936 } : { width: 390, height: 844 },
    locale: 'ar-EG',
    offline: !local,
    serviceWorkers: 'block'
  });
  page.setDefaultTimeout(30000);
  const problems = [];
  const requests = [];
  page.on('console', msg => {
    if (msg.type() === 'error') problems.push(msg.text().slice(0, 300));
  });
  const allowed = url => /^(data|blob):/.test(url) || (local
    ? url.startsWith(entry) && !url.includes('/assets/fallback/')
    : url.startsWith('file:'));
  page.on('request', req => {
    if (!allowed(req.url())) requests.push(req.url());
  });
  page.on('pageerror', error => problems.push(error.message));
  if (local) {
    await page.route('**/*', route => allowed(route.request().url()) ? route.continue() : route.abort());
  }

  // Flutter puts simulated accessibility controls in a semantics tree.
  const click = locator => locator.evaluate(element => element.click());
  const button = name => page.getByRole('button', { name }).first();
  const activate = async locator => {
    await click(locator);
    await page.waitForTimeout(800);
  };
  async function writeNote(text) {
    await click(page.getByRole('textbox', { name: /اختياري/ }));
    await page.waitForFunction(() => ['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName));
    // Flutter installs the editable element and its listeners on separate frames.
    await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(() => done()))));
    await page.keyboard.insertText(text);
    await page.waitForFunction(value => document.activeElement?.value === value, text);
    if (!release) {
      const counter = Array.from(text).length + ' من 280 حرف';
      const deadline = Date.now() + 5000;
      while (Date.now() < deadline && !(await page.locator('body').ariaSnapshot()).includes(counter)) {
        await page.waitForTimeout(80);
      }
    }
  }
  async function settle() {
    await page.waitForSelector('#opening', { state: 'detached', timeout: 30000 });
    await page.waitForSelector('flutter-view', { state: 'attached' });
    const semantics = page.locator('flt-semantics-placeholder');
    if (await semantics.count()) await click(semantics);
    await page.waitForTimeout(800);
    return page.locator('body').ariaSnapshot();
  }

  async function savedIdentity() {
    return page.evaluate(() => {
      const key = Object.keys(localStorage).find(k => /ghareeb\.demo\.v[12]$/.test(k));
      return key && localStorage.getItem(key);
    });
  }

  // The v23→v24 bookmark check is optional. Older builds with different
  // bookmark labels can still use the original journal migration check.
  const checkBookmarks = release && process.env.TEST_SAVED_UPGRADE;
  const storedBookmarks = () => page.evaluate(() => {
    const key = Object.keys(localStorage).find(k => k.includes('ghareeb.saved.'));
    return key && localStorage.getItem(key);
  });
  let previousBookmarks;

  await page.goto(entry);
  const initial = await settle();
  assert.match(initial, /جرّب غريب/);
  // Old builds are the input to the upgrade test only. Never accept their
  // descriptive aliases in the current welcome screen.
  const oldWelcome = release && initial.includes('قط هادئ');
  if (!oldWelcome) {
    assert.match(initial, release ? /اختار (?:رمزك|شخصيتك|رسمة غريب)/ : /اختار رسمة غريب/);
    assert.match(initial, /هنا بنعرف بعض من مواقفنا/);
    if (!release) {
      assert.match(initial, /من غير اسم حقيقي أو صورة أو سؤال عن النوع/);
      assert.match(initial, /«نسمع باقي الفكرة؟»/);
      assert.match(initial, /«نكمل على جنب؟»/);
    }
    assert.doesNotMatch(initial, /قط هادئ|ثعلب فضولي/);
    for (const name of aliases) {
      assert.equal(await page.getByRole('button', { name, exact: true }).count(), 1,
        'Missing or duplicated character alias: ' + name);
    }
  }
  if (process.env.SCREENSHOTS) await page.screenshot({ path: 'first.png' });

  async function artwork() {
    const picture = page.locator('img[src^="data:image/jpeg"]');
    assert.equal(await page.locator('flutter-view').evaluate(v => getComputedStyle(v).direction), 'ltr');
    await picture.first().waitFor({ state: 'visible' });
    assert.ok(await picture.first().evaluate(img => img.complete && img.naturalWidth > 0));
  }
  await artwork();
  const join = Boolean(process.env.TEST_JOIN);
  if (!oldWelcome && !release) {
    await verifyCharacters(page);
    const before = await savedIdentity();
    await activate(button(/شخص واحد في ٣ مواقف/));
    for (const [prompt, reply, next] of [
      [/بعد يوم صعب/, /براحتك، أنا هنا/, /الموقف التالي/],
      [/قدّام الفريق/, /كتبت في الجروب دلوقتي/, /الموقف التالي/],
      [/صورة الخروجة/, /مش هبعتها تاني/, /^إغلاق$/],
    ]) {
      const moment = await page.locator('body').ariaSnapshot();
      assert.match(moment, prompt);
      assert.match(moment, reply);
      assertAnonymous(moment);
      await activate(button(next));
    }
    assert.equal(await savedIdentity(), before, 'The introductory portrait wrote to the board');
    console.log('Three situations before signup stayed anonymous and left the local board unchanged.');
    for (const [line, response, followUp] of [
      [/نسمع باقي الفكرة/, /هقول للمجموعة/, /هقول للكل/],
      [/نكمل على جنب/, /هسأل على انفراد/, /هقرّب بالشمسية/]
    ]) {
      await activate(button(line));
      const scene = await page.locator('body').ariaSnapshot();
      assert.match(scene, response);
      assert.match(scene, /نفس الشخص في موقف تاني/);
      assert.match(scene, followUp);
      assert.doesNotMatch(scene, generatedAlias);
      await activate(button(/قارن التصرّفين/));
      const both = await page.locator('body').ariaSnapshot();
      assert.match(both, /هقول للكل/);
      assert.match(both, /هقرّب بالشمسية/);
      assert.doesNotMatch(both, generatedAlias);
      await activate(button(/لو إنت اللي اتقاطعت/));
      await activate(button(/اتضايقت لما الكل/));
      const after = await page.locator('body').ariaSnapshot();
      assert.match(after, /المرّة الجاية هسألك الأول/);
      assert.match(after, /خلّينا هنا على راحتنا/);
      assert.doesNotMatch(after, generatedAlias);
      await activate(button(/غيّر كلامك/));
      await activate(button(/ارجع للمقارنة/));
      await activate(button(/اخفي المقارنة/));
      assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /ردّ الشخص التاني/);
      await activate(button(/^إغلاق$/));
      assert.equal(await savedIdentity(), before);
    }
    console.log('Both anonymous excerpts open their own follow-up without changing the local profile.');
    const preview = button(/أنهي ردّ أقرب لك؟/);
    await activate(preview);
    const dialog = await page.locator('body').ariaSnapshot();
    assert.match(dialog, /مثال من غريب/);
    assert.doesNotMatch(dialog, generatedAlias);
    await activate(button(/^إغلاق$/));
    await preview.waitFor({ state: 'attached' });
    assert.doesNotMatch(await page.locator('body').ariaSnapshot(), /مثال من غريب/);
    assert.equal(await savedIdentity(), before, 'The welcome example changed the local board');
    console.log('Opened and closed the anonymous example before registration.');
  }
  let saved;
  if (join) {
    await click(page.getByRole('button', { name: oldWelcome ? /قط هادئ/ : /أفق/ }));
    await click(page.getByRole('textbox'));
    await page.waitForFunction(() => document.activeElement?.tagName === 'INPUT');
    // One paste yields a single Flutter edit. Wait for the date formatter
    // to return its value before triggering a separate button activation.
    await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(() => done()))));
    await page.keyboard.insertText('15041995');
    await page.waitForFunction(() => document.activeElement?.value === '15/04/1995');
    await click(page.getByRole('button', { name: 'جرّب غريب' }));
    await page.waitForFunction(() =>
      Object.keys(localStorage).some(k => /ghareeb\.demo\.v[12]$/.test(k))
    );
    saved = await savedIdentity();
    assert.ok(saved);
    assert.doesNotMatch(saved, /15041995|1995-04-15|15\/04\/1995/);
    console.log('Saved a test adult locally without storing the registration date.');
  }

  await page.reload();
  const reopened = await settle();
  if (process.env.SCREENSHOTS) await page.screenshot({ path: 'reopened.png' });
  if (join) {
    if (oldWelcome) {
      if (process.env.TEST_DESKTOP || !reopened.includes('لو مكانك، موقف اليوم')) await artwork();
      else await button(/لو مكانك، موقف اليوم/).waitFor({ state: 'attached' });
    } else {
      await button(/اختار تصرّفك/).waitFor({ state: 'attached' });
      await artwork();
      assert.match(reopened, /لو مكانك/);
      assert.match(reopened, /موقف اليوم · /);
      await page.getByRole('heading', { name: /؟$/ }).first().waitFor({ state: 'attached' });
      assert.doesNotMatch(reopened, /قط هادئ|ثعلب فضولي/);
    }
    assert.ok(saved === await savedIdentity(), 'Saved identity has changed');
    assert.match(reopened, /شخصيتي|المحفوظات|الرئيسية/);
    assert.doesNotMatch(reopened, /جرّب غريب/);
    console.log('Registration persisted across local reload and home is visible.');
    if (process.env.TEST_DILEMMA === '1') {
      const { verifyDilemma } = require('./dilemma_smoke.cjs');
      await verifyDilemma({ page, button, activate, savedIdentity, assertAnonymous });
    }
    if (checkBookmarks) {
      await activate(button(/^حفظ$/));
      await button(/إزالة من المحفوظات/).waitFor({state: 'attached'});
      previousBookmarks = await storedBookmarks();
      assert.ok(previousBookmarks, 'Original bookmark did not persist');
    }
    await activate(button(oldWelcome ? /لو مكانك، موقف اليوم|اختار تصرّفك/ : /اختار تصرّفك/));
    if (!release) {
      // The earlier demo used direction controls and a different counter label.
      await writeNote('موقف');
      assert.match(await page.locator('body').ariaSnapshot(), /4 من 280 حرف/);
      console.log('Arabic note character counter passed.');
      await activate(button('إغلاق الموقف'));
      await page.getByRole('dialog').waitFor({state:'detached'});
      await button(/كمّل إجابتك/).waitFor({ state: 'attached' });
      assert.equal(await savedIdentity(), saved, 'A private draft was saved to the public board');
    }
  } else {
    assert.match(reopened, /جرّب غريب/);
  }
  if (join && !release) {
    const first = button(/أحدث مشاركة من ورق 2937/);
    await click(first);
    const open = page.getByRole('button', { name: /افتح النقاش/ }).first();
    await open.waitFor({ state: 'attached' });
    await page.waitForTimeout(400);
    if (process.env.SCREENSHOTS) await page.screenshot({ path: 'highlight.png' });
    await click(open);
    await open.waitFor({state:'detached'});
    await page.getByText(/اكتب ردّك/).or(page.getByRole('button', {name: /اكتب ردّك/})).first().waitFor({ state: 'attached' });
    await page.waitForTimeout(400);
    if (process.env.SCREENSHOTS) await page.screenshot({ path: 'thread.png' });
    assert.match(await page.locator('body').ariaSnapshot(), /إزاي أغيّر مجالي/);
    assert.ok(saved === await savedIdentity(), 'Opening a highlight changed the local board');
    await page.keyboard.press('Escape');
    await first.waitFor({state:'attached'});
    assert.ok(saved === await savedIdentity(), 'Closing a discussion changed the stored board');
    console.log('Opened the Paper highlight, visited the discussion and returned with Escape without changing stored data.');
    if (!local && process.env.TEST_COFFEE === '1') {
      const { verifyCoffee } = require('./coffee_smoke.cjs');
      await verifyCoffee({ page, button, activate });
      assert.equal(await savedIdentity(), saved, 'Coffee changed the stored board');
      console.log('Coffee consent, temporary answer, question and table changes, and exit passed.');
    }
    if (!local && process.env.TEST_THREAD_SEARCH === '1') {
      const { verifyThreadSearch } = require('./thread_search_smoke.cjs');
      await verifyThreadSearch({ page, button, activate });
      assert.equal(await savedIdentity(), saved, 'Thread search changed the stored board');
      console.log('Scoped reply search, next result, reading position and feed return passed.');
    }
    if (process.env.TEST_NAVIGATION) {
      const { verifyNavigation } = require('./navigation_smoke.cjs');
      await verifyNavigation({ page, button, activate });
      assert.equal(await savedIdentity(), saved, 'Navigation changed the stored board');
      console.log('Arabic search, community back, latest reply and return to reading passed.');
      if (!local && process.env.TEST_HIGHLIGHT_REPLY) {
        const { verifyHighlightReply } = require('./navigation_smoke.cjs');
        const message = await verifyHighlightReply({ page, button, activate });
        const updated = await savedIdentity();
        assert.notEqual(updated, saved, 'Demo reply was not retained');
        assert.equal(updated.split(message).length, 2);
        console.log('Highlight reply draft, publish and discussion jump passed.');
      }
    }
    if (!local && process.env.TEST_INLINE_REPLY) {
      const { verifyInlineReply } = require('./inline_smoke.cjs');
      if (process.env.TEST_NAVIGATION) {
        await page.reload();
        await settle();
      }
      await verifyInlineReply({ page, button, activate, savedIdentity });
    }
    if (process.env.TEST_SCENARIO) {
      await page.reload();
      await settle();
      await activate(button(/اختار تصرّفك|كمّل إجابتك/));
      await activate(page.getByRole('radio', { name: /تصرّف تاني/ }));
      const reason = 'ملاحظة خاصة غير منشورة';
      await writeNote(reason);
      const share = page.getByRole('checkbox', { name: /أضيف السبب/ });
      assert.equal(await share.isChecked(), false);
      await activate(button(/راجع إجابتك/));
      const preview = await page.locator('body').ariaSnapshot();
      assert.match(preview, /السبب خاص ومؤقت/);
      assert.ok(!preview.includes(reason));
      await activate(button(/تأكيد الاختيار ومسح السبب/));
      const more = button(/مشاركات تانية لنفس الشخص/);
      await more.waitFor({ state: 'attached' });
      const after = await savedIdentity();
      assert.ok(after && !after.includes(reason));
      const stored = JSON.parse(after);
      const board = typeof stored === 'string' ? JSON.parse(stored) : stored;
      const answers = Object.values(board.answers);
      assert.equal(answers.length, 1);
      assert.equal(answers[0].option_id, 'other');
      assert.equal(answers[0].note, '');
      await verifyAnonymousAnswers({ page, button, activate, more, savedIdentity, after });
      console.log('Private reason, anonymous answers, explicit alias reveal and return passed.');
    }
  }
  if (release) {
    const other = page.getByRole('radio', { name: /تصرّف تاني/ });
    await activate(other);
    await writeNote('سبب اختياري القديم');
    if (!oldWelcome) {
      // v38 keeps the reason private unless its author explicitly includes it.
      const share = page.getByRole('checkbox', { name: /أضيف السبب لإجابتي في التجربة/ });
      assert.equal(await share.isChecked(), false);
      await activate(share);
      assert.equal(await share.isChecked(), true);
    }
    await activate(button('راجع إجابتك'));
    await activate(button('تأكيد الإجابة'));
    const answered = await savedIdentity();
    assert.notEqual(answered, saved);
    const data = JSON.parse(answered);
    const board = typeof data === 'string' ? JSON.parse(data) : data;
    assert.equal(Object.values(board.answers).length, 1);
    assert.equal(Object.values(board.answers)[0].option_id, 'other');
    assert.equal(Object.values(board.answers)[0].note, 'سبب اختياري القديم');
    await page.goto('about:blank');
    await fs.copyFile(release, path);
    await page.goto(entry);
    const upgraded = await settle();
    assert.match(upgraded, /مواقفي/);
    assert.match(upgraded, /أحدث مشاركة من ورق 2937/);
    assert.doesNotMatch(upgraded, /قط هادئ|ثعلب فضولي/);
    assert.ok(await savedIdentity() === answered, 'Unexpected change to local board');
    await activate(button(/مواقفي/));
    const hidden = await page.locator('body').ariaSnapshot();
    assert.match(hidden, /النهارده/);
    assert.doesNotMatch(hidden, /تصرّف تاني|سبب اختياري القديم/);
    await activate(button(/النهارده/));
    const expanded = await page.locator('body').ariaSnapshot();
    assert.match(expanded, /تصرّف تاني/);
    assert.match(expanded, /سبب اختياري القديم/);
    await activate(button('إغلاق مواقفي'));
    assert.ok(await savedIdentity() === answered, 'Unexpected change to local board');
    console.log('The journal restored the earlier selection, hidden until expanded. Stored data was unchanged.');
    if (checkBookmarks) {
      assert.equal(await storedBookmarks(), previousBookmarks);
      await activate(button(/^المحفوظات/));
      await activate(button(/عرض كشبكة/));
      await button(/إزالة من المحفوظات/).waitFor({state: 'attached'});
      assert.match(await page.locator('body').ariaSnapshot(), /إزاي أغيّر مجالي/);
      assert.equal(await storedBookmarks(), previousBookmarks);
      console.log('The earlier bookmark still opens in the updated grid. Stored bookmarks were unchanged.');
    }
  }
  assert.deepEqual(requests, []);
  assert.deepEqual(problems, []);
  console.log('Opened twice in Chromium with no external requests or console errors.');
}

(async () => {
  assert.ok(process.argv[2], 'Provide the HTML path or --loopback.');
  if (process.env.TEST_DILEMMA === '1') {
    assert.ok(process.env.TEST_JOIN && !process.env.TEST_UPGRADE_FROM,
      'Dilemma requires TEST_JOIN=1 on the current member demo.');
  }
  if (process.env.TEST_SCENARIO) {
    assert.ok(process.env.TEST_JOIN && !process.env.TEST_UPGRADE_FROM && process.argv[2] !== '--loopback',
      'Scenario submission requires TEST_JOIN=1 and a standalone member file.');
  }
  if (process.env.TEST_COFFEE === '1') {
    assert.ok(process.env.TEST_JOIN && !process.env.TEST_UPGRADE_FROM && process.argv[2] !== '--loopback',
      'Coffee requires TEST_JOIN=1 and a standalone member file.');
  }
  if (process.env.TEST_UPGRADE_FROM) {
    assert.ok(process.env.TEST_JOIN, 'An upgrade requires TEST_JOIN=1.');
    assert.notEqual(process.argv[2], '--loopback', 'An upgrade requires two standalone HTML files.');
  }
  const browser = await chromium.launch({
    executablePath: process.env.CHROMIUM_BINARY,
    args: process.env.TEST_SOFTWARE_RENDERER ? ['--disable-webgl', '--disable-gpu'] : []
  });
  try {
    if (process.env.TEST_UPGRADE_FROM) {
      // Only touch files in an isolated test directory. Preserve the exact
      // file URL across builds to keep the browser's local data available.
      const folder = await fs.mkdtemp(paths.join(os.tmpdir(), 'ghareeb-test-'));
      const copy = paths.join(folder, 'Ghareeb.html');
      try {
        await fs.copyFile(process.env.TEST_UPGRADE_FROM, copy);
        await verify(browser, copy, process.argv[2]);
      } finally {
        await fs.rm(folder, { recursive: true, force: true });
      }
    } else {
      await verify(browser, process.argv[2]);
    }
  }
  finally { await browser.close(); }
})().catch(error => { console.error(error); process.exitCode = 1; });

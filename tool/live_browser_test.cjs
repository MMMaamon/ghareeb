'use strict';

// Node 24 + Playwright. Pass the staged dist containing client/ and server/.
// node ghareeb/tool/live_browser_test.cjs /path/to/dist
// GH_BROWSER_DIST=/path/to/dist node --test ghareeb/tool/live_browser_test.cjs
// Set CHROMIUM_BINARY for a local executable. A Chromium loaded from a Linux
// memory file also needs the subprocess and software rendering options below.
// GH_CONNECTIONS=1 GH_LIVE_PREVIEW=1 node ghareeb/tool/live_browser_test.cjs /path/to/v49/dist
// Only the origin string is real. Chromium is offline. The two accounts
// are registered from the UI in the staged Worker's in-memory database.
const assert = require('node:assert/strict');
const { randomBytes } = require('node:crypto');
const { readFile, realpath } = require('node:fs/promises');
const { extname, join, resolve, sep } = require('node:path');
const { test } = require('node:test');
const { database } = require('./live_test_db.cjs');

// A build for another address (GHAREEB_HOST) is tested at that address.
const origin = process.env.GH_ORIGIN || 'https://ghareeb-community.lastinglapis1.chatgpt.site';
const story = 'حد قاطعني مرتين في الاجتماع. إزاي أرجع لكلامي بهدوء؟';
const reply = 'ممكن تقول بهدوء إنك لسه مكمّلتش فكرتك.';
const privateText = 'شكراً إنك سمعتني النهارده.';
const answerText = 'وأنا كمان استفدت من كلامك عن الاجتماع.';
const groupedCode = /\b[0-9a-f]{5}(?:-[0-9a-f]{5}){7}\b/i;
const credential = /^[a-f0-9]{64}$/;
const publicKey = /^04[a-f0-9]{128}$/;
const ciphertext = /^(?:[a-f0-9]{2}){29,4828}$/;
const timeout = Number(process.env.GH_BROWSER_TIMEOUT_MS || 90000);
const types = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json', '.wasm': 'application/wasm', '.css': 'text/css',
  '.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg',
  '.webp': 'image/webp', '.svg': 'image/svg+xml', '.ico': 'image/x-icon',
  '.ttf': 'font/ttf', '.otf': 'font/otf', '.woff2': 'font/woff2',
};

async function localWorker(dist, t) {
  // The Worker must use only its local bindings, even if it changes later.
  const outbound = t.mock.method(globalThis, 'fetch', async () => {
    throw new Error('Outbound fetch is disabled in the local Worker test');
  });
  t.after(() => assert.equal(outbound.mock.callCount(), 0));
  const root = await realpath(join(dist, 'client'));
  const source = await readFile(join(dist, 'server', 'index.js'));
  const worker = (await import('data:text/javascript;base64,' + source.toString('base64'))).default;
  const env = {
    DB: database(t, 'drizzle/0001_direct.sql'),
    GHAREEB_PEPPER: 'locally-generated-example-for-testing-only-00000000',
    ASSETS: { async fetch(request) {
      const url = new URL(request.url);
      assert.equal(url.origin, origin);
      assert.match(request.method, /^(GET|HEAD)$/);
      const path = url.pathname === '/' ? '/index.html' : decodeURIComponent(url.pathname);
      const file = await realpath(resolve(root, '.' + path));
      assert.ok(file.startsWith(root + sep), 'Asset outside the staged client');
      return new Response(request.method === 'HEAD' ? null : await readFile(file), {
        headers: { 'Content-Type': types[extname(file)] ?? 'application/octet-stream' },
      });
    } },
  };
  return request => worker.fetch(request, env);
}

// Tap Flutter's accessibility controls, including controls painted on CanvasKit.
async function member(browser, dispatch, subject, trace, { person, guest = false } = {}) {
  const context = await browser.newContext({
    offline: true, serviceWorkers: 'block', locale: 'ar-EG',
    viewport: { width: 1220, height: 940 },
  });
  // Capture the result of the same copy action offered to a member. An
  // isolated clipboard keeps the trial code off the host OS clipboard.
  await context.addInitScript(() => {
    let content = '';
    Object.defineProperty(navigator, 'clipboard', {value: {
      writeText: async text => {content = text;},
      readText: async () => {const value = content; content = ''; return value;},
    }});
  });
  const username = 'reader' + subject;
  const password = 'Test7!' + randomBytes(8).toString('hex');
  const replacement = 'Next7!' + randomBytes(8).toString('hex');
  const { issues, envelopes, secrets, steps } = trace;
  secrets.push(password, replacement);
  const localSecrets = [password, replacement];
  let board, chat, inbox, session, pub, eventConnections = 0;
  const writes = [], accounts = [];
  const sent = new Map();
  function checkPrivate(text) {
    assert.ok(!groupedCode.test(text), 'Recovery code on the wire');
    assert.ok(!secrets.some(value => text.includes(value)), 'Private material on the wire');
  }
  await context.routeWebSocket('**/*', async socket => {
    issues.push('Unexpected socket request');
    await socket.close();
  });
  // Install before creating the page. There is deliberately no network
  // fallback for an unknown origin, a missing asset or a Worker exception.
  await context.route('**/*', async route => {
    const req = route.request();
    const url = new URL(req.url());
    let phase = 'outbound request';
    try {
      assert.equal(url.origin, origin, 'Blocked request outside the staged site');
      const headers = new Headers(await req.allHeaders());
      assert.equal(headers.has('oai-authenticated-user-id'), false);
      headers.set('CF-IPCountry', 'EG');
      const body = req.postDataBuffer();
      checkPrivate(decodeURIComponent(url.href));
      checkPrivate(JSON.stringify(Object.fromEntries(headers)));
      const input = body ? JSON.parse(body.toString('utf8')) : null;
      if (input) {
        checkPrivate(JSON.stringify(input));
        assert.ok(!('local' in input) && !('code' in input), 'Client-only vault fields left the tab');
        if (input.vault) assert.deepEqual(Object.keys(input.vault).sort(), ['backup', 'proof', 'pub', 'wrapped']);
      }
      if (url.pathname === '/api/direct' && input?.op === 'send') {
        phase = 'outgoing envelope';
        assert.ok(!('body' in input) && ciphertext.test(input.box));
        assert.ok(input.channel && input.channel === chat.channel);
        assert.equal(input.viewer, board.me.id);
        assert.equal(input.member, chat.member);
        assert.ok(!envelopes.has(input.id));
      }
      phase = 'staged Worker';
      const response = await dispatch(new Request(url, {
        method: req.method(), headers, body: body ?? undefined,
      }));
      if (url.pathname === '/api/events') {
        // Playwright's offline route fulfils a finite body. Verify a real
        // authenticated handshake, then cancel the stream and its timer.
        phase = 'event stream';
        const reader = response.body.getReader();
        try {
          assert.equal(req.method(), 'GET');
          assert.equal(url.search, '');
          assert.ok(session && headers.get('X-Ghareeb-Session') === session);
          assert.equal(headers.get('X-Ghareeb-Viewer'), board.me.id);
          assert.equal(response.status, 200);
          assert.match(response.headers.get('content-type') ?? '', /^text\/event-stream\b/);
          assert.match(response.headers.get('cache-control') ?? '', /no-store/);
          checkPrivate(JSON.stringify(Object.fromEntries(response.headers)));
          const first = await reader.read();
          assert.equal(first.done, false);
          assert.equal(Buffer.from(first.value).toString(), 'data: ready\n\n');
          eventConnections++;
        } finally {
          await reader.cancel();
        }
        await route.fulfill({
          status: 200, headers: Object.fromEntries(response.headers), body: ': offline smoke test\n\n',
        });
        return;
      }
      const bytes = Buffer.from(await response.arrayBuffer());
      phase = 'API privacy';
      if (url.pathname.startsWith('/api/')) {
        checkPrivate(JSON.stringify(Object.fromEntries(response.headers)));
        checkPrivate(bytes.toString('utf8'));
      }
      if (url.pathname === '/api/account') {
        phase = 'account response ' + response.status;
        const data = JSON.parse(bytes.toString('utf8'));
        checkPrivate(JSON.stringify(data));
        assert.equal(response.status, 200, data.error);
        assert.equal(data.ok, true);
        const { op } = input;
        if (['register', 'login', 'recoverFinish'].includes(op)) {
          assert.ok(credential.test(input.password));
        }
        if (op === 'register' || op === 'recoverFinish') {
          assert.ok(publicKey.test(input.vault.pub) && credential.test(input.vault.proof));
          assert.ok(ciphertext.test(input.vault.wrapped) && ciphertext.test(input.vault.backup));
          if (op === 'register') pub = input.vault.pub;
          assert.ok(pub === input.vault.pub, 'Reset changed identity key');
        }
        if (op === 'recoverStart' || op === 'recoverFinish') {
          assert.ok(credential.test(input.proof));
          assert.ok(!data.token, 'Recovery returned a login session');
        }
        if (op === 'register' || op === 'login') {
          assert.ok(data.vault.pub === pub && ciphertext.test(data.vault.wrapped));
          assert.ok(typeof data.token === 'string' && data.token.length > 0);
          session = data.token;
        } else if (op === 'logout') {
          session = chat = inbox = undefined;
        }
        accounts.push(op);
      } else if (url.pathname === '/api/community' || url.pathname === '/api/direct') {
        phase = 'member response ' + response.status;
        const text = bytes.toString('utf8');
        assert.ok(!text.includes(username), 'Private login name exposed');
        assert.doesNotMatch(text, /account_key|oai-authenticated-user-id/);
        if (session && req.method() === 'POST') {
          assert.ok(headers.get('X-Ghareeb-Session') === session, 'Missing or wrong session');
        }
        const data = JSON.parse(text);
        checkPrivate(JSON.stringify(data));
        assert.equal(response.status, 200, data.error);
        assert.match(response.headers.get('cache-control') ?? '', /no-store/);
        if (req.method() === 'GET') {
          if (url.pathname === '/api/community') {
            // Match the client on a conditional refresh. A "same" reply
            // carries no snapshot and can arrive while the other tab registers.
            if (data.same === true) {
              assert.equal(data.signedIn, true);
              assert.ok(board?.me && session);
            } else board = data;
          } else if (data.messages) {
            phase = 'incoming envelopes';
            assert.ok(data.channel && publicKey.test(data.pub));
            for (const message of data.messages) {
              const expected = envelopes.get(message.id);
              assert.ok(!('body' in message) && expected && ciphertext.test(message.box));
              assert.ok(message.box === expected.box && data.channel === expected.channel);
              assert.equal(message.mine, expected.sender === board.me.id);
            }
            chat = data;
          } else if (data.conversations) inbox = data;
        }
        if (req.method() === 'POST') {
          assert.equal(data.ok, true);
          if (input.op === 'send') {
            const { id, box, channel, viewer } = input;
            envelopes.set(id, { box, channel, sender: viewer });
            sent.set(id, box);
          }
          writes.push(input.op);
        }
      }
      await route.fulfill({
        status: response.status, headers: Object.fromEntries(response.headers), body: bytes,
      });
    } catch {
      // Never include HTTP bytes, credentials or app exceptions in test output.
      issues.push(subject + ' ' + req.method() + ' ' + phase);
      await route.abort('blockedbyclient').catch(() => {});
    }
  });
  const page = await context.newPage();
  page.setDefaultTimeout(timeout);
  page.on('pageerror', () => issues.push(subject + ': uncaught page exception'));
  page.on('console', msg => {
    if (msg.type() === 'error') issues.push(subject + ': console error');
  });
  const button = name => page.getByRole('button', { name }).first();
  // Flutter can expose a tappable ListTile as either role on the web.
  const row = name => button(name).or(page.getByRole('group', { name })).first();
  const snapshot = () => page.locator('body').ariaSnapshot();
  const tap = async target => {
    const locator = target instanceof RegExp ? button(target) : target;
    steps.set(subject, 'click ' + (target instanceof RegExp ? target.source : 'control'));
    await locator.evaluate(element => element.click());
    await page.waitForTimeout(450);
  };
  async function until(check, description) {
    steps.set(subject, 'wait for ' + ([privateText, answerText].includes(description) ? 'decryption' : description));
    const deadline = Date.now() + timeout;
    do {
      assert.deepEqual(issues, []);
      const result = await check();
      if (result) return result;
      await page.waitForTimeout(150);
    } while (Date.now() < deadline);
    assert.fail(subject + ' timed out waiting for ' + description);
  }
  function see(text) {
    return until(async () => {
      const content = await snapshot();
      return content.includes(text) && content;
    }, text);
  }
  async function type(text, field = page.getByRole('textbox').first()) {
    await tap(field);
    await page.waitForFunction(() => ['INPUT', 'TEXTAREA'].includes(document.activeElement?.tagName));
    await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(() => done()))));
    await page.keyboard.insertText(text);
    await page.waitForFunction(value => document.activeElement?.value === value, text);
  }
  async function publish(text, isReply) {
    const count = writes.length;
    await tap(isReply ? (board.extended72 ? /^ردّ على الموقف$/ : /^ردّ$/) : board.extended72 ? row(/إيه الموقف اللي شاغلك/) : /^احكي موقف عشته$/);
    await type(text);
    await tap(/^معاينة$/);
    const confirm = button(isReply ? /^نشر الرد$/ : /^نشر المشاركة$/);
    await confirm.waitFor({ state: 'attached' });
    await see(text);
    assert.equal(writes.length, count, 'Preview wrote to the database');
    await tap(confirm);
    await confirm.waitFor({ state: 'detached' });
    await see(text);
    assert.deepEqual(writes.slice(count), ['publish']);
    const rows = board.posts.filter(post => post.body === text);
    assert.equal(rows.length, 1);
    assert.equal(rows[0].author_id, board.me.id);
    return rows[0];
  }
  async function refresh() {
    await page.bringToFront();
    await tap(/^تحديث$/);
  }
  // A member's page opens with the member: the drawing, the nickname, the words.
  async function met(other) {
    const page = await see('مواقفه');
    assert.ok(page.includes(other.name), 'The page opened without its nickname');
  }
  async function home() {
    await until(() => board?.me, 'member snapshot');
    return see(board.extended72 ? 'إيه الموقف اللي شاغلك؟' : 'احكي موقف عشته');
  }
  async function follow() {
    await tap(/^متابعة$/);
    await see('إلغاء المتابعة');
  }
  async function signOut() {
    await tap(board.extended72 ? row(/^إعدادات الحساب/) : /فتح شخصيتي/);
    if (board.extended72) {
      await see('الصفحة الشخصية');
      if (!await button(/^تسجيل الخروج$/).count()) {
        await page.mouse.move(460, 680);
        await page.mouse.wheel(0, 1300);
      }
    }
    await tap(/^تسجيل الخروج$/);
  }
  async function refreshChat() {
    await page.bringToFront();
    if (board.extended72) await tap(/^خصوصية المحادثة$/);
    await tap(row(/^تحديث المحادثة$/));
  }
  async function profile(other, fromReply) {
    await tap(row(new RegExp('^' + other.name)));
    await met(other);
    await tap(row(fromReply ? /^ردوده/ : /^مواقفه/));
    await see(fromReply ? reply : story);
    // What the answers say about a member is one step behind their page.
    const count = writes.length;
    await tap(/^بصمة الشخصية$/);
    await see(fromReply ? 'الردّ اللي شدّك' : 'المنشور الأصلي');
    await tap(/^رجوع$/);
    await met(other);
    assert.equal(writes.length, count, 'Reading about a member sent a write');
  }
  async function open(params = {}) {
    const url = new URL('/', origin);
    url.search = new URLSearchParams(params).toString();
    await page.bringToFront();
    await page.goto(url.href, { waitUntil: 'domcontentloaded' });
    await page.waitForSelector('#opening', { state: 'detached' });
    await page.waitForSelector('flutter-view', { state: 'attached' });
    const semantics = page.locator('flt-semantics-placeholder');
    if (await semantics.count()) await tap(semantics);
  }

  // A masked field can be a native input without a textbox role.
  const input = name => page.getByRole('textbox', { name })
    .or(page.locator('input, textarea').and(page.getByLabel(name))).first();

  async function authenticate(register, secret = password) {
    if (register) await tap(/^إنشاء حساب جديد$/);
    await type(username, input(/اسم الدخول/));
    await type(secret, input(/^كلمة السر/));
    if (register) {
      const adult = page.getByRole('checkbox', { name: /عمري/ });
      assert.equal(await adult.isChecked(), false);
      await tap(adult);
      assert.equal(await adult.isChecked(), true);
    }
    await tap(register ? /^إنشاء الحساب$/ : /^دخول$/);
  }

  async function saveCode() {
    // The reset form has a suffix icon with the same reveal label.
    const hidden = await see('احفظ رمز الاستعادة');
    assert.ok(!groupedCode.test(hidden), 'Hidden code was available to a screen reader');
    await tap(/^إظهار رمز الاستعادة$/);
    await tap(/^نسخ الرمز$/);
    const code = await page.evaluate(() => navigator.clipboard.readText());
    assert.ok(groupedCode.test(code) && code.length === 47, 'Expected a new recovery code from Copy');
    secrets.push(code, code.replaceAll('-', ''));
    localSecrets.push(code, code.replaceAll('-', ''));
    const saved = page.getByRole('checkbox', { name: /حفظت الرمز في مكان آمن/ });
    assert.equal(await saved.isChecked(), false);
    await tap(saved);
    assert.equal(await saved.isChecked(), true);
    await tap(/^متابعة$/);
    return code;
  }

  async function checkSession(active) {
    const storage = await page.evaluate(hidden => {
      const keys = ['ghareeb.member.session', 'ghareeb.member.vault'];
      return {
        tab: keys.map(key => Boolean(sessionStorage.getItem(key))),
        persistent: keys.some(key => localStorage.getItem(key) !== null),
        exposed: [localStorage, sessionStorage].some(store => Object.keys(store).some(key =>
          hidden.some(value => store.getItem(key).includes(value)))),
      };
    }, localSecrets);
    assert.deepEqual(storage, { tab: [active, active], persistent: false, exposed: false });
  }

  async function recover() {
    const original = board.me.id;
    await open();
    await home();
    await signOut();
    await see('إنشاء حساب جديد');
    await until(() => accounts.includes('logout'), 'logout');
    await checkSession(false);
    // Load an entirely new Flutter instance with no cached decryption state.
    await open();
    await see('نسيت كلمة السر؟');
    await tap(/^نسيت كلمة السر؟$/);
    await type(username, input(/اسم الدخول/));
    await type(recoveryCode, input(/^رمز الاستعادة/));
    await type(replacement, input(/^كلمة السر الجديدة/));
    await type(replacement, input(/تأكيد كلمة السر/));
    await tap(/^تغيير كلمة السر$/);
    const rotated = await saveCode();
    assert.ok(rotated !== recoveryCode, 'Reset did not issue a fresh recovery code');
    await see('إنشاء حساب جديد');
    await checkSession(false);
    await open();
    await see('إنشاء حساب جديد');
    await authenticate(false, replacement);
    await home();
    assert.equal(board.me.id, original);
    assert.deepEqual(accounts, ['register', 'logout', 'recoverStart', 'recoverFinish', 'login']);
    await checkSession(true);
  }

  await open(person ? { person: person.id } : {});
  const welcome = await see('إنشاء حساب جديد');
  if (guest) {
    assert.ok(!welcome.includes(person.name));
    assert.equal(new URL(page.url()).searchParams.get('person'), person.id);
    assert.ok(!board?.signedIn);
    assert.equal(await button(/انضم لمجتمع غريب/).count(), 0);
    assert.deepEqual(accounts, []);
    assert.deepEqual(writes, []);
  }
  await authenticate(true);
  const recoveryCode = await saveCode();
  // The persona is given at once. Its drawing can be designed later.
  if (person) await met(person);
  else await home();
  assert.deepEqual(accounts, ['register']);
  await checkSession(true);
  if (person) assert.equal(new URL(page.url()).searchParams.get('person'), person.id);
  assert.deepEqual(writes, ['join']);
  assert.ok(Number.isInteger(board.me.avatar) && board.me.avatar >= 0 && board.me.avatar < 8);
  assert.match(board.me.name, /^\S+ \d{6}$/);
  assert.deepEqual(board.posts, []);
  return {
    page, tap, button, row, type, publish, refresh, profile, met, open, see, until, writes, accounts,
    login: () => authenticate(false), checkSession, recover, sent, home, follow, signOut, refreshChat,
    get eventConnections() { return eventConnections; },
    get board() { return board; },
    get chat() { return chat; },
    get inbox() { return inbox; },
  };
}

const dist = process.argv[2] || process.env.GH_BROWSER_DIST;
const instructions = 'Set GH_BROWSER_DIST to the staged dist containing client/ and server/index.js, or pass that directory to node tool/live_browser_test.cjs.';
const skip = !dist && process.env.NODE_TEST_CONTEXT ? instructions : false;
// Top-level cases run sequentially. Each starts with an empty database and
// closes both pages before the next case allocates another Chromium process.
function hostedTest(name, run) {
  test(name, { skip, concurrency: false }, t => withBrowser(t, run));
}

async function withBrowser(t, run) {
  assert.ok(dist, instructions);
  const dispatch = await localWorker(resolve(dist), t);
  const { chromium } = require('playwright');
  const trace = {
    issues: [], envelopes: new Map(), steps: new Map(), secrets: [privateText, answerText],
  };
  const executablePath = process.env.CHROMIUM_BINARY || process.env.LOCAL_CHROMIUM;
  const memoryExecutable = executablePath?.startsWith('/proc/');
  const browser = await chromium.launch({
    executablePath,
    timeout,
    args: ['--disable-background-networking', '--no-proxy-server', '--host-resolver-rules=MAP * ~NOTFOUND',
      '--disable-webgl', '--disable-gpu',
      ...(memoryExecutable ? ['--browser-subprocess-path=' + executablePath, '--no-zygote',
        '--in-process-gpu', '--disable-software-rasterizer', '--disable-webgl2', '--disable-gpu-compositing'] : [])],
  });
  try {
    const register = (subject, options) =>
      member(browser, dispatch, subject, trace, options);
    await run(t, register);
    assert.deepEqual(trace.issues, []);
  } catch (error) {
    // Accessibility snapshots may include a recovery code. Only share test
    // locations and the last UI step, never account data or raw exceptions.
    for (const [subject, step] of trace.steps) t.diagnostic(subject + ': ' + step);
    for (const issue of trace.issues.slice(0, 3)) t.diagnostic(issue);
    const frames = String(error.stack).match(/live_browser_test\.cjs:\d+:\d+/g) ?? [];
    throw new Error('Offline browser verification failed at ' + frames.slice(0, 4).join(', '));
  } finally {
    await browser.close();
  }
}

async function checkStorage(actors) {
  for (const actor of actors) {
    assert.equal(await actor.page.evaluate(messages =>
      [localStorage, sessionStorage].some(store =>
        Object.keys(store).some(key => messages.some(text => store.getItem(key).includes(text)))),
      [privateText, answerText]), false);
  }
}

// Each actor reads only their own selection. Test through the visible
// expression buttons, opened from the post's reaction button, which then shows
// the choice. A new reaction is not a public post or message.
const chosen81 = {
  support: /وقفت جنبي/, perspective: /غيّرت تفكيري/, understood: /حسّيت إنك فاهمني/,
  laughter: /ضحّكتني/, relief: /ريّحتني/,
};
async function gesture79(actor, label, target, expected) {
  const count = actor.writes.length;
  const total = actor.board.posts.length;
  const key = (target.parent_id ? 'reply:' : 'post:') + target.id;
  const opener = chosen81[actor.board.my_impacts[key]] ?? /^تفاعل$/;
  await actor.tap(actor.page.getByRole('button', { name: opener }).last());
  await actor.see('لقبك للكاتب فقط');
  await actor.tap(actor.page.getByRole('button', { name: label }).last());
  await actor.until(() => actor.writes.length > count &&
    (actor.board.my_impacts[key] ?? null) === expected, 'gesture receipt ' + (expected || 'clear'));
  // The closing sheet carries the same words as the button that opens it.
  await actor.until(async () => !(await actor.page.locator('body').ariaSnapshot()).includes('لقبك للكاتب فقط'),
    'gesture sheet closed');
  assert.deepEqual(actor.writes.slice(count), ['impact']);
  assert.equal(actor.board.posts.length, total);
}

hostedTest('two hosted Flutter members share a thread, follow one another and exchange a private message offline', async (t, register) => {
  const a = await register('first');
  const b = await register('second');
  assert.notEqual(a.board.me.id, b.board.me.id);
  t.diagnostic('Two independent memberships created from the hosted welcome screen.');

  await a.page.bringToFront();
  const root = await a.publish(story, false);
  assert.equal(root.parent_id, null);
  await b.refresh();
  assert.ok((await b.see(story)).includes(a.board.me.name));
  await b.tap(/^حفظ$/);
  await b.see('إزالة من المحفوظات');
  assert.deepEqual(b.board.saved, [root.id]);
  if (b.board.extended72) {
    await gesture79(b, /وقفت جنبي/, root, 'support');
    await gesture79(b, /غيّرت تفكيري/, root, 'perspective');
    await gesture79(b, /غيّرت تفكيري/, root, null);
    await gesture79(b, /حسّيت إنك فاهمني/, root, 'understood');
    t.diagnostic('Private post gesture, replacement and removal verified, one write per tap.');
  }
  const answer = await b.publish(reply, true);
  assert.equal(answer.parent_id, root.id);
  await b.profile(a.board.me, false);
  if (b.board.safety67?.favorites93) {
    await b.tap(/^احفظ الشخصية$/);
    await b.see('في قائمتي الخاصة');
    assert.deepEqual(b.board.safety67.favorites93, [a.board.me.id]);
    assert.deepEqual(b.board.following, []);
    assert.deepEqual(b.board.mutual, []);
    await b.tap(/^في قائمتي الخاصة$/);
    await b.until(() => b.board.safety67.favorites93.length === 0, 'remove private profile bookmark');
    await b.tap(/^احفظ الشخصية$/);
    await b.see('في قائمتي الخاصة');
  }
  await b.follow();
  assert.deepEqual(b.board.following, [a.board.me.id]);
  assert.deepEqual(b.board.mutual, []);
  assert.equal(await b.button(/^رسالة$/).count(), 0);
  await b.tap(/^رجوع$/);

  await a.refresh();
  assert.ok((await a.see(reply)).includes(b.board.me.name));
  assert.deepEqual(a.board.saved, []);
  if (a.board.safety67?.favorites93) {
    assert.deepEqual(a.board.safety67.favorites93, []);
    assert(!a.board.activity.some(event => event.kind === 'favorite93'));
    t.diagnostic('Profile saved, removed and restored with no follow or alert.');
  }
  if (a.board.extended72) {
    assert.deepEqual(a.board.my_impacts, {});
    const received = a.board.activity.filter(ev => ev.kind === 'impact' && ev.post === root.id);
    assert.equal(received.length, 1);
    assert.equal(received[0].actor, b.board.me.id);
    assert.equal(received[0].effect, 'understood');
  }
  assert.ok(a.board.activity.some(event => event.post === answer.id && event.actor === b.board.me.id));
  await a.tap(/^النقاش/);
  await a.see(story);
  await a.see(reply);
  if (a.board.extended72) {
    await gesture79(a, /ضحّكتني/, answer, 'laughter');
    await gesture79(a, /ريّحتني/, answer, 'relief');
  }
  await a.tap(/^رجوع$/);
  t.diagnostic('Post, reply, private bookmark, activity and thread verified across accounts.');

  await a.profile(b.board.me, true);
  await a.follow();
  await a.see('رسالة');
  assert.deepEqual(a.board.mutual, [b.board.me.id]);
  await a.tap(/^رسالة$/);
  await send(a, privateText);
  await b.refresh();
  assert.ok(!(await b.see(story)).includes(privateText));
  assert.deepEqual(b.board.mutual, [a.board.me.id]);
  if (b.board.extended72) {
    assert.deepEqual(b.board.my_impacts, { ['post:' + root.id]: 'understood' });
    const received = b.board.activity.filter(ev => ev.kind === 'impact' && ev.post === answer.id);
    assert.equal(received.length, 1);
    assert.equal(received[0].actor, a.board.me.id);
    assert.equal(received[0].effect, 'relief');
    t.diagnostic('Both writers received exactly their latest gesture on the correct post or reply.');
  }
  await b.profile(a.board.me, false);
  await b.tap(/^رسالة$/);
  await b.see(privateText);
  assert.ok(b.chat.messages.some(m => !m.mine && a.sent.get(m.id) === m.box));
  if (a.board.extended72) {
    await send(b, answerText);
    await a.refreshChat();
    await a.see(answerText);
    assert.ok(a.chat.messages.some(m => !m.mine && b.sent.get(m.id) === m.box));
    assert.ok(a.eventConnections && b.eventConnections, 'Missing event handshake');
    t.diagnostic('Both tabs authenticated the event stream and decrypted a reply from the other tab.');
  }
  await checkStorage([a, b]);
  t.diagnostic('Mutual chat delivered privately. No external requests or client errors.');
});

async function followLinked(actor, peer, mutual) {
  const person = peer.board.me;
  await actor.met(person);
  assert.deepEqual(actor.board.posts, []);
  await actor.follow();
  assert.deepEqual(actor.board.following, [person.id]);
  assert.deepEqual(actor.board.mutual, mutual ? [person.id] : []);
  if (mutual) await actor.see('رسالة');
  else assert.equal(await actor.button(/^رسالة$/).count(), 0);
}

async function send(actor, text) {
  await actor.page.bringToFront();
  await actor.until(() => actor.chat?.channel && actor.chat?.pub, 'encrypted channel');
  await actor.type(text);
  await actor.tap(/^إرسال الرسالة$/);
  await actor.until(() => actor.chat.messages.some(m => m.mine && actor.sent.get(m.id) === m.box),
    'outgoing ciphertext');
  await actor.see(text);
  assert.equal(actor.writes.filter(op => op === 'send').length, 1);
}

async function verifyReceipt(actor, text) {
  await actor.refreshChat();
  await actor.see('تمت القراءة');
  await actor.see(text);
  assert.ok(actor.chat.messages.some(m => m.mine && actor.sent.get(m.id) === m.box && m.seen === true));
}

if (process.env.GH_CONNECTIONS === '1') {
  hostedTest('empty member invitations, two-way receipts and a watched discussion', async (t, register) => {
    const a = await register('first');
    const b = await register('second', { person: a.board.me });
    assert.notEqual(a.board.me.id, b.board.me.id);
    await followLinked(b, a, false);
    await b.tap(/^رجوع$/);
    await b.home();
    await a.open({ person: b.board.me.id });
    await followLinked(a, b, true);
    t.diagnostic('Two people with no public posts connected through separate profile links.');

    await a.tap(/^رسالة$/);
    await send(a, privateText);
    await a.see('تم الإرسال');
    assert.equal(a.chat.messages.find(m => m.mine).seen, false);
    await b.refresh();
    await b.until(() => b.board.hasUnreadDirect === true, 'unread inbox flag');
    await b.tap(b.row(/^الرسائل/));
    const inbox = await b.see('رسائل جديدة');
    assert.ok(!inbox.includes(privateText));
    assert.ok(b.inbox.conversations.some(c => c.member === a.board.me.id && c.unread));
    await b.tap(b.row(new RegExp(a.board.me.name)));
    await b.see(privateText);
    await b.until(() => b.writes.includes('seen') && !b.board.hasUnreadDirect, 'first visible message acknowledged');
    await verifyReceipt(a, privateText);

    await send(b, answerText);
    await a.refreshChat();
    await a.see(answerText);
    await a.until(() => a.writes.includes('seen'), 'return message acknowledged');
    await verifyReceipt(b, answerText);
    await checkStorage([a, b]);
    t.diagnostic('Both messages were read. Neither text appeared in account storage or inbox previews.');

    // A same-origin reload must restore the session without a second login.
    await a.open();
    await a.home();
    const root = await a.publish(story, false);
    await b.open({ post: root.id });
    await b.see(story);
    await b.see('نسخ رابط النقاش');
    // The switch wraps the interactive button. Target the actual action.
    const watch = name => b.button(name);
    await b.tap(watch(/^تابع النقاش$/));
    await b.see('إلغاء متابعة النقاش');
    assert.deepEqual(b.board.watched, [root.id]);
    await b.open({ post: root.id });
    await b.see('إلغاء متابعة النقاش');
    await b.tap(watch(/^إلغاء متابعة النقاش$/));
    await b.see('تابع النقاش');
    assert.deepEqual(b.board.watched, []);
    assert.equal(b.writes.filter(op => op === 'watch').length, 2);
    t.diagnostic('The linked discussion retained its watch across reload and could be unfollowed.');

    await a.recover();
    await a.tap(a.row(/^الرسائل/));
    await a.tap(a.row(new RegExp(b.board.me.name)));
    await a.see(privateText);
    await a.see(answerText);
    assert.equal(a.chat.messages.length, 2);
    assert.ok(a.chat.messages.some(m => m.mine && a.sent.get(m.id) === m.box));
    assert.ok(a.chat.messages.some(m => !m.mine && b.sent.get(m.id) === m.box));
    await checkStorage([a, b]);
    t.diagnostic('A signed-out account reset its password, received a fresh code and decrypted both original messages.');
  });
}

if (process.env.GH_LIVE_PREVIEW === '1') {
  hostedTest('a guest joins through an invitation, signs out and returns to the same account', async (t, register) => {
    const inviter = await register('host');
    const person = inviter.board.me;
    const visitor = await register('visitor', { person, guest: true });
    const memberId = visitor.board.me.id;
    assert.notEqual(memberId, person.id);
    await visitor.met(person);
    await visitor.tap(/^رجوع$/);
    await visitor.signOut();
    await visitor.see('إنشاء حساب جديد');
    await visitor.until(() => visitor.accounts.includes('logout'), 'sign-out confirmation');
    await visitor.checkSession(false);
    await visitor.open({ person: person.id });
    await visitor.see('إنشاء حساب جديد');
    await visitor.login();
    await visitor.met(person);
    assert.equal(visitor.board.me.id, memberId);
    assert.deepEqual(visitor.board.posts, []);
    assert.deepEqual(visitor.writes, ['join']);
    assert.deepEqual(visitor.accounts, ['register', 'logout', 'login']);
    await visitor.checkSession(true);
    t.diagnostic('The same invitation resolved before and after login, with no duplicate membership.');
  });
}

hostedTest('94 | Persistent navigation, filtered collections, reload and individual activity', async (t,register)=>{
  const a=await register('first'), b=await register('second');
  await a.page.bringToFront();
  const root=await a.publish(story,false);
  await b.refresh();
  await b.see(story);
  await b.tap(/^حفظ$/);
  await b.see('إزالة من المحفوظات');
  const answer=await b.publish(reply,true);
  await b.page.setViewportSize({width:390,height:844});
  await b.until(() => b.page.getByRole('button', { name: /^شخصيتي$/ }).count(), 'compact navigation');
  await b.tap(b.row(new RegExp('^'+a.board.me.name)));
  await b.see('بينكم');
  await b.tap(/^احفظ الشخصية$/);
  await b.see('في قائمتي الخاصة');
  await b.tap(/^الرسائل$/);
  await b.see('محادثاتك');
  await b.tap(/^اكتشف$/);
  await b.see('غريب النهارده');
  await b.tap(/^مجتمعات$/);
  await b.see('أصحابي ومجموعاتي');
  await b.tap(/^مواقف$/);
  await b.see('لو كنت مكاني');
  await b.tap(/^الرئيسية$/);
  await b.tap(/^لو كنت مكاني$/);
  await b.tap(/^احفظ الموقف$/);
  await b.until(()=>b.board.safety67.places94.length===1,'saving a question');
  await b.tap(/^الرئيسية$/);
  await b.tap(/^المحفوظات$/);
  await b.see(story);
  await b.tap(/^شخصيات$/);
  await b.see(a.board.me.name);
  await b.tap(/^مواقف$/);
  await b.see('لو كنت مكاني');
  assert.deepEqual(b.board.following,[]);
  await a.refresh();
  await a.see(reply);
  assert.deepEqual(a.board.safety67.places94,[]);
  await a.tap(/^النشاط$/);
  await a.tap(a.row(/ردّ على موقفك/));
  await a.see('المنشور الأصلي');
  await a.until(()=>a.board.safety67.read94.length===1,'acknowledging only one reply');
  assert.equal(new URL(a.page.url()).searchParams.get('post'),answer.id);
  await a.page.reload({waitUntil:'domcontentloaded'});
  await a.page.waitForSelector('flutter-view',{state:'attached'});
  const sem=a.page.locator('flt-semantics-placeholder');
  if (await sem.count()) await a.tap(sem);
  await a.see('المنشور الأصلي');
  await a.see(reply);
  await a.tap(/^رجوع$/);
  await a.home();
  assert(!new URL(a.page.url()).searchParams.has('post'));
  assert.equal(root.id,answer.parent_id);
});

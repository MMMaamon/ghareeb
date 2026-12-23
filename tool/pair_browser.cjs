// Run against the extracted Ghareeb-Local directory. See pair_browser.md.
'use strict';
const assert = require('node:assert/strict');
const path = require('node:path');
const { spawn } = require('node:child_process');
const { createInterface } = require('node:readline');
const { chromium } = require('playwright');

const origin = 'http://192.168.1.123:56332';
const entry = origin + '/?pair=1&guest=1';

function roomBridge(directory) {
  const child = spawn(process.env.PYTHON || 'python3',
    ['-B', path.join(__dirname, 'pair_browser.py'), directory],
    { stdio: ['pipe', 'pipe', 'inherit'] });
  const pending = [];
  let stopped = false;
  function stop() {
    stopped = true;
    for (const waiter of pending.splice(0)) waiter.reject(new Error('Bridge stopped'));
  }
  child.on('exit', stop);
  child.on('error', stop);
  child.stdin.on('error', stop);
  const lines = createInterface({ input: child.stdout });
  lines.on('line', line => {
    const waiter = pending.shift();
    if (waiter) waiter.resolve(JSON.parse(line));
  });
  return {
    send(event) {
      return new Promise((resolve, reject) => {
        if (stopped) return reject(new Error('Bridge stopped'));
        pending.push({ resolve, reject });
        child.stdin.write(JSON.stringify(event) + '\n');
      });
    },
    close() { child.stdin.end(); }
  };
}

async function client(browser, bridge, viewport, audit) {
  const context = await browser.newContext({
    viewport, locale: 'ar-EG', offline: true, serviceWorkers: 'block'
  });
  await context.routeWebSocket(/.*/, socket => {
    audit.errors.push('unexpected WebSocket');
    socket.close();
  });
  await context.route('**/*', async route => {
    const req = route.request();
    const url = new URL(req.url());
    try {
      if (url.origin !== origin) throw new Error('unexpected origin');
      const body = req.postData() || '';
      const method = req.method();
      const response = await bridge.send({
        method, path: url.pathname + url.search, headers: req.headers(), body
      });
      if (method === 'POST') {
        const op = JSON.parse(body).op;
        audit.operations.push(op);
      }
      if (![200, 302].includes(response.status)) {
        audit.errors.push('HTTP ' + response.status);
      }
      const {status, headers} = response;
      await route.fulfill({ status, headers, body: Buffer.from(response.body, 'base64') });
    } catch {
      audit.errors.push('request rejected');
      await route.abort().catch(() => {});
    }
  });
  const page = await context.newPage();
  page.setDefaultTimeout(9000);
  page.on('pageerror', () => audit.errors.push('runtime error'));
  page.on('console', msg => {
    if (msg.type() === 'error') audit.errors.push('console error');
  });
  const role = (role, name) => page.getByRole(role, { name }).first();
  const button = name => role('button', name);
  const wait = locator => locator.waitFor({ state: 'attached' });
  const click = async locator => {
    await wait(locator);
    await locator.evaluate(element => element.click());
    await page.evaluate(() => new Promise(done =>
      requestAnimationFrame(() => requestAnimationFrame(() => done()))));
  };
  const snapshot = () => page.locator('body').ariaSnapshot();
  // Follow the launcher's actual redirect ourselves. In offline mode an
  // automatic redirect can bypass Playwright's request interception.
  const redirect = await bridge.send({ method: 'GET', path: '/', headers: {}, body: '' });
  assert.equal(redirect.status, 302);
  const canonical = new URL(redirect.headers.Location, origin).href;
  assert.equal(canonical, entry);
  await page.goto(canonical, { timeout: 30000 });
  await page.waitForSelector('#opening', { state: 'detached', timeout: 30000 });
  await wait(page.locator('flutter-view'));
  const placeholder = page.locator('flt-semantics-placeholder');
  if (await placeholder.count()) await click(placeholder);
  await wait(button(/انضم لجولة مباشرة/));
  assert.equal(page.url(), entry);
  assert.equal(await page.evaluate(() => navigator.onLine), false);
  assert.ok((await snapshot()).includes('جلسة ضيف'));
  return { page, button, role, click, tap: name => click(button(name)), snapshot, wait };
}

async function play(host, guest, bridge, audit) {
  console.log('Two isolated offline guests loaded.');
  await host.tap(/جولة سريعة/);
  await host.tap(/الخروجة/);
  await host.tap(/أسأله إيه يناسبه/);
  assert.equal(await host.button(/ثبّت اختياري/).isDisabled(), true);
  await host.click(host.role('checkbox', /عمري/));
  await host.tap(/ثبّت اختياري/);
  await host.tap(/العب مباشر/);
  await host.wait(host.button(/ابدأ الجولة/));
  assert.equal(await host.button(/ابدأ الجولة/).isDisabled(), true);
  assert.equal(audit.operations.length, 0);
  await host.click(host.role('checkbox', /عمري/));
  await host.tap(/ابدأ الجولة/);
  await host.wait(host.button(/افتح على الموبايل/));
  const match = (await host.snapshot()).match(/(?:\d ){5}\d/);
  assert.ok(match, 'Host PIN not visible');
  const pin = match[0].replaceAll(' ', '');
  await host.tap(/افتح على الموبايل/);
  const qr = host.role('img', /كود لفتح/);
  await host.wait(qr);
  assert.ok((await host.snapshot()).includes(origin + '/'));
  if (process.env.PAIR_CHECK_QR === '1') {
    const box = await qr.boundingBox();
    assert.ok(box);
    const png = await host.page.screenshot({ clip: box });
    assert.ok(await bridge.send({ png: png.toString('base64') }), 'QR symbol mismatch');
    console.log('Rendered QR matches the root address, including the quiet zone.');
  }
  console.log('Host displayed the address and a separate PIN.');
  await guest.tap(/انضم لجولة مباشرة/);
  await guest.click(guest.role('textbox', /رمز الجولة/));
  await guest.page.waitForFunction(() => document.activeElement?.tagName === 'INPUT');
  await guest.page.keyboard.insertText(pin.replace(/[0-9]/g, digit => '٠١٢٣٤٥٦٧٨٩'[digit]));
  assert.equal(await guest.button(/انضم للجولة/).isDisabled(), true);
  await guest.click(guest.role('checkbox', /عمري/));
  await guest.tap(/انضم للجولة/);
  await guest.wait(guest.button(/أقترح مكان تاني/));
  assert.equal(await guest.button(/ابعت التخمين/).isDisabled(), true);
  await guest.tap(/أقترح مكان تاني/);
  await guest.tap(/ابعت التخمين/);
  await guest.wait(guest.role('heading', /التخمين وصل/));
  await host.wait(host.button(/شارك النتيجة/));
  assert.equal(await host.button(/افتح على الموبايل/).count(), 0);
  assert.equal(await host.button(/شارك النتيجة/).isDisabled(), true);
  assert.ok(!(await guest.snapshot()).includes('أسأله إيه يناسبه'));
  assert.ok(!audit.operations.includes('reveal'));
  await host.click(host.role('checkbox', /موافق أشارك/));
  await host.tap(/شارك النتيجة/);
  await host.wait(host.page.getByText(/النتيجة وصلت لجهاز صاحبك/).first());
  assert.ok((await guest.snapshot()).includes('أسأله إيه يناسبه'));
  assert.ok((await guest.snapshot()).includes('أقترح مكان تاني'));
  assert.deepEqual(audit.operations.filter(op => op !== 'poll'), [
    'create', 'join', 'guess', 'reveal', 'ack'
  ]);
  console.log('Guest saw the answer after disclosure. Host saw delivery.');
  await guest.tap(/إنهاء الجولة/);
  await guest.wait(guest.button(/انضم لجولة مباشرة/));
  await host.tap(/إنهاء الجولة/);
  await host.wait(host.button(/العب مباشر/));
  for (const {page} of [host, guest]) {
    assert.equal(page.url(), entry);
    assert.equal(await page.evaluate(() => localStorage.length + sessionStorage.length), 0);
  }
  assert.deepEqual(audit.operations.filter(op => op !== 'poll'), [
    'create', 'join', 'guess', 'reveal', 'ack', 'close', 'close'
  ]);
  assert.deepEqual(audit.errors, []);
  console.log('PASS: two guests closed. No stored state or browser errors.');
}

(async () => {
  assert.ok(process.argv[2], 'Provide the extracted Ghareeb-Local directory.');
  const bridge = roomBridge(process.argv[2]);
  const audit = { errors: [], operations: [] };
  let browser;
  try {
    browser = await chromium.launch({
      headless: true, executablePath: process.env.CHROMIUM_BINARY,
      args: ['--disable-background-networking', '--host-resolver-rules=MAP * ~NOTFOUND']
    });
    const host = await client(browser, bridge, { width: 1280, height: 1130 }, audit);
    const guest = await client(browser, bridge, { width: 390, height: 844 }, audit);
    await play(host, guest, bridge, audit);
  } catch (error) {
    console.error('Pair test failed.', audit);
    throw error;
  } finally {
    if (browser) await browser.close();
    bridge.close();
  }
})().catch(error => { console.error(error.message.split('\n')[0].slice(0, 160)); process.exitCode = 1; });

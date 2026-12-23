// Run with node --test tool/test_startup.cjs. No DOM, storage or network needed.
const test = require('node:test');
const assert = require('node:assert/strict');
const vm = require('node:vm');
const path = require('node:path');
const fs = require('node:fs');

const web = name => fs.readFileSync(path.join(__dirname, '../web', name), 'utf8');
const startup = web('index.html').split('<script id="startup">')[1].split('</script>')[0];
const bootstrap = web('flutter_bootstrap.js').replace(/\{\{flutter_\w+\}\}/g, '');

async function load({url = 'https://example.test/app/', navigator = {}, gl = true,
                     discarded = false, failure} = {}) {
  const events = new Map();
  const status = {};
  const logo = {};
  const elements = {
    opening: {
      classList: {add() {}}, isConnected: true,
      querySelector: tag => ({p: status, img: logo})[tag],
      remove() { this.isConnected = false; }
    },
    recovery: {hidden: true}, lite: {}, retry: {}
  };
  const state = {events, ...elements, status, logo};
  const page = {
    URL, navigator, location: { ...new URL(url), href: url, protocol: new URL(url).protocol,
      reload() { state.retryClicked = true; } },
    get localStorage() { throw Error('No storage'); },
    get sessionStorage() { throw Error('No storage'); },
    document: {
      wasDiscarded: discarded,
      getElementById: id => elements[id],
      createElement: () => ({getContext(type) {
        assert.equal(type, 'webgl2');
        state.probed = true;
        if (gl === 'blocked') throw Error('No contexts');
        return gl && {getExtension: () => ({loseContext() { state.released = true; }})};
      }})
    },
    setTimeout(fn) { state.timeout = fn; },
    clearTimeout() { delete state.timeout; },
    addEventListener(name, fn) { events.set(name, fn); },
    removeEventListener(name, fn) { assert.equal(events.get(name), fn); events.delete(name); },
    _flutter: {loader: {async load({config, onEntrypointLoaded}) {
      if (failure === 'loader') throw Error('loader failed');
      await onEntrypointLoaded({async initializeEngine(actual) {
        state.config = actual;
        state.matches = actual === config;
        if (failure === 'engine') throw Error('engine failed');
        return {async runApp() {
          if (failure === 'app') throw Error('app failed');
          state.started = true;
        }};
      }});
    }}}
  };
  page.window = page;
  vm.runInNewContext(startup + '\n' + bootstrap, page);
  await new Promise(resolve => setImmediate(resolve));
  state.title = page.document.title;
  return state;
}

test('startup uses supported device languages in order and falls back to Arabic', async () => {
  for (const [navigator, lang] of [
    [{languages: ['it-IT', 'FR-ca', 'en-US'], language: 'en-US'}, 'fr'],
    [{languages: ['ar-EG', 'en-US']}, 'ar'],
    [{language: 'zh-Hans-CN'}, 'zh'],
    [{languages: [], language: 'ko-KR'}, 'ko'],
    [{languages: ['constructor', 'pt-BR']}, 'ar'],
    [{}, 'ar']
  ]) {
    const page = await load({navigator});
    assert.equal(page.opening.lang, lang);
    assert.equal(page.opening.dir, lang === 'ar' ? 'rtl' : 'ltr');
    assert.equal(page.title, lang === 'ar' ? 'غريب' : 'Ghareeb');
    assert.equal(page.logo.alt, page.title);
  }
});

test('all nine languages have local loading, slow, retry and error messages', async () => {
  const retries = {
    ar: 'إعادة المحاولة', en: 'Try again', fr: 'Réessayer', tr: 'Tekrar dene',
    de: 'Erneut versuchen', es: 'Intentar de nuevo', ru: 'Попробовать снова',
    zh: '重试', ko: '다시 시도'
  };
  const seen = new Set();
  for (const [lang, retry] of Object.entries(retries)) {
    const navigator = {languages: [lang]};
    const page = await load({navigator});
    const lite = await load({navigator, gl: false});
    const local = await load({navigator, url: 'file:///tmp/Ghareeb.html', failure: 'loader'});
    const normal = page.status.textContent;
    page.timeout();
    const slow = page.status.textContent;
    page.events.get('unhandledrejection')();
    assert.equal(page.retry.textContent, retry);
    assert.equal(local.retry.textContent, retry);
    assert.match(local.status.textContent, /Chrome.*Edge/);
    for (const text of [normal, lite.status.textContent, slow, page.status.textContent,
                        page.lite.textContent, local.status.textContent]) {
      assert.ok(text && !seen.has(text), lang + ' missing or repeated message: ' + text);
      seen.add(text);
      assert.equal(/\p{Script=Arabic}/u.test(text), lang === 'ar', text);
    }
  }
});

test('normal launch keeps default renderer, local assets and splash until first frame', async () => {
  const page = await load();
  assert.ok(page.started && page.matches && page.released);
  assert.equal(page.config.canvasKitForceCpuOnly, undefined);
  assert.equal(page.config.canvasKitBaseUrl, 'canvaskit/');
  assert.equal(page.config.fontFallbackBaseUrl, 'assets/fallback/');
  assert.ok(page.opening.isConnected && page.recovery.hidden);
  page.events.get('flutter-first-frame')();
  assert.ok(!page.opening.isConnected && !page.timeout);
  assert.ok(!page.events.has('error') && !page.events.has('unhandledrejection'));
});

test('lite works manually, on constrained or discarded tabs and without WebGL2', async () => {
  for (const opts of [{url:'file:///tmp/Ghareeb.html?trial=1&lite=1'}, {discarded:true},
    {navigator:{deviceMemory:2}}, {navigator:{hardwareConcurrency:1}},
    {gl:false}, {gl:'blocked'}]) {
    const page = await load(opts);
    assert.ok(page.started && page.config.canvasKitForceCpuOnly && page.lite.hidden);
    if (!('gl' in opts)) assert.ok(!page.probed);
  }
});

test('slow recovery keeps only trial and lite, retry reloads, eventual frame still wins', async () => {
  for (const root of ['file:///tmp/Ghareeb.html', 'https://example.test/demo/']) {
    const page = await load({url: root + '?code=private&trial=1#private'});
    page.timeout();
    assert.equal(page.recovery.hidden, false);
    assert.equal(page.lite.href, root + '?trial=1&lite=1');
    page.retry.onclick();
    assert.ok(page.retryClicked);
    page.events.get('flutter-first-frame')();
    assert.ok(!page.opening.isConnected);
  }
});

test('early failures surface recovery and cancel the slow warning', async () => {
  for (const failure of ['loader','engine','app','script','rejection']) {
    const page = await load({failure});
    if (failure === 'script') page.events.get('error')({target:{tagName:'SCRIPT'}});
    if (failure === 'rejection') page.events.get('unhandledrejection')();
    assert.equal(page.lite.href, 'https://example.test/app/?lite=1');
    assert.ok(!page.recovery.hidden && !page.timeout && page.opening.isConnected);
  }
});

test('lighter retry preserves guest boundaries, strips other parameters and fragment', async () => {
  for (const root of ['https://example.test/p/','file:///p/Ghareeb-Guest.html']) {
    const page = await load({url:root+'?trial=1&guest=1&guest=0&extra=remove#fragment'});
    assert.equal(page.lite.href,root+'?guest=1&lite=1');
  }
});

test('lighter retry keeps the active local mode and only recognized pair flags', async () => {
  for (const root of ['https://example.test/app/', 'file:///tmp/Ghareeb.html']) {
    for (const [query, expected] of [
      ['demo=1', 'demo=1&lite=1'],
      ['demo=1&pair=1', 'demo=1&pair=1&lite=1'],
      ['guest=1&pair=1', 'guest=1&pair=1&lite=1'],
      ['pair=1&guest=1&trial=1&demo=1', 'guest=1&pair=1&lite=1'],
      ['pair=1', 'pair=1&lite=1'],
      ['trial=1&demo=1&pair=1', 'trial=1&lite=1'],
      ['demo=1&demo=1&pair=0', 'demo=1&lite=1'],
      ['demo=1%26code%3Dsecret&pair=true&guest=0&trial=11', 'lite=1']
    ]) {
      const page = await load({url: root + '?' + query + '&code=secret&post=private#private'});
      page.timeout();
      assert.equal(page.lite.href, root + '?' + expected);
    }
  }
});

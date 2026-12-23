// Run with node --test tool/edge_language_test.cjs from the Flutter project.
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');

const source = readFileSync(join(__dirname, '..', 'edge', 'index.js'));
const worker = import('data:text/javascript;base64,' + source.toString('base64'))
  .then(module => module.default);
const endpoint = 'https://example.test/api/display-language';

function edgeRequest(country, { method = 'GET', url = endpoint, headers } = {}) {
  const request = new Request(url, { method, headers });
  if (country !== undefined) {
    Object.defineProperty(request, 'cf', { value: { country } });
  }
  return request;
}

async function checkApi(request, status, body) {
  const response = await (await worker).fetch(request, {});
  assert.equal(response.status, status, request.cf?.country);
  assert.equal(response.headers.get('cache-control'), 'private, no-store');
  assert.equal(response.headers.has('set-cookie'), false);
  assert.equal(await response.text(), body);
  if (status === 200) {
    assert.equal(response.headers.get('content-type'), 'text/plain; charset=utf-8');
  }
  if (status !== 200 || request.method === 'HEAD') assert.equal(response.body, null);
  return response;
}

test('country defaults cover all nine app languages', async () => {
  const matrix = {
    ar: 'EG SA AE IQ JO KW LY SY OM PS QA LB BH SD YE MA TN DZ MR',
    en: 'US GB AU NZ CA IE ZA IN SG',
    fr: 'FR SN CI CM BE LU',
    tr: 'TR tr',
    es: 'ES MX AR CL CO PE PR',
    de: 'DE AT CH LI',
    ru: 'RU BY KZ KG',
    zh: 'CN HK TW MO',
    ko: 'KR KP',
  };
  for (const [language, countries] of Object.entries(matrix)) {
    for (const country of countries.split(' ')) {
      await checkApi(edgeRequest(country), 200, language);
    }
  }
});

test('device fallback when edge country is absent, unknown or unsupported', async () => {
  const headers = { 'X-Country': 'EG', 'Accept-Language': 'fr-CA, en' };
  for (const country of [undefined, null, '', 'XX', 'T1', 'ZZ', 'JP', 'BR', 'USA', 7]) {
    await checkApi(edgeRequest(country, { headers }), 204, '');
  }
});

test('dispatch proxies can forward CF-IPCountry without a cf object', async () => {
  for (const [region, code] of Object.entries({
    EG:'ar', FR:'fr', GB:'en', TR:'tr', MX:'es', RU:'ru', AT:'de', CN:'zh', KR:'ko',
  })) {
    const headers = { 'cf-ipcountry': region, 'accept-language': 'en-US' };
    await checkApi(edgeRequest(undefined, {headers}), 200, code);
  }
  for (const region of ['XX', 'T1', 'ZZ', 'EG, FR', 'JP', '192.0.2.9']) {
    await checkApi(edgeRequest(undefined, {headers:{'CF-IPCountry': region}}), 204, '');
  }
});

test('multilingual regions use only eligible preferences and honor weights', async () => {
  const cases = [
    ['CA', 'fr-CA, en-US;q=0.8', 'fr'],
    ['CA', 'en;q=0.3, FR-ca ; q=0.9', 'fr'],
    ['CA', 'fr;q=0.5, en;q=0.5', 'fr'],
    ['CA', 'fr;q=0, en;q=0.1', 'en'],
    ['CA', 'fr;q=1.2,fr;q=oops,en;q=0.4', 'en'],
    ['CA', 'ko,ru,*', 'en'],
    ['CH', 'it, fr-CH;q=0.7, de;q=0.1', 'fr'],
    ['SG', 'zh-Hans-SG, en;q=0.9', 'zh'],
    ['HK', 'en-GB', 'en'],
    ['BE', 'de-BE', 'de'],
    ['MA', 'fr-MA', 'fr'],
    ['EG', 'ru, ko-KR', 'ar'],
  ];
  for (const [country, preferences, expected] of cases) {
    const headers = { 'Accept-Language': preferences };
    await checkApi(edgeRequest(country, { headers }), 200, expected);
  }
});

test('untrusted country hints and IP headers are ignored and never echoed', async () => {
  const ip = '192.0.2.9';
  const request = edgeRequest('CA', {
    url: endpoint + '?country=RU&language=ru&ip=' + ip,
    headers: {
      'CF-IPCountry': 'RU',
      'CF-Connecting-IP': ip,
      'X-Forwarded-For': ip,
      'X-Real-IP': ip,
      'X-Country': 'RU',
      'Accept-Language': 'fr-CA',
    },
  });
  // Fail even if a prohibited header or metadata field is read but not returned.
  const guarded = {
    url: request.url,
    method: request.method,
    cf: new Proxy(request.cf, {
      get(target, key) {
        assert.equal(key, 'country');
        return target[key];
      },
    }),
    headers: {
      get(key) {
        assert.equal(key.toLowerCase(), 'accept-language');
        return request.headers.get(key);
      },
    },
  };
  const response = await checkApi(guarded, 200, 'fr');
  assert.deepEqual([...response.headers.keys()].sort(), ['cache-control', 'content-type']);
  for (const value of response.headers.values()) assert.ok(!value.includes(ip));
});

test('HEAD matches GET status and headers without sending a body', async () => {
  const get = await checkApi(edgeRequest('KR'), 200, 'ko');
  const head = await checkApi(edgeRequest('KR', { method: 'HEAD' }), 200, '');
  assert.deepEqual([...head.headers], [...get.headers]);
  await checkApi(edgeRequest('XX', { method: 'HEAD' }), 204, '');
});

test('unsupported methods return 405 and advertise GET and HEAD', async () => {
  for (const method of ['POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS']) {
    const response = await checkApi(edgeRequest('EG', { method }), 405, '');
    assert.equal(response.headers.get('allow'), 'GET, HEAD');
  }
});

test('ordinary assets and other routes pass through unchanged', async () => {
  for (const path of ['/profile', '/api/display-language/', '/assets/branding/ghareeb.png', '/ghareeb-032/not-assets/a.ttf', '/ghareeb-032/assets/../api/display-language', '/ghareeb-032/assets/%2e%2e%2fsecret']) {
    const request = new Request('https://example.test' + path);
    const asset = new Response('asset', { headers: { 'Cache-Control': 'public' } });
    const env = { ASSETS: { fetch(incoming) {
      assert.strictEqual(incoming, request);
      return asset;
    } } };
    assert.strictEqual(await (await worker).fetch(request, env), asset);
  }
});

test('the HTML and program refresh on every release, preserving headers and status', async () => {
  const app = await worker;
  for (const path of ['/', '/index.html', '/flutter_bootstrap.js?v=32', '/main.dart.js?v=1', '/version.json', '/flutter.js']) {
    for (const method of ['GET', 'HEAD']) {
      const request = new Request('https://example.test' + path, {method});
      const response = await app.fetch(request, {ASSETS: {fetch(incoming) {
        assert.strictEqual(incoming, request);
        return new Response(method === 'HEAD' ? null : 'app', {
          headers: {'cache-control': 'public', 'content-type': 'text/plain', 'etag': '"fresh"'}
        });
      }}});
      assert.equal(response.status, 200);
      // Always checked with the host, but an unchanged file is not sent again.
      assert.equal(response.headers.get('cache-control'), 'private, no-cache');
      const page = /^\/(?:index\.html)?$/.test(path);
      assert.equal(/frame-ancestors 'self'/.test(response.headers.get('content-security-policy')), page);
      assert.equal(response.headers.get('x-content-type-options'), page ? 'nosniff' : null);
      assert.equal(response.headers.get('etag'), '"fresh"');
      assert.equal(response.headers.get('content-type'), 'text/plain');
      assert.equal(await response.text(), method === 'HEAD' ? '' : 'app');
    }
  }
});

test('cached loaders receive local fonts, icons and translations without redirects', async () => {
  const app = await worker;
  for (const release of ['031', '032', '033', '1000']) {
    for (const path of [
      'assets/fonts/NotoSansArabic-Regular.ttf', 'assets/fonts/NotoSansArabic-Bold.ttf',
      'fonts/MaterialIcons-Regular.otf', 'assets/l10n/fr.json',
      'assets/translation/phrases.json', 'FontManifest.json', 'branding/ghareeb.png'
    ]) {
      for (const method of ['GET', 'HEAD']) {
        const url = 'https://example.test/ghareeb-' + release + '/assets/' + path + '?v=1';
        const request = new Request(url, {method, headers: {accept: '*/*'}});
        const response = await app.fetch(request, {ASSETS: {fetch(incoming) {
          assert.equal(incoming.url, 'https://example.test/assets/' + path + '?v=1');
          assert.equal(incoming.method, method);
          assert.equal(incoming.headers.get('accept'), '*/*');
          return new Response(method === 'HEAD' ? null : 'local resource');
        }}});
        assert.equal(response.status, 200);
        assert.equal(await response.text(), method === 'HEAD' ? '' : 'local resource');
      }
    }
  }
});

test('non-read methods never change asset URLs', async () => {
  const request = new Request('https://example.test/ghareeb-032/assets/FontManifest.json', {method: 'POST'});
  const response = await (await worker).fetch(request, {ASSETS: {fetch(incoming) {
    assert.strictEqual(incoming, request);
    return new Response(null, {status: 405});
  }}});
  assert.equal(response.status, 405);
});

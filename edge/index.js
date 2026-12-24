// Country defaults for the languages bundled in the app. Unlisted regions
// leave the choice to the device. Put the default first in a shared region.
const regions = [
  ['ar', 'AE BH EG IQ JO KW LB LY OM PS QA SA SD SY YE'],
  ['en', 'AG AI AS AU BB BM BS BW BZ CK DM FJ FK FM GB GD GG GH GI GM GU GY IE IM IN IO JE JM KE KI KN KY LC LR LS MH MP MS MT MW NA NF NG NR NU NZ PG PH PK PN PW SB SH SL SS SZ TC TK TO TT TV TZ UG US VC VG VI VU WS ZA ZM ZW'],
  ['fr', 'BF BJ BL CD CF CG CI FR GA GF GN GP HT MC MF ML MQ NC NE PF PM RE SN TF TG WF YT'],
  ['tr', 'TR'],
  ['es', 'AR BO CL CO CR CU DO EC ES GQ GT HN MX NI PA PE PY SV UY VE'],
  ['de', 'AT DE LI'],
  ['ru', 'BY KG KZ RU'],
  ['zh', 'CN MO TW'],
  ['ko', 'KP KR'],

  // Additional supported languages here are regional UI choices.
  ['en fr', 'CA'],
  ['fr en', 'BI CM MG MU RW SC'],
  ['ar fr', 'DJ DZ KM MA MR TD TN'],
  ['ar en', 'SO'],
  ['en ar', 'IL'],
  ['en zh', 'SG'],
  ['zh en', 'HK'],
  ['fr de', 'BE LU'],
  ['de fr', 'CH'],
  ['es en', 'PR'],
];

const optionsByCountry = new Map();
for (const [languages, countries] of regions) {
  const options = languages.split(' ');
  for (const country of countries.split(' ')) {
    optionsByCountry.set(country, options);
  }
}

// Accept-Language may break ties within a known region, never identify it.
// Ignore wildcards and malformed weights. Earlier entries win equal weights.
function selectLanguage(options, preferences) {
  let best = options[0];
  let weight = 0;
  for (const entry of preferences.split(',')) {
    const match = /^([a-z]{2})(?:-[a-z0-9]{1,8})*(?:\s*;\s*q\s*=\s*(0(?:\.\d{0,3})?|1(?:\.0{0,3})?))?$/i.exec(entry.trim());
    if (!match) continue;
    const language = match[1].toLowerCase();
    const quality = Number(match[2] ?? 1);
    if (quality > weight && options.includes(language)) {
      best = language;
      weight = quality;
    }
  }
  return best;
}

// Flutter's loader can survive an update in an open tab or a browser cache.
// Each release includes the same assets at both the versioned and plain path.
// Resolve old asset URLs inside the public bundle without a client redirect.
const assetPath = /^\/ghareeb-[0-9]{3,8}(\/assets\/[a-zA-Z0-9_.\/-]+)$/;
const entryPoints = new Set([
  '/', '/index.html', '/flutter_bootstrap.js', '/main.dart.js',
  '/version.json', '/flutter.js', '/gh-vault-49.js', '/gh-keep-80.js', '/gh-push-73.js', '/gh-worker-73.js', '/manifest.json',
]);

// Applied to the page itself. Nothing here restricts scripts or fonts, so a
// host may still add its own. ChatGPT previews a site inside its own page.
const pageHeaders81 = {
  'Content-Security-Policy': "frame-ancestors 'self' https://chatgpt.com https://*.chatgpt.com https://*.openai.com; " +
    "object-src 'none'; base-uri 'self'; form-action 'self'",
  'Permissions-Policy': 'camera=(), microphone=(), geolocation=(), payment=(), usb=()',
  'Referrer-Policy': 'no-referrer',
  'Strict-Transport-Security': 'max-age=31536000',
  'X-Content-Type-Options': 'nosniff',
};

async function serveApp(request, assets, url) {
  const read = request.method === 'GET' || request.method === 'HEAD';
  if (!read) return assets.fetch(request);
  const path = assetPath.exec(url.pathname)?.[1];
  if (path) {
    url.pathname = path;
    return assets.fetch(new Request(url.toString(), request));
  }
  const response = await assets.fetch(request);
  if (!entryPoints.has(url.pathname)) return response;
  // Keep the shell and the compiled program in sync. Do not alter caching
  // of fonts, images or the renderer, which account for most of the bytes.
  // A browser asks every time, and an unchanged file answers in a few bytes.
  const result = new Response(response.body, response);
  result.headers.set('Cache-Control', 'private, no-cache');
  if(url.pathname==='/'||url.pathname==='/index.html'){
    for(const [name,value] of Object.entries(pageHeaders81))result.headers.set(name,value);
  }
  if(url.pathname==='/gh-worker-73.js'){
    result.headers.set('Service-Worker-Allowed','/');
    result.headers.set('Content-Type','application/javascript; charset=utf-8');
    result.headers.set('X-Content-Type-Options','nosniff');
  }
  return result;
}

export default {
  async fetch(request, env, execution) {
    const url = new URL(request.url);
    if (['/api/account','/api/community','/api/direct','/api/events','/api/push','/api/groups','/api/meet'].includes(url.pathname)) {
      return ghApi(request,env,url.pathname,execution);
    }
    if (/^\/q\//.test(url.pathname) && ['GET','HEAD'].includes(request.method)) return preview86(url);
    if (url.pathname !== '/api/display-language') {
      return serveApp(request, env.ASSETS, url);
    }

    const headers = { 'Cache-Control': 'private, no-store' };
    if (request.method !== 'GET' && request.method !== 'HEAD') {
      headers.Allow = 'GET, HEAD';
      return new Response(null, { status: 405, headers });
    }

    // A dispatch worker may forward Cloudflare's country header without
    // exposing the original request.cf object. This is a display hint only.
    // Never read the address itself or use this hint for authorization.
    const country = request.cf?.country || request.headers.get('CF-IPCountry');
    const options = typeof country === 'string'
      ? optionsByCountry.get(country.toUpperCase())
      : undefined;
    if (!options) return new Response(null, { status: 204, headers });

    const language = options.length === 1
      ? options[0]
      : selectLanguage(options, request.headers.get('Accept-Language') ?? '');
    headers['Content-Type'] = 'text/plain; charset=utf-8';
    return new Response(request.method === 'HEAD' ? null : language, { headers });
  },
};

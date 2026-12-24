// A shared question used to look like every other link. Chat apps read this
// small page and show the question itself. A person goes straight to the app.
// Only the questions written by the team have one: a member's own words are
// for members, so their links keep the general preview.
function preview86(url) {
  const id = /^\/q\/([a-z0-9]{2,20})\/?$/.exec(url.pathname)?.[1];
  const prompt = id && Object.hasOwn(questions86, id) ? questions86[id] : null;
  const next = prompt ? '/?scenario=' + id : '/';
  if (!prompt) return new Response(null, { status: 302, headers: { Location: next, 'Cache-Control': 'no-store' } });
  const text = prompt.replace(/[&<>"]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' })[c]);
  const title = 'لو كنت مكاني، كنت هتعمل إيه؟';
  return new Response(`<!doctype html>
<html lang="ar" dir="rtl"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>${title} · غريب</title>
<meta name="description" content="${text}">
<meta name="robots" content="noindex">
<meta property="og:type" content="website">
<meta property="og:locale" content="ar_EG">
<meta property="og:site_name" content="غريب">
<meta property="og:url" content="${url.origin}/q/${id}">
<meta property="og:title" content="${title}">
<meta property="og:description" content="${text}">
<meta property="og:image" content="${url.origin}/icons/Icon-512.png">
<meta property="og:image:alt" content="شعار غريب">
<meta name="twitter:card" content="summary">
<meta http-equiv="refresh" content="0;url=${next}">
<style>body{margin:0;min-height:100vh;display:grid;place-content:center;padding:24px;background:#1d075a;color:#fff;font:600 18px/1.8 system-ui,sans-serif;text-align:center}a{color:#ffd8aa}</style>
</head><body><p>${text}</p><a href="${next}">جاوب في غريب</a></body></html>`, { headers: {
    'Content-Type': 'text/html; charset=utf-8',
    'Cache-Control': 'public, max-age=3600',
    'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; img-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'",
    'Referrer-Policy': 'no-referrer',
    'X-Content-Type-Options': 'nosniff',
  } });
}

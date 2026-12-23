"""Build a self-contained RTL review page from Ghareeb's demo Flutter captures."""

import argparse
import base64
import hashlib
import json
from pathlib import Path
import struct
import zlib

SCREENS = {
    "welcome": "خلّي طبعك يبان",
    "quick": "جولة سريعة",
    "choice": "اختيار مؤقت",
    "home": "الرئيسية",
    "reading-home": "اختصار القراءة",
    "reading-sheet": "كمّل القراءة",
    "feed-jump": "أول الخلاصة",
    "feed-back": "الرجوع لمكانك",
    "inline": "الردود في الخلاصة",
    "inline-compose": "الردّ على تعليق من الخلاصة",
    "inline-sent": "ردّك والاقتباس",
    "inline-origin": "مكان التعليق الأصلي",
    "inline-older": "الردود الأقدم",
    "unread-preview": "الردود غير المقروءة في الخلاصة",
    "community": "صفحة المجتمع",
    "explore": "اكتشف",
    "questions": "أسئلة المجتمع",
    "finder": "تصفّح بالبحث",
    "search-author": "نتائج البحث عن شخصية",
    "reply": "ردّ سريع",
    "palette": "ألوان التطبيق",
    "highlight": "لمحات الأعضاء",
    "highlight-compose": "الردّ من اللمحة",
    "highlight-draft": "متابعة مسودة الردّ",
    "highlight-sent": "تأكيد إضافة الردّ",
    "highlight-seen": "اللمحات اللي فتحتها",
    "author": "مشاركات وردود",
    "author-topic": "مساهمات الكاتب في مجتمع",
    "thread": "النقاش والردود",
    "thread-find": "البحث داخل النقاش",
    "thread-matches": "الردود المطابقة",
    "thread-selected": "الردّ في سياقه",
    "thread-next": "النتيجة التالية",
    "thread-resume": "العودة لمكان القراءة",
    "thread-unread": "متابعة الردود الجديدة",
    "participants": "المشاركون في النقاش",
    "coffee-lobby": "قهوة غريب · اختيار الترابيزة",
    "coffee": "قهوة غريب",
    "coffee-reply": "قهوة غريب · كتابة ردّ",
    "coffee-sent": "قهوة غريب · الردّ في الجلسة",
    "coffee-index": "قعدتي · كل الأسئلة",
    "coffee-index-drafts": "قعدتي · مسوّداتي",
    "coffee-index-sent": "قعدتي · مشاركاتي",
    "coffee-switch": "قهوة غريب · تغيير الترابيزة",
    "scenario": "لو مكانك",
    "results": "وجهات النظر",
    "challenge": "تفتكر عارفني؟",
    "invite": "كود السؤال",
    "guess": "تخمين من جهاز تاني",
    "live": "الاقتران على شبكة خاصة",
    "conversation": "نكمّل كلام؟",
    "compose": "مشاركة جديدة",
    "preview": "معاينة البطاقة",
    "activity": "النشاط",
    "activity-unread": "النشاط غير المقروء",
    "saved": "المحفوظات",
    "collections": "شبكة المحفوظات",
    "saved-new": "الردود الجديدة في المحفوظات",
    "saved-undo": "التراجع عن إزالة الحفظ",
    "profile": "شخصيتي",
    "my-history": "مشاركاتي",
    "appreciated": "كلام أثّر فيّ",
    "pair": "بينّا إيه؟",
    "field": "سجل الميسّر",
    "cover": "تخصيص الغلاف",
    "notebook": "دفتري",
    "journal": "مواقفي",
}

# These keys match test/ui_review_test.dart. Never glob the build directory.
VIEWS = {
    "390-light": (390, 844, "هاتف", "فاتح", 100),
    "390-dark": (390, 844, "هاتف", "داكن", 100),
    "320-light": (320, 640, "هاتف صغير", "فاتح", 135),
    "1280-light": (1280, 900, "كمبيوتر", "فاتح", 100),
}
DEFAULT_FILE = "Ghareeb-UI-Review.html"
PNG = b"\x89PNG\r\n\x1a\n"
MAX_BYTES = 5 * 1024 * 1024


def valid_capture(data, dimensions):
    """Check dimensions, boundaries and chunk CRCs, leaving decoding to the browser."""
    if not data.startswith(PNG) or len(data) < 45:
        return False
    if data[8:16] != b"\0\0\0\rIHDR" or struct.unpack_from(">II", data, 16) != dimensions:
        return False
    offset = len(PNG)
    has_pixels = False
    while offset + 12 <= len(data):
        length, tag = struct.unpack_from(">I4s", data, offset)
        end = offset + length + 12
        if end > len(data):
            return False
        if tag not in (b"IHDR", b"sBIT", b"sRGB", b"IDAT", b"IEND"):
            # Demo PNGs do not contain text, private metadata, or animations.
            return False
        if tag == b"IHDR" and offset != len(PNG):
            return False
        checksum = struct.unpack_from(">I", data, end - 4)[0]
        if zlib.crc32(data[offset + 4:end - 4]) != checksum:
            return False
        if tag == b"IEND":
            return length == 0 and has_pixels and end == len(data)
        if tag == b"IDAT" and length:
            has_pixels = True
        offset = end
    return False


def read_captures(folder):
    if not folder.is_dir() or folder.is_symlink():
        raise ValueError("Expected a local directory of demo captures")
    captures = {}
    for screen in SCREENS:
        for view, (width, height, *_) in VIEWS.items():
            key = f"{screen}-{view}"
            path = folder / f"{key}.png"
            if path.is_symlink() or not path.is_file() or path.stat().st_size > MAX_BYTES:
                continue
            with path.open("rb") as image:
                data = image.read(MAX_BYTES + 1)
            if len(data) <= MAX_BYTES and valid_capture(data, (width, height)):
                captures[key] = base64.b64encode(data).decode("ascii")
    return captures


TEMPLATE = """<!doctype html>
<html lang="ar" dir="rtl">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; script-src 'sha256-@HASH@'; style-src 'unsafe-inline'; img-src data:; connect-src 'none'; base-uri 'none'; form-action 'none'">
<title>غريب | مراجعة الواجهة</title>
<style>
:root{font-family:system-ui,Tahoma,sans-serif;color:#251e42;--line:#e4e1ee;--ink:#352568;
--violet:#5535c8;--lilac:#f0ebff;--grey:#695f80;line-height:1.55;background:#f6f5fb}
*{box-sizing:border-box}
body,h1,h2,p{margin:0}
[hidden]{display:none!important}
button,select,a{color:inherit;font:inherit;cursor:pointer;min-height:44px;border:0;
border-radius:12px;background:transparent;text-decoration:none}
button:hover,a:hover{background:var(--lilac)}
:focus-visible{outline:3px solid #9b58ed;outline-offset:2px}
header{border-bottom:1px solid var(--line);background:white}
.head,.shell{width:min(96%,1460px);margin:auto}
.head,.tools,.line,.actions,.counts{display:flex;align-items:center;gap:12px;flex-wrap:wrap}
.head,.line,.tools{justify-content:space-between}
.head{padding:15px 0}
.brand{display:flex;align-items:center;gap:10px}
svg{width:44px;height:44px;border-radius:14px;flex:none}
.brand strong{font-size:1.55rem;color:#291850}
h1{font-size:1rem;font-weight:600;padding-inline-start:15px;margin-inline-start:5px;
border-inline-start:1px solid var(--line);color:var(--grey)}
.counts{font-size:.9rem;color:var(--grey)}
#coverage{font-weight:700;color:var(--ink)}
.shell{display:grid;grid-template-columns:minmax(230px,268px) minmax(0,1fr);
gap:24px;padding:22px 0 38px;align-items:start}
aside,main{min-width:0}
h2{font-size:1.06rem}
aside{display:grid;gap:14px}
section{padding:16px;background:white;border:1px solid var(--line);border-radius:21px}
nav{display:grid;gap:3px;margin-top:12px}
nav button{display:flex;align-items:center;gap:12px;padding:10px 12px;text-align:start}
.number{font-size:.85rem;color:var(--grey);min-width:18px}
.total{margin-inline-start:auto;color:var(--grey);font-size:.8rem}
button[aria-pressed=true]{background:var(--lilac);color:var(--violet);font-weight:700}
button[aria-pressed=true] span{color:inherit}
small,details p{font-size:.85rem;color:var(--grey)}
details{padding:14px 16px;border:1px solid var(--line);background:white;border-radius:18px}
summary{font-weight:700;cursor:pointer;padding:3px 0}
details label{display:flex;gap:9px;align-items:center;min-height:44px;cursor:pointer;font-size:.95rem}
input{accent-color:var(--violet);height:18px;width:18px;flex:none}
details p{margin-top:10px}
.compact{display:none}
.tools{padding:4px 0 13px}
#title{font-size:1.5rem;line-height:1.4}
#meta{font-size:.9rem;color:var(--grey);margin-top:3px}
.actions{gap:6px}
.actions button,.actions a{display:inline-flex;align-items:center;padding:8px 14px;
border:1px solid var(--line);background:white;font-size:.92rem;font-weight:600}
.actions button:hover,.actions a:hover{color:var(--violet);border-color:var(--violet)}
.actions button[aria-pressed=true]{background:var(--ink);color:white}
#views{display:flex;gap:5px;padding:5px;background:white;border-radius:17px;border:1px solid var(--line)}
#views button{flex:1;display:grid;justify-items:center;gap:2px;min-height:52px;padding:7px 3px;font-size:.93rem}
#views span{font-size:.8rem;color:var(--grey)}
#views button[aria-pressed=true]{background:var(--ink);color:white}
#views button[aria-pressed=true] span{color:#e6ddff}
#panes{display:grid;gap:14px;grid-template-columns:minmax(0,1fr);margin-top:14px}
#panes.pair{grid-template-columns:repeat(2,minmax(0,1fr))}
.pane{display:flex;flex-direction:column;min-width:0}
.paneHead{display:flex;align-items:center;justify-content:space-between;gap:8px;
font-weight:650;font-size:.91rem;padding-bottom:8px;color:var(--ink)}
.paneHead button{background:var(--lilac);color:var(--violet);padding:6px 12px;flex:none}
.paneHead button:hover{background:#dcd2ff}
.paneHead select{width:auto;max-width:75%;min-width:0}
#compare{color:var(--violet);background:var(--lilac);border-color:#d9ccfc}
#compare[aria-pressed=true]{color:white;background:var(--violet);border-color:var(--violet)}
.pair .stage.fit{display:grid;align-items:center;flex:1}
.stage{margin:0;overflow:auto;max-height:max(60vh,380px);border-radius:21px;
border:1px solid #e0ddee;background-color:#eceaf5;
background-image:radial-gradient(#d8d3e6 .75px,transparent .9px);
background-size:16px 16px;position:relative;overscroll-behavior:contain}
.stage.fit{max-height:none}
.stage img{display:block;max-width:none;margin:0 auto;box-shadow:0 12px 38px #2e155520;border-radius:12px}
.stage.fit img{width:auto;height:auto;max-height:max(420px,calc(100svh - 310px));max-width:100%}
.canvas{padding:16px;min-height:350px;display:grid;place-content:center;width:max-content;min-width:100%}
.stage.fit .canvas{width:100%;grid-template-columns:minmax(0,1fr)}
.stage p{max-width:32ch;margin:auto;text-align:center;padding:16px;color:var(--ink)}
.line{margin-top:12px;color:var(--grey)}
.line button{padding:7px 14px;font-weight:650;color:var(--ink)}
.line button:disabled{opacity:.4;cursor:default}
.line span{font-size:.9rem;text-align:center}
#reviewed{color:#216149}
select{border:1px solid var(--line);padding:8px;background:white;width:100%;font-weight:600}
noscript{display:block;margin:2rem}
@media(max-width:900px){
  .head,.shell{width:92%}
  .shell{display:flex;flex-direction:column;gap:14px;padding:14px 0 28px}
  .compact{display:grid;grid-template-columns:1fr 1fr;gap:10px;width:100%}
  .compact label{display:grid;gap:6px;font-size:.9rem;min-width:0;color:var(--grey)}
  .compact select{color:var(--ink)}
  aside{order:3;width:100%}
  main{width:100%}
  section,#views{display:none}
  #title{font-size:1.22rem}
  #panes{margin-top:0}
  .stage{margin:0}
  .stage.fit img{max-height:min(70svh,844px)}
  .canvas{padding:10px;min-height:200px}
  .actions button,.actions a{padding:6px 9px;font-size:.86rem}
  .tools{gap:8px;padding-top:0}
}
@media(max-width:740px){#panes.pair{grid-template-columns:minmax(0,1fr)}}
@media(max-width:520px){
  .head{gap:8px;padding:12px 0}
  .counts{font-size:.82rem}
  .line{gap:0}
  .line button{padding:5px}
  .line span{font-size:.82rem}
  .compact select{font-size:.92rem;min-width:0}
  #title{font-size:1.1rem}
  .actions{width:100%}
  .actions button,.actions a{padding:6px;flex:1 1 auto;font-size:.8rem}
  .actions button,.actions a{justify-content:center}
}
@media(max-width:370px){.compact{grid-template-columns:1fr}.line{justify-content:space-around}}
</style>
</head>
<body>
<header><div class="head">
<div class="brand">
<svg viewBox="0 0 104 104" aria-hidden="true">
<rect width="104" height="104" fill="#33245D"/>
<path fill="#FFFEFC" d="M49 23C65 23 76 35 76 50V72C76 79 72 83 66 83C59 83 57 77 52 77S45 83 38 83S32 77 25 77S19 79 16 78C13 77 13 74 15 71C20 63 22 58 22 50C22 35 34 23 49 23Z"/>
<g fill="#33245D"><ellipse cx="41" cy="49" rx="4.2" ry="6"/><ellipse cx="62" cy="49" rx="4.2" ry="6"/></g>
<path fill="#FFB384" d="M81 14Q84 25 93 27Q84 29 81 40Q78 29 69 27Q78 25 81 14Z"/>
</svg>
<strong>غريب</strong><h1>مراجعة الواجهة</h1>
</div>
<div class="counts"><span id="coverage"></span><span id="reviewed" aria-live="polite"></span></div>
</div></header>
<noscript>افتح الملف في متصفح يدعم JavaScript لاستعراض اللقطات.</noscript>
<div class="shell">
<div class="compact">
<label>الشاشة<select id="chooseScreen"></select></label>
<label>العرض<select id="chooseView"></select></label>
</div>
<aside>
<section>
<h2>الشاشات</h2>
<nav id="screens" aria-label="الشاشات"></nav>
</section>
<details open>
<summary id="checkLabel">راجع هذه اللقطة</summary>
<div id="checks"></div>
<p>اختيارات المراجعة مؤقتة وتُمسح عند إعادة فتح الملف. الصور من تجربة محلية ببيانات افتراضية.</p>
</details>
</aside>
<main>
<div class="tools">
<div aria-live="polite" aria-atomic="true"><h2 id="title"></h2><p id="meta"></p></div>
<div class="actions">
<button id="compare" aria-pressed="false" aria-controls="panes">مقارنة</button>
<button id="zoom" aria-pressed="false">الحجم الأصلي</button>
<a id="download" download>حفظ الصورة</a>
</div>
</div>
<div id="views" role="group" aria-label="مقاس الشاشة والمظهر"></div>
<div id="panes">
<div class="pane">
<div class="paneHead" id="firstHead" hidden>
<span id="primary"></span><button id="swap" aria-label="تبديل العرض الأساسي وعرض المقارنة">تبديل ⇄</button>
</div>
<div id="stage" class="stage fit" tabindex="0" aria-label="لقطة الشاشة">
<div id="canvas" class="canvas"><img id="photo" hidden alt=""><p id="empty" role="status" hidden>اللقطة غير متاحة لهذا الاختيار. غيّر المقاس أو اختر شاشة أخرى.</p></div>
</div>
</div>
<div class="pane" id="secondPane" hidden>
<label class="paneHead">مقارنة مع<select id="secondView"></select></label>
<div id="secondStage" class="stage fit" tabindex="0" aria-label="لقطة المقارنة">
<div class="canvas"><img id="secondPhoto" hidden alt="">
<p id="secondEmpty" role="status" hidden>لقطة المقارنة غير متاحة. اختر عرضًا آخر.</p></div>
</div>
</div>
</div>
<div class="line">
<button id="back">→ السابقة</button>
<span id="position"></span>
<button id="next">التالية ←</button>
</div>
</main>
</div>
<script id="data" type="application/json">@DATA@</script>
<script>@SCRIPT@</script>
</body></html>
"""

SCRIPT = """'use strict';
const get = id => document.getElementById(id);
const {screens,views,images,start} = JSON.parse(get('data').textContent);
get('data').remove();
const names = Object.keys(screens);
const modes = Object.keys(views);
const num = n => n.toLocaleString('ar-EG');
const total = Object.keys(images).length;
const done = new Map();
const checks = ['كل النصوص مقروءة', 'اتجاه الكتابة سليم', 'الأزرار ظاهرة بالكامل'];
const key = (screen,view) => screen+'-'+view;
const count = screen => modes.filter(v => images[key(screen,v)]).length;
let screen = [start, 'home', ...names].find(s => count(s)) || names[0];
let view = modes.find(v => images[key(screen,v)]) || modes[0];
let large = false;
let comparing = false;
let second = modes.find(v => v!==view && images[key(screen,v)]) || modes.find(v => v!==view);
get('coverage').textContent = num(total)+' من '+num(names.length*modes.length)+' لقطة متاحة';

function option(group,select,id,label,detail,change) {
  const button = document.createElement('button');
  button.textContent = label;
  const extra = document.createElement('span');
  extra.textContent = detail;
  button.append(extra);
  button.dataset.key = id;
  button.onclick = () => change(id);
  get(group).append(button);
  get(select).add(new Option(label+' · '+detail,id));
  return button;
}
function chooseScreen(value) { screen=value; render(); }
function chooseView(value) {
  if (value===second) second=view;
  view=value;
  render();
}
names.forEach((s,i) => {
  const button = option('screens','chooseScreen',s,screens[s],num(count(s))+' / '+num(modes.length),chooseScreen);
  button.lastChild.className='total';
  button.lastChild.dir='ltr';
  const number=document.createElement('span');
  number.className='number';
  number.textContent=num(i+1);
  button.prepend(number);
});
modes.forEach(v => {
  const [width,height,device,theme] = views[v];
  get('secondView').add(new Option(device+' '+num(width)+' · '+theme+' · '+num(views[v][4])+'٪',v));
  option('views','chooseView',v,device+' '+num(width),theme,chooseView);
});
get('compare').hidden=!second;
get('compare').onclick=()=>{
  comparing=!comparing;
  render();
  if (comparing) get('secondView').focus({preventScroll:true});
};
get('swap').onclick=()=>chooseView(second);
get('secondView').onchange=e=>{ second=e.target.value; render(); };
get('chooseScreen').onchange = e => chooseScreen(e.target.value);
get('chooseView').onchange = e => chooseView(e.target.value);
get('back').onclick = () => chooseScreen(names[names.indexOf(screen)-1]);
get('next').onclick = () => chooseScreen(names[names.indexOf(screen)+1]);
get('zoom').onclick = () => { large=!large; zoom(); };
function zoom() {
  for(const stage of document.querySelectorAll('.stage')){
    stage.classList.toggle('fit',!large);
    stage.scrollTo(0,0);
  }
  get('zoom').textContent=large?'ملاءمة العرض':'الحجم الأصلي';
  get('zoom').setAttribute('aria-pressed',String(large));
}
function updateStatus() {
  const complete = Array.from(done.values()).filter(items => items.size===checks.length).length;
  get('reviewed').textContent='مراجعة مكتملة '+num(complete)+' من '+num(total);
}
function compareViews() {
  get('compare').setAttribute('aria-pressed',String(comparing));
  get('panes').classList.toggle('pair',comparing);
  get('firstHead').hidden=get('secondPane').hidden=!comparing;
  get('checkLabel').textContent=comparing?'راجع اللقطة الأساسية':'راجع هذه اللقطة';
  get('download').textContent=comparing?'حفظ الأساسية':'حفظ الصورة';
  const photo=get('secondPhoto');
  function clear() {
    photo.hidden=true;
    photo.removeAttribute('src');
    get('secondEmpty').hidden=false;
    get('zoom').hidden=get('photo').hidden;
  }
  if (!comparing) return clear();
  const [width,,device,theme]=views[view];
  get('primary').textContent='الأساسي · '+device+' '+num(width)+' · '+theme;
  const select=get('secondView');
  for(const opt of select.options) opt.disabled=opt.value===view;
  select.value=second;
  const data=images[key(screen,second)];
  if (!data) return clear();
  get('secondEmpty').hidden=true;
  photo.onerror=clear;
  photo.alt=screens[screen]+' · '+select.selectedOptions[0].textContent;
  photo.src='data:image/png;base64,'+data;
  photo.hidden=false;
}
function unavailable() {
  get('photo').hidden=true;
  get('photo').removeAttribute('src');
  get('empty').hidden=false;
  get('checks').replaceChildren();
  get('zoom').hidden=get('secondPhoto').hidden;
  get('download').hidden=true;
  get('download').removeAttribute('href');
}
function render() {
  const index=names.indexOf(screen);
  const current=key(screen,view);
  const [width,height,device,theme,scale]=views[view];
  const description=device+' · '+theme+' · '+num(width)+' × '+num(height)+' · الخط '+num(scale)+'٪';
  get('title').textContent=screens[screen];
  get('meta').textContent=description;
  get('position').textContent='شاشة '+num(index+1)+' من '+num(names.length);
  get('back').disabled=index===0;
  get('next').disabled=index===names.length-1;
  get('chooseScreen').value=screen;
  get('chooseView').value=view;
  for (const b of document.querySelectorAll('[data-key]')) {
    b.setAttribute('aria-pressed',String([screen,view].includes(b.dataset.key)));
  }
  large=false;
  zoom();
  updateStatus();
  compareViews();
  const encoded=images[current];
  if (!encoded) return unavailable();
  get('empty').hidden=true;
  const img=get('photo');
  img.onerror=unavailable;
  img.alt=screens[screen]+' · '+description;
  img.src='data:image/png;base64,'+encoded;
  img.hidden=false;
  get('download').href=img.src;
  get('download').download=current+'.png';
  get('download').hidden=false;
  get('zoom').hidden=false;
  const marked=done.get(current) || new Set();
  get('checks').replaceChildren();
  checks.forEach((text,i)=>{
    const input=document.createElement('input');
    input.type='checkbox';
    input.checked=marked.has(i);
    input.onchange=()=>{
      if (input.checked) marked.add(i); else marked.delete(i);
      done.set(current,marked);
      updateStatus();
    };
    const label=document.createElement('label');
    label.append(input,text);
    get('checks').append(label);
  });
}
render();
"""


def render(captures, start="home"):
    payload = json.dumps(
        {"screens": SCREENS, "views": VIEWS, "images": captures, "start": start},
        separators=(",", ":"), ensure_ascii=False,
    ).replace("<", r"\u003c")
    digest = base64.b64encode(hashlib.sha256(SCRIPT.encode()).digest()).decode("ascii")
    return TEMPLATE.replace("@HASH@", digest).replace("@SCRIPT@", SCRIPT).replace("@DATA@", payload)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", type=Path, default=Path("build/ui-review"))
    parser.add_argument("--output", type=Path)
    parser.add_argument("--start", choices=SCREENS,
                        help="Open the gallery at this screen when available.")
    parser.add_argument("--require-all", action="store_true",
                        help="Save available captures but fail on missing variants.")
    args = parser.parse_args(argv)
    output = args.output or args.input / DEFAULT_FILE
    if output.suffix.lower() != ".html" or output.is_symlink():
        parser.error("Expected a regular HTML output path")
    try:
        captures = read_captures(args.input)
        if not captures:
            parser.error("No supported demo captures found")
        html = render(captures, args.start or "home")
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(html, encoding="utf-8")
    except (ValueError, OSError) as exc:
        parser.error(str(exc))
    expected = len(SCREENS) * len(VIEWS)
    print(f"{output.name}: {len(captures)}/{expected} demo captures")
    return int(args.require_all and len(captures) != expected)


if __name__ == "__main__":
    raise SystemExit(main())

// The Worker verifies the session and supplies a private account key. Never
// accept an account key from a browser. The public member UUID is independent.
const ghAliases = ['مدار', 'ورق', 'أفق', 'موج', 'قمر', 'نهر', 'وتر', 'سحاب'];
const ghTopics = new Set(['life', 'mind', 'work', 'relations', 'money']);
const ghIntents = new Set(['listen', 'advice', 'perspective', 'kindness', 'confession', 'today', 'invite']);
const ghReplyStyles = new Set(['ask', 'disagree', 'relate', 'support', 'rethink']);
const ghUpdates = new Set(['tried', 'repaired', 'changed']);
const ghMoves = new Set(['moveHear', 'moveTalk', 'moveHelp', 'moveBoundary', 'moveWait', 'moveOther']);
const ghEchoes = new Set(['echoCheck', 'echoConfirm', 'echoClarify']);
// These are public replies with their own text. No private impact is read or written.
const ghEffects = new Set(['effectUnderstood', 'effectPerspective', 'effectLaughter', 'effectSupport', 'effectRelief']);
const ghPractices = new Set(['didTry', 'didAdjust', 'didRethink']);
const ghKinds = new Set(['understood', 'perspective', 'laughter', 'support', 'relief']);
const ghDay = 86400000;
const ghDate = ms => new Date(ms).toISOString();

class GhRequestError extends Error {
  constructor(code, status) {
    super(code);
    this.status = status;
  }
}

function ghFail(code, status = 400) {
  throw new GhRequestError(code, status);
}

function ghReply(data, status = 200) {
  return Response.json(data, {
    status,
    headers: {
      'Cache-Control': 'private, no-store',
      'X-Content-Type-Options': 'nosniff',
      'Cross-Origin-Resource-Policy': 'same-origin',
      'Referrer-Policy': 'no-referrer',
    },
  });
}

function ghFailure(error) {
  if (error instanceof GhRequestError) {
    return ghReply({ error: error.message }, error.status);
  }
  const response = ghReply({ error: 'gh_store' }, 503);
  // Kept beside the reply for the owner's fault list. The member never sees it.
  response.fault86 = error;
  return response;
}

function ghOrigin(request) {
  const origin = request.headers.get('Origin');
  const site = request.headers.get('Sec-Fetch-Site');
  if ((origin !== null && origin !== new URL(request.url).origin) ||
      (site && site !== 'same-origin' && site !== 'none')) {
    ghFail('gh_forbidden', 403);
  }
}

function ghRead(request) {
  if (request.method !== 'GET') ghFail('gh_invalid', 405);
  ghOrigin(request);
}

// Never buffer an arbitrary request, including chunked bodies.
async function ghPayload(request, group=false) {
  if (request.method !== 'POST') ghFail('gh_invalid', 405);
  ghOrigin(request);
  if (request.headers.get('X-Ghareeb') !== '1') ghFail('gh_forbidden', 403);
  if (!/^application\/json(?:\s*;|$)/i.test(request.headers.get('Content-Type') || '')) {
    ghFail('gh_invalid', 415);
  }
  const max = group ? 430000 : 16384;
  if (Number(request.headers.get('Content-Length')) > max) ghFail('gh_invalid', 413);
  const stream = request.body?.getReader();
  if (!stream) ghFail('gh_invalid');
  let bytes = new Uint8Array(Math.min(16384,max));
  let length = 0;
  for (;;) {
    const chunk = await stream.read();
    if (chunk.done) break;
    if (chunk.value.length + length > max) {
      await stream.cancel().catch(() => {});
      ghFail('gh_invalid', 413);
    }
    if (length + chunk.value.length > bytes.length) {
      const expanded = new Uint8Array(max);
      expanded.set(bytes);
      bytes = expanded;
    }
    bytes.set(chunk.value, length);
    length += chunk.value.length;
  }
  let input;
  try {
    input = JSON.parse(new TextDecoder('utf-8', { fatal: true }).decode(bytes.subarray(0, length)));
  } catch {
    if(length>16384)ghFail('gh_invalid',413);
    ghFail('gh_invalid');
  }
  if(length>16384 && !(group && input?.op==='ties67' && input.action==='send' && Array.isArray(input.boxes)))ghFail('gh_invalid',413);
  if (!input || typeof input !== 'object' || Array.isArray(input)) ghFail('gh_invalid');
  return input;
}

const ghUuid = /^[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}$/i;

function ghId(value) {
  if (typeof value !== 'string' || !ghUuid.test(value)) ghFail('gh_invalid');
  return value.toLowerCase();
}

function ghFocus(params, key) {
  const values = params.getAll(key);
  return values.length === 1 && ghUuid.test(values[0]) ? values[0].toLowerCase() : null;
}

function ghFold(value) {
  return value.normalize('NFKC').toLowerCase()
    .replace(/[\u0640\u064b-\u065f\u0670\u06d6-\u06ed\p{Cf}]/gu, '')
    .replace(/[أإآٱ]/g, 'ا').replace(/[ىئی]/g, 'ي').replace(/ؤ/g, 'و')
    .replace(/ة/g, 'ه').replace(/[کگ]/g, 'ك').replace(/پ/g, 'ب').replace(/چ/g, 'ت')
    .replace(/[٠-٩۰-۹]/g, ch => String(ch.charCodeAt(0) & 15));
}

// Remove complete dates, year ranges and grouped amounts before looking for
// a phone number. Digits next to any other digits always stay in place.
// Keep these patterns identical to lib/data/text_policy.dart.
const ghNumeric = new RegExp(
  String.raw`(?<!\d[\s()_.+/-]*)(?:` +
  String.raw`(?:0?[1-9]|[12]\d|3[01])([./-])(?:0?[1-9]|1[0-2])\1(?:19|20)\d\d` +
  String.raw`|(?:19|20)\d\d([./-])(?:0?[1-9]|1[0-2])\2(?:0?[1-9]|[12]\d|3[01])` +
  String.raw`|(?:19|20)\d\d\s*[-/]\s*(?:19|20)\d\d` +
  String.raw`|[1-9]\d{0,2}([.,])\d{3}(?:\3\d{3})?` +
  String.raw`)(?![\s()_.+/-]*\d)`, 'g');
const ghNumbers = plain => plain.replace(ghNumeric, ' # ');

// Compare whole words, so an ordinary word is never screened because it
// happens to sit next to another one. Letters written one by one are joined.
function ghWords(plain, glue = false) {
  return (' ' + (glue ? plain.replace(/(?<=[ء-يa-z])[^ء-يa-z\s]+(?=[ء-يa-z])/g, '') : plain)
    .replace(/[^ء-يa-z]+/g, ' ').trim()
    .replace(/(?<![ء-يa-z])[ء-يa-z](?: [ء-يa-z](?![ء-يa-z]))+/g, run => run.replace(/ /g, '')) + ' ')
    .replace(/([ء-يa-z])\1+/g, '$1');
}

// Slurs are refused in any position.
const ghSlur = new RegExp(
  String.raw`(?<= )[وف]?(?:يا ?)?(?:ابن ?)?(?:ال)?(?:` +
  String.raw`كس ?(?:ا?م|مام|اخت)(?:ك|كم|ه|ها|هم|ي)|متناك(?:ه|ين)?|شرموط[ء-ي]*|شراميط|قحب(?:ه|ات)` +
  String.raw`|م?عرص(?:ين)?|خول(?:ات)?|بضان|احا|يلعن ?(?:دين ?)?(?:ابو|ام)(?:ك|كم)` +
  String.raw`|fuck ?(?:yo)?u|bitch(?:es)?)(?= )|(?<= )[وف]?(?:يا ?)?[او]لاد? ?(?:ال)?(?:وسخه?|كلب)(?= )` +
  String.raw`|(?<= )[وف]?(?:يا ?)?ابن ?(?:ال)?(?:وسخه?|كلب)(?= )`, 'g');
// These words describe things, feelings and other people too. They are only
// refused when they address the reader, along with first-person threats.
const ghAddressed = new RegExp(
  String.raw`(?<= )(?:[وف]?(?:يا ?|انت[يه]? ?(?:واحده? |مجرد |اصلا |فعلا |بجد )?)` +
  String.raw`(?:غبي|حمار|كلب|حيوان|حقير|وسخ|زباله|بهيم|مغفل|عبيط|متخلف|معفن)(?:ه|ين)?` +
  String.raw`|[وف]?يا ?(?:عاهره|لبوه|شاذ|فاشل|تافه|حشره)` +
  String.raw`|[وف]?(?:[هح]ا?|راح ا)(?:قتل|موت|دبح|فضح|كسر)(?:ك|كي|كم|كو)(?! من (?:ال)?(?:ضحك|هزار|فرحه))` +
  String.raw`|[هح]ولع فيك(?:ي|م)?` +
  String.raw`|(?:اقتل|موت) نفسك|انتحر ?يا|روح موت|(?:تستاهل|اتمني) ?تموت` +
  String.raw`|i ?(?:l|wil|am going to|gona) kil you|kil ?yourself|go die)(?= )`, 'g');
// Someone may need to repeat what was said to them. "I am telling you" is
// not a report, so forms that end by addressing the reader do not count.
const ghReported = /^(?!.*(?:لك|لكم|لكو)$)(?:.*(?:قال|قول|قلت|قلي|نده|شتم|زعق|هدد|وصف|اتهم|بعتل|كتبل|سمعت|كلمه|جمله).*|لو|كاني|كانك|said|says|told|caled|threat.*)$/;

function ghAbusive(plain) {
  for (const words of new Set([ghWords(plain), ghWords(plain, true)])) {
    if (words.search(ghSlur) >= 0) return true;
    for (const hit of words.matchAll(ghAddressed)) {
      const before = words.slice(0, hit.index).trim().split(' ').slice(-5);
      if (!before.some(word => ghReported.test(word))) return true;
    }
  }
  return false;
}

// A gentle, private offer of help to the author only. It is never stored,
// shown to anyone else, reported to moderators or used to refuse a post.
const ghCareWords = new RegExp(
  String.raw`(?<= )(?:[وف]?(?:[هحب]ا?ن?|ا)نتحر|[وف]?(?:[هحب]?ا?)(?:قتل|موت|اذي|جرح|ءذي|ذي|خلص علي) نفسي` +
  String.raw`|(?:[هحب]?ا?)نهي حياتي|اخلص من حياتي|(?:افكار|تفكير|افكر|بفكر) (?:انتحاريه|في الانتحار|بالانتحار)` +
  String.raw`|حاولت الانتحار|(?:عايزه?|عاوزه?|نفسي|اتمني|ياريت) اموت(?! من (?:ال)?(?:ضحك|هزار|فرحه))` +
  String.raw`|مش (?:عايزه?|عاوزه?|قادره?) (?:اعيش|اكمل حياتي)` +
  String.raw`|(?:kil|hurt|harm) myself|end my life|suicidal|want to die)(?= )`);
const ghNeedsCare = value => typeof value === 'string' && ghCareWords.test(ghWords(ghFold(value)));

// Someone giving their own present age as under eighteen. Remembering an
// earlier age, a child's age or years of experience is not a match.
const ghUnderage = new RegExp(
  String.raw`(?<![ء-ي])(?<!(?:وانا|لما|كان|كنت|كانت|ايام|زمان|كاني|لو|قال|قالت|بيقول|بتقول) )(?:انا )?` +
  String.raw`(?:(?:عندي|عمري|سني|انا) (?:لسه |دلوقتي )?(?:1[0-7]|[6-9]|حداشر|اتناشر|تلا?تاشر|اربعتاشر|خمستاشر|ستاشر|سبعتاشر) (?:سنه|سنين|عام)` +
  String.raw`(?! (?:خبره|شغل|جواز|زواج|متجوز|بشتغل|عشره|صداقه|غربه|في|من|وانا|مع|علي)(?![ء-ي]))` +
  String.raw`|(?:عمري|سني) (?:لسه |دلوقتي )?(?:1[0-7]|[6-9])(?! ?\d| (?:شهر|شهور|يوم|سنه|سنين|عام)))(?![ء-ي])` +
  String.raw`|(?<![a-z])(?<!when )(?:i ?m|i am) (?:only |just |still )?(?:1[0-7]|[6-9]) ?(?:years? old|yrs? old|yo|y o)(?![a-z])`);
const ghAges = plain => plain.replace(/[^\p{L}\p{Nd}]+/gu, ' ').trim();

// Contact details spelled out as words, a spaced web address, or an account
// name on another app.
const ghSpelled = new RegExp(
  String.raw`(?:(?<![ء-ي])(?:صفر|واحد|اتنين|تلاته|اربعه|خمسه|سته|سبعه|تمانيه|تمنيه|تسعه)(?![ء-ي])[\s،,./_-]*){7}` +
  String.raw`|[a-z\d]\s*\.\s*(?:com|net|org)(?![a-z])` +
  String.raw`|(?:تي?لي?جرام|انستا(?:جرام)?|سناب(?:شات)?|ديسكورد|telegram|insta(?:gram)?|snap(?:chat)?|discord)(?![a-z])[^a-zء-ي]{0,4}(?:[ء-ي]+\s+){0,2}[a-z][a-z0-9]*(?:[._][a-z0-9]+|\d[a-z0-9._]*)`);

function ghText(value, max = 1200) {
  if (typeof value !== 'string' || [...value].length > max ||
      /[\u0000-\u0008\u000b\u000c\u000e-\u001f\u007f\uD800-\uDFFF]/u.test(value)) ghFail('gh_invalid');
  const body = value.replace(/[\u200b-\u200f\u202a-\u202e\u2060-\u206f\ufeff]/g, '').trim();
  // Fold spelling variants for screening only. Preserve the author's wording.
  const plain = ghFold(body);
  if (!/[\p{L}\p{Nd}]/u.test(plain)) ghFail('gh_invalid');
  if (/@|(?:https?|ftp)\s*:|www\.|\.(?:com|net|org|io|me|ly|co|eg|app|dev|info|link|xyz)(?:[^a-z]|$)|(?:\p{Nd}[\s()_.+\/-]*){7}/u.test(ghNumbers(plain))) {
    ghFail('gh_contact');
  }
  if (ghSpelled.test(plain)) ghFail('gh_contact');
  if (ghUnderage.test(ghAges(plain))) ghFail('gh_minor');
  if (ghAbusive(plain)) ghFail('gh_abuse');
  return body;
}

function ghAccount(env) {
  if (!env.accountKey) ghFail('gh_login', 401);
  return env.accountKey;
}

// Two independent, screened paragraphs keep a practice story readable even
// when its author or the person who suggested the step removes the link.
function ghPracticeParts(text) {
  const parts = text.split('\n\n');
  if (parts.length !== 2 || parts.some(p => /[\r\n\u2028\u2029]/u.test(p))) ghFail('gh_invalid');
  const [action, result] = parts.map(p => ghText(p.trim(), 599));
  if (action === result || [...action].length < 6 || [...result].length < 6) ghFail('gh_invalid');
  return [action, result];
}

async function ghActor(_request, env) {
  const key = ghAccount(env);
  return env.DB.prepare('SELECT id, avatar, tag, created_at, seen_at FROM g47_members WHERE account_key = ?')
    .bind(key).first();
}

function ghProfile(member) {
  return {
    id: member.id,
    avatar: member.avatar,
    name: ghAliases[member.avatar] + ' ' + member.tag,
    created_at: ghDate(member.created_at),
    points: 0,
  };
}

async function ghJoin(env, input, now) {
  const db = env.DB;
  const account = ghAccount(env);
  if (input.adult !== true) ghFail('gh_age');
  const avatar = input.avatar;
  if (!Number.isInteger(avatar) || avatar < 0 || avatar >= ghAliases.length) ghFail('gh_invalid');
  // When running with real password sessions, an already-dispatched join
  // must not recreate a member after its login has been deleted.
  const requireAccount=!!env.GHAREEB_PEPPER;
  const source=requireAccount
    ? 'SELECT ?,?,?,?,? WHERE EXISTS(SELECT 1 FROM g48_accounts WHERE id=?)'
    : 'VALUES(?,?,?,?,?)';
  // Both the account mapping and display tag are unique. A retried join may
  // confirm its previous result but can never change the existing identity.
  for (let i = 0; i < 5; i++) {
    const tag = 100000 + crypto.getRandomValues(new Uint32Array(1))[0] % 900000;
    const [, confirmed] = await db.batch([
      db.prepare(`INSERT INTO g47_members(id, account_key, avatar, tag, created_at)
                  ${source} ON CONFLICT DO NOTHING`)
        .bind(crypto.randomUUID(), account, avatar, tag, now, ...(requireAccount?[account]:[])),
      db.prepare('SELECT avatar FROM g47_members WHERE account_key = ?').bind(account),
    ]);
    if (confirmed.results.length) {
      if (confirmed.results[0].avatar !== avatar) ghFail('gh_taken', 409);
      return;
    }
  }
  ghFail('gh_busy', 503);
}

// Use the same predicates for projections and writes. No ID supplied by the
// browser is evidence that an entry remains visible. A withdrawn entry keeps
// an empty slot for duplicate protection and rate accounting.
// ?1 is always the authenticated viewer, shared by all visibility checks.
// Reuse its numbered binding directly to stay below SQLite's view limit.
const ghExcluded = `SELECT CASE actor WHEN ?1 THEN target ELSE actor END
    FROM g47_blocks WHERE actor=?1 OR target=?1`;
const ghScope = `WITH excluded(person) AS (${ghExcluded})`;

const ghVisible = (name, excluded = 'SELECT person FROM excluded') => `${name}.body IS NOT NULL
  AND ${name}.author_id NOT IN (${excluded})
  AND ${name}.id NOT IN (SELECT post FROM g47_reports WHERE actor=?1)
  ${typeof context72==='function' ? `AND ${name}.moderated=0` : ''}`;

const ghUpdateIntent = name => `${name}.intent IN ('${[...ghUpdates].join("','")}')`;

const ghMoveIntent = name => `${name}.intent IN ('${[...ghMoves].join("','")}')`;
const ghPracticeIntent = name => `${name}.intent IN ('${[...ghPractices].join("','")}')`;
const ghEchoIntent = name => `${name}.intent IN ('${[...ghEchoes].join("','")}')`;
const ghEffectIntent = name => `${name}.intent IN ('${[...ghEffects].join("','")}')`;
const ghExchangeIntent = name => `(${ghEchoIntent(name)} OR ${ghEffectIntent(name)})`;
const ghExactReply = name => `(${ghUpdateIntent(name)} OR ${ghMoveIntent(name)} OR ${ghExchangeIntent(name)})`;

// The snapshot uses these windows in several downstream CTEs. Inline the
// same viewer exclusion lookup here to stay below SQLite's expanded-view
// limit even on engines that expand each reference before materialization.
const ghWindowVisible = name => ghVisible(name, ghExcluded);
const ghRootReadable = `(e.parent_id IS NULL OR EXISTS (
  SELECT 1 FROM g47_entries root WHERE root.id=e.parent_id AND ${ghWindowVisible('root')}
))`;

// A linked story stores one ID, never a snapshot of another speaker's
// words. Check both participants' boundaries and the reader's view. A
// third party must not be able to reconnect two people after a block.
const ghQuoteTarget = `(src.reply_to IS NULL OR EXISTS (
  SELECT 1 FROM g47_entries target WHERE target.id=src.reply_to
    AND target.parent_id=src.parent_id AND ${ghVisible('target')}
))`;

// A third person's view must not reconnect a proposal and a story after
// either author lost access to the discussion, including its exact target.
// Check the viewer and both authors in one indexed pass. Referencing the
// excluded CTE again here would exceed SQLite's view-expansion limit.
const ghSharedReadable = (name, owner) => `${name}.body IS NOT NULL ${typeof context72==='function'?`AND ${name}.moderated=0`:''} AND NOT EXISTS (
    SELECT 1 FROM g47_blocks b WHERE
      (b.actor IN (?1,${owner},src.author_id) AND b.target=${name}.author_id) OR
      (b.actor=${name}.author_id AND b.target IN (?1,${owner},src.author_id))
  ) AND NOT EXISTS (
    SELECT 1 FROM g47_reports f WHERE f.actor IN (?1,${owner},src.author_id) AND f.post=${name}.id
  )`;

// An effect or check addresses the exact speaker. A missing ancestor
// must never turn one into a response to the author of the thread.
const ghExchangeTarget = `root.parent_id IS NULL AND original.topic=root.topic
  AND (original.id=root.id OR (original.parent_id=root.id AND original.kind='reply'))
  AND ${ghSharedReadable('root', 'original.author_id')}
  AND ${ghSharedReadable('original', 'original.author_id')}
  AND (original.reply_to IS NULL OR EXISTS (
    SELECT 1 FROM g47_entries prev WHERE prev.id=original.reply_to AND prev.parent_id=root.id
      AND prev.created_at<original.created_at AND ${ghSharedReadable('prev', 'original.author_id')}
  ))`;

const ghEchoTarget = `${ghExchangeTarget} AND NOT COALESCE(${ghEchoIntent('original')},0)`;
const ghEffectTarget = `${ghExchangeTarget} AND NOT COALESCE(${ghEffectIntent('original')},0)`;

const ghEffectVisible = `EXISTS (
  SELECT 1 FROM g47_entries src
  JOIN g47_entries root ON root.id=src.parent_id
  JOIN g47_entries original ON original.id=COALESCE(src.reply_to,src.parent_id)
  WHERE src.id=e.id AND src.author_id<>original.author_id AND src.created_at>original.created_at
    AND ${ghEffectTarget} AND ${ghSharedReadable('src', 'original.author_id')}
    -- A reader may still see an exchange that the effect writer has
    -- since reported. Re-check its earlier links for that writer too.
    AND CASE WHEN ${ghEchoIntent('original')} THEN EXISTS (
      SELECT 1 FROM g47_entries question
      JOIN g47_entries subject ON subject.id=COALESCE(question.reply_to,question.parent_id)
      LEFT JOIN g47_entries earlier ON earlier.id=subject.reply_to
      WHERE question.id=CASE WHEN original.intent='echoCheck' THEN original.id ELSE original.reply_to END
        AND ${ghSharedReadable('subject', 'original.author_id')}
        AND (subject.reply_to IS NULL OR ${ghSharedReadable('earlier', 'original.author_id')})
    ) ELSE 1 END
)`;

// Evaluate the edge for the reader and for both speakers. A visible public
// reply can outlive access to the conversation; its link and alert cannot.
const ghEchoVisible = `EXISTS (
  SELECT 1 FROM g47_entries src
  JOIN g47_entries root ON root.id=e.parent_id
  JOIN g47_entries original ON original.id=COALESCE(src.reply_to,src.parent_id)
  WHERE src.id=CASE WHEN e.intent='echoCheck' THEN e.id ELSE e.reply_to END
    AND src.intent='echoCheck' AND src.parent_id=root.id AND src.topic=root.topic
    AND src.author_id<>original.author_id AND src.created_at>original.created_at
    AND (e.id=src.id OR (e.author_id=original.author_id AND e.created_at>src.created_at))
    AND ${ghEchoTarget}
    AND ${ghSharedReadable('src', 'original.author_id')}
    AND ${ghSharedReadable('e', 'original.author_id')}
)`;

// Resolve by ID only, never by the writer's latest choice. The exact reply
// may itself credit another comment (for example, an author's update).
const ghPracticeSource = owner => `(
    src.kind='reply' AND ${ghMoveIntent('src')} AND src.parent_id=original.id
    AND src.topic=original.topic AND src.created_at>original.created_at
    AND ${ghSharedReadable('original', owner)}
    AND ((src.reply_to IS NULL AND original.intent IS NOT 'listen' AND original.author_id<>src.author_id)
      OR EXISTS (
        SELECT 1 FROM g47_entries dest WHERE dest.id=src.reply_to AND dest.parent_id=original.id
          AND dest.kind='reply' AND dest.author_id<>src.author_id AND dest.topic=original.topic
          AND src.created_at>dest.created_at AND NOT COALESCE(${ghMoveIntent('dest')},0)
          AND ${ghSharedReadable('dest', owner)}
          AND (dest.reply_to IS NULL OR EXISTS (
            SELECT 1 FROM g47_entries prev WHERE prev.id=dest.reply_to AND prev.parent_id=original.id
              AND ${ghSharedReadable('prev', owner)}
          ))
      ))
  )`;

const ghQuoteContext = `
  JOIN g47_entries src ON src.id=q.quote_id
  JOIN g47_entries original ON original.id=COALESCE(src.parent_id,src.id)
  WHERE q.parent_id IS NULL AND q.kind='story' AND q.quote_id IS NOT NULL
    AND q.quote_hidden=0 AND ${ghWindowVisible('q')} AND ${ghWindowVisible('src')} AND ${ghWindowVisible('original')}
    AND original.parent_id IS NULL AND src.quote_id IS NULL
    AND q.created_at>src.created_at
    AND CASE WHEN ${ghPracticeIntent('q')} THEN ${ghPracticeSource('q.author_id')}
             ELSE q.author_id<>src.author_id AND ${ghQuoteTarget} END
    AND NOT EXISTS (
      SELECT 1 FROM g47_blocks b
      WHERE (b.actor=q.author_id AND b.target IN (src.author_id,original.author_id))
         OR (b.target=q.author_id AND b.actor IN (src.author_id,original.author_id))
    )
    AND NOT EXISTS (
      SELECT 1 FROM g47_reports f
      WHERE (f.actor=q.author_id AND f.post IN (src.id,original.id))
         OR (f.actor=src.author_id AND f.post=q.id)
    )`;

// Recognition is private to the entry author and the reader who reacted.
// Check both sides on the write and on every read. A reply under a third
// person's root can stop being accessible to either side independently.
const ghBothRead = name => `${name}.body IS NOT NULL ${typeof context72==='function'?`AND ${name}.moderated=0`:''}
  AND NOT EXISTS (
    SELECT 1 FROM g47_blocks b WHERE
      (b.actor IN (i.actor,e.author_id) AND b.target=${name}.author_id) OR
      (b.actor=${name}.author_id AND b.target IN (i.actor,e.author_id))
  )
  AND NOT EXISTS (
    SELECT 1 FROM g47_reports f WHERE f.actor IN (i.actor,e.author_id) AND f.post=${name}.id
  )`;

const ghImpactVisible = `i.actor<>e.author_id AND ${ghBothRead('e')}
  AND (e.parent_id IS NULL OR EXISTS (
    SELECT 1 FROM g47_entries r WHERE r.id=e.parent_id AND r.parent_id IS NULL AND ${ghBothRead('r')}
  ))`;

const ghIncomingImpacts = `FROM g47_entries e JOIN g47_impacts i ON i.post=e.id
  WHERE e.author_id=?1 AND ${ghImpactVisible}
  ORDER BY i.created_at DESC, i.id LIMIT 80`;

// Keep a bounded feed and reserve space for older discussions a person
// saved, joined, follows, was linked to, or received a reply in. A link
// can expand the selection only after both the entry and root pass visibility.
// Keep each compound SELECT within the five-term limit on D1.
const ghFeed = `${ghScope},
  recent(id) AS (
    SELECT e.id FROM g47_entries e WHERE e.parent_id IS NULL AND ${ghWindowVisible('e')}
    ORDER BY e.created_at DESC LIMIT 75
  ),
  mine(id) AS (
    SELECT COALESCE(e.parent_id,e.id) FROM g47_entries e
    WHERE e.author_id = ?1 AND ${ghWindowVisible('e')}
    ORDER BY e.created_at DESC LIMIT 40
  ),
  bookmarks(id) AS (
    SELECT COALESCE(e.parent_id,e.id) FROM g47_saved s JOIN g47_entries e ON e.id=s.post
    WHERE s.actor = ?1 AND ${ghWindowVisible('e')}
    ORDER BY s.created_at DESC LIMIT 100
  ),
  subscribed(id) AS (
    SELECT COALESCE(e.parent_id,e.id) FROM g47_follows f JOIN g47_entries e ON e.author_id=f.target
    WHERE f.actor = ?1 AND ${ghWindowVisible('e')}
    ORDER BY e.created_at DESC LIMIT 35
  ),
  my_entries(id) AS (
    SELECT origin.id FROM g47_entries origin
    WHERE origin.author_id = ?1 AND ${ghWindowVisible('origin')}
  ),
  addressed(id, sent, entry, ref, intent) AS (
    SELECT e.parent_id, e.created_at, e.id, e.reply_to, e.intent FROM my_entries origin
    JOIN g47_entries e ON e.reply_to = origin.id WHERE ${ghWindowVisible('e')}
    UNION ALL
    SELECT e.parent_id, e.created_at, e.id, e.reply_to, e.intent FROM my_entries origin
    CROSS JOIN g47_entries e INDEXED BY g47_thread
    WHERE e.parent_id = origin.id AND e.reply_to IS NULL AND ${ghWindowVisible('e')}
  ),
  conversations(id, entry, ref, intent) AS MATERIALIZED (
    SELECT id, entry, ref, intent FROM addressed ORDER BY sent DESC LIMIT 35
  ),
  watching(id) AS MATERIALIZED (
    SELECT w.post FROM g48_watch w JOIN g47_entries r ON r.id=w.post
    WHERE w.actor=?1 AND r.parent_id IS NULL AND ${ghWindowVisible('r')}
  ),
  by_member(id, root_id, ref) AS (
    SELECT e.id, COALESCE(e.parent_id,e.id), e.reply_to FROM g47_entries e
    WHERE e.author_id=?2 AND ${ghWindowVisible('e')} AND ${ghRootReadable}
    ORDER BY e.created_at DESC LIMIT 20
  ),
  focus(id, root_id, ref) AS (
    SELECT e.id, COALESCE(e.parent_id,e.id), e.reply_to FROM g47_entries e
    WHERE (e.id=?3 /* extra-window */
      OR e.id IN (SELECT value FROM json_each(?4))
      OR e.id IN (SELECT s.post FROM g47_saved s WHERE s.actor=?1 ORDER BY s.created_at DESC,s.post DESC LIMIT 100)) AND ${ghWindowVisible('e')} AND ${ghRootReadable}
  ),
  -- Keep new author updates, their roots and their visible source replies
  -- together, including when all three predate the ordinary feed windows.
  updates(id, root_id, ref) AS (
    SELECT u.id, u.parent_id, u.reply_to FROM g47_entries u CROSS JOIN g47_entries root
    WHERE u.kind='reply' AND ${ghUpdateIntent('u')}
      AND root.id=u.parent_id AND root.parent_id IS NULL AND root.author_id=u.author_id
      AND root.topic=u.topic AND ${ghWindowVisible('u')} AND ${ghWindowVisible('root')}
    ORDER BY u.created_at DESC, u.rowid DESC LIMIT 35
  ),
  -- Revisit recent invitations and changes of mind without scanning the
  -- entire table for an unindexed intent. Limit the candidate set first.
  candidates(id, seq, intent) AS MATERIALIZED (
    SELECT id, rowid, intent FROM g47_entries ORDER BY rowid DESC LIMIT 1024
  ),
  invitations(id, root_id, ref) AS (
    SELECT e.id, e.id, NULL FROM candidates c CROSS JOIN g47_entries e
    WHERE c.intent='invite' AND e.id=c.id AND e.parent_id IS NULL AND ${ghWindowVisible('e')}
    ORDER BY c.seq DESC LIMIT 20
  ),
  moves(id, root_id, ref, author, sent) AS MATERIALIZED (
    SELECT e.id, e.parent_id, e.reply_to, e.author_id, e.created_at
    FROM candidates c CROSS JOIN g47_entries e
    WHERE ${ghMoveIntent('c')} AND e.id=c.id AND e.kind='reply'
      AND ${ghWindowVisible('e')} AND ${ghRootReadable}
    ORDER BY c.seq DESC LIMIT 24
  ),
  -- Preserve recent effects and checks, including an older question when its author
  -- returns after a busy thread has moved past the normal reply window.
  personal_exchanges(id, root_id, ref) AS (
    SELECT e.id, e.parent_id, e.reply_to FROM g47_entries e INDEXED BY g47_author_entries
    WHERE e.author_id=?1 AND ${ghExchangeIntent('e')} AND ${ghWindowVisible('e')} AND ${ghRootReadable}
    ORDER BY e.created_at DESC, e.rowid DESC LIMIT 25
  ),
  recent_exchanges(id, root_id, ref) AS (
    SELECT e.id, e.parent_id, e.reply_to FROM candidates c CROSS JOIN g47_entries e
    WHERE ${ghExchangeIntent('c')} AND e.id=c.id AND ${ghWindowVisible('e')} AND ${ghRootReadable}
    ORDER BY c.seq DESC LIMIT 30
  ),
  highlights(id, root_id, ref) AS (
    SELECT * FROM personal_exchanges UNION ALL SELECT * FROM recent_exchanges UNION ALL
    SELECT * FROM updates UNION ALL SELECT * FROM invitations
    UNION ALL SELECT CASE pos WHEN 0 THEN m.id ELSE prior.id END, m.root_id, m.ref
    FROM moves m LEFT JOIN g47_entries prior ON prior.id=(
      SELECT p.id FROM g47_entries p INDEXED BY g47_author_entries
      WHERE p.author_id=m.author AND p.parent_id=m.root_id AND p.reply_to IS m.ref
        AND p.created_at<m.sent AND ${ghMoveIntent('p')} AND ${ghWindowVisible('p')}
      ORDER BY p.created_at DESC, p.rowid DESC LIMIT 1
    )
    CROSS JOIN (SELECT 0 AS pos UNION ALL SELECT 1)
    WHERE pos=0 OR prior.id IS NOT NULL
  ),
  shared(id) AS (
    SELECT q.id FROM g47_entries q INDEXED BY g52_stories ${ghQuoteContext}
    ORDER BY q.created_at DESC, q.rowid DESC LIMIT 35
  ),
  -- Keep the original speaker's notifications reachable after the global
  -- window rolls over. Index by source to avoid scanning unrelated stories.
  incoming(id) AS (
    SELECT q.id FROM g47_entries q INDEXED BY g52_by_source ${ghQuoteContext}
      AND q.quote_id IN (
        SELECT id FROM g47_entries WHERE author_id IN (?1,?2)
        UNION ALL SELECT ?3
      )
    ORDER BY q.created_at DESC, q.rowid DESC LIMIT 35
  ),
  -- Keep the exact reaction context reachable when its original thread
  -- has fallen out of the feed. Only a reader's own thanks enter this join.
  received(id,root_id,ref) AS (
    SELECT e.id, COALESCE(e.parent_id,e.id), e.reply_to ${ghIncomingImpacts}
  ),
  thanked(id,root_id,ref,stamp) AS MATERIALIZED (
    SELECT e.id, COALESCE(e.parent_id,e.id), e.reply_to, i.thanked_at
    FROM g47_impacts i INDEXED BY g53_thanks JOIN g47_entries e ON e.id=i.post
    WHERE i.actor=?1 AND i.thanked_at IS NOT NULL AND ${ghImpactVisible}
    ORDER BY i.thanked_at DESC, i.id LIMIT 80
  ),
  linked(id, root_id, ref) AS MATERIALIZED (
    SELECT * FROM by_member UNION ALL SELECT * FROM focus UNION ALL SELECT * FROM highlights
    UNION ALL SELECT * FROM received UNION ALL SELECT id,root_id,ref FROM thanked
  ),
  ordinary(id) AS MATERIALIZED (
    SELECT id FROM recent UNION SELECT id FROM mine UNION SELECT id FROM bookmarks
    UNION SELECT id FROM subscribed UNION SELECT id FROM conversations
  ),
  roots(id) AS MATERIALIZED (
    SELECT r.id FROM g47_entries r WHERE r.kind <> 'reply' AND ${ghVisible('r')}
      AND r.id IN (
        SELECT id FROM ordinary UNION SELECT id FROM watching UNION SELECT root_id FROM linked
        UNION SELECT id FROM shared UNION SELECT id FROM incoming
      )
  ),
  -- Authorize each source before expanding the window. Reserve the exact
  -- referenced reply as well as its root, independently of the reply cap.
  links(id, source, origin, target, practice) AS MATERIALIZED (
    SELECT q.id,src.id,original.id,src.reply_to,${ghPracticeIntent('q')}
    FROM roots chosen CROSS JOIN g47_entries q ${ghQuoteContext}
      AND q.id=chosen.id
  ),
  replies(id, root_id, ref, exact) AS (
    SELECT e.id, e.parent_id, e.reply_to, ${ghExactReply('e')} FROM g47_entries e
    WHERE e.parent_id IN (SELECT id FROM roots) AND ${ghVisible('e')}
    ORDER BY e.created_at DESC, e.rowid DESC LIMIT 600
  ),
  pinned(id) AS (
    -- Both inputs already check root visibility. Avoid expanding 'roots' again
    -- here, as SQLite limits the depth of nested views and subqueries.
    SELECT id FROM watching UNION SELECT root_id FROM linked
  ),
  priority(id, root_id, ref, exact) AS (
    SELECT e.id, e.parent_id, e.reply_to, ${ghExactReply('e')} FROM pinned p CROSS JOIN g47_entries e
    WHERE e.id IN (
      SELECT c.id FROM g47_entries c WHERE c.parent_id=p.id AND ${ghVisible('c')}
      ORDER BY c.created_at DESC, c.rowid DESC LIMIT 5
    )
  ),
  shown(id, root_id, ref, exact) AS MATERIALIZED (
    SELECT *,1 FROM linked UNION ALL SELECT * FROM replies UNION ALL SELECT * FROM priority
    -- An incoming effect or question can be old globally but still new to the person
    -- it addressed. Keep its exact ID even if the recipient never replied.
    UNION ALL SELECT c.entry, c.id, c.ref, 1 FROM conversations c
      JOIN g47_entries r ON r.id=c.id AND r.parent_id IS NULL
      WHERE ${ghExchangeIntent('c')} AND ${ghWindowVisible('r')}
  )
  SELECT e.id, e.author_id, e.topic, e.kind, e.body, e.intent, e.parent_id, e.reply_to,
    e.created_at, m.avatar, m.tag, m.created_at AS joined,
    e.quote_id IS NOT NULL AS has_quote, link.source AS quote_id,
    CASE WHEN ${ghEchoIntent('e')} THEN ${ghEchoVisible} ELSE 1 END AS echo_visible,
    CASE WHEN ${ghEffectIntent('e')} THEN ${ghEffectVisible} ELSE 1 END AS effect_visible,
    -- A direct response can be older than the snapshot's global reply window.
    -- Expose a boolean for visible replies, never an identity or popularity metric.
    CASE WHEN e.parent_id IS NULL THEN EXISTS (
      SELECT 1 FROM g47_entries peer INDEXED BY g47_thread
      WHERE peer.parent_id=e.id AND peer.author_id<>e.author_id
        AND peer.reply_to IS NULL AND ${ghVisible('peer')}
    ) END AS has_peer_reply,
    CASE WHEN e.parent_id IS NULL THEN (SELECT COUNT(*) FROM g47_entries child
      WHERE child.parent_id=e.id AND ${ghWindowVisible('child')}) END AS reply_count,
    s.post AS saved, i.kind AS impact, i.id AS impact_id, thanks.stamp AS thanked_at,
    w.post AS watched_root, e.rowid > w.after_entry AS after_watch
  FROM g47_entries e JOIN g47_members m ON m.id=e.author_id
    LEFT JOIN links link ON link.id=e.id
    LEFT JOIN g47_saved s ON s.post=e.id AND s.actor=?1
    LEFT JOIN g47_impacts i ON i.post=e.id AND i.actor=?1
    LEFT JOIN thanked thanks ON thanks.id=e.id
    LEFT JOIN g48_watch w ON w.post=COALESCE(e.parent_id,e.id) AND w.actor=?1
  WHERE e.id IN (
    SELECT id FROM roots
    -- Resolve the reply and any allowed target in a single traversal.
    -- Repeating 'shown' would cause SQLite to expand its whole CTE tree twice.
    UNION ALL SELECT CASE pos WHEN 0 THEN l.id WHEN 1 THEN t.id WHEN 2 THEN src.id
      WHEN 3 THEN prev.id ELSE COALESCE(answer.id,ancestor.id) END FROM shown l
      LEFT JOIN g47_entries t ON t.id=l.ref AND t.parent_id=l.root_id AND ${ghWindowVisible('t')}
        AND (t.author_id=?1 OR l.exact)
      -- A move may address an update that in turn credits an older reply.
      LEFT JOIN g47_entries src ON l.exact AND src.id=t.reply_to
        AND src.parent_id=l.root_id AND ${ghWindowVisible('src')}
      -- Answer -> check -> addressed reply -> the reply it referred to.
      LEFT JOIN g47_entries prev ON (t.intent='echoCheck' OR src.intent='echoCheck') AND prev.id=src.reply_to
        AND prev.parent_id=l.root_id AND ${ghWindowVisible('prev')}
      -- An effect on an answer adds one ancestor. Such a row cannot
      -- itself be a question, so it shares the answer's fifth result slot.
      LEFT JOIN g47_entries ancestor ON src.intent='echoCheck' AND ancestor.id=prev.reply_to
        AND ancestor.parent_id=l.root_id AND ${ghWindowVisible('ancestor')}
      LEFT JOIN g47_entries question ON l.exact AND question.id=l.id AND question.intent='echoCheck'
      LEFT JOIN g47_entries answer ON answer.reply_to=question.id AND answer.parent_id=l.root_id
        AND answer.intent IN ('echoConfirm','echoClarify') AND ${ghWindowVisible('answer')}
      CROSS JOIN (SELECT 0 AS pos UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3 UNION ALL SELECT 4)
    UNION ALL SELECT CASE pos WHEN 0 THEN l.source WHEN 1 THEN l.origin
      WHEN 2 THEN l.target ELSE dest.reply_to END FROM links l
      LEFT JOIN g47_entries dest ON l.practice AND dest.id=l.target AND dest.parent_id=l.origin
      CROSS JOIN (SELECT 0 AS pos UNION ALL SELECT 1 UNION ALL SELECT 2 UNION ALL SELECT 3)
  )
  ORDER BY e.created_at DESC, e.id`;

const ghPeople = `${ghScope}
  SELECT m.id, m.avatar, m.tag, m.created_at, f.id AS outbound, r.id AS inbound, r.created_at AS since,
    ${typeof meets88 === 'function' ? 'EXISTS(SELECT 1 FROM g88_talks t WHERE t.a=MIN(?1,m.id) AND t.b=MAX(?1,m.id))' : '0'} AS talk
  FROM g47_members m
    LEFT JOIN g47_follows f ON f.actor=?1 AND f.target=m.id
    LEFT JOIN g47_follows r ON r.target=?1 AND r.actor=m.id
  WHERE m.id IN (
    SELECT target FROM g47_follows WHERE actor=?1
    UNION SELECT actor FROM (SELECT actor FROM g47_follows WHERE target=?1
                             ORDER BY created_at DESC LIMIT 50)
    UNION SELECT ?2
    UNION SELECT value FROM json_each(?3)
    ${typeof meets88 === 'function' ? 'UNION SELECT b FROM g88_talks WHERE a=?1 UNION SELECT a FROM g88_talks WHERE b=?1' : ''}
  ) AND m.id NOT IN (SELECT person FROM excluded)`;

const ghReceived = `SELECT received.*, m.tag, m.avatar, m.created_at AS joined
  FROM (SELECT i.id, i.actor, i.post, i.kind, i.created_at, i.thanked_at ${ghIncomingImpacts}) received
  JOIN g47_members m ON m.id=received.actor`;

// A quoted or bookmarked fragment can reach the snapshot by a different
// route than the normal reply window. Never reconstruct it from a sibling.
function ghEchoResolved(row, byId) {
  const check = row.intent === 'echoCheck' ? row : byId.get(row.reply_to);
  const original = check && byId.get(check.reply_to ?? check.parent_id);
  return row.echo_visible && check?.echo_visible && original &&
    (original.reply_to == null || byId.has(original.reply_to));
}

// Scoped history is independent of the front page. Never cache a previous
// response on the device: each read resolves fresh permissions and exact IDs.
// A small stack preserves a conversation opened from a profile or bookmark.
const historySize92 = 96;
const historyReadable92 = `${ghVisible('e')} AND ${ghRootReadable}`;
const historyAuthor92 = `${historyReadable92}
  AND (e.reply_to IS NULL OR EXISTS (SELECT 1 FROM g47_entries t
    WHERE t.id=e.reply_to AND t.parent_id=e.parent_id AND ${ghVisible('t')}))`;

async function history92(db, viewer, params) {
  const request = params.get('history92');
  const pages = {}, ids = new Set(), people = new Set(), queries = [], apply = [];
  if (!request) return { pages, ids, people };
  if (request.length > 3600) ghFail('gh_invalid');
  let stack;
  try { stack = JSON.parse(request); } catch { ghFail('gh_invalid'); }
  if (!Array.isArray(stack) || stack.length > 4) ghFail('gh_invalid');
  const read = (sql, args, use) => {
    queries.push(db.prepare(sql).bind(viewer,...args));
    apply.push(use);
  };
  // The timestamp and UUID are ordering bounds only. They grant no access.
  function page(out, name, from, condition, args, clock, cursor) {
    let bound = '';
    if (cursor != null) {
      if (!Array.isArray(cursor) || cursor.length!==2 || !Number.isSafeInteger(cursor[0])) ghFail('gh_invalid');
      const n = args.length+2;
      bound = `AND (${clock}, e.id) < (?${n}, ?${n+1})`;
      args = [...args,cursor[0],ghId(cursor[1])];
    }
    read(`${ghScope} SELECT e.id,e.parent_id,e.reply_to,${clock} AS stamp FROM ${from}
      WHERE ${condition} ${bound} ORDER BY ${clock} DESC,e.id DESC LIMIT ${historySize92+1}`, args, rows => {
      const items = rows.slice(0,historySize92), last = items.at(-1);
      for (const row of items) {
        ids.add(row.id);
        if (row.reply_to) ids.add(row.reply_to);
      }
      out[name]={ids:items.map(r=>r.id),after:cursor?.[1] ?? null,
        next:rows.length>items.length?[last.stamp,last.id]:null};
    });
  }
  for (const item of stack) {
    if (!item || typeof item.key!=='string' || item.key.length>48 || Object.hasOwn(pages,item.key)) ghFail('gh_invalid');
    const key=item.key;
    const out = {};
    if (['saved','savedPosts94','savedReplies94'].includes(key)) {
      // Filter before paginating so older replies remain reachable even
      // when every item in the first page of bookmarks is a root.
      const type=key==='savedPosts94'?' AND e.parent_id IS NULL':
        key==='savedReplies94'?' AND e.parent_id IS NOT NULL':'';
      page(out,'items','g47_saved s JOIN g47_entries e ON s.post=e.id',
        `s.actor=?1 AND ${historyReadable92}${type}`,[],'s.created_at',item.items);
    } else if(key==='discover'){
      // Page people, not replies. A single busy thread cannot use up
      // the page. Visibility applies before ranking and again at rendering.
      const cursor=item.voices;
      if(cursor!=null && (!Array.isArray(cursor)||cursor.length!==2||
          !Number.isSafeInteger(cursor[0])))ghFail('gh_invalid');
      const bound=cursor==null?'':'HAVING (MAX(stamp),author_id)<(?3,?4)';
      const args=[Date.now()-30*86400000];
      if(cursor!=null)args.push(cursor[0],ghId(cursor[1]));
      read(`${ghScope}, eligible AS MATERIALIZED (
        SELECT e.id,e.author_id,e.parent_id,e.reply_to,t.author_id AS partner,e.created_at AS stamp
        FROM g47_entries e JOIN g47_entries t ON t.id=COALESCE(e.reply_to,e.parent_id)
        WHERE e.parent_id IS NOT NULL AND e.author_id<>?1 AND e.author_id<>t.author_id
          AND e.created_at>=?2 AND ${historyReadable92} AND ${ghVisible('t')}
          AND NOT EXISTS (SELECT 1 FROM g47_blocks b
            WHERE (b.actor=e.author_id AND b.target=t.author_id) OR (b.target=e.author_id AND b.actor=t.author_id))
      ), speakers AS MATERIALIZED (
        SELECT author_id,MAX(stamp) AS latest,COUNT(*) AS turns FROM eligible
        GROUP BY author_id ${bound} ORDER BY latest DESC,author_id DESC LIMIT 13
      ), choices AS MATERIALIZED (
        SELECT e.*,s.latest,s.turns,
          ROW_NUMBER() OVER (PARTITION BY e.author_id ORDER BY stamp DESC,id DESC) AS pos
        FROM speakers s JOIN eligible e ON e.author_id=s.author_id
      ), samples AS MATERIALIZED (
        SELECT a.author_id,a.latest,a.turns,a.id,
          (SELECT b.id FROM choices b WHERE b.author_id=a.author_id
           AND b.partner<>a.partner AND b.parent_id<>a.parent_id ORDER BY b.pos LIMIT 1) AS second,
          (SELECT b.id FROM choices b WHERE b.author_id=a.author_id AND b.partner<>a.partner
            ORDER BY b.pos LIMIT 1) AS other,
          (SELECT b.id FROM choices b WHERE b.author_id=a.author_id AND b.parent_id<>a.parent_id
            ORDER BY b.pos LIMIT 1) AS thread
        FROM choices a WHERE a.pos=1
      )
      SELECT e.* FROM samples s JOIN choices e ON s.author_id=e.author_id
      WHERE e.id IN (s.id,s.second,COALESCE(s.second,s.other),COALESCE(s.second,s.thread))
      ORDER BY s.latest DESC,s.author_id DESC,e.pos`,args,rows=>{
        const speakers=[...new Set(rows.map(row=>row.author_id))];
        const page=new Set(speakers.slice(0,12));
        const selected=rows.filter(row=>page.has(row.author_id));
        const last=selected.at(-1);
        for(const row of selected){
          ids.add(row.id);
          if(row.reply_to)ids.add(row.reply_to);
        }
        // Only IDs of public replies. Do not expose per-person counts.
        out.voices={ids:selected.map(r=>r.id),
          quiet:selected.filter(r=>r.turns<=2).map(r=>r.id),
          next:speakers.length>page.size?[last.latest,last.author_id]:null};
      });
    } else if(key.startsWith('person:')) {
      const person = ghId(key.slice(7));
      people.add(person);
      const mine = `e.author_id=?2 AND ${historyAuthor92}`;
      read(`${ghScope} SELECT e.topic,COUNT(*) AS n,COUNT(e.parent_id) AS answers
        FROM g47_entries e WHERE ${mine} GROUP BY e.topic ORDER BY n DESC,e.topic`,[person],rows=>{
          out.topics=rows.map(r=>r.topic);
          out.postCount=rows.reduce((n,r)=>n+r.n-r.answers,0);
          out.replyCount=rows.reduce((n,r)=>n+r.answers,0);
        });
      page(out,'posts','g47_entries e',mine+' AND e.parent_id IS NULL',[person],'e.created_at',item.posts);
      page(out,'answers','g47_entries e',mine+' AND e.parent_id IS NOT NULL',[person],'e.created_at',item.answers);
      // Reserve an actual exchange in both directions, even for a prolific
      // speaker. The client still checks every edge before showing a quote.
      read(`${ghScope} SELECT e.id,t.id AS prompt,x.id AS answer FROM g47_entries e
        JOIN g47_entries t ON t.id=COALESCE(e.reply_to,e.parent_id)
        LEFT JOIN g47_entries x ON x.id=(SELECT a.id FROM g47_entries a WHERE a.reply_to=e.id
          AND a.author_id=t.author_id AND a.parent_id=e.parent_id AND ${ghVisible('a')}
          ORDER BY a.created_at DESC,a.id DESC LIMIT 1)
        WHERE e.author_id=?2 AND t.author_id<>?2 AND ${historyReadable92} AND ${ghVisible('t')}
        ORDER BY e.created_at DESC,e.id DESC LIMIT 12`,[person],rows=>{
          for (const r of rows) {
            ids.add(r.id);ids.add(r.prompt);if(r.answer)ids.add(r.answer);
          }
        });
      // Keep explicit, self-authored changes of mind and shared turns
      // discoverable when newer replies have pushed them off the first page.
      read(`${ghScope}, ranked AS (
        SELECT e.id,t.id AS prompt,ROW_NUMBER() OVER (PARTITION BY
          CASE WHEN e.author_id=?1 OR t.author_id=?1 THEN 'shared' ELSE e.intent END
          ORDER BY e.created_at DESC,e.id DESC) AS n
        FROM g47_entries e JOIN g47_entries t ON t.id=COALESCE(e.reply_to,e.parent_id)
        WHERE ((e.author_id=?2 AND (e.intent IN ('rethink','changed','disagree','support','relate')
          OR t.author_id=?1)) OR (e.author_id=?1 AND t.author_id=?2))
          AND ${historyReadable92} AND ${ghVisible('t')}
      ) SELECT id,prompt FROM ranked WHERE n<=3`,[person],rows=>{
        for(const r of rows){ids.add(r.id);ids.add(r.prompt);}
      });
    } else if(key.startsWith('thread:')) {
      const root=ghId(key.slice(7));
      ids.add(root);
      const anchor=item.anchor ? ghId(item.anchor) : root;
      const replies=`e.parent_id=?2 AND ${historyReadable92}`;
      read(`${ghScope} SELECT COUNT(*) AS n FROM g47_entries e WHERE ${replies}`,[root],rows=>{out.total=rows[0].n;});
      // Show a deep-linked reply once, on the first page. The bound below
      // excludes it on later pages, even if many newer replies were added.
      page(out,'items','g47_entries e',replies+' AND e.id<>?3',[root,anchor],'e.created_at',item.items);
      if(anchor!==root) {
        read(`${ghScope} SELECT e.id,e.reply_to FROM g47_entries e WHERE e.id=?3 AND ${replies}`,
          [root,anchor],rows=>{
            if(!rows.length)return;
            ids.add(anchor);
            if(rows[0].reply_to)ids.add(rows[0].reply_to);
            if(!item.items)out.items.ids.push(anchor);
          });
      }
    } else ghFail('gh_invalid');
    pages[key]=out;
  }
  if(queries.length) (await db.batch(queries)).forEach((r,i)=>apply[i](r.results));
  return { pages, ids, people };
}

async function ghSnapshot(db, me, params) {
  const person = ghFocus(params, 'person');
  const post = ghFocus(params, 'post');
  const archive = await history92(db,me.id,params);
  const [feed, people, blocks, received] = await db.batch([
    db.prepare(typeof extraWindow72 === 'function' ? extraWindow72(ghFeed) : ghFeed).bind(me.id, person, post, JSON.stringify([...archive.ids])),
    db.prepare(ghPeople).bind(me.id, person === me.id ? null : person, JSON.stringify([...archive.people].filter(p=>p!==me.id))),
    db.prepare(`SELECT m.id, m.avatar, m.tag, m.created_at FROM g47_blocks b
                JOIN g47_members m ON b.target=m.id WHERE b.actor=?`).bind(me.id),
    db.prepare(ghReceived).bind(me.id),
  ]);
  const members = new Map();
  const byId = new Map(feed.results.map(row => [row.id, row]));
  const following = [], mutual = [], talks = [], saved = [], watched = [], activity = [];
  const myImpacts = {};
  const addActor = (id, row) => {
    if (id !== me.id) members.set(id, ghProfile({ ...row, id, created_at: row.joined }));
  };
  const posts = feed.results.map(row => {
    addActor(row.author_id, row);
    if (row.saved) saved.push(row.id);
    if (row.id === row.watched_root) watched.push(row.id);
    if (row.impact) myImpacts[(row.parent_id ? 'reply:' : 'post:') + row.id] = row.impact;
    if (row.impact && row.thanked_at != null) {
      activity.push({ id: row.impact_id, kind: 'thanks', actor: row.author_id, post: row.id,
                      effect: row.impact, created_at: ghDate(row.thanked_at) });
    }
    const source = byId.get(row.quote_id);
    const linked = source && byId.has(source.parent_id ?? source.id);
    if (linked && source.author_id === me.id && row.author_id !== me.id) {
      activity.push({ id: row.id, kind: 'quote', actor: row.author_id, post: row.id,
                      created_at: ghDate(row.created_at) });
    }
    const target = byId.get(row.reply_to ?? row.parent_id);
    const detached = (ghEchoes.has(row.intent) && !ghEchoResolved(row, byId)) ||
      (ghEffects.has(row.intent) && (!row.effect_visible || !target ||
        (target.reply_to != null && !byId.has(target.reply_to)) ||
        (ghEchoes.has(target.intent) && !ghEchoResolved(target, byId))));
    const missing = detached ||
      (row.reply_to != null && (!target || target.parent_id !== row.parent_id));
    const addressed = !missing && target?.author_id === me.id;
    // A watch can surface ordinary replies. It must not turn a severed
    // exchange back into a conversation alert when its participants detach.
    if (row.parent_id && row.author_id !== me.id && !detached && (addressed || row.after_watch)) {
      const update = ghUpdates.has(row.intent) && byId.get(row.parent_id)?.author_id === row.author_id;
      const kind = update ? 'update' : addressed ? 'reply' : 'watch';
      activity.push({ id: row.id, kind, actor: row.author_id, post: row.id,
                      created_at: ghDate(row.created_at) });
    }
    return {
      id: row.id, author_id: row.author_id, topic: row.topic, kind: row.kind,
      body: row.body, intent: row.intent, created_at: ghDate(row.created_at),
      parent_id: row.parent_id, helpful: 0, voted: false,
      ...(row.parent_id === null ? {has_peer_reply: !!row.has_peer_reply,reply_count:row.reply_count} : {}),
      ...(linked ? { quote_id: source.id } : row.has_quote ? { quote_unavailable: true } : {}),
      ...(missing ? { reply_target_unavailable: true } : { reply_to: row.reply_to }),
    };
  });
  for (const member of people.results) {
    members.set(member.id, ghProfile(member));
    if (member.outbound) following.push(member.id);
    if (member.outbound && member.inbound) mutual.push(member.id);
    if (member.talk) talks.push(member.id);
    if (member.inbound) {
      activity.push({ id: member.inbound, kind: 'follow', actor: member.id, post: null,
                      created_at: ghDate(member.since) });
    }
  }
  for (const item of received.results) {
    if (!byId.has(item.post)) continue;
    addActor(item.actor, item);
    // The entry author receives the exact reaction. Never attach received
    // reactions to public rows, watched threads or profile projections.
    activity.push({ id: item.id, kind: 'impact', actor: item.actor, post: item.post,
                    effect: item.kind, thanked: item.thanked_at != null, created_at: ghDate(item.created_at) });
  }
  activity.sort((a, b) => b.created_at.localeCompare(a.created_at));
  for(const view of Object.values(archive.pages)){
    if(view.voices){
      for(const field of ['ids','quiet'])view.voices[field]=view.voices[field].filter(id=>byId.has(id));
    }
    for(const field of ['posts','answers','items']){
      if(view[field])view[field].ids=view[field].ids.filter(id=>byId.has(id));
    }
  }
  return {
    history92:archive.pages,
    signedIn: true, me: ghProfile(me), members: [...members.values()],
    blocked: blocks.results.map(ghProfile), post_intents: true, posts,
    following, mutual, ...(talks.length ? { talks } : {}), saved, watched, activity: activity.slice(0, 80),
    hasUnreadDirect: mutual.length + talks.length > 0 && typeof dmUnread === 'function' ? await dmUnread(db, me.id) : false,
    seenAt: me.seen_at === null ? null : ghDate(me.seen_at),
    my_impacts: myImpacts, impact_summary: [...new Set(received.results.map(row => row.kind))],
  };
}

// A move is an immutable public reply. Compare only the same author's
// nonwithdrawn choices on the exact addressed entry, never the whole thread.
// Both the insert and the conflict classification run in one D1 transaction.
const ghMoveContext = `${ghScope},
  proposal(topic,body,intent,parent,ref) AS (VALUES(?,?,?,?,?)),
  eligible AS (
    SELECT draft.*, src.created_at AS target_time, prev.intent AS last_choice,
      prev.created_at AS last_time
    FROM proposal draft
    JOIN g47_entries root ON root.id=draft.parent
    JOIN g47_entries src ON src.id=COALESCE(draft.ref,draft.parent)
    LEFT JOIN g47_entries prev ON prev.id=(
      SELECT p.id FROM g47_entries p INDEXED BY g47_author_entries
      WHERE p.author_id=?1 AND p.parent_id=draft.parent AND p.reply_to IS draft.ref
        AND p.body IS NOT NULL ${typeof context72==='function'?'AND p.moderated=0':''} AND ${ghMoveIntent('p')}
      ORDER BY p.created_at DESC, p.rowid DESC LIMIT 1
    )
    WHERE root.parent_id IS NULL AND root.topic=draft.topic AND ${ghVisible('root')}
      AND src.topic=draft.topic AND src.author_id<>?1 AND src.body<>draft.body
      AND ${ghVisible('src')} AND ${ghQuoteTarget}
      AND ((draft.ref IS NULL AND root.intent IS NOT 'listen') OR
           (src.parent_id=root.id AND src.kind='reply' AND NOT COALESCE(${ghMoveIntent('src')},0)))
  )`;
const ghReplyQuota = `SELECT count(*) FROM g47_entries WHERE author_id=?
    AND created_at>? AND parent_id IS NOT NULL`;
const ghPostQuota = `SELECT count(*) FROM g47_entries WHERE author_id=?
    AND created_at>? AND parent_id IS NULL`;
const ghInsertMove = `${ghMoveContext}
  INSERT INTO g47_entries(id,author_id,topic,kind,body,intent,parent_id,reply_to,created_at)
  SELECT ?,?1,topic,'reply',body,intent,parent,ref,
    MAX(?,target_time+1,COALESCE(last_time,0)+1)
  FROM eligible WHERE intent IS NOT last_choice AND (${ghReplyQuota}) < ?
  ON CONFLICT(id) DO NOTHING`;
const ghSameMove = `${ghMoveContext} SELECT 1 FROM eligible WHERE intent=last_choice`;

// Test eligibility and classify races within the same D1 transaction. Each
// actor has one active check per target and the original speaker has one
// active answer per check, irrespective of the chosen kind of answer.
const ghEchoContext = `${ghScope},
  proposal(topic,body,intent,parent,ref) AS (VALUES(?,?,?,?,?)),
  eligible AS (
    SELECT draft.*, src.created_at AS target_time, EXISTS (
      SELECT 1 FROM g47_entries p INDEXED BY g47_author_entries
      WHERE p.author_id=?1 AND p.parent_id=draft.parent AND p.reply_to IS draft.ref
        AND p.body IS NOT NULL ${typeof context72==='function'?'AND p.moderated=0':''} AND ${ghEchoIntent('p')}
        AND (p.intent='echoCheck')=(draft.intent='echoCheck')
    ) AS duplicate
    FROM proposal draft
    JOIN g47_entries root ON root.id=draft.parent
    JOIN g47_entries src ON src.id=COALESCE(draft.ref,draft.parent)
    JOIN g47_entries original ON original.id=CASE WHEN draft.intent='echoCheck'
      THEN src.id ELSE COALESCE(src.reply_to,src.parent_id) END
    WHERE draft.topic=root.topic AND src.topic=root.topic AND src.author_id<>?1
      AND (draft.ref IS NULL OR (src.parent_id=root.id AND src.kind='reply'))
      AND draft.body NOT IN (src.body,original.body)
      AND (draft.intent='echoCheck' OR (src.intent='echoCheck' AND original.author_id=?1
           AND src.created_at>original.created_at))
      AND ${ghEchoTarget} AND ${ghSharedReadable('src', 'original.author_id')}
  )`;
const ghInsertExchange = context => `${context}
  INSERT INTO g47_entries(id,author_id,topic,kind,body,intent,parent_id,reply_to,created_at)
  SELECT ?,?1,topic,'reply',body,intent,parent,ref,MAX(?,target_time+1)
  FROM eligible WHERE NOT duplicate AND (${ghReplyQuota}) < ?
  ON CONFLICT(id) DO NOTHING`;
const ghInsertEcho = ghInsertExchange(ghEchoContext);
const ghSameEcho = `${ghEchoContext} SELECT 1 FROM eligible WHERE duplicate`;

// Reserve one active public effect per author and exact addressee across
// all five intents. Re-check any earlier understanding exchange at write time.
const ghEffectContext = `${ghScope},
  proposal(author_id,topic,body,intent,parent,ref) AS (VALUES(?1,?,?,?,?,?)),
  eligible AS (
    SELECT src.*, original.created_at AS target_time, EXISTS (
      SELECT 1 FROM g47_entries p INDEXED BY g47_author_entries
      WHERE p.author_id=?1 AND p.parent_id=src.parent AND p.reply_to IS src.ref
        AND p.body IS NOT NULL ${typeof context72==='function'?'AND p.moderated=0':''} AND ${ghEffectIntent('p')}
    ) AS duplicate
    FROM proposal src
    JOIN g47_entries root ON root.id=src.parent
    JOIN g47_entries original ON original.id=COALESCE(src.ref,src.parent)
    JOIN g47_entries e ON e.id=original.id
    WHERE src.topic=root.topic AND original.author_id<>?1 AND original.body<>src.body
      AND (src.ref IS NULL OR original.parent_id=root.id) AND ${ghEffectTarget}
      AND CASE WHEN ${ghEchoIntent('e')} THEN ${ghEchoVisible} ELSE 1 END
  )`;
const ghInsertEffect = ghInsertExchange(ghEffectContext);
const ghSameEffect = `${ghEffectContext} SELECT 1 FROM eligible WHERE duplicate`;

// The source, chronology, text independence and daily post quota are all
// checked by the same write. No snapshot of the proposal is stored.
const ghInsertPractice = `${ghScope}
  INSERT INTO g47_entries(id,author_id,topic,kind,body,intent,quote_id,created_at)
  SELECT ?,?1,?,'story',?,?,src.id,MAX(?,src.created_at+1)
  FROM g47_entries src JOIN g47_entries original ON original.id=src.parent_id
  WHERE src.id=? AND src.quote_id IS NULL AND original.parent_id IS NULL
    AND src.body NOT IN (?,?) AND ${ghVisible('src')} AND ${ghVisible('original')}
    AND ${ghPracticeSource('?1')} AND (${ghPostQuota}) < ?
  ON CONFLICT(id) DO NOTHING`;

async function ghPublish(db, user, input, now) {
  const id = ghId(input.id);
  let text = ghText(input.body);
  const { kind, topic } = input;
  const intent = input.intent ?? null;
  const parent = input.parent == null ? null : ghId(input.parent);
  const reply = input.replyTo == null ? null : ghId(input.replyTo);
  const quote = input.quoteId == null ? null : ghId(input.quoteId);
  if (quote && (kind !== 'story' || quote === id || intent === 'invite')) ghFail('gh_invalid');
  // An author update shares reply limits and storage, with stricter thread checks.
  const update = kind === 'reply' && ghUpdates.has(intent);
  const move = kind === 'reply' && ghMoves.has(intent);
  const echo = kind === 'reply' && ghEchoes.has(intent);
  const effect = kind === 'reply' && ghEffects.has(intent);
  const practice = kind === 'story' && quote && ghPractices.has(intent);
  if ((effect || echo) && ([...text].length < 6 || [...text].length > 600)) ghFail('gh_invalid');
  if (move && [...text].length < 6) ghFail('gh_invalid');
  const intents = kind === 'reply' ? ghReplyStyles : ghIntents;
  if (!ghTopics.has(topic) || !['ask', 'story', 'reply'].includes(kind) ||
      (intent !== null && !update && !move && !echo && !effect && !practice && !intents.has(intent)) ||
      (kind === 'reply' ? !parent : parent || reply)) ghFail('gh_invalid');
  const limit = parent ? 180 : 45;
  const quota = parent ? ghReplyQuota : ghPostQuota;
  let created, conflict;
  if (practice) {
    const parts = ghPracticeParts(text);
    text = parts.join('\n\n');
    created = await db.prepare(ghInsertPractice)
      .bind(user, id, topic, text, intent, now, quote, ...parts, user, now - ghDay, limit).run();
  } else if (move || echo || effect) {
    const [check, insert] = effect ? [ghSameEffect, ghInsertEffect] :
      echo ? [ghSameEcho, ghInsertEcho] : [ghSameMove, ghInsertMove];
    const args = [user, topic, text, intent, parent, reply];
    [conflict, created] = await db.batch([
      db.prepare(check).bind(...args),
      db.prepare(insert).bind(...args, id, now, user, now - ghDay, limit),
    ]);
  } else {
    // Check visibility, the thread edge and the quota inside the INSERT itself.
    // Keep chronology strict even if two replies arrive in the same millisecond.
    created = await db.prepare(`${ghScope}
      INSERT INTO g47_entries (id, author_id, topic, kind, body, intent, parent_id, reply_to, quote_id, created_at)
      SELECT ?,?,?,?,?,?,?,?,?,MAX(?,1 + COALESCE((
        SELECT MAX(created_at) FROM g47_entries WHERE id IN (?,?,?)
      ),0))
      WHERE (${quota}) < ?
        AND (? IS NULL OR EXISTS (
          SELECT 1 FROM g47_entries root WHERE root.id=? AND root.parent_id IS NULL
            AND root.topic=? AND ${ghVisible('root')}
            ${update ? 'AND root.author_id=?1' : ''}
        ))
        AND (? IS NULL OR EXISTS (
          SELECT 1 FROM g47_entries target WHERE target.id=? AND target.parent_id=?
            AND target.kind='reply' AND target.topic=? AND ${ghVisible('target')}
            ${update ? 'AND target.author_id<>?1' : ''}
        ))
        AND (? IS NULL OR EXISTS (
          SELECT 1 FROM g47_entries src
          JOIN g47_entries original ON original.id=COALESCE(src.parent_id,src.id)
          WHERE src.id=? AND src.author_id<>?1
            AND src.quote_id IS NULL AND src.body<>? AND original.parent_id IS NULL
            AND ${ghVisible('src')} AND ${ghVisible('original')} AND ${ghQuoteTarget}
        ))
      ON CONFLICT (id) DO NOTHING`).bind(
        user, id, user, topic, kind, text, intent, parent, reply, quote, now, parent, reply, quote,
        user, now - ghDay, limit, parent, parent, topic, reply, reply, parent, topic, quote, quote, text,
      ).run();
  }
  if (created.meta.changes) return id;
  const old = await db.prepare(`SELECT topic, kind, body, intent, parent_id, reply_to, quote_id
    FROM g47_entries WHERE id=? AND author_id=?`).bind(id, user).first();
  if (old) {
    if (old.topic === topic && old.kind === kind && old.body === text &&
        old.intent === intent && old.parent_id === parent && old.reply_to === reply && old.quote_id === quote) return id;
    ghFail('gh_invalid', 409);
  }
  if (conflict?.results.length) ghFail(move ? 'gh_same_move' : 'gh_duplicate', 409);
  const recent = await db.prepare('SELECT (' + quota + ') AS n').bind(user, now - ghDay).first();
  if (recent.n >= limit) ghFail('gh_limit', 429);
  ghFail('gh_missing', 404);
}

async function ghRelationship(db, user, input, now, tx) {
  const run=steps=>tx?tx.commit(steps):db.batch(steps);
  const member = ghId(input.member);
  if (member === user || typeof input.enabled !== 'boolean') ghFail('gh_invalid');
  if (input.op === 'block') {
    if (!input.enabled) {
      await db.prepare('DELETE FROM g47_blocks WHERE actor=? AND target=?').bind(user, member).run();
      return;
    }
    // Removing both edges invalidates any prior message requests, even if
    // both people later choose to follow each other again.
    const [exists] = await run([
      db.prepare('SELECT id FROM g47_members WHERE id=?').bind(member),
      db.prepare(`INSERT INTO g47_blocks(actor, target)
                  SELECT ?,id FROM g47_members WHERE id=? ON CONFLICT DO NOTHING`).bind(user, member),
      db.prepare(`DELETE FROM g47_follows WHERE (actor=? AND target=?) OR (actor=? AND target=?)`)
        .bind(user, member, member, user),
      db.prepare(`DELETE FROM g48_watch WHERE actor IN (?,?) AND EXISTS (
        SELECT 1 FROM g47_entries e WHERE e.id=g48_watch.post
          AND e.author_id IN (?,?) AND e.author_id<>g48_watch.actor
      )`).bind(user, member, user, member),
    ]);
    if (!exists.results.length) ghFail('gh_missing', 404);
    return;
  }
  if (!input.enabled) {
    await run([db.prepare('DELETE FROM g47_follows WHERE actor=? AND target=?').bind(user, member)]);
    return;
  }
  const inserted = await db.prepare(`${ghScope}
    INSERT INTO g47_follows(id, actor, target, created_at)
    SELECT ?,?,id,? FROM g47_members
    WHERE id=? AND id NOT IN (SELECT person FROM excluded)
    ON CONFLICT(actor,target) DO NOTHING`).bind(user, crypto.randomUUID(), user, now, member).run();
  if (!inserted.meta.changes &&
      !await db.prepare('SELECT id FROM g47_follows WHERE actor=? AND target=?').bind(user, member).first()) {
    ghFail('gh_missing', 404);
  }
}

async function ghWatch(db, user, input) {
  const post = ghId(input.post);
  if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
  const root = `FROM g47_entries e WHERE e.id=? AND e.parent_id IS NULL AND ${ghVisible('e')}`;
  // Entries are append-only (withdrawals retain the row). Take the watermark
  // inside the insert so a concurrent reply is unambiguously before or after
  // this watch, even when the requests share a timestamp. Retries preserve it.
  const change = input.enabled
    ? db.prepare(`${ghScope}
        INSERT INTO g48_watch(actor,post,after_entry)
        SELECT ?, e.id, (SELECT COALESCE(MAX(rowid),0) FROM g47_entries) ${root}
          AND (SELECT COUNT(*) FROM g48_watch WHERE actor=?) < 80
        ON CONFLICT(actor,post) DO NOTHING`).bind(user, user, post, user)
    : db.prepare(`DELETE FROM g48_watch WHERE actor=? AND post=?`).bind(user, post);
  const [, status] = await db.batch([
    change,
    db.prepare(`${ghScope}
      SELECT EXISTS (SELECT 1 ${root}) AS readable,
        EXISTS (SELECT 1 FROM g48_watch WHERE actor=? AND post=?) AS watching`)
      .bind(user, post, user, post),
  ]);
  if (!status.results[0].readable) ghFail('gh_missing', 404);
  if (input.enabled && !status.results[0].watching) ghFail('gh_limit', 429);
}

// A reaction ID is single-use across changes of kind, including a change
// away and back. Match the exact ID and verify authorship inside one write,
// so stale requests cannot thank a newer reaction. A retry never bumps time.
const ghThankUpdate = `UPDATE g47_impacts AS i
  SET thanked_at=CASE WHEN ? THEN COALESCE(i.thanked_at,?) ELSE NULL END
  WHERE i.id=? AND EXISTS (
    SELECT 1 FROM g47_entries e WHERE e.id=i.post AND e.author_id=? AND ${ghImpactVisible}
  )`;

async function ghThank(db, user, input, now) {
  if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
  const impact = ghId(input.impact);
  const result = await db.prepare(ghThankUpdate).bind(input.enabled ? 1 : 0, now, impact, user).run();
  if (!result.meta.changes) ghFail('gh_missing', 404);
}

async function ghEntryAction(db, user, input, now, tx) {
  const run=steps=>tx?tx.commit(steps):db.batch(steps);
  const post = ghId(input.post);
  if (input.op === 'unlink') {
    // The source author can permanently remove attribution without editing
    // anyone else's text. Keep the ID privately so publish retries stay safe.
    const [result] = await run([db.prepare(`UPDATE g47_entries SET quote_hidden=1
      WHERE id=? AND parent_id IS NULL AND kind='story' AND EXISTS (
        SELECT 1 FROM g47_entries src WHERE src.id=g47_entries.quote_id AND src.author_id=?
      )`).bind(post, user)]);
    if (!result.meta.changes) ghFail('gh_missing', 404);
    return;
  }
  if (input.op === 'withdraw') {
    const [result] = await run([
      db.prepare(`UPDATE g47_entries SET body=NULL, intent=NULL
        WHERE id=? AND author_id=?`).bind(post, user),
      db.prepare(`DELETE FROM g48_watch WHERE post=? AND EXISTS (
        SELECT 1 FROM g47_entries WHERE id=? AND author_id=? AND body IS NULL
      )`).bind(post, post, user),
    ]);
    if (!result.meta.changes) ghFail('gh_missing', 404);
    return;
  }
  const valid = `FROM g47_entries e WHERE e.id=? AND ${ghVisible('e')} AND ${ghRootReadable}`;
  let result;
  if (input.op === 'save') {
    if (typeof input.enabled !== 'boolean') ghFail('gh_invalid');
    if (!input.enabled) {
      await db.prepare('DELETE FROM g47_saved WHERE actor=? AND post=?').bind(user, post).run();
      return;
    }
    result = await db.prepare(`${ghScope} INSERT INTO g47_saved(actor, post, created_at)
      SELECT ?, e.id, ? ${valid}
      ON CONFLICT(actor, post) DO UPDATE SET created_at=g47_saved.created_at`)
      .bind(user, user, now, post).run();
  } else if (input.op === 'impact') {
    if (input.kind === null) {
      await db.prepare('DELETE FROM g47_impacts WHERE actor=? AND post=?').bind(user, post).run();
      return;
    }
    if (!ghKinds.has(input.kind)) ghFail('gh_invalid');
    result = await db.prepare(`${ghScope} INSERT INTO g47_impacts(id,actor,post,kind,created_at)
      SELECT ?, ?, e.id, ?, ? ${valid} AND e.author_id<>?
      ON CONFLICT(actor, post) DO UPDATE SET
        id=CASE WHEN g47_impacts.kind=excluded.kind THEN g47_impacts.id ELSE excluded.id END,
        thanked_at=CASE WHEN g47_impacts.kind=excluded.kind THEN g47_impacts.thanked_at ELSE NULL END,
        created_at=CASE WHEN g47_impacts.kind=excluded.kind THEN g47_impacts.created_at ELSE excluded.created_at END,
        kind=excluded.kind`)
      .bind(user, crypto.randomUUID(), user, input.kind, now, post, user).run();
  } else {
    if (!['abuse', 'privacy', 'spam'].includes(input.reason)) ghFail('gh_invalid');
    const count = 'SELECT COUNT(*) FROM g47_reports WHERE actor=? AND created_at>?';
    [result] = await db.batch([
      db.prepare(`${ghScope} INSERT INTO g47_reports(actor, post, reason, created_at)
        SELECT ?, e.id, ?, ? ${valid} AND e.author_id<>? AND (${count}) < 30
        ON CONFLICT(actor,post) DO NOTHING`)
        .bind(user, user, input.reason, now, post, user, user, now - ghDay),
      db.prepare(`DELETE FROM g48_watch WHERE actor=? AND post=? AND EXISTS (
        SELECT 1 FROM g47_reports WHERE actor=? AND post=?
      )`).bind(user, post, user, post),
    ]);
    if (!result.meta.changes) {
      const state = await db.prepare(`SELECT EXISTS(
          SELECT 1 FROM g47_reports WHERE actor=? AND post=?
        ) AS duplicate, (${count}) AS recent`).bind(user, post, user, now - ghDay).first();
      if (state.duplicate) ghFail('gh_duplicate', 409);
      if (state.recent >= 30) ghFail('gh_limit', 429);
    }
  }
  if (!result.meta.changes) ghFail('gh_missing', 404);
}

export async function social(request, env) {
  try {
    const db = env.DB;
    if (request.method === 'GET') {
      ghRead(request);
      if (!env.accountKey) {
        return ghReply({ signedIn: false });
      }
      const me = await ghActor(request, env);
      if(typeof context72==='function'){
        if(!me)return ghReply({signedIn:true,me:null,extended72:true});
        // Taken before the read, so a write that lands in between is seen next.
        const {same,tide,rooms}=await readTide86(request,env,me,Date.now());
        if(same)return ghReply({signedIn:true,same:true,...rooms});
        return ghReply({...await feed72(env,me,new URL(request.url).searchParams),tide,...rooms});
      }
      return ghReply(me ? await ghSnapshot(db, me, new URL(request.url).searchParams) : { signedIn: true, me: null });
    }
    const input = await ghPayload(request,typeof context72==='function'&&!!env.accountKey);
    const now = Date.now();
    if (input.op === 'join') {
      await ghJoin(env, input, now);
      return ghReply({ ok: true });
    }
    const me = await ghActor(request, env);
    if (!me || input.viewer !== me.id) ghFail('gh_session', 403);
    if(typeof context72==='function')return await mutate72(env,me,input);
    switch (input.op) {
      case 'publish':
        return ghReply({ ok: true, id: await ghPublish(db, me.id, input, now) });
      case 'thank':
        await ghThank(db, me.id, input, now);
        break;
      case 'watch':
        await ghWatch(db, me.id, input);
        break;
      case 'block':
      case 'follow':
        await ghRelationship(db, me.id, input, now);
        break;
      case 'save':
      case 'unlink':
      case 'withdraw':
      case 'report':
      case 'impact':
        await ghEntryAction(db, me.id, input, now);
        break;
      case 'seen':
        await db.prepare('UPDATE g47_members SET seen_at=MAX(COALESCE(seen_at,0),?) WHERE id=?')
          .bind(now, me.id).run();
        break;
      default:
        ghFail('gh_invalid');
    }
    return ghReply({ ok: true });
  } catch (error) {
    return ghFailure(error);
  }
}

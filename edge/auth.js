// Public hosting and Ghareeb memberships are independent. Only the session
// digest is persisted. Never use a user ID, nickname or hosting header as login.
const gaText = new TextEncoder();
const gaHex = bytes => Array.from(new Uint8Array(bytes), x => x.toString(16).padStart(2,'0')).join('');
const gaRandom = size => gaHex(crypto.getRandomValues(new Uint8Array(size)));
const gaMac = (key, bytes) => crypto.subtle.sign('HMAC', key, bytes);
const gaRounds = 100000;
async function gaSecret(env) {
  if (typeof env.GHAREEB_PEPPER !== 'string' || env.GHAREEB_PEPPER.length < 32) ghFail('gh_store',503);
  return crypto.subtle.importKey('raw', gaText.encode(env.GHAREEB_PEPPER),
    {name:'HMAC', hash:'SHA-256'}, false, ['sign','verify']);
}
async function gaKey(secret, domain, value) {
  return gaHex(await gaMac(secret, gaText.encode(domain + '/' + value)));
}
async function gaPassword(password, salt, rounds) {
  const base = await crypto.subtle.importKey('raw',gaText.encode(password),'PBKDF2', false,['deriveBits']);
  return crypto.subtle.deriveBits({name:'PBKDF2',salt:gaText.encode('ghareeb/password/v1/'+salt),
    hash:'SHA-256', iterations:rounds}, base, 256);
}
async function gaProof(secret, row, password) {
  const candidate = await gaPassword(password, row?.salt ?? gaRandom(16), row?.rounds ?? gaRounds);
  const signature = new Uint8Array((row?.verifier ?? '00'.repeat(32)).match(/../g).map(v=>parseInt(v,16)));
  return (await crypto.subtle.verify('HMAC',secret,signature,candidate)) && !!row;
}
async function gaFingerprint(request) {
  const value=request.headers.get('X-Ghareeb-Session');
  if (!value || !/^[a-f0-9]{64}$/.test(value)) return null;
  return gaHex(await crypto.subtle.digest('SHA-256',gaText.encode('ghareeb/session/'+value)));
}
async function gaSession(request, db) {
  const fingerprint=await gaFingerprint(request);
  if (!fingerprint) return null;
  const session=await db.prepare('SELECT account_id FROM g48_sessions WHERE fingerprint=? AND expires_at>?')
    .bind(fingerprint, Date.now()).first();
  return session?.account_id ?? null;
}
async function gaThrottle(db,secret,kind,subject,windowMs,limit,now) {
  const bucket=await gaKey(secret,'quota/'+kind,subject);
  const row=await db.prepare(`INSERT INTO g48_quota(bucket,hits,until_at) VALUES(?,1,?)
    ON CONFLICT(bucket) DO UPDATE SET hits=CASE WHEN until_at<=? THEN 1 ELSE hits+1 END,
      until_at=CASE WHEN until_at<=? THEN excluded.until_at ELSE until_at END
    RETURNING hits`).bind(bucket,now+windowMs,now,now).first();
  if (!row || row.hits>limit) ghFail('gh_limit',429);
}
const gaNetwork81=(login,ip)=>ip?login+'/'+ip:login;
// Undo an empty registration only. Never purge posts, unread messages or
// moderation evidence. D1 rolls back the batch if any other references exist.
async function gaClose(db,id,verifier) {
  const me=await db.prepare('SELECT id FROM g47_members WHERE account_key=?').bind(id).first();
  const ops=[];
  const guard=' AND EXISTS (SELECT 1 FROM g48_accounts WHERE id=? AND verifier=?)';
  const remove=(sql,...args)=>db.prepare(sql+guard).bind(...args,id,verifier);
  if(me) {
    const m=me.id;
    const check=await db.prepare(`SELECT
      EXISTS(SELECT 1 FROM g47_entries WHERE author_id=?)
      OR EXISTS(SELECT 1 FROM g47_reports WHERE actor=?)
      OR EXISTS(SELECT 1 FROM g87_lines WHERE author=?)
      OR EXISTS(SELECT 1 FROM g47_direct_reports WHERE actor=?)
      OR EXISTS(SELECT 1 FROM g47_direct d WHERE (sender=? OR recipient=?) AND
        (body IS NOT NULL OR EXISTS (SELECT 1 FROM g47_direct_reports r WHERE r.message=d.id)))
      AS busy`).bind(m,m,m,m,m,m).first();
    if(check?.busy)ghFail('gh_not_empty',409);
    if(typeof erase72==='function'){
      const evidence=await db.prepare("SELECT 1 FROM g72_items WHERE (kind='safetyCase' OR (kind='roundFlag' AND json_extract(data,'$.reason')<>'hide')) AND (actor=? OR target=?)").bind(m,m).first();
      if(evidence)ghFail('gh_not_empty',409);
      // Recheck the authenticated account in the same batch before pruning
      // references stored by other members. A changed password aborts it.
      ops.push(db.prepare(`INSERT INTO g72_versions(id,version)
        VALUES('account-guard',CASE WHEN EXISTS(SELECT 1 FROM g48_accounts
          WHERE id=? AND verifier=?) THEN 1 ELSE NULL END)
        ON CONFLICT(id) DO UPDATE SET version=excluded.version`).bind(id,verifier),
        ...await erase72(db,me), ...roomErase87(db,m), ...meetErase88(db,m));
    }
    ops.push(
      remove('DELETE FROM g47_direct WHERE (sender=? OR recipient=?) AND body IS NULL',m,m),
      remove('DELETE FROM g47_follows WHERE (actor=? OR target=?)',m,m),
      remove('DELETE FROM g47_blocks WHERE (actor=? OR target=?)',m,m),
      remove('DELETE FROM g47_saved WHERE actor=?',m),
      remove('DELETE FROM g47_impacts WHERE actor=?',m),
      remove('DELETE FROM g48_watch WHERE actor=?',m),
      remove('DELETE FROM g47_members WHERE account_key=? AND id=?',id,m));
  }
  const result=await db.batch([...ops,remove('DELETE FROM g48_sessions WHERE account_id=?',id),
    db.prepare('DELETE FROM g48_accounts WHERE id=? AND verifier=? RETURNING id').bind(id,verifier)]);
  if (!result.at(-1).results.length) ghFail('gh_login',401);
  return ghReply({ok:true});
}
// A *pre-existing* member from the previous release can bind a password
// once, with explicit consent. The platform-verified subject is never taken
// from the payload. This cannot grant a session on its own or replace a login.
async function gaLegacy(request,db) {
  const subject=request.headers.get('oai-authenticated-user-id')?.trim();
  if(!subject)return null;
  const key=gaHex(await crypto.subtle.digest('SHA-256',gaText.encode('ghareeb/identity/v1/'+subject)));
  return db.prepare(`SELECT account_key, avatar, tag FROM g47_members m WHERE account_key=?
    AND NOT EXISTS (SELECT 1 FROM g48_accounts a WHERE a.id=m.account_key)`).bind(key).first();
}
// Only the browser opens a vault. A separate recovery credential allows the
// server to release one encrypted backup, without seeing the user's code.
const gaCredential = value => typeof value === 'string' && /^[0-9a-f]{64}$/.test(value);
const gaEnvelope = value => typeof value === 'string' && /^(?:[0-9a-f]{2}){110,256}$/.test(value);
async function gaVault(secret,login,source,password) {
  if (!source || typeof source.pub!=='string' || !/^04[0-9a-f]{128}$/.test(source.pub)
      || !gaEnvelope(source.wrapped) || !gaEnvelope(source.backup)
      || source.wrapped===source.backup || !gaCredential(source.proof)
      || source.proof===password) ghFail('gh_invalid');
  const {pub,wrapped,backup,proof}=source;
  // Reject malformed points before other members can use the public key.
  try {
    const point=Uint8Array.from(pub.match(/../g), part=>parseInt(part,16));
    await crypto.subtle.importKey('raw',point,{name:'ECDH',namedCurve:'P-256'},false,[]);
  } catch { ghFail('gh_invalid'); }
  const recovery=await gaKey(secret,'recover/v1/'+login,proof);
  return {pub,wrapped,backup,recovery};
}

async function gaVerifier(secret,password) {
  const salt=gaRandom(16);
  const verifier=gaHex(await gaMac(secret,await gaPassword(password,salt,gaRounds)));
  return {salt,verifier};
}

// A session ends after a week, or a month when the member asks this browser
// to stay signed in. Sign-out, recovery and closure still end it at once.
async function gaIssue(db,now,row,remember) {
  // Password verification happens outside the transaction. If a concurrent
  // reset won, the old verifier cannot mint a session after revocation.
  const token=gaRandom(32);
  const digest=gaHex(await crypto.subtle.digest('SHA-256',gaText.encode('ghareeb/session/'+token)));
  const results=await db.batch([
    db.prepare('DELETE FROM g48_quota WHERE bucket IN (SELECT bucket FROM g48_quota WHERE until_at<=? LIMIT 32)').bind(now),
    db.prepare('DELETE FROM g48_sessions WHERE fingerprint IN (SELECT fingerprint FROM g48_sessions WHERE expires_at<=? LIMIT 32)').bind(now),
    db.prepare(`DELETE FROM g48_sessions WHERE fingerprint IN
      (SELECT fingerprint FROM g48_sessions WHERE account_id=?
       ORDER BY expires_at DESC LIMIT -1 OFFSET 7)
      AND EXISTS(SELECT 1 FROM g48_accounts WHERE id=? AND verifier=?)`).bind(row.id,row.id,row.verifier),
    db.prepare(`INSERT INTO g48_sessions(fingerprint,account_id,expires_at)
      SELECT ?,id,? FROM g48_accounts WHERE id=? AND verifier=? RETURNING account_id`)
      .bind(digest,now+(remember===true?30:7)*ghDay,row.id,row.verifier),
  ]);
  if (!results[3].results.length) ghFail('gh_login',401);
  return ghReply({ok:true,token,vault:{pub:row.pub,wrapped:row.wrapped}});
}

async function gaRecover(db,secret,login,data,now,ip) {
  if (!gaCredential(data.proof)) ghFail('gh_invalid');
  await gaThrottle(db,secret,'recovery',login,600000,12,now);
  const current=await gaKey(secret,'recover/v1/'+login,data.proof);
  if (data.op==='recoverStart') {
    const row=await db.prepare(`SELECT pub,backup FROM g48_accounts
      WHERE login_key=? AND recovery=? AND pub IS NOT NULL AND backup IS NOT NULL`)
      .bind(login,current).first();
    if (!row) ghFail('gh_login',401);
    return ghReply({ok:true,vault:{pub:row.pub,backup:row.backup}});
  }
  if (!gaCredential(data.password)) ghFail('gh_invalid');
  const vault=await gaVault(secret,login,data.vault,data.password);
  const {salt,verifier}=await gaVerifier(secret,data.password);
  // Consume exactly one current recovery credential. The fresh, random
  // verifier also guards the other statements in the same atomic batch.
  const accepted='SELECT id FROM g48_accounts WHERE login_key=? AND verifier=?';
  const result=await db.batch([
    db.prepare(`UPDATE g48_accounts SET salt=?,verifier=?,rounds=?,wrapped=?,backup=?,recovery=?
      WHERE login_key=? AND recovery=? AND pub=? AND recovery<>? RETURNING id`)
      .bind(salt,verifier,gaRounds,vault.wrapped,vault.backup,vault.recovery,
        login,current,vault.pub,vault.recovery),
    db.prepare(`DELETE FROM g48_sessions WHERE account_id=(${accepted})`)
      .bind(login,verifier),
    db.prepare(`DELETE FROM g48_quota WHERE bucket IN (?,?) AND EXISTS(${accepted})`)
      .bind(await gaKey(secret,'quota/login',gaNetwork81(login,ip)),await gaKey(secret,'quota/login-all',login),login,verifier),
  ]);
  if (!result[0].results.length) ghFail('gh_login',401);
  // A new sign-in, using the replacement credential, is always required.
  return ghReply({ok:true});
}

// User-initiated closure. Deleting the login, all sessions and the membership
// itself in one batch prevents a recreated account inheriting any permission.
// A non-addressable reference (not a public UUID) keeps foreign keys valid for
// withdrawn thread stubs and report receipts. It has no account or vault.
async function gaExit75(request,env,row,data) {
  const db=env.DB, fingerprint=await gaFingerprint(request);
  if(data.confirm!==true || !fingerprint) ghFail('gh_invalid');
  const me=await db.prepare('SELECT id FROM g47_members WHERE account_key=?').bind(row.id).first();
  if(!me || me.id!==data.viewer) ghFail('gh_session',403);
  const m=me.id, ref='retired/'+gaRandom(24);
  const before=await db.prepare("SELECT version FROM g72_versions WHERE id='write'").first();
  const c=await context72(env,me,Date.now());
  tiesErase72(c);
  // Report reasons are retained, but not the removed user's words. Separate
  // flags before round pruning, so closing an account cannot cancel a report.
  c.rows=c.rows.filter(r=>r.kind!=='roundFlag' || r.data.reason==='hide');
  roundErase72(c);
  const sql=(text,...args)=>db.prepare(text).bind(...args);
  const operations=[
    // Re-check the current credential AND the exact session after reading
    // the graph. Failing this NOT NULL condition aborts the entire D1 batch.
    sql(`INSERT INTO g72_versions(id,version)
      VALUES ('account-guard',CASE WHEN EXISTS(
        SELECT 1 FROM g48_accounts a JOIN g48_sessions s ON s.account_id=a.id
        JOIN g47_members m ON m.account_key=a.id
        WHERE a.id=? AND a.verifier=? AND m.id=? AND s.fingerprint=? AND s.expires_at>?
      ) THEN 1 ELSE NULL END)
      ON CONFLICT(id) DO UPDATE SET version=excluded.version`,row.id,row.verifier,m,fingerprint,Date.now()),
    ...eraseBallots81(db,m),
    ...c.statements(),
    ...roomErase87(db,m),
    ...meetErase88(db,m),
    sql(`INSERT INTO g47_members(id,account_key,avatar,tag,created_at)
      SELECT ?,?,0,MIN(0,COALESCE(MIN(tag),0))-1,0 FROM g47_members`,ref,ref),
    sql('DELETE FROM g47_blocks WHERE actor=? OR target=?',m,m),
    sql('DELETE FROM g47_follows WHERE actor=? OR target=?',m,m),
    ...['g47_saved','g47_impacts','g48_watch'].map(table=>
      sql('DELETE FROM '+table+' WHERE actor=? OR post IN (SELECT id FROM g47_entries WHERE author_id=?)',m,m)),
    sql('UPDATE g47_reports SET actor=? WHERE actor=?',ref,m),
    sql(`UPDATE g47_entries SET author_id=?,body=NULL,intent=NULL,quote_id=NULL,moderated=0
      WHERE author_id=?`,ref,m),
    sql('UPDATE g47_direct_reports SET actor=? WHERE actor=?',ref,m),
    sql(`DELETE FROM g72_dm_meta WHERE message IN (SELECT id FROM g47_direct
      WHERE sender=? OR recipient=?)`,m,m),
    sql(`DELETE FROM g47_direct WHERE (sender=? OR recipient=?) AND NOT EXISTS
      (SELECT 1 FROM g47_direct_reports r WHERE r.message=g47_direct.id)`,m,m),
    sql(`UPDATE g47_direct SET sender=CASE WHEN sender=? THEN ? ELSE sender END,
      recipient=CASE WHEN recipient=? THEN ? ELSE recipient END,channel='retired/'||id,
      body=NULL,seen_at=NULL WHERE sender=? OR recipient=?`,m,ref,m,ref,m,m),
    sql(`UPDATE g72_items SET actor=CASE WHEN actor=? THEN ? ELSE actor END,
      target=CASE WHEN target=? THEN ? ELSE target END
      WHERE (actor=? OR target=?) AND (kind='safetyCase' OR
      (kind='roundFlag' AND json_extract(data,'$.reason')<>'hide'))`,m,ref,m,ref,m,m),
    // Keep non-secret moderation decisions, including appeal independence,
    // but detach any appearance of the retired moderator's member ID.
    sql(`UPDATE g72_items SET data=replace(data,?,?) WHERE kind='safetyCase' AND instr(data,?)>0`,
      JSON.stringify(m),JSON.stringify(ref),m),
    // Coarse daily counters survive support ticket removal. Only allowlisted
    // categories, direction and day remain, with no id, text or message copy.
    sql(`INSERT INTO g72_versions(id,version)
      SELECT 'reports75/'||(created_at/86400000)||'/'||scope||'/'||
        json_extract(data,'$.reason')||'/'||CASE WHEN actor=? THEN 'sent' ELSE 'received' END,
        COUNT(*) FROM g72_items WHERE kind='support75' AND (actor=? OR target=?)
        AND scope IN ('direct','group','support','room','meet')
        AND json_extract(data,'$.reason') IN ('technical','idea','privacy','minor','abuse','spam')
      GROUP BY 1 ON CONFLICT(id) DO UPDATE SET version=version+excluded.version`,m,m,m),
    sql(`UPDATE g72_items SET data=json_remove(data,'$.reviewer')
      WHERE kind='support75' AND json_extract(data,'$.reviewer')=?`,m),
    // Keep the marker on someone else's reply so it remains detached
    // from its withdrawn source. Drop personal reminders tied to the source.
    sql(`UPDATE g72_items SET target=NULL WHERE target=? AND kind='extraPassage'`,m),
    sql(`DELETE FROM g72_items WHERE (target=? AND kind IN ('support75','tiesParcel','safetyRead'))
      OR (kind IN ('extraInvite','extraWatch','extraLater','extraPin','extraPick')
        AND (target=? OR instr(data,?)>0))`,m,m,JSON.stringify(m)),
    // Cascades remove vault session subscriptions, pending delivery records,
    // signal rows, private settings, reports to support and consent records.
    sql('DELETE FROM g48_sessions WHERE account_id=?',row.id),
    sql('DELETE FROM g47_members WHERE id=? AND account_key=?',m,row.id),
    sql('DELETE FROM g48_accounts WHERE id=? AND verifier=?',row.id,row.verifier),
    sql(`DELETE FROM g47_members WHERE id=?
      AND NOT EXISTS (SELECT 1 FROM g47_entries WHERE author_id=?)
      AND NOT EXISTS (SELECT 1 FROM g47_reports WHERE actor=?)
      AND NOT EXISTS (SELECT 1 FROM g47_direct WHERE sender=? OR recipient=?)
      AND NOT EXISTS (SELECT 1 FROM g72_items WHERE actor=? OR target=?)`,ref,ref,ref,ref,ref,ref,ref),
    sql("INSERT INTO g72_versions(id,version) VALUES('public',1) ON CONFLICT(id) DO UPDATE SET version=version+1"),
  ];
  try { await db.batch(operations); }
  catch(error) {
    if(await gaSession(request,db)!==row.id)ghFail('gh_login',401);
    const current=await db.prepare("SELECT version FROM g72_versions WHERE id='write'").first();
    if((current?.version??0)!==(before?.version??0)) ghFail('gh_busy',409);
    throw error;
  }
  return ghReply({ok:true,closed:true});
}

async function gaAccount(request,env) {
  const db=env.DB, now=Date.now();
  const data=await ghPayload(request);
  if(data.op==='logout') {
    const digest=await gaFingerprint(request);
    if(digest) await db.prepare('DELETE FROM g48_sessions WHERE fingerprint=?').bind(digest).run();
    return ghReply({ok:true});
  }
  const recovering=data.op==='recoverStart' || data.op==='recoverFinish';
  if (!recovering && !['register','login','closeEmpty','closeAccount','rotate','upgrade'].includes(data.op)) ghFail('gh_invalid');
  const name=typeof data.username==='string'?data.username.trim().toLowerCase():'';
  if(!/^[a-z0-9_\u0621-\u063a\u0641-\u064a\u0660-\u0669\u06f0-\u06f9]{4,24}$/.test(name)) ghFail('gh_invalid');
  const secret=await gaSecret(env);
  const ip=request.headers.get('CF-Connecting-IP');
  // One mobile address can stand for thousands of people. This limit only
  // stops floods. Guessing one person's password is limited further down.
  if(ip) await gaThrottle(db,secret,recovering?'recovery-network':'network',ip,600000,recovering?60:400,now);
  const login=await gaKey(secret,'login/v1',name);
  if (recovering) return gaRecover(db,secret,login,data,now,ip);
  if (!gaCredential(data.password)) ghFail('gh_invalid');
  if(data.op==='register') {
    // Friends invited together often share a network. The invitation already
    // limits how many can join, so only strangers count against the address.
    const invited=typeof invited86==='function' && await invited86(env,secret,data.invite75,now);
    if(ip) await gaThrottle(db,secret,invited?'create-invited':'create',ip,3600000,invited?200:20,now);
    const vault=await gaVault(secret,login,data.vault,data.password);
    if(!invited && typeof enroll73==='function')await enroll73(db,secret,request,name,now);
    let id;
    if(data.keepLegacy===true) {
      const legacy=await gaLegacy(request,db);
      if(!legacy)ghFail('gh_forbidden',403);
      id=legacy.account_key;
    } else { id=crypto.randomUUID(); }
    const {salt,verifier}=await gaVerifier(secret,data.password);
    const created=typeof launchOwner75==='function' && launchOwner75(env)
      ? await enrollAccount75(env,secret,data.invite75,[id,login,salt,verifier,gaRounds,now,vault.pub,vault.wrapped,vault.backup,vault.recovery],now)
      : await db.prepare(`INSERT INTO g48_accounts
        (id,login_key,salt,verifier,rounds,created_at,pub,wrapped,backup,recovery)
      VALUES(?,?,?,?,?,?,?,?,?,?) ON CONFLICT DO NOTHING RETURNING id`)
      .bind(id,login,salt,verifier,gaRounds,now,vault.pub,vault.wrapped,vault.backup,vault.recovery).first();
    if (!created) ghFail('gh_taken',409);
    return gaIssue(db,now,{id,verifier,pub:vault.pub,wrapped:vault.wrapped},data.remember);
  }
  const upgrade=data.op==='upgrade';
  const credential=upgrade?data.previousPassword:data.password;
  if (upgrade && (typeof credential!=='string' || [...credential].length<12 ||
      [...credential].length>128 || !credential.trim())) ghFail('gh_invalid');
  // A stranger who knows a sign-in name can only use up their own network's
  // attempts. The wider limit still stops guessing spread over many networks.
  await gaThrottle(db,secret,'login',gaNetwork81(login,ip),600000,12,now);
  if(ip) await gaThrottle(db,secret,'login-all',login,600000,60,now);
  const row=await db.prepare(`SELECT id,salt,verifier,rounds,pub,wrapped,recovery
    FROM g48_accounts WHERE login_key=?`).bind(login).first();
  if(!await gaProof(secret,row,credential)) ghFail('gh_login',401);
  if (upgrade) {
    // Legacy password verification can only initialize a missing vault once.
    // It cannot change the public key of an existing encrypted identity.
    if (row.pub!==null) ghFail('gh_login',401);
    const vault=await gaVault(secret,login,data.vault,data.password);
    const {salt,verifier}=await gaVerifier(secret,data.password);
    const result=await db.batch([
      db.prepare(`UPDATE g48_accounts SET salt=?,verifier=?,rounds=?,pub=?,wrapped=?,backup=?,recovery=?
        WHERE id=? AND verifier=? AND pub IS NULL RETURNING id`)
        .bind(salt,verifier,gaRounds,vault.pub,vault.wrapped,vault.backup,vault.recovery,row.id,row.verifier),
      db.prepare(`DELETE FROM g48_sessions WHERE account_id=(
        SELECT id FROM g48_accounts WHERE id=? AND verifier=?)`).bind(row.id,verifier),
    ]);
    if (!result[0].results.length) ghFail('gh_login',401);
    return gaIssue(db,now,{id:row.id,verifier,pub:vault.pub,wrapped:vault.wrapped});
  }
  if (!row.pub || !row.wrapped || !row.recovery) ghFail('gh_login',401);
  if (data.op==='login') return gaIssue(db,now,row,data.remember);
  if (await gaSession(request,db)!==row.id) ghFail('gh_login',401);
  if (data.op==='closeEmpty') return gaClose(db,row.id,row.verifier);
  if (data.op==='closeAccount') return gaExit75(request,env,row,data);
  const vault=await gaVault(secret,login,data.vault,data.password);
  const changed=await db.prepare(`UPDATE g48_accounts SET backup=?,recovery=?
    WHERE id=? AND verifier=? AND pub=? AND recovery=? AND recovery<>?
      AND EXISTS(SELECT 1 FROM g48_sessions WHERE account_id=? AND fingerprint=? AND expires_at>?)
    RETURNING id`)
    .bind(vault.backup,vault.recovery,row.id,row.verifier,vault.pub,row.recovery,vault.recovery,
      row.id,await gaFingerprint(request),Date.now()).first();
  if (!changed) ghFail('gh_login',401);
  return ghReply({ok:true});
}
async function ghApi(request,env,path,execution) {
  if(typeof watched86!=='function')return routeApi86(request,env,path,execution);
  return watched86(env,execution,path.split('/').pop()+' '+request.method,
    scope=>routeApi86(request,scope,path,execution));
}
async function routeApi86(request,env,path,execution) {
  try {
    ghOrigin(request);
    if(path==='/api/account') return await gaAccount(request,env);
    const scope={ DB:env.DB, accountKey:await gaSession(request,env.DB),GHAREEB_ADMIN_MEMBER_ID:env.GHAREEB_ADMIN_MEMBER_ID,
      GHAREEB_PEPPER:env.GHAREEB_PEPPER, GHAREEB_WEBPUSH:env.GHAREEB_WEBPUSH,execution };
    if(path==='/api/push' && typeof pushAPI73==='function')return await pushAPI73(request,scope);
    if(path==='/api/events'&&typeof events72==='function')return await events72(request,scope);
    if(path==='/api/groups')return await groups87(request,scope);
    if(path==='/api/meet')return await meets88(request,scope);
    if(!scope.accountKey && path==='/api/community' && request.method==='GET'){
      const previous=await gaLegacy(request,env.DB);
      if(previous)return ghReply({signedIn:false, previousName:ghAliases[previous.avatar]+' '+previous.tag});
    }
    return path==='/api/community' ? await social(request,scope) : await chat(request,scope);
  }catch(error) { return ghFailure(error); }
}

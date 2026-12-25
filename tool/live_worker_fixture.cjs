// Exercise the exact release if GH_WORKER_FILE points to dist/server/index.js.
// Requests, generated credentials and database writes always stay in this process.
const assert = require('node:assert/strict');
const { randomBytes, randomUUID } = require('node:crypto');
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const { database } = require('./live_test_db.cjs');

// Use the actual local browser functions. The Worker never receives the
// user's password, recovery code, local private material, or message text.
require('../web/gh-vault-49.js');
async function vaultOp(op, args) {
  return JSON.parse(await globalThis.ghVault49(JSON.stringify({ op, ...args })));
}

function credentials(subject) {
  return { username: 'local_' + subject, password: 'Test!' + randomUUID() };
}

let workerModule;

function loadWorker() {
  const code = process.env.GH_WORKER_FILE
    ? readFileSync(process.env.GH_WORKER_FILE, 'utf8')
    : ['social.js', 'chat.js', 'auth.js', 'rounds72.js', 'ties72.js', 'extra72.js', 'safety72.js', 'simple81.js', 'owner83.js', 'hub72.js', 'events72.js', 'tide86.js', 'ready86.js', 'character86.js', 'defense73.js', 'help75.js', 'reported84.js', 'groups87.js', 'meet88.js', 'launch75.js', 'push73.js', 'questions86.js', 'preview86.js', 'index.js'].map(name =>
        readFileSync(join(__dirname, '..', 'edge', name), 'utf8')
          .replace(/^export (?=async function (?:social|chat)\()/gm, '')
      ).join('\n');
  return import('data:text/javascript;base64,' + Buffer.from(code).toString('base64'));
}

async function fixture(t) {
  const { default: worker } = await (workerModule ??= loadWorker());
  const env = {
    DB: database(t, 'drizzle/0001_direct.sql'),
    GHAREEB_PEPPER: 'locally-generated-example-for-testing-only-00000000',
    ASSETS: { fetch(request) {
      assert.equal(new URL(request.url).pathname, '/version.json', 'API request fell through to assets');
      return Response.json({ release: 'fixture' });
    } },
  };
  const origin = 'https://ghareeb.example.test';
  const request = (path, options) => worker.fetch(new Request(origin + path, options), env);
  // Keep request times strictly ordered without sleeps.
  let now = Date.now();
  t.mock.method(Date, 'now', () => now++);
  const secrets = new Set([env.GHAREEB_PEPPER]);

  const clientOnly = new Set();

  function client(extraHeaders = {}) {
    let id, session, local, pub, recoveryCode;
    async function call(path, payload, status = 200, peer) {
      const headers = new Headers({
        origin, 'Sec-Fetch-Site': 'same-origin', 'CF-Connecting-IP': '192.0.2.7', ...extraHeaders,
      });
      if (session) headers.set('X-Ghareeb-Session', session);
      if (id) headers.set('X-Ghareeb-Viewer', id);
      if (peer) headers.set('X-Ghareeb-Peer', peer.id);
      if (payload) {
        headers.set('Content-Type', 'application/json');
        headers.set('X-Ghareeb', '1');
      }
      const body = payload && JSON.stringify(path === 'account' ? payload : { ...payload, viewer: id });
      if (body) {
        for (const value of clientOnly) assert.ok(!body.includes(value), 'Client-only data in request');
      }
      const response = await request('/api/' + path, {
        method: payload ? 'POST' : 'GET', headers, body,
      });
      assert.equal(response.status, status, path + ' ' + (payload?.op || 'GET'));
      assert.match(response.headers.get('Cache-Control'), /no-store/);
      const data = await response.json();
      const publicData = { ...data };
      if (path === 'account' && status === 200) {
        if (['register', 'login'].includes(payload.op)) {
          assert.deepEqual(Object.keys(publicData.vault).sort(), ['pub', 'wrapped']);
          delete publicData.token;
        } else if (payload.op === 'recoverStart') {
          assert.deepEqual(Object.keys(publicData.vault).sort(), ['backup', 'pub']);
        }
      }
      const text = JSON.stringify(publicData);
      if (path !== 'account') {
        assert.ok(!/"(?:local|vault|wrapped|backup|proof|recovery|handle|sealed)":/.test(text));
        if (!(path === 'direct' && peer && !payload && status === 200)) {
          const projection = JSON.parse(text);
          if (path.startsWith('community') && !payload && status === 200) {
            for (const room of projection.ties67?.rooms ?? []) {
              if (room.mode !== 'group' || room.invited) continue;
              assert.ok(room.members.includes(projection.me.id));
              assert.equal(room.invited, false);
              assert.equal(new Set(room.keys.map(k => k.member)).size, room.keys.length);
              for (const k of room.keys) {
                assert.ok(room.members.includes(k.member));
                assert.match(k.pub, /^04[0-9a-f]{128}$/);
                delete k.pub;
              }
              for (const line of room.lines) {
                assert.ok(room.members.includes(line.actor));
                assert.ok(!('boxes' in line));
                if (line.legacy === true) continue;
                assert.ok(!('body' in line));
                assert.match(line.box, /^(?:[a-f0-9]{2}){29,2428}$/);
                delete line.box;
              }
            }
          }
          assert.ok(!/"(?:pub|channel|box)":/.test(JSON.stringify(projection)), 'Conversation detail in public data or inbox');
        }
      }
      for (const value of clientOnly) assert.ok(!text.includes(value), 'Client-only data in response');
      assert.ok(!/account_key|accountKey|seen_at|password|username|token/.test(text), 'Private field in response');
      for (const secret of secrets) assert.ok(!text.includes(secret), 'Private account detail in response');
      if (payload && status === 200) assert.equal(data.ok, true);
      return data;
    }
    const board = (query = '') => call('community' + query);
    const submit = (payload, status) => call('community', payload, status);
    const groups = (payload, status) => call('groups', payload, status);
    const meet = (payload, status) => call('meet', payload, status);
    const read = async (peer, status = 200) => {
      const data = await call('direct', undefined, status, peer);
      if (peer && status === 200) {
        assert.equal(data.viewer, id);
        assert.equal(data.member, peer.id);
        assert.equal(data.pub, peer.pub);
        assert.ok(data.channel);
        for (const msg of data.messages) {
          assert.ok(!('body' in msg));
          assert.ok(/^[0-9a-f]{58,9656}$/.test(msg.box));
        }
      }
      return data;
    };
    const direct = async (peer, op, message, status = 200) => {
      if (op !== 'send') return call('direct', { op, member: peer.id, ...message }, status);
      clientOnly.add(message.body);
      // A caller without consent cannot fetch peer keys. Still exercise the
      // actual write handler using a well-shaped but unauthorized envelope.
      if (status === 403) {
        return call('direct', { op, member: peer.id, id: message.id,
          channel: randomUUID() + ':' + randomUUID(), box: randomBytes(80).toString('hex') }, status);
      }
      const { pub, channel } = await read(peer);
      const { box } = await vaultOp('seal', { local, peer: pub, channel, sender: id,
        recipient: peer.id, id: message.id, body: message.body });
      return call('direct', { op, member: peer.id, id: message.id, channel, box, ...(message.replyTo ? {replyTo:message.replyTo}: {}) }, status);
    };
    function markPrivate(clientData) {
      const { handle, sealed } = JSON.parse(clientData.local);
      clientOnly.add(handle);
      clientOnly.add(sealed);
      if (clientData.code) {
        clientOnly.add(clientData.code);
        clientOnly.add(clientData.code.replaceAll('-', ''));
        secrets.add(clientData.vault.proof);
      }
    }
    return {
      get id() { return id; },
      get pub() { return pub; },
      async push(payload, status=200, override={}) {
        const headers={ origin, 'X-Ghareeb-Viewer':id, 'X-Ghareeb-Session':session,
          'X-Ghareeb':'1', 'Content-Type':'application/json', ...override };
        const r=await request('/api/push',{headers,method:payload?'POST':'GET',
          ...(payload?{body:JSON.stringify({viewer:id,...payload})}:{})});
        const result=await r.json();
        assert.equal(r.status,status, 'push '+(payload?.op||'GET')+' '+(result.error||''));
        return result;
      },
      get code() { return recoveryCode; },
      board, submit, direct, read, groups, meet,
      // For the owner's backup alone, whose rows keep their sealed columns.
      async raw(payload, status = 200) {
        const response = await request('/api/community', { method: 'POST', body: JSON.stringify({ viewer: id, ...payload }),
          headers: { origin, 'Content-Type': 'application/json', 'X-Ghareeb': '1', 'X-Ghareeb-Session': session } });
        assert.equal(response.status, status);
        return response.json();
      },
      async sealGroup(room, message) {
        const { body, id: line, reply } = message;
        assert.ok(room.members.includes(id) && !room.invited);
        assert.equal(room.keys.length, room.members.length);
        clientOnly.add(body);
        const args = { room: room.id, epoch: room.epoch, id: line, ...(reply ? { reply } : {}) };
        const boxes = await Promise.all(room.keys.map(async ({ member, pub }) => {
          const { box } = await vaultOp('sealGroup', { local, peer: pub, ...args,
            sender: id, recipient: member, body });
          assert.ok(box, 'browser vault could not seal a group copy');
          return { member, box };
        }));
        return { ...args, boxes };
      },
      async openGroup(room, line) {
        const key = room.keys.find(k => k.member === line.actor);
        assert.ok(key);
        const { body } = await vaultOp('openGroup', { local, peer: key.pub, room: room.id,
          epoch: line.epoch, id: line.id, sender: line.actor, recipient: id, reply: line.reply, box: line.box });
        assert.equal(typeof body, 'string', 'could not authenticate group message');
        return body;
      },
      events: (viewer=id, options={}) => request('/api/events', {
        method:options.method || 'GET', headers:{
          origin:options.origin || origin, 'Sec-Fetch-Site':'same-origin', Accept:'text/event-stream',
          ...(session ? {'X-Ghareeb-Session':session} : {}),
          ...(viewer ? {'X-Ghareeb-Viewer':viewer} : {}),
        },
      }),
      async open(thread, message) {
        assert.equal(thread.viewer, id);
        const { body } = await vaultOp('open', { local, peer: thread.pub, channel: thread.channel,
          sender: message.mine ? id : thread.member, recipient: message.mine ? thread.member : id,
          id: message.id, box: message.box });
        return body;
      },
      // The key of one message, as the member's own browser hands it over.
      async reveal(thread, message) {
        const args = { local, peer: thread.pub, channel: thread.channel, id: message.id,
          sender: message.mine ? id : thread.member, recipient: message.mine ? thread.member : id };
        const { body } = await vaultOp('open', { ...args, box: message.box });
        clientOnly.delete(body);
        return { id: message.id, key: (await vaultOp('reveal', args)).key };
      },
      async revealGroup(room, line) {
        const args = { local, peer: room.keys.find(k => k.member === line.actor).pub, room: room.id,
          epoch: line.epoch, id: line.id, sender: line.actor, recipient: id, reply: line.reply };
        const { body } = await vaultOp('openGroup', { ...args, box: line.box });
        clientOnly.delete(body);
        return { id: line.id, key: (await vaultOp('revealGroup', args)).key };
      },
      async recover(code, newLogin, expected = 200) {
        const { username, password } = newLogin;
        clientOnly.add(password);
        const { proof } = await vaultOp('recoverProof', { username, code });
        const first = await call('account', { op: 'recoverStart', username, proof }, expected);
        if (expected !== 200) return first.error;
        const replacement = await vaultOp('recover', { username, code, password, vault: first.vault });
        assert.equal(first.vault.pub, replacement.vault.pub);
        markPrivate(replacement);
        secrets.add(replacement.password);
        const result = await call('account', { op: 'recoverFinish', username, proof,
          password: replacement.password, vault: replacement.vault });
        assert.deepEqual(result, { ok: true });
        recoveryCode = replacement.code;
        local = undefined;
      },
      async account(op, login, status = 200, confirm = true, viewer = id) {
        const payload = { op, ...(op === 'closeAccount' ? {confirm, viewer} : {}) };
        let created;
        if (login) {
          secrets.add(login.username);
          clientOnly.add(login.password);
          payload.username = login.username;
          if (op === 'register') {
            created = await vaultOp('create', login);
            markPrivate(created);
            payload.vault = created.vault;
            payload.password = created.password;
            if (login.keepLegacy) payload.keepLegacy = true;
            if (login.invite75) payload.invite75=login.invite75;
          } else {
            payload.password = (await vaultOp('credential', login)).password;
            if ('remember' in login) payload.remember = login.remember;
          }
          secrets.add(payload.password);
        }
        const result = await call('account', payload, status);
        if (status !== 200) return result.error;
        // Retain a revoked token to test server-side rejection after logout.
        if (op === 'logout' || op === 'closeEmpty' || op === 'closeAccount') {
          if (op === 'closeAccount') assert.equal(result.closed, true);
          local = pub = recoveryCode = undefined;
          return;
        }
        assert.ok(typeof result.token === 'string' && result.token.length > 0);
        assert.ok(!secrets.has(result.token), 'Session token was reused');
        secrets.add(result.token);
        session = result.token;
        pub = result.vault.pub;
        if (created) {
          assert.ok(created.vault.pub === pub && created.vault.wrapped === result.vault.wrapped);
          local = created.local;
          recoveryCode = created.code;
        } else {
          const unlocked = await vaultOp('unlock', { ...login, vault: result.vault });
          markPrivate(unlocked);
          local = unlocked.local;
        }
        const snapshot = await board();
        assert.equal(snapshot.signedIn, true);
        if (op === 'register' && !login?.keepLegacy) assert.equal(snapshot.me, null);
        id = snapshot.me?.id;
      },
      async join(avatar) {
        await submit({ op: 'join', adult: true, avatar });
        id = (await board()).me.id;
        assert.ok(id);
      },
      async publish(body, parent, replyTo) {
        const entry = { op: 'publish', id: randomUUID(), topic: 'life',
          kind: parent ? 'reply' : 'story', body, parent, replyTo };
        await submit(entry);
        return entry.id;
      },
      follow: peer => submit({ op: 'follow', member: peer.id, enabled: true }),
      block: peer => submit({ op: 'block', member: peer.id, enabled: true }),
      watch: (post, enabled, status) => submit({ op: 'watch', post, enabled }, status),
      send: (peer, body, status) => direct(peer, 'send', { id: randomUUID(), body }, status),
    };
  }

  async function member(subject, avatar = 2) {
    const user = client();
    await user.account('register', credentials(subject));
    await user.join(avatar);
    return user;
  }
  return { request, client, member, db:env.DB, webPush(config) {env.GHAREEB_WEBPUSH=JSON.stringify(config);}, admin(...ids) { env.GHAREEB_ADMIN_MEMBER_ID = ids.join(','); } };
}

module.exports = { fixture, credentials };

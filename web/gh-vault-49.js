// Ghareeb WebCrypto client. This file has no network or storage access.
// Only the credential, public key, wrapped keys, recovery proof and encrypted
// messages belong on the wire. Treat both 'local' and 'code' as secrets.
(() => {
  'use strict';
  const encoder = new TextEncoder();
  const decoder = new TextDecoder('utf-8', {fatal: true, ignoreBOM: true});
  const curve = {name: 'ECDH', namedCurve: 'P-256'};
  const aes = {name: 'AES-GCM', length: 256};
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/;
  const context = (...args) => encoder.encode(JSON.stringify(['ghareeb-vault-v1', ...args]));
  const random = size => crypto.getRandomValues(new Uint8Array(size));
  const hex = bytes => Array.from(new Uint8Array(bytes), b => b.toString(16).padStart(2, '0')).join('');

  function check(condition) {
    if (!condition) throw new Error();
  }

  function bytes(value, min, max = min) {
    check(typeof value === 'string' && value.length >= 2 * min && value.length <= 2 * max);
    check(value.length % 2 === 0 && /^[0-9a-f]+$/.test(value));
    return Uint8Array.from(value.match(/../g), v => parseInt(v, 16));
  }

  function text(value, min, max) {
    check(typeof value === 'string' && value.length <= 2 * max && value.trim());
    const n = [...value].length;
    check(n >= min && n <= max && decoder.decode(encoder.encode(value)) === value);
    return value;
  }

  // HKDF separates the proof sent to the server from the local wrapping key.
  async function root(raw) {
    try {
      return await crypto.subtle.importKey('raw', raw, 'HKDF', false, ['deriveBits', 'deriveKey']);
    } finally {
      raw.fill(0);
    }
  }
  const kdf = (salt, info) => ({name: 'HKDF', hash: 'SHA-256', salt, info});
  const secretKey = (key, salt, info) =>
    crypto.subtle.deriveKey(kdf(salt, info), key, aes, false, ['encrypt', 'decrypt']);

  async function protection(user, purpose, raw) {
    const key = await root(raw);
    const salt = context(purpose, user);
    const proof = hex(await crypto.subtle.deriveBits(kdf(salt, context('server')), key, 256));
    return {proof, key: await secretKey(key, salt, context('wrap'))};
  }

  async function credentials(user, password) {
    const pw = await crypto.subtle.importKey('raw', encoder.encode(text(password, 12, 128)),
      'PBKDF2', false, ['deriveBits']);
    const raw = await crypto.subtle.deriveBits({
      name: 'PBKDF2', hash: 'SHA-256', salt: context('password-salt', user), iterations: 600000,
    }, pw, 256);
    return protection(user, 'password', new Uint8Array(raw));
  }

  function recovery(user, code) {
    const compact = text(code, 40, 96).replace(/[\s-]/g, '').toLowerCase();
    return protection(user, 'recovery', bytes(compact, 20));
  }

  // All envelopes use a fresh 96-bit IV followed by ciphertext and the GCM tag.
  async function encrypt(key, aad, plaintext) {
    const iv = random(12);
    const cipher = await crypto.subtle.encrypt(
      {name: 'AES-GCM', iv, additionalData: aad, tagLength: 128}, key, plaintext);
    return hex(iv) + hex(cipher);
  }
  async function decrypt(key, aad, envelope) {
    const raw = await crypto.subtle.decrypt(
      {name: 'AES-GCM', iv: envelope.subarray(0, 12), additionalData: aad, tagLength: 128},
      key, envelope.subarray(12));
    return new Uint8Array(raw);
  }

  function publicKey(pub) {
    const raw = bytes(pub, 65);
    check(raw[0] === 4);
    return crypto.subtle.importKey('raw', raw, curve, false, []);
  }
  const privateKey = raw => crypto.subtle.importKey('pkcs8', raw, curve, false, ['deriveBits']);

  // 'local' is a single tab credential. Its random key lives alongside its box
  // to allow page reloads. Anyone with this entire value can use the identity.
  const tabKey = value => crypto.subtle.importKey('raw', bytes(value, 32), aes, false, ['encrypt', 'decrypt']);
  async function session(pub, raw) {
    const handle = hex(random(32));
    const sealed = await encrypt(await tabKey(handle), context('tab', pub), raw);
    return JSON.stringify({pub, handle, sealed});
  }

  async function account(input) {
    const {op, vault, code, password} = input;
    const user = text(input.username, 4, 96).trim().toLowerCase();
    check(/^[a-z0-9_\u0621-\u063a\u0641-\u064a\u0660-\u0669\u06f0-\u06f9]{4,24}$/.test(user));
    if (op === 'recoverProof') return {proof: (await recovery(user, code)).proof};
    const auth = await credentials(user, password);
    if (op === 'credential') return {password: auth.proof};

    let pub, raw;
    try {
      if (op === 'create') {
        const pair = await crypto.subtle.generateKey(curve, true, ['deriveBits']);
        pub = hex(await crypto.subtle.exportKey('raw', pair.publicKey));
        raw = new Uint8Array(await crypto.subtle.exportKey('pkcs8', pair.privateKey));
      } else {
        pub = vault.pub;
        await publicKey(pub);
        raw = op === 'recover'
          ? await decrypt((await recovery(user, code)).key, context('backup', user, pub), bytes(vault.backup, 110, 256))
          : await decrypt(auth.key, context('login', user, pub), bytes(vault.wrapped, 110, 256));
        await privateKey(raw);
      }
      const local = await session(pub, raw);
      if (op === 'unlock') return {local};
      const next = hex(random(20)).match(/.{5}/g).join('-');
      const reset = await recovery(user, next);
      const wrapped = await encrypt(auth.key, context('login', user, pub), raw);
      const backup = await encrypt(reset.key, context('backup', user, pub), raw);
      return {password: auth.proof, vault: {pub, wrapped, backup, proof: reset.proof}, code: next, local};
    } finally {
      raw?.fill(0);
    }
  }

  async function conversation(input) {
    const {op, local, peer, channel, sender, recipient, id} = input;
    check(typeof local === 'string' && local.length < 1024);
    const {pub, handle, sealed} = JSON.parse(local);
    const group = op === 'sealGroup' || op === 'openGroup' || op === 'revealGroup';
    // Only the sender's own group envelope may target their own key.
    if (group) check((sender === recipient) === (pub === peer));
    else check(pub !== peer);
    const other = await publicKey(peer);
    const pair = [pub, peer].sort();
    const raw = await decrypt(await tabKey(handle), context('tab', pub), bytes(sealed, 110, 256));
    let key;
    try {
      key = await privateKey(raw);
    } finally {
      raw.fill(0);
    }
    if (op === 'fingerprint') {
      const digest = hex(await crypto.subtle.digest('SHA-256', context('verify', pair)));
      return {fingerprint: digest.toUpperCase().match(/.{4}/g).join(' ')};
    }
    check([sender, recipient, id].every(v => typeof v === 'string' && uuid.test(v)));
    let aad, salt;
    if (group) {
      const {room, epoch, reply = null} = input;
      check([room, epoch].every(v => typeof v === 'string' && uuid.test(v)));
      check(reply === null || (typeof reply === 'string' && uuid.test(reply) && reply !== id));
      // Separate direct, room and membership contexts. Each joined member
      // receives only the envelope bound to their identity and reply link.
      salt = context('group', pair, room, epoch);
      aad = context('group-message', pair, room, epoch, sender, recipient, id, reply);
    } else {
      check(sender !== recipient);
      text(channel, 1, 256);
      salt = context('dm', pair);
      aad = context('message', pair, channel, sender, recipient, id);
    }
    const shared = await crypto.subtle.deriveBits({name: 'ECDH', public: other}, key, 256);
    const base = await root(new Uint8Array(shared));
    // A report can hand over the key of one message. The identity, both parties,
    // the conversation and the message ID are part of it, so it opens nothing else.
    if (op === 'reveal' || op === 'revealGroup') {
      return {key: hex(await crypto.subtle.deriveBits(kdf(salt, aad), base, 256))};
    }
    const messageKey = await secretKey(base, salt, aad);
    const limit = group ? 600 : 1200;
    if (op === 'seal' || op === 'sealGroup') {
      return {box: await encrypt(messageKey, aad, encoder.encode(text(input.body, 1, limit)))};
    }
    const plain = await decrypt(messageKey, aad, bytes(input.box, 29, 28 + 4 * limit));
    try {
      return {body: text(decoder.decode(plain), 1, limit)};
    } finally {
      plain.fill(0);
    }
  }

  // The owner's copy of the whole site, for keeping somewhere else. It is
  // useless without the password, which never leaves this page.
  const packed = async (data, Stream) => new Uint8Array(await new Response(
    new Blob([data]).stream().pipeThrough(new Stream('gzip'))).arrayBuffer());
  async function archiveKey(password, salt) {
    const pw = await crypto.subtle.importKey('raw', encoder.encode(text(password, 12, 128)),
      'PBKDF2', false, ['deriveKey']);
    return crypto.subtle.deriveKey({name: 'PBKDF2', hash: 'SHA-256', salt, iterations: 600000},
      pw, aes, false, ['encrypt', 'decrypt']);
  }
  globalThis.ghArchive86 = async (password, content) => {
    try {
      const salt = random(16), iv = random(12), made = new Date().toISOString();
      const cipher = new Uint8Array(await crypto.subtle.encrypt(
        {name: 'AES-GCM', iv, additionalData: context('archive', made), tagLength: 128},
        await archiveKey(password, salt), await packed(content, CompressionStream)));
      let body = '';
      for (let i = 0; i < cipher.length; i += 24576) {
        body += btoa(String.fromCharCode(...cipher.subarray(i, i + 24576)));
      }
      return JSON.stringify({ghareeb: 'backup-1', made, salt: hex(salt), iv: hex(iv)}) + '\n' + body + '\n';
    } catch {
      throw new Error('gh_vault');
    }
  };
  globalThis.ghUnarchive86 = async (password, file) => {
    try {
      const [head, body] = file.split('\n');
      const {ghareeb, made, salt, iv} = JSON.parse(head);
      check(ghareeb === 'backup-1');
      const plain = await crypto.subtle.decrypt(
        {name: 'AES-GCM', iv: bytes(iv, 12), additionalData: context('archive', made), tagLength: 128},
        await archiveKey(password, bytes(salt, 16)), Uint8Array.from(atob(body), c => c.charCodeAt(0)));
      return decoder.decode(await packed(plain, DecompressionStream));
    } catch {
      throw new Error('gh_vault');
    }
  };

  globalThis.ghVault49 = async encoded => {
    try {
      check(typeof encoded === 'string' && encoded.length <= 32768);
      const input = JSON.parse(encoded);
      switch (input.op) {
        case 'create': case 'credential': case 'unlock': case 'recoverProof': case 'recover': case 'rotate':
          return JSON.stringify(await account(input));
        case 'fingerprint': case 'seal': case 'open': case 'sealGroup': case 'openGroup': case 'reveal': case 'revealGroup':
          return JSON.stringify(await conversation(input));
        default: throw new Error();
      }
    } catch {
      throw new Error('gh_vault');
    }
  };
})();

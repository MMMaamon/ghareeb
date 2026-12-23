// Browser operations only. The Dart account client authenticates the endpoint
// with Ghareeb. Neither this bridge nor the worker receives login credentials.
(() => {
  'use strict';
  const script = '/gh-worker-73.js';
  const leaseKey = 'ghareeb.push.lease.v1';
  const tag = 'ghareeb-activity';
  let epoch = 0, prepared = null, pending = null;
  const mode = () => {
    if (!window.isSecureContext || window.top !== window) return 'unsupported';
    const apple = /iPad|iPhone|iPod/.test(navigator.userAgent) ||
      (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
    if (apple && !navigator.standalone && !window.matchMedia('(display-mode: standalone)').matches) {
      return 'install';
    }
    if (!('Notification' in window)) return 'unsupported';
    if (Notification.permission === 'denied') return 'denied';
    return navigator.serviceWorker && 'PushManager' in window ? 'push' : 'foreground';
  };

  // This random marker is not an account identifier, endpoint, or session
  // credential. A sign-out in a stale tab cannot cancel a newer tab's alerts.
  let inMemory = '';
  function marker(store) {
    try { return window[store].getItem(leaseKey) || ''; } catch { return ''; }
  }
  function put(store, value) {
    try {
      if (value) window[store].setItem(leaseKey, value);
      else window[store].removeItem(leaseKey);
    } catch { /* Storage can be disabled. Server session expiry still applies. */ }
  }
  function active() { return marker('localStorage') || inMemory; }
  function local() { return marker('sessionStorage') || inMemory; }
  function takeLease() {
    const id = Array.from(crypto.getRandomValues(new Uint8Array(16)),
      byte => byte.toString(16).padStart(2, '0')).join('');
    put('sessionStorage', id);
    put('localStorage', id);
    inMemory = id;
    return id;
  }
  const exclusive = task => navigator.locks ?
    navigator.locks.request('ghareeb-push', task) : task();
  const ours = registration => registration?.active?.scriptURL === new URL(script, location.origin).href;
  async function current() {
    const r = await navigator.serviceWorker?.getRegistration('/');
    return ours(r) ? r : null;
  }
  async function prepare() {
    const r = await navigator.serviceWorker.register(script, {scope: '/', updateViaCache: 'none'});
    if (ours(r)) return r;
    const ready = await navigator.serviceWorker.ready;
    if (!ours(ready)) throw Error('worker');
    return ready;
  }
  function serverKey(value) {
    if (typeof value !== 'string' || !/^[A-Za-z0-9_-]{87}$/.test(value)) throw Error('key');
    const bytes = Uint8Array.from(atob(value.replace(/-/g, '+').replace(/_/g, '/') + '='),
      ch => ch.charCodeAt(0));
    if (bytes.length !== 65 || bytes[0] !== 4) throw Error('key');
    return bytes;
  }
  async function clear(registration, endpoint, lease) {
    if (!registration || !lease || active() !== lease) return false;
    const sub = await registration.pushManager.getSubscription();
    if (active() !== lease || (endpoint && sub && sub.endpoint !== endpoint)) return false;
    if (sub && !await sub.unsubscribe() && await registration.pushManager.getSubscription()) return false;
    if (active() !== lease) return false;
    put('localStorage', '');
    put('sessionStorage', '');
    inMemory = '';
    try {
      const open = await registration.getNotifications({tag});
      if (!active()) open.forEach(n => n.close());
    } catch { /* Optional cleanup of already visible alerts. */ }
    return true;
  }

  // Never bind an existing endpoint to a new tab until the authenticated
  // server accepts it. A failed transfer restores the previous browser owner.
  async function rollback() {
    const operation = pending;
    pending = null;
    if (!operation || active() !== operation.lease) return;
    if (operation.fresh) {
      await clear(await current(), operation.endpoint, operation.lease);
    } else {
      put('localStorage', operation.shared);
      put('sessionStorage', operation.tab);
      inMemory = operation.tab;
    }
  }
  function rememberWindow(registration) {
    registration?.active?.postMessage?.({type: 'ghareeb-push-owner'});
  }
  async function run(input) {
    const generation = epoch;
    const valid = () => generation === epoch;
    if (input.op === 'release') {
      epoch++;
      if (pending) await exclusive(rollback);
      const lease = local();
      if (lease && active() === lease) {
        await exclusive(async () => clear(await current(), '', lease));
      }
      if (local() === lease) {
        put('sessionStorage', '');
        inMemory = '';
      }
      return {mode: 'off'};
    }
    const capability = mode();
    if (input.op === 'probe') {
      const registration = capability === 'push' || capability === 'denied' ? await current() : null;
      const sub = await registration?.pushManager?.getSubscription();
      return {mode: capability, endpoint: sub?.endpoint, lease: active()};
    }
    if (input.op === 'prepare' && capability === 'push') {
      serverKey(input.key);
      prepared = await prepare();
      return {mode: 'ready'};
    }
    if (input.op === 'adopt') {
      return exclusive(async () => {
        const registration = await current();
        const sub = await registration?.pushManager.getSubscription();
        if (!valid() || !sub || sub.endpoint !== input.endpoint || active() !== input.lease) {
          return {mode: 'stale'};
        }
        if (!local() || active() !== local()) takeLease();
        rememberWindow(registration);
        return {mode: 'subscribed'};
      });
    }
    if (input.op === 'commit' || input.op === 'abort') {
      return exclusive(async () => {
        if (!valid() || !pending || input.lease !== pending.lease ||
            input.endpoint !== pending.endpoint || active() !== pending.lease) return {mode: 'stale'};
        if (input.op === 'abort') {
          await rollback();
          return {mode: 'off'};
        }
        pending = null;
        rememberWindow(prepared);
        return {mode: 'subscribed'};
      });
    }
    if (input.op === 'disable') {
      return exclusive(async () => {
        const registration = await current();
        const lease = local();
        if (!valid() || !input.endpoint || !lease || active() !== lease || (input.lease && input.lease !== lease)) return {mode: 'stale'};
        const removed = await clear(registration, input.endpoint, lease);
        return {mode: removed ? 'off' : 'error'};
      });
    }
    if (input.op !== 'enable' || capability !== 'push') return {mode: capability};
    const key = serverKey(input.key);
    // The first permission request must run synchronously in the user's gesture.
    if (Notification.permission !== 'granted') {
      const result = await Notification.requestPermission();
      if (result !== 'granted') return {mode: result === 'denied' ? 'denied' : 'dismissed'};
    }
    return exclusive(async () => {
      const registration = prepared || await prepare();
      let sub = await registration.pushManager.getSubscription();
      if (!valid() || active() !== input.lease) return {mode: 'stale'};
      const prior = new Uint8Array(sub?.options?.applicationServerKey || 0);
      if (prior.length && !key.every((b, i) => b === prior[i])) {
        if (!await sub.unsubscribe()) throw Error('rotation');
        sub = null;
      }
      const fresh = !sub;
      if (!valid()) return {mode: 'stale'};
      sub ||= await registration.pushManager.subscribe({userVisibleOnly: true, applicationServerKey: key});
      if (!valid()) {
        if (fresh) await sub.unsubscribe();
        return {mode: 'stale'};
      }
      const shared = active(), tab = local();
      const lease = takeLease();
      pending = {shared, tab, lease, endpoint: sub.endpoint, fresh};
      return {mode: 'subscribed', endpoint: sub.endpoint, lease};
    });
  }
  window.ghPush73 = async raw => {
    try { return JSON.stringify(await run(JSON.parse(raw))); }
    catch { return '{"mode":"error"}'; }
  };
})();

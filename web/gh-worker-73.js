// No fetch handler or cache. No session credentials, post text, names or
// message bodies enter the notification, even if a payload is supplied.
'use strict';
self.addEventListener('install', event => event.waitUntil(self.skipWaiting()));
self.addEventListener('activate', event => event.waitUntil(self.clients.claim()));
let ownerWindow;
function liveTab(tab) {
  if (!tab?.url) return false;
  const url = new URL(tab.url);
  return url.origin === self.location.origin && url.pathname === '/' &&
    !url.searchParams.has('demo') && !url.searchParams.has('guest');
}
self.addEventListener('message', event => {
  if (event.data?.type === 'ghareeb-push-owner' && liveTab(event.source)) {
    ownerWindow = event.source.id;
  }
});
self.addEventListener('push', event => {
  const language = (self.navigator?.language || 'ar').split('-')[0];
  const titles = {
    ar: 'غريب · عندك نشاط جديد', en: 'Ghareeb · New activity',
    de: 'Ghareeb · Neue Aktivität', fr: 'Ghareeb · Nouvelle activité',
    es: 'Ghareeb · Nueva actividad', ko: 'Ghareeb · 새 활동',
    ru: 'Ghareeb · Новая активность', tr: 'Ghareeb · Yeni etkinlik',
    zh: 'Ghareeb · 新动态',
  };
  event.waitUntil(self.registration.showNotification(titles[language] || titles.ar, {
    tag: 'ghareeb-activity', renotify: false, icon: '/icons/Icon-192.png',
    dir: language === 'ar' || !titles[language] ? 'rtl' : 'ltr',
  }));
});
self.addEventListener('notificationclick', event => {
  event.notification.close();
  event.waitUntil((async () => {
    const home = new URL('/', self.location.origin);
    const tabs = await self.clients.matchAll({type: 'window', includeUncontrolled: true});
    const live = tabs.filter(liveTab);
    const owner = live.find(tab => tab.id === ownerWindow);
    for (const tab of owner ? [owner] : live) {
      try { await tab.focus(); return; } catch { /* Try the next window. */ }
    }
    await self.clients.openWindow(home.href);
  })());
});

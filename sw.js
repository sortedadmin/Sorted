const CACHE_NAME = 'sorted-cache-v25';
const APP_SHELL = [
  './',
  './index.html',
  './manifest.json',
  './home-mascot.png',
  './home-bags.png',
  './home-tech.png',
  './DMSans-Medium.ttf',
  './DMSans-Bold.ttf',
  './icon-192.png',
  './icon-512.png',
  './icon-maskable-192.png',
  './icon-maskable-512.png'
];

// Install: pre-cache the app shell
self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => cache.addAll(APP_SHELL))
      .then(() => self.skipWaiting())
  );
});

// Activate: clean up old caches
self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(
        keys.filter((key) => key !== CACHE_NAME)
            .map((key) => caches.delete(key))
      )
    ).then(() => self.clients.claim())
  );
});

// Push: show the notification even when the app is closed
self.addEventListener('push', (event) => {
  let data = {};
  try { data = event.data.json(); } catch (e) {}
  event.waitUntil(Promise.all([
    // Keep the app icon number current while the app is closed
    typeof data.count === 'number' && self.navigator.setAppBadge
      ? (data.count ? self.navigator.setAppBadge(data.count) : self.navigator.clearAppBadge()).catch(() => {})
      : null,
    self.registration.showNotification(data.title || 'SORTED', {
      body: data.body || '',
      icon: './icon-192.png',
      badge: './icon-192.png',
      silent: false,
      vibrate: [200, 100, 200],
      tag: data.id || 'sorted',
      renotify: true,
      data: { link: data.link || null }
    }),
    // An open app also plays its own beep
    self.clients.matchAll({ type: 'window' }).then((list) =>
      list.forEach((c) => c.postMessage({ type: 'push' })))
  ]));
});

// Tapping a notification opens the order it is about
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  const link = (event.notification.data && event.notification.data.link) || { tab: 'orders' };
  event.waitUntil(
    self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((list) => {
      const open = list.find((c) => c.url.startsWith(self.registration.scope));
      if (!open) return self.clients.openWindow('./?go=' + encodeURIComponent(JSON.stringify(link)));
      open.postMessage({ type: 'open', link });
      return open.focus();
    })
  );
});

// Fetch: network-first for navigation/HTML (so app updates are picked up),
// cache-first for everything else (icons, static assets)
self.addEventListener('fetch', (event) => {
  const req = event.request;

  // Only handle GET requests; let everything else (POST to Firebase, etc.) pass through
  if (req.method !== 'GET') return;

  // Don't try to cache cross-origin requests (Firebase, CDN fonts, images, etc.)
  // Just let the browser handle those normally.
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;

  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req)
        .then((res) => {
          const resClone = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, resClone));
          return res;
        })
        .catch(() => caches.match('./index.html'))
    );
    return;
  }

  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        const resClone = res.clone();
        caches.open(CACHE_NAME).then((cache) => cache.put(req, resClone));
        return res;
      }).catch(() => cached);
    })
  );
});

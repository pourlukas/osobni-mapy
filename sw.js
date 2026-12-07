/* Service worker Osobních map
   - stránka aplikace: vždy nejdřív z internetu (ať je vidět nejnovější verze), bez signálu z mezipaměti
   - knihovny z CDN a ikony: z mezipaměti (rychlejší start)
   - data (Supabase), mapové dlaždice a vyhledávání se neukládají */
const CACHE = 'osobni-mapy-v1';
const SHELL = ['./', './manifest.webmanifest', './icon-192.png', './icon-512.png'];
const CDN = /^https:\/\/(unpkg\.com|cdn\.jsdelivr\.net)\//;

self.addEventListener('install', (event) => {
  self.skipWaiting();
  event.waitUntil(caches.open(CACHE).then((cache) => cache.addAll(SHELL)));
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) if (key !== CACHE) await caches.delete(key);
    await self.clients.claim();
  })());
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Stránka aplikace: síť → při výpadku uložená kopie
  if (req.mode === 'navigate') {
    event.respondWith(
      fetch(req)
        .then((res) => {
          const copy = res.clone();
          caches.open(CACHE).then((cache) => cache.put('./', copy));
          return res;
        })
        .catch(() => caches.match('./'))
    );
    return;
  }

  // Knihovny a vlastní soubory: mezipaměť → síť
  if (CDN.test(req.url) || url.origin === self.location.origin) {
    event.respondWith(
      caches.match(req).then((hit) => hit || fetch(req).then((res) => {
        if (res.ok) {
          const copy = res.clone();
          caches.open(CACHE).then((cache) => cache.put(req, copy));
        }
        return res;
      }))
    );
  }
});

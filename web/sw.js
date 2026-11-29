'use strict';
// Woodplanner Service Worker: hält die App für den Offline-Betrieb vor.
//
// - install: lädt alle Dateien aus precache_manifest.json (von
//   `flutter build web --web-content-hash` erzeugt) in einen Cache, dessen
//   Name die Build-Version trägt (?v=… aus index.html).
// - activate: löscht Caches älterer Versionen.
// - fetch: Seitenaufrufe, index.html und flutter_bootstrap.js zuerst aus dem
//   Netz (damit neue Versionen ankommen), sonst aus dem Cache; alles andere
//   zuerst aus dem Cache, sonst aus dem Netz (und dann zwischengespeichert).

const PREFIX = 'woodplanner-';
const VERSION = new URL(self.location.href).searchParams.get('v') || 'dev';
const CACHE = PREFIX + VERSION;

// Renderer-Varianten, die ein JS-Build nicht lädt; sie werden nicht
// vorab geladen, aber bei Bedarf zwischengespeichert.
const SKIP = [/^canvaskit\/skwasm/, /^canvaskit\/wimp/, /^canvaskit\/webparagraph\//, /\.symbols$/, /\.map$/];

const NETWORK_FIRST = new Set(['', 'index.html', 'flutter_bootstrap.js']);

function scopeUrl(path) {
  return new URL(path, self.registration.scope).href;
}

function relPath(url) {
  const scope = self.registration.scope;
  return url.startsWith(scope) ? url.slice(scope.length).split(/[?#]/)[0] : null;
}

self.addEventListener('install', (event) => {
  event.waitUntil((async () => {
    const res = await fetch(scopeUrl('precache_manifest.json'), { cache: 'no-store' });
    if (!res.ok) throw new Error('precache_manifest.json fehlt: ' + res.status);
    const manifest = await res.json();
    const urls = manifest.entries
      .map((e) => e.url)
      .filter((u) => !SKIP.some((re) => re.test(u)));
    if (!urls.includes('index.html')) urls.push('index.html');
    const cache = await caches.open(CACHE);
    await cache.addAll(urls.map((u) => new Request(scopeUrl(u), { cache: 'reload' })));
    await self.skipWaiting();
  })());
});

self.addEventListener('activate', (event) => {
  event.waitUntil((async () => {
    for (const key of await caches.keys()) {
      if (key.startsWith(PREFIX) && key !== CACHE) await caches.delete(key);
    }
    await self.clients.claim();
  })());
});

async function networkFirst(request, cacheKey) {
  const cache = await caches.open(CACHE);
  try {
    const res = await fetch(request);
    if (res.ok) await cache.put(cacheKey, res.clone());
    return res;
  } catch (e) {
    const hit = await cache.match(cacheKey);
    if (hit) return hit;
    throw e;
  }
}

async function cacheFirst(request) {
  const cache = await caches.open(CACHE);
  const hit = await cache.match(request, { ignoreSearch: true });
  if (hit) return hit;
  const res = await fetch(request);
  if (res.ok && res.type === 'basic') await cache.put(request, res.clone());
  return res;
}

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const path = relPath(req.url);
  if (path === null) return; // fremde Herkunft oder außerhalb des Scopes
  if (path === 'sw.js' || path === 'precache_manifest.json') return;
  if (req.mode === 'navigate' || NETWORK_FIRST.has(path)) {
    const key = req.mode === 'navigate' || path === '' ? scopeUrl('index.html') : scopeUrl(path);
    event.respondWith(networkFirst(req, key));
    return;
  }
  event.respondWith(cacheFirst(req));
});

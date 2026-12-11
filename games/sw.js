// ext/game/web/sw.js -- Zero-dependency offline-first Service Worker for the AlienGames Mobile PWA.
// Caches all 9 zero-import Wasm32 games, WebGL2/AudioWorklet assets, and Live .aln Studio for instant offline play.
const CACHE_NAME = 'alien-games-pwa-v6';
const MAX_CACHE_ENTRIES = 128;
const CORE_URLS = [
  './',
  './index.html',
  './manifest.webmanifest',
  './assets/apple-touch-icon.png',
  './assets/icon-192.png',
  './assets/icon-512.png',
  './manifest.json',
  './assets/alien_game_ui.css',
  './assets/alien_game_host.mjs',
  './assets/game_share.mjs',
  './assets/game_render_gl.mjs',
  './assets/game_audio.mjs',
  './assets/game_audio_worklet.mjs',
  './assets/game_store.mjs',
  './assets/game_remote_stream.mjs',
  './assets/game_rollback_net.mjs',
  './assets/game_mutator_worker.mjs',
  './assets/alien_games_livec.wasm',
  './assets/adsp_game_sfx.unshared.wasm',
  './assets/alien-games-icon-dark.svg',
  './assets/alien-games-icon.svg',
  './assets/alien-games-banner-dark.svg',
  './plasma_rift/', './plasma_rift/plasma_rift.wasm',
  './hyperion_3d/', './hyperion_3d/hyperion_3d.wasm',
  './aether_drift_3d/', './aether_drift_3d/aether_drift_3d.wasm',
  './void_sentinel_3d/', './void_sentinel_3d/void_sentinel_3d.wasm',
  './saucer_breaker/', './saucer_breaker/saucer_breaker.wasm',
  './nebula_drop/', './nebula_drop/nebula_drop.wasm',
  './swarm_gliese/', './swarm_gliese/swarm_gliese.wasm',
  './kepler_dash/', './kepler_dash/kepler_dash.wasm',
  './titan_defense/', './titan_defense/titan_defense.wasm',
  './studio/', './rollback-lab/', './live-remote/'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME)
      .then((cache) => Promise.allSettled(CORE_URLS.map((u) => cache.add(u))))
      .then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k))))
      .then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  const scopePath = self.registration ? new URL(self.registration.scope).pathname : '/';
  if (!url.pathname.startsWith(scopePath)) return;
  // Normalize cache key by stripping ?agmp= / ?replay= query strings so offline links hit cache without unbounded growth.
  const cacheKey = new Request(url.origin + url.pathname);
  event.respondWith(
    caches.open(CACHE_NAME).then((cache) =>
      cache.match(cacheKey).then((cached) => {
        const net = fetch(req).then(async (resp) => {
          if (resp && resp.status === 200 && resp.type === 'basic') {
            const copy = resp.clone();
            try {
              const keys = await cache.keys();
              if (cached || keys.length < MAX_CACHE_ENTRIES) await cache.put(cacheKey, copy);
            } catch (_) {}
          }
          return resp;
        }).catch(() => cached || new Response('Offline', { status: 503, headers: { 'Content-Type': 'text/plain' } }));
        if (cached) {
          event.waitUntil(net);
          return cached;
        }
        return net;
      })
    )
  );
});

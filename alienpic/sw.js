// sw.js: durable multi-generation PWA worker (docs/ALIEN-UI-DESIGN.md §7.3).
// Single-blob ./__sw_state.json in "alienpic-pins", every shared transition under
// the "alienpic-sw-state" Web Lock, Scoped-Lookup Guard before any caches.match,
// reservation-scoped readiness, locked navigation pin + subresource CAS, verified
// passthrough upgrade and write-before-delete pruneLocked(). Never registered in dev.
"use strict";
// build_web.aln substitutes the generation and per-file SHA-256 digests.
const RELEASE_MANIFEST = self.__ALIEN_RELEASE__ || {"gen":"101ec382d303","files":{"./index.html":"b8b96ee7f62d33fb46005d8e8252ddf7243e9a002b1fd1182521db8c124e7e6b","./manifest.webmanifest":"03c7797835e63276e5a899874b189f9eb804c724913ffb0bece337710e017f80","./v/101ec382d303/alien_touch_core.wasm":"663cdd16f796f3b0d3125c9c10c55f770b7d67a365dddb3479b00715f0c0f48d","./v/101ec382d303/alienpic.aot.wasm":"81d0631106a9601293061db2de6dd41b6aeeea3cf38739043022815dc5a915a6","./v/101ec382d303/alienpic_db.wasm":"a04ea43513b75e1f3f7c499c5aff8265a597eaca0c2f186071473a2598044e55","./v/101ec382d303/alien_touch_web.mjs":"4ddfb4afa4ba612a1e19e1ff963a7fe3bd3e183a2e3a4d766674e7a8b93db42e","./v/101ec382d303/alienpic_web.mjs":"ac08cbc2320f5f0a264aca8f64f0329b6efb3d4527347066aa7ab3d2698b9d88","./v/101ec382d303/db.mjs":"5a17835404352741e5dfac891851e86a9d9a4d23c95efe084c885f8ed9db27bf","./v/101ec382d303/styles.css":"5a69ef902c40894c1d37de372a6fb2186019ca4d086357f9ddee6c3bde863f82","./v/101ec382d303/assets/icon-192.png":"4fb38662dffa81b2b5e8cd559b2fb6e6f0cd90c9366e7dc7adf2f676fcfa873e","./v/101ec382d303/assets/icon-512.png":"06ce0e70c14985e56bb9d3014a996aa7ed65110593882ebf063d2bf3e11ec9d6","./v/101ec382d303/assets/icon_feed.svg":"2f9f61990573e25526e705d4b6095dce446a0a3126d4d41a01d7f3eb648ff33d","./v/101ec382d303/assets/icon_worlds.svg":"e899aee93982d84e40b4466829a67233b4d25fbb4792af6c2de1253b773ca90d","./v/101ec382d303/assets/icon_studio.svg":"004fc6ecc8d06d2a1eef3b30a199f47282de2bdceda4cf5b875bb332f23da349"}};
const GEN = RELEASE_MANIFEST.gen, FILES = RELEASE_MANIFEST.files;
const STATE_URL = "./__sw_state.json", META = "alienpic-pins", LOCK = "alienpic-sw-state";
const GEN_RE = /^[0-9a-f]{12}$/, CACHE_RE = /^alienpic-rel-[0-9a-f]{12}-[0-9a-f]{16}$/;

const abs = (rel) => new URL(rel, self.registration.scope).href;
const hex = (b) => Array.from(new Uint8Array(b), (x) => x.toString(16).padStart(2, "0")).join("");
const sha256 = async (buf) => hex(await crypto.subtle.digest("SHA-256", buf));
const e503 = () => new Response("", { status: 503, statusText: "Service Unavailable" });
const mk = (buf, res) => new Response(buf, { headers: { "content-type": res.headers.get("content-type") || "application/octet-stream" } });
/** Runs fn with the cross-worker state lock held (non-reentrant). */
const locked = (fn) => navigator.locks.request(LOCK, fn);

async function readState() {
  let s = null;
  try { const r = await (await caches.open(META)).match(abs(STATE_URL)); s = r ? await r.json() : null; } catch { s = null; }
  s = s && typeof s === "object" ? s : {};
  return { gen_cache: s.gen_cache || {}, activated_gens: Array.isArray(s.activated_gens) ? s.activated_gens : [],
    pending_gen: s.pending_gen || {}, client_pin: s.client_pin || {} };
}
/** ONE atomic put of the whole state document. */
async function writeState(s) {
  await (await caches.open(META)).put(abs(STATE_URL), new Response(JSON.stringify(s), { headers: { "content-type": "application/json" } }));
}
/** Scoped-Lookup Guard: only a well-formed cache name owned by generation g. */
function guardName(name, g) {
  return typeof name === "string" && name.startsWith("alienpic-rel-" + g + "-") && CACHE_RE.test(name);
}
/** Guarded scoped lookup; an absent/invalid pointer is a miss WITHOUT calling caches.match. */
async function scopedMatch(s, g, key) {
  const name = s.gen_cache[g];
  return guardName(name, g) ? caches.match(key, { cacheName: name }) : undefined;
}
async function complete(s, g) {
  if (!guardName(s.gen_cache[g], g) || g !== GEN) return false;
  for (const [rel, sha] of Object.entries(FILES)) {
    const r = await scopedMatch(s, g, abs(rel));
    if (!r || (await sha256(await r.arrayBuffer())) !== sha) return false;
  }
  return true;
}

async function install() {
  const g = GEN, stageName = "alienpic-rel-" + g + "-" + hex(crypto.getRandomValues(new Uint8Array(8)));
  const ready = await locked(async () => {
    const s = await readState(), wasActive = s.pending_gen[g]?.wasActive === true || s.activated_gens.includes(g);
    s.activated_gens = s.activated_gens.filter((x) => x !== g);
    s.pending_gen[g] = { ts: Date.now(), wasActive, stageName, ready: false };
    const done = await complete(s, g);
    if (done) s.pending_gen[g].ready = true;
    await writeState(s);
    return done;
  });
  if (ready) return;
  let ok = true;
  try {
    const stage = await caches.open(stageName);
    for (const [rel, sha] of Object.entries(FILES)) {
      const res = await fetch(abs(rel), { cache: "no-store" });
      const buf = res.ok ? await res.arrayBuffer() : null;
      if (!buf || (await sha256(buf)) !== sha) throw new Error("verify " + rel);
      await stage.put(abs(rel), mk(buf, res));
    }
  } catch { ok = false; }
  await locked(async () => {
    const s = await readState(), p = s.pending_gen[g];
    if (p?.stageName !== stageName) { await caches.delete(stageName); throw new Error("reservation lost"); }
    if (ok) { s.gen_cache[g] = stageName; p.ready = true; await writeState(s); return; }
    await caches.delete(stageName);
    delete s.pending_gen[g];
    if (p.wasActive && !s.activated_gens.includes(g)) s.activated_gens.push(g);
    await writeState(s);
    throw new Error("install verification failed");
  });
}

async function activate() {
  await locked(async () => {
    const s = await readState();
    delete s.pending_gen[GEN];
    if (!s.activated_gens.includes(GEN)) s.activated_gens.push(GEN);
    if (!(await complete(s, GEN))) console.warn("alienpic sw: active cache incomplete, relying on verified re-hydration");
    await writeState(s);
    await pruneLocked();
  });
}

/** Prunes superseded generations. MUST be called with the state lock ALREADY held. */
async function pruneLocked() {
  const liveIds = (await self.clients.matchAll({ includeUncontrolled: true })).map((c) => c.id), now = Date.now();
  const s = await readState(), reg = self.registration, staging = !!(reg.installing || reg.waiting);
  for (const id of Object.keys(s.client_pin)) {
    if (!liveIds.includes(id) && !(now - s.client_pin[id].ts < 30000)) delete s.client_pin[id];
  }
  for (const g of Object.keys(s.pending_gen)) {
    const p = s.pending_gen[g];
    if (!staging || (p.ready !== true && now - p.ts > 86400000)) {
      delete s.pending_gen[g];
      if (p.wasActive && !s.activated_gens.includes(g)) s.activated_gens.push(g);
    }
  }
  const del = [];
  if (liveIds.every((id) => s.client_pin[id])) {
    const pinned = new Set(Object.values(s.client_pin).map((p) => p.gen));
    const toDelete = s.activated_gens.filter((g) => g !== GEN && !s.pending_gen[g] && !pinned.has(g));
    for (const g of toDelete) { if (s.gen_cache[g]) del.push(s.gen_cache[g]); delete s.gen_cache[g]; }
    s.activated_gens = s.activated_gens.filter((g) => !toDelete.includes(g));
    const keep = new Set([...Object.values(s.gen_cache), ...Object.values(s.pending_gen).map((p) => p.stageName)]);
    for (const n of await caches.keys()) if (n.startsWith("alienpic-rel-") && !keep.has(n)) del.push(n);
  }
  await writeState(s); // write BEFORE delete: a crash leaves only a harmless orphan
  for (const n of new Set(del)) await caches.delete(n);
}

async function fetchVerified(key, sha) {
  try {
    const res = await fetch(key, { cache: "no-store" });
    const buf = res.ok ? await res.arrayBuffer() : null;
    return buf && sha && (await sha256(buf)) === sha ? mk(buf, res) : null;
  } catch { return null; }
}
/** Re-put verified bytes into the CURRENT active cache only if it still exists (never recreate). */
async function rehydrate(key, res, pinId) {
  await locked(async () => {
    const s = await readState(), name = s.gen_cache[GEN];
    if (guardName(name, GEN) && (await caches.has(name))) await (await caches.open(name)).put(key, res.clone());
    if (pinId) { s.client_pin[pinId] = { gen: GEN, ts: Date.now(), mode: "cached" }; await writeState(s); }
  });
  return res;
}

async function navigate(e) {
  const cid = e.resultingClientId || "", key = abs("./index.html");
  const hit = await locked(async () => {
    const s = await readState(), r = await scopedMatch(s, GEN, key);
    if (r && cid) { s.client_pin[cid] = { gen: GEN, ts: Date.now(), mode: "cached" }; await writeState(s); }
    return r;
  });
  if (hit) return hit;
  let res, buf;
  try { res = await fetch(key, { cache: "no-store" }); buf = res.ok ? await res.arrayBuffer() : null; } catch { buf = null; }
  if (!buf) return e503();
  const served = /<meta name="alien-gen" content="([^"]*)">/.exec(new TextDecoder().decode(buf))?.[1];
  if (!served || !GEN_RE.test(served)) return e503();
  if (served === GEN) {
    if ((await sha256(buf)) !== FILES["./index.html"]) return e503();
    return rehydrate(key, mk(buf, res), cid);
  }
  await locked(async () => {
    const s = await readState();
    if (cid) { s.client_pin[cid] = { gen: served, ts: Date.now(), mode: "passthrough" }; await writeState(s); }
  });
  self.registration.update().catch(() => {});
  return mk(buf, res);
}

async function subresource(e, g, rel) {
  if (!GEN_RE.test(g)) return e503();
  const key = abs(rel), cid = e.clientId || "";
  let hit;
  if (!cid) {
    if (g !== GEN) return e503();
    hit = await locked(async () => scopedMatch(await readState(), GEN, key));
  } else {
    const r = await locked(async () => {
      const s = await readState();
      if (!s.client_pin[cid]) { s.client_pin[cid] = { gen: g, ts: Date.now(), mode: "cached" }; await writeState(s); }
      const pin = s.client_pin[cid];
      return g !== pin.gen ? null : { pin, hit: await scopedMatch(s, g, key) };
    });
    if (!r) return e503();
    hit = r.hit;
    if (r.pin.mode === "passthrough") {
      if (hit && r.pin.gen === GEN) {
        await locked(async () => {
          const s = await readState(), q = s.client_pin[cid];
          if (q && q.gen === r.pin.gen && q.mode === "passthrough") { q.mode = "cached"; await writeState(s); }
        });
        return hit;
      }
      if (!hit && r.pin.gen !== GEN) return fetch(e.request);
    }
  }
  if (hit) return hit;
  if (g !== GEN) return e503();
  const res = await fetchVerified(key, FILES[rel]);
  return res ? rehydrate(key, res, "") : e503();
}

function route(e) {
  const req = e.request, u = new URL(req.url), scope = new URL(self.registration.scope);
  if (req.method !== "GET" || u.origin !== scope.origin || !u.pathname.startsWith(scope.pathname)) return null;
  const rel = u.pathname.slice(scope.pathname.length);
  if (req.mode === "navigate" && (rel === "" || rel === "index.html")) return navigate(e);
  const m = /^v\/([^/]*)\//.exec(rel);
  return m ? subresource(e, m[1], "./" + rel) : null;
}

async function pinGen(clientId, gen) {
  await locked(async () => {
    const s = await readState();
    if (!s.client_pin[clientId]) { s.client_pin[clientId] = { gen, ts: Date.now(), mode: "cached" }; await writeState(s); }
    await pruneLocked();
  });
}

self.addEventListener("install", (e) => e.waitUntil(install()));
self.addEventListener("activate", (e) => e.waitUntil(activate()));
self.addEventListener("fetch", (e) => { const p = route(e); if (p) e.respondWith(p); });
self.addEventListener("message", (e) => {
  const d = e.data || {};
  if (d.type === "ALIEN_ACTIVATE_UPDATE") self.skipWaiting();
  else if (d.type === "ALIEN_PIN_GEN" && GEN_RE.test(d.gen) && e.source?.id) e.waitUntil(pinGen(e.source.id, d.gen));
});

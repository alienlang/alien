// sw.js: durable multi-generation PWA worker (docs/ALIEN-UI-DESIGN.md §7.3).
// Single-blob ./__sw_state.json in "alienpic-pins", every shared transition under
// the "alienpic-sw-state" Web Lock, Scoped-Lookup Guard before any caches.match,
// reservation-scoped readiness, locked navigation pin + subresource CAS, verified
// passthrough upgrade and write-before-delete pruneLocked(). Never registered in dev.
"use strict";
// build_web.aln substitutes the generation and per-file SHA-256 digests.
const RELEASE_MANIFEST = self.__ALIEN_RELEASE__ || {"gen":"d24ab0014c43","files":{"./index.html":"90c169c15e37fd78ad21a28e5744df1bf502ed690dcf11b85e5c2ef276010c5b","./manifest.webmanifest":"6981ba6bf164ffbdab1ce157c79e247a43b135c6d77ab1d73a5eb9a2a2756f55","./v/d24ab0014c43/alien_touch_core.wasm":"b0cbb09f62141fae3d3b9e14a341b10181001b294930e80a13c51e2faacd75e8","./v/d24ab0014c43/alienpic.aot.wasm":"3f3fc3597047d9495788823c5248d10ef1a89c2dd96c18e7118a9b346871ba28","./v/d24ab0014c43/am_web_protocol.mjs":"8c2fbecbd46835699493ab396ee8e32ad55d128e03646900198bb8eee89b210b","./v/d24ab0014c43/am_web_codec.mjs":"d6a83a924befeab65605cabd726b0eba36243cbf0ec21023fffa1816b0cabe61","./v/d24ab0014c43/am_web_measure.mjs":"7fb8f5fa1618dd7ccf7a87bf6f4b661132c4954f52de018fdbedfde9ca755aec","./v/d24ab0014c43/am_web_native.mjs":"bbd3d156126d052595bbc69236f081c7ee781c5fc51901883a897747cbbfac80","./v/d24ab0014c43/am_web_reconciler.mjs":"5cfff7d18ff9b9f28c3ab1d481d14b17b22947728247d269f9f1f08a18313338","./v/d24ab0014c43/am_web_gestures.mjs":"c0a7fcee9dc2caaeccf4377110b2d4d938dba3ee8cfb5a27b9f8e6c8183d738c","./v/d24ab0014c43/am_web_host.mjs":"87e56bf325fa2f56d7163fc7ff65cdc9af5ff8f8c9bd7922a8630d6272bde33e","./v/d24ab0014c43/alienpic_web.mjs":"1e128a77e7e05180914bad6126ff3d228df82d29102d659a5de8141871e8a415","./v/d24ab0014c43/styles.css":"49318fb1009a443cf5ab51c91701604052f388bc9f7f7ad485a7192ef60264e2","./v/d24ab0014c43/assets/icon-192.png":"4fb38662dffa81b2b5e8cd559b2fb6e6f0cd90c9366e7dc7adf2f676fcfa873e","./v/d24ab0014c43/assets/icon-512.png":"06ce0e70c14985e56bb9d3014a996aa7ed65110593882ebf063d2bf3e11ec9d6","./v/d24ab0014c43/assets/icon_feed.svg":"2f9f61990573e25526e705d4b6095dce446a0a3126d4d41a01d7f3eb648ff33d","./v/d24ab0014c43/assets/icon_worlds.svg":"e899aee93982d84e40b4466829a67233b4d25fbb4792af6c2de1253b773ca90d","./v/d24ab0014c43/assets/icon_studio.svg":"004fc6ecc8d06d2a1eef3b30a199f47282de2bdceda4cf5b875bb332f23da349"}};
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

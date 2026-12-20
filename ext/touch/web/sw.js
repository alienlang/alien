// sw.js: durable multi-generation PWA worker (docs/ALIEN-UI-DESIGN.md #7.3).
"use strict";
// build_web.aln substitutes the generation and per-file SHA-256 digests.
const RELEASE_MANIFEST = self.__ALIEN_RELEASE__ || { gen: "000000000000", files: {} };
const GEN = RELEASE_MANIFEST.gen, FILES = RELEASE_MANIFEST.files, STATE_URL = "./__sw_state.json", META = "alienpic-pins", LOCK = "alienpic-sw-state";
const GEN_RE = /^[0-9a-f]{12}$/, CACHE_RE = /^alienpic-rel-[0-9a-f]{12}-[0-9a-f]{16}$/;
const own = (o, k) => !!o && Object.hasOwn(o, k), abs = (rel) => new URL(rel, self.registration.scope).href;
const hex = (b) => Array.from(new Uint8Array(b), (x) => x.toString(16).padStart(2, "0")).join("");
const sha256 = async (buf) => hex(await crypto.subtle.digest("SHA-256", buf));
const e503 = () => new Response("", { status: 503, statusText: "Service Unavailable" });
const mk = (buf, res) => new Response(buf, { headers: { "content-type": res.headers.get("content-type") || "application/octet-stream" } });
const locked = (fn) => navigator.locks.request(LOCK, fn), guardName = (name, g) => typeof name === "string" && name.startsWith("alienpic-rel-" + g + "-") && CACHE_RE.test(name);
const scopedMatch = async (s, g, key) => { const n = own(s.gen_cache, g) ? s.gen_cache[g] : ""; return guardName(n, g) ? caches.match(key, { cacheName: n }) : undefined; };
const writeState = async (s) => (await caches.open(META)).put(abs(STATE_URL), new Response(JSON.stringify(s), { headers: { "content-type": "application/json" } }));

async function readState() {
  let s = null;
  try { const r = await (await caches.open(META)).match(abs(STATE_URL)); s = r ? await r.json() : null; } catch { s = null; }
  s = s && typeof s === "object" ? s : {};
  const mapObj = (v) => Object.assign(Object.create(null), v && typeof v === "object" ? v : null);
  return { gen_cache: mapObj(s.gen_cache), activated_gens: Array.isArray(s.activated_gens) ? s.activated_gens : [], pending_gen: mapObj(s.pending_gen), client_pin: mapObj(s.client_pin) };
}
async function complete(s, g) {
  if (!own(s.gen_cache, g) || !guardName(s.gen_cache[g], g) || g !== GEN) return false;
  for (const [rel, sha] of Object.entries(FILES)) { const r = await scopedMatch(s, g, abs(rel)); if (!r || (await sha256(await r.arrayBuffer())) !== sha) return false; }
  return true;
}
async function install() {
  const g = GEN, stageName = "alienpic-rel-" + g + "-" + hex(crypto.getRandomValues(new Uint8Array(8)));
  const ready = await locked(async () => {
    const s = await readState(), wasActive = (own(s.pending_gen, g) && s.pending_gen[g]?.wasActive === true) || s.activated_gens.includes(g);
    s.activated_gens = s.activated_gens.filter((x) => x !== g);
    s.pending_gen[g] = { ts: Date.now(), wasActive, stageName, ready: false };
    const done = await complete(s, g); if (done) s.pending_gen[g].ready = true;
    await writeState(s); return done;
  });
  if (ready) return;
  let ok = true;
  try {
    const stage = await caches.open(stageName);
    for (const [rel, sha] of Object.entries(FILES)) {
      const res = await fetch(abs(rel), { cache: "no-store" }), buf = res.ok ? await res.arrayBuffer() : null;
      if (!buf || (await sha256(buf)) !== sha) throw new Error("verify " + rel);
      await stage.put(abs(rel), mk(buf, res));
    }
  } catch { ok = false; }
  await locked(async () => {
    const s = await readState(), p = own(s.pending_gen, g) ? s.pending_gen[g] : null;
    if (p?.stageName !== stageName) { await caches.delete(stageName); throw new Error("reservation lost"); }
    if (ok) { s.gen_cache[g] = stageName; p.ready = true; await writeState(s); return; }
    await caches.delete(stageName); delete s.pending_gen[g];
    if (p.wasActive && !s.activated_gens.includes(g)) s.activated_gens.push(g);
    await writeState(s); throw new Error("install verification failed");
  });
}
async function pruneLocked() {
  const live = new Set((await self.clients.matchAll({ includeUncontrolled: true })).map((c) => c.id)), now = Date.now(), s = await readState(), reg = self.registration, staging = !!(reg.installing || reg.waiting);
  for (const id of Object.keys(s.client_pin)) if (!live.has(id) && !(now - s.client_pin[id].ts < 30000)) delete s.client_pin[id];
  const act = new Set(s.activated_gens);
  for (const g of Object.keys(s.pending_gen)) { const p = s.pending_gen[g]; if (!staging || (p.ready !== true && now - p.ts > 86400000)) { delete s.pending_gen[g]; if (p.wasActive && !act.has(g)) { act.add(g); s.activated_gens.push(g); } } }
  const del = new Set();
  if ([...live].every((id) => own(s.client_pin, id))) {
    const pinned = new Set(Object.values(s.client_pin).map((p) => p.gen)), nextAct = [];
    for (const g of s.activated_gens) {
      if (g !== GEN && !own(s.pending_gen, g) && !pinned.has(g)) { if (own(s.gen_cache, g) && s.gen_cache[g]) del.add(s.gen_cache[g]); delete s.gen_cache[g]; }
      else nextAct.push(g);
    }
    s.activated_gens = nextAct;
    const keep = new Set([...Object.values(s.gen_cache), ...Object.values(s.pending_gen).map((p) => p.stageName)]);
    for (const n of await caches.keys()) if (n.startsWith("alienpic-rel-") && !keep.has(n)) del.add(n);
  }
  await writeState(s);
  for (const n of del) await caches.delete(n);
}
async function activate() {
  await locked(async () => {
    const s = await readState(); delete s.pending_gen[GEN];
    if (!s.activated_gens.includes(GEN)) s.activated_gens.push(GEN);
    if (!(await complete(s, GEN))) console.warn("alienpic sw: active cache incomplete, relying on verified re-hydration");
    await writeState(s); await pruneLocked();
  });
}
async function rehydrate(key, res, pinId) {
  await locked(async () => {
    const s = await readState(), name = own(s.gen_cache, GEN) ? s.gen_cache[GEN] : "";
    if (guardName(name, GEN) && (await caches.has(name))) await (await caches.open(name)).put(key, res.clone());
    if (pinId) { s.client_pin[pinId] = { gen: GEN, ts: Date.now(), mode: "cached" }; await writeState(s); }
  });
  return res;
}
async function navigate(e) {
  const cid = e.resultingClientId || "", key = abs("./index.html");
  const hit = await locked(async () => { const s = await readState(), r = await scopedMatch(s, GEN, key); if (r && cid) { s.client_pin[cid] = { gen: GEN, ts: Date.now(), mode: "cached" }; await writeState(s); } return r; });
  if (hit) return hit;
  let res, buf = null;
  try { res = await fetch(key, { cache: "no-store" }); buf = res.ok ? await res.arrayBuffer() : null; } catch {}
  if (!buf) return e503();
  const served = /<meta name="alien-gen" content="([^"]*)">/.exec(new TextDecoder().decode(buf))?.[1];
  if (!served || !GEN_RE.test(served)) return e503();
  if (served === GEN) return (await sha256(buf)) === (own(FILES, "./index.html") ? FILES["./index.html"] : "") ? rehydrate(key, mk(buf, res), cid) : e503();
  await locked(async () => { const s = await readState(); if (cid) { s.client_pin[cid] = { gen: served, ts: Date.now(), mode: "passthrough" }; await writeState(s); } });
  self.registration.update().catch(() => {}); return mk(buf, res);
}
async function subresource(e, g, rel) {
  if (!GEN_RE.test(g)) return e503();
  const key = abs(rel), cid = e.clientId || ""; let hit;
  if (!cid) { if (g !== GEN) return e503(); hit = await locked(async () => scopedMatch(await readState(), GEN, key)); }
  else {
    const r = await locked(async () => {
      const s = await readState(); if (!own(s.client_pin, cid)) { s.client_pin[cid] = { gen: g, ts: Date.now(), mode: "cached" }; await writeState(s); }
      const pin = s.client_pin[cid]; return g !== pin.gen ? null : { pin, hit: await scopedMatch(s, g, key) };
    });
    if (!r) return e503(); hit = r.hit;
    if (r.pin.mode === "passthrough") {
      if (hit && r.pin.gen === GEN) { await locked(async () => { const s = await readState(), q = s.client_pin[cid]; if (q && q.gen === r.pin.gen && q.mode === "passthrough") { q.mode = "cached"; await writeState(s); } }); return hit; }
      if (!hit && r.pin.gen !== GEN) return fetch(e.request);
    }
  }
  if (hit) return hit; if (g !== GEN) return e503();
  const sha = own(FILES, rel) ? FILES[rel] : "";
  try { const res = await fetch(key, { cache: "no-store" }), buf = res.ok ? await res.arrayBuffer() : null; if (buf && sha && (await sha256(buf)) === sha) return rehydrate(key, mk(buf, res), ""); } catch {}
  return e503();
}
function route(e) {
  const req = e.request, u = new URL(req.url), scope = new URL(self.registration.scope);
  if (req.method !== "GET" || u.origin !== scope.origin || !u.pathname.startsWith(scope.pathname)) return null;
  const rel = u.pathname.slice(scope.pathname.length);
  if (req.mode === "navigate" && (rel === "" || rel === "index.html")) return navigate(e);
  const m = /^v\/([^/]*)\//.exec(rel); return m ? subresource(e, m[1], "./" + rel) : null;
}
self.addEventListener("install", (e) => e.waitUntil(install()));
self.addEventListener("activate", (e) => e.waitUntil(activate()));
self.addEventListener("fetch", (e) => { const p = route(e); if (p) e.respondWith(p); });
self.addEventListener("message", (e) => {
  const d = e.data || {};
  if (d.type === "ALIEN_ACTIVATE_UPDATE") self.skipWaiting();
  else if (d.type === "ALIEN_PIN_GEN" && GEN_RE.test(d.gen) && e.source?.id)
    e.waitUntil(locked(async () => { const s = await readState(); if (!own(s.client_pin, e.source.id)) { s.client_pin[e.source.id] = { gen: d.gen, ts: Date.now(), mode: "cached" }; await writeState(s); } await pruneLocked(); }));
});

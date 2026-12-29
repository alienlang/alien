// sw.js: durable multi-generation PWA worker (docs/ALIEN-UI-DESIGN.md #7.3).
"use strict";
// build_web.aln substitutes the generation and per-file SHA-256 digests.
const RELEASE_MANIFEST = self.__ALIEN_RELEASE__ || { gen: "000000000000", files: {} };
const GEN = RELEASE_MANIFEST.gen, FILES = RELEASE_MANIFEST.files, STATE_URL = "./__sw_state.json", META = "alienpic-pins", LOCK = "alienpic-sw-state";
const GEN_RE = /^[0-9a-f]{12}$/, CACHE_RE = /^alienpic-rel-[0-9a-f]{12}-[0-9a-f]{16}$/;
const abs = (rel) => new URL(rel, self.registration.scope).href;
const hex = (b) => Array.from(new Uint8Array(b), (x) => x.toString(16).padStart(2, "0")).join("");
const sha256 = async (buf) => hex(await crypto.subtle.digest("SHA-256", buf));
const e503 = () => new Response("", { status: 503, statusText: "Service Unavailable" });
// The digest does not cover the Content-Type, and a browser refuses a module with a wrong one: the file name decides.
const JS = "text/javascript", TYPES = { html: "text/html", mjs: JS, js: JS, css: "text/css", wasm: "application/wasm", json: "application/json",
  webmanifest: "application/manifest+json", svg: "image/svg+xml", png: "image/png", jpg: "image/jpeg", webp: "image/webp" };
const typeOf = (url, res) => TYPES[/\w*$/.exec(url)] || res.headers.get("content-type") || "application/octet-stream";
const mk = (body, res, url) => new Response(body, { headers: { "content-type": typeOf(url, res) } });
const guardName = (name, g) => CACHE_RE.test(name) && name.startsWith?.("alienpic-rel-" + g + "-");
const scopedMatch = async (s, g, key) => {
  const n = s.gen_cache[g], r = guardName(n, g) ? await caches.match(key, { cacheName: n }) : undefined;
  return !r || r.headers.get("content-type")?.startsWith(typeOf(key, r)) ? r : mk(r.body, r, key); // an older worker kept a wrong type
};
const writeState = async (s) => (await caches.open(META)).put(abs(STATE_URL), new Response(JSON.stringify(s)));
const withState = (fn) => navigator.locks.request(LOCK, async () => fn(await readState()));
const pin = (s, id, gen, mode = "cached") => { s.client_pin[id] = { gen, ts: Date.now(), mode }; return writeState(s); };
const take = async (rel, cache) => { // null for a wrong digest
  const res = await fetch(abs(rel), { cache }), buf = res.ok ? await res.arrayBuffer() : null;
  return buf && (await sha256(buf)) === FILES[rel] ? mk(buf, res, rel) : null;
};
async function readState() {
  let s; try { s = await (await (await caches.open(META)).match(abs(STATE_URL))).json(); } catch {}
  const mapObj = (v) => Object.assign(Object.create(null), v && typeof v === "object" ? v : null), act = s?.activated_gens;
  return { gen_cache: mapObj(s?.gen_cache), activated_gens: Array.isArray(act) ? act : [], pending_gen: mapObj(s?.pending_gen), client_pin: mapObj(s?.client_pin) };
}
async function complete(s) {
  if (!guardName(s.gen_cache[GEN], GEN)) return false;
  for (const [rel, sha] of Object.entries(FILES)) {
    const r = await scopedMatch(s, GEN, abs(rel)); if (!r || (await sha256(await r.arrayBuffer())) !== sha) return false;
  }
  return true;
}
async function install() {
  const g = GEN, stageName = "alienpic-rel-" + g + "-" + hex(crypto.getRandomValues(new Uint8Array(8)));
  const ready = await withState(async (s) => {
    const wasActive = s.pending_gen[g]?.wasActive === true || s.activated_gens.includes(g), done = await complete(s);
    s.activated_gens = s.activated_gens.filter((x) => x !== g);
    s.pending_gen[g] = { ts: Date.now(), wasActive, stageName, ready: done };
    await writeState(s); return done;
  });
  if (ready) return; let ok = true;
  try {
    const stage = await caches.open(stageName);
    // The page has just read most files, so the HTTP cache has them. An entry that cannot be read is the same as none.
    for (const rel of Object.keys(FILES)) {
      const res = (await take(rel, "force-cache").catch(() => {})) || (await take(rel, "no-store"));
      if (!res) throw rel; await stage.put(abs(rel), res);
    }
  } catch { ok = false; }
  await withState(async (s) => {
    const p = s.pending_gen[g]; if (p?.stageName !== stageName) { await caches.delete(stageName); throw new Error("reservation lost"); }
    if (ok) { s.gen_cache[g] = stageName; p.ready = true; await writeState(s); return; }
    await caches.delete(stageName); delete s.pending_gen[g];
    if (p.wasActive && !s.activated_gens.includes(g)) s.activated_gens.push(g);
    await writeState(s); throw new Error("install verification failed");
  });
}
async function prune(s) {
  const live = new Set((await self.clients.matchAll({ includeUncontrolled: true })).map((c) => c.id)), now = Date.now();
  const reg = self.registration, staging = !!(reg.installing || reg.waiting); let del = [];
  for (const id of Object.keys(s.client_pin)) if (!live.has(id) && !(now - s.client_pin[id].ts < 30000)) delete s.client_pin[id];
  for (const [g, p] of Object.entries(s.pending_gen)) if (!staging || (p.ready !== true && now - p.ts > 86400000)) {
    delete s.pending_gen[g]; if (p.wasActive && !s.activated_gens.includes(g)) s.activated_gens.push(g);
  }
  if ([...live].every((id) => s.client_pin[id])) {
    const pinned = new Set(Object.values(s.client_pin).map((p) => p.gen)), used = (g) => g === GEN || s.pending_gen[g] || pinned.has(g);
    for (const g of s.activated_gens) if (!used(g)) delete s.gen_cache[g];
    s.activated_gens = s.activated_gens.filter(used);
    const keep = new Set([...Object.values(s.gen_cache), ...Object.values(s.pending_gen).map((p) => p.stageName)]);
    del = (await caches.keys()).filter((n) => n.startsWith("alienpic-rel-") && !keep.has(n));
  }
  await writeState(s);
  for (const n of del) await caches.delete(n);
}
async function activate() {
  await withState(async (s) => {
    delete s.pending_gen[GEN]; if (!s.activated_gens.includes(GEN)) s.activated_gens.push(GEN);
    if (!(await complete(s))) console.warn("alienpic sw: active cache incomplete, relying on verified re-hydration");
    await writeState(s); await prune(s);
  });
}
async function rehydrate(key, res, pinId) {
  await withState(async (s) => {
    const name = s.gen_cache[GEN]; if (guardName(name, GEN) && (await caches.has(name))) await (await caches.open(name)).put(key, res.clone());
    if (pinId) await pin(s, pinId, GEN);
  });
  return res;
}
async function navigate(e) {
  const cid = e.resultingClientId || "", key = abs("./index.html");
  const hit = await withState(async (s) => { const r = await scopedMatch(s, GEN, key); if (r && cid) await pin(s, cid, GEN); return r; });
  if (hit) return hit;
  let res, buf; try { res = await fetch(key, { cache: "no-store" }); buf = res.ok && await res.arrayBuffer(); } catch {}
  const served = buf && /<meta name="alien-gen" content="([^"]*)">/.exec(new TextDecoder().decode(buf))?.[1];
  if (!served || !GEN_RE.test(served)) return e503();
  if (served === GEN) return (await sha256(buf)) === FILES["./index.html"] ? rehydrate(key, mk(buf, res, key), cid) : e503();
  if (cid) await withState((s) => pin(s, cid, served, "passthrough"));
  self.registration.update().catch(() => {}); return mk(buf, res, key);
}
async function subresource(e, g, rel) {
  if (!GEN_RE.test(g)) return e503();
  const key = abs(rel), cid = e.clientId || ""; let hit;
  if (!cid) { if (g !== GEN) return e503(); hit = await withState((s) => scopedMatch(s, GEN, key)); }
  else {
    const r = await withState(async (s) => {
      if (!s.client_pin[cid]) await pin(s, cid, g);
      const p = s.client_pin[cid], pass = p.mode === "passthrough"; if (g !== p.gen) return null;
      const hit = await scopedMatch(s, g, key); if (hit && pass && g === GEN) { p.mode = "cached"; await writeState(s); }
      return { hit, pass };
    });
    if (!r) return e503(); hit = r.hit;
    if (!hit && r.pass && g !== GEN) return fetch(e.request);
  }
  if (hit) return hit; if (g !== GEN) return e503();
  try { const res = await take(rel, "no-store"); if (res) return rehydrate(key, res); } catch {}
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
  const d = e.data || {}; if (d.type === "ALIEN_ACTIVATE_UPDATE") self.skipWaiting();
  else if (d.type === "ALIEN_PIN_GEN" && GEN_RE.test(d.gen) && e.source?.id)
    e.waitUntil(withState(async (s) => { if (!s.client_pin[e.source.id]) await pin(s, e.source.id, d.gen); await prune(s); }));
});

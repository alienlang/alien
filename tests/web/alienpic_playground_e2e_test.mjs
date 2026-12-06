#!/usr/bin/env node
// tests/web/alienpic_playground_e2e_test.mjs -- End-to-end verification of the Zero-Server
// AlienPic Full-Stack Wasm Playground (alien_mobile_vm_dev.wasm + alien_mobile_compiler.wasm +
// alienpic_backend.wasm + web code editor + live hot-reload + AlienDB WAL persistence).
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const DIST = process.argv[2] || "/tmp/alienpic-playground-dist";

class FakeEl {
  constructor(tag, doc) {
    this.tagName = tag.toUpperCase();
    this.doc = doc;
    this.style = { setProperty(k, v) { this[k] = v; }, removeProperty(k) { delete this[k]; } };
    this.dataset = {};
    this.attrs = new Map();
    this.children = [];
    this.parentNode = null;
    this.listeners = new Map();
    this._text = "";
    this.className = "";
    this.id = "";
    this.scrollTop = 0;
    this.clientWidth = 390;
    this.clientHeight = 844;
    this.value = "";
    this.src = "";
  }
  get textContent() { return this._text || this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this._text = String(v); }
  setAttribute(k, v) { this.attrs.set(k, String(v)); }
  getAttribute(k) { return this.attrs.get(k) ?? null; }
  removeAttribute(k) { this.attrs.delete(k); }
  appendChild(c) {
    if (c.isFrag) {
      for (const x of [...c.children]) this.appendChild(x);
      c.children = [];
      return c;
    }
    if (c.parentNode) c.parentNode.removeChild(c);
    c.parentNode = this;
    this.children.push(c);
    return c;
  }
  append(...xs) { for (const x of xs) this.appendChild(typeof x === "string" ? this.doc.createTextNode(x) : x); }
  removeChild(c) {
    const i = this.children.indexOf(c);
    if (i >= 0) { this.children.splice(i, 1); c.parentNode = null; }
    return c;
  }
  remove() { this.parentNode?.removeChild(this); }
  replaceChildren(...xs) {
    for (const c of this.children) c.parentNode = null;
    this.children = [];
    this.append(...xs);
  }
  addEventListener(type, fn, opts) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
    opts?.signal?.addEventListener?.("abort", () => this.listeners.get(type)?.delete(fn));
  }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(ev) {
    ev.target ??= this;
    ev.currentTarget = this;
    ev.preventDefault ??= () => {};
    ev.stopPropagation ??= () => {};
    for (const fn of [...(this.listeners.get(ev.type) || [])]) fn(ev);
    return true;
  }
  getBoundingClientRect() {
    return { left: 0, top: 0, width: this.clientWidth, height: this.clientHeight, right: this.clientWidth, bottom: this.clientHeight };
  }
  getContext() {
    return { font: "", measureText: (s) => ({ width: String(s).length * 7.5 }) };
  }
  querySelectorAll() { return []; }
  focus() { this.doc.activeElement = this; }
}

function makeFakeEnv() {
  const doc = {
    body: null,
    documentElement: null,
    activeElement: null,
    createElement: (tag) => new FakeEl(tag, doc),
    createTextNode: (t) => { const n = new FakeEl("#text", doc); n._text = String(t); return n; },
    createDocumentFragment: () => { const f = new FakeEl("#frag", doc); f.isFrag = true; return f; },
    addEventListener() {},
    removeEventListener() {},
    querySelector: () => null,
  };
  doc.documentElement = new FakeEl("html", doc);
  doc.body = new FakeEl("body", doc);
  const win = {
    document: doc,
    innerWidth: 390,
    innerHeight: 844,
    devicePixelRatio: 2,
    visualViewport: { width: 390, height: 844, addEventListener() {}, removeEventListener() {} },
    navigator: { userActivation: { isActive: true }, vibrate() {} },
    history: { state: null, pushState(s) { this.state = s; }, replaceState(s) { this.state = s; }, back() {} },
    addEventListener() {},
    removeEventListener() {},
    setTimeout,
    clearTimeout,
  };
  return { doc, win };
}

function findEls(root, pred, out = []) {
  if (pred(root)) out.push(root);
  for (const c of root.children || []) findEls(c, pred, out);
  return out;
}

const flush = (ms = 25) => new Promise((r) => setTimeout(r, ms));

// 1. Verify static bundle files & Profile B CSP hygiene (zero inline JS/CSS, zero innerHTML).
const requiredFiles = [
  "index.html", "playground.css", "playground_engine.mjs", "playground_editor.mjs", "playground_app.mjs",
  "alien_mobile_vm_dev.wasm", "alien_mobile_compiler.wasm", "alienpic_backend.wasm",
  "alienpic_live.ambc", "alienpic_live.aln", "backend_default.aln",
  "am_web_host.mjs", "am_web_dev_client.mjs", "assets/photo_0.jpg", "assets/photo_23.jpg",
];
for (const rel of requiredFiles) {
  assert(fs.existsSync(path.join(DIST, rel)), `missing built file: ${rel}`);
}
const html = fs.readFileSync(path.join(DIST, "index.html"), "utf8");
assert(html.includes("'wasm-unsafe-eval'"), "Profile B CSP must include 'wasm-unsafe-eval'");
assert(!html.includes("'unsafe-eval'"), "CSP must never include 'unsafe-eval'");
assert(!html.includes("style="), "index.html must not contain inline styles");
for (const jsFile of ["playground_engine.mjs", "playground_editor.mjs", "playground_app.mjs"]) {
  const src = fs.readFileSync(path.join(DIST, jsFile), "utf8");
  assert(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `${jsFile} must never use DOM HTML sink APIs`);
}
console.log("[PASS] 1. Static bundle completeness, Profile B CSP & zero-innerHTML hygiene");

// 2. Import built ES modules from DIST and instantiate all 3 Wasm modules.
const { createPlaygroundEngine } = await import(pathToFileURL(path.join(DIST, "playground_engine.mjs")).href);
const { buildPresets, highlightInto } = await import(pathToFileURL(path.join(DIST, "playground_editor.mjs")).href);
const { createLiveAlienPicHost, buildMultipartBody, packFeedItemEvent } = await import(pathToFileURL(path.join(DIST, "playground_app.mjs")).href);
const { hotReload } = await import(pathToFileURL(path.join(DIST, "am_web_dev_client.mjs")).href);
const { TextMeasurer } = await import(pathToFileURL(path.join(DIST, "am_web_measure.mjs")).href);
const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };

const vmBytes = fs.readFileSync(path.join(DIST, "alien_mobile_vm_dev.wasm"));
const compBytes = fs.readFileSync(path.join(DIST, "alien_mobile_compiler.wasm"));
const backBytes = fs.readFileSync(path.join(DIST, "alienpic_backend.wasm"));
const initAmbc = fs.readFileSync(path.join(DIST, "alienpic_live.ambc"));
const uiSrc = fs.readFileSync(path.join(DIST, "alienpic_live.aln"), "utf8");
const backendSrc = fs.readFileSync(path.join(DIST, "backend_default.aln"), "utf8");

// Shared persistent storage map to simulate IndexedDB across browser reloads.
const persisted = new Map();
const sharedStore = {
  async get(k) { return persisted.has(k) ? persisted.get(k) : null; },
  async set(k, v) { persisted.set(k, v); },
  async del(k) { persisted.delete(k); },
  async clear() { persisted.clear(); },
};

const netEvents = [];
const engine = await createPlaygroundEngine({
  compilerWasmBytes: compBytes,
  backendWasmBytes: backBytes,
  storage: sharedStore,
  onNetwork: (e) => netEvents.push(e),
});
await engine.init(backendSrc);
console.log("[PASS] 2. Instantiated compiler.wasm + backend.wasm + seeded AlienDB (ADBM/ADBC/ADBW)");

// 3. Boot live AlienPic UI VM wired to AlienWeb + AlienDB Wasm backend.
const { doc, win } = makeFakeEnv();
const mount = doc.createElement("div");
doc.body.appendChild(mount);
const { instance: vmInst } = await WebAssembly.instantiate(vmBytes, {});
const host = createLiveAlienPicHost({
  vmInstance: vmInst,
  mount,
  engine,
  assetBase: "./assets/",
  win,
  doc,
  measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: String(s).length * 7.5 }) }, segmenter: fakeSeg }),
  raf: (fn) => setTimeout(fn, 0),
});
assert.equal(host.start(new Uint8Array(initAmbc)), 0);
await flush(60);

const initialTexts = findEls(mount, (e) => e.textContent.includes("AlienPic Live"));
assert(initialTexts.length >= 1, "AlienPic Live header must render");
const likeBtns = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like "));
assert(likeBtns.length >= 1, "Feed rows must hydrate from AlienDB into rendered Like buttons");
const firstLikeBefore = parseInt(likeBtns[0].textContent.replace("Like ", ""), 10);
assert(Number.isInteger(firstLikeBefore) && firstLikeBefore > 0, "Expected positive integer likes");
const walBeforeClick = engine.getStorageStats().walBytes;
// Click the rendered Like button inside AlienPic DOM -> AM_EFF_HTTP -> AlienWeb -> AlienDB WAL -> DOM refresh!
likeBtns[0].dispatchEvent({ type: "click", isTrusted: true });
await flush(80);
const likeBtnsAfterClick = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like "));
const firstLikeAfter = parseInt(likeBtnsAfterClick[0].textContent.replace("Like ", ""), 10);
assert.equal(firstLikeAfter, firstLikeBefore + 1, "Clicking Like button must persist +1 in AlienDB and refresh DOM");
assert(engine.getStorageStats().walBytes > walBeforeClick, "Clicking Like button must append real ADBW v1 WAL frames");
console.log(`[PASS] 3. Live AlienPic Wasm VM hydrated ${likeBtns.length} visible cards & UI click persisted Like (${firstLikeBefore} -> ${firstLikeAfter})`);

// 4. Test Web Code Editor live UI edit -> Wasm compile -> hotReload preserving state!
const presets = buildPresets(uiSrc, backendSrc);
assert(presets.cyberpunk.ui.includes("100991487") && presets.cyberpunk.ui.includes("NEON::ALIENPIC"), "Cyberpunk preset must transform palette & title");
const c0 = engine.compileUi(uiSrc);
assert.equal(c0.ok, true);
const c1 = engine.compileUi(presets.cyberpunk.ui);
assert.equal(c1.ok, true);
assert.equal(c1.schemaHash, c0.schemaHash, "Theme/title edit must preserve AMSD v1 State schema hash");
const hrRc = hotReload(host, c1.ambc);
assert(hrRc >= 0, `hotReload failed with rc=${hrRc}`);
await flush(30);
assert(findEls(mount, (e) => e.textContent.includes("NEON::ALIENPIC")).length >= 1, "Hot-reloaded UI title must appear live");
const likeBtnsAfterHr = findEls(mount, (e) => e.tagName === "BUTTON" && e.textContent.startsWith("Like "));
assert.equal(likeBtnsAfterHr.length, likeBtns.length, "Hot-reload must preserve hydrated AlienDB feed state");

// Syntax error in UI editor must fail cleanly without disturbing the running VM.
const cBad = engine.compileUi("(def broken (");
assert.equal(cBad.ok, false);
assert(cBad.error.length > 0);
assert.equal(host.state, "READY", "VM must stay READY after a UI compile error");

// Changing State struct must produce a distinct AMSD v1 schema hash.
const cNewSchema = engine.compileUi(uiSrc.replace("(ts str))", "(toast str))").replaceAll("State-ts", "State-toast"));
assert.equal(cNewSchema.ok, true, `schema-changed UI must compile: ${cNewSchema.error || ""}`);
assert.notEqual(cNewSchema.schemaHash, c0.schemaHash, "Changed State struct must change AMSD schema hash");
console.log(`[PASS] 4. Web Code Editor live UI compile (${c1.ms.toFixed(1)} ms) + hotReload preserved state + error/schema checks`);

// 5. Test Web Code Editor live Backend edit (backend.aln: +10 superlikes, top-likes sort, [TOP] prefix, JWT+CSRF, custom routes).
const chkSuper = engine.setBackendSrc(presets.superlikes.backend);
assert.equal(chkSuper.ok, true);
assert.equal(chkSuper.like_step, 10);
await host.pushFeedToVm();
await flush(30);
const topFeed = JSON.parse((await engine.request({ method: "GET", path: "/api/feed" })).body);
assert(topFeed.posts[0].caption.startsWith("[TOP] "), "Edited :caption-prefix must apply immediately");
assert(topFeed.posts[0].likes >= topFeed.posts[1].likes, "Edited :default-sort top-likes must sort descending");

const targetId = topFeed.posts[0].id;
const likesBefore = topFeed.posts[0].likes;
const likeResp = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like` });
assert.equal(likeResp.status, 200);
assert.equal(JSON.parse(likeResp.body).likes, likesBefore + 10, "Edited :like-step 10 must increment by +10");

// Enable :require-auth t and custom /api/leaderboard route
const chkAuth = engine.setBackendSrc(presets.auth_route.backend);
assert.equal(chkAuth.ok, true);
const rej = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like`, useAuth: false });
assert.equal(rej.status, 401, ":require-auth t must reject unauthenticated writes");
const okAuth = await engine.request({ method: "POST", path: `/api/posts/${targetId}/like`, useAuth: true });
assert.equal(okAuth.status, 200, "Valid HS256 JWT + CSRF must authorize write");
const lb = await engine.request({ method: "GET", path: "/api/leaderboard" });
assert.equal(lb.status, 200);
assert.equal(JSON.parse(lb.body).mode, "auth-enforced");

// Conflicting route in backend.aln must be rejected by exp.web.router
const chkBad = engine.checkBackend('(route "GET" "/api/feed" (json-obj "x" 1))');
assert.equal(chkBad.ok, false, "Duplicate route must fail closed via exp.web.router");
console.log("[PASS] 5. Live backend.aln hot-editing (:like-step, sort, prefix, JWT+CSRF, custom routes, conflict check)");

// 6. Test real binary RFC 7578 multipart photo upload (including bytes 0x80..0xFF) + SafeHtml XSS SSR!
const binaryJpeg = new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x10, 0x4a, 0x46, 0x49, 0x46, 0x80, 0xfe, 0xff, 0xd9]);
const mp = buildMultipartBody({
  world: "Titan",
  caption: "Probe <script>alert(1)</script> photo",
  photoBytes: binaryJpeg,
});
const up = await engine.request({
  method: "POST",
  path: "/api/posts",
  contentType: mp.contentType,
  bodyBytes: mp.bodyBytes,
});
assert.equal(up.status, 201);
const newPostId = JSON.parse(up.body).id;
const storedUrl = engine.getMediaUrl(`u_${newPostId}`);
assert(storedUrl && storedUrl.startsWith("data:image/jpeg;base64,"), "Uploaded JPEG must be stored in media store");
const decodedJpeg = Buffer.from(storedUrl.split(",")[1], "base64");
assert.deepEqual(new Uint8Array(decodedJpeg), binaryJpeg, "Uploaded binary JPEG bytes must survive multipart round-trip bit-for-bit!");

const ssr = await engine.request({ method: "GET", path: `/p/${newPostId}` });
assert.equal(ssr.status, 200);
assert(ssr.body.includes("&lt;script&gt;alert(1)&lt;/script&gt;"), "SafeHtml SSR must escape <script>");
assert(!ssr.body.includes("<script>"), "SafeHtml SSR must never emit raw <script>");
console.log(`[PASS] 6. Bit-exact binary RFC 7578 multipart upload (post #${newPostId}) + XSS-safe SafeHtml SSR`);

// 7. Test interactive SQL Console (SHOW TABLES, INSERT, UPDATE, SELECT, DELETE) + reload WAL replay!
const showT = JSON.parse((await engine.request({ method: "POST", path: "/api/sql", body: JSON.stringify({ sql: "SHOW TABLES" }) })).body);
assert.equal(showT.ok, true);
assert(showT.rows.length >= 4);

const ins = JSON.parse((await engine.request({ method: "POST", path: "/api/sql", body: JSON.stringify({ sql: presets.sql_boost.sql }) })).body);
assert.equal(ins.ok, true);
assert.equal(ins.affected, 1);

const upd = JSON.parse((await engine.request({ method: "POST", path: "/api/sql", body: JSON.stringify({ sql: "UPDATE posts SET likes = 7777 WHERE id = 99" }) })).body);
assert.equal(upd.ok, true);
assert.equal(upd.affected, 1);

// Simulate full browser reload by instantiating a brand-new engine from sharedStore (ADBM + ADBC + ADBW WAL replay!).
const engine2 = await createPlaygroundEngine({
  compilerWasmBytes: compBytes,
  backendWasmBytes: backBytes,
  storage: sharedStore,
});
await engine2.init(backendSrc);
const selAfterReload = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/sql",
  body: JSON.stringify({ sql: "SELECT id, world, likes FROM posts WHERE id = 99" }),
})).body);
assert.equal(selAfterReload.ok, true);
assert.equal(selAfterReload.rows.length, 1);
assert.equal(selAfterReload.rows[0][1], "Europa");
assert.equal(selAfterReload.rows[0][2], "7777", "ADBM+ADBC+ADBW WAL replay must survive simulated browser reload");

const delRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/sql",
  body: JSON.stringify({ sql: "DELETE FROM posts WHERE id = 99" }),
})).body);
assert.equal(delRes.ok, true);
assert.equal(delRes.affected, 1);

// Verify backend_compact compacts WAL cleanly into a fresh ADBM/ADBC checkpoint and preserves all mutations.
const { instance: beInst } = await WebAssembly.instantiate(backBytes, {});
const be = beInst.exports;
const bundleNow = persisted.get("db_bundle");
assert(bundleNow && bundleNow.manifest_b64 && bundleNow.ckpt_b64, "Atomic db_bundle must be persisted");
const compactIn = new TextEncoder().encode(JSON.stringify({
  manifest_b64: bundleNow.manifest_b64,
  ckpt_b64: bundleNow.ckpt_b64,
  wal_b64: bundleNow.wal_b64,
}));
const cinPtr = be.alien_wasm_alloc(compactIn.length);
new Uint8Array(be.memory.buffer, cinPtr, compactIn.length).set(compactIn);
const coutPtr = be.alien_wasm_alloc(65536);
const crc = Number(be.backend_compact(cinPtr, BigInt(compactIn.length), coutPtr, 65536n));
assert(crc > 0, `backend_compact failed rc=${crc}`);
const compacted = JSON.parse(new TextDecoder().decode(new Uint8Array(be.memory.buffer, coutPtr, crc)));
assert.equal(compacted.ok, true);
assert.equal(Buffer.from(compacted.wal_b64, "base64").length, 36, "Compacted WAL must reset to 36B header");
persisted.set("db_bundle", {
  manifest_b64: compacted.manifest_b64,
  ckpt_b64: compacted.ckpt_b64,
  wal_b64: compacted.wal_b64,
});
const engine3 = await createPlaygroundEngine({
  compilerWasmBytes: compBytes,
  backendWasmBytes: backBytes,
  storage: sharedStore,
});
await engine3.init(backendSrc);
const postCheck = JSON.parse((await engine3.request({ method: "GET", path: `/api/posts/${newPostId}` })).body);
assert.equal(postCheck.post.id, newPostId, "Compacted ADBC checkpoint must retain uploaded post");
engine3.close();
console.log("[PASS] 7. Interactive AlienDB SQL console + ADBM/ADBC/ADBW WAL replay + compaction verified");

// 8. Adversarial red-team regressions (large >1MB response resize, concurrent WAL mutex, SQL guards, auth on SQL DML, OOM cap, 404/429).
// 8a. Large >760 KiB binary upload -> response > 1,000,000 B resizes cleanly (no -1000000 sentinel collision!)
const bigJpeg = new Uint8Array(780 * 1024);
bigJpeg[0] = 0xff; bigJpeg[1] = 0xd8; bigJpeg[bigJpeg.length - 2] = 0xff; bigJpeg[bigJpeg.length - 1] = 0xd9;
for (let i = 2; i < bigJpeg.length - 2; i += 4096) bigJpeg[i] = (i >> 8) & 0xff;
const bigMp = buildMultipartBody({ world: "Europa", caption: "Large photo test", photoBytes: bigJpeg });
const bigUp = await engine2.request({ method: "POST", path: "/api/posts", contentType: bigMp.contentType, bodyBytes: bigMp.bodyBytes });
assert.equal(bigUp.status, 201, "Upload with >1MB response envelope must resize cleanly");
const bigId = JSON.parse(bigUp.body).id;
assert.equal(Buffer.from(engine2.getMediaUrl(`u_${bigId}`).split(",")[1], "base64").length, bigJpeg.length);

// 8b. Concurrent mutations serialized through DB mutex (zero lost updates!)
const pBefore = JSON.parse((await engine2.request({ method: "GET", path: `/api/posts/${bigId}` })).body).post.likes;
const conc = await Promise.all([
  engine2.request({ method: "POST", path: `/api/posts/${bigId}/like` }),
  engine2.request({ method: "POST", path: `/api/posts/${bigId}/like` }),
  engine2.request({ method: "POST", path: `/api/posts/${bigId}/like` }),
  engine2.request({ method: "POST", path: `/api/posts/${bigId}/like` }),
]);
assert(conc.every((r) => r.status === 200));
const pAfter = JSON.parse((await engine2.request({ method: "GET", path: `/api/posts/${bigId}` })).body).post.likes;
assert.equal(pAfter, pBefore + 4, "4 concurrent likes must serialize with zero lost updates");

// 8c. Auth enforcement on SQL DML & custom POST routes under :require-auth t
const strictAuthBe = backendSrc.replace("(config :require-auth nil)", "(config :require-auth t)") +
  '\n(route "POST" "/api/custom-write" (json-obj "user" (current-user)))\n';
assert.equal(engine2.setBackendSrc(strictAuthBe).ok, true);
assert.equal((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"DELETE FROM posts WHERE id = 1"}', useAuth: false })).status, 401);
assert.equal((await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: false })).status, 401);
const authedCustom = await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: true });
assert.equal(authedCustom.status, 200);
assert.equal(JSON.parse(authedCustom.body).user, "@nova");

// 8d. Fail-closed SQL trailing tokens, PK update, type validation, unknown WHERE col, and LIKE anchoring
assert.equal((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"DELETE FROM posts WHER id = 1"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"UPDATE posts SET id = 999 WHERE id = 1"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"UPDATE posts SET likes = \'oops\' WHERE id = 1"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"SELECT id FROM posts WHERE nope = 1"}' })).status, 400);
const likePrefix = JSON.parse((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"SELECT world FROM posts WHERE world LIKE \'Euro%\' LIMIT 3"}' })).body);
assert(likePrefix.rows.length > 0 && likePrefix.rows.every((r) => r[0] === "Europa"));
const likeNoMatch = JSON.parse((await engine2.request({ method: "POST", path: "/api/sql", body: '{"sql":"SELECT world FROM posts WHERE world LIKE \'ropa%\' LIMIT 3"}' })).body);
assert.equal(likeNoMatch.rows.length, 0);

// 8e. Evaluator 64 KiB string blowup cap, improper list guard, structural equality, 404 orphan checks, 429 rate-limit
const advBe = `
(config :rate-limit-cap 500)
(def blow (s n) (if (<= n 0) s (blow (cat s s) (- n 1))))
(route "GET" "/api/boom" (blow "AAAAAAAA" 20))
(route "GET" "/api/eq" (json-obj "same" (= 1 1) "diff_type" (= 1 "1") "diff_list" (= (list 1) (list 2))))
`;
assert.equal(engine2.setBackendSrc(advBe).ok, true);
assert.equal((await engine2.request({ method: "GET", path: "/api/boom" })).status, 500, "64 KiB string cap must stop exponential blowup cleanly");
const eqRes = JSON.parse((await engine2.request({ method: "GET", path: "/api/eq" })).body);
assert.deepEqual(eqRes, { same: true, diff_type: false, diff_list: false });
assert.equal((await engine2.request({ method: "POST", path: "/api/posts/99999/bookmark" })).status, 404);
assert.equal((await engine2.request({ method: "POST", path: "/api/posts/99999/comments", body: '{"body":"hi"}' })).status, 404);

// Rate limit enforcement
assert.equal(engine2.setBackendSrc("(config :rate-limit-cap 1)").ok, true);
assert.equal((await engine2.request({ method: "GET", path: "/api/feed" })).status, 429);

// Safe feed item event packing for huge author with quotes and large post id
const packed = packFeedItemEvent({ id: 3000000, world_idx: -1, likes: 5, photo: "bad\"path", author: 'a"\\'.repeat(500), caption: "ok" });
assert(packed.a0 >= 2000000 && packed.a0 < 3000000);
assert(packed.a1 >= 0 && packed.a1 < 2147483648);
assert(!packed.str.includes('"'));
console.log("[PASS] 8. Adversarial red-team regressions (1MB upload, mutex, SQL/auth/OOM/rate-limit/packing) passed");

// 9. Verify syntax highlighter produces safe DOM spans for both Alien and SQL.
const codeEl = doc.createElement("code");
highlightInto(doc, codeEl, '(config :like-step 10) ;; live\n(def hi () "ok")', "aln");
const alnClasses = new Set(codeEl.children.map((c) => c.className).filter(Boolean));
assert(alnClasses.has("tok-kw") && alnClasses.has("tok-key") && alnClasses.has("tok-num") && alnClasses.has("tok-cmt") && alnClasses.has("tok-str"));
highlightInto(doc, codeEl, "SELECT id FROM posts WHERE world = 'Europa'; -- q", "sql");
const sqlClasses = new Set(codeEl.children.map((c) => c.className).filter(Boolean));
assert(sqlClasses.has("tok-kw") && sqlClasses.has("tok-str") && sqlClasses.has("tok-cmt"));
console.log("[PASS] 9. Zero-innerHTML Alien & SQL syntax highlighter verified");

host.destroy();
engine.close();
engine2.close();
console.log("\n[ALL PASS] AlienPic Full-Stack Wasm Playground E2E suite passed (9/9 groups)!");

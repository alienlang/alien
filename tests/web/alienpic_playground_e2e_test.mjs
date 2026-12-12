#!/usr/bin/env node
// tests/web/alienpic_playground_e2e_test.mjs -- End-to-end verification of the Zero-Server
// AlienPic Full-Stack Wasm Playground (alien_touch_vm_dev.wasm + alien_touch_compiler.wasm +
// alienpic_backend.wasm + web code editor + live hot-reload + AlienDB WAL persistence).
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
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
    createElementNS: (_ns, tag) => new FakeEl(tag, doc),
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
  "index.html", "playground.css", "playground_wasm_rt.mjs", "playground_share.mjs", "playground_engine.mjs", "playground_editor.mjs",
  "playground_app.mjs", "playground_live_host.mjs", "playground_os_host.mjs", "playground_os_ui.mjs",
  "alien_touch_vm_dev.wasm", "alien_touch_compiler.wasm", "alienpic_backend.wasm", "alien_os.wasm",
  "alienpic_live.ambc", "alienpic_live.aln", "backend_default.aln",
  "alien_touch_web.mjs", "am_web_dev_client.mjs", "assets/photo_0.jpg", "assets/photo_23.jpg",
];
for (const rel of requiredFiles) {
  assert(fs.existsSync(path.join(DIST, rel)), `missing built file: ${rel}`);
}
assert(!fs.existsSync(path.join(DIST, "am_web_host.mjs")), "split am_web_host.mjs must not leak into consolidated playground bundle");
const splitCoreRe = /am_web_(?:protocol|codec|measure|native|gestures|reconciler|host)\.mjs/;
for (const name of fs.readdirSync(DIST)) {
  if (!/\.(html|mjs|js)$/.test(name)) continue;
  const body = fs.readFileSync(path.join(DIST, name), "utf8");
  assert(!splitCoreRe.test(body), `shipped file ${name} references deleted split module`);
}
const html = fs.readFileSync(path.join(DIST, "index.html"), "utf8");
assert(html.includes("'wasm-unsafe-eval'"), "Profile B CSP must include 'wasm-unsafe-eval'");
assert(html.includes("require-trusted-types-for 'script'"), "Profile B CSP must enforce Trusted Types");
assert(html.includes("trusted-types alien-pg-worker alien-pg-ssr"), "Profile B CSP must pin Trusted Types policy names");
assert(!html.includes("'unsafe-eval'"), "CSP must never include 'unsafe-eval'");
assert(!html.includes("style="), "index.html must not contain inline styles");
for (const jsFile of fs.readdirSync(DIST).filter((n) => n.startsWith("playground_") && n.endsWith(".mjs"))) {
  const src = fs.readFileSync(path.join(DIST, jsFile), "utf8");
  assert(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `${jsFile} must never use DOM HTML sink APIs`);
}
function countWasmCustomSections(bytes) {
  let p = 8;
  let customCount = 0;
  while (p < bytes.length) {
    const id = bytes[p++];
    let sz = 0, shift = 0;
    while (p < bytes.length) {
      const b = bytes[p++];
      sz |= (b & 0x7f) << shift;
      if ((b & 0x80) === 0) break;
      shift += 7;
    }
    if (id === 0) customCount++;
    p += sz;
  }
  assert.equal(p, bytes.length, "Wasm section walker must terminate at exact EOF");
  return customCount;
}
for (const wasmFile of [
  "alien_touch_vm_dev.wasm", "alien_touch_compiler.wasm", "alienpic_backend.wasm",
  "alienpic_warehouse.wasm", "alienpic_ml.wasm", "alienpic_llm.wasm", "alien_os.wasm",
]) {
  const wb = fs.readFileSync(path.join(DIST, wasmFile));
  const m = new WebAssembly.Module(wb);
  assert.equal(WebAssembly.Module.imports(m).length, 0, `${wasmFile} must have 0 host imports`);
  assert.equal(countWasmCustomSections(wb), 0, `${wasmFile} must have 0 custom sections (id === 0)`);
}
console.log("[PASS] 1. Static bundle completeness, Profile B + Trusted Types CSP, 0-import & 0-custom-section Wasm & zero-innerHTML hygiene");

// 2. Import built ES modules from DIST and instantiate all 3 Wasm modules.
const { createPlaygroundEngine } = await import(pathToFileURL(path.join(DIST, "playground_engine.mjs")).href);
const { buildPresets, highlightInto } = await import(pathToFileURL(path.join(DIST, "playground_editor.mjs")).href);
const { createLiveAlienPicHost, buildMultipartBody, packFeedItemEvent } = await import(pathToFileURL(path.join(DIST, "playground_app.mjs")).href);
const { hotReload } = await import(pathToFileURL(path.join(DIST, "am_web_dev_client.mjs")).href);
const { TextMeasurer } = await import(pathToFileURL(path.join(DIST, "alien_touch_web.mjs")).href);
const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };

const vmBytes = fs.readFileSync(path.join(DIST, "alien_touch_vm_dev.wasm"));
const compBytes = fs.readFileSync(path.join(DIST, "alien_touch_compiler.wasm"));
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

// Conflicting route in backend.aln must be rejected by web.router
const chkBad = engine.checkBackend('(route "GET" "/api/feed" (json-obj "x" 1))');
assert.equal(chkBad.ok, false, "Duplicate route must fail closed via web.router");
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

// 7. Test interactive AlienDB AlienQL (AQL) Console ((tables), (insert), (update), (query), (render-sql), (delete)) + reload WAL replay!
const showT = JSON.parse((await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(tables)" }) })).body);
assert.equal(showT.ok, true);
assert(showT.rows.length >= 4);

// Raw SQL execution must be rejected fail-closed (AlienDB executes AlienQL only!)
const rawSqlReject = await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "SELECT * FROM posts" }) });
assert.equal(rawSqlReject.status, 400, "Raw SQL must be rejected by AlienDB AQL-only engine");
assert(/AlienQL/i.test(JSON.parse(rawSqlReject.body).error), "Rejection must explain AlienQL-only policy");

const ins = JSON.parse((await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: presets.aql_boost.aql }) })).body);
assert.equal(ins.ok, true);
assert.equal(ins.affected, 1);

const upd = JSON.parse((await engine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(update posts :set ((likes 7777)) :where (= id 99))" }) })).body);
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
  path: "/api/aql",
  body: JSON.stringify({ aql: "(query :from posts :select (id world likes) :where (= id 99))" }),
})).body);
assert.equal(selAfterReload.ok, true);
assert.equal(selAfterReload.rows.length, 1);
assert.equal(selAfterReload.rows[0][1], "Europa");
assert.equal(selAfterReload.rows[0][2], "7777", "ADBM+ADBC+ADBW WAL replay must survive simulated browser reload");
assert(selAfterReload.rendered_sql && selAfterReload.rendered_sql.includes("SELECT"), "AlienDB AQL must attach export-only rendered_sql via db.sql_render");

// Verify grouped AlienQL aggregation + explicit (render-sql :postgres ...) + (render-ddl :sqlite ...)
const grpRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/aql",
  body: JSON.stringify({ aql: "(query :from posts :group (world) :select ((as (count *) posts) (as (sum likes) total_likes)) :order ((desc total_likes)))" }),
})).body);
assert.equal(grpRes.ok, true);
assert.equal(grpRes.rows.length, 6, "Grouped AlienDB AQL query must aggregate all 6 worlds");
const rendRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/aql",
  body: JSON.stringify({ aql: "(render-sql :postgres (query :from posts :select (id world) :where (= world \"Europa\") :limit 5))" }),
})).body);
assert.equal(rendRes.ok, true);
assert(rendRes.rendered_sql.includes("$1"), "db.sql_render must emit parameterized PostgreSQL SQL");
const ddlRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/aql",
  body: JSON.stringify({ aql: "(render-ddl :sqlite posts)" }),
})).body);
assert.equal(ddlRes.ok, true);
assert(ddlRes.rendered_sql.includes("CREATE TABLE"), "render-ddl must render CREATE TABLE DDL via db.sql_render");

// Wasm32 stack-safety regressions: wide 2,000-clause AQL (and ...) and non-tail recursive backend.aln must never trap.
const wideAndAql = `(query :from posts :select (id) :where (and${" (= id 99)".repeat(2000)}))`;
const wideRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/aql",
  body: JSON.stringify({ aql: wideAndAql }),
})).body);
assert.equal(wideRes.ok, true, "Wide 2000-clause AQL (and ...) must succeed in O(1) Wasm32 stack");
assert.equal(wideRes.rows.length, 1);

const savedBackend = presets.auth_route.backend;
const recChk = engine2.setBackendSrc('(def f () (+ 1 (f))) (route "GET" "/api/deep-rec" (f))');
assert.equal(recChk.ok, true);
const recResp = await engine2.request({ method: "GET", path: "/api/deep-rec" });
assert(recResp.status >= 400, "Deep non-tail recursion in backend.aln must fail closed without Wasm32 stack trap");
assert(recResp.body.includes("depth limit"), `Expected recursion depth error, got: ${recResp.body}`);
// Zero-arg tail-recursive user function must ALSO hit depth limit (never bypass depth cap under --wasm-no-tail-call!).
assert.equal(engine2.setBackendSrc('(def loop0 () (loop0)) (route "GET" "/api/tail-rec" (loop0))').ok, true);
const tailRecResp = await engine2.request({ method: "GET", path: "/api/tail-rec" });
assert(tailRecResp.status >= 400, "Zero-arg tail recursion in backend.aln must hit depth limit");
assert(tailRecResp.body.includes("depth limit"), `Expected depth limit on tail recursion, got: ${tailRecResp.body}`);
// Mutual recursion through nested (let ...) and (cond ...) must also increment depth (never bypass depth <= 64 under --wasm-no-tail-call).
let deepLet = "42";
let deepCond = "42";
for (let i = 0; i < 80; i++) {
  deepLet = `(let ((x 1)) ${deepLet})`;
  deepCond = `(cond (t ${deepCond}))`;
}
assert.equal(engine2.setBackendSrc(`(route "GET" "/api/deep-let" ${deepLet}) (route "GET" "/api/deep-cond" ${deepCond}) (route "GET" "/api/mul-ovf" (* 1000000000000 1000000000000)) (route "GET" "/api/neg-ovf" (- -1152921504606846976))`).ok, true);
const deepLetResp = await engine2.request({ method: "GET", path: "/api/deep-let" });
assert(deepLetResp.status >= 400 && deepLetResp.body.includes("depth limit"), `Expected depth limit on nested let, got: ${deepLetResp.body}`);
const deepCondResp = await engine2.request({ method: "GET", path: "/api/deep-cond" });
assert(deepCondResp.status >= 400 && deepCondResp.body.includes("depth limit"), `Expected depth limit on nested cond, got: ${deepCondResp.body}`);
// 61-bit i64 arithmetic overflow must return a clean error instead of trapping the Wasm32 module.
const mulOvfResp = await engine2.request({ method: "GET", path: "/api/mul-ovf" });
assert(mulOvfResp.status >= 400 && mulOvfResp.body.includes("integer overflow"), `Expected integer overflow error on mul, got: ${mulOvfResp.body}`);
const negOvfResp = await engine2.request({ method: "GET", path: "/api/neg-ovf" });
assert(negOvfResp.status >= 400 && negOvfResp.body.includes("integer overflow"), `Expected integer overflow error on unary neg, got: ${negOvfResp.body}`);
engine2.setBackendSrc(savedBackend);

const delRes = JSON.parse((await engine2.request({
  method: "POST",
  path: "/api/aql",
  body: JSON.stringify({ aql: "(delete posts :where (= id 99))" }),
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
console.log("[PASS] 7. Interactive AlienDB AlienQL (AQL) + render-only SQL export + ADBM/ADBC/ADBW WAL replay & compaction verified");

// 8. Adversarial red-team regressions (large >1MB response resize, concurrent WAL mutex, AQL guards, auth on AQL DML, OOM cap, 404/429).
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

// 8c. Auth enforcement on AlienQL DML & custom POST routes under :require-auth t
const strictAuthBe = backendSrc.replace("(config :require-auth nil)", "(config :require-auth t)") +
  '\n(route "POST" "/api/custom-write" (json-obj "user" (current-user)))\n';
assert.equal(engine2.setBackendSrc(strictAuthBe).ok, true);
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(delete posts :where (= id 1))"}', useAuth: false })).status, 401);
assert.equal((await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: false })).status, 401);
const authedCustom = await engine2.request({ method: "POST", path: "/api/custom-write", useAuth: true });
assert.equal(authedCustom.status, 200);
assert.equal(JSON.parse(authedCustom.body).user, "@nova");

// 8d. Fail-closed AlienQL trailing forms, PK update, type validation, empty (or), 61-bit int overflow, invalid grouped :select, unknown WHERE col, and LIKE anchoring
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(delete posts :wher (= id 1))"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(delete posts :where (or))"}' })).status, 400, "Empty (or) must fail closed");
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(query :from posts :group (world) :select (nope (count *)))"}' })).status, 400, "Unknown non-agg column in grouped :select must fail closed");
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(query :from posts :where (= id 1152921504606846976))"}' })).status, 400, "2^60 integer literal must fail closed");
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(update posts :set ((id 999)) :where (= id 1))"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(update posts :set ((likes \\"oops\\")) :where (= id 1))"}' })).status, 400);
assert.equal((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(query :from posts :select (id) :where (= nope 1))"}' })).status, 400);
const likePrefix = JSON.parse((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(query :from posts :select (world) :where (like world \\"Euro%\\") :limit 3)"}' })).body);
assert(likePrefix.rows.length > 0 && likePrefix.rows.every((r) => r[0] === "Europa"));
const likeNoMatch = JSON.parse((await engine2.request({ method: "POST", path: "/api/aql", body: '{"aql":"(query :from posts :select (world) :where (like world \\"ropa%\\") :limit 3)"}' })).body);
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
console.log("[PASS] 8. Adversarial red-team regressions (1MB upload, mutex, AQL/auth/OOM/rate-limit/packing) passed");

// 9. Verify syntax highlighter produces safe DOM spans for Alien & AlienQL (AQL).
const codeEl = doc.createElement("code");
highlightInto(doc, codeEl, '(config :like-step 10) ;; live\n(def hi () "ok")', "aln");
const alnClasses = new Set(codeEl.children.map((c) => c.className).filter(Boolean));
assert(alnClasses.has("tok-kw") && alnClasses.has("tok-key") && alnClasses.has("tok-num") && alnClasses.has("tok-cmt") && alnClasses.has("tok-str"));
highlightInto(doc, codeEl, '(query :from posts :where (= world "Europa") :limit 10) ;; aql', "aln");
const aqlClasses = new Set(codeEl.children.map((c) => c.className).filter(Boolean));
assert(aqlClasses.has("tok-kw") && aqlClasses.has("tok-key") && aqlClasses.has("tok-str") && aqlClasses.has("tok-cmt"));
console.log("[PASS] 9. Zero-innerHTML Alien & AlienQL syntax highlighter verified");

// ===========================================================================
// Playground v2 E2E Groups 10 - 13 (AlienDW, Alien-ML, Mini-GPT, Brand & CSP)
// ===========================================================================
const TE2 = new TextEncoder();
const TD2 = new TextDecoder();
const REPO_ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), "../..");
const { createPackManager, sha256Hex, bytesToBase64 } = await import(pathToFileURL(path.join(DIST, "playground_packs.mjs")).href);
const { createWarehouseClient } = await import(pathToFileURL(path.join(DIST, "playground_wh_client.mjs")).href);
const { validateAgentToolCall } = await import(pathToFileURL(path.join(DIST, "playground_engine.mjs")).href);
const { renderFunnelChartSvg, renderMlCurveSvg } = await import(pathToFileURL(path.join(DIST, "playground_app.mjs")).href);

async function makeWasmJsonCaller(wasmPath) {
  const wasmMod = await WebAssembly.compile(fs.readFileSync(wasmPath));
  let exp = new WebAssembly.Instance(wasmMod, {}).exports;
  const RECYCLE_BYTES = 24 * 1024 * 1024;
  return (fnName, inBytes, cap = 524288) => {
    if (exp.memory.buffer.byteLength >= RECYCLE_BYTES || (inBytes.length >= 262144 && exp.memory.buffer.byteLength >= 8 * 1024 * 1024)) {
      exp = new WebAssembly.Instance(wasmMod, {}).exports;
    }
    const ip = exp.alien_wasm_alloc(Math.max(1, inBytes.length));
    new Uint8Array(exp.memory.buffer, ip, inBytes.length).set(inBytes);
    let op = exp.alien_wasm_alloc(cap);
    try {
      let rc = Number(exp[fnName](ip, BigInt(inBytes.length), op, BigInt(cap)));
      if (rc <= -2) {
        exp.alien_wasm_free(op, cap);
        cap = -rc - 1;
        op = exp.alien_wasm_alloc(cap);
        rc = Number(exp[fnName](ip, BigInt(inBytes.length), op, BigInt(cap)));
      }
      assert(rc > 0, `${fnName} failed with rc=${rc}`);
      return JSON.parse(TD2.decode(new Uint8Array(exp.memory.buffer, op, rc)));
    } finally {
      exp.alien_wasm_free(ip, Math.max(1, inBytes.length));
      exp.alien_wasm_free(op, cap);
      if (exp.memory.buffer.byteLength >= RECYCLE_BYTES) {
        exp = new WebAssembly.Instance(wasmMod, {}).exports;
      }
    }
  };
}

// 10. AlienDW Warehouse Wasm, SQL AST/DwPlan Guards, 50K Pack SHA-256, Watchdog/Respawn & Epoch Fencing.
const manifest = JSON.parse(fs.readFileSync(path.join(DIST, "packs/manifest.json"), "utf8"));
assert.equal(manifest.version, 2);
const packKeys = ["users_dim_200", "account_events_500", "engagement_events_1500", "account_events_10k", "engagement_events_40k", "recsys_pretrained", "alienpic_agent_llm_q8"];
const packBytes = {};
for (const k of packKeys) {
  const ent = manifest.packs[k];
  assert(ent, `manifest missing pack ${k}`);
  const full = path.join(DIST, "packs", ent.file);
  assert(fs.existsSync(full), `missing pack file ${ent.file}`);
  const buf = new Uint8Array(fs.readFileSync(full));
  assert.equal(buf.length, ent.bytes, `pack ${k} byte length mismatch`);
  assert.equal(await sha256Hex(buf), ent.sha256, `pack ${k} SHA-256 mismatch`);
  packBytes[k] = buf;
}
assert(!fs.readdirSync(path.join(DIST, "packs")).some((f) => f.includes("sealed")), "Offline sealed test pack must NEVER ship in dist/packs/");

const whCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_warehouse.wasm"));
const uB64 = bytesToBase64(packBytes.users_dim_200);
const a500B64 = bytesToBase64(packBytes.account_events_500);
const e1500B64 = bytesToBase64(packBytes.engagement_events_1500);
const a10kB64 = bytesToBase64(packBytes.account_events_10k);
const e40kB64 = bytesToBase64(packBytes.engagement_events_40k);

// 50,200-row scan verification
const sum50k = whCall("wh_summary_fast", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64,
})));
assert.equal(sum50k.ok, true);
assert.equal(sum50k.users_rows, 200);
assert.equal(sum50k.account_rows, 10000);
assert.equal(sum50k.engagement_rows, 40000);
assert.equal(sum50k.funnel.length, 6);

// Legal Wave 9 AlienQL queries: verify ALL 5 WAREHOUSE_PRESETS on BOTH starter (2.2K) AND full (50.2K) packs!
const { WAREHOUSE_PRESETS } = await import(pathToFileURL(path.join(DIST, "playground_editor.mjs")).href);
for (const [k, aql] of Object.entries(WAREHOUSE_PRESETS)) {
  for (const [packLabel, aPack, ePack] of [["starter-2.2K", a500B64, e1500B64], ["full-50.2K", a10kB64, e40kB64]]) {
    const rp = whCall("wh_query_aql", TE2.encode(JSON.stringify({
      users_dim_b64: uB64, account_events_b64: aPack, engagement_events_b64: ePack, aql,
    })));
    assert.equal(rp.ok, true, `Warehouse preset ${k} (${packLabel}) failed: ${rp.error}`);
    assert.ok(rp.rows.length > 0 && typeof rp.rendered_sql === "string" && rp.rendered_sql.length > 0,
      `Warehouse preset ${k} (${packLabel}) must return rows and export-only rendered_sql`);
  }
}
const qFunnel = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :group (creator_world) :select ((as (count *) exposures) (as (sum engaged) eng)) :order ((desc exposures)) :limit 6)",
})));
assert.equal(qFunnel.ok, true);
assert.equal(qFunnel.rows.length, 6);
assert(qFunnel.rendered_sql && qFunnel.rendered_sql.includes("SELECT"), "AlienDW AQL must return export-only rendered_sql via dw.sql_render");

const qJoin = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :join ((inner users_dim :on (= engagement_events.user_id users_dim.user_id))) :group (home_world) :select ((as (count *) n) (as (sum engaged) eng)) :limit 6)",
})));
assert.equal(qJoin.ok, true);
assert.equal(qJoin.rows.length, 6);

// Explicit raw SQL rejection in AlienDW (AlienDW executes AlienQL only!)
const qRawSql = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "SELECT creator_world, COUNT(*) FROM engagement_events GROUP BY creator_world",
})));
assert.equal(qRawSql.ok, false, "AlienDW must reject raw SQL strings fail-closed");

// Explicit render-only SQL export via (render-sql :postgres (query ...))
const qRenderSql = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(render-sql :postgres (query :from engagement_events :where (= creator_world \"Europa\") :select (event_id post_id) :limit 5))",
})));
assert.equal(qRenderSql.ok, true);
assert(qRenderSql.rendered_sql.includes("$1"), "dw.sql_render must render parameterized PostgreSQL export SQL");

// Adversarial pre-execution AQL join policy guards (must reject even under :where false!)
const qFactFact = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :join ((inner account_events :on (= engagement_events.user_id account_events.user_id))) :where false :select (creator_world))",
})));
assert.equal(qFactFact.ok, false, "Fact-to-fact JOIN must be blocked even under :where false");
const qWrongSide = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from users_dim :join ((inner engagement_events :on (= users_dim.user_id engagement_events.user_id))) :select (home_world))",
})));
assert.equal(qWrongSide.ok, false, "Inverted join with fact table on right must be rejected");
// Duplicate :join / :from smuggling + nested unbounded concat inside allowlisted length() must fail closed!
const qDupJoin = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :join () :join ((inner users_dim :on (= engagement_events.creator_world users_dim.home_world))) :select (creator_world))",
})));
assert.equal(qDupJoin.ok, false, "Duplicate :join clause smuggling non-PK join must be rejected fail-closed");
const qDupFrom = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from users_dim :from engagement_events :select (creator_world))",
})));
assert.equal(qDupFrom.ok, false, "Duplicate :from clause must be rejected fail-closed");
const qNestedConcat = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :select ((as (length (concat creator_world creator_world)) n)) :limit 5)",
})));
assert.equal(qNestedConcat.ok, false, "Nested unbounded concat inside length() must be rejected fail-closed");
const qWhereConcat = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :where (> (length (concat creator_world creator_world)) 0) :select (creator_world) :limit 5)",
})));
assert.equal(qWhereConcat.ok, false, "Nested unbounded concat inside :where predicate must be rejected fail-closed");
const qAggConcat = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :select ((as (sum (length (concat creator_world creator_world))) x)))",
})));
assert.equal(qAggConcat.ok, false, "Nested unbounded concat inside SUM/AVG aggregate expression must be rejected fail-closed");

// AlienDW Wave 8 full AlienQL: CTE (:with) + :having + Window RANK() + :distinct + (union ...) + render-only SQL export
const qWave8CteWin = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((world_stats (query :from engagement_events :group (creator_world) :having (> exposures 100) :select ((as (count *) exposures) (as (sum engaged) engaged_cnt))))) (query :from world_stats :select (creator_world exposures engaged_cnt) :window ((as (rank :order ((desc engaged_cnt))) eng_rank)) :order ((asc eng_rank))))",
})));
assert.equal(qWave8CteWin.ok, true, "Wave 8 CTE + :having + Window RANK() failed: " + qWave8CteWin.error);
assert.ok(qWave8CteWin.rows.length >= 2 && qWave8CteWin.cols.includes("eng_rank"), "Expected ranked world rows from CTE + Window");
assert.equal(qWave8CteWin.rows[0][3], 1, "Top world rank must be 1");
assert.ok(/WITH\b/i.test(qWave8CteWin.rendered_sql) && /RANK\(\)\s+OVER/i.test(qWave8CteWin.rendered_sql),
  "Wave 8 CTE+Window must emit WITH ... RANK() OVER export-only SQL");

const qWave8DistinctUnion = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(union (query :from engagement_events :select (creator_world) :distinct true :limit 6) (query :from users_dim :select (home_world) :distinct true :limit 6))",
})));
assert.equal(qWave8DistinctUnion.ok, true, "Wave 8 :distinct + union failed: " + qWave8DistinctUnion.error);
assert.ok(qWave8DistinctUnion.rows.length >= 2, "Expected distinct world union rows");

// Wave 8 adversarial guards: CTE shadowing users_dim, duplicate CTE, deep nesting >6, split >1 join across CTE+body, union-all >66536 row cap
const qCteShadow = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((users_dim (query :from engagement_events :select (user_id creator_world)))) (query :from engagement_events :join ((inner users_dim :on (= engagement_events.user_id users_dim.user_id))) :select (creator_world)))",
})));
assert.equal(qCteShadow.ok, false, "CTE shadowing users_dim must be rejected fail-closed");

const qCteDup = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((c1 (query :from users_dim :select (user_id))) (C1 (query :from users_dim :select (user_id)))) (query :from c1 :select (user_id)))",
})));
assert.equal(qCteDup.ok, false, "Duplicate case-insensitive CTE name must be rejected fail-closed");

const qCteTwoJoins = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((j1 (query :from engagement_events :join ((inner users_dim :on (= engagement_events.user_id users_dim.user_id))) :select (engagement_events.user_id handle)))) (query :from j1 :join ((inner users_dim :on (= j1.user_id users_dim.user_id))) :select (handle)))",
})));
assert.equal(qCteTwoJoins.ok, false, "2 JOINs split across CTE and body must be rejected fail-closed");

const qUnionBlowup = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64,
  aql: "(union-all (query :from engagement_events :select (user_id)) (query :from engagement_events :select (user_id)))",
})));
assert.equal(qUnionBlowup.ok, false, "union-all exceeding 66,536 combined row cap (40K+40K) must be rejected fail-closed");

const qDeepNest = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(union (union (union (union (union (union (union (query :from users_dim :select (user_id) :limit 1) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1)) (query :from users_dim :select (user_id) :limit 1))",
})));
assert.equal(qDeepNest.ok, false, "AlienQL nesting depth >6 must be rejected fail-closed");

const qWinDos = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a10kB64, engagement_events_b64: e40kB64,
  aql: "(query :from engagement_events :select (event_id engaged) :window ((as (sum engaged :rows (-1 0)) rsum)))",
})));
assert.equal(qWinDos.ok, false, "PlanWindow on 40K raw rows (>2048 cap) must fail closed against O(N^2) frame/partition DoS");

const qFalseJoinBypass = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(union (query :from engagement_events :join ((inner users_dim :on (= engagement_events.user_id users_dim.user_id))) :where false :select (handle) :limit 5) (query :from account_events :join ((inner users_dim :on (= account_events.user_id users_dim.user_id))) :select (handle) :limit 5))",
})));
assert.equal(qFalseJoinBypass.ok, false, "2 JOINs across union branches with :where false must fail closed pre-optimization");

const qNestedFiveCtes = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((c1 (query :from users_dim :select (user_id) :limit 1)) (c2 (query :from users_dim :select (user_id) :limit 1)) (c3 (query :from users_dim :select (user_id) :limit 1))) (with ((c4 (query :from c1 :select (user_id))) (c5 (query :from c2 :select (user_id)))) (query :from c5 :select (user_id))))",
})));
assert.equal(qNestedFiveCtes.ok, false, "More than 4 CTEs globally across nested (with ...) must fail closed");

const qWideJoin = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(with ((wide (query :from engagement_events :select (user_id (as user_id c2) (as user_id c3) (as user_id c4) (as user_id c5) (as user_id c6) (as user_id c7) (as user_id c8) (as user_id c9) (as user_id c10) (as user_id c11) (as user_id c12) (as user_id c13) (as user_id c14) (as user_id c15) (as user_id c16) (as user_id c17) (as user_id c18) (as user_id c19) (as user_id c20)) :limit 5))) (query :from wide :join ((inner users_dim :on (= wide.user_id users_dim.user_id)))))",
})));
assert.equal(qWideJoin.ok, false, "PlanHashJoin exceeding 24 output columns must fail closed");

// Corrupted ALNDW1 import rejection under TrustUntrusted
const badDw = packBytes.users_dim_200.slice();
badDw[badDw.length - 1] ^= 0xff;
assert.equal(whCall("wh_validate_import", badDw).ok, false, "Corrupted ALNDW1 pack must fail CRC32C/TrustUntrusted validation");

// Converged v7.4 Warehouse Client watchdog, respawn, stale-reply 3-tuple admission, & durable resetEpoch fencing!
let whSpawnCount = 0;
let hangFirstQuery = true;
let injectStaleReply = false;
const whDeltaState = { state: { resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] } };
const mockDeltaStore = {
  async read() { return structuredClone(whDeltaState.state); },
  async appendAtomic(table, row, expectedEpoch, maxRows = 1000, deadlineAt = Infinity) {
    if (Date.now() >= deadlineAt) throw new Error("WH_DEADLINE: append aborted");
    if ((whDeltaState.state.resetEpoch | 0) !== (expectedEpoch | 0)) {
      return { committed: false, state: structuredClone(whDeltaState.state) };
    }
    const nextId = (whDeltaState.state.nextEventId || 900000) + 1;
    const key = table === "account_events" ? "accountDeltas" : "engagementDeltas";
    const tagged = { ...row, event_id: nextId, _epoch: whDeltaState.state.resetEpoch | 0 };
    whDeltaState.state.stateRev = (whDeltaState.state.stateRev | 0) + 1;
    whDeltaState.state.nextEventId = nextId;
    whDeltaState.state[key] = [...(whDeltaState.state[key] || []), tagged].slice(-maxRows);
    return { committed: true, state: structuredClone(whDeltaState.state) };
  },
  async bumpEpochReset(deadlineAt = Infinity) {
    if (Date.now() >= deadlineAt) throw new Error("WH_DEADLINE: reset aborted");
    whDeltaState.state = {
      resetEpoch: whDeltaState.state.resetEpoch + 1,
      stateRev: (whDeltaState.state.stateRev | 0) + 1,
      nextEventId: whDeltaState.state.nextEventId || 900000,
      accountDeltas: [],
      engagementDeltas: [],
    };
    return structuredClone(whDeltaState.state);
  },
};
let failNextResetHydration = false;
const whClient = createWarehouseClient({
  deltaStore: mockDeltaStore,
  attemptTimeoutMs: 120,
  totalDeadlineMs: 1500,
  maxRecoverySpawns: 2,
  createWorker: (gen) => {
    whSpawnCount++;
    let wCatalog = {};
    let wEpoch = 1;
    let wRev = 0;
    let dead = false;
    const w = {
      onmessage: null,
      onerror: null,
      terminate() { dead = true; },
      postMessage(msg) {
        if (dead) return;
        setTimeout(() => {
          if (dead) return;
          if (msg.type === "INIT") {
            wEpoch = msg.resetEpoch; wRev = msg.catalogRev;
            w.onmessage?.({ data: { id: msg.id, type: "INIT", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: true, ms: 1 } });
          } else if (msg.type === "LOAD_CATALOG") {
            if (failNextResetHydration) { failNextResetHydration = false; return; } // Simulate timeout during reset hydration!
            const s = whCall("wh_summary_fast", TE2.encode(JSON.stringify(msg.catalog)));
            if (!s.ok) {
              w.onmessage?.({ data: { id: msg.id, type: "LOAD_CATALOG", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: false, data: s, error: s.error, ms: 1 } });
              return;
            }
            wCatalog = msg.catalog; wEpoch = msg.resetEpoch; wRev = msg.catalogRev;
            w.onmessage?.({ data: { id: msg.id, type: "LOAD_CATALOG", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: true, data: s, ms: 1 } });
          } else if (msg.type === "SUMMARY_FAST") {
            const s = whCall("wh_summary_fast", TE2.encode(JSON.stringify(wCatalog)));
            w.onmessage?.({ data: { id: msg.id, type: "SUMMARY_FAST", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: s.ok, data: s, ms: 1 } });
          } else if (msg.type === "ENCODE_DELTA") {
            const r = whCall("wh_encode_delta", TE2.encode(JSON.stringify({ table: msg.table, rows: msg.rows })));
            w.onmessage?.({ data: { id: msg.id, type: "ENCODE_DELTA", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: r.ok, data: r, ms: 1 } });
          } else if (msg.type === "QUERY_AQL") {
            if (hangFirstQuery) { hangFirstQuery = false; return; }
            if (injectStaleReply) {
              injectStaleReply = false;
              w.onmessage?.({ data: { id: msg.id, type: "QUERY_AQL", workerGen: gen - 1, resetEpoch: wEpoch, catalogRev: wRev, ok: true, data: { ok: true, cols: ["poison"], rows: [["stale"]] }, ms: 1 } });
            }
            const r = whCall("wh_query_aql", TE2.encode(JSON.stringify({ ...wCatalog, aql: msg.aql })));
            w.onmessage?.({ data: { id: msg.id, type: "QUERY_AQL", workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: r.ok, data: r, ms: 1 } });
          }
        }, 5);
      },
    };
    return w;
  },
});

await whClient.init({ usersBytes: packBytes.users_dim_200, accountBytes: packBytes.account_events_500, engagementBytes: packBytes.engagement_events_1500 });
await whClient.appendDeltaEvent("engagement_events", {
  event_id: 999001, user_id: 1, post_id: 24, creator_world: "Europa", user_world: "Europa",
  event_type: "like", hour_of_day: 20, post_age_hr: 1, author_pop: 90, caption_len: 50,
  prior_likes: 65, prior_comments: 2, engaged: 1, saved: 0, future_viral: 0, ts_sec: 1796550100,
});
assert.equal(whClient.getState().deltaCount, 1);

// (1) Timeout terminates hung worker, respawns, re-hydrates catalog+deltas, and returns updated row count (1501)!
const qAfterRespawn = await whClient.queryAql("(query :from engagement_events :select ((as (count *) n)))");
assert.equal(qAfterRespawn.ok, true);

// M9 & M14 regressions: wide balanced (and ...) succeeds, >512-node AST fails pre-binding, and float overflow serializes as valid JSON null!
const whWideOk = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: `(query :from engagement_events :where (and${" (>= engaged 0)".repeat(40)}) :select ((as (count *) n)))`,
})));
assert.equal(whWideOk.ok, true, "Balanced wide 40-clause Warehouse (and ...) must succeed");
const whTooWide = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: `(query :from engagement_events :where (and${" (>= engaged 0)".repeat(200)}) :select ((as (count *) n)))`,
})));
assert.equal(whTooWide.ok, false, ">512 AST node Warehouse predicate must fail closed before binding");
assert(/complexity|512/i.test(whTooWide.error || ""), `Expected AST node cap error, got: ${whTooWide.error}`);
const whFloatOvf = whCall("wh_query_aql", TE2.encode(JSON.stringify({
  users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
  aql: "(query :from engagement_events :select ((as (* 1e200 1e200) inf_v)) :limit 1)",
})));
assert.equal(whFloatOvf.ok, true, "Float overflow to Inf must serialize as valid JSON (null) without JSON.parse failure");
assert.equal(whFloatOvf.rows[0][0], null, "Non-finite f64 must serialize as JSON null");
assert.equal(qAfterRespawn.rows[0][0], 1501, "Respawned worker must preserve live OLTP delta rows");
assert.equal(whSpawnCount, 2, "Watchdog must have terminated hung worker #1 and respawned #2");

// (2) Stale workerGen reply must be discarded by 3-tuple admission check
injectStaleReply = true;
const qClean = await whClient.queryAql("(query :from users_dim :select ((as (count *) n)))");
assert.equal(qClean.ok, true);
assert.equal(qClean.cols[0], "n", "Stale workerGen poison reply must be discarded");

// (3) Durable resetEpoch fencing drops pre-reset deltas EVEN when initial reset hydration times out & recovers!
failNextResetHydration = true;
await whClient.resetDeltas();
assert.equal(whClient.getState().resetEpoch, 2);
assert.equal(whClient.getState().deltaCount, 0);
const qAfterReset = await whClient.queryAql("(query :from engagement_events :select ((as (count *) n)))");
assert.equal(qAfterReset.rows[0][0], 1500, "Failed reset hydration + respawn recovery must NEVER resurrect cleared deltas");

// (3b) Sibling-tab durable stateRev bump reconciles BOTH tables automatically on next query!
await mockDeltaStore.appendAtomic("account_events", {
  user_id: 1, event_type: "login", device: "mobile", session_sec: 45, ts_sec: 1796550200,
}, whClient.getState().resetEpoch);
const qSibling = await whClient.queryAql("(query :from account_events :select ((as (count *) n)))");
assert.equal(qSibling.rows[0][0], 501, "Sibling-tab durable delta must reconcile via stateRev");

// (3c) Late-deadline reset aborts BEFORE mutating durable state!
await assert.rejects(() => mockDeltaStore.bumpEpochReset(Date.now() - 10), /aborted/i);
assert.equal(whDeltaState.state.resetEpoch, 2, "Aborted late reset must not bump resetEpoch");

// (4) Exhausting maxRecoverySpawns fails cleanly instead of looping infinitely
let alwaysHangSpawns = 0;
const whFailClient = createWarehouseClient({
  deltaStore: mockDeltaStore,
  attemptTimeoutMs: 40,
  totalDeadlineMs: 1000,
  maxRecoverySpawns: 2,
  createWorker: () => {
    alwaysHangSpawns++;
    return { onmessage: null, onerror: null, terminate() {}, postMessage() {} };
  },
});
await assert.rejects(() => whFailClient.queryAql("(tables)"), /timed out|deadline/i);
assert(alwaysHangSpawns <= 3, `recoverySpawns cap violated: spawns=${alwaysHangSpawns}`);
whClient.close();
whFailClient.close();
console.log("[PASS] 10. AlienDW 50K scan, Wave 9 AlienQL (CTE/Window/Distinct/SetOp) & DwPlan guards, render-only SQL export, delta capture, watchdog respawn & resetEpoch fencing");

// 11. Alien-ML RecSys Wasm (DCNv2 + Virality MLP), Sealed Test AUC, Live Browser Training & Feature Parity.
const mlCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_ml.wasm"));
const recB64 = bytesToBase64(packBytes.recsys_pretrained);
assert.equal(mlCall("ml_validate_pack", packBytes.recsys_pretrained).ok, true);
const badAlnm = packBytes.recsys_pretrained.slice();
badAlnm[badAlnm.length - 1] ^= 0xff;
assert.equal(mlCall("ml_validate_pack", badAlnm).ok, false, "Corrupted ALNM1 must fail CRC32C check");

// Offline sealed test (strictly after T_val + 24h embargo) must be REJECTED by browser wh_validate_import
// AND pretrained models must beat both explicit heuristic baselines on all sealed rows!
const sealedPath = path.join(REPO_ROOT, "tests/web/alienpic_ml_sealed_test.alndw");
assert(fs.existsSync(sealedPath), "Offline sealed test pack must exist in tests/web/");
const sealedBytes = new Uint8Array(fs.readFileSync(sealedPath));
assert.equal(whCall("wh_validate_import", sealedBytes).ok, false, "Browser wh_validate_import must reject sealed_engagement_test schema");
const sealedSplit = whCall("wh_extract_ml_split", TE2.encode(JSON.stringify({
  engagement_events_b64: bytesToBase64(sealedBytes),
  table_name: "sealed_engagement_test",
  max_train: 1000, max_val: 1000,
})));
assert.equal(sealedSplit.ok, true);
const sealedRows = [...(sealedSplit.train || []), ...(sealedSplit.val || [])];
const sealedEval = mlCall("ml_eval_split", TE2.encode(JSON.stringify({ pack_b64: recB64, rows: sealedRows })));
assert.equal(sealedEval.ok, true);
assert(sealedEval.eng_auc > sealedEval.base_eng_auc + 0.05, `Sealed eng_auc=${sealedEval.eng_auc} must beat base=${sealedEval.base_eng_auc}`);
assert(sealedEval.vir_auc > sealedEval.base_vir_auc + 0.05, `Sealed vir_auc=${sealedEval.vir_auc} must beat base=${sealedEval.base_vir_auc}`);

// Embargo split + live model.aln editing + browser AdamW training step
const mlSplit = whCall("wh_extract_ml_split", TE2.encode(JSON.stringify({ engagement_events_b64: e1500B64, max_train: 200, max_val: 120 })));
assert.equal(mlSplit.ok, true);
assert(mlSplit.train.length + mlSplit.val.length < mlSplit.total_rows, "24h embargo must drop rows between train and val");
const modelDefaultSrc = fs.readFileSync(path.join(DIST, "model_default.aln"), "utf8");
assert.equal(mlCall("ml_check_config", TE2.encode(modelDefaultSrc)).ok, true);
assert.equal(mlCall("ml_check_config", TE2.encode("(model :arch \"bogus\")")).ok, false);
// Scientific/signed float literals (1e-3, +0.035) must parse cleanly without parse-lisp/BigInt.
const sciCfg = mlCall("ml_check_config", TE2.encode('(ml-model (:arch "mlp") (:hidden-dims (8)) (:lr 1e-3))'));
assert.equal(sciCfg.ok, true);
assert(Math.abs(sciCfg.lr - 0.001) < 1e-9, `expected 1e-3 -> 0.001, got ${sciCfg.lr}`);
const plusCfg = mlCall("ml_check_config", TE2.encode('(ml-model (:arch "mlp") (:hidden-dims (8)) (:lr +0.035))'));
assert.equal(plusCfg.ok, true);
// Adversarial non-finite / f32-overflow feature rows must fail closed (never hang ROC-AUC or emit invalid JSON!).
const badRow = [1e39, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1, 0, 0];
assert.equal(mlCall("ml_eval_split", TE2.encode(JSON.stringify({ pack_b64: recB64, rows: [badRow, mlSplit.val[0]] }))).ok, false, "Non-finite eval row must fail closed");
assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({ pack_b64: recB64, batch: [badRow], lr: 0.035, optimizer: "adamw" }))).ok, false, "Non-finite train row must fail closed");
assert.equal(mlCall("ml_score_online", TE2.encode(JSON.stringify({ pack_b64: recB64, mode: "engagement", posts: [123] }))).ok, false, "Non-map online post [123] must fail closed");
assert.equal(mlCall("ml_score_online", TE2.encode(JSON.stringify({ pack_b64: recB64, mode: "engagement", posts: [null] }))).ok, false, "Null online post [null] must fail closed");
// Zero-mean Box-Muller sanity on ml_init_pack: odd-indexed weights (z1 = r*sin(u2)) must include negative values and balanced mean!
const initBox = mlCall("ml_init_pack", TE2.encode(JSON.stringify({
  model_src: '(ml-model (:arch "mlp") (:hidden-dims (32 32)))', seed: 99,
})));
assert.equal(initBox.ok, true);
{
  const rawB = Buffer.from(initBox.pack_b64, "base64");
  const mlen = rawB.readUInt32LE(20), dlen = rawB.readUInt32LE(24), plen = rawB.readUInt32LE(32);
  const pStart = 44 + mlen + dlen;
  const nF32 = Math.floor(plen / 4);
  let negOdd = 0, posOdd = 0, sumAll = 0, sqAll = 0;
  for (let i = 0; i < nF32; i++) {
    const v = rawB.readFloatLE(pStart + i * 4);
    sumAll += v; sqAll += v * v;
    if ((i & 1) === 1) { if (v < 0) negOdd++; else if (v > 0) posOdd++; }
  }
  const meanAll = sumAll / nF32;
  const stdAll = Math.sqrt(sqAll / nF32 - meanAll * meanAll);
  assert(negOdd > 200 && posOdd > 200, `Box-Muller odd-index bias detected: negOdd=${negOdd}, posOdd=${posOdd}`);
  assert(Math.abs(meanAll) < 0.25 * stdAll, `Box-Muller mean bias: mean=${meanAll}, std=${stdAll}`);
}
const initLin = mlCall("ml_init_pack", TE2.encode(JSON.stringify({
  model_src: modelDefaultSrc.replace(':arch "dcnv2"', ':arch "linear"').replace("(:hidden-dims (12 6))", "(:hidden-dims ())"),
  world_priors_json: JSON.stringify(mlSplit.world_priors),
  seed: 7,
})));
assert.equal(initLin.ok, true);
const trStep = mlCall("ml_train_step", TE2.encode(JSON.stringify({
  pack_b64: initLin.pack_b64, batch: mlSplit.train.slice(0, 48), lr: 0.05, optimizer: "adamw",
})));
assert.equal(trStep.ok, true);
assert(Number.isFinite(trStep.eng_loss) && trStep.eng_loss > 0);

// Gate B cross-target parity: Wasm32 flat f32-vec AD + AdamW/SGD vs native x86-64 ml.autograd + ml.recsys_models + ml.optim!
const gateBAlienRun = path.join(REPO_ROOT, "build", "alien-run");
const gateBOracle = path.join(REPO_ROOT, "examples", "alienpic", "playground", "native_oracle.aln");
let gateBMaxSgdW = 0;
let gateBMaxAdamW = 0;
if (fs.existsSync(gateBAlienRun) && fs.existsSync(gateBOracle)) {
  const gateBTmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "alienpic-gateb-"));
  try {
    const gateBCases = [
      ["dcnv2", '(ml-model (:arch "dcnv2") (:cross-layers 2) (:hidden-dims (12 6)))', "sgd", 1e-6],
      ["dcnv2", '(ml-model (:arch "dcnv2") (:cross-layers 2) (:hidden-dims (12 6)))', "adamw", 5e-4],
      ["mlp", '(ml-model (:arch "mlp") (:hidden-dims (10 6)))', "adamw", 5e-4],
      ["linear", '(ml-model (:arch "linear") (:hidden-dims ()))', "sgd", 1e-6],
    ];
    const gBatch = mlSplit.train.slice(0, 24);
    for (const [archName, src, opt, wTol] of gateBCases) {
      const tag = `${archName}_${opt}`;
      const initR = mlCall("ml_init_pack", TE2.encode(JSON.stringify({ model_src: src, seed: 42 })));
      assert.equal(initR.ok, true, `Gate B ml_init_pack ${tag} failed`);
      const pkPath = path.join(gateBTmpDir, `pk_${tag}.alnm`);
      fs.writeFileSync(pkPath, Buffer.from(initR.pack_b64, "base64"));
      const reqPath = path.join(gateBTmpDir, `req_${tag}.json`);
      fs.writeFileSync(reqPath, JSON.stringify({ batch: gBatch, lr: 0.04, optimizer: opt }));
      const stepR = mlCall("ml_train_step", TE2.encode(JSON.stringify({ pack_b64: initR.pack_b64, batch: gBatch, lr: 0.04, optimizer: opt })));
      assert.equal(stepR.ok, true, `Gate B ml_train_step ${tag} failed`);
      const stepPath = path.join(gateBTmpDir, `step_${tag}.json`);
      fs.writeFileSync(stepPath, JSON.stringify(stepR));
      const rawB = execFileSync(
        gateBAlienRun,
        ["--lib-dir", path.join(REPO_ROOT, "lib"), gateBOracle, "--ml-parity", pkPath, reqPath, stepPath],
        { encoding: "utf8", timeout: 30000 }
      ).trim();
      const resB = JSON.parse(rawB);
      assert.equal(resB.ok, true);
      assert(resB.max_loss_diff < 1e-6, `Gate B ${tag} loss diff >= 1e-6: ${resB.max_loss_diff}`);
      assert(resB.max_weight_diff < wTol, `Gate B ${tag} weight diff >= ${wTol}: ${resB.max_weight_diff}`);
      if (opt === "sgd") gateBMaxSgdW = Math.max(gateBMaxSgdW, resB.max_weight_diff);
      else gateBMaxAdamW = Math.max(gateBMaxAdamW, resB.max_weight_diff);
    }
    // M15: 3-step stateful AdamW parity (threading opt_state_b64 across 3 distinct mini-batches vs native ml.optim/adamw-step!)
    {
      const initM = mlCall("ml_init_pack", TE2.encode(JSON.stringify({
        model_src: '(ml-model (:arch "dcnv2") (:cross-layers 1) (:hidden-dims (12 6)))', seed: 77,
      })));
      assert.equal(initM.ok, true);
      const b0 = mlSplit.train.slice(0, 16);
      const b1 = mlSplit.train.slice(16, 32);
      const b2 = mlSplit.train.slice(32, 48);
      const s1 = mlCall("ml_train_step", TE2.encode(JSON.stringify({ pack_b64: initM.pack_b64, batch: b0, lr: 0.035, optimizer: "adamw" })));
      assert.equal(s1.ok, true); assert.equal(s1.step, 1); assert(s1.opt_state_b64.length > 20);
      const s2 = mlCall("ml_train_step", TE2.encode(JSON.stringify({ pack_b64: s1.pack_b64, opt_state_b64: s1.opt_state_b64, batch: b1, lr: 0.035, optimizer: "adamw" })));
      assert.equal(s2.ok, true); assert.equal(s2.step, 2);
      const s3 = mlCall("ml_train_step", TE2.encode(JSON.stringify({ pack_b64: s2.pack_b64, opt_state_b64: s2.opt_state_b64, batch: b2, lr: 0.035, optimizer: "adamw" })));
      assert.equal(s3.ok, true); assert.equal(s3.step, 3);
      const pkP = path.join(gateBTmpDir, "pk_multi.alnm");
      const reqP = path.join(gateBTmpDir, "req_multi.json");
      const stP = path.join(gateBTmpDir, "steps_multi.json");
      fs.writeFileSync(pkP, Buffer.from(initM.pack_b64, "base64"));
      fs.writeFileSync(reqP, JSON.stringify({ batches: [b0, b1, b2], lr: 0.035, optimizer: "adamw" }));
      fs.writeFileSync(stP, JSON.stringify([s1, s2, s3]));
      const multiOut = JSON.parse(execFileSync(
        gateBAlienRun,
        ["--lib-dir", path.join(REPO_ROOT, "lib"), gateBOracle, "--ml-parity", pkP, reqP, stP],
        { encoding: "utf8", timeout: 30000 }
      ).trim());
      assert.equal(multiOut.ok, true);
      assert.equal(multiOut.steps, 3);
      assert(multiOut.max_loss_diff < 1e-6, `Stateful 3-step AdamW loss diff: ${multiOut.max_loss_diff}`);
      assert(multiOut.max_weight_diff < 5e-4, `Stateful 3-step AdamW weight diff: ${multiOut.max_weight_diff}`);
      gateBMaxAdamW = Math.max(gateBMaxAdamW, multiOut.max_weight_diff);
    }
  } finally {
    fs.rmSync(gateBTmpDir, { recursive: true, force: true });
  }
} else {
  console.log("[SKIP] Gate B native ML parity: build/alien-run not found");
}

// M20, M21, M22, L2 negative & boundary regressions for ml_wasm & alnm_codec:
assert.equal(mlCall("ml_init_pack", TE2.encode(JSON.stringify({ model_src: '(ml-model (:arch "linear") (:hidden-dims ()))', world_priors_json: "{" }))).ok, false, "Malformed world_priors_json must fail closed");
assert.equal(mlCall("ml_init_pack", TE2.encode(JSON.stringify({ model_src: '(ml-model (:arch "linear") (:hidden-dims ()))', world_priors_json: 17 }))).ok, false, "Wrong-type numeric world_priors_json must fail closed");
// M5: Requesting max_train=480 from 1500-row starter pack must yield exact 480 train rows (no stride-rounding drop to 375!)
const mlSplit480 = whCall("wh_extract_ml_split", TE2.encode(JSON.stringify({
  engagement_events_b64: e1500B64, max_train: 480, max_val: 160,
})), 524288);
assert.equal(mlSplit480.ok, true);
assert.equal(mlSplit480.train.length, 480, `Expected exact 480 train rows, got ${mlSplit480.train.length}`);
assert.equal(mlCall("ml_check_config", TE2.encode('(ml-model (:arch "linear") (:hidden-dims ())) (unknown)')).ok, false, "Trailing forms in model.aln must fail closed");
assert.equal(mlCall("ml_check_config", TE2.encode('(ml-model (:lr 0.01) (:lr 0.05))')).ok, false, "Duplicate directive in model.aln must fail closed");
assert.equal(mlCall("ml_check_config", TE2.encode('(ml-model (:lr 1e-39))')).ok, true, "Positive sub-1e-38 scientific lr (1e-39) must parse cleanly");
assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({
  pack_b64: recB64, batch: [[0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 2, 0, 0]], lr: 0.035, optimizer: "adamw",
}))).ok, false, "Non-binary label (2) must fail closed in ml_train_step");
assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({
  pack_b64: recB64, batch: mlSplit.train.slice(0, 4), lr: 0.035, optimizer: "adamw", opt_state_b64: 12345,
}))).ok, false, "Non-string opt_state_b64 must fail closed instead of silently resetting AdamW");
// Overflowing forward logits (+Inf with y=1) must fail closed instead of yielding zero loss/grad!
assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({
  pack_b64: recB64, batch: [[1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1e38, 1, 1, 1]], lr: 0.035, optimizer: "adamw",
}))).ok, false, "Forward f32 logit overflow must fail closed in ml_train_step");
// O(1)-stack merge sort on large world_priors_json (2000 keys) + SGD step range validation:
{
  const bigPriors = {};
  for (let i = 0; i < 2000; i++) bigPriors[`w${String(2000 - i).padStart(4, "0")}`] = 0.5;
  const bigInit = mlCall("ml_init_pack", TE2.encode(JSON.stringify({
    model_src: '(ml-model (:arch "linear") (:hidden-dims ()))',
    world_priors_json: JSON.stringify(bigPriors),
  })));
  assert.equal(bigInit.ok, true, "2000-key world_priors_json must sort in O(1) Wasm32 stack without overflow");
  assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({
    pack_b64: recB64, batch: mlSplit.train.slice(0, 2), lr: 0.035, optimizer: "sgd", step: -1,
  }))).ok, false, "Negative SGD step must fail closed in ml_train_step");
  assert.equal(mlCall("ml_train_step", TE2.encode(JSON.stringify({
    pack_b64: recB64, batch: mlSplit.train.slice(0, 2), lr: 0.035, optimizer: "sgd", step: 1000000000,
  }))).ok, false, "Out-of-range SGD step >= 1e9 must fail closed in ml_train_step");
}
assert.equal(mlCall("ml_eval_split", TE2.encode(JSON.stringify({
  pack_b64: recB64, rows: [[1e40, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 1, 0, 0]],
}))).ok, false, "Out-of-f32-range feature (1e40) must fail closed before narrowing");
// M21: Tampered metadata (eng_cfg.in_dim = 9 or malformed feat_mask) with valid CRC must be rejected by alnm_codec!
{
  const crcTbl = (() => {
    const t = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let k = 0; k < 8; k++) c = (c & 1) ? (0x82f63b78 ^ (c >>> 1)) : (c >>> 1);
      t[i] = c >>> 0;
    }
    return t;
  })();
  const crc32c = (buf) => {
    let c = 0xffffffff;
    for (let i = 0; i < buf.length; i++) c = crcTbl[(c ^ buf[i]) & 0xff] ^ (c >>> 8);
    return (c ^ 0xffffffff) >>> 0;
  };
  const rewriteMeta = (origBuf, mutFn) => {
    const mlen = origBuf.readUInt32LE(20);
    const meta = JSON.parse(origBuf.subarray(44, 44 + mlen).toString("utf8"));
    mutFn(meta);
    const newMeta = Buffer.from(JSON.stringify(meta), "utf8");
    const out = Buffer.concat([origBuf.subarray(0, 44), newMeta, origBuf.subarray(44 + mlen)]);
    out.writeUInt32LE(newMeta.length, 20);
    out.writeUInt32LE(crc32c(out.subarray(0, out.length - 4)), out.length - 4);
    return out;
  };
  const badInDim = rewriteMeta(Buffer.from(packBytes.recsys_pretrained), (m) => { m.eng_cfg.in_dim = 9; });
  assert.equal(mlCall("ml_validate_pack", badInDim).ok, false, "Contradictory eng_cfg.in_dim=9 must fail validation");
  const badMask = rewriteMeta(Buffer.from(packBytes.recsys_pretrained), (m) => { m.feat_mask = [2, 1, 1, 1, 1, 1, 1, 1]; });
  assert.equal(mlCall("ml_validate_pack", badMask).ok, false, "Non-binary feat_mask must fail validation");
}

// Pinned 10-candidate feature & score parity + GET /api/feed?candidates=1 canonical raw caption_len check!
const parityFix = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, "tests/web/alienpic_ml_feature_parity.json"), "utf8"));
const scLive = mlCall("ml_score_online", TE2.encode(JSON.stringify({
  pack_b64: recB64, explorer_world: parityFix.explorer_world, now_unix: parityFix.now_unix, mode: "engagement", posts: parityFix.posts,
})));
assert.equal(scLive.ok, true);
for (let i = 0; i < parityFix.expected_scores.length; i++) {
  assert(Math.abs(scLive.scores[i].score - parityFix.expected_scores[i].score) < 1e-5, `Feature parity drift at post #${i}`);
}
assert.equal(engine.setBackendSrc(backendSrc.replace('(config :caption-prefix "")', '(config :caption-prefix "[PREFIX_12345] ")')).ok, true);
const candsRes = await engine.getFeedCandidates({});
assert.equal(candsRes.ok, true);
assert(candsRes.posts.length >= 20 && candsRes.now_unix > 0);
for (const p of candsRes.posts.slice(0, 5)) {
  assert(typeof p.author_pop === "number" && p.author_pop > 0, "candidates=1 must include author_pop");
  assert(p.caption_len < p.caption.length, "caption_len must remain canonical raw length before :caption-prefix");
}
console.log(`[PASS] 11. Alien-ML RecSys (sealed eng_auc=${sealedEval.eng_auc.toFixed(3)} vs ${sealedEval.base_eng_auc.toFixed(3)}, vir_auc=${sealedEval.vir_auc.toFixed(3)} vs ${sealedEval.base_vir_auc.toFixed(3)}, Gate B sgd=${gateBMaxSgdW.toExponential(2)} adamw=${gateBMaxAdamW.toExponential(2)} + parity)`);

// 12. Pure-Alien KV-Cached Mini-GPT (Gate A < 1e-4, 30-Prompt OOD Benchmark, Strict Agentic Confirm Tokens).
const llmCall = await makeWasmJsonCaller(path.join(DIST, "alienpic_llm.wasm"));
const llmB64 = bytesToBase64(packBytes.alienpic_agent_llm_q8);
assert.equal(llmCall("llm_validate_pack", packBytes.alienpic_agent_llm_q8).ok, true);
const badLlm = packBytes.alienpic_agent_llm_q8.slice();
badLlm[badLlm.length - 1] ^= 0xff;
assert.equal(llmCall("llm_validate_pack", badLlm).ok, false, "Corrupted Mini-GPT ALNM1 must be rejected");

const gateATids = [85, 58, 32, 115, 104, 111, 119, 32, 101, 117, 114, 111, 112, 97, 32, 112];
const gateAEval = llmCall("llm_eval_logits", TE2.encode(JSON.stringify({
  pack_b64: llmB64, token_ids: gateATids,
})), 262144);
assert.equal(gateAEval.ok, true, `llm_eval_logits failed: ${gateAEval.error}`);
assert.equal(gateAEval.positions, gateATids.length);
assert.equal(gateAEval.logits.length, gateATids.length * gateAEval.vocab_size);
const gateAAlienRun = path.join(REPO_ROOT, "build", "alien-run");
const gateAOracle = path.join(REPO_ROOT, "examples", "alienpic", "playground", "native_oracle.aln");
assert(fs.existsSync(gateAAlienRun) && fs.existsSync(gateAOracle), "Gate A native oracle requires build/alien-run and native_oracle.aln");
const gateATmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "alienpic-gatea-"));
const gateAJsonPath = path.join(gateATmpDir, "wasm_logits.json");
let gateA;
try {
  fs.writeFileSync(gateAJsonPath, JSON.stringify({ token_ids: gateATids, logits: gateAEval.logits }));
  const llmPackPath = path.join(DIST, "packs", manifest.packs.alienpic_agent_llm_q8.file);
  const gateARaw = execFileSync(
    gateAAlienRun,
    ["--lib-dir", path.join(REPO_ROOT, "lib"), gateAOracle, "--llm-parity", llmPackPath, gateAJsonPath],
    { encoding: "utf8", timeout: 30000 }
  ).trim();
  gateA = JSON.parse(gateARaw);
} finally {
  fs.rmSync(gateATmpDir, { recursive: true, force: true });
}
assert.equal(gateA.ok, true);
assert(gateA.max_abs_diff < 1e-4, `Gate A cross-target KV-cache parity failed: ${gateA.max_abs_diff}`);

const oodFix = JSON.parse(fs.readFileSync(path.join(REPO_ROOT, "tests/web/alienpic_llm_ood_prompts.json"), "utf8"));
let pHit = 0;
let aHit = 0;
for (const tc of oodFix.prompts) {
  const gr = llmCall("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: llmB64, prompt: tc.prompt, max_new_tokens: 32, temperature: 0.0, json_grammar: false,
  })));
  let parsed = null;
  try { parsed = JSON.parse((gr.text || "").trim()); } catch { /* miss */ }
  const ok = gr.status === "complete" && parsed && parsed.tool === tc.expected_tool &&
    Object.entries(tc.expected_args).every(([k, v]) => parsed[k] === v);
  if (tc.expected_tool === "unknown") { if (ok) aHit++; } else { if (ok) pHit++; }
}
assert(pHit >= 17, `OOD paraphrase gate failed: ${pHit}/20`);
assert(aHit >= 9, `OOD abstention gate failed: ${aHit}/10`);

// Strict Agentic Tool Security: truncated/stopped output NEVER executes; single-use Confirm token prevents replay/tampering!
assert.equal(validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "truncated" }).ok, false);
assert.equal(validateAgentToolCall({ tool: "drop_all_tables" }, { status: "complete" }).ok, false);
const vLike = validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "complete" });
assert.equal(vLike.ok, true);
assert.equal(vLike.kind, "mutating");
const tok = engine.createPendingConfirmToken({ action: vLike.action, normalizedArgs: vLike.normalizedArgs, llmGenId: 5 });
assert.equal(engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 99 }, llmGenId: 5 }).ok, false, "Tampered post_id must be rejected");
assert.equal(engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 6 }).ok, false, "Wrong llmGenId must be rejected");
assert.equal(engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 5 }).ok, true);
assert.equal(engine.consumeConfirmToken(tok.nonce, { action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 5 }).ok, false, "Replay of consumed Confirm token must be rejected");
// Atomic executeConfirmedLike + cross-tab persisted tx_id invalidation check!
const tok2 = engine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 7 });
const execOk = await engine.executeConfirmedLike(tok2.nonce, { postId: 24, llmGenId: 7 });
assert.equal(execOk.ok, true, "executeConfirmedLike must succeed atomically when tx_id matches");
assert.equal(execOk.response.status, 200);
const tok3 = engine.createPendingConfirmToken({ action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 8 });
// Simulate sibling tab committing tx_id + 1 directly into shared storage!
const bdl = await sharedStore.get("db_bundle");
await sharedStore.set("db_bundle", { ...bdl, tx_id: (bdl.tx_id | 0) + 1 });
const execStale = await engine.executeConfirmedLike(tok3.nonce, { postId: 24, llmGenId: 8 });
assert.equal(execStale.ok, false, "executeConfirmedLike must reject when sibling tab advanced durable tx_id");
await sharedStore.set("db_bundle", bdl); // Restore un-tampered bundle for subsequent groups
console.log(`[PASS] 12. Mini-GPT Agentic LLM (Gate A=${gateA.max_abs_diff.toExponential(2)}, OOD=${pHit}/20 paraphrases + ${aHit}/10 abstentions, Confirm token security)`);

// 13. Alien Brand Assets, Dual Theme Tokens, SVG Chart DOM Hygiene, Worker CSP & Framed Read-Only Lockout.
assert(html.includes("worker-src 'self'"), "CSP must include worker-src 'self'");
const requiredBrandSvgs = [
  "alien-lockup-dark.svg", "alien-lockup-light.svg",
  "alien-web-icon.svg", "alien-web-icon-dark.svg",
  "alien-db-icon.svg", "alien-db-icon-dark.svg",
  "alien-warehouse-icon.svg", "alien-warehouse-icon-dark.svg",
  "alien-ml-icon.svg", "alien-ml-icon-dark.svg",
  "alien-touch-icon.svg", "alien-touch-icon-dark.svg",
  "alien-os-icon.svg", "alien-os-icon-dark.svg",
];
for (const svg of requiredBrandSvgs) {
  assert(fs.existsSync(path.join(DIST, "assets/brand", svg)), `missing Alien brand SVG: ${svg}`);
}
for (const jsFile of [
  "playground_packs.mjs", "playground_wh_worker.mjs", "playground_ml_worker.mjs",
  "playground_llm_worker.mjs", "playground_wh_client.mjs", "playground_engine.mjs",
  "playground_editor.mjs", "playground_app.mjs", "playground_os_host.mjs", "playground_os_ui.mjs",
]) {
  const src = fs.readFileSync(path.join(DIST, jsFile), "utf8");
  assert(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `${jsFile} must never use DOM HTML sink APIs`);
}
const css = fs.readFileSync(path.join(DIST, "playground.css"), "utf8");
assert(css.includes('html[data-theme="dark"]') && css.includes('html[data-theme="light"]'), "Both Cosmic Dark and Crisp Light themes must exist");
assert(css.includes("#2DD4BF") && css.includes("#0D9488"), "Official Alien teal tokens must be present");

// Pure-DOM SVG charts render without innerHTML
const chartBox = doc.createElement("div");
renderFunnelChartSvg(doc, chartBox, sum50k.funnel);
assert.equal(chartBox.children[0].tagName, "SVG");
renderMlCurveSvg(doc, chartBox, [{ step: 1, loss: 0.61, auc: 0.68 }, { step: 2, loss: 0.54, auc: 0.73 }], 0.58);
assert.equal(chartBox.children[0].tagName, "SVG");

// Framed Read-Only Clickjacking Lockout: zero writes on cold boot + 403 on all mutations!
let framedWrites = 0;
const spyStore = {
  async get() { return null; },
  async set() { framedWrites++; },
  async del() { framedWrites++; },
  async clear() { framedWrites++; },
};
const framedEngine = await createPlaygroundEngine({
  compilerWasmBytes: compBytes, backendWasmBytes: backBytes, storage: spyStore, framedReadOnly: true,
});
await framedEngine.init(backendSrc);
assert.equal(framedWrites, 0, "Framed read-only cold boot must perform ZERO persistent storage writes");
assert.equal((await framedEngine.request({ method: "GET", path: "/api/feed" })).status, 200);
assert.equal((await framedEngine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(query :from posts :select (id) :limit 2)" }) })).status, 200);
assert.equal((await framedEngine.request({ method: "POST", path: "/api/posts/24/like" })).status, 403, "Framed POST /like must be blocked");
assert.equal((await framedEngine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: '(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' }) })).status, 403, "Framed mutating AlienQL must be blocked");
assert.equal((await framedEngine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql: ';; bypass comment\n(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' }) })).status, 403, "Comment-prefixed AlienQL mutation must be blocked in framed mode");
assert.equal((await framedEngine.request({ method: "POST", path: "/api/aql", bodyBytes: TE2.encode(JSON.stringify({ aql: '(insert posts (99 "Europa" "@x" "hi" "photo_0" 1 1))' })) })).status, 403, "bodyBytes AlienQL mutation must be blocked in framed mode");
assert.equal((await framedEngine.request({ method: "POST", path: "/api/auth/session", allowFramedSession: true })).status, 403, "Caller-supplied allowFramedSession must NOT bypass framed lockout");
assert.equal(framedEngine.setBackendSrc(backendSrc).ok, false, "Framed setBackendSrc must be blocked");
await assert.rejects(() => framedEngine.resetDb(), /read-only/i);
assert.equal(validateAgentToolCall({ tool: "like_post", post_id: 24 }, { status: "complete", framedReadOnly: true }).ok, false);
const framedPacks = createPackManager({ framedReadOnly: true, fetchImpl: async () => new Response(JSON.stringify(manifest)) });
await assert.rejects(() => framedPacks.loadPack("engagement_events_40k", { optional: true }), /read-only/i);
framedEngine.close();
console.log("[PASS] 13. Alien brand SVGs, dual themes, SVG charts, Worker CSP & framed read-only lockout verified");

// 14. AlienOS Stateful Kernel Governance, CAS VFS, AI One-Shot Security, Framed RO Sticky Reboot & Paginated Snapshots.
const { createAlienOsHost, OS_R, OS_W, OS_G } = await import(pathToFileURL(path.join(DIST, "playground_os_host.mjs")).href);
const { createAlienOsUi, formatRightsMask } = await import(pathToFileURL(path.join(DIST, "playground_os_ui.mjs")).href);
const osWasmBytes = fs.readFileSync(path.join(DIST, "alien_os.wasm"));
assert.ok(osWasmBytes.length < 500_000, `alien_os.wasm must stay sub-500 KB raw (got ${osWasmBytes.length} B)`);

// Verify alien_os.wasm exports stateful os_k_* ONLY (never caller-forged os_step_json / os_boot_json!)
const osModCheck = await WebAssembly.compile(osWasmBytes);
const osExportNames = new Set(WebAssembly.Module.exports(osModCheck).map((e) => e.name));
assert(osExportNames.has("os_k_boot"), "alien_os.wasm must export os_k_boot");
assert(osExportNames.has("os_k_exec"), "alien_os.wasm must export os_k_exec");
assert(osExportNames.has("os_k_read"), "alien_os.wasm must export os_k_read");
assert(!osExportNames.has("os_step_json"), "alien_os.wasm must NEVER export caller-forged os_step_json");
assert(!osExportNames.has("os_boot_json"), "alien_os.wasm must NEVER export legacy os_boot_json");

const osHost = await createAlienOsHost({
  osWasmBytes,
  framedReadOnly: false,
  initialFiles: {
    "/apps/alienpic/ui.aln": uiSrc,
    "/apps/alienpic/backend.aln": backendSrc,
    "/data/packs/manifest.json": JSON.stringify(manifest),
  },
});
const snap0 = osHost.getSnapshot();
assert.equal(snap0.boot_id, 1);
assert.equal(Object.keys(snap0.domains).length, 10, "All 10 AlienOS Playground domains must be registered");
assert.equal(snap0.domains.aliendb.state, "RUNNING");
assert.equal(snap0.domains.alienai.state, "RUNNING");
assert.equal(snap0.objects.o_db.epoch, 1);
assert(snap0.vfs_files.some((f) => f.path === "/apps/alienpic/ui.aln"), "Canonical VFS must contain ui.aln");
assert.equal(formatRightsMask(OS_R | OS_W | OS_G), "RW---G-- (35)");

// Canonical CAS VFS: path traversal rejected, immutable /etc & /data/packs rejected, CAS conflict enforced!
assert.equal(osHost.vfsRead("shell", "/etc/../etc/motd").ok, false, "Path traversal must be rejected (ERR_PATH)");
assert.equal(osHost.vfsWrite("workbench", "/etc/motd", "hack").ok, false, "Immutable /etc must fail ERR_RO");
assert.equal(osHost.vfsWrite("workbench", "/data/packs/manifest.json", "{}").ok, false, "Immutable /data/packs must fail ERR_RO");
const uiStat = osHost.vfsStat("workbench", "/apps/alienpic/ui.aln");
assert.equal(uiStat.ok, true);
const casConflict = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; stale", { expectedRev: uiStat.stat.rev + 99 });
assert.equal(casConflict.ok, false, "Stale expected_rev must fail ERR_CAS");
assert(String(casConflict.error).startsWith("ERR_CAS"), `Expected ERR_CAS, got ${casConflict.error}`);
const casOk = osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", `${uiSrc}\n;; vfs-cas-ok\n`, { expectedRev: uiStat.stat.rev });
assert.equal(casOk.ok, true, "Matching (boot_id, expected_rev) CAS write must succeed");
assert(osHost.vfsRead("shell", "/apps/alienpic/ui.aln").content.includes("vfs-cas-ok"));

// Wire Playground engine to live AlienOS osGate & verify capability revocation isolation!
const osEngine = await createPlaygroundEngine({
  compilerWasmBytes: compBytes,
  backendWasmBytes: backBytes,
  storage: sharedStore,
  osGate: {
    checkDbRead: (l) => osHost.checkDbRead(l),
    checkDbWrite: (l) => osHost.checkDbWrite(l),
    authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec),
    authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
  },
});
await osEngine.init(backendSrc);

// Untrusted alienai security proof: direct write fails, one-shot like_post succeeds ONCE + replay fails, draft_caption uses o_ui ONLY!
const aiSec = osHost.runAiSecurityDemo();
assert.equal(aiSec.ok, true, `runAiSecurityDemo must pass all 6 proofs:\n${aiSec.output}`);

const likeTok = osEngine.createPendingConfirmToken({
  action: "like_post",
  normalizedArgs: { post_id: 24 },
  llmGenId: 42,
  aiGen: osHost.getDomainGen("alienai"),
});
const likeExec = await osEngine.executeConfirmedLike(likeTok.nonce, {
  postId: 24,
  llmGenId: 42,
  liveAiGen: osHost.getDomainGen("alienai"),
  liveLlmGenId: 42,
});
assert.equal(likeExec.ok, true, "Confirmed like_post must succeed via AlienOS one-shot o_db W cap");
assert.equal(likeExec.response.status, 200);
const likeReplay = await osEngine.executeConfirmedLike(likeTok.nonce, {
  postId: 24,
  llmGenId: 42,
  liveAiGen: osHost.getDomainGen("alienai"),
  liveLlmGenId: 42,
});
assert.equal(likeReplay.ok, false, "Replay of confirmed like_post must fail");

const draftTok = osEngine.createPendingConfirmToken({
  action: "draft_caption",
  normalizedArgs: { world: "Europa", caption: "AlienOS one-shot composer!" },
  llmGenId: 43,
  aiGen: osHost.getDomainGen("alienai"),
  uiGen: osHost.getDomainGen("alienpic-ui"),
});
const draftExec = osEngine.executeConfirmedDraft(draftTok.nonce, {
  world: "Europa",
  caption: "AlienOS one-shot composer!",
  llmGenId: 43,
  liveAiGen: osHost.getDomainGen("alienai"),
  liveUiGen: osHost.getDomainGen("alienpic-ui"),
});
assert.equal(draftExec.ok, true, "Confirmed draft_caption must consume one-shot o_ui W cap (never touching o_db)");

// Operator O(1) revocation of o_db immediately blocks DB requests, resetDb, AND setBackendSrc while o_vfs & o_dw keep working!
const revDb = osHost.revokeObj("o_db");
assert.equal(revDb.ok, true);
assert.equal((await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status, 403, "Revoked o_db must return 403");
await assert.rejects(() => osEngine.resetDb(), /ERR_|CAP_DENIED/i, "resetDb must fail when o_db is revoked");
assert.equal(osEngine.setBackendSrc(backendSrc).ok, false, "setBackendSrc must fail when o_db is revoked");
assert.equal(osHost.vfsRead("shell", "/etc/motd").ok, true, "Revoking o_db must NOT break o_vfs");
assert.equal(osHost.checkDwRead("probe").ok, true, "Revoking o_db must NOT break o_dw");

// Crashing aliendb while o_db is operator-revoked MUST NOT bypass op_revoked!
const crashWhileRevoked = await osHost.crashDomain("aliendb");
assert.equal(crashWhileRevoked.ok, true);
assert.equal((await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status, 403, "Crashing aliendb must NOT bypass operator revocation");

// Restore Defaults cleanly recovers via init (rebooting to boot_id=2 when an object was op_revoked)!
const restored = osHost.restoreDefaults();
assert.equal(restored.ok, true);
assert.equal(osHost.getBootId(), 2);
assert.equal((await osEngine.request({ method: "POST", path: "/api/posts/24/like" })).status, 200, "DB writes must work again after restoreDefaults");

// Single-slot revocation + restoreDefaults re-derives slot via init WITHOUT rebooting!
const wbVfsSlot = osHost.findSlot("workbench", "o_vfs", OS_W);
assert(wbVfsSlot.length > 0);
assert.equal(osHost.revokeSlot(wbVfsSlot).ok, true);
assert.equal(osHost.findSlot("workbench", "o_vfs", OS_W), "", "findSlot must never return revoked slots");
assert.equal(osHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; denied").ok, false);
const slotRestored = osHost.restoreDefaults();
assert.equal(slotRestored.ok, true);
assert.equal(osHost.getBootId(), 2, "Single-slot restoreDefaults must re-derive without rebooting");
assert(osHost.findSlot("workbench", "o_vfs", OS_W).length > 0, "workbench o_vfs W slot must be restored");

// Cancel token + AlienQL read-only lexer edge cases
const cancelTok = osEngine.createPendingConfirmToken({
  action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 50, aiGen: osHost.getDomainGen("alienai"),
});
assert.equal(osEngine.cancelConfirmToken(cancelTok.nonce), true);
assert.equal((await osEngine.executeConfirmedLike(cancelTok.nonce, { postId: 24, llmGenId: 50, liveAiGen: osHost.getDomainGen("alienai"), liveLlmGenId: 50 })).ok, false);
assert.equal(osEngine.isReadOnlyAql('(query :from posts :where (= caption "a)b;c"))'), true, "Parens and semicolons inside AQL string literal must be allowed");
assert.equal(osEngine.isReadOnlyAql("(tables) (delete posts)"), false, "Multi-form AlienQL must be rejected fail-closed");
assert.equal(osEngine.isReadOnlyAql("(query1 :from posts)"), false, "query1 identifier must NOT match query");
assert.equal(osEngine.isReadOnlyAql("SELECT * FROM posts"), false, "Raw SQL must NOT be classified as read-only AlienQL");

// Framed Read-Only double-latch inside AlienOS: sticky across reboot + shell mutating commands blocked!
const framedOsHost = await createAlienOsHost({ osWasmBytes, framedReadOnly: true });
assert.equal(framedOsHost.isFramedReadOnly(), true);
assert.equal(framedOsHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; blocked").ok, false, "framed_ro must block VFS writes (ERR_RO)");
assert.equal(framedOsHost.execAs("shell", "yield", [1]).ok, false, "framed_ro must block yield (ERR_RO)");
assert.equal((await framedOsHost.execShellCommand("crash aliendb")).ok, false, "framed_ro shell must block crash");
assert.equal((await framedOsHost.execShellCommand("reboot")).ok, false, "framed_ro shell must block reboot");
assert.equal((await framedOsHost.execShellCommand("restore-defaults")).ok, false, "framed_ro shell must block restore-defaults");
const rbFramed = framedOsHost.rebootOs();
assert.equal(rbFramed.ok, true);
assert.equal(framedOsHost.isFramedReadOnly(), true, "framed_ro MUST remain sticky across reboot");
assert.equal(framedOsHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; still blocked").ok, false, "framed_ro must still block writes after reboot");

// Zero-innerHTML AlienOS UI renderer smoke test on fake DOM
const fakeOsIds = new Map();
const fakeOsDoc = {
  body: new FakeEl("body", doc),
  createElement: (t) => {
    const el = new FakeEl(t, doc);
    el.classList = { toggle() {}, add() {}, remove() {} };
    return el;
  },
  createDocumentFragment: () => ({ isFrag: true, children: [], appendChild(c) { this.children.push(c); return c; } }),
  getElementById: (id) => {
    if (!fakeOsIds.has(id)) {
      const el = new FakeEl("div", doc);
      el.classList = { toggle() {}, add() {}, remove() {} };
      fakeOsIds.set(id, el);
    }
    return fakeOsIds.get(id);
  },
  querySelectorAll: () => [],
};
const osUiTest = createAlienOsUi({ doc: fakeOsDoc, osHost });
osUiTest.setWorkspaceMode("split");
osUiTest.refresh();
assert(fakeOsIds.get("pg-os-tick-badge").textContent.includes("AlienOS b2"), "AlienOS top bar badge must render live boot_id");
assert.equal(fakeOsIds.get("pg-os-health-strip").children.length, 5, "Domain health strip must render all 5 live pills");

// H1 & H2 regressions: per-domain DB capability gating (alienai / alienpic-ui) & boot-bound AI Confirm invalidation across reboot!
{
  const osGatedEng = await createPlaygroundEngine({
    compilerWasmBytes: compBytes,
    backendWasmBytes: backBytes,
    storage: new Map(),
    osGate: {
      getBootId: () => osHost.getBootId(),
      checkDbRead: (label, dom = "workbench") => osHost.checkDbRead(label, dom),
      checkDbWrite: (label, dom = "workbench") => osHost.checkDbWrite(label, dom),
      authorizeConfirmedLike: (rec) => osHost.authorizeConfirmedLike(rec),
      authorizeConfirmedDraft: (rec) => osHost.authorizeConfirmedDraft(rec),
    },
  });
  await osGatedEng.init(backendSrc);
  const aiSlot = osHost.findSlot("alienai", "o_db", 1);
  assert(aiSlot, "alienai must initially hold o_db R slot");
  assert.equal((await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "alienai" })).status, 200);
  // Read-only POST /api/aql under dom:alienai is classified as read-only and succeeds with alienai's o_db R slot!
  assert.equal((await osGatedEng.request({
    method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(tables)" }), callerDomain: "alienai",
  })).status, 200, "Read-only AQL under dom:alienai must succeed with o_db R slot");
  assert.equal(osHost.revokeSlot(aiSlot).ok, true);
  assert.equal((await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "alienai" })).status, 403, "Revoking alienai o_db R slot must deny alienai DB reads");
  assert.equal((await osGatedEng.request({
    method: "POST", path: "/api/aql", body: JSON.stringify({ aql: "(tables)" }), callerDomain: "alienai",
  })).status, 403, "Revoking alienai o_db R slot must deny alienai AQL reads");
  assert.equal((await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "workbench" })).status, 200, "Workbench DB read must remain unaffected");
  assert.equal((await osGatedEng.request({ method: "GET", path: "/api/feed", callerDomain: "typo_domain" })).status, 403, "Explicit unknown callerDomain must fail closed with 403 (never fall back to workbench)");

  // H1 Warehouse path: revoking alienai's o_dw R slot must deny alienai Warehouse queries while workbench queries still succeed!
  const osGatedWh = createWarehouseClient({
    deltaStore: mockDeltaStore,
    osCheckOp: (op, meta = {}) => {
      const dom = meta && Object.prototype.hasOwnProperty.call(meta, "callerDomain") ? meta.callerDomain : "workbench";
      return osHost.checkDwRead(op, dom);
    },
    createWorker: (gen) => {
      let dead = false;
      let wEpoch = 1, wRev = 0;
      const w = {
        onmessage: null, onerror: null, terminate() { dead = true; },
        postMessage(msg) {
          if (dead) return;
          setTimeout(() => {
            if (dead) return;
            if (msg.type === "INIT" || msg.type === "LOAD_CATALOG") {
              wEpoch = msg.resetEpoch; wRev = msg.catalogRev;
            }
            w.onmessage?.({ data: { id: msg.id, type: msg.type, workerGen: gen, resetEpoch: wEpoch, catalogRev: wRev, ok: true, data: { ok: true, rows: [[1]] }, ms: 1 } });
          }, 2);
        },
      };
      return w;
    },
  });
  await osGatedWh.init({ usersBytes: packBytes.users_dim_200, accountBytes: packBytes.account_events_500, engagementBytes: packBytes.engagement_events_1500 });
  const aiDwSlot = osHost.findSlot("alienai", "o_dw", 1);
  assert(aiDwSlot, "alienai must initially hold o_dw R slot");
  assert.equal((await osGatedWh.queryAql("(tables)", { callerDomain: "alienai" })).ok, true);
  assert.equal(osHost.revokeSlot(aiDwSlot).ok, true);
  await assert.rejects(() => osGatedWh.queryAql("(tables)", { callerDomain: "alienai" }), /ERR_REVOKED/i, "Revoking alienai o_dw R slot must deny alienai Warehouse queries");
  await assert.rejects(() => osGatedWh.queryAql("(tables)", { callerDomain: "" }), /ERR_UNKNOWN_DOMAIN/i, "Explicit empty callerDomain must fail closed (never default to workbench)");
  await assert.rejects(() => osGatedWh.queryAql("(tables)", { callerDomain: null }), /ERR_UNKNOWN_DOMAIN/i, "Explicit null callerDomain must fail closed (never default to workbench)");
  await assert.rejects(() => osGatedWh.queryAql("(tables)", { callerDomain: "bogus_dom" }), /ERR_UNKNOWN_DOMAIN/i, "Explicit unknown callerDomain must fail closed");
  await assert.rejects(() => osGatedWh.queryAql("(tables)", { callerDomain: "constructor" }), /ERR_UNKNOWN_DOMAIN/i, "Inherited Object.prototype property name must fail closed with ERR_UNKNOWN_DOMAIN");
  assert.equal((await osGatedWh.queryAql("(tables)", { callerDomain: "workbench" })).ok, true, "Workbench Warehouse queries must remain unaffected");
  osGatedWh.close();
  const uiSlot = osHost.findSlot("alienpic-ui", "o_db", 2);
  assert(uiSlot, "alienpic-ui must initially hold o_db W slot");
  assert.equal(osHost.revokeSlot(uiSlot).ok, true);
  assert.equal((await osGatedEng.request({ method: "POST", path: "/api/posts/24/like", callerDomain: "alienpic-ui" })).status, 403, "Revoking alienpic-ui o_db W slot must deny UI likes");
  assert.equal(osHost.restoreDefaults().ok, true);

  // H2: Pending AI Confirm token created before OS reboot MUST be rejected after reboot even if DB state is unchanged!
  const preBootTok = osGatedEng.createPendingConfirmToken({
    action: "like_post", normalizedArgs: { post_id: 24 }, llmGenId: 9, osBootId: osHost.getBootId(),
  });
  const preDraftTok = osGatedEng.createPendingConfirmToken({
    action: "draft_caption", normalizedArgs: { world: "Europa", caption: "hi" }, llmGenId: 9, osBootId: osHost.getBootId(),
  });
  const rb = osHost.rebootOs();
  assert.equal(rb.ok, true);
  const postBootLike = await osGatedEng.executeConfirmedLike(preBootTok.nonce, { postId: 24, llmGenId: 9 });
  assert.equal(postBootLike.ok, false, "Pending like_post approval must NOT survive an AlienOS reboot");
  const postBootDraft = osGatedEng.executeConfirmedDraft(preDraftTok.nonce, { world: "Europa", caption: "hi", llmGenId: 9 });
  assert.equal(postBootDraft.ok, false, "Pending draft_caption approval must NOT survive an AlienOS reboot");
  osGatedEng.close();
}
console.log("[PASS] 14. AlienOS stateful kernel governance, CAS VFS, AI one-shot caps, per-domain gating, boot-bound approvals, op_revoked, framed_ro sticky reboot & UI verified");

// 15. AlienOS 2-Phase Staged Linear IPC (ERR_MOVED) & Live Multi-Domain Crash/Supervisor Respawn.
// 15a. Built-in use-after-move proof inside alien_os.wasm
const uam = osHost.runUseAfterMoveDemo();
assert.equal(uam.ok, true, `test-uam must trap sender with ERR_MOVED:\n${uam.output}`);
assert(uam.output.includes("ERR_MOVED"));

// 15b. 2-phase staged transferLinearBuffer: pre-detach throw aborts cleanly, real move commits & tombstones sender handle!
let abortTriggered = false;
await assert.rejects(() => osHost.transferLinearBuffer({
  src: "workbench",
  dst: "aliendw",
  label: "abort_test",
  byteLen: 128,
  onDetachPost: async () => { abortTriggered = true; throw new Error("simulated pre-detach throw"); },
  onRelease: async () => ({ ok: true }),
}), /simulated pre-detach throw/);
assert.equal(abortTriggered, true);

const payloadBuf = new Uint8Array([65, 76, 78, 68, 87, 49, 0, 1]).buffer;
let capturedSrcHandle = "";
let stagedBytes = 0;
let releasedOk = false;
const xferRes = await osHost.transferLinearBuffer({
  src: "workbench",
  dst: "aliendw",
  label: "engagement_pack",
  byteLen: payloadBuf.byteLength,
  onDetachPost: async (_xferId, srcHandle) => {
    capturedSrcHandle = srcHandle;
    // Simulate transferable ArrayBuffer detach via structuredClone(..., { transfer: [payloadBuf] })!
    const moved = structuredClone(payloadBuf, { transfer: [payloadBuf] });
    stagedBytes = moved.byteLength;
  },
  onRelease: async () => {
    releasedOk = true;
    return { ok: true, stagedBytes };
  },
});
assert.equal(xferRes.ok, true);
assert.equal(payloadBuf.byteLength, 0, "Sender ArrayBuffer must be detached (byteLength === 0) after linear transfer");
assert.equal(stagedBytes, 8);
assert.equal(releasedOk, true);
const postMoveRead = osHost.execAs("workbench", "frame_read", [capturedSrcHandle]);
assert.equal(postMoveRead.ok, false, "Sender reading moved frame handle must trap ERR_MOVED");
assert(String(postMoveRead.error).startsWith("ERR_MOVED"), `Expected ERR_MOVED, got ${postMoveRead.error}`);

// 15b2. Quarantine path: crashing dst between STAGE_TRANSFER and ipc_commit_detach triggers onDiscard + quarantine!
let discardCalled = false;
await assert.rejects(() => osHost.transferLinearBuffer({
  src: "workbench",
  dst: "alienml",
  label: "quarantine_test",
  byteLen: 64,
  onDetachPost: async () => {
    // Crash alienml right after staging so dst_gen changes before ipc_commit_detach!
    await osHost.crashDomain("alienml");
  },
  onDiscard: async () => { discardCalled = true; },
  onRelease: async () => ({ ok: true }),
}), /ERR_STALE|ERR_QUARANTINED/i);
assert.equal(discardCalled, true, "Quarantined transfer must invoke onDiscard and never release");

// 15b3. Verify createWarehouseClient enforces osCheckOp (revoking o_dw blocks Warehouse ops!)
const osWhClient = createWarehouseClient({
  wasmUrl: "./alienpic_warehouse.wasm",
  osCheckOp: (op) => (["wh_load_packs", "wh_import", "wh_delta_write", "wh_reset"].includes(op)
    ? osHost.checkDwWrite(op) : osHost.checkDwRead(op)),
});
const wbDwSlot = osHost.findSlot("workbench", "o_dw", OS_R);
assert.equal(osHost.revokeSlot(wbDwSlot).ok, true);
await assert.rejects(() => osWhClient.queryAql("(tables)"), /ERR_REVOKED|CAP_DENIED/i, "Revoking o_dw must block Warehouse queryAql");
osWhClient.close();
assert.equal(osHost.restoreDefaults().ok, true);

// 15b4. Verify alienml crashDomain callback receives incremented newGen during phase === "recover"
let observedMlNewGen = 0;
const mlCrashBefore = osHost.getDomainGen("alienml");
const mlCrashRes = await osHost.crashDomain("alienml", async ({ phase, newGen }) => {
  if (phase === "recover") observedMlNewGen = newGen;
});
assert.equal(mlCrashRes.ok, true);
assert.equal(observedMlNewGen, mlCrashBefore + 1, "hostRespawnFn recover phase must receive incremented newGen");

// 15c. Live Multi-Domain Crash & Supervisor Respawn (non-crashable rejection + aliendb WAL+media durability + alienai Confirm invalidation)
for (const prot of ["kernel", "init", "vfs", "workbench", "shell"]) {
  const r = await osHost.crashDomain(prot);
  assert.equal(r.ok, false, `Protected domain ${prot} must reject crash`);
  assert(String(r.error).startsWith("ERR_NOT_CRASHABLE"), `Expected ERR_NOT_CRASHABLE for ${prot}`);
}

const dbGenBefore = osHost.getDomainGen("aliendb");
const statsBeforeCrash = osEngine.getStorageStats();
const dbCrash = await osHost.crashDomain("aliendb", async ({ phase }) => {
  if (phase === "recover") {
    await osEngine.crashAndRespawnBackend({
      onReloadBackendSrc: () => backendSrc,
    });
  }
});
assert.equal(dbCrash.ok, true, `aliendb crash & respawn failed: ${dbCrash.error}`);
assert.equal(osHost.getDomainGen("aliendb"), dbGenBefore + 1, "aliendb domain_gen must increment on crash/respawn");
const statsAfterCrash = osEngine.getStorageStats();
assert.equal(statsAfterCrash.txId, statsBeforeCrash.txId, "aliendb respawn must replay exact durable WAL tx_id");
assert(statsAfterCrash.uploadedPhotos >= 1, "aliendb respawn must replay durable uploaded media from storage");
const feedAfterCrash = await osEngine.request({ method: "GET", path: "/api/feed" });
assert.equal(feedAfterCrash.status, 200);
assert(JSON.parse(feedAfterCrash.body).posts.some((p) => p.id === 25), "Uploaded post #25 must survive aliendb Wasm crash & respawn");

// Crash alienai -> bumps alienai gen & invalidates pending AI Confirm tokens bound to old aiGen!
const staleAiTok = osEngine.createPendingConfirmToken({
  action: "like_post",
  normalizedArgs: { post_id: 24 },
  llmGenId: 99,
  aiGen: osHost.getDomainGen("alienai"),
});
const aiCrash = await osHost.crashDomain("alienai");
assert.equal(aiCrash.ok, true);
assert.equal(osHost.getDomainGen("alienai"), 2);
const staleAiExec = await osEngine.executeConfirmedLike(staleAiTok.nonce, {
  postId: 24,
  llmGenId: 99,
  liveAiGen: osHost.getDomainGen("alienai"),
  liveLlmGenId: 99,
});
assert.equal(staleAiExec.ok, false, "Pending AI Confirm token bound to pre-crash alienai gen must be rejected");
osEngine.close();
console.log("[PASS] 15. AlienOS 2-phase linear IPC (ERR_MOVED + detached ArrayBuffer) & live multi-domain crash/respawn verified");

// 16. Uniform Wasm32 Host Hardening: unsigned pointer-bounds/overlap validation, resize caps,
//     fail-closed trap recovery across stateless & stateful AlienOS hosts, and Trusted Types policies.
const {
  assertWasmRegion,
  assertDisjointRegions,
  readWasmCString,
  createStatelessWasmCaller,
  createTrustedWorkerUrl,
  assignTrustedSsrSrcdoc,
} = await import(pathToFileURL(path.join(DIST, "playground_wasm_rt.mjs")).href);

{
  const mem = new WebAssembly.Memory({ initial: 1 }); // 65,536 B
  assertWasmRegion(mem, 16, 65520, "exact-end");
  assert.throws(() => assertWasmRegion(mem, 0, 1, "null"), /out of bounds/i);
  assert.throws(() => assertWasmRegion(mem, -16, 4, "neg"), /out of bounds/i);
  assert.throws(() => assertWasmRegion(mem, 65530, 8, "oob"), /out of bounds/i);
  assert.throws(() => assertWasmRegion(mem, 0x100000000, 1, "u32-hi"), /out of bounds/i);
  assertDisjointRegions(100, 100, 200, 100, "adjacent-ok");
  assert.throws(() => assertDisjointRegions(100, 101, 200, 100, "overlap"), /overlapping/i);
  new Uint8Array(mem.buffer, 32, 6).set([65, 76, 73, 69, 78, 0]);
  assert.equal(readWasmCString(mem, 32), "ALIEN");
  assert.equal(readWasmCString(mem, 0), "");
  assert.equal(readWasmCString(mem, 999999), "");

  // Adversarial stateless Wasm host scenarios: trap, OOB ptr, overlap ptr, resize bomb, rc > cap.
  let mode = "ok";
  let freeCalls = 0;
  let allocCalls = 0;
  let instCount = 0;
  const caller = createStatelessWasmCaller({
    label: "adversarial",
    maxResizeBytes: 1024 * 1024,
    instantiate: () => {
      instCount++;
      const memory = new WebAssembly.Memory({ initial: 2 });
      let bump = 1024;
      return {
        exports: {
          memory,
          alien_wasm_alloc(n) {
            allocCalls++;
            if (mode === "oob_in" && allocCalls === 1) return memory.buffer.byteLength + 64;
            if (mode === "overlap_out" && allocCalls === 2) return 1024;
            const p = bump;
            bump += Math.max(16, Number(n));
            return p;
          },
          alien_wasm_free() { freeCalls++; },
          op(ip, il, op, cap) {
            if (mode === "trap") throw new WebAssembly.RuntimeError("unreachable");
            if (mode === "resize_bomb") return -50000000n;
            if (mode === "rc_oob") return BigInt(Number(cap) + 17);
            const txt = new TextEncoder().encode('{"ok":true,"n":42}');
            new Uint8Array(memory.buffer, op, txt.length).set(txt);
            return BigInt(txt.length);
          },
        },
      };
    },
  });
  assert.equal(caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }).n, 42);
  const baseInst = instCount;

  // (a) Trap skips free(), recycles instance, and subsequent call succeeds!
  mode = "trap"; freeCalls = 0;
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }), WebAssembly.RuntimeError);
  assert.equal(freeCalls, 0, "Trapped Wasm instance must skip alien_wasm_free()");
  assert.equal(instCount, baseInst + 1, "Trapped Wasm instance must recycle immediately");
  mode = "ok";
  assert.equal(caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }).n, 42);

  // (b) OOB pointer rejected before memory write & recycled
  mode = "oob_in"; allocCalls = 0;
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }), /out of bounds/i);
  assert.equal(instCount, baseInst + 2);

  // (c) Overlapping output pointer rejected & recycled
  mode = "overlap_out"; allocCalls = 0;
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }), /overlapping/i);
  assert.equal(instCount, baseInst + 3);

  // (d) Resize-cap bomb (-50 MB) rejected before alloc & recycled
  mode = "resize_bomb";
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }), /invalid resize cap/i);
  assert.equal(instCount, baseInst + 4);

  // (e) Output length rc > cap rejected before slicing & recycled
  mode = "rc_oob";
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 256 }), /output length out of bounds/i);
  assert.equal(instCount, baseInst + 5);

  // (e2) Failed recycle clears exp = null (never retains poisoned instance on transient OOM!)
  let failNextInst = true;
  const oomCaller = createStatelessWasmCaller({
    label: "oom_recycle",
    instantiate: () => {
      if (!failNextInst) {
        failNextInst = true;
        throw new Error("transient OOM");
      }
      failNextInst = false;
      const memory = new WebAssembly.Memory({ initial: 1 });
      return {
        exports: {
          memory,
          alien_wasm_alloc: () => 1024,
          alien_wasm_free: () => {},
          op: () => { throw new WebAssembly.RuntimeError("unreachable"); },
        },
      };
    },
  });
  assert.throws(() => oomCaller.callJson("op", new TextEncoder().encode("{}"), { initCap: 64 }), /transient OOM/);
  assert.equal(oomCaller.getStats().memoryBytes, 0, "Failed recycle must clear exp = null instead of keeping trapped instance");

  // (f) Real AlienOS stateful host trap recovery:
  //     (f1) Persistent trapping kernel -> MUST fail closed (recovered: false, faulted: true)
  //     (f2) Transient 1-shot trapping kernel -> MUST recover cleanly (recovered: true, bootId=2, framed_ro preserved, subsequent calls ok: true!)
  const bootJson = new TextEncoder().encode(
    '{"ok":true,"principals":{"init":{"dom":"init","gen":1,"tok":"t1"},"shell":{"dom":"shell","gen":1,"tok":"t2"}}}'
  );
  const okReadJson = new TextEncoder().encode(
    '{"ok":true,"output":{"obj":"o_sysinfo","valid":true,"rights":33,"rows":[],"items":[],"next_cursor":"","truncated":false,"tick":1,"framed_ro":true},"effects":[]}'
  );
  function uleb(v) {
    const out = [];
    do { let b = v & 0x7f; v >>>= 7; if (v) b |= 0x80; out.push(b); } while (v);
    return out;
  }
  function sleb(v) {
    const out = [];
    let more = true;
    while (more) {
      let b = v & 0x7f;
      v >>= 7;
      if ((v === 0 && (b & 0x40) === 0) || (v === -1 && (b & 0x40) !== 0)) more = false;
      else b |= 0x80;
      out.push(b);
    }
    return out;
  }
  function sec(id, body) { return [id, ...uleb(body.length), ...body]; }
  function strBytes(s) { const b = [...new TextEncoder().encode(s)]; return [...uleb(b.length), ...b]; }
  function fnBody(locals, instrs) {
    const b = [...locals, ...instrs, 0x0b];
    return [...uleb(b.length), ...b];
  }
  function buildSyntheticOsWasm(persistentTrap) {
    const typeSec = sec(1, [
      5,
      0x60, 1, 0x7f, 1, 0x7f,
      0x60, 2, 0x7f, 0x7f, 0,
      0x60, 6, 0x7e, 0x7e, 0x7f, 0x7e, 0x7f, 0x7e, 1, 0x7e,
      0x60, 2, 0x7f, 0x7e, 1, 0x7e,
      0x60, 3, 0x7e, 0x7f, 0x7e, 1, 0x7e,
    ]);
    const funcSec = sec(3, [5, 0, 1, 2, 3, 4]);
    const memSec = sec(5, [1, 0, 16]);
    // g0: bump=4096, g1: lastBootId=0, g2: execCount=0
    const globSec = sec(6, [
      3,
      0x7f, 1, 0x41, ...sleb(4096), 0x0b,
      0x7f, 1, 0x41, 0, 0x0b,
      0x7f, 1, 0x41, 0, 0x0b,
    ]);
    const expSec = sec(7, [
      6,
      ...strBytes("memory"), 2, 0,
      ...strBytes("alien_wasm_alloc"), 0, 0,
      ...strBytes("alien_wasm_free"), 0, 1,
      ...strBytes("os_k_boot"), 0, 2,
      ...strBytes("os_k_exec"), 0, 3,
      ...strBytes("os_k_read"), 0, 4,
    ]);
    const bAlloc = fnBody([1, 1, 0x7f], [
      0x23, 0, 0x21, 1,
      0x20, 1, 0x20, 0, 0x6a, 0x41, 16, 0x6a, 0x24, 0,
      0x20, 1,
    ]);
    const bFree = fnBody([0], []);
    // os_k_boot(bid, flags, inp, inl, outp, cap): g1 = i32.wrap(bid); g2 = 0; copy bootJson@32 -> outp; return len
    const bBoot = fnBody([1, 1, 0x7f], [
      0x20, 0, 0xa7, 0x24, 1,
      0x41, 0, 0x24, 2,
      0x41, 0, 0x21, 6,
      0x02, 0x40,
        0x03, 0x40,
          0x20, 6, 0x41, ...sleb(bootJson.length), 0x4f, 0x0d, 1,
          0x20, 4, 0x20, 6, 0x6a,
          0x20, 6, 0x41, 32, 0x6a, 0x2d, 0, 0,
          0x3a, 0, 0,
          0x20, 6, 0x41, 1, 0x6a, 0x21, 6,
          0x0c, 0,
        0x0b,
      0x0b,
      0x42, ...sleb(bootJson.length),
    ]);
    // os_k_exec(inp, inl): if persistentTrap -> unreachable; else if (g1 == 1 && i32.wrap(inl) >= 220) unreachable; return 0
    const bExec = persistentTrap
      ? fnBody([0], [0x00])
      : fnBody([0], [
          0x23, 1, 0x41, 1, 0x46,
          0x20, 1, 0xa7, 0x41, ...sleb(220), 0x4e,
          0x71,
          0x04, 0x40,
            0x00,
          0x0b,
          0x42, 0,
        ]);
    // os_k_read(reqId, outp, cap): copy okReadJson@256 -> outp; return len
    const bRead = fnBody([1, 1, 0x7f], [
      0x41, 0, 0x21, 3,
      0x02, 0x40,
        0x03, 0x40,
          0x20, 3, 0x41, ...sleb(okReadJson.length), 0x4f, 0x0d, 1,
          0x20, 1, 0x20, 3, 0x6a,
          0x20, 3, 0x41, ...sleb(256), 0x6a, 0x2d, 0, 0,
          0x3a, 0, 0,
          0x20, 3, 0x41, 1, 0x6a, 0x21, 3,
          0x0c, 0,
        0x0b,
      0x0b,
      0x42, ...sleb(okReadJson.length),
    ]);
    const codeSec = sec(10, [5, ...bAlloc, ...bFree, ...bBoot, ...bExec, ...bRead]);
    const dataSec = sec(11, [
      2,
      0, 0x41, 32, 0x0b, ...uleb(bootJson.length), ...bootJson,
      0, 0x41, ...sleb(256), 0x0b, ...uleb(okReadJson.length), ...okReadJson,
    ]);
    return new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, ...typeSec, ...funcSec, ...memSec, ...globSec, ...expSec, ...codeSec, ...dataSec]);
  }

  // (f1) Persistent trapping kernel MUST fail closed (recovered: false, faulted: true)
  const persistTrapWasm = buildSyntheticOsWasm(true);
  assert.equal(WebAssembly.validate(persistTrapWasm), true);
  const persistOsHost = await createAlienOsHost({ osWasmBytes: persistTrapWasm, framedReadOnly: true });
  assert.equal(persistOsHost.getWasmStats().kernelFaulted, true, "Persistent trap during boot snapshot must fault kernel fail-closed");
  const persistCall = persistOsHost.execAs("init", "probe_trap", []);
  assert.equal(persistCall.ok, false);
  assert.equal(persistCall.recovered, false, "Faulted kernel must NEVER claim recovered: true");

  // (f2) One-shot transient trap on boot_id=1 (payload >= 220 B) MUST recover cleanly on boot_id=2!
  const transientTrapWasm = buildSyntheticOsWasm(false);
  assert.equal(WebAssembly.validate(transientTrapWasm), true);
  const transientOsHost = await createAlienOsHost({ osWasmBytes: transientTrapWasm, framedReadOnly: true });
  assert.equal(transientOsHost.getWasmStats().kernelFaulted, false, "Clean boot must not fault kernel");
  assert.equal(transientOsHost.getBootId(), 1);
  const recRes = transientOsHost.execAs("init", "probe_oneshot_trap", ["x".repeat(240)]);
  assert.equal(recRes.ok, false);
  assert.equal(recRes.recovered, true, "Transient trap must recover cleanly onto fresh kernel instance");
  assert.equal(recRes.faulted, false);
  assert.equal(transientOsHost.getBootId(), 2, "Recovered kernel must advance monotonic bootId");
  assert.equal(transientOsHost.getWasmStats().trapRecoveryCount, 1);
  assert.equal(transientOsHost.getWasmStats().kernelFaulted, false);
  assert.equal(transientOsHost.isFramedReadOnly(), true, "framed_ro sticky latch must survive Wasm trap recovery");
  const afterRec = transientOsHost.execAs("init", "post_recovery_ping", ["x".repeat(240)]);
  assert.equal(afterRec.ok, true, "Kernel must remain fully operable after transient trap recovery");

  // (f3) Real alien_os.wasm transient trap recovery MUST re-enforce opRevokedObjs via cap_revoke(slot, "obj")
  //      and (f4) preserve BOTH opRevokedObjs AND sticky framed_ro when latch_ro followed revokeObj!
  {
    const origInst = WebAssembly.Instance;
    let trapNextExec = false;
    WebAssembly.Instance = function WrappedInstance(mod, imports) {
      const real = new origInst(mod, imports);
      const wrap = {};
      for (const k of Object.keys(real.exports)) wrap[k] = real.exports[k];
      const origExec = wrap.os_k_exec;
      wrap.os_k_exec = function (...args) {
        if (trapNextExec) {
          trapNextExec = false;
          throw new WebAssembly.RuntimeError("simulated transient os trap");
        }
        return origExec(...args);
      };
      return { exports: wrap };
    };
    try {
      // (f3) opRevokedObjs without framed_ro
      const revTrapHost = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
      assert.equal(revTrapHost.revokeObj("o_db").ok, true);
      trapNextExec = true;
      const r3 = revTrapHost.execAs("shell", "clock_ns", []);
      assert.equal(r3.ok, false);
      assert.equal(r3.recovered, true, "Real alien_os.wasm trap with opRevokedObjs must recover via cap_revoke");
      assert.equal(r3.faulted, false);
      assert.equal(revTrapHost.getWasmStats().kernelFaulted, false);
      assert.equal(revTrapHost.checkDbWrite("after_trap").ok, false, "o_db must stay revoked after trap recovery");

      // (f5) H3: Individually revoked durable slot (revokeSlot) MUST remain revoked across real alien_os.wasm trap recovery!
      const slotTrapHost = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
      const wbDbSlot = slotTrapHost.findSlot("workbench", "o_db", 2);
      assert(wbDbSlot, "workbench must initially hold o_db W slot");
      assert.equal(slotTrapHost.revokeSlot(wbDbSlot).ok, true);
      assert.equal(slotTrapHost.checkDbWrite("before_slot_trap").ok, false, "Revoked workbench o_db slot must deny writes");
      trapNextExec = true;
      const r5 = slotTrapHost.execAs("shell", "clock_ns", []);
      assert.equal(r5.ok, false);
      assert.equal(r5.recovered, true, "Trap recovery with opRevokedSlots must succeed cleanly");
      assert.equal(slotTrapHost.checkDbWrite("after_slot_trap").ok, false, "Individually revoked workbench o_db slot MUST remain revoked after trap recovery");
      // Explicit operator reboot intentionally clears revocations while keeping framed_ro sticky (Lean M24 parity!)
      assert.equal(slotTrapHost.rebootOs().ok, true);
      assert.equal(slotTrapHost.checkDbWrite("after_explicit_reboot").ok, true, "Explicit operator reboot restores clean default caps");
      // (f6) Codex M3: Deriving a duplicate grant & revoking ONLY the derived slot must NOT revoke the surviving default grant across trap recovery!
      const initDbG = slotTrapHost.findSlot("init", "o_db", 32);
      const dupDer = slotTrapHost.execAs("init", "cap_derive", [initDbG, "workbench", 35, 0, "", "/dev/db"]);
      assert.equal(dupDer.ok, true);
      assert.equal(slotTrapHost.revokeSlot(dupDer.output).ok, true);
      trapNextExec = true;
      const r6 = slotTrapHost.execAs("shell", "clock_ns", []);
      assert.equal(r6.recovered, true);
      assert.equal(slotTrapHost.checkDbWrite("surviving_default_after_dup_revoke").ok, true, "Surviving default grant must remain usable after revoking a duplicate derived slot");
      // (f6b) Opus V23 M1: Respawned domain's re-minted default slot revoked via revokeSlot() MUST stay revoked across a subsequent trap recovery!
      assert.equal((await slotTrapHost.crashDomain("alienai")).ok, true);
      const aiRespawnedDb = slotTrapHost.findSlot("alienai", "o_db", 1);
      assert(aiRespawnedDb, "respawned alienai must hold re-minted default o_db R slot");
      assert.equal(slotTrapHost.revokeSlot(aiRespawnedDb).ok, true);
      trapNextExec = true;
      const r6b = slotTrapHost.execAs("shell", "clock_ns", []);
      assert.equal(r6b.recovered, true);
      assert.equal(slotTrapHost.checkDbRead("after_respawn_revoke_trap", "alienai").ok, false, "Revoked default slot on respawned domain MUST stay revoked across trap recovery");
      // (f7) Codex H1: Trap occurring inside revokeSlot()'s post-revoke snapshot AFTER cap_revoke succeeds MUST preserve revocation!
      {
        let trapAfterRevoke = false;
        let sawCapRevoke = false;
        const origInst2 = WebAssembly.Instance;
        WebAssembly.Instance = function WrappedInst2(mod, imports) {
          const real = new origInst2(mod, imports);
          const wrap = {};
          for (const k of Object.keys(real.exports)) wrap[k] = real.exports[k];
          const origExec2 = wrap.os_k_exec;
          wrap.os_k_exec = function (inp, inl) {
            const txt = new TextDecoder().decode(new Uint8Array(wrap.memory.buffer, inp, Number(inl)));
            if (trapAfterRevoke && sawCapRevoke) {
              trapAfterRevoke = false;
              sawCapRevoke = false;
              throw new WebAssembly.RuntimeError("simulated trap during post-revoke snapshot");
            }
            const rc = origExec2(inp, inl);
            if (trapAfterRevoke && txt.includes('"cap_revoke"')) sawCapRevoke = true;
            return rc;
          };
          return { exports: wrap };
        };
        try {
          const midTrapHost = await createAlienOsHost({ osWasmBytes, framedReadOnly: false });
          const wbSlot = midTrapHost.findSlot("workbench", "o_db", 2);
          assert(wbSlot);
          trapAfterRevoke = true;
          const rvMid = midTrapHost.revokeSlot(wbSlot);
          assert.equal(rvMid.ok, true, `revokeSlot with post-revoke trap recovery must verify & hold revocation: ${rvMid.error}`);
          assert.equal(midTrapHost.getBootId(), 2, "Post-revoke trap must have recovered onto boot 2");
          assert.equal(midTrapHost.checkDbWrite("after_mid_revoke_trap").ok, false, "Revoked default slot MUST stay revoked when trap fires during post-revoke refreshSnapshot");
        } finally {
          WebAssembly.Instance = origInst2;
        }
      }
      assert.equal(revTrapHost.vfsRead("shell", "/etc/motd").ok, true, "Unrevoked o_vfs must stay usable after trap recovery");

      // (f4) opRevokedObjs + sticky framed_ro latched afterwards
      assert.equal(revTrapHost.latchRo().ok, true);
      trapNextExec = true;
      const r4 = revTrapHost.execAs("shell", "clock_ns", []);
      assert.equal(r4.ok, false);
      assert.equal(r4.recovered, true, "Real alien_os.wasm trap with opRevokedObjs + framed_ro must recover cleanly");
      assert.equal(r4.faulted, false);
      assert.equal(revTrapHost.isFramedReadOnly(), true, "framed_ro must stay latched after trap recovery");
      assert.equal(revTrapHost.checkDbRead("after_ro_trap").ok, false, "o_db must remain revoked after framed_ro trap recovery");
      assert.equal(revTrapHost.vfsWrite("workbench", "/apps/alienpic/ui.aln", ";; denied").ok, false, "framed_ro must still refuse writes");
      assert.equal(revTrapHost.vfsRead("shell", "/etc/motd").ok, true, "Read-only VFS reads must still work after recovery");
    } finally {
      WebAssembly.Instance = origInst;
    }
  }

  // (e3) Invalid initCap (<= 0 or > maxResizeBytes) rejected before alloc
  mode = "ok";
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 0 }), /invalid initCap/i);
  assert.throws(() => caller.callJson("op", new TextEncoder().encode("{}"), { initCap: 2 * 1024 * 1024 }), /invalid initCap/i);

  // (g) Trusted Types policy enforcement (same-dir allowlisted Workers, no query/hash/credentials, sandbox="" + <!doctype html> SSR)
  const createdPolicies = [];
  const origTT = globalThis.trustedTypes;
  globalThis.trustedTypes = {
    createPolicy(name, rules) {
      createdPolicies.push(name);
      return {
        createScriptURL: (u, b) => ({ __tt: name, url: rules.createScriptURL(u, b) }),
        createHTML: (h) => ({ __tt: name, html: rules.createHTML(h) }),
      };
    },
  };
  try {
    const okWorker = createTrustedWorkerUrl("./playground_wh_worker.mjs", "https://alienlang.github.io/alien/playground/playground_wh_client.mjs");
    assert.equal(okWorker.__tt, "alien-pg-worker");
    assert.equal(okWorker.url, "https://alienlang.github.io/alien/playground/playground_wh_worker.mjs");
    assert.throws(() => createTrustedWorkerUrl("https://evil.example/playground_wh_worker.mjs", "https://alienlang.github.io/alien/playground/a.mjs"), /origin mismatch/i);
    assert.throws(() => createTrustedWorkerUrl("https://user:pass@alienlang.github.io/alien/playground/playground_wh_worker.mjs", "https://alienlang.github.io/alien/playground/a.mjs"), /credentials rejected/i);
    assert.throws(() => createTrustedWorkerUrl("ftp://alienlang.github.io/alien/playground/playground_wh_worker.mjs", "ftp://alienlang.github.io/alien/playground/a.mjs"), /protocol rejected/i);
    assert.throws(() => createTrustedWorkerUrl("/other-repo/playground_wh_worker.mjs", "https://alienlang.github.io/alien/playground/a.mjs"), /Unauthorized worker/i);
    assert.throws(() => createTrustedWorkerUrl("./playground_wh_worker.mjs?x=1", "https://alienlang.github.io/alien/playground/a.mjs"), /query\/hash rejected/i);
    assert.throws(() => createTrustedWorkerUrl("./evil_worker.mjs", "https://alienlang.github.io/alien/playground/a.mjs"), /Unauthorized worker/i);

    const safeFrame = { getAttribute: (k) => (k === "sandbox" ? "" : null), srcdoc: null };
    assignTrustedSsrSrcdoc(safeFrame, "<!doctype html><html><body>Safe</body></html>");
    assert.equal(safeFrame.srcdoc.__tt, "alien-pg-ssr");
    assert.equal(safeFrame.srcdoc.html, "<!doctype html><html><body>Safe</body></html>");
    assert.throws(() => assignTrustedSsrSrcdoc(safeFrame, "<script>alert(1)</script>"), /<!doctype html>/i);
    const unsafeFrame = { getAttribute: (k) => (k === "sandbox" ? "allow-scripts" : null), srcdoc: null };
    assert.throws(() => assignTrustedSsrSrcdoc(unsafeFrame, "<!doctype html><html><body>Bad</body></html>"), /non-sandboxed/i);
    const nonIframe = { tagName: "DIV", getAttribute: (k) => (k === "sandbox" ? "" : null), srcdoc: null };
    assert.throws(() => assignTrustedSsrSrcdoc(nonIframe, "<!doctype html><html><body>Bad</body></html>"), /non-sandboxed/i);
    assert(createdPolicies.includes("alien-pg-worker") && createdPolicies.includes("alien-pg-ssr"));
  } finally {
    if (origTT === undefined) delete globalThis.trustedTypes;
    else globalThis.trustedTypes = origTT;
  }
}
console.log("[PASS] 16. Uniform Wasm32 host hardening (pointer bounds/overlap/resize-cap/trap recovery) & Trusted Types verified");

// 17. Deterministic 500-Case Adversarial Fuzzing, Native-vs-Wasm32 Differential Oracle & #pg1 Shareable Permalinks.
{
  // Seeded xorshift32 PRNG for 100% reproducible fuzzing
  let seed = 0x51a9c0de;
  const rnd = () => {
    seed ^= (seed << 13) >>> 0;
    seed ^= (seed >>> 17) >>> 0;
    seed ^= (seed << 5) >>> 0;
    return seed >>> 0;
  };
  const pick = (arr) => arr[rnd() % arr.length];

  // (a) 250-case deterministic PRNG fuzz over AlienDB AlienQL (dedicated fuzzEngine with high rate-limit so all 250 hit AQL parser/executor!)
  const fuzzEngine = await createPlaygroundEngine({
    compilerWasmBytes: compBytes,
    backendWasmBytes: backBytes,
    initialAmbcBytes: initAmbc,
  });
  try {
    await fuzzEngine.init(backendSrc.replace(/:rate-limit-cap\s+\d+/, ":rate-limit-cap 5000"));
    const runDbAql = async (aql) => {
      const resp = await fuzzEngine.request({ method: "POST", path: "/api/aql", body: JSON.stringify({ aql }) });
      return JSON.parse(resp.body);
    };
    const preCount = (await runDbAql("(query :from posts :select ((as (count *) n)))")).rows[0][0];
    const dbAtoms = [
      "(", ")", ":from", ":where", ":select", ":order-by", ":limit", ":join", "posts", "users", "follows",
      "id", "likes", "caption", "planet", "author", "999999999999", "-1", "\"'; DROP TABLE posts; --\"",
      "(count *)", "(sum likes)", "true", "false", "nil", "unknown_col", "(concat caption caption)",
      "(drop-table posts)", "(exec \"rm -rf /\")", "\u0000", "(((())))",
    ];
    for (let i = 0; i < 250; i++) {
      let q = "";
      const mode = i % 5;
      if (mode === 0) {
        const toks = 1 + (rnd() % 14);
        for (let t = 0; t < toks; t++) q += (t ? " " : "") + pick(dbAtoms);
      } else if (mode === 1) {
        q = "(".repeat(1 + (rnd() % 32)) + "query :from posts" + ")".repeat(rnd() % 20);
      } else if (mode === 2) {
        q = `(query :from ${pick(["posts", "users", "bogus_tbl", "123"])} :where (${pick(["=", ">", "<", "badop"])} ${pick(["likes", "id", "caption"])} ${pick(["0", "\"x\"", "-999"])}) :select (${pick(["id", "(count *)", "badcol"])}) :limit ${pick(["0", "1", "999999", "-5", "abc"])})`;
      } else if (mode === 3) {
        q = `SELECT * FROM posts WHERE id = ${rnd() % 100}; DROP TABLE users; --`;
      } else {
        q = `(query :from posts :select (id) :limit 3) ` + "x".repeat(rnd() % 64);
      }
      const r = await runDbAql(q);
      assert(r && typeof r === "object" && typeof r.ok === "boolean", `DB fuzz #${i} must return JSON object`);
    }
    const postCount = (await runDbAql("(query :from posts :select ((as (count *) n)))")).rows[0][0];
    assert.equal(postCount, preCount, "250-case DB AQL fuzz must leave DB healthy & preserve row count");
  } finally {
    fuzzEngine.close();
  }

  // (b) 150-case deterministic PRNG fuzz over AlienDW Wave 9 AlienQL + wh_guard (warehouse.wasm)
  const whAtoms = [
    "(", ")", "query", "with", "union-all", "intersect", "except", "render-sql", "explain", "tables",
    ":from", ":join", ":where", ":group-by", ":select", ":order-by", ":limit", ":distinct",
    "engagement_events", "account_events", "users_dim", "creator_world", "user_id", "engaged",
    "(count *)", "(row-number :over (:partition-by (creator_world) :order-by ((user_id desc))))",
    "(concat creator_world creator_world)", "((inner account_events :on (= engagement_events.user_id account_events.user_id)))",
    "((inner users_dim :on (= engagement_events.creator_world users_dim.home_world)))",
    "999999", "-7", "\"bad\"", "true", "false",
  ];
  const whAdversarial = [
    // >4 CTEs must be rejected
    "(with ((c1 (query :from users_dim :select (user_id) :limit 5)) (c2 (query :from users_dim :select (user_id) :limit 5)) (c3 (query :from users_dim :select (user_id) :limit 5)) (c4 (query :from users_dim :select (user_id) :limit 5)) (c5 (query :from users_dim :select (user_id) :limit 5))) (query :from c1 :select (user_id)))",
    // >24 projected columns must be rejected
    `(query :from users_dim :select (${Array.from({ length: 26 }, (_, k) => `(as user_id c${k})`).join(" ")}) :limit 2)`,
    // >6 nested depth must be rejected
    "(with ((a (with ((b (with ((c (with ((d (with ((e (with ((f (with ((g (query :from users_dim :select (user_id) :limit 1))) (query :from g :select (user_id))))) (query :from f :select (user_id))))) (query :from e :select (user_id))))) (query :from d :select (user_id))))) (query :from c :select (user_id))))) (query :from b :select (user_id))))) (query :from a :select (user_id)))",
    // Raw SQL must be rejected
    "SELECT creator_world, COUNT(*) FROM engagement_events GROUP BY creator_world",
  ];
  for (let i = 0; i < 150; i++) {
    let aql;
    if (i < whAdversarial.length) {
      aql = whAdversarial[i];
    } else {
      const toks = 1 + (rnd() % 16);
      const parts = [];
      for (let t = 0; t < toks; t++) parts.push(pick(whAtoms));
      aql = parts.join(" ");
    }
    const r = whCall("wh_query_aql", TE2.encode(JSON.stringify({
      users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64, aql,
    })));
    assert(r && typeof r === "object" && typeof r.ok === "boolean", `WH fuzz #${i} must return JSON object`);
    if (i < whAdversarial.length) {
      assert.equal(r.ok, false, `WH adversarial guard case #${i} must fail closed`);
    }
  }
  const whPostFuzz = whCall("wh_query_aql", TE2.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
    aql: "(query :from users_dim :select ((as (count *) n)))",
  })));
  assert.equal(whPostFuzz.ok, true);
  assert.equal(whPostFuzz.rows[0][0], 200, "Warehouse must remain healthy after 150-case AQL fuzz");

  // (c) 100-case deterministic PRNG fuzz over ALNM1 binary packs (ml.wasm + llm.wasm)
  const recOrig = packBytes.recsys_pretrained;
  const llmOrig = packBytes.alienpic_agent_llm_q8;
  for (let i = 0; i < 100; i++) {
    const isLlm = (i % 2) === 1;
    const base = isLlm ? llmOrig : recOrig;
    let mutated;
    const kind = i % 5;
    if (kind === 0) {
      mutated = base.slice(0, rnd() % Math.min(64, base.length)); // truncated header/body
    } else if (kind === 1) {
      mutated = base.slice();
      mutated[rnd() % mutated.length] ^= (1 + (rnd() % 255)); // single-byte bitflip (CRC/header)
    } else if (kind === 2) {
      mutated = new Uint8Array(rnd() % 96);
      for (let k = 0; k < mutated.length; k++) mutated[k] = rnd() & 0xff; // random junk
    } else if (kind === 3) {
      mutated = base.slice();
      mutated[0] = 0x58; // bad magic
    } else {
      mutated = new Uint8Array(base.length + 13);
      mutated.set(base, 0); // trailing garbage
    }
    const r = isLlm
      ? llmCall("llm_validate_pack", mutated)
      : mlCall("ml_validate_pack", mutated);
    assert.equal(r.ok, false, `ALNM1 fuzz #${i} (${isLlm ? "llm" : "ml"}, kind=${kind}) must reject fail-closed`);
  }
  assert.equal(mlCall("ml_validate_pack", recOrig).ok, true, "ml.wasm must stay healthy after ALNM1 fuzz");
  assert.equal(llmCall("llm_validate_pack", llmOrig).ok, true, "llm.wasm must stay healthy after ALNM1 fuzz");

  // (d) Native vs Wasm32 Differential Oracle (bit-exact parity across ALL 5 real Wave 9 WAREHOUSE_PRESETS via native_oracle.aln!)
  const alienRunBin = path.join(REPO_ROOT, "build", "alien-run");
  const oracleAln = path.join(REPO_ROOT, "examples", "alienpic", "playground", "native_oracle.aln");
  if (fs.existsSync(alienRunBin) && fs.existsSync(oracleAln)) {
    const { WAREHOUSE_PRESETS } = await import(pathToFileURL(path.join(DIST, "playground_editor.mjs")).href);
    const oracleQueries = Object.values(WAREHOUSE_PRESETS);
    assert(oracleQueries.length >= 5, "Expected >=5 canonical WAREHOUSE_PRESETS for differential oracle");
    const uPath = path.join(DIST, "packs", manifest.packs.users_dim_200.file);
    const aPath = path.join(DIST, "packs", manifest.packs.account_events_500.file);
    const ePath = path.join(DIST, "packs", manifest.packs.engagement_events_1500.file);
    const nativeOut = execFileSync(
      alienRunBin,
      ["--lib-dir", path.join(REPO_ROOT, "lib"), oracleAln, uPath, aPath, ePath, ...oracleQueries],
      { encoding: "utf8", timeout: 30000 }
    ).trim().split("\n");
    assert.equal(nativeOut.length, oracleQueries.length, "Native oracle must output one row-array per preset");
    for (let i = 0; i < oracleQueries.length; i++) {
      const nativeRows = JSON.parse(nativeOut[i]);
      const wasmRes = whCall("wh_query_aql", TE2.encode(JSON.stringify({
        users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
        aql: oracleQueries[i],
      })));
      assert.equal(wasmRes.ok, true, `Wasm32 oracle preset #${i} must succeed`);
      assert.deepEqual(wasmRes.rows, nativeRows, `Native vs Wasm32 differential mismatch on WAREHOUSE_PRESETS[${i}]`);
    }
  }

  // (e) Zero-Server Shareable Permalink (#pg1= / #pg1z=) roundtrip, schema, zip-bomb & read-only hygiene
  const { encodeShareHash, decodeShareHash, SHARE_MAX_DECODED_BYTES } = await import(
    pathToFileURL(path.join(DIST, "playground_share.mjs")).href
  );
  const sampleSnap = {
    tab: "wh",
    ws: "split",
    wh: "(query :from engagement_events :group-by (creator_world) :select (creator_world (as (count *) n)) :order-by ((n desc)))",
  };
  const encodedHash = await encodeShareHash(sampleSnap);
  assert(encodedHash.startsWith("#pg1=") || encodedHash.startsWith("#pg1z="), "Must emit #pg1= or #pg1z= hash");
  const decodedSnap = await decodeShareHash(encodedHash);
  assert.deepEqual(decodedSnap, { v: 1, ...sampleSnap }, "Share hash must roundtrip bit-for-bit");
  assert.equal(await decodeShareHash("#unrelated=123"), null, "Non-pg1 hash must return null");
  await assert.rejects(() => encodeShareHash({ tab: "evil_tab" }), /Invalid share tab/i);
  await assert.rejects(() => encodeShareHash({ tab: "ui", unknownKey: "x" }), /Unknown share key/i);
  await assert.rejects(() => encodeShareHash({ tab: "aql", aql: "x".repeat(5000) }), /exceeds/i);
  await assert.rejects(() => decodeShareHash("#pg1=!!!invalid!!!"), /Invalid base64url/i);
  await assert.rejects(() => decodeShareHash("#pg1=a"), /Invalid base64url/i);
  const uiSnap = { tab: "ui", ws: "playground", ui: ";; custom ui share test\n" };
  assert.deepEqual(await decodeShareHash(await encodeShareHash(uiSnap)), { v: 1, ...uiSnap });
  // M2: Verify the ACTUAL shipped 20.7 KiB alienpic_live.aln file round-trips cleanly via encodeShareHash/decodeShareHash!
  const shippedUiSnap = { tab: "ui", ws: "playground", ui: uiSrc };
  const shippedUiHash = await encodeShareHash(shippedUiSnap);
  assert(shippedUiHash.startsWith("#pg1z=") && shippedUiHash.length <= 24576, `Shipped UI share hash must fit cap (got ${shippedUiHash.length} chars)`);
  assert.deepEqual(await decodeShareHash(shippedUiHash), { v: 1, ...shippedUiSnap }, "Actual shipped alienpic_live.aln must roundtrip cleanly");
  // Zip-bomb DoS test: compress >32 KiB of zeros (tiny compressed size, >SHARE_MAX_DECODED_BYTES decompressed) -> MUST reject!
  if (typeof CompressionStream === "function") {
    const bigZeros = new TextEncoder().encode(JSON.stringify({ v: 1, tab: "ui", ui: "a".repeat(SHARE_MAX_DECODED_BYTES + 8192) }));
    const cs = new CompressionStream("deflate-raw");
    const w = cs.writable.getWriter();
    const wp = w.write(bigZeros).then(() => w.close());
    const rd = cs.readable.getReader();
    const ch = [];
    while (true) { const { value, done } = await rd.read(); if (done) break; ch.push(value); }
    await wp;
    let zLen = 0; for (const c of ch) zLen += c.byteLength;
    const zBuf = new Uint8Array(zLen); let off = 0; for (const c of ch) { zBuf.set(c, off); off += c.byteLength; }
    let bin = ""; for (let i = 0; i < zBuf.length; i++) bin += String.fromCharCode(zBuf[i]);
    const bombHash = "#pg1z=" + btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/g, "");
    assert(bombHash.length < 256, "Zip-bomb test payload should be small on the wire");
    await assert.rejects(() => decodeShareHash(bombHash), /exceeds 32768 B cap/i);
  }
  assert(html.includes('id="pg-share-btn"'), "index.html must expose zero-server Share button");
  assert(html.includes('aria-live="polite"'), "index.html status bar must expose aria-live=polite");

  // (f) Round R2 exact-key ffi-state cache invalidation & non-poisoning tests across WH, LLM & Backend!
  const whCacheCaller = createStatelessWasmCaller({
    module: new WebAssembly.Module(fs.readFileSync(path.join(DIST, "alienpic_warehouse.wasm"))),
    maxLinearBytes: 64 * 1024 * 1024,
    largePayloadThreshold: 48 * 1024 * 1024,
    label: "wh_cache_test",
  });
  const whHit1 = whCacheCaller.callJson("wh_query_aql", TE2.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
    aql: "(query :from engagement_events :group (creator_world user_world) :having (> cnt 10) :select ((as (count *) cnt) (as (sum engaged) eng)) :order ((desc cnt)) :limit 10)",
  })));
  assert.equal(whHit1.ok, true);
  assert(whHit1.rows.length > 0, "HashStr2 + :having query must return rows");
  const whHit2 = whCacheCaller.callJson("wh_query_aql", TE2.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
    aql: "(query :from engagement_events :group (creator_world user_world) :having (> cnt 10) :select ((as (count *) cnt) (as (sum engaged) eng)) :order ((desc cnt)) :limit 10)",
  })));
  assert.deepEqual(whHit2.rows, whHit1.rows, "Warm exact-key cached WH query must be bit-identical to cold");
  const badEng = packBytes.engagement_events_1500.slice();
  badEng[badEng.length - 1] ^= 1;
  const whBad = whCacheCaller.callJson("wh_query_aql", TE2.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: bytesToBase64(badEng),
    aql: "(tables)",
  })));
  assert.equal(whBad.ok, false, "1-byte mutated ALNDW1 stripe must miss WH cache and fail closed");
  const whStillOk = whCacheCaller.callJson("wh_query_aql", TE2.encode(JSON.stringify({
    users_dim_b64: uB64, account_events_b64: a500B64, engagement_events_b64: e1500B64,
    aql: "(tables)",
  })));
  assert.equal(whStillOk.ok, true, "Rejected mutated stripe must not poison WH cache");

  const llmCacheCaller = createStatelessWasmCaller({
    module: new WebAssembly.Module(fs.readFileSync(path.join(DIST, "alienpic_llm.wasm"))),
    maxLinearBytes: 64 * 1024 * 1024,
    largePayloadThreshold: 48 * 1024 * 1024,
    label: "llm_cache_test",
  });
  const llmGen1 = llmCacheCaller.callJson("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true,
  })), { initCap: 131072 });
  assert.equal(llmGen1.ok, true);
  // Interleaved prompt B between A1 and A2 proves GrammarState/ModelWeights cache has zero mutable cross-prompt state leak!
  const llmGenB = llmCacheCaller.callJson("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: rank by virality\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true,
  })), { initCap: 131072 });
  assert.equal(llmGenB.ok, true);
  assert.notEqual(llmGenB.text, llmGen1.text, "Distinct prompt B must produce distinct output from cached prompt A");
  const llmGen2 = llmCacheCaller.callJson("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true,
  })), { initCap: 131072 });
  assert.equal(llmGen2.text, llmGen1.text, "Warm exact-key cached LLM JSON-PDA decode must match cold bit-for-bit after interleaved prompt");
  const badLlm2 = packBytes.alienpic_agent_llm_q8.slice();
  badLlm2[badLlm2.length - 1] ^= 1;
  const llmBad2 = llmCacheCaller.callJson("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: bytesToBase64(badLlm2), prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true,
  })), { initCap: 131072 });
  assert.equal(llmBad2.ok, false, "1-byte mutated ALNM1 pack must miss LLM cache and fail closed");
  const llmStillOk = llmCacheCaller.callJson("llm_generate", TE2.encode(JSON.stringify({
    pack_b64: llmB64, prompt: "U: show europa photos\nA: ", max_new_tokens: 32, temperature: 0.0, seed: 7, json_grammar: true,
  })), { initCap: 131072 });
  assert.equal(llmStillOk.text, llmGen1.text, "Rejected mutated pack must not poison LLM cache");
}
console.log("[PASS] 17. 500-case deterministic PRNG fuzz, Native-vs-Wasm32 differential oracle & #pg1 shareable permalinks verified");

host.destroy();
engine.close();
engine2.close();
console.log("\n[ALL PASS] AlienPic Full-Stack Wasm Playground on AlienOS E2E suite passed (17/17 groups)!");

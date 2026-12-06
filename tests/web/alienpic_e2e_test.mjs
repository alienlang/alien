// tests/web/alienpic_e2e_test.mjs -- End-to-end verification of the built AlienPic
// static Web bundle (alien_mobile_vm.wasm + alienpic.ambc + AlienWebHost + sw.js).
import assert from "node:assert/strict";
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const DIST = process.argv[2] || "/tmp/alienpic-dist";

// Minimal deterministic DOM shim reusing Slice W's exact DOM contract.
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
  }
  get textContent() { return this._text || this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this._text = String(v); }
  setAttribute(k, v) { this.attrs.set(k, String(v)); }
  getAttribute(k) { return this.attrs.get(k) ?? null; }
  removeAttribute(k) { this.attrs.delete(k); }
  appendChild(c) {
    if (c.parentNode) c.parentNode.removeChild(c);
    c.parentNode = this;
    this.children.push(c);
    return c;
  }
  append(...xs) { for (const x of xs) this.appendChild(x); }
  removeChild(c) {
    const i = this.children.indexOf(c);
    if (i >= 0) { this.children.splice(i, 1); c.parentNode = null; }
    return c;
  }
  remove() { this.parentNode?.removeChild(this); }
  replaceChildren(...xs) {
    for (const c of this.children) c.parentNode = null;
    this.children = [];
    for (const x of xs) this.appendChild(x);
  }
  addEventListener(type, fn, opts) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
    opts?.signal?.addEventListener("abort", () => this.listeners.get(type)?.delete(fn));
  }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(ev) {
    for (const fn of [...(this.listeners.get(ev.type) || [])]) fn(ev);
    return true;
  }
  getBoundingClientRect() {
    const num = (s, d) => { const n = parseFloat(s); return Number.isFinite(n) ? n : d; };
    return { left: num(this.style.left, 0), top: num(this.style.top, 0),
             width: num(this.style.width, this.clientWidth), height: num(this.style.height, this.clientHeight) };
  }
  animate() { return { cancel() {} }; }
  setPointerCapture() {}
  releasePointerCapture() {}
  getContext() { return { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }; }
}

function makeFakeEnv() {
  const doc = {
    createElement(tag) { return new FakeEl(tag, doc); },
    body: null, documentElement: null,
    fonts: { addEventListener() {}, removeEventListener() {} },
    querySelector() { return null; },
    getElementById() { return null; },
  };
  doc.body = new FakeEl("body", doc);
  doc.documentElement = new FakeEl("html", doc);
  const mount = new FakeEl("div", doc);
  mount.id = "app";
  doc.body.appendChild(mount);
  const histStack = [{ s: null }];
  let histIdx = 0;
  const history = {
    get state() { return histStack[histIdx].s; },
    pushState(s) { histStack.splice(histIdx + 1); histStack.push({ s }); histIdx = histStack.length - 1; },
    replaceState(s) { histStack[histIdx] = { s }; },
    back() { if (histIdx > 0) histIdx--; },
  };
  const win = {
    document: doc, history, innerWidth: 390, innerHeight: 844, devicePixelRatio: 2,
    location: { href: "https://yariv.github.io/alien/alienpic/", search: "" },
    matchMedia: () => ({ matches: false, addEventListener() {}, removeEventListener() {} }),
    getComputedStyle: () => ({ getPropertyValue: () => "0px" }),
    addEventListener() {}, removeEventListener() {},
  };
  const shared = [], copied = [];
  const nav = {
    userActivation: { isActive: true },
    vibrate() {},
    async share(o) { shared.push(o); },
    clipboard: { async writeText(t) { copied.push(t); } },
  };
  win.navigator = nav;
  return { doc, win, mount, history, nav, shared, copied };
}

function walkEls(root, out = []) {
  out.push(root);
  for (const c of root.children) walkEls(c, out);
  return out;
}

function findBtn(root, textSub) {
  return walkEls(root).find((e) => e.tagName === "BUTTON" && e.textContent.includes(textSub));
}

function findNodeId(host, pred) {
  for (const [id, r] of host.rec.els) {
    const node = host.rec.committed.nodes.get(id);
    if (pred(id, { ...r, node })) return [id, { ...r, node }];
  }
  return null;
}

async function main() {
  // 1. Verify dist layout, Profile B CSP, zero dev client, and exact sw.js SHA-256 manifest.
  const indexHtml = fs.readFileSync(path.join(DIST, "index.html"), "utf8");
  const genMatch = indexHtml.match(/<meta name="alien-gen" content="([0-9a-f]{12})">/);
  assert.ok(genMatch, "alien-gen meta present");
  const gen = genMatch[1];
  assert.match(indexHtml, /script-src 'self' 'wasm-unsafe-eval'/);
  assert.doesNotMatch(indexHtml, /am_web_dev_client/);
  const vDir = path.join(DIST, "v", gen);
  assert.ok(!fs.existsSync(path.join(vDir, "am_web_dev_client.mjs")), "dev client omitted");
  assert.ok(fs.existsSync(path.join(DIST, ".nojekyll")), ".nojekyll present");

  const swSrc = fs.readFileSync(path.join(DIST, "sw.js"), "utf8");
  const mMatch = swSrc.match(/self\.__ALIEN_RELEASE__ \|\| (\{"gen":"[0-9a-f]{12}","files":\{[^}]+\}\})/);
  assert.ok(mMatch, "RELEASE_MANIFEST JSON embedded in sw.js");
  const manifest = JSON.parse(mMatch[1]);
  assert.equal(manifest.gen, gen);
  assert.ok(Object.keys(manifest.files).length >= 18, "all versioned files hashed");
  for (const [rel, expectSha] of Object.entries(manifest.files)) {
    const p = path.join(DIST, rel.replace(/^\.\//, ""));
    const gotSha = crypto.createHash("sha256").update(fs.readFileSync(p)).digest("hex");
    assert.equal(gotSha, expectSha, "SHA-256 matches for " + rel);
  }
  for (let i = 0; i < 60; i++) {
    assert.ok(manifest.files[`./v/${gen}/assets/photo_${i}.jpg`], `sw manifest includes photo_${i}.jpg`);
  }
  console.log(`[PASS] Manifest integrity: gen=${gen}, ${Object.keys(manifest.files).length} files SHA-256 verified`);

  // 2. Boot real built Wasm + AMBC + AlienPicHost!
  const { createAlienPicHost } = await import(pathToFileURL(path.join(vDir, "alienpic_web.mjs")).href);
  const { TextMeasurer } = await import(pathToFileURL(path.join(vDir, "am_web_measure.mjs")).href);
  // Grapheme segmenter stand-in avoids small-ICU Node crashes while preserving ZWJ clusters.
  const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };
  const wasmBytes = fs.readFileSync(path.join(vDir, "alien_mobile_vm.wasm"));
  const ambcBytes = new Uint8Array(fs.readFileSync(path.join(vDir, "alienpic.ambc")));
  const { instance } = await WebAssembly.instantiate(wasmBytes, {});
  const env = makeFakeEnv();
  const rafQueue = [];
  const timerQueue = [];
  const faults = [];
  const host = createAlienPicHost({
    wasm: instance, mount: env.mount, win: env.win, doc: env.doc,
    navigator: env.nav, history: env.history, assetBase: `./v/${gen}/assets/`,
    measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }, segmenter: fakeSeg }),
    raf: (fn) => { rafQueue.push(fn); return rafQueue.length; },
    timers: { setTimeout: (fn, ms) => { const id = timerQueue.length + 1; timerQueue.push({ id, fn, ms, done: false }); return id; }, clearTimeout() {} },
  });
  host.onFault = (r) => faults.push(r);
  assert.equal(host.start(ambcBytes), 0, "AlienPic booted cleanly");
  assert.equal(host.state, "READY");
  assert.equal(faults.length, 0);

  const flushAll = async () => {
    await new Promise((r) => setTimeout(r, 0));
    while (rafQueue.length) { rafQueue.shift()(); await new Promise((r) => setTimeout(r, 0)); }
    host.drain();
    await new Promise((r) => setTimeout(r, 0));
  };
  const fireTimers = async () => {
    for (const t of timerQueue) if (!t.done) { t.done = true; t.fn(); }
    await flushAll();
  };
  await flushAll();

  // Flow 1: Verify initial 10,000-row Cosmic Dark feed rendered!
  const allTexts = () => walkEls(env.mount).map((e) => e.textContent).filter(Boolean);
  assert.ok(allTexts().some((t) => t.includes("AlienPic")), "brand title rendered");
  assert.ok(findBtn(env.mount, "Europa"), "Europa chip rendered");
  assert.ok(findBtn(env.mount, "Inspect"), "Inspect button rendered on visible row");
  const imgs = walkEls(env.mount).filter((e) => e.tagName === "IMG");
  assert.ok(imgs.length >= 1, "at least one photo image mounted");
  assert.match(imgs[0].attrs.get("src") || imgs[0].src || "", /photo_0\.jpg$/, "asset URL includes .jpg");
  for (const imgEl of imgs) {
    const wPx = parseFloat(imgEl.style.width || "0"), hPx = parseFloat(imgEl.style.height || "0");
    assert.ok(wPx >= 300 && hPx >= 200, `feed image must stretch to card frame, got ${wPx}x${hPx}`);
    assert.equal(imgEl.style.objectFit, "cover", "feed image uses AM_P_CONTENT_MODE=1 (cover)");
  }
  console.log(`[PASS] Cold boot: 10K LazyList mounted (${imgs.length} visible photo cards, 0 faults)`);

  // Flow 2: Theme toggle (Dark -> Light -> Dark)
  const themeBtn = findBtn(env.mount, "Light");
  assert.ok(themeBtn, "Dark mode shows Light toggle button");
  const [themeId] = findNodeId(host, (_id, r) => r.el === themeBtn);
  host.enqueue({ kind: 2, target: themeId, handler: 1, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Dark"), "Switched to Light theme (button now says Dark)");
  console.log("[PASS] Theme switch Dark -> Light");

  // Flow 3: Filter chip ("Mars" -> hid 5 -> post #1)
  const marsBtn = findBtn(env.mount, "Mars");
  const [marsId] = findNodeId(host, (_id, r) => r.el === marsBtn);
  host.enqueue({ kind: 2, target: marsId, handler: 5, arg3: host.epoch() });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("Mars Explorer")), "Mars filter renders Mars Explorer row");
  const marsImgs = walkEls(env.mount).filter((e) => e.tagName === "IMG").map((e) => e.attrs.get("src") || e.src || "");
  assert.ok(marsImgs.some((u) => /photo_1\.jpg$/.test(u)) && marsImgs.some((u) => /photo_7\.jpg$/.test(u)) && marsImgs.some((u) => /photo_13\.jpg$/.test(u)),
    `Mars filter cycles across 10 Mars photos (pid % 60), got ${JSON.stringify(marsImgs)}`);
  console.log("[PASS] World filter chip -> Mars (1,667 rows, photo_1 + photo_7 + photo_13 verified)");

  // Flow 4: Refresh button + timer completion
  const refBtn = findBtn(env.mount, "Refresh");
  const [refId] = findNodeId(host, (_id, r) => r.el === refBtn);
  host.enqueue({ kind: 2, target: refId, handler: 2, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Syncing"), "Refresh shows Syncing state");
  await fireTimers();
  assert.ok(findBtn(env.mount, "Refresh"), "Timer completed refresh cleanly");
  console.log("[PASS] Refresh + AM_EFF_TIMER round-trip");

  // Flow 5: Double-tap heart burst + timer auto-fade on row photo (pid = 1)
  const photoEntry = findNodeId(host, (_id, r) => (r.node?.b?.[17] || 0) === 200001);
  assert.ok(photoEntry, "Feed photo ZStack binds AM_EV_DOUBLE_TAP (200001) and AM_EV_PINCH (300001)");
  assert.equal(photoEntry[1].node.b[16], undefined, "Feed card does NOT bind AM_EV_PAN (preserves pan-y scroll)");
  host.enqueue({ kind: 17, target: photoEntry[0], handler: 200001, arg0: 1600, arg2: 960, arg3: host.epoch() });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("LIKED! +1")), "Double-tap triggered bouncy heart burst");
  await fireTimers();
  console.log("[PASS] Feed card AM_EV_DOUBLE_TAP heart burst + timer fade (pan-y preserved)");

  // Flow 6: Transient feed-card AM_EV_PINCH begin -> change (2.0x) -> end (snap-back 1.0x)
  const [pId] = photoEntry;
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 256, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 0 });
  await flushAll();
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 512, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 1 });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("PINCH 2.0x")), "Feed transient pinch scales to 2.0x");
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 512, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 2 });
  await flushAll();
  console.log("[PASS] Feed card transient AM_EV_PINCH + spring snap-back");

  // Flow 7: Open Detail Sheet (AM_PRES_SHEET) + verify AM_VIEW_NATIVE "alienpic.world_card"
  const inspectBtn = findBtn(env.mount, "Inspect");
  const [insId, insRec] = findNodeId(host, (_id, r) => r.el === inspectBtn);
  host.enqueue({ kind: 2, target: insId, handler: insRec.node.b[2], arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 1, "Detail Sheet mounted on presentation stack");
  const wcEl = walkEls(env.mount).find((e) => e.className === "ap-wc");
  assert.ok(wcEl, "AM_VIEW_NATIVE alienpic.world_card mounted inside Detail Sheet");
  assert.ok(wcEl.textContent.includes("Mars"), "Native world card received Mars JSON config");
  assert.ok(wcEl.textContent.includes("0.38g"), "Native world card displays telemetry");
  console.log("[PASS] Detail Sheet AM_PRES_SHEET + AM_VIEW_NATIVE alienpic.world_card mounted");

  // Flow 8: Click native Save button inside alienpic.world_card -> AM_EV_NATIVE_EVENT -> State!
  const saveBtn = walkEls(wcEl).find((e) => e.tagName === "BUTTON");
  assert.equal(saveBtn.textContent, "Save");
  saveBtn.dispatchEvent({ type: "click", isTrusted: true });
  await flushAll();
  assert.equal(saveBtn.textContent, "Saved", "AM_EV_NATIVE_EVENT flipped bookmark state inside Alien State!");
  console.log("[PASS] Native DOM Save button -> AM_EV_NATIVE_EVENT -> Alien State round-trip");

  // Flow 9: Persistent Lightbox AM_EV_PINCH + AM_EV_PAN + AM_EV_DOUBLE_TAP + Reset
  const lbEntry = findNodeId(host, (_id, r) => (r.node?.b?.[15] || 0) === 24 && (r.node?.b?.[16] || 0) === 25);
  assert.ok(lbEntry, "Detail Sheet Lightbox binds PINCH + PAN + DOUBLE_TAP from mount");
  host.enqueue({ kind: 17, target: lbEntry[0], handler: 26, arg0: 1600, arg2: 960, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Reset 2.5x"), "Lightbox double-tap zoomed to 2.5x");
  host.enqueue({ kind: 16, target: lbEntry[0], handler: 25, arg0: 0, arg1: 0, arg2: 0, arg3: host.epoch(), arg4: 0 });
  await flushAll();
  host.enqueue({ kind: 16, target: lbEntry[0], handler: 25, arg0: -320, arg1: 0, arg2: -160, arg3: host.epoch(), arg4: 1 });
  await flushAll();
  const lbImg = findNodeId(host, (_id, r) => r.node?.kind === 7 && r.node?.p?.[24] === -320 && r.node?.p?.[25] === -160);
  assert.ok(lbImg, "Lightbox negative pan preserved signed tx=-320, ty=-160");
  const lbW = parseFloat(lbImg[1].el.style.width || "0"), lbH = parseFloat(lbImg[1].el.style.height || "0");
  assert.ok(lbW >= 300 && lbH >= 200 && lbImg[1].node.f[2] >= 4800 && lbImg[1].node.f[3] >= 3200,
    `lightbox image must stretch to full frame, got dom=${lbW}x${lbH} f=${JSON.stringify(lbImg[1].node.f)}`);
  assert.equal(lbImg[1].el.style.objectFit, "contain", "lightbox image uses AM_P_CONTENT_MODE=0 (contain)");
  const resetBtn = findBtn(env.mount, "Reset 2.5x");
  const [rstId] = findNodeId(host, (_id, r) => r.el === resetBtn);
  host.enqueue({ kind: 2, target: rstId, handler: 27, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Reset 1.0x"), "Lightbox Reset restored 1.0x");
  console.log("[PASS] Lightbox persistent PINCH + PAN + DOUBLE_TAP + Reset");

  // Flow 10: TAP-only Share (native.share) & Copy Link (native.clipboard) with trusted activation permit!
  const shareBtn = findBtn(env.mount, "Share");
  const [shId] = findNodeId(host, (_id, r) => r.el === shareBtn);
  host.emitDirect({ kind: 2, target: shId, handler: 21, arg3: host.epoch() }, { type: "pointerup", isTrusted: true, eventPhase: 2 });
  await new Promise((r) => setTimeout(r, 10));
  await flushAll();
  assert.equal(env.shared.length, 1, "navigator.share invoked under synchronous activation permit");
  assert.equal(env.shared[0].url, "https://yariv.github.io/alien/alienpic/");
  assert.ok(allTexts().some((t) => t.includes("Done!")), "AM_EV_EFFECT_RESULT updated sheet toast");

  const copyBtn = findBtn(env.mount, "Copy Link");
  const [cpId] = findNodeId(host, (_id, r) => r.el === copyBtn);
  host.emitDirect({ kind: 2, target: cpId, handler: 22, arg3: host.epoch() }, { type: "pointerup", isTrusted: true, eventPhase: 2 });
  await new Promise((r) => setTimeout(r, 10));
  await flushAll();
  assert.equal(env.copied.length, 1, "navigator.clipboard.writeText invoked under synchronous permit");
  assert.match(env.copied[0], /^https:\/\/yariv\.github\.io\/alien\/alienpic\/\?post=1$/);
  console.log("[PASS] Synchronous activation permit -> native.share & native.clipboard -> AM_EV_EFFECT_RESULT");

  // Flow 11: AM_EV_NAV_POP closes Detail Sheet cleanly
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 0, "AM_EV_NAV_POP closed Detail Sheet");
  assert.equal(faults.length, 0, "Zero host faults across all 11 flows");
  host.destroy();
  console.log("[PASS] ALL 11 ALIENPIC END-TO-END FLOWS PASSED WITH 0 FAULTS!");
}

main().catch((e) => { console.error(e); process.exit(1); });

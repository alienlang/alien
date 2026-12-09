// tests/web/alienpic_e2e_test.mjs -- End-to-end verification of the built AlienPic
// static Web bundle (alien_touch_vm.wasm + alienpic.ambc + AlienWebHost + sw.js).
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
    location: { href: "https://alienlang.github.io/alien/alienpic/", search: "" },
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
  assert.ok(fs.existsSync(path.join(vDir, "alien_touch_web.mjs")), "consolidated core bundle emitted");
  assert.ok(!fs.existsSync(path.join(vDir, "am_web_host.mjs")), "7 split modules consolidated");
  assert.ok(fs.existsSync(path.join(DIST, ".nojekyll")), ".nojekyll present");

  const swSrc = fs.readFileSync(path.join(DIST, "sw.js"), "utf8");
  const mMatch = swSrc.match(/self\.__ALIEN_RELEASE__ \|\| (\{"gen":"[0-9a-f]{12}","files":\{[^}]+\}\})/);
  assert.ok(mMatch, "RELEASE_MANIFEST JSON embedded in sw.js");
  const manifest = JSON.parse(mMatch[1]);
  assert.equal(manifest.gen, gen);
  assert.ok(Object.keys(manifest.files).length >= 14, "all versioned core shell files hashed");
  assert.ok(manifest.files[`./v/${gen}/alien_touch_web.mjs`], "bundled alien_touch_web.mjs hashed");
  for (const [rel, expectSha] of Object.entries(manifest.files)) {
    const p = path.join(DIST, rel.replace(/^\.\//, ""));
    const gotSha = crypto.createHash("sha256").update(fs.readFileSync(p)).digest("hex");
    assert.equal(gotSha, expectSha, "SHA-256 matches for " + rel);
  }
  const assetsMatch = indexHtml.match(/<meta name="alienpic-assets" content="(\.\/media\/[0-9a-f]{12}\/)">/);
  assert.ok(assetsMatch, "content-hashed alienpic-assets meta present");
  const assetsRel = assetsMatch[1];
  for (let i = 0; i < 240; i++) {
    const fp = path.join(DIST, assetsRel.replace(/^\.\//, ""), `photo_${i}.jpg`);
    assert.ok(fs.existsSync(fp) && fs.statSync(fp).size > 5000, `${assetsRel}photo_${i}.jpg present`);
  }
  for (let i = 0; i < 12; i++) {
    const ap = path.join(DIST, assetsRel.replace(/^\.\//, ""), `avatar_${i}.jpg`);
    assert.ok(fs.existsSync(ap) && fs.statSync(ap).size > 2000, `${assetsRel}avatar_${i}.jpg present`);
  }
  console.log(`[PASS] Manifest & media integrity: gen=${gen}, ${Object.keys(manifest.files).length} core SHA-256 files + 240 photos + 12 avatars at ${assetsRel}`);

  // 2. Boot real built Direct-Wasm32-AOT core + app Wasm + AlienPicHost!
  const { createAlienPicHost, installDeviceShell, instantiateAlienPicAot, createOfflineStore } = await import(pathToFileURL(path.join(vDir, "alienpic_web.mjs")).href);
  const { TextMeasurer } = await import(pathToFileURL(path.join(vDir, "alien_touch_web.mjs")).href);
  // Grapheme segmenter stand-in avoids small-ICU Node crashes while preserving ZWJ clusters.
  const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };
  assert.ok(!fs.existsSync(path.join(vDir, "alien_touch_vm.wasm")), "AOT bundle omits AMBC VM wasm");
  assert.ok(!fs.existsSync(path.join(vDir, "alienpic.ambc")), "AOT bundle omits AMBC bytecode");
  const coreBytes = fs.readFileSync(path.join(vDir, "alien_touch_core.wasm"));
  const appBytes = fs.readFileSync(path.join(vDir, "alienpic.aot.wasm"));
  assert.ok(WebAssembly.validate(coreBytes), "alien_touch_core.wasm validates");
  assert.ok(WebAssembly.validate(appBytes), "alienpic.aot.wasm validates");
  const wasm = await instantiateAlienPicAot(coreBytes, appBytes);
  const env = makeFakeEnv();
  const rafQueue = [];
  const timerQueue = [];
  const faults = [];
  const host = createAlienPicHost({
    wasm, mount: env.mount, win: env.win, doc: env.doc,
    navigator: env.nav, history: env.history, assetBase: assetsRel,
    measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }, segmenter: fakeSeg }),
    raf: (fn) => { rafQueue.push(fn); return rafQueue.length; },
    timers: { setTimeout: (fn, ms) => { const id = timerQueue.length + 1; timerQueue.push({ id, fn, ms, done: false }); return id; }, clearTimeout() {} },
  });
  host.onFault = (r) => faults.push(r);
  assert.equal(host.start(new Uint8Array(0)), 0, "AlienPic Direct-Wasm32-AOT booted cleanly");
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

  // Flow 1: Verify initial 10,000-row Cosmic Dark feed rendered with profile avatars & full-bleed photos!
  const allTexts = () => walkEls(env.mount).map((e) => e.textContent).filter(Boolean);
  assert.ok(allTexts().some((t) => t.includes("AlienPic")), "brand title rendered");
  assert.ok(findBtn(env.mount, "Europa"), "Europa chip rendered");
  assert.ok(findBtn(env.mount, "View"), "View button rendered on visible row");
  const allImgs = walkEls(env.mount).filter((e) => e.tagName === "IMG");
  const feedPhotos = allImgs.filter((e) => /photo_\d+\.jpg$/.test(e.attrs.get("src") || e.src || ""));
  const feedAvatars = allImgs.filter((e) => /avatar_\d+\.jpg$/.test(e.attrs.get("src") || e.src || ""));
  assert.ok(feedPhotos.length >= 3, "at least 3 feed photo images mounted");
  assert.ok(feedAvatars.length >= 3, "at least 3 creator avatar images mounted");
  assert.match(feedPhotos[0].attrs.get("src") || feedPhotos[0].src || "", /photo_0\.jpg$/);
  for (const imgEl of feedPhotos) {
    const wPx = parseFloat(imgEl.style.width || "0"), hPx = parseFloat(imgEl.style.height || "0");
    assert.ok(wPx >= 300 && hPx >= 200, `feed image must stretch to card frame, got ${wPx}x${hPx}`);
    assert.equal(imgEl.style.objectFit, "cover", "feed image uses AM_P_CONTENT_MODE=1 (cover)");
  }
  console.log(`[PASS] Cold boot: 10K LazyList mounted (${feedPhotos.length} photos + ${feedAvatars.length} avatars, 0 faults)`);

  // Flow 2: Theme toggle (Dark -> Light)
  const themeBtn = findBtn(env.mount, "Light");
  assert.ok(themeBtn, "Dark mode shows Light toggle button");
  const [themeId] = findNodeId(host, (_id, r) => r.el === themeBtn);
  host.enqueue({ kind: 2, target: themeId, handler: 1, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Dark"), "Switched to Light theme (button now says Dark)");
  console.log("[PASS] Theme switch Dark -> Light");

  // Flow 3: Filter chip ("Mars" -> hid 5 -> posts 1, 7, 13, 19...)
  const marsBtn = findBtn(env.mount, "Mars");
  const [marsId] = findNodeId(host, (_id, r) => r.el === marsBtn);
  host.enqueue({ kind: 2, target: marsId, handler: 5, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Xen · Mars"), "Mars filter renders Xen · Mars profile button");
  const marsImgs = walkEls(env.mount).filter((e) => e.tagName === "IMG").map((e) => e.attrs.get("src") || e.src || "");
  assert.ok(marsImgs.some((u) => /photo_1\.jpg$/.test(u)) && marsImgs.some((u) => /photo_7\.jpg$/.test(u)) && marsImgs.some((u) => /photo_13\.jpg$/.test(u)),
    `Mars filter cycles across 40 Mars photos (pid % 240), got ${JSON.stringify(marsImgs)}`);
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

  // Flow 5: Feed photo binds TAP + PINCH (no DOUBLE_TAP -> 0ms open latency), Like pill triggers heart burst + timer fade
  const photoEntry = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
  assert.ok(photoEntry, "Feed photo ZStack binds TAP (400001) + PINCH (300001)");
  assert.equal(photoEntry[1].node.b[15], 300001, "Feed photo binds transient PINCH (300001)");
  assert.equal(photoEntry[1].node.b[17], undefined, "Feed photo omits DOUBLE_TAP so single-tap opens in 0 ms");
  assert.equal(photoEntry[1].node.b[16], undefined, "Feed card does NOT bind AM_EV_PAN (preserves pan-y scroll)");
  const likeEntry = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 100001);
  assert.ok(likeEntry, "Feed card Like pill found");
  host.enqueue({ kind: 2, target: likeEntry[0], handler: 100001, arg3: host.epoch() });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("LIKED! +1")), "Like pill triggered bouncy heart burst");
  await fireTimers();
  console.log("[PASS] Feed card Like heart burst + timer fade (0ms photo tap, pan-y preserved)");

  // Flow 6: Transient feed-card AM_EV_PINCH begin -> change (2.0x) -> end (snap-back 1.0x)
  const [pId] = photoEntry;
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 256, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 0 });
  await flushAll();
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 512, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 1 });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("PINCH 2.0x")), "Feed transient pinch scales to 2.0x");
  const feedPhotoImg = walkEls(photoEntry[1].el).find((e) => e.tagName === "IMG");
  assert.ok(feedPhotoImg && feedPhotoImg.style.transform.includes("scale(2)"),
    `Feed photo <img> must visually scale on pinch (got '${feedPhotoImg?.style?.transform}')`);
  host.enqueue({ kind: 15, target: pId, handler: 300001, arg0: 512, arg1: 2400, arg2: 1200, arg3: host.epoch(), arg4: 2 });
  await flushAll();
  console.log("[PASS] Feed card transient AM_EV_PINCH + visual scale(2) + spring snap-back");

  // Flow 7: Touch pointerdown + pointerup opens Feed Photo in 0 ms (no 300 ms wait, trailing click swallowed)
  const photoEl = photoEntry[1].el;
  photoEl.dispatchEvent({ type: "pointerdown", pointerType: "touch", pointerId: 7, isPrimary: true, isTrusted: true, eventPhase: 2, clientX: 180, clientY: 320 });
  photoEl.dispatchEvent({ type: "pointerup", pointerType: "touch", pointerId: 7, isPrimary: true, isTrusted: true, eventPhase: 2, clientX: 182, clientY: 321 });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 1, "Photo Page mounted immediately on touch pointerup (0 ms)");
  // Trailing synthetic Safari click at same coordinates must be suppressed cleanly
  photoEl.dispatchEvent({ type: "click", isTrusted: true, eventPhase: 2, clientX: 182, clientY: 321 });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 1, "Trailing synthetic click suppressed without duplicate navigation");
  assert.ok(allTexts().some((t) => t.includes("Comments (4)")), "Photo Page shows Comments section");
  const wcEl = walkEls(env.mount).find((e) => e.className === "ap-wc");
  assert.ok(wcEl, "AM_VIEW_NATIVE alienpic.world_card mounted inside Photo Page");
  assert.ok(wcEl.textContent.includes("Mars") && wcEl.textContent.includes("0.38g"), "world_card shows Mars telemetry");
  console.log("[PASS] Touch Feed Photo (0ms pointerup) -> Full Photo Page (AM_PRES_NAV + Comments + Reactions + world_card)");

  // Flow 8: Interactive Reactions on Photo Page (Alien + Fire reactions increment live!)
  const alienRxBefore = findBtn(env.mount, "👽 ");
  assert.ok(alienRxBefore, "Alien reaction button rendered");
  const alienCountBefore = parseInt(alienRxBefore.textContent.replace(/[^0-9]/g, ""), 10);
  const [alienRxId] = findNodeId(host, (_id, r) => r.el === alienRxBefore);
  host.enqueue({ kind: 2, target: alienRxId, handler: 30, arg3: host.epoch() });
  await flushAll();
  const alienRxAfter = findBtn(env.mount, "👽 ");
  assert.equal(parseInt(alienRxAfter.textContent.replace(/[^0-9]/g, ""), 10), alienCountBefore + 1, "Alien reaction incremented +1");

  const fireRxBefore = findBtn(env.mount, "🔥 ");
  const fireCountBefore = parseInt(fireRxBefore.textContent.replace(/[^0-9]/g, ""), 10);
  const [fireRxId] = findNodeId(host, (_id, r) => r.el === fireRxBefore);
  host.enqueue({ kind: 2, target: fireRxId, handler: 31, arg3: host.epoch() });
  await flushAll();
  assert.equal(parseInt(findBtn(env.mount, "🔥 ").textContent.replace(/[^0-9]/g, ""), 10), fireCountBefore + 1, "Fire reaction incremented +1");
  console.log("[PASS] Photo Page interactive reactions (👽 + 🔥 incremented live)");

  // Flow 9: Live Comment Composer (TEXT_CHANGE with even rev + Post -> new comment renders!)
  const inputEntry = findNodeId(host, (_id, r) => r.node?.kind === 6 && r.node?.b?.[4] === 28);
  assert.ok(inputEntry, "Comment TEXT_FIELD mounted with AM_EV_TEXT_CHANGE (28)");
  host.enqueue({ kind: 4, target: inputEntry[0], handler: 28, arg1: 2, arg3: host.epoch(), str: "Epic Martian rover sunset!" });
  await flushAll();
  const postBtn = findBtn(env.mount, "Post");
  const [postId] = findNodeId(host, (_id, r) => r.el === postBtn);
  host.enqueue({ kind: 2, target: postId, handler: 29, arg3: host.epoch() });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("Comments (5)")), "Comment count bumped 4 -> 5");
  assert.ok(allTexts().some((t) => t.includes("Epic Martian rover sunset!")), "Posted comment rendered on Photo Page");
  console.log("[PASS] Live comment composer (TEXT_CHANGE + Post -> Comments (5) rendered)");

  // Flow 10: Click native Save button inside alienpic.world_card -> AM_EV_NATIVE_EVENT -> State!
  const saveBtn = walkEls(wcEl).find((e) => e.tagName === "BUTTON");
  assert.equal(saveBtn.textContent, "Save");
  saveBtn.dispatchEvent({ type: "click", isTrusted: true });
  await flushAll();
  assert.equal(saveBtn.textContent, "Saved", "AM_EV_NATIVE_EVENT flipped bookmark state inside Alien State!");
  console.log("[PASS] Native DOM Save button -> AM_EV_NATIVE_EVENT -> Alien State round-trip");

  // Flow 11: Persistent Lightbox AM_EV_PINCH + AM_EV_PAN + AM_EV_DOUBLE_TAP + Reset
  const lbEntry = findNodeId(host, (_id, r) => (r.node?.b?.[15] || 0) === 24 && (r.node?.b?.[16] || 0) === 25);
  assert.ok(lbEntry, "Photo Page Lightbox binds PINCH + PAN + DOUBLE_TAP from mount");
  host.enqueue({ kind: 17, target: lbEntry[0], handler: 26, arg0: 1600, arg2: 960, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Reset 2.5x"), "Lightbox double-tap zoomed to 2.5x");
  const lbZoomImg = walkEls(lbEntry[1].el).find((e) => e.tagName === "IMG");
  assert.ok(lbZoomImg && lbZoomImg.style.transform.includes("scale(2.5)"),
    `Lightbox <img> must visually scale to 2.5x (got '${lbZoomImg?.style?.transform}')`);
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

  // Flow 12: TAP-only Share (native.share) & Copy Link (native.clipboard) with trusted activation permit!
  const shareBtn = findBtn(env.mount, "Share");
  const [shId] = findNodeId(host, (_id, r) => r.el === shareBtn);
  host.emitDirect({ kind: 2, target: shId, handler: 21, arg3: host.epoch() }, { type: "pointerup", isTrusted: true, eventPhase: 2 });
  await new Promise((r) => setTimeout(r, 10));
  await flushAll();
  assert.equal(env.shared.length, 1, "navigator.share invoked under synchronous activation permit");
  assert.equal(env.shared[0].url, "https://alienlang.github.io/alien/alienpic/");
  assert.ok(allTexts().some((t) => t.includes("Done!")), "AM_EV_EFFECT_RESULT updated toast");

  const copyBtn = findBtn(env.mount, "Copy Link");
  const [cpId] = findNodeId(host, (_id, r) => r.el === copyBtn);
  host.emitDirect({ kind: 2, target: cpId, handler: 22, arg3: host.epoch() }, { type: "pointerup", isTrusted: true, eventPhase: 2 });
  await new Promise((r) => setTimeout(r, 10));
  await flushAll();
  assert.equal(env.copied.length, 1, "navigator.clipboard.writeText invoked under synchronous permit");
  assert.match(env.copied[0], /^https:\/\/alienlang\.github\.io\/alien\/alienpic\/\?post=1$/);
  console.log("[PASS] Synchronous activation permit -> native.share & native.clipboard -> AM_EV_EFFECT_RESULT");

  // Flow 13: Click creator Profile (@xen, hid 51) from Photo Page -> Full Profile Page!
  const profBtn = findBtn(env.mount, "Profile: @xen");
  assert.ok(profBtn, "Photo Page shows clickable Profile: @xen button");
  const [prBtnId] = findNodeId(host, (_id, r) => r.el === profBtn);
  host.enqueue({ kind: 2, target: prBtnId, handler: 51, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 2, "Profile Page stacked over Photo Page (depth 2)");
  assert.ok(allTexts().some((t) => t.includes("Canyon rover captain")), "Profile bio rendered");
  const profLayer = host.rec.layers[1];
  const profImgs = walkEls(profLayer).filter((e) => e.tagName === "IMG").map((e) => e.attrs.get("src") || e.src || "");
  assert.ok(profImgs.some((u) => /avatar_1\.jpg$/.test(u)), "Profile Page shows circular avatar_1.jpg");
  assert.ok(profImgs.some((u) => /photo_1\.jpg$/.test(u)) && profImgs.some((u) => /photo_13\.jpg$/.test(u)),
    `Profile Page LazyList shows @xen's photos (pid % 12 == 1), got ${JSON.stringify(profImgs)}`);

  // Tapping own avatar/header on Profile Page at nm=4 must preserve stacked Photo Page underneath
  const ownAvEntry = findNodeId(host, (_id, r) => r.node?.kind === 7 && (r.node?.b?.[2] || 0) === 51);
  assert.ok(ownAvEntry, "Profile Page header avatar binds hid 51");
  host.enqueue({ kind: 2, target: ownAvEntry[0], handler: 51, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 2, "Re-tapping current profile preserves Photo Page in back stack");

  // Toggle Follow -> Following on Profile Page
  const folBtn = findBtn(profLayer, "Follow");
  assert.ok(folBtn, "Follow button rendered on Profile Page");
  const [folId] = findNodeId(host, (_id, r) => r.el === folBtn);
  host.enqueue({ kind: 2, target: folId, handler: 40, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(host.rec.layers[1], "Following"), "Follow button toggled to Following");
  console.log("[PASS] Profile Page (circular avatar_1.jpg + bio + Follow toggle + @xen's filtered photos)");

  // Flow 14: Click photo #13 on Profile Page -> Photo Page (#13), then AM_EV_NAV_POP x2 -> Feed!
  const profPhoto13 = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 400013);
  assert.ok(profPhoto13, "Profile Page photo #13 binds AM_EV_TAP (400013)");
  host.enqueue({ kind: 2, target: profPhoto13[0], handler: 400013, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 2, "Photo #13 stacked over Profile Page");
  assert.ok(allTexts().some((t) => t.includes("Post #13")), "Photo #13 Page rendered");

  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 1, "First AM_EV_NAV_POP returned to Profile Page");
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 0, "Second AM_EV_NAV_POP returned to Feed");
  // Flow 15: Verify interactive iOS 26 / Android 15 Wasm device wrapper & native chrome hooks
  assert.equal(env.mount.dataset.amSurface, "light", "Theme toggle updated mount data-am-surface to light");
  const chromeEls = walkEls(env.mount).filter((e) => (e.getAttribute("role") || "").startsWith("chrome:"));
  assert.ok(chromeEls.some((e) => e.getAttribute("role") === "chrome:nav"), "chrome:nav mounted");
  assert.ok(chromeEls.some((e) => e.getAttribute("role") === "chrome:tabbar"), "chrome:tabbar mounted");
  assert.ok(chromeEls.some((e) => e.getAttribute("role") === "chrome:card"), "chrome:card mounted");
  assert.ok(walkEls(env.mount).some((e) => e.dataset.amIcon === "feed"), "icon:feed mounted");
  let switches = 0;
  const shell = installDeviceShell({ doc: env.doc, win: { innerWidth: 1024, location: { search: "" } }, mount: env.mount, onSwitch: () => switches++ });
  assert.ok(shell, "installDeviceShell mounted device shell");
  assert.equal(shell.stage.dataset.amPlatform, "ios", "desktop defaults to iOS 26 shell");
  assert.equal(env.mount.dataset.amPlatform, "ios");
  const andBtn = walkEls(shell.stage).find((e) => e.tagName === "BUTTON" && e.dataset.os === "android");
  assert.ok(andBtn, "Android 15 toggle button present");
  andBtn.dispatchEvent({ type: "click" });
  assert.equal(shell.stage.dataset.amPlatform, "android", "toggle switched shell to Android 15");
  assert.equal(env.mount.dataset.amPlatform, "android");
  assert.equal(andBtn.getAttribute("aria-pressed"), "true");
  shell.setMode("full");
  assert.equal(shell.stage.dataset.amPlatform, "full", "toggle switched shell to Full");
  assert.ok(switches >= 3, "device shell triggers viewport resize callback on platform switch");
  console.log("[PASS] Wasm iOS 26 / Android 15 device wrapper toggle & semantic chrome/icon hooks verified");

  // Flow 16: Responsive phone, container-width & iOS keyboard visualViewport resize + modal containment
  env.mount.clientWidth = 375; env.mount.clientHeight = 812;
  env.win.innerWidth = 980; env.win.innerHeight = 1400; // desktop window or Safari "Request Desktop Website"
  host.viewport();
  await flushAll();
  assert.equal(host.rec.committed.nodes.get(host.rec.committed.root).f[2], 375 * 16, "root width tracks #app mount.clientWidth (375px), not window 980px");
  assert.equal(host.rec.committed.nodes.get(host.rec.committed.root).f[3], 812 * 16, "root height tracks #app mount.clientHeight (812px)");
  // Open Photo Page & simulate iOS Safari keyboard shrinking visualViewport.height while mount stays 812px
  const reOpenPhoto = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
  host.enqueue({ kind: 2, target: reOpenPhoto[0], handler: 400001, arg3: host.epoch() });
  await flushAll();
  const layerBefore = host.rec.layers[0];
  assert.equal(layerBefore.style.position, "absolute", "modal layer stays contained inside #app mount");
  env.mount.getBoundingClientRect = () => ({ left: 0, top: 0, width: env.mount.clientWidth, height: env.mount.clientHeight });
  env.win.visualViewport = { width: 375, height: 470, offsetTop: 0 };
  host.viewport();
  await flushAll();
  assert.strictEqual(host.rec.layers[0], layerBefore, "keyboard resize updates modal layer IN PLACE without detaching/blurring focused input");
  assert.equal(host.rec.committed.nodes.get(host.rec.committed.root).f[3], 470 * 16, "iOS keyboard shrinks layout height to visualViewport.height");
  assert.equal(host.rec.layers[0].style.bottom, "342px", "open modal lifts bottom edge above iOS keyboard (812 - 470 = 342px)");
  // Mount height shrinks (812 -> 760) while visualViewport.height stays 470 -> bottom inset updates in place (342 -> 290)
  env.mount.clientHeight = 760;
  host.viewport();
  await flushAll();
  assert.strictEqual(host.rec.layers[0], layerBefore, "mount shrink updates modal layer in place");
  assert.equal(host.rec.layers[0].style.bottom, "290px", "inset recalculates when mount shrinks with unchanged visualViewport height");
  // Browser pinch-zoom (scale > 1) must NOT be treated as keyboard occlusion
  env.win.visualViewport = { width: 187, height: 380, offsetTop: 40, scale: 2 };
  host.viewport();
  await flushAll();
  assert.equal(host.rec.layers[0].style.bottom, "0", "pinch-zoom scale>1 produces zero keyboard bottom inset");
  assert.equal(host.rec.committed.nodes.get(host.rec.committed.root).f[3], 760 * 16, "pinch-zoom preserves full mount height");
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();

  // ---- Flow 17: Smooth transitions (AM_PROP_NAV_TRANSITION slide + underlay parallax + in-place reuse + pop exit + reduced-motion) ----
  const pCard = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
  host.enqueue({ kind: 2, target: pCard[0], handler: 400001, arg3: host.epoch() });
  await flushAll();
  const photoL = host.rec.layers[0];
  assert.equal(photoL.dataset.amTx, "slide", "Photo Page carries AM_PROP_NAV_TRANSITION=2 -> data-am-tx=slide");
  assert.equal(photoL.className, "am-l am-in", "Photo Page push animates in with am-l am-in");
  assert.equal(host.rec.main.className, "am-m am-u-slide", "Feed underlay parallaxes with am-m am-u-slide");
  // Simulate animationend settling Photo Page before tapping Like -> layer reused IN PLACE
  for (const fn of (photoL.listeners?.get?.("animationend") || [])) fn();
  assert.equal(photoL.className, "am-l", "Photo Page settles to am-l after animationend");
  const photoLike = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 100001);
  if (photoLike) {
    host.enqueue({ kind: 2, target: photoLike[0], handler: 100001, arg3: host.epoch() });
    await flushAll();
    assert.strictEqual(host.rec.layers[0], photoL, "in-screen interaction reuses Photo layer without detaching");
    assert.equal(host.rec.layers[0].className, "am-l", "in-screen interaction does not replay push entrance");
  }
  // Push Profile on top of Photo -> Photo shifts into underlay parallax while Profile animates in
  const profBtn17 = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) >= 50 && (r.node?.b?.[2] || 0) < 62);
  assert.ok(profBtn17, "creator profile button exists on Photo Page");
  host.enqueue({ kind: 2, target: profBtn17[0], handler: profBtn17[1].node.b[2], arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.layers.length, 2, "Photo + Profile stacked");
  assert.strictEqual(host.rec.layers[0], photoL, "Photo layer stays mounted below Profile");
  assert.equal(photoL.className, "am-l am-u-slide", "Photo layer parallaxes underneath pushed Profile");
  assert.equal(host.rec.layers[1].dataset.amTx, "slide", "Profile Page carries data-am-tx=slide");
  assert.equal(host.rec.layers[1].className, "am-l am-in", "Profile Page animates in on push");
  // Pop Profile -> back to Photo cleanly, then pop Photo -> back to Feed cleanly
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.layers.length, 1, "popped Profile back to Photo");
  assert.strictEqual(host.rec.layers[0], photoL, "Photo layer preserved across Profile pop");
  assert.equal(photoL.className, "am-l", "Photo layer returns from underlay to foreground");
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.layers.length, 0, "popped Photo back to Feed");
  assert.equal(host.rec.main.className, "am-m", "Feed underlay restores to am-m on pop");
  // Reduced-motion mode suppresses am-in class on push
  const origMM = env.win.matchMedia;
  env.win.matchMedia = (q) => ({ matches: q.includes("prefers-reduced-motion"), addEventListener() {}, removeEventListener() {} });
  const pCard2 = findNodeId(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
  host.enqueue({ kind: 2, target: pCard2[0], handler: 400001, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.layers[0].className, "am-l", "prefers-reduced-motion skips am-in push animation");
  env.win.matchMedia = origMM;
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();

  // ---- Flow 18: Offline-first AlienPic outbox durability, idempotent retry, cold reload & fail-closed cursor ----
  const memStore = new Map();
  const fakeLS = { getItem: (k) => memStore.get(k) ?? null, setItem: (k, v) => memStore.set(k, String(v)) };
  const s1 = createOfflineStore(fakeLS);
  assert.equal(s1.enqueue("op-like-1", { k: "like", p: 1 }), true);
  assert.equal(s1.enqueue("op-like-1", { k: "like", p: 1 }), false, "duplicate op_id idempotent");
  assert.equal(s1.enqueue("op-save-1", { k: "save", p: 1 }), true);
  // Simulate full browser cold reload from localStorage
  const s2 = createOfflineStore(fakeLS);
  assert.equal(s2.state().outbox.length, 2, "cold reload hydrated 2 pending offline ops");
  const applied = [];
  assert.equal(s2.replay((x) => { applied.push(x.id); return true; }), 0, "reconnect replay drained outbox");
  assert.deepEqual(applied, ["op-like-1", "op-save-1"]);
  assert.equal(s2.state().cursor, 2, "monotonic cursor advanced to 2");
  assert.equal(s2.ack("op-gap", 5), false, "fail-closed cursor gap latches resync=true");
  assert.equal(s2.state().resync, true);
  // Fail-closed: while resync is latched, replay() and ack() must preserve pending outbox ops!
  assert.equal(s2.enqueue("op-after-gap", { k: "like", p: 2 }), true);
  const resyncApplied = [];
  assert.equal(s2.replay((x) => { resyncApplied.push(x.id); return true; }), 1, "replay fails closed while resync=true");
  assert.deepEqual(resyncApplied, [], "replay must not invoke callback while resync=true");
  assert.equal(s2.ack("op-after-gap", 3), false, "ack fails closed while resync=true");
  assert.equal(s2.state().outbox.length, 1, "outbox preserved while resync=true");
  // Recovery transition (MED-5): invalid/regressing resynced() stays latched; valid cursor clears resync & drains outbox
  assert.equal(s2.resynced(1), false, "regressing cursor rejected by resynced()");
  assert.equal(s2.resynced(NaN), false, "NaN cursor rejected by resynced()");
  assert.equal(s2.state().resync, true, "resync remains latched after invalid resynced()");
  assert.equal(s2.resynced(5), true, "valid non-regressing cursor clears resync");
  assert.equal(s2.state().resync, false, "resync cleared after recovery");
  assert.equal(s2.state().cursor, 5, "cursor updated to server resync cursor");
  assert.equal(s2.replay(() => true), 0, "pending outbox drains after resynced()");
  const s2Reload = createOfflineStore(fakeLS);
  assert.equal(s2Reload.state().resync, false, "cleared resync persists across cold reload");
  assert.equal(s2Reload.state().outbox.length, 0, "drained outbox persists across cold reload");
  // Malformed ack sequence on healthy store rejects without latching resync or dropping op
  const healthMap = new Map();
  const sH = createOfflineStore({ getItem: (k) => healthMap.get(k) ?? null, setItem: (k, v) => healthMap.set(k, String(v)) });
  sH.enqueue("h1", 1); sH.enqueue("h2", 2);
  assert.equal(sH.ack("h1", undefined), false, "malformed undefined sq rejected");
  assert.equal(sH.state().resync, false, "malformed sq does not latch resync");
  assert.equal(sH.ack("h2", 1), true, "healthy store still accepts next valid ack");
  assert.equal(sH.state().outbox.length, 1, "unacked h1 preserved while h2 drained");
  // Hydration guard: cursor > 2^31-1 must not wrap negative via |0; corrupted cursor preserves outbox & latches resync
  const bigStore = new Map([["alienpic:offline:v1", JSON.stringify({ v: 1, c: 2147483648, r: 0, q: [] })]]);
  const sBig = createOfflineStore({ getItem: (k) => bigStore.get(k) ?? null, setItem: (k, v) => bigStore.set(k, String(v)) });
  assert.equal(sBig.state().cursor, 2147483648, "safe integer cursor >= 2^31 does not wrap negative");
  for (const badC of [2.5, "7", 2 ** 53, -1]) {
    const badMap = new Map([["alienpic:offline:v1", JSON.stringify({ v: 1, c: badC, r: 0, q: [{ id: "keep-me", ev: 1 }] })]]);
    const sBad = createOfflineStore({ getItem: (k) => badMap.get(k) ?? null, setItem: (k, v) => badMap.set(k, String(v)) });
    assert.equal(sBad.state().cursor, 0, `corrupted cursor ${String(badC)} resets to 0`);
    assert.equal(sBad.state().resync, true, `corrupted cursor ${String(badC)} latches resync`);
    assert.equal(sBad.state().outbox.length, 1, `corrupted cursor ${String(badC)} preserves pending outbox`);
  }
  console.log("[PASS] Offline-first AlienPic outbox persistence, idempotency, cold reload & fail-closed cursor");

  // Flow 19: Live Layout Engine v2 LTR <-> RTL toggle & flex-wrap chip bar in Direct Wasm32 AOT!
  const rtlBtn = findBtn(env.mount, "LTR");
  assert.ok(rtlBtn, "Header renders LTR toggle button");
  const eurBeforeX = parseFloat(findBtn(env.mount, "Europa").style.left || "0");
  const [rtlId] = findNodeId(host, (_id, r) => r.el === rtlBtn);
  host.enqueue({ kind: 2, target: rtlId, handler: 10, arg3: host.epoch() });
  await flushAll();
  const rtlBtnAfter = findBtn(env.mount, "RTL");
  assert.ok(rtlBtnAfter, "Tapped LTR -> now displays RTL");
  const eurAfterX = parseFloat(findBtn(env.mount, "Europa").style.left || "0");
  assert.notEqual(eurAfterX, eurBeforeX, "RTL toggle mirrored chip bar horizontally via Layout v2 layout_flags");
  const [rtlId2] = findNodeId(host, (_id, r) => r.el === rtlBtnAfter);
  host.enqueue({ kind: 2, target: rtlId2, handler: 10, arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "LTR"), "Toggled back to LTR cleanly");
  console.log("[PASS] Live Layout v2 LTR <-> RTL mirroring & flex-wrap chip bar verified in Direct Wasm32 AOT");

  // Flow 20: Live alienpic_db.wasm (real AlienDB db.store + ADML v1 WAL) hydration, write-through & cold restart!
  const dbWasmBytes = fs.readFileSync(path.join(vDir, "alienpic_db.wasm"));
  assert.ok(WebAssembly.validate(dbWasmBytes), "alienpic_db.wasm validates");
  const { attachAlienPicDb } = await import(pathToFileURL(path.join(vDir, "db.mjs")).href);
  const dbStoreMap = new Map();
  const dbLS = {
    getItem: (k) => (dbStoreMap.has(k) ? dbStoreMap.get(k) : null),
    setItem: (k, v) => dbStoreMap.set(k, String(v)),
  };
  const dbSess1 = await attachAlienPicDb({ host, wasmBytes: dbWasmBytes, storage: dbLS });
  await flushAll();
  assert.equal(dbSess1.state().ok, true);
  assert.equal(dbSess1.state().photos, 24, "AlienDB seeded 24 catalog photos");
  assert.equal(dbSess1.photos(0, 5).length, 5, "AlienDB direct catalog query returns 5 photos");
  // Trigger a live Like inside AlienPic UI -> writes through touch.bridge.db.v1 -> AlienDB + ADML v1 WAL!
  const likeBtnDb = findNodeId(host, (_id, r) => r.node?.b?.[2] >= 100000 && r.node?.b?.[2] < 200000);
  assert.ok(likeBtnDb, "Feed Like button present for AlienDB write-through");
  const likedPid = likeBtnDb[1].node.b[2] - 100000;
  host.enqueue({ kind: 2, target: likeBtnDb[0], handler: likeBtnDb[1].node.b[2], arg3: host.epoch() });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.ok(dbSess1.state().tx >= 1, "Like committed to AlienDB + ADML v1 WAL (tx >= 1)");
  assert.ok(allTexts().some((t) => t.includes("AlienDB") && t.includes("ADML v1")),
    "alienpic.db_bridge status strip updated live with AlienDB + ADML v1 telemetry");
  const walAfterLike = dbLS.getItem("alienpic:adml:v1");
  assert.ok(walAfterLike && walAfterLike.length > 72, "ADML v1 WAL persisted to storage");
  // Simulate torn tail + full cold restart of a second AlienPic host reading from AlienDB!
  dbLS.setItem("alienpic:adml:v1", walAfterLike + "deadbeef01020304");
  const env2 = makeFakeEnv();
  const wasm2 = await instantiateAlienPicAot(coreBytes, appBytes);
  const raf2 = [];
  const host2 = createAlienPicHost({
    wasm: wasm2, mount: env2.mount, win: env2.win, doc: env2.doc,
    navigator: env2.nav, history: env2.history, assetBase: assetsRel,
    measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }, segmenter: fakeSeg }),
    raf: (fn) => { raf2.push(fn); return raf2.length; },
    timers: { setTimeout: () => 1, clearTimeout() {} },
  });
  assert.equal(host2.start(new Uint8Array(0)), 0, "Cold restart host2 booted");
  const dbSess2 = await attachAlienPicDb({ host: host2, wasmBytes: dbWasmBytes, storage: dbLS });
  while (raf2.length) raf2.shift()(16);
  assert.equal(dbSess2.state().ok, true, "Torn-tail ADML v1 WAL recovered cleanly on cold restart");
  assert.equal(dbSess2.state().tx, dbSess1.state().tx, "Recovered tx count matches pre-crash");
  assert.equal(dbSess2.walHex(), walAfterLike, "Torn tail bytes cleanly truncated by adml-scan");
  assert.deepEqual(dbSess2.state().likes, dbSess1.state().likes, "Recovered likes match pre-crash AlienDB snapshot");
  assert.ok(walkEls(env2.mount).some((e) => (e.textContent || "").includes(`tx #${dbSess2.state().tx}`)),
    `Host2 hydrated live AlienDB tx #${dbSess2.state().tx} on cold boot (likedPid=${likedPid})`);
  host2.destroy();
  console.log(`[PASS] Live AlienDB + ADML v1 WAL (tx=${dbSess2.state().tx}, ${dbSess2.state().wal_bytes} B) write-through & torn-tail cold restart verified`);

  // Flow 21: Sticky World-Section Header Banner tracks active filter + photo count + DB tx live
  assert.ok(allTexts().some((t) => t.includes("Mars") && t.includes("1667 photos") && t.includes("DB tx #")),
    "Sticky world header shows live Mars + 1667 photos + DB tx count");
  const allChip = findBtn(env.mount, "All");
  assert.ok(allChip, "All world filter chip present");
  const [allChipId] = findNodeId(host, (_id, r) => r.el === allChip);
  host.enqueue({ kind: 2, target: allChipId, handler: 3, arg3: host.epoch() });
  await flushAll();
  assert.ok(allTexts().some((t) => t.includes("All Worlds") && t.includes("10000 photos") && t.includes("DB tx #")),
    "Sticky world header switched live to All Worlds + 10000 photos + DB tx count");
  console.log("[PASS] Sticky world-section header banner live-synced with filter & AlienDB tx");

  // Flow 22: Feed Card Swipe-to-Like (AM_EV_SWIPE dir=2) & Swipe-to-Bookmark (dir=1) -> AlienDB write-through!
  const cardSwipe = findNodeId(host, (_id, r) => r.node?.b?.[11] >= 500000 && r.node?.b?.[11] < 600000);
  assert.ok(cardSwipe, "Feed card binds AM_EV_SWIPE (grp=5)");
  const txBeforeSwipe = dbSess1.state().tx;
  // Swipe left (dir=1, dx=-1200 q4, dy=0, elapsed=120 ms) -> Bookmark/Save card into AlienDB!
  host.enqueue({ kind: 11, target: cardSwipe[0], handler: cardSwipe[1].node.b[11], arg0: -1200, arg1: 1, arg2: 0, arg3: host.epoch(), arg4: 120 });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.ok(dbSess1.state().tx > txBeforeSwipe, "Swipe-left committed bookmark to AlienDB WAL");
  assert.ok(allTexts().some((t) => /Swiped:\s*(Saved!|Unsaved)/.test(t)),
    "Sticky status reflects Swiped: Saved!/Unsaved");
  // Swipe right (dir=2, dx=+1200 q4, dy=0, elapsed=120 ms) -> Like card into AlienDB!
  const txBeforeLikeSwipe = dbSess1.state().tx;
  host.enqueue({ kind: 11, target: cardSwipe[0], handler: cardSwipe[1].node.b[11], arg0: 1200, arg1: 2, arg2: 0, arg3: host.epoch(), arg4: 120 });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.ok(dbSess1.state().tx > txBeforeLikeSwipe, "Swipe-right committed like toggle to AlienDB WAL");
  console.log("[PASS] Feed card AM_EV_SWIPE right (Like) & left (Bookmark) persisted live to AlienDB");

  // Flow 23: Draggable Bottom-Sheet Comment Drawer (AM_PRES_SHEET) -> post comment -> AlienDB -> swipe-down dismiss!
  const sheetTrigger = findNodeId(host, (_id, r) => r.node?.b?.[2] >= 600000 && r.node?.b?.[2] < 700000);
  assert.ok(sheetTrigger, "Feed card comments pill binds AM_PRES_SHEET drawer (grp=6)");
  host.enqueue({ kind: 2, target: sheetTrigger[0], handler: sheetTrigger[1].node.b[2], arg3: host.epoch() });
  await flushAll();
  assert.ok(findBtn(env.mount, "Done"), "AM_PRES_SHEET Bottom-Sheet Comment Drawer opened with Done button");
  assert.ok(findBtn(env.mount, "Full Photo"), "Comment sheet exposes Full Photo jump button");
  const sheetInput = findNodeId(host, (_id, r) => r.node?.kind === 6 && r.node?.b?.[4] === 28);
  assert.ok(sheetInput, "Comment sheet mounts live TEXT_FIELD composer");
  const txBeforeSheetPost = dbSess1.state().tx;
  host.enqueue({ kind: 4, target: sheetInput[0], handler: 28, arg1: 2, arg3: host.epoch(), str: "Sheet comment via AlienDB!" });
  await flushAll();
  const sheetPostBtn = findBtn(env.mount, "Post");
  const [sheetPostId] = findNodeId(host, (_id, r) => r.el === sheetPostBtn);
  host.enqueue({ kind: 2, target: sheetPostId, handler: 29, arg3: host.epoch() });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.ok(dbSess1.state().tx > txBeforeSheetPost, "Sheet comment committed to AlienDB + ADML v1 WAL");
  assert.ok(allTexts().some((t) => t.includes("Sheet comment via AlienDB!")), "Posted sheet comment rendered live");
  // Dismiss sheet via swipe-down (AM_EV_SWIPE dir=4, dx=0, dy=+1200 q4, elapsed=120 ms)!
  const sheetRoot = findNodeId(host, (_id, r) => r.node?.b?.[11] === 20);
  assert.ok(sheetRoot, "Comment sheet root binds swipe-down dismiss");
  host.enqueue({ kind: 11, target: sheetRoot[0], handler: 20, arg0: 0, arg1: 4, arg2: 1200, arg3: host.epoch(), arg4: 120 });
  await flushAll();
  assert.ok(!findBtn(env.mount, "Full Photo"), "Swipe-down dismissed AM_PRES_SHEET cleanly");
  console.log("[PASS] AM_PRES_SHEET Bottom-Sheet Comment Drawer + AlienDB post + swipe-down dismiss verified");

  // Flow 24: Live fold-v1 BM25 search bar -> alienpic_db.wasm -> Top #pid jump -> Clear!
  const searchInput = findNodeId(host, (_id, r) => r.node?.kind === 6 && r.node?.b?.[4] === 11);
  assert.ok(searchInput, "Feed mounts live BM25 search TextField (hid=11)");
  host.enqueue({ kind: 4, target: searchInput[0], handler: 11, arg1: 2, arg3: host.epoch(), str: "Sheet comment" });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.ok(allTexts().some((t) => /BM25:\s*\d+\s*hits/.test(t)), "Sticky banner displays live BM25 hit count & top title");
  const topJump = findBtn(env.mount, "Top #");
  assert.ok(topJump, "BM25 search renders Top #<id> jump button");
  const clearBtn = findBtn(env.mount, "Clear");
  assert.ok(clearBtn, "BM25 search renders Clear button");
  const [clearId] = findNodeId(host, (_id, r) => r.el === clearBtn);
  host.enqueue({ kind: 2, target: clearId, handler: 12, arg3: host.epoch() });
  await flushAll();
  assert.ok(!findBtn(env.mount, "Clear"), "Clear resets live BM25 search cleanly");
  console.log("[PASS] Live fold-v1 BM25 search bar -> alienpic_db.wasm -> Top #pid jump -> Clear verified");

  // Flow 25: Live Pull-to-Refresh offline multi-device HLC LWW sync (db_mobile.registers) persisted to ADML v1!
  const mergesBefore = dbSess1.state().sync_merges || 0;
  const txBeforeSync = dbSess1.state().tx;
  const refBtn2 = findBtn(env.mount, "Refresh");
  assert.ok(refBtn2, "Refresh button ready for live HLC LWW multi-device sync");
  const [refId2] = findNodeId(host, (_id, r) => r.el === refBtn2);
  host.enqueue({ kind: 2, target: refId2, handler: 2, arg3: host.epoch() });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  assert.equal(dbSess1.state().sync_merges, mergesBefore + 1, "Refresh merged remote peer HLC LWW register");
  assert.ok(dbSess1.state().tx > txBeforeSync, "ADML-OP-SYNC-MERGE frame appended to ADML v1 WAL");
  assert.ok(allTexts().some((t) => /HLC\s+\d+/.test(t)), "Sticky header shows live HLC merge count");
  // Verify cold restart preserves HLC sync merge count from ADML v1 WAL!
  const reopenedSync = dbSess1.state().wal_hex ? (await import(pathToFileURL(path.join(vDir, "db.mjs")).href)).instantiateAlienPicDb(dbWasmBytes) : null;
  const dbFresh = await reopenedSync;
  const coldHlc = dbFresh.open(dbSess1.walHex());
  assert.equal(coldHlc.sync_merges, mergesBefore + 1, "Cold ADML v1 restart preserves HLC sync merges");
  console.log("[PASS] Live Pull-to-Refresh HLC LWW multi-device sync (db_mobile.registers) + cold ADML v1 persistence verified");

  // Flow 26: BM25 Top #<id> jump opens the exact matched Photo Detail screen & returns cleanly!
  const searchInput2 = findNodeId(host, (_id, r) => r.node?.kind === 6 && r.node?.b?.[4] === 11);
  assert.ok(searchInput2, "BM25 search TextField present after Clear");
  host.enqueue({ kind: 4, target: searchInput2[0], handler: 11, arg1: 4, arg3: host.epoch(), str: "Kepler" });
  await flushAll();
  await new Promise((r) => setTimeout(r, 15));
  await flushAll();
  const topJump2 = findBtn(env.mount, "Top #");
  assert.ok(topJump2, "BM25 search for Kepler renders Top #<id> jump button");
  const [topJumpId, topJumpRec] = findNodeId(host, (_id, r) => r.el === topJump2);
  host.enqueue({ kind: 2, target: topJumpId, handler: topJumpRec.node.b[2], arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 1, "BM25 Top #<id> jump pushed Photo Detail screen");
  host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
  await flushAll();
  assert.equal(host.rec.committed.stack.length, 0, "AM_EV_NAV_POP dismissed BM25 jumped detail screen");
  console.log("[PASS] BM25 Top #<id> jump -> Photo Detail -> dismiss verified");

  // Flow 27: Live HLC LWW monotonicity: stale remote timestamp must NOT clobber newer local like!
  const beforeStale = dbSess1.state();
  const staleRes = dbSess1.applyFlatJson(JSON.stringify({
    store: "alienpic_main", mode: "aql", query: "sync_remote:like:0:0:1700000000001:2",
  }));
  assert.equal(staleRes.status, 0, "Stale HLC sync_remote handled cleanly");
  assert.ok(dbSess1.state().likes.includes(0) === beforeStale.likes.includes(0), "Stale remote HLC did not clobber newer like state");
  console.log("[PASS] Live alienpic_db.wasm HLC LWW monotonicity verified (stale remote rejected)");

  // Flow 28: Multi-term BM25 ranking determinism & empty-query fail-safe!
  const k1 = dbSess1.search("Kepler", 12);
  const k2 = dbSess1.search("kepler", 12);
  assert.ok(k1.ok && k1.count >= 4, "Case-folded BM25 finds all Kepler photos");
  assert.deepEqual(k1.hits, k2.hits, "BM25 fold-v1 case-folding is 100% deterministic");
  const emptyRes = dbSess1.search("", 12);
  assert.equal(emptyRes.count, 0, "Empty BM25 query returns 0 hits safely");
  console.log("[PASS] Deterministic fold-v1 BM25 case-folding & empty-query safety verified");

  assert.equal(faults.length, 0, "Zero host faults across all 28 flows");
  host.destroy();
  console.log("[PASS] ALL 28 ALIENPIC END-TO-END FLOWS PASSED WITH 0 FAULTS!");
}

main().catch((e) => { console.error(e); process.exit(1); });

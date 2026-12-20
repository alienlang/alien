// tests/web/alienpic_e2e_shim.mjs -- Thin Node V8 FakeDOM + Direct-Wasm32-AOT runner for tests/web/alienpic_e2e_test.aln.
import fs from "node:fs";
import path from "node:path";
import { pathToFileURL } from "node:url";

const [, , vDir, assetsRel] = process.argv;
const { createAlienPicHost, installDeviceShell, instantiateAlienPicAot, createOfflineStore } =
  await import(pathToFileURL(path.join(vDir, "alienpic_web.mjs")).href);
const { TextMeasurer } = await import(pathToFileURL(path.join(vDir, "alien_touch_web.mjs")).href);
const { attachAlienPicDb, instantiateAlienPicDb } = await import(pathToFileURL(path.join(vDir, "db.mjs")).href);
const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };

class FakeEl {
  constructor(tag, doc) {
    this.tagName = tag.toUpperCase(); this.doc = doc;
    this.style = { setProperty(k, v) { this[k] = v; }, removeProperty(k) { delete this[k]; } };
    this.dataset = {}; this.attrs = new Map(); this.children = []; this.parentNode = null;
    this.listeners = new Map(); this._text = ""; this.className = ""; this.id = "";
    this.scrollTop = 0; this.clientWidth = 390; this.clientHeight = 844;
  }
  get textContent() { return this._text || this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this._text = String(v); }
  setAttribute(k, v) { this.attrs.set(k, String(v)); }
  getAttribute(k) { return this.attrs.get(k) ?? null; }
  removeAttribute(k) { this.attrs.delete(k); }
  appendChild(c) { if (c.parentNode) c.parentNode.removeChild(c); c.parentNode = this; this.children.push(c); return c; }
  append(...xs) { for (const x of xs) this.appendChild(x); }
  removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) { this.children.splice(i, 1); c.parentNode = null; } return c; }
  remove() { this.parentNode?.removeChild(this); }
  replaceChildren(...xs) { for (const c of this.children) c.parentNode = null; this.children = []; for (const x of xs) this.appendChild(x); }
  addEventListener(type, fn, opts) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
    opts?.signal?.addEventListener("abort", () => this.listeners.get(type)?.delete(fn));
  }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(ev) { for (const fn of [...(this.listeners.get(ev.type) || [])]) fn(ev); return true; }
  getBoundingClientRect() {
    const n = (s, d) => { const v = parseFloat(s); return Number.isFinite(v) ? v : d; };
    return { left: n(this.style.left, 0), top: n(this.style.top, 0), width: n(this.style.width, this.clientWidth), height: n(this.style.height, this.clientHeight) };
  }
  animate() { return { cancel() {} }; }
  setPointerCapture() {}
  releasePointerCapture() {}
  getContext() { return { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }; }
}

function makeFakeEnv() {
  const doc = { createElement: (t) => new FakeEl(t, doc), body: null, documentElement: null,
    fonts: { addEventListener() {}, removeEventListener() {} }, querySelector: () => null, getElementById: () => null };
  doc.body = new FakeEl("body", doc); doc.documentElement = new FakeEl("html", doc);
  const mount = new FakeEl("div", doc); mount.id = "app"; doc.body.appendChild(mount);
  const hStack = [{ s: null }]; let hIdx = 0;
  const history = { get state() { return hStack[hIdx].s; }, pushState(s) { hStack.splice(hIdx + 1); hStack.push({ s }); hIdx = hStack.length - 1; },
    replaceState(s) { hStack[hIdx] = { s }; }, back() { if (hIdx > 0) hIdx--; } };
  const shared = [], copied = [];
  const nav = { userActivation: { isActive: true }, vibrate() {}, async share(o) { shared.push(o); }, clipboard: { async writeText(t) { copied.push(t); } } };
  const win = { document: doc, history, navigator: nav, innerWidth: 390, innerHeight: 844, devicePixelRatio: 2,
    location: { href: "https://alienlang.github.io/alien/alienpic/", search: "" },
    matchMedia: () => ({ matches: false, addEventListener() {}, removeEventListener() {} }),
    getComputedStyle: () => ({ getPropertyValue: () => "0px" }), addEventListener() {}, removeEventListener() {} };
  return { doc, win, mount, history, nav, shared, copied };
}

const walk = (root, out = []) => { out.push(root); for (const c of root.children) walk(c, out); return out; };
const findBtn = (root, sub) => walk(root).find((e) => e.tagName === "BUTTON" && e.textContent.includes(sub));
const findNode = (host, pred) => {
  for (const [id, r] of host.rec.els) { const node = host.rec.committed.nodes.get(id); if (pred(id, { ...r, node })) return [id, { ...r, node }]; }
  return null;
};

const coreBytes = fs.readFileSync(path.join(vDir, "alien_touch_core.wasm"));
const appBytes = fs.readFileSync(path.join(vDir, "alienpic.aot.wasm"));
const dbBytes = fs.readFileSync(path.join(vDir, "alienpic_db.wasm"));
const wasm = await instantiateAlienPicAot(coreBytes, appBytes);
const env = makeFakeEnv();
const rafQ = [], timerQ = [], faults = [];
const host = createAlienPicHost({
  wasm, mount: env.mount, win: env.win, doc: env.doc, navigator: env.nav, history: env.history, assetBase: assetsRel,
  measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }, segmenter: fakeSeg }),
  raf: (fn) => { rafQ.push(fn); return rafQ.length; },
  timers: { setTimeout: (fn, ms) => { const id = timerQ.length + 1; timerQ.push({ id, fn, ms, done: false }); return id; }, clearTimeout() {} },
});
host.onFault = (r) => faults.push(r);

const flush = async (ms = 0) => {
  await new Promise((r) => setTimeout(r, ms));
  while (rafQ.length) { rafQ.shift()(); await new Promise((r) => setTimeout(r, 0)); }
  host.drain();
  await new Promise((r) => setTimeout(r, 0));
};
const collectSnap = (root = env.mount, want = "full") => {
  const base = {
    state: host.state, faults: faults.length, stackLen: host.rec.committed.stack.length,
    layersLen: host.rec.layers.length, surface: env.mount.dataset.amSurface || "",
  };
  if (want === "meta") return base;
  const texts = [], btns = [], imgs = [], roles = [], icons = [];
  const visit = (e, btnParts) => {
    const role = e.getAttribute("role") || "";
    if (role.startsWith("chrome:")) roles.push(role);
    if (e.dataset.amIcon) icons.push(e.dataset.amIcon);
    if (e.tagName === "IMG") {
      imgs.push({ src: e.attrs.get("src") || e.src || "", w: parseFloat(e.style.width || "0"),
        h: parseFloat(e.style.height || "0"), fit: e.style.objectFit || "", tf: e.style.transform || "" });
    }
    const own = e._text;
    if (own) texts.push(own);
    if (e.tagName === "BUTTON" && !btnParts) {
      const parts = own ? [own] : [];
      for (const ch of e.children) visit(ch, parts);
      const label = own || parts.join("");
      if (!own && label) texts.push(label);
      btns.push({ t: label, left: parseFloat(e.style.left || "0") });
    } else {
      if (btnParts && own) btnParts.push(own);
      for (const ch of e.children) visit(ch, btnParts);
    }
  };
  visit(root, null);
  return { ...base, texts, btns, imgs, roles, icons };
};

let dbSess = null;
let heldSaveBtn = null;
const dbMap = new Map();
const dbLS = { getItem: (k) => (dbMap.has(k) ? dbMap.get(k) : null), setItem: (k, v) => dbMap.set(k, String(v)) };
const out = [];

for (const c of JSON.parse(fs.readFileSync(0, "utf8"))) {
  try {
    if (c.op === "boot") {
      const rc = host.start(new Uint8Array(0));
      await flush();
      out.push({ ok: true, rc, coreValid: WebAssembly.validate(coreBytes), appValid: WebAssembly.validate(appBytes), ...collectSnap(env.mount, c.want) });
    } else if (c.op === "tap_btn") {
      const root = c.layer != null ? host.rec.layers[c.layer] : env.mount;
      const btn = findBtn(root, c.text);
      const ent = btn && findNode(host, (_id, r) => r.el === btn);
      if (!ent) { out.push({ ok: false, err: `btn not found: ${c.text}` }); continue; }
      const hid = c.hid ?? ent[1].node?.b?.[2] ?? 0;
      const ev = { kind: 2, target: ent[0], handler: hid, arg3: host.epoch() };
      if (c.direct) { host.emitDirect(ev, { type: "pointerup", isTrusted: true, eventPhase: 2 }); await flush(10); }
      else { host.enqueue(ev); await flush(c.waitMs || 0); }
      if (c.waitMs) await flush();
      out.push({ ok: true, shared: [...env.shared], copied: [...env.copied], ...(c.layer != null ? collectSnap(host.rec.layers[c.layer] || env.mount, c.want) : collectSnap(env.mount, c.want)) });
    } else if (c.op === "fire_timers") {
      for (const t of timerQ) if (!t.done) { t.done = true; t.fn(); }
      await flush();
      out.push({ ok: true, ...collectSnap(env.mount, c.want) });
    } else if (c.op === "inspect_node") {
      const ent = findNode(host, (_id, r) => (r.node?.b?.[c.bk] || 0) === c.bv);
      const img = ent && walk(ent[1].el).find((e) => e.tagName === "IMG");
      out.push({ ok: true, found: Boolean(ent), b: ent ? ent[1].node.b : {}, imgTf: img?.style?.transform || "" });
    } else if (c.op === "enq_by_bind") {
      const ent = findNode(host, (_id, r) => {
        const v = r.node?.b?.[c.bk] || 0;
        const kOk = c.nk == null || r.node?.kind === c.nk;
        return kOk && (c.bmin != null ? v >= c.bmin && v < c.bmax : v === c.bv);
      });
      if (!ent) { out.push({ ok: false, err: `node not found bk=${c.bk} bv=${c.bv}` }); continue; }
      const hid = c.hid ?? ent[1].node.b[c.bk];
      host.enqueue({ kind: c.kind, target: ent[0], handler: hid, arg0: c.arg0 ?? 0, arg1: c.arg1 ?? 0, arg2: c.arg2 ?? 0, arg3: host.epoch(), arg4: c.arg4 ?? 0, ...(c.str != null ? { str: c.str } : {}) });
      await flush(c.waitMs || 0);
      if (c.waitMs) await flush();
      const img = walk(ent[1].el).find((e) => e.tagName === "IMG");
      out.push({ ok: true, hid, imgTf: img?.style?.transform || "", ...collectSnap(env.mount, c.want) });
    } else if (c.op === "nav_pop") {
      host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() });
      await flush();
      out.push({ ok: true, ...collectSnap(env.mount, c.want) });
    } else if (c.op === "snap") {
      out.push({ ok: true, ...collectSnap(env.mount, c.want) });
    } else if (c.op === "touch_photo_and_wc") {
      const pe = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
      pe[1].el.dispatchEvent({ type: "pointerdown", pointerType: "touch", pointerId: 7, isPrimary: true, isTrusted: true, eventPhase: 2, clientX: 180, clientY: 320 });
      pe[1].el.dispatchEvent({ type: "pointerup", pointerType: "touch", pointerId: 7, isPrimary: true, isTrusted: true, eventPhase: 2, clientX: 182, clientY: 321 });
      await flush();
      const st1 = host.rec.committed.stack.length;
      pe[1].el.dispatchEvent({ type: "click", isTrusted: true, eventPhase: 2, clientX: 182, clientY: 321 });
      await flush();
      const st2 = host.rec.committed.stack.length;
      const wc = walk(env.mount).find((e) => e.className === "ap-wc");
      heldSaveBtn = (wc && walk(wc).find((e) => e.tagName === "BUTTON")) || null;
      out.push({ ok: true, st1, st2, wcText: wc?.textContent || "", beforeSave: heldSaveBtn?.textContent || "", ...collectSnap(env.mount, c.want) });
    } else if (c.op === "click_wc_save") {
      const beforeSave = heldSaveBtn?.textContent || "";
      if (heldSaveBtn) { heldSaveBtn.dispatchEvent({ type: "click", isTrusted: true }); await flush(); }
      out.push({ ok: true, beforeSave, afterSave: heldSaveBtn?.textContent || "", ...collectSnap(env.mount, c.want) });
    } else if (c.op === "lightbox_flow") {
      const lb = findNode(host, (_id, r) => (r.node?.b?.[15] || 0) === 24 && (r.node?.b?.[16] || 0) === 25);
      host.enqueue({ kind: 17, target: lb[0], handler: 26, arg0: 1600, arg2: 960, arg3: host.epoch() }); await flush();
      const zImg = walk(lb[1].el).find((e) => e.tagName === "IMG");
      const hasReset25 = Boolean(findBtn(env.mount, "Reset 2.5x")), zTf = zImg?.style?.transform || "";
      host.enqueue({ kind: 16, target: lb[0], handler: 25, arg0: 0, arg1: 0, arg2: 0, arg3: host.epoch(), arg4: 0 }); await flush();
      host.enqueue({ kind: 16, target: lb[0], handler: 25, arg0: -320, arg1: 0, arg2: -160, arg3: host.epoch(), arg4: 1 }); await flush();
      const panImg = findNode(host, (_id, r) => r.node?.kind === 7 && r.node?.p?.[24] === -320 && r.node?.p?.[25] === -160);
      const rstBtn = findBtn(env.mount, "Reset 2.5x");
      const [rstId] = findNode(host, (_id, r) => r.el === rstBtn);
      host.enqueue({ kind: 2, target: rstId, handler: 27, arg3: host.epoch() }); await flush();
      out.push({
        ok: true, lbFound: Boolean(lb), hasReset25, zTf, panFound: Boolean(panImg),
        domW: panImg ? parseFloat(panImg[1].el.style.width || "0") : 0, domH: panImg ? parseFloat(panImg[1].el.style.height || "0") : 0,
        f2: panImg ? panImg[1].node.f[2] : 0, f3: panImg ? panImg[1].node.f[3] : 0,
        fit: panImg ? panImg[1].el.style.objectFit : "", hasReset10: Boolean(findBtn(env.mount, "Reset 1.0x")),
      });
    } else if (c.op === "profile_layer_imgs") {
      const l1 = host.rec.layers[1];
      out.push({ ok: true, imgs: l1 ? walk(l1).filter((e) => e.tagName === "IMG").map((e) => e.attrs.get("src") || e.src || "") : [] });
    } else if (c.op === "device_shell") {
      let sw = 0;
      const sh = installDeviceShell({ doc: env.doc, win: { innerWidth: 1024, location: { search: "" } }, mount: env.mount, onSwitch: () => sw++ });
      const initStage = sh.stage.dataset.amPlatform, initMount = env.mount.dataset.amPlatform;
      const andBtn = walk(sh.stage).find((e) => e.tagName === "BUTTON" && e.dataset.os === "android");
      andBtn.dispatchEvent({ type: "click" });
      const andStage = sh.stage.dataset.amPlatform, andMount = env.mount.dataset.amPlatform, aria = andBtn.getAttribute("aria-pressed");
      sh.setMode("full");
      out.push({ ok: true, initStage, initMount, andStage, andMount, aria, fullStage: sh.stage.dataset.amPlatform, switches: sw });
    } else if (c.op === "viewport_kbd") {
      env.mount.clientWidth = 375; env.mount.clientHeight = 812; env.win.innerWidth = 980; env.win.innerHeight = 1400;
      host.viewport(); await flush();
      const rf = () => host.rec.committed.nodes.get(host.rec.committed.root).f;
      const r0 = [...rf()];
      const p0 = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
      host.enqueue({ kind: 2, target: p0[0], handler: 400001, arg3: host.epoch() }); await flush();
      const lb0 = host.rec.layers[0], pos = lb0.style.position;
      env.mount.getBoundingClientRect = () => ({ left: 0, top: 0, width: env.mount.clientWidth, height: env.mount.clientHeight });
      env.win.visualViewport = { width: 375, height: 470, offsetTop: 0 }; host.viewport(); await flush();
      const same1 = host.rec.layers[0] === lb0, r1 = [...rf()], bot1 = host.rec.layers[0].style.bottom;
      env.mount.clientHeight = 760; host.viewport(); await flush();
      const same2 = host.rec.layers[0] === lb0, bot2 = host.rec.layers[0].style.bottom;
      env.win.visualViewport = { width: 187, height: 380, offsetTop: 40, scale: 2 }; host.viewport(); await flush();
      const bot3 = host.rec.layers[0].style.bottom, r3 = [...rf()];
      host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() }); await flush();
      out.push({ ok: true, r0, pos, same1, r1, bot1, same2, bot2, bot3, r3 });
    } else if (c.op === "transitions") {
      const p0 = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
      host.enqueue({ kind: 2, target: p0[0], handler: 400001, arg3: host.epoch() }); await flush();
      const pl = host.rec.layers[0], tx0 = pl.dataset.amTx, cls0 = pl.className, main0 = host.rec.main.className;
      for (const fn of (pl.listeners?.get?.("animationend") || [])) fn();
      const clsSettled = pl.className;
      const lk = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) === 100001);
      let likeSame = true, likeCls = pl.className;
      if (lk) { host.enqueue({ kind: 2, target: lk[0], handler: 100001, arg3: host.epoch() }); await flush(); likeSame = host.rec.layers[0] === pl; likeCls = host.rec.layers[0].className; }
      const pb = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) >= 50 && (r.node?.b?.[2] || 0) < 62);
      host.enqueue({ kind: 2, target: pb[0], handler: pb[1].node.b[2], arg3: host.epoch() }); await flush();
      const len2 = host.rec.layers.length, sameUnder = host.rec.layers[0] === pl, underCls = pl.className, l1Tx = host.rec.layers[1].dataset.amTx, l1Cls = host.rec.layers[1].className;
      host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() }); await flush();
      const len1 = host.rec.layers.length, samePop1 = host.rec.layers[0] === pl, pop1Cls = pl.className;
      host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() }); await flush();
      const len0 = host.rec.layers.length, mainRest = host.rec.main.className;
      const origMM = env.win.matchMedia;
      env.win.matchMedia = (q) => ({ matches: q.includes("prefers-reduced-motion"), addEventListener() {}, removeEventListener() {} });
      const p2 = findNode(host, (_id, r) => (r.node?.b?.[2] || 0) === 400001);
      host.enqueue({ kind: 2, target: p2[0], handler: 400001, arg3: host.epoch() }); await flush();
      const rmCls = host.rec.layers[0].className;
      env.win.matchMedia = origMM;
      host.enqueue({ kind: 7, target: 0, handler: 0, arg3: host.epoch() }); await flush();
      out.push({ ok: true, tx0, cls0, main0, clsSettled, likeSame, likeCls, len2, sameUnder, underCls, l1Tx, l1Cls, len1, samePop1, pop1Cls, len0, mainRest, rmCls });
    } else if (c.op === "offline_store") {
      const mkLS = (init) => {
        const m = new Map(init ? [[c.storeKey, init]] : []);
        return { getItem: (k) => m.get(k) ?? null, setItem: (k, v) => m.set(k, String(v)) };
      };
      const ls = mkLS();
      const s1 = createOfflineStore(ls);
      const e1 = s1.enqueue(c.id1, c.ev1), e2 = s1.enqueue(c.id1, c.ev1), e3 = s1.enqueue(c.id2, c.ev2);
      const s2 = createOfflineStore(ls), obReload = s2.state().outbox.length, applied = [];
      const rep1 = s2.replay((x) => { applied.push(x.id); return true; }), c1 = s2.state().cursor;
      const gapAck = s2.ack(c.gapId, c.gapCur), rs1 = s2.state().resync, e4 = s2.enqueue(c.afterGapId, c.ev3), rsApp = [];
      const repRs = s2.replay((x) => { rsApp.push(x.id); return true; }), ackRs = s2.ack(c.afterGapId, c.staleCur), obRs = s2.state().outbox.length;
      const rBad1 = s2.resynced(c.badResync), rBad2 = s2.resynced(NaN), rsStill = s2.state().resync;
      const rGood = s2.resynced(c.gapCur), rsClr = s2.state().resync, c2 = s2.state().cursor, rep2 = s2.replay(() => true);
      const s2R = createOfflineStore(ls);
      const sH = createOfflineStore(mkLS());
      sH.enqueue(c.h1, 1); sH.enqueue(c.h2, 2);
      const hBad = sH.ack(c.h1, undefined), hRs = sH.state().resync, hOk = sH.ack(c.h2, 1), hOb = sH.state().outbox.length;
      const bigC = createOfflineStore(mkLS(JSON.stringify({ v: 1, c: c.bigCursor, r: 0, q: [] }))).state().cursor;
      const bads = c.badCursors.map((bc) => {
        const st = createOfflineStore(mkLS(JSON.stringify({ v: 1, c: bc, r: 0, q: [{ id: c.keepId, ev: 1 }] }))).state();
        return { c: st.cursor, r: st.resync, n: st.outbox.length };
      });
      out.push({ ok: true, e1, e2, e3, obReload, rep1, applied, c1, gapAck, rs1, e4, repRs, rsApp, ackRs, obRs,
        rBad1, rBad2, rsStill, rGood, rsClr, c2, rep2, r2Rs: s2R.state().resync, r2Ob: s2R.state().outbox.length,
        hBad, hRs, hOk, hOb, bigC, bads });
    } else if (c.op === "db_attach") {
      dbSess = await attachAlienPicDb({ host, wasmBytes: dbBytes, storage: dbLS }); await flush();
      out.push({ ok: true, dbValid: WebAssembly.validate(dbBytes), st: dbSess.state(), p5: dbSess.photos(0, 5).length });
    } else if (c.op === "db_state") {
      out.push({ ok: true, st: dbSess.state(), walHex: dbSess.walHex(), walLs: dbLS.getItem("alienpic:adml:v1") || "" });
    } else if (c.op === "db_cold_restart") {
      const wal = dbLS.getItem("alienpic:adml:v1");
      dbLS.setItem("alienpic:adml:v1", wal + c.tail);
      const env2 = makeFakeEnv(), wasm2 = await instantiateAlienPicAot(coreBytes, appBytes), raf2 = [];
      const h2 = createAlienPicHost({
        wasm: wasm2, mount: env2.mount, win: env2.win, doc: env2.doc, navigator: env2.nav, history: env2.history, assetBase: assetsRel,
        measurer: new TextMeasurer({ ctx: { font: "", measureText: (s) => ({ width: s.length * 7.5 }) }, segmenter: fakeSeg }),
        raf: (fn) => { raf2.push(fn); return raf2.length; }, timers: { setTimeout: () => 1, clearTimeout() {} },
      });
      const rc2 = h2.start(new Uint8Array(0));
      const ds2 = await attachAlienPicDb({ host: h2, wasmBytes: dbBytes, storage: dbLS });
      while (raf2.length) raf2.shift()(16);
      const texts2 = walk(env2.mount).map((e) => e._text).filter(Boolean);
      h2.destroy();
      out.push({ ok: true, rc2, st2: ds2.state(), wal2: ds2.walHex(), walOrig: wal, texts2 });
    } else if (c.op === "db_open_fresh") {
      const dbf = await instantiateAlienPicDb(dbBytes);
      out.push({ ok: true, st: dbf.open(dbSess.walHex()) });
    } else if (c.op === "db_apply_and_search") {
      const before = dbSess.state();
      const ar = dbSess.applyFlatJson(c.flatJson);
      const after = dbSess.state();
      out.push({ ok: true, before, ar, after, k1: dbSess.search("Kepler", 12), k2: dbSess.search("kepler", 12), empty: dbSess.search("", 12) });
    } else if (c.op === "destroy") {
      const f = faults.length; host.destroy(); out.push({ ok: true, faults: f });
    }
  } catch (e) { out.push({ ok: false, err: String(e?.stack || e) }); }
}
process.stdout.write(JSON.stringify(out));

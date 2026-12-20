// tests/touch_kit/ui_regression_shim.mjs -- Thin Node V8/Wasm32/Playwright shim for tests/touch_kit/test_ui_regression.aln.
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { decodeAmbp, encodeEvBatch } from "../../ext/touch/web/am_web_codec.mjs";
import { TextMeasurer } from "../../ext/touch/web/am_web_measure.mjs";
import { prepare } from "../../ext/touch/web/am_web_reconciler.mjs";
import { EMPTY_LEDGER } from "../../ext/touch/web/am_web_gestures.mjs";
import { TK_TAP_SLOP_PX, tkCollapseStepJs, tkGestureInit, tkGestureStep, createMode2ScrollController } from "../../ext/touch_kit/web/touch_kit_scroll.mjs";

const bundleDir = process.argv[2];
const mkSt = (over = {}) => ({ expandedHQ4: 960, collapsedHQ4: 0, headerOffsetQ4: 0, feedScrollQ4: 0, maxFeedScrollQ4: 32000, geomGen: 1, jumpGen: 1, ...over });

function runGestures() {
  const s1 = [];
  for (const j of [0, 3, 6, 8, 9.5]) {
    let g = tkGestureInit(), st = mkSt(), taps = 0, prev = 0, moved = false;
    for (const ev of [
      { type: "touchstart", x: 180, y: 400 }, { type: "touchmove", x: 180 + j * 0.5, y: 400 - j * 0.4 },
      { type: "touchmove", x: 180 - j * 0.3, y: 400 + j }, { type: "touchmove", x: 180 + j, y: 400 - j * 0.8 },
      { type: "touchmove", x: 180 + j * 0.2, y: 400 + j * 0.1 }, { type: "touchend", x: 180 + j * 0.2, y: 400 + j * 0.1 },
    ]) {
      const r = tkGestureStep(g, ev, st); g = r.gesture; st = r.scroll;
      if (r.preventDefault) prev++; if (r.fireTap) taps++;
      if (r.headerDeltaQ4 !== 0 || r.feedDeltaQ4 !== 0) moved = true;
    }
    s1.push({ taps, prev, moved, phase: g.phase });
  }
  const ls = new Map(), hProps = new Map(), q = [];
  const el = { scrollTop: 0, addEventListener: (t, fn) => ls.set(t, fn), removeEventListener: (t) => ls.delete(t) };
  const ctrl = createMode2ScrollController({ el, headerEl: { style: { setProperty: (k, v) => hProps.set(k, v), removeProperty: (k) => hProps.delete(k) } }, win: { devicePixelRatio: 2 }, maxFeedScrollQ4: 16000, supportsScrollEnd: true, raf: (fn) => { q.push(fn); return q.length; }, cancelRaf: () => {} });
  let prev2 = 0;
  const mkT = (x, y) => ({ cancelable: true, touches: [{ clientX: x, clientY: y }], preventDefault() { prev2++; } });
  ls.get("touchstart")(mkT(120, 300)); const ph0 = ctrl.getState().gesturePhase;
  ls.get("touchmove")(mkT(123, 297)); ls.get("touchmove")(mkT(118, 308));
  const ph1 = ctrl.getState().gesturePhase, prevA = prev2;
  ls.get("touchend")({}); const ph2 = ctrl.getState().gesturePhase;
  ls.get("touchstart")(mkT(120, 300)); ls.get("touchmove")(mkT(120, 294)); const prevB = prev2;
  ls.get("touchmove")(mkT(120, 270)); const prevC = prev2, ph3 = ctrl.getState().gesturePhase;
  while (q.length) q.shift()();
  const s2 = { ph0, ph1, prevA, ph2, prevB, prevC, ph3, ho: ctrl.getState().headerOffsetQ4, fs: ctrl.getState().feedScrollQ4, prop: hProps.get("--tk-header-offset") || "" };
  ls.get("touchend")({}); ctrl.dispose();

  let g3 = tkGestureInit(), st3 = mkSt({ expandedHQ4: 960, maxFeedScrollQ4: 24000 }), taps3 = 0, simDown = false, consOk = true;
  g3 = tkGestureStep(g3, { type: "touchstart", x: 200, y: 600 }, st3).gesture;
  let y = 600;
  for (let i = 0; i < 60; i++) {
    y -= 4; const r = tkGestureStep(g3, { type: "touchmove", x: 200, y }, st3);
    if (r.headerDeltaQ4 !== 0 && r.feedDeltaQ4 !== 0) simDown = true;
    if (r.preventDefault && r.headerDeltaQ4 + r.feedDeltaQ4 !== Math.round(r.deltaPx * 16)) consOk = false;
    g3 = r.gesture; st3 = r.scroll;
  }
  const ed = tkGestureStep(g3, { type: "touchend", x: 200, y }, st3); if (ed.fireTap) taps3++; g3 = ed.gesture;
  const downHo = st3.headerOffsetQ4, downFs = st3.feedScrollQ4;
  let simUp = false, upHdrMoved = false;
  g3 = tkGestureStep(g3, { type: "touchstart", x: 200, y: 200 }, st3).gesture; y = 200;
  for (let i = 0; i < 20; i++) {
    y += 6; const r = tkGestureStep(g3, { type: "touchmove", x: 200, y }, st3);
    if (r.headerDeltaQ4 !== 0 && r.feedDeltaQ4 !== 0) simUp = true;
    if (r.headerDeltaQ4 !== 0) upHdrMoved = true;
    g3 = r.gesture; st3 = r.scroll;
  }
  g3 = tkGestureStep(g3, { type: "touchend", x: 200, y }, st3).gesture;
  const upHo = st3.headerOffsetQ4, upFs = st3.feedScrollQ4;
  st3 = tkCollapseStepJs(st3, -st3.feedScrollQ4).state;
  const rstFs = st3.feedScrollQ4, rstHo = st3.headerOffsetQ4;
  g3 = tkGestureStep(g3, { type: "touchstart", x: 200, y: 200 }, st3).gesture;
  const pull = tkGestureStep(g3, { type: "touchmove", x: 200, y: 240 }, st3);
  const s3 = { simDown, consOk, taps3, downHo, downFs, simUp, upHdrMoved, upHo, upFs, rstFs, rstHo, pullPhase: pull.gesture.phase, pullFd: pull.feedDeltaQ4, pullHd: pull.headerDeltaQ4, pullHo: pull.scroll.headerOffsetQ4 };

  let g4 = tkGestureInit(); const st4 = mkSt();
  g4 = tkGestureStep(g4, { type: "touchstart", x: 100, y: 300 }, st4).gesture;
  const r4a = tkGestureStep(g4, { type: "touchmove", x: 128, y: 306 }, st4);
  const r4b = tkGestureStep(r4a.gesture, { type: "touchmove", x: 160, y: 340 }, st4);
  const r4e = tkGestureStep(r4b.gesture, { type: "touchend", x: 160, y: 340 }, st4);
  const s4 = { p1: r4a.gesture.phase, pd1: r4a.preventDefault, hd1: r4a.headerDeltaQ4, fd1: r4a.feedDeltaQ4, p2: r4b.gesture.phase, pd2: r4b.preventDefault, tap: r4e.fireTap, pe: r4e.gesture.phase };
  return { tapSlop: TK_TAP_SLOP_PX, s1, s2, s3, s4 };
}

async function runShowcase() {
  let appEx; const app = {};
  for (const k of ["init", "update", "view", "render_row", "meta"]) app[k] = (...a) => appEx[k](...a);
  const { exports: core } = (await WebAssembly.instantiate(fs.readFileSync(path.join(bundleDir, "alien_touch_core.wasm")), { app })).instance;
  const mkG = (m, v) => new WebAssembly.Global({ value: "i32", mutable: m }, v);
  appEx = (await WebAssembly.instantiate(fs.readFileSync(path.join(bundleDir, "showcase.aot.wasm")), { env: { ...core, rodata_base: mkG(false, core.am_wasm_rodata_base()), aot_sp: mkG(true, core.am_wasm_argstack_base()) } })).instance.exports;
  const initRc = core.am_wasm_init(2, 37, 2), outPtr = core.am_wasm_out_ptr() >>> 0, regRc = core.am_wasm_register_aot();
  const measurer = new TextMeasurer({ segmenter: null, ctx: { font: "14px sans-serif", measureText(s) { const m = /(\d+(?:\.\d+)?)px/.exec(this.font); return { width: String(s).length * (m ? parseFloat(m[1]) : 14) * 0.56 }; } } });
  let committed = { nodes: new Map(), root: 0, stack: [] }, ledger = EMPTY_LEDGER, epoch = 0, frame = 0;
  const out = () => { const v = new DataView(core.memory.buffer, outPtr, 32); return { flags: v.getUint32(4, true), token: v.getBigUint64(8, true), ptr: v.getUint32(16, true), len: v.getUint32(20, true) }; };
  const wBuf = (k, bs) => { const ptr = core.am_wasm_buf_ptr(k) >>> 0, cap = core.am_wasm_buf_cap(k) >>> 0; if (bs.length > cap) throw new Error(`buffer ${k} overflow: ${bs.length} > ${cap}`); new Uint8Array(core.memory.buffer).set(bs, ptr); };
  const step = (evs) => {
    const raw = encodeEvBatch(0, epoch, frame, evs.map((e) => ({ ts: 0, arg0: 0, arg1: 0, arg2: 0, arg3: 0, arg4: 0, aux: 0, str: "", ...e })));
    wBuf(1, raw); let rc = core.am_wasm_step(raw.length);
    while (rc === 1) { const o = out(); if (o.flags !== 2) throw new Error(`expected AMMQ flag 2, got ${o.flags}`); const ammr = measurer.measureAmmq(new Uint8Array(core.memory.buffer).slice(o.ptr, o.ptr + o.len), 1); wBuf(2, ammr); rc = core.am_wasm_provide_measures(o.token, ammr.length); }
    const o = out(); const ambp = new Uint8Array(core.memory.buffer).slice(o.ptr, o.ptr + o.len);
    const cmRc = core.am_wasm_commit(o.token);
    if (core.am_wasm_read_effects() === 0 && out().len > 0) core.am_wasm_ack_effects();
    const prep = prepare(decodeAmbp(ambp, 2), committed, ledger);
    committed = prep.sh; ledger = prep.nextLedger; epoch = prep.patch.viewEpoch; frame = prep.patch.frameSeq;
    return { rc, flags: o.flags, cmRc };
  };
  const boundTargets = [];
  const findBind = (slot, hid) => { for (const n of committed.nodes.values()) if (n.b[slot] === hid) { boundTargets.push([slot, hid, n.id]); return n.id; } boundTargets.push([slot, hid, 0]); return 0; };
  const snap = (rootId) => {
    const rects = [], texts = [];
    const walk = (id, ox, oy) => {
      const n = committed.nodes.get(id); if (!n) return;
      if (typeof n.s[100] === "string") texts.push(n.s[100]);
      let nx = ox, ny = oy;
      if (n.f) {
        nx = ox + n.f[0] / 16; ny = oy + n.f[1] / 16;
        const inter = Boolean(n.b[2] || n.b[4] || n.b[5] || n.b[18]);
        rects.push([id, n.kind, n.parent, nx, ny, n.f[2] / 16, n.f[3] / 16, inter ? 1 : 0, n.s[108] === "touch_kit.caps" ? 1 : 0, typeof n.s[100] === "string" ? n.s[100] : "", n.b[5] || 0]);
      }
      for (const c of n.children) walk(c, nx, ny);
    };
    walk(rootId, 0, 0);
    return { presLen: committed.stack.length, rects, texts };
  };
  const r0 = step([{ kind: 1, target: 0, handler: 0, arg0: 32, arg1: 390 * 16, arg2: 844 * 16, aux: 1 }]);
  const feed = snap(committed.root);
  const r1 = step([{ kind: 2, target: findBind(2, 11), handler: 11, arg3: epoch }]);
  const gallery = snap(committed.root);
  const r2 = step([{ kind: 5, target: findBind(5, 90), handler: 90, arg1: 0, arg3: epoch }]);
  const galleryOffTexts = snap(committed.root).texts;
  const r3 = step([{ kind: 2, target: findBind(2, 1), handler: 1, arg3: epoch }]);
  const galleryDark = snap(committed.root);
  const r4 = step([{ kind: 2, target: findBind(2, 31), handler: 31, arg3: epoch }]);
  const modal = committed.stack.length ? snap(committed.stack[0].root) : { presLen: 0, rects: [], texts: [] };
  const r5 = step([{ kind: 2, target: findBind(2, 50001), handler: 50001, arg3: epoch }]);
  const afterModal = snap(committed.root);
  const r6 = step([{ kind: 2, target: findBind(2, 12), handler: 12, arg3: epoch }]);
  const services = snap(committed.root);
  return { initRc, regRc, boundTargets, steps: [r0, r1, r2, r3, r4, r5, r6], feed, gallery, galleryOffTexts, galleryDark, modal, afterModal, services };
}

async function runWebKit() {
  let pw = null; try { pw = await import("playwright"); } catch { return { installed: false }; }
  const mime = { ".html": "text/html", ".mjs": "text/javascript", ".js": "text/javascript", ".css": "text/css", ".wasm": "application/wasm", ".png": "image/png" };
  const srv = http.createServer((req, res) => {
    const rel = (req.url || "/").split("?")[0] === "/" ? "/index.html" : req.url.split("?")[0];
    const fp = path.join(bundleDir, path.normalize(rel));
    if (!fp.startsWith(bundleDir) || !fs.existsSync(fp)) { res.writeHead(404); res.end(); return; }
    res.writeHead(200, { "Content-Type": mime[path.extname(fp)] || "application/octet-stream" });
    fs.createReadStream(fp).pipe(res);
  });
  await new Promise((r) => srv.listen(0, "127.0.0.1", r));
  const browser = await pw.webkit.launch();
  try {
    const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
    const page = await ctx.newPage();
    await page.goto(`http://127.0.0.1:${srv.address().port}/`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => Boolean(window.__touchKitShowcase?.host?.ready?.()));
    const domCheck = await page.evaluate(() => {
      const overflow = document.documentElement.scrollWidth > document.documentElement.clientWidth;
      const buttons = [...document.querySelectorAll("[role='button'],button,input")].filter((e) => { const r = e.getBoundingClientRect(); return r.width > 0 && r.height > 0 && r.top >= 0 && r.bottom <= window.innerHeight; });
      let intercepted = 0;
      for (const el of buttons) { const r = el.getBoundingClientRect(); const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2); if (!hit || (!el.contains(hit) && !hit.contains(el))) intercepted++; }
      return { overflow, buttonCount: buttons.length, intercepted };
    });
    await ctx.close();
    return { installed: true, domCheck };
  } finally { await browser.close(); srv.close(); }
}

const out = { gestures: runGestures(), showcase: await runShowcase(), webkit: await runWebKit() };
process.stdout.write(JSON.stringify(out) + "\n");

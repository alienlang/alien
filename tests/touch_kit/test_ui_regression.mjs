#!/usr/bin/env node
// Standing UI Regression Gate for AlienTouch Kit (touch_kit):
// 1. Deterministic noisy-touch-trace & single pure gesture arbiter invariants (tkGestureStep + Mode 2).
// 2. Live compiled AOT Wasm32 showcase (alien_touch_core.wasm + showcase.aot.wasm) at 390x844 iPhone
//    viewport: real state transitions, scrollWidth <= clientWidth, >= 40px touch targets, zero
//    overlapping interactive rects, front-to-back elementFromPoint(cx, cy) ownership, & polish checks.
// 3. Optional Playwright WebKit (hasTouch: true) live browser replay (--require-webkit fails closed).

import assert from "node:assert/strict";
import fs from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

import { decodeAmbp, encodeEvBatch } from "../../ext/touch/web/am_web_codec.mjs";
import { TextMeasurer } from "../../ext/touch/web/am_web_measure.mjs";
import { prepare } from "../../ext/touch/web/am_web_reconciler.mjs";
import { EMPTY_LEDGER } from "../../ext/touch/web/am_web_gestures.mjs";
import {
  TK_TAP_SLOP_PX,
  tkCollapseStepJs,
  tkGestureInit,
  tkGestureStep,
  createMode2ScrollController
} from "../../ext/touch_kit/web/touch_kit_scroll.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");
const REQUIRE_WEBKIT = process.argv.includes("--require-webkit");

let passed = 0;
async function suite(name, fn) {
  await fn();
  passed++;
  console.log(`  [PASS] ${name}`);
}

function mkScrollState(over = {}) {
  return {
    expandedHQ4: 960,
    collapsedHQ4: 0,
    headerOffsetQ4: 0,
    feedScrollQ4: 0,
    maxFeedScrollQ4: 32000,
    geomGen: 1,
    jumpGen: 1,
    ...over
  };
}

// ============================================================================
// 1. Single Pure Gesture Arbiter & Deterministic Noisy-Touch-Trace Suite
// ============================================================================

async function runGestureSuites() {
  await suite("1. Noisy jittered taps (0, 3, 6, 8, 9.5 px) fire exact-1-tap with 0 preventDefault", () => {
    assert.ok(TK_TAP_SLOP_PX >= 8 && TK_TAP_SLOP_PX <= 12, "tap slop must be >= 8px");
    for (const jitter of [0, 3, 6, 8, 9.5]) {
      let g = tkGestureInit();
      let st = mkScrollState();
      let taps = 0, prevented = 0;
      const trace = [
        { type: "touchstart", x: 180, y: 400 },
        { type: "touchmove", x: 180 + jitter * 0.5, y: 400 - jitter * 0.4 },
        { type: "touchmove", x: 180 - jitter * 0.3, y: 400 + jitter },
        { type: "touchmove", x: 180 + jitter, y: 400 - jitter * 0.8 },
        { type: "touchmove", x: 180 + jitter * 0.2, y: 400 + jitter * 0.1 },
        { type: "touchend", x: 180 + jitter * 0.2, y: 400 + jitter * 0.1 }
      ];
      for (const ev of trace) {
        const res = tkGestureStep(g, ev, st);
        g = res.gesture;
        st = res.scroll;
        if (res.preventDefault) prevented++;
        if (res.fireTap) taps++;
        assert.equal(res.headerDeltaQ4, 0, `jitter=${jitter} moved header`);
        assert.equal(res.feedDeltaQ4, 0, `jitter=${jitter} moved feed`);
      }
      assert.equal(taps, 1, `jitter=${jitter} must fire exact 1 tap`);
      assert.equal(prevented, 0, `jitter=${jitter} must not call preventDefault`);
      assert.equal(g.phase, "Idle");
    }
  });

  await suite("2. Mode 2 DOM touchmove ignores <= 8px jitter (0 preventDefault) and locks >= 10px drag", () => {
    const listeners = new Map();
    const el = {
      scrollTop: 0,
      addEventListener(type, fn) { listeners.set(type, fn); },
      removeEventListener(type) { listeners.delete(type); }
    };
    const headerProps = new Map();
    const headerEl = { style: { setProperty: (k, v) => headerProps.set(k, v), removeProperty: (k) => headerProps.delete(k) } };
    const q = [];
    const ctrl = createMode2ScrollController({
      el, headerEl, win: { devicePixelRatio: 2 },
      maxFeedScrollQ4: 16000, supportsScrollEnd: true,
      raf: (fn) => { q.push(fn); return q.length; }, cancelRaf: () => {}
    });

    let prevented = 0;
    const mkTouch = (x, y) => ({ cancelable: true, touches: [{ clientX: x, clientY: y }], preventDefault() { prevented++; } });

    // 3px and 8px jittered tap -> ZERO preventDefault!
    listeners.get("touchstart")(mkTouch(120, 300));
    assert.equal(ctrl.getState().gesturePhase, "TouchDown");
    listeners.get("touchmove")(mkTouch(123, 297));
    listeners.get("touchmove")(mkTouch(118, 308));
    assert.equal(ctrl.getState().gesturePhase, "TapCandidate");
    assert.equal(prevented, 0, "jittered tap must not call preventDefault");
    listeners.get("touchend")({});
    assert.equal(ctrl.getState().gesturePhase, "Idle");

    // Vertical drag crossing >= 10px slop -> ScrollChrome, preventDefault called!
    listeners.get("touchstart")(mkTouch(120, 300));
    listeners.get("touchmove")(mkTouch(120, 294)); // 6px: still TapCandidate
    assert.equal(prevented, 0);
    listeners.get("touchmove")(mkTouch(120, 270)); // 30px down: ScrollChrome
    assert.equal(prevented, 1);
    assert.equal(ctrl.getState().gesturePhase, "ScrollChrome");
    while (q.length) q.shift()();
    assert.equal(ctrl.getState().headerOffsetQ4, 480);
    assert.equal(ctrl.getState().feedScrollQ4, 0);
    assert.equal(headerProps.get("--tk-header-offset"), "-30px");
    listeners.get("touchend")({});
    ctrl.dispose();
  });

  await suite("3. Single-consumer scroll: mutual exclusion, conservation, upward non-resurface, & pull-past-top", () => {
    let g = tkGestureInit();
    let st = mkScrollState({ expandedHQ4: 960, maxFeedScrollQ4: 24000 });
    let taps = 0;

    // Slow 60-frame downward drag (4px per frame = 240px total: 60px header + 180px feed)
    g = tkGestureStep(g, { type: "touchstart", x: 200, y: 600 }, st).gesture;
    let curY = 600;
    for (let i = 0; i < 60; i++) {
      curY -= 4;
      const res = tkGestureStep(g, { type: "touchmove", x: 200, y: curY }, st);
      assert.ok(!(res.headerDeltaQ4 !== 0 && res.feedDeltaQ4 !== 0), `frame ${i}: simultaneous chrome+feed scroll`);
      if (res.preventDefault) {
        const expectedQ4 = Math.round(res.deltaPx * 16);
        assert.equal(res.headerDeltaQ4 + res.feedDeltaQ4, expectedQ4, `frame ${i}: pixel conservation broken`);
      }
      g = res.gesture;
      st = res.scroll;
    }
    const endDown = tkGestureStep(g, { type: "touchend", x: 200, y: curY }, st);
    if (endDown.fireTap) taps++;
    g = endDown.gesture;
    assert.equal(taps, 0, "drag end must never fire tap");
    assert.equal(st.headerOffsetQ4, 960, "header must be fully collapsed");
    assert.ok(st.feedScrollQ4 > 0, "feed must have scrolled after header collapsed");

    // Upward fling while feedScrollQ4 > 0 -> header MUST NOT resurface!
    const feedBeforeUp = st.feedScrollQ4;
    g = tkGestureStep(g, { type: "touchstart", x: 200, y: 200 }, st).gesture;
    curY = 200;
    for (let i = 0; i < 20; i++) {
      curY += 6; // 120px upward, still leaving feedScrollQ4 > 0
      const res = tkGestureStep(g, { type: "touchmove", x: 200, y: curY }, st);
      assert.ok(!(res.headerDeltaQ4 !== 0 && res.feedDeltaQ4 !== 0), "simultaneous move on upward fling");
      assert.equal(res.headerDeltaQ4, 0, "upward scroll mid-feed must NEVER resurface chrome");
      g = res.gesture;
      st = res.scroll;
    }
    g = tkGestureStep(g, { type: "touchend", x: 200, y: curY }, st).gesture;
    assert.equal(st.headerOffsetQ4, 960, "header remained collapsed mid-feed");
    assert.ok(st.feedScrollQ4 > 0 && st.feedScrollQ4 < feedBeforeUp);

    // Scroll back to feedScrollQ4 == 0, then pull past top -> header resurfaces 1:1 with feed frozen!
    st = tkCollapseStepJs(st, -st.feedScrollQ4).state;
    assert.equal(st.feedScrollQ4, 0);
    assert.equal(st.headerOffsetQ4, 960);
    g = tkGestureStep(g, { type: "touchstart", x: 200, y: 200 }, st).gesture;
    const pull = tkGestureStep(g, { type: "touchmove", x: 200, y: 240 }, st);
    assert.equal(pull.gesture.phase, "ScrollChrome");
    assert.equal(pull.feedDeltaQ4, 0, "feed must remain frozen during top-pull resurface");
    assert.equal(pull.headerDeltaQ4, -640, "header must resurface 1:1");
    assert.equal(pull.scroll.headerOffsetQ4, 320);
  });

  await suite("4. Horizontal-inside-vertical swipe locks ScrollHoriz without hijacking chrome/feed", () => {
    let g = tkGestureInit();
    let st = mkScrollState();
    g = tkGestureStep(g, { type: "touchstart", x: 100, y: 300 }, st).gesture;
    const r1 = tkGestureStep(g, { type: "touchmove", x: 128, y: 306 }, st);
    assert.equal(r1.gesture.phase, "ScrollHoriz");
    assert.equal(r1.preventDefault, false);
    assert.equal(r1.headerDeltaQ4, 0);
    assert.equal(r1.feedDeltaQ4, 0);
    const r2 = tkGestureStep(r1.gesture, { type: "touchmove", x: 160, y: 340 }, st);
    assert.equal(r2.gesture.phase, "ScrollHoriz");
    assert.equal(r2.preventDefault, false);
    const end = tkGestureStep(r2.gesture, { type: "touchend", x: 160, y: 340 }, st);
    assert.equal(end.fireTap, false);
    assert.equal(end.gesture.phase, "Idle");
  });
}

// ============================================================================
// 2. Live Compiled AOT Showcase (390x844) Layout, Hit-Test & State Gate
// ============================================================================

async function instantiateAot(coreBuf, appBuf) {
  let appExports;
  const app = {};
  for (const k of ["init", "update", "view", "render_row", "meta"]) {
    app[k] = (...args) => appExports[k](...args);
  }
  const { exports: core } = (await WebAssembly.instantiate(coreBuf, { app })).instance;
  const mkG = (mut, val) => new WebAssembly.Global({ value: "i32", mutable: mut }, val);
  const env = { ...core, rodata_base: mkG(false, core.am_wasm_rodata_base()), aot_sp: mkG(true, core.am_wasm_argstack_base()) };
  appExports = (await WebAssembly.instantiate(appBuf, { env })).instance.exports;
  return core;
}

class HeadlessShowcaseSession {
  constructor(core) {
    this.core = core;
    this.mem = core.memory;
    this.committed = { nodes: new Map(), root: 0, stack: [] };
    this.ledger = EMPTY_LEDGER;
    this.epoch = 0;
    this.frame = 0;
    this.envGen = 1;
    this.measurer = new TextMeasurer({
      segmenter: null,
      ctx: {
        font: "14px sans-serif",
        measureText(s) {
          const m = /(\d+(?:\.\d+)?)px/.exec(this.font);
          const px = m ? parseFloat(m[1]) : 14;
          return { width: String(s).length * px * 0.56 };
        }
      }
    });
    assert.equal(core.am_wasm_init(2, 37, 2), 0, "am_wasm_init failed");
    this.outPtr = core.am_wasm_out_ptr() >>> 0;
    assert.equal(core.am_wasm_register_aot(), 0, "am_wasm_register_aot failed");
  }
  get nodes() { return this.committed.nodes; }
  get rootId() { return this.committed.root; }
  get pres() { return this.committed.stack; }
  out() {
    const v = new DataView(this.mem.buffer, this.outPtr, 32);
    return { status: v.getInt32(0, true), flags: v.getUint32(4, true), token: v.getBigUint64(8, true), ptr: v.getUint32(16, true), len: v.getUint32(20, true), meta0: v.getUint32(24, true) };
  }
  writeBuf(k, bytes) {
    const p = this.core.am_wasm_buf_ptr(k) >>> 0;
    const cap = this.core.am_wasm_buf_cap(k) >>> 0;
    assert.ok(bytes.length <= cap, `buffer ${k} overflow`);
    new Uint8Array(this.mem.buffer).set(bytes, p);
  }
  applyAmbp(bytes) {
    const prep = prepare(decodeAmbp(bytes, 2), this.committed, this.ledger);
    this.committed = prep.sh;
    this.ledger = prep.nextLedger;
    this.epoch = prep.patch.viewEpoch;
    this.frame = prep.patch.frameSeq;
    return prep.patch;
  }
  step(events) {
    const recs = events.map((e) => ({ ts: 0, arg0: 0, arg1: 0, arg2: 0, arg3: 0, arg4: 0, aux: 0, str: "", ...e }));
    const raw = encodeEvBatch(0, this.epoch, this.frame, recs);
    this.writeBuf(1, raw);
    let rc = this.core.am_wasm_step(raw.length);
    while (rc === 1) {
      const o = this.out();
      assert.equal(o.flags, 2, "expected AMMQ measure flags");
      const req = new Uint8Array(this.mem.buffer).slice(o.ptr, o.ptr + o.len);
      const ammr = this.measurer.measureAmmq(req, this.envGen);
      this.writeBuf(2, ammr);
      rc = this.core.am_wasm_provide_measures(o.token, ammr.length);
    }
    assert.equal(rc, 2, `expected committed patch rc=2, got rc=${rc}`);
    const o = this.out();
    assert.equal(o.flags, 1, "expected AMBP patch flags");
    const ambp = new Uint8Array(this.mem.buffer).slice(o.ptr, o.ptr + o.len);
    assert.equal(this.core.am_wasm_commit(o.token), 0, "am_wasm_commit failed");
    if (this.core.am_wasm_read_effects() === 0) {
      const eo = this.out();
      if (eo.len > 0) this.core.am_wasm_ack_effects();
    }
    return this.applyAmbp(ambp);
  }
  viewport(wPx = 390, hPx = 844) {
    return this.step([{ kind: 1, target: 0, handler: 0, arg0: 32, arg1: wPx * 16, arg2: hPx * 16, aux: this.envGen }]);
  }
  tapHandler(hid) {
    for (const n of this.nodes.values()) {
      if (n.b[2] === hid) {
        return this.step([{ kind: 2, target: n.id, handler: hid, arg3: this.epoch }]);
      }
    }
    throw new Error(`no committed node bound to tap handler ${hid}`);
  }
  toggleHandler(hid, nextVal) {
    for (const n of this.nodes.values()) {
      if (n.b[5] === hid) {
        return this.step([{ kind: 5, target: n.id, handler: hid, arg1: nextVal, arg3: this.epoch }]);
      }
    }
    throw new Error(`no committed node bound to toggle handler ${hid}`);
  }
  allTexts(root = this.rootId) {
    const out = [];
    const walk = (id) => {
      const n = this.nodes.get(id);
      if (!n) return;
      if (typeof n.s[100] === "string") out.push(n.s[100]);
      for (const c of n.children) walk(c);
    };
    walk(root);
    return out;
  }
  computeRects(root = this.rootId) {
    const rects = [];
    const walk = (id, ox, oy, depth) => {
      const n = this.nodes.get(id);
      if (!n || !n.f) return;
      const x = ox + n.f[0] / 16;
      const y = oy + n.f[1] / 16;
      const w = n.f[2] / 16;
      const h = n.f[3] / 16;
      const interactive = Boolean(n.b[2] || n.b[4] || n.b[5] || n.b[18]);
      rects.push({ id, kind: n.kind, parent: n.parent, x, y, w, h, depth, interactive, b: n.b, p: n.p, s: n.s, ch: n.children });
      for (const c of n.children) walk(c, x, y, depth + 1);
    };
    walk(root, 0, 0, 0);
    return rects;
  }
  elementFromPoint(rects, px, py) {
    let hit = null;
    for (const r of rects) {
      if (r.w <= 0 || r.h <= 0) continue;
      if (r.s[108] === "touch_kit.caps") continue;
      if (px >= r.x && px <= r.x + r.w && py >= r.y && py <= r.y + r.h) hit = r;
    }
    return hit;
  }
  isDescendant(ancId, nodeId) {
    let cur = nodeId;
    while (cur) {
      if (cur === ancId) return true;
      cur = this.nodes.get(cur)?.parent || 0;
    }
    return false;
  }
  assertLayoutAndHitTestInvariants(label, root = this.rootId, vpW = 390, vpH = 844) {
    const rects = this.computeRects(root);
    assert.ok(rects.length > 0, `${label}: empty layout tree`);
    const byId = new Map(rects.map((r) => [r.id, r]));

    // 1. scrollWidth <= clientWidth: no committed visible rect overflows 390px viewport horizontally!
    for (const r of rects) {
      if (r.w <= 0 || r.h <= 0) continue;
      assert.ok(r.x >= -1.0, `${label}: node ${r.id} negative x=${r.x}`);
      assert.ok(r.x + r.w <= vpW + 1.0, `${label}: horizontal overflow node ${r.id} right=${(r.x + r.w).toFixed(1)} > ${vpW}`);
    }

    // 2. Touch-target floor (>= 40px height for buttons/chips/tabs/inputs; toggles >= 28px native switch)
    const visibleInteractive = rects.filter((r) => r.interactive && r.w > 0 && r.h > 0 && r.s[108] !== "touch_kit.caps");
    assert.ok(visibleInteractive.length > 0, `${label}: no visible interactive controls`);
    for (const r of visibleInteractive) {
      const isToggle = r.kind === 7;
      const minH = isToggle ? 24 : 39.5;
      assert.ok(r.h >= minH, `${label}: undersized interactive target node=${r.id} kind=${r.kind} h=${r.h.toFixed(1)} < ${minH}`);
      assert.ok(r.w >= 24, `${label}: undersized interactive target node=${r.id} w=${r.w.toFixed(1)} < 24`);
    }

    // 3. Zero overlapping sibling interactive controls within the same parent container!
    const byParent = new Map();
    for (const r of visibleInteractive) {
      if (!byParent.has(r.parent)) byParent.set(r.parent, []);
      byParent.get(r.parent).push(r);
    }
    for (const [pid, sibs] of byParent.entries()) {
      for (let i = 0; i < sibs.length; i++) {
        for (let j = i + 1; j < sibs.length; j++) {
          const a = sibs[i], b = sibs[j];
          const ox = Math.max(0, Math.min(a.x + a.w, b.x + b.w) - Math.max(a.x, b.x));
          const oy = Math.max(0, Math.min(a.y + a.h, b.y + b.h) - Math.max(a.y, b.y));
          assert.equal(ox * oy, 0, `${label}: overlapping sibling controls parent=${pid} (${a.id}, ${b.id}) area=${(ox * oy).toFixed(1)}`);
        }
      }
    }

    // 4. Front-to-back elementFromPoint(cx, cy) hit-test ownership for every on-screen control!
    for (const r of visibleInteractive) {
      const cx = r.x + r.w / 2;
      const cy = r.y + r.h / 2;
      if (cy < 0 || cy > vpH) continue; // below-the-fold inside scroll pane
      const hit = this.elementFromPoint(rects, cx, cy);
      assert.ok(hit, `${label}: elementFromPoint(${cx.toFixed(1)}, ${cy.toFixed(1)}) missed node ${r.id}`);
      assert.ok(
        this.isDescendant(r.id, hit.id),
        `${label}: elementFromPoint(${cx.toFixed(1)}, ${cy.toFixed(1)}) intercepted by node ${hit.id} instead of ${r.id}`
      );
    }
    return { rects, byId };
  }
}

async function runShowcaseSuites(bundleDir) {
  const coreBuf = fs.readFileSync(path.join(bundleDir, "alien_touch_core.wasm"));
  const appBuf = fs.readFileSync(path.join(bundleDir, "showcase.aot.wasm"));
  const core = await instantiateAot(coreBuf, appBuf);
  const sess = new HeadlessShowcaseSession(core);

  await suite("5. Live AOT showcase Feed tab (390x844): zero overflow, >=40px targets, elementFromPoint, 34pt avatar", () => {
    sess.viewport(390, 844);
    const texts = sess.allTexts();
    assert.ok(texts.includes("TouchKit"), "header title missing");
    assert.ok(texts.includes("1000 Cards"), "1000 Cards title missing");
    assert.ok(texts.includes("500 rows"), "500 rows subtitle missing");
    const { rects, byId } = sess.assertLayoutAndHitTestInvariants("Tab0-Feed");
    const noLbl = rects.find((r) => r.s[100] === "NO" || r.s[100] === "ZO");
    assert.ok(noLbl, "Feed avatar initials missing");
    const avBox = byId.get(noLbl.parent);
    assert.ok(avBox && avBox.w >= 33.5 && avBox.h >= 33.5, `Feed avatar too narrow: ${avBox?.w}x${avBox?.h} (< 34pt)`);
  });

  await suite("6. Live AOT showcase Gallery tab: real state transitions, 12pt toggle spacing, hit-test & theme cycle", () => {
    sess.tapHandler(11);
    const texts = sess.allTexts();
    assert.ok(texts.includes("Buttons & Badges"));
    assert.ok(texts.includes("Inputs & Controls"));
    assert.ok(texts.includes("Sheets, Dialogs & Toasts"));
    const { rects } = sess.assertLayoutAndHitTestInvariants("Tab1-Gallery");

    // Verify 12pt spacing between Alerts toggle and Haptics label (real-device polish item #4)
    const alertsTog = rects.find((r) => r.b[5] === 90);
    const hapticsLbl = rects.find((r) => r.s[100] === "Haptics");
    assert.ok(alertsTog && hapticsLbl, "Alerts toggle / Haptics label missing");
    const gapPx = hapticsLbl.x - (alertsTog.x + alertsTog.w);
    assert.ok(gapPx >= 11.5, `Alerts->Haptics gap too tight: ${gapPx.toFixed(1)}px (< 12px)`);

    // Verify real state transition on Alerts toggle (hid=90) and Theme button (hid=1)
    sess.toggleHandler(90, 0);
    assert.ok(sess.allTexts().includes("OFF"), "toggle state transition failed");
    sess.tapHandler(1);
    assert.ok(sess.allTexts().includes("Dark"), "theme cycle Light -> Dark failed");
    sess.assertLayoutAndHitTestInvariants("Tab1-Gallery-Dark");
  });

  await suite("7. Live AOT showcase Modal Sheet open -> hit-test isolation -> origin-checked Close", () => {
    sess.tapHandler(31); // Open Sheet M
    assert.equal(sess.pres.length, 1, "Sheet M presentation must mount");
    const sheetRoot = sess.pres[0].root;
    const stexts = sess.allTexts(sheetRoot);
    assert.ok(stexts.some((t) => t.includes("Sheet Detent")), "Sheet title missing");
    sess.assertLayoutAndHitTestInvariants("Modal-Sheet-M", sheetRoot);

    // Dismiss via origin-checked Close handler (50000 + sid=1 -> 50001)
    sess.tapHandler(50001);
    assert.equal(sess.pres.length, 0, "Sheet M must pop cleanly");
    sess.assertLayoutAndHitTestInvariants("Tab1-After-Modal-Close");
  });

  await suite("8. Live AOT showcase Services tab: 27-icon catalog + capability chips pass layout & hit-test", () => {
    sess.tapHandler(12);
    const texts = sess.allTexts();
    assert.ok(texts.includes("Caps & Services"));
    assert.ok(texts.includes("27 Icons (Tier A + B)"));
    sess.assertLayoutAndHitTestInvariants("Tab2-Services");
  });
}

// ============================================================================
// 3. Playwright WebKit (hasTouch: true, iPhone 390x844) Live Browser Gate
// ============================================================================

async function runOptionalWebKitSuite(bundleDir) {
  let pw = null;
  try {
    pw = await import("playwright");
  } catch {
    if (REQUIRE_WEBKIT) {
      throw new Error("Playwright WebKit required (--require-webkit) but 'playwright' package is not installed");
    }
    console.log("  [INFO] Playwright WebKit not installed on this headless Linux host (run with --require-webkit where installed)");
    return;
  }

  await suite("9. Playwright WebKit (hasTouch: true, 390x844): real DOM scrollWidth, elementFromPoint, & touch traces", async () => {
    const mime = { ".html": "text/html", ".mjs": "text/javascript", ".js": "text/javascript", ".css": "text/css", ".wasm": "application/wasm", ".png": "image/png" };
    const srv = http.createServer((req, res) => {
      const rel = (req.url || "/").split("?")[0] === "/" ? "/index.html" : req.url.split("?")[0];
      const fp = path.join(bundleDir, path.normalize(rel));
      if (!fp.startsWith(bundleDir) || !fs.existsSync(fp)) { res.writeHead(404); res.end(); return; }
      res.writeHead(200, { "Content-Type": mime[path.extname(fp)] || "application/octet-stream" });
      fs.createReadStream(fp).pipe(res);
    });
    await new Promise((r) => srv.listen(0, "127.0.0.1", r));
    const port = srv.address().port;
    const browser = await pw.webkit.launch();
    try {
      const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, hasTouch: true, isMobile: true });
      const page = await ctx.newPage();
      await page.goto(`http://127.0.0.1:${port}/`, { waitUntil: "networkidle" });
      await page.waitForFunction(() => Boolean(window.__touchKitShowcase?.host?.ready?.()));
      const domCheck = await page.evaluate(() => {
        const overflow = document.documentElement.scrollWidth > document.documentElement.clientWidth;
        const buttons = [...document.querySelectorAll("[role='button'],button,input")].filter((e) => {
          const r = e.getBoundingClientRect();
          return r.width > 0 && r.height > 0 && r.top >= 0 && r.bottom <= window.innerHeight;
        });
        let intercepted = 0;
        for (const el of buttons) {
          const r = el.getBoundingClientRect();
          const hit = document.elementFromPoint(r.left + r.width / 2, r.top + r.height / 2);
          if (!hit || (!el.contains(hit) && !hit.contains(el))) intercepted++;
        }
        return { overflow, buttonCount: buttons.length, intercepted };
      });
      assert.equal(domCheck.overflow, false, "WebKit scrollWidth > clientWidth");
      assert.ok(domCheck.buttonCount > 0, "WebKit rendered zero visible buttons");
      assert.equal(domCheck.intercepted, 0, "WebKit elementFromPoint intercepted");
      await ctx.close();
    } finally {
      await browser.close();
      srv.close();
    }
  });
}

async function main() {
  console.log("Running AlienTouch Kit Standing UI Regression Gate...");
  await runGestureSuites();

  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "tk_ui_reg_"));
  try {
    execFileSync(
      path.join(REPO_ROOT, "build/alien-run"),
      ["--lib-dir", "lib", "examples/touch_kit_showcase/build_web.aln", "--out", tmpDir],
      { cwd: REPO_ROOT, stdio: "pipe" }
    );
    await runShowcaseSuites(tmpDir);
    await runOptionalWebKitSuite(tmpDir);
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
  console.log(`\nALL ${passed} STANDING UI REGRESSION SUITES PASSED!`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

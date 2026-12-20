// tests/web/slice_w_host_shim.mjs -- Thin Node ES-module/FakeDOM/SW command runner for slice_w_host_test.aln.
import { readFileSync } from "node:fs";
import zlib from "node:zlib";
import vm from "node:vm";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const WEB = path.join(ROOT, "ext/touch/web");
const P = { ...(await import(path.join(WEB, "am_web_codec.mjs"))), ...(await import(path.join(ROOT, "tests/web/am_web_ref.mjs"))) };
const N = await import(path.join(WEB, "am_web_native.mjs"));
const M = await import(path.join(WEB, "am_web_measure.mjs"));
const G = await import(path.join(WEB, "am_web_gestures.mjs"));
const R = await import(path.join(WEB, "am_web_reconciler.mjs"));
const H = await import(path.join(WEB, "am_web_host.mjs"));
const D = await import(path.join(WEB, "am_web_dev_client.mjs"));
const A = await import(path.join(WEB, "am_web_anim.mjs"));
const SW_SRC = readFileSync(path.join(WEB, "sw.js"), "utf8");
const toHex = (b) => Buffer.from(b).toString("hex");
const fromHex = (h) => new Uint8Array(Buffer.from(h, "hex"));
const tick = () => new Promise((r) => setTimeout(r, 0));
const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };
const mkMeas = () => new M.TextMeasurer({ ctx: new FakeDoc().createElement("canvas").getContext("2d"), segmenter: fakeSeg });

class FakeEl {
  constructor(doc, tag) {
    Object.assign(this, { ownerDocument: doc, tagName: tag.toUpperCase(), style: {}, children: [], parentNode: null, attrs: {}, dataset: {}, listeners: {}, _text: "", _scrollTop: 0, clientHeight: 0, scrollHeightOverride: null, anims: [], focusN: 0, blurN: 0, rmN: 0 });
  }
  get firstChild() { return this.children[0] || null; }
  get textContent() { return this._text + this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { this.children.forEach((c) => (c.parentNode = null)); this.children = []; this._text = String(v); }
  appendChild(c) { c.remove(); c.parentNode = this; this.children.push(c); return c; }
  insertBefore(c, ref) { if (c === ref) return c; c.remove(); c.parentNode = this; const i = ref ? this.children.indexOf(ref) : -1; if (i < 0) this.children.push(c); else this.children.splice(i, 0, c); return c; }
  replaceChildren(...cs) { this.children.forEach((c) => (c.parentNode = null)); this.children = []; this._text = ""; for (const c of cs) this.appendChild(c); }
  remove() { if (this.parentNode) { this.rmN++; const p = this.parentNode; p.children = p.children.filter((x) => x !== this); this.parentNode = null; } }
  setAttribute(k, v) { this.attrs[k] = String(v); }
  getAttribute(k) { return k in this.attrs ? this.attrs[k] : null; }
  removeAttribute(k) { delete this.attrs[k]; }
  addEventListener(t, f, o) { (this.listeners[t] ||= []).push({ f, o }); }
  dispatch(t, ev = {}) { const e = ev.__raw ? ev : { type: t, isTrusted: true, eventPhase: 2, preventDefault() { this.defaultPrevented = true; }, stopPropagation() { this.stopped = true; }, ...ev }; for (const l of this.listeners[t] || []) l.f(e); return e; }
  getBoundingClientRect() { return { left: 0, top: 0, width: 0, height: 0 }; }
  get scrollHeight() { return this.scrollHeightOverride ?? (parseFloat(this.children[0]?.style.height) || 0); }
  get scrollTop() { return this._scrollTop; }
  set scrollTop(v) { this._scrollTop = Math.max(0, Math.min(v, Math.max(0, this.scrollHeight - this.clientHeight))); }
  animate(frames, opts) { const a = { frames, opts, playState: "running", cancel() { this.playState = "idle"; } }; this.anims.push(a); return a; }
  setPointerCapture(id) { this.captured = id; }
  click() { this.ownerDocument.clicked.push(this); }
  focus() { this.focusN++; }
  blur() { this.blurN++; }
  getContext() { return { font: "", measureText: (s) => ({ width: [...s].length * 8 }) }; }
}
class FakeDoc {
  constructor() { this.clicked = []; this.body = new FakeEl(this, "body"); this.documentElement = new FakeEl(this, "html"); this.activeElement = null; }
  createElement(t) { return new FakeEl(this, t); }
  getElementById() { return null; }
}
const mkTimers = () => {
  let now = 0, id = 0;
  const t = { list: [], now: () => now, setTimeout(f, ms) { t.list.push({ id: ++id, at: now + ms, f }); return id; }, clearTimeout(i) { t.list = t.list.filter((x) => x.id !== i); },
    advance(ms) { now += ms; for (;;) { const due = t.list.filter((x) => x.at <= now).sort((a, b) => a.at - b.at)[0]; if (!due) break; t.clearTimeout(due.id); due.f(); } } };
  return t;
};
const decodeBatch = (b) => {
  const v = new DataView(b.buffer, b.byteOffset, b.length), n = v.getUint32(16, true), recs = [];
  let off = 20;
  for (let i = 0; i < n; i++) { const d = P.decodeEv(b, 2, off); if (d.status) throw new Error("bad AMEV " + d.status); recs.push(d.rec); off = d.next; }
  if (off !== b.length) throw new Error("AMEV len");
  return { flags: v.getUint16(6, true), epoch: v.getUint32(8, true), seq: v.getUint32(12, true), recs };
};
const OUT = 64, BUF = [1024, 16384, 90000], CAP = [8192, 65536, 16384], DATA = 131072;
class FakeCore {
  constructor() {
    this.memory = new WebAssembly.Memory({ initial: 8 });
    Object.assign(this, { calls: [], st: 0, gen: 7, tok: 0n, view: 0, code: 1, seq: 0, unacked: null, staged: null, batches: [], ammrs: [], responses: [], recoverySpecs: [], aborts: [], commitScript: [], readScript: [], ackScript: [], trap: null, hasTree: false, failReadAt: 0, readN: 0 });
    const ex = { memory: this.memory };
    for (const n of H.WASM_EXPORTS) ex[n] = (...a) => {
      this.calls.push(n);
      if (this.trap && this.trap.name === n) throw new (this.trap.type === "RangeError" ? RangeError : WebAssembly.RuntimeError)("trap");
      return this[n.slice(8)](...a);
    };
    this.exports = ex;
  }
  u8() { return new Uint8Array(this.memory.buffer); }
  setOut(o) { const v = new DataView(this.memory.buffer, OUT, 32); v.setInt32(0, o.status | 0, true); v.setUint32(4, o.flags | 0, true); v.setBigUint64(8, BigInt(o.token || 0), true); v.setUint32(16, o.ptr | 0, true); v.setUint32(20, o.len | 0, true); v.setUint32(24, o.meta0 | 0, true); v.setUint32(28, o.meta1 | 0, true); }
  data(b) { this.u8().set(b, DATA); return { ptr: DATA, len: b.length }; }
  stage(spec) {
    if (spec.rc !== undefined && !spec.patch && !spec.measure) { this.setOut({}); return spec.rc; }
    this.tok += 1n;
    if (spec.measure) { this.st = 3; this.pendingThen = spec.then; this.setOut({ status: spec.outStatus ?? 1, flags: 2, token: this.tok, ...this.data(spec.measure), meta0: spec.envGen ?? 1 }); return 1; }
    this.st = 4; this.staged = spec; this.setOut({ status: spec.outStatus ?? 2, flags: 1, token: this.tok, ...this.data(spec.patch) }); return 2;
  }
  init(p, pol, tier) { if (this.st) return -21; if (p > 2 || tier > 2) return -1; this.st = 1; this.prof = [p, pol, tier]; this.setOut({}); return 0; }
  destroy() { this.st = 0; this.gen++; this.destroyed = (this.destroyed || 0) + 1; this.setOut({}); }
  turn_state() { return this.st; }
  instance_gen() { return this.gen; }
  out_ptr() { return OUT; }
  buf_ptr(k) { return BUF[k]; }
  buf_cap(k) { return CAP[k]; }
  load_bytecode(n) { if (this.st !== 1) return -21; this.bc = this.u8().slice(BUF[0], BUF[0] + n); this.st = 2; this.setOut({}); return 0; }
  step(n) { if (this.st !== 2) return this.st > 2 ? -16 : -1; if (this.unacked) return -17; const d = decodeBatch(this.u8().slice(BUF[1], BUF[1] + n)); this.batches.push(d); const r = this.responses.shift(); return this.stage(r ? (typeof r === "function" ? r() : r) : { rc: 0 }); }
  provide_measures(tok, n) { if (this.st !== 3 || tok !== this.tok) return -1; this.ammrs.push(toHex(this.u8().slice(BUF[2], BUF[2] + n))); return this.stage(this.pendingThen); }
  commit(tok) { if (this.commitScript.length) { const c = this.commitScript.shift(); if (c.rc) { if (c.state !== undefined) this.st = c.state; return c.rc; } } if (this.st !== 4 || tok !== this.tok) return -1; const v = new DataView(this.staged.patch.buffer, this.staged.patch.byteOffset); this.view = v.getUint32(8, true); this.seq = v.getUint32(12, true); this.st = 2; this.hasTree = true; if (this.staged.effects) this.unacked = this.staged.effects; this.setOut({}); return 0; }
  abort(tok, reason) { if ((this.st !== 3 && this.st !== 4) || tok !== this.tok) return -1; this.aborts.push(reason); this.st = 2; this.setOut({}); return 0; }
  emit_recovery_reset() { if (this.st !== 2) return -16; if (!this.hasTree) return -1; this.recoveries = (this.recoveries || 0) + 1; const s = this.recoverySpecs.shift(); return s ? this.stage(s) : -1; }
  read_effects() { if (this.failReadAt && ++this.readN === this.failReadAt) return -16; const s = this.readScript.shift(); if (s) { this.setOut(s.out || {}); return s.rc | 0; } if (this.unacked) { this.setOut({ flags: 4, ...this.data(this.unacked), meta0: this.code }); return 0; } this.setOut({}); return 0; }
  ack_effects() { const s = this.ackScript.shift(); if (s) { if (s.clears) this.unacked = null; return s.rc; } this.unacked = null; this.setOut({}); return 0; }
  committed_view_epoch() { return this.view; }
  committed_code_epoch() { return this.code; }
  committed_frame_seq() { return this.seq; }
}
const specFrom = (s, host) => {
  if (!s) return { rc: 0 };
  const mk = () => {
    if (s.pushQueue) host.queue.push(s.pushQueue);
    const o = {};
    if (s.rc !== undefined) o.rc = s.rc;
    if (s.patch) o.patch = fromHex(s.patch);
    if (s.effects) o.effects = fromHex(s.effects);
    if (s.measure) o.measure = fromHex(s.measure);
    if (s.thenPatch) o.then = { patch: fromHex(s.thenPatch) };
    if (s.envGen !== undefined) o.envGen = s.envGen;
    if (s.outStatus !== undefined) o.outStatus = s.outStatus;
    return o;
  };
  return s.pushQueue ? mk : mk();
};

let hr = null, mh = null, dev = null, swW = null, swMap = {}, swInstP = null, swRel = null, swDelOrder = [];
const snapEl = (rec) => {
  const o = {};
  for (const [id, r] of rec.els.entries()) {
    const e = r.el;
    o[id] = { tag: e.tagName, text: e.textContent, style: e.style, attrs: e.attrs, ds: e.dataset, val: e.value, type: e.type, ekh: e.enterKeyHint, im: e.inputMode, dec: e.decoding, focusN: e.focusN, blurN: e.blurN, rmN: e.rmN, cap: e.captured, kids: e.children.length, boxKids: r.box ? r.box.children.map((x) => Number(x.dataset.amId)) : [], st: e.scrollTop, anims: e.anims.map((a) => ({ ps: a.playState, dur: a.opts?.duration, ease: a.opts?.easing, f0: a.frames[0], f1: a.frames[1] })), animNull: r.anim === null && r.anim2 === null, trackH: r.track?.style.height, trackOv: r.track?.style.overflow, winTx: r.win?.style.transform, winKids: r.win ? r.win.children.map((x) => Number(x.dataset.amId)) : [], natMount: r.nat?.mount, natAborted: r.nat?.scope?.signal.aborted, amGSize: e.amG?.size ?? 0, bKeys: Object.keys(rec.committed.nodes.get(id)?.b || {}) };
  }
  return o;
};

async function runHostOp(c) {
  if (c.op === "h_new") {
    const core = new FakeCore(), doc = new FakeDoc(), mount = doc.createElement("div"), timers = mkTimers(), rafs = [], faults = [], shared = [], logs = [], natLog = [];
    const nav = { userActivation: { isActive: c.active ?? true }, ...(c.share ? { share: async (o) => shared.push(o) } : {}) };
    const win = { devicePixelRatio: 2, innerWidth: 400, innerHeight: 800, matchMedia: () => ({ matches: false, addEventListener() {} }), getComputedStyle: () => ({}) };
    let registry;
    if (c.reg) {
      registry = new N.AlienWebNativeRegistry();
      registry.registerView("alienpic.world_card", { create(kind, ctx) { natLog.push("create:" + kind); hr.natCtx = ctx; if (c.reg.failCreate) throw new Error("failCreate"); return { el: new FakeDoc().createElement("div"), updateConfig(cfg) { natLog.push("cfg:" + cfg); if (c.reg.failCfg && cfg === c.reg.failCfg) throw new Error("failCfg"); }, setFrame(w, h) { natLog.push(`frame:${w}x${h}`); }, destroy() { natLog.push("destroy"); } }; } });
    }
    const effects = c.logEff ? { 2: (p) => logs.push(Buffer.from(p).toString()) } : undefined;
    const host = new H.AlienWebHost({ wasm: { exports: core.exports }, doc, win, mount, navigator: nav, now: timers.now, timers, raf: (f) => rafs.push(f), onFault: (r) => faults.push(r), registry, effects, measurer: mkMeas() });
    hr = { core, doc, mount, host, timers, rafs, faults, shared, logs, natLog, natCtx: null, savedCancelQ: null, lastEv: null };
    if (c.boot) { core.responses.push(specFrom({ patch: c.tree, effects: c.effects0 }, host)); const rc = host.start(new Uint8Array([0x41, 0x4d, 0x42, 0x43])); await tick(); return { rc, state: host.state }; }
    return { ok: true };
  }
  if (c.op === "h_cfg") {
    const { core, host } = hr;
    if (c.responses) for (const s of c.responses) core.responses.push(specFrom(s, host));
    if (c.recovery) for (const s of c.recovery) core.recoverySpecs.push(specFrom(s, host));
    if (c.commitScript) core.commitScript.push(...c.commitScript);
    if (c.readScript) core.readScript.push(...c.readScript);
    if (c.ackScript) core.ackScript.push(...c.ackScript);
    if (c.trap) core.trap = c.trap;
    if (c.failReadAt) core.failReadAt = c.failReadAt;
    if (c.failApplyAt) { const orig = host.rec.apply.bind(host.rec); let n = 0; host.rec.apply = (...a) => { if (++n === c.failApplyAt) throw new Error("failApply"); return orig(...a); }; }
    if (c.failApplyAfter) { const orig = host.rec.apply.bind(host.rec); let n = 0; host.rec.apply = (...a) => { const r = orig(...a); if (++n === c.failApplyAfter) throw new Error("failApply"); return r; }; }
    if (c.failCancelQ) { hr.savedCancelQ = host.cancelQ; host.cancelQ = { length: 0, concat() { throw new Error("OOM"); }, splice: () => [] }; }
    if (c.restoreCancelQ && hr.savedCancelQ) host.cancelQ = hr.savedCancelQ;
    if (c.attachHotReload) { core.exports.am_wasm_hot_reload = (bc, vp) => { core.calls.push("am_wasm_hot_reload"); return core.stage({ patch: fromHex(c.attachHotReload) }); }; host.x = core.exports; }
    if (c.attachReplayTrap) { core.exports.am_wasm_tape_replay_reload = () => { core.calls.push("am_wasm_tape_replay_reload"); core.setOut({ status: -3, meta0: 2, meta1: 3 }); return -3; }; host.x = core.exports; }
    return { ok: true };
  }
  if (c.op === "h_act") {
    const { core, host, timers, rafs, mount } = hr, rets = [];
    for (const a of c.acts) {
      if (a.k === "start") rets.push(host.start(new Uint8Array(4)));
      else if (a.k === "tick") await tick();
      else if (a.k === "raf") { const fs = rafs.splice(0); fs.forEach((f) => f()); }
      else if (a.k === "adv") timers.advance(a.ms);
      else if (a.k === "enq") host.enqueue(a.ev);
      else if (a.k === "direct") host.emitDirect(a.ev, a.domEv ?? null);
      else if (a.k === "cont") host.emitContinuous(a.ev);
      else if (a.k === "gest") host.gesture(a.id, a.gk, a.on);
      else if (a.k === "disp") {
        const el = a.id === "mount" ? mount : host.rec.els.get(a.id).el;
        let ev = a.reuse ? hr.lastEv : { ...(a.ev || {}) };
        if (a.stopProp && !a.reuse) ev.stopPropagation = function () { this.stopped = true; };
        if (a.natBtn) { const b = { tagName: "BUTTON", parentNode: el }; ev = { ...ev, target: { tagName: "SPAN", parentNode: b } }; }
        const res = el.dispatch(a.t, ev);
        if (a.save) { res.__raw = true; hr.lastEv = res; }
        rets.push({ dp: !!res.defaultPrevented, stp: !!res.stopped, tapH: res.__amTapHandled ?? 0 });
      } else if (a.k === "disp_bubble_pd") {
        const e1 = host.rec.els.get(a.id1).el, e2 = host.rec.els.get(a.id2).el;
        const evB = { type: "pointerdown", ...(a.ev || {}) };
        for (const l of e1.listeners.pointerdown || []) l.f(evB);
        for (const l of e2.listeners.pointerdown || []) l.f(evB);
      } else if (a.k === "nat_btn_flow") {
        const b2 = host.rec.els.get(a.id).el, nb = { tagName: "BUTTON", parentNode: b2 }, ns = { tagName: "SPAN", parentNode: nb };
        mount.dispatch("pointerdown", { pointerType: "touch", target: ns, clientX: 40, clientY: 40 });
        const from = core.batches.length;
        b2.dispatch("pointerdown", { pointerType: "touch", pointerId: 13, isPrimary: true, target: ns, clientX: 40, clientY: 40 });
        b2.dispatch("pointerup", { pointerType: "touch", pointerId: 13, isPrimary: true, target: ns, clientX: 40, clientY: 40 });
        const nc = mount.dispatch("click", { isTrusted: true, detail: 1, target: ns, clientX: 40, clientY: 40 });
        b2.dispatch("click", { isTrusted: true, detail: 1, target: ns, clientX: 40, clientY: 40 });
        rets.push({ dp: !!nc.defaultPrevented, nEv: core.batches.slice(from).flatMap((b) => b.recs).length });
      } else if (a.k === "prep_ambp_bin") {
        try { R.prepare(P.decodeAmbp(fromHex(a.hex), 2), a.empty ? R.emptyShadow() : host.rec.committed); rets.push({ ok: true, inv: false }); }
        catch (e) { rets.push({ ok: false, inv: e instanceof P.AmInvalid, msg: e.message }); }
      } else if (a.k === "set_el") {
        const el = host.rec.els.get(a.id).el;
        if (a.clientH !== undefined) el.clientHeight = a.clientH;
        if (a.scrollH !== undefined) el.scrollHeightOverride = a.scrollH;
        if (a.scrollTop !== undefined) el._scrollTop = a.scrollTop;
        if (a.val !== undefined) el.value = a.val;
        if (a.amRev !== undefined) el.amRev = a.amRev;
      } else if (a.k === "set_scroll") host.rec.setScroll(host.rec.els.get(a.id), a.y, a.jump);
      else if (a.k === "unbind") host.rec.gestures.sync(host.rec.els.get(a.id).el, a.id, {});
      else if (a.k === "reset_g") host.gestures.reset();
      else if (a.k === "vp") { if (a.incEnv) host.envGen++; host.viewport(); }
      else if (a.k === "destroy") { if (a.ac) host.ac = new AbortController(); host.destroy(); rets.push({ acAb: host.ac?.signal.aborted, qLen: host.queue.length }); }
      else if (a.k === "busy") host.busy = a.v;
      else if (a.k === "hr") rets.push(D.hotReload(host, new Uint8Array(a.n)));
      else if (a.k === "replay") rets.push({ rc: D.hotReloadReplayTape(host, new Uint8Array(4)), failTurn: host.devReplayFailedTurn, meta1: new DataView(core.memory.buffer, OUT, 32).getUint32(28, true) });
      else if (a.k === "nat_emit") rets.push(hr.natCtx.emitEvent(a.code, a.a1, a.a2, a.str, null));
      else if (a.k === "guard_turn") host.guard(() => host.turn([a.ev], null));
      else if (a.k === "lifecycle") rets.push(host.lifecycle(a.v));
      else if (a.k === "prep_pub") { try { const p = R.prepare(a.patch, a.empty ? R.emptyShadow() : host.rec.committed, []); if (a.pub) host.rec.publish(p); rets.push({ ok: true, root: p.sh.root }); } catch (e) { rets.push({ ok: false, inv: e instanceof P.AmInvalid, msg: e.message }); } }
      else if (a.k === "wave26d_form") {
        const doc = new FakeDoc(), mt = doc.createElement("div"), recs = [];
        const gc = new G.GestureController({ mount: mt, bound: (_id, k) => (k === 4 ? 7 : 0), epoch: () => 1, emitDirect: (r) => recs.push(r) }, { now: () => 1 });
        const rec = new R.Reconciler({ doc, mount: mt, gestures: gc, measurer: { planFor: () => ({ lines: [""], lineH: 20 }), unpin: () => {} }, cb: { modalChanged() {}, now: () => 1 } });
        const tf = (it, rk, fc, txt) => [{ op: 1, id: 1, kind: 6 }, { op: 2, id: 1 }, { op: 11, id: 1, ev: 4, handler: 7 }, { op: 8, id: 1, prop: 30, val: it }, { op: 8, id: 1, prop: 31, val: rk }, { op: 8, id: 1, prop: 32, val: fc }, { op: 9, id: 1, prop: 100, str: txt }, { op: 12, id: 1, x: 0, y: 0, w: 3200, h: 640 }];
        rec.publish(R.prepare({ reset: true, viewEpoch: 1, frameSeq: 1, ops: tf(4, 4, 1, "init") }, R.emptyShadow()));
        const el = rec.els.get(1).el; let fn = 0, bn = 0; el.focus = () => fn++; el.blur = () => bn++;
        const s1 = { type: el.type, ekh: el.enterKeyHint, val: el.value };
        rec.publish(R.prepare({ reset: false, viewEpoch: 1, frameSeq: 2, ops: [{ op: 8, id: 1, prop: 30, val: 2 }, { op: 8, id: 1, prop: 32, val: 0 }] }, rec.committed));
        const s2 = { type: el.type, im: el.inputMode, bn };
        rec.publish(R.prepare({ reset: false, viewEpoch: 1, frameSeq: 3, ops: [{ op: 8, id: 1, prop: 32, val: 1 }] }, rec.committed));
        const s3 = { fn };
        el.value = "nihon"; el.dispatch("compositionstart"); el.dispatch("input");
        const nMid = recs.length;
        rec.publish(R.prepare({ reset: false, viewEpoch: 1, frameSeq: 4, ops: [{ op: 9, id: 1, prop: 100, str: "clobber" }] }, rec.committed));
        const vMid = el.value;
        el.value = "\u65E5\u672C"; el.dispatch("compositionend");
        const nEnd = recs.length, sEnd = recs[0]?.str ?? "";
        el.dispatch("compositionstart");
        rec.publish(R.prepare({ reset: false, viewEpoch: 1, frameSeq: 5, ops: [{ op: 8, id: 1, prop: 30, val: 1 }] }, rec.committed));
        const tEmail = el.type; el.value = "a@b.c"; el.dispatch("input");
        rets.push({ s1, s2, s3, nMid, vMid, nEnd, sEnd, tEmail, nRes: recs.length });
      }
    }
    return { rets };
  }
  if (c.op === "h_snap") {
    const { core, host, faults, shared, logs, natLog, mount } = hr;
    return structuredClone({ state: host.state, applied: host.applied, hasTree: host.hasTree, prof: core.prof, faults, calls: core.calls, batches: core.batches, ammrs: core.ammrs, aborts: core.aborts, recoveries: core.recoveries ?? 0, destroyed: core.destroyed ?? 0, shared: shared.length, logs, natLog, fifoLen: host.fifo.length, preReset: host.preReset, ledger: host.ledger, ledgerFrozen: Object.isFrozen(host.ledger), cancelQLen: host.cancelQ.length, qLen: host.queue.length, alertRole: host.rec.main.children[0]?.attrs?.role ?? "", main0Id: Number(host.rec.main.children[0]?.dataset?.amId || 0), mountTapHL: mount.style.webkitTapHighlightColor, layers: host.rec.layers.map((l) => ({ role: l.attrs.role, ovY: l.style.overflowY, bot: l.style.bottom, h: l.style.height, tx: l.dataset.amTx, cls: l.className })), els: snapEl(host.rec) });
  }
}

async function runModalOp(c) {
  if (c.op === "mh_new") {
    const h = { entries: c.entries ? c.entries.map((s) => ({ state: s })) : [{ state: null }], i: c.i ?? 0, pending: [], log: [] };
    Object.defineProperty(h, "state", { get: () => h.entries[h.i].state });
    Object.assign(h, { pushState(s) { h.entries.splice(h.i + 1); h.entries.push({ state: s }); h.i++; h.log.push("push"); }, replaceState(s) { h.entries[h.i] = { state: s }; h.log.push("replace"); }, back() { h.log.push("back"); h.pending.push(-1); }, settle(m) { while (h.pending.length) { h.i = Math.max(0, Math.min(h.entries.length - 1, h.i + h.pending.shift())); m.pop({ state: h.state }); } } });
    const m = { count: c.count ?? 0, pops: 0 };
    const inst = new R.ModalHistory(h, c.hostId || "H1", () => m.count, (done) => { m.pops++; if (!c.declines) m.count = Math.max(0, m.count - 1); done(); });
    if (c.cleanup) inst.cleanup = true;
    if (c.active) inst.active = c.active;
    mh = { h, m, inst };
    return { ok: true };
  }
  const { h, m, inst } = mh;
  for (const a of c.acts || []) {
    if (a.k === "resume") inst.resume();
    else if (a.k === "set") { const p = m.count; m.count = a.n; inst.changed(p, a.n); }
    else if (a.k === "back") h.back();
    else if (a.k === "settle") h.settle(inst);
    else if (a.k === "pop") { if (a.i !== undefined) { h.i = a.i; h.pending = []; } inst.pop({ state: h.state }); }
    else if (a.k === "dispose") inst.dispose();
  }
  return structuredClone({ entries: h.entries.map((e) => e.state), i: h.i, state: h.state, log: h.log, active: inst.active, cleanup: inst.cleanup, pops: m.pops, count: m.count });
}

function runDevOp(c) {
  if (c.op === "dev_new") {
    const socks = [], timers = mkTimers(), applied = [], calls = [], errs = [], outBuf = new DataView(new ArrayBuffer(32));
    class WS { constructor(url, proto) { Object.assign(this, { url, proto, sent: [], closed: false }); socks.push(this); } send(b) { this.sent.push(toHex(b)); } close() { this.closed = true; } }
    const fn = () => {}, st = { tape: 0, rc: 2, meta1: 0, write: true, queued: null };
    let host;
    if (c.mode === "keyed") {
      host = { x: { am_wasm_hot_reload: fn, am_wasm_hot_reload_live: fn, am_wasm_apply_delta: fn, am_wasm_tape_count: fn }, state: "READY", busy: false, guard: (f) => f(), drain() {}, pump: (rc) => rc, transact() {}, out: () => ({}), onDevError: (e) => errs.push(Number(e.seq)),
        write: (k, b) => { if (k === 1) host.base = Array.from(b.subarray(0, b.length - host.dlen)); return true; }, span: () => Uint8Array.from([...host.base, host.dlen]),
        call: (n, a) => { if (n === "am_wasm_apply_delta") { calls.push(`delta:${host.base.join(".")}`); return 0; } if (n !== "am_wasm_tape_count") calls.push(`${n.replace("am_wasm_", "")}:${a}`); return 0; } };
    } else if (c.mode === "replay") {
      host = { x: { am_wasm_hot_reload: fn, am_wasm_hot_reload_live: fn, am_wasm_apply_delta: fn, am_wasm_tape_start: fn, am_wasm_tape_stop: fn, am_wasm_tape_count: fn, am_wasm_tape_replay_reload: fn }, state: "READY", busy: false, guard: (f) => f(), drain() {}, pump: (rc) => rc, transact() { calls.push("transact"); },
        write: (k, b) => { calls.push(`write${k}:${b.length}`); return true; }, out: () => ({ status: 0 }), span: () => new Uint8Array([7, 7, 7]),
        call: (n, ...a) => { calls.push([n.replace("am_wasm_", ""), ...a].join(":")); if (n === "am_wasm_tape_count") return st.tape; if (n === "am_wasm_tape_start") { st.tape = 0; return 0; } if (n === "am_wasm_tape_stop" || n === "am_wasm_apply_delta") return 0; if (n === "am_wasm_tape_replay_reload" && host.mem) new DataView(host.mem.buffer).setUint32(28, st.meta1, true); return st.rc; } };
    } else if (c.mode === "refusal") {
      host = { x: { am_wasm_tape_replay_reload: fn, am_wasm_tape_count: fn, am_wasm_hot_reload_live: fn }, state: "READY", busy: false, mem: { buffer: outBuf.buffer }, outPtr: 0, guard: (f) => f(),
        pump: (rc) => (c.pumpRefuse && rc === 1 ? -1 : rc), drain() { if (st.queued !== null) outBuf.setUint32(28, st.queued, true); }, transact() {}, write: () => st.write,
        call: (n) => { calls.push(n); if (n === "am_wasm_tape_count") return st.tape; if (n === "am_wasm_tape_replay_reload" && st.meta1 !== null && st.meta1 !== 0) outBuf.setUint32(28, st.meta1, true); return st.rc; } };
      dev = { c: null, socks, timers, applied, calls, errs, host, st, outBuf };
      return { ok: true };
    } else {
      host = c.noHr ? { x: {}, state: "READY" } : { x: { am_wasm_hot_reload: fn }, state: "READY", busy: false, guard: (f) => f(), write: () => true, drain() {}, pump: (rc) => rc, call: (_n, len) => { applied.push(len); return 0; }, transact() {} };
    }
    const doc = { body: { appendChild() {} }, createElement: () => ({ style: {}, setAttribute() {} }), getElementById: (id) => (id === "aw-dev-cfg" && c.cfg !== null ? { textContent: JSON.stringify(c.cfg ?? { path: "/__alien_dev/ws" }) } : null) };
    const win = { location: { hostname: c.hostname ?? "127.0.0.1", search: c.search ?? "?dev=1", protocol: "http:", host: "127.0.0.1:8080" }, document: doc, setTimeout: timers.setTimeout, ...(c.ncHex ? { crypto: { getRandomValues: (b) => { b.set(fromHex(c.ncHex)); return b; } } } : {}) };
    const client = D.connectDevClient({ host, win, WS, bc: c.bcHex ? fromHex(c.bcHex) : undefined, amdvKey: c.amdvKey });
    dev = { c: client, socks, timers, applied, calls, errs, host, st, outBuf };
    return { connected: client !== null, socks: socks.map((s) => ({ url: s.url, proto: s.proto, bt: s.binaryType })) };
  }
  const { c: cl, socks, timers, applied, calls, errs, host, st, outBuf } = dev, rets = [];
  for (const a of c.acts || []) {
    const s = socks[a.si ?? socks.length - 1];
    if (a.k === "json") s.onmessage({ data: JSON.stringify(a.v) });
    else if (a.k === "bin") s.onmessage({ data: fromHex(a.hex).slice().buffer });
    else if (a.k === "open") s.onopen();
    else if (a.k === "close_sock") s.onclose();
    else if (a.k === "adv") timers.advance(a.ms);
    else if (a.k === "reconn") { const ts = timers.list.filter((x) => x.f.name === "open"); if (ts.length !== 1) throw new Error("reconn count " + ts.length); timers.clearTimeout(ts[0].id); ts[0].f(); rets.push(ts[0].at - timers.now()); }
    else if (a.k === "busy") host.busy = a.v;
    else if (a.k === "dlen") host.dlen = a.v;
    else if (a.k === "state") host.state = a.v;
    else if (a.k === "no_x") host.x = {};
    else if (a.k === "restore_x") host.x = { am_wasm_tape_replay_reload: () => {} };
    else if (a.k === "set_st") Object.assign(st, a.v);
    else if (a.k === "set_mem") { host.mem = { buffer: new Uint8Array(32).buffer }; host.outPtr = 0; }
    else if (a.k === "close_cl") cl.close();
    else if (a.k === "replay") rets.push({ rc: D.hotReloadReplayTape(host, new Uint8Array(1)), ft: host.devReplayFailedTurn, m1: outBuf.getUint32(28, true) });
    else if (a.k === "disp_replay") rets.push({ rc: D.dispatchReplay(host, new Uint8Array(1)), ft: host.devReplayFailedTurn });
    else if (a.k === "h_fn") rets.push(a.fn === "delta" ? host.applyDeltaAmdp(new Uint8Array(1), new Uint8Array(1)) : host[a.fn]());
    else if (a.k === "drain_calls") rets.push(calls.splice(0));
  }
  const stO = cl ? { rev: cl.state.lastAppliedRev, diag: cl.state.diagError, qLen: cl.state.queue?.length ?? 0, lastSeq: cl.state.lastAppliedAmdvSeq !== undefined ? `${cl.state.lastAppliedAmdvSeq}n` : null, hiSeq: cl.state.highestSeenAmdvSeq !== undefined ? `${cl.state.highestSeenAmdvSeq}n` : null, sid: cl.state.amdvSid ? toHex(cl.state.amdvSid) : null, session: cl.state.sessionId, lastBc: cl.state.lastBc ? Array.from(cl.state.lastBc) : null } : null;
  return structuredClone({ rets, applied, calls, errs, timersLen: timers.list.length, devReplayFailedTurn: host.devReplayFailedTurn, hostFns: Object.keys(host).filter((k) => typeof host[k] === "function"), socks: socks.map((s) => ({ sent: s.sent, closed: s.closed })), st: stO });
}

async function runSwOp(c) {
  const SCOPE = "https://ex.test/alienpic/";
  if (c.op === "sw_world") {
    const w = { now: 1e12, stores: new Map(), matchCalls: [], deletes: [], puts: [], net: new Map(), offline: false, clients: [], updates: 0, tail: Promise.resolve(), netHook: null };
    class Cache { constructor() { this.m = new Map(); } async match(k) { const r = this.m.get(typeof k === "string" ? k : k.url); return r ? r.clone() : undefined; } async put(k, res) { const key = typeof k === "string" ? k : k.url; w.puts.push(key); this.m.set(key, new Response(await res.arrayBuffer(), { headers: res.headers })); } }
    w.caches = { async open(n) { if (!w.stores.has(n)) w.stores.set(n, new Cache()); return w.stores.get(n); }, async has(n) { return w.stores.has(n); }, async delete(n) { w.deletes.push(n); return w.stores.delete(n); }, async keys() { return [...w.stores.keys()]; }, async match(k, o) { w.matchCalls.push(o?.cacheName); if (!o?.cacheName) throw new Error("global match"); const ca = w.stores.get(o.cacheName); return ca ? ca.match(k) : undefined; } };
    w.locks = { request(_name, fn) { const p = w.tail.then(() => fn()); w.tail = p.catch(() => {}); return p; } };
    w.fetch = async (req) => { const url = typeof req === "string" ? req : req.url; if (w.offline) throw new TypeError("offline"); const body = w.net.get(url); if (w.netHook) await w.netHook(url); return body === undefined ? new Response("", { status: 404 }) : new Response(body, { headers: { "content-type": "text/plain" } }); };
    w.state = async () => { const ca = w.stores.get("alienpic-pins"); const r = ca && (await ca.match(SCOPE + "__sw_state.json")); return r ? r.json() : null; };
    swW = w; swMap = {}; swInstP = null; swRel = null; swDelOrder = [];
    return { ok: true };
  }
  const w = swW, mkW = (id, gen, manifest) => {
    const ls = {}, reg = { scope: SCOPE, installing: null, waiting: null, update: async () => { w.updates++; } };
    class FakeDate extends Date { static now() { return w.now; } }
    const ctx = vm.createContext({ caches: w.caches, navigator: { locks: w.locks }, crypto: globalThis.crypto, Response, Request, URL, TextDecoder, console, fetch: w.fetch, Date: FakeDate, __ALIEN_RELEASE__: manifest, registration: reg, clients: { matchAll: async () => w.clients.map((cid) => ({ id: cid })) }, addEventListener: (t, f) => (ls[t] = f), skipWaiting: () => { ctx.skipped = true; } });
    ctx.self = ctx; vm.runInContext(SW_SRC, ctx, { filename: "sw.js" });
    const run = async (t, ev) => { let p; ls[t]({ ...ev, waitUntil: (x) => (p = x), respondWith: (x) => (p = x) }); return p ? await p : undefined; };
    const sw = { ctx, reg, gen, install: () => run("install", {}), activate: () => run("activate", {}), nav: (cid, q = "") => run("fetch", { request: { url: SCOPE + q, method: "GET", mode: "navigate" }, resultingClientId: cid, clientId: "" }), get: (rel, cid) => run("fetch", { request: { url: SCOPE + rel.slice(2), method: "GET", mode: "cors" }, clientId: cid }), msg: (data, sid) => run("message", { data, source: { id: sid } }) };
    swMap[id] = sw; return sw;
  };
  const rtxt = async (r) => (r ? [r.status, await r.text()] : [0, ""]);
  const rets = [];
  for (const a of c.acts || []) {
    if (a.k === "pub") { for (const [rel, b] of Object.entries(a.files)) w.net.set(SCOPE + rel.slice(2), b); }
    else if (a.k === "mk") mkW(a.id, a.gen, a.manifest);
    else if (a.k === "deploy") { for (const [rel, b] of Object.entries(a.files)) w.net.set(SCOPE + rel.slice(2), b); const sw = mkW(a.id, a.gen, a.manifest); if (a.prev) swMap[a.prev].reg.waiting = {}; sw.reg.installing = {}; await sw.install(); sw.reg.installing = null; if (a.prev) swMap[a.prev].reg.waiting = null; await sw.activate(); }
    else if (a.k === "reg") { const r = swMap[a.id].reg; if ("inst" in a) r.installing = a.inst ? {} : null; if ("wait" in a) r.waiting = a.wait ? {} : null; }
    else if (a.k === "inst") { try { await swMap[a.id].install(); rets.push("ok"); } catch (e) { rets.push("err:" + e.message); } }
    else if (a.k === "inst_bg") { swInstP = swMap[a.id].install().then(() => "ok", (e) => e.message); await tick(); await tick(); }
    else if (a.k === "inst_await") rets.push(await swInstP);
    else if (a.k === "act") await swMap[a.id].activate();
    else if (a.k === "nav") rets.push(await rtxt(await swMap[a.id].nav(a.cid, a.q || "")));
    else if (a.k === "get") rets.push(await rtxt(await swMap[a.id].get(a.rel, a.cid)));
    else if (a.k === "get2") { const [r1, r2] = await Promise.all([swMap[a.id].get(a.rel1, a.cid), swMap[a.id].get(a.rel2, a.cid)]); rets.push([r1.status, r2.status]); }
    else if (a.k === "msg") await swMap[a.id].msg(a.data, a.cid);
    else if (a.k === "offline") w.offline = a.v;
    else if (a.k === "clients") w.clients = a.v;
    else if (a.k === "adv") w.now += a.ms;
    else if (a.k === "net") w.net.set(SCOPE + a.rel, a.body);
    else if (a.k === "del_cache") { const s = await w.state(); await w.caches.delete(a.name || s.gen_cache[a.gen]); }
    else if (a.k === "del_key") { const s = await w.state(); (await w.caches.open(s.gen_cache[a.gen])).m.delete(SCOPE + a.rel); }
    else if (a.k === "put_stage") { const ca = await w.caches.open(a.name); await ca.put(SCOPE + a.rel, new Response(a.body)); }
    else if (a.k === "pin_pt") { const s = await w.state(); s.client_pin[a.cid] = { gen: a.gen, ts: w.now, mode: "passthrough" }; await (await w.caches.open("alienpic-pins")).put(SCOPE + "__sw_state.json", new Response(JSON.stringify(s))); }
    else if (a.k === "put_state") { await (await w.caches.open("alienpic-pins")).put(SCOPE + "__sw_state.json", new Response(JSON.stringify(a.st))); }
    else if (a.k === "pause_net") { const g = new Promise((r) => (swRel = r)); let n = 0; w.netHook = async () => { if (++n === a.at) await g; }; }
    else if (a.k === "rel_net") { w.netHook = null; swRel(); }
    else if (a.k === "clr_match") w.matchCalls.length = 0;
    else if (a.k === "clr_del") w.deletes.length = 0;
    else if (a.k === "watch_del") { const del = w.caches.delete; w.caches.delete = async (n) => { swDelOrder.push((await w.state()).gen_cache[a.gen] ?? null); return del(n); }; }
    else if (a.k === "snap") {
      const st = await w.state();
      const cacheEntries = {};
      for (const [k, ca] of w.stores.entries()) {
        if (k === "alienpic-pins") continue;
        const m = {};
        for (const [u, resp] of ca.m.entries()) m[u.slice(SCOPE.length)] = await resp.clone().text();
        cacheEntries[k] = m;
      }
      rets.push({ st, stores: [...w.stores.keys()], cacheEntries, updates: w.updates, deletes: [...w.deletes], puts: [...w.puts], matchCalls: [...w.matchCalls], skipped: a.id ? !!swMap[a.id].ctx.skipped : false, delOrder: [...swDelOrder] });
    }
  }
  return { rets };
}

const out = [];
for (const c of JSON.parse(readFileSync(0, "utf8"))) {
  if (c.op.startsWith("h_")) out.push(await runHostOp(c));
  else if (c.op.startsWith("mh_")) out.push(await runModalOp(c));
  else if (c.op.startsWith("dev_")) out.push(runDevOp(c));
  else if (c.op.startsWith("sw_")) out.push(await runSwOp(c));
  else if (c.op === "gz_sizes") out.push({ nodeMajor: parseInt(process.versions.node.split(".")[0], 10), files: c.paths.map((p) => { const b = readFileSync(p); return { raw: b.length, gz9: zlib.gzipSync(b, { level: 9 }).length, gz6: zlib.gzipSync(b, { level: 6 }).length }; }) });
  else if (c.op === "am_ids") out.push(Object.fromEntries(c.ks.map((k) => [k, k in P.AM ? P.AM[k] : P[k]])));
  else if (c.op === "trs") out.push({ inv: P.trsInvert(...c.invArgs), css: P.cssTransform(...c.cssArgs) });
  else if (c.op === "amev_vec") {
    const b = fromHex(c.hex), d = P.decodeEv(b, c.prof);
    const r = { status: d.status, rec: d.rec || null };
    if (d.rec) { r.reenc = toHex(P.encodeEv(d.rec)); r.reencU = c.arg1_u !== undefined ? toHex(P.encodeEv({ ...d.rec, arg1: c.arg1_u })) : r.reenc; r.pfx = P.pinchFx(d.rec.arg1); r.pvx = P.panVx(d.rec.arg1); r.pvy = P.panVy(d.rec.arg1); if (c.vx !== undefined) r.packed = P.packVel(c.vx, c.vy); }
    out.push(r);
  } else if (c.op === "encode_ev") out.push({ hex: toHex(P.encodeEv(c.rec)) });
  else if (c.op === "encode_ev_batch") out.push({ hex: toHex(P.encodeEvBatch(c.flags, c.ep, c.seq, c.recs)) });
  else if (c.op === "decode_batch") out.push(decodeBatch(fromHex(c.hex)));
  else if (c.op === "parse_nat") out.push({ status: P.parseNativePayload(c.pl).status });
  else if (c.op === "svc_vec") {
    const calls = [], nav = { userActivation: { isActive: true }, share: async (o) => calls.push(o), clipboard: { writeText: async (t) => calls.push(t) } };
    const reg = N.installStandardServices(new N.AlienWebNativeRegistry(), { navigator: nav, document: new FakeDoc() });
    const r = await N.dispatchNative(reg, `${c.svc}\n${c.body}`, new G.ActivationPermit(), nav);
    out.push({ val: N.validateServiceBody(c.svc, c.body) ? 0 : -26, disp: r.status, calls: calls.length });
  } else if (c.op === "https") out.push(c.urls.map((u) => N.isHttpsUrl(u)));
  else if (c.op === "proto") {
    const res = {};
    for (const [k, a] of c.qs) res[k] = k.startsWith("AM.") ? P.AM[k.slice(3)](...a) : P[k](...a);
    out.push(res);
  } else if (c.op === "ambp") {
    try { const d = P.decodeAmbp(fromHex(c.hex), c.prof); out.push({ ok: true, n: d.ops.length, reset: d.reset, ve: d.viewEpoch, op0: d.ops[0] || null }); }
    catch (e) { out.push({ ok: false, inv: e instanceof P.AmInvalid, msg: e.message }); }
  } else if (c.op === "amef") {
    try { const d = P.decodeAmef(fromHex(c.hex)); out.push({ ok: true, ce: d.codeEpoch, effs: d.effects.map((e) => ({ id: e.id, pl: Buffer.from(e.payload).toString() })) }); }
    catch (e) { out.push({ ok: false, inv: e instanceof P.AmInvalid, msg: e.message }); }
  } else if (c.op === "ammq") {
    const d = P.decodeAmmq(fromHex(c.hex)), r = P.encodeAmmr(2, d.token, 3, [{ id: 5, w: 10, h: 20 }]);
    out.push({ tok: `${d.token}n`, eg: d.envGen, t0: d.reqs[0].text, mw0: d.reqs[0].maxWQ4, rLen: r.length, rTok: `${new DataView(r.buffer).getBigUint64(8, true)}n` });
  } else if (c.op === "missing_exps") {
    const core = new FakeCore(), bad = [];
    for (const n of H.WASM_EXPORTS) { const ex = { ...core.exports }; delete ex[n]; let t = false; try { new H.AlienWebHost({ wasm: { exports: ex }, doc: new FakeDoc(), mount: new FakeDoc().createElement("div"), win: {} }); } catch { t = true; } if (!t) bad.push(n); }
    out.push({ n: H.WASM_EXPORTS.length, bad });
  } else if (c.op === "misc") {
    const m = mkMeas();
    if (c.kind === "gest") {
      const a = G.ledgerAdd(G.EMPTY_LEDGER, 1, 15), b = G.ledgerAdd(a, 2, 16), cc = G.ledgerRemove(b, 1, 15);
      const nav = { userActivation: { isActive: true } }, p1 = G.issuePermit({ isTrusted: true, type: "touchend", eventPhase: 2 }, {}), p2 = new G.ActivationPermit(); p2.revoke();
      const cq = [], cfs = [], co = new G.Coalescer((q) => cq.push(q), (f) => cfs.push(f));
      co.push({ kind: 15, target: 1, arg4: 0 }); co.push({ kind: 15, target: 1, arg4: 1, arg0: 300 }); co.push({ kind: 16, target: 2, arg4: 1 }); co.push({ kind: 15, target: 1, arg4: 1, arg0: 400 }); co.push({ kind: 15, target: 1, arg4: 2 }); cfs[0]();
      out.push({ ta: [G.touchActionFor(false, false), G.touchActionFor(true, false), G.touchActionFor(true, true), G.touchActionFor(false, true)], frz: [Object.isFrozen(a), Object.isFrozen(b), Object.isFrozen(cc), Object.isFrozen(b[0])], a, b, cc, sameAdd: G.ledgerAdd(b, 1, 15) === b, emptyRm: G.ledgerRemove(cc, 2, 16) === G.EMPTY_LEDGER, cb: G.buildCancelBatch(b, (id) => (id === 1 ? 9 : 0), 4), pOk: G.issuePermit({ isTrusted: true, type: "click", eventPhase: 2 }, nav) !== null, pBadRes: [{ isTrusted: false, type: "click", eventPhase: 2 }, { isTrusted: true, type: "mousedown", eventPhase: 2 }, { isTrusted: true, type: "click", eventPhase: 0 }, null].map((e) => G.issuePermit(e, nav) !== null), pInactRes: G.issuePermit({ isTrusted: true, type: "keydown", eventPhase: 2 }, { userActivation: { isActive: false } }) !== null, pOnceRes: [p1.tryConsume(), p1.tryConsume(), p2.tryConsume()], coLen: cfs.length, coOut: cq[0].map((r) => [r.kind, r.arg4, r.arg0 ?? null]) });
    } else if (c.kind === "nat_reg") {
      const a = new N.AlienWebNativeRegistry(), b = new N.AlienWebNativeRegistry(); a.registerEffect("x.y", () => 0);
      const badThrows = []; for (const s of ["Bad", "", "a".repeat(65), "a b"]) { let th = false; try { a.registerView(s, { create() {} }); } catch { th = true; } badThrows.push(th); }
      const doc = new FakeDoc(), mk = (n) => { const e = new Error(n); e.name = n; return e; };
      const runS = async (svc, body, nav, perm = new G.ActivationPermit()) => (await N.dispatchNative(N.installStandardServices(new N.AlienWebNativeRegistry(), { navigator: nav, document: doc }), `${svc}\n${body}`, perm, nav)).status;
      const errMap = [await runS("native.share", '{"text":"a"}', { share: async () => { throw mk("AbortError"); } }), await runS("native.share", '{"text":"a"}', { share: async () => { throw mk("NotAllowedError"); } }), await runS("native.share", '{"text":"a"}', { share: async () => { throw mk("InvalidStateError"); } }), await runS("native.share", '{"title":"t"}', { share: async () => 0 }), await runS("native.share", '{"text":"a"}', {}), await runS("native.clipboard", '{"text":"a"}', { clipboard: { writeText: async () => { throw mk("NotAllowedError"); } } }), await runS("native.clipboard", '{"text":""}', { clipboard: { writeText: async () => 0 } }), await runS("native.open_url", '{"url":"https://example.com/@zorp"}', {}), await runS("native.open_url", '{"url":"javascript:alert(1)"}', {}), await runS("native.unknown", "{}", {}), await runS("native.open_url", '{"url":"https://example.com"}', {}, null), await runS("native.open_url", '{"url":"https://example.com"}', { userActivation: { isActive: false } })];
      const anchor = doc.clicked[0];
      const protoVals = [];
      for (const k of ["__proto__", "constructor", "toString", "valueOf", "hasOwnProperty"]) {
        protoVals.push(N.validateServiceBody("native.share", `{"${k}":"e","text":"ok"}`), N.validateServiceBody("native.clipboard", `{"${k}":"e","text":"ok"}`), N.validateServiceBody("native.open_url", `{"${k}":"e","url":"https://example.com"}`), N.validateServiceBody(k, '{"text":"ok"}'));
      }
      let protoShared = 0;
      const pReg = N.installStandardServices(new N.AlienWebNativeRegistry(), { navigator: { share: async () => { protoShared++; } } });
      const protoDisp = (await N.dispatchNative(pReg, 'native.share\n{"constructor":"evil","text":"ok"}', new G.ActivationPermit(), { userActivation: { isActive: true } })).status;
      out.push({ hasA: !!a.effect("x.y"), hasB: !!b.effect("x.y"), hasUnreg: !!a.view("alienpic.world_card"), badThrows, effFrozen: Object.isFrozen(a.effect("x.y")), effActSens: a.effect("x.y").activationSensitive, errMap, anc: { href: anchor.href, tgt: anchor.target, rel: anchor.rel, det: anchor.parentNode === null }, protoVals, protoDisp, protoShared, okVal: N.validateServiceBody("native.share", '{"text":"ok"}'), nul: [N.scanFlatJson('{"text":"a\\u0000b"}'), N.scanFlatJson('{"a\\u0000b":"ok"}'), N.validateServiceBody("native.clipboard", '{"text":"hello\\u0000world"}')] });
    } else if (c.kind === "meas") {
      const fam = "\u{1F468}\u200D\u{1F469}\u200D\u{1F467}";
      m.measureAmmq(fromHex(c.ammqHex), 1);
      const pin = m.planFor(10, "hello world", 224, 400, 0, 1536), pin2 = m.planFor(10, "hello world", 224, 400, 0, 1536), fr = m.planFor(11, "hello world", 224, 400, 0, 768);
      m.unpin(10);
      const mqs = [], fl = {}, win = { devicePixelRatio: 1, matchMedia: (q) => { const o = { q, l: null, addEventListener: (_t, f) => (o.l = f) }; mqs.push(o); return o; } }, doc = { fonts: { ready: Promise.resolve(), addEventListener: (t, f) => (fl[t] = f), removeEventListener() {} } }, why = [];
      const stop = M.watchMeasureEnv((w) => why.push(w), { win, doc }); await tick(); win.devicePixelRatio = 2; mqs[0].l(); fl.loadingdone(); stop(); fl.loadingdone();
      out.push({ w1: m.wrap("hello world", 224, 400, 768).lines, w2: m.wrap("abcdefghij", 224, 400, 512).lines, zwj: m.wrap("ab" + fam + "cd", 224, 400, 384).lines.some((l) => l.includes(fam)), nw0: m.wrap("a b c", 224, 400, 0).lines, nwm: m.wrap("a b c", 224, 400, P.AM.AM_Q4_COORD_MAX).lines, nl: m.wrap("a\n\nb", 224, 400, 9999).lines, ml: m.wrap("aa bb cc dd", 224, 400, 256, 2).lines.length, hi: m.wrap("hi", 224, 400, 9999), lh224: M.lineHQ4(224), lh300: M.lineHQ4(300), fcss: M.fontCss(224, 700), pinSame: pin === pin2, pinLine0: pin.lines[0], frLines: fr.lines, frMax: fr.maxWQ4, has10: m.pinned.has(10), why, mq1: mqs[1].q });
    } else if (c.kind === "scroll_sheet") {
      const ml = 6e6 * 16 - 800 * 16, mp = 4194304 - 800, mid = R.fwdScroll(ml / 2, ml, mp), g0 = R.sheetGeometry({ hQ4: 12800, safeTopQ4: 752 }, 0);
      out.push({ s10k: R.sentinelPx(10000 * 340 * 16), sMax: R.sentinelPx(6e6 * 16), maxC: R.AM_WEB_MAX_SENTINEL_PX, ml, mp, f0: R.fwdScroll(0, ml, mp), fm: R.fwdScroll(ml, ml, mp), fz: R.fwdScroll(5, 0, 100), ibVal: R.invScroll(mp - 0.6, ml, mp, 1), i0: R.invScroll(0, ml, mp, 1), imidVal: R.invScroll(mid, ml, mp, 1), iz: R.invScroll(10, 0, 0, 1), g0h: g0.height, g1h: R.sheetGeometry({ hQ4: 12800, safeTopQ4: 752 }, 1).height, g0l: g0.large, sp: R.springEasing(2) });
    } else if (c.kind === "waves_extra") {
      const doc = new FakeDoc(); let destN = 0;
      const recN = new R.Reconciler({ doc, mount: doc.createElement("div"), win: {}, registry: { view: () => ({ create: () => ({ el: doc.createElement("div"), updateConfig() { throw new Error("boom"); }, setFrame() {}, destroy() { destN++; } }) }) }, cb: { modalChanged() {} } });
      recN.publish(R.prepare({ reset: true, viewEpoch: 1, frameSeq: 1, ops: [{ op: 1, id: 1, kind: 12 }, { op: 9, id: 1, prop: 108, str: "t.v" }, { op: 2, id: 1 }] }, recN.committed, []));
      const prevRaf = globalThis.requestAnimationFrame; let rafN = 0;
      globalThis.requestAnimationFrame = function strictRaf() { if (this !== globalThis) throw new TypeError("Illegal"); rafN++; return 1; };
      try { new A.AlienWebPhysics({ am_wasm_anim_start_spring: () => 1, am_wasm_anim_active_count: () => 0, am_wasm_anim_tick: () => 0 }).startSpring(1, 0, 0, 0, 0, 100, 320, 28, () => {}); } finally { if (prevRaf === undefined) delete globalThis.requestAnimationFrame; else globalThis.requestAnimationFrame = prevRaf; }
      const fired = [], tm = new Map(), led = new Set(); let tid = 1;
      const gc = new G.GestureController({ mount: { addEventListener() {}, removeEventListener() {} }, epoch: () => 1, bound: (_i, k) => (k === 16 || k === 15 || k === 4 || k === 3 ? 1 : 0), transform: () => [0, 0, 0, 256], parentInv: () => (x, y) => [x, y], local: (_i, x, y) => [x, y], gesture: (i, k, on) => (on ? led.add(`${i}:${k}`) : led.delete(`${i}:${k}`)), emitContinuous: (r) => fired.push(r), emitDirect: (r) => fired.push(r) }, { timers: { setTimeout(f) { const id = tid++; tm.set(id, f); return id; }, clearTimeout(i) { tm.delete(i); } }, now: () => 1000 });
      gc.begin(7, 16, [{ x: 10, y: 10 }]); gc.wheel({ ctrlKey: true, deltaY: -10, clientX: 10, clientY: 10, preventDefault() {} }, 7);
      const nanCount = fired.filter((r) => Number.isNaN(r.arg0)).length; gc.end(7, 2);
      gc.wheel({ ctrlKey: true, deltaY: -10, clientX: 10, clientY: 10, preventDefault() {} }, 8);
      const wCb = [...tm.values()][0]; fired.length = 0; gc.begin(8, 16, [{ x: 20, y: 20 }]);
      const handoff = { tm: tm.size, has15: led.has("8:15"), has16: led.has("8:16"), end15: fired.filter((r) => r.kind === 15 && r.arg4 === 2).length };
      wCb(); const stale = { kind8: gc.sess.get(8)?.kind ?? 0, has16: led.has("8:16") }; gc.end(8, 2); const ledSize = led.size; gc.reset();
      fired.length = 0; gc.input({}, 9, { value: "a".repeat(65534) + "\u{1F47D}" + "z".repeat(100), amRev: 0 });
      const paste = { n: fired.length, utf8: fired[0] ? Buffer.byteLength(fired[0].str, "utf8") : -1, len: fired[0] ? fired[0].str.length : -1 };
      const evD = { pointerId: 1, pointerType: "mouse", clientX: 5, clientY: 5, target: {} }, fEl = { amG: new Map() };
      gc.down(evD, 10, fEl); const t1 = tm.size; gc.down(evD, 11, fEl); const t2 = tm.size; gc.lift(evD, 10, fEl, 2); const t3 = tm.size;
      const elR = { amG: new Map() }; gc.down({ pointerId: 101, pointerType: "touch", clientX: 10, clientY: 10, target: elR }, 12, elR); gc.reset();
      const amGClr = elR.amG.size; fired.length = 0;
      gc.down({ pointerId: 102, pointerType: "touch", clientX: 20, clientY: 20, target: elR }, 12, elR);
      const panKind = gc.sess.get(12)?.kind ?? 0; fired.length = 0;
      gc.down({ pointerId: 102, pointerType: "touch", clientX: 25, clientY: 25, target: elR }, 12, elR);
      const dupFired = fired.length, dupSize = elR.amG.size;
      gc.down({ pointerId: 103, pointerType: "touch", clientX: 60, clientY: 20, target: elR }, 12, elR);
      gc.down({ pointerId: 104, pointerType: "touch", clientX: 90, clientY: 20, target: elR }, 12, elR);
      gc.lift({ pointerId: 104, pointerType: "touch", clientX: 90, clientY: 20, target: elR }, 12, elR, 2);
      const p3Kind = gc.sess.get(12)?.kind ?? 0, p3Size = elR.amG.size; gc.reset();
      fired.length = 0; gc.wheel({ ctrlKey: true, deltaY: Number.NaN, clientX: 50, clientY: 40, preventDefault() {} }, 13);
      const has13 = gc.sess.has(13);
      gc.wheel({ ctrlKey: true, deltaY: -1e9, clientX: 50, clientY: 40, preventDefault() {} }, 13);
      const wMax = fired.at(-1), kMax = gc.sess.get(13).k;
      gc.wheel({ ctrlKey: true, deltaY: 50, clientX: 50, clientY: 40, preventDefault() {} }, 13);
      const recMaxArg0 = fired.at(-1).arg0;
      gc.wheel({ ctrlKey: true, deltaY: 1e9, clientX: 50, clientY: 40, preventDefault() {} }, 13);
      const wMin = fired.at(-1).arg0, kMin = gc.sess.get(13).k;
      gc.wheel({ ctrlKey: true, deltaY: -50, clientX: 50, clientY: 40, preventDefault() {} }, 13);
      const recMinArg0 = fired.at(-1).arg0; gc.reset();
      const badTypesHits = [];
      for (const b of [1.5, 100.5, "1", "100", NaN, Infinity, -Infinity, null, undefined, 1n, Symbol("x")]) {
        badTypesHits.push(P.AM.amProfilePropI32Admitted(2, b), P.AM.amProfilePropStrAdmitted(2, b), P.AM.amProfileEventAdmitted(2, b), P.AM.amProfileEventBindable(2, 0, b), P.AM.amProfileEffectAdmitted(2, b));
      }
      const mem = new WebAssembly.Memory({ initial: 1, maximum: 4 }); let grew = 0;
      const hW = Object.create(H.AlienWebHost.prototype); hW.mem = mem; hW.x = { memory: mem, am_wasm_buf_ptr: () => 64, am_wasm_buf_cap: () => { if (!grew) { grew = 1; mem.grow(1); } return 256; } }; hW.call = (n, ...a) => (hW.x[n] ?? hW.x["am_wasm_" + n])(...a);
      const writeRet = hW.write(1, new Uint8Array([1, 2, 3, 4])), writeByte3 = new Uint8Array(mem.buffer, 64, 4)[3];
      let clr = 0, lOff = 0, tSent = 0, ep = 1, tCb = null;
      const gc2 = new G.GestureController({ mount: null, bound: () => 1, epoch: () => ep, emitDirect: () => tSent++, gesture: (_i, _k, on) => { if (!on) lOff++; } }, { now: () => 0, timers: { setTimeout: (f) => { tCb = f; return 77; }, clearTimeout: (t) => { if (t === 77) clr++; } } });
      gc2.click({ type: "pointerup", clientX: 5, clientY: 5 }, 5); ep = 2; tCb();
      gc2.taps.set(9, { timer: 77 }); gc2.sess.set(9, { kind: 16, timer: 77 }); const amG2 = new Map([[1, {}]]), el2 = { amG: amG2, remove() {} }; gc2.els.add(el2);
      const recF = Object.create(R.Reconciler.prototype); recF.gestures = gc2; recF.measurer = null; recF.els = new Map([[9, { el: el2 }]]); recF.drop(9, { el: el2 });
      const drop = { tSent, clr, lOff, hasTap9: gc2.taps.has(9), hasSess9: gc2.sess.has(9), amG2: amG2.size, hasEl2: gc2.els.has(el2) };
      const hF = Object.create(H.AlienWebHost.prototype); hF.state = "READY"; hF.call = () => 7;
      const liveT = hF.live({ kind: 9, arg3: 7 }), liveF = hF.live({ kind: 9, arg3: 6 });
      const doneC = []; hF.fifo = [{ key: "k", bytes: fromHex(c.amef2Hex) }]; hF.effects = { 1: () => { throw new Error("b"); }, 3: () => Promise.reject(new Error("r")) }; hF.complete = (id, _e, s2) => doneC.push([id, s2]); hF.dispatch(null); await Promise.resolve(); await Promise.resolve();
      const inv0 = P.trsInvert(100, 80, 0, 0, 0, 0, 10, 20), deepN = new Map(); for (let i = 1; i <= 260; i++) deepN.set(i, { id: i, parent: i === 1 ? 0 : i - 1, p: { 23: 16 } });
      const hSc = Object.create(H.AlienWebHost.prototype); hSc.node = (id) => deepN.get(id); const pinvD = hSc.parentInv(260)(160, -160);
      const gcP = new G.GestureController({ mount: null, bound: (_i, k) => (k === 16 ? 1 : 0), epoch: () => 1, transform: () => [0, 0, 0, 256], parentInv: () => (x, y) => [x, y], local: (_i, x, y) => [x, y], gesture() {}, emitContinuous() {}, emitDirect() {} }, { now: () => 100 });
      const elP = { amG: new Map() }; gcP.down({ pointerId: 1, pointerType: "touch", clientX: 10, clientY: 10, target: elP }, 5, elP); gcP.down({ pointerId: 2, pointerType: "touch", clientX: 90, clientY: 90, target: elP }, 5, elP);
      out.push({ destN, rafN, nanCount, handoff, stale, ledSize, paste, lp: [t1, t2, t3], amGClr, panKind, dupFired, dupSize, p3Kind, p3Size, has13, wMax: [wMax.arg0, wMax.arg1, wMax.arg2, kMax], recMaxArg0, wMin, kMin, recMinArg0, badTypesHits, writeRet, writeByte3, drop, liveT, liveF, doneC, inv0, packNaN: P.packVel(NaN, Infinity), evInfLen: P.encodeEv({ kind: 16, target: 1, handler: 1, arg0: Infinity, arg1: 0, arg2: 0 }).length, pinvFin: Number.isFinite(pinvD[0]), pinvAbs: Math.abs(pinvD[0]), q4Max: P.AM.AM_Q4_COORD_MAX, elPSize: elP.amG.size, elPHas2: elP.amG.has(2) });
    }
  }
}
process.stdout.write(JSON.stringify(out));

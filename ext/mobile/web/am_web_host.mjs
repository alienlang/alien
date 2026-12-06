import { AM, AmInvalid, decodeAmbp, decodeAmef, encodeEvBatch, trsInvert, utf8Len } from "./am_web_codec.mjs";
import { TextMeasurer, watchMeasureEnv } from "./am_web_measure.mjs";
import { AlienWebNativeRegistry, dispatchNative, installStandardServices } from "./am_web_native.mjs";
import { AbortBreaker, ModalHistory, Reconciler, prepare } from "./am_web_reconciler.mjs";
import { Coalescer, EMPTY_LEDGER, GestureController, buildCancelBatch, issuePermit, ledgerAdd, ledgerRemove } from "./am_web_gestures.mjs";

export const WASM_EXPORTS = Object.freeze(("init destroy turn_state instance_gen out_ptr buf_ptr buf_cap load_bytecode step "
  + "provide_measures commit abort emit_recovery_reset read_effects ack_effects committed_view_epoch committed_code_epoch "
  + "committed_frame_seq").split(" ").map((n) => "am_wasm_" + n));
const HALT = Symbol("halt");

export class AlienWebHost {
  constructor(o) {
    const x = o.wasm.exports || o.wasm, win = o.win || globalThis, doc = o.doc || win.document;
    for (const n of WASM_EXPORTS) if (typeof x[n] !== "function") throw new TypeError("missing export " + n);
    if (!(x.memory?.buffer instanceof ArrayBuffer)) throw new TypeError("missing memory");
    const nav = o.navigator || win.navigator, now = o.now || (() => performance.now());
    Object.assign(this, { x, mem: x.memory, win, doc, nav, now, profile: o.profile ?? 2, policy: o.policy ?? 63, tier: o.tier ?? 1,
      onFault: o.onFault, onCoreError: o.onCoreError, effects: o.effects || {}, state: "NEW", busy: false, hasTree: false,
      queue: [], cancelQ: [], fifo: [], latch: new Set(), applied: [0, 0], envGen: 1, breaker: new AbortBreaker(now),
      ledger: EMPTY_LEDGER, preReset: EMPTY_LEDGER,
      registry: o.registry || installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc }),
      measurer: o.measurer || new TextMeasurer({ ctx: doc.createElement("canvas").getContext("2d") }) });
    this.coal = new Coalescer((recs) => { this.guard(() => this.turn(recs, null)); this.drain(1); }, o.raf);
    this.gestures = new GestureController(this, { now, timers: o.timers });
    this.rec = new Reconciler({ doc, mount: o.mount, measurer: this.measurer, gestures: this.gestures, registry: this.registry,
      win, assetUrl: o.assetUrl, cb: this });
    if (o.history) this.modal = new ModalHistory(o.history, o.hostId || Math.random().toString(36).slice(2),
      () => this.rec.committed.stack.length, (done) => this.navPop(done));
  }
  call(name, ...a) {
    if (!this.x) throw HALT;
    try { return (this.x[name] || this.x["am_wasm_" + name])(...a); } catch (e) {
      if (e === HALT) throw e;
      this.x = null;
      this.fault("trap: " + (e?.name || e), true);
    }
  }
  out() {
    const v = new DataView(this.mem.buffer, this.outPtr, 32), u = (o) => v.getUint32(o, true);
    return { status: v.getInt32(0, true), flags: u(4), token: v.getBigUint64(8, true), ptr: u(16), len: u(20), meta0: u(24) };
  }
  okOut(o, st = 0) { return o.status === st && o.ptr + o.len <= this.mem.buffer.byteLength; }
  span(o, st = 0) {
    if (!this.okOut(o, st)) this.fault("out");
    return new Uint8Array(this.mem.buffer).slice(o.ptr, o.ptr + o.len);
  }
  write(kind, b) {
    const p = this.call("buf_ptr", kind) >>> 0;
    if (b.length > this.call("buf_cap", kind) >>> 0 || p + b.length > this.mem.buffer.byteLength) return false;
    new Uint8Array(this.mem.buffer).set(b, p);
    return true;
  }
  guard(fn) {
    try { return fn(); } catch (e) { if (e !== HALT) try { this.fault("host: " + e); } catch {} return -1; }
  }
  start(bc) {
    return this.guard(() => {
      if (this.call("init", this.profile, this.policy, this.tier)) this.fault("init");
      this.outPtr = this.call("out_ptr") >>> 0;
      this.instGen = this.call("instance_gen") >>> 0;
      if (!this.write(0, bc) || this.call("load_bytecode", bc.length)) this.fault("load");
      this.state = "READY";
      this.stopEnv = watchMeasureEnv(() => { this.envGen++; this.measurer.clear(); this.viewport(); }, { win: this.win, doc: this.doc });
      this.modal?.resume();
      this.viewport();
      return 0;
    });
  }
  fault(reason, trapped) {
    if (this.state === "FAULTED" || this.state === "DESTROYED") throw HALT;
    this.state = "FAULTED";
    this.clear(trapped);
    const n = this.doc.createElement("div");
    n.setAttribute("role", "alert");
    n.textContent = "This app stopped. Reload to retry.";
    this.rec.main.replaceChildren(n);
    this.onFault?.(reason);
    throw HALT;
  }
  clear(trapped) {
    const x = this.x;
    this.x = null;
    Object.assign(this, { preReset: EMPTY_LEDGER, ledger: EMPTY_LEDGER, cancelQ: [], queue: [], fifo: [] });
    this.coal.clear();
    this.gestures.reset();
    this.stopEnv?.();
    this.rec.teardown();
    if (x && !trapped) try { x.am_wasm_destroy(); } catch {}
  }
  destroy() {
    if (this.state !== "DESTROYED") { this.state = "DESTROYED"; this.clear(); }
  }
  epoch() { return this.applied[0]; }
  node(id) { return this.rec.committed.nodes.get(id); }
  bound(id, k) { return this.node(id)?.b[k] | 0; }
  gesture(id, k, on) { this.ledger = (on ? ledgerAdd : ledgerRemove)(this.ledger, id, k); }
  transform(id) { const p = this.node(id)?.p || {}; return [p[24] | 0, p[25] | 0, p[26] | 0, p[23] ?? 256]; }
  local(id, cx, cy, T = this.transform(id)) {
    const n = this.node(id), pr = this.rec.els.get(id)?.el.parentNode?.getBoundingClientRect?.();
    if (!n?.f || !pr) return [0, 0];
    const q = (v) => Math.max(AM.AM_Q4_COORD_MIN, Math.min(AM.AM_Q4_COORD_MAX, Math.round(v * 16)));
    return trsInvert(n.f[2] / 16, n.f[3] / 16, ...T, cx - pr.left - n.f[0] / 16, cy - pr.top - n.f[1] / 16).map(q);
  }
  parentInv(id) {
    let a = 0, s = 1;
    for (let n = this.node(this.node(id)?.parent); n; n = this.node(n.parent)) { a += (n.p[26] | 0) * Math.PI / 2880; s *= (n.p[23] ?? 256) / 256; }
    const c = Math.cos(a) / s, sn = Math.sin(a) / s;
    return (dx, dy) => [Math.round(dx * c + dy * sn), Math.round(dy * c - dx * sn)];
  }
  emitContinuous(r) { if (this.state === "READY") this.coal.push(r); }
  emitDirect(r, ev) {
    if (this.state !== "READY") return;
    if (this.busy) return this.enqueue(r);
    const permit = issuePermit(ev, this.nav);
    try {
      this.coal.flush();
      this.drain(1);
      if (!this.busy && this.live(r)) this.guard(() => this.turn([r], permit));
    } finally { permit?.revoke(); }
    this.drain();
  }
  enqueue(r) {
    this.queue.push(r);
    if (!this.sched) { this.sched = true; queueMicrotask(() => { this.sched = false; this.drain(); }); }
  }
  drain(cancelsOnly) {
    while (this.state === "READY" && !this.busy && (this.cancelQ.length || (!cancelsOnly && this.queue.length))) {
      const batch = this.cancelQ.length ? this.cancelQ.splice(0) : this.queue.splice(0, 64);
      this.guard(() => this.turn(batch, null));
      for (const r of batch) r.done?.();
    }
  }
  live(r) {
    if ([1, 7, 8, 9].includes(r.kind)) return true;
    if (r.arg3 !== this.epoch() || !this.node(r.target)) return false;
    const n = r.nat, h = this.bound(r.target, r.kind);
    return n ? n.mount === r.snap[0] && n.bind === r.snap[1] && h && r.handler === h : r.handler === h && (h || r.kind === 6);
  }
  viewport() {
    const w = this.win, v = w.visualViewport, m = this.rec.mount, r = m?.getBoundingClientRect?.();
    const mh = m?.clientHeight || 0, kb = mh && v?.height && (v.scale || 1) <= 1.01 && r ? Math.max(0, r.top + mh - ((v.offsetTop || 0) + v.height)) : 0;
    const ch = mh ? Math.max(0, mh - kb) : (v?.height || w.innerHeight || 0);
    const vp = this.rec.vp = { wQ4: Math.round((m?.clientWidth || v?.width || w.innerWidth || 0) * 16), hQ4: Math.round(ch * 16), safeTopQ4: 0, safeBotQ4: 0, kb };
    this.enqueue({ kind: 1, arg0: Math.max(16, Math.min(128, Math.round((w.devicePixelRatio || 1) * 16))), arg1: vp.wQ4, arg2: vp.hQ4, aux: this.envGen });
  }
  navPop(done) { this.enqueue({ kind: 7, arg1: Math.max(0, this.rec.committed.stack.length - 1), arg3: this.epoch(), done }); }
  modalChanged(a, b) { this.modal?.changed(a, b); }
  native(id, nat, m, code, a1, a2, s, ev) {
    const str = String(s ?? "");
    if (nat.mount !== m || this.state !== "READY" || !(code === (code | 0)) || utf8Len(str) > 4096 || str.includes("\0")) return false;
    const r = { kind: 18, target: id, handler: this.bound(id, 18), arg0: code, arg1: a1 >>> 0, arg2: a2 | 0, arg3: this.epoch(), str, nat, snap: [nat.mount, nat.bind] };
    ev ? this.emitDirect(r, ev) : this.enqueue(r);
    return true;
  }
  turn(recs, permit) {
    recs = recs.filter((r) => this.live(r));
    if (!recs.length || this.state !== "READY") return 0;
    this.busy = true;
    try {
      const amev = encodeEvBatch(0, ...this.applied, recs);
      if (!this.write(1, amev)) return -1;
      const rc = this.pump(this.call("step", amev.length));
      if (rc === 2) this.transact(permit);
      else if (rc < 0) this.onCoreError?.(rc);
      return rc;
    } finally { this.busy = false; }
  }
  pump(rc) {
    while (rc === 1) {
      const o = this.out();
      if (o.flags !== 2) this.fault("m");
      if (o.meta0 !== this.envGen) { this.call("abort", o.token, 1); this.viewport(); return 0; }
      const m = this.measurer.measureAmmq(this.span(o, 1), this.envGen);
      if (!this.write(2, m)) this.fault("ammr");
      rc = this.call("provide_measures", o.token, m.length);
      if (rc < 0 && this.call("turn_state") === 3) { this.call("abort", o.token, 1); return rc; }
    }
    return rc;
  }
  transact(permit, recovery) {
    const o = this.out(), retry = () => (recovery ? false : this.recover());
    if (o.flags !== 1) this.fault("p");
    let prep;
    try { prep = prepare(decodeAmbp(this.span(o, 2), this.profile), this.rec.committed, this.ledger); } catch (e) {
      if (!(e instanceof AmInvalid)) throw e;
      this.call("abort", o.token, 1);
      if (this.breaker.hit() || !this.hasTree) this.fault("val");
      return retry();
    }
    if (this.call("commit", o.token)) {
      if (this.call("turn_state") !== 4) this.fault("cm");
      this.call("abort", o.token, 2);
      return retry();
    }
    const pre = this.ledger, { reset, viewEpoch, frameSeq } = prep.patch;
    this.hasTree = true;
    this.applied = [viewEpoch, frameSeq];
    this.intake();
    if (reset && !this.preReset.length) this.preReset = pre;
    try { this.rec.publish(prep); } catch (e) {
      if (e === HALT) throw e;
      permit?.revoke();
      if (!this.preReset.length) this.preReset = pre;
      this.gestures.reset();
      try { this.rec.teardown(); } catch { this.fault("td"); }
      return retry();
    }
    this.ledger = prep.nextLedger;
    if (reset) {
      this.gestures.reset();
      try {
        this.cancelQ = this.cancelQ.concat(buildCancelBatch(this.preReset, (i, k) => this.bound(i, k), viewEpoch));
        this.preReset = EMPTY_LEDGER;
      } catch {}
    }
    this.dispatch(recovery ? null : permit);
    return true;
  }
  recover() {
    for (let i = 0; i < 2; i++) {
      if (!this.hasTree || this.call("emit_recovery_reset") !== 2) this.fault("rec");
      if (this.transact(null, true)) return true;
    }
    this.fault("rec2");
  }
  intake() {
    let rc = this.call("read_effects"), o = this.out();
    const empty = () => rc === 0 && this.okOut(o) && o.flags === 0 && o.len === 0;
    if (empty()) return;
    if (rc || o.flags !== 4 || !this.okOut(o)) this.fault("ef");
    const key = `${this.instGen}:${o.meta0}:${this.call("committed_frame_seq")}`;
    if (!this.fifo.some((e) => e.key === key)) this.fifo.push({ key, bytes: this.span(o) });
    for (let i = 0; i < 3; i++) {
      if (this.call("ack_effects") === 0) return;
      rc = this.call("read_effects");
      o = this.out();
      if (empty()) return;
      if (rc || !this.okOut(o)) break;
    }
    this.fifo = [];
    this.fault("ack");
  }
  dispatch(permit) {
    const fifo = this.fifo;
    this.fifo = [];
    for (const e of fifo) {
      let a;
      try { a = decodeAmef(e.bytes); } catch { this.fault("amef"); }
      for (const f of a.effects) {
        const done = (st, d = "") => this.complete(f.id, a.codeEpoch, st, d);
        if (f.kind === 6) dispatchNative(this.registry, f.payload, permit, this.nav).then((r) => done(r.status, r.detail));
        else this.effects[f.kind]?.(f.payload, { id: f.id, codeEpoch: a.codeEpoch, complete: done, host: this });
      }
    }
  }
  complete(id, epoch, st, d) {
    const k = `${this.instGen}:${epoch}:${id}`;
    if (this.latch.has(k) || this.state !== "READY") return;
    this.latch.add(k);
    let str = String(d);
    if (utf8Len(str) > 4096) { str = ""; st = AM.AM_ERR_PAYLOAD_TOO_LARGE; }
    this.enqueue({ kind: 9, arg1: id, arg2: st, arg3: epoch, str });
  }
}

const meta = (n) => globalThis.document?.querySelector?.(`meta[name="${n}"]`)?.content;
export async function boot() {
  const doc = document, win = window;
  for (const el of [doc.documentElement, doc.body]) el.style.overscrollBehaviorY = "contain";
  const ab = (n) => fetch(meta(n)).then((r) => r.arrayBuffer());
  const [mod, bc] = await Promise.all([ab("alien-wasm").then((b) => WebAssembly.instantiate(b, {})), ab("alien-ambc")]);
  const host = new AlienWebHost({ wasm: mod.instance, mount: doc.getElementById("app"), history: win.history, tier: 2,
    assetUrl: (id) => meta("alien-assets") + id });
  win.addEventListener("resize", () => host.viewport());
  win.addEventListener("popstate", (e) => host.modal.pop(e));
  win.addEventListener("pageshow", (e) => e.persisted && host.modal.resume());
  host.start(new Uint8Array(bc));
  if (doc.getElementById("aw-dev-cfg")) {
    if (/[?&]dev=1(&|$)/.test(location.search)) (await import("./am_web_dev_client.mjs")).connectDevClient({ host, win });
  } else if (navigator.serviceWorker) {
    const reg = await navigator.serviceWorker.register("./sw.js", { scope: "./" }), sw = navigator.serviceWorker;
    sw.ready.then((r) => r.active.postMessage({ type: "ALIEN_PIN_GEN", gen: meta("alien-gen") }));
    const bn = () => {
      if (!reg.waiting || doc.getElementById("aw-update")) return;
      const b = doc.createElement("button");
      b.id = "aw-update"; b.textContent = "Update available. Reload";
      Object.assign(b.style, { position: "fixed", bottom: "16px", left: "16px", zIndex: 9999 });
      b.onclick = () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); };
      doc.body.appendChild(b);
    };
    bn(); reg.onupdatefound = () => reg.installing.addEventListener("statechange", bn);
  }
  return host;
}
if (meta("alien-wasm")) boot().catch((e) => console.error(e));

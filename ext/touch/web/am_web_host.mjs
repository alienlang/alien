import { AM, AmInvalid, cl, decodeAmbp, decodeAmef, encodeEvBatch, trsInvert, utf8Len } from "./am_web_codec.mjs";
import { TextMeasurer, watchMeasureEnv } from "./am_web_measure.mjs";
import { AlienWebNativeRegistry, dispatchNative, installStandardServices } from "./am_web_native.mjs";
import { AbortBreaker, ModalHistory, Reconciler, prepare } from "./am_web_reconciler.mjs";
import { Coalescer, EMPTY_LEDGER, GestureController, buildCancelBatch, issuePermit, ledgerAdd, ledgerRemove } from "./am_web_gestures.mjs";
export const WASM_EXPORTS = Object.freeze("init destroy turn_state instance_gen out_ptr buf_ptr buf_cap load_bytecode step provide_measures commit abort emit_recovery_reset read_effects ack_effects committed_view_epoch committed_code_epoch committed_frame_seq".split(" ").map((n) => "am_wasm_" + n));
const HALT = Symbol("halt"), OA = Object.assign;
export class AlienWebHost {
constructor(o) {
const x = o.wasm.exports || o.wasm, win = o.win || globalThis, doc = o.doc || win.document, nav = o.navigator || win.navigator, now = o.now || (() => performance.now());
for (const n of WASM_EXPORTS) if (typeof x[n] !== "function") throw new TypeError("missing export " + n);
if (!(x.memory?.buffer instanceof ArrayBuffer)) throw new TypeError("missing memory");
OA(this, { x, mem: x.memory, win, doc, nav, now, mount: o.mount, profile: o.profile ?? 2, policy: o.policy ?? 63, tier: o.tier ?? 1,
onFault: o.onFault, onCoreError: o.onCoreError, effects: o.effects || {}, state: "NEW", busy: false, hasTree: false,
queue: [], cancelQ: [], fifo: [], applied: [0, 0], envGen: 1, breaker: new AbortBreaker(now), ledger: EMPTY_LEDGER, preReset: EMPTY_LEDGER,
registry: o.registry || installStandardServices(new AlienWebNativeRegistry(), { navigator: nav, document: doc }),
measurer: o.measurer || new TextMeasurer({ ctx: doc.createElement("canvas").getContext("2d") }) });
this.coal = new Coalescer((r) => { this.guard(() => this.turn(r, null)); this.drain(1); }, o.raf);
this.gestures = new GestureController(this, { now, timers: o.timers });
this.rec = new Reconciler({ doc, mount: o.mount, measurer: this.measurer, gestures: this.gestures, registry: this.registry, win, assetUrl: o.assetUrl, cb: this });
if (o.history) this.modal = new ModalHistory(o.history, o.hostId || Math.random().toString(36).slice(2), () => this.rec.committed.stack.length, (d) => this.navPop(d));
}
call(n, ...a) {
if (!this.x) throw HALT;
try { return (this.x[n] || this.x["am_wasm_" + n])(...a); } catch (e) { if (e === HALT) throw e; this.x = null; this.fault("trap: " + (e?.name || e), true); }
}
out() {
const v = new DataView(this.mem.buffer, this.outPtr, 32), u = (o) => v.getUint32(o, 1); return { status: v.getInt32(0, 1), flags: u(4), token: v.getBigUint64(8, 1), ptr: u(16), len: u(20), meta0: u(24) };
}
okOut(o, st = 0) { return o.status === st && o.ptr + o.len <= this.mem.buffer.byteLength; }
span(o, st = 0) { if (!this.okOut(o, st)) this.fault("out"); return new Uint8Array(this.mem.buffer).slice(o.ptr, o.ptr + o.len); }
write(k, b) {
const p = this.call("buf_ptr", k) >>> 0, c = this.call("buf_cap", k) >>> 0, m = this.mem.buffer;
if (b.length > c || p + b.length > m.byteLength) return false;
new Uint8Array(m).set(b, p); return true;
}
guard(fn) { try { return fn(); } catch (e) { if (e !== HALT) try { this.fault("host: " + e); } catch {} return -1; } }
start(bc) {
return this.guard(() => {
if (this.call("init", this.profile, this.policy, this.tier)) this.fault("init");
this.outPtr = this.call("out_ptr") >>> 0; this.instGen = this.call("instance_gen") >>> 0;
if (!this.write(0, bc) || this.call("load_bytecode", bc.length)) this.fault("load");
this.state = "READY";
this.stopEnv = watchMeasureEnv(() => { this.envGen++; this.measurer.clear(); this.viewport(); }, this);
this.modal?.resume(); this.viewport(); return 0;
});
}
fault(reason, trapped) {
if (this.state[0] === "F" || this.state[0] === "D") throw HALT;
this.state = "FAULTED"; this.clear(trapped);
const n = this.doc.createElement("div");
n.setAttribute("role", "alert"); n.textContent = "This app stopped. Reload to retry.";
this.rec.main.replaceChildren(n); this.onFault?.(reason); throw HALT;
}
clear(t) {
const x = this.x; this.x = null;
this.preReset = this.ledger = EMPTY_LEDGER; this.cancelQ = []; this.queue = []; this.fifo = [];
this.ac?.abort(); this.coal.clear(); this.gestures.reset(1); this.stopEnv?.(); this.rec.teardown();
try { this.modal?.dispose(); } catch {}
if (x && !t) try { x.am_wasm_destroy(); } catch {}
}
destroy() { if (this.state !== "DESTROYED") { this.state = "DESTROYED"; this.clear(); } }
epoch() { return this.applied[0]; }
node(id) { return this.rec.committed.nodes.get(id); }
bound(id, k) { return this.node(id)?.b[k] | 0; }
gesture(id, k, on) { this.ledger = (on ? ledgerAdd : ledgerRemove)(this.ledger, id, k); }
transform(id) { const p = this.node(id)?.p || {}; return [p[24] | 0, p[25] | 0, p[26] | 0, p[23] ?? 256]; }
local(id, cx, cy, T = this.transform(id)) {
const n = this.node(id), pr = this.rec.els.get(id)?.el.parentNode?.getBoundingClientRect?.();
if (!n?.f || !pr) return [0, 0];
return trsInvert(n.f[2] / 16, n.f[3] / 16, ...T, cx - pr.left - n.f[0] / 16, cy - pr.top - n.f[1] / 16)
.map((v) => cl(Math.round(v * 16), AM.AM_Q4_COORD_MIN, AM.AM_Q4_COORD_MAX));
}
parentInv(id) {
let a = 0, s = 1;
for (let n = this.node(this.node(id)?.parent); n; n = this.node(n.parent)) { a += (n.p[26] | 0) * Math.PI / 2880; s *= (n.p[23] ?? 256) / 256; }
const c = s ? Math.cos(a) / s : 0, sn = s ? Math.sin(a) / s : 0;
return (dx, dy) => [dx * c + dy * sn, dy * c - dx * sn].map((v) => cl(Math.round(v) || 0, AM.AM_Q4_COORD_MIN, AM.AM_Q4_COORD_MAX));
}
ready() { return this.state === "READY"; }
emitContinuous(r) { if (this.ready()) this.coal.push(r); }
emitDirect(r, ev) {
if (!this.ready()) return;
if (this.busy) return this.enqueue(r);
const p = issuePermit(ev, this.nav);
try { this.coal.flush(); this.drain(1); if (!this.busy && this.live(r)) this.guard(() => this.turn([r], p)); } finally { p?.revoke(); }
this.drain();
}
enqueue(r) { this.queue.push(r); if (!this.sched) { this.sched = 1; queueMicrotask(() => { this.sched = 0; this.drain(); }); } }
drain(c) {
while (this.ready() && !this.busy && (this.cancelQ.length || (!c && this.queue.length))) {
let n = 0; while (n < 64 && n < this.queue.length && this.queue[n].kind !== 19) n++;
const b = this.cancelQ.length ? this.cancelQ.splice(0) : this.queue.splice(0, n || 1);
this.guard(() => this.turn(b, null)); for (const r of b) r.done?.();
}
}
live(r) {
if (r.kind === 1 || r.kind === 7 || r.kind === 8) return true;
if (r.kind === 9 || r.kind === 19) return r.arg3 === this.call("committed_code_epoch");
if (r.arg3 !== this.epoch() || !this.node(r.target)) return false;
const n = r.nat, h = this.bound(r.target, r.kind);
return n ? n.mount === r.snap[0] && n.bind === r.snap[1] && h && r.handler === h : r.handler === h && (h || r.kind === 6);
}
viewport() {
if (!this.ready()) return;
const w = this.win, v = w.visualViewport, m = this.mount, r = m?.getBoundingClientRect?.(), mh = m?.clientHeight || 0;
const kb = mh && v?.height && (v.scale || 1) <= 1.01 && r ? Math.max(0, r.top + mh - ((v.offsetTop || 0) + v.height)) : 0;
const vp = this.rec.vp = { wQ4: Math.round((m?.clientWidth || v?.width || w.innerWidth || 0) * 16), hQ4: Math.round((mh ? Math.max(0, mh - kb) : v?.height || w.innerHeight || 0) * 16), safeTopQ4: 0, safeBotQ4: 0, kb };
this.enqueue({ kind: 1, arg0: cl(Math.round((w.devicePixelRatio || 1) * 16), 16, 128), arg1: vp.wQ4, arg2: vp.hQ4, aux: this.envGen });
}
navPop(done) { this.enqueue({ kind: 7, arg1: Math.max(0, this.rec.committed.stack.length - 1), arg3: this.epoch(), done }); }
lifecycle(k) {
if (!this.ready() || !this.hasTree || (k | 0) !== k || k < 0 || k > 4) return false;
this.enqueue({ kind: 19, arg0: k, arg3: this.call("committed_code_epoch") }); return true;
}
modalChanged(a, b) { this.modal?.changed(a, b); }
native(id, nat, m, code, a1, a2, s, ev) {
const str = String(s ?? "");
if (nat.mount !== m || !this.ready() || code !== (code | 0) || utf8Len(str) > 4096 || str.includes("\0")) return false;
const r = { kind: 18, target: id, handler: this.bound(id, 18), arg0: code, arg1: a1 >>> 0, arg2: a2 | 0, arg3: this.epoch(), str, nat, snap: [nat.mount, nat.bind] };
ev ? this.emitDirect(r, ev) : this.enqueue(r); return true;
}
turn(recs, permit) {
recs = recs.filter((r) => this.live(r));
if (!recs.length || !this.ready()) return 0;
this.busy = true;
try {
const amev = encodeEvBatch(0, ...this.applied, recs);
if (!this.write(1, amev)) return -1;
const rc = this.pump(this.call("step", amev.length));
if (rc === 2) this.transact(permit); else if (rc < 0) this.onCoreError?.(rc);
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
transact(permit, rec) {
const o = this.out(), retry = () => (rec ? false : this.recover());
if (o.flags !== 1) this.fault("p");
let prep;
try { prep = prepare(decodeAmbp(this.span(o, 2), this.profile), this.rec.committed, this.ledger); } catch (e) {
if (!(e instanceof AmInvalid)) throw e;
this.call("abort", o.token, 1);
if (this.breaker.hit() || !this.hasTree) this.fault("val");
return retry();
}
if (this.call("commit", o.token)) { if (this.call("turn_state") !== 4) this.fault("cm"); this.call("abort", o.token, 2); return retry(); }
const pre = this.ledger, { reset, viewEpoch, frameSeq } = prep.patch;
this.hasTree = true; this.applied = [viewEpoch, frameSeq]; this.intake();
if (reset && !this.preReset.length) this.preReset = pre;
try { this.rec.publish(prep); } catch (e) {
if (e === HALT) throw e;
permit?.revoke(); if (!this.preReset.length) this.preReset = pre;
this.gestures.reset(); try { this.rec.teardown(); } catch { this.fault("td"); }
return retry();
}
this.ledger = prep.nextLedger;
if (reset) {
this.gestures.reset();
try { this.cancelQ = this.cancelQ.concat(buildCancelBatch(this.preReset, (i, k) => this.bound(i, k), viewEpoch)); this.preReset = EMPTY_LEDGER; } catch {}
}
this.dispatch(rec ? null : permit); return true;
}
recover() {
for (let i = 0; i < 2; i++) if (!this.hasTree || this.call("emit_recovery_reset") !== 2) this.fault("rec"); else if (this.transact(null, 1)) return true;
this.fault("rec2");
}
intake() {
let rc = this.call("read_effects"), o = this.out();
const empty = () => !rc && this.okOut(o) && !o.flags && !o.len;
if (empty()) return;
if (rc || o.flags !== 4 || !this.okOut(o)) this.fault("ef");
const key = `${this.instGen}:${o.meta0}:${this.call("committed_frame_seq")}`;
if (!this.fifo.some((e) => e.key === key)) this.fifo.push({ key, bytes: this.span(o) });
for (let i = 0; i < 3; i++) {
if (!this.call("ack_effects")) return;
rc = this.call("read_effects"); o = this.out();
if (empty()) return;
if (rc || !this.okOut(o)) break;
}
this.fifo = []; this.fault("ack");
}
dispatch(permit) {
const fifo = this.fifo; this.fifo = [];
for (const e of fifo) {
let a; try { a = decodeAmef(e.bytes); } catch { this.fault("amef"); }
for (const f of a.effects) {
if (!this.ready()) break;
let o = 0; const done = (st, d = "") => !o++ && this.complete(f.id, a.codeEpoch, st, d);
try { Promise.resolve(f.kind === 6 ? dispatchNative(this.registry, f.payload, permit, this.nav).then((r) => done(r.status, r.detail)) : this.effects[f.kind]?.(f.payload, { id: f.id, codeEpoch: a.codeEpoch, complete: done, host: this })).catch(() => done(-26)); } catch (er) { if (er === HALT) throw er; done(-26); }
}
}
}
complete(id, e, st, d) {
if (!this.ready() || e !== this.call("committed_code_epoch")) return;
let s = String(d);
if (utf8Len(s) > 4096) { s = ""; st = AM.AM_ERR_PAYLOAD_TOO_LARGE; }
this.enqueue({ kind: 9, arg1: id, arg2: st, arg3: e, str: s });
}
}
const meta = (n) => globalThis.document?.querySelector?.(`meta[name="${n}"]`)?.content;
export async function boot() {
const doc = document, win = window, sw = navigator.serviceWorker, id = (s) => doc.getElementById(s),
ab = (n) => fetch(meta(n)).then((r) => r.arrayBuffer());
doc.documentElement.style.overscrollBehaviorY = doc.body.style.overscrollBehaviorY = "contain";
const [mod, bc] = await Promise.all([ab("alien-wasm").then((b) => WebAssembly.instantiate(b, {})), ab("alien-ambc")]);
const host = new AlienWebHost({ wasm: mod.instance, mount: id("app"), history: win.history, tier: 2, assetUrl: (k) => meta("alien-assets") + k });
const o = { signal: (host.ac = new AbortController()).signal };
for (const [e, f] of [["resize", () => host.viewport()], ["popstate", (v) => host.modal.pop(v)], ["pageshow", (v) => v.persisted && host.modal.resume()]]) win.addEventListener(e, f, o);
host.start(new Uint8Array(bc));
if (id("aw-dev-cfg")) { if (/[?&]dev=1(&|$)/.test(location.search)) (await import("./am_web_dev_client.mjs")).connectDevClient({ host, win, bc }); }
else if (sw) {
const reg = await sw.register("./sw.js", { scope: "./" });
sw.ready.then((r) => r.active.postMessage({ type: "ALIEN_PIN_GEN", gen: meta("alien-gen") }));
const bn = () => {
if (!reg.waiting || id("aw-update")) return;
const b = OA(doc.createElement("button"), { id: "aw-update", textContent: "Update available. Reload", onclick: () => { sw.oncontrollerchange = () => location.reload(); reg.waiting.postMessage({ type: "ALIEN_ACTIVATE_UPDATE" }); } });
OA(b.style, { position: "fixed", bottom: "16px", left: "16px", zIndex: 9999 }); doc.body.appendChild(b);
};
bn(); reg.onupdatefound = () => reg.installing.addEventListener("statechange", bn);
}
return host;
}
if (meta("alien-wasm")) boot().catch((e) => console.error(e));

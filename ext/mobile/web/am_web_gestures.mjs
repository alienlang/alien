// Touch-action ownership, TAP/DOUBLE_TAP, rAF coalescing, activation permits, gesture ledger (§2.2.D/E).
import { packVel } from "./am_web_codec.mjs";

const TAP = 2, LONG = 3, TEXT = 4, TOGGLE = 5, PINCH = 15, PAN = 16, DTAP = 17;
export const touchActionFor = (pinch, pan) => (pan ? "none" : "pan-y");

export class ActivationPermit {
  #live = true;
  tryConsume() { const ok = this.#live; this.#live = false; return ok; }
  revoke() { this.#live = false; }
}
export const issuePermit = (ev, nav = globalThis.navigator) =>
  (ev?.isTrusted === true && ["click", "pointerup", "touchend", "keydown"].includes(ev.type) && ev.eventPhase !== 0
    && nav?.userActivation?.isActive !== false ? new ActivationPermit() : null);

export const EMPTY_LEDGER = Object.freeze([]);
const frozen = (l, n) => (n.length === l.length ? l : n.length ? Object.freeze(n) : EMPTY_LEDGER);
export const ledgerRetain = (l, keep) => frozen(l, l.filter((e) => keep(e[0], e[1])));
export const ledgerRemove = (l, id, k) => ledgerRetain(l, (i, j) => i !== id || j !== k);
export const ledgerAdd = (l, id, k) => (l.some((e) => e[0] === id && e[1] === k) ? l : Object.freeze([...l, Object.freeze([id, k])]));
export const buildCancelBatch = (l, bound, viewEpoch) => l.filter(([id, k]) => (k === PINCH || k === PAN) && bound(id, k))
  .map(([id, k]) => ({ kind: k, target: id, handler: bound(id, k), arg0: k === PINCH ? 256 : 0, arg1: 0, arg2: 0, arg3: viewEpoch, arg4: 3, aux: 0 }));

export class Coalescer {
  constructor(sink, raf = globalThis.requestAnimationFrame || ((f) => setTimeout(f, 16))) { Object.assign(this, { q: [], sink, raf }); }
  push(r) {
    r.c = r.kind === 6 || r.arg4 === 1;
    const i = r.c ? this.q.findIndex((x) => x.c && x.target === r.target && x.kind === r.kind) : -1;
    if (i < 0) this.q.push(r); else this.q[i] = r;
    if (!this.armed) { this.armed = true; this.raf.call(globalThis, () => this.flush()); }
  }
  flush() {
    const q = this.q;
    this.q = [];
    this.armed = false;
    if (q.length) this.sink(q);
  }
  clear() { this.q = []; }
}

const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
const mid = (a, b) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });
const pt = (e) => ({ x: e.clientX, y: e.clientY });
export class GestureController {
  constructor(host, { now = () => performance.now(), timers = globalThis } = {}) {
    Object.assign(this, { h: host, now, t: timers || globalThis, taps: new Map(), sess: new Map() });
  }
  sync(el, id, binds) {
    el.style.touchAction = touchActionFor(binds[PINCH], binds[PAN]);
    if (el.amG) return;
    el.amG = new Map();
    for (const [t, f] of Object.entries({ click: this.click, pointerdown: this.down, pointermove: this.move, pointerup: this.up,
      pointercancel: this.cancel, lostpointercapture: this.cancel, touchstart: this.touch, touchmove: this.touch, touchend: this.touch,
      touchcancel: this.touch, wheel: this.wheel, change: this.change, input: this.input })) {
      el.addEventListener(t, (e) => f.call(this, e, id, el), { passive: !/^(touch|wheel)/.test(t) || t === "touchend" });
    }
  }
  rec(kind, id, a) { return { kind, target: id, handler: this.h.bound(id, kind), arg0: 0, arg1: 0, arg2: 0, arg3: this.h.epoch(), arg4: 0, aux: 0, ...a }; }
  click(e, id) {
    const h = this.h, p = pt(e), prev = this.taps.get(id);
    if (!h.bound(id, DTAP)) return h.bound(id, TAP) && h.emitDirect(this.rec(TAP, id), e);
    if (prev) this.t.clearTimeout(prev.timer);
    this.taps.delete(id);
    if (prev && this.now() - prev.at <= 300 && dist(prev, p) <= 24) {
      const [x, y] = h.local(id, p.x, p.y);
      return h.emitDirect(this.rec(DTAP, id, { arg0: x, arg2: y }), e);
    }
    this.taps.set(id, { ...p, at: this.now(), timer: this.t.setTimeout(() => { this.taps.delete(id); h.bound(id, TAP) && h.emitDirect(this.rec(TAP, id), null); }, 300) });
  }
  change(e, id, el) { if (el.type === "checkbox" && this.h.bound(id, TOGGLE)) this.h.emitDirect(this.rec(TOGGLE, id, { arg1: +el.checked }), e); }
  input(e, id, el) {
    el.amRev = (((el.amRev & ~1) + 2) >>> 0) || 2;
    if (this.h.bound(id, TEXT)) this.h.emitDirect(this.rec(TEXT, id, { arg1: el.amRev, str: el.value }), e);
  }
  begin(id, kind, pts) {
    const h = this.h, s = { kind, T: h.transform(id), inv: h.parentInv(id), p0: pts[0], last: { ...pts[0], at: this.now() }, v: [0, 0], d: [0, 0] };
    this.sess.set(id, s);
    h.gesture(id, kind, true);
    if (kind === PAN) return this.emit(id, s, {});
    s.d0 = Math.max(1, dist(...pts));
    const [x, y] = h.local(id, ...Object.values(mid(...pts)), s.T);
    this.emit(id, s, (s.a = { arg0: 256, arg1: x >>> 0, arg2: y }));
  }
  step(id, pts) {
    const s = this.sess.get(id), now = this.now();
    if (!s) return;
    if (s.kind === PINCH) {
      const m = mid(pts[0], pts[1]), [x, y] = this.h.local(id, m.x, m.y, s.T);
      s.a = { arg0: Math.max(16, Math.min(4096, Math.round((256 * dist(pts[0], pts[1])) / s.d0))), arg1: x >>> 0, arg2: y };
    } else {
      const p = pts[0], dt = Math.max(1, now - s.last.at);
      s.v = s.inv((p.x - s.last.x) * 16000 / dt, (p.y - s.last.y) * 16000 / dt).map((q) => q / 16);
      s.last = { ...p, at: now };
      s.d = s.inv((p.x - s.p0.x) * 16, (p.y - s.p0.y) * 16);
      s.a = { arg0: s.d[0], arg1: packVel(...s.v), arg2: s.d[1] };
    }
    this.emit(id, s, { ...s.a, arg4: 1 });
  }
  end(id, phase) {
    const s = this.sess.get(id);
    if (!s) return;
    this.sess.delete(id);
    this.emit(id, s, phase === 3 ? { arg0: s.kind === PINCH ? 256 : 0, arg4: 3 } : { ...s.a, arg4: 2 });
    this.h.gesture(id, s.kind, false);
  }
  emit(id, s, a) { if (this.h.bound(id, s.kind)) this.h.emitContinuous(this.rec(s.kind, id, a)); }
  down(e, id, el) {
    const h = this.h;
    if (h.bound(id, LONG)) el.amLp = this.t.setTimeout(() => h.emitDirect(this.rec(LONG, id), null), 500);
    if (!h.bound(id, PAN)) return;
    el.setPointerCapture?.(e.pointerId);
    el.amG.set(e.pointerId, pt(e));
    const pts = [...el.amG.values()];
    if (pts.length === 1) this.begin(id, PAN, pts);
    else if (pts.length === 2 && h.bound(id, PINCH)) { this.end(id, 2); this.begin(id, PINCH, pts); }
  }
  move(e, id, el) {
    this.t.clearTimeout(el.amLp);
    if (el.amG.has(e.pointerId)) { el.amG.set(e.pointerId, pt(e)); this.step(id, [...el.amG.values()]); }
  }
  up(e, id, el) { this.lift(e, id, el, 2); }
  cancel(e, id, el) { this.lift(e, id, el, 3); }
  lift(e, id, el, phase) {
    this.t.clearTimeout(el.amLp);
    if (el.amG.delete(e.pointerId)) this.end(id, phase);
  }
  touch(e, id) {
    if (!this.h.bound(id, PINCH) || this.h.bound(id, PAN)) return;
    const ts = Array.from(e.touches || [], pt).slice(0, 2);
    if (e.type === "touchmove" && ts.length > 1) e.preventDefault();
    if (ts.length > 1) this.sess.has(id) ? this.step(id, ts) : this.begin(id, PINCH, ts);
    else this.end(id, e.type === "touchcancel" ? 3 : 2);
  }
  wheel(e, id) {
    if (!e.ctrlKey || !this.h.bound(id, PINCH)) return;
    e.preventDefault();
    const c = pt(e), at = (r) => [{ x: c.x - r, y: c.y }, { x: c.x + r, y: c.y }];
    if (!this.sess.has(id)) { this.begin(id, PINCH, at(50)); this.sess.get(id).k = 1; }
    const s = this.sess.get(id);
    s.k *= Math.exp(-e.deltaY / 100);
    this.step(id, at(50 * s.k));
    this.t.clearTimeout(s.timer);
    s.timer = this.t.setTimeout(() => this.end(id, 2), 150);
  }
  reset() {
    for (const p of this.taps.values()) this.t.clearTimeout(p.timer);
    this.taps.clear();
    this.sess.clear();
  }
}

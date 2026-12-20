// ext/touch/web/am_web_anim.mjs -- Thin Wasm32 host shims for 120 Hz physics,
// monotonic AMBS v2 transport, O(log N) VarList, sticky headers, and gesture reducers.

export class AlienWebPhysics {
  constructor(wasmExports, { raf } = {}) {
    this.w = wasmExports;
    this._raf = raf || (globalThis.requestAnimationFrame ? (f) => globalThis.requestAnimationFrame(f) : (f) => setTimeout(() => f(Date.now()), 8));
    this._cbs = new Map(); this._pending = 0; this._scheduled = false; this._lastTs = 0;
  }
  startSpring(nodeId, propKind, fmt, pos, vel, target, stiffness = 320, damping = 28, onValue = null) {
    if (!this.w.am_wasm_anim_start_spring) return 0;
    const h = this.w.am_wasm_anim_start_spring(nodeId, propKind, fmt, pos, vel, target, stiffness, damping) >>> 0;
    if (h) {
      const slot = h & 0xFFFF;
      if (onValue) { this._cbs.set(slot, onValue); this._schedule(); } else this._cbs.delete(slot);
    }
    return h;
  }
  retargetSpring(handle, newTarget) { return !!this.w.am_wasm_anim_retarget_spring?.(handle >>> 0, newTarget); }
  cancel(handle) {
    const h = handle >>> 0, ok = !!this.w.am_wasm_anim_cancel?.(h);
    if (ok) this._cbs.delete(h & 0xFFFF);
    return ok;
  }
  activeCount() { return this.w.am_wasm_anim_active_count ? (this.w.am_wasm_anim_active_count() >>> 0) : 0; }
  tick(dtUs) {
    if (!this.w.am_wasm_anim_tick) return 0;
    const dt = Number.isFinite(dtUs) && dtUs > 0 ? Math.min(0xFFFFFFFF, Math.trunc(dtUs)) : 0;
    const n = this.w.am_wasm_anim_tick(dt) >>> 0;
    if (n > 0) {
      const dv = new DataView(this.w.memory.buffer, this.w.am_wasm_anim_out_ptr() >>> 0, n * 12), batch = new Array(n);
      for (let i = 0; i < n; i++) {
        const o = i * 12, slot = dv.getUint8(o + 7), settled = dv.getUint8(o + 6) !== 0;
        batch[i] = [this._cbs.get(slot), dv.getInt32(o + 8, true), settled];
        if (settled) this._cbs.delete(slot);
      }
      for (const [cb, val, settled] of batch) if (cb) cb(val, settled);
    }
    return n;
  }
  _schedule() {
    if (this._scheduled) return;
    this._scheduled = true;
    const step = (ts) => {
      this._pending = 0;
      let dtUs = 8333;
      if (Number.isFinite(ts)) {
        if (this._lastTs && ts > this._lastTs) dtUs = Math.max(1000, Math.min(33333, Math.round((ts - this._lastTs) * 1000)));
        this._lastTs = ts;
      }
      try { this.tick(dtUs); } finally {
        if (this.activeCount() > 0) {
          try { this._pending = this._raf(step); } catch (e) { this._scheduled = false; this._lastTs = 0; throw e; }
        } else { this._scheduled = false; this._lastTs = 0; }
      }
    };
    try { this._pending = this._raf(step); } catch (e) { this._scheduled = false; throw e; }
  }
}

const AMBS_BUSY = new WeakSet();

export class AlienWebAmbsTransport {
  constructor(wasmInstance, applyBufferFn) { this._e = wasmInstance.exports; this._apply = applyBufferFn; }
  _readOut() {
    const dv = new DataView(this._e.memory.buffer, this._e.am_wasm_out_ptr(), 32);
    return { status:dv.getInt32(0, true), ptr:dv.getUint32(16, true), len:dv.getUint32(20, true), meta0:dv.getUint32(24, true), meta1:dv.getUint32(28, true) };
  }
  _run(bytes, chunk) {
    if (AMBS_BUSY.has(this._e)) return -21;
    AMBS_BUSY.add(this._e);
    try {
      const cap = this._e.am_wasm_buf_cap(1);
      if (!(bytes instanceof Uint8Array) || !bytes.length || bytes.length > cap) return -1;
      new Uint8Array(this._e.memory.buffer, this._e.am_wasm_buf_ptr(1), bytes.length).set(bytes);
      const rc = chunk ? this._e.am_wasm_ambs_feed(bytes.length) : this._e.am_wasm_ambs_admit_direct(bytes.length);
      if (rc !== 0) return rc;
      const o = this._readOut();
      const bp = chunk ? new Uint8Array(this._e.memory.buffer, o.ptr, o.len).slice() : bytes;
      try {
        const ok = this._apply(bp);
        if (ok !== true && ok !== 0) { if (chunk) this._e.am_wasm_ambs_abort(); return -1; }
      } catch { if (chunk) this._e.am_wasm_ambs_abort(); return -1; }
      return chunk ? this._e.am_wasm_ambs_commit(o.meta0, o.meta1) : this._e.am_wasm_ambs_commit_direct(o.meta0, o.meta1);
    } finally { AMBS_BUSY.delete(this._e); }
  }
  applyDirectGated(ambpBytes) { return this._run(ambpBytes, false); }
  applyChunk(chunkBytes) { return this._run(chunkBytes, true); }
}

const I64_MIN = -(1n << 63n), I64_MAX = (1n << 63n) - 1n;
const toInt = (v, lo, hi) => (typeof v === "bigint" ? (v >= BigInt(lo) && v <= BigInt(hi) ? Number(v) : null)
  : (typeof v === "number" && Number.isInteger(v) && v >= lo && v <= hi ? v : null));
const toU32 = (v) => toInt(v, 0, 0xffffffff), toI32 = (v) => toInt(v, -0x80000000, 0x7fffffff);
const toI64 = (v) => (typeof v === "bigint" ? (v >= I64_MIN && v <= I64_MAX ? v : null)
  : (typeof v === "number" && Number.isSafeInteger(v) ? BigInt(v) : null));

export class AlienWebVarList {
  constructor(wasmInstance) { this._e = wasmInstance.exports; }
  _out64() { return new BigInt64Array(this._e.memory.buffer, this._e.am_wasm_varlist_out_ptr(), 6); }
  init(count, defaultHeightQ4) {
    const c = toU32(count), dh = toI32(defaultHeightQ4);
    return c === null || dh === null ? -1 : this._e.am_wasm_varlist_init(c, dh);
  }
  setHeightAnchored(idx, newHeightQ4, anchorIdx, oldScrollQ4, viewportHQ4) {
    const i = toU32(idx), nh = toI32(newHeightQ4), ai = toU32(anchorIdx), os = toI64(oldScrollQ4), vh = toI64(viewportHQ4);
    if (i === null || nh === null || ai === null || os === null || vh === null) return { ok:false, status:-1, delta:0n, newScrollQ4:0n };
    const rc = this._e.am_wasm_varlist_set_height_anchored(i, nh, ai, os, vh);
    if (rc !== 0) return { ok:false, status:rc, delta:0n, newScrollQ4:0n };
    const out = this._out64();
    return { ok:true, status:0, delta:out[0], newScrollQ4:out[1] };
  }
  window(scrollYQ4, viewportHQ4, overscan = 2) {
    const sy = toI64(scrollYQ4), vh = toI64(viewportHQ4), ov = toU32(overscan);
    if (sy === null || vh === null || ov === null) return { ok:false, status:-1 };
    const rc = this._e.am_wasm_varlist_window(sy, vh, ov);
    if (rc !== 0) return { ok:false, status:rc };
    const out = this._out64();
    return { ok:true, status:0, firstIdx:Number(out[0]), endIdx:Number(out[1]), originYQ4:out[2], contentHQ4:out[3], maxScrollQ4:out[4], clampedScrollQ4:out[5] };
  }
  stickyHeader(sections, scrollYQ4) {
    const sy = toI64(scrollYQ4), fail = { ok:false, status:-1, pinned:false };
    if (!Array.isArray(sections) || sy === null || sections.length > 256) return fail;
    const n = sections.length;
    if (n * 24 > this._e.am_wasm_buf_cap(1)) return fail;
    const dv = new DataView(this._e.memory.buffer, this._e.am_wasm_buf_ptr(1), n * 24);
    for (let i = 0; i < n; i++) {
      const s = sections[i], id = s && typeof s === "object" ? toI64(s.id) : null, top = id !== null ? toI64(s.top) : null, h = top !== null ? toI64(s.height) : null;
      if (h === null) return fail;
      dv.setBigInt64(i * 24, id, true); dv.setBigInt64(i * 24 + 8, top, true); dv.setBigInt64(i * 24 + 16, h, true);
    }
    const rc = this._e.am_wasm_prim_sticky_header(n >>> 0, sy);
    if (rc < 0) return { ok:false, status:rc, pinned:false };
    if (rc === 0) return { ok:true, status:0, pinned:false };
    const out = this._out64();
    return { ok:true, status:1, pinned:true, id:out[0], yOffsetQ4:out[1] };
  }
  pullStep(state, ev, dragQ4) {
    const st = toI64(state), e = toI32(ev), d = toI64(dragQ4);
    return st === null || e === null || d === null ? (st ?? 0n) : this._e.am_wasm_prim_pull_step(st, e, d);
  }
  sheetStep(state, ev, yQ4, velQ4, vpHQ4, kbQ4, peekQ4, topQ4, dismiss = false) {
    const st = toI64(state), e = toI32(ev), y = toI64(yQ4), v = toI64(velQ4), vp = toI64(vpHQ4), kb = toI64(kbQ4), pk = toI64(peekQ4), tp = toI64(topQ4);
    return st === null || e === null || y === null || v === null || vp === null || kb === null || pk === null || tp === null ? (st ?? 0n) : this._e.am_wasm_prim_sheet_step(st, e, y, v, vp, kb, pk, tp, dismiss ? 1 : 0);
  }
  swipeStep(state, ev, travelQ4, rowWQ4, actionWQ4) {
    const st = toI64(state), e = toI32(ev), tr = toI64(travelQ4), rw = toI64(rowWQ4), aw = toI64(actionWQ4);
    return st === null || e === null || tr === null || rw === null || aw === null ? (st ?? 0n) : this._e.am_wasm_prim_swipe_step(st, e, tr, rw, aw);
  }
}

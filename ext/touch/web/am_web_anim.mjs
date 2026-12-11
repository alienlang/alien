// ext/touch/web/am_web_anim.mjs -- Opt-in 120 Hz requestAnimationFrame controller
// driving freestanding Wasm32 am_anim physics exports with zero idle CPU when settled.

export class AlienWebPhysics {
  constructor(wasmExports, { raf } = {}) {
    this.w = wasmExports;
    this._raf = raf || (globalThis.requestAnimationFrame ? (f) => globalThis.requestAnimationFrame(f) : (f) => setTimeout(() => f(Date.now()), 8));
    this._cbs = new Map();
    this._pending = 0;
    this._scheduled = false;
    this._lastTs = 0;
  }

  startSpring(nodeId, propKind, fmt, pos, vel, target, stiffness = 320, damping = 28, onValue = null) {
    if (!this.w.am_wasm_anim_start_spring) return 0;
    const h = this.w.am_wasm_anim_start_spring(nodeId, propKind, fmt, pos, vel, target, stiffness, damping) >>> 0;
    if (h) {
      const slot = h & 0xFFFF;
      if (onValue) {
        this._cbs.set(slot, onValue);
        this._schedule();
      } else {
        this._cbs.delete(slot);
      }
    }
    return h;
  }

  retargetSpring(handle, newTarget) {
    return !!this.w.am_wasm_anim_retarget_spring?.(handle >>> 0, newTarget);
  }

  cancel(handle) {
    const h = handle >>> 0;
    const ok = !!this.w.am_wasm_anim_cancel?.(h);
    if (ok) this._cbs.delete(h & 0xFFFF);
    return ok;
  }

  activeCount() {
    return this.w.am_wasm_anim_active_count ? (this.w.am_wasm_anim_active_count() >>> 0) : 0;
  }

  tick(dtUs) {
    if (!this.w.am_wasm_anim_tick) return 0;
    const dt = Number.isFinite(dtUs) && dtUs > 0 ? Math.min(0xFFFFFFFF, Math.trunc(dtUs)) : 0;
    const n = this.w.am_wasm_anim_tick(dt) >>> 0;
    if (n > 0) {
      const dv = new DataView(this.w.memory.buffer, this.w.am_wasm_anim_out_ptr() >>> 0, n * 12);
      const batch = new Array(n);
      for (let i = 0; i < n; i++) {
        const o = i * 12;
        const slot = dv.getUint8(o + 7);
        const settled = dv.getUint8(o + 6) !== 0;
        batch[i] = [this._cbs.get(slot), dv.getInt32(o + 8, true), settled];
        if (settled) this._cbs.delete(slot);
      }
      for (let i = 0; i < n; i++) {
        const [cb, val, settled] = batch[i];
        if (cb) cb(val, settled);
      }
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
        if (this._lastTs && ts > this._lastTs) {
          dtUs = Math.max(1000, Math.min(33333, Math.round((ts - this._lastTs) * 1000)));
        }
        this._lastTs = ts;
      }
      try {
        this.tick(dtUs);
      } finally {
        if (this.activeCount() > 0) {
          try {
            this._pending = this._raf(step);
          } catch (e) {
            this._scheduled = false;
            this._lastTs = 0;
            throw e;
          }
        } else {
          this._scheduled = false;
          this._lastTs = 0;
        }
      }
    };
    try {
      this._pending = this._raf(step);
    } catch (e) {
      this._scheduled = false;
      throw e;
    }
  }
}

/* The staging buffer, out struct and AMBS gate live in the Wasm instance, so the re-entrancy
 * guard is per instance: two transports over one instance must not interleave either. */
const AMBS_BUSY = new WeakSet();

/* Wave 13B: Opt-in universal monotonic AMBS v2 chunk + gated direct AMBP transport. */
export class AlienWebAmbsTransport {
  constructor(wasmInstance, applyBufferFn) {
    this._e = wasmInstance.exports;
    this._apply = applyBufferFn;
  }

  _readOut() {
    const dv = new DataView(this._e.memory.buffer, this._e.am_wasm_out_ptr(), 32);
    return {
      status: dv.getInt32(0, true),
      ptr: dv.getUint32(16, true),
      len: dv.getUint32(20, true),
      meta0: dv.getUint32(24, true),
      meta1: dv.getUint32(28, true),
    };
  }

  _stage(bytes) {
    const cap = this._e.am_wasm_buf_cap(1);
    if (!(bytes instanceof Uint8Array) || bytes.length === 0 || bytes.length > cap) return -1;
    new Uint8Array(this._e.memory.buffer, this._e.am_wasm_buf_ptr(1), bytes.length).set(bytes);
    return bytes.length;
  }

  applyDirectGated(ambpBytes) {
    if (AMBS_BUSY.has(this._e)) return -21;
    AMBS_BUSY.add(this._e);
    try {
      const len = this._stage(ambpBytes);
      if (len < 0) return -1;
      const rc = this._e.am_wasm_ambs_admit_direct(len);
      if (rc !== 0) return rc;
      const o = this._readOut();
      try {
        const ok = this._apply(ambpBytes);
        if (ok !== true && ok !== 0) return -1;
      } catch {
        return -1;
      }
      return this._e.am_wasm_ambs_commit_direct(o.meta0, o.meta1);
    } finally {
      AMBS_BUSY.delete(this._e);
    }
  }

  applyChunk(chunkBytes) {
    if (AMBS_BUSY.has(this._e)) return -21;
    AMBS_BUSY.add(this._e);
    try {
      const len = this._stage(chunkBytes);
      if (len < 0) return -1;
      const rc = this._e.am_wasm_ambs_feed(len);
      if (rc !== 0) return rc;
      const o = this._readOut();
      const bp = new Uint8Array(this._e.memory.buffer, o.ptr, o.len).slice();
      try {
        const ok = this._apply(bp);
        if (ok !== true && ok !== 0) {
          this._e.am_wasm_ambs_abort();
          return -1;
        }
      } catch {
        this._e.am_wasm_ambs_abort();
        return -1;
      }
      return this._e.am_wasm_ambs_commit(o.meta0, o.meta1);
    } finally {
      AMBS_BUSY.delete(this._e);
    }
  }
}

/* Wave 14C: Opt-in O(log N) Variable-Height LazyList + Sticky Header + Gesture Reducers. */
const _I64_MIN = -(1n << 63n);
const _I64_MAX = (1n << 63n) - 1n;

function _toU32(v) {
  if (typeof v === 'bigint') return (v >= 0n && v <= 0xffffffffn) ? Number(v) : null;
  if (typeof v === 'number' && Number.isInteger(v) && v >= 0 && v <= 0xffffffff) return v;
  return null;
}

function _toI32(v) {
  if (typeof v === 'bigint') return (v >= -0x80000000n && v <= 0x7fffffffn) ? Number(v) : null;
  if (typeof v === 'number' && Number.isInteger(v) && v >= -0x80000000 && v <= 0x7fffffff) return v;
  return null;
}

function _toI64(v) {
  if (typeof v === 'bigint') return (v >= _I64_MIN && v <= _I64_MAX) ? v : null;
  if (typeof v === 'number' && Number.isSafeInteger(v)) return BigInt(v);
  return null;
}

export class AlienWebVarList {
  constructor(wasmInstance) {
    this._e = wasmInstance.exports;
  }

  _out64() {
    return new BigInt64Array(this._e.memory.buffer, this._e.am_wasm_varlist_out_ptr(), 6);
  }

  init(count, defaultHeightQ4) {
    const c = _toU32(count);
    const dh = _toI32(defaultHeightQ4);
    if (c === null || dh === null) return -1;
    return this._e.am_wasm_varlist_init(c, dh);
  }

  setHeightAnchored(idx, newHeightQ4, anchorIdx, oldScrollQ4, viewportHQ4) {
    const i = _toU32(idx);
    const nh = _toI32(newHeightQ4);
    const ai = _toU32(anchorIdx);
    const os = _toI64(oldScrollQ4);
    const vh = _toI64(viewportHQ4);
    if (i === null || nh === null || ai === null || os === null || vh === null) {
      return { ok: false, status: -1, delta: 0n, newScrollQ4: 0n };
    }
    const rc = this._e.am_wasm_varlist_set_height_anchored(i, nh, ai, os, vh);
    if (rc !== 0) return { ok: false, status: rc, delta: 0n, newScrollQ4: 0n };
    const out = this._out64();
    return { ok: true, status: 0, delta: out[0], newScrollQ4: out[1] };
  }

  window(scrollYQ4, viewportHQ4, overscan = 2) {
    const sy = _toI64(scrollYQ4);
    const vh = _toI64(viewportHQ4);
    const ov = _toU32(overscan);
    if (sy === null || vh === null || ov === null) return { ok: false, status: -1 };
    const rc = this._e.am_wasm_varlist_window(sy, vh, ov);
    if (rc !== 0) return { ok: false, status: rc };
    const out = this._out64();
    return {
      ok: true,
      status: 0,
      firstIdx: Number(out[0]),
      endIdx: Number(out[1]),
      originYQ4: out[2],
      contentHQ4: out[3],
      maxScrollQ4: out[4],
      clampedScrollQ4: out[5],
    };
  }

  stickyHeader(sections, scrollYQ4) {
    const sy = _toI64(scrollYQ4);
    if (!Array.isArray(sections) || sy === null) return { ok: false, status: -1, pinned: false };
    const n = sections.length;
    if (n > 256) return { ok: false, status: -1, pinned: false };
    const cap = this._e.am_wasm_buf_cap(1);
    if (n * 24 > cap) return { ok: false, status: -1, pinned: false };
    const ptr = this._e.am_wasm_buf_ptr(1);
    const dv = new DataView(this._e.memory.buffer, ptr, n * 24);
    for (let i = 0; i < n; i++) {
      const sec = sections[i];
      if (!sec || typeof sec !== 'object') return { ok: false, status: -1, pinned: false };
      const id = _toI64(sec.id);
      const top = _toI64(sec.top);
      const h = _toI64(sec.height);
      if (id === null || top === null || h === null) return { ok: false, status: -1, pinned: false };
      dv.setBigInt64(i * 24, id, true);
      dv.setBigInt64(i * 24 + 8, top, true);
      dv.setBigInt64(i * 24 + 16, h, true);
    }
    const rc = this._e.am_wasm_prim_sticky_header(n >>> 0, sy);
    if (rc < 0) return { ok: false, status: rc, pinned: false };
    if (rc === 0) return { ok: true, status: 0, pinned: false };
    const out = this._out64();
    return { ok: true, status: 1, pinned: true, id: out[0], yOffsetQ4: out[1] };
  }

  pullStep(state, ev, dragQ4) {
    const st = _toI64(state), e = _toI32(ev), d = _toI64(dragQ4);
    if (st === null || e === null || d === null) return st ?? 0n;
    return this._e.am_wasm_prim_pull_step(st, e, d);
  }

  sheetStep(state, ev, yQ4, velQ4, vpHQ4, kbQ4, peekQ4, topQ4, dismiss = false) {
    const st = _toI64(state), e = _toI32(ev), y = _toI64(yQ4), v = _toI64(velQ4),
      vp = _toI64(vpHQ4), kb = _toI64(kbQ4), pk = _toI64(peekQ4), tp = _toI64(topQ4);
    if (st === null || e === null || y === null || v === null ||
        vp === null || kb === null || pk === null || tp === null) return st ?? 0n;
    return this._e.am_wasm_prim_sheet_step(st, e, y, v, vp, kb, pk, tp, dismiss ? 1 : 0);
  }

  swipeStep(state, ev, travelQ4, rowWQ4, actionWQ4) {
    const st = _toI64(state), e = _toI32(ev), tr = _toI64(travelQ4),
      rw = _toI64(rowWQ4), aw = _toI64(actionWQ4);
    if (st === null || e === null || tr === null || rw === null || aw === null) return st ?? 0n;
    return this._e.am_wasm_prim_swipe_step(st, e, tr, rw, aw);
  }
}

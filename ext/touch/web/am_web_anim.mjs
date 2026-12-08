// ext/touch/web/am_web_anim.mjs -- Opt-in 120 Hz requestAnimationFrame controller
// driving freestanding Wasm32 am_anim physics exports with zero idle CPU when settled.

export class AlienWebPhysics {
  constructor(wasmExports, { raf } = {}) {
    this.w = wasmExports;
    this._raf = raf || globalThis.requestAnimationFrame || ((f) => setTimeout(() => f(Date.now()), 8));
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

// ext/game/web/alien_game_host.mjs -- Thin zero-dependency AlienGames Wasm32 Web Host Shell.
// AGDL v1 validation and record sizing delegate to Pure-Alien lib/game/web_core.aln (alien_games_web_core.wasm).
import { AlienCompositeRenderer, renderAgdlToCanvas2D } from './game_render_gl.mjs';
import {
  webCore, validateAgdlStrictBytes, rgbaCss, AlienAudio, FramePacer,
  encodeAgmpShareUrl, decodeAgmpFromLocation, encodeReplayShareUrl, decodeReplayFromLocation,
  pollGamepadMask, prefersReducedMotion,
} from './game_share.mjs';
export {
  webCore, rgbaCss, renderAgdlToCanvas2D, AlienAudio, FramePacer,
  encodeAgmpShareUrl, decodeAgmpFromLocation, encodeReplayShareUrl, decodeReplayFromLocation,
  pollGamepadMask, prefersReducedMotion,
};

export const AG_ABI_VERSION = 1, AG_ERR_INTERNAL = -1, AG_ERR_BAD_INPUT = -2, AG_ERR_UNINIT = -3;
export const AG_ERR_LIMIT = -4, AG_ERR_SCHEMA = -5, AG_ERR_BUF_TOO_SMALL = -6, AG_ERR_CORRUPT = -7;
export const AG_ERR_FUEL = -10, AG_ERR_DEPTH = -11, AG_ERR_MISSING_EXEC = -1001;
export const AG_MAX_RELOAD_WASM_BYTES = 2 * 1024 * 1024, AG_WASM_CACHE_MAX_SEGMENTS = 8;
export const AG_WASM_CACHE_MAX_BYTES = 16 * 1024 * 1024, AG_MAX_AGDL_BYTES = 131072;
export const AG_MAX_AGST_BYTES = 262144, AG_MAX_RECOVERIES = 3, AG_PROBATION_TICKS = 120;
export const AG_CHECKPOINT_INTERVAL_TICKS = 60, AG_REPLAY_MAX_TICKS = 36000, AG_REPLAY_MAX_BYTES = 8 * 1024 * 1024;

const MAGIC_AGIN = 0x4e494741, MAGIC_AGOV = 0x564f4741, MAGIC_AGDL = 0x4c444741, MAGIC_AGPC = 0x43504741;
const TD = new TextDecoder();

export function u32Delta(a, b) { return ((a >>> 0) - (b >>> 0)) >>> 0; }

export function encodeAgin({
  flags = 0, keysDown = 0, keysPressed = 0, ptrX = 0, ptrY = 0, ptrFlags = 0,
  vw = 360, vh = 640, dprQ16 = 65536, touches = [],
} = {}) {
  const tc = Math.min(4, touches.length | 0), buf = new ArrayBuffer(64 + tc * 16), dv = new DataView(buf);
  dv.setUint32(0, MAGIC_AGIN, true); dv.setUint16(4, 1, true); dv.setUint16(6, flags & 3, true);
  dv.setUint32(8, keysDown >>> 0, true); dv.setUint32(12, keysPressed >>> 0, true);
  dv.setFloat32(16, Number.isFinite(ptrX) ? ptrX : 0, true); dv.setFloat32(20, Number.isFinite(ptrY) ? ptrY : 0, true);
  dv.setUint32(24, ptrFlags & 7, true); dv.setUint32(28, vw >>> 0, true); dv.setUint32(32, vh >>> 0, true);
  dv.setUint32(36, Math.max(65536, dprQ16 >>> 0), true); dv.setUint32(40, tc, true);
  for (let i = 0; i < tc; i++) {
    const t = touches[i], o = 64 + i * 16;
    dv.setUint32(o, t.id >>> 0, true); dv.setUint32(o + 4, (t.phase & 3) | (t.coalesced ? 4 : 0), true);
    dv.setFloat32(o + 8, Number.isFinite(t.x) ? t.x : 0, true); dv.setFloat32(o + 12, Number.isFinite(t.y) ? t.y : 0, true);
  }
  return new Uint8Array(buf);
}

export function encodeAgovParamsOnly(gen, params64) {
  const buf = new ArrayBuffer(528), dv = new DataView(buf);
  dv.setUint32(0, MAGIC_AGOV, true); dv.setUint16(4, 1, true); dv.setUint16(6, 1, true);
  dv.setUint32(8, gen >>> 0, true);
  for (let i = 0; i < 64; i++) {
    const v = params64[i];
    dv.setFloat64(16 + i * 8, Number.isFinite(v) ? (Object.is(v, -0) ? 0 : v) : 0, true);
  }
  return new Uint8Array(buf);
}

export function parseParamContract(bytes) {
  if (!bytes || bytes.byteLength !== 1544) return null;
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (dv.getUint32(0, true) !== MAGIC_AGPC || dv.getUint32(4, true) !== 1) return null;
  const slots = new Array(64), defaults = new Float64Array(64);
  for (let i = 0; i < 64; i++) {
    const o = 8 + i * 24, min = dv.getFloat64(o, true), max = dv.getFloat64(o + 8, true), def = dv.getFloat64(o + 16, true);
    if (!Number.isFinite(min) || !Number.isFinite(max) || !Number.isFinite(def) || min > max || def < min || def > max) return null;
    slots[i] = { index: i, min, max, def }; defaults[i] = Object.is(def, -0) ? 0 : def;
  }
  return { slots, defaults };
}

export function validateAgdl(bytes) {
  if (!bytes || bytes.byteLength < 40 || bytes.byteLength > AG_MAX_AGDL_BYTES || (bytes.byteLength & 3)) return null;
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  if (!validateAgdlStrictBytes(bytes, dv)) return null;
  return {
    dv, bytes, cmdCount: dv.getUint32(8, true), totalBytes: dv.getUint32(12, true),
    vw: dv.getUint32(16, true), vh: dv.getUint32(20, true), alphaQ16: dv.getUint32(24, true),
    tick: dv.getUint32(28, true), commitSeq: dv.getUint32(32, true), mutatorGen: dv.getUint32(36, true),
  };
}

export class SlabRegistry {
  constructor(exports) { this.ex = exports; this.slabs = new Map(); }
  alloc(name, size) {
    this.free(name);
    if (!Number.isInteger(size) || size < 0 || size > 0x7ffffff0) throw new Error(`SlabRegistry: invalid size for ${name} (${size} B)`);
    const cap = Math.max(16, (size + 15) & ~15), ptr = this.ex.alien_wasm_alloc(cap) >>> 0;
    const ml = this.ex.memory?.buffer?.byteLength ?? 0;
    if (!ptr || ptr + cap > ml) throw new Error(`SlabRegistry: alloc failed for ${name} (${cap} B)`);
    const s = { ptr, cap }; this.slabs.set(name, s); return s;
  }
  ensure(name, minCap) { const c = this.slabs.get(name); return (c && c.cap >= minCap) ? c : this.alloc(name, minCap); }
  get(name) { return this.slabs.get(name) || null; }
  free(name) { const c = this.slabs.get(name); if (!c) return; this.slabs.delete(name); try { this.ex.alien_wasm_free(c.ptr); } catch (_) {} }
  freeAll() { for (const k of [...this.slabs.keys()]) this.free(k); }
  get count() { return this.slabs.size; }
  get totalBytes() { let s = 0; for (const v of this.slabs.values()) s += v.cap; return s; }
}

export class AlienGameHost {
  constructor(opts = {}) {
    this.lifecycleState = 'halted'; this.wasmCache = new Map(); this.activeExecCid = null;
    this.instance = null; this.ex = null; this.slabs = null; this.gameId = ''; this.schemaHash = null;
    this.contract = null; this.params = new Float64Array(64); this.paramsDirty = false;
    this.mutatorGen = 0; this.fixedDtUs = 16667; this.seed = (opts.seed ?? 1337) >>> 0;
    this.vw = opts.vw ?? opts.virtualW ?? 360; this.vh = opts.vh ?? opts.virtualH ?? 640;
    this.canvas = opts.canvas || null; this.audio = new AlienAudio(); this.lastSfxCommit = { seq: -1 };
    this.hapticsEnabled = opts.hapticsEnabled !== false;
    this.renderer = this.canvas ? new AlienCompositeRenderer(this.canvas, { webgl2: opts.webgl2 !== false, bloom: opts.bloom !== false, bloomStrength: opts.bloomStrength }) : null;
    this.checkpoint = null; this.probation = null; this.pendingCandidate = null;
    this.reloadCount = 0; this.rollbackCount = 0; this.consecutiveRecoveries = 0; this.totalRecoveries = 0;
    this.lastFault = null; this.onFatal = opts.onFatal || null;
    this.replayEnabled = Boolean(opts.replayEnabled); this.replayInitialAgst = null;
    this.replayRecords = []; this.replayBytes = 0; this.lastFrame = null; this.lastTick = 0;
  }

  _bytesEqual(a, b) {
    if (a.byteLength !== b.byteLength) return false;
    for (let i = 0; i < a.byteLength; i++) if (a[i] !== b[i]) return false;
    return true;
  }
  _cacheBytes() { let s = 0; for (const v of this.wasmCache.values()) s += v.bytes.byteLength; return s; }

  _cacheAcquire(execCid, bytes) {
    let e = this.wasmCache.get(execCid);
    if (e) {
      if (!this._bytesEqual(e.bytes, bytes)) throw new Error(`wasmCache execCid collision for ${execCid}: content differs`);
      e.refCount++; return e;
    }
    const copy = new Uint8Array(bytes);
    let total = this._cacheBytes() + copy.byteLength;
    for (const [k, v] of this.wasmCache.entries()) {
      if (this.wasmCache.size < AG_WASM_CACHE_MAX_SEGMENTS && total <= AG_WASM_CACHE_MAX_BYTES) break;
      if (v.refCount === 0) { total -= v.bytes.byteLength; this.wasmCache.delete(k); }
    }
    if (this.wasmCache.size >= AG_WASM_CACHE_MAX_SEGMENTS) throw new Error(`wasmCache segment cap exceeded`);
    if (total > AG_WASM_CACHE_MAX_BYTES) throw new Error(`wasmCache budget exceeded`);
    e = { bytes: copy, refCount: 1 }; this.wasmCache.set(execCid, e); return e;
  }
  _cacheRelease(execCid) {
    if (!execCid) return;
    const e = this.wasmCache.get(execCid);
    if (e && (e.refCount = Math.max(0, e.refCount - 1)) === 0) this.wasmCache.delete(execCid);
  }

  async _instantiateFresh(wasmBytes) {
    const mod = await WebAssembly.compile(wasmBytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('AlienGames Wasm module must have zero imports');
    const inst = await WebAssembly.instantiate(mod, {}), ex = inst.exports;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    if (ex.ag_abi_version() !== AG_ABI_VERSION) throw new Error(`Unsupported ag_abi_version: ${ex.ag_abi_version()}`);
    const slabs = new SlabRegistry(ex);
    slabs.alloc('in', 128); slabs.alloc('ovr', 2320); slabs.alloc('dl', 16384); slabs.alloc('snap', 4096); slabs.alloc('meta', 2048);
    return { inst, ex, slabs };
  }

  _readExportBytes(ex, slabs, slabName, fn, maxCap) {
    let slab = slabs.get(slabName), rc = fn(slab.ptr, slab.cap);
    if (rc === AG_ERR_BUF_TOO_SMALL) {
      const need = ex.ag_last_needed();
      if (need <= 0 || need > maxCap) return { rc: AG_ERR_LIMIT, bytes: null };
      slab = slabs.alloc(slabName, need); rc = fn(slab.ptr, slab.cap);
    }
    if (rc < 0) return { rc, bytes: null };
    const buf = ex.memory.buffer;
    if (rc > slab.cap || slab.ptr + rc > buf.byteLength) return { rc: AG_ERR_CORRUPT, bytes: null };
    return { rc, bytes: new Uint8Array(new Uint8Array(buf, slab.ptr, rc)) };
  }

  async _bringUpRestore(wasmBytes, snapBytes, checkSchema = false) {
    const fresh = await this._instantiateFresh(wasmBytes);
    try {
      if (checkSchema) {
        const idR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_game_id, 256);
        const hR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_schema_hash, 64);
        if (idR.rc < 0 || hR.rc !== 32 || TD.decode(idR.bytes) !== this.gameId || !this._bytesEqual(hR.bytes, this.schemaHash)) {
          throw new Error('Hot-reload schema hash or game_id mismatch');
        }
      }
      const pcR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_param_contract, 2048);
      const contract = pcR.rc === 1544 ? parseParamContract(pcR.bytes) : null;
      if (!contract) throw new Error('Invalid ag_param_contract');
      const sSlab = fresh.slabs.ensure('snap', snapBytes.byteLength);
      new Uint8Array(fresh.ex.memory.buffer, sSlab.ptr, snapBytes.byteLength).set(snapBytes);
      const rrc = fresh.ex.ag_restore(sSlab.ptr, snapBytes.byteLength);
      if (rrc !== 0) throw new Error(`ag_restore failed: ${rrc}`);
      const rdl = this._readExportBytes(fresh.ex, fresh.slabs, 'dl', fresh.ex.ag_render, AG_MAX_AGDL_BYTES);
      const frame = rdl.rc > 0 ? validateAgdl(rdl.bytes) : null;
      if (!frame) throw new Error(`post-restore ag_render invalid: ${rdl.rc}`);
      return { fresh, contract, frame };
    } catch (err) { fresh.slabs.freeAll(); throw err; }
  }

  _pinCheckpoint(bytes, tick, logCursor) {
    const oldCid = this.checkpoint ? this.checkpoint.execCid : null;
    if (oldCid !== this.activeExecCid) {
      this._cacheAcquire(this.activeExecCid, this.wasmCache.get(this.activeExecCid).bytes);
      if (oldCid) this._cacheRelease(oldCid);
    }
    this.checkpoint = { bytes, tick, execCid: this.activeExecCid, logCursor, params: new Float64Array(this.params) };
  }

  _rewindReplay(cursor) {
    if (!this.replayEnabled || cursor > this.replayRecords.length) return;
    this.replayRecords.length = cursor;
    let rb = 0;
    for (const r of this.replayRecords) rb += r.in.byteLength + (r.ovr ? r.ovr.byteLength : 0) + 16;
    this.replayBytes = rb;
  }

  async boot(wasmBytes, execCid = 'boot-v1') {
    if (this.lifecycleState === 'reloading_prep' || this.lifecycleState === 'recovering') throw new Error(`Cannot boot while in ${this.lifecycleState}`);
    if (!(wasmBytes instanceof Uint8Array)) wasmBytes = new Uint8Array(wasmBytes);
    if (!wasmBytes.byteLength || wasmBytes.byteLength > AG_MAX_RELOAD_WASM_BYTES) throw new Error(`Invalid Wasm size: ${wasmBytes.byteLength}`);
    this._cacheAcquire(execCid, wasmBytes);
    try {
      const fresh = await this._instantiateFresh(wasmBytes);
      const idR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_game_id, 256);
      const hR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_schema_hash, 64);
      const pcR = this._readExportBytes(fresh.ex, fresh.slabs, 'meta', fresh.ex.ag_param_contract, 2048);
      const contract = pcR.rc === 1544 ? parseParamContract(pcR.bytes) : null;
      if (idR.rc < 0 || hR.rc !== 32 || !contract) { fresh.slabs.freeAll(); throw new Error('Metadata/contract export failed'); }
      const initRc = fresh.ex.ag_init(this.seed | 0, this.vw | 0, this.vh | 0);
      if (initRc !== 0) { fresh.slabs.freeAll(); throw new Error(`ag_init failed: ${initRc}`); }
      const snap0 = this._readExportBytes(fresh.ex, fresh.slabs, 'snap', fresh.ex.ag_snapshot, AG_MAX_AGST_BYTES);
      if (snap0.rc <= 0) { fresh.slabs.freeAll(); throw new Error(`Boot tick-0 checkpoint failed: ${snap0.rc}`); }
      const r0 = this._readExportBytes(fresh.ex, fresh.slabs, 'dl', fresh.ex.ag_render, AG_MAX_AGDL_BYTES);
      const frame0 = r0.rc > 0 ? validateAgdl(r0.bytes) : null;
      if (!frame0) { fresh.slabs.freeAll(); throw new Error(`Boot ag_render invalid: ${r0.rc}`); }
      if (this.slabs) this.slabs.freeAll();
      if (this.probation) { this._cacheRelease(this.probation.prevExecCid); this.probation = null; }
      this.pendingCandidate = null;
      if (this.activeExecCid) this._cacheRelease(this.activeExecCid);
      this.instance = fresh.inst; this.ex = fresh.ex; this.slabs = fresh.slabs;
      this.activeExecCid = execCid; this.gameId = TD.decode(idR.bytes); this.schemaHash = hR.bytes;
      this.contract = contract; this.params = new Float64Array(contract.defaults); this.paramsDirty = false;
      this.mutatorGen = 0; this.fixedDtUs = fresh.ex.ag_fixed_dt_us();
      this.lastFrame = frame0; this.lastTick = frame0.tick; this.consecutiveRecoveries = 0; this.lifecycleState = 'running';
      if (this.checkpoint) { this._cacheRelease(this.checkpoint.execCid); this.checkpoint = null; }
      this._pinCheckpoint(snap0.bytes, frame0.tick, 0);
      if (this.replayEnabled) { this.replayInitialAgst = snap0.bytes; this.replayRecords = []; this.replayBytes = 0; }
      return frame0;
    } catch (err) {
      this._cacheRelease(execCid);
      if (!this.instance) this.lifecycleState = 'halted';
      throw err;
    }
  }

  setParam(index, value) {
    if (!this.contract || index < 0 || index >= 64 || !Number.isFinite(value)) return false;
    const s = this.contract.slots[index];
    this.params[index] = Math.min(s.max, Math.max(s.min, Object.is(value, -0) ? 0 : value));
    this.paramsDirty = true; return true;
  }
  resetParams() { if (this.contract) { this.params.set(this.contract.defaults); this.paramsDirty = true; } }
  resetParamsToDefault() { this.resetParams(); }

  render(frame, ghostFrame = null) {
    if (!frame || !this.canvas) return;
    if (this.renderer) {
      const dpr = (typeof window !== 'undefined' && window.devicePixelRatio) ? Math.min(2, window.devicePixelRatio) : 1;
      const cw = Math.round((frame.vw || this.vw) * dpr), ch = Math.round((frame.vh || this.vh) * dpr);
      this.renderer.syncSize(cw, ch);
      this.renderer.render(frame, (ctx, f, au, hap, lsc) => {
        ctx.save(); ctx.scale(cw / (f.vw || this.vw), ch / (f.vh || this.vh));
        renderAgdlToCanvas2D(ctx, f, au, hap, lsc); ctx.restore();
      }, this.audio, this.hapticsEnabled, this.lastSfxCommit, ghostFrame);
    } else if (typeof this.canvas.getContext === 'function') {
      const ctx = this.canvas.getContext('2d');
      if (ctx) renderAgdlToCanvas2D(ctx, frame, this.audio, this.hapticsEnabled, this.lastSfxCommit);
    }
  }

  readTelemetry() {
    if ((this.lifecycleState !== 'running' && this.lifecycleState !== 'probation') || !this.ex) return null;
    const r = this._readExportBytes(this.ex, this.slabs, 'meta', this.ex.ag_telemetry, 512);
    if (r.rc !== 512) return null;
    const dv = new DataView(r.bytes.buffer, r.bytes.byteOffset, 512), out = new Float64Array(64);
    for (let i = 0; i < 64; i++) out[i] = dv.getFloat64(i * 8, true);
    return out;
  }

  snapshot() {
    if ((this.lifecycleState !== 'running' && this.lifecycleState !== 'probation') || !this.ex) return null;
    const r = this._readExportBytes(this.ex, this.slabs, 'snap', this.ex.ag_snapshot, AG_MAX_AGST_BYTES);
    return r.rc > 0 ? r.bytes : null;
  }

  restore(agstBytes) {
    if (this.lifecycleState !== 'running' || !this.ex || !(agstBytes instanceof Uint8Array)) return AG_ERR_BAD_INPUT;
    if (!agstBytes.byteLength || agstBytes.byteLength > AG_MAX_AGST_BYTES) return AG_ERR_LIMIT;
    const slab = this.slabs.ensure('snap', agstBytes.byteLength);
    new Uint8Array(this.ex.memory.buffer, slab.ptr, agstBytes.byteLength).set(agstBytes);
    const rc = this.ex.ag_restore(slab.ptr, agstBytes.byteLength);
    if (rc !== 0) return rc;
    const rdl = this._readExportBytes(this.ex, this.slabs, 'dl', this.ex.ag_render, AG_MAX_AGDL_BYTES);
    const frame = rdl.rc > 0 ? validateAgdl(rdl.bytes) : null;
    if (!frame) return AG_ERR_INTERNAL;
    this.lastFrame = frame; this.lastTick = frame.tick; this.mutatorGen = frame.mutatorGen; this.paramsDirty = false;
    const copy = new Uint8Array(agstBytes);
    this._pinCheckpoint(copy, frame.tick, 0);
    if (this.replayEnabled) { this.replayInitialAgst = copy; this.replayRecords = []; this.replayBytes = 0; }
    return 0;
  }

  _recordReplay(aginBytes, ovrBytes, dtUs) {
    if (!this.replayEnabled) return;
    const rec = { execCid: this.activeExecCid, in: new Uint8Array(aginBytes), ovr: ovrBytes ? new Uint8Array(ovrBytes) : null, dtUs };
    const sz = rec.in.byteLength + (rec.ovr ? rec.ovr.byteLength : 0) + 16;
    this.replayRecords.push(rec); this.replayBytes += sz;
    if (this.replayRecords.length <= AG_REPLAY_MAX_TICKS && this.replayBytes <= AG_REPLAY_MAX_BYTES) return;
    const cut = this.checkpoint ? this.checkpoint.logCursor : 0;
    const safeCut = this.probation ? Math.min(cut, this.probation.prevLogCursor) : cut;
    if (safeCut > 0 && safeCut === cut && safeCut <= this.replayRecords.length) {
      let freed = 0;
      for (let i = 0; i < safeCut; i++) { const r = this.replayRecords[i]; freed += r.in.byteLength + (r.ovr ? r.ovr.byteLength : 0) + 16; }
      this.replayRecords.splice(0, safeCut); this.replayBytes = Math.max(0, this.replayBytes - freed);
      this.replayInitialAgst = this.checkpoint.bytes;
      this.checkpoint.logCursor = Math.max(0, this.checkpoint.logCursor - safeCut);
      if (this.probation) this.probation.prevLogCursor = Math.max(0, this.probation.prevLogCursor - safeCut);
    } else {
      this.replayRecords.pop(); this.replayBytes = Math.max(0, this.replayBytes - sz); this.replayEnabled = false;
    }
  }

  async recoverFromFault(reason) {
    this.lastFault = reason;
    if (!this.checkpoint || this.consecutiveRecoveries >= AG_MAX_RECOVERIES) {
      this.lifecycleState = 'halted';
      if (this.onFatal) this.onFatal(!this.checkpoint ? reason : `Recovery cap reached (${AG_MAX_RECOVERIES}): ${reason}`);
      return null;
    }
    this.lifecycleState = 'recovering'; this.consecutiveRecoveries++; this.totalRecoveries++;
    const cp = this.checkpoint, entry = this.wasmCache.get(cp.execCid);
    if (!entry) { this.lifecycleState = 'halted'; if (this.onFatal) this.onFatal(`AG_ERR_MISSING_EXEC (${AG_ERR_MISSING_EXEC})`); return null; }
    try {
      const { fresh, contract, frame } = await this._bringUpRestore(entry.bytes, cp.bytes, false);
      if (this.slabs) this.slabs.freeAll();
      if (this.activeExecCid !== cp.execCid) { this._cacheAcquire(cp.execCid, entry.bytes); this._cacheRelease(this.activeExecCid); this.activeExecCid = cp.execCid; }
      this.instance = fresh.inst; this.ex = fresh.ex; this.slabs = fresh.slabs; this.contract = contract;
      if (cp.params) this.params.set(cp.params);
      this.paramsDirty = false; this.lastFrame = frame; this.lastTick = frame.tick; this.mutatorGen = frame.mutatorGen;
      this._rewindReplay(cp.logCursor);
      this.lifecycleState = 'running'; return frame;
    } catch (err) { this.lifecycleState = 'halted'; if (this.onFatal) this.onFatal(String(err)); return null; }
  }

  async hotReload(wasmBytes, execCid) {
    if (!(wasmBytes instanceof Uint8Array)) wasmBytes = new Uint8Array(wasmBytes);
    if (!wasmBytes.byteLength || wasmBytes.byteLength > AG_MAX_RELOAD_WASM_BYTES) return { ok: false, code: AG_ERR_LIMIT, reason: 'Candidate exceeds 2 MiB limit' };
    const cached = this.wasmCache.has(execCid);
    if (cached && !this._bytesEqual(this.wasmCache.get(execCid).bytes, wasmBytes)) return { ok: false, code: AG_ERR_BAD_INPUT, reason: `wasmCache execCid collision for ${execCid}` };
    if (!cached && (this._cacheBytes() + wasmBytes.byteLength > AG_WASM_CACHE_MAX_BYTES || this.wasmCache.size >= AG_WASM_CACHE_MAX_SEGMENTS)) {
      return { ok: false, code: AG_ERR_LIMIT, reason: 'wasmCache 16 MiB / 8-segment budget exceeded' };
    }
    if (this.lifecycleState === 'probation') { this.pendingCandidate = { wasmBytes: new Uint8Array(wasmBytes), execCid }; return { ok: true, queued: true }; }
    if (this.lifecycleState !== 'running' || !this.ex) return { ok: false, code: AG_ERR_UNINIT, reason: `Cannot hot-reload in state ${this.lifecycleState}` };
    this.lifecycleState = 'reloading_prep';
    let preSnap;
    try { preSnap = this._readExportBytes(this.ex, this.slabs, 'snap', this.ex.ag_snapshot, AG_MAX_AGST_BYTES); }
    catch (err) { this.lifecycleState = 'running'; await this.recoverFromFault(`Pre-swap snapshot trap: ${err.message || err}`); return { ok: false, code: AG_ERR_INTERNAL, reason: 'Pre-swap snapshot trapped' }; }
    if (preSnap.rc <= 0) { this.lifecycleState = 'running'; return { ok: false, code: preSnap.rc, reason: `Pre-swap snapshot failed (${preSnap.rc})` }; }
    try { this._cacheAcquire(execCid, wasmBytes); } catch (err) { this.lifecycleState = 'running'; return { ok: false, code: AG_ERR_LIMIT, reason: String(err) }; }
    try {
      const { fresh, contract, frame } = await this._bringUpRestore(wasmBytes, preSnap.bytes, true);
      const prevExecCid = this.activeExecCid;
      if (this.slabs) this.slabs.freeAll();
      this.instance = fresh.inst; this.ex = fresh.ex; this.slabs = fresh.slabs;
      this.activeExecCid = execCid; this.contract = contract; this.lastFrame = frame; this.lastTick = frame.tick;
      this.probation = { startTick: frame.tick, healthyTicks: 0, prevExecCid, prevSnapshot: preSnap.bytes, prevParams: new Float64Array(this.params), prevLogCursor: this.replayRecords.length, candExecCid: execCid };
      this.reloadCount++; this.lifecycleState = 'probation';
      return { ok: true, frame };
    } catch (err) { this._cacheRelease(execCid); this.lifecycleState = 'running'; return { ok: false, code: AG_ERR_SCHEMA, reason: String(err) }; }
  }

  async _revertProbation(reason) {
    const prob = this.probation;
    this.probation = null; this.pendingCandidate = null; this.rollbackCount++; this.lastFault = reason;
    const prevEntry = prob ? this.wasmCache.get(prob.prevExecCid) : null;
    if (!prob || !prevEntry) { this.lifecycleState = 'halted'; if (this.onFatal) this.onFatal(`Probation rollback missing prev exec: ${reason}`); return null; }
    try {
      const { fresh, contract, frame } = await this._bringUpRestore(prevEntry.bytes, prob.prevSnapshot, false);
      if (this.slabs) this.slabs.freeAll();
      this._cacheRelease(prob.candExecCid);
      this.instance = fresh.inst; this.ex = fresh.ex; this.slabs = fresh.slabs;
      this.activeExecCid = prob.prevExecCid; this.contract = contract;
      if (prob.prevParams) this.params.set(prob.prevParams);
      this.paramsDirty = false; this.lastFrame = frame; this.lastTick = frame.tick; this.mutatorGen = frame.mutatorGen;
      this._rewindReplay(prob.prevLogCursor);
      this.lifecycleState = 'running'; return frame;
    } catch (err) {
      this._cacheRelease(prob.candExecCid); this._cacheRelease(prob.prevExecCid);
      this.activeExecCid = null; this.lifecycleState = 'halted';
      if (this.onFatal) this.onFatal(`Probation rollback failed: ${err}`);
      return null;
    }
  }

  async stepAndRender(aginInput, dtUs, overrideBytes = null) {
    if ((this.lifecycleState !== 'running' && this.lifecycleState !== 'probation') || !this.ex) return null;
    const inProb = this.lifecycleState === 'probation';
    const onFault = (msg) => (inProb ? this._revertProbation(msg) : this.recoverFromFault(msg));
    const aginBytes = aginInput instanceof Uint8Array ? aginInput : encodeAgin(aginInput);
    if (aginBytes.byteLength > 128) return await onFault('AGIN exceeds 128 B cap');
    let ovr = overrideBytes && overrideBytes.byteLength <= 2320 ? overrideBytes : null;
    if (!ovr && this.paramsDirty) { this.mutatorGen = (this.mutatorGen + 1) >>> 0; ovr = encodeAgovParamsOnly(this.mutatorGen, this.params); this.paramsDirty = false; }
    try {
      const inSlab = this.slabs.ensure('in', aginBytes.byteLength);
      new Uint8Array(this.ex.memory.buffer, inSlab.ptr, aginBytes.byteLength).set(aginBytes);
      let ovrPtr = 0, ovrLen = 0;
      if (ovr && ovr.byteLength > 0) {
        const os = this.slabs.ensure('ovr', ovr.byteLength);
        new Uint8Array(this.ex.memory.buffer, os.ptr, ovr.byteLength).set(ovr);
        ovrPtr = os.ptr; ovrLen = ovr.byteLength;
      }
      let rc = this.ex.ag_step(inSlab.ptr, aginBytes.byteLength, ovrPtr, ovrLen, dtUs | 0);
      if (rc === AG_ERR_BAD_INPUT && ovrLen > 0) { rc = this.ex.ag_step(inSlab.ptr, aginBytes.byteLength, 0, 0, dtUs | 0); ovr = null; }
      if (rc < 0) return await onFault(`ag_step returned ${rc}`);
      const rdl = this._readExportBytes(this.ex, this.slabs, 'dl', this.ex.ag_render, AG_MAX_AGDL_BYTES);
      if (rdl.rc < 0) return await onFault(`ag_render returned ${rdl.rc}`);
      const frame = validateAgdl(rdl.bytes);
      if (!frame) return await onFault('ag_render emitted invalid AGDL v1');
      if (inProb && this.probation) {
        if (u32Delta(frame.tick, this.lastTick) >= 0x80000000) return await this._revertProbation('Candidate tick regressed during probation');
        this.probation.healthyTicks++;
      }
      this.lastFrame = frame; this.lastTick = frame.tick;
      this._recordReplay(aginBytes, ovr, dtUs | 0);
      const probDelta = (inProb && this.probation) ? u32Delta(frame.tick, this.probation.startTick) : 0;
      if (inProb && this.probation && this.probation.healthyTicks >= AG_PROBATION_TICKS && probDelta >= AG_PROBATION_TICKS && probDelta < 0x80000000) {
        const snap = this._readExportBytes(this.ex, this.slabs, 'snap', this.ex.ag_snapshot, AG_MAX_AGST_BYTES);
        if (snap.rc <= 0) return await this._revertProbation(`Probation commit snapshot failed (${snap.rc})`);
        const oldProb = this.probation; this.probation = null; this.lifecycleState = 'running';
        this._pinCheckpoint(snap.bytes, frame.tick, this.replayRecords.length);
        this._cacheRelease(oldProb.prevExecCid); this.consecutiveRecoveries = 0;
        if (this.pendingCandidate) { const nx = this.pendingCandidate; this.pendingCandidate = null; await this.hotReload(nx.wasmBytes, nx.execCid); }
        return this.lastFrame;
      } else if (!inProb && this.checkpoint) {
        const cpDelta = u32Delta(frame.tick, this.checkpoint.tick);
        if (cpDelta >= AG_CHECKPOINT_INTERVAL_TICKS && cpDelta < 0x80000000) {
          const snap = this._readExportBytes(this.ex, this.slabs, 'snap', this.ex.ag_snapshot, AG_MAX_AGST_BYTES);
          if (snap.rc > 0) { this._pinCheckpoint(snap.bytes, frame.tick, this.replayRecords.length); this.consecutiveRecoveries = 0; }
        }
      }
      return frame;
    } catch (err) { return await onFault(`Wasm trap: ${err.message || err}`); }
  }

  destroy() {
    if (this.renderer) { this.renderer.dispose(); this.renderer = null; }
    if (this.slabs) this.slabs.freeAll();
    if (this.probation) { this._cacheRelease(this.probation.prevExecCid); this.probation = null; }
    this.pendingCandidate = null;
    if (this.activeExecCid) this._cacheRelease(this.activeExecCid);
    if (this.checkpoint) this._cacheRelease(this.checkpoint.execCid);
    this.slabs = this.ex = this.instance = this.activeExecCid = this.checkpoint = null;
    this.lifecycleState = 'halted';
  }
}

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

const TD = new TextDecoder();
// Uint8Array.set copies nothing from a DataView or an ArrayBuffer, which would leave older staged bytes in place.
const asBytes = (b) => (ArrayBuffer.isView(b) ? new Uint8Array(b.buffer, b.byteOffset, b.byteLength) : b instanceof ArrayBuffer ? new Uint8Array(b) : null);
const num = (v) => (typeof v === 'number' ? v : NaN); // Wasm would turn '5' into 5; the kernels write NaN as 0

// The web core, which has no JS twin.
function requireCore() {
  if (typeof webCore?.ex?.ag_wc_agin !== 'function') throw new Error('AlienGames requires a current alien_games_web_core.wasm');
  return webCore;
}

export function u32Delta(a, b) { return ((a >>> 0) - (b >>> 0)) >>> 0; }
// True when tick is at least n and less than 2^31 ticks after base, across the 32-bit wrap.
const isPast = (tick, base, n) => { const d = u32Delta(tick, base); return d >= n && d < 0x80000000; };

// The packet codecs below run in lib/game/web_mods/web_codec.aln over the staging buffer of the web core.
export function encodeAgin({
  flags = 0, keysDown = 0, keysPressed = 0, ptrX = 0, ptrY = 0, ptrFlags = 0,
  vw = 360, vh = 640, dprQ16 = 65536, touches = [],
} = {}) {
  const { ex, bufPtr } = requireCore(), tc = Math.max(0, Math.min(4, touches.length | 0));
  const n = ex.ag_wc_agin(bufPtr, flags, keysDown, keysPressed, num(ptrX), num(ptrY), ptrFlags, vw, vh, dprQ16, tc);
  for (let i = 0; i < tc; i++) {
    const t = touches[i];
    ex.ag_wc_agin_touch(bufPtr, i, t.id, (t.phase & 3) | (t.coalesced ? 4 : 0), num(t.x), num(t.y));
  }
  return new Uint8Array(ex.memory.buffer, bufPtr, n).slice();
}

export function encodeAgovParamsOnly(gen, params64) {
  const { ex, bufPtr } = requireCore(), slots = new Float64Array(ex.memory.buffer, bufPtr, 64).fill(0);
  const n = Math.min(64, params64?.length || 0);
  for (let i = 0; i < n; i++) slots[i] = num(params64[i]);
  return new Uint8Array(ex.memory.buffer, bufPtr + 512, ex.ag_wc_agov(bufPtr, gen, bufPtr + 512)).slice();
}

export function parseParamContract(input) {
  const bytes = asBytes(input);
  if (bytes?.byteLength !== 1544) return null;
  const { ex, bufPtr } = requireCore();
  new Uint8Array(ex.memory.buffer, bufPtr, 1544).set(bytes);
  if (ex.ag_wc_agpc(bufPtr) !== 1) return null;
  const v = new Float64Array(ex.memory.buffer, bufPtr + 8, 192);
  const slots = Array.from({ length: 64 }, (_, i) => ({ index: i, min: v[i * 3], max: v[i * 3 + 1], def: v[i * 3 + 2] }));
  return { slots, defaults: Float64Array.from(slots, (s) => s.def) };
}

export function validateAgdl(input) {
  const bytes = asBytes(input);
  if (!validateAgdlStrictBytes(bytes)) return null;
  const dv = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  // The copy that the validator staged is aligned, which bytes need not be.
  const [cmdCount, totalBytes, vw, vh, alphaQ16, tick, commitSeq, mutatorGen] = new Uint32Array(webCore.ex.memory.buffer, webCore.bufPtr + 8, 8);
  return { dv, bytes, cmdCount, totalBytes, vw, vh, alphaQ16, tick, commitSeq, mutatorGen };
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
  // Copy bytes into slab name, which grows when needed, and return its address.
  put(name, bytes) {
    const { ptr } = this.ensure(name, bytes.byteLength);
    new Uint8Array(this.ex.memory.buffer, ptr, bytes.byteLength).set(bytes);
    return ptr;
  }
  get(name) { return this.slabs.get(name) || null; }
  free(name) { const c = this.get(name); if (!c) return; this.slabs.delete(name); try { this.ex.alien_wasm_free(c.ptr, c.cap); } catch {} }
  freeAll() { for (const k of [...this.slabs.keys()]) this.free(k); }
  get count() { return this.slabs.size; }
  get totalBytes() { let s = 0; for (const v of this.slabs.values()) s += v.cap; return s; }
}

// Bytes that a list of replay records counts against AG_REPLAY_MAX_BYTES.
const logBytes = (recs) => recs.reduce((sum, r) => sum + r.in.byteLength + (r.ovr?.byteLength ?? 0) + 16, 0);
const refuse = (code, reason) => ({ ok: false, code, reason });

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
    if (this.wasmCache.size >= AG_WASM_CACHE_MAX_SEGMENTS) throw new Error(`wasmCache segment cap exceeded`);
    if (this._cacheBytes() + bytes.byteLength > AG_WASM_CACHE_MAX_BYTES) throw new Error(`wasmCache budget exceeded`);
    e = { bytes: new Uint8Array(bytes), refCount: 1 }; this.wasmCache.set(execCid, e); return e;
  }
  _cacheRelease(execCid) {
    const e = this.wasmCache.get(execCid);
    if (e && --e.refCount <= 0) this.wasmCache.delete(execCid);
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

  _snap(ex = this.ex, slabs = this.slabs) { return this._readExportBytes(ex, slabs, 'snap', ex.ag_snapshot, AG_MAX_AGST_BYTES); }
  _draw(ex = this.ex, slabs = this.slabs) {
    const { rc, bytes } = this._readExportBytes(ex, slabs, 'dl', ex.ag_render, AG_MAX_AGDL_BYTES);
    return { rc, frame: rc > 0 ? validateAgdl(bytes) : null };
  }
  get _live() { return (this.lifecycleState === 'running' || this.lifecycleState === 'probation') && !!this.ex; }

  // Instantiate wasmBytes, let start(fresh) check its metadata and begin or restore the game, and draw the first frame.
  async _bringUp(wasmBytes, stage, start) {
    const fresh = await this._instantiateFresh(wasmBytes), { ex, slabs } = fresh;
    try {
      const meta = (fn, cap) => this._readExportBytes(ex, slabs, 'meta', fn, cap);
      const id = meta(ex.ag_game_id, 256), hash = meta(ex.ag_schema_hash, 64), pc = meta(ex.ag_param_contract, 2048);
      fresh.gameId = id.rc < 0 ? null : TD.decode(id.bytes);
      fresh.schemaHash = hash.rc === 32 ? hash.bytes : null;
      fresh.contract = pc.rc === 1544 ? parseParamContract(pc.bytes) : null;
      start(fresh);
      const { rc, frame } = this._draw(ex, slabs);
      if (!frame) throw new Error(`${stage} ag_render invalid: ${rc}`);
      fresh.frame = frame; return fresh;
    } catch (err) { slabs.freeAll(); throw err; }
  }

  _bringUpRestore(wasmBytes, snapBytes, checkSchema = false) {
    return this._bringUp(wasmBytes, 'post-restore', ({ ex, slabs, gameId, schemaHash, contract }) => {
      if (checkSchema && (gameId !== this.gameId || !schemaHash || !this._bytesEqual(schemaHash, this.schemaHash))) {
        throw new Error('Hot-reload schema hash or game_id mismatch');
      }
      if (!contract) throw new Error('Invalid ag_param_contract');
      const rc = ex.ag_restore(slabs.put('snap', snapBytes), snapBytes.byteLength);
      if (rc !== 0) throw new Error(`ag_restore failed: ${rc}`);
    });
  }

  // Replace the current instance, whose cache entry the caller releases.
  _adopt({ inst, ex, slabs, contract, frame }, execCid) {
    this.slabs?.freeAll();
    this.instance = inst; this.ex = ex; this.slabs = slabs; this.contract = contract; this.activeExecCid = execCid;
    this.lastFrame = frame; this.lastTick = frame.tick;
  }

  // Go on from a restored instance with the parameters and replay log of its snapshot.
  _resume(fresh, execCid, params, logCursor) {
    this._adopt(fresh, execCid);
    if (params) this.params.set(params);
    this.paramsDirty = false; this.mutatorGen = fresh.frame.mutatorGen;
    this._rewindReplay(logCursor);
    this.lifecycleState = 'running'; return fresh.frame;
  }

  _halt(reason) { this.lifecycleState = 'halted'; this.onFatal?.(reason); return null; }

  _dropProbation() {
    if (this.probation) this._cacheRelease(this.probation.prevExecCid);
    this.probation = this.pendingCandidate = null;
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
    this.replayRecords.length = cursor; this.replayBytes = logBytes(this.replayRecords);
  }
  _restartReplay(agst) {
    if (this.replayEnabled) { this.replayInitialAgst = agst; this.replayRecords = []; this.replayBytes = 0; }
  }

  async boot(wasmBytes, execCid = 'boot-v1') {
    if (this.lifecycleState === 'reloading_prep' || this.lifecycleState === 'recovering') throw new Error(`Cannot boot while in ${this.lifecycleState}`);
    requireCore();
    if (!(wasmBytes instanceof Uint8Array)) wasmBytes = new Uint8Array(wasmBytes);
    if (!wasmBytes.byteLength || wasmBytes.byteLength > AG_MAX_RELOAD_WASM_BYTES) throw new Error(`Invalid Wasm size: ${wasmBytes.byteLength}`);
    this._cacheAcquire(execCid, wasmBytes);
    try {
      let snap0;
      const fresh = await this._bringUp(wasmBytes, 'Boot', ({ ex, slabs, gameId, schemaHash, contract }) => {
        if (gameId === null || !schemaHash || !contract) throw new Error('Metadata/contract export failed');
        const rc = ex.ag_init(this.seed | 0, this.vw | 0, this.vh | 0);
        if (rc !== 0) throw new Error(`ag_init failed: ${rc}`);
        snap0 = this._snap(ex, slabs);
        if (snap0.rc <= 0) throw new Error(`Boot tick-0 checkpoint failed: ${snap0.rc}`);
      });
      const frame0 = fresh.frame;
      this._dropProbation();
      this._cacheRelease(this.activeExecCid);
      this._adopt(fresh, execCid);
      this.gameId = fresh.gameId; this.schemaHash = fresh.schemaHash;
      this.params = new Float64Array(fresh.contract.defaults); this.paramsDirty = false;
      this.mutatorGen = 0; this.fixedDtUs = fresh.ex.ag_fixed_dt_us();
      this.consecutiveRecoveries = 0; this.lifecycleState = 'running';
      if (this.checkpoint) { this._cacheRelease(this.checkpoint.execCid); this.checkpoint = null; }
      this._pinCheckpoint(snap0.bytes, frame0.tick, 0);
      this._restartReplay(snap0.bytes);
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
    if (!this._live) return null;
    const r = this._readExportBytes(this.ex, this.slabs, 'meta', this.ex.ag_telemetry, 512);
    return r.rc === 512 ? new Float64Array(r.bytes.buffer) : null;
  }

  snapshot() {
    const r = this._live ? this._snap() : null;
    return r?.rc > 0 ? r.bytes : null;
  }

  restore(agstBytes) {
    if (this.lifecycleState !== 'running' || !this.ex || !(agstBytes instanceof Uint8Array)) return AG_ERR_BAD_INPUT;
    if (!agstBytes.byteLength || agstBytes.byteLength > AG_MAX_AGST_BYTES) return AG_ERR_LIMIT;
    const rc = this.ex.ag_restore(this.slabs.put('snap', agstBytes), agstBytes.byteLength);
    if (rc !== 0) return rc;
    const { frame } = this._draw();
    if (!frame) return AG_ERR_INTERNAL;
    this.lastFrame = frame; this.lastTick = frame.tick; this.mutatorGen = frame.mutatorGen; this.paramsDirty = false;
    const copy = new Uint8Array(agstBytes);
    this._pinCheckpoint(copy, frame.tick, 0);
    this._restartReplay(copy);
    return 0;
  }

  _recordReplay(aginBytes, ovrBytes, dtUs) {
    if (!this.replayEnabled) return;
    const rec = { execCid: this.activeExecCid, in: new Uint8Array(aginBytes), ovr: ovrBytes ? new Uint8Array(ovrBytes) : null, dtUs };
    this.replayRecords.push(rec); this.replayBytes += logBytes([rec]);
    if (this.replayRecords.length <= AG_REPLAY_MAX_TICKS && this.replayBytes <= AG_REPLAY_MAX_BYTES) return;
    // Over budget: drop what precedes the checkpoint, unless a probation rollback still needs it, or stop recording.
    const cut = this.checkpoint?.logCursor ?? 0, keep = this.probation?.prevLogCursor ?? cut;
    if (cut > 0 && cut <= keep && cut <= this.replayRecords.length) {
      this.replayBytes = Math.max(0, this.replayBytes - logBytes(this.replayRecords.splice(0, cut)));
      this.replayInitialAgst = this.checkpoint.bytes; this.checkpoint.logCursor = 0;
      if (this.probation) this.probation.prevLogCursor -= cut;
    } else {
      this.replayBytes = Math.max(0, this.replayBytes - logBytes([this.replayRecords.pop()])); this.replayEnabled = false;
    }
  }

  async recoverFromFault(reason) {
    this.lastFault = reason;
    const cp = this.checkpoint;
    if (!cp) return this._halt(reason);
    if (this.consecutiveRecoveries >= AG_MAX_RECOVERIES) return this._halt(`Recovery cap reached (${AG_MAX_RECOVERIES}): ${reason}`);
    this.lifecycleState = 'recovering'; this.consecutiveRecoveries++; this.totalRecoveries++;
    const entry = this.wasmCache.get(cp.execCid);
    if (!entry) return this._halt(`AG_ERR_MISSING_EXEC (${AG_ERR_MISSING_EXEC})`);
    try {
      const fresh = await this._bringUpRestore(entry.bytes, cp.bytes);
      if (this.activeExecCid !== cp.execCid) { this._cacheAcquire(cp.execCid, entry.bytes); this._cacheRelease(this.activeExecCid); }
      return this._resume(fresh, cp.execCid, cp.params, cp.logCursor);
    } catch (err) { return this._halt(String(err)); }
  }

  async hotReload(wasmBytes, execCid) {
    if (!(wasmBytes instanceof Uint8Array)) wasmBytes = new Uint8Array(wasmBytes);
    if (!wasmBytes.byteLength || wasmBytes.byteLength > AG_MAX_RELOAD_WASM_BYTES) return refuse(AG_ERR_LIMIT, 'Candidate exceeds 2 MiB limit');
    const cached = this.wasmCache.get(execCid);
    if (cached && !this._bytesEqual(cached.bytes, wasmBytes)) return refuse(AG_ERR_BAD_INPUT, `wasmCache execCid collision for ${execCid}`);
    if (!cached && (this._cacheBytes() + wasmBytes.byteLength > AG_WASM_CACHE_MAX_BYTES || this.wasmCache.size >= AG_WASM_CACHE_MAX_SEGMENTS)) {
      return refuse(AG_ERR_LIMIT, 'wasmCache 16 MiB / 8-segment budget exceeded');
    }
    if (this.lifecycleState === 'probation') { this.pendingCandidate = { wasmBytes: new Uint8Array(wasmBytes), execCid }; return { ok: true, queued: true }; }
    if (this.lifecycleState !== 'running' || !this.ex) return refuse(AG_ERR_UNINIT, `Cannot hot-reload in state ${this.lifecycleState}`);
    let preSnap;
    try { preSnap = this._snap(); }
    catch (err) { await this.recoverFromFault(`Pre-swap snapshot trap: ${err.message || err}`); return refuse(AG_ERR_INTERNAL, 'Pre-swap snapshot trapped'); }
    if (preSnap.rc <= 0) return refuse(preSnap.rc, `Pre-swap snapshot failed (${preSnap.rc})`);
    try { this._cacheAcquire(execCid, wasmBytes); } catch (err) { return refuse(AG_ERR_LIMIT, String(err)); }
    this.lifecycleState = 'reloading_prep';
    try {
      const fresh = await this._bringUpRestore(wasmBytes, preSnap.bytes, true), { frame } = fresh;
      this.probation = { startTick: frame.tick, healthyTicks: 0, prevExecCid: this.activeExecCid, prevSnapshot: preSnap.bytes, prevParams: new Float64Array(this.params), prevLogCursor: this.replayRecords.length, candExecCid: execCid };
      this._adopt(fresh, execCid);
      this.reloadCount++; this.lifecycleState = 'probation';
      return { ok: true, frame };
    } catch (err) { this._cacheRelease(execCid); this.lifecycleState = 'running'; return refuse(AG_ERR_SCHEMA, String(err)); }
  }

  async _revertProbation(reason) {
    const prob = this.probation;
    this.probation = null; this.pendingCandidate = null; this.rollbackCount++; this.lastFault = reason;
    const prevEntry = prob ? this.wasmCache.get(prob.prevExecCid) : null;
    if (!prevEntry) return this._halt(`Probation rollback missing prev exec: ${reason}`);
    try {
      const fresh = await this._bringUpRestore(prevEntry.bytes, prob.prevSnapshot);
      this._cacheRelease(prob.candExecCid);
      return this._resume(fresh, prob.prevExecCid, prob.prevParams, prob.prevLogCursor);
    } catch (err) {
      this._cacheRelease(prob.candExecCid); this._cacheRelease(prob.prevExecCid);
      this.activeExecCid = null; return this._halt(`Probation rollback failed: ${err}`);
    }
  }

  async stepAndRender(aginInput, dtUs, overrideBytes = null) {
    if (!this._live) return null;
    const inProb = this.lifecycleState === 'probation', prob = inProb ? this.probation : null;
    const onFault = (msg) => (inProb ? this._revertProbation(msg) : this.recoverFromFault(msg));
    const aginBytes = aginInput instanceof Uint8Array ? aginInput : encodeAgin(aginInput);
    if (aginBytes.byteLength > 128) return await onFault('AGIN exceeds 128 B cap');
    let ovr = overrideBytes && overrideBytes.byteLength <= 2320 ? overrideBytes : null;
    if (!ovr && this.paramsDirty) { this.mutatorGen = (this.mutatorGen + 1) >>> 0; ovr = encodeAgovParamsOnly(this.mutatorGen, this.params); this.paramsDirty = false; }
    try {
      const inPtr = this.slabs.put('in', aginBytes), ovrLen = ovr?.byteLength ?? 0, ovrPtr = ovrLen > 0 ? this.slabs.put('ovr', ovr) : 0;
      let rc = this.ex.ag_step(inPtr, aginBytes.byteLength, ovrPtr, ovrLen, dtUs | 0);
      if (rc === AG_ERR_BAD_INPUT && ovrLen > 0) { rc = this.ex.ag_step(inPtr, aginBytes.byteLength, 0, 0, dtUs | 0); ovr = null; }
      if (rc < 0) return await onFault(`ag_step returned ${rc}`);
      const { rc: drawn, frame } = this._draw();
      if (drawn < 0) return await onFault(`ag_render returned ${drawn}`);
      if (!frame) return await onFault('ag_render emitted invalid AGDL v1');
      if (prob) {
        if (!isPast(frame.tick, this.lastTick, 0)) return await this._revertProbation('Candidate tick regressed during probation');
        prob.healthyTicks++;
      }
      this.lastFrame = frame; this.lastTick = frame.tick;
      this._recordReplay(aginBytes, ovr, dtUs | 0);
      // A healthy candidate is committed with a checkpoint; otherwise one is due every AG_CHECKPOINT_INTERVAL_TICKS.
      const due = prob ? prob.healthyTicks >= AG_PROBATION_TICKS && isPast(frame.tick, prob.startTick, AG_PROBATION_TICKS)
        : !inProb && this.checkpoint && isPast(frame.tick, this.checkpoint.tick, AG_CHECKPOINT_INTERVAL_TICKS);
      if (!due) return frame;
      const snap = this._snap();
      if (snap.rc <= 0) return prob ? await this._revertProbation(`Probation commit snapshot failed (${snap.rc})`) : frame;
      if (prob) { this.probation = null; this.lifecycleState = 'running'; }
      this._pinCheckpoint(snap.bytes, frame.tick, this.replayRecords.length); this.consecutiveRecoveries = 0;
      if (!prob) return frame;
      this._cacheRelease(prob.prevExecCid);
      const next = this.pendingCandidate; this.pendingCandidate = null;
      if (next) await this.hotReload(next.wasmBytes, next.execCid);
      return this.lastFrame;
    } catch (err) { return await onFault(`Wasm trap: ${err.message || err}`); }
  }

  destroy() {
    this.renderer?.dispose(); this.renderer = null;
    this.slabs?.freeAll();
    this._dropProbation();
    this._cacheRelease(this.activeExecCid); this._cacheRelease(this.checkpoint?.execCid);
    this.slabs = this.ex = this.instance = this.activeExecCid = this.checkpoint = null;
    this.lifecycleState = 'halted';
  }
}

// examples/alien_os/desktop/web/desktop_core.mjs -- Audited T3-Wasm kernel binding & presentation core (TCB).
// Zero innerHTML/outerHTML/insertAdjacentHTML. Holds the WasmDesktopKernel wrapper (private #hostToken,
// size-exact alien_wasm_free (the FFI allocator needs the length to reclaim), endpoint multiplexer, JS reply fence: every afs_* reply is stamped with the kernel-tracked
// authority_gen, UI fence generation, and destination (port, ep, inc, dom, gen); deliverAppFs re-validates all of them plus the LIVE kernel
// lock/framed/quarantine state, and any observed kernel lock, watchdog gap, or in-session quarantine bumps the fence synchronously), the
// fixture OpfsPhotoStore, view qualification helpers, and the EV-R PresentationGate write-cut gate.

const TE = new TextEncoder();
const TD = new TextDecoder();
const FENCE_HOST_OPS = new Set(['host_fs_revoke_slot', 'host_fs_revoke_space', 'host_fs_mount', 'host_fs_mark_persist_uncertain', 'host_framed_latch',
  'host_fs_mark_quarantined_persisted']);
const VALID_FRAME_CLASSES = new Set(['ordinary', 'lock', 'neutral', 'emergency', 'teardown']);
const MAX_EVENT_RING = 256;
const MOUSE_BIT_TO_DOM_BUTTON = [0, 2, 1, 3, 4];

const SEEDED_PHOTOS = [
  { id: 1, name: 'sunrise.png', tag: 'warm', rgba: 0xe87e38ff },
  { id: 2, name: 'coastline.png', tag: 'ocean', rgba: 0x2698b8ff },
  { id: 7, name: 'beach.png', tag: 'sand', rgba: 0xd8b65cff },
  { id: 9, name: 'mountains.png', tag: 'alpine', rgba: 0x6e7ec6ff },
];

export function isSafeInt(v) { return typeof v === 'number' && Number.isSafeInteger(v); }

// Compute sticky framed_ro check per Section 10.1 item 4 (fails closed if any check throws).
export function detectFramedRo(win) {
  if (!win) return false;
  try { return win.self !== win.top || (win.opener !== null && win.opener !== undefined); } catch (_) { return true; }
}

// Strict 1:1 device-pixel view qualification (Sol M2/M10): exact 0-px DPR match and stage/viewport containment.
export function qualifyView(view) {
  if (!view || typeof view !== 'object') return false;
  const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
  const backingW = view.backingW !== undefined ? view.backingW : view.w;
  const backingH = view.backingH !== undefined ? view.backingH : view.h;
  const cssW = view.cssW !== undefined ? view.cssW : (backingW / dpr);
  const cssH = view.cssH !== undefined ? view.cssH : (backingH / dpr);
  const dprExact = Number.isFinite(backingW) && Number.isFinite(backingH) && backingW > 0 && backingH > 0 &&
    Number.isFinite(cssW) && Number.isFinite(cssH) && cssW > 0 && cssH > 0 &&
    Math.round(cssW * dpr) === backingW && Math.round(cssH * dpr) === backingH;
  return Boolean(view.visible && view.top && !view.opener && view.inViewport && view.inStage !== false && view.identityTransform && view.panelOccluded !== true && dprExact);
}

// OPFS persistence adapter for AlienFiles with graceful in-memory fallback and strict framed_ro fencing.
export class OpfsPhotoStore {
  constructor(opts = {}) {
    this.readOnly = Boolean(opts.readOnly);
    this.backend = this.readOnly ? 'fenced-ro' : 'memory';
    this.items = SEEDED_PHOTOS.map((p) => ({ ...p }));
    this._dir = null;
  }
  setReadOnly(flag) { if (flag) { this.readOnly = true; this._dir = null; this.backend = 'fenced-ro'; } }
  async init() {
    if (this.readOnly) { this._dir = null; return (this.backend = 'fenced-ro'); }
    try {
      if (typeof navigator === 'undefined' || !navigator.storage?.getDirectory) return (this.backend = 'memory');
      this._dir = await (await navigator.storage.getDirectory()).getDirectoryHandle('alienos-desktop', { create: true });
      try {
        const parsed = JSON.parse(await (await (await this._dir.getFileHandle('files_index.json', { create: false })).getFile()).text());
        if (Array.isArray(parsed) && parsed.length > 0) this.items = parsed.slice(0, 12);
      } catch (_) { await this._flush(); }
      this.backend = 'opfs';
    } catch (_) { this._dir = null; this.backend = 'memory'; }
    return this.backend;
  }
  async _flush() {
    if (this.readOnly || !this._dir) return;
    try {
      const w = await (await this._dir.getFileHandle('files_index.json', { create: true })).createWritable();
      await w.write(JSON.stringify(this.items));
      await w.close();
    } catch (_) { this.backend = 'memory'; this._dir = null; }
  }
  list() { return this.items.slice(); }
  async addItem(name, tag = 'saved', rgba = 0x58a6ffff) {
    if (this.readOnly) return { ok: false, code: 'ERR_STATE', detail: 'framed_ro refuses OPFS writes' };
    const clean = String(name || 'note.png').replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 20);
    this.items.push({ id: 20 + this.items.length, name: clean, tag: String(tag).slice(0, 10), rgba });
    await this._flush();
    return this.items[this.items.length - 1];
  }
}

// Read-only afs_* ops permitted by the kernel in degraded_ro (mirrors desktop_wasm.aln afs-mutating-op-p).
const RO_AFS_OPS = new Set(['afs_query', 'afs_read', 'afs_inspect_caps', 'afs_telemetry']);

// Wrapper around alien_os_desktop.wasm stateful kernel (os_k_boot, os_k_exec, os_k_read) with private #hostToken.
export class WasmDesktopKernel {
  #hostToken = '';
  #nextHostReqId = 1;
  #epMux = new Map();
  #nextBindGen = 1;
  #uiFenceGen = 1;
  #liveOk = false;
  constructor(instance, opts = {}) {
    this.instance = instance; this.e = instance.exports; this._lastNowMs = 0; this._lastAuthGen = 1;
    this.wasmModule = opts.wasmModule || null;
    this.wasmBytes = opts.wasmBytes || null;
    this.onFence = null;
    if (typeof this.e.alien_lib_init === 'function') this.e.alien_lib_init();
  }

  static async fromBytes(wasmBytes) {
    if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) {
      throw new Error('ERR_CORRUPT: desktop kernel wasm must be Uint8Array or ArrayBuffer');
    }
    const bytes = wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes);
    const mod = await WebAssembly.compile(bytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_CORRUPT: desktop kernel wasm must have zero imports');
    return new WasmDesktopKernel(await WebAssembly.instantiate(mod, {}), { wasmModule: mod, wasmBytes: bytes.slice() });
  }

  async cloneIsolated() {
    if (this.wasmModule) {
      return new WasmDesktopKernel(await WebAssembly.instantiate(this.wasmModule, {}), { wasmModule: this.wasmModule, wasmBytes: this.wasmBytes });
    }
    if (this.wasmBytes) return WasmDesktopKernel.fromBytes(this.wasmBytes);
    throw new Error('ERR_STATE: kernel wasmModule/wasmBytes unavailable for isolated clone');
  }

  _allocBytes(bytes) {
    const p = this.e.alien_wasm_alloc(bytes.length || 1);
    if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    if (bytes.length > 0) new Uint8Array(this.e.memory.buffer, p, bytes.length).set(bytes);
    return p;
  }

  _readBytes(fn) {
    let cap = 8192;
    for (let tries = 0; tries < 8; tries++) {
      const p = this.e.alien_wasm_alloc(cap);
      if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
      const r = Number(fn(p, cap));
      if (r >= 0) {
        const copy = new Uint8Array(this.e.memory.buffer, p, r).slice();
        this.e.alien_wasm_free(p, cap);
        return copy;
      }
      this.e.alien_wasm_free(p, cap);
      if (r < -cap) { cap = -r; continue; }
      throw new Error(`ERR_STATE: kernel read returned ${r}`);
    }
    throw new Error('ERR_SIZE: response exceeded resize loop');
  }

  boot(bootId, opts = {}) {
    if (typeof globalThis.crypto?.getRandomValues !== 'function') {
      throw new Error('ERR_STATE: crypto.getRandomValues is required for boot host_nonce');
    }
    const nonceBytes = new Uint8Array(32); globalThis.crypto.getRandomValues(nonceBytes);
    const hostNonce = [...nonceBytes].map((b) => b.toString(16).padStart(2, '0')).join('');
    const manifestObj = { w: isSafeInt(opts.w) ? opts.w : 512, h: isSafeInt(opts.h) ? opts.h : 300,
      now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000, framed_ro: Boolean(opts.framed_ro), host_nonce: hostNonce };
    if (typeof opts.fs_mode === 'string') manifestObj.fs_mode = opts.fs_mode;
    if (isSafeInt(opts.usable_bytes)) manifestObj.usable_bytes = opts.usable_bytes;
    if (this.#hostToken && opts.omitHostToken !== true) manifestObj.host_token = this.#hostToken;
    const man = TE.encode(JSON.stringify(manifestObj)), mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), opts.framed_ro ? 1n : 0n, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') { this.#hostToken = parsed.host_token; this.#nextHostReqId = 1; delete parsed.host_token; }
      if (parsed && parsed.ok && isSafeInt(parsed.authority_gen)) { this._lastAuthGen = parsed.authority_gen; this.bumpFence('boot'); }
      if (parsed && parsed.ok && isSafeInt(manifestObj.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, manifestObj.now_ms);
      return parsed;
    } finally { this.e.alien_wasm_free(mp, Math.max(1, man.length)); }
  }
  execRawHandle(envelope) {
    const raw = TE.encode(JSON.stringify(envelope)), rp = this._allocBytes(raw);
    try { return Number(this.e.os_k_exec(rp, BigInt(raw.length))); } finally { this.e.alien_wasm_free(rp, Math.max(1, raw.length)); }
  }
  readHandleJson(handleId) { return JSON.parse(TD.decode(this._readBytes((p, c) => this.e.os_k_read(BigInt(handleId), p, BigInt(c))))); }
  execJson(envelope) { const rid = this.execRawHandle(envelope); return rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid); }
  get uiFenceGen() { return this.#uiFenceGen; }
  // Synchronously invalidate every queued/in-flight app FS reply and notify the UI to purge sensitive rows.
  bumpFence(reason = 'fence') {
    this.#uiFenceGen += 1;
    if (typeof this.onFence === 'function') this.onFence(reason, this.#uiFenceGen);
    return this.#uiFenceGen;
  }
  _trackAuthority(r) {
    if (r && isSafeInt(r.authority_gen) && r.authority_gen > this._lastAuthGen) this._lastAuthGen = r.authority_gen;
  }
  execHostCtrl(hostCtrl, nowMs) {
    const ctrl = nowMs !== undefined ? { ...hostCtrl, now_ms: nowMs } : hostCtrl;
    const r = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl });
    if (r && r.ok) {
      if (isSafeInt(r.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, r.now_ms);
      else if (isSafeInt(ctrl.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, ctrl.now_ms);
      this._trackAuthority(r);
      if (FENCE_HOST_OPS.has(ctrl.op) || (ctrl.op === 'host_w1_setup' && r.quarantined === true)) this.bumpFence(ctrl.op);
      else if (ctrl.op === 'host_tick' && r.watchdog_gap === true) this.bumpFence('watchdog_gap');
    }
    return r;
  }
  // Live kernel delivery predicate: SESSION-UNLOCKED, no pending handoff, not framed_ro/quarantined, and FS admits op (read-only ops allowed in degraded_ro).
  liveDeliveryOk(op = null) {
    const s = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_status' } });
    const roOk = typeof op === 'string' && RO_AFS_OPS.has(op);
    const fsOk = !s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || (roOk && s.fs_mount_phase === 'degraded_ro');
    const uiOk = Boolean(s && s.ok && s.lock_state === 1 && s.pending_handoff === 'none' && !s.framed_ro && !s.quarantined);
    const fsQ = Boolean(s && s.fs_mode === 'live' && (s.fs_mount_phase === 'quarantined_in_session' || s.fs_mount_phase === 'quarantined_ro'));
    if (this.#liveOk && (!uiOk || fsQ)) this.bumpFence(fsQ ? 'quarantine' : 'kernel_lock');
    this.#liveOk = uiOk && (!s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || s.fs_mount_phase === 'degraded_ro');
    return uiOk && fsOk;
  }
  execHostOp(op, args = [], nowMs, reqId) {
    const rid = isSafeInt(reqId) && reqId > 0 ? reqId : this.#nextHostReqId++;
    const env = { ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: rid, host_token: this.#hostToken, body: JSON.stringify({ op, args }) };
    if (isSafeInt(nowMs)) { env.now_ms = nowMs; env.wall_ms = nowMs; }
    const r = this.execJson(env);
    if (r && r.status === 'OK' && isSafeInt(nowMs)) this._lastNowMs = Math.max(this._lastNowMs, nowMs);
    if (r && r.status === 'OK' && op === 'ui_host_sak') this.bumpFence('sak');
    return r;
  }

  readFramebufferRgba(w, h) {
    if (!isSafeInt(w) || !isSafeInt(h) || w <= 0 || h <= 0) throw new Error('ERR_ARG: invalid framebuffer dimensions');
    const total = w * h * 4;
    const rid = this.execRawHandle({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_fb_slice', offset: 0, len: total } });
    if (rid <= 0) throw new Error(`ERR_STATE: host_fb_slice failed (${rid})`);
    const p = this.e.alien_wasm_alloc(total);
    if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    try {
      const r = Number(this.e.os_k_read(BigInt(rid), p, BigInt(total)));
      if (r !== total) throw new Error(`ERR_STATE: truncated framebuffer slice (expected ${total}, got ${r})`);
      return new Uint8Array(this.e.memory.buffer, p, total).slice();
    } finally { this.e.alien_wasm_free(p, total); }
  }

  readFsSlice(offset, len, dirtySeq, purpose = 'normal') {
    if (!isSafeInt(offset) || !isSafeInt(len) || len <= 0 || !isSafeInt(dirtySeq)) throw new Error('ERR_ARG: invalid readFsSlice args');
    const rid = this.execRawHandle({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_fs_export_slice', offset, len, dirty_seq: dirtySeq, purpose } });
    if (rid <= 0) throw new Error(`ERR_STATE: host_fs_export_slice failed (${rid})`);
    const p = this.e.alien_wasm_alloc(len);
    if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    try {
      const r = Number(this.e.os_k_read(BigInt(rid), p, BigInt(len)));
      if (r < 0) throw new Error(`ERR_STATE: fs slice read failed (${r})`);
      return new Uint8Array(this.e.memory.buffer, p, r).slice();
    } finally { this.e.alien_wasm_free(p, len); }
  }

  bindAppPort(portHandle, { ep, inc = 1, dom = ep, gen = 1 }) {
    const bindGen = this.#nextBindGen++;
    this.#epMux.set(portHandle, { ep, inc, dom, gen, bindGen });
    return bindGen;
  }

  execAppFs(portHandle, reqId, op, args = {}, opts = {}) {
    const b = this.#epMux.get(portHandle);
    if (!b) return { ok: false, code: 'ERR_PRINCIPAL', detail: 'unbound app port' };
    const env = { ep: b.ep, inc: b.inc, dom: b.dom, gen: b.gen, req_id: reqId, host_token: this.#hostToken, body: JSON.stringify({ op, args }) };
    if (isSafeInt(opts.nowMs)) { env.now_ms = opts.nowMs; env.wall_ms = isSafeInt(opts.wallMs) ? opts.wallMs : opts.nowMs; }
    const authGen = this._lastAuthGen, uiFenceGen = this.#uiFenceGen;
    const rid = this.execRawHandle(env);
    // Deferred delivery: hand back the unread kernel handle; observe any transition now and recheck again after read.
    if (opts.deferRead === true) {
      this.liveDeliveryOk(op);
      return { port: portHandle, ...b, op, authGen, uiFenceGen, rid };
    }
    const body = rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid);
    // A watchdog-gap lock or in-session quarantine observed by this very request fences every earlier reply now.
    if (body && (body.detail === 'watchdog gap fenced' || body.outcome_kind === 3)) this.bumpFence(body.outcome_kind === 3 ? 'quarantine' : 'watchdog');
    this.liveDeliveryOk(op);
    return { port: portHandle, ...b, op, authGen, uiFenceGen, body };
  }
  // Delivery-time fence: null unless authority_gen, UI fence, irreversible binding gen, destination tuple, and live kernel+FS state all admit the reply.
  deliverAppFs(reply) {
    if (!reply || reply.authGen !== this._lastAuthGen || reply.uiFenceGen !== this.#uiFenceGen) return null;
    const b = this.#epMux.get(reply.port);
    if (!b || b.bindGen !== reply.bindGen || b.ep !== reply.ep || b.inc !== reply.inc || b.dom !== reply.dom || b.gen !== reply.gen) return null;
    if (!this.liveDeliveryOk(reply.op) || reply.uiFenceGen !== this.#uiFenceGen) return null;
    if (reply.body === undefined && isSafeInt(reply.rid)) {
      let body;
      try { body = reply.rid <= 0 ? { ok: false, code: `ERR_WIRE_${reply.rid}` } : this.readHandleJson(reply.rid); } catch (_) { return null; }
      if (body && (body.detail === 'watchdog gap fenced' || body.outcome_kind === 3)) this.bumpFence(body.outcome_kind === 3 ? 'quarantine' : 'watchdog');
      if (!this.liveDeliveryOk(reply.op) || reply.uiFenceGen !== this.#uiFenceGen || reply.authGen !== this._lastAuthGen) return null;
      return body;
    }
    return reply.body;
  }
}

// Authority-checked presentation & W1 single-settlement gate (Sol M1).
export class PresentationGate {
  constructor() {
    this.authorityGen = 1;
    this.permittedClass = 'lock';
    this.hwmSubByAuth = new Map();
    this.requiredIndicators = new Set();
    this.pendingDraws = new Map();
    this.activeDrawId = 0;
    this.nextDrawId = 1;
    this.settledCount = new Map();
    this.rejectedCount = 0;
    this.writtenFrames = 0;
  }

  _recordSatisfies(rec, authGen, frameClass, reqSet) {
    return rec.authGen === authGen && rec.frameClass === frameClass && [...reqSet].every((ind) => rec.indicators.includes(ind));
  }

  installAuthority(authGen, frameClass, requiredIndicators = []) {
    if (!isSafeInt(authGen) || authGen < this.authorityGen) return false;
    if (!VALID_FRAME_CLASSES.has(frameClass) || !Array.isArray(requiredIndicators)) return false;
    const nextReq = new Set(requiredIndicators);
    this.authorityGen = authGen;
    this.permittedClass = frameClass;
    this.requiredIndicators = nextReq;
    for (const rec of this.pendingDraws.values()) {
      if (!rec.settled && !this._recordSatisfies(rec, authGen, frameClass, nextReq)) {
        rec.retiredByTakeover = true;
        if (rec.drawId === this.activeDrawId) this.settleDraw(rec.drawId, 'cancelled', null);
      }
    }
    while (this.hwmSubByAuth.size > 8) {
      const oldest = this.hwmSubByAuth.keys().next().value;
      if (oldest === authGen) break;
      this.hwmSubByAuth.delete(oldest);
    }
    return true;
  }

  setRequiredIndicators(requiredIndicators = []) {
    return this.installAuthority(this.authorityGen, this.permittedClass, requiredIndicators);
  }

  tryWriteCut(frame, viewSnap, putFn) {
    const drawId = this.nextDrawId++;
    const hwm = this.hwmSubByAuth.get(frame.authorityGen) || 0;
    const indsOk = Array.isArray(frame.indicators);
    const inds = indsOk ? frame.indicators.slice() : [];
    const missingInd = !indsOk || [...this.requiredIndicators].some((ind) => !inds.includes(ind));
    const slotBusy = this.activeDrawId !== 0 && this.pendingDraws.has(this.activeDrawId) && !this.pendingDraws.get(this.activeDrawId).settled;
    const panelOccluded = Boolean(viewSnap && viewSnap.panelOccluded === true);
    const allowed = frame.authorityGen === this.authorityGen && frame.frameClass === this.permittedClass &&
      isSafeInt(frame.submissionId) && frame.submissionId > hwm && frame.stripVerified === true && !missingInd && !slotBusy && !panelOccluded;
    if (!allowed) {
      this.rejectedCount++;
      const reason = panelOccluded ? 'PANEL_OCCLUDED' : !frame.stripVerified ? 'STRIP_UNVERIFIED' : missingInd ? 'MISSING_INDICATOR' : slotBusy ? 'SLOT_BUSY' : 'RETIRED';
      this.pendingDraws.set(drawId, { drawId, authGen: frame.authorityGen, frameClass: frame.frameClass, subId: frame.submissionId, indicators: inds, written: false, settled: false, retiredByTakeover: false, viewSnap });
      return { drawId, written: false, reason };
    }
    putFn(frame);
    this.hwmSubByAuth.set(frame.authorityGen, frame.submissionId);
    this.writtenFrames++;
    this.pendingDraws.set(drawId, { drawId, authGen: frame.authorityGen, frameClass: frame.frameClass, subId: frame.submissionId, indicators: inds, written: true, settled: false, retiredByTakeover: false, viewSnap });
    this.activeDrawId = drawId;
    return { drawId, written: true, reason: 'WRITTEN' };
  }

  settleDraw(drawId, kind, currentViewSnap) {
    const rec = this.pendingDraws.get(drawId);
    if (!rec || rec.settled) return { settledNow: false, qualified: false };
    rec.settled = true;
    if (this.activeDrawId === drawId) this.activeDrawId = 0;
    this.settledCount.set(drawId, (this.settledCount.get(drawId) || 0) + 1);
    while (this.settledCount.size > 64) {
      const oldestSettled = this.settledCount.keys().next().value;
      if (oldestSettled === drawId) break;
      this.settledCount.delete(oldestSettled);
    }
    const qualifiedView = rec.viewSnap !== null && typeof rec.viewSnap === 'object' && rec.viewSnap.qualified === true &&
      currentViewSnap !== null && typeof currentViewSnap === 'object' && currentViewSnap.qualified === true &&
      JSON.stringify(rec.viewSnap) === JSON.stringify(currentViewSnap);
    const qualified = kind === 'report' && rec.written && !rec.retiredByTakeover && qualifiedView;
    if (this.pendingDraws.size > 32) {
      let excess = this.pendingDraws.size - 32;
      for (const [k, v] of this.pendingDraws) {
        if (excess <= 0) break;
        if (v.settled && k !== this.activeDrawId) { this.pendingDraws.delete(k); excess--; }
      }
    }
    return { settledNow: true, qualified, written: rec.written };
  }
}

// Falsifiable W6 Decoder Pool Controller (Section 11.3 W6).
export class DecoderPoolController {
  constructor(maxRetiring = 2) { this.maxRetiring = maxRetiring; this.retiringSlots = 0; this.activeJobId = 0; this.completedCount = 0; this.abortedCount = 0; }
  canAdmit() { return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring; }
  startJob(jobId) { if (!this.canAdmit()) return false; this.activeJobId = jobId; return true; }
  completeJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.completedCount++; return true; }
  abortJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.retiringSlots++; this.abortedCount++; return true; }
  onRetiringSettled() { if (this.retiringSlots <= 0) return false; this.retiringSlots--; return true; }
}

// Section 10.1 item 1 input normalizer with canvas-local device-pixel mapping, isTrusted filter, SAK chords & 256 ring.
export class InputNormalizer {
  constructor() {
    this.viewEpoch = 1; this.lastViewSig = ''; this.lastButtons = 0;
    this.heldKeys = new Set(); this.activeContacts = new Set();
    this.composing = false; this.droppedUntrusted = 0; this.events = [];
  }
  _pushEvent(rec) { this.events.push(rec); if (this.events.length > MAX_EVENT_RING) this.events.splice(0, this.events.length - MAX_EVENT_RING); }
  measureView(view) {
    const bw = view.backingW !== undefined ? view.backingW : view.w, bh = view.backingH !== undefined ? view.backingH : view.h;
    const cw = view.cssW !== undefined ? view.cssW : bw, ch = view.cssH !== undefined ? view.cssH : bh;
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${bw}x${bh}|${cw}x${ch}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.opener ? 1 : 0}|${view.inViewport ? 1 : 0}|${view.inStage !== false ? 1 : 0}|${view.identityTransform ? 1 : 0}|${view.panelOccluded ? 1 : 0}`;
    if (this.lastViewSig && sig !== this.lastViewSig) this.viewEpoch++;
    this.lastViewSig = sig;
    return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(view) };
  }
  onPointerEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) { this.droppedUntrusted++; return []; }
    const vm = this.measureView(view), out = [];
    const t = typeof ev.timeStamp === 'number' && Number.isFinite(ev.timeStamp) ? ev.timeStamp : 0;
    const ptype = ev.pointerType || 'mouse', pid = isSafeInt(ev.pointerId) ? ev.pointerId : 1;
    const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
    const ox = typeof view.ox === 'number' && Number.isFinite(view.ox) ? view.ox : 0;
    const oy = typeof view.oy === 'number' && Number.isFinite(view.oy) ? view.oy : 0;
    const rawX = typeof ev.clientX === 'number' && Number.isFinite(ev.clientX) ? ev.clientX : 0;
    const rawY = typeof ev.clientY === 'number' && Number.isFinite(ev.clientY) ? ev.clientY : 0;
    const localX = Math.floor((rawX - ox) * dpr), localY = Math.floor((rawY - oy) * dpr);
    if (ev.type === 'pointercancel' || ev.type === 'lostpointercapture') {
      this.activeContacts.delete(pid); if (ptype === 'mouse') this.lastButtons = 0;
      const rec = { kind: 'PTR-RETIRE', pointerType: ptype, pointerId: pid, viewEpoch: vm.viewEpoch, t };
      this._pushEvent(rec); return [rec];
    }
    if (ptype === 'mouse' && typeof ev.buttons === 'number') {
      const prev = this.lastButtons, cur = ev.buttons & 0x1f, diff = prev ^ cur;
      for (let bit = 0; bit < 5; bit++) {
        if ((diff & (1 << bit)) !== 0) {
          out.push({ kind: (cur & (1 << bit)) !== 0 ? 'PTR-DOWN' : 'PTR-UP', pointerType: ptype, pointerId: pid, button: MOUSE_BIT_TO_DOM_BUTTON[bit], x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
        }
      }
      this.lastButtons = cur;
      if (diff === 0 && ev.type === 'pointermove') out.push({ kind: 'PTR-MOVE', pointerType: ptype, pointerId: pid, x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
    } else {
      const kind = ev.type === 'pointerdown' ? 'PTR-DOWN' : ev.type === 'pointerup' ? 'PTR-UP' : 'PTR-MOVE';
      if (kind === 'PTR-DOWN') this.activeContacts.add(pid);
      if (kind === 'PTR-UP') this.activeContacts.delete(pid);
      out.push({ kind, pointerType: ptype, pointerId: pid, button: ev.button || 0, x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
    }
    for (const r of out) this._pushEvent(r);
    return out;
  }
  onKeyEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) { this.droppedUntrusted++; return null; }
    const vm = this.measureView(view);
    const ime = ev.isComposing || this.composing || ev.keyCode === 229 ? 'ime_owned' : 'ordinary';
    const sakChord = Boolean(ev.ctrlKey && ev.altKey && (ev.code === 'KeyL' || ev.key === 'l' || ev.key === 'L' || ev.code === 'Delete' || ev.key === 'Delete' || (ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape'))));
    const sakMenuChord = Boolean(ev.ctrlKey && ev.altKey && !ev.shiftKey && (ev.code === 'KeyS' || ev.key === 's' || ev.key === 'S'));
    const isSak = ev.type === 'keydown' && !ev.repeat && sakChord, isSakMenu = ev.type === 'keydown' && !ev.repeat && sakMenuChord;
    if ((isSak || isSakMenu) && typeof ev.preventDefault === 'function') ev.preventDefault();
    if (ev.type === 'keydown') this.heldKeys.add(ev.code || ev.key);
    if (ev.type === 'keyup') this.heldKeys.delete(ev.code || ev.key);
    const rec = { kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: isSakMenu, code: ev.code || '', key: ev.key || '', altKey: Boolean(ev.altKey), ctrlKey: Boolean(ev.ctrlKey), shiftKey: Boolean(ev.shiftKey), repeat: Boolean(ev.repeat), ime, viewEpoch: vm.viewEpoch, t: typeof ev.timeStamp === 'number' ? ev.timeStamp : 0 };
    this._pushEvent(rec); return rec;
  }
  onBlur(view) {
    const vm = this.measureView(view);
    this.heldKeys.clear(); this.activeContacts.clear(); this.lastButtons = 0; this.composing = false;
    const rec = { kind: 'PTR-RETIRE', reason: 'blur', viewEpoch: vm.viewEpoch };
    this._pushEvent(rec); return rec;
  }
  onFocusRegain(view, buttons = 0) {
    const vm = this.measureView(view); this.lastButtons = buttons & 0x1f;
    const rec = { kind: 'REGAIN', heldButtons: this.lastButtons, viewEpoch: vm.viewEpoch };
    this._pushEvent(rec); return rec;
  }
}

// Compute device-pixel backing dimensions of the browser stage.
export function computeStageDims(win, stage) {
  const dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1;
  const sr = stage ? stage.getBoundingClientRect() : { width: win.innerWidth, height: win.innerHeight };
  return { cw: Math.max(512, Math.min(1280, Math.floor((sr.width || win.innerWidth) * dpr))), ch: Math.max(200, Math.min(800, Math.floor((sr.height || win.innerHeight) * dpr))), dpr };
}

// Measure live browser view qualification metrics for EV-R presentation checks.
export function measureLiveView(win, doc, canvas, stage) {
  const liveFramed = detectFramedRo(win), rect = canvas.getBoundingClientRect(), srect = stage?.getBoundingClientRect() || null;
  const dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1, vv = win.visualViewport;
  const scaleOk = !vv || Math.abs((vv.scale || 1) - 1) < 0.001, vpW = vv ? vv.width : win.innerWidth, vpH = vv ? vv.height : win.innerHeight;
  const inVp = rect.width > 0 && rect.height > 0 && rect.left >= -0.5 && rect.top >= -0.5 && rect.right <= vpW + 0.5 && rect.bottom <= vpH + 0.5 && scaleOk;
  const inStage = !srect || (rect.left >= srect.left - 0.5 && rect.top >= srect.top - 0.5 && rect.right <= srect.right + 0.5 && rect.bottom <= srect.bottom + 0.5);
  const tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
  let panelOccluded = false;
  if (doc && typeof doc.querySelectorAll === 'function' && rect.width > 0 && rect.height > 0) {
    for (const p of doc.querySelectorAll('.lab-panel')) {
      if (p.hidden) continue;
      const pr = p.getBoundingClientRect();
      if (pr.width <= 0 || pr.height <= 0) continue;
      if (rect.left < pr.right - 0.5 && rect.right > pr.left + 0.5 && rect.top < pr.bottom - 0.5 && rect.bottom > pr.top + 0.5) {
        panelOccluded = true;
        break;
      }
    }
  }
  const v = {
    visible: doc.visibilityState === 'visible', w: canvas.width || Math.round(rect.width * dpr), h: canvas.height || Math.round(rect.height * dpr),
    backingW: canvas.width, backingH: canvas.height, cssW: rect.width, cssH: rect.height, dpr, ox: rect.left || 0, oy: rect.top || 0,
    top: !liveFramed, opener: Boolean(win.opener), inViewport: inVp, inStage, identityTransform: !tf || tf === 'none' || tf === 'matrix(1, 0, 0, 1, 0, 0)',
    panelOccluded,
  };
  return { ...v, qualified: qualifyView(v) };
}

// Deliver verified quarantine export bytes to the operator; a.click() alone never unlocks Discard without explicit confirmation.
async function deliverQuarantineExport(doc, res, opts) {
  if (!res || !res.ok || !(res.rawExport instanceof Uint8Array) || res.rawExport.byteLength <= 0) {
    throw new Error('ERR_STATE: quarantine export returned empty bytes');
  }
  const payload = { filename: 'alienfs-quarantine-export.bin', storeUuid: res.storeUuid || '', sha256: res.sha256 || '', bytes: res.rawExport.slice(), candidates: res.candidates || [] };
  if (typeof opts?.onExport === 'function') {
    if ((await opts.onExport(payload)) !== true) throw new Error('ERR_STATE: operator export sink did not confirm quarantine payload');
    return { payload, confirmed: true };
  }
  const urlApi = opts?.urlApi !== undefined ? opts.urlApi : (typeof URL !== 'undefined' ? URL : null);
  if (typeof Blob !== 'undefined' && urlApi && typeof urlApi.createObjectURL === 'function' && typeof doc.createElement === 'function') {
    const a = doc.createElement('a');
    if (a && typeof a.click === 'function') {
      const url = urlApi.createObjectURL(new Blob([payload.bytes], { type: 'application/octet-stream' }));
      try {
        if (typeof url === 'string' && url.length > 0) {
          a.href = url; a.download = payload.filename; a.click();
          if (typeof opts?.confirmDelivery === 'function') {
            if ((await opts.confirmDelivery(payload)) !== true) throw new Error('ERR_STATE: operator did not confirm download');
            return { payload, confirmed: true };
          }
          return { payload, confirmed: false };
        }
      } finally { if (typeof urlApi.revokeObjectURL === 'function') urlApi.revokeObjectURL(url); }
    }
  }
  throw new Error('ERR_STATE: no confirmed download channel or export sink available');
}

// Host-owned DOM operator recovery controls (zero innerHTML), bound strictly to the current DesktopFsBridge recovery phase.
export function mountRecoveryControls(doc, container, bridge, onResult = null, opts = {}) {
  if (!doc || !container || !bridge) return { sync: () => {}, buttons: {}, lastExport: null };
  const specs = [
    ['confirm-intent', 'Confirm Recovery Intent', 'intent', (ev) => bridge.confirmIntentRecovery(ev)],
    ['repair-degraded', 'Repair Degraded Slot', 'degraded_slot', (ev) => bridge.repairDegradedSlot(ev)],
    ['export-quarantine', 'Export Quarantine', 'quarantined', (ev) => bridge.exportQuarantinedStore(ev)],
    ['confirm-export-saved', 'Confirm Export Saved', 'quarantined', null],
    ['discard-quarantine', 'Discard Quarantine', 'quarantined', (ev) => bridge.discardQuarantinedStore(ev)],
  ];
  const group = doc.createElement('div');
  group.id = 'fs-recovery-controls';
  group.className = 'control-group';
  const buttons = {};
  const ctrl = { group, buttons, sync: null, lastExport: null };
  let exported = false, pendingConfirm = false;
  const sync = () => {
    const reason = bridge.recoveryReason || 'none';
    group.hidden = reason === 'none';
    for (const [attr, , phase] of specs) {
      const btn = buttons[attr];
      const show = reason === phase && (attr === 'confirm-export-saved' ? (pendingConfirm && !exported) : (attr !== 'discard-quarantine' || exported));
      btn.hidden = !show;
      btn.disabled = !show;
    }
  };
  ctrl.sync = sync;
  for (const [attr, label, , run] of specs) {
    const btn = doc.createElement('button');
    btn.type = 'button';
    btn.className = 'ctrl-btn ctrl-btn-warn';
    btn.textContent = label;
    btn.dataset.alienConfirm = attr;
    btn.addEventListener('click', (ev) => {
      if (attr === 'confirm-export-saved') {
        const trusted = ev?.isTrusted === true && (ev.type === 'click' || ev.type === 'keydown') && ev.target?.dataset?.alienConfirm === 'confirm-export-saved';
        if (!trusted || !pendingConfirm || !ctrl.lastExport) {
          sync();
          if (onResult) onResult(attr, null, new Error(trusted ? 'ERR_STATE: no pending export to confirm' : 'ERR_RIGHTS: requires a trusted operator confirmation gesture'));
          return;
        }
        exported = true; pendingConfirm = false;
        sync();
        if (onResult) onResult(attr, { ok: true, confirmed: true }, null);
        return;
      }
      Promise.resolve().then(() => run(ev)).then(async (res) => {
        if (attr === 'export-quarantine') {
          const { payload, confirmed } = await deliverQuarantineExport(doc, res, opts);
          ctrl.lastExport = payload;
          exported = Boolean(confirmed);
          pendingConfirm = !confirmed;
        }
        if (attr === 'discard-quarantine' && res && res.ok) { exported = false; pendingConfirm = false; ctrl.lastExport = null; }
        sync();
        if (onResult) onResult(attr, res, null);
      }).catch((err) => {
        if (attr === 'export-quarantine') { exported = false; pendingConfirm = false; ctrl.lastExport = null; }
        sync();
        if (onResult) onResult(attr, null, err);
      });
    });
    buttons[attr] = btn;
    group.appendChild(btn);
  }
  container.appendChild(group);
  sync();
  return ctrl;
}

// examples/alien_os/desktop/web/desktop_core.mjs -- Audited T3-Wasm kernel binding, presentation core,
// and shared zero-HTML-sink DOM / verified Wasm helpers (TCB).

import { isSafeInt, detectFramedRo, qualifyView, InputNormalizer } from './desktop_wm_input.mjs';
import { OpfsPhotoStore, DecoderPoolController, sha256HexBrowser } from './desktop_media_bridge.mjs';
export { isSafeInt, detectFramedRo, qualifyView, InputNormalizer, OpfsPhotoStore, DecoderPoolController };

const TE = new TextEncoder(), TD = new TextDecoder();
export const HEX64_RE = /^[0-9a-f]{64}$/;
const FENCE_HOST_OPS = new Set([
  'host_fs_revoke_slot', 'host_fs_revoke_space', 'host_fs_mount',
  'host_fs_mark_persist_uncertain', 'host_framed_latch', 'host_fs_mark_quarantined_persisted',
]);
const VALID_FRAME_CLASSES = new Set(['ordinary', 'lock', 'neutral', 'emergency', 'teardown']);
const RO_AFS_OPS = new Set(['afs_query', 'afs_read', 'afs_inspect_caps', 'afs_telemetry']);

export function bytesToHex(u8) {
  let s = '';
  for (let i = 0; i < u8.length; i++) s += u8[i].toString(16).padStart(2, '0');
  return s;
}

const FORBIDDEN_DOM_KEYS = new Set(['innerHTML', 'outerHTML', 'insertAdjacentHTML', 'srcdoc', '__proto__', 'constructor', 'prototype']);
const assertSafeDomKey = (k) => {
  if (FORBIDDEN_DOM_KEYS.has(k) || /^on/i.test(k)) throw new TypeError(`ERR_POLICY: forbidden DOM key ${k}`);
};

// Zero-innerHTML DOM builder compatible with real browsers and headless Node mock DOMs.
export function domEl(doc, tag, opts = null, ...children) {
  const n = doc.createElement(tag);
  if (typeof opts === 'string') {
    n.className = opts;
  } else if (opts && typeof opts === 'object') {
    for (const [k, v] of Object.entries(opts)) {
      if (v === undefined || v === null) continue;
      if (k === 'cls' || k === 'className') n.className = String(v);
      else if (k === 'text') n.textContent = String(v);
      else if (k === 'style' && typeof v === 'object' && n.style) Object.assign(n.style, v);
      else if (k === 'dataset' && typeof v === 'object' && n.dataset) Object.assign(n.dataset, v);
      else if (k === 'attrs' && typeof v === 'object' && typeof n.setAttribute === 'function') {
        for (const [ak, av] of Object.entries(v)) { assertSafeDomKey(ak); n.setAttribute(ak, String(av)); }
      } else if (k === 'on' && typeof v === 'object') {
        for (const [ev, fn] of Object.entries(v)) if (typeof fn === 'function') n.addEventListener(ev, fn);
      } else if ((k.startsWith('data-') || k.startsWith('aria-') || k === 'role') && typeof n.setAttribute === 'function') {
        n.setAttribute(k, String(v));
      } else {
        assertSafeDomKey(k);
        n[k] = v;
      }
    }
  }
  const add = (c) => {
    if (c === null || c === undefined || c === false) return;
    if (Array.isArray(c)) { for (const x of c) add(x); return; }
    if (typeof c === 'string') {
      if (typeof doc.createTextNode === 'function') n.appendChild(doc.createTextNode(c));
      else n.textContent = (n.textContent || '') + c;
    } else n.appendChild(c);
  };
  add(children);
  return n;
}

export function wasmAllocCopy(e, bytes) {
  const p = e.alien_wasm_alloc(bytes.length || 1);
  if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
  if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
  return p;
}

export function wasmReadResize(e, fn, initCap = 8192, maxTries = 8) {
  let cap = initCap;
  for (let tries = 0; tries < maxTries; tries++) {
    const p = e.alien_wasm_alloc(cap);
    if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    let r;
    try {
      r = Number(fn(p, cap));
      if (r >= 0) return new Uint8Array(e.memory.buffer, p, r).slice();
    } finally {
      e.alien_wasm_free(p, cap);
    }
    if (r < -cap) { cap = -r; continue; }
    throw new Error(`ERR_STATE: kernel read returned ${r}`);
  }
  throw new Error('ERR_SIZE: response exceeded resize loop');
}

export async function fetchVerifiedWasm({
  url, expectedCid = '', fetchFn = globalThis.fetch, label = url, requireZeroImports = true, maxBytes = 0,
  requirePin = true, allowOmittedOk = false,
}) {
  if (requirePin ? (!expectedCid || !HEX64_RE.test(expectedCid)) : (expectedCid && !HEX64_RE.test(expectedCid))) {
    throw new Error(`ERR_CORRUPT: invalid manifest cid for ${label}`);
  }
  if (typeof fetchFn !== 'function') throw new Error(`ERR_STATE: fetch unavailable for ${label}`);
  const resp = await fetchFn(url);
  if (!resp || (allowOmittedOk ? (typeof resp.ok === 'boolean' && !resp.ok) : !resp.ok)) {
    throw new Error(`ERR_NET: failed to fetch ${label} (${resp ? resp.status : 'no response'})`);
  }
  const bytes = new Uint8Array(await resp.arrayBuffer());
  if (maxBytes > 0 && bytes.byteLength > maxBytes) throw new Error(`ERR_SIZE: ${label} exceeds ${maxBytes} B`);
  const cid = expectedCid ? await sha256HexBrowser(bytes) : '';
  if (expectedCid && cid !== expectedCid) {
    throw new Error(`ERR_CORRUPT: ${label} SHA-256 mismatch (got ${cid.slice(0, 12)}, expected ${expectedCid.slice(0, 12)})`);
  }
  const mod = await WebAssembly.compile(bytes);
  const imps = WebAssembly.Module.imports(mod);
  if (requireZeroImports && imps.length !== 0) {
    throw new Error(`ERR_CORRUPT: ${label} must have 0 Wasm imports (got ${imps.length})`);
  }
  return { bytes, cid, mod };
}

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
    this.wasmModule = opts.wasmModule || null; this.wasmBytes = opts.wasmBytes || null; this.onFence = null;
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

  _allocBytes(bytes) { return wasmAllocCopy(this.e, bytes); }
  _readBytes(fn) { return wasmReadResize(this.e, fn, 8192, 8); }

  boot(bootId, opts = {}) {
    if (typeof globalThis.crypto?.getRandomValues !== 'function') {
      throw new Error('ERR_STATE: crypto.getRandomValues is required for boot host_nonce');
    }
    const nonce = new Uint8Array(32); globalThis.crypto.getRandomValues(nonce);
    const m = {
      w: isSafeInt(opts.w) ? opts.w : 512, h: isSafeInt(opts.h) ? opts.h : 300,
      now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000, framed_ro: Boolean(opts.framed_ro), host_nonce: bytesToHex(nonce),
    };
    if (typeof opts.fs_mode === 'string') m.fs_mode = opts.fs_mode;
    if (isSafeInt(opts.usable_bytes)) m.usable_bytes = opts.usable_bytes;
    if (this.#hostToken && opts.omitHostToken !== true) m.host_token = this.#hostToken;
    const man = TE.encode(JSON.stringify(m)), mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), opts.framed_ro ? 1n : 0n, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') { this.#hostToken = parsed.host_token; this.#nextHostReqId = 1; delete parsed.host_token; }
      if (parsed?.ok && isSafeInt(parsed.authority_gen)) { this._lastAuthGen = parsed.authority_gen; this.bumpFence('boot'); }
      if (parsed?.ok && isSafeInt(m.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, m.now_ms);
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

  bumpFence(reason = 'fence') {
    this.#uiFenceGen += 1;
    if (typeof this.onFence === 'function') this.onFence(reason, this.#uiFenceGen);
    return this.#uiFenceGen;
  }

  execHostCtrl(hostCtrl, nowMs) {
    const ctrl = nowMs !== undefined ? { ...hostCtrl, now_ms: nowMs } : hostCtrl;
    const r = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl });
    if (r?.ok) {
      if (isSafeInt(r.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, r.now_ms);
      else if (isSafeInt(ctrl.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, ctrl.now_ms);
      if (isSafeInt(r.authority_gen) && r.authority_gen > this._lastAuthGen) this._lastAuthGen = r.authority_gen;
      if (FENCE_HOST_OPS.has(ctrl.op) || (ctrl.op === 'host_w1_setup' && r.quarantined === true)) this.bumpFence(ctrl.op);
      else if (ctrl.op === 'host_tick' && r.watchdog_gap === true) this.bumpFence('watchdog_gap');
    }
    return r;
  }

  liveDeliveryOk(op = null) {
    const s = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_status' } });
    const roOk = typeof op === 'string' && RO_AFS_OPS.has(op);
    const fsOk = !s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || (roOk && s.fs_mount_phase === 'degraded_ro');
    const uiOk = Boolean(s?.ok && s.lock_state === 1 && s.pending_handoff === 'none' && !s.framed_ro && !s.quarantined);
    const fsQ = Boolean(s?.fs_mode === 'live' && (s.fs_mount_phase === 'quarantined_in_session' || s.fs_mount_phase === 'quarantined_ro'));
    if (this.#liveOk && (!uiOk || fsQ)) this.bumpFence(fsQ ? 'quarantine' : 'kernel_lock');
    this.#liveOk = uiOk && (!s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || s.fs_mount_phase === 'degraded_ro');
    return uiOk && fsOk;
  }

  execHostOp(op, args = [], nowMs, reqId) {
    const rid = isSafeInt(reqId) && reqId > 0 ? reqId : this.#nextHostReqId++;
    const env = { ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: rid, host_token: this.#hostToken, body: JSON.stringify({ op, args }) };
    if (isSafeInt(nowMs)) { env.now_ms = nowMs; env.wall_ms = nowMs; }
    const r = this.execJson(env);
    if (r?.status === 'OK' && isSafeInt(nowMs)) this._lastNowMs = Math.max(this._lastNowMs, nowMs);
    if (r?.status === 'OK' && op === 'ui_host_sak') this.bumpFence('sak');
    return r;
  }

  _readSlice(hostCtrl, len, exact, label) {
    const rid = this.execRawHandle({ ep: 'host', host_token: this.#hostToken, host_ctrl: hostCtrl });
    if (rid <= 0) throw new Error(`ERR_STATE: ${hostCtrl.op} failed (${rid})`);
    const p = this.e.alien_wasm_alloc(len);
    if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    try {
      const r = Number(this.e.os_k_read(BigInt(rid), p, BigInt(len)));
      if (exact ? r !== len : r < 0) throw new Error(`ERR_STATE: ${label} (expected ${len}, got ${r})`);
      return new Uint8Array(this.e.memory.buffer, p, r).slice();
    } finally { this.e.alien_wasm_free(p, len); }
  }

  readFramebufferRgba(w, h) {
    if (!isSafeInt(w) || !isSafeInt(h) || w <= 0 || h <= 0) throw new Error('ERR_ARG: invalid framebuffer dimensions');
    const total = w * h * 4;
    return this._readSlice({ op: 'host_fb_slice', offset: 0, len: total }, total, true, 'truncated framebuffer slice');
  }

  readFsSlice(offset, len, dirtySeq, purpose = 'normal') {
    if (!isSafeInt(offset) || !isSafeInt(len) || len <= 0 || !isSafeInt(dirtySeq)) throw new Error('ERR_ARG: invalid readFsSlice args');
    return this._readSlice({ op: 'host_fs_export_slice', offset, len, dirty_seq: dirtySeq, purpose }, len, false, 'fs slice read failed');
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
    if (opts.deferRead === true) { this.liveDeliveryOk(op); return { port: portHandle, ...b, op, authGen, uiFenceGen, rid }; }
    const body = rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid);
    if (body && (body.detail === 'watchdog gap fenced' || body.outcome_kind === 3)) this.bumpFence(body.outcome_kind === 3 ? 'quarantine' : 'watchdog');
    this.liveDeliveryOk(op);
    return { port: portHandle, ...b, op, authGen, uiFenceGen, body };
  }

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
    this.authorityGen = 1; this.permittedClass = 'lock';
    this.hwmSubByAuth = new Map(); this.requiredIndicators = new Set();
    this.pendingDraws = new Map(); this.activeDrawId = 0; this.nextDrawId = 1;
    this.settledCount = new Map(); this.rejectedCount = 0; this.writtenFrames = 0;
  }

  _recordSatisfies(rec, authGen, frameClass, reqSet) {
    return rec.authGen === authGen && rec.frameClass === frameClass && [...reqSet].every((ind) => rec.indicators.includes(ind));
  }

  installAuthority(authGen, frameClass, requiredIndicators = []) {
    if (!isSafeInt(authGen) || authGen < this.authorityGen) return false;
    if (!VALID_FRAME_CLASSES.has(frameClass) || !Array.isArray(requiredIndicators)) return false;
    const nextReq = new Set(requiredIndicators);
    this.authorityGen = authGen; this.permittedClass = frameClass; this.requiredIndicators = nextReq;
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

  setRequiredIndicators(requiredIndicators = []) { return this.installAuthority(this.authorityGen, this.permittedClass, requiredIndicators); }

  tryWriteCut(frame, viewSnap, putFn) {
    const drawId = this.nextDrawId++, hwm = this.hwmSubByAuth.get(frame.authorityGen) || 0;
    const indsOk = Array.isArray(frame.indicators), inds = indsOk ? frame.indicators.slice() : [];
    const missingInd = !indsOk || [...this.requiredIndicators].some((ind) => !inds.includes(ind));
    const slotBusy = this.activeDrawId !== 0 && this.pendingDraws.get(this.activeDrawId)?.settled === false;
    const panelOccluded = Boolean(viewSnap?.panelOccluded === true);
    const allowed = frame.authorityGen === this.authorityGen && frame.frameClass === this.permittedClass &&
      isSafeInt(frame.submissionId) && frame.submissionId > hwm && frame.stripVerified === true && !missingInd && !slotBusy && !panelOccluded;
    const rec = { drawId, authGen: frame.authorityGen, frameClass: frame.frameClass, subId: frame.submissionId, indicators: inds, written: allowed, settled: false, retiredByTakeover: false, viewSnap };
    if (!allowed) {
      this.rejectedCount++;
      this.pendingDraws.set(drawId, rec);
      const reason = panelOccluded ? 'PANEL_OCCLUDED' : !frame.stripVerified ? 'STRIP_UNVERIFIED' : missingInd ? 'MISSING_INDICATOR' : slotBusy ? 'SLOT_BUSY' : 'RETIRED';
      return { drawId, written: false, reason };
    }
    putFn(frame);
    this.hwmSubByAuth.set(frame.authorityGen, frame.submissionId);
    this.writtenFrames++; this.pendingDraws.set(drawId, rec); this.activeDrawId = drawId;
    return { drawId, written: true, reason: 'WRITTEN' };
  }

  settleDraw(drawId, kind, currentViewSnap) {
    const rec = this.pendingDraws.get(drawId);
    if (!rec || rec.settled) return { settledNow: false, qualified: false };
    rec.settled = true;
    if (this.activeDrawId === drawId) this.activeDrawId = 0;
    this.settledCount.set(drawId, (this.settledCount.get(drawId) || 0) + 1);
    while (this.settledCount.size > 64) {
      const oldest = this.settledCount.keys().next().value;
      if (oldest === drawId) break;
      this.settledCount.delete(oldest);
    }
    const qualifiedView = rec.viewSnap?.qualified === true && currentViewSnap?.qualified === true &&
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

export function computeStageDims(win, stage) {
  const dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1;
  const sr = stage ? stage.getBoundingClientRect() : { width: win.innerWidth, height: win.innerHeight };
  return { cw: Math.max(512, Math.min(1280, Math.floor((sr.width || win.innerWidth) * dpr))), ch: Math.max(200, Math.min(800, Math.floor((sr.height || win.innerHeight) * dpr))), dpr };
}

export function measureLiveView(win, doc, canvas, stage) {
  const liveFramed = detectFramedRo(win), rect = canvas.getBoundingClientRect(), srect = stage?.getBoundingClientRect() || null;
  const dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1, vv = win.visualViewport;
  const scaleOk = !vv || Math.abs((vv.scale || 1) - 1) < 0.001, vpW = vv ? vv.width : win.innerWidth, vpH = vv ? vv.height : win.innerHeight;
  const inVp = rect.width > 0 && rect.height > 0 && rect.left >= -0.5 && rect.top >= -0.5 && rect.right <= vpW + 0.5 && rect.bottom <= vpH + 0.5 && scaleOk;
  const inStage = !srect || (rect.left >= srect.left - 0.5 && rect.top >= srect.top - 0.5 && rect.right <= srect.right + 0.5 && rect.bottom <= srect.bottom + 0.5);
  const tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
  let panelOccluded = false;
  if (doc?.querySelectorAll && rect.width > 0 && rect.height > 0) {
    for (const p of doc.querySelectorAll('.lab-panel')) {
      if (p.hidden) continue;
      const pr = p.getBoundingClientRect();
      if (pr.width > 0 && pr.height > 0 && rect.left < pr.right - 0.5 && rect.right > pr.left + 0.5 && rect.top < pr.bottom - 0.5 && rect.bottom > pr.top + 0.5) {
        panelOccluded = true; break;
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

async function deliverQuarantineExport(doc, res, opts) {
  if (!res?.ok || !(res.rawExport instanceof Uint8Array) || res.rawExport.byteLength <= 0) {
    throw new Error('ERR_STATE: quarantine export returned empty bytes');
  }
  const payload = { filename: 'alienfs-quarantine-export.bin', storeUuid: res.storeUuid || '', sha256: res.sha256 || '', bytes: res.rawExport.slice(), candidates: res.candidates || [] };
  if (typeof opts?.onExport === 'function') {
    if ((await opts.onExport(payload)) !== true) throw new Error('ERR_STATE: operator export sink did not confirm quarantine payload');
    return { payload, confirmed: true };
  }
  const urlApi = opts?.urlApi !== undefined ? opts.urlApi : (typeof URL !== 'undefined' ? URL : null);
  if (typeof Blob !== 'undefined' && typeof urlApi?.createObjectURL === 'function' && typeof doc.createElement === 'function') {
    const a = doc.createElement('a');
    if (typeof a?.click === 'function') {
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

export function mountRecoveryControls(doc, container, bridge, onResult = null, opts = {}) {
  if (!doc || !container || !bridge) return { sync: () => {}, buttons: {}, lastExport: null };
  const specs = [
    ['confirm-intent', 'Confirm Recovery Intent', 'intent', (ev) => bridge.confirmIntentRecovery(ev)],
    ['repair-degraded', 'Repair Degraded Slot', 'degraded_slot', (ev) => bridge.repairDegradedSlot(ev)],
    ['export-quarantine', 'Export Quarantine', 'quarantined', (ev) => bridge.exportQuarantinedStore(ev)],
    ['confirm-export-saved', 'Confirm Export Saved', 'quarantined', null],
    ['discard-quarantine', 'Discard Quarantine', 'quarantined', (ev) => bridge.discardQuarantinedStore(ev)],
  ];
  const group = domEl(doc, 'div', { id: 'fs-recovery-controls', cls: 'control-group' });
  const buttons = {}, ctrl = { group, buttons, sync: null, lastExport: null };
  let exported = false, pendingConfirm = false;
  const sync = () => {
    const reason = bridge.recoveryReason || 'none';
    group.hidden = reason === 'none';
    for (const [attr, , phase] of specs) {
      const show = reason === phase && (attr === 'confirm-export-saved' ? (pendingConfirm && !exported) : (attr !== 'discard-quarantine' || exported));
      buttons[attr].hidden = !show; buttons[attr].disabled = !show;
    }
  };
  ctrl.sync = sync;
  for (const [attr, label, , run] of specs) {
    const btn = domEl(doc, 'button', {
      type: 'button', cls: 'ctrl-btn ctrl-btn-warn', text: label, dataset: { alienConfirm: attr },
      on: {
        click: (ev) => {
          if (attr === 'confirm-export-saved') {
            const trusted = ev?.isTrusted === true && (ev.type === 'click' || ev.type === 'keydown') && ev.target?.dataset?.alienConfirm === 'confirm-export-saved';
            if (!trusted || !pendingConfirm || !ctrl.lastExport) {
              sync();
              if (onResult) onResult(attr, null, new Error(trusted ? 'ERR_STATE: no pending export to confirm' : 'ERR_RIGHTS: requires a trusted operator confirmation gesture'));
              return;
            }
            exported = true; pendingConfirm = false; sync();
            if (onResult) onResult(attr, { ok: true, confirmed: true }, null);
            return;
          }
          Promise.resolve().then(() => run(ev)).then(async (res) => {
            if (attr === 'export-quarantine') {
              const { payload, confirmed } = await deliverQuarantineExport(doc, res, opts);
              ctrl.lastExport = payload; exported = Boolean(confirmed); pendingConfirm = !confirmed;
            }
            if (attr === 'discard-quarantine' && res?.ok) { exported = false; pendingConfirm = false; ctrl.lastExport = null; }
            sync(); if (onResult) onResult(attr, res, null);
          }).catch((err) => {
            if (attr === 'export-quarantine') { exported = false; pendingConfirm = false; ctrl.lastExport = null; }
            sync(); if (onResult) onResult(attr, null, err);
          });
        },
      },
    });
    buttons[attr] = btn; group.appendChild(btn);
  }
  container.appendChild(group); sync();
  return ctrl;
}

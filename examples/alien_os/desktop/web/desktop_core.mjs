// examples/alien_os/desktop/web/desktop_core.mjs -- Audited T3-Wasm kernel binding, presentation core,
// and shared zero-HTML-sink DOM / verified Wasm helpers (TCB).

import { isSafeInt, detectFramedRo, qualifyView, InputNormalizer } from './desktop_wm_input.mjs';
import { OpfsPhotoStore, DecoderPoolController } from './desktop_media_bridge.mjs';
export { isSafeInt, detectFramedRo, qualifyView, InputNormalizer, OpfsPhotoStore, DecoderPoolController };

const TE = new TextEncoder(), TD = new TextDecoder();
export const HEX64_RE = /^[0-9a-f]{64}$/, ERR_STATE = Object.freeze({ ok: false, code: 'ERR_STATE' });
export const isHex64 = (s) => typeof s === 'string' && HEX64_RE.test(s);
const gd = (p, k) => Object.getOwnPropertyDescriptor(p, k)?.get ?? null, taP = Object.getPrototypeOf(Uint8Array.prototype), u8Set = Uint8Array.prototype.set;
const [taB, taO, taL] = [gd(taP, 'buffer'), gd(taP, 'byteOffset'), gd(taP, 'byteLength')], [dvB, dvO, dvL] = [gd(DataView.prototype, 'buffer'), gd(DataView.prototype, 'byteOffset'), gd(DataView.prototype, 'byteLength')];
const [abL, abD] = [gd(ArrayBuffer.prototype, 'byteLength'), gd(ArrayBuffer.prototype, 'detached')];
const FENCE_OPS = new Set(['host_fs_revoke_slot', 'host_fs_revoke_space', 'host_fs_mount', 'host_fs_mark_persist_uncertain', 'host_framed_latch', 'host_fs_mark_quarantined_persisted']);
const VALID_CLASSES = new Set(['ordinary', 'lock', 'neutral', 'emergency', 'teardown']), RO_AFS = new Set(['afs_query', 'afs_read', 'afs_inspect_caps', 'afs_telemetry']);
const FORBIDDEN_DOM = new Set(['innerHTML', 'outerHTML', 'insertAdjacentHTML', 'srcdoc', '__proto__', 'constructor', 'prototype']);
const assertDomKey = (k) => { if (FORBIDDEN_DOM.has(k) || /^on/i.test(k)) throw new TypeError(`ERR_POLICY: forbidden DOM key ${k}`); };

export const makeCodedError = (code, msg) => Object.assign(new Error(`${code}: ${msg}`), { code });
export const clearChildren = (el) => { while (el?.firstChild) el.removeChild(el.firstChild); };
export function bytesToHex(u8) { let s = ''; for (let i = 0; i < u8.length; i++) s += u8[i].toString(16).padStart(2, '0'); return s; }
export async function sha256HexBrowser(bytes) { if (typeof globalThis.crypto?.subtle?.digest !== 'function') throw makeCodedError('ERR_CRYPTO', 'Web Crypto subtle.digest unavailable');
  return bytesToHex(new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', bytes))); }
export function viewSpec(inp) {
  if (!inp || typeof inp !== 'object') throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
  const abStrict = (b) => { let l;
    try { l = abL.call(b); } catch (_) { throw makeCodedError('ERR_ARG', 'SharedArrayBuffer or non-ArrayBuffer backing store is forbidden'); }
    if (abD?.call(b)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden'); return l; };
  try { const len = abL.call(inp); if (abD?.call(inp)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden'); return { buf: inp, off: 0, len }; } catch (e) { if (e?.code === 'ERR_ARG') throw e; }
  for (const [gB, gO, gL, nm] of [[dvB, dvO, dvL, 'DataView'], [taB, taO, taL, 'TypedArray']]) { try { const buf = gB.call(inp), bak = abStrict(buf), off = gO.call(inp), len = gL.call(inp);
    if (off < 0 || len < 0 || off > bak || len > bak - off) throw makeCodedError('ERR_ARG', `${nm} bounds exceed backing ArrayBuffer`); return { buf, off, len }; } catch (e) { if (e?.code === 'ERR_ARG') throw e; } }
  throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
}
export const isBinaryInput = (x) => Boolean(x && typeof x === 'object' && ([abL, dvB, taB].some((g) => { try { g.call(x); return true; } catch (_) { return false; } }) ||
  (typeof SharedArrayBuffer === 'function' && x instanceof SharedArrayBuffer)));
export function copyPrivateBytes(inp, maxB = undefined) { const { buf, off, len } = viewSpec(inp); if (maxB !== undefined && len > maxB) throw makeCodedError('ERR_LIMIT', `input exceeds ${maxB} B cap (${len} B)`);
  const out = new Uint8Array(new ArrayBuffer(len)); if (len > 0) u8Set.call(out, new Uint8Array(buf, off, len), 0); return out; }
export async function fetchVerifiedBytes(fetchFn, url, sha, ok) { const r = await fetchFn(url); if (!ok()) return { stale: true }; if (!r?.ok) return { err: 'fetch_failed' };
  const bytes = copyPrivateBytes(await r.arrayBuffer()); if (!ok()) return { stale: true };
  return (await sha256HexBrowser(bytes)) === sha ? (ok() ? { bytes } : { stale: true }) : (!ok() ? { stale: true } : { err: 'digest_mismatch' }); }
export function readLebU32(b, p, e) { let v = 0, sh = 0;
  while (p < e && sh <= 28) { const x = b[p++]; if (sh === 28 && (x & 0xf0)) throw makeCodedError('ERR_CORRUPT', 'LEB128 u32 overflow in wasm binary'); v |= (x & 0x7f) << sh; if (!(x & 0x80)) return [v >>> 0, p];
    sh += 7; } throw makeCodedError('ERR_CORRUPT', 'truncated LEB128 in wasm binary'); }

export function domEl(doc, tag, opts = null, ...children) {
  const n = doc.createElement(tag);
  if (typeof opts === 'string') n.className = opts;
  else if (opts && typeof opts === 'object') for (const [k, v] of Object.entries(opts)) {
    if (v === undefined || v === null) continue;
    if (k === 'cls' || k === 'className') n.className = String(v); else if (k === 'text') n.textContent = String(v);
    else if (k === 'style' && typeof v === 'object' && n.style) Object.assign(n.style, v); else if (k === 'dataset' && typeof v === 'object' && n.dataset) Object.assign(n.dataset, v);
    else if (k === 'attrs' && typeof v === 'object' && typeof n.setAttribute === 'function') for (const [ak, av] of Object.entries(v)) { assertDomKey(ak); n.setAttribute(ak, String(av)); }
    else if (k === 'on' && typeof v === 'object') for (const [ev, fn] of Object.entries(v)) { if (typeof fn === 'function') n.addEventListener(ev, fn); }
    else if ((k.startsWith('data-') || k.startsWith('aria-') || k === 'role') && typeof n.setAttribute === 'function') n.setAttribute(k, String(v));
    else { assertDomKey(k); n[k] = v; }
  }
  const add = (c) => { if (c === null || c === undefined || c === false) return;
    if (Array.isArray(c)) { c.forEach(add); return; } if (typeof c === 'string') { if (typeof doc.createTextNode === 'function') n.appendChild(doc.createTextNode(c));
      else n.textContent = (n.textContent || '') + c; } else n.appendChild(c); };
  add(children); return n;
}

export function wasmAllocCopy(e, bytes) { const p = e.alien_wasm_alloc(bytes.length || 1); if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed'); if (bytes.length) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
  return p; }
export function wasmReadResize(e, fn, cap = 8192, max = 8) { for (let i = 0; i < max; i++) { const p = e.alien_wasm_alloc(cap); if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed'); let r;
  try { r = Number(fn(p, cap)); if (r >= 0) return new Uint8Array(e.memory.buffer, p, r).slice(); } finally { e.alien_wasm_free(p, cap); } if (r < -cap) { cap = -r;
    continue; } throw new Error(`ERR_STATE: kernel read returned ${r}`); } throw new Error('ERR_SIZE: response exceeded resize loop'); }

export async function fetchVerifiedWasm({ url, expectedCid = '', fetchFn = globalThis.fetch, label = url, requireZeroImports = true, maxBytes = 0, requirePin = true, allowOmittedOk = false, fetchErrCode = 'ERR_NET' }) {
  if (requirePin ? (!expectedCid || !HEX64_RE.test(expectedCid)) : (expectedCid && !HEX64_RE.test(expectedCid))) throw new Error(`ERR_CORRUPT: invalid manifest cid for ${label}`);
  if (typeof fetchFn !== 'function') throw new Error(`ERR_STATE: fetch unavailable for ${label}`);
  const resp = await fetchFn(url); if (!resp || (allowOmittedOk ? (typeof resp.ok === 'boolean' && !resp.ok) : !resp.ok)) throw new Error(`${fetchErrCode}: Failed to fetch ${label} (${resp ? resp.status : 'no response'})`);
  const bytes = new Uint8Array(await resp.arrayBuffer()); if (maxBytes > 0 && bytes.byteLength > maxBytes) throw new Error(`ERR_SIZE: ${label} exceeds ${maxBytes} B`);
  const cid = expectedCid ? await sha256HexBrowser(bytes) : ''; if (expectedCid && cid !== expectedCid) throw new Error(`ERR_CORRUPT: ${label} SHA-256 mismatch (got ${cid.slice(0, 12)}, expected ${expectedCid.slice(0, 12)})`);
  const mod = await WebAssembly.compile(bytes), imps = WebAssembly.Module.imports(mod); if (requireZeroImports && imps.length !== 0) throw new Error(`ERR_CORRUPT: ${label} must have 0 Wasm imports (got ${imps.length})`);
  return { bytes, cid, mod };
}

export class WasmDesktopKernel {
  #hostToken = ''; #nextHostReqId = 1; #epMux = new Map(); #nextBindGen = 1; #uiFenceGen = 1; #liveOk = false;
  constructor(instance, opts = {}) { Object.assign(this, { instance, e: instance.exports, _lastNowMs: 0, _lastAuthGen: 1, wasmModule: opts.wasmModule || null, wasmBytes: opts.wasmBytes || null, onFence: null }); this.e.alien_lib_init?.(); }
  static async fromBytes(wb, precompiledMod = null) { if (!(wb instanceof Uint8Array) && !(wb instanceof ArrayBuffer)) throw new Error('ERR_CORRUPT: desktop kernel wasm must be Uint8Array or ArrayBuffer');
    const bytes = wb instanceof Uint8Array ? wb : new Uint8Array(wb), mod = precompiledMod instanceof WebAssembly.Module ? precompiledMod : await WebAssembly.compile(bytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_CORRUPT: desktop kernel wasm must have zero imports');
    return new WasmDesktopKernel(await WebAssembly.instantiate(mod, {}), { wasmModule: mod, wasmBytes: bytes.slice() }); }
  async cloneIsolated() { if (this.wasmModule) return new WasmDesktopKernel(await WebAssembly.instantiate(this.wasmModule, {}), { wasmModule: this.wasmModule, wasmBytes: this.wasmBytes });
    if (this.wasmBytes) return WasmDesktopKernel.fromBytes(this.wasmBytes); throw new Error('ERR_STATE: kernel wasm unavailable for clone'); }
  _allocBytes(b) { return wasmAllocCopy(this.e, b); } _readBytes(fn) { return wasmReadResize(this.e, fn, 8192, 8); }
  boot(bootId, opts = {}) {
    if (typeof globalThis.crypto?.getRandomValues !== 'function') throw new Error('ERR_STATE: crypto.getRandomValues is required for boot host_nonce');
    const m = { w: isSafeInt(opts.w) ? opts.w : 512, h: isSafeInt(opts.h) ? opts.h : 300, now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000, framed_ro: Boolean(opts.framed_ro),
      host_nonce: bytesToHex(globalThis.crypto.getRandomValues(new Uint8Array(32))), ...(typeof opts.fs_mode === 'string' ? { fs_mode: opts.fs_mode } : {}), ...(isSafeInt(opts.usable_bytes) ? { usable_bytes: opts.usable_bytes } : {}),
      ...(this.#hostToken && opts.omitHostToken !== true ? { host_token: this.#hostToken } : {}) };
    const man = TE.encode(JSON.stringify(m)), mp = this._allocBytes(man);
    try { const p = JSON.parse(TD.decode(this._readBytes((ptr, c) => this.e.os_k_boot(BigInt(bootId), opts.framed_ro ? 1n : 0n, mp, BigInt(man.length), ptr, BigInt(c)))));
      if (typeof p.host_token === 'string') { this.#hostToken = p.host_token; this.#nextHostReqId = 1; delete p.host_token; } if (p?.ok && isSafeInt(p.authority_gen)) { this._lastAuthGen = p.authority_gen;
        this.bumpFence('boot'); } if (p?.ok && isSafeInt(m.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, m.now_ms);
      return p; } finally { this.e.alien_wasm_free(mp, Math.max(1, man.length)); }
  }
  execRawHandle(env) { const raw = TE.encode(JSON.stringify(env)), rp = this._allocBytes(raw); try { return Number(this.e.os_k_exec(rp, BigInt(raw.length))); } finally { this.e.alien_wasm_free(rp, Math.max(1, raw.length)); } }
  readHandleJson(hid) { return JSON.parse(TD.decode(this._readBytes((p, c) => this.e.os_k_read(BigInt(hid), p, BigInt(c))))); }
  execJson(env) { const rid = this.execRawHandle(env); return rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid); }
  get uiFenceGen() { return this.#uiFenceGen; } bumpFence(r = 'fence') { this.#uiFenceGen += 1; this.onFence?.(r, this.#uiFenceGen); return this.#uiFenceGen; }
  execHostCtrl(hc, nowMs) {
    const ctrl = nowMs !== undefined ? { ...hc, now_ms: nowMs } : hc, r = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl });
    if (r?.ok) { if (isSafeInt(r.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, r.now_ms); else if (isSafeInt(ctrl.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, ctrl.now_ms);
      if (isSafeInt(r.authority_gen) && r.authority_gen > this._lastAuthGen) this._lastAuthGen = r.authority_gen; if (FENCE_OPS.has(ctrl.op) || (ctrl.op === 'host_w1_setup' && r.quarantined === true)) this.bumpFence(ctrl.op);
      else if (ctrl.op === 'host_tick' && r.watchdog_gap === true) this.bumpFence('watchdog_gap'); }
    return r;
  }
  liveDeliveryOk(op = null) {
    const s = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_status' } }), fsOk = !s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || (typeof op === 'string' && RO_AFS.has(op) &&
      s.fs_mount_phase === 'degraded_ro');
    const uiOk = Boolean(s?.ok && s.lock_state === 1 && s.pending_handoff === 'none' && !s.framed_ro && !s.quarantined), fsQ = Boolean(s?.fs_mode === 'live' &&
      (s.fs_mount_phase === 'quarantined_in_session' || s.fs_mount_phase === 'quarantined_ro'));
    if (this.#liveOk && (!uiOk || fsQ)) this.bumpFence(fsQ ? 'quarantine' : 'kernel_lock');
    this.#liveOk = uiOk && (!s || s.fs_mode !== 'live' || s.fs_mount_phase === 'writable' || s.fs_mount_phase === 'degraded_ro'); return uiOk && fsOk;
  }
  execHostOp(op, args = [], nowMs,
    reqId) { const r = this.execJson({ ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: isSafeInt(reqId) && reqId > 0 ? reqId : this.#nextHostReqId++, host_token: this.#hostToken, body: JSON.stringify({ op, args }),
      ...(isSafeInt(nowMs) ? { now_ms: nowMs, wall_ms: nowMs } : {}) });
    if (r?.status === 'OK' && isSafeInt(nowMs)) this._lastNowMs = Math.max(this._lastNowMs, nowMs); if (r?.status === 'OK' && op === 'ui_host_sak') this.bumpFence('sak'); return r; }
  _readSlice(ctrl, len, exact, label) { const rid = this.execRawHandle({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl }); if (rid <= 0) throw new Error(`ERR_STATE: ${ctrl.op} failed (${rid})`);
    const p = this.e.alien_wasm_alloc(len); if (p <= 0) throw new Error('ERR_NOMEM: alien_wasm_alloc failed');
    try { const r = Number(this.e.os_k_read(BigInt(rid), p, BigInt(len))); if (exact ? r !== len : r < 0) throw new Error(`ERR_STATE: ${label} (expected ${len}, got ${r})`);
      return new Uint8Array(this.e.memory.buffer, p, r).slice(); } finally { this.e.alien_wasm_free(p, len); } }
  readFramebufferRgba(w, h) { if (!isSafeInt(w) || !isSafeInt(h) || w <= 0 || h <= 0) throw new Error('ERR_ARG: invalid framebuffer dimensions');
    return this._readSlice({ op: 'host_fb_slice', offset: 0, len: w * h * 4 }, w * h * 4, true, 'truncated framebuffer slice'); }
  readFsSlice(o, l, d, purpose = 'normal') { if (!isSafeInt(o) || !isSafeInt(l) || l <= 0 || !isSafeInt(d)) throw new Error('ERR_ARG: invalid readFsSlice args');
    return this._readSlice({ op: 'host_fs_export_slice', offset: o, len: l, dirty_seq: d, purpose }, l, false, 'fs slice read failed'); }
  bindAppPort(port, { ep, inc = 1, dom = ep, gen = 1 }) { const bindGen = this.#nextBindGen++; this.#epMux.set(port, { ep, inc, dom, gen, bindGen }); return bindGen; }
  _checkFenceBody(b) { if (b && (b.detail === 'watchdog gap fenced' || b.outcome_kind === 3)) this.bumpFence(b.outcome_kind === 3 ? 'quarantine' : 'watchdog'); }
  execAppFs(port, reqId, op, args = {}, opts = {}) {
    const b = this.#epMux.get(port); if (!b) return { ok: false, code: 'ERR_PRINCIPAL', detail: 'unbound app port' };
    const env = { ep: b.ep, inc: b.inc, dom: b.dom, gen: b.gen, req_id: reqId, host_token: this.#hostToken, body: JSON.stringify({ op, args }),
      ...(isSafeInt(opts.nowMs) ? { now_ms: opts.nowMs, wall_ms: isSafeInt(opts.wallMs) ? opts.wallMs : opts.nowMs } : {}) };
    const authGen = this._lastAuthGen, uiFenceGen = this.#uiFenceGen, rid = this.execRawHandle(env); if (opts.deferRead === true) { this.liveDeliveryOk(op); return { port, ...b, op, authGen, uiFenceGen, rid }; }
    const body = rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid); this._checkFenceBody(body); this.liveDeliveryOk(op); return { port, ...b, op, authGen, uiFenceGen, body };
  }
  deliverAppFs(rep) {
    if (!rep || rep.authGen !== this._lastAuthGen || rep.uiFenceGen !== this.#uiFenceGen) return null;
    const b = this.#epMux.get(rep.port);
    if (!b || b.bindGen !== rep.bindGen || b.ep !== rep.ep || b.inc !== rep.inc || b.dom !== rep.dom || b.gen !== rep.gen || !this.liveDeliveryOk(rep.op) || rep.uiFenceGen !== this.#uiFenceGen) return null;
    if (rep.body === undefined && isSafeInt(rep.rid)) { let body; try { body = rep.rid <= 0 ? { ok: false, code: `ERR_WIRE_${rep.rid}` } : this.readHandleJson(rep.rid); } catch (_) { return null; } this._checkFenceBody(body);
      return (!this.liveDeliveryOk(rep.op) || rep.uiFenceGen !== this.#uiFenceGen || rep.authGen !== this._lastAuthGen) ? null : body; }
    return rep.body;
  }
}

export class PresentationGate {
  constructor() { Object.assign(this, { authorityGen: 1, permittedClass: 'lock', hwmSubByAuth: new Map(), requiredIndicators: new Set(), pendingDraws: new Map(), activeDrawId: 0, nextDrawId: 1, settledCount: new Map(), rejectedCount: 0,
    writtenFrames: 0 }); }
  installAuthority(ag, cls, req = []) {
    if (!isSafeInt(ag) || ag < this.authorityGen || !VALID_CLASSES.has(cls) || !Array.isArray(req)) return false;
    const next = new Set(req); this.authorityGen = ag; this.permittedClass = cls; this.requiredIndicators = next;
    for (const r of this.pendingDraws.values()) if (!r.settled && !(r.authGen === ag && r.frameClass === cls && [...next].every((x) => r.indicators.includes(x)))) { r.retiredByTakeover = true;
      if (r.drawId === this.activeDrawId) this.settleDraw(r.drawId, 'cancelled', null); }
    while (this.hwmSubByAuth.size > 8) { const k = this.hwmSubByAuth.keys().next().value; if (k === ag) break; this.hwmSubByAuth.delete(k); } return true;
  }
  setRequiredIndicators(req = []) { return this.installAuthority(this.authorityGen, this.permittedClass, req); }
  tryWriteCut(f, viewSnap, putFn) {
    const drawId = this.nextDrawId++, hwm = this.hwmSubByAuth.get(f.authorityGen) || 0, indsOk = Array.isArray(f.indicators), inds = indsOk ? f.indicators.slice() : [], miss = !indsOk ||
      [...this.requiredIndicators].some((i) => !inds.includes(i));
    const busy = this.activeDrawId !== 0 && this.pendingDraws.get(this.activeDrawId)?.settled === false, occ = Boolean(viewSnap?.panelOccluded === true), ok = f.authorityGen === this.authorityGen &&
      f.frameClass === this.permittedClass && isSafeInt(f.submissionId) && f.submissionId > hwm && f.stripVerified === true && !miss && !busy && !occ;
    this.pendingDraws.set(drawId, { drawId, authGen: f.authorityGen, frameClass: f.frameClass, subId: f.submissionId, indicators: inds, written: ok, settled: false, retiredByTakeover: false, viewSnap });
    if (!ok) { this.rejectedCount++; return { drawId, written: false, reason: occ ? 'PANEL_OCCLUDED' : !f.stripVerified ? 'STRIP_UNVERIFIED' : miss ? 'MISSING_INDICATOR' : busy ? 'SLOT_BUSY' : 'RETIRED' }; }
    try { putFn(f); } catch (e) { this.pendingDraws.delete(drawId); throw e; }
    this.hwmSubByAuth.set(f.authorityGen, f.submissionId); this.writtenFrames++; this.activeDrawId = drawId; return { drawId, written: true, reason: 'WRITTEN' };
  }
  settleDraw(drawId, kind, curSnap) {
    const r = this.pendingDraws.get(drawId); if (!r || r.settled) return { settledNow: false, qualified: false };
    r.settled = true; if (this.activeDrawId === drawId) this.activeDrawId = 0; this.settledCount.set(drawId, (this.settledCount.get(drawId) || 0) + 1);
    while (this.settledCount.size > 64) { const k = this.settledCount.keys().next().value; if (k === drawId) break; this.settledCount.delete(k); }
    const qv = r.viewSnap?.qualified === true && curSnap?.qualified === true && JSON.stringify(r.viewSnap) === JSON.stringify(curSnap);
    if (this.pendingDraws.size > 32) { let ex = this.pendingDraws.size - 32; for (const [k, v] of this.pendingDraws) { if (ex <= 0) break; if (v.settled && k !== this.activeDrawId) { this.pendingDraws.delete(k); ex--; } } }
    return { settledNow: true, qualified: kind === 'report' && r.written && !r.retiredByTakeover && qv, written: r.written };
  }
}

export function computeStageDims(win, stage) { const dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1, sr = stage ? stage.getBoundingClientRect() : { width: win.innerWidth, height: win.innerHeight };
  return { cw: Math.max(512, Math.min(1280, Math.floor((sr.width || win.innerWidth) * dpr))), ch: Math.max(200, Math.min(800, Math.floor((sr.height || win.innerHeight) * dpr))), dpr }; }
export function measureLiveView(win, doc, canvas, stage) {
  const rect = canvas.getBoundingClientRect(), sr = stage?.getBoundingClientRect() || null, dpr = win.devicePixelRatio > 0 ? win.devicePixelRatio : 1, vv = win.visualViewport, vpW = vv ? vv.width : win.innerWidth,
    vpH = vv ? vv.height : win.innerHeight, tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
  const inViewport = rect.width > 0 && rect.height > 0 && rect.left >= -0.5 && rect.top >= -0.5 && rect.right <= vpW + 0.5 && rect.bottom <= vpH + 0.5 && (!vv || Math.abs((vv.scale || 1) - 1) < 0.001), inStage = !sr ||
    (rect.left >= sr.left - 0.5 && rect.top >= sr.top - 0.5 && rect.right <= sr.right + 0.5 && rect.bottom <= sr.bottom + 0.5);
  let panelOccluded = false;
  if (doc?.querySelectorAll && rect.width > 0 && rect.height > 0) for (const p of doc.querySelectorAll('.lab-panel')) { if (p.hidden) continue; const pr = p.getBoundingClientRect();
    if (pr.width > 0 && pr.height > 0 && rect.left < pr.right - 0.5 && rect.right > pr.left + 0.5 && rect.top < pr.bottom - 0.5 && rect.bottom > pr.top + 0.5) { panelOccluded = true; break; } }
  const v = { visible: doc.visibilityState === 'visible', w: canvas.width || Math.round(rect.width * dpr), h: canvas.height || Math.round(rect.height * dpr), backingW: canvas.width, backingH: canvas.height, cssW: rect.width,
    cssH: rect.height, dpr, ox: rect.left || 0, oy: rect.top || 0, top: !detectFramedRo(win), opener: Boolean(win.opener), inViewport, inStage, identityTransform: !tf || tf === 'none' || tf === 'matrix(1, 0, 0, 1, 0, 0)', panelOccluded };
  return { ...v, qualified: qualifyView(v) };
}

async function deliverQuarantineExport(doc, res, opts) {
  if (!res?.ok || !(res.rawExport instanceof Uint8Array) || res.rawExport.byteLength <= 0) throw new Error('ERR_STATE: quarantine export returned empty bytes');
  const payload = { filename: 'alienfs-quarantine-export.bin', storeUuid: res.storeUuid || '', sha256: res.sha256 || '', bytes: res.rawExport.slice(), candidates: res.candidates || [] };
  if (typeof opts?.onExport === 'function') { if ((await opts.onExport(payload)) !== true) throw new Error('ERR_STATE: operator export sink did not confirm quarantine payload'); return { payload, confirmed: true }; }
  const urlApi = opts?.urlApi !== undefined ? opts.urlApi : (typeof URL !== 'undefined' ? URL : null);
  if (typeof Blob !== 'undefined' && typeof urlApi?.createObjectURL === 'function' && typeof doc.createElement === 'function') { const a = doc.createElement('a');
    if (typeof a?.click === 'function') { const u = urlApi.createObjectURL(new Blob([payload.bytes], { type: 'application/octet-stream' }));
      try { if (typeof u === 'string' && u.length) { a.href = u; a.download = payload.filename; a.click();
        if (typeof opts?.confirmDelivery === 'function') { if ((await opts.confirmDelivery(payload)) !== true) throw new Error('ERR_STATE: operator did not confirm download');
          return { payload, confirmed: true }; } return { payload, confirmed: false }; } } finally { urlApi.revokeObjectURL?.(u); } } }
  throw new Error('ERR_STATE: no confirmed download channel or export sink available');
}

export function mountRecoveryControls(doc, container, bridge, onResult = null, opts = {}) {
  if (!doc || !container || !bridge) return { sync: () => {}, buttons: {}, lastExport: null };
  const specs = [['confirm-intent', 'Confirm Recovery Intent', 'intent', (e) => bridge.confirmIntentRecovery(e)], ['repair-degraded', 'Repair Degraded Slot', 'degraded_slot', (e) => bridge.repairDegradedSlot(e)], ['export-quarantine',
    'Export Quarantine', 'quarantined', (e) => bridge.exportQuarantinedStore(e)], ['confirm-export-saved', 'Confirm Export Saved', 'quarantined', null], ['discard-quarantine', 'Discard Quarantine', 'quarantined',
    (e) => bridge.discardQuarantinedStore(e)]];
  const group = domEl(doc, 'div', { id: 'fs-recovery-controls', cls: 'control-group' }), buttons = {}, ctrl = { group, buttons, sync: null, lastExport: null }; let exported = false, pendingConfirm = false;
  const sync = () => { const r = bridge.recoveryReason || 'none'; group.hidden = r === 'none';
    for (const [a, , ph] of specs) { const show = r === ph && (a === 'confirm-export-saved' ? (pendingConfirm && !exported) : (a !== 'discard-quarantine' || exported)); buttons[a].hidden = !show; buttons[a].disabled = !show; } };
  ctrl.sync = sync;
  for (const [attr, label, , run] of specs) group.appendChild(buttons[attr] = domEl(doc, 'button', { type: 'button', cls: 'ctrl-btn ctrl-btn-warn', text: label, dataset: { alienConfirm: attr }, on: { click: (ev) => {
    if (attr === 'confirm-export-saved') { const ok = ev?.isTrusted === true && (ev.type === 'click' || ev.type === 'keydown') && ev.target?.dataset?.alienConfirm === 'confirm-export-saved';
      if (!ok || !pendingConfirm || !ctrl.lastExport) { sync(); onResult?.(attr, null, new Error(ok ? 'ERR_STATE: no pending export to confirm' : 'ERR_RIGHTS: requires a trusted operator confirmation gesture')); return; } exported = true;
      pendingConfirm = false; sync(); onResult?.(attr, { ok: true, confirmed: true }, null); return; }
    Promise.resolve().then(() => run(ev)).then(async (res) => { if (attr === 'export-quarantine') { const { payload, confirmed } = await deliverQuarantineExport(doc, res, opts); ctrl.lastExport = payload; exported = Boolean(confirmed);
      pendingConfirm = !confirmed; } if (attr === 'discard-quarantine' && res?.ok) { exported = false; pendingConfirm = false; ctrl.lastExport = null; } sync();
      onResult?.(attr, res, null); }).catch((err) => { if (attr === 'export-quarantine') { exported = false; pendingConfirm = false; ctrl.lastExport = null; } sync(); onResult?.(attr, null, err); });
  } } }));
  container.appendChild(group); sync(); return ctrl;
}

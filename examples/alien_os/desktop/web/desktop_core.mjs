// examples/alien_os/desktop/web/desktop_core.mjs -- Audited T3-Wasm kernel binding, presentation core,
// and shared zero-HTML-sink DOM / verified Wasm helpers (TCB). Imports nothing, so every module can load first.

const TE = new TextEncoder(), TD = new TextDecoder();
export const isSafeInt = (v) => typeof v === 'number' && Number.isSafeInteger(v);
export const numOr = (v, fb = 0) => (typeof v === 'number' && Number.isFinite(v) ? v : fb), posNum = (v, fb = 1) => (numOr(v, -1) > 0 ? v : fb);
export function detectFramedRo(win) { if (!win) return false; try { return win.self !== win.top || (win.opener !== null && win.opener !== undefined); } catch (_) { return true; } }
export function qualifyView(v) {
  if (!v || typeof v !== 'object') return false;
  const dpr = posNum(v.dpr, 1), bw = v.backingW ?? v.w, bh = v.backingH ?? v.h, cw = v.cssW ?? (bw / dpr), ch = v.cssH ?? (bh / dpr);
  return Boolean(v.visible && v.top && !v.opener && v.inViewport && v.inStage !== false && v.identityTransform && v.panelOccluded !== true && [bw, bh, cw, ch].every((x) => posNum(x, 0) > 0) &&
    Math.round(cw * dpr) === bw && Math.round(ch * dpr) === bh);
}

// alien_desktop_ui.wasm call bridge and text-only view renderer: view models, validators and policy live in Pure Alien
// (desktop_ui_*.aln); this part only moves JSON and builds DOM nodes.
const FORBIDDEN_DOM = new Set(['innerHTML', 'outerHTML', 'insertAdjacentHTML', 'srcdoc', '__proto__', 'constructor', 'prototype']);
const assertDomKey = (k) => { if (FORBIDDEN_DOM.has(k) || /^on/i.test(k)) throw new TypeError(`ERR_POLICY: forbidden DOM key ${k}`); };
let ex = null;

export function bindDesktopUi(instance) { ex = instance.exports; ex.alien_lib_init?.(); }
export async function initDesktopUi(bytes) {
  const mod = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_CORRUPT: alien_desktop_ui.wasm must have zero imports');
  bindDesktopUi(await WebAssembly.instantiate(mod, {}));
}

// Call one stateless operation. Raw input bytes (if any) are passed beside the JSON argument and scrubbed after the call.
export function ui(op, arg = null, raw = null) {
  if (!ex) throw new Error('ERR_STATE: alien_desktop_ui.wasm is not bound');
  const held = [], put = (b) => { const n = b.length || 1, p = ex.alien_wasm_alloc(n) >>> 0; if (!p) throw new Error('ERR_NOMEM: alien_desktop_ui.wasm alloc failed');
    held.push([p, n]); new Uint8Array(ex.memory.buffer, p, b.length).set(b); return p; };
  try {
    let js = JSON.stringify([op, arg]); if (js.includes('\\ud')) js = JSON.stringify([op, arg], (_, v) => (typeof v === 'string' ? v.toWellFormed() : v)); const q = TE.encode(js), qp = put(q), rp = raw ? put(raw) : 0;
    for (let cap = 16384; ;) {
      const o = ex.alien_wasm_alloc(cap) >>> 0; if (!o) throw new Error('ERR_NOMEM: alien_desktop_ui.wasm alloc failed'); held.push([o, cap]);
      const n = Number(ex.ui_call(qp, BigInt(q.length), rp, BigInt(raw ? raw.length : 0), o, BigInt(cap)));
      if (n >= 0) return JSON.parse(TD.decode(new Uint8Array(ex.memory.buffer, o, n)));
      if (n >= -1 - cap || n < -67108864) throw new Error(`ERR_STATE: ui_call ${op} returned ${n}`);
      cap = -1 - n;
    }
  } finally { for (const [p, n] of held) { new Uint8Array(ex.memory.buffer, p, n).fill(0); ex.alien_wasm_free(p, n); } }
}

export const hexBytes = (h) => { const o = new Uint8Array(h.length >> 1); for (let i = 0; i < o.length; i++) o[i] = parseInt(h.slice(i * 2, i * 2 + 2), 16); return o; };
const asU8 = (b) => (b instanceof Uint8Array ? b : b instanceof ArrayBuffer ? new Uint8Array(b) : null);
export const validateWorkerWasmSchema = (raw, o = {}) => { const b = asU8(raw), store = o.requireStoreAbi === true;
  return b ? ui('worker_schema', { maxPages: o.maxPages ?? (store ? 64 : 4096), store, ports: !store && o.requireAllPorts !== false }, b) : { ok: false, code: 'ERR_CORRUPT', detail: 'wasm module must be Uint8Array or ArrayBuffer' }; };
export const encodeSyntheticSnapshotPng = (w = 16, h = 12, seed = 1) => hexBytes(ui('png_synth', { w, h, seed }));

// Run a safety decision whose module may have trapped; the fallback is always the closed answer.
export const uiOr = (closed, op, arg) => { try { return ui(op, arg); } catch (_) { return closed; } };

// Trimmed text for a URL check. Text over n characters is replaced by a malformed value, never judged by its prefix.
export const boundedUrl = (raw, n) => { const s = String(raw || '').trim(); return s.length > n ? '? ?' : s; };

export const clearChildren = (el) => { while (el?.firstChild) el.removeChild(el.firstChild); };
export function domEl(doc, tag, opts = null, ...children) {
  const n = doc.createElement(tag);
  if (typeof opts === 'string') n.className = opts;
  else if (opts && typeof opts === 'object') for (const [k, v] of Object.entries(opts)) {
    if (v === undefined || v === null) continue;
    if (k === 'cls' || k === 'className') n.className = String(v); else if (k === 'text') n.textContent = String(v);
    else if (k === 'style' && typeof v === 'object' && n.style) Object.assign(n.style, v); else if ((k === 'dataset' || k === 'data') && typeof v === 'object' && n.dataset) Object.assign(n.dataset, v);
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

// Build a renderer for Alien view trees. acts maps action names to handlers called as (...args, event); state backs two-way
// bindings; sec(path) resolves secret text that never enters Wasm; trusted(event) gates every dispatched action.
export function viewer(doc, acts, { state = {}, sec = () => '', trusted = () => true, onInput = () => {} } = {}) {
  const at = (p) => p.split('.').reduce((o, k) => o?.[k], state), refs = {};
  const put = (p, v) => { const ks = p.split('.'), last = ks.pop(); ks.reduce((o, k) => o[k], state)[last] = v; };
  const fire = (a) => (ev) => (trusted(ev) ? acts[a[0]]?.(...a.slice(1), ev) : undefined);
  const build = (node) => {
    if (node === null || typeof node === 'string') return node;
    const [tag, props, ...kids] = node, { act, click, raw, submit, change, enter, bind, def, live, ref, sec: sp, pre = '', post = '', ...o } = props || {}, on = {};
    if (act) on.click = fire(act); if (click) on.click = (ev) => acts[click[0]](ev); if (raw) on.click = (ev) => acts[raw[0]](ev); if (change) on.change = fire(change);
    if (submit) on.submit = (ev) => { ev.preventDefault(); return fire(submit)(ev); }; if (enter) on.keydown = (ev) => { if (ev.key === 'Enter') fire(enter)(ev); };
    if (bind) on[tag === 'select' ? 'change' : 'input'] = (ev) => { put(bind, ev.target.value); onInput(bind, Boolean(live)); };
    const el = domEl(doc, tag, { ...o, on, ...(sp ? { text: `${pre}${sec(sp)}${post}` } : {}) }, ...kids.map(build)); if (bind) { el.value = at(bind) || def || ''; refs[bind] = el; }
    if (ref) { if (ref.endsWith('[]')) (refs[ref.slice(0, -2)] ||= []).push(el); else refs[ref] = el; } return el;
  };
  return { refs, show: (root, view) => { for (const k of Object.keys(refs)) delete refs[k]; root.replaceChildren(...view.map(build).filter(Boolean)); return refs; },
    blank: (root, text) => { for (const k of Object.keys(refs)) delete refs[k]; root.replaceChildren(domEl(doc, 'p', { role: 'alert', text })); } };
}

export const HEX64_RE = /^[0-9a-f]{64}$/, ERR_STATE = Object.freeze({ ok: false, code: 'ERR_STATE' });
export const isHex64 = (s) => typeof s === 'string' && HEX64_RE.test(s);
const gd = (p, k) => Object.getOwnPropertyDescriptor(p, k)?.get ?? null, taP = Object.getPrototypeOf(Uint8Array.prototype), u8Set = Uint8Array.prototype.set;
const [taB, taO, taL] = [gd(taP, 'buffer'), gd(taP, 'byteOffset'), gd(taP, 'byteLength')], [dvB, dvO, dvL] = [gd(DataView.prototype, 'buffer'), gd(DataView.prototype, 'byteOffset'), gd(DataView.prototype, 'byteLength')];
const [abL, abD] = [gd(ArrayBuffer.prototype, 'byteLength'), gd(ArrayBuffer.prototype, 'detached')];
const FENCE_OPS = new Set(['host_fs_revoke_slot', 'host_fs_revoke_space', 'host_fs_mount', 'host_fs_mark_persist_uncertain', 'host_framed_latch', 'host_fs_mark_quarantined_persisted']);
const RO_AFS = new Set(['afs_query', 'afs_read', 'afs_inspect_caps', 'afs_telemetry']);

export const makeCodedError = (code, msg) => Object.assign(new Error(`${code}: ${msg}`), { code });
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

// Holder of the Pure Alien presentation gate state (desktop_ui_gate.aln); putFn runs only after admission.
const viewSig = (v) => JSON.stringify(v ?? null);
export class PresentationGate {
  constructor() { this.s = { authorityGen: 1, permittedClass: 'lock', required: [], hwm: {}, draws: {}, activeDrawId: 0, nextDrawId: 1, writtenFrames: 0, rejectedCount: 0, settledDraws: 0 }; this.refused = new Set(); }
  get authorityGen() { return this.s.authorityGen; } get permittedClass() { return this.s.permittedClass; } get requiredIndicators() { return this.s.required; } get activeDrawId() { return this.s.activeDrawId; }
  get writtenFrames() { return this.s.writtenFrames; } get rejectedCount() { return this.s.rejectedCount; } settledTimes(id) { return this.s.draws[id]?.n || 0; }
  installAuthority(ag, cls, req = []) { const s = isSafeInt(ag) ? ui('gate_install', { s: this.s, ag, cls, req }) : null; if (s) this.s = s; return s !== null; }
  forceEmergency() { this.s = { ...this.s, authorityGen: this.s.authorityGen + 100, permittedClass: 'emergency', required: [], draws: {}, activeDrawId: 0 }; }
  setRequiredIndicators(req = []) { return this.installAuthority(this.authorityGen, this.permittedClass, req); }
  tryWriteCut(f, view, putFn) {
    const r = ui('gate_admit', { s: this.s, f: { ag: f.authorityGen, cls: f.frameClass, sub: f.submissionId, strip: f.stripVerified === true, inds: f.indicators, occluded: view?.panelOccluded === true, view: viewSig(view),
      qualified: view?.qualified === true } });
    if (!r.ok) this.refused.add(r.drawId); // owes exactly one settlement, which can never qualify
    const prev = this.s; this.s = r.s; // published first: putFn may re-enter and install a newer authority
    if (r.ok) try { putFn(f); } catch (e) { const draws = { ...this.s.draws }; delete draws[r.drawId]; const own = this.s.activeDrawId === r.drawId; this.s = this.s === r.s ? { ...prev, nextDrawId: r.s.nextDrawId } : { ...this.s, draws, activeDrawId: own ? 0 : this.s.activeDrawId }; throw e; }
    return { drawId: r.drawId, written: r.ok, reason: r.reason };
  }
  settleDraw(id, kind, view) {
    if (this.refused.delete(id)) { this.s = { ...this.s, settledDraws: this.s.settledDraws + 1 }; return { settledNow: true, written: false, qualified: false }; }
    const r = ui('gate_settle', { s: this.s, id, kind, view: viewSig(view), qual: view?.qualified === true }); this.s = r.s; return r.ret; }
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
  const group = domEl(doc, 'div', { id: 'fs-recovery-controls', cls: 'control-group' }), ctrl = { group, buttons: {}, sync: null, lastExport: null }; let exported = false, pending = false;
  const mark = (e, p, last) => { exported = e; pending = p; if (last !== undefined) ctrl.lastExport = last; }, report = (a, res, err) => { ctrl.sync(); onResult?.(a, res, err); };
  const step = (a, fn) => (ev) => { Promise.resolve().then(() => fn(ev)).then((res) => report(a, res, null)).catch((err) => { if (a === 'export-quarantine') mark(false, false, null); report(a, null, err); }); };
  const V = viewer(doc, { 'confirm-intent': step('confirm-intent', (e) => bridge.confirmIntentRecovery(e)), 'repair-degraded': step('repair-degraded', (e) => bridge.repairDegradedSlot(e)),
    'export-quarantine': step('export-quarantine', async (e) => { const res = await bridge.exportQuarantinedStore(e), d = await deliverQuarantineExport(doc, res, opts); mark(Boolean(d.confirmed), !d.confirmed, d.payload); return res; }),
    'discard-quarantine': step('discard-quarantine', async (e) => { const res = await bridge.discardQuarantinedStore(e); if (res?.ok) mark(false, false, null); return res; }),
    'confirm-export-saved': (ev) => { const ok = ev?.isTrusted === true && (ev.type === 'click' || ev.type === 'keydown') && ev.target?.dataset?.alienConfirm === 'confirm-export-saved';
      if (!ok || !pending || !ctrl.lastExport) return report('confirm-export-saved', null, new Error(ok ? 'ERR_STATE: no pending export to confirm' : 'ERR_RIGHTS: requires a trusted operator confirmation gesture'));
      mark(true, false); report('confirm-export-saved', { ok: true, confirmed: true }, null); } });
  const flags = () => ui('recovery', { reason: bridge.recoveryReason || 'none', exported, pending });
  ctrl.sync = () => { group.hidden = (bridge.recoveryReason || 'none') === 'none'; for (const [, p] of flags()) { const b = ctrl.buttons[p.ref]; b.hidden = p.hidden; b.disabled = p.disabled; } };
  Object.assign(ctrl.buttons, V.show(group, flags())); container.appendChild(group); ctrl.sync(); return ctrl;
}

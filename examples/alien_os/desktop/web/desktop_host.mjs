// examples/alien_os/desktop/web/desktop_host.mjs -- Audited T3-Wasm Host Shim (TCB).
// Zero innerHTML/outerHTML/insertAdjacentHTML; <= 1,500 LOC; form-factor agnostic (mobile portrait,
// mobile landscape, and desktop wide viewports); usable in real browsers AND headless Node v24.
// Implements Section 10.1 obligations + full interactive flagship browser desktop:
//   1. Input: isTrusted filter BEFORE setPointerCapture, synchronous view_epoch, canvas-local
//      device-pixel pointer mapping, mouse pointercancel/lostpointercapture -> PTR-RETIRE,
//      explicit mouse buttons bitmap -> DOM button mapping, bounded 256-entry ring, SAK chords
//      (Ctrl+Alt+Shift+Escape / Ctrl+Alt+L / Ctrl+Alt+Delete -> immediate SAK; Ctrl+Alt+S -> SAK menu).
//   2. Presentation (EV-R): authority_gen + frame class + per-authority submission_id HWM + kernel
//      strip_verified + kernel required indicators checked at write-cut; exact 1:1 device-pixel
//      qualifyView() at write-cut and rAF report-cut; honest 2-step handoff via host_report_present;
//      W1 single-settlement with synchronous retirement of superseded activeDrawId.
//   3. Private ES #hostToken on WasmDesktopKernel; sticky framed_ro latch; authenticated re-boot.
//   4. Interactive Canvas Window Manager, TCB Overlays (Launcher, Camera/Photo Consent, Revoke, SAK Menu),
//      Certified App & Decoder Workers (CID pinned), OPFS Persistence Adapter (with RAM fallback),
//      and Pinned-Digest AudioWorklet Speaker Chime.

import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from './desktop_worklet.mjs';
import { buildAppCompactFrame, buildBrowserSubFrame, encodeSyntheticSnapshotPng, workerRpc } from './desktop_worker.mjs';

const TE = new TextEncoder();
const TD = new TextDecoder();
const TD_STRICT = new TextDecoder('utf-8', { fatal: true });
const HEX64_RE = /^[0-9a-f]{64}$/;
const MAX_EVENT_RING = 256;
const MOUSE_BIT_TO_DOM_BUTTON = [0, 2, 1, 3, 4];
const VALID_FRAME_CLASSES = new Set(['ordinary', 'lock', 'neutral', 'emergency', 'teardown']);

const APP_META = {
  'alien-files': { dom: 3, workerKey: 'alien_files', label: 'AlienFiles' },
  'alien-browser': { dom: 5, workerKey: 'alien_browser', label: 'AlienBrowser' },
  'alien-pic': { dom: 6, workerKey: 'alien_pic', label: 'AlienPic' },
  'sec-inspector': { dom: 11, workerKey: 'sec_inspector', label: 'Inspector' },
  'ui-decode': { dom: 17, workerKey: 'ui_decode', label: 'UI Decoder' },
};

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
  return Boolean(view.visible && view.top && !view.opener && view.inViewport && view.inStage !== false && view.identityTransform && dprExact);
}

async function sha256HexBrowser(bytes) {
  const digest = await globalThis.crypto.subtle.digest('SHA-256', bytes);
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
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

// Wrapper around alien_os_desktop.wasm stateful kernel (os_k_boot, os_k_exec, os_k_read) with private #hostToken.
export class WasmDesktopKernel {
  #hostToken = '';
  #nextHostReqId = 1;

  constructor(instance) {
    this.instance = instance;
    this.e = instance.exports;
    this._lastNowMs = 0;
    if (typeof this.e.alien_lib_init === 'function') this.e.alien_lib_init();
  }

  static async fromBytes(wasmBytes) {
    if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) {
      throw new Error('ERR_CORRUPT: desktop kernel wasm must be Uint8Array or ArrayBuffer');
    }
    const bytes = wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes);
    const mod = await WebAssembly.compile(bytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_CORRUPT: desktop kernel wasm must have zero imports');
    return new WasmDesktopKernel(await WebAssembly.instantiate(mod, {}));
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
        this.e.alien_wasm_free(p);
        return copy;
      }
      this.e.alien_wasm_free(p);
      if (r < -cap) { cap = -r; continue; }
      throw new Error(`ERR_STATE: kernel read returned ${r}`);
    }
    throw new Error('ERR_SIZE: response exceeded resize loop');
  }

  boot(bootId, opts = {}) {
    if (typeof globalThis.crypto?.getRandomValues !== 'function') throw new Error('ERR_STATE: crypto.getRandomValues is required for boot host_nonce');
    const nonceBytes = new Uint8Array(32);
    globalThis.crypto.getRandomValues(nonceBytes);
    const hostNonce = [...nonceBytes].map((b) => b.toString(16).padStart(2, '0')).join('');
    const manifestObj = { w: isSafeInt(opts.w) ? opts.w : 512, h: isSafeInt(opts.h) ? opts.h : 300, now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000, framed_ro: Boolean(opts.framed_ro), host_nonce: hostNonce };
    if (this.#hostToken && opts.omitHostToken !== true) manifestObj.host_token = this.#hostToken;
    const man = TE.encode(JSON.stringify(manifestObj)), mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), opts.framed_ro ? 1n : 0n, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') { this.#hostToken = parsed.host_token; this.#nextHostReqId = 1; delete parsed.host_token; }
      if (parsed && parsed.ok && isSafeInt(manifestObj.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, manifestObj.now_ms);
      return parsed;
    } finally { this.e.alien_wasm_free(mp); }
  }
  execRawHandle(envelope) {
    const raw = TE.encode(JSON.stringify(envelope)), rp = this._allocBytes(raw);
    try { return Number(this.e.os_k_exec(rp, BigInt(raw.length))); } finally { this.e.alien_wasm_free(rp); }
  }
  readHandleJson(handleId) { return JSON.parse(TD.decode(this._readBytes((p, c) => this.e.os_k_read(BigInt(handleId), p, BigInt(c))))); }
  execJson(envelope) { const rid = this.execRawHandle(envelope); return rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid); }
  execHostCtrl(hostCtrl, nowMs) {
    const ctrl = nowMs !== undefined ? { ...hostCtrl, now_ms: nowMs } : hostCtrl;
    const r = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl });
    if (r && r.ok) {
      if (isSafeInt(r.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, r.now_ms);
      else if (isSafeInt(ctrl.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, ctrl.now_ms);
    }
    return r;
  }
  execHostOp(op, args = [], nowMs, reqId) {
    const rid = isSafeInt(reqId) && reqId > 0 ? reqId : this.#nextHostReqId++;
    const env = { ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: rid, host_token: this.#hostToken, body: JSON.stringify({ op, args }) };
    if (isSafeInt(nowMs)) { env.now_ms = nowMs; env.wall_ms = nowMs; }
    const r = this.execJson(env);
    if (r && r.status === 'OK' && isSafeInt(nowMs)) this._lastNowMs = Math.max(this._lastNowMs, nowMs);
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
    } finally { this.e.alien_wasm_free(p); }
  }
}

// Authority-checked presentation & W1 single-settlement gate (Sol M1).
export class PresentationGate {
  constructor() {
    this.authorityGen = 1; this.permittedClass = 'lock'; this.hwmSubByAuth = new Map();
    this.requiredIndicators = new Set(); this.pendingDraws = new Map();
    this.activeDrawId = 0; this.nextDrawId = 1; this.settledCount = new Map();
    this.rejectedCount = 0; this.writtenFrames = 0;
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
    const drawId = this.nextDrawId++;
    const hwm = this.hwmSubByAuth.get(frame.authorityGen) || 0;
    const indsOk = Array.isArray(frame.indicators), inds = indsOk ? frame.indicators.slice() : [];
    const missingInd = !indsOk || [...this.requiredIndicators].some((ind) => !inds.includes(ind));
    const slotBusy = this.activeDrawId !== 0 && this.pendingDraws.has(this.activeDrawId) && !this.pendingDraws.get(this.activeDrawId).settled;
    const allowed = frame.authorityGen === this.authorityGen && frame.frameClass === this.permittedClass &&
      isSafeInt(frame.submissionId) && frame.submissionId > hwm && frame.stripVerified === true && !missingInd && !slotBusy;
    if (!allowed) {
      this.rejectedCount++;
      const reason = !frame.stripVerified ? 'STRIP_UNVERIFIED' : missingInd ? 'MISSING_INDICATOR' : slotBusy ? 'SLOT_BUSY' : 'RETIRED';
      this.pendingDraws.set(drawId, { drawId, authGen: frame.authorityGen, frameClass: frame.frameClass, subId: frame.submissionId, indicators: inds, written: false, settled: false, retiredByTakeover: false, viewSnap });
      return { drawId, written: false, reason };
    }
    putFn(frame); this.hwmSubByAuth.set(frame.authorityGen, frame.submissionId); this.writtenFrames++;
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
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${bw}x${bh}|${cw}x${ch}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.opener ? 1 : 0}|${view.inViewport ? 1 : 0}|${view.inStage !== false ? 1 : 0}|${view.identityTransform ? 1 : 0}`;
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
    const rec = { kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: isSakMenu, code: ev.code || '', key: ev.key || '', repeat: Boolean(ev.repeat), ime, viewEpoch: vm.viewEpoch, t: typeof ev.timeStamp === 'number' ? ev.timeStamp : 0 };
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

// Complete T3-Wasm Host Shim controller binding WasmDesktopKernel + PresentationGate + InputNormalizer +
// DecoderPoolController + Worklet credits + certified Workers + OPFS + Interactive WM & TCB overlays.
export class DesktopHostShim {
  #authorityGen = 1;
  constructor(kernel, opts = {}) {
    this.kernel = kernel; this.framedRo = Boolean(opts.framedRo); this.locked = true;
    this.curW = 512; this.curH = 300;
    this.gate = new PresentationGate(); this.input = new InputNormalizer();
    this.decoderPool = new DecoderPoolController(2);
    this.worklet = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);
    this.opfs = new OpfsPhotoStore({ readOnly: this.framedRo });
    this.manifest = null; this.workers = new Map(); this.workerMeta = new Map();
    this._pendingBoots = new Map(); this._workerIncSeq = 1; this._workerScriptVerified = false;
    this.destroyed = false; this.authEpoch = 0;
    this.workerRpcTimeoutMs = isSafeInt(opts.workerRpcTimeoutMs) && opts.workerRpcTimeoutMs > 0 ? opts.workerRpcTimeoutMs : 4000;
    this.appWindows = new Map(); this.activeTracks = []; this.activeAudioSources = [];
    this.audioCtx = null; this.audioWorkletNode = null; this.audioWorkletVerified = false;
    this.chimeCount = 0; this.camLive = false; this.camFrames = 0; this.selectedFileIdx = 0;
    this.filesInputActive = false; this.filesNewName = ''; this.workerFrames = 0;
    this.browserUrl = 'https://alienos.local/home'; this.browserUrlDraft = this.browserUrl;
    this.browserUrlEditing = false; this.browserUrlSelectAll = false; this.browserNavCount = 0;
    this.snapInfo = ''; this.snapRgba = 0x3b6e8cff; this.lastSnap = null;
    this.photoGranted = ''; this.decodedTiles = 0; this.dragState = null; this.resizeState = null; this.overlayPress = null;
    this._overlayOpenSubId = 0; this.lastOverlayPresent = null; this._workerReqSeq = 1;
    this.halted = false; this.deferredRender = null; this.mediaRecentlyActive = false;
    this.lastBoot = null; this.lastHandoff = null; this._lastHostNowMs = 0; this._tickTimer = null;
    this.appReqIds = { 'alien-files': 1, 'alien-browser': 1, 'alien-pic': 1, 'sec-inspector': 1 };
    this.onStatusChange = typeof opts.onStatusChange === 'function' ? opts.onStatusChange : null;
    this.onCameraChange = typeof opts.onCameraChange === 'function' ? opts.onCameraChange : null;
    this.canvas = opts.canvas || null;
    this.ctx = this.canvas ? this.canvas.getContext('2d') : null;
    this.measureViewFn = typeof opts.measureView === 'function' ? opts.measureView : () => {
      const v = { visible: true, w: this.curW, h: this.curH, backingW: this.curW, backingH: this.curH, cssW: this.curW, cssH: this.curH, dpr: 1, ox: 0, oy: 0, top: !this.framedRo, opener: false, inViewport: true, inStage: true, identityTransform: true, viewEpoch: this.input.viewEpoch };
      return { ...v, qualified: qualifyView(v) };
    };
  }
  _appExec(ep, op, args) {
    return this.kernel.execJson({ ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++, body: JSON.stringify({ op, args }) });
  }

  _nextHostNowMs(minMs) {
    const wall = typeof performance?.now === 'function' ? Math.floor(performance.now()) + 1000 : (this._lastHostNowMs + 1);
    const kNow = this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0;
    return (this._lastHostNowMs = Math.max(isSafeInt(minMs) && minMs >= 0 ? minMs : wall, Math.max(this._lastHostNowMs, kNow) + 1));
  }
  tickHost() {
    if (this.halted) return { ok: false, code: 'ERR_STATE' };
    const now = this._nextHostNowMs();
    return this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_tick', now_ms: now, wall_ms: now }));
  }
  startTickTimer(intervalMs = 1000) {
    if (this._tickTimer !== null) return;
    this._tickTimer = setInterval(() => { if (this.halted) this.stopTickTimer(); else this.tickHost(); }, Math.max(10, isSafeInt(intervalMs) ? intervalMs : 1000));
    if (typeof this._tickTimer?.unref === 'function') this._tickTimer.unref();
  }
  stopTickTimer() { if (this._tickTimer !== null) { clearInterval(this._tickTimer); this._tickTimer = null; } }
  destroy() { this.destroyed = true; this.authEpoch++; this.stopTickTimer(); this.teardownMediaAndWorkers(); }
  _guardKernel(fn) {
    try { return fn(); } catch (err) {
      const msg = String(err?.message || err);
      this.haltTrap(msg);
      return { ok: false, code: 'ERR_TRAP', detail: msg };
    }
  }
  _syncCanvasExactDpr(w, h) {
    if (!this.canvas) return;
    const dpr = (typeof window !== 'undefined' && window.devicePixelRatio > 0) ? window.devicePixelRatio : 1;
    if (this.canvas.width !== w || this.canvas.height !== h) { this.canvas.width = w; this.canvas.height = h; }
    if (this.canvas.style) { this.canvas.style.width = `${w / dpr}px`; this.canvas.style.height = `${h / dpr}px`; }
  }
  _notifyStatus(text) { if (this.onStatusChange) { try { this.onStatusChange(text); } catch (_) {} } }
  _notifyCamera(live) {
    this.camLive = Boolean(live);
    if (live) this.mediaRecentlyActive = true;
    if (this.onCameraChange) { try { this.onCameraChange(this.camLive); } catch (_) {} }
  }

  _stopMediaAndAudio() {
    this.#authorityGen++; this.authEpoch++; this.worklet.beginRetire();
    if (this.audioWorkletNode) { try { this.audioWorkletNode.port.postMessage({ type: 'stop' }); this.audioWorkletNode.disconnect(); } catch (_) {} this.audioWorkletNode = null; }
    if (this.audioCtx) { try { this.audioCtx.close(); } catch (_) {} this.audioCtx = null; }
    for (const t of this.activeTracks) { try { t.stop(); } catch (_) {} }
    this.activeTracks = [];
    for (const s of this.activeAudioSources) { try { s.stop(); s.disconnect(); } catch (_) {} }
    this.activeAudioSources = [];
  }
  _retireWorker(ep, w) {
    if (w) { try { w.terminate(); } catch (_) {} }
    if (this.workers.get(ep) === w) this.workers.delete(ep);
    if (this.workerMeta.get(ep)?.worker === w) this.workerMeta.delete(ep);
  }
  teardownMediaAndWorkers() {
    this.dragState = null; this.resizeState = null; this.overlayPress = null; this._overlayOpenSubId = 0;
    this._stopMediaAndAudio(); this._pendingBoots.clear();
    for (const w of this.workers.values()) { try { w.terminate(); } catch (_) {} }
    this.workers.clear(); this.workerMeta.clear();
    if (this.decoderPool.activeJobId !== 0 && this.decoderPool.abortJob(this.decoderPool.activeJobId)) this.decoderPool.onRetiringSettled();
  }
  async initBrowserExtras() {
    if (this.framedRo) this.opfs.setReadOnly(true);
    else await this.opfs.init();
    if (typeof fetch === 'function' && typeof window !== 'undefined') {
      try { const resp = await fetch('./manifest.json'); if (resp.ok) this.manifest = await resp.json(); } catch (_) {}
    }
  }

  // Boot a certified TC1 Worker module (pinned script+Wasm SHA-256 CID, schema, incarnation & timeout cleanup).
  async ensureCertifiedWorker(ep) {
    const active = () => !this.destroyed && !this.halted && !this.framedRo && !this.locked;
    if (!active() || typeof Worker === 'undefined' || !this.manifest) return null;
    if (this.workers.has(ep) && this.workerMeta.get(ep)?.booted) return this.workerMeta.get(ep);
    if (this._pendingBoots.has(ep)) return this._pendingBoots.get(ep);
    const meta = APP_META[ep];
    const info = meta && this.manifest.workers && this.manifest.workers[meta.workerKey];
    if (!info || typeof info.cid !== 'string' || !HEX64_RE.test(info.cid)) return null;
    const inc = this._workerIncSeq++;
    const p = (async () => {
      let w = null;
      try {
        if (typeof fetch === 'function' && !this._workerScriptVerified) {
          const expScript = this.manifest.worker_script_sha256 || this.manifest.web_digests?.['desktop_worker.mjs'];
          if (typeof expScript !== 'string' || !HEX64_RE.test(expScript)) return null;
          const sResp = await fetch('./desktop_worker.mjs');
          if (!active() || !sResp?.ok) return null;
          const sBuf = await sResp.arrayBuffer();
          if (!active()) return null;
          if ((await sha256HexBrowser(new Uint8Array(sBuf))) !== expScript || !active()) return null;
          this._workerScriptVerified = true;
        }
        const wResp = await fetch(`./${info.file}`);
        if (!active() || !wResp?.ok) return null;
        const wasmBytes = await wResp.arrayBuffer();
        if (!active()) return null;
        if ((await sha256HexBrowser(new Uint8Array(wasmBytes))) !== info.cid || !active()) return null;
        w = new Worker('./desktop_worker.mjs', { type: 'module' });
        const bootRes = await workerRpc(
          w, { type: 'boot', wasmBytes, expectedCid: info.cid, maxPages: info.max_pages, dom: meta.dom, gen: 1, ep },
          [wasmBytes], (d) => d.type === 'boot_ok' || d.type === 'boot_err', this.workerRpcTimeoutMs,
        );
        const minOk = isSafeInt(bootRes.memMin) && bootRes.memMin >= 1 && (info.min_pages === undefined || bootRes.memMin === info.min_pages);
        const maxOk = isSafeInt(bootRes.memMax) && bootRes.memMax >= bootRes.memMin && bootRes.memMax === info.max_pages;
        if (bootRes.type !== 'boot_ok' || !active() || bootRes.cid !== info.cid || !minOk || !maxOk) {
          try { w.terminate(); } catch (_) {} return null;
        }
        const reqId = this._workerReqSeq++;
        const stepRes = await workerRpc(
          w, { type: 'step', reqId, w: this.curW, h: this.curH }, null,
          (d) => d.reqId === reqId && (d.type === 'step_ok' || d.type === 'step_err'), this.workerRpcTimeoutMs,
        );
        if (stepRes.type !== 'step_ok' || !active()) { try { w.terminate(); } catch (_) {} return null; }
        this.workers.set(ep, w);
        const rec = { ep, dom: meta.dom, file: info.file, cid: bootRes.cid, cidShort: bootRes.cid.slice(0, 10), memMin: bootRes.memMin, memMax: bootRes.memMax, stepOut: stepRes.result, booted: true, incarnation: inc, worker: w };
        this.workerMeta.set(ep, rec);
        return rec;
      } catch (_) {
        if (w) { try { w.terminate(); } catch (_) {} }
        return null;
      } finally {
        if (this._pendingBoots.get(ep) === p) this._pendingBoots.delete(ep);
      }
    })();
    this._pendingBoots.set(ep, p);
    return p;
  }

  // Decode AlienFiles thumbnail tiles through certified dom=17 ui_decode.wasm Worker under W6 admission + timeout/error cleanup.
  async decodeFilesTiles() {
    const dec = await this.ensureCertifiedWorker('ui-decode');
    const w = dec && this.workers.get('ui-decode');
    if (!w) return 0;
    const items = this.opfs.list();
    let okCount = 0;
    for (let i = 0; i < Math.min(4, items.length); i++) {
      const jobId = this._workerReqSeq++;
      if (!this.decoderPool.startJob(jobId)) break;
      try {
        const res = await workerRpc(
          w, { type: 'decode_tile', reqId: jobId, tileId: items[i].id, w: 96, h: 64 }, null,
          (d) => d.reqId === jobId && (d.type === 'tile_ok' || d.type === 'tile_err'), this.workerRpcTimeoutMs,
        );
        if (res.type === 'tile_ok' && this.workers.get('ui-decode') === w && !this.destroyed && !this.halted && !this.framedRo && !this.locked) {
          this.decoderPool.completeJob(jobId);
          okCount++;
        } else {
          if (this.decoderPool.abortJob(jobId)) this.decoderPool.onRetiringSettled();
          this._retireWorker('ui-decode', w);
          break;
        }
      } catch (_) {
        if (this.decoderPool.abortJob(jobId)) this.decoderPool.onRetiringSettled();
        this._retireWorker('ui-decode', w);
        break;
      }
    }
    this.decodedTiles = okCount;
    return okCount;
  }

  // Play bounded chime via kernel host_audio_chime + fail-closed digest-pinned AudioWorklet & authority fencing.
  async playSpeakerChime(freqHz = 660, durationMs = 140) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    const gen0 = this.#authorityGen;
    const stillAuth = () => !this.halted && !this.framedRo && !this.locked && this.#authorityGen === gen0;
    const r = this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_audio_chime', freq_hz: freqHz, duration_ms: durationMs }));
    if (!r || !r.ok) return r;
    this.chimeCount = r.chimes || (this.chimeCount + 1);
    let audioState = 'headless-muted';
    const Ctx = globalThis.AudioContext || globalThis.webkitAudioContext;
    if (typeof Ctx === 'function') {
      const expected = this.manifest?.web_digests?.['desktop_worklet.mjs'];
      if (typeof expected !== 'string' || !/^[0-9a-f]{64}$/.test(expected)) {
        this.audioWorkletVerified = false;
        return { ok: false, code: 'ERR_CORRUPT', detail: 'missing or malformed worklet digest', audioState: 'refused-unverified', workletVerified: false };
      }
      let localCtx = null;
      try {
        if (!this.audioWorkletVerified) {
          const resp = await fetch('./desktop_worklet.mjs');
          if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
          if (!resp || !resp.ok) return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet fetch failed', audioState: 'refused-unverified', workletVerified: false };
          const buf = await resp.arrayBuffer();
          if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
          const actual = await sha256HexBrowser(new Uint8Array(buf));
          if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
          if (actual !== expected) {
            this.audioWorkletVerified = false;
            return { ok: false, code: 'ERR_CORRUPT', detail: 'worklet digest mismatch', audioState: 'refused-unverified', workletVerified: false };
          }
          this.audioWorkletVerified = true;
        }
        if (!this.audioCtx) {
          localCtx = new Ctx();
          if (localCtx.audioWorklet && typeof localCtx.audioWorklet.addModule === 'function') {
            await localCtx.audioWorklet.addModule('./desktop_worklet.mjs');
            if (!stillAuth()) { try { localCtx.close(); } catch (_) {} return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' }; }
            const NodeCtor = globalThis.AudioWorkletNode;
            if (typeof NodeCtor === 'function') {
              const node = new NodeCtor(localCtx, 'alien-chime-synth');
              node.connect(localCtx.destination);
              this.audioWorkletNode = node;
            }
          }
          this.audioCtx = localCtx;
          localCtx = null;
        }
        const ctx = this.audioCtx;
        if (ctx && ctx.state === 'suspended' && typeof ctx.resume === 'function') {
          await Promise.race([ctx.resume(), new Promise((res) => setTimeout(res, 40))]);
          if (!stillAuth()) return { ok: false, code: 'ERR_STATE', detail: 'authority superseded' };
        }
        if (this.audioWorkletNode && this.audioCtx?.state === 'running') {
          this.audioWorkletNode.port.postMessage({ type: 'chime', freqHz, durationMs });
          audioState = 'played';
        } else {
          audioState = this.audioCtx?.state || 'suspended';
        }
      } catch (_) {
        if (localCtx) { try { localCtx.close(); } catch (_) {} }
        audioState = 'headless-muted';
      }
    }
    this._notifyStatus(`Audio chime #${this.chimeCount} (${audioState})`);
    return { ...r, audioState, workletVerified: this.audioWorkletVerified };
  }

  _presentKernelFrame(r) {
    if (!r || !r.ok || !r.fb_w || !r.fb_h) return r;
    this.curW = r.fb_w;
    this.curH = r.fb_h;
    if (r.lock_state !== undefined) this.locked = r.lock_state !== 1;
    const inds = Array.isArray(r.indicators) ? r.indicators : [];
    this._notifyCamera(inds.includes('camera'));
    const cls = r.qstate !== 0 ? 'emergency'
      : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary')));
    const ag = r.authority_gen || this.gate.authorityGen;
    const reqInds = Array.isArray(r.required_indicators) ? r.required_indicators : [];
    if (ag > this.gate.authorityGen || cls !== this.gate.permittedClass || reqInds.join(',') !== [...this.gate.requiredIndicators].join(',')) {
      this.gate.installAuthority(ag, cls, reqInds);
    }
    this.renderCurrentFramebuffer(r.fb_w, r.fb_h, cls, r.submission_id, ag, r.strip_verified === true, inds);
    return r;
  }

  bootDesktop(w, h, nowMs) {
    return this._guardKernel(() => {
      this.authEpoch++; this.deferredRender = null; this.overlayPress = null; this._overlayOpenSubId = 0;
      const t = isSafeInt(nowMs) && nowMs >= 0 ? (this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs)) : this._nextHostNowMs();
      this.lastBoot = this.kernel.boot(7, { w, h, now_ms: t, framed_ro: this.framedRo });
      this.framedRo = Boolean(this.lastBoot.framed_ro);
      if (this.framedRo) this.opfs.setReadOnly(true);
      this.locked = this.lastBoot.lock_state !== 1;
      this.curW = this.lastBoot.fb_w || w; this.curH = this.lastBoot.fb_h || h;
      const cls = this.framedRo ? 'teardown' : 'lock';
      this.gate.installAuthority(this.lastBoot.authority_gen || 1, cls, this.lastBoot.required_indicators || []);
      this.renderCurrentFramebuffer(this.curW, this.curH, cls, this.lastBoot.submission_id || 1, this.lastBoot.authority_gen || 1, this.lastBoot.strip_verified === true && this.lastBoot.ok === true, this.lastBoot.indicators || []);
      this._notifyStatus(this.framedRo ? 'Read-Only (Framed)' : 'Locked');
      return this.lastBoot;
    });
  }

  _finishSettledDraw(wr, frameClass, submissionId, authorityGen, snap1) {
    const sr = this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1);
    if (this.halted || this.framedRo || authorityGen < this.gate.authorityGen) {
      return sr;
    }
    const needOverlayReport = this._overlayOpenSubId > 0 && submissionId >= this._overlayOpenSubId;
    if (sr.settledNow && (frameClass === 'lock' || frameClass === 'neutral' || needOverlayReport)) {
      const lockOrNeutral = frameClass === 'lock' || frameClass === 'neutral';
      if (lockOrNeutral) this._lastHostNowMs = Math.max(this._lastHostNowMs, this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0);
      const reportNow = lockOrNeutral ? this._lastHostNowMs
        : (typeof requestAnimationFrame === 'function' ? this._nextHostNowMs() : this._lastHostNowMs);
      const rep = this.kernel.execHostCtrl({
        op: 'host_report_present', sub_id: submissionId, auth_gen: authorityGen,
        frame_class: frameClass, verified: sr.qualified === true,
        view_epoch: isSafeInt(snap1?.viewEpoch) ? snap1.viewEpoch : this.input.viewEpoch,
        now_ms: reportNow,
      });
      if (lockOrNeutral) this.lastHandoff = rep;
      if (needOverlayReport) this.lastOverlayPresent = rep;
      if (rep && rep.ok && !this.halted && !this.framedRo && authorityGen === this.gate.authorityGen) {
        if (frameClass === 'neutral' && rep.latched === true && rep.lock_state === 1) {
          if (this.gate.installAuthority(authorityGen, 'ordinary', [...this.gate.requiredIndicators])) {
            this.locked = false;
            this._notifyStatus('Unlocked');
          }
        } else {
          this.locked = rep.lock_state !== 1;
          if (frameClass === 'lock' && rep.latched === true && rep.lock_state === 2) {
            this._notifyStatus('Locked');
          }
        }
      }
    }
    if (!this.halted && this.deferredRender && this.gate.activeDrawId === 0) {
      const d = this.deferredRender;
      this.deferredRender = null;
      if (d.authorityGen === this.gate.authorityGen && d.frameClass === this.gate.permittedClass) {
        this._guardKernel(() => this.renderCurrentFramebuffer(d.w, d.h, d.frameClass, d.submissionId, d.authorityGen, d.stripVerified, d.indicators));
      }
    }
    return sr;
  }

  renderCurrentFramebuffer(w, h, frameClass, submissionId, authorityGen, stripVerified, indicators = []) {
    if (this.halted) return { written: false, reason: 'HALTED' };
    if (!Number.isFinite(w) || !Number.isFinite(h)) return { written: false, reason: 'BAD_DIMS' };
    const cw = Math.max(512, Math.min(1280, Math.floor(w)));
    const ch = Math.max(200, Math.min(800, Math.floor(h)));
    const rgba = this.kernel.readFramebufferRgba(cw, ch);
    this._syncCanvasExactDpr(cw, ch);
    const snap0 = this.measureViewFn();
    const wr = this.gate.tryWriteCut(
      { authorityGen, frameClass, submissionId, stripVerified: Boolean(stripVerified), indicators, rgba, w: cw, h: ch },
      snap0,
      (frame) => {
        if (this.canvas && this.ctx) {
          this._syncCanvasExactDpr(frame.w, frame.h);
          const img = this.ctx.createImageData(frame.w, frame.h);
          img.data.set(frame.rgba);
          this.ctx.putImageData(img, 0, 0);
        }
      },
    );
    if (!wr.written && wr.reason === 'SLOT_BUSY') {
      this.deferredRender = { w: cw, h: ch, frameClass, submissionId, authorityGen, stripVerified, indicators };
    }
    if (typeof requestAnimationFrame === 'function') {
      requestAnimationFrame(() => this._guardKernel(() => this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, this.measureViewFn())));
    } else {
      this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, this.measureViewFn());
    }
    return { ...wr, w: cw, h: ch, rgbaLen: rgba.length };
  }

  // Honest 2-step unlock handoff (Sol H5).
  unlockWithFixture(passphrase, nowMs) {
    if (this.framedRo || this.halted) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const t = isSafeInt(nowMs) && nowMs >= 0 ? (this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs)) : this._nextHostNowMs();
      const r = this.kernel.execHostCtrl({ op: 'host_unlock', passphrase, now_ms: t });
      if (r.ok) {
        this.deferredRender = null;
        this.curW = r.fb_w;
        this.curH = r.fb_h;
        this.locked = r.lock_state !== 1;
        this.gate.installAuthority(r.authority_gen, 'neutral', r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, 'neutral', r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
        if (this.lastHandoff && this.lastHandoff.ok && this.lastHandoff.latched_kind === 'neutral') {
          return { ...r, lock_state: this.lastHandoff.lock_state, handoff_latched: this.lastHandoff.latched === true };
        }
      }
      return r;
    });
  }

  recomposeViewport(w, h, opts = {}) {
    if (this.halted) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const resized = w !== this.curW || h !== this.curH || Boolean(opts.viewEpochBumped);
      if (resized) this.overlayPress = null;
      const r = this.kernel.execHostCtrl({
        op: 'host_recompose', w, h, cam_ind: Boolean(opts.camInd), mic_ind: Boolean(opts.micInd),
        title: opts.title || '', body: opts.body || '', lock_handoff: Boolean(opts.lockHandoff),
        view_epoch_bumped: resized,
      });
      if (r.ok) {
        this.curW = r.fb_w;
        this.curH = r.fb_h; this.locked = r.lock_state !== 1;
        if (this.locked || r.qstate !== 0 || this.framedRo) this._overlayOpenSubId = 0;
        else if (resized && this._overlayOpenSubId > 0) this._overlayOpenSubId = r.submission_id;
        this._notifyCamera(Array.isArray(r.indicators) && r.indicators.includes('camera'));
        if (r.pending_handoff === 'lock' || r.pending_handoff === 'neutral') {
          this.deferredRender = null;
          if (this.gate.activeDrawId !== 0) this.gate.settleDraw(this.gate.activeDrawId, 'cancelled', null);
        }
        const cls = r.qstate !== 0 ? 'emergency'
          : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary')));
        this.gate.installAuthority(r.authority_gen, cls, r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, cls, r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
      }
      return r;
    });
  }
  forwardInputEvent(rec) {
    if (this.halted || this.framedRo || !rec) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => this.kernel.execHostOp('ui_host_input', [
      rec.kind, rec.x ?? 0, rec.y ?? 0, rec.button ?? 0, rec.viewEpoch || 1, rec.code || '',
    ], this._nextHostNowMs()));
  }
  triggerSak(viewEpoch = 1) {
    if (this.halted || this.framedRo) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      this.dragState = null; this.resizeState = null; this.overlayPress = null; this._overlayOpenSubId = 0;
      this._stopMediaAndAudio();
      const r = this.kernel.execHostOp('ui_host_sak', [1, viewEpoch], this._nextHostNowMs());
      if (r.status === 'OK') {
        this.locked = true; this._notifyCamera(false); this.deferredRender = null; this._notifyStatus('Locked (SAK)');
        this.recomposeViewport(this.curW, this.curH, { lockHandoff: true });
      }
      return r;
    });
  }

  handleVisibilityChange(visible) {
    if (this.halted) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => this.kernel.execHostOp('ui_host_visibility', [Boolean(visible)], this._nextHostNowMs()));
  }

  getWindows() { return this.halted ? { ok: false, windows: [] } : this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_windows' })); }

  focusWindow(sid) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_focus', sid })));
  }

  moveWindow(sid, x, y) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: Math.round(x), y: Math.round(y) })));
  }

  resizeWindow(sid, w, h) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      this.tickHost();
      let foundEp = null, foundInfo = null;
      for (const [ep, info] of this.appWindows.entries()) { if (info.sid === sid) { foundEp = ep; foundInfo = info; break; } }
      const reqW = Math.round(w), reqH = Math.round(h);
      const r = this.kernel.execHostCtrl({ op: 'host_wm_resize', sid, w: reqW, h: reqH, no_compose: Boolean(foundEp) });
      if (!r || !r.ok) return r;
      if (foundEp && foundInfo) {
        foundInfo.w = r.w; foundInfo.h = r.h;
        if (isSafeInt(r.configure_seq) && r.configure_seq > 0) foundInfo.cfgSeq = r.configure_seq;
        if (foundEp === 'alien-browser' && isSafeInt(r.sub_sid) && r.sub_sid > 0) {
          foundInfo.subSid = r.sub_sid; foundInfo.subW = r.sub_w; foundInfo.subH = r.sub_h;
          const sc = buildBrowserSubFrame(1, r.sub_w, r.sub_h, this._appState('alien-browser'));
          this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: r.sub_sid, seq: 1, compact: sc });
        }
        if (foundInfo.surfaceHandle > 0 && foundEp !== 'sec-inspector') {
          this._appExec(foundEp, 'ui_configure_ack', [foundInfo.surfaceHandle, foundInfo.cfgSeq]);
        }
        this._refreshAppFrame(foundEp);
        return r;
      }
      return this._presentKernelFrame(r);
    });
  }

  async captureCameraSnapshot() {
    if (this.destroyed || this.halted || this.framedRo || this.locked || !this.camLive) return { ok: false, code: 'ERR_STATE' };
    const snapEpoch = this.authEpoch;
    const stillValid = () => !this.destroyed && !this.halted && !this.framedRo && !this.locked && this.camLive && this.authEpoch === snapEpoch;
    const nextFrame = this.camFrames + 1, inW = 32, inH = 24;
    const png = encodeSyntheticSnapshotPng(inW, inH, nextFrame);
    let rgba = 0x4b8ec4ff, pw = inW, ph = inH, viaWorker = false;
    const dec = await this.ensureCertifiedWorker('ui-decode');
    if (!stillValid()) return { ok: false, code: 'ERR_STATE' };
    const w = dec && this.workers.get('ui-decode');
    if (w) {
      const jobId = this._workerReqSeq++;
      if (this.decoderPool.startJob(jobId)) {
        const pngBuf = png.buffer.slice(png.byteOffset, png.byteOffset + png.byteLength);
        let res = null;
        try {
          res = await workerRpc(w, { type: 'decode_png_thumb', reqId: jobId, pngBuf }, [pngBuf],
            (d) => d.reqId === jobId && (d.type === 'png_ok' || d.type === 'png_err'), this.workerRpcTimeoutMs);
        } catch (_) { res = null; }
        const scrubRes = () => { if (res?.thumbBuf instanceof ArrayBuffer && res.thumbBuf.byteLength > 0) new Uint8Array(res.thumbBuf).fill(0); };
        if (!stillValid() || this.workers.get('ui-decode') !== w) {
          scrubRes();
          if (this.decoderPool.abortJob(jobId)) this.decoderPool.onRetiringSettled();
          return { ok: false, code: 'ERR_STATE' };
        }
        const dimsOk = res && res.type === 'png_ok' && isSafeInt(res.w) && res.w >= 1 && res.w <= 2048 &&
          isSafeInt(res.h) && res.h >= 1 && res.h <= 2048 && res.w === inW && res.h === inH && typeof res.rgba === 'number';
        if (dimsOk) {
          this.decoderPool.completeJob(jobId);
          rgba = res.rgba >>> 0; pw = res.w; ph = res.h; viaWorker = true;
          scrubRes();
        } else {
          scrubRes();
          if (this.decoderPool.abortJob(jobId)) this.decoderPool.onRetiringSettled();
          this._retireWorker('ui-decode', w);
        }
      }
    }
    if (!stillValid() || (w && viaWorker && this.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
    await this.opfs.addItem(`snap_${nextFrame}.png`, 'cam', rgba);
    if (!stillValid() || (w && viaWorker && this.workers.get('ui-decode') !== w)) return { ok: false, code: 'ERR_STATE' };
    this.camFrames = nextFrame;
    this.snapRgba = rgba;
    this.snapInfo = `Snap #${this.camFrames}: PNG ${pw}x${ph} (${viaWorker ? 'dom=17' : 'local'})`;
    this.lastSnap = { frame: this.camFrames, w: pw, h: ph, bytes: png.length, rgba, viaWorker };
    this._refreshAppFrame('alien-pic');
    if (this.appWindows.has('alien-files')) this._refreshAppFrame('alien-files');
    this._notifyStatus(this.snapInfo);
    return { ok: true, ...this.lastSnap };
  }

  async createFilesEntry(rawName) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    const clean = String(rawName || '').trim() || `note_${this.opfs.list().length + 1}.txt`;
    const added = await this.opfs.addItem(clean, 'user', 0x3fb950ff);
    this.filesInputActive = false;
    this.filesNewName = '';
    this.selectedFileIdx = Math.max(0, this.opfs.list().length - 1);
    this._refreshAppFrame('alien-files');
    this._notifyStatus(`Created ${added.name} (${this.opfs.backend})`);
    return { ok: true, item: added };
  }

  navigateBrowser(rawUrl) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    this.tickHost();
    const clean = String(rawUrl || '').trim().slice(0, 40) || 'https://alienos.local/home';
    this.browserUrl = clean; this.browserUrlDraft = clean;
    this.browserUrlEditing = false; this.browserUrlSelectAll = false;
    this.browserNavCount++;
    const info = this.appWindows.get('alien-browser');
    if (info && info.subSid > 0) {
      info.frameSeq = (info.frameSeq || 1) + 1;
      const subCompact = buildBrowserSubFrame(info.frameSeq, info.subW || (info.w - 20), info.subH || Math.max(60, info.h - 76), this._appState('alien-browser'));
      this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.subSid, seq: info.frameSeq, compact: subCompact });
    }
    this._refreshAppFrame('alien-browser');
    this._notifyStatus(`Browser -> ${clean}`);
    return { ok: true, url: clean, navCount: this.browserNavCount };
  }

  handleRoutedKey(rec, fwdRes) {
    if (!rec || rec.kind !== 'KEY-DOWN' || rec.ime === 'ime_owned' || this.destroyed || this.halted || this.framedRo || this.locked) return false;
    const res = fwdRes?.status === 'OK' ? fwdRes.result : null;
    if (!res || res.routed !== true) return false;
    const key = String(rec.key || '');
    if (res.focused_dom === 5) {
      if (key === 'Enter') { this.navigateBrowser(this.browserUrlDraft); return true; }
      if (key === 'Backspace') {
        this.browserUrlEditing = true;
        this.browserUrlDraft = this.browserUrlSelectAll ? '' : this.browserUrlDraft.slice(0, -1);
        this.browserUrlSelectAll = false;
        this._refreshAppFrame('alien-browser');
        return true;
      }
      if (key === 'Escape') { this.browserUrlEditing = false; this.browserUrlSelectAll = false; this.browserUrlDraft = this.browserUrl; this._refreshAppFrame('alien-browser'); return true; }
      if (key.length === 1 && key.charCodeAt(0) >= 32 && key.charCodeAt(0) <= 126) {
        this.browserUrlEditing = true;
        if (this.browserUrlSelectAll) { this.browserUrlDraft = key; this.browserUrlSelectAll = false; }
        else if (this.browserUrlDraft.length < 36) this.browserUrlDraft += key;
        this._refreshAppFrame('alien-browser');
        return true;
      }
    } else if (res.focused_dom === 3 && this.filesInputActive) {
      if (key === 'Enter') { this.createFilesEntry(this.filesNewName); return true; }
      if (key === 'Backspace') { this.filesNewName = this.filesNewName.slice(0, -1); this._refreshAppFrame('alien-files'); return true; }
      if (key === 'Escape') { this.filesInputActive = false; this.filesNewName = ''; this._refreshAppFrame('alien-files'); return true; }
      if (key.length === 1 && key.charCodeAt(0) >= 32 && key.charCodeAt(0) <= 126 && this.filesNewName.length < 20) {
        this.filesNewName += key;
        this._refreshAppFrame('alien-files');
        return true;
      }
    }
    return false;
  }

  closeWindow(sid) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      let foundEp = null, foundInfo = null;
      for (const [ep, info] of this.appWindows.entries()) { if (info.sid === sid) { foundEp = ep; foundInfo = info; break; } }
      if (foundEp && foundInfo?.surfaceHandle > 0 && foundEp !== 'sec-inspector') {
        const rd = this._appExec(foundEp, 'ui_surface_destroy', [foundInfo.surfaceHandle]);
        if (rd.status === 'OK') {
          this.appWindows.delete(foundEp);
          const rec = this.recomposeViewport(this.curW, this.curH);
          this._notifyStatus(`Closed ${APP_META[foundEp].label}`);
          return { ...rec, closed_sid: sid, via: 'ui_surface_destroy' };
        }
      }
      const r = this.kernel.execHostCtrl({ op: 'host_wm_close', sid });
      if (r && r.ok && foundEp) this.appWindows.delete(foundEp);
      this._presentKernelFrame(r);
      if (r && r.ok) this._notifyStatus(`Closed window #${sid}`);
      return r;
    });
  }
  openOverlay(mode, targetRef = 0) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      this.dragState = null; this.resizeState = null; this.overlayPress = null; this.lastOverlayPresent = null;
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_open', mode, target_ref: targetRef, now_ms: this._nextHostNowMs() });
      if (r && r.ok) {
        this._overlayOpenSubId = mode === 'none' ? 0 : (r.overlay_open_sub_id || r.submission_id || 0);
        this._notifyStatus(mode === 'none' ? 'Desktop ready' : `TCB Overlay: ${mode}`);
        this._presentKernelFrame(r);
        const pms = this.lastOverlayPresent?.ok ? (this.lastOverlayPresent.overlay_presented_ms || 0) : 0;
        return { ...r, overlay_presented_ms: pms, overlay_shown_ms: pms };
      }
      return r;
    });
  }
  toggleLauncher() {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    const ws = this.getWindows();
    return this.openOverlay(ws && ws.overlay_mode === 'launcher' ? 'none' : 'launcher', 0);
  }
  actOnOverlay(action, item = '', nowMs) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const t = isSafeInt(nowMs) ? Math.max(nowMs, this._lastHostNowMs + 1) : this._nextHostNowMs();
      this._lastHostNowMs = Math.max(this._lastHostNowMs, t);
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_action', action, item, now_ms: t, view_epoch: this.input.viewEpoch });
      if (!r || !r.ok) return r;
      this._overlayOpenSubId = 0; this.overlayPress = null;
      this._presentKernelFrame(r);
      if (r.decision === 'launch' && r.launch_app) this.launchApp(r.launch_app);
      else if (r.decision === 'allowed' && r.cam_live) { this.camFrames++; this._refreshAppFrame('alien-pic'); this._refreshAppFrame('sec-inspector'); this._notifyStatus('Camera LIVE (TCB CAM pill ON)'); }
      else if (r.decision === 'allowed' && r.photo_granted) { this.photoGranted = r.photo_granted; this._refreshAppFrame('alien-pic'); this._notifyStatus(`Photo granted: ${r.photo_granted}`); }
      else if (r.decision === 'revoked') { this.authEpoch++; this._refreshAppFrame('sec-inspector'); this._refreshAppFrame('alien-pic'); this._notifyStatus(`Revoked grant #${r.revoked_ref}`); }
      else if (r.decision === 'sak_lock') return this.triggerSak(this.input.viewEpoch);
      else if (r.decision === 'stop_cam') { this.authEpoch++; this._refreshAppFrame('alien-pic'); this._refreshAppFrame('sec-inspector'); this._notifyStatus('Camera stopped'); }
      else if (r.decision === 'open_inspector') this.launchApp('sec-inspector');
      return r;
    });
  }
  stopCamera() {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      this.authEpoch++;
      for (const t of this.activeTracks) { try { t.stop(); } catch (_) {} }
      this.activeTracks = [];
      const r = this.kernel.execHostCtrl({ op: 'host_stop_camera' });
      this._presentKernelFrame(r);
      if (r && r.ok) { this._refreshAppFrame('alien-pic'); this._refreshAppFrame('sec-inspector'); this._notifyStatus('Camera stopped (CAM pill OFF)'); }
      return r;
    });
  }

  _defaultWinGeom(ep) {
    const wide = this.curW >= 960;
    const w = wide ? 400 : Math.min(356, Math.max(320, this.curW - 32));
    const h = wide ? 256 : Math.min(240, Math.max(150, Math.floor((this.curH - 96) / 2)));
    if (wide) {
      if (ep === 'alien-files') return { x: 24, y: 84, w, h };
      if (ep === 'alien-pic') return { x: 448, y: 84, w, h };
      if (ep === 'alien-browser') return { x: 64, y: 380, w: 420, h };
      return { x: 516, y: 380, w: 420, h };
    }
    const y2 = Math.min(Math.max(84, this.curH - h - 12), 84 + h + 44);
    if (ep === 'alien-files') return { x: 20, y: 84, w, h };
    if (ep === 'alien-pic') return { x: Math.max(20, this.curW - w - 20), y: 84, w, h };
    if (ep === 'alien-browser') return { x: 20, y: y2, w, h };
    return { x: Math.max(20, this.curW - w - 20), y: y2, w, h };
  }

  _appState(ep, inspRows = [], grants = []) {
    const wm = this.workerMeta.get(ep);
    const cidShort = wm ? wm.cidShort : '';
    if (ep === 'alien-files') {
      return { cidShort, backend: this.opfs.backend, items: this.opfs.list(), selectedFileIdx: this.selectedFileIdx, decodedTiles: this.decodedTiles, filesInputActive: this.filesInputActive, filesNewName: this.filesNewName };
    }
    if (ep === 'alien-pic') {
      return { cidShort, camLive: this.camLive, camFrames: this.camFrames, photoGranted: this.photoGranted, snapInfo: this.snapInfo, snapRgba: this.snapRgba };
    }
    if (ep === 'alien-browser') {
      return { cidShort, url: this.browserUrl, urlDraft: this.browserUrlDraft, urlEditing: this.browserUrlEditing, navCount: this.browserNavCount };
    }
    return { cidShort, inspRows, grants };
  }

  async _refreshViaWorker(ep) {
    if (ep === 'sec-inspector') { this._refreshAppFrame(ep); return true; }
    const info = this.appWindows.get(ep);
    const w = this.workers.get(ep);
    if (!info || !w || this.destroyed || this.locked || this.framedRo || this.halted) return false;
    const snapCfgSeq = info.cfgSeq, snapSubSid = info.subSid, snapW = info.w, snapH = info.h;
    const seq = (info.frameSeq || 1) + 1, reqId = this._workerReqSeq++;
    let res = null;
    try {
      res = await workerRpc(w, {
        type: 'render_frame', reqId, ep, seq, w: snapW, h: snapH,
        subW: ep === 'alien-browser' ? (info.subW || snapW - 20) : 0,
        subH: ep === 'alien-browser' ? (info.subH || Math.max(60, snapH - 76)) : 0,
        state: this._appState(ep),
      }, null, (d) => d.reqId === reqId && (d.type === 'frame_ok' || d.type === 'frame_err'), this.workerRpcTimeoutMs);
    } catch (_) { this._retireWorker(ep, w); return false; }
    const validBuf = (b) => b instanceof ArrayBuffer && b.byteLength > 0 && b.byteLength <= 65536;
    if (!res || res.type !== 'frame_ok' || res.principal?.ep !== ep || !validBuf(res.frameBuf) ||
        (res.subBuf !== null && res.subBuf !== undefined && !validBuf(res.subBuf))) {
      this._retireWorker(ep, w);
      return false;
    }
    if (this.workers.get(ep) !== w || this.appWindows.get(ep) !== info || this.destroyed || this.halted ||
        this.locked || this.framedRo || info.cfgSeq !== snapCfgSeq || info.subSid !== snapSubSid ||
        info.w !== snapW || info.h !== snapH) {
      return false;
    }
    let compact = '', subCompact = '';
    try {
      compact = TD_STRICT.decode(new Uint8Array(res.frameBuf));
      if (ep === 'alien-browser' && res.subBuf && info.subSid > 0) subCompact = TD_STRICT.decode(new Uint8Array(res.subBuf));
    } catch (_) { this._retireWorker(ep, w); return false; }
    info.frameSeq = Math.max(info.frameSeq || 1, seq);
    this.workerFrames++;
    this._guardKernel(() => {
      if (subCompact && info.subSid > 0) {
        this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.subSid, seq: info.frameSeq, compact: subCompact });
      }
      const rc = this._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, 1, compact]);
      if (rc && rc.status === 'OK') this.recomposeViewport(this.curW, this.curH);
    });
    return true;
  }

  _refreshAppFrame(ep) {
    const info = this.appWindows.get(ep);
    if (!info || this.locked || this.framedRo || this.halted) return;
    this.tickHost();
    info.frameSeq = (info.frameSeq || 1) + 1;
    if (ep === 'sec-inspector') {
      const iRes = this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]);
      const rows = (iRes?.status === 'OK' && Array.isArray(iRes.result?.rows)) ? iRes.result.rows : [];
      const ws = this.getWindows();
      const compact = buildAppCompactFrame(ep, info.frameSeq, info.w, info.h, this._appState(ep, rows, Array.isArray(ws?.grants) ? ws.grants : []));
      this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.sid, seq: info.frameSeq, compact }));
      return;
    }
    const compact = buildAppCompactFrame(ep, info.frameSeq, info.w, info.h, this._appState(ep));
    const rc = this._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, 1, compact]);
    if (rc && rc.status === 'OK') this.recomposeViewport(this.curW, this.curH);
  }
  launchApp(appName) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const ep = appName === 'alien-pic' ? 'alien-pic' : (appName === 'alien-browser' ? 'alien-browser' : (appName === 'sec-inspector' ? 'sec-inspector' : 'alien-files'));
      const existing = this.appWindows.get(ep);
      if (existing) {
        const ws = this.getWindows();
        if (ws?.windows?.some((w) => w.sid === existing.sid)) {
          this.focusWindow(existing.sid); this._refreshAppFrame(ep);
          return { ok: true, status: 'OK', sid: existing.sid, surface_handle: existing.surfaceHandle, focused: true };
        }
        this.appWindows.delete(ep);
      }
      const geom = this._defaultWinGeom(ep);
      if (ep === 'sec-inspector') {
        const iRes = this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]);
        const rows = (iRes?.status === 'OK' && Array.isArray(iRes.result?.rows)) ? iRes.result.rows : [];
        const ws = this.getWindows();
        const compact = buildAppCompactFrame(ep, 1, geom.w, geom.h, this._appState(ep, rows, Array.isArray(ws?.grants) ? ws.grants : []));
        const rc = this.kernel.execHostCtrl({ op: 'host_create_inspector_window', x: geom.x, y: geom.y, w: geom.w, h: geom.h, compact });
        if (rc && rc.ok) {
          this.appWindows.set(ep, { sid: rc.sid, surfaceHandle: 0, cfgSeq: 1, frameSeq: 1, w: geom.w, h: geom.h });
          this._presentKernelFrame(rc); this._notifyStatus(`Inspector: ${rows.length} rows`);
          this.ensureCertifiedWorker(ep).then((wm) => { if (wm) this._refreshViaWorker(ep); }).catch(() => {});
          return { ...iRes, ok: true, sid: rc.sid, fb_sha256: rc.fb_sha256 };
        }
        return iRes;
      }
      const meta = APP_META[ep];
      const gm = this.kernel.execHostCtrl({ op: 'host_mint_gesture', dom: meta.dom, gen: 1, sid: 0 });
      const gest = (gm?.ok && isSafeInt(gm.gesture)) ? gm.gesture : 0;
      const r1 = this._appExec(ep, 'ui_surface_create', [1, 0, geom.w, geom.h, gest]);
      if (r1.status !== 'OK') return r1;
      const sh = r1.result.surface_handle, cseq = r1.result.configure_seq;
      const r2 = this._appExec(ep, 'ui_configure_ack', [sh, cseq]);
      if (r2.status !== 'OK') return r2;
      const compact = buildAppCompactFrame(ep, 1, geom.w, geom.h, this._appState(ep));
      const r3 = this._appExec(ep, 'ui_commit', [sh, 1, 1, compact]);
      if (r3.status !== 'OK') return r3;
      const matching = (this.getWindows()?.windows || []).filter((w) => w.dom === meta.dom && w.kind === 0);
      const sid = matching.length > 0 ? matching[matching.length - 1].sid : 0;
      const winRec = { sid, surfaceHandle: sh, inputHandle: r1.result.input_handle || 0, cfgSeq: cseq, frameSeq: 1, w: geom.w, h: geom.h, subSid: 0, subW: 0, subH: 0 };
      this.appWindows.set(ep, winRec);
      if (sid > 0) {
        this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: geom.x, y: geom.y, no_compose: true });
        this.kernel.execHostCtrl({ op: 'host_wm_focus', sid, no_compose: true });
      }
      let subSid = 0;
      if (ep === 'alien-browser' && sid > 0) {
        const sw = geom.w - 20, shSub = Math.max(80, geom.h - 76);
        const rs = this.kernel.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: sid, rel_x: 10, rel_y: 50, w: sw, h: shSub, compact: buildBrowserSubFrame(1, sw, shSub, this._appState(ep)), no_compose: true });
        if (rs && rs.ok) { subSid = rs.sub_sid; winRec.subSid = subSid; winRec.subW = sw; winRec.subH = shSub; }
      }
      const rec = this.recomposeViewport(this.curW, this.curH);
      this._notifyStatus(`Launched ${meta.label}`);
      this.ensureCertifiedWorker(ep).then(async (wm) => {
        if (!wm || this.locked || this.halted) return;
        if (ep === 'alien-files') await this.decodeFilesTiles();
        await this._refreshViaWorker(ep);
      }).catch(() => {});
      return { ok: true, status: 'OK', surface_handle: sh, sid, sub_sid: subSid, fb_sha256: rec.fb_sha256 };
    });
  }

  _hitTestOverlay(ws, x, y) {
    if (ws.overlay_mode === 'launcher' && Array.isArray(ws.launcher_tiles)) {
      for (const t of ws.launcher_tiles) {
        if (x >= t.x && x < t.x + t.w && y >= t.y && y < t.y + t.h) return { kind: 'launcher_tile', id: t.id, positive: true };
      }
      return { kind: 'cancel', id: 'backdrop', positive: false };
    }
    const r = ws.overlay_rect;
    if (r && x >= r.ok_x && x < r.ok_x + r.ok_w && y >= r.ok_y && y < r.ok_y + r.ok_h) return { kind: 'allow', id: 'ok', positive: true };
    if (r && x >= r.cancel_x && x < r.cancel_x + r.cancel_w && y >= r.cancel_y && y < r.cancel_y + r.cancel_h) return { kind: 'cancel', id: 'cancel', positive: false };
    return null;
  }

  // Handle trusted canvas pointer interactions: TCB strip (exact os_display geometry), matched pointerup overlays & WM.
  handleCanvasPointer(rec) {
    if (!rec || this.halted || this.framedRo || this.locked) return;
    const x = rec.x ?? 0;
    const y = rec.y ?? 0;
    if (rec.kind === 'PTR-RETIRE') { this.dragState = null; this.resizeState = null; this.overlayPress = null; return; }
    if (rec.kind === 'PTR-UP') {
      this.dragState = null;
      this.resizeState = null;
      const press = this.overlayPress;
      this.overlayPress = null;
      if (press && press.pointerId === rec.pointerId && (rec.button ?? 0) === 0 && (rec.viewEpoch || this.input.viewEpoch) === press.viewEpoch) {
        const ws = this.getWindows();
        if (ws && ws.ok && ws.overlay_mode === press.mode) {
          const hit = this._hitTestOverlay(ws, x, y);
          if (hit && hit.kind === press.kind && hit.id === press.id) {
            if (hit.kind === 'launcher_tile') this.actOnOverlay('launch', hit.id);
            else if (hit.kind === 'allow') this.actOnOverlay('allow', '');
          }
        }
      }
      return;
    }
    if (rec.kind === 'PTR-MOVE') {
      if (this.resizeState && this.resizeState.pointerId === rec.pointerId) {
        const nw = Math.max(320, this.resizeState.origW + (x - this.resizeState.startX));
        const nh = Math.max(150, this.resizeState.origH + (y - this.resizeState.startY));
        if (Math.abs(nw - this.resizeState.lastW) >= 4 || Math.abs(nh - this.resizeState.lastH) >= 4) {
          this.resizeState.lastW = nw; this.resizeState.lastH = nh;
          this.resizeWindow(this.resizeState.sid, nw, nh);
        }
        return;
      }
      if (this.dragState && this.dragState.pointerId === rec.pointerId) {
        const nx = this.dragState.origX + (x - this.dragState.startX);
        const ny = this.dragState.origY + (y - this.dragState.startY);
        if (Math.abs(nx - this.dragState.lastX) >= 4 || Math.abs(ny - this.dragState.lastY) >= 4) {
          this.dragState.lastX = nx;
          this.dragState.lastY = ny;
          this.moveWindow(this.dragState.sid, nx, ny);
        }
      }
      return;
    }
    if (rec.kind !== 'PTR-DOWN') return;
    const ws = this.getWindows();
    if (!ws || !ws.ok) return;

    if (y < 40) {
      if (x >= 0 && x < 40) this.toggleLauncher();
      else if (ws.cam_live && x >= ws.w - 472 && x < ws.w - 336) this.openOverlay('sak_menu', 0);
      else if (ws.mic_live && x >= ws.w - 336 && x < ws.w - 200) this.openOverlay('sak_menu', 0);
      return;
    }
    if (ws.overlay_mode && ws.overlay_mode !== 'none') {
      const hit = this._hitTestOverlay(ws, x, y);
      if (!hit) { this.overlayPress = null; return; }
      if (!hit.positive) { this.overlayPress = null; this.actOnOverlay('cancel', ''); return; }
      if ((rec.button ?? 0) === 0) {
        this.overlayPress = { pointerId: rec.pointerId, mode: ws.overlay_mode, kind: hit.kind, id: hit.id, viewEpoch: rec.viewEpoch || this.input.viewEpoch };
      }
      return;
    }

    const wins = Array.isArray(ws.windows) ? ws.windows : [];
    for (let i = wins.length - 1; i >= 0; i--) {
      const w = wins[i];
      if (w.kind !== 0) continue;
      if (x >= w.x + w.w - 28 && x < w.x + w.w - 4 && y >= w.title_y + 2 && y < w.title_y + 26) { this.closeWindow(w.sid); return; }
      if (x >= w.x && x < w.x + w.w && y >= w.title_y && y < w.y) {
        this.focusWindow(w.sid);
        this.dragState = { sid: w.sid, pointerId: rec.pointerId, startX: x, startY: y, origX: w.x, origY: w.y, lastX: w.x, lastY: w.y };
        return;
      }
      if (x >= w.x && x < w.x + w.w && y >= w.y && y < w.y + w.h) {
        this.focusWindow(w.sid);
        const rx = x - w.x;
        const ry = y - w.y;
        if (rx >= w.w - 16 && ry >= w.h - 16) {
          this.resizeState = { sid: w.sid, pointerId: rec.pointerId, startX: x, startY: y, origW: w.w, origH: w.h, lastW: w.w, lastH: w.h };
          return;
        }
        if (w.dom === 6 && ry >= w.h - 42) {
          if (this.camLive) {
            const third = Math.floor(w.w / 3);
            if (rx < third) this.openOverlay('consent_photo', 0);
            else if (rx < third * 2) this.captureCameraSnapshot().catch(() => {});
            else this.stopCamera();
          } else if (rx < Math.floor(w.w / 2)) this.openOverlay('consent_photo', 0);
          else this.openOverlay('consent_cam', 0);
        } else if (w.dom === 11 && ry >= w.h - 42 && Array.isArray(ws.grants) && ws.grants.length > 0) {
          this.openOverlay('consent_revoke', ws.grants[ws.grants.length - 1].ref_id);
        } else if (w.dom === 3 && rx >= w.w - 80 && ry >= 8 && ry < 42) {
          if (this.filesInputActive && this.filesNewName.trim().length > 0) this.createFilesEntry(this.filesNewName).catch(() => {});
          else { this.filesInputActive = !this.filesInputActive; this._refreshAppFrame('alien-files'); }
        } else if (w.dom === 3 && ry >= 48 && ry < w.h - 32) {
          this.selectedFileIdx = Math.min(Math.max(0, this.opfs.list().length - 1), (ry < 48 + Math.floor((w.h - 90) / 2) ? 0 : 2) + (rx < Math.floor(w.w / 2) ? 0 : 1));
          this._refreshAppFrame('alien-files');
        } else if (w.dom === 5 && ry >= 8 && ry < 46) {
          const urlW = Math.max(120, w.w - 152);
          if (rx >= 18 + urlW && rx < 54 + urlW) this.navigateBrowser(this.browserUrlDraft);
          else if (rx >= 14 && rx < 18 + urlW) {
            this.browserUrlEditing = true; this.browserUrlSelectAll = true; this._refreshAppFrame('alien-browser');
          }
        }
        return;
      }
    }
  }

  latchLateFramedRo(camInd = false, micInd = false) {
    this.framedRo = true; this.locked = true; this.deferredRender = null;
    this.opfs.setReadOnly(true); this.teardownMediaAndWorkers();
    return this._guardKernel(() => {
      const r = this.kernel.execHostCtrl({ op: 'host_framed_latch', cam_ind: camInd, mic_ind: micInd });
      if (r.ok) {
        this.curW = r.fb_w; this.curH = r.fb_h;
        this.gate.installAuthority(r.authority_gen, 'teardown', r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, 'teardown', r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
        this._notifyStatus('Read-Only (Framed)');
      }
      return r;
    });
  }
  haltTrap(reason = 'kernel trap') {
    this.halted = true; this.stopTickTimer(); this.deferredRender = null;
    this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []);
    this.teardownMediaAndWorkers(); this._notifyStatus('Halted');
    if (this.canvas && this.ctx) {
      this.ctx.fillStyle = '#1c1010'; this.ctx.fillRect(0, 0, this.canvas.width || 512, this.canvas.height || 300);
      this.ctx.fillStyle = '#f85149'; this.ctx.font = 'bold 16px monospace'; this.ctx.fillText('AlienOS Halted (Emergency Takeover)', 16, 48);
      this.ctx.fillStyle = '#f0f6fc'; this.ctx.font = '13px monospace'; this.ctx.fillText(`Reason: ${String(reason).slice(0, 48)}`, 16, 76);
      if (this.mediaRecentlyActive) this.ctx.fillText('Notice: camera or microphone was recently active.', 16, 104);
    }
    return { halted: true, mediaRecentlyActive: this.mediaRecentlyActive };
  }
}

// Auto-boot when loaded directly in a browser page (not when imported by Node tests).
if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  window.addEventListener('DOMContentLoaded', async () => {
    const byId = (id) => document.getElementById(id);
    const canvas = byId('desktop-canvas'), stage = byId('canvas-stage'), imeProxy = byId('ime-proxy');
    const statusEl = byId('shell-status'), passInput = byId('unlock-passphrase'), btnCamera = byId('btn-camera');
    if (!canvas) return;
    const framedRo = detectFramedRo(window);
    const computeStageDims = () => {
      const dpr = window.devicePixelRatio > 0 ? window.devicePixelRatio : 1;
      const sr = stage ? stage.getBoundingClientRect() : { width: window.innerWidth, height: window.innerHeight };
      return { cw: Math.max(512, Math.min(1280, Math.floor((sr.width || window.innerWidth) * dpr))), ch: Math.max(200, Math.min(800, Math.floor((sr.height || window.innerHeight) * dpr))), dpr };
    };
    const measureLiveView = () => {
      const liveFramed = detectFramedRo(window), rect = canvas.getBoundingClientRect(), srect = stage?.getBoundingClientRect() || null;
      const dpr = window.devicePixelRatio > 0 ? window.devicePixelRatio : 1, vv = window.visualViewport;
      const scaleOk = !vv || Math.abs((vv.scale || 1) - 1) < 0.001, vpW = vv ? vv.width : window.innerWidth, vpH = vv ? vv.height : window.innerHeight;
      const inVp = rect.width > 0 && rect.height > 0 && rect.left >= -0.5 && rect.top >= -0.5 && rect.right <= vpW + 0.5 && rect.bottom <= vpH + 0.5 && scaleOk;
      const inStage = !srect || (rect.left >= srect.left - 0.5 && rect.top >= srect.top - 0.5 && rect.right <= srect.right + 0.5 && rect.bottom <= srect.bottom + 0.5);
      const tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
      const v = {
        visible: document.visibilityState === 'visible', w: canvas.width || Math.round(rect.width * dpr), h: canvas.height || Math.round(rect.height * dpr),
        backingW: canvas.width, backingH: canvas.height, cssW: rect.width, cssH: rect.height, dpr, ox: rect.left || 0, oy: rect.top || 0,
        top: !liveFramed, opener: Boolean(window.opener), inViewport: inVp, inStage, identityTransform: !tf || tf === 'none' || tf === 'matrix(1, 0, 0, 1, 0, 0)',
      };
      return { ...v, qualified: qualifyView(v) };
    };

    try {
      const bytes = new Uint8Array(await (await fetch('./alien_os_desktop.wasm')).arrayBuffer());
      const kernel = await WasmDesktopKernel.fromBytes(bytes);
      const shim = new DesktopHostShim(kernel, {
        framedRo, canvas, measureView: measureLiveView,
        onStatusChange: (txt) => { if (statusEl) statusEl.textContent = txt; },
        onCameraChange: (live) => {
          if (btnCamera) { btnCamera.textContent = live ? 'Stop Cam' : 'Camera'; btnCamera.classList.toggle('ctrl-btn-live', Boolean(live)); }
        },
      });
      await shim.initBrowserExtras();
      const d0 = computeStageDims();
      const boot = shim.bootDesktop(d0.cw, d0.ch);
      shim.startTickTimer(500);
      shim.input.measureView(measureLiveView());

      const handle = {
        getBoot: () => boot, getFramedRo: () => shim.framedRo, getLocked: () => shim.locked,
        getFrameClass: () => shim.gate.permittedClass, getViewEpoch: () => shim.input.viewEpoch,
        getViewQualified: () => measureLiveView().qualified, getDroppedUntrusted: () => shim.input.droppedUntrusted,
        getInputEvents: () => shim.input.events.slice(), getStatus: () => kernel.execHostCtrl({ op: 'host_status' }),
        getWindows: () => shim.getWindows(), getWorkers: () => Object.fromEntries(shim.workerMeta.entries()),
        getOpfsBackend: () => shim.opfs.backend, getFilesList: () => shim.opfs.list(),
        getBrowserUrl: () => shim.browserUrl, getWorkerFrames: () => shim.workerFrames, getLastSnap: () => shim.lastSnap,
        getAudioState: () => ({ chimes: shim.chimeCount, workletVerified: shim.audioWorkletVerified }),
      };
      if (new URLSearchParams(window.location.search).get('test_harness') === '1') {
        handle.unlockFixture = (pass) => shim.unlockWithFixture(pass);
        handle.recompose = (w, h, opts) => shim.recomposeViewport(w, h, opts);
        handle.haltTrap = (reason) => shim.haltTrap(reason);
      }
      window.__ALIEN_DESKTOP_HOST__ = Object.freeze(handle);

      const bindTrusted = (id, fn) => {
        const el = byId(id);
        if (el) el.addEventListener('click', (ev) => { if (ev.isTrusted !== true) shim.input.droppedUntrusted++; else fn(ev); });
      };
      bindTrusted('btn-unlock', () => {
        if (!passInput) return;
        const pass = passInput.value; passInput.value = '';
        const r = shim.unlockWithFixture(pass);
        if (!r?.ok && statusEl) statusEl.textContent = `Unlock failed (${r ? r.code : 'ERR'})`;
      });
      bindTrusted('btn-launcher', () => shim.toggleLauncher());
      bindTrusted('btn-launch-files', () => shim.launchApp('alien-files'));
      bindTrusted('btn-launch-pic', () => shim.launchApp('alien-pic'));
      bindTrusted('btn-launch-inspector', () => shim.launchApp('sec-inspector'));
      bindTrusted('btn-launch-browser', () => shim.launchApp('alien-browser'));
      bindTrusted('btn-photo-picker', () => { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_photo', 0); });
      bindTrusted('btn-camera', () => {
        if (shim.camLive) shim.stopCamera();
        else { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_cam', 0); }
      });
      bindTrusted('btn-audio-chime', () => { shim.playSpeakerChime(660, 140); });
      bindTrusted('btn-sys-menu', () => shim.openOverlay('sak_menu', 0));
      bindTrusted('btn-lock-sak', () => shim.triggerSak(shim.input.viewEpoch));

      const onPtr = (ev) => {
        if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; }
        if (ev.type === 'pointerdown' && typeof canvas.setPointerCapture === 'function') { try { canvas.setPointerCapture(ev.pointerId); } catch (_) {} }
        for (const rec of shim.input.onPointerEvent(ev, measureLiveView(), false)) { shim.forwardInputEvent(rec); shim.handleCanvasPointer(rec); }
      };
      for (const t of ['pointerdown', 'pointerup', 'pointermove', 'pointercancel', 'lostpointercapture']) canvas.addEventListener(t, onPtr);
      const onKey = (ev) => {
        const rec = shim.input.onKeyEvent(ev, measureLiveView(), false);
        if (!rec) return;
        if (rec.kind === 'SAK') shim.triggerSak(rec.viewEpoch);
        else if (rec.sakMenu && !shim.locked) shim.openOverlay('sak_menu', 0);
        else {
          const fwd = shim.forwardInputEvent(rec);
          if (shim.handleRoutedKey(rec, fwd) && typeof ev.preventDefault === 'function') ev.preventDefault();
        }
      };
      canvas.addEventListener('keydown', onKey);
      canvas.addEventListener('keyup', onKey);
      window.addEventListener('keydown', (ev) => {
        if (ev.target === canvas || ev.isTrusted !== true || ev.repeat || !ev.ctrlKey || !ev.altKey) return;
        const isSakKey = ev.code === 'KeyL' || ev.key === 'l' || ev.key === 'L' || ev.code === 'Delete' || ev.key === 'Delete' ||
          (ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape'));
        const isSakMenuKey = !ev.shiftKey && (ev.code === 'KeyS' || ev.key === 's' || ev.key === 'S');
        if (!isSakKey && !isSakMenuKey) return;
        const rec = shim.input.onKeyEvent(ev, measureLiveView(), false);
        if (rec?.kind === 'SAK') shim.triggerSak(rec.viewEpoch);
        else if (rec?.sakMenu && !shim.locked) shim.openOverlay('sak_menu', 0);
      });
      if (imeProxy) {
        imeProxy.addEventListener('compositionstart', () => { shim.input.composing = true; });
        imeProxy.addEventListener('compositionend', () => { shim.input.composing = false; });
      }
      window.addEventListener('blur', () => {
        shim.dragState = null; shim.resizeState = null; shim.overlayPress = null;
        if (imeProxy) { imeProxy.value = ''; try { imeProxy.blur(); } catch (_) {} }
        shim.input.onBlur(measureLiveView());
      });
      window.addEventListener('focus', () => shim.input.onFocusRegain(measureLiveView(), 0));
      window.addEventListener('resize', () => {
        const d = computeStageDims(), v0 = measureLiveView();
        if (!v0.top && !shim.framedRo) { shim.latchLateFramedRo(); return; }
        shim.recomposeViewport(d.cw, d.ch);
        shim.input.measureView(measureLiveView());
      });
      document.addEventListener('visibilitychange', () => { const v = measureLiveView(); shim.input.measureView(v); shim.handleVisibilityChange(v.visible); });
      window.addEventListener('pagehide', () => shim.destroy());
      window.addEventListener('beforeunload', () => shim.destroy());
    } catch (err) {
      const ctx = canvas.getContext('2d');
      if (ctx) {
        ctx.fillStyle = '#1c1010'; ctx.fillRect(0, 0, canvas.width || 390, canvas.height || 300);
        ctx.fillStyle = '#f85149'; ctx.font = '14px monospace';
        ctx.fillText(`Boot error: ${String(err?.message || err).slice(0, 64)}`, 16, 40);
      }
    }
  });
}

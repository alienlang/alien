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

const TE = new TextEncoder();
const TD = new TextDecoder();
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

function workerRpc(worker, msg, transfers, matchFn, timeoutMs = 4000) {
  return new Promise((resolve) => {
    let settled = false;
    const finish = (res) => {
      if (settled) return;
      settled = true;
      clearTimeout(timer);
      worker.removeEventListener('message', onMsg);
      worker.removeEventListener('error', onErr);
      worker.removeEventListener('messageerror', onErr);
      resolve(res);
    };
    const onMsg = (ev) => { if (ev.data && matchFn(ev.data)) finish(ev.data); };
    const onErr = (ev) => finish({ type: 'worker_error', code: 'ERR_TRAP', detail: String(ev?.message || 'worker error') });
    const timer = setTimeout(() => finish({ type: 'worker_timeout', code: 'ERR_TIMEOUT', detail: `timeout ${timeoutMs}ms` }), timeoutMs);
    worker.addEventListener('message', onMsg);
    worker.addEventListener('error', onErr);
    worker.addEventListener('messageerror', onErr);
    try {
      if (transfers && transfers.length) worker.postMessage(msg, transfers);
      else worker.postMessage(msg);
    } catch (err) {
      finish({ type: 'worker_error', code: 'ERR_TRAP', detail: String(err?.message || err) });
    }
  });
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
    if (typeof globalThis.crypto?.getRandomValues !== 'function') {
      throw new Error('ERR_STATE: crypto.getRandomValues is required for boot host_nonce');
    }
    const nonceBytes = new Uint8Array(32);
    globalThis.crypto.getRandomValues(nonceBytes);
    const hostNonce = [...nonceBytes].map((b) => b.toString(16).padStart(2, '0')).join('');
    const manifestObj = {
      w: isSafeInt(opts.w) ? opts.w : 512,
      h: isSafeInt(opts.h) ? opts.h : 300,
      now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000,
      framed_ro: Boolean(opts.framed_ro),
      host_nonce: hostNonce,
    };
    if (this.#hostToken && opts.omitHostToken !== true) manifestObj.host_token = this.#hostToken;
    const man = TE.encode(JSON.stringify(manifestObj));
    const mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), opts.framed_ro ? 1n : 0n, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') {
        this.#hostToken = parsed.host_token;
        this.#nextHostReqId = 1;
        delete parsed.host_token;
      }
      if (parsed && parsed.ok && isSafeInt(manifestObj.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, manifestObj.now_ms);
      return parsed;
    } finally {
      this.e.alien_wasm_free(mp);
    }
  }

  execRawHandle(envelope) {
    const raw = TE.encode(JSON.stringify(envelope));
    const rp = this._allocBytes(raw);
    try { return Number(this.e.os_k_exec(rp, BigInt(raw.length))); } finally { this.e.alien_wasm_free(rp); }
  }

  readHandleJson(handleId) {
    return JSON.parse(TD.decode(this._readBytes((p, c) => this.e.os_k_read(BigInt(handleId), p, BigInt(c)))));
  }

  execJson(envelope) {
    const rid = this.execRawHandle(envelope);
    return rid <= 0 ? { ok: false, code: `ERR_WIRE_${rid}` } : this.readHandleJson(rid);
  }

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
    } finally {
      this.e.alien_wasm_free(p);
    }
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
    const allowed = frame.authorityGen === this.authorityGen && frame.frameClass === this.permittedClass &&
      isSafeInt(frame.submissionId) && frame.submissionId > hwm && frame.stripVerified === true && !missingInd && !slotBusy;
    if (!allowed) {
      this.rejectedCount++;
      const reason = !frame.stripVerified ? 'STRIP_UNVERIFIED' : missingInd ? 'MISSING_INDICATOR' : slotBusy ? 'SLOT_BUSY' : 'RETIRED';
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
  constructor(maxRetiring = 2) {
    this.maxRetiring = maxRetiring;
    this.retiringSlots = 0;
    this.activeJobId = 0;
    this.completedCount = 0;
    this.abortedCount = 0;
  }
  canAdmit() { return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring; }
  startJob(jobId) { if (!this.canAdmit()) return false; this.activeJobId = jobId; return true; }
  completeJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.completedCount++; return true; }
  abortJob(jobId) { if (this.activeJobId !== jobId) return false; this.activeJobId = 0; this.retiringSlots++; this.abortedCount++; return true; }
  onRetiringSettled() { if (this.retiringSlots <= 0) return false; this.retiringSlots--; return true; }
}

// Section 10.1 item 1 input normalizer with canvas-local device-pixel mapping, isTrusted filter, SAK chords & 256 ring.
export class InputNormalizer {
  constructor() {
    this.viewEpoch = 1;
    this.lastViewSig = '';
    this.lastButtons = 0;
    this.heldKeys = new Set();
    this.activeContacts = new Set();
    this.composing = false;
    this.droppedUntrusted = 0;
    this.events = [];
  }

  _pushEvent(rec) {
    this.events.push(rec);
    if (this.events.length > MAX_EVENT_RING) this.events.splice(0, this.events.length - MAX_EVENT_RING);
  }

  measureView(view) {
    const bw = view.backingW !== undefined ? view.backingW : view.w;
    const bh = view.backingH !== undefined ? view.backingH : view.h;
    const cw = view.cssW !== undefined ? view.cssW : bw;
    const ch = view.cssH !== undefined ? view.cssH : bh;
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${bw}x${bh}|${cw}x${ch}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.opener ? 1 : 0}|${view.inViewport ? 1 : 0}|${view.inStage !== false ? 1 : 0}|${view.identityTransform ? 1 : 0}`;
    if (this.lastViewSig && sig !== this.lastViewSig) this.viewEpoch++;
    this.lastViewSig = sig;
    return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(view) };
  }

  onPointerEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) { this.droppedUntrusted++; return []; }
    const vm = this.measureView(view);
    const out = [];
    const t = typeof ev.timeStamp === 'number' && Number.isFinite(ev.timeStamp) ? ev.timeStamp : 0;
    const ptype = ev.pointerType || 'mouse';
    const pid = isSafeInt(ev.pointerId) ? ev.pointerId : 1;
    const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
    const ox = typeof view.ox === 'number' && Number.isFinite(view.ox) ? view.ox : 0;
    const oy = typeof view.oy === 'number' && Number.isFinite(view.oy) ? view.oy : 0;
    const rawX = typeof ev.clientX === 'number' && Number.isFinite(ev.clientX) ? ev.clientX : 0;
    const rawY = typeof ev.clientY === 'number' && Number.isFinite(ev.clientY) ? ev.clientY : 0;
    const localX = Math.floor((rawX - ox) * dpr);
    const localY = Math.floor((rawY - oy) * dpr);

    if (ev.type === 'pointercancel' || ev.type === 'lostpointercapture') {
      this.activeContacts.delete(pid);
      if (ptype === 'mouse') this.lastButtons = 0;
      const rec = { kind: 'PTR-RETIRE', pointerType: ptype, pointerId: pid, viewEpoch: vm.viewEpoch, t };
      this._pushEvent(rec);
      return [rec];
    }
    if (ptype === 'mouse' && typeof ev.buttons === 'number') {
      const prev = this.lastButtons;
      const cur = ev.buttons & 0x1f;
      const diff = prev ^ cur;
      for (let bit = 0; bit < 5; bit++) {
        if ((diff & (1 << bit)) !== 0) {
          out.push({ kind: (cur & (1 << bit)) !== 0 ? 'PTR-DOWN' : 'PTR-UP', pointerType: ptype, pointerId: pid, button: MOUSE_BIT_TO_DOM_BUTTON[bit], x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
        }
      }
      this.lastButtons = cur;
      if (diff === 0 && ev.type === 'pointermove') {
        out.push({ kind: 'PTR-MOVE', pointerType: ptype, pointerId: pid, x: localX, y: localY, viewEpoch: vm.viewEpoch, t });
      }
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
    const isSak = ev.type === 'keydown' && !ev.repeat && sakChord;
    const isSakMenu = ev.type === 'keydown' && !ev.repeat && sakMenuChord;
    if ((isSak || isSakMenu) && typeof ev.preventDefault === 'function') ev.preventDefault();
    if (ev.type === 'keydown') this.heldKeys.add(ev.code || ev.key);
    if (ev.type === 'keyup') this.heldKeys.delete(ev.code || ev.key);
    const rec = { kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'), sakMenu: isSakMenu, code: ev.code || '', key: ev.key || '', repeat: Boolean(ev.repeat), ime, viewEpoch: vm.viewEpoch, t: typeof ev.timeStamp === 'number' ? ev.timeStamp : 0 };
    this._pushEvent(rec);
    return rec;
  }

  onBlur(view) {
    const vm = this.measureView(view);
    this.heldKeys.clear(); this.activeContacts.clear(); this.lastButtons = 0; this.composing = false;
    const rec = { kind: 'PTR-RETIRE', reason: 'blur', viewEpoch: vm.viewEpoch };
    this._pushEvent(rec);
    return rec;
  }

  onFocusRegain(view, buttons = 0) {
    const vm = this.measureView(view);
    this.lastButtons = buttons & 0x1f;
    const rec = { kind: 'REGAIN', heldButtons: this.lastButtons, viewEpoch: vm.viewEpoch };
    this._pushEvent(rec);
    return rec;
  }
}

// CompactDisplayFrame command builders (coordinates in 1/16 px fixed-point, strictly <= 48 cmds & <= 3,900 B).
const cfRect = (x, y, w, h, rgba) => ['r', (x | 0) * 16, (y | 0) * 16, Math.max(1, w | 0) * 16, Math.max(1, h | 0) * 16, rgba >>> 0];
const cfStroke = (x, y, w, h, bw, rgba) => ['s', (x | 0) * 16, (y | 0) * 16, Math.max(1, w | 0) * 16, Math.max(1, h | 0) * 16, Math.max(1, bw | 0) * 16, rgba >>> 0];
const cfText = (x, y, fs, rgba, text) => ['t', (x | 0) * 16, (y | 0) * 16, (fs | 0) * 16, rgba >>> 0, String(text || '').replace(/[^\x20-\x7e]/g, '?').slice(0, 46)];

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
    this._pendingBoots = new Map(); this._workerIncSeq = 1;
    this.workerRpcTimeoutMs = isSafeInt(opts.workerRpcTimeoutMs) && opts.workerRpcTimeoutMs > 0 ? opts.workerRpcTimeoutMs : 4000;
    this.appWindows = new Map(); this.activeTracks = []; this.activeAudioSources = [];
    this.audioCtx = null; this.audioWorkletNode = null; this.audioWorkletVerified = false;
    this.chimeCount = 0; this.camLive = false; this.camFrames = 0; this.selectedFileIdx = 0;
    this.photoGranted = ''; this.decodedTiles = 0; this.dragState = null; this.overlayPress = null;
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
  destroy() { this.stopTickTimer(); this.teardownMediaAndWorkers(); }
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
    this.#authorityGen++;
    this.worklet.beginRetire();
    if (this.audioWorkletNode) {
      try { this.audioWorkletNode.port.postMessage({ type: 'stop' }); this.audioWorkletNode.disconnect(); } catch (_) {}
      this.audioWorkletNode = null;
    }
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
    this.dragState = null;
    this.overlayPress = null;
    this._overlayOpenSubId = 0;
    this._stopMediaAndAudio();
    this._pendingBoots.clear();
    for (const w of this.workers.values()) { try { w.terminate(); } catch (_) {} }
    this.workers.clear();
    this.workerMeta.clear();
    if (this.decoderPool.activeJobId !== 0) {
      this.decoderPool.abortJob(this.decoderPool.activeJobId);
      this.decoderPool.onRetiringSettled();
    }
  }

  async initBrowserExtras() {
    if (this.framedRo) this.opfs.setReadOnly(true);
    else await this.opfs.init();
    if (typeof fetch === 'function' && typeof window !== 'undefined') {
      try {
        const resp = await fetch('./manifest.json');
        if (resp.ok) this.manifest = await resp.json();
      } catch (_) {}
    }
  }

  // Boot a certified TC1 Worker module (pinned SHA-256 CID, exact schema, incarnation & timeout cleanup).
  async ensureCertifiedWorker(ep) {
    if (this.halted || this.framedRo || typeof Worker === 'undefined' || !this.manifest) return null;
    if (this.workers.has(ep) && this.workerMeta.get(ep)?.booted) return this.workerMeta.get(ep);
    if (this._pendingBoots.has(ep)) return this._pendingBoots.get(ep);
    const meta = APP_META[ep];
    const info = meta && this.manifest.workers && this.manifest.workers[meta.workerKey];
    if (!info) return null;
    const inc = this._workerIncSeq++;
    const p = (async () => {
      let w = null;
      try {
        const wasmBytes = await (await fetch(`./${info.file}`)).arrayBuffer();
        if (this.halted || this.framedRo) return null;
        w = new Worker('./desktop_worker.mjs', { type: 'module' });
        const bootRes = await workerRpc(
          w, { type: 'boot', wasmBytes, expectedCid: info.cid, maxPages: info.max_pages, dom: meta.dom, gen: 1, ep },
          [wasmBytes], (d) => d.type === 'boot_ok' || d.type === 'boot_err', this.workerRpcTimeoutMs,
        );
        if (bootRes.type !== 'boot_ok' || this.halted || this.framedRo) { try { w.terminate(); } catch (_) {} return null; }
        const reqId = this._workerReqSeq++;
        const stepRes = await workerRpc(
          w, { type: 'step', reqId, w: this.curW, h: this.curH }, null,
          (d) => d.reqId === reqId && (d.type === 'step_ok' || d.type === 'step_err'), this.workerRpcTimeoutMs,
        );
        if (stepRes.type !== 'step_ok' || this.halted || this.framedRo) { try { w.terminate(); } catch (_) {} return null; }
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
        if (res.type === 'tile_ok' && this.workers.get('ui-decode') === w && !this.halted && !this.framedRo) {
          this.decoderPool.completeJob(jobId);
          okCount++;
        } else {
          this.decoderPool.abortJob(jobId);
          this._retireWorker('ui-decode', w);
          this.decoderPool.onRetiringSettled();
          break;
        }
      } catch (_) {
        if (this.decoderPool.activeJobId === jobId) {
          this.decoderPool.abortJob(jobId);
          this._retireWorker('ui-decode', w);
          this.decoderPool.onRetiringSettled();
        }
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
      this.deferredRender = null;
      this.overlayPress = null;
      this._overlayOpenSubId = 0;
      const t = isSafeInt(nowMs) && nowMs >= 0 ? (this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs)) : this._nextHostNowMs();
      this.lastBoot = this.kernel.boot(7, { w, h, now_ms: t, framed_ro: this.framedRo });
      this.framedRo = Boolean(this.lastBoot.framed_ro);
      if (this.framedRo) this.opfs.setReadOnly(true);
      this.locked = this.lastBoot.lock_state !== 1;
      this.curW = this.lastBoot.fb_w || w;
      this.curH = this.lastBoot.fb_h || h;
      const cls = this.framedRo ? 'teardown' : 'lock';
      this.gate.installAuthority(this.lastBoot.authority_gen || 1, cls, this.lastBoot.required_indicators || []);
      this.renderCurrentFramebuffer(
        this.curW, this.curH, cls, this.lastBoot.submission_id || 1, this.lastBoot.authority_gen || 1,
        this.lastBoot.strip_verified === true && this.lastBoot.ok === true, this.lastBoot.indicators || [],
      );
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
        this.curH = r.fb_h;
        this.locked = r.lock_state !== 1;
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
      this.dragState = null;
      this.overlayPress = null;
      this._overlayOpenSubId = 0;
      this._stopMediaAndAudio();
      const r = this.kernel.execHostOp('ui_host_sak', [1, viewEpoch], this._nextHostNowMs());
      if (r.status === 'OK') {
        this.locked = true;
        this._notifyCamera(false);
        this.deferredRender = null;
        this._notifyStatus('Locked (SAK)');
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
      this.overlayPress = null; this.lastOverlayPresent = null;
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_open', mode, target_ref: targetRef, now_ms: this._nextHostNowMs() });
      if (r && r.ok) {
        this._overlayOpenSubId = mode === 'none' ? 0 : (r.overlay_open_sub_id || r.submission_id || 0);
        this._presentKernelFrame(r);
        this._notifyStatus(mode === 'none' ? 'Desktop ready' : `TCB Overlay: ${mode}`);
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
      else if (r.decision === 'revoked') { this._refreshAppFrame('sec-inspector'); this._refreshAppFrame('alien-pic'); this._notifyStatus(`Revoked grant #${r.revoked_ref}`); }
      else if (r.decision === 'sak_lock') return this.triggerSak(this.input.viewEpoch);
      else if (r.decision === 'stop_cam') { this._refreshAppFrame('alien-pic'); this._refreshAppFrame('sec-inspector'); this._notifyStatus('Camera stopped'); }
      else if (r.decision === 'open_inspector') this.launchApp('sec-inspector');
      return r;
    });
  }
  stopCamera() {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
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

  _buildFilesCompact(seq, w, h) {
    const items = this.opfs.list();
    const wm = this.workerMeta.get('alien-files');
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x1b6e35ff),
      cfText(16, 16, 12, 0xffffffff, `AlienFiles [${this.opfs.backend === 'opfs' ? 'OPFS' : 'RAM'}] ${wm ? `CID:${wm.cidShort}` : 'TC1-Wasm'}`),
    ];
    const cw = Math.floor((w - 28) / 2);
    const ch = Math.max(46, Math.floor((h - 94) / 2));
    for (let i = 0; i < Math.min(4, items.length); i++) {
      const tx = 10 + (i % 2) * (cw + 8);
      const ty = 48 + Math.floor(i / 2) * (ch + 8);
      const sel = i === this.selectedFileIdx;
      cmds.push(cfRect(tx, ty, cw, ch, 0x1c2432ff), cfRect(tx + 6, ty + 6, Math.max(20, cw - 12), Math.max(14, ch - 28), items[i].rgba),
        cfStroke(tx, ty, cw, ch, sel ? 2 : 1, sel ? 0x58a6ffff : 0x30363dff), cfText(tx + 6, ty + ch - 20, 12, 0xf0f6fcff, items[i].name));
    }
    cmds.push(cfRect(8, h - 30, w - 16, 22, 0x161d29ff), cfText(14, h - 27, 12, 0x7ee787ff, `dom=17 decode: ${this.decodedTiles}/4 | items:${items.length}`));
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x111722ff, mh: 0, c: cmds });
  }

  _buildPicCompact(seq, w, h) {
    const wm = this.workerMeta.get('alien-pic');
    const vh = Math.max(70, h - 98);
    const cmds = [
      cfRect(8, 8, w - 16, 32, 0x1f5ec4ff),
      cfText(16, 16, 12, 0xffffffff, `AlienPic ${wm ? `CID:${wm.cidShort}` : 'TC1-Wasm'}`),
      cfRect(10, 48, w - 20, vh, this.camLive ? 0x181c26ff : 0x162032ff),
      cfStroke(10, 48, w - 20, vh, 2, this.camLive ? 0xf85149ff : 0x388bfdff),
    ];
    if (this.camLive) {
      cmds.push(cfRect(18, 56, 98, 22, 0xb62324ff), cfText(24, 59, 12, 0xffffffff, 'LIVE CAM'),
        cfRect(18, 86, w - 36, Math.max(16, vh - 68), 0x263b52ff), cfRect(36, 96, Math.max(24, w - 72), Math.max(10, vh - 88), 0x3b6e8cff),
        cfText(24, 48 + vh - 22, 12, 0xffd7a8ff, `Shutter still #${this.camFrames} (CAM active)`));
    } else if (this.photoGranted) {
      const hh = Math.max(14, Math.floor((vh - 24) / 2));
      cmds.push(cfRect(18, 56, w - 36, hh, 0xe87e38ff), cfRect(18, 56 + hh, w - 36, hh, 0x28688aff), cfText(20, 48 + vh - 22, 12, 0xffffffff, `Granted: ${this.photoGranted}`));
    } else {
      cmds.push(cfText(20, 68, 12, 0x8b949eff, 'No photo or camera permit yet'), cfText(20, 92, 12, 0xa5d6ffff, 'Click Photo Picker or Camera below'));
    }
    const bw = Math.floor((w - 28) / 2);
    const by = h - 38;
    cmds.push(cfRect(10, by, bw, 28, 0x238636ff), cfText(18, by + 6, 12, 0xffffffff, 'Photo Picker'),
      cfRect(18 + bw, by, bw, 28, this.camLive ? 0xb62324ff : 0x8957e5ff), cfText(26 + bw, by + 6, 12, 0xffffffff, this.camLive ? 'Stop Cam' : 'Camera'));
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x101624ff, mh: 0, c: cmds });
  }

  _buildBrowserChromeCompact(seq, w, h) {
    const wm = this.workerMeta.get('alien-browser');
    return JSON.stringify({
      v: 1, seq, w, h, bg: 0x141722ff, mh: 0,
      c: [
        cfRect(8, 8, w - 16, 36, 0x5c369eff), cfRect(14, 14, w - 120, 24, 0x161b22ff),
        cfText(20, 18, 12, 0xf0f6fcff, 'https://alienos.local/home'),
        cfRect(w - 98, 14, 84, 24, 0x3b2466ff), cfText(w - 92, 18, 12, 0xffd33dff, 'SUB in=0'),
        cfText(14, h - 18, 12, 0x8b949eff, `Chrome ${wm ? wm.cidShort : 'dom=5'} | Tab-0 SUB dom=100`),
      ],
    });
  }

  _buildBrowserSubCompact(seq, w, h) {
    return JSON.stringify({
      v: 1, seq, w, h, bg: 0x121826ff, mh: 0,
      c: [
        cfRect(8, 22, w - 16, Math.max(24, h - 30), 0x1c2436ff), cfStroke(8, 22, w - 16, Math.max(24, h - 30), 1, 0x58a6ffff),
        cfText(16, 30, 12, 0x79c0ffff, 'AlienOS Sandbox Page'), cfText(16, 54, 12, 0xf0f6fcff, 'Commit-only SUB (c_in_mask=0)'),
        cfText(16, 78, 12, 0x7ee787ff, 'Untrusted dom=100 isolated'), cfText(16, 102, 12, 0xffd33dff, 'Gold TCB border & corner tag'),
      ],
    });
  }

  _buildInspectorCompact(seq, w, h, inspRows, grants) {
    const cmds = [
      cfRect(8, 8, w - 16, 30, 0x8f5b14ff),
      cfText(16, 15, 12, 0xffffffff, `Inspector RO | doms:${inspRows.length} grants:${grants.length}`),
    ];
    for (let i = 0; i < Math.min(4, inspRows.length); i++) {
      const row = inspRows[i];
      cmds.push(cfText(14, 46 + i * 20, 12, 0xd2dce8ff, `d${row.dom_id ?? i} ${row.name || 'dom'} hwm=${row.hwm_cls ?? 0} sink=${row.sinks_ceil ?? 0}`));
    }
    const gy = Math.max(130, h - 102);
    cmds.push(cfRect(10, gy, w - 20, 52, 0x1a2130ff), cfStroke(10, gy, w - 20, 52, 1, 0xd29922ff));
    if (grants.length > 0) {
      const g0 = grants[grants.length - 1];
      cmds.push(cfText(16, gy + 6, 12, 0xffd33dff, `Grant #${g0.ref_id}: ${g0.owner} (${g0.kind})`));
      if (grants.length > 1) cmds.push(cfText(16, gy + 26, 12, 0x8b949eff, `Grant #${grants[0].ref_id}: ${grants[0].owner} (${grants[0].kind})`));
    } else {
      cmds.push(cfText(16, gy + 16, 12, 0x7ee787ff, 'No active grants'));
    }
    cmds.push(cfRect(10, h - 38, w - 20, 28, grants.length > 0 ? 0xa42828ff : 0x30363dff),
      cfText(20, h - 32, 12, 0xffffffff, grants.length > 0 ? 'Revoke Selected Grant (TCB)' : 'All Grants Revoked'));
    return JSON.stringify({ v: 1, seq, w, h, bg: 0x13161eff, mh: 0, c: cmds });
  }

  _refreshAppFrame(ep) {
    const info = this.appWindows.get(ep);
    if (!info || this.locked || this.framedRo || this.halted) return;
    info.frameSeq = (info.frameSeq || 1) + 1;
    if (ep === 'sec-inspector') {
      const iRes = this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]);
      const rows = (iRes?.status === 'OK' && Array.isArray(iRes.result?.rows)) ? iRes.result.rows : [];
      const ws = this.getWindows();
      const compact = this._buildInspectorCompact(info.frameSeq, info.w, info.h, rows, Array.isArray(ws?.grants) ? ws.grants : []);
      this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.sid, seq: info.frameSeq, compact }));
      return;
    }
    const compact = ep === 'alien-files' ? this._buildFilesCompact(info.frameSeq, info.w, info.h)
      : (ep === 'alien-pic' ? this._buildPicCompact(info.frameSeq, info.w, info.h) : this._buildBrowserChromeCompact(info.frameSeq, info.w, info.h));
    const rc = this._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, info.cfgSeq, compact]);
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
        const compact = this._buildInspectorCompact(1, geom.w, geom.h, rows, Array.isArray(ws?.grants) ? ws.grants : []);
        const rc = this.kernel.execHostCtrl({ op: 'host_create_inspector_window', x: geom.x, y: geom.y, w: geom.w, h: geom.h, compact });
        if (rc && rc.ok) {
          this.appWindows.set(ep, { sid: rc.sid, surfaceHandle: 0, cfgSeq: 1, frameSeq: 1, w: geom.w, h: geom.h });
          this._presentKernelFrame(rc); this._notifyStatus(`Inspector: ${rows.length} rows`);
          this.ensureCertifiedWorker(ep).catch(() => {});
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
      const compact = ep === 'alien-pic' ? this._buildPicCompact(1, geom.w, geom.h)
        : (ep === 'alien-browser' ? this._buildBrowserChromeCompact(1, geom.w, geom.h) : this._buildFilesCompact(1, geom.w, geom.h));
      const r3 = this._appExec(ep, 'ui_commit', [sh, 1, cseq, compact]);
      if (r3.status !== 'OK') return r3;
      const matching = (this.getWindows()?.windows || []).filter((w) => w.dom === meta.dom && w.kind === 0);
      const sid = matching.length > 0 ? matching[matching.length - 1].sid : 0;
      this.appWindows.set(ep, { sid, surfaceHandle: sh, inputHandle: r1.result.input_handle || 0, cfgSeq: cseq, frameSeq: 1, w: geom.w, h: geom.h });
      if (sid > 0) {
        this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: geom.x, y: geom.y, no_compose: true });
        this.kernel.execHostCtrl({ op: 'host_wm_focus', sid, no_compose: true });
      }
      let subSid = 0;
      if (ep === 'alien-browser' && sid > 0) {
        const sw = geom.w - 20, shSub = Math.max(80, geom.h - 76);
        const rs = this.kernel.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: sid, rel_x: 10, rel_y: 50, w: sw, h: shSub, compact: this._buildBrowserSubCompact(1, sw, shSub), no_compose: true });
        if (rs && rs.ok) subSid = rs.sub_sid;
      }
      const rec = this.recomposeViewport(this.curW, this.curH);
      this._notifyStatus(`Launched ${meta.label}`);
      this.ensureCertifiedWorker(ep).then(async (wm) => {
        if (!wm || this.locked || this.halted) return;
        if (ep === 'alien-files') await this.decodeFilesTiles();
        this._refreshAppFrame(ep);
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
    if (rec.kind === 'PTR-RETIRE') { this.dragState = null; this.overlayPress = null; return; }
    if (rec.kind === 'PTR-UP') {
      this.dragState = null;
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
        if (w.dom === 6 && ry >= w.h - 42) {
          if (rx < Math.floor(w.w / 2)) this.openOverlay('consent_photo', 0);
          else if (this.camLive) this.stopCamera();
          else this.openOverlay('consent_cam', 0);
        } else if (w.dom === 11 && ry >= w.h - 42 && Array.isArray(ws.grants) && ws.grants.length > 0) {
          this.openOverlay('consent_revoke', ws.grants[ws.grants.length - 1].ref_id);
        } else if (w.dom === 3 && ry >= 48 && ry < w.h - 32) {
          this.selectedFileIdx = Math.min(3, (ry < 48 + Math.floor((w.h - 90) / 2) ? 0 : 2) + (rx < Math.floor(w.w / 2) ? 0 : 1));
          this._refreshAppFrame('alien-files');
        }
        return;
      }
    }
  }

  latchLateFramedRo(camInd = false, micInd = false) {
    this.framedRo = true;
    this.locked = true;
    this.deferredRender = null;
    this.opfs.setReadOnly(true);
    this.teardownMediaAndWorkers();
    return this._guardKernel(() => {
      const r = this.kernel.execHostCtrl({ op: 'host_framed_latch', cam_ind: camInd, mic_ind: micInd });
      if (r.ok) {
        this.curW = r.fb_w;
        this.curH = r.fb_h;
        this.gate.installAuthority(r.authority_gen, 'teardown', r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, 'teardown', r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
        this._notifyStatus('Read-Only (Framed)');
      }
      return r;
    });
  }

  haltTrap(reason = 'kernel trap') {
    this.halted = true;
    this.stopTickTimer();
    this.deferredRender = null;
    this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []);
    this.teardownMediaAndWorkers();
    this._notifyStatus('Halted');
    if (this.canvas && this.ctx) {
      this.ctx.fillStyle = '#1c1010';
      this.ctx.fillRect(0, 0, this.canvas.width || 512, this.canvas.height || 300);
      this.ctx.fillStyle = '#f85149';
      this.ctx.font = 'bold 16px monospace';
      this.ctx.fillText('AlienOS Halted (Emergency Takeover)', 16, 48);
      this.ctx.fillStyle = '#f0f6fc';
      this.ctx.font = '13px monospace';
      this.ctx.fillText(`Reason: ${String(reason).slice(0, 48)}`, 16, 76);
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
        getOpfsBackend: () => shim.opfs.backend,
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
        else shim.forwardInputEvent(rec);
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
        shim.dragState = null; shim.overlayPress = null;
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

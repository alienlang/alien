// examples/alien_os/desktop/web/desktop_host.mjs -- Audited T3-Wasm Host Shim (TCB).
// Zero innerHTML/outerHTML/insertAdjacentHTML; <= 1,500 LOC; form-factor agnostic (mobile portrait,
// mobile landscape, and desktop wide viewports); usable in real browsers AND headless Node v24.
// Implements Section 10.1 obligations:
//   1. Input: isTrusted filter BEFORE setPointerCapture, synchronous view_epoch, canvas-local
//      device-pixel pointer mapping, mouse pointercancel/lostpointercapture -> PTR-RETIRE,
//      explicit mouse buttons bitmap -> DOM button mapping, bounded 256-entry ring, SAK chords
//      (Ctrl+Alt+Shift+Escape / Ctrl+Alt+L / Ctrl+Alt+Delete) wired directly to ui_host_sak.
//   2. Presentation (EV-R): authority_gen + frame class + per-authority submission_id HWM + kernel
//      strip_verified + kernel required indicators checked at write-cut; exact 1:1 device-pixel
//      qualifyView() at write-cut and rAF report-cut; honest 2-step handoff via host_report_present;
//      W1 single-settlement with synchronous retirement of superseded activeDrawId.
//   3. Private ES #hostToken on WasmDesktopKernel; sticky framed_ro latch; authenticated re-boot.
//   4. DecoderPoolController (W6) & Worklet credit controller & media/Worker teardown.

import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from './desktop_worklet.mjs';

const TE = new TextEncoder();
const TD = new TextDecoder();
const MAX_EVENT_RING = 256;
const MOUSE_BIT_TO_DOM_BUTTON = [0, 2, 1, 3, 4];
const VALID_FRAME_CLASSES = new Set(['ordinary', 'lock', 'neutral', 'emergency', 'teardown']);

export function isSafeInt(v) {
  return typeof v === 'number' && Number.isSafeInteger(v);
}

// Compute sticky framed_ro check per Section 10.1 item 4 (fails closed if any check throws).
export function detectFramedRo(win) {
  if (!win) return false;
  try {
    if (win.self !== win.top) return true;
    if (win.opener !== null && win.opener !== undefined) return true;
    return false;
  } catch (_) {
    return true;
  }
}

// Strict 1:1 device-pixel view qualification (Sol M2/M10): exact 0-px DPR match and stage/viewport containment.
export function qualifyView(view) {
  if (!view || typeof view !== 'object') return false;
  const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
  const backingW = view.backingW !== undefined ? view.backingW : view.w;
  const backingH = view.backingH !== undefined ? view.backingH : view.h;
  const cssW = view.cssW !== undefined ? view.cssW : (backingW / dpr);
  const cssH = view.cssH !== undefined ? view.cssH : (backingH / dpr);
  const dprExact =
    Number.isFinite(backingW) && Number.isFinite(backingH) && backingW > 0 && backingH > 0 &&
    Number.isFinite(cssW) && Number.isFinite(cssH) && cssW > 0 && cssH > 0 &&
    Math.round(cssW * dpr) === backingW &&
    Math.round(cssH * dpr) === backingH;
  const stageOk = view.inStage !== false;
  return Boolean(view.visible && view.top && !view.opener && view.inViewport && stageOk && view.identityTransform && dprExact);
}

// Wrapper around the compiled alien_os_desktop.wasm stateful kernel (os_k_boot, os_k_exec, os_k_read).
// Holds the boot-issued host capability token in a true ES private field (#hostToken).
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
    if (WebAssembly.Module.imports(mod).length !== 0) {
      throw new Error('ERR_CORRUPT: desktop kernel wasm must have zero imports');
    }
    const inst = await WebAssembly.instantiate(mod, {});
    return new WasmDesktopKernel(inst);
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
      if (r < -cap) {
        cap = -r;
        continue;
      }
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
    if (this.#hostToken && opts.omitHostToken !== true) {
      manifestObj.host_token = this.#hostToken;
    }
    const man = TE.encode(JSON.stringify(manifestObj));
    const flags = opts.framed_ro ? 1n : 0n;
    const mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), flags, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') {
        this.#hostToken = parsed.host_token;
        this.#nextHostReqId = 1;
        delete parsed.host_token;
      }
      if (parsed && parsed.ok && isSafeInt(manifestObj.now_ms)) {
        this._lastNowMs = Math.max(this._lastNowMs, manifestObj.now_ms);
      }
      return parsed;
    } finally {
      this.e.alien_wasm_free(mp);
    }
  }

  // Raw os_k_exec returning the numeric response handle id (without reading yet, for deferred os_k_read tests).
  execRawHandle(envelope) {
    const raw = TE.encode(JSON.stringify(envelope));
    const rp = this._allocBytes(raw);
    try {
      return Number(this.e.os_k_exec(rp, BigInt(raw.length)));
    } finally {
      this.e.alien_wasm_free(rp);
    }
  }

  // Read a previously committed JSON response handle via os_k_read.
  readHandleJson(handleId) {
    const out = this._readBytes((p, c) => this.e.os_k_read(BigInt(handleId), p, BigInt(c)));
    return JSON.parse(TD.decode(out));
  }

  execJson(envelope) {
    const rid = this.execRawHandle(envelope);
    if (rid <= 0) return { ok: false, code: `ERR_WIRE_${rid}` };
    return this.readHandleJson(rid);
  }

  // Authenticated host_ctrl call using private #hostToken.
  execHostCtrl(hostCtrl, nowMs) {
    const ctrl = nowMs !== undefined ? { ...hostCtrl, now_ms: nowMs } : hostCtrl;
    const r = this.execJson({ ep: 'host', host_token: this.#hostToken, host_ctrl: ctrl });
    if (r && r.ok) {
      if (isSafeInt(r.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, r.now_ms);
      else if (isSafeInt(ctrl.now_ms)) this._lastNowMs = Math.max(this._lastNowMs, ctrl.now_ms);
    }
    return r;
  }

  // Authenticated ui_host_* service envelope using private #hostToken.
  execHostOp(op, args = [], nowMs, reqId) {
    const rid = isSafeInt(reqId) && reqId > 0 ? reqId : this.#nextHostReqId++;
    const env = {
      ep: 'host',
      inc: 1,
      dom: 'host',
      gen: 1,
      req_id: rid,
      host_token: this.#hostToken,
      body: JSON.stringify({ op, args }),
    };
    if (isSafeInt(nowMs)) {
      env.now_ms = nowMs;
      env.wall_ms = nowMs;
    }
    const r = this.execJson(env);
    if (r && r.status === 'OK' && isSafeInt(nowMs)) {
      this._lastNowMs = Math.max(this._lastNowMs, nowMs);
    }
    return r;
  }

  readFramebufferRgba(w, h) {
    if (!isSafeInt(w) || !isSafeInt(h) || w <= 0 || h <= 0) {
      throw new Error('ERR_ARG: invalid framebuffer dimensions');
    }
    const total = w * h * 4;
    const out = new Uint8Array(total);
    const chunk = 65536;
    for (let off = 0; off < total; off += chunk) {
      const len = Math.min(chunk, total - off);
      const rid = this.execRawHandle({ ep: 'host', host_token: this.#hostToken, host_ctrl: { op: 'host_fb_slice', offset: off, len } });
      if (rid <= 0) throw new Error(`ERR_STATE: host_fb_slice failed (${rid})`);
      const slice = this._readBytes((p, c) => this.e.os_k_read(BigInt(rid), p, BigInt(c)));
      if (slice.length !== len) {
        throw new Error(`ERR_STATE: truncated framebuffer slice (expected ${len}, got ${slice.length})`);
      }
      out.set(slice, off);
    }
    return out;
  }
}

// Authority-checked presentation & W1 single-settlement gate (Sol M1):
// Keeps unsettled activeDrawId when it still satisfies the new (authGen, frameClass, requiredIndicators);
// otherwise synchronously retires/cancels it BEFORE clearing activeDrawId so there is NEVER >1 unreported
// write or >1 qualifying report.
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
    return (
      rec.authGen === authGen &&
      rec.frameClass === frameClass &&
      [...reqSet].every((ind) => rec.indicators.includes(ind))
    );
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
        if (rec.drawId === this.activeDrawId) {
          // Synchronously retire/cancel the superseded active draw BEFORE releasing activeDrawId (Sol M1).
          this.settleDraw(rec.drawId, 'cancelled', null);
        }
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
    const subOk = isSafeInt(frame.submissionId) && frame.submissionId > 0;
    const missingInd = !indsOk || [...this.requiredIndicators].some((ind) => !inds.includes(ind));
    const slotBusy = this.activeDrawId !== 0 && this.pendingDraws.has(this.activeDrawId) && !this.pendingDraws.get(this.activeDrawId).settled;
    const allowed =
      frame.authorityGen === this.authorityGen &&
      frame.frameClass === this.permittedClass &&
      subOk &&
      frame.submissionId > hwm &&
      frame.stripVerified === true &&
      !missingInd &&
      !slotBusy;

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
    if (!rec || rec.settled) {
      return { settledNow: false, qualified: false };
    }
    rec.settled = true;
    if (this.activeDrawId === drawId) this.activeDrawId = 0;
    this.settledCount.set(drawId, (this.settledCount.get(drawId) || 0) + 1);
    while (this.settledCount.size > 64) {
      const oldestSettled = this.settledCount.keys().next().value;
      if (oldestSettled === drawId) break;
      this.settledCount.delete(oldestSettled);
    }
    const qualifiedView =
      rec.viewSnap !== null && typeof rec.viewSnap === 'object' && rec.viewSnap.qualified === true &&
      currentViewSnap !== null && typeof currentViewSnap === 'object' && currentViewSnap.qualified === true &&
      JSON.stringify(rec.viewSnap) === JSON.stringify(currentViewSnap);
    const qualified = kind === 'report' && rec.written && !rec.retiredByTakeover && qualifiedView;
    if (this.pendingDraws.size > 32) {
      let excess = this.pendingDraws.size - 32;
      for (const [k, v] of this.pendingDraws) {
        if (excess <= 0) break;
        if (v.settled && k !== this.activeDrawId) {
          this.pendingDraws.delete(k);
          excess--;
        }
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

  canAdmit() {
    return this.activeJobId === 0 && this.retiringSlots < this.maxRetiring;
  }

  startJob(jobId) {
    if (!this.canAdmit()) return false;
    this.activeJobId = jobId;
    return true;
  }

  completeJob(jobId) {
    if (this.activeJobId !== jobId) return false;
    this.activeJobId = 0;
    this.completedCount++;
    return true;
  }

  abortJob(jobId) {
    if (this.activeJobId !== jobId) return false;
    this.activeJobId = 0;
    this.retiringSlots++;
    this.abortedCount++;
    return true;
  }

  onRetiringSettled() {
    if (this.retiringSlots <= 0) return false;
    this.retiringSlots--;
    return true;
  }
}

// Section 10.1 item 1 input normalizer with canvas-local device-pixel mapping, isTrusted filter,
// mouse pointercancel/lostpointercapture -> PTR-RETIRE, SAK chords, and bounded 256-entry ring.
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
    if (this.events.length > MAX_EVENT_RING) {
      this.events.splice(0, this.events.length - MAX_EVENT_RING);
    }
  }

  measureView(view) {
    const bw = view.backingW !== undefined ? view.backingW : view.w;
    const bh = view.backingH !== undefined ? view.backingH : view.h;
    const stg = view.inStage !== false ? 1 : 0;
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${bw}x${bh}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.inViewport ? 1 : 0}|${stg}|${view.identityTransform ? 1 : 0}`;
    if (this.lastViewSig && sig !== this.lastViewSig) {
      this.viewEpoch++;
    }
    this.lastViewSig = sig;
    return { viewEpoch: this.viewEpoch, sig, qualified: qualifyView(view) };
  }

  onPointerEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) {
      this.droppedUntrusted++;
      return [];
    }
    const vm = this.measureView(view);
    const out = [];
    const t = typeof ev.timeStamp === 'number' ? ev.timeStamp : 0;
    const ptype = ev.pointerType || 'mouse';
    const pid = isSafeInt(ev.pointerId) ? ev.pointerId : 1;
    const dpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 1;
    const ox = typeof view.ox === 'number' && Number.isFinite(view.ox) ? view.ox : 0;
    const oy = typeof view.oy === 'number' && Number.isFinite(view.oy) ? view.oy : 0;
    const localX = Math.floor(((ev.clientX || 0) - ox) * dpr);
    const localY = Math.floor(((ev.clientY || 0) - oy) * dpr);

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
        const mask = 1 << bit;
        if ((diff & mask) !== 0) {
          out.push({
            kind: (cur & mask) !== 0 ? 'PTR-DOWN' : 'PTR-UP',
            pointerType: ptype,
            pointerId: pid,
            button: MOUSE_BIT_TO_DOM_BUTTON[bit],
            x: localX,
            y: localY,
            viewEpoch: vm.viewEpoch,
            t,
          });
        }
      }
      this.lastButtons = cur;
      if (diff === 0 && ev.type === 'pointermove') {
        out.push({
          kind: 'PTR-MOVE',
          pointerType: ptype,
          pointerId: pid,
          x: localX,
          y: localY,
          viewEpoch: vm.viewEpoch,
          t,
        });
      }
    } else {
      const kind = ev.type === 'pointerdown' ? 'PTR-DOWN' : ev.type === 'pointerup' ? 'PTR-UP' : 'PTR-MOVE';
      if (kind === 'PTR-DOWN') this.activeContacts.add(pid);
      if (kind === 'PTR-UP') this.activeContacts.delete(pid);
      out.push({
        kind,
        pointerType: ptype,
        pointerId: pid,
        button: ev.button || 0,
        x: localX,
        y: localY,
        viewEpoch: vm.viewEpoch,
        t,
      });
    }
    for (const r of out) this._pushEvent(r);
    return out;
  }

  onKeyEvent(ev, view, allowTestInject = false) {
    if (!allowTestInject && ev.isTrusted !== true) {
      this.droppedUntrusted++;
      return null;
    }
    const vm = this.measureView(view);
    const ime = ev.isComposing || this.composing || ev.keyCode === 229 ? 'ime_owned' : 'ordinary';
    const sakChord = Boolean(
      ev.ctrlKey && ev.altKey && (
        ev.code === 'KeyL' ||
        ev.key === 'Delete' ||
        (ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape'))
      ),
    );
    const isSak = ev.type === 'keydown' && !ev.repeat && sakChord;
    if (isSak && typeof ev.preventDefault === 'function') ev.preventDefault();
    if (ev.type === 'keydown') this.heldKeys.add(ev.code || ev.key);
    if (ev.type === 'keyup') this.heldKeys.delete(ev.code || ev.key);
    const rec = {
      kind: isSak ? 'SAK' : (ev.type === 'keydown' ? 'KEY-DOWN' : 'KEY-UP'),
      code: ev.code || '',
      key: ev.key || '',
      repeat: Boolean(ev.repeat),
      ime,
      viewEpoch: vm.viewEpoch,
      t: typeof ev.timeStamp === 'number' ? ev.timeStamp : 0,
    };
    this._pushEvent(rec);
    return rec;
  }

  onBlur(view) {
    const vm = this.measureView(view);
    this.heldKeys.clear();
    this.activeContacts.clear();
    this.lastButtons = 0;
    this.composing = false;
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

// Complete T3-Wasm Host Shim controller binding WasmDesktopKernel + PresentationGate + InputNormalizer +
// DecoderPoolController + Worklet credits + trap halt + live DOM-to-kernel wiring.
export class DesktopHostShim {
  constructor(kernel, opts = {}) {
    this.kernel = kernel;
    this.framedRo = Boolean(opts.framedRo);
    this.locked = true;
    this.curW = 512;
    this.curH = 300;
    this.gate = new PresentationGate();
    this.input = new InputNormalizer();
    this.decoderPool = new DecoderPoolController(2);
    this.worklet = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);
    this.workers = new Map();
    this.activeTracks = [];
    this.activeAudioSources = [];
    this.halted = false;
    this.deferredRender = null;
    this.mediaRecentlyActive = false;
    this.lastBoot = null;
    this.lastHandoff = null;
    this._lastHostNowMs = 0;
    this._tickTimer = null;
    this.appReqIds = { 'alien-files': 1, 'alien-browser': 1, 'alien-pic': 1, 'sec-inspector': 1 };
    this.onStatusChange = typeof opts.onStatusChange === 'function' ? opts.onStatusChange : null;
    this.canvas = opts.canvas || null;
    this.ctx = this.canvas ? this.canvas.getContext('2d') : null;
    this.measureViewFn = typeof opts.measureView === 'function'
      ? opts.measureView
      : () => {
        const v = { visible: true, w: this.curW, h: this.curH, backingW: this.curW, backingH: this.curH, cssW: this.curW, cssH: this.curH, dpr: 1, ox: 0, oy: 0, top: !this.framedRo, opener: false, inViewport: true, inStage: true, identityTransform: true };
        return { ...v, qualified: qualifyView(v) };
      };
  }

  _nextHostNowMs(minMs) {
    const wall = (typeof performance !== 'undefined' && typeof performance.now === 'function')
      ? Math.floor(performance.now()) + 1000
      : (this._lastHostNowMs + 1);
    const kNow = this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0;
    const prev = Math.max(this._lastHostNowMs, kNow);
    const floor = isSafeInt(minMs) && minMs >= 0 ? minMs : wall;
    const next = Math.max(floor, prev + 1);
    this._lastHostNowMs = next;
    return next;
  }

  tickHost() {
    if (this.halted) return { ok: false, code: 'ERR_STATE' };
    const now = this._nextHostNowMs();
    return this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_tick', now_ms: now, wall_ms: now }));
  }

  startTickTimer(intervalMs = 1000) {
    if (this._tickTimer !== null) return;
    const ms = Math.max(10, isSafeInt(intervalMs) ? intervalMs : 1000);
    this._tickTimer = setInterval(() => {
      if (this.halted) {
        this.stopTickTimer();
        return;
      }
      this.tickHost();
    }, ms);
    if (this._tickTimer && typeof this._tickTimer.unref === 'function') {
      this._tickTimer.unref();
    }
  }

  stopTickTimer() {
    if (this._tickTimer !== null) {
      clearInterval(this._tickTimer);
      this._tickTimer = null;
    }
  }

  destroy() {
    this.stopTickTimer();
    this.teardownMediaAndWorkers();
  }

  _guardKernel(fn) {
    try {
      return fn();
    } catch (err) {
      this.haltTrap(err && err.message ? err.message : String(err));
      return { ok: false, code: 'ERR_TRAP', detail: String(err && err.message ? err.message : err) };
    }
  }

  _syncCanvasExactDpr(w, h) {
    if (!this.canvas) return;
    const dpr = (typeof window !== 'undefined' && window.devicePixelRatio > 0) ? window.devicePixelRatio : 1;
    if (this.canvas.width !== w || this.canvas.height !== h) {
      this.canvas.width = w;
      this.canvas.height = h;
    }
    if (this.canvas.style) {
      this.canvas.style.width = `${w / dpr}px`;
      this.canvas.style.height = `${h / dpr}px`;
    }
  }

  _notifyStatus(text) {
    if (this.onStatusChange) {
      try { this.onStatusChange(text); } catch (_) {}
    }
  }

  teardownMediaAndWorkers() {
    this.worklet.beginRetire();
    for (const t of this.activeTracks) { try { t.stop(); } catch (_) {} }
    this.activeTracks = [];
    for (const s of this.activeAudioSources) { try { s.stop(); s.disconnect(); } catch (_) {} }
    this.activeAudioSources = [];
    for (const w of this.workers.values()) { try { w.terminate(); } catch (_) {} }
    this.workers.clear();
  }

  bootDesktop(w, h, nowMs) {
    return this._guardKernel(() => {
      this.deferredRender = null;
      const t = isSafeInt(nowMs) && nowMs >= 0
        ? (this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs))
        : this._nextHostNowMs();
      this.lastBoot = this.kernel.boot(7, { w, h, now_ms: t, framed_ro: this.framedRo });
      this.framedRo = Boolean(this.lastBoot.framed_ro);
      this.locked = this.lastBoot.lock_state !== 1;
      this.curW = this.lastBoot.fb_w || w;
      this.curH = this.lastBoot.fb_h || h;
      const cls = this.framedRo ? 'teardown' : 'lock';
      this.gate.installAuthority(this.lastBoot.authority_gen || 1, cls, this.lastBoot.required_indicators || []);
      this.renderCurrentFramebuffer(
        this.curW, this.curH, cls,
        this.lastBoot.submission_id || 1, this.lastBoot.authority_gen || 1,
        this.lastBoot.strip_verified === true && this.lastBoot.ok === true,
        this.lastBoot.indicators || [],
      );
      this._notifyStatus(this.framedRo ? 'Read-Only (Framed)' : 'Locked');
      return this.lastBoot;
    });
  }

  _finishSettledDraw(wr, frameClass, submissionId, authorityGen, snap1) {
    const sr = this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1);
    if (sr.settledNow && (frameClass === 'lock' || frameClass === 'neutral')) {
      const rep = this.kernel.execHostCtrl({
        op: 'host_report_present',
        sub_id: submissionId,
        auth_gen: authorityGen,
        frame_class: frameClass,
        verified: sr.qualified === true,
        now_ms: this._lastHostNowMs,
      });
      this.lastHandoff = rep;
      if (rep && rep.ok) {
        this.locked = rep.lock_state !== 1;
        if (frameClass === 'neutral' && rep.latched === true && rep.lock_state === 1) {
          this.gate.installAuthority(authorityGen, 'ordinary', [...this.gate.requiredIndicators]);
          this._notifyStatus('Unlocked');
        } else if (frameClass === 'lock' && rep.latched === true && rep.lock_state === 2) {
          this._notifyStatus('Locked');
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
    const cw = Math.max(512, Math.min(1920, Math.floor(w)));
    const ch = Math.max(200, Math.min(1200, Math.floor(h)));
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
      requestAnimationFrame(() => {
        this._guardKernel(() => {
          const snap1 = this.measureViewFn();
          this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, snap1);
        });
      });
    } else {
      const snap1 = this.measureViewFn();
      this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, snap1);
    }
    return { ...wr, w: cw, h: ch, rgbaLen: rgba.length };
  }

  // Honest 2-step unlock handoff (Sol H5): kernel enters UNLOCKING-DISPLAY(4) and composes neutral frame;
  // only after PresentationGate settles a qualified neutral draw does host_report_present latch UNLOCKED(1).
  unlockWithFixture(passphrase, nowMs) {
    if (this.framedRo || this.halted) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const t = isSafeInt(nowMs) && nowMs >= 0
        ? (this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs))
        : this._nextHostNowMs();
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
      const r = this.kernel.execHostCtrl({
        op: 'host_recompose', w, h,
        cam_ind: Boolean(opts.camInd), mic_ind: Boolean(opts.micInd),
        title: opts.title || '', body: opts.body || '',
        lock_handoff: Boolean(opts.lockHandoff),
      });
      if (r.ok) {
        this.curW = r.fb_w;
        this.curH = r.fb_h;
        this.locked = r.lock_state !== 1;
        const isPendingHo = r.pending_handoff === 'lock' || r.pending_handoff === 'neutral';
        if (isPendingHo) {
          this.deferredRender = null;
          if (this.gate.activeDrawId !== 0) {
            this.gate.settleDraw(this.gate.activeDrawId, 'cancelled', null);
          }
        }
        const cls = r.qstate !== 0 ? 'emergency'
          : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary')));
        this.gate.installAuthority(r.authority_gen, cls, r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, cls, r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
      }
      return r;
    });
  }

  // Forward a normalized trusted DOM input event into the kernel via authenticated ui_host_input.
  forwardInputEvent(rec) {
    if (this.halted || this.framedRo || !rec) return { ok: false, code: 'ERR_STATE' };
    const now = this._nextHostNowMs();
    return this._guardKernel(() => this.kernel.execHostOp('ui_host_input', [
      rec.kind, rec.x ?? 0, rec.y ?? 0, rec.button ?? 0, rec.viewEpoch || 1, rec.code || '',
    ], now));
  }

  // Trigger SAK lock via authenticated ui_host_sak, then recompose & present lock overlay.
  triggerSak(viewEpoch = 1) {
    if (this.halted || this.framedRo) return { ok: false, code: 'ERR_STATE' };
    const now = this._nextHostNowMs();
    return this._guardKernel(() => {
      const r = this.kernel.execHostOp('ui_host_sak', [1, viewEpoch], now);
      if (r.status === 'OK') {
        this.locked = true;
        this.deferredRender = null;
        this._notifyStatus('Locked (SAK)');
        this.recomposeViewport(this.curW, this.curH, { lockHandoff: true });
      }
      return r;
    });
  }

  // Forward document visibilitychange into the kernel via authenticated ui_host_visibility.
  handleVisibilityChange(visible) {
    if (this.halted) return { ok: false, code: 'ERR_STATE' };
    const now = this._nextHostNowMs();
    return this._guardKernel(() => this.kernel.execHostOp('ui_host_visibility', [Boolean(visible)], now));
  }

  // Drive a real app launch through os_k_exec (create surface -> ack configure -> commit compact frame -> recompose).
  launchApp(appName) {
    if (this.halted || this.framedRo || this.locked) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      if (appName === 'sec-inspector') {
        const rid = this.appReqIds['sec-inspector']++;
        const r = this.kernel.execJson({
          ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: rid,
          body: JSON.stringify({ op: 'ui_inspect', args: [1, 1, 0] }),
        });
        if (r.status === 'OK') this._notifyStatus(`Inspector: ${r.result.rows.length} rows`);
        return r;
      }
      const ep = appName === 'alien-pic' ? 'alien-pic' : (appName === 'alien-browser' ? 'alien-browser' : 'alien-files');
      const winW = Math.min(390, Math.max(320, this.curW - 40));
      const winH = Math.min(220, Math.max(140, this.curH - 72));
      const label = ep === 'alien-pic' ? 'AlienPic Gallery' : (ep === 'alien-browser' ? 'AlienBrowser Sandbox' : 'AlienFiles user_photos');
      const accent = ep === 'alien-pic' ? 0x1f6febff : (ep === 'alien-browser' ? 0x8957e5ff : 0x238636ff);
      const r1 = this.kernel.execJson({
        ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++,
        body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, winW, winH, 0] }),
      });
      if (r1.status !== 'OK') return r1;
      const sh = r1.result.surface_handle;
      const cseq = r1.result.configure_seq;
      const r2 = this.kernel.execJson({
        ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++,
        body: JSON.stringify({ op: 'ui_configure_ack', args: [sh, cseq] }),
      });
      if (r2.status !== 'OK') return r2;
      const compact = JSON.stringify({
        v: 1, seq: 1, w: winW, h: winH, bg: 0x161b22ff, mh: 0,
        c: [
          ['r', 12 * 16, 12 * 16, (winW - 24) * 16, 36 * 16, accent],
          ['r', 12 * 16, 56 * 16, (winW - 24) * 16, (winH - 68) * 16, 0x21262dff],
          ['t', 20 * 16, 22 * 16, 12 * 16, 0xffffffff, label],
        ],
      });
      const r3 = this.kernel.execJson({
        ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++,
        body: JSON.stringify({ op: 'ui_commit', args: [sh, 1, 1, compact] }),
      });
      if (r3.status !== 'OK') return r3;
      const rec = this.recomposeViewport(this.curW, this.curH);
      this._notifyStatus(`Launched ${label}`);
      return { ok: true, status: 'OK', surface_handle: sh, fb_sha256: rec.fb_sha256 };
    });
  }

  latchLateFramedRo(camInd = false, micInd = false) {
    this.framedRo = true;
    this.locked = true;
    this.deferredRender = null;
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
    this.deferredRender = null;
    this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []);
    this.teardownMediaAndWorkers();
    this._notifyStatus('Halted');
    if (this.canvas && this.ctx) {
      const cw = this.canvas.width || 512;
      const ch = this.canvas.height || 300;
      this.ctx.fillStyle = '#1c1010';
      this.ctx.fillRect(0, 0, cw, ch);
      this.ctx.fillStyle = '#f85149';
      this.ctx.font = 'bold 16px monospace';
      this.ctx.fillText('AlienOS Halted (Emergency Takeover)', 16, 48);
      this.ctx.fillStyle = '#f0f6fc';
      this.ctx.font = '13px monospace';
      this.ctx.fillText(`Reason: ${String(reason).slice(0, 48)}`, 16, 76);
      if (this.mediaRecentlyActive) {
        this.ctx.fillText('Notice: camera or microphone was recently active.', 16, 104);
      }
    }
    return { halted: true, mediaRecentlyActive: this.mediaRecentlyActive };
  }
}

// Auto-boot when loaded directly in a browser page (not when imported by Node tests).
if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  window.addEventListener('DOMContentLoaded', async () => {
    const canvas = document.getElementById('desktop-canvas');
    const stage = document.getElementById('canvas-stage');
    const imeProxy = document.getElementById('ime-proxy');
    const statusEl = document.getElementById('shell-status');
    const passInput = document.getElementById('unlock-passphrase');
    const btnUnlock = document.getElementById('btn-unlock');
    const btnFiles = document.getElementById('btn-launch-files');
    const btnPic = document.getElementById('btn-launch-pic');
    const btnInspector = document.getElementById('btn-launch-inspector');
    const btnBrowser = document.getElementById('btn-launch-browser');
    const btnSak = document.getElementById('btn-lock-sak');
    if (!canvas) return;

    const framedRo = detectFramedRo(window);
    const computeStageDims = () => {
      const dpr = window.devicePixelRatio > 0 ? window.devicePixelRatio : 1;
      const srect = stage ? stage.getBoundingClientRect() : { width: window.innerWidth, height: window.innerHeight };
      const cw = Math.max(512, Math.min(1920, Math.floor((srect.width || window.innerWidth) * dpr)));
      const ch = Math.max(200, Math.min(1200, Math.floor((srect.height || window.innerHeight) * dpr)));
      return { cw, ch, dpr };
    };
    const measureLiveView = () => {
      const liveFramed = detectFramedRo(window);
      const rect = canvas.getBoundingClientRect();
      const srect = stage ? stage.getBoundingClientRect() : null;
      const dpr = window.devicePixelRatio > 0 ? window.devicePixelRatio : 1;
      const vv = window.visualViewport;
      const scaleOk = !vv || Math.abs((vv.scale || 1) - 1) < 0.001;
      const vpW = vv ? vv.width : window.innerWidth;
      const vpH = vv ? vv.height : window.innerHeight;
      const inVp = rect.width > 0 && rect.height > 0 && rect.left >= -0.5 && rect.top >= -0.5 &&
                   rect.right <= vpW + 0.5 && rect.bottom <= vpH + 0.5 && scaleOk;
      const inStage = !srect || (
        rect.left >= srect.left - 0.5 && rect.top >= srect.top - 0.5 &&
        rect.right <= srect.right + 0.5 && rect.bottom <= srect.bottom + 0.5
      );
      const tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
      const idTf = !tf || tf === 'none' || tf === 'matrix(1, 0, 0, 1, 0, 0)';
      const visible = document.visibilityState === 'visible';
      const v = {
        visible,
        w: canvas.width || Math.round(rect.width * dpr),
        h: canvas.height || Math.round(rect.height * dpr),
        backingW: canvas.width,
        backingH: canvas.height,
        cssW: rect.width,
        cssH: rect.height,
        dpr,
        ox: rect.left || 0,
        oy: rect.top || 0,
        top: !liveFramed,
        opener: Boolean(window.opener),
        inViewport: inVp,
        inStage,
        identityTransform: idTf,
      };
      return { ...v, qualified: qualifyView(v) };
    };

    try {
      const resp = await fetch('./alien_os_desktop.wasm');
      const bytes = new Uint8Array(await resp.arrayBuffer());
      const kernel = await WasmDesktopKernel.fromBytes(bytes);
      const shim = new DesktopHostShim(kernel, {
        framedRo,
        canvas,
        measureView: measureLiveView,
        onStatusChange: (txt) => { if (statusEl) statusEl.textContent = txt; },
      });
      const d0 = computeStageDims();
      const boot = shim.bootDesktop(d0.cw, d0.ch);
      shim.startTickTimer(1000);
      shim.input.measureView(measureLiveView());

      const isTestHarness = new URLSearchParams(window.location.search).get('test_harness') === '1';
      const handle = {
        getBoot: () => boot,
        getFramedRo: () => shim.framedRo,
        getLocked: () => shim.locked,
        getFrameClass: () => shim.gate.permittedClass,
        getViewEpoch: () => shim.input.viewEpoch,
        getViewQualified: () => measureLiveView().qualified,
        getDroppedUntrusted: () => shim.input.droppedUntrusted,
        getInputEvents: () => shim.input.events.slice(),
        getStatus: () => kernel.execHostCtrl({ op: 'host_status' }),
      };
      if (isTestHarness) {
        handle.unlockFixture = (pass) => shim.unlockWithFixture(pass);
        handle.recompose = (w, h, opts) => shim.recomposeViewport(w, h, opts);
        handle.haltTrap = (reason) => shim.haltTrap(reason);
      }
      window.__ALIEN_DESKTOP_HOST__ = Object.freeze(handle);

      const guardTrustedClick = (fn) => (ev) => {
        if (ev.isTrusted !== true) {
          shim.input.droppedUntrusted++;
          return;
        }
        fn(ev);
      };
      if (btnUnlock && passInput) {
        btnUnlock.addEventListener('click', guardTrustedClick(() => {
          const pass = passInput.value;
          passInput.value = '';
          const r = shim.unlockWithFixture(pass);
          if (!r || !r.ok) {
            if (statusEl) statusEl.textContent = `Unlock failed (${r ? r.code : 'ERR'})`;
          }
        }));
      }
      if (btnFiles) btnFiles.addEventListener('click', guardTrustedClick(() => shim.launchApp('alien-files')));
      if (btnPic) btnPic.addEventListener('click', guardTrustedClick(() => shim.launchApp('alien-pic')));
      if (btnInspector) btnInspector.addEventListener('click', guardTrustedClick(() => shim.launchApp('sec-inspector')));
      if (btnBrowser) btnBrowser.addEventListener('click', guardTrustedClick(() => shim.launchApp('alien-browser')));
      if (btnSak) btnSak.addEventListener('click', guardTrustedClick(() => shim.triggerSak(shim.input.viewEpoch)));

      const onPtr = (ev) => {
        if (ev.isTrusted !== true) {
          shim.input.droppedUntrusted++;
          return;
        }
        if (ev.type === 'pointerdown' && typeof canvas.setPointerCapture === 'function') {
          try { canvas.setPointerCapture(ev.pointerId); } catch (_) {}
        }
        const recs = shim.input.onPointerEvent(ev, measureLiveView(), false);
        for (const rec of recs) shim.forwardInputEvent(rec);
      };
      for (const t of ['pointerdown', 'pointerup', 'pointermove', 'pointercancel', 'lostpointercapture']) {
        canvas.addEventListener(t, onPtr);
      }
      const onKey = (ev) => {
        const rec = shim.input.onKeyEvent(ev, measureLiveView(), false);
        if (!rec) return;
        if (rec.kind === 'SAK') {
          shim.triggerSak(rec.viewEpoch);
        } else {
          shim.forwardInputEvent(rec);
        }
      };
      canvas.addEventListener('keydown', onKey);
      canvas.addEventListener('keyup', onKey);
      window.addEventListener('keydown', (ev) => {
        if (ev.target === canvas) return;
        if (ev.isTrusted === true && ev.ctrlKey && ev.altKey && ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape')) {
          const rec = shim.input.onKeyEvent(ev, measureLiveView(), false);
          if (rec && rec.kind === 'SAK') shim.triggerSak(rec.viewEpoch);
        }
      });
      if (imeProxy) {
        imeProxy.addEventListener('compositionstart', () => { shim.input.composing = true; });
        imeProxy.addEventListener('compositionend', () => { shim.input.composing = false; });
      }
      window.addEventListener('blur', () => {
        if (imeProxy) {
          imeProxy.value = '';
          try { imeProxy.blur(); } catch (_) {}
        }
        shim.input.onBlur(measureLiveView());
      });
      window.addEventListener('focus', () => shim.input.onFocusRegain(measureLiveView(), 0));
      window.addEventListener('resize', () => {
        const d = computeStageDims();
        const v0 = measureLiveView();
        if (!v0.top && !shim.framedRo) {
          shim.latchLateFramedRo();
          return;
        }
        shim.recomposeViewport(d.cw, d.ch);
        shim.input.measureView(measureLiveView());
      });
      document.addEventListener('visibilitychange', () => {
        const v = measureLiveView();
        shim.input.measureView(v);
        shim.handleVisibilityChange(v.visible);
      });
      window.addEventListener('pagehide', () => shim.destroy());
      window.addEventListener('beforeunload', () => shim.destroy());
    } catch (err) {
      const ctx = canvas.getContext('2d');
      if (ctx) {
        ctx.fillStyle = '#1c1010';
        ctx.fillRect(0, 0, canvas.width || 390, canvas.height || 300);
        ctx.fillStyle = '#f85149';
        ctx.font = '14px monospace';
        ctx.fillText(`Boot error: ${String(err && err.message ? err.message : err).slice(0, 64)}`, 16, 40);
      }
    }
  });
}

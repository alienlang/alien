// examples/alien_os/desktop/web/desktop_host.mjs -- Audited T3-Wasm Host Shim (TCB).
// Zero innerHTML/outerHTML/insertAdjacentHTML; <= 1,500 LOC; form-factor agnostic (mobile portrait,
// mobile landscape, and desktop wide viewports); usable in real browsers AND headless Node v24.
// Implements Section 10.1 obligations:
//   1. Input: isTrusted filter BEFORE setPointerCapture, synchronous view_epoch, mouse pointercancel/
//      lostpointercapture -> PTR-RETIRE, explicit mouse buttons bitmap -> DOM button mapping, bounded
//      256-entry event ring, IME attribution & proxy reset, LOSS/REGAIN, SAK preventDefault().
//   2. Presentation (EV-R): authority_gen + frame class + per-authority submission_id HWM + kernel
//      strip_verified + kernel required indicators checked at write-cut; fresh view re-measurement
//      at rAF report cut; Map-tracked pending draws so a concurrent rejected draw NEVER overwrites
//      an unsettled earlier draw (W1 single-settlement invariant!).
//   3. Sticky framed_ro latch (boot + live framing detection + late teardown frame with real kernel
//      submission_id & dimensions).
//   4. DecoderPoolController (W6: completed jobs never consume a retiring slot; aborts/timeouts do).
//   5. Credit-driven AudioWorklet & track/speaker teardown on trap/pagehide/beforeunload.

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

// Wrapper around the compiled alien_os_desktop.wasm stateful kernel (os_k_boot, os_k_exec, os_k_read).
export class WasmDesktopKernel {
  constructor(instance) {
    this.instance = instance;
    this.e = instance.exports;
    this.hostToken = '';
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
      // Resize sentinel is -(1 + needed) with needed > cap >= 8192, cleanly disjoint from -1..-6 errors.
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
    const man = TE.encode(JSON.stringify({
      w: isSafeInt(opts.w) ? opts.w : 512,
      h: isSafeInt(opts.h) ? opts.h : 300,
      now_ms: isSafeInt(opts.now_ms) ? opts.now_ms : 1000,
      framed_ro: Boolean(opts.framed_ro),
      host_nonce: hostNonce,
    }));
    const flags = opts.framed_ro ? 1n : 0n;
    const mp = this._allocBytes(man);
    try {
      const out = this._readBytes((p, c) => this.e.os_k_boot(BigInt(bootId), flags, mp, BigInt(man.length), p, BigInt(c)));
      const parsed = JSON.parse(TD.decode(out));
      if (typeof parsed.host_token === 'string') {
        this.hostToken = parsed.host_token;
        delete parsed.host_token; // Never leak boot host capability token to status consumers (Neon #3 / Codex #1)!
      }
      return parsed;
    } finally {
      this.e.alien_wasm_free(mp);
    }
  }

  execJson(envelope) {
    const raw = TE.encode(JSON.stringify(envelope));
    const rp = this._allocBytes(raw);
    let rid;
    try {
      rid = this.e.os_k_exec(rp, BigInt(raw.length));
    } finally {
      this.e.alien_wasm_free(rp);
    }
    if (rid <= 0n) return { ok: false, code: `ERR_WIRE_${Number(rid)}` };
    const out = this._readBytes((p, c) => this.e.os_k_read(rid, p, BigInt(c)));
    return JSON.parse(TD.decode(out));
  }

  execHostCtrl(hostCtrl) {
    return this.execJson({ ep: 'host', host_token: this.hostToken, host_ctrl: hostCtrl });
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
      const raw = TE.encode(JSON.stringify({ ep: 'host', host_token: this.hostToken, host_ctrl: { op: 'host_fb_slice', offset: off, len } }));
      const rp = this._allocBytes(raw);
      let rid;
      try {
        rid = this.e.os_k_exec(rp, BigInt(raw.length));
      } finally {
        this.e.alien_wasm_free(rp);
      }
      if (rid <= 0n) throw new Error(`ERR_STATE: host_fb_slice failed (${Number(rid)})`);
      const slice = this._readBytes((p, c) => this.e.os_k_read(rid, p, BigInt(c)));
      if (slice.length !== len) {
        throw new Error(`ERR_STATE: truncated framebuffer slice (expected ${len}, got ${slice.length})`);
      }
      out.set(slice, off);
    }
    return out;
  }
}

// Authority-checked presentation & W1 single-settlement gate (Opus C-3 / Neon #2 / Codex H5).
// Pending draws are keyed by drawId in a bounded Map so a concurrent rejected draw NEVER overwrites
// an unsettled earlier draw record.
export class PresentationGate {
  constructor() {
    this.authorityGen = 1;
    this.permittedClass = 'lock'; // 'ordinary' | 'lock' | 'neutral' | 'emergency' | 'teardown'
    this.hwmSubByAuth = new Map();
    this.requiredIndicators = new Set();
    this.pendingDraws = new Map(); // drawId -> { drawId, authGen, subId, written, settled, retiredByTakeover, viewSnap }
    this.activeDrawId = 0; // sole unsettled written/pending slot (0 when clear)
    this.nextDrawId = 1;
    this.settledCount = new Map();
    this.rejectedCount = 0;
    this.writtenFrames = 0;
  }

  installAuthority(authGen, frameClass, requiredIndicators = []) {
    if (!isSafeInt(authGen) || authGen < this.authorityGen) return false;
    if (!VALID_FRAME_CLASSES.has(frameClass) || !Array.isArray(requiredIndicators)) return false;
    const nextReq = new Set(requiredIndicators);
    const indEscalated = [...nextReq].some((ind) => !this.requiredIndicators.has(ind));
    const superseded = authGen > this.authorityGen || frameClass !== this.permittedClass || indEscalated;
    this.authorityGen = authGen;
    this.permittedClass = frameClass;
    this.requiredIndicators = nextReq;
    if (superseded) {
      for (const rec of this.pendingDraws.values()) {
        if (!rec.settled) {
          if (authGen > rec.authGen || frameClass !== rec.frameClass || [...nextReq].some((ind) => !rec.indicators.includes(ind))) {
            rec.retiredByTakeover = true;
          }
        }
      }
      // Clear activeDrawId on authority takeover or indicator escalation so takeover/teardown/unlock/indicator frames
      // are NEVER dropped as SLOT_BUSY; superseded draw records stay in pendingDraws to settle ONCE with qualified=false!
      this.activeDrawId = 0;
    }
    while (this.hwmSubByAuth.size > 8) {
      const oldest = this.hwmSubByAuth.keys().next().value;
      if (oldest === authGen) break;
      this.hwmSubByAuth.delete(oldest);
    }
    return true;
  }

  // Synchronous write-cut check immediately before putImageData (Section 10.1 item 2).
  // Never overwrites an existing unsettled draw record in pendingDraws!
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
      // Record rejected draw under its own drawId WITHOUT overwriting activeDrawId!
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

  // Settle drawId ONCE regardless of arrival order (report vs cancelled vs takeover; W1 invariant).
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
    // Evict only settled records so unsettled draws (e.g. superseded draws awaiting rAF) are never lost.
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

// Falsifiable W6 Decoder Pool Controller (Section 11.3 W6):
// Normal completed decode jobs NEVER consume a retiring slot; only timed-out / aborted jobs do,
// capped at UI_DECODE_RETIRING_MAX = 2 until their Worker termination settles.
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

  // Normal job completion: frees active slot without consuming any retiring slot (W6 invariant).
  completeJob(jobId) {
    if (this.activeJobId !== jobId) return false;
    this.activeJobId = 0;
    this.completedCount++;
    return true;
  }

  // Timeout/crash abort: moves decoder into a retiring slot until Worker termination completes.
  abortJob(jobId) {
    if (this.activeJobId !== jobId) return false;
    this.activeJobId = 0;
    this.retiringSlots++;
    this.abortedCount++;
    return true;
  }

  // Called once the aborted Worker's terminate() has settled.
  onRetiringSettled() {
    if (this.retiringSlots <= 0) return false;
    this.retiringSlots--;
    return true;
  }
}

// Section 10.1 item 1 input normalizer: isTrusted filter, pointercancel/lostpointercapture -> PTR-RETIRE
// for ALL pointer types (incl. mouse), explicit buttons->DOM button map, bounded 256-entry ring.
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
    const sig = `${view.visible ? 1 : 0}|${view.w}x${view.h}|${view.dpr}|${view.ox},${view.oy}|${view.top ? 1 : 0}|${view.inViewport ? 1 : 0}|${view.identityTransform ? 1 : 0}`;
    if (this.lastViewSig && sig !== this.lastViewSig) {
      this.viewEpoch++;
    }
    this.lastViewSig = sig;
    return { viewEpoch: this.viewEpoch, sig, qualified: Boolean(view.visible && view.top && !view.opener && view.inViewport && view.identityTransform) };
  }

  // Handle a DOM PointerEvent (mouse/touch/pen). Drops untrusted events unless explicit model-host injection.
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

    // Handle pointercancel / lostpointercapture BEFORE mouse buttons diffing (Opus M5 / Neon #8).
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
            x: Math.floor(ev.clientX || 0),
            y: Math.floor(ev.clientY || 0),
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
          x: Math.floor(ev.clientX || 0),
          y: Math.floor(ev.clientY || 0),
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
        x: Math.floor(ev.clientX || 0),
        y: Math.floor(ev.clientY || 0),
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
    const isSak = ev.type === 'keydown' && !ev.repeat && Boolean(ev.ctrlKey && ev.altKey && (ev.code === 'KeyL' || ev.key === 'Delete'));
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
// DecoderPoolController + Worklet credits + trap halt.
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
    this.canvas = opts.canvas || null;
    this.ctx = this.canvas ? this.canvas.getContext('2d') : null;
    this.measureViewFn = typeof opts.measureView === 'function'
      ? opts.measureView
      : () => ({ visible: true, w: this.curW, h: this.curH, dpr: 1, ox: 0, oy: 0, top: !this.framedRo, opener: false, inViewport: true, identityTransform: true, qualified: !this.framedRo });
  }

  _guardKernel(fn) {
    try {
      return fn();
    } catch (err) {
      this.haltTrap(err && err.message ? err.message : String(err));
      return { ok: false, code: 'ERR_TRAP', detail: String(err && err.message ? err.message : err) };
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

  bootDesktop(w, h, nowMs = 1000) {
    return this._guardKernel(() => {
      this.deferredRender = null;
      this.lastBoot = this.kernel.boot(7, { w, h, now_ms: nowMs, framed_ro: this.framedRo });
      this.framedRo = Boolean(this.lastBoot.framed_ro);
      this.locked = this.lastBoot.lock_state !== 3;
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
      return this.lastBoot;
    });
  }

  renderCurrentFramebuffer(w, h, frameClass, submissionId, authorityGen, stripVerified, indicators = []) {
    if (this.halted) return { written: false, reason: 'HALTED' };
    if (!Number.isFinite(w) || !Number.isFinite(h)) return { written: false, reason: 'BAD_DIMS' };
    const cw = Math.max(512, Math.min(1920, Math.floor(w)));
    const ch = Math.max(200, Math.min(1200, Math.floor(h)));
    const rgba = this.kernel.readFramebufferRgba(cw, ch);
    const snap0 = this.measureViewFn();
    const wr = this.gate.tryWriteCut(
      { authorityGen, frameClass, submissionId, stripVerified: Boolean(stripVerified), indicators, rgba, w: cw, h: ch },
      snap0,
      (frame) => {
        if (this.canvas && this.ctx) {
          if (this.canvas.width !== frame.w || this.canvas.height !== frame.h) {
            this.canvas.width = frame.w;
            this.canvas.height = frame.h;
          }
          const img = this.ctx.createImageData(frame.w, frame.h);
          img.data.set(frame.rgba);
          this.ctx.putImageData(img, 0, 0);
        }
      },
    );
    if (!wr.written && wr.reason === 'SLOT_BUSY') {
      // Queue latest same-authority frame so rapid resize/indicator bursts redraw once the slot settles (Opus HIGH-1).
      this.deferredRender = { w: cw, h: ch, frameClass, submissionId, authorityGen, stripVerified, indicators };
    }
    // Re-measure view freshly at report cut (Neon #3 / Opus H-3) and flush any deferred same-authority frame!
    if (typeof requestAnimationFrame === 'function') {
      requestAnimationFrame(() => {
        const snap1 = this.measureViewFn();
        this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1);
        if (!this.halted && this.deferredRender && this.gate.activeDrawId === 0) {
          const d = this.deferredRender;
          this.deferredRender = null;
          if (d.authorityGen === this.gate.authorityGen && d.frameClass === this.gate.permittedClass) {
            this._guardKernel(() => this.renderCurrentFramebuffer(d.w, d.h, d.frameClass, d.submissionId, d.authorityGen, d.stripVerified, d.indicators));
          }
        }
      });
    } else {
      const snap1 = this.measureViewFn();
      this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1);
    }
    return { ...wr, w: cw, h: ch, rgbaLen: rgba.length };
  }

  unlockWithFixture(passphrase, nowMs = 1050) {
    if (this.framedRo || this.halted) return { ok: false, code: 'ERR_STATE' };
    return this._guardKernel(() => {
      const r = this.kernel.execHostCtrl({ op: 'host_unlock', passphrase, now_ms: nowMs });
      if (r.ok) {
        this.deferredRender = null;
        this.locked = false;
        this.curW = r.fb_w;
        this.curH = r.fb_h;
        this.gate.installAuthority(r.authority_gen, 'ordinary', r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, 'ordinary', r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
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
      });
      if (r.ok) {
        this.curW = r.fb_w;
        this.curH = r.fb_h;
        this.locked = r.lock_state !== 3;
        const cls = r.qstate !== 0 ? 'emergency' : (this.framedRo ? 'teardown' : (this.locked ? 'lock' : 'ordinary'));
        this.gate.installAuthority(r.authority_gen, cls, r.required_indicators || []);
        this.renderCurrentFramebuffer(r.fb_w, r.fb_h, cls, r.submission_id, r.authority_gen, r.strip_verified === true, r.indicators || []);
      }
      return r;
    });
  }

  // Section 10.1 item 4: sticky late framed_ro takeover using kernel-returned submission_id, dims & indicators.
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
      }
      return r;
    });
  }

  // Section 10.1 item 7: emergency trap halt (emergency authority first, stop tracks & audio, kill Workers, static canvas).
  haltTrap(reason = 'kernel trap') {
    this.halted = true;
    this.deferredRender = null;
    this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []);
    this.teardownMediaAndWorkers();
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
    const imeProxy = document.getElementById('ime-proxy');
    if (!canvas) return;
    const framedRo = detectFramedRo(window);
    const measureLiveView = () => {
      const liveFramed = detectFramedRo(window);
      const rect = canvas.getBoundingClientRect();
      const vv = window.visualViewport;
      const scaleOk = !vv || Math.abs((vv.scale || 1) - 1) < 0.001;
      const vpW = vv ? vv.width : window.innerWidth;
      const vpH = vv ? vv.height : window.innerHeight;
      const inVp = rect.width > 0 && rect.height > 0 && rect.left >= -1 && rect.top >= -1 &&
                   rect.right <= vpW + 1 && rect.bottom <= vpH + 1 && scaleOk;
      const tf = typeof getComputedStyle === 'function' ? getComputedStyle(canvas).transform : 'none';
      const idTf = !tf || tf === 'none' || tf === 'matrix(1, 0, 0, 1, 0, 0)';
      const visible = document.visibilityState === 'visible';
      const qualified = visible && !liveFramed && !window.opener && inVp && idTf;
      return {
        visible,
        w: Math.max(512, Math.min(1920, Math.floor(rect.width || window.innerWidth))),
        h: Math.max(200, Math.min(1200, Math.floor(rect.height || window.innerHeight))),
        dpr: window.devicePixelRatio || 1,
        ox: Math.floor(rect.left || 0),
        oy: Math.floor(rect.top || 0),
        top: !liveFramed,
        opener: Boolean(window.opener),
        inViewport: inVp,
        identityTransform: idTf,
        qualified,
      };
    };

    try {
      const resp = await fetch('./alien_os_desktop.wasm');
      const bytes = new Uint8Array(await resp.arrayBuffer());
      const kernel = await WasmDesktopKernel.fromBytes(bytes);
      const shim = new DesktopHostShim(kernel, { framedRo, canvas, measureView: measureLiveView });
      const v0 = measureLiveView();
      const boot = shim.bootDesktop(v0.w, v0.h, Math.floor(performance.now()) + 1000);

      // Read-only status handle; mutating test helpers only exposed when ?test_harness=1 is explicitly set.
      const isTestHarness = new URLSearchParams(window.location.search).get('test_harness') === '1';
      const handle = {
        getBoot: () => boot,
        getFramedRo: () => shim.framedRo,
        getViewEpoch: () => shim.input.viewEpoch,
        getDroppedUntrusted: () => shim.input.droppedUntrusted,
        getInputEvents: () => shim.input.events.slice(),
      };
      if (isTestHarness) {
        handle.unlockFixture = (pass) => shim.unlockWithFixture(pass, Math.floor(performance.now()) + 1200);
        handle.recompose = (w, h, opts) => shim.recomposeViewport(w, h, opts);
        handle.haltTrap = (reason) => shim.haltTrap(reason);
      }
      window.__ALIEN_DESKTOP_HOST__ = Object.freeze(handle);

      const onPtr = (ev) => {
        // Section 10.1 item 1: check isTrusted BEFORE any DOM side effect (setPointerCapture)!
        if (ev.isTrusted !== true) {
          shim.input.droppedUntrusted++;
          return;
        }
        if (ev.type === 'pointerdown' && typeof canvas.setPointerCapture === 'function') {
          try { canvas.setPointerCapture(ev.pointerId); } catch (_) {}
        }
        shim.input.onPointerEvent(ev, measureLiveView(), false);
      };
      for (const t of ['pointerdown', 'pointerup', 'pointermove', 'pointercancel', 'lostpointercapture']) {
        canvas.addEventListener(t, onPtr);
      }
      for (const t of ['keydown', 'keyup']) {
        canvas.addEventListener(t, (ev) => shim.input.onKeyEvent(ev, measureLiveView(), false));
      }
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
        const v = measureLiveView();
        if (!v.top && !shim.framedRo) {
          shim.latchLateFramedRo();
          return;
        }
        shim.input.measureView(v);
        shim.recomposeViewport(v.w, v.h);
      });
      document.addEventListener('visibilitychange', () => {
        shim.input.measureView(measureLiveView());
      });
      window.addEventListener('pagehide', () => shim.teardownMediaAndWorkers());
      window.addEventListener('beforeunload', () => shim.teardownMediaAndWorkers());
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

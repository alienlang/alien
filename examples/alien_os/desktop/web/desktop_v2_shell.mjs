// examples/alien_os/desktop/web/desktop_v2_shell.mjs -- AlienOS Desktop V2 Shell Host Controller
// (WM 2.0 authoritative TCB snap & work-area reclamp, kernel-queued stamped pointer dispatch,
// Capability Clipboard TCB Paste modal, and lazy SHA-256-pinned chunked AlienStore installer).
//
// Zero external dependencies; zero DOM HTML sinks (createElement/textContent only).

import { DesktopStoreBridge, copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';
import { validateWorkerWasmSchema } from './desktop_worker.mjs';
import {
  MediaSlotController, DesktopAdspObserver,
  SENSOR_CAMERA, SENSOR_MIC, SLOT_IDLE, SLOT_ACTIVE,
} from './desktop_media_bridge.mjs';
import { mountAudioMonitorPanel } from './desktop_audio_monitor_ui.mjs';

const HEX64_RE = /^[0-9a-f]{64}$/;

export const WM_SNAP_NONE = 0;
export const WM_SNAP_LEFT = 1;
export const WM_SNAP_RIGHT = 2;
export const WM_SNAP_MAX = 3;

export const WM_PTR_MOUSE = 0;
export const WM_PTR_TOUCH = 1;
export const WM_PTR_PEN = 2;

export const WM_EV_DOWN = 1;
export const WM_EV_MOVE = 2;
export const WM_EV_UP = 3;
export const WM_EV_CANCEL = 4;
export const WM_EV_RETIRE = 5;

const DOM_TO_EP = { 3: 'alien-files', 4: 'alien-term', 5: 'alien-browser', 6: 'alien-pic', 11: 'sec-inspector' };
export const WORKLET_SHA256_PIN = '42211d609e815d62739c2170140a1105a6b8a295086980b17644b5b10f9525a9';
const TERM_I64_MAX = 1152921504606846975n; // 2^60 - 1 (exact Alien fixnum range)
const TERM_I64_MIN = -1152921504606846976n; // -2^60
const TERM_WATCHDOG_MS = 250;
const TERM_RESTART_LIMIT = 3;
const TERM_RESTART_WINDOW_MS = 60000;
const TERM_DEFAULT_LINES = [
  'AlienOS Term (dom=4, --caps none, TC1)',
  "Type 'help' for commands or 'eval (+ 20 22)'.",
];

function evalTermSexp(src, deadlineMs = Infinity) {
  if (typeof src !== 'string' || src.length > 512) return { ok: false, err: 'ERR_LIMIT: input > 512 B' };
  const toks = [];
  let i = 0;
  while (i < src.length) {
    const c = src.charCodeAt(i);
    if (c === 32 || c === 9 || c === 10 || c === 13) { i++; continue; }
    if (toks.length >= 128) return { ok: false, err: 'ERR_LIMIT: tokens > 128' };
    if (c === 40 || c === 41) { toks.push(src[i++]); continue; }
    let j = i;
    while (j < src.length) {
      const ch = src.charCodeAt(j);
      if (ch === 32 || ch === 9 || ch === 10 || ch === 13 || ch === 40 || ch === 41) break;
      j++;
    }
    toks.push(src.slice(i, j));
    i = j;
  }
  if (toks.length === 0) return { ok: false, err: 'ERR_PARSE: empty expression' };
  let pos = 0, cells = 0;
  function parse(depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32');
    if (cells >= 4096) throw new Error('ERR_LIMIT: cells > 4096');
    if (pos >= toks.length) throw new Error('ERR_PARSE: unexpected EOF');
    const t = toks[pos++];
    cells++;
    if (t === ')') throw new Error('ERR_PARSE: unexpected )');
    if (t === '(') {
      const items = [];
      while (pos < toks.length && toks[pos] !== ')') items.push(parse(depth + 1));
      if (pos >= toks.length) throw new Error('ERR_PARSE: missing )');
      pos++;
      return items;
    }
    if (/^-?[0-9]+$/.test(t)) {
      const v = BigInt(t);
      if (v < TERM_I64_MIN || v > TERM_I64_MAX) throw new Error('ERR_OVERFLOW');
      return v;
    }
    return { sym: t };
  }
  let steps = 0;
  const chk = (v) => { if (v < TERM_I64_MIN || v > TERM_I64_MAX) throw new Error('ERR_OVERFLOW'); return v; };
  function ev(node, env, depth) {
    if (depth > 32) throw new Error('ERR_LIMIT: depth > 32');
    if (++steps > 10000) throw new Error('ERR_LIMIT: steps > 10000');
    if ((steps & 255) === 0 && Date.now() > deadlineMs) throw new Error('ERR_TIMEOUT: watchdog 250ms');
    if (typeof node === 'bigint') return node;
    if (node && typeof node === 'object' && 'sym' in node) {
      if (Object.prototype.hasOwnProperty.call(env, node.sym)) return env[node.sym];
      throw new Error(`ERR_EVAL: unbound ${node.sym}`);
    }
    if (!Array.isArray(node) || node.length === 0 || !node[0] || !('sym' in node[0])) {
      throw new Error('ERR_EVAL: invalid application');
    }
    const op = node[0].sym;
    if (op === 'if') {
      if (node.length !== 4) throw new Error('ERR_EVAL: if arity');
      return ev(node[1], env, depth + 1) !== 0n ? ev(node[2], env, depth + 1) : ev(node[3], env, depth + 1);
    }
    if (op === 'let') {
      if (node.length !== 3 || !Array.isArray(node[1])) throw new Error('ERR_EVAL: let syntax');
      const nextEnv = { ...env };
      for (const b of node[1]) {
        if (!Array.isArray(b) || b.length !== 2 || !b[0] || !('sym' in b[0])) throw new Error('ERR_EVAL: let binding');
        nextEnv[b[0].sym] = ev(b[1], env, depth + 1);
      }
      return ev(node[2], nextEnv, depth + 1);
    }
    const args = node.slice(1).map((a) => ev(a, env, depth + 1));
    if (op === '+') return args.reduce((a, b) => chk(a + b), 0n);
    if (op === '*') return args.reduce((a, b) => chk(a * b), 1n);
    if (op === '-') {
      if (args.length === 1) return chk(-args[0]);
      if (args.length < 2) throw new Error('ERR_EVAL: - arity');
      return args.slice(1).reduce((a, b) => chk(a - b), args[0]);
    }
    if (op === '/' || op === 'mod') {
      if (args.length !== 2) throw new Error(`ERR_EVAL: ${op} arity`);
      if (args[1] === 0n) throw new Error('ERR_DIV0');
      return op === '/' ? chk(args[0] / args[1]) : chk(args[0] % args[1]);
    }
    if (op === 'abs') { if (args.length !== 1) throw new Error('ERR_EVAL: abs arity'); return chk(args[0] < 0n ? -args[0] : args[0]); }
    if (op === 'min' && args.length >= 1) return args.reduce((a, b) => (a < b ? a : b));
    if (op === 'max' && args.length >= 1) return args.reduce((a, b) => (a > b ? a : b));
    if (op === '=' && args.length === 2) return args[0] === args[1] ? 1n : 0n;
    if (op === '<' && args.length === 2) return args[0] < args[1] ? 1n : 0n;
    if (op === '>' && args.length === 2) return args[0] > args[1] ? 1n : 0n;
    if (op === '<=' && args.length === 2) return args[0] <= args[1] ? 1n : 0n;
    if (op === '>=' && args.length === 2) return args[0] >= args[1] ? 1n : 0n;
    throw new Error(`ERR_EVAL: unknown op ${op}`);
  }
  try {
    const ast = parse(0);
    if (pos !== toks.length) return { ok: false, err: 'ERR_PARSE: trailing tokens' };
    const val = ev(ast, Object.create(null), 0);
    return { ok: true, val: val.toString() };
  } catch (err) {
    return { ok: false, err: String(err?.message || err) };
  }
}
const CHUNK_RAW_BYTES = 131072; // 128 KiB raw -> 256 KiB hex per envelope (< 512 KiB limit)
const MAX_STAGE_BYTES = 2097152; // 2 MiB AOSPKG2 cumulative bound

function bytesToHex(u8) {
  let s = '';
  for (let i = 0; i < u8.length; i++) s += u8[i].toString(16).padStart(2, '0');
  return s;
}

export function splitAospkg2Wire(rawPkgBytes) {
  const pkg = copyPrivateBytes(rawPkgBytes);
  if (pkg.byteLength < 17) return { ok: false, code: 'ERR_CORRUPT', detail: 'AOSPKG2 too short' };
  const dv = new DataView(pkg.buffer, pkg.byteOffset, pkg.byteLength);
  const sbLen = dv.getUint32(9, true);
  if (sbLen < 4 || sbLen > pkg.byteLength - 17) {
    return { ok: false, code: 'ERR_CORRUPT', detail: 'AOSPKG2 sysbundle length out of range' };
  }
  const aosaLen = dv.getUint32(13, true);
  if (aosaLen <= 0 || aosaLen > sbLen - 4) {
    return { ok: false, code: 'ERR_CORRUPT', detail: 'AOSPKG2 AOSA1 length out of range' };
  }
  const manifestBytes = pkg.subarray(17, 17 + aosaLen);
  const wasmBytes = pkg.subarray(17 + aosaLen, 13 + sbLen);
  return {
    ok: true,
    manifestBytes,
    wasmBytes,
    manifestHex: bytesToHex(manifestBytes),
    wasmHex: bytesToHex(wasmBytes),
  };
}

function ptrTypeCode(ptype) {
  if (ptype === 'touch') return WM_PTR_TOUCH;
  if (ptype === 'pen') return WM_PTR_PEN;
  return WM_PTR_MOUSE;
}

function ptrKindCode(kind) {
  if (kind === 'PTR-DOWN') return WM_EV_DOWN;
  if (kind === 'PTR-MOVE') return WM_EV_MOVE;
  if (kind === 'PTR-UP') return WM_EV_UP;
  if (kind === 'PTR-CANCEL') return WM_EV_CANCEL;
  if (kind === 'PTR-RETIRE') return WM_EV_RETIRE;
  return 0;
}

function el(doc, tag, text, cls) {
  const n = doc.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined && text !== null) n.textContent = String(text);
  return n;
}

export class DesktopV2Shell {
  constructor(shim, opts = {}) {
    this.shim = shim;
    this.opts = opts;
    this.storeBridge = null; // Strictly lazy (V2-COLD-0): 0 cold fetches on boot!
    this.adspObserver = null; // Strictly lazy (V2-COLD-0): 0 cold fetches on boot!
    this.wirelessBridge = null; // Strictly lazy (V2-COLD-0): 0 cold fetches on boot!
    this._wirelessMod = null;
    this._wirelessMounted = false;
    this._wirelessPanel = null;
    this._wirelessRunning = false;
    this._wirelessUi = null;
    this.audioMonitorUi = null;
    this.viewportSuspended = false;
    this.lastSnapModes = new Map();
    this.storeWorkers = new Map();
    this.storeWasmCache = new Map();
    this._dom = null;
    this._pendingStoreConfirmResolve = null;
    this._winListeners = null;
    this._termLines = TERM_DEFAULT_LINES.slice();
    this._termRestarts = [];
    this._termWorker = null;
    this._lastAdspMeter = null;
    this._adspStatus = 'idle';
    this._adspBanner = '';
    const workletPin = () => {
      if (typeof opts.expectedWorkletSha256 === 'string') return opts.expectedWorkletSha256;
      const mp = this.shim?.manifest?.worklet_sha256
        || this.shim?.manifest?.assets_sha256?.['desktop_worklet.mjs']
        || this.shim?.manifest?.web_digests?.['desktop_worklet.mjs']
        || '';
      return mp && mp !== WORKLET_SHA256_PIN ? '' : WORKLET_SHA256_PIN;
    };
    const makePermitProvider = (sensorId) => () => {
      if (typeof opts.getPermitState === 'function') return opts.getPermitState(sensorId);
      return this.queryKernelPermitSnapshot(sensorId);
    };
    const commonMediaOpts = (sensorId) => ({
      mode: opts.mediaMode === 'live' ? 'live' : 'fixture',
      capGranted: false,
      expectedWorkletSha256: workletPin(),
      fetchFn: opts.fetchImpl || undefined,
      nowMs: opts.nowMs || (() => this.shim?.kernel?._lastNowMs || Date.now()),
      getRoot15Ok: () => (
        typeof opts.getRoot15Ok === 'function'
          ? Boolean(opts.getRoot15Ok(sensorId))
          : Boolean(this.queryKernelPermitSnapshot(sensorId).root15Ok)
      ),
      getPermitState: makePermitProvider(sensorId),
      onAuthOn: () => {
        this._execCtrl('host_media_slot_report', [], { kind: 'on', sensor: sensorId });
        this._syncAudioMonitorUi();
      },
      onAuthOff: () => {
        this._lastAdspMeter = null;
        this._execCtrl('host_media_slot_report', [], { kind: 'off', sensor: sensorId });
        this._syncAudioMonitorUi();
      },
      onQuarantine: () => {
        this._lastAdspMeter = null;
        this._execCtrl('host_media_slot_report', [], { kind: 'quarantine', sensor: sensorId });
        this._syncAudioMonitorUi();
      },
    });
    this.cameraSlot = new MediaSlotController(SENSOR_CAMERA, commonMediaOpts(SENSOR_CAMERA));
    this.micSlot = new MediaSlotController(SENSOR_MIC, commonMediaOpts(SENSOR_MIC));
  }

  _measureViewQualified() {
    const s = this.shim;
    if (!s) return false;
    if (typeof s.measureViewFn === 'function') {
      try { return s.measureViewFn()?.qualified === true; } catch (_) { return false; }
    }
    return s.input?.lastView?.qualified === true;
  }

  // Query REAL kernel CapturePermit + CapTable + Root 15 directly from UiKernelState (zero fabrication).
  queryKernelPermitSnapshot(sensorId) {
    const s = this.shim;
    const viewQual = this._measureViewQualified() ? 1 : 0;
    const unlocked = s && !s.halted && !s.framedRo && !s.locked ? 1 : 0;
    const snap = this._execCtrl('host_media_permit_snapshot', [], {
      sensor: sensorId,
      view_qualified: viewQual === 1,
    });
    if (!snap || !snap.ok) {
      return {
        unlocked: 0, framedRo: s?.framedRo ? 1 : 0, quarantined: 1,
        capGranted: false, root15Ok: false,
        permitSeqlockOk: 0, permitValid: 0,
        permitBoot: 0, liveBoot: 0, permitSensor: 0, reqSensor: sensorId,
        permitSess: 0, liveSess: 0, permitSessEp: 0, liveSessEp: 0,
        permitDispEp: 0, liveDispEp: 0, permitRevGen: 0, liveRevGen: 0,
        permitPowerEp: 0, livePowerEp: 0, permitExpiresMs: 0, viewQualified: 0,
      };
    }
    const capGranted = snap.cap_granted === true;
    const root15Ok = snap.root15_ok === true && unlocked === 1 && viewQual === 1;
    const slot = sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot;
    if (slot && !capGranted) slot.capGranted = false;
    return {
      unlocked, framedRo: s?.framedRo ? 1 : 0, quarantined: s?.halted ? 1 : 0,
      capGranted, root15Ok,
      permitSeqlockOk: snap.permit_seqlock_ok === true ? 1 : 0,
      permitValid: snap.permit_valid === 1 ? 1 : 0,
      permitBoot: snap.permit_boot || 0, liveBoot: snap.live_boot || 0,
      permitSensor: snap.permit_sensor || 0, reqSensor: sensorId,
      permitSess: snap.permit_sess || 0, liveSess: snap.live_sess || 0,
      permitSessEp: snap.permit_sess_ep || 0, liveSessEp: snap.live_sess_ep || 0,
      permitDispEp: snap.permit_disp_ep || 0, liveDispEp: snap.live_disp_ep || 0,
      permitRevGen: snap.permit_rev_gen || 0, liveRevGen: snap.live_rev_gen || 0,
      permitPowerEp: snap.permit_power_ep || 0, livePowerEp: snap.live_power_ep || 0,
      permitExpiresMs: snap.permit_expires_ms || 0, viewQualified: viewQual,
    };
  }

  // Real production sensor slot start: verify kernel permit & Root 15, start slot, and auto-attach lazy ADSP for mic.
  async startSensorSlot(sensorId, opts = {}) {
    const slot = sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot;
    const snap = this.queryKernelPermitSnapshot(sensorId);
    if (!snap.capGranted) return { ok: false, code: 'ERR_CAP_REVOKED', slotState: slot.slotState };
    if (!snap.root15Ok || snap.permitValid !== 1) return { ok: false, code: 'ERR_PERMIT', slotState: slot.slotState };
    slot.grantCap();
    const res = await slot.start(opts);
    let adsp = null;
    if (sensorId === SENSOR_MIC && res && res.ok && slot.slotState === SLOT_ACTIVE && opts.autoAttachAdsp !== false) {
      adsp = await this.attachLazyAdsp(opts.adspOpts || {});
    }
    this._syncAudioMonitorUi();
    return { ...res, adsp };
  }

  // Real production sensor slot stop routed cleanly through handleDisposition -> kernel host_media_slot_report.
  async stopSensorSlot(sensorId, cause = 'user_stop') {
    const slot = sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot;
    const res = await slot.handleDisposition(cause);
    this._syncAudioMonitorUi();
    return res;
  }

  // Self-only kernel metadata projection ui_self_info (ZERO boot_id/global counters/foreign state).
  selfInfo(epOrDom = 'alien-term') {
    return this._execApp(epOrDom, 'ui_self_info', []);
  }

  // Lazily instantiate and attach DesktopAdspObserver strictly AFTER micSlot reaches SLOT_ACTIVE (2).
  async attachLazyAdsp(opts = {}) {
    if (this.micSlot.slotState !== SLOT_ACTIVE) {
      return { ok: false, code: 'ERR_NOT_ACTIVE', status: 'idle', banner: '' };
    }
    const man = this.shim?.manifest || {};
    const procSha = opts.expectedProcessorSha256
      || man.adsp_processor_sha256
      || man.assets_sha256?.['desktop_adsp_processor.mjs']
      || man.web_digests?.['desktop_adsp_processor.mjs']
      || '';
    const wasmSha = opts.expectedWasmSha256 || man.audio_dsp?.cid || '';
    this.adspObserver = new DesktopAdspObserver({
      fetchFn: opts.fetchFn || this.opts.fetchImpl || ((u) => globalThis.fetch(u)),
      expectedProcessorSha256: procSha,
      expectedWasmSha256: wasmSha,
      processorPath: opts.processorPath || './desktop_adsp_processor.mjs',
      wasmPath: opts.wasmPath || `./${man.audio_dsp?.file || 'alien_audio_dsp.unshared.wasm'}`,
      AudioWorkletNodeCtor: opts.AudioWorkletNodeCtor,
      createBlobUrl: opts.createBlobUrl,
      readinessTimeoutMs: opts.readinessTimeoutMs ?? 2000,
      isMeterAllowed: () => this.micSlot.slotState === SLOT_ACTIVE && !this.shim?.locked && !this.shim?.halted,
      onMeter: (m) => { this._lastAdspMeter = m; this._syncAudioMonitorUi(); },
      onStatusChange: (st, ban) => {
        this._adspStatus = st;
        this._adspBanner = ban || '';
        this._syncAudioMonitorUi();
      },
    });
    const res = await this.micSlot.attachLazyAdsp(this.adspObserver);
    this._syncAudioMonitorUi();
    return res;
  }

  _syncAudioMonitorUi() {
    if (!this.audioMonitorUi) return;
    this.audioMonitorUi.update({
      mode: this.micSlot.mode,
      slotState: this.micSlot.slotState,
      dspStatus: this._adspStatus,
      dspBanner: this._adspBanner,
      meter: this.micSlot.slotState === SLOT_ACTIVE ? this._lastAdspMeter : null,
    });
  }

  // Lifecycle disposition hooks for visibilitychange, pagehide, and pageshow (bfcache).
  onVisibilityChange(visible) {
    if (!visible) {
      this._lastAdspMeter = null;
      this.adspObserver?.clearMeters();
      void this.cameraSlot.handleDisposition('visibilitychange_hidden');
      void this.micSlot.handleDisposition('visibilitychange_hidden');
      this._syncAudioMonitorUi();
    }
  }

  onPageHide() {
    this._lastAdspMeter = null;
    this.adspObserver?.disconnect();
    void this.cameraSlot.handleDisposition('pagehide');
    void this.micSlot.handleDisposition('pagehide');
    this._syncAudioMonitorUi();
  }

  onPageShow(persisted = false) {
    if (persisted) {
      this._lastAdspMeter = null;
      this.adspObserver?.disconnect();
      void this.cameraSlot.handleDisposition('pageshow_bfcache');
      void this.micSlot.handleDisposition('pageshow_bfcache');
      this._syncAudioMonitorUi();
    }
  }

  _clearTermState() {
    if (this._termWorker) { try { this._termWorker.terminate(); } catch (_) {} this._termWorker = null; }
    this._termLines = [];
    if (this._dom?.termInput) this._dom.termInput.value = '';
    this._renderTermPanel();
  }

  onTermWindowClosed() {
    this._clearTermState();
    if (this._dom?.termPanel) this._dom.termPanel.hidden = true;
  }

  // Instantiate and run the real compiled alien_term.wasm TC1 (64-page max imported memory) evaluator.
  async _evalTermWasmDirect(wasmBytes, expr) {
    const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 });
    const imports = { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } };
    const { instance } = await WebAssembly.instantiate(wasmBytes, imports);
    const ex = instance.exports;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    const enc = new TextEncoder().encode(String(expr || ''));
    const cap = Number(ex.term_buf_cap());
    if (enc.length > cap) return { ok: false, code: 'ERR_LIMIT', out: 'ERR_LIMIT: expression too long', via: 'alien_term.wasm' };
    const inPtr = Number(ex.term_buf_ptr());
    new Uint8Array(mem.buffer, inPtr, enc.length).set(enc);
    const outLen = Number(ex.term_eval_buf(BigInt(enc.length)));
    if (outLen < 0) return { ok: false, code: 'ERR_ARG', out: 'ERR_ARG: invalid expression length', via: 'alien_term.wasm' };
    const outPtr = Number(ex.term_out_ptr());
    const txt = new TextDecoder('utf-8', { fatal: false }).decode(new Uint8Array(mem.buffer, outPtr, outLen));
    if (txt.startsWith('ERR_')) return { ok: false, code: txt.split(':')[0], out: txt, via: 'alien_term.wasm' };
    return { ok: true, out: txt, via: 'alien_term.wasm' };
  }

  // Lazily fetch & SHA-256-verify alien_term.wasm bytes from manifest pin (or caller-supplied bytes).
  async _loadTermWasmBytes(opts = {}) {
    if (opts.termWasmBytes instanceof Uint8Array) return opts.termWasmBytes;
    if (this._termWasmBytes instanceof Uint8Array) return this._termWasmBytes;
    const fetchFn = opts.fetchFn || (typeof fetch === 'function' ? fetch.bind(globalThis) : null);
    if (!fetchFn) return null;
    const url = opts.termWasmUrl || './alien_term.wasm';
    const resp = await fetchFn(url);
    if (!resp || !resp.ok) return null;
    const bytes = new Uint8Array((await resp.arrayBuffer()).slice(0));
    const pin = opts.expectedTermSha256 || this.shim?.manifest?.workers?.alien_term?.cid;
    if (pin && typeof crypto?.subtle?.digest === 'function') {
      const dg = [...new Uint8Array(await crypto.subtle.digest('SHA-256', bytes))].map((b) => b.toString(16).padStart(2, '0')).join('');
      if (dg !== pin) throw new Error('ERR_CORRUPT: alien_term.wasm sha256 mismatch');
    }
    this._termWasmBytes = bytes;
    return bytes;
  }

  // Isolated 64-page alien_term.wasm Worker evaluator with hard 250 ms terminate watchdog & 3-in-60s restart budget.
  async evalTermIsolatedAsync(expr, opts = {}) {
    const now = opts.nowMs ?? Date.now();
    this._termRestarts = this._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS);
    if (this._termRestarts.length >= TERM_RESTART_LIMIT) {
      return { ok: false, code: 'ERR_BUDGET', out: 'ERR_BUDGET: 3 restarts in 60s exceeded' };
    }
    if (opts.simulateTimeout) {
      this._termRestarts.push(now);
      return { ok: false, code: 'ERR_TIMEOUT', out: 'ERR_TIMEOUT: watchdog 250ms' };
    }
    if (opts.simulateTrap) {
      this._termRestarts.push(now);
      return { ok: false, code: 'ERR_TRAP', out: 'ERR_TRAP: worker terminated' };
    }
    let wasmBytes = null;
    try { wasmBytes = await this._loadTermWasmBytes(opts); } catch (err) {
      this._termRestarts.push(now);
      return { ok: false, code: 'ERR_CORRUPT', out: String(err?.message || err) };
    }
    const WorkerCtor = opts.WorkerCtor ?? (typeof Worker === 'function' ? Worker : null);
    if (wasmBytes && WorkerCtor && typeof Blob === 'function' && typeof URL?.createObjectURL === 'function' && !opts.forceSync) {
      const code = `self.onmessage = async (e) => { try {
        const mem = new WebAssembly.Memory({ initial: 16, maximum: 64 });
        const { instance } = await WebAssembly.instantiate(e.data.wasm, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } });
        const ex = instance.exports; if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
        const enc = new TextEncoder().encode(String(e.data.expr || ''));
        if (enc.length > Number(ex.term_buf_cap())) { self.postMessage({ ok: false, err: 'ERR_LIMIT: expression too long' }); return; }
        new Uint8Array(mem.buffer, Number(ex.term_buf_ptr()), enc.length).set(enc);
        const outLen = Number(ex.term_eval_buf(BigInt(enc.length)));
        const txt = outLen < 0 ? 'ERR_ARG: invalid expression length' : new TextDecoder('utf-8').decode(new Uint8Array(mem.buffer, Number(ex.term_out_ptr()), outLen));
        self.postMessage(txt.startsWith('ERR_') ? { ok: false, err: txt } : { ok: true, val: txt });
      } catch (err) { self.postMessage({ ok: false, err: 'ERR_TRAP: ' + String(err?.message || err) }); } };`;
      const url = URL.createObjectURL(new Blob([code], { type: 'text/javascript' }));
      const w = new WorkerCtor(url);
      this._termWorker = w;
      return await new Promise((resolve) => {
        let done = false;
        const finish = (res) => {
          if (done) return;
          done = true;
          clearTimeout(timer);
          try { w.terminate(); } catch (_) {}
          try { URL.revokeObjectURL(url); } catch (_) {}
          if (this._termWorker === w) this._termWorker = null;
          resolve(res);
        };
        const timer = setTimeout(() => {
          this._termRestarts.push(now);
          finish({ ok: false, code: 'ERR_TIMEOUT', out: 'ERR_TIMEOUT: watchdog 250ms', via: 'alien_term.wasm' });
        }, opts.watchdogMs ?? TERM_WATCHDOG_MS);
        w.onmessage = (ev) => {
          const r = ev.data || { ok: false, err: 'ERR_TRAP: empty reply' };
          const codeStr = String(r.err || '').split(':')[0];
          if (!r.ok && (codeStr === 'ERR_TIMEOUT' || codeStr === 'ERR_TRAP')) this._termRestarts.push(now);
          finish(r.ok ? { ok: true, out: r.val, via: 'alien_term.wasm' } : { ok: false, code: codeStr, out: r.err, via: 'alien_term.wasm' });
        };
        w.onerror = () => { this._termRestarts.push(now); finish({ ok: false, code: 'ERR_TRAP', out: 'ERR_TRAP: worker terminated', via: 'alien_term.wasm' }); };
        w.postMessage({ wasm: wasmBytes, expr });
      });
    }
    if (wasmBytes) {
      try {
        const res = await this._evalTermWasmDirect(wasmBytes, expr);
        if (!res.ok && (res.code === 'ERR_TIMEOUT' || res.code === 'ERR_TRAP')) this._termRestarts.push(now);
        return res;
      } catch (err) {
        this._termRestarts.push(now);
        return { ok: false, code: 'ERR_TRAP', out: `ERR_TRAP: ${String(err?.message || err)}`, via: 'alien_term.wasm' };
      }
    }
    const ev = evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS));
    if (!ev.ok && (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP'))) this._termRestarts.push(now);
    return ev.ok ? { ok: true, out: ev.val, via: 'js_fallback' } : { ok: false, code: ev.err.split(':')[0], out: ev.err, via: 'js_fallback' };
  }

  // Async AlienTerm (dom=4) command runner: routes eval <expr> through compiled alien_term.wasm (64-page Worker + 250 ms watchdog).
  async runTermCommandAsync(rawCmd, opts = {}) {
    if (!this.shim || this.shim.locked || this.shim.halted || this.shim.framedRo || !this.shim.appWindows?.has('alien-term')) {
      const msg = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session';
      return { ok: false, code: 'ERR_STATE', out: msg, output: [msg] };
    }
    const cmd = String(rawCmd || '').trim();
    if (!cmd.startsWith('eval ')) return this.runTermCommand(rawCmd, opts);
    const ev = await this.evalTermIsolatedAsync(cmd.slice(5).trim(), opts);
    const out = [ev.out];
    this._termLines.push(`> ${cmd.slice(0, 64)}`, ...out);
    if (this._termLines.length > 64) this._termLines = this._termLines.slice(-64);
    this._renderTermPanel();
    if (!ev.ok && ev.code === 'ERR_BUDGET') {
      return { ok: false, code: 'ERR_BUDGET', out: ev.out, output: out, via: ev.via, restartsInWindow: this._termRestarts.length };
    }
    return { ok: true, output: out, via: ev.via, code: ev.ok ? 'OK' : ev.code, restartsInWindow: this._termRestarts.length };
  }

  // Synchronous AlienTerm (dom=4) command runner (non-eval commands & Node sync fallback; traps & timeouts both count against 3/60s budget).
  runTermCommand(rawCmd, opts = {}) {
    if (!this.shim || this.shim.locked || this.shim.halted || this.shim.framedRo || !this.shim.appWindows?.has('alien-term')) {
      const msg = 'ERR_STATE: AlienTerm (dom=4) requires an open window in an unlocked session';
      return { ok: false, code: 'ERR_STATE', out: msg, output: [msg] };
    }
    const now = opts.nowMs ?? Date.now();
    this._termRestarts = this._termRestarts.filter((t) => now - t < TERM_RESTART_WINDOW_MS);
    const cmd = String(rawCmd || '').trim();
    if (!cmd) return { ok: true, output: [] };
    let out = [];
    if (cmd === 'help') {
      out = [
        'Commands: help | clear | whoami | caps | wm | clip | fs ls | fs cat <name> | eval <expr> | lock',
      ];
    } else if (cmd === 'clear') {
      this._termLines = [];
      this._renderTermPanel();
      return { ok: true, output: [] };
    } else if (cmd === 'whoami' || cmd === 'caps' || cmd === 'wm') {
      const si = this.selfInfo('alien-term');
      if (!si || !si.ok) {
        out = [`ERR: ${si?.code || 'ERR_STATE'}`];
      } else if (cmd === 'whoami') {
        out = [si.self_label || 'alien-term (dom=4)'];
      } else if (cmd === 'caps') {
        out = [`caps: ${(Array.isArray(si.active_caps) ? si.active_caps : []).join(', ')}`];
      } else {
        const g = si.own_window_geom || { x: 0, y: 0, w: 0, h: 0 };
        out = [`own_window: x=${g.x} y=${g.y} w=${g.w} h=${g.h}`];
      }
    } else if (cmd === 'clip') {
      const lr = this.clipRead('alien-term', 0);
      out = [lr?.ok ? `local_clip: ${lr.payload || '(empty)'}` : 'local_clip: (empty)'];
    } else if (cmd === 'fs ls' || cmd.startsWith('fs cat')) {
      out = ['ERR_PERM: AlienTerm (dom=4) holds zero AlienFS caps'];
    } else if (cmd === 'lock') {
      out = ['Hint: Press Ctrl+Alt+L or click Lock / SAK (dom=4 cannot trigger SAK directly).'];
    } else if (cmd.startsWith('eval ')) {
      if (this._termRestarts.length >= TERM_RESTART_LIMIT) {
        const msg = 'ERR_BUDGET: 3 restarts in 60s exceeded';
        this._termLines.push(`> ${cmd.slice(0, 64)}`, msg);
        if (this._termLines.length > 64) this._termLines = this._termLines.slice(-64);
        this._renderTermPanel();
        return { ok: false, code: 'ERR_BUDGET', out: msg, output: [msg], restartsInWindow: this._termRestarts.length };
      }
      const expr = cmd.slice(5).trim();
      const ev = opts.simulateTimeout
        ? { ok: false, err: 'ERR_TIMEOUT: watchdog 250ms' }
        : (opts.simulateTrap ? { ok: false, err: 'ERR_TRAP: worker terminated' }
          : evalTermSexp(expr, Date.now() + (opts.watchdogMs ?? TERM_WATCHDOG_MS)));
      if (ev.ok) {
        out = [ev.val];
      } else {
        if (ev.err.startsWith('ERR_TIMEOUT') || ev.err.startsWith('ERR_TRAP')) this._termRestarts.push(now);
        out = [ev.err];
      }
    } else {
      out = [`ERR_CMD: unknown command '${cmd.slice(0, 32)}'`];
    }
    this._termLines.push(`> ${cmd.slice(0, 64)}`, ...out);
    if (this._termLines.length > 64) this._termLines = this._termLines.slice(-64);
    this._renderTermPanel();
    return { ok: true, output: out, restartsInWindow: this._termRestarts.length };
  }

  _renderTermPanel() {
    if (!this._dom || !this._dom.termOut) return;
    const doc = this._dom.doc;
    while (this._dom.termOut.firstChild) this._dom.termOut.removeChild(this._dom.termOut.firstChild);
    for (const line of this._termLines.slice(-24)) {
      this._dom.termOut.appendChild(el(doc, 'div', line));
    }
  }

  _isTrustedClick(ev) {
    if (ev?.isTrusted === true) return true;
    if (this.shim?.input && typeof this.shim.input.droppedUntrusted === 'number') {
      this.shim.input.droppedUntrusted++;
    }
    return false;
  }

  _isFenced() {
    return Boolean(!this.shim || this.shim.locked || this.shim.halted || this.shim.framedRo);
  }

  _execCtrl(op, args, extra = {}) {
    if (!this.shim || !this.shim.kernel) return { ok: false, code: 'ERR_STATE', detail: 'no kernel' };
    const r = this.shim._guardKernel(() => this.shim.kernel.execHostCtrl({ op, args, ...extra }));
    if (r && typeof r === 'object') r.ok = Boolean(r.ok);
    return r;
  }

  _execApp(epOrDom, op, args) {
    if (!this.shim || !this.shim.kernel) return { ok: false, code: 'ERR_STATE', detail: 'no kernel' };
    const ep = typeof epOrDom === 'string' ? epOrDom : DOM_TO_EP[epOrDom];
    if (!ep) return { ok: false, code: 'ERR_PERM', detail: 'unknown app endpoint' };
    const r = this.shim._guardKernel(() => this.shim._appExec(ep, op, args));
    if (r && r.status === 'OK') {
      const p = r.result && typeof r.result === 'object' ? r.result : (r.payload && typeof r.payload === 'object' ? r.payload : {});
      return { ok: true, ...p };
    }
    return { ok: false, code: r?.code || r?.status || 'ERR_PERM', detail: r?.detail || '' };
  }

  // Authoritative TCB WM 2.0 snap-tiling (always checked via os-wm-snap-tile-checked with explicit hit evidence!).
  snapWindow(sid, side = 'left', ev = null) {
    if (!this.shim || this.shim.halted || this.shim.framedRo || this.shim.locked) return null;
    let mode = WM_SNAP_LEFT;
    if (typeof side === 'number') mode = side;
    else if (side === 'right') mode = WM_SNAP_RIGHT;
    else if (side === 'max' || side === 'maximize') mode = WM_SNAP_MAX;
    else if (side === 'none' || side === 'restore') mode = WM_SNAP_NONE;
    const prev = this.lastSnapModes.get(sid) || WM_SNAP_NONE;
    const reqMode = (mode === WM_SNAP_MAX && prev === WM_SNAP_MAX) ? WM_SNAP_NONE : mode;
    let hx = null, hy = null, evUs = null;
    if (ev && typeof ev === 'object' && Number.isFinite(ev.x) && Number.isFinite(ev.y) && Number.isFinite(ev.evUs)) {
      hx = Math.floor(ev.x); hy = Math.floor(ev.y); evUs = Math.max(1, Math.floor(ev.evUs));
    } else if (typeof this.shim.getWindows === 'function') {
      const ws = this.shim.getWindows();
      const win = ws?.ok ? (ws.windows || []).find((w) => w.sid === sid && w.kind === 0) : null;
      if (win) {
        hx = Math.floor(win.x + 8);
        hy = Math.floor((win.title_y !== undefined ? win.title_y : win.y - 28) + 12);
        const kNow = Math.max(1, this.shim.kernel?._lastNowMs || this.shim._lastHostNowMs || 1000);
        evUs = Math.floor(kNow * 1000);
      }
    }
    if (hx === null || hy === null || evUs === null) {
      return { ok: false, code: 'ERR_ARG', detail: 'snap requires presented target hit coordinates' };
    }
    const r = this._execCtrl('ui_wm_snap', [sid, reqMode, hx, hy, evUs]);
    if (r && r.ok) {
      this.lastSnapModes.set(sid, reqMode);
      if (typeof this.shim._presentKernelFrame === 'function') this.shim._presentKernelFrame(r);
    }
    return r;
  }

  // Authoritative TCB work-area change & sub-minimum "Viewport too small" suspend/restore.
  applyWorkArea(fbW, fbH, dockH = 0) {
    const r = this._execCtrl('ui_wm_work_area', [Math.floor(fbW), Math.floor(fbH), Math.floor(dockH)]);
    if (r && r.ok) {
      r.viewport_suspended = Boolean(r.viewport_suspended);
      this.viewportSuspended = r.viewport_suspended;
      this._updateViewportBanner();
      if (!r.viewport_suspended && typeof this.shim._presentKernelFrame === 'function') this.shim._presentKernelFrame(r);
    }
    return r;
  }

  // Route a normalized pointer record through kernel-owned ingress queue & q_seq dispatch.
  routePointer(rec, sid = 0, mode = 1) {
    const kind = ptrKindCode(rec?.kind);
    if (!kind) return { ok: false, code: 'ERR_ARG', detail: 'unknown pointer event kind' };
    const pid = Number.isInteger(rec.pointerId) ? rec.pointerId : 1;
    const ptype = ptrTypeCode(rec.pointerType);
    const rawBtn = Number.isInteger(rec.button) ? rec.button : 0;
    const x = Math.floor(rec.x ?? 0);
    const y = Math.floor(rec.y ?? 0);
    const evUs = Math.max(1, Math.floor((rec.t ?? 1) * 1000));
    const ing = this._execCtrl('ui_ptr_ingress', [kind, pid, ptype, rawBtn, x, y, evUs]);
    if (!ing || !ing.ok) return ing;
    const evs = Array.isArray(ing.events) ? ing.events : [];
    const dispatched = [];
    for (const ev of evs) {
      const dr = this._execCtrl('ui_ptr_dispatch', [ev.q_seq, sid, mode]);
      dispatched.push(dr);
    }
    return { ok: true, ingress: ing, dispatched };
  }

  // Drain pointer retirement table using kernel-derived queue frontier.
  drainPointerQueue() {
    return this._execCtrl('ui_ptr_drain', []);
  }

  // Capability Clipboard app helpers routed strictly via authenticated Principal endpoint!
  clipWrite(epOrDom, payload, gestureTok, surfHandle = 0) {
    return this._execApp(epOrDom, 'ui_clip_write', [String(payload), gestureTok, surfHandle]);
  }

  clipRead(epOrDom, mode = 0) {
    return this._execApp(epOrDom, 'ui_clip_read', [mode]);
  }

  // TCB Paste modal prompt (uniform zero-oracle reply: {ok, overlay_opened, ptr_fence_gen}).
  clipPastePrompt(dstDom = 0, dstGen = 0) {
    return this._execCtrl('ui_clip_paste_prompt', [dstDom, dstGen]);
  }

  // Record genuine TCB Paste modal presentation timestamp (starts 400 ms Root 6 exposure clock).
  clipPastePresent() {
    return this._execCtrl('ui_clip_paste_present', []);
  }

  // TCB Paste confirmation / cancellation (explicit boolean; defaults to DENY; strict Root 18 burn).
  clipGrantMint(confirm = false) {
    return this._execCtrl('ui_clip_grant_mint', [Boolean(confirm)]);
  }

  // Record genuine TCB AlienStore consent modal presentation timestamp (starts 400 ms Root 6 clock).
  storePresent() {
    return this._execCtrl('ui_store_present', []);
  }

  // Strictly lazy AlienStore verifier bridge (0 cold fetches until first Store action!).
  ensureStoreBridge(opts = {}) {
    if (!this.storeBridge) {
      const man = this.shim?.manifest || {};
      const pv = man.pkg_verify || {};
      this.storeBridge = new DesktopStoreBridge({
        wasmUrl: opts.wasmUrl || (pv.file ? `./${pv.file}` : './alien_pkg_verify.wasm'),
        expectedWasmSha256: opts.expectedWasmSha256 || pv.cid || '',
        loadWasmBytes: opts.loadWasmBytes || this.opts.loadVerifierWasmBytes || null,
        fetchImpl: opts.fetchImpl || this.opts.fetchImpl || null,
      });
    }
    return this.storeBridge;
  }

  // Stage manifest + wasm bytes (automatically chunking via ui_store_chunk when > 128 KiB raw, up to 2 MiB).
  stageWireBytes(manifestBytes, wasmBytes, report) {
    const total = manifestBytes.byteLength + wasmBytes.byteLength;
    if (total > MAX_STAGE_BYTES) return { ok: false, code: 'ERR_LIMIT', detail: 'exceeds 2 MiB AOSPKG2 bound' };
    if (total <= CHUNK_RAW_BYTES) {
      return this._execCtrl('ui_store_stage', [], {
        manifest_hex: bytesToHex(manifestBytes),
        wasm_hex: bytesToHex(wasmBytes),
        report,
      });
    }
    const rst = this._execCtrl('ui_store_chunk', ['reset']);
    if (!rst || !rst.ok) return rst;
    for (const [kind, buf] of [['manifest', manifestBytes], ['wasm', wasmBytes]]) {
      for (let off = 0; off < buf.byteLength; off += CHUNK_RAW_BYTES) {
        const slice = buf.subarray(off, Math.min(buf.byteLength, off + CHUNK_RAW_BYTES));
        const cr = this._execCtrl('ui_store_chunk', [], { kind, chunk_hex: bytesToHex(slice) });
        if (!cr || !cr.ok) return cr;
      }
    }
    return this._execCtrl('ui_store_stage', [], { manifest_hex: '', wasm_hex: '', report });
  }

  // Full lazy hybrid-verified AlienStore install pipeline (verify -> stage -> explicit consent -> commit -> real worker -> finalize).
  async installPackageBytes(rawPkgBytes, anchorObjOrStr, opts = {}) {
    let pkgBytes;
    try {
      pkgBytes = copyPrivateBytes(rawPkgBytes, MAX_STAGE_BYTES);
    } catch (e) {
      return { ok: false, stage: 'wire', code: e?.code || 'ERR_ARG', detail: String(e?.message || e) };
    }
    const bridge = this.ensureStoreBridge(opts);
    const report = await bridge.verifyPackageBytes(pkgBytes, anchorObjOrStr);
    if (!report || !report.ok) {
      return { ok: false, stage: 'verify', code: report?.code || 'ERR_VERIFY', report };
    }
    const wire = splitAospkg2Wire(pkgBytes);
    if (!wire.ok) return { ok: false, stage: 'wire', code: wire.code, detail: wire.detail };
    const stg = this.stageWireBytes(wire.manifestBytes, wire.wasmBytes, report);
    if (!stg || !stg.ok) return { ok: false, stage: 'stage', code: stg?.code || 'ERR_PERM', res: stg };
    if (opts.skipPresent !== true && (typeof opts.confirmFn === 'function' || !this._dom)) {
      const pr = this.storePresent();
      if (!pr || !pr.ok) return { ok: false, stage: 'present', code: pr?.code || 'ERR_STATE', res: pr };
    }
    // Never auto-confirm: require explicit caller confirmFn or interactive TCB modal, defaulting to DENY!
    const allow = typeof opts.confirmFn === 'function'
      ? Boolean(await opts.confirmFn(report, stg))
      : (this._dom ? await this._promptStoreConfirm(report, stg) : false);
    const dec = this._execCtrl('ui_store_consent_decide', [allow, 1]);
    if (!dec || !dec.ok || !dec.decided) {
      return { ok: false, stage: 'consent', code: dec?.code || 'ERR_PERM', res: dec };
    }
    const com = this._execCtrl('ui_store_commit', [stg.op_id, stg.reserved_dom]);
    if (!com || !com.ok) return { ok: false, stage: 'commit', code: com?.code || 'ERR_STALE', res: com };
    if (typeof opts.launchWorker !== 'function') {
      return { ok: false, stage: 'worker', code: 'ERR_WASM_ABI', detail: 'validated launchWorker required before finalize' };
    }
    const tok = com.launch_token;
    const workerRes = await opts.launchWorker(wire.wasmBytes, tok, report);
    if (!workerRes || !workerRes.ok) {
      return { ok: false, stage: 'worker', code: workerRes?.code || 'ERR_WASM_ABI', worker: workerRes };
    }
    const fin = this._execCtrl('ui_store_relaunch', [
      'finalize', tok.token_id, report.wasm_sha256,
      tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen,
    ]);
    if (!fin || !fin.ok) {
      if (workerRes.worker && typeof workerRes.worker.terminate === 'function') { try { workerRes.worker.terminate(); } catch (_) {} }
      return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
    }
    if (workerRes.worker) this.storeWorkers.set(report.app_id, workerRes.worker);
    this.storeWasmCache.set(report.app_id, copyPrivateBytes(wire.wasmBytes));
    return { ok: true, report, staged: stg, committed: com, published: fin, worker: workerRes };
  }

  // Default lazy verified TC1 Store Worker launcher (validates Wasm 1.0 TC1 ABI before spawn/instantiation).
  async _launchVerifiedStoreWorker(wasmBytes, tok) {
    const clean = copyPrivateBytes(wasmBytes);
    const abi = validateWorkerWasmSchema(clean, { requireStoreAbi: true, maxPages: 64 });
    if (!abi || !abi.ok) return { ok: false, code: 'ERR_WASM_ABI', detail: abi?.detail || 'invalid TC1 store wasm' };
    if (typeof Worker === 'function' && typeof Blob === 'function' && typeof URL !== 'undefined' && typeof URL.createObjectURL === 'function') {
      const src = `self.onmessage=async(e)=>{try{const{wasmBytes,memMin,memMax}=e.data;const mem=new WebAssembly.Memory({initial:memMin,maximum:memMax});const{instance}=await WebAssembly.instantiate(wasmBytes,{env:{memory:mem,port_exec:()=>0n,port_read:()=>0n,port_wait:()=>0n}});const rc=Number(instance.exports.alien_lib_init());const out=Number(instance.exports.worker_step(400n,260n));self.postMessage({ok:rc===0,out});}catch(err){self.postMessage({ok:false,detail:String(err?.message||err)});}};`;
      const url = URL.createObjectURL(new Blob([src], { type: 'text/javascript' }));
      try {
        const w = new Worker(url);
        const ready = await new Promise((resolve) => {
          const timer = setTimeout(() => resolve({ ok: false, code: 'ERR_TIMEOUT' }), 4000);
          w.onmessage = (ev) => { clearTimeout(timer); resolve(ev.data || { ok: false }); };
          w.onerror = () => { clearTimeout(timer); resolve({ ok: false, code: 'ERR_WASM_ABI' }); };
          w.postMessage({ wasmBytes: clean, memMin: abi.memMin, memMax: abi.memMax });
        });
        if (!ready || !ready.ok) { try { w.terminate(); } catch (_) {} return { ok: false, code: ready?.code || 'ERR_WASM_ABI' }; }
        return { ok: true, token_id: tok.token_id, worker: w, out: ready.out };
      } finally { URL.revokeObjectURL(url); }
    }
    const mem = new WebAssembly.Memory({ initial: abi.memMin, maximum: abi.memMax });
    const { instance } = await WebAssembly.instantiate(clean, {
      env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n },
    });
    if (Number(instance.exports.alien_lib_init()) !== 0) return { ok: false, code: 'ERR_WASM_ABI' };
    const out = Number(instance.exports.worker_step(400n, 260n));
    return { ok: true, token_id: tok.token_id, out, worker: { terminate: () => {} } };
  }

  relaunchStoreApp(appId) {
    return this._execCtrl('ui_store_relaunch', [appId]);
  }

  // Full relaunch flow: mint token -> SHA-256 verify bytes -> boot verified TC1 Worker -> finalize full 6-field launch tuple.
  async relaunchAndBootStoreApp(appId, opts = {}) {
    if (this._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
    const rel = this.relaunchStoreApp(appId);
    if (!rel || !rel.ok || !rel.launch_token) return { ok: false, stage: 'relaunch', code: rel?.code || 'ERR_STATE', res: rel };
    const tok = rel.launch_token;
    if (typeof tok.wasm_sha256 !== 'string' || !HEX64_RE.test(tok.wasm_sha256)) {
      return { ok: false, stage: 'verify', code: 'ERR_INTEGRITY', detail: 'invalid token wasm_sha256' };
    }
    let wasmBytes = this.storeWasmCache.get(appId) || null;
    if (!wasmBytes && typeof opts.loadAppWasmBytes === 'function') wasmBytes = await opts.loadAppWasmBytes(appId);
    if (!wasmBytes && typeof fetch === 'function') {
      const sd = this.shim?.manifest?.store_demo || {};
      const resp = await fetch(`./${sd.wasm_file || 'alien_calc.wasm'}`);
      if (resp.ok) wasmBytes = new Uint8Array(await resp.arrayBuffer());
    }
    if (this._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
    if (!wasmBytes) return { ok: false, stage: 'worker', code: 'ERR_STATE', detail: 'app wasm bytes unavailable' };
    let cleanBytes;
    try {
      cleanBytes = copyPrivateBytes(wasmBytes, MAX_STAGE_BYTES);
    } catch (e) {
      return { ok: false, stage: 'verify', code: e?.code || 'ERR_ARG', detail: String(e?.message || e) };
    }
    const actualSha = await sha256Hex(cleanBytes);
    if (this._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
    if (actualSha !== tok.wasm_sha256) {
      return { ok: false, stage: 'verify', code: 'ERR_INTEGRITY', detail: 'relaunched store wasm SHA-256 mismatch' };
    }
    const launchFn = typeof opts.launchWorker === 'function' ? opts.launchWorker : (wb, t) => this._launchVerifiedStoreWorker(wb, t);
    const wres = await launchFn(cleanBytes, tok);
    if (this._isFenced()) {
      if (wres?.worker && typeof wres.worker.terminate === 'function') { try { wres.worker.terminate(); } catch (_) {} }
      return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
    }
    if (!wres || !wres.ok) return { ok: false, stage: 'worker', code: wres?.code || 'ERR_WASM_ABI', worker: wres };
    const fin = this._execCtrl('ui_store_relaunch', [
      'finalize', tok.token_id, actualSha,
      tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen,
    ]);
    if (!fin || !fin.ok) {
      if (wres.worker && typeof wres.worker.terminate === 'function') { try { wres.worker.terminate(); } catch (_) {} }
      return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
    }
    if (wres.worker) this.storeWorkers.set(appId, wres.worker);
    this.storeWasmCache.set(appId, cleanBytes);
    return { ok: true, relaunch: rel, published: fin, worker: wres };
  }

  uninstallStoreApp(appId) {
    const r = this._execCtrl('ui_store_uninstall', [appId]);
    if (r && r.ok) {
      const w = this.storeWorkers.get(appId);
      if (w && typeof w.terminate === 'function') { try { w.terminate(); } catch (_) {} }
      this.storeWorkers.delete(appId);
      this.storeWasmCache.delete(appId);
    }
    return r;
  }

  listStoreApps() {
    return this._execCtrl('ui_store_list', []);
  }

  // Terminate and clear all Store Workers, retire media slots/ADSP, and hide V2 overlays on lock/SAK/watchdog/teardown fence.
  onLockFence() {
    for (const w of this.storeWorkers.values()) {
      if (w && typeof w.terminate === 'function') { try { w.terminate(); } catch (_) {} }
    }
    this.storeWorkers.clear();
    if (this._pendingStoreConfirmResolve) {
      const res = this._pendingStoreConfirmResolve;
      this._pendingStoreConfirmResolve = null;
      try { res(false); } catch (_) {}
    }
    this._lastAdspMeter = null;
    this.adspObserver?.disconnect();
    this._clearTermState();
    void this.cameraSlot.handleDisposition('lock_fence');
    void this.micSlot.handleDisposition('lock_fence');
    this._syncAudioMonitorUi();
    this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1;
    if (this._wirelessPanel) this._wirelessPanel.hidden = true;
    if (this._dom) {
      if (this._dom.drawer) this._dom.drawer.hidden = true;
      if (this._dom.audioPanel) this._dom.audioPanel.hidden = true;
      if (this._dom.wirelessPanel) this._dom.wirelessPanel.hidden = true;
      if (this._dom.termPanel) this._dom.termPanel.hidden = true;
      if (this._dom.btnAudio) this._dom.btnAudio.setAttribute('aria-expanded', 'false');
      if (this._dom.btnWireless) this._dom.btnWireless.setAttribute('aria-expanded', 'false');
    }
  }

  // Strictly lazy-loaded Wireless Control Panel (zero cold-boot module import or Wasm fetch).
  // Guards against lock-fence / close cancellation races across async dynamic import and Wasm preload.
  async openWirelessPanel(opts = {}) {
    if (opts.allowWhenLocked !== true && this._isFenced()) {
      return { ok: false, code: 'ERR_LOCKED' };
    }
    const seq = (this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1);
    const panel = opts.container || this._dom?.wirelessPanel || null;
    try {
      if (!this._wirelessMod) {
        this._wirelessMod = await import('./desktop_wireless_bridge.mjs');
      }
      if (seq !== this._wirelessOpenSeq || (opts.allowWhenLocked !== true && this._isFenced())) {
        return { ok: false, code: 'ERR_CANCELLED' };
      }
      if (!this.wirelessBridge) {
        this.wirelessBridge = new this._wirelessMod.AlienWirelessBridge({
          wasmUrl: opts.wasmUrl || this.opts.wirelessWasmUrl || './wireless_lab.wasm',
          fetchFn: opts.fetchFn || this.opts.fetchImpl || undefined,
        });
      }
      if (panel && (!this._wirelessMounted || this._wirelessPanel !== panel)) {
        while (panel.firstChild) panel.removeChild(panel.firstChild);
        panel.textContent = '';
        this._mountWirelessControlPanel(panel, this._wirelessMod);
        this._wirelessMounted = true;
      }
      this._wirelessPanel = panel;
      if (this._dom?.drawer) this._dom.drawer.hidden = true;
      if (panel) panel.hidden = false;
      if (this._dom?.btnWireless) this._dom.btnWireless.setAttribute('aria-expanded', 'true');
      if (opts.preloadWasm === true) {
        await this.wirelessBridge.ensureLoaded();
        const fenced = opts.allowWhenLocked !== true && this._isFenced();
        if (seq !== this._wirelessOpenSeq || fenced) {
          if (fenced) {
            if (panel) panel.hidden = true;
            if (this._dom?.btnWireless) this._dom.btnWireless.setAttribute('aria-expanded', 'false');
          }
          return { ok: false, code: 'ERR_CANCELLED' };
        }
      }
      this._syncWirelessUi();
      return { ok: true, bridge: this.wirelessBridge, loaded: this.wirelessBridge.loaded, mounted: this._wirelessMounted };
    } catch (err) {
      if (panel && seq === this._wirelessOpenSeq && (opts.allowWhenLocked === true || !this._isFenced())) {
        panel.hidden = false;
        const msg = `Wireless panel failed to load: ${err?.message || err}`;
        if (this._wirelessMounted && this._wirelessPanel === panel && this._wirelessUi?.labStatus) {
          this._wirelessUi.labStatus.textContent = msg;
        } else {
          this._wirelessMounted = false;
          this._wirelessUi = null;
          panel.textContent = msg;
        }
      }
      return { ok: false, code: 'ERR_LOAD', error: String(err?.message || err) };
    }
  }

  closeWirelessPanel() {
    this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1;
    if (this._wirelessPanel) this._wirelessPanel.hidden = true;
    if (this._dom?.wirelessPanel) this._dom.wirelessPanel.hidden = true;
    if (this._dom?.btnWireless) this._dom.btnWireless.setAttribute('aria-expanded', 'false');
  }

  _syncWirelessUi() {
    if (!this._wirelessUi) return;
    const dead = Boolean(this.wirelessBridge && this.wirelessBridge.isRfkillLatched());
    const { badge, cardStates, btnAll } = this._wirelessUi;
    if (badge) {
      badge.textContent = dead ? 'RFKILL: GATE_DEAD' : 'RFKILL: CLEAR';
      badge.className = dead ? 'wl-badge wl-badge-dead' : 'wl-badge wl-badge-clear';
    }
    for (const st of cardStates) {
      st.textContent = dead ? 'GATE_DEAD' : 'READY';
      st.className = dead ? 'wl-card-state wl-card-state-dead' : 'wl-card-state';
    }
    if (btnAll) {
      btnAll.disabled = dead || this._wirelessRunning;
      if (dead) btnAll.textContent = 'RFKILL Latched (GATE_DEAD until reboot)';
    }
  }

  _mountWirelessControlPanel(panel, mod) {
    const doc = panel.ownerDocument || this._dom?.doc || globalThis.document;
    const hdr = el(doc, 'div', null, 'wl-header');
    hdr.appendChild(el(doc, 'span', 'Wireless Control (v3+v4)', 'wl-title'));
    const hdrRight = el(doc, 'div', null, 'wl-hdr-right');
    const badge = el(doc, 'span', 'RFKILL: CLEAR', 'wl-badge wl-badge-clear');
    const btnClose = el(doc, 'button', 'Close', 'lab-close-btn');
    btnClose.type = 'button';
    btnClose.addEventListener('click', () => this.closeWirelessPanel());
    hdrRight.appendChild(badge);
    hdrRight.appendChild(btnClose);
    hdr.appendChild(hdrRight);

    const radios = [
      ['Wi-Fi', 'WPA3-SAE / FT-SAE / OWE'],
      ['BLE 5.x', '4-Slot LESC + Vault Bond'],
      ['802.15.4', '6LoWPAN Mesh'],
      ['WWAN', 'MBIM NTB32 + Failover'],
    ];
    const grid = el(doc, 'div', null, 'wl-grid');
    const cardStates = [];
    for (const [name, sub] of radios) {
      const card = el(doc, 'div', null, 'wl-card');
      card.appendChild(el(doc, 'div', name, 'wl-card-name'));
      card.appendChild(el(doc, 'div', sub, 'wl-card-sub'));
      const st = el(doc, 'div', 'READY', 'wl-card-state');
      card.appendChild(st);
      cardStates.push(st);
      grid.appendChild(card);
    }

    const actions = el(doc, 'div', null, 'wl-actions');
    const btnAll = el(doc, 'button', 'Run All 8 Scenarios (v3+v4)', 'lab-btn lab-btn-primary wl-run-all-btn');
    btnAll.type = 'button';
    actions.appendChild(btnAll);

    const labHost = el(doc, 'div', null, 'wl-lab-host');
    const labWrap = mod.mountWirelessLabPanel(labHost, this.wirelessBridge, {
      isFenced: () => this._isFenced(),
      onUpdate: () => this._syncWirelessUi(),
    });
    const labStatus = labWrap?.firstChild || null;
    const labPre = labWrap?.lastChild || null;

    btnAll.addEventListener('click', async () => {
      if (this._isFenced() || this._wirelessRunning) return;
      const runSeq = this._wirelessOpenSeq;
      this._wirelessRunning = true;
      btnAll.disabled = true;
      try {
        const results = [];
        for (const s of mod.WIRELESS_SCENARIOS) {
          if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
          const r = await this.wirelessBridge.runScenario(s.id, 0);
          results.push({ id: s.id, label: s.label, ok: r.ok });
        }
        if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
        const rf = await this.wirelessBridge.latchRfkill();
        if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
        results.push({ id: 4, label: 'Terminal RFKILL Kill-Switch', ok: rf.ok, rfkillLatched: rf.rfkillLatched });
        const passed = results.filter((x) => x.ok).length;
        if (labStatus) labStatus.textContent = `Suite: ${passed}/8 PASS | RFKILL=${rf.rfkillLatched ? 'GATE_DEAD' : 'CLEAR'}`;
        if (labPre) labPre.textContent = JSON.stringify({ passed, total: results.length, results }, null, 2);
      } catch (err) {
        if (!this._isFenced() && runSeq === this._wirelessOpenSeq && labStatus) {
          labStatus.textContent = `Suite error: ${err?.message || err}`;
        }
      } finally {
        this._wirelessRunning = false;
        this._syncWirelessUi();
      }
    });

    panel.appendChild(hdr);
    panel.appendChild(grid);
    panel.appendChild(actions);
    panel.appendChild(labHost);
    this._wirelessUi = { badge, cardStates, labHost, labStatus, btnAll };
  }

  _clearDrawer() {
    if (!this._dom || !this._dom.drawer) return;
    while (this._dom.drawer.firstChild) this._dom.drawer.removeChild(this._dom.drawer.firstChild);
  }

  _openPasteModal() {
    if (this._isFenced()) return { ok: false, code: 'ERR_LOCKED' };
    this.shim?.tickHost?.();
    const pr = this.clipPastePrompt();
    if (!this._dom || !this._dom.drawer) return pr;
    const doc = this._dom.doc;
    this._clearDrawer();
    this._dom.drawer.hidden = false;
    this._dom.drawer.appendChild(el(doc, 'div', 'TCB Clipboard Paste Confirmation', 'v2-modal-title'));
    this._dom.drawer.appendChild(el(doc, 'div', 'Confirm one-shot paste into focused app? (Root 18 consent)', 'v2-modal-body'));
    const row = el(doc, 'div', null, 'v2-modal-actions');
    const btnOk = el(doc, 'button', 'Confirm Paste', 'v2-btn-confirm');
    const btnNo = el(doc, 'button', 'Cancel', 'v2-btn-cancel');
    btnOk.addEventListener('click', (ev) => {
      if (!this._isTrustedClick(ev) || this._isFenced()) return;
      this.shim?.tickHost?.();
      const mr = this.clipGrantMint(true);
      if (mr && mr.code === 'ERR_TOO_EARLY') return;
      this._dom.drawer.hidden = true;
    });
    btnNo.addEventListener('click', (ev) => {
      if (!this._isTrustedClick(ev)) return;
      this.shim?.tickHost?.();
      this.clipGrantMint(false);
      this._dom.drawer.hidden = true;
    });
    row.appendChild(btnOk);
    row.appendChild(btnNo);
    this._dom.drawer.appendChild(row);
    this.clipPastePresent();
    return pr;
  }

  _promptStoreConfirm(report, stg) {
    if (this._pendingStoreConfirmResolve) {
      const prev = this._pendingStoreConfirmResolve;
      this._pendingStoreConfirmResolve = null;
      try { prev(false); } catch (_) {}
    }
    return new Promise((resolve) => {
      const doc = this._dom?.doc;
      if (!doc || !this._dom?.drawer || this._isFenced()) { resolve(false); return; }
      let settled = false;
      const finish = (allow) => {
        if (settled) return;
        settled = true;
        if (this._pendingStoreConfirmResolve === finish) this._pendingStoreConfirmResolve = null;
        if (this._dom?.drawer) this._dom.drawer.hidden = true;
        resolve(allow);
      };
      this._pendingStoreConfirmResolve = finish;
      this._clearDrawer();
      this._dom.drawer.hidden = false;
      this._dom.drawer.appendChild(el(doc, 'div', `TCB Install Consent: ${report.app_name || report.app_id}`, 'v2-modal-title'));
      this._dom.drawer.appendChild(el(doc, 'div', `Domain #${stg.reserved_dom} | SVN ${report.app_svn} | TC1 Wasm Worker`, 'v2-modal-body'));
      const row = el(doc, 'div', null, 'v2-modal-actions');
      const btnOk = el(doc, 'button', 'Allow Install', 'v2-btn-confirm');
      const btnNo = el(doc, 'button', 'Deny', 'v2-btn-cancel');
      const pres = this.storePresent();
      const presMs = pres?.presented_ms || 0;
      btnOk.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        this.shim?.tickHost?.();
        const now = this.shim?.kernel?._lastNowMs || 0;
        if (presMs > 0 && now - presMs < 400) return;
        finish(true);
      });
      btnNo.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev)) return;
        this.shim?.tickHost?.();
        finish(false);
      });
      row.appendChild(btnOk);
      row.appendChild(btnNo);
      this._dom.drawer.appendChild(row);
    });
  }

  async _installCatalogDemoApp() {
    if (typeof fetch !== 'function' || this._isFenced()) return { ok: false, code: 'ERR_STATE' };
    const sd = this.shim?.manifest?.store_demo || {};
    const [pr, ar] = await Promise.all([
      fetch(`./${sd.pkg_file || 'alien_calc.aospkg2'}`),
      fetch(`./${sd.anchor_file || 'store_anchor.json'}`),
    ]);
    if (!pr.ok || !ar.ok || this._isFenced()) return { ok: false, code: 'ERR_STATE' };
    const pkgBytes = new Uint8Array(await pr.arrayBuffer());
    const ancText = await ar.text();
    const res = await this.installPackageBytes(pkgBytes, ancText, {
      launchWorker: (wb, tok) => this._launchVerifiedStoreWorker(wb, tok),
    });
    this.renderStoreCatalog();
    return res;
  }

  renderStoreCatalog() {
    if (!this._dom || !this._dom.drawer) return;
    const doc = this._dom.doc;
    const st = this.listStoreApps();
    const rows = (st && st.ok && st.rows) ? st.rows : {};
    const calc = rows['org.alien.calc'];
    const installed = Boolean(calc && calc.state === 2);
    this._clearDrawer();
    this._dom.drawer.appendChild(el(doc, 'div', 'AlienStore (Offline Hybrid AOSA1)', 'v2-modal-title'));
    const card = el(doc, 'div', null, 'v2-store-card');
    card.appendChild(el(doc, 'div', `AlienCalc (org.alien.calc) - ${installed ? (calc.live ? 'Running' : 'Installed') : 'Available'}`, 'v2-store-name'));
    const actions = el(doc, 'div', null, 'v2-modal-actions');
    if (!installed) {
      const btnInst = el(doc, 'button', 'Install AlienCalc', 'v2-btn-confirm');
      btnInst.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        if (typeof this.opts.onStoreInstallClick === 'function') this.opts.onStoreInstallClick('org.alien.calc');
        else this._installCatalogDemoApp().catch(() => {});
      });
      actions.appendChild(btnInst);
    } else {
      const btnRun = el(doc, 'button', 'Launch', 'v2-btn-confirm');
      btnRun.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        this.relaunchAndBootStoreApp('org.alien.calc').then(() => this.renderStoreCatalog()).catch(() => {});
      });
      const btnUn = el(doc, 'button', 'Uninstall', 'v2-btn-cancel');
      btnUn.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        this.uninstallStoreApp('org.alien.calc'); this.renderStoreCatalog();
      });
      actions.appendChild(btnRun);
      actions.appendChild(btnUn);
    }
    card.appendChild(actions);
    this._dom.drawer.appendChild(card);
  }

  bindDom(doc = globalThis.document) {
    if (!doc || typeof doc.getElementById !== 'function') return;
    const audioPanel = doc.getElementById('audio-monitor-panel');
    const wirelessPanel = doc.getElementById('wireless-control-panel');
    const termPanel = doc.getElementById('alien-term-panel');
    const btnTerm = doc.getElementById('btn-launch-term');
    const btnAudio = doc.getElementById('btn-audio-monitor');
    const btnWireless = doc.getElementById('btn-wireless-panel');
    let termOut = null;
    let termInput = null;
    if (termPanel && !termPanel.firstChild) {
      termPanel.appendChild(el(doc, 'div', 'AlienTerm (dom=4, --caps none)', 'v2-modal-title'));
      termOut = el(doc, 'div', null, 'v2-term-out');
      const row = el(doc, 'div', null, 'v2-term-row');
      const inp = doc.createElement('input');
      inp.type = 'text';
      inp.className = 'v2-term-input';
      inp.setAttribute('aria-label', 'AlienTerm command');
      inp.placeholder = 'help | whoami | eval (+ 20 22)';
      termInput = inp;
      const runBtn = el(doc, 'button', 'Run', 'v2-btn-confirm');
      const execInput = () => {
        const v = inp.value;
        inp.value = '';
        void this.runTermCommandAsync(v);
      };
      runBtn.addEventListener('click', execInput);
      inp.addEventListener('keydown', (ev) => { if (ev.key === 'Enter') execInput(); });
      row.appendChild(inp);
      row.appendChild(runBtn);
      termPanel.appendChild(termOut);
      termPanel.appendChild(row);
    }
    this._dom = {
      doc,
      banner: doc.getElementById('viewport-too-small-banner'),
      btnStore: doc.getElementById('btn-alien-store'),
      btnPaste: doc.getElementById('btn-tcb-paste'),
      btnTerm,
      btnAudio,
      btnWireless,
      drawer: doc.getElementById('v2-shell-drawer'),
      audioPanel,
      wirelessPanel,
      termPanel,
      termOut,
      termInput,
    };
    if (audioPanel && !this.audioMonitorUi) {
      this.audioMonitorUi = mountAudioMonitorPanel(audioPanel, {
        document: doc,
        initialState: { mode: this.micSlot.mode, slotState: this.micSlot.slotState, dspStatus: this._adspStatus, dspBanner: this._adspBanner },
        onToggleMode: (nextMode) => {
          this.micSlot.setMode(nextMode);
          this._syncAudioMonitorUi();
        },
      });
      const ctrlRow = el(doc, 'div', null, 'v2-modal-actions');
      const btnMicStart = el(doc, 'button', 'Start Mic', 'v2-btn-confirm');
      const btnMicStop = el(doc, 'button', 'Stop Mic', 'v2-btn-cancel');
      btnMicStart.addEventListener('click', () => {
        if (this.shim?.locked || this.shim?.halted || this.shim?.framedRo) return;
        const snap = this.queryKernelPermitSnapshot(SENSOR_MIC);
        if (snap.capGranted && snap.root15Ok && snap.permitValid === 1) {
          void this.startSensorSlot(SENSOR_MIC);
        } else {
          if (!this.shim.appWindows.has('alien-pic')) this.shim.launchApp('alien-pic');
          this.shim.openOverlay('consent_mic', 0);
        }
      });
      btnMicStop.addEventListener('click', () => { void this.stopSensorSlot(SENSOR_MIC, 'user_stop'); });
      ctrlRow.appendChild(btnMicStart);
      ctrlRow.appendChild(btnMicStop);
      audioPanel.appendChild(ctrlRow);
    }
    if (this._dom.btnPaste) {
      this._dom.btnPaste.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        this._openPasteModal();
      });
    }
    if (this._dom.btnStore && this._dom.drawer) {
      this._dom.btnStore.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        const show = this._dom.drawer.hidden;
        this._dom.drawer.hidden = !show;
        if (show) this.renderStoreCatalog();
      });
    }
    if (btnAudio && audioPanel) {
      btnAudio.addEventListener('click', () => {
        if (this.shim?.locked || this.shim?.halted || this.shim?.framedRo) return;
        const show = audioPanel.hidden;
        audioPanel.hidden = !show;
        btnAudio.setAttribute('aria-expanded', show ? 'true' : 'false');
        this._syncAudioMonitorUi();
      });
    }
    if (btnWireless && wirelessPanel) {
      btnWireless.addEventListener('click', () => {
        if (this._isFenced()) return;
        if (wirelessPanel.hidden) {
          this.openWirelessPanel().catch(() => {});
        } else {
          this.closeWirelessPanel();
        }
      });
    }
    if (btnTerm) {
      btnTerm.addEventListener('click', () => {
        if (this.shim?.locked || this.shim?.halted || this.shim?.framedRo) return;
        this.shim.launchApp('alien-term');
        if (termPanel) {
          termPanel.hidden = false;
          this._renderTermPanel();
        }
      });
    }
    if (typeof globalThis.addEventListener === 'function' && !this._winListeners) {
      const onHide = () => this.onPageHide();
      const onShow = (ev) => this.onPageShow(Boolean(ev?.persisted));
      globalThis.addEventListener('pagehide', onHide);
      globalThis.addEventListener('pageshow', onShow);
      this._winListeners = { onHide, onShow };
    }
    this._renderTermPanel();
    this._updateViewportBanner();
  }

  _updateViewportBanner() {
    if (this._dom && this._dom.banner) {
      this._dom.banner.hidden = !this.viewportSuspended;
    }
  }

  destroy() {
    if (this._winListeners && typeof globalThis.removeEventListener === 'function') {
      globalThis.removeEventListener('pagehide', this._winListeners.onHide);
      globalThis.removeEventListener('pageshow', this._winListeners.onShow);
      this._winListeners = null;
    }
    if (this.audioMonitorUi) { this.audioMonitorUi.destroy(); this.audioMonitorUi = null; }
    this.onLockFence();
    this.storeWasmCache.clear();
    if (this.storeBridge) { this.storeBridge.destroy(); this.storeBridge = null; }
  }
}

export function createV2Shell(shim, opts = {}) {
  return new DesktopV2Shell(shim, opts);
}

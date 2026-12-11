// examples/alien_os/desktop/web/desktop_v2_shell.mjs -- AlienOS Desktop V2 Shell Host Controller
// (WM 2.0 authoritative TCB snap & work-area reclamp, kernel-queued stamped pointer dispatch,
// Capability Clipboard TCB Paste modal, and lazy SHA-256-pinned chunked AlienStore installer).
//
// Zero external dependencies; zero DOM HTML sinks (createElement/textContent only).

import { DesktopStoreBridge } from './desktop_store_bridge.mjs';
import {
  MediaSlotController, DesktopAdspObserver,
  SENSOR_CAMERA, SENSOR_MIC, SLOT_ACTIVE,
} from './desktop_media_bridge.mjs';
import { mountAudioMonitorPanel } from './desktop_audio_monitor_ui.mjs';
import {
  el,
  TERM_DEFAULT_LINES,
  evalTermSexp,
  evalTermWasmDirect,
  loadTermWasmBytes,
  evalTermIsolatedAsync,
  runTermCommandAsync,
  runTermCommand,
  renderTermPanel,
  mountTermPanelDom,
} from './desktop_v2_term.mjs';
import {
  splitAospkg2Wire,
  stageWireBytes,
  installPackageBytes,
  launchVerifiedStoreWorker,
  relaunchAndBootStoreApp,
  promptStoreConfirm,
  installCatalogDemoApp,
  renderStoreCatalog,
} from './desktop_v2_store_ui.mjs';

export { splitAospkg2Wire, evalTermSexp };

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
    this._termEpoch = (this._termEpoch || 0) + 1;
    if (this._termWorker) { try { this._termWorker.terminate(); } catch (_) {} this._termWorker = null; }
    this._termLines = [];
    if (this._dom?.termInput) this._dom.termInput.value = '';
    this._renderTermPanel();
  }

  onTermWindowClosed() {
    this._clearTermState();
    if (this._dom?.termPanel) this._dom.termPanel.hidden = true;
  }

  _evalTermWasmDirect(wasmBytes, expr) { return evalTermWasmDirect(wasmBytes, expr); }
  _loadTermWasmBytes(opts = {}) { return loadTermWasmBytes(this, opts); }
  evalTermIsolatedAsync(expr, opts = {}) { return evalTermIsolatedAsync(this, expr, opts); }
  runTermCommandAsync(rawCmd, opts = {}) { return runTermCommandAsync(this, rawCmd, opts); }
  runTermCommand(rawCmd, opts = {}) { return runTermCommand(this, rawCmd, opts); }
  _renderTermPanel() { renderTermPanel(this); }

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

  stageWireBytes(manifestBytes, wasmBytes, report) { return stageWireBytes(this, manifestBytes, wasmBytes, report); }
  installPackageBytes(rawPkgBytes, anchorObjOrStr, opts = {}) { return installPackageBytes(this, rawPkgBytes, anchorObjOrStr, opts); }
  _launchVerifiedStoreWorker(wasmBytes, tok) { return launchVerifiedStoreWorker(wasmBytes, tok); }
  relaunchStoreApp(appId) { return this._execCtrl('ui_store_relaunch', [appId]); }
  relaunchAndBootStoreApp(appId, opts = {}) { return relaunchAndBootStoreApp(this, appId, opts); }
  _promptStoreConfirm(report, stg) { return promptStoreConfirm(this, report, stg); }
  _installCatalogDemoApp() { return installCatalogDemoApp(this); }
  renderStoreCatalog() { renderStoreCatalog(this); }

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

  bindDom(doc = globalThis.document) {
    if (!doc || typeof doc.getElementById !== 'function') return;
    const audioPanel = doc.getElementById('audio-monitor-panel');
    const wirelessPanel = doc.getElementById('wireless-control-panel');
    const termPanel = doc.getElementById('alien-term-panel');
    const btnTerm = doc.getElementById('btn-launch-term');
    const btnAudio = doc.getElementById('btn-audio-monitor');
    const btnWireless = doc.getElementById('btn-wireless-panel');
    const { termOut, termInput } = mountTermPanelDom(doc, termPanel, (v) => { void this.runTermCommandAsync(v); });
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

// examples/alien_os/desktop/web/desktop_v2_shell.mjs -- AlienOS Desktop V2 Shell Host Controller
// (WM 2.0 snap & work-area reclamp, kernel-queued stamped pointer dispatch, Capability Clipboard,
// lazy SHA-256-pinned AlienStore installer, V2 Media slots + lazy ADSP, and lazy Wireless panel).

import { DesktopStoreBridge } from './desktop_store_bridge.mjs';
import { MediaSlotController, DesktopAdspObserver, SENSOR_CAMERA, SENSOR_MIC, SLOT_ACTIVE } from './desktop_media_bridge.mjs';
import { mountAudioMonitorPanel } from './desktop_audio_monitor_ui.mjs';
import {
  el, TERM_DEFAULT_LINES, evalTermSexp, evalTermWasmDirect, loadTermWasmBytes,
  evalTermIsolatedAsync, runTermCommandAsync, runTermCommand, renderTermPanel, mountTermPanelDom,
} from './desktop_v2_term.mjs';
import {
  splitAospkg2Wire, stageWireBytes, installPackageBytes, launchVerifiedStoreWorker,
  relaunchAndBootStoreApp, promptStoreConfirm, installCatalogDemoApp, renderStoreCatalog,
} from './desktop_v2_store_ui.mjs';

export { splitAospkg2Wire, evalTermSexp };

export const WM_SNAP_NONE = 0, WM_SNAP_LEFT = 1, WM_SNAP_RIGHT = 2, WM_SNAP_MAX = 3;
export const WM_PTR_MOUSE = 0, WM_PTR_TOUCH = 1, WM_PTR_PEN = 2;
export const WM_EV_DOWN = 1, WM_EV_MOVE = 2, WM_EV_UP = 3, WM_EV_CANCEL = 4, WM_EV_RETIRE = 5;
export const WORKLET_SHA256_PIN = '42211d609e815d62739c2170140a1105a6b8a295086980b17644b5b10f9525a9';

const DOM_TO_EP = { 3: 'alien-files', 4: 'alien-term', 5: 'alien-browser', 6: 'alien-pic', 11: 'sec-inspector' };
const PTR_KIND = Object.assign(Object.create(null), {
  'PTR-DOWN': WM_EV_DOWN, 'PTR-MOVE': WM_EV_MOVE, 'PTR-UP': WM_EV_UP, 'PTR-CANCEL': WM_EV_CANCEL, 'PTR-RETIRE': WM_EV_RETIRE,
});
const ptrTypeCode = (p) => (p === 'touch' ? WM_PTR_TOUCH : p === 'pen' ? WM_PTR_PEN : WM_PTR_MOUSE);

export class DesktopV2Shell {
  constructor(shim, opts = {}) {
    this.shim = shim;
    this.opts = opts;
    this.storeBridge = null;
    this.adspObserver = null;
    this.wirelessBridge = null;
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
      const m = this.shim?.manifest;
      const mp = m?.worklet_sha256 || m?.assets_sha256?.['desktop_worklet.mjs'] || m?.web_digests?.['desktop_worklet.mjs'] || '';
      return mp && mp !== WORKLET_SHA256_PIN ? '' : WORKLET_SHA256_PIN;
    };
    const commonMediaOpts = (sensorId) => ({
      mode: opts.mediaMode === 'live' ? 'live' : 'fixture',
      capGranted: false,
      expectedWorkletSha256: workletPin(),
      fetchFn: opts.fetchImpl || undefined,
      nowMs: opts.nowMs || (() => this.shim?.kernel?._lastNowMs || Date.now()),
      getRoot15Ok: () => Boolean(typeof opts.getRoot15Ok === 'function' ? opts.getRoot15Ok(sensorId) : this.queryKernelPermitSnapshot(sensorId).root15Ok),
      getPermitState: () => (typeof opts.getPermitState === 'function' ? opts.getPermitState(sensorId) : this.queryKernelPermitSnapshot(sensorId)),
      onAuthOn: () => { this._execCtrl('host_media_slot_report', [], { kind: 'on', sensor: sensorId }); this._syncAudioMonitorUi(); },
      onAuthOff: () => { this._lastAdspMeter = null; this._execCtrl('host_media_slot_report', [], { kind: 'off', sensor: sensorId }); this._syncAudioMonitorUi(); },
      onQuarantine: () => { this._lastAdspMeter = null; this._execCtrl('host_media_slot_report', [], { kind: 'quarantine', sensor: sensorId }); this._syncAudioMonitorUi(); },
    });
    this.cameraSlot = new MediaSlotController(SENSOR_CAMERA, commonMediaOpts(SENSOR_CAMERA));
    this.micSlot = new MediaSlotController(SENSOR_MIC, commonMediaOpts(SENSOR_MIC));
  }

  _measureViewQualified() {
    const s = this.shim;
    if (!s) return false;
    if (typeof s.measureViewFn === 'function') { try { return s.measureViewFn()?.qualified === true; } catch (_) { return false; } }
    return s.input?.lastView?.qualified === true;
  }

  queryKernelPermitSnapshot(sensorId) {
    const s = this.shim, viewQual = this._measureViewQualified() ? 1 : 0;
    const unlocked = s && !s.halted && !s.framedRo && !s.locked ? 1 : 0;
    const snap = this._execCtrl('host_media_permit_snapshot', [], { sensor: sensorId, view_qualified: viewQual === 1 });
    if (!snap || !snap.ok) {
      return {
        unlocked: 0, framedRo: s?.framedRo ? 1 : 0, quarantined: 1, capGranted: false, root15Ok: false,
        permitSeqlockOk: 0, permitValid: 0, permitBoot: 0, liveBoot: 0, permitSensor: 0, reqSensor: sensorId,
        permitSess: 0, liveSess: 0, permitSessEp: 0, liveSessEp: 0, permitDispEp: 0, liveDispEp: 0,
        permitRevGen: 0, liveRevGen: 0, permitPowerEp: 0, livePowerEp: 0, permitExpiresMs: 0, viewQualified: 0,
      };
    }
    const capGranted = snap.cap_granted === true, root15Ok = snap.root15_ok === true && unlocked === 1 && viewQual === 1;
    const slot = sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot;
    if (slot && !capGranted) slot.capGranted = false;
    return {
      unlocked, framedRo: s?.framedRo ? 1 : 0, quarantined: s?.halted ? 1 : 0, capGranted, root15Ok,
      permitSeqlockOk: snap.permit_seqlock_ok === true ? 1 : 0, permitValid: snap.permit_valid === 1 ? 1 : 0,
      permitBoot: snap.permit_boot || 0, liveBoot: snap.live_boot || 0, permitSensor: snap.permit_sensor || 0, reqSensor: sensorId,
      permitSess: snap.permit_sess || 0, liveSess: snap.live_sess || 0, permitSessEp: snap.permit_sess_ep || 0, liveSessEp: snap.live_sess_ep || 0,
      permitDispEp: snap.permit_disp_ep || 0, liveDispEp: snap.live_disp_ep || 0, permitRevGen: snap.permit_rev_gen || 0, liveRevGen: snap.live_rev_gen || 0,
      permitPowerEp: snap.permit_power_ep || 0, livePowerEp: snap.live_power_ep || 0, permitExpiresMs: snap.permit_expires_ms || 0, viewQualified: viewQual,
    };
  }

  async startSensorSlot(sensorId, opts = {}) {
    const slot = sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot;
    const snap = this.queryKernelPermitSnapshot(sensorId);
    if (!snap.capGranted) return { ok: false, code: 'ERR_CAP_REVOKED', slotState: slot.slotState };
    if (!snap.root15Ok || snap.permitValid !== 1) return { ok: false, code: 'ERR_PERMIT', slotState: slot.slotState };
    slot.grantCap();
    const res = await slot.start(opts);
    const adsp = (sensorId === SENSOR_MIC && res?.ok && slot.slotState === SLOT_ACTIVE && opts.autoAttachAdsp !== false)
      ? await this.attachLazyAdsp(opts.adspOpts || {}) : null;
    this._syncAudioMonitorUi();
    return { ...res, adsp };
  }

  async stopSensorSlot(sensorId, cause = 'user_stop') {
    const res = await (sensorId === SENSOR_CAMERA ? this.cameraSlot : this.micSlot).handleDisposition(cause);
    this._syncAudioMonitorUi();
    return res;
  }

  selfInfo(epOrDom = 'alien-term') { return this._execApp(epOrDom, 'ui_self_info', []); }

  async attachLazyAdsp(opts = {}) {
    if (this.micSlot.slotState !== SLOT_ACTIVE) return { ok: false, code: 'ERR_NOT_ACTIVE', status: 'idle', banner: '' };
    const man = this.shim?.manifest || {};
    this.adspObserver = new DesktopAdspObserver({
      fetchFn: opts.fetchFn || this.opts.fetchImpl || ((u) => globalThis.fetch(u)),
      expectedProcessorSha256: opts.expectedProcessorSha256 || man.adsp_processor_sha256 || man.assets_sha256?.['desktop_adsp_processor.mjs'] || man.web_digests?.['desktop_adsp_processor.mjs'] || '',
      expectedWasmSha256: opts.expectedWasmSha256 || man.audio_dsp?.cid || '',
      processorPath: opts.processorPath || './desktop_adsp_processor.mjs',
      wasmPath: opts.wasmPath || `./${man.audio_dsp?.file || 'alien_audio_dsp.unshared.wasm'}`,
      AudioWorkletNodeCtor: opts.AudioWorkletNodeCtor, createBlobUrl: opts.createBlobUrl,
      readinessTimeoutMs: opts.readinessTimeoutMs ?? 2000,
      isMeterAllowed: () => this.micSlot.slotState === SLOT_ACTIVE && !this.shim?.locked && !this.shim?.halted,
      onMeter: (m) => { this._lastAdspMeter = m; this._syncAudioMonitorUi(); },
      onStatusChange: (st, ban) => { this._adspStatus = st; this._adspBanner = ban || ''; this._syncAudioMonitorUi(); },
    });
    const res = await this.micSlot.attachLazyAdsp(this.adspObserver);
    this._syncAudioMonitorUi();
    return res;
  }

  _syncAudioMonitorUi() {
    this.audioMonitorUi?.update({
      mode: this.micSlot.mode, slotState: this.micSlot.slotState, dspStatus: this._adspStatus,
      dspBanner: this._adspBanner, meter: this.micSlot.slotState === SLOT_ACTIVE ? this._lastAdspMeter : null,
    });
  }

  _suspendMedia(cause, disconnect = true) {
    this._lastAdspMeter = null;
    if (disconnect) this.adspObserver?.disconnect(); else this.adspObserver?.clearMeters();
    void this.cameraSlot.handleDisposition(cause);
    void this.micSlot.handleDisposition(cause);
    this._syncAudioMonitorUi();
  }

  onVisibilityChange(visible) { if (!visible) this._suspendMedia('visibilitychange_hidden', false); }
  onPageHide() { this._suspendMedia('pagehide', true); }
  onPageShow(persisted = false) { if (persisted) this._suspendMedia('pageshow_bfcache', true); }

  _clearTermState() {
    this._termEpoch = (this._termEpoch || 0) + 1;
    if (this._termWorker) { try { this._termWorker.terminate(); } catch (_) {} this._termWorker = null; }
    this._termLines = [];
    if (this._dom?.termInput) this._dom.termInput.value = '';
    this._renderTermPanel();
  }

  onTermWindowClosed() { this._clearTermState(); if (this._dom?.termPanel) this._dom.termPanel.hidden = true; }
  _evalTermWasmDirect(wasmBytes, expr) { return evalTermWasmDirect(wasmBytes, expr); }
  _loadTermWasmBytes(opts = {}) { return loadTermWasmBytes(this, opts); }
  evalTermIsolatedAsync(expr, opts = {}) { return evalTermIsolatedAsync(this, expr, opts); }
  runTermCommandAsync(rawCmd, opts = {}) { return runTermCommandAsync(this, rawCmd, opts); }
  runTermCommand(rawCmd, opts = {}) { return runTermCommand(this, rawCmd, opts); }
  _renderTermPanel() { renderTermPanel(this); }

  _isTrustedClick(ev) {
    if (ev?.isTrusted === true) return true;
    if (typeof this.shim?.input?.droppedUntrusted === 'number') this.shim.input.droppedUntrusted++;
    return false;
  }

  _isFenced() { return Boolean(!this.shim || this.shim.locked || this.shim.halted || this.shim.framedRo); }

  _execCtrl(op, args, extra = {}) {
    if (!this.shim?.kernel) return { ok: false, code: 'ERR_STATE', detail: 'no kernel' };
    const r = this.shim._guardKernel(() => this.shim.kernel.execHostCtrl({ op, args, ...extra }));
    if (r && typeof r === 'object') r.ok = Boolean(r.ok);
    return r;
  }

  _execApp(epOrDom, op, args) {
    if (!this.shim?.kernel) return { ok: false, code: 'ERR_STATE', detail: 'no kernel' };
    const ep = typeof epOrDom === 'string' ? epOrDom : DOM_TO_EP[epOrDom];
    if (!ep) return { ok: false, code: 'ERR_PERM', detail: 'unknown app endpoint' };
    const r = this.shim._guardKernel(() => this.shim._appExec(ep, op, args));
    if (r && r.status === 'OK') return { ok: true, ...(typeof r.result === 'object' && r.result ? r.result : (typeof r.payload === 'object' && r.payload ? r.payload : {})) };
    return { ok: false, code: r?.code || r?.status || 'ERR_PERM', detail: r?.detail || '' };
  }

  snapWindow(sid, side = 'left', ev = null) {
    if (this._isFenced()) return null;
    const mode = typeof side === 'number' ? side : (side === 'right' ? WM_SNAP_RIGHT : (side === 'max' || side === 'maximize') ? WM_SNAP_MAX : (side === 'none' || side === 'restore') ? WM_SNAP_NONE : WM_SNAP_LEFT);
    const reqMode = (mode === WM_SNAP_MAX && (this.lastSnapModes.get(sid) || WM_SNAP_NONE) === WM_SNAP_MAX) ? WM_SNAP_NONE : mode;
    let hx = null, hy = null, evUs = null;
    if (ev && typeof ev === 'object' && Number.isFinite(ev.x) && Number.isFinite(ev.y) && Number.isFinite(ev.evUs)) {
      hx = Math.floor(ev.x); hy = Math.floor(ev.y); evUs = Math.max(1, Math.floor(ev.evUs));
    } else if (typeof this.shim.getWindows === 'function') {
      const ws = this.shim.getWindows(), win = ws?.ok ? (ws.windows || []).find((w) => w.sid === sid && w.kind === 0) : null;
      if (win) {
        hx = Math.floor(win.x + 8); hy = Math.floor((win.title_y !== undefined ? win.title_y : win.y - 28) + 12);
        evUs = Math.floor(Math.max(1, this.shim.kernel?._lastNowMs || this.shim._lastHostNowMs || 1000) * 1000);
      }
    }
    if (hx === null || hy === null || evUs === null) return { ok: false, code: 'ERR_ARG', detail: 'snap requires presented target hit coordinates' };
    const r = this._execCtrl('ui_wm_snap', [sid, reqMode, hx, hy, evUs]);
    if (r?.ok) { this.lastSnapModes.set(sid, reqMode); this.shim._presentKernelFrame?.(r); }
    return r;
  }

  applyWorkArea(fbW, fbH, dockH = 0) {
    const r = this._execCtrl('ui_wm_work_area', [Math.floor(fbW), Math.floor(fbH), Math.floor(dockH)]);
    if (r?.ok) {
      r.viewport_suspended = Boolean(r.viewport_suspended);
      this.viewportSuspended = r.viewport_suspended;
      this._updateViewportBanner();
      if (!r.viewport_suspended) this.shim._presentKernelFrame?.(r);
    }
    return r;
  }

  routePointer(rec, sid = 0, mode = 1) {
    const kind = PTR_KIND[rec?.kind] || 0;
    if (!kind) return { ok: false, code: 'ERR_ARG', detail: 'unknown pointer event kind' };
    const ing = this._execCtrl('ui_ptr_ingress', [
      kind, Number.isInteger(rec.pointerId) ? rec.pointerId : 1, ptrTypeCode(rec.pointerType),
      Number.isInteger(rec.button) ? rec.button : 0, Math.floor(rec.x ?? 0), Math.floor(rec.y ?? 0), Math.max(1, Math.floor((rec.t ?? 1) * 1000)),
    ]);
    if (!ing?.ok) return ing;
    const dispatched = (Array.isArray(ing.events) ? ing.events : []).map((ev) => this._execCtrl('ui_ptr_dispatch', [ev.q_seq, sid, mode]));
    return { ok: true, ingress: ing, dispatched };
  }

  drainPointerQueue() { return this._execCtrl('ui_ptr_drain', []); }
  clipWrite(epOrDom, payload, gestureTok, surfHandle = 0) { return this._execApp(epOrDom, 'ui_clip_write', [String(payload), gestureTok, surfHandle]); }
  clipRead(epOrDom, mode = 0) { return this._execApp(epOrDom, 'ui_clip_read', [mode]); }
  clipPastePrompt(dstDom = 0, dstGen = 0) { return this._execCtrl('ui_clip_paste_prompt', [dstDom, dstGen]); }
  clipPastePresent() { return this._execCtrl('ui_clip_paste_present', []); }
  clipGrantMint(confirm = false) { return this._execCtrl('ui_clip_grant_mint', [Boolean(confirm)]); }
  storePresent() { return this._execCtrl('ui_store_present', []); }

  ensureStoreBridge(opts = {}) {
    if (!this.storeBridge) {
      const pv = this.shim?.manifest?.pkg_verify || {};
      this.storeBridge = new DesktopStoreBridge({
        wasmUrl: opts.wasmUrl || (pv.file ? `./${pv.file}` : './alien_pkg_verify.wasm'),
        expectedWasmSha256: opts.expectedWasmSha256 || pv.cid || '',
        loadWasmBytes: opts.loadWasmBytes || this.opts.loadVerifierWasmBytes || null,
        fetchImpl: opts.fetchImpl || this.opts.fetchImpl || null,
      });
    }
    return this.storeBridge;
  }

  stageWireBytes(m, w, r) { return stageWireBytes(this, m, w, r); }
  installPackageBytes(p, a, o = {}) { return installPackageBytes(this, p, a, o); }
  _launchVerifiedStoreWorker(w, t) { return launchVerifiedStoreWorker(w, t); }
  relaunchStoreApp(appId) { return this._execCtrl('ui_store_relaunch', [appId]); }
  relaunchAndBootStoreApp(appId, opts = {}) { return relaunchAndBootStoreApp(this, appId, opts); }
  _promptStoreConfirm(r, s) { return promptStoreConfirm(this, r, s); }
  _installCatalogDemoApp() { return installCatalogDemoApp(this); }
  renderStoreCatalog() { renderStoreCatalog(this); }
  listStoreApps() { return this._execCtrl('ui_store_list', []); }

  uninstallStoreApp(appId) {
    const r = this._execCtrl('ui_store_uninstall', [appId]);
    if (r?.ok) {
      const w = this.storeWorkers.get(appId);
      if (w?.terminate) { try { w.terminate(); } catch (_) {} }
      this.storeWorkers.delete(appId); this.storeWasmCache.delete(appId);
    }
    return r;
  }

  onLockFence() {
    for (const w of this.storeWorkers.values()) { if (w?.terminate) { try { w.terminate(); } catch (_) {} } }
    this.storeWorkers.clear();
    if (this._pendingStoreConfirmResolve) { const res = this._pendingStoreConfirmResolve; this._pendingStoreConfirmResolve = null; try { res(false); } catch (_) {} }
    this._clearTermState();
    this._suspendMedia('lock_fence', true);
    this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1;
    if (this._wirelessPanel) this._wirelessPanel.hidden = true;
    if (this._dom) {
      for (const k of ['drawer', 'audioPanel', 'wirelessPanel', 'termPanel']) if (this._dom[k]) this._dom[k].hidden = true;
      for (const k of ['btnAudio', 'btnWireless']) this._dom[k]?.setAttribute('aria-expanded', 'false');
    }
  }

  async openWirelessPanel(opts = {}) {
    if (opts.allowWhenLocked !== true && this._isFenced()) return { ok: false, code: 'ERR_LOCKED' };
    const seq = (this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1);
    const panel = opts.container || this._dom?.wirelessPanel || null;
    try {
      if (!this._wirelessMod) this._wirelessMod = await import('./desktop_wireless_bridge.mjs');
      if (seq !== this._wirelessOpenSeq || (opts.allowWhenLocked !== true && this._isFenced())) return { ok: false, code: 'ERR_CANCELLED' };
      if (!this.wirelessBridge) {
        this.wirelessBridge = new this._wirelessMod.AlienWirelessBridge({
          wasmUrl: opts.wasmUrl || this.opts.wirelessWasmUrl || './wireless_lab.wasm', fetchFn: opts.fetchFn || this.opts.fetchImpl || undefined,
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
      this._dom?.btnWireless?.setAttribute('aria-expanded', 'true');
      if (opts.preloadWasm === true) {
        await this.wirelessBridge.ensureLoaded();
        const fenced = opts.allowWhenLocked !== true && this._isFenced();
        if (seq !== this._wirelessOpenSeq || fenced) {
          if (fenced) { if (panel) panel.hidden = true; this._dom?.btnWireless?.setAttribute('aria-expanded', 'false'); }
          return { ok: false, code: 'ERR_CANCELLED' };
        }
      }
      this._syncWirelessUi();
      return { ok: true, bridge: this.wirelessBridge, loaded: this.wirelessBridge.loaded, mounted: this._wirelessMounted };
    } catch (err) {
      if (panel && seq === this._wirelessOpenSeq && (opts.allowWhenLocked === true || !this._isFenced())) {
        panel.hidden = false;
        const msg = `Wireless panel failed to load: ${err?.message || err}`;
        if (this._wirelessMounted && this._wirelessPanel === panel && this._wirelessUi?.labStatus) this._wirelessUi.labStatus.textContent = msg;
        else { this._wirelessMounted = false; this._wirelessUi = null; panel.textContent = msg; }
      }
      return { ok: false, code: 'ERR_LOAD', error: String(err?.message || err) };
    }
  }

  closeWirelessPanel() {
    this._wirelessOpenSeq = (this._wirelessOpenSeq || 0) + 1;
    if (this._wirelessPanel) this._wirelessPanel.hidden = true;
    if (this._dom?.wirelessPanel) this._dom.wirelessPanel.hidden = true;
    this._dom?.btnWireless?.setAttribute('aria-expanded', 'false');
  }

  _syncWirelessUi() {
    if (!this._wirelessUi) return;
    const dead = Boolean(this.wirelessBridge?.isRfkillLatched()), { badge, cardStates, btnAll } = this._wirelessUi;
    if (badge) { badge.textContent = dead ? 'RFKILL: GATE_DEAD' : 'RFKILL: CLEAR'; badge.className = dead ? 'wl-badge wl-badge-dead' : 'wl-badge wl-badge-clear'; }
    for (const st of cardStates) { st.textContent = dead ? 'GATE_DEAD' : 'READY'; st.className = dead ? 'wl-card-state wl-card-state-dead' : 'wl-card-state'; }
    if (btnAll) { btnAll.disabled = dead || this._wirelessRunning; if (dead) btnAll.textContent = 'RFKILL Latched (GATE_DEAD until reboot)'; }
  }

  _mountWirelessControlPanel(panel, mod) {
    const doc = panel.ownerDocument || this._dom?.doc || globalThis.document;
    const hdr = el(doc, 'div', null, 'wl-header'), hdrRight = el(doc, 'div', null, 'wl-hdr-right');
    const badge = el(doc, 'span', 'RFKILL: CLEAR', 'wl-badge wl-badge-clear'), btnClose = el(doc, 'button', 'Close', 'lab-close-btn');
    btnClose.type = 'button'; btnClose.addEventListener('click', () => this.closeWirelessPanel());
    hdrRight.appendChild(badge); hdrRight.appendChild(btnClose);
    hdr.appendChild(el(doc, 'span', 'Wireless Control (v3+v4)', 'wl-title')); hdr.appendChild(hdrRight);

    const grid = el(doc, 'div', null, 'wl-grid'), cardStates = [];
    for (const [name, sub] of [['Wi-Fi', 'WPA3-SAE / FT-SAE / OWE'], ['BLE 5.x', '4-Slot LESC + Vault Bond'], ['802.15.4', '6LoWPAN Mesh'], ['WWAN', 'MBIM NTB32 + Failover']]) {
      const card = el(doc, 'div', null, 'wl-card'), st = el(doc, 'div', 'READY', 'wl-card-state');
      card.appendChild(el(doc, 'div', name, 'wl-card-name')); card.appendChild(el(doc, 'div', sub, 'wl-card-sub')); card.appendChild(st);
      cardStates.push(st); grid.appendChild(card);
    }

    const actions = el(doc, 'div', null, 'wl-actions'), btnAll = el(doc, 'button', 'Run All 8 Scenarios (v3+v4)', 'lab-btn lab-btn-primary wl-run-all-btn');
    btnAll.type = 'button'; actions.appendChild(btnAll);
    const labHost = el(doc, 'div', null, 'wl-lab-host');
    const labWrap = mod.mountWirelessLabPanel(labHost, this.wirelessBridge, { isFenced: () => this._isFenced(), onUpdate: () => this._syncWirelessUi() });
    const labStatus = labWrap?.firstChild || null, labPre = labWrap?.lastChild || null;

    btnAll.addEventListener('click', async () => {
      if (this._isFenced() || this._wirelessRunning) return;
      const runSeq = this._wirelessOpenSeq;
      this._wirelessRunning = true; btnAll.disabled = true;
      try {
        const results = [];
        for (const s of mod.WIRELESS_SCENARIOS) {
          if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
          results.push({ id: s.id, label: s.label, ok: (await this.wirelessBridge.runScenario(s.id, 0)).ok });
        }
        if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
        const rf = await this.wirelessBridge.latchRfkill();
        if (this._isFenced() || runSeq !== this._wirelessOpenSeq) return;
        results.push({ id: 4, label: 'Terminal RFKILL Kill-Switch', ok: rf.ok, rfkillLatched: rf.rfkillLatched });
        const passed = results.filter((x) => x.ok).length;
        if (labStatus) labStatus.textContent = `Suite: ${passed}/8 PASS | RFKILL=${rf.rfkillLatched ? 'GATE_DEAD' : 'CLEAR'}`;
        if (labPre) labPre.textContent = JSON.stringify({ passed, total: results.length, results }, null, 2);
      } catch (err) {
        if (!this._isFenced() && runSeq === this._wirelessOpenSeq && labStatus) labStatus.textContent = `Suite error: ${err?.message || err}`;
      } finally { this._wirelessRunning = false; this._syncWirelessUi(); }
    });
    panel.appendChild(hdr); panel.appendChild(grid); panel.appendChild(actions); panel.appendChild(labHost);
    this._wirelessUi = { badge, cardStates, labHost, labStatus, btnAll };
  }

  _clearDrawer() { while (this._dom?.drawer?.firstChild) this._dom.drawer.removeChild(this._dom.drawer.firstChild); }

  _openPasteModal() {
    if (this._isFenced()) return { ok: false, code: 'ERR_LOCKED' };
    this.shim?.tickHost?.();
    const pr = this.clipPastePrompt();
    if (!this._dom?.drawer) return pr;
    const doc = this._dom.doc, row = el(doc, 'div', null, 'v2-modal-actions');
    const btnOk = el(doc, 'button', 'Confirm Paste', 'v2-btn-confirm'), btnNo = el(doc, 'button', 'Cancel', 'v2-btn-cancel');
    btnOk.addEventListener('click', (ev) => {
      if (!this._isTrustedClick(ev) || this._isFenced()) return;
      this.shim?.tickHost?.();
      if (this.clipGrantMint(true)?.code !== 'ERR_TOO_EARLY') this._dom.drawer.hidden = true;
    });
    btnNo.addEventListener('click', (ev) => {
      if (!this._isTrustedClick(ev)) return;
      this.shim?.tickHost?.(); this.clipGrantMint(false); this._dom.drawer.hidden = true;
    });
    this._clearDrawer(); this._dom.drawer.hidden = false;
    row.appendChild(btnOk); row.appendChild(btnNo);
    this._dom.drawer.appendChild(el(doc, 'div', 'TCB Clipboard Paste Confirmation', 'v2-modal-title'));
    this._dom.drawer.appendChild(el(doc, 'div', 'Confirm one-shot paste into focused app? (Root 18 consent)', 'v2-modal-body'));
    this._dom.drawer.appendChild(row);
    this.clipPastePresent();
    return pr;
  }

  bindDom(doc = globalThis.document) {
    if (!doc || typeof doc.getElementById !== 'function') return;
    const g = (id) => doc.getElementById(id);
    const audioPanel = g('audio-monitor-panel'), wirelessPanel = g('wireless-control-panel'), termPanel = g('alien-term-panel');
    const btnTerm = g('btn-launch-term'), btnAudio = g('btn-audio-monitor'), btnWireless = g('btn-wireless-panel');
    const { termOut, termInput } = mountTermPanelDom(doc, termPanel, (v) => { void this.runTermCommandAsync(v); });
    this._dom = { doc, banner: g('viewport-too-small-banner'), btnStore: g('btn-alien-store'), btnPaste: g('btn-tcb-paste'), btnTerm, btnAudio, btnWireless, drawer: g('v2-shell-drawer'), audioPanel, wirelessPanel, termPanel, termOut, termInput };
    if (audioPanel && !this.audioMonitorUi) {
      this.audioMonitorUi = mountAudioMonitorPanel(audioPanel, {
        document: doc, initialState: { mode: this.micSlot.mode, slotState: this.micSlot.slotState, dspStatus: this._adspStatus, dspBanner: this._adspBanner },
        onToggleMode: (m) => { this.micSlot.setMode(m); this._syncAudioMonitorUi(); },
      });
      const ctrlRow = el(doc, 'div', null, 'v2-modal-actions'), bS = el(doc, 'button', 'Start Mic', 'v2-btn-confirm'), bE = el(doc, 'button', 'Stop Mic', 'v2-btn-cancel');
      bS.addEventListener('click', () => {
        if (this._isFenced()) return;
        const snap = this.queryKernelPermitSnapshot(SENSOR_MIC);
        if (snap.capGranted && snap.root15Ok && snap.permitValid === 1) void this.startSensorSlot(SENSOR_MIC);
        else { if (!this.shim.appWindows.has('alien-pic')) this.shim.launchApp('alien-pic'); this.shim.openOverlay('consent_mic', 0); }
      });
      bE.addEventListener('click', () => { void this.stopSensorSlot(SENSOR_MIC, 'user_stop'); });
      ctrlRow.appendChild(bS); ctrlRow.appendChild(bE); audioPanel.appendChild(ctrlRow);
    }
    this._dom.btnPaste?.addEventListener('click', (ev) => { if (this._isTrustedClick(ev) && !this._isFenced()) this._openPasteModal(); });
    if (this._dom.btnStore && this._dom.drawer) {
      this._dom.btnStore.addEventListener('click', (ev) => {
        if (!this._isTrustedClick(ev) || this._isFenced()) return;
        const show = this._dom.drawer.hidden; this._dom.drawer.hidden = !show;
        if (show) this.renderStoreCatalog();
      });
    }
    if (btnAudio && audioPanel) {
      btnAudio.addEventListener('click', () => {
        if (this._isFenced()) return;
        const show = audioPanel.hidden; audioPanel.hidden = !show;
        btnAudio.setAttribute('aria-expanded', show ? 'true' : 'false'); this._syncAudioMonitorUi();
      });
    }
    if (btnWireless && wirelessPanel) {
      btnWireless.addEventListener('click', () => { if (!this._isFenced()) { if (wirelessPanel.hidden) this.openWirelessPanel().catch(() => {}); else this.closeWirelessPanel(); } });
    }
    btnTerm?.addEventListener('click', () => {
      if (this._isFenced()) return;
      this.shim.launchApp('alien-term');
      if (termPanel) { termPanel.hidden = false; this._renderTermPanel(); }
    });
    if (typeof globalThis.addEventListener === 'function' && !this._winListeners) {
      const onHide = () => this.onPageHide(), onShow = (ev) => this.onPageShow(Boolean(ev?.persisted));
      globalThis.addEventListener('pagehide', onHide); globalThis.addEventListener('pageshow', onShow);
      this._winListeners = { onHide, onShow };
    }
    this._renderTermPanel(); this._updateViewportBanner();
  }

  _updateViewportBanner() { if (this._dom?.banner) this._dom.banner.hidden = !this.viewportSuspended; }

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

export function createV2Shell(shim, opts = {}) { return new DesktopV2Shell(shim, opts); }

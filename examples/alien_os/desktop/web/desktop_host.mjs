// examples/alien_os/desktop/web/desktop_host.mjs -- Audited T3-Wasm Host Shim (TCB).
// Zero HTML sinks; offloads launch/commit/frames/WM/hit-test/URL-policy/Attack-Lab to Pure-Alien Wasm32.

import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from './desktop_worklet.mjs';
import { isSafeInt, detectFramedRo, InputNormalizer, clampWindowBounds, computeMaximizeGeom, defaultWinGeom, ALLOWED_BROWSER_PAGES, validateBrowserUrl, navigateBrowserForShim, stepBrowserHistoryForShim, maximizeWindowForShim,
  restoreWindowForShim, snapWindowForShim, handleCanvasPointerForShim, handleRoutedKeyForShim } from './desktop_wm_input.mjs';
import { OpfsPhotoStore, DecoderPoolController, verifyPngBytes, buildExportPngBlob, resolveFileTarget, createFilesEntryViaBridge, saveFileEditViaBridge, deleteFilesEntryViaBridge, exportCurrentPngViaBridge, decodeFilesTilesViaBridge,
  captureCameraSnapshotViaBridge, playSpeakerChimeViaBridge, ensureCertifiedWorkerViaBridge, refreshViaWorkerViaBridge } from './desktop_media_bridge.mjs';
import { DesktopFsBridge } from './desktop_fs_bridge.mjs';
import { AlienFsSyncBridge, SYNC_ATTACK_KINDS } from './desktop_fs_sync_bridge.mjs';
import { mountFsLabPanel } from './desktop_fs_lab_ui.mjs';
import { AlienVaultBridge, mountAlienKeyPanel } from './desktop_vault_bridge.mjs';
import { HEX64_RE, bytesToHex, sha256HexBrowser, qualifyView, WasmDesktopKernel, PresentationGate, computeStageDims, measureLiveView, mountRecoveryControls } from './desktop_core.mjs';
import { ATTACK_SCENARIOS, runAttackScenario, runAllAttackScenarios, mountAttackLabPanel } from './desktop_attack_lab.mjs';
import { V16_LAB_URL, V16_PRESETS, validateV16LabUrl, AlienBrowserV16Bridge, mountBrowserV16Panel } from './desktop_browser_v16_bridge.mjs';
import { createV2Shell } from './desktop_v2_shell.mjs';

export {
  isSafeInt, detectFramedRo, qualifyView, InputNormalizer, clampWindowBounds, computeMaximizeGeom, ALLOWED_BROWSER_PAGES, validateBrowserUrl,
  OpfsPhotoStore, DecoderPoolController, verifyPngBytes, buildExportPngBlob, WasmDesktopKernel, PresentationGate, mountRecoveryControls,
  ATTACK_SCENARIOS, runAttackScenario, runAllAttackScenarios, mountAttackLabPanel, V16_LAB_URL, V16_PRESETS, validateV16LabUrl,
  AlienBrowserV16Bridge, mountBrowserV16Panel, SYNC_ATTACK_KINDS, AlienFsSyncBridge, mountFsLabPanel,
};

const TE = new TextEncoder(), ERR_STATE = Object.freeze({ ok: false, code: 'ERR_STATE' });
const APP_META = { 'alien-files': { dom: 3, workerKey: 'alien_files', label: 'AlienFiles' }, 'alien-term': { dom: 4, workerKey: 'alien_term', label: 'AlienTerm' }, 'alien-browser': { dom: 5, workerKey: 'alien_browser',
  label: 'AlienBrowser' }, 'alien-pic': { dom: 6, workerKey: 'alien_pic', label: 'AlienPic' }, 'sec-inspector': { dom: 11, workerKey: 'sec_inspector', label: 'Inspector' }, 'ui-decode': { dom: 17, workerKey: 'ui_decode',
  label: 'UI Decoder' } };
export const isLoopbackHostname = (h) => h === '127.0.0.1' || h === 'localhost' || h === '[::1]';
export function createViewportSyncCoalescer(onSync, rafFn = (cb) => requestAnimationFrame(cb)) {
  let pending = false, cancelled = false;
  return { schedule() { if (pending || cancelled) return false; pending = true; rafFn(() => { pending = false; if (!cancelled) onSync(); }); return true; }, cancel() { cancelled = true; pending = false; }, isPending() { return pending; } };
}

export class DesktopHostShim {
  #authorityGen = 1;
  constructor(kernel, opts = {}) {
    const framedRo = Boolean(opts.framedRo), manifest = opts.manifest || null, canvas = opts.canvas || null, fn = (f) => (typeof f === 'function' ? f : null);
    Object.assign(this, {
      kernel, framedRo, locked: true, fsMode: opts.fsMode || 'demo_fixture', _nextUiBootId: 7, fsBridge: null, _liveRows: null, _liveSpaces: null, _afsReq: 1, curW: 512, curH: 300,
      gate: new PresentationGate(), input: new InputNormalizer(), decoderPool: new DecoderPoolController(2), worklet: new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS), opfs: new OpfsPhotoStore({ readOnly: framedRo }),
      manifest, workers: new Map(), workerMeta: new Map(), browserV16: new AlienBrowserV16Bridge({ manifest }), alienVault: new AlienVaultBridge({ manifest }), fsSync: new AlienFsSyncBridge({ manifest }),
      _pendingBoots: new Map(), _workerIncSeq: 1, _workerScriptVerified: false, _workerScriptBytes: null, _workerScriptSha256: '', _workletScriptBytes: null, _workletScriptSha256: '', destroyed: false, authEpoch: 0,
      workerRpcTimeoutMs: isSafeInt(opts.workerRpcTimeoutMs) && opts.workerRpcTimeoutMs > 0 ? opts.workerRpcTimeoutMs : 4000, appWindows: new Map(), savedWindowGeoms: new Map(), activeTracks: [], activeAudioSources: [],
      audioCtx: null, audioWorkletNode: null, audioWorkletVerified: false, chimeCount: 0, camLive: false, camFrames: 0, selectedFileIdx: 0, filesInputActive: false, filesNewName: '', filesEditActive: false, filesEditDraft: '',
      workerFrames: 0, browserUrl: 'alien://os/shell', browserUrlDraft: 'alien://os/shell', browserUrlEditing: false, browserUrlSelectAll: false, browserNavCount: 0, browserError: '', browserHistory: ['alien://os/shell'], browserHistIdx: 0,
      snapInfo: '', snapRgba: 0x3b6e8cff, lastSnap: null, photoGranted: '', picSelectedItemId: 0, lastExportedPng: null, decodedTiles: 0, dragState: null, resizeState: null, overlayPress: null, _overlayOpenSubId: 0,
        lastOverlayPresent: null,
      _workerReqSeq: 1, halted: false, deferredRender: null, mediaRecentlyActive: false, lastBoot: null, lastHandoff: null, _lastHostNowMs: 0, _tickTimer: null, pendingHandoffKind: 'none', _lastViewQualified: null, _handoffRetryCount: 0,
      _lastDpr: 0, telemetryVisible: false, telemetryFps: 60, _frameStampMs: 0, appReqIds: { 'alien-files': 1, 'alien-term': 1, 'alien-browser': 1, 'alien-pic': 1, 'sec-inspector': 1 },
      onUiFenceClear: fn(opts.onUiFenceClear), _scheduleViewportSync: fn(opts.scheduleViewportSync), onStatusChange: fn(opts.onStatusChange), onCameraChange: fn(opts.onCameraChange),
      onTelemetryChange: fn(opts.onTelemetryChange), onHideDrawers: fn(opts.onHideDrawers), measureStageDimsFn: fn(opts.measureStageDims), canvas, ctx: canvas ? canvas.getContext('2d') : null,
    });
    if (kernel) kernel.onFence = (reason, gen) => this._onKernelFence(reason, gen);
    this.v2Shell = createV2Shell(this, opts);
    this.measureViewFn = fn(opts.measureView) ||
      (() => { const v = { visible: true, w: this.curW, h: this.curH, backingW: this.curW, backingH: this.curH, cssW: this.curW, cssH: this.curH, dpr: 1, ox: 0, oy: 0, top: !this.framedRo, opener: false, inViewport: true,
        inStage: true, identityTransform: true, viewEpoch: this.input.viewEpoch };
      return { ...v, qualified: qualifyView(v) }; });
  }
  get uiFenceGen() { return this.kernel.uiFenceGen; }
  playSpeakerChime(f = 660, d = 140) { return playSpeakerChimeViaBridge(this, f, d, () => this.#authorityGen); }
  _stopMediaAndAudio() {
    this.#authorityGen++; this.authEpoch++; this.worklet.beginRetire(); this.alienVault?.setAuthEpoch(this.authEpoch); this.fsSync?.setAuthEpoch(this.authEpoch);
    if (this.audioWorkletNode) { try { this.audioWorkletNode.port.postMessage({ type: 'stop' }); this.audioWorkletNode.disconnect(); } catch (_) {} this.audioWorkletNode = null; }
    if (this.audioCtx) { try { this.audioCtx.close(); } catch (_) {} this.audioCtx = null; }
    this._stopTracks(); for (const s of this.activeAudioSources) { try { s.stop(); s.disconnect(); } catch (_) {} } this.activeAudioSources = [];
  }
  _installAndRender(r, cls, { ag = r.authority_gen, sub = r.submission_id, w = r.fb_w, h = r.fb_h, stripOk = r.strip_verified === true, force = true } = {}) {
    const req = Array.isArray(r.required_indicators) ? r.required_indicators : [];
    if (force || ag > this.gate.authorityGen || cls !== this.gate.permittedClass || req.join(',') !== [...this.gate.requiredIndicators].join(',')) this.gate.installAuthority(ag, cls, req);
    return this.renderCurrentFramebuffer(w, h, cls, sub, ag, stripOk, r.indicators || []);
  }
  _nextHostNowMs(minMs) {
    const kNow = this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0, pNow = typeof performance?.now === 'function' ? Math.floor(performance.now()) : 0;
    if (!isSafeInt(this._perfDelta)) this._perfDelta = pNow - Math.max(this._lastHostNowMs, kNow);
    return (this._lastHostNowMs = Math.max(isSafeInt(minMs) && minMs >= 0 ? minMs : (typeof performance?.now === 'function' ? pNow - this._perfDelta : this._lastHostNowMs + 1), Math.max(this._lastHostNowMs, kNow) + 1));
  }
  tickHost() {
    if (this.halted) return { ...ERR_STATE };
    const now = this._nextHostNowMs(), rawWall = Date.now(), pNow = typeof performance?.now === 'function' ? Math.floor(performance.now()) : 0;
    if (!isSafeInt(this._wallDelta)) { this._wallDelta = rawWall - now; this._wallPerf = pNow; this._wallMono = now; }
    const drift = (now - this._wallMono) - (pNow - this._wallPerf); if (drift > 0) this._wallDelta -= drift; this._wallPerf = pNow; this._wallMono = now;
    const r = this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_tick', now_ms: now, wall_ms: Math.floor(rawWall - this._wallDelta) }));
    if (r && (r.locked || r.watchdog_gap)) { const need = !this.locked || r.watchdog_gap; this.locked = true;
      if (need) { this._fenceSubsystems(); if (!r.watchdog_gap) this.bumpUiFence('watchdog_gap'); this._presentKernelFrame(r); if (!this._inFenceRepaint) this._recomposeCurrentStage({ lockHandoff: true }); } }
    if (r?.ok && this.fsMode === 'live' && this._writable()) this._afs('shim:inspector', 'afs_telemetry', {}); return r;
  }
  teardownMediaAndWorkers() {
    this._clearTransientInput(); this._overlayOpenSubId = 0; this.savedWindowGeoms.clear(); this._pendingBoots.clear(); this._fenceSubsystems();
    for (const w of this.workers.values()) { try { w.terminate(); } catch (_) {} } this.workers.clear(); this.workerMeta.clear();
    if (this.decoderPool.activeJobId !== 0 && this.decoderPool.abortJob(this.decoderPool.activeJobId)) this.decoderPool.onRetiringSettled();
  }
  async initBrowserExtras(pre = null) {
    if (this.framedRo) this.opfs.setReadOnly(true); else await this.opfs.init();
    if (pre && typeof pre === 'object') return this._applyManifest(pre); if (this.manifest && typeof this.manifest === 'object') return this._applyManifest(this.manifest);
    if (typeof fetch === 'function' && typeof window !== 'undefined') { try { const r = await fetch('./desktop_manifest.json'); if (r.ok) this._applyManifest(await r.json()); } catch (_) {} }
  }
  async _createLiveFilesEntry(rawName, content = '') {
    if (!this._writable()) return { ...ERR_STATE }; if (!this.fsBridge) return { ok: false, code: 'ERR_STATE', detail: 'live DesktopFS not restored' };
    const clean = String(rawName || '').trim().replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 24) || `note_${this._fileItems().length + 1}.txt`;
    const r = await this.mutateFs(() => this._afs('shim:files', 'afs_put', { space_id: 1, type_bit: 1, req_cls: 3, req_sinks: 7, label: clean, tags: ['user'], payload_hex: bytesToHex(TE.encode(content ? String(content) : clean)) }) ||
      { ...ERR_STATE });
    if (!r?.ok) return r || { ...ERR_STATE }; this.filesInputActive = false; this.filesNewName = ''; this.bumpUiFence('fs_mutation');
    const items = this._fileItems(); this.selectedFileIdx = Math.max(0, items.length - 1); this._refreshAppFrame('alien-files'); this._notifyStatus(`Created ${clean} (AlienFS gen=${this.fsBridge.writeGen})`);
    return { ok: true, item: items[this.selectedFileIdx] || { id: r.obj_id, name: clean, tag: 'user' }, obj_id: r.obj_id, writeGen: this.fsBridge.writeGen };
  }
  _onKernelFence(reason, gen) {
    this._liveRows = this._liveSpaces = this._fsArm = null; const isLock = reason === 'kernel_lock' || reason === 'watchdog' || reason === 'watchdog_gap' || reason === 'sak';
    if (isLock || reason === 'quarantine') this._fenceSubsystems(); if ((this.fsMode === 'live' || reason === 'watchdog_gap') && isLock) this.locked = true; this.onUiFenceClear?.(reason, gen);
    if (!this.halted && !this._inFenceRepaint && (reason === 'watchdog' || reason === 'watchdog_gap' || reason === 'kernel_lock' || reason === 'quarantine')) { this._inFenceRepaint = true;
      try { this._recomposeCurrentStage({ lockHandoff: reason !== 'quarantine' }); } finally { this._inFenceRepaint = false; } }
    this._retireFsSurfaces();
  }
  revokeLiveSpaceConfirmed(spaceId = 1) {
    if (this.fsMode !== 'live' || this.locked || this.framedRo || !this.fsBridge) return Promise.resolve({ ...ERR_STATE });
    const now = this._nextHostNowMs(), arm = this._fsArm;
    if (!arm || arm.spaceId !== spaceId || now - arm.at > 10000) { const cb = this.kernel.execHostCtrl({ op: 'host_fs_confirm_begin', action: 'revoke_space', space_id: spaceId, now_ms: now });
      this._fsArm = cb?.ok ? { spaceId, at: now, token: cb.confirm_token } : null; this._notifyStatus(cb?.ok ? `Click Revoke again to confirm FS Space ${spaceId} revocation` : 'FS revoke unavailable');
      return Promise.resolve({ ok: false, code: 'ERR_STATE', armed: Boolean(this._fsArm) }); }
    this._fsArm = null;
    return this.mutateFs(() => this.kernel.execHostCtrl({ op: 'host_fs_revoke_space', space_id: spaceId, confirm_token: arm.token,
      now_ms: this._nextHostNowMs() })).then((r) => { this._notifyStatus(r?.ok ? `FS Space ${spaceId} revoked (durable)` : 'FS revoke failed');
      return r; });
  }
  bootDesktop(w, h, nowMs) {
    return this._guardKernel(() => {
      this.authEpoch++; this.deferredRender = this.overlayPress = null; this._overlayOpenSubId = 0; this.savedWindowGeoms.clear(); this.bumpUiFence('boot');
      const r = (this.lastBoot = this.kernel.boot(this._nextUiBootId++, { w, h, now_ms: this._resolveNow(nowMs), framed_ro: this.framedRo, fs_mode: this.fsMode }));
      this.kernel.bindAppPort('shim:files', { ep: 'alien-files' }); this.kernel.bindAppPort('shim:inspector', { ep: 'sec-inspector' });
      this.framedRo = Boolean(r.framed_ro); if (this.framedRo) this.opfs.setReadOnly(true); this.locked = r.lock_state !== 1; this._setPendingHandoff(this.framedRo ? 'none' : r.pending_handoff, this.locked ? 'lock' : 'none');
      const dpr = this.measureViewFn()?.dpr; if (typeof dpr === 'number' && Number.isFinite(dpr) && dpr > 0) this._lastDpr = dpr; this.curW = r.fb_w || w; this.curH = r.fb_h || h;
      this._installAndRender(r, this.framedRo ? 'teardown' : 'lock', { ag: r.authority_gen || 1, sub: r.submission_id || 1, w: this.curW, h: this.curH, stripOk: r.strip_verified === true && r.ok === true });
      this._notifyStatus(this.framedRo ? 'Read-Only (Framed)' : 'Locked'); return r;
    });
  }
  _finishSettledDraw(wr, cls, subId, authGen, snap1) {
    const sr = this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1); if (sr.settledNow) this._lastViewQualified = Boolean(sr.qualified);
    if (this.halted || this.framedRo || authGen < this.gate.authorityGen) return sr;
    const needOv = this._overlayOpenSubId > 0 && subId >= this._overlayOpenSubId, lockOrN = cls === 'lock' || cls === 'neutral';
    if (sr.settledNow && (lockOrN || needOv)) {
      if (lockOrN) this._lastHostNowMs = Math.max(this._lastHostNowMs, this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0);
      const rep = this.kernel.execHostCtrl({ op: 'host_report_present', sub_id: subId, auth_gen: authGen, frame_class: cls, verified: sr.qualified === true,
        view_epoch: isSafeInt(snap1?.viewEpoch) ? snap1.viewEpoch : this.input.viewEpoch, now_ms: lockOrN ? this._lastHostNowMs : (typeof requestAnimationFrame === 'function' ? this._nextHostNowMs() : this._lastHostNowMs) });
      if (lockOrN) this.lastHandoff = rep; if (needOv) this.lastOverlayPresent = rep;
      if (rep?.ok && !this.halted && !this.framedRo && authGen === this.gate.authorityGen) {
        if (cls === 'neutral' && rep.latched === true && rep.lock_state === 1) { if (this.gate.installAuthority(authGen, 'ordinary', [...this.gate.requiredIndicators])) { this.locked = false; this._clearHandoff();
          if (this.fsMode === 'live') this._guardKernel(() => this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0])); this._notifyStatus('Unlocked'); this._emitTelemetry();
          if (this._staleFsSurfaces) queueMicrotask(() => this._retireFsSurfaces()); } }
        else { this.locked = rep.lock_state !== 1;
          if (cls === 'lock' && rep.latched === true && (rep.lock_state === 0 || rep.lock_state === 2)) { this._clearHandoff();
            if (rep.lock_state === 2) { this._notifyStatus('Locked');
              this._emitTelemetry(); } } else if (lockOrN && !sr.qualified && !rep.latched && snap1?.qualified === true && this.pendingHandoffKind !== 'none' &&
                this._handoffRetryCount < 8) { if (this._scheduleViewportSync) this._scheduleViewportSync();
            else if (typeof requestAnimationFrame === 'function') requestAnimationFrame(() => { if (!this.destroyed) this.syncViewportChange(this.curW, this.curH, this.measureViewFn()); }); } }
      }
    }
    if (!this.halted && this.deferredRender && this.gate.activeDrawId === 0) { const d = this.deferredRender; this.deferredRender = null;
      if (d.authorityGen === this.gate.authorityGen && d.frameClass === this.gate.permittedClass) this._guardKernel(() => this.renderCurrentFramebuffer(d.w, d.h, d.frameClass, d.submissionId, d.authorityGen, d.stripVerified,
        d.indicators)); }
    return sr;
  }
  renderCurrentFramebuffer(w, h, cls, subId, authGen, stripOk, inds = []) {
    if (this.halted) return { written: false, reason: 'HALTED' }; if (!Number.isFinite(w) || !Number.isFinite(h)) return { written: false, reason: 'BAD_DIMS' };
    const cw = Math.max(512, Math.min(1280, Math.floor(w))), ch = Math.max(200, Math.min(800, Math.floor(h))), rgba = this.kernel.readFramebufferRgba(cw, ch); this._syncCanvasExactDpr(cw, ch);
    const wr = this.gate.tryWriteCut({ authorityGen: authGen, frameClass: cls, submissionId: subId, stripVerified: Boolean(stripOk), indicators: inds, rgba, w: cw, h: ch }, this.measureViewFn(),
      (f) => { if (this.canvas && this.ctx) { this._syncCanvasExactDpr(f.w, f.h);
      const img = this.ctx.createImageData(f.w, f.h); img.data.set(f.rgba); this.ctx.putImageData(img, 0, 0); } this._recordFrameTick(); });
    if (!wr.written && wr.reason === 'SLOT_BUSY') this.deferredRender = { w: cw, h: ch, frameClass: cls, submissionId: subId, authorityGen: authGen, stripVerified: stripOk, indicators: inds };
    if (typeof requestAnimationFrame === 'function') requestAnimationFrame(() => this._guardKernel(() => this._finishSettledDraw(wr, cls, subId, authGen, this.measureViewFn())));
    else this._finishSettledDraw(wr, cls, subId, authGen, this.measureViewFn());
    return { ...wr, w: cw, h: ch, rgbaLen: rgba.length };
  }
  unlockWithFixture(pass, nowMs) {
    if (this.framedRo || this.halted) return { ...ERR_STATE };
    return this._guardKernel(() => { const r = this.kernel.execHostCtrl({ op: 'host_unlock', passphrase: pass, now_ms: this._resolveNow(nowMs) });
      if (r.ok) { this.deferredRender = null; this.curW = r.fb_w; this.curH = r.fb_h; this.locked = r.lock_state !== 1; this._setPendingHandoff(r.pending_handoff, r.lock_state === 4 ? 'neutral' : 'none');
        this._installAndRender(r, 'neutral');
        if (this.lastHandoff?.ok && this.lastHandoff.latched_kind === 'neutral') return { ...r, lock_state: this.lastHandoff.lock_state, handoff_latched: this.lastHandoff.latched === true }; } return r; });
  }
  recomposeViewport(w, h, opts = {}) {
    if (this.halted) return { ...ERR_STATE };
    return this._guardKernel(() => {
      const resized = w !== this.curW || h !== this.curH || Boolean(opts.viewEpochBumped); if (resized) this.overlayPress = null;
      const r = this.kernel.execHostCtrl({ op: 'host_recompose', w, h, cam_ind: Boolean(opts.camInd), mic_ind: Boolean(opts.micInd), title: opts.title || '', body: opts.body || '', lock_handoff: Boolean(opts.lockHandoff),
        view_epoch_bumped: resized });
      if (r.ok) {
        const wasU = !this.locked; this.curW = r.fb_w; this.curH = r.fb_h; this.locked = r.lock_state !== 1;
        if ((wasU && this.locked) || r.qstate !== 0) this._fenceSubsystems(); if (this.locked || r.qstate !== 0 || this.framedRo) this._overlayOpenSubId = 0;
        else if (resized && this._overlayOpenSubId > 0) this._overlayOpenSubId = r.submission_id;
        this._notifyCamera(Array.isArray(r.indicators) && r.indicators.includes('camera'));
        if (r.pending_handoff === 'lock' || r.pending_handoff === 'neutral') { if (this.pendingHandoffKind !== r.pending_handoff || resized || opts.lockHandoff) this._handoffRetryCount = 0;
          this.pendingHandoffKind = r.pending_handoff; this.deferredRender = null; if (this.gate.activeDrawId !== 0) this.gate.settleDraw(this.gate.activeDrawId, 'cancelled', null); }
        else if (r.pending_handoff === 'none' || r.lock_state === 1 || this.framedRo || r.qstate !== 0) this._clearHandoff();
        this._installAndRender(r, this._frameClassOf(r));
      }
      return r;
    });
  }
  syncViewportChange(w, h, view) {
    if (this.destroyed || this.halted) return { ok: false, recomposed: false, reason: 'stopped' }; if (!view || typeof view !== 'object') return { ok: false, recomposed: false, reason: 'bad_view' };
    if (!view.top && !this.framedRo) { this.latchLateFramedRo(); return { ok: true, recomposed: true, reason: 'framed_ro' }; }
    const prevQ = this._lastViewQualified, curQ = Boolean(view.qualified), curDpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 0;
    const dprChg = curDpr > 0 && this._lastDpr > 0 && Math.abs(curDpr - this._lastDpr) > 0.001; if (curDpr > 0) this._lastDpr = curDpr;
    const dimsChg = (isSafeInt(w) && isSafeInt(h) && (w !== this.curW || h !== this.curH)) || dprChg, hoPend = !this.framedRo && (this.pendingHandoffKind === 'neutral' || this.pendingHandoffKind === 'lock');
    if (!(hoPend && curQ && this.gate.activeDrawId !== 0)) this._lastViewQualified = curQ;
    if (dimsChg || (hoPend && curQ && prevQ === false && this.gate.activeDrawId === 0 && this._handoffRetryCount < 8)) { if (!dimsChg) this._handoffRetryCount++;
      const rec = this.recomposeViewport(isSafeInt(w) && isSafeInt(h) ? w : this.curW, isSafeInt(w) && isSafeInt(h) ? h : this.curH, dprChg ? { viewEpochBumped: true } : {}); this.input.measureView(this.measureViewFn());
      return { ok: true, recomposed: true, reason: dimsChg ? 'resize' : 'handoff_retry', rec }; }
    this.input.measureView(view); return { ok: true, recomposed: false, reason: 'noop' };
  }
  triggerSak(viewEpoch = 1) { return (this.halted || this.framedRo) ? { ...ERR_STATE } : this._guardKernel(() => { this._clearTransientInput(); this._overlayOpenSubId = 0; this._fenceSubsystems();
    const r = this.kernel.execHostOp('ui_host_sak', [1, viewEpoch], this._nextHostNowMs());
    if (r.status === 'OK') { this.locked = true; this._notifyCamera(false); this.deferredRender = null; this._notifyStatus('Locked (SAK)'); this._recomposeCurrentStage({ lockHandoff: true }); } return r; }); }
  resizeWindow(sid, w, h) {
    if (!this._writable()) return { ...ERR_STATE }; if (!Number.isFinite(w) || !Number.isFinite(h)) return { ok: false, code: 'ERR_ARG' };
    return this._guardKernel(() => {
      this.tickHost(); const [ep, info] = this._findAppBySid(sid), r = this.kernel.execHostCtrl({ op: 'host_wm_resize', sid, w: Math.round(w), h: Math.round(h), no_compose: Boolean(ep) }); if (!r?.ok) return r;
      if (ep && info) { info.w = r.w; info.h = r.h; if (isSafeInt(r.configure_seq) && r.configure_seq > 0) info.cfgSeq = r.configure_seq; const subOk = ep === 'alien-browser' && isSafeInt(r.sub_sid) && r.sub_sid > 0;
        if (subOk) Object.assign(info, { subSid: r.sub_sid, subW: r.sub_w, subH: r.sub_h }); if (info.surfaceHandle > 0 && ep !== 'sec-inspector') this._appExec(ep, 'ui_configure_ack', [info.surfaceHandle, info.cfgSeq]);
        this._refreshAppFrame(ep, subOk); return r; }
      return this._presentKernelFrame(r);
    });
  }
  closeWindow(sid) {
    return this._guardWritable(() => {
      this.savedWindowGeoms.delete(sid); const [ep, info] = this._findAppBySid(sid);
      if (ep && info?.surfaceHandle > 0 && ep !== 'sec-inspector' && this._appExec(ep, 'ui_surface_destroy', [info.surfaceHandle]).status === 'OK') { this.appWindows.delete(ep);
        if (ep === 'alien-term') this.v2Shell?.onTermWindowClosed?.(); const rec = this.recomposeViewport(this.curW, this.curH); this._notifyStatus(`Closed ${APP_META[ep].label}`);
        return { ...rec, closed_sid: sid, via: 'ui_surface_destroy' }; }
      const r = this.kernel.execHostCtrl({ op: 'host_wm_close', sid }); if (r?.ok && ep) { this.appWindows.delete(ep); if (ep === 'alien-term') this.v2Shell?.onTermWindowClosed?.(); }
      this._presentKernelFrame(r); if (r?.ok) this._notifyStatus(`Closed window #${sid}`); return r;
    });
  }
  openOverlay(mode, targetRef = 0) {
    return this._guardWritable(() => {
      this._clearTransientInput(); this.lastOverlayPresent = null; const r = this.kernel.execHostCtrl({ op: 'host_overlay_open', mode, target_ref: targetRef, now_ms: this._nextHostNowMs() });
      if (r?.ok) { this._overlayOpenSubId = mode === 'none' ? 0 : (r.overlay_open_sub_id || r.submission_id || 0); this._notifyStatus(mode === 'none' ? 'Desktop ready' : `TCB Overlay: ${mode}`); this._presentKernelFrame(r);
        const pms = this.lastOverlayPresent?.ok ? (this.lastOverlayPresent.overlay_presented_ms || 0) : 0; return { ...r, overlay_presented_ms: pms, overlay_shown_ms: pms }; }
      return r;
    });
  }
  actOnOverlay(action, item = '', nowMs) {
    return this._guardWritable(() => {
      const t = isSafeInt(nowMs) ? Math.max(nowMs, this._lastHostNowMs + 1) : this._nextHostNowMs(); this._lastHostNowMs = Math.max(this._lastHostNowMs, t);
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_action', action, item, now_ms: t, view_epoch: this.input.viewEpoch }); if (!r?.ok) return r;
      this._overlayOpenSubId = 0; this.overlayPress = null; this._presentKernelFrame(r);
      if (r.decision === 'launch' && r.launch_app) this.launchApp(r.launch_app);
      else if (r.decision === 'allowed' && r.cam_live) { this.camFrames++; this._refreshPicAndInspector(); void this.v2Shell?.startSensorSlot?.(3); this._notifyStatus('Camera LIVE (TCB CAM pill ON)'); }
      else if (r.decision === 'allowed' && r.mic_live) { this._refreshPicAndInspector(); void this.v2Shell?.startSensorSlot?.(4); this._notifyStatus('Mic LIVE (TCB MIC pill ON)'); }
      else if (r.decision === 'allowed' && r.photo_granted) { this.photoGranted = r.photo_granted; const m = this.opfs.getItem(r.photo_granted); if (m) this.picSelectedItemId = m.id; this._refreshAppFrame('alien-pic');
        this._notifyStatus(`Photo granted: ${r.photo_granted}`); }
      else if (r.decision === 'revoked') { this.authEpoch++; this._refreshPicAndInspector(); this._notifyStatus(`Revoked grant #${r.revoked_ref}`); }
      else if (r.decision === 'sak_lock') return this.triggerSak(this.input.viewEpoch);
      else if (r.decision === 'stop_cam') { this.authEpoch++; void this.v2Shell?.stopSensorSlot?.(3, 'user_stop'); this._refreshPicAndInspector(); this._notifyStatus('Camera stopped'); }
      else if (r.decision === 'open_inspector') this.launchApp('sec-inspector');
      return r;
    });
  }
  _refreshAppFrame(ep, commitSub = false) {
    const info = this.appWindows.get(ep); if (!info || !this._writable()) return; this.tickHost(); info.frameSeq = (info.frameSeq || 1) + 1;
    const r = this.kernel.execHostCtrl({ op: 'host_ui_commit_app', ep, sid: info.sid, surface_handle: info.surfaceHandle, seq: info.frameSeq, w: info.w, h: info.h, sub_sid: info.subSid || 0, sub_w: info.subW || (info.w - 20),
      sub_h: info.subH || Math.max(60, info.h - 76), commit_sub: commitSub, state: this._appState(ep), req_id: this.appReqIds[ep], live_spaces: ep === 'sec-inspector' ? this._liveSpaceRows() : [] });
    if (isSafeInt(r?.next_req_id)) this.appReqIds[ep] = r.next_req_id;
    if (ep === 'sec-inspector') return void this._presentKernelFrame(r?.frame); if (r?.committed) this.recomposeViewport(this.curW, this.curH);
  }
  launchApp(appName) {
    return this._guardWritable(() => {
      const ep = (APP_META[appName] && appName !== 'ui-decode') ? appName : 'alien-files', ex = this.appWindows.get(ep), meta = APP_META[ep];
      if (ex) { if (this.getWindows()?.windows?.some((w) => w.sid === ex.sid)) { this.focusWindow(ex.sid); this._refreshAppFrame(ep);
        return { ok: true, status: 'OK', sid: ex.sid, surface_handle: ex.surfaceHandle, focused: true }; } this.appWindows.delete(ep); }
      const r = this.kernel.execHostCtrl({ op: 'host_ui_launch_app', ep, dom: meta.dom, cur_w: this.curW, cur_h: this.curH, state: this._appState(ep), req_id: this.appReqIds[ep],
        live_spaces: ep === 'sec-inspector' ? this._liveSpaceRows() : [] });
      if (isSafeInt(r?.next_req_id)) this.appReqIds[ep] = r.next_req_id; if (!r?.ok) return r?.raw || r;
      if (ep === 'sec-inspector') { this.appWindows.set(ep, { sid: r.sid, surfaceHandle: 0, cfgSeq: 1, frameSeq: 1, w: r.w, h: r.h }); this._presentKernelFrame(r.frame); this._notifyStatus(`Inspector: ${r.rows_len} rows`);
        this.ensureCertifiedWorker(ep).then((wm) => { if (wm) this._refreshViaWorker(ep); }).catch(() => {}); return { ...(r.i_res || {}), ok: true, sid: r.sid, fb_sha256: r.frame?.fb_sha256 }; }
      this.appWindows.set(ep, { sid: r.sid, surfaceHandle: r.surface_handle, inputHandle: r.input_handle || 0, cfgSeq: r.configure_seq, frameSeq: 1, w: r.w, h: r.h, subSid: r.sub_sid || 0, subW: r.sub_w || 0, subH: r.sub_h || 0 });
      const rec = this.recomposeViewport(this.curW, this.curH); this._notifyStatus(`Launched ${meta.label}`);
      this.ensureCertifiedWorker(ep).then(async (wm) => { if (!wm || this.locked || this.halted) return; if (ep === 'alien-files') await this.decodeFilesTiles(); await this._refreshViaWorker(ep); }).catch(() => {});
      return { ok: true, status: 'OK', surface_handle: r.surface_handle, sid: r.sid, sub_sid: r.sub_sid || 0, fb_sha256: rec.fb_sha256 };
    });
  }
  latchLateFramedRo(cam = false, mic = false) { this._hideDrawers(); this.framedRo = true; this.locked = true; this.deferredRender = null; this._clearHandoff(); this.opfs.setReadOnly(true); this.teardownMediaAndWorkers();
    return this._guardKernel(() => { const r = this.kernel.execHostCtrl({ op: 'host_framed_latch', cam_ind: cam, mic_ind: mic });
      if (r.ok) { this.curW = r.fb_w; this.curH = r.fb_h; this._installAndRender(r, 'teardown'); this._notifyStatus('Read-Only (Framed)'); } return r; }); }
  haltTrap(reason = 'kernel trap') {
    this._hideDrawers(); this.halted = true; this.stopTickTimer(); this.deferredRender = null; this._clearHandoff(); this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []); this.teardownMediaAndWorkers();
    this._notifyStatus('Halted');
    if (this.canvas && this.ctx) { this.ctx.fillStyle = '#1c1010'; this.ctx.fillRect(0, 0, this.canvas.width || 512, this.canvas.height || 300); this.ctx.fillStyle = '#f85149'; this.ctx.font = 'bold 16px monospace';
      this.ctx.fillText('AlienOS Halted (Emergency Takeover)', 16, 48); this.ctx.fillStyle = '#f0f6fc'; this.ctx.font = '13px monospace'; this.ctx.fillText(`Reason: ${String(reason).slice(0, 48)}`, 16, 76);
      if (this.mediaRecentlyActive) this.ctx.fillText('Notice: camera or microphone was recently active.', 16, 104); }
    return { halted: true, mediaRecentlyActive: this.mediaRecentlyActive };
  }
}

Object.assign(DesktopHostShim.prototype, {
  _writable() { return !this.halted && !this.framedRo && !this.locked; }, _guardWritable(fn) { return this._writable() ? this._guardKernel(fn) : { ...ERR_STATE }; },
  _clearHandoff() { this.pendingHandoffKind = 'none'; this._handoffRetryCount = 0; }, _setPendingHandoff(p, fb) { this.pendingHandoffKind = (p === 'lock' || p === 'neutral' || p === 'none') ? p : fb; this._handoffRetryCount = 0; },
  _fenceSubsystems() { this._hideDrawers(); this.alienVault?.onLockFence(); this.fsSync?.onLockFence(); this.v2Shell?.onLockFence(); this._stopMediaAndAudio(); },
  _findAppBySid(sid) { for (const [ep, info] of this.appWindows.entries()) if (info.sid === sid) return [ep, info]; return [null, null]; },
  _applyManifest(m) { this.manifest = m; this.browserV16.setManifest(m); this.alienVault.setManifest(m); if (this.fsSync) this.fsSync.manifest = m; },
  _resolveNow(ms) { return isSafeInt(ms) && ms >= 0 ? (this._perfDelta = this._wallDelta = null, this._lastHostNowMs = Math.max(this._lastHostNowMs, ms)) : this._nextHostNowMs(); },
  _appExec(ep, op, args) { return this.kernel.execJson({ ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++, body: JSON.stringify({ op, args }) }); },
  _recomposeCurrentStage(opts) { const d = this.measureStageDimsFn ? this.measureStageDimsFn() : { cw: this.curW, ch: this.curH }; return this.recomposeViewport(d.cw, d.ch, opts); },
  _frameClassOf(r) { return r.qstate !== 0 ? 'emergency' : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary'))); },
  startTickTimer(ms = 1000) { if (this._tickTimer === null) { this._tickTimer = setInterval(() => { if (this.halted) this.stopTickTimer(); else { this.tickHost(); this._emitTelemetry(); } }, Math.max(10, isSafeInt(ms) ? ms : 1000));
    this._tickTimer?.unref?.(); } },
  stopTickTimer() { if (this._tickTimer !== null) { clearInterval(this._tickTimer); this._tickTimer = null; } },
  destroy({ pagehide = false } = {}) { this.destroyed = true; this.authEpoch++; this._clearHandoff(); this.stopTickTimer(); this.teardownMediaAndWorkers();
    return this.fsBridge ? this.fsBridge.close({ fromPagehide: pagehide }) : Promise.resolve(); },
  _guardKernel(fn) { try { return fn(); } catch (err) { const msg = String(err?.message || err); this.haltTrap(msg); return { ok: false, code: 'ERR_TRAP', detail: msg }; } },
  _syncCanvasExactDpr(w, h) { if (!this.canvas) return; const dpr = (typeof window !== 'undefined' && window.devicePixelRatio > 0) ? window.devicePixelRatio : 1;
    if (this.canvas.width !== w || this.canvas.height !== h) { this.canvas.width = w; this.canvas.height = h; } if (this.canvas.style) { this.canvas.style.width = `${w / dpr}px`; this.canvas.style.height = `${h / dpr}px`; } },
  _recordFrameTick() { const now = typeof performance?.now === 'function' ? performance.now() : 0;
    if (now > 0 && this._frameStampMs > 0) { const dt = now - this._frameStampMs; if (dt >= 4 && dt <= 2000) this.telemetryFps = Math.round(this.telemetryFps * 0.7 + Math.min(120, Math.max(1, 1000 / dt)) * 0.3); } this._frameStampMs = now;
    this._emitTelemetry(); },
  getTelemetrySnapshot() { const b = this.kernel?.e?.memory?.buffer?.byteLength || 0, mib = Number((b / 1048576).toFixed(2)), w = this._writable() ? this.appWindows.size : 0, a = this.lastBoot?.aosd1_digest ||
    this.manifest?.aosd1_sha256 || this.manifest?.aosd1_digest || '', s = a ? a.slice(0, 12) : 'unbooted';
    return { visible: this.telemetryVisible, fps: this.telemetryFps, wasmMemBytes: b, wasmMemMiB: mib, activeWindows: w, aosd1Short: s, text: `FPS:${this.telemetryFps} | Wasm:${mib.toFixed(1)}MiB | Win:${w} | AOSD1:${s}` }; },
  _stopTracks() { for (const t of this.activeTracks) { try { t.stop(); } catch (_) {} } this.activeTracks = []; },
  _retireWorker(ep, w) { if (w) { try { w.terminate(); } catch (_) {} } if (this.workers.get(ep) === w) this.workers.delete(ep); if (this.workerMeta.get(ep)?.worker === w) this.workerMeta.delete(ep); },
  createFilesEntry(rawName, content = '') { const p = this.fsMode === 'live' ? this._createLiveFilesEntry(rawName, content) : createFilesEntryViaBridge(this, rawName, content); this._lastFilesCreate = p.catch(() => ({ ...ERR_STATE }));
    return p; },
  _presentKernelFrame(r) { if (!r?.ok || !r.fb_w || !r.fb_h) return r; this.curW = r.fb_w; this.curH = r.fb_h; if (r.lock_state !== undefined) this.locked = r.lock_state !== 1;
    this._notifyCamera(Array.isArray(r.indicators) && r.indicators.includes('camera')); this._installAndRender(r, this._frameClassOf(r), { ag: r.authority_gen || this.gate.authorityGen, force: false }); return r; },
  _retireFsSurfaces() { const live = this._writable(); if (this.fsMode !== 'live') { if (live && this.appWindows?.has('alien-files')) this._refreshAppFrame('alien-files'); return; } this._staleFsSurfaces = !live;
    if (live) for (const ep of ['alien-files', 'sec-inspector']) if (this.appWindows?.has(ep)) this._refreshAppFrame(ep); },
  async restoreFsPersistence(ms = 1000, opts = {}) { if (!this.fsBridge) this.fsBridge = new DesktopFsBridge(this.kernel, { ...opts, onFence: (r) => this.bumpUiFence(r) }); return await this.fsBridge.restoreOrSeedPersist(ms, opts); },
  mutateFs(fn, opts = {}) { return this.fsBridge ? this.fsBridge.runMutatingOp(fn, opts) : Promise.reject(new Error('ERR_STATE: live DesktopFS not restored')); },
  _afs(port, op, args) { const now = this._nextHostNowMs(), wall = isSafeInt(this._wallDelta) ? Math.max(now, Date.now() - this._wallDelta) : now;
    return this._writable() ? this.kernel.deliverAppFs(this.kernel.execAppFs(port, this._afsReq++, op, args, { nowMs: now, wallMs: wall })) : null; },
  saveLiveNote(text = 'note') { return (this.fsMode !== 'live' || this.locked || this.framedRo) ? Promise.resolve({ ...ERR_STATE }) : this.mutateFs(() => this._afs('shim:files', 'afs_put',
    { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: `note_${Date.now() % 1000000}.md`, tags: ['note'], payload_hex: bytesToHex(TE.encode(String(text).slice(0, 512))) }) ||
    { ...ERR_STATE }).then((r) => { this.bumpUiFence('fs_mutation');
    return r; }); },
  _fileItems() { if (this.fsMode !== 'live') return this.opfs.list();
    if (!this._liveRows && !this.locked && !this.framedRo) { const b = this._afs('shim:files', 'afs_query', { space_id: 1, limit: 12 });
      this._liveRows = b?.ok &&
        Array.isArray(b.rows) ? b.rows.map((r) => ({ id: r.obj_id, name: String(r.label || ''), tag: Array.isArray(r.tags) && r.tags.length ? String(r.tags[0]) : '', rgba: ((parseInt(String(r.cid || '0').slice(0, 6), 16) << 8) | 0xff) >>> 0 })) : []; } return this._liveRows || []; },
  _liveSpaceRows() { if (this.fsMode !== 'live' || this.locked || this.framedRo) return [];
    if (!this._liveSpaces) { const b = this._afs('shim:inspector', 'afs_inspect_caps', { cap_offset: 0, cap_limit: 1, snap_offset: 0, snap_limit: 1 });
      this._liveSpaces = b?.ok &&
        Array.isArray(b.spaces) ? b.spaces.map((s) => ({ dom_id: s.space_id, name: `fs:${s.name}${s.op_revoked ? ':REVOKED' : ''}`, hwm_cls: s.min_cls, sinks_ceil: s.obj_count })) : []; } return this._liveSpaces; },
  startEditSelectedFile() { if (!this._writable()) return { ...ERR_STATE }; const item = this.opfs.list()[this.selectedFileIdx]; if (!item) return { ok: false, code: 'ERR_ARG' }; this.filesInputActive = false; this.filesEditActive = true;
    this.filesEditDraft = String(item.content || ''); this._refreshAppFrame('alien-files'); return { ok: true, item }; },
  openFileInPic(target) { if (!this._writable()) return { ...ERR_STATE }; const item = resolveFileTarget(this.opfs.list(), target, this.selectedFileIdx);
    if (!item || !String(item.name || '').toLowerCase().endsWith('.png')) return { ok: false, code: 'ERR_ARG', detail: 'Open in Pic requires a .png file' }; this.picSelectedItemId = item.id; this.photoGranted = item.name;
    const pic = this.launchApp('alien-pic'); this._refreshAppFrame('alien-pic'); this._notifyStatus(`Opened ${item.name} in AlienPic`); return { ok: true, item, pic }; },
  _activePicItem() { const ps = this.getPicGallery(); return ps.find((p) => p.id === this.picSelectedItemId) || (this.photoGranted ? ps.find((p) => p.name === this.photoGranted) : null) || ps[ps.length - 1] || null; },
  selectPicGallery(idx) { if (!this._writable()) return { ...ERR_STATE }; const ps = this.getPicGallery(); if (!isSafeInt(idx) || idx < 0 || idx >= ps.length) return { ok: false, code: 'ERR_ARG' }; this.picSelectedItemId = ps[idx].id;
    this._refreshAppFrame('alien-pic'); return { ok: true, item: ps[idx] }; },
  stopCamera() { return this._guardWritable(() => { this.authEpoch++; this._stopTracks(); void this.v2Shell?.stopSensorSlot?.(3, 'user_stop'); const r = this.kernel.execHostCtrl({ op: 'host_stop_camera' }); this._presentKernelFrame(r);
    if (r?.ok) { this._refreshPicAndInspector(); this._notifyStatus('Camera stopped (CAM pill OFF)'); } return r; }); },
  _appState(ep) { const cidShort = this.workerMeta.get(ep)?.cidShort || '', cols = this.appWindows.get(ep)?.workerCols;
    return ep === 'alien-files' ? { cidShort, ...(cols ? { cols } : {}), backend: this.opfs.backend, items: this._fileItems(), selectedFileIdx: this.selectedFileIdx, decodedTiles: this.decodedTiles,
      filesInputActive: this.filesInputActive, filesNewName: this.filesNewName, filesEditActive: this.filesEditActive, filesEditDraft: this.filesEditDraft } : ep === 'alien-pic' ? { cidShort, camLive: this.camLive,
      camFrames: this.camFrames, photoGranted: this.photoGranted, snapInfo: this.snapInfo, snapRgba: this.snapRgba, gallery: this.getPicGallery(), activePhoto: this._activePicItem() } : ep === 'alien-browser' ? { cidShort,
      url: this.browserUrl, urlDraft: this.browserUrlDraft, urlEditing: this.browserUrlEditing, navCount: this.browserNavCount, error: this.browserError, canBack: this.browserHistIdx > 0,
      canForward: this.browserHistIdx < this.browserHistory.length - 1 } : { cidShort }; },
  _notifyStatus(t) { try { this.onStatusChange?.(t); } catch (_) {} }, _hideDrawers() { try { this.onHideDrawers?.(); } catch (_) {} },
  _notifyCamera(l) { this.camLive = Boolean(l); if (l) this.mediaRecentlyActive = true; try { this.onCameraChange?.(this.camLive); } catch (_) {} },
  _emitTelemetry() { try { this.onTelemetryChange?.(this.getTelemetrySnapshot()); } catch (_) {} }, _clearTransientInput() { this.dragState = this.resizeState = this.overlayPress = null; },
  toggleTelemetryHud() { this.telemetryVisible = !this.telemetryVisible; const s = this.getTelemetrySnapshot(); this._emitTelemetry(); return s; },
  bumpUiFence(r = 'fence') { return this.kernel.bumpFence(r); }, _refreshPicAndInspector() { this._refreshAppFrame('alien-pic');
    this._refreshAppFrame('sec-inspector'); }, _commitBrowserFrames() { this._refreshAppFrame('alien-browser', true); },
  forwardInputEvent(rec) { return (this.halted || this.framedRo || !rec) ? { ...ERR_STATE } : this._guardKernel(() => this.kernel.execHostOp('ui_host_input',
    [rec.kind, rec.x ?? 0, rec.y ?? 0, rec.button ?? 0, rec.viewEpoch || 1, rec.code || ''], this._nextHostNowMs())); },
  handleVisibilityChange(v) { this.v2Shell?.onVisibilityChange?.(Boolean(v)); return this.halted ? { ...ERR_STATE } : this._guardKernel(() => this.kernel.execHostOp('ui_host_visibility', [Boolean(v)], this._nextHostNowMs())); },
  getWindows() { return this.halted ? { ok: false, windows: [] } : this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_windows' })); },
  focusWindow(sid) { return this._guardWritable(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_focus', sid }))); },
  moveWindow(sid, x, y) { return !this._writable() ? { ...ERR_STATE } : (!Number.isFinite(x) ||
    !Number.isFinite(y) ? { ok: false, code: 'ERR_ARG' } : this._guardKernel(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: Math.round(x), y: Math.round(y) })))); },
  toggleLauncher() { return !this._writable() ? { ...ERR_STATE } : this.openOverlay(this.getWindows()?.overlay_mode === 'launcher' ? 'none' : 'launcher', 0); },
  getBrowserState() { return { url: this.browserUrl, error: this.browserError, navCount: this.browserNavCount, canBack: this.browserHistIdx > 0, canForward: this.browserHistIdx < this.browserHistory.length - 1,
    historyLen: this.browserHistory.length }; },
  ensureCertifiedWorker(ep) { return ensureCertifiedWorkerViaBridge(this, ep, APP_META); }, _refreshViaWorker(ep) { return refreshViaWorkerViaBridge(this, ep); },
  decodeFilesTiles() { return decodeFilesTilesViaBridge(this); }, captureCameraSnapshot() { return captureCameraSnapshotViaBridge(this); },
  saveSelectedFileEdit(c, k) { return saveFileEditViaBridge(this, c, k); }, deleteFilesEntry(t) { return deleteFilesEntryViaBridge(this, t); },
  deleteFilesEntryByIndex(i) { return deleteFilesEntryViaBridge(this, { index: i }); }, deleteFilesEntryById(id) { return deleteFilesEntryViaBridge(this, { id }); },
  openFileInPicByIndex(i) { return this.openFileInPic({ index: i }); }, openFileInPicById(id) { return this.openFileInPic({ id }); },
  getPicGallery() { return this.opfs.listPhotos(); }, exportCurrentPng() { return exportCurrentPngViaBridge(this); },
  maximizeWindow(sid) { return maximizeWindowForShim(this, sid); }, restoreWindow(sid) { return restoreWindowForShim(this, sid); },
  toggleMaximizeWindow(sid) { return this.savedWindowGeoms.get(sid)?.mode === 'maximized' ? restoreWindowForShim(this, sid) : maximizeWindowForShim(this, sid); },
  snapWindow(sid, s = 'left', ev = null) { return snapWindowForShim(this, sid, s, ev); }, navigateBrowser(u) { return navigateBrowserForShim(this, u); },
  browserBack() { return stepBrowserHistoryForShim(this, -1); }, browserForward() { return stepBrowserHistoryForShim(this, 1); },
  handleRoutedKey(r, f) { return handleRoutedKeyForShim(this, r, f); }, handleCanvasPointer(r) { return handleCanvasPointerForShim(this, r); },
  _defaultWinGeom(ep) { return defaultWinGeom(ep, this.curW, this.curH, this.kernel); },
});

export async function bootVerifiedDesktop({ fetchFn = globalThis.fetch, kernelFactory = WasmDesktopKernel.fromBytes, shimOpts = {}, w = 512, h = 300, nowMs } = {}) {
  if (typeof fetchFn !== 'function') throw new Error('ERR_STATE: fetch is required for verified desktop boot');
  const fetchOk = async (u, m) => { const r = await fetchFn(u); if (!r?.ok) throw new Error(m); return r; }, chkHex = (v, m) => { if (typeof v !== 'string' || !HEX64_RE.test(v)) throw new Error(m); };
  const manifest = await (await fetchOk('./desktop_manifest.json', 'ERR_CORRUPT: failed to fetch desktop_manifest.json')).json();
  if (!manifest || typeof manifest !== 'object') throw new Error('ERR_CORRUPT: malformed desktop_manifest.json');
  const kCid = manifest.kernel?.cid, a1 = manifest.aosd1_sha256, a2 = manifest.aosd1_digest; chkHex(kCid, 'ERR_CORRUPT: invalid manifest kernel.cid');
  if (manifest.kernel?.file !== undefined && manifest.kernel.file !== 'alien_os_desktop.wasm') throw new Error('ERR_CORRUPT: unexpected manifest kernel.file');
  if (a1 !== undefined) chkHex(a1, 'ERR_CORRUPT: invalid manifest aosd1_sha256'); if (a2 !== undefined) chkHex(a2, 'ERR_CORRUPT: invalid manifest aosd1_digest');
  if (a1 && a2 && a1 !== a2) throw new Error('ERR_CORRUPT: manifest aosd1_sha256/aosd1_digest mismatch');
  const expectedAos = a1 || a2; if (!expectedAos) throw new Error('ERR_CORRUPT: missing manifest aosd1 digest');
  const bytes = new Uint8Array(await (await fetchOk('./alien_os_desktop.wasm', 'ERR_CORRUPT: failed to fetch alien_os_desktop.wasm')).arrayBuffer());
  if ((await sha256HexBrowser(bytes)) !== kCid) throw new Error('ERR_CORRUPT: alien_os_desktop.wasm SHA-256 mismatch');
  const kernel = await kernelFactory(bytes), shim = new DesktopHostShim(kernel, { ...shimOpts, manifest });
  await shim.initBrowserExtras(manifest); const boot = shim.bootDesktop(w, h, nowMs);
  if (!boot?.ok || boot.aosd1_digest !== expectedAos) { shim.haltTrap('ERR_CORRUPT: aosd1_digest mismatch'); throw new Error('ERR_CORRUPT: kernel boot aosd1_digest mismatch'); }
  return { manifest, kernel, shim, boot };
}

if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  window.addEventListener('DOMContentLoaded', async () => {
    const byId = (id) => document.getElementById(id), canvas = byId('desktop-canvas'), stage = byId('canvas-stage'), imeProxy = byId('ime-proxy'), statusEl = byId('shell-status'), passInput = byId('unlock-passphrase'),
      btnCam = byId('btn-camera'), btnStats = byId('btn-stats-hud'), hudEl = byId('telemetry-hud');
    if (!canvas) return;
    const syncBtn = (id, open) => byId(id)?.setAttribute('aria-expanded', open ? 'true' : 'false'), getDims = () => computeStageDims(window, stage), getView = () => measureLiveView(window, document, canvas, stage);
    const drawers = [['attack-lab-panel', 'btn-attack-lab', 'sec-inspector', false, (p, s, cb) => mountAttackLabPanel(p, s, { onClose: cb })], ['browser-v16-panel', 'btn-browser-v16', 'alien-browser', false,
      (p, s, cb) => mountBrowserV16Panel(p, s, s.browserV16, { onClose: cb })], ['alien-key-panel', 'btn-alien-key', '', false, (p, s, cb) => mountAlienKeyPanel(p, s, s.alienVault, { onClose: cb })], ['fs-lab-panel', 'btn-fs-lab',
      'alien-files', true, (p, s, cb) => mountFsLabPanel(p, s, s.fsSync, { onClose: cb })]].map(([id, btn, ep, isFs, mount]) => ({ id, btn, ep, isFs, mount, el: byId(id), mounted: false }));
    let fsLabCtrl = null, shimRef = null;
    const hideDrawers = () => { const was = drawers.some((d) => d.el && !d.el.hidden); for (const d of drawers) { if (d.el) d.el.hidden = true; syncBtn(d.btn, false); } fsLabCtrl?.cleanup(); if (was) shimRef?._scheduleViewportSync?.(); };
    try {
      const d0 = getDims(), params = new URLSearchParams(window.location.search);
      const { kernel, shim, boot } = await bootVerifiedDesktop({ fetchFn: fetch, kernelFactory: WasmDesktopKernel.fromBytes, w: d0.cw, h: d0.ch,
        shimOpts: { framedRo: detectFramedRo(window), canvas, measureView: getView, measureStageDims: getDims, fsMode: params.get('fs') === 'fixture' ? 'demo_fixture' : 'live', onHideDrawers: hideDrawers,
          onUiFenceClear: (r) => fsLabCtrl?.onFence(r), onStatusChange: (t) => { if (statusEl) statusEl.textContent = t; }, onCameraChange: (l) => { if (btnCam) { btnCam.textContent = l ? 'Stop Cam' : 'Camera';
        btnCam.classList.toggle('ctrl-btn-live', Boolean(l)); } }, onTelemetryChange: (sn) => { if (hudEl) { hudEl.hidden = !sn.visible;
        hudEl.textContent = sn.visible ? sn.text : ''; } if (btnStats) { btnStats.setAttribute('aria-pressed', sn.visible ? 'true' : 'false'); btnStats.classList.toggle('ctrl-btn-accent', sn.visible); } } } });
      shimRef = shim;
      if (shim.fsMode === 'live' &&
        !shim.framedRo) { try { await shim.restoreFsPersistence(shim._nextHostNowMs()); } catch (err) { if (statusEl) statusEl.textContent = `AlienFS restore failed: ${String(err?.message || err).slice(0, 60)}`; } const shellBar = byId('shell-bar');
        if (shellBar && shim.fsBridge) shim.recoveryUi = mountRecoveryControls(document, shellBar, shim.fsBridge, (a, res,
          err) => { if (statusEl) statusEl.textContent = err ? `Recovery ${a} failed: ${String(err.message || err).slice(0, 48)}` : (a === 'confirm-export-saved' &&
            res?.confirmed ? 'Export confirmed; Discard Quarantine unlocked.' : `Recovery ${a} ok (reload required)`); }); }
      shim.startTickTimer(250); shim.input.measureView(getView()); shim.v2Shell?.bindDom(document);
      if (isLoopbackHostname(window.location.hostname)) {
        const handle = { getBoot: () => boot, getFramedRo: () => shim.framedRo, getLocked: () => shim.locked, getFrameClass: () => shim.gate.permittedClass, getViewEpoch: () => shim.input.viewEpoch,
          getViewQualified: () => getView().qualified, getDroppedUntrusted: () => shim.input.droppedUntrusted, getInputEvents: () => shim.input.events.slice(), getStatus: () => kernel.execHostCtrl({ op: 'host_status' }),
          getWindows: () => shim.getWindows(), getWorkers: () => Object.fromEntries(shim.workerMeta.entries()), getOpfsBackend: () => shim.opfs.backend, getFilesList: () => shim._fileItems(), getPicGallery: () => shim.getPicGallery(),
          getLastExportedPng: () => shim.lastExportedPng ? { ...shim.lastExportedPng, bytes: undefined, blob: undefined } : null, getBrowserUrl: () => shim.browserUrl, getBrowserState: () => shim.getBrowserState(),
          getWorkerFrames: () => shim.workerFrames, getLastSnap: () => shim.lastSnap ? { ...shim.lastSnap, pngBytes: undefined } : null, getTelemetry: () => shim.getTelemetrySnapshot(),
          getAudioState: () => ({ chimes: shim.chimeCount, workletVerified: shim.audioWorkletVerified }), getBrowserV16State: () => shim.browserV16.getState(), getAlienVaultState: () => shim.alienVault.getRedactedSnapshot(),
          getFsSyncState: () => shim.fsSync.getState() };
        if (params.get('test_harness') === '1') { shim.fsSync.testHarness = true;
          Object.assign(handle, { getAlienVault: () => shim.alienVault, getFsSync: () => shim.fsSync, unlockFixture: (p) => shim.unlockWithFixture(p), recompose: (w, h, o) => shim.recomposeViewport(w, h, o),
            haltTrap: (r) => shim.haltTrap(r), runAttackLabAll: () => runAllAttackScenarios(shim) }); }
        window.__ALIEN_DESKTOP_HOST__ = Object.freeze(handle);
      }
      const bindTrusted = (id, fn) => byId(id)?.addEventListener('click', (e) => { if (e.isTrusted !== true) shim.input.droppedUntrusted++; else fn(e); }), syncDocked = () => { const d = getDims();
        if (!shim.halted && (d.cw !== shim.curW || d.ch !== shim.curH)) shim.recomposeViewport(d.cw, d.ch); shim.input.measureView(getView()); };
      for (const d of drawers) bindTrusted(d.btn, () => { if (!d.el) return; if (!shim._writable()) return hideDrawers(); if (d.ep && !shim.appWindows.has(d.ep)) shim.launchApp(d.ep);
        if (!d.mounted) { const c = d.mount(d.el, shim, () => { syncBtn(d.btn, false); syncDocked(); }); if (d.isFs) fsLabCtrl = c; d.mounted = true; } const open = d.el.hidden;
        for (const o of drawers) if (o.el && o !== d && open) { o.el.hidden = true; syncBtn(o.btn, false); if (o.isFs) fsLabCtrl?.onFence('drawer_hide'); } d.el.hidden = !open; syncBtn(d.btn, open);
        if (d.isFs && fsLabCtrl) { if (open) fsLabCtrl.refresh(); else fsLabCtrl.onFence('drawer_hide'); } syncDocked(); });
      for (const [id, fn] of [['btn-unlock',
        () => { if (!passInput) return; const p = passInput.value; passInput.value = ''; const r = shim.unlockWithFixture(p);
          if (r?.ok) { try { passInput.blur(); } catch (_) {} } else if (statusEl) statusEl.textContent = `Unlock failed (${r ? r.code : 'ERR'})`; }],
        ['btn-launcher', () => shim.toggleLauncher()], ['btn-launch-files', () => shim.launchApp('alien-files')], ['btn-launch-pic', () => shim.launchApp('alien-pic')], ['btn-launch-inspector', () => shim.launchApp('sec-inspector')],
        ['btn-launch-browser', () => shim.launchApp('alien-browser')], ['btn-photo-picker', () => { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_photo', 0); }],
        ['btn-camera', () => { if (shim.camLive) shim.stopCamera(); else { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_cam', 0); } }],
        ['btn-audio-chime', () => shim.playSpeakerChime(660, 140)], ['btn-stats-hud', () => shim.toggleTelemetryHud()], ['btn-sys-menu', () => shim.openOverlay('sak_menu', 0)],
        ['btn-lock-sak', () => shim.triggerSak(shim.input.viewEpoch)]]) bindTrusted(id, fn);
      const onPtr = (e) => { if (e.isTrusted !== true) { shim.input.droppedUntrusted++;
        return; } if (e.type === 'pointerdown') try { canvas.setPointerCapture?.(e.pointerId); } catch (_) {} for (const r of shim.input.onPointerEvent(e, getView(), false)) { shim.forwardInputEvent(r); shim.handleCanvasPointer(r); } };
      for (const t of ['pointerdown', 'pointerup', 'pointermove', 'pointercancel', 'lostpointercapture']) canvas.addEventListener(t, onPtr);
      const dispatchSak = (r) => (r?.kind === 'SAK' ? (shim.triggerSak(r.viewEpoch), true) : r?.sakMenu && !shim.locked ? (shim.openOverlay('sak_menu', 0), true) : false),
        onKey = (e) => { const r = shim.input.onKeyEvent(e, getView(), false);
        if (r && !dispatchSak(r) && shim.handleRoutedKey(r, shim.forwardInputEvent(r))) e.preventDefault?.(); };
      canvas.addEventListener('keydown', onKey); canvas.addEventListener('keyup', onKey);
      window.addEventListener('keydown', (e) => { if (e.target === canvas || e.isTrusted !== true || e.repeat) return;
        if (e.altKey && !e.ctrlKey && !shim.locked && /^(ArrowUp|ArrowLeft|ArrowRight)$/.test(e.code)) { const r = shim.input.onKeyEvent(e, getView(), false); if (r && shim.handleRoutedKey(r, null)) e.preventDefault?.();
          return; } if (e.ctrlKey && e.altKey && (e.code === 'KeyL' || e.key === 'l' || e.key === 'L' || e.code === 'Delete' || e.key === 'Delete' || (e.shiftKey && (e.code === 'Escape' || e.key === 'Escape')) ||
            (!e.shiftKey && (e.code === 'KeyS' || e.key === 's' || e.key === 'S')))) dispatchSak(shim.input.onKeyEvent(e, getView(), false)); });
      if (imeProxy) { imeProxy.addEventListener('compositionstart', () => { shim.input.composing = true; }); imeProxy.addEventListener('compositionend', () => { shim.input.composing = false; }); }
      window.addEventListener('blur', () => { shim._clearTransientInput(); if (imeProxy) { imeProxy.value = ''; try { imeProxy.blur(); } catch (_) {} } shim.input.onBlur(getView()); });
      window.addEventListener('focus', () => shim.input.onFocusRegain(getView(), 0));
      const vpSync = createViewportSyncCoalescer(() => { const d = getDims(); shim.syncViewportChange(d.cw, d.ch, getView()); }), sched = () => vpSync.schedule();
      shim._scheduleViewportSync = sched; window.addEventListener('resize', sched); window.visualViewport?.addEventListener?.('resize', sched); window.visualViewport?.addEventListener?.('scroll', sched);
      if (stage && typeof ResizeObserver === 'function') new ResizeObserver(sched).observe(stage);
      document.addEventListener('visibilitychange', () => { const v = getView(); shim.input.measureView(v); shim.handleVisibilityChange(v.visible); if (v.visible) sched(); });
      const onExit = () => { vpSync.cancel(); shim.destroy({ pagehide: true }); }; window.addEventListener('pagehide', onExit); window.addEventListener('beforeunload', onExit);
    } catch (err) {
      if (statusEl) statusEl.textContent = 'Boot error (fail-closed)'; const ctx = canvas.getContext('2d');
      if (ctx) { ctx.fillStyle = '#1c1010'; ctx.fillRect(0, 0, canvas.width || 390, canvas.height || 300); ctx.fillStyle = '#f85149'; ctx.font = '14px monospace';
        ctx.fillText(`Boot error: ${String(err?.message || err).slice(0, 64)}`, 16, 40); }
    }
  });
}

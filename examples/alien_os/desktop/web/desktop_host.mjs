// examples/alien_os/desktop/web/desktop_host.mjs -- Audited T3-Wasm Host Shim (TCB).
// Zero innerHTML/outerHTML/insertAdjacentHTML; form-factor agnostic (mobile + desktop);
// usable in real browsers AND headless Node v24. Coordinates kernel boot/RPC bridge, W1 presentation
// gate, TCB overlays, certified TC1 Workers, AlienBrowser TabPolicy, WM maximize/snap, live AlienFS
// persistence (DesktopFsBridge), and Telemetry HUD.

import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from './desktop_worklet.mjs';
import { buildAppCompactFrame, buildBrowserSubFrame } from './desktop_worker.mjs';
import { isSafeInt, detectFramedRo, InputNormalizer, clampWindowBounds, computeMaximizeGeom, defaultWinGeom, ALLOWED_BROWSER_PAGES, validateBrowserUrl, navigateBrowserForShim, stepBrowserHistoryForShim, maximizeWindowForShim, restoreWindowForShim, snapWindowForShim, handleCanvasPointerForShim, handleRoutedKeyForShim } from './desktop_wm_input.mjs';
import {
  OpfsPhotoStore, DecoderPoolController, verifyPngBytes, buildExportPngBlob, sha256HexBrowser,
  createFilesEntryViaBridge, saveFileEditViaBridge, deleteFilesEntryViaBridge, exportCurrentPngViaBridge,
  decodeFilesTilesViaBridge, captureCameraSnapshotViaBridge, playSpeakerChimeViaBridge,
  ensureCertifiedWorkerViaBridge, refreshViaWorkerViaBridge,
} from './desktop_media_bridge.mjs';
import { DesktopFsBridge } from './desktop_fs_bridge.mjs';
import { AlienFsSyncBridge, SYNC_ATTACK_KINDS } from './desktop_fs_sync_bridge.mjs';
import { mountFsLabPanel } from './desktop_fs_lab_ui.mjs';
import { AlienVaultBridge, mountAlienKeyPanel } from './desktop_vault_bridge.mjs';
import { HEX64_RE, bytesToHex, qualifyView, WasmDesktopKernel, PresentationGate, computeStageDims, measureLiveView, mountRecoveryControls } from './desktop_core.mjs';
import { ATTACK_SCENARIOS, runAttackScenario, runAllAttackScenarios, mountAttackLabPanel } from './desktop_attack_lab.mjs';
import { V16_LAB_URL, V16_PRESETS, validateV16LabUrl, AlienBrowserV16Bridge, mountBrowserV16Panel } from './desktop_browser_v16_bridge.mjs';
import { createV2Shell } from './desktop_v2_shell.mjs';

export {
  isSafeInt, detectFramedRo, qualifyView, InputNormalizer, clampWindowBounds, computeMaximizeGeom,
  ALLOWED_BROWSER_PAGES, validateBrowserUrl, OpfsPhotoStore, DecoderPoolController, verifyPngBytes,
  buildExportPngBlob, WasmDesktopKernel, PresentationGate, mountRecoveryControls, ATTACK_SCENARIOS,
  runAttackScenario, runAllAttackScenarios, mountAttackLabPanel, V16_LAB_URL, V16_PRESETS,
  validateV16LabUrl, AlienBrowserV16Bridge, mountBrowserV16Panel, SYNC_ATTACK_KINDS, AlienFsSyncBridge, mountFsLabPanel,
};

const TE = new TextEncoder(), ERR_STATE = Object.freeze({ ok: false, code: 'ERR_STATE' });
const APP_META = {
  'alien-files': { dom: 3, workerKey: 'alien_files', label: 'AlienFiles' }, 'alien-term': { dom: 4, workerKey: 'alien_term', label: 'AlienTerm' },
  'alien-browser': { dom: 5, workerKey: 'alien_browser', label: 'AlienBrowser' }, 'alien-pic': { dom: 6, workerKey: 'alien_pic', label: 'AlienPic' },
  'sec-inspector': { dom: 11, workerKey: 'sec_inspector', label: 'Inspector' }, 'ui-decode': { dom: 17, workerKey: 'ui_decode', label: 'UI Decoder' },
};

export const isLoopbackHostname = (h) => h === '127.0.0.1' || h === 'localhost' || h === '[::1]';
export function createViewportSyncCoalescer(onSync, rafFn = (cb) => requestAnimationFrame(cb)) {
  let pending = false, cancelled = false;
  return {
    schedule() { if (pending || cancelled) return false; pending = true; rafFn(() => { pending = false; if (!cancelled) onSync(); }); return true; },
    cancel() { cancelled = true; pending = false; }, isPending() { return pending; },
  };
}

export class DesktopHostShim {
  #authorityGen = 1;
  constructor(kernel, opts = {}) {
    const framedRo = Boolean(opts.framedRo), manifest = opts.manifest || null, canvas = opts.canvas || null;
    const fnOrNull = (f) => (typeof f === 'function' ? f : null);
    Object.assign(this, {
      kernel, framedRo, locked: true, fsMode: opts.fsMode || 'demo_fixture', _nextUiBootId: 7, fsBridge: null,
      _liveRows: null, _liveSpaces: null, _afsReq: 1, curW: 512, curH: 300,
      gate: new PresentationGate(), input: new InputNormalizer(), decoderPool: new DecoderPoolController(2),
      worklet: new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS), opfs: new OpfsPhotoStore({ readOnly: framedRo }),
      manifest, workers: new Map(), workerMeta: new Map(), browserV16: new AlienBrowserV16Bridge({ manifest }),
      alienVault: new AlienVaultBridge({ manifest }), fsSync: new AlienFsSyncBridge({ manifest }), _pendingBoots: new Map(),
      _workerIncSeq: 1, _workerScriptVerified: false, _workerScriptBytes: null, _workerScriptSha256: '',
      _workletScriptBytes: null, _workletScriptSha256: '', destroyed: false, authEpoch: 0,
      workerRpcTimeoutMs: isSafeInt(opts.workerRpcTimeoutMs) && opts.workerRpcTimeoutMs > 0 ? opts.workerRpcTimeoutMs : 4000,
      appWindows: new Map(), savedWindowGeoms: new Map(), activeTracks: [], activeAudioSources: [],
      audioCtx: null, audioWorkletNode: null, audioWorkletVerified: false, chimeCount: 0, camLive: false, camFrames: 0,
      selectedFileIdx: 0, filesInputActive: false, filesNewName: '', filesEditActive: false, filesEditDraft: '',
      workerFrames: 0, browserUrl: 'alien://os/shell', browserUrlDraft: 'alien://os/shell',
      browserUrlEditing: false, browserUrlSelectAll: false, browserNavCount: 0, browserError: '',
      browserHistory: ['alien://os/shell'], browserHistIdx: 0, snapInfo: '', snapRgba: 0x3b6e8cff, lastSnap: null,
      photoGranted: '', picSelectedItemId: 0, lastExportedPng: null, decodedTiles: 0,
      dragState: null, resizeState: null, overlayPress: null, _overlayOpenSubId: 0, lastOverlayPresent: null,
      _workerReqSeq: 1, halted: false, deferredRender: null, mediaRecentlyActive: false,
      lastBoot: null, lastHandoff: null, _lastHostNowMs: 0, _tickTimer: null,
      pendingHandoffKind: 'none', _lastViewQualified: null, _handoffRetryCount: 0, _lastDpr: 0,
      telemetryVisible: false, telemetryFps: 60, _frameStampMs: 0,
      appReqIds: { 'alien-files': 1, 'alien-term': 1, 'alien-browser': 1, 'alien-pic': 1, 'sec-inspector': 1 },
      onUiFenceClear: fnOrNull(opts.onUiFenceClear), _scheduleViewportSync: fnOrNull(opts.scheduleViewportSync),
      onStatusChange: fnOrNull(opts.onStatusChange), onCameraChange: fnOrNull(opts.onCameraChange),
      onTelemetryChange: fnOrNull(opts.onTelemetryChange), onHideDrawers: fnOrNull(opts.onHideDrawers),
      measureStageDimsFn: fnOrNull(opts.measureStageDims), canvas, ctx: canvas ? canvas.getContext('2d') : null,
    });
    if (kernel) kernel.onFence = (reason, gen) => this._onKernelFence(reason, gen);
    this.v2Shell = createV2Shell(this, opts);
    this.measureViewFn = fnOrNull(opts.measureView) || (() => {
      const v = { visible: true, w: this.curW, h: this.curH, backingW: this.curW, backingH: this.curH, cssW: this.curW, cssH: this.curH, dpr: 1, ox: 0, oy: 0, top: !this.framedRo, opener: false, inViewport: true, inStage: true, identityTransform: true, viewEpoch: this.input.viewEpoch };
      return { ...v, qualified: qualifyView(v) };
    });
  }
  _writable() { return !this.halted && !this.framedRo && !this.locked; }
  _guardWritable(fn) { return this._writable() ? this._guardKernel(fn) : { ...ERR_STATE }; }
  _clearHandoff() { this.pendingHandoffKind = 'none'; this._handoffRetryCount = 0; }
  _setPendingHandoff(p, fb) { this.pendingHandoffKind = (p === 'lock' || p === 'neutral' || p === 'none') ? p : fb; this._handoffRetryCount = 0; }
  _fenceSubsystems() { this._hideDrawers(); this.alienVault?.onLockFence(); this.fsSync?.onLockFence(); this.v2Shell?.onLockFence(); this._stopMediaAndAudio(); }
  _findAppBySid(sid) { for (const [ep, info] of this.appWindows.entries()) if (info.sid === sid) return [ep, info]; return [null, null]; }
  _applyManifest(m) { this.manifest = m; this.browserV16.setManifest(m); this.alienVault.setManifest(m); if (this.fsSync) this.fsSync.manifest = m; }
  _resolveNow(nowMs) { return isSafeInt(nowMs) && nowMs >= 0 ? (this._perfDelta = this._wallDelta = null, this._lastHostNowMs = Math.max(this._lastHostNowMs, nowMs)) : this._nextHostNowMs(); }
  _appExec(ep, op, args) { return this.kernel.execJson({ ep, inc: 1, dom: ep, gen: 1, req_id: this.appReqIds[ep]++, body: JSON.stringify({ op, args }) }); }
  _recomposeCurrentStage(opts) { const d = this.measureStageDimsFn ? this.measureStageDimsFn() : { cw: this.curW, ch: this.curH }; return this.recomposeViewport(d.cw, d.ch, opts); }
  _refreshPicAndInspector() { this._refreshAppFrame('alien-pic'); this._refreshAppFrame('sec-inspector'); }
  _installAndRender(r, cls, { ag = r.authority_gen, sub = r.submission_id, w = r.fb_w, h = r.fb_h, stripOk = r.strip_verified === true, force = true } = {}) {
    const reqInds = Array.isArray(r.required_indicators) ? r.required_indicators : [];
    if (force || ag > this.gate.authorityGen || cls !== this.gate.permittedClass || reqInds.join(',') !== [...this.gate.requiredIndicators].join(',')) this.gate.installAuthority(ag, cls, reqInds);
    return this.renderCurrentFramebuffer(w, h, cls, sub, ag, stripOk, r.indicators || []);
  }
  _nextHostNowMs(minMs) {
    const kNow = this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0;
    const pNow = typeof performance?.now === 'function' ? Math.floor(performance.now()) : 0;
    if (!isSafeInt(this._perfDelta)) this._perfDelta = pNow - Math.max(this._lastHostNowMs, kNow);
    const mono = typeof performance?.now === 'function' ? (pNow - this._perfDelta) : (this._lastHostNowMs + 1);
    return (this._lastHostNowMs = Math.max(isSafeInt(minMs) && minMs >= 0 ? minMs : mono, Math.max(this._lastHostNowMs, kNow) + 1));
  }
  tickHost() {
    if (this.halted) return { ...ERR_STATE };
    const now = this._nextHostNowMs(), rawWall = Date.now(), pNow = typeof performance?.now === 'function' ? Math.floor(performance.now()) : 0;
    if (!isSafeInt(this._wallDelta)) { this._wallDelta = rawWall - now; this._wallPerf = pNow; this._wallMono = now; }
    const simDrift = (now - this._wallMono) - (pNow - this._wallPerf);
    if (simDrift > 0) this._wallDelta -= simDrift;
    this._wallPerf = pNow; this._wallMono = now;
    const r = this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_tick', now_ms: now, wall_ms: Math.floor(rawWall - this._wallDelta) }));
    if (r && (r.locked || r.watchdog_gap)) {
      const need = !this.locked || r.watchdog_gap; this.locked = true;
      if (need) { this._fenceSubsystems(); if (!r.watchdog_gap) this.bumpUiFence('watchdog_gap'); this._presentKernelFrame(r); if (!this._inFenceRepaint) this._recomposeCurrentStage({ lockHandoff: true }); }
    }
    if (r?.ok && this.fsMode === 'live' && this._writable()) this._afs('shim:inspector', 'afs_telemetry', {});
    return r;
  }
  startTickTimer(intervalMs = 1000) {
    if (this._tickTimer !== null) return;
    this._tickTimer = setInterval(() => { if (this.halted) this.stopTickTimer(); else { this.tickHost(); this._emitTelemetry(); } }, Math.max(10, isSafeInt(intervalMs) ? intervalMs : 1000));
    this._tickTimer?.unref?.();
  }
  stopTickTimer() { if (this._tickTimer !== null) { clearInterval(this._tickTimer); this._tickTimer = null; } }
  destroy({ pagehide = false } = {}) {
    this.destroyed = true; this.authEpoch++; this._clearHandoff(); this.stopTickTimer(); this.teardownMediaAndWorkers();
    return this.fsBridge ? this.fsBridge.close({ fromPagehide: pagehide }) : Promise.resolve();
  }
  _guardKernel(fn) { try { return fn(); } catch (err) { const msg = String(err?.message || err); this.haltTrap(msg); return { ok: false, code: 'ERR_TRAP', detail: msg }; } }
  _syncCanvasExactDpr(w, h) {
    if (!this.canvas) return;
    const dpr = (typeof window !== 'undefined' && window.devicePixelRatio > 0) ? window.devicePixelRatio : 1;
    if (this.canvas.width !== w || this.canvas.height !== h) { this.canvas.width = w; this.canvas.height = h; }
    if (this.canvas.style) { this.canvas.style.width = `${w / dpr}px`; this.canvas.style.height = `${h / dpr}px`; }
  }
  _notifyStatus(text) { try { this.onStatusChange?.(text); } catch (_) {} }
  _hideDrawers() { try { this.onHideDrawers?.(); } catch (_) {} }
  _notifyCamera(live) { this.camLive = Boolean(live); if (live) this.mediaRecentlyActive = true; try { this.onCameraChange?.(this.camLive); } catch (_) {} }
  _recordFrameTick() {
    const now = typeof performance?.now === 'function' ? performance.now() : 0;
    if (now > 0 && this._frameStampMs > 0) { const dt = now - this._frameStampMs; if (dt >= 4 && dt <= 2000) this.telemetryFps = Math.round(this.telemetryFps * 0.7 + Math.min(120, Math.max(1, 1000 / dt)) * 0.3); }
    this._frameStampMs = now; this._emitTelemetry();
  }
  getTelemetrySnapshot() {
    const memBytes = this.kernel?.e?.memory?.buffer?.byteLength || 0, wasmMemMiB = Number((memBytes / (1024 * 1024)).toFixed(2));
    const activeWindows = this._writable() ? this.appWindows.size : 0;
    const aosd1 = this.lastBoot?.aosd1_digest || this.manifest?.aosd1_sha256 || this.manifest?.aosd1_digest || '';
    const aosd1Short = aosd1 ? aosd1.slice(0, 12) : 'unbooted';
    return { visible: this.telemetryVisible, fps: this.telemetryFps, wasmMemBytes: memBytes, wasmMemMiB, activeWindows, aosd1Short, text: `FPS:${this.telemetryFps} | Wasm:${wasmMemMiB.toFixed(1)}MiB | Win:${activeWindows} | AOSD1:${aosd1Short}` };
  }
  _emitTelemetry() { try { this.onTelemetryChange?.(this.getTelemetrySnapshot()); } catch (_) {} }
  toggleTelemetryHud() { this.telemetryVisible = !this.telemetryVisible; const snap = this.getTelemetrySnapshot(); this._emitTelemetry(); return snap; }
  _clearTransientInput() { this.dragState = this.resizeState = this.overlayPress = null; }
  _stopTracks() { for (const t of this.activeTracks) { try { t.stop(); } catch (_) {} } this.activeTracks = []; }
  _stopMediaAndAudio() {
    this.#authorityGen++; this.authEpoch++; this.worklet.beginRetire();
    this.alienVault?.setAuthEpoch(this.authEpoch); this.fsSync?.setAuthEpoch(this.authEpoch);
    if (this.audioWorkletNode) { try { this.audioWorkletNode.port.postMessage({ type: 'stop' }); this.audioWorkletNode.disconnect(); } catch (_) {} this.audioWorkletNode = null; }
    if (this.audioCtx) { try { this.audioCtx.close(); } catch (_) {} this.audioCtx = null; }
    this._stopTracks();
    for (const s of this.activeAudioSources) { try { s.stop(); s.disconnect(); } catch (_) {} }
    this.activeAudioSources = [];
  }
  _retireWorker(ep, w) { if (w) { try { w.terminate(); } catch (_) {} } if (this.workers.get(ep) === w) this.workers.delete(ep); if (this.workerMeta.get(ep)?.worker === w) this.workerMeta.delete(ep); }
  teardownMediaAndWorkers() {
    this._clearTransientInput(); this._overlayOpenSubId = 0; this.savedWindowGeoms.clear(); this._pendingBoots.clear(); this._fenceSubsystems();
    for (const w of this.workers.values()) { try { w.terminate(); } catch (_) {} }
    this.workers.clear(); this.workerMeta.clear();
    if (this.decoderPool.activeJobId !== 0 && this.decoderPool.abortJob(this.decoderPool.activeJobId)) this.decoderPool.onRetiringSettled();
  }
  async initBrowserExtras(preloadedManifest = null) {
    if (this.framedRo) this.opfs.setReadOnly(true); else await this.opfs.init();
    if (preloadedManifest && typeof preloadedManifest === 'object') return this._applyManifest(preloadedManifest);
    if (this.manifest && typeof this.manifest === 'object') return this._applyManifest(this.manifest);
    if (typeof fetch === 'function' && typeof window !== 'undefined') { try { const resp = await fetch('./desktop_manifest.json'); if (resp.ok) this._applyManifest(await resp.json()); } catch (_) {} }
  }
  playSpeakerChime(freqHz = 660, durationMs = 140) { return playSpeakerChimeViaBridge(this, freqHz, durationMs, () => this.#authorityGen); }
  createFilesEntry(rawName, content = '') {
    const p = this.fsMode === 'live' ? this._createLiveFilesEntry(rawName, content) : createFilesEntryViaBridge(this, rawName, content);
    this._lastFilesCreate = p.catch(() => ({ ...ERR_STATE })); return p;
  }
  async _createLiveFilesEntry(rawName, content = '') {
    if (!this._writable()) return { ...ERR_STATE };
    if (!this.fsBridge) return { ok: false, code: 'ERR_STATE', detail: 'live DesktopFS not restored' };
    const clean = String(rawName || '').trim().replace(/[^A-Za-z0-9._-]/g, '_').slice(0, 24) || `note_${this._fileItems().length + 1}.txt`;
    const r = await this.mutateFs(() => this._afs('shim:files', 'afs_put', { space_id: 1, type_bit: 1, req_cls: 3, req_sinks: 7, label: clean, tags: ['user'], payload_hex: bytesToHex(TE.encode(content ? String(content) : clean)) }) || { ...ERR_STATE });
    if (!r?.ok) return r || { ...ERR_STATE };
    this.filesInputActive = false; this.filesNewName = ''; this.bumpUiFence('fs_mutation');
    const items = this._fileItems(); this.selectedFileIdx = Math.max(0, items.length - 1);
    this._refreshAppFrame('alien-files'); this._notifyStatus(`Created ${clean} (AlienFS gen=${this.fsBridge.writeGen})`);
    return { ok: true, item: items[this.selectedFileIdx] || { id: r.obj_id, name: clean, tag: 'user' }, obj_id: r.obj_id, writeGen: this.fsBridge.writeGen };
  }
  _presentKernelFrame(r) {
    if (!r?.ok || !r.fb_w || !r.fb_h) return r;
    this.curW = r.fb_w; this.curH = r.fb_h; if (r.lock_state !== undefined) this.locked = r.lock_state !== 1;
    this._notifyCamera(Array.isArray(r.indicators) && r.indicators.includes('camera'));
    const cls = r.qstate !== 0 ? 'emergency' : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary')));
    this._installAndRender(r, cls, { ag: r.authority_gen || this.gate.authorityGen, force: false }); return r;
  }
  get uiFenceGen() { return this.kernel.uiFenceGen; }
  bumpUiFence(reason = 'fence') { return this.kernel.bumpFence(reason); }
  _onKernelFence(reason, gen) {
    this._liveRows = this._liveSpaces = this._fsArm = null;
    const isLock = reason === 'kernel_lock' || reason === 'watchdog' || reason === 'watchdog_gap' || reason === 'sak';
    if (isLock || reason === 'quarantine') this._fenceSubsystems();
    if ((this.fsMode === 'live' || reason === 'watchdog_gap') && isLock) this.locked = true;
    this.onUiFenceClear?.(reason, gen);
    if (!this.halted && !this._inFenceRepaint && (reason === 'watchdog' || reason === 'watchdog_gap' || reason === 'kernel_lock' || reason === 'quarantine')) {
      this._inFenceRepaint = true; try { this._recomposeCurrentStage({ lockHandoff: reason !== 'quarantine' }); } finally { this._inFenceRepaint = false; }
    }
    this._retireFsSurfaces();
  }
  _retireFsSurfaces() {
    const live = this._writable();
    if (this.fsMode !== 'live') { if (live && this.appWindows?.has('alien-files')) this._refreshAppFrame('alien-files'); return; }
    this._staleFsSurfaces = !live;
    if (live) for (const ep of ['alien-files', 'sec-inspector']) if (this.appWindows?.has(ep)) this._refreshAppFrame(ep);
  }
  async restoreFsPersistence(nowMs = 1000, opts = {}) {
    if (!this.fsBridge) this.fsBridge = new DesktopFsBridge(this.kernel, { ...opts, onFence: (r) => this.bumpUiFence(r) });
    return await this.fsBridge.restoreOrSeedPersist(nowMs, opts);
  }
  mutateFs(fn, opts = {}) { return this.fsBridge ? this.fsBridge.runMutatingOp(fn, opts) : Promise.reject(new Error('ERR_STATE: live DesktopFS not restored')); }
  _afs(port, op, args) {
    const now = this._nextHostNowMs(), wall = isSafeInt(this._wallDelta) ? Math.max(now, Date.now() - this._wallDelta) : now;
    const reply = this.kernel.execAppFs(port, this._afsReq++, op, args, { nowMs: now, wallMs: wall });
    return this._writable() ? this.kernel.deliverAppFs(reply) : null;
  }
  saveLiveNote(text = 'note') {
    if (this.fsMode !== 'live' || this.locked || this.framedRo) return Promise.resolve({ ...ERR_STATE });
    const label = `note_${Date.now() % 1000000}.md`, payload_hex = bytesToHex(TE.encode(String(text).slice(0, 512)));
    return this.mutateFs(() => this._afs('shim:files', 'afs_put', { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label, tags: ['note'], payload_hex }) || { ...ERR_STATE }).then((r) => { this.bumpUiFence('fs_mutation'); return r; });
  }
  revokeLiveSpaceConfirmed(spaceId = 1) {
    if (this.fsMode !== 'live' || this.locked || this.framedRo || !this.fsBridge) return Promise.resolve({ ...ERR_STATE });
    const now = this._nextHostNowMs(), arm = this._fsArm;
    if (!arm || arm.spaceId !== spaceId || now - arm.at > 10000) {
      const cb = this.kernel.execHostCtrl({ op: 'host_fs_confirm_begin', action: 'revoke_space', space_id: spaceId, now_ms: now });
      this._fsArm = cb?.ok ? { spaceId, at: now, token: cb.confirm_token } : null;
      this._notifyStatus(cb?.ok ? `Click Revoke again to confirm FS Space ${spaceId} revocation` : 'FS revoke unavailable');
      return Promise.resolve({ ok: false, code: 'ERR_STATE', armed: Boolean(this._fsArm) });
    }
    this._fsArm = null;
    return this.mutateFs(() => this.kernel.execHostCtrl({ op: 'host_fs_revoke_space', space_id: spaceId, confirm_token: arm.token, now_ms: this._nextHostNowMs() })).then((r) => { this._notifyStatus(r?.ok ? `FS Space ${spaceId} revoked (durable)` : 'FS revoke failed'); return r; });
  }
  _fileItems() {
    if (this.fsMode !== 'live') return this.opfs.list();
    if (!this._liveRows && !this.locked && !this.framedRo) {
      const body = this._afs('shim:files', 'afs_query', { space_id: 1, limit: 12 });
      this._liveRows = body?.ok && Array.isArray(body.rows) ? body.rows.map((r) => ({ id: r.obj_id, name: String(r.label || ''), tag: Array.isArray(r.tags) && r.tags.length ? String(r.tags[0]) : '', rgba: ((parseInt(String(r.cid || '0').slice(0, 6), 16) << 8) | 0xff) >>> 0 })) : [];
    }
    return this._liveRows || [];
  }
  _liveSpaceRows() {
    if (this.fsMode !== 'live' || this.locked || this.framedRo) return [];
    if (!this._liveSpaces) {
      const body = this._afs('shim:inspector', 'afs_inspect_caps', { cap_offset: 0, cap_limit: 1, snap_offset: 0, snap_limit: 1 });
      this._liveSpaces = body?.ok && Array.isArray(body.spaces) ? body.spaces.map((sp) => ({ dom_id: sp.space_id, name: `fs:${sp.name}${sp.op_revoked ? ':REVOKED' : ''}`, hwm_cls: sp.min_cls, sinks_ceil: sp.obj_count })) : [];
    }
    return this._liveSpaces;
  }

  bootDesktop(w, h, nowMs) {
    return this._guardKernel(() => {
      this.authEpoch++; this.deferredRender = this.overlayPress = null; this._overlayOpenSubId = 0; this.savedWindowGeoms.clear(); this.bumpUiFence('boot');
      const r = (this.lastBoot = this.kernel.boot(this._nextUiBootId++, { w, h, now_ms: this._resolveNow(nowMs), framed_ro: this.framedRo, fs_mode: this.fsMode }));
      this.kernel.bindAppPort('shim:files', { ep: 'alien-files' }); this.kernel.bindAppPort('shim:inspector', { ep: 'sec-inspector' });
      this.framedRo = Boolean(r.framed_ro); if (this.framedRo) this.opfs.setReadOnly(true);
      this.locked = r.lock_state !== 1; this._setPendingHandoff(this.framedRo ? 'none' : r.pending_handoff, this.locked ? 'lock' : 'none');
      const bootDpr = this.measureViewFn()?.dpr; if (typeof bootDpr === 'number' && Number.isFinite(bootDpr) && bootDpr > 0) this._lastDpr = bootDpr;
      this.curW = r.fb_w || w; this.curH = r.fb_h || h;
      this._installAndRender(r, this.framedRo ? 'teardown' : 'lock', {
        ag: r.authority_gen || 1, sub: r.submission_id || 1, w: r.fb_w || w, h: r.fb_h || h,
        stripOk: r.strip_verified === true && r.ok === true,
      });
      this._notifyStatus(this.framedRo ? 'Read-Only (Framed)' : 'Locked'); return r;
    });
  }
  _finishSettledDraw(wr, frameClass, submissionId, authorityGen, snap1) {
    const sr = this.gate.settleDraw(wr.drawId, wr.written ? 'report' : 'cancelled', snap1);
    if (sr.settledNow) this._lastViewQualified = Boolean(sr.qualified);
    if (this.halted || this.framedRo || authorityGen < this.gate.authorityGen) return sr;
    const needOverlay = this._overlayOpenSubId > 0 && submissionId >= this._overlayOpenSubId, lockOrNeutral = frameClass === 'lock' || frameClass === 'neutral';
    if (sr.settledNow && (lockOrNeutral || needOverlay)) {
      if (lockOrNeutral) this._lastHostNowMs = Math.max(this._lastHostNowMs, this.kernel && isSafeInt(this.kernel._lastNowMs) ? this.kernel._lastNowMs : 0);
      const reportNow = lockOrNeutral ? this._lastHostNowMs : (typeof requestAnimationFrame === 'function' ? this._nextHostNowMs() : this._lastHostNowMs);
      const rep = this.kernel.execHostCtrl({ op: 'host_report_present', sub_id: submissionId, auth_gen: authorityGen, frame_class: frameClass, verified: sr.qualified === true, view_epoch: isSafeInt(snap1?.viewEpoch) ? snap1.viewEpoch : this.input.viewEpoch, now_ms: reportNow });
      if (lockOrNeutral) this.lastHandoff = rep; if (needOverlay) this.lastOverlayPresent = rep;
      if (rep?.ok && !this.halted && !this.framedRo && authorityGen === this.gate.authorityGen) {
        if (frameClass === 'neutral' && rep.latched === true && rep.lock_state === 1) {
          if (this.gate.installAuthority(authorityGen, 'ordinary', [...this.gate.requiredIndicators])) {
            this.locked = false; this._clearHandoff();
            if (this.fsMode === 'live') this._guardKernel(() => this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]));
            this._notifyStatus('Unlocked'); this._emitTelemetry(); if (this._staleFsSurfaces) queueMicrotask(() => this._retireFsSurfaces());
          }
        } else {
          this.locked = rep.lock_state !== 1;
          if (frameClass === 'lock' && rep.latched === true && (rep.lock_state === 0 || rep.lock_state === 2)) {
            this._clearHandoff(); if (rep.lock_state === 2) { this._notifyStatus('Locked'); this._emitTelemetry(); }
          } else if (lockOrNeutral && !sr.qualified && !rep.latched && snap1?.qualified === true && this.pendingHandoffKind !== 'none' && this._handoffRetryCount < 8) {
            if (this._scheduleViewportSync) this._scheduleViewportSync();
            else if (typeof requestAnimationFrame === 'function') requestAnimationFrame(() => { if (!this.destroyed) this.syncViewportChange(this.curW, this.curH, this.measureViewFn()); });
          }
        }
      }
    }
    if (!this.halted && this.deferredRender && this.gate.activeDrawId === 0) {
      const d = this.deferredRender; this.deferredRender = null;
      if (d.authorityGen === this.gate.authorityGen && d.frameClass === this.gate.permittedClass) this._guardKernel(() => this.renderCurrentFramebuffer(d.w, d.h, d.frameClass, d.submissionId, d.authorityGen, d.stripVerified, d.indicators));
    }
    return sr;
  }
  renderCurrentFramebuffer(w, h, frameClass, submissionId, authorityGen, stripVerified, indicators = []) {
    if (this.halted) return { written: false, reason: 'HALTED' };
    if (!Number.isFinite(w) || !Number.isFinite(h)) return { written: false, reason: 'BAD_DIMS' };
    const cw = Math.max(512, Math.min(1280, Math.floor(w))), ch = Math.max(200, Math.min(800, Math.floor(h)));
    const rgba = this.kernel.readFramebufferRgba(cw, ch); this._syncCanvasExactDpr(cw, ch);
    const wr = this.gate.tryWriteCut({ authorityGen, frameClass, submissionId, stripVerified: Boolean(stripVerified), indicators, rgba, w: cw, h: ch }, this.measureViewFn(), (frame) => {
      if (this.canvas && this.ctx) { this._syncCanvasExactDpr(frame.w, frame.h); const img = this.ctx.createImageData(frame.w, frame.h); img.data.set(frame.rgba); this.ctx.putImageData(img, 0, 0); }
      this._recordFrameTick();
    });
    if (!wr.written && wr.reason === 'SLOT_BUSY') this.deferredRender = { w: cw, h: ch, frameClass, submissionId, authorityGen, stripVerified, indicators };
    if (typeof requestAnimationFrame === 'function') requestAnimationFrame(() => this._guardKernel(() => this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, this.measureViewFn())));
    else this._finishSettledDraw(wr, frameClass, submissionId, authorityGen, this.measureViewFn());
    return { ...wr, w: cw, h: ch, rgbaLen: rgba.length };
  }
  unlockWithFixture(passphrase, nowMs) {
    if (this.framedRo || this.halted) return { ...ERR_STATE };
    return this._guardKernel(() => {
      const r = this.kernel.execHostCtrl({ op: 'host_unlock', passphrase, now_ms: this._resolveNow(nowMs) });
      if (r.ok) {
        this.deferredRender = null; this.curW = r.fb_w; this.curH = r.fb_h; this.locked = r.lock_state !== 1;
        this._setPendingHandoff(r.pending_handoff, r.lock_state === 4 ? 'neutral' : 'none'); this._installAndRender(r, 'neutral');
        if (this.lastHandoff?.ok && this.lastHandoff.latched_kind === 'neutral') return { ...r, lock_state: this.lastHandoff.lock_state, handoff_latched: this.lastHandoff.latched === true };
      }
      return r;
    });
  }
  recomposeViewport(w, h, opts = {}) {
    if (this.halted) return { ...ERR_STATE };
    return this._guardKernel(() => {
      const resized = w !== this.curW || h !== this.curH || Boolean(opts.viewEpochBumped);
      if (resized) this.overlayPress = null;
      const r = this.kernel.execHostCtrl({ op: 'host_recompose', w, h, cam_ind: Boolean(opts.camInd), mic_ind: Boolean(opts.micInd), title: opts.title || '', body: opts.body || '', lock_handoff: Boolean(opts.lockHandoff), view_epoch_bumped: resized });
      if (r.ok) {
        const wasUnlocked = !this.locked; this.curW = r.fb_w; this.curH = r.fb_h; this.locked = r.lock_state !== 1;
        if ((wasUnlocked && this.locked) || r.qstate !== 0) this._fenceSubsystems();
        if (this.locked || r.qstate !== 0 || this.framedRo) this._overlayOpenSubId = 0; else if (resized && this._overlayOpenSubId > 0) this._overlayOpenSubId = r.submission_id;
        this._notifyCamera(Array.isArray(r.indicators) && r.indicators.includes('camera'));
        if (r.pending_handoff === 'lock' || r.pending_handoff === 'neutral') {
          if (this.pendingHandoffKind !== r.pending_handoff || resized || opts.lockHandoff) this._handoffRetryCount = 0;
          this.pendingHandoffKind = r.pending_handoff; this.deferredRender = null;
          if (this.gate.activeDrawId !== 0) this.gate.settleDraw(this.gate.activeDrawId, 'cancelled', null);
        } else if (r.pending_handoff === 'none' || r.lock_state === 1 || this.framedRo || r.qstate !== 0) this._clearHandoff();
        this._installAndRender(r, r.qstate !== 0 ? 'emergency' : (this.framedRo ? 'teardown' : (r.lock_state === 4 ? 'neutral' : (this.locked ? 'lock' : 'ordinary'))));
      }
      return r;
    });
  }
  syncViewportChange(w, h, view) {
    if (this.destroyed || this.halted) return { ok: false, recomposed: false, reason: 'stopped' };
    if (!view || typeof view !== 'object') return { ok: false, recomposed: false, reason: 'bad_view' };
    if (!view.top && !this.framedRo) { this.latchLateFramedRo(); return { ok: true, recomposed: true, reason: 'framed_ro' }; }
    const prevQ = this._lastViewQualified, curQ = Boolean(view.qualified), curDpr = typeof view.dpr === 'number' && Number.isFinite(view.dpr) && view.dpr > 0 ? view.dpr : 0;
    const dprChanged = curDpr > 0 && this._lastDpr > 0 && Math.abs(curDpr - this._lastDpr) > 0.001; if (curDpr > 0) this._lastDpr = curDpr;
    const dimsChanged = (isSafeInt(w) && isSafeInt(h) && (w !== this.curW || h !== this.curH)) || dprChanged;
    const handoffPending = !this.framedRo && (this.pendingHandoffKind === 'neutral' || this.pendingHandoffKind === 'lock');
    if (!(handoffPending && curQ && this.gate.activeDrawId !== 0)) this._lastViewQualified = curQ;
    if (dimsChanged || (handoffPending && curQ && prevQ === false && this.gate.activeDrawId === 0 && this._handoffRetryCount < 8)) {
      if (!dimsChanged) this._handoffRetryCount++;
      const rec = this.recomposeViewport(isSafeInt(w) && isSafeInt(h) ? w : this.curW, isSafeInt(w) && isSafeInt(h) ? h : this.curH, dprChanged ? { viewEpochBumped: true } : {});
      this.input.measureView(this.measureViewFn()); return { ok: true, recomposed: true, reason: dimsChanged ? 'resize' : 'handoff_retry', rec };
    }
    this.input.measureView(view); return { ok: true, recomposed: false, reason: 'noop' };
  }
  forwardInputEvent(rec) { return (this.halted || this.framedRo || !rec) ? { ...ERR_STATE } : this._guardKernel(() => this.kernel.execHostOp('ui_host_input', [rec.kind, rec.x ?? 0, rec.y ?? 0, rec.button ?? 0, rec.viewEpoch || 1, rec.code || ''], this._nextHostNowMs())); }
  triggerSak(viewEpoch = 1) {
    if (this.halted || this.framedRo) return { ...ERR_STATE };
    return this._guardKernel(() => {
      this.dragState = this.resizeState = this.overlayPress = null; this._overlayOpenSubId = 0; this._fenceSubsystems();
      const r = this.kernel.execHostOp('ui_host_sak', [1, viewEpoch], this._nextHostNowMs());
      if (r.status === 'OK') { this.locked = true; this._notifyCamera(false); this.deferredRender = null; this._notifyStatus('Locked (SAK)'); this._recomposeCurrentStage({ lockHandoff: true }); }
      return r;
    });
  }
  handleVisibilityChange(visible) { this.v2Shell?.onVisibilityChange?.(Boolean(visible)); return this.halted ? { ...ERR_STATE } : this._guardKernel(() => this.kernel.execHostOp('ui_host_visibility', [Boolean(visible)], this._nextHostNowMs())); }
  getWindows() { return this.halted ? { ok: false, windows: [] } : this._guardKernel(() => this.kernel.execHostCtrl({ op: 'host_windows' })); }
  focusWindow(sid) { return this._guardWritable(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_focus', sid }))); }
  moveWindow(sid, x, y) { return !this._writable() ? { ...ERR_STATE } : (!Number.isFinite(x) || !Number.isFinite(y) ? { ok: false, code: 'ERR_ARG' } : this._guardKernel(() => this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: Math.round(x), y: Math.round(y) })))); }
  resizeWindow(sid, w, h) {
    if (!this._writable()) return { ...ERR_STATE };
    if (!Number.isFinite(w) || !Number.isFinite(h)) return { ok: false, code: 'ERR_ARG' };
    return this._guardKernel(() => {
      this.tickHost();
      const [foundEp, foundInfo] = this._findAppBySid(sid);
      const r = this.kernel.execHostCtrl({ op: 'host_wm_resize', sid, w: Math.round(w), h: Math.round(h), no_compose: Boolean(foundEp) });
      if (!r?.ok) return r;
      if (foundEp && foundInfo) {
        foundInfo.w = r.w; foundInfo.h = r.h;
        if (isSafeInt(r.configure_seq) && r.configure_seq > 0) foundInfo.cfgSeq = r.configure_seq;
        if (foundEp === 'alien-browser' && isSafeInt(r.sub_sid) && r.sub_sid > 0) {
          Object.assign(foundInfo, { subSid: r.sub_sid, subW: r.sub_w, subH: r.sub_h });
          this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: r.sub_sid, seq: 1, compact: buildBrowserSubFrame(1, r.sub_w, r.sub_h, this._appState('alien-browser')) });
        }
        if (foundInfo.surfaceHandle > 0 && foundEp !== 'sec-inspector') this._appExec(foundEp, 'ui_configure_ack', [foundInfo.surfaceHandle, foundInfo.cfgSeq]);
        this._refreshAppFrame(foundEp); return r;
      }
      return this._presentKernelFrame(r);
    });
  }
  startEditSelectedFile() {
    if (!this._writable()) return { ...ERR_STATE };
    const item = this.opfs.list()[this.selectedFileIdx]; if (!item) return { ok: false, code: 'ERR_ARG' };
    this.filesInputActive = false; this.filesEditActive = true; this.filesEditDraft = String(item.content || '');
    this._refreshAppFrame('alien-files'); return { ok: true, item };
  }
  openFileInPic(target) {
    if (!this._writable()) return { ...ERR_STATE };
    const items = this.opfs.list();
    let item = null;
    if (target === undefined) item = items[this.selectedFileIdx] || null;
    else if (target && typeof target === 'object') {
      if (Object.prototype.hasOwnProperty.call(target, 'id')) item = isSafeInt(target.id) ? (items.find((x) => x.id === target.id) || null) : null;
      else if (Object.prototype.hasOwnProperty.call(target, 'index')) item = (isSafeInt(target.index) && target.index >= 0 && target.index < items.length) ? items[target.index] : null;
      else if (Object.prototype.hasOwnProperty.call(target, 'name')) item = items.find((x) => x.name === String(target.name || '')) || null;
    } else if (typeof target === 'string') item = items.find((x) => x.name === target) || null;
    else if (typeof target === 'number') item = isSafeInt(target) ? (items.find((x) => x.id === target) || null) : null;
    if (!item || !String(item.name || '').toLowerCase().endsWith('.png')) return { ok: false, code: 'ERR_ARG', detail: 'Open in Pic requires a .png file' };
    this.picSelectedItemId = item.id; this.photoGranted = item.name;
    const lr = this.launchApp('alien-pic'); this._refreshAppFrame('alien-pic');
    this._notifyStatus(`Opened ${item.name} in AlienPic`); return { ok: true, item, pic: lr };
  }
  _activePicItem() { const photos = this.getPicGallery(); return photos.find((p) => p.id === this.picSelectedItemId) || (this.photoGranted ? photos.find((p) => p.name === this.photoGranted) : null) || photos[photos.length - 1] || null; }
  selectPicGallery(idx) {
    if (!this._writable()) return { ...ERR_STATE };
    const photos = this.getPicGallery(); if (!isSafeInt(idx) || idx < 0 || idx >= photos.length) return { ok: false, code: 'ERR_ARG' };
    this.picSelectedItemId = photos[idx].id; this._refreshAppFrame('alien-pic'); return { ok: true, item: photos[idx] };
  }
  getBrowserState() { return { url: this.browserUrl, error: this.browserError, navCount: this.browserNavCount, canBack: this.browserHistIdx > 0, canForward: this.browserHistIdx < this.browserHistory.length - 1, historyLen: this.browserHistory.length }; }
  _commitBrowserFrames() {
    const info = this.appWindows.get('alien-browser');
    if (info && info.subSid > 0) {
      info.frameSeq = (info.frameSeq || 1) + 1;
      this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.subSid, seq: info.frameSeq, compact: buildBrowserSubFrame(info.frameSeq, info.subW || (info.w - 20), info.subH || Math.max(60, info.h - 76), this._appState('alien-browser')) });
    }
    this._refreshAppFrame('alien-browser');
  }
  closeWindow(sid) {
    return this._guardWritable(() => {
      this.savedWindowGeoms.delete(sid);
      const [foundEp, foundInfo] = this._findAppBySid(sid);
      if (foundEp && foundInfo?.surfaceHandle > 0 && foundEp !== 'sec-inspector' && this._appExec(foundEp, 'ui_surface_destroy', [foundInfo.surfaceHandle]).status === 'OK') {
        this.appWindows.delete(foundEp); if (foundEp === 'alien-term') this.v2Shell?.onTermWindowClosed?.();
        const rec = this.recomposeViewport(this.curW, this.curH);
        this._notifyStatus(`Closed ${APP_META[foundEp].label}`); return { ...rec, closed_sid: sid, via: 'ui_surface_destroy' };
      }
      const r = this.kernel.execHostCtrl({ op: 'host_wm_close', sid });
      if (r?.ok && foundEp) { this.appWindows.delete(foundEp); if (foundEp === 'alien-term') this.v2Shell?.onTermWindowClosed?.(); }
      this._presentKernelFrame(r); if (r?.ok) this._notifyStatus(`Closed window #${sid}`); return r;
    });
  }
  openOverlay(mode, targetRef = 0) {
    return this._guardWritable(() => {
      this.dragState = this.resizeState = this.overlayPress = this.lastOverlayPresent = null;
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_open', mode, target_ref: targetRef, now_ms: this._nextHostNowMs() });
      if (r?.ok) {
        this._overlayOpenSubId = mode === 'none' ? 0 : (r.overlay_open_sub_id || r.submission_id || 0);
        this._notifyStatus(mode === 'none' ? 'Desktop ready' : `TCB Overlay: ${mode}`); this._presentKernelFrame(r);
        const pms = this.lastOverlayPresent?.ok ? (this.lastOverlayPresent.overlay_presented_ms || 0) : 0;
        return { ...r, overlay_presented_ms: pms, overlay_shown_ms: pms };
      }
      return r;
    });
  }
  toggleLauncher() { return !this._writable() ? { ...ERR_STATE } : this.openOverlay(this.getWindows()?.overlay_mode === 'launcher' ? 'none' : 'launcher', 0); }
  actOnOverlay(action, item = '', nowMs) {
    return this._guardWritable(() => {
      const t = isSafeInt(nowMs) ? Math.max(nowMs, this._lastHostNowMs + 1) : this._nextHostNowMs();
      this._lastHostNowMs = Math.max(this._lastHostNowMs, t);
      const r = this.kernel.execHostCtrl({ op: 'host_overlay_action', action, item, now_ms: t, view_epoch: this.input.viewEpoch });
      if (!r?.ok) return r;
      this._overlayOpenSubId = 0; this.overlayPress = null; this._presentKernelFrame(r);
      if (r.decision === 'launch' && r.launch_app) this.launchApp(r.launch_app);
      else if (r.decision === 'allowed' && r.cam_live) { this.camFrames++; this._refreshPicAndInspector(); void this.v2Shell?.startSensorSlot?.(3); this._notifyStatus('Camera LIVE (TCB CAM pill ON)'); }
      else if (r.decision === 'allowed' && r.mic_live) { this._refreshPicAndInspector(); void this.v2Shell?.startSensorSlot?.(4); this._notifyStatus('Mic LIVE (TCB MIC pill ON)'); }
      else if (r.decision === 'allowed' && r.photo_granted) { this.photoGranted = r.photo_granted; const m = this.opfs.getItem(r.photo_granted); if (m) this.picSelectedItemId = m.id; this._refreshAppFrame('alien-pic'); this._notifyStatus(`Photo granted: ${r.photo_granted}`); }
      else if (r.decision === 'revoked') { this.authEpoch++; this._refreshPicAndInspector(); this._notifyStatus(`Revoked grant #${r.revoked_ref}`); }
      else if (r.decision === 'sak_lock') return this.triggerSak(this.input.viewEpoch);
      else if (r.decision === 'stop_cam') { this.authEpoch++; void this.v2Shell?.stopSensorSlot?.(3, 'user_stop'); this._refreshPicAndInspector(); this._notifyStatus('Camera stopped'); }
      else if (r.decision === 'open_inspector') this.launchApp('sec-inspector');
      return r;
    });
  }
  stopCamera() {
    return this._guardWritable(() => {
      this.authEpoch++; this._stopTracks(); void this.v2Shell?.stopSensorSlot?.(3, 'user_stop');
      const r = this.kernel.execHostCtrl({ op: 'host_stop_camera' }); this._presentKernelFrame(r);
      if (r?.ok) { this._refreshPicAndInspector(); this._notifyStatus('Camera stopped (CAM pill OFF)'); }
      return r;
    });
  }
  _appState(ep, inspRows = [], grants = []) {
    const cidShort = this.workerMeta.get(ep)?.cidShort || '';
    if (ep === 'alien-files') return { cidShort, backend: this.opfs.backend, items: this._fileItems(), selectedFileIdx: this.selectedFileIdx, decodedTiles: this.decodedTiles, filesInputActive: this.filesInputActive, filesNewName: this.filesNewName, filesEditActive: this.filesEditActive, filesEditDraft: this.filesEditDraft };
    if (ep === 'alien-pic') return { cidShort, camLive: this.camLive, camFrames: this.camFrames, photoGranted: this.photoGranted, snapInfo: this.snapInfo, snapRgba: this.snapRgba, gallery: this.getPicGallery(), activePhoto: this._activePicItem() };
    if (ep === 'alien-browser') return { cidShort, url: this.browserUrl, urlDraft: this.browserUrlDraft, urlEditing: this.browserUrlEditing, navCount: this.browserNavCount, error: this.browserError, canBack: this.browserHistIdx > 0, canForward: this.browserHistIdx < this.browserHistory.length - 1 };
    return { cidShort, inspRows, grants };
  }
  _buildInspectorFrame(seq, w, h) {
    const iRes = this._appExec('sec-inspector', 'ui_inspect', [1, 1, 0]);
    const rows = [...this._liveSpaceRows(), ...(iRes?.status === 'OK' && Array.isArray(iRes.result?.rows) ? iRes.result.rows : [])];
    const ws = this.getWindows();
    return { iRes, rows, compact: buildAppCompactFrame('sec-inspector', seq, w, h, this._appState('sec-inspector', rows, Array.isArray(ws?.grants) ? ws.grants : [])) };
  }
  _refreshAppFrame(ep) {
    const info = this.appWindows.get(ep); if (!info || !this._writable()) return;
    this.tickHost(); info.frameSeq = (info.frameSeq || 1) + 1;
    if (ep === 'sec-inspector') { this._presentKernelFrame(this.kernel.execHostCtrl({ op: 'host_commit_tcb_frame', sid: info.sid, seq: info.frameSeq, compact: this._buildInspectorFrame(info.frameSeq, info.w, info.h).compact })); return; }
    if (this._appExec(ep, 'ui_commit', [info.surfaceHandle, info.frameSeq, 1, buildAppCompactFrame(ep, info.frameSeq, info.w, info.h, this._appState(ep))])?.status === 'OK') this.recomposeViewport(this.curW, this.curH);
  }
  launchApp(appName) {
    return this._guardWritable(() => {
      const ep = (APP_META[appName] && appName !== 'ui-decode') ? appName : 'alien-files', existing = this.appWindows.get(ep);
      if (existing) {
        if (this.getWindows()?.windows?.some((w) => w.sid === existing.sid)) { this.focusWindow(existing.sid); this._refreshAppFrame(ep); return { ok: true, status: 'OK', sid: existing.sid, surface_handle: existing.surfaceHandle, focused: true }; }
        this.appWindows.delete(ep);
      }
      const geom = this._defaultWinGeom(ep);
      if (ep === 'sec-inspector') {
        const { iRes, rows, compact } = this._buildInspectorFrame(1, geom.w, geom.h);
        const rc = this.kernel.execHostCtrl({ op: 'host_create_inspector_window', x: geom.x, y: geom.y, w: geom.w, h: geom.h, compact }); if (!rc?.ok) return iRes;
        this.appWindows.set(ep, { sid: rc.sid, surfaceHandle: 0, cfgSeq: 1, frameSeq: 1, w: geom.w, h: geom.h });
        this._presentKernelFrame(rc); this._notifyStatus(`Inspector: ${rows.length} rows`);
        this.ensureCertifiedWorker(ep).then((wm) => { if (wm) this._refreshViaWorker(ep); }).catch(() => {});
        return { ...iRes, ok: true, sid: rc.sid, fb_sha256: rc.fb_sha256 };
      }
      const meta = APP_META[ep], gm = this.kernel.execHostCtrl({ op: 'host_mint_gesture', dom: meta.dom, gen: 1, sid: 0 });
      const r1 = this._appExec(ep, 'ui_surface_create', [1, 0, geom.w, geom.h, (gm?.ok && isSafeInt(gm.gesture)) ? gm.gesture : 0]); if (r1.status !== 'OK') return r1;
      const sh = r1.result.surface_handle, cseq = r1.result.configure_seq, r2 = this._appExec(ep, 'ui_configure_ack', [sh, cseq]); if (r2.status !== 'OK') return r2;
      const r3 = this._appExec(ep, 'ui_commit', [sh, 1, 1, buildAppCompactFrame(ep, 1, geom.w, geom.h, this._appState(ep))]); if (r3.status !== 'OK') return r3;
      const matching = (this.getWindows()?.windows || []).filter((w) => w.dom === meta.dom && w.kind === 0), sid = matching.length > 0 ? matching[matching.length - 1].sid : 0;
      const winRec = { sid, surfaceHandle: sh, inputHandle: r1.result.input_handle || 0, cfgSeq: cseq, frameSeq: 1, w: geom.w, h: geom.h, subSid: 0, subW: 0, subH: 0 };
      this.appWindows.set(ep, winRec);
      if (sid > 0) { this.kernel.execHostCtrl({ op: 'host_wm_move', sid, x: geom.x, y: geom.y, no_compose: true }); this.kernel.execHostCtrl({ op: 'host_wm_focus', sid, no_compose: true }); }
      let subSid = 0;
      if (ep === 'alien-browser' && sid > 0) {
        const sw = geom.w - 20, shSub = Math.max(80, geom.h - 76), rs = this.kernel.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: sid, rel_x: 10, rel_y: 50, w: sw, h: shSub, compact: buildBrowserSubFrame(1, sw, shSub, this._appState(ep)), no_compose: true });
        if (rs?.ok) { subSid = rs.sub_sid; Object.assign(winRec, { subSid, subW: sw, subH: shSub }); }
      }
      const rec = this.recomposeViewport(this.curW, this.curH); this._notifyStatus(`Launched ${meta.label}`);
      this.ensureCertifiedWorker(ep).then(async (wm) => { if (!wm || this.locked || this.halted) return; if (ep === 'alien-files') await this.decodeFilesTiles(); await this._refreshViaWorker(ep); }).catch(() => {});
      return { ok: true, status: 'OK', surface_handle: sh, sid, sub_sid: subSid, fb_sha256: rec.fb_sha256 };
    });
  }
  latchLateFramedRo(camInd = false, micInd = false) {
    this._hideDrawers(); this.framedRo = true; this.locked = true; this.deferredRender = null; this._clearHandoff();
    this.opfs.setReadOnly(true); this.teardownMediaAndWorkers();
    return this._guardKernel(() => {
      const r = this.kernel.execHostCtrl({ op: 'host_framed_latch', cam_ind: camInd, mic_ind: micInd });
      if (r.ok) { this.curW = r.fb_w; this.curH = r.fb_h; this._installAndRender(r, 'teardown'); this._notifyStatus('Read-Only (Framed)'); }
      return r;
    });
  }
  haltTrap(reason = 'kernel trap') {
    this._hideDrawers(); this.halted = true; this.stopTickTimer(); this.deferredRender = null; this._clearHandoff();
    this.gate.installAuthority(this.gate.authorityGen + 100, 'emergency', []); this.teardownMediaAndWorkers(); this._notifyStatus('Halted');
    if (this.canvas && this.ctx) {
      this.ctx.fillStyle = '#1c1010'; this.ctx.fillRect(0, 0, this.canvas.width || 512, this.canvas.height || 300);
      this.ctx.fillStyle = '#f85149'; this.ctx.font = 'bold 16px monospace'; this.ctx.fillText('AlienOS Halted (Emergency Takeover)', 16, 48);
      this.ctx.fillStyle = '#f0f6fc'; this.ctx.font = '13px monospace'; this.ctx.fillText(`Reason: ${String(reason).slice(0, 48)}`, 16, 76);
      if (this.mediaRecentlyActive) this.ctx.fillText('Notice: camera or microphone was recently active.', 16, 104);
    }
    return { halted: true, mediaRecentlyActive: this.mediaRecentlyActive };
  }
}

Object.assign(DesktopHostShim.prototype, {
  ensureCertifiedWorker(ep) { return ensureCertifiedWorkerViaBridge(this, ep, APP_META); }, _refreshViaWorker(ep) { return refreshViaWorkerViaBridge(this, ep); },
  decodeFilesTiles() { return decodeFilesTilesViaBridge(this); }, captureCameraSnapshot() { return captureCameraSnapshotViaBridge(this); },
  saveSelectedFileEdit(c, k) { return saveFileEditViaBridge(this, c, k); }, deleteFilesEntry(t) { return deleteFilesEntryViaBridge(this, t); },
  deleteFilesEntryByIndex(idx) { return deleteFilesEntryViaBridge(this, { index: idx }); }, deleteFilesEntryById(id) { return deleteFilesEntryViaBridge(this, { id }); },
  openFileInPicByIndex(idx) { return this.openFileInPic({ index: idx }); }, openFileInPicById(id) { return this.openFileInPic({ id }); },
  getPicGallery() { return this.opfs.listPhotos(); }, exportCurrentPng() { return exportCurrentPngViaBridge(this); },
  maximizeWindow(sid) { return maximizeWindowForShim(this, sid); }, restoreWindow(sid) { return restoreWindowForShim(this, sid); },
  toggleMaximizeWindow(sid) { return this.savedWindowGeoms.get(sid)?.mode === 'maximized' ? restoreWindowForShim(this, sid) : maximizeWindowForShim(this, sid); },
  snapWindow(sid, side = 'left', ev = null) { return snapWindowForShim(this, sid, side, ev); }, navigateBrowser(url) { return navigateBrowserForShim(this, url); },
  browserBack() { return stepBrowserHistoryForShim(this, -1); }, browserForward() { return stepBrowserHistoryForShim(this, 1); },
  handleRoutedKey(rec, fwd) { return handleRoutedKeyForShim(this, rec, fwd); }, handleCanvasPointer(rec) { return handleCanvasPointerForShim(this, rec); },
  _defaultWinGeom(ep) { return defaultWinGeom(ep, this.curW, this.curH); },
});

// Fail-closed browser boot: verify desktop_manifest.json + alien_os_desktop.wasm SHA-256 + boot.aosd1_digest.
export async function bootVerifiedDesktop({ fetchFn = globalThis.fetch, kernelFactory = WasmDesktopKernel.fromBytes, shimOpts = {}, w = 512, h = 300, nowMs } = {}) {
  if (typeof fetchFn !== 'function') throw new Error('ERR_STATE: fetch is required for verified desktop boot');
  const fetchOk = async (u, msg) => { const r = await fetchFn(u); if (!r?.ok) throw new Error(msg); return r; };
  const checkHex = (v, msg) => { if (typeof v !== 'string' || !HEX64_RE.test(v)) throw new Error(msg); };
  const manifest = await (await fetchOk('./desktop_manifest.json', 'ERR_CORRUPT: failed to fetch desktop_manifest.json')).json();
  if (!manifest || typeof manifest !== 'object') throw new Error('ERR_CORRUPT: malformed desktop_manifest.json');
  const kCid = manifest.kernel?.cid, a1 = manifest.aosd1_sha256, a2 = manifest.aosd1_digest;
  checkHex(kCid, 'ERR_CORRUPT: invalid manifest kernel.cid');
  if (manifest.kernel?.file !== undefined && manifest.kernel.file !== 'alien_os_desktop.wasm') throw new Error('ERR_CORRUPT: unexpected manifest kernel.file');
  if (a1 !== undefined) checkHex(a1, 'ERR_CORRUPT: invalid manifest aosd1_sha256');
  if (a2 !== undefined) checkHex(a2, 'ERR_CORRUPT: invalid manifest aosd1_digest');
  if (a1 && a2 && a1 !== a2) throw new Error('ERR_CORRUPT: manifest aosd1_sha256/aosd1_digest mismatch');
  const expectedAos = a1 || a2; if (!expectedAos) throw new Error('ERR_CORRUPT: missing manifest aosd1 digest');
  const bytes = new Uint8Array(await (await fetchOk('./alien_os_desktop.wasm', 'ERR_CORRUPT: failed to fetch alien_os_desktop.wasm')).arrayBuffer());
  if ((await sha256HexBrowser(bytes)) !== kCid) throw new Error('ERR_CORRUPT: alien_os_desktop.wasm SHA-256 mismatch');
  const kernel = await kernelFactory(bytes), shim = new DesktopHostShim(kernel, { ...shimOpts, manifest });
  await shim.initBrowserExtras(manifest);
  const boot = shim.bootDesktop(w, h, nowMs);
  if (!boot?.ok || boot.aosd1_digest !== expectedAos) { shim.haltTrap('ERR_CORRUPT: aosd1_digest mismatch'); throw new Error('ERR_CORRUPT: kernel boot aosd1_digest mismatch'); }
  return { manifest, kernel, shim, boot };
}

// Auto-boot when loaded directly in a browser page (not when imported by Node tests).
if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  window.addEventListener('DOMContentLoaded', async () => {
    const byId = (id) => document.getElementById(id), canvas = byId('desktop-canvas'), stage = byId('canvas-stage'), imeProxy = byId('ime-proxy');
    const statusEl = byId('shell-status'), passInput = byId('unlock-passphrase'), btnCamera = byId('btn-camera'), btnStats = byId('btn-stats-hud'), hudEl = byId('telemetry-hud');
    if (!canvas) return;
    const syncBtn = (id, open) => byId(id)?.setAttribute('aria-expanded', open ? 'true' : 'false');
    const getDims = () => computeStageDims(window, stage), getView = () => measureLiveView(window, document, canvas, stage);
    const drawers = [
      { id: 'attack-lab-panel', btn: 'btn-attack-lab', ep: 'sec-inspector', mount: (p, sh, cb) => mountAttackLabPanel(p, sh, { onClose: cb }) },
      { id: 'browser-v16-panel', btn: 'btn-browser-v16', ep: 'alien-browser', mount: (p, sh, cb) => mountBrowserV16Panel(p, sh, sh.browserV16, { onClose: cb }) },
      { id: 'alien-key-panel', btn: 'btn-alien-key', ep: '', mount: (p, sh, cb) => mountAlienKeyPanel(p, sh, sh.alienVault, { onClose: cb }) },
      { id: 'fs-lab-panel', btn: 'btn-fs-lab', ep: 'alien-files', isFs: true, mount: (p, sh, cb) => mountFsLabPanel(p, sh, sh.fsSync, { onClose: cb }) },
    ].map((d) => ({ ...d, el: byId(d.id), mounted: false }));
    let fsLabCtrl = null, shimRef = null;
    const hideDrawers = () => {
      const wasOpen = drawers.some((d) => d.el && !d.el.hidden);
      for (const d of drawers) { if (d.el) d.el.hidden = true; syncBtn(d.btn, false); }
      fsLabCtrl?.cleanup(); if (wasOpen) shimRef?._scheduleViewportSync?.();
    };
    try {
      const d0 = getDims(), params = new URLSearchParams(window.location.search);
      const { kernel, shim, boot } = await bootVerifiedDesktop({
        fetchFn: fetch, kernelFactory: WasmDesktopKernel.fromBytes, w: d0.cw, h: d0.ch,
        shimOpts: {
          framedRo: detectFramedRo(window), canvas, measureView: getView, measureStageDims: getDims,
          fsMode: params.get('fs') === 'fixture' ? 'demo_fixture' : 'live', onHideDrawers: hideDrawers, onUiFenceClear: (r) => fsLabCtrl?.onFence(r),
          onStatusChange: (txt) => { if (statusEl) statusEl.textContent = txt; },
          onCameraChange: (live) => { if (btnCamera) { btnCamera.textContent = live ? 'Stop Cam' : 'Camera'; btnCamera.classList.toggle('ctrl-btn-live', Boolean(live)); } },
          onTelemetryChange: (snap) => {
            if (hudEl) { hudEl.hidden = !snap.visible; hudEl.textContent = snap.visible ? snap.text : ''; }
            if (btnStats) { btnStats.setAttribute('aria-pressed', snap.visible ? 'true' : 'false'); btnStats.classList.toggle('ctrl-btn-accent', snap.visible); }
          },
        },
      });
      shimRef = shim;
      if (shim.fsMode === 'live' && !shim.framedRo) {
        try { await shim.restoreFsPersistence(shim._nextHostNowMs()); } catch (err) { if (statusEl) statusEl.textContent = `AlienFS restore failed: ${String(err?.message || err).slice(0, 60)}`; }
        const shellBar = byId('shell-bar');
        if (shellBar && shim.fsBridge) {
          shim.recoveryUi = mountRecoveryControls(document, shellBar, shim.fsBridge, (action, res, err) => {
            if (statusEl) statusEl.textContent = err ? `Recovery ${action} failed: ${String(err.message || err).slice(0, 48)}` : (action === 'confirm-export-saved' && res?.confirmed ? 'Export confirmed; Discard Quarantine unlocked.' : `Recovery ${action} ok (reload required)`);
          });
        }
      }
      shim.startTickTimer(250); shim.input.measureView(getView()); shim.v2Shell?.bindDom(document);
      if (isLoopbackHostname(window.location.hostname)) {
        const handle = {
          getBoot: () => boot, getFramedRo: () => shim.framedRo, getLocked: () => shim.locked, getFrameClass: () => shim.gate.permittedClass,
          getViewEpoch: () => shim.input.viewEpoch, getViewQualified: () => getView().qualified, getDroppedUntrusted: () => shim.input.droppedUntrusted,
          getInputEvents: () => shim.input.events.slice(), getStatus: () => kernel.execHostCtrl({ op: 'host_status' }), getWindows: () => shim.getWindows(),
          getWorkers: () => Object.fromEntries(shim.workerMeta.entries()), getOpfsBackend: () => shim.opfs.backend, getFilesList: () => shim._fileItems(),
          getPicGallery: () => shim.getPicGallery(), getLastExportedPng: () => shim.lastExportedPng ? { ...shim.lastExportedPng, bytes: undefined, blob: undefined } : null,
          getBrowserUrl: () => shim.browserUrl, getBrowserState: () => shim.getBrowserState(), getWorkerFrames: () => shim.workerFrames,
          getLastSnap: () => shim.lastSnap ? { ...shim.lastSnap, pngBytes: undefined } : null, getTelemetry: () => shim.getTelemetrySnapshot(),
          getAudioState: () => ({ chimes: shim.chimeCount, workletVerified: shim.audioWorkletVerified }), getBrowserV16State: () => shim.browserV16.getState(),
          getAlienVaultState: () => shim.alienVault.getRedactedSnapshot(), getFsSyncState: () => shim.fsSync.getState(),
        };
        if (params.get('test_harness') === '1') {
          shim.fsSync.testHarness = true;
          Object.assign(handle, { getAlienVault: () => shim.alienVault, getFsSync: () => shim.fsSync, unlockFixture: (p) => shim.unlockWithFixture(p), recompose: (w, h, o) => shim.recomposeViewport(w, h, o), haltTrap: (r) => shim.haltTrap(r), runAttackLabAll: () => runAllAttackScenarios(shim) });
        }
        window.__ALIEN_DESKTOP_HOST__ = Object.freeze(handle);
      }
      const bindTrusted = (id, fn) => byId(id)?.addEventListener('click', (ev) => { if (ev.isTrusted !== true) shim.input.droppedUntrusted++; else fn(ev); });
      const syncDocked = () => { const d = getDims(); if (!shim.halted && (d.cw !== shim.curW || d.ch !== shim.curH)) shim.recomposeViewport(d.cw, d.ch); shim.input.measureView(getView()); };
      for (const d of drawers) bindTrusted(d.btn, () => {
        if (!d.el) return; if (!shim._writable()) { hideDrawers(); return; }
        if (d.ep && !shim.appWindows.has(d.ep)) shim.launchApp(d.ep);
        if (!d.mounted) { const ctrl = d.mount(d.el, shim, () => { syncBtn(d.btn, false); syncDocked(); }); if (d.isFs) fsLabCtrl = ctrl; d.mounted = true; }
        const open = d.el.hidden;
        for (const o of drawers) if (o.el && o !== d && open) { o.el.hidden = true; syncBtn(o.btn, false); if (o.isFs) fsLabCtrl?.onFence('drawer_hide'); }
        d.el.hidden = !open; syncBtn(d.btn, open); if (d.isFs && fsLabCtrl) { if (open) fsLabCtrl.refresh(); else fsLabCtrl.onFence('drawer_hide'); }
        syncDocked();
      });
      for (const [id, fn] of [
        ['btn-unlock', () => { if (!passInput) return; const p = passInput.value; passInput.value = ''; const r = shim.unlockWithFixture(p); if (r?.ok) { try { passInput.blur(); } catch (_) {} } else if (statusEl) statusEl.textContent = `Unlock failed (${r ? r.code : 'ERR'})`; }],
        ['btn-launcher', () => shim.toggleLauncher()], ['btn-launch-files', () => shim.launchApp('alien-files')], ['btn-launch-pic', () => shim.launchApp('alien-pic')],
        ['btn-launch-inspector', () => shim.launchApp('sec-inspector')], ['btn-launch-browser', () => shim.launchApp('alien-browser')],
        ['btn-photo-picker', () => { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_photo', 0); }],
        ['btn-camera', () => { if (shim.camLive) shim.stopCamera(); else { if (!shim.appWindows.has('alien-pic')) shim.launchApp('alien-pic'); shim.openOverlay('consent_cam', 0); } }],
        ['btn-audio-chime', () => shim.playSpeakerChime(660, 140)], ['btn-stats-hud', () => shim.toggleTelemetryHud()],
        ['btn-sys-menu', () => shim.openOverlay('sak_menu', 0)], ['btn-lock-sak', () => shim.triggerSak(shim.input.viewEpoch)],
      ]) bindTrusted(id, fn);
      const onPtr = (ev) => {
        if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; }
        if (ev.type === 'pointerdown') try { canvas.setPointerCapture?.(ev.pointerId); } catch (_) {}
        for (const rec of shim.input.onPointerEvent(ev, getView(), false)) { shim.forwardInputEvent(rec); shim.handleCanvasPointer(rec); }
      };
      for (const t of ['pointerdown', 'pointerup', 'pointermove', 'pointercancel', 'lostpointercapture']) canvas.addEventListener(t, onPtr);
      const dispatchSak = (rec) => { if (rec?.kind === 'SAK') { shim.triggerSak(rec.viewEpoch); return true; } if (rec?.sakMenu && !shim.locked) { shim.openOverlay('sak_menu', 0); return true; } return false; };
      const onKey = (ev) => { const rec = shim.input.onKeyEvent(ev, getView(), false); if (rec && !dispatchSak(rec) && shim.handleRoutedKey(rec, shim.forwardInputEvent(rec))) ev.preventDefault?.(); };
      canvas.addEventListener('keydown', onKey); canvas.addEventListener('keyup', onKey);
      window.addEventListener('keydown', (ev) => {
        if (ev.target === canvas || ev.isTrusted !== true || ev.repeat) return;
        if (ev.altKey && !ev.ctrlKey && !shim.locked && /^(ArrowUp|ArrowLeft|ArrowRight)$/.test(ev.code)) { const rec = shim.input.onKeyEvent(ev, getView(), false); if (rec && shim.handleRoutedKey(rec, null)) ev.preventDefault?.(); return; }
        if (!ev.ctrlKey || !ev.altKey) return;
        const isSak = ev.code === 'KeyL' || ev.key === 'l' || ev.key === 'L' || ev.code === 'Delete' || ev.key === 'Delete' || (ev.shiftKey && (ev.code === 'Escape' || ev.key === 'Escape'));
        if (isSak || (!ev.shiftKey && (ev.code === 'KeyS' || ev.key === 's' || ev.key === 'S'))) dispatchSak(shim.input.onKeyEvent(ev, getView(), false));
      });
      if (imeProxy) { imeProxy.addEventListener('compositionstart', () => { shim.input.composing = true; }); imeProxy.addEventListener('compositionend', () => { shim.input.composing = false; }); }
      window.addEventListener('blur', () => { shim._clearTransientInput(); if (imeProxy) { imeProxy.value = ''; try { imeProxy.blur(); } catch (_) {} } shim.input.onBlur(getView()); });
      window.addEventListener('focus', () => shim.input.onFocusRegain(getView(), 0));
      const viewportSync = createViewportSyncCoalescer(() => { const d = getDims(); shim.syncViewportChange(d.cw, d.ch, getView()); }), scheduleViewportSync = () => viewportSync.schedule();
      shim._scheduleViewportSync = scheduleViewportSync;
      window.addEventListener('resize', scheduleViewportSync);
      window.visualViewport?.addEventListener?.('resize', scheduleViewportSync); window.visualViewport?.addEventListener?.('scroll', scheduleViewportSync);
      if (stage && typeof ResizeObserver === 'function') new ResizeObserver(scheduleViewportSync).observe(stage);
      document.addEventListener('visibilitychange', () => { const v = getView(); shim.input.measureView(v); shim.handleVisibilityChange(v.visible); if (v.visible) scheduleViewportSync(); });
      const onPageExit = () => { viewportSync.cancel(); shim.destroy({ pagehide: true }); };
      window.addEventListener('pagehide', onPageExit); window.addEventListener('beforeunload', onPageExit);
    } catch (err) {
      if (statusEl) statusEl.textContent = 'Boot error (fail-closed)';
      const ctx = canvas.getContext('2d');
      if (ctx) { ctx.fillStyle = '#1c1010'; ctx.fillRect(0, 0, canvas.width || 390, canvas.height || 300); ctx.fillStyle = '#f85149'; ctx.font = '14px monospace'; ctx.fillText(`Boot error: ${String(err?.message || err).slice(0, 64)}`, 16, 40); }
    }
  });
}

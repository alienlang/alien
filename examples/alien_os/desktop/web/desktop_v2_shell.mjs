// examples/alien_os/desktop/web/desktop_v2_shell.mjs -- AlienOS Desktop V2 Shell Host Controller
// (WM 2.0 authoritative TCB snap & work-area reclamp, stamped pointer ingress/dispatch,
// Capability Clipboard TCB Paste flow, and lazy SHA-256-pinned AlienStore installer).
//
// Zero external dependencies; pure ES module runnable in browsers and Node v24.

import { DesktopStoreBridge, copyPrivateBytes } from './desktop_store_bridge.mjs';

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

export class DesktopV2Shell {
  constructor(shim, opts = {}) {
    this.shim = shim;
    this.opts = opts;
    this.storeBridge = null; // Strictly lazy (V2-COLD-0): 0 cold fetches on boot!
    this.viewportSuspended = false;
    this.lastSnapModes = new Map();
    this.storeWorkers = new Map();
    this._dom = null;
  }

  _execCtrl(op, args, extra = {}) {
    if (!this.shim || !this.shim.kernel) return { ok: false, code: 'ERR_STATE', detail: 'no kernel' };
    const r = this.shim._guardKernel(() => this.shim.kernel.execHostCtrl({ op, args, ...extra }));
    if (r && typeof r === 'object') r.ok = Boolean(r.ok);
    return r;
  }

  // Authoritative TCB WM 2.0 snap-tiling (never host-computed x=0!).
  snapWindow(sid, side = 'left') {
    if (!this.shim || this.shim.halted || this.shim.framedRo || this.shim.locked) return null;
    let mode = WM_SNAP_LEFT;
    if (typeof side === 'number') mode = side;
    else if (side === 'right') mode = WM_SNAP_RIGHT;
    else if (side === 'max' || side === 'maximize') mode = WM_SNAP_MAX;
    else if (side === 'none' || side === 'restore') mode = WM_SNAP_NONE;
    const prev = this.lastSnapModes.get(sid) || WM_SNAP_NONE;
    const reqMode = (mode === WM_SNAP_MAX && prev === WM_SNAP_MAX) ? WM_SNAP_NONE : mode;
    const r = this._execCtrl('ui_wm_snap', [sid, reqMode]);
    if (r && r.ok) {
      this.lastSnapModes.set(sid, reqMode);
      if (typeof this.shim._presentFromKernel === 'function') this.shim._presentFromKernel(r);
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
      if (!r.viewport_suspended && typeof this.shim._presentFromKernel === 'function') this.shim._presentFromKernel(r);
    }
    return r;
  }

  // Route a normalized pointer record through kernel ingress stamping & ordered dispatch.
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
      const dr = this._execCtrl('ui_ptr_dispatch', [
        ev.kind, ev.pointer_id, ev.ptr_type, ev.contact_btn, ev.press_seq,
        Array.isArray(ev.held_seqs) ? ev.held_seqs : [], Boolean(ev.retired_all),
        ev.x, ev.y, ev.ev_us, sid, mode,
      ]);
      dispatched.push(dr);
    }
    return { ok: true, ingress: ing, dispatched };
  }

  drainPointerQueue(minLiveSeq) {
    return this._execCtrl('ui_ptr_drain', [minLiveSeq]);
  }

  // Capability Clipboard TCB helpers.
  clipWrite(dom, gen, payload, gestureTok, surfHandle = 0) {
    return this._execCtrl('ui_clip_write', [String(payload), gestureTok, surfHandle], { dom, gen });
  }

  clipRead(dom, gen, mode = 0) {
    return this._execCtrl('ui_clip_read', [mode], { dom, gen });
  }

  clipPastePrompt(dstDom = 0, dstGen = 0) {
    const r = this._execCtrl('ui_clip_paste_prompt', [dstDom, dstGen]);
    if (r && r.ok) {
      r.uniform = Boolean(r.uniform);
      r.unconfirmable = Boolean(r.unconfirmable);
    }
    return r;
  }

  clipGrantMint(activationOk = 1, root18Ok = 1, receiptUnused = 1) {
    return this._execCtrl('ui_clip_grant_mint', [activationOk, root18Ok, receiptUnused]);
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

  // Full lazy hybrid-verified AlienStore install pipeline (verify -> stage -> consent -> commit -> finalize).
  async installPackageBytes(rawPkgBytes, anchorObjOrStr, opts = {}) {
    const bridge = this.ensureStoreBridge(opts);
    const report = await bridge.verifyPackageBytes(rawPkgBytes, anchorObjOrStr);
    if (!report || !report.ok) {
      return { ok: false, stage: 'verify', code: report?.code || 'ERR_VERIFY', report };
    }
    const wire = splitAospkg2Wire(rawPkgBytes);
    if (!wire.ok) return { ok: false, stage: 'wire', code: wire.code, detail: wire.detail };
    const stg = this._execCtrl('ui_store_stage', [], {
      manifest_hex: wire.manifestHex,
      wasm_hex: wire.wasmHex,
      report,
    });
    if (!stg || !stg.ok) return { ok: false, stage: 'stage', code: stg?.code || 'ERR_PERM', res: stg };
    const allow = opts.confirmFn ? await opts.confirmFn(report, stg) : (opts.autoConfirm !== false);
    const dec = this._execCtrl('ui_store_consent_decide', [Boolean(allow), 1]);
    if (!dec || !dec.ok || !dec.decided) {
      return { ok: false, stage: 'consent', code: 'ERR_CANCELLED', res: dec };
    }
    const com = this._execCtrl('ui_store_commit', [stg.op_id, stg.reserved_dom]);
    if (!com || !com.ok) return { ok: false, stage: 'commit', code: com?.code || 'ERR_STALE', res: com };
    let workerRes = null;
    if (typeof opts.launchWorker === 'function') {
      workerRes = await opts.launchWorker(wire.wasmBytes, com.launch_token, report);
      if (!workerRes || !workerRes.ok) {
        return { ok: false, stage: 'worker', code: workerRes?.code || 'ERR_WASM_ABI', worker: workerRes };
      }
    }
    const fin = this._execCtrl('ui_store_relaunch', ['finalize', com.launch_token.token_id, report.wasm_sha256]);
    if (!fin || !fin.ok) return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
    return { ok: true, report, staged: stg, committed: com, published: fin, worker: workerRes };
  }

  relaunchStoreApp(appId) {
    return this._execCtrl('ui_store_relaunch', [appId]);
  }

  uninstallStoreApp(appId) {
    const w = this.storeWorkers.get(appId);
    if (w && typeof w.terminate === 'function') { try { w.terminate(); } catch (_) {} }
    this.storeWorkers.delete(appId);
    return this._execCtrl('ui_store_uninstall', [appId]);
  }

  listStoreApps() {
    return this._execCtrl('ui_store_list', []);
  }

  bindDom(doc = globalThis.document) {
    if (!doc || typeof doc.getElementById !== 'function') return;
    this._dom = {
      banner: doc.getElementById('viewport-too-small-banner'),
      btnStore: doc.getElementById('btn-alien-store'),
      btnPaste: doc.getElementById('btn-tcb-paste'),
      drawer: doc.getElementById('v2-shell-drawer'),
    };
    if (this._dom.btnPaste) {
      this._dom.btnPaste.addEventListener('click', () => { this.clipPastePrompt(); });
    }
    if (this._dom.btnStore && this._dom.drawer) {
      this._dom.btnStore.addEventListener('click', () => {
        this._dom.drawer.hidden = !this._dom.drawer.hidden;
      });
    }
    this._updateViewportBanner();
  }

  _updateViewportBanner() {
    if (this._dom && this._dom.banner) {
      this._dom.banner.hidden = !this.viewportSuspended;
    }
  }

  destroy() {
    for (const w of this.storeWorkers.values()) {
      if (w && typeof w.terminate === 'function') { try { w.terminate(); } catch (_) {} }
    }
    this.storeWorkers.clear();
    if (this.storeBridge) { this.storeBridge.destroy(); this.storeBridge = null; }
  }
}

export function createV2Shell(shim, opts = {}) {
  return new DesktopV2Shell(shim, opts);
}

// examples/alien_os/desktop/web/desktop_v2_shell.mjs -- AlienOS Desktop V2 Shell Host Controller
// (WM 2.0 authoritative TCB snap & work-area reclamp, kernel-queued stamped pointer dispatch,
// Capability Clipboard TCB Paste modal, and lazy SHA-256-pinned chunked AlienStore installer).
//
// Zero external dependencies; zero DOM HTML sinks (createElement/textContent only).

import { DesktopStoreBridge, copyPrivateBytes } from './desktop_store_bridge.mjs';
import { validateWorkerWasmSchema } from './desktop_worker.mjs';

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

const DOM_TO_EP = { 3: 'alien-files', 5: 'alien-browser', 6: 'alien-pic', 11: 'sec-inspector' };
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
    this.viewportSuspended = false;
    this.lastSnapModes = new Map();
    this.storeWorkers = new Map();
    this.storeWasmCache = new Map();
    this._dom = null;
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
    const bridge = this.ensureStoreBridge(opts);
    const report = await bridge.verifyPackageBytes(rawPkgBytes, anchorObjOrStr);
    if (!report || !report.ok) {
      return { ok: false, stage: 'verify', code: report?.code || 'ERR_VERIFY', report };
    }
    const wire = splitAospkg2Wire(rawPkgBytes);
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

  // Full relaunch flow: mint token -> boot verified TC1 Worker -> finalize full 6-field launch tuple.
  async relaunchAndBootStoreApp(appId, opts = {}) {
    const rel = this.relaunchStoreApp(appId);
    if (!rel || !rel.ok || !rel.launch_token) return { ok: false, stage: 'relaunch', code: rel?.code || 'ERR_STATE', res: rel };
    const tok = rel.launch_token;
    let wasmBytes = this.storeWasmCache.get(appId) || null;
    if (!wasmBytes && typeof opts.loadAppWasmBytes === 'function') wasmBytes = await opts.loadAppWasmBytes(appId);
    if (!wasmBytes && typeof fetch === 'function') {
      const sd = this.shim?.manifest?.store_demo || {};
      const resp = await fetch(`./${sd.wasm_file || 'alien_calc.wasm'}`);
      if (resp.ok) wasmBytes = new Uint8Array(await resp.arrayBuffer());
    }
    if (!wasmBytes) return { ok: false, stage: 'worker', code: 'ERR_STATE', detail: 'app wasm bytes unavailable' };
    const launchFn = typeof opts.launchWorker === 'function' ? opts.launchWorker : (wb, t) => this._launchVerifiedStoreWorker(wb, t);
    const wres = await launchFn(wasmBytes, tok);
    if (!wres || !wres.ok) return { ok: false, stage: 'worker', code: wres?.code || 'ERR_WASM_ABI', worker: wres };
    const fin = this._execCtrl('ui_store_relaunch', [
      'finalize', tok.token_id, tok.wasm_sha256,
      tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen,
    ]);
    if (!fin || !fin.ok) {
      if (wres.worker && typeof wres.worker.terminate === 'function') { try { wres.worker.terminate(); } catch (_) {} }
      return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
    }
    if (wres.worker) this.storeWorkers.set(appId, wres.worker);
    this.storeWasmCache.set(appId, copyPrivateBytes(wasmBytes));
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

  // Terminate and clear all Store Workers and hide V2 overlays on lock/SAK/watchdog/teardown fence.
  onLockFence() {
    for (const w of this.storeWorkers.values()) {
      if (w && typeof w.terminate === 'function') { try { w.terminate(); } catch (_) {} }
    }
    this.storeWorkers.clear();
    if (this._dom && this._dom.drawer) this._dom.drawer.hidden = true;
  }

  _clearDrawer() {
    if (!this._dom || !this._dom.drawer) return;
    while (this._dom.drawer.firstChild) this._dom.drawer.removeChild(this._dom.drawer.firstChild);
  }

  _openPasteModal() {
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
    btnOk.addEventListener('click', () => {
      this.shim?.tickHost?.();
      const mr = this.clipGrantMint(true);
      if (mr && mr.code === 'ERR_TOO_EARLY') return;
      this._dom.drawer.hidden = true;
    });
    btnNo.addEventListener('click', () => { this.shim?.tickHost?.(); this.clipGrantMint(false); this._dom.drawer.hidden = true; });
    row.appendChild(btnOk);
    row.appendChild(btnNo);
    this._dom.drawer.appendChild(row);
    this.clipPastePresent();
    return pr;
  }

  _promptStoreConfirm(report, stg) {
    return new Promise((resolve) => {
      const doc = this._dom?.doc;
      if (!doc || !this._dom?.drawer) { resolve(false); return; }
      this._clearDrawer();
      this._dom.drawer.hidden = false;
      this._dom.drawer.appendChild(el(doc, 'div', `TCB Install Consent: ${report.app_name || report.app_id}`, 'v2-modal-title'));
      this._dom.drawer.appendChild(el(doc, 'div', `Domain #${stg.reserved_dom} | SVN ${report.app_svn} | TC1 Wasm Worker`, 'v2-modal-body'));
      const row = el(doc, 'div', null, 'v2-modal-actions');
      const btnOk = el(doc, 'button', 'Allow Install', 'v2-btn-confirm');
      const btnNo = el(doc, 'button', 'Deny', 'v2-btn-cancel');
      const pres = this.storePresent();
      const presMs = pres?.presented_ms || 0;
      btnOk.addEventListener('click', () => {
        this.shim?.tickHost?.();
        const now = this.shim?.kernel?._lastNowMs || 0;
        if (presMs > 0 && now - presMs < 400) return;
        this._dom.drawer.hidden = true;
        resolve(true);
      });
      btnNo.addEventListener('click', () => { this.shim?.tickHost?.(); this._dom.drawer.hidden = true; resolve(false); });
      row.appendChild(btnOk);
      row.appendChild(btnNo);
      this._dom.drawer.appendChild(row);
    });
  }

  async _installCatalogDemoApp() {
    if (typeof fetch !== 'function') return { ok: false, code: 'ERR_STATE' };
    const sd = this.shim?.manifest?.store_demo || {};
    const [pr, ar] = await Promise.all([
      fetch(`./${sd.pkg_file || 'alien_calc.aospkg2'}`),
      fetch(`./${sd.anchor_file || 'store_anchor.json'}`),
    ]);
    if (!pr.ok || !ar.ok) return { ok: false, code: 'ERR_STATE' };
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
      btnInst.addEventListener('click', () => {
        if (typeof this.opts.onStoreInstallClick === 'function') this.opts.onStoreInstallClick('org.alien.calc');
        else this._installCatalogDemoApp().catch(() => {});
      });
      actions.appendChild(btnInst);
    } else {
      const btnRun = el(doc, 'button', 'Launch', 'v2-btn-confirm');
      btnRun.addEventListener('click', () => { this.relaunchAndBootStoreApp('org.alien.calc').then(() => this.renderStoreCatalog()).catch(() => {}); });
      const btnUn = el(doc, 'button', 'Uninstall', 'v2-btn-cancel');
      btnUn.addEventListener('click', () => { this.uninstallStoreApp('org.alien.calc'); this.renderStoreCatalog(); });
      actions.appendChild(btnRun);
      actions.appendChild(btnUn);
    }
    card.appendChild(actions);
    this._dom.drawer.appendChild(card);
  }

  bindDom(doc = globalThis.document) {
    if (!doc || typeof doc.getElementById !== 'function') return;
    this._dom = {
      doc,
      banner: doc.getElementById('viewport-too-small-banner'),
      btnStore: doc.getElementById('btn-alien-store'),
      btnPaste: doc.getElementById('btn-tcb-paste'),
      drawer: doc.getElementById('v2-shell-drawer'),
    };
    if (this._dom.btnPaste) {
      this._dom.btnPaste.addEventListener('click', () => { this._openPasteModal(); });
    }
    if (this._dom.btnStore && this._dom.drawer) {
      this._dom.btnStore.addEventListener('click', () => {
        const show = this._dom.drawer.hidden;
        this._dom.drawer.hidden = !show;
        if (show) this.renderStoreCatalog();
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
    this.onLockFence();
    this.storeWasmCache.clear();
    if (this.storeBridge) { this.storeBridge.destroy(); this.storeBridge = null; }
  }
}

export function createV2Shell(shim, opts = {}) {
  return new DesktopV2Shell(shim, opts);
}

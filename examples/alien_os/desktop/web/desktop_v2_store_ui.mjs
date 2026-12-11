// examples/alien_os/desktop/web/desktop_v2_store_ui.mjs -- AlienStore AOSPKG2 wire parser,
// chunked staging, verified TC1 Worker launcher, relaunch/boot flow, and TCB consent/catalog DOM helpers.
//
// Zero external dependencies; zero DOM HTML sinks (createElement/textContent only).

import { copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';
import { validateWorkerWasmSchema } from './desktop_worker.mjs';
import { el } from './desktop_v2_term.mjs';

const HEX64_RE = /^[0-9a-f]{64}$/;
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

// Stage manifest + wasm bytes (automatically chunking via ui_store_chunk when > 128 KiB raw, up to 2 MiB).
export function stageWireBytes(shell, manifestBytes, wasmBytes, report) {
  const total = manifestBytes.byteLength + wasmBytes.byteLength;
  if (total > MAX_STAGE_BYTES) return { ok: false, code: 'ERR_LIMIT', detail: 'exceeds 2 MiB AOSPKG2 bound' };
  if (total <= CHUNK_RAW_BYTES) {
    return shell._execCtrl('ui_store_stage', [], {
      manifest_hex: bytesToHex(manifestBytes),
      wasm_hex: bytesToHex(wasmBytes),
      report,
    });
  }
  const rst = shell._execCtrl('ui_store_chunk', ['reset']);
  if (!rst || !rst.ok) return rst;
  for (const [kind, buf] of [['manifest', manifestBytes], ['wasm', wasmBytes]]) {
    for (let off = 0; off < buf.byteLength; off += CHUNK_RAW_BYTES) {
      const slice = buf.subarray(off, Math.min(buf.byteLength, off + CHUNK_RAW_BYTES));
      const cr = shell._execCtrl('ui_store_chunk', [], { kind, chunk_hex: bytesToHex(slice) });
      if (!cr || !cr.ok) return cr;
    }
  }
  return shell._execCtrl('ui_store_stage', [], { manifest_hex: '', wasm_hex: '', report });
}

// Full lazy hybrid-verified AlienStore install pipeline (verify -> stage -> explicit consent -> commit -> real worker -> finalize).
export async function installPackageBytes(shell, rawPkgBytes, anchorObjOrStr, opts = {}) {
  let pkgBytes;
  try {
    pkgBytes = copyPrivateBytes(rawPkgBytes, MAX_STAGE_BYTES);
  } catch (e) {
    return { ok: false, stage: 'wire', code: e?.code || 'ERR_ARG', detail: String(e?.message || e) };
  }
  const bridge = shell.ensureStoreBridge(opts);
  const report = await bridge.verifyPackageBytes(pkgBytes, anchorObjOrStr);
  if (!report || !report.ok) {
    return { ok: false, stage: 'verify', code: report?.code || 'ERR_VERIFY', report };
  }
  const wire = splitAospkg2Wire(pkgBytes);
  if (!wire.ok) return { ok: false, stage: 'wire', code: wire.code, detail: wire.detail };
  const stg = stageWireBytes(shell, wire.manifestBytes, wire.wasmBytes, report);
  if (!stg || !stg.ok) return { ok: false, stage: 'stage', code: stg?.code || 'ERR_PERM', res: stg };
  if (opts.skipPresent !== true && (typeof opts.confirmFn === 'function' || !shell._dom)) {
    const pr = shell.storePresent();
    if (!pr || !pr.ok) return { ok: false, stage: 'present', code: pr?.code || 'ERR_STATE', res: pr };
  }
  // Never auto-confirm: require explicit caller confirmFn or interactive TCB modal, defaulting to DENY!
  const allow = typeof opts.confirmFn === 'function'
    ? Boolean(await opts.confirmFn(report, stg))
    : (shell._dom ? await promptStoreConfirm(shell, report, stg) : false);
  const dec = shell._execCtrl('ui_store_consent_decide', [allow, 1]);
  if (!dec || !dec.ok || !dec.decided) {
    return { ok: false, stage: 'consent', code: dec?.code || 'ERR_PERM', res: dec };
  }
  const com = shell._execCtrl('ui_store_commit', [stg.op_id, stg.reserved_dom]);
  if (!com || !com.ok) return { ok: false, stage: 'commit', code: com?.code || 'ERR_STALE', res: com };
  if (typeof opts.launchWorker !== 'function') {
    return { ok: false, stage: 'worker', code: 'ERR_WASM_ABI', detail: 'validated launchWorker required before finalize' };
  }
  const tok = com.launch_token;
  const workerRes = await opts.launchWorker(wire.wasmBytes, tok, report);
  if (!workerRes || !workerRes.ok) {
    return { ok: false, stage: 'worker', code: workerRes?.code || 'ERR_WASM_ABI', worker: workerRes };
  }
  const fin = shell._execCtrl('ui_store_relaunch', [
    'finalize', tok.token_id, report.wasm_sha256,
    tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen,
  ]);
  if (!fin || !fin.ok) {
    if (workerRes.worker && typeof workerRes.worker.terminate === 'function') { try { workerRes.worker.terminate(); } catch (_) {} }
    return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
  }
  if (workerRes.worker) shell.storeWorkers.set(report.app_id, workerRes.worker);
  shell.storeWasmCache.set(report.app_id, copyPrivateBytes(wire.wasmBytes));
  return { ok: true, report, staged: stg, committed: com, published: fin, worker: workerRes };
}

// Default lazy verified TC1 Store Worker launcher (validates Wasm 1.0 TC1 ABI before spawn/instantiation).
export async function launchVerifiedStoreWorker(wasmBytes, tok) {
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

// Full relaunch flow: mint token -> SHA-256 verify bytes -> boot verified TC1 Worker -> finalize full 6-field launch tuple.
export async function relaunchAndBootStoreApp(shell, appId, opts = {}) {
  if (shell._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
  const rel = shell.relaunchStoreApp(appId);
  if (!rel || !rel.ok || !rel.launch_token) return { ok: false, stage: 'relaunch', code: rel?.code || 'ERR_STATE', res: rel };
  const tok = rel.launch_token;
  if (typeof tok.wasm_sha256 !== 'string' || !HEX64_RE.test(tok.wasm_sha256)) {
    return { ok: false, stage: 'verify', code: 'ERR_INTEGRITY', detail: 'invalid token wasm_sha256' };
  }
  let wasmBytes = shell.storeWasmCache.get(appId) || null;
  if (!wasmBytes && typeof opts.loadAppWasmBytes === 'function') wasmBytes = await opts.loadAppWasmBytes(appId);
  if (!wasmBytes && typeof fetch === 'function') {
    const sd = shell.shim?.manifest?.store_demo || {};
    const resp = await fetch(`./${sd.wasm_file || 'alien_calc.wasm'}`);
    if (resp.ok) wasmBytes = new Uint8Array(await resp.arrayBuffer());
  }
  if (shell._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
  if (!wasmBytes) return { ok: false, stage: 'worker', code: 'ERR_STATE', detail: 'app wasm bytes unavailable' };
  let cleanBytes;
  try {
    cleanBytes = copyPrivateBytes(wasmBytes, MAX_STAGE_BYTES);
  } catch (e) {
    return { ok: false, stage: 'verify', code: e?.code || 'ERR_ARG', detail: String(e?.message || e) };
  }
  const actualSha = await sha256Hex(cleanBytes);
  if (shell._isFenced()) return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
  if (actualSha !== tok.wasm_sha256) {
    return { ok: false, stage: 'verify', code: 'ERR_INTEGRITY', detail: 'relaunched store wasm SHA-256 mismatch' };
  }
  const launchFn = typeof opts.launchWorker === 'function' ? opts.launchWorker : (wb, t) => launchVerifiedStoreWorker(wb, t);
  const wres = await launchFn(cleanBytes, tok);
  if (shell._isFenced()) {
    if (wres?.worker && typeof wres.worker.terminate === 'function') { try { wres.worker.terminate(); } catch (_) {} }
    return { ok: false, stage: 'relaunch', code: 'ERR_LOCKED' };
  }
  if (!wres || !wres.ok) return { ok: false, stage: 'worker', code: wres?.code || 'ERR_WASM_ABI', worker: wres };
  const fin = shell._execCtrl('ui_store_relaunch', [
    'finalize', tok.token_id, actualSha,
    tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen,
  ]);
  if (!fin || !fin.ok) {
    if (wres.worker && typeof wres.worker.terminate === 'function') { try { wres.worker.terminate(); } catch (_) {} }
    return { ok: false, stage: 'finalize', code: fin?.code || 'ERR_STALE', res: fin };
  }
  if (wres.worker) shell.storeWorkers.set(appId, wres.worker);
  shell.storeWasmCache.set(appId, cleanBytes);
  return { ok: true, relaunch: rel, published: fin, worker: wres };
}

export function promptStoreConfirm(shell, report, stg) {
  if (shell._pendingStoreConfirmResolve) {
    const prev = shell._pendingStoreConfirmResolve;
    shell._pendingStoreConfirmResolve = null;
    try { prev(false); } catch (_) {}
  }
  return new Promise((resolve) => {
    const doc = shell._dom?.doc;
    if (!doc || !shell._dom?.drawer || shell._isFenced()) { resolve(false); return; }
    let settled = false;
    const finish = (allow) => {
      if (settled) return;
      settled = true;
      if (shell._pendingStoreConfirmResolve === finish) shell._pendingStoreConfirmResolve = null;
      if (shell._dom?.drawer) shell._dom.drawer.hidden = true;
      resolve(allow);
    };
    shell._pendingStoreConfirmResolve = finish;
    shell._clearDrawer();
    shell._dom.drawer.hidden = false;
    shell._dom.drawer.appendChild(el(doc, 'div', `TCB Install Consent: ${report.app_name || report.app_id}`, 'v2-modal-title'));
    shell._dom.drawer.appendChild(el(doc, 'div', `Domain #${stg.reserved_dom} | SVN ${report.app_svn} | TC1 Wasm Worker`, 'v2-modal-body'));
    const row = el(doc, 'div', null, 'v2-modal-actions');
    const btnOk = el(doc, 'button', 'Allow Install', 'v2-btn-confirm');
    const btnNo = el(doc, 'button', 'Deny', 'v2-btn-cancel');
    const pres = shell.storePresent();
    const presMs = pres?.presented_ms || 0;
    btnOk.addEventListener('click', (ev) => {
      if (!shell._isTrustedClick(ev) || shell._isFenced()) return;
      shell.shim?.tickHost?.();
      const now = shell.shim?.kernel?._lastNowMs || 0;
      if (presMs > 0 && now - presMs < 400) return;
      finish(true);
    });
    btnNo.addEventListener('click', (ev) => {
      if (!shell._isTrustedClick(ev)) return;
      shell.shim?.tickHost?.();
      finish(false);
    });
    row.appendChild(btnOk);
    row.appendChild(btnNo);
    shell._dom.drawer.appendChild(row);
  });
}

export async function installCatalogDemoApp(shell) {
  if (typeof fetch !== 'function' || shell._isFenced()) return { ok: false, code: 'ERR_STATE' };
  const sd = shell.shim?.manifest?.store_demo || {};
  const [pr, ar] = await Promise.all([
    fetch(`./${sd.pkg_file || 'alien_calc.aospkg2'}`),
    fetch(`./${sd.anchor_file || 'store_anchor.json'}`),
  ]);
  if (!pr.ok || !ar.ok || shell._isFenced()) return { ok: false, code: 'ERR_STATE' };
  const pkgBytes = new Uint8Array(await pr.arrayBuffer());
  const ancText = await ar.text();
  const res = await installPackageBytes(shell, pkgBytes, ancText, {
    launchWorker: (wb, tok) => launchVerifiedStoreWorker(wb, tok),
  });
  renderStoreCatalog(shell);
  return res;
}

export function renderStoreCatalog(shell) {
  if (!shell._dom || !shell._dom.drawer) return;
  const doc = shell._dom.doc;
  const st = shell.listStoreApps();
  const rows = (st && st.ok && st.rows) ? st.rows : {};
  const calc = rows['org.alien.calc'];
  const installed = Boolean(calc && calc.state === 2);
  shell._clearDrawer();
  shell._dom.drawer.appendChild(el(doc, 'div', 'AlienStore (Offline Hybrid AOSA1)', 'v2-modal-title'));
  const card = el(doc, 'div', null, 'v2-store-card');
  card.appendChild(el(doc, 'div', `AlienCalc (org.alien.calc) - ${installed ? (calc.live ? 'Running' : 'Installed') : 'Available'}`, 'v2-store-name'));
  const actions = el(doc, 'div', null, 'v2-modal-actions');
  if (!installed) {
    const btnInst = el(doc, 'button', 'Install AlienCalc', 'v2-btn-confirm');
    btnInst.addEventListener('click', (ev) => {
      if (!shell._isTrustedClick(ev) || shell._isFenced()) return;
      if (typeof shell.opts.onStoreInstallClick === 'function') shell.opts.onStoreInstallClick('org.alien.calc');
      else installCatalogDemoApp(shell).catch(() => {});
    });
    actions.appendChild(btnInst);
  } else {
    const btnRun = el(doc, 'button', 'Launch', 'v2-btn-confirm');
    btnRun.addEventListener('click', (ev) => {
      if (!shell._isTrustedClick(ev) || shell._isFenced()) return;
      relaunchAndBootStoreApp(shell, 'org.alien.calc').then(() => renderStoreCatalog(shell)).catch(() => {});
    });
    const btnUn = el(doc, 'button', 'Uninstall', 'v2-btn-cancel');
    btnUn.addEventListener('click', (ev) => {
      if (!shell._isTrustedClick(ev) || shell._isFenced()) return;
      shell.uninstallStoreApp('org.alien.calc'); renderStoreCatalog(shell);
    });
    actions.appendChild(btnRun);
    actions.appendChild(btnUn);
  }
  card.appendChild(actions);
  shell._dom.drawer.appendChild(card);
}

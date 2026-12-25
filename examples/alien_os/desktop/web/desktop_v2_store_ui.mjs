// examples/alien_os/desktop/web/desktop_v2_store_ui.mjs -- AlienStore AOSPKG2 wire parser,
// chunked staging, verified TC1 Worker launcher, relaunch/boot flow, and TCB consent/catalog DOM helpers.

import { bytesToHex, HEX64_RE, ui, validateWorkerWasmSchema, viewer } from './desktop_core.mjs';
import { copyPrivateBytes, sha256Hex } from './desktop_store_bridge.mjs';

const CHUNK = 131072, MAX_STAGE = 2097152, fail = (stage, code, ex = {}) => ({ ok: false, stage, code, ...ex });
const STORE_WORKER_SRC = `self.onmessage=async(e)=>{try{const{wasmBytes,memMin,memMax}=e.data;const m=new WebAssembly.Memory({initial:memMin,maximum:memMax});const{instance}=await WebAssembly.instantiate(wasmBytes,{env:{memory:m,port_exec:()=>0n,port_read:()=>0n,port_wait:()=>0n}});const rc=Number(instance.exports.alien_lib_init());self.postMessage({ok:rc===0,out:Number(instance.exports.worker_step(400n,260n))});}catch(err){self.postMessage({ok:false,detail:String(err?.message||err)});}};`;

export function splitAospkg2Wire(raw) {
  const pkg = copyPrivateBytes(raw), lay = ui('pkg_layout', { size: pkg.byteLength }, pkg.subarray(0, 17)); if (!lay.ok) return lay;
  const manifestBytes = pkg.subarray(17, lay.wasmOff), wasmBytes = pkg.subarray(lay.wasmOff, lay.wasmOff + lay.wasmLen);
  return { ok: true, manifestBytes, wasmBytes, manifestHex: bytesToHex(manifestBytes), wasmHex: bytesToHex(wasmBytes) };
}

export function stageWireBytes(sh, manB, wasmB, report) {
  const total = manB.byteLength + wasmB.byteLength; if (total > MAX_STAGE) return { ok: false, code: 'ERR_LIMIT', detail: 'exceeds 2 MiB AOSPKG2 bound' };
  if (total <= CHUNK) return sh._execCtrl('ui_store_stage', [], { manifest_hex: bytesToHex(manB), wasm_hex: bytesToHex(wasmB), report });
  const rst = sh._execCtrl('ui_store_chunk', ['reset']); if (!rst?.ok) return rst;
  for (const [kind, buf] of [['manifest', manB], ['wasm', wasmB]]) for (let o = 0; o < buf.byteLength; o += CHUNK) { const cr = sh._execCtrl('ui_store_chunk', [], { kind,
    chunk_hex: bytesToHex(buf.subarray(o, Math.min(buf.byteLength, o + CHUNK))) });
    if (!cr?.ok) return cr; }
  return sh._execCtrl('ui_store_stage', [], { manifest_hex: '', wasm_hex: '', report });
}

function finalizeWorker(sh, appId, wasmB, tok, sha, wres) {
  const fin = sh._execCtrl('ui_store_relaunch', ['finalize', tok.token_id, sha, tok.boot_id, tok.session_fence_gen, tok.reg_rev, tok.dom, tok.endpoint_gen]);
  if (!fin?.ok) { try { wres.worker?.terminate?.(); } catch (_) {} return fail('finalize', fin?.code || 'ERR_STALE', { res: fin }); }
  if (wres.worker) sh.storeWorkers.set(appId, wres.worker); sh.storeWasmCache.set(appId, wasmB); return { ok: true, fin };
}

export async function installPackageBytes(sh, raw, anchor, opts = {}) {
  let pkg; try { pkg = copyPrivateBytes(raw, MAX_STAGE); } catch (e) { return fail('wire', e?.code || 'ERR_ARG', { detail: String(e?.message || e) }); }
  const report = await sh.ensureStoreBridge(opts).verifyPackageBytes(pkg, anchor); if (!report?.ok) return fail('verify', report?.code || 'ERR_VERIFY', { report });
  const wire = splitAospkg2Wire(pkg); if (!wire.ok) return fail('wire', wire.code, { detail: wire.detail });
  const stg = stageWireBytes(sh, wire.manifestBytes, wire.wasmBytes, report); if (!stg?.ok) return fail('stage', stg?.code || 'ERR_PERM', { res: stg });
  if (opts.skipPresent !== true && (typeof opts.confirmFn === 'function' || !sh._dom)) { const pr = sh.storePresent(); if (!pr?.ok) return fail('present', pr?.code || 'ERR_STATE', { res: pr }); }
  const allow = typeof opts.confirmFn === 'function' ? Boolean(await opts.confirmFn(report, stg)) : (sh._dom ? await promptStoreConfirm(sh, report, stg) : false);
  const dec = sh._execCtrl('ui_store_consent_decide', [allow, 1]); if (!dec?.ok || !dec.decided) return fail('consent', dec?.code || 'ERR_PERM', { res: dec });
  const com = sh._execCtrl('ui_store_commit', [stg.op_id, stg.reserved_dom]); if (!com?.ok) return fail('commit', com?.code || 'ERR_STALE', { res: com });
  if (typeof opts.launchWorker !== 'function') return fail('worker', 'ERR_WASM_ABI', { detail: 'validated launchWorker required before finalize' });
  const tok = com.launch_token, wasmCopy = copyPrivateBytes(wire.wasmBytes), wres = await opts.launchWorker(wire.wasmBytes, tok, report); if (!wres?.ok) return fail('worker', wres?.code || 'ERR_WASM_ABI', { worker: wres });
  const done = finalizeWorker(sh, report.app_id, wasmCopy, tok, report.wasm_sha256, wres); return done.ok ? { ok: true, report, staged: stg, committed: com, published: done.fin, worker: wres } : done;
}

export async function launchVerifiedStoreWorker(wb, tok) {
  const clean = copyPrivateBytes(wb), abi = validateWorkerWasmSchema(clean, { requireStoreAbi: true, maxPages: 64 }); if (!abi?.ok) return { ok: false, code: 'ERR_WASM_ABI', detail: abi?.detail || 'invalid TC1 store wasm' };
  if (typeof Worker === 'function' && typeof Blob === 'function' && typeof URL?.createObjectURL === 'function') {
    const url = URL.createObjectURL(new Blob([STORE_WORKER_SRC], { type: 'text/javascript' }));
    try { const w = new Worker(url), rdy = await new Promise((res) => { const t = setTimeout(() => res({ ok: false, code: 'ERR_TIMEOUT' }), 4000); w.onmessage = (e) => { clearTimeout(t); res(e.data || { ok: false }); };
      w.onerror = () => { clearTimeout(t); res({ ok: false, code: 'ERR_WASM_ABI' }); }; w.postMessage({ wasmBytes: clean, memMin: abi.memMin, memMax: abi.memMax }); });
      if (!rdy?.ok) { try { w.terminate(); } catch (_) {} return { ok: false, code: rdy?.code || 'ERR_WASM_ABI' }; } return { ok: true, token_id: tok.token_id, worker: w, out: rdy.out }; } finally { URL.revokeObjectURL(url); }
  }
  const mem = new WebAssembly.Memory({ initial: abi.memMin, maximum: abi.memMax }), { instance } = await WebAssembly.instantiate(clean, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } });
  return Number(instance.exports.alien_lib_init()) !== 0 ? { ok: false, code: 'ERR_WASM_ABI' } : { ok: true, token_id: tok.token_id, out: Number(instance.exports.worker_step(400n, 260n)), worker: { terminate: () => {} } };
}

export async function relaunchAndBootStoreApp(sh, appId, opts = {}) {
  if (sh._isFenced()) return fail('relaunch', 'ERR_LOCKED'); const rel = sh.relaunchStoreApp(appId); if (!rel?.ok || !rel.launch_token) return fail('relaunch', rel?.code || 'ERR_STATE', { res: rel });
  const tok = rel.launch_token; if (typeof tok.wasm_sha256 !== 'string' || !HEX64_RE.test(tok.wasm_sha256)) return fail('verify', 'ERR_INTEGRITY', { detail: 'invalid token wasm_sha256' });
  let wb = sh.storeWasmCache.get(appId) || (typeof opts.loadAppWasmBytes === 'function' ? await opts.loadAppWasmBytes(appId) : null);
  if (!wb && typeof fetch === 'function') { const r = await fetch(`./${sh.shim?.manifest?.store_demo?.wasm_file || 'alien_calc.wasm'}`); if (r.ok) wb = new Uint8Array(await r.arrayBuffer()); }
  if (sh._isFenced()) return fail('relaunch', 'ERR_LOCKED'); if (!wb) return fail('worker', 'ERR_STATE', { detail: 'app wasm bytes unavailable' });
  let clean; try { clean = copyPrivateBytes(wb, MAX_STAGE); } catch (e) { return fail('verify', e?.code || 'ERR_ARG', { detail: String(e?.message || e) }); }
  const sha = await sha256Hex(clean); if (sh._isFenced()) return fail('relaunch', 'ERR_LOCKED'); if (sha !== tok.wasm_sha256) return fail('verify', 'ERR_INTEGRITY', { detail: 'relaunched store wasm SHA-256 mismatch' });
  const wres = await (typeof opts.launchWorker === 'function' ? opts.launchWorker : launchVerifiedStoreWorker)(clean, tok);
  if (sh._isFenced()) { try { wres?.worker?.terminate?.(); } catch (_) {} return fail('relaunch', 'ERR_LOCKED'); } if (!wres?.ok) return fail('worker', wres?.code || 'ERR_WASM_ABI', { worker: wres });
  const done = finalizeWorker(sh, appId, clean, tok, sha, wres); return done.ok ? { ok: true, relaunch: rel, published: done.fin, worker: wres } : done;
}

export function promptStoreConfirm(sh, report, stg) {
  const prev = sh._pendingStoreConfirmResolve; sh._pendingStoreConfirmResolve = null; try { prev?.(false); } catch (_) {}
  return new Promise((resolve) => {
    const dr = sh._dom?.drawer; if (!sh._dom?.doc || !dr || sh._isFenced()) return resolve(false);
    const fin = (a) => { if (sh._pendingStoreConfirmResolve === fin) sh._pendingStoreConfirmResolve = null; dr.hidden = true; resolve(a); }; sh._pendingStoreConfirmResolve = fin; dr.hidden = false;
    const presMs = sh.storePresent()?.presented_ms || 0, tick = () => sh.shim?.tickHost?.();
    sh._viewer({ allow: () => { if (sh._isFenced()) return; tick(); if (!(presMs > 0 && (sh.shim?.kernel?._lastNowMs || 0) - presMs < 400)) fin(true); }, deny: () => { tick(); fin(false); } })
      .show(dr, ui('store_consent', { name: report.app_name || report.app_id, dom: stg.reserved_dom, svn: report.app_svn }));
  });
}

export async function installCatalogDemoApp(sh) {
  if (typeof fetch !== 'function' || sh._isFenced()) return { ok: false, code: 'ERR_STATE' };
  const sd = sh.shim?.manifest?.store_demo || {}, [pr, ar] = await Promise.all([fetch(`./${sd.pkg_file || 'alien_calc.aospkg2'}`), fetch(`./${sd.anchor_file || 'store_anchor.json'}`)]);
  if (!pr.ok || !ar.ok || sh._isFenced()) return { ok: false, code: 'ERR_STATE' };
  const res = await installPackageBytes(sh, new Uint8Array(await pr.arrayBuffer()), await ar.text(), { launchWorker: launchVerifiedStoreWorker }); renderStoreCatalog(sh); return res;
}

export function renderStoreCatalog(sh) {
  if (!sh._dom?.drawer) return; const id = 'org.alien.calc', calc = sh.listStoreApps()?.rows?.[id], again = () => renderStoreCatalog(sh), live = (fn) => () => { if (!sh._isFenced()) fn(); };
  sh._viewer({ launch: live(() => { relaunchAndBootStoreApp(sh, id).then(again).catch(() => {}); }), uninstall: live(() => { sh.uninstallStoreApp(id); again(); }),
    install: live(() => (typeof sh.opts.onStoreInstallClick === 'function' ? sh.opts.onStoreInstallClick(id) : installCatalogDemoApp(sh).catch(() => {}))) }).show(sh._dom.drawer, ui('store', {
      state: calc?.state, live: Boolean(calc?.live) }));
}

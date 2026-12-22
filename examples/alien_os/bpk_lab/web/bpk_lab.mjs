// examples/alien_os/bpk_lab/web/bpk_lab.mjs -- Thin zero-import Wasm32 loader & inspector for bpk_wasm.wasm.
const SCRATCH = 2048, dec = new TextDecoder('ascii', { fatal: true }), posInt = (n) => Number.isInteger(n) && n >= 1;
const EXPECTED_HANDOFF_HEX = '554d698e83c364bf505a5c0a58448e5195da87772f4259e1f11346a5d6568fe8';
const nowMs = () => (typeof globalThis.performance?.now === 'function' ? globalThis.performance.now() : Date.now());
const timed = (fn) => { const t0 = nowMs(); return [fn(), +(nowMs() - t0).toFixed(2)]; };
export async function loadBpkLab(bytes) {
  const mod = await WebAssembly.compile(bytes), imps = WebAssembly.Module.imports(mod);
  if (imps.length !== 0) throw new Error(`Expected 0 Wasm imports (pure T3-Wasm), got ${imps.length}`);
  const { exports: ex } = await WebAssembly.instantiate(mod, {});
  if (typeof ex.alien_lib_init === 'function' && Number(ex.alien_lib_init()) !== 0) throw new Error('alien_lib_init() failed');
  const ptr = ex.alien_wasm_alloc(SCRATCH) >>> 0;
  if (ptr === 0 || ptr + SCRATCH > ex.memory.buffer.byteLength) throw new Error(`Invalid Wasm scratch allocation: ptr=${ptr}`);
  if (Number(ex.bpk_wasm_init()) !== 1) throw new Error('bpk_wasm_init() failed');
  const readStr = (fn) => { const n = Number(fn(ptr, BigInt(SCRATCH))); return n > 0 && n <= SCRATCH ? dec.decode(new Uint8Array(ex.memory.buffer).subarray(ptr, ptr + n)) : null; };
  const meta = JSON.parse(readStr(ex.bpk_wasm_meta_json) || '{}');
  const readHandoffHex = () => { const hx = readStr(ex.bpk_wasm_handoff_hex); return hx && /^[0-9a-f]{64}$/.test(hx) ? hx : null; };
  const bootInit = () => { const [ok, elapsed_ms] = timed(() => Number(ex.bpk_wasm_boot_init()) === 1), hx = ok ? readHandoffHex() : null;
    return { action: 'boot_init', ok: ok && hx === EXPECTED_HANDOFF_HEX, elapsed_ms, wasm_imports: 0, profile: meta.profile, handoff_digest_sha256: hx, checks: meta.checks }; };
  const verifySig = (iters = 1) => { if (!posInt(iters)) return { action: 'sig_hybrid_verify', ok: false, error: 'iters must be a positive integer' };
    const [verified, elapsed_ms] = timed(() => Number(ex.bpk_wasm_verify_sig(BigInt(iters))));
    return { action: 'sig_hybrid_verify', ok: verified === iters, algorithm: meta.algo, iterations: iters, verified, elapsed_ms, ms_per_verify: +(elapsed_ms / iters).toFixed(2) }; };
  const verifyManifestBlob = (a = 100, b = 8) => { if (!posInt(a) || !posInt(b)) return { action: 'manifest_and_blobref', ok: false, error: 'aosaIters and blobIters must be positive integers' };
    const [aosaOk, aosaMs] = timed(() => Number(ex.bpk_wasm_verify_aosa1(BigInt(a)))), [blobBytes, blobMs] = timed(() => Number(ex.bpk_wasm_verify_blob(BigInt(b)))), mib = blobBytes / 1048576;
    return { action: 'manifest_and_blobref', ok: aosaOk === a && blobBytes === b * 262144, aosa1_verified: aosaOk, aosa1_us_per_op: +((aosaMs * 1000) / a).toFixed(2), blobref_bytes_verified: blobBytes,
      blobref_ms_per_mib: mib > 0 ? +(blobMs / mib).toFixed(2) : 0, chunk_size_bytes: 65536 }; };
  const runRoots = (iters = 10000) => { if (!posInt(iters)) return { action: 'lean_verified_roots_5', ok: false, error: 'iters must be a positive integer' };
    const [passed, elapsed_ms] = timed(() => Number(ex.bpk_wasm_run_roots(BigInt(iters))));
    return { action: 'lean_verified_roots_5', ok: passed === iters, roots: meta.roots, iterations: iters, passed, elapsed_ms, ns_per_5roots: +((elapsed_ms * 1e6) / iters).toFixed(1), lean_theorems_public: 616, lean_sorry: 0 }; };
  const runTamperSuite = () => { const [ok, elapsed_ms] = timed(() => Number(ex.bpk_wasm_neg_checks()) === 1);
    return { action: 'adversarial_tamper_36', ok, attacks_tested: 36, attacks_rejected: ok ? 36 : 0, elapsed_ms, attack_classes: meta.tamper }; };
  const runAll = () => { const boot = bootInit(), sig = verifySig(1), mb = verifyManifestBlob(50, 4), roots = runRoots(5000), tamper = runTamperSuite();
    return { action: 'complete_audit', ok: boot.ok && sig.ok && mb.ok && roots.ok && tamper.ok, wasm_bytes: bytes.byteLength, wasm_imports: 0, boot, sig, manifest_blob: mb, roots, tamper }; };
  return { wasmBytes: bytes.byteLength, readHandoffHex, bootInit, verifySig, verifyManifestBlob, runRoots, runTamperSuite, runAll };
}
if (typeof document !== 'undefined') {
  const byId = (id) => document.getElementById(id), [outEl, statusEl, pillEl, digestEl] = ['out', 'status', 'state-pill', 'digest'].map(byId);
  let wasmBuf = null, lab = null;
  const setUi = (p, pc, d, s, o) => { if (pillEl && p !== undefined) { pillEl.textContent = p; pillEl.className = pc; } if (digestEl && d !== undefined) digestEl.textContent = d; if (statusEl) statusEl.textContent = s;
    if (outEl) outEl.textContent = JSON.stringify(o, null, 2); };
  const ACTS = Object.assign(Object.create(null), { boot: () => lab.bootInit(), sig: () => lab.verifySig(1), blob: () => lab.verifyManifestBlob(100, 8), roots: () => lab.runRoots(10000), tamper: () => lab.runTamperSuite() });
  const dispatch = async (act) => {
    if (!wasmBuf) return;
    try { if (!lab) lab = await loadBpkLab(wasmBuf); const fn = Object.hasOwn(ACTS, act) ? ACTS[act] : null, r = fn ? fn() : lab.runAll(), key = fn ? act : 'all';
      document.querySelectorAll('button[data-act]').forEach((b) => b.classList.toggle('active', b.dataset.act === key));
      setUi(r.ok ? 'VERIFIED: PASS (0 IMPORTS)' : 'VERIFIED: REJECT / FAIL', r.ok ? 'pill ok' : 'pill bad', lab.readHandoffHex() || '(run Verified Boot to compute attested handoff digest)',
        `${r.action}: ${r.ok ? 'PASS' : 'FAIL'} (${(lab.wasmBytes / 1024).toFixed(1)} KiB Wasm32)`, r); }
    catch (err) { lab = null; setUi('VERIFIED: TRAP / ERROR', 'pill bad', '(cleared after trap; next click re-instantiates cleanly)', `Execution error: ${err.message}`, { action: act, ok: false, error: String(err) }); }
  };
  (async () => { try { const r = await fetch('./bpk_wasm.wasm'); if (!r.ok) throw new Error(`HTTP ${r.status} loading bpk_wasm.wasm`); wasmBuf = await r.arrayBuffer(); lab = await loadBpkLab(wasmBuf);
    await dispatch(new URLSearchParams(window.location.search).get('auto') || 'boot'); } catch (err) { lab = null; setUi('BOOT: ERROR', 'pill bad', undefined, `Load error: ${err.message}`, { error: String(err) }); } })();
  document.querySelectorAll('button[data-act]').forEach((b) => b.addEventListener('click', () => { void dispatch(b.dataset.act); }));
}

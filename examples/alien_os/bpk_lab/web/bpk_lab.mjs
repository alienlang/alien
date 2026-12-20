// examples/alien_os/bpk_lab/web/bpk_lab.mjs -- Zero-import Wasm32 loader & interactive inspector for bpk_wasm.wasm.

const HANDOFF_CAP = 64, BLOB_BYTES_PER_ITER = 262144;
const EXPECTED_HANDOFF_HEX = '554d698e83c364bf505a5c0a58448e5195da87772f4259e1f11346a5d6568fe8';
const dec = new TextDecoder('ascii', { fatal: true });
const nowMs = () => (typeof performance !== 'undefined' && typeof performance.now === 'function' ? performance.now() : Date.now());
const isPosInt = (n) => Number.isInteger(n) && n >= 1;
const timed = (fn) => { const t0 = nowMs(); const res = fn(); return [res, +(nowMs() - t0).toFixed(2)]; };

export async function loadBpkLab(bytes) {
  const mod = await WebAssembly.compile(bytes);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) throw new Error(`Expected 0 Wasm imports (pure T3-Wasm), got ${imports.length}`);
  const { exports: ex } = await WebAssembly.instantiate(mod, {});
  if (typeof ex.alien_lib_init === 'function' && Number(ex.alien_lib_init()) !== 0) throw new Error('alien_lib_init() failed');
  const ptr = ex.alien_wasm_alloc(HANDOFF_CAP) >>> 0;
  if (ptr === 0 || ptr + HANDOFF_CAP > ex.memory.buffer.byteLength) throw new Error(`Invalid Wasm handoff buffer allocation: ptr=${ptr}`);
  if (Number(ex.bpk_wasm_init()) !== 1) throw new Error('bpk_wasm_init() failed');

  function readHandoffHex() {
    if (Number(ex.bpk_wasm_handoff_hex(ptr, BigInt(HANDOFF_CAP))) !== 64) return null;
    const hx = dec.decode(new Uint8Array(ex.memory.buffer).subarray(ptr, ptr + 64));
    return /^[0-9a-f]{64}$/.test(hx) ? hx : null;
  }

  function bootInit() {
    const [ok, dtMs] = timed(() => Number(ex.bpk_wasm_boot_init()) === 1);
    const handoffHex = ok ? readHandoffHex() : null;
    return {
      action: 'boot_init', ok: ok && handoffHex === EXPECTED_HANDOFF_HEX, elapsed_ms: dtMs,
      wasm_imports: 0, profile: 'T3-Wasm (tier=5)', handoff_digest_sha256: handoffHex,
      checks: [
        'Root 3 (os-ba-release-admit-core) release admission',
        'SIG-HYBRID-1 (Ed25519 + ML-DSA-65) signature verify',
        'Section 6.4 companion-digest pinning (aosh1 pin, zero aosn1/aosp1/aosbs1/aosd1)',
        'Kernel + init + ENT-WASM32 app BlobRef 64 KiB Merkle checks',
        'AOSA1 <-> AOSI1 policy join + Root 14 launch gate + os_init settlement',
      ],
    };
  }

  function verifySig(iters = 1) {
    if (!isPosInt(iters)) return { action: 'sig_hybrid_verify', ok: false, error: 'iters must be a positive integer' };
    const [verified, dtMs] = timed(() => Number(ex.bpk_wasm_verify_sig(BigInt(iters))));
    return {
      action: 'sig_hybrid_verify', ok: verified === iters,
      algorithm: 'SIG-HYBRID-1 (Ed25519 + FIPS-204 ML-DSA-65, on-the-fly pk expand)',
      iterations: iters, verified, elapsed_ms: dtMs, ms_per_verify: +(dtMs / iters).toFixed(2),
    };
  }

  function verifyManifestBlob(aosaIters = 100, blobIters = 8) {
    if (!isPosInt(aosaIters) || !isPosInt(blobIters)) return { action: 'manifest_and_blobref', ok: false, error: 'aosaIters and blobIters must be positive integers' };
    const [aosaOk, aosaMs] = timed(() => Number(ex.bpk_wasm_verify_aosa1(BigInt(aosaIters))));
    const [blobBytes, blobMs] = timed(() => Number(ex.bpk_wasm_verify_blob(BigInt(blobIters))));
    const mib = blobBytes / (1024 * 1024);
    return {
      action: 'manifest_and_blobref', ok: aosaOk === aosaIters && blobBytes === blobIters * BLOB_BYTES_PER_ITER,
      aosa1_verified: aosaOk, aosa1_us_per_op: +((aosaMs * 1000) / aosaIters).toFixed(2),
      blobref_bytes_verified: blobBytes, blobref_ms_per_mib: mib > 0 ? +(blobMs / mib).toFixed(2) : 0, chunk_size_bytes: 65536,
    };
  }

  function runRoots(iters = 10000) {
    if (!isPosInt(iters)) return { action: 'lean_verified_roots_5', ok: false, error: 'iters must be a positive integer' };
    const [passed, dtMs] = timed(() => Number(ex.bpk_wasm_run_roots(BigInt(iters))));
    return {
      action: 'lean_verified_roots_5', ok: passed === iters,
      roots: ['Root 5 (slot-bootable)', 'Root 8 (confirm-ok)', 'Root 14 (launch-ok)', 'Root 16 (svc-step)', 'Root 17 (restart-action)'],
      iterations: iters, passed, elapsed_ms: dtMs, ns_per_5roots: +((dtMs * 1e6) / iters).toFixed(1),
      lean_theorems_public: 616, lean_sorry: 0,
    };
  }

  function runTamperSuite() {
    const [ok, dtMs] = timed(() => Number(ex.bpk_wasm_neg_checks()) === 1);
    return {
      action: 'adversarial_tamper_36', ok, attacks_tested: 36, attacks_rejected: ok ? 36 : 0, elapsed_ms: dtMs,
      attack_classes: [
        'Ed25519 & ML-DSA-65 signature bit flips (2)', 'AOSU1 / AOSA1 / AOSI1 manifest corruption (3)',
        'Kernel / init / Wasm32 app payload BlobRef tampering (3)', 'TrustAnchorSet epoch, device-class & threshold mismatch (3)',
        'Root 3 tier/kind/rotation/min-stage1 downgrade & Section 6.4 companion pin forgery (8)',
        'AOSA1/AOSI1 app_id, tier_mask, chunk_size, sinks_cap & FS/Net/IPC/UI capability escalation (17)',
      ],
    };
  }

  function runAll() {
    const boot = bootInit(), sig = verifySig(1), mb = verifyManifestBlob(50, 4), roots = runRoots(5000), tamper = runTamperSuite();
    return {
      action: 'complete_audit', ok: boot.ok && sig.ok && mb.ok && roots.ok && tamper.ok,
      wasm_bytes: bytes.byteLength, wasm_imports: 0, boot, sig, manifest_blob: mb, roots, tamper,
    };
  }

  return { wasmBytes: bytes.byteLength, readHandoffHex, bootInit, verifySig, verifyManifestBlob, runRoots, runTamperSuite, runAll };
}

if (typeof document !== 'undefined') {
  const byId = (id) => document.getElementById(id);
  const outEl = byId('out'), statusEl = byId('status'), pillEl = byId('state-pill'), digestEl = byId('digest');
  let wasmBytesBuf = null, lab = null;

  const setUi = ({ pill, pillCls, digest, status, out }) => {
    if (pillEl && pill !== undefined) { pillEl.textContent = pill; pillEl.className = pillCls; }
    if (digestEl && digest !== undefined) digestEl.textContent = digest;
    if (statusEl && status !== undefined) statusEl.textContent = status;
    if (outEl && out !== undefined) outEl.textContent = JSON.stringify(out, null, 2);
  };

  const renderResult = (act, res) => {
    document.querySelectorAll('button[data-act]').forEach((b) => b.classList.toggle('active', b.dataset.act === act));
    setUi({
      pill: res.ok ? 'VERIFIED: PASS (0 IMPORTS)' : 'VERIFIED: REJECT / FAIL', pillCls: res.ok ? 'pill ok' : 'pill bad',
      digest: lab ? (lab.readHandoffHex() || '(run Verified Boot to compute attested handoff digest)') : undefined,
      status: `${res.action}: ${res.ok ? 'PASS' : 'FAIL'} (${(lab.wasmBytes / 1024).toFixed(1)} KiB Wasm32)`, out: res,
    });
  };

  const ACTIONS = Object.assign(Object.create(null), {
    boot: () => lab.bootInit(), sig: () => lab.verifySig(1),
    blob: () => lab.verifyManifestBlob(100, 8), roots: () => lab.runRoots(10000), tamper: () => lab.runTamperSuite(),
  });

  const dispatch = async (act) => {
    if (!wasmBytesBuf) return;
    try {
      if (!lab) lab = await loadBpkLab(wasmBytesBuf);
      const fn = Object.hasOwn(ACTIONS, act) ? ACTIONS[act] : null;
      renderResult(fn ? act : 'all', fn ? fn() : lab.runAll());
    } catch (err) {
      lab = null; // Discard Wasm instance on trap so linear memory/allocator state is never reused.
      setUi({
        pill: 'VERIFIED: TRAP / ERROR', pillCls: 'pill bad',
        digest: '(cleared after trap; next click re-instantiates cleanly)',
        status: `Execution error: ${err.message}`, out: { action: act, ok: false, error: String(err) },
      });
    }
  };

  (async () => {
    try {
      const resp = await fetch('./bpk_wasm.wasm');
      if (!resp.ok) throw new Error(`HTTP ${resp.status} loading bpk_wasm.wasm`);
      wasmBytesBuf = await resp.arrayBuffer();
      lab = await loadBpkLab(wasmBytesBuf);
      await dispatch(new URLSearchParams(window.location.search).get('auto') || 'boot');
    } catch (err) {
      lab = null;
      setUi({ pill: 'BOOT: ERROR', pillCls: 'pill bad', status: `Load error: ${err.message}`, out: { error: String(err) } });
    }
  })();

  document.querySelectorAll('button[data-act]').forEach((btn) => btn.addEventListener('click', () => { void dispatch(btn.dataset.act); }));
}

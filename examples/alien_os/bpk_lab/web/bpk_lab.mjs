// examples/alien_os/bpk_lab/web/bpk_lab.mjs -- Zero-import Wasm32 loader & interactive inspector for bpk_wasm.wasm.

const HANDOFF_CAP = 64;
const EXPECTED_HANDOFF_HEX = '554d698e83c364bf505a5c0a58448e5195da87772f4259e1f11346a5d6568fe8';
const BLOB_BYTES_PER_ITER = 262144;
const dec = new TextDecoder('ascii', { fatal: true });

function nowMs() {
  return (typeof performance !== 'undefined' && typeof performance.now === 'function')
    ? performance.now()
    : Date.now();
}

export async function loadBpkLab(bytes) {
  const mod = await WebAssembly.compile(bytes);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) {
    throw new Error(`Expected 0 Wasm imports (pure T3-Wasm), got ${imports.length}`);
  }
  const inst = await WebAssembly.instantiate(mod, {});
  const ex = inst.exports;
  if (typeof ex.alien_lib_init === 'function' && Number(ex.alien_lib_init()) !== 0) {
    throw new Error('alien_lib_init() failed');
  }
  const ptr = ex.alien_wasm_alloc(HANDOFF_CAP) >>> 0;
  if (ptr === 0 || ptr + HANDOFF_CAP > ex.memory.buffer.byteLength) {
    throw new Error(`Invalid Wasm handoff buffer allocation: ptr=${ptr}`);
  }
  const initOk = Number(ex.bpk_wasm_init()) === 1;
  if (!initOk) {
    throw new Error('bpk_wasm_init() failed');
  }

  function readHandoffHex() {
    const n = Number(ex.bpk_wasm_handoff_hex(ptr, BigInt(HANDOFF_CAP)));
    if (n !== 64) return null;
    const mem = new Uint8Array(ex.memory.buffer);
    const hx = dec.decode(mem.subarray(ptr, ptr + 64));
    return /^[0-9a-f]{64}$/.test(hx) ? hx : null;
  }

  function bootInit() {
    const t0 = nowMs();
    const ok = Number(ex.bpk_wasm_boot_init()) === 1;
    const dtMs = +(nowMs() - t0).toFixed(2);
    const handoffHex = ok ? readHandoffHex() : null;
    return {
      action: 'boot_init',
      ok: ok && handoffHex === EXPECTED_HANDOFF_HEX,
      elapsed_ms: dtMs,
      wasm_imports: 0,
      profile: 'T3-Wasm (tier=5)',
      checks: [
        'Root 3 (os-ba-release-admit-core) release admission',
        'SIG-HYBRID-1 (Ed25519 + ML-DSA-65) signature verify',
        'Section 6.4 companion-digest pinning (aosh1 pin, zero aosn1/aosp1/aosbs1/aosd1)',
        'Kernel + init + ENT-WASM32 app BlobRef 64 KiB Merkle checks',
        'AOSA1 <-> AOSI1 policy join + Root 14 launch gate + os_init settlement',
      ],
      handoff_digest_sha256: handoffHex,
    };
  }

  function verifySig(iters = 1) {
    if (!Number.isInteger(iters) || iters < 1) {
      return { action: 'sig_hybrid_verify', ok: false, error: 'iters must be a positive integer' };
    }
    const t0 = nowMs();
    const verified = Number(ex.bpk_wasm_verify_sig(BigInt(iters)));
    const dtMs = +(nowMs() - t0).toFixed(2);
    return {
      action: 'sig_hybrid_verify',
      ok: verified === iters,
      algorithm: 'SIG-HYBRID-1 (Ed25519 + FIPS-204 ML-DSA-65, on-the-fly pk expand)',
      iterations: iters,
      verified,
      elapsed_ms: dtMs,
      ms_per_verify: +(dtMs / iters).toFixed(2),
    };
  }

  function verifyManifestBlob(aosaIters = 100, blobIters = 8) {
    if (!Number.isInteger(aosaIters) || aosaIters < 1 || !Number.isInteger(blobIters) || blobIters < 1) {
      return { action: 'manifest_and_blobref', ok: false, error: 'aosaIters and blobIters must be positive integers' };
    }
    const t0 = nowMs();
    const aosaOk = Number(ex.bpk_wasm_verify_aosa1(BigInt(aosaIters)));
    const aosaMs = +(nowMs() - t0).toFixed(2);
    const t1 = nowMs();
    const blobBytes = Number(ex.bpk_wasm_verify_blob(BigInt(blobIters)));
    const blobMs = +(nowMs() - t1).toFixed(2);
    const expectedBytes = blobIters * BLOB_BYTES_PER_ITER;
    const mib = blobBytes / (1024 * 1024);
    return {
      action: 'manifest_and_blobref',
      ok: aosaOk === aosaIters && blobBytes === expectedBytes,
      aosa1_verified: aosaOk,
      aosa1_us_per_op: +((aosaMs * 1000) / aosaIters).toFixed(2),
      blobref_bytes_verified: blobBytes,
      blobref_ms_per_mib: mib > 0 ? +(blobMs / mib).toFixed(2) : 0,
      chunk_size_bytes: 65536,
    };
  }

  function runRoots(iters = 10000) {
    if (!Number.isInteger(iters) || iters < 1) {
      return { action: 'lean_verified_roots_5', ok: false, error: 'iters must be a positive integer' };
    }
    const t0 = nowMs();
    const passed = Number(ex.bpk_wasm_run_roots(BigInt(iters)));
    const dtMs = +(nowMs() - t0).toFixed(2);
    return {
      action: 'lean_verified_roots_5',
      ok: passed === iters,
      roots: ['Root 5 (slot-bootable)', 'Root 8 (confirm-ok)', 'Root 14 (launch-ok)', 'Root 16 (svc-step)', 'Root 17 (restart-action)'],
      iterations: iters,
      passed,
      elapsed_ms: dtMs,
      ns_per_5roots: +((dtMs * 1e6) / iters).toFixed(1),
      lean_theorems_public: 616,
      lean_sorry: 0,
    };
  }

  function runTamperSuite() {
    const t0 = nowMs();
    const ok = Number(ex.bpk_wasm_neg_checks()) === 1;
    const dtMs = +(nowMs() - t0).toFixed(2);
    return {
      action: 'adversarial_tamper_36',
      ok,
      attacks_tested: 36,
      attacks_rejected: ok ? 36 : 0,
      elapsed_ms: dtMs,
      attack_classes: [
        'Ed25519 & ML-DSA-65 signature bit flips (2)',
        'AOSU1 / AOSA1 / AOSI1 manifest corruption (3)',
        'Kernel / init / Wasm32 app payload BlobRef tampering (3)',
        'TrustAnchorSet epoch, device-class & threshold mismatch (3)',
        'Root 3 tier/kind/rotation/min-stage1 downgrade & Section 6.4 companion pin forgery (8)',
        'AOSA1/AOSI1 app_id, tier_mask, chunk_size, sinks_cap & FS/Net/IPC/UI capability escalation (17)',
      ],
    };
  }

  function runAll() {
    const boot = bootInit();
    const sig = verifySig(1);
    const mb = verifyManifestBlob(50, 4);
    const roots = runRoots(5000);
    const tamper = runTamperSuite();
    return {
      action: 'complete_audit',
      ok: boot.ok && sig.ok && mb.ok && roots.ok && tamper.ok,
      wasm_bytes: bytes.byteLength,
      wasm_imports: 0,
      boot,
      sig,
      manifest_blob: mb,
      roots,
      tamper,
    };
  }

  return {
    wasmBytes: bytes.byteLength,
    readHandoffHex,
    bootInit,
    verifySig,
    verifyManifestBlob,
    runRoots,
    runTamperSuite,
    runAll,
  };
}

if (typeof document !== 'undefined') {
  const outEl = document.getElementById('out');
  const statusEl = document.getElementById('status');
  const pillEl = document.getElementById('state-pill');
  const digestEl = document.getElementById('digest');
  let wasmBytesBuf = null;
  let lab = null;

  const setActive = (act) => {
    document.querySelectorAll('button[data-act]').forEach((b) => {
      b.classList.toggle('active', b.dataset.act === act);
    });
  };

  const renderResult = (act, res) => {
    setActive(act);
    if (pillEl) {
      pillEl.textContent = res.ok ? 'VERIFIED: PASS (0 IMPORTS)' : 'VERIFIED: REJECT / FAIL';
      pillEl.className = res.ok ? 'pill ok' : 'pill bad';
    }
    if (digestEl && lab) {
      const hx = lab.readHandoffHex();
      digestEl.textContent = hx || '(run Verified Boot to compute attested handoff digest)';
    }
    if (statusEl) {
      statusEl.textContent = `${res.action}: ${res.ok ? 'PASS' : 'FAIL'} (${(lab.wasmBytes / 1024).toFixed(1)} KiB Wasm32)`;
    }
    if (outEl) {
      outEl.textContent = JSON.stringify(res, null, 2);
    }
  };

  const dispatch = async (act) => {
    if (!wasmBytesBuf) return;
    try {
      if (!lab) lab = await loadBpkLab(wasmBytesBuf);
      if (act === 'boot') renderResult(act, lab.bootInit());
      else if (act === 'sig') renderResult(act, lab.verifySig(1));
      else if (act === 'blob') renderResult(act, lab.verifyManifestBlob(100, 8));
      else if (act === 'roots') renderResult(act, lab.runRoots(10000));
      else if (act === 'tamper') renderResult(act, lab.runTamperSuite());
      else renderResult('all', lab.runAll());
    } catch (err) {
      /* Discard Wasm instance on trap so linear memory/allocator state is never reused. */
      lab = null;
      if (pillEl) { pillEl.textContent = 'VERIFIED: TRAP / ERROR'; pillEl.className = 'pill bad'; }
      if (digestEl) digestEl.textContent = '(cleared after trap; next click re-instantiates cleanly)';
      if (statusEl) statusEl.textContent = `Execution error: ${err.message}`;
      if (outEl) outEl.textContent = JSON.stringify({ action: act, ok: false, error: String(err) }, null, 2);
    }
  };

  (async () => {
    try {
      const resp = await fetch('./bpk_wasm.wasm');
      if (!resp.ok) throw new Error(`HTTP ${resp.status} loading bpk_wasm.wasm`);
      wasmBytesBuf = await resp.arrayBuffer();
      lab = await loadBpkLab(wasmBytesBuf);
      const params = new URLSearchParams(window.location.search);
      const auto = params.get('auto') || 'boot';
      await dispatch(auto);
    } catch (err) {
      lab = null;
      if (pillEl) { pillEl.textContent = 'BOOT: ERROR'; pillEl.className = 'pill bad'; }
      if (statusEl) statusEl.textContent = `Load error: ${err.message}`;
      if (outEl) outEl.textContent = JSON.stringify({ error: String(err) }, null, 2);
    }
  })();

  document.querySelectorAll('button[data-act]').forEach((btn) => {
    btn.addEventListener('click', () => { void dispatch(btn.dataset.act); });
  });
}

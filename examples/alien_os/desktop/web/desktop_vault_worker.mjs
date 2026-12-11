// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Dedicated isolated Web Worker
// (`worker_kind = "vault_broker"`) executing SHA-256-verified zero-import stateful `vaultd.wasm`.
// Communicates strictly over a private MessageChannel bound to (boot_id, worker_inc, auth_epoch,
// lock_epoch, req_id) with fresh host-pushed crypto.getRandomValues entropy per request.
// Zero network access, zero eval/Function, zeroed linear memory before every free, immediate
// SecretSlot wipe + reset on WIPE_AND_ACK or trap.

const TE = new TextEncoder();
const TD = new TextDecoder();
const MAX_REQ_STR_BYTES = 1048576;

let wasmInst = null;
let e = null;
let v2Inst = null;
let e2 = null;
let dead = false;
let sessionMeta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0 };
let lastWorkerNowMs = 0;
let port = null;

function workerNowMs() {
  const n = Math.floor(Date.now());
  lastWorkerNowMs = n > lastWorkerNowMs ? n : (lastWorkerNowMs + 1);
  return lastWorkerNowMs;
}

function zeroAndFree(p, len) {
  if (!e || !p || p <= 0) return;
  try {
    if (len > 0 && e.memory && e.memory.buffer) {
      new Uint8Array(e.memory.buffer, p, len).fill(0);
    }
  } catch (_) {}
  try { e.alien_wasm_free(p); } catch (_) {}
}

function allocStr(str) {
  const bytes = TE.encode(str);
  if (bytes.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: request input exceeds 1 MiB cap');
  const allocLen = bytes.length || 1;
  const p = Number(e.alien_wasm_alloc(allocLen));
  if (p <= 0) throw new Error('ERR_NOMEM: vaultd alien_wasm_alloc failed');
  if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
  return { p, len: bytes.length, allocLen };
}

function callJsonOut(fn, initCap = 16384) {
  let cap = initCap;
  for (let tries = 0; tries < 6; tries++) {
    const p = Number(e.alien_wasm_alloc(cap));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
    let r = -1;
    let outObj = null;
    try {
      r = Number(fn(p, cap));
      if (r >= 0) {
        const txt = TD.decode(new Uint8Array(e.memory.buffer, p, r).slice());
        outObj = JSON.parse(txt);
      }
    } finally {
      zeroAndFree(p, cap);
    }
    if (outObj !== null) return outObj;
    if (r < -1) { cap = -r + 128; continue; }
    throw new Error(`ERR_STATE: vaultd wasm call failed (${r})`);
  }
  throw new Error('ERR_SIZE: vaultd response exceeded buffer');
}

function withAllocs(strs, fn) {
  const handles = [];
  try {
    for (const s of strs) handles.push(allocStr(s));
    return fn(handles);
  } finally {
    for (const h of handles) zeroAndFree(h.p, h.allocLen);
  }
}

function wipeWasmExports(exp) {
  if (!exp) return;
  try { if (typeof exp.alien_wasm_reset === 'function') exp.alien_wasm_reset(); } catch (_) {}
  try { if (exp.memory && exp.memory.buffer) new Uint8Array(exp.memory.buffer).fill(0); } catch (_) {}
}

function handleReq(msg) {
  if (!msg || typeof msg !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch } = msg;
  if (Number(bootId) !== sessionMeta.bootId || Number(workerInc) !== sessionMeta.workerInc) {
    port.postMessage({ reqId, ok: false, error: 'ERR_STALE: bootId/workerInc mismatch' });
    return;
  }
  if (op === 'WIPE_AND_ACK') {
    let acked = 0;
    try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') acked = Number(e.vlt_wasm_wipe_ack()); } catch (_) {}
    wipeWasmExports(e);
    wipeWasmExports(e2);
    v2Inst = null; e2 = null;
    dead = true;
    sessionMeta.lockEpoch = Number(lockEpoch || (sessionMeta.lockEpoch + 1));
    port.postMessage({ reqId, ok: true, op: 'WIPE_AND_ACK', acked: acked === 1, lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  if (!e || dead) {
    port.postMessage({ reqId, ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' });
    return;
  }
  if (Number(authEpoch) !== sessionMeta.authEpoch || Number(lockEpoch) !== sessionMeta.lockEpoch) {
    port.postMessage({ reqId, ok: false, error: 'ERR_STALE: exact authEpoch/lockEpoch mismatch; discarded' });
    return;
  }
  const nowMs = BigInt(workerNowMs());
  try {
    let resObj;
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    if (op === 'INIT_DEMO') {
      const seedHex = typeof msg.seedHex === 'string' && msg.seedHex.length >= 32 ? msg.seedHex : '';
      if (!seedHex) { port.postMessage({ reqId, ok: false, error: 'ERR_RNG: missing CSPRNG seed' }); return; }
      resObj = withAllocs([String(msg.pass || ''), seedHex], ([ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap)), 65536));
    } else if (op === 'UNLOCK_LIST') {
      const seedHex = typeof msg.seedHex === 'string' && msg.seedHex.length >= 32 ? msg.seedHex : '';
      if (!seedHex) { port.postMessage({ reqId, ok: false, error: 'ERR_RNG: missing CSPRNG seed' }); return; }
      resObj = withAllocs([String(msg.vaultHex || ''), String(msg.expectedAnchorSha256 || ''), String(msg.pass || ''), seedHex], ([ah, aa, ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_unlock_list(
          ah.p, BigInt(ah.len), aa.p, BigInt(aa.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap)), 32768));
    } else if (op === 'ISSUE_REVEAL_RECEIPT') {
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_issue_reveal_receipt(BigInt(msg.entryId || 0), nowMs, optr, BigInt(ocap)), 4096);
    } else if (op === 'REVEAL_OR_TOTP') {
      // Fail closed: default callerDom to 0 (NEVER default to privileged dom=19!).
      const callerDom = Number.isInteger(msg.callerDom) ? msg.callerDom : 0;
      const rcptId = Number.isInteger(msg.receiptId) ? msg.receiptId : 0;
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_reveal_or_totp(
        BigInt(callerDom), BigInt(msg.entryId || 0), BigInt(rcptId), nowMs, optr, BigInt(ocap)), 16384);
    } else if (op === 'MINT_LEASE') {
      const agentDom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_mint_lease(
        BigInt(agentDom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0), BigInt(msg.scopeTier || 1), nowMs, optr, BigInt(ocap)), 4096);
    } else if (op === 'REVOKE_LEASE') {
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_revoke_lease(BigInt(msg.leaseId || 0), optr, BigInt(ocap)), 4096);
    } else if (op === 'BLIND_EXEC') {
      const seedHex = typeof msg.seedHex === 'string' && msg.seedHex.length >= 32 ? msg.seedHex : '';
      if (!seedHex) { port.postMessage({ reqId, ok: false, error: 'ERR_RNG: missing CSPRNG seed' }); return; }
      const agentDom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
      const topFrame = msg.topFrame === 1 ? 1 : 0;
      resObj = withAllocs([String(msg.chalHex || ''), seedHex], ([ac, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_blind_exec(
          BigInt(msg.leaseId || 0), BigInt(agentDom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0),
          BigInt(topFrame), ac.p, BigInt(ac.len), as.p, BigInt(as.len), nowMs, optr, BigInt(ocap)), 65536));
    } else if (op === 'RUN_V2_LAB') {
      const seedHex = typeof msg.seedHex === 'string' && msg.seedHex.length >= 32 ? msg.seedHex : '';
      if (!seedHex) { port.postMessage({ reqId, ok: false, error: 'ERR_RNG: missing CSPRNG seed' }); return; }
      if (seedHex.length > MAX_REQ_STR_BYTES) {
        port.postMessage({ reqId, ok: false, error: 'ERR_SIZE: seed exceeds 1 MiB cap' }); return;
      }
      if (!e2) {
        if (!(msg.v2WasmBytes instanceof Uint8Array)) {
          port.postMessage({ reqId, ok: false, error: 'ERR_ARG: missing vaultd_v2.wasm bytes' }); return;
        }
        const m2 = new WebAssembly.Module(msg.v2WasmBytes);
        if (WebAssembly.Module.imports(m2).length !== 0) {
          port.postMessage({ reqId, ok: false, error: 'ERR_POLICY: vaultd_v2.wasm must have 0 imports' }); return;
        }
        v2Inst = new WebAssembly.Instance(m2, {});
        e2 = v2Inst.exports;
        if (typeof e2.alien_lib_init === 'function') e2.alien_lib_init();
      }
      const fnName = msg.demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
        : (msg.demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
          : (msg.demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo'
            : (msg.demoKind === 'pq_hybrid' ? 'vlt_v2_wasm_pq_hybrid_demo' : '')));
      const isCustom = msg.demoKind === 'import_user' || msg.demoKind === 'backup_export';
      if (!fnName && !isCustom) {
        resObj = { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(msg.demoKind)}` };
      } else if (typeof e2.alien_wasm_alloc !== 'function' || typeof e2.alien_wasm_free !== 'function' || !e2.memory) {
        resObj = { ok: false, error: 'ERR_CORRUPT: vaultd_v2.wasm missing allocator/memory exports' };
      } else {
        const outCap = 131072;
        const op2 = Number(e2.alien_wasm_alloc(outCap));
        const hs = [];
        const alloc2 = (s) => {
          const b = TE.encode(String(s || ''));
          if (b.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
          const al = b.length || 1;
          const p = Number(e2.alien_wasm_alloc(al));
          if (p <= 0) throw new Error('ERR_NOMEM: vaultd_v2 alloc failed');
          if (b.length > 0) new Uint8Array(e2.memory.buffer, p, b.length).set(b);
          const h = { p, len: b.length, al, b };
          hs.push(h);
          return h;
        };
        try {
          if (op2 <= 0) {
            resObj = { ok: false, error: 'ERR_NOMEM: vaultd_v2 alloc failed' };
          } else {
            let n2 = -1;
            if (msg.demoKind === 'import_user' && typeof e2.vlt_v2_wasm_import_user === 'function') {
              const af = alloc2(msg.importFormat || 'csv');
              const at = alloc2(msg.importText || '');
              n2 = Number(e2.vlt_v2_wasm_import_user(af.p, BigInt(af.len), at.p, BigInt(at.len), op2, BigInt(outCap)));
            } else if (msg.demoKind === 'backup_export' && typeof e2.vlt_v2_wasm_backup_export_restore === 'function') {
              const ap = alloc2(msg.backupPass || 'BackupPass#2026');
              const as = alloc2(seedHex);
              const ac = alloc2(msg.importText || '');
              n2 = Number(e2.vlt_v2_wasm_backup_export_restore(ap.p, BigInt(ap.len), as.p, BigInt(as.len), ac.p, BigInt(ac.len), op2, BigInt(outCap)));
            } else if (fnName && typeof e2[fnName] === 'function') {
              const as = alloc2(seedHex);
              n2 = Number(e2[fnName](as.p, BigInt(as.len), op2, BigInt(outCap)));
            } else {
              resObj = { ok: false, error: `ERR_CORRUPT: vaultd_v2.wasm missing export ${fnName || msg.demoKind}` };
              n2 = -999999;
            }
            if (n2 !== -999999) {
              resObj = (n2 >= 0 && n2 <= outCap)
                ? JSON.parse(TD.decode(new Uint8Array(e2.memory.buffer, op2, n2).slice()))
                : { ok: false, error: `ERR_STATE: vaultd_v2 rc=${n2}` };
            }
          }
        } finally {
          for (const h of hs) {
            try { h.b.fill(0); } catch (_) {}
            try { if (h.p > 0) { new Uint8Array(e2.memory.buffer, h.p, h.al).fill(0); e2.alien_wasm_free(h.p); } } catch (_) {}
          }
          try { if (op2 > 0) { new Uint8Array(e2.memory.buffer, op2, outCap).fill(0); e2.alien_wasm_free(op2); } } catch (_) {}
        }
      }
    } else {
      resObj = { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` };
    }
    port.postMessage({ reqId, lockEpoch: sessionMeta.lockEpoch, ...resObj });
  } catch (err) {
    // On any Wasm trap/exception, wipe & reset both instances immediately and mark worker dead (RT-12).
    try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') e.vlt_wasm_wipe_ack(); } catch (_) {}
    wipeWasmExports(e);
    wipeWasmExports(e2);
    v2Inst = null; e2 = null;
    dead = true;
    port.postMessage({ reqId, ok: false, error: `ERR_TRAP: ${String(err && err.message ? err.message : err)}` });
  }
}

self.onmessage = async (ev) => {
  const m = ev.data;
  if (!m || m.type !== 'INIT_VAULT_WORKER') return;
  port = m.port;
  sessionMeta = {
    bootId: Number(m.bootId || 1),
    workerInc: Number(m.workerInc || 1),
    authEpoch: Number(m.authEpoch || 1),
    lockEpoch: Number(m.lockEpoch || 1),
  };
  try {
    // Compile from transferred/cloned Uint8Array bytes (safe on WebKit/Mobile Safari where structured-cloning WebAssembly.Module fails!).
    const mod = m.wasmBytes instanceof Uint8Array
      ? await WebAssembly.compile(m.wasmBytes)
      : (m.wasmModule instanceof WebAssembly.Module ? m.wasmModule : null);
    if (!mod) {
      port.postMessage({ type: 'INIT_ERR', error: 'ERR_ARG: missing vaultd.wasm bytes' });
      return;
    }
    const imps = WebAssembly.Module.imports(mod);
    if (imps.length !== 0) {
      port.postMessage({ type: 'INIT_ERR', error: `ERR_POLICY: vaultd.wasm has ${imps.length} imports (must be 0)` });
      return;
    }
    wasmInst = await WebAssembly.instantiate(mod, {});
    e = wasmInst.exports;
    if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
    if (typeof e.vlt_wasm_init_demo !== 'function' || typeof e.alien_wasm_alloc !== 'function' ||
        typeof e.vlt_wasm_mint_lease !== 'function' || typeof e.vlt_wasm_issue_reveal_receipt !== 'function') {
      port.postMessage({ type: 'INIT_ERR', error: 'ERR_CORRUPT: vaultd.wasm missing required exports' });
      return;
    }
    dead = false;
    port.onmessage = (pev) => handleReq(pev.data);
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (err) {
    port.postMessage({ type: 'INIT_ERR', error: String(err && err.message ? err.message : err) });
  }
};

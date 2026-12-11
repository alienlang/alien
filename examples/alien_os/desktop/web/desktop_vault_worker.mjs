// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Dedicated isolated Web Worker
// (`worker_kind = "vault_broker"`) executing SHA-256-verified zero-import stateful `vaultd.wasm`,
// plus disposable on-demand `vaultd_v2.wasm` and `vaultd_pq.wasm` lab instances.
// Hardened against 3-provider red-team (Opus+Neon+Sol):
//   - Single-init guard on self.onmessage + full required-export check
//   - Worker-local CSPRNG entropy via crypto.getRandomValues (never relies on main-thread seed)
//   - Anchored monotonic clock for lease/receipt expiry (immune to wall-clock rollback)
//   - Non-reexecuting bounded callJsonOut with r <= cap check & input/output byte zeroing
//   - Worker-controlled reply envelope fields ALWAYS win (...resObj spread FIRST)
//   - Isolated disposable async-compiled v2 & PQ instances (zero cross-call residue, v2 errors never kill v1!)

const TE = new TextEncoder();
const TD = new TextDecoder();
const MAX_REQ_STR_BYTES = 1048576;
const MAX_OUT_CAP = 262144;

let wasmInst = null;
let e = null;
let dead = false;
let sessionMeta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0 };
const baseWallMs = Math.floor(Date.now());
const basePerfMs = (globalThis.performance && typeof globalThis.performance.now === 'function')
  ? globalThis.performance.now() : 0;
let lastWorkerNowMs = 0;
let port = null;

function workerNowMs() {
  const perfNow = (globalThis.performance && typeof globalThis.performance.now === 'function')
    ? globalThis.performance.now() : 0;
  const n = baseWallMs + Math.max(0, Math.floor(perfNow - basePerfMs));
  lastWorkerNowMs = n > lastWorkerNowMs ? n : (lastWorkerNowMs + 1);
  return lastWorkerNowMs;
}

function workerSeedHex() {
  if (globalThis.crypto && typeof globalThis.crypto.getRandomValues === 'function') {
    const b = new Uint8Array(32);
    try {
      globalThis.crypto.getRandomValues(b);
      return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
    } finally {
      b.fill(0);
    }
  }
  return '';
}

function safeIntArg(v, defv = 0) {
  if (v === undefined || v === null) return defv;
  if (!Number.isSafeInteger(v) || v < 0) throw new Error('ERR_ARG: invalid integer argument');
  return v;
}

function zeroAndFree(p, len) {
  if (!e || !p || p <= 0) return;
  try {
    if (len > 0 && e.memory && e.memory.buffer) new Uint8Array(e.memory.buffer, p, len).fill(0);
  } catch (_) {}
  try { e.alien_wasm_free(p); } catch (_) {}
}

function allocStr(str) {
  const s = String(str || '');
  if (s.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: request input exceeds 1 MiB cap');
  const bytes = TE.encode(s);
  try {
    if (bytes.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: request input exceeds 1 MiB cap');
    const allocLen = bytes.length || 1;
    const p = Number(e.alien_wasm_alloc(allocLen));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd alien_wasm_alloc failed');
    if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
    return { p, len: bytes.length, allocLen };
  } finally {
    bytes.fill(0);
  }
}

// Non-reexecuting bounded output buffer (never runs mutating Wasm exports twice!).
function callJsonOut(fn, cap = MAX_OUT_CAP) {
  const c = Math.min(Math.max(cap, 4096), MAX_OUT_CAP);
  const p = Number(e.alien_wasm_alloc(c));
  if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
  let slice = null;
  try {
    const r = Number(fn(p, c));
    if (!Number.isSafeInteger(r) || r < 0 || r > c) {
      throw new Error(`ERR_STATE: vaultd wasm call failed (${r})`);
    }
    slice = new Uint8Array(e.memory.buffer, p, r).slice();
    return JSON.parse(TD.decode(slice));
  } finally {
    if (slice) slice.fill(0);
    zeroAndFree(p, c);
  }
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

// Isolated disposable async-compiled v2 / PQ Wasm execution (full linear-memory zeroing after EVERY call;
// errors/traps in lab execution NEVER destroy the live v1 vaultd instance!).
async function runDisposableLab(wasmBytes, demoKind, seedHex, msg) {
  if (!(wasmBytes instanceof Uint8Array)) {
    return { ok: false, error: 'ERR_ARG: missing lab wasm bytes' };
  }
  const fnName = demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
    : (demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
      : (demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo'
        : (demoKind === 'webauthn_ssh' ? 'vlt_v2_wasm_webauthn_ssh_demo'
          : (demoKind === 'pq_hybrid' ? 'vlt_pq_wasm_hybrid_demo' : ''))));
  const isCustom = demoKind === 'import_user' || demoKind === 'backup_export' || demoKind === 'backup_restore_file';
  if (!fnName && !isCustom) {
    return { ok: false, error: `ERR_NOSYS: unknown lab op ${String(demoKind)}` };
  }
  let ex = null;
  let op2 = 0;
  let outSlice = null;
  const outCap = MAX_OUT_CAP;
  const hs = [];
  try {
    const mod = await WebAssembly.compile(wasmBytes);
    if (dead) return { ok: false, error: 'ERR_REVOKED: worker locked during compile' };
    if (WebAssembly.Module.imports(mod).length !== 0) {
      return { ok: false, error: 'ERR_POLICY: lab wasm must have 0 imports' };
    }
    const inst = await WebAssembly.instantiate(mod, {});
    ex = inst.exports;
    if (dead) return { ok: false, error: 'ERR_REVOKED: worker locked during instantiate' };
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    if (typeof ex.alien_wasm_alloc !== 'function' || typeof ex.alien_wasm_free !== 'function' || !ex.memory) {
      return { ok: false, error: 'ERR_CORRUPT: lab wasm missing allocator/memory exports' };
    }
    const alloc2 = (s) => {
      const str = String(s || '');
      if (str.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
      const b = TE.encode(str);
      try {
        if (b.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
        const al = b.length || 1;
        const p = Number(ex.alien_wasm_alloc(al));
        if (p <= 0) throw new Error('ERR_NOMEM: lab wasm alloc failed');
        if (b.length > 0) new Uint8Array(ex.memory.buffer, p, b.length).set(b);
        const h = { p, len: b.length, al };
        hs.push(h);
        return h;
      } finally {
        b.fill(0);
      }
    };
    op2 = Number(ex.alien_wasm_alloc(outCap));
    if (op2 <= 0) return { ok: false, error: 'ERR_NOMEM: lab wasm out alloc failed' };
    let n2 = -1;
    if (demoKind === 'import_user' && typeof ex.vlt_v2_wasm_import_user === 'function') {
      const af = alloc2(msg.importFormat || 'csv');
      const at = alloc2(msg.importText || '');
      const inc = BigInt(msg.includeSecrets ? 1 : 0);
      n2 = Number(ex.vlt_v2_wasm_import_user(af.p, BigInt(af.len), at.p, BigInt(at.len), inc, op2, BigInt(outCap)));
    } else if (demoKind === 'backup_export' && typeof ex.vlt_v2_wasm_backup_export_restore === 'function') {
      if (!msg.backupPass || String(msg.backupPass).length < 1) {
        return { ok: false, error: 'ERR_ARG: backup passphrase required (no default passphrase)' };
      }
      const ap = alloc2(msg.backupPass);
      const as = alloc2(seedHex);
      const ac = alloc2(msg.importText || '');
      n2 = Number(ex.vlt_v2_wasm_backup_export_restore(ap.p, BigInt(ap.len), as.p, BigInt(as.len), ac.p, BigInt(ac.len), op2, BigInt(outCap)));
    } else if (demoKind === 'backup_restore_file' && typeof ex.vlt_v2_wasm_backup_restore_file === 'function') {
      if (!msg.backupKey || String(msg.backupKey).length < 1) {
        return { ok: false, error: 'ERR_ARG: passphrase or AOSVLT-RK1 key required to restore .aosvltbk1' };
      }
      const ah = alloc2(msg.backupHex || '');
      const ak = alloc2(msg.backupKey);
      n2 = Number(ex.vlt_v2_wasm_backup_restore_file(ah.p, BigInt(ah.len), ak.p, BigInt(ak.len), op2, BigInt(outCap)));
    } else if (fnName && typeof ex[fnName] === 'function') {
      const as = alloc2(seedHex);
      n2 = Number(ex[fnName](as.p, BigInt(as.len), op2, BigInt(outCap)));
    } else {
      return { ok: false, error: `ERR_CORRUPT: lab wasm missing export ${fnName || demoKind}` };
    }
    if (!Number.isSafeInteger(n2) || n2 < 0 || n2 > outCap) {
      return { ok: false, error: `ERR_STATE: lab wasm rc=${n2}` };
    }
    outSlice = new Uint8Array(ex.memory.buffer, op2, n2).slice();
    return JSON.parse(TD.decode(outSlice));
  } catch (err) {
    return { ok: false, error: String(err && err.message ? err.message : err) };
  } finally {
    if (outSlice) outSlice.fill(0);
    for (const h of hs) {
      try { if (ex && ex.memory && h.p > 0) { new Uint8Array(ex.memory.buffer, h.p, h.al).fill(0); ex.alien_wasm_free(h.p); } } catch (_) {}
    }
    try { if (ex && ex.memory && op2 > 0) { new Uint8Array(ex.memory.buffer, op2, outCap).fill(0); ex.alien_wasm_free(op2); } } catch (_) {}
    wipeWasmExports(ex);
  }
}

async function handleReq(msg) {
  if (!msg || typeof msg !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch } = msg;
  if (Number(bootId) !== sessionMeta.bootId || Number(workerInc) !== sessionMeta.workerInc) {
    port.postMessage({ ok: false, error: 'ERR_STALE: bootId/workerInc mismatch', reqId, op });
    return;
  }
  if (op === 'WIPE_AND_ACK') {
    let acked = 0;
    try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') acked = Number(e.vlt_wasm_wipe_ack()); } catch (_) {}
    wipeWasmExports(e);
    dead = true;
    sessionMeta.lockEpoch = Number(lockEpoch || (sessionMeta.lockEpoch + 1));
    port.postMessage({ ok: true, acked: acked === 1, reqId, op: 'WIPE_AND_ACK', lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  if (!e || dead) {
    port.postMessage({ ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped', reqId, op });
    return;
  }
  if (Number(authEpoch) !== sessionMeta.authEpoch || Number(lockEpoch) !== sessionMeta.lockEpoch) {
    port.postMessage({ ok: false, error: 'ERR_STALE: exact authEpoch/lockEpoch mismatch; discarded', reqId, op });
    return;
  }
  const nowMs = BigInt(workerNowMs());
  if (op === 'RUN_V2_LAB' || op === 'RUN_PQ_LAB') {
    const seedHex = workerSeedHex();
    if (!seedHex) {
      port.postMessage({ ok: false, error: 'ERR_RNG: CSPRNG unavailable', reqId, op, lockEpoch: sessionMeta.lockEpoch });
      return;
    }
    const bytes = op === 'RUN_PQ_LAB' ? msg.pqWasmBytes : msg.v2WasmBytes;
    const resObj = await runDisposableLab(bytes, msg.demoKind, seedHex, msg);
    if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) {
      port.postMessage({ ok: false, error: 'ERR_REVOKED: locked during lab op', reqId, op, lockEpoch: sessionMeta.lockEpoch });
      return;
    }
    port.postMessage({ ...resObj, reqId, op, lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  try {
    let resObj;
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    if (op === 'INIT_DEMO') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([String(msg.pass || ''), seedHex], ([ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap))));
    } else if (op === 'UNLOCK_LIST') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([String(msg.vaultHex || ''), String(msg.expectedAnchorSha256 || ''), String(msg.pass || ''), seedHex], ([ah, aa, ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_unlock_list(
          ah.p, BigInt(ah.len), aa.p, BigInt(aa.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap))));
    } else if (op === 'ISSUE_REVEAL_RECEIPT') {
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_issue_reveal_receipt(BigInt(safeIntArg(msg.entryId)), nowMs, optr, BigInt(ocap)), 4096);
    } else if (op === 'REVEAL_OR_TOTP') {
      const callerDom = safeIntArg(msg.callerDom, 0);
      const rcptId = safeIntArg(msg.receiptId, 0);
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_reveal_or_totp(
        BigInt(callerDom), BigInt(safeIntArg(msg.entryId)), BigInt(rcptId), nowMs, optr, BigInt(ocap)), 16384);
    } else if (op === 'MINT_LEASE') {
      const agentDom = safeIntArg(msg.agentDom, 0);
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_mint_lease(
        BigInt(agentDom), BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.authMode)),
        BigInt(safeIntArg(msg.scopeTier, 1)), nowMs, optr, BigInt(ocap)), 4096);
    } else if (op === 'REVOKE_LEASE') {
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_revoke_lease(BigInt(safeIntArg(msg.leaseId)), optr, BigInt(ocap)), 4096);
    } else if (op === 'BLIND_EXEC') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      const agentDom = safeIntArg(msg.agentDom, 0);
      const topFrame = msg.topFrame === 1 ? 1 : 0;
      resObj = withAllocs([String(msg.chalHex || ''), seedHex], ([ac, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_blind_exec(
          BigInt(safeIntArg(msg.leaseId)), BigInt(agentDom), BigInt(safeIntArg(msg.entryId)),
          BigInt(safeIntArg(msg.authMode)), BigInt(topFrame), ac.p, BigInt(ac.len), as.p, BigInt(as.len), nowMs, optr, BigInt(ocap))));
    } else if (op === 'ADD_ENTRY') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([String(msg.label || ''), String(msg.username || ''), String(msg.url || ''), String(msg.secret || ''), seedHex],
        ([al, au, ar, as0, asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_add_entry(
          BigInt(safeIntArg(msg.catId, 3)), al.p, BigInt(al.len), au.p, BigInt(au.len),
          ar.p, BigInt(ar.len), as0.p, BigInt(as0.len), asd.p, BigInt(asd.len), nowMs, optr, BigInt(ocap))));
    } else if (op === 'EDIT_ENTRY') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([String(msg.label || ''), String(msg.username || ''), String(msg.url || ''), String(msg.secret || ''), seedHex],
        ([al, au, ar, as0, asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_edit_entry(
          BigInt(safeIntArg(msg.entryId)), al.p, BigInt(al.len), au.p, BigInt(au.len),
          ar.p, BigInt(ar.len), as0.p, BigInt(as0.len), asd.p, BigInt(asd.len), nowMs, optr, BigInt(ocap))));
    } else if (op === 'IMPORT_ENTRY') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      const range = (v, d, mx) => { const n = safeIntArg(v, d); if (n > mx) throw new Error('ERR_ARG: import metadata out of range'); return BigInt(n); };
      const mb = range(msg.catId, 3, 15)
        | (range(msg.kind, 8, 15) << 4n)
        | (range(msg.totpAlg, 0, 15) << 8n)
        | (range(msg.totpPeriod, 0, 255) << 12n)
        | (range(msg.totpDigits, 0, 15) << 20n)
        | (range(msg.methodMask, 0, 255) << 24n)
        | (range(msg.headerKind, 0, 15) << 32n)
        | (BigInt(msg.secretIsHex ? 1 : 0) << 36n);
      resObj = withAllocs([String(msg.label || ''), String(msg.username || ''), String(msg.target || ''), String(msg.path || ''), String(msg.secret || ''), seedHex],
        ([al, au, at, ap, as0, asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_import_entry(
          mb, al.p, BigInt(al.len), au.p, BigInt(au.len), at.p, BigInt(at.len), ap.p, BigInt(ap.len),
          as0.p, BigInt(as0.len), asd.p, BigInt(asd.len), nowMs, optr, BigInt(ocap))));
    } else if (op === 'DELETE_ENTRY') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([seedHex], ([asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_delete_entry(
        BigInt(safeIntArg(msg.entryId)), asd.p, BigInt(asd.len), nowMs, optr, BigInt(ocap))));
    } else if (op === 'GEN_PASSWORD') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([seedHex], ([asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_gen_password(
        BigInt(safeIntArg(msg.length, 24)), asd.p, BigInt(asd.len), optr, BigInt(ocap)), 4096));
    } else if (op === 'HEALTH_AUDIT') {
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_health_audit(optr, BigInt(ocap)), 4096);
    } else if (op === 'ROTATE_PASS') {
      const seedHex = workerSeedHex();
      if (!seedHex) { port.postMessage({ ok: false, error: 'ERR_RNG: missing CSPRNG seed', reqId, op, lockEpoch: sessionMeta.lockEpoch }); return; }
      resObj = withAllocs([String(msg.oldPass || ''), String(msg.newPass || ''), seedHex], ([ao, an, asd]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_rotate_pass(
          ao.p, BigInt(ao.len), an.p, BigInt(an.len), asd.p, BigInt(asd.len), prod, optr, BigInt(ocap))));
    } else {
      resObj = { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` };
    }
    // Worker-controlled envelope fields spread LAST so Wasm JSON can NEVER spoof reqId/op/lockEpoch!
    port.postMessage({ ...resObj, reqId, op, lockEpoch: sessionMeta.lockEpoch });
  } catch (err) {
    const em = String(err && err.message ? err.message : err);
    if (em.startsWith('ERR_ARG:') || em.startsWith('ERR_SIZE:')) {
      port.postMessage({ ok: false, error: em, reqId, op, lockEpoch: sessionMeta.lockEpoch });
      return;
    }
    try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') e.vlt_wasm_wipe_ack(); } catch (_) {}
    wipeWasmExports(e);
    dead = true;
    port.postMessage({ ok: false, error: `ERR_TRAP: ${em}`, reqId, op, lockEpoch: sessionMeta.lockEpoch });
  }
}

self.onmessage = async (ev) => {
  const m = ev.data;
  if (port || !m || m.type !== 'INIT_VAULT_WORKER' || !(m.port instanceof MessagePort)) return;
  self.onmessage = null;
  port = m.port;
  sessionMeta = {
    bootId: Number(m.bootId || 1),
    workerInc: Number(m.workerInc || 1),
    authEpoch: Number(m.authEpoch || 1),
    lockEpoch: Number(m.lockEpoch || 1),
  };
  try {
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
    const reqExps = [
      'alien_wasm_alloc', 'alien_wasm_free', 'vlt_wasm_init_demo', 'vlt_wasm_unlock_list',
      'vlt_wasm_issue_reveal_receipt', 'vlt_wasm_reveal_or_totp', 'vlt_wasm_mint_lease',
      'vlt_wasm_revoke_lease', 'vlt_wasm_blind_exec', 'vlt_wasm_wipe_ack',
      'vlt_wasm_add_entry', 'vlt_wasm_edit_entry', 'vlt_wasm_import_entry', 'vlt_wasm_delete_entry', 'vlt_wasm_gen_password',
      'vlt_wasm_health_audit', 'vlt_wasm_rotate_pass',
    ];
    for (const nm of reqExps) {
      if (typeof e[nm] !== 'function') {
        port.postMessage({ type: 'INIT_ERR', error: `ERR_CORRUPT: vaultd.wasm missing export ${nm}` });
        return;
      }
    }
    dead = false;
    port.onmessage = (pev) => { handleReq(pev.data); };
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (err) {
    port.postMessage({ type: 'INIT_ERR', error: String(err && err.message ? err.message : err) });
  }
};

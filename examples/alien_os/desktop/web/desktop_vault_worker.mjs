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
const MAX_OUT_CAP = 1048576;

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

function allocRawBytes(u8) {
  if (!(u8 instanceof Uint8Array)) throw new Error('ERR_ARG: expected Uint8Array');
  if (u8.length > MAX_REQ_STR_BYTES) throw new Error('ERR_SIZE: binary input exceeds 1 MiB cap');
  const allocLen = u8.length || 1;
  const p = Number(e.alien_wasm_alloc(allocLen));
  if (p <= 0) throw new Error('ERR_NOMEM: vaultd alien_wasm_alloc failed');
  if (u8.length > 0) new Uint8Array(e.memory.buffer, p, u8.length).set(u8);
  return { p, len: u8.length, allocLen };
}

function hexToU8(hex) {
  const s = String(hex || '');
  if ((s.length & 1) !== 0 || !/^[0-9a-fA-F]*$/.test(s)) throw new Error('ERR_FORMAT: invalid hex');
  const out = new Uint8Array(s.length >> 1);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(s.slice(i * 2, i * 2 + 2), 16);
  return out;
}

async function sha256HexWorker(u8) {
  if (!globalThis.crypto?.subtle) return '';
  const dig = new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', u8));
  let out = '';
  for (let i = 0; i < dig.length; i++) out += dig[i].toString(16).padStart(2, '0');
  return out;
}

// Non-reexecuting bounded output buffer (never runs mutating Wasm exports twice!).
function callJsonOut(fn, cap = MAX_OUT_CAP) {
  const c = Math.min(Math.max(cap, 4096), MAX_OUT_CAP);
  const p = Number(e.alien_wasm_alloc(c));
  if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
  let slice = null;
  try {
    const r = Number(fn(p, c));
    if (Number.isSafeInteger(r) && r < 0) {
      throw new Error(`ERR_LIMIT: vaultd output buffer cap (${c} B) exceeded (need ${-r - 1} B)`);
    }
    if (!Number.isSafeInteger(r) || r > c) {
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

// Isolated disposable async-compiled v2 / PQ Wasm execution (pins SHA-256 against INIT_VAULT_WORKER manifest
// digest BEFORE compiling or feeding any vault data! Full linear-memory zeroing after EVERY call!).
async function runDisposableLab(wasmBytes, demoKind, seedHex, msg, allowSecrets = false) {
  if (!(wasmBytes instanceof Uint8Array)) {
    return { ok: false, error: 'ERR_ARG: missing lab wasm bytes' };
  }
  const wantCid = demoKind === 'pq_hybrid' ? String(sessionMeta.pqCid || '') : String(sessionMeta.v2Cid || '');
  if (!/^[0-9a-f]{64}$/.test(wantCid)) {
    return { ok: false, error: 'ERR_POLICY: worker missing pinned lab wasm SHA-256 digest' };
  }
  const gotCid = await sha256HexWorker(wasmBytes);
  if (gotCid !== wantCid) {
    return { ok: false, error: 'ERR_CORRUPT: lab wasm SHA-256 mismatch inside vault_broker worker' };
  }
  const fnName = demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
    : (demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
      : (demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo'
        : (demoKind === 'webauthn_ssh' ? 'vlt_v2_wasm_webauthn_ssh_demo'
          : (demoKind === 'pq_hybrid' ? 'vlt_pq_wasm_hybrid_demo' : ''))));
  const isCustom = demoKind === 'import_user' || demoKind === 'backup_export' || (allowSecrets && demoKind === 'backup_restore_file');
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
      // NEVER release plaintext secrets across MessagePort unless Worker-internal `allowSecrets === true`!
      const inc = BigInt(allowSecrets ? 1 : 0);
      n2 = Number(ex.vlt_v2_wasm_import_user(af.p, BigInt(af.len), at.p, BigInt(at.len), inc, op2, BigInt(outCap)));
    } else if (demoKind === 'backup_export' && typeof ex.vlt_v2_wasm_backup_export_restore === 'function') {
      const sealMode = msg.sealMode === 'rk1' ? 1 : 0;
      if (sealMode === 0 && (!msg.backupPass || String(msg.backupPass).length < 8)) {
        return { ok: false, error: 'ERR_ARG: backup passphrase must be >= 8 chars' };
      }
      const ap = alloc2(sealMode === 1 ? '' : String(msg.backupPass || ''));
      const as = alloc2(seedHex);
      const ac = alloc2(msg.importText || '');
      n2 = Number(ex.vlt_v2_wasm_backup_export_restore(BigInt(sealMode), ap.p, BigInt(ap.len), as.p, BigInt(as.len), ac.p, BigInt(ac.len), op2, BigInt(outCap)));
    } else if (allowSecrets && demoKind === 'backup_restore_file' && typeof ex.vlt_v2_wasm_backup_restore_file === 'function') {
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
    const resObj = await runDisposableLab(bytes, msg.demoKind, seedHex, msg, false);
    if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) {
      port.postMessage({ ok: false, error: 'ERR_REVOKED: locked during lab op', reqId, op, lockEpoch: sessionMeta.lockEpoch });
      return;
    }
    port.postMessage({ ...resObj, reqId, op, lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  // Track R3-2: Worker-internal zero-plaintext live import (vaultd_v2.wasm -> vaultd.wasm inside Worker;
  // wrapped in full try/catch so errors NEVER hang main thread & traps wipe cleanly!).
  if (op === 'IMPORT_INTO_LIVE_VAULT') {
    let rows = [];
    try {
      const seedHex = workerSeedHex();
      if (!seedHex) {
        port.postMessage({ ok: false, error: 'ERR_RNG: CSPRNG unavailable', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      const kind = msg.importFormat === 'aosvltbk1' ? 'backup_restore_file' : 'import_user';
      const parsed = await runDisposableLab(msg.v2WasmBytes, kind, seedHex, msg, true);
      if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) {
        port.postMessage({ ok: false, error: 'ERR_REVOKED: locked during import', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      if (!parsed?.ok) {
        port.postMessage({ ok: false, error: String(parsed?.error || 'ERR_FORMAT: import failed'), reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      rows = Array.isArray(parsed.entries) ? parsed.entries : [];
      let added = 0, skipped = 0, lastCommit = null;
      for (const row of rows) {
        if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) break;
        const secHex = typeof row?.secret_hex === 'string' ? row.secret_hex : '';
        if (!row || !row.portable || !secHex || !row.target) { skipped++; continue; }
        const rSeed = workerSeedHex();
        if (!rSeed) throw new Error('ERR_RNG: CSPRNG unavailable');
        const metaPack = BigInt(safeIntArg(row.cat, 3) & 255)
          | (BigInt(safeIntArg(row.kind, 8) & 255) << 8n)
          | (BigInt(safeIntArg(row.totp_alg, 0) & 255) << 16n)
          | (BigInt(safeIntArg(row.totp_period, 0) & 255) << 24n)
          | (BigInt(safeIntArg(row.totp_digits, 0) & 255) << 32n);
        const fullUrl = String(row.target || '') + String(row.path || '');
        const secU8 = hexToU8(secHex);
        let hsSec = null;
        let ir = null;
        try {
          hsSec = allocRawBytes(secU8);
          ir = withAllocs(
            [String(row.label || 'Imported'), String(row.username || ''), fullUrl, rSeed],
            ([al, au, ar, asd]) => callJsonOut((optr, ocap) => e.vlt_wasm_import_entry(
              metaPack, al.p, BigInt(al.len), au.p, BigInt(au.len), ar.p, BigInt(ar.len),
              hsSec.p, BigInt(hsSec.len), asd.p, BigInt(asd.len), BigInt(workerNowMs()), optr, BigInt(ocap)))
          );
        } finally {
          secU8.fill(0);
          if (hsSec) zeroAndFree(hsSec.p, hsSec.allocLen);
          row.secret_hex = '';
        }
        if (ir?.ok) { added++; lastCommit = ir; } else { skipped++; }
      }
      if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) {
        port.postMessage({ ok: false, error: 'ERR_REVOKED: locked during import commit', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      if (!lastCommit) {
        port.postMessage({ ok: false, error: 'ERR_ARG: no eligible portable entries imported', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      port.postMessage({
        ok: true, importedCount: added, skippedCount: skipped, totalParsed: rows.length,
        vault_hex: lastCommit.vault_hex, anchor_sha256: lastCommit.anchor_sha256,
        vault_gen: lastCommit.vault_gen, audit_head: lastCommit.audit_head, entries: lastCommit.entries,
        reqId, op, lockEpoch: sessionMeta.lockEpoch,
      });
    } catch (err) {
      const em = String(err && err.message ? err.message : err);
      if (em.startsWith('ERR_ARG:') || em.startsWith('ERR_SIZE:') || em.startsWith('ERR_LIMIT:') || em.startsWith('ERR_FORMAT:') || em.startsWith('ERR_RNG:')) {
        port.postMessage({ ok: false, error: em, reqId, op, lockEpoch: sessionMeta.lockEpoch });
      } else {
        try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') e.vlt_wasm_wipe_ack(); } catch (_) {}
        wipeWasmExports(e);
        dead = true;
        port.postMessage({ ok: false, error: `ERR_TRAP: ${em}`, reqId, op, lockEpoch: sessionMeta.lockEpoch });
      }
    } finally {
      for (const row of rows) { if (row) { row.secret = ''; row.secret_hex = ''; } }
    }
    return;
  }
  // Track R3-2: Worker-internal zero-plaintext LIVE vault backup export (pins vaultd_v2.wasm SHA-256 BEFORE reading
  // any plaintext, and emits strict allowlisted schema response!).
  if (op === 'EXPORT_LIVE_BACKUP') {
    let expCsv = null;
    try {
      const seedHex = workerSeedHex();
      if (!seedHex) {
        port.postMessage({ ok: false, error: 'ERR_RNG: CSPRNG unavailable', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      // Verify pinned vaultd_v2.wasm digest BEFORE reading plaintext out of vaultd.wasm!
      const wantCid = String(sessionMeta.v2Cid || '');
      if (!(msg.v2WasmBytes instanceof Uint8Array) || !/^[0-9a-f]{64}$/.test(wantCid) ||
          (await sha256HexWorker(msg.v2WasmBytes)) !== wantCid) {
        port.postMessage({ ok: false, error: 'ERR_CORRUPT: vaultd_v2.wasm digest verification failed before export', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      expCsv = callJsonOut((optr, ocap) => e.vlt_wasm_export_portable_csv(optr, BigInt(ocap)));
      if (!expCsv?.ok || !expCsv.count || !expCsv.csv) {
        port.postMessage({ ok: false, error: expCsv?.error || 'ERR_NOENT: no portable entries in live vault to export', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      const sealed = await runDisposableLab(msg.v2WasmBytes, 'backup_export', seedHex, {
        sealMode: msg.sealMode === 'rk1' ? 'rk1' : 'passphrase',
        backupPass: msg.backupPass || '',
        importText: expCsv.csv,
      }, true);
      expCsv.csv = '';
      if (dead || Number(lockEpoch) !== sessionMeta.lockEpoch) {
        port.postMessage({ ok: false, error: 'ERR_REVOKED: locked during live backup export', reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      if (!sealed?.ok) {
        port.postMessage({ ok: false, error: String(sealed?.error || 'ERR_STATE: live backup export failed'), reqId, op, lockEpoch: sessionMeta.lockEpoch });
        return;
      }
      // Strict response schema allowlist (never spread arbitrary Wasm fields across MessagePort!).
      port.postMessage({
        ok: true,
        seal_mode: String(sealed.seal_mode || ''),
        kdf: String(sealed.kdf || ''),
        verified: Boolean(sealed.verified),
        rk1_kit: String(sealed.rk1_kit || ''),
        backup_bytes: Number(sealed.backup_bytes || 0),
        backup_hex: String(sealed.backup_hex || ''),
        exported_count: Number(sealed.exported_count || 0),
        excluded_count: Number(expCsv.excluded_count || 0),
        reqId, op, lockEpoch: sessionMeta.lockEpoch,
      });
    } catch (err) {
      if (expCsv) expCsv.csv = '';
      const em = String(err && err.message ? err.message : err);
      port.postMessage({ ok: false, error: em, reqId, op, lockEpoch: sessionMeta.lockEpoch });
    }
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
    } else if (op === 'BEGIN_CONSENT') {
      const scopePack = BigInt(safeIntArg(msg.agentDom, 0) & 65535)
        | (BigInt(safeIntArg(msg.authMode, 0) & 255) << 16n)
        | (BigInt(safeIntArg(msg.maxTier, 0) & 255) << 24n);
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_begin_consent(
        BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.actMask)), scopePack, nowMs, optr, BigInt(ocap)), 4096);
    } else if (op === 'ISSUE_REVEAL_RECEIPT') {
      resObj = withAllocs([String(msg.consentToken || '')], ([at]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_issue_reveal_receipt(
          BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.consentId, 0)),
          at.p, BigInt(at.len), nowMs, optr, BigInt(ocap)), 4096));
    } else if (op === 'REVEAL_OR_TOTP') {
      const callerDom = safeIntArg(msg.callerDom, 0);
      const rcptId = safeIntArg(msg.receiptId, 0);
      resObj = callJsonOut((optr, ocap) => e.vlt_wasm_reveal_or_totp(
        BigInt(callerDom), BigInt(safeIntArg(msg.entryId)), BigInt(rcptId), nowMs, optr, BigInt(ocap)), 16384);
    } else if (op === 'MINT_LEASE') {
      const agentDom = safeIntArg(msg.agentDom, 0);
      resObj = withAllocs([String(msg.consentToken || '')], ([at]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_mint_lease(
          BigInt(agentDom), BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.authMode)),
          BigInt(safeIntArg(msg.scopeTier, 1)), BigInt(safeIntArg(msg.consentId, 0)),
          at.p, BigInt(at.len), nowMs, optr, BigInt(ocap)), 4096));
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
    if (em.startsWith('ERR_ARG:') || em.startsWith('ERR_SIZE:') || em.startsWith('ERR_LIMIT:') || em.startsWith('ERR_FORMAT:')) {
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
    v2Cid: typeof m.v2Cid === 'string' ? m.v2Cid : '',
    pqCid: typeof m.pqCid === 'string' ? m.pqCid : '',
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
      'vlt_wasm_begin_consent', 'vlt_wasm_issue_reveal_receipt', 'vlt_wasm_reveal_or_totp', 'vlt_wasm_mint_lease',
      'vlt_wasm_revoke_lease', 'vlt_wasm_blind_exec', 'vlt_wasm_wipe_ack',
      'vlt_wasm_add_entry', 'vlt_wasm_edit_entry', 'vlt_wasm_import_entry', 'vlt_wasm_export_portable_csv',
      'vlt_wasm_delete_entry', 'vlt_wasm_gen_password', 'vlt_wasm_health_audit', 'vlt_wasm_rotate_pass',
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

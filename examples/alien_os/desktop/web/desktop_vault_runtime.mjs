// examples/alien_os/desktop/web/desktop_vault_runtime.mjs -- Shared Constants, CSPRNG Helpers &
// Zero-Import In-Process Wasm Executors (Node.js E2E fallback) for AlienKey Vault Bridge.
// Hardened against 3-provider red-team (Opus+Neon+Sol): strict hex grammar, full linear-memory
// zeroing on wipe/trap/terminate, non-reexecuting bounded callJson, input/output buffer zeroing,
// monotonic clock for TTLs, and disposable v2/PQ Wasm instances.

export const TE = new TextEncoder();
export const TD = new TextDecoder();
export const HEX64_RE = /^[0-9a-f]{64}$/;
export const HEX_EVEN_RE = /^(?:[0-9a-fA-F]{2})+$/;
export const DEMO_PASS = 'AlienKey-Demo-2026!';
export const STORAGE_KEY_SLOT0 = 'alienkey.vault.slot0.v2';
export const STORAGE_KEY_SLOT1 = 'alienkey.vault.slot1.v2';
export const STORAGE_KEY_ANCHOR = 'alienkey.vault.anchor.v2';
export const ARM_DELAY_MS = 400;
const MAX_CALL_CAP = 1048576;
const MAX_IN_BYTES = 1048576;

export function monoNowMs() {
  if (globalThis.performance && typeof globalThis.performance.now === 'function') {
    return globalThis.performance.now();
  }
  return Date.now();
}

export function randomHex(nBytes = 32) {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new Error('ERR_RNG: Web Crypto CSPRNG unavailable (fail closed)');
  }
  const b = new Uint8Array(nBytes);
  try {
    globalThis.crypto.getRandomValues(b);
    return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  } finally {
    b.fill(0);
  }
}

export function hexToBytes(hex, maxBytes = 2097152) {
  if (typeof hex !== 'string' || hex.length === 0 || (hex.length & 1) !== 0) return null;
  if (hex.length > maxBytes * 2 || !HEX_EVEN_RE.test(hex)) return null;
  const out = new Uint8Array(hex.length >> 1);
  for (let i = 0; i < out.length; i++) {
    out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
  return out;
}

export function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text !== undefined && text !== null) node.textContent = String(text);
  return node;
}

function wipeExportsFull(e) {
  if (!e) return;
  try { if (typeof e.vlt_wasm_wipe_ack === 'function') e.vlt_wasm_wipe_ack(); } catch (_) {}
  try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
  try { if (e.memory && e.memory.buffer) new Uint8Array(e.memory.buffer).fill(0); } catch (_) {}
}

function safeIntArg(v, defv = 0) {
  if (v === undefined || v === null) return defv;
  if (!Number.isSafeInteger(v) || v < 0) throw new Error('ERR_ARG: invalid non-negative integer argument');
  return v;
}

// Direct in-process zero-import executor used ONLY when Web Worker is unavailable (Node.js E2E).
export function createInProcVaultExec(wasmModule) {
  const inst = new WebAssembly.Instance(wasmModule, {});
  const e = inst.exports;
  if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
  const baseEpochMs = Math.floor(Date.now());
  const baseMonoMs = monoNowMs();
  let lastNow = 0;
  let dead = false;
  // Anchored monotonic clock: immune to wall-clock rollback!
  const nextNow = (advanceMs = 0) => {
    const n = baseEpochMs + Math.max(0, Math.floor(monoNowMs() - baseMonoMs));
    const adv = Number.isFinite(advanceMs) && advanceMs > 0 ? Math.floor(advanceMs) : 0;
    const cand = Math.max(n, lastNow + adv);
    lastNow = cand > lastNow ? cand : (lastNow + 1);
    return BigInt(lastNow);
  };
  const zeroFree = (p, len) => {
    try { if (len > 0 && p > 0 && e.memory) new Uint8Array(e.memory.buffer, p, len).fill(0); } catch (_) {}
    try { if (p > 0 && typeof e.alien_wasm_free === 'function') e.alien_wasm_free(p); } catch (_) {}
  };
  const allocBytes = (u8) => {
    if (u8.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: binary input exceeds 1 MiB cap');
    const allocLen = u8.length || 1;
    const p = Number(e.alien_wasm_alloc(allocLen));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd alloc failed');
    if (u8.length > 0) new Uint8Array(e.memory.buffer, p, u8.length).set(u8);
    return { p, len: u8.length, allocLen };
  };
  const allocStr = (s) => {
    const str = String(s || '');
    if (str.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
    const bytes = TE.encode(str);
    try {
      if (bytes.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
      const allocLen = bytes.length || 1;
      const p = Number(e.alien_wasm_alloc(allocLen));
      if (p <= 0) throw new Error('ERR_NOMEM: vaultd alloc failed');
      if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
      return { p, len: bytes.length, allocLen };
    } finally {
      bytes.fill(0);
    }
  };
  // Single-shot bounded output buffer (NEVER re-executes state-mutating exports!).
  const callJson = (fn, cap = MAX_CALL_CAP) => {
    const c = Math.min(Math.max(cap, 4096), MAX_CALL_CAP);
    const p = Number(e.alien_wasm_alloc(c));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
    let slice = null;
    try {
      const r = Number(fn(p, c));
      if (Number.isSafeInteger(r) && r < 0) {
        throw new Error(`ERR_LIMIT: vaultd output buffer cap (${c} B) exceeded (need ${-r - 1} B)`);
      }
      if (!Number.isSafeInteger(r) || r > c) {
        throw new Error(`ERR_STATE: vaultd wasm rc=${r}`);
      }
      slice = new Uint8Array(e.memory.buffer, p, r).slice();
      return JSON.parse(TD.decode(slice));
    } finally {
      if (slice) slice.fill(0);
      zeroFree(p, c);
    }
  };
  const withA = (ss, fn) => {
    const hs = [];
    try { for (const s of ss) hs.push(allocStr(s)); return fn(hs); } finally {
      for (const h of hs) zeroFree(h.p, h.allocLen);
    }
  };
  const dispose = () => {
    dead = true;
    wipeExportsFull(e);
  };
  const run = (msg) => {
    if (msg.op === 'WIPE_AND_ACK') {
      let ack = true;
      try { if (typeof e.vlt_wasm_wipe_ack === 'function') ack = Number(e.vlt_wasm_wipe_ack()) === 1; } catch (_) { ack = false; }
      dispose();
      return { ok: true, op: 'WIPE_AND_ACK', acked: ack };
    }
    if (dead) return { ok: false, error: 'ERR_STATE: vaultd wiped' };
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    const now = nextNow(msg._testAdvanceMs || 0);
    try {
      if (msg.op === 'INIT_DEMO') {
        return withA([msg.pass, msg.seedHex], ([ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'UNLOCK_LIST') {
        return withA([msg.vaultHex, msg.expectedAnchorSha256 || '', msg.pass, msg.seedHex], ([ah, aa, ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_unlock_list(
            ah.p, BigInt(ah.len), aa.p, BigInt(aa.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'BEGIN_CONSENT') {
        const scopePack = BigInt(safeIntArg(msg.agentDom, 0) & 65535)
          | (BigInt(safeIntArg(msg.authMode, 0) & 255) << 16n)
          | (BigInt(safeIntArg(msg.maxTier, 0) & 255) << 24n);
        return callJson((op, oc) => e.vlt_wasm_begin_consent(
          BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.actMask)), scopePack, now, op, BigInt(oc)), 4096);
      }
      if (msg.op === 'ISSUE_REVEAL_RECEIPT') {
        return withA([msg.consentToken || ''], ([at]) =>
          callJson((op, oc) => e.vlt_wasm_issue_reveal_receipt(
            BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.consentId, 0)),
            at.p, BigInt(at.len), now, op, BigInt(oc)), 4096));
      }
      if (msg.op === 'REVEAL_OR_TOTP') {
        const cdom = safeIntArg(msg.callerDom, 0);
        const rid = safeIntArg(msg.receiptId, 0);
        return callJson((op, oc) => e.vlt_wasm_reveal_or_totp(BigInt(cdom), BigInt(safeIntArg(msg.entryId)), BigInt(rid), now, op, BigInt(oc)), 16384);
      }
      if (msg.op === 'MINT_LEASE') {
        const adom = safeIntArg(msg.agentDom, 0);
        return withA([msg.consentToken || ''], ([at]) =>
          callJson((op, oc) => e.vlt_wasm_mint_lease(
            BigInt(adom), BigInt(safeIntArg(msg.entryId)), BigInt(safeIntArg(msg.authMode)),
            BigInt(safeIntArg(msg.scopeTier, 1)), BigInt(safeIntArg(msg.consentId, 0)),
            at.p, BigInt(at.len), now, op, BigInt(oc)), 4096));
      }
      if (msg.op === 'REVOKE_LEASE') {
        return callJson((op, oc) => e.vlt_wasm_revoke_lease(BigInt(safeIntArg(msg.leaseId)), op, BigInt(oc)), 4096);
      }
      if (msg.op === 'BLIND_EXEC') {
        const adom = safeIntArg(msg.agentDom, 0);
        const tf = msg.topFrame === 1 ? 1 : 0;
        return withA([msg.chalHex || '', msg.seedHex], ([ac, as]) =>
          callJson((op, oc) => e.vlt_wasm_blind_exec(
            BigInt(safeIntArg(msg.leaseId)), BigInt(adom), BigInt(safeIntArg(msg.entryId)),
            BigInt(safeIntArg(msg.authMode)), BigInt(tf), ac.p, BigInt(ac.len), as.p, BigInt(as.len), now, op, BigInt(oc))));
      }
      if (msg.op === 'ADD_ENTRY') {
        return withA([msg.label || '', msg.username || '', msg.url || '', msg.secret || '', msg.seedHex], ([al, au, ar, as0, asd]) =>
          callJson((op, oc) => e.vlt_wasm_add_entry(
            BigInt(safeIntArg(msg.catId, 3)), al.p, BigInt(al.len), au.p, BigInt(au.len),
            ar.p, BigInt(ar.len), as0.p, BigInt(as0.len), asd.p, BigInt(asd.len), now, op, BigInt(oc))));
      }
      if (msg.op === 'EDIT_ENTRY') {
        return withA([msg.label || '', msg.username || '', msg.url || '', msg.secret || '', msg.seedHex], ([al, au, ar, as0, asd]) =>
          callJson((op, oc) => e.vlt_wasm_edit_entry(
            BigInt(safeIntArg(msg.entryId)), al.p, BigInt(al.len), au.p, BigInt(au.len),
            ar.p, BigInt(ar.len), as0.p, BigInt(as0.len), asd.p, BigInt(asd.len), now, op, BigInt(oc))));
      }
      if (msg.op === 'DELETE_ENTRY') {
        return withA([msg.seedHex], ([asd]) =>
          callJson((op, oc) => e.vlt_wasm_delete_entry(
            BigInt(safeIntArg(msg.entryId)), asd.p, BigInt(asd.len), now, op, BigInt(oc))));
      }
      if (msg.op === 'GEN_PASSWORD') {
        return withA([msg.seedHex], ([asd]) =>
          callJson((op, oc) => e.vlt_wasm_gen_password(
            BigInt(safeIntArg(msg.length, 24)), asd.p, BigInt(asd.len), op, BigInt(oc)), 4096));
      }
      if (msg.op === 'HEALTH_AUDIT') {
        return callJson((op, oc) => e.vlt_wasm_health_audit(op, BigInt(oc)), 4096);
      }
      if (msg.op === 'ROTATE_PASS') {
        return withA([msg.oldPass || '', msg.newPass || '', msg.seedHex], ([ao, an, asd]) =>
          callJson((op, oc) => e.vlt_wasm_rotate_pass(
            ao.p, BigInt(ao.len), an.p, BigInt(an.len), asd.p, BigInt(asd.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'IMPORT_ENTRY') {
        const metaPack = BigInt(safeIntArg(msg.catId, 3) & 255)
          | (BigInt(safeIntArg(msg.credKind, 8) & 255) << 8n)
          | (BigInt(safeIntArg(msg.totpAlg, 0) & 255) << 16n)
          | (BigInt(safeIntArg(msg.totpPer, 0) & 255) << 24n)
          | (BigInt(safeIntArg(msg.totpDig, 0) & 255) << 32n);
        const secU8 = msg.secretBytes instanceof Uint8Array ? msg.secretBytes : hexToBytes(msg.secretHex || '');
        let hsSec = null;
        try {
          hsSec = allocBytes(secU8);
          return withA([msg.label || '', msg.username || '', msg.url || '', msg.seedHex],
            ([al, au, ar, asd]) => callJson((op, oc) => e.vlt_wasm_import_entry(
              metaPack, al.p, BigInt(al.len), au.p, BigInt(au.len), ar.p, BigInt(ar.len),
              hsSec.p, BigInt(hsSec.len), asd.p, BigInt(asd.len), now, op, BigInt(oc))));
        } finally {
          if (hsSec) zeroFree(hsSec.p, hsSec.allocLen);
          secU8.fill(0);
        }
      }
      if (msg.op === 'EXPORT_PORTABLE_CSV') {
        return callJson((op, oc) => e.vlt_wasm_export_portable_csv(op, BigInt(oc)));
      }
      return { ok: false, error: `ERR_NOSYS: ${msg.op}` };
    } catch (err) {
      const em = String(err && err.message ? err.message : err);
      if (em.startsWith('ERR_ARG:') || em.startsWith('ERR_SIZE:') || em.startsWith('ERR_LIMIT:') || em.startsWith('ERR_FORMAT:')) {
        return { ok: false, error: em };
      }
      dispose();
      return { ok: false, error: `ERR_TRAP: ${em}` };
    }
  };
  return { run, terminate: dispose };
}

// Disposable zero-import v2 / PQ Wasm executor (wipes ENTIRE linear memory after every single call!).
export function runInProcV2Lab(wasmModule, demoKind, seedHex, extra = {}, allowSecrets = false) {
  const fnName = demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
    : (demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
      : (demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo'
        : (demoKind === 'webauthn_ssh' ? 'vlt_v2_wasm_webauthn_ssh_demo'
          : (demoKind === 'pq_hybrid' ? 'vlt_pq_wasm_hybrid_demo' : ''))));
  const isCustom = demoKind === 'import_user' || demoKind === 'backup_export' || (allowSecrets && demoKind === 'backup_restore_file');
  if (!fnName && !isCustom) {
    return { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(demoKind)}` };
  }
  let ex = null;
  const outCap = MAX_CALL_CAP;
  let op2 = 0;
  let outSlice = null;
  const hs = [];
  const allocS = (s) => {
    const str = String(s || '');
    if (str.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
    const b = TE.encode(str);
    try {
      if (b.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
      const al = b.length || 1;
      const p = Number(ex.alien_wasm_alloc(al));
      if (p <= 0) throw new Error('ERR_NOMEM: vaultd_v2 alloc failed');
      if (b.length > 0) new Uint8Array(ex.memory.buffer, p, b.length).set(b);
      const h = { p, len: b.length, al };
      hs.push(h);
      return h;
    } finally {
      b.fill(0);
    }
  };
  try {
    const inst = new WebAssembly.Instance(wasmModule, {});
    ex = inst.exports;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    if (typeof ex.alien_wasm_alloc !== 'function' || typeof ex.alien_wasm_free !== 'function' || !ex.memory) {
      return { ok: false, error: 'ERR_CORRUPT: wasm missing allocator/memory exports' };
    }
    op2 = Number(ex.alien_wasm_alloc(outCap));
    if (op2 <= 0) return { ok: false, error: 'ERR_NOMEM: wasm alloc failed' };
    let n2 = -1;
    if (demoKind === 'import_user' && typeof ex.vlt_v2_wasm_import_user === 'function') {
      const af = allocS(extra.importFormat || 'csv');
      const at = allocS(extra.importText || '');
      const inc = BigInt(allowSecrets ? 1 : 0);
      n2 = Number(ex.vlt_v2_wasm_import_user(af.p, BigInt(af.len), at.p, BigInt(at.len), inc, op2, BigInt(outCap)));
    } else if (demoKind === 'backup_export' && typeof ex.vlt_v2_wasm_backup_export_restore === 'function') {
      const sealMode = extra.sealMode === 'rk1' ? 1 : 0;
      if (sealMode === 0 && (!extra.backupPass || String(extra.backupPass).length < 8)) {
        return { ok: false, error: 'ERR_ARG: backup passphrase must be >= 8 chars' };
      }
      const ap = allocS(sealMode === 1 ? '' : String(extra.backupPass || ''));
      const as = allocS(seedHex);
      const ac = allocS(extra.importText || '');
      n2 = Number(ex.vlt_v2_wasm_backup_export_restore(BigInt(sealMode), ap.p, BigInt(ap.len), as.p, BigInt(as.len), ac.p, BigInt(ac.len), op2, BigInt(outCap)));
    } else if (allowSecrets && demoKind === 'backup_restore_file' && typeof ex.vlt_v2_wasm_backup_restore_file === 'function') {
      if (!extra.backupKey || String(extra.backupKey).length < 1) {
        return { ok: false, error: 'ERR_ARG: passphrase or AOSVLT-RK1 key required to restore .aosvltbk1' };
      }
      const ah = allocS(extra.backupHex || '');
      const ak = allocS(extra.backupKey);
      n2 = Number(ex.vlt_v2_wasm_backup_restore_file(ah.p, BigInt(ah.len), ak.p, BigInt(ak.len), op2, BigInt(outCap)));
    } else if (fnName && typeof ex[fnName] === 'function') {
      const as = allocS(seedHex);
      n2 = Number(ex[fnName](as.p, BigInt(as.len), op2, BigInt(outCap)));
    } else {
      return { ok: false, error: `ERR_CORRUPT: wasm missing required export ${fnName || demoKind}` };
    }
    if (!Number.isSafeInteger(n2) || n2 < 0 || n2 > outCap) {
      return { ok: false, error: `ERR_STATE: wasm rc=${n2}` };
    }
    outSlice = new Uint8Array(ex.memory.buffer, op2, n2).slice();
    return JSON.parse(TD.decode(outSlice));
  } catch (err) {
    return { ok: false, error: `ERR_TRAP: ${String(err?.message || err)}` };
  } finally {
    if (outSlice) outSlice.fill(0);
    for (const h of hs) {
      if (ex && ex.memory) {
        try { if (h.p > 0) new Uint8Array(ex.memory.buffer, h.p, h.al).fill(0); } catch (_) {}
        try { if (h.p > 0 && typeof ex.alien_wasm_free === 'function') ex.alien_wasm_free(h.p); } catch (_) {}
      }
    }
    if (ex && ex.memory) {
      try { if (op2 > 0) new Uint8Array(ex.memory.buffer, op2, outCap).fill(0); } catch (_) {}
      try { if (op2 > 0 && typeof ex.alien_wasm_free === 'function') ex.alien_wasm_free(op2); } catch (_) {}
    }
    wipeExportsFull(ex);
  }
}

// Node E2E in-process live import & live backup helpers (keeps desktop_vault_bridge.mjs compact & strictly zero-UI-plaintext!).
export function runInProcLiveImport(inProc, v2Mod, format, textOrHex, backupKey) {
  const kind = format === 'aosvltbk1' ? 'backup_restore_file' : 'import_user';
  const parsed = runInProcV2Lab(v2Mod, kind, randomHex(32), {
    importFormat: format, importText: textOrHex, backupHex: textOrHex, backupKey,
  }, true);
  if (!parsed?.ok) return parsed || { ok: false, error: 'ERR_FORMAT: import failed' };
  let added = 0, skipped = 0, lastCommit = null;
  const rows = Array.isArray(parsed.entries) ? parsed.entries : [];
  try {
    for (const row of rows) {
      const secHex = typeof row?.secret_hex === 'string' ? row.secret_hex : '';
      if (!row?.portable || !secHex || !row.target) { skipped++; continue; }
      const ir = inProc.run({
        op: 'IMPORT_ENTRY', catId: row.cat || 3, credKind: row.kind || 8,
        totpAlg: row.totp_alg || 0, totpPer: row.totp_period || 0, totpDig: row.totp_digits || 0,
        label: row.label || 'Imported', username: row.username || '', url: String(row.target || '') + String(row.path || ''),
        secretHex: secHex, seedHex: randomHex(32),
      });
      row.secret_hex = '';
      if (ir?.ok) { added++; lastCommit = ir; } else { skipped++; }
    }
  } finally { for (const row of rows) { if (row) { row.secret = ''; row.secret_hex = ''; } } }
  return lastCommit ? {
    ok: true, importedCount: added, skippedCount: skipped, totalParsed: rows.length,
    vault_hex: lastCommit.vault_hex, anchor_sha256: lastCommit.anchor_sha256,
    vault_gen: lastCommit.vault_gen, audit_head: lastCommit.audit_head, entries: lastCommit.entries,
  } : { ok: false, error: 'ERR_ARG: no eligible portable entries imported' };
}

export function runInProcLiveExport(inProc, v2Mod, sealMode, backupPass) {
  const expCsv = inProc.run({ op: 'EXPORT_PORTABLE_CSV' });
  if (!expCsv?.ok || !expCsv.count || !expCsv.csv) {
    return { ok: false, error: expCsv?.error || 'ERR_NOENT: no portable entries to export' };
  }
  const r = runInProcV2Lab(v2Mod, 'backup_export', randomHex(32), { sealMode, backupPass, importText: expCsv.csv }, true);
  expCsv.csv = '';
  if (r && r.ok) r.excluded_count = Number(expCsv.excluded_count || 0);
  return r;
}

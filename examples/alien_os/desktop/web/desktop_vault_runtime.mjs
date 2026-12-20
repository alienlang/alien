// examples/alien_os/desktop/web/desktop_vault_runtime.mjs -- Shared Constants, CSPRNG Helpers &
// Zero-Import Wasm Executors (shared by desktop_vault_worker.mjs and Node.js E2E fallback).

export const TE = new TextEncoder(), TD = new TextDecoder();
export const HEX64_RE = /^[0-9a-f]{64}$/, HEX_EVEN_RE = /^(?:[0-9a-fA-F]{2})+$/;
export const DEMO_PASS = 'AlienKey-Demo-2026!', ARM_DELAY_MS = 400;
export const STORAGE_KEY_SLOT0 = 'alienkey.vault.slot0.v2', STORAGE_KEY_SLOT1 = 'alienkey.vault.slot1.v2', STORAGE_KEY_ANCHOR = 'alienkey.vault.anchor.v2';
const MAX_CALL_CAP = 1048576, MAX_IN_BYTES = 1048576;
const NON_FATAL_PFX = ['ERR_ARG:', 'ERR_SIZE:', 'ERR_LIMIT:', 'ERR_FORMAT:', 'ERR_RNG:'];

export const VAULTD_REQUIRED_EXPORTS = Object.freeze([
  'alien_wasm_alloc', 'alien_wasm_free', 'vlt_wasm_init_demo', 'vlt_wasm_unlock_list',
  'vlt_wasm_begin_consent', 'vlt_wasm_issue_reveal_receipt', 'vlt_wasm_reveal_or_totp',
  'vlt_wasm_mint_lease', 'vlt_wasm_revoke_lease', 'vlt_wasm_blind_exec', 'vlt_wasm_wipe_ack',
  'vlt_wasm_add_entry', 'vlt_wasm_edit_entry', 'vlt_wasm_import_entry',
  'vlt_wasm_export_portable_csv', 'vlt_wasm_delete_entry', 'vlt_wasm_gen_password',
  'vlt_wasm_health_audit', 'vlt_wasm_rotate_pass',
]);

const LAB_FN_MAP = Object.assign(Object.create(null), {
  rk1: 'vlt_v2_wasm_rk1_backup_demo', hw_uv1: 'vlt_v2_wasm_hw_uv1_demo',
  sync_relay: 'vlt_v2_wasm_sync_relay_demo', webauthn_ssh: 'vlt_v2_wasm_webauthn_ssh_demo', pq_hybrid: 'vlt_pq_wasm_hybrid_demo',
});

export const monoNowMs = () => (typeof globalThis.performance?.now === 'function' ? globalThis.performance.now() : Date.now());
export function randomHex(nBytes = 32) {
  if (typeof globalThis.crypto?.getRandomValues !== 'function') throw new Error('ERR_RNG: Web Crypto CSPRNG unavailable (fail closed)');
  const b = new Uint8Array(nBytes);
  try { globalThis.crypto.getRandomValues(b); return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join(''); }
  finally { b.fill(0); }
}
export function hexToBytes(hex, maxBytes = 2097152) {
  if (typeof hex !== 'string' || !hex.length || (hex.length & 1) !== 0 || hex.length > maxBytes * 2 || !HEX_EVEN_RE.test(hex)) return null;
  const out = new Uint8Array(hex.length >> 1);
  for (let i = 0; i < out.length; i++) out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  return out;
}
export function el(tag, cls, text) {
  const n = document.createElement(tag);
  if (cls) n.className = cls;
  if (text !== undefined && text !== null) n.textContent = String(text);
  return n;
}
export function wipeExportsFull(e) {
  if (!e) return;
  try { if (typeof e.vlt_wasm_wipe_ack === 'function') e.vlt_wasm_wipe_ack(); } catch (_) {}
  try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
  try { if (e.memory?.buffer) new Uint8Array(e.memory.buffer).fill(0); } catch (_) {}
}

function safeIntArg(v, defv = 0) {
  if (v === undefined || v === null) return defv;
  if (!Number.isSafeInteger(v) || v < 0) throw new Error('ERR_ARG: invalid non-negative integer argument');
  return v;
}
function zeroFree(e, p, len) {
  try { if (len > 0 && p > 0 && e.memory) new Uint8Array(e.memory.buffer, p, len).fill(0); } catch (_) {}
  try { if (p > 0 && typeof e.alien_wasm_free === 'function') e.alien_wasm_free(p); } catch (_) {}
}
function allocBytes(e, u8, label = 'vaultd') {
  if (!(u8 instanceof Uint8Array)) throw new Error('ERR_ARG: expected Uint8Array');
  if (u8.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: binary input exceeds 1 MiB cap');
  const allocLen = u8.length || 1, p = Number(e.alien_wasm_alloc(allocLen));
  if (p <= 0) throw new Error(`ERR_NOMEM: ${label} alloc failed`);
  if (u8.length > 0) new Uint8Array(e.memory.buffer, p, u8.length).set(u8);
  return { p, len: u8.length, allocLen };
}
function allocStr(e, s, label = 'vaultd') {
  const str = String(s || '');
  if (str.length > MAX_IN_BYTES) throw new Error('ERR_SIZE: input exceeds 1 MiB cap');
  const bytes = TE.encode(str);
  try { return allocBytes(e, bytes, label); } finally { bytes.fill(0); }
}

export function createVaultExec(inst, opts = {}) {
  const e = inst.exports, B = BigInt;
  const forceLocalSeed = Boolean(opts.forceLocalSeed), allowTestClock = opts.allowTestClock !== false, allowDirectPlaintextOps = opts.allowDirectPlaintextOps !== false;
  if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
  const baseEpochMs = Math.floor(Date.now()), baseMonoMs = monoNowMs();
  let lastNow = 0, dead = false;

  const nextNow = (advanceMs = 0) => {
    const n = baseEpochMs + Math.max(0, Math.floor(monoNowMs() - baseMonoMs));
    const adv = Number.isFinite(advanceMs) && advanceMs > 0 ? Math.floor(advanceMs) : 0;
    const cand = Math.max(n, lastNow + adv);
    lastNow = cand > lastNow ? cand : (lastNow + 1);
    return B(lastNow);
  };
  const callJson = (fn, cap = MAX_CALL_CAP) => {
    const c = Math.min(Math.max(cap, 4096), MAX_CALL_CAP), p = Number(e.alien_wasm_alloc(c));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
    let slice = null;
    try {
      const r = Number(fn(p, c));
      if (Number.isSafeInteger(r) && r < 0) throw new Error(`ERR_LIMIT: vaultd output buffer cap (${c} B) exceeded (need ${-r - 1} B)`);
      if (!Number.isSafeInteger(r) || r > c) throw new Error(`ERR_STATE: vaultd wasm rc=${r}`);
      slice = new Uint8Array(e.memory.buffer, p, r).slice();
      return JSON.parse(TD.decode(slice));
    } finally { if (slice) slice.fill(0); zeroFree(e, p, c); }
  };
  const withA = (ss, fn) => {
    const hs = [];
    try { for (const s of ss) hs.push(allocStr(e, s)); return fn(hs); }
    finally { for (const h of hs) zeroFree(e, h.p, h.allocLen); }
  };
  const getSeed = (msg) => (forceLocalSeed ? randomHex(32) : (msg.seedHex || randomHex(32)));
  const dispose = () => { dead = true; wipeExportsFull(e); };

  const runCore = (msg, internal) => {
    if (msg.op === 'WIPE_AND_ACK') {
      let ack = true;
      try { if (typeof e.vlt_wasm_wipe_ack === 'function') ack = Number(e.vlt_wasm_wipe_ack()) === 1; } catch (_) { ack = false; }
      dispose(); return { ok: true, op: 'WIPE_AND_ACK', acked: ack };
    }
    if (dead) return { ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' };
    const prod = B(msg.prodKdf ? 1 : 0), now = nextNow(allowTestClock && !internal ? (msg._testAdvanceMs || 0) : 0), bi = (v, d = 0) => B(safeIntArg(v, d));
    try {
      switch (msg.op) {
        case 'INIT_DEMO':
          return withA([msg.pass, getSeed(msg)], ([ap, as]) => callJson((op, oc) => e.vlt_wasm_init_demo(ap.p, B(ap.len), as.p, B(as.len), prod, op, B(oc))));
        case 'UNLOCK_LIST':
          return withA([msg.vaultHex, msg.expectedAnchorSha256 || '', msg.pass, getSeed(msg)], ([ah, aa, ap, as]) =>
            callJson((op, oc) => e.vlt_wasm_unlock_list(ah.p, B(ah.len), aa.p, B(aa.len), ap.p, B(ap.len), as.p, B(as.len), prod, op, B(oc))));
        case 'BEGIN_CONSENT': {
          const scopePack = B(safeIntArg(msg.agentDom) & 65535) | (B(safeIntArg(msg.authMode) & 255) << 16n) | (B(safeIntArg(msg.maxTier) & 255) << 24n);
          return callJson((op, oc) => e.vlt_wasm_begin_consent(bi(msg.entryId), bi(msg.actMask), scopePack, now, op, B(oc)), 4096);
        }
        case 'ISSUE_REVEAL_RECEIPT':
          return withA([msg.consentToken || ''], ([at]) => callJson((op, oc) => e.vlt_wasm_issue_reveal_receipt(bi(msg.entryId), bi(msg.consentId), at.p, B(at.len), now, op, B(oc)), 4096));
        case 'REVEAL_OR_TOTP':
          return callJson((op, oc) => e.vlt_wasm_reveal_or_totp(bi(msg.callerDom), bi(msg.entryId), bi(msg.receiptId), now, op, B(oc)), 16384);
        case 'MINT_LEASE':
          return withA([msg.consentToken || ''], ([at]) => callJson((op, oc) => e.vlt_wasm_mint_lease(bi(msg.agentDom), bi(msg.entryId), bi(msg.authMode), bi(msg.scopeTier, 1), bi(msg.consentId), at.p, B(at.len), now, op, B(oc)), 4096));
        case 'REVOKE_LEASE':
          return callJson((op, oc) => e.vlt_wasm_revoke_lease(bi(msg.leaseId), op, B(oc)), 4096);
        case 'BLIND_EXEC':
          return withA([msg.chalHex || '', getSeed(msg)], ([ac, as]) =>
            callJson((op, oc) => e.vlt_wasm_blind_exec(bi(msg.leaseId), bi(msg.agentDom), bi(msg.entryId), bi(msg.authMode), B(msg.topFrame === 1 ? 1 : 0), ac.p, B(ac.len), as.p, B(as.len), now, op, B(oc))));
        case 'ADD_ENTRY':
        case 'EDIT_ENTRY': {
          const isAdd = msg.op === 'ADD_ENTRY', fn = isAdd ? e.vlt_wasm_add_entry : e.vlt_wasm_edit_entry, firstArg = isAdd ? bi(msg.catId, 3) : bi(msg.entryId);
          return withA([msg.label || '', msg.username || '', msg.url || '', msg.secret || '', getSeed(msg)], ([al, au, ar, as0, asd]) =>
            callJson((op, oc) => fn(firstArg, al.p, B(al.len), au.p, B(au.len), ar.p, B(ar.len), as0.p, B(as0.len), asd.p, B(asd.len), now, op, B(oc))));
        }
        case 'DELETE_ENTRY':
          return withA([getSeed(msg)], ([asd]) => callJson((op, oc) => e.vlt_wasm_delete_entry(bi(msg.entryId), asd.p, B(asd.len), now, op, B(oc))));
        case 'GEN_PASSWORD':
          return withA([getSeed(msg)], ([asd]) => callJson((op, oc) => e.vlt_wasm_gen_password(bi(msg.length, 24), asd.p, B(asd.len), op, B(oc)), 4096));
        case 'HEALTH_AUDIT':
          return callJson((op, oc) => e.vlt_wasm_health_audit(op, B(oc)), 4096);
        case 'ROTATE_PASS':
          return withA([msg.oldPass || '', msg.newPass || '', getSeed(msg)], ([ao, an, asd]) => callJson((op, oc) => e.vlt_wasm_rotate_pass(ao.p, B(ao.len), an.p, B(an.len), asd.p, B(asd.len), prod, op, B(oc))));
        case 'IMPORT_ENTRY': {
          if (!internal && !allowDirectPlaintextOps) return { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(msg.op)}` };
          const metaPack = B(safeIntArg(msg.catId, 3) & 255) | (B(safeIntArg(msg.credKind, 8) & 255) << 8n)
            | (B(safeIntArg(msg.totpAlg) & 255) << 16n) | (B(safeIntArg(msg.totpPer) & 255) << 24n) | (B(safeIntArg(msg.totpDig) & 255) << 32n);
          const secU8 = msg.secretBytes instanceof Uint8Array ? msg.secretBytes : hexToBytes(msg.secretHex || '');
          if (!secU8) throw new Error('ERR_FORMAT: invalid hex');
          let hsSec = null;
          try {
            hsSec = allocBytes(e, secU8);
            return withA([msg.label || '', msg.username || '', msg.url || '', getSeed(msg)], ([al, au, ar, asd]) =>
              callJson((op, oc) => e.vlt_wasm_import_entry(metaPack, al.p, B(al.len), au.p, B(au.len), ar.p, B(ar.len), hsSec.p, B(hsSec.len), asd.p, B(asd.len), now, op, B(oc))));
          } finally { if (hsSec) zeroFree(e, hsSec.p, hsSec.allocLen); secU8.fill(0); }
        }
        case 'EXPORT_PORTABLE_CSV':
          if (!internal && !allowDirectPlaintextOps) return { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(msg.op)}` };
          return callJson((op, oc) => e.vlt_wasm_export_portable_csv(op, B(oc)));
        default: return { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(msg.op)}` };
      }
    } catch (err) {
      const em = String(err?.message || err);
      if (NON_FATAL_PFX.some((p) => em.startsWith(p))) return { ok: false, error: em };
      dispose(); return { ok: false, error: `ERR_TRAP: ${em}` };
    }
  };
  return { run: (msg) => runCore(msg, false), runInternal: (msg) => runCore(msg, true), terminate: dispose, isDead: () => dead };
}

export const createInProcVaultExec = (wasmModule) => createVaultExec(new WebAssembly.Instance(wasmModule, {}));
export const isValidLabKind = (demoKind, allowSecrets = false) =>
  Boolean(LAB_FN_MAP[demoKind] || demoKind === 'import_user' || demoKind === 'backup_export' || (allowSecrets && demoKind === 'backup_restore_file'));

export function runV2LabInstance(inst, demoKind, seedHex, extra = {}, allowSecrets = false) {
  const fnName = LAB_FN_MAP[demoKind] || '';
  if (!isValidLabKind(demoKind, allowSecrets)) return { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(demoKind)}` };
  const ex = inst.exports, B = BigInt, outCap = MAX_CALL_CAP, hs = [];
  let op2 = 0, outSlice = null;
  const allocS = (s) => { const h = allocStr(ex, s, 'lab wasm'); hs.push(h); return h; };
  try {
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    if (typeof ex.alien_wasm_alloc !== 'function' || typeof ex.alien_wasm_free !== 'function' || !ex.memory) return { ok: false, error: 'ERR_CORRUPT: lab wasm missing allocator/memory exports' };
    op2 = Number(ex.alien_wasm_alloc(outCap));
    if (op2 <= 0) return { ok: false, error: 'ERR_NOMEM: lab wasm out alloc failed' };
    let n2 = -1;
    if (demoKind === 'import_user' && typeof ex.vlt_v2_wasm_import_user === 'function') {
      const af = allocS(extra.importFormat || 'csv'), at = allocS(extra.importText || '');
      n2 = Number(ex.vlt_v2_wasm_import_user(af.p, B(af.len), at.p, B(at.len), B(allowSecrets ? 1 : 0), op2, B(outCap)));
    } else if (demoKind === 'backup_export' && typeof ex.vlt_v2_wasm_backup_export_restore === 'function') {
      const sealMode = extra.sealMode === 'rk1' ? 1 : 0;
      if (sealMode === 0 && (!extra.backupPass || String(extra.backupPass).length < 8)) return { ok: false, error: 'ERR_ARG: backup passphrase must be >= 8 chars' };
      const ap = allocS(sealMode === 1 ? '' : String(extra.backupPass || '')), as = allocS(seedHex), ac = allocS(extra.importText || '');
      n2 = Number(ex.vlt_v2_wasm_backup_export_restore(B(sealMode), ap.p, B(ap.len), as.p, B(as.len), ac.p, B(ac.len), op2, B(outCap)));
    } else if (allowSecrets && demoKind === 'backup_restore_file' && typeof ex.vlt_v2_wasm_backup_restore_file === 'function') {
      if (!extra.backupKey || String(extra.backupKey).length < 1) return { ok: false, error: 'ERR_ARG: passphrase or AOSVLT-RK1 key required to restore .aosvltbk1' };
      const ah = allocS(extra.backupHex || ''), ak = allocS(extra.backupKey);
      n2 = Number(ex.vlt_v2_wasm_backup_restore_file(ah.p, B(ah.len), ak.p, B(ak.len), op2, B(outCap)));
    } else if (fnName && typeof ex[fnName] === 'function') {
      const as = allocS(seedHex); n2 = Number(ex[fnName](as.p, B(as.len), op2, B(outCap)));
    } else return { ok: false, error: `ERR_CORRUPT: lab wasm missing export ${fnName || demoKind}` };
    if (!Number.isSafeInteger(n2) || n2 < 0 || n2 > outCap) return { ok: false, error: `ERR_STATE: lab wasm rc=${n2}` };
    outSlice = new Uint8Array(ex.memory.buffer, op2, n2).slice();
    return JSON.parse(TD.decode(outSlice));
  } catch (err) { return { ok: false, error: String(err?.message || err) }; }
  finally {
    if (outSlice) outSlice.fill(0);
    for (const h of hs) zeroFree(ex, h.p, h.allocLen);
    if (op2 > 0) zeroFree(ex, op2, outCap);
    wipeExportsFull(ex);
  }
}

export function runInProcV2Lab(wasmModule, demoKind, seedHex, extra = {}, allowSecrets = false) {
  try { return runV2LabInstance(new WebAssembly.Instance(wasmModule, {}), demoKind, seedHex, extra, allowSecrets); }
  catch (err) { return { ok: false, error: String(err?.message || err) }; }
}

export function importParsedRowsIntoVault(exec, parsed, isAborted = null) {
  if (!parsed?.ok) return parsed || { ok: false, error: 'ERR_FORMAT: import failed' };
  const execFn = typeof exec.runInternal === 'function' ? exec.runInternal : exec.run, rows = Array.isArray(parsed.entries) ? parsed.entries : [];
  let added = 0, skipped = 0, lastCommit = null;
  try {
    for (const row of rows) {
      if (isAborted?.()) return { ok: false, error: 'ERR_REVOKED: locked during import commit' };
      const secHex = typeof row?.secret_hex === 'string' ? row.secret_hex : '';
      if (!row?.portable || !secHex || !row.target) { skipped++; continue; }
      const ir = execFn({
        op: 'IMPORT_ENTRY', catId: row.cat || 3, credKind: row.kind || 8,
        totpAlg: row.totp_alg || 0, totpPer: row.totp_period || 0, totpDig: row.totp_digits || 0,
        label: row.label || 'Imported', username: row.username || '', url: String(row.target || '') + String(row.path || ''),
        secretHex: secHex, seedHex: randomHex(32),
      });
      row.secret_hex = '';
      if (ir?.ok) { added++; lastCommit = ir; }
      else if (typeof ir?.error === 'string' && ir.error.startsWith('ERR_TRAP:')) return { ok: false, error: ir.error, importedCount: added };
      else skipped++;
    }
  } finally { for (const row of rows) if (row) { row.secret = ''; row.secret_hex = ''; } }
  if (isAborted?.()) return { ok: false, error: 'ERR_REVOKED: locked during import commit' };
  return lastCommit ? {
    ok: true, importedCount: added, skippedCount: skipped, totalParsed: rows.length,
    vault_hex: lastCommit.vault_hex, anchor_sha256: lastCommit.anchor_sha256, vault_gen: lastCommit.vault_gen, audit_head: lastCommit.audit_head, entries: lastCommit.entries,
  } : { ok: false, error: 'ERR_ARG: no eligible portable entries imported' };
}

export function runInProcLiveImport(inProc, v2Mod, format, textOrHex, backupKey) {
  const kind = format === 'aosvltbk1' ? 'backup_restore_file' : 'import_user';
  return importParsedRowsIntoVault(inProc, runInProcV2Lab(v2Mod, kind, randomHex(32), { importFormat: format, importText: textOrHex, backupHex: textOrHex, backupKey }, true));
}

export function runInProcLiveExport(inProc, v2Mod, sealMode, backupPass) {
  const expCsv = inProc.run({ op: 'EXPORT_PORTABLE_CSV' });
  if (!expCsv?.ok || !expCsv.count || !expCsv.csv) return { ok: false, error: expCsv?.error || 'ERR_NOENT: no portable entries to export' };
  const r = runInProcV2Lab(v2Mod, 'backup_export', randomHex(32), { sealMode, backupPass, importText: expCsv.csv }, true);
  expCsv.csv = '';
  if (r?.ok) r.excluded_count = Number(expCsv.excluded_count || 0);
  return r;
}

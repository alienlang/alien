// examples/alien_os/desktop/web/desktop_vault_runtime.mjs -- Worker-safe constants, CSPRNG & Wasm executors (zero ES dependencies).
export const TE = new TextEncoder(), TD = new TextDecoder(), DEMO_PASS = 'AlienKey-Demo-2026!', ARM_DELAY_MS = 400;
export const HEX64_RE = /^[0-9a-f]{64}$/, HEX_EVEN_RE = /^(?:[0-9a-fA-F]{2})+$/, STORAGE_KEY_SLOT0 = 'alienkey.vault.slot0.v2', STORAGE_KEY_SLOT1 = 'alienkey.vault.slot1.v2', STORAGE_KEY_ANCHOR = 'alienkey.vault.anchor.v2';
const MAX_CAP = 1048576, NON_FATAL = ['ERR_ARG:', 'ERR_SIZE:', 'ERR_LIMIT:', 'ERR_FORMAT:', 'ERR_RNG:'], LAB_KINDS = new Set('rk1,hw_uv1,sync_relay,webauthn_ssh,pq_hybrid,import_user,backup_export'.split(','));
export const VAULTD_REQUIRED_EXPORTS = Object.freeze('alien_wasm_alloc,alien_wasm_free,vlt_wasm_init_demo,vlt_wasm_unlock_list,vlt_wasm_begin_consent,vlt_wasm_issue_reveal_receipt,vlt_wasm_reveal_or_totp,vlt_wasm_mint_lease,vlt_wasm_revoke_lease,vlt_wasm_blind_exec,vlt_wasm_wipe_ack,vlt_wasm_add_entry,vlt_wasm_edit_entry,vlt_wasm_import_entry,vlt_wasm_export_portable_csv,vlt_wasm_delete_entry,vlt_wasm_gen_password,vlt_wasm_health_audit,vlt_wasm_rotate_pass'.split(','));
export const monoNowMs = () => (typeof globalThis.performance?.now === 'function' ? globalThis.performance.now() : Date.now());
const toHex = (u8) => { let s = ''; for (let i = 0; i < u8.length; i++) s += u8[i].toString(16).padStart(2, '0'); return s; };
export function randomHex(n = 32) { if (typeof globalThis.crypto?.getRandomValues !== 'function') throw new Error('ERR_RNG: Web Crypto CSPRNG unavailable (fail closed)'); const b = new Uint8Array(n);
  try { globalThis.crypto.getRandomValues(b); return toHex(b); } finally { b.fill(0); } }
export const sha256HexVault = async (u8) => (globalThis.crypto?.subtle ? toHex(new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', u8))) : '');
export function hexToBytes(hex, maxB = 2097152) { if (typeof hex !== 'string' || !hex.length || (hex.length & 1) || hex.length > maxB * 2 || !HEX_EVEN_RE.test(hex)) return null; const o = new Uint8Array(hex.length >> 1);
  for (let i = 0; i < o.length; i++) o[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16); return o; }
export const wipeExportsFull = (e) => { if (!e) return; try { e.vlt_wasm_wipe_ack?.(); } catch (_) {} try { e.alien_wasm_reset?.(); } catch (_) {} try { if (e.memory?.buffer) new Uint8Array(e.memory.buffer).fill(0); } catch (_) {} };
const safeInt = (v, d = 0) => { if (v == null) return d; if (!Number.isSafeInteger(v) || v < 0) throw new Error('ERR_ARG: invalid non-negative integer argument'); return v; };
const zFree = (e, p, n) => { try { if (n > 0 && p > 0 && e.memory) new Uint8Array(e.memory.buffer, p, n).fill(0); } catch (_) {} try { if (p > 0) e.alien_wasm_free?.(p); } catch (_) {} };
function allocBytes(e, u8, lbl = 'vaultd') { if (!(u8 instanceof Uint8Array)) throw new Error('ERR_ARG: expected Uint8Array'); if (u8.length > MAX_CAP) throw new Error('ERR_SIZE: binary input exceeds 1 MiB cap');
  const allocLen = u8.length || 1, p = Number(e.alien_wasm_alloc(allocLen)); if (p <= 0) throw new Error(`ERR_NOMEM: ${lbl} alloc failed`); if (u8.length > 0) new Uint8Array(e.memory.buffer, p, u8.length).set(u8);
  return { p, len: u8.length, allocLen }; }
function allocStr(e, s, lbl = 'vaultd') { const str = String(s || ''); if (str.length > MAX_CAP) throw new Error('ERR_SIZE: input exceeds 1 MiB cap'); const b = TE.encode(str); try { return allocBytes(e, b, lbl); } finally { b.fill(0); } }

export function createVaultExec(inst, opts = {}) {
  const e = inst.exports, B = BigInt, forceLocal = Boolean(opts.forceLocalSeed), allowClk = opts.allowTestClock !== false, allowPt = opts.allowDirectPlaintextOps !== false;
  e.alien_lib_init?.(); const baseEp = Math.floor(Date.now()), baseMo = monoNowMs(); let lastNow = 0, dead = false;
  const nextNow = (adv = 0) => { const c = Math.max(baseEp + Math.max(0, Math.floor(monoNowMs() - baseMo)), lastNow + (Number.isFinite(adv) && adv > 0 ? Math.floor(adv) : 0)); return B((lastNow = c > lastNow ? c : lastNow + 1)); };
  const cj = (fn, cap = MAX_CAP) => {
    const c = Math.min(Math.max(cap, 4096), MAX_CAP), p = Number(e.alien_wasm_alloc(c)); if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed'); let sl = null;
    try { const r = Number(fn(p, B(c))); if (Number.isSafeInteger(r) && r < 0) throw new Error(`ERR_LIMIT: vaultd output buffer cap (${c} B) exceeded (need ${-r - 1} B)`);
      if (!Number.isSafeInteger(r) || r > c) throw new Error(`ERR_STATE: vaultd wasm rc=${r}`); sl = new Uint8Array(e.memory.buffer, p, r).slice(); return JSON.parse(TD.decode(sl)); } finally { sl?.fill(0); zFree(e, p, c); }
  };
  const cs = (fn, ss = [], pre = [], post = [], cap = MAX_CAP) => { const hs = [];
    try { for (const s of ss) hs.push(allocStr(e, s)); return cj((p, c) => fn(...pre, ...hs.flatMap((h) => [h.p, B(h.len)]), ...post, p, c), cap); } finally { for (const h of hs) zFree(e, h.p, h.allocLen); } };
  const gs = (m) => (forceLocal ? randomHex(32) : (m.seedHex || randomHex(32))), dispose = () => { dead = true; wipeExportsFull(e); }, bi = (v, d = 0) => B(safeInt(v, d));
  const OPS = Object.assign(Object.create(null), {
    INIT_DEMO: (m, pr) => cs(e.vlt_wasm_init_demo, [m.pass, gs(m)], [], [pr]), UNLOCK_LIST: (m, pr) => cs(e.vlt_wasm_unlock_list, [m.vaultHex, m.expectedAnchorSha256 || '', m.pass, gs(m)], [], [pr]),
    BEGIN_CONSENT: (m, _, nw) => cs(e.vlt_wasm_begin_consent, [], [bi(m.entryId), bi(m.actMask), B(safeInt(m.agentDom) & 65535) | (B(safeInt(m.authMode) & 255) << 16n) | (B(safeInt(m.maxTier) & 255) << 24n)], [nw], 4096),
    ISSUE_REVEAL_RECEIPT: (m, _, nw) => cs(e.vlt_wasm_issue_reveal_receipt, [m.consentToken || ''], [bi(m.entryId), bi(m.consentId)], [nw], 4096), REVEAL_OR_TOTP: (m, _, nw) => cs(e.vlt_wasm_reveal_or_totp, [],
      [bi(m.callerDom), bi(m.entryId), bi(m.receiptId)], [nw], 16384),
    MINT_LEASE: (m, _, nw) => cs(e.vlt_wasm_mint_lease, [m.consentToken || ''], [bi(m.agentDom), bi(m.entryId), bi(m.authMode), bi(m.scopeTier, 1), bi(m.consentId)], [nw], 4096), REVOKE_LEASE: (m) => cs(e.vlt_wasm_revoke_lease, [],
      [bi(m.leaseId)], [], 4096),
    BLIND_EXEC: (m, _, nw) => cs(e.vlt_wasm_blind_exec, [m.chalHex || '', gs(m)], [bi(m.leaseId), bi(m.agentDom), bi(m.entryId), bi(m.authMode), B(m.topFrame === 1 ? 1 : 0)], [nw]),
    ADD_ENTRY: (m, _, nw) => cs(e.vlt_wasm_add_entry, [m.label || '', m.username || '', m.url || '', m.secret || '', gs(m)], [bi(m.catId, 3)], [nw]), EDIT_ENTRY: (m, _, nw) => cs(e.vlt_wasm_edit_entry,
      [m.label || '', m.username || '', m.url || '', m.secret || '', gs(m)], [bi(m.entryId)], [nw]),
    DELETE_ENTRY: (m, _, nw) => cs(e.vlt_wasm_delete_entry, [gs(m)], [bi(m.entryId)], [nw]), GEN_PASSWORD: (m) => cs(e.vlt_wasm_gen_password, [gs(m)], [bi(m.length, 24)], [], 4096), HEALTH_AUDIT: () => cs(e.vlt_wasm_health_audit, [],
      [], [], 4096),
    ROTATE_PASS: (m, pr) => cs(e.vlt_wasm_rotate_pass, [m.oldPass || '', m.newPass || '', gs(m)], [], [pr]),
    IMPORT_ENTRY: (m, _, nw, intr) => {
      if (!intr && !allowPt) return { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(m.op)}` };
      const pk = B(safeInt(m.catId, 3) & 255) | (B(safeInt(m.credKind, 8) & 255) << 8n) | (B(safeInt(m.totpAlg) & 255) << 16n) | (B(safeInt(m.totpPer) & 255) << 24n) | (B(safeInt(m.totpDig) & 255) << 32n);
      const sec = m.secretBytes instanceof Uint8Array ? m.secretBytes : hexToBytes(m.secretHex || ''); if (!sec) throw new Error('ERR_FORMAT: invalid hex');
      const hs = []; let hb = null;
      try { hb = allocBytes(e, sec); for (const s of [m.label || '', m.username || '', m.url || '', gs(m)]) hs.push(allocStr(e, s));
        return cj((p, c) => e.vlt_wasm_import_entry(pk, hs[0].p, B(hs[0].len), hs[1].p, B(hs[1].len), hs[2].p, B(hs[2].len), hb.p, B(hb.len), hs[3].p, B(hs[3].len), nw, p, c)); } finally { for (const h of hs) zFree(e, h.p, h.allocLen);
        if (hb) zFree(e, hb.p, hb.allocLen); sec.fill(0); }
    },
    EXPORT_PORTABLE_CSV: (m, _1, _2, intr) => (!intr && !allowPt) ? { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(m.op)}` } : cs(e.vlt_wasm_export_portable_csv),
  });
  const runCore = (m, intr) => {
    if (m.op === 'WIPE_AND_ACK') { let ack = true; try { if (typeof e.vlt_wasm_wipe_ack === 'function') ack = Number(e.vlt_wasm_wipe_ack()) === 1; } catch (_) { ack = false; } dispose();
      return { ok: true, op: 'WIPE_AND_ACK', acked: ack }; }
    if (dead) return { ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' }; const fn = OPS[m.op]; if (!fn) return { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(m.op)}` };
    try { return fn(m, B(m.prodKdf ? 1 : 0), nextNow(allowClk && !intr ? (m._testAdvanceMs || 0) : 0), intr); } catch (err) { const em = String(err?.message || err);
      if (NON_FATAL.some((p) => em.startsWith(p))) return { ok: false, error: em }; dispose(); return { ok: false, error: `ERR_TRAP: ${em}` }; }
  };
  return { run: (m) => runCore(m, false), runInternal: (m) => runCore(m, true), terminate: dispose, isDead: () => dead };
}

export const createInProcVaultExec = (m) => createVaultExec(new WebAssembly.Instance(m, {})), isValidLabKind = (k, allowSec = false) => Boolean(LAB_KINDS.has(k) || (allowSec && k === 'backup_restore_file'));
export function runV2LabInstance(inst, kind, seedHex, extra = {}, allowSec = false) {
  if (!isValidLabKind(kind, allowSec)) return { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(kind)}` };
  const ex = inst.exports, B = BigInt, hs = [], aS = (s) => { const h = allocStr(ex, s, 'lab wasm'); hs.push(h); return h; }; let op = 0, outSl = null;
  try {
    ex.alien_lib_init?.(); if (typeof ex.alien_wasm_alloc !== 'function' || typeof ex.alien_wasm_free !== 'function' || !ex.memory) return { ok: false, error: 'ERR_CORRUPT: lab wasm missing allocator/memory exports' };
    op = Number(ex.alien_wasm_alloc(MAX_CAP)); if (op <= 0) return { ok: false, error: 'ERR_NOMEM: lab wasm out alloc failed' }; let n = -1;
    if (kind === 'pq_hybrid') { if (typeof ex.vlt_pq_wasm_hybrid_demo !== 'function') return { ok: false, error: 'ERR_CORRUPT: lab wasm missing export vlt_pq_wasm_hybrid_demo' }; const as = aS(seedHex);
      n = Number(ex.vlt_pq_wasm_hybrid_demo(as.p, B(as.len), op, B(MAX_CAP))); }
    else if (typeof ex.vlt_v2_wasm_run === 'function') {
      const sm = extra.sealMode === 'rk1' ? 1 : 0; if (kind === 'backup_export' && sm === 0 && (!extra.backupPass || String(extra.backupPass).length < 8)) return { ok: false, error: 'ERR_ARG: backup passphrase must be >= 8 chars' };
      if (kind === 'backup_restore_file' && (!extra.backupKey || !String(extra.backupKey).length)) return { ok: false, error: 'ERR_ARG: passphrase or AOSVLT-RK1 key required to restore .aosvltbk1' };
      const [s1, s2, s3, fl] = kind === 'import_user' ? [extra.importFormat || 'csv', extra.importText || '', '', allowSec ? 1 : 0] : kind === 'backup_export' ? [sm === 1 ? '' : String(extra.backupPass || ''), seedHex,
        extra.importText || '', sm] : kind === 'backup_restore_file' ? [extra.backupHex || '', extra.backupKey, '', allowSec ? 1 : 0] : [seedHex, '', '', 0];
      const [ak, a1, a2, a3] = [kind, s1, s2, s3].map(aS); n = Number(ex.vlt_v2_wasm_run(ak.p, B(ak.len), a1.p, B(a1.len), a2.p, B(a2.len), a3.p, B(a3.len), B(fl), op, B(MAX_CAP)));
    } else return { ok: false, error: 'ERR_CORRUPT: lab wasm missing export vlt_v2_wasm_run' };
    if (!Number.isSafeInteger(n) || n < 0 || n > MAX_CAP) return { ok: false, error: `ERR_STATE: lab wasm rc=${n}` };
    outSl = new Uint8Array(ex.memory.buffer, op, n).slice(); return JSON.parse(TD.decode(outSl));
  } catch (e) { return { ok: false, error: String(e?.message || e) }; } finally { outSl?.fill(0); for (const h of hs) zFree(ex, h.p, h.allocLen); if (op > 0) zFree(ex, op, MAX_CAP); wipeExportsFull(ex); }
}
export const runInProcV2Lab = (mod, kind, seedHex, extra = {},
  allowSec = false) => { try { return runV2LabInstance(new WebAssembly.Instance(mod, {}), kind, seedHex, extra, allowSec); } catch (e) { return { ok: false, error: String(e?.message || e) }; } };
export function importParsedRowsIntoVault(exec, parsed, isAborted = null) {
  if (!parsed?.ok) return parsed || { ok: false, error: 'ERR_FORMAT: import failed' };
  const run = typeof exec.runInternal === 'function' ? exec.runInternal : exec.run, rows = Array.isArray(parsed.entries) ? parsed.entries : []; let added = 0, skipped = 0, last = null;
  try {
    for (const r of rows) {
      if (isAborted?.()) return { ok: false, error: 'ERR_REVOKED: locked during import commit' };
      const sh = typeof r?.secret_hex === 'string' ? r.secret_hex : ''; if (!r?.portable || !sh || !r.target) { skipped++; continue; }
      const ir = run({ op: 'IMPORT_ENTRY', catId: r.cat || 3, credKind: r.kind || 8, totpAlg: r.totp_alg || 0, totpPer: r.totp_period || 0, totpDig: r.totp_digits || 0, label: r.label || 'Imported', username: r.username || '',
        url: String(r.target || '') + String(r.path || ''), secretHex: sh, seedHex: randomHex(32) });
      r.secret_hex = ''; if (ir?.ok) { added++; last = ir; } else if (typeof ir?.error === 'string' && ir.error.startsWith('ERR_TRAP:')) return { ok: false, error: ir.error, importedCount: added }; else skipped++;
    }
  } finally { for (const r of rows) if (r) { r.secret = ''; r.secret_hex = ''; } }
  return isAborted?.() ? { ok: false, error: 'ERR_REVOKED: locked during import commit' } : (last ? { ok: true, importedCount: added, skippedCount: skipped, totalParsed: rows.length, vault_hex: last.vault_hex,
    anchor_sha256: last.anchor_sha256, vault_gen: last.vault_gen, audit_head: last.audit_head, entries: last.entries } : { ok: false, error: 'ERR_ARG: no eligible portable entries imported' });
}
export const runInProcLiveImport = (inProc, v2Mod, fmt, txt, key) => importParsedRowsIntoVault(inProc, runInProcV2Lab(v2Mod, fmt === 'aosvltbk1' ? 'backup_restore_file' : 'import_user', randomHex(32),
  { importFormat: fmt, importText: txt, backupHex: txt, backupKey: key }, true));
export function runInProcLiveExport(inProc, v2Mod, sealMode, backupPass) { const exp = inProc.run({ op: 'EXPORT_PORTABLE_CSV' });
  if (!exp?.ok || !exp.count || !exp.csv) return { ok: false, error: exp?.error || 'ERR_NOENT: no portable entries to export' };
  const r = runInProcV2Lab(v2Mod, 'backup_export', randomHex(32), { sealMode, backupPass, importText: exp.csv }, true); exp.csv = ''; if (r?.ok) r.excluded_count = Number(exp.excluded_count || 0); return r; }

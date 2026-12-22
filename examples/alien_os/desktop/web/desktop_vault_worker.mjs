// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Isolated vault_broker Web Worker.
import { HEX64_RE, VAULTD_REQUIRED_EXPORTS, createVaultExec, importParsedRowsIntoVault, isValidLabKind, randomHex, runV2LabInstance, sha256HexVault } from './desktop_vault_runtime.mjs';

let exec = null, port = null, meta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0, v2Cid: '', pqCid: '' };
const DIRECT_OPS = new Set('INIT_DEMO,UNLOCK_LIST,BEGIN_CONSENT,ISSUE_REVEAL_RECEIPT,REVEAL_OR_TOTP,MINT_LEASE,REVOKE_LEASE,BLIND_EXEC,ADD_ENTRY,EDIT_ENTRY,DELETE_ENTRY,GEN_PASSWORD,HEALTH_AUDIT,ROTATE_PASS'.split(','));
const isStale = (le) => !exec || exec.isDead() || Number(le) !== meta.lockEpoch;

async function runLab(bytes, kind, seedHex, msg, allowSec = false) {
  if (!(bytes instanceof Uint8Array)) return { ok: false, error: 'ERR_ARG: missing lab wasm bytes' };
  const want = String((kind === 'pq_hybrid' ? meta.pqCid : meta.v2Cid) || ''); if (!HEX64_RE.test(want)) return { ok: false, error: 'ERR_POLICY: worker missing pinned lab wasm SHA-256 digest' };
  if ((await sha256HexVault(bytes)) !== want) return { ok: false, error: 'ERR_CORRUPT: lab wasm SHA-256 mismatch inside vault_broker worker' };
  if (!isValidLabKind(kind, allowSec)) return { ok: false, error: `ERR_NOSYS: unknown lab op ${String(kind)}` };
  try {
    const mod = await WebAssembly.compile(bytes); if (!exec || exec.isDead()) return { ok: false, error: 'ERR_REVOKED: worker locked during compile' };
    if (WebAssembly.Module.imports(mod).length !== 0) return { ok: false, error: 'ERR_POLICY: lab wasm must have 0 imports' };
    const inst = await WebAssembly.instantiate(mod, {}); return (!exec || exec.isDead()) ? { ok: false, error: 'ERR_REVOKED: worker locked during instantiate' } : runV2LabInstance(inst, kind, seedHex, msg, allowSec);
  } catch (e) { return { ok: false, error: String(e?.message || e) }; }
}
async function handleReq(m) {
  if (!m || typeof m !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch: le } = m, reply = (o) => port.postMessage({ ...o, reqId, op, lockEpoch: meta.lockEpoch });
  if (Number(bootId) !== meta.bootId || Number(workerInc) !== meta.workerInc) return port.postMessage({ ok: false, error: 'ERR_STALE: bootId/workerInc mismatch', reqId, op });
  if (op === 'WIPE_AND_ACK') { const r = exec ? exec.run({ op: 'WIPE_AND_ACK' }) : { acked: false }; meta.lockEpoch = Number(le || (meta.lockEpoch + 1)); return reply({ ok: true, acked: Boolean(r.acked) }); }
  if (!exec || exec.isDead()) return reply({ ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' });
  if (Number(authEpoch) !== meta.authEpoch || Number(le) !== meta.lockEpoch) return reply({ ok: false, error: 'ERR_STALE: exact authEpoch/lockEpoch mismatch; discarded' });
  if (op === 'RUN_V2_LAB' || op === 'RUN_PQ_LAB' || op === 'IMPORT_INTO_LIVE_VAULT' || op === 'EXPORT_LIVE_BACKUP') {
    let exp = null;
    try {
      const seed = randomHex(32);
      if (op === 'RUN_V2_LAB' || op === 'RUN_PQ_LAB') { const r = await runLab(op === 'RUN_PQ_LAB' ? m.pqWasmBytes : m.v2WasmBytes, m.demoKind, seed, m, false);
        return reply(isStale(le) ? { ok: false, error: 'ERR_REVOKED: locked during lab op' } : r); }
      if (op === 'IMPORT_INTO_LIVE_VAULT') { const p = await runLab(m.v2WasmBytes, m.importFormat === 'aosvltbk1' ? 'backup_restore_file' : 'import_user', seed, m, true);
        return reply(isStale(le) ? { ok: false, error: 'ERR_REVOKED: locked during import' } : importParsedRowsIntoVault(exec, p, () => isStale(le))); }
      if (!(m.v2WasmBytes instanceof Uint8Array) || !HEX64_RE.test(meta.v2Cid) || (await sha256HexVault(m.v2WasmBytes)) !== meta.v2Cid) return reply({ ok: false,
        error: 'ERR_CORRUPT: vaultd_v2.wasm digest verification failed before export' });
      exp = exec.runInternal({ op: 'EXPORT_PORTABLE_CSV' }); if (!exp?.ok || !exp.count || !exp.csv) return reply({ ok: false, error: exp?.error || 'ERR_NOENT: no portable entries in live vault to export' });
      const s = await runLab(m.v2WasmBytes, 'backup_export', seed, { sealMode: m.sealMode === 'rk1' ? 'rk1' : 'passphrase', backupPass: m.backupPass || '', importText: exp.csv }, true); exp.csv = '';
      if (isStale(le)) return reply({ ok: false, error: 'ERR_REVOKED: locked during live backup export' });
      return reply(!s?.ok ? { ok: false, error: String(s?.error || 'ERR_STATE: live backup export failed') } : { ok: true, seal_mode: String(s.seal_mode || ''), kdf: String(s.kdf || ''), verified: Boolean(s.verified),
        rk1_kit: String(s.rk1_kit || ''), backup_bytes: Number(s.backup_bytes || 0), backup_hex: String(s.backup_hex || ''), exported_count: Number(s.exported_count || 0), excluded_count: Number(exp.excluded_count || 0) });
    } catch (e) { if (exp) exp.csv = ''; return reply({ ok: false, error: String(e?.message || e) }); }
  }
  return reply(DIRECT_OPS.has(op) ? exec.run(m) : { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` });
}
self.onmessage = async ({ data: m }) => {
  if (port || !m || m.type !== 'INIT_VAULT_WORKER' || !(m.port instanceof MessagePort)) return;
  self.onmessage = null; port = m.port;
  meta = { bootId: Number(m.bootId || 1), workerInc: Number(m.workerInc || 1), authEpoch: Number(m.authEpoch || 1), lockEpoch: Number(m.lockEpoch || 1), v2Cid: typeof m.v2Cid === 'string' ? m.v2Cid : '',
    pqCid: typeof m.pqCid === 'string' ? m.pqCid : '' };
  try {
    const mod = m.wasmBytes instanceof Uint8Array ? await WebAssembly.compile(m.wasmBytes) : (m.wasmModule instanceof WebAssembly.Module ? m.wasmModule : null);
    if (!mod) return port.postMessage({ type: 'INIT_ERR', error: 'ERR_ARG: missing vaultd.wasm bytes' });
    const imps = WebAssembly.Module.imports(mod); if (imps.length !== 0) return port.postMessage({ type: 'INIT_ERR', error: `ERR_POLICY: vaultd.wasm has ${imps.length} imports (must be 0)` });
    const inst = await WebAssembly.instantiate(mod, {});
    for (const nm of VAULTD_REQUIRED_EXPORTS) if (typeof inst.exports[nm] !== 'function') return port.postMessage({ type: 'INIT_ERR', error: `ERR_CORRUPT: vaultd.wasm missing export ${nm}` });
    exec = createVaultExec(inst, { forceLocalSeed: true, allowTestClock: false, allowDirectPlaintextOps: false }); port.onmessage = ({ data }) => { handleReq(data); };
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (e) { port.postMessage({ type: 'INIT_ERR', error: String(e?.message || e) }); }
};

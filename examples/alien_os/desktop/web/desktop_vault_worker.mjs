// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Dedicated isolated Web Worker
// (`worker_kind = "vault_broker"`) delegating stateful `vaultd.wasm` & disposable `vaultd_v2`/`vaultd_pq`.

import { HEX64_RE, VAULTD_REQUIRED_EXPORTS, createVaultExec, importParsedRowsIntoVault, isValidLabKind, randomHex, runV2LabInstance, sha256HexVault } from './desktop_vault_runtime.mjs';

let exec = null, port = null, sessionMeta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0, v2Cid: '', pqCid: '' };
const WORKER_DIRECT_OPS = new Set([
  'INIT_DEMO', 'UNLOCK_LIST', 'BEGIN_CONSENT', 'ISSUE_REVEAL_RECEIPT', 'REVEAL_OR_TOTP', 'MINT_LEASE',
  'REVOKE_LEASE', 'BLIND_EXEC', 'ADD_ENTRY', 'EDIT_ENTRY', 'DELETE_ENTRY', 'GEN_PASSWORD', 'HEALTH_AUDIT', 'ROTATE_PASS',
]);
const isStale = (lockEpoch) => !exec || exec.isDead() || Number(lockEpoch) !== sessionMeta.lockEpoch;

async function runDisposableLab(wasmBytes, demoKind, seedHex, msg, allowSecrets = false) {
  if (!(wasmBytes instanceof Uint8Array)) return { ok: false, error: 'ERR_ARG: missing lab wasm bytes' };
  const wantCid = demoKind === 'pq_hybrid' ? String(sessionMeta.pqCid || '') : String(sessionMeta.v2Cid || '');
  if (!HEX64_RE.test(wantCid)) return { ok: false, error: 'ERR_POLICY: worker missing pinned lab wasm SHA-256 digest' };
  if ((await sha256HexVault(wasmBytes)) !== wantCid) return { ok: false, error: 'ERR_CORRUPT: lab wasm SHA-256 mismatch inside vault_broker worker' };
  if (!isValidLabKind(demoKind, allowSecrets)) return { ok: false, error: `ERR_NOSYS: unknown lab op ${String(demoKind)}` };
  try {
    const mod = await WebAssembly.compile(wasmBytes);
    if (!exec || exec.isDead()) return { ok: false, error: 'ERR_REVOKED: worker locked during compile' };
    if (WebAssembly.Module.imports(mod).length !== 0) return { ok: false, error: 'ERR_POLICY: lab wasm must have 0 imports' };
    const inst = await WebAssembly.instantiate(mod, {});
    if (!exec || exec.isDead()) return { ok: false, error: 'ERR_REVOKED: worker locked during instantiate' };
    return runV2LabInstance(inst, demoKind, seedHex, msg, allowSecrets);
  } catch (err) { return { ok: false, error: String(err?.message || err) }; }
}

async function handleReq(msg) {
  if (!msg || typeof msg !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch } = msg;
  const reply = (obj) => port.postMessage({ ...obj, reqId, op, lockEpoch: sessionMeta.lockEpoch });
  if (Number(bootId) !== sessionMeta.bootId || Number(workerInc) !== sessionMeta.workerInc) return port.postMessage({ ok: false, error: 'ERR_STALE: bootId/workerInc mismatch', reqId, op });
  if (op === 'WIPE_AND_ACK') {
    const res = exec ? exec.run({ op: 'WIPE_AND_ACK' }) : { acked: false };
    sessionMeta.lockEpoch = Number(lockEpoch || (sessionMeta.lockEpoch + 1));
    return port.postMessage({ ok: true, acked: Boolean(res.acked), reqId, op: 'WIPE_AND_ACK', lockEpoch: sessionMeta.lockEpoch });
  }
  if (!exec || exec.isDead()) return reply({ ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' });
  if (Number(authEpoch) !== sessionMeta.authEpoch || Number(lockEpoch) !== sessionMeta.lockEpoch) return reply({ ok: false, error: 'ERR_STALE: exact authEpoch/lockEpoch mismatch; discarded' });
  if (op === 'RUN_V2_LAB' || op === 'RUN_PQ_LAB') {
    let seedHex; try { seedHex = randomHex(32); } catch (err) { return reply({ ok: false, error: String(err?.message || err) }); }
    const resObj = await runDisposableLab(op === 'RUN_PQ_LAB' ? msg.pqWasmBytes : msg.v2WasmBytes, msg.demoKind, seedHex, msg, false);
    return reply(isStale(lockEpoch) ? { ok: false, error: 'ERR_REVOKED: locked during lab op' } : resObj);
  }
  if (op === 'IMPORT_INTO_LIVE_VAULT') {
    try {
      const parsed = await runDisposableLab(msg.v2WasmBytes, msg.importFormat === 'aosvltbk1' ? 'backup_restore_file' : 'import_user', randomHex(32), msg, true);
      return reply(isStale(lockEpoch) ? { ok: false, error: 'ERR_REVOKED: locked during import' } : importParsedRowsIntoVault(exec, parsed, () => isStale(lockEpoch)));
    } catch (err) { return reply({ ok: false, error: String(err?.message || err) }); }
  }
  if (op === 'EXPORT_LIVE_BACKUP') {
    let expCsv = null;
    try {
      const seedHex = randomHex(32), wantCid = String(sessionMeta.v2Cid || '');
      if (!(msg.v2WasmBytes instanceof Uint8Array) || !HEX64_RE.test(wantCid) || (await sha256HexVault(msg.v2WasmBytes)) !== wantCid) return reply({ ok: false, error: 'ERR_CORRUPT: vaultd_v2.wasm digest verification failed before export' });
      expCsv = exec.runInternal({ op: 'EXPORT_PORTABLE_CSV' });
      if (!expCsv?.ok || !expCsv.count || !expCsv.csv) return reply({ ok: false, error: expCsv?.error || 'ERR_NOENT: no portable entries in live vault to export' });
      const sealed = await runDisposableLab(msg.v2WasmBytes, 'backup_export', seedHex, { sealMode: msg.sealMode === 'rk1' ? 'rk1' : 'passphrase', backupPass: msg.backupPass || '', importText: expCsv.csv }, true);
      expCsv.csv = '';
      if (isStale(lockEpoch)) return reply({ ok: false, error: 'ERR_REVOKED: locked during live backup export' });
      if (!sealed?.ok) return reply({ ok: false, error: String(sealed?.error || 'ERR_STATE: live backup export failed') });
      return reply({ ok: true, seal_mode: String(sealed.seal_mode || ''), kdf: String(sealed.kdf || ''), verified: Boolean(sealed.verified), rk1_kit: String(sealed.rk1_kit || ''), backup_bytes: Number(sealed.backup_bytes || 0), backup_hex: String(sealed.backup_hex || ''), exported_count: Number(sealed.exported_count || 0), excluded_count: Number(expCsv.excluded_count || 0) });
    } catch (err) { if (expCsv) expCsv.csv = ''; return reply({ ok: false, error: String(err?.message || err) }); }
  }
  return WORKER_DIRECT_OPS.has(op) ? reply(exec.run(msg)) : reply({ ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` });
}

self.onmessage = async (ev) => {
  const m = ev.data; if (port || !m || m.type !== 'INIT_VAULT_WORKER' || !(m.port instanceof MessagePort)) return;
  self.onmessage = null; port = m.port;
  sessionMeta = { bootId: Number(m.bootId || 1), workerInc: Number(m.workerInc || 1), authEpoch: Number(m.authEpoch || 1), lockEpoch: Number(m.lockEpoch || 1), v2Cid: typeof m.v2Cid === 'string' ? m.v2Cid : '', pqCid: typeof m.pqCid === 'string' ? m.pqCid : '' };
  try {
    const mod = m.wasmBytes instanceof Uint8Array ? await WebAssembly.compile(m.wasmBytes) : (m.wasmModule instanceof WebAssembly.Module ? m.wasmModule : null);
    if (!mod) return port.postMessage({ type: 'INIT_ERR', error: 'ERR_ARG: missing vaultd.wasm bytes' });
    const imps = WebAssembly.Module.imports(mod); if (imps.length !== 0) return port.postMessage({ type: 'INIT_ERR', error: `ERR_POLICY: vaultd.wasm has ${imps.length} imports (must be 0)` });
    const inst = await WebAssembly.instantiate(mod, {});
    for (const nm of VAULTD_REQUIRED_EXPORTS) if (typeof inst.exports[nm] !== 'function') return port.postMessage({ type: 'INIT_ERR', error: `ERR_CORRUPT: vaultd.wasm missing export ${nm}` });
    exec = createVaultExec(inst, { forceLocalSeed: true, allowTestClock: false, allowDirectPlaintextOps: false });
    port.onmessage = (pev) => { handleReq(pev.data); };
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (err) { port.postMessage({ type: 'INIT_ERR', error: String(err?.message || err) }); }
};

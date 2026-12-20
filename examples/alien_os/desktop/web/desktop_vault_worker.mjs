// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Dedicated isolated Web Worker
// (`worker_kind = "vault_broker"`) delegating stateful `vaultd.wasm` & disposable `vaultd_v2`/`vaultd_pq`
// execution to desktop_vault_runtime.mjs with SHA-256 manifest pinning and Worker-controlled reply envelopes.

import {
  HEX64_RE, VAULTD_REQUIRED_EXPORTS, createVaultExec, importParsedRowsIntoVault,
  isValidLabKind, randomHex, runV2LabInstance,
} from './desktop_vault_runtime.mjs';

let exec = null;
let sessionMeta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0, v2Cid: '', pqCid: '' };
let port = null;
const WORKER_DIRECT_OPS = new Set([
  'INIT_DEMO', 'UNLOCK_LIST', 'BEGIN_CONSENT', 'ISSUE_REVEAL_RECEIPT', 'REVEAL_OR_TOTP',
  'MINT_LEASE', 'REVOKE_LEASE', 'BLIND_EXEC', 'ADD_ENTRY', 'EDIT_ENTRY', 'DELETE_ENTRY',
  'GEN_PASSWORD', 'HEALTH_AUDIT', 'ROTATE_PASS',
]);

async function sha256HexWorker(u8) {
  if (!globalThis.crypto?.subtle) return '';
  const dig = new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', u8));
  let out = '';
  for (let i = 0; i < dig.length; i++) out += dig[i].toString(16).padStart(2, '0');
  return out;
}

const isStale = (lockEpoch) => !exec || exec.isDead() || Number(lockEpoch) !== sessionMeta.lockEpoch;

// Verify pinned SHA-256 BEFORE compiling or feeding any vault data, then run a disposable 0-import instance.
async function runDisposableLab(wasmBytes, demoKind, seedHex, msg, allowSecrets = false) {
  if (!(wasmBytes instanceof Uint8Array)) return { ok: false, error: 'ERR_ARG: missing lab wasm bytes' };
  const wantCid = demoKind === 'pq_hybrid' ? String(sessionMeta.pqCid || '') : String(sessionMeta.v2Cid || '');
  if (!HEX64_RE.test(wantCid)) return { ok: false, error: 'ERR_POLICY: worker missing pinned lab wasm SHA-256 digest' };
  if ((await sha256HexWorker(wasmBytes)) !== wantCid) {
    return { ok: false, error: 'ERR_CORRUPT: lab wasm SHA-256 mismatch inside vault_broker worker' };
  }
  if (!isValidLabKind(demoKind, allowSecrets)) return { ok: false, error: `ERR_NOSYS: unknown lab op ${String(demoKind)}` };
  try {
    const mod = await WebAssembly.compile(wasmBytes);
    if (!exec || exec.isDead()) return { ok: false, error: 'ERR_REVOKED: worker locked during compile' };
    if (WebAssembly.Module.imports(mod).length !== 0) return { ok: false, error: 'ERR_POLICY: lab wasm must have 0 imports' };
    const inst = await WebAssembly.instantiate(mod, {});
    if (!exec || exec.isDead()) return { ok: false, error: 'ERR_REVOKED: worker locked during instantiate' };
    return runV2LabInstance(inst, demoKind, seedHex, msg, allowSecrets);
  } catch (err) {
    return { ok: false, error: String(err && err.message ? err.message : err) };
  }
}

async function handleReq(msg) {
  if (!msg || typeof msg !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch } = msg;
  const reply = (obj) => port.postMessage({ ...obj, reqId, op, lockEpoch: sessionMeta.lockEpoch });

  if (Number(bootId) !== sessionMeta.bootId || Number(workerInc) !== sessionMeta.workerInc) {
    port.postMessage({ ok: false, error: 'ERR_STALE: bootId/workerInc mismatch', reqId, op });
    return;
  }
  if (op === 'WIPE_AND_ACK') {
    const res = exec ? exec.run({ op: 'WIPE_AND_ACK' }) : { acked: false };
    sessionMeta.lockEpoch = Number(lockEpoch || (sessionMeta.lockEpoch + 1));
    port.postMessage({ ok: true, acked: Boolean(res.acked), reqId, op: 'WIPE_AND_ACK', lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  if (!exec || exec.isDead()) { reply({ ok: false, error: 'ERR_STATE: vaultd.wasm not initialized or wiped' }); return; }
  if (Number(authEpoch) !== sessionMeta.authEpoch || Number(lockEpoch) !== sessionMeta.lockEpoch) {
    reply({ ok: false, error: 'ERR_STALE: exact authEpoch/lockEpoch mismatch; discarded' });
    return;
  }

  if (op === 'RUN_V2_LAB' || op === 'RUN_PQ_LAB') {
    let seedHex;
    try { seedHex = randomHex(32); } catch (err) { reply({ ok: false, error: String(err?.message || err) }); return; }
    const resObj = await runDisposableLab(op === 'RUN_PQ_LAB' ? msg.pqWasmBytes : msg.v2WasmBytes, msg.demoKind, seedHex, msg, false);
    reply(isStale(lockEpoch) ? { ok: false, error: 'ERR_REVOKED: locked during lab op' } : resObj);
    return;
  }

  if (op === 'IMPORT_INTO_LIVE_VAULT') {
    try {
      const seedHex = randomHex(32);
      const kind = msg.importFormat === 'aosvltbk1' ? 'backup_restore_file' : 'import_user';
      const parsed = await runDisposableLab(msg.v2WasmBytes, kind, seedHex, msg, true);
      if (isStale(lockEpoch)) { reply({ ok: false, error: 'ERR_REVOKED: locked during import' }); return; }
      reply(importParsedRowsIntoVault(exec, parsed, () => isStale(lockEpoch)));
    } catch (err) {
      reply({ ok: false, error: String(err && err.message ? err.message : err) });
    }
    return;
  }

  if (op === 'EXPORT_LIVE_BACKUP') {
    let expCsv = null;
    try {
      const seedHex = randomHex(32);
      const wantCid = String(sessionMeta.v2Cid || '');
      if (!(msg.v2WasmBytes instanceof Uint8Array) || !HEX64_RE.test(wantCid) ||
          (await sha256HexWorker(msg.v2WasmBytes)) !== wantCid) {
        reply({ ok: false, error: 'ERR_CORRUPT: vaultd_v2.wasm digest verification failed before export' });
        return;
      }
      expCsv = exec.runInternal({ op: 'EXPORT_PORTABLE_CSV' });
      if (!expCsv?.ok || !expCsv.count || !expCsv.csv) {
        reply({ ok: false, error: expCsv?.error || 'ERR_NOENT: no portable entries in live vault to export' });
        return;
      }
      const sealed = await runDisposableLab(msg.v2WasmBytes, 'backup_export', seedHex, {
        sealMode: msg.sealMode === 'rk1' ? 'rk1' : 'passphrase',
        backupPass: msg.backupPass || '',
        importText: expCsv.csv,
      }, true);
      expCsv.csv = '';
      if (isStale(lockEpoch)) { reply({ ok: false, error: 'ERR_REVOKED: locked during live backup export' }); return; }
      if (!sealed?.ok) { reply({ ok: false, error: String(sealed?.error || 'ERR_STATE: live backup export failed') }); return; }
      reply({
        ok: true, seal_mode: String(sealed.seal_mode || ''), kdf: String(sealed.kdf || ''),
        verified: Boolean(sealed.verified), rk1_kit: String(sealed.rk1_kit || ''),
        backup_bytes: Number(sealed.backup_bytes || 0), backup_hex: String(sealed.backup_hex || ''),
        exported_count: Number(sealed.exported_count || 0), excluded_count: Number(expCsv.excluded_count || 0),
      });
    } catch (err) {
      if (expCsv) expCsv.csv = '';
      reply({ ok: false, error: String(err && err.message ? err.message : err) });
    }
    return;
  }

  if (!WORKER_DIRECT_OPS.has(op)) {
    reply({ ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` });
    return;
  }
  reply(exec.run(msg));
}

self.onmessage = async (ev) => {
  const m = ev.data;
  if (port || !m || m.type !== 'INIT_VAULT_WORKER' || !(m.port instanceof MessagePort)) return;
  self.onmessage = null;
  port = m.port;
  sessionMeta = {
    bootId: Number(m.bootId || 1), workerInc: Number(m.workerInc || 1),
    authEpoch: Number(m.authEpoch || 1), lockEpoch: Number(m.lockEpoch || 1),
    v2Cid: typeof m.v2Cid === 'string' ? m.v2Cid : '', pqCid: typeof m.pqCid === 'string' ? m.pqCid : '',
  };
  try {
    const mod = m.wasmBytes instanceof Uint8Array
      ? await WebAssembly.compile(m.wasmBytes)
      : (m.wasmModule instanceof WebAssembly.Module ? m.wasmModule : null);
    if (!mod) { port.postMessage({ type: 'INIT_ERR', error: 'ERR_ARG: missing vaultd.wasm bytes' }); return; }
    const imps = WebAssembly.Module.imports(mod);
    if (imps.length !== 0) { port.postMessage({ type: 'INIT_ERR', error: `ERR_POLICY: vaultd.wasm has ${imps.length} imports (must be 0)` }); return; }
    const inst = await WebAssembly.instantiate(mod, {});
    for (const nm of VAULTD_REQUIRED_EXPORTS) {
      if (typeof inst.exports[nm] !== 'function') {
        port.postMessage({ type: 'INIT_ERR', error: `ERR_CORRUPT: vaultd.wasm missing export ${nm}` });
        return;
      }
    }
    exec = createVaultExec(inst, { forceLocalSeed: true, allowTestClock: false, allowDirectPlaintextOps: false });
    port.onmessage = (pev) => { handleReq(pev.data); };
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (err) {
    port.postMessage({ type: 'INIT_ERR', error: String(err && err.message ? err.message : err) });
  }
};

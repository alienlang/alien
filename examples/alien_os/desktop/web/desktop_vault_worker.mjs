// examples/alien_os/desktop/web/desktop_vault_worker.mjs -- Dedicated isolated Web Worker
// (`worker_kind = "vault_broker"`) executing SHA-256-verified zero-import `vaultd.wasm`.
// Communicates strictly over a private MessageChannel bound to (boot_id, worker_inc, auth_epoch,
// lock_epoch, req_id) with fresh host-pushed crypto.getRandomValues entropy per request.
// Zero network access, zero eval/Function, immediate SecretSlot wipe on WIPE_AND_ACK.

const TE = new TextEncoder();
const TD = new TextDecoder();

let wasmInst = null;
let e = null;
let sessionMeta = { bootId: 0, workerInc: 0, authEpoch: 0, lockEpoch: 0 };
let port = null;

function allocStr(str) {
  const bytes = TE.encode(str);
  const p = Number(e.alien_wasm_alloc(bytes.length || 1));
  if (p <= 0) throw new Error('ERR_NOMEM: vaultd alien_wasm_alloc failed');
  if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
  return { p, len: bytes.length };
}

function callJsonOut(fn, initCap = 16384) {
  let cap = initCap;
  for (let tries = 0; tries < 6; tries++) {
    const p = Number(e.alien_wasm_alloc(cap));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
    const r = Number(fn(p, cap));
    if (r >= 0) {
      const txt = TD.decode(new Uint8Array(e.memory.buffer, p, r).slice());
      e.alien_wasm_free(p);
      return JSON.parse(txt);
    }
    e.alien_wasm_free(p);
    if (r < -1) { cap = -r + 128; continue; }
    throw new Error(`ERR_STATE: vaultd wasm call failed (${r})`);
  }
  throw new Error('ERR_SIZE: vaultd response exceeded buffer');
}

function withAllocs(strs, fn) {
  const handles = strs.map((s) => allocStr(s));
  try { return fn(handles); } finally {
    for (const h of handles) { try { e.alien_wasm_free(h.p); } catch (_) {} }
  }
}

function handleReq(msg) {
  if (!msg || typeof msg !== 'object') return;
  const { reqId, op, bootId, workerInc, authEpoch, lockEpoch } = msg;
  if (op === 'WIPE_AND_ACK') {
    let acked = 0;
    try { if (e && typeof e.vlt_wasm_wipe_ack === 'function') acked = Number(e.vlt_wasm_wipe_ack()); } catch (_) {}
    try { if (e && typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
    sessionMeta.lockEpoch = Number(lockEpoch || (sessionMeta.lockEpoch + 1));
    port.postMessage({ reqId, ok: true, op: 'WIPE_AND_ACK', acked: acked === 1, lockEpoch: sessionMeta.lockEpoch });
    return;
  }
  if (!e) {
    port.postMessage({ reqId, ok: false, error: 'ERR_STATE: vaultd.wasm not initialized' });
    return;
  }
  if (Number(bootId) !== sessionMeta.bootId || Number(workerInc) !== sessionMeta.workerInc ||
      Number(authEpoch) !== sessionMeta.authEpoch || Number(lockEpoch) < sessionMeta.lockEpoch) {
    port.postMessage({ reqId, ok: false, error: 'ERR_STALE: epoch mismatch; request discarded' });
    return;
  }
  sessionMeta.lockEpoch = Number(lockEpoch);
  const seedHex = typeof msg.seedHex === 'string' && msg.seedHex.length >= 32 ? msg.seedHex : '';
  if (!seedHex) {
    port.postMessage({ reqId, ok: false, error: 'ERR_RNG: missing host CSPRNG entropy seed' });
    return;
  }
  try {
    let resObj;
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    if (op === 'INIT_DEMO') {
      resObj = withAllocs([String(msg.pass || ''), seedHex], ([ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap)), 65536));
    } else if (op === 'UNLOCK_LIST') {
      resObj = withAllocs([String(msg.vaultHex || ''), String(msg.pass || ''), seedHex], ([ah, ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_unlock_list(ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, optr, BigInt(ocap)), 32768));
    } else if (op === 'REVEAL_OR_TOTP') {
      resObj = withAllocs([String(msg.vaultHex || ''), String(msg.pass || ''), seedHex], ([ah, ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_reveal_or_totp(
          ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod,
          BigInt(msg.callerDom || 19), BigInt(msg.entryId || 0), BigInt(msg.nowMs || Date.now()), optr, BigInt(ocap)), 16384));
    } else if (op === 'BLIND_EXEC') {
      resObj = withAllocs([String(msg.vaultHex || ''), String(msg.pass || ''), seedHex], ([ah, ap, as]) =>
        callJsonOut((optr, ocap) => e.vlt_wasm_blind_exec(
          ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod,
          BigInt(msg.agentDom || 13), BigInt(msg.entryId || 0), BigInt(msg.authMode || 1),
          BigInt(msg.topFrame ?? 1), BigInt(msg.nowMs || Date.now()), optr, BigInt(ocap)), 65536));
    } else {
      resObj = { ok: false, error: `ERR_NOSYS: unknown vaultd op ${String(op)}` };
    }
    port.postMessage({ reqId, lockEpoch: sessionMeta.lockEpoch, ...resObj });
  } catch (err) {
    port.postMessage({ reqId, ok: false, error: String(err && err.message ? err.message : err) });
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
    const mod = m.wasmModule instanceof WebAssembly.Module
      ? m.wasmModule
      : await WebAssembly.compile(m.wasmBytes);
    const imps = WebAssembly.Module.imports(mod);
    if (imps.length !== 0) {
      port.postMessage({ type: 'INIT_ERR', error: `ERR_POLICY: vaultd.wasm has ${imps.length} imports (must be 0)` });
      return;
    }
    wasmInst = await WebAssembly.instantiate(mod, {});
    e = wasmInst.exports;
    if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
    if (typeof e.vlt_wasm_init_demo !== 'function' || typeof e.alien_wasm_alloc !== 'function') {
      port.postMessage({ type: 'INIT_ERR', error: 'ERR_CORRUPT: vaultd.wasm missing required exports' });
      return;
    }
    port.onmessage = (pev) => handleReq(pev.data);
    port.postMessage({ type: 'INIT_OK', workerKind: 'vault_broker', imports: 0 });
  } catch (err) {
    port.postMessage({ type: 'INIT_ERR', error: String(err && err.message ? err.message : err) });
  }
};

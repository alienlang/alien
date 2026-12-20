// examples/alien_os/desktop/web/desktop_fs_sync_bridge.mjs -- Strictly lazy-loaded, SHA-256-verified
// Wasm32 bridge for the 2-Node AOSYNC1 Authenticated Merkle Sync sandbox (alien_fs_sync.wasm).
// Cold boot performs ZERO fetches. Enforces 0 Wasm imports, exact 22-export ABI set, BigInt sentinel
// mapping, post-call memory.buffer re-reads + bounds checks, and authEpoch lock-fence invalidation.

import { HEX64_RE, fetchVerifiedWasm } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder();
const MAX_REQ_BYTES = 16384, MAX_TEXT_UTF8 = 1024;

export const SYNC_ATTACK_KINDS = Object.freeze([
  { id: 'tamper_blob', label: 'Tamper Leaf Blob', expectCode: 'ERR_CORRUPT', summary: 'Flip 1 bit in a fetched Merkle leaf chunk before os-fs-sync-import' },
  { id: 'forged_channel', label: 'Forged Channel Auth', expectCode: 'ERR_RIGHTS', summary: 'Deliver valid manifest over mismatched live channel_id (999 != 701)' },
  { id: 'replay_stale', label: 'Replay Stale Delta', expectCode: 'ERR_CAS', summary: 'Replay already-applied SyncManifest with fresh SyncTransportAuth' },
  { id: 'oneshot_burn', label: 'ONESHOT Cap Replay', expectCode: 'ERR_ONESHOT', summary: 'Burn CAP-FLAG-ONESHOT on 1st export, then replay 2nd export + fetch-blob' },
]);

export const EXPECTED_FS_SYNC_EXPORTS = Object.freeze([
  'memory', 'fs_sync_req_ptr', 'fs_sync_cmd', 'fs_sync_resp_ptr', 'fs_sync_resp_len', 'fs_sync_reset',
  'alien_wasm_alloc', 'alien_wasm_free', 'alien_wasm_reset', 'alien_abi_version', 'alien_last_error',
  'alien_wasm_gc_stress', 'alien_wasm_gc_stress_count', 'alien_out_ptr', 'alien_out_len',
  'alien_out_reset', 'alien_exit_code', 'alien_lib_init', 'alien_lib_thread_detach',
  'alien_lib_thread_trim', 'alien_gc_stats', 'alien_lib_shutdown',
]);
const EXPECTED_EXPORT_SET = new Set(EXPECTED_FS_SYNC_EXPORTS);

const SENTINEL_MAP = {
  [-1n]: ['ERR_ARG', 'Wasm rejected request argument or JSON syntax'],
  [-3n]: ['ERR_SIZE', 'Wasm response exceeded max_resp_bytes cap'],
  [-4n]: ['ERR_NOMEM', 'Wasm linear-memory buffer allocation failed'],
};
export function mapWasmSentinel(ret) {
  const m = SENTINEL_MAP[ret];
  return m ? { ok: false, code: m[0], detail: m[1] } : { ok: false, code: 'ERR_STATE', detail: `Wasm returned error sentinel ${String(ret)}` };
}

function toSafeOffset(v, label) {
  if (typeof v !== 'bigint' || v < 0n || v > BigInt(Number.MAX_SAFE_INTEGER)) {
    throw new Error(`ERR_STATE: ${label} ${typeof v !== 'bigint' ? 'did not return BigInt' : 'out of range'}`);
  }
  return Number(v);
}

export class AlienFsSyncBridge {
  #authEpoch = 0; #verifiedCid = ''; #compiledMod = null; #exports = null; #lastState = null; #loadingPromise = null;

  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn
      : (typeof globalThis.fetch === 'function' ? (u, init) => globalThis.fetch(u, init) : null);
    this.instantiateFn = typeof opts.instantiateFn === 'function' ? opts.instantiateFn : ((m) => WebAssembly.instantiate(m, {}));
    this.wasmPath = opts.wasmPath || './alien_fs_sync.wasm';
    this.testHarness = Boolean(opts.testHarness);
  }

  get loaded() { return Boolean(this.#exports); }
  get verifiedCid() { return this.#verifiedCid; }
  get authEpoch() { return this.#authEpoch; }
  get rawExports() { return this.testHarness ? this.#exports : null; }

  setAuthEpoch(epoch) { if (Number.isSafeInteger(epoch) && epoch >= 0) this.#authEpoch = Math.max(this.#authEpoch + 1, epoch); }

  onLockFence() {
    this.#authEpoch++; this.#loadingPromise = null; this.#lastState = null;
    if (this.#exports) try { this.#exports.fs_sync_reset(); } catch (_) { this.#exports = null; }
  }

  getState() {
    return { loaded: this.loaded, verifiedCid: this.#verifiedCid, authEpoch: this.#authEpoch, snapshot: this.#lastState ? structuredClone(this.#lastState) : null };
  }

  _expectedPin() {
    const pin = this.manifest?.fs_sync;
    if (!pin || typeof pin !== 'object' || pin.file !== 'alien_fs_sync.wasm' || typeof pin.cid !== 'string' || !HEX64_RE.test(pin.cid)) {
      throw new Error('ERR_CORRUPT: invalid or missing manifest fs_sync pin');
    }
    return pin.cid;
  }

  _verifyExportsExact(mod) {
    const exps = WebAssembly.Module.exports(mod);
    if (exps.length !== EXPECTED_EXPORT_SET.size) {
      throw new Error(`ERR_CORRUPT: alien_fs_sync.wasm export count mismatch (${exps.length} != ${EXPECTED_EXPORT_SET.size})`);
    }
    for (const ex of exps) {
      if (!EXPECTED_EXPORT_SET.has(ex.name)) throw new Error(`ERR_CORRUPT: unexpected export in alien_fs_sync.wasm: ${ex.name}`);
    }
  }

  async ensureLoaded() {
    const gen = this.#authEpoch, expectedCid = this._expectedPin();
    const checkFence = (stage) => { if (this.#authEpoch !== gen) throw new Error(`ERR_LOCKED: session fenced during ${stage}`); };
    if (this.#exports && this.#verifiedCid === expectedCid) return { ok: true, cid: this.#verifiedCid };
    if (this.#loadingPromise) { const r = await this.#loadingPromise; checkFence('load'); return r; }
    const p = (this.#compiledMod && this.#verifiedCid === expectedCid)
      ? (async () => {
          const inst = await this.instantiateFn(this.#compiledMod);
          checkFence('instantiate');
          this.#exports = inst.exports;
          return { ok: true, cid: this.#verifiedCid };
        })()
      : (async () => {
          const { cid, mod } = await fetchVerifiedWasm({
            url: this.wasmPath, expectedCid, fetchFn: this.fetchFn, label: 'alien_fs_sync.wasm', requireZeroImports: true,
          });
          checkFence('compile');
          this._verifyExportsExact(mod);
          const inst = await this.instantiateFn(mod);
          checkFence('instantiate');
          this.#compiledMod = mod; this.#exports = inst.exports; this.#verifiedCid = cid;
          return { ok: true, cid };
        })();
    this.#loadingPromise = p;
    try { return await p; } finally { if (this.#loadingPromise === p) this.#loadingPromise = null; }
  }

  async execCmd(obj) {
    const gen = this.#authEpoch;
    try { await this.ensureLoaded(); } catch (err) {
      const msg = String(err?.message || err), m = /^(ERR_[A-Z0-9_]+)/.exec(msg);
      return { ok: false, code: m ? m[1] : 'ERR_STATE', detail: msg };
    }
    if (this.#authEpoch !== gen || !this.#exports) return { ok: false, code: 'ERR_LOCKED', detail: 'session fenced before execCmd' };
    const reqBytes = TE.encode(JSON.stringify(obj));
    if (reqBytes.byteLength < 1 || reqBytes.byteLength > MAX_REQ_BYTES) {
      return { ok: false, code: 'ERR_SIZE', detail: `request exceeds ${MAX_REQ_BYTES} B` };
    }
    const e = this.#exports;
    try {
      const rawPtr = e.fs_sync_req_ptr(BigInt(reqBytes.byteLength));
      if (rawPtr < 0n) return mapWasmSentinel(rawPtr);
      const reqPtr = toSafeOffset(rawPtr, 'fs_sync_req_ptr'), reqBuf = e.memory.buffer;
      if (reqPtr + reqBytes.byteLength > reqBuf.byteLength) return { ok: false, code: 'ERR_STATE', detail: 'request buffer out of linear-memory bounds' };
      new Uint8Array(reqBuf, reqPtr, reqBytes.byteLength).set(reqBytes);
      const rawLen = e.fs_sync_cmd(BigInt(reqBytes.byteLength));
      if (rawLen < 0n) return mapWasmSentinel(rawLen);
      const respLen = toSafeOffset(rawLen, 'fs_sync_cmd');
      if (e.fs_sync_resp_len() !== rawLen) return { ok: false, code: 'ERR_STATE', detail: 'response length mismatch' };
      const respPtr = toSafeOffset(e.fs_sync_resp_ptr(), 'fs_sync_resp_ptr'), respBuf = e.memory.buffer;
      if (respPtr + respLen > respBuf.byteLength) return { ok: false, code: 'ERR_STATE', detail: 'response slice out of linear-memory bounds' };
      const parsed = JSON.parse(TD.decode(new Uint8Array(respBuf, respPtr, respLen)));
      if (this.#authEpoch !== gen) return { ok: false, code: 'ERR_LOCKED', detail: 'session fenced during execCmd' };
      if (parsed?.ok && parsed.node_a && parsed.node_b) this.#lastState = parsed;
      return parsed;
    } catch (err) {
      this.#exports = null; this.#lastState = null;
      return { ok: false, code: 'ERR_STATE', detail: `Wasm trap (instance reset): ${String(err?.message || err).slice(0, 80)}` };
    }
  }

  initDemo() { return this.execCmd({ op: 'init' }); }
  fetchState() { return this.execCmd({ op: 'state' }); }
  putNodeA(label, text, syncable = true, extra = {}) {
    const tStr = String(text ?? '');
    if (TE.encode(tStr).byteLength > MAX_TEXT_UTF8) return Promise.resolve({ ok: false, code: 'ERR_SIZE', detail: `note text exceeds ${MAX_TEXT_UTF8} UTF-8 bytes` });
    const cmd = { op: 'put_a', label: String(label ?? ''), text: tStr, syncable: Boolean(syncable) };
    if (Number.isSafeInteger(extra?.max_resp_bytes) && extra.max_resp_bytes >= 1) cmd.max_resp_bytes = extra.max_resp_bytes;
    return this.execCmd(cmd);
  }
  deleteNodeA(objId) { return this.execCmd({ op: 'delete_a', obj_id: objId }); }
  exportDelta() { return this.execCmd({ op: 'export_delta' }); }
  importNodeB() { return this.execCmd({ op: 'import_b' }); }
  ackNodeA() { return this.execCmd({ op: 'ack_a' }); }
  runAttackProbe(kind, isolated = true) { return this.execCmd({ op: 'attack_probe', kind: String(kind || ''), isolated: Boolean(isolated) }); }
  async runAllAttackProbes() {
    const results = [];
    for (const k of SYNC_ATTACK_KINDS) {
      const r = await this.runAttackProbe(k.id, true);
      results.push({ ...r, expected_code: k.expectCode, exact_match: Boolean(r?.ok && r?.control_ok && r?.blocked && r?.code === k.expectCode && r?.probe_target_unchanged) });
    }
    return results;
  }
}

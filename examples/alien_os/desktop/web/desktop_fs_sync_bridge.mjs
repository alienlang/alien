// examples/alien_os/desktop/web/desktop_fs_sync_bridge.mjs -- Lazy SHA-256-verified AOSYNC1 Wasm32 bridge.
import { HEX64_RE, fetchVerifiedWasm } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder(), MAX_REQ = 16384, MAX_TXT = 1024;
export const SYNC_ATTACK_KINDS = Object.freeze([
  ['tamper_blob', 'Tamper Leaf Blob', 'ERR_CORRUPT', 'Flip 1 bit in a fetched Merkle leaf chunk before os-fs-sync-import'],
  ['forged_channel', 'Forged Channel Auth', 'ERR_RIGHTS', 'Deliver valid manifest over mismatched live channel_id (999 != 701)'],
  ['replay_stale', 'Replay Stale Delta', 'ERR_CAS', 'Replay already-applied SyncManifest with fresh SyncTransportAuth'],
  ['oneshot_burn', 'ONESHOT Cap Replay', 'ERR_ONESHOT', 'Burn CAP-FLAG-ONESHOT on 1st export, then replay 2nd export + fetch-blob'],
].map(([id, label, expectCode, summary]) => ({ id, label, expectCode, summary })));
export const EXPECTED_FS_SYNC_EXPORTS = Object.freeze('memory,fs_sync_req_ptr,fs_sync_cmd,fs_sync_resp_ptr,fs_sync_resp_len,fs_sync_reset,alien_wasm_alloc,alien_wasm_free,alien_wasm_reset,alien_abi_version,alien_last_error,alien_wasm_gc_stress,alien_wasm_gc_stress_count,alien_out_ptr,alien_out_len,alien_out_reset,alien_exit_code,alien_lib_init,alien_lib_thread_detach,alien_lib_thread_trim,alien_gc_stats,alien_lib_shutdown'.split(','));
export const attackVerdict = (k, r) => ({ ...r, expected_code: k.expectCode, exact_match: Boolean(r?.ok && r?.control_ok && r?.blocked && r?.code === k.expectCode && r?.probe_target_unchanged) });
const EXP_SET = new Set(EXPECTED_FS_SYNC_EXPORTS), SENTINELS = { [-1n]: ['ERR_ARG', 'Wasm rejected request argument or JSON syntax'], [-3n]: ['ERR_SIZE', 'Wasm response exceeded max_resp_bytes cap'],
  [-4n]: ['ERR_NOMEM', 'Wasm linear-memory buffer allocation failed'] };
export const mapWasmSentinel = (r) => { const m = SENTINELS[r]; return m ? { ok: false, code: m[0], detail: m[1] } : { ok: false, code: 'ERR_STATE', detail: `Wasm returned error sentinel ${String(r)}` }; };
const toOff = (v, lbl) => { if (typeof v !== 'bigint' || v < 0n || v > BigInt(Number.MAX_SAFE_INTEGER)) throw new Error(`ERR_STATE: ${lbl} ${typeof v !== 'bigint' ? 'did not return BigInt' : 'out of range'}`); return Number(v); };

export class AlienFsSyncBridge {
  #ep = 0; #cid = ''; #mod = null; #ex = null; #last = null; #loadP = null;
  constructor(opts = {}) { Object.assign(this, { manifest: opts.manifest || null, fetchFn: typeof opts.fetchFn === 'function' ? opts.fetchFn : (typeof globalThis.fetch === 'function' ? (u, i) => globalThis.fetch(u, i) : null),
    instantiateFn: typeof opts.instantiateFn === 'function' ? opts.instantiateFn : ((m) => WebAssembly.instantiate(m, {})), wasmPath: opts.wasmPath || './alien_fs_sync.wasm', testHarness: Boolean(opts.testHarness) }); }
  get loaded() { return Boolean(this.#ex); } get verifiedCid() { return this.#cid; } get authEpoch() { return this.#ep; } get rawExports() { return this.testHarness ? this.#ex : null; }
  setAuthEpoch(e) { if (Number.isSafeInteger(e) && e >= 0) this.#ep = Math.max(this.#ep + 1, e); }
  onLockFence() { this.#ep++; this.#loadP = this.#last = null; if (this.#ex) try { this.#ex.fs_sync_reset(); } catch (_) { this.#ex = null; } }
  getState() { return { loaded: this.loaded, verifiedCid: this.#cid, authEpoch: this.#ep, snapshot: this.#last ? structuredClone(this.#last) : null }; }
  async ensureLoaded() {
    const gen = this.#ep, pin = this.manifest?.fs_sync, chk = (st) => { if (this.#ep !== gen) throw new Error(`ERR_LOCKED: session fenced during ${st}`); };
    if (!pin || typeof pin !== 'object' || pin.file !== 'alien_fs_sync.wasm' || typeof pin.cid !== 'string' || !HEX64_RE.test(pin.cid)) throw new Error('ERR_CORRUPT: invalid or missing manifest fs_sync pin');
    if (this.#ex && this.#cid === pin.cid) return { ok: true, cid: this.#cid }; if (this.#loadP) { const r = await this.#loadP; chk('load'); return r; }
    const p = (async () => {
      let mod = (this.#mod && this.#cid === pin.cid) ? this.#mod : null, cid = this.#cid;
      if (!mod) { ({ cid, mod } = await fetchVerifiedWasm({ url: this.wasmPath, expectedCid: pin.cid, fetchFn: this.fetchFn, label: 'alien_fs_sync.wasm', requireZeroImports: true })); chk('compile');
        const exps = WebAssembly.Module.exports(mod); if (exps.length !== EXP_SET.size) throw new Error(`ERR_CORRUPT: alien_fs_sync.wasm export count mismatch (${exps.length} != ${EXP_SET.size})`);
        for (const ex of exps) if (!EXP_SET.has(ex.name)) throw new Error(`ERR_CORRUPT: unexpected export in alien_fs_sync.wasm: ${ex.name}`); }
      const inst = await this.instantiateFn(mod); chk('instantiate'); this.#mod = mod; this.#ex = inst.exports; this.#cid = cid; return { ok: true, cid };
    })();
    this.#loadP = p; try { return await p; } finally { if (this.#loadP === p) this.#loadP = null; }
  }
  async execCmd(obj) {
    const gen = this.#ep; try { await this.ensureLoaded(); } catch (err) { const msg = String(err?.message || err), m = /^(ERR_[A-Z0-9_]+)/.exec(msg); return { ok: false, code: m ? m[1] : 'ERR_STATE', detail: msg }; }
    if (this.#ep !== gen || !this.#ex) return { ok: false, code: 'ERR_LOCKED', detail: 'session fenced before execCmd' };
    const req = TE.encode(JSON.stringify(obj)), e = this.#ex; if (req.byteLength < 1 || req.byteLength > MAX_REQ) return { ok: false, code: 'ERR_SIZE', detail: `request exceeds ${MAX_REQ} B` };
    try {
      const rp = e.fs_sync_req_ptr(BigInt(req.byteLength)); if (rp < 0n) return mapWasmSentinel(rp);
      const off = toOff(rp, 'fs_sync_req_ptr'), rb = e.memory.buffer; if (off + req.byteLength > rb.byteLength) return { ok: false, code: 'ERR_STATE', detail: 'request buffer out of linear-memory bounds' };
      new Uint8Array(rb, off, req.byteLength).set(req); const rl = e.fs_sync_cmd(BigInt(req.byteLength)); if (rl < 0n) return mapWasmSentinel(rl);
      const len = toOff(rl, 'fs_sync_cmd'); if (e.fs_sync_resp_len() !== rl) return { ok: false, code: 'ERR_STATE', detail: 'response length mismatch' };
      const po = toOff(e.fs_sync_resp_ptr(), 'fs_sync_resp_ptr'), ob = e.memory.buffer; if (po + len > ob.byteLength) return { ok: false, code: 'ERR_STATE', detail: 'response slice out of linear-memory bounds' };
      const parsed = JSON.parse(TD.decode(new Uint8Array(ob, po, len))); if (this.#ep !== gen) return { ok: false, code: 'ERR_LOCKED', detail: 'session fenced during execCmd' };
      if (parsed?.ok && parsed.node_a && parsed.node_b) this.#last = parsed; return parsed;
    } catch (err) { this.#ex = this.#last = null; return { ok: false, code: 'ERR_STATE', detail: `Wasm trap (instance reset): ${String(err?.message || err).slice(0, 80)}` }; }
  }
  initDemo() { return this.execCmd({ op: 'init' }); } fetchState() { return this.execCmd({ op: 'state' }); } deleteNodeA(obj_id) { return this.execCmd({ op: 'delete_a',
    obj_id }); } exportDelta() { return this.execCmd({ op: 'export_delta' }); } importNodeB() { return this.execCmd({ op: 'import_b' }); } ackNodeA() { return this.execCmd({ op: 'ack_a' }); }
  putNodeA(label, text, syncable = true, ex = {}) { const t = String(text ?? ''); if (TE.encode(t).byteLength > MAX_TXT) return Promise.resolve({ ok: false, code: 'ERR_SIZE', detail: `note text exceeds ${MAX_TXT} UTF-8 bytes` });
    return this.execCmd({ op: 'put_a', label: String(label ?? ''), text: t, syncable: Boolean(syncable), ...(Number.isSafeInteger(ex?.max_resp_bytes) && ex.max_resp_bytes >= 1 ? { max_resp_bytes: ex.max_resp_bytes } : {}) }); }
  runAttackProbe(kind, isolated = true) { return this.execCmd({ op: 'attack_probe', kind: String(kind || ''), isolated: Boolean(isolated) }); }
  async runAllAttackProbes() { const out = []; for (const k of SYNC_ATTACK_KINDS) out.push(attackVerdict(k, await this.runAttackProbe(k.id, true))); return out; }
}

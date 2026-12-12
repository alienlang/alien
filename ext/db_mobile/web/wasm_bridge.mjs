/**
 * Wasm32 FFI bridge for AlienDB Mobile (Design §5.4, §5.6; Storage Design §8).
 *
 * - Wraps one WebAssembly.Instance per open database (zero host imports).
 * - Allocates TWO fixed reusable exchange buffers ONCE at init via `alien_wasm_alloc`
 *   before managed heap growth (default 16 MiB request + 4 MiB response), freeing them
 *   only in `dispose()` so linear memory never fragments between managed heap extents.
 * - Normalizes all exported i32 pointers with `>>> 0` and re-creates typed array views
 *   over `exports.memory.buffer` after every Wasm call that can grow memory.
 * - Enforces `admqWasmBudget(reqLen, cap)` (12 MiB cap) before copying bytes into Wasm.
 * - Catches `--wasm-no-eh` traps (`WebAssembly.RuntimeError`), poisons the bridge,
 *   never trusts the FFI state slot after a trap, and discards the instance.
 */

import {
  ABI_ERR,
  ADMP_MIN_BYTES,
  ADMP_VALUE_CHARGE,
  ADMP_WASM_TOTAL_CAP,
  ADMQ_MAX_BYTES,
  ADMR_MAX_BYTES,
  AlienDBError,
  PROFILE_CORE,
  PROFILE_FULL,
  PROFILE_LOCAL,
  PROFILE_SEARCH,
  admqEncode,
  admqWasmBudget,
  admrDecode,
  assertI61,
  errorCodeFromStatus,
} from './admp_codec.mjs';

/** Map a profile name ('local'|'core'|'search'|'full') to its numeric profile level (0|1|2|3). */
export function profileLevelFromName(profile) {
  if (profile === 'local') return PROFILE_LOCAL;
  if (profile === 'core') return PROFILE_CORE;
  if (profile === 'search') return PROFILE_SEARCH;
  if (profile === 'full') return PROFILE_FULL;
  throw new AlienDBError('unsupported-profile', `unknown profile: ${String(profile)}`);
}

function mapAbiError(rc, context) {
  if (rc === ABI_ERR.BAD_HANDLE) return new AlienDBError('handle-poisoned', `${context}: bad handle`, -1);
  if (rc === ABI_ERR.SPAN) return new AlienDBError('bad-argument', `${context}: invalid buffer span`, -2);
  if (rc === ABI_ERR.RANGE) return new AlienDBError('bad-argument', `${context}: integer outside i61 range`, -4);
  if (rc === ABI_ERR.NO_RESP) return new AlienDBError('protocol-error', `${context}: no response pending`, -5);
  if (rc === ABI_ERR.RESP_PENDING) return new AlienDBError('protocol-error', `${context}: response still pending`, -6);
  if (rc === ABI_ERR.POISONED) return new AlienDBError('handle-poisoned', `${context}: handle is poisoned`, -7);
  if (rc === ABI_ERR.BUSY) return new AlienDBError('locked', `${context}: handle busy`, -8);
  if (rc === ABI_ERR.FULL) return new AlienDBError('capacity-exceeded', `${context}: handle table full`, -9);
  return new AlienDBError('protocol-error', `${context}: unexpected ABI error ${rc}`, Number(rc));
}

export class WasmBridge {
  /**
   * @param {WebAssembly.Module | Uint8Array | ArrayBuffer} wasmSource
   * @param {{ reqBufBytes?: number, respBufBytes?: number, decodeCap?: number }} [options]
   */
  constructor(wasmSource, options = {}) {
    const mod =
      wasmSource instanceof WebAssembly.Module
        ? wasmSource
        : new WebAssembly.Module(wasmSource);

    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) {
      throw new AlienDBError(
        'unsupported-platform',
        `wasm module has ${imports.length} unexpected imports (expected 0)`,
      );
    }

    const reqBufBytes = options.reqBufBytes ?? ADMQ_MAX_BYTES;
    const respBufBytes = options.respBufBytes ?? ADMR_MAX_BYTES;
    if (reqBufBytes < ADMP_MIN_BYTES || reqBufBytes > ADMQ_MAX_BYTES) {
      throw new AlienDBError('bad-argument', `invalid reqBufBytes ${reqBufBytes}`);
    }
    if (respBufBytes < ADMP_MIN_BYTES || respBufBytes > ADMR_MAX_BYTES) {
      throw new AlienDBError('bad-argument', `invalid respBufBytes ${respBufBytes}`);
    }

    const inst = new WebAssembly.Instance(mod, {});
    const e = inst.exports;
    const requiredExports = [
      'memory',
      'adm_profile_level',
      'adm_open',
      'adm_exec',
      'adm_read_response',
      'adm_close',
      'alien_wasm_alloc',
      'alien_wasm_free',
    ];
    for (const sym of requiredExports) {
      if (!(sym in e)) {
        throw new AlienDBError('unsupported-platform', `wasm module missing required export ${sym}`);
      }
    }

    if (typeof e.alien_lib_init === 'function') {
      const initRc = e.alien_lib_init();
      if (initRc !== 0 && initRc !== 0n) {
        throw new AlienDBError('unsupported-platform', `alien_lib_init failed with ${initRc}`);
      }
    }

    this._instance = inst;
    this._exports = e;
    this._reqCap = reqBufBytes;
    this._respCap = respBufBytes;
    this._decodeCap = options.decodeCap ?? ADMP_WASM_TOTAL_CAP;
    this._trapped = false;
    this._poisoned = false;
    this._disposed = false;
    this._allocCount = 0;

    // Allocate the two fixed exchange buffers ONCE before any managed heap growth (Storage Design §8).
    const reqPtr = Number(e.alien_wasm_alloc(reqBufBytes)) >>> 0;
    if (reqPtr === 0) {
      throw new AlienDBError('capacity-exceeded', 'failed to allocate fixed Wasm request exchange buffer');
    }
    this._allocCount++;

    const respPtr = Number(e.alien_wasm_alloc(respBufBytes)) >>> 0;
    if (respPtr === 0) {
      e.alien_wasm_free(reqPtr);
      throw new AlienDBError('capacity-exceeded', 'failed to allocate fixed Wasm response exchange buffer');
    }
    this._allocCount++;

    this._reqPtr = reqPtr;
    this._respPtr = respPtr;
    this._profileLevel = Number(e.adm_profile_level());

    const expectedLevel =
      options.expectedProfileLevel !== undefined
        ? options.expectedProfileLevel
        : options.profile !== undefined
          ? profileLevelFromName(options.profile)
          : null;
    if (expectedLevel !== null && this._profileLevel !== expectedLevel) {
      e.alien_wasm_free(respPtr);
      e.alien_wasm_free(reqPtr);
      this._disposed = true;
      this._instance = null;
      this._exports = null;
      throw new AlienDBError(
        'unsupported-profile',
        `wasm module profile level ${this._profileLevel} does not match requested profile level ${expectedLevel}`,
      );
    }

    const h = e.adm_open();
    if (typeof h !== 'bigint' || h < 1n) {
      e.alien_wasm_free(respPtr);
      e.alien_wasm_free(reqPtr);
      throw mapAbiError(typeof h === 'bigint' ? h : BigInt(h), 'adm_open');
    }
    assertI61(h, 'adm_open handle');
    this._handle = h;
    this._initialMemoryBytes = e.memory.buffer.byteLength;
  }

  get profileLevel() {
    return this._profileLevel;
  }

  get handle() {
    return this._handle;
  }

  get reqPtr() {
    return this._reqPtr;
  }

  get respPtr() {
    return this._respPtr;
  }

  get reqCap() {
    return this._reqCap;
  }

  get respCap() {
    return this._respCap;
  }

  get allocCount() {
    return this._allocCount;
  }

  get initialMemoryBytes() {
    return this._initialMemoryBytes;
  }

  get memoryByteLength() {
    return this._exports ? this._exports.memory.buffer.byteLength : 0;
  }

  get trapped() {
    return this._trapped;
  }

  get poisoned() {
    return this._poisoned;
  }

  get disposed() {
    return this._disposed;
  }

  /** Mark trapped and discard the instance immediately without trusting FFI state slot (Design §5.6). */
  _onTrap(cause, context) {
    this._trapped = true;
    this._poisoned = true;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    return new AlienDBError(
      'unknown-outcome',
      `wasm trap during ${context}: ${cause instanceof Error ? cause.message : String(cause)}`,
      0,
      { trapped: true, cause },
    );
  }

  /** Poison, mark trapped, and discard the instance on an ABI violation so the Worker runs §9 trap drain. */
  _onAbiViolation(message) {
    this._trapped = true;
    this._poisoned = true;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    return new AlienDBError('protocol-error', message, 0, { trapped: true, abiViolation: true });
  }

  /**
   * Execute one raw ADMQ binary request through the fixed exchange buffers.
   * Returns a detached Uint8Array containing the raw ADMR response.
   */
  execRaw(reqBytes, callerBudget = this._decodeCap) {
    if (this._disposed || this._trapped || !this._exports) {
      throw new AlienDBError('handle-poisoned', 'wasm bridge is disposed or trapped');
    }
    if (this._poisoned) {
      throw new AlienDBError('handle-poisoned', 'wasm handle is poisoned');
    }
    if (!(reqBytes instanceof Uint8Array)) {
      throw new AlienDBError('bad-argument', 'execRaw requires Uint8Array');
    }
    const len = reqBytes.byteLength;
    if (len < ADMP_MIN_BYTES || len > this._reqCap) {
      throw new AlienDBError('bad-argument', `request length ${len} outside [21, ${this._reqCap}]`);
    }

    // Enforce the 12 MiB persistent-instance wasm32 combined cap BEFORE copying into Wasm!
    const effBudget = admqWasmBudget(len, callerBudget);
    if (effBudget < ADMP_VALUE_CHARGE) {
      throw new AlienDBError(
        'capacity-exceeded',
        `request length ${len} exceeds persistent wasm32 12 MiB combined budget`,
      );
    }

    const e = this._exports;
    const h = assertI61(this._handle, 'handle');
    const len64 = assertI61(BigInt(len), 'reqLen');

    // Fresh view over memory.buffer before writing request.
    new Uint8Array(e.memory.buffer, this._reqPtr, len).set(reqBytes);

    let rlen;
    try {
      rlen = e.adm_exec(h, this._reqPtr, len64);
    } catch (err) {
      throw this._onTrap(err, 'adm_exec');
    }

    if (typeof rlen !== 'bigint') {
      throw this._onTrap(new Error(`non-bigint adm_exec return: ${typeof rlen}`), 'adm_exec');
    }
    if (rlen === 0n) {
      throw this._onTrap(new Error('adm_exec returned 0 trap sentinel'), 'adm_exec');
    }
    if (rlen < 0n) {
      if (rlen === ABI_ERR.POISONED) this._poisoned = true;
      throw mapAbiError(rlen, 'adm_exec');
    }
    if (rlen < BigInt(ADMP_MIN_BYTES) || rlen > BigInt(this._respCap)) {
      throw this._onAbiViolation(`response length ${rlen} outside [${ADMP_MIN_BYTES}, ${this._respCap}]`);
    }

    let readRc;
    try {
      readRc = e.adm_read_response(h, this._respPtr, assertI61(BigInt(this._respCap), 'respCap'));
    } catch (err) {
      throw this._onTrap(err, 'adm_read_response');
    }

    if (typeof readRc !== 'bigint') {
      throw this._onTrap(new Error(`non-bigint adm_read_response return`), 'adm_read_response');
    }
    if (readRc < 0n) {
      if (readRc === ABI_ERR.POISONED) this._poisoned = true;
      throw mapAbiError(readRc, 'adm_read_response');
    }
    if (readRc !== rlen || readRc < BigInt(ADMP_MIN_BYTES) || readRc > BigInt(this._respCap)) {
      throw this._onAbiViolation(
        `adm_read_response length mismatch: got ${readRc}, expected ${rlen} (cap ${this._respCap})`,
      );
    }

    // Always re-create view over memory.buffer AFTER Wasm calls (memory may have grown!).
    const outLen = Number(readRc);
    if (this._respPtr + outLen > e.memory.buffer.byteLength) {
      throw this._onAbiViolation(
        `response span [${this._respPtr}, ${this._respPtr + outLen}) exceeds linear memory (${e.memory.buffer.byteLength})`,
      );
    }
    return new Uint8Array(e.memory.buffer, this._respPtr, outLen).slice();
  }

  /**
   * Encode an ADMQ message, execute it against the Wasm instance, and fail-closed decode ADMR.
   * Returns `{ status, body, raw }`. If `throwOnError` is true and `status !== 0`, throws AlienDBError.
   */
  exec(op, body, { callerBudget = this._decodeCap, throwOnError = false } = {}) {
    const req = admqEncode(op, body);
    const respRaw = this.execRaw(req, callerBudget);
    const decoded = admrDecode(respRaw);
    if (throwOnError && decoded.code !== 0) {
      const msg = typeof decoded.body === 'string' ? decoded.body : `engine error status ${decoded.code}`;
      throw new AlienDBError(errorCodeFromStatus(decoded.code), msg, decoded.code);
    }
    return { status: decoded.code, body: decoded.body, raw: respRaw };
  }

  /**
   * Release handle and fixed exchange buffers cleanly, then drop instance references.
   * Never calls into Wasm if the instance already trapped!
   */
  dispose() {
    if (this._disposed) return;
    this._disposed = true;
    const e = this._exports;
    if (e && !this._trapped) {
      try {
        e.adm_close(this._handle);
      } catch {
        // Ignore close errors on teardown; instance is being dropped.
      }
      try {
        e.alien_wasm_free(this._respPtr);
      } catch {
        // Ignore free errors on teardown.
      }
      try {
        e.alien_wasm_free(this._reqPtr);
      } catch {
        // Ignore free errors on teardown.
      }
    }
    this._instance = null;
    this._exports = null;
  }
}

const SEAL_U60_MAX = 1152921504606846975n;
const SEAL_MAX_BUF_BYTES = 68 * 1024 * 1024;

function validateSealU60(val, name) {
  let b;
  try {
    b = BigInt(val ?? 0n);
  } catch {
    throw new AlienDBError('bad-argument', `${name} must be an integer in [0, 2^60 - 1]`);
  }
  if (b < 0n || b > SEAL_U60_MAX) {
    throw new AlienDBError('bad-argument', `${name} out of range [0, 2^60 - 1]: ${b}`);
  }
  return b;
}

function mapSealError(rc, context) {
  const n = Number(rc);
  if (n === -1 || n === -18) {
    return new AlienDBError('unsupported-profile', `${context}: unsupported seal cipher suite or domain (${n})`, n);
  }
  if (n === -2 || n === -3 || n === -6 || n === -19) {
    return new AlienDBError('wrong-key', `${context}: invalid or wrong key (${n})`, n);
  }
  if (n === -7 || n === -8 || n === -20) {
    return new AlienDBError('auth-failed', `${context}: authentication or rollback check failed (${n})`, n);
  }
  if (n === -104 || n === -105) {
    return new AlienDBError('capacity-exceeded', `${context}: seal capacity exceeded (${n})`, n);
  }
  if (n === -101 || n === -102 || n === -103) {
    return new AlienDBError('bad-argument', `${context}: invalid seal FFI argument (${n})`, n);
  }
  return new AlienDBError('database-corrupt', `${context}: sealed data corrupt (${n})`, n);
}

function writeU32LE(buf, off, val) {
  buf[off] = val & 0xff;
  buf[off + 1] = (val >>> 8) & 0xff;
  buf[off + 2] = (val >>> 16) & 0xff;
  buf[off + 3] = (val >>> 24) & 0xff;
}

function writeU64LE(buf, off, valBig) {
  const v = BigInt(valBig);
  const lo = Number(v & 0xffffffffn) >>> 0;
  const hi = Number((v >> 32n) & 0xffffffffn) >>> 0;
  writeU32LE(buf, off, lo);
  writeU32LE(buf, off + 4, hi);
}

function readU64LE(buf, off) {
  const lo =
    (buf[off] | (buf[off + 1] << 8) | (buf[off + 2] << 16) | (buf[off + 3] << 24)) >>> 0;
  const hi =
    (buf[off + 4] | (buf[off + 5] << 8) | (buf[off + 6] << 16) | (buf[off + 7] << 24)) >>> 0;
  return BigInt(lo) | (BigInt(hi) << 32n);
}

/**
 * Opt-in Wasm32 ADME v1 sealing bridge wrapping `profile_seal.wasm` (lazy-loaded only when `seal` is used).
 *
 * Security boundary (Option 6A):
 * - Scratch input and output spans are zeroed in `finally` after every call.
 * - Derived PRKs live in Wasm32 linear memory (`seal_key_wasm.aln`); `closeKeyring` performs logical
 *   in-module wipe, and physical erasure of Wasm linear memory requires terminating the owning Web Worker
 *   on close/trap/lock (or compiling with Option 6B SecretSlot when in-Worker physical wipe is required).
 */
export class WasmSealBridge {
  /**
   * @param {WebAssembly.Module | Uint8Array | ArrayBuffer} wasmSource
   * @param {{ inBufBytes?: number, outBufBytes?: number }} [options]
   */
  constructor(wasmSource, options = {}) {
    const mod =
      wasmSource instanceof WebAssembly.Module
        ? wasmSource
        : new WebAssembly.Module(wasmSource);

    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) {
      throw new AlienDBError(
        'unsupported-platform',
        `seal wasm module has ${imports.length} unexpected imports (expected 0)`,
      );
    }

    const inBufBytes = Math.min(SEAL_MAX_BUF_BYTES, Math.max(65536, options.inBufBytes ?? 1024 * 1024));
    const outBufBytes = Math.min(SEAL_MAX_BUF_BYTES, Math.max(65536, options.outBufBytes ?? 1024 * 1024));
    const inst = new WebAssembly.Instance(mod, {});
    const e = inst.exports;
    const requiredExports = [
      'memory',
      'adm_seal_version',
      'adm_seal_suite',
      'adm_seal_is_sealed_manifest',
      'adm_seal_is_sealed_magic',
      'adm_seal_keyring_open',
      'adm_seal_keyring_close',
      'adm_seal_manifest_seal',
      'adm_seal_manifest_select_open',
      'adm_seal_segment_seal',
      'adm_seal_segment_open',
      'adm_seal_log_header_seal',
      'adm_seal_log_header_open',
      'adm_seal_log_frame_seal',
      'adm_seal_log_frame_open',
      'adm_seal_log_unseal',
      'adm_seal_sync_seal',
      'adm_seal_sync_open',
      'alien_wasm_alloc',
      'alien_wasm_free',
    ];
    for (const sym of requiredExports) {
      if (!(sym in e)) {
        throw new AlienDBError('unsupported-profile', `seal wasm missing required export ${sym}`);
      }
    }
    if (typeof e.alien_lib_init === 'function') {
      const initRc = e.alien_lib_init();
      if (initRc !== 0 && initRc !== 0n) {
        throw new AlienDBError('unsupported-platform', `seal alien_lib_init failed: ${initRc}`);
      }
    }

    const inPtr = Number(e.alien_wasm_alloc(inBufBytes)) >>> 0;
    if (inPtr === 0) {
      throw new AlienDBError('capacity-exceeded', 'failed to allocate seal input buffer');
    }
    const outPtr = Number(e.alien_wasm_alloc(outBufBytes)) >>> 0;
    if (outPtr === 0) {
      e.alien_wasm_free(inPtr);
      throw new AlienDBError('capacity-exceeded', 'failed to allocate seal output buffer');
    }

    this._instance = inst;
    this._exports = e;
    this._inPtr = inPtr;
    this._outPtr = outPtr;
    this._inCap = inBufBytes;
    this._outCap = outBufBytes;
    this._disposed = false;
    this._trapped = false;
  }

  get trapped() {
    return this._trapped;
  }

  _checkLive() {
    if (this._disposed || this._trapped || !this._exports) {
      throw new AlienDBError('handle-poisoned', 'seal bridge is disposed');
    }
  }

  _callExport(context, fn) {
    try {
      return fn();
    } catch (err) {
      this._trapped = true;
      this.dispose();
      const wrapped = new AlienDBError(
        'handle-poisoned',
        `${context}: seal wasm trapped (${err?.message ?? err})`,
        null,
        { trapped: true },
      );
      wrapped.details = { trapped: true };
      throw wrapped;
    }
  }

  _zeroIn(len) {
    if (!this._disposed && this._exports && len > 0) {
      try {
        new Uint8Array(this._exports.memory.buffer, this._inPtr, Math.min(len, this._inCap)).fill(0);
      } catch {
        // Ignore on detached/trapped memory
      }
    }
  }

  _zeroOut(len) {
    if (!this._disposed && this._exports && len > 0) {
      try {
        new Uint8Array(this._exports.memory.buffer, this._outPtr, Math.min(len, this._outCap)).fill(0);
      } catch {
        // Ignore on detached/trapped memory
      }
    }
  }

  _ensureIn(need) {
    if (need <= this._inCap) return;
    if (need > SEAL_MAX_BUF_BYTES) {
      throw new AlienDBError('capacity-exceeded', `seal input ${need} exceeds max cap ${SEAL_MAX_BUF_BYTES}`);
    }
    const nextCap = Math.min(SEAL_MAX_BUF_BYTES, Math.max(need, this._inCap * 2));
    const newPtr = this._callExport('alien_wasm_alloc(in)', () => Number(this._exports.alien_wasm_alloc(nextCap)) >>> 0);
    if (newPtr === 0) {
      throw new AlienDBError('capacity-exceeded', `failed to grow seal input buffer to ${nextCap}`);
    }
    this._zeroIn(this._inCap);
    this._callExport('alien_wasm_free(in)', () => this._exports.alien_wasm_free(this._inPtr));
    this._inPtr = newPtr;
    this._inCap = nextCap;
  }

  _ensureOut(need) {
    if (need <= this._outCap) return;
    if (need > SEAL_MAX_BUF_BYTES) {
      throw new AlienDBError('capacity-exceeded', `seal output ${need} exceeds max cap ${SEAL_MAX_BUF_BYTES}`);
    }
    const nextCap = Math.min(SEAL_MAX_BUF_BYTES, Math.max(need, this._outCap * 2));
    const newPtr = this._callExport('alien_wasm_alloc(out)', () => Number(this._exports.alien_wasm_alloc(nextCap)) >>> 0);
    if (newPtr === 0) {
      throw new AlienDBError('capacity-exceeded', `failed to grow seal output buffer to ${nextCap}`);
    }
    this._zeroOut(this._outCap);
    this._callExport('alien_wasm_free(out)', () => this._exports.alien_wasm_free(this._outPtr));
    this._outPtr = newPtr;
    this._outCap = nextCap;
  }

  _writeIn(bytes, offset = 0) {
    this._ensureIn(offset + bytes.byteLength);
    new Uint8Array(this._exports.memory.buffer, this._inPtr + offset, bytes.byteLength).set(bytes);
    return this._inPtr + offset;
  }

  _readOutAndZero(len) {
    const out = new Uint8Array(this._exports.memory.buffer, this._outPtr, len).slice();
    this._zeroOut(len);
    return out;
  }

  isSealedManifest(slotBytes) {
    this._checkLive();
    const ptr = this._writeIn(slotBytes, 0);
    try {
      return this._callExport('adm_seal_is_sealed_manifest', () =>
        this._exports.adm_seal_is_sealed_manifest(ptr, BigInt(slotBytes.byteLength)),
      ) === 1n;
    } finally {
      this._zeroIn(slotBytes.byteLength);
    }
  }

  isSealedMagic(bytes) {
    this._checkLive();
    const n = Math.min(bytes.byteLength, 4);
    const ptr = this._writeIn(bytes.subarray(0, n), 0);
    try {
      return this._callExport('adm_seal_is_sealed_magic', () =>
        this._exports.adm_seal_is_sealed_magic(ptr, BigInt(n)),
      ) === 1n;
    } finally {
      this._zeroIn(n);
    }
  }

  openKeyring({ dbId, dekAtRest, groupId = 0n, dekSync = null }) {
    this._checkLive();
    if (!(dbId instanceof Uint8Array) || dbId.byteLength !== 32) {
      throw new AlienDBError('wrong-key', 'dbId must be 32 bytes');
    }
    if (!(dekAtRest instanceof Uint8Array) || dekAtRest.byteLength !== 32) {
      throw new AlienDBError('wrong-key', 'dekAtRest must be 32 bytes');
    }
    if (dekSync != null && (!(dekSync instanceof Uint8Array) || dekSync.byteLength !== 32)) {
      throw new AlienDBError('wrong-key', 'dekSync must be 32 bytes');
    }
    const gid = validateSealU60(groupId ?? 0n, 'groupId');
    let h;
    try {
      const didPtr = this._writeIn(dbId, 0);
      const arPtr = this._writeIn(dekAtRest, 32);
      const syPtr = dekSync != null ? this._writeIn(dekSync, 64) : 0;
      const syLen = dekSync != null ? 32n : 0n;
      h = this._callExport('adm_seal_keyring_open', () =>
        this._exports.adm_seal_keyring_open(didPtr, 32n, arPtr, 32n, gid, syPtr, syLen),
      );
    } finally {
      this._zeroIn(96);
    }
    if (h < 1n) {
      throw mapSealError(h, 'adm_seal_keyring_open');
    }
    return h;
  }

  closeKeyring(krHandle) {
    if (this._disposed || !this._exports || !krHandle || krHandle < 1n) return;
    try {
      this._exports.adm_seal_keyring_close(krHandle);
    } catch {
      // Best-effort teardown
    }
  }

  sealManifest(krHandle, unsealedSlot64k, msalt24, logSalts) {
    this._checkLive();
    const reqLen = 28 + logSalts.length * 32 + 65536;
    const req = new Uint8Array(reqLen);
    req.set(msalt24, 0);
    writeU32LE(req, 24, logSalts.length);
    for (let i = 0; i < logSalts.length; i++) {
      const off = 28 + i * 32;
      writeU64LE(req, off, logSalts[i].seq);
      req.set(logSalts[i].salt, off + 8);
    }
    req.set(unsealedSlot64k, 28 + logSalts.length * 32);
    this._ensureOut(65536);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_manifest_seal', () =>
        this._exports.adm_seal_manifest_seal(
          krHandle,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc !== 65536n) {
        throw mapSealError(rc, 'adm_seal_manifest_seal');
      }
      return this._readOutAndZero(65536);
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  selectAndOpenManifest(krHandle, minGen, slot0, slot1) {
    this._checkLive();
    const minGenBig = validateSealU60(minGen ?? 0n, 'minGeneration');
    const s0 = slot0 ?? new Uint8Array(0);
    const s1 = slot1 ?? new Uint8Array(0);
    const reqLen = 8 + s0.byteLength + s1.byteLength;
    const req = new Uint8Array(reqLen);
    writeU32LE(req, 0, s0.byteLength);
    writeU32LE(req, 4, s1.byteLength);
    req.set(s0, 8);
    req.set(s1, 8 + s0.byteLength);
    this._ensureOut(40 + 16 * 48 + 65536);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_manifest_select_open', () =>
        this._exports.adm_seal_manifest_select_open(
          krHandle,
          minGenBig,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc < 40n + 65536n) {
        throw mapSealError(rc, 'adm_seal_manifest_select_open');
      }
      const out = this._readOutAndZero(Number(rc));
      const selectedSlot = Number(readU64LE(out, 0));
      const generation = readU64LE(out, 8);
      const cutLsn = readU64LE(out, 16);
      const durableFrontier = readU64LE(out, 24);
      const numLogs = Number(readU64LE(out, 32));
      const logs = [];
      for (let i = 0; i < numLogs; i++) {
        const off = 40 + i * 48;
        logs.push({
          seq: readU64LE(out, off),
          salt: out.slice(off + 8, off + 32),
          firstLsn: readU64LE(out, off + 32),
          replayEndLsn: readU64LE(out, off + 40),
        });
      }
      const unsealedSlot = out.slice(40 + numLogs * 48, 40 + numLogs * 48 + 65536);
      out.fill(0);
      return { selectedSlot, generation, cutLsn, durableFrontier, logs, unsealedSlot };
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  sealSegment(krHandle, segKind, fname, salt24, rawAdms, chunkSize = 65536) {
    this._checkLive();
    const sk = validateSealU60(segKind, 'segKind');
    const fnameBytes = new TextEncoder().encode(fname);
    const reqLen = 32 + fnameBytes.byteLength + rawAdms.byteLength;
    const req = new Uint8Array(reqLen);
    req.set(salt24, 0);
    writeU32LE(req, 24, chunkSize);
    writeU32LE(req, 28, fnameBytes.byteLength);
    req.set(fnameBytes, 32);
    req.set(rawAdms, 32 + fnameBytes.byteLength);
    this._ensureOut(rawAdms.byteLength + 262244 + 1024);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_segment_seal', () =>
        this._exports.adm_seal_segment_seal(
          krHandle,
          sk,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_segment_seal');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  openSegment(krHandle, expectedKind, fname, sealedBytes) {
    this._checkLive();
    const ek = validateSealU60(expectedKind, 'expectedKind');
    const fnameBytes = new TextEncoder().encode(fname);
    const reqLen = 4 + fnameBytes.byteLength + sealedBytes.byteLength;
    const req = new Uint8Array(reqLen);
    writeU32LE(req, 0, fnameBytes.byteLength);
    req.set(fnameBytes, 4);
    req.set(sealedBytes, 4 + fnameBytes.byteLength);
    this._ensureOut(Math.max(1024, sealedBytes.byteLength));
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_segment_open', () =>
        this._exports.adm_seal_segment_open(
          krHandle,
          ek,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_segment_open');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  sealLogHeader(krHandle, logSeq, firstLsn, salt24) {
    this._checkLive();
    const seqBig = validateSealU60(logSeq, 'logSeq');
    const firstBig = validateSealU60(firstLsn, 'firstLsn');
    this._ensureOut(100);
    let rc = 0n;
    try {
      const ptr = this._writeIn(salt24, 0);
      rc = this._callExport('adm_seal_log_header_seal', () =>
        this._exports.adm_seal_log_header_seal(
          krHandle,
          seqBig,
          firstBig,
          ptr,
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc !== 100n) {
        throw mapSealError(rc, 'adm_seal_log_header_seal');
      }
      return this._readOutAndZero(100);
    } finally {
      this._zeroIn(24);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  openLogHeader(krHandle, rawBytes) {
    this._checkLive();
    this._ensureOut(40);
    let rc = 0n;
    try {
      const ptr = this._writeIn(rawBytes, 0);
      rc = this._callExport('adm_seal_log_header_open', () =>
        this._exports.adm_seal_log_header_open(
          krHandle,
          ptr,
          BigInt(rawBytes.byteLength),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc !== 40n) {
        throw mapSealError(rc, 'adm_seal_log_header_open');
      }
      const out = this._readOutAndZero(40);
      const res = {
        logSeq: readU64LE(out, 0),
        firstLsn: readU64LE(out, 8),
        salt: out.slice(16, 40),
      };
      out.fill(0);
      return res;
    } finally {
      this._zeroIn(rawBytes.byteLength);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  sealLogFrame(krHandle, logSeq, salt24, fileOffset, lsn, opcode, payload) {
    this._checkLive();
    const seqBig = validateSealU60(logSeq, 'logSeq');
    const offBig = validateSealU60(fileOffset, 'fileOffset');
    const lsnBig = validateSealU60(lsn, 'lsn');
    const reqLen = 52 + payload.byteLength;
    const req = new Uint8Array(reqLen);
    writeU64LE(req, 0, seqBig);
    req.set(salt24, 8);
    writeU64LE(req, 32, offBig);
    writeU64LE(req, 40, lsnBig);
    writeU32LE(req, 48, opcode);
    req.set(payload, 52);
    this._ensureOut(payload.byteLength + 64);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_log_frame_seal', () =>
        this._exports.adm_seal_log_frame_seal(
          krHandle,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_log_frame_seal');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  unsealLog(krHandle, logSeq, salt24, firstLsn, cutLsn, reqLsn, endLsn, endRecorded, maxFrames, rawBytes) {
    this._checkLive();
    const seqBig = validateSealU60(logSeq, 'logSeq');
    const reqLen = 72 + rawBytes.byteLength;
    const req = new Uint8Array(reqLen);
    writeU64LE(req, 0, seqBig);
    req.set(salt24, 8);
    writeU64LE(req, 32, firstLsn);
    writeU64LE(req, 40, cutLsn);
    writeU64LE(req, 48, reqLsn);
    writeU64LE(req, 56, endLsn < 0n ? 0n : endLsn + 1n);
    writeU32LE(req, 64, endRecorded ? 1 : 0);
    writeU32LE(req, 68, maxFrames);
    req.set(rawBytes, 72);
    this._ensureOut(rawBytes.byteLength + 4096);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_log_unseal', () =>
        this._exports.adm_seal_log_unseal(
          krHandle,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_log_unseal');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  /** Strict sealed suspect check for higher unlisted logs (Opus M3 / Sol #10). */
  checkHigherUnlistedLog(krHandle, expectedSeq, rawBytes) {
    this._checkLive();
    const seqBig = validateSealU60(expectedSeq, 'expectedSeq');
    const reqLen = 72 + rawBytes.byteLength;
    const req = new Uint8Array(reqLen);
    writeU64LE(req, 0, seqBig);
    req.fill(1, 8, 32);
    writeU64LE(req, 32, 1n);
    writeU32LE(req, 64, 2); /* end_rec = 2: strict unlisted-log check */
    req.set(rawBytes, 72);
    this._ensureOut(64);
    let rc = 0n;
    try {
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_log_unseal(suspect)', () =>
        this._exports.adm_seal_log_unseal(
          krHandle,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc !== 36n) {
        throw mapSealError(rc, 'adm_seal_log_unseal(suspect)');
      }
      return this._readOutAndZero(36);
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  sealSync(krHandle, direction, salt24, rawAdmc) {
    this._checkLive();
    const dirBig = validateSealU60(direction, 'direction');
    if (!(salt24 instanceof Uint8Array) || salt24.byteLength !== 24) {
      throw new AlienDBError('bad-argument', 'sealSync: salt24 must be 24-byte Uint8Array');
    }
    if (!(rawAdmc instanceof Uint8Array) || rawAdmc.byteLength > 3669952) {
      throw new AlienDBError('bad-argument', 'sealSync: rawAdmc must be Uint8Array <= 3669952 bytes');
    }
    const reqLen = 24 + rawAdmc.byteLength;
    const req = new Uint8Array(reqLen);
    req.set(salt24, 0);
    req.set(rawAdmc, 24);
    let rc = 0n;
    try {
      this._ensureOut(rawAdmc.byteLength + 128);
      const ptr = this._writeIn(req, 0);
      rc = this._callExport('adm_seal_sync_seal', () =>
        this._exports.adm_seal_sync_seal(
          krHandle,
          dirBig,
          ptr,
          BigInt(reqLen),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_sync_seal');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      req.fill(0);
      this._zeroIn(reqLen);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  openSync(krHandle, expectedDir, sealedEnv) {
    this._checkLive();
    const dirBig = validateSealU60(expectedDir, 'expectedDir');
    if (!(sealedEnv instanceof Uint8Array) || sealedEnv.byteLength > 3670016) {
      throw new AlienDBError('bad-argument', 'openSync: sealedEnv must be Uint8Array <= 3670016 bytes');
    }
    this._ensureOut(Math.max(1024, sealedEnv.byteLength));
    let rc = 0n;
    try {
      const ptr = this._writeIn(sealedEnv, 0);
      rc = this._callExport('adm_seal_sync_open', () =>
        this._exports.adm_seal_sync_open(
          krHandle,
          dirBig,
          ptr,
          BigInt(sealedEnv.byteLength),
          this._outPtr,
          BigInt(this._outCap),
        ),
      );
      if (rc <= 0n) {
        throw mapSealError(rc, 'adm_seal_sync_open');
      }
      return this._readOutAndZero(Number(rc));
    } finally {
      this._zeroIn(sealedEnv.byteLength);
      if (rc > 0n) this._zeroOut(Number(rc));
    }
  }

  dispose() {
    if (this._disposed) return;
    this._disposed = true;
    const e = this._exports;
    if (e) {
      try {
        new Uint8Array(e.memory.buffer, this._inPtr, this._inCap).fill(0);
        new Uint8Array(e.memory.buffer, this._outPtr, this._outCap).fill(0);
      } catch {
        // Ignore memory zero errors on teardown
      }
      if (!this._trapped) {
        try {
          e.alien_wasm_free(this._outPtr);
        } catch {
          // Ignore
        }
        try {
          e.alien_wasm_free(this._inPtr);
        } catch {
          // Ignore
        }
      }
    }
    this._instance = null;
    this._exports = null;
  }
}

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

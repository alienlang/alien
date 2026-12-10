/**
 * Alien Mobile Media Web / Wasm32 SDK (Wave 11).
 *
 * - Zero host imports verified on WebAssembly.Module.imports(mod).
 * - Exact 20-export (decode-only) or 22-export (full) allowlist verified.
 * - Calls alien_lib_init() once at startup.
 * - Pre-allocates fixed 16 MiB input + 16 MiB output + metadata exchange buffers once via alien_wasm_alloc.
 * - Normalizes all i32 pointers with >>> 0 and reacquires views over exports.memory.buffer after every Wasm call.
 * - Poisons and discards the Wasm instance on BOTH WebAssembly.RuntimeError AND any 0 trap sentinel return.
 */

export const AMM_OK = 0;
export const AMM_ERR_INVALID_ARG = 1;
export const AMM_ERR_UNSUPPORTED_FORMAT = 2;
export const AMM_ERR_LIMIT_EXCEEDED = 3;
export const AMM_ERR_CORRUPT_INPUT = 4;
export const AMM_ERR_OOM = 5;
export const AMM_ERR_ENCODE_FAILED = 6;
export const AMM_ERR_PROFILE_DISABLED = 7;
export const AMM_ERR_TRAPPED = 8;
export const AMM_ERR_SHUTDOWN = 9;

export const AMM_PIX_GRAY8 = 1;
export const AMM_PIX_RGB8 = 2;
export const AMM_PIX_RGBA8 = 3;

export const AMM_FMT_PNG = 1;
export const AMM_FMT_WEBP_LL = 2;
export const AMM_FMT_WEBP_VP8 = 3;
export const AMM_FMT_JPEG = 4;

export const WASM_EXCHANGE_IN_BYTES = 16 * 1024 * 1024;
export const WASM_EXCHANGE_OUT_BYTES = 16 * 1024 * 1024;

export const RUNTIME_EXPORTS = Object.freeze([
  'memory',
  'alien_wasm_alloc',
  'alien_wasm_free',
  'alien_wasm_reset',
  'alien_abi_version',
  'alien_last_error',
  'alien_wasm_gc_stress',
  'alien_wasm_gc_stress_count',
  'alien_out_ptr',
  'alien_out_len',
  'alien_out_reset',
  'alien_exit_code',
  'alien_lib_init',
  'alien_lib_thread_detach',
  'alien_lib_shutdown',
]);

export const DECODE_EXPORTS = Object.freeze([
  ...RUNTIME_EXPORTS,
  'amm_profile_level',
  'amm_wasm_exif_orient',
  'amm_wasm_decode',
  'amm_wasm_last_error_len',
  'amm_wasm_last_error_copy',
]);

export const FULL_EXPORTS = Object.freeze([
  ...DECODE_EXPORTS,
  'amm_wasm_encode',
  'amm_wasm_camera_grade',
]);

export class AlienMediaError extends Error {
  /**
   * @param {number} code
   * @param {string} message
   */
  constructor(code, message) {
    super(message || `AlienMediaError(${code})`);
    this.name = 'AlienMediaError';
    this.code = code;
  }
}

export function defaultWasmLimits() {
  return {
    maxWidth: 2048,
    maxHeight: 2048,
    maxPixels: 4_194_304,
    maxBytes: 16_777_216,
    maxFrames: 16,
    maxInputBytes: 8_388_608,
    maxOutputBytes: 8_388_608,
    autoOrient: true,
  };
}

/**
 * Packs a limits object into the 56-byte (7x u64 LE) Wasm32 wire layout.
 * @param {Partial<ReturnType<typeof defaultWasmLimits>>} [limits]
 * @returns {Uint8Array}
 */
export function encodeWireLimits(limits = {}) {
  const eff = { ...defaultWasmLimits(), ...limits };
  const buf = new Uint8Array(56);
  const dv = new DataView(buf.buffer);
  dv.setBigUint64(0, BigInt(eff.maxWidth), true);
  dv.setBigUint64(8, BigInt(eff.maxHeight), true);
  dv.setBigUint64(16, BigInt(eff.maxPixels), true);
  dv.setBigUint64(24, BigInt(eff.maxBytes), true);
  dv.setBigUint64(32, BigInt(eff.maxFrames), true);
  dv.setBigUint64(40, BigInt(eff.maxInputBytes), true);
  dv.setUint32(48, eff.autoOrient ? 1 : 0, true);
  dv.setUint32(52, Number(eff.maxOutputBytes) >>> 0, true);
  return buf;
}

function verifyExactExports(mod, expectedProfile) {
  const actual = WebAssembly.Module.exports(mod).map((e) => e.name).sort();
  const decodeSet = [...DECODE_EXPORTS].sort();
  const fullSet = [...FULL_EXPORTS].sort();
  const matches = (target) =>
    actual.length === target.length && actual.every((name, idx) => name === target[idx]);

  if (expectedProfile === 0) {
    if (!matches(decodeSet)) {
      throw new AlienMediaError(
        AMM_ERR_INVALID_ARG,
        `decode wasm export allowlist mismatch (got ${actual.length}, expected ${decodeSet.length})`,
      );
    }
    return 0;
  }
  if (expectedProfile === 1) {
    if (!matches(fullSet)) {
      throw new AlienMediaError(
        AMM_ERR_INVALID_ARG,
        `full wasm export allowlist mismatch (got ${actual.length}, expected ${fullSet.length})`,
      );
    }
    return 1;
  }
  if (matches(decodeSet)) return 0;
  if (matches(fullSet)) return 1;
  throw new AlienMediaError(
    AMM_ERR_INVALID_ARG,
    `wasm export allowlist mismatch (got ${actual.length} exports; expected 20 decode or 22 full)`,
  );
}

const textDecoder = new TextDecoder('utf-8');

export class AlienMediaWasm {
  /**
   * @param {WebAssembly.Module | Uint8Array | ArrayBuffer} wasmSource
   * @param {{ expectedProfile?: 0 | 1, inCap?: number, outCap?: number }} [options]
   */
  constructor(wasmSource, options = {}) {
    const mod =
      wasmSource instanceof WebAssembly.Module
        ? wasmSource
        : new WebAssembly.Module(wasmSource);

    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) {
      throw new AlienMediaError(
        AMM_ERR_INVALID_ARG,
        `wasm module has ${imports.length} imports (expected 0)`,
      );
    }

    const expectedFromExports = verifyExactExports(mod, options.expectedProfile);

    const inst = new WebAssembly.Instance(mod, {});
    const e = inst.exports;
    const initRc = e.alien_lib_init();
    if (initRc !== 0 && initRc !== 0n) {
      throw new AlienMediaError(AMM_ERR_TRAPPED, `alien_lib_init failed with ${initRc}`);
    }

    const profileLevel = Number(e.amm_profile_level());
    if (profileLevel !== expectedFromExports) {
      throw new AlienMediaError(
        AMM_ERR_INVALID_ARG,
        `amm_profile_level (${profileLevel}) does not match export profile (${expectedFromExports})`,
      );
    }

    const inCap = options.inCap ?? WASM_EXCHANGE_IN_BYTES;
    const outCap = options.outCap ?? WASM_EXCHANGE_OUT_BYTES;
    const inPtr = Number(e.alien_wasm_alloc(inCap)) >>> 0;
    const outPtr = Number(e.alien_wasm_alloc(outCap)) >>> 0;
    const limPtr = Number(e.alien_wasm_alloc(56)) >>> 0;
    const metaPtr = Number(e.alien_wasm_alloc(24)) >>> 0;
    const errPtr = Number(e.alien_wasm_alloc(512)) >>> 0;

    if (!inPtr || !outPtr || !limPtr || !metaPtr || !errPtr) {
      throw new AlienMediaError(AMM_ERR_OOM, 'failed to allocate Wasm32 exchange buffers');
    }

    this._instance = inst;
    this._exports = e;
    this._profileLevel = profileLevel;
    this._inPtr = inPtr;
    this._inCap = inCap;
    this._outPtr = outPtr;
    this._outCap = outCap;
    this._limPtr = limPtr;
    this._metaPtr = metaPtr;
    this._errPtr = errPtr;
    this._trapped = false;
    this._disposed = false;
  }

  get profileLevel() {
    return this._profileLevel;
  }

  get trapped() {
    return this._trapped;
  }

  get disposed() {
    return this._disposed;
  }

  get memoryByteLength() {
    return this._exports ? this._exports.memory.buffer.byteLength : 0;
  }

  _ensureAlive() {
    if (this._trapped) {
      throw new AlienMediaError(AMM_ERR_TRAPPED, 'amm: Wasm instance is trapped and discarded');
    }
    if (this._disposed || !this._exports) {
      throw new AlienMediaError(AMM_ERR_SHUTDOWN, 'amm: Wasm instance is disposed');
    }
  }

  _poison(reason) {
    this._trapped = true;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    throw new AlienMediaError(AMM_ERR_TRAPPED, reason);
  }

  _readLastError() {
    const e = this._exports;
    if (!e) return '';
    const elen = Number(e.amm_wasm_last_error_len());
    if (elen <= 0) return '';
    const cap = Math.min(elen, 512);
    const copied = Number(e.amm_wasm_last_error_copy(this._errPtr, BigInt(cap)));
    if (copied <= 0) return '';
    const view = new Uint8Array(e.memory.buffer, this._errPtr, copied);
    return textDecoder.decode(view);
  }

  _callGuarded(fn) {
    this._ensureAlive();
    let rc;
    try {
      rc = fn(this._exports);
    } catch (err) {
      if (err instanceof WebAssembly.RuntimeError) {
        this._poison(`amm: WebAssembly.RuntimeError: ${err.message}`);
      }
      throw err;
    }
    if (rc === 0n || rc === 0) {
      this._poison('amm: export-c returned 0 trap sentinel');
    }
    return rc;
  }

  /**
   * @param {Uint8Array} data
   * @returns {number} orientation 1..8
   */
  exifOrientation(data) {
    this._ensureAlive();
    if (!(data instanceof Uint8Array) || data.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: data must be non-empty Uint8Array');
    }
    if (data.byteLength > this._inCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: input exceeds exchange buffer');
    }
    new Uint8Array(this._exports.memory.buffer, this._inPtr, data.byteLength).set(data);
    const rc = Number(
      this._callGuarded((e) => e.amm_wasm_exif_orient(this._inPtr, BigInt(data.byteLength))),
    );
    if (rc < 0) {
      throw new AlienMediaError(-rc, this._readLastError());
    }
    return rc;
  }

  /**
   * @param {Uint8Array} data
   * @param {Partial<ReturnType<typeof defaultWasmLimits>>} [limits]
   */
  decode(data, limits) {
    this._ensureAlive();
    if (!(data instanceof Uint8Array) || data.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: data must be non-empty Uint8Array');
    }
    if (data.byteLength > this._inCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: input exceeds exchange buffer');
    }
    const wireLim = encodeWireLimits(limits);
    const mem = new Uint8Array(this._exports.memory.buffer);
    mem.set(data, this._inPtr);
    mem.set(wireLim, this._limPtr);

    const rc = Number(
      this._callGuarded((e) =>
        e.amm_wasm_decode(
          this._inPtr,
          BigInt(data.byteLength),
          this._limPtr,
          this._outPtr,
          BigInt(this._outCap),
          this._metaPtr,
        ),
      ),
    );
    if (rc < 0) {
      throw new AlienMediaError(-rc, this._readLastError());
    }

    // Reacquire views over exports.memory.buffer AFTER the Wasm call (handles memory.grow).
    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 24);
    const width = dv.getUint32(0, true);
    const height = dv.getUint32(4, true);
    const channels = dv.getUint32(8, true);
    const pixelFormat = dv.getUint32(12, true);
    const oriWord = dv.getUint32(16, true);
    const outLen = dv.getUint32(20, true);
    const pixels = new Uint8Array(this._exports.memory.buffer, this._outPtr, outLen).slice();

    return {
      pixels,
      width,
      height,
      channels,
      pixelFormat,
      orientation: oriWord & 0xff,
      orientationApplied: ((oriWord >>> 8) & 0xff) !== 0,
    };
  }

  /**
   * @param {Uint8Array} pixels
   * @param {number} width
   * @param {number} height
   * @param {number} pixelFormat
   * @param {number} dstFormat
   * @param {number} [quality=75]
   * @param {Partial<ReturnType<typeof defaultWasmLimits>>} [limits]
   * @returns {Uint8Array}
   */
  encode(pixels, width, height, pixelFormat, dstFormat, quality = 75, limits) {
    this._ensureAlive();
    if (this._profileLevel < 1) {
      throw new AlienMediaError(AMM_ERR_PROFILE_DISABLED, 'amm: encode requires full profile');
    }
    if (!(pixels instanceof Uint8Array) || pixels.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: pixels must be non-empty Uint8Array');
    }
    if (pixels.byteLength > this._inCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: pixels exceed exchange buffer');
    }
    const wireLim = encodeWireLimits(limits);
    const mem = new Uint8Array(this._exports.memory.buffer);
    mem.set(pixels, this._inPtr);
    mem.set(wireLim, this._limPtr);

    const rc = Number(
      this._callGuarded((e) =>
        e.amm_wasm_encode(
          this._inPtr,
          BigInt(pixels.byteLength),
          BigInt(width),
          BigInt(height),
          BigInt(pixelFormat),
          BigInt(dstFormat),
          BigInt(quality),
          this._limPtr,
          this._outPtr,
          BigInt(this._outCap),
          this._metaPtr,
        ),
      ),
    );
    if (rc < 0) {
      throw new AlienMediaError(-rc, this._readLastError());
    }

    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 24);
    const outLen = dv.getUint32(20, true);
    return new Uint8Array(this._exports.memory.buffer, this._outPtr, outLen).slice();
  }

  /**
   * @param {Uint8Array} nv21
   * @param {number} srcW
   * @param {number} srcH
   * @param {number} yStride
   * @param {number} uvStride
   * @param {number} dstW
   * @param {number} dstH
   * @param {number} presetId
   * @param {number} frameSeed
   * @returns {Uint8Array}
   */
  cameraGrade(nv21, srcW, srcH, yStride, uvStride, dstW, dstH, presetId, frameSeed) {
    this._ensureAlive();
    if (this._profileLevel < 1) {
      throw new AlienMediaError(AMM_ERR_PROFILE_DISABLED, 'amm: cameraGrade requires full profile');
    }
    if (!(nv21 instanceof Uint8Array) || nv21.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: nv21 must be non-empty Uint8Array');
    }
    if (nv21.byteLength > this._inCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: nv21 exceeds exchange buffer');
    }
    new Uint8Array(this._exports.memory.buffer, this._inPtr, nv21.byteLength).set(nv21);
    const dstBytes = dstW * dstH * 4;
    if (dstBytes > this._outCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: RGBA output exceeds exchange buffer');
    }

    const rc = Number(
      this._callGuarded((e) =>
        e.amm_wasm_camera_grade(
          this._inPtr,
          BigInt(nv21.byteLength),
          BigInt(srcW),
          BigInt(srcH),
          BigInt(yStride),
          BigInt(uvStride),
          BigInt(dstW),
          BigInt(dstH),
          BigInt(presetId),
          BigInt(frameSeed),
          this._outPtr,
          BigInt(this._outCap),
        ),
      ),
    );
    if (rc < 0) {
      throw new AlienMediaError(-rc, this._readLastError());
    }
    return new Uint8Array(this._exports.memory.buffer, this._outPtr, dstBytes).slice();
  }

  dispose() {
    if (this._disposed) return;
    const e = this._exports;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    if (e && !this._trapped) {
      try {
        e.alien_wasm_free(this._errPtr);
        e.alien_wasm_free(this._metaPtr);
        e.alien_wasm_free(this._limPtr);
        e.alien_wasm_free(this._outPtr);
        e.alien_wasm_free(this._inPtr);
        e.alien_lib_shutdown();
      } catch {
        // Best-effort cleanup on dispose.
      }
    }
  }
}

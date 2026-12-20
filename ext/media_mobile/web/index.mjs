/**
 * Alien Mobile Media Web / Wasm32 SDK (razor-thin JS/Wasm32 boundary shim).
 *
 * Enforces 0 host imports, exact 22/27/28 export allowlists with kind checks,
 * pre-allocated exchange buffers, post-call memory.buffer view reacquisition,
 * and fail-closed instance poisoning on traps or 0/-8 sentinels.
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
export const AMM_FMT_GIF = 5;
export const AMM_FMT_BMP = 6;
export const AMM_FMT_WEBP_ANIM = 7;

export const WASM_EXCHANGE_IN_BYTES = 16 * 1024 * 1024;
export const WASM_EXCHANGE_OUT_BYTES = 16 * 1024 * 1024;
export const WASM_EXCHANGE_MAX_BYTES = 64 * 1024 * 1024;

const U32_MAX = 0xffffffff;
const U60_MAX = (1n << 60n) - 1n;
const textDecoder = new TextDecoder('utf-8');

export const RUNTIME_EXPORTS = Object.freeze([
  'memory', 'alien_wasm_alloc', 'alien_wasm_free', 'alien_wasm_reset',
  'alien_abi_version', 'alien_last_error', 'alien_wasm_gc_stress',
  'alien_wasm_gc_stress_count', 'alien_out_ptr', 'alien_out_len',
  'alien_out_reset', 'alien_exit_code', 'alien_lib_init',
  'alien_lib_thread_detach', 'alien_lib_thread_trim', 'alien_lib_shutdown',
  'alien_gc_stats',
]);

export const DECODE_EXPORTS = Object.freeze([
  ...RUNTIME_EXPORTS, 'amm_profile_level', 'amm_wasm_exif_orient',
  'amm_wasm_decode', 'amm_wasm_last_error_len', 'amm_wasm_last_error_copy',
]);

export const FULL_W12_EXPORTS = Object.freeze([
  ...DECODE_EXPORTS, 'amm_wasm_encode', 'amm_wasm_camera_grade',
  'amm_wasm_probe', 'amm_wasm_decode_region', 'amm_wasm_extract_meta',
]);

export const FULL_EXPORTS = Object.freeze([
  ...FULL_W12_EXPORTS, 'amm_wasm_decode_thumbnail',
]);

export class AlienMediaError extends Error {
  constructor(code, message) {
    super(message || `AlienMediaError(${code})`);
    this.name = 'AlienMediaError';
    this.code = code;
  }
}

function validateU32(val, min, max, name) {
  if (typeof val === 'number') {
    if (!Number.isSafeInteger(val) || val < min || val > max) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, ${max}]`);
    }
    return val;
  }
  if (typeof val === 'bigint') {
    if (val < BigInt(min) || val > BigInt(max)) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, ${max}]`);
    }
    return Number(val);
  }
  throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} must be an integer`);
}

function validateU60(val, min, name) {
  if (typeof val === 'number') {
    if (!Number.isSafeInteger(val) || val < min) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, 2^60-1]`);
    }
    return BigInt(val);
  }
  if (typeof val === 'bigint') {
    if (val < BigInt(min) || val > U60_MAX) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, 2^60-1]`);
    }
    return val;
  }
  throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${name} must be an integer or bigint`);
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

export function encodeWireLimits(limits = {}) {
  if (limits === null || typeof limits !== 'object') {
    throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: limits must be an object');
  }
  const eff = { ...defaultWasmLimits(), ...limits };
  const mw = validateU32(eff.maxWidth, 0, U32_MAX, 'maxWidth');
  const mh = validateU32(eff.maxHeight, 0, U32_MAX, 'maxHeight');
  const mpx = validateU60(eff.maxPixels, 0, 'maxPixels');
  const mb = validateU60(eff.maxBytes, 0, 'maxBytes');
  const mfr = validateU32(eff.maxFrames, 0, U32_MAX, 'maxFrames');
  const minb = validateU32(eff.maxInputBytes, 0, U32_MAX, 'maxInputBytes');
  const moutb = validateU32(eff.maxOutputBytes, 0, U32_MAX, 'maxOutputBytes');
  if (typeof eff.autoOrient !== 'boolean') {
    throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: autoOrient must be a boolean');
  }
  const buf = new Uint8Array(56);
  const dv = new DataView(buf.buffer);
  dv.setBigUint64(0, BigInt(mw), true);
  dv.setBigUint64(8, BigInt(mh), true);
  dv.setBigUint64(16, mpx, true);
  dv.setBigUint64(24, mb, true);
  dv.setBigUint64(32, BigInt(mfr), true);
  dv.setBigUint64(40, BigInt(minb), true);
  dv.setUint32(48, eff.autoOrient ? 1 : 0, true);
  dv.setUint32(52, moutb, true);
  return buf;
}

const DECODE_EXPORT_SET = new Set(DECODE_EXPORTS);
const FULL_W12_EXPORT_SET = new Set(FULL_W12_EXPORTS);
const FULL_EXPORT_SET = new Set(FULL_EXPORTS);

function matchesExactExports(exps, targetSet) {
  if (exps.length !== targetSet.size) return false;
  const seen = new Set();
  for (let i = 0; i < exps.length; i++) {
    const exp = exps[i];
    if (exp.kind !== (exp.name === 'memory' ? 'memory' : 'function') || !targetSet.has(exp.name) || seen.has(exp.name)) {
      return false;
    }
    seen.add(exp.name);
  }
  return seen.size === targetSet.size;
}

function verifyExactExports(mod, expectedProfile) {
  const exps = WebAssembly.Module.exports(mod);
  const isDec = matchesExactExports(exps, DECODE_EXPORT_SET);
  const isFull = matchesExactExports(exps, FULL_EXPORT_SET) || matchesExactExports(exps, FULL_W12_EXPORT_SET);
  if (expectedProfile === 0) {
    if (!isDec) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `decode wasm export allowlist mismatch (got ${exps.length}, expected ${DECODE_EXPORT_SET.size})`);
    }
    return 0;
  }
  if (expectedProfile === 1) {
    if (!isFull) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `full wasm export allowlist mismatch (got ${exps.length}, expected ${FULL_W12_EXPORT_SET.size} or ${FULL_EXPORT_SET.size})`);
    }
    return 1;
  }
  if (isDec) return 0;
  if (isFull) return 1;
  throw new AlienMediaError(
    AMM_ERR_INVALID_ARG,
    `wasm export allowlist mismatch (got ${exps.length} exports; expected ${DECODE_EXPORT_SET.size} decode, ${FULL_W12_EXPORT_SET.size} W12 full, or ${FULL_EXPORT_SET.size} W13 full)`,
  );
}

export class AlienMediaWasm {
  constructor(wasmSource, options = {}) {
    if (options === null || typeof options !== 'object') {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: options must be an object');
    }
    const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `wasm module has ${imports.length} imports (expected 0)`);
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
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm_profile_level (${profileLevel}) does not match export profile (${expectedFromExports})`);
    }

    const inCap = validateU32(options.inCap ?? WASM_EXCHANGE_IN_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'inCap');
    const outCap = validateU32(options.outCap ?? WASM_EXCHANGE_OUT_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'outCap');
    const inPtr = Number(e.alien_wasm_alloc(inCap)) >>> 0;
    const outPtr = Number(e.alien_wasm_alloc(outCap)) >>> 0;
    const limPtr = Number(e.alien_wasm_alloc(56)) >>> 0;
    const metaPtr = Number(e.alien_wasm_alloc(32)) >>> 0;
    const errPtr = Number(e.alien_wasm_alloc(512)) >>> 0;
    if (!inPtr || !outPtr || !limPtr || !metaPtr || !errPtr) {
      throw new AlienMediaError(AMM_ERR_OOM, 'failed to allocate Wasm32 exchange buffers');
    }
    const memLen = e.memory.buffer.byteLength;
    if (inPtr + inCap > memLen || outPtr + outCap > memLen || limPtr + 56 > memLen || metaPtr + 32 > memLen || errPtr + 512 > memLen) {
      throw new AlienMediaError(AMM_ERR_TRAPPED, 'Wasm32 exchange buffers exceed linear memory');
    }

    this._instance = inst;
    this._exports = e;
    this._profileLevel = profileLevel;
    this._hasThumbnail = typeof e.amm_wasm_decode_thumbnail === 'function';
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

  get profileLevel() { return this._profileLevel; }
  get trapped() { return this._trapped; }
  get disposed() { return this._disposed; }
  get memoryByteLength() { return this._exports ? this._exports.memory.buffer.byteLength : 0; }

  _ensureAlive() {
    if (this._trapped) throw new AlienMediaError(AMM_ERR_TRAPPED, 'amm: Wasm instance is trapped and discarded');
    if (this._disposed || !this._exports) throw new AlienMediaError(AMM_ERR_SHUTDOWN, 'amm: Wasm instance is disposed');
  }

  _requireFull(op, needThumb = false) {
    this._ensureAlive();
    if (this._profileLevel < 1 || (needThumb && !this._hasThumbnail)) {
      throw new AlienMediaError(AMM_ERR_PROFILE_DISABLED, `amm: ${op} requires ${needThumb ? 'W13 ' : ''}full profile`);
    }
  }

  _poison(reason) {
    this._trapped = true;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    throw new AlienMediaError(AMM_ERR_TRAPPED, reason);
  }

  _checkSpan(ptr, byteLen, label) {
    const e = this._exports;
    if (!e || ptr + byteLen > e.memory.buffer.byteLength) {
      this._poison(`amm: Wasm32 ${label} span exceeds linear memory`);
    }
  }

  _checkErrCode(rc, label) {
    if (!Number.isSafeInteger(rc) || rc < -9 || rc === -AMM_ERR_TRAPPED || rc === -AMM_ERR_SHUTDOWN) {
      this._poison(`amm: ${label} returned invalid status ${rc}`);
    }
    if (rc < 0) throw new AlienMediaError(-rc, this._readLastError());
  }

  _readLastError() {
    const e = this._exports;
    if (!e) return '';
    let elen;
    try { elen = Number(e.amm_wasm_last_error_len()); }
    catch (err) { this._poison(`amm: amm_wasm_last_error_len threw: ${err?.message ?? String(err)}`); }
    if (!Number.isSafeInteger(elen) || elen < 0) {
      this._poison(`amm: amm_wasm_last_error_len returned invalid length ${elen}`);
    }
    if (elen === 0) return '';
    const cap = Math.min(elen, 512);
    let copiedRaw;
    try { copiedRaw = e.amm_wasm_last_error_copy(this._errPtr, BigInt(cap)); }
    catch (err) { this._poison(`amm: amm_wasm_last_error_copy threw: ${err?.message ?? String(err)}`); }
    if (copiedRaw === BigInt(-AMM_ERR_TRAPPED) || copiedRaw === -AMM_ERR_TRAPPED) {
      this._poison('amm: amm_wasm_last_error_copy returned -8 trap sentinel');
    }
    if (copiedRaw === 0n || copiedRaw === 0) {
      this._poison('amm: amm_wasm_last_error_copy returned 0 bytes for non-empty error');
    }
    const copied = Number(copiedRaw);
    if (!Number.isSafeInteger(copied) || copied < 0 || copied > cap) {
      this._poison(`amm: amm_wasm_last_error_copy returned invalid length ${copied}`);
    }
    this._checkSpan(this._errPtr, copied, 'error');
    return textDecoder.decode(new Uint8Array(e.memory.buffer, this._errPtr, copied));
  }

  _callGuarded(fn) {
    this._ensureAlive();
    let rc;
    try { rc = fn(this._exports); }
    catch (err) { this._poison(`amm: Wasm export threw ${err?.name ?? 'Error'}: ${err?.message ?? String(err)}`); }
    if (rc === 0n || rc === 0) this._poison('amm: export-c returned 0 trap sentinel');
    return rc;
  }

  _callExpect1(label, fn) {
    const rc = Number(this._callGuarded(fn));
    this._checkErrCode(rc, label);
    if (rc !== 1) this._poison(`amm: ${label} returned unexpected status ${rc}`);
  }

  _allocGuarded(nbytes) {
    this._ensureAlive();
    try { return Number(this._exports.alien_wasm_alloc(nbytes)) >>> 0; }
    catch (err) { this._poison(`amm: alien_wasm_alloc threw ${err?.name ?? 'Error'}: ${err?.message ?? String(err)}`); }
  }

  _validateInput(data, label = 'data', capMsg = 'input exceeds exchange buffer') {
    if (!(data instanceof Uint8Array) || data.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, `amm: ${label} must be non-empty Uint8Array`);
    }
    if (data.byteLength > this._inCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, `amm: ${capMsg}`);
    }
    return BigInt(data.byteLength);
  }

  _copyInput(data) {
    new Uint8Array(this._exports.memory.buffer, this._inPtr, data.byteLength).set(data);
  }

  _callWithSizeRetry(label, metaBytes, needOff, invokeFn, extractFn) {
    let usePtr = this._outPtr;
    let useCap = this._outCap;
    let tmpPtr = 0;
    let tmpCap = 0;
    try {
      let rc = Number(this._callGuarded((e) => invokeFn(e, usePtr, BigInt(useCap))));
      if (rc === -AMM_ERR_LIMIT_EXCEEDED) {
        this._checkSpan(this._metaPtr, metaBytes, `${label} size-discovery`);
        const need = new DataView(this._exports.memory.buffer, this._metaPtr, metaBytes).getUint32(needOff, true);
        if (need > useCap && need <= WASM_EXCHANGE_MAX_BYTES) {
          tmpPtr = this._allocGuarded(need);
          if (!tmpPtr) throw new AlienMediaError(AMM_ERR_OOM, `amm: failed to allocate ${label} buffer`);
          tmpCap = need;
          usePtr = tmpPtr;
          useCap = need;
          rc = Number(this._callGuarded((e) => invokeFn(e, usePtr, BigInt(useCap))));
        }
      }
      this._checkErrCode(rc, label);
      if (rc !== 1) this._poison(`amm: ${label} returned unexpected status ${rc}`);
      return extractFn(usePtr, useCap);
    } finally {
      if (tmpPtr && this._exports && !this._trapped) {
        this._exports.alien_wasm_free(tmpPtr, tmpCap);
      }
    }
  }

  _unpackMeta8Image(usePtr, useCap, label) {
    this._checkSpan(this._metaPtr, 32, `${label} metadata`);
    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 32);
    const outLen = dv.getUint32(24, true);
    if (outLen > useCap) this._poison(`amm: ${label} output length ${outLen} exceeds cap ${useCap}`);
    this._checkSpan(usePtr, outLen, `${label} output`);
    return {
      pixels: new Uint8Array(this._exports.memory.buffer, usePtr, outLen).slice(),
      width: dv.getUint32(0, true),
      height: dv.getUint32(4, true),
      channels: dv.getUint32(8, true),
      pixelFormat: dv.getUint32(12, true),
      orientation: dv.getUint32(16, true),
      orientationApplied: dv.getUint32(20, true) !== 0,
    };
  }

  exifOrientation(data) {
    this._ensureAlive();
    const inLenBig = this._validateInput(data);
    this._copyInput(data);
    const rc = Number(this._callGuarded((e) => e.amm_wasm_exif_orient(this._inPtr, inLenBig)));
    this._checkErrCode(rc, 'exifOrientation');
    if (rc < 1 || rc > 8) this._poison(`amm: exifOrientation returned out-of-range orientation ${rc}`);
    return rc;
  }

  decode(data, limits) {
    this._ensureAlive();
    const inLenBig = this._validateInput(data);
    const wireLim = encodeWireLimits(limits);
    this._ensureAlive();
    const mem = new Uint8Array(this._exports.memory.buffer);
    mem.set(data, this._inPtr);
    mem.set(wireLim, this._limPtr);
    this._callExpect1('decode', (e) =>
      e.amm_wasm_decode(this._inPtr, inLenBig, this._limPtr, this._outPtr, BigInt(this._outCap), this._metaPtr),
    );
    this._checkSpan(this._metaPtr, 24, 'decode metadata');
    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 24);
    const oriWord = dv.getUint32(16, true);
    const outLen = dv.getUint32(20, true);
    if (outLen > this._outCap) this._poison(`amm: decode output length ${outLen} exceeds exchange cap ${this._outCap}`);
    this._checkSpan(this._outPtr, outLen, 'decode output');
    return {
      pixels: new Uint8Array(this._exports.memory.buffer, this._outPtr, outLen).slice(),
      width: dv.getUint32(0, true),
      height: dv.getUint32(4, true),
      channels: dv.getUint32(8, true),
      pixelFormat: dv.getUint32(12, true),
      orientation: oriWord & 0xff,
      orientationApplied: ((oriWord >>> 8) & 0xff) !== 0,
    };
  }

  encode(pixels, width, height, pixelFormat, dstFormat, quality = 75, limits) {
    this._requireFull('encode');
    if (!(pixels instanceof Uint8Array) || pixels.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: pixels must be non-empty Uint8Array');
    }
    const w = validateU32(width, 1, U32_MAX, 'width');
    const h = validateU32(height, 1, U32_MAX, 'height');
    const pfmt = validateU32(pixelFormat, 1, U32_MAX, 'pixelFormat');
    const dfmt = validateU32(dstFormat, 1, U32_MAX, 'dstFormat');
    const q = validateU32(quality, 0, 100, 'quality');
    const pixLenBig = this._validateInput(pixels, 'pixels', 'pixels exceed exchange buffer');
    const wireLim = encodeWireLimits(limits);
    this._ensureAlive();
    const mem = new Uint8Array(this._exports.memory.buffer);
    mem.set(pixels, this._inPtr);
    mem.set(wireLim, this._limPtr);
    this._callExpect1('encode', (e) =>
      e.amm_wasm_encode(
        this._inPtr, pixLenBig, BigInt(w), BigInt(h), BigInt(pfmt), BigInt(dfmt), BigInt(q),
        this._limPtr, this._outPtr, BigInt(this._outCap), this._metaPtr,
      ),
    );
    this._checkSpan(this._metaPtr, 24, 'encode metadata');
    const outLen = new DataView(this._exports.memory.buffer, this._metaPtr, 24).getUint32(20, true);
    if (outLen > this._outCap) this._poison(`amm: encode output length ${outLen} exceeds exchange cap ${this._outCap}`);
    this._checkSpan(this._outPtr, outLen, 'encode output');
    return new Uint8Array(this._exports.memory.buffer, this._outPtr, outLen).slice();
  }

  cameraGrade(nv21, srcW, srcH, yStride, uvStride, dstW, dstH, presetId, frameSeed) {
    this._requireFull('cameraGrade');
    if (!(nv21 instanceof Uint8Array) || nv21.byteLength === 0) {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: nv21 must be non-empty Uint8Array');
    }
    const sw = validateU32(srcW, 1, 4096, 'srcW');
    const sh = validateU32(srcH, 1, 4096, 'srcH');
    const ys = validateU32(yStride, 1, 67108864, 'yStride');
    const uvs = validateU32(uvStride, 1, 67108864, 'uvStride');
    const dw = validateU32(dstW, 1, 4096, 'dstW');
    const dh = validateU32(dstH, 1, 4096, 'dstH');
    const pid = validateU32(presetId, 0, 5, 'presetId');
    const fseed = validateU32(frameSeed, 0, 2147483647, 'frameSeed');
    const nvLenBig = this._validateInput(nv21, 'nv21', 'nv21 exceeds exchange buffer');
    const dstBytes = dw * dh * 4;
    if (dstBytes > this._outCap) {
      throw new AlienMediaError(AMM_ERR_LIMIT_EXCEEDED, 'amm: RGBA output exceeds exchange buffer');
    }
    this._copyInput(nv21);
    this._callExpect1('cameraGrade', (e) =>
      e.amm_wasm_camera_grade(
        this._inPtr, nvLenBig, BigInt(sw), BigInt(sh), BigInt(ys), BigInt(uvs),
        BigInt(dw), BigInt(dh), BigInt(pid), BigInt(fseed), this._outPtr, BigInt(this._outCap),
      ),
    );
    this._checkSpan(this._outPtr, dstBytes, 'cameraGrade output');
    return new Uint8Array(this._exports.memory.buffer, this._outPtr, dstBytes).slice();
  }

  probe(data) {
    this._requireFull('probe');
    const inLenBig = this._validateInput(data);
    this._copyInput(data);
    this._callExpect1('probe', (e) => e.amm_wasm_probe(this._inPtr, inLenBig, this._metaPtr));
    this._checkSpan(this._metaPtr, 32, 'probe metadata');
    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 32);
    return {
      format: dv.getUint32(0, true),
      width: dv.getUint32(4, true),
      height: dv.getUint32(8, true),
      channels: dv.getUint32(12, true),
      bitDepth: dv.getUint32(16, true),
      interlaced: dv.getUint32(20, true) !== 0,
      progressive: dv.getUint32(24, true) !== 0,
      orientation: dv.getUint32(28, true),
    };
  }

  decodeRegion(data, rx, ry, rw, rh) {
    this._requireFull('decodeRegion');
    const inLenBig = this._validateInput(data);
    const rxBig = BigInt(validateU32(rx, 0, 32768, 'rx'));
    const ryBig = BigInt(validateU32(ry, 0, 32768, 'ry'));
    const rwBig = BigInt(validateU32(rw, 1, 32768, 'rw'));
    const rhBig = BigInt(validateU32(rh, 1, 32768, 'rh'));
    this._copyInput(data);
    return this._callWithSizeRetry(
      'decodeRegion', 32, 24,
      (e, p, cap) => e.amm_wasm_decode_region(this._inPtr, inLenBig, rxBig, ryBig, rwBig, rhBig, p, cap, this._metaPtr),
      (p, cap) => this._unpackMeta8Image(p, cap, 'decodeRegion'),
    );
  }

  decodeThumbnail(data, maxW, maxH, options = {}) {
    this._requireFull('decodeThumbnail', true);
    const inLenBig = this._validateInput(data);
    if (options === null || typeof options !== 'object') {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: options must be an object');
    }
    const rawAutoOrient = options.autoOrient;
    if (rawAutoOrient !== undefined && typeof rawAutoOrient !== 'boolean') {
      throw new AlienMediaError(AMM_ERR_INVALID_ARG, 'amm: autoOrient must be a boolean');
    }
    const mwBig = BigInt(validateU32(maxW, 1, 65535, 'maxW'));
    const mhBig = BigInt(validateU32(maxH, 1, 65535, 'maxH'));
    const flagsBig = (rawAutoOrient ?? true) ? 1n : 0n;
    this._ensureAlive();
    this._copyInput(data);
    return this._callWithSizeRetry(
      'decodeThumbnail', 32, 24,
      (e, p, cap) => e.amm_wasm_decode_thumbnail(this._inPtr, inLenBig, mwBig, mhBig, flagsBig, p, cap, this._metaPtr),
      (p, cap) => this._unpackMeta8Image(p, cap, 'decodeThumbnail'),
    );
  }

  extractMeta(data) {
    this._requireFull('extractMeta');
    const inLenBig = this._validateInput(data);
    this._copyInput(data);
    return this._callWithSizeRetry(
      'extractMeta', 16, 12,
      (e, p, cap) => e.amm_wasm_extract_meta(this._inPtr, inLenBig, p, cap, this._metaPtr),
      (usePtr, useCap) => {
        this._checkSpan(this._metaPtr, 16, 'extractMeta lengths');
        const dv = new DataView(this._exports.memory.buffer, this._metaPtr, 16);
        const iccLen = dv.getUint32(0, true);
        const exifLen = dv.getUint32(4, true);
        const xmpLen = dv.getUint32(8, true);
        const totalLen = dv.getUint32(12, true);
        if (iccLen + exifLen + xmpLen !== totalLen || totalLen > useCap) {
          this._poison(`amm: extractMeta inconsistent lengths (${iccLen}+${exifLen}+${xmpLen} vs ${totalLen})`);
        }
        this._checkSpan(usePtr, totalLen, 'extractMeta output');
        const mem = this._exports.memory.buffer;
        const icc = iccLen > 0 ? new Uint8Array(mem, usePtr, iccLen).slice() : null;
        const exif = exifLen > 0 ? new Uint8Array(mem, usePtr + iccLen, exifLen).slice() : null;
        const xmp = xmpLen > 0 ? new Uint8Array(mem, usePtr + iccLen + exifLen, xmpLen).slice() : null;
        return {
          icc, exif, xmp,
          hasIcc: iccLen > 0, hasExif: exifLen > 0, hasXmp: xmpLen > 0,
          totalBytes: totalLen,
          xmpText: xmp !== null ? textDecoder.decode(xmp) : null,
        };
      },
    );
  }

  dispose() {
    if (this._disposed) return;
    const e = this._exports;
    this._disposed = true;
    this._instance = null;
    this._exports = null;
    if (e && !this._trapped) {
      try {
        e.alien_wasm_free(this._errPtr, 512);
        e.alien_wasm_free(this._metaPtr, 32);
        e.alien_wasm_free(this._limPtr, 56);
        e.alien_wasm_free(this._outPtr, this._outCap);
        e.alien_wasm_free(this._inPtr, this._inCap);
        e.alien_lib_shutdown();
      } catch {
        // Best-effort cleanup on dispose.
      }
    }
  }
}

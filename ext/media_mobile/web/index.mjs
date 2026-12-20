/**
 * Alien Mobile Media Web / Wasm32 SDK (razor-thin JS/Wasm32 boundary shim).
 * Enforces 0 host imports, exact 22/27/28 export allowlists with kind checks,
 * pre-allocated exchange buffers, post-call memory.buffer view reacquisition,
 * and fail-closed instance poisoning on traps or 0/-8 sentinels.
 */

export const AMM_OK = 0, AMM_ERR_INVALID_ARG = 1, AMM_ERR_UNSUPPORTED_FORMAT = 2;
export const AMM_ERR_LIMIT_EXCEEDED = 3, AMM_ERR_CORRUPT_INPUT = 4, AMM_ERR_OOM = 5;
export const AMM_ERR_ENCODE_FAILED = 6, AMM_ERR_PROFILE_DISABLED = 7, AMM_ERR_TRAPPED = 8, AMM_ERR_SHUTDOWN = 9;

export const AMM_PIX_GRAY8 = 1, AMM_PIX_RGB8 = 2, AMM_PIX_RGBA8 = 3;
export const AMM_FMT_PNG = 1, AMM_FMT_WEBP_LL = 2, AMM_FMT_WEBP_VP8 = 3, AMM_FMT_JPEG = 4;
export const AMM_FMT_GIF = 5, AMM_FMT_BMP = 6, AMM_FMT_WEBP_ANIM = 7;

export const WASM_EXCHANGE_IN_BYTES = 16 * 1024 * 1024;
export const WASM_EXCHANGE_OUT_BYTES = 16 * 1024 * 1024;
export const WASM_EXCHANGE_MAX_BYTES = 64 * 1024 * 1024;

const U32_MAX = 0xffffffff;
const U60_MAX = (1n << 60n) - 1n;
const textDecoder = new TextDecoder('utf-8');
const typedProto = Object.getPrototypeOf(Uint8Array.prototype);
const u8ByteLength = Object.getOwnPropertyDescriptor(typedProto, 'byteLength').get;
const u8Tag = Object.getOwnPropertyDescriptor(typedProto, Symbol.toStringTag).get;

export const RUNTIME_EXPORTS = Object.freeze([
  'memory', 'alien_wasm_alloc', 'alien_wasm_free', 'alien_wasm_reset', 'alien_abi_version',
  'alien_last_error', 'alien_wasm_gc_stress', 'alien_wasm_gc_stress_count', 'alien_out_ptr',
  'alien_out_len', 'alien_out_reset', 'alien_exit_code', 'alien_lib_init',
  'alien_lib_thread_detach', 'alien_lib_thread_trim', 'alien_lib_shutdown', 'alien_gc_stats',
]);
export const DECODE_EXPORTS = Object.freeze([
  ...RUNTIME_EXPORTS, 'amm_profile_level', 'amm_wasm_exif_orient',
  'amm_wasm_decode', 'amm_wasm_last_error_len', 'amm_wasm_last_error_copy',
]);
export const FULL_W12_EXPORTS = Object.freeze([
  ...DECODE_EXPORTS, 'amm_wasm_encode', 'amm_wasm_camera_grade',
  'amm_wasm_probe', 'amm_wasm_decode_region', 'amm_wasm_extract_meta',
]);
export const FULL_EXPORTS = Object.freeze([...FULL_W12_EXPORTS, 'amm_wasm_decode_thumbnail']);

const DECODE_SET = new Set(DECODE_EXPORTS);
const FULL_W12_SET = new Set(FULL_W12_EXPORTS);
const FULL_SET = new Set(FULL_EXPORTS);

export class AlienMediaError extends Error {
  constructor(code, message) {
    super(message || `AlienMediaError(${code})`);
    this.name = 'AlienMediaError';
    this.code = code;
  }
}

const fail = (code, msg) => { throw new AlienMediaError(code, msg); };

function u8Len(data, label) {
  const n = u8Tag.call(data) === 'Uint8Array' ? u8ByteLength.call(data) : 0;
  if (!n) fail(AMM_ERR_INVALID_ARG, `amm: ${label} must be non-empty Uint8Array`);
  return n;
}

function checkInt(val, min, max, name, asBig = false) {
  const lim = asBig ? '2^60-1' : max;
  if (typeof val === 'number') {
    if (!Number.isSafeInteger(val) || val < min || (!asBig && val > max)) {
      fail(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, ${lim}]`);
    }
    return asBig ? BigInt(val) : val;
  }
  if (typeof val === 'bigint') {
    if (val < BigInt(min) || val > BigInt(max)) {
      fail(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, ${lim}]`);
    }
    return asBig ? val : Number(val);
  }
  fail(AMM_ERR_INVALID_ARG, `amm: ${name} must be an integer${asBig ? ' or bigint' : ''}`);
}

export function defaultWasmLimits() {
  return {
    maxWidth: 2048, maxHeight: 2048, maxPixels: 4_194_304, maxBytes: 16_777_216,
    maxFrames: 16, maxInputBytes: 8_388_608, maxOutputBytes: 8_388_608, autoOrient: true,
  };
}

export function encodeWireLimits(limits = {}) {
  if (limits === null || typeof limits !== 'object') fail(AMM_ERR_INVALID_ARG, 'amm: limits must be an object');
  const eff = { ...defaultWasmLimits(), ...limits };
  const u64s = [
    BigInt(checkInt(eff.maxWidth, 0, U32_MAX, 'maxWidth')),
    BigInt(checkInt(eff.maxHeight, 0, U32_MAX, 'maxHeight')),
    checkInt(eff.maxPixels, 0, U60_MAX, 'maxPixels', true),
    checkInt(eff.maxBytes, 0, U60_MAX, 'maxBytes', true),
    BigInt(checkInt(eff.maxFrames, 0, U32_MAX, 'maxFrames')),
    BigInt(checkInt(eff.maxInputBytes, 0, U32_MAX, 'maxInputBytes')),
  ];
  const moutb = checkInt(eff.maxOutputBytes, 0, U32_MAX, 'maxOutputBytes');
  if (typeof eff.autoOrient !== 'boolean') fail(AMM_ERR_INVALID_ARG, 'amm: autoOrient must be a boolean');
  const buf = new Uint8Array(56), dv = new DataView(buf.buffer);
  for (let i = 0; i < 6; i++) dv.setBigUint64(i * 8, u64s[i], true);
  dv.setUint32(48, eff.autoOrient ? 1 : 0, true);
  dv.setUint32(52, moutb, true);
  return buf;
}

function matchesExports(exps, target) {
  if (exps.length !== target.size) return false;
  const seen = new Set();
  for (const { name, kind } of exps) {
    if (kind !== (name === 'memory' ? 'memory' : 'function') || !target.has(name) || seen.has(name)) return false;
    seen.add(name);
  }
  return seen.size === target.size;
}

function verifyExactExports(mod, expectedProfile) {
  if (expectedProfile !== undefined && expectedProfile !== 0 && expectedProfile !== 1) {
    const got = typeof expectedProfile === 'number' ? expectedProfile : typeof expectedProfile;
    fail(AMM_ERR_INVALID_ARG, `amm: expectedProfile must be 0 or 1 (got ${got})`);
  }
  const exps = WebAssembly.Module.exports(mod);
  const isDec = matchesExports(exps, DECODE_SET), isFull = matchesExports(exps, FULL_SET) || matchesExports(exps, FULL_W12_SET);
  if (expectedProfile !== 1 && isDec) return 0;
  if (expectedProfile !== 0 && isFull) return 1;
  fail(AMM_ERR_INVALID_ARG, `amm: wasm export allowlist mismatch (got ${exps.length} exports)`);
}

export class AlienMediaWasm {
  constructor(wasmSource, options = {}) {
    if (options === null || typeof options !== 'object') fail(AMM_ERR_INVALID_ARG, 'amm: options must be an object');
    const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) fail(AMM_ERR_INVALID_ARG, `wasm module has ${imports.length} imports (expected 0)`);
    const expectedFromExports = verifyExactExports(mod, options.expectedProfile);
    const inst = new WebAssembly.Instance(mod, {}), e = inst.exports;
    const initRc = e.alien_lib_init();
    if (initRc !== 0 && initRc !== 0n) fail(AMM_ERR_TRAPPED, `alien_lib_init failed with ${initRc}`);
    const profileLevel = Number(e.amm_profile_level());
    if (profileLevel !== expectedFromExports) {
      fail(AMM_ERR_INVALID_ARG, `amm_profile_level (${profileLevel}) does not match export profile (${expectedFromExports})`);
    }
    const inCap = checkInt(options.inCap ?? WASM_EXCHANGE_IN_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'inCap');
    const outCap = checkInt(options.outCap ?? WASM_EXCHANGE_OUT_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'outCap');
    const specs = [inCap, outCap, 56, 32, 512];
    const ptrs = specs.map((n) => Number(e.alien_wasm_alloc(n)) >>> 0);
    if (ptrs.some((p) => !p)) fail(AMM_ERR_OOM, 'failed to allocate Wasm32 exchange buffers');
    const memLen = e.memory.buffer.byteLength;
    if (ptrs.some((p, i) => p + specs[i] > memLen)) fail(AMM_ERR_TRAPPED, 'Wasm32 exchange buffers exceed linear memory');

    this._instance = inst;
    this._exports = e;
    this._profileLevel = profileLevel;
    this._hasThumbnail = typeof e.amm_wasm_decode_thumbnail === 'function';
    [this._inPtr, this._outPtr, this._limPtr, this._metaPtr, this._errPtr] = ptrs;
    this._inCap = inCap;
    this._outCap = outCap;
    this._trapped = false;
    this._disposed = false;
  }

  get profileLevel() { return this._profileLevel; }
  get trapped() { return this._trapped; }
  get disposed() { return this._disposed; }
  get memoryByteLength() { return this._exports ? this._exports.memory.buffer.byteLength : 0; }

  _ensureAlive() {
    if (this._trapped) fail(AMM_ERR_TRAPPED, 'amm: Wasm instance is trapped and discarded');
    if (this._disposed || !this._exports) fail(AMM_ERR_SHUTDOWN, 'amm: Wasm instance is disposed');
  }

  _requireFull(op, needThumb = false) {
    this._ensureAlive();
    if (this._profileLevel < 1 || (needThumb && !this._hasThumbnail)) {
      fail(AMM_ERR_PROFILE_DISABLED, `amm: ${op} requires ${needThumb ? 'W13 ' : ''}full profile`);
    }
  }

  _poison(reason) {
    this._trapped = true; this._disposed = true; this._instance = null; this._exports = null;
    fail(AMM_ERR_TRAPPED, reason);
  }

  _checkSpan(ptr, byteLen, label) {
    const e = this._exports;
    if (!e || ptr + byteLen > e.memory.buffer.byteLength) this._poison(`amm: Wasm32 ${label} span exceeds linear memory`);
  }

  _metaView(n, label) {
    this._checkSpan(this._metaPtr, n, label);
    return new DataView(this._exports.memory.buffer, this._metaPtr, n);
  }

  _checkErrCode(rc, label) {
    if (!Number.isSafeInteger(rc) || rc < -9 || rc === -AMM_ERR_TRAPPED || rc === -AMM_ERR_SHUTDOWN) {
      this._poison(`amm: ${label} returned invalid status ${rc}`);
    }
    if (rc < 0) fail(-rc, this._readLastError());
  }

  _readLastError() {
    const e = this._exports;
    if (!e) return '';
    let elen, copiedRaw;
    try { elen = Number(e.amm_wasm_last_error_len()); }
    catch (err) { this._poison(`amm: amm_wasm_last_error_len threw: ${err?.message ?? String(err)}`); }
    if (!Number.isSafeInteger(elen) || elen < 0) this._poison(`amm: amm_wasm_last_error_len returned invalid length ${elen}`);
    if (elen === 0) return '';
    const cap = Math.min(elen, 512);
    try { copiedRaw = e.amm_wasm_last_error_copy(this._errPtr, BigInt(cap)); }
    catch (err) { this._poison(`amm: amm_wasm_last_error_copy threw: ${err?.message ?? String(err)}`); }
    if (copiedRaw === BigInt(-AMM_ERR_TRAPPED) || copiedRaw === -AMM_ERR_TRAPPED) {
      this._poison('amm: amm_wasm_last_error_copy returned -8 trap sentinel');
    }
    if (copiedRaw === 0n || copiedRaw === 0) this._poison('amm: amm_wasm_last_error_copy returned 0 bytes for non-empty error');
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
    const n = u8Len(data, label);
    if (n > this._inCap) fail(AMM_ERR_LIMIT_EXCEEDED, `amm: ${capMsg}`);
    return n;
  }

  _sliceSpan(ptr, len, label) {
    this._checkSpan(ptr, len, label);
    return new Uint8Array(this._exports.memory.buffer, ptr, len).slice();
  }

  _writeSpan(ptr, len, src, label) {
    this._checkSpan(ptr, len, label);
    new Uint8Array(this._exports.memory.buffer, ptr, len).set(src);
  }

  _stage(data, len, wireLim) {
    if (u8ByteLength.call(data) !== len) fail(AMM_ERR_INVALID_ARG, 'amm: input buffer mutated');
    this._writeSpan(this._inPtr, len, data, 'input');
    if (wireLim) this._writeSpan(this._limPtr, 56, wireLim, 'limits');
    return BigInt(len);
  }

  _stageWithLimits(data, len, limits) {
    const wireLim = encodeWireLimits(limits);
    this._ensureAlive();
    return this._stage(data, len, wireLim);
  }

  _callWithSizeRetry(label, metaBytes, needOff, invokeFn, extractFn) {
    let usePtr = this._outPtr, useCap = this._outCap, tmpPtr = 0, tmpCap = 0;
    try {
      let rc = Number(this._callGuarded((e) => invokeFn(e, usePtr, BigInt(useCap))));
      if (rc === -AMM_ERR_LIMIT_EXCEEDED) {
        const need = this._metaView(metaBytes, `${label} size-discovery`).getUint32(needOff, true);
        if (need > useCap && need <= WASM_EXCHANGE_MAX_BYTES) {
          tmpPtr = this._allocGuarded(need);
          if (!tmpPtr) fail(AMM_ERR_OOM, `amm: failed to allocate ${label} buffer`);
          tmpCap = useCap = need; usePtr = tmpPtr;
          rc = Number(this._callGuarded((e) => invokeFn(e, usePtr, BigInt(useCap))));
        }
      }
      this._checkErrCode(rc, label);
      if (rc !== 1) this._poison(`amm: ${label} returned unexpected status ${rc}`);
      return extractFn(usePtr, useCap);
    } finally {
      if (tmpPtr && this._exports && !this._trapped) {
        try { this._exports.alien_wasm_free(tmpPtr, tmpCap); }
        catch (err) { this._poison(`amm: alien_wasm_free threw ${err?.name ?? 'Error'}: ${err?.message ?? String(err)}`); }
      }
    }
  }

  _unpackMetaImage(usePtr, useCap, metaBytes, label) {
    const dv = this._metaView(metaBytes, `${label} metadata`);
    const packed = metaBytes === 24;
    const outLen = dv.getUint32(packed ? 20 : 24, true);
    if (outLen > useCap) this._poison(`amm: ${label} output length ${outLen} exceeds cap ${useCap}`);
    const oriWord = dv.getUint32(16, true);
    return {
      pixels: this._sliceSpan(usePtr, outLen, `${label} output`),
      width: dv.getUint32(0, true), height: dv.getUint32(4, true),
      channels: dv.getUint32(8, true), pixelFormat: dv.getUint32(12, true),
      orientation: packed ? (oriWord & 0xff) : oriWord,
      orientationApplied: packed ? (((oriWord >>> 8) & 0xff) !== 0) : (dv.getUint32(20, true) !== 0),
    };
  }

  exifOrientation(data) {
    this._ensureAlive();
    const lenB = this._stage(data, this._validateInput(data));
    const rc = Number(this._callGuarded((e) => e.amm_wasm_exif_orient(this._inPtr, lenB)));
    this._checkErrCode(rc, 'exifOrientation');
    if (rc < 1 || rc > 8) this._poison(`amm: exifOrientation returned out-of-range orientation ${rc}`);
    return rc;
  }

  decode(data, limits) {
    this._ensureAlive();
    const lenB = this._stageWithLimits(data, this._validateInput(data), limits);
    this._callExpect1('decode', (e) =>
      e.amm_wasm_decode(this._inPtr, lenB, this._limPtr, this._outPtr, BigInt(this._outCap), this._metaPtr));
    return this._unpackMetaImage(this._outPtr, this._outCap, 24, 'decode');
  }

  encode(pixels, width, height, pixelFormat, dstFormat, quality = 75, limits) {
    this._requireFull('encode');
    const n = u8Len(pixels, 'pixels');
    const w = checkInt(width, 1, U32_MAX, 'width'), h = checkInt(height, 1, U32_MAX, 'height');
    const pfmt = checkInt(pixelFormat, 1, U32_MAX, 'pixelFormat'), dfmt = checkInt(dstFormat, 1, U32_MAX, 'dstFormat');
    const q = checkInt(quality, 0, 100, 'quality');
    if (n > this._inCap) fail(AMM_ERR_LIMIT_EXCEEDED, 'amm: pixels exceed exchange buffer');
    const lenB = this._stageWithLimits(pixels, n, limits);
    this._callExpect1('encode', (e) => e.amm_wasm_encode(
      this._inPtr, lenB, BigInt(w), BigInt(h), BigInt(pfmt), BigInt(dfmt), BigInt(q),
      this._limPtr, this._outPtr, BigInt(this._outCap), this._metaPtr));
    const outLen = this._metaView(24, 'encode metadata').getUint32(20, true);
    if (outLen > this._outCap) this._poison(`amm: encode output length ${outLen} exceeds cap ${this._outCap}`);
    return this._sliceSpan(this._outPtr, outLen, 'encode output');
  }

  cameraGrade(nv21, srcW, srcH, yStride, uvStride, dstW, dstH, presetId, frameSeed) {
    this._requireFull('cameraGrade');
    const n = u8Len(nv21, 'nv21');
    const sw = checkInt(srcW, 1, 4096, 'srcW'), sh = checkInt(srcH, 1, 4096, 'srcH');
    const ys = checkInt(yStride, 1, 67108864, 'yStride'), uvs = checkInt(uvStride, 1, 67108864, 'uvStride');
    const dw = checkInt(dstW, 1, 4096, 'dstW'), dh = checkInt(dstH, 1, 4096, 'dstH');
    const pid = checkInt(presetId, 0, 5, 'presetId'), fseed = checkInt(frameSeed, 0, 2147483647, 'frameSeed');
    if (n > this._inCap) fail(AMM_ERR_LIMIT_EXCEEDED, 'amm: nv21 exceeds exchange buffer');
    const dstBytes = dw * dh * 4;
    if (dstBytes > this._outCap) fail(AMM_ERR_LIMIT_EXCEEDED, 'amm: RGBA output exceeds exchange buffer');
    const lenB = this._stage(nv21, n);
    this._callExpect1('cameraGrade', (e) => e.amm_wasm_camera_grade(
      this._inPtr, lenB, BigInt(sw), BigInt(sh), BigInt(ys), BigInt(uvs),
      BigInt(dw), BigInt(dh), BigInt(pid), BigInt(fseed), this._outPtr, BigInt(this._outCap)));
    return this._sliceSpan(this._outPtr, dstBytes, 'cameraGrade output');
  }

  probe(data) {
    this._requireFull('probe');
    const lenB = this._stage(data, this._validateInput(data));
    this._callExpect1('probe', (e) => e.amm_wasm_probe(this._inPtr, lenB, this._metaPtr));
    const dv = this._metaView(32, 'probe metadata');
    return {
      format: dv.getUint32(0, true), width: dv.getUint32(4, true), height: dv.getUint32(8, true),
      channels: dv.getUint32(12, true), bitDepth: dv.getUint32(16, true),
      interlaced: dv.getUint32(20, true) !== 0, progressive: dv.getUint32(24, true) !== 0,
      orientation: dv.getUint32(28, true),
    };
  }

  decodeRegion(data, rx, ry, rw, rh) {
    this._requireFull('decodeRegion');
    const n = this._validateInput(data);
    const rxB = BigInt(checkInt(rx, 0, 32768, 'rx')), ryB = BigInt(checkInt(ry, 0, 32768, 'ry'));
    const rwB = BigInt(checkInt(rw, 1, 32768, 'rw')), rhB = BigInt(checkInt(rh, 1, 32768, 'rh'));
    const lenB = this._stage(data, n);
    return this._callWithSizeRetry('decodeRegion', 32, 24,
      (e, p, cap) => e.amm_wasm_decode_region(this._inPtr, lenB, rxB, ryB, rwB, rhB, p, cap, this._metaPtr),
      (p, cap) => this._unpackMetaImage(p, cap, 32, 'decodeRegion'));
  }

  decodeThumbnail(data, maxW, maxH, options = {}) {
    this._requireFull('decodeThumbnail', true);
    const n = this._validateInput(data);
    if (options === null || typeof options !== 'object') fail(AMM_ERR_INVALID_ARG, 'amm: options must be an object');
    const rawAutoOrient = options.autoOrient;
    if (rawAutoOrient !== undefined && typeof rawAutoOrient !== 'boolean') {
      fail(AMM_ERR_INVALID_ARG, 'amm: autoOrient must be a boolean');
    }
    const mwB = BigInt(checkInt(maxW, 1, 65535, 'maxW')), mhB = BigInt(checkInt(maxH, 1, 65535, 'maxH'));
    const flagsB = (rawAutoOrient ?? true) ? 1n : 0n;
    this._ensureAlive();
    const lenB = this._stage(data, n);
    return this._callWithSizeRetry('decodeThumbnail', 32, 24,
      (e, p, cap) => e.amm_wasm_decode_thumbnail(this._inPtr, lenB, mwB, mhB, flagsB, p, cap, this._metaPtr),
      (p, cap) => this._unpackMetaImage(p, cap, 32, 'decodeThumbnail'));
  }

  extractMeta(data) {
    this._requireFull('extractMeta');
    const lenB = this._stage(data, this._validateInput(data));
    return this._callWithSizeRetry('extractMeta', 16, 12,
      (e, p, cap) => e.amm_wasm_extract_meta(this._inPtr, lenB, p, cap, this._metaPtr),
      (usePtr, useCap) => {
        const dv = this._metaView(16, 'extractMeta lengths');
        const iccLen = dv.getUint32(0, true), exifLen = dv.getUint32(4, true);
        const xmpLen = dv.getUint32(8, true), totalLen = dv.getUint32(12, true);
        if (iccLen + exifLen + xmpLen !== totalLen || totalLen > useCap) {
          this._poison(`amm: extractMeta inconsistent lengths (${iccLen}+${exifLen}+${xmpLen} vs ${totalLen})`);
        }
        this._checkSpan(usePtr, totalLen, 'extractMeta output');
        const mem = this._exports.memory.buffer;
        const sl = (off, n) => (n > 0 ? new Uint8Array(mem, usePtr + off, n).slice() : null);
        const icc = sl(0, iccLen), exif = sl(iccLen, exifLen), xmp = sl(iccLen + exifLen, xmpLen);
        return {
          icc, exif, xmp, hasIcc: iccLen > 0, hasExif: exifLen > 0, hasXmp: xmpLen > 0,
          totalBytes: totalLen, xmpText: xmp !== null ? textDecoder.decode(xmp) : null,
        };
      });
  }

  dispose() {
    if (this._disposed) return;
    const e = this._exports;
    this._disposed = true; this._instance = null; this._exports = null;
    if (e && !this._trapped) {
      try {
        for (const [p, c] of [[this._errPtr, 512], [this._metaPtr, 32], [this._limPtr, 56], [this._outPtr, this._outCap], [this._inPtr, this._inCap]]) {
          e.alien_wasm_free(p, c);
        }
        e.alien_lib_shutdown();
      } catch { /* Best-effort cleanup on dispose. */ }
    }
  }
}

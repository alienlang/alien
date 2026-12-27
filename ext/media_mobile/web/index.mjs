/**
 * Alien Mobile Media Web / Wasm32 SDK (razor-thin JS/Wasm32 boundary shim).
 * Enforces 0 host imports, exact 22/27/28 export allowlists with kind checks,
 * fixed exchange buffers, fresh memory views after Wasm calls,
 * fail-closed instance poisoning on traps or 0/-8 sentinels, and one new instance per call for a full heap.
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
const HEAP_FULL = 'LispError: Out of memory:';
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

export class AlienMediaError extends Error {
  constructor(code, message) {
    super(message || `AlienMediaError(${code})`);
    this.name = 'AlienMediaError';
    this.code = code;
  }
}

const fail = (code, msg) => { throw new AlienMediaError(code, msg); };

const checkCap = (n, cap, what) => (n > cap ? fail(AMM_ERR_LIMIT_EXCEEDED, `amm: ${what} exchange buffer`) : n);
const isErrCode = (rc) => Number.isInteger(rc) && rc < 0 && rc >= -AMM_ERR_PROFILE_DISABLED;

function u8Len(data, label) {
  const n = u8Tag.call(data) === 'Uint8Array' ? u8ByteLength.call(data) : 0;
  if (!n) fail(AMM_ERR_INVALID_ARG, `amm: ${label} must be non-empty Uint8Array`);
  return n;
}

function checkInt(val, min, max, name, asBig = false) {
  const num = typeof val === 'number', wide = max === U60_MAX;
  if (!num && typeof val !== 'bigint') fail(AMM_ERR_INVALID_ARG, `amm: ${name} must be an integer${wide ? ' or bigint' : ''}`);
  if ((num && !Number.isSafeInteger(val)) || val < min || val > max) {
    fail(AMM_ERR_INVALID_ARG, `amm: ${name} out of range [${min}, ${wide ? '2^60-1' : max}]`);
  }
  return asBig ? BigInt(val) : Number(val);
}

function checkBool(val, name) {
  if (typeof val !== 'boolean') fail(AMM_ERR_INVALID_ARG, `amm: ${name} must be a boolean`);
}

function checkObject(val, name) {
  if (val === null || typeof val !== 'object') fail(AMM_ERR_INVALID_ARG, `amm: ${name} must be an object`);
}

export function defaultWasmLimits() {
  return {
    maxWidth: 2048, maxHeight: 2048, maxPixels: 4_194_304, maxBytes: 16_777_216,
    maxFrames: 16, maxInputBytes: 8_388_608, maxOutputBytes: 8_388_608, autoOrient: true,
  };
}

export function encodeWireLimits(limits = {}) {
  checkObject(limits, 'limits');
  const eff = { ...defaultWasmLimits(), ...limits };
  const u64 = (name, max = U32_MAX) => checkInt(eff[name], 0, max, name, true);
  const u64s = [u64('maxWidth'), u64('maxHeight'), u64('maxPixels', U60_MAX), u64('maxBytes', U60_MAX), u64('maxFrames'), u64('maxInputBytes')];
  const buf = new Uint8Array(56), dv = new DataView(buf.buffer);
  for (let i = 0; i < 6; i++) dv.setBigUint64(i * 8, u64s[i], true);
  dv.setUint32(52, checkInt(eff.maxOutputBytes, 0, U32_MAX, 'maxOutputBytes'), true);
  checkBool(eff.autoOrient, 'autoOrient');
  dv.setUint32(48, eff.autoOrient ? 1 : 0, true);
  return buf;
}

function matchesExports(exps, names) {
  const want = new Set(names);
  return exps.every(({ name, kind }) => kind === (name === 'memory' ? 'memory' : 'function') && want.delete(name)) && want.size === 0;
}

function verifyExactExports(mod, expectedProfile) {
  if (expectedProfile !== undefined && expectedProfile !== 0 && expectedProfile !== 1) {
    const got = typeof expectedProfile === 'number' ? expectedProfile : typeof expectedProfile;
    fail(AMM_ERR_INVALID_ARG, `amm: expectedProfile must be 0 or 1 (got ${got})`);
  }
  const exps = WebAssembly.Module.exports(mod);
  const isDec = matchesExports(exps, DECODE_EXPORTS), isFull = matchesExports(exps, FULL_EXPORTS) || matchesExports(exps, FULL_W12_EXPORTS);
  if (expectedProfile !== 1 && isDec) return 0;
  if (expectedProfile !== 0 && isFull) return 1;
  fail(AMM_ERR_INVALID_ARG, `amm: wasm export allowlist mismatch (got ${exps.length} exports)`);
}

export class AlienMediaWasm {
  constructor(wasmSource, options = {}) {
    checkObject(options, 'options');
    const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
    const n = WebAssembly.Module.imports(mod).length;
    if (n !== 0) fail(AMM_ERR_INVALID_ARG, `wasm module has ${n} imports (expected 0)`);
    this._profileLevel = verifyExactExports(mod, options.expectedProfile);
    this._module = mod;
    this._inCap = checkInt(options.inCap ?? WASM_EXCHANGE_IN_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'inCap');
    this._outCap = checkInt(options.outCap ?? WASM_EXCHANGE_OUT_BYTES, 1, WASM_EXCHANGE_MAX_BYTES, 'outCap');
    this._trapped = this._disposed = this._used = false;
    this._open();
  }

  // Starts an instance with its exchange buffers.
  _open() {
    const e = new WebAssembly.Instance(this._module, {}).exports, initRc = Number(e.alien_lib_init());
    if (initRc !== 0) fail(AMM_ERR_TRAPPED, `alien_lib_init failed with ${initRc}`);
    const level = Number(e.amm_profile_level());
    if (level !== this._profileLevel) {
      fail(AMM_ERR_INVALID_ARG, `amm_profile_level (${level}) does not match export profile (${this._profileLevel})`);
    }
    const specs = [this._inCap, this._outCap, 56, 32, 512];
    const ptrs = specs.map((n) => Number(e.alien_wasm_alloc(n)) >>> 0);
    if (ptrs.some((p) => !p)) fail(AMM_ERR_OOM, 'failed to allocate Wasm32 exchange buffers');
    if (!ptrs.every((p, i) => p + specs[i] <= e.memory.buffer.byteLength)) fail(AMM_ERR_TRAPPED, 'Wasm32 exchange buffers exceed linear memory');
    [this._inPtr, this._outPtr, this._limPtr, this._metaPtr, this._errPtr] = ptrs;
    this._exports = e;
  }

  // Runs fn in a new instance on the staged input and first lets go of the full one.
  _renew(fn) {
    const input = this._sliceSpan(this._inPtr, this._inLen, 'input'), limits = this._sliceSpan(this._limPtr, 56, 'limits');
    this._exports = null;
    this._renewed = true;
    this._guard('new Wasm instance', () => this._open());
    if (this._disposed) { this.dispose(); this._ensureAlive(); }
    this._writeSpan(this._inPtr, input.length, input, 'input');
    this._writeSpan(this._limPtr, 56, limits, 'limits');
    return this._guard('Wasm export', fn);
  }

  // True when a call ran out of heap: null is a refused buffer, 0 comes with the runtime's message.
  _heapFull(rc) {
    if (rc !== 0n && rc !== 0) return rc === null;
    const p = this._guard('alien_last_error', (e) => Number(e.alien_last_error()) >>> 0);
    return p > 0 && textDecoder.decode(this._sliceSpan(p, HEAP_FULL.length, 'message')) === HEAP_FULL;
  }

  get profileLevel() { return this._profileLevel; }
  get trapped() { return this._trapped; }
  get disposed() { return this._disposed; }
  get memoryByteLength() { return this._exports?.memory.buffer.byteLength ?? 0; }

  _ensureAlive() {
    if (this._trapped) fail(AMM_ERR_TRAPPED, 'amm: Wasm instance is trapped and discarded');
    if (this._disposed || !this._exports) fail(AMM_ERR_SHUTDOWN, 'amm: Wasm instance is disposed');
  }

  _requireFull(op, needThumb = false) {
    this._ensureAlive();
    if (this._profileLevel < 1 || (needThumb && !this._exports.amm_wasm_decode_thumbnail)) {
      fail(AMM_ERR_PROFILE_DISABLED, `amm: ${op} requires ${needThumb ? 'W13 ' : ''}full profile`);
    }
  }

  _poison(reason) {
    this._trapped = true;
    this.dispose();
    fail(AMM_ERR_TRAPPED, reason);
  }

  _guard(label, fn) {
    try { return fn(this._exports); }
    catch (err) { this._poison(`amm: ${label} threw ${err?.name ?? 'Error'}: ${err?.message ?? String(err)}`); }
  }

  _checkSpan(ptr, byteLen, label) {
    if (!(ptr + byteLen <= this.memoryByteLength)) this._poison(`amm: Wasm32 ${label} span exceeds linear memory`);
  }

  // Reads word i of the metadata record straight from memory, so no array or iterator that a page can replace is involved.
  _metaReader(n, label) {
    this._checkSpan(this._metaPtr, n, label);
    const dv = new DataView(this._exports.memory.buffer, this._metaPtr, n);
    return (i) => dv.getUint32(i * 4, true);
  }

  _checkErrCode(rc) {
    if (isErrCode(rc)) fail(-rc, this._readLastError());
  }

  _expect1(rc, label) {
    this._checkErrCode(rc);
    if (rc !== 1) this._poison(`amm: ${label} returned unexpected status ${rc}`);
  }

  _readLastError() {
    const elen = this._guard('amm_wasm_last_error_len', (e) => Number(e.amm_wasm_last_error_len()));
    if (!Number.isSafeInteger(elen) || elen < 0) this._poison(`amm: amm_wasm_last_error_len returned ${elen}`);
    if (elen === 0) return '';
    const cap = Math.min(elen, 512);
    const copied = Number(this._guard('amm_wasm_last_error_copy', (e) => e.amm_wasm_last_error_copy(this._errPtr, BigInt(cap))));
    if (!Number.isInteger(copied) || copied <= 0 || copied > cap) {
      this._poison(`amm: amm_wasm_last_error_copy returned ${copied} for ${elen} bytes`);
    }
    return textDecoder.decode(this._sliceSpan(this._errPtr, copied, 'error'));
  }

  // The collector frees memory only by copying to a second space, so a large picture's garbage can block the next.
  // Exports depend on the staged input alone, so one new instance per public call may repeat a call.
  _callGuarded(fn) {
    this._ensureAlive();
    let rc = this._guard('Wasm export', fn);
    if (this._used && !this._renewed && this._heapFull(rc)) rc = this._renew(fn);
    this._used = true;
    if (rc === 0n || rc === 0) this._poison('amm: export-c returned 0 trap sentinel');
    return rc;
  }

  _callExpect1(label, fn) {
    this._expect1(Number(this._callGuarded(fn)), label);
  }

  _validateInput(data) {
    return checkCap(u8Len(data, 'data'), this._inCap, 'input exceeds');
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
    this._ensureAlive();
    if (u8ByteLength.call(data) !== len) fail(AMM_ERR_INVALID_ARG, 'amm: input buffer mutated');
    this._writeSpan(this._inPtr, len, data, 'input');
    this._inLen = len; this._renewed = false;
    if (wireLim) this._writeSpan(this._limPtr, 56, wireLim, 'limits');
    return BigInt(len);
  }

  // Asks for the size first, unless known; then a refused buffer still gets the decoder's own error.
  _callWithSizeRetry(label, metaBytes, needWord, invokeFn, size = 0,
    extractFn = (p, cap) => this._unpackMetaImage(p, cap, metaBytes, label)) {
    let cap = this._outCap, tmpPtr = 0;
    const run = (n) => {
      if (n > cap && n <= WASM_EXCHANGE_MAX_BYTES) cap = n;
      return this._callGuarded((e) => {
        if (cap === this._outCap) return invokeFn(e, this._outPtr, BigInt(cap));
        tmpPtr = Number(e.alien_wasm_alloc(cap)) >>> 0;
        if (tmpPtr) return invokeFn(e, tmpPtr, BigInt(cap));
        const rc = size ? invokeFn(e, this._outPtr, BigInt(this._outCap)) : null;
        return Number(rc) === -AMM_ERR_LIMIT_EXCEEDED && this._metaReader(metaBytes, label)(needWord) ? null : rc;
      });
    };
    try {
      let rc = run(size);
      if (Number(rc) === -AMM_ERR_LIMIT_EXCEEDED && !tmpPtr) {
        const need = this._metaReader(metaBytes, `${label} size-discovery`)(needWord);
        if (need > cap && need <= WASM_EXCHANGE_MAX_BYTES) rc = run(need);
      }
      if (rc === null) fail(AMM_ERR_OOM, `amm: failed to allocate ${label} buffer`);
      this._expect1(Number(rc), label);
      return extractFn(tmpPtr || this._outPtr, cap);
    } finally {
      if (tmpPtr && this._exports) this._guard('alien_wasm_free', (e) => e.alien_wasm_free(tmpPtr, cap));
    }
  }

  _unpackMetaImage(ptr, cap, metaBytes, label) {
    const word = this._metaReader(metaBytes, `${label} metadata`);
    const packed = metaBytes === 24, outLen = word(packed ? 5 : 6), oriWord = word(4);
    if (!(outLen <= cap)) this._poison(`amm: ${label} output length ${outLen} exceeds cap ${cap}`);
    return {
      pixels: this._sliceSpan(ptr, outLen, `${label} output`),
      width: word(0), height: word(1), channels: word(2), pixelFormat: word(3),
      orientation: packed ? (oriWord & 0xff) : oriWord,
      orientationApplied: packed ? (((oriWord >>> 8) & 0xff) !== 0) : (word(5) !== 0),
    };
  }

  exifOrientation(data) {
    this._ensureAlive();
    const lenB = this._stage(data, this._validateInput(data));
    const rc = Number(this._callGuarded((e) => e.amm_wasm_exif_orient(this._inPtr, lenB)));
    this._checkErrCode(rc);
    if (!Number.isInteger(rc) || rc < 1 || rc > 8) this._poison(`amm: exifOrientation returned out-of-range orientation ${rc}`);
    return rc;
  }

  decode(data, limits) {
    this._ensureAlive();
    const lenB = this._stage(data, this._validateInput(data), encodeWireLimits(limits));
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
    checkCap(n, this._inCap, 'pixels exceed');
    const lenB = this._stage(pixels, n, encodeWireLimits(limits));
    this._callExpect1('encode', (e) => e.amm_wasm_encode(
      this._inPtr, lenB, BigInt(w), BigInt(h), BigInt(pfmt), BigInt(dfmt), BigInt(q),
      this._limPtr, this._outPtr, BigInt(this._outCap), this._metaPtr));
    return this._unpackMetaImage(this._outPtr, this._outCap, 24, 'encode').pixels;
  }

  cameraGrade(nv21, srcW, srcH, yStride, uvStride, dstW, dstH, presetId, frameSeed) {
    this._requireFull('cameraGrade');
    const n = u8Len(nv21, 'nv21');
    const sw = checkInt(srcW, 1, 4096, 'srcW'), sh = checkInt(srcH, 1, 4096, 'srcH');
    const ys = checkInt(yStride, 1, 67108864, 'yStride'), uvs = checkInt(uvStride, 1, 67108864, 'uvStride');
    const dw = checkInt(dstW, 1, 4096, 'dstW'), dh = checkInt(dstH, 1, 4096, 'dstH');
    const pid = checkInt(presetId, 0, 5, 'presetId'), fseed = checkInt(frameSeed, 0, 2147483647, 'frameSeed');
    checkCap(n, this._inCap, 'nv21 exceeds');
    const dstBytes = dw * dh * 4;
    checkCap(dstBytes, this._outCap, 'RGBA output exceeds');
    const lenB = this._stage(nv21, n);
    this._callExpect1('cameraGrade', (e) => e.amm_wasm_camera_grade(
      this._inPtr, lenB, BigInt(sw), BigInt(sh), BigInt(ys), BigInt(uvs),
      BigInt(dw), BigInt(dh), BigInt(pid), BigInt(fseed), this._outPtr, BigInt(this._outCap)));
    return this._sliceSpan(this._outPtr, dstBytes, 'cameraGrade output');
  }

  // Reader of the probe's metadata; with soft, null for a picture the probe refuses.
  _probe(lenB, soft) {
    const rc = Number(this._callGuarded((e) => e.amm_wasm_probe(this._inPtr, lenB, this._metaPtr)));
    if (soft && isErrCode(rc)) return null;
    this._expect1(rc, 'probe');
    return this._metaReader(32, 'probe metadata');
  }

  // Region bytes from the header if the exchange buffer may not fit; 0 lets the decoder refuse or size it. WebP is RGBA.
  _regionSize(lenB, x, y, w, h) {
    const word = w * h * 4 > this._outCap && this._probe(lenB, true), format = word && word(0);
    if (!word || format > AMM_FMT_JPEG || word(4) !== 8 || word(5) || x + w > word(1) || y + h > word(2)) return 0;
    const size = w * h * (format > AMM_FMT_PNG && format < AMM_FMT_JPEG ? 4 : word(3));
    return size <= WASM_EXCHANGE_OUT_BYTES ? size : 0;
  }

  probe(data) {
    this._requireFull('probe');
    const word = this._probe(this._stage(data, this._validateInput(data)));
    return {
      format: word(0), width: word(1), height: word(2), channels: word(3), bitDepth: word(4),
      interlaced: word(5) !== 0, progressive: word(6) !== 0, orientation: word(7),
    };
  }

  decodeRegion(data, rx, ry, rw, rh) {
    this._requireFull('decodeRegion');
    const n = this._validateInput(data);
    const x = checkInt(rx, 0, 32768, 'rx'), y = checkInt(ry, 0, 32768, 'ry');
    const w = checkInt(rw, 1, 32768, 'rw'), h = checkInt(rh, 1, 32768, 'rh'), lenB = this._stage(data, n);
    return this._callWithSizeRetry('decodeRegion', 32, 6,
      (e, p, cap) => e.amm_wasm_decode_region(this._inPtr, lenB, BigInt(x), BigInt(y), BigInt(w), BigInt(h), p, cap, this._metaPtr),
      this._regionSize(lenB, x, y, w, h));
  }

  decodeThumbnail(data, maxW, maxH, options = {}) {
    this._requireFull('decodeThumbnail', true);
    const n = this._validateInput(data);
    checkObject(options, 'options');
    const { autoOrient = true, preferEmbeddedPreview = false } = options;
    checkBool(autoOrient, 'autoOrient');
    checkBool(preferEmbeddedPreview, 'preferEmbeddedPreview');
    const mwB = checkInt(maxW, 1, 65535, 'maxW', true), mhB = checkInt(maxH, 1, 65535, 'maxH', true);
    const flags = BigInt(+autoOrient + (preferEmbeddedPreview ? 256 : 0));
    const lenB = this._stage(data, n);
    const image = this._callWithSizeRetry('decodeThumbnail', 32, 6,
      (e, p, cap) => e.amm_wasm_decode_thumbnail(this._inPtr, lenB, mwB, mhB, flags, p, cap, this._metaPtr));
    const source = this._metaReader(32, 'decodeThumbnail metadata')(7);
    if (source > Number(preferEmbeddedPreview)) this._poison('amm: invalid thumbnail source');
    return { ...image, source: source ? 'embedded-preview' : 'main-image' };
  }

  extractMeta(data) {
    this._requireFull('extractMeta');
    const lenB = this._stage(data, this._validateInput(data));
    return this._callWithSizeRetry('extractMeta', 16, 3,
      (e, p, cap) => e.amm_wasm_extract_meta(this._inPtr, lenB, p, cap, this._metaPtr), 0,
      (ptr, cap) => {
        const word = this._metaReader(16, 'extractMeta lengths');
        const iccLen = word(0), exifLen = word(1), xmpLen = word(2), totalLen = word(3);
        if (iccLen + exifLen + xmpLen !== totalLen || !(totalLen <= cap)) {
          this._poison(`amm: extractMeta inconsistent lengths (${iccLen}+${exifLen}+${xmpLen} vs ${totalLen})`);
        }
        const sl = (off, n) => (n > 0 ? this._sliceSpan(ptr + off, n, 'extractMeta output') : null);
        const icc = sl(0, iccLen), exif = sl(iccLen, exifLen), xmp = sl(iccLen + exifLen, xmpLen);
        return {
          icc, exif, xmp, hasIcc: iccLen > 0, hasExif: exifLen > 0, hasXmp: xmpLen > 0,
          totalBytes: totalLen, xmpText: xmp !== null ? textDecoder.decode(xmp) : null,
        };
      });
  }

  dispose() {
    this._disposed = true; this._exports = this._module = null;
  }
}

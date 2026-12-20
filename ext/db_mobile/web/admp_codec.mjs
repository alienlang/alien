/**
 * Binary codecs, validators, and Pure-.aln Wasm32 host-codec bridge for AlienDB Mobile Web SDK.
 * Routes CRC32C, zero-alloc ADMQ/ADMR framing & validation, ADMK/ADMT/ADMD/ADMF codecs, ADMN
 * slot/SegEntry parsing, ADMS v1 / ADRS v2 structural readback verification, edition classification,
 * and destruction-gate resolution through compiled Pure-.aln `web_codec.wasm`
 * (ext/db_mobile/web/web_host_wasm.aln) using a bounded 256 KiB scratch buffer with full-parity fallback.
 */

export const ADMP_VERSION = 1;
export const ADMP_HEADER_BYTES = 16;
export const ADMP_MIN_BYTES = 21;
export const ADMQ_MAX_BYTES = 16777216;
export const ADMR_MAX_BYTES = 4194304;
export const ADMP_MAX_DEPTH = 8;
export const ADMP_MAX_LIST_ITEMS = 65536;
export const ADMP_VALUE_CHARGE = 64;
export const ADMP_SLOT_CHARGE = 32;
export const ADMP_MAX_HEAP_BYTES = 25165824;
export const ADMP_MAX_TOTAL_BYTES = 35651584;
export const ADMP_WASM_TOTAL_CAP = 12582912;

export const STORE_REC_VERSION = 1;
export const STORE_MAX_NAME_BYTES = 120;
export const STORE_MAX_ENC_NAME_BYTES = 240;
export const STORE_MAX_BOOT_BYTES = 128;
export const STORE_QUAR_CAP = 64;
export const STORE_HANDLE_CACHE_CAP = 16;
export const STORE_EARLY_FLUSH_CAP = 448;

export const ADMN_VERSION = 1;
export const ADMN_SLOT_BYTES = 65536;
export const ADML_HEADER_BYTES = 36;
export const ADMS_MIN_BYTES = 84;
export const ADMS_MAX_FILE_BYTES = 67108948;
export const ADMS_V2_MIN_BYTES = 100;
export const ADMS_V2_MAX_FILE_BYTES = 67113060;

export const I61_MIN = -(1n << 60n);
export const I61_MAX = (1n << 60n) - 1n;
export const U60_MAX = (1n << 60n) - 1n;

export const DUR_MODE_NONE = 0;
export const DUR_MODE_NORMAL = 1;
export const DUR_MODE_FULL = 2;
export const DUR_CLASS_NONE = 0;
export const DUR_CLASS_TERM = 1;
export const DUR_CLASS_POWER = 2;

export const PROFILE_LOCAL = 0;
export const PROFILE_CORE = 1;
export const PROFILE_SEARCH = 2;
export const PROFILE_FULL = 3;

export const OP = Object.freeze({
  CREATE: 1, OPEN_SELECT: 2, OPEN_BEGIN: 3, INSPECT: 4, LOAD: 5, OPEN_END: 6,
  STATS: 7, POLL: 8, LOAD_CHUNK: 9, OPEN_DEFS: 10,
  WRITE: 16, NEW_ID: 17, GET: 18, QUERY: 19, SEARCH: 20, VECTOR_SEARCH: 21,
  SUBSCRIBE: 32, UNSUBSCRIBE: 33, SUBSCRIPTION_RESULT: 34,
  SYNC_CREATE_GROUP: 48, SYNC_JOIN: 49, SYNC_PASS: 50, SYNC_STEP: 51, SYNC_ABORT: 52,
  PERSISTED: 64, FLUSHED: 65, PERSIST_FAILED: 66, WRITTEN: 67,
  MANIFEST_PUBLISHED: 68, MANIFEST_FAILED: 69, MAINTAIN: 70,
  CHECKPOINT_READ_CHUNK: 71, CHECKPOINT_ATTACH_EXT: 72,
});

export const STATUS = Object.freeze({
  OK: 0, BAD_REQUEST: 901, NOT_OPEN: 902, ALREADY_OPEN: 903, UNSUPPORTED_PROFILE: 904,
  DURABILITY_UNAVAILABLE: 905, SCHEMA_TOO_NEW: 906, SCHEMA_OLDER: 907, INDEX_UNAVAILABLE: 908,
  HANDLE_POISONED: 909, UNKNOWN_OP: 910, DUPLICATE_KEY: 911, NOT_FOUND: 912, BUSY: 913, CORRUPT: 914,
});

export const ABI_ERR = Object.freeze({
  BAD_HANDLE: -1n, SPAN: -2n, RANGE: -4n, NO_RESP: -5n,
  RESP_PENDING: -6n, POISONED: -7n, BUSY: -8n, FULL: -9n,
});

export class AlienDBError extends Error {
  constructor(code, message, status = 0, details = undefined) {
    super(message);
    this.name = 'AlienDBError';
    this.code = code;
    this.status = status;
    if (details !== undefined) this.details = details;
  }
}

const ERR_NAMES = [
  'protocol-error', 'bad-argument', 'invalid-state', 'unsupported-profile',
  'durability-unavailable', 'schema-too-new', 'schema-older', 'index-unavailable',
  'handle-poisoned', 'duplicate-key', 'not-found', 'busy', 'database-corrupt',
  'schema-error', 'read-only', 'maintenance-required', 'persist-backlog',
  'storage-full', 'capacity-exceeded', 'limit-exceeded', 'internal-error', 'protocol-error',
];

const PROTO_ERR_MSGS = [
  'admp: protocol error',
  'admp: message over the size limit',
  'admp: bad message length',
  'admp: bad magic',
  'admp: unsupported version',
  'admp: CRC32C mismatch',
  'admp: unknown operation or status',
  'admp: truncated value',
  'admp: unknown value tag',
  'admp: integer outside the signed 61-bit range',
  'admp: non-finite f64',
  'admp: string is not valid UTF-8',
  'admp: list longer than 65,536 values',
  'admp: nesting deeper than 8 levels',
  'admp: decoding would exceed the heap budget',
  'admp: trailing bytes after the body',
  'admp: unencodable value',
];

function throwProtoErr(code) {
  const c = code >= 1 && code <= 16 ? code : 16;
  throw new AlienDBError('protocol-error', PROTO_ERR_MSGS[c], c);
}

// ---------------------------------------------------------------------------
// Bounded 256 KiB Singleton Pure-.aln Wasm32 Host Codec Runtime
// ---------------------------------------------------------------------------

const WC_IO_CAP = 262144;
const WC_OUT_CAP = 1024;
const WC_REQUIRED_FNS = [
  'alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free',
  'adm_web_crc32c_update', 'adm_web_error_code_id', 'adm_web_proto_query',
  'adm_web_admp_validate', 'adm_web_admp_frame', 'adm_web_mv_heap_charge',
  'adm_web_check_str', 'adm_web_encode_name', 'adm_web_rec_encode', 'adm_web_rec_decode',
  'adm_web_admn_slot_header', 'adm_web_admn_is_sealed', 'adm_web_admn_find_seg_meta',
  'adm_web_verify_adrs_hdr', 'adm_web_verify_adrs_dir',
  'adm_web_verify_adrs_pks_batch', 'adm_web_verify_adrs_offs_batch',
  'adm_web_verify_sealed_inner_v1', 'adm_web_classify_edition', 'adm_web_resolve_destroy_gate',
];

let _wc = null; // { mod, e, ioPtr, ioCap, outPtr, outCap }
let _autoInitTried = false;
let _autoInitDisabled = false;

function teardownWc(cur) {
  if (!cur) return;
  try { new Uint8Array(cur.e.memory.buffer, cur.ioPtr, cur.ioCap).fill(0); } catch { /* ignore */ }
  try { new Uint8Array(cur.e.memory.buffer, cur.outPtr, cur.outCap).fill(0); } catch { /* ignore */ }
  try { cur.e.alien_wasm_free(cur.outPtr); } catch { /* ignore */ }
  try { cur.e.alien_wasm_free(cur.ioPtr); } catch { /* ignore */ }
}

function instantiateWebCodecMod(mod) {
  if (WebAssembly.Module.imports(mod).length !== 0) {
    throw new AlienDBError('unsupported-platform', 'web_codec.wasm must have 0 host imports');
  }
  const inst = new WebAssembly.Instance(mod, {});
  const e = inst.exports;
  if (!(e.memory instanceof WebAssembly.Memory)) {
    throw new AlienDBError('unsupported-platform', 'web_codec.wasm missing required memory export');
  }
  for (const sym of WC_REQUIRED_FNS) {
    if (!Object.hasOwn(e, sym) || typeof e[sym] !== 'function') {
      throw new AlienDBError('unsupported-platform', `web_codec.wasm missing required export ${sym}`);
    }
  }
  const rc = e.alien_lib_init();
  if (rc !== 0 && rc !== 0n) throw new AlienDBError('unsupported-platform', `web_codec init failed: ${rc}`);
  const ioPtr = Number(e.alien_wasm_alloc(WC_IO_CAP)) >>> 0;
  const outPtr = Number(e.alien_wasm_alloc(WC_OUT_CAP)) >>> 0;
  if (!ioPtr || !outPtr) {
    if (outPtr) try { e.alien_wasm_free(outPtr); } catch { /* ignore */ }
    if (ioPtr) try { e.alien_wasm_free(ioPtr); } catch { /* ignore */ }
    throw new AlienDBError('capacity-exceeded', 'web_codec scratch alloc failed');
  }
  return { mod, e, ioPtr, ioCap: WC_IO_CAP, outPtr, outCap: WC_OUT_CAP };
}

/** Instantiate and register the compiled Pure-.aln `web_codec.wasm` singleton (or unload on null). */
export function initWebCodec(wasmSource) {
  if (wasmSource === null) {
    const prev = _wc;
    _wc = null;
    _autoInitDisabled = true;
    teardownWc(prev);
    return false;
  }
  if (!wasmSource) return false;
  const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
  const next = instantiateWebCodecMod(mod);
  const prev = _wc;
  _wc = next;
  _autoInitDisabled = false;
  _autoInitTried = true;
  teardownWc(prev);
  return true;
}

/** Lazy Node-only discovery on first codec call (zero import-time I/O; sideEffects: false). */
function getWc() {
  if (_wc || _autoInitTried || _autoInitDisabled) return _wc;
  _autoInitTried = true;
  try {
    const proc = globalThis.process;
    if (!proc || typeof proc.getBuiltinModule !== 'function') return null;
    const fs = proc.getBuiltinModule('node:fs');
    const url = proc.getBuiltinModule('node:url');
    const path = proc.getBuiltinModule('node:path');
    const dir = path.dirname(url.fileURLToPath(import.meta.url));
    for (const p of [proc.env?.DBM_WEB_CODEC_WASM, path.join(dir, 'dist', 'web_codec.wasm'), path.join(dir, 'web_codec.wasm')]) {
      if (p && fs.existsSync(p)) { initWebCodec(new Uint8Array(fs.readFileSync(p))); break; }
    }
  } catch { /* standalone / browser fallback path */ }
  return _wc;
}

/** True iff the compiled Pure-.aln Wasm32 web host codec is currently active. */
export function hasWebCodec() {
  return _wc !== null;
}

/** Return current Wasm linear-memory byte length of web_codec.wasm (0 when inactive). */
export function webCodecMemoryBytes() {
  return _wc ? _wc.e.memory.buffer.byteLength : 0;
}

function wcMemU8(wc, ptr, len) {
  return new Uint8Array(wc.e.memory.buffer, ptr, len);
}

/** Run fn(wc) with optional scratch zeroization in finally and clean trap recovery on Wasm trap. */
function wcRun(wc, fn, wipeIoLen = 0, wipeOutLen = 0) {
  try {
    return fn(wc);
  } catch (err) {
    if (err instanceof WebAssembly.RuntimeError) {
      const mod = wc.mod;
      _wc = null;
      try { _wc = instantiateWebCodecMod(mod); } catch { _wc = null; }
      throw new AlienDBError('unknown-outcome', `web_codec wasm trapped: ${err.message}`, 0, { trapped: true });
    }
    throw err;
  } finally {
    if (_wc === wc) {
      if (wipeIoLen > 0) { try { wcMemU8(wc, wc.ioPtr, Math.min(wipeIoLen, wc.ioCap)).fill(0); } catch { /* ignore */ } }
      if (wipeOutLen > 0) { try { wcMemU8(wc, wc.outPtr, Math.min(wipeOutLen, wc.outCap)).fill(0); } catch { /* ignore */ } }
    }
  }
}

// ---------------------------------------------------------------------------
// Low-Level LE, UTF-8, & Strict Type / Range Guards
// ---------------------------------------------------------------------------

const isByteInt = (v) => Number.isInteger(v) && v >= 0 && v <= 255;
const isI31NonNeg = (v) => Number.isSafeInteger(v) && v >= 0 && v <= 0x7fffffff;
const isI32Int = (v) => Number.isSafeInteger(v) && v >= -0x80000000 && v <= 0x7fffffff;

export const isI61 = (v) => typeof v === 'bigint' && v >= I61_MIN && v <= I61_MAX;
export const isU60 = (v) => typeof v === 'bigint' && v >= 0n && v <= U60_MAX;

/** Enforce strict signed 61-bit BigInt range before encoding or passing to Wasm. */
export function assertI61(v, label = 'i64') {
  if (typeof v !== 'bigint') throw new AlienDBError('bad-argument', `${label}: expected bigint`);
  if (v < I61_MIN || v > I61_MAX) {
    throw new AlienDBError('bad-argument', `${label}: integer outside signed 61-bit range [-2^60, 2^60 - 1]`);
  }
  return v;
}

/** Enforce strict unsigned 60-bit BigInt range [0, 2^60 - 1]. */
export function assertU60(v, label = 'u60') {
  if (typeof v !== 'bigint') throw new AlienDBError('bad-argument', `${label}: expected bigint`);
  if (v < 0n || v > U60_MAX) {
    throw new AlienDBError('bad-argument', `${label}: integer outside unsigned 60-bit range [0, 2^60 - 1]`);
  }
  return v;
}

const textEncoder = new TextEncoder();
const textDecoderFatal = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const f64Scratch = new ArrayBuffer(8);
const f64View = new DataView(f64Scratch);
const f64Bytes = new Uint8Array(f64Scratch);

export const readU16LE = (b, o) => (b[o] | (b[o + 1] << 8)) >>> 0;
export const readU32LE = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
export const writeU16LE = (b, o, v) => { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; };
export const writeU32LE = (b, o, v) => {
  b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; b[o + 2] = (v >>> 16) & 0xff; b[o + 3] = (v >>> 24) & 0xff;
};
export const writeU64LE = (b, o, v) => {
  const u = BigInt.asUintN(64, BigInt(v));
  writeU32LE(b, o, Number(u & 0xffffffffn) >>> 0);
  writeU32LE(b, o + 4, Number((u >> 32n) & 0xffffffffn) >>> 0);
};
export const readU64LE = (b, o) => BigInt(readU32LE(b, o)) | (BigInt(readU32LE(b, o + 4)) << 32n);

function readI61LE(b, o) {
  const lo = readU32LE(b, o), hi = readU32LE(b, o + 4), top4 = (hi & 0xf0000000) >>> 0;
  if (top4 === 0) return (BigInt(hi) << 32n) | BigInt(lo);
  if (top4 === 0xf0000000) return I61_MIN + ((BigInt(hi & 0x0fffffff) << 32n) | BigInt(lo));
  return null;
}

function readU60LE(b, o) {
  const lo = readU32LE(b, o), hi = readU32LE(b, o + 4);
  return (hi & 0xf0000000) !== 0 ? -1n : (BigInt(hi) << 32n) | BigInt(lo);
}

function readI64SignedLE(b, o) {
  return BigInt.asIntN(64, readU64LE(b, o));
}

function assertWellFormedString(s) {
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdfff) {
      if (c <= 0xdbff && i + 1 < s.length) {
        const n = s.charCodeAt(i + 1);
        if (n >= 0xdc00 && n <= 0xdfff) { i++; continue; }
      }
      throwProtoErr(11);
    }
  }
}

// ---------------------------------------------------------------------------
// Castagnoli CRC32C & Error-Status Mapping (Routed via web_codec.wasm)
// ---------------------------------------------------------------------------

let _crcTbl = null;
function crcFallback(seed, bytes, off, len) {
  if (!_crcTbl) {
    _crcTbl = new Uint32Array(256);
    for (let i = 0; i < 256; i++) {
      let c = i;
      for (let k = 0; k < 8; k++) c = (c & 1) ? (0x82f63b78 ^ (c >>> 1)) : (c >>> 1);
      _crcTbl[i] = c >>> 0;
    }
  }
  let crc = (seed ^ 0xffffffff) >>> 0;
  for (let i = off, end = off + len; i < end; i++) crc = _crcTbl[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

/** Incrementally update a running Castagnoli CRC32C over bytes[offset .. offset + length). */
export function crc32cUpdate(seed, bytes, offset = 0, length = bytes.byteLength - offset, wipeScratch = false) {
  const start = Math.max(0, offset | 0);
  const end = Math.min(bytes.byteLength, start + Math.max(0, length | 0));
  const rem0 = end - start;
  if (rem0 <= 0) return seed >>> 0;
  const wc = getWc();
  if (!wc) return crcFallback(seed, bytes, start, rem0);
  let cur = seed >>> 0, pos = start, rem = rem0;
  while (rem > 0) {
    const chunk = Math.min(65536, rem);
    cur = wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, chunk).set(bytes.subarray(pos, pos + chunk));
      return w.e.adm_web_crc32c_update(cur, w.ioPtr, chunk) >>> 0;
    }, wipeScratch ? chunk : 0, 0);
    pos += chunk;
    rem -= chunk;
  }
  return cur;
}

/** Compute Castagnoli CRC32C over bytes[offset .. offset + length). */
export function crc32c(bytes, offset = 0, length = bytes.byteLength - offset) {
  return crc32cUpdate(0, bytes, offset, length);
}

/** Map an ADMR status code to a typed DbErrorCode (matches step_codec.aln & engine.aln). */
export function errorCodeFromStatus(s) {
  if (!isI32Int(s)) return 'protocol-error';
  const wc = getWc();
  if (wc) {
    const id = wcRun(wc, (w) => w.e.adm_web_error_code_id(s));
    return ERR_NAMES[id] || 'protocol-error';
  }
  if (s === 901 || s === 910 || s === 101 || s === 201 || s === 202) return 'bad-argument';
  if (s === 902 || s === 903 || s === 106 || s === 206) return 'invalid-state';
  if (s >= 904 && s <= 908) return ERR_NAMES[s - 901];
  if (s === 909 || s === 105) return 'handle-poisoned';
  if (s === 911) return 'duplicate-key';
  if (s === 912 || s === 103) return 'not-found';
  if (s === 913) return 'busy';
  if (s === 914 || s === 112 || s === 207 || (s >= 401 && s <= 412)) return 'database-corrupt';
  if (s === 102) return 'schema-error';
  if (s === 104) return 'read-only';
  if (s === 107 || s === 109) return 'maintenance-required';
  if (s === 108) return 'persist-backlog';
  if (s === 110) return 'storage-full';
  if (s === 111 || s === 1) return 'capacity-exceeded';
  if (s === 113 || (s >= 203 && s <= 205)) return 'limit-exceeded';
  if (s === 114) return 'internal-error';
  return 'protocol-error';
}

// ---------------------------------------------------------------------------
// ADMQ / ADMR v1 Protocol Codec (Zero-Alloc Wasm32 + Re-entrancy / SAB Safe)
// ---------------------------------------------------------------------------

/** Compute persistent 256 MiB wasm32 decode budget matching proto.aln `admq-wasm-budget`. */
export function admqWasmBudget(rawLen, callerBudget = ADMP_WASM_TOTAL_CAP) {
  if (!Number.isSafeInteger(rawLen) || rawLen < 0 || !Number.isSafeInteger(callerBudget) || callerBudget < 0) return 0;
  const wc = getWc();
  if (wc) {
    const r = Math.min(rawLen, ADMP_WASM_TOTAL_CAP + 1);
    const c = Math.min(callerBudget, ADMP_WASM_TOTAL_CAP);
    return wcRun(wc, (w) => w.e.adm_web_proto_query(0, r, c));
  }
  const cap = Math.max(0, ADMP_WASM_TOTAL_CAP - rawLen);
  return callerBudget < cap ? callerBudget : cap;
}

export function admqOpValid(op) {
  if (!isI31NonNeg(op)) return false;
  const wc = getWc();
  if (wc) return wcRun(wc, (w) => w.e.adm_web_proto_query(1, op, 0)) === 1;
  return (op >= 1 && op <= 10) || (op >= 16 && op <= 21) || (op >= 32 && op <= 34) ||
    (op >= 48 && op <= 52) || (op >= 64 && op <= 72);
}

export function admrStatusValid(status) {
  if (!isI31NonNeg(status)) return false;
  const wc = getWc();
  if (wc) return wcRun(wc, (w) => w.e.adm_web_proto_query(2, status, 0)) === 1;
  return status >= 0 && status < 65536;
}

function measureMv(v, depth, room, strs) {
  if (depth > ADMP_MAX_DEPTH) throwProtoErr(13);
  let size;
  if (v === null || typeof v === 'boolean') size = 1;
  else if (typeof v === 'bigint') { assertI61(v, 'admp integer'); size = 9; }
  else if (typeof v === 'number') { if (!Number.isFinite(v)) throwProtoErr(10); size = 9; }
  else if (typeof v === 'string') {
    assertWellFormedString(v);
    const u = textEncoder.encode(v);
    size = 5 + u.byteLength;
    if (size > room) throwProtoErr(1);
    strs.push(u);
  } else if (v instanceof Uint8Array) size = 5 + v.byteLength;
  else if (Array.isArray(v)) {
    if (v.length > ADMP_MAX_LIST_ITEMS) throwProtoErr(12);
    if (5 > room) throwProtoErr(1);
    let acc = 5;
    for (let i = 0; i < v.length; i++) acc += measureMv(v[i], depth + 1, room - acc, strs);
    size = acc;
  } else throw new AlienDBError('bad-argument', `admp: unencodable value type ${typeof v}`, 16);
  if (size > room) throwProtoErr(1);
  return size;
}

function writeMv(out, off, v, strs, cur) {
  if (v === null) { out[off] = 0; return off + 1; }
  if (typeof v === 'boolean') { out[off] = v ? 2 : 1; return off + 1; }
  if (typeof v === 'bigint') { out[off] = 3; writeU64LE(out, off + 1, v); return off + 9; }
  if (typeof v === 'number') { out[off] = 4; f64View.setFloat64(0, v, true); out.set(f64Bytes, off + 1); return off + 9; }
  if (typeof v === 'string') {
    const u = strs[cur.i++];
    out[off] = 5; writeU32LE(out, off + 1, u.byteLength); out.set(u, off + 5);
    return off + 5 + u.byteLength;
  }
  if (v instanceof Uint8Array) {
    out[off] = 6; writeU32LE(out, off + 1, v.byteLength); out.set(v, off + 5);
    return off + 5 + v.byteLength;
  }
  out[off] = 7; writeU32LE(out, off + 1, v.length);
  let p = off + 5;
  for (let i = 0; i < v.length; i++) p = writeMv(out, p, v[i], strs, cur);
  return p;
}

function materializeMv(raw, off) {
  const tag = raw[off], p = off + 1;
  if (tag === 0) return { val: null, next: p };
  if (tag === 1) return { val: false, next: p };
  if (tag === 2) return { val: true, next: p };
  if (tag === 3) return { val: readI61LE(raw, p), next: p + 8 };
  if (tag === 4) { f64Bytes.set(raw.subarray(p, p + 8), 0); return { val: f64View.getFloat64(0, true), next: p + 8 }; }
  if (tag === 5 || tag === 6) {
    const n = readU32LE(raw, p), s = p + 4, sl = raw.slice(s, s + n);
    return { val: tag === 6 ? sl : textDecoderFatal.decode(sl), next: s + n };
  }
  const cnt = readU32LE(raw, p), items = new Array(cnt);
  let cur = p + 4;
  for (let i = 0; i < cnt; i++) { const e = materializeMv(raw, cur); items[i] = e.val; cur = e.next; }
  return { val: items, next: cur };
}

function encodeMsg(isReq, code, body) {
  const limit = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  const strs = [];
  const bodyLen = measureMv(body, 1, limit - 20, strs);
  const total = bodyLen + 20;
  // Serialize into an owned JS Uint8Array first so user getters cannot corrupt Wasm scratch.
  const out = new Uint8Array(total);
  writeMv(out, 16, body, strs, { i: 0 });
  const wc = getWc();
  if (wc && total <= wc.ioCap) {
    return wcRun(wc, (w) => {
      const mem = wcMemU8(w, w.ioPtr, total);
      mem.set(out.subarray(16, 16 + bodyLen), 16);
      const rc = w.e.adm_web_admp_frame(isReq ? 1 : 0, code, w.ioPtr, bodyLen, w.ioCap);
      if (rc < 0) throwProtoErr(-rc);
      out.set(wcMemU8(w, w.ioPtr, total));
      return out;
    });
  }
  writeU32LE(out, 0, isReq ? 0x514d4441 : 0x524d4441);
  writeU32LE(out, 4, ADMP_VERSION);
  writeU32LE(out, 8, total);
  writeU32LE(out, 12, code);
  writeU32LE(out, total - 4, crc32c(out, 0, total - 4));
  return out;
}

/** Encode an ADMQ v1 request message. */
export const admqEncode = (op, body) => encodeMsg(true, op, body);

/** Encode an ADMR v1 response message. */
export const admrEncode = (status, body) => encodeMsg(false, status, body);

/** Compute decoded heap charge of an Mv tree matching proto.aln `mv-heap-charge`. */
export function mvHeapCharge(v, cap = ADMP_MAX_HEAP_BYTES) {
  if (!Number.isSafeInteger(cap)) return ADMP_MAX_HEAP_BYTES + 1;
  if (cap < 0) return ADMP_VALUE_CHARGE;
  const eff = Math.min(cap, ADMP_MAX_HEAP_BYTES);
  if (eff < ADMP_VALUE_CHARGE) return cap + 1;
  const wc = getWc();
  if (wc) {
    const strs = [];
    let bodyLen;
    try { bodyLen = measureMv(v, 1, ADMQ_MAX_BYTES - 20, strs); } catch { return cap + 1; }
    if (bodyLen <= wc.ioCap) {
      const owned = new Uint8Array(bodyLen);
      writeMv(owned, 0, v, strs, { i: 0 });
      const ch = wcRun(wc, (w) => {
        wcMemU8(w, w.ioPtr, bodyLen).set(owned);
        return w.e.adm_web_mv_heap_charge(w.ioPtr, bodyLen, w.ioCap, eff);
      });
      return ch >= 0 && ch <= eff ? ch : cap + 1;
    }
  }
  const walk = (x, rem, d) => {
    if (rem < 0 || d > ADMP_MAX_DEPTH) return -1;
    if (x === null || typeof x === 'boolean') return rem;
    if (typeof x === 'bigint') return isI61(x) ? rem : -1;
    if (typeof x === 'number') return Number.isFinite(x) ? rem : -1;
    if (typeof x === 'string') {
      try { assertWellFormedString(x); } catch { return -1; }
      const bc = (textEncoder.encode(x).byteLength + 8) & ~7;
      return bc > rem ? -1 : rem - bc;
    }
    if (x instanceof Uint8Array) {
      const bc = (x.byteLength + 8) & ~7;
      return bc > rem ? -1 : rem - bc;
    }
    if (Array.isArray(x)) {
      if (x.length > ADMP_MAX_LIST_ITEMS || ADMP_SLOT_CHARGE > rem) return -1;
      const r1 = rem - ADMP_SLOT_CHARGE;
      if (x.length > Math.floor(r1 / ADMP_VALUE_CHARGE)) return -1;
      let cur = r1 - x.length * ADMP_VALUE_CHARGE;
      for (let i = 0; i < x.length; i++) if ((cur = walk(x[i], cur, d + 1)) < 0) return -1;
      return cur;
    }
    return -1;
  };
  const rem = walk(v, eff - ADMP_VALUE_CHARGE, 1);
  return rem >= 0 ? eff - rem : cap + 1;
}

function decodeMvFallback(raw, end, off, depth, st, rsv) {
  if (off >= end - rsv) throwProtoErr(7);
  const tag = raw[off], p = off + 1;
  if (tag === 0) return { val: null, next: p };
  if (tag === 1) return { val: false, next: p };
  if (tag === 2) return { val: true, next: p };
  if (tag === 3) {
    if (p + 8 > end - rsv) throwProtoErr(7);
    const n = readI61LE(raw, p);
    if (n === null) throwProtoErr(9);
    return { val: n, next: p + 8 };
  }
  if (tag === 4) {
    if (p + 8 > end - rsv) throwProtoErr(7);
    if ((readU32LE(raw, p + 4) & 0x7ff00000) === 0x7ff00000) throwProtoErr(10);
    f64Bytes.set(raw.subarray(p, p + 8), 0);
    return { val: f64View.getFloat64(0, true), next: p + 8 };
  }
  if (tag === 5 || tag === 6) {
    if (p + 4 > end - rsv) throwProtoErr(7);
    const n = readU32LE(raw, p), s = p + 4;
    if (n > end - s - rsv) throwProtoErr(7);
    const bc = (n + 8) & ~7;
    if (bc > st.left) throwProtoErr(14);
    st.left -= bc;
    const sl = raw.slice(s, s + n);
    if (tag === 6) return { val: sl, next: s + n };
    try { return { val: textDecoderFatal.decode(sl), next: s + n }; } catch { throwProtoErr(11); }
  }
  if (tag === 7) {
    if (p + 4 > end - rsv) throwProtoErr(7);
    const cnt = readU32LE(raw, p), s = p + 4;
    if (cnt > ADMP_MAX_LIST_ITEMS) throwProtoErr(12);
    if (cnt > end - s - rsv) throwProtoErr(7);
    const need = ADMP_SLOT_CHARGE + cnt * ADMP_VALUE_CHARGE;
    if (need > st.left) throwProtoErr(14);
    st.left -= need;
    if (cnt === 0) return { val: [], next: s };
    if (depth >= ADMP_MAX_DEPTH) throwProtoErr(13);
    const items = new Array(cnt);
    let cur = s;
    for (let i = 0; i < cnt; i++) {
      const el = decodeMvFallback(raw, end, cur, depth + 1, st, rsv + (cnt - i - 1));
      items[i] = el.val; cur = el.next;
    }
    return { val: items, next: cur };
  }
  throwProtoErr(8);
}

function decodeMsg(raw, isReq, budget = ADMP_MAX_HEAP_BYTES) {
  if (!(raw instanceof Uint8Array)) throwProtoErr(2);
  const n = raw.byteLength, lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (n > lim) throwProtoErr(1);
  if (n < ADMP_MIN_BYTES) throwProtoErr(2);
  // Snapshot once into an owned Uint8Array to eliminate SharedArrayBuffer TOCTOU races.
  const snap = new Uint8Array(n);
  snap.set(raw);
  const effBud = !Number.isSafeInteger(budget) || budget < 0 ? -1 : Math.min(budget, ADMP_MAX_HEAP_BYTES);
  const wc = getWc();
  if (wc && n <= wc.ioCap) {
    const rc = wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, n).set(snap);
      return w.e.adm_web_admp_validate(isReq ? 1 : 0, w.ioPtr, n, effBud);
    });
    if (rc < 0) throwProtoErr(-rc);
    return { code: readU32LE(snap, 12), body: materializeMv(snap, 16).val };
  }
  if (readU32LE(snap, 8) !== n) throwProtoErr(2);
  if (readU32LE(snap, 0) !== (isReq ? 0x514d4441 : 0x524d4441)) throwProtoErr(3);
  if (readU32LE(snap, 4) !== ADMP_VERSION) throwProtoErr(4);
  if (readU32LE(snap, n - 4) !== crc32c(snap, 0, n - 4)) throwProtoErr(5);
  const code = readU32LE(snap, 12);
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  const eff = effBud < 0 ? -1 : Math.min(effBud, ADMP_MAX_HEAP_BYTES, Math.max(0, ADMP_MAX_TOTAL_BYTES - n));
  if (eff < ADMP_VALUE_CHARGE) throwProtoErr(14);
  const res = decodeMvFallback(snap, n - 4, 16, 1, { left: eff - ADMP_VALUE_CHARGE }, 0);
  if (res.next !== n - 4) throwProtoErr(15);
  return { code, body: res.val };
}

/** Fail-closed decode of an ADMQ v1 request message. */
export const admqDecode = (raw, budget = ADMP_MAX_HEAP_BYTES) => decodeMsg(raw, true, budget);

/** Fail-closed decode of an ADMR v1 response message. */
export const admrDecode = (raw, budget = ADMP_MAX_HEAP_BYTES) => decodeMsg(raw, false, budget);

// ---------------------------------------------------------------------------
// Name, Edition, Boot ID, Durability, & Engine Filename Validators (store.aln)
// ---------------------------------------------------------------------------

function wcCheckStr(wc, kind, s, maxBytes) {
  if (typeof s !== 'string' || s.length === 0 || s.length > maxBytes) return false;
  const u = textEncoder.encode(s);
  if (u.byteLength > maxBytes) return false;
  return wcRun(wc, (w) => {
    wcMemU8(w, w.ioPtr, u.byteLength).set(u);
    return w.e.adm_web_check_str(kind, w.ioPtr, u.byteLength) === 1;
  });
}

const U60_DEC = '1152921504606846975';
const isU60Dec = (s, zero) => /^(0|[1-9][0-9]{0,18})$/.test(s) && (zero || s !== '0') && (s.length < 19 || s <= U60_DEC);

/** Validate raw database name: 1..120 ASCII chars in [A-Za-z0-9_-]. */
export function isValidDbName(s) {
  const wc = getWc();
  return wc ? wcCheckStr(wc, 0, s, STORE_MAX_NAME_BYTES) : typeof s === 'string' && /^[A-Za-z0-9_-]{1,120}$/.test(s);
}

/** Encode a valid raw DB name into its case-safe `+`-encoded directory name (<= 240 B). */
export function encodeDbName(name) {
  if (typeof name !== 'string' || name.length < 1 || name.length > STORE_MAX_NAME_BYTES) {
    throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])');
  }
  const wc = getWc();
  if (wc) {
    const u = textEncoder.encode(name);
    if (u.byteLength > STORE_MAX_NAME_BYTES) {
      throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])');
    }
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, u.byteLength).set(u);
      const n = w.e.adm_web_encode_name(w.ioPtr, u.byteLength, w.outPtr, w.outCap);
      if (n < 1) throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])');
      return textDecoderFatal.decode(wcMemU8(w, w.outPtr, n));
    });
  }
  if (!isValidDbName(name)) {
    throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])');
  }
  return name.replace(/[A-Z]/g, (ch) => '+' + ch.toLowerCase());
}

/** Validate a canonical `+`-encoded DB name matching lib/db_mobile/store.aln `enc-name-valid-p`. */
export function isValidEncodedName(s) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 1, s, STORE_MAX_ENC_NAME_BYTES);
  if (typeof s !== 'string' || s.length < 1 || s.length > STORE_MAX_ENC_NAME_BYTES) return false;
  if (!/^(?:\+[a-z]|[a-z0-9_-])+$/.test(s)) return false;
  const plusCount = (s.match(/\+/g) || []).length;
  const dec = s.length - plusCount;
  return dec >= 1 && dec <= STORE_MAX_NAME_BYTES;
}

export const isValidEditionId = (s) => {
  const wc = getWc();
  return wc ? wcCheckStr(wc, 2, s, 16) : typeof s === 'string' && /^[0-9a-f]{16}$/.test(s);
};
export const isValidEditionDir = (s) => {
  const wc = getWc();
  return wc ? wcCheckStr(wc, 3, s, 19) : typeof s === 'string' && /^ed-[0-9a-f]{16}$/.test(s);
};

export function isValidBootId(s) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 4, s, STORE_MAX_BOOT_BYTES);
  return typeof s === 'string' && s.length >= 1 && s.length <= STORE_MAX_BOOT_BYTES &&
    s !== '.' && s !== '..' && s.toLowerCase() !== 'unknown' && /^[A-Za-z0-9._:-]+$/.test(s);
}

export function isDurabilityValid(mode, cls) {
  if (!isByteInt(mode) || !isByteInt(cls)) return false;
  const wc = getWc();
  if (wc) return wcRun(wc, (w) => w.e.adm_web_proto_query(3, mode, cls)) === 1;
  return (mode === 0 && cls === 0) || ((mode === 1 || mode === 2) && (cls === 1 || cls === 2));
}

export function isLogFileName(f) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 5, f, 32);
  return typeof f === 'string' && f.length <= 32 && f.startsWith('log-') && f.endsWith('.adml') &&
    isU60Dec(f.slice(4, -5), false);
}

export function isSegFileName(f) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 6, f, 32);
  if (typeof f !== 'string' || f.length > 32 || !f.startsWith('seg-') || !f.endsWith('.adms')) return false;
  const mid = f.slice(4, -5), d = mid.indexOf('-');
  return d > 0 && isU60Dec(mid.slice(0, d), false) && isU60Dec(mid.slice(d + 1), true);
}

export function isEngineFileName(f) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 7, f, 32);
  return f === 'manifest.0' || f === 'manifest.1' || f === 'genesis.adms' || isLogFileName(f) || isSegFileName(f);
}

export function isPostCreateEngineFile(f) {
  const wc = getWc();
  if (wc) return wcCheckStr(wc, 8, f, 32);
  return isEngineFileName(f) && f !== 'manifest.0' && f !== 'manifest.1' && f !== 'genesis.adms' && f !== 'log-1.adml';
}

// ---------------------------------------------------------------------------
// Adapter Binary Record Codecs: ADMK, ADMT, ADMD, ADMF (store.aln via Wasm32)
// ---------------------------------------------------------------------------

function wcEncodeRec(wc, kind, b0, cls, hb, edId, encName, bootId = '') {
  if (!isByteInt(b0) || !isByteInt(cls) || typeof edId !== 'string' || typeof encName !== 'string' || typeof bootId !== 'string') {
    throw new AlienDBError('bad-argument', 'invalid adapter record parameters');
  }
  if ((kind === 0 || kind === 1) && (!isU60(hb) || hb < 1n)) {
    throw new AlienDBError('bad-argument', 'invalid adapter record heapBudget');
  }
  const edU = textEncoder.encode(edId), nmU = textEncoder.encode(encName), bidU = textEncoder.encode(bootId);
  if (edU.byteLength > 16 || nmU.byteLength > STORE_MAX_ENC_NAME_BYTES || bidU.byteLength > STORE_MAX_BOOT_BYTES) {
    throw new AlienDBError('bad-argument', 'adapter record field exceeds maximum byte length');
  }
  const reqLen = 20 + edU.byteLength + nmU.byteLength + bidU.byteLength;
  return wcRun(wc, (w) => {
    const mem = wcMemU8(w, w.ioPtr, reqLen);
    mem.fill(0, 0, 20);
    mem[0] = b0; mem[1] = cls;
    writeU16LE(mem, 4, edU.byteLength); writeU16LE(mem, 6, nmU.byteLength);
    writeU64LE(mem, 8, kind === 0 || kind === 1 ? hb : 0n); writeU16LE(mem, 16, bidU.byteLength);
    mem.set(edU, 20); mem.set(nmU, 20 + edU.byteLength); mem.set(bidU, 20 + edU.byteLength + nmU.byteLength);
    const n = w.e.adm_web_rec_encode(kind, w.ioPtr, reqLen, w.outPtr, w.outCap);
    if (n < 1) throw new AlienDBError('bad-argument', 'invalid adapter record parameters');
    return wcMemU8(w, w.outPtr, n).slice();
  });
}

function wcDecodeRec(wc, kind, b, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength > 404 || typeof expEd !== 'string' || typeof expName !== 'string') {
    return null;
  }
  const edU = textEncoder.encode(expEd), nmU = textEncoder.encode(expName);
  if (edU.byteLength > 16 || nmU.byteLength > STORE_MAX_ENC_NAME_BYTES) return null;
  const expLen = 4 + edU.byteLength + nmU.byteLength;
  return wcRun(wc, (w) => {
    const mem = wcMemU8(w, w.ioPtr, b.byteLength + expLen);
    mem.set(b, 0);
    const expPtr = w.ioPtr + b.byteLength;
    writeU16LE(mem, b.byteLength, edU.byteLength); writeU16LE(mem, b.byteLength + 2, nmU.byteLength);
    mem.set(edU, b.byteLength + 4); mem.set(nmU, b.byteLength + 4 + edU.byteLength);
    if (w.e.adm_web_rec_decode(kind, w.ioPtr, b.byteLength, expPtr, expLen, w.outPtr, w.outCap) !== 0) return null;
    const out = wcMemU8(w, w.outPtr, w.outCap);
    if (kind === 0 || kind === 1) return { mode: out[0], cls: out[1], heapBudget: readU64LE(out, 8), edId: expEd, encName: expName };
    if (kind === 2) return { mode: out[0], cls: out[1], edId: expEd, encName: expName };
    const bl = readU32LE(out, 4);
    return { bootKnown: out[0] === 1, bootId: textDecoderFatal.decode(out.subarray(16, 16 + bl)), edId: expEd, encName: expName };
  });
}

function fallbackRecEnc(magicU32, bodyLen, fill) {
  const out = new Uint8Array(bodyLen + 4);
  writeU32LE(out, 0, magicU32); writeU32LE(out, 4, STORE_REC_VERSION);
  fill(out);
  writeU32LE(out, bodyLen, crc32c(out, 0, bodyLen));
  return out;
}

function fallbackRecCheck(b, magicU32, total) {
  return b instanceof Uint8Array && b.byteLength === total && readU32LE(b, 0) === magicU32 &&
    readU32LE(b, 4) === STORE_REC_VERSION && readU32LE(b, total - 4) === crc32c(b, 0, total - 4);
}

function decodeUtf8OrNull(bytes) {
  try { return textDecoderFatal.decode(bytes); } catch { return null; }
}

function decodeCreationRecFallback(b, magicU32, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength < 43) return null;
  const nl = readU16LE(b, 20);
  if (!fallbackRecCheck(b, magicU32, 42 + nl) || readU16LE(b, 10) !== 0) return null;
  const mode = b[8], cls = b[9], hb = readU60LE(b, 12);
  const edId = decodeUtf8OrNull(b.subarray(22, 38));
  const encName = decodeUtf8OrNull(b.subarray(38, 38 + nl));
  if (edId === null || encName === null) return null;
  return isDurabilityValid(mode, cls) && hb >= 1n && edId === expEd && encName === expName &&
    isValidEditionId(edId) && isValidEncodedName(encName) ? { mode, cls, heapBudget: hb, edId, encName } : null;
}

/** Encode `.created` (ADMK) record byte-identically to lib/db_mobile/store.aln. */
export function admkEncode(r) {
  if (!r || typeof r !== 'object') throw new AlienDBError('bad-argument', 'invalid ADMK creation record parameters');
  const wc = getWc();
  if (wc) return wcEncodeRec(wc, 0, r.mode, r.cls, r.heapBudget, r.edId, r.encName);
  if (!isDurabilityValid(r.mode, r.cls) || !isU60(r.heapBudget) || r.heapBudget < 1n ||
      !isValidEditionId(r.edId) || !isValidEncodedName(r.encName)) {
    throw new AlienDBError('bad-argument', 'invalid ADMK creation record parameters');
  }
  return fallbackRecEnc(0x4b4d4441, 38 + r.encName.length, (o) => {
    o[8] = r.mode; o[9] = r.cls; writeU64LE(o, 12, r.heapBudget); writeU16LE(o, 20, r.encName.length);
    o.set(textEncoder.encode(r.edId), 22); o.set(textEncoder.encode(r.encName), 38);
  });
}

/** Decode and validate `.created` (ADMK) against expected edId & encName; returns null if invalid. */
export function admkDecode(b, expEd, expName) {
  const wc = getWc();
  return wc ? wcDecodeRec(wc, 0, b, expEd, expName) : decodeCreationRecFallback(b, 0x4b4d4441, expEd, expName);
}

/** Encode `.stable` (ADMT) record byte-identically to lib/db_mobile/store.aln. */
export function admtEncode(r) {
  if (!r || typeof r !== 'object') throw new AlienDBError('bad-argument', 'invalid ADMT stable record parameters');
  const wc = getWc();
  if (wc) return wcEncodeRec(wc, 1, r.mode, r.cls, r.heapBudget, r.edId, r.encName);
  const o = admkEncode(r);
  writeU32LE(o, 0, 0x544d4441); writeU32LE(o, o.byteLength - 4, crc32c(o, 0, o.byteLength - 4));
  return o;
}

/** Decode and validate `.stable` (ADMT) against expected edId & encName; returns null if invalid. */
export function admtDecode(b, expEd, expName) {
  const wc = getWc();
  return wc ? wcDecodeRec(wc, 1, b, expEd, expName) : decodeCreationRecFallback(b, 0x544d4441, expEd, expName);
}

/** Encode `.destroying` (ADMD) record byte-identically to lib/db_mobile/store.aln. */
export function admdEncode(r) {
  if (!r || typeof r !== 'object') throw new AlienDBError('bad-argument', 'invalid ADMD destroy record parameters');
  const wc = getWc();
  if (wc) return wcEncodeRec(wc, 2, r.mode, r.cls, 0n, r.edId, r.encName);
  if (!isDurabilityValid(r.mode, r.cls) || !isValidEditionId(r.edId) || !isValidEncodedName(r.encName)) {
    throw new AlienDBError('bad-argument', 'invalid ADMD destroy record parameters');
  }
  return fallbackRecEnc(0x444d4441, 30 + r.encName.length, (o) => {
    o[8] = r.mode; o[9] = r.cls; writeU16LE(o, 12, r.encName.length);
    o.set(textEncoder.encode(r.edId), 14); o.set(textEncoder.encode(r.encName), 30);
  });
}

/** Decode and validate `.destroying` (ADMD) against expected edId & encName; returns null if invalid. */
export function admdDecode(b, expEd, expName) {
  const wc = getWc();
  if (wc) return wcDecodeRec(wc, 2, b, expEd, expName);
  if (!(b instanceof Uint8Array) || b.byteLength < 35) return null;
  const nl = readU16LE(b, 12);
  if (!fallbackRecCheck(b, 0x444d4441, 34 + nl) || readU16LE(b, 10) !== 0) return null;
  const mode = b[8], cls = b[9];
  const edId = decodeUtf8OrNull(b.subarray(14, 30)), encName = decodeUtf8OrNull(b.subarray(30, 30 + nl));
  if (edId === null || encName === null) return null;
  return isDurabilityValid(mode, cls) && edId === expEd && encName === expName &&
    isValidEditionId(edId) && isValidEncodedName(encName) ? { mode, cls, edId, encName } : null;
}

/** Encode `.write-failed` (ADMF) record byte-identically to lib/db_mobile/store.aln. */
export function admfEncode(r) {
  if (!r || typeof r !== 'object') throw new AlienDBError('bad-argument', 'invalid ADMF write-failed record parameters');
  const bk = Boolean(r.bootKnown), bid = r.bootId ?? '';
  const wc = getWc();
  if (wc) return wcEncodeRec(wc, 3, bk ? 1 : 0, 0, 0n, r.edId, r.encName, bid);
  if (!isValidEditionId(r.edId) || !isValidEncodedName(r.encName) || (bk ? !isValidBootId(bid) : bid.length !== 0)) {
    throw new AlienDBError('bad-argument', 'invalid ADMF write-failed record parameters');
  }
  return fallbackRecEnc(0x464d4441, 32 + r.encName.length + bid.length, (o) => {
    o[8] = bk ? 1 : 0; writeU16LE(o, 12, r.encName.length); writeU16LE(o, 14, bid.length);
    o.set(textEncoder.encode(r.edId), 16); o.set(textEncoder.encode(r.encName), 32);
    if (bid.length) o.set(textEncoder.encode(bid), 32 + r.encName.length);
  });
}

/** Decode and validate `.write-failed` (ADMF) against expected edId & encName; returns null if invalid. */
export function admfDecode(b, expEd, expName) {
  const wc = getWc();
  if (wc) return wcDecodeRec(wc, 3, b, expEd, expName);
  if (!(b instanceof Uint8Array) || b.byteLength < 37) return null;
  const nl = readU16LE(b, 12), bl = readU16LE(b, 14);
  if (!fallbackRecCheck(b, 0x464d4441, 36 + nl + bl) || b[9] || b[10] || b[11] || (b[8] !== 0 && b[8] !== 1)) return null;
  const edId = decodeUtf8OrNull(b.subarray(16, 32));
  const encName = decodeUtf8OrNull(b.subarray(32, 32 + nl));
  const bootId = decodeUtf8OrNull(b.subarray(32 + nl, 32 + nl + bl));
  if (edId === null || encName === null || bootId === null) return null;
  if (edId !== expEd || encName !== expName || !isValidEditionId(edId) || !isValidEncodedName(encName)) return null;
  if (b[8] === 0 ? bl !== 0 : !isValidBootId(bootId)) return null;
  return { bootKnown: b[8] === 1, bootId, edId, encName };
}

// ---------------------------------------------------------------------------
// ADMN Manifest, ADMS/ADRS Structural Validators, & Edition State Machine
// ---------------------------------------------------------------------------

/** Extract { generation, mode, cls, heapBudget } from a structurally valid 64 KiB ADMN slot, or null. */
export function parseAdmnSlotHeader(slot) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== ADMN_SLOT_BYTES) return null;
  const wc = getWc();
  if (wc) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, ADMN_SLOT_BYTES).set(slot);
      if (w.e.adm_web_admn_slot_header(w.ioPtr, ADMN_SLOT_BYTES, w.outPtr, w.outCap) !== 0) return null;
      const out = wcMemU8(w, w.outPtr, 24);
      return { generation: readU64LE(out, 0), mode: out[8], cls: out[9], heapBudget: readI64SignedLE(out, 16) };
    });
  }
  if (readU32LE(slot, 0) !== 0x4e4d4441 || readU32LE(slot, 4) !== ADMN_VERSION) return null;
  if (readU32LE(slot, ADMN_SLOT_BYTES - 4) !== crc32c(slot, 0, ADMN_SLOT_BYTES - 4)) return null;
  const generation = readU60LE(slot, 8), mode = slot[16], cls = slot[17];
  if (generation < 1n || !isDurabilityValid(mode, cls)) return null;
  return { generation, mode, cls, heapBudget: readU60LE(slot, 20) };
}

export const isAdmnStructurallyValid = (slot) => parseAdmnSlotHeader(slot) !== null;

/** True iff bytes is a 64 KiB ADMN v1 slot with ADME v1 seal flag + non-zero suite bits. */
export function isSealedManifestSlotBytes(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength !== ADMN_SLOT_BYTES) return false;
  const wc = getWc();
  if (wc) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, ADMN_SLOT_BYTES).set(bytes);
      return w.e.adm_web_admn_is_sealed(w.ioPtr, ADMN_SLOT_BYTES) === 1;
    });
  }
  if (readU32LE(bytes, 0) !== 0x4e4d4441 || readU32LE(bytes, 4) !== ADMN_VERSION) return false;
  const flags = readU16LE(bytes, 18);
  return (flags & 1) !== 0 && (flags & 0x000e) !== 0;
}

/** Parse expected SegEntry length & CRC32C for segName from a 64 KiB ADMN manifest slot. */
export function findManifestSegMeta(slot, segName) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== ADMN_SLOT_BYTES ||
      typeof segName !== 'string' || segName.length === 0 || segName.length > 32) return null;
  const enc = textEncoder.encode(segName);
  if (enc.byteLength === 0 || enc.byteLength > 32) return null;
  const wc = getWc();
  if (wc) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, ADMN_SLOT_BYTES).set(slot);
      wcMemU8(w, w.ioPtr + ADMN_SLOT_BYTES, enc.byteLength).set(enc);
      if (w.e.adm_web_admn_find_seg_meta(w.ioPtr, ADMN_SLOT_BYTES, w.ioPtr + ADMN_SLOT_BYTES, enc.byteLength, w.outPtr, w.outCap) !== 0) {
        return null;
      }
      const out = wcMemU8(w, w.outPtr, 12);
      return { length: Number(readU64LE(out, 0)), crc32c: readU32LE(out, 8) };
    });
  }
  if (readU32LE(slot, 0) !== 0x4e4d4441) return null;
  let off = 96 + readU16LE(slot, 88) * 12;
  for (let i = 0, ng = readU16LE(slot, 90); i < ng && off + 72 <= 65532; i++, off += 72) {
    if (readU16LE(slot, off + 4) === enc.length && enc.every((b, j) => slot[off + 6 + j] === b)) {
      return { length: Number(readU64LE(slot, off + 40)), crc32c: readU32LE(slot, off + 48) };
    }
  }
  return null;
}

/** Shared bounded streaming ADRS v2 structural validator (Wasm32 accelerated with 100%-parity fallback). */
function verifyAdrsFullStructReader(readAt, payLen, chunkBuf, wipeScratch = false) {
  if (!Number.isSafeInteger(payLen) || payLen < 24) return false;
  const readExact = (off, len) => { const b = new Uint8Array(len); return readAt(off, b) === len ? b : null; };
  const hdr = readExact(80, 24), sc = readExact(104, 8);
  if (!hdr || !sc) return false;
  const wc = getWc();
  let nt, dirOff, prevEnd, prevTid = 0n;
  if (wc) {
    const hres = wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, 24).set(hdr);
      wcMemU8(w, w.ioPtr + 24, 8).set(sc);
      if (w.e.adm_web_verify_adrs_hdr(w.ioPtr, 24, w.ioPtr + 24, 8, payLen, w.outPtr, w.outCap) !== 0) return null;
      const ho = wcMemU8(w, w.outPtr, 12);
      return [readU32LE(ho, 0), readU32LE(ho, 4), readU32LE(ho, 8)];
    }, wipeScratch ? 32 : 0, wipeScratch ? 12 : 0);
    if (!hres) return false;
    [nt, dirOff, prevEnd] = hres;
  } else {
    if (readU32LE(hdr, 0) !== 0x53524441 || readU32LE(hdr, 4) !== 2) return false;
    nt = readU32LE(hdr, 8); dirOff = readU32LE(hdr, 12);
    const rowsOff = readU32LE(hdr, 16), slen = readU32LE(hdr, 20);
    const expDir = 24 + slen, expRows = expDir + nt * 24;
    if (nt > 256 || slen < 14 || dirOff !== expDir || rowsOff !== expRows || expRows > payLen ||
        readU32LE(sc, 0) !== 0x43534441 || readU32LE(sc, 4) !== 1) return false;
    prevEnd = rowsOff;
  }
  for (let i = 0; i < nt; i++) {
    const de = readExact(80 + dirOff + i * 24, 24);
    if (!de) return false;
    let tid, nrows, pkOff, offsOff, endOff;
    if (wc) {
      const dres = wcRun(wc, (w) => {
        wcMemU8(w, w.ioPtr, 24).set(de);
        if (w.e.adm_web_verify_adrs_dir(w.ioPtr, 24, prevTid, prevEnd, payLen, w.outPtr, w.outCap) !== 0) return null;
        const o = wcMemU8(w, w.outPtr, 24);
        return [readI64SignedLE(o, 0), readU32LE(o, 8), readU32LE(o, 12), readU32LE(o, 16), readU32LE(o, 20)];
      }, wipeScratch ? 24 : 0, wipeScratch ? 24 : 0);
      if (!dres) return false;
      [tid, nrows, pkOff, offsOff, endOff] = dres;
    } else {
      tid = readI61LE(de, 0);
      if (tid === null || tid <= prevTid || tid > 2147483647n) return false;
      nrows = readU32LE(de, 8); pkOff = readU32LE(de, 12); offsOff = readU32LE(de, 16); endOff = readU32LE(de, 20);
      const expOffs = pkOff + nrows * 8, ds = expOffs + (nrows + 1) * 4;
      if (nrows > 1000000 || pkOff !== prevEnd || offsOff !== expOffs || ds > endOff || endOff > payLen ||
          (endOff - ds) < nrows * 2) return false;
    }
    const dataStart = offsOff + (nrows + 1) * 4;
    let hasPrev = 0, prevPk = 0n, rem = nrows, curOff = 80 + pkOff;
    while (rem > 0) {
      const batch = Math.min(8192, rem), bytes = batch * 8, view = chunkBuf.subarray(0, bytes);
      if (readAt(curOff, view) !== bytes) return false;
      if (wc) {
        const nextPk = wcRun(wc, (w) => {
          wcMemU8(w, w.ioPtr, bytes).set(view);
          if (w.e.adm_web_verify_adrs_pks_batch(w.ioPtr, bytes, batch, hasPrev, prevPk, w.outPtr, w.outCap) !== 0) return null;
          return readI64SignedLE(wcMemU8(w, w.outPtr, 8), 0);
        }, wipeScratch ? bytes : 0, wipeScratch ? 8 : 0);
        if (nextPk === null) return false;
        prevPk = nextPk; hasPrev = 1;
      } else {
        for (let j = 0; j < batch; j++) {
          const pk = readI61LE(view, j * 8);
          if (pk === null || (hasPrev && pk <= prevPk)) return false;
          prevPk = pk; hasPrev = 1;
        }
      }
      curOff += bytes; rem -= batch;
    }
    let isFirst = 1, prevO = dataStart;
    rem = nrows + 1; curOff = 80 + offsOff;
    while (rem > 0) {
      const batch = Math.min(16384, rem), bytes = batch * 4, view = chunkBuf.subarray(0, bytes);
      if (readAt(curOff, view) !== bytes) return false;
      if (wc) {
        const nextO = wcRun(wc, (w) => {
          wcMemU8(w, w.ioPtr, bytes).set(view);
          if (w.e.adm_web_verify_adrs_offs_batch(w.ioPtr, bytes, batch, isFirst, dataStart, prevO, endOff, w.outPtr, w.outCap) !== 0) return -1;
          return readU32LE(wcMemU8(w, w.outPtr, 4), 0);
        }, wipeScratch ? bytes : 0, wipeScratch ? 4 : 0);
        if (nextO < 0) return false;
        prevO = nextO; isFirst = 0;
      } else {
        for (let j = 0; j < batch; j++) {
          const oi = readU32LE(view, j * 4);
          if (isFirst) { if (oi !== dataStart) return false; isFirst = 0; }
          else if (oi < prevO || oi > endOff) return false;
          prevO = oi;
        }
      }
      curOff += bytes; rem -= batch;
    }
    if (prevO !== endOff) return false;
    prevTid = tid; prevEnd = endOff;
  }
  return prevEnd === payLen;
}

/** Bounded streaming ADRS v2 structural validator over a SyncAccessHandle (Wasm32 + full-parity fallback). */
export function verifyAdrsFullStructSh(sh, payLen, chunkBuf) {
  return verifyAdrsFullStructReader((off, dst) => sh.read(dst, { at: off }), payLen, chunkBuf, false);
}

/** Verify inner ADMS v1 plaintext (length, kind, 3-way CRC32C, full ADRS v2 for ROWS) with bounded scratch & wipe. */
export function verifySealedInnerV1(pt, expLen, expCrc, expKind = 2) {
  if (!(pt instanceof Uint8Array) || !Number.isSafeInteger(expLen) || pt.byteLength !== expLen ||
      pt.byteLength < ADMS_MIN_BYTES || pt.byteLength > ADMS_MAX_FILE_BYTES || !isByteInt(expKind)) {
    return false;
  }
  const wc = getWc();
  if (wc && pt.byteLength <= wc.ioCap) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, pt.byteLength).set(pt);
      return w.e.adm_web_verify_sealed_inner_v1(w.ioPtr, pt.byteLength, expLen, expCrc >>> 0, expKind) === 1;
    }, pt.byteLength, 0);
  }
  if (readU32LE(pt, 0) !== 0x534d4441 || readU32LE(pt, 4) !== 1 || pt[8] !== expKind || pt[9] || pt[10] || pt[11]) {
    return false;
  }
  const payLen = Number(readU64LE(pt, 64));
  if (!Number.isSafeInteger(payLen) || 84 + payLen !== expLen) return false;
  const computed = crc32cUpdate(0, pt, 0, pt.byteLength - 4, true);
  if (computed !== readU32LE(pt, pt.byteLength - 4) || computed !== (expCrc >>> 0)) return false;
  if (expKind !== 2) return true;
  const chunkBuf = new Uint8Array(65536);
  try {
    return verifyAdrsFullStructReader((off, dst) => {
      if (off < 0 || off + dst.byteLength > pt.byteLength) return -1;
      dst.set(pt.subarray(off, off + dst.byteLength));
      return dst.byteLength;
    }, payLen, chunkBuf, true);
  } finally {
    chunkBuf.fill(0);
  }
}

/** Run Pure-.aln edition classifier in Wasm32 (returns state index 0..5, or -1 if Wasm inactive). */
export function classifyEditionWasm(flags, s0Gen, log1Sz, cre, stb) {
  const wc = getWc();
  if (!wc) return -1;
  return wcRun(wc, (w) => {
    const m = wcMemU8(w, w.ioPtr, 40);
    m.fill(0);
    writeU32LE(m, 0, flags >>> 0);
    if (cre) { m[4] = cre.mode & 0xff; m[5] = cre.cls & 0xff; writeU64LE(m, 24, cre.heapBudget); }
    if (stb) { m[6] = stb.mode & 0xff; m[7] = stb.cls & 0xff; writeU64LE(m, 32, stb.heapBudget); }
    writeU64LE(m, 8, s0Gen); writeU64LE(m, 16, log1Sz);
    return w.e.adm_web_classify_edition(w.ioPtr, 40);
  });
}

/** Run Pure-.aln destruction-gate resolver in Wasm32 (returns { ok, mode, cls, alreadyDestroying } or null if inactive). */
export function resolveDestroyGateWasm(flags, adapterCls, strongestCls, dest, cre, stb, s0, s1) {
  const wc = getWc();
  if (!wc) return null;
  return wcRun(wc, (w) => {
    const m = wcMemU8(w, w.ioPtr, 16);
    m.fill(0);
    writeU32LE(m, 0, flags >>> 0); m[4] = adapterCls & 0xff; m[5] = strongestCls & 0xff;
    if (dest) { m[6] = dest.mode & 0xff; m[7] = dest.cls & 0xff; }
    if (cre) { m[8] = cre.mode & 0xff; m[9] = cre.cls & 0xff; }
    if (stb) { m[10] = stb.mode & 0xff; m[11] = stb.cls & 0xff; }
    if (s0) { m[12] = s0.mode & 0xff; m[13] = s0.cls & 0xff; }
    if (s1) { m[14] = s1.mode & 0xff; m[15] = s1.cls & 0xff; }
    if (w.e.adm_web_resolve_destroy_gate(w.ioPtr, 16, w.outPtr, w.outCap) !== 0) return { ok: false, error: 'persist-failed' };
    const out = wcMemU8(w, w.outPtr, 3);
    return { ok: true, mode: out[0], cls: out[1], alreadyDestroying: out[2] === 1 };
  });
}

export function durModeFromName(name) {
  if (name === 'none') return DUR_MODE_NONE;
  if (name === 'normal') return DUR_MODE_NORMAL;
  if (name === 'full') return DUR_MODE_FULL;
  throw new AlienDBError('bad-argument', `unknown durability mode: ${name}`);
}

export const durModeToName = (m) => (m === 0 ? 'none' : m === 1 ? 'normal' : m === 2 ? 'full' : 'unknown');
export const durClassToName = (c) => (c === 0 ? 'none' : c === 1 ? 'termination-safe' : c === 2 ? 'power-safe' : 'unknown');

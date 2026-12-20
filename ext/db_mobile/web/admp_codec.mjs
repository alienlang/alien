/**
 * Binary codecs, validators, and Pure-.aln Wasm32 host-codec bridge for AlienDB Mobile Web SDK.
 * Routes CRC32C, ADMQ/ADMR framing & validation, ADMK/ADMT/ADMD/ADMF records, ADMN/ADMS/ADRS
 * structural checks, edition classification, and destruction-gate resolution through `web_codec.wasm`
 * using a bounded 256 KiB scratch buffer with 100%-parity JS fallback.
 */

export const ADMP_VERSION = 1, ADMP_HEADER_BYTES = 16, ADMP_MIN_BYTES = 21, ADMQ_MAX_BYTES = 16777216, ADMR_MAX_BYTES = 4194304,
  ADMP_MAX_DEPTH = 8, ADMP_MAX_LIST_ITEMS = 65536, ADMP_VALUE_CHARGE = 64, ADMP_SLOT_CHARGE = 32,
  ADMP_MAX_HEAP_BYTES = 25165824, ADMP_MAX_TOTAL_BYTES = 35651584, ADMP_WASM_TOTAL_CAP = 12582912,
  STORE_REC_VERSION = 1, STORE_MAX_NAME_BYTES = 120, STORE_MAX_ENC_NAME_BYTES = 240, STORE_MAX_BOOT_BYTES = 128,
  STORE_QUAR_CAP = 64, STORE_HANDLE_CACHE_CAP = 16, STORE_EARLY_FLUSH_CAP = 448,
  ADMN_VERSION = 1, ADMN_SLOT_BYTES = 65536, ADML_HEADER_BYTES = 36,
  ADMS_MIN_BYTES = 84, ADMS_MAX_FILE_BYTES = 67108948, ADMS_V2_MIN_BYTES = 100, ADMS_V2_MAX_FILE_BYTES = 67113060,
  I61_MIN = -(1n << 60n), I61_MAX = (1n << 60n) - 1n, U60_MAX = (1n << 60n) - 1n,
  DUR_MODE_NONE = 0, DUR_MODE_NORMAL = 1, DUR_MODE_FULL = 2, DUR_CLASS_NONE = 0, DUR_CLASS_TERM = 1, DUR_CLASS_POWER = 2,
  PROFILE_LOCAL = 0, PROFILE_CORE = 1, PROFILE_SEARCH = 2, PROFILE_FULL = 3;

export const OP = Object.freeze({
  CREATE: 1, OPEN_SELECT: 2, OPEN_BEGIN: 3, INSPECT: 4, LOAD: 5, OPEN_END: 6, STATS: 7, POLL: 8, LOAD_CHUNK: 9, OPEN_DEFS: 10,
  WRITE: 16, NEW_ID: 17, GET: 18, QUERY: 19, SEARCH: 20, VECTOR_SEARCH: 21, SUBSCRIBE: 32, UNSUBSCRIBE: 33, SUBSCRIPTION_RESULT: 34,
  SYNC_CREATE_GROUP: 48, SYNC_JOIN: 49, SYNC_PASS: 50, SYNC_STEP: 51, SYNC_ABORT: 52, PERSISTED: 64, FLUSHED: 65, PERSIST_FAILED: 66,
  WRITTEN: 67, MANIFEST_PUBLISHED: 68, MANIFEST_FAILED: 69, MAINTAIN: 70, CHECKPOINT_READ_CHUNK: 71, CHECKPOINT_ATTACH_EXT: 72,
});
export const STATUS = Object.freeze({
  OK: 0, BAD_REQUEST: 901, NOT_OPEN: 902, ALREADY_OPEN: 903, UNSUPPORTED_PROFILE: 904, DURABILITY_UNAVAILABLE: 905, SCHEMA_TOO_NEW: 906,
  SCHEMA_OLDER: 907, INDEX_UNAVAILABLE: 908, HANDLE_POISONED: 909, UNKNOWN_OP: 910, DUPLICATE_KEY: 911, NOT_FOUND: 912, BUSY: 913, CORRUPT: 914,
});
export const ABI_ERR = Object.freeze({ BAD_HANDLE: -1n, SPAN: -2n, RANGE: -4n, NO_RESP: -5n, RESP_PENDING: -6n, POISONED: -7n, BUSY: -8n, FULL: -9n });

export class AlienDBError extends Error {
  constructor(code, message, status = 0, details = undefined) {
    super(message); this.name = 'AlienDBError'; this.code = code; this.status = status;
    if (details !== undefined) this.details = details;
  }
}

const ERR_NAMES = [
  'protocol-error', 'bad-argument', 'invalid-state', 'unsupported-profile', 'durability-unavailable', 'schema-too-new', 'schema-older',
  'index-unavailable', 'handle-poisoned', 'duplicate-key', 'not-found', 'busy', 'database-corrupt', 'schema-error', 'read-only',
  'maintenance-required', 'persist-backlog', 'storage-full', 'capacity-exceeded', 'limit-exceeded', 'internal-error', 'protocol-error',
];
const STATUS_FB = new Map([
  [1, 18], [101, 1], [102, 13], [103, 10], [104, 14], [105, 8], [106, 2], [107, 15], [108, 16], [109, 15], [110, 17], [111, 18],
  [112, 12], [113, 19], [114, 20], [201, 1], [202, 1], [206, 2], [207, 12], [901, 1], [902, 2], [903, 2], [909, 8], [910, 1], [911, 9], [912, 10], [913, 11], [914, 12],
]);
const PROTO_ERR_MSGS = [
  'admp: protocol error', 'admp: message over the size limit', 'admp: bad message length', 'admp: bad magic', 'admp: unsupported version',
  'admp: CRC32C mismatch', 'admp: unknown operation or status', 'admp: truncated value', 'admp: unknown value tag',
  'admp: integer outside the signed 61-bit range', 'admp: non-finite f64', 'admp: string is not valid UTF-8',
  'admp: list longer than 65,536 values', 'admp: nesting deeper than 8 levels', 'admp: decoding would exceed the heap budget',
  'admp: trailing bytes after the body', 'admp: unencodable value',
];
const throwProtoErr = (code) => { const c = code >= 1 && code <= 16 ? code : 16; throw new AlienDBError('protocol-error', PROTO_ERR_MSGS[c], c); };

// Bounded 256 KiB Singleton Pure-.aln Wasm32 Host Codec Runtime
const WC_IO_CAP = 262144, WC_OUT_CAP = 1024;
const WC_REQUIRED_FNS = [
  'alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free', 'adm_web_crc32c_update', 'adm_web_error_code_id', 'adm_web_proto_query',
  'adm_web_admp_validate', 'adm_web_admp_frame', 'adm_web_mv_heap_charge', 'adm_web_check_str', 'adm_web_encode_name',
  'adm_web_rec_encode', 'adm_web_rec_decode', 'adm_web_admn_slot_header', 'adm_web_admn_is_sealed', 'adm_web_admn_find_seg_meta',
  'adm_web_verify_adrs_hdr', 'adm_web_verify_adrs_dir', 'adm_web_verify_adrs_pks_batch', 'adm_web_verify_adrs_offs_batch',
  'adm_web_verify_sealed_inner_v1', 'adm_web_classify_edition', 'adm_web_resolve_destroy_gate',
];
let _wc = null, _autoInitTried = false, _autoInitDisabled = false;

const wcMemU8 = (wc, ptr, len) => new Uint8Array(wc.e.memory.buffer, ptr, len);
const zeroMem = (e, ptr, len) => { if (len > 0) try { new Uint8Array(e.memory.buffer, ptr, len).fill(0); } catch {} };
const safeFree = (e, ptr) => { if (ptr) try { e.alien_wasm_free(ptr); } catch {} };
const teardownWc = (c) => { if (c) { zeroMem(c.e, c.ioPtr, c.ioCap); zeroMem(c.e, c.outPtr, c.outCap); safeFree(c.e, c.outPtr); safeFree(c.e, c.ioPtr); } };

function instantiateWebCodecMod(mod) {
  if (WebAssembly.Module.imports(mod).length !== 0) throw new AlienDBError('unsupported-platform', 'web_codec.wasm must have 0 host imports');
  const e = new WebAssembly.Instance(mod, {}).exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw new AlienDBError('unsupported-platform', 'web_codec.wasm missing required memory export');
  for (const sym of WC_REQUIRED_FNS) if (!Object.hasOwn(e, sym) || typeof e[sym] !== 'function') throw new AlienDBError('unsupported-platform', `web_codec.wasm missing required export ${sym}`);
  const rc = e.alien_lib_init();
  if (rc !== 0 && rc !== 0n) throw new AlienDBError('unsupported-platform', `web_codec init failed: ${rc}`);
  const ioPtr = Number(e.alien_wasm_alloc(WC_IO_CAP)) >>> 0, outPtr = Number(e.alien_wasm_alloc(WC_OUT_CAP)) >>> 0;
  if (!ioPtr || !outPtr) { safeFree(e, outPtr); safeFree(e, ioPtr); throw new AlienDBError('capacity-exceeded', 'web_codec scratch alloc failed'); }
  return { mod, e, ioPtr, ioCap: WC_IO_CAP, outPtr, outCap: WC_OUT_CAP };
}

export function initWebCodec(wasmSource) {
  if (wasmSource === null) { const prev = _wc; _wc = null; _autoInitDisabled = true; teardownWc(prev); return false; }
  if (!wasmSource) return false;
  const next = instantiateWebCodecMod(wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource));
  const prev = _wc; _wc = next; _autoInitDisabled = false; _autoInitTried = true; teardownWc(prev); return true;
}

function getWc() {
  if (_wc || _autoInitTried || _autoInitDisabled) return _wc;
  _autoInitTried = true;
  try {
    const proc = globalThis.process;
    if (!proc || typeof proc.getBuiltinModule !== 'function') return null;
    const fs = proc.getBuiltinModule('node:fs'), url = proc.getBuiltinModule('node:url'), path = proc.getBuiltinModule('node:path');
    const dir = path.dirname(url.fileURLToPath(import.meta.url));
    for (const p of [proc.env?.DBM_WEB_CODEC_WASM, path.join(dir, 'dist', 'web_codec.wasm'), path.join(dir, 'web_codec.wasm')]) {
      if (p && fs.existsSync(p)) { initWebCodec(new Uint8Array(fs.readFileSync(p))); break; }
    }
  } catch {}
  return _wc;
}

export const hasWebCodec = () => _wc !== null;
export const webCodecMemoryBytes = () => (_wc ? _wc.e.memory.buffer.byteLength : 0);

function wcRun(wc, fn, wipeIoLen = 0, wipeOutLen = 0) {
  try { return fn(wc); } catch (err) {
    if (err instanceof WebAssembly.RuntimeError) {
      const mod = wc.mod; _wc = null;
      try { _wc = instantiateWebCodecMod(mod); } catch { _wc = null; }
      throw new AlienDBError('unknown-outcome', `web_codec wasm trapped: ${err.message}`, 0, { trapped: true });
    }
    throw err;
  } finally { if (_wc === wc) { zeroMem(wc.e, wc.ioPtr, Math.min(wipeIoLen, wc.ioCap)); zeroMem(wc.e, wc.outPtr, Math.min(wipeOutLen, wc.outCap)); } }
}
const wcBytes = (wc, src, fn, wipeIn = 0, wipeOut = 0) => wcRun(wc, (w) => { wcMemU8(w, w.ioPtr, src.byteLength).set(src); return fn(w, src.byteLength); }, wipeIn, wipeOut);

// Low-Level LE, UTF-8, & Strict Type / Range Guards
const isByteInt = (v) => Number.isInteger(v) && v >= 0 && v <= 255;
const isI31NonNeg = (v) => Number.isSafeInteger(v) && v >= 0 && v <= 0x7fffffff;
const isI32Int = (v) => Number.isSafeInteger(v) && v >= -0x80000000 && v <= 0x7fffffff;
export const isI61 = (v) => typeof v === 'bigint' && v >= I61_MIN && v <= I61_MAX;
export const isU60 = (v) => typeof v === 'bigint' && v >= 0n && v <= U60_MAX;
const assertBigRange = (v, lo, hi, label, desc) => {
  if (typeof v !== 'bigint') throw new AlienDBError('bad-argument', `${label}: expected bigint`);
  if (v < lo || v > hi) throw new AlienDBError('bad-argument', `${label}: integer outside ${desc}`);
  return v;
};
export const assertI61 = (v, label = 'i64') => assertBigRange(v, I61_MIN, I61_MAX, label, 'signed 61-bit range [-2^60, 2^60 - 1]');
export const assertU60 = (v, label = 'u60') => assertBigRange(v, 0n, U60_MAX, label, 'unsigned 60-bit range [0, 2^60 - 1]');

const te = new TextEncoder(), tdFatal = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const f64Buf = new ArrayBuffer(8), f64View = new DataView(f64Buf), f64Bytes = new Uint8Array(f64Buf);

export const readU16LE = (b, o) => (b[o] | (b[o + 1] << 8)) >>> 0;
export const readU32LE = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
export const writeU16LE = (b, o, v) => { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; };
export const writeU32LE = (b, o, v) => { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; b[o + 2] = (v >>> 16) & 0xff; b[o + 3] = (v >>> 24) & 0xff; };
export const writeU64LE = (b, o, v) => { const u = BigInt.asUintN(64, BigInt(v)); writeU32LE(b, o, Number(u & 0xffffffffn) >>> 0); writeU32LE(b, o + 4, Number((u >> 32n) & 0xffffffffn) >>> 0); };
export const readU64LE = (b, o) => BigInt(readU32LE(b, o)) | (BigInt(readU32LE(b, o + 4)) << 32n);

const readI61LE = (b, o) => {
  const lo = readU32LE(b, o), hi = readU32LE(b, o + 4), top4 = (hi & 0xf0000000) >>> 0;
  return top4 === 0 ? (BigInt(hi) << 32n) | BigInt(lo) : top4 === 0xf0000000 ? I61_MIN + ((BigInt(hi & 0x0fffffff) << 32n) | BigInt(lo)) : null;
};
const readU60LE = (b, o) => { const lo = readU32LE(b, o), hi = readU32LE(b, o + 4); return (hi & 0xf0000000) !== 0 ? -1n : (BigInt(hi) << 32n) | BigInt(lo); };
const readI64SignedLE = (b, o) => BigInt.asIntN(64, readU64LE(b, o));
const decodeUtf8OrNull = (bytes) => { try { return tdFatal.decode(bytes); } catch { return null; } };

function assertWellFormedString(s) {
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdfff) {
      if (c <= 0xdbff && i + 1 < s.length && s.charCodeAt(i + 1) >= 0xdc00 && s.charCodeAt(i + 1) <= 0xdfff) { i++; continue; }
      throwProtoErr(11);
    }
  }
}

// Castagnoli CRC32C & Error-Status Mapping
let _crcTbl = null;
function crcFallback(seed, bytes, off, len) {
  if (!_crcTbl) {
    _crcTbl = new Uint32Array(256);
    for (let i = 0; i < 256; i++) { let c = i; for (let k = 0; k < 8; k++) c = (c & 1) ? (0x82f63b78 ^ (c >>> 1)) : (c >>> 1); _crcTbl[i] = c >>> 0; }
  }
  let crc = (seed ^ 0xffffffff) >>> 0;
  for (let i = off, end = off + len; i < end; i++) crc = _crcTbl[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

export function crc32cUpdate(seed, bytes, offset = 0, length = bytes.byteLength - offset, wipeScratch = false) {
  const start = Math.max(0, offset | 0), rem0 = Math.min(bytes.byteLength, start + Math.max(0, length | 0)) - start;
  if (rem0 <= 0) return seed >>> 0;
  const wc = getWc();
  if (!wc) return crcFallback(seed, bytes, start, rem0);
  let cur = seed >>> 0;
  for (let pos = start, rem = rem0; rem > 0;) {
    const chunk = Math.min(65536, rem);
    cur = wcBytes(wc, bytes.subarray(pos, pos + chunk), (w, n) => w.e.adm_web_crc32c_update(cur, w.ioPtr, n) >>> 0, wipeScratch ? chunk : 0);
    pos += chunk; rem -= chunk;
  }
  return cur;
}
export const crc32c = (bytes, offset = 0, length = bytes.byteLength - offset) => crc32cUpdate(0, bytes, offset, length);

export function errorCodeFromStatus(s) {
  if (!isI32Int(s)) return 'protocol-error';
  const wc = getWc();
  if (wc) return ERR_NAMES[wcRun(wc, (w) => w.e.adm_web_error_code_id(s))] || 'protocol-error';
  const id = STATUS_FB.get(s);
  if (id !== undefined) return ERR_NAMES[id];
  if (s >= 904 && s <= 908) return ERR_NAMES[s - 901];
  if (s >= 401 && s <= 412) return 'database-corrupt';
  return (s >= 203 && s <= 205) ? 'limit-exceeded' : 'protocol-error';
}

// ADMQ / ADMR v1 Protocol Codec
export function admqWasmBudget(rawLen, callerBudget = ADMP_WASM_TOTAL_CAP) {
  if (!Number.isSafeInteger(rawLen) || rawLen < 0 || !Number.isSafeInteger(callerBudget) || callerBudget < 0) return 0;
  const wc = getWc();
  return wc ? wcRun(wc, (w) => w.e.adm_web_proto_query(0, Math.min(rawLen, ADMP_WASM_TOTAL_CAP + 1), Math.min(callerBudget, ADMP_WASM_TOTAL_CAP)))
    : Math.min(callerBudget, Math.max(0, ADMP_WASM_TOTAL_CAP - rawLen));
}
export function admqOpValid(op) {
  if (!isI31NonNeg(op)) return false;
  const wc = getWc();
  return wc ? wcRun(wc, (w) => w.e.adm_web_proto_query(1, op, 0)) === 1
    : (op >= 1 && op <= 10) || (op >= 16 && op <= 21) || (op >= 32 && op <= 34) || (op >= 48 && op <= 52) || (op >= 64 && op <= 72);
}
export function admrStatusValid(status) {
  if (!isI31NonNeg(status)) return false;
  const wc = getWc();
  return wc ? wcRun(wc, (w) => w.e.adm_web_proto_query(2, status, 0)) === 1 : status < 65536;
}

function measureMv(v, depth, room, strs) {
  if (depth > ADMP_MAX_DEPTH) throwProtoErr(13);
  let size;
  if (v === null || typeof v === 'boolean') size = 1;
  else if (typeof v === 'bigint') { assertI61(v, 'admp integer'); size = 9; }
  else if (typeof v === 'number') { if (!Number.isFinite(v)) throwProtoErr(10); size = 9; }
  else if (typeof v === 'string') {
    assertWellFormedString(v); const u = te.encode(v); size = 5 + u.byteLength;
    if (size > room) throwProtoErr(1);
    strs.push(u);
  } else if (v instanceof Uint8Array) size = 5 + v.byteLength;
  else if (Array.isArray(v)) {
    if (v.length > ADMP_MAX_LIST_ITEMS) throwProtoErr(12);
    if (5 > room) throwProtoErr(1);
    size = 5;
    for (let i = 0; i < v.length; i++) size += measureMv(v[i], depth + 1, room - size, strs);
  } else throw new AlienDBError('bad-argument', `admp: unencodable value type ${typeof v}`, 16);
  if (size > room) throwProtoErr(1);
  return size;
}

function writeMv(out, off, v, strs, cur) {
  if (v === null) { out[off] = 0; return off + 1; }
  if (typeof v === 'boolean') { out[off] = v ? 2 : 1; return off + 1; }
  if (typeof v === 'bigint') { out[off] = 3; writeU64LE(out, off + 1, v); return off + 9; }
  if (typeof v === 'number') { out[off] = 4; f64View.setFloat64(0, v, true); out.set(f64Bytes, off + 1); return off + 9; }
  if (typeof v === 'string' || v instanceof Uint8Array) {
    const isStr = typeof v === 'string', u = isStr ? strs[cur.i++] : v;
    out[off] = isStr ? 5 : 6; writeU32LE(out, off + 1, u.byteLength); out.set(u, off + 5);
    return off + 5 + u.byteLength;
  }
  out[off] = 7; writeU32LE(out, off + 1, v.length);
  let p = off + 5;
  for (let i = 0; i < v.length; i++) p = writeMv(out, p, v[i], strs, cur);
  return p;
}

function decodeMv(raw, end, off, depth, st, rsv, trusted) {
  if (!trusted && off >= end - rsv) throwProtoErr(7);
  const tag = raw[off], p = off + 1;
  if (tag <= 2) return { val: tag === 0 ? null : tag === 2, next: p };
  if (tag === 3 || tag === 4) {
    if (!trusted && p + 8 > end - rsv) throwProtoErr(7);
    if (tag === 3) { const n = readI61LE(raw, p); if (!trusted && n === null) throwProtoErr(9); return { val: n, next: p + 8 }; }
    if (!trusted && (readU32LE(raw, p + 4) & 0x7ff00000) === 0x7ff00000) throwProtoErr(10);
    f64Bytes.set(raw.subarray(p, p + 8), 0); return { val: f64View.getFloat64(0, true), next: p + 8 };
  }
  if (tag === 5 || tag === 6) {
    if (!trusted && p + 4 > end - rsv) throwProtoErr(7);
    const n = readU32LE(raw, p), s = p + 4;
    if (!trusted) { if (n > end - s - rsv) throwProtoErr(7); const bc = (n + 8) & ~7; if (bc > st.left) throwProtoErr(14); st.left -= bc; }
    const sl = raw.slice(s, s + n);
    if (tag === 6) return { val: sl, next: s + n };
    try { return { val: tdFatal.decode(sl), next: s + n }; } catch { throwProtoErr(11); }
  }
  if (tag === 7) {
    if (!trusted && p + 4 > end - rsv) throwProtoErr(7);
    const cnt = readU32LE(raw, p), s = p + 4;
    if (!trusted) {
      if (cnt > ADMP_MAX_LIST_ITEMS) throwProtoErr(12);
      if (cnt > end - s - rsv) throwProtoErr(7);
      const need = ADMP_SLOT_CHARGE + cnt * ADMP_VALUE_CHARGE;
      if (need > st.left) throwProtoErr(14);
      st.left -= need;
      if (cnt > 0 && depth >= ADMP_MAX_DEPTH) throwProtoErr(13);
    }
    const items = new Array(cnt);
    let cur = s;
    for (let i = 0; i < cnt; i++) { const el = decodeMv(raw, end, cur, depth + 1, st, rsv + (cnt - i - 1), trusted); items[i] = el.val; cur = el.next; }
    return { val: items, next: cur };
  }
  throwProtoErr(8);
}

function encodeMsg(isReq, code, body) {
  const limit = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  const strs = [], bodyLen = measureMv(body, 1, limit - 20, strs), total = bodyLen + 20, out = new Uint8Array(total);
  writeMv(out, 16, body, strs, { i: 0 });
  const wc = getWc();
  if (wc && total <= wc.ioCap) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, total).set(out.subarray(16, 16 + bodyLen), 16);
      const rc = w.e.adm_web_admp_frame(isReq ? 1 : 0, code, w.ioPtr, bodyLen, w.ioCap);
      if (rc < 0) throwProtoErr(-rc);
      out.set(wcMemU8(w, w.ioPtr, total)); return out;
    });
  }
  writeU32LE(out, 0, isReq ? 0x514d4441 : 0x524d4441); writeU32LE(out, 4, ADMP_VERSION);
  writeU32LE(out, 8, total); writeU32LE(out, 12, code); writeU32LE(out, total - 4, crc32c(out, 0, total - 4));
  return out;
}
export const admqEncode = (op, body) => encodeMsg(true, op, body), admrEncode = (status, body) => encodeMsg(false, status, body);

export function mvHeapCharge(v, cap = ADMP_MAX_HEAP_BYTES) {
  if (!Number.isSafeInteger(cap)) return ADMP_MAX_HEAP_BYTES + 1;
  if (cap < 0) return ADMP_VALUE_CHARGE;
  const eff = Math.min(cap, ADMP_MAX_HEAP_BYTES);
  if (eff < ADMP_VALUE_CHARGE) return cap + 1;
  const wc = getWc();
  if (wc) {
    const strs = []; let bodyLen;
    try { bodyLen = measureMv(v, 1, ADMQ_MAX_BYTES - 20, strs); } catch { return cap + 1; }
    if (bodyLen <= wc.ioCap) {
      const owned = new Uint8Array(bodyLen); writeMv(owned, 0, v, strs, { i: 0 });
      const ch = wcBytes(wc, owned, (w, n) => w.e.adm_web_mv_heap_charge(w.ioPtr, n, w.ioCap, eff));
      return ch >= 0 && ch <= eff ? ch : cap + 1;
    }
  }
  const walk = (x, rem, d) => {
    if (rem < 0 || d > ADMP_MAX_DEPTH) return -1;
    if (x === null || typeof x === 'boolean') return rem;
    if (typeof x === 'bigint') return isI61(x) ? rem : -1;
    if (typeof x === 'number') return Number.isFinite(x) ? rem : -1;
    if (typeof x === 'string' || x instanceof Uint8Array) {
      let n;
      if (typeof x === 'string') { try { assertWellFormedString(x); } catch { return -1; } n = te.encode(x).byteLength; } else n = x.byteLength;
      const bc = (n + 8) & ~7; return bc > rem ? -1 : rem - bc;
    }
    if (!Array.isArray(x) || x.length > ADMP_MAX_LIST_ITEMS || ADMP_SLOT_CHARGE > rem) return -1;
    const r1 = rem - ADMP_SLOT_CHARGE;
    if (x.length > Math.floor(r1 / ADMP_VALUE_CHARGE)) return -1;
    let cur = r1 - x.length * ADMP_VALUE_CHARGE;
    for (let i = 0; i < x.length; i++) if ((cur = walk(x[i], cur, d + 1)) < 0) return -1;
    return cur;
  };
  const rem = walk(v, eff - ADMP_VALUE_CHARGE, 1);
  return rem >= 0 ? eff - rem : cap + 1;
}

function decodeMsg(raw, isReq, budget = ADMP_MAX_HEAP_BYTES) {
  if (!(raw instanceof Uint8Array)) throwProtoErr(2);
  const n = raw.byteLength, lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (n > lim) throwProtoErr(1);
  if (n < ADMP_MIN_BYTES) throwProtoErr(2);
  const snap = new Uint8Array(n); snap.set(raw); // Snapshot once against SAB TOCTOU.
  const effBud = !Number.isSafeInteger(budget) || budget < 0 ? -1 : Math.min(budget, ADMP_MAX_HEAP_BYTES);
  const wc = getWc();
  if (wc && n <= wc.ioCap) {
    const rc = wcBytes(wc, snap, (w, l) => w.e.adm_web_admp_validate(isReq ? 1 : 0, w.ioPtr, l, effBud));
    if (rc < 0) throwProtoErr(-rc);
    return { code: readU32LE(snap, 12), body: decodeMv(snap, n - 4, 16, 1, null, 0, true).val };
  }
  if (readU32LE(snap, 8) !== n) throwProtoErr(2);
  if (readU32LE(snap, 0) !== (isReq ? 0x514d4441 : 0x524d4441)) throwProtoErr(3);
  if (readU32LE(snap, 4) !== ADMP_VERSION) throwProtoErr(4);
  if (readU32LE(snap, n - 4) !== crc32c(snap, 0, n - 4)) throwProtoErr(5);
  const code = readU32LE(snap, 12);
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  const eff = effBud < 0 ? -1 : Math.min(effBud, ADMP_MAX_HEAP_BYTES, Math.max(0, ADMP_MAX_TOTAL_BYTES - n));
  if (eff < ADMP_VALUE_CHARGE) throwProtoErr(14);
  const res = decodeMv(snap, n - 4, 16, 1, { left: eff - ADMP_VALUE_CHARGE }, 0, false);
  if (res.next !== n - 4) throwProtoErr(15);
  return { code, body: res.val };
}
export const admqDecode = (raw, budget = ADMP_MAX_HEAP_BYTES) => decodeMsg(raw, true, budget);
export const admrDecode = (raw, budget = ADMP_MAX_HEAP_BYTES) => decodeMsg(raw, false, budget);

// Name, Edition, Boot ID, Durability, & Engine Filename Validators
const mkStrCheck = (kind, max, fb) => (s) => {
  const wc = getWc();
  if (!wc) return fb(s);
  if (typeof s !== 'string' || !s.length || s.length > max) return false;
  const u = te.encode(s);
  return u.byteLength <= max && wcBytes(wc, u, (w, n) => w.e.adm_web_check_str(kind, w.ioPtr, n) === 1);
};
const U60_DEC = '1152921504606846975';
const isU60Dec = (s, zero) => /^(0|[1-9][0-9]{0,18})$/.test(s) && (zero || s !== '0') && (s.length < 19 || s <= U60_DEC);

export const isValidDbName = mkStrCheck(0, STORE_MAX_NAME_BYTES, (s) => typeof s === 'string' && /^[A-Za-z0-9_-]{1,120}$/.test(s));
export const isValidEncodedName = mkStrCheck(1, STORE_MAX_ENC_NAME_BYTES, (s) =>
  typeof s === 'string' && s.length >= 1 && s.length <= STORE_MAX_ENC_NAME_BYTES && /^(?:\+[a-z]|[a-z0-9_-])+$/.test(s) &&
  ((dec) => dec >= 1 && dec <= STORE_MAX_NAME_BYTES)(s.length - (s.match(/\+/g) || []).length));
export const isValidEditionId = mkStrCheck(2, 16, (s) => typeof s === 'string' && /^[0-9a-f]{16}$/.test(s));
export const isValidEditionDir = mkStrCheck(3, 19, (s) => typeof s === 'string' && /^ed-[0-9a-f]{16}$/.test(s));
export const isValidBootId = mkStrCheck(4, STORE_MAX_BOOT_BYTES, (s) =>
  typeof s === 'string' && s.length >= 1 && s.length <= STORE_MAX_BOOT_BYTES && s !== '.' && s !== '..' && s.toLowerCase() !== 'unknown' && /^[A-Za-z0-9._:-]+$/.test(s));
export const isLogFileName = mkStrCheck(5, 32, (f) => typeof f === 'string' && f.length <= 32 && f.startsWith('log-') && f.endsWith('.adml') && isU60Dec(f.slice(4, -5), false));
export const isSegFileName = mkStrCheck(6, 32, (f) => {
  if (typeof f !== 'string' || f.length > 32 || !f.startsWith('seg-') || !f.endsWith('.adms')) return false;
  const mid = f.slice(4, -5), d = mid.indexOf('-');
  return d > 0 && isU60Dec(mid.slice(0, d), false) && isU60Dec(mid.slice(d + 1), true);
});
export const isEngineFileName = mkStrCheck(7, 32, (f) => f === 'manifest.0' || f === 'manifest.1' || f === 'genesis.adms' || isLogFileName(f) || isSegFileName(f));
export const isPostCreateEngineFile = mkStrCheck(8, 32, (f) => isEngineFileName(f) && f !== 'manifest.0' && f !== 'manifest.1' && f !== 'genesis.adms' && f !== 'log-1.adml');

export function encodeDbName(name) {
  const bad = () => { throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])'); };
  if (typeof name !== 'string' || name.length < 1 || name.length > STORE_MAX_NAME_BYTES) bad();
  const wc = getWc();
  if (wc) {
    const u = te.encode(name); if (u.byteLength > STORE_MAX_NAME_BYTES) bad();
    return wcBytes(wc, u, (w, l) => { const n = w.e.adm_web_encode_name(w.ioPtr, l, w.outPtr, w.outCap); if (n < 1) bad(); return tdFatal.decode(wcMemU8(w, w.outPtr, n)); });
  }
  if (!isValidDbName(name)) bad();
  return name.replace(/[A-Z]/g, (ch) => '+' + ch.toLowerCase());
}

export function isDurabilityValid(mode, cls) {
  if (!isByteInt(mode) || !isByteInt(cls)) return false;
  const wc = getWc();
  return wc ? wcRun(wc, (w) => w.e.adm_web_proto_query(3, mode, cls)) === 1 : (mode === 0 && cls === 0) || ((mode === 1 || mode === 2) && (cls === 1 || cls === 2));
}

// Adapter Binary Record Codecs: ADMK (0), ADMT (1), ADMD (2), ADMF (3)
const REC_MAGICS = [0x4b4d4441, 0x544d4441, 0x444d4441, 0x464d4441], REC_MIN_SZ = [43, 43, 35, 37];

function encRec(kind, r) {
  const bad = () => { throw new AlienDBError('bad-argument', 'invalid adapter record parameters'); };
  if (!r || typeof r !== 'object') bad();
  const b0 = kind === 3 ? (r.bootKnown ? 1 : 0) : r.mode, cls = kind === 3 ? 0 : r.cls, hb = kind <= 1 ? r.heapBudget : 0n;
  const edId = r.edId, encName = r.encName, bid = kind === 3 ? (r.bootId ?? '') : '';
  if (!isByteInt(b0) || !isByteInt(cls) || typeof edId !== 'string' || typeof encName !== 'string' || typeof bid !== 'string' || (kind <= 1 && (!isU60(hb) || hb < 1n))) bad();
  const wc = getWc();
  if (wc) {
    const edU = te.encode(edId), nmU = te.encode(encName), bidU = te.encode(bid);
    if (edU.byteLength > 16 || nmU.byteLength > STORE_MAX_ENC_NAME_BYTES || bidU.byteLength > STORE_MAX_BOOT_BYTES) bad();
    const reqLen = 20 + edU.byteLength + nmU.byteLength + bidU.byteLength;
    return wcRun(wc, (w) => {
      const m = wcMemU8(w, w.ioPtr, reqLen); m.fill(0, 0, 20); m[0] = b0; m[1] = cls;
      writeU16LE(m, 4, edU.byteLength); writeU16LE(m, 6, nmU.byteLength); writeU64LE(m, 8, hb); writeU16LE(m, 16, bidU.byteLength);
      m.set(edU, 20); m.set(nmU, 20 + edU.byteLength); m.set(bidU, 20 + edU.byteLength + nmU.byteLength);
      const n = w.e.adm_web_rec_encode(kind, w.ioPtr, reqLen, w.outPtr, w.outCap); if (n < 1) bad();
      return wcMemU8(w, w.outPtr, n).slice();
    });
  }
  if (!isValidEditionId(edId) || !isValidEncodedName(encName) || (kind < 3 ? !isDurabilityValid(b0, cls) : (b0 ? !isValidBootId(bid) : bid.length !== 0))) bad();
  const bodyLen = (kind <= 1 ? 38 : kind === 2 ? 30 : 32 + bid.length) + encName.length, o = new Uint8Array(bodyLen + 4);
  writeU32LE(o, 0, REC_MAGICS[kind]); writeU32LE(o, 4, STORE_REC_VERSION); o[8] = b0;
  if (kind < 3) o[9] = cls;
  if (kind <= 1) writeU64LE(o, 12, hb);
  writeU16LE(o, kind <= 1 ? 20 : 12, encName.length);
  if (kind === 3) writeU16LE(o, 14, bid.length);
  const edOff = kind <= 1 ? 22 : kind === 2 ? 14 : 16;
  o.set(te.encode(edId), edOff); o.set(te.encode(encName), edOff + 16);
  if (kind === 3 && bid.length) o.set(te.encode(bid), 32 + encName.length);
  writeU32LE(o, bodyLen, crc32c(o, 0, bodyLen));
  return o;
}

function decRec(kind, b, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength > 404 || typeof expEd !== 'string' || typeof expName !== 'string') return null;
  const wc = getWc();
  if (wc) {
    const edU = te.encode(expEd), nmU = te.encode(expName);
    if (edU.byteLength > 16 || nmU.byteLength > STORE_MAX_ENC_NAME_BYTES) return null;
    const expLen = 4 + edU.byteLength + nmU.byteLength;
    return wcRun(wc, (w) => {
      const m = wcMemU8(w, w.ioPtr, b.byteLength + expLen); m.set(b, 0);
      writeU16LE(m, b.byteLength, edU.byteLength); writeU16LE(m, b.byteLength + 2, nmU.byteLength);
      m.set(edU, b.byteLength + 4); m.set(nmU, b.byteLength + 4 + edU.byteLength);
      if (w.e.adm_web_rec_decode(kind, w.ioPtr, b.byteLength, w.ioPtr + b.byteLength, expLen, w.outPtr, w.outCap) !== 0) return null;
      const out = wcMemU8(w, w.outPtr, w.outCap);
      if (kind <= 1) return { mode: out[0], cls: out[1], heapBudget: readU64LE(out, 8), edId: expEd, encName: expName };
      if (kind === 2) return { mode: out[0], cls: out[1], edId: expEd, encName: expName };
      return { bootKnown: out[0] === 1, bootId: tdFatal.decode(out.subarray(16, 16 + readU32LE(out, 4))), edId: expEd, encName: expName };
    });
  }
  if (b.byteLength < REC_MIN_SZ[kind]) return null;
  const nl = readU16LE(b, kind <= 1 ? 20 : 12), bl = kind === 3 ? readU16LE(b, 14) : 0, total = (kind <= 1 ? 42 : kind === 2 ? 34 : 36 + bl) + nl;
  if (b.byteLength !== total || readU32LE(b, 0) !== REC_MAGICS[kind] || readU32LE(b, 4) !== STORE_REC_VERSION || readU32LE(b, total - 4) !== crc32c(b, 0, total - 4)) return null;
  if (kind < 3 ? readU16LE(b, 10) !== 0 : (b[9] || b[10] || b[11] || (b[8] !== 0 && b[8] !== 1))) return null;
  const edOff = kind <= 1 ? 22 : kind === 2 ? 14 : 16;
  const edId = decodeUtf8OrNull(b.subarray(edOff, edOff + 16)), encName = decodeUtf8OrNull(b.subarray(edOff + 16, edOff + 16 + nl));
  if (edId !== expEd || encName !== expName || !isValidEditionId(edId) || !isValidEncodedName(encName)) return null;
  if (kind === 3) {
    const bootId = decodeUtf8OrNull(b.subarray(32 + nl, 32 + nl + bl));
    return (bootId !== null && (b[8] === 0 ? bl === 0 : isValidBootId(bootId))) ? { bootKnown: b[8] === 1, bootId, edId, encName } : null;
  }
  const mode = b[8], cls = b[9];
  if (!isDurabilityValid(mode, cls)) return null;
  if (kind === 2) return { mode, cls, edId, encName };
  const heapBudget = readU60LE(b, 12);
  return heapBudget >= 1n ? { mode, cls, heapBudget, edId, encName } : null;
}

export const admkEncode = (r) => encRec(0, r), admkDecode = (b, ed, nm) => decRec(0, b, ed, nm);
export const admtEncode = (r) => encRec(1, r), admtDecode = (b, ed, nm) => decRec(1, b, ed, nm);
export const admdEncode = (r) => encRec(2, r), admdDecode = (b, ed, nm) => decRec(2, b, ed, nm);
export const admfEncode = (r) => encRec(3, r), admfDecode = (b, ed, nm) => decRec(3, b, ed, nm);

// ADMN Manifest, ADMS/ADRS Structural Validators, & Edition State Machine
export function parseAdmnSlotHeader(slot) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== ADMN_SLOT_BYTES) return null;
  const wc = getWc();
  if (wc) {
    return wcBytes(wc, slot, (w, n) => {
      if (w.e.adm_web_admn_slot_header(w.ioPtr, n, w.outPtr, w.outCap) !== 0) return null;
      const o = wcMemU8(w, w.outPtr, 24);
      return { generation: readU64LE(o, 0), mode: o[8], cls: o[9], heapBudget: readI64SignedLE(o, 16) };
    });
  }
  if (readU32LE(slot, 0) !== 0x4e4d4441 || readU32LE(slot, 4) !== ADMN_VERSION || readU32LE(slot, ADMN_SLOT_BYTES - 4) !== crc32c(slot, 0, ADMN_SLOT_BYTES - 4)) return null;
  const generation = readU60LE(slot, 8), mode = slot[16], cls = slot[17];
  return generation >= 1n && isDurabilityValid(mode, cls) ? { generation, mode, cls, heapBudget: readU60LE(slot, 20) } : null;
}
export const isAdmnStructurallyValid = (slot) => parseAdmnSlotHeader(slot) !== null;

export function isSealedManifestSlotBytes(bytes) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength !== ADMN_SLOT_BYTES) return false;
  const wc = getWc();
  if (wc) return wcBytes(wc, bytes, (w, n) => w.e.adm_web_admn_is_sealed(w.ioPtr, n) === 1);
  if (readU32LE(bytes, 0) !== 0x4e4d4441 || readU32LE(bytes, 4) !== ADMN_VERSION) return false;
  const flags = readU16LE(bytes, 18);
  return (flags & 1) !== 0 && (flags & 0x000e) !== 0;
}

export function findManifestSegMeta(slot, segName) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== ADMN_SLOT_BYTES || typeof segName !== 'string' || !segName.length || segName.length > 32) return null;
  const enc = te.encode(segName);
  if (!enc.byteLength || enc.byteLength > 32) return null;
  const wc = getWc();
  if (wc) {
    return wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, ADMN_SLOT_BYTES).set(slot); wcMemU8(w, w.ioPtr + ADMN_SLOT_BYTES, enc.byteLength).set(enc);
      if (w.e.adm_web_admn_find_seg_meta(w.ioPtr, ADMN_SLOT_BYTES, w.ioPtr + ADMN_SLOT_BYTES, enc.byteLength, w.outPtr, w.outCap) !== 0) return null;
      const o = wcMemU8(w, w.outPtr, 12); return { length: Number(readU64LE(o, 0)), crc32c: readU32LE(o, 8) };
    });
  }
  if (readU32LE(slot, 0) !== 0x4e4d4441) return null;
  for (let i = 0, ng = readU16LE(slot, 90), off = 96 + readU16LE(slot, 88) * 12; i < ng && off + 72 <= 65532; i++, off += 72) {
    if (readU16LE(slot, off + 4) === enc.length && enc.every((b, j) => slot[off + 6 + j] === b)) return { length: Number(readU64LE(slot, off + 40)), crc32c: readU32LE(slot, off + 48) };
  }
  return null;
}

function verifyAdrsBatches(wc, readAt, chunkBuf, startOff, count, stride, maxBatch, wipe, onBatch) {
  for (let rem = count, curOff = startOff; rem > 0;) {
    const batch = Math.min(maxBatch, rem), bytes = batch * stride, view = chunkBuf.subarray(0, bytes);
    if (readAt(curOff, view) !== bytes || !onBatch(wc, view, batch, bytes, wipe)) return false;
    curOff += bytes; rem -= batch;
  }
  return true;
}

function verifyAdrsFullStructReader(readAt, payLen, chunkBuf, wipe = false) {
  if (!Number.isSafeInteger(payLen) || payLen < 24) return false;
  const readExact = (off, len) => { const b = new Uint8Array(len); return readAt(off, b) === len ? b : null; };
  const hdr = readExact(80, 24), sc = readExact(104, 8);
  if (!hdr || !sc) return false;
  const wc = getWc();
  let nt, dirOff, prevEnd, prevTid = 0n;
  if (wc) {
    const hr = wcRun(wc, (w) => {
      wcMemU8(w, w.ioPtr, 24).set(hdr); wcMemU8(w, w.ioPtr + 24, 8).set(sc);
      if (w.e.adm_web_verify_adrs_hdr(w.ioPtr, 24, w.ioPtr + 24, 8, payLen, w.outPtr, w.outCap) !== 0) return null;
      const o = wcMemU8(w, w.outPtr, 12); return [readU32LE(o, 0), readU32LE(o, 4), readU32LE(o, 8)];
    }, wipe ? 32 : 0, wipe ? 12 : 0);
    if (!hr) return false;
    [nt, dirOff, prevEnd] = hr;
  } else {
    nt = readU32LE(hdr, 8); dirOff = readU32LE(hdr, 12);
    const rowsOff = readU32LE(hdr, 16), slen = readU32LE(hdr, 20), expDir = 24 + slen, expRows = expDir + nt * 24;
    if (readU32LE(hdr, 0) !== 0x53524441 || readU32LE(hdr, 4) !== 2 || nt > 256 || slen < 14 || dirOff !== expDir || rowsOff !== expRows || expRows > payLen ||
        readU32LE(sc, 0) !== 0x43534441 || readU32LE(sc, 4) !== 1) return false;
    prevEnd = rowsOff;
  }
  for (let i = 0; i < nt; i++) {
    const de = readExact(80 + dirOff + i * 24, 24);
    if (!de) return false;
    let tid, nrows, pkOff, offsOff, endOff;
    if (wc) {
      const dr = wcBytes(wc, de, (w, n) => {
        if (w.e.adm_web_verify_adrs_dir(w.ioPtr, n, prevTid, prevEnd, payLen, w.outPtr, w.outCap) !== 0) return null;
        const o = wcMemU8(w, w.outPtr, 24); return [readI64SignedLE(o, 0), readU32LE(o, 8), readU32LE(o, 12), readU32LE(o, 16), readU32LE(o, 20)];
      }, wipe ? 24 : 0, wipe ? 24 : 0);
      if (!dr) return false;
      [tid, nrows, pkOff, offsOff, endOff] = dr;
    } else {
      tid = readI61LE(de, 0); nrows = readU32LE(de, 8); pkOff = readU32LE(de, 12); offsOff = readU32LE(de, 16); endOff = readU32LE(de, 20);
      const expOffs = pkOff + nrows * 8, ds = expOffs + (nrows + 1) * 4;
      if (tid === null || tid <= prevTid || tid > 2147483647n || nrows > 1000000 || pkOff !== prevEnd || offsOff !== expOffs || ds > endOff || endOff > payLen || (endOff - ds) < nrows * 2) return false;
    }
    const dataStart = offsOff + (nrows + 1) * 4;
    let hasPrev = 0, prevPk = 0n, isFirst = 1, prevO = dataStart;
    if (!verifyAdrsBatches(wc, readAt, chunkBuf, 80 + pkOff, nrows, 8, 8192, wipe, (w, view, batch, bytes, wp) => {
      if (w) {
        const nxt = wcBytes(w, view, (x, n) => x.e.adm_web_verify_adrs_pks_batch(x.ioPtr, n, batch, hasPrev, prevPk, x.outPtr, x.outCap) !== 0 ? null : readI64SignedLE(wcMemU8(x, x.outPtr, 8), 0), wp ? bytes : 0, wp ? 8 : 0);
        if (nxt === null) return false;
        prevPk = nxt; hasPrev = 1; return true;
      }
      for (let j = 0; j < batch; j++) { const pk = readI61LE(view, j * 8); if (pk === null || (hasPrev && pk <= prevPk)) return false; prevPk = pk; hasPrev = 1; }
      return true;
    })) return false;
    if (!verifyAdrsBatches(wc, readAt, chunkBuf, 80 + offsOff, nrows + 1, 4, 16384, wipe, (w, view, batch, bytes, wp) => {
      if (w) {
        const nxt = wcBytes(w, view, (x, n) => x.e.adm_web_verify_adrs_offs_batch(x.ioPtr, n, batch, isFirst, dataStart, prevO, endOff, x.outPtr, x.outCap) !== 0 ? -1 : readU32LE(wcMemU8(x, x.outPtr, 4), 0), wp ? bytes : 0, wp ? 4 : 0);
        if (nxt < 0) return false;
        prevO = nxt; isFirst = 0; return true;
      }
      for (let j = 0; j < batch; j++) {
        const oi = readU32LE(view, j * 4);
        if (isFirst) { if (oi !== dataStart) return false; isFirst = 0; } else if (oi < prevO || oi > endOff) return false;
        prevO = oi;
      }
      return true;
    }) || prevO !== endOff) return false;
    prevTid = tid; prevEnd = endOff;
  }
  return prevEnd === payLen;
}

export const verifyAdrsFullStructSh = (sh, payLen, chunkBuf) => verifyAdrsFullStructReader((off, dst) => sh.read(dst, { at: off }), payLen, chunkBuf, false);

export function verifySealedInnerV1(pt, expLen, expCrc, expKind = 2) {
  if (!(pt instanceof Uint8Array) || !Number.isSafeInteger(expLen) || pt.byteLength !== expLen || pt.byteLength < ADMS_MIN_BYTES || pt.byteLength > ADMS_MAX_FILE_BYTES || !isByteInt(expKind)) return false;
  const wc = getWc();
  if (wc && pt.byteLength <= wc.ioCap) return wcBytes(wc, pt, (w, n) => w.e.adm_web_verify_sealed_inner_v1(w.ioPtr, n, expLen, expCrc >>> 0, expKind) === 1, pt.byteLength);
  if (readU32LE(pt, 0) !== 0x534d4441 || readU32LE(pt, 4) !== 1 || pt[8] !== expKind || pt[9] || pt[10] || pt[11]) return false;
  const payLen = Number(readU64LE(pt, 64));
  if (!Number.isSafeInteger(payLen) || 84 + payLen !== expLen) return false;
  const computed = crc32cUpdate(0, pt, 0, pt.byteLength - 4, true);
  if (computed !== readU32LE(pt, pt.byteLength - 4) || computed !== (expCrc >>> 0)) return false;
  if (expKind !== 2) return true;
  const chunkBuf = new Uint8Array(65536);
  try {
    return verifyAdrsFullStructReader((off, dst) => (off < 0 || off + dst.byteLength > pt.byteLength) ? -1 : (dst.set(pt.subarray(off, off + dst.byteLength)), dst.byteLength), payLen, chunkBuf, true);
  } finally { chunkBuf.fill(0); }
}

export function classifyEditionWasm(flags, s0Gen, log1Sz, cre, stb) {
  const wc = getWc();
  if (!wc) return -1;
  return wcRun(wc, (w) => {
    const m = wcMemU8(w, w.ioPtr, 40); m.fill(0); writeU32LE(m, 0, flags >>> 0);
    if (cre) { m[4] = cre.mode & 0xff; m[5] = cre.cls & 0xff; writeU64LE(m, 24, cre.heapBudget); }
    if (stb) { m[6] = stb.mode & 0xff; m[7] = stb.cls & 0xff; writeU64LE(m, 32, stb.heapBudget); }
    writeU64LE(m, 8, s0Gen); writeU64LE(m, 16, log1Sz);
    return w.e.adm_web_classify_edition(w.ioPtr, 40);
  });
}

export function resolveDestroyGateWasm(flags, adapterCls, strongestCls, dest, cre, stb, s0, s1) {
  const wc = getWc();
  if (!wc) return null;
  return wcRun(wc, (w) => {
    const m = wcMemU8(w, w.ioPtr, 16); m.fill(0); writeU32LE(m, 0, flags >>> 0); m[4] = adapterCls & 0xff; m[5] = strongestCls & 0xff;
    const put = (o, r) => { if (r) { m[o] = r.mode & 0xff; m[o + 1] = r.cls & 0xff; } };
    put(6, dest); put(8, cre); put(10, stb); put(12, s0); put(14, s1);
    if (w.e.adm_web_resolve_destroy_gate(w.ioPtr, 16, w.outPtr, w.outCap) !== 0) return { ok: false, error: 'persist-failed' };
    const o = wcMemU8(w, w.outPtr, 3); return { ok: true, mode: o[0], cls: o[1], alreadyDestroying: o[2] === 1 };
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

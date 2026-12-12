/**
 * Zero-dependency binary codecs for AlienDB Mobile Web SDK:
 * - Castagnoli CRC32C (0x82f63b78 table-driven)
 * - ADMQ / ADMR v1 binary wire protocol (lib/db_mobile/proto.aln)
 * - Strict BigInt signed 61-bit / unsigned 60-bit range guards (Design §5.4)
 * - Adapter records ADMK / ADMT / ADMD / ADMF & ADMN 64 KiB slot-header validator (lib/db_mobile/store.aln, segment.aln)
 * - `+`-encoded DB names (<= 120 B), edition IDs, boot IDs, and engine filename classifiers.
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
  CREATE: 1,
  OPEN_SELECT: 2,
  OPEN_BEGIN: 3,
  INSPECT: 4,
  LOAD: 5,
  OPEN_END: 6,
  STATS: 7,
  POLL: 8,
  LOAD_CHUNK: 9,
  OPEN_DEFS: 10,
  WRITE: 16,
  NEW_ID: 17,
  GET: 18,
  QUERY: 19,
  SEARCH: 20,
  VECTOR_SEARCH: 21,
  SUBSCRIBE: 32,
  UNSUBSCRIBE: 33,
  SUBSCRIPTION_RESULT: 34,
  SYNC_CREATE_GROUP: 48,
  SYNC_JOIN: 49,
  SYNC_PASS: 50,
  SYNC_STEP: 51,
  SYNC_ABORT: 52,
  PERSISTED: 64,
  FLUSHED: 65,
  PERSIST_FAILED: 66,
  WRITTEN: 67,
  MANIFEST_PUBLISHED: 68,
  MANIFEST_FAILED: 69,
  MAINTAIN: 70,
  CHECKPOINT_READ_CHUNK: 71,
  CHECKPOINT_ATTACH_EXT: 72,
});

export const STATUS = Object.freeze({
  OK: 0,
  BAD_REQUEST: 901,
  NOT_OPEN: 902,
  ALREADY_OPEN: 903,
  UNSUPPORTED_PROFILE: 904,
  DURABILITY_UNAVAILABLE: 905,
  SCHEMA_TOO_NEW: 906,
  SCHEMA_OLDER: 907,
  INDEX_UNAVAILABLE: 908,
  HANDLE_POISONED: 909,
  UNKNOWN_OP: 910,
  DUPLICATE_KEY: 911,
  NOT_FOUND: 912,
  BUSY: 913,
  CORRUPT: 914,
});

export const ABI_ERR = Object.freeze({
  BAD_HANDLE: -1n,
  SPAN: -2n,
  RANGE: -4n,
  NO_RESP: -5n,
  RESP_PENDING: -6n,
  POISONED: -7n,
  BUSY: -8n,
  FULL: -9n,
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

/** Map an ADMR status code to a typed DbErrorCode (matches lib/db_mobile/step_codec.aln & engine.aln). */
export function errorCodeFromStatus(status) {
  if (status === STATUS.BAD_REQUEST || status === STATUS.UNKNOWN_OP) return 'bad-argument';
  if (status === STATUS.NOT_OPEN || status === STATUS.ALREADY_OPEN) return 'invalid-state';
  if (status === STATUS.UNSUPPORTED_PROFILE) return 'unsupported-profile';
  if (status === STATUS.DURABILITY_UNAVAILABLE) return 'durability-unavailable';
  if (status === STATUS.SCHEMA_TOO_NEW) return 'schema-too-new';
  if (status === STATUS.SCHEMA_OLDER) return 'schema-older';
  if (status === STATUS.INDEX_UNAVAILABLE) return 'index-unavailable';
  if (status === STATUS.HANDLE_POISONED) return 'handle-poisoned';
  if (status === STATUS.DUPLICATE_KEY) return 'duplicate-key';
  if (status === STATUS.NOT_FOUND) return 'not-found';
  if (status === STATUS.BUSY) return 'busy';
  if (status === STATUS.CORRUPT) return 'database-corrupt';
  // Engine errors (100 + eng-err-code from lib/db_mobile/engine.aln:86-91)
  if (status === 101) return 'bad-argument';
  if (status === 102) return 'schema-error';
  if (status === 103) return 'not-found';
  if (status === 104) return 'read-only';
  if (status === 105) return 'handle-poisoned';
  if (status === 106) return 'invalid-state';
  if (status === 107) return 'maintenance-required';
  if (status === 108) return 'persist-backlog';
  if (status === 109) return 'maintenance-required';
  if (status === 110) return 'storage-full';
  if (status === 111) return 'capacity-exceeded';
  if (status === 112) return 'database-corrupt';
  if (status === 113) return 'limit-exceeded';
  if (status === 114) return 'internal-error';
  // Query errors (200 + qry-err-code from lib/db_mobile/query.aln)
  if (status === 201 || status === 202) return 'bad-argument';
  if (status === 203 || status === 204 || status === 205) return 'limit-exceeded';
  if (status === 206) return 'invalid-state';
  if (status === 207) return 'database-corrupt';
  // Recovery corruption errors (401..412)
  if (status >= 401 && status <= 412) return 'database-corrupt';
  if (status === 1) return 'capacity-exceeded';
  if (status >= 2 && status <= 16) return 'protocol-error';
  return 'protocol-error';
}

// ---------------------------------------------------------------------------
// Castagnoli CRC32C (0x82f63b78 reflected polynomial)
// ---------------------------------------------------------------------------

const CRC32C_TABLE = (() => {
  const tbl = new Uint32Array(256);
  for (let i = 0; i < 256; i++) {
    let c = i >>> 0;
    for (let j = 0; j < 8; j++) {
      c = (c & 1) !== 0 ? ((c >>> 1) ^ 0x82f63b78) >>> 0 : (c >>> 1);
    }
    tbl[i] = c >>> 0;
  }
  return tbl;
})();

/** Incrementally update a running Castagnoli CRC32C over bytes[offset .. offset + length). */
export function crc32cUpdate(seed, bytes, offset = 0, length = bytes.byteLength - offset) {
  let crc = ((seed >>> 0) ^ 0xffffffff) >>> 0;
  const end = offset + length;
  for (let i = offset; i < end; i++) {
    crc = (CRC32C_TABLE[(crc ^ bytes[i]) & 0xff] ^ (crc >>> 8)) >>> 0;
  }
  return (crc ^ 0xffffffff) >>> 0;
}

/** Compute Castagnoli CRC32C over bytes[offset .. offset + length). */
export function crc32c(bytes, offset = 0, length = bytes.byteLength - offset) {
  return crc32cUpdate(0, bytes, offset, length);
}

// ---------------------------------------------------------------------------
// Strict BigInt Signed 61-bit & Unsigned 60-bit Guards (Design §5.4)
// ---------------------------------------------------------------------------

export function isI61(v) {
  return typeof v === 'bigint' && v >= I61_MIN && v <= I61_MAX;
}

export function isU60(v) {
  return typeof v === 'bigint' && v >= 0n && v <= U60_MAX;
}

/** Enforce strict signed 61-bit BigInt range before encoding or passing to Wasm. */
export function assertI61(v, label = 'i64') {
  if (typeof v !== 'bigint') {
    throw new AlienDBError('bad-argument', `${label}: expected bigint`);
  }
  if (v < I61_MIN || v > I61_MAX) {
    throw new AlienDBError('bad-argument', `${label}: integer outside signed 61-bit range [-2^60, 2^60 - 1]`);
  }
  return v;
}

/** Enforce strict unsigned 60-bit BigInt range [0, 2^60 - 1]. */
export function assertU60(v, label = 'u60') {
  if (typeof v !== 'bigint') {
    throw new AlienDBError('bad-argument', `${label}: expected bigint`);
  }
  if (v < 0n || v > U60_MAX) {
    throw new AlienDBError('bad-argument', `${label}: integer outside unsigned 60-bit range [0, 2^60 - 1]`);
  }
  return v;
}

// ---------------------------------------------------------------------------
// UTF-8 Helpers & Low-Level Little-Endian Read/Write
// ---------------------------------------------------------------------------

const textEncoder = new TextEncoder();
const textDecoderFatal = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });

/** Reject lone UTF-16 surrogates before UTF-8 encoding so invalid JS strings never silently become U+FFFD. */
function assertWellFormedString(s) {
  if (typeof s !== 'string') {
    throw new AlienDBError('bad-argument', 'admp: expected string');
  }
  for (let i = 0; i < s.length; i++) {
    const cu = s.charCodeAt(i);
    if (cu >= 0xd800 && cu <= 0xdbff) {
      if (i + 1 >= s.length) {
        throw new AlienDBError('bad-argument', 'admp: unpaired high surrogate in string');
      }
      const next = s.charCodeAt(i + 1);
      if (next < 0xdc00 || next > 0xdfff) {
        throw new AlienDBError('bad-argument', 'admp: unpaired high surrogate in string');
      }
      i++;
    } else if (cu >= 0xdc00 && cu <= 0xdfff) {
      throw new AlienDBError('bad-argument', 'admp: unpaired low surrogate in string');
    }
  }
}

function readU16LE(b, off) {
  return (b[off] | (b[off + 1] << 8)) >>> 0;
}

function readU32LE(b, off) {
  return (b[off] | (b[off + 1] << 8) | (b[off + 2] << 16) | (b[off + 3] << 24)) >>> 0;
}

function writeU16LE(b, off, v) {
  b[off] = v & 0xff;
  b[off + 1] = (v >>> 8) & 0xff;
}

function writeU32LE(b, off, v) {
  b[off] = v & 0xff;
  b[off + 1] = (v >>> 8) & 0xff;
  b[off + 2] = (v >>> 16) & 0xff;
  b[off + 3] = (v >>> 24) & 0xff;
}

function writeI64LE(b, off, v) {
  const u = BigInt.asUintN(64, v);
  const lo = Number(u & 0xffffffffn) >>> 0;
  const hi = Number((u >> 32n) & 0xffffffffn) >>> 0;
  writeU32LE(b, off, lo);
  writeU32LE(b, off + 4, hi);
}

function readI61LE(b, off) {
  const lo = readU32LE(b, off);
  const hi = readU32LE(b, off + 4);
  const top4 = (hi & 0xf0000000) >>> 0;
  if (top4 === 0) {
    return (BigInt(hi) << 32n) | BigInt(lo);
  }
  if (top4 === 0xf0000000) {
    const low60 = (BigInt(hi & 0x0fffffff) << 32n) | BigInt(lo);
    return I61_MIN + low60;
  }
  return null;
}

function readU60LE(b, off) {
  const lo = readU32LE(b, off);
  const hi = readU32LE(b, off + 4);
  if ((hi & 0xf0000000) !== 0) return -1n;
  return (BigInt(hi) << 32n) | BigInt(lo);
}

function matchAscii4(b, off, s) {
  return (
    b[off] === s.charCodeAt(0) &&
    b[off + 1] === s.charCodeAt(1) &&
    b[off + 2] === s.charCodeAt(2) &&
    b[off + 3] === s.charCodeAt(3)
  );
}

function writeAscii(b, off, s) {
  for (let i = 0; i < s.length; i++) {
    b[off + i] = s.charCodeAt(i);
  }
}

function readAscii(b, off, len) {
  let out = '';
  for (let i = 0; i < len; i++) {
    out += String.fromCharCode(b[off + i]);
  }
  return out;
}

// ---------------------------------------------------------------------------
// ADMQ / ADMR v1 Protocol Codec (lib/db_mobile/proto.aln)
// ---------------------------------------------------------------------------

/** Compute persistent 256 MiB wasm32 decode budget matching proto.aln `admq-wasm-budget`. */
export function admqWasmBudget(rawLen, callerBudget = ADMP_WASM_TOTAL_CAP) {
  if (rawLen < 0 || callerBudget < 0) return 0;
  const rem = ADMP_WASM_TOTAL_CAP - rawLen;
  const cap = rem < 0 ? 0 : rem;
  return callerBudget < cap ? callerBudget : cap;
}

export function admqOpValid(op) {
  return (
    Number.isInteger(op) &&
    ((op >= 1 && op <= 10) ||
      (op >= 16 && op <= 21) ||
      (op >= 32 && op <= 34) ||
      (op >= 48 && op <= 52) ||
      (op >= 64 && op <= 72))
  );
}

export function admrStatusValid(status) {
  return Number.isInteger(status) && status >= 0 && status < 65536;
}

function blobCharge(n) {
  return (n + 8) & ~7;
}

/** Measure and pre-encode UTF-8 strings into a flat plan before allocating the exact ADMQ/ADMR buffer. */
function measureMv(v, depth, room, encodedStrings) {
  if (depth > ADMP_MAX_DEPTH) {
    throw new AlienDBError('protocol-error', 'admp: nesting deeper than 8 levels', 13);
  }
  let size;
  if (v === null) {
    size = 1;
  } else if (typeof v === 'boolean') {
    size = 1;
  } else if (typeof v === 'bigint') {
    assertI61(v, 'admp integer');
    size = 9;
  } else if (typeof v === 'number') {
    if (!Number.isFinite(v)) {
      throw new AlienDBError('protocol-error', 'admp: non-finite f64', 10);
    }
    size = 9;
  } else if (typeof v === 'string') {
    assertWellFormedString(v);
    const utf8 = textEncoder.encode(v);
    size = 5 + utf8.byteLength;
    if (size > room) {
      throw new AlienDBError('protocol-error', 'admp: message over the size limit', 1);
    }
    encodedStrings.push(utf8);
  } else if (v instanceof Uint8Array) {
    size = 5 + v.byteLength;
  } else if (Array.isArray(v)) {
    if (v.length > ADMP_MAX_LIST_ITEMS) {
      throw new AlienDBError('protocol-error', 'admp: list longer than 65,536 values', 12);
    }
    if (5 > room) {
      throw new AlienDBError('protocol-error', 'admp: message over the size limit', 1);
    }
    let acc = 5;
    for (let i = 0; i < v.length; i++) {
      acc += measureMv(v[i], depth + 1, room - acc, encodedStrings);
    }
    size = acc;
  } else {
    throw new AlienDBError('bad-argument', `admp: unencodable value type ${typeof v}`, 16);
  }
  if (size > room) {
    throw new AlienDBError('protocol-error', 'admp: message over the size limit', 1);
  }
  return size;
}

const f64Scratch = new ArrayBuffer(8);
const f64View = new DataView(f64Scratch);
const f64Bytes = new Uint8Array(f64Scratch);

function writeMv(out, off, v, encodedStrings, strCursor) {
  if (v === null) {
    out[off] = 0;
    return off + 1;
  }
  if (typeof v === 'boolean') {
    out[off] = v ? 2 : 1;
    return off + 1;
  }
  if (typeof v === 'bigint') {
    out[off] = 3;
    writeI64LE(out, off + 1, v);
    return off + 9;
  }
  if (typeof v === 'number') {
    out[off] = 4;
    f64View.setFloat64(0, v, true);
    out.set(f64Bytes, off + 1);
    return off + 9;
  }
  if (typeof v === 'string') {
    const utf8 = encodedStrings[strCursor.idx++];
    out[off] = 5;
    writeU32LE(out, off + 1, utf8.byteLength);
    out.set(utf8, off + 5);
    return off + 5 + utf8.byteLength;
  }
  if (v instanceof Uint8Array) {
    out[off] = 6;
    writeU32LE(out, off + 1, v.byteLength);
    out.set(v, off + 5);
    return off + 5 + v.byteLength;
  }
  out[off] = 7;
  writeU32LE(out, off + 1, v.length);
  let p = off + 5;
  for (let i = 0; i < v.length; i++) {
    p = writeMv(out, p, v[i], encodedStrings, strCursor);
  }
  return p;
}

function encodeMsg(magic, code, body, limit) {
  const encodedStrings = [];
  const bodySize = measureMv(body, 1, limit - 20, encodedStrings);
  const total = bodySize + 20;
  const out = new Uint8Array(total);
  writeAscii(out, 0, magic);
  writeU32LE(out, 4, ADMP_VERSION);
  writeU32LE(out, 8, total);
  writeU32LE(out, 12, code);
  const endPos = writeMv(out, 16, body, encodedStrings, { idx: 0 });
  if (endPos !== total - 4) {
    throw new AlienDBError('protocol-error', 'admp: internal encode length mismatch', 16);
  }
  const crc = crc32c(out, 0, total - 4);
  writeU32LE(out, total - 4, crc);
  return out;
}

/** Encode an ADMQ v1 request message. */
export function admqEncode(op, body) {
  if (!admqOpValid(op)) {
    throw new AlienDBError('protocol-error', `admp: unknown operation ${op}`, 6);
  }
  return encodeMsg('ADMQ', op, body, ADMQ_MAX_BYTES);
}

/** Encode an ADMR v1 response message. */
export function admrEncode(status, body) {
  if (!admrStatusValid(status)) {
    throw new AlienDBError('protocol-error', `admp: invalid response status ${status}`, 6);
  }
  return encodeMsg('ADMR', status, body, ADMR_MAX_BYTES);
}

/** Compute decoded heap charge of an Mv tree matching proto.aln `mv-heap-charge`. */
export function mvHeapCharge(v, cap = ADMP_MAX_HEAP_BYTES) {
  const eff = cap > ADMP_MAX_HEAP_BYTES ? ADMP_MAX_HEAP_BYTES : cap;
  if (cap < 0) return ADMP_VALUE_CHARGE;
  if (eff < ADMP_VALUE_CHARGE) return cap + 1;
  const rem = extraRem(v, eff - ADMP_VALUE_CHARGE, 1);
  return rem >= 0 ? eff - rem : cap + 1;
}

function extraRem(v, rem, depth) {
  if (rem < 0 || depth > ADMP_MAX_DEPTH) return -1;
  if (typeof v === 'string') {
    const bc = blobCharge(textEncoder.encode(v).byteLength);
    return bc > rem ? -1 : rem - bc;
  }
  if (v instanceof Uint8Array) {
    const bc = blobCharge(v.byteLength);
    return bc > rem ? -1 : rem - bc;
  }
  if (Array.isArray(v)) {
    const n = v.length;
    if (n > ADMP_MAX_LIST_ITEMS || ADMP_SLOT_CHARGE > rem) return -1;
    const r1 = rem - ADMP_SLOT_CHARGE;
    if (n > Math.floor(r1 / ADMP_VALUE_CHARGE)) return -1;
    let cur = r1 - n * ADMP_VALUE_CHARGE;
    for (let i = 0; i < n; i++) {
      cur = extraRem(v[i], cur, depth + 1);
      if (cur < 0) return -1;
    }
    return cur;
  }
  return rem;
}

function decodeMv(raw, end, off, depth, state, rsv) {
  if (off >= end - rsv) {
    throw new AlienDBError('protocol-error', 'admp: value runs past the body', 7);
  }
  const tag = raw[off];
  const p = off + 1;
  if (tag === 0) return { val: null, next: p };
  if (tag === 1) return { val: false, next: p };
  if (tag === 2) return { val: true, next: p };
  if (tag === 3) {
    if (p + 8 > end - rsv) {
      throw new AlienDBError('protocol-error', 'admp: truncated integer', 7);
    }
    const n = readI61LE(raw, p);
    if (n === null) {
      throw new AlienDBError('protocol-error', 'admp: integer outside the signed 61-bit range', 9);
    }
    return { val: n, next: p + 8 };
  }
  if (tag === 4) {
    if (p + 8 > end - rsv) {
      throw new AlienDBError('protocol-error', 'admp: truncated f64', 7);
    }
    const hi = readU32LE(raw, p + 4);
    if ((hi & 0x7ff00000) === 0x7ff00000) {
      throw new AlienDBError('protocol-error', 'admp: non-finite f64', 10);
    }
    f64Bytes.set(raw.subarray(p, p + 8), 0);
    return { val: f64View.getFloat64(0, true), next: p + 8 };
  }
  if (tag === 5 || tag === 6) {
    if (p + 4 > end - rsv) {
      throw new AlienDBError('protocol-error', 'admp: truncated blob length', 7);
    }
    const n = readU32LE(raw, p);
    const start = p + 4;
    if (n > end - start - rsv) {
      throw new AlienDBError('protocol-error', 'admp: blob runs past body', 7);
    }
    const bc = blobCharge(n);
    if (bc > state.left) {
      throw new AlienDBError('protocol-error', 'admp: decoding would exceed the heap budget', 14);
    }
    state.left -= bc;
    const slice = raw.slice(start, start + n);
    if (tag === 6) {
      return { val: slice, next: start + n };
    }
    try {
      const s = textDecoderFatal.decode(slice);
      return { val: s, next: start + n };
    } catch {
      throw new AlienDBError('protocol-error', 'admp: string is not valid UTF-8', 11);
    }
  }
  if (tag === 7) {
    if (p + 4 > end - rsv) {
      throw new AlienDBError('protocol-error', 'admp: truncated list count', 7);
    }
    const count = readU32LE(raw, p);
    const start = p + 4;
    if (count > ADMP_MAX_LIST_ITEMS) {
      throw new AlienDBError('protocol-error', 'admp: list longer than 65,536 values', 12);
    }
    if (count > end - start - rsv) {
      throw new AlienDBError('protocol-error', 'admp: list runs past body', 7);
    }
    const need = ADMP_SLOT_CHARGE + count * ADMP_VALUE_CHARGE;
    if (need > state.left) {
      throw new AlienDBError('protocol-error', 'admp: decoding would exceed the heap budget', 14);
    }
    state.left -= need;
    if (count === 0) return { val: [], next: start };
    if (depth >= ADMP_MAX_DEPTH) {
      throw new AlienDBError('protocol-error', 'admp: nesting deeper than 8 levels', 13);
    }
    const items = new Array(count);
    let cur = start;
    for (let i = 0; i < count; i++) {
      const elem = decodeMv(raw, end, cur, depth + 1, state, rsv + (count - i - 1));
      items[i] = elem.val;
      cur = elem.next;
    }
    return { val: items, next: cur };
  }
  throw new AlienDBError('protocol-error', `admp: unknown value tag ${tag}`, 8);
}

function decodeMsg(raw, expectedMagic, limit, isReq, budget = ADMP_MAX_HEAP_BYTES) {
  if (!(raw instanceof Uint8Array)) {
    throw new AlienDBError('protocol-error', 'admp: expected Uint8Array', 2);
  }
  const n = raw.byteLength;
  if (n > limit) {
    throw new AlienDBError('protocol-error', 'admp: message over the size limit', 1);
  }
  if (n < ADMP_MIN_BYTES) {
    throw new AlienDBError('protocol-error', 'admp: message shorter than minimum length', 2);
  }
  const total = readU32LE(raw, 8);
  if (total !== n) {
    throw new AlienDBError('protocol-error', 'admp: total length differs from the message size', 2);
  }
  if (!matchAscii4(raw, 0, expectedMagic)) {
    throw new AlienDBError('protocol-error', 'admp: bad magic', 3);
  }
  const ver = readU32LE(raw, 4);
  if (ver !== ADMP_VERSION) {
    throw new AlienDBError('protocol-error', 'admp: unsupported version', 4);
  }
  const storedCrc = readU32LE(raw, n - 4);
  const calcCrc = crc32c(raw, 0, n - 4);
  if (storedCrc !== calcCrc) {
    throw new AlienDBError('protocol-error', 'admp: CRC32C mismatch', 5);
  }
  const code = readU32LE(raw, 12);
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) {
    throw new AlienDBError('protocol-error', 'admp: unknown operation or status', 6);
  }
  const totalCap = Math.max(0, ADMP_MAX_TOTAL_BYTES - n);
  const effBudget = Math.min(budget, ADMP_MAX_HEAP_BYTES, totalCap);
  if (effBudget < ADMP_VALUE_CHARGE) {
    throw new AlienDBError('protocol-error', 'admp: decoding would exceed the heap budget', 14);
  }
  const state = { left: effBudget - ADMP_VALUE_CHARGE };
  const end = n - 4;
  const res = decodeMv(raw, end, 16, 1, state, 0);
  if (res.next !== end) {
    throw new AlienDBError('protocol-error', 'admp: trailing bytes after the body', 15);
  }
  return { code, body: res.val };
}

/** Fail-closed decode of an ADMQ v1 request message. */
export function admqDecode(raw, budget = ADMP_MAX_HEAP_BYTES) {
  return decodeMsg(raw, 'ADMQ', ADMQ_MAX_BYTES, true, budget);
}

/** Fail-closed decode of an ADMR v1 response message. */
export function admrDecode(raw, budget = ADMP_MAX_HEAP_BYTES) {
  return decodeMsg(raw, 'ADMR', ADMR_MAX_BYTES, false, budget);
}

// ---------------------------------------------------------------------------
// Name Encoding, Edition IDs, Durability Pairs & Engine Filenames
// ---------------------------------------------------------------------------

/** Validate raw database name: 1..120 ASCII chars in [A-Za-z0-9_-]. */
export function isValidDbName(name) {
  if (typeof name !== 'string' || name.length < 1 || name.length > STORE_MAX_NAME_BYTES) return false;
  for (let i = 0; i < name.length; i++) {
    const c = name.charCodeAt(i);
    const ok =
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122) ||
      (c >= 48 && c <= 57) ||
      c === 95 ||
      c === 45;
    if (!ok) return false;
  }
  return true;
}

/** Encode a valid raw DB name into its case-safe `+`-encoded directory name (<= 240 B). */
export function encodeDbName(name) {
  if (!isValidDbName(name)) {
    throw new AlienDBError('bad-argument', 'invalid database name (must be 1..120 ASCII [A-Za-z0-9_-])');
  }
  let out = '';
  for (let i = 0; i < name.length; i++) {
    const c = name.charCodeAt(i);
    if (c >= 65 && c <= 90) {
      out += '+' + String.fromCharCode(c + 32);
    } else {
      out += name[i];
    }
  }
  return out;
}

/** Validate a canonical `+`-encoded DB name matching lib/db_mobile/store.aln `enc-name-valid-p`. */
export function isValidEncodedName(s) {
  if (typeof s !== 'string' || s.length < 1 || s.length > STORE_MAX_ENC_NAME_BYTES) return false;
  let decLen = 0;
  for (let i = 0; i < s.length; ) {
    if (decLen >= STORE_MAX_NAME_BYTES) return false;
    const c = s.charCodeAt(i);
    if (c === 43) {
      if (i + 1 >= s.length) return false;
      const c2 = s.charCodeAt(i + 1);
      if (c2 < 97 || c2 > 122) return false;
      i += 2;
      decLen++;
    } else if ((c >= 97 && c <= 122) || (c >= 48 && c <= 57) || c === 95 || c === 45) {
      i += 1;
      decLen++;
    } else {
      return false;
    }
  }
  return decLen >= 1 && decLen <= STORE_MAX_NAME_BYTES;
}

function isLowerHexStr(s, start, end) {
  for (let i = start; i < end; i++) {
    const c = s.charCodeAt(i);
    if (!((c >= 48 && c <= 57) || (c >= 97 && c <= 102))) return false;
  }
  return true;
}

export function isValidEditionId(s) {
  return typeof s === 'string' && s.length === 16 && isLowerHexStr(s, 0, 16);
}

export function isValidEditionDir(s) {
  return typeof s === 'string' && s.length === 19 && s.startsWith('ed-') && isLowerHexStr(s, 3, 19);
}

export function isValidBootId(s) {
  if (typeof s !== 'string' || s.length < 1 || s.length > STORE_MAX_BOOT_BYTES) return false;
  if (s === '.' || s === '..' || s.toLowerCase() === 'unknown') return false;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    const ok =
      (c >= 48 && c <= 57) ||
      (c >= 65 && c <= 90) ||
      (c >= 97 && c <= 122) ||
      c === 45 ||
      c === 46 ||
      c === 58 ||
      c === 95;
    if (!ok) return false;
  }
  return true;
}

export function isDurabilityValid(mode, cls) {
  if (mode === DUR_MODE_NONE && cls === DUR_CLASS_NONE) return true;
  if ((mode === DUR_MODE_NORMAL || mode === DUR_MODE_FULL) && (cls === DUR_CLASS_TERM || cls === DUR_CLASS_POWER)) {
    return true;
  }
  return false;
}

const U60_MAX_DEC = '1152921504606846975';

function isCanonU60Dec(s, start, end, allowZero) {
  const n = end - start;
  if (n < 1 || n > 19) return false;
  if (n === 1) {
    const c = s.charCodeAt(start);
    return c >= (allowZero ? 48 : 49) && c <= 57;
  }
  if (s.charCodeAt(start) < 49 || s.charCodeAt(start) > 57) return false;
  for (let i = start + 1; i < end; i++) {
    const c = s.charCodeAt(i);
    if (c < 48 || c > 57) return false;
  }
  if (n === 19) {
    return s.slice(start, end) <= U60_MAX_DEC;
  }
  return true;
}

/** True iff fname matches `log-<seq>.adml` for canonical positive u60 seq (store.aln). */
export function isLogFileName(fname) {
  if (typeof fname !== 'string' || fname.length < 10 || fname.length > 28) return false;
  if (!fname.startsWith('log-') || !fname.endsWith('.adml')) return false;
  return isCanonU60Dec(fname, 4, fname.length - 5, false);
}

/** True iff fname matches `seg-<c>-<n>.adms` (segment.aln `seg-filename-valid-p`). */
export function isSegFileName(fname) {
  if (typeof fname !== 'string' || fname.length < 12 || fname.length > 32) return false;
  if (!fname.startsWith('seg-') || !fname.endsWith('.adms')) return false;
  const end = fname.length - 5;
  const dash = fname.indexOf('-', 4);
  if (dash <= 4 || dash >= end - 1) return false;
  return isCanonU60Dec(fname, 4, dash, false) && isCanonU60Dec(fname, dash + 1, end, true);
}

/** True iff fname matches one of the engine's S1 file naming patterns (store.aln `engine-file-name-p`). */
export function isEngineFileName(fname) {
  return (
    fname === 'manifest.0' ||
    fname === 'manifest.1' ||
    fname === 'genesis.adms' ||
    isLogFileName(fname) ||
    isSegFileName(fname)
  );
}

/** True iff fname is an engine file that initial creation never writes (evidence of use). */
export function isPostCreateEngineFile(fname) {
  return (
    isEngineFileName(fname) &&
    fname !== 'manifest.0' &&
    fname !== 'manifest.1' &&
    fname !== 'genesis.adms' &&
    fname !== 'log-1.adml'
  );
}

// ---------------------------------------------------------------------------
// Adapter Binary Record Codecs: ADMK, ADMT, ADMD, ADMF (lib/db_mobile/store.aln)
// ---------------------------------------------------------------------------

function encCreationRec(magic, rec) {
  const { mode, cls, heapBudget, edId, encName } = rec;
  if (
    !isDurabilityValid(mode, cls) ||
    typeof heapBudget !== 'bigint' ||
    heapBudget < 1n ||
    heapBudget > U60_MAX ||
    !isValidEditionId(edId) ||
    !isValidEncodedName(encName)
  ) {
    throw new AlienDBError('bad-argument', `invalid ${magic} creation record parameters`);
  }
  const nl = encName.length;
  const bodyLen = 38 + nl;
  const out = new Uint8Array(bodyLen + 4);
  writeAscii(out, 0, magic);
  writeU32LE(out, 4, STORE_REC_VERSION);
  out[8] = mode;
  out[9] = cls;
  writeU16LE(out, 10, 0);
  writeI64LE(out, 12, heapBudget);
  writeU16LE(out, 20, nl);
  writeAscii(out, 22, edId);
  writeAscii(out, 38, encName);
  writeU32LE(out, bodyLen, crc32c(out, 0, bodyLen));
  return out;
}

function decCreationRec(magic, b, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength < 43) return null;
  const nl = readU16LE(b, 20);
  if (b.byteLength !== 42 + nl) return null;
  if (!matchAscii4(b, 0, magic)) return null;
  if (readU32LE(b, 4) !== STORE_REC_VERSION) return null;
  if (readU32LE(b, b.byteLength - 4) !== crc32c(b, 0, b.byteLength - 4)) return null;
  if (readU16LE(b, 10) !== 0) return null;
  const mode = b[8];
  const cls = b[9];
  const heapBudget = readU60LE(b, 12);
  const edId = readAscii(b, 22, 16);
  const encName = readAscii(b, 38, nl);
  if (
    !isDurabilityValid(mode, cls) ||
    heapBudget < 1n ||
    !isValidEditionId(edId) ||
    !isValidEncodedName(encName) ||
    edId !== expEd ||
    encName !== expName
  ) {
    return null;
  }
  return { mode, cls, heapBudget, edId, encName };
}

/** Encode `.created` (ADMK) record byte-identically to lib/db_mobile/store.aln. */
export function admkEncode(rec) {
  return encCreationRec('ADMK', rec);
}

/** Decode and validate `.created` (ADMK) against expected edId & encName; returns null if invalid. */
export function admkDecode(bytes, expEd, expName) {
  return decCreationRec('ADMK', bytes, expEd, expName);
}

/** Encode `.stable` (ADMT) record byte-identically to lib/db_mobile/store.aln. */
export function admtEncode(rec) {
  return encCreationRec('ADMT', rec);
}

/** Decode and validate `.stable` (ADMT) against expected edId & encName; returns null if invalid. */
export function admtDecode(bytes, expEd, expName) {
  return decCreationRec('ADMT', bytes, expEd, expName);
}

/** Encode `.destroying` (ADMD) record byte-identically to lib/db_mobile/store.aln. */
export function admdEncode(rec) {
  const { mode, cls, edId, encName } = rec;
  if (!isDurabilityValid(mode, cls) || !isValidEditionId(edId) || !isValidEncodedName(encName)) {
    throw new AlienDBError('bad-argument', 'invalid ADMD destroy record parameters');
  }
  const nl = encName.length;
  const bodyLen = 30 + nl;
  const out = new Uint8Array(bodyLen + 4);
  writeAscii(out, 0, 'ADMD');
  writeU32LE(out, 4, STORE_REC_VERSION);
  out[8] = mode;
  out[9] = cls;
  writeU16LE(out, 10, 0);
  writeU16LE(out, 12, nl);
  writeAscii(out, 14, edId);
  writeAscii(out, 30, encName);
  writeU32LE(out, bodyLen, crc32c(out, 0, bodyLen));
  return out;
}

/** Decode and validate `.destroying` (ADMD) against expected edId & encName; returns null if invalid. */
export function admdDecode(b, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength < 35) return null;
  const nl = readU16LE(b, 12);
  if (b.byteLength !== 34 + nl) return null;
  if (!matchAscii4(b, 0, 'ADMD')) return null;
  if (readU32LE(b, 4) !== STORE_REC_VERSION) return null;
  if (readU32LE(b, b.byteLength - 4) !== crc32c(b, 0, b.byteLength - 4)) return null;
  if (readU16LE(b, 10) !== 0) return null;
  const mode = b[8];
  const cls = b[9];
  const edId = readAscii(b, 14, 16);
  const encName = readAscii(b, 30, nl);
  if (
    !isDurabilityValid(mode, cls) ||
    !isValidEditionId(edId) ||
    !isValidEncodedName(encName) ||
    edId !== expEd ||
    encName !== expName
  ) {
    return null;
  }
  return { mode, cls, edId, encName };
}

/** Encode `.write-failed` (ADMF) record byte-identically to lib/db_mobile/store.aln. */
export function admfEncode(rec) {
  const { bootKnown, bootId = '', edId, encName } = rec;
  const bk = Boolean(bootKnown);
  if (
    !isValidEditionId(edId) ||
    !isValidEncodedName(encName) ||
    (bk ? !isValidBootId(bootId) : bootId.length !== 0)
  ) {
    throw new AlienDBError('bad-argument', 'invalid ADMF write-failed record parameters');
  }
  const nl = encName.length;
  const bl = bootId.length;
  const bodyLen = 32 + nl + bl;
  const out = new Uint8Array(bodyLen + 4);
  writeAscii(out, 0, 'ADMF');
  writeU32LE(out, 4, STORE_REC_VERSION);
  out[8] = bk ? 1 : 0;
  out[9] = 0;
  out[10] = 0;
  out[11] = 0;
  writeU16LE(out, 12, nl);
  writeU16LE(out, 14, bl);
  writeAscii(out, 16, edId);
  writeAscii(out, 32, encName);
  if (bl > 0) writeAscii(out, 32 + nl, bootId);
  writeU32LE(out, bodyLen, crc32c(out, 0, bodyLen));
  return out;
}

/** Decode and validate `.write-failed` (ADMF) against expected edId & encName; returns null if invalid. */
export function admfDecode(b, expEd, expName) {
  if (!(b instanceof Uint8Array) || b.byteLength < 37) return null;
  const nl = readU16LE(b, 12);
  const bl = readU16LE(b, 14);
  if (b.byteLength !== 36 + nl + bl) return null;
  if (!matchAscii4(b, 0, 'ADMF')) return null;
  if (readU32LE(b, 4) !== STORE_REC_VERSION) return null;
  if (readU32LE(b, b.byteLength - 4) !== crc32c(b, 0, b.byteLength - 4)) return null;
  if (b[9] !== 0 || b[10] !== 0 || b[11] !== 0) return null;
  const bkb = b[8];
  if (bkb !== 0 && bkb !== 1) return null;
  const edId = readAscii(b, 16, 16);
  const encName = readAscii(b, 32, nl);
  const bootId = readAscii(b, 32 + nl, bl);
  if (!isValidEditionId(edId) || !isValidEncodedName(encName) || edId !== expEd || encName !== expName) {
    return null;
  }
  if (bkb === 0 && bl !== 0) return null;
  if (bkb === 1 && !isValidBootId(bootId)) return null;
  return { bootKnown: bkb === 1, bootId, edId, encName };
}

// ---------------------------------------------------------------------------
// ADMN 64 KiB Manifest Slot-Header Structural Validator (lib/db_mobile/segment.aln)
// ---------------------------------------------------------------------------

/** Extract { generation, mode, cls, heapBudget } from a structurally valid 64 KiB ADMN slot, or null. */
export function parseAdmnSlotHeader(slot) {
  if (!(slot instanceof Uint8Array) || slot.byteLength !== ADMN_SLOT_BYTES) return null;
  if (!matchAscii4(slot, 0, 'ADMN')) return null;
  if (readU32LE(slot, 4) !== ADMN_VERSION) return null;
  const storedCrc = readU32LE(slot, ADMN_SLOT_BYTES - 4);
  if (storedCrc !== crc32c(slot, 0, ADMN_SLOT_BYTES - 4)) return null;
  const generation = readU60LE(slot, 8);
  if (generation < 1n) return null;
  const mode = slot[16];
  const cls = slot[17];
  if (!isDurabilityValid(mode, cls)) return null;
  const heapBudget = readU60LE(slot, 20);
  return { generation, mode, cls, heapBudget };
}

/** Shared structural validity predicate matching lib/db_mobile/segment.aln `admn-structurally-valid-p`. */
export function isAdmnStructurallyValid(slot) {
  return parseAdmnSlotHeader(slot) !== null;
}

/** Parse durability mode name ('none'|'normal'|'full') to integer tag. */
export function durModeFromName(name) {
  if (name === 'none') return DUR_MODE_NONE;
  if (name === 'normal') return DUR_MODE_NORMAL;
  if (name === 'full') return DUR_MODE_FULL;
  throw new AlienDBError('bad-argument', `unknown durability mode: ${name}`);
}

/** Format durability mode tag to name. */
export function durModeToName(mode) {
  if (mode === DUR_MODE_NONE) return 'none';
  if (mode === DUR_MODE_NORMAL) return 'normal';
  if (mode === DUR_MODE_FULL) return 'full';
  return 'unknown';
}

/** Format durability class tag to name. */
export function durClassToName(cls) {
  if (cls === DUR_CLASS_NONE) return 'none';
  if (cls === DUR_CLASS_TERM) return 'termination-safe';
  if (cls === DUR_CLASS_POWER) return 'power-safe';
  return 'unknown';
}

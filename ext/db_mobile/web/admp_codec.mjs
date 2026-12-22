/**
 * Pure-Alien Wasm32 host-codec and state-machine bridge for AlienDB Mobile Web SDK.
 * Requires `web_codec.wasm` (0 host imports) for CRC32C, ADMP/ADMK/ADMT/ADMD/ADMF/ADMN/ADML/
 * ADMS/ADMB/ADRS codecs & verifiers, error/enum tables, OPFS edition inspection, and planners.
 */
export const ADMP_VERSION = 1, ADMP_HEADER_BYTES = 16, ADMP_MIN_BYTES = 21, ADMQ_MAX_BYTES = 16777216;
export const ADMR_MAX_BYTES = 4194304, ADMP_MAX_DEPTH = 8, ADMP_MAX_LIST_ITEMS = 65536;
export const ADMP_VALUE_CHARGE = 64, ADMP_SLOT_CHARGE = 32, ADMP_MAX_HEAP_BYTES = 25165824;
export const ADMP_MAX_TOTAL_BYTES = 35651584, ADMP_WASM_TOTAL_CAP = 12582912;
export const STORE_REC_VERSION = 1, STORE_MAX_NAME_BYTES = 120, STORE_MAX_ENC_NAME_BYTES = 240;
export const STORE_MAX_BOOT_BYTES = 128, STORE_QUAR_CAP = 64, STORE_HANDLE_CACHE_CAP = 16;
export const STORE_EARLY_FLUSH_CAP = 448, ADMN_VERSION = 1, ADMN_SLOT_BYTES = 65536;
export const ADML_HEADER_BYTES = 36, ADMS_MIN_BYTES = 84, ADMS_MAX_FILE_BYTES = 67108948;
export const ADMS_V2_MIN_BYTES = 100, ADMS_V2_MAX_FILE_BYTES = 67113060;
export const I61_MIN = -(1n << 60n), I61_MAX = (1n << 60n) - 1n, U60_MAX = (1n << 60n) - 1n;
export const DUR_MODE_NONE = 0, DUR_MODE_NORMAL = 1, DUR_MODE_FULL = 2;
export const DUR_CLASS_NONE = 0, DUR_CLASS_TERM = 1, DUR_CLASS_POWER = 2;
export const PROFILE_LOCAL = 0, PROFILE_CORE = 1, PROFILE_SEARCH = 2, PROFILE_FULL = 3;
export const OP = Object.freeze({
  CREATE: 1, OPEN_SELECT: 2, OPEN_BEGIN: 3, INSPECT: 4, LOAD: 5, OPEN_END: 6, STATS: 7, POLL: 8, LOAD_CHUNK: 9,
  OPEN_DEFS: 10, WRITE: 16, NEW_ID: 17, GET: 18, QUERY: 19, SEARCH: 20, VECTOR_SEARCH: 21, SUBSCRIBE: 32,
  UNSUBSCRIBE: 33, SUBSCRIPTION_RESULT: 34, SYNC_CREATE_GROUP: 48, SYNC_JOIN: 49, SYNC_PASS: 50, SYNC_STEP: 51,
  SYNC_ABORT: 52, PERSISTED: 64, FLUSHED: 65, PERSIST_FAILED: 66, WRITTEN: 67, MANIFEST_PUBLISHED: 68,
  MANIFEST_FAILED: 69, MAINTAIN: 70, CHECKPOINT_READ_CHUNK: 71, CHECKPOINT_ATTACH_EXT: 72,
});
export const STATUS = Object.freeze({
  OK: 0, BAD_REQUEST: 901, NOT_OPEN: 902, ALREADY_OPEN: 903, UNSUPPORTED_PROFILE: 904, DURABILITY_UNAVAILABLE: 905,
  SCHEMA_TOO_NEW: 906, SCHEMA_OLDER: 907, INDEX_UNAVAILABLE: 908, HANDLE_POISONED: 909, UNKNOWN_OP: 910,
  DUPLICATE_KEY: 911, NOT_FOUND: 912, BUSY: 913, CORRUPT: 914,
});
export const ABI_ERR = Object.freeze({
  BAD_HANDLE: -1n, SPAN: -2n, RANGE: -4n, NO_RESP: -5n, RESP_PENDING: -6n, POISONED: -7n, BUSY: -8n, FULL: -9n,
});
export class AlienDBError extends Error {
  constructor(code, message, status = 0, details = undefined) {
    super(message); this.name = 'AlienDBError'; this.code = code; this.status = status;
    if (details !== undefined) this.details = details;
  }
}
export const dbErr = (c, m, s = 0, d = undefined) => new AlienDBError(c, m, s, d);
export const te = new TextEncoder(), tdFatal = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const f64Buf = new ArrayBuffer(8), f64View = new DataView(f64Buf), f64Bytes = new Uint8Array(f64Buf);
export function toOwnedBytes(raw) {
  if (ArrayBuffer.isView(raw)) return new Uint8Array(raw.buffer, raw.byteOffset, raw.byteLength).slice();
  const sab = typeof SharedArrayBuffer !== 'undefined';
  if (raw instanceof ArrayBuffer || (sab && raw instanceof SharedArrayBuffer)) return new Uint8Array(raw).slice();
  throw dbErr('bad-argument', 'expected binary buffer');
}
export function wipeSealCfg(s) {
  if (!s || typeof s !== 'object') return;
  for (const k of ['dbId', 'dekAtRest', 'dekSync']) if (s[k] instanceof Uint8Array) s[k].fill(0);
}
export function snapSealCfg(v) {
  if (!v || typeof v !== 'object') return v;
  const out = Object.assign(Object.create(null), { groupId: v.groupId, minGeneration: v.minGeneration });
  try {
    for (const k of ['dbId', 'dekAtRest', 'dekSync']) {
      const x = v[k]; out[k] = x instanceof Uint8Array ? toOwnedBytes(x) : x;
    }
    return out;
  } catch (e) { wipeSealCfg(out); throw e; }
}
export const isValidSpan = (e, p, s) => Boolean(
  e?.memory?.buffer && Number.isSafeInteger(p) && p > 0 && Number.isSafeInteger(s) && s >= 0
  && p + s <= e.memory.buffer.byteLength,
);
export const safeFree = (e, p, s) => {
  if (isValidSpan(e, p, s)) try { e.alien_wasm_free(p >>> 0, s >>> 0); } catch {}
};
export function zeroSpan(e, ptr, cap, len = cap) {
  if (!e || !ptr || len <= 0) return;
  try {
    const b = e.memory?.buffer, n = Math.min(len, cap);
    if (b && ptr > 0 && ptr + n <= b.byteLength) new Uint8Array(b, ptr, n).fill(0);
  } catch {}
}
export function assertDisjointPair(e, pA, sA, pB, sB, label) {
  if (!isValidSpan(e, pA, sA) || !isValidSpan(e, pB, sB)) throw dbErr('protocol-error', `${label}: OOB`);
  if (pA + sA > pB && pB + sB > pA) throw dbErr('protocol-error', `${label}: overlap`);
}
export function allocDisjointPair(e, capA, capB, msgA, msgB) {
  const pA = Number(e.alien_wasm_alloc(capA)) >>> 0; if (!pA) throw dbErr('capacity-exceeded', msgA);
  if (!isValidSpan(e, pA, capA)) throw dbErr('protocol-error', 'allocPair: span A');
  const pB = Number(e.alien_wasm_alloc(capB)) >>> 0;
  if (!pB) { safeFree(e, pA, capA); throw dbErr('capacity-exceeded', msgB); }
  if (!isValidSpan(e, pB, capB)) { safeFree(e, pA, capA); throw dbErr('protocol-error', 'allocPair: span B'); }
  if (pA + capA > pB && pB + capB > pA) { safeFree(e, pA, capA); throw dbErr('protocol-error', 'allocPair: overlap'); }
  return [pA, pB];
}
export function instantiateZeroImportMod(src, label, requiredFns, missingCode = 'unsupported-platform') {
  const mod = src instanceof WebAssembly.Module ? src : new WebAssembly.Module(toOwnedBytes(src));
  if (WebAssembly.Module.imports(mod).length !== 0) throw dbErr('unsupported-platform', `${label}: imports`);
  const inst = new WebAssembly.Instance(mod, {}), e = inst.exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw dbErr(missingCode, `${label}: no memory`);
  for (const fn of requiredFns)
    if (!Object.hasOwn(e, fn) || typeof e[fn] !== 'function') throw dbErr(missingCode, `${label}: no ${fn}`);
  const rc = typeof e.alien_lib_init === 'function' ? e.alien_lib_init() : 0;
  if (rc !== 0 && rc !== 0n) throw dbErr('unsupported-platform', `${label} init ${rc}`);
  return { mod, inst, e };
}
const WC_IO_CAP = 524288, WC_OUT_CAP = 1024;
const WC_FNS = ['alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free'].concat(
  ('crc32c_update err_str proto_query parse_opt admp_validate admp_frame rpc_enum check_str encode_name '
    + 'is_protected_file parse_log_seq seg_kind check_adml_frame rec_encode rec_decode admn_slot_header '
    + 'admn_is_sealed admn_find_seg_meta seg_verify_init seg_verify_step opfs_inspect_ed plan_open_policy '
    + 'plan_seal_log_window check_ckpt_chunk admission_check clamp_free_space check_sync_policy plan_editions')
    .split(' ').map((s) => `adm_web_${s}`),
);
let _wc = null, _autoInitTried = false, _autoInitDisabled = false;
const wcU8 = (w, p, n) => {
  const b = w.e.memory.buffer;
  if (p < 0 || n < 0 || p + n > b.byteLength) throw dbErr('protocol-error', 'wasm span OOB');
  return new Uint8Array(b, p, n);
};
const wcIo = (w, b, off = 0) => {
  if (off < 0 || off + b.byteLength > w.ioCap) throw dbErr('bad-argument', 'wasm io cap');
  wcU8(w, w.ioPtr + off, b.byteLength).set(b); return w.ioPtr + off;
};
const putSegs = (dst, off, xs) => { for (const x of xs) if (x) { dst.set(x, off); off += x.byteLength; } return off; };
const teardownWc = (c) => {
  if (!c) return;
  zeroSpan(c.e, c.ioPtr, c.ioCap); zeroSpan(c.e, c.outPtr, c.outCap);
  safeFree(c.e, c.outPtr, c.outCap); safeFree(c.e, c.ioPtr, c.ioCap);
};
function instantiateWebCodecMod(src) {
  const { mod, e } = instantiateZeroImportMod(src, 'web_codec.wasm', WC_FNS);
  const [ioPtr, outPtr] = allocDisjointPair(e, WC_IO_CAP, WC_OUT_CAP, 'scratch alloc', 'out alloc');
  return { mod, e, ioPtr, ioCap: WC_IO_CAP, outPtr, outCap: WC_OUT_CAP };
}
export function initWebCodec(src) {
  if (src === null) { const prev = _wc; _wc = null; _autoInitDisabled = true; teardownWc(prev); return false; }
  if (!src) return false;
  const next = instantiateWebCodecMod(src), prev = _wc;
  _wc = next; _autoInitDisabled = false; _autoInitTried = true; teardownWc(prev); return true;
}
function getWc() {
  if (_wc || _autoInitTried || _autoInitDisabled) return _wc;
  _autoInitTried = true;
  try {
    const p = globalThis.process; if (typeof p?.getBuiltinModule !== 'function') return null;
    const fs = p.getBuiltinModule('node:fs'), url = p.getBuiltinModule('node:url');
    const path = p.getBuiltinModule('node:path'), dir = path.dirname(url.fileURLToPath(import.meta.url));
    const ps = [p.env?.DBM_WEB_CODEC_WASM, path.join(dir, 'dist', 'web_codec.wasm'), path.join(dir, 'web_codec.wasm')];
    for (const f of ps) if (f && fs.existsSync(f)) { initWebCodec(new Uint8Array(fs.readFileSync(f))); break; }
  } catch {}
  return _wc;
}
const requireWc = () => {
  const wc = getWc();
  if (!wc) throw dbErr('unsupported-platform', 'web_codec.wasm is not initialized; call initWebCodec(...)');
  return wc;
};
export const hasWebCodec = () => _wc !== null;
export const webCodecMemoryBytes = () => (_wc ? _wc.e.memory.buffer.byteLength : 0);
function wcRun(wc, fn, wIo = 0, wOut = 0) {
  try { return fn(wc); } catch (err) {
    if (err instanceof WebAssembly.RuntimeError) {
      zeroSpan(wc.e, wc.ioPtr, wc.ioCap, wIo); zeroSpan(wc.e, wc.outPtr, wc.outCap, wOut);
      const mod = wc.mod; _wc = null; try { _wc = instantiateWebCodecMod(mod); } catch { _wc = null; }
      throw dbErr('unknown-outcome', `web_codec trap: ${err.message}`, 0, { trapped: true });
    }
    throw err;
  } finally {
    if (_wc === wc) { zeroSpan(wc.e, wc.ioPtr, wc.ioCap, wIo); zeroSpan(wc.e, wc.outPtr, wc.outCap, wOut); }
  }
}
const wcCall = (fn, wIo = 0, wOut = 0) => wcRun(requireWc(), fn, wIo, wOut);
const wcBytes = (src, fn, wIn = 0, wOut = 0) => wcCall((w) => (wcIo(w, src), fn(w, src.byteLength)), wIn, wOut);
const wcOut = (fn, n, map) => wcCall((w) => (fn(w) === 0 ? map(wcU8(w, w.outPtr, n)) : null));
const wcErrStr = (k, c) => wcCall((w) => {
  const n = w.e.adm_web_err_str(k, c, w.outPtr, w.outCap);
  return n > 0 ? tdFatal.decode(wcU8(w, w.outPtr, n)) : 'protocol-error';
});
const throwProtoErr = (c) => {
  const k = c >= 1 && c <= 16 ? c : 16;
  throw dbErr('protocol-error', getWc() ? wcErrStr(1, k) : `admp: error (${k})`, k);
};
const isIntIn = (v, lo, hi) => Number.isSafeInteger(v) && v >= lo && v <= hi;
const isByte = (v) => isIntIn(v, 0, 255), isI31 = (v) => isIntIn(v, 0, 0x7fffffff);
const isI32 = (v) => isIntIn(v, -0x80000000, 0x7fffffff), isU32 = (v) => isIntIn(v, 0, 0xffffffff);
const allI32 = (...xs) => xs.every(isI32);
export const isI61 = (v) => typeof v === 'bigint' && v >= I61_MIN && v <= I61_MAX;
export const isU60 = (v) => typeof v === 'bigint' && v >= 0n && v <= U60_MAX;
const chkBig = (v, lo, hi, l, d) => {
  if (typeof v !== 'bigint') throw dbErr('bad-argument', `${l}: expected bigint`);
  if (v < lo || v > hi) throw dbErr('bad-argument', `${l}: outside ${d}`);
  return v;
};
export const assertI61 = (v, l = 'i64') => chkBig(v, I61_MIN, I61_MAX, l, 'signed 61-bit range');
export const assertU60 = (v, l = 'u60') => chkBig(v, 0n, U60_MAX, l, 'unsigned 60-bit range');
export const readU16LE = (b, o) => (b[o] | (b[o + 1] << 8)) >>> 0;
export const readU32LE = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
export const writeU16LE = (b, o, v) => { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; };
export const writeU32LE = (b, o, v) => {
  b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; b[o + 2] = (v >>> 16) & 0xff; b[o + 3] = (v >>> 24) & 0xff;
};
export const writeU64LE = (b, o, v) => {
  const u = BigInt.asUintN(64, BigInt(v));
  writeU32LE(b, o, Number(u & 0xffffffffn) >>> 0); writeU32LE(b, o + 4, Number((u >> 32n) & 0xffffffffn) >>> 0);
};
export const readU64LE = (b, o) => BigInt(readU32LE(b, o)) | (BigInt(readU32LE(b, o + 4)) << 32n);
const readI64SignedLE = (b, o) => BigInt.asIntN(64, readU64LE(b, o));
export function crc32cUpdate(seed, bytes, offset = 0, length = bytes.byteLength - offset, wipe = false) {
  const start = Math.max(0, offset | 0), rem0 = Math.min(bytes.byteLength, start + Math.max(0, length | 0)) - start;
  if (rem0 <= 0) return seed >>> 0;
  const wc = requireWc(); let cur = seed >>> 0;
  for (let pos = start, rem = rem0; rem > 0;) {
    const ch = Math.min(65536, rem);
    cur = wcRun(wc, (w) => {
      wcIo(w, bytes.subarray(pos, pos + ch)); return w.e.adm_web_crc32c_update(cur, w.ioPtr, ch) >>> 0;
    }, wipe ? ch : 0);
    pos += ch; rem -= ch;
  }
  return cur;
}
export const crc32c = (b, o = 0, l = b.byteLength - o) => crc32cUpdate(0, b, o, l);
const mkErrName = (k, fb) => (v) => (isI32(v) ? wcErrStr(k, v) : fb);
export const errorCodeFromStatus = mkErrName(0, 'protocol-error'), edStateName = mkErrName(6, 'corrupt');
export const durModeToName = mkErrName(4, 'unknown'), durClassToName = mkErrName(5, 'unknown');
const mapWasmErr = (k, def) => (rc, ctx) => {
  const n = Number(rc), [c, m] = wcErrStr(k, isI32(n) ? n : def).split('|');
  return dbErr(c, `${ctx}: ${m} (${rc})`, n);
};
export const mapAbiError = mapWasmErr(2, -99), mapSealError = mapWasmErr(3, -999);
export const admqWasmBudget = (rl, b = ADMP_WASM_TOTAL_CAP) => (
  (!Number.isSafeInteger(rl) || rl < 0 || !Number.isSafeInteger(b) || b < 0) ? 0
    : wcCall((w) => w.e.adm_web_proto_query(0, Math.min(rl, ADMP_WASM_TOTAL_CAP + 1), Math.min(b, ADMP_WASM_TOTAL_CAP)))
);
export const admqOpValid = (op) => isI31(op) && wcCall((w) => w.e.adm_web_proto_query(1, op, 0) === 1);
export const admrStatusValid = (s) => isI31(s) && wcCall((w) => w.e.adm_web_proto_query(2, s, 0) === 1);
export const isDurabilityValid = (m, c) => (
  isByte(m) && isByte(c) && wcCall((w) => w.e.adm_web_proto_query(3, m, c) === 1)
);
export const parseWebOpt = (k, v) => (!isI32(v) ? -1 : wcCall((w) => w.e.adm_web_parse_opt(k, v)));
function utf8LenWithin(s, maxB) {
  if (maxB < 0 || s.length > maxB) return -1;
  let n = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdfff) {
      if (c > 0xdbff || i + 1 >= s.length) return -2;
      const c2 = s.charCodeAt(++i); if (c2 < 0xdc00 || c2 > 0xdfff) return -2;
      n += 4;
    } else n += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    if (n > maxB) return -1;
  }
  return n;
}
function mvWalk(v, d, ctx) {
  if (d > ADMP_MAX_DEPTH) return ctx.enc ? throwProtoErr(13) : false;
  if (v === null || typeof v === 'boolean')
    return !ctx.enc ? true : (ctx.room < 1 ? throwProtoErr(1) : { sz: 1, snap: v });
  if (typeof v === 'bigint')
    return !ctx.enc ? isI61(v) : (assertI61(v, 'admp'), ctx.room < 9 ? throwProtoErr(1) : { sz: 9, snap: v });
  if (typeof v === 'number') {
    if (!Number.isFinite(v)) return ctx.enc ? throwProtoErr(10) : false;
    return !ctx.enc ? true : (ctx.room < 9 ? throwProtoErr(1) : { sz: 9, snap: v });
  }
  if (typeof v === 'string' || v instanceof Uint8Array) {
    const isS = typeof v === 'string';
    if (!ctx.enc) {
      const bl = isS ? utf8LenWithin(v, ctx.left - 1) : v.byteLength;
      if (bl < 0 || bl >= ctx.left) return false;
      const bc = (bl + 8) & ~7; return bc <= ctx.left && ((ctx.left -= bc), true);
    }
    const bl = isS ? utf8LenWithin(v, ctx.room - 5) : (5 + v.byteLength <= ctx.room ? v.byteLength : -1);
    if (bl < 0) throwProtoErr(bl === -2 ? 11 : 1);
    if (isS) { if (ctx.strs) ctx.strs.push(te.encode(v)); return { sz: 5 + bl, snap: v }; }
    const u = toOwnedBytes(v);
    if (5 + u.byteLength > ctx.room) throwProtoErr(1);
    return { sz: 5 + u.byteLength, snap: u };
  }
  if (!Array.isArray(v)) { if (ctx.enc) throw dbErr('bad-argument', `admp: ${typeof v}`, 16); return false; }
  const len = v.length; if (len > ADMP_MAX_LIST_ITEMS) return ctx.enc ? throwProtoErr(12) : false;
  if (len > 0 && d >= ADMP_MAX_DEPTH) return ctx.enc ? throwProtoErr(13) : false;
  if (!ctx.enc) {
    const nd = ADMP_SLOT_CHARGE + len * ADMP_VALUE_CHARGE;
    if (nd > ctx.left) return false;
    ctx.left -= nd;
    for (let i = 0; i < len; i++) if (!Object.hasOwn(v, i) || !mvWalk(v[i], d + 1, ctx)) return false;
    return true;
  }
  if (5 + len > ctx.room) throwProtoErr(1);
  let sz = 5; const arr = new Array(len), base = ctx.room;
  for (let i = 0; i < len; i++) {
    if (base - sz < len - i) throwProtoErr(1);
    if (!Object.hasOwn(v, i)) throw dbErr('bad-argument', 'admp: sparse array', 16);
    ctx.room = base - sz; const sub = mvWalk(v[i], d + 1, ctx); arr[i] = sub.snap; sz += sub.sz;
  }
  ctx.room = base; if (sz > base) throwProtoErr(1);
  return { sz, snap: ctx.strs ? arr : Object.freeze(arr) };
}
export const snapshotMv = (v, room = ADMQ_MAX_BYTES - 20) => mvWalk(v, 1, { enc: true, room, strs: null }).snap;
export function mvHeapCharge(v, cap = ADMP_MAX_HEAP_BYTES) {
  if (!Number.isSafeInteger(cap)) return ADMP_MAX_HEAP_BYTES + 1;
  if (cap < 0) return ADMP_VALUE_CHARGE;
  const eff = Math.min(cap, ADMP_MAX_HEAP_BYTES); if (eff < ADMP_VALUE_CHARGE) return cap + 1;
  const ctx = { enc: false, left: eff - ADMP_VALUE_CHARGE };
  return mvWalk(v, 1, ctx) ? eff - ctx.left : cap + 1;
}
function writeMv(out, off, v, strs, cur) {
  if (v === null || typeof v === 'boolean') { out[off] = v === null ? 0 : v ? 2 : 1; return off + 1; }
  if (typeof v === 'bigint') { out[off] = 3; writeU64LE(out, off + 1, v); return off + 9; }
  if (typeof v === 'number') {
    out[off] = 4; f64View.setFloat64(0, v, true); out.set(f64Bytes, off + 1); return off + 9;
  }
  if (typeof v === 'string' || v instanceof Uint8Array) {
    const isS = typeof v === 'string', u = isS ? strs[cur.i++] : v;
    out[off] = isS ? 5 : 6; writeU32LE(out, off + 1, u.byteLength); out.set(u, off + 5);
    return off + 5 + u.byteLength;
  }
  out[off] = 7; writeU32LE(out, off + 1, v.length); let p = off + 5;
  for (let i = 0; i < v.length; i++) p = writeMv(out, p, v[i], strs, cur);
  return p;
}
function decodeTrustedMv(raw, off) {
  const tag = raw[off], p = off + 1;
  if (tag <= 2) return { val: tag === 0 ? null : tag === 2, next: p };
  if (tag === 3) return { val: readI64SignedLE(raw, p), next: p + 8 };
  if (tag === 4) { f64Bytes.set(raw.subarray(p, p + 8), 0); return { val: f64View.getFloat64(0, true), next: p + 8 }; }
  const n = readU32LE(raw, p), s = p + 4;
  if (tag === 5) return { val: tdFatal.decode(raw.subarray(s, s + n)), next: s + n };
  if (tag === 6) return { val: raw.slice(s, s + n), next: s + n };
  const items = new Array(n); let cur = s;
  for (let i = 0; i < n; i++) { const el = decodeTrustedMv(raw, cur); items[i] = el.val; cur = el.next; }
  return { val: items, next: cur };
}
function encodeMsg(isReq, code, body) {
  const lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  const ctx = { enc: true, room: lim - 20, strs: [] }, { sz: bLen, snap } = mvWalk(body, 1, ctx), tot = bLen + 20;
  const out = new Uint8Array(tot), wc = requireWc(); writeMv(out, 16, snap, ctx.strs, { i: 0 });
  if (tot <= wc.ioCap) {
    return wcRun(wc, (w) => {
      wcIo(w, out.subarray(16, 16 + bLen), 16);
      const rc = w.e.adm_web_admp_frame(isReq ? 1 : 0, code, w.ioPtr, bLen, w.ioCap);
      if (rc < 0) throwProtoErr(-rc);
      out.set(wcU8(w, w.ioPtr, tot)); return out;
    }, tot);
  }
  writeU32LE(out, 0, isReq ? 0x514d4441 : 0x524d4441); writeU32LE(out, 4, 1);
  writeU32LE(out, 8, tot); writeU32LE(out, 12, code); writeU32LE(out, tot - 4, crc32cUpdate(0, out, 0, tot - 4, true));
  return out;
}
export const admqEncode = (op, b) => encodeMsg(true, op, b), admrEncode = (st, b) => encodeMsg(false, st, b);
const chkMsgLen = (n, lim) => { if (n > lim) throwProtoErr(1); if (n < ADMP_MIN_BYTES) throwProtoErr(2); };
function decodeMsg(raw, isReq, budget = ADMP_MAX_HEAP_BYTES) {
  if (!(raw instanceof Uint8Array)) throwProtoErr(2);
  const lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES; chkMsgLen(raw.byteLength, lim);
  const snap = toOwnedBytes(raw), n = snap.byteLength; chkMsgLen(n, lim);
  const effB = !Number.isSafeInteger(budget) || budget < 0 ? -1 : Math.min(budget, ADMP_MAX_HEAP_BYTES);
  const wc = requireWc(), rc = wcRun(wc, (w) => {
    if (n <= w.ioCap) return (wcIo(w, snap), w.e.adm_web_admp_validate(isReq ? 1 : 0, w.ioPtr, n, effB));
    const ptr = Number(w.e.alien_wasm_alloc(n)) >>> 0;
    if (!ptr || !isValidSpan(w.e, ptr, n)) throw dbErr('capacity-exceeded', 'admp alloc');
    try { wcU8(w, ptr, n).set(snap); return w.e.adm_web_admp_validate(isReq ? 1 : 0, ptr, n, effB); }
    finally { zeroSpan(w.e, ptr, n, n); safeFree(w.e, ptr, n); }
  }, n <= wc.ioCap ? n : 0);
  if (rc < 0) throwProtoErr(-rc);
  return { code: readU32LE(snap, 12), body: decodeTrustedMv(snap, 16).val };
}
export const admqDecode = (r, b = ADMP_MAX_HEAP_BYTES) => decodeMsg(r, true, b);
export const admrDecode = (r, b = ADMP_MAX_HEAP_BYTES) => decodeMsg(r, false, b);
const wcStr = (s, maxLen, fn, fb) => {
  requireWc(); if (typeof s !== 'string' || !s.length || s.length > maxLen) return fb;
  const u = te.encode(s); return u.byteLength > maxLen ? fb : wcBytes(u, fn);
};
export const rpcEnum = (k, s) => wcStr(s, 64, (w, n) => w.e.adm_web_rpc_enum(k, w.ioPtr, n), -1);
export const durModeFromName = (n) => {
  const m = rpcEnum(5, n); if (m < 0) throw dbErr('bad-argument', `durability mode: ${n}`); return m;
};
const mkStrChk = (k, max) => (s) => wcStr(s, max, (w, n) => w.e.adm_web_check_str(k, w.ioPtr, n) === 1, false);
export const isValidDbName = mkStrChk(0, 120), isValidEncodedName = mkStrChk(1, 240);
export const isValidEditionId = mkStrChk(2, 16), isValidEditionDir = mkStrChk(3, 19);
export const isValidBootId = mkStrChk(4, 128), isLogFileName = mkStrChk(5, 32);
export const isSegFileName = mkStrChk(6, 32), isEngineFileName = mkStrChk(7, 32);
export const isPostCreateEngineFile = mkStrChk(8, 32);
export function encodeDbName(name) {
  const out = wcStr(name, 120, (w, l) => {
    const n = w.e.adm_web_encode_name(w.ioPtr, l, w.outPtr, w.outCap);
    return n < 1 ? null : tdFatal.decode(wcU8(w, w.outPtr, n));
  }, null);
  if (out === null) throw dbErr('bad-argument', 'invalid database name');
  return out;
}
export function isProtectedDbFile(fn, act = null) {
  requireWc(); if (typeof fn !== 'string' || !fn.length) return true;
  const fu = te.encode(fn); if (fu.byteLength > 256) return true;
  const auRaw = typeof act === 'string' ? te.encode(act) : new Uint8Array(0);
  const au = auRaw.byteLength <= 256 ? auRaw : new Uint8Array(0);
  return wcCall((w) => {
    wcIo(w, fu); const aPtr = au.byteLength ? wcIo(w, au, fu.byteLength) : 0;
    return w.e.adm_web_is_protected_file(w.ioPtr, fu.byteLength, aPtr, au.byteLength) === 1;
  });
}
export const parseLogSeq = (f) => wcStr(f, 32, (w, n) => {
  const v = w.e.adm_web_parse_log_seq(w.ioPtr, n); return v >= 1n ? v : null;
}, null);
export const segKindFromName = (f) => wcStr(f, 64, (w, n) => w.e.adm_web_seg_kind(0, w.ioPtr, n, 0), 0);
export const segKindFromAdms = (b, fb = 0) => (
  (requireWc(), !(b instanceof Uint8Array) || b.byteLength < 9 || !isI32(fb))
    ? fb : wcBytes(toOwnedBytes(b.subarray(0, 9)), (w) => w.e.adm_web_seg_kind(1, w.ioPtr, 9, fb))
);
export function checkAdmlFrame(fb, expLsn = null) {
  requireWc();
  if (!(fb instanceof Uint8Array) || fb.byteLength < 24 || !isI31(fb.byteLength))
    throw dbErr('protocol-error', 'short');
  const hasE = expLsn !== null ? 1 : 0;
  const expB = !hasE ? 0n : typeof expLsn === 'bigint' ? assertU60(expLsn, 'expLsn')
    : Number.isSafeInteger(expLsn) && expLsn >= 0 ? BigInt(expLsn) : null;
  if (expB === null) throw dbErr('bad-argument', 'expLsn');
  const r = wcBytes(toOwnedBytes(fb.subarray(0, 24)), (w) => {
    const rc = w.e.adm_web_check_adml_frame(w.ioPtr, fb.byteLength, hasE, expB, w.outPtr, w.outCap);
    if (rc !== 0) return rc;
    const o = wcU8(w, w.outPtr, 16);
    return { opcode: readU32LE(o, 0), plen: readU32LE(o, 4), flsn: readU64LE(o, 8) };
  });
  if (typeof r === 'number') throw dbErr('protocol-error', r === -3 ? 'ADML LSN' : 'ADML len');
  return r;
}
const encEdNm = (ed, nm) => {
  if (typeof ed !== 'string' || typeof nm !== 'string') return null;
  const eU = te.encode(ed), nU = te.encode(nm);
  return eU.byteLength <= 16 && nU.byteLength <= 240 ? [eU, nU] : null;
};
function encRec(kind, r) {
  const bad = () => { throw dbErr('bad-argument', 'invalid record'); };
  requireWc(); if (!r || typeof r !== 'object') bad();
  const b0 = kind === 3 ? (r.bootKnown ? 1 : 0) : r.mode, cls = kind === 3 ? 0 : r.cls;
  const hb = kind <= 1 ? r.heapBudget : 0n, bid = kind === 3 ? (r.bootId ?? '') : '', en = encEdNm(r.edId, r.encName);
  if (!en || !isByte(b0) || !isByte(cls) || typeof bid !== 'string' || (kind <= 1 && (!isU60(hb) || hb < 1n))) bad();
  const [edU, nmU] = en, bidU = te.encode(bid); if (bidU.byteLength > 128) bad();
  const len = 20 + edU.byteLength + nmU.byteLength + bidU.byteLength;
  return wcCall((w) => {
    const m = wcU8(w, w.ioPtr, len); m.fill(0, 0, 20); m[0] = b0; m[1] = cls;
    writeU16LE(m, 4, edU.byteLength); writeU16LE(m, 6, nmU.byteLength); writeU64LE(m, 8, hb);
    writeU16LE(m, 16, bidU.byteLength); putSegs(m, 20, [edU, nmU, bidU]);
    const n = w.e.adm_web_rec_encode(kind, w.ioPtr, len, w.outPtr, w.outCap); if (n < 1) bad();
    return wcU8(w, w.outPtr, n).slice();
  });
}
function decRec(kind, raw, expEd, expName) {
  requireWc(); const en = encEdNm(expEd, expName);
  if (!en || !(raw instanceof Uint8Array) || raw.byteLength > 404) return null;
  const b = toOwnedBytes(raw), [edU, nmU] = en; if (b.byteLength > 404) return null;
  const eLen = 4 + edU.byteLength + nmU.byteLength;
  return wcOut((w) => {
    const m = wcU8(w, w.ioPtr, b.byteLength + eLen); m.set(b, 0);
    writeU16LE(m, b.byteLength, edU.byteLength); writeU16LE(m, b.byteLength + 2, nmU.byteLength);
    putSegs(m, b.byteLength + 4, en);
    return w.e.adm_web_rec_decode(kind, w.ioPtr, b.byteLength, w.ioPtr + b.byteLength, eLen, w.outPtr, w.outCap);
  }, WC_OUT_CAP, (o) => {
    const base = { edId: expEd, encName: expName };
    if (kind <= 1) return { mode: o[0], cls: o[1], heapBudget: readU64LE(o, 8), ...base };
    if (kind === 2) return { mode: o[0], cls: o[1], ...base };
    return { bootKnown: o[0] === 1, bootId: tdFatal.decode(o.subarray(16, 16 + readU32LE(o, 4))), ...base };
  });
}
export const admkEncode = (r) => encRec(0, r), admkDecode = (b, e, n) => decRec(0, b, e, n);
export const admtEncode = (r) => encRec(1, r), admtDecode = (b, e, n) => decRec(1, b, e, n);
export const admdEncode = (r) => encRec(2, r), admdDecode = (b, e, n) => decRec(2, b, e, n);
export const admfEncode = (r) => encRec(3, r), admfDecode = (b, e, n) => decRec(3, b, e, n);
const snapAdmn = (r) => (requireWc(), r instanceof Uint8Array && r.byteLength === ADMN_SLOT_BYTES
  ? ((r = toOwnedBytes(r)), r.byteLength === ADMN_SLOT_BYTES ? r : null) : null);
export const parseAdmnSlotHeader = (raw) => {
  const s = snapAdmn(raw);
  return !s ? null : wcOut(
    (w) => (wcIo(w, s), w.e.adm_web_admn_slot_header(w.ioPtr, ADMN_SLOT_BYTES, w.outPtr, w.outCap)),
    24, (o) => ({ generation: readU64LE(o, 0), mode: o[8], cls: o[9], heapBudget: readI64SignedLE(o, 16) }),
  );
};
export const isAdmnStructurallyValid = (s) => parseAdmnSlotHeader(s) !== null;
export const isSealedManifestSlotBytes = (raw) => {
  const s = snapAdmn(raw);
  return s !== null && wcBytes(s, (w) => w.e.adm_web_admn_is_sealed(w.ioPtr, ADMN_SLOT_BYTES) === 1);
};
export function findManifestSegMeta(raw, segName) {
  const s = snapAdmn(raw); if (!s || typeof segName !== 'string' || !segName.length || segName.length > 32) return null;
  const enc = te.encode(segName); if (!enc.byteLength || enc.byteLength > 32) return null;
  return wcOut((w) => {
    wcIo(w, s); const nPtr = wcIo(w, enc, ADMN_SLOT_BYTES);
    return w.e.adm_web_admn_find_seg_meta(w.ioPtr, ADMN_SLOT_BYTES, nPtr, enc.byteLength, w.outPtr, w.outCap);
  }, 12, (o) => ({ length: Number(readU64LE(o, 0)), crc32c: readU32LE(o, 8) }));
}
export function verifySegReader(readAt, expLen, expCrc, expKind, expFmt, adrsOnly = false, wipe = false) {
  requireWc(); if (!isI31(expLen) || !isU32(expCrc) || !isByte(expKind) || !isI32(expFmt)) return false;
  return wcCall((w) => {
    const st = w.ioPtr + 196608;
    let rc = w.e.adm_web_seg_verify_init(st, expLen, expCrc >>> 0, expKind, expFmt, adrsOnly ? 1 : 0, w.outPtr);
    while (rc === 1 || rc === 2) {
      const o = wcU8(w, w.outPtr, 8), off = readU32LE(o, 0), need = readU32LE(o, 4);
      if (need > 65536) return false;
      const got = readAt(off, wcU8(w, w.ioPtr, need));
      if (rc === 2) return got === 0; if (got !== need) return false;
      rc = w.e.adm_web_seg_verify_step(st, w.ioPtr, got, w.outPtr);
    }
    return rc === 0;
  }, wipe ? 204800 : 0, wipe ? 16 : 0);
}
export const verifyAdrsFullStructSh = (sh, payLen) => (
  verifySegReader((off, dst) => sh.read(dst, { at: off }), payLen, 0, 2, 1, true, false)
);
export function verifySealedInnerV1(rawPt, expLen, expCrc, expKind = 2) {
  requireWc();
  if (!(rawPt instanceof Uint8Array) || !Number.isSafeInteger(expLen) || rawPt.byteLength !== expLen
      || rawPt.byteLength < ADMS_MIN_BYTES || rawPt.byteLength > ADMS_MAX_FILE_BYTES
      || !isByte(expKind) || !isU32(expCrc)) return false;
  const pt = toOwnedBytes(rawPt);
  try {
    return pt.byteLength === expLen && verifySegReader((o, d) => {
      if (o < 0 || o >= pt.byteLength) return 0;
      const n = Math.min(d.byteLength, pt.byteLength - o); d.set(pt.subarray(o, o + n)); return n;
    }, expLen, expCrc >>> 0, expKind, 1, false, true);
  } finally { pt.fill(0); }
}
export function inspectEditionWasm(expEd, expName, aCls, sCls, m) {
  const { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv = null, filesLv } = m;
  const en = encEdNm(expEd, expName); if (!en) throw dbErr('bad-argument', 'edition/name len');
  const [edU, nmU] = en;
  const rvB = (r, mx, ex = 0) => {
    const b = r?.kind === 'ok' ? r.bytes : null;
    return b instanceof Uint8Array && (ex ? b.byteLength === ex : b.byteLength <= mx) ? b : null;
  };
  const dB = rvB(destRv, 404), cB = rvB(creRv, 404), tB = rvB(stbRv, 404);
  const s0B = rvB(slot0Rv, 0, ADMN_SLOT_BYTES), s1B = rvB(slot1Rv, 0, ADMN_SLOT_BYTES), l1H = rvB(log1HeadRv, 404);
  const l1Ok = l1H && l1H.byteLength >= 6 ? l1H : null;
  const extra = filesLv?.kind === 'ok' && filesLv.files.some((f) => isPostCreateEngineFile(f));
  let fl = (log1Stat?.kind === 'size' ? 256 : 0) | (extra ? 512 : 0);
  [destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv, log1HeadRv].forEach((r, i) => {
    if (r?.kind === 'unreadable') fl |= 1 << i;
  });
  const segs = [edU, nmU, dB, cB, tB, s0B, s1B], tot = segs.reduce((a, s) => a + (s ? s.byteLength : 0), 32);
  if (tot > 196608) throw dbErr('limit-exceeded', 'inspectEdition cap');
  const res = wcOut((w) => {
    const p = wcU8(w, w.ioPtr, tot); p.fill(0, 0, 32); writeU32LE(p, 0, fl >>> 0);
    p[4] = aCls & 0xff; p[5] = sCls & 0xff; p[6] = edU.byteLength; p[7] = nmU.byteLength;
    writeU64LE(p, 8, log1Stat?.kind === 'size' ? BigInt(log1Stat.size) : 0n);
    writeU16LE(p, 16, dB?.byteLength ?? 0); writeU16LE(p, 18, cB?.byteLength ?? 0);
    writeU16LE(p, 20, tB?.byteLength ?? 0); p[22] = s0B ? 1 : 0; p[23] = s1B ? 1 : 0;
    if (l1Ok) { p.set(l1Ok.subarray(0, 6), 24); p[30] = 1; }
    putSegs(p, 32, segs); return w.e.adm_web_opfs_inspect_ed(w.ioPtr, tot, w.ioPtr + 196608, w.outPtr, w.outCap);
  }, 32, (o) => {
    const base = { edId: expEd, encName: expName }, rk = o[1];
    return {
      stateId: o[0], stbValid: o[4] === 1,
      rec: rk === 1 ? { mode: o[2], cls: o[3], heapBudget: readU64LE(o, 16), ...base } : null,
      destroyRec: rk === 2 ? { mode: o[2], cls: o[3], ...base } : null,
      gate: o[5] === 1 ? { ok: true, mode: o[6], cls: o[7], alreadyDestroying: o[8] === 1 }
        : { ok: false, error: 'persist-failed' },
    };
  });
  if (!res) throw dbErr('persist-failed', 'inspect edition');
  return { ...res, state: edStateName(res.stateId) };
}
export const planEditions = (isOpen, stateIds) => wcCall((w) => {
  const n = stateIds.length; if (n > w.ioCap) throw dbErr('limit-exceeded', 'editions cap');
  const m = wcU8(w, w.ioPtr, n); for (let i = 0; i < n; i++) m[i] = stateIds[i] & 0xff;
  return w.e.adm_web_plan_editions(isOpen ? 1 : 0, w.ioPtr, n);
});
export const planOpenPolicy = (fl, dm, dc, ac, sm = 0, sc = 0, rh = 0n, sh = 0n) => {
  if (!allI32(fl, dm, dc, ac, sm, sc) || typeof rh !== 'bigint' || typeof sh !== 'bigint')
    throw dbErr('bad-argument', 'planOpenPolicy');
  return wcCall((w) => w.e.adm_web_plan_open_policy(fl, dm, dc, ac, sm, sc, rh, sh));
};
export const planSealLogWindow = (hasN, curE, nxtF, durF) => {
  const r = wcOut(
    (w) => w.e.adm_web_plan_seal_log_window(hasN ? 1 : 0, curE, nxtF, durF, w.outPtr, w.outCap),
    20, (o) => ({ reqLsn: readU64LE(o, 0), endLsn: readI64SignedLE(o, 8), endRec: readU32LE(o, 16) === 1 }),
  );
  if (!r) throw dbErr('database-corrupt', 'seal window'); return r;
};
export const checkCkptChunk = (off, chL, tot, exp, maxB, done) => (
  !allI32(off, chL, tot, exp, maxB)
    ? -1 : wcCall((w) => w.e.adm_web_check_ckpt_chunk(off, chL, tot, exp, maxB, done ? 1 : 0))
);
export function checkAdmission(u, mx, rsv, bud, nd, s2 = false) {
  requireWc(); const s2i = s2 ? 1 : 0;
  if (!s2i && (typeof mx !== 'number' || Number.isNaN(mx) || !Number.isSafeInteger(u) || u < 0 || u >= mx)) return -1;
  if (!Number.isSafeInteger(rsv) || !Number.isSafeInteger(nd) || rsv < 0 || nd < 0) return -2;
  if (typeof bud !== 'number' || Number.isNaN(bud) || bud < 0) return -2;
  const effU = u > 0x7fffffff ? 0x7fffffff : u, effMx = mx === Infinity || mx > 0x7fffffff ? 0x7fffffff : (mx | 0);
  const u60 = (x) => (x === Infinity || x >= 0x1000000000000000 ? U60_MAX : BigInt(Math.trunc(x)));
  return wcCall((w) => w.e.adm_web_admission_check(effU, effMx, u60(rsv), u60(bud), u60(nd), s2i));
}
export function clampFreeSpace(q, u, w = 0n) {
  requireWc();
  if (typeof q !== 'bigint' || typeof u !== 'bigint' || typeof w !== 'bigint' || q < 0n || u < 0n || w < 0n)
    return 0n;
  const wC = w > U60_MAX ? U60_MAX : w;
  if (q <= U60_MAX && u <= U60_MAX) return wcCall((x) => x.e.adm_web_clamp_free_space(q, u, wC));
  const d = q - u;
  return wcCall((x) => x.e.adm_web_clamp_free_space(d <= 0n ? 0n : d > U60_MAX ? U60_MAX : d, 0n, wC));
}
export function checkSyncPolicy(dbS, reqS, role, inD, outD) {
  const tri = reqS === false ? 1 : reqS === true ? 2 : 0;
  const rn = typeof role === 'bigint' ? (role === 0n ? 0 : role === 1n ? 1 : -1) : (isI32(role) ? role : -1);
  if (rn !== 0 && rn !== 1) return { ok: false, rc: -1 };
  const dirArg = (d) => (d == null ? -2 : (isI32(d) && d !== -2 ? d : -9));
  return wcCall((w) => {
    const rc = w.e.adm_web_check_sync_policy(dbS ? 1 : 0, tri, rn, dirArg(inD), dirArg(outD), w.outPtr, w.outCap);
    if (rc !== 0) return { ok: false, rc };
    const o = wcU8(w, w.outPtr, 2); return { ok: true, inDir: o[0], outDir: o[1] };
  });
}
export function buildRpcDispatch(host, extra = null) {
  const m = Object.assign(Object.create(null), {
    checkCapabilities: () => host.checkCapabilities(), initCodec: (a) => host.initCodec(a),
    create: (a) => host.create(a), open: (a) => host.open(a),
    setPersisted: (a) => { host.setPersisted(Boolean(a?.persisted)); return { persisted: host.persisted }; },
    syncPass: (a) => host.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
  });
  for (const k of 'newId flush stats poll close'.split(' ')) m[k] = (a) => host[k](a.dbId);
  for (const s of (
    'query:spec search:req vectorSearch:req maintain:args setSegFormat:segFormat '
    + 'syncCreateGroup:groupId syncJoin:groupId syncStep:req syncAbort:peerId unsubscribe:subId'
  ).split(' ')) { const [k, f] = s.split(':'); m[k] = (a) => host[k](a.dbId, a[f]); }
  for (const s of (
    'write:ops:options get:tableId:pk syncSeal:direction:rawAdmc syncOpen:expectedDir:sealedEnv'
  ).split(' ')) {
    const [k, f1, f2] = s.split(':'); m[k] = (a) => host[k](a.dbId, a[f1], a[f2]);
  }
  if (extra) for (const k of Object.keys(extra)) m[k] = extra[k];
  return m;
}

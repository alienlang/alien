/**
 * Pure-Alien Wasm32 host-codec and state-machine bridge for AlienDB Mobile Web SDK.
 * Requires the matching ABI 11 `web_codec.wasm` (0 imports) for CRC32C, ADMP framing/validation,
 * streaming ADMS/ADMB/ADRS verification, unified `adm_web_ctl` codec/OPFS/policy planners, and
 * MvRec (tag 8/9) result shaping into plain JS objects.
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
const raise = (e) => { throw e; };
export const need = (v, c, m) => v ?? raise(dbErr(c, m));
// Read-only accessors for the corresponding _name fields.
const defProp = Object.defineProperty;
export const roProps = (cls, names, configurable = false) => {
  for (const k of names.split(' '))
    defProp(cls.prototype, k, { configurable, get() { return this[`_${k}`]; } });
};
export const te = new TextEncoder(), tdFatal = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
// Cached intrinsic getters: shadowed or patched accessors never change or reject the bytes read.
const descs = Object.getOwnPropertyDescriptors, ta = descs(Object.getPrototypeOf(Uint8Array.prototype));
const spans = [ta, descs(DataView.prototype)].map((d) => [d.buffer.get, d.byteOffset.get, d.byteLength.get]);
const bufs = [ArrayBuffer, globalThis.SharedArrayBuffer].map((T) => T && descs(T.prototype).byteLength.get);
const tagOf = ta[Symbol.toStringTag].get, [bufOf, offOf, lenOf] = spans[0];
// Not subarray(): it and its species are overridable. Clamped to b's intrinsic view, not its backing buffer.
const U8 = Uint8Array, sub8 = (b, s, n) => {
  const l = lenOf.call(b), a = Math.max(0, Math.min(s, l));
  return new U8(bufOf.call(b), offOf.call(b) + a, Math.max(0, Math.min(n, l - a)));
};
const dataView = (b) => b === _serPool ? poolView : new DataView(bufOf.call(b), offOf.call(b), lenOf.call(b));
// Uncopied byte view; rejects non-binary, detached or shrunk input.
function boundView(x, st = {}) {
  try {
    if (!ArrayBuffer.isView(x)) { try { bufs[0].call(x); } catch { bufs[1].call(x); } return new Uint8Array(x); }
    const typed = tagOf.call(x); // A shrunk typed array reports 0; only copyWithin() still throws once JIT-compiled.
    if (typed) ta.copyWithin.value.call(x, 0, 0, 0);
    const g = spans[typed ? 0 : 1];
    return new Uint8Array(g[0].call(x), g[1].call(x), g[2].call(x));
  } catch {}
  throw st.e = dbErr('bad-argument', ArrayBuffer.isView(x) ? 'buffer bounds' : 'expected binary buffer');
}
export const toOwnedBytes = (raw) => boundView(raw).slice();
defProp(toOwnedBytes, 'view', { value: (x) => boundView(x) });
const SEAL_KEYS = ['dbId', 'dekAtRest', 'dekSync'];
export const wipeSealCfg = (s) => {
  if (!s || typeof s !== 'object') return;
  SEAL_KEYS.forEach((k) => { if (s[k] instanceof Uint8Array) s[k].fill(0); });
};
export function snapSealCfg(v) {
  if (!v || typeof v !== 'object') return v;
  const out = Object.assign(Object.create(null), { groupId: v.groupId, minGeneration: v.minGeneration });
  try {
    for (const k of SEAL_KEYS) {
      const val = v[k]; out[k] = val instanceof Uint8Array ? toOwnedBytes(val) : val;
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
  // On invalid span B or overlap, discard faulty core without wiping or freeing aliased spans.
  assertDisjointPair(e, pA, capA, pB, capB, 'allocPair');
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
const WC_IO_CAP = 524288, WC_CTL_IN_CAP = 327680, WC_SC_CAP = WC_IO_CAP - WC_CTL_IN_CAP, WC_OUT_CAP = 8192;
export const defaultRng = (n) => globalThis.crypto.getRandomValues(new Uint8Array(n));
export const errStr = (e) => (e instanceof Error ? e.message : String(e));
export const hasSyncAccessHandle = (env) => env?.FileSystemSyncAccessHandle !== undefined
  || typeof env?.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function';
export function takeHead(q, ak = 'a', hk = 'h') {
  const a = q[ak], v = a[q[hk]++]; a[q[hk] - 1] = undefined;
  if (q[hk] === a.length) { a.length = 0; q[hk] = 0; }
  else if (q[hk] >= 64 && q[hk] * 2 >= a.length) { q[ak] = a.slice(q[hk]); q[hk] = 0; }
  return v;
}
const WC_FNS = (
  'alien_lib_init alien_wasm_alloc alien_wasm_free adm_web_crc32c_update adm_web_admp_validate '
  + 'adm_web_admp_frame adm_web_seg_verify_init adm_web_seg_verify_step adm_web_ctl_i adm_web_clamp_free adm_web_ctl'
).split(' ');
let _wc; // undefined allows one Node auto-load; null means disabled or unavailable.
const wcU8 = (w, p, n) => {
  const b = w.e.memory.buffer; if (p < 0 || n < 0 || p + n > b.byteLength) throw dbErr('protocol-error', 'span OOB');
  return new Uint8Array(b, p, n);
};
const teardownWc = (c) => {
  if (!c) return;
  zeroSpan(c.e, c.ioPtr, c.ioCap); zeroSpan(c.e, c.outPtr, c.outCap);
  safeFree(c.e, c.outPtr, c.outCap); safeFree(c.e, c.ioPtr, c.ioCap);
};
function instantiateWebCodecMod(src) {
  const { mod, e } = instantiateZeroImportMod(src, 'web_codec.wasm', WC_FNS);
  const [ioPtr, outPtr] = allocDisjointPair(e, WC_IO_CAP, WC_OUT_CAP, 'scratch alloc', 'out alloc');
  const w = { mod, e, ioPtr, ioCap: WC_IO_CAP, outPtr, outCap: WC_OUT_CAP };
  // Op 0 ABI probe ([] -> MvU32 11): old or trapping codecs fail closed here.
  let r = -1;
  try {
    wcU8(w, ioPtr, 5).set([7, 0, 0, 0, 0]);
    r = e.adm_web_ctl(0, ioPtr, 5, ioPtr + WC_CTL_IN_CAP, outPtr, WC_OUT_CAP);
    const o = wcU8(w, outPtr, 5);
    if (r === 5 && o[0] === 9 && readU32LE(o, 1) === 11) return w;
  } catch {}
  teardownWc(w);
  throw dbErr('unsupported-platform', `web_codec.wasm: incompatible ctl ABI (${r})`);
}
export function initWebCodec(src) {
  if (!src && src !== null) return false;
  const next = src === null ? null : instantiateWebCodecMod(src), prev = _wc;
  _wc = next;
  teardownWc(prev);
  return next !== null;
}
function getWc() {
  if (_wc !== undefined) return _wc;
  _wc = null;
  try {
    const p = globalThis.process, fs = p?.getBuiltinModule?.('node:fs'), base = import.meta.url;
    if (!fs) return null;
    const paths = [p.env?.DBM_WEB_CODEC_WASM, new URL('dist/web_codec.wasm', base), new URL('web_codec.wasm', base)];
    const file = paths.find((f) => f && fs.existsSync(f));
    if (file) initWebCodec(fs.readFileSync(file));
  } catch {}
  return _wc;
}
const requireWc = () => need(getWc(), 'unsupported-platform',
  'web_codec.wasm is not initialized; call initWebCodec(...)');
export const hasWebCodec = () => _wc != null;
export const webCodecMemoryBytes = () => _wc?.e.memory.buffer.byteLength ?? 0;
function wcCall(fn, wIo = 0, wOut = 0, wc = requireWc()) {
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
function allocDyn(w, cap, spans, tag) {
  const ptr = Number(w.e.alien_wasm_alloc(cap)) >>> 0;
  if (!ptr) throw dbErr('capacity-exceeded', 'wasm alloc');
  try { spans.forEach((s) => assertDisjointPair(w.e, ptr, cap, s[0], s[1], tag)); }
  catch (err) {
    spans.forEach((s) => { if (s[2]) s[2].aliased = true; });
    _wc = null;
    throw err;
  }
  return ptr;
}
function wcWithBuf(w, n, fn, maxStatic = w.ioCap) {
  if (n <= maxStatic) { try { return fn(w.ioPtr, maxStatic, null); } finally { zeroSpan(w.e, w.ioPtr, w.ioCap, n); } }
  const ptr = allocDyn(w, n, [[w.ioPtr, w.ioCap], [w.outPtr, w.outCap]], 'wcBuf'), inSt = { aliased: false };
  try { return fn(ptr, n, inSt); }
  finally { if (!inSt.aliased) { zeroSpan(w.e, ptr, n, n); safeFree(w.e, ptr, n); } }
}
function wcCtlExec(w, op, inP, inCap, inSt, bLen, needOut, dst) {
  const dynOut = needOut > w.outCap, outCap = dynOut ? needOut : w.outCap, scP = w.ioPtr + WC_CTL_IN_CAP;
  const outP = !dynOut ? w.outPtr : allocDyn(w, outCap, [[w.ioPtr, w.ioCap], [w.outPtr, w.outCap]]
    .concat(inP === w.ioPtr ? [] : [[inP, inCap, inSt]]), 'ctlOut');
  const copies = [];
  let r = -1, ok = false;
  try {
    const checkPlan = op === 20 && bLen >= 5 && readU32LE(wcU8(w, inP, 5), 1) === 9;
    r = w.e.adm_web_ctl(op, inP, bLen, scP, outP, outCap);
    const cap = op >= 40 && op <= 50 ? [545, 13, 101, 73, null, 57, 77, 29, null, 77, 77][op - 40] ?? outCap : outCap;
    if (!Number.isInteger(r) || r > cap) throw dbErr('protocol-error', 'ctl output overflow');
    if (r <= 0) return r < 0 ? undefined : null;
    const raw = wcU8(w, outP, r);
    if (checkPlan && w.e.adm_web_ctl(51, outP, r, scP, inP, bLen) !== 0)
      throw dbErr('protocol-error', 'bad lifecycle plan');
    if (dst) {
      const n = r - 5, at = op === 40 ? 24 : op === 42 ? 28 : op === 43 ? 0 : -1; // Count offset.
      if (raw[0] !== 6 || readU32LE(raw, 1) !== n
          || (at < 0 ? r !== cap : readU32LE(raw, at + 5) * (op === 40 ? 32 : 1) !== n - at - 4))
        throw dbErr('protocol-error', 'seal prefix');
      ok = true; // Dst errors keep the codec.
      const body = raw.slice(5); // Owned first: dst() may reenter the codec.
      try {
        const to = dst(); // set() checks the intrinsic length.
        try { if (to instanceof Uint8Array) return Uint8Array.prototype.set.call(to, body), n; } catch {}
        throw dbErr('capacity-exceeded', 'seal dst');
      } finally { body.fill(0); }
    }
    const { val, next } = decodeTrustedMv(raw, 0, r, 0, copies);
    if (next !== r) throw dbErr('protocol-error', 'mv trailing bytes');
    ok = true;
    return val;
  } catch (err) {
    copies.forEach((b) => b.fill(0));
    if (!ok) _wc = null;
    throw err;
  } finally {
    // Ctl ABI v11 wipes each op's scratch (op 20 stays in this fixed 192 KiB span); JS wipes all on failure.
    if (!ok) zeroSpan(w.e, scP, WC_SC_CAP);
    zeroSpan(w.e, outP, outCap, ok ? r : outCap);
    if (dynOut) safeFree(w.e, outP, outCap);
  }
}
export function wcCtl(op, args, lim = ADMQ_MAX_BYTES - 20, dst = null) {
  const max = ADMQ_MAX_BYTES - 20, end = Number.isFinite(lim) && lim > 0 ? Math.min(lim, max) : max;
  return withWire(args, end, false, (w, p, n, cap, st) => {
    // Op 20 writes <= 61 B per >= 95 B edition, op 30 adds <= 27 B per >= 31 B column.
    const size = [17, 20, 30, 32].includes(op) ? Math.min(ADMQ_MAX_BYTES, n * (op === 30 ? 2 : 1) + 2048) : 0;
    return wcCtlExec(w, op, p, cap, st, n, size, dst);
  });
}
// wcCtl over caller SDK values: serializer input rejects yield null (callers raise their own code); Wasm checks types.
// Inputs cap at 64 KiB (schema 30 / query 32) or 4 KiB, so oversized values fail in O(1) and never grow Wasm memory.
export function wcCtlIn(op, args, dst = null) {
  try { return wcCtl(op, args, op === 30 || op === 32 ? 65536 : 4096, dst); } catch (e) {
    if (e?.code === 'bad-argument' || (e?.code === 'protocol-error' && e.status)) return null;
    throw e;
  }
}
const wcErrStr = (k, c) => wcCtl(1, [k, c]) ?? 'protocol-error';
const protoErr = (c) => {
  const k = c >= 1 && c <= 16 ? c : 16;
  return dbErr('protocol-error', getWc() ? wcErrStr(1, k) : `admp: (${k})`, k);
};
const throwProtoErr = (c) => raise(protoErr(c));
const isIntIn = (v, lo, hi) => Number.isSafeInteger(v) && v >= lo && v <= hi;
// Caller-list map, one length read: cap (code 12 / bad-argument msg), budget b.r -= 5 + u * n (code 1); null f defers.
export function mapCap(xs, f, cap = ADMP_MAX_LIST_ITEMS, msg = '', b = null, u = 0) {
  const n = Array.isArray(xs) ? xs.length : -1, out = isIntIn(n, 0, cap) ? new Array(n) : null;
  if (!out && !msg && typeof n === 'number' && n > cap) throwProtoErr(12);
  if (!out) throw dbErr('bad-argument', msg || 'admp: list', msg ? 0 : 16);
  if (b && (b.r -= 5 + u * n) < 0) throwProtoErr(1);
  const run = (g) => { for (let i = 0; i < n; i++) if (i in xs) out[i] = g(xs[i]); return out; };
  return f ? run(f) : run;
}
const isByte = (v) => isIntIn(v, 0, 255), isI31 = (v) => isIntIn(v, 0, 0x7fffffff);
const isI32 = (v) => isIntIn(v, -0x80000000, 0x7fffffff), isU32 = (v) => isIntIn(v, 0, 0xffffffff);
export const isI61 = (v) => typeof v === 'bigint' && v >= I61_MIN && v <= I61_MAX;
export const isU60 = (v) => typeof v === 'bigint' && v >= 0n && v <= U60_MAX;
const chkBig = (v, lo, hi, l, d) => {
  if (typeof v !== 'bigint') throw dbErr('bad-argument', `${l}: expected bigint`);
  if (v < lo || v > hi) throw dbErr('bad-argument', `${l}: outside ${d}`); return v;
};
export const assertI61 = (v, l = 'i64') => chkBig(v, I61_MIN, I61_MAX, l, 'signed 61-bit range');
export const assertU60 = (v, l = 'u60') => chkBig(v, 0n, U60_MAX, l, 'unsigned 60-bit range');
export const readU16LE = (b, o) => (b[o] | (b[o + 1] << 8)) >>> 0;
export const writeU16LE = (b, o, v) => { b[o] = v & 0xff; b[o + 1] = (v >>> 8) & 0xff; };
export const readU32LE = (b, o) => (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16) | (b[o + 3] << 24)) >>> 0;
export const writeU32LE = (b, o, v) => {
  b[o] = v & 255; b[o + 1] = (v >>> 8) & 255; b[o + 2] = (v >>> 16) & 255; b[o + 3] = (v >>> 24) & 255;
};
export const writeU64LE = (b, o, v) => {
  const u = BigInt.asUintN(64, BigInt(v));
  writeU32LE(b, o, Number(u & 0xffffffffn) >>> 0); writeU32LE(b, o + 4, Number((u >> 32n) & 0xffffffffn) >>> 0);
};
export const readU64LE = (b, o) => BigInt(readU32LE(b, o)) | (BigInt(readU32LE(b, o + 4)) << 32n);
export function crc32cUpdate(seed, bytes, offset = 0, length = lenOf.call(bytes) - offset, wipe = false) {
  const start = Math.max(0, offset | 0), end = Math.min(lenOf.call(bytes), start + Math.max(0, length | 0));
  const wc = end <= start || requireWc(); // Before seed.valueOf().
  let cur = seed >>> 0;
  for (let pos = start; pos < end; pos += 65536) {
    const ch = Math.min(65536, end - pos);
    cur = wcCall((w) => {
      wcU8(w, w.ioPtr, ch).set(sub8(bytes, pos, ch));
      return w.e.adm_web_crc32c_update(cur, w.ioPtr, ch) >>> 0;
    }, wipe ? ch : 0, 0, wc);
  }
  return cur;
}
export const crc32c = (b, o = 0, l = lenOf.call(b) - o) => crc32cUpdate(0, b, o, l);
const mkErrName = (k, fb) => (v) => (isI32(v) ? wcErrStr(k, v) : fb);
export const errorCodeFromStatus = mkErrName(0, 'protocol-error'), edStateName = mkErrName(6, 'corrupt');
export const durModeToName = mkErrName(4, 'unknown'), durClassToName = mkErrName(5, 'unknown');
export const planErrName = mkErrName(7, 'persist-failed');
const mapWasmErr = (k, def) => (rc, ctx) => {
  const n = Number(rc), p = wcErrStr(k, isI32(n) ? n : def).split('|');
  return dbErr(p[0], `${ctx}: ${p[1]} (${rc})`, n);
};
export const mapAbiError = mapWasmErr(2, -99), mapSealError = mapWasmErr(3, -999);
const wcCtlI = (k, a, b = 0) => wcCall((w) => w.e.adm_web_ctl_i(k, a, b));
export const admqWasmBudget = (rl, b = ADMP_WASM_TOTAL_CAP) => (!Number.isSafeInteger(rl) || rl < 0
  || !Number.isSafeInteger(b) || b < 0 ? 0
  : wcCtlI(0, Math.min(rl, ADMP_WASM_TOTAL_CAP + 1), Math.min(b, ADMP_WASM_TOTAL_CAP)));
export const admqOpValid = (op) => isI31(op) && wcCtlI(1, op) === 1;
export const admrStatusValid = (s) => isI31(s) && wcCtlI(2, s) === 1;
export const isDurabilityValid = (m, c) => isByte(m) && isByte(c) && wcCtlI(3, m, c) === 1;
export const isWellFormedStr = (s, max = 128) => typeof s === 'string' && utf8LenWithin(s, max) >= 0;
// UTF-8 length of s, or -1 once it passes maxB bytes and -2 at the first lone surrogate.
function utf8LenWithin(s, maxB) {
  if (maxB < 0 || s.length > maxB) return -1;
  let n = 0;
  for (let i = 0; i < s.length; i++) {
    const c = s.charCodeAt(i);
    if (c >= 0xd800 && c <= 0xdfff) {
      if (s.codePointAt(i) <= 0xffff) return -2;
      i++;
      n += 4;
    } else n += c < 0x80 ? 1 : c < 0x800 ? 2 : 3;
    if (n > maxB) return -1;
  }
  return n;
}
const _serPool = new Uint8Array(65536), poolView = new DataView(_serPool.buffer);
const walkState = (end, buf = null) => ({ buf, view: buf && dataView(buf), pos: 0, end, e: null });
let _serBusy = false;
function serFree(s) {
  s.buf.fill(0, 0, s.pos);
  if (s.buf === _serPool) _serBusy = false;
}
const serFail = (s, c, msg) => raise(s.e = msg ? dbErr('bad-argument', msg, c) : protoErr(c));
function serGrow(s, need) {
  const next = new Uint8Array(Math.min(s.end, Math.max(s.buf.length * 2, need)));
  next.set(sub8(s.buf, 0, s.pos));
  serFree(s);
  s.buf = next;
  s.view = dataView(next);
}
// Emit a tag at the start of a checked span, growing the wire buffer only when needed.
function writeTag(s, tag, size, len) {
  if (s.pos + size > s.buf.length) serGrow(s, s.pos + size);
  s.buf[s.pos] = tag;
  if (tag >= 5) s.view.setUint32(s.pos + 1, len, true);
}
// Wire reserves a byte per pending sibling. Snapshots check locally so a child's own error takes precedence.
function mvWalk(s, x, d, rsv) {
  const room = s.end - s.pos - rsv, snap = s.buf === null;
  if (room < 1) serFail(s, 1);
  if (x === null || typeof x === 'boolean') {
    if (!snap) writeTag(s, x === null ? 0 : x ? 2 : 1, 1);
    s.pos++;
    return x;
  }
  const big = typeof x === 'bigint';
  if (typeof x === 'number' || big) {
    if (big ? !isI61(x) : !Number.isFinite(x)) serFail(s, big ? 0 : 10, big && 'admp: outside signed 61-bit range');
    if (room < 9) serFail(s, 1);
    if (!snap) {
      writeTag(s, big ? 3 : 4, 9);
      if (big) s.view.setBigInt64(s.pos + 1, x, true);
      else s.view.setFloat64(s.pos + 1, x, true);
    }
    s.pos += 9;
    return x;
  }
  return mvSpan(s, x, d, rsv, snap, room);
}
function mvSpan(s, x, d, rsv, snap, room) {
  const str = typeof x === 'string';
  if (str || x instanceof Uint8Array) {
    const bytes = str ? null : boundView(x, s), n = str ? utf8LenWithin(x, room - 5) : lenOf.call(bytes);
    if (str ? n < 0 : n > room - 5) serFail(s, str && n === -2 ? 11 : 1);
    const p = s.pos + 5;
    if (!snap) writeTag(s, str ? 5 : 6, 5 + n, n);
    s.pos = p + n;
    if (snap) return str ? x : new Uint8Array(bytes);
    if (str) te.encodeInto(x, sub8(s.buf, p, n));
    else s.buf.set(bytes, p);
    return;
  }
  if (!Array.isArray(x)) serFail(s, 16, `admp: ${typeof x}`);
  const len = x.length;
  if (len > ADMP_MAX_LIST_ITEMS) serFail(s, 12);
  if (len > 0 && d >= ADMP_MAX_DEPTH) serFail(s, 13);
  if (5 + len > room) serFail(s, 1);
  if (!isIntIn(len, 0, ADMP_MAX_LIST_ITEMS)) throw dbErr('bad-argument', 'admp: list', 16);
  const out = snap ? new Array(len) : null;
  if (!snap) writeTag(s, 7, 5, len);
  s.pos += 5;
  for (let i = 0; i < len; i++) {
    if (s.end - s.pos < rsv + len - i) serFail(s, 1);
    if (!Object.hasOwn(x, i)) serFail(s, 16, 'admp: sparse array');
    if (snap) out[i] = mvWalk(s, x[i], d + 1, 0);
    else mvWalk(s, x[i], d + 1, rsv + len - i - 1);
  }
  return out && Object.freeze(out);
}
// Finish reading caller values before borrowing Wasm scratch. Only frames need header and CRC space.
function withWire(v, end, framed, fn) {
  const s = walkState(end, _serBusy ? new Uint8Array(256) : _serPool);
  _serBusy = true;
  try {
    mvWalk(s, v, 1, 0);
    return wcCall((w) => wcWithBuf(w, s.pos + (framed ? 20 : 0), (p, cap, st) => {
      wcU8(w, framed ? p + 16 : p, s.pos).set(sub8(s.buf, 0, s.pos));
      return fn(w, p, s.pos, cap, st);
    }, framed ? w.ioCap : WC_CTL_IN_CAP));
  } finally { serFree(s); }
}
// Short pure-ASCII spans decode without TextDecoder (ASCII is always valid UTF-8); others use the fatal decoder.
function decodeStr(raw, s, n) {
  let j = s;
  if (n <= 32) while (j < s + n && raw[j] < 128) j++;
  const sub = sub8(raw, s, n);
  return n <= 32 && j === s + n ? String.fromCharCode.apply(null, sub) : tdFatal.decode(sub);
}
function decodeTrustedMv(raw, off, end = raw.byteLength, depth = 0, copies = null, view = dataView(raw)) {
  if (depth > 16 || off < 0 || off >= end) throw dbErr('protocol-error', 'mv OOB');
  const tag = raw[off], p = off + 1;
  if (tag <= 2) return { val: tag === 0 ? null : tag === 2, next: p };
  // Tag 9 (MvU32, web_codec.wasm output only): u32 LE decoded as a JS Number.
  if (tag === 9 && p + 4 <= end) return { val: readU32LE(raw, p), next: p + 4 };
  if (tag === 3 || tag === 4) {
    if (p + 8 > end) throw dbErr('protocol-error', 'mv num OOB');
    return { val: tag === 3 ? view.getBigInt64(p, true) : view.getFloat64(p, true), next: p + 8 };
  }
  if (tag > 8 || p + 4 > end) throw dbErr('protocol-error', 'mv tag/len');
  const n = readU32LE(raw, p), s = p + 4;
  if (tag === 5 || tag === 6) {
    if (n > end - s) throw dbErr('protocol-error', 'mv span OOB');
    if (tag === 5) return { val: decodeStr(raw, s, n), next: s + n };
    const b = raw.slice(s, s + n);
    if (copies) defProp(copies, copies.length, { __proto__: null, value: b });
    return { val: b, next: s + n };
  }
  if (n > end - s) throw dbErr('protocol-error', 'mv list OOB');
  // Tag 8 (MvRec, web_codec.wasm output only): n (MvStr key, value) pairs decoded into a plain object.
  const items = tag === 8 ? {} : new Array(n); let cur = s;
  for (let i = 0; i < n; i++) {
    let key = i;
    if (tag === 8) {
      // Keys are short MvStr key-blob constants (<= 32 bytes); anything else, or `__proto__`, fails closed.
      const kl = cur + 5 <= end && raw[cur] === 5 ? readU32LE(raw, cur + 1) : 33;
      if (kl < 1 || kl > 32 || kl > end - cur - 5) throw dbErr('protocol-error', 'mv rec key');
      key = decodeStr(raw, cur + 5, kl); cur += 5 + kl;
      if (key === '__proto__') throw dbErr('protocol-error', 'mv rec key');
    }
    const el = decodeTrustedMv(raw, cur, end, depth + 1, copies, view);
    // Define codec output past inherited setters; engine lists assign (hot path).
    if (copies || tag === 8)
      defProp(items, key, { __proto__: null, value: el.val, enumerable: true, writable: true, configurable: true });
    else items[key] = el.val;
    cur = el.next;
  }
  return { val: items, next: cur };
}
// With no wire buffer, mvWalk freezes lists, owns byte views and reuses immutable scalars at every depth.
export const snapshotMv = (v, end = ADMQ_MAX_BYTES - 20) => mvWalk(walkState(end), v, 1, 0);
// Only this walk's own raised error keeps its code; any other throw (getter, trap, stale codec error) is bad-arg.
export function snapshotArgs(v) {
  const st = walkState(ADMQ_MAX_BYTES - 20);
  try { return mvWalk(st, v, 1, 0); }
  catch (e) { throw e && e === st.e ? e : dbErr('bad-arg', 'invalid args'); }
}
// Heap budget left after x at depth d (negative when over budget or unencodable). A byte array costs O(1) from its
// intrinsic byteLength alone, and a list pays for all its slots before the first item getter runs.
function heapLeft(x, d, left) {
  if (x === null || typeof x === 'boolean') return left;
  if (typeof x === 'bigint' || typeof x === 'number') return isI61(x) || Number.isFinite(x) ? left : -1;
  if (typeof x === 'string' || x instanceof Uint8Array) {
    const n = typeof x === 'string' ? utf8LenWithin(x, left) : tagOf.call(x) ? lenOf.call(x) : -1;
    return isIntIn(n, 0, left) ? left - ((n + 8) & ~7) : -1;
  }
  const len = Array.isArray(x) ? x.length : -1;
  if (!isIntIn(len, 0, ADMP_MAX_LIST_ITEMS) || (len > 0 && d >= ADMP_MAX_DEPTH)) return -1;
  let r = left - ADMP_SLOT_CHARGE - len * ADMP_VALUE_CHARGE;
  for (let i = 0; i < len && r >= 0; i++) r = Object.hasOwn(x, i) ? heapLeft(x[i], d + 1, r) : -1;
  return r;
}
// Decoded heap charge of v (as the Wasm ADMP validator counts it), or cap + 1 when over cap or unencodable. A negative
// cap answers ADMP_VALUE_CHARGE and a cap that is not a safe integer answers ADMP_MAX_HEAP_BYTES + 1.
export function mvHeapCharge(v, cap = ADMP_MAX_HEAP_BYTES) {
  if (!Number.isSafeInteger(cap)) return ADMP_MAX_HEAP_BYTES + 1;
  if (cap < ADMP_VALUE_CHARGE) return cap < 0 ? ADMP_VALUE_CHARGE : cap + 1;
  const eff = Math.min(cap, ADMP_MAX_HEAP_BYTES), r = heapLeft(v, 1, eff - ADMP_VALUE_CHARGE);
  return r < 0 ? cap + 1 : eff - r;
}
function encodeMsg(isReq, code, body) {
  const lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES;
  if (isReq ? !admqOpValid(code) : !admrStatusValid(code)) throwProtoErr(6);
  return withWire(body, lim - 20, true, (w, p, n, cap) => {
    const rc = w.e.adm_web_admp_frame(isReq ? 1 : 0, code, p, n, cap);
    if (rc < 0) throwProtoErr(-rc);
    return wcU8(w, p, n + 20).slice();
  });
}
export const admqEncode = (op, b) => encodeMsg(true, op, b), admrEncode = (st, b) => encodeMsg(false, st, b);
const chkMsgLen = (n, lim) => { if (n > lim) throwProtoErr(1); if (n < ADMP_MIN_BYTES) throwProtoErr(2); };
function decodeMsg(raw, isReq, budget = ADMP_MAX_HEAP_BYTES) {
  if (!(raw instanceof Uint8Array)) throwProtoErr(2);
  const lim = isReq ? ADMQ_MAX_BYTES : ADMR_MAX_BYTES; chkMsgLen(raw.byteLength, lim);
  const snap = toOwnedBytes(raw), n = snap.byteLength; chkMsgLen(n, lim);
  const effB = !Number.isSafeInteger(budget) || budget < 0 ? -1 : Math.min(budget, ADMP_MAX_HEAP_BYTES);
  const rc = wcCall((w) => wcWithBuf(w, n, (p) => {
    wcU8(w, p, n).set(snap); return w.e.adm_web_admp_validate(isReq ? 1 : 0, p, n, effB);
  }));
  if (rc < 0) throwProtoErr(-rc);
  return { code: readU32LE(snap, 12), body: decodeTrustedMv(snap, 16).val };
}
export const admqDecode = (r, b = ADMP_MAX_HEAP_BYTES) => decodeMsg(r, true, b);
export const admrDecode = (r, b = ADMP_MAX_HEAP_BYTES) => decodeMsg(r, false, b);
const chkS = (s, max) => typeof s === 'string' && s.length > 0 && utf8LenWithin(s, max) > 0;
// Reject empty, ill-formed or over-limit names before reading Wasm scratch.
const strCtl = (op, k, s, max) => (requireWc(), chkS(s, max) ? wcCtl(op, op < 6 ? [k, s] : [s]) : undefined);
export const rpcEnum = (k, s) => { const r = strCtl(4, k, s, 64); return r === undefined ? -1 : Number(r); };
export const durModeFromName = (n) => {
  const m = rpcEnum(5, n); if (m < 0) throw dbErr('bad-argument', 'invalid durability mode'); return m;
};
const mkStrChk = (k, max) => (s) => strCtl(5, k, s, max) === true;
export const isValidDbName = mkStrChk(0, 120), isValidEncodedName = mkStrChk(1, 240);
export const isValidEditionId = mkStrChk(2, 16), isValidEditionDir = mkStrChk(3, 19);
export const isValidBootId = mkStrChk(4, 128), isLogFileName = mkStrChk(5, 32);
export const isSegFileName = mkStrChk(6, 32), isEngineFileName = mkStrChk(7, 32);
export const isPostCreateEngineFile = mkStrChk(8, 32);
export function encodeDbName(name) {
  const out = strCtl(6, null, name, STORE_MAX_NAME_BYTES);
  return need(typeof out === 'string' ? out : null, 'bad-argument', 'invalid database name');
}
export const isProtectedDbFile = (fn, act = null) => (
  requireWc(), !chkS(fn, 256) || wcCtl(7, [fn, chkS(act, 256) ? act : null]) === true
);
export const parseLogSeq = (f) => strCtl(8, null, f, 32) ?? null;
export const segKindFromName = (f) => (requireWc(), chkS(f, 64) ? Number(wcCtl(9, [0n, f, 0n])) : 0);
export const segKindFromAdms = (b, fb = 0) => (
  (requireWc(), !(b instanceof Uint8Array) || lenOf.call(b) < 9 || !isI32(fb))
    ? fb : Number(wcCtl(9, [1n, sub8(b, 0, 9), fb]))
);
export function checkAdmlFrame(fb, expLsn = null) {
  requireWc(); const n = fb instanceof Uint8Array ? lenOf.call(fb) : 0;
  if (!isIntIn(n, 24, 0x7fffffff)) throw dbErr('protocol-error', 'short');
  // Wasm op 10 takes expLsn as null, a u60 bigint, or a non-negative safe-integer Number (else MvNull).
  const r = wcCtlIn(10, [sub8(fb, 0, 24), n, expLsn]);
  if (r === null) throw dbErr('bad-argument', 'expLsn');
  return need(typeof r === 'object' ? r : null, 'protocol-error', r === -3n ? 'ADML LSN' : 'ADML len');
}
// Wasm op 11 checks byte Number mode/cls, edId/encName/bootId (<= 16/240/128 B), and ADMK/ADMT u60 heapBudget >= 1.
function encRec(kind, r) {
  requireWc(); const k3 = kind === 3;
  const out = !r || typeof r !== 'object' ? null : wcCtlIn(11, [kind, k3 ? (r.bootKnown ? 1 : 0) : r.mode,
    k3 ? 0 : r.cls, kind <= 1 ? r.heapBudget : 0n, r.edId, r.encName, k3 ? (r.bootId ?? '') : '']);
  if (!(out instanceof Uint8Array)) throw dbErr('bad-argument', 'invalid record'); return out;
}
// Wasm op 12 answers MvNull unless edId/encName are strings of <= 16/240 UTF-8 bytes.
const decRec = (kind, raw, expEd, expName) => (requireWc(), raw instanceof Uint8Array && raw.byteLength <= 404
  ? wcCtlIn(12, [kind, raw, expEd, expName]) ?? null : null);
export const admkEncode = (r) => encRec(0, r), admkDecode = (b, e, n) => decRec(0, b, e, n);
export const admtEncode = (r) => encRec(1, r), admtDecode = (b, e, n) => decRec(1, b, e, n);
export const admdEncode = (r) => encRec(2, r), admdDecode = (b, e, n) => decRec(2, b, e, n);
export const admfEncode = (r) => encRec(3, r), admfDecode = (b, e, n) => decRec(3, b, e, n);
const isAdmn = (r) => (requireWc(), r instanceof Uint8Array && r.byteLength === ADMN_SLOT_BYTES);
export const parseAdmnSlotHeader = (raw) => (isAdmn(raw) ? wcCtl(13, [raw]) ?? null : null);
export const isAdmnStructurallyValid = (s) => parseAdmnSlotHeader(s) !== null;
export const isSealedManifestSlotBytes = (raw) => isAdmn(raw) && wcCtl(14, [raw]) === true;
export function findManifestSegMeta(raw, segName) {
  return isAdmn(raw) && chkS(segName, 32) ? wcCtl(15, [raw, segName]) ?? null : null;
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
  if (!(rawPt instanceof Uint8Array) || !isIntIn(expLen, ADMS_MIN_BYTES, ADMS_MAX_FILE_BYTES)
      || rawPt.byteLength !== expLen || !isByte(expKind) || !isU32(expCrc)) return false;
  const pt = toOwnedBytes(rawPt);
  try {
    return pt.byteLength === expLen && verifySegReader((o, d) => {
      const b = sub8(pt, o, d.byteLength);
      d.set(b);
      return b.byteLength;
    }, expLen, expCrc >>> 0, expKind, 1, false, true);
  } finally { pt.fill(0); }
}
export function inspectEditionWasm(expEd, expName, aCls, sCls, m) {
  const { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv = null, filesLv } = m;
  if (!isWellFormedStr(expEd, 16) || !isWellFormedStr(expName, 240)) throw dbErr('bad-argument', 'edition/name len');
  // Wasm op 19 enforces exact record/slot/log-head span lengths; JS only forwards bounded 'ok' payloads.
  let fl = log1Stat?.kind === 'size' ? 256 : 0;
  const rvB = [destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv, log1HeadRv].map((r, i) => {
    const k = r?.kind, b = k === 'ok' ? r.bytes : null; if (k === 'unreadable') fl |= 1 << i;
    return b instanceof Uint8Array && b.byteLength <= ADMN_SLOT_BYTES ? b : null;
  });
  // Op 5 kind 9 scans the listing in 4096-name chunks (O(1) per chunk call); op 19 takes only the hit flag.
  const names = filesLv?.kind === 'ok' && Array.isArray(filesLv.files) ? filesLv.files : [];
  let hit = false;
  for (let i = 0; i < names.length && !hit; i += 4096) hit = wcCtl(5, [9n, names.slice(i, i + 4096)]) === true;
  return need(wcCtl(19, [expEd, expName, aCls & 0xff, sCls & 0xff, fl, log1Stat?.kind === 'size' ? log1Stat.size : 0,
    ...rvB.slice(0, 5), rvB[7], hit]), 'persist-failed', 'inspect edition');
}
export const planEditions = (isOpen, ids) => {
  if (ids.length > WC_IO_CAP) throw dbErr('limit-exceeded', 'editions cap');
  return Number(wcCtl(2, [Boolean(isOpen), Uint8Array.from(ids, (x) => x & 0xff)]));
};
export const planSealLogWindow = (hasN, curE, nxtF, durF) =>
  need(wcCtl(3, [Boolean(hasN), curE, nxtF, durF]), 'database-corrupt', 'seal window');
// Wasm ops 21/25 require i32 Numbers (and bigint heap budgets for op 21); op 21 answers MvNull on bad input.
export const planOpenPolicy = (fl, dm, dc, ac, sm = 0, sc = 0, rh = 0n, sh = 0n) =>
  Number(need(wcCtlIn(21, [fl, dm, dc, ac, sm, sc, rh, sh]), 'bad-argument', 'planOpenPolicy'));
export const checkCkptChunk = (o, c, t, e, mx, d) => Number(wcCtlIn(25, [o, c, t, e, mx, Boolean(d)]) ?? -1);
// Op 26 checks exact u/rsv/nd and truncated u60-saturated mx/bud. The wire requires finite values.
export function checkAdmission(u, mx, rsv, bud, nd, s2 = false) {
  const f = (x) => (typeof x !== 'number' || Number.isNaN(x) || x === -Infinity ? null : Math.min(x, 2 ** 60));
  return Number(wcCtl(26, [...[u, mx, rsv, bud, nd].map(f), Boolean(s2)]));
}
export function clampFreeSpace(q, u, w = 0n) {
  requireWc();
  if ([q, u, w].some((x) => typeof x !== 'bigint' || x < 0n)) return 0n;
  const sat = (x) => (x > U60_MAX ? U60_MAX : x), free = q > u ? sat(q - u) : 0n;
  return wcCall((c) => c.e.adm_web_clamp_free(free, 0n, sat(w)));
}
// Wasm op 36 resolves role (0/1 bigint or Number), reqSealed (non-bool is unset) and null/1/2 (else invalid) dirs.
export function checkSyncPolicy(dbS, reqS, role, inD, outD) {
  const args = [Boolean(dbS), typeof reqS === 'boolean' ? reqS : null, role, inD ?? null, outD ?? null];
  const r = Number(wcCtlIn(36, args) ?? -1);
  return r >= 0 ? { ok: true, inDir: r & 255, outDir: r >>> 8 } : { ok: false, rc: r };
}
export const RPC_SPEC = [
  'newId flush stats poll',
  'query:spec search:req vectorSearch:req maintain:args setSegFormat:segFormat syncStep:req syncAbort:peerId',
  'syncSeal:direction:rawAdmc syncOpen:expectedDir:sealedEnv',
];
export function buildRpcDispatch(host, extra = null) {
  const m = Object.assign(Object.create(null), {
    checkCapabilities: () => host.checkCapabilities(), initCodec: (a) => host.initCodec(a),
    create: (a) => host.create(a), open: (a) => host.open(a), close: (a) => host.close(a.dbId),
    setPersisted: (a) => (host.setPersisted(Boolean(a?.persisted)), { persisted: host.persisted }),
    syncPass: (a) => host.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
  });
  const hostOnly = 'syncCreateGroup:groupId syncJoin:groupId unsubscribe:subId write:ops:options get:tableId:pk';
  for (const s of [...RPC_SPEC, hostOnly].join(' ').split(' ')) {
    const [k, ...fs] = s.split(':'); m[k] = (a) => host[k](a.dbId, ...fs.map((f) => a[f]));
  }
  return extra ? Object.assign(m, extra) : m;
}

/** AlienDB Mobile Interactive Playground (thin Wasm32 + DOM/Worker/OPFS glue over `playground_core.wasm`). */
import { AlienDBMobile, AlienDBError, checkPlatformSupport, initWebCodec } from './index.mjs';
import { AlienDBWorkerHost } from './worker.mjs';
// The SDK's hardened Wasm bridge helpers (zero-import instantiation, validated disjoint spans, wipes, frees).
import {
  allocDisjointPair, defaultRng, errStr as errText, instantiateZeroImportMod, isValidSpan, safeFree, te as TE,
  tdFatal as TD, wipeSealCfg, zeroSpan,
} from './admp_codec.mjs';

export const VEC_DIM = 32, SEAL_GROUP_ID = 42n, DEFAULT_OPFS_BOOT_TIMEOUT_MS = 8000;
const IN_MEMORY_ENV = Object.freeze({
  navigator: Object.freeze({ storage: Object.freeze({ persist: async () => false }) }),
});
const CORE_ABI_VERSION = 4, NOTES_CHUNK = 100, CORE_IN_CAP = 131072, CORE_OUT_CAP = 262144, STEP_MAX = 1 << 20;
const SPAN_MAX = 16 * 1024 * 1024, SHA256_RE = /^[0-9a-f]{64}$/, BIGINT_RE = /^-?\d+$/;
const CORE_FNS = (
  'alien_lib_init alien_wasm_alloc alien_wasm_free pg_version pg_embed_text32 pg_make_admc_frame '
  + 'pg_format_hex_preview pg_validate_manifest pg_validate_text_input pg_view_json pg_step_json'
).split(' ');
const VIEW = Object.freeze(Object.assign(Object.create(null), {
  tel: 0, seal: 1, p1: 2, p2: 3, notes: 4, sync: 5, boot: 6, busy: 7, reset: 8, scale: 9, tamper: 10, wasm: 11,
  layout: 12,
}));
let _core = null, _coreMeta = null;
const bad = (code, msg) => new AlienDBError(code, msg);
const isValidMeta = (m) => !!(m && typeof m === 'object' && Number.isSafeInteger(m.bytes) && m.bytes > 0
  && typeof m.sha256 === 'string' && SHA256_RE.test(m.sha256));
const freeCore = (c) => { if (c) { safeFree(c.e, c.outPtr, CORE_OUT_CAP); safeFree(c.e, c.inPtr, CORE_IN_CAP); } };
const memLen = (c) => c.e.memory.buffer.byteLength, overlaps = (a, n, b, m) => a < b + m && b < a + n;
/** Allocate a temporary core span (callers cap size at SPAN_MAX), validated inside linear memory at once. */
function allocSpan(c, size) {
  const p = Number(c.e.alien_wasm_alloc(size)) >>> 0;
  if (!p) throw bad('capacity-exceeded', 'core span alloc');
  if (!isValidSpan(c.e, p, size)) throw bad('protocol-error', 'core span OOB');
  return p;
}
function writeSpan(c, ptr, bytes) {
  if (ptr + bytes.byteLength > memLen(c)) throw bad('protocol-error', 'core in OOB');
  new Uint8Array(c.e.memory.buffer, ptr, bytes.byteLength).set(bytes); return bytes.byteLength;
}
function readSpan(c, ptr, n, cap) {
  if (!Number.isInteger(n) || n < 0 || n > cap || ptr + n > memLen(c)) throw bad('protocol-error', `core out ${n}`);
  try { return n === 0 ? '' : TD.decode(new Uint8Array(c.e.memory.buffer, ptr, n)); }
  catch { throw bad('protocol-error', 'core bad UTF-8'); }
}
/** Instantiate the zero-import core, check its ABI, and allocate its validated, disjoint scratch spans (an
 * overlapping pair means a faulty allocator: both spans stay untouched and the instance is dropped). */
function instantiateCoreMod(mod) {
  const { e } = instantiateZeroImportMod(mod, 'playground_core.wasm', CORE_FNS), abi = e.pg_version();
  if (abi !== CORE_ABI_VERSION) throw bad('unsupported-platform', `core ABI v${abi}`);
  const [inPtr, outPtr] = allocDisjointPair(e, CORE_IN_CAP, CORE_OUT_CAP, 'core in alloc', 'core out alloc');
  return { mod, e, inPtr, outPtr };
}
export function initPlaygroundCore(wasmSource, verifiedMeta = null) {
  const prev = _core;
  if (wasmSource === null) { _core = _coreMeta = null; freeCore(prev); return false; }
  const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
  _core = instantiateCoreMod(mod);
  _coreMeta = isValidMeta(verifiedMeta) ? { bytes: verifiedMeta.bytes, sha256: verifiedMeta.sha256 } : null;
  freeCore(prev); return true;
}
export const hasPlaygroundCore = () => _core !== null;
function getCore() { if (!_core) throw bad('invalid-state', 'playground_core not initialized'); return _core; }
function coreRun(fn) {
  const c = getCore();
  try { return fn(c); } catch (err) {
    if (!(err instanceof WebAssembly.RuntimeError)) throw err;
    _core = null; try { _core = instantiateCoreMod(c.mod); } catch { _core = _coreMeta = null; }
    throw new AlienDBError('unknown-outcome', `core trap: ${err.message}`, 0, { trapped: true });
  }
}

const hitsScratch = (c, p, n) => overlaps(p, n, c.inPtr, CORE_IN_CAP) || overlaps(p, n, c.outPtr, CORE_OUT_CAP);
/** Run fn(c, inPtr, inLen, outPtr) over the scratch spans, or temporary spans when the input or outCap exceed them;
 * the input and the outCap output bytes are wiped (and temporary spans freed) afterwards. Overlapping spans (or a
 * temporary span hitting either scratch span) mean a faulty allocator: they stay untouched and the core is dropped. */
function coreCall(input, outCap, fn) {
  const inLen = input ? input.byteLength : 0;
  if (!Number.isSafeInteger(outCap) || outCap < 0) throw bad('bad-argument', `core outCap ${outCap}`);
  if (inLen > SPAN_MAX || outCap > SPAN_MAX) throw bad('capacity-exceeded', `core call exceeds ${SPAN_MAX} B`);
  return coreRun((c) => {
    const tmpIn = inLen > CORE_IN_CAP, tmpOut = outCap > CORE_OUT_CAP;
    let inP = tmpIn ? 0 : c.inPtr, outP = tmpOut ? 0 : c.outPtr, disjoint = true;
    try {
      const aliased = () => {
        disjoint = false;
        if (_core === c) _core = _coreMeta = null;
        throw bad('protocol-error', 'core in/out spans overlap');
      };
      inP ||= allocSpan(c, inLen);
      if (tmpIn && hitsScratch(c, inP, inLen)) aliased(); // before outP can fail and trigger cleanup of inP
      outP ||= allocSpan(c, outCap);
      if (overlaps(inP, inLen, outP, outCap) || (tmpOut && hitsScratch(c, outP, outCap))) aliased();
      if (inLen > 0) writeSpan(c, inP, input);
      return fn(c, inP, inLen, outP);
    } finally {
      if (disjoint) {
        zeroSpan(c.e, inP, inLen);
        zeroSpan(c.e, outP, outCap);
        if (tmpOut) safeFree(c.e, outP, outCap);
        if (tmpIn) safeFree(c.e, inP, inLen);
      }
    }
  });
}
/** Core data JSON wraps BigInt fields (ids, pks, popularity, byte limits) as exact {"$bi": "<digits>"} objects. */
export const reviveBig = (_, v) => (v && typeof v === 'object' && Object.keys(v).length === 1
  && typeof v.$bi === 'string' && BIGINT_RE.test(v.$bi) ? BigInt(v.$bi) : v);
const stepReplacer = (_, v) => (typeof v === 'bigint' ? `${v}` : typeof v === 'string' ? TD.decode(TE.encode(v)) : v);
const isThenable = (v) => (typeof v === 'object' || typeof v === 'function') && typeof v?.then === 'function';
// A failure's code for the core: never empty or non-string, so a malformed error can never pass as a success.
const coreErrCode = (e) => (!(e instanceof AlienDBError) ? 'foreign-error'
  : typeof e.code === 'string' && e.code ? e.code : 'error');

/** One core step (lone surrogates sent as U+FFFD): exactly {s, op} or exactly {done}; anything else fails closed. */
function coreStep(p, s, r) {
  const b = TE.encode(JSON.stringify({ p, s, r }, stepReplacer)), cap = Math.max(CORE_OUT_CAP, b.byteLength * 2);
  const raw = coreCall(b, cap, (c, i, n, o) => readSpan(c, o, c.e.pg_step_json(i, n, o, cap), cap));
  const out = JSON.parse(raw, reviveBig);
  const keys = out && typeof out === 'object' && !Array.isArray(out) ? Object.keys(out).sort().join() : '';
  const isObj = (v) => !!v && typeof v === 'object' && !Array.isArray(v);
  if (keys === 'op,s' && isObj(out.s) && isObj(out.op) && typeof out.op.o === 'string') return out;
  if (keys === 'done' && isObj(out.done)) return out;
  throw bad('protocol-error', `core step ${p}: malformed step`);
}

/** Drive core step machine `plan` from `init`: run each op from `ops`, merge the state delta, and resume until
 * {done}. A failed op is fed back as {$err: AlienDBError code} (diagnostic text stays on the host) when it is
 * flagged `c` or `catchAll` is set (then the first failure is kept, even a thrown null or undefined), else it
 * propagates; the built-in `rethrow` op rethrows the kept failure and `fail` raises AlienDBError(code, msg).
 * Synchronous ops resume in the same turn (only thenables are awaited); a falsy `live()` after any op abandons the
 * run with null. */
export async function runPlan(plan, init, ops, reg, live = null, catchAll = false) {
  let s = init, r = null;
  for (let n = 0; n < STEP_MAX; n++) {
    const out = coreStep(plan, s, r);
    if (out.done) return out.done;
    const { op } = out;
    if (op.o === 'rethrow') throw reg.hasErr ? reg.err : bad('protocol-error', `core step ${plan}: nothing to rethrow`);
    if (op.o === 'fail') throw bad(String(op.code), String(op.msg));
    if (!Object.hasOwn(ops, op.o)) throw bad('protocol-error', `core step ${plan}: unknown op ${op.o}`);
    try {
      r = ops[op.o](op, reg);
      if (isThenable(r)) r = await r;
    } catch (err) {
      if (!op.c && !catchAll) throw err;
      if (!catchAll || !reg.hasErr) [reg.err, reg.hasErr] = [err, true];
      r = { $err: coreErrCode(err) };
    }
    if (r === undefined) r = null;
    if (live && !live()) return null;
    s = { ...s, ...out.s };
  }
  throw bad('protocol-error', `core step ${plan}: step budget exhausted`);
}

async function sha256Hex(bytes) {
  const subtle = globalThis.crypto?.subtle;
  if (typeof subtle?.digest !== 'function') return null;
  const d = new Uint8Array(await subtle.digest('SHA-256', bytes));
  return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
}

/** Snapshot bytes (TOCTOU-immune) and verify fail-closed against manifest length and SHA-256 before compiling. */
export async function verifyWasmIntegrity(bytes, expectedMeta, label) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength < 8) throw bad('integrity-error', `${label}: invalid Wasm`);
  if (!isValidMeta(expectedMeta)) throw bad('integrity-error', `${label}: missing or malformed integrity metadata`);
  const owned = new Uint8Array(bytes);
  if (owned.byteLength !== expectedMeta.bytes) {
    throw bad('integrity-error', `${label}: byte length ${owned.byteLength} != expected ${expectedMeta.bytes}`);
  }
  const actualSha = await sha256Hex(owned);
  if (actualSha === null) throw bad('integrity-error', `${label}: SHA-256 digest verification unavailable`);
  if (actualSha !== expectedMeta.sha256) {
    throw bad('integrity-error', `${label}: SHA-256 mismatch (got ${actualSha}, expected ${expectedMeta.sha256})`);
  }
  return { bytes: owned.byteLength, sha256: actualSha, owned };
}

async function fetchBytes(url, label) {
  const resp = await fetch(url);
  if (!resp.ok) throw new Error(`Failed to fetch ${label} (${resp.status})`);
  return new Uint8Array(await resp.arrayBuffer());
}

const sameMeta = (a, b) => !!(a && b && a.bytes === b.bytes && a.sha256 === b.sha256);

/** Fetch (if needed), snapshot, fail-closed SHA-256 verify BEFORE instantiation, and reuse a verified core. */
export async function ensurePlaygroundCoreLoaded({ bytes = null, url = null, expectedMeta = null } = {}) {
  const label = 'playground_core.wasm';
  let raw = bytes ? new Uint8Array(bytes) : null;
  if (!isValidMeta(expectedMeta)) throw bad('integrity-error', `${label}: missing or malformed manifest metadata`);
  if (_core && !raw && sameMeta(_coreMeta, expectedMeta)) return true;
  if (_core && !raw && !url) throw bad('integrity-error', `${label}: loaded core mismatches the manifest`);
  if (!raw && url) raw = await fetchBytes(url, label);
  if (!raw) throw bad('invalid-state', `${label} bytes or URL not provided`);
  const verified = await verifyWasmIntegrity(raw, expectedMeta, label);
  if (_core && sameMeta(_coreMeta, verified)) return true;
  return initPlaygroundCore(verified.owned, verified);
}

export function validateManifest(manifest) {
  let b = null;
  try { b = manifest && typeof manifest === 'object' ? TE.encode(JSON.stringify(manifest)) : null; } catch {}
  if (!b || b.byteLength > CORE_IN_CAP) return null;
  return coreCall(b, 0, (c, i, n) => c.e.pg_validate_manifest(i, n)) === 1 ? manifest : null;
}

export function embedText32(text) {
  return coreCall(TE.encode(String(text || '').toLowerCase()), 256, (c, i, n, o) => {
    const rc = c.e.pg_embed_text32(i, n, o, 256);
    if (rc !== 256) throw bad('protocol-error', `pg_embed_text32 failed (${rc})`);
    return Array.from(new Float64Array(c.e.memory.buffer, o, VEC_DIM));
  });
}

export function makeSampleAdmcFrame(groupId = SEAL_GROUP_ID, kind = 1) {
  const g = BigInt(groupId);
  if (g < 0n || g > 0xffffffffffffffffn) throw bad('bad-argument', 'groupId must be an unsigned 64-bit integer');
  const lo = Number(g & 0xffffffffn) | 0, hi = Number((g >> 32n) & 0xffffffffn) | 0;
  return coreCall(null, 68, (c, _i, _n, o) => {
    if (c.e.pg_make_admc_frame(lo, hi, Number(kind) | 0, o, 68) !== 68) {
      throw bad('bad-argument', 'pg_make_admc_frame failed');
    }
    return new Uint8Array(c.e.memory.buffer, o, 68).slice();
  });
}

export function formatHexPreview(bytes, maxBytes = 64) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength === 0) return '--';
  const shown = Math.min(bytes.byteLength, Math.max(0, Math.min(Number(maxBytes) | 0, 32768)));
  if (shown === 0) return '--';
  return coreCall(bytes.subarray(0, shown), CORE_OUT_CAP, (c, i, n, o) => (
    readSpan(c, o, c.e.pg_format_hex_preview(i, n, bytes.byteLength, o, CORE_OUT_CAP), CORE_OUT_CAP)));
}

function validateTextInput(kind, text) {
  return coreCall(TE.encode(String(text ?? '')), CORE_OUT_CAP, (c, i, n, o) => {
    const rc = c.e.pg_validate_text_input(kind, i, n, o, CORE_OUT_CAP);
    if (rc < -1) throw bad('invalid-input', readSpan(c, o, -(rc + 100), CORE_OUT_CAP));
    if (rc < 0) throw bad('bad-argument', 'text validation failed');
    return readSpan(c, o, rc, CORE_OUT_CAP);
  });
}

/** Validate the seal demo payload on the host (<= 512 UTF-8 bytes, lone surrogates as U+FFFD, leading BOM kept) so
 * seal plaintext never enters playground_core.wasm; the encoded copy is wiped before returning. */
function validateSecret(text) {
  const b = TE.encode(String(text ?? ''));
  try {
    if (b.byteLength > 512) throw bad('invalid-input', `Demo payload exceeds 512 UTF-8 bytes (got ${b.byteLength} B)`);
    return TD.decode(b);
  } finally { b.fill(0); }
}

const viewReplacer = (k, v) => (v instanceof Uint8Array ? v.byteLength : stepReplacer(k, v));

/** Render a core UI patch (`VIEW` kind) from JSON state; spans are validated, wiped after use, and temporary
 * spans serve states above the scratch caps. */
export function playgroundView(name, state) {
  if (!(name in VIEW)) throw bad('bad-argument', `unknown playground view ${name}`);
  const b = TE.encode(JSON.stringify(state ?? {}, viewReplacer)), need = b.byteLength * 8 + 65536;
  return JSON.parse(coreCall(b, need, (c, i, n, o) => (
    readSpan(c, o, c.e.pg_view_json(VIEW[name], i, n, o, need), need))));
}

function makeRandomKey32() {
  if (typeof globalThis.crypto?.getRandomValues !== 'function') {
    throw bad('unsupported-platform', 'crypto.getRandomValues required for ADME v1 seal keys');
  }
  return defaultRng(32);
}
function withDeadline(promise, timeoutMs, label) {
  let timer;
  const timeout = new Promise((_, rej) => {
    timer = setTimeout(() => rej(bad('timeout', `${label} timed out after ${timeoutMs}ms`)), timeoutMs);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(timer));
}
const nowMs = () => (typeof performance?.now === 'function' ? performance.now() : Date.now());
const errorCodeOf = (err) => (typeof err?.code === 'string' && err.code ? err.code
  : typeof err?.name === 'string' && err.name && err.name !== 'Error' ? err.name : 'worker-error');
export function createSearchCoordinator(ctrl) {
  const seq = { p1: 0, p2: 0 };
  const run = async (lane, extra, call) => {
    const my = ++seq[lane], stale = () => my !== seq[lane];
    let result = null;
    try { result = await call(stale); } catch (err) { if (!stale()) throw err; }
    return { stale: stale() || result === null, ...extra, result: stale() ? null : result };
  };
  return {
    invalidatePanel1() { return ++seq.p1; }, invalidatePanel2() { return ++seq.p2; },
    runBm25(query, k = 6n) { return run('p1', {}, (stale) => ctrl.searchBm25(query, k, stale)); },
    runHybrid(query, mode, k = 5n) {
      return run('p2', { mode }, (stale) => ctrl.searchVectorOrHybrid(query, mode, k, stale));
    },
  };
}
const domErr = (name, msg) => Object.assign(new Error(msg), { name });
const asU8 = (b) => (b instanceof Uint8Array ? b : new Uint8Array(b.buffer, b.byteOffset ?? 0, b.byteLength));
const ensureCap = (f, need) => {
  if (need <= f.buf.byteLength) return;
  const g = new Uint8Array(Math.max(need, f.buf.byteLength ? f.buf.byteLength * 2 : 4096));
  g.set(f.buf.subarray(0, f.size), 0); f.buf = g;
};
function memSyncHandle(f) {
  let closed = false;
  const chk = () => { if (closed) throw new Error('sync handle closed'); };
  return {
    getSize() { chk(); return f.size; },
    read(buf, opts = {}) {
      chk(); const at = opts.at ?? 0, v = asU8(buf); if (at >= f.size) return 0;
      const n = Math.min(v.byteLength, f.size - at); v.set(f.buf.subarray(at, at + n), 0); return n;
    },
    write(buf, opts = {}) {
      chk(); const at = opts.at ?? 0, s = asU8(buf), end = at + s.byteLength;
      ensureCap(f, end); f.buf.set(s, at); if (end > f.size) f.size = end; return s.byteLength;
    },
    truncate(sz) {
      chk();
      if (sz < f.size) f.buf.fill(0, sz, f.size);
      else if (sz > f.size) { ensureCap(f, sz); f.buf.fill(0, f.size, sz); }
      f.size = sz;
    },
    flush() { chk(); }, close() { if (!closed) { closed = true; f.open = false; } },
  };
}
const memFileHandle = (f) => ({
  kind: 'file', name: f.name,
  async createSyncAccessHandle() {
    if (f.open) throw domErr('NoModificationAllowedError', `sync handle locked: ${f.name}`);
    f.open = true; return memSyncHandle(f);
  },
});
function memDirHandle(d) {
  const child = (name, opts, kind, make) => {
    const ex = d.children.get(name);
    if (ex) { if (ex.kind !== kind) throw domErr('TypeMismatchError', `${name} is not a ${kind}`); return ex; }
    if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
    const c = { kind, name, ...make() }; d.children.set(name, c); return c;
  };
  const wrap = (ch) => (ch.kind === 'directory' ? memDirHandle(ch) : memFileHandle(ch));
  return {
    kind: 'directory', name: d.name,
    async getDirectoryHandle(name, opts = {}) {
      return memDirHandle(child(name, opts, 'directory', () => ({ children: new Map() })));
    },
    async getFileHandle(name, opts = {}) {
      return memFileHandle(child(name, opts, 'file', () => ({ buf: new Uint8Array(0), size: 0, open: false })));
    },
    async removeEntry(name, opts = {}) {
      const ex = d.children.get(name);
      if (!ex) throw domErr('NotFoundError', `${name} not found`);
      if (ex.kind === 'directory' && ex.children.size > 0 && !opts.recursive) {
        throw domErr('InvalidModificationError', `${name} not empty`);
      }
      d.children.delete(name);
    },
    async *entries() { for (const [k, ch] of d.children) yield [k, wrap(ch)]; },
  };
}

export function createInMemoryOpfsProvider() {
  const root = { kind: 'directory', name: '', children: new Map() }, held = new Set();
  const locks = {
    request(name, options, callback) {
      const opts = typeof options === 'function' ? {} : options || {};
      const cb = typeof options === 'function' ? options : callback;
      if (held.has(name)) {
        return opts.ifAvailable ? Promise.resolve().then(() => cb(null))
          : Promise.reject(domErr('AbortError', `lock busy: ${name}`));
      }
      held.add(name);
      const grant = { name, mode: opts.mode || 'exclusive' };
      return Promise.resolve().then(() => cb(grant)).finally(() => held.delete(name));
    },
  };
  const estimate = async () => ({ quota: 512 * 1024 * 1024, usage: 1024 * 1024 });
  return { storage: { getDirectory: async () => memDirHandle(root), estimate }, locks };
}

// Core Playground Controller: every multi-step orchestration (catalog seeding, replica bootstrap + PK-lane recovery,
// cursor scans, corpus scaling, sync passes, search + hydration, the bench, and the sealed-store open) is a resumable
// pg_step.aln step machine; the ops below only move SDK calls, rows, wires, embeddings, and samples for it.
const noteOf = (r) => ({ pk: r.pk, title: r.values[1], body: r.values[2], author: r.values[3] });
const sameNote = (a, b) => a.pk === b.pk && a.title === b.title && a.body === b.body && a.author === b.author;
const HOST_BUFS = { reqBufBytes: 4 * 1024 * 1024, respBufBytes: 2 * 1024 * 1024 };
const memHost = (mem, fullMod) => new AlienDBWorkerHost({
  storage: mem.storage, locks: mem.locks, wasmModules: { full: fullMod }, ...HOST_BUFS,
});
const DB_KEYS = Object.freeze({ cat: 'catalogDb', A: 'repA', B: 'repB', seal: 'sealedDb' });
const wireLen = (w) => (w instanceof Uint8Array ? w.byteLength : -1);
const keepRows = (reg, rows, keep) => {
  for (const r of rows) if (keep < 0 || reg.rows.length < keep) reg.rows.push(r);
  return reg.rows.length;
};
/** Run one search call on the register latency clock (op.t0 restarts it): its raw {pk, score} hits replace the
 * register's, op.lap records the elapsed clock as a sample, and only {n, ms} reaches the core. */
async function timedHits(reg, op, call) {
  if (op.t0) reg.t0 = nowMs();
  const res = await call(), ms = nowMs() - reg.t0;
  reg.raw = (Array.isArray(res) ? res : res.hits).map(({ pk, score }) => ({ pk, score }));
  if (op.lap !== undefined) reg.t[op.lap].push(ms);
  return { n: reg.raw.length, ms };
}
const nil = async (p) => { await p; return null; };
// Integer arguments cross to the core unchanged when they are BigInts or safe integers; anything else (booleans,
// fractions, Infinity, strings) becomes an object the core rejects instead of a coerced or defaulted value.
const BAD_INT = Object.freeze({ invalid: true });
const intArg = (v) => (typeof v === 'bigint' || Number.isSafeInteger(v) ? v : BAD_INT);
const pkArg = (v) => (v === undefined || v === null ? null : typeof v === 'bigint' ? v : BAD_INT);
/** Validate a count argument (BigInt or safe integer in [0, 2^31 - 1]) before any fast path, coalescing, or store
 * mutation can act on it; returns it as a Number or throws bad-argument. */
function countArg(v, what) {
  const n = typeof v === 'bigint' ? Number(v) : v;
  if (!Number.isSafeInteger(n) || n < 0 || n > 0x7fffffff) throw bad('bad-argument', `${what} must be a count`);
  return n;
}

export class PlaygroundController {
  constructor(o = {}) {
    Object.assign(this, {
      _rawManifest: o.manifest ?? null, manifest: hasPlaygroundCore() ? validateManifest(o.manifest ?? null) : null,
      _coreWasmBytes: o.coreWasmBytes ?? null, _coreWasmUrl: o.coreWasmUrl ?? null,
      _codecWasmBytes: o.codecWasmBytes ?? null, _codecWasmUrl: o.codecWasmUrl ?? null,
      _fullWasmBytes: o.fullWasmBytes ?? null, _fullWasmMod: null, _fullWasmUrl: o.fullWasmUrl ?? null,
      _loadSealWasm: o.loadSealWasm ?? null, _sealWasmUrl: o.sealWasmUrl ?? null,
      _preferOpfsWorker: o.preferOpfsWorker ?? false, _opfsTimeoutMs: o.opfsTimeoutMs ?? DEFAULT_OPFS_BOOT_TIMEOUT_MS,
      _customWorkerEnv: o.workerEnv ?? null, _customWorkerUrl: o.workerUrl ?? null,
      _inMemoryProvider: o.inMemoryProvider ?? null,
      storageMode: 'Initializing', isOpfs: false, fallbackReason: null, fallbackMessage: null,
      host: null, _workerEnv: null, _workerUrl: null, _ownWorkers: new Set(), catalogDb: null, repA: null, repB: null,
      docCount: 0, vecCount: 0, _unflushed: 0, _catalogGen: 0, _bootGen: 0, _scalePromise: null, _scaleTarget: 0,
      nextNotePkA: 100n, nextNotePkB: 101n, syncPassSeq: 1n, syncClockMs: 5000n,
      _p3Queue: Promise.resolve(), _p3MutationGen: 0, _activeSyncPromise: null, _activeSyncGen: -1,
      _pausedPassId: null, _sealQueue: Promise.resolve(), _sealLoadPromise: null, _sealWasmMod: null,
      _sealHost: null, _sealOpt: null, sealedDb: null, sealEnabled: false, sealLoadedBytes: 0, sealGzipBytes: 0,
      _sealCfg: null, _lastSealedEnv: null, _sealRev: 1n,
      timings: { bootMs: null, bm25Ms: null, vecMs: null, rrfMs: null, syncMs: null, sealMs: null },
    });
    this._ops = this._makeOps();
  }

  /** The step-machine op table: thin SDK calls over the controller's handles and the per-run register. */
  _makeOps() {
    // A run that pinned its catalog (search, bench) never spans two catalog generations across a reset.
    const db = (op, reg = null) => {
      const pinned = op.db === 'cat' && reg && Object.hasOwn(reg, 'pin');
      const d = pinned ? reg.pin : Object.hasOwn(DB_KEYS, op.db) ? this[DB_KEYS[op.db]] : null;
      if (!d || d.closed) throw bad('invalid-state', `database ${op.db} is not open`);
      return d;
    };
    const tx = (op) => (op.db === 'seal' ? this._sealOpt : this._transportOpts());
    const stepOf = (reg, st) => ((reg.wire = st.wire), { kind: Number(st.kind), wire: wireLen(st.wire) });
    return {
      now: () => nowMs(),
      // Boot ops: the core boot plan picks the backend, its storage-mode label, and when to fall back (and why).
      opfs: () => this._canTryOpfsWorker(),
      backend: async (op, reg) => {
        const mem = op.opfs ? null : this._inMemoryProvider ?? createInMemoryOpfsProvider();
        [this.isOpfs, this.storageMode] = [!!op.opfs, String(op.mode)];
        this.host = mem ? memHost(mem, await this._compileFullWasmAsync()) : null;
        const seed = this._seedAll(reg.opts);
        await (op.dl ? withDeadline(seed, this._opfsTimeoutMs, 'OPFS Worker boot') : seed);
      },
      // A failed OPFS boot retires its generation and terminates its own Workers before the (never awaited) handle
      // teardown, so a wedged Worker cannot stall the fallback and late replies cannot touch controller state.
      fallback: (op, reg) => {
        const [code, msg] = op.code ? [op.code, op.msg] : [errorCodeOf(reg.err), errText(reg.err)];
        [this.fallbackReason, this.fallbackMessage] = [String(code), String(msg)];
        if (op.code) return;
        this._bootGen++;
        this._retireWorkers();
        this._closeMainHandles();
        [this.isOpfs, this.host] = [false, null];
      },
      open: async (op, reg) => {
        if (!Object.hasOwn(DB_KEYS, op.db)) throw bad('protocol-error', `unknown database ${op.db}`);
        const d = await AlienDBMobile.open({ name: op.name, profile: 'full', ...op.x, ...tx(op) });
        if (reg.live && !reg.live()) { d.close().catch(() => {}); throw bad('invalid-state', 'boot attempt retired'); }
        this[DB_KEYS[op.db]] = d;
      },
      create: (op) => nil(AlienDBMobile.create({ ...op.cfg, profile: 'full', ...tx(op) })),
      destroy: (op) => nil(AlienDBMobile.destroy(op.name, this._transportOpts())),
      join: (op) => nil(op.create ? db(op).syncCreateGroup(op.g) : db(op).syncJoin(op.g)),
      // A flagged (`f`) scale flush clears the unflushed count only once it succeeds, so a failure stays retryable.
      maint: async (op) => { await db(op).maintain(op.a); if (op.f) this._unflushed = 0; return null; },
      write: async (op, reg) => {
        await db(op).write(op.ops, op.opts);
        return keepRows(reg, op.ops.map((w) => w.row), op.keep);
      },
      scan: async (op, reg) => {
        const page = { kind: 'pk-cursor', hasAfter: op.after !== null, afterPk: op.after ?? 0n, limit: op.limit };
        const res = await db(op).query({ tableId: 1n, access: { kind: 'scan' }, page }), rows = res.rows ?? [];
        const next = pkArg(res.nextPk), kept = keepRows(reg, rows, op.keep);
        return { n: rows.length, more: !!res.hasMore, last: pkArg(rows.at(-1)?.pk), next, kept };
      },
      vadd: (op, reg) => {
        const { pk, values: v } = reg.rows[op.i];
        return nil(db(op).maintain([21n, 100n, pk, embedText32(`${v[1]} ${v[2]} ${v[3]}`), op.seq, 0n]));
      },
      docs: (op) => { [this.docCount, this._unflushed] = [op.n, op.unflushed]; },
      progress: (op, reg) => { reg.progress?.(op.n, op.to); },
      pause: (op) => { this._pausedPassId = op.pass; },
      pass: async (op, reg) => stepOf(reg, await this.repA.syncPass('repB', op.pass, op.budget)),
      sa: async (_, reg) => stepOf(reg, await this._syncStep(this.repA, 1n, 'repB', reg.wire)),
      sb: async (_, reg) => wireLen(reg.wire = (await this._syncStep(this.repB, 0n, 'repA', reg.wire)).responseWire),
      notes: async (_, reg) => {
        [reg.A, reg.B] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
        return reg.A.length === reg.B.length && reg.A.every((a, i) => sameNote(a, reg.B[i]));
      },
      embed: (op, reg) => {
        if (op.t0) reg.t0 = nowMs();
        reg.v = embedText32(reg.q);
      },
      bm25: (op, reg) => timedHits(reg, op, () => db(op, reg).search({
        tableId: 1n, query: reg.q, k: op.k, allPrefix: true,
      })),
      vec: (op, reg) => {
        const rrf = op.rrf ? { bm25Pks: reg.raw.map((h) => h.pk), rrfK: 60.0 } : {};
        return timedHits(reg, op, () => db(op, reg).vectorSearch({
          structId: 100n, vector: reg.v, k: op.k, efSearch: 32n, exact: false, ...rrf,
        }));
      },
      get: async (op, reg) => {
        const { pk, score } = reg.raw[op.i], row = await db(op, reg).get(1n, pk);
        if (row) reg.hits.push({ pk, score, title: row.values[1], category: row.values[2], summary: row.values[3] });
        return !!row;
      },
      // Only the accept / reject outcome reaches the core: decrypted bytes from syncOpen are never forwarded.
      topen: async (op) => {
        const env = this._lastSealedEnv?.slice();
        if (!env) throw bad('invalid-state', 'enable ADME v1 seal before testing tamper detection');
        env[env.byteLength - 1] ^= 0x01;
        (await db(op).syncOpen(1, env))?.fill?.(0);
        return true;
      },
      laps: (_, reg) => reg.t,
    };
  }

  /** Run core plan `plan` with a fresh register; applies the plan's telemetry and returns its result (or null). */
  async _run(plan, init, reg = {}, live = null) {
    Object.assign(reg, { rows: [], t: [[], [], []], raw: [], hits: [], live, ...reg });
    const done = await runPlan(plan, init, this._ops, reg, live);
    if (!done) return null;
    const { tm, ...res } = done;
    if (tm) Object.assign(this.timings, tm);
    return res;
  }

  _enqueue(key, fn) {
    const nxt = this[key].then(fn, fn);
    this[key] = nxt.catch(() => {});
    return nxt;
  }

  _wipeSealKeys() {
    wipeSealCfg(this._sealCfg);
    this._sealCfg = this._sealOpt = null;
  }

  _transportOpts(extra = {}) {
    if (!this.isOpfs) return { host: this.host, env: IN_MEMORY_ENV, ...extra };
    const wasm = {
      wasmBytes: this._fullWasmBytes, wasmUrl: this._fullWasmUrl,
      codecWasmBytes: this._codecWasmBytes, codecWasmUrl: this._codecWasmUrl,
    };
    return { workerUrl: this._workerUrl, env: this._workerEnv, dedicatedWorker: true, ...wasm, ...extra };
  }
  async _ensureCoreWasm() {
    await ensurePlaygroundCoreLoaded({
      bytes: this._coreWasmBytes, url: this._coreWasmUrl,
      expectedMeta: this._rawManifest?.modules?.playground_core ?? null,
    });
    if (!this.manifest && this._rawManifest) this.manifest = validateManifest(this._rawManifest);
  }
  /** Snapshot module `label` (held bytes, else `load()`, which defaults to fetching a non-empty `url`; `missing` =
   * [code, msg] when no source is configured, while a configured loader yielding nothing fails integrity) and verify
   * it fail-closed against manifest entry `meta`, checked before any fetch. */
  async _verified(label, meta, held, url, missing, load = url ? () => fetchBytes(url, label) : null) {
    if (!isValidMeta(meta)) throw bad('integrity-error', `${label}: missing or malformed manifest metadata`);
    if (!held && !load) throw bad(...missing);
    return (await verifyWasmIntegrity(held || await load(), meta, label)).owned;
  }
  async _ensureCodecWasm() {
    const meta = this.manifest?.codec ?? this._rawManifest?.codec ?? null, label = 'web_codec.wasm';
    const owned = await this._verified(label, meta, this._codecWasmBytes, this._codecWasmUrl,
      ['integrity-error', `${label}: verified bytes or URL required`]);
    initWebCodec(owned); this._codecWasmBytes = owned;
  }
  async _ensureFullWasmBytes() {
    const label = 'profile_full.wasm', missing = ['bad-argument', `${label} bytes or URL not provided`];
    return (this._fullWasmBytes = await this._verified(label, this.manifest?.modules?.profile_full ?? null,
      this._fullWasmBytes, this._fullWasmUrl, missing));
  }
  async _compileFullWasmAsync() {
    if (!this._fullWasmMod) this._fullWasmMod = await WebAssembly.compile(await this._ensureFullWasmBytes());
    return this._fullWasmMod;
  }
  /** Detach the main handles at once, then close them best-effort (the returned promise settles once all have). */
  _closeMainHandles() {
    const dbs = [this.repA, this.repB, this.catalogDb];
    this.repA = this.repB = this.catalogDb = null;
    return Promise.all(dbs.map((db) => (db && !db.closed ? db.close().catch(() => {}) : null)));
  }

  _canTryOpfsWorker() {
    if (!this._preferOpfsWorker) return false;
    const env = this._customWorkerEnv ?? globalThis;
    if (typeof env.Worker !== 'function' || env.isSecureContext !== true) return false;
    const { details } = checkPlatformSupport(env);
    if (!details.wasmTailCalls || !details.webLocks) return false;
    if (typeof env.navigator?.storage?.getDirectory !== 'function') return false;
    this._workerUrl = this._customWorkerUrl ?? new URL('./worker.mjs', import.meta.url).href;
    // Every SDK Worker is built via this env, so the controller tracks just the live Workers it owns.
    const own = this._ownWorkers, W = env.Worker;
    this._workerEnv = {
      isSecureContext: true, WebAssembly: env.WebAssembly, navigator: env.navigator, FileSystemSyncAccessHandle: true,
      Worker: class extends W {
        constructor(...a) { super(...a); own.add(this); }
        terminate() { own.delete(this); super.terminate(); }
      },
    };
    return true;
  }

  /** Fail each owned Worker via its SDK transport's error path (terminate, reject pending, free its shared slot). */
  _retireWorkers() { for (const w of [...this._ownWorkers]) w.dispatchEvent(new Event('error')); }

  /** Seed (or reopen) the catalog and both replicas, recovering the disjoint parity-lane note PK counters; a retired
   * boot generation (a fallback replaced it) abandons the run and never writes controller state. */
  async _seedAll({ initialDocs, initialVecDocs }) {
    const gen = this._bootGen, live = () => gen === this._bootGen;
    const cat = await this._run('catalog', { docs: intArg(initialDocs), vec: intArg(initialVecDocs) }, {}, live);
    if (!cat || !live()) return;
    [this.docCount, this.vecCount, this._unflushed, this._pausedPassId] = [cat.docs, cat.vecs, 0, null];
    const reps = await this._run('replicas', {}, {}, live);
    if (reps && live()) ({ a: this.nextNotePkA, b: this.nextNotePkB } = reps);
  }

  /** Verify the core, codec, and full profile, then run the core boot plan (OPFS first, in-memory fallback). */
  async boot({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    const t0 = nowMs(), opts = { initialDocs: countArg(initialDocs, 'initialDocs') };
    opts.initialVecDocs = countArg(initialVecDocs, 'initialVecDocs');
    this.fallbackReason = this.fallbackMessage = null;
    await this._ensureCoreWasm(); await this._ensureCodecWasm(); await this._ensureFullWasmBytes();
    await this._run('boot', { prefer: !!this._preferOpfsWorker }, { opts });
    this.timings.bootMs = nowMs() - t0;
    const { storageMode, isOpfs, fallbackReason, fallbackMessage, docCount, vecCount } = this;
    return { storageMode, isOpfs, fallbackReason, fallbackMessage, docCount, vecCount, bootMs: this.timings.bootMs };
  }

  async resetPlayground({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    // Validate the seed counts before any handle is closed or store destroyed.
    [initialDocs, initialVecDocs] = [countArg(initialDocs, 'initialDocs'), countArg(initialVecDocs, 'initialVecDocs')];
    return await this._enqueue('_p3Queue', async () => {
      this._catalogGen++;
      if (this._scalePromise) try { await this._scalePromise; } catch {}
      await this.toggleSeal(false);
      await this._closeMainHandles();
      this._p3MutationGen++;
      await this._run('wipe', {});
      const t0 = nowMs();
      await this._seedAll({ initialDocs, initialVecDocs });
      const { storageMode, isOpfs, docCount, vecCount } = this;
      return { storageMode, isOpfs, docCount, vecCount, resetMs: nowMs() - t0 };
    });
  }

  async scaleCorpusTo(targetCount = 10000, onProgress = null) {
    targetCount = countArg(targetCount, 'targetCount');
    if (this._scalePromise) {
      if (this._scaleTarget >= targetCount) return await this._scalePromise;
      await this._scalePromise;
    }
    const done = { docCount: this.docCount, elapsedMs: 0, cancelled: false };
    if (this.docCount >= targetCount && !this._unflushed) return done;
    const t0 = nowMs(), gen = this._catalogGen, db = this.catalogDb;
    const live = () => this._catalogGen === gen && !!db && !db.closed;
    const reg = { progress: typeof onProgress === 'function' ? onProgress : null };
    const init = { i: intArg(this.docCount), to: intArg(targetCount), since: intArg(this._unflushed) };
    const run = this._run('scale', init, reg, live)
      .then((res) => ({ docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: !res }));
    [this._scalePromise, this._scaleTarget] = [run, targetCount];
    try { return await run; } finally {
      if (this._scalePromise === run) [this._scalePromise, this._scaleTarget] = [null, 0];
    }
  }

  async searchBm25(query, k = 6n, isStale = null) {
    return await this._search({ mode: 'p1', q: query, k }, isStale);
  }

  async searchVectorOrHybrid(query, mode = 'hybrid', k = 5n, isStale = null) {
    return await this._search({ mode, q: query, k }, isStale);
  }

  /** Run the search plan on the trimmed query (null once stale); its hydrated hits come straight from the register. */
  async _search({ q: raw, ...init }, isStale) {
    const q = String(raw || '').trim(), reg = { pin: this.catalogDb, q }, live = () => !isStale?.();
    const res = await this._run('search', { ...init, k: intArg(init.k), empty: q === '' }, reg, live);
    return res && { ...res, query: q, hits: reg.hits };
  }

  async listReplicaNotes(which) {
    const reg = {};
    await this._run('scan', { db: which, limit: 64, keep: -1 }, reg);
    return reg.rows.map(noteOf);
  }

  async addReplicaNote(which, title, body) {
    const t = validateTextInput(0, title), b = validateTextInput(1, body);
    return await this._enqueue('_p3Queue', () => this._note({ w: which, t, b }));
  }

  async editReplicaNote(which, pk, newBody) {
    const b = validateTextInput(2, newBody);
    return await this._enqueue('_p3Queue', async () => (await this._note({ w: which, pk: intArg(pk), b })).notes);
  }

  /** Insert (or, given pk, edit) a replica note on its parity lane one sync-clock tick later, then list the replica. */
  async _note(init) {
    if (init.w !== 'A' && init.w !== 'B') throw bad('bad-argument', 'replica must be A or B');
    const lane = init.w === 'A' ? 'nextNotePkA' : 'nextNotePkB';
    const next = this[lane] === null ? null : intArg(this[lane]);
    const res = await this._run('note', { ...init, next, clock: intArg(this.syncClockMs) });
    [this[lane], this.syncClockMs] = [res.next ?? null, res.clock];
    this._p3MutationGen++;
    return { pk: res.pk, notes: await this.listReplicaNotes(init.w) };
  }

  async _syncStep(db, role, peerId, wire) {
    this.syncClockMs += 5n;
    return await db.syncStep({ role, peerId, wire, physicalTimeMs: this.syncClockMs, maxRespRows: 256n });
  }

  async syncReplicas({ maxRounds = 128, roundBudget = 16n } = {}) {
    [maxRounds, roundBudget] = [countArg(maxRounds, 'maxRounds'), countArg(roundBudget, 'roundBudget')];
    if (this._activeSyncPromise && this._activeSyncGen === this._p3MutationGen) return await this._activeSyncPromise;
    const startGen = this._p3MutationGen;
    const p = this._enqueue('_p3Queue', async () => {
      const passId = this._pausedPassId ?? this.syncPassSeq++, reg = {};
      // The plan's `pause` op commits (or clears) the paused pass id before the fallible replica listing.
      const res = await this._run('sync', { pass: passId, max: intArg(maxRounds), budget: intArg(roundBudget) }, reg);
      return { ...res, notesA: reg.A, notesB: reg.B };
    });
    [this._activeSyncPromise, this._activeSyncGen] = [p, startGen];
    try { return await p; } finally {
      if (this._activeSyncPromise === p) [this._activeSyncPromise, this._activeSyncGen] = [null, -1];
    }
  }

  async _loadSealWasmOnce() {
    if (this._sealWasmMod) return this._sealWasmMod;
    this._sealLoadPromise ??= (async () => {
      const label = 'profile_seal.wasm', missing = ['unsupported-profile', `${label} loader or URL not configured`];
      const load = typeof this._loadSealWasm === 'function' ? () => this._loadSealWasm() : undefined;
      const meta = this.manifest?.modules?.profile_seal ?? null;
      const owned = await this._verified(label, meta, null, this._sealWasmUrl, missing, load);
      const mod = await WebAssembly.compile(owned);
      this._sealWasmMod = mod;
      this.sealLoadedBytes = owned.byteLength;
      const gz = meta?.gzip9_bytes;
      this.sealGzipBytes = Number.isSafeInteger(gz) && gz > 0 ? gz : 0;
      return mod;
    })().catch((err) => {
      this._sealLoadPromise = null;
      throw err;
    });
    return await this._sealLoadPromise;
  }

  async _teardownSealedDbLocked() {
    const db = this.sealedDb;
    this.sealedDb = this._sealHost = this._lastSealedEnv = null;
    this.sealEnabled = false;
    if (db && !db.closed) try { await db.close(); } catch {}
    this._wipeSealKeys();
  }

  async _writeSealedRecordLocked(secretText, startMs = null) {
    const db = this.sealedDb;
    if (!db || db.closed) throw bad('invalid-state', 'ephemeral sealed database is not active');
    const text = validateSecret(secretText), t0 = startMs ?? nowMs(), rev = this._sealRev++;
    await db.write([{ kind: 'upsert', tableId: 1n, row: { pk: 1n, values: [1n, text, rev] } }], { flush: true });
    const ck = await db.maintainCheckpoint(), row = await db.get(1n, 1n);
    const rawAdmc = makeSampleAdmcFrame(SEAL_GROUP_ID, 1), sealedEnv = await db.syncSeal(1, rawAdmc);
    if ((await db.syncOpen(1, sealedEnv)).byteLength !== rawAdmc.byteLength) {
      throw bad('auth-failed', 'sealed ADMC round-trip length mismatch');
    }
    this._lastSealedEnv = sealedEnv;
    const latencyMs = nowMs() - t0;
    this.timings.sealMs = latencyMs;
    return {
      sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes,
      manifestGeneration: ck.manifestGeneration,
      readback: row ? row.values[1] : null, revision: row ? row.values[2] : 0n, sealedEnv,
      sealedHex: formatHexPreview(sealedEnv, 48), latencyMs,
    };
  }

  async _enableSealLocked(secretText, t0) {
    try {
      const [sealMod, fullMod] = await Promise.all([this._loadSealWasmOnce(), this._compileFullWasmAsync()]);
      const [dbId, dekAtRest, dekSync] = [makeRandomKey32(), makeRandomKey32(), makeRandomKey32()];
      this._sealCfg = { dbId, dekAtRest, groupId: SEAL_GROUP_ID, dekSync };
      this._sealHost = memHost(createInMemoryOpfsProvider(), fullMod);
      this._sealOpt = { host: this._sealHost, env: IN_MEMORY_ENV, seal: this._sealCfg, sealWasmBytes: sealMod };
      await this._run('seal', {});
      this._sealRev = 1n;
      const res = await this._writeSealedRecordLocked(secretText, t0);
      this.sealEnabled = true;
      return { enabled: true, ...res };
    } catch (err) {
      await this._teardownSealedDbLocked();
      throw err;
    }
  }

  async toggleSeal(enabled, secretText = 'Demo encrypted sample payload #42 (ephemeral in-memory)') {
    return await this._enqueue('_sealQueue', async () => {
      const t0 = nowMs();
      await this._teardownSealedDbLocked();
      if (enabled) return await this._enableSealLocked(secretText, t0);
      return { enabled: false, sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes };
    });
  }

  async writeSealedRecord(secretText) {
    return await this._enqueue('_sealQueue', () => this._writeSealedRecordLocked(secretText));
  }

  async testSealTamper() {
    return await this._enqueue('_sealQueue', async () => {
      const reg = {}, res = await this._run('tamper', {}, reg);
      return res.rejected ? { ...res, message: errText(reg.err) } : res;
    });
  }

  async runMicroBenchmark(iters = 20, query = 'offline encrypted sync') {
    const q = String(query || '').trim() || 'offline encrypted sync';
    return { query: q, ...(await this._run('bench', { iters: intArg(iters) }, { pin: this.catalogDb, q })) };
  }

  async dispose() {
    await this._enqueue('_sealQueue', () => this._teardownSealedDbLocked());
    await this._closeMainHandles();
    this._retireWorkers();
  }
}

// Razor-Thin Browser DOM Applier: every text/class/state patch, render tree, and control action id comes from
// `pg_view_json`; buildTree is the single fail-closed path from core render specs to DOM nodes.
const VIEW_PROPS = [['t', 'textContent'], ['c', 'className'], ['h', 'hidden'], ['d', 'disabled'], ['k', 'checked'],
  ['ti', 'title']];
const SVG_NS = 'http://www.w3.org/2000/svg';
const words = (s) => new Set(s.split(' '));
const VT_TAGS = new Map([
  ['', words('div span li ul button header section main footer h1 h2 h3 p strong code label input form pre')],
  [SVG_NS, words('svg rect')],
]);
const VT_ATTRS = new Map(Object.entries({
  input: 'type value placeholder autocomplete spellcheck disabled checked maxlength required', button: 'type disabled',
  label: 'for', svg: 'viewBox preserveAspectRatio', rect: 'width height rx',
}).map(([tag, names]) => [tag, words(names)]));
const VT_TYPES = new Map([['input', words('text search checkbox')], ['button', words('button submit')]]);
const VT_EVENTS = words('click input change submit');
const VT_GLOBAL = /^(id|hidden|role|aria-(label|labelledby|live|hidden))$/;
const VT_DENY = /^(on|srcdoc$|style$)/i, VT_URL = /^(javascript|vbscript|data):/i;
const vtAttrOk = (tag, k, v) => !VT_DENY.test(k) && !VT_URL.test(v.replace(/[\s\0-\x1f]+/g, ''))
  && (VT_GLOBAL.test(k) || !!VT_ATTRS.get(tag)?.has(k)) && (k !== 'type' || !!VT_TYPES.get(tag)?.has(v));

/** Build one DOM node from a core render spec {g, ns, c, at, t, a, on, k}: per-namespace (HTML / SVG) tag and per-tag
 * attribute allowlists, no inline handlers, styles, srcdoc, or script/data URLs, and text never parsed as HTML. */
export function buildTree(spec, onAct, ns = '') {
  if (spec?.ns !== undefined && spec.ns !== 'svg') throw bad('protocol-error', `refused view namespace ${spec.ns}`);
  if (spec?.g === '#t') return document.createTextNode(String(spec.t ?? ''));
  const nsUri = spec?.ns === 'svg' ? SVG_NS : ns;
  if (!spec || typeof spec !== 'object' || !VT_TAGS.get(nsUri)?.has(spec.g)) {
    throw bad('protocol-error', `refused view node ${String(spec?.g)}`);
  }
  if (spec.on !== undefined && !VT_EVENTS.has(spec.on)) throw bad('protocol-error', `refused view event ${spec.on}`);
  const n = nsUri ? document.createElementNS(nsUri, spec.g) : document.createElement(spec.g);
  if (typeof spec.c === 'string') n.setAttribute('class', spec.c);
  for (const [k, raw] of Object.entries(spec.at && typeof spec.at === 'object' ? spec.at : {})) {
    const v = String(raw);
    if (!vtAttrOk(spec.g, k, v)) throw bad('protocol-error', `refused view attribute ${k}`);
    n.setAttribute(k, v);
  }
  if (typeof spec.t === 'string') n.textContent = spec.t;
  if (typeof spec.a === 'string' && onAct) n.addEventListener(spec.on ?? 'click', (ev) => onAct(spec.a, n, ev));
  if (Array.isArray(spec.k)) n.append(...spec.k.map((k) => buildTree(k, onAct, nsUri)));
  return n;
}

function applyView(patch, $, onAct = null) {
  for (const [key, prop] of VIEW_PROPS) {
    const m = patch[key];
    if (!m || typeof m !== 'object') continue;
    for (const [id, v] of Object.entries(m)) {
      if ($(id)) key === 'c' ? $(id).setAttribute('class', v) : ($(id)[prop] = v);
    }
  }
  for (const key of ['n', 'na']) {
    const nodes = patch[key] && typeof patch[key] === 'object' ? patch[key] : {};
    for (const id of Object.keys(nodes)) {
      const el = $(id);
      if (!el) continue;
      if (key === 'n') el.textContent = '';
      if (Array.isArray(nodes[id])) el.append(...nodes[id].map((s) => buildTree(s, onAct)));
    }
  }
}

function makeUi(ctrl, manifest) {
  const $ = (id) => document.getElementById(id), notes = { A: [], B: [] }, coord = createSearchCoordinator(ctrl);
  const ui = { mode: 'hybrid', onAct: null };
  const banner = (textContent, hidden) => Object.assign($('error-banner'), { textContent, hidden });
  const show = (name, state = {}, ms = undefined) => {
    const tel = ms === undefined ? {} : { last: ms, tm: ctrl.timings };
    applyView(playgroundView(name, { ...state, ...tel }), $, ui.onAct);
  };
  const snap = () => ({
    paused: ctrl._pausedPassId !== null, docs: ctrl.docCount, seal: ctrl.sealEnabled, on: ctrl.sealEnabled,
    loaded: ctrl.sealLoadedBytes, gz: ctrl.sealGzipBytes, m: manifest, unflushed: ctrl._unflushed,
  });
  const refresh = async (state = null) => {
    [notes.A, notes.B] = await Promise.all([ctrl.listReplicaNotes('A'), ctrl.listReplicaNotes('B')]);
    for (const w of ['A', 'B']) {
      for (let offset = 0; offset === 0 || offset < notes[w].length; offset += NOTES_CHUNK) {
        const chunk = notes[w].slice(offset, offset + NOTES_CHUNK);
        show('notes', { w, notes: chunk, offset, total: notes[w].length, state: w === 'B' ? state : null });
      }
    }
  };
  const searched = (o) => (o.stale ? { stale: true } : o.result);
  // Controller calls named by the core `act` scripts (pg_act.aln); the seal secret is read here, never by the core.
  const calls = {
    p1: async (op) => searched(await coord.runBm25(op.q, 6n)),
    p2: async (op) => searched(await coord.runHybrid(op.q, (ui.mode = op.mode ?? ui.mode), 5n)),
    scale: () => ctrl.scaleCorpusTo(10000, (done, total) => show('scale', { done, total })),
    add: (op) => ctrl.addReplicaNote(op.w, op.t, op.b),
    edit: (op) => ctrl.editReplicaNote(op.w, op.pk, op.body),
    sync: () => ctrl.syncReplicas(),
    reset: () => {
      coord.invalidatePanel1();
      coord.invalidatePanel2();
      return ctrl.resetPlayground();
    },
    seal: () => ctrl.toggleSeal($('seal-toggle').checked, $('seal-secret-input').value),
    write: () => ctrl.writeSealedRecord($('seal-secret-input').value),
    tamper: () => ctrl.testSealTamper(),
    bench: () => ctrl.runMicroBenchmark(20),
    boot: () => ctrl.boot(),
  };
  // Results stay in the register (decrypted readback and note lists never reach the core); the core sees only flags.
  const ops = {
    show: (op, reg) => {
      const res = typeof op.res === 'string' ? reg.by[op.res] : op.res ? reg.res : {};
      const err = op.err ? { rejected: false, code: coreErrCode(reg.err) } : {};
      show(op.v, { ...(op.snap ? snap() : {}), ...res, ...op.st, ...err }, op.ms ? res?.[op.ms] : undefined);
    },
    enable: (op) => { if ($(op.id)) $(op.id).disabled = false; },
    val: (op) => String($(op.id)?.value ?? ''),
    chk: (op) => !!$(op.id)?.checked,
    setv: (op) => { $(op.id).value = op.v; },
    call: async (op, reg) => {
      if (!Object.hasOwn(calls, op.m)) throw bad('protocol-error', `unknown playground call ${op.m}`);
      // Diagnostic text (tamper messages) stays host-side: the renderer only ever sees verdicts and codes.
      const { readback, revision, notesA, notesB, message, ...res } = (await calls[op.m](op)) ?? {};
      [reg.res, reg.by[op.m], reg.rb] = [res, res, `${readback} (rev ${revision})`];
      return { stale: !!res.stale, cancelled: !!res.cancelled, sealed: ctrl.sealEnabled, env: !!res.sealedEnv };
    },
    notes: (op) => refresh(op.st ?? null),
    readback: (_, reg) => { $('p4-readback').textContent = reg.rb; },
    note: (op) => {
      const n = Object.hasOwn(notes, op.w) ? notes[op.w][Number(op.i)] : undefined;
      return n ? { pk: n.pk, body: n.body } : null;
    },
    time: () => new Date().toLocaleTimeString(),
  };
  // Every op failure is fed back so the script restores the buttons it made busy before rethrowing the original.
  ui.act = (a, x = null, y = null) => runPlan('act', { a, x, y }, ops, { by: {} }, null, true);
  ui.onAct = async (act, _el, ev) => {
    if (ev?.type === 'submit') ev.preventDefault();
    banner('', true);
    const [a, x = null, y = null] = String(act).split(':');
    try { await ui.act(a, x, y); } catch (e) { banner(errText(e), false); }
  };
  ui.show = show;
  return ui;
}

export async function initBrowserPlayground() {
  const $ = (id) => document.getElementById(id);
  const fail = (err) => applyView({
    t: { 'boot-status': 'Error', 'error-banner': `Boot failed: ${errText(err)}`, 'pg-main': '' },
    c: { 'boot-status': 'pill pill-error' }, h: { 'error-banner': false },
  }, $);
  let ctrl = null;
  try {
    const r = await fetch('./playground_manifest.json'), url = (f) => new URL(`./${f}.wasm`, import.meta.url).href;
    if (!r.ok) throw new Error(`Failed to fetch playground_manifest.json (${r.status})`);
    ctrl = new PlaygroundController({
      manifest: await r.json(), preferOpfsWorker: true, coreWasmUrl: url('playground_core'),
      codecWasmUrl: url('web_codec'), fullWasmUrl: url('profile_full'), sealWasmUrl: url('profile_seal'),
    });
    // SHA-256 verify the core and manifest first; only then verify and instantiate the codec, before any rendering.
    await ctrl._ensureCoreWasm();
    const { manifest } = ctrl;
    if (!manifest) throw bad('integrity-error', 'playground_manifest.json failed schema validation');
    await ctrl._ensureCodecWasm();
    const ui = makeUi(ctrl, manifest);
    applyView(playgroundView('layout'), $, ui.onAct);
    ui.show('wasm', manifest.modules.profile_full);
    await ui.act('boot');
    return ctrl;
  } catch (err) {
    await ctrl?.dispose().catch(() => {});
    fail(err);
    return null;
  }
}

/** Auto-boot promise when loaded by the `index.html` shell (its static #pg-top/#pg-main mount slots), else null. */
export const autoBoot = typeof document !== 'undefined' && document.getElementById('pg-top')
  && document.getElementById('pg-main') ? initBrowserPlayground() : null;

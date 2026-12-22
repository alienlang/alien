/**
 * AlienDB Mobile Interactive Browser Playground Application (thin Wasm32 + DOM/Worker/OPFS glue).
 * Pure logic (catalog generation, 32-dim embeddings, ADMC frames, manifest validation, scorecard
 * bars, text validation, formatters, PK lane recovery, sync state, medians, and every UI text/class/state
 * patch and render tree) runs in `playground_core.wasm`; this file only moves bytes and applies patches.
 */

import { AlienDBMobile, AlienDBError, checkPlatformSupport } from './index.mjs';
import { AlienDBWorkerHost } from './worker.mjs';

export const VEC_DIM = 32, SYNC_GROUP_ID = 888n, SEAL_GROUP_ID = 42n, DEFAULT_OPFS_BOOT_TIMEOUT_MS = 8000;
export const PLAYGROUND_CATALOG_DB = 'aliendb_playground_v1_catalog';
export const PLAYGROUND_REP_A_DB = 'aliendb_playground_v1_rep_a';
export const PLAYGROUND_REP_B_DB = 'aliendb_playground_v1_rep_b';
export const PLAYGROUND_SEALED_DB = 'aliendb_playground_v1_sealed_ephemeral';
export const NOTE_TITLE_MAX_BYTES = 256, NOTE_BODY_MAX_BYTES = 512, SEAL_SECRET_MAX_BYTES = 512;

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { fatal: true, ignoreBOM: true });
const IN_MEMORY_ENV = Object.freeze({
  navigator: Object.freeze({ storage: Object.freeze({ persist: async () => false }) }),
});

// Zero-Import Pure-Alien Wasm32 Core Bridge (`playground_core.wasm`)
const CORE_ABI_VERSION = 2, NOTES_CHUNK = 100, CORE_IN_CAP = 131072, CORE_OUT_CAP = 262144, MEDIAN_MAX_N = 4096;
const SPAN_MAX = 16 * 1024 * 1024;
const SHA256_RE = /^[0-9a-f]{64}$/;
const CORE_FNS = [
  'alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free', 'pg_version', 'pg_catalog_doc_batch',
  'pg_embed_text32', 'pg_embed_acc_chunk', 'pg_embed_acc_finish', 'pg_make_admc_frame',
  'pg_format_bytes', 'pg_format_latency', 'pg_format_hex_preview', 'pg_validate_manifest',
  'pg_validate_text_input', 'pg_recover_pk_lane_a', 'pg_sync_next_budget', 'pg_median_f64',
  'pg_replica_seeds_json', 'pg_schema_json', 'pg_sync_status_code', 'pg_utf8_byte_len', 'pg_view_json',
];
const VIEW = Object.freeze(Object.assign(Object.create(null), {
  tel: 0, seal: 1, p1: 2, p2: 3, notes: 4, sync: 5, boot: 6, busy: 7, reset: 8, scale: 9, tamper: 10, wasm: 11,
  score: 12, layout: 13,
}));
let _core = null, _coreMeta = null;

const bad = (code, msg) => new AlienDBError(code, msg);
const isValidMeta = (m) => !!(m && typeof m === 'object' && Number.isSafeInteger(m.bytes) && m.bytes > 0
  && typeof m.sha256 === 'string' && SHA256_RE.test(m.sha256));
const safeFree = (c, p, sz) => { if (p) try { c.e.alien_wasm_free(p, sz); } catch {} };
const freeCore = (c) => { if (c) { safeFree(c, c.outPtr, CORE_OUT_CAP); safeFree(c, c.inPtr, CORE_IN_CAP); } };
const memLen = (c) => c.e.memory.buffer.byteLength;

/** Allocate a validated `[ptr, ptr + size)` span inside linear memory, failing closed on null or OOB results. */
function allocSpan(c, size) {
  if (!Number.isSafeInteger(size) || size <= 0 || size > SPAN_MAX) throw bad('bad-argument', `span ${size} B`);
  const p = Number(c.e.alien_wasm_alloc(size)) >>> 0;
  if (!p) throw bad('capacity-exceeded', 'playground_core span alloc failed');
  if (p + size > memLen(c)) throw bad('protocol-error', 'playground_core span out of bounds');
  return p;
}

/** Copy `bytes` into a validated span after checking its length against `cap` and linear memory bounds. */
function writeSpan(c, ptr, cap, bytes) {
  if (bytes.byteLength > cap) throw bad('bad-argument', `input exceeds ${cap} B`);
  if (ptr + bytes.byteLength > memLen(c)) throw bad('protocol-error', 'playground_core input span out of bounds');
  new Uint8Array(c.e.memory.buffer, ptr, bytes.byteLength).set(bytes);
  return bytes.byteLength;
}

/** Decode `n` UTF-8 bytes produced by the core at `ptr`, validating `n` against `cap` and memory bounds. */
function readSpan(c, ptr, n, cap) {
  if (!Number.isInteger(n) || n < 0 || n > cap || ptr + n > memLen(c)) {
    throw bad('protocol-error', `playground_core invalid output length ${n}`);
  }
  try { return n === 0 ? '' : TD.decode(new Uint8Array(c.e.memory.buffer, ptr, n)); } catch {
    throw bad('protocol-error', 'playground_core emitted invalid UTF-8');
  }
}

function instantiateCoreMod(mod) {
  if (WebAssembly.Module.imports(mod).length !== 0) {
    throw bad('unsupported-platform', 'playground_core.wasm must have 0 host imports');
  }
  const e = new WebAssembly.Instance(mod, {}).exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw bad('unsupported-platform', 'playground_core.wasm: no memory');
  for (const sym of CORE_FNS) {
    if (!Object.hasOwn(e, sym) || typeof e[sym] !== 'function') {
      throw bad('unsupported-platform', `playground_core.wasm missing export ${sym}`);
    }
  }
  const rc = e.alien_lib_init(), abi = e.pg_version();
  if (rc !== 0 && rc !== 0n) throw bad('unsupported-platform', `playground_core init failed: ${rc}`);
  if (abi !== CORE_ABI_VERSION) {
    throw bad('unsupported-platform', `playground_core ABI v${abi}, need v${CORE_ABI_VERSION}`);
  }
  const c = { mod, e, inPtr: 0, outPtr: 0 };
  try {
    c.inPtr = allocSpan(c, CORE_IN_CAP);
    c.outPtr = allocSpan(c, CORE_OUT_CAP);
  } catch (err) {
    safeFree(c, c.inPtr, CORE_IN_CAP);
    throw err;
  }
  return c;
}

/** Initialize the singleton `playground_core.wasm` runtime from bytes or a compiled Module. */
export function initPlaygroundCore(wasmSource, verifiedMeta = null) {
  const prev = _core;
  if (wasmSource === null) {
    _core = _coreMeta = null;
    freeCore(prev);
    return false;
  }
  const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
  _core = instantiateCoreMod(mod);
  _coreMeta = isValidMeta(verifiedMeta) ? { bytes: verifiedMeta.bytes, sha256: verifiedMeta.sha256 } : null;
  freeCore(prev);
  loadSchemas();
  return true;
}

export const hasPlaygroundCore = () => _core !== null;

/** Read the sibling bundle `playground_core.wasm` under Node (always SHA-256 verified by the caller before use). */
function readSiblingCoreNode() {
  const proc = globalThis.process;
  if (typeof proc?.getBuiltinModule !== 'function') return null;
  const fs = proc.getBuiltinModule('node:fs'), path = proc.getBuiltinModule('node:path');
  const dir = path.dirname(proc.getBuiltinModule('node:url').fileURLToPath(import.meta.url));
  const wasmPath = path.join(dir, 'playground_core.wasm');
  return fs.existsSync(wasmPath) ? new Uint8Array(fs.readFileSync(wasmPath)) : null;
}

function getCore() {
  if (!_core) throw bad('invalid-state', 'playground_core.wasm is not initialized');
  return _core;
}

function coreRun(fn) {
  const c = getCore();
  try { return fn(c); } catch (err) {
    if (!(err instanceof WebAssembly.RuntimeError)) throw err;
    _core = null;
    try { _core = instantiateCoreMod(c.mod); } catch { _core = _coreMeta = null; }
    throw new AlienDBError('unknown-outcome', `playground_core wasm trapped: ${err.message}`, 0, { trapped: true });
  }
}

const coreWriteIn = (c, b) => writeSpan(c, c.inPtr, CORE_IN_CAP, b);
const coreReadOut = (c, n) => readSpan(c, c.outPtr, n, CORE_OUT_CAP);
const wipeScratch = (c, inLen = 0, outLen = 0) => {
  if (inLen > 0) new Uint8Array(c.e.memory.buffer, c.inPtr, Math.min(inLen, CORE_IN_CAP)).fill(0);
  if (outLen > 0) new Uint8Array(c.e.memory.buffer, c.outPtr, Math.min(outLen, CORE_OUT_CAP)).fill(0);
};
const coreStr = (fn, cap, ...args) => coreRun((c) => coreReadOut(c, c.e[fn](...args, c.outPtr, cap)));
const coreJsonIn = (value) => {
  let raw;
  try { raw = JSON.stringify(value); } catch { return null; }
  const b = TE.encode(raw);
  return b.byteLength > CORE_IN_CAP ? null : b;
};

async function sha256Hex(bytes) {
  const subtle = globalThis.crypto?.subtle;
  if (subtle && typeof subtle.digest === 'function') {
    const d = new Uint8Array(await subtle.digest('SHA-256', bytes));
    return Array.from(d, (b) => b.toString(16).padStart(2, '0')).join('');
  }
  const cryptoMod = globalThis.process?.getBuiltinModule?.('node:crypto');
  if (cryptoMod && typeof cryptoMod.createHash === 'function') {
    return cryptoMod.createHash('sha256').update(bytes).digest('hex');
  }
  return null;
}

/** Snapshot bytes (TOCTOU-immune) and verify fail-closed against manifest length and SHA-256 before compiling. */
export async function verifyWasmIntegrity(bytes, expectedMeta, label) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength < 8) throw bad('integrity-error', `${label}: invalid Wasm`);
  if (!isValidMeta(expectedMeta)) throw bad('integrity-error', `${label}: missing or malformed integrity metadata`);
  const owned = new Uint8Array(bytes);
  if (owned.byteLength !== expectedMeta.bytes) {
    const got = owned.byteLength;
    throw bad('integrity-error', `${label}: byte length mismatch (got ${got}, expected ${expectedMeta.bytes})`);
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
export async function ensurePlaygroundCoreLoaded(opts = {}) {
  const { bytes = null, url = null, expectedMeta = null, verifyIntegrity = true } = opts;
  let raw = bytes ? new Uint8Array(bytes) : null;
  if (verifyIntegrity && !isValidMeta(expectedMeta)) {
    throw bad('integrity-error', 'playground_core.wasm: missing or malformed manifest metadata');
  }
  if (_core && !raw && !url) {
    if (!verifyIntegrity || sameMeta(_coreMeta, expectedMeta)) return true;
    throw bad('integrity-error', 'playground_core.wasm: loaded module does not match expected manifest integrity');
  }
  if (!raw && url) raw = await fetchBytes(url, 'playground_core.wasm');
  raw ??= readSiblingCoreNode();
  if (!raw) throw bad('invalid-state', 'playground_core.wasm bytes or URL not provided');
  if (!verifyIntegrity) return initPlaygroundCore(raw, null);
  const verified = await verifyWasmIntegrity(raw, expectedMeta, 'playground_core.wasm');
  if (_core && sameMeta(_coreMeta, verified)) return true;
  return initPlaygroundCore(verified.owned, verified);
}

export function utf8ByteLength(text) {
  const b = TE.encode(String(text ?? ''));
  let total = 0, off = 0;
  while (off < b.byteLength) {
    let end = Math.min(off + CORE_IN_CAP, b.byteLength);
    if (end < b.byteLength) while (end > off && (b[end] & 0xc0) === 0x80) end--;
    const chunk = b.subarray(off, end);
    const rc = coreRun((c) => c.e.pg_utf8_byte_len(c.inPtr, coreWriteIn(c, chunk)));
    if (rc < 0) throw bad('bad-argument', 'invalid UTF-8 byte sequence');
    total += rc;
    off = end;
  }
  return total;
}

export function validateManifest(manifest) {
  const b = manifest && typeof manifest === 'object' ? coreJsonIn(manifest) : null;
  if (!b) return null;
  return coreRun((c) => c.e.pg_validate_manifest(c.inPtr, coreWriteIn(c, b))) === 1 ? manifest : null;
}

function decodeCatalogBatch(c, n, docs, produced) {
  const dv = new DataView(c.e.memory.buffer, c.outPtr, n), u8 = new Uint8Array(c.e.memory.buffer, c.outPtr, n);
  const batch = dv.getUint32(0, true), str = (o, l) => TD.decode(u8.subarray(o, o + l));
  let off = 4;
  for (let i = 0; i < batch; i++) {
    if (off + 14 > n) throw bad('protocol-error', 'pg_catalog_doc_batch truncated record');
    const idx = dv.getUint32(off, true), pop = dv.getUint32(off + 4, true);
    const tl = dv.getUint16(off + 8, true), cl = dv.getUint16(off + 10, true), sl = dv.getUint16(off + 12, true);
    off += 14;
    if (off + tl + cl + sl > n) throw bad('protocol-error', 'pg_catalog_doc_batch truncated strings');
    const title = str(off, tl), category = str(off + tl, cl), summary = str(off + tl + cl, sl);
    off += tl + cl + sl;
    docs[produced++] = { pk: BigInt(idx + 1), title, category, summary, popularity: BigInt(pop) };
  }
  return produced;
}

function generateCatalogSlice(startIdx, count) {
  const docs = new Array(count);
  let produced = 0;
  while (produced < count) {
    const req = Math.min(count - produced, 10000), before = produced;
    produced = coreRun((c) => {
      const n = c.e.pg_catalog_doc_batch(startIdx + produced, req, c.outPtr, CORE_OUT_CAP);
      if (n < 4 || n > CORE_OUT_CAP) throw bad('protocol-error', `pg_catalog_doc_batch failed (${n})`);
      return decodeCatalogBatch(c, n, docs, produced);
    });
    if (produced === before) throw bad('protocol-error', 'pg_catalog_doc_batch made no progress');
  }
  return docs;
}

export const generateCatalogDocs = (count) => {
  const n = Math.max(0, Number(count || 0) | 0);
  return n === 0 ? [] : generateCatalogSlice(0, n);
};

const readVec32 = (c) => Array.from(new Float64Array(c.e.memory.buffer, c.outPtr, VEC_DIM));

export function embedText32(text) {
  const b = TE.encode(String(text || '').toLowerCase());
  return coreRun((c) => {
    if (b.byteLength <= CORE_IN_CAP) {
      const rc = c.e.pg_embed_text32(c.inPtr, coreWriteIn(c, b), c.outPtr, 256);
      if (rc !== 256) throw bad('protocol-error', `pg_embed_text32 failed (${rc})`);
      return readVec32(c);
    }
    const accPtr = c.outPtr + 256;
    new Uint8Array(c.e.memory.buffer, accPtr, 276).fill(0);
    for (let off = 0; off < b.byteLength; off += CORE_IN_CAP) {
      const chunk = b.subarray(off, Math.min(off + CORE_IN_CAP, b.byteLength));
      if (c.e.pg_embed_acc_chunk(accPtr, c.inPtr, coreWriteIn(c, chunk)) !== 256) {
        throw bad('protocol-error', 'pg_embed_acc_chunk failed');
      }
    }
    const rc = c.e.pg_embed_acc_finish(accPtr, c.outPtr, 256);
    if (rc !== 256) throw bad('protocol-error', `pg_embed_acc_finish failed (${rc})`);
    return readVec32(c);
  });
}

export function makeSampleAdmcFrame(groupId = SEAL_GROUP_ID, kind = 1) {
  const g = BigInt(groupId);
  if (g < 0n || g > 0xffffffffffffffffn) throw bad('bad-argument', 'groupId must be an unsigned 64-bit integer');
  const lo = Number(g & 0xffffffffn) | 0, hi = Number((g >> 32n) & 0xffffffffn) | 0;
  return coreRun((c) => {
    try {
      if (c.e.pg_make_admc_frame(lo, hi, Number(kind) | 0, c.outPtr, 68) !== 68) {
        throw bad('bad-argument', 'pg_make_admc_frame failed');
      }
      return new Uint8Array(c.e.memory.buffer, c.outPtr, 68).slice();
    } finally { wipeScratch(c, 0, 68); }
  });
}

export const formatBytes = (bytes) => coreStr('pg_format_bytes', 64, Number(bytes || 0));
export const formatLatency = (ms) => coreStr('pg_format_latency', 64, typeof ms === 'number' ? ms : NaN);

export function formatHexPreview(bytes, maxBytes = 64) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength === 0) return '--';
  const shown = Math.min(bytes.byteLength, Math.max(0, Math.min(Number(maxBytes) | 0, 32768)));
  if (shown === 0) return '--';
  return coreRun((c) => {
    let outLen = 0;
    try {
      const n = coreWriteIn(c, bytes.subarray(0, shown));
      outLen = c.e.pg_format_hex_preview(c.inPtr, n, bytes.byteLength, c.outPtr, CORE_OUT_CAP);
      return coreReadOut(c, outLen);
    } finally { wipeScratch(c, shown, outLen > 0 ? outLen : 0); }
  });
}

function validateTextInput(kind, text) {
  const s = String(text ?? '');
  let b = TE.encode(s), inLen = b.byteLength, origLen = b.byteLength;
  if (b.byteLength > CORE_IN_CAP) {
    b = TE.encode(kind === 3 ? s : s.trim());
    origLen = b.byteLength;
    inLen = b.byteLength <= CORE_IN_CAP ? b.byteLength : 0;
  }
  return coreRun((c) => {
    let outLen = 0;
    try {
      const wLen = inLen > 0 ? coreWriteIn(c, b) : 0;
      const rc = c.e.pg_validate_text_input(kind, c.inPtr, wLen, origLen, c.outPtr, CORE_OUT_CAP);
      if (rc < -1) {
        outLen = -(rc + 100);
        throw bad('invalid-input', coreReadOut(c, outLen));
      }
      if (rc < 0) throw bad('bad-argument', 'text validation failed');
      outLen = rc;
      return coreReadOut(c, rc);
    } finally { if (kind === 3) wipeScratch(c, inLen, outLen); }
  });
}

function coreMedian(arr) {
  if (!Array.isArray(arr) || arr.length === 0) return undefined;
  if (arr.length > MEDIAN_MAX_N) throw bad('bad-argument', `median sample count exceeds ${MEDIAN_MAX_N}`);
  return coreRun((c) => {
    new Float64Array(c.e.memory.buffer, c.inPtr, arr.length).set(arr);
    return c.e.pg_median_f64(c.inPtr, arr.length);
  });
}

const viewReplacer = (_, v) => (typeof v === 'bigint' ? v.toString() : v instanceof Uint8Array ? v.byteLength : v);

const wipeSpan = (c, ptr, n) => {
  if (ptr && n > 0 && ptr + n <= memLen(c)) new Uint8Array(c.e.memory.buffer, ptr, n).fill(0);
};

/** Render a core UI patch (`VIEW` kind) from JSON state; spans are validated, wiped after use, and temporary
 * spans serve states above the scratch caps. */
export function playgroundView(name, state) {
  if (!(name in VIEW)) throw bad('bad-argument', `unknown playground view ${name}`);
  const b = TE.encode(JSON.stringify(state ?? {}, viewReplacer)), need = b.byteLength * 8 + 65536;
  if (need > SPAN_MAX) throw bad('capacity-exceeded', `view state exceeds ${SPAN_MAX} B`);
  const json = coreRun((c) => {
    const small = need <= CORE_OUT_CAP, inSz = Math.max(1, b.byteLength);
    let inP = small ? c.inPtr : 0, outP = small ? c.outPtr : 0;
    try {
      inP ||= allocSpan(c, inSz);
      outP ||= allocSpan(c, need);
      return readSpan(c, outP, c.e.pg_view_json(VIEW[name], inP, writeSpan(c, inP, inSz, b), outP, need), need);
    } finally {
      wipeSpan(c, inP, b.byteLength);
      wipeSpan(c, outP, need);
      if (!small) {
        safeFree(c, outP, need);
        safeFree(c, inP, inSz);
      }
    }
  });
  return JSON.parse(json);
}

const coreReplicaSeeds = (which) => JSON.parse(coreStr('pg_replica_seeds_json', 4096, which)).map((r) => ({
  kind: 'insert', tableId: 1n, row: { pk: BigInt(r.pk), values: [BigInt(r.pk), r.title, r.body, r.author] },
}));
const bigCol = (col) => ({
  ...col, id: BigInt(col.id), ...(col.maxBytes !== undefined && { maxBytes: BigInt(col.maxBytes) }),
});
const bigTable = (t) => ({ ...t, id: BigInt(t.id), version: BigInt(t.version), columns: t.columns.map(bigCol) });
export const CATALOG_SCHEMA = [], NOTES_SYNC_SCHEMA = [], SEALED_SCHEMA = [];
const SCHEMAS = [CATALOG_SCHEMA, NOTES_SYNC_SCHEMA, SEALED_SCHEMA];

/** Refresh the exported table schemas from the freshly initialized core (static JSON owned by Alien). */
function loadSchemas() {
  SCHEMAS.forEach((arr, which) => {
    arr.splice(0, arr.length, ...JSON.parse(coreStr('pg_schema_json', 4096, which)).map(bigTable));
  });
}

// Helpers & Search Coordinator
function makeRandomKey32() {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw bad('unsupported-platform', 'crypto.getRandomValues is required for ephemeral ADME v1 seal keys');
  }
  return globalThis.crypto.getRandomValues(new Uint8Array(32));
}

function withDeadline(promise, timeoutMs, label) {
  let timer = null;
  const timeout = new Promise((_, rej) => {
    timer = setTimeout(() => rej(bad('timeout', `${label} timed out after ${timeoutMs}ms`)), timeoutMs);
  });
  return Promise.race([promise, timeout]).finally(() => { if (timer !== null) clearTimeout(timer); });
}

const nowMs = () => (typeof performance !== 'undefined' && typeof performance.now === 'function'
  ? performance.now() : Date.now());
const isNotFound = (err) => err instanceof AlienDBError && err.code === 'not-found';
const errorCodeOf = (err) => {
  if (err instanceof AlienDBError && err.code) return err.code;
  if (err && typeof err.code === 'string' && err.code) return err.code;
  return err && typeof err.name === 'string' && err.name && err.name !== 'Error' ? err.name : 'worker-error';
};

export function createSearchCoordinator(ctrl) {
  const seq = { p1: 0, p2: 0 };
  const run = async (lane, extra, call) => {
    const my = ++seq[lane], stale = () => my !== seq[lane];
    try {
      const result = await call(stale);
      return stale() || result === null ? { stale: true, seq: my, ...extra, result: null }
        : { stale: false, seq: my, ...extra, result };
    } catch (err) {
      if (stale()) return { stale: true, seq: my, ...extra, result: null };
      throw err;
    }
  };
  return {
    get p1Seq() { return seq.p1; },
    get p2Seq() { return seq.p2; },
    invalidatePanel1() { return ++seq.p1; },
    invalidatePanel2() { return ++seq.p2; },
    runBm25(query, k = 6n) { return run('p1', {}, (stale) => ctrl.searchBm25(query, k, stale)); },
    runHybrid(query, mode, k = 5n) {
      return run('p2', { mode }, (stale) => ctrl.searchVectorOrHybrid(query, mode, k, stale));
    },
  };
}

// In-Memory OPFS + Web Locks Fallback Provider (geometric buffer growth: O(1) amortized append)
const domErr = (name, msg) => Object.assign(new Error(msg), { name });
const asU8 = (b) => (b instanceof Uint8Array ? b : new Uint8Array(b.buffer, b.byteOffset ?? 0, b.byteLength));
const ensureCap = (f, need) => {
  if (need <= f.buf.byteLength) return;
  const g = new Uint8Array(Math.max(need, f.buf.byteLength ? f.buf.byteLength * 2 : 4096));
  g.set(f.buf.subarray(0, f.size), 0);
  f.buf = g;
};

function memSyncHandle(f) {
  let closed = false;
  const chk = () => { if (closed) throw new Error('sync handle closed'); };
  return {
    getSize() { chk(); return f.size; },
    read(buf, opts = {}) {
      chk();
      const at = opts.at ?? 0, v = asU8(buf);
      if (at >= f.size) return 0;
      const n = Math.min(v.byteLength, f.size - at);
      v.set(f.buf.subarray(at, at + n), 0);
      return n;
    },
    write(buf, opts = {}) {
      chk();
      const at = opts.at ?? 0, s = asU8(buf), end = at + s.byteLength;
      ensureCap(f, end);
      f.buf.set(s, at);
      if (end > f.size) f.size = end;
      return s.byteLength;
    },
    truncate(sz) {
      chk();
      if (sz < f.size) f.buf.fill(0, sz, f.size);
      else if (sz > f.size) { ensureCap(f, sz); f.buf.fill(0, f.size, sz); }
      f.size = sz;
    },
    flush() { chk(); },
    close() { if (!closed) { closed = true; f.open = false; } },
  };
}

const memFileHandle = (f) => ({
  kind: 'file', name: f.name,
  async createSyncAccessHandle() {
    if (f.open) throw domErr('NoModificationAllowedError', `sync handle locked: ${f.name}`);
    f.open = true;
    return memSyncHandle(f);
  },
});

function memDirHandle(d) {
  const child = (name, opts, kind, make) => {
    const ex = d.children.get(name);
    if (ex) {
      if (ex.kind !== kind) throw domErr('TypeMismatchError', `${name} is not a ${kind}`);
      return ex;
    }
    if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
    const c = { kind, name, ...make() };
    d.children.set(name, c);
    return c;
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
    async *entries() { for (const [k, ch] of d.children.entries()) yield [k, wrap(ch)]; },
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

// Core Playground Controller
async function paginateScanAll(db, limit, onRow) {
  let hasAfter = false, afterPk = 0n;
  while (true) {
    const page = { kind: 'pk-cursor', hasAfter, afterPk, limit };
    const res = await db.query({ tableId: 1n, access: { kind: 'scan' }, page });
    if (!res.rows || res.rows.length === 0) break;
    for (const r of res.rows) onRow(r);
    if (!res.hasMore) break;
    const lastPk = res.rows[res.rows.length - 1].pk;
    const nextAfter = typeof res.nextPk === 'bigint' && res.nextPk >= lastPk ? res.nextPk : lastPk;
    if (hasAfter && nextAfter <= afterPk) break;
    hasAfter = true;
    afterPk = nextAfter;
  }
}

const docOps = (docs) => docs.map((d) => ({
  kind: 'insert', tableId: 1n, row: { pk: d.pk, values: [d.pk, d.title, d.category, d.summary, d.popularity] },
}));
const noteOf = (r) => ({ pk: r.pk, title: r.values[1], body: r.values[2], author: r.values[3] });
const sameNote = (a, b) => a.pk === b.pk && a.title === b.title && a.body === b.body && a.author === b.author;
const HOST_BUFS = { reqBufBytes: 4 * 1024 * 1024, respBufBytes: 2 * 1024 * 1024 };
const memHost = (mem, fullMod) => new AlienDBWorkerHost({
  storage: mem.storage, locks: mem.locks, wasmModules: { full: fullMod }, ...HOST_BUFS,
});
const vecSearch = (db, vector, k, extra = {}) => db.vectorSearch({
  structId: 100n, vector, k, efSearch: 32n, exact: false, ...extra,
});
const bm25Search = (db, query, k) => db.search({ tableId: 1n, query, k, allPrefix: true });

export class PlaygroundController {
  constructor(o = {}) {
    Object.assign(this, {
      _rawManifest: o.manifest ?? null, manifest: hasPlaygroundCore() ? validateManifest(o.manifest ?? null) : null,
      _coreWasmBytes: o.coreWasmBytes ?? null, _coreWasmUrl: o.coreWasmUrl ?? null,
      _fullWasmBytes: o.fullWasmBytes ?? null, _fullWasmMod: null, _fullWasmUrl: o.fullWasmUrl ?? null,
      _loadSealWasm: o.loadSealWasm ?? null, _sealWasmUrl: o.sealWasmUrl ?? null,
      _preferOpfsWorker: o.preferOpfsWorker ?? false, _opfsTimeoutMs: o.opfsTimeoutMs ?? DEFAULT_OPFS_BOOT_TIMEOUT_MS,
      _customWorkerEnv: o.workerEnv ?? null, _customWorkerUrl: o.workerUrl ?? null,
      _inMemoryProvider: o.inMemoryProvider ?? null, _verifyIntegrity: o.verifyIntegrity !== false,
      storageMode: 'Initializing', isOpfs: false, fallbackReason: null, fallbackMessage: null,
      host: null, _workerEnv: null, _workerUrl: null, catalogDb: null, repA: null, repB: null,
      docCount: 0, vecCount: 0, _catalogGen: 0, _scalePromise: null, _scaleTarget: 0,
      nextNotePkA: 100n, nextNotePkB: 101n, syncPassSeq: 1n, syncClockMs: 5000n,
      _p3Queue: Promise.resolve(), _p3MutationGen: 0, _activeSyncPromise: null, _activeSyncGen: -1,
      _syncActive: false, _syncDirty: false, _pausedPassId: null,
      _sealQueue: Promise.resolve(), _sealLoadPromise: null, _sealWasmBytes: null, _sealWasmMod: null,
      _sealHost: null, sealedDb: null, sealEnabled: false, sealLoadedBytes: 0, sealGzipBytes: 0,
      _sealCfg: null, _lastSealedEnv: null, _sealRev: 1n,
      timings: { bootMs: null, bm25Ms: null, vecMs: null, rrfMs: null, syncMs: null, sealMs: null },
    });
  }

  _enqueue(key, fn) {
    const nxt = this[key].then(fn, fn);
    this[key] = nxt.catch(() => {});
    return nxt;
  }

  _wipeSealKeys() {
    if (!this._sealCfg) return;
    for (const k of ['dbId', 'dekAtRest', 'dekSync']) this._sealCfg[k]?.fill?.(0);
    this._sealCfg = null;
  }

  _transportOpts(extra = {}) {
    if (!this.isOpfs) return { host: this.host, env: IN_MEMORY_ENV, ...extra };
    const wasm = { wasmBytes: this._fullWasmBytes, wasmUrl: this._fullWasmUrl };
    return { workerUrl: this._workerUrl, env: this._workerEnv, ...wasm, ...extra };
  }

  async _ensureCoreWasm() {
    await ensurePlaygroundCoreLoaded({
      bytes: this._coreWasmBytes, url: this._coreWasmUrl,
      expectedMeta: this._rawManifest?.modules?.playground_core ?? null, verifyIntegrity: this._verifyIntegrity,
    });
    if (!this.manifest && this._rawManifest) this.manifest = validateManifest(this._rawManifest);
  }

  async _verifiedOwned(bytes, key, label) {
    if (!this._verifyIntegrity) return new Uint8Array(bytes);
    return (await verifyWasmIntegrity(bytes, this.manifest?.modules?.[key] ?? null, label)).owned;
  }

  async _ensureFullWasmBytes() {
    let bytes = this._fullWasmBytes;
    if (!bytes) {
      if (!this._fullWasmUrl) throw bad('bad-argument', 'profile_full.wasm bytes or URL not provided');
      bytes = await fetchBytes(this._fullWasmUrl, 'profile_full.wasm');
    }
    return (this._fullWasmBytes = await this._verifiedOwned(bytes, 'profile_full', 'profile_full.wasm'));
  }

  async _compileFullWasmAsync() {
    if (!this._fullWasmMod) this._fullWasmMod = await WebAssembly.compile(await this._ensureFullWasmBytes());
    return this._fullWasmMod;
  }

  async _closeMainHandles() {
    const dbs = [this.repA, this.repB, this.catalogDb];
    this.repA = this.repB = this.catalogDb = null;
    for (const db of dbs) if (db && !db.closed) try { await db.close(); } catch {}
  }

  _canTryOpfsWorker() {
    if (!this._preferOpfsWorker) return false;
    const env = this._customWorkerEnv ?? globalThis;
    if (typeof env.Worker !== 'function' || env.isSecureContext !== true) return false;
    const sup = checkPlatformSupport(env);
    if (!sup.details.wasmTailCalls || !sup.details.webLocks) return false;
    if (typeof env.navigator?.storage?.getDirectory !== 'function') return false;
    this._workerUrl = this._customWorkerUrl ?? new URL('./worker.mjs', import.meta.url).href;
    this._workerEnv = sup.supported ? env : {
      isSecureContext: true, WebAssembly: env.WebAssembly, Worker: env.Worker, navigator: env.navigator,
      FileSystemSyncAccessHandle: true,
    };
    return true;
  }

  async _openFull(name, extra = {}) {
    return await AlienDBMobile.open({ name, profile: 'full', ...this._transportOpts(), ...extra });
  }

  async _createFull(name, tables, durabilityMode, heapMiB, extra = {}) {
    const heapBudget = BigInt(heapMiB) * 1024n * 1024n;
    const opts = { name, tables, durabilityMode, heapBudget, profile: 'full' };
    await AlienDBMobile.create({ ...opts, ...this._transportOpts(), ...extra });
  }

  async _openOrSeedCatalog(initialDocs, initialVecDocs) {
    let created = false;
    try { this.catalogDb = await this._openFull(PLAYGROUND_CATALOG_DB); } catch (err) {
      if (!isNotFound(err)) throw err;
      await this._createFull(PLAYGROUND_CATALOG_DB, CATALOG_SCHEMA, 'normal', 16);
      this.catalogDb = await this._openFull(PLAYGROUND_CATALOG_DB);
      created = true;
    }
    const db = this.catalogDb;
    await db.maintain([10n, 1n, 1n, [[1n, 3.0], [2n, 1.5], [3n, 1.0]], true, 4n, true]);
    await db.maintain([20n, 100n, 2n, BigInt(VEC_DIM), 8388608n, 1n]);
    let vecDocs = [];
    if (created) {
      const docs = generateCatalogDocs(initialDocs);
      for (let i = 0; i < docs.length; i += 200) await db.write(docOps(docs.slice(i, i + 200)));
      this.docCount = docs.length;
      vecDocs = docs.slice(0, Math.min(initialVecDocs, docs.length));
    } else {
      let total = 0;
      await paginateScanAll(db, 512n, (r) => {
        total++;
        if (vecDocs.length < initialVecDocs) {
          vecDocs.push({ pk: r.pk, title: r.values[1], category: r.values[2], summary: r.values[3] });
        }
      });
      this.docCount = total;
    }
    await db.maintain([11n, 1n]);
    for (let i = 0; i < vecDocs.length; i++) {
      const d = vecDocs[i], vec = embedText32(`${d.title} ${d.category} ${d.summary}`);
      await db.maintain([21n, 100n, d.pk, vec, BigInt(i + 1), 0n]);
    }
    await db.maintain([23n, 100n]);
    this.vecCount = vecDocs.length;
  }

  async _openOrSeedReplica(name, replicaId, isCreator, seedRows, seedTimeMs) {
    try { return await this._openFull(name); } catch (err) { if (!isNotFound(err)) throw err; }
    await this._createFull(name, NOTES_SYNC_SCHEMA, 'normal', 8, { replicaId });
    const db = await this._openFull(name);
    if (isCreator) await db.syncCreateGroup(SYNC_GROUP_ID);
    else await db.syncJoin(SYNC_GROUP_ID);
    await db.write(seedRows, { physicalTimeMs: seedTimeMs });
    return db;
  }

  async _recoverReplicaPkCounters() {
    const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
    let maxPk = 98n;
    for (const n of [...notesA, ...notesB]) if (n.pk > maxPk) maxPk = n.pk;
    const nextA = coreRun((c) => c.e.pg_recover_pk_lane_a(maxPk));
    if (nextA < 0n) throw bad('capacity-exceeded', 'replica note PK lane exhausted');
    this.nextNotePkA = nextA;
    this.nextNotePkB = nextA + 1n;
  }

  async _initSyncReplicas() {
    this.repA = await this._openOrSeedReplica(PLAYGROUND_REP_A_DB, 101n, true, coreReplicaSeeds(0), 1000n);
    this.repB = await this._openOrSeedReplica(PLAYGROUND_REP_B_DB, 202n, false, coreReplicaSeeds(1), 1005n);
    this._pausedPassId = null;
    await this._recoverReplicaPkCounters();
  }

  async _bootWithBackend(useOpfs, opts) {
    this.isOpfs = useOpfs;
    const mem = useOpfs ? null : this._inMemoryProvider ?? createInMemoryOpfsProvider();
    this.host = mem ? memHost(mem, await this._compileFullWasmAsync()) : null;
    this.storageMode = useOpfs ? 'OPFS SyncAccessHandle' : 'In-Memory Fallback';
    await this._openOrSeedCatalog(opts.initialDocs, opts.initialVecDocs);
    await this._initSyncReplicas();
  }

  async boot({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    const t0 = nowMs(), opts = { initialDocs, initialVecDocs };
    this.fallbackReason = this.fallbackMessage = null;
    await this._ensureCoreWasm();
    await this._ensureFullWasmBytes();
    if (this._canTryOpfsWorker()) {
      const opfsBoot = this._bootWithBackend(true, opts);
      try { await withDeadline(opfsBoot, this._opfsTimeoutMs, 'OPFS Worker boot'); } catch (err) {
        this.fallbackReason = errorCodeOf(err);
        this.fallbackMessage = err instanceof Error ? err.message : String(err);
        await this._closeMainHandles();
        AlienDBMobile.disposeSharedWorker();
        this.isOpfs = false;
        this.host = null;
        await this._bootWithBackend(false, opts);
      }
    } else {
      if (this._preferOpfsWorker) {
        this.fallbackReason = 'opfs-unavailable';
        this.fallbackMessage = 'OPFS SyncAccessHandle or Web Locks unavailable in this context';
      }
      await this._bootWithBackend(false, opts);
    }
    this.timings.bootMs = nowMs() - t0;
    const { storageMode, isOpfs, fallbackReason, fallbackMessage, docCount, vecCount } = this;
    return { storageMode, isOpfs, fallbackReason, fallbackMessage, docCount, vecCount, bootMs: this.timings.bootMs };
  }

  async resetPlayground({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    return await this._enqueue('_p3Queue', async () => {
      this._catalogGen++;
      if (this._scalePromise) try { await this._scalePromise; } catch {}
      await this.toggleSeal(false);
      await this._closeMainHandles();
      this._pausedPassId = null;
      this._syncDirty = false;
      this._p3MutationGen++;
      for (const name of [PLAYGROUND_CATALOG_DB, PLAYGROUND_REP_A_DB, PLAYGROUND_REP_B_DB]) {
        await AlienDBMobile.destroy(name, this._transportOpts()).catch((err) => { if (!isNotFound(err)) throw err; });
      }
      const t0 = nowMs();
      await this._openOrSeedCatalog(initialDocs, initialVecDocs);
      await this._initSyncReplicas();
      const { storageMode, isOpfs, docCount, vecCount } = this;
      return { storageMode, isOpfs, docCount, vecCount, resetMs: nowMs() - t0 };
    });
  }

  async _scaleRun(db, myGen, targetCount, onProgress, t0) {
    const done = (cancelled) => ({ docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled });
    const live = () => this._catalogGen === myGen && db && !db.closed;
    let sinceFlush = 0;
    for (let i = this.docCount; i < targetCount; i += 250) {
      if (!live()) return done(true);
      const batchLen = Math.min(250, targetCount - i);
      await db.write(docOps(generateCatalogSlice(i, batchLen)));
      if (!live()) return done(true);
      this.docCount = i + batchLen;
      sinceFlush += batchLen;
      if (sinceFlush >= 1000) {
        await db.maintain([11n, 1n]);
        sinceFlush = 0;
      }
      if (typeof onProgress === 'function' && this._catalogGen === myGen) onProgress(this.docCount, targetCount);
    }
    if (sinceFlush > 0 && live()) await db.maintain([11n, 1n]);
    return done(this._catalogGen !== myGen);
  }

  async scaleCorpusTo(targetCount = 10000, onProgress = null) {
    if (this._scalePromise) {
      if (this._scaleTarget >= targetCount) return await this._scalePromise;
      await this._scalePromise;
    }
    if (this.docCount >= targetCount) return { docCount: this.docCount, elapsedMs: 0, cancelled: false };
    const run = this._scaleRun(this.catalogDb, this._catalogGen, targetCount, onProgress, nowMs());
    this._scalePromise = run;
    this._scaleTarget = targetCount;
    try { return await run; } finally {
      if (this._scalePromise === run) {
        this._scalePromise = null;
        this._scaleTarget = 0;
      }
    }
  }

  async _hydrateHits(rawHits, isStale, withPop) {
    const hits = [];
    for (const h of rawHits) {
      const row = await this.catalogDb.get(1n, h.pk);
      if (isStale && isStale()) return null;
      if (!row) continue;
      const hit = { pk: h.pk, score: h.score, title: row.values[1], category: row.values[2], summary: row.values[3] };
      if (withPop) hit.popularity = row.values[4];
      hits.push(hit);
    }
    return isStale && isStale() ? null : hits;
  }

  async searchBm25(query, k = 6n, isStale = null) {
    const clean = String(query || '').trim();
    if (!clean) return { query: '', hits: [], totalReturned: 0, latencyMs: 0 };
    const t0 = nowMs(), res = await bm25Search(this.catalogDb, clean, BigInt(k));
    if (isStale && isStale()) return null;
    const latencyMs = nowMs() - t0, hits = await this._hydrateHits(res.hits, isStale, true);
    if (hits === null) return null;
    this.timings.bm25Ms = latencyMs;
    return { query: clean, hits, totalReturned: res.hits.length, latencyMs };
  }

  async searchVectorOrHybrid(query, mode = 'hybrid', k = 5n, isStale = null) {
    const clean = String(query || '').trim(), kBig = BigInt(k), t0 = nowMs(), db = this.catalogDb;
    let rawHits = [];
    if (mode === 'bm25') {
      if (clean) rawHits = (await bm25Search(db, clean, kBig)).hits;
    } else if (mode === 'vector') {
      rawHits = await vecSearch(db, embedText32(clean), kBig);
    } else {
      const qVec = embedText32(clean), bm25 = clean ? await bm25Search(db, clean, 20n) : { hits: [] };
      if (isStale && isStale()) return null;
      rawHits = await vecSearch(db, qVec, kBig, { bm25Pks: bm25.hits.map((h) => h.pk), rrfK: 60.0 });
    }
    if (isStale && isStale()) return null;
    const latencyMs = nowMs() - t0, hits = await this._hydrateHits(rawHits, isStale, false);
    if (hits === null) return null;
    this.timings[mode === 'vector' ? 'vecMs' : mode === 'hybrid' ? 'rrfMs' : 'bm25Ms'] = latencyMs;
    return { mode, query: clean, hits, latencyMs };
  }

  async listReplicaNotes(which) {
    const all = [];
    await paginateScanAll(which === 'A' ? this.repA : this.repB, 64n, (r) => all.push(noteOf(r)));
    return all;
  }

  _markP3Mutation() {
    this._p3MutationGen++;
    if (this._syncActive) this._syncDirty = true;
  }

  async addReplicaNote(which, title, body) {
    const cleanTitle = validateTextInput(0, title), cleanBody = validateTextInput(1, body);
    return await this._enqueue('_p3Queue', async () => {
      const db = which === 'A' ? this.repA : this.repB, pk = which === 'A' ? this.nextNotePkA : this.nextNotePkB;
      this.syncClockMs += 10n;
      const row = { pk, values: [pk, cleanTitle, cleanBody, `Replica ${which}`] };
      await db.write([{ kind: 'insert', tableId: 1n, row }], { physicalTimeMs: this.syncClockMs });
      if (which === 'A') this.nextNotePkA += 2n;
      else this.nextNotePkB += 2n;
      this._markP3Mutation();
      return { pk, notes: await this.listReplicaNotes(which) };
    });
  }

  async editReplicaNote(which, pk, newBody) {
    const cleanBody = validateTextInput(2, newBody);
    return await this._enqueue('_p3Queue', async () => {
      const db = which === 'A' ? this.repA : this.repB;
      this.syncClockMs += 10n;
      const patches = [[2n, cleanBody], [3n, `Replica ${which} (edited)`]];
      await db.write([{ kind: 'update', tableId: 1n, pk: BigInt(pk), patches }], { physicalTimeMs: this.syncClockMs });
      this._markP3Mutation();
      return await this.listReplicaNotes(which);
    });
  }

  async _syncStep(db, role, peerId, wire) {
    this.syncClockMs += 5n;
    return await db.syncStep({ role, peerId, wire, physicalTimeMs: this.syncClockMs, maxRespRows: 256n });
  }

  async _runSingleSyncPass(maxRounds, roundBudget) {
    const passId = this._pausedPassId ?? this.syncPassSeq++;
    let wireBytes = 0, rounds = 0;
    const nextBudget = () => BigInt(coreRun((c) => c.e.pg_sync_next_budget(Number(roundBudget), maxRounds, rounds)));
    let stepA = await this.repA.syncPass('repB', passId, nextBudget());
    while (rounds < maxRounds) {
      if (stepA.kind === 1n && stepA.wire instanceof Uint8Array && stepA.wire.byteLength > 0) {
        wireBytes += stepA.wire.byteLength;
        const respB = await this._syncStep(this.repB, 0n, 'repA', stepA.wire);
        if (!(respB.responseWire instanceof Uint8Array)) break;
        wireBytes += respB.responseWire.byteLength;
        stepA = await this._syncStep(this.repA, 1n, 'repB', respB.responseWire);
        rounds++;
      } else if (stepA.kind === 3n) {
        stepA = await this.repA.syncPass('repB', passId, nextBudget());
      } else break;
    }
    const paused = stepA.kind === 3n || (stepA.kind === 1n && rounds >= maxRounds);
    this._pausedPassId = paused ? passId : null;
    return { passId, stepA, paused, rounds, wireBytes };
  }

  async _syncLocked(maxRounds, roundBudget) {
    const t0 = nowMs();
    let totalWire = 0, totalRounds = 0, lastPass = null, passes = 0;
    this._syncActive = true;
    try {
      do {
        this._syncDirty = false;
        lastPass = await this._runSingleSyncPass(maxRounds, roundBudget);
        totalWire += lastPass.wireBytes;
        totalRounds += lastPass.rounds;
        passes++;
      } while (!lastPass.paused && this._syncDirty && passes < 4);
    } finally { this._syncActive = false; }
    const latencyMs = nowMs() - t0;
    this.timings.syncMs = latencyMs;
    const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
    const rowsEq = notesA.length === notesB.length && notesA.every((a, i) => sameNote(a, notesB[i]));
    const kind = Number(lastPass.stepA.kind);
    const code = coreRun((c) => c.e.pg_sync_status_code(lastPass.paused ? 1 : 0, kind, rowsEq ? 1 : 0));
    return {
      status: ['diverged', 'converged', 'paused'][code], converged: code === 1, paused: code === 2,
      passId: lastPass.passId, rounds: totalRounds, wireBytes: totalWire, latencyMs, notesA, notesB,
    };
  }

  async syncReplicas({ maxRounds = 128, roundBudget = 16n } = {}) {
    if (this._activeSyncPromise && this._activeSyncGen === this._p3MutationGen) return await this._activeSyncPromise;
    const startGen = this._p3MutationGen;
    const p = this._enqueue('_p3Queue', () => this._syncLocked(maxRounds, roundBudget));
    this._activeSyncPromise = p;
    this._activeSyncGen = startGen;
    try { return await p; } finally {
      if (this._activeSyncPromise === p) {
        this._activeSyncPromise = null;
        this._activeSyncGen = -1;
      }
    }
  }

  async _fetchSealBytes() {
    if (typeof this._loadSealWasm === 'function') return await this._loadSealWasm();
    if (this._sealWasmUrl) return await fetchBytes(this._sealWasmUrl, 'profile_seal.wasm');
    throw bad('unsupported-profile', 'profile_seal.wasm loader or URL not configured');
  }

  async _loadSealWasmOnce() {
    if (this._sealWasmMod && this._sealWasmBytes) return { bytes: this._sealWasmBytes, mod: this._sealWasmMod };
    this._sealLoadPromise ??= (async () => {
      const bytes = await this._fetchSealBytes();
      const owned = await this._verifiedOwned(bytes, 'profile_seal', 'profile_seal.wasm');
      const mod = await WebAssembly.compile(owned);
      this._sealWasmBytes = owned;
      this._sealWasmMod = mod;
      this.sealLoadedBytes = owned.byteLength;
      const gz = this.manifest?.modules?.profile_seal?.gzip9_bytes;
      this.sealGzipBytes = Number.isSafeInteger(gz) && gz > 0 ? gz : 0;
      return { bytes, mod };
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
    const text = validateTextInput(3, secretText), t0 = startMs ?? nowMs(), rev = this._sealRev++;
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
    let prov = null;
    try {
      const [{ mod: sealMod }, fullMod] = await Promise.all([this._loadSealWasmOnce(), this._compileFullWasmAsync()]);
      const [dbId, dekAtRest, dekSync] = [makeRandomKey32(), makeRandomKey32(), makeRandomKey32()];
      this._sealCfg = { dbId, dekAtRest, groupId: SEAL_GROUP_ID, dekSync };
      this._sealHost = memHost(createInMemoryOpfsProvider(), fullMod);
      const opt = { host: this._sealHost, env: IN_MEMORY_ENV, seal: this._sealCfg, sealWasmBytes: sealMod };
      const heapBudget = 8n * 1024n * 1024n;
      await AlienDBMobile.create({
        name: PLAYGROUND_SEALED_DB, tables: SEALED_SCHEMA, durabilityMode: 'full', heapBudget, profile: 'full', ...opt,
      });
      prov = await AlienDBMobile.open({ name: PLAYGROUND_SEALED_DB, profile: 'full', requireWritable: true, ...opt });
      this.sealedDb = prov;
      this._sealRev = 1n;
      const res = await this._writeSealedRecordLocked(secretText, t0);
      this.sealEnabled = true;
      return { enabled: true, ...res };
    } catch (err) {
      if (prov && !prov.closed) try { await prov.close(); } catch {}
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

  async writeSealedRecord(secretText, startMs = null) {
    return await this._enqueue('_sealQueue', () => this._writeSealedRecordLocked(secretText, startMs));
  }

  async testSealTamper() {
    return await this._enqueue('_sealQueue', async () => {
      if (!this.sealedDb || this.sealedDb.closed || !this._lastSealedEnv) {
        throw bad('invalid-state', 'enable ADME v1 seal before testing tamper detection');
      }
      const tampered = this._lastSealedEnv.slice();
      tampered[tampered.byteLength - 1] ^= 0x01;
      try {
        await this.sealedDb.syncOpen(1, tampered);
        return { rejected: false, code: 'unexpected-accept', message: 'Tampered envelope was accepted' };
      } catch (err) {
        if (!(err instanceof AlienDBError && err.code === 'auth-failed')) throw err;
        return { rejected: true, code: err.code, message: err.message };
      }
    });
  }

  async runMicroBenchmark(iters = 20, query = 'offline encrypted sync') {
    if (!Number.isSafeInteger(iters) || iters < 1 || iters > MEDIAN_MAX_N) {
      throw bad('bad-argument', `iters must be an integer in [1, ${MEDIAN_MAX_N}]`);
    }
    const qText = String(query || '').trim() || 'offline encrypted sync', qVec = embedText32(qText);
    const db = this.catalogDb, bm25 = [], vec = [], rrf = [];
    const timed = async (out, fn) => {
      const t = nowMs();
      await fn();
      out.push(nowMs() - t);
    };
    for (let i = 0; i < iters; i++) {
      await timed(bm25, () => bm25Search(db, qText, 6n));
      await timed(vec, () => vecSearch(db, qVec, 5n));
      await timed(rrf, async () => {
        const bm = await bm25Search(db, qText, 20n);
        await vecSearch(db, qVec, 5n, { bm25Pks: bm.hits.map((h) => h.pk), rrfK: 60.0 });
      });
    }
    Object.assign(this.timings, { bm25Ms: coreMedian(bm25), vecMs: coreMedian(vec), rrfMs: coreMedian(rrf) });
    return { query: qText, bm25Ms: this.timings.bm25Ms, vecMs: this.timings.vecMs, rrfMs: this.timings.rrfMs };
  }

  async dispose() {
    await this._enqueue('_sealQueue', () => this._teardownSealedDbLocked());
    await this._closeMainHandles();
    if (this.isOpfs) AlienDBMobile.disposeSharedWorker();
  }
}

// Razor-Thin Browser DOM Applier: every text/class/state patch and render tree comes from `pg_view_json`.
const VIEW_PROPS = [['t', 'textContent'], ['c', 'className'], ['h', 'hidden'], ['d', 'disabled'], ['k', 'checked'],
  ['ti', 'title']];
const VIEW_TAGS = new Set(['div', 'span', 'li', 'ul', 'button', 'progress', 'header', 'section', 'main', 'footer',
  'h1', 'h2', 'h3', 'p', 'strong', 'code', 'label', 'input', 'form', 'pre']);
const VIEW_ATTRS = new Set(['id', 'type', 'value', 'max', 'placeholder', 'autocomplete', 'spellcheck', 'disabled',
  'checked', 'hidden', 'maxlength', 'required', 'for', 'role', 'aria-label', 'aria-live', 'aria-hidden',
  'aria-labelledby', 'data-query', 'data-mode', 'data-hquery']);
const CHIP_SEL = '.chip[data-query], .mode-btn[data-mode], .hybrid-chip[data-hquery]';
const errText = (e) => (e instanceof Error ? e.message : String(e));

/** Build one DOM node from a core render spec (whitelisted tags and attributes only; text is never parsed as HTML). */
function buildNode(spec, onAct) {
  if (spec?.g === '#t') return document.createTextNode(String(spec.t ?? ''));
  if (!spec || typeof spec !== 'object' || !VIEW_TAGS.has(spec.g)) throw bad('protocol-error', 'invalid view node');
  const n = document.createElement(spec.g), at = spec.at && typeof spec.at === 'object' ? spec.at : {};
  if (typeof spec.c === 'string') n.className = spec.c;
  for (const k of Object.keys(at)) {
    if (!VIEW_ATTRS.has(k)) throw bad('protocol-error', `invalid view attribute ${k}`);
    n.setAttribute(k, String(at[k]));
  }
  if (typeof spec.t === 'string') n.textContent = spec.t;
  if (typeof spec.a === 'string' && onAct) n.addEventListener('click', () => onAct(spec.a));
  if (Array.isArray(spec.k)) n.append(...spec.k.map((k) => buildNode(k, onAct)));
  return n;
}

function mountNodes(container, specs, onAct, append = false) {
  if (!append) container.textContent = '';
  if (Array.isArray(specs)) container.append(...specs.map((s) => buildNode(s, onAct)));
}

function applyView(patch, $, onAct = null) {
  for (const [key, prop] of VIEW_PROPS) {
    const m = patch[key];
    if (m && typeof m === 'object') for (const id of Object.keys(m)) if ($(id)) $(id)[prop] = m[id];
  }
  for (const key of ['n', 'na']) {
    const nodes = patch[key] && typeof patch[key] === 'object' ? patch[key] : {};
    for (const id of Object.keys(nodes)) if ($(id)) mountNodes($(id), nodes[id], onAct, key === 'na');
  }
}

export function renderScorecardBars(container, manifest, sealLoaded) {
  mountNodes(container, playgroundView('score', { m: manifest ?? null, sl: !!sealLoaded }).n?.['footprint-bars'], null);
}

async function loadVerifiedManifest() {
  const r = await fetch('./playground_manifest.json');
  if (!r.ok) throw new Error(`Failed to fetch playground_manifest.json (${r.status})`);
  const rawManifest = await r.json(), coreMeta = rawManifest?.modules?.playground_core;
  if (!isValidMeta(coreMeta)) throw bad('integrity-error', 'playground_manifest.json: bad playground_core metadata');
  const bytes = await fetchBytes(new URL('./playground_core.wasm', import.meta.url).href, 'playground_core.wasm');
  await ensurePlaygroundCoreLoaded({ bytes, expectedMeta: coreMeta, verifyIntegrity: true });
  const manifest = validateManifest(rawManifest);
  if (!manifest) throw bad('integrity-error', 'playground_manifest.json failed schema validation');
  return manifest;
}

function makeUi(ctrl, manifest) {
  const $ = (id) => document.getElementById(id), notes = { A: [], B: [] };
  const ui = { $, notes, mode: 'hybrid', onAct: null, coord: createSearchCoordinator(ctrl) };
  const banner = (textContent, hidden) => Object.assign($('error-banner'), { textContent, hidden });
  ui.guard = (fn) => async (...a) => {
    banner('', true);
    try { return await fn(...a); } catch (e) {
      banner(errText(e), false);
      return null;
    }
  };
  ui.show = (name, state = {}, ms = undefined) => {
    const tel = ms === undefined ? {} : { last: ms, tm: ctrl.timings };
    applyView(playgroundView(name, { ...state, ...tel }), $, ui.onAct);
  };
  ui.busy = async (id, fn) => {
    let out;
    ui.show('busy', { id, on: true });
    try { return (out = await fn()); } finally {
      const st = { paused: ctrl._pausedPassId !== null, docs: ctrl.docCount, seal: ctrl.sealEnabled };
      ui.show('busy', { id, on: false, keep: out === true, ...st });
    }
  };
  ui.showSeal = (res = null, tamper = undefined) => {
    const { readback, revision, ...meta } = res ?? {}, done = !!res?.sealedEnv && ctrl.sealEnabled;
    const st = { on: ctrl.sealEnabled, loaded: ctrl.sealLoadedBytes, gz: ctrl.sealGzipBytes, m: manifest, tamper };
    ui.show('seal', { ...meta, ...st }, res?.sealedEnv ? res.latencyMs : undefined);
    if (done) $('p4-readback').textContent = `${readback} (rev ${revision})`;
  };
  ui.runPanel1 = async (q) => {
    const out = await ui.coord.runBm25(q, 6n);
    if (!out.stale) ui.show('p1', out.result, out.result.latencyMs);
  };
  ui.runPanel2 = async (q, mode) => {
    ui.mode = mode;
    const out = await ui.coord.runHybrid(q, mode, 5n);
    if (!out.stale) ui.show('p2', out.result, out.result.latencyMs);
  };
  ui.refreshReplicas = async (state = null) => {
    [notes.A, notes.B] = await Promise.all([ctrl.listReplicaNotes('A'), ctrl.listReplicaNotes('B')]);
    for (const w of ['A', 'B']) {
      for (let offset = 0; offset === 0 || offset < notes[w].length; offset += NOTES_CHUNK) {
        const chunk = notes[w].slice(offset, offset + NOTES_CHUNK);
        ui.show('notes', { w, notes: chunk, offset, total: notes[w].length, state: w === 'B' ? state : null });
      }
    }
  };
  ui.runSync = () => ui.busy('btn-sync-replicas', async () => {
    const { paused, converged, wireBytes, rounds, latencyMs } = await ctrl.syncReplicas();
    ui.show('sync', { paused, converged, wireBytes, rounds, latencyMs }, latencyMs);
    await ui.refreshReplicas();
  });
  ui.syncIfOnline = async () => { if (!$('offline-toggle').checked) await ui.runSync(); };
  ui.onAct = ui.guard(async (act) => {
    const [w, idx] = String(act).split(':'), note = Object.hasOwn(notes, w) ? notes[w][Number(idx)] : undefined;
    if (!note) return;
    const stamp = `[edited on ${w} @ ${new Date().toLocaleTimeString()}]`;
    await ctrl.editReplicaNote(w, note.pk, `${note.body.split(' [edited')[0]} ${stamp}`);
    await ui.refreshReplicas('Diverged');
    await ui.syncIfOnline();
  });
  return ui;
}

function wireSearchPanels(ui, ctrl) {
  const { $, guard } = ui, search = $('search-input'), hybrid = $('hybrid-input');
  const each = (sel, fn) => document.querySelectorAll(sel).forEach(fn);
  const activate = (sel, pred) => each(sel, (x) => x.classList.toggle('active', pred(x)));
  search.addEventListener('input', guard(async () => {
    activate('.chip[data-query]', (c) => c.dataset.query === search.value.trim());
    await ui.runPanel1(search.value);
  }));
  each('.chip[data-query]', (c) => c.addEventListener('click', guard(async () => {
    search.value = c.dataset.query;
    activate('.chip[data-query]', (x) => x === c);
    await ui.runPanel1(c.dataset.query);
  })));
  $('btn-scale-10k').addEventListener('click', guard(async () => {
    const done = await ui.busy('btn-scale-10k', async () => {
      const res = await ctrl.scaleCorpusTo(10000, (d, total) => ui.show('scale', { done: d, total }));
      if (!res.cancelled) ui.show('scale', { ...res, final: true });
      return !res.cancelled;
    });
    if (done) await ui.runPanel1(search.value);
  }));
  hybrid.addEventListener('input', guard(() => ui.runPanel2(hybrid.value, ui.mode)));
  each('.mode-btn[data-mode]', (b) => b.addEventListener('click', guard(async () => {
    activate('.mode-btn[data-mode]', (x) => x === b);
    await ui.runPanel2(hybrid.value, b.dataset.mode);
  })));
  each('.hybrid-chip[data-hquery]', (c) => c.addEventListener('click', guard(async () => {
    hybrid.value = c.dataset.hquery;
    await ui.runPanel2(c.dataset.hquery, ui.mode);
  })));
}

function wireReplicaPanel(ui, ctrl) {
  const { $, guard } = ui;
  for (const [w, pfx] of [['A', 'rep-a'], ['B', 'rep-b']]) {
    $(`form-${pfx}`).addEventListener('submit', guard(async (ev) => {
      ev.preventDefault();
      const title = $(`${pfx}-title`), body = $(`${pfx}-body`), t = title.value, b = body.value;
      if (!t.trim()) return;
      await ui.busy(`btn-${pfx}-submit`, async () => {
        await ctrl.addReplicaNote(w, t, b);
        title.value = body.value = '';
        await ui.refreshReplicas('Diverged');
        await ui.syncIfOnline();
      });
    }));
  }
  $('btn-sync-replicas').addEventListener('click', guard(ui.runSync));
  $('btn-reset-playground').addEventListener('click', guard(() => ui.busy('btn-reset-playground', async () => {
    ui.coord.invalidatePanel1();
    ui.coord.invalidatePanel2();
    ui.show('reset', await ctrl.resetPlayground({ initialDocs: 1000, initialVecDocs: 256 }));
    ui.showSeal();
    await ui.runPanel1($('search-input').value);
    await ui.runPanel2($('hybrid-input').value, ui.mode);
    await ui.refreshReplicas('Diverged (Reset)');
  })));
}

function wireSealAndBench(ui, ctrl) {
  const { $, guard } = ui;
  $('seal-toggle').addEventListener('change', guard((ev) => {
    const on = ev.target.checked, text = $('seal-secret-input').value;
    return ui.busy('seal-toggle', async () => {
      try {
        const res = await ctrl.toggleSeal(on, text);
        ui.showSeal(res, ctrl.sealEnabled ? 'Ready to verify' : undefined);
      } catch (err) {
        ui.showSeal();
        throw err;
      }
    });
  }));
  $('seal-form').addEventListener('submit', guard((ev) => {
    ev.preventDefault();
    const text = $('seal-secret-input').value;
    return ui.busy('btn-seal-write', async () => ui.showSeal(await ctrl.writeSealedRecord(text)));
  }));
  $('btn-tamper-test').addEventListener('click', guard(() => ui.busy('btn-tamper-test', async () => {
    try { ui.show('tamper', await ctrl.testSealTamper()); } catch (err) {
      ui.show('tamper', { rejected: false, message: errText(err) });
      throw err;
    }
  })));
  $('btn-run-bench').addEventListener('click', guard(() => ui.busy('btn-run-bench', async () => {
    ui.show('tel', {}, (await ctrl.runMicroBenchmark(20)).rrfMs);
  })));
}

export async function initBrowserPlayground() {
  const $ = (id) => document.getElementById(id);
  const fail = (err) => applyView({
    t: { 'boot-status': 'Error', 'error-banner': `Boot failed: ${errText(err)}`, 'pg-main': '' },
    c: { 'boot-status': 'pill pill-error' }, h: { 'error-banner': false },
  }, $);
  let ctrl = null;
  try {
    const manifest = await loadVerifiedManifest();
    ctrl = new PlaygroundController({
      manifest, preferOpfsWorker: true,
      fullWasmUrl: new URL('./profile_full.wasm', import.meta.url).href,
      sealWasmUrl: new URL('./profile_seal.wasm', import.meta.url).href,
    });
    applyView(playgroundView('layout'), $);
    const ui = makeUi(ctrl, manifest);
    ui.show('wasm', manifest.modules.profile_full);
    wireSearchPanels(ui, ctrl);
    wireReplicaPanel(ui, ctrl);
    wireSealAndBench(ui, ctrl);
    const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
    ui.showSeal();
    await ui.runPanel1($('search-input').value);
    await ui.runPanel2($('hybrid-input').value, ui.mode);
    await ui.refreshReplicas('Ready to Sync');
    document.querySelectorAll(CHIP_SEL).forEach((x) => { x.disabled = false; });
    ui.show('boot', boot);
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

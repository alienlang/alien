/**
 * AlienDB Mobile Interactive Browser Playground Application (thin Wasm32 + DOM/Worker/OPFS glue).
 * Pure logic (catalog generation, 32-dim embeddings, ADMC frames, manifest validation, scorecard
 * metrics, text validation, formatters, PK lane recovery, sync state, medians) runs in `playground_core.wasm`.
 */

import { AlienDBMobile, AlienDBError, checkPlatformSupport } from './index.mjs';
import { AlienDBWorkerHost } from './worker.mjs';

export const VEC_DIM = 32, SYNC_GROUP_ID = 888n, SEAL_GROUP_ID = 42n, DEFAULT_OPFS_BOOT_TIMEOUT_MS = 8000;
export const PLAYGROUND_CATALOG_DB = 'aliendb_playground_v1_catalog', PLAYGROUND_REP_A_DB = 'aliendb_playground_v1_rep_a';
export const PLAYGROUND_REP_B_DB = 'aliendb_playground_v1_rep_b', PLAYGROUND_SEALED_DB = 'aliendb_playground_v1_sealed_ephemeral';
export const NOTE_TITLE_MAX_BYTES = 256, NOTE_BODY_MAX_BYTES = 512, SEAL_SECRET_MAX_BYTES = 512;

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { ignoreBOM: true });
const IN_MEMORY_ENV = Object.freeze({ navigator: Object.freeze({ storage: Object.freeze({ persist: async () => false }) }) });

// Zero-Import Pure-Alien Wasm32 Core Bridge (`playground_core.wasm`)
const CORE_IN_CAP = 131072, CORE_OUT_CAP = 262144, MEDIAN_MAX_N = 4096;
const SHA256_RE = /^[0-9a-f]{64}$/;
const CORE_FNS = [
  'alien_lib_init', 'alien_wasm_alloc', 'alien_wasm_free', 'pg_version', 'pg_catalog_doc_batch',
  'pg_embed_text32', 'pg_embed_acc_chunk', 'pg_embed_acc_finish', 'pg_make_admc_frame',
  'pg_format_bytes', 'pg_format_latency', 'pg_format_hex_preview', 'pg_validate_manifest',
  'pg_build_scorecard', 'pg_validate_text_input', 'pg_recover_pk_lane_a', 'pg_sync_next_budget',
  'pg_median_f64', 'pg_wasm_size_label', 'pg_replica_seeds_json', 'pg_schema_json',
  'pg_sync_status_code', 'pg_seal_ui_json', 'pg_utf8_byte_len',
];
let _core = null, _coreMeta = null, _coreAutoTried = false;
const _schemaCache = [null, null, null];

const isValidMeta = (m) => !!(m && typeof m === 'object' && Number.isSafeInteger(m.bytes) && m.bytes > 0 && typeof m.sha256 === 'string' && SHA256_RE.test(m.sha256));
const freeCore = (c) => {
  if (!c) return;
  for (const [p, sz] of [[c.outPtr, CORE_OUT_CAP], [c.inPtr, CORE_IN_CAP]]) {
    if (p) try { c.e.alien_wasm_free(p, sz); } catch {}
  }
};
const wipeScratch = (c, inLen = 0, outLen = 0) => {
  if (!c) return;
  if (inLen > 0) new Uint8Array(c.e.memory.buffer, c.inPtr, Math.min(inLen, CORE_IN_CAP)).fill(0);
  if (outLen > 0) new Uint8Array(c.e.memory.buffer, c.outPtr, Math.min(outLen, CORE_OUT_CAP)).fill(0);
};

function instantiateCoreMod(mod) {
  if (WebAssembly.Module.imports(mod).length !== 0) throw new AlienDBError('unsupported-platform', 'playground_core.wasm must have 0 host imports');
  const e = new WebAssembly.Instance(mod, {}).exports;
  if (!(e.memory instanceof WebAssembly.Memory)) throw new AlienDBError('unsupported-platform', 'playground_core.wasm missing memory export');
  for (const sym of CORE_FNS) {
    if (!Object.hasOwn(e, sym) || typeof e[sym] !== 'function') throw new AlienDBError('unsupported-platform', `playground_core.wasm missing export ${sym}`);
  }
  const rc = e.alien_lib_init();
  if (rc !== 0 && rc !== 0n) throw new AlienDBError('unsupported-platform', `playground_core init failed: ${rc}`);
  const inPtr = Number(e.alien_wasm_alloc(CORE_IN_CAP)) >>> 0, outPtr = Number(e.alien_wasm_alloc(CORE_OUT_CAP)) >>> 0;
  if (!inPtr || !outPtr) { freeCore({ e, inPtr, outPtr }); throw new AlienDBError('capacity-exceeded', 'playground_core scratch alloc failed'); }
  return { mod, e, inPtr, outPtr };
}

/** Initialize the singleton `playground_core.wasm` runtime from bytes or a compiled Module. */
export function initPlaygroundCore(wasmSource, verifiedMeta = null) {
  const prev = _core;
  _coreAutoTried = true;
  _schemaCache.fill(null);
  if (wasmSource === null) { _core = _coreMeta = null; freeCore(prev); return false; }
  _core = instantiateCoreMod(wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource));
  _coreMeta = isValidMeta(verifiedMeta) ? { bytes: verifiedMeta.bytes, sha256: verifiedMeta.sha256 } : null;
  freeCore(prev);
  return true;
}

export const hasPlaygroundCore = () => _core !== null;

function readSiblingCoreNode() {
  const proc = globalThis.process;
  if (!proc || typeof proc.getBuiltinModule !== 'function') return null;
  const fs = proc.getBuiltinModule('node:fs'), url = proc.getBuiltinModule('node:url');
  const path = proc.getBuiltinModule('node:path'), cryptoMod = proc.getBuiltinModule('node:crypto');
  const dir = path.dirname(url.fileURLToPath(import.meta.url));
  const wasmPath = path.join(dir, 'playground_core.wasm'), mfPath = path.join(dir, 'playground_manifest.json');
  if (!fs.existsSync(wasmPath)) return null;
  const raw = new Uint8Array(fs.readFileSync(wasmPath));
  return { raw, mfPath, fs, cryptoMod };
}

function getCore() {
  if (_core) return _core;
  if (!_coreAutoTried) {
    _coreAutoTried = true;
    const sib = readSiblingCoreNode();
    if (sib) {
      if (!sib.fs.existsSync(sib.mfPath)) {
        throw new AlienDBError('integrity-error', 'playground_core.wasm: sibling playground_manifest.json missing');
      }
      const mf = JSON.parse(sib.fs.readFileSync(sib.mfPath, 'utf8'));
      const exp = mf?.modules?.playground_core;
      const sha = sib.cryptoMod.createHash('sha256').update(sib.raw).digest('hex');
      if (!isValidMeta(exp) || sib.raw.byteLength !== exp.bytes || sha !== exp.sha256) {
        throw new AlienDBError('integrity-error', 'playground_core.wasm: sibling manifest integrity check failed');
      }
      initPlaygroundCore(sib.raw, { bytes: sib.raw.byteLength, sha256: sha });
    }
  }
  if (!_core) throw new AlienDBError('invalid-state', 'playground_core.wasm is not initialized');
  return _core;
}

function coreRun(fn) {
  const c = getCore();
  try { return fn(c); } catch (err) {
    if (err instanceof WebAssembly.RuntimeError) {
      const mod = c.mod;
      _core = null;
      try { _core = instantiateCoreMod(mod); } catch { _core = _coreMeta = null; }
      throw new AlienDBError('unknown-outcome', `playground_core wasm trapped: ${err.message}`, 0, { trapped: true });
    }
    throw err;
  }
}

const coreWriteIn = (c, b) => {
  if (b.byteLength > CORE_IN_CAP) throw new AlienDBError('bad-argument', `input exceeds ${CORE_IN_CAP} B`);
  new Uint8Array(c.e.memory.buffer, c.inPtr, b.byteLength).set(b);
  return b.byteLength;
};
const coreReadOut = (c, n) => {
  if (n < 0 || n > CORE_OUT_CAP) throw new AlienDBError('protocol-error', `playground_core invalid output length ${n}`);
  return n === 0 ? '' : TD.decode(new Uint8Array(c.e.memory.buffer, c.outPtr, n));
};

async function sha256Hex(bytes) {
  const subtle = globalThis.crypto?.subtle;
  if (subtle && typeof subtle.digest === 'function') {
    return Array.from(new Uint8Array(await subtle.digest('SHA-256', bytes)), (b) => b.toString(16).padStart(2, '0')).join('');
  }
  const cryptoMod = globalThis.process?.getBuiltinModule?.('node:crypto');
  if (cryptoMod && typeof cryptoMod.createHash === 'function') return cryptoMod.createHash('sha256').update(bytes).digest('hex');
  return null;
}

/** Snapshot bytes (TOCTOU-immune) and verify fail-closed against manifest byte length and SHA-256 before compiling. */
export async function verifyWasmIntegrity(bytes, expectedMeta, label) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength < 8) throw new AlienDBError('integrity-error', `${label}: invalid Wasm byte buffer`);
  if (!isValidMeta(expectedMeta)) throw new AlienDBError('integrity-error', `${label}: missing or malformed integrity metadata`);
  const owned = new Uint8Array(bytes);
  if (owned.byteLength !== expectedMeta.bytes) {
    throw new AlienDBError('integrity-error', `${label}: byte length mismatch (got ${owned.byteLength}, expected ${expectedMeta.bytes})`);
  }
  const actualSha = await sha256Hex(owned);
  if (actualSha === null) throw new AlienDBError('integrity-error', `${label}: SHA-256 digest verification unavailable`);
  if (actualSha !== expectedMeta.sha256) {
    throw new AlienDBError('integrity-error', `${label}: SHA-256 mismatch (got ${actualSha}, expected ${expectedMeta.sha256})`);
  }
  return { bytes: owned.byteLength, sha256: actualSha, owned };
}

/** Fetch (if needed), snapshot, fail-closed SHA-256 verify BEFORE instantiation, and reuse verified `playground_core.wasm`. */
export async function ensurePlaygroundCoreLoaded({ bytes = null, url = null, expectedMeta = null, verifyIntegrity = true } = {}) {
  if (verifyIntegrity) {
    if (!isValidMeta(expectedMeta)) throw new AlienDBError('integrity-error', 'playground_core.wasm: missing or malformed manifest metadata');
    if (_core && !bytes && !url) {
      if (_coreMeta && _coreMeta.bytes === expectedMeta.bytes && _coreMeta.sha256 === expectedMeta.sha256) return true;
      throw new AlienDBError('integrity-error', 'playground_core.wasm: loaded module does not match expected manifest integrity');
    }
  } else if (_core && !bytes && !url) {
    return true;
  }
  let raw = bytes;
  if (!raw && url) {
    const resp = await fetch(url);
    if (!resp.ok) throw new Error(`Failed to fetch playground_core.wasm (${resp.status})`);
    raw = new Uint8Array(await resp.arrayBuffer());
  }
  if (!raw) {
    const sib = readSiblingCoreNode();
    if (!sib) throw new AlienDBError('invalid-state', 'playground_core.wasm bytes or URL not provided');
    raw = sib.raw;
  }
  if (verifyIntegrity) {
    const verified = await verifyWasmIntegrity(raw, expectedMeta, 'playground_core.wasm');
    if (_core && _coreMeta && _coreMeta.bytes === verified.bytes && _coreMeta.sha256 === verified.sha256) return true;
    return initPlaygroundCore(verified.owned, verified);
  }
  return initPlaygroundCore(new Uint8Array(raw), null);
}

export function utf8ByteLength(text) {
  const b = TE.encode(String(text ?? ''));
  let total = 0, off = 0;
  while (off < b.byteLength) {
    let end = Math.min(off + CORE_IN_CAP, b.byteLength);
    if (end < b.byteLength) while (end > off && (b[end] & 0xc0) === 0x80) end--;
    const chunk = b.subarray(off, end);
    const rc = coreRun((c) => c.e.pg_utf8_byte_len(c.inPtr, coreWriteIn(c, chunk)));
    if (rc < 0) throw new AlienDBError('bad-argument', 'invalid UTF-8 byte sequence');
    total += rc; off = end;
  }
  return total;
}

export function validateManifest(manifest) {
  if (!manifest || typeof manifest !== 'object') return null;
  let raw;
  try { raw = JSON.stringify(manifest); } catch { return null; }
  const b = TE.encode(raw);
  if (b.byteLength > CORE_IN_CAP) return null;
  return coreRun((c) => c.e.pg_validate_manifest(c.inPtr, coreWriteIn(c, b))) === 1 ? manifest : null;
}

function generateCatalogSlice(startIdx, count) {
  const docs = new Array(count);
  let produced = 0;
  while (produced < count) {
    const req = Math.min(count - produced, 10000);
    coreRun((c) => {
      const n = c.e.pg_catalog_doc_batch(startIdx + produced, req, c.outPtr, CORE_OUT_CAP);
      if (n < 4) throw new AlienDBError('protocol-error', `pg_catalog_doc_batch failed (${n})`);
      const dv = new DataView(c.e.memory.buffer, c.outPtr, n), u8 = new Uint8Array(c.e.memory.buffer, c.outPtr, n);
      const batch = dv.getUint32(0, true);
      let off = 4;
      for (let i = 0; i < batch; i++) {
        const idx = dv.getUint32(off, true), pop = dv.getUint32(off + 4, true);
        const tl = dv.getUint16(off + 8, true), cl = dv.getUint16(off + 10, true), sl = dv.getUint16(off + 12, true);
        off += 14;
        const title = TD.decode(u8.subarray(off, off + tl)); off += tl;
        const category = TD.decode(u8.subarray(off, off + cl)); off += cl;
        const summary = TD.decode(u8.subarray(off, off + sl)); off += sl;
        docs[produced++] = { pk: BigInt(idx + 1), title, category, summary, popularity: BigInt(pop) };
      }
    });
  }
  return docs;
}

export const generateCatalogDocs = (count) => { const n = Math.max(0, Number(count || 0) | 0); return n === 0 ? [] : generateCatalogSlice(0, n); };

export function embedText32(text) {
  const b = TE.encode(String(text || '').toLowerCase());
  return coreRun((c) => {
    if (b.byteLength <= CORE_IN_CAP) {
      const rc = c.e.pg_embed_text32(c.inPtr, coreWriteIn(c, b), c.outPtr, 256);
      if (rc !== 256) throw new AlienDBError('protocol-error', `pg_embed_text32 failed (${rc})`);
      return Array.from(new Float64Array(c.e.memory.buffer, c.outPtr, VEC_DIM));
    }
    const accPtr = c.outPtr + 256;
    new Uint8Array(c.e.memory.buffer, accPtr, 276).fill(0);
    for (let off = 0; off < b.byteLength; off += CORE_IN_CAP) {
      const chunk = b.subarray(off, Math.min(off + CORE_IN_CAP, b.byteLength));
      if (c.e.pg_embed_acc_chunk(accPtr, c.inPtr, coreWriteIn(c, chunk)) !== 256) throw new AlienDBError('protocol-error', 'pg_embed_acc_chunk failed');
    }
    if (c.e.pg_embed_acc_finish(accPtr, c.outPtr, 256) !== 256) throw new AlienDBError('protocol-error', 'pg_embed_acc_finish failed');
    return Array.from(new Float64Array(c.e.memory.buffer, c.outPtr, VEC_DIM));
  });
}

export function makeSampleAdmcFrame(groupId = SEAL_GROUP_ID, kind = 1) {
  const g = BigInt(groupId);
  if (g < 0n || g > 0xffffffffffffffffn) throw new AlienDBError('bad-argument', 'groupId must be an unsigned 64-bit integer');
  const lo = Number(g & 0xffffffffn) | 0, hi = Number((g >> 32n) & 0xffffffffn) | 0;
  return coreRun((c) => {
    try {
      if (c.e.pg_make_admc_frame(lo, hi, Number(kind) | 0, c.outPtr, 68) !== 68) throw new AlienDBError('bad-argument', 'pg_make_admc_frame failed');
      return new Uint8Array(c.e.memory.buffer, c.outPtr, 68).slice();
    } finally { wipeScratch(c, 0, 68); }
  });
}

export const formatBytes = (bytes) => coreRun((c) => coreReadOut(c, c.e.pg_format_bytes(Number(bytes || 0), c.outPtr, 64)));
export const formatLatency = (ms) => coreRun((c) => coreReadOut(c, c.e.pg_format_latency(typeof ms === 'number' ? ms : NaN, c.outPtr, 64)));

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
      if (rc < -1) { outLen = -(rc + 100); throw new AlienDBError('invalid-input', coreReadOut(c, outLen)); }
      if (rc < 0) throw new AlienDBError('bad-argument', 'text validation failed');
      outLen = rc;
      return coreReadOut(c, rc);
    } finally { if (kind === 3) wipeScratch(c, inLen, outLen); }
  });
}

function coreMedian(arr) {
  if (!Array.isArray(arr) || arr.length === 0) return undefined;
  if (arr.length > MEDIAN_MAX_N || arr.length * 8 > CORE_IN_CAP) throw new AlienDBError('bad-argument', `median sample count exceeds ${MEDIAN_MAX_N}`);
  return coreRun((c) => { new Float64Array(c.e.memory.buffer, c.inPtr, arr.length).set(arr); return c.e.pg_median_f64(c.inPtr, arr.length); });
}

const coreWasmSizeLabel = (raw, gz) => coreRun((c) => coreReadOut(c, c.e.pg_wasm_size_label(BigInt(raw), BigInt(gz ?? -1), c.outPtr, 128)));
const coreSealUi = (loaded, gz, on) => JSON.parse(coreRun((c) => coreReadOut(c, c.e.pg_seal_ui_json(BigInt(loaded), BigInt(gz), on ? 1 : 0, c.outPtr, 512))));
const coreReplicaSeeds = (which) => JSON.parse(coreRun((c) => coreReadOut(c, c.e.pg_replica_seeds_json(which, c.outPtr, 4096)))).map((r) => ({
  kind: 'insert', tableId: 1n, row: { pk: BigInt(r.pk), values: [BigInt(r.pk), r.title, r.body, r.author] },
}));
const coreSchema = (which) => {
  if (!_schemaCache[which]) {
    _schemaCache[which] = JSON.parse(coreRun((c) => coreReadOut(c, c.e.pg_schema_json(which, c.outPtr, 4096)))).map((t) => ({
      ...t, id: BigInt(t.id), version: BigInt(t.version),
      columns: t.columns.map((col) => (col.maxBytes !== undefined ? { ...col, id: BigInt(col.id), maxBytes: BigInt(col.maxBytes) } : { ...col, id: BigInt(col.id) })),
    }));
  }
  return _schemaCache[which];
};
const lazySchema = (which) => new Proxy([], {
  get(_, prop) { const t = coreSchema(which); const v = Reflect.get(t, prop, t); return typeof v === 'function' ? v.bind(t) : v; },
  has(_, prop) { return Reflect.has(coreSchema(which), prop); },
  ownKeys() { return Reflect.ownKeys(coreSchema(which)); },
  getOwnPropertyDescriptor(_, prop) { return Reflect.getOwnPropertyDescriptor(coreSchema(which), prop); },
});

function coreScorecardData(manifest, sealLoaded) {
  if (!manifest || typeof manifest !== 'object') return null;
  let raw;
  try { raw = JSON.stringify(manifest); } catch { return null; }
  const b = TE.encode(raw);
  if (b.byteLength > CORE_IN_CAP) return null;
  const json = coreRun((c) => {
    const n = c.e.pg_build_scorecard(c.inPtr, coreWriteIn(c, b), sealLoaded ? 1 : 0, c.outPtr, CORE_OUT_CAP);
    return n > 0 ? coreReadOut(c, n) : null;
  });
  return json ? JSON.parse(json) : null;
}

// Helpers, Schemas & Search Coordinator
function makeRandomKey32() {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new AlienDBError('unsupported-platform', 'crypto.getRandomValues is required for ephemeral ADME v1 seal keys');
  }
  return globalThis.crypto.getRandomValues(new Uint8Array(32));
}

function withDeadline(promise, timeoutMs, label) {
  let timer = null;
  const timeout = new Promise((_, rej) => { timer = setTimeout(() => rej(new AlienDBError('timeout', `${label} timed out after ${timeoutMs}ms`)), timeoutMs); });
  return Promise.race([promise, timeout]).finally(() => { if (timer !== null) clearTimeout(timer); });
}

const nowMs = () => (typeof performance !== 'undefined' && typeof performance.now === 'function' ? performance.now() : Date.now());
const isNotFound = (err) => err instanceof AlienDBError && err.code === 'not-found';
const errorCodeOf = (err) =>
  err instanceof AlienDBError && err.code ? err.code : err && typeof err.code === 'string' && err.code ? err.code
  : err && typeof err.name === 'string' && err.name && err.name !== 'Error' ? err.name : 'worker-error';

export function createSearchCoordinator(ctrl) {
  let p1Seq = 0, p2Seq = 0;
  return {
    get p1Seq() { return p1Seq; },
    get p2Seq() { return p2Seq; },
    invalidatePanel1() { return ++p1Seq; },
    invalidatePanel2() { return ++p2Seq; },
    async runBm25(query, k = 6n) {
      const seq = ++p1Seq, stale = () => seq !== p1Seq;
      try { const result = await ctrl.searchBm25(query, k, stale); return stale() || result === null ? { stale: true, seq, result: null } : { stale: false, seq, result }; }
      catch (err) { if (stale()) return { stale: true, seq, result: null }; throw err; }
    },
    async runHybrid(query, mode, k = 5n) {
      const seq = ++p2Seq, stale = () => seq !== p2Seq;
      try { const result = await ctrl.searchVectorOrHybrid(query, mode, k, stale); return stale() || result === null ? { stale: true, seq, mode, result: null } : { stale: false, seq, mode, result }; }
      catch (err) { if (stale()) return { stale: true, seq, mode, result: null }; throw err; }
    },
  };
}

export const CATALOG_SCHEMA = lazySchema(0), NOTES_SYNC_SCHEMA = lazySchema(1), SEALED_SCHEMA = lazySchema(2);

// In-Memory OPFS + Web Locks Fallback Provider (geometric buffer growth: O(1) amortized append)
const domErr = (name, msg) => Object.assign(new Error(msg), { name });
const asU8 = (b) => (b instanceof Uint8Array ? b : new Uint8Array(b.buffer, b.byteOffset ?? 0, b.byteLength));
const ensureCap = (f, need) => {
  if (need <= f.buf.byteLength) return;
  const g = new Uint8Array(Math.max(need, f.buf.byteLength ? f.buf.byteLength * 2 : 4096));
  g.set(f.buf.subarray(0, f.size), 0);
  f.buf = g;
};

export function createInMemoryOpfsProvider() {
  const root = { kind: 'directory', name: '', children: new Map() }, held = new Set();
  const locks = {
    request(name, options, callback) {
      const opts = typeof options === 'function' ? {} : options || {}, cb = typeof options === 'function' ? options : callback;
      if (held.has(name)) return opts.ifAvailable ? Promise.resolve().then(() => cb(null)) : Promise.reject(domErr('AbortError', `lock busy: ${name}`));
      held.add(name);
      return Promise.resolve().then(() => cb({ name, mode: opts.mode || 'exclusive' })).finally(() => held.delete(name));
    },
  };
  const fileH = (f) => ({
    kind: 'file', name: f.name,
    async createSyncAccessHandle() {
      if (f.open) throw domErr('NoModificationAllowedError', `sync handle locked: ${f.name}`);
      f.open = true;
      let closed = false;
      const chk = () => { if (closed) throw new Error('sync handle closed'); };
      return {
        getSize() { chk(); return f.size; },
        read(buf, opts = {}) { chk(); const at = opts.at ?? 0, v = asU8(buf); if (at >= f.size) return 0; const n = Math.min(v.byteLength, f.size - at); v.set(f.buf.subarray(at, at + n), 0); return n; },
        write(buf, opts = {}) { chk(); const at = opts.at ?? 0, s = asU8(buf), end = at + s.byteLength; ensureCap(f, end); f.buf.set(s, at); if (end > f.size) f.size = end; return s.byteLength; },
        truncate(sz) { chk(); if (sz < f.size) { f.buf.fill(0, sz, f.size); f.size = sz; } else if (sz > f.size) { ensureCap(f, sz); f.buf.fill(0, f.size, sz); f.size = sz; } },
        flush() { chk(); },
        close() { if (!closed) { closed = true; f.open = false; } },
      };
    },
  });
  const dirH = (d) => ({
    kind: 'directory', name: d.name,
    async getDirectoryHandle(name, opts = {}) {
      const ex = d.children.get(name);
      if (ex) { if (ex.kind !== 'directory') throw domErr('TypeMismatchError', `${name} is not a directory`); return dirH(ex); }
      if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
      const c = { kind: 'directory', name, children: new Map() }; d.children.set(name, c); return dirH(c);
    },
    async getFileHandle(name, opts = {}) {
      const ex = d.children.get(name);
      if (ex) { if (ex.kind !== 'file') throw domErr('TypeMismatchError', `${name} is not a file`); return fileH(ex); }
      if (!opts.create) throw domErr('NotFoundError', `${name} not found`);
      const c = { kind: 'file', name, buf: new Uint8Array(0), size: 0, open: false }; d.children.set(name, c); return fileH(c);
    },
    async removeEntry(name, opts = {}) {
      const ex = d.children.get(name);
      if (!ex) throw domErr('NotFoundError', `${name} not found`);
      if (ex.kind === 'directory' && ex.children.size > 0 && !opts.recursive) throw domErr('InvalidModificationError', `${name} not empty`);
      d.children.delete(name);
    },
    async *entries() { for (const [k, ch] of d.children.entries()) yield [k, ch.kind === 'directory' ? dirH(ch) : fileH(ch)]; },
  });
  return { storage: { getDirectory: async () => dirH(root), estimate: async () => ({ quota: 512 * 1024 * 1024, usage: 1024 * 1024 }) }, locks };
}

// Core Playground Controller
async function paginateScanAll(db, limit, onRow) {
  let hasAfter = false, afterPk = 0n;
  while (true) {
    const res = await db.query({ tableId: 1n, access: { kind: 'scan' }, page: { kind: 'pk-cursor', hasAfter, afterPk, limit } });
    if (!res.rows || res.rows.length === 0) break;
    for (const r of res.rows) onRow(r);
    if (!res.hasMore) break;
    const lastPk = res.rows[res.rows.length - 1].pk;
    const nextAfter = typeof res.nextPk === 'bigint' && res.nextPk >= lastPk ? res.nextPk : lastPk;
    if (hasAfter && nextAfter <= afterPk) break;
    hasAfter = true; afterPk = nextAfter;
  }
}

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

  _enqueue(key, fn) { const nxt = this[key].then(fn, fn); this[key] = nxt.catch(() => {}); return nxt; }
  _wipeSealKeys() {
    if (!this._sealCfg) return;
    for (const k of ['dbId', 'dekAtRest', 'dekSync']) if (this._sealCfg[k] instanceof Uint8Array) this._sealCfg[k].fill(0);
    this._sealCfg = null;
  }
  _transportOpts(extra = {}) {
    return this.isOpfs
      ? { workerUrl: this._workerUrl, env: this._workerEnv, wasmBytes: this._fullWasmBytes, wasmUrl: this._fullWasmUrl, ...extra }
      : { host: this.host, env: IN_MEMORY_ENV, ...extra };
  }
  async _ensureCoreWasm() {
    await ensurePlaygroundCoreLoaded({
      bytes: this._coreWasmBytes, url: this._coreWasmUrl,
      expectedMeta: this._rawManifest?.modules?.playground_core ?? null, verifyIntegrity: this._verifyIntegrity,
    });
    if (!this.manifest && this._rawManifest) this.manifest = validateManifest(this._rawManifest);
  }
  async _ensureFullWasmBytes() {
    let bytes = this._fullWasmBytes;
    if (!bytes) {
      if (!this._fullWasmUrl) throw new AlienDBError('bad-argument', 'profile_full.wasm bytes or URL not provided');
      const r = await fetch(this._fullWasmUrl);
      if (!r.ok) throw new Error(`Failed to fetch profile_full.wasm (${r.status})`);
      bytes = new Uint8Array(await r.arrayBuffer());
    }
    const owned = this._verifyIntegrity
      ? (await verifyWasmIntegrity(bytes, this.manifest?.modules?.profile_full ?? null, 'profile_full.wasm')).owned
      : new Uint8Array(bytes);
    return (this._fullWasmBytes = owned);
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
    if (!sup.details.wasmTailCalls || !sup.details.webLocks || typeof env.navigator?.storage?.getDirectory !== 'function') return false;
    this._workerUrl = this._customWorkerUrl ?? new URL('./worker.mjs', import.meta.url).href;
    this._workerEnv = sup.supported ? env : { isSecureContext: true, WebAssembly: env.WebAssembly, Worker: env.Worker, navigator: env.navigator, FileSystemSyncAccessHandle: true };
    return true;
  }

  async _openOrSeedCatalog(initialDocs, initialVecDocs) {
    let created = false;
    try { this.catalogDb = await AlienDBMobile.open({ name: PLAYGROUND_CATALOG_DB, profile: 'full', ...this._transportOpts() }); }
    catch (err) {
      if (!isNotFound(err)) throw err;
      await AlienDBMobile.create({ name: PLAYGROUND_CATALOG_DB, tables: coreSchema(0), durabilityMode: 'normal', heapBudget: 16n * 1024n * 1024n, profile: 'full', ...this._transportOpts() });
      this.catalogDb = await AlienDBMobile.open({ name: PLAYGROUND_CATALOG_DB, profile: 'full', ...this._transportOpts() });
      created = true;
    }
    await this.catalogDb.maintain([10n, 1n, 1n, [[1n, 3.0], [2n, 1.5], [3n, 1.0]], true, 4n, true]);
    await this.catalogDb.maintain([20n, 100n, 2n, BigInt(VEC_DIM), 8388608n, 1n]);
    let vecDocs = [];
    if (created) {
      const docs = generateCatalogDocs(initialDocs);
      for (let i = 0; i < docs.length; i += 200) {
        await this.catalogDb.write(docs.slice(i, i + 200).map((d) => ({ kind: 'insert', tableId: 1n, row: { pk: d.pk, values: [d.pk, d.title, d.category, d.summary, d.popularity] } })));
      }
      this.docCount = docs.length;
      vecDocs = docs.slice(0, Math.min(initialVecDocs, docs.length));
    } else {
      let total = 0;
      await paginateScanAll(this.catalogDb, 512n, (r) => {
        total++;
        if (vecDocs.length < initialVecDocs) vecDocs.push({ pk: r.pk, title: r.values[1], category: r.values[2], summary: r.values[3] });
      });
      this.docCount = total;
    }
    await this.catalogDb.maintain([11n, 1n]);
    for (let i = 0; i < vecDocs.length; i++) {
      const d = vecDocs[i];
      await this.catalogDb.maintain([21n, 100n, d.pk, embedText32(`${d.title} ${d.category} ${d.summary}`), BigInt(i + 1), 0n]);
    }
    await this.catalogDb.maintain([23n, 100n]);
    this.vecCount = vecDocs.length;
  }

  async _openOrSeedReplica(name, replicaId, isCreator, seedRows, seedTimeMs) {
    try { return await AlienDBMobile.open({ name, profile: 'full', ...this._transportOpts() }); }
    catch (err) { if (!isNotFound(err)) throw err; }
    await AlienDBMobile.create({ name, tables: coreSchema(1), durabilityMode: 'normal', heapBudget: 8n * 1024n * 1024n, replicaId, profile: 'full', ...this._transportOpts() });
    const db = await AlienDBMobile.open({ name, profile: 'full', ...this._transportOpts() });
    if (isCreator) await db.syncCreateGroup(SYNC_GROUP_ID); else await db.syncJoin(SYNC_GROUP_ID);
    await db.write(seedRows, { physicalTimeMs: seedTimeMs });
    return db;
  }

  async _recoverReplicaPkCounters() {
    const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
    let maxPk = 98n;
    for (const n of notesA) if (n.pk > maxPk) maxPk = n.pk;
    for (const n of notesB) if (n.pk > maxPk) maxPk = n.pk;
    const nextA = coreRun((c) => c.e.pg_recover_pk_lane_a(maxPk));
    if (nextA < 0n) throw new AlienDBError('capacity-exceeded', 'replica note PK lane exhausted');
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
    if (useOpfs) { this.isOpfs = true; this.host = null; this.storageMode = 'OPFS SyncAccessHandle'; }
    else {
      const mem = this._inMemoryProvider ?? createInMemoryOpfsProvider();
      this.host = new AlienDBWorkerHost({ storage: mem.storage, locks: mem.locks, wasmModules: { full: await this._compileFullWasmAsync() }, reqBufBytes: 4 * 1024 * 1024, respBufBytes: 2 * 1024 * 1024 });
      this.isOpfs = false; this.storageMode = 'In-Memory Fallback';
    }
    await this._openOrSeedCatalog(opts.initialDocs, opts.initialVecDocs);
    await this._initSyncReplicas();
  }

  async boot({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    const t0 = nowMs();
    this.fallbackReason = this.fallbackMessage = null;
    await this._ensureCoreWasm();
    await this._ensureFullWasmBytes();
    if (this._canTryOpfsWorker()) {
      try { await withDeadline(this._bootWithBackend(true, { initialDocs, initialVecDocs }), this._opfsTimeoutMs, 'OPFS Worker boot'); }
      catch (err) {
        this.fallbackReason = errorCodeOf(err);
        this.fallbackMessage = err instanceof Error ? err.message : String(err);
        await this._closeMainHandles();
        AlienDBMobile.disposeSharedWorker();
        this.isOpfs = false; this.host = null;
        await this._bootWithBackend(false, { initialDocs, initialVecDocs });
      }
    } else {
      if (this._preferOpfsWorker) { this.fallbackReason = 'opfs-unavailable'; this.fallbackMessage = 'OPFS SyncAccessHandle or Web Locks unavailable in this context'; }
      await this._bootWithBackend(false, { initialDocs, initialVecDocs });
    }
    this.timings.bootMs = nowMs() - t0;
    return { storageMode: this.storageMode, isOpfs: this.isOpfs, fallbackReason: this.fallbackReason, fallbackMessage: this.fallbackMessage, docCount: this.docCount, vecCount: this.vecCount, bootMs: this.timings.bootMs };
  }

  async resetPlayground({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    return await this._enqueue('_p3Queue', async () => {
      this._catalogGen++;
      if (this._scalePromise) try { await this._scalePromise; } catch {}
      await this.toggleSeal(false);
      await this._closeMainHandles();
      this._pausedPassId = null; this._syncDirty = false; this._p3MutationGen++;
      for (const name of [PLAYGROUND_CATALOG_DB, PLAYGROUND_REP_A_DB, PLAYGROUND_REP_B_DB]) {
        try { await AlienDBMobile.destroy(name, this._transportOpts()); } catch (err) { if (!isNotFound(err)) throw err; }
      }
      const t0 = nowMs();
      await this._openOrSeedCatalog(initialDocs, initialVecDocs);
      await this._initSyncReplicas();
      return { storageMode: this.storageMode, isOpfs: this.isOpfs, docCount: this.docCount, vecCount: this.vecCount, resetMs: nowMs() - t0 };
    });
  }

  async scaleCorpusTo(targetCount = 10000, onProgress = null) {
    if (this._scalePromise) { if (this._scaleTarget >= targetCount) return await this._scalePromise; await this._scalePromise; }
    if (this.docCount >= targetCount) return { docCount: this.docCount, elapsedMs: 0, cancelled: false };
    const myGen = this._catalogGen, db = this.catalogDb, t0 = nowMs();
    const run = (async () => {
      let sinceFlush = 0;
      for (let i = this.docCount; i < targetCount; i += 250) {
        if (this._catalogGen !== myGen || !db || db.closed) return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: true };
        const batchLen = Math.min(250, targetCount - i);
        const ops = generateCatalogSlice(i, batchLen).map((d) => ({ kind: 'insert', tableId: 1n, row: { pk: d.pk, values: [d.pk, d.title, d.category, d.summary, d.popularity] } }));
        await db.write(ops);
        if (this._catalogGen !== myGen || db.closed) return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: true };
        this.docCount = i + batchLen; sinceFlush += ops.length;
        if (sinceFlush >= 1000) { await db.maintain([11n, 1n]); sinceFlush = 0; }
        if (typeof onProgress === 'function' && this._catalogGen === myGen) onProgress(this.docCount, targetCount);
      }
      if (sinceFlush > 0 && this._catalogGen === myGen && db && !db.closed) await db.maintain([11n, 1n]);
      return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: this._catalogGen !== myGen };
    })();
    this._scalePromise = run; this._scaleTarget = targetCount;
    try { return await run; } finally { if (this._scalePromise === run) { this._scalePromise = null; this._scaleTarget = 0; } }
  }

  async _hydrateHits(rawHits, isStale, withPop) {
    const hits = [];
    for (const h of rawHits) {
      const row = await this.catalogDb.get(1n, h.pk);
      if (isStale && isStale()) return null;
      if (row) hits.push(withPop ? { pk: h.pk, score: h.score, title: row.values[1], category: row.values[2], summary: row.values[3], popularity: row.values[4] } : { pk: h.pk, score: h.score, title: row.values[1], category: row.values[2], summary: row.values[3] });
    }
    return isStale && isStale() ? null : hits;
  }

  async searchBm25(query, k = 6n, isStale = null) {
    const clean = String(query || '').trim();
    if (!clean) return { query: '', hits: [], totalReturned: 0, latencyMs: 0 };
    const t0 = nowMs(), res = await this.catalogDb.search({ tableId: 1n, query: clean, k: BigInt(k), allPrefix: true });
    if (isStale && isStale()) return null;
    const latencyMs = nowMs() - t0, hits = await this._hydrateHits(res.hits, isStale, true);
    if (hits === null) return null;
    this.timings.bm25Ms = latencyMs;
    return { query: clean, hits, totalReturned: res.hits.length, latencyMs };
  }

  async searchVectorOrHybrid(query, mode = 'hybrid', k = 5n, isStale = null) {
    const clean = String(query || '').trim(), kBig = BigInt(k), t0 = nowMs();
    let rawHits = [];
    if (mode === 'bm25') { if (clean) rawHits = (await this.catalogDb.search({ tableId: 1n, query: clean, k: kBig, allPrefix: true })).hits; }
    else if (mode === 'vector') rawHits = await this.catalogDb.vectorSearch({ structId: 100n, vector: embedText32(clean), k: kBig, efSearch: 32n, exact: false });
    else {
      const qVec = embedText32(clean), bm25 = clean ? await this.catalogDb.search({ tableId: 1n, query: clean, k: 20n, allPrefix: true }) : { hits: [] };
      if (isStale && isStale()) return null;
      rawHits = await this.catalogDb.vectorSearch({ structId: 100n, vector: qVec, k: kBig, efSearch: 32n, exact: false, bm25Pks: bm25.hits.map((h) => h.pk), rrfK: 60.0 });
    }
    if (isStale && isStale()) return null;
    const latencyMs = nowMs() - t0, hits = await this._hydrateHits(rawHits, isStale, false);
    if (hits === null) return null;
    this.timings[mode === 'vector' ? 'vecMs' : mode === 'hybrid' ? 'rrfMs' : 'bm25Ms'] = latencyMs;
    return { mode, query: clean, hits, latencyMs };
  }

  async listReplicaNotes(which) {
    const all = [];
    await paginateScanAll(which === 'A' ? this.repA : this.repB, 64n, (r) => all.push({ pk: r.pk, title: r.values[1], body: r.values[2], author: r.values[3] }));
    return all;
  }

  async addReplicaNote(which, title, body) {
    const cleanTitle = validateTextInput(0, title), cleanBody = validateTextInput(1, body);
    return await this._enqueue('_p3Queue', async () => {
      const db = which === 'A' ? this.repA : this.repB, pk = which === 'A' ? this.nextNotePkA : this.nextNotePkB;
      this.syncClockMs += 10n;
      await db.write([{ kind: 'insert', tableId: 1n, row: { pk, values: [pk, cleanTitle, cleanBody, `Replica ${which}`] } }], { physicalTimeMs: this.syncClockMs });
      if (which === 'A') this.nextNotePkA += 2n; else this.nextNotePkB += 2n;
      this._p3MutationGen++; if (this._syncActive) this._syncDirty = true;
      return { pk, notes: await this.listReplicaNotes(which) };
    });
  }

  async editReplicaNote(which, pk, newBody) {
    const cleanBody = validateTextInput(2, newBody);
    return await this._enqueue('_p3Queue', async () => {
      const db = which === 'A' ? this.repA : this.repB;
      this.syncClockMs += 10n;
      await db.write([{ kind: 'update', tableId: 1n, pk: BigInt(pk), patches: [[2n, cleanBody], [3n, `Replica ${which} (edited)`]] }], { physicalTimeMs: this.syncClockMs });
      this._p3MutationGen++; if (this._syncActive) this._syncDirty = true;
      return await this.listReplicaNotes(which);
    });
  }

  async _runSingleSyncPass(maxRounds, roundBudget) {
    const passId = this._pausedPassId ?? this.syncPassSeq++;
    let wireBytes = 0, rounds = 0;
    const nextBudget = () => BigInt(coreRun((c) => c.e.pg_sync_next_budget(Number(roundBudget), maxRounds, rounds)));
    let stepA = await this.repA.syncPass('repB', passId, nextBudget());
    while (rounds < maxRounds) {
      if (stepA.kind === 1n && stepA.wire instanceof Uint8Array && stepA.wire.byteLength > 0) {
        wireBytes += stepA.wire.byteLength; this.syncClockMs += 5n;
        const respB = await this.repB.syncStep({ role: 0n, peerId: 'repA', wire: stepA.wire, physicalTimeMs: this.syncClockMs, maxRespRows: 256n });
        if (!(respB.responseWire instanceof Uint8Array)) break;
        wireBytes += respB.responseWire.byteLength; this.syncClockMs += 5n;
        stepA = await this.repA.syncStep({ role: 1n, peerId: 'repB', wire: respB.responseWire, physicalTimeMs: this.syncClockMs, maxRespRows: 256n });
        rounds++;
      } else if (stepA.kind === 3n) stepA = await this.repA.syncPass('repB', passId, nextBudget());
      else break;
    }
    const paused = stepA.kind === 3n || (stepA.kind === 1n && rounds >= maxRounds);
    this._pausedPassId = paused ? passId : null;
    return { passId, stepA, paused, rounds, wireBytes };
  }

  async syncReplicas({ maxRounds = 128, roundBudget = 16n } = {}) {
    if (this._activeSyncPromise && this._activeSyncGen === this._p3MutationGen) return await this._activeSyncPromise;
    const startGen = this._p3MutationGen;
    const p = this._enqueue('_p3Queue', async () => {
      const t0 = nowMs(); this._syncActive = true;
      let totalWire = 0, totalRounds = 0, lastPass = null, passes = 0;
      try {
        do { this._syncDirty = false; lastPass = await this._runSingleSyncPass(maxRounds, roundBudget); totalWire += lastPass.wireBytes; totalRounds += lastPass.rounds; passes++; }
        while (!lastPass.paused && this._syncDirty && passes < 4);
      } finally { this._syncActive = false; }
      const latencyMs = nowMs() - t0; this.timings.syncMs = latencyMs;
      const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
      const rowsEq = notesA.length === notesB.length && notesA.every((a, i) => a.pk === notesB[i].pk && a.title === notesB[i].title && a.body === notesB[i].body && a.author === notesB[i].author);
      const code = coreRun((c) => c.e.pg_sync_status_code(lastPass.paused ? 1 : 0, Number(lastPass.stepA.kind), rowsEq ? 1 : 0));
      return { status: ['diverged', 'converged', 'paused'][code], converged: code === 1, paused: code === 2, passId: lastPass.passId, rounds: totalRounds, wireBytes: totalWire, latencyMs, notesA, notesB };
    });
    this._activeSyncPromise = p; this._activeSyncGen = startGen;
    try { return await p; } finally { if (this._activeSyncPromise === p) { this._activeSyncPromise = null; this._activeSyncGen = -1; } }
  }

  async _loadSealWasmOnce() {
    if (this._sealWasmMod && this._sealWasmBytes) return { bytes: this._sealWasmBytes, mod: this._sealWasmMod };
    if (!this._sealLoadPromise) {
      this._sealLoadPromise = (async () => {
        let bytes = null;
        if (typeof this._loadSealWasm === 'function') bytes = await this._loadSealWasm();
        else if (this._sealWasmUrl) { const r = await fetch(this._sealWasmUrl); if (!r.ok) throw new Error(`Failed to fetch profile_seal.wasm (${r.status})`); bytes = new Uint8Array(await r.arrayBuffer()); }
        else throw new AlienDBError('unsupported-profile', 'profile_seal.wasm loader or URL not configured');
        const owned = this._verifyIntegrity
          ? (await verifyWasmIntegrity(bytes, this.manifest?.modules?.profile_seal ?? null, 'profile_seal.wasm')).owned
          : new Uint8Array(bytes);
        const mod = await WebAssembly.compile(owned);
        this._sealWasmBytes = owned; this._sealWasmMod = mod; this.sealLoadedBytes = owned.byteLength;
        const gz = this.manifest?.modules?.profile_seal?.gzip9_bytes;
        this.sealGzipBytes = Number.isSafeInteger(gz) && gz > 0 ? gz : 0;
        return { bytes, mod };
      })().catch((err) => { this._sealLoadPromise = null; throw err; });
    }
    return await this._sealLoadPromise;
  }

  async _teardownSealedDbLocked() {
    const db = this.sealedDb;
    this.sealedDb = this._sealHost = this._lastSealedEnv = null; this.sealEnabled = false;
    if (db && !db.closed) try { await db.close(); } catch {}
    this._wipeSealKeys();
  }

  async _writeSealedRecordLocked(secretText, startMs = null) {
    if (!this.sealedDb || this.sealedDb.closed) throw new AlienDBError('invalid-state', 'ephemeral sealed database is not active');
    const text = validateTextInput(3, secretText), t0 = startMs ?? nowMs(), rev = this._sealRev++;
    await this.sealedDb.write([{ kind: 'upsert', tableId: 1n, row: { pk: 1n, values: [1n, text, rev] } }], { flush: true });
    const ck = await this.sealedDb.maintainCheckpoint(), row = await this.sealedDb.get(1n, 1n);
    const rawAdmc = makeSampleAdmcFrame(SEAL_GROUP_ID, 1), sealedEnv = await this.sealedDb.syncSeal(1, rawAdmc);
    if ((await this.sealedDb.syncOpen(1, sealedEnv)).byteLength !== rawAdmc.byteLength) throw new AlienDBError('auth-failed', 'sealed ADMC round-trip length mismatch');
    this._lastSealedEnv = sealedEnv;
    const latencyMs = nowMs() - t0; this.timings.sealMs = latencyMs;
    return {
      sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes, manifestGeneration: ck.manifestGeneration,
      readback: row ? row.values[1] : null, revision: row ? row.values[2] : 0n, sealedEnv, sealedHex: formatHexPreview(sealedEnv, 48), latencyMs,
    };
  }

  async toggleSeal(enabled, secretText = 'Demo encrypted sample payload #42 (ephemeral in-memory)') {
    return await this._enqueue('_sealQueue', async () => {
      if (!enabled) { await this._teardownSealedDbLocked(); return { enabled: false, sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes }; }
      const t0 = nowMs();
      await this._teardownSealedDbLocked();
      let prov = null;
      try {
        const [{ mod: sealMod }, fullMod] = await Promise.all([this._loadSealWasmOnce(), this._compileFullWasmAsync()]);
        this._sealCfg = { dbId: makeRandomKey32(), dekAtRest: makeRandomKey32(), groupId: SEAL_GROUP_ID, dekSync: makeRandomKey32() };
        const mem = createInMemoryOpfsProvider();
        this._sealHost = new AlienDBWorkerHost({ storage: mem.storage, locks: mem.locks, wasmModules: { full: fullMod }, reqBufBytes: 4 * 1024 * 1024, respBufBytes: 2 * 1024 * 1024 });
        const opt = { host: this._sealHost, env: IN_MEMORY_ENV, seal: this._sealCfg, sealWasmBytes: sealMod };
        await AlienDBMobile.create({ name: PLAYGROUND_SEALED_DB, tables: coreSchema(2), durabilityMode: 'full', heapBudget: 8n * 1024n * 1024n, profile: 'full', ...opt });
        prov = await AlienDBMobile.open({ name: PLAYGROUND_SEALED_DB, profile: 'full', requireWritable: true, ...opt });
        this.sealedDb = prov; this._sealRev = 1n;
        const res = await this._writeSealedRecordLocked(secretText, t0);
        this.sealEnabled = true;
        return { enabled: true, ...res };
      } catch (err) {
        if (prov && !prov.closed) try { await prov.close(); } catch {}
        await this._teardownSealedDbLocked();
        throw err;
      }
    });
  }

  async writeSealedRecord(secretText, startMs = null) { return await this._enqueue('_sealQueue', () => this._writeSealedRecordLocked(secretText, startMs)); }

  async testSealTamper() {
    return await this._enqueue('_sealQueue', async () => {
      if (!this.sealedDb || this.sealedDb.closed || !this._lastSealedEnv) throw new AlienDBError('invalid-state', 'enable ADME v1 seal before testing tamper detection');
      const tampered = this._lastSealedEnv.slice();
      tampered[tampered.byteLength - 1] ^= 0x01;
      try { await this.sealedDb.syncOpen(1, tampered); return { rejected: false, code: 'unexpected-accept', message: 'Tampered envelope was accepted' }; }
      catch (err) { if (err instanceof AlienDBError && err.code === 'auth-failed') return { rejected: true, code: err.code, message: err.message }; throw err; }
    });
  }

  async runMicroBenchmark(iters = 20, query = 'offline encrypted sync') {
    if (!Number.isSafeInteger(iters) || iters < 1 || iters > MEDIAN_MAX_N) {
      throw new AlienDBError('bad-argument', `iters must be an integer in [1, ${MEDIAN_MAX_N}]`);
    }
    const qText = String(query || 'offline encrypted sync').trim() || 'offline encrypted sync', qVec = embedText32(qText);
    const bm25 = [], vec = [], rrf = [];
    for (let i = 0; i < iters; i++) {
      let t = nowMs(); await this.catalogDb.search({ tableId: 1n, query: qText, k: 6n, allPrefix: true }); bm25.push(nowMs() - t);
      t = nowMs(); await this.catalogDb.vectorSearch({ structId: 100n, vector: qVec, k: 5n, efSearch: 32n, exact: false }); vec.push(nowMs() - t);
      t = nowMs(); const bm = await this.catalogDb.search({ tableId: 1n, query: qText, k: 20n, allPrefix: true });
      await this.catalogDb.vectorSearch({ structId: 100n, vector: qVec, k: 5n, efSearch: 32n, exact: false, bm25Pks: bm.hits.map((h) => h.pk), rrfK: 60.0 });
      rrf.push(nowMs() - t);
    }
    this.timings.bm25Ms = coreMedian(bm25); this.timings.vecMs = coreMedian(vec); this.timings.rrfMs = coreMedian(rrf);
    return { query: qText, bm25Ms: this.timings.bm25Ms, vecMs: this.timings.vecMs, rrfMs: this.timings.rrfMs };
  }

  async dispose() {
    await this._enqueue('_sealQueue', () => this._teardownSealedDbLocked());
    await this._closeMainHandles();
    if (this.isOpfs) AlienDBMobile.disposeSharedWorker();
  }
}

// Razor-Thin Browser DOM Wiring (Active Only Inside index.html)
const el = (tag, cls, txt) => { const n = document.createElement(tag); if (cls) n.className = cls; if (txt !== undefined) n.textContent = txt; return n; };

export function renderScorecardBars(container, manifest, sealLoaded) {
  container.textContent = '';
  const sc = coreScorecardData(manifest, sealLoaded);
  if (!sc) { container.append(el('div', 'result-empty', 'Verified Wasm footprint manifest unavailable.')); return; }
  for (const r of sc.rows) {
    const row = el('div', 'bar-row'), meta = el('div', 'bar-meta');
    meta.append(el('span', 'bar-name', r.name), el('span', 'bar-size', r.sizeText));
    const prog = Object.assign(document.createElement('progress'), { className: `bar-progress ${r.cls}`.trim(), max: sc.maxBytes, value: r.bytes === null ? 0 : r.bytes });
    row.append(meta, prog); container.append(row);
  }
}

function renderResultList(ul, hits, scoreLabel) {
  ul.textContent = '';
  if (!hits || hits.length === 0) { ul.append(el('li', 'result-empty', 'No matching documents. Try another query or chip.')); return; }
  for (const h of hits) {
    const li = el('li', 'result-item'), top = el('div', 'result-top');
    top.append(el('span', 'result-title', h.title), el('span', 'result-score', `${scoreLabel} ${Number(h.score).toFixed(3)}`));
    li.append(top, el('div', 'result-meta', `[${h.category}] #${h.pk} -- ${h.summary}`));
    ul.append(li);
  }
}

function renderReplicaNotes(ul, countEl, notes, which, onQuickEdit) {
  ul.textContent = '';
  countEl.textContent = `${notes.length} note${notes.length === 1 ? '' : 's'}`;
  for (const n of notes) {
    const li = el('li', 'note-item'), top = el('div', 'note-top'), act = el('div', 'note-actions');
    top.append(el('span', 'note-title', n.title), el('span', 'result-score', `pk=${n.pk}`));
    const editBtn = Object.assign(el('button', 'btn btn-mini', 'Edit'), { type: 'button' });
    editBtn.addEventListener('click', () => onQuickEdit(which, n));
    act.append(el('span', '', `By ${n.author}`), editBtn);
    li.append(top, el('div', 'note-body', n.body), act);
    ul.append(li);
  }
}

export async function initBrowserPlayground() {
  const $ = (id) => document.getElementById(id);
  const errBanner = $('error-banner');
  const showError = (m) => { errBanner.textContent = m; errBanner.hidden = false; };
  const guard = (fn) => async (...a) => { try { errBanner.textContent = ''; errBanner.hidden = true; return await fn(...a); } catch (e) { showError(e instanceof Error ? e.message : String(e)); return null; } };
  const BOOT_IDS = ['btn-scale-10k', 'search-input', 'hybrid-input', 'offline-toggle', 'btn-sync-replicas', 'btn-reset-playground', 'rep-a-title', 'rep-a-body', 'btn-rep-a-submit', 'rep-b-title', 'rep-b-body', 'btn-rep-b-submit', 'seal-toggle', 'btn-run-bench'];
  const setBootEnabled = (on) => { for (const id of BOOT_IDS) if ($(id)) $(id).disabled = !on; document.querySelectorAll('.chip[data-query], .mode-btn[data-mode], .hybrid-chip[data-hquery]').forEach((x) => { x.disabled = !on; }); };
  setBootEnabled(false);

  let rawManifest = null, manifest = null;
  try {
    const r = await fetch('./playground_manifest.json');
    if (!r.ok) throw new Error(`Failed to fetch playground_manifest.json (${r.status})`);
    rawManifest = await r.json();
    if (!isValidMeta(rawManifest?.modules?.playground_core)) throw new AlienDBError('integrity-error', 'playground_manifest.json missing valid playground_core metadata');
    const cr = await fetch(new URL('./playground_core.wasm', import.meta.url).href);
    if (!cr.ok) throw new Error(`Failed to fetch playground_core.wasm (${cr.status})`);
    await ensurePlaygroundCoreLoaded({ bytes: new Uint8Array(await cr.arrayBuffer()), expectedMeta: rawManifest.modules.playground_core, verifyIntegrity: true });
    manifest = validateManifest(rawManifest);
    if (!manifest) throw new AlienDBError('integrity-error', 'playground_manifest.json failed schema validation');
  } catch (err) {
    $('boot-status').textContent = 'Error'; $('boot-status').className = 'pill pill-error';
    showError(`Boot failed: ${err instanceof Error ? err.message : String(err)}`);
    return null;
  }

  $('t-wasm-size').textContent = coreWasmSizeLabel(manifest.modules.profile_full.bytes, manifest.modules.profile_full.gzip9_bytes ?? -1);
  const ctrl = new PlaygroundController({
    manifest,
    fullWasmUrl: new URL('./profile_full.wasm', import.meta.url).href,
    sealWasmUrl: new URL('./profile_seal.wasm', import.meta.url).href,
    preferOpfsWorker: true,
  });
  const searchCoord = createSearchCoordinator(ctrl);
  let activeMode = 'hybrid';

  const updateTelemetry = (ms) => {
    $('t-last-latency').textContent = formatLatency(ms);
    for (const [k, id] of [['bootMs', 'm-boot'], ['bm25Ms', 'm-bm25'], ['vecMs', 'm-vec'], ['rrfMs', 'm-rrf'], ['syncMs', 'm-sync'], ['sealMs', 'm-seal']]) {
      if (ctrl.timings[k] !== null) $(id).textContent = formatLatency(ctrl.timings[k]);
    }
  };
  const syncSealUi = () => {
    const on = ctrl.sealEnabled;
    $('seal-toggle').checked = on; $('seal-controls').hidden = !on; $('seal-off-note').hidden = on;
    $('seal-secret-input').disabled = $('btn-seal-write').disabled = $('btn-tamper-test').disabled = !on;
    if (!on) {
      const ui = coreSealUi(ctrl.sealLoadedBytes, ctrl.sealGzipBytes, false);
      $('p4-manifest-gen').textContent = $('p4-readback').textContent = $('p4-hex-preview').textContent = '--';
      $('p4-env-len').textContent = '0 B'; $('p4-tamper-status').textContent = 'Not tested yet';
      $('p4-seal-bytes').textContent = ui.sizeText; $('p4-module-badge').textContent = ui.badge;
      $('p4-module-badge').className = 'pill pill-info'; $('t-seal-status').textContent = ui.telemetry;
      renderScorecardBars($('footprint-bars'), manifest, false);
    }
  };
  const renderSealResult = (res) => {
    const ui = coreSealUi(res.sealLoadedBytes, res.sealGzipBytes, true);
    $('p4-module-badge').textContent = ui.badge; $('p4-module-badge').className = 'pill pill-ready';
    $('p4-seal-bytes').textContent = ui.sizeText; $('t-seal-status').textContent = ui.telemetry;
    $('p4-manifest-gen').textContent = String(res.manifestGeneration); $('p4-readback').textContent = `${res.readback} (rev ${res.revision})`;
    $('p4-env-len').textContent = `${res.sealedEnv.byteLength} B`; $('p4-hex-preview').textContent = res.sealedHex;
    renderScorecardBars($('footprint-bars'), manifest, true); updateTelemetry(res.latencyMs);
  };
  const runPanel1 = async (q) => {
    const out = await searchCoord.runBm25(q, 6n); if (out.stale) return;
    const res = out.result;
    $('p1-query-echo').textContent = res.query ? `"${res.query}"` : '(empty)';
    $('p1-hit-count').textContent = String(res.totalReturned); $('p1-latency').textContent = formatLatency(res.latencyMs);
    renderResultList($('p1-results'), res.hits, 'BM25'); updateTelemetry(res.latencyMs);
  };
  const runPanel2 = async (q, mode) => {
    activeMode = mode;
    const out = await searchCoord.runHybrid(q, mode, 5n); if (out.stale) return;
    const res = out.result;
    $('p2-mode-label').textContent = { bm25: 'BM25 Only', vector: 'Vector ANN (HNSW)', hybrid: 'Hybrid RRF' }[out.mode];
    $('p2-latency').textContent = formatLatency(res.latencyMs);
    renderResultList($('p2-results'), res.hits, { bm25: 'BM25', vector: 'HNSW', hybrid: 'RRF' }[out.mode]);
    updateTelemetry(res.latencyMs);
  };
  const refreshReplicas = async (stateText = null) => {
    const [notesA, notesB] = await Promise.all([ctrl.listReplicaNotes('A'), ctrl.listReplicaNotes('B')]);
    const onEdit = guard(async (w, note) => {
      await ctrl.editReplicaNote(w, note.pk, `${note.body.split(' [edited')[0]} [edited on ${w} @ ${new Date().toLocaleTimeString()}]`);
      await refreshReplicas('Diverged'); if (!$('offline-toggle').checked) await runSync();
    });
    renderReplicaNotes($('rep-a-list'), $('rep-a-count'), notesA, 'A', onEdit);
    renderReplicaNotes($('rep-b-list'), $('rep-b-count'), notesB, 'B', onEdit);
    if (stateText) $('p3-state').textContent = stateText;
  };
  const runSync = async () => {
    const btn = $('btn-sync-replicas'); btn.disabled = true; btn.textContent = 'Syncing...';
    try {
      const res = await ctrl.syncReplicas(), lbl = res.paused ? 'Paused / Resume' : res.converged ? 'Converged' : 'Diverged';
      $('p3-state').textContent = lbl; $('p3-wire').textContent = formatBytes(res.wireBytes);
      $('p3-rounds').textContent = String(res.rounds); $('p3-latency').textContent = formatLatency(res.latencyMs);
      await refreshReplicas(lbl); updateTelemetry(res.latencyMs);
    } finally { btn.disabled = false; btn.textContent = ctrl._pausedPassId !== null ? 'Resume Sync (ADMC v1)' : 'Sync Replicas (ADMC v1)'; }
  };

  const searchInput = $('search-input'), hybridInput = $('hybrid-input');
  searchInput.addEventListener('input', guard(async () => {
    document.querySelectorAll('.chip[data-query]').forEach((c) => c.classList.toggle('active', c.dataset.query === searchInput.value.trim()));
    await runPanel1(searchInput.value);
  }));
  document.querySelectorAll('.chip[data-query]').forEach((c) => c.addEventListener('click', guard(async () => {
    searchInput.value = c.dataset.query;
    document.querySelectorAll('.chip[data-query]').forEach((x) => x.classList.toggle('active', x === c));
    await runPanel1(c.dataset.query);
  })));
  $('btn-scale-10k').addEventListener('click', guard(async () => {
    const btn = $('btn-scale-10k'); btn.disabled = true; btn.textContent = 'Seeding 10,000...'; let done = false;
    try {
      const res = await ctrl.scaleCorpusTo(10000, (d, tot) => { $('t-doc-count').textContent = `${d.toLocaleString()} / ${tot.toLocaleString()}`; });
      if (!res.cancelled) { $('t-doc-count').textContent = res.docCount.toLocaleString(); btn.textContent = `10,000 Docs Ready (${formatLatency(res.elapsedMs)})`; done = true; await runPanel1(searchInput.value); }
    } finally { if (!done) { btn.disabled = ctrl.docCount >= 10000; btn.textContent = 'Seed 10,000 Docs'; } }
  }));
  hybridInput.addEventListener('input', guard(() => runPanel2(hybridInput.value, activeMode)));
  document.querySelectorAll('.mode-btn[data-mode]').forEach((b) => b.addEventListener('click', guard(async () => {
    document.querySelectorAll('.mode-btn[data-mode]').forEach((x) => x.classList.toggle('active', x === b));
    await runPanel2(hybridInput.value, b.dataset.mode);
  })));
  document.querySelectorAll('.hybrid-chip[data-hquery]').forEach((c) => c.addEventListener('click', guard(async () => {
    hybridInput.value = c.dataset.hquery; await runPanel2(c.dataset.hquery, activeMode);
  })));
  for (const [w, pfx] of [['A', 'rep-a'], ['B', 'rep-b']]) {
    $(`form-${pfx}`).addEventListener('submit', guard(async (ev) => {
      ev.preventDefault(); const t = $(`${pfx}-title`).value, b = $(`${pfx}-body`).value; if (!t.trim()) return;
      const btn = $(`btn-${pfx}-submit`); btn.disabled = true;
      try { await ctrl.addReplicaNote(w, t, b); $(`${pfx}-title`).value = $(`${pfx}-body`).value = ''; await refreshReplicas('Diverged'); if (!$('offline-toggle').checked) await runSync(); }
      finally { btn.disabled = false; }
    }));
  }
  $('btn-sync-replicas').addEventListener('click', guard(runSync));
  $('btn-reset-playground').addEventListener('click', guard(async () => {
    const btn = $('btn-reset-playground'), sc = $('btn-scale-10k'), bn = $('btn-run-bench');
    btn.disabled = sc.disabled = bn.disabled = true; btn.textContent = 'Resetting...';
    searchCoord.invalidatePanel1(); searchCoord.invalidatePanel2();
    try {
      const res = await ctrl.resetPlayground({ initialDocs: 1000, initialVecDocs: 256 });
      $('t-doc-count').textContent = res.docCount.toLocaleString(); $('p2-vec-count').textContent = `${res.vecCount} x 32-dim HNSW`;
      sc.textContent = 'Seed 10,000 Docs'; $('btn-sync-replicas').textContent = 'Sync Replicas (ADMC v1)';
      syncSealUi(); await runPanel1(searchInput.value); await runPanel2(hybridInput.value, activeMode); await refreshReplicas('Diverged (Reset)');
    } finally { btn.disabled = bn.disabled = false; sc.disabled = ctrl.docCount >= 10000; btn.textContent = 'Reset Data'; }
  }));
  $('seal-toggle').addEventListener('change', guard(async (ev) => {
    const t = ev.target; t.disabled = $('seal-secret-input').disabled = $('btn-seal-write').disabled = $('btn-tamper-test').disabled = true;
    try { const res = await ctrl.toggleSeal(t.checked, $('seal-secret-input').value); syncSealUi(); if (ctrl.sealEnabled) { $('p4-tamper-status').textContent = 'Ready to verify'; renderSealResult(res); } }
    catch (err) { syncSealUi(); throw err; } finally { t.disabled = false; }
  }));
  $('seal-form').addEventListener('submit', guard(async (ev) => {
    ev.preventDefault(); const btn = $('btn-seal-write'); btn.disabled = true;
    try { renderSealResult(await ctrl.writeSealedRecord($('seal-secret-input').value)); } finally { btn.disabled = !ctrl.sealEnabled; }
  }));
  $('btn-tamper-test').addEventListener('click', guard(async () => {
    const btn = $('btn-tamper-test'); btn.disabled = true;
    try { const res = await ctrl.testSealTamper(); $('p4-tamper-status').textContent = res.rejected && res.code === 'auth-failed' ? 'PASS: Rejected (auth-failed)' : `FAIL: ${res.message || res.code}`; }
    catch (err) { $('p4-tamper-status').textContent = `FAIL: ${err instanceof Error ? err.message : String(err)}`; throw err; }
    finally { btn.disabled = !ctrl.sealEnabled; }
  }));
  $('btn-run-bench').addEventListener('click', guard(async () => {
    const btn = $('btn-run-bench'); btn.disabled = true; btn.textContent = 'Running 20x...';
    try { updateTelemetry((await ctrl.runMicroBenchmark(20)).rrfMs); } finally { btn.textContent = 'Run Live Bench'; btn.disabled = false; }
  }));

  try {
    const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
    const lbl = !boot.isOpfs && boot.fallbackReason ? `${boot.storageMode} (${boot.fallbackReason})` : boot.storageMode;
    $('storage-badge').textContent = $('t-storage-mode').textContent = lbl;
    $('storage-badge').title = boot.fallbackMessage || boot.storageMode;
    $('storage-badge').className = boot.isOpfs ? 'pill pill-ready' : 'pill pill-warn';
    $('t-doc-count').textContent = boot.docCount.toLocaleString();
    $('p2-vec-count').textContent = `${boot.vecCount} x 32-dim HNSW`;
    if (boot.docCount >= 10000) $('btn-scale-10k').textContent = `${boot.docCount.toLocaleString()} Docs Ready`;
    renderScorecardBars($('footprint-bars'), manifest, false); syncSealUi();
    await runPanel1(searchInput.value); await runPanel2(hybridInput.value, activeMode); await refreshReplicas('Ready to Sync');
    setBootEnabled(true); if (boot.docCount >= 10000) $('btn-scale-10k').disabled = true;
    $('boot-status').textContent = `Ready (${formatLatency(boot.bootMs)})`; $('boot-status').className = 'pill pill-ready';
  } catch (err) {
    await ctrl.dispose(); $('boot-status').textContent = 'Error'; $('boot-status').className = 'pill pill-error';
    showError(`Boot failed: ${err instanceof Error ? err.message : String(err)}`);
  }
  return ctrl;
}

if (typeof document !== 'undefined' && document.getElementById('search-input')) initBrowserPlayground();

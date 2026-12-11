/**
 * AlienDB Mobile Interactive Browser Playground Application.
 * Reuses the shipped Web ESM SDK (`./index.mjs`, `./worker.mjs`, `./admp_codec.mjs`) directly
 * with zero duplication, running live `profile_full.wasm` + lazy-loaded `profile_seal.wasm`.
 */

import { AlienDBMobile, AlienDBError, checkPlatformSupport } from './index.mjs';
import { AlienDBWorkerHost } from './worker.mjs';
import { crc32c } from './admp_codec.mjs';

export const VEC_DIM = 32;
export const SYNC_GROUP_ID = 888n;
export const SEAL_GROUP_ID = 42n;
export const PLAYGROUND_CATALOG_DB = 'aliendb_playground_v1_catalog';
export const PLAYGROUND_REP_A_DB = 'aliendb_playground_v1_rep_a';
export const PLAYGROUND_REP_B_DB = 'aliendb_playground_v1_rep_b';
export const PLAYGROUND_SEALED_DB = 'aliendb_playground_v1_sealed_ephemeral';
export const NOTE_TITLE_MAX_BYTES = 256;
export const NOTE_BODY_MAX_BYTES = 512;
export const SEAL_SECRET_MAX_BYTES = 512;
export const DEFAULT_OPFS_BOOT_TIMEOUT_MS = 8000;

const UTF8_ENCODER = new TextEncoder();
const IN_MEMORY_ENV = Object.freeze({
  navigator: Object.freeze({
    storage: Object.freeze({
      persist: async () => false,
    }),
  }),
});

/** Return the exact UTF-8 byte length of a string. */
export function utf8ByteLength(text) {
  return UTF8_ENCODER.encode(String(text ?? '')).byteLength;
}

const SHA256_RE = /^[0-9a-f]{64}$/;

/** Validate playground_manifest.json schema; returns the manifest or null if invalid. */
export function validateManifest(manifest) {
  if (!manifest || typeof manifest !== 'object') return null;
  if (manifest.schema !== 'alien.db_mobile.playground.v1') return null;
  if (!manifest.modules || typeof manifest.modules !== 'object') return null;
  if (!manifest.assets || typeof manifest.assets !== 'object') return null;

  const expectedMods = [
    ['profile_full', 'profile_full.wasm'],
    ['profile_seal', 'profile_seal.wasm'],
  ];
  for (const [key, fname] of expectedMods) {
    const m = manifest.modules[key];
    if (!m || typeof m !== 'object') return null;
    if (m.file !== fname) return null;
    if (!Number.isSafeInteger(m.bytes) || m.bytes <= 0) return null;
    if (typeof m.sha256 !== 'string' || !SHA256_RE.test(m.sha256)) return null;
    if (m.gzip9_bytes !== undefined && (!Number.isSafeInteger(m.gzip9_bytes) || m.gzip9_bytes <= 0)) {
      return null;
    }
  }
  if (manifest.scorecard !== undefined && (manifest.scorecard === null || typeof manifest.scorecard !== 'object')) {
    return null;
  }
  return manifest;
}

async function sha256HexBrowser(bytes) {
  const subtle = globalThis.crypto?.subtle;
  if (!subtle || typeof subtle.digest !== 'function') return null;
  const digest = await subtle.digest('SHA-256', bytes);
  const view = new Uint8Array(digest);
  let hex = '';
  for (let i = 0; i < view.byteLength; i++) {
    hex += view[i].toString(16).padStart(2, '0');
  }
  return hex;
}

/**
 * Verify Wasm module bytes against manifest byte length and SHA-256 (when crypto.subtle is available)
 * before compiling or instantiating.
 */
export async function verifyWasmIntegrity(bytes, expectedMeta, label) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength < 8) {
    throw new AlienDBError('integrity-error', `${label}: invalid Wasm byte buffer`);
  }
  if (!expectedMeta) return;
  if (bytes.byteLength !== expectedMeta.bytes) {
    throw new AlienDBError(
      'integrity-error',
      `${label}: byte length mismatch (got ${bytes.byteLength}, expected ${expectedMeta.bytes})`,
    );
  }
  const actualSha = await sha256HexBrowser(bytes);
  if (actualSha !== null && actualSha !== expectedMeta.sha256) {
    throw new AlienDBError(
      'integrity-error',
      `${label}: SHA-256 mismatch (got ${actualSha}, expected ${expectedMeta.sha256})`,
    );
  }
}

function makeRandomKey32() {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new AlienDBError('unsupported-platform', 'crypto.getRandomValues is required for ephemeral ADME v1 seal keys');
  }
  const b = new Uint8Array(32);
  globalThis.crypto.getRandomValues(b);
  return b;
}

function withDeadline(promise, timeoutMs, label) {
  let timer = null;
  const timeout = new Promise((_, reject) => {
    timer = setTimeout(() => {
      reject(new AlienDBError('timeout', `${label} timed out after ${timeoutMs}ms`));
    }, timeoutMs);
  });
  return Promise.race([promise, timeout]).finally(() => {
    if (timer !== null) clearTimeout(timer);
  });
}

/**
 * Out-of-order search sequence coordinator shared by Browser UI and E2E tests.
 * Guards Panel 1 (BM25 typing/chips/scale refresh) and Panel 2 (input/mode/presets)
 * after every await so stale results, labels, errors, and telemetry never win.
 */
export function createSearchCoordinator(ctrl) {
  let p1Seq = 0;
  let p2Seq = 0;

  return {
    get p1Seq() {
      return p1Seq;
    },
    get p2Seq() {
      return p2Seq;
    },
    invalidatePanel1() {
      return ++p1Seq;
    },
    invalidatePanel2() {
      return ++p2Seq;
    },
    async runBm25(query, k = 6n) {
      const seq = ++p1Seq;
      const isStale = () => seq !== p1Seq;
      try {
        const result = await ctrl.searchBm25(query, k, isStale);
        if (isStale() || result === null) {
          return { stale: true, seq, result: null };
        }
        return { stale: false, seq, result };
      } catch (err) {
        if (isStale()) return { stale: true, seq, result: null };
        throw err;
      }
    },
    async runHybrid(query, mode, k = 5n) {
      const seq = ++p2Seq;
      const isStale = () => seq !== p2Seq;
      try {
        const result = await ctrl.searchVectorOrHybrid(query, mode, k, isStale);
        if (isStale() || result === null) {
          return { stale: true, seq, mode, result: null };
        }
        return { stale: false, seq, mode, result };
      } catch (err) {
        if (isStale()) return { stale: true, seq, mode, result: null };
        throw err;
      }
    },
  };
}

export const CATALOG_SCHEMA = [
  {
    id: 1n,
    name: 'catalog',
    version: 1n,
    pkColumn: 'id',
    syncGranularity: 'local',
    columns: [
      { id: 1n, name: 'id', type: 'i64', nullable: false },
      { id: 2n, name: 'title', type: 'str', nullable: false, maxBytes: 256n },
      { id: 3n, name: 'category', type: 'str', nullable: false, maxBytes: 64n },
      { id: 4n, name: 'summary', type: 'str', nullable: false, maxBytes: 512n },
      { id: 5n, name: 'popularity', type: 'i64', nullable: false },
    ],
  },
];

export const NOTES_SYNC_SCHEMA = [
  {
    id: 1n,
    name: 'notes',
    version: 1n,
    pkColumn: 'id',
    syncGranularity: 'cell',
    columns: [
      { id: 1n, name: 'id', type: 'i64', nullable: false },
      { id: 2n, name: 'title', type: 'str', nullable: false, maxBytes: 256n },
      { id: 3n, name: 'body', type: 'str', nullable: false, maxBytes: 512n },
      { id: 4n, name: 'author', type: 'str', nullable: false, maxBytes: 64n },
    ],
  },
];

export const SEALED_SCHEMA = [
  {
    id: 1n,
    name: 'secrets',
    version: 1n,
    pkColumn: 'id',
    syncGranularity: 'local',
    columns: [
      { id: 1n, name: 'id', type: 'i64', nullable: false },
      { id: 2n, name: 'secret', type: 'str', nullable: false, maxBytes: 512n },
      { id: 3n, name: 'revision', type: 'i64', nullable: false },
    ],
  },
];

// ---------------------------------------------------------------------------
// Deterministic In-Memory OPFS Provider (Automatic Fallback when OPFS Absent)
// ---------------------------------------------------------------------------

function makeDomError(name, msg) {
  const err = new Error(msg);
  err.name = name;
  return err;
}

/**
 * Lightweight zero-dependency in-memory implementation of the browser OPFS + Web Locks
 * interfaces consumed by `OpfsAdapter` and `AlienDBWorkerHost`.
 */
export function createInMemoryOpfsProvider() {
  const root = { kind: 'directory', name: '', children: new Map() };
  const heldLocks = new Set();

  const locks = {
    request(name, options, callback) {
      const opts = typeof options === 'function' ? {} : options || {};
      const cb = typeof options === 'function' ? options : callback;
      if (heldLocks.has(name)) {
        if (opts.ifAvailable) return Promise.resolve().then(() => cb(null));
        return Promise.reject(makeDomError('AbortError', `lock busy: ${name}`));
      }
      heldLocks.add(name);
      return Promise.resolve()
        .then(() => cb({ name, mode: opts.mode || 'exclusive' }))
        .finally(() => {
          heldLocks.delete(name);
        });
    },
  };

  function makeFileHandle(fileNode) {
    return {
      kind: 'file',
      name: fileNode.name,
      async createSyncAccessHandle() {
        if (fileNode.open) {
          throw makeDomError('NoModificationAllowedError', `sync handle locked: ${fileNode.name}`);
        }
        fileNode.open = true;
        let closed = false;
        return {
          getSize() {
            if (closed) throw new Error('sync handle closed');
            return fileNode.bytes.byteLength;
          },
          read(buf, opts = {}) {
            if (closed) throw new Error('sync handle closed');
            const at = opts.at ?? 0;
            const view = buf instanceof Uint8Array
              ? buf
              : new Uint8Array(buf.buffer, buf.byteOffset ?? 0, buf.byteLength);
            if (at >= fileNode.bytes.byteLength) return 0;
            const n = Math.min(view.byteLength, fileNode.bytes.byteLength - at);
            view.set(fileNode.bytes.subarray(at, at + n), 0);
            return n;
          },
          write(buf, opts = {}) {
            if (closed) throw new Error('sync handle closed');
            const at = opts.at ?? 0;
            const src = buf instanceof Uint8Array
              ? buf
              : new Uint8Array(buf.buffer, buf.byteOffset ?? 0, buf.byteLength);
            const end = at + src.byteLength;
            if (end > fileNode.bytes.byteLength) {
              const grown = new Uint8Array(end);
              grown.set(fileNode.bytes, 0);
              fileNode.bytes = grown;
            }
            fileNode.bytes.set(src, at);
            return src.byteLength;
          },
          truncate(newSize) {
            if (closed) throw new Error('sync handle closed');
            if (newSize < fileNode.bytes.byteLength) {
              fileNode.bytes = fileNode.bytes.slice(0, newSize);
            } else if (newSize > fileNode.bytes.byteLength) {
              const grown = new Uint8Array(newSize);
              grown.set(fileNode.bytes, 0);
              fileNode.bytes = grown;
            }
          },
          flush() {
            if (closed) throw new Error('sync handle closed');
          },
          close() {
            if (!closed) {
              closed = true;
              fileNode.open = false;
            }
          },
        };
      },
    };
  }

  function makeDirHandle(dirNode) {
    return {
      kind: 'directory',
      name: dirNode.name,
      async getDirectoryHandle(name, opts = {}) {
        const existing = dirNode.children.get(name);
        if (existing) {
          if (existing.kind !== 'directory') {
            throw makeDomError('TypeMismatchError', `${name} is not a directory`);
          }
          return makeDirHandle(existing);
        }
        if (!opts.create) throw makeDomError('NotFoundError', `${name} not found`);
        const created = { kind: 'directory', name, children: new Map() };
        dirNode.children.set(name, created);
        return makeDirHandle(created);
      },
      async getFileHandle(name, opts = {}) {
        const existing = dirNode.children.get(name);
        if (existing) {
          if (existing.kind !== 'file') {
            throw makeDomError('TypeMismatchError', `${name} is not a file`);
          }
          return makeFileHandle(existing);
        }
        if (!opts.create) throw makeDomError('NotFoundError', `${name} not found`);
        const created = { kind: 'file', name, bytes: new Uint8Array(0), open: false };
        dirNode.children.set(name, created);
        return makeFileHandle(created);
      },
      async removeEntry(name, opts = {}) {
        const existing = dirNode.children.get(name);
        if (!existing) throw makeDomError('NotFoundError', `${name} not found`);
        if (existing.kind === 'directory' && existing.children.size > 0 && !opts.recursive) {
          throw makeDomError('InvalidModificationError', `${name} not empty`);
        }
        dirNode.children.delete(name);
      },
      async *entries() {
        for (const [k, child] of dirNode.children.entries()) {
          yield [k, child.kind === 'directory' ? makeDirHandle(child) : makeFileHandle(child)];
        }
      },
    };
  }

  const storage = {
    async getDirectory() {
      return makeDirHandle(root);
    },
    async estimate() {
      return { quota: 512 * 1024 * 1024, usage: 1024 * 1024 };
    },
  };

  return { storage, locks };
}

// ---------------------------------------------------------------------------
// Deterministic Rich Catalog Corpus & 32-Dim Semantic Embeddings
// ---------------------------------------------------------------------------

const FLAGSHIP_DOCS = [
  ['AlienDB Mobile OPFS Storage Engine', 'Storage', 'Local-first mobile database with OPFS SyncAccessHandle, dual manifest slots, and CRC32C crash recovery.', 995],
  ['Wasm32 Zero-Import Runtime Core', 'Wasm', 'Freestanding wasm32 library compiled without Emscripten or host imports for compact browser cold boot.', 988],
  ['ADMC v1 Merkle-Tree CRDT Sync', 'Sync', 'Cell-level Last-Write-Wins CRDT reconciliation using compact Merkle prefix trees and bounded wire round trips.', 984],
  ['ADME v1 Authenticated Encryption Seal', 'Security', 'Pay-as-you-go XChaCha20-Poly1305 encryption for offline encrypted sync envelopes via lazy profile_seal.wasm.', 980],
  ['HNSW 32-Dim Cosine Vector Sidecar', 'Vector', 'Fast semantic vector index using Hierarchical Navigable Small World ANN graph and ADMV snapshots.', 976],
  ['Instant Keystroke BM25 Prefix Index', 'Search', 'Sub-millisecond pref12 prefix index fused with BM25 term scoring and popularity tie-breaking.', 972],
  ['Hybrid BM25 + Vector Reciprocal Rank Fusion', 'Vector', 'Combines exact lexical BM25 hits and fast semantic vector index neighbors via RRF in one Wasm call.', 968],
  ['Offline-First Local Sync Group Replicas', 'Sync', 'Multi-replica mobile notes support offline encrypted sync and converge deterministically after edits.', 964],
  ['AlienDB Local Profile Size Diet', 'Wasm', 'Compact wasm opfs storage profile ships dramatically smaller than sql.js while keeping WAL durability.', 960],
  ['Tamper-Evident Manifest Generation Fence', 'Security', 'Monotonic manifestGeneration anti-rollback guard rejects stale or tampered encrypted manifests fail-closed.', 956],
  ['AlienDB Web Worker Slot Admission', 'Runtime', 'Strict 4-slot per-worker admission controller with 256 MiB memory cap and trap drain isolation.', 952],
  ['Zero-Copy ADMQ/ADMR Exchange Buffers', 'Wasm', 'Two fixed linear-memory exchange buffers prevent heap fragmentation across thousands of queries.', 948],
  ['Encrypted Sync Keyring Rotation Guide', 'Security', 'Separate DEK at rest and sync group key ensure domain-separated authenticated encryption.', 944],
  ['Vector Quantization and Recall Tuning', 'Vector', 'Configure efSearch and shard promotion thresholds for high-recall mobile semantic search.', 940],
  ['Mobile Safari iOS OPFS Persistence', 'Mobile', 'Adaptive storage negotiation runs OPFS SyncAccessHandle in Dedicated Workers with safe fallback.', 936],
  ['Streaming Live Query Subscriptions', 'Query', 'AsyncIterable live queries emit incremental updates automatically when matching tables commit.', 932],
  ['Write-Ahead Log Torn-Tail Repair', 'Storage', 'Power-safe log replay detects partial frames with CRC32C and rolls back cleanly without corruption.', 928],
  ['Deterministic Sync Conflict Resolution', 'Sync', 'Hybrid Logical Clock timestamps and replica IDs break concurrent cell edit ties deterministically.', 924],
  ['Fast Prefix Autocomplete for 10k Docs', 'Search', 'Incremental search delta flushes compact immutable segments for instant mobile typeahead.', 920],
  ['Lean Wasm32 Strip & Compact Flags', 'Wasm', 'Native compiler --wasm-strip --wasm-compact --wasm-no-eh flags eliminate debug section bloat.', 916],
  ['Vector Filtered ANN with Allowed PKs', 'Vector', 'Pre-filter HNSW candidate sets using relational predicates or BM25 document subsets.', 912],
  ['Authenticated ADME Log Frame Encryption', 'Security', 'Per-log 24-byte CSPRNG salt and frame LSN nonces protect every appended WAL record.', 908],
  ['Cross-Platform Mobile Schema Validation', 'Storage', 'Strict i61 integer range checks, maxBytes bounds, and nullable constraints enforced at write time.', 904],
  ['Adaptive Durability Modes: Full, Normal, None', 'Storage', 'Choose power-safe flush semantics or ultra-fast ephemeral scratch databases per workload.', 900],
];

const CORPUS_PREFIXES = [
  'AlienDB', 'Wasm32', 'OPFS', 'Merkle', 'HNSW', 'BM25', 'ADME', 'ADMC',
  'Local-First', 'Edge', 'Mobile', 'Zero-Copy', 'Offline', 'Encrypted', 'Hybrid', 'Vector',
];

const CORPUS_TOPICS = [
  'Sync Engine', 'Prefix Search', 'Vector Index', 'Sealed Vault', 'WAL Recovery',
  'CRDT Replica', 'Wasm Kernel', 'Query Planner', 'Storage Segment', 'Keyring Manager',
  'Embedding Store', 'Manifest Guard', 'Worker Pool', 'Compact Codec', 'Cache Layer', 'Schema Engine',
];

const CORPUS_CATEGORIES = ['Storage', 'Wasm', 'Sync', 'Security', 'Vector', 'Search', 'Query', 'Mobile'];

const CORPUS_BLURBS = [
  'Optimized for low-latency mobile keystrokes with bounded heap usage and zero external dependencies.',
  'Supports deterministic offline writes, compact binary wire framing, and fast Merkle tree convergence.',
  'Combines 32-dim cosine vector embeddings with BM25 lexical scoring for accurate hybrid search.',
  'Protected by XChaCha20-Poly1305 authenticated encryption and monotonic manifest anti-rollback checks.',
  'Runs inside a freestanding Wasm32 Web Worker backed by OPFS SyncAccessHandle or in-memory fallback.',
  'Built for 10k-document mobile catalogs with instant prefix matching and predictable tail latency.',
];

/** Generate `count` deterministic rich catalog documents for the playground corpus. */
export function generateCatalogDocs(count) {
  const docs = new Array(count);
  for (let i = 0; i < count; i++) {
    const pk = BigInt(i + 1);
    if (i < FLAGSHIP_DOCS.length) {
      const [title, category, summary, pop] = FLAGSHIP_DOCS[i];
      docs[i] = { pk, title, category, summary, popularity: BigInt(pop) };
    } else {
      const p = CORPUS_PREFIXES[(i * 7) % CORPUS_PREFIXES.length];
      const t = CORPUS_TOPICS[(i * 11 + Math.floor(i / 16)) % CORPUS_TOPICS.length];
      const cat = CORPUS_CATEGORIES[(i * 5) % CORPUS_CATEGORIES.length];
      const blurb = CORPUS_BLURBS[(i * 3) % CORPUS_BLURBS.length];
      const rev = (i % 97) + 1;
      docs[i] = {
        pk,
        title: `${p} ${t} #${i + 1} (v${rev})`,
        category: cat,
        summary: `${blurb} Profile tag: ${p.toLowerCase()} ${cat.toLowerCase()} note-${i + 1}.`,
        popularity: BigInt(900 - (i % 850)),
      };
    }
  }
  return docs;
}

const CONCEPT_GROUPS = [
  ['alien', 'aliendb', 'database', 'db', 'mobile', 'local', 'edge'],
  ['wasm', 'wasm32', 'webassembly', 'compact', 'strip', 'binary', 'footprint', 'sql'],
  ['opfs', 'storage', 'wal', 'manifest', 'disk', 'persist', 'durability', 'recovery', 'segment'],
  ['sync', 'merkle', 'crdt', 'replica', 'offline', 'converge', 'admc', 'conflict', 'wire'],
  ['encrypt', 'encrypted', 'seal', 'adme', 'security', 'crypto', 'xchacha', 'keyring', 'tamper', 'auth'],
  ['vector', 'hnsw', 'ann', 'cosine', 'embedding', 'semantic', 'similarity', 'recall', 'quantization'],
  ['search', 'bm25', 'prefix', 'pref12', 'typeahead', 'autocomplete', 'lexical', 'hybrid', 'rrf'],
  ['query', 'index', 'worker', 'live', 'subscribe', 'schema', 'safari', 'ios', 'latency'],
];

/**
 * Deterministic 32-dim unit-normalized semantic embedding combining 16 concept channels
 * with 16 hashed character-trigram channels so semantic + lexical similarity both shine.
 */
export function embedText32(text) {
  const vec = new Float64Array(VEC_DIM);
  const lower = String(text || '').toLowerCase();
  const tokens = lower.split(/[^a-z0-9]+/).filter(Boolean);

  for (let tokIdx = 0; tokIdx < tokens.length; tokIdx++) {
    const tok = tokens[tokIdx];
    for (let g = 0; g < CONCEPT_GROUPS.length; g++) {
      const kws = CONCEPT_GROUPS[g];
      for (let k = 0; k < kws.length; k++) {
        const kw = kws[k];
        if (tok === kw || (tok.length >= 3 && kw.startsWith(tok))) {
          vec[g * 2] += 2.2;
          vec[g * 2 + 1] += 1.1;
          break;
        }
      }
    }
    // Character trigram hashing into lanes 16..31
    const padded = ` ${tok} `;
    for (let j = 0; j + 3 <= padded.length; j++) {
      let h = 2166136261 >>> 0;
      h = Math.imul(h ^ padded.charCodeAt(j), 16777619) >>> 0;
      h = Math.imul(h ^ padded.charCodeAt(j + 1), 16777619) >>> 0;
      h = Math.imul(h ^ padded.charCodeAt(j + 2), 16777619) >>> 0;
      const lane = 16 + (h & 15);
      const sign = (h & 16) ? 1.0 : -1.0;
      vec[lane] += sign * 0.45;
    }
  }

  // Ensure non-zero vector even for empty input
  let normSq = 0;
  for (let i = 0; i < VEC_DIM; i++) normSq += vec[i] * vec[i];
  if (normSq < 1e-12) {
    vec[0] = 1.0;
    normSq = 1.0;
  }
  const inv = 1.0 / Math.sqrt(normSq);
  const out = new Array(VEC_DIM);
  for (let i = 0; i < VEC_DIM; i++) {
    out[i] = Math.round(vec[i] * inv * 1e6) / 1e6;
  }
  return out;
}

/** Construct a valid synthetic ADMC v1 frame for demonstrating live ADME v1 sync sealing. */
export function makeSampleAdmcFrame(groupId = SEAL_GROUP_ID, kind = 1) {
  const buf = new Uint8Array(68);
  buf.set([0x41, 0x44, 0x4d, 0x43, 1, kind, 0, 0], 0); // "ADMC", v=1, kind
  const dv = new DataView(buf.buffer);
  dv.setBigUint64(8, BigInt(groupId), true);
  for (let i = 0; i < 32; i++) buf[16 + i] = 0x41 + (i % 26);
  dv.setBigUint64(48, 1n, true);
  dv.setBigUint64(56, 1n, true);
  dv.setUint32(64, crc32c(buf.subarray(0, 64)), true);
  return buf;
}

/** Format byte count cleanly as B / KiB / MiB. */
export function formatBytes(bytes) {
  const n = Number(bytes || 0);
  if (n < 1024) return `${n} B`;
  if (n < 1024 * 1024) return `${(n / 1024).toFixed(1)} KiB`;
  return `${(n / (1024 * 1024)).toFixed(2)} MiB`;
}

/** Format milliseconds cleanly as us or ms. */
export function formatLatency(ms) {
  if (!Number.isFinite(ms)) return '--';
  if (ms < 1.0) return `${Math.round(ms * 1000)} us`;
  if (ms < 10.0) return `${ms.toFixed(2)} ms`;
  return `${ms.toFixed(1)} ms`;
}

/** Format leading bytes of a Uint8Array as spaced uppercase hex lines. */
export function formatHexPreview(bytes, maxBytes = 64) {
  if (!(bytes instanceof Uint8Array) || bytes.byteLength === 0) return '--';
  const limit = Math.min(bytes.byteLength, maxBytes);
  const lines = [];
  for (let i = 0; i < limit; i += 16) {
    const chunk = [];
    let ascii = '';
    for (let j = i; j < Math.min(i + 16, limit); j++) {
      const b = bytes[j];
      chunk.push(b.toString(16).padStart(2, '0'));
      ascii += b >= 32 && b <= 126 ? String.fromCharCode(b) : '.';
    }
    const off = i.toString(16).padStart(4, '0');
    lines.push(`${off}: ${chunk.join(' ').padEnd(47, ' ')}  |${ascii}|`);
  }
  if (bytes.byteLength > limit) {
    lines.push(`... (+${bytes.byteLength - limit} more authenticated bytes)`);
  }
  return lines.join('\n');
}

function nowMs() {
  return typeof performance !== 'undefined' && typeof performance.now === 'function'
    ? performance.now()
    : Date.now();
}

function isNotFoundError(err) {
  return err instanceof AlienDBError && err.code === 'not-found';
}

function errorCodeOf(err) {
  if (err instanceof AlienDBError && err.code) return err.code;
  if (err && typeof err.code === 'string' && err.code) return err.code;
  if (err && typeof err.name === 'string' && err.name && err.name !== 'Error') return err.name;
  return 'worker-error';
}

// ---------------------------------------------------------------------------
// Core Playground Controller (Shared by Browser UI & Node E2E Tests!)
// ---------------------------------------------------------------------------

export class PlaygroundController {
  /**
   * @param {{
   *   manifest?: any,
   *   fullWasmBytes?: Uint8Array,
   *   fullWasmUrl?: string,
   *   loadSealWasm?: () => Promise<Uint8Array>,
   *   sealWasmUrl?: string,
   *   preferOpfsWorker?: boolean,
   *   opfsTimeoutMs?: number,
   *   workerEnv?: any,
   *   workerUrl?: string,
   *   inMemoryProvider?: { storage: any, locks: any },
   *   verifyIntegrity?: boolean,
   * }} [options]
   */
  constructor(options = {}) {
    this.manifest = validateManifest(options.manifest ?? null);
    this._fullWasmBytes = options.fullWasmBytes ?? null;
    this._fullWasmMod = null;
    this._fullWasmUrl = options.fullWasmUrl ?? null;
    this._loadSealWasm = options.loadSealWasm ?? null;
    this._sealWasmUrl = options.sealWasmUrl ?? null;
    this._preferOpfsWorker = options.preferOpfsWorker ?? false;
    this._opfsTimeoutMs = options.opfsTimeoutMs ?? DEFAULT_OPFS_BOOT_TIMEOUT_MS;
    this._customWorkerEnv = options.workerEnv ?? null;
    this._customWorkerUrl = options.workerUrl ?? null;
    this._inMemoryProvider = options.inMemoryProvider ?? null;
    this._verifyIntegrity = options.verifyIntegrity !== false;

    this.storageMode = 'Initializing';
    this.isOpfs = false;
    this.fallbackReason = null;
    this.fallbackMessage = null;
    this.host = null;
    this._workerEnv = null;
    this._workerUrl = null;

    this.catalogDb = null;
    this.repA = null;
    this.repB = null;

    this.docCount = 0;
    this.vecCount = 0;
    this._catalogGen = 0;
    this._scalePromise = null;
    this._scaleTarget = 0;
    // Disjoint parity lanes: Replica A uses even PKs (100, 102, ...), Replica B uses odd PKs (101, 103, ...).
    this.nextNotePkA = 100n;
    this.nextNotePkB = 101n;
    this.syncPassSeq = 1n;
    this.syncClockMs = 5000n;

    // Panel 3 single-flight queue & resumable pass state
    this._p3Queue = Promise.resolve();
    this._p3MutationGen = 0;
    this._activeSyncPromise = null;
    this._activeSyncGen = -1;
    this._syncActive = false;
    this._syncDirty = false;
    this._pausedPassId = null;

    // Panel 4 serialized ephemeral seal state (strictly in-memory, random keys wiped on OFF/dispose)
    this._sealQueue = Promise.resolve();
    this._sealLoadPromise = null;
    this._sealWasmBytes = null;
    this._sealWasmMod = null;
    this._sealHost = null;
    this.sealedDb = null;
    this.sealEnabled = false;
    this.sealLoadedBytes = 0;
    this.sealGzipBytes = 0;
    this._sealCfg = null;
    this._lastSealedEnv = null;
    this._sealRev = 1n;

    this.timings = {
      bootMs: null,
      bm25Ms: null,
      vecMs: null,
      rrfMs: null,
      syncMs: null,
      sealMs: null,
    };
  }

  _enqueueP3(fn) {
    const next = this._p3Queue.then(fn, fn);
    this._p3Queue = next.catch(() => {});
    return next;
  }

  _enqueueSeal(fn) {
    const next = this._sealQueue.then(fn, fn);
    this._sealQueue = next.catch(() => {});
    return next;
  }

  _wipeSealKeys() {
    if (this._sealCfg) {
      if (this._sealCfg.dbId instanceof Uint8Array) this._sealCfg.dbId.fill(0);
      if (this._sealCfg.dekAtRest instanceof Uint8Array) this._sealCfg.dekAtRest.fill(0);
      if (this._sealCfg.dekSync instanceof Uint8Array) this._sealCfg.dekSync.fill(0);
      this._sealCfg = null;
    }
  }

  _transportOpts(extra = {}) {
    if (this.isOpfs) {
      return {
        workerUrl: this._workerUrl,
        env: this._workerEnv,
        wasmBytes: this._fullWasmBytes,
        wasmUrl: this._fullWasmUrl,
        ...extra,
      };
    }
    return { host: this.host, env: IN_MEMORY_ENV, ...extra };
  }

  async _ensureFullWasmBytes() {
    let bytes = this._fullWasmBytes;
    if (!bytes) {
      if (!this._fullWasmUrl) {
        throw new AlienDBError('bad-argument', 'profile_full.wasm bytes or URL not provided');
      }
      const resp = await fetch(this._fullWasmUrl);
      if (!resp.ok) throw new Error(`Failed to fetch profile_full.wasm (${resp.status})`);
      bytes = new Uint8Array(await resp.arrayBuffer());
    }
    if (this._verifyIntegrity && this.manifest?.modules?.profile_full) {
      await verifyWasmIntegrity(bytes, this.manifest.modules.profile_full, 'profile_full.wasm');
    }
    this._fullWasmBytes = bytes;
    return this._fullWasmBytes;
  }

  async _compileFullWasmAsync() {
    if (!this._fullWasmMod) {
      const bytes = await this._ensureFullWasmBytes();
      this._fullWasmMod = await WebAssembly.compile(bytes);
    }
    return this._fullWasmMod;
  }

  async _closeMainHandles() {
    const dbs = [this.repA, this.repB, this.catalogDb];
    this.repA = null;
    this.repB = null;
    this.catalogDb = null;
    for (const db of dbs) {
      if (db && !db.closed) {
        try {
          await db.close();
        } catch {
          // Ignore teardown errors during cleanup/fallback.
        }
      }
    }
  }

  _canTryOpfsWorker() {
    if (!this._preferOpfsWorker) return false;
    const baseEnv = this._customWorkerEnv ?? globalThis;
    if (typeof baseEnv.Worker !== 'function' || baseEnv.isSecureContext !== true) return false;
    const support = checkPlatformSupport(baseEnv);
    const hasDir = typeof baseEnv.navigator?.storage?.getDirectory === 'function';
    if (!support.details.wasmTailCalls || !support.details.webLocks || !hasDir) return false;
    this._workerUrl = this._customWorkerUrl ?? new URL('./worker.mjs', import.meta.url).href;
    // Safari exposes FileSystemSyncAccessHandle inside DedicatedWorkerGlobalScope (not window).
    // Pass a shallow env wrapper so worker.mjs's own Worker-side checkCapabilities() is authoritative.
    this._workerEnv = support.supported
      ? baseEnv
      : {
          isSecureContext: true,
          WebAssembly: baseEnv.WebAssembly,
          Worker: baseEnv.Worker,
          navigator: baseEnv.navigator,
          FileSystemSyncAccessHandle: true,
        };
    return true;
  }

  async _openOrSeedCatalog(initialDocs, initialVecDocs) {
    let created = false;
    try {
      this.catalogDb = await AlienDBMobile.open({
        name: PLAYGROUND_CATALOG_DB,
        profile: 'full',
        ...this._transportOpts(),
      });
    } catch (err) {
      if (!isNotFoundError(err)) throw err;
      await AlienDBMobile.create({
        name: PLAYGROUND_CATALOG_DB,
        tables: CATALOG_SCHEMA,
        durabilityMode: 'normal',
        heapBudget: 16n * 1024n * 1024n,
        profile: 'full',
        ...this._transportOpts(),
      });
      this.catalogDb = await AlienDBMobile.open({
        name: PLAYGROUND_CATALOG_DB,
        profile: 'full',
        ...this._transportOpts(),
      });
      created = true;
    }

    // Register BM25 search on title(3.0), category(1.5), summary(1.0) with popularity rank col 4
    await this.catalogDb.maintain([10n, 1n, 1n, [[1n, 3.0], [2n, 1.5], [3n, 1.0]], true, 4n, true]);
    // Register 32-dim Cosine HNSW vector sidecar sid=100, metric=2 (Cosine), dim=32, maxBytes=8 MiB, tid=1
    await this.catalogDb.maintain([20n, 100n, 2n, BigInt(VEC_DIM), 8388608n, 1n]);

    let vecDocs = [];
    if (created) {
      const docs = generateCatalogDocs(initialDocs);
      const batchSize = 200;
      for (let i = 0; i < docs.length; i += batchSize) {
        const slice = docs.slice(i, i + batchSize);
        const ops = slice.map((d) => ({
          kind: 'insert',
          tableId: 1n,
          row: { pk: d.pk, values: [d.pk, d.title, d.category, d.summary, d.popularity] },
        }));
        await this.catalogDb.write(ops);
      }
      this.docCount = docs.length;
      vecDocs = docs.slice(0, Math.min(initialVecDocs, docs.length));
    } else {
      // Non-destructive reopen: count existing docs via cursor pagination and collect leading rows for HNSW
      let total = 0;
      let hasAfter = false;
      let afterPk = 0n;
      while (true) {
        const res = await this.catalogDb.query({
          tableId: 1n,
          access: { kind: 'scan' },
          page: { kind: 'pk-cursor', hasAfter, afterPk, limit: 512n },
        });
        if (!res.rows || res.rows.length === 0) break;
        for (const r of res.rows) {
          total++;
          if (vecDocs.length < initialVecDocs) {
            vecDocs.push({
              pk: r.pk,
              title: r.values[1],
              category: r.values[2],
              summary: r.values[3],
            });
          }
        }
        if (!res.hasMore) break;
        const lastPk = res.rows[res.rows.length - 1].pk;
        const nextAfter = typeof res.nextPk === 'bigint' && res.nextPk >= lastPk ? res.nextPk : lastPk;
        if (hasAfter && nextAfter <= afterPk) break;
        hasAfter = true;
        afterPk = nextAfter;
      }
      this.docCount = total;
    }

    // Flush BM25 delta into immutable search segment for fast pref12 keystroke queries
    await this.catalogDb.maintain([11n, 1n]);

    // Index 32-dim semantic embeddings into HNSW and promote delta into immutable HNSW shard (action 23)
    for (let i = 0; i < vecDocs.length; i++) {
      const d = vecDocs[i];
      const emb = embedText32(`${d.title} ${d.category} ${d.summary}`);
      await this.catalogDb.maintain([21n, 100n, d.pk, emb, BigInt(i + 1), 0n]);
    }
    await this.catalogDb.maintain([23n, 100n]);
    this.vecCount = vecDocs.length;
  }

  async _openOrSeedReplica(name, replicaId, isCreator, seedRows, seedTimeMs) {
    try {
      const db = await AlienDBMobile.open({
        name,
        profile: 'full',
        ...this._transportOpts(),
      });
      return { db, created: false };
    } catch (err) {
      if (!isNotFoundError(err)) throw err;
    }

    await AlienDBMobile.create({
      name,
      tables: NOTES_SYNC_SCHEMA,
      durabilityMode: 'normal',
      heapBudget: 8n * 1024n * 1024n,
      replicaId,
      profile: 'full',
      ...this._transportOpts(),
    });
    const db = await AlienDBMobile.open({
      name,
      profile: 'full',
      ...this._transportOpts(),
    });
    if (isCreator) {
      await db.syncCreateGroup(SYNC_GROUP_ID);
    } else {
      await db.syncJoin(SYNC_GROUP_ID);
    }
    await db.write(seedRows, { physicalTimeMs: seedTimeMs });
    return { db, created: true };
  }

  async _recoverReplicaPkCounters() {
    const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);
    let maxPk = 98n;
    for (const n of notesA) {
      if (n.pk > maxPk) maxPk = n.pk;
    }
    for (const n of notesB) {
      if (n.pk > maxPk) maxPk = n.pk;
    }
    // Replica A gets strictly even PKs >= 100; Replica B gets strictly odd PKs >= 101.
    this.nextNotePkA = maxPk % 2n === 0n ? maxPk + 2n : maxPk + 1n;
    this.nextNotePkB = this.nextNotePkA + 1n;
    return { notesA, notesB };
  }

  async _initSyncReplicas() {
    const seedA = [
      {
        kind: 'insert',
        tableId: 1n,
        row: { pk: 1n, values: [1n, 'Architecture Checklist', 'OPFS + Wasm32 + Merkle CRDT', 'Shared'] },
      },
      {
        kind: 'insert',
        tableId: 1n,
        row: { pk: 2n, values: [2n, 'Flight Note (Offline A)', 'Drafted on iPhone in airplane mode', 'Replica A'] },
      },
    ];
    const seedB = [
      {
        kind: 'insert',
        tableId: 1n,
        row: { pk: 1n, values: [1n, 'Architecture Checklist', 'OPFS + Wasm32 + Merkle CRDT', 'Shared'] },
      },
      {
        kind: 'insert',
        tableId: 1n,
        row: { pk: 3n, values: [3n, 'Bench Targets (Offline B)', 'Sub-ms BM25 + 32-dim HNSW RRF', 'Replica B'] },
      },
    ];

    const ra = await this._openOrSeedReplica(PLAYGROUND_REP_A_DB, 101n, true, seedA, 1000n);
    this.repA = ra.db;
    const rb = await this._openOrSeedReplica(PLAYGROUND_REP_B_DB, 202n, false, seedB, 1005n);
    this.repB = rb.db;
    this._pausedPassId = null;
    await this._recoverReplicaPkCounters();
  }

  async _bootWithBackend(useOpfs, { initialDocs, initialVecDocs }) {
    if (useOpfs) {
      this.isOpfs = true;
      this.host = null;
      this.storageMode = 'OPFS SyncAccessHandle';
    } else {
      const mem = this._inMemoryProvider ?? createInMemoryOpfsProvider();
      const fullMod = await this._compileFullWasmAsync();
      this.host = new AlienDBWorkerHost({
        storage: mem.storage,
        locks: mem.locks,
        wasmModules: { full: fullMod },
        reqBufBytes: 4 * 1024 * 1024,
        respBufBytes: 2 * 1024 * 1024,
      });
      this.isOpfs = false;
      this.storageMode = 'In-Memory Fallback';
    }

    await this._openOrSeedCatalog(initialDocs, initialVecDocs);
    await this._initSyncReplicas();
  }

  /**
   * Boot the live Wasm32 playground transactionally:
   * - Attempts OPFS Worker boot under a bounded deadline (default 8s).
   * - On ANY OPFS/Worker error (catalog, replicas, search, lock, error event, or timeout),
   *   disposes partial handles + Worker, records fallbackReason, and cleanly retries once in-memory.
   */
  async boot({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    const t0 = nowMs();
    this.fallbackReason = null;
    this.fallbackMessage = null;

    await this._ensureFullWasmBytes();

    if (this._canTryOpfsWorker()) {
      try {
        await withDeadline(
          this._bootWithBackend(true, { initialDocs, initialVecDocs }),
          this._opfsTimeoutMs,
          'OPFS Worker boot',
        );
      } catch (err) {
        this.fallbackReason = errorCodeOf(err);
        this.fallbackMessage = err instanceof Error ? err.message : String(err);
        await this._closeMainHandles();
        AlienDBMobile.disposeSharedWorker();
        this.isOpfs = false;
        this.host = null;
        await this._bootWithBackend(false, { initialDocs, initialVecDocs });
      }
    } else {
      if (this._preferOpfsWorker) {
        this.fallbackReason = 'opfs-unavailable';
        this.fallbackMessage = 'OPFS SyncAccessHandle or Web Locks unavailable in this context';
      }
      await this._bootWithBackend(false, { initialDocs, initialVecDocs });
    }

    const bootMs = nowMs() - t0;
    this.timings.bootMs = bootMs;
    return {
      storageMode: this.storageMode,
      isOpfs: this.isOpfs,
      fallbackReason: this.fallbackReason,
      fallbackMessage: this.fallbackMessage,
      docCount: this.docCount,
      vecCount: this.vecCount,
      bootMs,
    };
  }

  /** User-triggered reset: destroy playground DBs and cleanly re-seed fresh catalog & replicas. */
  async resetPlayground({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    return await this._enqueueP3(async () => {
      this._catalogGen++;
      if (this._scalePromise) {
        try {
          await this._scalePromise;
        } catch {
          // Ignore cancelled/failed in-flight scaling before teardown.
        }
      }
      await this.toggleSeal(false);
      await this._closeMainHandles();
      this._pausedPassId = null;
      this._syncDirty = false;
      this._p3MutationGen++;

      for (const name of [PLAYGROUND_CATALOG_DB, PLAYGROUND_REP_A_DB, PLAYGROUND_REP_B_DB]) {
        try {
          await AlienDBMobile.destroy(name, this._transportOpts());
        } catch (err) {
          if (!isNotFoundError(err)) throw err;
        }
      }

      const t0 = nowMs();
      await this._openOrSeedCatalog(initialDocs, initialVecDocs);
      await this._initSyncReplicas();
      const resetMs = nowMs() - t0;
      return {
        storageMode: this.storageMode,
        isOpfs: this.isOpfs,
        docCount: this.docCount,
        vecCount: this.vecCount,
        resetMs,
      };
    });
  }

  /** Scale the live catalog corpus up to `targetCount` (e.g. 10,000 docs) in chunks (single-flight & reset-safe). */
  async scaleCorpusTo(targetCount = 10000, onProgress = null) {
    if (this._scalePromise) {
      if (this._scaleTarget >= targetCount) {
        return await this._scalePromise;
      }
      await this._scalePromise;
    }
    if (this.docCount >= targetCount) {
      return { docCount: this.docCount, elapsedMs: 0, cancelled: false };
    }
    const myGen = this._catalogGen;
    const db = this.catalogDb;
    const t0 = nowMs();
    const run = (async () => {
      const allDocs = generateCatalogDocs(targetCount);
      const batchSize = 250;
      let sinceFlush = 0;
      for (let i = this.docCount; i < targetCount; i += batchSize) {
        if (this._catalogGen !== myGen || !db || db.closed) {
          return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: true };
        }
        const end = Math.min(i + batchSize, targetCount);
        const ops = [];
        for (let j = i; j < end; j++) {
          const d = allDocs[j];
          ops.push({
            kind: 'insert',
            tableId: 1n,
            row: { pk: d.pk, values: [d.pk, d.title, d.category, d.summary, d.popularity] },
          });
        }
        await db.write(ops);
        if (this._catalogGen !== myGen || db.closed) {
          return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: true };
        }
        this.docCount = end;
        sinceFlush += ops.length;
        if (sinceFlush >= 1000) {
          await db.maintain([11n, 1n]);
          sinceFlush = 0;
        }
        if (typeof onProgress === 'function' && this._catalogGen === myGen) {
          onProgress(end, targetCount);
        }
      }
      if (sinceFlush > 0 && this._catalogGen === myGen && db && !db.closed) {
        await db.maintain([11n, 1n]);
      }
      return { docCount: this.docCount, elapsedMs: nowMs() - t0, cancelled: this._catalogGen !== myGen };
    })();

    this._scalePromise = run;
    this._scaleTarget = targetCount;
    try {
      return await run;
    } finally {
      if (this._scalePromise === run) {
        this._scalePromise = null;
        this._scaleTarget = 0;
      }
    }
  }

  /** Run live BM25 + pref12 prefix search and hydrate top hits, bailing early if isStale() turns true. */
  async searchBm25(query, k = 6n, isStale = null) {
    const clean = String(query || '').trim();
    if (!clean) {
      return { query: '', hits: [], totalReturned: 0, latencyMs: 0 };
    }
    const t0 = nowMs();
    const res = await this.catalogDb.search({
      tableId: 1n,
      query: clean,
      k: BigInt(k),
      allPrefix: true,
    });
    if (isStale && isStale()) return null;
    const latencyMs = nowMs() - t0;

    const hits = [];
    for (const h of res.hits) {
      const row = await this.catalogDb.get(1n, h.pk);
      if (isStale && isStale()) return null;
      if (row) {
        hits.push({
          pk: h.pk,
          score: h.score,
          title: row.values[1],
          category: row.values[2],
          summary: row.values[3],
          popularity: row.values[4],
        });
      }
    }
    if (isStale && isStale()) return null;
    this.timings.bm25Ms = latencyMs;
    return { query: clean, hits, totalReturned: res.hits.length, latencyMs };
  }

  /** Run BM25-only, HNSW Vector ANN, or Hybrid BM25 + Vector RRF top-k search, bailing early if stale. */
  async searchVectorOrHybrid(query, mode = 'hybrid', k = 5n, isStale = null) {
    const clean = String(query || '').trim();
    const kBig = BigInt(k);
    const t0 = nowMs();
    let rawHits = [];

    if (mode === 'bm25') {
      if (clean) {
        const res = await this.catalogDb.search({ tableId: 1n, query: clean, k: kBig, allPrefix: true });
        if (isStale && isStale()) return null;
        rawHits = res.hits;
      }
    } else if (mode === 'vector') {
      const qVec = embedText32(clean);
      rawHits = await this.catalogDb.vectorSearch({
        structId: 100n,
        vector: qVec,
        k: kBig,
        efSearch: 32n,
        exact: false,
      });
      if (isStale && isStale()) return null;
    } else {
      const qVec = embedText32(clean);
      const bm25 = clean
        ? await this.catalogDb.search({ tableId: 1n, query: clean, k: 20n, allPrefix: true })
        : { hits: [] };
      if (isStale && isStale()) return null;
      rawHits = await this.catalogDb.vectorSearch({
        structId: 100n,
        vector: qVec,
        k: kBig,
        efSearch: 32n,
        exact: false,
        bm25Pks: bm25.hits.map((h) => h.pk),
        rrfK: 60.0,
      });
      if (isStale && isStale()) return null;
    }

    const latencyMs = nowMs() - t0;

    const hits = [];
    for (const h of rawHits) {
      const row = await this.catalogDb.get(1n, h.pk);
      if (isStale && isStale()) return null;
      if (row) {
        hits.push({
          pk: h.pk,
          score: h.score,
          title: row.values[1],
          category: row.values[2],
          summary: row.values[3],
        });
      }
    }
    if (isStale && isStale()) return null;
    if (mode === 'vector') this.timings.vecMs = latencyMs;
    else if (mode === 'hybrid') this.timings.rrfMs = latencyMs;
    else this.timings.bm25Ms = latencyMs;
    return { mode, query: clean, hits, latencyMs };
  }

  /** Cursor-paginate ALL live notes on Replica A or Replica B (zero silent 64-row cap). */
  async listReplicaNotes(which) {
    const db = which === 'A' ? this.repA : this.repB;
    const all = [];
    let hasAfter = false;
    let afterPk = 0n;
    while (true) {
      const res = await db.query({
        tableId: 1n,
        access: { kind: 'scan' },
        page: { kind: 'pk-cursor', hasAfter, afterPk, limit: 64n },
      });
      if (!res.rows || res.rows.length === 0) break;
      for (const r of res.rows) {
        all.push({
          pk: r.pk,
          title: r.values[1],
          body: r.values[2],
          author: r.values[3],
        });
      }
      if (!res.hasMore) break;
      const lastPk = res.rows[res.rows.length - 1].pk;
      const nextAfter = typeof res.nextPk === 'bigint' && res.nextPk >= lastPk ? res.nextPk : lastPk;
      if (hasAfter && nextAfter <= afterPk) break;
      hasAfter = true;
      afterPk = nextAfter;
    }
    return all;
  }

  /** Validate UTF-8 byte bounds and insert a new note on Replica A or B using disjoint parity-lane PKs. */
  async addReplicaNote(which, title, body) {
    const cleanTitle = String(title ?? '').trim();
    const cleanBody = String(body ?? '').trim() || 'Offline edit';
    if (!cleanTitle) {
      throw new AlienDBError('invalid-input', 'Note title cannot be empty');
    }
    const titleBytes = utf8ByteLength(cleanTitle);
    if (titleBytes > NOTE_TITLE_MAX_BYTES) {
      throw new AlienDBError(
        'invalid-input',
        `Note title exceeds ${NOTE_TITLE_MAX_BYTES} UTF-8 bytes (got ${titleBytes} B)`,
      );
    }
    const bodyBytes = utf8ByteLength(cleanBody);
    if (bodyBytes > NOTE_BODY_MAX_BYTES) {
      throw new AlienDBError(
        'invalid-input',
        `Note body exceeds ${NOTE_BODY_MAX_BYTES} UTF-8 bytes (got ${bodyBytes} B)`,
      );
    }

    return await this._enqueueP3(async () => {
      const db = which === 'A' ? this.repA : this.repB;
      const pk = which === 'A' ? this.nextNotePkA : this.nextNotePkB;
      const author = which === 'A' ? 'Replica A' : 'Replica B';
      this.syncClockMs += 10n;
      await db.write(
        [
          {
            kind: 'insert',
            tableId: 1n,
            row: { pk, values: [pk, cleanTitle, cleanBody, author] },
          },
        ],
        { physicalTimeMs: this.syncClockMs },
      );
      // Advance parity-lane PK (+2) ONLY after write succeeds so failures never burn PKs.
      if (which === 'A') this.nextNotePkA += 2n;
      else this.nextNotePkB += 2n;
      this._p3MutationGen++;
      if (this._syncActive) this._syncDirty = true;
      return { pk, notes: await this.listReplicaNotes(which) };
    });
  }

  /** Validate UTF-8 byte length and update an existing note body on Replica A or B. */
  async editReplicaNote(which, pk, newBody) {
    const cleanBody = String(newBody ?? '').trim();
    const bodyBytes = utf8ByteLength(cleanBody);
    if (bodyBytes > NOTE_BODY_MAX_BYTES) {
      throw new AlienDBError(
        'invalid-input',
        `Note body exceeds ${NOTE_BODY_MAX_BYTES} UTF-8 bytes (got ${bodyBytes} B)`,
      );
    }

    return await this._enqueueP3(async () => {
      const db = which === 'A' ? this.repA : this.repB;
      const author = which === 'A' ? 'Replica A (edited)' : 'Replica B (edited)';
      this.syncClockMs += 10n;
      await db.write(
        [
          {
            kind: 'update',
            tableId: 1n,
            pk: BigInt(pk),
            patches: [
              [2n, cleanBody],
              [3n, author],
            ],
          },
        ],
        { physicalTimeMs: this.syncClockMs },
      );
      this._p3MutationGen++;
      if (this._syncActive) this._syncDirty = true;
      return await this.listReplicaNotes(which);
    });
  }

  async _runSingleSyncPass(maxRounds, roundBudget) {
    const passId = this._pausedPassId ?? this.syncPassSeq++;
    let wireBytes = 0;
    let rounds = 0;

    const nextBudget = () => BigInt(Math.max(1, Math.min(Number(roundBudget), maxRounds - rounds)));
    let stepA = await this.repA.syncPass('repB', passId, nextBudget());

    while (rounds < maxRounds) {
      if (stepA.kind === 1n && stepA.wire instanceof Uint8Array && stepA.wire.byteLength > 0) {
        wireBytes += stepA.wire.byteLength;
        this.syncClockMs += 5n;
        const respB = await this.repB.syncStep({
          role: 0n,
          peerId: 'repA',
          wire: stepA.wire,
          physicalTimeMs: this.syncClockMs,
          maxRespRows: 256n,
        });
        if (!(respB.responseWire instanceof Uint8Array)) break;
        wireBytes += respB.responseWire.byteLength;

        this.syncClockMs += 5n;
        stepA = await this.repA.syncStep({
          role: 1n,
          peerId: 'repB',
          wire: respB.responseWire,
          physicalTimeMs: this.syncClockMs,
          maxRespRows: 256n,
        });
        rounds++;
      } else if (stepA.kind === 3n) {
        // Resumable Paused pass: continue with the SAME passId while overall budget remains.
        stepA = await this.repA.syncPass('repB', passId, nextBudget());
      } else {
        break;
      }
    }

    const paused = stepA.kind === 3n || (stepA.kind === 1n && rounds >= maxRounds);
    if (paused) {
      this._pausedPassId = passId;
    } else {
      this._pausedPassId = null;
    }
    return { passId, stepA, paused, rounds, wireBytes };
  }

  /**
   * Run live bidirectional ADMC v1 Merkle-tree reconciliation through one single-flight queue.
   * Coalesces concurrent calls, runs a follow-up pass if edits land mid-pass, resumes Paused
   * passes under a bounded overall budget, and checks ALL columns across ALL paginated rows.
   */
  async syncReplicas({ maxRounds = 128, roundBudget = 16n } = {}) {
    if (this._activeSyncPromise && this._activeSyncGen === this._p3MutationGen) {
      return await this._activeSyncPromise;
    }
    const startGen = this._p3MutationGen;
    const p = this._enqueueP3(async () => {
      const t0 = nowMs();
      this._syncActive = true;
      let totalWire = 0;
      let totalRounds = 0;
      let lastPass = null;
      let passes = 0;

      try {
        do {
          this._syncDirty = false;
          lastPass = await this._runSingleSyncPass(maxRounds, roundBudget);
          totalWire += lastPass.wireBytes;
          totalRounds += lastPass.rounds;
          passes++;
        } while (!lastPass.paused && this._syncDirty && passes < 4);
      } finally {
        this._syncActive = false;
      }

      const latencyMs = nowMs() - t0;
      this.timings.syncMs = latencyMs;
      const [notesA, notesB] = await Promise.all([this.listReplicaNotes('A'), this.listReplicaNotes('B')]);

      const rowsEqual =
        notesA.length === notesB.length &&
        notesA.every(
          (a, i) =>
            a.pk === notesB[i].pk &&
            a.title === notesB[i].title &&
            a.body === notesB[i].body &&
            a.author === notesB[i].author,
        );
      const converged = !lastPass.paused && lastPass.stepA.kind === 2n && rowsEqual;
      const status = lastPass.paused ? 'paused' : converged ? 'converged' : 'diverged';

      return {
        status,
        converged,
        paused: lastPass.paused,
        passId: lastPass.passId,
        rounds: totalRounds,
        wireBytes: totalWire,
        latencyMs,
        notesA,
        notesB,
      };
    });

    this._activeSyncPromise = p;
    this._activeSyncGen = startGen;
    try {
      return await p;
    } finally {
      if (this._activeSyncPromise === p) {
        this._activeSyncPromise = null;
        this._activeSyncGen = -1;
      }
    }
  }

  async _loadSealWasmOnce() {
    if (this._sealWasmMod && this._sealWasmBytes) {
      return { bytes: this._sealWasmBytes, mod: this._sealWasmMod };
    }
    if (!this._sealLoadPromise) {
      this._sealLoadPromise = (async () => {
        let bytes = null;
        if (typeof this._loadSealWasm === 'function') {
          bytes = await this._loadSealWasm();
        } else if (this._sealWasmUrl) {
          const resp = await fetch(this._sealWasmUrl);
          if (!resp.ok) throw new Error(`Failed to fetch profile_seal.wasm (${resp.status})`);
          bytes = new Uint8Array(await resp.arrayBuffer());
        } else {
          throw new AlienDBError('unsupported-profile', 'profile_seal.wasm loader or URL not configured');
        }
        if (this._verifyIntegrity && this.manifest?.modules?.profile_seal) {
          await verifyWasmIntegrity(bytes, this.manifest.modules.profile_seal, 'profile_seal.wasm');
        }
        const mod = await WebAssembly.compile(bytes);
        this._sealWasmBytes = bytes;
        this._sealWasmMod = mod;
        this.sealLoadedBytes = bytes.byteLength;
        const gz = this.manifest?.modules?.profile_seal?.gzip9_bytes;
        this.sealGzipBytes = Number.isSafeInteger(gz) && gz > 0 ? gz : 0;
        return { bytes, mod };
      })().catch((err) => {
        this._sealLoadPromise = null;
        throw err;
      });
    }
    return await this._sealLoadPromise;
  }

  async _teardownSealedDbLocked() {
    const db = this.sealedDb;
    this.sealedDb = null;
    this._sealHost = null;
    this.sealEnabled = false;
    this._lastSealedEnv = null;
    if (db && !db.closed) {
      try {
        await db.close();
      } catch {
        // Ignore teardown errors on sealed handle.
      }
    }
    this._wipeSealKeys();
  }

  async _writeSealedRecordLocked(secretText, startMs = null) {
    if (!this.sealedDb || this.sealedDb.closed) {
      throw new AlienDBError('invalid-state', 'ephemeral sealed database is not active');
    }
    const text = String(secretText ?? '');
    const byteLen = utf8ByteLength(text);
    if (byteLen > SEAL_SECRET_MAX_BYTES) {
      throw new AlienDBError(
        'invalid-input',
        `Demo payload exceeds ${SEAL_SECRET_MAX_BYTES} UTF-8 bytes (got ${byteLen} B)`,
      );
    }
    const t0 = startMs ?? nowMs();
    const rev = this._sealRev++;
    await this.sealedDb.write(
      [
        {
          kind: 'upsert',
          tableId: 1n,
          row: { pk: 1n, values: [1n, text, rev] },
        },
      ],
      { flush: true },
    );
    const ck = await this.sealedDb.maintainCheckpoint();
    const row = await this.sealedDb.get(1n, 1n);

    const rawAdmc = makeSampleAdmcFrame(SEAL_GROUP_ID, 1);
    const sealedEnv = await this.sealedDb.syncSeal(1, rawAdmc);
    const opened = await this.sealedDb.syncOpen(1, sealedEnv);
    if (opened.byteLength !== rawAdmc.byteLength) {
      throw new AlienDBError('auth-failed', 'sealed ADMC round-trip length mismatch');
    }
    this._lastSealedEnv = sealedEnv;

    const latencyMs = nowMs() - t0;
    this.timings.sealMs = latencyMs;
    return {
      sealLoadedBytes: this.sealLoadedBytes,
      sealGzipBytes: this.sealGzipBytes,
      manifestGeneration: ck.manifestGeneration,
      readback: row ? row.values[1] : null,
      revision: row ? row.values[2] : 0n,
      sealedEnv,
      sealedHex: formatHexPreview(sealedEnv, 48),
      latencyMs,
    };
  }

  /**
   * Toggle ADME v1 ephemeral demo encryption (serialized through one queue).
   * Lazy-loads profile_seal.wasm once, generates fresh random 32-byte keys via crypto.getRandomValues,
   * runs strictly in-memory (never persisted to OPFS), and wipes keys on OFF or failure.
   */
  async toggleSeal(enabled, secretText = 'Demo encrypted sample payload #42 (ephemeral in-memory)') {
    return await this._enqueueSeal(async () => {
      if (!enabled) {
        await this._teardownSealedDbLocked();
        return { enabled: false, sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes };
      }

      const t0 = nowMs();
      await this._teardownSealedDbLocked();

      let provisionalDb = null;
      try {
        const [{ mod: sealMod }, fullMod] = await Promise.all([
          this._loadSealWasmOnce(),
          this._compileFullWasmAsync(),
        ]);

        // Ephemeral random 32-byte keys per activation (strictly in-memory, wiped on OFF/dispose).
        this._sealCfg = {
          dbId: makeRandomKey32(),
          dekAtRest: makeRandomKey32(),
          groupId: SEAL_GROUP_ID,
          dekSync: makeRandomKey32(),
        };

        const mem = createInMemoryOpfsProvider();
        this._sealHost = new AlienDBWorkerHost({
          storage: mem.storage,
          locks: mem.locks,
          wasmModules: { full: fullMod },
          reqBufBytes: 4 * 1024 * 1024,
          respBufBytes: 2 * 1024 * 1024,
        });

        const sealOpt = {
          host: this._sealHost,
          env: IN_MEMORY_ENV,
          seal: this._sealCfg,
          sealWasmBytes: sealMod,
        };

        await AlienDBMobile.create({
          name: PLAYGROUND_SEALED_DB,
          tables: SEALED_SCHEMA,
          durabilityMode: 'full',
          heapBudget: 8n * 1024n * 1024n,
          profile: 'full',
          ...sealOpt,
        });

        provisionalDb = await AlienDBMobile.open({
          name: PLAYGROUND_SEALED_DB,
          profile: 'full',
          requireWritable: true,
          ...sealOpt,
        });

        this.sealedDb = provisionalDb;
        this._sealRev = 1n;
        const res = await this._writeSealedRecordLocked(secretText, t0);
        this.sealEnabled = true;
        return { enabled: true, ...res };
      } catch (err) {
        if (provisionalDb && !provisionalDb.closed) {
          try {
            await provisionalDb.close();
          } catch {
            // Ignore cleanup failure.
          }
        }
        await this._teardownSealedDbLocked();
        throw err;
      }
    });
  }

  /** Write and checkpoint an encrypted demo record, read it back, and seal an ADMC sync frame. */
  async writeSealedRecord(secretText, startMs = null) {
    return await this._enqueueSeal(async () => {
      return await this._writeSealedRecordLocked(secretText, startMs);
    });
  }

  /**
   * Flip 1 bit in the last sealed ADME envelope and prove strict fail-closed `auth-failed` rejection.
   * Any exception other than `AlienDBError` with `code === 'auth-failed'` is rethrown as a failure.
   */
  async testSealTamper() {
    return await this._enqueueSeal(async () => {
      if (!this.sealedDb || this.sealedDb.closed || !this._lastSealedEnv) {
        throw new AlienDBError('invalid-state', 'enable ADME v1 seal before testing tamper detection');
      }
      const tampered = this._lastSealedEnv.slice();
      tampered[tampered.byteLength - 1] ^= 0x01;
      try {
        await this.sealedDb.syncOpen(1, tampered);
        return { rejected: false, code: 'unexpected-accept', message: 'Tampered envelope was accepted' };
      } catch (err) {
        if (err instanceof AlienDBError && err.code === 'auth-failed') {
          return {
            rejected: true,
            code: err.code,
            message: err.message,
          };
        }
        throw err;
      }
    });
  }

  /**
   * Run a matched 20-iteration median latency sweep on the EXACT same query across
   * BM25, HNSW Vector ANN, and full end-to-end Hybrid RRF (BM25 + vector + RRF timed together).
   */
  async runMicroBenchmark(iters = 20, query = 'offline encrypted sync') {
    const median = (arr) => {
      const s = arr.slice().sort((a, b) => a - b);
      return s[Math.floor(s.length / 2)];
    };

    const qText = String(query || 'offline encrypted sync').trim() || 'offline encrypted sync';
    const qVec = embedText32(qText);
    const bm25Samples = [];
    const vecSamples = [];
    const rrfSamples = [];

    for (let i = 0; i < iters; i++) {
      let t = nowMs();
      await this.catalogDb.search({ tableId: 1n, query: qText, k: 6n, allPrefix: true });
      bm25Samples.push(nowMs() - t);

      t = nowMs();
      await this.catalogDb.vectorSearch({ structId: 100n, vector: qVec, k: 5n, efSearch: 32n, exact: false });
      vecSamples.push(nowMs() - t);

      t = nowMs();
      const bm = await this.catalogDb.search({ tableId: 1n, query: qText, k: 20n, allPrefix: true });
      await this.catalogDb.vectorSearch({
        structId: 100n,
        vector: qVec,
        k: 5n,
        efSearch: 32n,
        exact: false,
        bm25Pks: bm.hits.map((h) => h.pk),
        rrfK: 60.0,
      });
      rrfSamples.push(nowMs() - t);
    }

    this.timings.bm25Ms = median(bm25Samples);
    this.timings.vecMs = median(vecSamples);
    this.timings.rrfMs = median(rrfSamples);
    return {
      query: qText,
      bm25Ms: this.timings.bm25Ms,
      vecMs: this.timings.vecMs,
      rrfMs: this.timings.rrfMs,
    };
  }

  async dispose() {
    await this._enqueueSeal(async () => {
      await this._teardownSealedDbLocked();
    });
    await this._closeMainHandles();
    if (this.isOpfs) {
      AlienDBMobile.disposeSharedWorker();
    }
  }
}

// ---------------------------------------------------------------------------
// Browser DOM Wiring (Active Only When Loaded Inside index.html)
// ---------------------------------------------------------------------------

function createEl(tag, className, text) {
  const el = document.createElement(tag);
  if (className) el.className = className;
  if (text !== undefined) el.textContent = text;
  return el;
}

function positiveBytesOrNull(v) {
  return Number.isSafeInteger(v) && v > 0 ? v : null;
}

/**
 * Render verified Wasm32 footprint bars strictly from validated playground_manifest.json.
 * Never fabricates fallback constants when manifest or individual gzip9 measurements are absent.
 */
export function renderScorecardBars(container, manifest, sealLoaded) {
  container.textContent = '';
  const valid = validateManifest(manifest);
  if (!valid || !valid.scorecard) {
    container.append(createEl('div', 'result-empty', 'Verified Wasm footprint manifest unavailable.'));
    return;
  }

  const sc = valid.scorecard;
  const sqljsBytes = positiveBytesOrNull(sc.sqljs_gzip9_bytes);
  const fullGz = positiveBytesOrNull(valid.modules.profile_full.gzip9_bytes) ?? positiveBytesOrNull(sc.full_gzip9_bytes);
  const sealGz = positiveBytesOrNull(valid.modules.profile_seal.gzip9_bytes) ?? positiveBytesOrNull(sc.seal_gzip9_bytes);
  const localGz = positiveBytesOrNull(sc.local_gzip9_bytes);
  const coreGz = positiveBytesOrNull(sc.core_gzip9_bytes);
  const searchGz = positiveBytesOrNull(sc.search_gzip9_bytes);

  const localLabel =
    localGz !== null && sqljsBytes !== null
      ? `AlienDB local (${Math.round(((sqljsBytes - localGz) / sqljsBytes) * 100)}% smaller vs sql.js)`
      : 'AlienDB local';

  const rows = [
    { name: localLabel, bytes: localGz, cls: '' },
    { name: 'AlienDB core (+ CRDT Sync)', bytes: coreGz, cls: '' },
    { name: 'sql.js (SQLite Wasm baseline)', bytes: sqljsBytes, cls: 'bar-progress-sqljs' },
    { name: 'AlienDB search (+ BM25)', bytes: searchGz, cls: '' },
    { name: 'AlienDB full (active: BM25 + HNSW + Sync)', bytes: fullGz, cls: '' },
    {
      name: sealLoaded ? 'AlienDB seal (ADME v1 loaded)' : 'AlienDB seal (ADME v1 lazy: 0 B until toggled)',
      bytes: sealLoaded ? sealGz : 0,
      cls: 'bar-progress-seal',
    },
  ];

  const numericVals = rows.map((r) => (r.bytes === null ? 0 : r.bytes));
  const maxBytes = Math.max(...numericVals, 1);

  for (const r of rows) {
    const rowEl = createEl('div', 'bar-row');
    const meta = createEl('div', 'bar-meta');
    const sizeText = r.bytes === null ? 'unavailable' : formatBytes(r.bytes);
    meta.append(createEl('span', 'bar-name', r.name), createEl('span', 'bar-size', sizeText));
    const prog = document.createElement('progress');
    prog.className = `bar-progress ${r.cls}`.trim();
    prog.max = maxBytes;
    prog.value = r.bytes === null ? 0 : r.bytes;
    rowEl.append(meta, prog);
    container.append(rowEl);
  }
}

function renderResultList(ul, hits, scoreLabel) {
  ul.textContent = '';
  if (!hits || hits.length === 0) {
    ul.append(createEl('li', 'result-empty', 'No matching documents. Try another query or chip.'));
    return;
  }
  for (const h of hits) {
    const li = createEl('li', 'result-item');
    const top = createEl('div', 'result-top');
    top.append(
      createEl('span', 'result-title', h.title),
      createEl('span', 'result-score', `${scoreLabel} ${Number(h.score).toFixed(3)}`),
    );
    const meta = createEl('div', 'result-meta', `[${h.category}] #${h.pk} -- ${h.summary}`);
    li.append(top, meta);
    ul.append(li);
  }
}

function renderReplicaNotes(ul, countEl, notes, which, onQuickEdit) {
  ul.textContent = '';
  countEl.textContent = `${notes.length} note${notes.length === 1 ? '' : 's'}`;
  for (const n of notes) {
    const li = createEl('li', 'note-item');
    const top = createEl('div', 'note-top');
    top.append(createEl('span', 'note-title', n.title), createEl('span', 'result-score', `pk=${n.pk}`));
    const body = createEl('div', 'note-body', n.body);
    const act = createEl('div', 'note-actions');
    act.append(createEl('span', '', `By ${n.author}`));
    const editBtn = createEl('button', 'btn btn-mini', 'Edit');
    editBtn.type = 'button';
    editBtn.addEventListener('click', () => onQuickEdit(which, n));
    act.append(editBtn);
    li.append(top, body, act);
    ul.append(li);
  }
}

export async function initBrowserPlayground() {
  const $ = (id) => document.getElementById(id);
  const bootStatus = $('boot-status');
  const storageBadge = $('storage-badge');
  const errBanner = $('error-banner');
  const tWasmSize = $('t-wasm-size');
  const tStorageMode = $('t-storage-mode');
  const tDocCount = $('t-doc-count');
  const tLastLatency = $('t-last-latency');
  const tSealStatus = $('t-seal-status');

  const showError = (msg) => {
    errBanner.textContent = msg;
    errBanner.hidden = false;
  };

  const clearError = () => {
    errBanner.textContent = '';
    errBanner.hidden = true;
  };

  /** Unified UI event boundary: catches rejections cleanly and surfaces errors in #error-banner. */
  const guard = (fn) => async (...args) => {
    try {
      clearError();
      return await fn(...args);
    } catch (err) {
      showError(err instanceof Error ? err.message : String(err));
      return null;
    }
  };

  const setBootControlsEnabled = (enabled) => {
    const ids = [
      'btn-scale-10k',
      'search-input',
      'hybrid-input',
      'offline-toggle',
      'btn-sync-replicas',
      'btn-reset-playground',
      'rep-a-title',
      'rep-a-body',
      'btn-rep-a-submit',
      'rep-b-title',
      'rep-b-body',
      'btn-rep-b-submit',
      'seal-toggle',
      'btn-run-bench',
    ];
    for (const id of ids) {
      const el = $(id);
      if (el) el.disabled = !enabled;
    }
    document.querySelectorAll('.chip[data-query], .mode-btn[data-mode], .hybrid-chip[data-hquery]').forEach((el) => {
      el.disabled = !enabled;
    });
  };

  const syncSealUiFromCommittedState = () => {
    const on = ctrl.sealEnabled;
    $('seal-toggle').checked = on;
    $('seal-controls').hidden = !on;
    $('seal-off-note').hidden = on;
    $('seal-secret-input').disabled = !on;
    $('btn-seal-write').disabled = !on;
    $('btn-tamper-test').disabled = !on;
    if (!on) {
      $('p4-manifest-gen').textContent = '--';
      $('p4-readback').textContent = '--';
      $('p4-env-len').textContent = '0 B';
      $('p4-hex-preview').textContent = '--';
      $('p4-tamper-status').textContent = 'Not tested yet';
      $('p4-seal-bytes').textContent = ctrl.sealLoadedBytes > 0 ? formatBytes(ctrl.sealLoadedBytes) : '0 B';
      $('p4-module-badge').textContent =
        ctrl.sealLoadedBytes > 0 ? `Paused (${formatBytes(ctrl.sealLoadedBytes)} cached)` : '0 B Loaded';
      $('p4-module-badge').className = 'pill pill-info';
      tSealStatus.textContent = ctrl.sealLoadedBytes > 0 ? 'OFF (cached)' : 'OFF (0 B)';
      renderScorecardBars($('footprint-bars'), manifest, false);
    }
  };

  setBootControlsEnabled(false);

  let manifest = null;
  try {
    const mResp = await fetch('./playground_manifest.json');
    if (mResp.ok) {
      manifest = validateManifest(await mResp.json());
    }
  } catch {
    manifest = null;
  }

  const fullUrl = new URL('./profile_full.wasm', import.meta.url).href;
  const sealUrl = new URL('./profile_seal.wasm', import.meta.url).href;
  if (manifest?.modules?.profile_full) {
    const m = manifest.modules.profile_full;
    const gz = positiveBytesOrNull(m.gzip9_bytes);
    tWasmSize.textContent = gz !== null ? `${formatBytes(gz)} gz / ${formatBytes(m.bytes)} raw` : `${formatBytes(m.bytes)} raw (gz unavailable)`;
  } else {
    tWasmSize.textContent = 'unavailable';
  }

  const ctrl = new PlaygroundController({
    manifest,
    fullWasmUrl: fullUrl,
    sealWasmUrl: sealUrl,
    preferOpfsWorker: true,
  });

  const searchCoord = createSearchCoordinator(ctrl);
  let activeMode = 'hybrid';

  const updateLatencyTelemetry = (ms) => {
    tLastLatency.textContent = formatLatency(ms);
    if (ctrl.timings.bootMs !== null) $('m-boot').textContent = formatLatency(ctrl.timings.bootMs);
    if (ctrl.timings.bm25Ms !== null) $('m-bm25').textContent = formatLatency(ctrl.timings.bm25Ms);
    if (ctrl.timings.vecMs !== null) $('m-vec').textContent = formatLatency(ctrl.timings.vecMs);
    if (ctrl.timings.rrfMs !== null) $('m-rrf').textContent = formatLatency(ctrl.timings.rrfMs);
    if (ctrl.timings.syncMs !== null) $('m-sync').textContent = formatLatency(ctrl.timings.syncMs);
    if (ctrl.timings.sealMs !== null) $('m-seal').textContent = formatLatency(ctrl.timings.sealMs);
  };

  const runPanel1Search = async (q) => {
    const outcome = await searchCoord.runBm25(q, 6n);
    if (outcome.stale) return;
    const res = outcome.result;
    $('p1-query-echo').textContent = res.query ? `"${res.query}"` : '(empty)';
    $('p1-hit-count').textContent = String(res.totalReturned);
    $('p1-latency').textContent = formatLatency(res.latencyMs);
    renderResultList($('p1-results'), res.hits, 'BM25');
    updateLatencyTelemetry(res.latencyMs);
  };

  const runPanel2Search = async (q, mode) => {
    activeMode = mode;
    const labels = { bm25: 'BM25 Only', vector: 'Vector ANN (HNSW)', hybrid: 'Hybrid RRF' };
    const badges = { bm25: 'BM25', vector: 'HNSW', hybrid: 'RRF' };
    const outcome = await searchCoord.runHybrid(q, mode, 5n);
    if (outcome.stale) return;
    const res = outcome.result;
    $('p2-mode-label').textContent = labels[outcome.mode];
    $('p2-latency').textContent = formatLatency(res.latencyMs);
    renderResultList($('p2-results'), res.hits, badges[outcome.mode]);
    updateLatencyTelemetry(res.latencyMs);
  };

  const refreshReplicas = async (stateText = null) => {
    const [notesA, notesB] = await Promise.all([ctrl.listReplicaNotes('A'), ctrl.listReplicaNotes('B')]);
    const onQuickEdit = guard(async (which, note) => {
      const base = note.body.split(' [edited')[0];
      const suffix = ` [edited on ${which} @ ${new Date().toLocaleTimeString()}]`;
      const stamped = `${base}${suffix}`;
      await ctrl.editReplicaNote(which, note.pk, stamped);
      await refreshReplicas('Diverged');
      if (!$('offline-toggle').checked) {
        await runSync();
      }
    });
    renderReplicaNotes($('rep-a-list'), $('rep-a-count'), notesA, 'A', onQuickEdit);
    renderReplicaNotes($('rep-b-list'), $('rep-b-count'), notesB, 'B', onQuickEdit);
    if (stateText) $('p3-state').textContent = stateText;
  };

  const runSync = async () => {
    const btn = $('btn-sync-replicas');
    btn.disabled = true;
    btn.textContent = 'Syncing...';
    try {
      const res = await ctrl.syncReplicas();
      const stateLabel = res.paused ? 'Paused / Resume' : res.converged ? 'Converged' : 'Diverged';
      $('p3-state').textContent = stateLabel;
      $('p3-wire').textContent = formatBytes(res.wireBytes);
      $('p3-rounds').textContent = String(res.rounds);
      $('p3-latency').textContent = formatLatency(res.latencyMs);
      await refreshReplicas(stateLabel);
      updateLatencyTelemetry(res.latencyMs);
    } finally {
      btn.disabled = false;
      btn.textContent = ctrl._pausedPassId !== null ? 'Resume Sync (ADMC v1)' : 'Sync Replicas (ADMC v1)';
    }
  };

  const renderSealResult = (res) => {
    const sizeText =
      res.sealGzipBytes > 0
        ? `${formatBytes(res.sealGzipBytes)} gz / ${formatBytes(res.sealLoadedBytes)} raw`
        : `${formatBytes(res.sealLoadedBytes)} raw`;
    $('p4-module-badge').textContent = `Loaded (${formatBytes(res.sealLoadedBytes)})`;
    $('p4-module-badge').className = 'pill pill-ready';
    $('p4-seal-bytes').textContent = sizeText;
    $('p4-manifest-gen').textContent = String(res.manifestGeneration);
    $('p4-readback').textContent = `${res.readback} (rev ${res.revision})`;
    $('p4-env-len').textContent = `${res.sealedEnv.byteLength} B`;
    $('p4-hex-preview').textContent = res.sealedHex;
    tSealStatus.textContent = `ON (${formatBytes(res.sealLoadedBytes)})`;
    renderScorecardBars($('footprint-bars'), manifest, true);
    updateLatencyTelemetry(res.latencyMs);
  };

  // Bind all UI event listeners before announcing Ready (controls stay disabled until boot succeeds).
  const searchInput = $('search-input');
  searchInput.addEventListener(
    'input',
    guard(async () => {
      const q = searchInput.value;
      document.querySelectorAll('.chip[data-query]').forEach((c) => {
        c.classList.toggle('active', c.dataset.query === q.trim());
      });
      await runPanel1Search(q);
    }),
  );

  document.querySelectorAll('.chip[data-query]').forEach((chip) => {
    chip.addEventListener(
      'click',
      guard(async () => {
        searchInput.value = chip.dataset.query;
        document.querySelectorAll('.chip[data-query]').forEach((c) => c.classList.toggle('active', c === chip));
        await runPanel1Search(chip.dataset.query);
      }),
    );
  });

  $('btn-scale-10k').addEventListener(
    'click',
    guard(async () => {
      const btn = $('btn-scale-10k');
      btn.disabled = true;
      btn.textContent = 'Seeding 10,000...';
      let done10k = false;
      try {
        const res = await ctrl.scaleCorpusTo(10000, (done, total) => {
          tDocCount.textContent = `${done.toLocaleString()} / ${total.toLocaleString()}`;
        });
        if (!res.cancelled) {
          tDocCount.textContent = res.docCount.toLocaleString();
          btn.textContent = `10,000 Docs Ready (${formatLatency(res.elapsedMs)})`;
          done10k = true;
          await runPanel1Search(searchInput.value);
        }
      } finally {
        if (!done10k) {
          btn.disabled = ctrl.docCount >= 10000;
          btn.textContent = 'Seed 10,000 Docs';
        }
      }
    }),
  );

  const hybridInput = $('hybrid-input');
  hybridInput.addEventListener(
    'input',
    guard(async () => {
      await runPanel2Search(hybridInput.value, activeMode);
    }),
  );

  document.querySelectorAll('.mode-btn[data-mode]').forEach((btn) => {
    btn.addEventListener(
      'click',
      guard(async () => {
        document.querySelectorAll('.mode-btn[data-mode]').forEach((b) => b.classList.toggle('active', b === btn));
        await runPanel2Search(hybridInput.value, btn.dataset.mode);
      }),
    );
  });

  document.querySelectorAll('.hybrid-chip[data-hquery]').forEach((chip) => {
    chip.addEventListener(
      'click',
      guard(async () => {
        hybridInput.value = chip.dataset.hquery;
        await runPanel2Search(chip.dataset.hquery, activeMode);
      }),
    );
  });

  $('form-rep-a').addEventListener(
    'submit',
    guard(async (ev) => {
      ev.preventDefault();
      const title = $('rep-a-title').value;
      const body = $('rep-a-body').value;
      if (!title.trim()) return;
      const btn = $('btn-rep-a-submit');
      btn.disabled = true;
      try {
        await ctrl.addReplicaNote('A', title, body);
        $('rep-a-title').value = '';
        $('rep-a-body').value = '';
        await refreshReplicas('Diverged');
        if (!$('offline-toggle').checked) await runSync();
      } finally {
        btn.disabled = false;
      }
    }),
  );

  $('form-rep-b').addEventListener(
    'submit',
    guard(async (ev) => {
      ev.preventDefault();
      const title = $('rep-b-title').value;
      const body = $('rep-b-body').value;
      if (!title.trim()) return;
      const btn = $('btn-rep-b-submit');
      btn.disabled = true;
      try {
        await ctrl.addReplicaNote('B', title, body);
        $('rep-b-title').value = '';
        $('rep-b-body').value = '';
        await refreshReplicas('Diverged');
        if (!$('offline-toggle').checked) await runSync();
      } finally {
        btn.disabled = false;
      }
    }),
  );

  $('btn-sync-replicas').addEventListener('click', guard(runSync));

  $('btn-reset-playground').addEventListener(
    'click',
    guard(async () => {
      const btn = $('btn-reset-playground');
      const scaleBtn = $('btn-scale-10k');
      const benchBtn = $('btn-run-bench');
      btn.disabled = true;
      scaleBtn.disabled = true;
      benchBtn.disabled = true;
      btn.textContent = 'Resetting...';
      searchCoord.invalidatePanel1();
      searchCoord.invalidatePanel2();
      try {
        const res = await ctrl.resetPlayground({ initialDocs: 1000, initialVecDocs: 256 });
        tDocCount.textContent = res.docCount.toLocaleString();
        $('p2-vec-count').textContent = `${res.vecCount} x 32-dim HNSW`;
        scaleBtn.textContent = 'Seed 10,000 Docs';
        $('btn-sync-replicas').textContent = 'Sync Replicas (ADMC v1)';
        syncSealUiFromCommittedState();
        await runPanel1Search(searchInput.value);
        await runPanel2Search(hybridInput.value, activeMode);
        await refreshReplicas('Diverged (Reset)');
      } finally {
        btn.disabled = false;
        scaleBtn.disabled = ctrl.docCount >= 10000;
        benchBtn.disabled = false;
        btn.textContent = 'Reset Data';
      }
    }),
  );

  $('seal-toggle').addEventListener(
    'change',
    guard(async (ev) => {
      const toggle = ev.target;
      const wantOn = toggle.checked;
      toggle.disabled = true;
      $('seal-secret-input').disabled = true;
      $('btn-seal-write').disabled = true;
      $('btn-tamper-test').disabled = true;
      try {
        const res = await ctrl.toggleSeal(wantOn, $('seal-secret-input').value);
        syncSealUiFromCommittedState();
        if (ctrl.sealEnabled) {
          $('p4-tamper-status').textContent = 'Ready to verify';
          renderSealResult(res);
        }
      } catch (err) {
        syncSealUiFromCommittedState();
        throw err;
      } finally {
        toggle.disabled = false;
      }
    }),
  );

  $('seal-form').addEventListener(
    'submit',
    guard(async (ev) => {
      ev.preventDefault();
      const btn = $('btn-seal-write');
      btn.disabled = true;
      try {
        const res = await ctrl.writeSealedRecord($('seal-secret-input').value);
        renderSealResult(res);
      } finally {
        btn.disabled = !ctrl.sealEnabled;
      }
    }),
  );

  $('btn-tamper-test').addEventListener(
    'click',
    guard(async () => {
      const btn = $('btn-tamper-test');
      btn.disabled = true;
      try {
        const res = await ctrl.testSealTamper();
        if (res.rejected && res.code === 'auth-failed') {
          $('p4-tamper-status').textContent = 'PASS: Rejected (auth-failed)';
        } else {
          $('p4-tamper-status').textContent = `FAIL: ${res.message || res.code}`;
        }
      } catch (err) {
        $('p4-tamper-status').textContent = `FAIL: ${err instanceof Error ? err.message : String(err)}`;
        throw err;
      } finally {
        btn.disabled = !ctrl.sealEnabled;
      }
    }),
  );

  $('btn-run-bench').addEventListener(
    'click',
    guard(async () => {
      const btn = $('btn-run-bench');
      btn.disabled = true;
      btn.textContent = 'Running 20x...';
      try {
        const res = await ctrl.runMicroBenchmark(20);
        updateLatencyTelemetry(res.rrfMs);
      } finally {
        btn.textContent = 'Run Live Bench';
        btn.disabled = false;
      }
    }),
  );

  // Boot + initial queries BEFORE enabling controls and announcing Ready.
  try {
    const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
    const badgeLabel =
      !boot.isOpfs && boot.fallbackReason ? `${boot.storageMode} (${boot.fallbackReason})` : boot.storageMode;
    storageBadge.textContent = badgeLabel;
    storageBadge.title = boot.fallbackMessage || boot.storageMode;
    storageBadge.className = boot.isOpfs ? 'pill pill-ready' : 'pill pill-warn';
    tStorageMode.textContent = badgeLabel;
    tDocCount.textContent = boot.docCount.toLocaleString();
    $('p2-vec-count').textContent = `${boot.vecCount} x 32-dim HNSW`;
    if (boot.docCount >= 10000) {
      $('btn-scale-10k').textContent = `${boot.docCount.toLocaleString()} Docs Ready`;
    }
    renderScorecardBars($('footprint-bars'), manifest, false);
    syncSealUiFromCommittedState();

    await runPanel1Search(searchInput.value);
    await runPanel2Search(hybridInput.value, activeMode);
    await refreshReplicas('Ready to Sync');

    setBootControlsEnabled(true);
    if (boot.docCount >= 10000) {
      $('btn-scale-10k').disabled = true;
    }
    bootStatus.textContent = `Ready (${formatLatency(boot.bootMs)})`;
    bootStatus.className = 'pill pill-ready';
  } catch (err) {
    await ctrl.dispose();
    bootStatus.textContent = 'Error';
    bootStatus.className = 'pill pill-error';
    showError(`Boot failed: ${err instanceof Error ? err.message : String(err)}`);
  }

  return ctrl;
}

if (typeof document !== 'undefined' && document.getElementById('search-input')) {
  initBrowserPlayground();
}

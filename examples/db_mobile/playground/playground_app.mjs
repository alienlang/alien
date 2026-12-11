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
export const SQLJS_GZIP9_BYTES = 336384; // 328.5 KiB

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

function makeDetKey(seed) {
  const b = new Uint8Array(32);
  for (let i = 0; i < 32; i++) b[i] = ((seed * 37 + i * 17 + 13) & 0xff);
  return b;
}

function nowMs() {
  return typeof performance !== 'undefined' && typeof performance.now === 'function'
    ? performance.now()
    : Date.now();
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
   * }} [options]
   */
  constructor(options = {}) {
    this.manifest = options.manifest ?? null;
    this._fullWasmBytes = options.fullWasmBytes ?? null;
    this._fullWasmUrl = options.fullWasmUrl ?? null;
    this._loadSealWasm = options.loadSealWasm ?? null;
    this._sealWasmUrl = options.sealWasmUrl ?? null;
    this._preferOpfsWorker = options.preferOpfsWorker ?? false;

    this.storageMode = 'Initializing';
    this.isOpfs = false;
    this.host = null;
    this._workerEnv = null;
    this._workerUrl = null;

    this.catalogDb = null;
    this.repA = null;
    this.repB = null;
    this.sealedDb = null;

    this.docCount = 0;
    this.vecCount = 0;
    this.nextNotePkA = 100n;
    this.nextNotePkB = 200n;
    this.syncPassSeq = 1n;
    this.syncClockMs = 5000n;

    this.sealEnabled = false;
    this.sealLoadedBytes = 0;
    this.sealGzipBytes = 0;
    this._sealWasmBytes = null;
    this._sealCfg = {
      dbId: makeDetKey(17),
      dekAtRest: makeDetKey(65),
      groupId: SEAL_GROUP_ID,
      dekSync: makeDetKey(129),
    };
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

  _transportOpts(extra = {}) {
    if (this.isOpfs) {
      return {
        workerUrl: this._workerUrl,
        env: this._workerEnv,
        wasmUrl: this._fullWasmUrl,
        ...extra,
      };
    }
    return { host: this.host, ...extra };
  }

  async _initTransport() {
    if (this._preferOpfsWorker && typeof globalThis.Worker === 'function' && globalThis.isSecureContext === true) {
      const support = checkPlatformSupport(globalThis);
      const canTryWorker =
        support.details.wasmTailCalls &&
        support.details.webLocks &&
        typeof globalThis.navigator?.storage?.getDirectory === 'function';

      if (canTryWorker) {
        this._workerUrl = new URL('./worker.mjs', import.meta.url).href;
        // Safari exposes FileSystemSyncAccessHandle inside DedicatedWorkerGlobalScope (not window).
        // Pass a shallow env wrapper so worker.mjs's own Worker-side checkCapabilities() is authoritative.
        this._workerEnv = support.supported
          ? globalThis
          : {
              isSecureContext: true,
              WebAssembly: globalThis.WebAssembly,
              Worker: globalThis.Worker,
              navigator: globalThis.navigator,
              FileSystemSyncAccessHandle: true,
            };

        try {
          this.isOpfs = true;
          try {
            await AlienDBMobile.destroy('PlaygroundCatalog', this._transportOpts());
          } catch {
            // Fresh OPFS origin: ignore not-found.
          }
          await AlienDBMobile.create({
            name: 'PlaygroundCatalog',
            tables: CATALOG_SCHEMA,
            durabilityMode: 'normal',
            heapBudget: 16n * 1024n * 1024n,
            profile: 'full',
            ...this._transportOpts(),
          });
          this.storageMode = 'OPFS SyncAccessHandle';
          return { catalogCreated: true };
        } catch {
          AlienDBMobile.disposeSharedWorker();
          this.isOpfs = false;
        }
      }
    }

    // Automatic In-Memory OPFS Fallback (same real AlienDBWorkerHost + WasmBridge + profile_full.wasm!)
    const mem = createInMemoryOpfsProvider();
    if (!this._fullWasmBytes) {
      const resp = await fetch(this._fullWasmUrl);
      if (!resp.ok) throw new Error(`Failed to fetch profile_full.wasm (${resp.status})`);
      this._fullWasmBytes = new Uint8Array(await resp.arrayBuffer());
    }
    const fullMod = new WebAssembly.Module(this._fullWasmBytes);
    this.host = new AlienDBWorkerHost({
      storage: mem.storage,
      locks: mem.locks,
      wasmModules: { full: fullMod },
      reqBufBytes: 4 * 1024 * 1024,
      respBufBytes: 2 * 1024 * 1024,
    });
    this.isOpfs = false;
    this.storageMode = 'In-Memory Fallback';
    return { catalogCreated: false };
  }

  /** Boot the live Wasm32 playground: seed catalog, build BM25 + HNSW indexes, and setup 2 replicas. */
  async boot({ initialDocs = 1000, initialVecDocs = 256 } = {}) {
    const t0 = nowMs();
    const { catalogCreated } = await this._initTransport();

    if (!catalogCreated) {
      await AlienDBMobile.create({
        name: 'PlaygroundCatalog',
        tables: CATALOG_SCHEMA,
        durabilityMode: 'normal',
        heapBudget: 16n * 1024n * 1024n,
        profile: 'full',
        ...this._transportOpts(),
      });
    }

    this.catalogDb = await AlienDBMobile.open({
      name: 'PlaygroundCatalog',
      profile: 'full',
      ...this._transportOpts(),
    });

    // Register BM25 search on title(3.0), category(1.5), summary(1.0) with popularity rank col 4
    await this.catalogDb.maintain([10n, 1n, 1n, [[1n, 3.0], [2n, 1.5], [3n, 1.0]], true, 4n, true]);
    // Register 32-dim Cosine HNSW vector sidecar sid=100, metric=2 (Cosine), dim=32, maxBytes=8 MiB, tid=1
    await this.catalogDb.maintain([20n, 100n, 2n, BigInt(VEC_DIM), 8388608n, 1n]);

    // Seed initial catalog docs in batches of 200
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

    // Flush BM25 delta into immutable search segment for fast pref12 keystroke queries
    await this.catalogDb.maintain([11n, 1n]);

    // Index 32-dim semantic embeddings into HNSW and promote delta into immutable HNSW shard (action 23)
    const vecLimit = Math.min(initialVecDocs, docs.length);
    for (let i = 0; i < vecLimit; i++) {
      const d = docs[i];
      const emb = embedText32(`${d.title} ${d.category} ${d.summary}`);
      await this.catalogDb.maintain([21n, 100n, d.pk, emb, BigInt(i + 1), 0n]);
    }
    await this.catalogDb.maintain([23n, 100n]);
    this.vecCount = vecLimit;

    // Initialize two live CRDT sync replicas (Replica A & Replica B)
    await this._initSyncReplicas();

    const bootMs = nowMs() - t0;
    this.timings.bootMs = bootMs;
    return {
      storageMode: this.storageMode,
      isOpfs: this.isOpfs,
      docCount: this.docCount,
      vecCount: this.vecCount,
      bootMs,
    };
  }

  async _initSyncReplicas() {
    for (const name of ['PlaygroundRepA', 'PlaygroundRepB']) {
      if (this.isOpfs) {
        try {
          await AlienDBMobile.destroy(name, this._transportOpts());
        } catch {
          // Ignore not-found on fresh OPFS origin.
        }
      }
    }

    await AlienDBMobile.create({
      name: 'PlaygroundRepA',
      tables: NOTES_SYNC_SCHEMA,
      durabilityMode: 'normal',
      heapBudget: 8n * 1024n * 1024n,
      replicaId: 101n,
      profile: 'full',
      ...this._transportOpts(),
    });
    await AlienDBMobile.create({
      name: 'PlaygroundRepB',
      tables: NOTES_SYNC_SCHEMA,
      durabilityMode: 'normal',
      heapBudget: 8n * 1024n * 1024n,
      replicaId: 202n,
      profile: 'full',
      ...this._transportOpts(),
    });

    this.repA = await AlienDBMobile.open({
      name: 'PlaygroundRepA',
      profile: 'full',
      ...this._transportOpts(),
    });
    this.repB = await AlienDBMobile.open({
      name: 'PlaygroundRepB',
      profile: 'full',
      ...this._transportOpts(),
    });

    await this.repA.syncCreateGroup(SYNC_GROUP_ID);
    await this.repB.syncJoin(SYNC_GROUP_ID);

    // Seed shared note + divergent offline edits so user can test Merkle sync immediately
    await this.repA.write(
      [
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
      ],
      { physicalTimeMs: 1000n },
    );
    await this.repB.write(
      [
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
      ],
      { physicalTimeMs: 1005n },
    );
  }

  /** Scale the live catalog corpus up to `targetCount` (e.g. 10,000 docs) in chunks. */
  async scaleCorpusTo(targetCount = 10000, onProgress = null) {
    if (this.docCount >= targetCount) {
      return { docCount: this.docCount, elapsedMs: 0 };
    }
    const t0 = nowMs();
    const allDocs = generateCatalogDocs(targetCount);
    const batchSize = 250;
    let sinceFlush = 0;
    for (let i = this.docCount; i < targetCount; i += batchSize) {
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
      await this.catalogDb.write(ops);
      this.docCount = end;
      sinceFlush += ops.length;
      if (sinceFlush >= 1000) {
        await this.catalogDb.maintain([11n, 1n]);
        sinceFlush = 0;
      }
      if (typeof onProgress === 'function') {
        onProgress(end, targetCount);
      }
    }
    if (sinceFlush > 0) {
      await this.catalogDb.maintain([11n, 1n]);
    }
    return { docCount: this.docCount, elapsedMs: nowMs() - t0 };
  }

  /** Run live BM25 + pref12 prefix search and hydrate top hits. */
  async searchBm25(query, k = 6n) {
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
    const latencyMs = nowMs() - t0;
    this.timings.bm25Ms = latencyMs;

    const hits = [];
    for (const h of res.hits) {
      const row = await this.catalogDb.get(1n, h.pk);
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
    return { query: clean, hits, totalReturned: res.hits.length, latencyMs };
  }

  /** Run BM25-only, HNSW Vector ANN, or Hybrid BM25 + Vector RRF top-k search. */
  async searchVectorOrHybrid(query, mode = 'hybrid', k = 5n) {
    const clean = String(query || '').trim();
    const kBig = BigInt(k);
    const t0 = nowMs();
    let rawHits = [];

    if (mode === 'bm25') {
      if (clean) {
        const res = await this.catalogDb.search({ tableId: 1n, query: clean, k: kBig, allPrefix: true });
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
    } else {
      const qVec = embedText32(clean);
      const bm25 = clean
        ? await this.catalogDb.search({ tableId: 1n, query: clean, k: 20n, allPrefix: true })
        : { hits: [] };
      rawHits = await this.catalogDb.vectorSearch({
        structId: 100n,
        vector: qVec,
        k: kBig,
        efSearch: 32n,
        exact: false,
        bm25Pks: bm25.hits.map((h) => h.pk),
        rrfK: 60.0,
      });
    }

    const latencyMs = nowMs() - t0;
    if (mode === 'vector') this.timings.vecMs = latencyMs;
    else if (mode === 'hybrid') this.timings.rrfMs = latencyMs;
    else this.timings.bm25Ms = latencyMs;

    const hits = [];
    for (const h of rawHits) {
      const row = await this.catalogDb.get(1n, h.pk);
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
    return { mode, query: clean, hits, latencyMs };
  }

  /** Query all live notes on Replica A or Replica B. */
  async listReplicaNotes(which) {
    const db = which === 'A' ? this.repA : this.repB;
    const res = await db.query({
      tableId: 1n,
      access: { kind: 'scan' },
      page: { kind: 'all', limit: 64n },
    });
    return res.rows.map((r) => ({
      pk: r.pk,
      title: r.values[1],
      body: r.values[2],
      author: r.values[3],
    }));
  }

  /** Insert a new note on Replica A or Replica B. */
  async addReplicaNote(which, title, body) {
    const db = which === 'A' ? this.repA : this.repB;
    const pk = which === 'A' ? this.nextNotePkA++ : this.nextNotePkB++;
    const author = which === 'A' ? 'Replica A' : 'Replica B';
    this.syncClockMs += 10n;
    await db.write(
      [
        {
          kind: 'insert',
          tableId: 1n,
          row: { pk, values: [pk, String(title).trim(), String(body || '').trim() || 'Offline edit', author] },
        },
      ],
      { physicalTimeMs: this.syncClockMs },
    );
    return { pk, notes: await this.listReplicaNotes(which) };
  }

  /** Update an existing note's body on Replica A or Replica B to exercise cell-level LWW merge. */
  async editReplicaNote(which, pk, newBody) {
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
            [2n, String(newBody).trim()],
            [3n, author],
          ],
        },
      ],
      { physicalTimeMs: this.syncClockMs },
    );
    return await this.listReplicaNotes(which);
  }

  /** Run live bidirectional ADMC v1 Merkle-tree reconciliation between Replica A and Replica B. */
  async syncReplicas() {
    const t0 = nowMs();
    const passId = this.syncPassSeq++;
    let wireBytes = 0;
    let rounds = 0;

    let stepA = await this.repA.syncPass('repB', passId, 16n);
    while (rounds < 16 && stepA.kind === 1n && stepA.wire instanceof Uint8Array && stepA.wire.byteLength > 0) {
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
    }

    const latencyMs = nowMs() - t0;
    this.timings.syncMs = latencyMs;
    const notesA = await this.listReplicaNotes('A');
    const notesB = await this.listReplicaNotes('B');
    const converged =
      stepA.kind === 2n &&
      notesA.length === notesB.length &&
      notesA.every((a, i) => a.pk === notesB[i].pk && a.title === notesB[i].title && a.body === notesB[i].body);

    return { converged, rounds, wireBytes, latencyMs, notesA, notesB };
  }

  /** Toggle ADME v1 authenticated encryption; lazy-loads profile_seal.wasm ONLY when enabled. */
  async toggleSeal(enabled, secretText = 'Top-secret local-first medical note #42') {
    if (!enabled) {
      if (this.sealedDb && !this.sealedDb.closed) {
        await this.sealedDb.close();
      }
      this.sealedDb = null;
      this.sealEnabled = false;
      return { enabled: false, sealLoadedBytes: this.sealLoadedBytes, sealGzipBytes: this.sealGzipBytes };
    }

    const t0 = nowMs();
    // Lazy-load profile_seal.wasm on first activation
    if (this.sealLoadedBytes === 0) {
      if (typeof this._loadSealWasm === 'function') {
        this._sealWasmBytes = await this._loadSealWasm();
        this.sealLoadedBytes = this._sealWasmBytes.byteLength;
      } else if (this._sealWasmUrl) {
        const resp = await fetch(this._sealWasmUrl);
        if (!resp.ok) throw new Error(`Failed to fetch profile_seal.wasm (${resp.status})`);
        this._sealWasmBytes = new Uint8Array(await resp.arrayBuffer());
        this.sealLoadedBytes = this._sealWasmBytes.byteLength;
      }
      this.sealGzipBytes = this.manifest?.modules?.profile_seal?.gzip9_bytes ?? 0;
    }

    if (this.sealedDb && !this.sealedDb.closed) {
      await this.sealedDb.close();
      this.sealedDb = null;
    }

    try {
      await AlienDBMobile.destroy('PlaygroundSealed', this._transportOpts());
    } catch {
      // Fresh sealed DB
    }

    const sealOpt = { seal: this._sealCfg, sealWasmBytes: this._sealWasmBytes };

    await AlienDBMobile.create({
      name: 'PlaygroundSealed',
      tables: SEALED_SCHEMA,
      durabilityMode: 'full',
      heapBudget: 8n * 1024n * 1024n,
      profile: 'full',
      ...this._transportOpts(sealOpt),
    });

    this.sealedDb = await AlienDBMobile.open({
      name: 'PlaygroundSealed',
      profile: 'full',
      requireWritable: true,
      ...this._transportOpts(sealOpt),
    });

    this.sealEnabled = true;
    this._sealRev = 1n;
    const res = await this.writeSealedRecord(secretText, t0);
    return { enabled: true, ...res };
  }

  /** Write and checkpoint an encrypted record, read it back, and seal an ADMC sync frame. */
  async writeSealedRecord(secretText, startMs = null) {
    if (!this.sealedDb || this.sealedDb.closed) {
      throw new AlienDBError('invalid-state', 'sealed database is not active');
    }
    const t0 = startMs ?? nowMs();
    const rev = this._sealRev++;
    await this.sealedDb.write(
      [
        {
          kind: 'upsert',
          tableId: 1n,
          row: { pk: 1n, values: [1n, String(secretText), rev] },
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

  /** Flip 1 bit in the last sealed ADME envelope and prove fail-closed auth-failed rejection. */
  async testSealTamper() {
    if (!this.sealedDb || !this._lastSealedEnv) {
      throw new AlienDBError('invalid-state', 'enable ADME v1 seal before testing tamper detection');
    }
    const tampered = this._lastSealedEnv.slice();
    tampered[tampered.byteLength - 1] ^= 0x01;
    try {
      await this.sealedDb.syncOpen(1, tampered);
      return { rejected: false, code: 'unexpected-accept', message: 'Tampered envelope was accepted' };
    } catch (err) {
      return {
        rejected: true,
        code: err instanceof AlienDBError ? err.code : 'error',
        message: err instanceof Error ? err.message : String(err),
      };
    }
  }

  /** Run a quick 20-iteration median latency sweep on this device's live Wasm instance. */
  async runMicroBenchmark(iters = 20) {
    const median = (arr) => {
      const s = arr.slice().sort((a, b) => a - b);
      return s[Math.floor(s.length / 2)];
    };

    const qVec = embedText32('offline encrypted sync');
    const bm25Samples = [];
    const vecSamples = [];
    const rrfSamples = [];

    for (let i = 0; i < iters; i++) {
      let t = nowMs();
      const bm = await this.catalogDb.search({ tableId: 1n, query: 'wasm', k: 6n, allPrefix: true });
      bm25Samples.push(nowMs() - t);

      t = nowMs();
      await this.catalogDb.vectorSearch({ structId: 100n, vector: qVec, k: 5n, efSearch: 32n, exact: false });
      vecSamples.push(nowMs() - t);

      t = nowMs();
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
      bm25Ms: this.timings.bm25Ms,
      vecMs: this.timings.vecMs,
      rrfMs: this.timings.rrfMs,
    };
  }

  async dispose() {
    const dbs = [this.sealedDb, this.repA, this.repB, this.catalogDb];
    this.sealedDb = null;
    this.repA = null;
    this.repB = null;
    this.catalogDb = null;
    for (const db of dbs) {
      if (db && !db.closed) {
        try {
          await db.close();
        } catch {
          // Ignore teardown errors
        }
      }
    }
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

function renderScorecardBars(container, manifest, sealLoaded) {
  container.textContent = '';
  const sc = manifest?.scorecard ?? {};
  const sqljsBytes = sc.sqljs_gzip9_bytes ?? SQLJS_GZIP9_BYTES;
  const fullGz = manifest?.modules?.profile_full?.gzip9_bytes ?? sc.full_gzip9_bytes ?? 500942;
  const sealGz = manifest?.modules?.profile_seal?.gzip9_bytes ?? sc.seal_gzip9_bytes ?? 90000;
  const localGz = sc.local_gzip9_bytes ?? 235220;
  const coreGz = sc.core_gzip9_bytes ?? 322851;
  const searchGz = sc.search_gzip9_bytes ?? 434980;

  const pctVsSqljs = Math.round(((sqljsBytes - localGz) / sqljsBytes) * 100);
  const rows = [
    { name: `AlienDB local (${pctVsSqljs}% smaller vs sql.js)`, bytes: localGz, cls: '' },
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
  const maxBytes = Math.max(...rows.map((r) => r.bytes), sqljsBytes, 1);

  for (const r of rows) {
    const rowEl = createEl('div', 'bar-row');
    const meta = createEl('div', 'bar-meta');
    meta.append(createEl('span', 'bar-name', r.name), createEl('span', 'bar-size', formatBytes(r.bytes)));
    const prog = document.createElement('progress');
    prog.className = `bar-progress ${r.cls}`.trim();
    prog.max = maxBytes;
    prog.value = r.bytes;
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

async function initBrowserPlayground() {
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
    bootStatus.textContent = 'Error';
    bootStatus.className = 'pill pill-error';
  };

  let manifest = null;
  try {
    const mResp = await fetch('./playground_manifest.json');
    if (mResp.ok) manifest = await mResp.json();
  } catch {
    manifest = null;
  }

  const fullUrl = new URL('./profile_full.wasm', import.meta.url).href;
  const sealUrl = new URL('./profile_seal.wasm', import.meta.url).href;
  if (manifest?.modules?.profile_full) {
    const m = manifest.modules.profile_full;
    tWasmSize.textContent = `${formatBytes(m.gzip9_bytes)} gz / ${formatBytes(m.bytes)} raw`;
  } else {
    tWasmSize.textContent = 'profile_full.wasm';
  }

  const ctrl = new PlaygroundController({
    manifest,
    fullWasmUrl: fullUrl,
    sealWasmUrl: sealUrl,
    preferOpfsWorker: true,
  });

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
    const res = await ctrl.searchBm25(q, 6n);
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
    $('p2-mode-label').textContent = labels[mode];
    const res = await ctrl.searchVectorOrHybrid(q, mode, 5n);
    $('p2-latency').textContent = formatLatency(res.latencyMs);
    renderResultList($('p2-results'), res.hits, badges[mode]);
    updateLatencyTelemetry(res.latencyMs);
  };

  const refreshReplicas = async (stateText = null) => {
    const notesA = await ctrl.listReplicaNotes('A');
    const notesB = await ctrl.listReplicaNotes('B');
    const onQuickEdit = async (which, note) => {
      const stamped = `${note.body.split(' [edited')[0]} [edited on ${which} @ ${new Date().toLocaleTimeString()}]`;
      await ctrl.editReplicaNote(which, note.pk, stamped);
      await refreshReplicas('Diverged');
      if (!$('offline-toggle').checked) {
        await runSync();
      }
    };
    renderReplicaNotes($('rep-a-list'), $('rep-a-count'), notesA, 'A', onQuickEdit);
    renderReplicaNotes($('rep-b-list'), $('rep-b-count'), notesB, 'B', onQuickEdit);
    if (stateText) $('p3-state').textContent = stateText;
  };

  const runSync = async () => {
    const btn = $('btn-sync-replicas');
    btn.disabled = true;
    try {
      const res = await ctrl.syncReplicas();
      $('p3-state').textContent = res.converged ? 'Converged' : 'Partial';
      $('p3-wire').textContent = formatBytes(res.wireBytes);
      $('p3-rounds').textContent = String(res.rounds);
      $('p3-latency').textContent = formatLatency(res.latencyMs);
      await refreshReplicas(res.converged ? 'Converged' : 'Partial');
      updateLatencyTelemetry(res.latencyMs);
    } finally {
      btn.disabled = false;
    }
  };

  try {
    const boot = await ctrl.boot({ initialDocs: 1000, initialVecDocs: 256 });
    bootStatus.textContent = `Ready (${formatLatency(boot.bootMs)})`;
    bootStatus.className = 'pill pill-ready';
    storageBadge.textContent = boot.storageMode;
    storageBadge.className = boot.isOpfs ? 'pill pill-ready' : 'pill pill-warn';
    tStorageMode.textContent = boot.storageMode;
    tDocCount.textContent = boot.docCount.toLocaleString();
    $('p2-vec-count').textContent = `${boot.vecCount} x 32-dim HNSW`;
    renderScorecardBars($('footprint-bars'), manifest, false);

    // Initial live queries
    await runPanel1Search($('search-input').value);
    await runPanel2Search($('hybrid-input').value, activeMode);
    await refreshReplicas('Diverged (Ready to Sync)');
  } catch (err) {
    showError(`Boot failed: ${err instanceof Error ? err.message : String(err)}`);
    return;
  }

  // Panel 1 listeners: live keystroke search + chips + 10k scale button
  const searchInput = $('search-input');
  let p1Seq = 0;
  searchInput.addEventListener('input', async () => {
    const seq = ++p1Seq;
    const q = searchInput.value;
    document.querySelectorAll('.chip[data-query]').forEach((c) => {
      c.classList.toggle('active', c.dataset.query === q.trim());
    });
    if (seq === p1Seq) await runPanel1Search(q);
  });

  document.querySelectorAll('.chip[data-query]').forEach((chip) => {
    chip.addEventListener('click', async () => {
      searchInput.value = chip.dataset.query;
      document.querySelectorAll('.chip[data-query]').forEach((c) => c.classList.toggle('active', c === chip));
      await runPanel1Search(chip.dataset.query);
    });
  });

  $('btn-scale-10k').addEventListener('click', async () => {
    const btn = $('btn-scale-10k');
    btn.disabled = true;
    btn.textContent = 'Seeding 10,000...';
    try {
      const res = await ctrl.scaleCorpusTo(10000, (done, total) => {
        tDocCount.textContent = `${done.toLocaleString()} / ${total.toLocaleString()}`;
      });
      tDocCount.textContent = res.docCount.toLocaleString();
      btn.textContent = `10,000 Docs Ready (${formatLatency(res.elapsedMs)})`;
      await runPanel1Search(searchInput.value);
    } catch (err) {
      btn.disabled = false;
      btn.textContent = 'Seed 10,000 Docs';
      showError(String(err));
    }
  });

  // Panel 2 listeners: mode toggles + input + presets
  const hybridInput = $('hybrid-input');
  hybridInput.addEventListener('input', () => runPanel2Search(hybridInput.value, activeMode));
  document.querySelectorAll('.mode-btn[data-mode]').forEach((btn) => {
    btn.addEventListener('click', async () => {
      document.querySelectorAll('.mode-btn[data-mode]').forEach((b) => b.classList.toggle('active', b === btn));
      await runPanel2Search(hybridInput.value, btn.dataset.mode);
    });
  });
  document.querySelectorAll('.hybrid-chip[data-hquery]').forEach((chip) => {
    chip.addEventListener('click', async () => {
      hybridInput.value = chip.dataset.hquery;
      await runPanel2Search(chip.dataset.hquery, activeMode);
    });
  });

  // Panel 3 listeners: add notes on A/B + sync button
  $('form-rep-a').addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const title = $('rep-a-title').value;
    const body = $('rep-a-body').value;
    if (!title.trim()) return;
    await ctrl.addReplicaNote('A', title, body);
    $('rep-a-title').value = '';
    $('rep-a-body').value = '';
    await refreshReplicas('Diverged');
    if (!$('offline-toggle').checked) await runSync();
  });

  $('form-rep-b').addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const title = $('rep-b-title').value;
    const body = $('rep-b-body').value;
    if (!title.trim()) return;
    await ctrl.addReplicaNote('B', title, body);
    $('rep-b-title').value = '';
    $('rep-b-body').value = '';
    await refreshReplicas('Diverged');
    if (!$('offline-toggle').checked) await runSync();
  });

  $('btn-sync-replicas').addEventListener('click', runSync);

  // Panel 4 listeners: lazy-load ADME v1 seal toggle + write + tamper check
  const renderSealResult = (res) => {
    const sizeText = res.sealGzipBytes > 0
      ? `${formatBytes(res.sealGzipBytes)} gz / ${formatBytes(res.sealLoadedBytes)} raw`
      : formatBytes(res.sealLoadedBytes);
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

  $('seal-toggle').addEventListener('change', async (ev) => {
    const on = ev.target.checked;
    try {
      const res = await ctrl.toggleSeal(on, $('seal-secret-input').value);
      $('seal-controls').hidden = !on;
      $('seal-off-note').hidden = on;
      if (on) {
        $('p4-tamper-status').textContent = 'Ready to verify';
        renderSealResult(res);
      } else {
        $('p4-module-badge').textContent = `Paused (${formatBytes(res.sealLoadedBytes)} cached)`;
        $('p4-module-badge').className = 'pill pill-info';
        tSealStatus.textContent = 'OFF';
        renderScorecardBars($('footprint-bars'), manifest, false);
      }
    } catch (err) {
      ev.target.checked = false;
      showError(`ADME v1 seal failed: ${err instanceof Error ? err.message : String(err)}`);
    }
  });

  $('seal-form').addEventListener('submit', async (ev) => {
    ev.preventDefault();
    const res = await ctrl.writeSealedRecord($('seal-secret-input').value);
    renderSealResult(res);
  });

  $('btn-tamper-test').addEventListener('click', async () => {
    const res = await ctrl.testSealTamper();
    $('p4-tamper-status').textContent = res.rejected
      ? `PASS: Rejected (${res.code})`
      : 'FAIL: Tamper not caught';
  });

  // Panel 5 listener: run live 20-iter device micro-benchmark
  $('btn-run-bench').addEventListener('click', async () => {
    const btn = $('btn-run-bench');
    btn.disabled = true;
    btn.textContent = 'Running 20x...';
    try {
      const res = await ctrl.runMicroBenchmark(20);
      updateLatencyTelemetry(res.rrfMs);
      btn.textContent = 'Run Live Bench';
    } finally {
      btn.disabled = false;
    }
  });
}

if (typeof document !== 'undefined' && document.getElementById('search-input')) {
  initBrowserPlayground();
}

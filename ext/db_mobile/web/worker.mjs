/**
 * Dedicated Worker shell for AlienDB Mobile (Storage Design sections 8, 9; Design section 5.6).
 * Pure binary parsers, ADMN/ADMS/ADRS structural validators, CRC32C, and record codecs
 * are routed through compiled Pure-.aln Wasm32 (`admp_codec.mjs` / `web_codec.wasm`).
 * Keeps JS strictly to Web Worker lifecycle, serial queueing, incarnation fencing,
 * OPFS I/O orchestration, Section 9 trap drain, and MessagePort RPC dispatch.
 */

import {
  ADMS_MAX_FILE_BYTES,
  ADMS_MIN_BYTES,
  ADMS_V2_MAX_FILE_BYTES,
  ADMS_V2_MIN_BYTES,
  ADMQ_MAX_BYTES,
  ADMR_MAX_BYTES,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  OP,
  assertI61,
  assertU60,
  crc32c,
  crc32cUpdate,
  durModeFromName,
  errorCodeFromStatus,
  findManifestSegMeta,
  hasWebCodec,
  initWebCodec,
  isEngineFileName,
  isSealedManifestSlotBytes,
  readU16LE,
  readU32LE,
  readU64LE,
  verifyAdrsFullStructSh,
  verifySealedInnerV1,
} from './admp_codec.mjs';
import { OpfsAdapter, isProtectedDbFile } from './opfs_adapter.mjs';
import { WasmBridge, WasmSealBridge, profileLevelFromName } from './wasm_bridge.mjs';

export const DEFAULT_MAX_SLOTS = 4;
export const DEFAULT_WORKER_MEMORY_BUDGET = 256 * 1024 * 1024;
export const DEFAULT_DB_HEAP_BUDGET = 16 * 1024 * 1024;
export const DEFAULT_GC_HEADROOM = 1 * 1024 * 1024;
export const STATIC_QUARANTINE_OVERHEAD = 8 * 1024;
export const BOOTSTRAP_ALLOWANCE = 256 * 1024;
export const DESTROY_ALLOWANCE = 256 * 1024;
export const BASE_WASM_RUNTIME_OVERHEAD = 2 * 1024 * 1024;

const WEB_CHUNK_BYTES = 1048576;
const WEB_MAX_SEALED_SEG_BYTES = 67371192;

const defaultRandomBytes = (n) => globalThis.crypto.getRandomValues(new Uint8Array(n));
const randomU60 = (rng) => {
  const b = rng(8);
  const v = (BigInt(readU32LE(b, 4) & 0x0fffffff) << 32n) | BigInt(readU32LE(b, 0));
  return v === 0n ? 1n : v;
};

/** Deep-clone and freeze an Mv argument tree synchronously so queued caller mutations cannot smuggle blocked ops. */
function cloneMvSnapshot(v, depth = 0) {
  if (depth > 16) throw new AlienDBError('bad-arg', 'maintain arguments exceed maximum nesting depth');
  if (v === null || v === undefined || typeof v === 'boolean' || typeof v === 'bigint' ||
      typeof v === 'number' || typeof v === 'string') return v;
  if (v instanceof Uint8Array) return new Uint8Array(v);
  if (Array.isArray(v)) return Object.freeze(v.map((x) => cloneMvSnapshot(x, depth + 1)));
  throw new AlienDBError('bad-arg', 'unsupported value type in maintain arguments');
}

function parseOpenVerifyOpt(v) {
  if (v === undefined || v === null || v === 0) return 0;
  if (v === 'full' || v === 1) return 1;
  if (v === 'lazy-block' || v === 2) return 2;
  throw new AlienDBError('bad-arg', `invalid openVerify option: ${String(v)}`);
}

function parseSegFormatOpt(v) {
  if (v === undefined || v === null || v === 0) return 0;
  if (v === 1 || v === 1n) return 1;
  if (v === 2 || v === 2n) return 2;
  throw new AlienDBError('bad-arg', `invalid segFormat option: ${String(v)}`);
}

function sealSegKindFromName(fname) {
  if (fname === 'genesis.adms') return 1;
  if (fname.startsWith('seg-')) return 2;
  if (fname.startsWith('reg-')) return 3;
  if (fname.startsWith('idx-')) return 4;
  if (fname.startsWith('fts-')) return 5;
  if (fname.startsWith('vec-')) return 6;
  return 0;
}

function sealSegKindFromAdms(bytes, fallback = 0) {
  if (bytes instanceof Uint8Array && bytes.byteLength >= 9 && readU32LE(bytes, 0) === 0x534d4441 &&
      bytes[8] >= 1 && bytes[8] <= 6) {
    return bytes[8];
  }
  return fallback;
}

function parseLogSeq(fname) {
  const m = /^log-([1-9][0-9]*)\.adml$/.exec(fname);
  return m ? BigInt(m[1]) : null;
}

/** Verify OPFS FileSystemFileHandle.createSyncAccessHandle availability inside the Worker (section 2). */
export function checkWorkerSyncHandleSupport(env = globalThis) {
  return Boolean(
    env?.FileSystemSyncAccessHandle !== undefined ||
      typeof env?.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function',
  );
}

const COL_TYPES = Object.assign(Object.create(null), { i64: 0n, f64: 1n, bool: 2n, str: 3n, bytes: 4n });
const SYNC_GRANS = Object.assign(Object.create(null), { local: 0n, cell: 1n, row: 2n });
const valScalar = (v) => (typeof v === 'bigint' ? assertI61(v, 'row value') : v);

function encodeTableSchema(t) {
  const cols = t.columns.map((c) => {
    if (typeof c.type !== 'string' || !Object.hasOwn(COL_TYPES, c.type)) {
      throw new AlienDBError('bad-argument', `unknown column type: ${c.type}`);
    }
    const hasMax = c.maxBytes !== undefined && c.maxBytes !== null;
    const hasRange = c.min !== undefined || c.max !== undefined;
    return [
      assertI61(c.id, 'column.id'), c.name, COL_TYPES[c.type], Boolean(c.nullable),
      hasMax, hasMax ? assertI61(c.maxBytes, 'column.maxBytes') : 0n,
      hasRange, hasRange ? assertI61(c.min ?? 0n, 'column.min') : 0n, hasRange ? assertI61(c.max ?? 0n, 'column.max') : 0n,
    ];
  });
  const gran = t.syncGranularity ?? 'local';
  if (typeof gran !== 'string' || !Object.hasOwn(SYNC_GRANS, gran)) {
    throw new AlienDBError('bad-argument', `unknown sync granularity: ${gran}`);
  }
  return [
    assertI61(t.id, 'table.id'), t.name, assertI61(t.version, 'table.version'), t.pkColumn,
    SYNC_GRANS[gran], assertI61(t.extraLocalStructs ?? 0n, 'table.extraLocalStructs'), cols,
  ];
}

function encodeWriteOp(op) {
  if (!op || typeof op !== 'object') throw new AlienDBError('bad-argument', 'write op must be an object');
  const tid = assertI61(op.tableId, 'writeOp.tableId');
  if (op.kind === 'insert' || op.kind === 'upsert') {
    return [op.kind === 'insert' ? 1n : 2n, tid, [assertI61(op.row.pk, 'row.pk'), op.row.values.map(valScalar)]];
  }
  if (op.kind === 'update') {
    return [3n, tid, assertI61(op.pk, 'update.pk'), op.patches.map(([ci, v]) => [assertI61(ci, 'patch.col'), valScalar(v)])];
  }
  if (op.kind === 'delete') return [4n, tid, assertI61(op.pk, 'delete.pk')];
  throw new AlienDBError('bad-argument', `unknown write op kind: ${op.kind}`);
}

function encodeQuerySpec(spec) {
  const acc = spec.access;
  const access = !acc || acc.kind === 'scan'
    ? [2n]
    : acc.kind === 'pk'
      ? [0n, assertI61(acc.pk, 'access.pk')]
      : acc.kind === 'pk-range'
        ? [1n, assertI61(acc.lo, 'access.lo'), assertI61(acc.hi, 'access.hi')]
        : (() => { throw new AlienDBError('bad-argument', `unknown access path kind: ${acc.kind}`); })();
  const p = spec.page;
  const page = !p ? null : p.kind === 'all'
    ? [0n, assertI61(p.limit, 'page.limit')]
    : p.kind === 'pk-cursor'
      ? [1n, Boolean(p.hasAfter), assertI61(p.afterPk, 'page.afterPk'), assertI61(p.limit, 'page.limit')]
      : p.kind === 'offset'
        ? [2n, assertI61(p.handleId, 'page.handleId'), assertI61(p.lsn, 'page.lsn'), assertI61(p.offset, 'page.offset'), assertI61(p.limit, 'page.limit')]
        : (() => { throw new AlienDBError('bad-argument', `unknown page spec kind: ${p.kind}`); })();
  const aggMode = assertI61(spec.aggMode ?? 0n, 'query.aggMode');
  const out = [
    assertI61(spec.tableId, 'query.tableId'), access, spec.predicate ?? null,
    spec.sorts ? spec.sorts.map((s) => [assertI61(s.col, 'sort.col'), Boolean(s.desc), Boolean(s.nullsLast)]) : null,
    page,
    spec.projection ? spec.projection.map((c) => assertI61(c, 'projection.col')) : null,
    spec.budget ? [assertI61(spec.budget.maxWork, 'budget.maxWork'), assertI61(spec.budget.maxHeap, 'budget.maxHeap'), assertI61(spec.budget.maxRows, 'budget.maxRows')] : null,
    aggMode,
  ];
  if (aggMode === 1n) out.push(spec.aggOps ?? []);
  else if (aggMode === 2n) out.push(spec.aggOps ?? [], assertI61(spec.groupCol, 'query.groupCol'));
  return out;
}

function decodeQueryBody(body) {
  if (!Array.isArray(body)) throw new AlienDBError('protocol-error', 'invalid query response body');
  if (body.length === 7) {
    const rows = Array.isArray(body[2]) ? body[2].map((r) => ({ pk: r[0], values: r[1] })) : [];
    return { handleId: body[0], lsn: body[1], rows, hasMore: body[3], nextPk: body[4], workCharged: body[5], heapCharged: body[6], rawBody: body };
  }
  return { handleId: body[0], lsn: body[1], rows: [], hasMore: false, nextPk: 0n, workCharged: body[3] ?? 0n, heapCharged: body[4] ?? 0n, rawBody: body };
}

/** Per-Worker slot & memory admission controller (Storage Design section 8). */
export class WorkerAdmission {
  constructor({ maxSlots = DEFAULT_MAX_SLOTS, workerMemoryBudget = DEFAULT_WORKER_MEMORY_BUDGET, staticOverhead = STATIC_QUARANTINE_OVERHEAD } = {}) {
    this._maxSlots = maxSlots;
    this._totalBudget = workerMemoryBudget;
    this._staticOverhead = staticOverhead;
    this._usedSlots = 0;
    this._reservedBytes = staticOverhead;
  }
  get maxSlots() { return this._maxSlots; }
  get usedSlots() { return this._usedSlots; }
  get reservedBytes() { return this._reservedBytes; }
  get remainingBytes() { return Math.max(0, this._totalBudget - this._reservedBytes); }

  reserve(initialBytes) {
    if (this._usedSlots >= this._maxSlots) {
      throw new AlienDBError('capacity-exceeded', `worker open/lifecycle slot limit reached (${this._maxSlots})`);
    }
    if (initialBytes < 0 || this._reservedBytes + initialBytes > this._totalBudget) {
      throw new AlienDBError('capacity-exceeded', `worker memory budget exceeded (need ${initialBytes}, remaining ${this.remainingBytes})`);
    }
    this._usedSlots += 1;
    this._reservedBytes += initialBytes;
    let curBytes = initialBytes, released = false;
    const self = this;
    return {
      get bytes() { return curBytes; },
      get released() { return released; },
      addBytes(extra) {
        if (released) throw new AlienDBError('handle-poisoned', 'reservation already released');
        if (extra < 0 || self._reservedBytes + extra > self._totalBudget) {
          throw new AlienDBError('capacity-exceeded', `stage 2 worker memory budget exceeded (need +${extra}, remaining ${self.remainingBytes})`);
        }
        self._reservedBytes += extra;
        curBytes += extra;
      },
      release() {
        if (released) return;
        released = true;
        self._usedSlots = Math.max(0, self._usedSlots - 1);
        self._reservedBytes = Math.max(self._staticOverhead, self._reservedBytes - curBytes);
        curBytes = 0;
      },
    };
  }
}

export class AlienDBWorkerHost {
  constructor(options = {}) {
    if (options.codecWasmBytes) initWebCodec(options.codecWasmBytes);
    this._randomBytes = options.randomBytes ?? defaultRandomBytes;
    this.adapter = options.adapter ?? new OpfsAdapter({
      storage: options.storage, locks: options.locks, randomBytes: this._randomBytes,
      nowMs: options.nowMs, durabilityClass: options.durabilityClass,
    });
    this.admission = new WorkerAdmission({
      maxSlots: options.maxSlots ?? DEFAULT_MAX_SLOTS,
      workerMemoryBudget: options.workerMemoryBudget ?? DEFAULT_WORKER_MEMORY_BUDGET,
    });
    this._reqBufBytes = options.reqBufBytes ?? ADMQ_MAX_BYTES;
    this._respBufBytes = options.respBufBytes ?? ADMR_MAX_BYTES;
    this._runtimeOverhead = BASE_WASM_RUNTIME_OVERHEAD + this._reqBufBytes + this._respBufBytes;
    this._bridgeFactory = options.bridgeFactory ?? ((mod, opts) => new WasmBridge(mod, opts));
    this._compiledModules = new Map();
    if (options.wasmModules) {
      for (const [key, src] of Object.entries(options.wasmModules)) {
        this._compiledModules.set(key, src instanceof WebAssembly.Module ? src : new WebAssembly.Module(src));
      }
    }
    this._persisted = Boolean(options.persisted);
    this._hasCustomStorage = Boolean(options.storage || options.adapter);
    this._workerEnv = options.workerEnv ?? globalThis;
    this._enforceSyncHandleProbe = options.enforceSyncHandleProbe ?? !this._hasCustomStorage;
    this._nextDbHandle = 1;
    this._nextIncarnation = 1n;
    this._openDbs = new Map();
    this._droppedLateReports = 0;
    this._classProbeCount = 0;
    this._codecInitPromise = null;
    this._codecFetchTried = false;
  }

  get persisted() { return this._persisted; }
  setPersisted(val) { this._persisted = Boolean(val); }
  get droppedLateReports() { return this._droppedLateReports; }
  get classProbeCount() { return this._classProbeCount; }
  get openDbCount() { return this._openDbs.size; }

  /** Initialize or auto-load web_codec.wasm inside the browser Worker (falls back cleanly if default URL absent). */
  async _ensureWebCodec(codecWasmBytes = undefined, codecWasmUrl = undefined, wasmUrl = undefined) {
    if (codecWasmBytes) { initWebCodec(codecWasmBytes); return true; }
    if (hasWebCodec()) return true;
    const explicit = codecWasmUrl != null;
    if (!explicit && this._codecFetchTried) return false;
    if (this._codecInitPromise) return await this._codecInitPromise;
    let url = null;
    if (explicit) url = String(codecWasmUrl);
    else if (typeof fetch === 'function') {
      try {
        url = wasmUrl ? new URL('web_codec.wasm', String(wasmUrl)).href : new URL('./dist/web_codec.wasm', import.meta.url).href;
      } catch { url = null; }
    }
    if (!url) { this._codecFetchTried = true; return false; }
    this._codecInitPromise = (async () => {
      try {
        const resp = await fetch(url);
        if (!resp.ok) {
          if (explicit) throw new AlienDBError('unsupported-platform', `failed to fetch web_codec.wasm (${resp.status})`);
          this._codecFetchTried = true;
          return false;
        }
        initWebCodec(new Uint8Array(await resp.arrayBuffer()));
        return true;
      } catch (err) {
        if (explicit) {
          if (err instanceof AlienDBError) throw err;
          throw new AlienDBError('unsupported-platform', `failed to load web_codec.wasm: ${err instanceof Error ? err.message : String(err)}`);
        }
        this._codecFetchTried = true;
        return false;
      } finally { this._codecInitPromise = null; }
    })();
    return await this._codecInitPromise;
  }

  async initCodec(opts = {}) {
    return { active: await this._ensureWebCodec(opts?.codecWasmBytes, opts?.codecWasmUrl, opts?.wasmUrl) };
  }

  checkCapabilities() {
    if (this._enforceSyncHandleProbe && !checkWorkerSyncHandleSupport(this._workerEnv)) {
      throw new AlienDBError('unsupported-platform', 'OPFS FileSystemFileHandle.createSyncAccessHandle is unavailable in this Worker');
    }
    return { opfsSyncHandle: true };
  }

  registerWasmModule(profile, source) {
    this._compiledModules.set(profile, source instanceof WebAssembly.Module ? source : new WebAssembly.Module(source));
  }

  _createBridgeForProfile(mod, expectedProfileLevel) {
    const bridge = this._bridgeFactory(mod, { reqBufBytes: this._reqBufBytes, respBufBytes: this._respBufBytes, expectedProfileLevel });
    if (bridge.profileLevel !== expectedProfileLevel) {
      bridge.dispose();
      throw new AlienDBError('unsupported-profile', `wasm module profile level ${bridge.profileLevel} does not match requested profile level ${expectedProfileLevel}`);
    }
    return bridge;
  }

  async _resolveWasmModule(profile = 'core', wasmBytes = undefined, wasmUrl = undefined) {
    if (wasmBytes) return wasmBytes instanceof WebAssembly.Module ? wasmBytes : new WebAssembly.Module(wasmBytes);
    if (this._compiledModules.has(profile)) return this._compiledModules.get(profile);
    const effectiveUrl = wasmUrl ?? (typeof fetch === 'function' ? new URL(`./dist/profile_${profile}.wasm`, import.meta.url).href : undefined);
    if (!effectiveUrl) throw new AlienDBError('unsupported-platform', `no wasm module registered for profile ${profile}`);
    const key = String(effectiveUrl);
    if (this._compiledModules.has(key)) return this._compiledModules.get(key);
    let resp;
    try { resp = await fetch(effectiveUrl); } catch (err) {
      throw new AlienDBError('unsupported-platform', `failed to fetch wasm module for profile ${profile} from ${key}: ${err instanceof Error ? err.message : String(err)}`);
    }
    if (!resp.ok) throw new AlienDBError('unsupported-platform', `failed to fetch wasm module for profile ${profile} (${resp.status})`);
    const mod = new WebAssembly.Module(new Uint8Array(await resp.arrayBuffer()));
    this._compiledModules.set(key, mod);
    return mod;
  }

  async _resolveSealBridge(sealWasmBytes, sealWasmUrl) {
    if (sealWasmBytes) {
      const mod = sealWasmBytes instanceof WebAssembly.Module ? sealWasmBytes : new WebAssembly.Module(sealWasmBytes);
      const bridge = new WasmSealBridge(mod);
      this._compiledModules.set('seal', mod);
      return bridge;
    }
    if (sealWasmUrl) {
      const key = `seal:${String(sealWasmUrl)}`;
      if (this._compiledModules.has(key)) return new WasmSealBridge(this._compiledModules.get(key));
      const resp = await fetch(String(sealWasmUrl));
      if (!resp.ok) throw new AlienDBError('unsupported-profile', `failed to fetch profile_seal.wasm (${resp.status})`);
      const mod = new WebAssembly.Module(await resp.arrayBuffer());
      const bridge = new WasmSealBridge(mod);
      this._compiledModules.set(key, mod);
      return bridge;
    }
    if (this._compiledModules.has('seal')) return new WasmSealBridge(this._compiledModules.get('seal'));
    throw new AlienDBError('unsupported-profile', 'seal profile wasm module not provided');
  }

  /* Production CSPRNG isolation: cryptographic salts ALWAYS come from crypto.getRandomValues. */
  _randomNonZeroSalt24() {
    if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
      throw new AlienDBError('unsupported-platform', 'crypto.getRandomValues is required for sealed databases');
    }
    for (let i = 0; i < 8; i++) {
      const s = new Uint8Array(24);
      globalThis.crypto.getRandomValues(s);
      if (s.some((b) => b !== 0)) return s;
    }
    throw new AlienDBError('internal-error', 'failed to generate non-zero 24-byte salt');
  }

  _teardownSeal(db) {
    if (!db) return;
    if (db.activeLogSalt instanceof Uint8Array) db.activeLogSalt.fill(0);
    if (Array.isArray(db.sealLogs)) {
      for (const e of db.sealLogs) if (e?.salt instanceof Uint8Array) e.salt.fill(0);
      db.sealLogs = [];
    }
    if (db.sealBridge) {
      if (db.sealKr >= 1n) db.sealBridge.closeKeyring(db.sealKr);
      db.sealKr = 0n;
      db.sealBridge.dispose();
      db.sealBridge = null;
    }
    db.sealed = false;
  }

  _sealFrameBytes(db, frameBytes, expectedLsn = null) {
    if (frameBytes.byteLength < 24) throw new AlienDBError('protocol-error', 'unsealed ADML frame too short');
    const plen = readU32LE(frameBytes, 0), opcode = readU32LE(frameBytes, 4), flsn = readU64LE(frameBytes, 8);
    if (plen + 24 !== frameBytes.byteLength) throw new AlienDBError('protocol-error', 'unsealed ADML frame length mismatch');
    if (expectedLsn !== null && flsn !== BigInt(expectedLsn)) {
      throw new AlienDBError('protocol-error', `unsealed ADML frame LSN ${flsn} != staged LSN ${expectedLsn}`);
    }
    return db.sealBridge.sealLogFrame(
      db.sealKr, db.activeLogSeq, db.activeLogSalt, db.activeLogOffset, flsn, opcode, frameBytes.subarray(20, 20 + plen),
    );
  }

  _recordSealLog(sealLogs, seq, salt, firstLsn, replayEndLsn) {
    const idx = sealLogs.findIndex((e) => e.seq === seq);
    const ent = { seq, salt: salt.slice(), firstLsn, replayEndLsn };
    if (idx >= 0) sealLogs[idx] = ent;
    else { sealLogs.push(ent); if (sealLogs.length > 16) sealLogs.shift(); }
  }

  _probeDurabilityClass(durMode) {
    if (durMode === DUR_MODE_NONE) return DUR_CLASS_NONE;
    this._classProbeCount++;
    return this.adapter.durabilityClass;
  }

  // -------------------------------------------------------------------------
  // Lifecycle: create / open / destroy
  // -------------------------------------------------------------------------

  async create(options) {
    this.checkCapabilities();
    await this._ensureWebCodec(options.codecWasmBytes, options.codecWasmUrl, options.wasmUrl);
    const {
      name, tables, schemaVersion = 1n, durabilityMode = 'normal',
      heapBudget = BigInt(DEFAULT_DB_HEAP_BUDGET), gcHeadroom = BigInt(DEFAULT_GC_HEADROOM),
      replicaId = randomU60(this._randomBytes), structs = undefined,
      profile = 'core', wasmBytes = undefined, wasmUrl = undefined,
    } = options;
    assertU60(heapBudget, 'heapBudget');
    assertU60(gcHeadroom, 'gcHeadroom');
    assertI61(schemaVersion, 'schemaVersion');
    assertU60(replicaId, 'replicaId');
    const expectedProfileLevel = profileLevelFromName(profile);
    const mode = durModeFromName(durabilityMode);
    const cls = this._probeDurabilityClass(mode);

    const rsv = this.admission.reserve(this._runtimeOverhead + BOOTSTRAP_ALLOWANCE + Number(heapBudget));
    let bridge = null;
    try {
      await this.adapter.sampleFreeSpace(true);
      const mod = await this._resolveWasmModule(profile, wasmBytes, wasmUrl);
      bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
      const reqBody = [
        tables.map(encodeTableSchema), schemaVersion, BigInt(mode), BigInt(cls),
        heapBudget, gcHeadroom, replicaId, this._randomBytes(8), this._nextIncarnation++,
      ];
      if (structs && structs.length > 0) {
        reqBody.push(structs.map((s) => [assertI61(s.id, 'struct.id'), assertI61(s.defVersion, 'struct.defVersion'), assertI61(s.kind, 'struct.kind'), s.available !== false]));
      }
      let [genesisBytes, log1HeaderBytes, manifest0Bytes] = bridge.exec(OP.CREATE, reqBody, { throwOnError: true }).body;

      if (options.seal) {
        let sealBridge = null, kr = 0n, genSalt = null, log1Salt = null, manSalt = null;
        try {
          sealBridge = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl);
          kr = sealBridge.openKeyring(options.seal);
          genSalt = this._randomNonZeroSalt24();
          log1Salt = this._randomNonZeroSalt24();
          manSalt = this._randomNonZeroSalt24();
          const firstLsn = log1HeaderBytes.byteLength >= 36 ? readU64LE(log1HeaderBytes, 24) : 1n;
          genesisBytes = sealBridge.sealSegment(kr, sealSegKindFromAdms(genesisBytes, 1), 'genesis.adms', genSalt, genesisBytes, 65536);
          log1HeaderBytes = sealBridge.sealLogHeader(kr, 1n, firstLsn, log1Salt);
          manifest0Bytes = sealBridge.sealManifest(kr, manifest0Bytes, manSalt, [{ seq: 1n, salt: log1Salt }]);
        } finally {
          if (genSalt) genSalt.fill(0);
          if (log1Salt) log1Salt.fill(0);
          if (manSalt) manSalt.fill(0);
          if (sealBridge) { if (kr >= 1n) sealBridge.closeKeyring(kr); sealBridge.dispose(); }
        }
      }
      const { edId } = await this.adapter.createEdition(name, { genesisBytes, log1HeaderBytes, manifest0Bytes }, { mode, cls, heapBudget });
      return { created: true, editionId: edId, manifestGeneration: 1n, persisted: this._persisted };
    } finally {
      if (bridge) bridge.dispose();
      rsv.release();
    }
  }

  async destroy(name) {
    this.checkCapabilities();
    const rsv = this.admission.reserve(DESTROY_ALLOWANCE);
    try { await this.adapter.destroyDatabase(name); } finally { rsv.release(); }
  }

  async _fallbackOpenReadOnly(mod, expectedProfileLevel, openCtx, roOpts) {
    const bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
    const inc = this._nextIncarnation++;
    const selRes = bridge.exec(OP.OPEN_SELECT, [roOpts.selSlot0, roOpts.selSlot1], { throwOnError: true });
    const [, , mBg, cBg, hb] = selRes.body[0];
    if (Number(mBg) !== openCtx.rec.mode || Number(cBg) !== openCtx.rec.cls || hb !== openCtx.rec.heapBudget) {
      bridge.dispose();
      throw new AlienDBError('database-corrupt', 'manifest slot creation parameters disagree with .created/.stable records');
    }
    try {
      const roOut = await this._continueOpenFromSelected(bridge, openCtx, selRes.body, { ...roOpts, requireWritable: false, adapterWritable: false, incarnation: inc });
      return { bridge, incarnation: inc, roOut };
    } catch (err) {
      bridge.dispose();
      throw err;
    }
  }

  async _publishWritableOpen(bridge, openCtx, openOut, sealState, durMode, durClass, heapBudget, requireWritable, switchToRoFallback) {
    const [, , targetSlotBg, manifestBytes, newLogName, newLogHeader, newlyObsolete] = openOut.endBody;
    let fallbackRo = false;
    try { await this.adapter.runCreationBarrierAndStabilize(openCtx); } catch (err) {
      if (openCtx.isUnstable || requireWritable) throw err;
      fallbackRo = true;
    }
    if (fallbackRo) {
      await switchToRoFallback();
      return { fallbackRo: true, session: null, activeLogName: null, finalManifestGen: null };
    }
    const session = openCtx.createSession(durMode, durClass, heapBudget);
    const doFlush = durMode !== DUR_MODE_NONE, newGen = openOut.selGen + 1n;
    let pendingSeq = 0n, pendingFirstLsn = 0n, pendingLogSalt = null;
    try {
      let logHdrToWrite = newLogHeader, manToWrite = manifestBytes;
      if (sealState) {
        const newSeq = parseLogSeq(newLogName) ?? 0n;
        const newFirstLsn = newLogHeader.byteLength >= 36 ? readU64LE(newLogHeader, 24) : 1n;
        const newLogSalt = this._randomNonZeroSalt24();
        let newManSalt = null;
        try {
          newManSalt = this._randomNonZeroSalt24();
          logHdrToWrite = sealState.bridge.sealLogHeader(sealState.kr, newSeq, newFirstLsn, newLogSalt);
          const nextLogs = sealState.logs.map((e) => ({ ...e, salt: e.salt.slice() }));
          this._recordSealLog(nextLogs, newSeq, newLogSalt, newFirstLsn, 0n);
          try { manToWrite = sealState.bridge.sealManifest(sealState.kr, manifestBytes, newManSalt, nextLogs); }
          finally { for (const e of nextLogs) e.salt.fill(0); }
          pendingSeq = newSeq; pendingFirstLsn = newFirstLsn; pendingLogSalt = newLogSalt.slice();
        } finally { newLogSalt.fill(0); if (newManSalt) newManSalt.fill(0); }
      }
      await session.writeFile(newLogName, logHdrToWrite, { pin: true, truncate: true });
      if (doFlush) await session.flushFile(newLogName);
      await session.writeManifestSlot(Number(targetSlotBg), manToWrite, doFlush);
      if (sealState && pendingLogSalt) {
        this._recordSealLog(sealState.logs, pendingSeq, pendingLogSalt, pendingFirstLsn, 0n);
        sealState.activeLogSeq = pendingSeq; sealState.activeLogSalt = pendingLogSalt.slice(); sealState.activeLogOffset = 100n;
        pendingLogSalt.fill(0); pendingLogSalt = null;
      }
    } catch (err) {
      if (pendingLogSalt) { pendingLogSalt.fill(0); pendingLogSalt = null; }
      session.closeHandles();
      if (requireWritable) throw err;
      await switchToRoFallback();
      return { fallbackRo: true, session: null, activeLogName: null, finalManifestGen: null };
    }
    bridge.exec(OP.MANIFEST_PUBLISHED, [newGen], { throwOnError: true });
    await session.pinFile('manifest.0', false);
    await session.pinFile('manifest.1', false);
    await session.setActiveLog(newLogName, false);
    if (Array.isArray(newlyObsolete)) await this._deleteObsoleteFiles(session, newLogName, newlyObsolete);
    return { fallbackRo: false, session, activeLogName: newLogName, finalManifestGen: newGen };
  }

  async open(options) {
    this.checkCapabilities();
    await this._ensureWebCodec(options.codecWasmBytes, options.codecWasmUrl, options.wasmUrl);
    const {
      name, expectedSchemaVersion = 1n, requireWritable = false,
      gcHeadroom = BigInt(DEFAULT_GC_HEADROOM), profile = 'core',
      wasmBytes = undefined, wasmUrl = undefined, openVerify = undefined, segFormat = undefined,
    } = options;
    assertI61(expectedSchemaVersion, 'expectedSchemaVersion');
    assertU60(gcHeadroom, 'gcHeadroom');
    const openVerifyCode = parseOpenVerifyOpt(openVerify);
    const segFormatCode = parseSegFormatOpt(segFormat);
    if (options.seal && (segFormatCode === 2 || openVerifyCode === 2)) {
      throw new AlienDBError('bad-arg', 'ADMS v2 / lazy-block open is disallowed on sealed databases');
    }
    const expectedProfileLevel = profileLevelFromName(profile);
    const rsv = this.admission.reserve(this._runtimeOverhead + BOOTSTRAP_ALLOWANCE);
    let openCtx = null, bridge = null, session = null, committed = false, sealBridge = null, sealKr = 0n, sealState = null;

    try {
      openCtx = await this.adapter.openPrepare(name);
      const durMode = openCtx.rec.mode, durClass = openCtx.rec.cls;
      const adapterClass = this._probeDurabilityClass(durMode);
      const adapterWritable = !openCtx.quarantined && (durMode === DUR_MODE_NONE || adapterClass >= durClass);
      if (openCtx.isUnstable && !adapterWritable) {
        throw new AlienDBError('durability-unavailable', 'unstable edition cannot be opened read-only or under quarantine');
      }

      const anySlotSealed = isSealedManifestSlotBytes(openCtx.slot0Bytes) || isSealedManifestSlotBytes(openCtx.slot1Bytes);
      let selSlot0 = openCtx.slot0Bytes, selSlot1 = openCtx.slot1Bytes;
      if (!options.seal) {
        if (anySlotSealed) throw new AlienDBError('unsupported-profile', 'cannot open sealed ADME v1 database without seal key');
      } else {
        sealBridge = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl);
        sealKr = sealBridge.openKeyring(options.seal);
        const picked = sealBridge.selectAndOpenManifest(sealKr, options.seal.minGeneration ?? 0n, openCtx.slot0Bytes, openCtx.slot1Bytes);
        sealState = {
          bridge: sealBridge, kr: sealKr, cutLsn: picked.cutLsn, durableFrontier: picked.durableFrontier,
          logs: picked.logs, activeLogSeq: 0n, activeLogSalt: new Uint8Array(24), activeLogOffset: 100n,
        };
        selSlot0 = picked.selectedSlot === 0 ? picked.unsealedSlot : new Uint8Array(0);
        selSlot1 = picked.selectedSlot === 1 ? picked.unsealedSlot : new Uint8Array(0);
      }

      const mod = await this._resolveWasmModule(profile, wasmBytes, wasmUrl);
      bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
      const selRes = bridge.exec(OP.OPEN_SELECT, [selSlot0, selSlot1], { throwOnError: true });
      const [, , selModeBg, selClsBg, heapBudget] = selRes.body[0];
      if (Number(selModeBg) !== durMode || Number(selClsBg) !== durClass || heapBudget !== openCtx.rec.heapBudget) {
        throw new AlienDBError('database-corrupt', 'manifest slot disagrees with .created/.stable');
      }

      rsv.addBytes(Number(heapBudget));
      const freeBytes = await this.adapter.sampleFreeSpace(true);
      let incarnation = this._nextIncarnation++;
      const commonOpts = {
        expectedSchemaVersion, adapterClass: durMode === DUR_MODE_NONE ? DUR_CLASS_NONE : adapterClass,
        freeBytes, gcHeadroom, selSlot0, selSlot1, sealState, searchDefs: options?.searchDefs ?? null, openVerifyCode, segFormatCode,
      };
      const openOut = await this._continueOpenFromSelected(bridge, openCtx, selRes.body, {
        ...commonOpts, requireWritable: Boolean(requireWritable || openCtx.isUnstable), adapterWritable, incarnation,
      });

      const [writable, degraded, , , , , , needFence] = openOut.endBody;
      let finalReadOnly = !writable, finalDegraded = Boolean(degraded);
      let activeLogName = `log-${openOut.activeLogSeq}.adml`, finalLsn = openOut.finalLsn, finalManifestGen = openOut.selGen;

      const switchToRoFallback = async () => {
        if (session) session.closeHandles();
        bridge.dispose();
        const fb = await this._fallbackOpenReadOnly(mod, expectedProfileLevel, openCtx, commonOpts);
        bridge = fb.bridge; incarnation = fb.incarnation;
        finalReadOnly = true; finalDegraded = true;
        finalLsn = fb.roOut.finalLsn; finalManifestGen = fb.roOut.selGen;
        activeLogName = `log-${fb.roOut.activeLogSeq}.adml`;
        session = openCtx.createSession(durMode, durClass, heapBudget);
      };

      if (!writable) {
        if (openCtx.isUnstable) throw new AlienDBError('capacity-exceeded', 'engine refused writable open for unstable edition');
        session = openCtx.createSession(durMode, durClass, heapBudget);
      } else {
        const pub = await this._publishWritableOpen(bridge, openCtx, openOut, sealState, durMode, durClass, heapBudget, requireWritable, switchToRoFallback);
        if (!pub.fallbackRo) { session = pub.session; activeLogName = pub.activeLogName; finalManifestGen = pub.finalManifestGen; }
      }

      const dbId = `db-${this._nextDbHandle++}`;
      const dbRec = {
        dbId, incarnation, name, profile, durMode, durClass, heapBudget,
        readOnly: finalReadOnly, durabilityDegraded: finalDegraded, manifestGeneration: finalManifestGen,
        persisted: this._persisted, bridge, session, reservation: rsv, activeLogName,
        nextCkptId: (openOut.maxCkptId ?? 0n) + 1n, hasMoreObsolete: Boolean(openOut.hasMoreObsolete),
        logLedger: new Map([[activeLogName, { appendedLsn: finalLsn, flushedLsn: finalLsn }]]),
        inFlightStorageOps: new Set(), pendingQueue: [], pendingHead: 0, running: false, subscriptions: new Map(),
        trapped: false, draining: false, drainPromise: null, closing: false, closePromise: null, closed: false,
        sealed: Boolean(sealState), sealBridge: sealState?.bridge ?? null, sealKr: sealState?.kr ?? 0n,
        sealLogs: sealState?.logs ?? [], activeLogSeq: sealState ? sealState.activeLogSeq : (parseLogSeq(activeLogName) ?? 0n),
        activeLogSalt: sealState?.activeLogSalt ?? new Uint8Array(0), activeLogOffset: sealState?.activeLogOffset ?? 0n,
      };
      session.onLogFlushed = (flushedLogName) => {
        const led = dbRec.logLedger.get(flushedLogName);
        if (led && led.appendedLsn > led.flushedLsn) led.flushedLsn = led.appendedLsn;
      };
      this._openDbs.set(dbId, dbRec);
      if (!finalReadOnly && Boolean(needFence)) {
        try { await this.maintainCheckpoint(dbId); finalManifestGen = dbRec.manifestGeneration; } catch (fenceErr) {
          this._openDbs.delete(dbId); throw fenceErr;
        }
      }
      committed = true;
      return { dbId, name, profile, readOnly: finalReadOnly, durabilityDegraded: finalDegraded, manifestGeneration: finalManifestGen, persisted: this._persisted };
    } finally {
      if (!committed) {
        if (sealState) { sealState.activeLogSalt.fill(0); for (const e of sealState.logs) e.salt.fill(0); }
        if (sealBridge) { if (sealKr >= 1n) sealBridge.closeKeyring(sealKr); sealBridge.dispose(); }
        if (session) await session.close(); else if (openCtx) await openCtx.release();
        if (bridge) bridge.dispose();
        rsv.release();
      }
    }
  }

  async _continueOpenFromSelected(bridge, openCtx, selBody, opts) {
    const {
      expectedSchemaVersion, requireWritable, adapterWritable, adapterClass, freeBytes, gcHeadroom,
      incarnation, sealState = null, searchDefs = null, openVerifyCode = 0, segFormatCode = 0,
    } = opts;
    const [hdr, _sfp, activeLogSeq, _structs, segs, logs] = selBody;
    const [, selGen, durModeBg, durClassBg, heapBudget] = hdr;
    const openBeginArgs = [
      expectedSchemaVersion, Boolean(requireWritable), Boolean(adapterWritable), BigInt(adapterClass),
      freeBytes, gcHeadroom, incarnation,
    ];
    if (openVerifyCode !== 0 || segFormatCode !== 0) openBeginArgs.push(BigInt(openVerifyCode), BigInt(segFormatCode));
    const begRes = bridge.exec(OP.OPEN_BEGIN, openBeginArgs, { throwOnError: true });

    const engineFiles = [];
    for await (const [fname] of openCtx.ed.edDir.entries()) if (isEngineFileName(fname)) engineFiles.push(fname);
    let inspRes = bridge.exec(OP.INSPECT, [engineFiles, [], 64n], { throwOnError: true });
    let [maxLogSeq, maxCkptId, _obs, _reqFiles, suspects, hasMoreObsolete] = inspRes.body;

    while (Array.isArray(suspects) && suspects.length > 0) {
      const samples = [];
      for (const sname of suspects) {
        const seq = parseLogSeq(sname);
        if (seq === null) throw new AlienDBError('database-corrupt', `invalid suspect log filename ${sname}`);
        const rv = await this.adapter._readFileVal(openCtx.ed.edDir, sname);
        if (rv.kind !== 'ok') throw new AlienDBError('persist-failed', `cannot read suspect log ${sname}`);
        let rawSuspect = rv.bytes;
        if (sealState && rawSuspect.byteLength >= 100 && sealState.bridge.isSealedMagic(rawSuspect)) {
          try { rawSuspect = sealState.bridge.checkHigherUnlistedLog(sealState.kr, seq, rawSuspect); } catch { /* pass raw to engine */ }
        }
        samples.push([seq, rawSuspect]);
      }
      inspRes = bridge.exec(OP.INSPECT, [null, samples, 64n], { throwOnError: true });
      [maxLogSeq, maxCkptId, _obs, _reqFiles, suspects, hasMoreObsolete] = inspRes.body;
    }

    if (Array.isArray(searchDefs) && searchDefs.length > 0) {
      const mapField = (f) => Array.isArray(f) ? [BigInt(f[0]), Number(f[1])] : [BigInt(f.colIdx), Number(f.weight)];
      const defList = searchDefs.map((sd) => Array.isArray(sd)
        ? [BigInt(sd[0]), BigInt(sd[1]), (sd[2] || []).map(mapField), Boolean(sd[3]), BigInt(sd[4]), Boolean(sd[5])]
        : [BigInt(sd.tableId ?? sd.tid), BigInt(sd.defVersion ?? sd.def_version ?? 1), (sd.fields || []).map(mapField),
           Boolean(sd.hasRank ?? sd.rankHasCol ?? false), BigInt(sd.rankCol ?? sd.rankColIdx ?? 0), Boolean(sd.rankDesc ?? false)]);
      bridge.exec(OP.OPEN_DEFS, defList, { throwOnError: true });
    }

    for (const seg of segs) {
      const segName = seg[1], expLen = Number(seg[2] ?? 0n);
      if (!sealState && expLen > WEB_CHUNK_BYTES) {
        const reader = await this.adapter._openChunkReader(openCtx.ed.edDir, segName);
        if (reader.kind !== 'ok') {
          throw new AlienDBError(reader.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `chunked open failed for ${segName}`);
        }
        try {
          if (reader.totalSize !== expLen) throw new AlienDBError('database-corrupt', `segment ${segName} size ${reader.totalSize} != manifest length ${expLen}`);
          for (let off = 0; off < expLen;) {
            const ch = reader.readAt(off, WEB_CHUNK_BYTES);
            if (!ch || ch.length === 0) throw new AlienDBError('persist-failed', `chunked read failed for ${segName}`);
            bridge.exec(OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(expLen), ch, false], { throwOnError: true });
            off += ch.length;
          }
        } finally { reader.close(); }
        continue;
      }
      const readOpts = sealState ? { maxBytes: WEB_MAX_SEALED_SEG_BYTES } : (expLen > 0 ? { exactBytes: expLen } : { maxBytes: WEB_CHUNK_BYTES });
      const rv = await this.adapter._readFileVal(openCtx.ed.edDir, segName, readOpts);
      if (rv.kind !== 'ok') throw new AlienDBError(rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `failed loading segment ${segName}`);
      if (!sealState && expLen > 0 && rv.actualSize !== expLen) {
        throw new AlienDBError('database-corrupt', `segment ${segName} size ${rv.actualSize} != manifest length ${expLen}`);
      }
      if (sealState && rv.actualSize > WEB_MAX_SEALED_SEG_BYTES) {
        throw new AlienDBError('database-corrupt', `sealed segment ${segName} exceeds max size (${rv.actualSize})`);
      }
      let segBytes = rv.bytes;
      if (sealState) {
        segBytes = sealState.bridge.openSegment(sealState.kr, sealSegKindFromName(segName), segName, segBytes);
        if (segBytes.byteLength < ADMS_MIN_BYTES || segBytes.byteLength > ADMS_MAX_FILE_BYTES ||
            readU32LE(segBytes, 0) !== 0x534d4441 || readU32LE(segBytes, 4) !== 1) {
          throw new AlienDBError('database-corrupt', `sealed segment ${segName} carries unsupported inner ADMS version`);
        }
        if (segBytes.length > WEB_CHUNK_BYTES) {
          for (let off = 0, tot = segBytes.length; off < tot; off += WEB_CHUNK_BYTES) {
            bridge.exec(OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(tot), segBytes.subarray(off, Math.min(off + WEB_CHUNK_BYTES, tot)), false], { throwOnError: true });
          }
          continue;
        }
      }
      bridge.exec(OP.LOAD, [0n, segName, segBytes, false], { throwOnError: true });
    }

    for (const lg of logs) {
      const logName = lg[1];
      const rv = await this.adapter._readFileVal(openCtx.ed.edDir, logName);
      if (rv.kind !== 'ok') throw new AlienDBError(rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `failed loading log ${logName}`);
      let logBytes = rv.bytes;
      if (sealState) {
        const lseq = parseLogSeq(logName) ?? 0n;
        const sidx = sealState.logs.findIndex((e) => e.seq === lseq);
        if (sidx < 0) throw new AlienDBError('database-corrupt', `missing sealed log metadata for ${logName}`);
        const entry = sealState.logs[sidx];
        let reqLsn = sealState.durableFrontier, endLsn = -1n, endRec = false;
        if (sidx + 1 < sealState.logs.length) {
          const nextFirst = sealState.logs[sidx + 1].firstLsn;
          const wantEnd = nextFirst > 0n ? nextFirst - 1n : 0n;
          reqLsn = wantEnd; endLsn = wantEnd; endRec = entry.replayEndLsn === wantEnd && entry.replayEndLsn > 0n;
        } else if (entry.replayEndLsn > 0n) { endLsn = entry.replayEndLsn; endRec = true; }
        logBytes = sealState.bridge.unsealLog(sealState.kr, lseq, entry.salt, entry.firstLsn, sealState.cutLsn, reqLsn, endLsn, endRec, 1000000, logBytes);
      }
      bridge.exec(OP.LOAD, [1n, logName, logBytes, false], { throwOnError: true });
    }

    const [finalLsn] = bridge.exec(OP.LOAD, [0n, '', new Uint8Array(0), true], { throwOnError: true }).body;
    const endRes = bridge.exec(OP.OPEN_END, [maxLogSeq + 1n, this._randomBytes(8)], { throwOnError: true });
    return {
      durMode: Number(durModeBg), durClass: Number(durClassBg), heapBudget, selGen, activeLogSeq,
      maxCkptId, finalLsn, beginBody: begRes.body, endBody: endRes.body, hasMoreObsolete: Boolean(hasMoreObsolete),
    };
  }

  _isTrapError(db, err) {
    return (err instanceof AlienDBError && Boolean(err.details?.trapped)) || Boolean(db?.bridge?.trapped) || Boolean(db?.sealBridge?.trapped);
  }

  async _deleteObsoleteFiles(session, activeLogName, files) {
    let deletedBytes = 0n;
    if (!Array.isArray(files)) return deletedBytes;
    for (const obs of files) {
      if (isProtectedDbFile(obs, activeLogName)) continue;
      let fsz = 0n;
      try { const rv = await this.adapter._readFileVal(session.edDir, obs); if (rv.kind === 'ok') fsz = BigInt(rv.bytes.length); } catch { /* ignore */ }
      try { await session.deleteFile(obs); deletedBytes += fsz; } catch { /* best-effort */ }
    }
    return deletedBytes;
  }

  _emitDurabilityLost(db, logName, fromLsn, toLsn) {
    const ledger = db.logLedger.get(logName);
    const prevReported = ledger?.lostReportedLsn ?? 0n;
    const effFrom = prevReported >= fromLsn ? prevReported + 1n : fromLsn;
    if (effFrom > toLsn) return;
    if (ledger) ledger.lostReportedLsn = toLsn;
    const ev = { type: 'durability-lost', logName, fromLsn: effFrom, toLsn };
    for (const sub of db.subscriptions.values()) { try { sub.emit(ev); } catch { /* ignore */ } }
  }

  // -------------------------------------------------------------------------
  // Per-DB Serial Queue, Incarnation Fencing & Section 9 Trap Drain
  // -------------------------------------------------------------------------

  _getDb(dbId) {
    const db = this._openDbs.get(dbId);
    if (!db) throw new AlienDBError('handle-poisoned', `database handle ${dbId} is closed or invalid`);
    return db;
  }

  trackStorageOp(dbId, promise) {
    const db = this._openDbs.get(dbId);
    if (!db) return promise;
    db.inFlightStorageOps.add(promise);
    const rm = () => db.inFlightStorageOps.delete(promise);
    promise.then(rm, rm);
    return promise;
  }

  deliverStorageReport(dbId, capturedIncarnation, op, body) {
    const db = this._openDbs.get(dbId);
    if (!db || db.incarnation !== capturedIncarnation || db.trapped || db.closed || !db.bridge) {
      this._droppedLateReports++;
      return null;
    }
    return this._execEngine(db, op, body);
  }

  _enqueue(dbId, taskFn, { allowClosing = false, cancelToken = null } = {}) {
    const db = this._getDb(dbId);
    if (db.trapped || db.draining || db.closed || (!allowClosing && db.closing)) {
      return Promise.reject(new AlienDBError('handle-poisoned', 'database handle is closing, poisoned, or closed'));
    }
    return new Promise((resolve, reject) => {
      db.pendingQueue.push({ taskFn, resolve, reject, cancelToken, cancelled: false });
      if (!db.running) this._pumpQueue(db);
    });
  }

  cancelCheckpoint(dbId, cancelToken) {
    if (cancelToken === null || cancelToken === undefined) return false;
    const db = this._openDbs.get(dbId);
    if (!db) return false;
    if (db.activeCancelToken === cancelToken) { db.activeCancelObserved = true; return true; }
    for (let i = db.pendingHead; i < db.pendingQueue.length; i++) {
      if (db.pendingQueue[i].cancelToken === cancelToken) { db.pendingQueue[i].cancelled = true; return true; }
    }
    return false;
  }

  _dequeuePending(db) {
    const item = db.pendingQueue[db.pendingHead++];
    db.pendingQueue[db.pendingHead - 1] = undefined;
    if (db.pendingHead === db.pendingQueue.length) { db.pendingQueue.length = 0; db.pendingHead = 0; }
    else if (db.pendingHead >= 64 && db.pendingHead * 2 >= db.pendingQueue.length) {
      db.pendingQueue = db.pendingQueue.slice(db.pendingHead); db.pendingHead = 0;
    }
    return item;
  }

  async _pumpQueue(db) {
    db.running = true;
    while (db.pendingHead < db.pendingQueue.length && !db.trapped && !db.closed) {
      const item = this._dequeuePending(db);
      if (item.cancelled) { item.reject(new AlienDBError('aborted', 'queued checkpoint cancelled before starting')); continue; }
      db.activeCancelToken = item.cancelToken ?? null;
      db.activeCancelObserved = false;
      try {
        item.resolve(await item.taskFn(db));
      } catch (err) {
        item.reject(err);
        if (err instanceof AlienDBError && err.details?.trapped) { this._startTrapDrain(db); break; }
      } finally { db.activeCancelToken = null; db.activeCancelObserved = false; }
    }
    db.running = false;
  }

  _execEngine(db, op, body) {
    if (db.trapped || db.closed || !db.bridge) throw new AlienDBError('handle-poisoned', 'database handle is poisoned or closed');
    const res = db.bridge.exec(op, body, { throwOnError: false });
    if (res.status !== 0) {
      const code = errorCodeFromStatus(res.status);
      if (code === 'storage-full' || code === 'maintenance-required') this.adapter.invalidateSpaceSample();
      throw new AlienDBError(code, typeof res.body === 'string' ? res.body : `engine error status ${res.status}`, res.status);
    }
    return res.body;
  }

  _startTrapDrain(db) {
    if (db.drainPromise) return db.drainPromise;
    db.trapped = true; db.draining = true;
    while (db.pendingHead < db.pendingQueue.length) {
      this._dequeuePending(db).reject(new AlienDBError('unknown-outcome', 'database engine trapped; operation outcome unknown'));
    }
    db.drainPromise = (async () => {
      try {
        if (db.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(db.inFlightStorageOps));
        if (db.durMode !== DUR_MODE_NONE) {
          for (const [logName, ledger] of db.logLedger.entries()) {
            if (ledger.appendedLsn > ledger.flushedLsn) {
              try {
                await db.session.flushFile(logName, { allowDuringDrain: true });
                ledger.flushedLsn = ledger.appendedLsn;
              } catch { this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn); }
            }
          }
        }
        for (const sub of db.subscriptions.values()) { try { sub.end('trapped'); } catch { /* ignore */ } }
        db.subscriptions.clear();
      } finally {
        db.closed = true;
        this._teardownSeal(db);
        if (db.session) db.session.closeHandles();
        if (db.bridge) { db.bridge.dispose(); db.bridge = null; }
        if (db.session) await db.session.close();
        this._openDbs.delete(db.dbId);
        db.reservation.release();
      }
    })();
    return db.drainPromise;
  }

  async awaitDrain(dbId) {
    const db = this._openDbs.get(dbId);
    if (db?.drainPromise) await db.drainPromise;
  }

  getDbInternalForTest(dbId) { return this._openDbs.get(dbId) ?? null; }

  // -------------------------------------------------------------------------
  // Data, Query, Search, Vector, Live Subscription & Maintenance Operations
  // -------------------------------------------------------------------------

  async newId(dbId) {
    return await this._enqueue(dbId, async (db) => this._execEngine(db, OP.NEW_ID, [this._randomBytes(8)])[0]);
  }

  async _pumpStagedFrame(db, dbId, capIncarnation, stageLsn, frameBytes, flushBeforePublish, explicitFlush = false) {
    const logName = db.activeLogName;
    try {
      const bytesToAppend = db.sealed ? this._sealFrameBytes(db, frameBytes, stageLsn) : frameBytes;
      await this.trackStorageOp(dbId, db.session.appendLog(logName, bytesToAppend));
      if (db.sealed) db.activeLogOffset += BigInt(bytesToAppend.byteLength);
      const ledger = db.logLedger.get(logName) ?? { appendedLsn: 0n, flushedLsn: 0n };
      if (stageLsn > ledger.appendedLsn) ledger.appendedLsn = stageLsn;
      db.logLedger.set(logName, ledger);
    } catch (err) {
      this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
      const ledger = db.logLedger.get(logName);
      if (db.durMode !== DUR_MODE_NONE && ledger && ledger.flushedLsn < ledger.appendedLsn) {
        this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn);
      }
      throw err;
    }
    let pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.PERSISTED, [stageLsn]);
    if (!pubBody) throw new AlienDBError('unknown-outcome', 'handle retired before publication');
    if (db.durMode !== DUR_MODE_NONE && (db.durMode === DUR_MODE_FULL || Boolean(flushBeforePublish) || explicitFlush === true)) {
      const ledger = db.logLedger.get(logName), prevFlushed = ledger ? ledger.flushedLsn : 0n;
      try { await this.trackStorageOp(dbId, db.session.flushFile(logName)); } catch (err) {
        this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
        if (ledger && prevFlushed < ledger.appendedLsn) this._emitDurabilityLost(db, logName, prevFlushed + 1n, ledger.appendedLsn);
        throw err;
      }
      pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [stageLsn]);
      if (!pubBody) throw new AlienDBError('unknown-outcome', 'handle retired before flush publication');
      if (ledger && stageLsn > ledger.flushedLsn) ledger.flushedLsn = stageLsn;
    }
    await this._notifyDirtySubscriptions(db, pubBody[2]);
    return pubBody;
  }

  async write(dbId, ops, options = {}) {
    const encodedOps = ops.map(encodeWriteOp);
    const ptMs = options.physicalTimeMs !== undefined ? assertU60(options.physicalTimeMs, 'physicalTimeMs') : 0n;
    const explicitFlush = Boolean(options && options.flush);
    return await this._enqueue(dbId, async (db) => {
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const [lsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.WRITE, ptMs > 0n ? [encodedOps, freeBytes, ptMs] : [encodedOps, freeBytes]);
      const [publishedLsn, durableFrontier, dirtyIds] = await this._pumpStagedFrame(db, dbId, db.incarnation, lsn, frameBytes, flushBeforePublish, explicitFlush);
      return { lsn, publishedLsn, durableFrontier, dirtySubscriptionIds: dirtyIds };
    });
  }

  async _flushActiveLog(db, dbId, capIncarnation) {
    if (db.durMode === DUR_MODE_NONE) return 0n;
    const logName = db.activeLogName, ledger = db.logLedger.get(logName);
    if (!ledger || ledger.appendedLsn <= ledger.flushedLsn) return ledger ? ledger.flushedLsn : 0n;
    const prevFlushed = ledger.flushedLsn, targetLsn = ledger.appendedLsn;
    try { await this.trackStorageOp(dbId, db.session.flushFile(logName)); } catch (err) {
      this.deliverStorageReport(dbId, capIncarnation, OP.PERSIST_FAILED, null);
      if (prevFlushed < targetLsn) this._emitDurabilityLost(db, logName, prevFlushed + 1n, targetLsn);
      throw err;
    }
    const pubBody = this.deliverStorageReport(dbId, capIncarnation, OP.FLUSHED, [targetLsn]);
    if (pubBody) {
      if (targetLsn > ledger.flushedLsn) ledger.flushedLsn = targetLsn;
      await this._notifyDirtySubscriptions(db, pubBody[2]);
    }
    return ledger.flushedLsn;
  }

  async flush(dbId) {
    return await this._enqueue(dbId, async (db) => ({ flushedLsn: await this._flushActiveLog(db, dbId, db.incarnation) }));
  }

  async get(dbId, tableId, pk) {
    const tid = assertI61(tableId, 'tableId'), pk61 = assertI61(pk, 'pk');
    return await this._enqueue(dbId, async (db) => {
      const [found, rowMv] = this._execEngine(db, OP.GET, [tid, pk61]);
      return !found || rowMv === null ? null : { pk: rowMv[0], values: rowMv[1] };
    });
  }

  async query(dbId, spec) {
    const qmv = encodeQuerySpec(spec);
    return await this._enqueue(dbId, async (db) => decodeQueryBody(this._execEngine(db, OP.QUERY, qmv)));
  }

  async search(dbId, req) {
    const tid = assertI61(req.tableId, 'search.tableId'), k = assertI61(req.k, 'search.k');
    const allPrefix = Boolean(req.allPrefix), unrankedOnly = Boolean(req.unrankedOnly);
    return await this._enqueue(dbId, async (db) => {
      const [handleId, lsn, hitsOrPks, cacheHit, indexGen] = this._execEngine(db, OP.SEARCH, [tid, req.query, k, allPrefix, unrankedOnly]);
      return unrankedOnly
        ? { handleId, lsn, hits: [], pks: hitsOrPks, cacheHit, indexGen }
        : { handleId, lsn, hits: hitsOrPks.map((h) => ({ pk: h[0], score: h[1] })), cacheHit, indexGen };
    });
  }

  async vectorSearch(dbId, req) {
    const sid = assertI61(req.structId, 'vectorSearch.structId'), k = assertI61(req.k, 'vectorSearch.k');
    const ef = assertI61(req.efSearch ?? 64n, 'vectorSearch.efSearch');
    const allowedPks = req.allowedPks ? req.allowedPks.map((p) => assertI61(p, 'allowedPk')) : null;
    const bm25Pks = req.bm25Pks ? req.bm25Pks.map((p) => assertI61(p, 'bm25Pk')) : null;
    return await this._enqueue(dbId, async (db) => {
      const [hitsMv] = this._execEngine(db, OP.VECTOR_SEARCH, [sid, req.vector, k, ef, Boolean(req.exact), allowedPks, bm25Pks, req.rrfK ?? 60.0]);
      return hitsMv.map((h) => ({ pk: h[0], score: h[1] }));
    });
  }

  async maintain(dbId, args) {
    const snapshot = cloneMvSnapshot(args);
    if (Array.isArray(snapshot) && snapshot.length > 0 && [1n, 2n, 30n, 1, 2, 30].includes(snapshot[0])) {
      throw new AlienDBError('bad-arg', 'raw checkpoint/rotate/set-seg-format maintain actions are disallowed; use dedicated SDK methods');
    }
    return await this._enqueue(dbId, async (db) => this._execEngine(db, OP.MAINTAIN, snapshot));
  }

  async setSegFormat(dbId, fmt) {
    const numFmt = fmt === 1 || fmt === 1n ? 1 : (fmt === 2 || fmt === 2n ? 2 : 0);
    if (numFmt !== 1 && numFmt !== 2) throw new AlienDBError('bad-arg', `invalid segFormat: ${String(fmt)}`);
    return await this._enqueue(dbId, async (db) => {
      if (db.sealed && numFmt === 2) throw new AlienDBError('bad-arg', 'ADMS v2 is disallowed on sealed databases');
      const freeBytes = await this.adapter.sampleFreeSpace(true);
      this._execEngine(db, OP.MAINTAIN, [30n, BigInt(numFmt), freeBytes]);
      return { segFormat: numFmt };
    });
  }

  /** Bounded 64 KiB chunked OPFS readback validator routing CRC32C & ADRS v2 checks through Pure-.aln Wasm32. */
  async _verifyUnsealedCkptReadback(session, segName, expLen, expCrc, expKind = 2, expFmt = 1) {
    const ent = await session._acquireHandle(segName, false);
    const sh = ent.handle;
    if (sh.getSize() !== expLen || expLen < ADMS_MIN_BYTES || expLen > ADMS_V2_MAX_FILE_BYTES) {
      throw new AlienDBError('database-corrupt', `checkpoint readback size mismatch for ${segName}`);
    }
    const readExact = (off, len) => {
      const b = new Uint8Array(len);
      if (sh.read(b, { at: off }) !== len) throw new AlienDBError('database-corrupt', `checkpoint readback short read at ${off} for ${segName}`);
      return b;
    };
    const hdr = readExact(0, 80);
    if (readU32LE(hdr, 0) !== 0x534d4441 || hdr[8] !== expKind || hdr[9] || hdr[10] || hdr[11]) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad ADMS header for ${segName}`);
    }
    const ver = readU32LE(hdr, 4), payLen = Number(readU64LE(hdr, 64));
    if (ver !== expFmt || !Number.isSafeInteger(payLen) || payLen < 0 || payLen > 67108864 || (expKind === 2 && payLen < 24)) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad version/payload length for ${segName}`);
    }
    const chunkBuf = new Uint8Array(65536);
    if (ver === 1) {
      if (expLen !== 84 + payLen || expLen > ADMS_MAX_FILE_BYTES) throw new AlienDBError('database-corrupt', `checkpoint readback v1 length mismatch for ${segName}`);
      let running = crc32cUpdate(0, hdr, 0, 80);
      for (let off = 0; off < payLen;) {
        const want = Math.min(65536, payLen - off), view = chunkBuf.subarray(0, want);
        if (sh.read(view, { at: 80 + off }) !== want) throw new AlienDBError('database-corrupt', `checkpoint readback short chunk for ${segName}`);
        running = crc32cUpdate(running, view, 0, want);
        off += want;
      }
      const stored = readU32LE(readExact(80 + payLen, 4), 0);
      if (running !== stored || running !== (expCrc >>> 0)) throw new AlienDBError('database-corrupt', `checkpoint readback v1 3-way CRC mismatch for ${segName}`);
    } else if (ver === 2 && expKind === 2) {
      const nb = payLen === 0 ? 0 : ((payLen + 65535) >>> 16), ftLen = 20 + 4 * nb;
      if (expLen !== ADMS_V2_MIN_BYTES + payLen + 4 * nb || expLen > ADMS_V2_MAX_FILE_BYTES) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v2 length mismatch for ${segName}`);
      }
      const footer = readExact(80 + payLen, ftLen);
      if (readU32LE(footer, 0) !== 0x424d4441 || readU32LE(footer, 4) !== 65536 || readU32LE(footer, 8) !== nb || readU32LE(footer, 12) !== 0) {
        throw new AlienDBError('database-corrupt', `checkpoint readback bad ADMB footer for ${segName}`);
      }
      const metaCrc = crc32cUpdate(crc32cUpdate(0, hdr, 0, 80), footer, 0, ftLen - 4);
      if (metaCrc !== readU32LE(footer, ftLen - 4) || metaCrc !== (expCrc >>> 0)) {
        throw new AlienDBError('database-corrupt', `checkpoint readback v2 3-way meta CRC mismatch for ${segName}`);
      }
      for (let b = 0; b < nb; b++) {
        const boff = b * 65536, blen = Math.min(65536, payLen - boff), view = chunkBuf.subarray(0, blen);
        if (sh.read(view, { at: 80 + boff }) !== blen) throw new AlienDBError('database-corrupt', `checkpoint readback short block ${b} for ${segName}`);
        if (crc32c(view, 0, blen) !== readU32LE(footer, 16 + b * 4)) throw new AlienDBError('database-corrupt', `checkpoint readback block ${b} CRC mismatch for ${segName}`);
      }
    } else {
      throw new AlienDBError('database-corrupt', `checkpoint readback unknown ADMS version ${ver}`);
    }
    if (expKind === 2 && !verifyAdrsFullStructSh(sh, payLen, chunkBuf)) {
      throw new AlienDBError('database-corrupt', `checkpoint readback bad ADRS directory/PK/offset structure for ${segName}`);
    }
    if (sh.read(new Uint8Array(1), { at: expLen }) !== 0) {
      throw new AlienDBError('database-corrupt', `checkpoint readback trailing bytes past EOF for ${segName}`);
    }
  }

  async _abandonCheckpoint(db, dbId, capIncarnation, segName, regSegName) {
    try { this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [3n]); } catch (e) { if (this._isTrapError(db, e)) throw e; }
    const files = [segName, regSegName].filter(Boolean);
    const reclaimed = await this._deleteObsoleteFiles(db.session, db.activeLogName, files);
    try { this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [4n, reclaimed]); } catch (e) { if (this._isTrapError(db, e)) throw e; }
  }

  async _streamCkptChunks(db, name, label, maxBytes, onChunk) {
    let off = 0, expTot = -1, done = false;
    while (!done) {
      await new Promise((r) => setTimeout(r, 0));
      if (db.activeCancelObserved) throw new AlienDBError('aborted', `checkpoint cancelled during ${label} streaming`);
      const [chBytes, totLenBg, chDone] = this._execEngine(db, OP.CHECKPOINT_READ_CHUNK, [name, BigInt(off), BigInt(WEB_CHUNK_BYTES)]);
      const totLen = Number(totLenBg);
      if (!Number.isSafeInteger(totLen) || totLen <= 0 || totLen > maxBytes) {
        throw new AlienDBError('protocol-error', `invalid streamed ${label} total length ${totLen}`);
      }
      if (expTot < 0) expTot = totLen;
      else if (totLen !== expTot) throw new AlienDBError('protocol-error', `streamed ${label} total length changed`);
      done = Boolean(chDone);
      if (chBytes.length === 0 && !done) throw new AlienDBError('protocol-error', `zero-length non-final chunk for ${name}`);
      if (chBytes.length > 0) {
        if (off + chBytes.length > expTot) throw new AlienDBError('protocol-error', `streamed ${label} exceeded total length`);
        await onChunk(chBytes, off, expTot);
        off += chBytes.length;
      }
    }
    if (expTot <= 0 || off !== expTot) throw new AlienDBError('protocol-error', `truncated streamed ${label} (${off} !== ${expTot})`);
  }

  async _writeAndVerifySealedSeg(db, dbId, name, ctBytes, kind, meta, doFlush) {
    await this.trackStorageOp(dbId, db.session.writeFile(name, ctBytes, { truncate: true }));
    if (doFlush) await this.trackStorageOp(dbId, db.session.flushFile(name));
    if (typeof this._ckptPostFlushHook === 'function') await this._ckptPostFlushHook(db.session, name, true);
    const ctBack = await db.session.readFile(name);
    if (ctBack.byteLength !== ctBytes.byteLength) throw new AlienDBError('database-corrupt', `sealed checkpoint readback size mismatch for ${name}`);
    const ptBack = db.sealBridge.openSegment(db.sealKr, kind, name, ctBack);
    if (!verifySealedInnerV1(ptBack, meta.length, meta.crc32c, kind === 3 ? 3 : 2)) {
      throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 readback mismatch for ${name}`);
    }
  }

  async maintainCheckpoint(dbId, { cancelToken = null } = {}) {
    return await this._enqueue(dbId, async (db) => {
      const capIncarnation = db.incarnation, doFlush = db.durMode !== DUR_MODE_NONE;
      if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before start');
      if (doFlush) await this._flushActiveLog(db, dbId, capIncarnation);
      if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before engine start');

      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const ckptId = db.nextCkptId ?? 1n;
      const [segName, segBytes, targetSlotBg, manifestGen, manifestBytes, regSegName, regSegBytes] =
        this._execEngine(db, OP.MAINTAIN, [1n, ckptId, freeBytes]);
      db.nextCkptId = ckptId + 1n;

      const hasRegSeg = typeof regSegName === 'string' && regSegName.length > 0;
      const expSegMeta = findManifestSegMeta(manifestBytes, segName);
      const expRegMeta = hasRegSeg ? findManifestSegMeta(manifestBytes, regSegName) : null;
      const pendingRowFmt = (readU16LE(manifestBytes, 18) & 1) !== 0 ? 2 : 1;
      if (!expSegMeta || (hasRegSeg && !expRegMeta)) {
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw new AlienDBError('protocol-error', `manifest missing SegEntry metadata for ${segName}`);
      }
      let manToWrite = manifestBytes;
      try {
        if (db.sealed) {
          const readPlain = async (name, inline, label) => {
            if (inline.length > 0) return inline;
            let buf = null;
            await this._streamCkptChunks(db, name, label, ADMS_MAX_FILE_BYTES, (ch, off, tot) => {
              if (!buf) buf = new Uint8Array(tot);
              buf.set(ch, off);
            });
            return buf;
          };
          const plainSeg = await readPlain(segName, segBytes, 'segment');
          if (!verifySealedInnerV1(plainSeg, expSegMeta.length, expSegMeta.crc32c, 2)) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 mismatch for ${segName}`);
          }
          const plainReg = hasRegSeg ? await readPlain(regSegName, regSegBytes, 'register') : null;
          if (hasRegSeg && !verifySealedInnerV1(plainReg, expRegMeta.length, expRegMeta.crc32c, 3)) {
            throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADRG v1 mismatch for ${regSegName}`);
          }
          const sealedKind = sealSegKindFromAdms(plainSeg, sealSegKindFromName(segName));
          const sealedRegKind = hasRegSeg ? sealSegKindFromAdms(plainReg, sealSegKindFromName(regSegName)) : 3;
          let segCt, regCt = null, sSalt = null, rSalt = null, mSalt = null;
          try {
            sSalt = this._randomNonZeroSalt24();
            segCt = db.sealBridge.sealSegment(db.sealKr, sealedKind, segName, sSalt, plainSeg, 65536);
            if (hasRegSeg) {
              rSalt = this._randomNonZeroSalt24();
              regCt = db.sealBridge.sealSegment(db.sealKr, sealedRegKind, regSegName, rSalt, plainReg, 65536);
            }
            mSalt = this._randomNonZeroSalt24();
            manToWrite = db.sealBridge.sealManifest(db.sealKr, manifestBytes, mSalt, db.sealLogs);
          } finally { if (sSalt) sSalt.fill(0); if (rSalt) rSalt.fill(0); if (mSalt) mSalt.fill(0); }
          await this._writeAndVerifySealedSeg(db, dbId, segName, segCt, sealedKind, expSegMeta, doFlush);
          if (hasRegSeg) await this._writeAndVerifySealedSeg(db, dbId, regSegName, regCt, sealedRegKind, expRegMeta, doFlush);
        } else {
          const writeUnsealed = async (name, inline, label, meta, kind, fmt) => {
            if (inline.length > 0) await this.trackStorageOp(dbId, db.session.writeFile(name, inline, { truncate: true }));
            else await this._streamCkptChunks(db, name, label, ADMS_V2_MAX_FILE_BYTES, (ch, off) => this.trackStorageOp(dbId, db.session.writeFileChunk(name, off, ch)));
            if (doFlush) await this.trackStorageOp(dbId, db.session.flushFile(name));
            if (typeof this._ckptPostFlushHook === 'function') await this._ckptPostFlushHook(db.session, name, false);
            await this._verifyUnsealedCkptReadback(db.session, name, meta.length, meta.crc32c, kind, fmt);
          };
          await writeUnsealed(segName, segBytes, 'segment', expSegMeta, 2, pendingRowFmt);
          if (hasRegSeg) await writeUnsealed(regSegName, regSegBytes, 'register', expRegMeta, 3, 1);
        }
        await new Promise((r) => setTimeout(r, 0));
        if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before manifest write');
      } catch (err) {
        if (this._isTrapError(db, err)) throw err;
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw err;
      }

      let writtenBody;
      try { writtenBody = this.deliverStorageReport(dbId, capIncarnation, OP.WRITTEN, null); } catch (err) {
        if (this._isTrapError(db, err)) throw err;
        await this._abandonCheckpoint(db, dbId, capIncarnation, segName, hasRegSeg ? regSegName : null);
        throw err;
      }
      if (!writtenBody) throw new AlienDBError('unknown-outcome', 'handle retired before OP-WRITTEN');

      try {
        await this.trackStorageOp(dbId, db.session.writeManifestSlot(Number(targetSlotBg), manToWrite, doFlush));
      } catch (err) {
        try { this.deliverStorageReport(dbId, capIncarnation, OP.MANIFEST_FAILED, [manifestGen]); } catch (e) { if (this._isTrapError(db, e)) throw e; }
        throw err;
      }
      const pubRes = this.deliverStorageReport(dbId, capIncarnation, OP.MANIFEST_PUBLISHED, [manifestGen]);
      if (!pubRes) throw new AlienDBError('unknown-outcome', 'handle retired before OP-MANIFEST-PUBLISHED');

      const obsoleteFiles = Array.isArray(pubRes[0]) ? pubRes[0] : [];
      const deletedBytes = await this._deleteObsoleteFiles(db.session, db.activeLogName, obsoleteFiles);
      if (obsoleteFiles.length > 0 || db.hasMoreObsolete) {
        try { this.deliverStorageReport(dbId, capIncarnation, OP.MAINTAIN, [5n, deletedBytes, Boolean(db.hasMoreObsolete)]); } catch (e) { if (this._isTrapError(db, e)) throw e; }
      }
      db.manifestGeneration = manifestGen;
      return { checkpointId: ckptId, manifestGen, manifestGeneration: manifestGen, segmentName: segName, registerSegmentName: hasRegSeg ? regSegName : null, obsoleteFiles };
    }, { cancelToken });
  }

  async _syncGroupOp(dbId, op, groupId) {
    const gid61 = assertI61(groupId, 'groupId');
    return await this._enqueue(dbId, async (db) => {
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const [gid, lsn, frameBytes, flushBeforePublish] = this._execEngine(db, op, [gid61, freeBytes]);
      if (lsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, db.incarnation, lsn, frameBytes, flushBeforePublish);
      }
      return { groupId: gid, lsn, flushBeforePublish: Boolean(flushBeforePublish) };
    });
  }

  syncCreateGroup(dbId, groupId) { return this._syncGroupOp(dbId, OP.SYNC_CREATE_GROUP, groupId); }
  syncJoin(dbId, groupId) { return this._syncGroupOp(dbId, OP.SYNC_JOIN, groupId); }

  _sealSyncWire(db, dir, wire) {
    if (!db.sealed || !wire || wire.byteLength === 0) return wire ?? null;
    const salt = this._randomNonZeroSalt24();
    try { return db.sealBridge.sealSync(db.sealKr, dir, salt, wire); } finally { salt.fill(0); }
  }

  async syncPass(dbId, peerId, passId, budgetRoundTrips = 16n) {
    const pid = assertI61(passId, 'passId'), bud = assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._enqueue(dbId, async (db) => {
      if (db.sealed && (!db.sealBridge || db.sealKr < 1n)) throw new AlienDBError('unsupported-profile', 'sealed sync requires active seal keyring');
      const [kind, wire, clockSkew, stageLsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.SYNC_PASS, [peerId, pid, bud]);
      if (stageLsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, db.incarnation, stageLsn, frameBytes, flushBeforePublish);
      }
      return { kind, wire: this._sealSyncWire(db, 1, wire), clockSkew: Boolean(clockSkew), stageLsn };
    });
  }

  async syncStep(dbId, req) {
    const role = assertI61(req.role, 'syncStep.role');
    if (role !== 0n && role !== 1n) throw new AlienDBError('bad-argument', `syncStep.role must be 0 or 1 (got ${role})`);
    const ptMs = assertU60(req.physicalTimeMs ?? 0n, 'syncStep.physicalTimeMs');
    const maxRespRows = assertI61(req.maxRespRows ?? 256n, 'syncStep.maxRespRows');
    return await this._enqueue(dbId, async (db) => {
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      let inWire = req.wire, outDir = null;
      if (db.sealed) {
        if (req.sealed === false) throw new AlienDBError('unsupported-profile', 'plaintext sync is forbidden on sealed databases');
        if (!db.sealBridge || db.sealKr < 1n) throw new AlienDBError('unsupported-profile', 'sealed sync requires active seal keyring');
        const inDir = req.inDirection ?? (role === 0n ? 1 : 2);
        outDir = req.outDirection ?? (role === 0n ? 2 : 1);
        if ((inDir !== 1 && inDir !== 2) || (outDir !== 1 && outDir !== 2)) throw new AlienDBError('unsupported-profile', 'invalid ADME v1 sync direction');
        inWire = db.sealBridge.openSync(db.sealKr, inDir, req.wire);
      } else if (req.sealed === true) throw new AlienDBError('unsupported-profile', 'sealed sync requested on unsealed database');
      const [elem0, elem1, clockSkew, stageLsn, frameBytes, flushBeforePublish] =
        this._execEngine(db, OP.SYNC_STEP, [role, req.peerId, inWire, ptMs, maxRespRows, freeBytes]);
      if (stageLsn > 0n && frameBytes && frameBytes.length > 0) {
        await this._pumpStagedFrame(db, dbId, db.incarnation, stageLsn, frameBytes, flushBeforePublish);
      }
      return role === 0n
        ? { role: 0n, responseWire: this._sealSyncWire(db, outDir, elem0), changed: Boolean(elem1), clockSkew: Boolean(clockSkew), stageLsn }
        : { role: 1n, kind: elem0, wire: this._sealSyncWire(db, outDir, elem1), clockSkew: Boolean(clockSkew), stageLsn };
    });
  }

  async syncAbort(dbId, peerId) {
    return await this._enqueue(dbId, async (db) => ({ remainingPasses: this._execEngine(db, OP.SYNC_ABORT, [peerId])[0] }));
  }

  async syncSeal(dbId, direction, rawAdmc) {
    return await this._enqueue(dbId, async (db) => {
      if (!db.sealed || !db.sealBridge || db.sealKr < 1n) throw new AlienDBError('unsupported-profile', 'database is not opened with ADME v1 seal');
      return this._sealSyncWire(db, direction, rawAdmc);
    });
  }

  async syncOpen(dbId, expectedDir, sealedEnv) {
    return await this._enqueue(dbId, async (db) => {
      if (!db.sealed || !db.sealBridge || db.sealKr < 1n) throw new AlienDBError('unsupported-profile', 'database is not opened with ADME v1 seal');
      return db.sealBridge.openSync(db.sealKr, expectedDir, sealedEnv);
    });
  }

  async stats(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const b = this._execEngine(db, OP.STATS, null);
      if (b.length === 2 && Array.isArray(b[0]) && Array.isArray(b[1])) {
        const [s1, s2] = b;
        return {
          phase: s1[0], profile: s1[1], durMode: s1[2], durClass: s1[3], readOnly: s1[4], poisoned: s1[5],
          publishedLsn: s1[6], durableFrontier: s1[7], cutLsn: s2[0], nextLsn: s2[1],
          manifestGen: s2[2], activeLogSeq: s2[3], liveBytes: s2[4], dirtySubscriptions: s2[5],
        };
      }
      return {
        phase: b[0], profile: b[1], durMode: b[2], durClass: b[3], readOnly: b[4], poisoned: b[5],
        publishedLsn: 0n, durableFrontier: 0n, cutLsn: 0n, nextLsn: 0n, manifestGen: 0n, activeLogSeq: 0n, liveBytes: 0n, dirtySubscriptions: 0n,
      };
    });
  }

  async poll(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const [dirtyIds, poisoned, readOnly, rebuildFencePending] = this._execEngine(db, OP.POLL, null);
      return { dirtyIds, poisoned, readOnly, rebuildFencePending };
    });
  }

  async subscribe(dbId, spec, observer) {
    const tids = spec.targetTableIds.map((t) => assertI61(t, 'targetTableId'));
    const sids = (spec.targetStructIds ?? []).map((s) => assertI61(s, 'targetStructId'));
    const qmv = encodeQuerySpec(spec.query);
    return await this._enqueue(dbId, async (db) => {
      const [subId, lsn, initMv] = this._execEngine(db, OP.SUBSCRIBE, [tids, sids, qmv]);
      const result = decodeQueryBody(initMv);
      db.subscriptions.set(subId, observer);
      observer.emit({ type: 'initial', subscriptionId: subId, lsn, result });
      return { subscriptionId: subId, lsn, result };
    });
  }

  async unsubscribe(dbId, subId) {
    const sid = assertI61(subId, 'subId');
    const db = this._openDbs.get(dbId);
    if (!db || db.closed || db.trapped) return;
    const obs = db.subscriptions.get(sid);
    db.subscriptions.delete(sid);
    if (obs) { try { obs.end('unsubscribed'); } catch { /* ignore */ } }
    try { await this._enqueue(dbId, async (d) => this._execEngine(d, OP.UNSUBSCRIBE, [sid])); } catch { /* ignore */ }
  }

  async _notifyDirtySubscriptions(db, dirtyIds) {
    if (!Array.isArray(dirtyIds) || dirtyIds.length === 0) return;
    for (const subId of dirtyIds) {
      const obs = db.subscriptions.get(subId);
      if (!obs) continue;
      try {
        const [changed, lsn, resMv] = this._execEngine(db, OP.SUBSCRIPTION_RESULT, [subId]);
        if (changed) obs.emit({ type: 'update', subscriptionId: subId, lsn, result: decodeQueryBody(resMv) });
      } catch (err) {
        if ((err instanceof AlienDBError && err.details?.trapped) || db.bridge?.trapped) throw err;
      }
    }
  }

  async close(dbId) {
    const db = this._openDbs.get(dbId);
    if (!db) return;
    if (db.drainPromise) { await db.drainPromise; return; }
    if (db.closePromise) return await db.closePromise;
    if (db.closed) return;
    db.closing = true;
    db.closePromise = (async () => {
      let closeDurabilityLostErr = null, toreDown = false;
      const finishTeardown = async (d) => {
        if (toreDown) return;
        toreDown = true;
        if (d.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(d.inFlightStorageOps));
        d.closed = true;
        for (const sub of d.subscriptions.values()) { try { sub.end('closed'); } catch { /* ignore */ } }
        d.subscriptions.clear();
        this._teardownSeal(d);
        if (d.bridge) { d.bridge.dispose(); d.bridge = null; }
        if (d.session) await d.session.close();
        this._openDbs.delete(dbId);
        d.reservation.release();
      };
      try {
        await this._enqueue(dbId, async (d) => {
          if (d.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(d.inFlightStorageOps));
          if (d.durMode !== DUR_MODE_NONE && !d.readOnly && !d.session.poisoned) {
            for (const [logName, ledger] of d.logLedger.entries()) {
              if (ledger.appendedLsn > ledger.flushedLsn) {
                const fromLsn = ledger.flushedLsn + 1n, toLsn = ledger.appendedLsn;
                try { await d.session.flushFile(logName); ledger.flushedLsn = ledger.appendedLsn; } catch (err) {
                  this._emitDurabilityLost(d, logName, fromLsn, toLsn);
                  if (!closeDurabilityLostErr) {
                    closeDurabilityLostErr = new AlienDBError('durability-lost', `close flush failed for ${logName} (LSNs ${fromLsn}..${toLsn}): ${err?.message || err}`, { details: { logName, fromLsn, toLsn } });
                  }
                }
              }
            }
          }
          try { this._execEngine(d, OP.MAINTAIN, [6n]); this._execEngine(d, OP.MAINTAIN, [7n]); } catch (err) {
            if (this._isTrapError(d, err)) throw err;
          }
          await finishTeardown(d);
        }, { allowClosing: true });
      } catch { /* proceed to drain or teardown */ }
      if (db.drainPromise) { await db.drainPromise; return; }
      if (db.bridge?.trapped) { await this._startTrapDrain(db); return; }
      if (!toreDown && !db.closed) await finishTeardown(db);
      if (closeDurabilityLostErr) throw closeDurabilityLostErr;
    })();
    return await db.closePromise;
  }

  // -------------------------------------------------------------------------
  // Worker MessagePort / DedicatedWorkerGlobalScope RPC Dispatcher
  // -------------------------------------------------------------------------

  attachPort(port) {
    const portId = (this._nextPortId = (this._nextPortId ?? 0) + 1);
    const scopeTok = (tok) => (tok === null || tok === undefined ? null : `${portId}:${tok}`);
    const handlers = Object.assign(Object.create(null), {
      checkCapabilities: () => this.checkCapabilities(),
      initCodec: (a) => this.initCodec(a),
      setPersisted: (a) => { this.setPersisted(Boolean(a?.persisted)); return { persisted: this._persisted }; },
      create: (a) => this.create(a),
      open: (a) => this.open(a),
      destroy: async (a) => { await this.destroy(a.name); return true; },
      newId: (a) => this.newId(a.dbId),
      write: (a) => this.write(a.dbId, a.ops, a.options),
      flush: (a) => this.flush(a.dbId),
      get: (a) => this.get(a.dbId, a.tableId, a.pk),
      query: (a) => this.query(a.dbId, a.spec),
      search: (a) => this.search(a.dbId, a.req),
      vectorSearch: (a) => this.vectorSearch(a.dbId, a.req),
      maintain: (a) => this.maintain(a.dbId, a.args),
      setSegFormat: (a) => this.setSegFormat(a.dbId, a.segFormat),
      maintainCheckpoint: (a) => this.maintainCheckpoint(a.dbId, { cancelToken: scopeTok(a.cancelToken) }),
      syncCreateGroup: (a) => this.syncCreateGroup(a.dbId, a.groupId),
      syncJoin: (a) => this.syncJoin(a.dbId, a.groupId),
      syncPass: (a) => this.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
      syncStep: (a) => this.syncStep(a.dbId, a.req),
      syncAbort: (a) => this.syncAbort(a.dbId, a.peerId),
      syncSeal: (a) => this.syncSeal(a.dbId, a.direction, a.rawAdmc),
      syncOpen: (a) => this.syncOpen(a.dbId, a.expectedDir, a.sealedEnv),
      stats: (a) => this.stats(a.dbId),
      poll: (a) => this.poll(a.dbId),
      subscribe: (a) => this.subscribe(a.dbId, a.spec, {
        emit: (event) => port.postMessage({ type: 'stream-event', streamId: a.streamId, event }),
        end: (reason) => port.postMessage({ type: 'stream-end', streamId: a.streamId, reason }),
      }),
      unsubscribe: async (a) => { await this.unsubscribe(a.dbId, a.subId); return true; },
      close: async (a) => { await this.close(a.dbId); return true; },
    });
    const onMessage = async (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'cancel-checkpoint') { this.cancelCheckpoint(msg.dbId, scopeTok(msg.cancelToken)); return; }
      const { id, cmd, args } = msg;
      try {
        if (typeof cmd !== 'string' || !Object.hasOwn(handlers, cmd)) {
          throw new AlienDBError('bad-argument', `unknown worker command: ${cmd}`);
        }
        port.postMessage({ id, ok: true, result: await handlers[cmd](args) });
      } catch (err) {
        port.postMessage({
          id, ok: false,
          error: { code: err instanceof AlienDBError ? err.code : 'protocol-error', message: err instanceof Error ? err.message : String(err), status: err instanceof AlienDBError ? err.status : 0 },
        });
      }
    };
    if (typeof port.addEventListener === 'function') {
      port.addEventListener('message', onMessage);
      if (typeof port.start === 'function') port.start();
    } else port.onmessage = onMessage;
    return () => {
      if (typeof port.removeEventListener === 'function') port.removeEventListener('message', onMessage);
      else port.onmessage = null;
    };
  }
}

if (typeof self !== 'undefined' && typeof self.postMessage === 'function' &&
    typeof globalThis.document === 'undefined' && typeof process === 'undefined') {
  new AlienDBWorkerHost().attachPort(self);
}

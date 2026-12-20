/**
 * Dedicated Worker shell for AlienDB Mobile (Storage Design sections 8, 9; Design section 5.6).
 * Pure binary parsers, ADMN/ADMS/ADRS structural validators, CRC32C, and record codecs
 * are routed through compiled Pure-.aln Wasm32 (`admp_codec.mjs` / `web_codec.wasm`).
 * Keeps JS strictly to Web Worker lifecycle, serial queueing, incarnation fencing,
 * OPFS I/O orchestration, Section 9 trap drain, and MessagePort RPC dispatch.
 */

import {
  ADMS_MAX_FILE_BYTES, ADMS_MIN_BYTES, ADMS_V2_MAX_FILE_BYTES, ADMS_V2_MIN_BYTES, ADMQ_MAX_BYTES, ADMR_MAX_BYTES,
  AlienDBError, DUR_CLASS_NONE, DUR_MODE_FULL, DUR_MODE_NONE, OP, assertI61, assertU60, crc32c, crc32cUpdate,
  durModeFromName, errorCodeFromStatus, findManifestSegMeta, hasWebCodec, initWebCodec, isEngineFileName,
  isSealedManifestSlotBytes, readU16LE, readU32LE, readU64LE, verifyAdrsFullStructSh, verifySealedInnerV1,
} from './admp_codec.mjs';
import { OpfsAdapter, isProtectedDbFile } from './opfs_adapter.mjs';
import { WasmBridge, WasmSealBridge, profileLevelFromName } from './wasm_bridge.mjs';

export const DEFAULT_MAX_SLOTS = 4, DEFAULT_WORKER_MEMORY_BUDGET = 256 * 1024 * 1024, DEFAULT_DB_HEAP_BUDGET = 16 * 1024 * 1024,
  DEFAULT_GC_HEADROOM = 1024 * 1024, STATIC_QUARANTINE_OVERHEAD = 8192, BOOTSTRAP_ALLOWANCE = 262144,
  DESTROY_ALLOWANCE = 262144, BASE_WASM_RUNTIME_OVERHEAD = 2 * 1024 * 1024;
const WEB_CHUNK_BYTES = 1048576, WEB_MAX_SEALED_SEG_BYTES = 67371192;

const defaultRandomBytes = (n) => globalThis.crypto.getRandomValues(new Uint8Array(n));
const randomU60 = (rng) => { const b = rng(8), v = (BigInt(readU32LE(b, 4) & 0x0fffffff) << 32n) | BigInt(readU32LE(b, 0)); return v === 0n ? 1n : v; };
const wipeAll = (...xs) => { for (const x of xs) if (x instanceof Uint8Array) x.fill(0); };
const execOk = (bridge, op, body) => bridge.exec(op, body, { throwOnError: true }).body;
const parseLogSeq = (fname) => { const m = /^log-([1-9][0-9]*)\.adml$/.exec(fname); return m ? BigInt(m[1]) : null; };
const SEG_PREFIX_KIND = [['seg-', 2], ['reg-', 3], ['idx-', 4], ['fts-', 5], ['vec-', 6]];
const sealSegKindFromName = (f) => (f === 'genesis.adms' ? 1 : (SEG_PREFIX_KIND.find(([p]) => f.startsWith(p))?.[1] ?? 0));
const sealSegKindFromAdms = (b, fb = 0) => (b instanceof Uint8Array && b.byteLength >= 9 && readU32LE(b, 0) === 0x534d4441 && b[8] >= 1 && b[8] <= 6) ? b[8] : fb;
const yieldTick = () => new Promise((r) => setTimeout(r, 0));

function cloneMvSnapshot(v, depth = 0) {
  if (depth > 16) throw new AlienDBError('bad-arg', 'maintain arguments exceed maximum nesting depth');
  if (v === null || v === undefined || typeof v === 'boolean' || typeof v === 'bigint' || typeof v === 'number' || typeof v === 'string') return v;
  if (v instanceof Uint8Array) return new Uint8Array(v);
  if (Array.isArray(v)) return Object.freeze(v.map((x) => cloneMvSnapshot(x, depth + 1)));
  throw new AlienDBError('bad-arg', 'unsupported value type in maintain arguments');
}
const parseOpenVerifyOpt = (v) => (v == null || v === 0 ? 0 : v === 'full' || v === 1 ? 1 : v === 'lazy-block' || v === 2 ? 2 : (() => { throw new AlienDBError('bad-arg', `invalid openVerify option: ${String(v)}`); })());
const parseSegFormatOpt = (v) => (v == null || v === 0 ? 0 : v === 1 || v === 1n ? 1 : v === 2 || v === 2n ? 2 : (() => { throw new AlienDBError('bad-arg', `invalid segFormat option: ${String(v)}`); })());

export function checkWorkerSyncHandleSupport(env = globalThis) {
  return Boolean(env?.FileSystemSyncAccessHandle !== undefined || typeof env?.FileSystemFileHandle?.prototype?.createSyncAccessHandle === 'function');
}

const COL_TYPES = Object.assign(Object.create(null), { i64: 0n, f64: 1n, bool: 2n, str: 3n, bytes: 4n });
const SYNC_GRANS = Object.assign(Object.create(null), { local: 0n, cell: 1n, row: 2n });
const valScalar = (v) => (typeof v === 'bigint' ? assertI61(v, 'row value') : v);

function encodeTableSchema(t) {
  const cols = t.columns.map((c) => {
    if (typeof c.type !== 'string' || !Object.hasOwn(COL_TYPES, c.type)) throw new AlienDBError('bad-argument', `unknown column type: ${c.type}`);
    const hasMax = c.maxBytes != null, hasRange = c.min !== undefined || c.max !== undefined;
    return [assertI61(c.id, 'column.id'), c.name, COL_TYPES[c.type], Boolean(c.nullable), hasMax, hasMax ? assertI61(c.maxBytes, 'column.maxBytes') : 0n, hasRange, hasRange ? assertI61(c.min ?? 0n, 'column.min') : 0n, hasRange ? assertI61(c.max ?? 0n, 'column.max') : 0n];
  });
  const gran = t.syncGranularity ?? 'local';
  if (typeof gran !== 'string' || !Object.hasOwn(SYNC_GRANS, gran)) throw new AlienDBError('bad-argument', `unknown sync granularity: ${gran}`);
  return [assertI61(t.id, 'table.id'), t.name, assertI61(t.version, 'table.version'), t.pkColumn, SYNC_GRANS[gran], assertI61(t.extraLocalStructs ?? 0n, 'table.extraLocalStructs'), cols];
}

function encodeWriteOp(op) {
  if (!op || typeof op !== 'object') throw new AlienDBError('bad-argument', 'write op must be an object');
  const tid = assertI61(op.tableId, 'writeOp.tableId');
  if (op.kind === 'insert' || op.kind === 'upsert') return [op.kind === 'insert' ? 1n : 2n, tid, [assertI61(op.row.pk, 'row.pk'), op.row.values.map(valScalar)]];
  if (op.kind === 'update') return [3n, tid, assertI61(op.pk, 'update.pk'), op.patches.map(([ci, v]) => [assertI61(ci, 'patch.col'), valScalar(v)])];
  if (op.kind === 'delete') return [4n, tid, assertI61(op.pk, 'delete.pk')];
  throw new AlienDBError('bad-argument', `unknown write op kind: ${op.kind}`);
}

function encodeQuerySpec(spec) {
  const acc = spec.access, p = spec.page;
  let access, page = null;
  if (!acc || acc.kind === 'scan') access = [2n];
  else if (acc.kind === 'pk') access = [0n, assertI61(acc.pk, 'access.pk')];
  else if (acc.kind === 'pk-range') access = [1n, assertI61(acc.lo, 'access.lo'), assertI61(acc.hi, 'access.hi')];
  else throw new AlienDBError('bad-argument', `unknown access path kind: ${acc.kind}`);
  if (p) {
    if (p.kind === 'all') page = [0n, assertI61(p.limit, 'page.limit')];
    else if (p.kind === 'pk-cursor') page = [1n, Boolean(p.hasAfter), assertI61(p.afterPk, 'page.afterPk'), assertI61(p.limit, 'page.limit')];
    else if (p.kind === 'offset') page = [2n, assertI61(p.handleId, 'page.handleId'), assertI61(p.lsn, 'page.lsn'), assertI61(p.offset, 'page.offset'), assertI61(p.limit, 'page.limit')];
    else throw new AlienDBError('bad-argument', `unknown page spec kind: ${p.kind}`);
  }
  const aggMode = assertI61(spec.aggMode ?? 0n, 'query.aggMode');
  const out = [
    assertI61(spec.tableId, 'query.tableId'), access, spec.predicate ?? null,
    spec.sorts ? spec.sorts.map((s) => [assertI61(s.col, 'sort.col'), Boolean(s.desc), Boolean(s.nullsLast)]) : null,
    page, spec.projection ? spec.projection.map((c) => assertI61(c, 'projection.col')) : null,
    spec.budget ? [assertI61(spec.budget.maxWork, 'budget.maxWork'), assertI61(spec.budget.maxHeap, 'budget.maxHeap'), assertI61(spec.budget.maxRows, 'budget.maxRows')] : null, aggMode,
  ];
  if (aggMode === 1n) out.push(spec.aggOps ?? []);
  else if (aggMode === 2n) out.push(spec.aggOps ?? [], assertI61(spec.groupCol, 'query.groupCol'));
  return out;
}

function decodeQueryBody(body) {
  if (!Array.isArray(body)) throw new AlienDBError('protocol-error', 'invalid query response body');
  return body.length === 7
    ? { handleId: body[0], lsn: body[1], rows: Array.isArray(body[2]) ? body[2].map((r) => ({ pk: r[0], values: r[1] })) : [], hasMore: body[3], nextPk: body[4], workCharged: body[5], heapCharged: body[6], rawBody: body }
    : { handleId: body[0], lsn: body[1], rows: [], hasMore: false, nextPk: 0n, workCharged: body[3] ?? 0n, heapCharged: body[4] ?? 0n, rawBody: body };
}

/** Per-Worker slot & memory admission controller (Storage Design section 8). */
export class WorkerAdmission {
  constructor({ maxSlots = DEFAULT_MAX_SLOTS, workerMemoryBudget = DEFAULT_WORKER_MEMORY_BUDGET, staticOverhead = STATIC_QUARANTINE_OVERHEAD } = {}) {
    this._maxSlots = maxSlots; this._totalBudget = workerMemoryBudget; this._staticOverhead = staticOverhead; this._usedSlots = 0; this._reservedBytes = staticOverhead;
  }
  get maxSlots() { return this._maxSlots; }
  get usedSlots() { return this._usedSlots; }
  get reservedBytes() { return this._reservedBytes; }
  get remainingBytes() { return Math.max(0, this._totalBudget - this._reservedBytes); }

  reserve(initialBytes) {
    if (this._usedSlots >= this._maxSlots) throw new AlienDBError('capacity-exceeded', `worker open/lifecycle slot limit reached (${this._maxSlots})`);
    if (initialBytes < 0 || this._reservedBytes + initialBytes > this._totalBudget) throw new AlienDBError('capacity-exceeded', `worker memory budget exceeded (need ${initialBytes}, remaining ${this.remainingBytes})`);
    this._usedSlots += 1; this._reservedBytes += initialBytes;
    let curBytes = initialBytes, released = false; const self = this;
    return {
      get bytes() { return curBytes; },
      get released() { return released; },
      addBytes(extra) {
        if (released) throw new AlienDBError('handle-poisoned', 'reservation already released');
        if (extra < 0 || self._reservedBytes + extra > self._totalBudget) throw new AlienDBError('capacity-exceeded', `stage 2 worker memory budget exceeded (need +${extra}, remaining ${self.remainingBytes})`);
        self._reservedBytes += extra; curBytes += extra;
      },
      release() {
        if (released) return;
        released = true; self._usedSlots = Math.max(0, self._usedSlots - 1); self._reservedBytes = Math.max(self._staticOverhead, self._reservedBytes - curBytes); curBytes = 0;
      },
    };
  }
}

export class AlienDBWorkerHost {
  constructor(options = {}) {
    if (options.codecWasmBytes) initWebCodec(options.codecWasmBytes);
    this._randomBytes = options.randomBytes ?? defaultRandomBytes;
    this.adapter = options.adapter ?? new OpfsAdapter({ storage: options.storage, locks: options.locks, randomBytes: this._randomBytes, nowMs: options.nowMs, durabilityClass: options.durabilityClass });
    this.admission = new WorkerAdmission({ maxSlots: options.maxSlots ?? DEFAULT_MAX_SLOTS, workerMemoryBudget: options.workerMemoryBudget ?? DEFAULT_WORKER_MEMORY_BUDGET });
    this._reqBufBytes = options.reqBufBytes ?? ADMQ_MAX_BYTES; this._respBufBytes = options.respBufBytes ?? ADMR_MAX_BYTES;
    this._runtimeOverhead = BASE_WASM_RUNTIME_OVERHEAD + this._reqBufBytes + this._respBufBytes;
    this._bridgeFactory = options.bridgeFactory ?? ((mod, opts) => new WasmBridge(mod, opts));
    this._compiledModules = new Map();
    if (options.wasmModules) for (const [k, s] of Object.entries(options.wasmModules)) this._compiledModules.set(k, s instanceof WebAssembly.Module ? s : new WebAssembly.Module(s));
    this._persisted = Boolean(options.persisted); this._workerEnv = options.workerEnv ?? globalThis;
    this._enforceSyncHandleProbe = options.enforceSyncHandleProbe ?? !Boolean(options.storage || options.adapter);
    this._nextDbHandle = 1; this._nextIncarnation = 1n; this._openDbs = new Map();
    this._droppedLateReports = 0; this._classProbeCount = 0; this._codecInitPromise = null; this._codecFetchTried = false;
  }

  get persisted() { return this._persisted; }
  setPersisted(val) { this._persisted = Boolean(val); }
  get droppedLateReports() { return this._droppedLateReports; }
  get classProbeCount() { return this._classProbeCount; }
  get openDbCount() { return this._openDbs.size; }
  initCodec(opts = {}) { return this._ensureWebCodec(opts?.codecWasmBytes, opts?.codecWasmUrl, opts?.wasmUrl).then((active) => ({ active })); }
  registerWasmModule(profile, source) { this._compiledModules.set(profile, source instanceof WebAssembly.Module ? source : new WebAssembly.Module(source)); }
  checkCapabilities() {
    if (this._enforceSyncHandleProbe && !checkWorkerSyncHandleSupport(this._workerEnv)) throw new AlienDBError('unsupported-platform', 'OPFS FileSystemFileHandle.createSyncAccessHandle is unavailable in this Worker');
    return { opfsSyncHandle: true };
  }

  async _ensureWebCodec(codecWasmBytes, codecWasmUrl, wasmUrl) {
    if (codecWasmBytes) { initWebCodec(codecWasmBytes); return true; }
    if (hasWebCodec()) return true;
    const explicit = codecWasmUrl != null;
    if (!explicit && this._codecFetchTried) return false;
    if (this._codecInitPromise) return await this._codecInitPromise;
    let url = explicit ? String(codecWasmUrl) : null;
    if (!explicit && typeof fetch === 'function') { try { url = wasmUrl ? new URL('web_codec.wasm', String(wasmUrl)).href : new URL('./dist/web_codec.wasm', import.meta.url).href; } catch { url = null; } }
    if (!url) { this._codecFetchTried = true; return false; }
    this._codecInitPromise = (async () => {
      try {
        const resp = await fetch(url);
        if (!resp.ok) { if (explicit) throw new AlienDBError('unsupported-platform', `failed to fetch web_codec.wasm (${resp.status})`); this._codecFetchTried = true; return false; }
        initWebCodec(new Uint8Array(await resp.arrayBuffer())); return true;
      } catch (err) {
        if (explicit) throw err instanceof AlienDBError ? err : new AlienDBError('unsupported-platform', `failed to load web_codec.wasm: ${err instanceof Error ? err.message : String(err)}`);
        this._codecFetchTried = true; return false;
      } finally { this._codecInitPromise = null; }
    })();
    return await this._codecInitPromise;
  }

  _createBridgeForProfile(mod, expectedProfileLevel) {
    const bridge = this._bridgeFactory(mod, { reqBufBytes: this._reqBufBytes, respBufBytes: this._respBufBytes, expectedProfileLevel });
    if (bridge.profileLevel !== expectedProfileLevel) {
      bridge.dispose(); throw new AlienDBError('unsupported-profile', `wasm module profile level ${bridge.profileLevel} does not match requested profile level ${expectedProfileLevel}`);
    }
    return bridge;
  }

  async _fetchCompileWasm(cacheKey, url, errCode, label, cache = true) {
    if (this._compiledModules.has(cacheKey)) return this._compiledModules.get(cacheKey);
    let resp;
    try { resp = await fetch(url); } catch (err) { throw new AlienDBError(errCode, `failed to fetch ${label} from ${url}: ${err instanceof Error ? err.message : String(err)}`); }
    if (!resp.ok) throw new AlienDBError(errCode, `failed to fetch ${label} (${resp.status})`);
    const mod = new WebAssembly.Module(new Uint8Array(await resp.arrayBuffer()));
    if (cache) this._compiledModules.set(cacheKey, mod);
    return mod;
  }

  async _resolveWasmModule(profile = 'core', wasmBytes, wasmUrl) {
    if (wasmBytes) return wasmBytes instanceof WebAssembly.Module ? wasmBytes : new WebAssembly.Module(wasmBytes);
    if (this._compiledModules.has(profile)) return this._compiledModules.get(profile);
    const url = wasmUrl ?? (typeof fetch === 'function' ? new URL(`./dist/profile_${profile}.wasm`, import.meta.url).href : undefined);
    if (!url) throw new AlienDBError('unsupported-platform', `no wasm module registered for profile ${profile}`);
    return await this._fetchCompileWasm(String(url), String(url), 'unsupported-platform', `wasm module for profile ${profile}`);
  }

  async _resolveSealBridge(sealWasmBytes, sealWasmUrl) {
    if (sealWasmBytes) { const mod = sealWasmBytes instanceof WebAssembly.Module ? sealWasmBytes : new WebAssembly.Module(sealWasmBytes); const b = new WasmSealBridge(mod); this._compiledModules.set('seal', mod); return b; }
    if (sealWasmUrl) {
      const u = String(sealWasmUrl), ck = `seal:${u}`;
      const mod = await this._fetchCompileWasm(ck, u, 'unsupported-profile', 'profile_seal.wasm', false);
      const b = new WasmSealBridge(mod); this._compiledModules.set(ck, mod); return b;
    }
    if (this._compiledModules.has('seal')) return new WasmSealBridge(this._compiledModules.get('seal'));
    throw new AlienDBError('unsupported-profile', 'seal profile wasm module not provided');
  }

  /* Production CSPRNG isolation: cryptographic salts ALWAYS come from crypto.getRandomValues. */
  _randomNonZeroSalt24() {
    if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') throw new AlienDBError('unsupported-platform', 'crypto.getRandomValues is required for sealed databases');
    for (let i = 0; i < 8; i++) { const s = new Uint8Array(24); globalThis.crypto.getRandomValues(s); if (s.some((b) => b !== 0)) return s; }
    throw new AlienDBError('internal-error', 'failed to generate non-zero 24-byte salt');
  }
  _requireSeal(db, msg = 'database is not opened with ADME v1 seal') { if (!db.sealed || !db.sealBridge || db.sealKr < 1n) throw new AlienDBError('unsupported-profile', msg); }

  _teardownSeal(db) {
    if (!db) return;
    wipeAll(db.activeLogSalt);
    if (Array.isArray(db.sealLogs)) { for (const e of db.sealLogs) wipeAll(e?.salt); db.sealLogs = []; }
    if (db.sealBridge) { if (db.sealKr >= 1n) db.sealBridge.closeKeyring(db.sealKr); db.sealKr = 0n; db.sealBridge.dispose(); db.sealBridge = null; }
    db.sealed = false;
  }

  _sealFrameBytes(db, frameBytes, expectedLsn = null) {
    if (frameBytes.byteLength < 24) throw new AlienDBError('protocol-error', 'unsealed ADML frame too short');
    const plen = readU32LE(frameBytes, 0), opcode = readU32LE(frameBytes, 4), flsn = readU64LE(frameBytes, 8);
    if (plen + 24 !== frameBytes.byteLength) throw new AlienDBError('protocol-error', 'unsealed ADML frame length mismatch');
    if (expectedLsn !== null && flsn !== BigInt(expectedLsn)) throw new AlienDBError('protocol-error', `unsealed ADML frame LSN ${flsn} != staged LSN ${expectedLsn}`);
    return db.sealBridge.sealLogFrame(db.sealKr, db.activeLogSeq, db.activeLogSalt, db.activeLogOffset, flsn, opcode, frameBytes.subarray(20, 20 + plen));
  }

  _recordSealLog(sealLogs, seq, salt, firstLsn, replayEndLsn) {
    const idx = sealLogs.findIndex((e) => e.seq === seq), ent = { seq, salt: salt.slice(), firstLsn, replayEndLsn };
    if (idx >= 0) sealLogs[idx] = ent; else { sealLogs.push(ent); if (sealLogs.length > 16) sealLogs.shift(); }
  }
  _probeDurabilityClass(durMode) { if (durMode === DUR_MODE_NONE) return DUR_CLASS_NONE; this._classProbeCount++; return this.adapter.durabilityClass; }

  // Lifecycle: create / open / destroy
  async create(options) {
    this.checkCapabilities();
    await this._ensureWebCodec(options.codecWasmBytes, options.codecWasmUrl, options.wasmUrl);
    const { name, tables, schemaVersion = 1n, durabilityMode = 'normal', heapBudget = BigInt(DEFAULT_DB_HEAP_BUDGET), gcHeadroom = BigInt(DEFAULT_GC_HEADROOM), replicaId = randomU60(this._randomBytes), structs, profile = 'core', wasmBytes, wasmUrl } = options;
    assertU60(heapBudget, 'heapBudget'); assertU60(gcHeadroom, 'gcHeadroom'); assertI61(schemaVersion, 'schemaVersion'); assertU60(replicaId, 'replicaId');
    const expectedProfileLevel = profileLevelFromName(profile), mode = durModeFromName(durabilityMode), cls = this._probeDurabilityClass(mode);
    const rsv = this.admission.reserve(this._runtimeOverhead + BOOTSTRAP_ALLOWANCE + Number(heapBudget));
    let bridge = null;
    try {
      await this.adapter.sampleFreeSpace(true);
      bridge = this._createBridgeForProfile(await this._resolveWasmModule(profile, wasmBytes, wasmUrl), expectedProfileLevel);
      const reqBody = [tables.map(encodeTableSchema), schemaVersion, BigInt(mode), BigInt(cls), heapBudget, gcHeadroom, replicaId, this._randomBytes(8), this._nextIncarnation++];
      if (structs && structs.length > 0) reqBody.push(structs.map((s) => [assertI61(s.id, 'struct.id'), assertI61(s.defVersion, 'struct.defVersion'), assertI61(s.kind, 'struct.kind'), s.available !== false]));
      let [genesisBytes, log1HeaderBytes, manifest0Bytes] = execOk(bridge, OP.CREATE, reqBody);
      if (options.seal) {
        let sb = null, kr = 0n, gS = null, lS = null, mS = null;
        try {
          sb = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl); kr = sb.openKeyring(options.seal);
          gS = this._randomNonZeroSalt24(); lS = this._randomNonZeroSalt24(); mS = this._randomNonZeroSalt24();
          genesisBytes = sb.sealSegment(kr, sealSegKindFromAdms(genesisBytes, 1), 'genesis.adms', gS, genesisBytes, 65536);
          log1HeaderBytes = sb.sealLogHeader(kr, 1n, log1HeaderBytes.byteLength >= 36 ? readU64LE(log1HeaderBytes, 24) : 1n, lS);
          manifest0Bytes = sb.sealManifest(kr, manifest0Bytes, mS, [{ seq: 1n, salt: lS }]);
        } finally { wipeAll(gS, lS, mS); if (sb) { if (kr >= 1n) sb.closeKeyring(kr); sb.dispose(); } }
      }
      const { edId } = await this.adapter.createEdition(name, { genesisBytes, log1HeaderBytes, manifest0Bytes }, { mode, cls, heapBudget });
      return { created: true, editionId: edId, manifestGeneration: 1n, persisted: this._persisted };
    } finally { if (bridge) bridge.dispose(); rsv.release(); }
  }

  async destroy(name) {
    this.checkCapabilities();
    const rsv = this.admission.reserve(DESTROY_ALLOWANCE);
    try { await this.adapter.destroyDatabase(name); } finally { rsv.release(); }
  }

  async _fallbackOpenReadOnly(mod, expectedProfileLevel, openCtx, roOpts) {
    const bridge = this._createBridgeForProfile(mod, expectedProfileLevel), inc = this._nextIncarnation++;
    const selBody = execOk(bridge, OP.OPEN_SELECT, [roOpts.selSlot0, roOpts.selSlot1]), [, , mBg, cBg, hb] = selBody[0];
    if (Number(mBg) !== openCtx.rec.mode || Number(cBg) !== openCtx.rec.cls || hb !== openCtx.rec.heapBudget) {
      bridge.dispose(); throw new AlienDBError('database-corrupt', 'manifest slot creation parameters disagree with .created/.stable records');
    }
    try { return { bridge, incarnation: inc, roOut: await this._continueOpenFromSelected(bridge, openCtx, selBody, { ...roOpts, requireWritable: false, adapterWritable: false, incarnation: inc }) }; }
    catch (err) { bridge.dispose(); throw err; }
  }

  async _publishWritableOpen(bridge, openCtx, openOut, sealState, durMode, durClass, heapBudget, requireWritable, switchToRoFallback) {
    const [, , targetSlotBg, manifestBytes, newLogName, newLogHeader, newlyObsolete] = openOut.endBody;
    try { await this.adapter.runCreationBarrierAndStabilize(openCtx); }
    catch (err) { if (openCtx.isUnstable || requireWritable) throw err; await switchToRoFallback(); return { fallbackRo: true }; }
    const session = openCtx.createSession(durMode, durClass, heapBudget), doFlush = durMode !== DUR_MODE_NONE, newGen = openOut.selGen + 1n;
    let pendingSeq = 0n, pendingFirstLsn = 0n, pendingLogSalt = null;
    try {
      let logHdrToWrite = newLogHeader, manToWrite = manifestBytes;
      if (sealState) {
        const newSeq = parseLogSeq(newLogName) ?? 0n, newFirstLsn = newLogHeader.byteLength >= 36 ? readU64LE(newLogHeader, 24) : 1n;
        const newLogSalt = this._randomNonZeroSalt24(); let newManSalt = null;
        try {
          newManSalt = this._randomNonZeroSalt24();
          logHdrToWrite = sealState.bridge.sealLogHeader(sealState.kr, newSeq, newFirstLsn, newLogSalt);
          const nextLogs = sealState.logs.map((e) => ({ ...e, salt: e.salt.slice() }));
          this._recordSealLog(nextLogs, newSeq, newLogSalt, newFirstLsn, 0n);
          try { manToWrite = sealState.bridge.sealManifest(sealState.kr, manifestBytes, newManSalt, nextLogs); } finally { for (const e of nextLogs) wipeAll(e.salt); }
          pendingSeq = newSeq; pendingFirstLsn = newFirstLsn; pendingLogSalt = newLogSalt.slice();
        } finally { wipeAll(newLogSalt, newManSalt); }
      }
      await session.writeFile(newLogName, logHdrToWrite, { pin: true, truncate: true });
      if (doFlush) await session.flushFile(newLogName);
      await session.writeManifestSlot(Number(targetSlotBg), manToWrite, doFlush);
      if (sealState && pendingLogSalt) {
        this._recordSealLog(sealState.logs, pendingSeq, pendingLogSalt, pendingFirstLsn, 0n);
        sealState.activeLogSeq = pendingSeq; sealState.activeLogSalt = pendingLogSalt.slice(); sealState.activeLogOffset = 100n;
        wipeAll(pendingLogSalt); pendingLogSalt = null;
      }
    } catch (err) {
      wipeAll(pendingLogSalt); session.closeHandles();
      if (requireWritable) throw err;
      await switchToRoFallback(); return { fallbackRo: true };
    }
    try {
      execOk(bridge, OP.MANIFEST_PUBLISHED, [newGen]);
      await session.pinFile('manifest.0', false); await session.pinFile('manifest.1', false); await session.setActiveLog(newLogName, false);
      if (Array.isArray(newlyObsolete)) await this._deleteObsoleteFiles(session, newLogName, newlyObsolete);
      return { fallbackRo: false, session, activeLogName: newLogName, finalManifestGen: newGen };
    } catch (err) { session.closeHandles(); throw err; }
  }

  async open(options) {
    this.checkCapabilities();
    await this._ensureWebCodec(options.codecWasmBytes, options.codecWasmUrl, options.wasmUrl);
    const { name, expectedSchemaVersion = 1n, requireWritable = false, gcHeadroom = BigInt(DEFAULT_GC_HEADROOM), profile = 'core', wasmBytes, wasmUrl, openVerify, segFormat } = options;
    assertI61(expectedSchemaVersion, 'expectedSchemaVersion'); assertU60(gcHeadroom, 'gcHeadroom');
    const openVerifyCode = parseOpenVerifyOpt(openVerify), segFormatCode = parseSegFormatOpt(segFormat);
    if (options.seal && (segFormatCode === 2 || openVerifyCode === 2)) throw new AlienDBError('bad-arg', 'ADMS v2 / lazy-block open is disallowed on sealed databases');
    const expectedProfileLevel = profileLevelFromName(profile), rsv = this.admission.reserve(this._runtimeOverhead + BOOTSTRAP_ALLOWANCE);
    let openCtx = null, bridge = null, session = null, committed = false, sealBridge = null, sealKr = 0n, sealState = null;
    try {
      openCtx = await this.adapter.openPrepare(name);
      const { mode: durMode, cls: durClass } = openCtx.rec, adapterClass = this._probeDurabilityClass(durMode);
      const adapterWritable = !openCtx.quarantined && (durMode === DUR_MODE_NONE || adapterClass >= durClass);
      if (openCtx.isUnstable && !adapterWritable) throw new AlienDBError('durability-unavailable', 'unstable edition cannot be opened read-only or under quarantine');
      let selSlot0 = openCtx.slot0Bytes, selSlot1 = openCtx.slot1Bytes;
      if (!options.seal) {
        if (isSealedManifestSlotBytes(selSlot0) || isSealedManifestSlotBytes(selSlot1)) throw new AlienDBError('unsupported-profile', 'cannot open sealed ADME v1 database without seal key');
      } else {
        sealBridge = await this._resolveSealBridge(options.sealWasmBytes, options.sealWasmUrl); sealKr = sealBridge.openKeyring(options.seal);
        const picked = sealBridge.selectAndOpenManifest(sealKr, options.seal.minGeneration ?? 0n, selSlot0, selSlot1);
        sealState = { bridge: sealBridge, kr: sealKr, cutLsn: picked.cutLsn, durableFrontier: picked.durableFrontier, logs: picked.logs, activeLogSeq: 0n, activeLogSalt: new Uint8Array(24), activeLogOffset: 100n };
        selSlot0 = picked.selectedSlot === 0 ? picked.unsealedSlot : new Uint8Array(0); selSlot1 = picked.selectedSlot === 1 ? picked.unsealedSlot : new Uint8Array(0);
      }
      const mod = await this._resolveWasmModule(profile, wasmBytes, wasmUrl);
      bridge = this._createBridgeForProfile(mod, expectedProfileLevel);
      const selBody = execOk(bridge, OP.OPEN_SELECT, [selSlot0, selSlot1]), [, , selModeBg, selClsBg, heapBudget] = selBody[0];
      if (Number(selModeBg) !== durMode || Number(selClsBg) !== durClass || heapBudget !== openCtx.rec.heapBudget) throw new AlienDBError('database-corrupt', 'manifest slot disagrees with .created/.stable');
      rsv.addBytes(Number(heapBudget));
      const freeBytes = await this.adapter.sampleFreeSpace(true); let incarnation = this._nextIncarnation++;
      const commonOpts = { expectedSchemaVersion, adapterClass: durMode === DUR_MODE_NONE ? DUR_CLASS_NONE : adapterClass, freeBytes, gcHeadroom, selSlot0, selSlot1, sealState, searchDefs: options?.searchDefs ?? null, openVerifyCode, segFormatCode };
      const openOut = await this._continueOpenFromSelected(bridge, openCtx, selBody, { ...commonOpts, requireWritable: Boolean(requireWritable || openCtx.isUnstable), adapterWritable, incarnation });
      const [writable, degraded, , , , , , needFence] = openOut.endBody;
      let finalReadOnly = !writable, finalDegraded = Boolean(degraded), activeLogName = `log-${openOut.activeLogSeq}.adml`, finalLsn = openOut.finalLsn, finalManifestGen = openOut.selGen;
      const switchToRoFallback = async () => {
        if (session) session.closeHandles();
        bridge.dispose();
        const fb = await this._fallbackOpenReadOnly(mod, expectedProfileLevel, openCtx, commonOpts);
        bridge = fb.bridge; incarnation = fb.incarnation; finalReadOnly = true; finalDegraded = true;
        finalLsn = fb.roOut.finalLsn; finalManifestGen = fb.roOut.selGen; activeLogName = `log-${fb.roOut.activeLogSeq}.adml`;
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
        dbId, incarnation, name, profile, durMode, durClass, heapBudget, readOnly: finalReadOnly, durabilityDegraded: finalDegraded,
        manifestGeneration: finalManifestGen, persisted: this._persisted, bridge, session, reservation: rsv, activeLogName,
        nextCkptId: (openOut.maxCkptId ?? 0n) + 1n, hasMoreObsolete: Boolean(openOut.hasMoreObsolete),
        logLedger: new Map([[activeLogName, { appendedLsn: finalLsn, flushedLsn: finalLsn }]]), inFlightStorageOps: new Set(),
        pendingQueue: [], pendingHead: 0, pendingCancelTokens: new Map(), running: false, subscriptions: new Map(), trapped: false, draining: false, drainPromise: null,
        closing: false, closePromise: null, closed: false, sealed: Boolean(sealState), sealBridge: sealState?.bridge ?? null,
        sealKr: sealState?.kr ?? 0n, sealLogs: sealState?.logs ?? [], activeLogSeq: sealState ? sealState.activeLogSeq : (parseLogSeq(activeLogName) ?? 0n),
        activeLogSalt: sealState?.activeLogSalt ?? new Uint8Array(0), activeLogOffset: sealState?.activeLogOffset ?? 0n,
      };
      session.onLogFlushed = (fn) => { const l = dbRec.logLedger.get(fn); if (l && l.appendedLsn > l.flushedLsn) l.flushedLsn = l.appendedLsn; };
      this._openDbs.set(dbId, dbRec);
      if (!finalReadOnly && Boolean(needFence)) {
        try { await this.maintainCheckpoint(dbId); finalManifestGen = dbRec.manifestGeneration; } catch (e) { this._openDbs.delete(dbId); throw e; }
      }
      committed = true;
      return { dbId, name, profile, readOnly: finalReadOnly, durabilityDegraded: finalDegraded, manifestGeneration: finalManifestGen, persisted: this._persisted };
    } finally {
      if (!committed) {
        if (sealState) { wipeAll(sealState.activeLogSalt); for (const e of sealState.logs) wipeAll(e.salt); }
        if (sealBridge) { if (sealKr >= 1n) sealBridge.closeKeyring(sealKr); sealBridge.dispose(); }
        if (session) await session.close(); else if (openCtx) await openCtx.release();
        if (bridge) bridge.dispose();
        rsv.release();
      }
    }
  }

  async _loadOpenSegment(bridge, edDir, seg, sealState) {
    const segName = seg[1], expLen = Number(seg[2] ?? 0n);
    if (!sealState && expLen > WEB_CHUNK_BYTES) {
      const reader = await this.adapter._openChunkReader(edDir, segName);
      if (reader.kind !== 'ok') throw new AlienDBError(reader.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `chunked open failed for ${segName}`);
      try {
        if (reader.totalSize !== expLen) throw new AlienDBError('database-corrupt', `segment ${segName} size ${reader.totalSize} != manifest length ${expLen}`);
        for (let off = 0; off < expLen;) {
          const ch = reader.readAt(off, WEB_CHUNK_BYTES);
          if (!ch || !ch.length) throw new AlienDBError('persist-failed', `chunked read failed for ${segName}`);
          execOk(bridge, OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(expLen), ch, false]); off += ch.length;
        }
      } finally { reader.close(); }
      return;
    }
    const rv = await this.adapter._readFileVal(edDir, segName, sealState ? { maxBytes: WEB_MAX_SEALED_SEG_BYTES } : (expLen > 0 ? { exactBytes: expLen } : { maxBytes: WEB_CHUNK_BYTES }));
    if (rv.kind !== 'ok') throw new AlienDBError(rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `failed loading segment ${segName}`);
    if (!sealState && expLen > 0 && rv.actualSize !== expLen) throw new AlienDBError('database-corrupt', `segment ${segName} size ${rv.actualSize} != manifest length ${expLen}`);
    if (sealState && rv.actualSize > WEB_MAX_SEALED_SEG_BYTES) throw new AlienDBError('database-corrupt', `sealed segment ${segName} exceeds max size (${rv.actualSize})`);
    let segBytes = rv.bytes;
    if (sealState) {
      segBytes = sealState.bridge.openSegment(sealState.kr, sealSegKindFromName(segName), segName, segBytes);
      if (segBytes.byteLength < ADMS_MIN_BYTES || segBytes.byteLength > ADMS_MAX_FILE_BYTES || readU32LE(segBytes, 0) !== 0x534d4441 || readU32LE(segBytes, 4) !== 1) throw new AlienDBError('database-corrupt', `sealed segment ${segName} carries unsupported inner ADMS version`);
      if (segBytes.length > WEB_CHUNK_BYTES) {
        for (let off = 0, tot = segBytes.length; off < tot; off += WEB_CHUNK_BYTES) execOk(bridge, OP.LOAD_CHUNK, [segName, BigInt(off), BigInt(tot), segBytes.subarray(off, Math.min(off + WEB_CHUNK_BYTES, tot)), false]);
        return;
      }
    }
    execOk(bridge, OP.LOAD, [0n, segName, segBytes, false]);
  }

  async _continueOpenFromSelected(bridge, openCtx, selBody, opts) {
    const { expectedSchemaVersion, requireWritable, adapterWritable, adapterClass, freeBytes, gcHeadroom, incarnation, sealState = null, searchDefs = null, openVerifyCode = 0, segFormatCode = 0 } = opts;
    const [hdr, , activeLogSeq, , segs, logs] = selBody, [, selGen, durModeBg, durClassBg, heapBudget] = hdr;
    const openBeginArgs = [expectedSchemaVersion, Boolean(requireWritable), Boolean(adapterWritable), BigInt(adapterClass), freeBytes, gcHeadroom, incarnation];
    if (openVerifyCode !== 0 || segFormatCode !== 0) openBeginArgs.push(BigInt(openVerifyCode), BigInt(segFormatCode));
    const beginBody = execOk(bridge, OP.OPEN_BEGIN, openBeginArgs), engineFiles = [];
    for await (const [fname] of openCtx.ed.edDir.entries()) if (isEngineFileName(fname)) engineFiles.push(fname);
    let [maxLogSeq, maxCkptId, , , suspects, hasMoreObsolete] = execOk(bridge, OP.INSPECT, [engineFiles, [], 64n]);
    while (Array.isArray(suspects) && suspects.length > 0) {
      const samples = [];
      for (const sname of suspects) {
        const seq = parseLogSeq(sname);
        if (seq === null) throw new AlienDBError('database-corrupt', `invalid suspect log filename ${sname}`);
        const rv = await this.adapter._readFileVal(openCtx.ed.edDir, sname);
        if (rv.kind !== 'ok') throw new AlienDBError('persist-failed', `cannot read suspect log ${sname}`);
        let raw = rv.bytes;
        if (sealState && raw.byteLength >= 100 && sealState.bridge.isSealedMagic(raw)) try { raw = sealState.bridge.checkHigherUnlistedLog(sealState.kr, seq, raw); } catch {}
        samples.push([seq, raw]);
      }
      [maxLogSeq, maxCkptId, , , suspects, hasMoreObsolete] = execOk(bridge, OP.INSPECT, [null, samples, 64n]);
    }
    if (Array.isArray(searchDefs) && searchDefs.length > 0) {
      const mf = (f) => (Array.isArray(f) ? [BigInt(f[0]), Number(f[1])] : [BigInt(f.colIdx), Number(f.weight)]);
      execOk(bridge, OP.OPEN_DEFS, searchDefs.map((sd) => Array.isArray(sd)
        ? [BigInt(sd[0]), BigInt(sd[1]), (sd[2] || []).map(mf), Boolean(sd[3]), BigInt(sd[4]), Boolean(sd[5])]
        : [BigInt(sd.tableId ?? sd.tid), BigInt(sd.defVersion ?? sd.def_version ?? 1), (sd.fields || []).map(mf), Boolean(sd.hasRank ?? sd.rankHasCol ?? false), BigInt(sd.rankCol ?? sd.rankColIdx ?? 0), Boolean(sd.rankDesc ?? false)]));
    }
    for (const seg of segs) await this._loadOpenSegment(bridge, openCtx.ed.edDir, seg, sealState);
    for (const lg of logs) {
      const logName = lg[1], rv = await this.adapter._readFileVal(openCtx.ed.edDir, logName);
      if (rv.kind !== 'ok') throw new AlienDBError(rv.kind === 'absent' ? 'database-corrupt' : 'persist-failed', `failed loading log ${logName}`);
      let logBytes = rv.bytes;
      if (sealState) {
        const lseq = parseLogSeq(logName) ?? 0n, sidx = sealState.logs.findIndex((e) => e.seq === lseq);
        if (sidx < 0) throw new AlienDBError('database-corrupt', `missing sealed log metadata for ${logName}`);
        const entry = sealState.logs[sidx]; let reqLsn = sealState.durableFrontier, endLsn = -1n, endRec = false;
        if (sidx + 1 < sealState.logs.length) { const w = sealState.logs[sidx + 1].firstLsn > 0n ? sealState.logs[sidx + 1].firstLsn - 1n : 0n; reqLsn = endLsn = w; endRec = entry.replayEndLsn === w && w > 0n; }
        else if (entry.replayEndLsn > 0n) { endLsn = entry.replayEndLsn; endRec = true; }
        logBytes = sealState.bridge.unsealLog(sealState.kr, lseq, entry.salt, entry.firstLsn, sealState.cutLsn, reqLsn, endLsn, endRec, 1000000, logBytes);
      }
      execOk(bridge, OP.LOAD, [1n, logName, logBytes, false]);
    }
    const [finalLsn] = execOk(bridge, OP.LOAD, [0n, '', new Uint8Array(0), true]);
    return { durMode: Number(durModeBg), durClass: Number(durClassBg), heapBudget, selGen, activeLogSeq, maxCkptId, finalLsn, beginBody, endBody: execOk(bridge, OP.OPEN_END, [maxLogSeq + 1n, this._randomBytes(8)]), hasMoreObsolete: Boolean(hasMoreObsolete) };
  }

  _isTrapError(db, err) { return (err instanceof AlienDBError && Boolean(err.details?.trapped)) || Boolean(db?.bridge?.trapped) || Boolean(db?.sealBridge?.trapped); }

  async _deleteObsoleteFiles(session, activeLogName, files) {
    let deletedBytes = 0n;
    if (!Array.isArray(files)) return deletedBytes;
    for (const obs of files) {
      if (isProtectedDbFile(obs, activeLogName)) continue;
      let fsz = 0n;
      try { const sv = await this.adapter._statFileVal(session.edDir, obs); if (sv.kind === 'size') fsz = BigInt(sv.size); } catch {}
      try { await session.deleteFile(obs); deletedBytes += fsz; } catch {}
    }
    return deletedBytes;
  }

  _emitDurabilityLost(db, logName, fromLsn, toLsn) {
    const ledger = db.logLedger.get(logName), prev = ledger?.lostReportedLsn ?? 0n, effFrom = prev >= fromLsn ? prev + 1n : fromLsn;
    if (effFrom > toLsn) return;
    if (ledger) ledger.lostReportedLsn = toLsn;
    const ev = { type: 'durability-lost', logName, fromLsn: effFrom, toLsn };
    for (const sub of db.subscriptions.values()) try { sub.emit(ev); } catch {}
  }

  // Per-DB Serial Queue, Incarnation Fencing & Section 9 Trap Drain
  trackStorageOp(dbId, promise) {
    const db = this._openDbs.get(dbId); if (!db) return promise;
    db.inFlightStorageOps.add(promise); const rm = () => db.inFlightStorageOps.delete(promise); promise.then(rm, rm); return promise;
  }
  deliverStorageReport(dbId, capInc, op, body) {
    const db = this._openDbs.get(dbId);
    if (!db || db.incarnation !== capInc || db.trapped || db.closed || !db.bridge) { this._droppedLateReports++; return null; }
    return this._execEngine(db, op, body);
  }
  _tryDeliver(db, dbId, capInc, op, body) { try { return this.deliverStorageReport(dbId, capInc, op, body); } catch (e) { if (this._isTrapError(db, e)) throw e; return null; } }

  _enqueue(dbId, taskFn, { allowClosing = false, cancelToken = null } = {}) {
    const db = this._openDbs.get(dbId);
    if (!db) return Promise.reject(new AlienDBError('handle-poisoned', `database handle ${dbId} is closed or invalid`));
    if (db.trapped || db.draining || db.closed || (!allowClosing && db.closing)) return Promise.reject(new AlienDBError('handle-poisoned', 'database handle is closing, poisoned, or closed'));
    return new Promise((resolve, reject) => {
      const item = { taskFn, resolve, reject, cancelToken, cancelled: false };
      db.pendingQueue.push(item);
      if (cancelToken != null) { let s = db.pendingCancelTokens.get(cancelToken); if (!s) { s = new Set(); db.pendingCancelTokens.set(cancelToken, s); } s.add(item); }
      if (!db.running) this._pumpQueue(db);
    });
  }

  cancelCheckpoint(dbId, cancelToken) {
    if (cancelToken == null) return false;
    const db = this._openDbs.get(dbId); if (!db) return false;
    if (db.activeCancelToken === cancelToken) { db.activeCancelObserved = true; return true; }
    const s = db.pendingCancelTokens.get(cancelToken);
    if (!s || s.size === 0) return false;
    for (const it of s) it.cancelled = true;
    db.pendingCancelTokens.delete(cancelToken);
    return true;
  }

  _dequeuePending(db) {
    const item = db.pendingQueue[db.pendingHead++]; db.pendingQueue[db.pendingHead - 1] = undefined;
    if (item.cancelToken != null) { const s = db.pendingCancelTokens.get(item.cancelToken); if (s) { s.delete(item); if (s.size === 0) db.pendingCancelTokens.delete(item.cancelToken); } }
    if (db.pendingHead === db.pendingQueue.length) { db.pendingQueue.length = 0; db.pendingHead = 0; }
    else if (db.pendingHead >= 64 && db.pendingHead * 2 >= db.pendingQueue.length) { db.pendingQueue = db.pendingQueue.slice(db.pendingHead); db.pendingHead = 0; }
    return item;
  }

  async _pumpQueue(db) {
    db.running = true;
    while (db.pendingHead < db.pendingQueue.length && !db.trapped && !db.closed) {
      const item = this._dequeuePending(db);
      if (item.cancelled) { item.reject(new AlienDBError('aborted', 'queued checkpoint cancelled before starting')); continue; }
      db.activeCancelToken = item.cancelToken ?? null; db.activeCancelObserved = false;
      try { item.resolve(await item.taskFn(db)); } catch (err) {
        item.reject(err); if (err instanceof AlienDBError && err.details?.trapped) { this._startTrapDrain(db); break; }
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

  async _flushPendingLogs(db, { allowDuringDrain = false, recordErr = false } = {}) {
    let firstErr = null;
    for (const [logName, ledger] of db.logLedger.entries()) {
      if (ledger.appendedLsn <= ledger.flushedLsn) continue;
      const fromLsn = ledger.flushedLsn + 1n, toLsn = ledger.appendedLsn;
      try { await db.session.flushFile(logName, allowDuringDrain ? { allowDuringDrain: true } : undefined); ledger.flushedLsn = toLsn; }
      catch (err) {
        this._emitDurabilityLost(db, logName, fromLsn, toLsn);
        if (recordErr && !firstErr) firstErr = new AlienDBError('durability-lost', `close flush failed for ${logName} (LSNs ${fromLsn}..${toLsn}): ${err?.message || err}`, { details: { logName, fromLsn, toLsn } });
      }
    }
    return firstErr;
  }

  async _teardownDb(db, endReason, closeHandlesFirst = false) {
    db.closed = true;
    if (endReason) { for (const sub of db.subscriptions.values()) try { sub.end(endReason); } catch {} db.subscriptions.clear(); }
    this._teardownSeal(db);
    if (closeHandlesFirst && db.session) db.session.closeHandles();
    if (db.bridge) { db.bridge.dispose(); db.bridge = null; }
    if (db.session) await db.session.close();
    this._openDbs.delete(db.dbId); db.reservation.release();
  }

  _startTrapDrain(db) {
    if (db.drainPromise) return db.drainPromise;
    db.trapped = true; db.draining = true;
    while (db.pendingHead < db.pendingQueue.length) this._dequeuePending(db).reject(new AlienDBError('unknown-outcome', 'database engine trapped; operation outcome unknown'));
    db.pendingCancelTokens.clear();
    db.drainPromise = (async () => {
      try {
        if (db.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(db.inFlightStorageOps));
        if (db.durMode !== DUR_MODE_NONE) await this._flushPendingLogs(db, { allowDuringDrain: true });
        for (const sub of db.subscriptions.values()) try { sub.end('trapped'); } catch {}
        db.subscriptions.clear();
      } finally { await this._teardownDb(db, null, true); }
    })();
    return db.drainPromise;
  }
  async awaitDrain(dbId) { const db = this._openDbs.get(dbId); if (db?.drainPromise) await db.drainPromise; }
  getDbInternalForTest(dbId) { return this._openDbs.get(dbId) ?? null; }

  // Data, Query, Search, Vector, Live Subscription & Maintenance Operations
  async newId(dbId) { return await this._enqueue(dbId, async (db) => this._execEngine(db, OP.NEW_ID, [this._randomBytes(8)])[0]); }

  async _flushLogAndReport(db, dbId, capInc, logName, ledger, targetLsn, requireBody) {
    const prevFlushed = ledger ? ledger.flushedLsn : 0n, lostTo = ledger ? ledger.appendedLsn : targetLsn;
    try { await this.trackStorageOp(dbId, db.session.flushFile(logName)); } catch (err) {
      this.deliverStorageReport(dbId, capInc, OP.PERSIST_FAILED, null);
      if (ledger && prevFlushed < lostTo) this._emitDurabilityLost(db, logName, prevFlushed + 1n, lostTo);
      throw err;
    }
    const pubBody = this.deliverStorageReport(dbId, capInc, OP.FLUSHED, [targetLsn]);
    if (requireBody && !pubBody) throw new AlienDBError('unknown-outcome', 'handle retired before flush publication');
    if (pubBody && ledger && targetLsn > ledger.flushedLsn) ledger.flushedLsn = targetLsn;
    return pubBody;
  }

  async _pumpStagedFrame(db, dbId, capInc, stageLsn, frameBytes, flushBeforePublish, explicitFlush = false) {
    const logName = db.activeLogName;
    try {
      const bytesToAppend = db.sealed ? this._sealFrameBytes(db, frameBytes, stageLsn) : frameBytes;
      await this.trackStorageOp(dbId, db.session.appendLog(logName, bytesToAppend));
      if (db.sealed) db.activeLogOffset += BigInt(bytesToAppend.byteLength);
      const ledger = db.logLedger.get(logName) ?? { appendedLsn: 0n, flushedLsn: 0n };
      if (stageLsn > ledger.appendedLsn) ledger.appendedLsn = stageLsn;
      db.logLedger.set(logName, ledger);
    } catch (err) {
      this.deliverStorageReport(dbId, capInc, OP.PERSIST_FAILED, null);
      const ledger = db.logLedger.get(logName);
      if (db.durMode !== DUR_MODE_NONE && ledger && ledger.flushedLsn < ledger.appendedLsn) this._emitDurabilityLost(db, logName, ledger.flushedLsn + 1n, ledger.appendedLsn);
      throw err;
    }
    let pubBody = this.deliverStorageReport(dbId, capInc, OP.PERSISTED, [stageLsn]);
    if (!pubBody) throw new AlienDBError('unknown-outcome', 'handle retired before publication');
    if (db.durMode !== DUR_MODE_NONE && (db.durMode === DUR_MODE_FULL || Boolean(flushBeforePublish) || explicitFlush === true)) {
      pubBody = await this._flushLogAndReport(db, dbId, capInc, logName, db.logLedger.get(logName), stageLsn, true);
    }
    await this._notifyDirtySubscriptions(db, pubBody[2]);
    return pubBody;
  }
  async _maybePumpStage(db, dbId, lsn, frameBytes, flush) { if (lsn > 0n && frameBytes && frameBytes.length > 0) await this._pumpStagedFrame(db, dbId, db.incarnation, lsn, frameBytes, flush); }

  async write(dbId, ops, options = {}) {
    const encodedOps = ops.map(encodeWriteOp), ptMs = options.physicalTimeMs !== undefined ? assertU60(options.physicalTimeMs, 'physicalTimeMs') : 0n, explicitFlush = Boolean(options?.flush);
    return await this._enqueue(dbId, async (db) => {
      const freeBytes = await this.adapter.sampleFreeSpace(false);
      const [lsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.WRITE, ptMs > 0n ? [encodedOps, freeBytes, ptMs] : [encodedOps, freeBytes]);
      const [publishedLsn, durableFrontier, dirtyIds] = await this._pumpStagedFrame(db, dbId, db.incarnation, lsn, frameBytes, flushBeforePublish, explicitFlush);
      return { lsn, publishedLsn, durableFrontier, dirtySubscriptionIds: dirtyIds };
    });
  }

  async _flushActiveLog(db, dbId, capInc) {
    if (db.durMode === DUR_MODE_NONE) return 0n;
    const logName = db.activeLogName, ledger = db.logLedger.get(logName);
    if (!ledger || ledger.appendedLsn <= ledger.flushedLsn) return ledger ? ledger.flushedLsn : 0n;
    const pubBody = await this._flushLogAndReport(db, dbId, capInc, logName, ledger, ledger.appendedLsn, false);
    if (pubBody) await this._notifyDirtySubscriptions(db, pubBody[2]);
    return ledger.flushedLsn;
  }
  async flush(dbId) { return await this._enqueue(dbId, async (db) => ({ flushedLsn: await this._flushActiveLog(db, dbId, db.incarnation) })); }
  async get(dbId, tableId, pk) {
    const tid = assertI61(tableId, 'tableId'), pk61 = assertI61(pk, 'pk');
    return await this._enqueue(dbId, async (db) => { const [found, rowMv] = this._execEngine(db, OP.GET, [tid, pk61]); return !found || rowMv === null ? null : { pk: rowMv[0], values: rowMv[1] }; });
  }
  async query(dbId, spec) { const qmv = encodeQuerySpec(spec); return await this._enqueue(dbId, async (db) => decodeQueryBody(this._execEngine(db, OP.QUERY, qmv))); }
  async search(dbId, req) {
    const tid = assertI61(req.tableId, 'search.tableId'), k = assertI61(req.k, 'search.k'), allPrefix = Boolean(req.allPrefix), unrankedOnly = Boolean(req.unrankedOnly);
    return await this._enqueue(dbId, async (db) => {
      const [handleId, lsn, hitsOrPks, cacheHit, indexGen] = this._execEngine(db, OP.SEARCH, [tid, req.query, k, allPrefix, unrankedOnly]);
      return unrankedOnly ? { handleId, lsn, hits: [], pks: hitsOrPks, cacheHit, indexGen } : { handleId, lsn, hits: hitsOrPks.map((h) => ({ pk: h[0], score: h[1] })), cacheHit, indexGen };
    });
  }
  async vectorSearch(dbId, req) {
    const sid = assertI61(req.structId, 'vectorSearch.structId'), k = assertI61(req.k, 'vectorSearch.k'), ef = assertI61(req.efSearch ?? 64n, 'vectorSearch.efSearch');
    const allowedPks = req.allowedPks ? req.allowedPks.map((p) => assertI61(p, 'allowedPk')) : null, bm25Pks = req.bm25Pks ? req.bm25Pks.map((p) => assertI61(p, 'bm25Pk')) : null;
    return await this._enqueue(dbId, async (db) => this._execEngine(db, OP.VECTOR_SEARCH, [sid, req.vector, k, ef, Boolean(req.exact), allowedPks, bm25Pks, req.rrfK ?? 60.0])[0].map((h) => ({ pk: h[0], score: h[1] })));
  }
  async maintain(dbId, args) {
    const snapshot = cloneMvSnapshot(args);
    if (Array.isArray(snapshot) && snapshot.length > 0 && [1n, 2n, 30n, 1, 2, 30].includes(snapshot[0])) throw new AlienDBError('bad-arg', 'raw checkpoint/rotate/set-seg-format maintain actions are disallowed; use dedicated SDK methods');
    return await this._enqueue(dbId, async (db) => this._execEngine(db, OP.MAINTAIN, snapshot));
  }
  async setSegFormat(dbId, fmt) {
    const numFmt = fmt === 1 || fmt === 1n ? 1 : (fmt === 2 || fmt === 2n ? 2 : 0);
    if (numFmt !== 1 && numFmt !== 2) throw new AlienDBError('bad-arg', `invalid segFormat: ${String(fmt)}`);
    return await this._enqueue(dbId, async (db) => {
      if (db.sealed && numFmt === 2) throw new AlienDBError('bad-arg', 'ADMS v2 is disallowed on sealed databases');
      this._execEngine(db, OP.MAINTAIN, [30n, BigInt(numFmt), await this.adapter.sampleFreeSpace(true)]); return { segFormat: numFmt };
    });
  }

  async _verifyUnsealedCkptReadback(session, segName, expLen, expCrc, expKind = 2, expFmt = 1) {
    const bad = (m) => { throw new AlienDBError('database-corrupt', `checkpoint readback ${m} for ${segName}`); };
    const sh = (await session._acquireHandle(segName, false)).handle;
    if (sh.getSize() !== expLen || expLen < ADMS_MIN_BYTES || expLen > ADMS_V2_MAX_FILE_BYTES) bad('size mismatch');
    const readExact = (off, len) => { const b = new Uint8Array(len); if (sh.read(b, { at: off }) !== len) bad(`short read at ${off}`); return b; };
    const hdr = readExact(0, 80);
    if (readU32LE(hdr, 0) !== 0x534d4441 || hdr[8] !== expKind || hdr[9] || hdr[10] || hdr[11]) bad('bad ADMS header');
    const ver = readU32LE(hdr, 4), payLen = Number(readU64LE(hdr, 64));
    if (ver !== expFmt || !Number.isSafeInteger(payLen) || payLen < 0 || payLen > 67108864 || (expKind === 2 && payLen < 24)) bad('bad version/payload length');
    const chunkBuf = new Uint8Array(65536);
    if (ver === 1) {
      if (expLen !== 84 + payLen || expLen > ADMS_MAX_FILE_BYTES) bad('v1 length mismatch');
      let running = crc32cUpdate(0, hdr, 0, 80);
      for (let off = 0; off < payLen;) {
        const want = Math.min(65536, payLen - off), view = chunkBuf.subarray(0, want);
        if (sh.read(view, { at: 80 + off }) !== want) bad('short chunk');
        running = crc32cUpdate(running, view, 0, want); off += want;
      }
      if (running !== readU32LE(readExact(80 + payLen, 4), 0) || running !== (expCrc >>> 0)) bad('v1 3-way CRC mismatch');
    } else if (ver === 2 && expKind === 2) {
      const nb = payLen === 0 ? 0 : ((payLen + 65535) >>> 16), ftLen = 20 + 4 * nb;
      if (expLen !== ADMS_V2_MIN_BYTES + payLen + 4 * nb || expLen > ADMS_V2_MAX_FILE_BYTES) bad('v2 length mismatch');
      const footer = readExact(80 + payLen, ftLen);
      if (readU32LE(footer, 0) !== 0x424d4441 || readU32LE(footer, 4) !== 65536 || readU32LE(footer, 8) !== nb || readU32LE(footer, 12) !== 0) bad('bad ADMB footer');
      const metaCrc = crc32cUpdate(crc32cUpdate(0, hdr, 0, 80), footer, 0, ftLen - 4);
      if (metaCrc !== readU32LE(footer, ftLen - 4) || metaCrc !== (expCrc >>> 0)) bad('v2 3-way meta CRC mismatch');
      for (let b = 0; b < nb; b++) {
        const blen = Math.min(65536, payLen - b * 65536), view = chunkBuf.subarray(0, blen);
        if (sh.read(view, { at: 80 + b * 65536 }) !== blen) bad(`short block ${b}`);
        if (crc32c(view, 0, blen) !== readU32LE(footer, 16 + b * 4)) bad(`block ${b} CRC mismatch`);
      }
    } else bad(`unknown ADMS version ${ver}`);
    if (expKind === 2 && !verifyAdrsFullStructSh(sh, payLen, chunkBuf)) bad('bad ADRS directory/PK/offset structure');
    if (sh.read(new Uint8Array(1), { at: expLen }) !== 0) bad('trailing bytes past EOF');
  }

  async _abandonCheckpoint(db, dbId, capInc, segName, regSegName) {
    this._tryDeliver(db, dbId, capInc, OP.MAINTAIN, [3n]);
    const reclaimed = await this._deleteObsoleteFiles(db.session, db.activeLogName, [segName, regSegName].filter(Boolean));
    this._tryDeliver(db, dbId, capInc, OP.MAINTAIN, [4n, reclaimed]);
  }

  async _streamCkptChunks(db, name, label, maxBytes, onChunk) {
    let off = 0, expTot = -1, done = false;
    while (!done) {
      await yieldTick();
      if (db.activeCancelObserved) throw new AlienDBError('aborted', `checkpoint cancelled during ${label} streaming`);
      const [chBytes, totLenBg, chDone] = this._execEngine(db, OP.CHECKPOINT_READ_CHUNK, [name, BigInt(off), BigInt(WEB_CHUNK_BYTES)]), totLen = Number(totLenBg);
      if (!Number.isSafeInteger(totLen) || totLen <= 0 || totLen > maxBytes) throw new AlienDBError('protocol-error', `invalid streamed ${label} total length ${totLen}`);
      if (expTot < 0) expTot = totLen; else if (totLen !== expTot) throw new AlienDBError('protocol-error', `streamed ${label} total length changed`);
      done = Boolean(chDone);
      if (!chBytes.length && !done) throw new AlienDBError('protocol-error', `zero-length non-final chunk for ${name}`);
      if (chBytes.length > 0) { if (off + chBytes.length > expTot) throw new AlienDBError('protocol-error', `streamed ${label} exceeded total length`); await onChunk(chBytes, off, expTot); off += chBytes.length; }
    }
    if (expTot <= 0 || off !== expTot) throw new AlienDBError('protocol-error', `truncated streamed ${label} (${off} !== ${expTot})`);
  }

  async _writeAndVerifySealedSeg(db, dbId, name, ctBytes, kind, meta, doFlush) {
    await this.trackStorageOp(dbId, db.session.writeFile(name, ctBytes, { truncate: true }));
    if (doFlush) await this.trackStorageOp(dbId, db.session.flushFile(name));
    if (typeof this._ckptPostFlushHook === 'function') await this._ckptPostFlushHook(db.session, name, true);
    const ctBack = await db.session.readFile(name);
    if (ctBack.byteLength !== ctBytes.byteLength) throw new AlienDBError('database-corrupt', `sealed checkpoint readback size mismatch for ${name}`);
    if (!verifySealedInnerV1(db.sealBridge.openSegment(db.sealKr, kind, name, ctBack), meta.length, meta.crc32c, kind === 3 ? 3 : 2)) {
      throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 readback mismatch for ${name}`);
    }
  }

  async _writeCkptSegments(db, dbId, segName, segBytes, expSegMeta, regSegName, regSegBytes, expRegMeta, manifestBytes, pendingRowFmt, doFlush) {
    const hasReg = Boolean(expRegMeta);
    if (db.sealed) {
      const readPlain = async (name, inline, label) => {
        if (inline.length > 0) return inline;
        let buf = null; await this._streamCkptChunks(db, name, label, ADMS_MAX_FILE_BYTES, (ch, off, tot) => { if (!buf) buf = new Uint8Array(tot); buf.set(ch, off); }); return buf;
      };
      const plainSeg = await readPlain(segName, segBytes, 'segment');
      if (!verifySealedInnerV1(plainSeg, expSegMeta.length, expSegMeta.crc32c, 2)) throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADMS v1 mismatch for ${segName}`);
      const plainReg = hasReg ? await readPlain(regSegName, regSegBytes, 'register') : null;
      if (hasReg && !verifySealedInnerV1(plainReg, expRegMeta.length, expRegMeta.crc32c, 3)) throw new AlienDBError('database-corrupt', `sealed checkpoint inner ADRG v1 mismatch for ${regSegName}`);
      const sKind = sealSegKindFromAdms(plainSeg, sealSegKindFromName(segName)), rKind = hasReg ? sealSegKindFromAdms(plainReg, sealSegKindFromName(regSegName)) : 3;
      let segCt, regCt = null, manToWrite, sS = null, rS = null, mS = null;
      try {
        sS = this._randomNonZeroSalt24(); segCt = db.sealBridge.sealSegment(db.sealKr, sKind, segName, sS, plainSeg, 65536);
        if (hasReg) { rS = this._randomNonZeroSalt24(); regCt = db.sealBridge.sealSegment(db.sealKr, rKind, regSegName, rS, plainReg, 65536); }
        mS = this._randomNonZeroSalt24(); manToWrite = db.sealBridge.sealManifest(db.sealKr, manifestBytes, mS, db.sealLogs);
      } finally { wipeAll(sS, rS, mS); }
      await this._writeAndVerifySealedSeg(db, dbId, segName, segCt, sKind, expSegMeta, doFlush);
      if (hasReg) await this._writeAndVerifySealedSeg(db, dbId, regSegName, regCt, rKind, expRegMeta, doFlush);
      return manToWrite;
    }
    const writeUnsealed = async (name, inline, label, meta, kind, fmt) => {
      if (inline.length > 0) await this.trackStorageOp(dbId, db.session.writeFile(name, inline, { truncate: true }));
      else await this._streamCkptChunks(db, name, label, ADMS_V2_MAX_FILE_BYTES, (ch, off) => this.trackStorageOp(dbId, db.session.writeFileChunk(name, off, ch)));
      if (doFlush) await this.trackStorageOp(dbId, db.session.flushFile(name));
      if (typeof this._ckptPostFlushHook === 'function') await this._ckptPostFlushHook(db.session, name, false);
      await this._verifyUnsealedCkptReadback(db.session, name, meta.length, meta.crc32c, kind, fmt);
    };
    await writeUnsealed(segName, segBytes, 'segment', expSegMeta, 2, pendingRowFmt);
    if (hasReg) await writeUnsealed(regSegName, regSegBytes, 'register', expRegMeta, 3, 1);
    return manifestBytes;
  }

  async maintainCheckpoint(dbId, { cancelToken = null } = {}) {
    return await this._enqueue(dbId, async (db) => {
      const capInc = db.incarnation, doFlush = db.durMode !== DUR_MODE_NONE;
      if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before start');
      if (doFlush) await this._flushActiveLog(db, dbId, capInc);
      if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before engine start');
      const freeBytes = await this.adapter.sampleFreeSpace(false), ckptId = db.nextCkptId ?? 1n;
      const [segName, segBytes, targetSlotBg, manifestGen, manifestBytes, regSegName, regSegBytes] = this._execEngine(db, OP.MAINTAIN, [1n, ckptId, freeBytes]);
      db.nextCkptId = ckptId + 1n;
      const hasReg = typeof regSegName === 'string' && regSegName.length > 0, regOpt = hasReg ? regSegName : null;
      const expSegMeta = findManifestSegMeta(manifestBytes, segName), expRegMeta = hasReg ? findManifestSegMeta(manifestBytes, regSegName) : null;
      if (!expSegMeta || (hasReg && !expRegMeta)) { await this._abandonCheckpoint(db, dbId, capInc, segName, regOpt); throw new AlienDBError('protocol-error', `manifest missing SegEntry metadata for ${segName}`); }
      let manToWrite, writtenBody;
      try {
        manToWrite = await this._writeCkptSegments(db, dbId, segName, segBytes, expSegMeta, regSegName, regSegBytes, expRegMeta, manifestBytes, (readU16LE(manifestBytes, 18) & 1) !== 0 ? 2 : 1, doFlush);
        await yieldTick();
        if (db.activeCancelObserved) throw new AlienDBError('aborted', 'checkpoint cancelled before manifest write');
        writtenBody = this.deliverStorageReport(dbId, capInc, OP.WRITTEN, null);
      } catch (err) { if (this._isTrapError(db, err)) throw err; await this._abandonCheckpoint(db, dbId, capInc, segName, regOpt); throw err; }
      if (!writtenBody) throw new AlienDBError('unknown-outcome', 'handle retired before OP-WRITTEN');
      try { await this.trackStorageOp(dbId, db.session.writeManifestSlot(Number(targetSlotBg), manToWrite, doFlush)); }
      catch (err) { this._tryDeliver(db, dbId, capInc, OP.MANIFEST_FAILED, [manifestGen]); throw err; }
      const pubRes = this.deliverStorageReport(dbId, capInc, OP.MANIFEST_PUBLISHED, [manifestGen]);
      if (!pubRes) throw new AlienDBError('unknown-outcome', 'handle retired before OP-MANIFEST-PUBLISHED');
      const obsoleteFiles = Array.isArray(pubRes[0]) ? pubRes[0] : [], deletedBytes = await this._deleteObsoleteFiles(db.session, db.activeLogName, obsoleteFiles);
      if (obsoleteFiles.length > 0 || db.hasMoreObsolete) this._tryDeliver(db, dbId, capInc, OP.MAINTAIN, [5n, deletedBytes, Boolean(db.hasMoreObsolete)]);
      db.manifestGeneration = manifestGen;
      return { checkpointId: ckptId, manifestGen, manifestGeneration: manifestGen, segmentName: segName, registerSegmentName: regOpt, obsoleteFiles };
    }, { cancelToken });
  }

  async _syncGroupOp(dbId, op, groupId) {
    const gid61 = assertI61(groupId, 'groupId');
    return await this._enqueue(dbId, async (db) => {
      const [gid, lsn, frameBytes, flushBeforePublish] = this._execEngine(db, op, [gid61, await this.adapter.sampleFreeSpace(false)]);
      await this._maybePumpStage(db, dbId, lsn, frameBytes, flushBeforePublish);
      return { groupId: gid, lsn, flushBeforePublish: Boolean(flushBeforePublish) };
    });
  }
  async syncCreateGroup(dbId, groupId) { return await this._syncGroupOp(dbId, OP.SYNC_CREATE_GROUP, groupId); }
  async syncJoin(dbId, groupId) { return await this._syncGroupOp(dbId, OP.SYNC_JOIN, groupId); }

  _sealSyncWire(db, dir, wire) {
    if (!db.sealed || !wire || wire.byteLength === 0) return wire ?? null;
    const salt = this._randomNonZeroSalt24();
    try { return db.sealBridge.sealSync(db.sealKr, dir, salt, wire); } finally { salt.fill(0); }
  }
  async syncPass(dbId, peerId, passId, budgetRoundTrips = 16n) {
    const pid = assertI61(passId, 'passId'), bud = assertI61(budgetRoundTrips, 'budgetRoundTrips');
    return await this._enqueue(dbId, async (db) => {
      if (db.sealed) this._requireSeal(db, 'sealed sync requires active seal keyring');
      const [kind, wire, clockSkew, stageLsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.SYNC_PASS, [peerId, pid, bud]);
      await this._maybePumpStage(db, dbId, stageLsn, frameBytes, flushBeforePublish);
      return { kind, wire: this._sealSyncWire(db, 1, wire), clockSkew: Boolean(clockSkew), stageLsn };
    });
  }
  async syncStep(dbId, req) {
    const role = assertI61(req.role, 'syncStep.role');
    if (role !== 0n && role !== 1n) throw new AlienDBError('bad-argument', `syncStep.role must be 0 or 1 (got ${role})`);
    const ptMs = assertU60(req.physicalTimeMs ?? 0n, 'syncStep.physicalTimeMs'), maxRespRows = assertI61(req.maxRespRows ?? 256n, 'syncStep.maxRespRows');
    return await this._enqueue(dbId, async (db) => {
      const freeBytes = await this.adapter.sampleFreeSpace(false); let inWire = req.wire, outDir = null;
      if (db.sealed) {
        if (req.sealed === false) throw new AlienDBError('unsupported-profile', 'plaintext sync is forbidden on sealed databases');
        this._requireSeal(db, 'sealed sync requires active seal keyring');
        const inDir = req.inDirection ?? (role === 0n ? 1 : 2); outDir = req.outDirection ?? (role === 0n ? 2 : 1);
        if ((inDir !== 1 && inDir !== 2) || (outDir !== 1 && outDir !== 2)) throw new AlienDBError('unsupported-profile', 'invalid ADME v1 sync direction');
        inWire = db.sealBridge.openSync(db.sealKr, inDir, req.wire);
      } else if (req.sealed === true) throw new AlienDBError('unsupported-profile', 'sealed sync requested on unsealed database');
      const [e0, e1, clockSkew, stageLsn, frameBytes, flushBeforePublish] = this._execEngine(db, OP.SYNC_STEP, [role, req.peerId, inWire, ptMs, maxRespRows, freeBytes]);
      await this._maybePumpStage(db, dbId, stageLsn, frameBytes, flushBeforePublish);
      return role === 0n
        ? { role: 0n, responseWire: this._sealSyncWire(db, outDir, e0), changed: Boolean(e1), clockSkew: Boolean(clockSkew), stageLsn }
        : { role: 1n, kind: e0, wire: this._sealSyncWire(db, outDir, e1), clockSkew: Boolean(clockSkew), stageLsn };
    });
  }
  async syncAbort(dbId, peerId) { return await this._enqueue(dbId, async (db) => ({ remainingPasses: this._execEngine(db, OP.SYNC_ABORT, [peerId])[0] })); }
  async syncSeal(dbId, dir, rawAdmc) { return await this._enqueue(dbId, async (db) => { this._requireSeal(db); return this._sealSyncWire(db, dir, rawAdmc); }); }
  async syncOpen(dbId, expectedDir, sealedEnv) { return await this._enqueue(dbId, async (db) => { this._requireSeal(db); return db.sealBridge.openSync(db.sealKr, expectedDir, sealedEnv); }); }

  async stats(dbId) {
    return await this._enqueue(dbId, async (db) => {
      const b = this._execEngine(db, OP.STATS, null), split = b.length === 2 && Array.isArray(b[0]) && Array.isArray(b[1]);
      const s1 = split ? b[0] : b, s2 = split ? b[1] : [0n, 0n, 0n, 0n, 0n, 0n];
      return { phase: s1[0], profile: s1[1], durMode: s1[2], durClass: s1[3], readOnly: s1[4], poisoned: s1[5], publishedLsn: split ? s1[6] : 0n, durableFrontier: split ? s1[7] : 0n, cutLsn: s2[0], nextLsn: s2[1], manifestGen: s2[2], activeLogSeq: s2[3], liveBytes: s2[4], dirtySubscriptions: s2[5] };
    });
  }
  async poll(dbId) { return await this._enqueue(dbId, async (db) => { const [dirtyIds, poisoned, readOnly, rebuildFencePending] = this._execEngine(db, OP.POLL, null); return { dirtyIds, poisoned, readOnly, rebuildFencePending }; }); }

  async subscribe(dbId, spec, observer) {
    const tids = spec.targetTableIds.map((t) => assertI61(t, 'targetTableId')), sids = (spec.targetStructIds ?? []).map((s) => assertI61(s, 'targetStructId')), qmv = encodeQuerySpec(spec.query);
    return await this._enqueue(dbId, async (db) => {
      const [subId, lsn, initMv] = this._execEngine(db, OP.SUBSCRIBE, [tids, sids, qmv]), result = decodeQueryBody(initMv);
      db.subscriptions.set(subId, observer); observer.emit({ type: 'initial', subscriptionId: subId, lsn, result });
      return { subscriptionId: subId, lsn, result };
    });
  }
  async unsubscribe(dbId, subId) {
    const sid = assertI61(subId, 'subId'), db = this._openDbs.get(dbId);
    if (!db || db.closed || db.trapped) return;
    const obs = db.subscriptions.get(sid); db.subscriptions.delete(sid);
    if (obs) try { obs.end('unsubscribed'); } catch {}
    try { await this._enqueue(dbId, async (d) => this._execEngine(d, OP.UNSUBSCRIBE, [sid])); } catch {}
  }
  async _notifyDirtySubscriptions(db, dirtyIds) {
    if (!Array.isArray(dirtyIds) || !dirtyIds.length) return;
    for (const subId of dirtyIds) {
      const obs = db.subscriptions.get(subId); if (!obs) continue;
      try { const [changed, lsn, resMv] = this._execEngine(db, OP.SUBSCRIPTION_RESULT, [subId]); if (changed) obs.emit({ type: 'update', subscriptionId: subId, lsn, result: decodeQueryBody(resMv) }); }
      catch (err) { if ((err instanceof AlienDBError && err.details?.trapped) || db.bridge?.trapped) throw err; }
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
      const finish = async (d) => { if (!toreDown) { toreDown = true; if (d.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(d.inFlightStorageOps)); await this._teardownDb(d, 'closed', false); } };
      try {
        await this._enqueue(dbId, async (d) => {
          if (d.inFlightStorageOps.size > 0) await Promise.allSettled(Array.from(d.inFlightStorageOps));
          if (d.durMode !== DUR_MODE_NONE && !d.readOnly && !d.session.poisoned) closeDurabilityLostErr = await this._flushPendingLogs(d, { recordErr: true });
          try { this._execEngine(d, OP.MAINTAIN, [6n]); this._execEngine(d, OP.MAINTAIN, [7n]); } catch (err) { if (this._isTrapError(d, err)) throw err; }
          await finish(d);
        }, { allowClosing: true });
      } catch {}
      if (db.drainPromise) { await db.drainPromise; return; }
      if (db.bridge?.trapped) { await this._startTrapDrain(db); return; }
      if (!toreDown && !db.closed) await finish(db);
      if (closeDurabilityLostErr) throw closeDurabilityLostErr;
    })();
    return await db.closePromise;
  }

  attachPort(port) {
    const portId = (this._nextPortId = (this._nextPortId ?? 0) + 1), scopeTok = (t) => (t == null ? null : `${portId}:${t}`);
    const handlers = Object.assign(Object.create(null), {
      checkCapabilities: () => this.checkCapabilities(), initCodec: (a) => this.initCodec(a), create: (a) => this.create(a), open: (a) => this.open(a),
      setPersisted: (a) => { this.setPersisted(Boolean(a?.persisted)); return { persisted: this._persisted }; },
      destroy: async (a) => { await this.destroy(a.name); return true; },
      maintainCheckpoint: (a) => this.maintainCheckpoint(a.dbId, { cancelToken: scopeTok(a.cancelToken) }),
      syncPass: (a) => this.syncPass(a.dbId, a.peerId, a.passId, a.budgetRoundTrips),
      subscribe: (a) => this.subscribe(a.dbId, a.spec, { emit: (event) => port.postMessage({ type: 'stream-event', streamId: a.streamId, event }), end: (reason) => port.postMessage({ type: 'stream-end', streamId: a.streamId, reason }) }),
      unsubscribe: async (a) => { await this.unsubscribe(a.dbId, a.subId); return true; },
      close: async (a) => { await this.close(a.dbId); return true; },
    });
    for (const k of ['newId', 'flush', 'stats', 'poll']) handlers[k] = (a) => this[k](a.dbId);
    for (const [k, f] of [['query', 'spec'], ['search', 'req'], ['vectorSearch', 'req'], ['maintain', 'args'], ['setSegFormat', 'segFormat'], ['syncCreateGroup', 'groupId'], ['syncJoin', 'groupId'], ['syncStep', 'req'], ['syncAbort', 'peerId']]) {
      handlers[k] = (a) => this[k](a.dbId, a[f]);
    }
    for (const [k, f1, f2] of [['write', 'ops', 'options'], ['get', 'tableId', 'pk'], ['syncSeal', 'direction', 'rawAdmc'], ['syncOpen', 'expectedDir', 'sealedEnv']]) {
      handlers[k] = (a) => this[k](a.dbId, a[f1], a[f2]);
    }
    const onMessage = async (ev) => {
      const msg = ev.data ?? ev;
      if (!msg || typeof msg !== 'object') return;
      if (msg.type === 'cancel-checkpoint') { this.cancelCheckpoint(msg.dbId, scopeTok(msg.cancelToken)); return; }
      const { id, cmd, args } = msg;
      try {
        if (typeof cmd !== 'string' || !Object.hasOwn(handlers, cmd)) throw new AlienDBError('bad-argument', `unknown worker command: ${cmd}`);
        port.postMessage({ id, ok: true, result: await handlers[cmd](args) });
      } catch (err) {
        port.postMessage({ id, ok: false, error: { code: err instanceof AlienDBError ? err.code : 'protocol-error', message: err instanceof Error ? err.message : String(err), status: err instanceof AlienDBError ? err.status : 0 } });
      }
    };
    if (typeof port.addEventListener === 'function') { port.addEventListener('message', onMessage); if (typeof port.start === 'function') port.start(); } else port.onmessage = onMessage;
    return () => { if (typeof port.removeEventListener === 'function') port.removeEventListener('message', onMessage); else port.onmessage = null; };
  }
}

if (typeof self !== 'undefined' && typeof self.postMessage === 'function' && typeof globalThis.document === 'undefined' && typeof process === 'undefined') {
  new AlienDBWorkerHost().attachPort(self);
}

/**
 * Web OPFS Storage Adapter for AlienDB Mobile (Storage Design sections 3, 5, 6.4, 7).
 * Routes pure edition classification, destruction-gate resolution, record codecs, and filename
 * validation through compiled Pure-.aln Wasm32 (`admp_codec.mjs` / `web_codec.wasm`), keeping
 * JS strictly to browser OPFS (`FileSystemSyncAccessHandle`), Web Locks, and `storage.estimate()`.
 */

import {
  ADML_HEADER_BYTES, ADMN_SLOT_BYTES, AlienDBError, DUR_CLASS_NONE, DUR_CLASS_TERM, DUR_MODE_FULL, DUR_MODE_NONE,
  STORE_EARLY_FLUSH_CAP, STORE_HANDLE_CACHE_CAP, STORE_QUAR_CAP, U60_MAX, admdDecode, admdEncode, admfEncode,
  admkDecode, admkEncode, admtDecode, admtEncode, classifyEditionWasm, encodeDbName, isEngineFileName,
  isPostCreateEngineFile, isValidEditionDir, parseAdmnSlotHeader, resolveDestroyGateWasm,
} from './admp_codec.mjs';

export const OPFS_ROOT_DIR = 'alien-db-mobile-v1', SPACE_SAMPLE_TTL_MS = 1000, ADAPTER_RECORD_MAX_BYTES = 512;
export const ED_STATE = Object.freeze({
  DESTROYING: 'destroying', UNREADABLE_META: 'unreadable-metadata', STABLE: 'stable', UNSTABLE: 'unstable', CORRUPT: 'corrupt', GARBAGE: 'garbage',
});
const ED_STATE_BY_ID = [ED_STATE.DESTROYING, ED_STATE.UNREADABLE_META, ED_STATE.STABLE, ED_STATE.UNSTABLE, ED_STATE.CORRUPT, ED_STATE.GARBAGE];

const defaultRandomBytes = (n) => globalThis.crypto.getRandomValues(new Uint8Array(n));
const bytesToHex = (b) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
const isNotFoundErr = (e) => Boolean(e && (e.name === 'NotFoundError' || e.code === 'ENOENT'));
const isNoModAllowedErr = (e) => Boolean(e && e.name === 'NoModificationAllowedError');
const isTypeMismatchErr = (e) => Boolean(e && e.name === 'TypeMismatchError');
const closeQuiet = (h) => { try { h.close(); } catch {} };
const rmQuiet = async (dir, name) => { try { await dir.removeEntry(name); } catch {} };
async function rmEntry(dir, name, ctx, opts) {
  try { await dir.removeEntry(name, opts); } catch (err) {
    if (!isNotFoundErr(err)) throw new AlienDBError('persist-failed', `${ctx}: ${err?.message || err}`);
  }
}

export function isProtectedDbFile(fname, activeLogName = null) {
  return typeof fname !== 'string' || !fname.length || fname.startsWith('.') ||
    fname === 'manifest.0' || fname === 'manifest.1' || fname === 'genesis.adms' || Boolean(activeLogName && fname === activeLogName);
}

/** Fixed-capacity 64-entry data-quarantine registry with fail-closed overflow latch (Storage Design section 6.4). */
export class QuarantineRegistry {
  constructor(capacity = STORE_QUAR_CAP) { this._cap = capacity; this._set = new Set(); this._latched = false; }
  get count() { return this._set.size; }
  get latched() { return this._latched; }
  mark(key) { if (!this._set.has(key)) { if (this._set.size >= this._cap) this._latched = true; else this._set.add(key); } }
  has(key) { return this._latched || this._set.has(key); }
}

const strengthenGate = (a, b) => (!a ? b : !b ? a : b.cls !== a.cls ? (b.cls > a.cls ? b : a) : (b.mode > a.mode ? b : a));
const decodeMeta = (ed, nm, { destRv, creRv, stbRv, slot0Rv, slot1Rv }, skipDest = false) => ({
  destOk: !skipDest && destRv.kind === 'ok' ? admdDecode(destRv.bytes, ed, nm) : null,
  creOk: creRv.kind === 'ok' ? admkDecode(creRv.bytes, ed, nm) : null,
  stbOk: stbRv.kind === 'ok' ? admtDecode(stbRv.bytes, ed, nm) : null,
  s0: slot0Rv.kind === 'ok' ? parseAdmnSlotHeader(slot0Rv.bytes) : null,
  s1: slot1Rv.kind === 'ok' ? parseAdmnSlotHeader(slot1Rv.bytes) : null,
});

/** Pure edition classifier routed through Pure-.aln Wasm32 (`store.aln` `classify-edition`). */
export function classifyEditionValues(expEd, expName, m) {
  const { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv = null, filesLv } = m;
  const destOk = destRv.kind === 'ok' ? admdDecode(destRv.bytes, expEd, expName) : null;
  if (destOk !== null) return { state: ED_STATE.DESTROYING, destroyRec: destOk, rec: null };
  if ([destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv].some((r) => r.kind === 'unreadable') || (log1HeadRv !== null && log1HeadRv.kind === 'unreadable')) {
    return { state: ED_STATE.UNREADABLE_META, destroyRec: null, rec: null };
  }
  const { creOk, stbOk, s0, s1 } = decodeMeta(expEd, expName, m, true);
  const b = log1HeadRv !== null && log1HeadRv.kind === 'ok' ? log1HeadRv.bytes : null;
  const log1SealedEmpty = log1Stat.kind === 'size' && log1Stat.size === 100 && b !== null && b.byteLength >= 6 &&
    b[0] === 0x41 && b[1] === 0x44 && b[2] === 0x4d && b[3] === 0x45 && b[4] === 1 && b[5] === 2;
  const extraFiles = filesLv.kind === 'ok' && filesLv.files.some((f) => isPostCreateEngineFile(f));
  const flags = (creOk ? 4 : 0) | (stbOk ? 8 : 0) | (s0 ? 16 : 0) | (s1 ? 32 : 0) | (log1Stat.kind === 'size' ? 64 : 0) | (log1SealedEmpty ? 128 : 0) | (extraFiles ? 256 : 0);
  const wState = classifyEditionWasm(flags, s0 ? s0.generation : 0n, log1Stat.kind === 'size' ? BigInt(log1Stat.size) : 0n, creOk, stbOk);
  if (wState >= 0) {
    const state = ED_STATE_BY_ID[wState] || ED_STATE.CORRUPT;
    return { state, rec: state === ED_STATE.STABLE || state === ED_STATE.UNSTABLE ? creOk : null, destroyRec: null };
  }
  const evUse = s1 !== null || (s0 !== null && s0.generation >= 2n) || (log1Stat.kind === 'size' && log1Stat.size > ADML_HEADER_BYTES && !log1SealedEmpty) || extraFiles;
  if (creOk && stbOk) {
    const eq = creOk.mode === stbOk.mode && creOk.cls === stbOk.cls && creOk.heapBudget === stbOk.heapBudget;
    return eq ? { state: ED_STATE.STABLE, rec: creOk, destroyRec: null } : { state: ED_STATE.CORRUPT, rec: null, destroyRec: null };
  }
  if (creOk && !evUse) return { state: ED_STATE.UNSTABLE, rec: creOk, destroyRec: null };
  return { state: (creOk || stbOk || evUse) ? ED_STATE.CORRUPT : ED_STATE.GARBAGE, rec: null, destroyRec: null };
}

/** Pure destruction gate routed through Pure-.aln Wasm32 (`store.aln` `destroy-gate-class`). */
export function resolveDestroyGate(expEd, expName, adapterClass, strongestRootClass, m) {
  const { destRv, slot0Rv, slot1Rv } = m, { destOk, creOk, stbOk, s0, s1 } = decodeMeta(expEd, expName, m);
  const flags = (destRv.kind === 'unreadable' ? 1 : 0) | (destOk ? 2 : 0) | (creOk ? 4 : 0) | (stbOk ? 8 : 0) |
    (slot0Rv.kind === 'unreadable' ? 16 : 0) | (slot1Rv.kind === 'unreadable' ? 32 : 0) | (s0 ? 64 : 0) | (s1 ? 128 : 0);
  const wRes = resolveDestroyGateWasm(flags, adapterClass, strongestRootClass, destOk, creOk, stbOk, s0, s1);
  if (wRes !== null) return wRes;
  if (destRv.kind === 'unreadable') return { ok: false, error: 'persist-failed' };
  if (destOk) return { ok: true, mode: destOk.mode, cls: destOk.cls, alreadyDestroying: true };
  const s0Unr = slot0Rv.kind === 'unreadable', s1Unr = slot1Rv.kind === 'unreadable';
  const recG = strengthenGate(creOk, stbOk), allG = strengthenGate(strengthenGate(recG, s0), s1);
  if (!s0Unr && !s1Unr && !s0 && !s1) {
    return recG && recG.mode === DUR_MODE_NONE ? { ok: true, mode: DUR_MODE_NONE, cls: DUR_CLASS_NONE, alreadyDestroying: false } : { ok: true, mode: DUR_MODE_FULL, cls: adapterClass, alreadyDestroying: false };
  }
  const g = allG || { mode: DUR_MODE_FULL, cls: (!s0Unr && !s1Unr) ? adapterClass : strongestRootClass };
  return { ok: true, mode: g.mode, cls: g.cls, alreadyDestroying: false };
}

/** Per-open-database OPFS file handle manager (3 pinned + 16-LRU cache + 448 early-flush table). */
export class OpfsDbSession {
  constructor(adapter, { name, encName, edId, edDirHandle, lockLease, durMode, durClass, heapBudget }) {
    Object.assign(this, { _adapter: adapter, name, encName, edId, edDir: edDirHandle, _lockLease: lockLease, durMode, durClass, heapBudget });
    this._pinned = new Map(); this._cache = new Map(); this._earlyFlushed = new Set();
    this._activeLogName = null; this.onLogFlushed = null; this._poisoned = false; this._closed = false;
  }
  get poisoned() { return this._poisoned; }
  get closed() { return this._closed; }
  get openHandleCount() { return this._pinned.size + this._cache.size; }
  get cachedHandleCount() { return this._cache.size; }
  get earlyFlushCount() { return this._earlyFlushed.size; }
  get quarantineKey() { return `${this.encName}/${this.edId}`; }
  _assertLive(op) { if (this._poisoned) throw new AlienDBError('persist-failed', `cannot ${op} poisoned handle`); }

  async poisonAndQuarantine(writeRecord = true) {
    this._poisoned = true; this._adapter.quarantineRegistry.mark(this.quarantineKey);
    if (writeRecord) await this._adapter.bestEffortWriteFailed(this.edDir, this.edId, this.encName);
  }

  async _openSyncHandle(fname, create = false) {
    let fh;
    try { fh = await this.edDir.getFileHandle(fname, { create }); } catch (err) {
      if (isNotFoundErr(err)) throw new AlienDBError('not-found', `missing file ${fname}`);
      throw new AlienDBError('persist-failed', `cannot open file ${fname}: ${err?.message || err}`);
    }
    try { const sh = await fh.createSyncAccessHandle(); return { handle: sh, size: sh.getSize(), dirty: false }; } catch (err) {
      if (isNoModAllowedErr(err)) throw new AlienDBError('locked', `OPFS sync access handle locked for ${fname}`);
      throw new AlienDBError('persist-failed', `createSyncAccessHandle failed for ${fname}: ${err?.message || err}`);
    }
  }

  _recordEarlyFlush(fname) {
    if (this._earlyFlushed.has(fname)) this._earlyFlushed.delete(fname);
    else if (this._earlyFlushed.size >= STORE_EARLY_FLUSH_CAP) this._earlyFlushed.delete(this._earlyFlushed.values().next().value);
    this._earlyFlushed.add(fname);
  }

  async _flushAndCloseEnt(fname, ent, { throwIfPoisoned = false, onFlushed = null, errCtx }) {
    if (ent.dirty && this.durMode !== DUR_MODE_NONE) {
      if (this._poisoned) {
        if (throwIfPoisoned) { closeQuiet(ent.handle); throw new AlienDBError('persist-failed', 'handle poisoned during eviction'); }
      } else {
        try { ent.handle.flush(); ent.dirty = false; if (onFlushed) onFlushed(fname); } catch (err) {
          closeQuiet(ent.handle); await this.poisonAndQuarantine(true);
          throw new AlienDBError('persist-failed', `${errCtx} ${fname}: ${err?.message || err}`);
        }
      }
    }
    closeQuiet(ent.handle);
  }

  async pinFile(fname, create = false) {
    if (this._pinned.has(fname)) return this._pinned.get(fname);
    const ent = this._cache.get(fname) ?? (await this._openSyncHandle(fname, create));
    this._cache.delete(fname); this._pinned.set(fname, ent); return ent;
  }

  async setActiveLog(logName, create = false) {
    if (this._activeLogName && this._activeLogName !== logName && this._pinned.has(this._activeLogName)) {
      const oldName = this._activeLogName, oldEnt = this._pinned.get(oldName); this._pinned.delete(oldName);
      await this._flushAndCloseEnt(oldName, oldEnt, { onFlushed: (f) => { if (typeof this.onLogFlushed === 'function') this.onLogFlushed(f); }, errCtx: 'flush failed rotating active log' });
    }
    this._activeLogName = logName; return await this.pinFile(logName, create);
  }

  async _acquireHandle(fname, create = false) {
    if (this._pinned.has(fname)) return this._pinned.get(fname);
    if (this._cache.has(fname)) { const ent = this._cache.get(fname); this._cache.delete(fname); this._cache.set(fname, ent); return ent; }
    if (this._cache.size >= STORE_HANDLE_CACHE_CAP) {
      const evName = this._cache.keys().next().value, evEnt = this._cache.get(evName); this._cache.delete(evName);
      await this._flushAndCloseEnt(evName, evEnt, { throwIfPoisoned: true, onFlushed: (f) => this._recordEarlyFlush(f), errCtx: 'early flush failed for' });
    }
    const ent = await this._openSyncHandle(fname, create); this._cache.set(fname, ent); return ent;
  }

  async readFile(fname) {
    const ent = await this._acquireHandle(fname, false), sz = ent.handle.getSize(), out = new Uint8Array(sz);
    if (sz > 0 && ent.handle.read(out, { at: 0 }) !== sz) throw new AlienDBError('persist-failed', `short read on ${fname}`);
    return out;
  }

  _writeBytesToEnt(ent, fname, bytes, at, truncate) {
    let written;
    try { if (truncate && ent.size > 0) { ent.handle.truncate(0); ent.size = 0; } written = bytes.byteLength === 0 ? 0 : ent.handle.write(bytes, { at }); }
    catch (err) { this._poisoned = true; throw new AlienDBError('persist-failed', `write failed for ${fname}: ${err?.message || err}`); }
    if (written !== bytes.byteLength) { this._poisoned = true; throw new AlienDBError('persist-failed', `short write for ${fname}: ${written} !== ${bytes.byteLength}`); }
    ent.size = truncate ? written : Math.max(ent.size, at + written); ent.dirty = true;
    this._earlyFlushed.delete(fname); this._adapter.recordBytesWritten(written); return ent.size;
  }

  async appendLog(logName, frameBytes) { this._assertLive('append to'); const ent = await this.setActiveLog(logName, false); return this._writeBytesToEnt(ent, logName, frameBytes, ent.size, false); }
  async writeFile(fname, bytes, { pin = false, truncate = true } = {}) {
    this._assertLive('write to');
    const ent = pin ? await this.pinFile(fname, true) : await this._acquireHandle(fname, true);
    this._writeBytesToEnt(ent, fname, bytes, 0, truncate);
  }
  async writeFileChunk(fname, off, bytes) {
    this._assertLive('write chunk to');
    if (!Number.isSafeInteger(off) || off < 0) throw new AlienDBError('bad-argument', `invalid chunk offset ${off}`);
    const ent = await this._acquireHandle(fname, off === 0);
    if (off > 0 && off > ent.size) throw new AlienDBError('bad-argument', `chunk offset ${off} exceeds current file size ${ent.size}`);
    return this._writeBytesToEnt(ent, fname, bytes, off, off === 0);
  }
  async writeManifestSlot(slotIdx, slotBytes, flush = true) {
    const fname = slotIdx === 0 ? 'manifest.0' : 'manifest.1';
    await this.writeFile(fname, slotBytes, { pin: true, truncate: false });
    if (flush) await this.flushFile(fname);
  }

  async flushFile(fname, { allowDuringDrain = false } = {}) {
    if (this.durMode === DUR_MODE_NONE) return false;
    if (this._poisoned) throw new AlienDBError('persist-failed', `handle poisoned before ${allowDuringDrain ? 'drain ' : ''}flush of ${fname}`);
    const ent = this._pinned.get(fname) || this._cache.get(fname);
    if (!ent && this._earlyFlushed.has(fname)) { this._earlyFlushed.delete(fname); return false; }
    const target = ent || (await this._acquireHandle(fname, false));
    if (!target.dirty && this._earlyFlushed.has(fname)) { this._earlyFlushed.delete(fname); return false; }
    try { target.handle.flush(); target.dirty = false; this._earlyFlushed.delete(fname); return true; } catch (err) {
      await this.poisonAndQuarantine(true); throw new AlienDBError('persist-failed', `flush failed for ${fname}: ${err?.message || err}`);
    }
  }

  async deleteFile(fname) {
    if (this._poisoned) throw new AlienDBError('poisoned', `refusing to delete ${fname} on poisoned session`);
    if (isProtectedDbFile(fname, this._activeLogName)) throw new AlienDBError('bad-arg', `refusing to delete protected file: ${fname}`);
    for (const m of [this._pinned, this._cache]) if (m.has(fname)) { const ent = m.get(fname); m.delete(fname); closeQuiet(ent.handle); }
    this._earlyFlushed.delete(fname);
    await rmEntry(this.edDir, fname, `deleteFile failed for ${fname}`);
    this._adapter.invalidateSpaceSample();
  }

  async listEngineFiles() { const out = []; for await (const [n] of this.edDir.entries()) if (isEngineFileName(n)) out.push(n); return out; }
  closeHandles() { for (const m of [this._pinned, this._cache]) { for (const e of m.values()) closeQuiet(e.handle); m.clear(); } this._earlyFlushed.clear(); this._activeLogName = null; }
  async close() { if (this._closed) return; this._closed = true; this.closeHandles(); if (this._lockLease) { const l = this._lockLease; this._lockLease = null; await l.release(); } }
}

export class OpfsAdapter {
  constructor(provider = {}) {
    this._storage = provider.storage ?? globalThis.navigator?.storage;
    this._locks = provider.locks ?? globalThis.navigator?.locks;
    this._randomBytes = provider.randomBytes ?? defaultRandomBytes;
    this._nowMs = provider.nowMs ?? (() => Date.now());
    this._durabilityClass = provider.durabilityClass ?? DUR_CLASS_TERM;
    this._strongestRootClass = provider.strongestRootClass ?? DUR_CLASS_TERM;
    this.quarantineRegistry = new QuarantineRegistry(STORE_QUAR_CAP);
    this._heldLocks = new Set(); this._spaceCache = null; this._writtenSinceSample = 0n;
  }
  get durabilityClass() { return this._durabilityClass; }
  get strongestRootClass() { return this._strongestRootClass; }
  recordBytesWritten(n) { if (n > 0) this._writtenSinceSample += BigInt(n); }
  invalidateSpaceSample() { this._spaceCache = null; this._writtenSinceSample = 0n; }
  async _quarantine(edDir, edId, encName) { this.quarantineRegistry.mark(`${encName}/${edId}`); await this.bestEffortWriteFailed(edDir, edId, encName); }

  async sampleFreeSpace(force = false) {
    if (!force && this._spaceCache && this._nowMs() - this._spaceCache.sampledAt < SPACE_SAMPLE_TTL_MS) {
      const rem = this._spaceCache.freeBytes - this._writtenSinceSample; return rem > 0n ? rem : 0n;
    }
    let freeBytes = 0n;
    try {
      if (this._storage && typeof this._storage.estimate === 'function') {
        const est = await this._storage.estimate();
        if (est && est.quota !== undefined && est.usage !== undefined) {
          const toB = (v) => (typeof v === 'bigint' ? v : Number.isFinite(v) && v >= 0 ? BigInt(Math.floor(v)) : -1n);
          const q = toB(est.quota), u = toB(est.usage);
          if (q >= 0n && u >= 0n) { const d = q - u; freeBytes = d <= 0n ? 0n : d > U60_MAX ? U60_MAX : d; }
        }
      }
    } catch { freeBytes = 0n; }
    this._spaceCache = { freeBytes, sampledAt: this._nowMs() }; this._writtenSinceSample = 0n; return freeBytes;
  }

  async acquireNameLock(encName) {
    if (!this._locks || typeof this._locks.request !== 'function') throw new AlienDBError('unsupported-platform', 'Web Locks API unavailable');
    if (this._heldLocks.has(encName)) throw new AlienDBError('locked', `database ${encName} is already locked in this Worker`);
    const lockName = `${OPFS_ROOT_DIR}/${encName}`;
    return await new Promise((resolve, reject) => {
      let releaseFn = null, acquired = false;
      const lockPromise = this._locks.request(lockName, { mode: 'exclusive', ifAvailable: true }, (lock) => {
        if (!lock) { reject(new AlienDBError('locked', `database ${encName} is locked by another context`)); return; }
        acquired = true; this._heldLocks.add(encName);
        return new Promise((done) => {
          releaseFn = async () => { this._heldLocks.delete(encName); done(); try { await lockPromise; } catch {} };
          resolve({ lockName, release: async () => { if (releaseFn) { const fn = releaseFn; releaseFn = null; await fn(); } } });
        });
      });
      lockPromise.catch((err) => { if (!acquired) reject(err instanceof AlienDBError ? err : new AlienDBError('persist-failed', `Web Lock request failed: ${err?.message || err}`)); });
    });
  }

  async _getDir(parent, name, create, mismatchCode, errCtx) {
    try { return await parent.getDirectoryHandle(name, { create }); } catch (err) {
      if (isNotFoundErr(err)) return null;
      if (isTypeMismatchErr(err)) throw new AlienDBError(mismatchCode, `${errCtx} holds a non-directory entry`);
      throw new AlienDBError('persist-failed', `failed to access ${errCtx}: ${err?.message || err}`);
    }
  }
  async _getRootDir(create = false) {
    if (!this._storage || typeof this._storage.getDirectory !== 'function') throw new AlienDBError('unsupported-platform', 'OPFS getDirectory unavailable');
    return await this._getDir(await this._storage.getDirectory(), OPFS_ROOT_DIR, create, 'database-corrupt', 'storage root');
  }
  _getNameDir(rootDir, encName, create = false, isCreateOp = false) {
    return this._getDir(rootDir, encName, create, isCreateOp ? 'exists' : 'database-corrupt', `name dir ${encName}`);
  }

  async _openReadSync(dirHandle, fname) {
    let fh;
    try { fh = await dirHandle.getFileHandle(fname, { create: false }); } catch (err) { return isNotFoundErr(err) ? { kind: 'absent' } : { kind: 'unreadable', err }; }
    try { return { kind: 'ok', sh: await fh.createSyncAccessHandle() }; } catch (err) {
      if (isNoModAllowedErr(err)) throw new AlienDBError('locked', `file ${fname} locked by another sync access handle`);
      return isNotFoundErr(err) ? { kind: 'absent' } : { kind: 'unreadable', err };
    }
  }
  async _withReadSync(dirHandle, fname, fn) {
    const opened = await this._openReadSync(dirHandle, fname);
    if (opened.kind !== 'ok') return opened;
    try { return fn(opened.sh); } catch (err) { return { kind: 'unreadable', err }; } finally { closeQuiet(opened.sh); }
  }
  _readFileVal(dirHandle, fname, opts = null) {
    const exact = typeof opts === 'number' ? opts : (opts?.exactBytes ?? null), max = typeof opts === 'object' && opts !== null ? (opts.maxBytes ?? null) : null;
    return this._withReadSync(dirHandle, fname, (sh) => {
      const sz = sh.getSize();
      if ((exact !== null && sz !== exact) || (max !== null && sz > max)) return { kind: 'ok', bytes: new Uint8Array(0), actualSize: sz };
      const buf = new Uint8Array(sz); return (sz > 0 && sh.read(buf, { at: 0 }) !== sz) ? { kind: 'unreadable' } : { kind: 'ok', bytes: buf, actualSize: sz };
    });
  }
  async _openChunkReader(dirHandle, fname) {
    const opened = await this._openReadSync(dirHandle, fname);
    if (opened.kind !== 'ok') return opened;
    const { sh } = opened, totalSize = sh.getSize();
    return {
      kind: 'ok', totalSize, close() { closeQuiet(sh); },
      readAt(off, maxLen) { if (off >= totalSize) return new Uint8Array(0); const w = Math.min(maxLen, totalSize - off), b = new Uint8Array(w); return sh.read(b, { at: off }) === w ? b : null; },
    };
  }
  _readFileChunk(dirHandle, fname, off, maxLen) {
    return this._withReadSync(dirHandle, fname, (sh) => {
      const sz = sh.getSize();
      if (off >= sz) return { kind: 'ok', bytes: new Uint8Array(0), totalSize: sz, done: true };
      const w = Math.min(maxLen, sz - off), b = new Uint8Array(w), n = sh.read(b, { at: off });
      return n !== w ? { kind: 'unreadable' } : { kind: 'ok', bytes: b, totalSize: sz, done: off + n >= sz };
    });
  }
  _statFileVal(dirHandle, fname) { return this._withReadSync(dirHandle, fname, (sh) => ({ kind: 'size', size: sh.getSize() })); }
  async _listDirVal(dirHandle) {
    try { const files = []; for await (const [n] of dirHandle.entries()) files.push(n); return { kind: 'ok', files }; }
    catch (err) { return { kind: 'unreadable', err }; }
  }

  async _openDirectSync(dirHandle, fname, create, ctx, extraDetails) {
    let fh;
    try { fh = await dirHandle.getFileHandle(fname, { create }); } catch (err) { throw new AlienDBError('persist-failed', `${ctx} open ${fname} failed: ${err?.message || err}`, 0, extraDetails); }
    try { return await fh.createSyncAccessHandle(); } catch (err) {
      if (isNoModAllowedErr(err)) throw new AlienDBError('locked', `OPFS handle locked for ${fname}`);
      throw new AlienDBError('persist-failed', `${ctx} handle ${fname} failed: ${err?.message || err}`, 0, extraDetails);
    }
  }

  async _writeOneShot(dirHandle, fname, bytes, { flush = true, deleteOnFlushError = false } = {}) {
    const sh = await this._openDirectSync(dirHandle, fname, true, 'create');
    let caughtErr = null, flushFailed = false;
    try {
      if (sh.getSize() > 0) sh.truncate(0);
      let written;
      try { written = bytes.byteLength === 0 ? 0 : sh.write(bytes, { at: 0 }); }
      catch (err) { throw new AlienDBError('persist-failed', `write failed on ${fname}: ${err?.message || err}`, 0, { writeFailed: true, quotaExceeded: err?.name === 'QuotaExceededError', cause: err }); }
      if (written !== bytes.byteLength) throw new AlienDBError('persist-failed', `short write on ${fname}: ${written} !== ${bytes.byteLength}`);
      this.recordBytesWritten(written);
      if (flush) {
        try { sh.flush(); } catch (err) {
          flushFailed = true;
          throw new AlienDBError('persist-failed', `flush failed on ${fname}: ${err?.message || err}`, 0, { flushFailed: true, quotaExceeded: err?.name === 'QuotaExceededError', cause: err });
        }
      }
    } catch (err) { caughtErr = err instanceof AlienDBError ? err : new AlienDBError('persist-failed', `write failed on ${fname}: ${err?.message || err}`, 0, { cause: err }); }
    finally { closeQuiet(sh); }
    if (caughtErr) { if (flushFailed && deleteOnFlushError) await rmQuiet(dirHandle, fname); throw caughtErr; }
  }

  async _flushExisting(dirHandle, fname) {
    const sh = await this._openDirectSync(dirHandle, fname, false, 'barrier', { flushFailed: true });
    try { sh.flush(); } catch (err) { throw new AlienDBError('persist-failed', `barrier flush ${fname} failed: ${err?.message || err}`, 0, { flushFailed: true, cause: err }); }
    finally { closeQuiet(sh); }
  }

  async bestEffortWriteFailed(edDir, edId, encName) {
    try { const bytes = admfEncode({ bootKnown: false, bootId: '', edId, encName }); await rmQuiet(edDir, '.write-failed'); await this._writeOneShot(edDir, '.write-failed', bytes, { flush: true }); } catch {}
  }

  async inspectEdition(edDirHandle, edDirName, encName) {
    const edId = edDirName.slice(3), rb = { maxBytes: ADAPTER_RECORD_MAX_BYTES }, destRv = await this._readFileVal(edDirHandle, '.destroying', rb);
    const destOk = destRv.kind === 'ok' ? admdDecode(destRv.bytes, edId, encName) : null;
    if (destOk !== null) { const ab = { kind: 'absent' }; return { edDirName, edId, edDir: edDirHandle, state: ED_STATE.DESTROYING, destroyRec: destOk, rec: null, destRv, creRv: ab, stbRv: ab, slot0Rv: ab, slot1Rv: ab }; }
    const [creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv] = [
      await this._readFileVal(edDirHandle, '.created', rb), await this._readFileVal(edDirHandle, '.stable', rb),
      await this._readFileVal(edDirHandle, 'manifest.0', ADMN_SLOT_BYTES), await this._readFileVal(edDirHandle, 'manifest.1', ADMN_SLOT_BYTES),
      await this._statFileVal(edDirHandle, 'log-1.adml'), await this._listDirVal(edDirHandle),
    ];
    const log1HeadRv = log1Stat.kind === 'size' && log1Stat.size === 100 ? await this._readFileVal(edDirHandle, 'log-1.adml', 100) : null;
    const cls = classifyEditionValues(edId, encName, { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv, filesLv });
    return { edDirName, edId, edDir: edDirHandle, ...cls, destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv };
  }

  async classifyNameDir(nameDir, encName) {
    const entries = [], editions = [];
    try { for await (const [n, h] of nameDir.entries()) entries.push([n, h]); } catch (err) { throw new AlienDBError('persist-failed', `cannot list name directory ${encName}: ${err?.message || err}`); }
    for (const [entryName, handle] of entries) {
      if (!isValidEditionDir(entryName)) continue;
      if (handle.kind !== 'directory') throw new AlienDBError('database-corrupt', `edition entry ${entryName} is not a directory`);
      editions.push(await this.inspectEdition(handle, entryName, encName));
    }
    return editions;
  }

  async _removeDirEntriesRestarting(dirHandle, keepName = null) {
    for (;;) {
      let target = null, targetKind = 'file';
      for await (const [n, h] of dirHandle.entries()) { if (keepName !== null && n === keepName) continue; target = n; targetKind = h?.kind ?? 'file'; break; }
      if (target === null) break;
      if (targetKind !== 'file') throw new AlienDBError('database-corrupt', `unexpected non-file entry ${target} inside edition directory`);
      try { await dirHandle.removeEntry(target, { recursive: false }); } catch (err) {
        if (!isNotFoundErr(err)) {
          if (err?.name === 'InvalidModificationError' || isTypeMismatchErr(err)) throw new AlienDBError('database-corrupt', `unexpected non-file entry ${target}: ${err?.message || err}`);
          throw new AlienDBError('persist-failed', `removeEntry(${target}) failed: ${err?.message || err}`);
        }
      }
      this.invalidateSpaceSample();
    }
  }

  async removeGarbageEdition(nameDir, ed) {
    await this._removeDirEntriesRestarting(ed.edDir, null);
    await rmEntry(nameDir, ed.edDirName, `failed removing garbage edition ${ed.edDirName}`, { recursive: false });
    this.invalidateSpaceSample();
  }

  async finishDestroyingEdition(nameDir, ed, { skipBarrier = false } = {}) {
    const rec = ed.destroyRec;
    if (rec.mode !== DUR_MODE_NONE && this._durabilityClass < rec.cls) throw new AlienDBError('durability-unavailable', `adapter class ${this._durabilityClass} weaker than destroying edition class ${rec.cls}`);
    if (rec.mode !== DUR_MODE_NONE && !skipBarrier) await this._flushExisting(ed.edDir, '.destroying');
    await rmEntry(ed.edDir, '.created', 'failed removing .created'); this.invalidateSpaceSample();
    await this._removeDirEntriesRestarting(ed.edDir, '.destroying');
    await rmEntry(ed.edDir, '.destroying', 'failed removing .destroying');
    await rmEntry(nameDir, ed.edDirName, `failed removing edition dir ${ed.edDirName}`, { recursive: false });
    this.invalidateSpaceSample();
  }

  async _rmGarbageList(nameDir, list, bestEffort = false) {
    for (const g of list) { if (bestEffort) { try { await this.removeGarbageEdition(nameDir, g); } catch {} } else await this.removeGarbageEdition(nameDir, g); }
  }

  async createEdition(name, initialFiles, { mode, cls, heapBudget }) {
    const encName = encodeDbName(name), lock = await this.acquireNameLock(encName);
    try {
      const rootDir = await this._getRootDir(true), nameDir = await this._getNameDir(rootDir, encName, true, true);
      const editions = await this.classifyNameDir(nameDir, encName);
      for (const ed of editions) {
        if (ed.state === ED_STATE.UNREADABLE_META) throw new AlienDBError('persist-failed', 'unreadable edition metadata blocks creation');
        if (ed.state === ED_STATE.STABLE || ed.state === ED_STATE.UNSTABLE || ed.state === ED_STATE.CORRUPT) throw new AlienDBError('exists', `database ${name} already exists`);
      }
      for (const ed of editions) if (ed.state === ED_STATE.DESTROYING) await this.finishDestroyingEdition(nameDir, ed);
      await this._rmGarbageList(nameDir, editions.filter((e) => e.state === ED_STATE.GARBAGE));
      const edId = bytesToHex(this._randomBytes(8)), edDir = await nameDir.getDirectoryHandle(`ed-${edId}`, { create: true });
      const doFlush = mode !== DUR_MODE_NONE, creRec = { mode, cls, heapBudget, edId, encName };
      for (const [fn, bytes] of [['genesis.adms', initialFiles.genesisBytes], ['log-1.adml', initialFiles.log1HeaderBytes], ['manifest.0', initialFiles.manifest0Bytes], ['manifest.1', new Uint8Array(0)]]) {
        await this._writeOneShot(edDir, fn, bytes, { flush: doFlush });
      }
      try { await this._writeOneShot(edDir, '.created', admkEncode(creRec), { flush: doFlush }); await this._writeOneShot(edDir, '.stable', admtEncode(creRec), { flush: doFlush }); }
      catch (err) { if (err?.details?.flushFailed) await this._quarantine(edDir, edId, encName); throw err; }
      return { edId, encName };
    } finally { await lock.release(); }
  }

  async openPrepare(name) {
    const encName = encodeDbName(name), lock = await this.acquireNameLock(encName);
    let handedOff = false;
    try {
      const rootDir = await this._getRootDir(false), nameDir = rootDir ? await this._getNameDir(rootDir, encName, false, false) : null;
      if (!nameDir) throw new AlienDBError('not-found', `database ${name} not found`);
      const editions = await this.classifyNameDir(nameDir, encName);
      const nonGarbage = editions.filter((e) => e.state !== ED_STATE.GARBAGE), garbage = editions.filter((e) => e.state === ED_STATE.GARBAGE);
      if (nonGarbage.length > 1) throw new AlienDBError('database-corrupt', `multiple non-garbage editions found for ${name}`);
      if (!nonGarbage.length) { await this._rmGarbageList(nameDir, garbage); throw new AlienDBError('not-found', `database ${name} not found`); }
      const ed = nonGarbage[0];
      if (ed.state === ED_STATE.UNREADABLE_META) throw new AlienDBError('persist-failed', `unreadable edition metadata for ${name}`);
      if (ed.state === ED_STATE.CORRUPT) throw new AlienDBError('database-corrupt', `corrupt edition for ${name}`);
      if (ed.state === ED_STATE.DESTROYING) {
        await this.finishDestroyingEdition(nameDir, ed); await this._rmGarbageList(nameDir, garbage, true);
        throw new AlienDBError('not-found', `database ${name} not found`);
      }
      const wfRv = await this._readFileVal(ed.edDir, '.write-failed', { maxBytes: ADAPTER_RECORD_MAX_BYTES });
      const openCtx = {
        name, encName, nameDir, ed, garbage, lock, rec: ed.rec,
        stableValid: ed.state === ED_STATE.STABLE, isUnstable: ed.state === ED_STATE.UNSTABLE,
        stbInvalidPresent: ed.stbRv.kind === 'ok' && admtDecode(ed.stbRv.bytes, ed.edId, encName) === null,
        quarantined: wfRv.kind !== 'absent' || this.quarantineRegistry.has(`${encName}/${ed.edId}`),
        slot0Bytes: ed.slot0Rv.kind === 'ok' ? ed.slot0Rv.bytes : new Uint8Array(0),
        slot1Bytes: ed.slot1Rv.kind === 'ok' ? ed.slot1Rv.bytes : new Uint8Array(0),
        createSession: (durMode, durClass, heapBudget) => new OpfsDbSession(this, { name, encName, edId: ed.edId, edDirHandle: ed.edDir, lockLease: lock, durMode, durClass, heapBudget }),
        release: () => lock.release(),
      };
      handedOff = true;
      return openCtx;
    } finally { if (!handedOff) await lock.release(); }
  }

  async runCreationBarrierAndStabilize(openCtx) {
    const { ed, nameDir, garbage, rec, isUnstable, stbInvalidPresent } = openCtx, doFlush = rec.mode !== DUR_MODE_NONE;
    if (doFlush) {
      try { await this._flushExisting(ed.edDir, '.created'); if (openCtx.stableValid) await this._flushExisting(ed.edDir, '.stable'); }
      catch (err) { await this._quarantine(ed.edDir, ed.edId, openCtx.encName); throw err; }
    }
    if (isUnstable || !openCtx.stableValid) {
      if (stbInvalidPresent) await rmEntry(ed.edDir, '.stable', 'failed removing torn .stable');
      try { await this._writeOneShot(ed.edDir, '.stable', admtEncode(rec), { flush: doFlush }); }
      catch (err) { if (err?.details?.flushFailed) await this._quarantine(ed.edDir, ed.edId, openCtx.encName); throw err; }
    }
    await this._rmGarbageList(nameDir, garbage, true);
  }

  async destroyDatabase(name) {
    const encName = encodeDbName(name), lock = await this.acquireNameLock(encName);
    try {
      const rootDir = await this._getRootDir(false), nameDir = rootDir ? await this._getNameDir(rootDir, encName, false, false) : null;
      if (!nameDir) return;
      const editions = await this.classifyNameDir(nameDir, encName);
      if (!editions.length) return;
      const nonGarbage = editions.filter((e) => e.state !== ED_STATE.GARBAGE), garbage = editions.filter((e) => e.state === ED_STATE.GARBAGE);
      const gated = []; let hasUnr = false;
      for (const ed of nonGarbage) {
        const g = resolveDestroyGate(ed.edId, encName, this._durabilityClass, this._strongestRootClass, ed);
        if (!g.ok) { hasUnr = true; gated.push({ ed, gate: null }); } else gated.push({ ed, gate: g });
      }
      for (const { gate } of gated) if (gate && gate.mode !== DUR_MODE_NONE && this._durabilityClass < gate.cls) throw new AlienDBError('durability-unavailable', `adapter class ${this._durabilityClass} cannot destroy edition requiring class ${gate.cls}`);
      if (hasUnr) throw new AlienDBError('persist-failed', 'unreadable .destroying record blocks destruction');
      const fresh = new Set();
      for (const { ed, gate } of gated) {
        if (gate.alreadyDestroying) continue;
        if (ed.destRv.kind === 'ok') await rmEntry(ed.edDir, '.destroying', 'failed removing invalid .destroying');
        const intentRec = { mode: gate.mode, cls: gate.cls, edId: ed.edId, encName };
        try { await this._writeOneShot(ed.edDir, '.destroying', admdEncode(intentRec), { flush: gate.mode !== DUR_MODE_NONE, deleteOnFlushError: true }); }
        catch (err) { await rmQuiet(ed.edDir, '.destroying'); throw err; }
        ed.destroyRec = intentRec; fresh.add(ed.edId);
      }
      for (const { ed } of gated) await this.finishDestroyingEdition(nameDir, ed, { skipBarrier: fresh.has(ed.edId) });
      await this._rmGarbageList(nameDir, garbage);
    } finally { await lock.release(); }
  }
}

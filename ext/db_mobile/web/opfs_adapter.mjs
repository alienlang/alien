/**
 * Web OPFS Storage Adapter for AlienDB Mobile (Storage Design sections 3, 5, 6.4, 7).
 * Routes edition inspection, edition-list planning, destruction-gate resolution, free-space
 * clamping, protected-file checks, and record codecs through Pure-.aln Wasm32 (`web_codec.wasm`).
 */
import * as C from './admp_codec.mjs';
export const { isProtectedDbFile } = C;
export const OPFS_ROOT_DIR = 'alien-db-mobile-v1', SPACE_SAMPLE_TTL_MS = 1000, ADAPTER_RECORD_MAX_BYTES = 512;
export const ED_STATE = Object.freeze({
  DESTROYING: 'destroying', UNREADABLE_META: 'unreadable-metadata', STABLE: 'stable',
  UNSTABLE: 'unstable', CORRUPT: 'corrupt', GARBAGE: 'garbage',
});
const { dbErr, toOwnedBytes, DUR_MODE_NONE, DUR_CLASS_TERM, ADMN_SLOT_BYTES } = C;
const defaultRng = (n) => globalThis.crypto.getRandomValues(new Uint8Array(n));
const bytesToHex = (b) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
const isNotFound = (e) => Boolean(e && (e.name === 'NotFoundError' || e.code === 'ENOENT'));
const isTypeMis = (e) => Boolean(e && e.name === 'TypeMismatchError');
const closeQuiet = (h) => { try { h.close(); } catch {} };
const rmQuiet = async (d, n) => { try { await d.removeEntry(n); } catch {} };
const errMsg = (e) => e?.message || String(e);
const rmEntry = async (d, n, ctx, opts) => {
  try { await d.removeEntry(n, opts); }
  catch (e) { if (!isNotFound(e)) throw dbErr('persist-failed', `${ctx}: ${errMsg(e)}`); }
};
async function openSyncHandle(dir, fn, opts = {}) {
  const { create = false, soft = false, notFoundCode = 'persist-failed', ctx = 'open', details } = opts;
  let fh;
  try { fh = await dir.getFileHandle(fn, { create }); } catch (e) {
    if (soft) return isNotFound(e) ? { kind: 'absent' } : { kind: 'unreadable', err: e };
    throw dbErr(isNotFound(e) ? notFoundCode : 'persist-failed', `${ctx} ${fn}: ${errMsg(e)}`, 0, details);
  }
  try { const sh = await fh.createSyncAccessHandle(); return soft ? { kind: 'ok', sh } : sh; } catch (e) {
    if (e?.name === 'NoModificationAllowedError') throw dbErr('locked', `${fn} locked`);
    if (soft) return isNotFound(e) ? { kind: 'absent' } : { kind: 'unreadable', err: e };
    throw dbErr('persist-failed', `${ctx} ${fn}: ${errMsg(e)}`, 0, details);
  }
}
export class QuarantineRegistry {
  constructor(cap = C.STORE_QUAR_CAP) { this._cap = cap; this._set = new Set(); this._latched = false; }
  get count() { return this._set.size; }
  get latched() { return this._latched; }
  mark(k) { if (!this._set.has(k)) { if (this._set.size >= this._cap) this._latched = true; else this._set.add(k); } }
  has(k) { return this._latched || this._set.has(k); }
}
export function classifyEditionValues(expEd, expName, m) {
  const r = C.inspectEditionWasm(expEd, expName, 0, 0, m);
  return { stateId: r.stateId, state: r.state, rec: r.rec, destroyRec: r.destroyRec, stbValid: r.stbValid };
}
export const resolveDestroyGate = (ed, nm, aCls, sCls, m) => C.inspectEditionWasm(ed, nm, aCls, sCls, m).gate;
export class OpfsDbSession {
  constructor(adapter, c) {
    Object.assign(this, {
      _adapter: adapter, name: c.name, encName: c.encName, edId: c.edId, edDir: c.edDirHandle, _lockLease: c.lockLease,
      durMode: c.durMode, durClass: c.durClass, heapBudget: c.heapBudget, _pinned: new Map(), _cache: new Map(),
      _earlyFlushed: new Set(), _activeLogName: null, onLogFlushed: null, _poisoned: false, _closed: false,
    });
  }
  get openHandleCount() { return this._pinned.size + this._cache.size; }
  get cachedHandleCount() { return this._cache.size; }
  get earlyFlushCount() { return this._earlyFlushed.size; }
  get quarantineKey() { return `${this.encName}/${this.edId}`; }
  _assertLive(op) { if (this._poisoned) throw dbErr('persist-failed', `poisoned ${op}`); }
  async poisonAndQuarantine(wr = true) {
    this._poisoned = true; this._adapter.quarantineRegistry.mark(this.quarantineKey);
    if (wr) await this._adapter.bestEffortWriteFailed(this.edDir, this.edId, this.encName);
  }
  async _openSyncHandle(fn, create = false) {
    const sh = await openSyncHandle(this.edDir, fn, { create, notFoundCode: 'not-found' });
    return { handle: sh, size: sh.getSize(), dirty: false };
  }
  _recEarly(f) {
    if (this._earlyFlushed.has(f)) this._earlyFlushed.delete(f);
    else if (this._earlyFlushed.size >= C.STORE_EARLY_FLUSH_CAP)
      this._earlyFlushed.delete(this._earlyFlushed.values().next().value);
    this._earlyFlushed.add(f);
  }
  async _flushClose(fn, ent, thrP, onFl, ctx) {
    if (ent.dirty && this.durMode !== DUR_MODE_NONE) {
      if (this._poisoned) { if (thrP) { closeQuiet(ent.handle); throw dbErr('persist-failed', 'poisoned evict'); } }
      else {
        try { ent.handle.flush(); ent.dirty = false; if (onFl) onFl(fn); } catch (e) {
          closeQuiet(ent.handle); await this.poisonAndQuarantine(true);
          throw dbErr('persist-failed', `${ctx} ${fn}: ${errMsg(e)}`);
        }
      }
    }
    closeQuiet(ent.handle);
  }
  async pinFile(fn, cr = false) {
    if (this._pinned.has(fn)) return this._pinned.get(fn);
    const e = this._cache.get(fn) ?? (await this._openSyncHandle(fn, cr));
    this._cache.delete(fn); this._pinned.set(fn, e); return e;
  }
  async setActiveLog(ln, cr = false) {
    if (this._activeLogName && this._activeLogName !== ln && this._pinned.has(this._activeLogName)) {
      const old = this._activeLogName, ent = this._pinned.get(old), cb = this.onLogFlushed;
      this._pinned.delete(old);
      await this._flushClose(old, ent, false, typeof cb === 'function' ? (f) => cb.call(this, f) : null, 'rotate');
    }
    this._activeLogName = ln; return await this.pinFile(ln, cr);
  }
  async _acquireHandle(fn, cr = false) {
    if (this._pinned.has(fn)) return this._pinned.get(fn);
    if (this._cache.has(fn)) {
      const e = this._cache.get(fn); this._cache.delete(fn); this._cache.set(fn, e); return e;
    }
    if (this._cache.size >= C.STORE_HANDLE_CACHE_CAP) {
      const ev = this._cache.keys().next().value, e = this._cache.get(ev);
      this._cache.delete(ev); await this._flushClose(ev, e, true, (f) => this._recEarly(f), 'evict');
    }
    const e = await this._openSyncHandle(fn, cr); this._cache.set(fn, e); return e;
  }
  async readFile(fn) {
    const e = await this._acquireHandle(fn, false), sz = e.handle.getSize(), o = new Uint8Array(sz);
    if (sz > 0 && e.handle.read(o, { at: 0 }) !== sz) throw dbErr('persist-failed', `short read ${fn}`);
    return o;
  }
  _writeEnt(ent, fn, bytes, at, tr) {
    let w;
    try {
      if (tr && ent.size > 0) { ent.handle.truncate(0); ent.size = 0; }
      w = bytes.byteLength === 0 ? 0 : ent.handle.write(bytes, { at });
    } catch (e) { this._poisoned = true; throw dbErr('persist-failed', `write ${fn}: ${errMsg(e)}`); }
    if (w !== bytes.byteLength) { this._poisoned = true; throw dbErr('persist-failed', `short write ${fn}`); }
    ent.size = tr ? w : Math.max(ent.size, at + w);
    ent.dirty = true; this._earlyFlushed.delete(fn); this._adapter.recordBytesWritten(w); return ent.size;
  }
  async _put(op, fn, b, at, pin, tr) {
    this._assertLive(op);
    const snap = toOwnedBytes(b), e = pin ? await this.pinFile(fn, true) : await this._acquireHandle(fn, at === 0);
    if (at > 0 && at > e.size) throw dbErr('bad-argument', `offset ${at} > ${e.size}`);
    return this._writeEnt(e, fn, snap, at, tr);
  }
  async appendLog(ln, fb) {
    this._assertLive('append'); const snap = toOwnedBytes(fb), e = await this.setActiveLog(ln, false);
    return this._writeEnt(e, ln, snap, e.size, false);
  }
  writeFile(fn, b, { pin = false, truncate = true } = {}) { return this._put('write', fn, b, 0, pin, truncate); }
  writeFileChunk(fn, off, b) {
    if (!Number.isSafeInteger(off) || off < 0) throw dbErr('bad-argument', `offset ${off}`);
    return this._put('chunk', fn, b, off, false, off === 0);
  }
  async writeManifestSlot(idx, b, fl = true) {
    const fn = idx === 0 ? 'manifest.0' : 'manifest.1';
    await this._put('write', fn, b, 0, true, false); if (fl) await this.flushFile(fn);
  }
  async flushFile(fn, { allowDuringDrain = false } = {}) {
    if (this.durMode === DUR_MODE_NONE) return false;
    if (this._poisoned) throw dbErr('persist-failed', `poisoned ${allowDuringDrain ? 'drain ' : ''}flush ${fn}`);
    const ent = this._pinned.get(fn) || this._cache.get(fn);
    if (!ent && this._earlyFlushed.has(fn)) { this._earlyFlushed.delete(fn); return false; }
    const tgt = ent || (await this._acquireHandle(fn, false));
    if (!tgt.dirty && this._earlyFlushed.has(fn)) { this._earlyFlushed.delete(fn); return false; }
    try { tgt.handle.flush(); tgt.dirty = false; this._earlyFlushed.delete(fn); return true; }
    catch (e) { await this.poisonAndQuarantine(true); throw dbErr('persist-failed', `flush ${fn}: ${errMsg(e)}`); }
  }
  async deleteFile(fn) {
    if (this._poisoned) throw dbErr('poisoned', `del ${fn} poisoned`);
    if (C.isProtectedDbFile(fn, this._activeLogName)) throw dbErr('bad-arg', `protected: ${fn}`);
    for (const m of [this._pinned, this._cache]) if (m.has(fn)) { closeQuiet(m.get(fn).handle); m.delete(fn); }
    this._earlyFlushed.delete(fn); await rmEntry(this.edDir, fn, `del ${fn}`); this._adapter.invalidateSpaceSample();
  }
  async listEngineFiles() {
    const o = []; for await (const [n] of this.edDir.entries()) if (C.isEngineFileName(n)) o.push(n); return o;
  }
  closeHandles() {
    for (const m of [this._pinned, this._cache]) { for (const e of m.values()) closeQuiet(e.handle); m.clear(); }
    this._earlyFlushed.clear(); this._activeLogName = null;
  }
  async close() {
    if (this._closed) return;
    this._closed = true; this.closeHandles();
    if (this._lockLease) { const l = this._lockLease; this._lockLease = null; await l.release(); }
  }
}
for (const k of ['poisoned', 'closed'])
  Object.defineProperty(OpfsDbSession.prototype, k, { get() { return this[`_${k}`]; } });
export class OpfsAdapter {
  constructor(p = {}) {
    const o = p ?? {};
    Object.assign(this, {
      _storage: o.storage ?? globalThis.navigator?.storage, _locks: o.locks ?? globalThis.navigator?.locks,
      _randomBytes: o.randomBytes ?? defaultRng, _nowMs: o.nowMs ?? (() => Date.now()),
      _durabilityClass: o.durabilityClass ?? DUR_CLASS_TERM,
      _strongestRootClass: o.strongestRootClass ?? DUR_CLASS_TERM,
      quarantineRegistry: new QuarantineRegistry(C.STORE_QUAR_CAP),
      _heldLocks: new Set(), _spaceCache: null, _writtenSinceSample: 0n,
    });
  }
  recordBytesWritten(n) { if (n > 0) this._writtenSinceSample += BigInt(n); }
  invalidateSpaceSample() { this._spaceCache = null; this._writtenSinceSample = 0n; }
  async _quarantine(d, id, nm) {
    this.quarantineRegistry.mark(`${nm}/${id}`); await this.bestEffortWriteFailed(d, id, nm);
  }
  async sampleFreeSpace(force = false) {
    if (!force && this._spaceCache && this._nowMs() - this._spaceCache.sampledAt < SPACE_SAMPLE_TTL_MS)
      return C.clampFreeSpace(this._spaceCache.freeBytes, 0n, this._writtenSinceSample);
    let fb = 0n;
    try {
      const fn = this._storage?.estimate;
      if (typeof fn === 'function') {
        const est = await fn.call(this._storage);
        const toB = (v) => (typeof v === 'bigint' ? v : Number.isFinite(v) && v >= 0 ? BigInt(Math.floor(v)) : -1n);
        if (est?.quota !== undefined && est.usage !== undefined) {
          const q = toB(est.quota), u = toB(est.usage); if (q >= 0n && u >= 0n) fb = C.clampFreeSpace(q, u, 0n);
        }
      }
    } catch { fb = 0n; }
    this._spaceCache = { freeBytes: fb, sampledAt: this._nowMs() }; this._writtenSinceSample = 0n; return fb;
  }
  async acquireNameLock(encName) {
    const reqFn = this._locks?.request;
    if (typeof reqFn !== 'function') throw dbErr('unsupported-platform', 'Web Locks unavailable');
    if (this._heldLocks.has(encName)) throw dbErr('locked', `${encName} locked`);
    const lockName = `${OPFS_ROOT_DIR}/${encName}`;
    return await new Promise((resolve, reject) => {
      let rel = null, acq = false;
      const lp = reqFn.call(this._locks, lockName, { mode: 'exclusive', ifAvailable: true }, (lock) => {
        if (!lock) { reject(dbErr('locked', `${encName} locked`)); return; }
        acq = true; this._heldLocks.add(encName);
        return new Promise((done) => {
          rel = async () => { this._heldLocks.delete(encName); done(); try { await lp; } catch {} };
          resolve({ lockName, release: async () => { if (rel) { const fn = rel; rel = null; await fn(); } } });
        });
      });
      lp.catch((e) => {
        if (!acq) reject(e instanceof C.AlienDBError ? e : dbErr('persist-failed', `Lock: ${errMsg(e)}`));
      });
    });
  }
  async _withLock(name, fn) {
    const encName = C.encodeDbName(name), lock = await this.acquireNameLock(encName);
    try { return await fn(encName, lock); } finally { await lock.release(); }
  }
  async _getDir(p, n, cr, mis, ctx) {
    try { return await p.getDirectoryHandle(n, { create: cr }); } catch (e) {
      if (isNotFound(e)) return null; throw dbErr(isTypeMis(e) ? mis : 'persist-failed', `${ctx}: ${errMsg(e)}`);
    }
  }
  async _getRootDir(cr = false) {
    const fn = this._storage?.getDirectory;
    if (typeof fn !== 'function') throw dbErr('unsupported-platform', 'OPFS unavailable');
    return await this._getDir(await fn.call(this._storage), OPFS_ROOT_DIR, cr, 'database-corrupt', 'root');
  }
  async _withReadSync(d, fn, f) {
    const op = await openSyncHandle(d, fn, { soft: true }); if (op.kind !== 'ok') return op;
    try { return f(op.sh); } catch (e) { return { kind: 'unreadable', err: e }; } finally { closeQuiet(op.sh); }
  }
  _readFileVal(d, fn, opts = null) {
    const ex = typeof opts === 'number' ? opts : (opts?.exactBytes ?? null);
    const mx = typeof opts === 'object' && opts !== null ? (opts.maxBytes ?? null) : null;
    return this._withReadSync(d, fn, (sh) => {
      const sz = sh.getSize();
      if ((ex !== null && sz !== ex) || (mx !== null && sz > mx))
        return { kind: 'ok', bytes: new Uint8Array(0), actualSize: sz };
      const b = new Uint8Array(sz);
      return sz > 0 && sh.read(b, { at: 0 }) !== sz ? { kind: 'unreadable' } : { kind: 'ok', bytes: b, actualSize: sz };
    });
  }
  async _openChunkReader(d, fn) {
    const op = await openSyncHandle(d, fn, { soft: true }); if (op.kind !== 'ok') return op;
    const { sh } = op, totalSize = sh.getSize();
    return {
      kind: 'ok', totalSize, close() { closeQuiet(sh); },
      readAt(off, maxL) {
        if (off >= totalSize) return new Uint8Array(0);
        const w = Math.min(maxL, totalSize - off), b = new Uint8Array(w);
        return sh.read(b, { at: off }) === w ? b : null;
      },
    };
  }
  _readFileChunk(d, fn, off, maxL) {
    return this._withReadSync(d, fn, (sh) => {
      const sz = sh.getSize();
      if (off >= sz) return { kind: 'ok', bytes: new Uint8Array(0), totalSize: sz, done: true };
      const w = Math.min(maxL, sz - off), b = new Uint8Array(w), n = sh.read(b, { at: off });
      return n !== w ? { kind: 'unreadable' } : { kind: 'ok', bytes: b, totalSize: sz, done: off + n >= sz };
    });
  }
  _statFileVal(d, fn) { return this._withReadSync(d, fn, (sh) => ({ kind: 'size', size: sh.getSize() })); }
  async _listDirVal(d) {
    try { const files = []; for await (const [n] of d.entries()) files.push(n); return { kind: 'ok', files }; }
    catch (err) { return { kind: 'unreadable', err }; }
  }
  async _writeOneShot(d, fn, rawBytes, { flush = true, deleteOnFlushError = false } = {}) {
    const bytes = toOwnedBytes(rawBytes), sh = await openSyncHandle(d, fn, { create: true, ctx: 'create' });
    const qDet = (e, k) => ({ [k]: true, quotaExceeded: e?.name === 'QuotaExceededError', cause: e });
    let caught = null, flFail = false;
    try {
      if (sh.getSize() > 0) sh.truncate(0);
      let w;
      try { w = bytes.byteLength === 0 ? 0 : sh.write(bytes, { at: 0 }); }
      catch (e) { throw dbErr('persist-failed', `write ${fn}: ${errMsg(e)}`, 0, qDet(e, 'writeFailed')); }
      if (w !== bytes.byteLength) throw dbErr('persist-failed', `short write ${fn}`);
      this.recordBytesWritten(w);
      if (flush) try { sh.flush(); } catch (e) {
        flFail = true; throw dbErr('persist-failed', `flush ${fn}: ${errMsg(e)}`, 0, qDet(e, 'flushFailed'));
      }
    } catch (e) {
      caught = e instanceof C.AlienDBError ? e : dbErr('persist-failed', `write ${fn}: ${errMsg(e)}`, 0, { cause: e });
    } finally { closeQuiet(sh); }
    if (caught) { if (flFail && deleteOnFlushError) await rmQuiet(d, fn); throw caught; }
  }
  async _writeMetaOrQuar(d, pairs, fl, edId, encName) {
    try { for (const [fn, by] of pairs) await this._writeOneShot(d, fn, by, { flush: fl }); }
    catch (e) { if (e?.details?.flushFailed) await this._quarantine(d, edId, encName); throw e; }
  }
  async _flushExisting(d, fn) {
    const sh = await openSyncHandle(d, fn, { create: false, ctx: 'barrier', details: { flushFailed: true } });
    try { sh.flush(); } catch (e) {
      throw dbErr('persist-failed', `barrier ${fn}: ${errMsg(e)}`, 0, { flushFailed: true, cause: e });
    } finally { closeQuiet(sh); }
  }
  async bestEffortWriteFailed(d, id, nm) {
    try {
      await rmQuiet(d, '.write-failed');
      const wf = C.admfEncode({ bootKnown: false, bootId: '', edId: id, encName: nm });
      await this._writeOneShot(d, '.write-failed', wf, { flush: true });
    } catch {}
  }
  async inspectEdition(edDir, edDirName, encName) {
    const edId = edDirName.slice(3), rb = { maxBytes: ADAPTER_RECORD_MAX_BYTES };
    const destRv = await this._readFileVal(edDir, '.destroying', rb);
    const destOk = destRv.kind === 'ok' ? C.admdDecode(destRv.bytes, edId, encName) : null;
    if (destOk !== null) {
      const ab = { kind: 'absent' }, gate = { ok: true, mode: destOk.mode, cls: destOk.cls, alreadyDestroying: true };
      return {
        edDirName, edId, edDir, stateId: 0, state: ED_STATE.DESTROYING, destroyRec: destOk, rec: null,
        stbValid: false, gate, destRv, creRv: ab, stbRv: ab, slot0Rv: ab, slot1Rv: ab,
      };
    }
    const creRv = await this._readFileVal(edDir, '.created', rb), stbRv = await this._readFileVal(edDir, '.stable', rb);
    const slot0Rv = await this._readFileVal(edDir, 'manifest.0', ADMN_SLOT_BYTES);
    const slot1Rv = await this._readFileVal(edDir, 'manifest.1', ADMN_SLOT_BYTES);
    const log1Stat = await this._statFileVal(edDir, 'log-1.adml'), filesLv = await this._listDirVal(edDir);
    const log1HeadRv = log1Stat.kind === 'size' && log1Stat.size === 100
      ? await this._readFileVal(edDir, 'log-1.adml', 100) : null;
    const cl = C.inspectEditionWasm(edId, encName, this._durabilityClass, this._strongestRootClass, {
      destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv, filesLv,
    });
    return { edDirName, edId, edDir, ...cl, destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv };
  }
  async classifyNameDir(nameDir, encName) {
    const entries = [], eds = [];
    try { for await (const [n, h] of nameDir.entries()) entries.push([n, h]); }
    catch (e) { throw dbErr('persist-failed', `list ${encName}: ${errMsg(e)}`); }
    for (const [nm, h] of entries) {
      if (!C.isValidEditionDir(nm)) continue;
      if (h.kind !== 'directory') throw dbErr('database-corrupt', `${nm} not a dir`);
      eds.push(await this.inspectEdition(h, nm, encName));
    }
    return eds;
  }
  async _rmDirEntries(dir, keep = null) {
    const toRemove = [];
    for await (const [n, h] of dir.entries()) {
      if (keep !== null && n === keep) continue;
      if ((h?.kind ?? 'file') !== 'file') throw dbErr('database-corrupt', `non-file ${n}`);
      toRemove.push(n);
    }
    for (const tgt of toRemove) {
      try { await dir.removeEntry(tgt, { recursive: false }); } catch (e) {
        if (!isNotFound(e)) {
          const c = (e?.name === 'InvalidModificationError' || isTypeMis(e)) ? 'database-corrupt' : 'persist-failed';
          throw dbErr(c, `rm ${tgt}: ${errMsg(e)}`);
        }
      }
    }
    if (toRemove.length > 0) this.invalidateSpaceSample();
  }
  async removeGarbageEdition(nd, ed) {
    await this._rmDirEntries(ed.edDir, null);
    await rmEntry(nd, ed.edDirName, `rm ${ed.edDirName}`, { recursive: false }); this.invalidateSpaceSample();
  }
  async finishDestroyingEdition(nd, ed, { skipBarrier = false } = {}) {
    const rec = ed.destroyRec;
    if (rec.mode !== DUR_MODE_NONE && this._durabilityClass < rec.cls)
      throw dbErr('durability-unavailable', `class ${this._durabilityClass} < ${rec.cls}`);
    if (rec.mode !== DUR_MODE_NONE && !skipBarrier) await this._flushExisting(ed.edDir, '.destroying');
    await rmEntry(ed.edDir, '.created', 'rm .created'); this.invalidateSpaceSample();
    await this._rmDirEntries(ed.edDir, '.destroying');
    await rmEntry(ed.edDir, '.destroying', 'rm .destroying');
    await rmEntry(nd, ed.edDirName, `rm ${ed.edDirName}`, { recursive: false }); this.invalidateSpaceSample();
  }
  async _rmGarbage(nd, list, be = false) {
    for (const e of list) {
      if (be) { try { await this.removeGarbageEdition(nd, e); } catch {} } else await this.removeGarbageEdition(nd, e);
    }
  }
  async _loadNameEditions(name, create = false) {
    const encName = C.encodeDbName(name), root = await this._getRootDir(create);
    const nd = root ? await this._getDir(root, encName, create, create ? 'exists' : 'database-corrupt', encName) : null;
    if (!nd) return { encName, nd: null, eds: [], nonG: [], garb: [], stateIds: [] };
    const eds = await this.classifyNameDir(nd, encName);
    return {
      encName, nd, eds, stateIds: eds.map((e) => e.stateId),
      nonG: eds.filter((e) => e.stateId !== 5), garb: eds.filter((e) => e.stateId === 5),
    };
  }
  createEdition(name, initF, { mode, cls, heapBudget }) {
    const genSnap = toOwnedBytes(initF.genesisBytes), log1Snap = toOwnedBytes(initF.log1HeaderBytes);
    const man0Snap = toOwnedBytes(initF.manifest0Bytes);
    return this._withLock(name, async (encName) => {
      const { nd, eds, garb, stateIds } = await this._loadNameEditions(name, true);
      const rc = C.planEditions(false, stateIds);
      if (rc === -1) throw dbErr('persist-failed', 'unreadable metadata');
      if (rc === -2) throw dbErr('exists', `${name} exists`);
      for (const e of eds) if (e.stateId === 0) await this.finishDestroyingEdition(nd, e);
      await this._rmGarbage(nd, garb);
      const edId = bytesToHex(this._randomBytes(8)), doFl = mode !== DUR_MODE_NONE;
      const edDir = await nd.getDirectoryHandle(`ed-${edId}`, { create: true });
      const creRec = { mode, cls, heapBudget, edId, encName };
      for (const [fn, by] of [
        ['genesis.adms', genSnap], ['log-1.adml', log1Snap],
        ['manifest.0', man0Snap], ['manifest.1', new Uint8Array(0)],
      ]) await this._writeOneShot(edDir, fn, by, { flush: doFl });
      const recs = [['.created', C.admkEncode(creRec)], ['.stable', C.admtEncode(creRec)]];
      await this._writeMetaOrQuar(edDir, recs, doFl, edId, encName);
      return { edId, encName };
    });
  }
  async openPrepare(name) {
    const encName = C.encodeDbName(name), lock = await this.acquireNameLock(encName);
    let handedOff = false;
    try {
      const { nd, eds, garb, stateIds } = await this._loadNameEditions(name, false);
      if (!nd) throw dbErr('not-found', `${name} not found`);
      const rc = C.planEditions(true, stateIds);
      if (rc === -4 || rc === -1) throw dbErr(rc === -4 ? 'database-corrupt' : 'persist-failed', `${name} (${rc})`);
      if (rc === -3) { await this._rmGarbage(nd, garb); throw dbErr('not-found', `${name} not found`); }
      if (rc <= -100) {
        await this.finishDestroyingEdition(nd, eds[-100 - rc]);
        await this._rmGarbage(nd, garb, true); throw dbErr('not-found', `${name} not found`);
      }
      const ed = eds[rc], wf = await this._readFileVal(ed.edDir, '.write-failed', { maxBytes: 512 });
      const slotB = (rv) => (rv.kind === 'ok' ? rv.bytes : new Uint8Array(0));
      const ctx = {
        name, encName, nameDir: nd, ed, garbage: garb, lock, rec: ed.rec, stableValid: ed.stateId === 2,
        isUnstable: ed.stateId === 3, stbInvalidPresent: ed.stbRv.kind === 'ok' && !ed.stbValid,
        quarantined: wf.kind !== 'absent' || this.quarantineRegistry.has(`${encName}/${ed.edId}`),
        slot0Bytes: slotB(ed.slot0Rv), slot1Bytes: slotB(ed.slot1Rv), release: () => lock.release(),
        createSession: (dm, dc, hb) => new OpfsDbSession(this, {
          name, encName, edId: ed.edId, edDirHandle: ed.edDir, lockLease: lock,
          durMode: dm, durClass: dc, heapBudget: hb,
        }),
      };
      handedOff = true; return ctx;
    } finally { if (!handedOff) await lock.release(); }
  }
  async runCreationBarrierAndStabilize(c) {
    const { ed, nameDir, garbage, rec, isUnstable, stbInvalidPresent } = c, doFl = rec.mode !== DUR_MODE_NONE;
    if (doFl) {
      try {
        await this._flushExisting(ed.edDir, '.created');
        if (c.stableValid) await this._flushExisting(ed.edDir, '.stable');
      } catch (e) { await this._quarantine(ed.edDir, ed.edId, c.encName); throw e; }
    }
    if (isUnstable || !c.stableValid) {
      if (stbInvalidPresent) await rmEntry(ed.edDir, '.stable', 'rm torn .stable');
      await this._writeMetaOrQuar(ed.edDir, [['.stable', C.admtEncode(rec)]], doFl, ed.edId, c.encName);
    }
    await this._rmGarbage(nameDir, garbage, true);
  }
  async destroyDatabase(name) {
    return await this._withLock(name, async (encName) => {
      const { nd, eds, nonG, garb } = await this._loadNameEditions(name, false);
      if (!nd || !eds.length) return;
      let hasUnr = false;
      for (const ed of nonG) {
        if (!ed.gate.ok) hasUnr = true;
        else if (ed.gate.mode !== DUR_MODE_NONE && this._durabilityClass < ed.gate.cls)
          throw dbErr('durability-unavailable', `class ${this._durabilityClass} < ${ed.gate.cls}`);
      }
      if (hasUnr) throw dbErr('persist-failed', 'unreadable .destroying');
      const fresh = new Set();
      for (const ed of nonG) {
        const g = ed.gate; if (g.alreadyDestroying) continue;
        if (ed.destRv.kind === 'ok') await rmEntry(ed.edDir, '.destroying', 'rm invalid .destroying');
        const ir = { mode: g.mode, cls: g.cls, edId: ed.edId, encName };
        try {
          await this._writeOneShot(ed.edDir, '.destroying', C.admdEncode(ir), {
            flush: g.mode !== DUR_MODE_NONE, deleteOnFlushError: true,
          });
        } catch (e) { await rmQuiet(ed.edDir, '.destroying'); throw e; }
        ed.destroyRec = ir; fresh.add(ed.edId);
      }
      for (const ed of nonG) await this.finishDestroyingEdition(nd, ed, { skipBarrier: fresh.has(ed.edId) });
      await this._rmGarbage(nd, garb);
    });
  }
}
for (const k of ['durabilityClass', 'strongestRootClass'])
  Object.defineProperty(OpfsAdapter.prototype, k, { get() { return this[`_${k}`]; } });

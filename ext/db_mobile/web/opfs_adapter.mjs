// AlienDB Mobile OPFS adapter (Storage Design 3, 5, 6.4, 7). web_codec.wasm owns the policy.
import * as C from './admp_codec.mjs';
export const { isProtectedDbFile } = C;
export const OPFS_ROOT_DIR = 'alien-db-mobile-v1', SPACE_SAMPLE_TTL_MS = 1000, ADAPTER_RECORD_MAX_BYTES = 512;
export const ED_STATE = Object.freeze({ DESTROYING: 'destroying', UNREADABLE_META: 'unreadable-metadata',
  STABLE: 'stable', UNSTABLE: 'unstable', CORRUPT: 'corrupt', GARBAGE: 'garbage' });
const { dbErr, guard, toOwnedBytes, defaultRng, quietly, errStr, DUR_MODE_NONE, DUR_CLASS_TERM, ADMN_SLOT_BYTES } = C;
const isErr = (e, n) => e?.name === n;
const isNotFound = (e) => isErr(e, 'NotFoundError') || e?.code === 'ENOENT';
const validSize = (n) => Number.isSafeInteger(n) && n >= 0;
const fsError = (ctx, e, details, code) => dbErr(code || 'persist-failed', `${ctx}: ${errStr(e)}`, 0, details);
const persistErr = (m) => dbErr('persist-failed', m);
const closeQuiet = (h) => quietly(() => h.close());
const readSpan = (sh, off, n, buf) => {
  const b = !buf ? new Uint8Array(n) : buf.length === n ? buf : buf.subarray(0, n);
  return !n || sh.read(b, { at: off }) === n ? b : null;
};
const rmQuiet = async (d, n) => { try { await d.removeEntry(n); } catch {} };
export async function dirEntries(d, f) { // f runs during the walk; undefined results drop.
  const out = []; for await (const [n, h] of d.entries()) { const v = f(n, h); if (v !== undefined) out.push(v); }
  return out;
}
export const engineFiles = (d) => dirEntries(d, (n) => (C.isEngineFileName(n) ? n : undefined));
const rmEntry = async (d, n, fileOnly, ctx = `rm ${n}`) => {
  try { await d.removeEntry(n, { recursive: false }); }
  catch (e) {
    if (isNotFound(e)) return;
    const corrupt = fileOnly && (isErr(e, 'InvalidModificationError') || isErr(e, 'TypeMismatchError'));
    throw fsError(ctx, e, undefined, corrupt && 'database-corrupt');
  }
};
// Null ctx = soft result; only session opens report not-found.
async function openSyncHandle(dir, fn, create, ctx = 'open', details) {
  let fh = null;
  try {
    fh = await dir.getFileHandle(fn, { create });
    const sh = await fh.createSyncAccessHandle();
    return ctx ? sh : { kind: 'ok', sh };
  } catch (e) {
    if (fh && isErr(e, 'NoModificationAllowedError')) throw dbErr('locked', `${fn} locked`);
    if (!ctx) return isNotFound(e) ? { kind: 'absent' } : { kind: 'unreadable', err: e };
    throw fsError(`${ctx} ${fn}`, e, details, ctx === 'open' && !fh && isNotFound(e) && 'not-found');
  }
}
export class QuarantineRegistry {
  constructor(cap = C.STORE_QUAR_CAP) { this._cap = cap; this._set = new Set(); this._latched = false; }
  get count() { return this._set.size; }
  get latched() { return this._latched; }
  mark(k) { if (this._set.size >= this._cap && !this._set.has(k)) this._latched = true; else this._set.add(k); }
  has(k) { return this._latched || this._set.has(k); }
}
export function classifyEditionValues(expEd, expName, m) {
  const r = C.inspectEditionWasm(expEd, expName, 0, 0, m); delete r.gate; delete r.sum; return r;
}
export const resolveDestroyGate = (ed, nm, aCls, sCls, m) => C.inspectEditionWasm(ed, nm, aCls, sCls, m).gate;
export class OpfsDbSession {
  constructor(adapter, { name, encName, edId, edDirHandle: edDir, lockLease: _lockLease, durMode, durClass,
    heapBudget }) {
    Object.assign(this, { _adapter: adapter, name, encName, edId, edDir, _lockLease, durMode, durClass, heapBudget,
      _pinned: new Map(), _cache: new Map(), _earlyFlushed: new Set(), _activeLogName: null, onLogFlushed: null,
      _poisoned: false, _closed: false, _keepalive: 0, _gen: 0 });
  }
  get openHandleCount() { return this._pinned.size + this._cache.size; }
  get cachedHandleCount() { return this._cache.size; }
  get earlyFlushCount() { return this._earlyFlushed.size; }
  get quarantineKey() { return `${this.encName}/${this.edId}`; }
  async poisonAndQuarantine(wr = true) {
    this._poisoned = true; this._adapter.quarantineRegistry.mark(this.quarantineKey);
    if (wr) await this._adapter.bestEffortWriteFailed(this.edDir, this.edId, this.encName);
  }
  async _openSyncHandle(fn, create) {
    const sh = await openSyncHandle(this.edDir, fn, create);
    return { handle: sh, size: sh.getSize(), dirty: false };
  }
  async _flushEnt(fn, ent, ctx, onFl) { // Flush stays open; only rotate tolerates poison.
    const h = ent.handle, shut = () => ctx !== 'flush' && closeQuiet(h);
    if (ent.dirty && this.durMode !== DUR_MODE_NONE) {
      if (this._poisoned) {
        shut(); if (ctx !== 'rotate') throw persistErr(`poisoned ${ctx} ${fn}`); return false;
      }
      try { h.flush(); ent.dirty = false; if (typeof onFl === 'function') onFl.call(this, fn); } catch (e) {
        shut(); await this.poisonAndQuarantine(); throw fsError(`${ctx} ${fn}`, e);
      }
    }
    shut(); return true;
  }
  pinFile(fn, cr = false, g) { return this._acquireHandle(fn, cr, true, g); }
  // Chromium Incognito evicts OPFS after 10 idle minutes. getSize() prevents that; flush() does not.
  _touchLog() { try { this._pinned.get(this._activeLogName)?.handle.getSize(); } catch {} }
  async setActiveLog(ln, cr = false) {
    if (this._closed) return null; const g = this._gen, old = this._activeLogName, ent = this._pinned.get(old);
    if (ent && old !== ln) {
      const cb = this.onLogFlushed; this._pinned.delete(old); await this._flushEnt(old, ent, 'rotate', cb);
      if (this._closed || this._gen !== g) return null;
    }
    this._activeLogName = ln; const e = await this.pinFile(ln, cr, g);
    if (this._gen !== g) return null;
    if (this._adapter._keepaliveMs > 0 && !this._keepalive)
      (this._keepalive = setInterval(() => this._touchLog(), this._adapter._keepaliveMs)).unref?.();
    return e;
  }
  async _acquireHandle(fn, cr, pin, g) {
    const pinned = this._pinned.get(fn); if (pinned) return pinned;
    const cache = this._cache, c = cache.get(fn);
    if (!pin && !c && cache.size >= C.STORE_HANDLE_CACHE_CAP) {
      const ev = cache.keys().next().value, e = cache.get(ev); cache.delete(ev);
      await this._flushEnt(ev, e, 'evict', (f) => {
        const ef = this._earlyFlushed;
        if (!ef.delete(f) && ef.size >= C.STORE_EARLY_FLUSH_CAP) ef.delete(ef.values().next().value);
        ef.add(f);
      });
    }
    const e = c ?? await this._openSyncHandle(fn, cr);
    if (!c && g !== undefined && (this._closed || this._gen !== g)) { closeQuiet(e.handle); return null; }
    cache.delete(fn); (pin ? this._pinned : cache).set(fn, e);
    return e;
  }
  async readFile(fn) {
    const { handle: h } = await this._acquireHandle(fn);
    return C.need(readSpan(h, 0, h.getSize()), 'persist-failed', `short read ${fn}`);
  }
  async _put(op, fn, b, at, pin, tr) {
    if (this._poisoned) throw persistErr(`poisoned ${op}`);
    const snap = toOwnedBytes(b), n = snap.byteLength, append = op === 'append';
    if (op === 'chunk') tr = at === 0;
    const e = append ? await this.setActiveLog(fn)
      : pin ? await this.pinFile(fn, true) : await this._acquireHandle(fn, at === 0);
    if (!e) { this._poisoned = true; throw persistErr(`closed ${fn}`); }
    const sz = e.size, off = append ? sz : at;
    if (off > 0 && off > sz) throw dbErr('bad-argument', `offset ${off} > ${sz}`);
    let w; const h = e.handle;
    try { w = n ? h.write(snap, { at: off }) : 0; if (tr && w === n && h.getSize() !== n) h.truncate(n); }
    catch (err) { this._poisoned = true; throw fsError(`write ${fn}`, err); }
    if (w !== n) { this._poisoned = true; throw persistErr(`short write ${fn}`); }
    e.size = tr ? w : Math.max(sz, off + w);
    e.dirty = true; this._earlyFlushed.delete(fn); this._adapter.recordBytesWritten(w); return e.size;
  }
  appendLog(ln, fb) { return this._put('append', ln, fb, 0); }
  writeFile(fn, b, { pin, truncate = true } = {}) { return this._put('write', fn, b, 0, pin, truncate); }
  writeFileChunk(fn, off, b) {
    if (!validSize(off)) throw dbErr('bad-argument', `offset ${off}`);
    return this._put('chunk', fn, b, off);
  }
  async writeManifestSlot(idx, b, fl = true) {
    const fn = `manifest.${idx === 0 ? 0 : 1}`;
    await this._put('write', fn, b, 0, true, true); if (fl) await this.flushFile(fn);
  }
  async flushFile(fn, { allowDuringDrain } = {}) {
    if (this.durMode === DUR_MODE_NONE) return false;
    if (this._poisoned) throw persistErr(`poisoned ${allowDuringDrain ? 'drain ' : ''}flush ${fn}`);
    const ent = this._pinned.get(fn) || this._cache.get(fn), ef = this._earlyFlushed;
    if (!ent?.dirty && ef.delete(fn)) return false;
    const tgt = ent || await this._acquireHandle(fn); tgt.dirty = true;
    return await this._flushEnt(fn, tgt, 'flush', () => ef.delete(fn));
  }
  async deleteFile(fn) {
    if (this._poisoned) throw dbErr('poisoned', `del ${fn} poisoned`);
    if (isProtectedDbFile(fn, this._activeLogName)) throw dbErr('bad-arg', `protected: ${fn}`);
    for (const m of [this._pinned, this._cache]) if (m.has(fn)) { closeQuiet(m.get(fn).handle); m.delete(fn); }
    this._earlyFlushed.delete(fn); await rmEntry(this.edDir, fn, false, `del ${fn}`); this._adapter.invalidateSpaceSample();
  }
  listEngineFiles() { return engineFiles(this.edDir); }
  closeHandles() {
    this._gen++; clearInterval(this._keepalive); this._keepalive = 0;
    for (const m of [this._pinned, this._cache]) { for (const e of m.values()) closeQuiet(e.handle); m.clear(); }
    this._earlyFlushed.clear(); this._activeLogName = null;
  }
  async close() {
    if (!this._closed) { this._closed = true; this.closeHandles(); await this._lockLease?.release(); }
  }
}
C.roProps(OpfsDbSession, 'poisoned closed');
async function rmEdDir(s, nd, ed, keep) {
  await s._rmDirEntries(ed.edDir, keep); if (keep) await rmEntry(ed.edDir, keep);
  await rmEntry(nd, ed.edDirName); s.invalidateSpaceSample();
}
export class OpfsAdapter {
  constructor(p = {}) {
    const o = p ?? {}, { keepaliveMs: km = 240_000 } = o, nav = globalThis.navigator;
    if (!Number.isInteger(km) || km < 0 || km > 0x7fffffff) throw dbErr('bad-argument', 'keepaliveMs');
    Object.assign(this, { _storage: o.storage ?? nav?.storage, _locks: o.locks ?? nav?.locks,
      _randomBytes: o.randomBytes ?? defaultRng, _nowMs: o.nowMs ?? Date.now,
      _durabilityClass: o.durabilityClass ?? DUR_CLASS_TERM,
      _strongestRootClass: o.strongestRootClass ?? DUR_CLASS_TERM,
      quarantineRegistry: new QuarantineRegistry(), _heldLocks: new Set(), _spaceCache: null, _keepaliveMs: km });
  }
  recordBytesWritten(n) { if (n > 0 && this._spaceCache) this._spaceCache[2] += BigInt(n); }
  invalidateSpaceSample() { this._spaceCache = null; }
  async _quarantine(d, id, nm) {
    this.quarantineRegistry.mark(`${nm}/${id}`); await this.bestEffortWriteFailed(d, id, nm);
  }
  async sampleFreeSpace(force = false) {
    const c = !force && this._spaceCache;
    if (c && this._nowMs() - c[1] < SPACE_SAMPLE_TTL_MS) return C.clampFreeSpace(c[0], 0n, c[2]);
    let fb = 0n;
    try {
      const est = await this._storage?.estimate?.();
      const toB = (v) => typeof v === 'bigint' ? v : Number.isFinite(v) && v >= 0 ? BigInt(Math.floor(v)) : -1n;
      if (est) fb = C.clampFreeSpace(toB(est.quota), toB(est.usage)); // -1n (absent or bad) clamps to 0n
    } catch {}
    this._spaceCache = [fb, this._nowMs(), 0n]; return fb;
  }
  async acquireNameLock(encName) {
    const locks = this._locks, reqFn = locks?.request, locked = () => dbErr('locked', `${encName} locked`);
    guard(typeof reqFn === 'function', 'unsupported-platform', 'Web Locks unavailable');
    if (this._heldLocks.has(encName)) throw locked();
    const lockName = `${OPFS_ROOT_DIR}/${encName}`;
    return await new Promise((resolve, reject) => {
      let held;
      const lp = reqFn.call(locks, lockName, { mode: 'exclusive', ifAvailable: true }, (lock) => {
        if (!lock) { reject(locked()); return; }
        held = true; this._heldLocks.add(encName);
        return new Promise((done) => resolve({ lockName, release: async () => {
          if (!held) return;
          held = false; this._heldLocks.delete(encName); done(); try { await lp; } catch {}
        } }));
      });
      lp.catch((e) => { if (!held) reject(e instanceof C.AlienDBError ? e : fsError('Lock', e)); });
    });
  }
  async _getDir(p, n, cr, isRoot) {
    try { return await p.getDirectoryHandle(n, { create: cr }); } catch (e) {
      if (isNotFound(e)) return null;
      throw fsError(isRoot ? 'root' : n, e, undefined,
        isErr(e, 'TypeMismatchError') && (!isRoot && cr ? 'exists' : 'database-corrupt'));
    }
  }
  async _getRootDir(cr) {
    guard(typeof this._storage?.getDirectory === 'function', 'unsupported-platform', 'OPFS unavailable');
    return await this._getDir(await this._storage.getDirectory(), OPFS_ROOT_DIR, cr, true);
  }
  _openRead(d, fn) { return openSyncHandle(d, fn, false, null); }
  async _readFileVal(d, fn, cap) { // Positive cap is an exact size, negative a maximum, 'stat' a size only.
    const op = await this._openRead(d, fn);
    if (op.kind !== 'ok') return op;
    try {
      const { sh } = op, sz = sh.getSize();
      if (cap === 'stat') return { kind: 'size', size: sz };
      if (!validSize(sz)) return { kind: 'unreadable', badSize: true };
      const bytes = this._readSh(sh, 0, cap && (cap > 0 ? sz !== cap : sz > -cap) ? 0 : sz);
      return bytes ? { kind: 'ok', bytes } : { kind: 'unreadable' };
    } catch (err) { return { kind: 'unreadable', err }; }
    finally { closeQuiet(op.sh); }
  }
  _readSh(sh, off, n, buf) { try { return readSpan(sh, off, n, buf); } catch { return null; } }
  _statFileVal(d, fn) { return this._readFileVal(d, fn, 'stat'); }
  async _listDirVal(d) {
    try { return { kind: 'ok', files: await dirEntries(d, (n) => n) }; }
    catch (err) { return { kind: 'unreadable', err }; }
  }
  async _writeOneShot(d, fn, rawBytes, { flush = true } = {}) {
    const bytes = toOwnedBytes(rawBytes), n = bytes.byteLength, sh = await openSyncHandle(d, fn, true, 'create');
    let at;
    try {
      if (sh.getSize() > 0) sh.truncate(0);
      at = 'writeFailed'; const w = n ? sh.write(bytes, { at: 0 }) : 0; at = null;
      if (w !== n) throw persistErr(`short write ${fn}`);
      this.recordBytesWritten(w);
      if (flush) { at = 'flushFailed'; sh.flush(); at = null; }
    } catch (e) {
      if (!at && e instanceof C.AlienDBError) throw e;
      throw fsError(`${at === 'flushFailed' ? 'flush' : 'write'} ${fn}`, e,
        at ? { [at]: true, quotaExceeded: isErr(e, 'QuotaExceededError'), cause: e } : { cause: e });
    } finally {
      closeQuiet(sh);
      if (at === 'flushFailed' && fn === '.destroying') await rmQuiet(d, fn);
    }
  }
  async _writePairs(d, xs, fl) {
    for (let i = 0; i < xs.length; i += 2) await this._writeOneShot(d, xs[i], xs[i + 1], { flush: fl });
  }
  async _writeMetaOrQuar(d, xs, fl, edId, encName) {
    try { await this._writePairs(d, xs, fl); }
    catch (e) { if (e?.details?.flushFailed) await this._quarantine(d, edId, encName); throw e; }
  }
  async _flushExisting(d, fn) {
    const sh = await openSyncHandle(d, fn, false, 'barrier', { flushFailed: true });
    try { sh.flush(); } catch (e) { throw fsError(`barrier ${fn}`, e, { flushFailed: true, cause: e }); }
    finally { closeQuiet(sh); }
  }
  async bestEffortWriteFailed(d, id, nm) {
    await rmQuiet(d, '.write-failed');
    try { await this._writeOneShot(d, '.write-failed', C.admfEncode({ bootKnown: false, bootId: '', edId: id,
      encName: nm })); } catch {}
  }
  async inspectEdition(edDir, edDirName, encName) {
    const edId = edDirName.slice(3);
    const read = (fn, cap = -ADAPTER_RECORD_MAX_BYTES) => this._readFileVal(edDir, fn, cap);
    const destRv = await read('.destroying');
    const [creRv, stbRv, slot0Rv, slot1Rv, log1Stat, filesLv] = destRv.kind === 'ok'
      && C.admdDecode(destRv.bytes, edId, encName) !== null ? Array(6).fill({ kind: 'absent' }) : [
      await read('.created'), await read('.stable'),
      await read('manifest.0', ADMN_SLOT_BYTES), await read('manifest.1', ADMN_SLOT_BYTES),
      await this._statFileVal(edDir, 'log-1.adml'), await this._listDirVal(edDir),
    ];
    const st = log1Stat.kind === 'size', sz = log1Stat.size;
    const log1HeadRv = st && sz === 100 ? await read('log-1.adml', 100) : null;
    if (st && !validSize(sz) || log1HeadRv?.badSize) throw dbErr('unknown-outcome', `${edDirName} log-1.adml size`);
    const reads = { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv, filesLv };
    const cl = C.inspectEditionWasm(edId, encName, this._durabilityClass, this._strongestRootClass, reads);
    delete reads.log1HeadRv;
    return { edDirName, edId, edDir, ...cl, stbInvalidPresent: stbRv.kind === 'ok' && !cl.stbValid, ...reads };
  }
  async classifyNameDir(nameDir, encName) {
    const eds = []; let entries;
    try { entries = await dirEntries(nameDir, (n, h) => [n, h]); } catch (e) { throw fsError(`list ${encName}`, e); }
    for (const [nm, h] of entries) if (C.isValidEditionDir(nm)) {
      guard(h.kind === 'directory', 'database-corrupt', `${nm} not a dir`);
      eds.push(await this.inspectEdition(h, nm, encName));
    }
    return eds;
  }
  async _rmDirEntries(dir, keep) {
    const toRemove = await dirEntries(dir, (n, h) => {
      if (keep !== null && n === keep) return undefined;
      if ((h?.kind ?? 'file') !== 'file') throw dbErr('database-corrupt', `non-file ${n}`);
      return n;
    });
    for (const tgt of toRemove) await rmEntry(dir, tgt, true);
    if (toRemove.length) this.invalidateSpaceSample();
  }
  async removeGarbageEdition(nd, ed) { await rmEdDir(this, nd, ed, null); }
  async finishDestroyingEdition(nd, ed, { skipBarrier } = {}) {
    const rec = ed.destroyRec, durable = rec.mode !== DUR_MODE_NONE, dc = this._durabilityClass;
    if (durable && dc < rec.cls) throw dbErr('durability-unavailable', `class ${dc} < ${rec.cls}`);
    if (durable && !skipBarrier) await this._flushExisting(ed.edDir, '.destroying');
    await rmEntry(ed.edDir, '.created'); this.invalidateSpaceSample();
    await rmEdDir(this, nd, ed, '.destroying');
  }
  // Run a Wasm op 20 plan (0=CREATE, 1=OPEN, 2=DESTROY, 3=STABILIZE; returns OPEN's index): one call per pass per
  // 4096 summaries. The last arg opts into op 84 edition-count checks.
  async _execPlan(op, nd, eds, encName) {
    const dc = this._durabilityClass & 0xff;
    for (let p = 0, c = 0, np; p >= 0; p = np) {
      for (let i = 0; i === 0 || i < eds.length; i += 4096) {
        const sums = eds.slice(i, i + 4096).map((e) => Object.hasOwn(e, 'sum') ? e.sum : undefined), n = eds.length;
        const r = C.wcCtl(20, [op, dc, sums, null, p, c, i, i + 4096 >= n, n]) ?? [6n], e0 = r[0];
        if (e0 !== 0n)
          throw dbErr(typeof e0 === 'bigint' ? C.planErrName(Number(e0)) : 'protocol-error', `lifecycle ${op} (${e0})`);
        np = Number(r[2]); c = r[3];
        for (let j = 0, acts = r[1]; j < acts.length; j++) {
          const a = acts[j], act = a[0], idx = a[1], a0 = a[2], a1 = a[3], ed = eds[idx], d = ed?.edDir;
          const ir = act === 5 ? { mode: a0, cls: a1, edId: ed.edId, encName } : null;
          try {
            if (act === 1) await this.finishDestroyingEdition(nd, ed, { skipBarrier: !!a0 });
            else if (act === 2) await this.removeGarbageEdition(nd, ed);
            else if (act === 3 || act === 4) await (act === 3 ? rmEntry(d, a0) : this._flushExisting(d, a0));
            else if (act === 5)
              await this._writeOneShot(d, '.destroying', C.admdEncode(ir), { flush: a0 !== DUR_MODE_NONE });
            else if (act === 6)
              await this._writeMetaOrQuar(d, ['.stable', C.admtEncode(ed.rec)], a0 === 1, ed.edId, encName);
            else if (act === 7) return idx;
            else if (act === 8) throw dbErr(C.planErrName(idx), `lifecycle ${op}`);
          } catch (e) {
            if (act === 2 && a0) continue;
            if (act === 4 && a1) await this._quarantine(d, ed.edId, encName);
            if (act === 5) await rmQuiet(d, '.destroying');
            throw e;
          }
          if (ir) ed.destroyRec = ir;
        }
      }
    }
    return -1;
  }
  async _loadNameEditions(name, create) {
    const encName = C.encodeDbName(name), root = await this._getRootDir(create);
    const nd = root && await this._getDir(root, encName, create);
    const eds = nd ? await this.classifyNameDir(nd, encName) : [];
    return { encName, nd, eds, garb: eds.filter((e) => e.stateId === 5) };
  }
  // Inspect and run the lifecycle plan under the name lock; only a successful open transfers the lease.
  async _runNamePlan(name, op, complete) {
    const encName = C.encodeDbName(name), lock = await this.acquireNameLock(encName);
    let handedOff;
    try {
      const state = await this._loadNameEditions(name, op === 0), { nd, eds } = state;
      if (op === 1 && !nd) throw dbErr('not-found', `${name} not found`);
      if (op === 2 && (!nd || !eds.length)) return;
      const idx = await this._execPlan(op, nd, eds, encName);
      const result = complete && await complete(state, encName, lock, idx);
      handedOff = op === 1; return result;
    } finally { if (!handedOff) await lock.release(); }
  }
  createEdition(name, initF, { mode, cls, heapBudget }) {
    const snaps = ['genesis.adms', toOwnedBytes(initF.genesisBytes), 'log-1.adml', toOwnedBytes(initF.log1HeaderBytes),
      'manifest.0', toOwnedBytes(initF.manifest0Bytes), 'manifest.1', new Uint8Array(0)];
    return this._runNamePlan(name, 0, async ({ nd }, encName) => {
      const edId = Array.from(this._randomBytes(8), (x) => x.toString(16).padStart(2, '0')).join('');
      const doFl = mode !== DUR_MODE_NONE, edDir = await nd.getDirectoryHandle(`ed-${edId}`, { create: true });
      const cre = { mode, cls, heapBudget, edId, encName };
      await this._writePairs(edDir, snaps, doFl);
      await this._writeMetaOrQuar(edDir, ['.created', C.admkEncode(cre), '.stable', C.admtEncode(cre)],
        doFl, edId, encName);
      return { edId, encName };
    });
  }
  openPrepare(name) {
    return this._runNamePlan(name, 1, async ({ nd, eds, garb }, encName, lock, idx) => {
      const ed = eds[idx], { edId, edDir, stateId } = ed;
      const wf = await this._readFileVal(edDir, '.write-failed', -ADAPTER_RECORD_MAX_BYTES);
      const slotB = (rv) => rv.kind === 'ok' ? rv.bytes : new Uint8Array(0);
      return {
        name, encName, nameDir: nd, ed, garbage: garb, lock, rec: ed.rec, stableValid: stateId === 2,
        isUnstable: stateId === 3, stbInvalidPresent: ed.stbInvalidPresent,
        quarantined: wf.kind !== 'absent' || this.quarantineRegistry.has(`${encName}/${edId}`),
        slot0Bytes: slotB(ed.slot0Rv), slot1Bytes: slotB(ed.slot1Rv), release: () => lock.release(),
        createSession: (dm, dc, hb) => new OpfsDbSession(this, {
          name, encName, edId, edDirHandle: edDir, lockLease: lock,
          durMode: dm, durClass: dc, heapBudget: hb,
        }),
      };
    });
  }
  async runCreationBarrierAndStabilize(c) { await this._execPlan(3, c.nameDir, [c.ed, ...c.garbage], c.encName); }
  destroyDatabase(name) { return this._runNamePlan(name, 2); }
}
C.roProps(OpfsAdapter, 'durabilityClass strongestRootClass');

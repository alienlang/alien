/**
 * Complete Web OPFS Storage Adapter for AlienDB Mobile (Storage Design §§3, 5, 6.4, 7).
 *
 * Accepts an injectable `{ storage, locks, randomBytes, nowMs, durabilityClass }` provider so
 * real browser OPFS (`navigator.storage` + `navigator.locks`) and deterministic fault-injecting
 * Node test harnesses execute the exact same code paths.
 */

import {
  ADML_HEADER_BYTES,
  ADMN_SLOT_BYTES,
  AlienDBError,
  DUR_CLASS_NONE,
  DUR_CLASS_POWER,
  DUR_CLASS_TERM,
  DUR_MODE_FULL,
  DUR_MODE_NONE,
  DUR_MODE_NORMAL,
  STORE_EARLY_FLUSH_CAP,
  STORE_HANDLE_CACHE_CAP,
  STORE_QUAR_CAP,
  U60_MAX,
  admdDecode,
  admdEncode,
  admfDecode,
  admfEncode,
  admkDecode,
  admkEncode,
  admtDecode,
  admtEncode,
  encodeDbName,
  isEngineFileName,
  isPostCreateEngineFile,
  isValidEditionDir,
  parseAdmnSlotHeader,
} from './admp_codec.mjs';

export const OPFS_ROOT_DIR = 'alien-db-mobile-v1';
export const SPACE_SAMPLE_TTL_MS = 1000;
export const ADAPTER_RECORD_MAX_BYTES = 512;

export const ED_STATE = Object.freeze({
  DESTROYING: 'destroying',
  UNREADABLE_META: 'unreadable-metadata',
  STABLE: 'stable',
  UNSTABLE: 'unstable',
  CORRUPT: 'corrupt',
  GARBAGE: 'garbage',
});

function defaultRandomBytes(n) {
  const buf = new Uint8Array(n);
  globalThis.crypto.getRandomValues(buf);
  return buf;
}

function bytesToHex(bytes) {
  let out = '';
  for (let i = 0; i < bytes.length; i++) {
    out += bytes[i].toString(16).padStart(2, '0');
  }
  return out;
}

function isNotFoundErr(err) {
  return Boolean(err && (err.name === 'NotFoundError' || err.code === 'ENOENT'));
}

function isNoModAllowedErr(err) {
  return Boolean(err && err.name === 'NoModificationAllowedError');
}

function isTypeMismatchErr(err) {
  return Boolean(err && err.name === 'TypeMismatchError');
}

/** Fixed-capacity 64-entry data-quarantine registry with fail-closed overflow latch (Storage Design §6.4). */
export class QuarantineRegistry {
  constructor(capacity = STORE_QUAR_CAP) {
    this._cap = capacity;
    this._set = new Set();
    this._latched = false;
  }

  get count() {
    return this._set.size;
  }

  get latched() {
    return this._latched;
  }

  mark(key) {
    if (this._set.has(key)) return;
    if (this._set.size >= this._cap) {
      this._latched = true;
      return;
    }
    this._set.add(key);
  }

  has(key) {
    return this._latched || this._set.has(key);
  }
}

/** Strengthen two `{ mode, cls }` gate specs under `none(0) < term(1) < power(2)`, breaking ties by mode. */
function strengthenGate(a, b) {
  if (!a) return b;
  if (!b) return a;
  if (b.cls > a.cls) return b;
  if (a.cls > b.cls) return a;
  return b.mode > a.mode ? b : a;
}

/** Pure edition classifier matching lib/db_mobile/store.aln `classify-edition` & Storage Design §3.2. */
export function classifyEditionValues(
  expEd,
  expName,
  { destRv, creRv, stbRv, slot0Rv, slot1Rv, log1Stat, log1HeadRv = null, filesLv },
) {
  const destOk = destRv.kind === 'ok' ? admdDecode(destRv.bytes, expEd, expName) : null;
  if (destOk !== null) {
    return { state: ED_STATE.DESTROYING, destroyRec: destOk, rec: null };
  }

  const unreadable =
    destRv.kind === 'unreadable' ||
    creRv.kind === 'unreadable' ||
    stbRv.kind === 'unreadable' ||
    slot0Rv.kind === 'unreadable' ||
    slot1Rv.kind === 'unreadable' ||
    log1Stat.kind === 'unreadable' ||
    (log1HeadRv !== null && log1HeadRv.kind === 'unreadable') ||
    filesLv.kind === 'unreadable';

  if (unreadable) {
    return { state: ED_STATE.UNREADABLE_META, destroyRec: null, rec: null };
  }

  const creOk = creRv.kind === 'ok' ? admkDecode(creRv.bytes, expEd, expName) : null;
  const stbOk = stbRv.kind === 'ok' ? admtDecode(stbRv.bytes, expEd, expName) : null;
  const s0Hdr = slot0Rv.kind === 'ok' ? parseAdmnSlotHeader(slot0Rv.bytes) : null;
  const s1Hdr = slot1Rv.kind === 'ok' ? parseAdmnSlotHeader(slot1Rv.bytes) : null;
  let log1Used = log1Stat.kind === 'size' && log1Stat.size > ADML_HEADER_BYTES;
  if (log1Used && log1Stat.size === 100 && log1HeadRv !== null && log1HeadRv.kind === 'ok') {
    const b = log1HeadRv.bytes;
    if (
      b.byteLength >= 6 &&
      b[0] === 0x41 &&
      b[1] === 0x44 &&
      b[2] === 0x4d &&
      b[3] === 0x45 &&
      b[4] === 1 &&
      b[5] === 2
    ) {
      log1Used = false;
    }
  }
  const extraFiles = filesLv.kind === 'ok' && filesLv.files.some((f) => isPostCreateEngineFile(f));
  const evUse =
    s1Hdr !== null ||
    (s0Hdr !== null && s0Hdr.generation >= 2n) ||
    log1Used ||
    extraFiles;

  if (creOk !== null && stbOk !== null) {
    const eq =
      creOk.mode === stbOk.mode &&
      creOk.cls === stbOk.cls &&
      creOk.heapBudget === stbOk.heapBudget;
    return eq
      ? { state: ED_STATE.STABLE, rec: creOk, destroyRec: null }
      : { state: ED_STATE.CORRUPT, rec: null, destroyRec: null };
  }
  if (creOk !== null && !evUse) {
    return { state: ED_STATE.UNSTABLE, rec: creOk, destroyRec: null };
  }
  if (creOk !== null || stbOk !== null || evUse) {
    return { state: ED_STATE.CORRUPT, rec: null, destroyRec: null };
  }
  return { state: ED_STATE.GARBAGE, rec: null, destroyRec: null };
}

/** Pure destruction gate matching lib/db_mobile/store.aln `destroy-gate-class` & Storage Design §5.3 step 2. */
export function resolveDestroyGate(expEd, expName, adapterClass, strongestRootClass, { destRv, creRv, stbRv, slot0Rv, slot1Rv }) {
  if (destRv.kind === 'unreadable') {
    return { ok: false, error: 'persist-failed' };
  }
  if (destRv.kind === 'ok') {
    const dr = admdDecode(destRv.bytes, expEd, expName);
    if (dr !== null) {
      return { ok: true, mode: dr.mode, cls: dr.cls, alreadyDestroying: true };
    }
  }
  const creRec = creRv.kind === 'ok' ? admkDecode(creRv.bytes, expEd, expName) : null;
  const stbRec = stbRv.kind === 'ok' ? admtDecode(stbRv.bytes, expEd, expName) : null;
  const creG = creRec ? { mode: creRec.mode, cls: creRec.cls } : null;
  const stbG = stbRec ? { mode: stbRec.mode, cls: stbRec.cls } : null;
  const s0Unr = slot0Rv.kind === 'unreadable';
  const s1Unr = slot1Rv.kind === 'unreadable';
  const s0H = slot0Rv.kind === 'ok' ? parseAdmnSlotHeader(slot0Rv.bytes) : null;
  const s1H = slot1Rv.kind === 'ok' ? parseAdmnSlotHeader(slot1Rv.bytes) : null;
  const s0G = s0H ? { mode: s0H.mode, cls: s0H.cls } : null;
  const s1G = s1H ? { mode: s1H.mode, cls: s1H.cls } : null;

  const recG = strengthenGate(creG, stbG);
  const allG = strengthenGate(strengthenGate(recG, s0G), s1G);

  if (!s0Unr && !s1Unr && !s0G && !s1G) {
    if (recG && recG.mode === DUR_MODE_NONE) {
      return { ok: true, mode: DUR_MODE_NONE, cls: DUR_CLASS_NONE, alreadyDestroying: false };
    }
    return { ok: true, mode: DUR_MODE_FULL, cls: adapterClass, alreadyDestroying: false };
  }
  if (!s0Unr && !s1Unr) {
    const g = allG || { mode: DUR_MODE_FULL, cls: adapterClass };
    return { ok: true, mode: g.mode, cls: g.cls, alreadyDestroying: false };
  }
  if (allG) {
    return { ok: true, mode: allG.mode, cls: allG.cls, alreadyDestroying: false };
  }
  return { ok: true, mode: DUR_MODE_FULL, cls: strongestRootClass, alreadyDestroying: false };
}

/**
 * Per-open-database OPFS file handle manager:
 * - Up to 3 pinned handles (`manifest.0`, `manifest.1`, active log)
 * - 16-LRU cache of non-pinned FileSystemSyncAccessHandles (<= 20 handles total)
 * - 448-entry succeeded early-flush table
 * - Immediate handle poisoning + edition quarantine + `.write-failed` on any failed write/flush
 * - 0 flushes in `none` mode.
 */
export class OpfsDbSession {
  constructor(adapter, { name, encName, edId, edDirHandle, lockLease, durMode, durClass, heapBudget }) {
    this._adapter = adapter;
    this.name = name;
    this.encName = encName;
    this.edId = edId;
    this.edDir = edDirHandle;
    this._lockLease = lockLease;
    this.durMode = durMode;
    this.durClass = durClass;
    this.heapBudget = heapBudget;

    /** @type {Map<string, { handle: any, size: number, dirty: boolean }>} */
    this._pinned = new Map();
    /** @type {Map<string, { handle: any, size: number, dirty: boolean }>} */
    this._cache = new Map(); // Insertion order = LRU (oldest first, newest last)
    /** @type {Set<string>} */
    this._earlyFlushed = new Set(); // Insertion order = oldest first, max 448
    this._activeLogName = null;
    this.onLogFlushed = null;
    this._poisoned = false;
    this._closed = false;
  }

  get poisoned() {
    return this._poisoned;
  }

  get closed() {
    return this._closed;
  }

  get openHandleCount() {
    return this._pinned.size + this._cache.size;
  }

  get cachedHandleCount() {
    return this._cache.size;
  }

  get earlyFlushCount() {
    return this._earlyFlushed.size;
  }

  get quarantineKey() {
    return `${this.encName}/${this.edId}`;
  }

  /** Poison handle, quarantine edition in 64-entry registry, and best-effort write `.write-failed`. */
  async poisonAndQuarantine(writeRecord = true) {
    this._poisoned = true;
    this._adapter.quarantineRegistry.mark(this.quarantineKey);
    if (writeRecord) {
      await this._adapter.bestEffortWriteFailed(this.edDir, this.edId, this.encName);
    }
  }

  async _openSyncHandle(fname, create = false) {
    let fh;
    try {
      fh = await this.edDir.getFileHandle(fname, { create });
    } catch (err) {
      if (isNotFoundErr(err)) throw new AlienDBError('not-found', `missing file ${fname}`);
      throw new AlienDBError('persist-failed', `cannot open file ${fname}: ${err?.message || err}`);
    }
    try {
      const sh = await fh.createSyncAccessHandle();
      const size = sh.getSize();
      return { handle: sh, size, dirty: false };
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `OPFS sync access handle locked for ${fname}`);
      }
      throw new AlienDBError('persist-failed', `createSyncAccessHandle failed for ${fname}: ${err?.message || err}`);
    }
  }

  _recordEarlyFlush(fname) {
    if (this._earlyFlushed.has(fname)) {
      this._earlyFlushed.delete(fname);
    } else if (this._earlyFlushed.size >= STORE_EARLY_FLUSH_CAP) {
      const oldest = this._earlyFlushed.values().next().value;
      this._earlyFlushed.delete(oldest);
    }
    this._earlyFlushed.add(fname);
  }

  /** Pin a core file (`manifest.0`, `manifest.1`, or active log). */
  async pinFile(fname, create = false) {
    if (this._pinned.has(fname)) return this._pinned.get(fname);
    if (this._cache.has(fname)) {
      const ent = this._cache.get(fname);
      this._cache.delete(fname);
      this._pinned.set(fname, ent);
      return ent;
    }
    const ent = await this._openSyncHandle(fname, create);
    this._pinned.set(fname, ent);
    return ent;
  }

  /** Switch the pinned active log handle (closing/flushing prior active log if different). */
  async setActiveLog(logName, create = false) {
    if (this._activeLogName && this._activeLogName !== logName && this._pinned.has(this._activeLogName)) {
      const oldName = this._activeLogName;
      const oldEnt = this._pinned.get(oldName);
      this._pinned.delete(oldName);
      try {
        if (oldEnt.dirty && this.durMode !== DUR_MODE_NONE && !this._poisoned) {
          oldEnt.handle.flush();
          oldEnt.dirty = false;
          if (typeof this.onLogFlushed === 'function') {
            this.onLogFlushed(oldName);
          }
        }
      } catch (err) {
        try { oldEnt.handle.close(); } catch { /* ignore */ }
        await this.poisonAndQuarantine(true);
        throw new AlienDBError('persist-failed', `flush failed rotating active log ${oldName}: ${err?.message || err}`);
      }
      try { oldEnt.handle.close(); } catch { /* ignore */ }
    }
    this._activeLogName = logName;
    return await this.pinFile(logName, create);
  }

  /** Acquire a handle through pinned set or 16-LRU cache (with dirty-eviction early flush!). */
  async _acquireHandle(fname, create = false) {
    if (this._pinned.has(fname)) {
      return this._pinned.get(fname);
    }
    if (this._cache.has(fname)) {
      const ent = this._cache.get(fname);
      this._cache.delete(fname);
      this._cache.set(fname, ent);
      return ent;
    }
    if (this._cache.size >= STORE_HANDLE_CACHE_CAP) {
      const evName = this._cache.keys().next().value;
      const evEnt = this._cache.get(evName);
      this._cache.delete(evName);
      const needEarlyFlush = evEnt.dirty && this.durMode !== DUR_MODE_NONE;
      if (needEarlyFlush) {
        if (this._poisoned) {
          try { evEnt.handle.close(); } catch { /* ignore */ }
          throw new AlienDBError('persist-failed', 'handle poisoned during eviction');
        }
        try {
          evEnt.handle.flush();
          evEnt.dirty = false;
          this._recordEarlyFlush(evName);
        } catch (err) {
          try { evEnt.handle.close(); } catch { /* ignore */ }
          await this.poisonAndQuarantine(true);
          throw new AlienDBError('persist-failed', `early flush failed for ${evName}: ${err?.message || err}`);
        }
      }
      try { evEnt.handle.close(); } catch { /* ignore */ }
    }
    const ent = await this._openSyncHandle(fname, create);
    this._cache.set(fname, ent);
    return ent;
  }

  /** Read entire file bytes (or slice) through pinned/LRU handle. */
  async readFile(fname) {
    const ent = await this._acquireHandle(fname, false);
    const sz = ent.handle.getSize();
    const out = new Uint8Array(sz);
    if (sz > 0) {
      const n = ent.handle.read(out, { at: 0 });
      if (n !== sz) {
        throw new AlienDBError('persist-failed', `short read on ${fname}: ${n} !== ${sz}`);
      }
    }
    return out;
  }

  /** Append frame bytes at adapter-tracked end of logName in LSN order (Storage Design §7.2). */
  async appendLog(logName, frameBytes) {
    if (this._poisoned) {
      throw new AlienDBError('persist-failed', 'cannot append to poisoned handle');
    }
    const ent = await this.setActiveLog(logName, false);
    const at = ent.size;
    let written;
    try {
      written = ent.handle.write(frameBytes, { at });
    } catch (err) {
      // Plain write/append failure poisons this handle only; quarantine is reserved for flush failures (§3.4, §6.4).
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `log append failed for ${logName}: ${err?.message || err}`);
    }
    if (written !== frameBytes.byteLength) {
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `short log append for ${logName}: ${written} !== ${frameBytes.byteLength}`);
    }
    ent.size = at + written;
    ent.dirty = true;
    this._earlyFlushed.delete(logName);
    this._adapter.recordBytesWritten(written);
    return ent.size;
  }

  /** Write a complete new file (log header, segment, etc.) through LRU/pinned handle. */
  async writeFile(fname, bytes, { pin = false, truncate = true } = {}) {
    if (this._poisoned) {
      throw new AlienDBError('persist-failed', 'cannot write to poisoned handle');
    }
    const ent = pin ? await this.pinFile(fname, true) : await this._acquireHandle(fname, true);
    let written;
    try {
      if (truncate && ent.size > 0) {
        ent.handle.truncate(0);
        ent.size = 0;
      }
      written = bytes.byteLength === 0 ? 0 : ent.handle.write(bytes, { at: 0 });
    } catch (err) {
      // Plain write failure poisons this handle only; quarantine is reserved for flush failures (§3.4, §6.4).
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `write failed for ${fname}: ${err?.message || err}`);
    }
    if (written !== bytes.byteLength) {
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `short write for ${fname}: ${written} !== ${bytes.byteLength}`);
    }
    ent.size = written;
    ent.dirty = true;
    this._earlyFlushed.delete(fname);
    this._adapter.recordBytesWritten(written);
  }

  /** Write a bounded <= 1 MiB chunk at byte offset `off`, truncating ONLY when `off === 0` (Design §6.2). */
  async writeFileChunk(fname, off, bytes) {
    if (this._poisoned) {
      throw new AlienDBError('persist-failed', 'cannot write chunk to poisoned handle');
    }
    if (!Number.isSafeInteger(off) || off < 0) {
      throw new AlienDBError('bad-argument', `invalid chunk offset ${off}`);
    }
    const ent = await this._acquireHandle(fname, off === 0);
    if (off > 0 && off > ent.size) {
      throw new AlienDBError('bad-argument', `chunk offset ${off} exceeds current file size ${ent.size}`);
    }
    let written;
    try {
      if (off === 0 && ent.size > 0) {
        ent.handle.truncate(0);
        ent.size = 0;
      }
      written = bytes.byteLength === 0 ? 0 : ent.handle.write(bytes, { at: off });
    } catch (err) {
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `chunk write failed for ${fname}: ${err?.message || err}`);
    }
    if (written !== bytes.byteLength) {
      this._poisoned = true;
      throw new AlienDBError('persist-failed', `short chunk write for ${fname}: ${written} !== ${bytes.byteLength}`);
    }
    const end = off + written;
    if (end > ent.size) ent.size = end;
    ent.dirty = true;
    this._earlyFlushed.delete(fname);
    this._adapter.recordBytesWritten(written);
    return ent.size;
  }

  /** Overwrite a manifest slot (`manifest.0` or `manifest.1`) in place and optionally flush. */
  async writeManifestSlot(slotIdx, slotBytes, flush = true) {
    const fname = slotIdx === 0 ? 'manifest.0' : 'manifest.1';
    await this.writeFile(fname, slotBytes, { pin: true, truncate: false });
    if (flush) {
      await this.flushFile(fname);
    }
  }

  /**
   * Flush a file (no-op in `none` mode; uses succeeded early-flush table when already cleanly flushed).
   * If `this._poisoned` is already true (prior failed write/flush), ALWAYS fails immediately even during
   * trap drain so we never re-flush clean cached pages and suppress `durability-lost` (§3.4, §6.4).
   */
  async flushFile(fname, { allowDuringDrain = false } = {}) {
    if (this.durMode === DUR_MODE_NONE) return false;
    if (this._poisoned) {
      throw new AlienDBError(
        'persist-failed',
        `handle poisoned before ${allowDuringDrain ? 'drain ' : ''}flush of ${fname}`,
      );
    }
    const ent = this._pinned.get(fname) || this._cache.get(fname);
    if (!ent && this._earlyFlushed.has(fname)) {
      this._earlyFlushed.delete(fname);
      return false;
    }
    const target = ent || (await this._acquireHandle(fname, false));
    if (!target.dirty && this._earlyFlushed.has(fname)) {
      this._earlyFlushed.delete(fname);
      return false;
    }
    try {
      target.handle.flush();
      target.dirty = false;
      this._earlyFlushed.delete(fname);
      return true;
    } catch (err) {
      await this.poisonAndQuarantine(true);
      throw new AlienDBError('persist-failed', `flush failed for ${fname}: ${err?.message || err}`);
    }
  }

  /** Close handle if open, delete file via removeEntry, and invalidate free-space sample (Storage Design §3.3, §7.4). */
  async deleteFile(fname) {
    if (this._poisoned) {
      throw new AlienDBError('poisoned', `refusing to delete ${fname} on poisoned session`);
    }
    if (
      typeof fname !== 'string' ||
      fname.length === 0 ||
      fname === 'manifest.0' ||
      fname === 'manifest.1' ||
      fname === 'genesis.adms' ||
      fname === '.lock' ||
      fname === '.stable' ||
      fname === '.destroying' ||
      fname.startsWith('.') ||
      (this._activeLogName && fname === this._activeLogName)
    ) {
      throw new AlienDBError('bad-arg', `refusing to delete protected file: ${fname}`);
    }
    if (this._pinned.has(fname)) {
      const ent = this._pinned.get(fname);
      this._pinned.delete(fname);
      try { ent.handle.close(); } catch { /* ignore */ }
    }
    if (this._cache.has(fname)) {
      const ent = this._cache.get(fname);
      this._cache.delete(fname);
      try { ent.handle.close(); } catch { /* ignore */ }
    }
    this._earlyFlushed.delete(fname);
    try {
      await this.edDir.removeEntry(fname);
    } catch (err) {
      if (!isNotFoundErr(err)) {
        throw new AlienDBError('persist-failed', `deleteFile failed for ${fname}: ${err?.message || err}`);
      }
    }
    this._adapter.invalidateSpaceSample();
  }

  /** List engine files inside the active edition directory (filtering out adapter `.` records). */
  async listEngineFiles() {
    const out = [];
    for await (const [name] of this.edDir.entries()) {
      if (isEngineFileName(name)) out.push(name);
    }
    return out;
  }

  /** Close all open handles (pinned + LRU) and clear early-flush table. Does NOT release lock yet unless releaseLock=true. */
  closeHandles() {
    for (const ent of this._pinned.values()) {
      try { ent.handle.close(); } catch { /* ignore */ }
    }
    this._pinned.clear();
    for (const ent of this._cache.values()) {
      try { ent.handle.close(); } catch { /* ignore */ }
    }
    this._cache.clear();
    this._earlyFlushed.clear();
    this._activeLogName = null;
  }

  /** Close all handles and release the Web Lock (awaiting browser Web Lock release). */
  async close() {
    if (this._closed) return;
    this._closed = true;
    this.closeHandles();
    if (this._lockLease) {
      const lease = this._lockLease;
      this._lockLease = null;
      await lease.release();
    }
  }
}

export class OpfsAdapter {
  /**
   * @param {{
   *   storage?: any,
   *   locks?: any,
   *   randomBytes?: (n: number) => Uint8Array,
   *   nowMs?: () => number,
   *   durabilityClass?: number,
   *   strongestRootClass?: number,
   * }} [provider]
   */
  constructor(provider = {}) {
    this._storage = provider.storage ?? globalThis.navigator?.storage;
    this._locks = provider.locks ?? globalThis.navigator?.locks;
    this._randomBytes = provider.randomBytes ?? defaultRandomBytes;
    this._nowMs = provider.nowMs ?? (() => Date.now());
    this._durabilityClass = provider.durabilityClass ?? DUR_CLASS_TERM;
    this._strongestRootClass = provider.strongestRootClass ?? DUR_CLASS_TERM;

    this.quarantineRegistry = new QuarantineRegistry(STORE_QUAR_CAP);
    this._heldLocks = new Set();

    // 1-second navigator.storage.estimate() cache (Storage Design §7.4).
    this._spaceCache = null; // { freeBytes: bigint, sampledAt: number }
    this._writtenSinceSample = 0n;
  }

  get durabilityClass() {
    return this._durabilityClass;
  }

  get strongestRootClass() {
    return this._strongestRootClass;
  }

  // -------------------------------------------------------------------------
  // Space Admission Cache (§7.4)
  // -------------------------------------------------------------------------

  recordBytesWritten(n) {
    if (n > 0) this._writtenSinceSample += BigInt(n);
  }

  invalidateSpaceSample() {
    this._spaceCache = null;
    this._writtenSinceSample = 0n;
  }

  /** Sample free space `quota - usage` via BigInt clamped to [0, 2^60 - 1] (invalid/rejected = 0n). */
  async sampleFreeSpace(force = false) {
    const now = this._nowMs();
    if (!force && this._spaceCache && now - this._spaceCache.sampledAt < SPACE_SAMPLE_TTL_MS) {
      const rem = this._spaceCache.freeBytes - this._writtenSinceSample;
      return rem > 0n ? rem : 0n;
    }

    let freeBytes = 0n;
    try {
      if (this._storage && typeof this._storage.estimate === 'function') {
        const est = await this._storage.estimate();
        if (est && est.quota !== undefined && est.usage !== undefined) {
          const q = typeof est.quota === 'bigint' ? est.quota : Number.isFinite(est.quota) && est.quota >= 0 ? BigInt(Math.floor(est.quota)) : -1n;
          const u = typeof est.usage === 'bigint' ? est.usage : Number.isFinite(est.usage) && est.usage >= 0 ? BigInt(Math.floor(est.usage)) : -1n;
          if (q >= 0n && u >= 0n) {
            const diff = q - u;
            freeBytes = diff <= 0n ? 0n : diff > U60_MAX ? U60_MAX : diff;
          }
        }
      }
    } catch {
      freeBytes = 0n;
    }

    this._spaceCache = { freeBytes, sampledAt: this._nowMs() };
    this._writtenSinceSample = 0n;
    return freeBytes;
  }

  // -------------------------------------------------------------------------
  // Web Lock Exclusion (§7.3)
  // -------------------------------------------------------------------------

  async acquireNameLock(encName) {
    if (!this._locks || typeof this._locks.request !== 'function') {
      throw new AlienDBError('unsupported-platform', 'Web Locks API unavailable');
    }
    if (this._heldLocks.has(encName)) {
      throw new AlienDBError('locked', `database ${encName} is already locked in this Worker`);
    }
    const lockName = `${OPFS_ROOT_DIR}/${encName}`;
    return await new Promise((resolve, reject) => {
      let releaseFn = null;
      let acquired = false;
      const lockPromise = this._locks.request(lockName, { mode: 'exclusive', ifAvailable: true }, (lock) => {
        if (!lock) {
          reject(new AlienDBError('locked', `database ${encName} is locked by another context`));
          return;
        }
        acquired = true;
        this._heldLocks.add(encName);
        return new Promise((done) => {
          releaseFn = async () => {
            this._heldLocks.delete(encName);
            done();
            try {
              await lockPromise;
            } catch {
              // Ignore lock teardown errors.
            }
          };
          resolve({
            lockName,
            release: async () => {
              if (releaseFn) {
                const fn = releaseFn;
                releaseFn = null;
                await fn();
              }
            },
          });
        });
      });
      lockPromise.catch((err) => {
        if (!acquired) {
          reject(
            err instanceof AlienDBError
              ? err
              : new AlienDBError('persist-failed', `Web Lock request failed: ${err?.message || err}`),
          );
        }
      });
    });
  }

  // -------------------------------------------------------------------------
  // Low-Level OPFS Helpers (Fail-Closed & Restart-After-Removal)
  // -------------------------------------------------------------------------

  async _getRootDir(create = false) {
    if (!this._storage || typeof this._storage.getDirectory !== 'function') {
      throw new AlienDBError('unsupported-platform', 'OPFS getDirectory unavailable');
    }
    const opfsRoot = await this._storage.getDirectory();
    try {
      return await opfsRoot.getDirectoryHandle(OPFS_ROOT_DIR, { create });
    } catch (err) {
      if (isNotFoundErr(err)) return null;
      if (isTypeMismatchErr(err)) {
        throw new AlienDBError('database-corrupt', 'storage root path holds a non-directory entry');
      }
      throw new AlienDBError('persist-failed', `failed to open storage root: ${err?.message || err}`);
    }
  }

  async _getNameDir(rootDir, encName, create = false, isCreateOp = false) {
    try {
      return await rootDir.getDirectoryHandle(encName, { create });
    } catch (err) {
      if (isNotFoundErr(err)) return null;
      if (isTypeMismatchErr(err)) {
        throw new AlienDBError(
          isCreateOp ? 'exists' : 'database-corrupt',
          `name path ${encName} holds a non-directory entry`,
        );
      }
      throw new AlienDBError('persist-failed', `failed to access name dir ${encName}: ${err?.message || err}`);
    }
  }

  async _readFileVal(dirHandle, fname, opts = null) {
    const exactBytes = typeof opts === 'number' ? opts : (opts?.exactBytes ?? null);
    const maxBytes = typeof opts === 'object' && opts !== null ? (opts.maxBytes ?? null) : null;
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: false });
    } catch (err) {
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `file ${fname} locked by another sync access handle`);
      }
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    try {
      const sz = sh.getSize();
      if ((exactBytes !== null && sz !== exactBytes) || (maxBytes !== null && sz > maxBytes)) {
        // Bounded check for fixed-size slots and small adapter records: avoid giant allocations.
        return { kind: 'ok', bytes: new Uint8Array(0), actualSize: sz };
      }
      const buf = new Uint8Array(sz);
      if (sz > 0) {
        const n = sh.read(buf, { at: 0 });
        if (n !== sz) return { kind: 'unreadable' };
      }
      return { kind: 'ok', bytes: buf, actualSize: sz };
    } catch (err) {
      return { kind: 'unreadable', err };
    } finally {
      try { sh.close(); } catch { /* ignore */ }
    }
  }

  async _openChunkReader(dirHandle, fname) {
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: false });
    } catch (err) {
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `file ${fname} locked by another sync access handle`);
      }
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    const totalSize = sh.getSize();
    return {
      kind: 'ok',
      totalSize,
      readAt(off, maxLen) {
        if (off >= totalSize) return new Uint8Array(0);
        const want = Math.min(maxLen, totalSize - off);
        const buf = new Uint8Array(want);
        const n = sh.read(buf, { at: off });
        if (n !== want) return null;
        return buf;
      },
      close() {
        try { sh.close(); } catch { /* ignore */ }
      },
    };
  }

  async _readFileChunk(dirHandle, fname, off, maxLen) {
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: false });
    } catch (err) {
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `file ${fname} locked by another sync access handle`);
      }
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    try {
      const sz = sh.getSize();
      if (off >= sz) {
        return { kind: 'ok', bytes: new Uint8Array(0), totalSize: sz, done: true };
      }
      const want = Math.min(maxLen, sz - off);
      const buf = new Uint8Array(want);
      const n = sh.read(buf, { at: off });
      if (n !== want) return { kind: 'unreadable' };
      return { kind: 'ok', bytes: buf, totalSize: sz, done: off + n >= sz };
    } catch (err) {
      return { kind: 'unreadable', err };
    } finally {
      try { sh.close(); } catch { /* ignore */ }
    }
  }

  async _statFileVal(dirHandle, fname) {
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: false });
    } catch (err) {
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `file ${fname} locked by another sync access handle`);
      }
      if (isNotFoundErr(err)) return { kind: 'absent' };
      return { kind: 'unreadable', err };
    }
    try {
      return { kind: 'size', size: sh.getSize() };
    } catch (err) {
      return { kind: 'unreadable', err };
    } finally {
      try { sh.close(); } catch { /* ignore */ }
    }
  }

  async _listDirVal(dirHandle) {
    try {
      const files = [];
      for await (const [name] of dirHandle.entries()) {
        files.push(name);
      }
      return { kind: 'ok', files };
    } catch (err) {
      return { kind: 'unreadable', err };
    }
  }

  /** Write a file via fresh SyncAccessHandle, optionally flushing it. */
  async _writeOneShot(dirHandle, fname, bytes, { flush = true, deleteOnFlushError = false } = {}) {
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: true });
    } catch (err) {
      throw new AlienDBError('persist-failed', `create file ${fname} failed: ${err?.message || err}`);
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) {
        throw new AlienDBError('locked', `OPFS handle locked for ${fname}`);
      }
      throw new AlienDBError('persist-failed', `open sync handle ${fname} failed: ${err?.message || err}`);
    }
    let caughtErr = null;
    let flushFailed = false;
    try {
      if (sh.getSize() > 0) sh.truncate(0);
      let written;
      try {
        written = bytes.byteLength === 0 ? 0 : sh.write(bytes, { at: 0 });
      } catch (err) {
        throw new AlienDBError('persist-failed', `write failed on ${fname}: ${err?.message || err}`, 0, {
          writeFailed: true,
          quotaExceeded: err?.name === 'QuotaExceededError',
          cause: err,
        });
      }
      if (written !== bytes.byteLength) {
        throw new AlienDBError('persist-failed', `short write on ${fname}: ${written} !== ${bytes.byteLength}`);
      }
      this.recordBytesWritten(written);
      if (flush) {
        try {
          sh.flush();
        } catch (err) {
          flushFailed = true;
          throw new AlienDBError('persist-failed', `flush failed on ${fname}: ${err?.message || err}`, 0, {
            flushFailed: true,
            quotaExceeded: err?.name === 'QuotaExceededError',
            cause: err,
          });
        }
      }
    } catch (err) {
      caughtErr =
        err instanceof AlienDBError
          ? err
          : new AlienDBError('persist-failed', `write failed on ${fname}: ${err?.message || err}`, 0, { cause: err });
    } finally {
      try { sh.close(); } catch { /* ignore */ }
    }
    if (caughtErr) {
      if (flushFailed && deleteOnFlushError) {
        try { await dirHandle.removeEntry(fname); } catch { /* best-effort */ }
      }
      throw caughtErr;
    }
  }

  /** Flush an existing file through a fresh SyncAccessHandle (Web barrier W3). */
  async _flushExisting(dirHandle, fname) {
    let fh;
    try {
      fh = await dirHandle.getFileHandle(fname, { create: false });
    } catch (err) {
      throw new AlienDBError('persist-failed', `barrier open ${fname} failed: ${err?.message || err}`, 0, {
        flushFailed: true,
      });
    }
    let sh;
    try {
      sh = await fh.createSyncAccessHandle();
    } catch (err) {
      if (isNoModAllowedErr(err)) throw new AlienDBError('locked', `OPFS handle locked for ${fname}`);
      throw new AlienDBError('persist-failed', `barrier handle ${fname} failed: ${err?.message || err}`, 0, {
        flushFailed: true,
      });
    }
    try {
      sh.flush();
    } catch (err) {
      throw new AlienDBError('persist-failed', `barrier flush ${fname} failed: ${err?.message || err}`, 0, {
        flushFailed: true,
        cause: err,
      });
    } finally {
      try { sh.close(); } catch { /* ignore */ }
    }
  }

  /** Best-effort write `.write-failed` (ADMF with bootKnown=false on Web) without throwing. */
  async bestEffortWriteFailed(edDir, edId, encName) {
    try {
      const bytes = admfEncode({ bootKnown: false, bootId: '', edId, encName });
      try { await edDir.removeEntry('.write-failed'); } catch { /* ignore */ }
      await this._writeOneShot(edDir, '.write-failed', bytes, { flush: true });
    } catch {
      // Storage Design §6.4: ignore errors when writing .write-failed.
    }
  }

  /** Classify one edition directory under Storage Design §3.2. */
  async inspectEdition(edDirHandle, edDirName, encName) {
    const edId = edDirName.slice(3);
    const recBound = { maxBytes: ADAPTER_RECORD_MAX_BYTES };
    const destRv = await this._readFileVal(edDirHandle, '.destroying', recBound);
    const destOk = destRv.kind === 'ok' ? admdDecode(destRv.bytes, edId, encName) : null;
    if (destOk !== null) {
      return {
        edDirName,
        edId,
        edDir: edDirHandle,
        state: ED_STATE.DESTROYING,
        destroyRec: destOk,
        rec: null,
        destRv,
        creRv: { kind: 'absent' },
        stbRv: { kind: 'absent' },
        slot0Rv: { kind: 'absent' },
        slot1Rv: { kind: 'absent' },
      };
    }

    const creRv = await this._readFileVal(edDirHandle, '.created', recBound);
    const stbRv = await this._readFileVal(edDirHandle, '.stable', recBound);
    const slot0Rv = await this._readFileVal(edDirHandle, 'manifest.0', ADMN_SLOT_BYTES);
    const slot1Rv = await this._readFileVal(edDirHandle, 'manifest.1', ADMN_SLOT_BYTES);
    const log1Stat = await this._statFileVal(edDirHandle, 'log-1.adml');
    const log1HeadRv =
      log1Stat.kind === 'size' && log1Stat.size === 100
        ? await this._readFileVal(edDirHandle, 'log-1.adml', 100)
        : null;
    const filesLv = await this._listDirVal(edDirHandle);

    const cls = classifyEditionValues(edId, encName, {
      destRv,
      creRv,
      stbRv,
      slot0Rv,
      slot1Rv,
      log1Stat,
      log1HeadRv,
      filesLv,
    });

    return {
      edDirName,
      edId,
      edDir: edDirHandle,
      state: cls.state,
      rec: cls.rec,
      destroyRec: cls.destroyRec,
      destRv,
      creRv,
      stbRv,
      slot0Rv,
      slot1Rv,
      log1Stat,
      filesLv,
    };
  }

  /** Stream-enumerate and classify all editions inside nameDir. Rejects non-edition stray dirs/files conservatively. */
  async classifyNameDir(nameDir, encName) {
    const editions = [];
    let entries;
    try {
      entries = [];
      for await (const [entryName, handle] of nameDir.entries()) {
        entries.push([entryName, handle]);
      }
    } catch (err) {
      throw new AlienDBError('persist-failed', `cannot list name directory ${encName}: ${err?.message || err}`);
    }

    for (const [entryName, handle] of entries) {
      if (!isValidEditionDir(entryName)) {
        continue;
      }
      if (handle.kind !== 'directory') {
        throw new AlienDBError('database-corrupt', `edition entry ${entryName} is not a directory`);
      }
      editions.push(await this.inspectEdition(handle, entryName, encName));
    }
    return editions;
  }

  /**
   * Delete every entry inside dirHandle, restarting directory iteration after EACH removal (Storage Design §7.1).
   * If `keepName` is provided, skips removing that file during the sweep.
   * Stray subdirectories / wrong-type entries inside an edition directory fail with `database-corrupt` (§3.2).
   */
  async _removeDirEntriesRestarting(dirHandle, keepName = null) {
    for (;;) {
      let target = null;
      let targetKind = 'file';
      for await (const [entryName, handle] of dirHandle.entries()) {
        if (keepName !== null && entryName === keepName) continue;
        target = entryName;
        targetKind = handle?.kind ?? 'file';
        break;
      }
      if (target === null) break;
      if (targetKind !== 'file') {
        throw new AlienDBError(
          'database-corrupt',
          `unexpected non-file entry ${target} inside edition directory`,
        );
      }
      try {
        await dirHandle.removeEntry(target, { recursive: false });
      } catch (err) {
        if (!isNotFoundErr(err)) {
          if (err?.name === 'InvalidModificationError' || isTypeMismatchErr(err)) {
            throw new AlienDBError(
              'database-corrupt',
              `unexpected non-file entry ${target}: ${err?.message || err}`,
            );
          }
          throw new AlienDBError('persist-failed', `removeEntry(${target}) failed: ${err?.message || err}`);
        }
      }
      this.invalidateSpaceSample();
    }
  }

  /** Remove a garbage edition directory (restarting iteration after each removal). */
  async removeGarbageEdition(nameDir, ed) {
    await this._removeDirEntriesRestarting(ed.edDir, null);
    try {
      await nameDir.removeEntry(ed.edDirName, { recursive: false });
    } catch (err) {
      if (!isNotFoundErr(err)) {
        throw new AlienDBError('persist-failed', `failed removing garbage edition ${ed.edDirName}: ${err?.message || err}`);
      }
    }
    this.invalidateSpaceSample();
  }

  /**
   * Finish destroying a `destroying` edition (Storage Design §5 / §7.1).
   * Checks class gate, runs destruction barrier (flush `.destroying`), deletes `.created` first,
   * then all remaining files except `.destroying`, then `.destroying` and the empty edition dir.
   */
  async finishDestroyingEdition(nameDir, ed, { skipBarrier = false } = {}) {
    const rec = ed.destroyRec;
    if (rec.mode !== DUR_MODE_NONE && this._durabilityClass < rec.cls) {
      throw new AlienDBError(
        'durability-unavailable',
        `adapter class ${this._durabilityClass} weaker than destroying edition class ${rec.cls}`,
      );
    }
    if (rec.mode !== DUR_MODE_NONE && !skipBarrier) {
      await this._flushExisting(ed.edDir, '.destroying');
    }

    // Delete .created first so nothing openable survives before .destroying is removed.
    try {
      await ed.edDir.removeEntry('.created');
      this.invalidateSpaceSample();
    } catch (err) {
      if (!isNotFoundErr(err)) {
        throw new AlienDBError('persist-failed', `failed removing .created: ${err?.message || err}`);
      }
    }

    // Remove all other entries while .destroying still stands (restarting iteration after every removal).
    await this._removeDirEntriesRestarting(ed.edDir, '.destroying');

    // Finally delete .destroying and the empty edition directory.
    try {
      await ed.edDir.removeEntry('.destroying');
    } catch (err) {
      if (!isNotFoundErr(err)) {
        throw new AlienDBError('persist-failed', `failed removing .destroying: ${err?.message || err}`);
      }
    }
    try {
      await nameDir.removeEntry(ed.edDirName, { recursive: false });
    } catch (err) {
      if (!isNotFoundErr(err)) {
        throw new AlienDBError('persist-failed', `failed removing edition dir ${ed.edDirName}: ${err?.message || err}`);
      }
    }
    this.invalidateSpaceSample();
  }

  // -------------------------------------------------------------------------
  // S4 Creation Protocol (Storage Design §5.1, §7.1)
  // -------------------------------------------------------------------------

  /**
   * Execute OPFS creation steps 2..6 after the engine has validated schema & produced initial files.
   * `initialFiles`: `{ genesisBytes, log1HeaderBytes, manifest0Bytes }`.
   */
  async createEdition(name, initialFiles, { mode, cls, heapBudget }) {
    const encName = encodeDbName(name);
    const lock = await this.acquireNameLock(encName);
    try {
      const rootDir = await this._getRootDir(true);
      const nameDir = await this._getNameDir(rootDir, encName, true, true);
      const editions = await this.classifyNameDir(nameDir, encName);

      for (const ed of editions) {
        if (ed.state === ED_STATE.UNREADABLE_META) {
          throw new AlienDBError('persist-failed', 'unreadable edition metadata blocks creation');
        }
        if (
          ed.state === ED_STATE.STABLE ||
          ed.state === ED_STATE.UNSTABLE ||
          ed.state === ED_STATE.CORRUPT
        ) {
          throw new AlienDBError('exists', `database ${name} already exists`);
        }
      }

      // Clean destroying and garbage editions (restarting after each removal).
      for (const ed of editions) {
        if (ed.state === ED_STATE.DESTROYING) {
          await this.finishDestroyingEdition(nameDir, ed);
        }
      }
      for (const ed of editions) {
        if (ed.state === ED_STATE.GARBAGE) {
          await this.removeGarbageEdition(nameDir, ed);
        }
      }

      const edId = bytesToHex(this._randomBytes(8));
      const edDirName = `ed-${edId}`;
      const edDir = await nameDir.getDirectoryHandle(edDirName, { create: true });
      const doFlush = mode !== DUR_MODE_NONE;

      // Step 4: write initial files (slot 1 structurally invalid) and flush each (except none).
      await this._writeOneShot(edDir, 'genesis.adms', initialFiles.genesisBytes, { flush: doFlush });
      await this._writeOneShot(edDir, 'log-1.adml', initialFiles.log1HeaderBytes, { flush: doFlush });
      await this._writeOneShot(edDir, 'manifest.0', initialFiles.manifest0Bytes, { flush: doFlush });
      await this._writeOneShot(edDir, 'manifest.1', new Uint8Array(0), { flush: doFlush });

      // Step 5 & 6: write .created (ADMK) and .stable (ADMT) and flush (except none).
      // Any creation flush failure after .created is written MUST quarantine the edition (§6.4).
      const creRec = { mode, cls, heapBudget, edId, encName };
      try {
        await this._writeOneShot(edDir, '.created', admkEncode(creRec), { flush: doFlush });
        await this._writeOneShot(edDir, '.stable', admtEncode(creRec), { flush: doFlush });
      } catch (err) {
        if (err?.details?.flushFailed) {
          this.quarantineRegistry.mark(`${encName}/${edId}`);
          await this.bestEffortWriteFailed(edDir, edId, encName);
        }
        throw err;
      }

      return { edId, encName };
    } finally {
      await lock.release();
    }
  }

  // -------------------------------------------------------------------------
  // S7 / S8 Open Prepare & Creation Barrier (Storage Design §5.2, §7.1)
  // -------------------------------------------------------------------------

  /**
   * Lock name, classify editions, clean garbage/destroying if allowed, check `.write-failed` quarantine,
   * and read manifest slots. Returns an open context holding the Web Lock (caller MUST close/release!).
   */
  async openPrepare(name) {
    const encName = encodeDbName(name);
    const lock = await this.acquireNameLock(encName);
    let handedOff = false;
    try {
      const rootDir = await this._getRootDir(false);
      if (!rootDir) {
        throw new AlienDBError('not-found', `database ${name} not found`);
      }
      const nameDir = await this._getNameDir(rootDir, encName, false, false);
      if (!nameDir) {
        throw new AlienDBError('not-found', `database ${name} not found`);
      }

      const editions = await this.classifyNameDir(nameDir, encName);
      const nonGarbage = editions.filter((e) => e.state !== ED_STATE.GARBAGE);
      const garbage = editions.filter((e) => e.state === ED_STATE.GARBAGE);

      if (nonGarbage.length > 1) {
        throw new AlienDBError('database-corrupt', `multiple non-garbage editions found for ${name}`);
      }
      if (nonGarbage.length === 0) {
        for (const g of garbage) {
          await this.removeGarbageEdition(nameDir, g);
        }
        throw new AlienDBError('not-found', `database ${name} not found`);
      }

      const ed = nonGarbage[0];
      if (ed.state === ED_STATE.UNREADABLE_META) {
        throw new AlienDBError('persist-failed', `unreadable edition metadata for ${name}`);
      }
      if (ed.state === ED_STATE.CORRUPT) {
        throw new AlienDBError('database-corrupt', `corrupt edition for ${name}`);
      }
      if (ed.state === ED_STATE.DESTROYING) {
        await this.finishDestroyingEdition(nameDir, ed);
        for (const g of garbage) {
          try { await this.removeGarbageEdition(nameDir, g); } catch { /* ignore */ }
        }
        throw new AlienDBError('not-found', `database ${name} not found`);
      }

      // Check `.write-failed` quarantine (Storage Design §3.2 exception 2 & §6.4):
      // On Web there is no boot identifier, so ANY existing `.write-failed` (valid, invalid, or unreadable)
      // quarantines open until destroyed!
      const wfRv = await this._readFileVal(ed.edDir, '.write-failed', { maxBytes: ADAPTER_RECORD_MAX_BYTES });
      const wfQuarantined = wfRv.kind !== 'absent';
      const quarKey = `${encName}/${ed.edId}`;
      const memQuarantined = this.quarantineRegistry.has(quarKey);
      const quarantined = wfQuarantined || memQuarantined;

      const slot0Bytes = ed.slot0Rv.kind === 'ok' ? ed.slot0Rv.bytes : new Uint8Array(0);
      const slot1Bytes = ed.slot1Rv.kind === 'ok' ? ed.slot1Rv.bytes : new Uint8Array(0);

      // Re-verify .stable validity explicitly.
      const stableValid = ed.state === ED_STATE.STABLE;
      const isUnstable = ed.state === ED_STATE.UNSTABLE;
      const stbInvalidPresent = ed.stbRv.kind === 'ok' && admtDecode(ed.stbRv.bytes, ed.edId, encName) === null;

      handedOff = true;
      return {
        name,
        encName,
        nameDir,
        ed,
        garbage,
        lock,
        rec: ed.rec,
        stableValid,
        isUnstable,
        stbInvalidPresent,
        quarantined,
        slot0Bytes,
        slot1Bytes,
        createSession: (durMode, durClass, heapBudget) =>
          new OpfsDbSession(this, {
            name,
            encName,
            edId: ed.edId,
            edDirHandle: ed.edDir,
            lockLease: lock,
            durMode,
            durClass,
            heapBudget,
          }),
        release: () => lock.release(),
      };
    } finally {
      if (!handedOff) await lock.release();
    }
  }

  /**
   * Storage Design §5.2 step 6: run creation barrier (flush `.created`, and `.stable` if valid)
   * and stabilize an unstable edition (unlink invalid `.stable`, write fresh `.stable`, flush),
   * then best-effort remove any sibling garbage editions.
   */
  async runCreationBarrierAndStabilize(openCtx) {
    const { ed, nameDir, garbage, rec, isUnstable, stbInvalidPresent } = openCtx;
    const doFlush = rec.mode !== DUR_MODE_NONE;

    if (doFlush) {
      try {
        await this._flushExisting(ed.edDir, '.created');
        if (openCtx.stableValid) {
          await this._flushExisting(ed.edDir, '.stable');
        }
      } catch (err) {
        this.quarantineRegistry.mark(`${openCtx.encName}/${ed.edId}`);
        await this.bestEffortWriteFailed(ed.edDir, ed.edId, openCtx.encName);
        throw err;
      }
    }

    if (isUnstable || !openCtx.stableValid) {
      if (stbInvalidPresent) {
        try {
          await ed.edDir.removeEntry('.stable');
        } catch (err) {
          if (!isNotFoundErr(err)) {
            throw new AlienDBError('persist-failed', `failed removing torn .stable: ${err?.message || err}`);
          }
        }
      }
      try {
        await this._writeOneShot(ed.edDir, '.stable', admtEncode(rec), { flush: doFlush });
      } catch (err) {
        if (err?.details?.flushFailed) {
          this.quarantineRegistry.mark(`${openCtx.encName}/${ed.edId}`);
          await this.bestEffortWriteFailed(ed.edDir, ed.edId, openCtx.encName);
        }
        throw err;
      }
    }

    // Best-effort garbage removal (failure does not fail open per §5.2 step 6).
    for (const g of garbage) {
      try {
        await this.removeGarbageEdition(nameDir, g);
      } catch {
        // Ignore garbage removal errors on open.
      }
    }
  }

  // -------------------------------------------------------------------------
  // S9 Destruction Protocol (Storage Design §5.3, §7.1)
  // -------------------------------------------------------------------------

  async destroyDatabase(name) {
    const encName = encodeDbName(name);
    const lock = await this.acquireNameLock(encName);
    try {
      const rootDir = await this._getRootDir(false);
      if (!rootDir) return;
      const nameDir = await this._getNameDir(rootDir, encName, false, false);
      if (!nameDir) return;

      const editions = await this.classifyNameDir(nameDir, encName);
      if (editions.length === 0) return;

      const nonGarbage = editions.filter((e) => e.state !== ED_STATE.GARBAGE);
      const garbage = editions.filter((e) => e.state === ED_STATE.GARBAGE);

      // Step 2: Gate ALL non-garbage editions BEFORE mutating anything.
      // Class mismatches MUST be checked across ALL editions before unreadable `.destroying` (`persist-failed`)!
      const gated = [];
      let hasUnreadableDestroying = false;

      for (const ed of nonGarbage) {
        const g = resolveDestroyGate(ed.edId, encName, this._durabilityClass, this._strongestRootClass, ed);
        if (!g.ok) {
          hasUnreadableDestroying = true;
          gated.push({ ed, gate: null });
          continue;
        }
        gated.push({ ed, gate: g });
      }

      for (const item of gated) {
        if (item.gate && item.gate.mode !== DUR_MODE_NONE && this._durabilityClass < item.gate.cls) {
          throw new AlienDBError(
            'durability-unavailable',
            `adapter class ${this._durabilityClass} cannot destroy edition requiring class ${item.gate.cls}`,
          );
        }
      }

      if (hasUnreadableDestroying) {
        throw new AlienDBError('persist-failed', 'unreadable .destroying record blocks destruction');
      }

      // Step 3: Write `.destroying` intent for each non-garbage edition not yet destroying.
      const freshIntentSet = new Set();
      for (const { ed, gate } of gated) {
        if (gate.alreadyDestroying) continue;
        // Remove invalid `.destroying` if present before writing fresh intent.
        if (ed.destRv.kind === 'ok') {
          try {
            await ed.edDir.removeEntry('.destroying');
          } catch (err) {
            if (!isNotFoundErr(err)) {
              throw new AlienDBError('persist-failed', `failed removing invalid .destroying: ${err?.message || err}`);
            }
          }
        }
        const intentRec = { mode: gate.mode, cls: gate.cls, edId: ed.edId, encName };
        const doFlush = gate.mode !== DUR_MODE_NONE;
        // §5.3 step 3 Web rule: if flush() of freshly created `.destroying` fails (e.g. QuotaExceededError),
        // best-effort remove that `.destroying` and return `persist-failed` so retry starts cleanly!
        try {
          await this._writeOneShot(ed.edDir, '.destroying', admdEncode(intentRec), {
            flush: doFlush,
            deleteOnFlushError: true,
          });
        } catch (err) {
          try { await ed.edDir.removeEntry('.destroying'); } catch { /* best-effort */ }
          throw err;
        }
        ed.destroyRec = intentRec;
        freshIntentSet.add(ed.edId);
      }

      // Step 4: Finish every destroying edition, then remove garbage.
      for (const { ed } of gated) {
        await this.finishDestroyingEdition(nameDir, ed, {
          skipBarrier: freshIntentSet.has(ed.edId),
        });
      }
      for (const g of garbage) {
        await this.removeGarbageEdition(nameDir, g);
      }
    } finally {
      await lock.release();
    }
  }
}

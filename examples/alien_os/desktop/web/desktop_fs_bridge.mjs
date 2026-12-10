// examples/alien_os/desktop/web/desktop_fs_bridge.mjs -- Browser & Node v24 Durable Persistence Bridge
// for AlienOS Desktop Shell (<= 380 LOC, zero innerHTML/outerHTML/insertAdjacentHTML).
// Coordinates lifetime single-writer exclusivity (Web Locks / SyncAccessHandle / writeGen CAS),
// write-ahead recovery intent, chunked Wasm image load/export with WebCrypto SHA-256 verification,
// degraded-RO OPFS fallback repair, kernel-derived security-fence double writes (fence_seq), a fail-stop writer
// queue (ambiguous failures latch persist_uncertain; intent clears only after the kernel receipt), and operator-confirmed recovery.

import { OpfsPersistBackend, IdbPersistBackend, MemoryPersistBackend } from '../../web_fs_persist.mjs';

const CHUNK_BYTES = 65536;

const bytesToHex = (u8) => Array.from(u8, (b) => b.toString(16).padStart(2, '0')).join('');
const sha256Hex = async (u8) => bytesToHex(new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', u8)));
const randomFsNonce = () => bytesToHex(globalThis.crypto.getRandomValues(new Uint8Array(32)));
const errOf = (r, code, detail) => new Error(`${r?.code || code}: ${r?.detail || detail}`);

// Default operator-confirmation predicate: a user-agent-dispatched click/keydown Event whose target is the dedicated
// confirmation control for exactly this action (data-alien-confirm="<action>"); plain objects and other trusted events fail.
const ACTION_ATTR = {
  confirm_intent_recovery: 'confirm-intent', repair_degraded_slot: 'repair-degraded',
  export_quarantined_store: 'export-quarantine', discard_quarantined_store: 'discard-quarantine',
};
const defaultGestureCheck = (ev, action) => typeof Event !== 'undefined' && ev instanceof Event && ev.isTrusted === true &&
  (ev.type === 'click' || ev.type === 'keydown') && (ev.target?.dataset?.alienConfirm === action || ev.target?.dataset?.alienConfirm === ACTION_ATTR[action]);

/**
 * Select the pinned durable backend for the current runtime context. Never silently falls back to
 * volatile RAM: the in-memory backend is only returned when `allowMemoryBackend: true` is explicit.
 */
export function selectPinnedDesktopBackend(opts = {}) {
  if (opts.backend) return opts.backend;
  if (typeof window !== 'undefined' && typeof indexedDB !== 'undefined') {
    return new IdbPersistBackend({ dbName: opts.dbName || 'alien-desktop-fs', storeName: opts.storeName || 'images', key: opts.key || 'primary', desktopMeta: true });
  }
  if (typeof self !== 'undefined' && typeof window === 'undefined' && self.navigator?.storage?.getDirectory) {
    return new OpfsPersistBackend(opts.fileName || 'alien-desktop-fs.img', { desktopMeta: true });
  }
  if (opts.allowMemoryBackend === true) return new MemoryPersistBackend({ desktopMeta: true });
  throw new Error('ERR_NOSYS: no durable IndexedDB/OPFS backend available (pass allowMemoryBackend for tests)');
}

export class DesktopFsBridge {
  #txQueue = Promise.resolve(); #closing = false; #poisoned = null; #inFlightBackend = new Set(); #lockRelease = null; #lockHeld = false;
  #writeGen = 0; #storeUuid = ''; #lastBootId = 0; #degradedInfo = null; #recoveryReason = 'none'; #fenceSeq = 0; #exportOffered = null;
  #mounted = null;

  constructor(kernel, opts = {}) {
    this.kernel = kernel; this.backend = selectPinnedDesktopBackend(opts);
    this.lockName = opts.lockName || 'alien-os-desktop-fs-writer';
    this.locksApi = opts.locksApi !== undefined ? opts.locksApi : (typeof navigator !== 'undefined' ? navigator.locks : null);
    this.requireWebLock = opts.requireWebLock !== false;
    this.gestureCheck = typeof opts.gestureCheck === 'function' ? opts.gestureCheck : defaultGestureCheck;
    this.onFence = typeof opts.onFence === 'function' ? opts.onFence : null;
  }
  get writeGen() { return this.#writeGen; }
  get storeUuid() { return this.#storeUuid; }
  get recoveryReason() { return this.#recoveryReason; }
  get poisoned() { return this.#poisoned; }
  get degradedInfo() { return this.#degradedInfo ? { ...this.#degradedInfo } : null; }
  _trackBackend(p) { this.#inFlightBackend.add(p); return p.finally(() => { this.#inFlightBackend.delete(p); }); }
  _gen(r) { if (r && typeof r.writeGen === 'number') this.#writeGen = r.writeGen; return r; }
  _status() { const st = this.kernel.execHostCtrl({ op: 'host_fs_status' }); if (!st || !st.ok) throw new Error('ERR_STATE: host_fs_status failed'); return st; }
  _admit() {
    if (this.#closing) throw new Error('ERR_STATE: DesktopFsBridge is closing');
    if (this.#poisoned) throw new Error(`ERR_STATE: persistence uncertain (${this.#poisoned}); reload required`);
  }
  // Single private writer queue: every public operation is serialized and re-admitted after awaits.
  runSerialized(fn) {
    try { this._admit(); } catch (err) { return Promise.reject(err); }
    const next = this.#txQueue.then(() => { this._admit(); return fn(); });
    this.#txQueue = next.catch(() => {}); return next;
  }
  _requireGesture(ev, action) { if (!this.gestureCheck(ev, action)) throw new Error('ERR_RIGHTS: requires a trusted operator confirmation gesture'); }

  async _acquireWriterLock() {
    if (this.#lockHeld) return;
    if (!this.locksApi || typeof this.locksApi.request !== 'function') {
      if (this.requireWebLock) throw new Error('ERR_BUSY: navigator.locks unavailable for single-writer exclusivity');
      return;
    }
    await new Promise((resolve, reject) => {
      let settled = false;
      const done = (fn, arg) => { if (!settled) { settled = true; fn(arg); } };
      this.locksApi.request(this.lockName, { ifAvailable: true }, (lock) => {
        if (!lock) { done(reject, new Error('ERR_BUSY: another tab holds the AlienOS DesktopFS writer lock')); return undefined; }
        this.#lockHeld = true;
        return new Promise((release) => { this.#lockRelease = release; done(resolve); });
      }).catch((err) => done(reject, err));
    });
  }

  async _chunkedLoadAndMount(bytes, { prevBootId, expectedUuid, forceRoQuarantine, degradedRo, nowMs }) {
    const sha = await sha256Hex(bytes);
    this._readmit('load_hash', ['booting', 'awaiting_restore']);
    const b = this.kernel.execHostCtrl({
      op: 'host_fs_load_begin', total_bytes: bytes.byteLength, prev_boot_id: prevBootId || 0, image_sha256: sha,
      fs_nonce: randomFsNonce(), expected_store_uuid_hex: expectedUuid || '', force_ro_quarantine: Boolean(forceRoQuarantine),
      degraded_ro: Boolean(degradedRo), now_ms: nowMs,
    });
    if (!b || !b.ok) return b || { ok: false, code: 'ERR_STATE', detail: 'host_fs_load_begin failed' };
    for (let off = 0; off < bytes.byteLength; off += CHUNK_BYTES) {
      const end = Math.min(off + CHUNK_BYTES, bytes.byteLength);
      const ch = this.kernel.execHostCtrl({ op: 'host_fs_load_chunk', offset: off, hex_bytes: bytesToHex(bytes.subarray(off, end)) });
      if (!ch || !ch.ok) return ch || { ok: false, code: 'ERR_STATE', detail: 'host_fs_load_chunk failed' };
    }
    const m = this.kernel.execHostCtrl({ op: 'host_fs_mount', now_ms: nowMs });
    if (m && m.ok && this.onFence) this.onFence('mount');
    return m;
  }

  async _drainImage(purpose) {
    const op = purpose === 'quarantine_drain' ? 'host_fs_export_quarantine_meta' : 'host_fs_export_meta';
    const meta = this.kernel.execHostCtrl({ op, purpose });
    if (!meta || !meta.ok) throw errOf(meta, 'ERR_STATE', 'export meta failed');
    const out = new Uint8Array(meta.image_len);
    for (let off = 0; off < meta.image_len; off += CHUNK_BYTES) {
      const len = Math.min(CHUNK_BYTES, meta.image_len - off);
      const slice = this.kernel.readFsSlice(off, len, meta.dirty_seq, purpose);
      if (slice.byteLength !== len) throw new Error('ERR_IO: truncated exported slice');
      out.set(slice, off);
    }
    if (await sha256Hex(out) !== meta.image_sha256) throw new Error('ERR_CORRUPT: exported image SHA-256 mismatch');
    return { bytes: out, meta };
  }

  _latchPersistUncertain(reason) { try { this.kernel.execHostCtrl({ op: 'host_fs_mark_persist_uncertain', reason: String(reason || 'receipt_failed') }); } catch (_) {} if (this.onFence) this.onFence('persist_uncertain'); }
  // Fail-stop: latch the kernel, then refuse every later operation until the store is reloaded.
  _poison(reason) { if (!this.#poisoned) this.#poisoned = String(reason || 'ambiguous failure').slice(0, 120); this._latchPersistUncertain(this.#poisoned); }
  // Re-admission after every await on write/recovery/restore paths: close or unexpected mount_phase fails closed (intent stays armed).
  _readmit(stage, phases = null) {
    if (this.#closing) throw new Error(`ERR_STATE: bridge closed during ${stage}; recovery intent kept`);
    if (phases) { const ph = this._status().mount_phase; if (!phases.includes(ph)) throw new Error(`ERR_STATE: mount_phase=${ph} during ${stage}`); }
  }
  _writableNow() { return !this.#closing && this.kernel.execHostCtrl({ op: 'host_status' })?.fs_mount_phase === 'writable'; }
  async _clearIntent(bootId) {
    this._readmit('clear_intent', ['writable']);
    if (!this._writableNow()) throw new Error('ERR_STATE: refusing clearWriteIntent outside writable');
    const bid = bootId || this.#lastBootId;
    this._gen(await this._trackBackend(this.backend.clearWriteIntent({ expectedWriteGen: this.#writeGen, storeUuid: this.#storeUuid, bootId: bid, shouldCommit: () => this._writableNow() })));
    if (!this._writableNow()) {
      let rearmed = false;
      try { this._gen(await this._trackBackend(this.backend.beginWriteIntent({ expectedWriteGen: this.#writeGen, storeUuid: this.#storeUuid, bootId: bid }))); rearmed = true; } catch (_) {}
      throw new Error(`ERR_STATE: persist_uncertain or close latched during clearWriteIntent; ${rearmed ? 'intent re-armed' : 'intent re-arm FAILED'}`);
    }
  }
  _ack(meta) { return this.kernel.execHostCtrl({ op: 'host_fs_mark_persisted', store_uuid_hex: meta.store_uuid_hex, fs_boot_id: meta.fs_boot_id, dirty_seq: meta.dirty_seq, sha256: meta.image_sha256 }); }
  async _saveImage(bytes, meta, quarantined, clearIntent) { this._gen(await this._trackBackend(this.backend.save(bytes, meta.fs_boot_id, { expectedWriteGen: this.#writeGen, storeUuid: meta.store_uuid_hex, quarantined, clearIntent }))); }

  async _persistQuarantine(st) {
    const qp = ['quarantined_in_session'];
    if (st.dirty) {
      const { bytes, meta } = await this._drainImage('quarantine_drain');
      this._readmit('quarantine_drain', qp);
      await this._saveImage(bytes, meta, true, false);
      this._readmit('quarantine_save_1', qp);
      if (this.backend instanceof OpfsPersistBackend) { await this._saveImage(bytes, meta, true, false); this._readmit('quarantine_save_2', qp); }
      this.#storeUuid = meta.store_uuid_hex; this.#lastBootId = meta.fs_boot_id;
      const ack = this._ack(meta);
      if (!ack || !ack.ok || !ack.cleared) throw new Error('ERR_STATE: quarantine receipt failed');
      if (this.onFence) this.onFence('quarantine');
      return ack;
    }
    const uuid = this.#storeUuid || (this.kernel.execHostCtrl({ op: 'host_fs_telemetry' })?.store_uuid_hex || '');
    this._gen(await this._trackBackend(this.backend.markQuarantined({ expectedWriteGen: this.#writeGen, storeUuid: uuid, bootId: this.#lastBootId })));
    this._readmit('quarantine_mark', qp);
    const ack = this.kernel.execHostCtrl({ op: 'host_fs_mark_quarantined_persisted', store_uuid_hex: uuid });
    if (!ack || !ack.ok) throw new Error('ERR_STATE: quarantine marker ack failed');
    if (this.onFence) this.onFence('quarantine');
    return ack;
  }

  // Drain and durably persist a dirty image. A kernel fence_seq advance (Space revocation or any other
  // security fence) forces an OPFS double write so loss of either slot cannot roll the fence back.
  async _persistLocked(statusOpt, opts) {
    const st = statusOpt || this._status();
    if (['quarantined_ro', 'degraded_ro', 'persist_uncertain'].includes(st.mount_phase)) return { persisted: false, status: st };
    if (st.mount_phase === 'quarantined_in_session') return { persisted: true, quarantined: true, ack: await this._persistQuarantine(st) };
    if (!st.dirty) return { persisted: false, status: st };
    const wp = ['writable', 'mounted_pending_persist'];
    const { bytes, meta } = await this._drainImage('normal');
    this._readmit('drain', wp);
    const fenceSeq = Number.isSafeInteger(st.fence_seq) ? st.fence_seq : 0, fenced = fenceSeq > this.#fenceSeq;
    if (fenced && this.backend instanceof OpfsPersistBackend) {
      await this._saveImage(bytes, meta, false, false);
      if (opts.crashAfterFirstFenceWrite) throw new Error('ERR_IO: simulated crash between fence writes');
      this._readmit('fence_write_1', wp);
    }
    // The image save never clears the recovery intent: only a kernel-accepted receipt followed by an explicit clear does.
    await this._saveImage(bytes, meta, false, false);
    this._readmit('save', wp);
    this.#storeUuid = meta.store_uuid_hex; this.#lastBootId = meta.fs_boot_id;
    const ack = opts.failReceipt ? { ok: false, cleared: false } : this._ack(meta);
    if (!ack || !ack.ok || !ack.cleared) throw new Error('ERR_STATE: host_fs_mark_persisted failed after durable save');
    this._readmit('receipt', ['writable']);
    await this._clearIntent(meta.fs_boot_id);
    this.#fenceSeq = Math.max(this.#fenceSeq, fenceSeq);
    if (fenced && this.onFence) this.onFence('security_fence');
    return { persisted: true, meta, ack, doubleWrite: fenced && this.backend instanceof OpfsPersistBackend };
  }

  persistIfDirty(statusOpt = null, opts = {}) {
    return this.runSerialized(async () => {
      try { return await this._persistLocked(statusOpt, opts); } catch (err) { this._poison(err?.message); throw err; }
    });
  }

  async _mountFirst(candidates, prevBootId, expectedUuid, forceRo, degradedRo, nowMs) {
    let last = null;
    for (const c of candidates) {
      this._readmit('mount_candidate', ['booting', 'awaiting_restore']);
      last = await this._chunkedLoadAndMount(c.bytes, { prevBootId, expectedUuid, forceRoQuarantine: forceRo, degradedRo, nowMs });
      if (last && last.ok) return { m: last, cand: c };
      if (!last || last.code !== 'ERR_CORRUPT') break;
    }
    return { m: last, cand: null };
  }

  async restoreOrSeedPersist(nowMs = 1000, opts = {}) {
    return this.runSerialized(async () => {
      const rp = ['booting', 'awaiting_restore'];
      await this._acquireWriterLock();
      this._readmit('acquire_lock', rp);
      const loaded = await this._trackBackend(this.backend.loadCandidates());
      this._readmit('load_candidates', rp);
      if (loaded.status === 'corrupt') throw new Error(`ERR_CORRUPT: ${loaded.detail || 'corrupt storage'}`);
      if (loaded.status === 'io_error') throw new Error(`ERR_IO: ${loaded.detail || 'storage I/O failure'}`);
      if (loaded.status === 'absent') {
        const init = this.kernel.execHostCtrl({ op: 'host_fs_init_fresh', usable_bytes: opts.usableBytes || 262144, fs_nonce: randomFsNonce(), now_ms: nowMs });
        if (!init || !init.ok) throw errOf(init, 'ERR_STATE', 'init_fresh failed');
        [this.#storeUuid, this.#lastBootId, this.#writeGen] = [init.store_uuid_hex || '', init.fs_boot_id || 0, 0];
        try { await this._persistLocked(null, opts); } catch (err) { this._poison(err?.message); throw err; }
        return this._status();
      }
      const { candidates, meta } = loaded;
      [this.#writeGen, this.#storeUuid, this.#lastBootId] = [meta.writeGen || 0, meta.storeUuid || '', meta.highestBootId || 0];
      const args = [meta.highestBootId, meta.storeUuid];
      let res;
      if (meta.quarantined || meta.intentActive) {
        this.#recoveryReason = meta.quarantined ? 'quarantined' : 'intent';
        res = await this._mountFirst(candidates, ...args, Boolean(meta.quarantined), !meta.quarantined, nowMs);
        if (!res.cand) throw errOf(res.m, 'ERR_CORRUPT', `${this.#recoveryReason} recovery mount failed`);
        const md = await sha256Hex(res.cand.bytes);
        this._readmit('mount_digest', meta.quarantined ? ['quarantined_ro'] : ['degraded_ro', 'quarantined_ro']);
        if (this._status().mount_phase === 'quarantined_ro') this.#recoveryReason = 'quarantined';
        this.#mounted = { slot: res.cand.slot ?? null, gen: res.cand.gen ?? null, writeGen: res.cand.writeGen ?? meta.writeGen ?? 0,
          storeUuid: res.cand.storeUuid || meta.storeUuid || '', sha256: md, quarantined: Boolean(meta.quarantined), intentActive: Boolean(meta.intentActive) };
      } else {
        res = await this._mountFirst(candidates.slice(0, 1), ...args, false, false, nowMs);
        if (!res.cand && res.m?.code === 'ERR_CORRUPT' && candidates.length > 1) {
          res = await this._mountFirst(candidates.slice(1), ...args, false, true, nowMs);
          if (res.cand) { this.#recoveryReason = 'degraded_slot'; this.#degradedInfo = { goodSlot: res.cand.slot, badGen: candidates[0].gen }; }
        }
        if (!res.cand) throw errOf(res.m, 'ERR_CORRUPT', 'all storage candidates failed mount');
        if (res.m.mount_phase === 'mounted_pending_persist') {
          this._readmit('restore_pending_persist', ['mounted_pending_persist']);
          try { await this._persistLocked(null, opts); } catch (err) { this._poison(err?.message); throw err; }
        }
      }
      const st = this._status();
      this.#fenceSeq = Number.isSafeInteger(st.fence_seq) ? st.fence_seq : 0;
      return st;
    });
  }

  async runMutatingOp(fn, opts = {}) {
    return this.runSerialized(async () => {
      const st0 = this._status();
      if (st0.mount_phase === 'degraded_ro') throw new Error('ERR_RO: mutations refused in degraded_ro');
      if (st0.mount_phase !== 'writable') throw new Error(`ERR_STATE: mutations refused in mount_phase=${st0.mount_phase}`);
      try {
        this._gen(await this._trackBackend(this.backend.beginWriteIntent({
          expectedWriteGen: this.#writeGen, storeUuid: this.#storeUuid, bootId: st0.fs_boot_id || this.#lastBootId,
        })));
        this._readmit('write intent');
        if (this._status().mount_phase !== 'writable') throw new Error('ERR_STATE: mount_phase left writable while write intent was armed');
        if (opts.crashAfterIntent) throw new Error('ERR_IO: simulated crash after beginWriteIntent');
        const opResult = await fn();
        if (this.#closing) throw new Error('ERR_STATE: bridge closed during mutation');
        const st1 = this._status();
        if (st1.quarantine_origin === 'in_session' || st1.mount_phase === 'quarantined_in_session') {
          await this._persistQuarantine(st1);
        } else if (st1.mount_phase !== 'writable') {
          throw new Error(`ERR_STATE: mount_phase=${st1.mount_phase} after mutation; recovery intent kept`);
        } else if (!st1.dirty) {
          await this._clearIntent(st1.fs_boot_id);
        } else {
          await this._persistLocked(st1, opts);
        }
        return opResult;
      } catch (err) {
        this._poison(err?.message);
        throw err;
      }
    });
  }

  _requirePhase(reason, phase) {
    if (this.#recoveryReason !== reason) throw new Error(`ERR_STATE: not in ${reason} recovery`);
    const st = this._status();
    if (st.mount_phase !== phase) throw new Error(`ERR_STATE: recovery requires mount_phase=${phase}`);
    return st;
  }

  async confirmIntentRecovery(ev) {
    this._requireGesture(ev, 'confirm_intent_recovery');
    return this.runSerialized(async () => {
      this._requirePhase('intent', 'degraded_ro');
      this._gen(await this._trackBackend(this.backend.clearWriteIntent({ expectedWriteGen: this.#writeGen, storeUuid: this.#storeUuid, bootId: this.#lastBootId })));
      this.#recoveryReason = 'none';
      return { ok: true, reloadRequired: true };
    });
  }

  async repairDegradedSlot(ev) {
    this._requireGesture(ev, 'repair_degraded_slot');
    return this.runSerialized(async () => {
      this._requirePhase('degraded_slot', 'degraded_ro');
      if (!this.#degradedInfo) throw new Error('ERR_STATE: no degraded slot info');
      if (typeof this.backend.pinActiveSlot === 'function') this.backend.pinActiveSlot(this.#degradedInfo.goodSlot, this.#degradedInfo.badGen);
      const { bytes, meta } = await this._drainImage('degraded_repair');
      this._readmit('degraded_drain', ['degraded_ro']);
      await this._saveImage(bytes, meta, false, true);
      this.#degradedInfo = null; this.#recoveryReason = 'none';
      return { ok: true, repairedBootId: meta.fs_boot_id, reloadRequired: true };
    });
  }

  // Offline export of the quarantined store; matches backend identity + mounted SHA-256 digest across OPFS/IDB/Memory.
  async exportQuarantinedStore(ev) {
    this._requireGesture(ev, 'export_quarantined_store');
    return this.runSerialized(async () => {
      this._requirePhase('quarantined', 'quarantined_ro');
      const loaded = await this._trackBackend(this.backend.loadCandidates());
      this._readmit('export_load', ['quarantined_ro']);
      if (loaded.status !== 'ok' || loaded.candidates.length === 0) throw new Error('ERR_STATE: nothing to export');
      const m = this.#mounted;
      if (!m || loaded.meta.storeUuid !== this.#storeUuid || loaded.meta.writeGen !== this.#writeGen || Boolean(loaded.meta.quarantined) !== m.quarantined || !(loaded.meta.quarantined || loaded.meta.intentActive)) throw new Error('ERR_CAS: store identity changed before quarantine export');
      let mc = null;
      for (const c of loaded.candidates) {
        const idOk = m && (m.slot !== null ? (c.slot === m.slot && c.gen === m.gen) : ((c.writeGen ?? loaded.meta.writeGen) === m.writeGen && (c.storeUuid || loaded.meta.storeUuid) === m.storeUuid));
        if (idOk && (await sha256Hex(c.bytes)) === m.sha256) { mc = c; break; }
      }
      this._readmit('export_verify', ['quarantined_ro']);
      if (!mc) throw new Error('ERR_CAS: the mounted quarantined candidate is no longer on storage');
      this.#exportOffered = `${this.#storeUuid}:${this.#writeGen}:${m.sha256}`;
      return { ok: true, storeUuid: this.#storeUuid, sha256: m.sha256, rawExport: mc.bytes.slice(), candidates: loaded.candidates.map((c) => ({ slot: c.slot ?? null, gen: c.gen ?? null, writeGen: c.writeGen ?? loaded.meta.writeGen, bytes: c.bytes.slice() })) };
    });
  }

  async discardQuarantinedStore(ev) {
    this._requireGesture(ev, 'discard_quarantined_store');
    return this.runSerialized(async () => {
      this._requirePhase('quarantined', 'quarantined_ro');
      if (!this.#mounted || this.#exportOffered !== `${this.#storeUuid}:${this.#writeGen}:${this.#mounted.sha256}`) throw new Error('ERR_STATE: offline export required before discard');
      const loaded = await this._trackBackend(this.backend.loadCandidates());
      this._readmit('discard_load', ['quarantined_ro']);
      if (loaded.status !== 'ok' || loaded.meta.storeUuid !== this.#storeUuid || loaded.meta.writeGen !== this.#writeGen || Boolean(loaded.meta.quarantined) !== this.#mounted.quarantined || !(loaded.meta.quarantined || loaded.meta.intentActive)) throw new Error('ERR_CAS: store identity changed since quarantine export');
      await this._trackBackend(this.backend.deleteStore());
      [this.#writeGen, this.#storeUuid, this.#lastBootId, this.#recoveryReason, this.#exportOffered, this.#mounted] = [0, '', 0, 'none', null, null];
      return { ok: true, reloadRequired: true };
    });
  }

  async close({ fromPagehide = false } = {}) {
    this.#closing = true;
    if (fromPagehide) this._latchPersistUncertain('pagehide');
    await Promise.allSettled([...this.#inFlightBackend]);
    try { await this.#txQueue; } catch (_) {}
    await Promise.allSettled([...this.#inFlightBackend]);
    try { if (typeof this.backend.close === 'function') await this.backend.close(); } catch (_) {}
    const rel = this.#lockRelease; this.#lockRelease = null; this.#lockHeld = false;
    if (rel) rel();
  }
}

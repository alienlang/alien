// examples/alien_os/desktop/web/desktop_fs_bridge.mjs -- Browser & Node v24 Durable Persistence Bridge.
import { OpfsPersistBackend, IdbPersistBackend, MemoryPersistBackend } from '../../web_fs_persist.mjs';
import { bytesToHex, sha256HexBrowser } from './desktop_core.mjs';

const CHUNK = 65536, randNonce = () => bytesToHex(globalThis.crypto.getRandomValues(new Uint8Array(32))), errOf = (r, c, d) => new Error(`${r?.code || c}: ${r?.detail || d}`);
const ACT_ATTR = { confirm_intent_recovery: 'confirm-intent', repair_degraded_slot: 'repair-degraded', export_quarantined_store: 'export-quarantine', discard_quarantined_store: 'discard-quarantine' };
const defGesture = (ev, a) => typeof Event !== 'undefined' && ev instanceof Event && ev.isTrusted === true && (ev.type === 'click' || ev.type === 'keydown') && (ev.target?.dataset?.alienConfirm === a ||
  ev.target?.dataset?.alienConfirm === ACT_ATTR[a]);
export function selectPinnedDesktopBackend(o = {}) {
  if (o.backend) return o.backend;
  if (typeof window !== 'undefined' && typeof indexedDB !== 'undefined') return new IdbPersistBackend({ dbName: o.dbName || 'alien-desktop-fs', storeName: o.storeName || 'images', key: o.key || 'primary', desktopMeta: true });
  if (typeof self !== 'undefined' && typeof window === 'undefined' && self.navigator?.storage?.getDirectory) return new OpfsPersistBackend(o.fileName || 'alien-desktop-fs.img', { desktopMeta: true });
  if (o.allowMemoryBackend === true) return new MemoryPersistBackend({ desktopMeta: true }); throw new Error('ERR_NOSYS: no durable IndexedDB/OPFS backend available (pass allowMemoryBackend for tests)');
}

export class DesktopFsBridge {
  #q = Promise.resolve(); #closing = false; #poison = null; #inflight = new Set(); #lockRel = null; #lockHeld = false;
  #wg = 0; #uuid = ''; #bootId = 0; #deg = null; #reason = 'none'; #fenceSeq = 0; #expOff = null; #mnt = null;
  constructor(kernel, opts = {}) { Object.assign(this,
    { kernel, backend: selectPinnedDesktopBackend(opts), lockName: opts.lockName || 'alien-os-desktop-fs-writer', locksApi: opts.locksApi !== undefined ? opts.locksApi : (typeof navigator !== 'undefined' ? navigator.locks : null),
      requireWebLock: opts.requireWebLock !== false, gestureCheck: typeof opts.gestureCheck === 'function' ? opts.gestureCheck : defGesture, onFence: typeof opts.onFence === 'function' ? opts.onFence : null }); }
  get writeGen() { return this.#wg; } get storeUuid() { return this.#uuid; } get recoveryReason() { return this.#reason; } get poisoned() { return this.#poison; } get degradedInfo() { return this.#deg ? { ...this.#deg } : null; }
  _trk(p) { this.#inflight.add(p); return p.finally(() => this.#inflight.delete(p)); } _gen(r) { if (r && typeof r.writeGen === 'number') this.#wg = r.writeGen; return r; }
  _st() { const s = this.kernel.execHostCtrl({ op: 'host_fs_status' }); if (!s?.ok) throw new Error('ERR_STATE: host_fs_status failed'); return s; }
  _admit() { if (this.#closing) throw new Error('ERR_STATE: DesktopFsBridge is closing'); if (this.#poison) throw new Error(`ERR_STATE: persistence uncertain (${this.#poison}); reload required`); }
  runSerialized(fn) { try { this._admit(); } catch (e) { return Promise.reject(e); } const n = this.#q.then(() => { this._admit(); return fn(); }); this.#q = n.catch(() => {}); return n; }
  _latchUnc(r) { try { this.kernel.execHostCtrl({ op: 'host_fs_mark_persist_uncertain', reason: String(r || 'receipt_failed') }); } catch (_) {} this.onFence?.('persist_uncertain'); }
  _poison(r) { if (!this.#poison) this.#poison = String(r || 'ambiguous failure').slice(0, 120); this._latchUnc(this.#poison); }
  _readmit(st, phs = null) { if (this.#closing) throw new Error(`ERR_STATE: bridge closed during ${st}; recovery intent kept`);
    if (phs) { const ph = this._st().mount_phase; if (!phs.includes(ph)) throw new Error(`ERR_STATE: mount_phase=${ph} during ${st}`); } }
  _writable() { return !this.#closing && this.kernel.execHostCtrl({ op: 'host_status' })?.fs_mount_phase === 'writable'; }
  _ack(m) { return this.kernel.execHostCtrl({ op: 'host_fs_mark_persisted', store_uuid_hex: m.store_uuid_hex, fs_boot_id: m.fs_boot_id, dirty_seq: m.dirty_seq, sha256: m.image_sha256 }); }
  async _saveImg(bytes, m, q, clr) { this._gen(await this._trk(this.backend.save(bytes, m.fs_boot_id, { expectedWriteGen: this.#wg, storeUuid: m.store_uuid_hex, quarantined: q, clearIntent: clr }))); }
  _assertQId(l, msg) { const m = this.#mnt;
    if (!m || l.status !== 'ok' || l.meta.storeUuid !== this.#uuid || l.meta.writeGen !== this.#wg || Boolean(l.meta.quarantined) !== m.quarantined || !(l.meta.quarantined || l.meta.intentActive)) throw new Error(`ERR_CAS: ${msg}`); }
  _recover(ev, act, reason, phase, fn) { if (!this.gestureCheck(ev, act)) throw new Error('ERR_RIGHTS: requires a trusted operator confirmation gesture');
    return this.runSerialized(async () => { if (this.#reason !== reason) throw new Error(`ERR_STATE: not in ${reason} recovery`);
      if (this._st().mount_phase !== phase) throw new Error(`ERR_STATE: recovery requires mount_phase=${phase}`); return fn(); }); }
  async _acquireLock() {
    if (this.#lockHeld) return; if (typeof this.locksApi?.request !== 'function') { if (this.requireWebLock) throw new Error('ERR_BUSY: navigator.locks unavailable for single-writer exclusivity'); return; }
    await new Promise((res, rej) => { let s = false; const dn = (f, a) => { if (!s) { s = true; f(a); } };
      this.locksApi.request(this.lockName, { ifAvailable: true },
        (l) => (!l ? (dn(rej, new Error('ERR_BUSY: another tab holds the AlienOS DesktopFS writer lock')), undefined) : (this.#lockHeld = true, new Promise((rel) => { this.#lockRel = rel;
        dn(res); })))).catch((e) => dn(rej, e)); });
  }
  async _loadMount(bytes, { prevBootId, expectedUuid, forceRo, degRo, nowMs }) {
    const sha = await sha256HexBrowser(bytes); this._readmit('load_hash', ['booting', 'awaiting_restore']);
    const b = this.kernel.execHostCtrl({ op: 'host_fs_load_begin', total_bytes: bytes.byteLength, prev_boot_id: prevBootId || 0, image_sha256: sha, fs_nonce: randNonce(), expected_store_uuid_hex: expectedUuid || '',
      force_ro_quarantine: Boolean(forceRo), degraded_ro: Boolean(degRo), now_ms: nowMs });
    if (!b?.ok) return b || { ok: false, code: 'ERR_STATE', detail: 'host_fs_load_begin failed' };
    for (let off = 0; off < bytes.byteLength; off += CHUNK) { const ch = this.kernel.execHostCtrl({ op: 'host_fs_load_chunk', offset: off, hex_bytes: bytesToHex(bytes.subarray(off, Math.min(off + CHUNK, bytes.byteLength))) });
      if (!ch?.ok) return ch || { ok: false, code: 'ERR_STATE', detail: 'host_fs_load_chunk failed' }; }
    const m = this.kernel.execHostCtrl({ op: 'host_fs_mount', now_ms: nowMs }); if (m?.ok) this.onFence?.('mount'); return m;
  }
  async _drain(purpose) {
    const meta = this.kernel.execHostCtrl({ op: purpose === 'quarantine_drain' ? 'host_fs_export_quarantine_meta' : 'host_fs_export_meta', purpose }); if (!meta?.ok) throw errOf(meta, 'ERR_STATE', 'export meta failed');
    const out = new Uint8Array(meta.image_len);
    for (let off = 0; off < meta.image_len; off += CHUNK) { const len = Math.min(CHUNK, meta.image_len - off), sl = this.kernel.readFsSlice(off, len, meta.dirty_seq, purpose);
      if (sl.byteLength !== len) throw new Error('ERR_IO: truncated exported slice'); out.set(sl, off); }
    if (await sha256HexBrowser(out) !== meta.image_sha256) throw new Error('ERR_CORRUPT: exported image SHA-256 mismatch'); return { bytes: out, meta };
  }
  async _clearIntent(bootId) {
    this._readmit('clear_intent', ['writable']); if (!this._writable()) throw new Error('ERR_STATE: refusing clearWriteIntent outside writable'); const bid = bootId || this.#bootId;
    this._gen(await this._trk(this.backend.clearWriteIntent({ expectedWriteGen: this.#wg, storeUuid: this.#uuid, bootId: bid, shouldCommit: () => this._writable() })));
    if (!this._writable()) { let r = false;
      try { this._gen(await this._trk(this.backend.beginWriteIntent({ expectedWriteGen: this.#wg, storeUuid: this.#uuid, bootId: bid })));
        r = true; } catch (_) {} throw new Error(`ERR_STATE: persist_uncertain or close latched during clearWriteIntent; ${r ? 'intent re-armed' : 'intent re-arm FAILED'}`); }
  }
  async _persistQuar(st) {
    const qp = ['quarantined_in_session'];
    if (st.dirty) {
      const { bytes, meta } = await this._drain('quarantine_drain'); this._readmit('quarantine_drain', qp); await this._saveImg(bytes, meta, true, false); this._readmit('quarantine_save_1', qp);
      if (this.backend instanceof OpfsPersistBackend) { await this._saveImg(bytes, meta, true, false); this._readmit('quarantine_save_2', qp); }
      this.#uuid = meta.store_uuid_hex; this.#bootId = meta.fs_boot_id; const ack = this._ack(meta); if (!ack?.ok || !ack.cleared) throw new Error('ERR_STATE: quarantine receipt failed'); this.onFence?.('quarantine'); return ack;
    }
    const uuid = this.#uuid || (this.kernel.execHostCtrl({ op: 'host_fs_telemetry' })?.store_uuid_hex || '');
    this._gen(await this._trk(this.backend.markQuarantined({ expectedWriteGen: this.#wg, storeUuid: uuid, bootId: this.#bootId }))); this._readmit('quarantine_mark', qp);
    const ack = this.kernel.execHostCtrl({ op: 'host_fs_mark_quarantined_persisted', store_uuid_hex: uuid }); if (!ack?.ok) throw new Error('ERR_STATE: quarantine marker ack failed'); this.onFence?.('quarantine'); return ack;
  }
  async _persistLocked(stOpt, opts) {
    const st = stOpt || this._st(); if (['quarantined_ro', 'degraded_ro', 'persist_uncertain'].includes(st.mount_phase)) return { persisted: false, status: st };
    if (st.mount_phase === 'quarantined_in_session') return { persisted: true, quarantined: true, ack: await this._persistQuar(st) }; if (!st.dirty) return { persisted: false, status: st };
    const wp = ['writable', 'mounted_pending_persist'], { bytes, meta } = await this._drain('normal'); this._readmit('drain', wp);
    const fs = Number.isSafeInteger(st.fence_seq) ? st.fence_seq : 0, fenced = fs > this.#fenceSeq, isOpfs = this.backend instanceof OpfsPersistBackend;
    if (fenced && isOpfs) { await this._saveImg(bytes, meta, false, false); if (opts.crashAfterFirstFenceWrite) throw new Error('ERR_IO: simulated crash between fence writes'); this._readmit('fence_write_1', wp); }
    await this._saveImg(bytes, meta, false, false); this._readmit('save', wp); this.#uuid = meta.store_uuid_hex; this.#bootId = meta.fs_boot_id;
    const ack = opts.failReceipt ? { ok: false, cleared: false } : this._ack(meta); if (!ack?.ok || !ack.cleared) throw new Error('ERR_STATE: host_fs_mark_persisted failed after durable save');
    this._readmit('receipt', ['writable']); await this._clearIntent(meta.fs_boot_id); this.#fenceSeq = Math.max(this.#fenceSeq, fs); if (fenced) this.onFence?.('security_fence');
    return { persisted: true, meta, ack, doubleWrite: fenced && isOpfs };
  }
  persistIfDirty(stOpt = null, opts = {}) { return this.runSerialized(async () => { try { return await this._persistLocked(stOpt, opts); } catch (e) { this._poison(e?.message); throw e; } }); }
  async _mountFirst(cs, prevBootId, expectedUuid, forceRo, degRo, nowMs) { let last = null;
    for (const c of cs) { this._readmit('mount_candidate', ['booting', 'awaiting_restore']); last = await this._loadMount(c.bytes, { prevBootId, expectedUuid, forceRo, degRo, nowMs }); if (last?.ok) return { m: last, cand: c };
      if (!last || last.code !== 'ERR_CORRUPT') break; } return { m: last, cand: null }; }
  async restoreOrSeedPersist(nowMs = 1000, opts = {}) {
    return this.runSerialized(async () => {
      const rp = ['booting', 'awaiting_restore']; await this._acquireLock(); this._readmit('acquire_lock', rp); const l = await this._trk(this.backend.loadCandidates()); this._readmit('load_candidates', rp);
      if (l.status === 'corrupt') throw new Error(`ERR_CORRUPT: ${l.detail || 'corrupt storage'}`); if (l.status === 'io_error') throw new Error(`ERR_IO: ${l.detail || 'storage I/O failure'}`);
      if (l.status === 'absent') { const init = this.kernel.execHostCtrl({ op: 'host_fs_init_fresh', usable_bytes: opts.usableBytes || 262144, fs_nonce: randNonce(), now_ms: nowMs });
        if (!init?.ok) throw errOf(init, 'ERR_STATE', 'init_fresh failed'); [this.#uuid, this.#bootId, this.#wg] = [init.store_uuid_hex || '', init.fs_boot_id || 0, 0];
        try { await this._persistLocked(null, opts); } catch (e) { this._poison(e?.message); throw e; } return this._st(); }
      const { candidates: cs, meta: mt } = l, args = [mt.highestBootId, mt.storeUuid]; [this.#wg, this.#uuid, this.#bootId] = [mt.writeGen || 0, mt.storeUuid || '', mt.highestBootId || 0]; let res;
      if (mt.quarantined || mt.intentActive) {
        this.#reason = mt.quarantined ? 'quarantined' : 'intent'; res = await this._mountFirst(cs, ...args, Boolean(mt.quarantined), !mt.quarantined, nowMs);
        if (!res.cand) throw errOf(res.m, 'ERR_CORRUPT', `${this.#reason} recovery mount failed`);
        const md = await sha256HexBrowser(res.cand.bytes); this._readmit('mount_digest', mt.quarantined ? ['quarantined_ro'] : ['degraded_ro', 'quarantined_ro']);
        if (this._st().mount_phase === 'quarantined_ro') this.#reason = 'quarantined';
        this.#mnt = { slot: res.cand.slot ?? null, gen: res.cand.gen ?? null, writeGen: res.cand.writeGen ?? mt.writeGen ?? 0, storeUuid: res.cand.storeUuid || mt.storeUuid || '', sha256: md, quarantined: Boolean(mt.quarantined),
          intentActive: Boolean(mt.intentActive) };
      } else {
        res = await this._mountFirst(cs.slice(0, 1), ...args, false, false, nowMs);
        if (!res.cand && res.m?.code === 'ERR_CORRUPT' && cs.length > 1) { res = await this._mountFirst(cs.slice(1), ...args, false, true, nowMs);
          if (res.cand) { this.#reason = 'degraded_slot'; this.#deg = { goodSlot: res.cand.slot, badGen: cs[0].gen }; } }
        if (!res.cand) throw errOf(res.m, 'ERR_CORRUPT', 'all storage candidates failed mount');
        if (res.m.mount_phase === 'mounted_pending_persist') { this._readmit('restore_pending_persist', ['mounted_pending_persist']); try { await this._persistLocked(null, opts); } catch (e) { this._poison(e?.message); throw e; } }
      }
      const st = this._st(); this.#fenceSeq = Number.isSafeInteger(st.fence_seq) ? st.fence_seq : 0; return st;
    });
  }
  async runMutatingOp(fn, opts = {}) {
    return this.runSerialized(async () => {
      const s0 = this._st(); if (s0.mount_phase === 'degraded_ro') throw new Error('ERR_RO: mutations refused in degraded_ro');
      if (s0.mount_phase !== 'writable') throw new Error(`ERR_STATE: mutations refused in mount_phase=${s0.mount_phase}`);
      try {
        this._gen(await this._trk(this.backend.beginWriteIntent({ expectedWriteGen: this.#wg, storeUuid: this.#uuid, bootId: s0.fs_boot_id || this.#bootId })));
        this._readmit('write intent'); if (this._st().mount_phase !== 'writable') throw new Error('ERR_STATE: mount_phase left writable while write intent was armed');
        if (opts.crashAfterIntent) throw new Error('ERR_IO: simulated crash after beginWriteIntent'); const out = await fn(); if (this.#closing) throw new Error('ERR_STATE: bridge closed during mutation');
        const s1 = this._st(); if (s1.quarantine_origin === 'in_session' || s1.mount_phase === 'quarantined_in_session') await this._persistQuar(s1);
        else if (s1.mount_phase !== 'writable') throw new Error(`ERR_STATE: mount_phase=${s1.mount_phase} after mutation; recovery intent kept`); else if (!s1.dirty) await this._clearIntent(s1.fs_boot_id);
        else await this._persistLocked(s1, opts);
        return out;
      } catch (e) { this._poison(e?.message); throw e; }
    });
  }
  confirmIntentRecovery(ev) { return this._recover(ev, 'confirm_intent_recovery', 'intent', 'degraded_ro',
    async () => { this._gen(await this._trk(this.backend.clearWriteIntent({ expectedWriteGen: this.#wg, storeUuid: this.#uuid, bootId: this.#bootId })));
    this.#reason = 'none'; return { ok: true, reloadRequired: true }; }); }
  repairDegradedSlot(ev) { return this._recover(ev, 'repair_degraded_slot', 'degraded_slot', 'degraded_ro', async () => { if (!this.#deg) throw new Error('ERR_STATE: no degraded slot info');
    this.backend.pinActiveSlot?.(this.#deg.goodSlot, this.#deg.badGen); const { bytes, meta } = await this._drain('degraded_repair'); this._readmit('degraded_drain', ['degraded_ro']); await this._saveImg(bytes, meta, false, true);
    this.#deg = null; this.#reason = 'none'; return { ok: true, repairedBootId: meta.fs_boot_id, reloadRequired: true }; }); }
  exportQuarantinedStore(ev) {
    return this._recover(ev, 'export_quarantined_store', 'quarantined', 'quarantined_ro', async () => {
      const l = await this._trk(this.backend.loadCandidates()); this._readmit('export_load', ['quarantined_ro']); if (l.status !== 'ok' || !l.candidates.length) throw new Error('ERR_STATE: nothing to export');
      this._assertQId(l, 'store identity changed before quarantine export'); const m = this.#mnt; let mc = null;
      for (const c of l.candidates) { const idOk = m.slot !== null ? (c.slot === m.slot && c.gen === m.gen) : ((c.writeGen ?? l.meta.writeGen) === m.writeGen && (c.storeUuid || l.meta.storeUuid) === m.storeUuid);
        if (idOk && (await sha256HexBrowser(c.bytes)) === m.sha256) { mc = c; break; } }
      this._readmit('export_verify', ['quarantined_ro']); if (!mc) throw new Error('ERR_CAS: the mounted quarantined candidate is no longer on storage');
      this.#expOff = `${this.#uuid}:${this.#wg}:${m.sha256}`;
      return { ok: true, storeUuid: this.#uuid, sha256: m.sha256, rawExport: mc.bytes.slice(),
        candidates: l.candidates.map((c) => ({ slot: c.slot ?? null, gen: c.gen ?? null, writeGen: c.writeGen ?? l.meta.writeGen, bytes: c.bytes.slice() })) };
    });
  }
  discardQuarantinedStore(ev) { return this._recover(ev, 'discard_quarantined_store', 'quarantined', 'quarantined_ro',
    async () => { if (!this.#mnt || this.#expOff !== `${this.#uuid}:${this.#wg}:${this.#mnt.sha256}`) throw new Error('ERR_STATE: offline export required before discard');
    const l = await this._trk(this.backend.loadCandidates()); this._readmit('discard_load', ['quarantined_ro']); this._assertQId(l, 'store identity changed since quarantine export'); await this._trk(this.backend.deleteStore());
    [this.#wg, this.#uuid, this.#bootId, this.#reason, this.#expOff, this.#mnt] = [0, '', 0, 'none', null, null]; return { ok: true, reloadRequired: true }; }); }
  async close({ fromPagehide = false } = {}) { this.#closing = true; if (fromPagehide) this._latchUnc('pagehide'); await Promise.allSettled([...this.#inflight]);
    try { await this.#q; } catch (_) {} await Promise.allSettled([...this.#inflight]); try { await this.backend.close?.(); } catch (_) {} const rel = this.#lockRel; this.#lockRel = null; this.#lockHeld = false; rel?.(); }
}

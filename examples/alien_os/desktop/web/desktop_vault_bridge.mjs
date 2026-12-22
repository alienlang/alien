// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded Stateful AlienKey Vault Bridge.
import { fetchVerifiedWasm, HEX64_RE, sha256HexBrowser } from './desktop_core.mjs';
import { ARM_DELAY_MS, STORAGE_KEY_ANCHOR, STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1, createInProcVaultExec, hexToBytes, monoNowMs, randomHex, runInProcLiveExport, runInProcLiveImport, runInProcV2Lab } from './desktop_vault_runtime.mjs';
export { mountAlienKeyPanel } from './desktop_vault_ui.mjs';

const EMPTY_V2 = () => ({ rk1: null, hw_uv1: null, sync_relay: null, webauthn_ssh: null, pq_hybrid: null, import_user: null, backup_export: null });
const SEED_OPS = new Set('INIT_DEMO,UNLOCK_LIST,BLIND_EXEC,ADD_ENTRY,EDIT_ENTRY,IMPORT_ENTRY,DELETE_ENTRY,GEN_PASSWORD,ROTATE_PASS'.split(',')),
  V2_KINDS = new Set('rk1,hw_uv1,sync_relay,webauthn_ssh,pq_hybrid,import_user,backup_export'.split(',')), IMP_FMTS = new Set('csv,bitwarden,1pux,keepass,otpauth,aosvltbk1'.split(','));
const OPFS_SLOTS = ['alienkey_slot0_v2.hex', 'alienkey_slot1_v2.hex'], LS_SLOTS = [STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1], wOpfs = async (opfs, f, t) => { const w = await (await opfs.getFileHandle(f, { create: true })).createWritable();
  try { await w.write(t); await w.close(); } catch (e) { try { await w.abort(); } catch (_) {} throw e; } };

export class AlienVaultBridge {
  constructor(o = {}) {
    const _th = typeof window === 'undefined' && Boolean(o.testHarness); Object.defineProperty(this, 'testHarness', { get: () => _th, configurable: false });
    Object.assign(this, { manifest: o.manifest || null, fetchFn: typeof o.fetchFn === 'function' ? o.fetchFn : ((u) => globalThis.fetch(u)), bootId: Number(o.bootId || 1), workerInc: 0, authEpoch: 1, lockEpoch: 1, unlockAttemptGen: 0,
      revokeGen: 0, reqSeq: 1, fetchCount: 0, v2FetchCount: 0, pqFetchCount: 0, loaded: false, _loadingPromise: null, _v2LoadingPromise: null, _pqLoadingPromise: null, _spawnAbort: null, _opQueue: Promise.resolve(),
      _persistChain: Promise.resolve(), _lockDrain: Promise.resolve(), verifiedCid: '', wasmBytesLen: 0, wasmBytes: null, wasmModule: null, v2WasmBytes: null, v2WasmModule: null, v2VerifiedCid: '', pqWasmBytes: null, pqWasmModule: null,
      pqVerifiedCid: '', v2Results: EMPTY_V2(), _rk1Timer: null, storageBackend: 'memory', _pinnedBackend: '', webAuthnStatus: 'unprobed', healthReport: null, auditHead: '', worker: null, port: null, inProc: null, pending: new Map(),
      ownerLockRelease: null, ownerLockHeld: false, agentCooldownUntil: new Map(), locked: true, wipeAcked: true, activeTab: 'ALL', prodKdf: false, vaultHex: '', anchorSha256: '', vaultGen: 0, activeSlot: 0, storeUncertain: false,
      entries: [], selectedId: 0, revealedMap: new Map(), _revealTimers: new Map(), leases: [], audit: [], consentModal: null, lastStatus: 'Vault sealed - SecretSlots wiped', onChange: null });
  }
  setManifest(m) { if (!m || typeof m !== 'object') return;
    if (this.verifiedCid && m.vaultd?.cid && m.vaultd.cid !== this.verifiedCid) { this.wasmBytes = this.wasmModule = null; this.verifiedCid = '';
      this.wasmBytesLen = 0; } for (const [k, p] of [['vaultd_v2', 'v2'], ['vaultd_pq', 'pq']]) if (this[`${p}VerifiedCid`] && m[k]?.cid && m[k].cid !== this[`${p}VerifiedCid`]) { this[`${p}WasmBytes`] = this[`${p}WasmModule`] = null;
      this[`${p}VerifiedCid`] = ''; } this.manifest = m; }
  setAuthEpoch(ep) { const n = Number(ep); if (Number.isSafeInteger(n) && n > this.authEpoch) { this.authEpoch = n; if (!this.locked || this.loaded || this._loadingPromise || this.worker || this.inProc) this.onLockFence(); } }
  getRedactedSnapshot() { return Object.freeze({ locked: this.locked, wipeAcked: this.wipeAcked, loaded: this.loaded, fetchCount: this.fetchCount, v2FetchCount: this.v2FetchCount, pqFetchCount: this.pqFetchCount,
    verifiedCid: this.verifiedCid, v2VerifiedCid: this.v2VerifiedCid, pqVerifiedCid: this.pqVerifiedCid, storageBackend: this.storageBackend, vaultGen: this.vaultGen, auditHead: this.auditHead, entryCount: this.entries.length,
    activeLeases: this.leases.filter((l) => l.active).length, lastStatus: this.lastStatus }); }
  _setAuditHead(ah) { if (typeof ah === 'string' && HEX64_RE.test(ah)) this.auditHead = ah; } _emitChange() { this.onChange?.(); } _epochBad(ep, aep) { return this.lockEpoch !== ep || this.authEpoch !== aep; } _isFenced(ep,
    aep) { return this.locked || this.storeUncertain || this._epochBad(ep, aep); }
  _pushAudit(tag, detail) { this.audit.unshift({ ts: new Date().toISOString().slice(11, 19), tag, detail }); if (this.audit.length > 32) this.audit.length = 32; } _log(tag, audit, status = audit) { this.lastStatus = status;
    this._pushAudit(tag, audit); this._emitChange(); } _deny(error, audit = error, status = error) { this._log('DENIED', audit, status); return { ok: false, error }; }
  _chainPersist(fn) { const p = this._persistChain.then(fn, fn); this._persistChain = p.catch(() => {}); return p; } _enqueue(fn) { const p = this._opQueue.then(fn, fn); this._opQueue = p.catch(() => {});
    return p; } _unlockedOp(fn, err = 'ERR_STATE: vault locked or uncertain') { const ep = this.lockEpoch, aep = this.authEpoch; return this._enqueue(async () => (this._isFenced(ep, aep) ? { ok: false, error: err } : fn(ep, aep))); }
  _clearRevealTimers() { for (const [, t] of this._revealTimers) clearTimeout(t); this._revealTimers.clear(); if (this._rk1Timer) { clearTimeout(this._rk1Timer); this._rk1Timer = null; } }
  _redactRk1(lbl) { let ch = false;
    if (this.v2Results.rk1?.rk1_kit) { this.v2Results.rk1 = { ...this.v2Results.rk1, rk1_kit: lbl };
      ch = true; } if (this.v2Results.backup_export?.rk1_kit) { this.v2Results.backup_export = { ...this.v2Results.backup_export, rk1_kit: lbl, backup_hex: '' }; ch = true; } return ch; }
  clearReveals() { this._clearRevealTimers(); const ch = this.revealedMap.size > 0; this.revealedMap.clear(); if (this._redactRk1('(redacted)') || ch) this._emitChange(); } _armRk1Ttl() { if (this._rk1Timer) clearTimeout(this._rk1Timer);
    this._rk1Timer = setTimeout(() => { this._rk1Timer = null; this._redactRk1('(redacted after 30s TTL)'); this._emitChange(); }, 30000); }
  async _store() {
    let opfs = null; try { if ((typeof window === 'undefined' || window.top === window.self) && typeof globalThis.navigator?.storage?.getDirectory === 'function') opfs = await globalThis.navigator.storage.getDirectory(); } catch (_) {}
    if (opfs) { this.storageBackend = this._pinnedBackend = 'OPFS'; return { mode: 'OPFS', opfs }; } if (this._pinnedBackend === 'OPFS') return { mode: 'PIN_ERR' };
    if (globalThis.localStorage) { this.storageBackend = this._pinnedBackend = 'localStorage'; return { mode: 'LS' }; } this.storageBackend = 'memory'; return { mode: 'MEM' };
  }
  async _loadVerifiedAB() {
    try {
      const st = await this._store(); if (st.mode === 'PIN_ERR') return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (OPFS unavailable after pin; refusing localStorage split-brain)' };
      if (st.mode === 'MEM') return { ok: true, empty: true };
      let rawAnc = '';
      if (st.mode === 'OPFS') { try { rawAnc = await (await (await st.opfs.getFileHandle('alienkey_anchor_v2.json')).getFile()).text(); } catch (e) { if (e?.name !== 'NotFoundError') return { ok: false, error: `ERR_IO: OPFS anchor read failed (${String(e?.message || e)})` }; } } else rawAnc = globalThis.localStorage.getItem(STORAGE_KEY_ANCHOR) || '';
      if (!rawAnc) return this.vaultGen > 0 ? { ok: false, error: 'ERR_ROLLBACK: persisted A/B anchor missing after prior unlock' } : { ok: true, empty: true };
      if (rawAnc.length > 4096) return { ok: false, error: 'ERR_CORRUPT: persisted A/B anchor exceeds 4 KiB cap' };
      const anc = JSON.parse(rawAnc);
      if (!anc || !HEX64_RE.test(anc.anchorSha256 || '') || !(anc.slot === 0 || anc.slot === 1) || !Number.isSafeInteger(anc.vaultGen) || anc.vaultGen < 1) return { ok: false, error: 'ERR_CORRUPT: malformed persisted A/B anchor' };
      const hex = st.mode === 'OPFS' ? await (await (await st.opfs.getFileHandle(OPFS_SLOTS[anc.slot])).getFile()).text() : (globalThis.localStorage.getItem(LS_SLOTS[anc.slot]) || ''), bytes = hexToBytes(hex);
      if (!bytes) return { ok: false, error: 'ERR_CORRUPT: missing active A/B slot bytes' };
      if ((await sha256HexBrowser(bytes)) !== anc.anchorSha256) return { ok: false, error: 'ERR_CORRUPT: active A/B slot SHA-256 mismatch against anchor' };
      if (anc.vaultGen < this.vaultGen) return { ok: false, error: 'ERR_ROLLBACK: persisted vault_gen regressed' };
      Object.assign(this, { activeSlot: anc.slot, vaultGen: anc.vaultGen, anchorSha256: anc.anchorSha256, vaultHex: hex, prodKdf: Boolean(anc.prodKdf) }); return { ok: true, empty: false };
    } catch (e) { return { ok: false, error: `ERR_IO: A/B load failed (${String(e?.message || e)})` }; }
  }
  async _writeSlot(slot, hex, ancJson) { const st = await this._store(); if (st.mode === 'PIN_ERR') throw new Error('OPFS unavailable after pin (refusing localStorage split-brain)');
    if (st.mode === 'OPFS') { await wOpfs(st.opfs, OPFS_SLOTS[slot], hex);
      if (ancJson !== null) await wOpfs(st.opfs, 'alienkey_anchor_v2.json', ancJson); } else if (st.mode === 'LS') { globalThis.localStorage.setItem(LS_SLOTS[slot], hex);
      if (ancJson !== null) globalThis.localStorage.setItem(STORAGE_KEY_ANCHOR, ancJson); } }
  async _persistOrFence(hex, sha, gen) {
    if (!Number.isSafeInteger(gen) || gen < 1) { const e = 'ERR_CORRUPT: invalid vault_gen from wasm'; this._log('DENIED', e); await this.onLockFence(); return { ok: false, error: e }; }
    const per = await this._chainPersist(async () => { const slot = 1 - (this.activeSlot & 1);
      try { await this._writeSlot(slot, hex, JSON.stringify({ slot, vaultGen: gen, anchorSha256: sha, prodKdf: this.prodKdf })); this.activeSlot = slot; this.vaultGen = gen;
        if (!this.locked || this.storageBackend === 'memory') { this.vaultHex = hex; this.anchorSha256 = sha; } return { ok: true }; } catch (e) { this.storeUncertain = true;
        return { ok: false, error: `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${String(e?.message || e)})` }; } });
    if (!per.ok) { this._log('DENIED', per.error); await this.onLockFence(); } return per;
  }
  _scrubInactiveSlot(hex) { return this._chainPersist(async () => { try { await this._writeSlot(1 - (this.activeSlot & 1), hex, null);
    return { ok: true }; } catch (e) { return { ok: false, error: `ERR_IO: stale slot scrub failed (${String(e?.message || e)})` }; } }); }
  async _acquireOwnerWebLock() { if (this.ownerLockHeld) return true; if (typeof globalThis.navigator?.locks?.request !== 'function') return (typeof window === 'undefined' || this.testHarness) ? (this.ownerLockHeld = true) : false;
    return new Promise((res) => { try { globalThis.navigator.locks.request('alienkey-vault-owner', { ifAvailable: true },
      (l) => (!l ? res(false) : (this.ownerLockHeld = true, res(true), new Promise((rel) => { this.ownerLockRelease = rel; })))).catch(() => res(false)); } catch (_) { res(false); } }); }
  _releaseOwnerWebLock() { this.ownerLockHeld = false; const fn = this.ownerLockRelease; this.ownerLockRelease = null; fn?.(); } _manifestPin(k, f) { const s = this.manifest?.[k];
    if (!s || s.file !== f || !HEX64_RE.test(s.cid || '')) throw new Error(`ERR_CORRUPT: desktop_manifest.json missing valid ${k} SHA-256 pin`); return s.cid; }
  _invalidateEntryUi(id) { if (this._revealTimers.has(id)) { clearTimeout(this._revealTimers.get(id)); this._revealTimers.delete(id); } this.revealedMap.delete(id); for (const l of this.leases) if (l.entryId === id) l.active = false;
    if (this.consentModal?.entry?.id === id) this.consentModal = null; }
  _terminateWorkerNow() { const ab = this._spawnAbort; this._spawnAbort = null; ab?.(); try { this.worker?.terminate(); } catch (_) {} try { this.inProc?.terminate(); } catch (_) {} this.worker = this.port = this.inProc = null;
    this.loaded = false; }
  async ensureLoaded(expLock = this.lockEpoch) {
    await this._lockDrain; if (this.lockEpoch !== expLock) throw new Error('ERR_REVOKED: lock fence fired');
    if (this.loaded && (this.port || this.inProc)) return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    if (this._loadingPromise) { await this._loadingPromise; if (this.lockEpoch !== expLock || !this.loaded) throw new Error('ERR_REVOKED: lock fence fired during load');
      return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen }; }
    this._loadingPromise = (async () => {
      const wantCid = this._manifestPin('vaultd', 'vaultd.wasm'); if (!(await this._acquireOwnerWebLock())) throw new Error('ERR_BUSY: unable to acquire exclusive alienkey-vault-owner Web Lock');
      try {
        if (this.lockEpoch !== expLock) throw new Error('ERR_REVOKED: lock fence fired before fetch');
        if (!this.wasmBytes) { this.fetchCount++; const { bytes, cid, mod } = await fetchVerifiedWasm({ url: './vaultd.wasm', expectedCid: wantCid, fetchFn: this.fetchFn, label: 'vaultd.wasm', requireZeroImports: true });
          Object.assign(this, { wasmBytes: bytes, wasmModule: mod, verifiedCid: cid, wasmBytesLen: bytes.byteLength }); }
        if (this.lockEpoch !== expLock) throw new Error('ERR_REVOKED: lock fence fired during compile'); this.workerInc++;
        if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') await this._spawnWorker(expLock);
        else if (typeof window === 'undefined' || this.testHarness) this.inProc = createInProcVaultExec(this.wasmModule); else throw new Error('ERR_POLICY: isolated Web Worker unavailable in browser context');
        if (this.lockEpoch !== expLock) { this._terminateWorkerNow(); throw new Error('ERR_REVOKED: lock fence fired during worker init'); } this.loaded = true;
      } catch (e) { this._terminateWorkerNow(); this._releaseOwnerWebLock(); throw e; }
    })();
    try { await this._loadingPromise; return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen }; } finally { this._loadingPromise = null; }
  }
  async _spawnWorker(expLock) {
    const ch = new MessageChannel(), w = new Worker('./desktop_vault_worker.mjs', { type: 'module', name: 'vault_broker' }); this.worker = w; this.port = ch.port1;
    try {
      await new Promise((res, rej) => {
        let done = false; const fin = (fn, a) => { if (!done) { done = true; clearTimeout(tm); this._spawnAbort = null; fn(a); } }, tm = setTimeout(() => fin(rej, new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        this._spawnAbort = () => fin(rej, new Error('ERR_REVOKED: worker init aborted by lock fence')); w.onerror = (ev) => fin(rej, new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`));
        this.port.onmessage = ({ data: d }) => {
          if (d?.type === 'INIT_OK') { w.onerror = this.port.onmessageerror = () => { if (this.worker === w) this.onLockFence(); };
            this.port.onmessage = ({ data: m }) => { if (!m || typeof m.reqId !== 'number') return; const p = this.pending.get(m.reqId); if (!p) return; this.pending.delete(m.reqId);
              if (m.op !== 'WIPE_AND_ACK' && typeof m.lockEpoch === 'number' && m.lockEpoch !== this.lockEpoch) return p.resolve({ ok: false, error: 'ERR_STALE: reply discarded after lock_epoch advance' }); p.resolve(m);
              if (m.ok === false && typeof m.error === 'string' && (m.error.startsWith('ERR_TRAP:') || m.error.startsWith('ERR_STATE: vaultd.wasm not initialized'))) this.onLockFence(); };
            fin(res); }
          else if (d?.type === 'INIT_ERR') fin(rej, new Error(d.error || 'ERR_STATE: vault_broker init failed'));
        };
        const copy = this.wasmBytes.slice();
        w.postMessage({ type: 'INIT_VAULT_WORKER', port: ch.port2, wasmBytes: copy, bootId: this.bootId, workerInc: this.workerInc, authEpoch: this.authEpoch, lockEpoch: expLock, v2Cid: String(this.manifest?.vaultd_v2?.cid || ''),
          pqCid: String(this.manifest?.vaultd_pq?.cid || '') }, [ch.port2, copy.buffer]);
      });
    } catch (e) { try { w.terminate(); } catch (_) {} if (this.worker === w) this.worker = this.port = null; throw e; }
  }
  _rpcPort(payload, ms, timeoutErr, mut = false, xfer = undefined) { return new Promise((res) => { const tm = setTimeout(() => { this.pending.delete(payload.reqId); if (mut) this.storeUncertain = true; this.onLockFence();
    res({ ok: false, error: timeoutErr }); }, ms);
    this.pending.set(payload.reqId, { resolve: (r) => { clearTimeout(tm); res(r); } });
    try { xfer ? this.port.postMessage(payload, xfer) : this.port.postMessage(payload); } catch (e) { clearTimeout(tm); this.pending.delete(payload.reqId); res({ ok: false, error: `ERR_IO: ${String(e?.message || e)}` }); } }); }
  async _callWorker(op, fields = {}, capLock = this.lockEpoch, capAuth = this.authEpoch, mut = false) {
    try { await this.ensureLoaded(capLock); } catch (e) { return { ok: false, error: String(e?.message || e) }; } if (this._epochBad(capLock, capAuth)) return { ok: false, error: 'ERR_REVOKED: epoch changed before dispatch' };
    let seedHex = ''; if (this.inProc && SEED_OPS.has(op)) { try { seedHex = randomHex(32); } catch (e) { return { ok: false, error: String(e?.message || e) }; } }
    const payload = { ...fields, reqId: this.reqSeq++, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: capAuth, lockEpoch: capLock, seedHex, prodKdf: typeof fields.prodKdf === 'boolean' ? fields.prodKdf : this.prodKdf };
    return this.inProc ? this.inProc.run(payload) : this._rpcPort(payload, (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' || op === 'ROTATE_PASS') && payload.prodKdf ? 30000 : 15000,
      'ERR_TIMEOUT: vault_broker timed out (executor terminated)', mut);
  }
  async unlockVault(passphrase, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch, ugen = ++this.unlockAttemptGen, stale = () => this._epochBad(ep, aep) || this.unlockAttemptGen !== ugen;
    return this._enqueue(async () => {
      if (stale()) return { ok: false, error: 'ERR_REVOKED: queued unlock cancelled by lock/auth fence' };
      const pass = String(passphrase || ''); if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' }; if (this.storeUncertain) return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (reconciliation required)' };
      try { await this.ensureLoaded(ep); } catch (e) { return this._deny(String(e?.message || e)); }
      const loaded = await this._loadVerifiedAB();
      if (!loaded.ok && !opts.freshDemo) { this._deny(loaded.error); await this.onLockFence(); return { ok: false, error: loaded.error }; } if (stale()) return { ok: false, error: 'ERR_REVOKED: unlock cancelled' };
      const effProd = (!this.vaultHex || opts.freshDemo) ? (typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true) : this.prodKdf; let res;
      if (!this.vaultHex || opts.freshDemo) { if (opts.freshDemo) this.vaultGen = 0; this.prodKdf = effProd; res = await this._callWorker('INIT_DEMO', { pass, prodKdf: effProd }, ep, aep, true);
        if (res.ok && !stale()) { if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf; const per = await this._persistOrFence(res.vault_hex, res.anchor_sha256, Number(res.vault_gen || 1));
          if (!per.ok) return per; } } else res = await this._callWorker('UNLOCK_LIST', { vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf: effProd }, ep, aep, false);
      if (stale()) { this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence'); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: late unlock rejected after lock fence' }; } if (!res.ok) return this._deny(res.error, `Unlock failed: ${res.error}`);
      this.locked = false; this.wipeAcked = true; if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf; if (Number.isSafeInteger(res.vault_gen) && res.vault_gen >= 1) this.vaultGen = res.vault_gen;
      this._setAuditHead(res.audit_head); this.entries = Array.isArray(res.entries) ? res.entries : []; this.selectedId = this.entries[0]?.id || 0; this.clearReveals(); this.leases = []; this.healthReport = null;
      this._log('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'demo KDF'}; store=${this.storageBackend})`, `Unlocked (gen=${this.vaultGen}, ${this.entries.length} entries, ${this.storageBackend})`);
      return { ok: true, entries: this.entries, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead, anchorSha256: this.anchorSha256, storageBackend: this.storageBackend };
    });
  }
  async _commitEntries(r, ep, aep, lbl, invId = 0) { const per = await this._persistOrFence(r.vault_hex, r.anchor_sha256, Number(r.vault_gen)); if (!per.ok) return per;
    if (this.locked || this._epochBad(ep, aep)) return { ok: false, error: `ERR_REVOKED: locked during ${lbl} persist` }; this._setAuditHead(r.audit_head); this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
    if (invId) this._invalidateEntryUi(invId); this.healthReport = null; return null; }
  _mutateEntry(op, fields, lbl, fail, invId, onOk) { return this._unlockedOp(async (ep, aep) => { const r = await this._callWorker(op, fields, ep, aep, true);
    if (this._epochBad(ep, aep)) return { ok: false, error: `ERR_REVOKED: ${lbl} cancelled` }; if (!r.ok) return this._deny(r.error, `${fail}: ${r.error}`); const err = await this._commitEntries(r, ep, aep, lbl, invId);
    if (err) return err; const out = onOk(r); this._emitChange(); return out; }); }
  addEntry({ catId = 3, label = '', username = '', url = '', secret = '' } = {}) { return this._mutateEntry('ADD_ENTRY', { catId, label, username, url, secret }, 'add', 'Add failed', 0,
    (r) => { this._log('CREATED', `Entry #${r.entry_id} persisted (gen=${this.vaultGen}, ${this.storageBackend})`, `Added entry #${r.entry_id} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`);
    return { ok: true, entryId: r.entry_id, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries }; }); }
  editEntry(entryId, { label = '', username = '', url = '', secret = '' } = {}) { return this._mutateEntry('EDIT_ENTRY', { entryId, label, username, url, secret }, 'edit', `Edit #${entryId} failed`, entryId,
    () => { this._log('UPDATED', `Entry #${entryId} edited & leases revoked (gen=${this.vaultGen})`, `Updated entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`);
    return { ok: true, entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries }; }); }
  deleteEntry(entryId) { return this._mutateEntry('DELETE_ENTRY', { entryId }, 'delete', `Delete #${entryId} failed`, entryId,
    () => { this._log('DELETED', `Entry #${entryId} deleted (gen=${this.vaultGen})`, `Deleted entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`);
    return { ok: true, deletedId: entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries }; }); }
  generatePassword(length = 24) { return this._unlockedOp((ep, aep) => this._callWorker('GEN_PASSWORD', { length }, ep, aep, false)); }
  runHealthAudit() { return this._unlockedOp(async (ep, aep) => { const r = await this._callWorker('HEALTH_AUDIT', {}, ep, aep, false); if (this._epochBad(ep, aep)) return { ok: false, error: 'ERR_REVOKED: health audit cancelled' };
    if (r.ok) { this.healthReport = { total: r.total, weak: r.weak, reused: r.reused, legacyTotp: r.legacy_totp, summary: r.summary ||
      `RAM-only Health: total=${r.total} | weak=${r.weak} | reused=${r.reused} | legacy_totp=${r.legacy_totp}` };
      this._log('HEALTH', `Health audit: ${r.total} entries, ${r.weak} weak, ${r.reused} reused`); } return r; }); }
  rotatePassphrase(oldPass, newPass, opts = {}) {
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._callWorker('ROTATE_PASS', { oldPass, newPass, prodKdf: typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true }, ep, aep, true);
      if (this._epochBad(ep, aep)) return { ok: false, error: 'ERR_REVOKED: rotation cancelled' };
      if (!r.ok) { const em = String(r.error || ''); this.lastStatus = em; this._pushAudit('DENIED', `Passphrase rotation failed: ${em}`);
        if (!em.startsWith('ERR_AUTH:') && !em.startsWith('ERR_ARG:') && !em.startsWith('ERR_POLICY:')) await this.onLockFence(); else this._emitChange(); return r; }
      if (typeof r.prod_kdf === 'boolean') this.prodKdf = r.prod_kdf; const per = await this._persistOrFence(r.vault_hex, r.anchor_sha256, Number(r.vault_gen)); if (!per.ok) return per;
      const sc = await this._scrubInactiveSlot(r.vault_hex);
      if (!sc.ok) { this.storeUncertain = true; const e = `Rotation committed (gen=${this.vaultGen}) but stale-slot scrub failed: ${sc.error}`; this._log('ALERT', e); return { ok: false, error: e, vaultGen: this.vaultGen }; }
      if (this.locked || this._epochBad(ep, aep)) return { ok: false, error: 'ERR_REVOKED: locked during rotate persist' };
      this._setAuditHead(r.audit_head); for (const l of this.leases) l.active = false; this.consentModal = null; this.clearReveals();
      this._log('ROTATED', `Master VMK rotated, stale slot scrubbed & capabilities revoked (gen=${this.vaultGen})`, `Master passphrase rotated (prod Argon2id, stale slot scrubbed, gen=${this.vaultGen})`);
      return { ok: true, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead };
    });
  }
  revealOrTotp(entryId, callerDom = 19, opts = {}) {
    return this._unlockedOp(async (ep, aep) => {
      let rid = Number.isInteger(opts.receiptId) ? opts.receiptId : 0;
      if (rid === 0 && !opts.skipReceipt && callerDom === 19) { const beg = await this._callWorker('BEGIN_CONSENT', { entryId, actMask: 16 }, ep, aep, false);
        if (!beg.ok) { this._pushAudit('DENIED', `Reveal consent blocked (entry #${entryId}): ${beg.error}`); this._emitChange();
          return beg; } const rc = await this._callWorker('ISSUE_REVEAL_RECEIPT', { entryId, consentId: beg.consent_id, consentToken: beg.consent_token }, ep, aep, false);
        if (!rc.ok) return rc; rid = rc.receipt_id; }
      const r = await this._callWorker('REVEAL_OR_TOTP', { callerDom, entryId, receiptId: rid }, ep, aep, false); if (this._epochBad(ep, aep)) return { ok: false, error: 'ERR_REVOKED: reveal cancelled' };
      if (r.ok && callerDom === 19) { this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind }); if (this._revealTimers.has(entryId)) clearTimeout(this._revealTimers.get(entryId));
        this._revealTimers.set(entryId, setTimeout(() => { this._revealTimers.delete(entryId); this.revealedMap.delete(entryId); this._emitChange(); }, Math.max(1000, Math.min(30, Number(r.totp_rem_sec || 30)) * 1000)));
        this._pushAudit('REVEALED', `Single-use receipt #${rid} burned -> entry #${entryId} (auto-clears <= 30s)`); }
      else if (r.ok) { this._pushAudit('ALERT', `Unexpected reveal for non-UI caller dom=${callerDom}`); this._emitChange();
        return { ok: false, error: 'ERR_PERM: non-UI reveal blocked by bridge' }; } else this._pushAudit('DENIED', `Reveal blocked (dom=${callerDom}, entry #${entryId}): ${r.error}`);
      this._emitChange(); return r;
    });
  }
  openBlindConsent(entryId) {
    if (this.locked || this.storeUncertain) return { ok: false, error: 'ERR_STATE: vault locked or uncertain' }; const e = this.entries.find((x) => x.id === entryId); if (!e) return { ok: false, error: 'ERR_NOENT: entry not found' };
    if (e.cat === 1 || !e.delegable) return this._deny('ERR_PERM: CAT-OS credentials can never be delegated to agents', `CAT-OS / non-delegable blocked for entry #${entryId} (Root 9)`);
    const cd = this.agentCooldownUntil.get(13) || 0;
    if (!this.testHarness && monoNowMs() < cd) { this.lastStatus = `ERR_COOLDOWN: agent dom=13 cooldown active (${Math.ceil((cd - monoNowMs()) / 1000)}s remaining)`; this._emitChange(); return { ok: false, error: this.lastStatus }; }
    const mode = e.kind === 9 ? 2 : e.kind === 10 ? 3 : e.kind === 11 ? 4 : e.cat === 2 ? 5 : 1, ep = this.lockEpoch, aep = this.authEpoch;
    this.consentModal = { entry: e, agentDom: 13, agentName: 'alien-ai (dom=13)', mode, passkeyOnlyOnce: mode === 2, openedMonoMs: monoNowMs(), armed: false,
      _consentPromise: this._enqueue(() => this._callWorker('BEGIN_CONSENT', { entryId: e.id, actMask: 1, agentDom: 13, authMode: mode, maxTier: mode === 2 ? 1 : 2 }, ep, aep, false)) };
    this._emitChange(); return { ok: true, modal: this.consentModal };
  }
  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    if (this.locked || this.storeUncertain) { this.consentModal = null; return { ok: false, error: 'ERR_STATE: vault locked or uncertain' }; } const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    if (decision === 1 && ((scopeTier !== 1 && scopeTier !== 2) || (m.passkeyOnlyOnce && scopeTier !== 1))) return { ok: false, error: 'ERR_ARG: invalid scopeTier for credential mode' };
    const elapsed = (this.testHarness && opts.forceElapsedMs !== undefined) ? Number(opts.forceElapsedMs) : (monoNowMs() - m.openedMonoMs);
    if (decision === 1 && elapsed < ARM_DELAY_MS) return this._deny('ERR_ARMING: 400 ms anti-clickjacking delay active', `Pre-400ms click blocked (${Math.round(elapsed)}ms < 400ms anti-clickjacking)`,
      `Blocked: wait 400 ms arming delay (${Math.round(elapsed)} ms)`);
    this.consentModal = null;
    if (decision !== 1) { this.agentCooldownUntil.set(m.agentDom, monoNowMs() + 10000);
      return this._deny('ERR_DENIED: user denied blind delegation', `User denied blind delegation for ${m.agentName} -> ${m.entry.target} (10s cooldown armed)`, 'Delegation denied (10s agent cooldown armed)'); }
    const ep = this.lockEpoch, aep = this.authEpoch, beg = m._consentPromise ? await m._consentPromise : null; if (!beg?.ok || this._epochBad(ep, aep)) return this._deny(beg?.error || 'ERR_REVOKED: Wasm consent challenge unavailable');
    const mintRes = await this._enqueue(() => this._callWorker('MINT_LEASE', { agentDom: m.agentDom, entryId: m.entry.id, authMode: m.mode, scopeTier, consentId: beg.consent_id, consentToken: beg.consent_token,
      ...(this.testHarness && opts.forceElapsedMs !== undefined ? { _testAdvanceMs: Number(opts.forceElapsedMs) } : {}) }, ep, aep, false));
    if (!mintRes.ok || this._epochBad(ep, aep)) return this._deny(mintRes.error || 'ERR_REVOKED: mint cancelled');
    const lease = { id: Number(mintRes.lease_id), agentDom: m.agentDom, agentName: m.agentName, entryId: m.entry.id, label: m.entry.label, target: m.entry.target + (m.entry.path || ''), mode: m.mode, used: 0,
      maxUses: Number(mintRes.max_uses), expiresAt: Number(mintRes.exp_ms), active: true };
    this.leases.unshift(lease); this._pushAudit('MINTED', `Wasm Lease #${lease.id}: ${lease.agentName} -> ${lease.target} (${lease.maxUses}x, BLIND ONLY)`);
    const execRes = await this.executeBlindLease(lease.id, { topFrame: (typeof window !== 'undefined' && window.top !== window.self) ? 0 : 1 }); this._emitChange(); return { ok: execRes.ok, lease, exec: execRes };
  }
  executeBlindLease(leaseId, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch, rgen = this.revokeGen;
    return this._enqueue(async () => {
      const l = this.leases.find((x) => x.id === leaseId);
      if (this._isFenced(ep, aep) || this.revokeGen !== rgen || !l || !l.active || l.used >= l.maxUses) { this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or exhausted`); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: lease inactive or expired' }; }
      let chalHex = ''; if (l.mode === 2) { try { chalHex = typeof opts.chalHex === 'string' && opts.chalHex.length >= 32 ? opts.chalHex : randomHex(32); } catch (e) { return { ok: false, error: String(e?.message || e) }; } }
      const topFrame = (this.testHarness && opts.topFrame !== undefined) ? opts.topFrame : ((typeof window !== 'undefined' && window.top !== window.self) ? 0 : 1), r = await this._callWorker('BLIND_EXEC',
        { leaseId: l.id, agentDom: l.agentDom, entryId: l.entryId, authMode: l.mode, topFrame, chalHex }, ep, aep, l.mode === 2);
      if (this._epochBad(ep, aep) || this.revokeGen !== rgen || !l.active) return { ok: false, error: 'ERR_REVOKED: blind exec cancelled by lock/revoke fence' };
      if (r.ok) { if (++l.used >= l.maxUses) l.active = false;
        if (r.vault_hex && r.anchor_sha256) { if (!Number.isSafeInteger(r.vault_gen) || r.vault_gen <= this.vaultGen) { this.lastStatus = 'ERR_ROLLBACK: Wasm blind exec returned non-advancing vault_gen'; await this.onLockFence();
          return { ok: false, error: this.lastStatus }; } const err = await this._commitEntries(r, ep, aep, 'blind');
          if (err) return err; } this._log('PUBLISHED BLIND', `Lease #${l.id} ${r.mode} -> ${l.target} (0 secrets leaked)`,
            `INJECTED_BLIND (${r.mode}) rcpt=${String(r.receipt_hmac || '').slice(0, 12)}.. (0 secret bytes to agent)`); } else this._log('DENIED', `Lease #${l.id} blocked: ${r.error}`, r.error);
      return r;
    });
  }
  async revokeLease(leaseId) {
    const ep = this.lockEpoch, aep = this.authEpoch; this.revokeGen++; for (const l of this.leases) if (leaseId === 0 || l.id === leaseId) l.active = false;
    let okW = true, fenced = false;
    if (!this.locked &&
      this.loaded) { const r = await this._enqueue(async () => ((this.locked || this._epochBad(ep, aep)) ? { ok: false, fenced: true, error: 'ERR_REVOKED' } : this._callWorker('REVOKE_LEASE', { leaseId }, ep, aep, false)));
      fenced = Boolean(r?.fenced || this.locked || this._epochBad(ep, aep)); okW = Boolean(r?.ok); }
    if (fenced) return { ok: true, fenced: true };
    if (!okW) { this.storeUncertain = true;
      this._log('REVOKE-FAILED', `Lease #${leaseId} Wasm revoke failed; marked uncertain`, 'ERR_STATE: lease revoke failed (vault marked uncertain)'); } else this._log('REVOKED',
        leaseId === 0 ? 'KILL ALL LEASES executed inside vaultd.wasm' : `Lease #${leaseId} revoked inside vaultd.wasm`, leaseId === 0 ? 'All active leases revoked' : `Lease #${leaseId} revoked`);
    return { ok: okW };
  }
  async _ensureLabWasm(p, mk, file) {
    const want = this._manifestPin(mk, file), [bK, mK, cK, fK, pK] = [`${p}WasmBytes`, `${p}WasmModule`, `${p}VerifiedCid`, `${p}FetchCount`, `_${p}LoadingPromise`], ready = () => Boolean(this[bK] && this[mK] && this[cK] === want),
      snap = () => ({ ok: true, cid: this[cK], bytes: this[bK].byteLength, wasmBytes: this[bK], wasmModule: this[mK] });
    if (ready()) return snap(); if (this[pK]) { await this[pK]; if (!ready() || this.manifest?.[mk]?.cid !== want) throw new Error(`ERR_REVOKED: ${mk} manifest changed during load`); return snap(); }
    this[pK] = (async () => { this[fK]++; const { bytes, cid, mod } = await fetchVerifiedWasm({ url: `./${file}`, expectedCid: want, fetchFn: this.fetchFn, label: file, requireZeroImports: true });
      if (this.manifest?.[mk]?.cid !== want) throw new Error(`ERR_REVOKED: ${mk} manifest changed during compile`); this[bK] = bytes; this[mK] = mod; this[cK] = cid; })();
    try { await this[pK]; if (!ready()) throw new Error(`ERR_REVOKED: ${mk} invalidated after load`); return snap(); } finally { this[pK] = null; }
  }
  ensureV2Loaded() { return this._ensureLabWasm('v2', 'vaultd_v2', 'vaultd_v2.wasm'); } ensurePqLoaded() { return this._ensureLabWasm('pq', 'vaultd_pq', 'vaultd_pq.wasm'); }
  async _dispatchLab(isPq, op, portPayload, inProcFn, ep, aep, cancelMsg) {
    let mod; try { mod = isPq ? await this.ensurePqLoaded() : await this.ensureV2Loaded(); } catch (e) { if (this.locked || this._epochBad(ep, aep)) return { ok: false,
      error: `ERR_REVOKED: ${cancelMsg}` }; this.lastStatus = String(e?.message || e); this._emitChange(); return { ok: false, error: this.lastStatus }; }
    if (this._isFenced(ep, aep)) return { ok: false, error: `ERR_REVOKED: ${cancelMsg}` };
    const r = this.port ? await (() => { const copy = mod.wasmBytes.slice();
      return this._rpcPort({ reqId: this.reqSeq++, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: aep, lockEpoch: ep, ...portPayload, [op === 'RUN_PQ_LAB' ? 'pqWasmBytes' : 'v2WasmBytes']: copy }, 20000,
        `ERR_TIMEOUT: ${op} timed out`, false, [copy.buffer]); })() : (this.inProc ? inProcFn(mod) : { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' });
    return (this.locked || this._epochBad(ep, aep)) ? { ok: false, error: `ERR_REVOKED: ${cancelMsg}` } : r;
  }
  runV2Lab(demoKind, extra = {}) {
    return this._unlockedOp(async (ep, aep) => {
      if (!V2_KINDS.has(demoKind)) { this.lastStatus = `ERR_NOSYS: unknown v2 demo ${String(demoKind)}`; this._emitChange(); return { ok: false, error: this.lastStatus }; }
      const isPq = demoKind === 'pq_hybrid', r = await this._dispatchLab(isPq, isPq ? 'RUN_PQ_LAB' : 'RUN_V2_LAB',
        { demoKind, importFormat: extra.importFormat || '', importText: extra.importText || '', backupPass: extra.backupPass || '', sealMode: extra.sealMode || 'passphrase' },
        (m) => { try { return runInProcV2Lab(m.wasmModule, demoKind, randomHex(32), extra, false); } catch (e) { return { ok: false, error: String(e?.message || e) }; } }, ep, aep, 'lab cancelled by lock fence');
      if (r?.ok) { this.v2Results[demoKind] = r; if (demoKind === 'rk1' || (demoKind === 'backup_export' && r.rk1_kit)) this._armRk1Ttl();
        this._log(isPq ? 'PQ-LAB' : 'V2-LAB', `${demoKind} PASS (0-import ${isPq ? 'vaultd_pq.wasm' : 'vaultd_v2.wasm'})`, `AlienKey ${isPq ? 'v2.1 PQ' : 'v2'} Lab (${demoKind}): PASS`); } else { this.lastStatus = String(r?.error ||
          'ERR_STATE: lab failed');
        this._emitChange(); } return r;
    }, 'ERR_STATE: unlock AlienKey first');
  }
  importIntoLiveVault(format, textOrHex, backupKey = '') {
    if (!IMP_FMTS.has(format)) return Promise.resolve({ ok: false, error: `ERR_ARG: unknown import format ${String(format)}` });
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._dispatchLab(false, 'IMPORT_INTO_LIVE_VAULT', { importFormat: format, importText: format === 'aosvltbk1' ? '' : textOrHex, backupHex: format === 'aosvltbk1' ? textOrHex : '', backupKey },
        (m) => runInProcLiveImport(this.inProc, m.wasmModule, format, textOrHex, backupKey), ep, aep, 'import cancelled');
      if (!r?.ok) { this.lastStatus = String(r?.error || 'ERR_FORMAT: import failed'); this._emitChange(); return r; } const err = await this._commitEntries(r, ep, aep, 'import'); if (err) return err;
      this._log('IMPORTED', `${r.importedCount} entries from ${format} persisted atomically to ${this.storageBackend}`,
        `Imported ${r.importedCount}/${r.totalParsed} entries (delegable=0) into ${this.storageBackend} vault (gen=${this.vaultGen})`);
      return { ok: true, importedCount: r.importedCount, totalParsed: r.totalParsed, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
    }, 'ERR_STATE: unlock AlienKey first');
  }
  exportLiveBackup({ sealMode = 'passphrase', backupPass = '' } = {}) { return this._unlockedOp(async (ep,
    aep) => { const r = await this._dispatchLab(false, 'EXPORT_LIVE_BACKUP', { sealMode, backupPass }, (m) => runInProcLiveExport(this.inProc, m.wasmModule, sealMode, backupPass), ep, aep, 'export cancelled');
    if (r?.ok) { this.v2Results.backup_export = r; if (r.rk1_kit) this._armRk1Ttl();
      this._log('EXPORTED', `Live vault sealed as ${r.seal_mode} (${r.exported_count} entries, ${r.backup_bytes} B)`,
        `Exported ${r.exported_count} live entries (${r.kdf}, ${r.backup_bytes} B)`); } else { this.lastStatus = String(r?.error || 'ERR_STATE: live backup export failed');
      this._emitChange(); } return r; }, 'ERR_STATE: unlock AlienKey first'); }
  async probeBrowserWebAuthn() { try { const p = globalThis.PublicKeyCredential;
    this.webAuthnStatus = !p ? 'PublicKeyCredential unavailable' : (typeof p.isUserVerifyingPlatformAuthenticatorAvailable === 'function' ? ((await p.isUserVerifyingPlatformAuthenticatorAvailable()) ? 'Platform Authenticator READY (Touch ID / Face ID)' : 'WebAuthn API available (no platform UV)') : 'WebAuthn API present'); } catch (_) { this.webAuthnStatus = 'WebAuthn API restricted'; } this._emitChange();
    return this.webAuthnStatus; }
  async runVaultProbe(probeId) {
    if (this.locked) return { ok: false, blocked: false, error: 'Unlock AlienKey first' };
    const ep = this.lockEpoch, aep = this.authEpoch, call = (op, f) => this._enqueue(() => this._callWorker(op, f, ep, aep, false)), probes = { 'agent-reveal': () => this.revealOrTotp(3, 13),
      'os-delegate': () => this.openBlindConsent(1), 'forged-receipt': () => call('REVEAL_OR_TOTP', { callerDom: 19, entryId: 3, receiptId: 999999 }),
      'unleased-blind': () => call('BLIND_EXEC', { leaseId: 999999, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1 }), 'path2-wasm': () => call('BLIND_EXEC', { leaseId: 1, agentDom: 13, entryId: 5, authMode: 4, topFrame: 1 }) };
    if (!Object.hasOwn(probes, probeId)) return { ok: false, blocked: false, error: 'Unknown probe' }; const r = await probes[probeId]();
    if (this.locked || this._epochBad(ep, aep)) return { ok: false, blocked: false, error: 'ERR_REVOKED: lock fence' };
    const blocked = Boolean(r && r.ok === false); this._log(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${r?.error || 'unexpected allow'}`, `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${r?.error || ''}`);
    return { ok: true, blocked, error: r?.error || '' };
  }
  async onLockFence() {
    this.lockEpoch++; this.unlockAttemptGen++; this.revokeGen++; this.locked = true; this.wipeAcked = false; this.entries = []; this.healthReport = null; this.auditHead = '';
    if (this.storageBackend !== 'memory') { this.vaultHex = ''; this.anchorSha256 = ''; } this._clearRevealTimers(); this.revealedMap.clear(); this.consentModal = null; this.v2Results = EMPTY_V2();
    for (const l of this.leases) l.active = false; for (const [, p] of this.pending) p.resolve({ ok: false, error: 'ERR_REVOKED: lock fence' }); this.pending.clear();
    const ab = this._spawnAbort; this._spawnAbort = null; ab?.(); const [wRef, pRef, inRef] = [this.worker, this.port, this.inProc]; this.worker = this.port = this.inProc = null; this.loaded = false;
    this.lastStatus = 'Locking vault - wiping SecretSlots...'; this._emitChange();
    const fin = async () => {
      let acked = true;
      if (inRef) { acked = Boolean(inRef.run({ op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch })?.acked); try { inRef.terminate(); } catch (_) {} }
      else if (wRef && pRef) { acked = await new Promise((res) => { let d = false; const set = (ok) => { if (!d) { d = true; clearTimeout(tm); try { wRef.terminate(); } catch (_) {} res(ok); } }, tm = setTimeout(() => set(false), 50);
        pRef.onmessage = (ev) => { if (ev?.data?.op === 'WIPE_AND_ACK') set(Boolean(ev.data.acked)); };
        try { pRef.postMessage({ reqId: this.reqSeq++, op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch }); } catch (_) { set(false); } }); }
      try { await this._persistChain; } catch (_) {} this._releaseOwnerWebLock(); this.wipeAcked = acked; this._log('LOCKED', acked ? 'Vault locked - SecretSlots wiped' : 'Vault locked (forced stop)');
      return { ok: true, wipeAcked: acked, lockEpoch: this.lockEpoch };
    };
    const p = this._lockDrain.then(fin, fin); this._lockDrain = p.catch(() => {}); return p;
  }
}

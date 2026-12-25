// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded stateful AlienKey vault bridge: worker lifecycle, A/B
// storage I/O and lock fences. Anchor, consent, cooldown and lease decisions are Pure Alien (desktop_ui_vault_sm.aln).
import { fetchVerifiedWasm, HEX64_RE, sha256HexBrowser, ui } from './desktop_core.mjs';
import { STORAGE_KEY_ANCHOR, STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1, createInProcVaultExec, hexToBytes, isValidLabKind, monoNowMs, randomHex, runInProcLiveExport, runInProcLiveImport, runInProcV2Lab } from './desktop_vault_runtime.mjs';
export { mountAlienKeyPanel } from './desktop_vault_ui.mjs';

const EMPTY_V2 = () => ({ rk1: null, hw_uv1: null, sync_relay: null, webauthn_ssh: null, pq_hybrid: null, import_user: null, backup_export: null }), msgOf = (e) => String(e?.message || e), fail = (error) => ({ ok: false, error });
const SEED_OPS = new Set('INIT_DEMO,UNLOCK_LIST,BLIND_EXEC,ADD_ENTRY,EDIT_ENTRY,IMPORT_ENTRY,DELETE_ENTRY,GEN_PASSWORD,ROTATE_PASS'.split(',')), IMP_FMTS = new Set('csv,bitwarden,1pux,keepass,otpauth,aosvltbk1'.split(','));
const OPFS_SLOTS = ['alienkey_slot0_v2.hex', 'alienkey_slot1_v2.hex'], OPFS_ANCHOR = 'alienkey_anchor_v2.json', LS_SLOTS = [STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1], UNLOCK_FIRST = 'ERR_STATE: unlock AlienKey first',
  SPLIT = 'refusing localStorage split-brain';
const wOpfs = async (opfs, f, t) => { const w = await (await opfs.getFileHandle(f, { create: true })).createWritable(); try { await w.write(t); await w.close(); } catch (e) { try { await w.abort(); } catch (_) {} throw e; } };
const rOpfs = async (opfs, f) => (await (await opfs.getFileHandle(f)).getFile()).text(), stop = (result) => { throw Object.assign(new Error(result?.error || 'stopped'), { result }); };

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
    for (const [k, vc, b, md] of [['vaultd', 'verifiedCid', 'wasmBytes', 'wasmModule'], ['vaultd_v2', 'v2VerifiedCid', 'v2WasmBytes', 'v2WasmModule'], ['vaultd_pq', 'pqVerifiedCid', 'pqWasmBytes', 'pqWasmModule']])
      if (this[vc] && m[k]?.cid && m[k].cid !== this[vc]) { this[b] = this[md] = null; this[vc] = ''; if (k === 'vaultd') this.wasmBytesLen = 0; } this.manifest = m; }
  setAuthEpoch(ep) { const n = Number(ep); if (Number.isSafeInteger(n) && n > this.authEpoch) { this.authEpoch = n; if (!this.locked || this.loaded || this._loadingPromise || this.worker || this.inProc) this.onLockFence(); } }
  getRedactedSnapshot() { const { locked, wipeAcked, loaded, fetchCount, v2FetchCount, pqFetchCount, verifiedCid, v2VerifiedCid, pqVerifiedCid, storageBackend, vaultGen, auditHead, lastStatus } = this;
    return Object.freeze({ locked, wipeAcked, loaded, fetchCount, v2FetchCount, pqFetchCount, verifiedCid, v2VerifiedCid, pqVerifiedCid, storageBackend, vaultGen, auditHead, entryCount: this.entries.length,
      activeLeases: this.leases.filter((l) => l.active).length, lastStatus }); }
  _setAuditHead(ah) { if (typeof ah === 'string' && HEX64_RE.test(ah)) this.auditHead = ah; } _emitChange() { try { this.onChange?.(); } catch (e) { this.lastRenderError = msgOf(e); } } _epochBad(ep, aep) { return this.lockEpoch !== ep || this.authEpoch !== aep; }
  _pushAudit(tag, detail) { this.audit.unshift({ ts: new Date().toISOString().slice(11, 19), tag, detail }); if (this.audit.length > 32) this.audit.length = 32; }
  _log(tag, audit, status = audit) { this.lastStatus = status; this._pushAudit(tag, audit); this._emitChange(); } _deny(error, audit = error, status = error) { this._log('DENIED', audit, status); return fail(error); }
  _say(error) { this.lastStatus = error; this._emitChange(); return fail(error); }
  _chain(k, fn) { const p = this[k].then(fn, fn); this[k] = p.catch(() => {}); return p; } _enqueue(fn) { return this._chain('_opQueue', fn); }

  // Fenced operation context: captured before queueing, re-checked after every await. A fence leaves through stop().
  _ctx(what) { return { what, ep: this.lockEpoch, aep: this.authEpoch }; }
  _alive(c, r) { if (this._epochBad(c.ep, c.aep)) stop(fail(`ERR_REVOKED: ${c.what} cancelled by lock fence`)); return r; }
  _queued(c, fn, err = null) { return this._enqueue(async () => { if (err && (this.locked || this.storeUncertain || this._epochBad(c.ep, c.aep))) return fail(err); try { return await fn(c); } catch (e) { if (e?.result) return e.result;
    throw e; } }); }
  _op(what, fn, err = 'ERR_STATE: vault locked or uncertain') { return this._queued(this._ctx(what), fn, err); }
  // Not async: callers write `this._alive(c, await this._call(...))`, so no turn separates the fence check from the use of a reply.
  _call(c, op, fields = {}, mut = false) { return this._callWorker(op, fields, c.ep, c.aep, mut); }

  _dropReveal(id) { clearTimeout(this._revealTimers.get(id)); this._revealTimers.delete(id); this.revealedMap.delete(id); }
  _clearRevealTimers() { for (const t of this._revealTimers.values()) clearTimeout(t); this._revealTimers.clear(); clearTimeout(this._rk1Timer); this._rk1Timer = null; }
  _redactRk1(lbl) { const v = this.v2Results, had = Boolean(v.rk1?.rk1_kit || v.backup_export?.rk1_kit); if (v.rk1?.rk1_kit) v.rk1 = { ...v.rk1, rk1_kit: lbl }; if (v.backup_export?.rk1_kit) v.backup_export = {
    ...v.backup_export, rk1_kit: lbl, backup_hex: '' }; return had; }
  clearReveals() { this._clearRevealTimers(); const ch = this.revealedMap.size > 0; this.revealedMap.clear(); if (this._redactRk1('(redacted)') || ch) this._emitChange(); }
  _armRk1Ttl() { clearTimeout(this._rk1Timer); this._rk1Timer = setTimeout(() => { this._rk1Timer = null; this._redactRk1('(redacted after 30s TTL)'); this._emitChange(); }, 30000); }
  async _store() {
    let opfs = null; try { if ((typeof window === 'undefined' || window.top === window.self) && typeof globalThis.navigator?.storage?.getDirectory === 'function') opfs = await globalThis.navigator.storage.getDirectory(); } catch (_) {}
    if (!opfs && this._pinnedBackend === 'OPFS') return { mode: 'PIN_ERR' }; const mode = opfs ? 'OPFS' : (globalThis.localStorage ? 'localStorage' : 'memory'); this.storageBackend = mode; if (mode !== 'memory') this._pinnedBackend = mode;
      return { mode, opfs };
  }
  async _loadVerifiedAB() {
    try {
      const st = await this._store(), ls = globalThis.localStorage, disk = st.mode === 'OPFS'; if (st.mode === 'PIN_ERR') return fail(`ERR_STATE: STORE-UNCERTAIN (OPFS unavailable after pin; ${SPLIT})`); if (st.mode === 'memory') return {
        ok: true, empty: true };
      let raw = ''; if (!disk) raw = ls.getItem(STORAGE_KEY_ANCHOR) || ''; else try { raw = await rOpfs(st.opfs, OPFS_ANCHOR); } catch (e) { if (e?.name !== 'NotFoundError') return fail(`ERR_IO: OPFS anchor read failed (${msgOf(e)})`); }
      const anc = ui('anchor', { raw: raw.slice(0, 4097), gen: this.vaultGen }); if (!anc.ok || anc.empty) return anc;
      const hex = disk ? await rOpfs(st.opfs, OPFS_SLOTS[anc.slot]) : (ls.getItem(LS_SLOTS[anc.slot]) || ''), bytes = hexToBytes(hex); if (!bytes) return fail('ERR_CORRUPT: missing active A/B slot bytes');
      if ((await sha256HexBrowser(bytes)) !== anc.anchorSha256) return fail('ERR_CORRUPT: active A/B slot SHA-256 mismatch against anchor');
      Object.assign(this, { activeSlot: anc.slot, vaultGen: anc.vaultGen, anchorSha256: anc.anchorSha256, vaultHex: hex, prodKdf: anc.prodKdf }); return { ok: true, empty: false };
    } catch (e) { return fail(`ERR_IO: A/B load failed (${msgOf(e)})`); }
  }
  async _writeSlot(slot, hex, anc) { const st = await this._store(); if (st.mode === 'PIN_ERR') throw new Error(`OPFS unavailable after pin (${SPLIT})`); if (st.mode === 'memory') return;
    const put = st.mode === 'OPFS' ? (k, f, v) => wOpfs(st.opfs, f, v) : (k, f, v) => globalThis.localStorage.setItem(k, v); await put(LS_SLOTS[slot], OPFS_SLOTS[slot], hex); if (anc !== null) await put(STORAGE_KEY_ANCHOR, OPFS_ANCHOR,
      anc); }
  // Commit a new vault image to the inactive slot; any failure marks the store uncertain and locks.
  async _persist(r) {
    const { vault_hex: hex, anchor_sha256: sha } = r, gen = Number(r.vault_gen), lock = async (e) => { this._log('DENIED', e); await this.onLockFence(); stop(fail(e)); };
      if (!Number.isSafeInteger(gen) || gen < 1) await lock('ERR_CORRUPT: invalid vault_gen from wasm');
    const err = await this._chain('_persistChain', async () => { const slot = 1 - (this.activeSlot & 1);
      try { await this._writeSlot(slot, hex, JSON.stringify({ slot, vaultGen: gen, anchorSha256: sha, prodKdf: this.prodKdf })); } catch (e) { this.storeUncertain = true;
        return `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${msgOf(e)})`; }
      this.activeSlot = slot; this.vaultGen = gen; if (!this.locked || this.storageBackend === 'memory') { this.vaultHex = hex; this.anchorSha256 = sha; } return ''; });
    if (err) await lock(err);
  }
  async _acquireOwnerWebLock() { if (this.ownerLockHeld) return true; const lk = globalThis.navigator?.locks; if (typeof lk?.request !== 'function') return (this.ownerLockHeld = typeof window === 'undefined' || this.testHarness);
    return new Promise((res) => { try { lk.request('alienkey-vault-owner', { ifAvailable: true }, (l) => { if (!l) return res(false); this.ownerLockHeld = true; res(true); return new Promise((rel) => { this.ownerLockRelease = rel; });
      }).catch(() => res(false)); } catch (_) { res(false); } }); }
  _releaseOwnerWebLock() { this.ownerLockHeld = false; const fn = this.ownerLockRelease; this.ownerLockRelease = null; fn?.(); }
  _manifestPin(k, f) { const s = this.manifest?.[k]; if (!s || s.file !== f || !HEX64_RE.test(s.cid || '')) throw new Error(`ERR_CORRUPT: desktop_manifest.json missing valid ${k} SHA-256 pin`); return s.cid; }
  _terminateWorkerNow() { const ab = this._spawnAbort; this._spawnAbort = null; ab?.(); for (const w of [this.worker, this.inProc]) try { w?.terminate(); } catch (_) {} this.worker = this.port = this.inProc = null; this.loaded = false; }
  async ensureLoaded(expLock = this.lockEpoch) {
    const live = (when = '') => { if (this.lockEpoch !== expLock) throw new Error(`ERR_REVOKED: lock fence fired${when}`); }, done = () => ({ ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen });
    await this._lockDrain; live(); if (this.loaded && (this.port || this.inProc)) return done(); if (this._loadingPromise) { await this._loadingPromise; live(' during load');
      if (!this.loaded) throw new Error('ERR_REVOKED: lock fence fired during load'); return done(); }
    this._loadingPromise = (async () => {
      const expectedCid = this._manifestPin('vaultd', 'vaultd.wasm'); if (!(await this._acquireOwnerWebLock())) throw new Error('ERR_BUSY: unable to acquire exclusive alienkey-vault-owner Web Lock');
      try {
        live(' before fetch'); if (!this.wasmBytes) { this.fetchCount++; const { bytes, cid, mod } = await fetchVerifiedWasm({ url: './vaultd.wasm', expectedCid, fetchFn: this.fetchFn, label: 'vaultd.wasm', requireZeroImports: true });
          Object.assign(this, { wasmBytes: bytes, wasmModule: mod, verifiedCid: cid, wasmBytesLen: bytes.byteLength }); } live(' during compile'); this.workerInc++;
        if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') await this._spawnWorker(expLock);
        else if (typeof window === 'undefined' || this.testHarness) this.inProc = createInProcVaultExec(this.wasmModule); else throw new Error('ERR_POLICY: isolated Web Worker unavailable in browser context'); live(' during worker init');
          this.loaded = true;
      } catch (e) { this._terminateWorkerNow(); this._releaseOwnerWebLock(); throw e; }
    })();
    try { await this._loadingPromise; return done(); } finally { this._loadingPromise = null; }
  }
  async _spawnWorker(expLock) {
    const ch = new MessageChannel(), w = new Worker('./desktop_vault_worker.mjs', { type: 'module', name: 'vault_broker' }), port = ch.port1; this.worker = w; this.port = port;
    try {
      await new Promise((res, rej) => {
        const fin = (fn, a) => { clearTimeout(tm); this._spawnAbort = null; fn(a); }, tm = setTimeout(() => fin(rej, new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        this._spawnAbort = () => fin(rej, new Error('ERR_REVOKED: worker init aborted by lock fence')); w.onerror = (ev) => fin(rej, new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`));
        port.onmessage = ({ data: d }) => { if (d?.type === 'INIT_ERR') fin(rej, new Error(d.error || 'ERR_STATE: vault_broker init failed')); if (d?.type !== 'INIT_OK') return;
          w.onerror = port.onmessageerror = () => { if (this.worker === w) this.onLockFence(); }; port.onmessage = ({ data }) => this._onReply(data); fin(res); };
        const copy = this.wasmBytes.slice(), cid = (k) => String(this.manifest?.[k]?.cid || '');
        w.postMessage({ type: 'INIT_VAULT_WORKER', port: ch.port2, wasmBytes: copy, bootId: this.bootId, workerInc: this.workerInc, authEpoch: this.authEpoch, lockEpoch: expLock, v2Cid: cid('vaultd_v2'), pqCid: cid('vaultd_pq') },
          [ch.port2, copy.buffer]);
      });
    } catch (e) { try { w.terminate(); } catch (_) {} if (this.worker === w) this.worker = this.port = null; throw e; }
  }
  _onReply(m) { const p = this.pending.get(m?.reqId); if (!p) return; this.pending.delete(m.reqId); if (m.op !== 'WIPE_AND_ACK' && typeof m.lockEpoch === 'number' &&
    m.lockEpoch !== this.lockEpoch) return p.resolve(fail('ERR_STALE: reply discarded after lock_epoch advance'));
    p.resolve(m); if (m.ok === false && /^ERR_(TRAP:|STATE: vaultd\.wasm not initialized)/.test(m.error)) this.onLockFence(); }
  _rpcPort(payload, ms, timeoutErr, mut = false, xfer = []) { return new Promise((res) => { const end = (r) => { clearTimeout(tm); this.pending.delete(payload.reqId); res(r); }, tm = setTimeout(() => { if (mut) this.storeUncertain = true;
    end(fail(timeoutErr)); this.onLockFence(); }, ms);
    this.pending.set(payload.reqId, { resolve: end }); try { this.port.postMessage(payload, xfer); } catch (e) { end(fail(`ERR_IO: ${msgOf(e)}`)); } }); }
  _envelope(op, ep, aep) { return { reqId: this.reqSeq++, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: aep, lockEpoch: ep }; }
  async _callWorker(op, fields = {}, capLock = this.lockEpoch, capAuth = this.authEpoch, mut = false) {
    let seedHex = ''; try { await this.ensureLoaded(capLock); if (this._epochBad(capLock, capAuth)) return fail('ERR_REVOKED: epoch changed before dispatch'); if (this.inProc && SEED_OPS.has(op)) seedHex = randomHex(32);
      } catch (e) { return fail(msgOf(e)); }
    const payload = { ...fields, ...this._envelope(op, capLock, capAuth), seedHex, prodKdf: typeof fields.prodKdf === 'boolean' ? fields.prodKdf : this.prodKdf }, slow = payload.prodKdf && (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' ||
      op === 'ROTATE_PASS');
    return this.inProc ? this.inProc.run(payload) : this._rpcPort(payload, slow ? 30000 : 15000, 'ERR_TIMEOUT: vault_broker timed out (executor terminated)', mut);
  }
  unlockVault(passphrase, opts = {}) {
    const ugen = ++this.unlockAttemptGen, c = this._ctx('unlock'), check = () => { if (this.unlockAttemptGen !== ugen) stop(fail('ERR_REVOKED: queued unlock cancelled by lock/auth fence')); this._alive(c); };
    return this._queued(c, async () => {
      check(); const pass = String(passphrase || ''); if (!pass) return fail('ERR_ARG: passphrase required'); if (this.storeUncertain) return fail('ERR_STATE: STORE-UNCERTAIN (reconciliation required)');
      try { await this.ensureLoaded(c.ep); } catch (e) { return this._deny(msgOf(e)); } const ab = await this._loadVerifiedAB(); if (!ab.ok && !opts.freshDemo) { this._deny(ab.error); await this.onLockFence(); return fail(ab.error);
        } check();
      const fresh = !this.vaultHex || Boolean(opts.freshDemo), prodKdf = fresh ? opts.prodKdf !== false : this.prodKdf; if (opts.freshDemo) this.vaultGen = 0; if (fresh) this.prodKdf = prodKdf;
      const res = await (fresh ? this._callWorker('INIT_DEMO', { pass, prodKdf }, c.ep, c.aep, true) : this._callWorker('UNLOCK_LIST', { vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf }, c.ep, c.aep));
      const late = () => { if (!this._epochBad(c.ep, c.aep) && this.unlockAttemptGen === ugen) return; this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence'); this._emitChange();
        stop(fail('ERR_REVOKED: late unlock rejected after lock fence')); };
      late(); if (!res.ok) return this._deny(res.error, `Unlock failed: ${res.error}`); if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf; if (fresh) { await this._persist({ ...res, vault_gen: res.vault_gen || 1 }); late();
        }
      this.locked = false; this.wipeAcked = true; if (Number.isSafeInteger(res.vault_gen) && res.vault_gen >= 1) this.vaultGen = res.vault_gen; this._setAuditHead(res.audit_head);
        this.entries = Array.isArray(res.entries) ? res.entries : [];
      this.selectedId = this.entries[0]?.id || 0; this.clearReveals(); this.leases = []; this.healthReport = null; const { entries, vaultGen, auditHead, anchorSha256, storageBackend } = this;
      this._log('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'demo KDF'}; store=${storageBackend})`, `Unlocked (gen=${vaultGen}, ${entries.length} entries, ${storageBackend})`);
      return { ok: true, entries, vaultGen, prodKdf: this.prodKdf, auditHead, anchorSha256, storageBackend };
    });
  }
  // Persist a mutated vault, then publish its entry list and revoke UI state tied to entry invId.
  async _commit(c, r, invId = 0) { await this._persist(r); if (this.locked) stop(fail(`ERR_REVOKED: locked during ${c.what} persist`)); this._alive(c); this._setAuditHead(r.audit_head);
    if (Array.isArray(r.entries)) this.entries = r.entries; this.healthReport = null; if (!invId) return;
    this._dropReveal(invId); for (const l of this.leases) if (l.entryId === invId) l.active = false; if (this.consentModal?.entry?.id === invId) this.consentModal = null; }
  _mutateEntry(op, fields, what, onOk) { return this._op(what, async (c) => { const id = fields.entryId || 0, r = this._alive(c, await this._call(c, op, fields, true));
    if (!r.ok) return this._deny(r.error, `${what[0].toUpperCase()}${what.slice(1)}${id ? ` #${id}` : ''} failed: ${r.error}`);
    await this._commit(c, r, id); const [tag, audit, status, out] = onOk(r, `(persisted gen=${this.vaultGen} -> ${this.storageBackend})`); this._log(tag, audit, status); return { ok: true, ...out, vaultGen: this.vaultGen,
      auditHead: this.auditHead, entries: this.entries }; }); }
  addEntry({ catId = 3, label = '', username = '', url = '', secret = '' } = {}) { return this._mutateEntry('ADD_ENTRY', { catId, label, username, url, secret }, 'add',
    (r, at) => ['CREATED', `Entry #${r.entry_id} persisted (gen=${this.vaultGen}, ${this.storageBackend})`, `Added entry #${r.entry_id} ${at}`, { entryId: r.entry_id }]); }
  editEntry(entryId, { label = '', username = '', url = '', secret = '' } = {}) { return this._mutateEntry('EDIT_ENTRY', { entryId, label, username, url, secret }, 'edit',
    (_, at) => ['UPDATED', `Entry #${entryId} edited & leases revoked (gen=${this.vaultGen})`, `Updated entry #${entryId} ${at}`, { entryId }]); }
  deleteEntry(entryId) { return this._mutateEntry('DELETE_ENTRY', { entryId }, 'delete', (_, at) => ['DELETED', `Entry #${entryId} deleted (gen=${this.vaultGen})`, `Deleted entry #${entryId} ${at}`, { deletedId: entryId }]); }
  generatePassword(length = 24) { return this._op('password generation', async (c) => this._alive(c, await this._call(c, 'GEN_PASSWORD', { length }))); }
  runHealthAudit() { return this._op('health audit', async (c) => { const r = this._alive(c, await this._call(c, 'HEALTH_AUDIT')); if (!r.ok) return r; const { total, weak, reused, summary } = r;
    this.healthReport = { total, weak, reused, legacyTotp: r.legacy_totp, summary }; this._log('HEALTH', `Health audit: ${total} entries, ${weak} weak, ${reused} reused`); return r; }); }
  rotatePassphrase(oldPass, newPass, opts = {}) {
    return this._op('rotation', async (c) => {
      const r = this._alive(c, await this._call(c, 'ROTATE_PASS', { oldPass, newPass, prodKdf: opts.prodKdf !== false }, true));
      if (!r.ok) { const em = String(r.error || ''); this.lastStatus = em; this._pushAudit('DENIED', `Passphrase rotation failed: ${em}`); if (/^ERR_(AUTH|ARG|POLICY):/.test(em)) this._emitChange(); else await this.onLockFence(); return r;
        }
      if (typeof r.prod_kdf === 'boolean') this.prodKdf = r.prod_kdf; await this._persist(r); const scrub = await this._chain('_persistChain', () => this._writeSlot(1 - (this.activeSlot & 1), r.vault_hex, null).then(() => '',
        (e) => `ERR_IO: stale slot scrub failed (${msgOf(e)})`));
      if (scrub) { this.storeUncertain = true; const e = `Rotation committed (gen=${this.vaultGen}) but stale-slot scrub failed: ${scrub}`; this._log('ALERT', e); return { ...fail(e), vaultGen: this.vaultGen }; }
      if (this.locked) return fail('ERR_REVOKED: locked during rotate persist'); this._alive(c); this._setAuditHead(r.audit_head); for (const l of this.leases) l.active = false; this.consentModal = null; this.clearReveals();
      this._log('ROTATED', `Master VMK rotated, stale slot scrubbed & capabilities revoked (gen=${this.vaultGen})`, `Master passphrase rotated (prod Argon2id, stale slot scrubbed, gen=${this.vaultGen})`);
      return { ok: true, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead };
    });
  }
  revealOrTotp(entryId, callerDom = 19, opts = {}) {
    return this._op('reveal', async (c) => {
      let receiptId = Number.isInteger(opts.receiptId) ? opts.receiptId : 0; const tcb = callerDom === 19, deny = (r, a) => { this._pushAudit('DENIED', a); this._emitChange(); return r; };
      if (receiptId === 0 && !opts.skipReceipt && tcb) { const beg = this._alive(c, await this._call(c, 'BEGIN_CONSENT', { entryId, actMask: 16 })); if (!beg.ok) return deny(beg, `Reveal consent blocked (entry #${entryId}): ${beg.error}`);
        const rc = this._alive(c, await this._call(c, 'ISSUE_REVEAL_RECEIPT', { entryId, consentId: beg.consent_id, consentToken: beg.consent_token })); if (!rc.ok) return rc; receiptId = rc.receipt_id; }
      const r = this._alive(c, await this._call(c, 'REVEAL_OR_TOTP', { callerDom, entryId, receiptId })); if (!r.ok) return deny(r, `Reveal blocked (dom=${callerDom}, entry #${entryId}): ${r.error}`);
      if (!tcb) { this._pushAudit('ALERT', `Unexpected reveal for non-UI caller dom=${callerDom}`); this._emitChange(); return fail('ERR_PERM: non-UI reveal blocked by bridge'); }
      this._dropReveal(entryId); this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
      this._revealTimers.set(entryId, setTimeout(() => { this._dropReveal(entryId); this._emitChange(); }, Math.max(1, Math.min(30, Number(r.totp_rem_sec || 30))) * 1000));
      this._pushAudit('REVEALED', `Single-use receipt #${receiptId} burned -> entry #${entryId} (auto-clears <= 30s)`); this._emitChange(); return r;
    });
  }
  openBlindConsent(entryId) {
    if (this.locked || this.storeUncertain) return fail('ERR_STATE: vault locked or uncertain'); const e = this.entries.find((x) => x.id === entryId), left = this.testHarness ? 0 : Math.max(0, Math.ceil((this.agentCooldownUntil.get(13) ||
      0) - monoNowMs()));
    const q = ui('consent_open', { e: e && { id: e.id, cat: e.cat, kind: e.kind, delegable: Boolean(e.delegable) }, cool: left }); if (!q.ok) return q.audit ? this._deny(q.error, q.audit) : (left ? this._say(q.error) : fail(q.error));
    const c = this._ctx('consent'); this.consentModal = { entry: e, agentDom: 13, agentName: 'alien-ai (dom=13)', mode: q.mode, passkeyOnlyOnce: q.onlyOnce, openedMonoMs: monoNowMs(), armed: false,
      _consentPromise: this._queued(c, () => this._callWorker('BEGIN_CONSENT', { entryId: e.id, actMask: 1, agentDom: 13, authMode: q.mode, maxTier: q.maxTier }, c.ep, c.aep)) }; this._emitChange();
        return { ok: true, modal: this.consentModal };
  }
  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    if (this.locked || this.storeUncertain) { this.consentModal = null; return fail('ERR_STATE: vault locked or uncertain'); } const m = this.consentModal; if (!m) return fail('ERR_STATE: no pending consent modal');
    const forced = this.testHarness && opts.forceElapsedMs !== undefined, target = m.entry.target + (m.entry.path || ''), elapsed = Math.floor(forced ? Number(opts.forceElapsedMs) : monoNowMs() - m.openedMonoMs);
    const q = ui('consent_decide', { decision, tier: scopeTier, onlyOnce: m.passkeyOnlyOnce, elapsed, agentName: m.agentName, target: m.entry.target }); if (q.deny) this.agentCooldownUntil.set(m.agentDom, monoNowMs() + 10000);
      if (q.ok || q.deny) this.consentModal = null;
    if (!q.ok) return q.audit ? this._deny(q.error, q.audit, q.status) : fail(q.error); const c = this._ctx('mint'), beg = await m._consentPromise; if (!beg?.ok || this._epochBad(c.ep, c.aep)) return this._deny(beg?.error ||
      'ERR_REVOKED: Wasm consent challenge unavailable');
    const mint = await this._queued(c, () => this._callWorker('MINT_LEASE', { agentDom: m.agentDom, entryId: m.entry.id, authMode: m.mode, scopeTier, consentId: beg.consent_id, consentToken: beg.consent_token, ...(forced ? {
      _testAdvanceMs: Number(opts.forceElapsedMs) } : {}) }, c.ep, c.aep));
    if (!mint.ok || this._epochBad(c.ep, c.aep)) return this._deny(mint.error || 'ERR_REVOKED: mint cancelled');
    const lease = { id: Number(mint.lease_id), agentDom: m.agentDom, agentName: m.agentName, entryId: m.entry.id, label: m.entry.label, target, mode: m.mode, used: 0, maxUses: Number(mint.max_uses), expiresAt: Number(mint.exp_ms),
      active: true };
    this.leases.unshift(lease); this._pushAudit('MINTED', `Wasm Lease #${lease.id}: ${lease.agentName} -> ${target} (${lease.maxUses}x, BLIND ONLY)`); const exec = await this.executeBlindLease(lease.id); this._emitChange();
      return { ok: exec.ok, lease, exec };
  }
  executeBlindLease(leaseId, opts = {}) {
    const rgen = this.revokeGen, embedded = typeof window !== 'undefined' && window.top !== window.self;
    return this._queued(this._ctx('blind'), async (c) => {
      const l = this.leases.find((x) => x.id === leaseId), dead = () => this.revokeGen !== rgen || this._epochBad(c.ep, c.aep) || !l?.active; if (this.locked || this.storeUncertain || dead() || !ui('lease_ok', l)) {
        this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or exhausted`); this._emitChange(); return fail('ERR_REVOKED: lease inactive or expired'); }
      const passkey = l.mode === 2, topFrame = this.testHarness && opts.topFrame !== undefined ? opts.topFrame : (embedded ? 0 : 1); let chalHex = ''; if (passkey) try { chalHex = opts.chalHex?.length >= 32 ? opts.chalHex : randomHex(32);
        } catch (e) { return fail(msgOf(e)); }
      const r = await this._callWorker('BLIND_EXEC', { leaseId: l.id, agentDom: l.agentDom, entryId: l.entryId, authMode: l.mode, topFrame, chalHex }, c.ep, c.aep, passkey);
        if (dead()) return fail('ERR_REVOKED: blind exec cancelled by lock/revoke fence');
      if (!r.ok) { this._log('DENIED', `Lease #${l.id} blocked: ${r.error}`, r.error); return r; } if (++l.used >= l.maxUses) l.active = false;
      if (r.vault_hex && r.anchor_sha256) { if (!Number.isSafeInteger(r.vault_gen) || r.vault_gen <= this.vaultGen) { const e = (this.lastStatus = 'ERR_ROLLBACK: Wasm blind exec returned non-advancing vault_gen'); await this.onLockFence();
        return fail(e); } await this._commit(c, r); }
      this._log('PUBLISHED BLIND', `Lease #${l.id} ${r.mode} -> ${l.target} (0 secrets leaked)`, `INJECTED_BLIND (${r.mode}) rcpt=${String(r.receipt_hmac || '').slice(0, 12)}.. (0 secret bytes to agent)`); return r;
    });
  }
  async revokeLease(leaseId) {
    const c = this._ctx('revoke'), all = leaseId === 0, gone = () => this.locked || this._epochBad(c.ep, c.aep); this.revokeGen++; for (const l of this.leases) if (all || l.id === leaseId) l.active = false;
    if (!this.locked && this.loaded) { const r = await this._enqueue(() => (gone() ? null : this._callWorker('REVOKE_LEASE', { leaseId }, c.ep, c.aep))); if (!r || gone()) return { ok: true, fenced: true };
      if (!r.ok) { this.storeUncertain = true; this._log('REVOKE-FAILED', `Lease #${leaseId} Wasm revoke failed; marked uncertain`, 'ERR_STATE: lease revoke failed (vault marked uncertain)'); return { ok: false }; } }
    this._log('REVOKED', all ? 'KILL ALL LEASES executed inside vaultd.wasm' : `Lease #${leaseId} revoked inside vaultd.wasm`, all ? 'All active leases revoked' : `Lease #${leaseId} revoked`); return { ok: true };
  }
  async _ensureLabWasm(p, mk, file) {
    const want = this._manifestPin(mk, file), [bK, mK, cK, pK] = [`${p}WasmBytes`, `${p}WasmModule`, `${p}VerifiedCid`, `_${p}LoadingPromise`], ready = () => Boolean(this[bK] && this[mK] && this[cK] === want), pinned = () => {
      if (this.manifest?.[mk]?.cid !== want) throw new Error(`ERR_REVOKED: ${mk} manifest changed during load`); };
    if (!ready()) { this[pK] ||= (async () => { this[`${p}FetchCount`]++; const { bytes, cid, mod } = await fetchVerifiedWasm({ url: `./${file}`, expectedCid: want, fetchFn: this.fetchFn, label: file, requireZeroImports: true }); pinned();
      this[bK] = bytes; this[mK] = mod; this[cK] = cid; })()
      .finally(() => { this[pK] = null; }); await this[pK]; pinned(); if (!ready()) throw new Error(`ERR_REVOKED: ${mk} invalidated after load`); }
    return { ok: true, cid: this[cK], bytes: this[bK].byteLength, wasmBytes: this[bK], wasmModule: this[mK] };
  }
  ensureV2Loaded() { return this._ensureLabWasm('v2', 'vaultd_v2', 'vaultd_v2.wasm'); } ensurePqLoaded() { return this._ensureLabWasm('pq', 'vaultd_pq', 'vaultd_pq.wasm'); }
  // Run a lab module op in the vault worker (Wasm bytes travel with the request) or in process under tests.
  async _lab(c, isPq, op, fields, inProcFn) {
    let mod; try { mod = isPq ? await this.ensurePqLoaded() : await this.ensureV2Loaded(); } catch (e) { this._alive(c); return this._say(msgOf(e)); } this._alive(c);
      if (this.locked || this.storeUncertain) return fail(`ERR_REVOKED: ${c.what} cancelled by lock fence`); let r;
    if (this.port) { const copy = mod.wasmBytes.slice(); r = await this._rpcPort({ ...this._envelope(op, c.ep, c.aep), ...fields, [isPq ? 'pqWasmBytes' : 'v2WasmBytes']: copy }, 20000, `ERR_TIMEOUT: ${op} timed out`, false, [copy.buffer]);
      }
    else try { r = this.inProc ? inProcFn(mod.wasmModule) : fail('ERR_REVOKED: vault_broker worker unavailable'); } catch (e) { r = fail(msgOf(e)); } if (this.locked) return fail(`ERR_REVOKED: ${c.what} cancelled by lock fence`);
      return this._alive(c, r);
  }
  runV2Lab(demoKind, extra = {}) {
    return this._op('lab', async (c) => {
      if (!isValidLabKind(demoKind, false)) return this._say(`ERR_NOSYS: unknown v2 demo ${String(demoKind)}`); const isPq = demoKind === 'pq_hybrid', { importFormat = '', importText = '', backupPass = '', sealMode = 'passphrase' } = extra;
      const r = this._alive(c, await this._lab(c, isPq, isPq ? 'RUN_PQ_LAB' : 'RUN_V2_LAB', { demoKind, importFormat, importText, backupPass, sealMode }, (m) => runInProcV2Lab(m, demoKind, randomHex(32), extra, false)));
        if (!r?.ok) { this._say(String(r?.error || 'ERR_STATE: lab failed')); return r; }
      this.v2Results[demoKind] = r; if (demoKind === 'rk1' || (demoKind === 'backup_export' && r.rk1_kit)) this._armRk1Ttl(); this._log(isPq ? 'PQ-LAB' : 'V2-LAB', `${demoKind} PASS (0-import vaultd_${isPq ? 'pq' : 'v2'}.wasm)`,
        `AlienKey ${isPq ? 'v2.1 PQ' : 'v2'} Lab (${demoKind}): PASS`); return r;
    }, UNLOCK_FIRST);
  }
  importIntoLiveVault(format, textOrHex, backupKey = '') {
    if (!IMP_FMTS.has(format)) return Promise.resolve(fail(`ERR_ARG: unknown import format ${String(format)}`)); const bk = format === 'aosvltbk1';
    return this._op('import', async (c) => {
      const r = this._alive(c, await this._lab(c, false, 'IMPORT_INTO_LIVE_VAULT', { importFormat: format, importText: bk ? '' : textOrHex, backupHex: bk ? textOrHex : '', backupKey }, (m) => runInProcLiveImport(this.inProc, m, format, textOrHex,
        backupKey)));
      if (!r?.ok) { this._say(String(r?.error || 'ERR_FORMAT: import failed')); return r; } await this._commit(c, r); const { importedCount, totalParsed } = r, { vaultGen, auditHead, entries, storageBackend } = this;
      this._log('IMPORTED', `${importedCount} entries from ${format} persisted atomically to ${storageBackend}`, `Imported ${importedCount}/${totalParsed} entries (delegable=0) into ${storageBackend} vault (gen=${vaultGen})`);
        return { ok: true, importedCount, totalParsed, vaultGen, auditHead, entries };
    }, UNLOCK_FIRST);
  }
  exportLiveBackup({ sealMode = 'passphrase', backupPass = '' } = {}) { return this._op('export', async (c) => { const r = this._alive(c, await this._lab(c, false, 'EXPORT_LIVE_BACKUP', { sealMode, backupPass }, (m) => runInProcLiveExport(this.inProc, m,
    sealMode, backupPass)));
    if (!r?.ok) { this._say(String(r?.error || 'ERR_STATE: live backup export failed')); return r; } this.v2Results.backup_export = r; if (r.rk1_kit) this._armRk1Ttl();
    this._log('EXPORTED', `Live vault sealed as ${r.seal_mode} (${r.exported_count} entries, ${r.backup_bytes} B)`, `Exported ${r.exported_count} live entries (${r.kdf}, ${r.backup_bytes} B)`); return r; }, UNLOCK_FIRST); }
  async probeBrowserWebAuthn() { try { const p = globalThis.PublicKeyCredential, uv = typeof p?.isUserVerifyingPlatformAuthenticatorAvailable === 'function' ? await p.isUserVerifyingPlatformAuthenticatorAvailable() : null;
    this.webAuthnStatus = !p ? 'PublicKeyCredential unavailable' : (uv === null ? 'WebAuthn API present' : uv ? 'Platform Authenticator READY (Touch ID / Face ID)' : 'WebAuthn API available (no platform UV)');
      } catch (_) { this.webAuthnStatus = 'WebAuthn API restricted'; } this._emitChange(); return this.webAuthnStatus; }
  async runVaultProbe(probeId) {
    const bad = (error) => ({ ok: false, blocked: false, error }), q = ui('probe', String(probeId)), c = this._ctx('probe'); if (this.locked) return bad('Unlock AlienKey first'); if (!q) return bad('Unknown probe');
    const r = await (q[0] === 'reveal' ? this.revealOrTotp(q[1], q[2]) : q[0] === 'delegate' ? this.openBlindConsent(q[1]) : this._enqueue(() => this._callWorker(q[1], q[2], c.ep, c.aep)));
      if (this.locked || this._epochBad(c.ep, c.aep)) return bad('ERR_REVOKED: lock fence');
    const blocked = r?.ok === false, error = r?.error || ''; this._log(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${error || 'unexpected allow'}`, `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${error}`);
      return { ok: true, blocked, error };
  }
  onLockFence() {
    this.lockEpoch++; this.unlockAttemptGen++; this.revokeGen++; this._clearRevealTimers(); this.revealedMap.clear(); Object.assign(this, { locked: true, wipeAcked: false, entries: [], healthReport: null, auditHead: '', consentModal: null,
      v2Results: EMPTY_V2() });
    if (this.storageBackend !== 'memory') this.vaultHex = this.anchorSha256 = ''; for (const l of this.leases) l.active = false; for (const p of [...this.pending.values()]) p.resolve(fail('ERR_REVOKED: lock fence')); this.pending.clear();
    const ab = this._spawnAbort, { worker, port, inProc } = this, wipe = this._envelope('WIPE_AND_ACK', this.lockEpoch); this._spawnAbort = this.worker = this.port = this.inProc = null; ab?.(); this.loaded = false;
      this._say('Locking vault - wiping SecretSlots...');
    return this._chain('_lockDrain', async () => {
      let acked = true; if (inProc) { acked = Boolean(inProc.run(wipe)?.acked); try { inProc.terminate(); } catch (_) {} }
      else if (worker && port) acked = await new Promise((res) => { const set = (ok) => { clearTimeout(tm); try { worker.terminate(); } catch (_) {} res(ok); }, tm = setTimeout(() => set(false), 50); port.onmessage = ({ data }) => {
        if (data?.op === 'WIPE_AND_ACK') set(Boolean(data.acked)); };
        try { port.postMessage(wipe); } catch (_) { set(false); } });
      await this._persistChain; this._releaseOwnerWebLock(); this.wipeAcked = acked; this._log('LOCKED', acked ? 'Vault locked - SecretSlots wiped' : 'Vault locked (forced stop)');
        return { ok: true, wipeAcked: acked, lockEpoch: this.lockEpoch };
    });
  }
}

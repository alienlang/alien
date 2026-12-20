// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded Stateful AlienKey Vault Bridge
// (`dom = 18 vaultd` Worker + `dom = 19 alien-key` UI + lazy `vaultd_v2.wasm` + lazy `vaultd_pq.wasm`).

import { sha256HexBrowser } from './desktop_media_bridge.mjs';
import {
  ARM_DELAY_MS, HEX64_RE, STORAGE_KEY_ANCHOR, STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1,
  createInProcVaultExec, hexToBytes, monoNowMs, randomHex, runInProcLiveExport, runInProcLiveImport, runInProcV2Lab,
} from './desktop_vault_runtime.mjs';

export { mountAlienKeyPanel } from './desktop_vault_ui.mjs';

const EMPTY_V2_RESULTS = () => ({
  rk1: null, hw_uv1: null, sync_relay: null, webauthn_ssh: null, pq_hybrid: null, import_user: null, backup_export: null,
});
const SEED_OPS = new Set([
  'INIT_DEMO', 'UNLOCK_LIST', 'BLIND_EXEC', 'ADD_ENTRY', 'EDIT_ENTRY', 'IMPORT_ENTRY',
  'DELETE_ENTRY', 'GEN_PASSWORD', 'ROTATE_PASS',
]);
const VALID_V2_KINDS = new Set(['rk1', 'hw_uv1', 'sync_relay', 'webauthn_ssh', 'pq_hybrid', 'import_user', 'backup_export']);
const VALID_IMPORT_FMTS = new Set(['csv', 'bitwarden', '1pux', 'keepass', 'otpauth', 'aosvltbk1']);

async function writeOpfsText(opfs, fileName, text) {
  const fh = await opfs.getFileHandle(fileName, { create: true });
  const w = await fh.createWritable();
  try { await w.write(text); await w.close(); }
  catch (err) { try { await w.abort(); } catch (_) {} throw err; }
}

export class AlienVaultBridge {
  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u));
    const _th = typeof window === 'undefined' && Boolean(opts.testHarness);
    Object.defineProperty(this, 'testHarness', { get: () => _th, configurable: false });
    this.bootId = Number(opts.bootId || 1);
    this.workerInc = 0;
    this.authEpoch = 1;
    this.lockEpoch = 1;
    this.unlockAttemptGen = 0;
    this.revokeGen = 0;
    this.reqSeq = 1;
    this.fetchCount = 0;
    this.loaded = false;
    this._loadingPromise = null;
    this._spawnAbort = null;
    this._opQueue = Promise.resolve();
    this._persistChain = Promise.resolve();
    this._lockDrain = Promise.resolve();
    this.verifiedCid = '';
    this.wasmBytesLen = 0;
    this.wasmBytes = null;
    this.wasmModule = null;
    this.v2WasmBytes = null;
    this.v2WasmModule = null;
    this.v2VerifiedCid = '';
    this.v2FetchCount = 0;
    this._v2LoadingPromise = null;
    this.pqWasmBytes = null;
    this.pqWasmModule = null;
    this.pqVerifiedCid = '';
    this.pqFetchCount = 0;
    this._pqLoadingPromise = null;
    this.v2Results = EMPTY_V2_RESULTS();
    this._rk1Timer = null;
    this.storageBackend = 'memory';
    this._pinnedBackend = '';
    this.webAuthnStatus = 'unprobed';
    this.healthReport = null;
    this.auditHead = '';
    this.worker = null;
    this.port = null;
    this.inProc = null;
    this.pending = new Map();
    this.ownerLockRelease = null;
    this.ownerLockHeld = false;
    this.agentCooldownUntil = new Map();
    this.locked = true;
    this.wipeAcked = true;
    this.activeTab = 'ALL';
    this.prodKdf = false;
    this.vaultHex = '';
    this.anchorSha256 = '';
    this.vaultGen = 0;
    this.activeSlot = 0;
    this.storeUncertain = false;
    this.entries = [];
    this.selectedId = 0;
    this.revealedMap = new Map();
    this._revealTimers = new Map();
    this.leases = [];
    this.audit = [];
    this.consentModal = null;
    this.lastStatus = 'Vault sealed - SecretSlots wiped';
    this.onChange = null;
  }

  setManifest(m) {
    if (!m || typeof m !== 'object') return;
    if (this.verifiedCid && m.vaultd?.cid && m.vaultd.cid !== this.verifiedCid) {
      this.wasmBytes = null; this.wasmModule = null; this.verifiedCid = ''; this.wasmBytesLen = 0;
    }
    if (this.v2VerifiedCid && m.vaultd_v2?.cid && m.vaultd_v2.cid !== this.v2VerifiedCid) {
      this.v2WasmBytes = null; this.v2WasmModule = null; this.v2VerifiedCid = '';
    }
    if (this.pqVerifiedCid && m.vaultd_pq?.cid && m.vaultd_pq.cid !== this.pqVerifiedCid) {
      this.pqWasmBytes = null; this.pqWasmModule = null; this.pqVerifiedCid = '';
    }
    this.manifest = m;
  }

  setAuthEpoch(ep) {
    const n = Number(ep);
    if (!Number.isSafeInteger(n) || n <= this.authEpoch) return;
    this.authEpoch = n;
    if (!this.locked || this.loaded || this._loadingPromise || this.worker || this.inProc) this.onLockFence();
  }

  getRedactedSnapshot() {
    return Object.freeze({
      locked: this.locked, wipeAcked: this.wipeAcked, loaded: this.loaded,
      fetchCount: this.fetchCount, v2FetchCount: this.v2FetchCount, pqFetchCount: this.pqFetchCount,
      verifiedCid: this.verifiedCid, v2VerifiedCid: this.v2VerifiedCid, pqVerifiedCid: this.pqVerifiedCid,
      storageBackend: this.storageBackend, vaultGen: this.vaultGen, auditHead: this.auditHead,
      entryCount: this.entries.length, activeLeases: this.leases.filter((l) => l.active).length, lastStatus: this.lastStatus,
    });
  }

  _setAuditHead(ah) { if (typeof ah === 'string' && HEX64_RE.test(ah)) this.auditHead = ah; }
  _emitChange() { if (typeof this.onChange === 'function') this.onChange(); }

  _pushAudit(tag, detail) {
    this.audit.unshift({ ts: new Date().toISOString().slice(11, 19), tag, detail });
    if (this.audit.length > 32) this.audit.length = 32;
  }

  _clearRevealTimers() {
    for (const [, t] of this._revealTimers) clearTimeout(t);
    this._revealTimers.clear();
    if (this._rk1Timer) { clearTimeout(this._rk1Timer); this._rk1Timer = null; }
  }

  clearReveals() {
    this._clearRevealTimers();
    let changed = false;
    if (this.revealedMap.size > 0) { this.revealedMap.clear(); changed = true; }
    if (this.v2Results.rk1?.rk1_kit) { this.v2Results.rk1 = { ...this.v2Results.rk1, rk1_kit: '(redacted)' }; changed = true; }
    if (this.v2Results.backup_export?.rk1_kit) {
      this.v2Results.backup_export = { ...this.v2Results.backup_export, rk1_kit: '(redacted)', backup_hex: '' };
      changed = true;
    }
    if (changed) this._emitChange();
  }

  _armRk1Ttl() {
    if (this._rk1Timer) clearTimeout(this._rk1Timer);
    this._rk1Timer = setTimeout(() => {
      this._rk1Timer = null;
      if (this.v2Results.rk1?.rk1_kit) this.v2Results.rk1 = { ...this.v2Results.rk1, rk1_kit: '(redacted after 30s TTL)' };
      if (this.v2Results.backup_export?.rk1_kit) {
        this.v2Results.backup_export = { ...this.v2Results.backup_export, rk1_kit: '(redacted after 30s TTL)', backup_hex: '' };
      }
      this._emitChange();
    }, 30000);
  }

  async _getOpfsRoot() {
    try {
      if (typeof window !== 'undefined' && window.top !== window.self) return null;
      if (globalThis.navigator?.storage && typeof globalThis.navigator.storage.getDirectory === 'function') {
        return await globalThis.navigator.storage.getDirectory();
      }
    } catch (_) {}
    return null;
  }

  async _loadVerifiedAB() {
    try {
      const opfs = await this._getOpfsRoot();
      let rawAnc = '';
      let getSlot = null;
      if (opfs) {
        this.storageBackend = 'OPFS'; this._pinnedBackend = 'OPFS';
        getSlot = async (s) => (await (await opfs.getFileHandle(s === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex')).getFile()).text();
        try { rawAnc = await (await (await opfs.getFileHandle('alienkey_anchor_v2.json')).getFile()).text(); }
        catch (err) {
          if (err && err.name === 'NotFoundError') rawAnc = '';
          else return { ok: false, error: `ERR_IO: OPFS anchor read failed (${String(err?.message || err)})` };
        }
      } else if (this._pinnedBackend === 'OPFS') {
        return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (OPFS unavailable after pin; refusing localStorage split-brain)' };
      } else if (globalThis.localStorage) {
        this.storageBackend = 'localStorage'; this._pinnedBackend = 'localStorage';
        rawAnc = globalThis.localStorage.getItem(STORAGE_KEY_ANCHOR) || '';
        getSlot = async (s) => globalThis.localStorage.getItem(s === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1) || '';
      } else {
        this.storageBackend = 'memory';
        return { ok: true, empty: true };
      }
      if (!rawAnc) {
        return this.vaultGen > 0
          ? { ok: false, error: 'ERR_ROLLBACK: persisted A/B anchor missing after prior unlock' }
          : { ok: true, empty: true };
      }
      if (rawAnc.length > 4096) return { ok: false, error: 'ERR_CORRUPT: persisted A/B anchor exceeds 4 KiB cap' };
      const anc = JSON.parse(rawAnc);
      if (!anc || !HEX64_RE.test(anc.anchorSha256 || '') || !(anc.slot === 0 || anc.slot === 1) ||
          !Number.isSafeInteger(anc.vaultGen) || anc.vaultGen < 1) {
        return { ok: false, error: 'ERR_CORRUPT: malformed persisted A/B anchor' };
      }
      const hex = await getSlot(anc.slot);
      const bytes = hexToBytes(hex);
      if (!bytes) return { ok: false, error: 'ERR_CORRUPT: missing active A/B slot bytes' };
      if ((await sha256HexBrowser(bytes)) !== anc.anchorSha256) {
        return { ok: false, error: 'ERR_CORRUPT: active A/B slot SHA-256 mismatch against anchor' };
      }
      if (anc.vaultGen < this.vaultGen) return { ok: false, error: 'ERR_ROLLBACK: persisted vault_gen regressed' };
      this.activeSlot = anc.slot; this.vaultGen = anc.vaultGen; this.anchorSha256 = anc.anchorSha256;
      this.vaultHex = hex; this.prodKdf = Boolean(anc.prodKdf);
      return { ok: true, empty: false };
    } catch (err) {
      return { ok: false, error: `ERR_IO: A/B load failed (${String(err?.message || err)})` };
    }
  }

  _chainPersist(fn) {
    const p = this._persistChain.then(fn, fn);
    this._persistChain = p.catch(() => {});
    return p;
  }

  async _persistAB(newHex, newAnchorSha, newGen) {
    if (!Number.isSafeInteger(newGen) || newGen < 1) return { ok: false, error: 'ERR_CORRUPT: invalid vault_gen from wasm' };
    return this._chainPersist(async () => {
      const nextSlot = 1 - (this.activeSlot & 1);
      const ancJson = JSON.stringify({ slot: nextSlot, vaultGen: newGen, anchorSha256: newAnchorSha, prodKdf: this.prodKdf });
      try {
        const opfs = await this._getOpfsRoot();
        if (opfs) {
          await writeOpfsText(opfs, nextSlot === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex', newHex);
          await writeOpfsText(opfs, 'alienkey_anchor_v2.json', ancJson);
          this.storageBackend = 'OPFS'; this._pinnedBackend = 'OPFS';
        } else if (this._pinnedBackend === 'OPFS') {
          throw new Error('OPFS unavailable after pin (refusing localStorage split-brain)');
        } else if (globalThis.localStorage) {
          globalThis.localStorage.setItem(nextSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1, newHex);
          globalThis.localStorage.setItem(STORAGE_KEY_ANCHOR, ancJson);
          this.storageBackend = 'localStorage'; this._pinnedBackend = 'localStorage';
        } else {
          this.storageBackend = 'memory';
        }
        this.activeSlot = nextSlot; this.vaultGen = newGen;
        if (!this.locked || this.storageBackend === 'memory') { this.vaultHex = newHex; this.anchorSha256 = newAnchorSha; }
        return { ok: true };
      } catch (err) {
        this.storeUncertain = true;
        return { ok: false, error: `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${String(err?.message || err)})` };
      }
    });
  }

  _scrubInactiveSlot(newHex) {
    return this._chainPersist(async () => {
      const staleSlot = 1 - (this.activeSlot & 1);
      try {
        const opfs = await this._getOpfsRoot();
        if (opfs) await writeOpfsText(opfs, staleSlot === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex', newHex);
        else if (this._pinnedBackend === 'OPFS') return { ok: false, error: 'ERR_IO: OPFS unavailable during stale slot scrub' };
        else if (globalThis.localStorage) globalThis.localStorage.setItem(staleSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1, newHex);
        return { ok: true };
      } catch (err) {
        return { ok: false, error: `ERR_IO: stale slot scrub failed (${String(err?.message || err)})` };
      }
    });
  }

  async _acquireOwnerWebLock() {
    if (this.ownerLockHeld) return true;
    const hasLocks = Boolean(globalThis.navigator?.locks && typeof globalThis.navigator.locks.request === 'function');
    if (!hasLocks) {
      if (typeof window === 'undefined' || this.testHarness) { this.ownerLockHeld = true; return true; }
      return false;
    }
    return new Promise((resolve) => {
      try {
        globalThis.navigator.locks.request('alienkey-vault-owner', { ifAvailable: true }, (lock) => {
          if (!lock) { resolve(false); return; }
          this.ownerLockHeld = true; resolve(true);
          return new Promise((rel) => { this.ownerLockRelease = rel; });
        }).catch(() => resolve(false));
      } catch (_) { resolve(false); }
    });
  }

  _releaseOwnerWebLock() {
    this.ownerLockHeld = false;
    if (typeof this.ownerLockRelease === 'function') { const fn = this.ownerLockRelease; this.ownerLockRelease = null; fn(); }
  }

  _enqueue(fn) {
    const next = this._opQueue.then(fn, fn);
    this._opQueue = next.catch(() => {});
    return next;
  }

  _isFenced(ep, aep) { return this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep; }

  _unlockedOp(fn, lockedErr = 'ERR_STATE: vault locked or uncertain') {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this._isFenced(ep, aep)) return { ok: false, error: lockedErr };
      return fn(ep, aep);
    });
  }

  _invalidateEntryUi(entryId) {
    if (this._revealTimers.has(entryId)) { clearTimeout(this._revealTimers.get(entryId)); this._revealTimers.delete(entryId); }
    this.revealedMap.delete(entryId);
    for (const l of this.leases) { if (l.entryId === entryId) l.active = false; }
    if (this.consentModal?.entry?.id === entryId) this.consentModal = null;
  }

  async ensureLoaded(expectedLockEpoch = this.lockEpoch) {
    await this._lockDrain;
    if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired');
    if (this.loaded && (this.port || this.inProc)) return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    if (this._loadingPromise) {
      await this._loadingPromise;
      if (this.lockEpoch !== expectedLockEpoch || !this.loaded) throw new Error('ERR_REVOKED: lock fence fired during load');
      return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    }
    this._loadingPromise = (async () => {
      const spec = this.manifest?.vaultd;
      if (!spec || spec.file !== 'vaultd.wasm' || !HEX64_RE.test(spec.cid || '')) {
        throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd SHA-256 pin');
      }
      if (!(await this._acquireOwnerWebLock())) throw new Error('ERR_BUSY: unable to acquire exclusive alienkey-vault-owner Web Lock');
      try {
        if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired before fetch');
        if (!this.wasmBytes) {
          this.fetchCount++;
          const resp = await this.fetchFn('./vaultd.wasm');
          if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd.wasm fetch failed (${resp?.status || 0})`);
          const buf = new Uint8Array(await resp.arrayBuffer());
          const gotCid = await sha256HexBrowser(buf);
          if (gotCid !== spec.cid) throw new Error(`ERR_CORRUPT: vaultd.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${spec.cid.slice(0, 12)})`);
          const mod = await WebAssembly.compile(buf);
          if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_POLICY: vaultd.wasm must have 0 imports');
          this.wasmBytes = buf; this.wasmModule = mod; this.verifiedCid = gotCid; this.wasmBytesLen = buf.byteLength;
        }
        if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired during compile');
        this.workerInc++;
        if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') await this._spawnWorker(expectedLockEpoch);
        else if (typeof window === 'undefined' || this.testHarness) this.inProc = createInProcVaultExec(this.wasmModule);
        else throw new Error('ERR_POLICY: isolated Web Worker unavailable in browser context');
        if (this.lockEpoch !== expectedLockEpoch) { this._terminateWorkerNow(); throw new Error('ERR_REVOKED: lock fence fired during worker init'); }
        this.loaded = true;
      } catch (err) { this._terminateWorkerNow(); this._releaseOwnerWebLock(); throw err; }
    })();
    try { await this._loadingPromise; return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen }; }
    finally { this._loadingPromise = null; }
  }

  _terminateWorkerNow() {
    if (typeof this._spawnAbort === 'function') { const ab = this._spawnAbort; this._spawnAbort = null; ab(); }
    if (this.worker) { try { this.worker.terminate(); } catch (_) {} }
    if (this.inProc) { try { this.inProc.terminate(); } catch (_) {} }
    this.worker = null; this.port = null; this.inProc = null; this.loaded = false;
  }

  async _spawnWorker(expectedLockEpoch) {
    const ch = new MessageChannel();
    const w = new Worker('./desktop_vault_worker.mjs', { type: 'module', name: 'vault_broker' });
    this.worker = w; this.port = ch.port1;
    try {
      await new Promise((resolve, reject) => {
        let done = false;
        const finish = (fn, arg) => { if (!done) { done = true; clearTimeout(timer); this._spawnAbort = null; fn(arg); } };
        const timer = setTimeout(() => finish(reject, new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        this._spawnAbort = () => finish(reject, new Error('ERR_REVOKED: worker init aborted by lock fence'));
        w.onerror = (ev) => finish(reject, new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`));
        this.port.onmessage = (ev) => {
          const d = ev.data;
          if (d?.type === 'INIT_OK') {
            w.onerror = () => { if (this.worker === w) this.onLockFence(); };
            this.port.onmessageerror = () => { if (this.worker === w) this.onLockFence(); };
            this.port.onmessage = (pev) => this._onWorkerReply(pev.data);
            finish(resolve);
          } else if (d?.type === 'INIT_ERR') finish(reject, new Error(d.error || 'ERR_STATE: vault_broker init failed'));
        };
        const copyBytes = this.wasmBytes.slice();
        w.postMessage({
          type: 'INIT_VAULT_WORKER', port: ch.port2, wasmBytes: copyBytes,
          bootId: this.bootId, workerInc: this.workerInc, authEpoch: this.authEpoch, lockEpoch: expectedLockEpoch,
          v2Cid: String(this.manifest?.vaultd_v2?.cid || ''), pqCid: String(this.manifest?.vaultd_pq?.cid || ''),
        }, [ch.port2, copyBytes.buffer]);
      });
    } catch (err) {
      try { w.terminate(); } catch (_) {}
      if (this.worker === w) { this.worker = null; this.port = null; }
      throw err;
    }
  }

  _onWorkerReply(msg) {
    if (!msg || typeof msg.reqId !== 'number') return;
    const p = this.pending.get(msg.reqId);
    if (!p) return;
    this.pending.delete(msg.reqId);
    if (msg.op !== 'WIPE_AND_ACK' && typeof msg.lockEpoch === 'number' && msg.lockEpoch !== this.lockEpoch) {
      p.resolve({ ok: false, error: 'ERR_STALE: reply discarded after lock_epoch advance' });
      return;
    }
    if (msg.ok === false && typeof msg.error === 'string' &&
        (msg.error.startsWith('ERR_TRAP:') || msg.error.startsWith('ERR_STATE: vaultd.wasm not initialized'))) {
      p.resolve(msg); this.onLockFence(); return;
    }
    p.resolve(msg);
  }

  async _callWorker(op, fields = {}, capLock = this.lockEpoch, capAuth = this.authEpoch, mutating = false) {
    try { await this.ensureLoaded(capLock); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    if (this.lockEpoch !== capLock || this.authEpoch !== capAuth) return { ok: false, error: 'ERR_REVOKED: epoch changed before dispatch' };
    let seedHex = '';
    if (this.inProc && SEED_OPS.has(op)) {
      try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    }
    const reqId = this.reqSeq++;
    const payload = {
      ...fields, reqId, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: capAuth, lockEpoch: capLock,
      seedHex, prodKdf: typeof fields.prodKdf === 'boolean' ? fields.prodKdf : this.prodKdf,
    };
    if (this.inProc) return this.inProc.run(payload);
    const timeoutMs = (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' || op === 'ROTATE_PASS') && payload.prodKdf ? 30000 : 15000;
    return new Promise((resolve) => {
      const timer = setTimeout(() => {
        this.pending.delete(reqId);
        if (mutating) this.storeUncertain = true;
        this.onLockFence();
        resolve({ ok: false, error: 'ERR_TIMEOUT: vault_broker timed out (executor terminated)' });
      }, timeoutMs);
      this.pending.set(reqId, { resolve: (r) => { clearTimeout(timer); resolve(r); } });
      try { this.port.postMessage(payload); }
      catch (err) { clearTimeout(timer); this.pending.delete(reqId); resolve({ ok: false, error: `ERR_IO: ${String(err?.message || err)}` }); }
    });
  }

  async unlockVault(passphrase, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch, ugen = ++this.unlockAttemptGen;
    const stale = () => this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen;
    return this._enqueue(async () => {
      if (stale()) return { ok: false, error: 'ERR_REVOKED: queued unlock cancelled by lock/auth fence' };
      const pass = String(passphrase || '');
      if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' };
      if (this.storeUncertain) return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (reconciliation required)' };
      try { await this.ensureLoaded(ep); } catch (err) {
        this.lastStatus = String(err?.message || err); this._pushAudit('DENIED', this.lastStatus); this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      const loaded = await this._loadVerifiedAB();
      if (!loaded.ok && !opts.freshDemo) {
        this.lastStatus = loaded.error; this._pushAudit('DENIED', loaded.error); this._emitChange();
        await this.onLockFence(); return { ok: false, error: loaded.error };
      }
      if (stale()) return { ok: false, error: 'ERR_REVOKED: unlock cancelled' };
      const effProd = (!this.vaultHex || opts.freshDemo) ? (typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true) : this.prodKdf;
      let res;
      if (!this.vaultHex || opts.freshDemo) {
        if (opts.freshDemo) this.vaultGen = 0;
        this.prodKdf = effProd;
        res = await this._callWorker('INIT_DEMO', { pass, prodKdf: effProd }, ep, aep, true);
        if (res.ok && !stale()) {
          if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf;
          const per = await this._persistAB(res.vault_hex, res.anchor_sha256, Number(res.vault_gen || 1));
          if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
        }
      } else {
        res = await this._callWorker('UNLOCK_LIST', { vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf: effProd }, ep, aep, false);
      }
      if (stale()) { this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence'); this._emitChange(); return { ok: false, error: 'ERR_REVOKED: late unlock rejected after lock fence' }; }
      if (!res.ok) { this._pushAudit('DENIED', `Unlock failed: ${res.error}`); this.lastStatus = res.error; this._emitChange(); return res; }
      this.locked = false; this.wipeAcked = true;
      if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf;
      if (Number.isSafeInteger(res.vault_gen) && res.vault_gen >= 1) this.vaultGen = res.vault_gen;
      this._setAuditHead(res.audit_head);
      this.entries = Array.isArray(res.entries) ? res.entries : [];
      this.selectedId = this.entries[0]?.id || 0;
      this.clearReveals(); this.leases = []; this.healthReport = null;
      this.lastStatus = `Unlocked (gen=${this.vaultGen}, ${this.entries.length} entries, ${this.storageBackend})`;
      this._pushAudit('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'demo KDF'}; store=${this.storageBackend})`);
      this._emitChange();
      return { ok: true, entries: this.entries, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead, anchorSha256: this.anchorSha256, storageBackend: this.storageBackend };
    });
  }

  _mutateEntry(op, fields, meta) {
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._callWorker(op, fields, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: `ERR_REVOKED: ${meta.label} cancelled` };
      if (!r.ok) { this.lastStatus = r.error; this._pushAudit('DENIED', `${meta.fail}: ${r.error}`); this._emitChange(); return r; }
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: `ERR_REVOKED: locked during ${meta.label} persist` };
      this._setAuditHead(r.audit_head);
      this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
      if (meta.invalidateId) this._invalidateEntryUi(meta.invalidateId);
      this.healthReport = null;
      const out = meta.onOk(r);
      this._emitChange();
      return out;
    });
  }

  addEntry({ catId = 3, label = '', username = '', url = '', secret = '' } = {}) {
    return this._mutateEntry('ADD_ENTRY', { catId, label, username, url, secret }, {
      label: 'add', fail: 'Add failed',
      onOk: (r) => {
        this.lastStatus = `Added entry #${r.entry_id} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
        this._pushAudit('CREATED', `Entry #${r.entry_id} persisted (gen=${this.vaultGen}, ${this.storageBackend})`);
        return { ok: true, entryId: r.entry_id, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
      },
    });
  }

  editEntry(entryId, { label = '', username = '', url = '', secret = '' } = {}) {
    return this._mutateEntry('EDIT_ENTRY', { entryId, label, username, url, secret }, {
      label: 'edit', fail: `Edit #${entryId} failed`, invalidateId: entryId,
      onOk: () => {
        this.lastStatus = `Updated entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
        this._pushAudit('UPDATED', `Entry #${entryId} edited & leases revoked (gen=${this.vaultGen})`);
        return { ok: true, entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
      },
    });
  }

  deleteEntry(entryId) {
    return this._mutateEntry('DELETE_ENTRY', { entryId }, {
      label: 'delete', fail: `Delete #${entryId} failed`, invalidateId: entryId,
      onOk: () => {
        this.lastStatus = `Deleted entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
        this._pushAudit('DELETED', `Entry #${entryId} deleted (gen=${this.vaultGen})`);
        return { ok: true, deletedId: entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
      },
    });
  }

  generatePassword(length = 24) {
    return this._unlockedOp((ep, aep) => this._callWorker('GEN_PASSWORD', { length }, ep, aep, false));
  }

  runHealthAudit() {
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._callWorker('HEALTH_AUDIT', {}, ep, aep, false);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: health audit cancelled' };
      if (r.ok) {
        this.healthReport = { total: r.total, weak: r.weak, reused: r.reused, legacyTotp: r.legacy_totp };
        this.lastStatus = `Health audit: ${r.total} entries, ${r.weak} weak, ${r.reused} reused`;
        this._pushAudit('HEALTH', this.lastStatus); this._emitChange();
      }
      return r;
    });
  }

  rotatePassphrase(oldPass, newPass, opts = {}) {
    return this._unlockedOp(async (ep, aep) => {
      const targetProd = typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true;
      const r = await this._callWorker('ROTATE_PASS', { oldPass, newPass, prodKdf: targetProd }, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: rotation cancelled' };
      if (!r.ok) {
        const em = String(r.error || '');
        this.lastStatus = em; this._pushAudit('DENIED', `Passphrase rotation failed: ${em}`);
        if (!em.startsWith('ERR_AUTH:') && !em.startsWith('ERR_ARG:') && !em.startsWith('ERR_POLICY:')) await this.onLockFence();
        else this._emitChange();
        return r;
      }
      if (typeof r.prod_kdf === 'boolean') this.prodKdf = r.prod_kdf;
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      const sc = await this._scrubInactiveSlot(r.vault_hex);
      if (!sc.ok) {
        this.storeUncertain = true;
        this.lastStatus = `Rotation committed (gen=${this.vaultGen}) but stale-slot scrub failed: ${sc.error}`;
        this._pushAudit('ALERT', this.lastStatus); this._emitChange();
        return { ok: false, error: this.lastStatus, vaultGen: this.vaultGen };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during rotate persist' };
      this._setAuditHead(r.audit_head);
      for (const l of this.leases) l.active = false;
      this.consentModal = null; this.clearReveals();
      this.lastStatus = `Master passphrase rotated (prod Argon2id, stale slot scrubbed, gen=${this.vaultGen})`;
      this._pushAudit('ROTATED', `Master VMK rotated, stale slot scrubbed & capabilities revoked (gen=${this.vaultGen})`);
      this._emitChange();
      return { ok: true, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead };
    });
  }

  revealOrTotp(entryId, callerDom = 19, opts = {}) {
    return this._unlockedOp(async (ep, aep) => {
      let receiptId = Number.isInteger(opts.receiptId) ? opts.receiptId : 0;
      if (receiptId === 0 && !opts.skipReceipt && callerDom === 19) {
        const beg = await this._callWorker('BEGIN_CONSENT', { entryId, actMask: 16 }, ep, aep, false);
        if (!beg.ok) { this._pushAudit('DENIED', `Reveal consent blocked (entry #${entryId}): ${beg.error}`); this._emitChange(); return beg; }
        const rc = await this._callWorker('ISSUE_REVEAL_RECEIPT', { entryId, consentId: beg.consent_id, consentToken: beg.consent_token }, ep, aep, false);
        if (!rc.ok) return rc;
        receiptId = rc.receipt_id;
      }
      const r = await this._callWorker('REVEAL_OR_TOTP', { callerDom, entryId, receiptId }, ep, aep, false);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: reveal cancelled' };
      if (r.ok && callerDom === 19) {
        this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
        const ttlMs = Math.max(1000, Math.min(30, Number(r.totp_rem_sec || 30)) * 1000);
        if (this._revealTimers.has(entryId)) clearTimeout(this._revealTimers.get(entryId));
        this._revealTimers.set(entryId, setTimeout(() => { this._revealTimers.delete(entryId); this.revealedMap.delete(entryId); this._emitChange(); }, ttlMs));
        this._pushAudit('REVEALED', `Single-use receipt #${receiptId} burned -> entry #${entryId} (auto-clears <= 30s)`);
      } else if (r.ok && callerDom !== 19) {
        this._pushAudit('ALERT', `Unexpected reveal for non-UI caller dom=${callerDom}`); this._emitChange();
        return { ok: false, error: 'ERR_PERM: non-UI reveal blocked by bridge' };
      } else {
        this._pushAudit('DENIED', `Reveal blocked (dom=${callerDom}, entry #${entryId}): ${r.error}`);
      }
      this._emitChange();
      return r;
    });
  }

  openBlindConsent(entryId) {
    if (this.locked || this.storeUncertain) return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
    const e = this.entries.find((x) => x.id === entryId);
    if (!e) return { ok: false, error: 'ERR_NOENT: entry not found' };
    if (e.cat === 1 || !e.delegable) {
      this._pushAudit('DENIED', `CAT-OS / non-delegable blocked for entry #${entryId} (Root 9)`);
      this.lastStatus = 'ERR_PERM: CAT-OS credentials can never be delegated to agents'; this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    const cdUntil = this.agentCooldownUntil.get(13) || 0;
    if (!this.testHarness && monoNowMs() < cdUntil) {
      this.lastStatus = `ERR_COOLDOWN: agent dom=13 cooldown active (${Math.ceil((cdUntil - monoNowMs()) / 1000)}s remaining)`;
      this._emitChange(); return { ok: false, error: this.lastStatus };
    }
    const mode = e.kind === 9 ? 2 : e.kind === 10 ? 3 : e.kind === 11 ? 4 : e.cat === 2 ? 5 : 1;
    const ep = this.lockEpoch, aep = this.authEpoch;
    const consentPromise = this._enqueue(() => this._callWorker('BEGIN_CONSENT', {
      entryId: e.id, actMask: 1, agentDom: 13, authMode: mode, maxTier: mode === 2 ? 1 : 2,
    }, ep, aep, false));
    this.consentModal = {
      entry: e, agentDom: 13, agentName: 'alien-ai (dom=13)', mode,
      passkeyOnlyOnce: mode === 2, openedMonoMs: monoNowMs(), armed: false, _consentPromise: consentPromise,
    };
    this._emitChange();
    return { ok: true, modal: this.consentModal };
  }

  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    if (this.locked || this.storeUncertain) { this.consentModal = null; return { ok: false, error: 'ERR_STATE: vault locked or uncertain' }; }
    const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    if (decision === 1 && ((scopeTier !== 1 && scopeTier !== 2) || (m.passkeyOnlyOnce && scopeTier !== 1))) {
      return { ok: false, error: 'ERR_ARG: invalid scopeTier for credential mode' };
    }
    const elapsed = (this.testHarness && opts.forceElapsedMs !== undefined) ? Number(opts.forceElapsedMs) : (monoNowMs() - m.openedMonoMs);
    if (decision === 1 && elapsed < ARM_DELAY_MS) {
      this._pushAudit('DENIED', `Pre-400ms click blocked (${Math.round(elapsed)}ms < 400ms anti-clickjacking)`);
      this.lastStatus = `Blocked: wait 400 ms arming delay (${Math.round(elapsed)} ms)`; this._emitChange();
      return { ok: false, error: 'ERR_ARMING: 400 ms anti-clickjacking delay active' };
    }
    this.consentModal = null;
    if (decision !== 1) {
      this.agentCooldownUntil.set(m.agentDom, monoNowMs() + 10000);
      this._pushAudit('DENIED', `User denied blind delegation for ${m.agentName} -> ${m.entry.target} (10s cooldown armed)`);
      this.lastStatus = 'Delegation denied (10s agent cooldown armed)'; this._emitChange();
      return { ok: false, error: 'ERR_DENIED: user denied blind delegation' };
    }
    const ep = this.lockEpoch, aep = this.authEpoch;
    const beg = m._consentPromise ? await m._consentPromise : null;
    if (!beg?.ok || this.lockEpoch !== ep || this.authEpoch !== aep) {
      this.lastStatus = beg?.error || 'ERR_REVOKED: Wasm consent challenge unavailable';
      this._pushAudit('DENIED', this.lastStatus); this._emitChange(); return { ok: false, error: this.lastStatus };
    }
    const mintPayload = {
      agentDom: m.agentDom, entryId: m.entry.id, authMode: m.mode, scopeTier,
      consentId: beg.consent_id, consentToken: beg.consent_token,
    };
    if (this.testHarness && opts.forceElapsedMs !== undefined) mintPayload._testAdvanceMs = Number(opts.forceElapsedMs);
    const mintRes = await this._enqueue(() => this._callWorker('MINT_LEASE', mintPayload, ep, aep, false));
    if (!mintRes.ok || this.lockEpoch !== ep || this.authEpoch !== aep) {
      this.lastStatus = mintRes.error || 'ERR_REVOKED: mint cancelled'; this._pushAudit('DENIED', this.lastStatus); this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    const lease = {
      id: Number(mintRes.lease_id), agentDom: m.agentDom, agentName: m.agentName, entryId: m.entry.id,
      label: m.entry.label, target: m.entry.target + (m.entry.path || ''), mode: m.mode,
      used: 0, maxUses: Number(mintRes.max_uses), expiresAt: Number(mintRes.exp_ms), active: true,
    };
    this.leases.unshift(lease);
    this._pushAudit('MINTED', `Wasm Lease #${lease.id}: ${lease.agentName} -> ${lease.target} (${lease.maxUses}x, BLIND ONLY)`);
    const topF = (typeof window !== 'undefined' && window.top !== window.self) ? 0 : 1;
    const execRes = await this.executeBlindLease(lease.id, { topFrame: topF });
    this._emitChange();
    return { ok: execRes.ok, lease, exec: execRes };
  }

  executeBlindLease(leaseId, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch, rgen = this.revokeGen;
    return this._enqueue(async () => {
      const l = this.leases.find((x) => x.id === leaseId);
      if (this._isFenced(ep, aep) || this.revokeGen !== rgen || !l || !l.active || l.used >= l.maxUses) {
        this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or exhausted`); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: lease inactive or expired' };
      }
      let chalHex = '';
      if (l.mode === 2) {
        try { chalHex = typeof opts.chalHex === 'string' && opts.chalHex.length >= 32 ? opts.chalHex : randomHex(32); }
        catch (err) { return { ok: false, error: String(err?.message || err) }; }
      }
      const effTop = (this.testHarness && opts.topFrame !== undefined) ? opts.topFrame : ((typeof window !== 'undefined' && window.top !== window.self) ? 0 : 1);
      const r = await this._callWorker('BLIND_EXEC', {
        leaseId: l.id, agentDom: l.agentDom, entryId: l.entryId, authMode: l.mode, topFrame: effTop, chalHex,
      }, ep, aep, l.mode === 2);
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.revokeGen !== rgen || !l.active) {
        return { ok: false, error: 'ERR_REVOKED: blind exec cancelled by lock/revoke fence' };
      }
      if (r.ok) {
        l.used++;
        if (l.used >= l.maxUses) l.active = false;
        if (r.vault_hex && r.anchor_sha256) {
          if (!Number.isSafeInteger(r.vault_gen) || r.vault_gen <= this.vaultGen) {
            this.lastStatus = 'ERR_ROLLBACK: Wasm blind exec returned non-advancing vault_gen';
            await this.onLockFence(); return { ok: false, error: this.lastStatus };
          }
          const per = await this._persistAB(r.vault_hex, r.anchor_sha256, r.vault_gen);
          if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
          if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during blind persist' };
          this._setAuditHead(r.audit_head);
        }
        this.lastStatus = `INJECTED_BLIND (${r.mode}) rcpt=${String(r.receipt_hmac || '').slice(0, 12)}.. (0 secret bytes to agent)`;
        this._pushAudit('PUBLISHED BLIND', `Lease #${l.id} ${r.mode} -> ${l.target} (0 secrets leaked)`);
      } else {
        this.lastStatus = r.error; this._pushAudit('DENIED', `Lease #${l.id} blocked: ${r.error}`);
      }
      this._emitChange();
      return r;
    });
  }

  async revokeLease(leaseId) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    this.revokeGen++;
    for (const l of this.leases) { if (leaseId === 0 || l.id === leaseId) l.active = false; }
    let okWasm = true, fenced = false;
    if (!this.locked && this.loaded) {
      const r = await this._enqueue(async () => {
        if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, fenced: true, error: 'ERR_REVOKED' };
        return this._callWorker('REVOKE_LEASE', { leaseId }, ep, aep, false);
      });
      fenced = Boolean(r?.fenced || this.locked || this.lockEpoch !== ep || this.authEpoch !== aep);
      okWasm = Boolean(r && r.ok);
    }
    if (fenced) return { ok: true, fenced: true };
    if (!okWasm) {
      this.storeUncertain = true;
      this._pushAudit('REVOKE-FAILED', `Lease #${leaseId} Wasm revoke failed; marked uncertain`);
      this.lastStatus = 'ERR_STATE: lease revoke failed (vault marked uncertain)';
    } else {
      this._pushAudit('REVOKED', leaseId === 0 ? 'KILL ALL LEASES executed inside vaultd.wasm' : `Lease #${leaseId} revoked inside vaultd.wasm`);
      this.lastStatus = leaseId === 0 ? 'All active leases revoked' : `Lease #${leaseId} revoked`;
    }
    this._emitChange();
    return { ok: okWasm };
  }

  async _ensureLabWasm(pfx, manKey, file) {
    const spec = this.manifest?.[manKey];
    if (!spec || spec.file !== file || !HEX64_RE.test(spec.cid || '')) {
      throw new Error(`ERR_CORRUPT: desktop_manifest.json missing valid ${manKey} SHA-256 pin`);
    }
    const wantCid = spec.cid;
    const bK = `${pfx}WasmBytes`, mK = `${pfx}WasmModule`, cK = `${pfx}VerifiedCid`, fK = `${pfx}FetchCount`, pK = `_${pfx}LoadingPromise`;
    const ready = () => Boolean(this[bK] && this[mK] && this[cK] === wantCid);
    if (ready()) return { ok: true, cid: this[cK], bytes: this[bK].byteLength, wasmBytes: this[bK], wasmModule: this[mK] };
    if (this[pK]) {
      await this[pK];
      if (!ready() || this.manifest?.[manKey]?.cid !== wantCid) throw new Error(`ERR_REVOKED: ${manKey} manifest changed during load`);
      return { ok: true, cid: this[cK], bytes: this[bK].byteLength, wasmBytes: this[bK], wasmModule: this[mK] };
    }
    this[pK] = (async () => {
      this[fK]++;
      const resp = await this.fetchFn(`./${file}`);
      if (!resp || !resp.ok) throw new Error(`ERR_IO: ${file} fetch failed (${resp?.status || 0})`);
      const buf = new Uint8Array(await resp.arrayBuffer());
      const gotCid = await sha256HexBrowser(buf);
      if (gotCid !== wantCid) throw new Error(`ERR_CORRUPT: ${file} SHA-256 mismatch (${gotCid.slice(0, 12)} != ${wantCid.slice(0, 12)})`);
      const mod = await WebAssembly.compile(buf);
      if (WebAssembly.Module.imports(mod).length !== 0) throw new Error(`ERR_POLICY: ${file} must have 0 imports`);
      if (this.manifest?.[manKey]?.cid !== wantCid) throw new Error(`ERR_REVOKED: ${manKey} manifest changed during compile`);
      this[bK] = buf; this[mK] = mod; this[cK] = gotCid;
    })();
    try {
      await this[pK];
      if (!ready()) throw new Error(`ERR_REVOKED: ${manKey} invalidated after load`);
      return { ok: true, cid: this[cK], bytes: this[bK].byteLength, wasmBytes: this[bK], wasmModule: this[mK] };
    } finally { this[pK] = null; }
  }

  ensureV2Loaded() { return this._ensureLabWasm('v2', 'vaultd_v2', 'vaultd_v2.wasm'); }
  ensurePqLoaded() { return this._ensureLabWasm('pq', 'vaultd_pq', 'vaultd_pq.wasm'); }

  _postV2Op(op, loadedMod, payload, ep, aep) {
    const copyBytes = loadedMod.wasmBytes.slice();
    const reqId = this.reqSeq++;
    return new Promise((resolve) => {
      const timer = setTimeout(() => { this.pending.delete(reqId); this.onLockFence(); resolve({ ok: false, error: `ERR_TIMEOUT: ${op} timed out` }); }, 20000);
      this.pending.set(reqId, { resolve: (d) => { clearTimeout(timer); resolve(d); } });
      try {
        const msg = { reqId, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: aep, lockEpoch: ep, ...payload };
        if (op === 'RUN_PQ_LAB') msg.pqWasmBytes = copyBytes; else msg.v2WasmBytes = copyBytes;
        this.port.postMessage(msg, [copyBytes.buffer]);
      } catch (err) {
        clearTimeout(timer); this.pending.delete(reqId);
        resolve({ ok: false, error: `ERR_IO: worker postMessage failed (${String(err?.message || err)})` });
      }
    });
  }

  async _dispatchLab(isPq, op, portPayload, inProcFn, ep, aep, cancelMsg) {
    let loadedMod;
    try { loadedMod = isPq ? await this.ensurePqLoaded() : await this.ensureV2Loaded(); }
    catch (err) {
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: `ERR_REVOKED: ${cancelMsg}` };
      this.lastStatus = String(err?.message || err); this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    if (this._isFenced(ep, aep)) return { ok: false, error: `ERR_REVOKED: ${cancelMsg}` };
    const r = this.port
      ? await this._postV2Op(op, loadedMod, portPayload, ep, aep)
      : (this.inProc ? inProcFn(loadedMod) : { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' });
    if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: `ERR_REVOKED: ${cancelMsg}` };
    return r;
  }

  runV2Lab(demoKind, extra = {}) {
    return this._unlockedOp(async (ep, aep) => {
      if (!VALID_V2_KINDS.has(demoKind)) {
        this.lastStatus = `ERR_NOSYS: unknown v2 demo ${String(demoKind)}`; this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      const isPq = demoKind === 'pq_hybrid';
      const r = await this._dispatchLab(isPq, isPq ? 'RUN_PQ_LAB' : 'RUN_V2_LAB', {
        demoKind, importFormat: extra.importFormat || '', importText: extra.importText || '',
        backupPass: extra.backupPass || '', sealMode: extra.sealMode || 'passphrase',
      }, (m) => {
        try { return runInProcV2Lab(m.wasmModule, demoKind, randomHex(32), extra, false); }
        catch (err) { return { ok: false, error: String(err?.message || err) }; }
      }, ep, aep, 'lab cancelled by lock fence');
      if (r?.ok) {
        this.v2Results[demoKind] = r;
        if (demoKind === 'rk1' || (demoKind === 'backup_export' && r.rk1_kit)) this._armRk1Ttl();
        this._pushAudit(isPq ? 'PQ-LAB' : 'V2-LAB', `${demoKind} PASS (0-import ${isPq ? 'vaultd_pq.wasm' : 'vaultd_v2.wasm'})`);
        this.lastStatus = `AlienKey ${isPq ? 'v2.1 PQ' : 'v2'} Lab (${demoKind}): PASS`;
      } else this.lastStatus = String(r?.error || 'ERR_STATE: lab failed');
      this._emitChange();
      return r;
    }, 'ERR_STATE: unlock AlienKey first');
  }

  importIntoLiveVault(format, textOrHex, backupKey = '') {
    if (!VALID_IMPORT_FMTS.has(format)) return Promise.resolve({ ok: false, error: `ERR_ARG: unknown import format ${String(format)}` });
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._dispatchLab(false, 'IMPORT_INTO_LIVE_VAULT', {
        importFormat: format, importText: format === 'aosvltbk1' ? '' : textOrHex,
        backupHex: format === 'aosvltbk1' ? textOrHex : '', backupKey,
      }, (m) => runInProcLiveImport(this.inProc, m.wasmModule, format, textOrHex, backupKey), ep, aep, 'import cancelled');
      if (!r?.ok) { this.lastStatus = String(r?.error || 'ERR_FORMAT: import failed'); this._emitChange(); return r; }
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during import persist' };
      this._setAuditHead(r.audit_head);
      this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
      this.healthReport = null;
      this.lastStatus = `Imported ${r.importedCount}/${r.totalParsed} entries (delegable=0) into ${this.storageBackend} vault (gen=${this.vaultGen})`;
      this._pushAudit('IMPORTED', `${r.importedCount} entries from ${format} persisted atomically to ${this.storageBackend}`);
      this._emitChange();
      return { ok: true, importedCount: r.importedCount, totalParsed: r.totalParsed, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
    }, 'ERR_STATE: unlock AlienKey first');
  }

  exportLiveBackup({ sealMode = 'passphrase', backupPass = '' } = {}) {
    return this._unlockedOp(async (ep, aep) => {
      const r = await this._dispatchLab(false, 'EXPORT_LIVE_BACKUP', { sealMode, backupPass },
        (m) => runInProcLiveExport(this.inProc, m.wasmModule, sealMode, backupPass), ep, aep, 'export cancelled');
      if (r?.ok) {
        this.v2Results.backup_export = r;
        if (r.rk1_kit) this._armRk1Ttl();
        this._pushAudit('EXPORTED', `Live vault sealed as ${r.seal_mode} (${r.exported_count} entries, ${r.backup_bytes} B)`);
        this.lastStatus = `Exported ${r.exported_count} live entries (${r.kdf}, ${r.backup_bytes} B)`;
      } else this.lastStatus = String(r?.error || 'ERR_STATE: live backup export failed');
      this._emitChange();
      return r;
    }, 'ERR_STATE: unlock AlienKey first');
  }

  async probeBrowserWebAuthn() {
    try {
      const pkc = globalThis.PublicKeyCredential;
      if (!pkc) this.webAuthnStatus = 'PublicKeyCredential unavailable';
      else if (typeof pkc.isUserVerifyingPlatformAuthenticatorAvailable === 'function') {
        this.webAuthnStatus = (await pkc.isUserVerifyingPlatformAuthenticatorAvailable())
          ? 'Platform Authenticator READY (Touch ID / Face ID)' : 'WebAuthn API available (no platform UV)';
      } else this.webAuthnStatus = 'WebAuthn API present';
    } catch (_) { this.webAuthnStatus = 'WebAuthn API restricted'; }
    this._emitChange();
    return this.webAuthnStatus;
  }

  async runVaultProbe(probeId) {
    if (this.locked) return { ok: false, blocked: false, error: 'Unlock AlienKey first' };
    const ep = this.lockEpoch, aep = this.authEpoch;
    let r;
    if (probeId === 'agent-reveal') r = await this.revealOrTotp(3, 13);
    else if (probeId === 'os-delegate') r = this.openBlindConsent(1);
    else if (probeId === 'forged-receipt') r = await this._enqueue(() => this._callWorker('REVEAL_OR_TOTP', { callerDom: 19, entryId: 3, receiptId: 999999 }, ep, aep, false));
    else if (probeId === 'unleased-blind') r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 999999, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1 }, ep, aep, false));
    else if (probeId === 'path2-wasm') r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 1, agentDom: 13, entryId: 5, authMode: 4, topFrame: 1 }, ep, aep, false));
    else return { ok: false, blocked: false, error: 'Unknown probe' };
    if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, blocked: false, error: 'ERR_REVOKED: lock fence' };
    const blocked = Boolean(r && r.ok === false);
    this._pushAudit(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${r?.error || 'unexpected allow'}`);
    this.lastStatus = `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${r?.error || ''}`;
    this._emitChange();
    return { ok: true, blocked, error: r?.error || '' };
  }

  async onLockFence() {
    this.lockEpoch++; this.unlockAttemptGen++; this.revokeGen++;
    this.locked = true; this.wipeAcked = false; this.entries = []; this.healthReport = null; this.auditHead = '';
    if (this.storageBackend !== 'memory') { this.vaultHex = ''; this.anchorSha256 = ''; }
    this._clearRevealTimers(); this.revealedMap.clear(); this.consentModal = null;
    this.v2Results = EMPTY_V2_RESULTS();
    for (const l of this.leases) l.active = false;
    for (const [, p] of this.pending) p.resolve({ ok: false, error: 'ERR_REVOKED: lock fence' });
    this.pending.clear();
    if (typeof this._spawnAbort === 'function') { const ab = this._spawnAbort; this._spawnAbort = null; ab(); }
    const wRef = this.worker, pRef = this.port, inRef = this.inProc;
    this.worker = null; this.port = null; this.inProc = null; this.loaded = false;
    this.lastStatus = 'Locking vault - wiping SecretSlots...';
    this._emitChange();

    const finishLock = async () => {
      let acked = false;
      if (inRef) {
        const r = inRef.run({ op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch });
        acked = Boolean(r?.acked);
        try { inRef.terminate(); } catch (_) {}
      } else if (wRef && pRef) {
        acked = await new Promise((resolve) => {
          let done = false;
          const settle = (ok) => { if (!done) { done = true; clearTimeout(timer); try { wRef.terminate(); } catch (_) {} resolve(ok); } };
          const timer = setTimeout(() => settle(false), 50);
          pRef.onmessage = (ev) => { if (ev?.data?.op === 'WIPE_AND_ACK') settle(Boolean(ev.data.acked)); };
          try { pRef.postMessage({ reqId: this.reqSeq++, op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch }); }
          catch (_) { settle(false); }
        });
      } else acked = true;
      try { await this._persistChain; } catch (_) {}
      this._releaseOwnerWebLock();
      this.wipeAcked = acked;
      this.lastStatus = acked ? 'Vault locked - SecretSlots wiped' : 'Vault locked (forced stop)';
      this._pushAudit('LOCKED', this.lastStatus);
      this._emitChange();
      return { ok: true, wipeAcked: acked, lockEpoch: this.lockEpoch };
    };
    const p = this._lockDrain.then(finishLock, finishLock);
    this._lockDrain = p.catch(() => {});
    return p;
  }
}

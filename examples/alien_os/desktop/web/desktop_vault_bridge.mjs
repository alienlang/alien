// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded Stateful AlienKey Vault Bridge
// (`dom = 18 vaultd` Worker + `dom = 19 alien-key` UI + lazy `vaultd_v2.wasm` + lazy `vaultd_pq.wasm`).
// Hardened against 3-provider red-team (Opus+Neon+Sol): awaited atomic OPFS A/B commits,
// synchronous lock-fence detach & DOM clear, strict monotonic authEpoch, invocation-time fencing,
// crash/timeout worker disposal, 10s denial cooldown, 30s RK1 TTL, & full CRUD/Gen/Health/Rotate.

import { sha256HexBrowser } from './desktop_media_bridge.mjs';
import {
  ARM_DELAY_MS, HEX64_RE, STORAGE_KEY_ANCHOR, STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1,
  createInProcVaultExec, hexToBytes, monoNowMs, randomHex, runInProcLiveExport, runInProcLiveImport, runInProcV2Lab,
} from './desktop_vault_runtime.mjs';

export { mountAlienKeyPanel } from './desktop_vault_ui.mjs';

export class AlienVaultBridge {
  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u));
    // Lock down testHarness strictly to non-browser Node E2E constructors (no browser runtime setter!).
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
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null, webauthn_ssh: null, pq_hybrid: null, import_user: null, backup_export: null };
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
    // Strictly monotonic safe integer prevents ABA epoch replay!
    if (!Number.isSafeInteger(n) || n <= this.authEpoch) return;
    this.authEpoch = n;
    if (!this.locked || this.loaded || this._loadingPromise || this.worker || this.inProc) {
      this.onLockFence();
    }
  }

  getRedactedSnapshot() {
    return Object.freeze({
      locked: this.locked, wipeAcked: this.wipeAcked, loaded: this.loaded,
      fetchCount: this.fetchCount, v2FetchCount: this.v2FetchCount, pqFetchCount: this.pqFetchCount,
      verifiedCid: this.verifiedCid, v2VerifiedCid: this.v2VerifiedCid, pqVerifiedCid: this.pqVerifiedCid,
      storageBackend: this.storageBackend, vaultGen: this.vaultGen, auditHead: this.auditHead, entryCount: this.entries.length,
      activeLeases: this.leases.filter((l) => l.active).length, lastStatus: this.lastStatus,
    });
  }

  _setAuditHead(ah) {
    if (typeof ah === 'string' && HEX64_RE.test(ah)) this.auditHead = ah;
  }

  _emitChange() { if (typeof this.onChange === 'function') this.onChange(); }

  _pushAudit(tag, detail) {
    const ts = new Date().toISOString().slice(11, 19);
    this.audit.unshift({ ts, tag, detail });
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
    if (this.v2Results.backup_export?.rk1_kit) { this.v2Results.backup_export = { ...this.v2Results.backup_export, rk1_kit: '(redacted)', backup_hex: '' }; changed = true; }
    if (changed) this._emitChange();
  }

  _armRk1Ttl() {
    if (this._rk1Timer) clearTimeout(this._rk1Timer);
    this._rk1Timer = setTimeout(() => {
      this._rk1Timer = null;
      if (this.v2Results.rk1?.rk1_kit) this.v2Results.rk1 = { ...this.v2Results.rk1, rk1_kit: '(redacted after 30s TTL)' };
      if (this.v2Results.backup_export?.rk1_kit) this.v2Results.backup_export = { ...this.v2Results.backup_export, rk1_kit: '(redacted after 30s TTL)', backup_hex: '' };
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

  // Authoritative single-backend verified A/B load (never mixes anchor from one backend with slot from another!).
  async _loadVerifiedAB() {
    try {
      const opfs = await this._getOpfsRoot();
      let rawAnc = '';
      let getSlot = null;
      if (opfs) {
        this.storageBackend = 'OPFS';
        this._pinnedBackend = 'OPFS';
        getSlot = async (s) => {
          const sh = await opfs.getFileHandle(s === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex');
          return await (await sh.getFile()).text();
        };
        try {
          const ah = await opfs.getFileHandle('alienkey_anchor_v2.json');
          rawAnc = await (await ah.getFile()).text();
        } catch (err) {
          if (err && err.name === 'NotFoundError') rawAnc = '';
          else return { ok: false, error: `ERR_IO: OPFS anchor read failed (${String(err?.message || err)})` };
        }
      } else if (this._pinnedBackend === 'OPFS') {
        return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (OPFS unavailable after pin; refusing localStorage split-brain)' };
      } else if (globalThis.localStorage) {
        this.storageBackend = 'localStorage';
        this._pinnedBackend = 'localStorage';
        rawAnc = globalThis.localStorage.getItem(STORAGE_KEY_ANCHOR) || '';
        getSlot = async (s) => globalThis.localStorage.getItem(s === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1) || '';
      } else {
        this.storageBackend = 'memory';
        return { ok: true, empty: true };
      }
      if (!rawAnc) {
        if (this.vaultGen > 0) return { ok: false, error: 'ERR_ROLLBACK: persisted A/B anchor missing after prior unlock' };
        return { ok: true, empty: true };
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
      this.activeSlot = anc.slot;
      this.vaultGen = anc.vaultGen;
      this.anchorSha256 = anc.anchorSha256;
      this.vaultHex = hex;
      this.prodKdf = Boolean(anc.prodKdf);
      return { ok: true, empty: false };
    } catch (err) {
      return { ok: false, error: `ERR_IO: A/B load failed (${String(err?.message || err)})` };
    }
  }

  // Strictly serialized, AWAITED atomic A/B commit: writes inactive slot FIRST, closes it, THEN writes anchor!
  async _persistAB(newHex, newAnchorSha, newGen) {
    if (!Number.isSafeInteger(newGen) || newGen < 1) {
      return { ok: false, error: 'ERR_CORRUPT: invalid vault_gen from wasm' };
    }
    const runWrite = async () => {
      const nextSlot = 1 - (this.activeSlot & 1);
      const ancJson = JSON.stringify({ slot: nextSlot, vaultGen: newGen, anchorSha256: newAnchorSha, prodKdf: this.prodKdf });
      try {
        const opfs = await this._getOpfsRoot();
        if (opfs) {
          const sf = await opfs.getFileHandle(nextSlot === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex', { create: true });
          const sw = await sf.createWritable();
          try { await sw.write(newHex); await sw.close(); } catch (werr) { try { await sw.abort(); } catch (_) {} throw werr; }
          const af = await opfs.getFileHandle('alienkey_anchor_v2.json', { create: true });
          const aw = await af.createWritable();
          try { await aw.write(ancJson); await aw.close(); } catch (werr) { try { await aw.abort(); } catch (_) {} throw werr; }
          this.storageBackend = 'OPFS';
          this._pinnedBackend = 'OPFS';
        } else if (this._pinnedBackend === 'OPFS') {
          throw new Error('OPFS unavailable after pin (refusing localStorage split-brain)');
        } else if (globalThis.localStorage) {
          const slotKey = nextSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1;
          globalThis.localStorage.setItem(slotKey, newHex);
          globalThis.localStorage.setItem(STORAGE_KEY_ANCHOR, ancJson);
          this.storageBackend = 'localStorage';
          this._pinnedBackend = 'localStorage';
        } else {
          this.storageBackend = 'memory';
        }
        this.activeSlot = nextSlot; this.vaultGen = newGen;
        if (!this.locked || this.storageBackend === 'memory') {
          this.vaultHex = newHex; this.anchorSha256 = newAnchorSha;
        }
        return { ok: true };
      } catch (err) {
        this.storeUncertain = true;
        return { ok: false, error: `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${String(err?.message || err)})` };
      }
    };
    const p = this._persistChain.then(runWrite, runWrite);
    this._persistChain = p.catch(() => {});
    return p;
  }

  // Overwrite stale inactive A/B slot after master passphrase rotation so old-passphrase ciphertext is scrubbed!
  async _scrubInactiveSlot(newHex) {
    const runScrub = async () => {
      const staleSlot = 1 - (this.activeSlot & 1);
      try {
        const opfs = await this._getOpfsRoot();
        if (opfs) {
          const sf = await opfs.getFileHandle(staleSlot === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex', { create: true });
          const sw = await sf.createWritable();
          try { await sw.write(newHex); await sw.close(); } catch (werr) { try { await sw.abort(); } catch (_) {} throw werr; }
        } else if (this._pinnedBackend === 'OPFS') {
          return { ok: false, error: 'ERR_IO: OPFS unavailable during stale slot scrub' };
        } else if (globalThis.localStorage) {
          globalThis.localStorage.setItem(staleSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1, newHex);
        }
        return { ok: true };
      } catch (err) {
        return { ok: false, error: `ERR_IO: stale slot scrub failed (${String(err?.message || err)})` };
      }
    };
    const p = this._persistChain.then(runScrub, runScrub);
    this._persistChain = p.catch(() => {});
    return p;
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
    if (typeof this.ownerLockRelease === 'function') {
      const fn = this.ownerLockRelease; this.ownerLockRelease = null; fn();
    }
  }

  _enqueue(fn) {
    const next = this._opQueue.then(fn, fn);
    this._opQueue = next.catch(() => {});
    return next;
  }

  async ensureLoaded(expectedLockEpoch = this.lockEpoch) {
    await this._lockDrain;
    if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired');
    if (this.loaded && (this.port || this.inProc)) {
      return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    }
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
      if (!(await this._acquireOwnerWebLock())) {
        throw new Error('ERR_BUSY: unable to acquire exclusive alienkey-vault-owner Web Lock');
      }
      try {
        if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired before fetch');
        if (!this.wasmBytes) {
          this.fetchCount++;
          const resp = await this.fetchFn('./vaultd.wasm');
          if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd.wasm fetch failed (${resp?.status || 0})`);
          const buf = new Uint8Array(await resp.arrayBuffer());
          const gotCid = await sha256HexBrowser(buf);
          if (gotCid !== spec.cid) {
            throw new Error(`ERR_CORRUPT: vaultd.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${spec.cid.slice(0, 12)})`);
          }
          const mod = await WebAssembly.compile(buf);
          if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_POLICY: vaultd.wasm must have 0 imports');
          this.wasmBytes = buf; this.wasmModule = mod; this.verifiedCid = gotCid; this.wasmBytesLen = buf.byteLength;
        }
        if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired during compile');
        this.workerInc++;
        if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') {
          await this._spawnWorker(expectedLockEpoch);
        } else if (typeof window === 'undefined' || this.testHarness) {
          this.inProc = createInProcVaultExec(this.wasmModule);
        } else {
          throw new Error('ERR_POLICY: isolated Web Worker unavailable in browser context');
        }
        if (this.lockEpoch !== expectedLockEpoch) { this._terminateWorkerNow(); throw new Error('ERR_REVOKED: lock fence fired during worker init'); }
        this.loaded = true;
      } catch (err) {
        this._terminateWorkerNow(); this._releaseOwnerWebLock(); throw err;
      }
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
        const finish = (fn, arg) => { if (done) return; done = true; clearTimeout(timer); this._spawnAbort = null; fn(arg); };
        const timer = setTimeout(() => finish(reject, new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        this._spawnAbort = () => finish(reject, new Error('ERR_REVOKED: worker init aborted by lock fence'));
        w.onerror = (ev) => finish(reject, new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`));
        this.port.onmessage = (ev) => {
          const d = ev.data;
          if (d?.type === 'INIT_OK') {
            // Install operational crash & messageerror handlers right after INIT_OK!
            w.onerror = () => { if (this.worker === w) this.onLockFence(); };
            this.port.onmessageerror = () => { if (this.worker === w) this.onLockFence(); };
            this.port.onmessage = (pev) => this._onWorkerReply(pev.data);
            finish(resolve);
          } else if (d?.type === 'INIT_ERR') {
            finish(reject, new Error(d.error || 'ERR_STATE: vault_broker init failed'));
          }
        };
        const copyBytes = this.wasmBytes.slice();
        w.postMessage({
          type: 'INIT_VAULT_WORKER', port: ch.port2, wasmBytes: copyBytes,
          bootId: this.bootId, workerInc: this.workerInc, authEpoch: this.authEpoch, lockEpoch: expectedLockEpoch,
          v2Cid: String(this.manifest?.vaultd_v2?.cid || ''),
          pqCid: String(this.manifest?.vaultd_pq?.cid || ''),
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
      p.resolve(msg);
      this.onLockFence();
      return;
    }
    p.resolve(msg);
  }

  async _callWorker(op, fields = {}, capLock = this.lockEpoch, capAuth = this.authEpoch, mutating = false) {
    try { await this.ensureLoaded(capLock); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    if (this.lockEpoch !== capLock || this.authEpoch !== capAuth) return { ok: false, error: 'ERR_REVOKED: epoch changed before dispatch' };
    let seedHex = '';
    if (this.inProc && (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' || op === 'BLIND_EXEC' ||
        op === 'ADD_ENTRY' || op === 'EDIT_ENTRY' || op === 'IMPORT_ENTRY' || op === 'DELETE_ENTRY' ||
        op === 'GEN_PASSWORD' || op === 'ROTATE_PASS')) {
      try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    }
    const reqId = this.reqSeq++;
    // Spread caller fields FIRST so envelope keys can NEVER be overridden!
    const payload = {
      ...fields, reqId, op, bootId: this.bootId, workerInc: this.workerInc,
      authEpoch: capAuth, lockEpoch: capLock, seedHex,
      prodKdf: typeof fields.prodKdf === 'boolean' ? fields.prodKdf : this.prodKdf,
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
    // Capture invocation epochs BEFORE queuing so a queued unlock NEVER crosses a lock/auth fence!
    const ep = this.lockEpoch, aep = this.authEpoch, ugen = ++this.unlockAttemptGen;
    return this._enqueue(async () => {
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        return { ok: false, error: 'ERR_REVOKED: queued unlock cancelled by lock/auth fence' };
      }
      const pass = String(passphrase || '');
      if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' };
      if (this.storeUncertain) return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (reconciliation required)' };
      try { await this.ensureLoaded(ep); } catch (err) {
        this.lastStatus = String(err?.message || err); this._pushAudit('DENIED', this.lastStatus); this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      // Always reload authoritative storage (including activeSlot!) before init or unlock (fixes Opus H5!).
      const loaded = await this._loadVerifiedAB();
      if (!loaded.ok && !opts.freshDemo) {
        this.lastStatus = loaded.error; this._pushAudit('DENIED', loaded.error); this._emitChange();
        await this.onLockFence();
        return { ok: false, error: loaded.error };
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        return { ok: false, error: 'ERR_REVOKED: unlock cancelled' };
      }
      let res;
      // Default all new persisted vaults to production Argon2id (19.5 MiB, t=2, p=1) unless explicitly opted out!
      const effProd = (!this.vaultHex || opts.freshDemo)
        ? (typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true)
        : this.prodKdf;
      if (!this.vaultHex || opts.freshDemo) {
        if (opts.freshDemo) this.vaultGen = 0;
        this.prodKdf = effProd;
        res = await this._callWorker('INIT_DEMO', { pass, prodKdf: effProd }, ep, aep, true);
        if (res.ok && this.lockEpoch === ep && this.authEpoch === aep && this.unlockAttemptGen === ugen) {
          if (typeof res.prod_kdf === 'boolean') this.prodKdf = res.prod_kdf;
          const per = await this._persistAB(res.vault_hex, res.anchor_sha256, Number(res.vault_gen || 1));
          if (!per.ok) {
            this.lastStatus = per.error; this._pushAudit('DENIED', per.error);
            await this.onLockFence();
            return per;
          }
        }
      } else {
        res = await this._callWorker('UNLOCK_LIST', {
          vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf: effProd,
        }, ep, aep, false);
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence'); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: late unlock rejected after lock fence' };
      }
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

  async addEntry({ catId = 3, label = '', username = '', url = '', secret = '' } = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      }
      const r = await this._callWorker('ADD_ENTRY', { catId, label, username, url, secret }, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: add cancelled' };
      if (!r.ok) { this.lastStatus = r.error; this._pushAudit('DENIED', `Add failed: ${r.error}`); this._emitChange(); return r; }
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during add persist' };
      this._setAuditHead(r.audit_head);
      this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
      this.healthReport = null;
      this.lastStatus = `Added entry #${r.entry_id} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
      this._pushAudit('CREATED', `Entry #${r.entry_id} persisted (gen=${this.vaultGen}, ${this.storageBackend})`);
      this._emitChange();
      return { ok: true, entryId: r.entry_id, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
    });
  }

  async editEntry(entryId, { label = '', username = '', url = '', secret = '' } = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      }
      const r = await this._callWorker('EDIT_ENTRY', { entryId, label, username, url, secret }, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: edit cancelled' };
      if (!r.ok) { this.lastStatus = r.error; this._pushAudit('DENIED', `Edit #${entryId} failed: ${r.error}`); this._emitChange(); return r; }
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during edit persist' };
      this._setAuditHead(r.audit_head);
      this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
      if (this._revealTimers.has(entryId)) { clearTimeout(this._revealTimers.get(entryId)); this._revealTimers.delete(entryId); }
      this.revealedMap.delete(entryId);
      for (const l of this.leases) { if (l.entryId === entryId) l.active = false; }
      if (this.consentModal?.entry?.id === entryId) this.consentModal = null;
      this.healthReport = null;
      this.lastStatus = `Updated entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
      this._pushAudit('UPDATED', `Entry #${entryId} edited & leases revoked (gen=${this.vaultGen})`);
      this._emitChange();
      return { ok: true, entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
    });
  }

  async deleteEntry(entryId) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      }
      const r = await this._callWorker('DELETE_ENTRY', { entryId }, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: delete cancelled' };
      if (!r.ok) { this.lastStatus = r.error; this._pushAudit('DENIED', `Delete #${entryId} failed: ${r.error}`); this._emitChange(); return r; }
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during delete persist' };
      this._setAuditHead(r.audit_head);
      this.entries = Array.isArray(r.entries) ? r.entries : this.entries;
      if (this._revealTimers.has(entryId)) { clearTimeout(this._revealTimers.get(entryId)); this._revealTimers.delete(entryId); }
      this.revealedMap.delete(entryId);
      for (const l of this.leases) { if (l.entryId === entryId) l.active = false; }
      if (this.consentModal?.entry?.id === entryId) this.consentModal = null;
      this.healthReport = null;
      this.lastStatus = `Deleted entry #${entryId} (persisted gen=${this.vaultGen} -> ${this.storageBackend})`;
      this._pushAudit('DELETED', `Entry #${entryId} deleted (gen=${this.vaultGen})`);
      this._emitChange();
      return { ok: true, deletedId: entryId, vaultGen: this.vaultGen, auditHead: this.auditHead, entries: this.entries };
    });
  }

  async generatePassword(length = 24) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      return this._callWorker('GEN_PASSWORD', { length }, ep, aep, false);
    });
  }

  async runHealthAudit() {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      const r = await this._callWorker('HEALTH_AUDIT', {}, ep, aep, false);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: health audit cancelled' };
      if (r.ok) {
        this.healthReport = { total: r.total, weak: r.weak, reused: r.reused, legacyTotp: r.legacy_totp };
        this.lastStatus = `Health audit: ${r.total} entries, ${r.weak} weak, ${r.reused} reused`;
        this._pushAudit('HEALTH', this.lastStatus);
        this._emitChange();
      }
      return r;
    });
  }

  async rotatePassphrase(oldPass, newPass, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      }
      // Upgrade to production Argon2id (19.5 MiB, t=2, p=1) on rotation by default!
      const targetProd = typeof opts.prodKdf === 'boolean' ? opts.prodKdf : true;
      const r = await this._callWorker('ROTATE_PASS', { oldPass, newPass, prodKdf: targetProd }, ep, aep, true);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: rotation cancelled' };
      if (!r.ok) {
        const em = String(r.error || '');
        this.lastStatus = em; this._pushAudit('DENIED', `Passphrase rotation failed: ${em}`);
        if (!em.startsWith('ERR_AUTH:') && !em.startsWith('ERR_ARG:') && !em.startsWith('ERR_POLICY:')) {
          await this.onLockFence();
        } else {
          this._emitChange();
        }
        return r;
      }
      if (typeof r.prod_kdf === 'boolean') this.prodKdf = r.prod_kdf;
      const per = await this._persistAB(r.vault_hex, r.anchor_sha256, Number(r.vault_gen));
      if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); await this.onLockFence(); return per; }
      const sc = await this._scrubInactiveSlot(r.vault_hex);
      if (!sc.ok) {
        this.storeUncertain = true;
        this.lastStatus = `Rotation committed (gen=${this.vaultGen}) but stale-slot scrub failed: ${sc.error}`;
        this._pushAudit('ALERT', this.lastStatus);
        this._emitChange();
        return { ok: false, error: this.lastStatus, vaultGen: this.vaultGen };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: locked during rotate persist' };
      this._setAuditHead(r.audit_head);
      for (const l of this.leases) l.active = false;
      this.consentModal = null;
      this.clearReveals();
      this.lastStatus = `Master passphrase rotated (prod Argon2id, stale slot scrubbed, gen=${this.vaultGen})`;
      this._pushAudit('ROTATED', `Master VMK rotated, stale slot scrubbed & capabilities revoked (gen=${this.vaultGen})`);
      this._emitChange();
      return { ok: true, vaultGen: this.vaultGen, prodKdf: this.prodKdf, auditHead: this.auditHead };
    });
  }

  async revealOrTotp(entryId, callerDom = 19, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
      let receiptId = Number.isInteger(opts.receiptId) ? opts.receiptId : 0;
      if (receiptId === 0 && !opts.skipReceipt && callerDom === 19) {
        const beg = await this._callWorker('BEGIN_CONSENT', { entryId, actMask: 16 }, ep, aep, false);
        if (!beg.ok) { this._pushAudit('DENIED', `Reveal consent blocked (entry #${entryId}): ${beg.error}`); this._emitChange(); return beg; }
        const rc = await this._callWorker('ISSUE_REVEAL_RECEIPT', {
          entryId, consentId: beg.consent_id, consentToken: beg.consent_token,
        }, ep, aep, false);
        if (!rc.ok) return rc;
        receiptId = rc.receipt_id;
      }
      const r = await this._callWorker('REVEAL_OR_TOTP', { callerDom, entryId, receiptId }, ep, aep, false);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: reveal cancelled' };
      if (r.ok && callerDom === 19) {
        this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
        const ttlMs = Math.max(1000, Math.min(30, Number(r.totp_rem_sec || 30)) * 1000);
        if (this._revealTimers.has(entryId)) clearTimeout(this._revealTimers.get(entryId));
        this._revealTimers.set(entryId, setTimeout(() => {
          this._revealTimers.delete(entryId); this.revealedMap.delete(entryId); this._emitChange();
        }, ttlMs));
        this._pushAudit('REVEALED', `Single-use receipt #${receiptId} burned -> entry #${entryId} (auto-clears <= 30s)`);
      } else if (r.ok && callerDom !== 19) {
        this._pushAudit('ALERT', `Unexpected reveal for non-UI caller dom=${callerDom}`);
        this._emitChange();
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
      this.lastStatus = 'ERR_PERM: CAT-OS credentials can never be delegated to agents';
      this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    const cdUntil = this.agentCooldownUntil.get(13) || 0;
    if (!this.testHarness && monoNowMs() < cdUntil) {
      const rem = Math.ceil((cdUntil - monoNowMs()) / 1000);
      this.lastStatus = `ERR_COOLDOWN: agent dom=13 cooldown active (${rem}s remaining)`;
      this._emitChange();
      return { ok: false, error: this.lastStatus };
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
    if (this.locked || this.storeUncertain) {
      this.consentModal = null;
      return { ok: false, error: 'ERR_STATE: vault locked or uncertain' };
    }
    const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    if (decision === 1 && ((scopeTier !== 1 && scopeTier !== 2) || (m.passkeyOnlyOnce && scopeTier !== 1))) {
      return { ok: false, error: 'ERR_ARG: invalid scopeTier for credential mode' };
    }
    const elapsed = (this.testHarness && opts.forceElapsedMs !== undefined) ? Number(opts.forceElapsedMs) : (monoNowMs() - m.openedMonoMs);
    if (decision === 1 && elapsed < ARM_DELAY_MS) {
      this._pushAudit('DENIED', `Pre-400ms click blocked (${Math.round(elapsed)}ms < 400ms anti-clickjacking)`);
      this.lastStatus = `Blocked: wait 400 ms arming delay (${Math.round(elapsed)} ms)`;
      this._emitChange();
      return { ok: false, error: 'ERR_ARMING: 400 ms anti-clickjacking delay active' };
    }
    this.consentModal = null;
    if (decision !== 1) {
      this.agentCooldownUntil.set(m.agentDom, monoNowMs() + 10000);
      this._pushAudit('DENIED', `User denied blind delegation for ${m.agentName} -> ${m.entry.target} (10s cooldown armed)`);
      this.lastStatus = 'Delegation denied (10s agent cooldown armed)';
      this._emitChange();
      return { ok: false, error: 'ERR_DENIED: user denied blind delegation' };
    }
    const ep = this.lockEpoch, aep = this.authEpoch;
    const beg = m._consentPromise ? await m._consentPromise : null;
    if (!beg?.ok || this.lockEpoch !== ep || this.authEpoch !== aep) {
      this.lastStatus = beg?.error || 'ERR_REVOKED: Wasm consent challenge unavailable';
      this._pushAudit('DENIED', this.lastStatus); this._emitChange();
      return { ok: false, error: this.lastStatus };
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

  async executeBlindLease(leaseId, opts = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch, rgen = this.revokeGen;
    return this._enqueue(async () => {
      const l = this.leases.find((x) => x.id === leaseId);
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep ||
          this.revokeGen !== rgen || !l || !l.active || l.used >= l.maxUses) {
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
            await this.onLockFence();
            return { ok: false, error: this.lastStatus };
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
    let okWasm = true;
    let fenced = false;
    if (!this.locked && this.loaded) {
      const r = await this._enqueue(async () => {
        if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) {
          return { ok: false, fenced: true, error: 'ERR_REVOKED' };
        }
        return this._callWorker('REVOKE_LEASE', { leaseId }, ep, aep, false);
      });
      fenced = Boolean(r?.fenced || this.locked || this.lockEpoch !== ep || this.authEpoch !== aep);
      okWasm = Boolean(r && r.ok);
    }
    if (fenced) {
      // Lock fence already destroyed the worker and wiped all leases; do NOT brick storeUncertain!
      return { ok: true, fenced: true };
    }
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

  async ensureV2Loaded() {
    const spec = this.manifest?.vaultd_v2;
    if (!spec || spec.file !== 'vaultd_v2.wasm' || !HEX64_RE.test(spec.cid || '')) {
      throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd_v2 SHA-256 pin');
    }
    const wantCid = spec.cid;
    if (this.v2WasmBytes && this.v2WasmModule && this.v2VerifiedCid === wantCid) {
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength, wasmBytes: this.v2WasmBytes, wasmModule: this.v2WasmModule };
    }
    if (this._v2LoadingPromise) {
      await this._v2LoadingPromise;
      if (!this.v2WasmBytes || !this.v2WasmModule || this.v2VerifiedCid !== wantCid || this.manifest?.vaultd_v2?.cid !== wantCid) {
        throw new Error('ERR_REVOKED: vaultd_v2 manifest changed during load');
      }
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength, wasmBytes: this.v2WasmBytes, wasmModule: this.v2WasmModule };
    }
    this._v2LoadingPromise = (async () => {
      this.v2FetchCount++;
      const resp = await this.fetchFn('./vaultd_v2.wasm');
      if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd_v2.wasm fetch failed (${resp?.status || 0})`);
      const buf = new Uint8Array(await resp.arrayBuffer());
      const gotCid = await sha256HexBrowser(buf);
      if (gotCid !== wantCid) throw new Error(`ERR_CORRUPT: vaultd_v2.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${wantCid.slice(0, 12)})`);
      const mod = await WebAssembly.compile(buf);
      if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_POLICY: vaultd_v2.wasm must have 0 imports');
      if (this.manifest?.vaultd_v2?.cid !== wantCid) throw new Error('ERR_REVOKED: vaultd_v2 manifest changed during compile');
      this.v2WasmBytes = buf; this.v2WasmModule = mod; this.v2VerifiedCid = gotCid;
    })();
    try {
      await this._v2LoadingPromise;
      if (!this.v2WasmBytes || !this.v2WasmModule || this.v2VerifiedCid !== wantCid) {
        throw new Error('ERR_REVOKED: vaultd_v2 invalidated after load');
      }
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength, wasmBytes: this.v2WasmBytes, wasmModule: this.v2WasmModule };
    } finally { this._v2LoadingPromise = null; }
  }

  async ensurePqLoaded() {
    const spec = this.manifest?.vaultd_pq;
    if (!spec || spec.file !== 'vaultd_pq.wasm' || !HEX64_RE.test(spec.cid || '')) {
      throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd_pq SHA-256 pin');
    }
    const wantCid = spec.cid;
    if (this.pqWasmBytes && this.pqWasmModule && this.pqVerifiedCid === wantCid) {
      return { ok: true, cid: this.pqVerifiedCid, bytes: this.pqWasmBytes.byteLength, wasmBytes: this.pqWasmBytes, wasmModule: this.pqWasmModule };
    }
    if (this._pqLoadingPromise) {
      await this._pqLoadingPromise;
      if (!this.pqWasmBytes || !this.pqWasmModule || this.pqVerifiedCid !== wantCid || this.manifest?.vaultd_pq?.cid !== wantCid) {
        throw new Error('ERR_REVOKED: vaultd_pq manifest changed during load');
      }
      return { ok: true, cid: this.pqVerifiedCid, bytes: this.pqWasmBytes.byteLength, wasmBytes: this.pqWasmBytes, wasmModule: this.pqWasmModule };
    }
    this._pqLoadingPromise = (async () => {
      this.pqFetchCount++;
      const resp = await this.fetchFn('./vaultd_pq.wasm');
      if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd_pq.wasm fetch failed (${resp?.status || 0})`);
      const buf = new Uint8Array(await resp.arrayBuffer());
      const gotCid = await sha256HexBrowser(buf);
      if (gotCid !== wantCid) throw new Error(`ERR_CORRUPT: vaultd_pq.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${wantCid.slice(0, 12)})`);
      const mod = await WebAssembly.compile(buf);
      if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_POLICY: vaultd_pq.wasm must have 0 imports');
      if (this.manifest?.vaultd_pq?.cid !== wantCid) throw new Error('ERR_REVOKED: vaultd_pq manifest changed during compile');
      this.pqWasmBytes = buf; this.pqWasmModule = mod; this.pqVerifiedCid = gotCid;
    })();
    try {
      await this._pqLoadingPromise;
      if (!this.pqWasmBytes || !this.pqWasmModule || this.pqVerifiedCid !== wantCid) {
        throw new Error('ERR_REVOKED: vaultd_pq invalidated after load');
      }
      return { ok: true, cid: this.pqVerifiedCid, bytes: this.pqWasmBytes.byteLength, wasmBytes: this.pqWasmBytes, wasmModule: this.pqWasmModule };
    } finally { this._pqLoadingPromise = null; }
  }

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

  async runV2Lab(demoKind, extra = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: unlock AlienKey first' };
      }
      const validKinds = ['rk1', 'hw_uv1', 'sync_relay', 'webauthn_ssh', 'pq_hybrid', 'import_user', 'backup_export'];
      if (!validKinds.includes(demoKind)) {
        const errMsg = `ERR_NOSYS: unknown v2 demo ${String(demoKind)}`;
        this.lastStatus = errMsg; this._emitChange();
        return { ok: false, error: errMsg };
      }
      const isPq = demoKind === 'pq_hybrid';
      let loadedMod;
      try { loadedMod = isPq ? await this.ensurePqLoaded() : await this.ensureV2Loaded(); }
      catch (err) {
        if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: lab cancelled by lock fence' };
        this.lastStatus = String(err?.message || err); this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_REVOKED: lab cancelled by lock fence' };
      }
      let r;
      if (this.port) {
        r = await this._postV2Op(isPq ? 'RUN_PQ_LAB' : 'RUN_V2_LAB', loadedMod, {
          demoKind, importFormat: extra.importFormat || '', importText: extra.importText || '',
          backupPass: extra.backupPass || '', sealMode: extra.sealMode || 'passphrase',
        }, ep, aep);
      } else if (this.inProc) {
        let seedHex = '';
        try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
        r = runInProcV2Lab(loadedMod.wasmModule, demoKind, seedHex, extra, false);
      } else {
        return { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: lab result discarded after lock fence' };
      if (r?.ok) {
        this.v2Results[demoKind] = r;
        if (demoKind === 'rk1' || (demoKind === 'backup_export' && r.rk1_kit)) this._armRk1Ttl();
        const modName = isPq ? 'vaultd_pq.wasm' : 'vaultd_v2.wasm';
        this._pushAudit(isPq ? 'PQ-LAB' : 'V2-LAB', `${demoKind} PASS (0-import ${modName})`);
        this.lastStatus = `AlienKey ${isPq ? 'v2.1 PQ' : 'v2'} Lab (${demoKind}): PASS`;
      } else {
        this.lastStatus = String(r?.error || 'ERR_STATE: lab failed');
      }
      this._emitChange();
      return r;
    });
  }

  // Track R3-2: Zero-plaintext Worker-internal live vault import (CSV/Bitwarden/1PUX/KeePass/otpauth/.aosvltbk1);
  // forces delegable=0, preserves TOTP & paths, single atomic OPFS A/B commit, bound strictly to (lockEpoch, authEpoch)!
  async importIntoLiveVault(format, textOrHex, backupKey = '') {
    const validFmts = ['csv', 'bitwarden', '1pux', 'keepass', 'otpauth', 'aosvltbk1'];
    if (!validFmts.includes(format)) return { ok: false, error: `ERR_ARG: unknown import format ${String(format)}` };
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: unlock AlienKey first' };
      }
      let loadedMod;
      try { loadedMod = await this.ensureV2Loaded(); }
      catch (err) { this.lastStatus = String(err?.message || err); this._emitChange(); return { ok: false, error: this.lastStatus }; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: import cancelled' };
      let r;
      if (this.port) {
        r = await this._postV2Op('IMPORT_INTO_LIVE_VAULT', loadedMod, {
          importFormat: format, importText: format === 'aosvltbk1' ? '' : textOrHex,
          backupHex: format === 'aosvltbk1' ? textOrHex : '', backupKey,
        }, ep, aep);
      } else if (this.inProc) {
        r = runInProcLiveImport(this.inProc, loadedMod.wasmModule, format, textOrHex, backupKey);
      } else {
        return { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: import discarded after lock fence' };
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
    });
  }

  // Track R3-2: Zero-plaintext Worker-internal LIVE vault backup export (prod Argon2id 19456 KiB OR real matching RK1!).
  async exportLiveBackup({ sealMode = 'passphrase', backupPass = '' } = {}) {
    const ep = this.lockEpoch, aep = this.authEpoch;
    return this._enqueue(async () => {
      if (this.locked || this.storeUncertain || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_STATE: unlock AlienKey first' };
      }
      let loadedMod;
      try { loadedMod = await this.ensureV2Loaded(); }
      catch (err) { this.lastStatus = String(err?.message || err); this._emitChange(); return { ok: false, error: this.lastStatus }; }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: export cancelled' };
      let r;
      if (this.port) {
        r = await this._postV2Op('EXPORT_LIVE_BACKUP', loadedMod, { sealMode, backupPass }, ep, aep);
      } else if (this.inProc) {
        r = runInProcLiveExport(this.inProc, loadedMod.wasmModule, sealMode, backupPass);
      } else {
        return { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: export discarded after lock fence' };
      if (r?.ok) {
        this.v2Results.backup_export = r;
        if (r.rk1_kit) this._armRk1Ttl();
        this._pushAudit('EXPORTED', `Live vault sealed as ${r.seal_mode} (${r.exported_count} entries, ${r.backup_bytes} B)`);
        this.lastStatus = `Exported ${r.exported_count} live entries (${r.kdf}, ${r.backup_bytes} B)`;
      } else {
        this.lastStatus = String(r?.error || 'ERR_STATE: live backup export failed');
      }
      this._emitChange();
      return r;
    });
  }

  async probeBrowserWebAuthn() {
    try {
      const pkc = globalThis.PublicKeyCredential;
      if (!pkc) { this.webAuthnStatus = 'PublicKeyCredential unavailable'; }
      else if (typeof pkc.isUserVerifyingPlatformAuthenticatorAvailable === 'function') {
        const avail = await pkc.isUserVerifyingPlatformAuthenticatorAvailable();
        this.webAuthnStatus = avail ? 'Platform Authenticator READY (Touch ID / Face ID)' : 'WebAuthn API available (no platform UV)';
      } else {
        this.webAuthnStatus = 'WebAuthn API present';
      }
    } catch (_) {
      this.webAuthnStatus = 'WebAuthn API restricted';
    }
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
    if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) {
      return { ok: false, blocked: false, error: 'ERR_REVOKED: lock fence' };
    }
    const blocked = Boolean(r && r.ok === false);
    this._pushAudit(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${r?.error || 'unexpected allow'}`);
    this.lastStatus = `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${r?.error || ''}`;
    this._emitChange();
    return { ok: true, blocked, error: r?.error || '' };
  }

  async onLockFence() {
    // Synchronously advance fence, detach worker/port, clear secrets & wipe DOM BEFORE awaiting wipe!
    this.lockEpoch++; this.unlockAttemptGen++; this.revokeGen++;
    this.locked = true; this.wipeAcked = false; this.entries = []; this.healthReport = null; this.auditHead = '';
    if (this.storageBackend !== 'memory') { this.vaultHex = ''; this.anchorSha256 = ''; }
    this._clearRevealTimers(); this.revealedMap.clear(); this.consentModal = null;
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null, webauthn_ssh: null, pq_hybrid: null, import_user: null, backup_export: null };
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
          const settle = (ok) => { if (done) return; done = true; clearTimeout(timer); try { wRef.terminate(); } catch (_) {} resolve(ok); };
          const timer = setTimeout(() => settle(false), 50);
          pRef.onmessage = (ev) => { if (ev?.data?.op === 'WIPE_AND_ACK') settle(Boolean(ev.data.acked)); };
          try { pRef.postMessage({ reqId: this.reqSeq++, op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch }); }
          catch (_) { settle(false); }
        });
      } else {
        acked = true;
      }
      // Drain any in-flight OPFS write BEFORE releasing exclusive owner Web Lock!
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

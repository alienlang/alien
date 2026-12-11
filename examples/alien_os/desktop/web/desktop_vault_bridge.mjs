// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded Stateful AlienKey Vault Bridge
// (`dom = 18 vaultd` Worker + `dom = 19 alien-key` Sovereign Violet UI + TCB Blind Consent Modal).
// Split modularly with `desktop_vault_runtime.mjs` (in-proc Wasm fallback & CSPRNG) and
// `desktop_vault_ui.mjs` (CSP-clean DOM panel) to keep every ES module lean (<= 500 LOC).

import { sha256HexBrowser } from './desktop_media_bridge.mjs';
import {
  ARM_DELAY_MS, HEX64_RE, STORAGE_KEY_ANCHOR, STORAGE_KEY_SLOT0, STORAGE_KEY_SLOT1,
  createInProcVaultExec, hexToBytes, monoNowMs, randomHex, runInProcV2Lab,
} from './desktop_vault_runtime.mjs';

export { mountAlienKeyPanel } from './desktop_vault_ui.mjs';

export class AlienVaultBridge {
  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u));
    this.testHarness = Boolean(opts.testHarness);
    this.bootId = Number(opts.bootId || 1);
    this.workerInc = 0;
    this.authEpoch = 1;
    this.lockEpoch = 1;
    this.unlockAttemptGen = 0;
    this.reqSeq = 1;
    this.fetchCount = 0;
    this.loaded = false;
    this._loadingPromise = null;
    this._opQueue = Promise.resolve();
    this.verifiedCid = '';
    this.wasmBytesLen = 0;
    this.wasmBytes = null;
    this.wasmModule = null;
    this.v2WasmBytes = null;
    this.v2WasmModule = null;
    this.v2VerifiedCid = '';
    this.v2FetchCount = 0;
    this._v2LoadingPromise = null;
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null, pq_hybrid: null, import_user: null, backup_export: null };
    this.storageBackend = 'memory';
    this.webAuthnStatus = 'unprobed';
    this.worker = null;
    this.port = null;
    this.inProc = null;
    this.pending = new Map();
    this.ownerLockRelease = null;
    this.ownerLockHeld = false;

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

  setManifest(m) { if (m && typeof m === 'object') this.manifest = m; }

  setAuthEpoch(ep) {
    const n = Number(ep);
    if (Number.isFinite(n) && n > 0 && n !== this.authEpoch) {
      this.authEpoch = n;
      if (!this.locked) this.onLockFence();
    }
  }

  getRedactedSnapshot() {
    return Object.freeze({
      locked: this.locked, wipeAcked: this.wipeAcked, loaded: this.loaded,
      fetchCount: this.fetchCount, v2FetchCount: this.v2FetchCount,
      verifiedCid: this.verifiedCid, v2VerifiedCid: this.v2VerifiedCid,
      vaultGen: this.vaultGen, entryCount: this.entries.length,
      activeLeases: this.leases.filter((l) => l.active).length, lastStatus: this.lastStatus,
    });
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
  }

  clearReveals() {
    this._clearRevealTimers();
    if (this.revealedMap.size > 0) { this.revealedMap.clear(); this._emitChange(); }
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
      let rawAnc = '';
      let getSlot = async (s) => globalThis.localStorage?.getItem(s === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1) || '';
      const opfs = await this._getOpfsRoot();
      if (opfs) {
        try {
          const ah = await opfs.getFileHandle('alienkey_anchor_v2.json');
          rawAnc = await (await ah.getFile()).text();
          this.storageBackend = 'OPFS';
          getSlot = async (s) => {
            const sh = await opfs.getFileHandle(s === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex');
            return await (await sh.getFile()).text();
          };
        } catch (_) { rawAnc = ''; }
      }
      if (!rawAnc) {
        rawAnc = globalThis.localStorage?.getItem(STORAGE_KEY_ANCHOR) || '';
        if (rawAnc) this.storageBackend = 'localStorage';
      }
      if (!rawAnc) return { ok: true, empty: true };
      const anc = JSON.parse(rawAnc);
      if (!anc || !HEX64_RE.test(anc.anchorSha256 || '') || !(anc.slot === 0 || anc.slot === 1)) {
        return { ok: false, error: 'ERR_CORRUPT: malformed persisted A/B anchor' };
      }
      const hex = await getSlot(anc.slot);
      const bytes = hexToBytes(hex);
      if (!bytes) return { ok: false, error: 'ERR_CORRUPT: missing active A/B slot bytes' };
      if ((await sha256HexBrowser(bytes)) !== anc.anchorSha256) {
        return { ok: false, error: 'ERR_CORRUPT: active A/B slot SHA-256 mismatch against anchor' };
      }
      if (Number(anc.vaultGen || 0) < this.vaultGen) return { ok: false, error: 'ERR_ROLLBACK: persisted vault_gen regressed' };
      this.activeSlot = anc.slot;
      this.vaultGen = Number(anc.vaultGen || 1);
      this.anchorSha256 = anc.anchorSha256;
      this.vaultHex = hex;
      this.prodKdf = Boolean(anc.prodKdf);
      return { ok: true, empty: false };
    } catch (err) {
      return { ok: false, error: `ERR_IO: A/B load failed (${String(err?.message || err)})` };
    }
  }

  _persistAB(newHex, newAnchorSha, newGen) {
    const nextSlot = 1 - (this.activeSlot & 1);
    const slotKey = nextSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1;
    const ancJson = JSON.stringify({ slot: nextSlot, vaultGen: newGen, anchorSha256: newAnchorSha, prodKdf: this.prodKdf });
    try {
      if (globalThis.localStorage) {
        globalThis.localStorage.setItem(slotKey, newHex);
        globalThis.localStorage.setItem(STORAGE_KEY_ANCHOR, ancJson);
        if (this.storageBackend === 'memory') this.storageBackend = 'localStorage';
      }
      this._getOpfsRoot().then(async (opfs) => {
        if (!opfs) return;
        try {
          const sf = await opfs.getFileHandle(nextSlot === 0 ? 'alienkey_slot0_v2.hex' : 'alienkey_slot1_v2.hex', { create: true });
          const sw = await sf.createWritable(); await sw.write(newHex); await sw.close();
          const af = await opfs.getFileHandle('alienkey_anchor_v2.json', { create: true });
          const aw = await af.createWritable(); await aw.write(ancJson); await aw.close();
          this.storageBackend = 'OPFS';
        } catch (_) {}
      }).catch(() => {});
      this.activeSlot = nextSlot; this.vaultHex = newHex; this.anchorSha256 = newAnchorSha; this.vaultGen = newGen;
      return { ok: true };
    } catch (err) {
      this.storeUncertain = true;
      return { ok: false, error: `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${String(err?.message || err)})` };
    }
  }

  async _acquireOwnerWebLock() {
    if (this.ownerLockHeld) return true;
    const hasLocks = Boolean(globalThis.navigator?.locks && typeof globalThis.navigator.locks.request === 'function');
    if (!hasLocks) {
      if (typeof window === 'undefined') { this.ownerLockHeld = true; return true; }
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
    if (this.loaded && (this.port || this.inProc)) {
      if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired');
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
        } else {
          this.inProc = createInProcVaultExec(this.wasmModule);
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
        const timer = setTimeout(() => reject(new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        w.onerror = (ev) => { clearTimeout(timer); reject(new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`)); };
        this.port.onmessage = (ev) => {
          const d = ev.data;
          if (d?.type === 'INIT_OK') { clearTimeout(timer); this.port.onmessage = (pev) => this._onWorkerReply(pev.data); resolve(); }
          else if (d?.type === 'INIT_ERR') { clearTimeout(timer); reject(new Error(d.error || 'ERR_STATE: vault_broker init failed')); }
        };
        const copyBytes = this.wasmBytes.slice();
        w.postMessage({
          type: 'INIT_VAULT_WORKER', port: ch.port2, wasmBytes: copyBytes,
          bootId: this.bootId, workerInc: this.workerInc, authEpoch: this.authEpoch, lockEpoch: expectedLockEpoch,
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
    p.resolve(msg);
  }

  async _callWorker(op, fields = {}, capLock = this.lockEpoch, capAuth = this.authEpoch) {
    try { await this.ensureLoaded(capLock); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    if (this.lockEpoch !== capLock || this.authEpoch !== capAuth) return { ok: false, error: 'ERR_REVOKED: epoch changed before dispatch' };
    let seedHex = '';
    if (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' || op === 'BLIND_EXEC' || op === 'RUN_V2_LAB') {
      try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    }
    const reqId = this.reqSeq++;
    const payload = { reqId, op, bootId: this.bootId, workerInc: this.workerInc, authEpoch: capAuth, lockEpoch: capLock, seedHex, prodKdf: this.prodKdf, ...fields };
    if (this.inProc) return this.inProc.run(payload);
    return new Promise((resolve) => {
      const timer = setTimeout(() => { this.pending.delete(reqId); resolve({ ok: false, error: 'ERR_TIMEOUT: vault_broker timed out' }); }, 15000);
      this.pending.set(reqId, { resolve: (r) => { clearTimeout(timer); resolve(r); } });
      try { this.port.postMessage(payload); }
      catch (err) { clearTimeout(timer); this.pending.delete(reqId); resolve({ ok: false, error: `ERR_IO: ${String(err?.message || err)}` }); }
    });
  }

  async unlockVault(passphrase, opts = {}) {
    return this._enqueue(async () => {
      const pass = String(passphrase || '');
      if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' };
      if (this.storeUncertain) return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (reconciliation required)' };
      const ep = this.lockEpoch, aep = this.authEpoch, ugen = ++this.unlockAttemptGen;
      if (typeof opts.prodKdf === 'boolean') this.prodKdf = opts.prodKdf;
      try { await this.ensureLoaded(ep); } catch (err) {
        this.lastStatus = String(err?.message || err); this._pushAudit('DENIED', this.lastStatus); this._emitChange(); return { ok: false, error: this.lastStatus };
      }
      if (!opts.freshDemo && !this.vaultHex) {
        const loaded = await this._loadVerifiedAB();
        if (!loaded.ok) { this.lastStatus = loaded.error; this._pushAudit('DENIED', loaded.error); this._emitChange(); return { ok: false, error: loaded.error }; }
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) return { ok: false, error: 'ERR_REVOKED: unlock cancelled' };
      let res;
      if (!this.vaultHex || opts.freshDemo) {
        res = await this._callWorker('INIT_DEMO', { pass, prodKdf: this.prodKdf }, ep, aep);
        if (res.ok && this.lockEpoch === ep && this.authEpoch === aep && this.unlockAttemptGen === ugen) {
          const per = this._persistAB(res.vault_hex, res.anchor_sha256, Number(res.vault_gen || 1));
          if (!per.ok) return per;
        }
      } else {
        res = await this._callWorker('UNLOCK_LIST', { vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf: this.prodKdf }, ep, aep);
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence'); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: late unlock rejected after lock fence' };
      }
      if (!res.ok) { this._pushAudit('DENIED', `Unlock failed: ${res.error}`); this.lastStatus = res.error; this._emitChange(); return res; }
      this.locked = false; this.wipeAcked = true;
      this.entries = Array.isArray(res.entries) ? res.entries : [];
      this.selectedId = this.entries[0]?.id || 0;
      this.clearReveals(); this.leases = [];
      this.lastStatus = `Unlocked (AOSVLT1 gen=${res.vault_gen}, ${this.entries.length} entries; VMK sealed in vaultd.wasm)`;
      this._pushAudit('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'demo KDF'}; 0 main-thread secrets)`);
      this._emitChange();
      return { ok: true, entries: this.entries, vaultGen: this.vaultGen, anchorSha256: this.anchorSha256 };
    });
  }

  async revealOrTotp(entryId, callerDom = 19, opts = {}) {
    return this._enqueue(async () => {
      if (this.locked) return { ok: false, error: 'ERR_STATE: vault locked' };
      const ep = this.lockEpoch, aep = this.authEpoch;
      let receiptId = Number.isInteger(opts.receiptId) ? opts.receiptId : 0;
      if (receiptId === 0 && !opts.skipReceipt) {
        const rc = await this._callWorker('ISSUE_REVEAL_RECEIPT', { entryId }, ep, aep);
        if (!rc.ok) return rc;
        receiptId = rc.receipt_id;
      }
      const r = await this._callWorker('REVEAL_OR_TOTP', { callerDom, entryId, receiptId }, ep, aep);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: reveal cancelled' };
      if (r.ok && callerDom === 19) {
        this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
        const ttlMs = Math.max(1000, Math.min(30, Number(r.totp_rem_sec || 30)) * 1000);
        if (this._revealTimers.has(entryId)) clearTimeout(this._revealTimers.get(entryId));
        this._revealTimers.set(entryId, setTimeout(() => {
          this._revealTimers.delete(entryId); this.revealedMap.delete(entryId); this._emitChange();
        }, ttlMs));
        this._pushAudit('REVEALED', `Single-use receipt #${receiptId} burned -> entry #${entryId} (auto-clears <= 30s)`);
      } else {
        this._pushAudit('DENIED', `Reveal blocked (dom=${callerDom}, entry #${entryId}): ${r.error}`);
      }
      this._emitChange();
      return r;
    });
  }

  openBlindConsent(entryId) {
    if (this.locked) return { ok: false, error: 'ERR_STATE: vault locked' };
    const e = this.entries.find((x) => x.id === entryId);
    if (!e) return { ok: false, error: 'ERR_NOENT: entry not found' };
    if (e.cat === 1 || !e.delegable) {
      this._pushAudit('DENIED', `CAT-OS / non-delegable blocked for entry #${entryId} (Root 9)`);
      this.lastStatus = 'ERR_PERM: CAT-OS credentials can never be delegated to agents';
      this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    const mode = e.kind === 9 ? 2 : e.kind === 10 ? 3 : e.kind === 11 ? 4 : e.cat === 2 ? 5 : 1;
    this.consentModal = { entry: e, agentDom: 13, agentName: 'alien-ai (dom=13)', mode, passkeyOnlyOnce: mode === 2, openedMonoMs: monoNowMs(), armed: false };
    this._emitChange();
    return { ok: true, modal: this.consentModal };
  }

  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    const elapsed = (this.testHarness && opts.forceElapsedMs !== undefined) ? Number(opts.forceElapsedMs) : (monoNowMs() - m.openedMonoMs);
    if (decision === 1 && elapsed < ARM_DELAY_MS) {
      this._pushAudit('DENIED', `Pre-400ms click blocked (${Math.round(elapsed)}ms < 400ms anti-clickjacking)`);
      this.lastStatus = `Blocked: wait 400 ms arming delay (${Math.round(elapsed)} ms)`;
      this._emitChange();
      return { ok: false, error: 'ERR_ARMING: 400 ms anti-clickjacking delay active' };
    }
    this.consentModal = null;
    if (decision !== 1) {
      this._pushAudit('DENIED', `User denied blind delegation for ${m.agentName} -> ${m.entry.target}`);
      this.lastStatus = 'Delegation denied (10s agent cooldown armed)';
      this._emitChange();
      return { ok: false, error: 'ERR_DENIED: user denied blind delegation' };
    }
    const ep = this.lockEpoch, aep = this.authEpoch;
    const mintRes = await this._enqueue(() => this._callWorker('MINT_LEASE', { agentDom: m.agentDom, entryId: m.entry.id, authMode: m.mode, scopeTier }, ep, aep));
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
    const execRes = await this.executeBlindLease(lease.id, { topFrame: 1 });
    this._emitChange();
    return { ok: execRes.ok, lease, exec: execRes };
  }

  async executeBlindLease(leaseId, opts = {}) {
    return this._enqueue(async () => {
      const l = this.leases.find((x) => x.id === leaseId);
      if (this.locked || this.storeUncertain || !l || !l.active || l.used >= l.maxUses) {
        this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or exhausted`); this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: lease inactive or expired' };
      }
      const ep = this.lockEpoch, aep = this.authEpoch;
      let chalHex = '';
      if (l.mode === 2) {
        try { chalHex = typeof opts.chalHex === 'string' && opts.chalHex.length >= 32 ? opts.chalHex : randomHex(32); }
        catch (err) { return { ok: false, error: String(err?.message || err) }; }
      }
      const r = await this._callWorker('BLIND_EXEC', {
        leaseId: l.id, agentDom: l.agentDom, entryId: l.entryId, authMode: l.mode, topFrame: opts.topFrame ?? 1, chalHex,
      }, ep, aep);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) return { ok: false, error: 'ERR_REVOKED: blind exec cancelled' };
      if (r.ok) {
        l.used++;
        if (l.used >= l.maxUses) l.active = false;
        if (r.vault_hex && r.anchor_sha256) {
          const per = this._persistAB(r.vault_hex, r.anchor_sha256, this.vaultGen + 1);
          if (!per.ok) { this.lastStatus = per.error; this._pushAudit('DENIED', per.error); this._emitChange(); return per; }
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
    for (const l of this.leases) { if (leaseId === 0 || l.id === leaseId) l.active = false; }
    if (!this.locked && this.loaded) {
      await this._enqueue(() => this._callWorker('REVOKE_LEASE', { leaseId }, this.lockEpoch, this.authEpoch));
    }
    this._pushAudit('REVOKED', leaseId === 0 ? 'KILL ALL LEASES executed inside vaultd.wasm' : `Lease #${leaseId} revoked inside vaultd.wasm`);
    this.lastStatus = leaseId === 0 ? 'All active leases revoked' : `Lease #${leaseId} revoked`;
    this._emitChange();
  }

  async ensureV2Loaded() {
    if (this.v2WasmBytes && this.v2WasmModule) {
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength };
    }
    if (this._v2LoadingPromise) {
      await this._v2LoadingPromise;
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength };
    }
    this._v2LoadingPromise = (async () => {
      const spec = this.manifest?.vaultd_v2;
      if (!spec || spec.file !== 'vaultd_v2.wasm' || !HEX64_RE.test(spec.cid || '')) {
        throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd_v2 SHA-256 pin');
      }
      this.v2FetchCount++;
      const resp = await this.fetchFn('./vaultd_v2.wasm');
      if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd_v2.wasm fetch failed (${resp?.status || 0})`);
      const buf = new Uint8Array(await resp.arrayBuffer());
      const gotCid = await sha256HexBrowser(buf);
      if (gotCid !== spec.cid) throw new Error(`ERR_CORRUPT: vaultd_v2.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${spec.cid.slice(0, 12)})`);
      const mod = await WebAssembly.compile(buf);
      if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('ERR_POLICY: vaultd_v2.wasm must have 0 imports');
      this.v2WasmBytes = buf; this.v2WasmModule = mod; this.v2VerifiedCid = gotCid;
    })();
    try {
      await this._v2LoadingPromise;
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength };
    } finally {
      this._v2LoadingPromise = null;
    }
  }

  async runV2Lab(demoKind, extra = {}) {
    return this._enqueue(async () => {
      if (this.locked) return { ok: false, error: 'ERR_STATE: unlock AlienKey first' };
      const validKinds = ['rk1', 'hw_uv1', 'sync_relay', 'pq_hybrid', 'import_user', 'backup_export'];
      if (!validKinds.includes(demoKind)) {
        const errMsg = `ERR_NOSYS: unknown v2 demo ${String(demoKind)}`;
        this.lastStatus = errMsg;
        this._emitChange();
        return { ok: false, error: errMsg };
      }
      const ep = this.lockEpoch, aep = this.authEpoch;
      try {
        await this.ensureV2Loaded();
      } catch (err) {
        if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) {
          return { ok: false, error: 'ERR_REVOKED: v2 lab cancelled by lock fence' };
        }
        this.lastStatus = String(err?.message || err);
        this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_REVOKED: v2 lab cancelled by lock fence' };
      }
      let seedHex = '';
      try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
      let r;
      if (this.port) {
        const copyV2 = this.v2WasmBytes.slice();
        const reqId = this.reqSeq++;
        r = await new Promise((resolve) => {
          const timer = setTimeout(() => { this.pending.delete(reqId); resolve({ ok: false, error: 'ERR_TIMEOUT: v2 lab timed out' }); }, 20000);
          this.pending.set(reqId, { resolve: (d) => { clearTimeout(timer); resolve(d); } });
          try {
            this.port.postMessage({
              reqId, op: 'RUN_V2_LAB', bootId: this.bootId, workerInc: this.workerInc,
              authEpoch: aep, lockEpoch: ep, demoKind, seedHex, v2WasmBytes: copyV2,
              importFormat: extra.importFormat || '', importText: extra.importText || '', backupPass: extra.backupPass || '',
            }, [copyV2.buffer]);
          } catch (err) {
            clearTimeout(timer);
            this.pending.delete(reqId);
            resolve({ ok: false, error: `ERR_IO: worker postMessage failed (${String(err?.message || err)})` });
          }
        });
      } else if (this.inProc) {
        r = runInProcV2Lab(this.v2WasmModule, demoKind, seedHex, extra);
      } else {
        return { ok: false, error: 'ERR_REVOKED: vault_broker worker unavailable' };
      }
      if (this.locked || this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_REVOKED: v2 lab result discarded after lock fence' };
      }
      if (r?.ok) {
        this.v2Results[demoKind] = r;
        this._pushAudit('V2-LAB', `${demoKind} PASS (0-import vaultd_v2.wasm)`);
        this.lastStatus = `AlienKey v2 Lab (${demoKind}): PASS`;
      } else {
        this.lastStatus = String(r?.error || 'ERR_STATE: v2 lab failed');
      }
      this._emitChange();
      return r;
    });
  }

  async probeBrowserWebAuthn() {
    try {
      const pkc = globalThis.PublicKeyCredential;
      if (!pkc) { this.webAuthnStatus = 'PublicKeyCredential unavailable (COSE UV=1 active)'; }
      else if (typeof pkc.isUserVerifyingPlatformAuthenticatorAvailable === 'function') {
        const avail = await pkc.isUserVerifyingPlatformAuthenticatorAvailable();
        this.webAuthnStatus = avail ? 'Platform UV READY (Touch ID / Face ID)' : 'WebAuthn API present (COSE UV=1 active)';
      } else {
        this.webAuthnStatus = 'WebAuthn API present';
      }
    } catch (_) {
      this.webAuthnStatus = 'WebAuthn restricted (COSE UV=1 active)';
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
    else if (probeId === 'forged-receipt') r = await this._enqueue(() => this._callWorker('REVEAL_OR_TOTP', { callerDom: 19, entryId: 3, receiptId: 999999 }, ep, aep));
    else if (probeId === 'unleased-blind') r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 999999, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1 }, ep, aep));
    else if (probeId === 'path2-wasm') r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 1, agentDom: 13, entryId: 5, authMode: 4, topFrame: 1 }, ep, aep));
    else return { ok: false, blocked: false, error: 'Unknown probe' };
    const blocked = Boolean(r && r.ok === false);
    this._pushAudit(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${r?.error || 'unexpected allow'}`);
    this.lastStatus = `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${r?.error || ''}`;
    this._emitChange();
    return { ok: true, blocked, error: r?.error || '' };
  }

  async onLockFence() {
    this.lockEpoch++; this.unlockAttemptGen++; this.locked = true; this.entries = [];
    this._clearRevealTimers(); this.revealedMap.clear(); this.consentModal = null;
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null, pq_hybrid: null, import_user: null, backup_export: null };
    for (const l of this.leases) l.active = false;
    for (const [, p] of this.pending) p.resolve({ ok: false, error: 'ERR_REVOKED: lock fence' });
    this.pending.clear();
    let acked = false;
    if (this.inProc) {
      const r = this.inProc.run({ op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch });
      acked = Boolean(r?.acked);
      this._terminateWorkerNow();
    } else if (this.worker && this.port) {
      const wRef = this.worker, pRef = this.port;
      acked = await new Promise((resolve) => {
        const reqId = this.reqSeq++;
        const settle = (ok) => { try { wRef.terminate(); } catch (_) {} if (this.worker === wRef) { this.worker = null; this.port = null; this.loaded = false; } resolve(ok); };
        const timer = setTimeout(() => { this.pending.delete(reqId); settle(false); }, 50);
        this.pending.set(reqId, { resolve: (r) => { clearTimeout(timer); settle(Boolean(r?.acked)); } });
        try { pRef.postMessage({ reqId, op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch }); }
        catch (_) { clearTimeout(timer); this.pending.delete(reqId); settle(false); }
      });
    } else {
      acked = true;
    }
    this._releaseOwnerWebLock();
    this.wipeAcked = acked;
    this.lastStatus = acked ? 'Vault locked - SecretSlots wiped' : 'Vault locked (forced stop)';
    this._pushAudit('LOCKED', this.lastStatus);
    this._emitChange();
    return { ok: true, wipeAcked: acked, lockEpoch: this.lockEpoch };
  }
}

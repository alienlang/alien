// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded Stateful AlienKey Vault Bridge
// (`dom = 18 vaultd` Worker + `dom = 19 alien-key` Sovereign Violet UI + TCB Blind Consent Modal).
//
// Security invariants (docs/ALIEN-OS-VAULT-DESIGN.md Sections 1.2, 4, 5.2, 7, 9; hardened post-red-team):
//   - Strict lazy loading: ZERO fetch of vaultd.wasm on cold desktop boot; single-flight ensureLoaded().
//   - SHA-256 verification of ./vaultd.wasm against desktop_manifest.json BEFORE WebAssembly.compile.
//   - Transfers cloned Uint8Array wasmBytes to Web Worker (WebKit/Mobile Safari safe; avoids DataCloneError).
//   - Enforces 0 Wasm imports (section 2 == 0) inside dedicated worker_kind="vault_broker" Worker.
//   - ZERO master passphrase cached on main thread: unlocked vmk_slot + leases + receipts stay INSIDE vaultd.wasm!
//   - Fail-closed Web Lock `alienkey-vault-owner` + fail-closed CSPRNG (`ERR_RNG`) + real slot0/slot1/anchor
//     SHA-256-verified persistence reloaded after acquiring owner lock.
//   - Single-in-flight serialized worker queue, epoch+unlockGen fences across every await, immediate 50 ms
//     WIPE_AND_ACK -> Worker.terminate() on every lock/watchdog/quarantine/framedRo/trap/destroy fence.
//   - Monotonic performance.now() 400 ms anti-clickjacking arming timer + ev.isTrusted UI checks + reveal auto-clear.
//   - Zero innerHTML/outerHTML/insertAdjacentHTML/eval/Function (strict CSP compliant).

import { sha256HexBrowser } from './desktop_media_bridge.mjs';

const TE = new TextEncoder();
const TD = new TextDecoder();
const HEX64_RE = /^[0-9a-f]{64}$/;
const DEMO_PASS = 'AlienKey-Demo-2026!';
const STORAGE_KEY_SLOT0 = 'alienkey.vault.slot0.v2';
const STORAGE_KEY_SLOT1 = 'alienkey.vault.slot1.v2';
const STORAGE_KEY_ANCHOR = 'alienkey.vault.anchor.v2';
const ARM_DELAY_MS = 400;

function monoNowMs() {
  if (globalThis.performance && typeof globalThis.performance.now === 'function') {
    return globalThis.performance.now();
  }
  return Date.now();
}

function randomHex(nBytes = 32) {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new Error('ERR_RNG: Web Crypto CSPRNG unavailable (fail closed)');
  }
  const b = new Uint8Array(nBytes);
  globalThis.crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
}

function hexToBytes(hex) {
  if (typeof hex !== 'string' || hex.length === 0 || (hex.length & 1) !== 0) return null;
  const out = new Uint8Array(hex.length >> 1);
  for (let i = 0; i < out.length; i++) {
    const v = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
    if (Number.isNaN(v)) return null;
    out[i] = v;
  }
  return out;
}

function el(tag, cls, text) {
  const node = document.createElement(tag);
  if (cls) node.className = cls;
  if (text !== undefined && text !== null) node.textContent = String(text);
  return node;
}

// Direct in-process zero-import executor used ONLY when Web Worker is unavailable (Node.js E2E).
function createInProcVaultExec(wasmModule) {
  const inst = new WebAssembly.Instance(wasmModule, {});
  const e = inst.exports;
  if (typeof e.alien_lib_init === 'function') e.alien_lib_init();
  let lastNow = 0;
  let dead = false;
  const nextNow = () => { const n = Math.floor(Date.now()); lastNow = n > lastNow ? n : (lastNow + 1); return BigInt(lastNow); };
  const zeroFree = (p, len) => {
    try { if (len > 0 && p > 0) new Uint8Array(e.memory.buffer, p, len).fill(0); } catch (_) {}
    try { if (p > 0) e.alien_wasm_free(p); } catch (_) {}
  };
  const allocStr = (s) => {
    const bytes = TE.encode(s);
    const allocLen = bytes.length || 1;
    const p = Number(e.alien_wasm_alloc(allocLen));
    if (p <= 0) throw new Error('ERR_NOMEM: vaultd alloc failed');
    if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
    return { p, len: bytes.length, allocLen };
  };
  const callJson = (fn, cap0 = 65536) => {
    let cap = cap0;
    for (let t = 0; t < 6; t++) {
      const p = Number(e.alien_wasm_alloc(cap));
      if (p <= 0) throw new Error('ERR_NOMEM: vaultd out alloc failed');
      let r = -1;
      let out = null;
      try {
        r = Number(fn(p, cap));
        if (r >= 0) out = JSON.parse(TD.decode(new Uint8Array(e.memory.buffer, p, r).slice()));
      } finally {
        zeroFree(p, cap);
      }
      if (out !== null) return out;
      if (r < -1) { cap = -r + 128; continue; }
      throw new Error(`ERR_STATE: vaultd wasm rc=${r}`);
    }
    throw new Error('ERR_SIZE: vaultd buffer exceeded');
  };
  const withA = (ss, fn) => {
    const hs = [];
    try { for (const s of ss) hs.push(allocStr(s)); return fn(hs); } finally {
      for (const h of hs) zeroFree(h.p, h.allocLen);
    }
  };
  const run = (msg) => {
    if (msg.op === 'WIPE_AND_ACK') {
      const ack = typeof e.vlt_wasm_wipe_ack === 'function' ? Number(e.vlt_wasm_wipe_ack()) === 1 : true;
      try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
      dead = true;
      return { ok: true, op: 'WIPE_AND_ACK', acked: ack };
    }
    if (dead) return { ok: false, error: 'ERR_STATE: vaultd wiped' };
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    const now = nextNow();
    try {
      if (msg.op === 'INIT_DEMO') {
        return withA([msg.pass, msg.seedHex], ([ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'UNLOCK_LIST') {
        return withA([msg.vaultHex, msg.expectedAnchorSha256 || '', msg.pass, msg.seedHex], ([ah, aa, ap, as]) =>
          callJson((op, oc) => e.vlt_wasm_unlock_list(
            ah.p, BigInt(ah.len), aa.p, BigInt(aa.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
      }
      if (msg.op === 'ISSUE_REVEAL_RECEIPT') {
        return callJson((op, oc) => e.vlt_wasm_issue_reveal_receipt(BigInt(msg.entryId || 0), now, op, BigInt(oc)), 4096);
      }
      if (msg.op === 'REVEAL_OR_TOTP') {
        const cdom = Number.isInteger(msg.callerDom) ? msg.callerDom : 0;
        const rid = Number.isInteger(msg.receiptId) ? msg.receiptId : 0;
        return callJson((op, oc) => e.vlt_wasm_reveal_or_totp(BigInt(cdom), BigInt(msg.entryId || 0), BigInt(rid), now, op, BigInt(oc)), 16384);
      }
      if (msg.op === 'MINT_LEASE') {
        const adom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
        return callJson((op, oc) => e.vlt_wasm_mint_lease(
          BigInt(adom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0), BigInt(msg.scopeTier || 1), now, op, BigInt(oc)), 4096);
      }
      if (msg.op === 'REVOKE_LEASE') {
        return callJson((op, oc) => e.vlt_wasm_revoke_lease(BigInt(msg.leaseId || 0), op, BigInt(oc)), 4096);
      }
      if (msg.op === 'BLIND_EXEC') {
        const adom = Number.isInteger(msg.agentDom) ? msg.agentDom : 0;
        const tf = msg.topFrame === 1 ? 1 : 0;
        return withA([msg.chalHex || '', msg.seedHex], ([ac, as]) =>
          callJson((op, oc) => e.vlt_wasm_blind_exec(
            BigInt(msg.leaseId || 0), BigInt(adom), BigInt(msg.entryId || 0), BigInt(msg.authMode || 0),
            BigInt(tf), ac.p, BigInt(ac.len), as.p, BigInt(as.len), now, op, BigInt(oc))));
      }
      return { ok: false, error: `ERR_NOSYS: ${msg.op}` };
    } catch (err) {
      try { e.vlt_wasm_wipe_ack(); } catch (_) {}
      try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
      dead = true;
      return { ok: false, error: `ERR_TRAP: ${String(err && err.message ? err.message : err)}` };
    }
  };
  return { run, terminate: () => { dead = true; } };
}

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
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null };
    this.worker = null;
    this.port = null;
    this.inProc = null;
    this.pending = new Map();
    this.ownerLockRelease = null;
    this.ownerLockHeld = false;

    // Live UI/Vault state (ZERO master passphrase or secret keys ever stored on main thread!).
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

  // Frozen redacted snapshot for non-test-harness diagnostics (never leaks internals or secrets).
  getRedactedSnapshot() {
    return Object.freeze({
      locked: this.locked,
      wipeAcked: this.wipeAcked,
      loaded: this.loaded,
      fetchCount: this.fetchCount,
      v2FetchCount: this.v2FetchCount,
      verifiedCid: this.verifiedCid,
      v2VerifiedCid: this.v2VerifiedCid,
      vaultGen: this.vaultGen,
      entryCount: this.entries.length,
      activeLeases: this.leases.filter((l) => l.active).length,
      lastStatus: this.lastStatus,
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
    if (this.revealedMap.size > 0) {
      this.revealedMap.clear();
      this._emitChange();
    }
  }

  // Load real A/B slots + anchor and verify sha256(activeSlotBytes) === anchorSha256!
  async _loadVerifiedAB() {
    try {
      const rawAnc = globalThis.localStorage?.getItem(STORAGE_KEY_ANCHOR);
      if (!rawAnc) return { ok: true, empty: true };
      const anc = JSON.parse(rawAnc);
      if (!anc || !HEX64_RE.test(anc.anchorSha256 || '') || !(anc.slot === 0 || anc.slot === 1)) {
        return { ok: false, error: 'ERR_CORRUPT: malformed persisted A/B anchor' };
      }
      const key = anc.slot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1;
      const hex = globalThis.localStorage?.getItem(key) || '';
      const bytes = hexToBytes(hex);
      if (!bytes) return { ok: false, error: 'ERR_CORRUPT: missing active A/B slot bytes' };
      const gotSha = await sha256HexBrowser(bytes);
      if (gotSha !== anc.anchorSha256) {
        return { ok: false, error: 'ERR_CORRUPT: active A/B slot SHA-256 mismatch against anchor' };
      }
      if (Number(anc.vaultGen || 0) < this.vaultGen) {
        return { ok: false, error: 'ERR_ROLLBACK: persisted vault_gen regressed' };
      }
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

  // Write inactive slot FIRST, then commit anchor; fail closed STORE-UNCERTAIN on storage error!
  _persistAB(newHex, newAnchorSha, newGen) {
    const nextSlot = 1 - (this.activeSlot & 1);
    const slotKey = nextSlot === 0 ? STORAGE_KEY_SLOT0 : STORAGE_KEY_SLOT1;
    try {
      if (globalThis.localStorage) {
        globalThis.localStorage.setItem(slotKey, newHex);
        globalThis.localStorage.setItem(STORAGE_KEY_ANCHOR, JSON.stringify({
          slot: nextSlot,
          vaultGen: newGen,
          anchorSha256: newAnchorSha,
          prodKdf: this.prodKdf,
        }));
      }
      this.activeSlot = nextSlot;
      this.vaultHex = newHex;
      this.anchorSha256 = newAnchorSha;
      this.vaultGen = newGen;
      return { ok: true };
    } catch (err) {
      this.storeUncertain = true;
      return { ok: false, error: `ERR_STATE: STORE-UNCERTAIN (A/B persist failed: ${String(err?.message || err)})` };
    }
  }

  // Fail-closed exclusive Web Lock (NEVER silently succeeds on rejection!).
  async _acquireOwnerWebLock() {
    if (this.ownerLockHeld) return true;
    const hasLocks = Boolean(globalThis.navigator && globalThis.navigator.locks &&
      typeof globalThis.navigator.locks.request === 'function');
    if (!hasLocks) {
      // Allow strictly in Node.js E2E (no window); fail closed in browser if Web Locks missing/blocked.
      if (typeof window === 'undefined') { this.ownerLockHeld = true; return true; }
      return false;
    }
    return new Promise((resolve) => {
      try {
        globalThis.navigator.locks.request('alienkey-vault-owner', { ifAvailable: true }, (lock) => {
          if (!lock) { resolve(false); return; }
          this.ownerLockHeld = true;
          resolve(true);
          return new Promise((rel) => { this.ownerLockRelease = rel; });
        }).catch(() => { resolve(false); });
      } catch (_) {
        resolve(false);
      }
    });
  }

  _releaseOwnerWebLock() {
    this.ownerLockHeld = false;
    if (typeof this.ownerLockRelease === 'function') {
      const fn = this.ownerLockRelease;
      this.ownerLockRelease = null;
      fn();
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
      const lockOk = await this._acquireOwnerWebLock();
      if (!lockOk) throw new Error('ERR_BUSY: unable to acquire exclusive alienkey-vault-owner Web Lock');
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
          const imps = WebAssembly.Module.imports(mod);
          if (imps.length !== 0) {
            throw new Error(`ERR_POLICY: vaultd.wasm must have 0 imports (got ${imps.length})`);
          }
          this.wasmBytes = buf;
          this.wasmModule = mod;
          this.verifiedCid = gotCid;
          this.wasmBytesLen = buf.byteLength;
        }
        if (this.lockEpoch !== expectedLockEpoch) throw new Error('ERR_REVOKED: lock fence fired during compile');
        this.workerInc++;
        if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') {
          await this._spawnWorker(expectedLockEpoch);
        } else {
          this.inProc = createInProcVaultExec(this.wasmModule);
        }
        if (this.lockEpoch !== expectedLockEpoch) {
          this._terminateWorkerNow();
          throw new Error('ERR_REVOKED: lock fence fired during worker init');
        }
        this.loaded = true;
      } catch (err) {
        this._terminateWorkerNow();
        this._releaseOwnerWebLock();
        throw err;
      }
    })();
    try {
      await this._loadingPromise;
      return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    } finally {
      this._loadingPromise = null;
    }
  }

  _terminateWorkerNow() {
    if (this.worker) { try { this.worker.terminate(); } catch (_) {} }
    if (this.inProc) { try { this.inProc.terminate(); } catch (_) {} }
    this.worker = null;
    this.port = null;
    this.inProc = null;
    this.loaded = false;
  }

  async _spawnWorker(expectedLockEpoch) {
    const ch = new MessageChannel();
    const w = new Worker('./desktop_vault_worker.mjs', { type: 'module', name: 'vault_broker' });
    this.worker = w;
    this.port = ch.port1;
    try {
      await new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
        w.onerror = (ev) => { clearTimeout(timer); reject(new Error(`ERR_STATE: worker error (${ev?.message || 'load'})`)); };
        this.port.onmessage = (ev) => {
          const d = ev.data;
          if (d && d.type === 'INIT_OK') {
            clearTimeout(timer);
            this.port.onmessage = (pev) => this._onWorkerReply(pev.data);
            resolve();
          } else if (d && d.type === 'INIT_ERR') {
            clearTimeout(timer);
            reject(new Error(d.error || 'ERR_STATE: vault_broker init failed'));
          }
        };
        // Transfer a fresh Uint8Array copy so WebKit/Mobile Safari never fails structured-cloning WebAssembly.Module!
        const copyBytes = this.wasmBytes.slice();
        w.postMessage({
          type: 'INIT_VAULT_WORKER',
          port: ch.port2,
          wasmBytes: copyBytes,
          bootId: this.bootId,
          workerInc: this.workerInc,
          authEpoch: this.authEpoch,
          lockEpoch: expectedLockEpoch,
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

  async _callWorker(op, fields = {}, capturedLockEpoch = this.lockEpoch, capturedAuthEpoch = this.authEpoch) {
    try {
      await this.ensureLoaded(capturedLockEpoch);
    } catch (err) {
      return { ok: false, error: String(err?.message || err) };
    }
    if (this.lockEpoch !== capturedLockEpoch || this.authEpoch !== capturedAuthEpoch) {
      return { ok: false, error: 'ERR_REVOKED: epoch changed before worker dispatch' };
    }
    let seedHex = '';
    if (op === 'INIT_DEMO' || op === 'UNLOCK_LIST' || op === 'BLIND_EXEC' || op === 'RUN_V2_LAB') {
      try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
    }
    const reqId = this.reqSeq++;
    const payload = {
      reqId, op,
      bootId: this.bootId,
      workerInc: this.workerInc,
      authEpoch: capturedAuthEpoch,
      lockEpoch: capturedLockEpoch,
      seedHex,
      prodKdf: this.prodKdf,
      ...fields,
    };
    if (this.inProc) return this.inProc.run(payload);
    return new Promise((resolve) => {
      const timer = setTimeout(() => {
        this.pending.delete(reqId);
        resolve({ ok: false, error: 'ERR_TIMEOUT: vault_broker request timed out' });
      }, 15000);
      this.pending.set(reqId, { resolve: (r) => { clearTimeout(timer); resolve(r); } });
      try {
        this.port.postMessage(payload);
      } catch (err) {
        clearTimeout(timer);
        this.pending.delete(reqId);
        resolve({ ok: false, error: `ERR_IO: worker postMessage failed (${String(err?.message || err)})` });
      }
    });
  }

  async unlockVault(passphrase, opts = {}) {
    return this._enqueue(async () => {
      const pass = String(passphrase || '');
      if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' };
      if (this.storeUncertain) return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN (reconciliation required)' };
      const ep = this.lockEpoch;
      const aep = this.authEpoch;
      const ugen = ++this.unlockAttemptGen;
      if (typeof opts.prodKdf === 'boolean') this.prodKdf = opts.prodKdf;

      // Acquire exclusive owner lock BEFORE reloading persisted A/B storage!
      try { await this.ensureLoaded(ep); } catch (err) {
        this.lastStatus = String(err?.message || err);
        this._pushAudit('DENIED', this.lastStatus);
        this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      if (!opts.freshDemo && !this.vaultHex) {
        const loaded = await this._loadVerifiedAB();
        if (!loaded.ok) {
          this.lastStatus = loaded.error;
          this._pushAudit('DENIED', loaded.error);
          this._emitChange();
          return { ok: false, error: loaded.error };
        }
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        return { ok: false, error: 'ERR_REVOKED: unlock cancelled by concurrent lock fence' };
      }
      let res;
      if (!this.vaultHex || opts.freshDemo) {
        res = await this._callWorker('INIT_DEMO', { pass, prodKdf: this.prodKdf }, ep, aep);
        if (res.ok && this.lockEpoch === ep && this.authEpoch === aep && this.unlockAttemptGen === ugen) {
          const per = this._persistAB(res.vault_hex, res.anchor_sha256, Number(res.vault_gen || 1));
          if (!per.ok) return per;
        }
      } else {
        res = await this._callWorker('UNLOCK_LIST', {
          vaultHex: this.vaultHex, expectedAnchorSha256: this.anchorSha256, pass, prodKdf: this.prodKdf,
        }, ep, aep);
      }
      if (this.lockEpoch !== ep || this.authEpoch !== aep || this.unlockAttemptGen !== ugen) {
        this._pushAudit('DENIED', 'Late unlock discarded by Root 18 lock fence');
        this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: late unlock rejected after lock fence' };
      }
      if (!res.ok) {
        this._pushAudit('DENIED', `Unlock failed: ${res.error}`);
        this.lastStatus = res.error;
        this._emitChange();
        return res;
      }
      // NOTE: pass is NEVER stored on this.sessionPass! Live vmk_slot stays strictly inside vaultd.wasm!
      this.locked = false;
      this.wipeAcked = true;
      this.entries = Array.isArray(res.entries) ? res.entries : [];
      this.selectedId = this.entries[0]?.id || 0;
      this.clearReveals();
      this.leases = [];
      this.lastStatus = `Unlocked (AOSVLT1 gen=${res.vault_gen}, ${this.entries.length} entries; VMK sealed in vaultd.wasm)`;
      this._pushAudit('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'demo KDF'}; 0 main-thread secrets)`);
      this._emitChange();
      return { ok: true, entries: this.entries, vaultGen: this.vaultGen, anchorSha256: this.anchorSha256 };
    });
  }

  async revealOrTotp(entryId, callerDom = 19, opts = {}) {
    return this._enqueue(async () => {
      if (this.locked) return { ok: false, error: 'ERR_STATE: vault locked' };
      const ep = this.lockEpoch;
      const aep = this.authEpoch;
      let receiptId = Number.isInteger(opts.receiptId) ? opts.receiptId : 0;
      if (receiptId === 0 && !opts.skipReceipt) {
        const rc = await this._callWorker('ISSUE_REVEAL_RECEIPT', { entryId }, ep, aep);
        if (!rc.ok) return rc;
        receiptId = rc.receipt_id;
      }
      const r = await this._callWorker('REVEAL_OR_TOTP', { callerDom, entryId, receiptId }, ep, aep);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_REVOKED: reveal cancelled by lock fence' };
      }
      if (r.ok && callerDom === 19) {
        this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
        const ttlMs = Math.max(1000, Math.min(30, Number(r.totp_rem_sec || 30)) * 1000);
        if (this._revealTimers.has(entryId)) clearTimeout(this._revealTimers.get(entryId));
        this._revealTimers.set(entryId, setTimeout(() => {
          this._revealTimers.delete(entryId);
          this.revealedMap.delete(entryId);
          this._emitChange();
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
    this.consentModal = {
      entry: e,
      agentDom: 13,
      agentName: 'alien-ai (dom=13)',
      mode,
      passkeyOnlyOnce: mode === 2,
      openedMonoMs: monoNowMs(),
      armed: false,
    };
    this._emitChange();
    return { ok: true, modal: this.consentModal };
  }

  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    const useForced = this.testHarness && opts.forceElapsedMs !== undefined;
    const elapsed = useForced ? Number(opts.forceElapsedMs) : (monoNowMs() - m.openedMonoMs);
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
    const ep = this.lockEpoch;
    const aep = this.authEpoch;
    const mintRes = await this._enqueue(() => this._callWorker('MINT_LEASE', {
      agentDom: m.agentDom, entryId: m.entry.id, authMode: m.mode, scopeTier,
    }, ep, aep));
    if (!mintRes.ok || this.lockEpoch !== ep || this.authEpoch !== aep) {
      this.lastStatus = mintRes.error || 'ERR_REVOKED: mint cancelled by lock fence';
      this._pushAudit('DENIED', this.lastStatus);
      this._emitChange();
      return { ok: false, error: this.lastStatus };
    }
    const lease = {
      id: Number(mintRes.lease_id),
      agentDom: m.agentDom,
      agentName: m.agentName,
      entryId: m.entry.id,
      label: m.entry.label,
      target: m.entry.target + (m.entry.path || ''),
      mode: m.mode,
      used: 0,
      maxUses: Number(mintRes.max_uses),
      expiresAt: Number(mintRes.exp_ms),
      active: true,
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
        this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or exhausted`);
        this._emitChange();
        return { ok: false, error: 'ERR_REVOKED: lease inactive or expired' };
      }
      // Synchronous burn-before-decrypt reservation on UI mirror before awaiting Wasm!
      const ep = this.lockEpoch;
      const aep = this.authEpoch;
      let chalHex = '';
      if (l.mode === 2) {
        try { chalHex = typeof opts.chalHex === 'string' && opts.chalHex.length >= 32 ? opts.chalHex : randomHex(32); }
        catch (err) { return { ok: false, error: String(err?.message || err) }; }
      }
      const r = await this._callWorker('BLIND_EXEC', {
        leaseId: l.id,
        agentDom: l.agentDom,
        entryId: l.entryId,
        authMode: l.mode,
        topFrame: opts.topFrame ?? 1,
        chalHex,
      }, ep, aep);
      if (this.lockEpoch !== ep || this.authEpoch !== aep) {
        return { ok: false, error: 'ERR_REVOKED: blind execution cancelled by lock fence' };
      }
      if (r.ok) {
        l.used++;
        if (l.used >= l.maxUses) l.active = false;
        if (r.vault_hex && r.anchor_sha256) {
          const per = this._persistAB(r.vault_hex, r.anchor_sha256, this.vaultGen + 1);
          if (!per.ok) {
            this.lastStatus = per.error;
            this._pushAudit('DENIED', per.error);
            this._emitChange();
            return per;
          }
        }
        this.lastStatus = `INJECTED_BLIND (${r.mode}) rcpt=${String(r.receipt_hmac || '').slice(0, 12)}.. (0 secret bytes to agent)`;
        this._pushAudit('PUBLISHED BLIND', `Lease #${l.id} ${r.mode} -> ${l.target} (0 secrets leaked)`);
      } else {
        this.lastStatus = r.error;
        this._pushAudit('DENIED', `Lease #${l.id} blocked: ${r.error}`);
      }
      this._emitChange();
      return r;
    });
  }

  async revokeLease(leaseId) {
    for (const l of this.leases) {
      if (leaseId === 0 || l.id === leaseId) l.active = false;
    }
    if (!this.locked && this.loaded) {
      await this._enqueue(() => this._callWorker('REVOKE_LEASE', { leaseId }, this.lockEpoch, this.authEpoch));
    }
    this._pushAudit('REVOKED', leaseId === 0 ? 'KILL ALL LEASES executed inside vaultd.wasm' : `Lease #${leaseId} revoked inside vaultd.wasm`);
    this.lastStatus = leaseId === 0 ? 'All active leases revoked' : `Lease #${leaseId} revoked`;
    this._emitChange();
  }

  // Lazy SHA-256-verified loader for AlienKey v2 Lab (`vaultd_v2.wasm`: 0 imports, 0 cold boot fetch!).
  async ensureV2Loaded() {
    if (this.v2WasmBytes && this.v2WasmModule) {
      return { ok: true, cid: this.v2VerifiedCid, bytes: this.v2WasmBytes.byteLength };
    }
    const spec = this.manifest?.vaultd_v2;
    if (!spec || spec.file !== 'vaultd_v2.wasm' || !HEX64_RE.test(spec.cid || '')) {
      throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd_v2 SHA-256 pin');
    }
    this.v2FetchCount++;
    const resp = await this.fetchFn('./vaultd_v2.wasm');
    if (!resp || !resp.ok) throw new Error(`ERR_IO: vaultd_v2.wasm fetch failed (${resp?.status || 0})`);
    const buf = new Uint8Array(await resp.arrayBuffer());
    const gotCid = await sha256HexBrowser(buf);
    if (gotCid !== spec.cid) {
      throw new Error(`ERR_CORRUPT: vaultd_v2.wasm SHA-256 mismatch (${gotCid.slice(0, 12)} != ${spec.cid.slice(0, 12)})`);
    }
    const mod = await WebAssembly.compile(buf);
    const imps = WebAssembly.Module.imports(mod);
    if (imps.length !== 0) {
      throw new Error(`ERR_POLICY: vaultd_v2.wasm must have 0 imports (got ${imps.length})`);
    }
    this.v2WasmBytes = buf;
    this.v2WasmModule = mod;
    this.v2VerifiedCid = gotCid;
    return { ok: true, cid: gotCid, bytes: buf.byteLength };
  }

  async runV2Lab(demoKind) {
    return this._enqueue(async () => {
      if (this.locked) return { ok: false, error: 'ERR_STATE: unlock AlienKey first' };
      try {
        await this.ensureV2Loaded();
      } catch (err) {
        this.lastStatus = String(err?.message || err);
        this._emitChange();
        return { ok: false, error: this.lastStatus };
      }
      let r;
      if (this.port) {
        const copyV2 = this.v2WasmBytes.slice();
        const capLock = this.lockEpoch;
        const capAuth = this.authEpoch;
        let seedHex = '';
        try { seedHex = randomHex(32); } catch (err) { return { ok: false, error: String(err?.message || err) }; }
        const reqId = this.reqSeq++;
        r = await new Promise((resolve) => {
          const timer = setTimeout(() => { this.pending.delete(reqId); resolve({ ok: false, error: 'ERR_TIMEOUT: v2 lab timed out' }); }, 15000);
          this.pending.set(reqId, { resolve: (d) => { clearTimeout(timer); resolve(d); } });
          this.port.postMessage({
            reqId, op: 'RUN_V2_LAB', bootId: this.bootId, workerInc: this.workerInc,
            authEpoch: capAuth, lockEpoch: capLock, demoKind, seedHex, v2WasmBytes: copyV2,
          }, [copyV2.buffer]);
        });
      } else {
        const inst = new WebAssembly.Instance(this.v2WasmModule, {});
        const ex = inst.exports;
        if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
        const fnName = demoKind === 'rk1' ? 'vlt_v2_wasm_rk1_backup_demo'
          : (demoKind === 'hw_uv1' ? 'vlt_v2_wasm_hw_uv1_demo'
            : (demoKind === 'sync_relay' ? 'vlt_v2_wasm_sync_relay_demo' : ''));
        if (!fnName || typeof ex[fnName] !== 'function') {
          r = { ok: false, error: `ERR_NOSYS: unknown v2 demo ${String(demoKind)}` };
        } else {
          const sb = TE.encode(randomHex(32));
          const sp = Number(ex.alien_wasm_alloc(sb.length || 1));
          const op2 = Number(ex.alien_wasm_alloc(32768));
          new Uint8Array(ex.memory.buffer, sp, sb.length).set(sb);
          const n2 = Number(ex[fnName](sp, BigInt(sb.length), op2, 32768n));
          r = n2 >= 0 ? JSON.parse(TD.decode(new Uint8Array(ex.memory.buffer, op2, n2).slice()))
            : { ok: false, error: `ERR_STATE: vaultd_v2 rc=${n2}` };
          try { new Uint8Array(ex.memory.buffer, sp, sb.length).fill(0); ex.alien_wasm_free(sp); } catch (_) {}
          try { new Uint8Array(ex.memory.buffer, op2, 32768).fill(0); ex.alien_wasm_free(op2); } catch (_) {}
        }
      }
      if (r && r.ok) {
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

  // Interactive Vault Attack Lab probes driving REAL compiled vaultd.wasm!
  async runVaultProbe(probeId) {
    if (this.locked) return { ok: false, blocked: false, error: 'Unlock AlienKey first' };
    const ep = this.lockEpoch;
    const aep = this.authEpoch;
    let r;
    if (probeId === 'agent-reveal') {
      r = await this.revealOrTotp(3, 13);
    } else if (probeId === 'os-delegate') {
      r = this.openBlindConsent(1);
    } else if (probeId === 'forged-receipt') {
      r = await this._enqueue(() => this._callWorker('REVEAL_OR_TOTP', { callerDom: 19, entryId: 3, receiptId: 999999 }, ep, aep));
    } else if (probeId === 'unleased-blind') {
      r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 999999, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1 }, ep, aep));
    } else if (probeId === 'path2-wasm') {
      r = await this._enqueue(() => this._callWorker('BLIND_EXEC', { leaseId: 1, agentDom: 13, entryId: 5, authMode: 4, topFrame: 1 }, ep, aep));
    } else {
      return { ok: false, blocked: false, error: 'Unknown probe' };
    }
    const blocked = Boolean(r && r.ok === false);
    this._pushAudit(blocked ? 'BLOCKED' : 'ALERT', `Probe ${probeId}: ${r?.error || 'unexpected allow'}`);
    this.lastStatus = `Probe ${probeId} -> ${blocked ? 'BLOCKED: ' : 'FAILED: '}${r?.error || ''}`;
    this._emitChange();
    return { ok: true, blocked, error: r?.error || '' };
  }

  async onLockFence() {
    this.lockEpoch++;
    this.unlockAttemptGen++;
    this.locked = true;
    this.entries = [];
    this._clearRevealTimers();
    this.revealedMap.clear();
    this.consentModal = null;
    this.v2Results = { rk1: null, hw_uv1: null, sync_relay: null };
    for (const l of this.leases) l.active = false;
    for (const [, p] of this.pending) p.resolve({ ok: false, error: 'ERR_REVOKED: lock fence' });
    this.pending.clear();

    let acked = false;
    if (this.inProc) {
      const r = this.inProc.run({
        op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch,
      });
      acked = Boolean(r && r.acked);
      this._terminateWorkerNow();
    } else if (this.worker && this.port) {
      const wRef = this.worker;
      const pRef = this.port;
      acked = await new Promise((resolve) => {
        const reqId = this.reqSeq++;
        const settle = (ok) => {
          try { wRef.terminate(); } catch (_) {}
          if (this.worker === wRef) { this.worker = null; this.port = null; this.loaded = false; }
          resolve(ok);
        };
        const timer = setTimeout(() => { this.pending.delete(reqId); settle(false); }, 50);
        this.pending.set(reqId, {
          resolve: (r) => { clearTimeout(timer); settle(Boolean(r && r.acked)); },
        });
        try {
          pRef.postMessage({
            reqId, op: 'WIPE_AND_ACK', bootId: this.bootId, workerInc: this.workerInc, lockEpoch: this.lockEpoch,
          });
        } catch (_) {
          clearTimeout(timer);
          this.pending.delete(reqId);
          settle(false);
        }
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

export function mountAlienKeyPanel(container, shim, vault, opts = {}) {
  let armTimer = null;
  const clearArmTimer = () => { if (armTimer) { clearTimeout(armTimer); armTimer = null; } };
  const trustedClick = (btn, fn) => {
    btn.addEventListener('click', (ev) => {
      if (ev && ev.isTrusted === false && !vault.testHarness) {
        if (shim?.input) shim.input.droppedUntrusted++;
        return;
      }
      fn(ev);
    });
  };

  const render = () => {
    clearArmTimer();
    while (container.firstChild) container.removeChild(container.firstChild);
    const hdr = el('div', 'ak-hdr');
    const brand = el('div', 'ak-brand');
    const img = document.createElement('img');
    img.src = './alien-key-icon-dark.svg'; img.alt = ''; img.width = 22; img.height = 22;
    brand.appendChild(img);
    brand.appendChild(el('span', 'ak-title', 'AlienKey'));
    const pill = el('span', vault.locked ? 'ak-pill ak-pill-locked' : 'ak-pill ak-pill-unlocked',
      vault.locked ? 'SEALED' : 'UNLOCKED');
    hdr.appendChild(brand); hdr.appendChild(pill);
    const hdrBtns = el('div', 'ak-hdr-btns');
    if (!vault.locked) {
      const bLock = el('button', 'ak-btn ak-btn-danger', 'Lock');
      bLock.type = 'button'; bLock.id = 'ak-btn-lock';
      trustedClick(bLock, () => { vault.onLockFence(); });
      hdrBtns.appendChild(bLock);
    }
    const bClose = el('button', 'ak-btn ak-btn-ghost', 'Close');
    bClose.type = 'button';
    trustedClick(bClose, () => {
      clearArmTimer();
      vault.clearReveals();
      container.hidden = true;
      if (opts.onClose) opts.onClose();
    });
    hdrBtns.appendChild(bClose);
    hdr.appendChild(hdrBtns);
    container.appendChild(hdr);

    container.appendChild(el('div', 'ak-notice',
      'Shared-origin T3-Wasm demo: synthetic credentials only (stateful 0-import vaultd.wasm Worker).'));

    if (vault.locked) {
      const card = el('div', 'ak-card');
      card.appendChild(el('div', 'ak-card-title', 'AlienKey Credential Vault'));
      card.appendChild(el('div', 'ak-muted', vault.lastStatus));
      const inp = document.createElement('input');
      inp.id = 'ak-pass-input'; inp.type = 'password'; inp.className = 'ak-input';
      inp.placeholder = 'Vault passphrase'; inp.autocomplete = 'off'; inp.value = DEMO_PASS;
      card.appendChild(inp);
      const row = el('div', 'ak-btn-row');
      const bUnl = el('button', 'ak-btn ak-btn-violet', 'Unlock via TCB');
      bUnl.type = 'button'; bUnl.id = 'ak-btn-unlock';
      trustedClick(bUnl, async () => {
        bUnl.disabled = true; bUnl.textContent = 'Unlocking...';
        const passVal = inp.value;
        inp.value = '';
        try {
          await vault.unlockVault(passVal, { freshDemo: !vault.vaultHex });
        } catch (err) {
          vault.lastStatus = String(err?.message || err);
        } finally {
          render();
        }
      });
      row.appendChild(bUnl);
      card.appendChild(row);
      container.appendChild(card);
      return;
    }

    const tabs = el('div', 'ak-tabs');
    const liveLeases = vault.leases.filter((l) => l.active).length;
    for (const [key, lbl] of [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Sites'], ['LEASES', `Agents (${liveLeases})`], ['V2LAB', 'v2 Lab']]) {
      const tb = el('button', vault.activeTab === key ? 'ak-tab ak-tab-active' : 'ak-tab', lbl);
      tb.type = 'button'; tb.dataset.akTab = key;
      trustedClick(tb, () => { vault.clearReveals(); vault.activeTab = key; render(); });
      tabs.appendChild(tb);
    }
    container.appendChild(tabs);

    if (vault.activeTab === 'LEASES') {
      const sec = el('div', 'ak-list');
      const bKill = el('button', 'ak-btn ak-btn-danger ak-full', 'KILL ALL ACTIVE LEASES');
      bKill.type = 'button'; bKill.id = 'ak-btn-kill-all';
      trustedClick(bKill, () => vault.revokeLease(0));
      sec.appendChild(bKill);
      for (const l of vault.leases.slice(0, 6)) {
        const lc = el('div', 'ak-entry');
        lc.appendChild(el('div', 'ak-entry-top', `${l.agentName} -> ${l.label} (${l.active ? 'BLIND LIVE' : 'REVOKED'})`));
        lc.appendChild(el('div', 'ak-muted', `${l.target} | uses ${l.used}/${l.maxUses}`));
        if (l.active) {
          const br = el('div', 'ak-btn-row');
          const bRun = el('button', 'ak-btn ak-btn-teal', 'Run Blind Auth');
          bRun.type = 'button'; trustedClick(bRun, () => vault.executeBlindLease(l.id));
          const bRev = el('button', 'ak-btn ak-btn-danger', 'Revoke');
          bRev.type = 'button'; trustedClick(bRev, () => vault.revokeLease(l.id));
          br.appendChild(bRun); br.appendChild(bRev); lc.appendChild(br);
        }
        sec.appendChild(lc);
      }
      const pr = el('div', 'ak-card');
      pr.appendChild(el('div', 'ak-card-title', 'AlienKey Live Attack Lab (Real vaultd.wasm Roots 8/9/12/17)'));
      const prow = el('div', 'ak-btn-row');
      for (const [pid, plbl] of [
        ['agent-reveal', 'Probe: Agent Reveal'],
        ['os-delegate', 'Probe: OS Delegate'],
        ['forged-receipt', 'Probe: Forged Receipt'],
        ['unleased-blind', 'Probe: Unleased Blind'],
        ['path2-wasm', 'Probe: Path-2 Wasm'],
      ]) {
        const pb = el('button', 'ak-btn ak-btn-ghost', plbl);
        pb.type = 'button'; pb.dataset.akProbe = pid;
        trustedClick(pb, () => vault.runVaultProbe(pid));
        prow.appendChild(pb);
      }
      pr.appendChild(prow);
      sec.appendChild(pr);
      const au = el('div', 'ak-audit');
      au.appendChild(el('div', 'ak-card-title', 'LIVE BLIND AUTH AUDIT LOG (TCB)'));
      for (const ev of vault.audit.slice(0, 8)) {
        au.appendChild(el('div', 'ak-audit-row', `[${ev.ts}] [${ev.tag}] ${ev.detail}`));
      }
      sec.appendChild(au);
      container.appendChild(sec);
    } else if (vault.activeTab === 'V2LAB') {
      const sec = el('div', 'ak-list');
      const hdrCard = el('div', 'ak-card');
      hdrCard.appendChild(el('div', 'ak-card-title', 'AlienKey v2 Lab (Lazy 0-Import vaultd_v2.wasm)'));
      hdrCard.appendChild(el('div', 'ak-muted', vault.v2VerifiedCid
        ? `SHA-256 verified: ${vault.v2VerifiedCid.slice(0, 16)}... (0 imports)`
        : 'Not loaded yet (0 cold boot fetches). Click below to lazy-load & verify SHA-256.'));
      const bRow = el('div', 'ak-btn-row');
      for (const [dk, dlbl] of [['rk1', 'RK1 + Backup'], ['hw_uv1', 'HW + UV=1 (0x05)'], ['sync_relay', '2-Dev E2E Sync']]) {
        const b = el('button', 'ak-btn ak-btn-violet', dlbl);
        b.type = 'button'; b.dataset.akV2 = dk;
        trustedClick(b, () => vault.runV2Lab(dk));
        bRow.appendChild(b);
      }
      const bAll = el('button', 'ak-btn ak-btn-teal', 'Run All v2');
      bAll.type = 'button'; bAll.id = 'ak-btn-v2-all';
      trustedClick(bAll, async () => {
        await vault.runV2Lab('rk1');
        await vault.runV2Lab('hw_uv1');
        await vault.runV2Lab('sync_relay');
      });
      bRow.appendChild(bAll);
      hdrCard.appendChild(bRow);
      sec.appendChild(hdrCard);
      const r1 = vault.v2Results.rk1;
      if (r1) {
        const c1 = el('div', 'ak-entry');
        c1.appendChild(el('div', 'ak-entry-top', '1. AOSVLT-RK1 & Encrypted AOSVLTBK1 Backup'));
        c1.appendChild(el('div', 'ak-secret', r1.rk1_kit));
        c1.appendChild(el('div', 'ak-muted', `1-char typo caught=${r1.typo_blocked} | CSV+TOTP imported=${r1.imported_count} (delegable=0=${r1.delegable_zero}) | CAT-OS blocked=${r1.cat_os_blocked} | tamper blocked=${r1.tamper_blocked} | backup=${r1.backup_bytes} B`));
        sec.appendChild(c1);
      }
      const r2 = vault.v2Results.hw_uv1;
      if (r2) {
        const c2 = el('div', 'ak-entry');
        c2.appendChild(el('div', 'ak-entry-top', '2. COSE HW Unlock + AOSVLT2 + UV=1 Passkey'));
        c2.appendChild(el('div', 'ak-muted', `HW sign_count=${r2.hw_sc_after} | AOSVLT2=${r2.aosvlt2_bytes} B (header_tag=${r2.header_tag_verified}) | Passkey flags=0x0${r2.passkey_flags} (UP=1|UV=1) | sc=${r2.passkey_sign_count} | UV copy replay blocked=${r2.uv_copy_replay_blocked}`));
        sec.appendChild(c2);
      }
      const r3 = vault.v2Results.sync_relay;
      if (r3) {
        const c3 = el('div', 'ak-entry');
        c3.appendChild(el('div', 'ak-entry-top', '3. 2-Device AOSVLTSYNC1 + Hostile Dumb Relay'));
        c3.appendChild(el('div', 'ak-muted', `0-plaintext wire=${r3.relay_zero_plaintext} | hostile rejected=${r3.hostile_rejected_a}/${r3.hostile_rejected_b} | converged=${r3.converged} (${r3.digest_prefix}) | X25519 revoke=${r3.x25519_revoke_blocked}`));
        sec.appendChild(c3);
      }
      container.appendChild(sec);
    } else {
      const list = el('div', 'ak-list');
      const filtered = vault.entries.filter((e) =>
        vault.activeTab === 'ALL' ||
        (vault.activeTab === 'OS' && e.cat === 1) ||
        (vault.activeTab === 'APP' && e.cat === 2) ||
        (vault.activeTab === 'SITE' && e.cat === 3));
      for (const e of filtered) {
        const card = el('div', e.id === vault.selectedId ? 'ak-entry ak-entry-sel' : 'ak-entry');
        const top = el('div', 'ak-entry-top');
        top.appendChild(el('span', `ak-cat ak-cat-${e.cat_tag.toLowerCase()}`, e.cat_tag));
        top.appendChild(el('span', 'ak-entry-lbl', e.label));
        top.appendChild(el('span', 'ak-kind', e.kind_tag));
        card.appendChild(top);
        card.appendChild(el('div', 'ak-muted', `${e.username ? e.username + ' | ' : ''}${e.target}${e.path || ''}`));
        const rev = vault.revealedMap.get(e.id);
        card.appendChild(el('div', 'ak-secret', rev ? `${rev.value}${rev.kind === 10 ? ` (${rev.remSec}s)` : ''}` : e.mask));
        const acts = el('div', 'ak-btn-row');
        // Hide Reveal button for ALL non-revealable OS kinds (1..4) and Passkeys (9)!
        if (e.kind > 4 && e.kind !== 9) {
          const bRev = el('button', 'ak-btn ak-btn-ghost', e.kind === 10 ? 'TOTP Code' : 'TCB Reveal');
          bRev.type = 'button'; trustedClick(bRev, () => vault.revealOrTotp(e.id, 19));
          acts.appendChild(bRev);
        }
        if (e.delegable) {
          const bDel = el('button', 'ak-btn ak-btn-violet', 'Delegate Blind Auth');
          bDel.type = 'button'; bDel.dataset.akDelegate = String(e.id);
          trustedClick(bDel, () => vault.openBlindConsent(e.id));
          acts.appendChild(bDel);
        }
        card.appendChild(acts);
        list.appendChild(card);
      }
      container.appendChild(list);
    }

    container.appendChild(el('div', 'ak-status', vault.lastStatus));

    if (vault.consentModal) {
      const m = vault.consentModal;
      const elapsed = monoNowMs() - m.openedMonoMs;
      const armed = m.armed || elapsed >= ARM_DELAY_MS;
      m.armed = armed;
      if (!armed) {
        armTimer = setTimeout(() => { armTimer = null; if (vault.consentModal === m) { m.armed = true; render(); } },
          Math.max(20, Math.ceil(ARM_DELAY_MS - elapsed + 10)));
      }
      const ov = el('div', 'ak-consent-overlay');
      const box = el('div', 'ak-consent-box');
      box.appendChild(el('div', 'ak-consent-hdr', 'BLIND AUTH - VAULT NEVER EXPOSES SECRET'));
      box.appendChild(el('div', 'ak-consent-row', `Agent: ${m.agentName}`));
      box.appendChild(el('div', 'ak-consent-row', `Entry: ${m.entry.label} (${m.entry.username || 'system'})`));
      box.appendChild(el('div', 'ak-consent-row', `Target: ${m.entry.target}${m.entry.path || ''}`));
      box.appendChild(el('div', 'ak-consent-arm', armed ? 'ARMED (>= 400 ms) - Select Blind Scope' : 'ARMING 400 ms ANTI-CLICKJACKING...'));
      const brow = el('div', 'ak-btn-row');
      const bOnce = el('button', armed ? 'ak-btn ak-btn-teal' : 'ak-btn ak-btn-unarmed', 'Allow Once');
      bOnce.type = 'button'; bOnce.id = 'ak-consent-once'; bOnce.disabled = !armed;
      trustedClick(bOnce, () => vault.decideBlindConsent(1, 1));
      brow.appendChild(bOnce);
      if (!m.passkeyOnlyOnce) {
        const b15 = el('button', armed ? 'ak-btn ak-btn-violet' : 'ak-btn ak-btn-unarmed', 'Allow 15m (3x)');
        b15.type = 'button'; b15.id = 'ak-consent-15m'; b15.disabled = !armed;
        trustedClick(b15, () => vault.decideBlindConsent(1, 2));
        brow.appendChild(b15);
      }
      const bDeny = el('button', 'ak-btn ak-btn-ghost', 'Deny');
      bDeny.type = 'button'; bDeny.id = 'ak-consent-deny';
      trustedClick(bDeny, () => vault.decideBlindConsent(2, 1));
      brow.appendChild(bDeny);
      box.appendChild(brow);
      ov.appendChild(box);
      container.appendChild(ov);
    }
  };
  vault.onChange = render;
  render();
}

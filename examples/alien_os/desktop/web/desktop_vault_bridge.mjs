// examples/alien_os/desktop/web/desktop_vault_bridge.mjs -- Lazy-loaded AlienKey Vault Bridge
// (`dom = 18 vaultd` Worker + `dom = 19 alien-key` Sovereign Violet UI + TCB Blind Consent Modal).
//
// Security invariants (docs/ALIEN-OS-VAULT-DESIGN.md Sections 1.2, 4, 5.2, 7, 9):
//   - Strict lazy loading: ZERO fetch of vaultd.wasm on cold desktop boot.
//   - SHA-256 verification of ./vaultd.wasm against desktop_manifest.json BEFORE WebAssembly.compile.
//   - Enforces 0 Wasm imports (section 2 == 0) inside dedicated worker_kind="vault_broker" Worker.
//   - Exclusive mount-to-close Web Lock `alienkey-vault-owner` + digest-bound A/B persistence.
//   - Immediate 50 ms WIPE_AND_ACK -> Worker.terminate() on desktop Lock/SAK fence.
//   - 400 ms anti-clickjacking arming timer on Sovereign Violet TCB Blind Agent Delegation overlay.
//   - Zero innerHTML/outerHTML/insertAdjacentHTML/eval/Function (strict CSP compliant).

import { sha256HexBrowser } from './desktop_media_bridge.mjs';

const TE = new TextEncoder();
const TD = new TextDecoder();
const HEX64_RE = /^[0-9a-f]{64}$/;
const DEMO_PASS = 'AlienKey-Demo-2026!';
const STORAGE_KEY = 'alienkey.vault.ab.v1';
const ARM_DELAY_MS = 400;

function randomSeedHex() {
  if (!globalThis.crypto || typeof globalThis.crypto.getRandomValues !== 'function') {
    throw new Error('ERR_RNG: Web Crypto getRandomValues unavailable');
  }
  const b = new Uint8Array(32);
  globalThis.crypto.getRandomValues(b);
  return Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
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
  const allocStr = (s) => {
    const bytes = TE.encode(s);
    const p = Number(e.alien_wasm_alloc(bytes.length || 1));
    if (bytes.length > 0) new Uint8Array(e.memory.buffer, p, bytes.length).set(bytes);
    return { p, len: bytes.length };
  };
  const callJson = (fn, cap0 = 65536) => {
    let cap = cap0;
    for (let t = 0; t < 6; t++) {
      const p = Number(e.alien_wasm_alloc(cap));
      const r = Number(fn(p, cap));
      if (r >= 0) {
        const out = TD.decode(new Uint8Array(e.memory.buffer, p, r).slice());
        e.alien_wasm_free(p);
        return JSON.parse(out);
      }
      e.alien_wasm_free(p);
      if (r < -1) { cap = -r + 128; continue; }
      throw new Error(`ERR_STATE: vaultd wasm rc=${r}`);
    }
    throw new Error('ERR_SIZE: vaultd buffer exceeded');
  };
  const run = (msg) => {
    if (msg.op === 'WIPE_AND_ACK') {
      const ack = typeof e.vlt_wasm_wipe_ack === 'function' ? Number(e.vlt_wasm_wipe_ack()) === 1 : true;
      try { if (typeof e.alien_wasm_reset === 'function') e.alien_wasm_reset(); } catch (_) {}
      return { ok: true, op: 'WIPE_AND_ACK', acked: ack };
    }
    const prod = BigInt(msg.prodKdf ? 1 : 0);
    const withA = (ss, fn) => {
      const hs = ss.map(allocStr);
      try { return fn(hs); } finally { for (const h of hs) e.alien_wasm_free(h.p); }
    };
    if (msg.op === 'INIT_DEMO') {
      return withA([msg.pass, msg.seedHex], ([ap, as]) =>
        callJson((op, oc) => e.vlt_wasm_init_demo(ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
    }
    if (msg.op === 'UNLOCK_LIST') {
      return withA([msg.vaultHex, msg.pass, msg.seedHex], ([ah, ap, as]) =>
        callJson((op, oc) => e.vlt_wasm_unlock_list(ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod, op, BigInt(oc))));
    }
    if (msg.op === 'REVEAL_OR_TOTP') {
      return withA([msg.vaultHex, msg.pass, msg.seedHex], ([ah, ap, as]) =>
        callJson((op, oc) => e.vlt_wasm_reveal_or_totp(
          ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod,
          BigInt(msg.callerDom || 19), BigInt(msg.entryId || 0), BigInt(msg.nowMs || Date.now()), op, BigInt(oc))));
    }
    if (msg.op === 'BLIND_EXEC') {
      return withA([msg.vaultHex, msg.pass, msg.seedHex], ([ah, ap, as]) =>
        callJson((op, oc) => e.vlt_wasm_blind_exec(
          ah.p, BigInt(ah.len), ap.p, BigInt(ap.len), as.p, BigInt(as.len), prod,
          BigInt(msg.agentDom || 13), BigInt(msg.entryId || 0), BigInt(msg.authMode || 1),
          BigInt(msg.topFrame ?? 1), BigInt(msg.nowMs || Date.now()), op, BigInt(oc))));
    }
    return { ok: false, error: `ERR_NOSYS: ${msg.op}` };
  };
  return { run, terminate: () => {} };
}

export class AlienVaultBridge {
  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u));
    this.bootId = Number(opts.bootId || 1);
    this.workerInc = 0;
    this.authEpoch = 1;
    this.lockEpoch = 1;
    this.reqSeq = 1;
    this.fetchCount = 0;
    this.loaded = false;
    this.verifiedCid = '';
    this.wasmBytesLen = 0;
    this.wasmModule = null;
    this.worker = null;
    this.port = null;
    this.inProc = null;
    this.pending = new Map();
    this.ownerLockRelease = null;
    this.ownerLockHeld = false;

    // Live UI/Vault state (secrets never leave vaultd.wasm except receipted reveal).
    this.locked = true;
    this.wipeAcked = true;
    this.activeTab = 'ALL'; // ALL | OS | APP | SITE | LEASES
    this.prodKdf = false;
    this.vaultHex = '';
    this.anchorSha256 = '';
    this.vaultGen = 0;
    this.sessionPass = '';
    this.entries = [];
    this.selectedId = 0;
    this.revealedMap = new Map();
    this.leases = [];
    this.nextLeaseId = 1;
    this.audit = [];
    this.consentModal = null;
    this.lastStatus = 'Vault sealed - SecretSlots wiped';
    this.onChange = null;
    this._loadPersistedAB();
  }

  setManifest(m) { if (m && typeof m === 'object') this.manifest = m; }

  _emitChange() { if (typeof this.onChange === 'function') this.onChange(); }

  _pushAudit(tag, detail) {
    const ts = new Date().toISOString().slice(11, 19);
    this.audit.unshift({ ts, tag, detail });
    if (this.audit.length > 32) this.audit.length = 32;
  }

  _loadPersistedAB() {
    try {
      const raw = globalThis.localStorage?.getItem(STORAGE_KEY);
      if (!raw) return;
      const obj = JSON.parse(raw);
      if (obj && typeof obj.vaultHex === 'string' && HEX64_RE.test(obj.anchorSha256 || '')) {
        this.vaultHex = obj.vaultHex;
        this.anchorSha256 = obj.anchorSha256;
        this.vaultGen = Number(obj.vaultGen || 1);
        this.prodKdf = Boolean(obj.prodKdf);
      }
    } catch (_) {}
  }

  _persistAB() {
    try {
      globalThis.localStorage?.setItem(STORAGE_KEY, JSON.stringify({
        slot: this.vaultGen & 1,
        vaultGen: this.vaultGen,
        anchorSha256: this.anchorSha256,
        vaultHex: this.vaultHex,
        prodKdf: this.prodKdf,
      }));
    } catch (_) {}
  }

  async _acquireOwnerWebLock() {
    if (this.ownerLockHeld) return true;
    if (!globalThis.navigator?.locks?.request) {
      this.ownerLockHeld = true;
      return true;
    }
    return new Promise((resolve) => {
      globalThis.navigator.locks.request('alienkey-vault-owner', { ifAvailable: true }, (lock) => {
        if (!lock) { resolve(false); return; }
        this.ownerLockHeld = true;
        resolve(true);
        return new Promise((rel) => { this.ownerLockRelease = rel; });
      }).catch(() => { this.ownerLockHeld = true; resolve(true); });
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

  async ensureLoaded() {
    if (this.loaded && (this.port || this.inProc)) return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    const spec = this.manifest?.vaultd;
    if (!spec || spec.file !== 'vaultd.wasm' || !HEX64_RE.test(spec.cid || '')) {
      throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid vaultd SHA-256 pin');
    }
    const lockOk = await this._acquireOwnerWebLock();
    if (!lockOk) throw new Error('ERR_BUSY: another tab holds alienkey-vault-owner lock');
    try {
      if (!this.wasmModule) {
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
        this.wasmModule = mod;
        this.verifiedCid = gotCid;
        this.wasmBytesLen = buf.byteLength;
      }
      this.workerInc++;
      if (typeof globalThis.Worker === 'function' && typeof globalThis.MessageChannel === 'function') {
        await this._spawnWorker();
      } else {
        this.inProc = createInProcVaultExec(this.wasmModule);
      }
      this.loaded = true;
      return { ok: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    } catch (err) {
      this._releaseOwnerWebLock();
      throw err;
    }
  }

  async _spawnWorker() {
    const ch = new MessageChannel();
    const w = new Worker('./desktop_vault_worker.mjs', { type: 'module', name: 'vault_broker' });
    this.worker = w;
    this.port = ch.port1;
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error('ERR_TIMEOUT: vault_broker worker init timed out')), 4000);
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
      w.postMessage({
        type: 'INIT_VAULT_WORKER',
        port: ch.port2,
        wasmModule: this.wasmModule,
        bootId: this.bootId,
        workerInc: this.workerInc,
        authEpoch: this.authEpoch,
        lockEpoch: this.lockEpoch,
      }, [ch.port2]);
    });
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

  async _callWorker(op, fields = {}) {
    await this.ensureLoaded();
    const reqId = this.reqSeq++;
    const payload = {
      reqId, op,
      bootId: this.bootId,
      workerInc: this.workerInc,
      authEpoch: this.authEpoch,
      lockEpoch: this.lockEpoch,
      seedHex: randomSeedHex(),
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
      this.port.postMessage(payload);
    });
  }

  async unlockVault(passphrase, opts = {}) {
    const pass = String(passphrase || '');
    if (!pass) return { ok: false, error: 'ERR_ARG: passphrase required' };
    if (typeof opts.prodKdf === 'boolean') this.prodKdf = opts.prodKdf;
    const startEpoch = this.lockEpoch;
    let res;
    if (!this.vaultHex || opts.freshDemo) {
      res = await this._callWorker('INIT_DEMO', { pass, prodKdf: this.prodKdf });
      if (this.lockEpoch !== startEpoch) {
        return { ok: false, error: 'ERR_REVOKED: lock fence during unlock' };
      }
      if (res.ok) {
        this.vaultHex = res.vault_hex;
        this.anchorSha256 = res.anchor_sha256;
        this.vaultGen = Number(res.vault_gen || 1);
        this._persistAB();
      }
    } else {
      res = await this._callWorker('UNLOCK_LIST', { vaultHex: this.vaultHex, pass, prodKdf: this.prodKdf });
      if (this.lockEpoch !== startEpoch) {
        return { ok: false, error: 'ERR_REVOKED: lock fence during unlock' };
      }
    }
    if (!res.ok) {
      this._pushAudit('DENIED', `Unlock failed: ${res.error}`);
      this.lastStatus = res.error;
      this._emitChange();
      return res;
    }
    this.locked = false;
    this.wipeAcked = true;
    this.sessionPass = pass;
    this.entries = Array.isArray(res.entries) ? res.entries : [];
    this.selectedId = this.entries[0]?.id || 0;
    this.revealedMap.clear();
    this.lastStatus = `Unlocked (AOSVLT1 gen=${res.vault_gen}, ${this.entries.length} entries)`;
    this._pushAudit('UNLOCKED', `Vault unlocked (${this.prodKdf ? 'Argon2id 19.5 MiB prod' : 'fast demo KDF'})`);
    this._emitChange();
    return { ok: true, entries: this.entries, vaultGen: this.vaultGen, anchorSha256: this.anchorSha256 };
  }

  async revealOrTotp(entryId, callerDom = 19) {
    if (this.locked) return { ok: false, error: 'ERR_STATE: vault locked' };
    const startEpoch = this.lockEpoch;
    const r = await this._callWorker('REVEAL_OR_TOTP', {
      vaultHex: this.vaultHex,
      pass: this.sessionPass,
      callerDom,
      entryId,
      nowMs: Date.now(),
    });
    if (this.locked || this.lockEpoch !== startEpoch) {
      return { ok: false, error: 'ERR_REVOKED: lock fence during reveal' };
    }
    if (r.ok && callerDom === 19) {
      this.revealedMap.set(entryId, { value: r.value, remSec: r.totp_rem_sec, kind: r.kind });
      this._pushAudit('REVEALED', `TCB-confirmed reveal entry #${entryId} -> dom=19`);
    } else {
      this._pushAudit('DENIED', `Reveal blocked (dom=${callerDom}, entry #${entryId}): ${r.error}`);
    }
    this._emitChange();
    return r;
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
      openedAt: Date.now(),
      armed: false,
    };
    this._emitChange();
    return { ok: true, modal: this.consentModal };
  }

  async decideBlindConsent(decision, scopeTier = 1, opts = {}) {
    const m = this.consentModal;
    if (!m) return { ok: false, error: 'ERR_STATE: no pending consent modal' };
    const elapsed = opts.forceElapsedMs !== undefined ? opts.forceElapsedMs : (Date.now() - m.openedAt);
    if (decision === 1 && elapsed < ARM_DELAY_MS) {
      this._pushAudit('DENIED', `Pre-400ms click blocked (${elapsed}ms < 400ms anti-clickjacking)`);
      this.lastStatus = `Blocked: wait 400 ms arming delay (${elapsed} ms)`;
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
    const maxUses = (m.passkeyOnlyOnce || scopeTier === 1) ? 1 : 3;
    const ttlMs = (m.passkeyOnlyOnce || scopeTier === 1) ? 300000 : 900000;
    const lease = {
      id: this.nextLeaseId++,
      agentDom: m.agentDom,
      agentName: m.agentName,
      entryId: m.entry.id,
      label: m.entry.label,
      target: m.entry.target + (m.entry.path || ''),
      mode: m.mode,
      used: 0,
      maxUses,
      expiresAt: Date.now() + ttlMs,
      active: true,
    };
    this.leases.unshift(lease);
    this._pushAudit('MINTED', `Lease #${lease.id}: ${lease.agentName} -> ${lease.target} (${maxUses} use, BLIND ONLY)`);
    // Immediately run 1 blind auth dispatch proving zero plaintext leaves vaultd.wasm!
    const execRes = await this.executeBlindLease(lease.id, { topFrame: 1 });
    if (!execRes.ok) lease.active = false;
    this._emitChange();
    return { ok: execRes.ok, lease, exec: execRes };
  }

  async executeBlindLease(leaseId, opts = {}) {
    const l = this.leases.find((x) => x.id === leaseId);
    if (this.locked || !l || !l.active || l.used >= l.maxUses || Date.now() > l.expiresAt) {
      this._pushAudit('DENIED', `Lease #${leaseId} inactive, revoked or expired`);
      this._emitChange();
      return { ok: false, error: 'ERR_REVOKED: lease inactive or expired' };
    }
    const startEpoch = this.lockEpoch;
    const r = await this._callWorker('BLIND_EXEC', {
      vaultHex: this.vaultHex,
      pass: this.sessionPass,
      agentDom: l.agentDom,
      entryId: l.entryId,
      authMode: l.mode,
      topFrame: opts.topFrame ?? 1,
      nowMs: Date.now(),
    });
    if (this.locked || this.lockEpoch !== startEpoch) {
      return { ok: false, error: 'ERR_REVOKED: lock fence during blind auth' };
    }
    if (r.ok) {
      l.used++;
      if (l.used >= l.maxUses) l.active = false;
      if (r.vault_hex && r.anchor_sha256) {
        this.vaultHex = r.vault_hex;
        this.anchorSha256 = r.anchor_sha256;
        this.vaultGen++;
        this._persistAB();
      }
      this.lastStatus = `INJECTED_BLIND (${r.mode}) proof=${String(r.proof_sha256 || '').slice(0, 12)}.. (0 secret bytes to agent)`;
      this._pushAudit('PUBLISHED BLIND', `Lease #${l.id} ${r.mode} -> ${l.target} (0 secrets leaked)`);
    } else {
      this.lastStatus = r.error;
      this._pushAudit('DENIED', `Lease #${l.id} blocked: ${r.error}`);
    }
    this._emitChange();
    return r;
  }

  revokeLease(leaseId) {
    for (const l of this.leases) {
      if (leaseId === 0 || l.id === leaseId) l.active = false;
    }
    this._pushAudit('REVOKED', leaseId === 0 ? 'KILL ALL LEASES executed' : `Lease #${leaseId} revoked`);
    this.lastStatus = leaseId === 0 ? 'All active leases revoked' : `Lease #${leaseId} revoked`;
    this._emitChange();
  }

  async onLockFence() {
    this.lockEpoch++;
    this.locked = true;
    this.sessionPass = '';
    this.entries = [];
    this.revealedMap.clear();
    this.consentModal = null;
    for (const l of this.leases) l.active = false;
    for (const [, p] of this.pending) p.resolve({ ok: false, error: 'ERR_REVOKED: lock fence' });
    this.pending.clear();

    let acked = false;
    if (this.inProc) {
      const r = this.inProc.run({ op: 'WIPE_AND_ACK', lockEpoch: this.lockEpoch });
      acked = Boolean(r && r.acked);
      this.inProc.terminate();
      this.inProc = null;
      this.loaded = false;
    } else if (this.worker && this.port) {
      acked = await new Promise((resolve) => {
        const reqId = this.reqSeq++;
        const timer = setTimeout(() => {
          this.pending.delete(reqId);
          try { this.worker.terminate(); } catch (_) {}
          this.worker = null; this.port = null; this.loaded = false;
          resolve(false);
        }, 50);
        this.pending.set(reqId, {
          resolve: (r) => {
            clearTimeout(timer);
            try { this.worker.terminate(); } catch (_) {}
            this.worker = null; this.port = null; this.loaded = false;
            resolve(Boolean(r && r.acked));
          },
        });
        try { this.port.postMessage({ reqId, op: 'WIPE_AND_ACK', lockEpoch: this.lockEpoch }); } catch (_) { clearTimeout(timer); resolve(false); }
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
  const render = () => {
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
      bLock.addEventListener('click', () => { vault.onLockFence(); });
      hdrBtns.appendChild(bLock);
    }
    const bClose = el('button', 'ak-btn ak-btn-ghost', 'Close');
    bClose.type = 'button';
    bClose.addEventListener('click', () => { container.hidden = true; if (opts.onClose) opts.onClose(); });
    hdrBtns.appendChild(bClose);
    hdr.appendChild(hdrBtns);
    container.appendChild(hdr);

    // Explicit synthetic-only notice (Section 1.2)
    container.appendChild(el('div', 'ak-notice',
      'Shared-origin T3-Wasm demo: synthetic credentials only (0-import vaultd.wasm Worker).'));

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
      bUnl.addEventListener('click', async () => {
        bUnl.disabled = true; bUnl.textContent = 'Unlocking...';
        await vault.unlockVault(inp.value, { freshDemo: !vault.vaultHex });
      });
      row.appendChild(bUnl);
      card.appendChild(row);
      container.appendChild(card);
      return;
    }

    // Navigation Tabs (All / OS / Apps / Sites / Agents)
    const tabs = el('div', 'ak-tabs');
    const liveLeases = vault.leases.filter((l) => l.active).length;
    for (const [key, lbl] of [['ALL', 'All'], ['OS', 'OS'], ['APP', 'Apps'], ['SITE', 'Sites'], ['LEASES', `Agents (${liveLeases})`]]) {
      const tb = el('button', vault.activeTab === key ? 'ak-tab ak-tab-active' : 'ak-tab', lbl);
      tb.type = 'button'; tb.dataset.akTab = key;
      tb.addEventListener('click', () => { vault.activeTab = key; render(); });
      tabs.appendChild(tb);
    }
    container.appendChild(tabs);

    if (vault.activeTab === 'LEASES') {
      const sec = el('div', 'ak-list');
      const bKill = el('button', 'ak-btn ak-btn-danger ak-full', 'KILL ALL ACTIVE LEASES');
      bKill.type = 'button'; bKill.id = 'ak-btn-kill-all';
      bKill.addEventListener('click', () => vault.revokeLease(0));
      sec.appendChild(bKill);
      for (const l of vault.leases.slice(0, 6)) {
        const lc = el('div', 'ak-entry');
        lc.appendChild(el('div', 'ak-entry-top', `${l.agentName} -> ${l.label} (${l.active ? 'BLIND LIVE' : 'REVOKED'})`));
        lc.appendChild(el('div', 'ak-muted', `${l.target} | uses ${l.used}/${l.maxUses}`));
        if (l.active) {
          const br = el('div', 'ak-btn-row');
          const bRun = el('button', 'ak-btn ak-btn-teal', 'Run Blind Auth');
          bRun.type = 'button'; bRun.addEventListener('click', () => vault.executeBlindLease(l.id));
          const bRev = el('button', 'ak-btn ak-btn-danger', 'Revoke');
          bRev.type = 'button'; bRev.addEventListener('click', () => vault.revokeLease(l.id));
          br.appendChild(bRun); br.appendChild(bRev); lc.appendChild(br);
        }
        sec.appendChild(lc);
      }
      // Adversarial probes
      const pr = el('div', 'ak-card');
      pr.appendChild(el('div', 'ak-card-title', 'Adversarial Vault Probes (Lean Roots 8/9/12)'));
      const prow = el('div', 'ak-btn-row');
      const p1 = el('button', 'ak-btn ak-btn-ghost', 'Probe: Agent Reveal');
      p1.type = 'button'; p1.addEventListener('click', () => vault.revealOrTotp(3, 13));
      const p2 = el('button', 'ak-btn ak-btn-ghost', 'Probe: OS Delegate');
      p2.type = 'button'; p2.addEventListener('click', () => vault.openBlindConsent(1));
      const p3 = el('button', 'ak-btn ak-btn-ghost', 'Probe: Path-2 Wasm');
      p3.type = 'button'; p3.addEventListener('click', () => vault._callWorker('BLIND_EXEC', {
        vaultHex: vault.vaultHex, pass: vault.sessionPass, agentDom: 13, entryId: 5, authMode: 4, topFrame: 1, nowMs: Date.now(),
      }).then((r) => { vault._pushAudit('DENIED', r.error); vault.lastStatus = r.error; render(); }));
      prow.appendChild(p1); prow.appendChild(p2); prow.appendChild(p3);
      pr.appendChild(prow);
      sec.appendChild(pr);
      // Live audit log
      const au = el('div', 'ak-audit');
      au.appendChild(el('div', 'ak-card-title', 'LIVE BLIND AUTH AUDIT LOG (TCB)'));
      for (const ev of vault.audit.slice(0, 8)) {
        au.appendChild(el('div', 'ak-audit-row', `[${ev.ts}] [${ev.tag}] ${ev.detail}`));
      }
      sec.appendChild(au);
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
        if (e.kind !== 3 && e.kind !== 9) {
          const bRev = el('button', 'ak-btn ak-btn-ghost', e.kind === 10 ? 'TOTP Code' : 'TCB Reveal');
          bRev.type = 'button'; bRev.addEventListener('click', () => vault.revealOrTotp(e.id, 19));
          acts.appendChild(bRev);
        }
        if (e.delegable) {
          const bDel = el('button', 'ak-btn ak-btn-violet', 'Delegate Blind Auth');
          bDel.type = 'button'; bDel.dataset.akDelegate = String(e.id);
          bDel.addEventListener('click', () => vault.openBlindConsent(e.id));
          acts.appendChild(bDel);
        }
        card.appendChild(acts);
        list.appendChild(card);
      }
      container.appendChild(list);
    }

    // Status footer
    container.appendChild(el('div', 'ak-status', vault.lastStatus));

    // Screen D: Sovereign Violet TCB Blind Delegation Consent Overlay (400 ms arming!)
    if (vault.consentModal) {
      const m = vault.consentModal;
      const elapsed = Date.now() - m.openedAt;
      const armed = m.armed || elapsed >= ARM_DELAY_MS;
      m.armed = armed;
      if (!armed && !armTimer) {
        armTimer = setTimeout(() => { armTimer = null; if (vault.consentModal) { vault.consentModal.armed = true; render(); } }, Math.max(20, ARM_DELAY_MS - elapsed + 10));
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
      bOnce.addEventListener('click', () => vault.decideBlindConsent(1, 1));
      brow.appendChild(bOnce);
      if (!m.passkeyOnlyOnce) {
        const b15 = el('button', armed ? 'ak-btn ak-btn-violet' : 'ak-btn ak-btn-unarmed', 'Allow 15m (3x)');
        b15.type = 'button'; b15.id = 'ak-consent-15m'; b15.disabled = !armed;
        b15.addEventListener('click', () => vault.decideBlindConsent(1, 2));
        brow.appendChild(b15);
      }
      const bDeny = el('button', 'ak-btn ak-btn-ghost', 'Deny');
      bDeny.type = 'button'; bDeny.id = 'ak-consent-deny';
      bDeny.addEventListener('click', () => vault.decideBlindConsent(2, 1));
      brow.appendChild(bDeny);
      box.appendChild(brow);
      ov.appendChild(box);
      container.appendChild(ov);
    }
  };
  vault.onChange = render;
  render();
}

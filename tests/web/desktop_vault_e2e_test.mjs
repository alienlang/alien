#!/usr/bin/env node
// tests/web/desktop_vault_e2e_test.mjs -- End-to-end T3-Wasm AlienKey Credential Vault &
// Blind Agent Auth verification (Node v24 against real dist/alien-os-desktop/vaultd.wasm
// and DesktopHostShim, plus static CSP/zero-innerHTML/budget/manifest invariants).
// Specification: docs/ALIEN-OS-VAULT-DESIGN.md Sections 1.2, 4, 5.2, 7, 8, 9 (Wave av-3).

import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';

import { AlienVaultBridge, mountAlienKeyPanel } from '../../examples/alien_os/desktop/web/desktop_vault_bridge.mjs';
import { DesktopHostShim, WasmDesktopKernel } from '../../examples/alien_os/desktop/web/desktop_host.mjs';

const REPO = process.cwd();
const DIST_DIR = process.env.ALIEN_DESKTOP_DIST || path.join(REPO, 'dist', 'alien-os-desktop');

let passed = 0;
async function test(name, fn) {
  await fn();
  passed++;
  console.log(`  [PASS] ${name}`);
}

const manifestPath = path.join(DIST_DIR, 'desktop_manifest.json');
assert.ok(fs.existsSync(manifestPath), `missing ${manifestPath}; run build_desktop.aln first`);
const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));

const vaultdPath = path.join(DIST_DIR, 'vaultd.wasm');
const vaultdBytes = fs.readFileSync(vaultdPath);
const akPath = path.join(DIST_DIR, 'alien_key.wasm');
const akBytes = fs.readFileSync(akPath);

function makeLocalFetch(overrideBytes = null) {
  return async (url) => {
    if (url === './vaultd.wasm') {
      const b = overrideBytes || vaultdBytes;
      return { ok: true, status: 200, arrayBuffer: async () => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength) };
    }
    return { ok: false, status: 404, arrayBuffer: async () => new ArrayBuffer(0) };
  };
}

await test('1. Manifest, budgets, 0-import vaultd.wasm, slim alien_key.wasm & preserved AOSD1', async () => {
  assert.equal(manifest.aosd1_digest, 'a7a2cdab9c62b4309ab039a16e5541c587d29e4e13209cf27117991d26b4deb4');
  assert.equal(manifest.kernel.exports.length, 18);
  assert.ok(manifest.kernel.gzip_bytes <= 600000, `kernel gz=${manifest.kernel.gzip_bytes}`);
  assert.equal(Object.keys(manifest.workers).length, 5);

  const vSpec = manifest.vaultd;
  assert.equal(vSpec.file, 'vaultd.wasm');
  assert.equal(vSpec.max_pages, 1024);
  assert.equal(vSpec.lazy, true);
  const vSha = crypto.createHash('sha256').update(vaultdBytes).digest('hex');
  assert.equal(vSpec.cid, vSha);
  const vGz = zlib.gzipSync(vaultdBytes, { level: 9 }).length;
  assert.ok(vGz <= 174080, `vaultd.wasm gz9 ${vGz} > 174080 (170 KiB)`);
  const vMod = new WebAssembly.Module(vaultdBytes);
  assert.equal(WebAssembly.Module.imports(vMod).length, 0, 'vaultd.wasm must have 0 Wasm imports');

  const akSpec = manifest.alien_key_worker;
  assert.equal(akSpec.file, 'alien_key.wasm');
  const akGz = zlib.gzipSync(akBytes, { level: 9 }).length;
  assert.ok(akGz <= 32768, `alien_key.wasm gz9 ${akGz} > 32768 (32 KiB)`);

  for (const asset of ['desktop_vault_bridge.mjs', 'desktop_vault_worker.mjs']) {
    const src = fs.readFileSync(path.join(DIST_DIR, asset), 'utf8').replace(/\/\/.*$/gm, '');
    assert.ok(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `forbidden HTML sink in ${asset}`);
    assert.ok(!/\b(eval|new\s+Function)\s*\(/.test(src), `forbidden eval/Function in ${asset}`);
  }
});

await test('2. Cold desktop boot performs ZERO vaultd.wasm fetches; tampered SHA-256 fails closed', async () => {
  const kBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_os_desktop.wasm'));
  const kern = new WasmDesktopKernel(new WebAssembly.Instance(new WebAssembly.Module(kBytes), {}));
  const shim = new DesktopHostShim(kern, { manifest });
  shim.bootDesktop(1280, 800, 1000);
  assert.equal(shim.alienVault.fetchCount, 0, 'cold boot must not fetch vaultd.wasm');

  const badBytes = Uint8Array.from(vaultdBytes);
  badBytes[badBytes.length - 1] ^= 1;
  const badVault = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(badBytes) });
  await assert.rejects(() => badVault.ensureLoaded(), /ERR_CORRUPT: vaultd\.wasm SHA-256 mismatch/);
});

await test('3. Real vaultd.wasm Argon2id(19456,2,1) production KDF genesis + unlock + wrong-pass reject', async () => {
  const vProd = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  const r0 = await vProd.unlockVault('Prod-Vault-Pass#42', { prodKdf: true, freshDemo: true });
  assert.equal(r0.ok, true, `prod unlock failed: ${r0.error}`);
  assert.equal(r0.entries.length, 6);
  assert.equal(vProd.fetchCount, 1);

  const savedHex = vProd.vaultHex;
  const savedAnc = vProd.anchorSha256;
  await vProd.onLockFence();
  assert.equal(vProd.locked, true);

  // Wrong passphrase MUST fail ERR_AUTH; right passphrase unlocks persisted AOSVLT1!
  vProd.vaultHex = savedHex; vProd.anchorSha256 = savedAnc;
  const bad = await vProd.unlockVault('Wrong-Passphrase!', { prodKdf: true });
  assert.equal(bad.ok, false);
  const ok2 = await vProd.unlockVault('Prod-Vault-Pass#42', { prodKdf: true });
  assert.equal(ok2.ok, true);
  assert.equal(ok2.entries.length, 6);
  await vProd.onLockFence();
});

await test('4. Root 8 reveal rules (dom=19 OK + TOTP; dom=13 agent, OS Wi-Fi & Passkey BLOCKED)', async () => {
  const v = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  const u = await v.unlockVault('AlienKey-Demo-2026!', { prodKdf: false, freshDemo: true });
  assert.equal(u.ok, true);
  // Entry 3 = GitHub Demo password, Entry 4 = GitHub 2FA TOTP, Entry 1 = OS Wi-Fi, Entry 6 = Bank Passkey
  const revSite = await v.revealOrTotp(3, 19);
  assert.equal(revSite.ok, true);
  assert.equal(revSite.value, 'Synth!Demo#2026');

  const revTotp = await v.revealOrTotp(4, 19);
  assert.equal(revTotp.ok, true);
  assert.match(revTotp.value, /^\d{6}$/);

  const revAgent = await v.revealOrTotp(3, 13);
  assert.equal(revAgent.ok, false, 'agent dom=13 must NEVER reveal password');

  const revOs = await v.revealOrTotp(1, 19);
  assert.equal(revOs.ok, false, 'OS Wi-Fi must NEVER reveal via Root 8');

  const revPk = await v.revealOrTotp(6, 19);
  assert.equal(revPk.ok, false, 'Passkey private key must NEVER reveal via Root 8');
  await v.onLockFence();
});

await test('5. Blind Agent Auth (400ms arming, CAT-OS block, zero plaintext/hash leak, Passkey sign_count+1, Attack Lab & Lock/SAK fence)', async () => {
  const kBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_os_desktop.wasm'));
  const kern = new WasmDesktopKernel(new WebAssembly.Instance(new WebAssembly.Module(kBytes), {}));
  const shim = new DesktopHostShim(kern, { manifest });
  shim.alienVault = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
  shim.bootDesktop(1280, 800, 1000);
  shim.unlockWithFixture('alien-demo-unlock', 1050);

  const v = shim.alienVault;
  await v.unlockVault('AlienKey-Demo-2026!', { prodKdf: false, freshDemo: true });
  // RT-02: ZERO master passphrase retained on main JS thread!
  assert.equal(v.sessionPass, undefined, 'master passphrase must NEVER be cached on main thread');

  // RT-01/02: Direct forged receipt & unleased blind exec MUST fail closed inside vaultd.wasm!
  for (const pid of ['agent-reveal', 'os-delegate', 'forged-receipt', 'unleased-blind', 'path2-wasm']) {
    const pr = await v.runVaultProbe(pid);
    assert.equal(pr.blocked, true, `vault probe ${pid} must be blocked inside vaultd.wasm`);
  }

  // CAT-OS delegation MUST fail closed
  const osDel = v.openBlindConsent(1);
  assert.equal(osDel.ok, false);

  // Site password delegation: pre-400ms blocked, Deny blocked, >= 400ms Allow 15m -> INJECTED_BLIND (0 secrets & 0 secret hashes!)
  const m1 = v.openBlindConsent(3);
  assert.equal(m1.ok, true);
  const early = await v.decideBlindConsent(1, 2, { forceElapsedMs: 120 });
  assert.equal(early.ok, false);
  const denied = await v.decideBlindConsent(2, 1, { forceElapsedMs: 500 });
  assert.equal(denied.ok, false);

  v.openBlindConsent(3);
  const okForm = await v.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
  assert.equal(okForm.ok, true);
  assert.equal(okForm.exec.status, 'INJECTED_BLIND');
  assert.equal(okForm.exec.mode, 'BROWSER_FORM');
  assert.ok(!JSON.stringify(okForm).includes('Synth!Demo#2026'), 'SECRET MUST NEVER LEAK TO AGENT');
  const secHash = crypto.createHash('sha256').update('Synth!Demo#2026').digest('hex');
  const blindHash = crypto.createHash('sha256').update('BLIND:Synth!Demo#2026').digest('hex');
  assert.notEqual(okForm.exec.receipt_hmac, secHash, 'receipt must NEVER equal sha256(secret)');
  assert.notEqual(okForm.exec.receipt_hmac, blindHash, 'receipt must NEVER equal sha256("BLIND:"||secret)');

  // Iframe hijack (topFrame = 0) blocked by Lean Root 12!
  const hij = await v.executeBlindLease(okForm.lease.id, { topFrame: 0 });
  assert.equal(hij.ok, false);

  // Passkey delegation: Allow Once ONLY + concurrent double-exec blocked + durable sign_count=1 + updated anchor_sha256!
  const mPk = v.openBlindConsent(6);
  assert.equal(mPk.ok, true);
  assert.equal(mPk.modal.passkeyOnlyOnce, true);
  const prevAnc = v.anchorSha256;
  const okPk = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
  assert.equal(okPk.ok, true);
  assert.equal(okPk.exec.mode, 'PASSKEY_ED25519');
  assert.equal(okPk.exec.sign_count, 1);
  assert.notEqual(v.anchorSha256, prevAnc, 'Passkey sign_count+1 must advance AOSVLT1 anchor');
  // Second execution on spent Allow-Once Passkey lease MUST fail closed inside vaultd.wasm!
  const pkReplay = await v.executeBlindLease(okPk.lease.id);
  assert.equal(pkReplay.ok, false, 'spent Allow-Once lease must reject 2nd use');

  // Path-2 HTTP header injection fails closed ERR_NOSYS on T3-Wasm and deactivates + revokes the lease!
  const mApi = v.openBlindConsent(5);
  assert.equal(mApi.ok, true);
  const resApi = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
  assert.equal(resApi.ok, false);
  assert.equal(resApi.lease.active, false);
  assert.match(resApi.exec.error, /ERR_NOSYS/);
  // Verify lease was also revoked inside vaultd.wasm!
  const apiReplay = await v._callWorker('BLIND_EXEC', { leaseId: resApi.lease.id, agentDom: 13, entryId: 5, authMode: 1, topFrame: 1 });
  assert.equal(apiReplay.ok, false);

  // Invalid scopeTier (99 or 0) MUST fail closed inside vaultd.wasm instead of silently upgrading to 15m/3x!
  const badTier99 = await v._callWorker('MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 99 });
  assert.equal(badTier99.ok, false);
  assert.match(badTier99.error, /ERR_ARG/);
  const badTier0 = await v._callWorker('MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 0 });
  assert.equal(badTier0.ok, false);

  // Desktop Lock / SAK immediately fences AlienKey (wipeAcked=true, locked=true, leases revoked!)
  shim.triggerSak(1);
  await new Promise((r) => setTimeout(r, 30));
  assert.equal(v.locked, true);
  assert.equal(v.wipeAcked, true);
  assert.equal(v.entries.length, 0);
  assert.equal(v.leases.filter((l) => l.active).length, 0);
  const postLock = await v.executeBlindLease(okForm.lease.id);
  assert.equal(postLock.ok, false);

  // RT-04: Tampered anchor mismatch MUST fail closed on unlock!
  const vRoll = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  vRoll.vaultHex = v.vaultHex;
  vRoll.anchorSha256 = '0'.repeat(64);
  const badAnc = await vRoll.unlockVault('AlienKey-Demo-2026!', { prodKdf: false });
  assert.equal(badAnc.ok, false, 'mismatched pinned anchor_sha256 must fail closed on unlock');
  await vRoll.onLockFence();
});

await test('6. Responsive AlienKey FMT-COMPACT budgets + 5-tab filter & Kill-All tap routing (1280x800 & 390x844)', async () => {
  const probe = `
(import os_vault_ui_abi :as vui)
(import alien_key_app :as ak)
(def main () -> i64
  (let* ((e1 (vui/make-vaultentrysummary 1 1 0 1 3 "Studio-5G" "" "os://wifi/studio-5g" "" nil 0 1000 0))
         (e2 (vui/make-vaultentrysummary 2 1 0 3 8 "GitHub" "octocat" "https://github.com" "/session" t 0 1001 1))
         (l1 (vui/make-vaultleasesummary 1 13 "alien-ai" 2 "GitHub" "https://github.com/session" 1 0 3 900000 t))
         (d0 (ak/alien-key-app-new 1280 800))
         (d1 (ak/alien-key-app-set-data d0 (list e1 e2) (list l1) nil 2))
         (d2 (ak/alien-key-app-set-screen d1 (ak/SCREEN-LEASES)))
         (d3 (ak/alien-key-app-set-consent d1 t "alien-ai (dom=13)" "https://github.com/session"))
         (m0 (ak/alien-key-app-new 390 844))
         (m1 (ak/alien-key-app-set-data m0 (list e1 e2) (list l1) nil 2))
         (m3 (ak/alien-key-app-set-consent m1 nil "alien-ai (dom=13)" "https://github.com/session"))
         ;; Verify 5-tab Sites mapping (idx=3 -> FILTER-SITE=3), non-overlapping Kill-All (y=800-80), and Screen D no-dismiss!
         (tap-site (ak/alien-key-app-handle-tap d1 850 760))
         (tap-kill (ak/alien-key-app-handle-tap d2 100 710))
         (tap-d3 (ak/alien-key-app-handle-tap d3 100 760))
         (ok (and (fx= (ak/alienkeyapp-filter tap-site) (ak/FILTER-SITE))
                  (null (ak/alienkeyapp-leases tap-kill))
                  (fx= (ak/alienkeyapp-screen tap-d3) (ak/SCREEN-CONSENT))
                  (fx<= (ak/alien-key-app-cmd-count d0) 48) (fx<= (len (ak/alien-key-app-build-frame d0)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count d1) 48) (fx<= (len (ak/alien-key-app-build-frame d1)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count d2) 48) (fx<= (len (ak/alien-key-app-build-frame d2)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count d3) 48) (fx<= (len (ak/alien-key-app-build-frame d3)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count m0) 48) (fx<= (len (ak/alien-key-app-build-frame m0)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count m1) 48) (fx<= (len (ak/alien-key-app-build-frame m1)) 3900)
                  (fx<= (ak/alien-key-app-cmd-count m3) 48) (fx<= (len (ak/alien-key-app-build-frame m3)) 3900))))
    (if ok 42 1)))
`;
  const tmp = path.join(REPO, 'examples', 'alien_os', 'desktop', 'apps', `_ak_ui_probe_${process.pid}.aln`);
  fs.writeFileSync(tmp, probe);
  try {
    const out = execFileSync('./build/alien', ['--lib-dir', 'lib', '--file', tmp, '--run', 'main'], {
      cwd: REPO, encoding: 'utf8',
    });
    assert.ok(out.trim().endsWith('42'), `FMT-COMPACT budget check failed: ${out}`);
  } finally {
    try { fs.unlinkSync(tmp); } catch (_) {}
  }
});

await test('7. lockEpoch/authEpoch fences, STORE-UNCERTAIN wipe, A/B localStorage reload & Web Crypto ERR_RNG fail-closed', async () => {
  const held = () => { let release; const p = new Promise((r) => { release = r; }); return { p, release }; };
  // 7a. Unlock in flight across desktop lock: stays locked with zero live worker/vmk_slot.
  const v1 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  const g1 = held();
  v1.ensureLoaded = async () => ({ ok: true });
  v1._callWorker = async () => { await g1.p; return { ok: true, entries: [{ id: 1 }], vault_gen: 1, vault_hex: 'aa', anchor_sha256: 'b'.repeat(64) }; };
  const pu = v1.unlockVault('pw', { freshDemo: true });
  await new Promise((r) => setTimeout(r, 5));
  await v1.onLockFence();
  g1.release();
  const ru = await pu;
  assert.equal(ru.ok, false);
  assert.equal(v1.locked, true);

  // 7b. Reveal in flight across lock + re-unlock: stale-epoch plaintext never lands in revealedMap.
  const v2 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  v2.locked = false; v2.vaultHex = 'aa';
  const g2 = held();
  let first = true;
  v2.ensureLoaded = async () => ({ ok: true });
  v2._callWorker = async (op) => {
    if (op === 'ISSUE_REVEAL_RECEIPT') return { ok: true, receipt_id: 1 };
    if (op === 'REVEAL_OR_TOTP' && first) { first = false; await g2.p; return { ok: true, value: 'STALE', kind: 8 }; }
    return { ok: true, entries: [], vault_gen: 2 };
  };
  const pr = v2.revealOrTotp(1, 19);
  await new Promise((r) => setTimeout(r, 5));
  await v2.onLockFence();
  const pu2 = v2.unlockVault('pw');
  g2.release();
  assert.equal((await pr).ok, false);
  await pu2;
  assert.equal(v2.revealedMap.has(1), false);
  await v2.onLockFence();

  // 7c. _persistAB failure (STORE-UNCERTAIN) immediately wipes live vmk_slot inside vaultd.wasm!
  const v3 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
  v3._persistAB = () => { v3.storeUncertain = true; return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN' }; };
  const r3 = await v3.unlockVault('AlienKey-Demo-2026!', { freshDemo: true });
  assert.equal(r3.ok, false);
  assert.equal(v3.locked, true);
  assert.equal(v3.loaded, false);
  assert.equal(v3.ownerLockHeld, false);

  // 7d. setAuthEpoch advancing mid-unlock immediately fences & wipes live vmk_slot!
  const v4 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
  await v4.ensureLoaded();
  const origRun = v4.inProc.run;
  v4.inProc.run = (msg) => { const r = origRun(msg); if (msg.op === 'INIT_DEMO') v4.setAuthEpoch(99); return r; };
  const r4 = await v4.unlockVault('AlienKey-Demo-2026!', { freshDemo: true });
  assert.equal(r4.ok, false);
  assert.equal(v4.locked, true);
  assert.equal(v4.loaded, false);
  const leak4 = origRun({ op: 'ISSUE_REVEAL_RECEIPT', entryId: 3 });
  assert.equal(leak4.ok, false, 'vmk_slot must be wiped when authEpoch advances mid-unlock');
  await v4.onLockFence();

  // 7e. localStorage A/B persistence preserves Passkey sign_count across page reload (UI unlock never passes freshDemo:!vaultHex).
  const bridgeSrc = fs.readFileSync(path.join(DIST_DIR, 'desktop_vault_bridge.mjs'), 'utf8');
  assert.ok(!bridgeSrc.includes('freshDemo: !vault.vaultHex'), 'UI unlock must not bypass _loadVerifiedAB on page reload');
  const lsMap = new Map();
  const prevLS = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
  try {
    Object.defineProperty(globalThis, 'localStorage', {
      value: {
        getItem: (k) => (lsMap.has(k) ? lsMap.get(k) : null),
        setItem: (k, val) => { lsMap.set(k, String(val)); },
        removeItem: (k) => { lsMap.delete(k); },
      },
      configurable: true, writable: true,
    });
    const va = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
    assert.equal((await va.unlockVault('AlienKey-Demo-2026!')).ok, true);
    va.openBlindConsent(6);
    const pk1 = await va.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
    assert.equal(pk1.ok, true);
    assert.equal(pk1.exec.sign_count, 1);
    await va.onLockFence();

    // Fresh bridge simulates full browser page reload: unlockVault(pass) must load persisted A/B image & continue at sign_count=2!
    const vb = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
    const ub = await vb.unlockVault('AlienKey-Demo-2026!');
    assert.equal(ub.ok, true);
    vb.openBlindConsent(6);
    const pk2 = await vb.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
    assert.equal(pk2.ok, true);
    assert.equal(pk2.exec.sign_count, 2, 'persisted A/B vault must preserve Passkey sign_count across reload');
    await vb.onLockFence();
  } finally {
    if (prevLS) Object.defineProperty(globalThis, 'localStorage', prevLS);
    else delete globalThis.localStorage;
  }

  // 7f. Web Crypto CSPRNG missing & empty inProc seedHex both fail closed with ERR_RNG!
  const v5 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch() });
  await v5.ensureLoaded();
  const rEmptySeed = v5.inProc.run({ op: 'INIT_DEMO', pass: 'pw', seedHex: '' });
  assert.equal(rEmptySeed.ok, false);
  assert.match(rEmptySeed.error, /ERR_RNG/);
  const desc = Object.getOwnPropertyDescriptor(globalThis, 'crypto');
  try {
    Object.defineProperty(globalThis, 'crypto', { value: {}, configurable: true, writable: true });
    const rNoRng = await v5._callWorker('INIT_DEMO', { pass: 'pw' });
    assert.equal(rNoRng.ok, false);
    assert.match(rNoRng.error, /ERR_RNG/);
  } finally {
    Object.defineProperty(globalThis, 'crypto', desc);
    await v5.onLockFence();
  }
});

await test('8. Dead Path-2 leases revoked in vaultd.wasm, blind-exec STORE-UNCERTAIN fence & UI-button reload', async () => {
  // 8a. Every failed first use (Path-2 ERR_NOSYS) also revokes inside vaultd.wasm: 5 in a row leave Root 10's
  //     per-agent active-lease quota free, so a later Path-1 consent still mints and runs.
  const v6 = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
  assert.equal((await v6.unlockVault('AlienKey-Demo-2026!', { freshDemo: true })).ok, true);
  for (let i = 0; i < 5; i++) {
    v6.openBlindConsent(5);
    const rp2 = await v6.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
    assert.equal(rp2.ok, false);
    assert.match(String(rp2.exec?.error || ''), /ERR_NOSYS/, `Path-2 consent ${i + 1} must reach blind exec`);
  }
  v6.openBlindConsent(3);
  assert.equal((await v6.decideBlindConsent(1, 1, { forceElapsedMs: 500 })).ok, true, 'dead leases must not hold quota');
  // 8b. _persistAB failure after a Passkey blind exec (new vault_hex) fences immediately: locked, unloaded, wiped.
  v6._persistAB = () => { v6.storeUncertain = true; return { ok: false, error: 'ERR_STATE: STORE-UNCERTAIN' }; };
  v6.openBlindConsent(6);
  assert.equal((await v6.decideBlindConsent(1, 1, { forceElapsedMs: 500 })).ok, false);
  assert.equal(v6.locked, true);
  assert.equal(v6.loaded, false);
  assert.equal(v6.inProc, null);
  // 8c. The real panel Unlock button (minimal DOM) reloads the persisted A/B vault: a reload continues sign_count
  //     and a wrong passphrase on reload is refused without replacing the vault.
  class El {
    constructor(t) { this.tagName = t; this.children = []; this.l = {}; this.dataset = {}; this.value = ''; this.id = ''; }
    appendChild(c) { this.children.push(c); return c; }
    removeChild(c) { this.children = this.children.filter((x) => x !== c); return c; }
    get firstChild() { return this.children[0] || null; }
    addEventListener(ev, fn) { (this.l[ev] ||= []).push(fn); }
  }
  const byId = (n, id) => { if (n.id === id) return n; for (const c of n.children) { const r = byId(c, id); if (r) return r; } return null; };
  const lsMap = new Map();
  const prevLS = Object.getOwnPropertyDescriptor(globalThis, 'localStorage');
  const prevDoc = Object.getOwnPropertyDescriptor(globalThis, 'document');
  try {
    Object.defineProperty(globalThis, 'localStorage', { value: { getItem: (k) => (lsMap.has(k) ? lsMap.get(k) : null),
      setItem: (k, val) => { lsMap.set(k, String(val)); }, removeItem: (k) => { lsMap.delete(k); } }, configurable: true, writable: true });
    Object.defineProperty(globalThis, 'document', { value: { createElement: (t) => new El(t) }, configurable: true, writable: true });
    const page = async (pass) => {
      const vp = new AlienVaultBridge({ manifest, fetchFn: makeLocalFetch(), testHarness: true });
      const root = new El('div');
      mountAlienKeyPanel(root, { input: { droppedUntrusted: 0 } }, vp, {});
      if (pass !== null) byId(root, 'ak-pass-input').value = pass;
      for (const fn of byId(root, 'ak-btn-unlock').l.click) fn({ isTrusted: true });
      await vp._opQueue;
      return vp;
    };
    const p1 = await page(null);
    assert.equal(p1.locked, false);
    p1.openBlindConsent(6);
    assert.equal((await p1.decideBlindConsent(1, 1, { forceElapsedMs: 500 })).exec.sign_count, 1);
    await p1.onLockFence();
    const anc1 = lsMap.get('alienkey.vault.anchor.v2');
    const pw = await page('not-the-passphrase');
    assert.equal(pw.locked, true, 'wrong passphrase on reload must not unlock');
    assert.equal(lsMap.get('alienkey.vault.anchor.v2'), anc1, 'wrong passphrase on reload must not replace the vault');
    await pw.onLockFence();
    const p2 = await page(null);
    assert.equal(p2.locked, false);
    p2.openBlindConsent(6);
    assert.equal((await p2.decideBlindConsent(1, 1, { forceElapsedMs: 500 })).exec.sign_count, 2, 'UI reload must load the persisted vault');
    await p2.onLockFence();
  } finally {
    if (prevLS) Object.defineProperty(globalThis, 'localStorage', prevLS); else delete globalThis.localStorage;
    if (prevDoc) Object.defineProperty(globalThis, 'document', prevDoc); else delete globalThis.document;
  }
});

await test('9. Real desktop_vault_worker.mjs enforces single-init and rejects invalid scopeTier (0/99/-1/undef/str)', async () => {
  const { pathToFileURL } = await import('node:url');
  const prevSelf = Object.getOwnPropertyDescriptor(globalThis, 'self');
  const fakeSelf = {};
  Object.defineProperty(globalThis, 'self', { value: fakeSelf, configurable: true, writable: true });
  const ports = [];
  try {
    const workerUrl = pathToFileURL(path.join(REPO, 'examples/alien_os/desktop/web/desktop_vault_worker.mjs')).href;
    await import(workerUrl);
    assert.equal(typeof fakeSelf.onmessage, 'function', 'worker must register self.onmessage');
    const wasm = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));
    const makeChan = () => {
      const ch = new MessageChannel();
      ports.push(ch.port1, ch.port2);
      const q = [];
      let waiters = [];
      ch.port1.onmessage = (ev) => { q.push(ev.data); const w = waiters; waiters = []; w.forEach((f) => f()); };
      const next = async (ms = 15000) => {
        const t0 = Date.now();
        while (q.length === 0) {
          if (Date.now() - t0 > ms) return { timeout: true };
          await new Promise((r) => { waiters.push(r); setTimeout(r, 25); });
        }
        return q.shift();
      };
      return { ch, next };
    };
    let rid = 1;
    const call = async (c, op, fields = {}, timeoutMs = 15000) => {
      const reqId = rid++;
      c.ch.port1.postMessage({
        reqId, op, bootId: 1, workerInc: 1, authEpoch: 1, lockEpoch: 1,
        seedHex: crypto.randomBytes(32).toString('hex'), prodKdf: false, ...fields,
      });
      for (;;) {
        const m = await c.next(timeoutMs);
        if (m.timeout || m.reqId === reqId) return m;
      }
    };
    // 9a. Initial worker INIT + unlock + valid/invalid scopeTier checks in real worker message loop.
    const a = makeChan();
    await fakeSelf.onmessage({
      data: { type: 'INIT_VAULT_WORKER', port: a.ch.port2, wasmBytes: new Uint8Array(wasm), bootId: 1, workerInc: 1, authEpoch: 1, lockEpoch: 1 },
    });
    const init1 = await a.next();
    assert.equal(init1.type, 'INIT_OK');
    const u = await call(a, 'INIT_DEMO', { pass: 'AlienKey-Demo-2026!' });
    assert.equal(u.ok, true);
    assert.equal((u.entries || []).length, 6);
    const m1 = await call(a, 'MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 1 });
    assert.equal(m1.ok, true);
    assert.equal(m1.max_uses, 1);
    const m2 = await call(a, 'MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 2 });
    assert.equal(m2.ok, true);
    assert.equal(m2.max_uses, 3);
    for (const badTier of [0, 99, -1, undefined, '2']) {
      const mb = await call(a, 'MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: badTier });
      assert.equal(mb.ok, false, `worker MINT_LEASE must reject scopeTier=${String(badTier)}`);
      assert.match(String(mb.error || ''), /ERR_ARG/, `scopeTier=${String(badTier)} must return ERR_ARG`);
    }
    // 9b. Second INIT_VAULT_WORKER on a fresh port must be ignored (no port hijack, unlocked state intact).
    const b = makeChan();
    await fakeSelf.onmessage({
      data: { type: 'INIT_VAULT_WORKER', port: b.ch.port2, wasmBytes: new Uint8Array(wasm), bootId: 1, workerInc: 1, authEpoch: 1, lockEpoch: 1 },
    });
    assert.equal((await b.next(300)).timeout, true, 'second INIT_VAULT_WORKER must not reply on new port');
    assert.equal((await call(b, 'ISSUE_REVEAL_RECEIPT', { entryId: 3 }, 300)).timeout, true, 'new port must not be adopted');
    const viaOld = await call(a, 'ISSUE_REVEAL_RECEIPT', { entryId: 3 });
    assert.equal(viaOld.ok, true, 'original port must remain active with unlocked state intact');
  } finally {
    for (const p of ports) { try { p.close(); } catch {} }
    if (prevSelf) Object.defineProperty(globalThis, 'self', prevSelf); else delete globalThis.self;
  }
});

console.log(`[PASS] desktop_vault_e2e_test: ${passed}/${passed} checks passed`);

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
import { pathToFileURL } from 'node:url';
import { execFileSync } from 'node:child_process';

import { AlienVaultBridge } from '../../examples/alien_os/desktop/web/desktop_vault_bridge.mjs';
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
  assert.equal(manifest.aosd1_digest, '6b929548896448ed7813e72fb87a847b696e8ab0f4173b92d51122515e042977');
  assert.equal(manifest.kernel.exports.length, 20);
  assert.ok(manifest.kernel.gzip_bytes <= 600000, `kernel gz=${manifest.kernel.gzip_bytes}`);
  assert.equal(Object.keys(manifest.workers).length, 6);

  const vSpec = manifest.vaultd;
  assert.equal(vSpec.file, 'vaultd.wasm');
  assert.equal(vSpec.max_pages, 2048);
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

  for (const asset of ['desktop_vault_bridge.mjs', 'desktop_vault_runtime.mjs', 'desktop_vault_ui.mjs', 'desktop_vault_worker.mjs']) {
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

  // Path-2 HTTP header injection fails closed ERR_NOSYS on T3-Wasm!
  const mApi = v.openBlindConsent(5);
  assert.equal(mApi.ok, true);
  const resApi = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
  assert.equal(resApi.ok, false);
  assert.match(resApi.exec.error, /ERR_NOSYS/);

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

// 7. Track M3: Split lazy zero-import vaultd_v2.wasm (<= 220 KiB gz9) & vaultd_pq.wasm (<= 160 KiB gz9)
//    with 0 cold fetches, SHA-256 tamper reject, live RK1/HW-UV1/Sync-Relay/Import/Backup & PQ ML-KEM/DSA!
await test('7. Split lazy 0-import vaultd_v2.wasm (<= 220 KiB) & vaultd_pq.wasm (<= 160 KiB) + tamper reject', async () => {
  const v2Spec = manifest.vaultd_v2;
  assert.ok(v2Spec && v2Spec.file === 'vaultd_v2.wasm' && v2Spec.lazy === true, 'manifest missing lazy vaultd_v2');
  assert.ok(v2Spec.gzip_bytes > 0 && v2Spec.gzip_bytes <= 225280, `vaultd_v2.wasm gz9 ${v2Spec.gzip_bytes} > 220 KiB`);
  const pqSpec = manifest.vaultd_pq;
  assert.ok(pqSpec && pqSpec.file === 'vaultd_pq.wasm' && pqSpec.lazy === true, 'manifest missing lazy vaultd_pq');
  assert.ok(pqSpec.gzip_bytes > 0 && pqSpec.gzip_bytes <= 163840, `vaultd_pq.wasm gz9 ${pqSpec.gzip_bytes} > 160 KiB`);

  const v2Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd_v2.wasm'));
  const pqBuf = fs.readFileSync(path.join(DIST_DIR, 'vaultd_pq.wasm'));
  assert.equal(crypto.createHash('sha256').update(v2Buf).digest('hex'), v2Spec.cid, 'vaultd_v2.wasm SHA-256 mismatch');
  assert.equal(crypto.createHash('sha256').update(pqBuf).digest('hex'), pqSpec.cid, 'vaultd_pq.wasm SHA-256 mismatch');
  assert.equal(WebAssembly.Module.imports(new WebAssembly.Module(v2Buf)).length, 0, 'vaultd_v2.wasm must have 0 imports');
  assert.equal(WebAssembly.Module.imports(new WebAssembly.Module(pqBuf)).length, 0, 'vaultd_pq.wasm must have 0 imports');

  let v2Fetches = 0, pqFetches = 0;
  const fetchAll = async (url) => {
    if (url.includes('vaultd_v2.wasm')) { v2Fetches++; return { ok: true, status: 200, arrayBuffer: async () => v2Buf.buffer.slice(v2Buf.byteOffset, v2Buf.byteOffset + v2Buf.byteLength) }; }
    if (url.includes('vaultd_pq.wasm')) { pqFetches++; return { ok: true, status: 200, arrayBuffer: async () => pqBuf.buffer.slice(pqBuf.byteOffset, pqBuf.byteOffset + pqBuf.byteLength) }; }
    const v1Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));
    return { ok: true, status: 200, arrayBuffer: async () => v1Buf.buffer.slice(v1Buf.byteOffset, v1Buf.byteOffset + v1Buf.byteLength) };
  };
  const v = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 7 });
  const u7 = await v.unlockVault('AlienKey-Demo-2026!', { freshDemo: true, prodKdf: false });
  assert.equal(u7.ok, true, `v2 test unlock failed: ${u7.error}`);
  assert.equal(v2Fetches, 0, 'v1 unlock must perform ZERO vaultd_v2.wasm fetches');
  assert.equal(pqFetches, 0, 'v1 unlock must perform ZERO vaultd_pq.wasm fetches');

  const r1 = await v.runV2Lab('rk1');
  assert.equal(r1.ok, true, `rk1 failed: ${r1.error}`);
  const r2 = await v.runV2Lab('hw_uv1');
  assert.equal(r2.ok, true, `hw_uv1 failed: ${r2.error}`);
  const r3 = await v.runV2Lab('sync_relay');
  assert.equal(r3.ok, true, `sync_relay failed: ${r3.error}`);
  assert.equal(pqFetches, 0, 'non-PQ v2 demos must perform ZERO vaultd_pq.wasm fetches');

  const r4 = await v.runV2Lab('pq_hybrid');
  assert.equal(r4.ok, true, `pq_hybrid failed: ${r4.error}`);
  assert.equal(r4.mlkem768_ek_bytes, 1184);
  assert.equal(r4.mldsa65_pk_bytes, 1952);
  assert.equal(r4.downgrade_blocked, true);
  assert.equal(r4.split_key_blocked, true);
  assert.equal(r4.data_frame_verified, true);
  assert.equal(r4.pq_ssh_mldsa65_ok, true);
  assert.equal(r4.pq_ssh_sig_bytes, 3309);
  assert.equal(pqFetches, 1, 'vaultd_pq.wasm must be fetched exactly once on PQ request');

  const csvSample = 'label,username,url,password,totp_uri\nGitLab,alice,https://gitlab.example/login,Pw#2026!,otpauth://totp/GL?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&algorithm=SHA256\n';
  const rImp = await v.runV2Lab('import_user', { importFormat: 'csv', importText: csvSample, includeSecrets: true });
  assert.equal(rImp.ok, true, `import_user failed: ${rImp.error}`);
  assert.equal(rImp.count, 2);
  assert.equal(rImp.entries[0].delegable, false);
  // Track R3-2 zero-plaintext boundary: main-thread runV2Lab NEVER receives secret or secret_hex even if requested!
  assert.equal(rImp.entries[0].secret, undefined, 'main-thread import_user must NEVER return plaintext secret');
  assert.equal(rImp.entries[0].secret_hex, undefined, 'main-thread import_user must NEVER return secret_hex');
  // Empty or short (<8) backup passphrase MUST fail closed (no hardcoded default passphrase!).
  const rExpEmpty = await v.runV2Lab('backup_export', { backupPass: '', importText: csvSample });
  assert.equal(rExpEmpty.ok, false, 'empty backup passphrase must fail closed');
  const rExpShort = await v.runV2Lab('backup_export', { backupPass: 'short', importText: csvSample });
  assert.equal(rExpShort.ok, false, 'short (<8) backup passphrase must fail closed');
  const rExp = await v.runV2Lab('backup_export', { sealMode: 'passphrase', backupPass: 'UserBkPass#2026', importText: csvSample });
  assert.equal(rExp.ok, true, `backup_export failed: ${rExp.error}`);
  assert.equal(rExp.seal_mode, 'passphrase_argon2id', 'backup_export must seal with user passphrase Argon2id');
  assert.ok(String(rExp.kdf || '').includes('19456'), 'backup_export must use real production 19456 KiB Argon2id');
  assert.equal(rExp.rk1_kit, '', 'passphrase-sealed backup must NEVER emit an unrelated RK1 kit');
  assert.equal(rExp.verified, false, 'passphrase export must honestly report verified=false without redundant 2nd Argon2id');
  assert.equal(rExp.exported_count, 2);
  const rExpRk = await v.runV2Lab('backup_export', { sealMode: 'rk1', importText: csvSample });
  assert.equal(rExpRk.ok, true, `rk1 backup_export failed: ${rExpRk.error}`);
  assert.equal(rExpRk.seal_mode, 'rk1_emergency_kit');
  assert.equal(rExpRk.verified, true);
  assert.ok(rExpRk.rk1_kit.startsWith('AOSVLT-RK1-'), 'RK1-sealed backup must emit its matching RK1 kit');
  assert.equal(rExpRk.restored_count, rExpRk.exported_count);
  assert.equal(v2Fetches, 1, 'vaultd_v2.wasm must be fetched exactly once and cached');
  await v.onLockFence();
  assert.equal(r1.typo_blocked, true); assert.equal(r1.cat_os_blocked, true); assert.equal(r1.delegable_zero, true);
  assert.equal(r2.header_tag_verified, true); assert.equal(r2.passkey_flags, 5); assert.equal(r2.uv_copy_replay_blocked, true);
  assert.equal(r3.relay_zero_plaintext, true); assert.equal(r3.converged, true); assert.equal(r3.x25519_revoke_blocked, true);

  // Tampered vaultd_v2.wasm & vaultd_pq.wasm MUST both fail SHA-256 check closed!
  const badBuf = Buffer.from(v2Buf); badBuf[badBuf.length - 1] ^= 0xff;
  const vBad = new AlienVaultBridge({
    manifest,
    fetchFn: async () => ({ ok: true, status: 200, arrayBuffer: async () => badBuf.buffer.slice(badBuf.byteOffset, badBuf.byteOffset + badBuf.byteLength) }),
    bootId: 8,
  });
  let badErr = '';
  try { await vBad.ensureV2Loaded(); } catch (e) { badErr = String(e.message || e); }
  assert.ok(badErr.includes('SHA-256 mismatch'), `expected v2 SHA-256 tamper rejection, got: ${badErr}`);
  let badPqErr = '';
  try { await vBad.ensurePqLoaded(); } catch (e) { badPqErr = String(e.message || e); }
  assert.ok(badPqErr.includes('SHA-256 mismatch'), `expected pq SHA-256 tamper rejection, got: ${badPqErr}`);
});

// 8. Adversarial v2 Lab races: single-flight ensureV2Loaded, unknown demoKind before fetch, lock-fence mid-fetch & worker wipe.
await test('8. Adversarial v2 Lab hardening (single-flight fetch, unknown demoKind pre-fetch reject, lock-fence race)', async () => {
  const v2Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd_v2.wasm'));
  const v1Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));

  // 8a. Concurrent ensureV2Loaded() MUST single-flight to exactly 1 fetch.
  let concFetches = 0;
  let releaseFetch = null;
  const vConc = new AlienVaultBridge({
    manifest,
    fetchFn: async () => {
      concFetches++;
      await new Promise((r) => { releaseFetch = r; });
      return { ok: true, status: 200, arrayBuffer: async () => v2Buf.buffer.slice(v2Buf.byteOffset, v2Buf.byteOffset + v2Buf.byteLength) };
    },
    bootId: 9,
  });
  const pA = vConc.ensureV2Loaded();
  const pB = vConc.ensureV2Loaded();
  await new Promise((r) => setTimeout(r, 10));
  releaseFetch();
  const [resA, resB] = await Promise.all([pA, pB]);
  assert.equal(concFetches, 1, `concurrent ensureV2Loaded fetched ${concFetches} times (expected 1)`);
  assert.equal(resA.cid, resB.cid);

  // 8b. Invalid demoKind MUST reject before fetching vaultd_v2.wasm.
  let raceFetches = 0;
  let releaseV2 = null;
  const fetchRace = async (url) => {
    if (url.includes('vaultd_v2.wasm')) {
      raceFetches++;
      await new Promise((r) => { releaseV2 = r; });
      return { ok: true, status: 200, arrayBuffer: async () => v2Buf.buffer.slice(v2Buf.byteOffset, v2Buf.byteOffset + v2Buf.byteLength) };
    }
    return { ok: true, status: 200, arrayBuffer: async () => v1Buf.buffer.slice(v1Buf.byteOffset, v1Buf.byteOffset + v1Buf.byteLength) };
  };
  const vRace = new AlienVaultBridge({ manifest, fetchFn: fetchRace, bootId: 10 });
  const u10 = await vRace.unlockVault('AlienKey-Demo-2026!', { freshDemo: true, prodKdf: false });
  assert.equal(u10.ok, true);
  const badKind = await vRace.runV2Lab('__proto__');
  assert.equal(badKind.ok, false);
  assert.ok(String(badKind.error).includes('ERR_NOSYS'));
  assert.equal(raceFetches, 0, 'invalid demoKind must NOT trigger vaultd_v2.wasm fetch');

  // 8c. Lock fence firing while ensureV2Loaded() is awaiting MUST abort runV2Lab without populating v2Results!
  const pRun = vRace.runV2Lab('rk1');
  await new Promise((r) => setTimeout(r, 10));
  assert.equal(raceFetches, 1);
  await vRace.onLockFence();
  releaseV2();
  const rCancelled = await pRun;
  assert.equal(rCancelled.ok, false, 'runV2Lab must fail closed when lock fence fires mid-fetch');
  assert.ok(String(rCancelled.error).includes('ERR_REVOKED'), `expected ERR_REVOKED, got ${rCancelled.error}`);
  assert.equal(vRace.locked, true);
  assert.equal(vRace.v2Results.rk1, null, 'locked vault must not retain v2Results after lock fence');
});

// 9. Track M4 Production CRUD + Awaited Persistence Across Reload + Generator + Health + Master Pass Rotation + Web Red-Team Regressions!
await test('9. Track M4 Interactive CRUD, awaited reload persistence, CSPRNG gen, health, pass rotation & red-team fences', async () => {
  const store = new Map();
  const prevLS = globalThis.localStorage;
  globalThis.localStorage = {
    getItem: (k) => (store.has(k) ? store.get(k) : null),
    setItem: (k, v) => { store.set(k, String(v)); },
    removeItem: (k) => { store.delete(k); },
  };
  try {
    const v1Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));
    const fetchV1 = async () => ({ ok: true, status: 200, arrayBuffer: async () => v1Buf.buffer.slice(v1Buf.byteOffset, v1Buf.byteOffset + v1Buf.byteLength) });

    // Session 1: genesis + generate password + add entry + health audit + rotate passphrase + lock!
    const v1 = new AlienVaultBridge({ manifest, fetchFn: fetchV1, bootId: 11, testHarness: true });
    const u1 = await v1.unlockVault('InitialPass#1', { prodKdf: false });
    assert.equal(u1.ok, true, `init failed: ${u1.error}`);
    const gpw = await v1.generatePassword(24);
    assert.equal(gpw.ok, true); assert.equal(gpw.password.length, 24);
    const added = await v1.addEntry({ catId: 3, label: 'Stripe Prod', username: 'ops@alien.dev', url: 'https://stripe.com', secret: gpw.password });
    assert.equal(added.ok, true, `addEntry failed: ${added.error}`);
    assert.ok(added.vaultGen > u1.vaultGen, 'vaultGen must advance on addEntry');
    const hlth = await v1.runHealthAudit();
    assert.equal(hlth.ok, true); assert.equal(hlth.total, 7);
    // OS Wi-Fi entry #1 MUST NOT be deletable; added entry MUST be persisted across reload!
    const delOs = await v1.deleteEntry(1);
    assert.equal(delOs.ok, false, 'CAT-OS entry must not be deletable');
    // Rotate master passphrase: wrong old pass fails, right old pass succeeds, upgrades to prod KDF & scrubs stale slot!
    const rotBad = await v1.rotatePassphrase('WrongOldPass', 'RotatedPass#2026!');
    assert.equal(rotBad.ok, false);
    const rotOk = await v1.rotatePassphrase('InitialPass#1', 'RotatedPass#2026!');
    assert.equal(rotOk.ok, true, `rotatePassphrase failed: ${rotOk.error}`);
    assert.equal(rotOk.prodKdf, true, 'rotatePassphrase must upgrade legacy test-KDF vault to prod Argon2id');
    assert.match(rotOk.auditHead || '', /^[0-9a-f]{64}$/, 'rotatePassphrase must return updated auditHead');
    assert.equal(store.get('alienkey.vault.slot0.v2'), store.get('alienkey.vault.slot1.v2'), 'rotatePassphrase must scrub stale A/B slot');
    await v1.onLockFence();

    // Session 2 (simulating FULL PAGE RELOAD): fresh AlienVaultBridge loads persisted A/B store!
    const v2 = new AlienVaultBridge({ manifest, fetchFn: fetchV1, bootId: 12, testHarness: true });
    const oldFail = await v2.unlockVault('InitialPass#1');
    assert.equal(oldFail.ok, false, 'old master passphrase must fail after rotation');
    const u2 = await v2.unlockVault('RotatedPass#2026!');
    assert.equal(u2.ok, true, `reload unlock failed: ${u2.error}`);
    const found = u2.entries.find((e) => e.label === 'Stripe Prod');
    assert.ok(found, 'added entry MUST survive full page reload!');

    // R415 regression: quote/backslash secret round-trips faithfully through qstr JSON escaping + deleteEntry cleans up consent/leases!
    const spSecret = 'Pass\\Slash"Quote#2026';
    const spAdd = await v2.addEntry({ catId: 3, label: 'Quoted Key', username: 'ops', url: 'https://ml.example', secret: spSecret });
    assert.equal(spAdd.ok, true, `quoted addEntry failed: ${spAdd.error}`);
    const spRev = await v2.revealOrTotp(spAdd.entryId, 19);
    assert.equal(spRev.ok, true, `quoted reveal failed: ${spRev.error}`);
    assert.equal(spRev.value, spSecret, 'revealed secret must preserve quotes and backslashes');
    v2.openBlindConsent(spAdd.entryId);
    assert.equal(v2.consentModal?.entry?.id, spAdd.entryId);
    const spDel = await v2.deleteEntry(spAdd.entryId);
    assert.equal(spDel.ok, true);
    assert.equal(v2.consentModal, null, 'deleteEntry must clear pending consentModal for deleted entry');

    const delOk = await v2.deleteEntry(found.id);
    assert.equal(delOk.ok, true, `deleteEntry failed: ${delOk.error}`);
    assert.ok(!delOk.entries.find((e) => e.label === 'Stripe Prod'), 'deleted entry removed');

    // R415 regression: _persistAB failure during addEntry must lock & wipe immediately (zero split-brain)!
    const origSetItem = globalThis.localStorage.setItem;
    globalThis.localStorage.setItem = () => { throw new Error('QuotaExceededError'); };
    try {
      const failAdd = await v2.addEntry({ catId: 3, label: 'OOM Entry', username: 'u', url: 'https://oom.example', secret: 'Secret#123456' });
      assert.equal(failAdd.ok, false, 'addEntry must fail when storage write throws');
      assert.equal(v2.storeUncertain, true, 'failed _persistAB must set storeUncertain');
      assert.equal(v2.locked, true, 'failed _persistAB must immediately lock & wipe worker (no split-brain)');
      const postUncRev = await v2.revealOrTotp(3, 19);
      assert.equal(postUncRev.ok, false, 'reveal must fail closed when storeUncertain');
    } finally {
      globalThis.localStorage.setItem = origSetItem;
    }

    // R415 regression: production KDF vault must reject rotatePassphrase downgrade to prodKdf=false inside vaultd.wasm!
    const vProdRot = new AlienVaultBridge({ manifest, fetchFn: fetchV1, bootId: 13, testHarness: true });
    store.clear();
    const uProd = await vProdRot.unlockVault('Prod-Rotate-Pass#1', { prodKdf: true, freshDemo: true });
    assert.equal(uProd.ok, true);
    const dgRes = await vProdRot.rotatePassphrase('Prod-Rotate-Pass#1', 'Prod-Rotate-Pass#2', { prodKdf: false });
    assert.equal(dgRes.ok, false, 'vaultd.wasm must reject KDF downgrade on rotatePassphrase');
    assert.match(String(dgRes.error), /ERR_POLICY/);
    await vProdRot.onLockFence();

    // Red-team regression: setAuthEpoch MUST reject ABA (decreasing epoch) and strictly fence!
    const vEp = new AlienVaultBridge({ manifest, fetchFn: fetchV1, bootId: 14, testHarness: true });
    await vEp.unlockVault('Prod-Rotate-Pass#1', { prodKdf: true });
    const epBefore = vEp.authEpoch;
    vEp.setAuthEpoch(epBefore + 1);
    assert.equal(vEp.authEpoch, epBefore + 1);
    assert.equal(vEp.locked, true, 'setAuthEpoch must fence immediately');
    vEp.setAuthEpoch(epBefore);
    assert.equal(vEp.authEpoch, epBefore + 1, 'setAuthEpoch must reject ABA downgrade');
    await vEp.onLockFence();
  } finally {
    globalThis.localStorage = prevLS;
  }
});

// 10. Track R2-3: In-place Edit Entry (with audit_head + lease revoke + reload survival),
//     Live CSV & encrypted .aosvltbk1 File Import into Vault, and WebAuthn V18 create()+get() + Blind SSH Lab!
await test('10. Track R2-3 Edit Entry, CSV/.aosvltbk1 live vault import, auditHead & WebAuthn+Blind SSH Lab', async () => {
  const v1Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));
  const v2Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd_v2.wasm'));
  const fetchAll = async (url) => {
    const buf = url.includes('vaultd_v2.wasm') ? v2Buf : v1Buf;
    return { ok: true, status: 200, arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) };
  };
  const store = new Map();
  const prevLS = globalThis.localStorage;
  globalThis.localStorage = {
    getItem: (k) => (store.has(k) ? store.get(k) : null),
    setItem: (k, val) => { store.set(k, String(val)); },
    removeItem: (k) => { store.delete(k); },
  };
  try {
    const v = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 20, testHarness: true });
    const u0 = await v.unlockVault('R2EditPass#2026', { freshDemo: true });
    assert.equal(u0.ok, true);
    assert.match(u0.auditHead || '', /^[0-9a-f]{64}$/, 'unlock must return cryptographic 64-hex auditHead');

    // Add entry, then Edit in-place (new label + new secret), verify auditHead advances & CAT-OS/Passkey edit blocked!
    const addR = await v.addEntry({ catId: 3, label: 'Linear App', username: 'dev@alien.dev', url: 'https://linear.app', secret: 'OldSecret#1' });
    assert.equal(addR.ok, true);
    const edR = await v.editEntry(addR.entryId, { label: 'Linear Workspace', username: 'eng@alien.dev', url: 'https://linear.app', secret: 'NewSecret#999!' });
    assert.equal(edR.ok, true, `editEntry failed: ${edR.error}`);
    assert.notEqual(edR.auditHead, addR.auditHead, 'auditHead must advance on editEntry');
    const revEd = await v.revealOrTotp(addR.entryId, 19);
    assert.equal(revEd.ok, true);
    assert.equal(revEd.value, 'NewSecret#999!', 'revealed secret must match edited secret');
    const edOs = await v.editEntry(1, { label: 'HackWiFi', username: 'x', url: 'os://wifi/hack', secret: 'x' });
    assert.equal(edOs.ok, false, 'CAT-OS entry must refuse in-place edit');
    const edPk = await v.editEntry(6, { label: 'HackPK', username: 'x', url: 'https://bank.example', secret: 'x' });
    assert.equal(edPk.ok, false, 'Passkey entry must refuse in-place edit');

    // Live CSV import + real encrypted .aosvltbk1 export -> restore into live vault!
    const csvTxt = 'label,username,url,password,totp_uri\nFigma,design@alien.dev,https://figma.com,FigmaPass#2026!,\n';
    const impCsv = await v.importIntoLiveVault('csv', csvTxt);
    assert.equal(impCsv.ok, true, `CSV live import failed: ${impCsv.error}`);
    assert.equal(impCsv.importedCount, 1);
    assert.ok(impCsv.entries.some((e) => e.label === 'Figma'), 'imported CSV entry must appear in live vault');

    const expR = await v.runV2Lab('backup_export', { sealMode: 'passphrase', backupPass: 'BkFilePass#9', importText: 'label,username,url,password,totp_uri\nVercel,ops@alien.dev,https://vercel.com,VercelPass#77!,\n' });
    assert.equal(expR.ok, true);
    const badBk = await v.importIntoLiveVault('aosvltbk1', expR.backup_hex, 'WrongPass#0');
    assert.equal(badBk.ok, false, 'wrong passphrase on .aosvltbk1 import must fail closed');
    const impBk = await v.importIntoLiveVault('aosvltbk1', expR.backup_hex, 'BkFilePass#9');
    assert.equal(impBk.ok, true, `.aosvltbk1 live import failed: ${impBk.error}`);
    assert.equal(impBk.importedCount, 1);
    const vercelEnt = impBk.entries.find((e) => e.label === 'Vercel');
    assert.ok(vercelEnt, 'restored .aosvltbk1 entry must appear in live vault');
    assert.equal(vercelEnt.delegable, false, 'imported/restored entries MUST enforce delegable=0');

    // Live WebAuthn V18 create()+get() & Blind SSH Agent Lab inside vaultd_v2.wasm!
    const waSsh = await v.runV2Lab('webauthn_ssh');
    assert.equal(waSsh.ok, true, `webauthn_ssh lab failed: ${waSsh.error}`);
    assert.equal(waSsh.webauthn_create_a_flags, 0x41);
    assert.equal(waSsh.webauthn_create_b_flags, 0x45);
    assert.equal(waSsh.webauthn_uv_replay_blocked, true);
    assert.equal(waSsh.webauthn_get_sc, 1);
    assert.equal(waSsh.ssh_alg, 'ssh-ed25519');
    assert.ok(waSsh.ssh_fp.startsWith('SHA256:') && !waSsh.ssh_fp.includes('-') && !waSsh.ssh_fp.includes('_'));
    assert.equal(waSsh.ssh_verified, true);
    assert.equal(waSsh.ssh_replay_blocked, true);
    assert.equal(waSsh.ssh_agent_blocked, true);
    await v.onLockFence();

    // Reload persistence: edited entry + imported CSV + restored .aosvltbk1 ALL survive reload!
    const vRel = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 21, testHarness: true });
    const uRel = await vRel.unlockVault('R2EditPass#2026');
    assert.equal(uRel.ok, true);
    assert.ok(uRel.entries.some((e) => e.label === 'Linear Workspace'), 'edited entry must survive reload');
    assert.ok(uRel.entries.some((e) => e.label === 'Figma'), 'CSV-imported entry must survive reload');
    assert.ok(uRel.entries.some((e) => e.label === 'Vercel'), '.aosvltbk1-restored entry must survive reload');
    await vRel.onLockFence();
  } finally {
    globalThis.localStorage = prevLS;
  }
});

// 11. Track R3 + R438 Adversarial Regressions: default prod Argon2id, Wasm-enforced 400ms scope-bound HMAC consent token,
//     binary TOTP seed (0xFF bytes) round-trip, live vault export (Pass + RK1) & header-flag restore, CAT-OS add reject,
//     URL+path canonicalization, TOTP raw-edit refusal, Passkey auditHead, revokeLease+lockFence non-brick,
//     live post-rotate VMK' + prod->prod 19.5 MiB rotation, and headless DOM file-DoS / lock-fence / XSS safety!
await test('11. Track R3+R438 hardening (prod KDF, Wasm consent, binary TOTP, live RK1/Pass export, URL canon, UI DoS)', async () => {
  const v1Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm'));
  const v2Buf = fs.readFileSync(path.join(DIST_DIR, 'vaultd_v2.wasm'));
  const fetchAll = async (url) => {
    const buf = url.includes('vaultd_v2.wasm') ? v2Buf : v1Buf;
    return { ok: true, status: 200, arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) };
  };
  const store = new Map();
  const prevLS = globalThis.localStorage;
  globalThis.localStorage = {
    getItem: (k) => (store.has(k) ? store.get(k) : null),
    setItem: (k, val) => { store.set(k, String(val)); },
    removeItem: (k) => { store.delete(k); },
  };
  try {
    // 11a. Fresh persisted vault defaults to REAL production Argon2id (19456 KiB, t=2, p=1) without passing prodKdf!
    const v = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 30, testHarness: true });
    const u0 = await v.unlockVault('RealProdMaster#2026!');
    assert.equal(u0.ok, true, `default prod unlock failed: ${u0.error}`);
    assert.equal(u0.prodKdf, true, 'fresh persisted vault MUST default to real production Argon2id');

    // 11b. Wasm-enforced consent token + 400ms arming delay + scope binding (agentDom/authMode/maxTier) inside vaultd.wasm!
    const noCons = await v._callWorker('MINT_LEASE', { agentDom: 13, entryId: 3, authMode: 1, scopeTier: 2 }, v.lockEpoch, v.authEpoch, false);
    assert.equal(noCons.ok, false, 'MINT_LEASE without Wasm consent token MUST fail closed');
    const begEarly = await v._callWorker('BEGIN_CONSENT', { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1 }, v.lockEpoch, v.authEpoch, false);
    assert.equal(begEarly.ok, true);
    const earlyWasm = await v._callWorker('MINT_LEASE', {
      agentDom: 13, entryId: 3, authMode: 1, scopeTier: 1,
      consentId: begEarly.consent_id, consentToken: begEarly.consent_token, _testAdvanceMs: 100,
    }, v.lockEpoch, v.authEpoch, false);
    assert.equal(earlyWasm.ok, false, 'MINT_LEASE before 400ms arming delay MUST fail closed INSIDE vaultd.wasm');
    assert.match(String(earlyWasm.error), /ERR_ARMING/);
    const escTier = await v._callWorker('MINT_LEASE', {
      agentDom: 13, entryId: 3, authMode: 1, scopeTier: 2,
      consentId: begEarly.consent_id, consentToken: begEarly.consent_token, _testAdvanceMs: 500,
    }, v.lockEpoch, v.authEpoch, false);
    assert.equal(escTier.ok, false, 'escalating tier-1 consent token to tier-2 MUST fail closed inside vaultd.wasm');
    const noRevCons = await v._callWorker('ISSUE_REVEAL_RECEIPT', { entryId: 3, consentId: 99, consentToken: '0'.repeat(64) }, v.lockEpoch, v.authEpoch, false);
    assert.equal(noRevCons.ok, false, 'ISSUE_REVEAL_RECEIPT with forged consent token MUST fail closed');

    // 11c. CAT-OS addEntry blocked; editEntry canonicalizes URL+path, rejects userinfo/long-username/raw-TOTP-overwrite!
    const addOs = await v.addEntry({ catId: 1, label: 'RogueOS', username: 'root', url: 'os://wifi/evil', secret: 'x' });
    assert.equal(addOs.ok, false, 'CAT-OS entry creation from UI MUST be blocked inside vaultd.wasm');
    const edUrl = await v.editEntry(3, { label: 'GitLab Demo', username: 'alice', url: 'https://gitlab.example/login', secret: '' });
    assert.equal(edUrl.ok, true, `editEntry URL change failed: ${edUrl.error}`);
    const e3 = edUrl.entries.find((x) => x.id === 3);
    assert.equal(e3.target, 'https://gitlab.example');
    assert.equal(e3.path, '/login', 'editEntry must canonicalize URL+path cleanly');
    const edBadUrl = await v.editEntry(3, { label: 'GH Bad', username: 'octo', url: 'https://evil@gitlab.com/login', secret: '' });
    assert.equal(edBadUrl.ok, false, 'editEntry must reject non-canonical userinfo URL');
    const edLongUsr = await v.editEntry(3, { label: 'GH LongUsr', username: 'U'.repeat(200), url: 'https://gitlab.com', secret: '' });
    assert.equal(edLongUsr.ok, false, 'editEntry must reject >128 B username without silent truncation');
    const edTotpSec = await v.editEntry(4, { label: 'GH 2FA', username: 'octo', url: 'https://github.com', secret: 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP' });
    assert.equal(edTotpSec.ok, false, 'editEntry must refuse raw text secret overwrite on SITE-TOTP');

    // 11d. Passkey blind_exec advances live bridge auditHead + Chrome CSV & binary 0xFF TOTP lossless Worker import!
    const ahBeforePk = v.auditHead;
    v.openBlindConsent(6);
    const pkRes = await v.decideBlindConsent(1, 1, { forceElapsedMs: 500 });
    assert.equal(pkRes.ok, true);
    assert.notEqual(v.auditHead, ahBeforePk, 'Passkey blind_exec must advance bridge auditHead');
    assert.equal(v.getRedactedSnapshot().auditHead, v.auditHead, 'getRedactedSnapshot must expose live auditHead');
    const chromeCsv = 'name,url,username,password,totp\nChromeSite,https://chrome.example/login,bob,ChrPass#2026!,otpauth://totp/Chrome?secret=77777777777777777777777777777777&algorithm=SHA256&digits=6&period=30\n';
    const impCh = await v.importIntoLiveVault('csv', chromeCsv);
    assert.equal(impCh.ok, true, `Chrome CSV + binary TOTP import failed: ${impCh.error}`);
    assert.equal(impCh.importedCount, 2, 'Chrome CSV must import both SITE-PASSWORD and SITE-TOTP');
    const chSite = impCh.entries.find((x) => x.label === 'ChromeSite');
    assert.equal(chSite?.path, '/login', 'live import must preserve URL path');
    const totpEnt = impCh.entries.find((x) => x.kind === 10 && x.target === 'https://chrome.example');
    assert.ok(totpEnt && totpEnt.delegable === false, 'imported TOTP must preserve kind=10 and delegable=0');
    assert.equal(v.openBlindConsent(chSite.id).ok, false, 'imported delegable=false entry must refuse blind delegation');
    const revTotp = await v.revealOrTotp(totpEnt.id, 19);
    assert.equal(revTotp.ok, true, `binary-seed TOTP code generation failed: ${revTotp.error}`);
    assert.equal(revTotp.kind, 10);
    assert.match(revTotp.value, /^[0-9]{6}$/, 'imported binary-seed TOTP must generate valid 6-digit RFC 6238 code');

    // 11e. Main-thread backup_restore_file is blocked (zero-plaintext boundary); LIVE vault export (Pass + RK1) restores cleanly!
    const directRest = await v.runV2Lab('backup_restore_file', { backupHex: '00', backupKey: 'x' });
    assert.equal(directRest.ok, false, 'main-thread backup_restore_file MUST fail closed');
    const liveExpPass = await v.exportLiveBackup({ sealMode: 'passphrase', backupPass: 'LiveBackup#2026!' });
    assert.equal(liveExpPass.ok, true, `live passphrase backup failed: ${liveExpPass.error}`);
    assert.equal(liveExpPass.rk1_kit, '', 'live passphrase backup must NOT emit unrelated RK1 kit');
    assert.ok(liveExpPass.exported_count >= 3, 'live backup must export actual live vault entries');
    const liveExpRk = await v.exportLiveBackup({ sealMode: 'rk1' });
    assert.equal(liveExpRk.ok, true, `live RK1 backup failed: ${liveExpRk.error}`);
    assert.ok(liveExpRk.rk1_kit.startsWith('AOSVLT-RK1-'), 'live RK1 backup must emit matching RK1 kit');

    // 11f. revokeLease racing with onLockFence MUST NOT permanently brick storeUncertain!
    v.openBlindConsent(3);
    const formL = await v.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
    assert.equal(formL.ok, true);
    const [revRace] = await Promise.all([v.revokeLease(formL.lease.id), v.onLockFence()]);
    assert.equal(revRace.ok, true);
    assert.equal(v.storeUncertain, false, 'revokeLease + onLockFence race must NEVER brick storeUncertain');

    // 11g. Restore BOTH live backups (passphrase & whitespace-padded RK1) into a brand-new vault + live post-rotate VMK' + prod->prod rotate!
    store.clear();
    const vFresh = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 31, testHarness: true });
    const uFresh = await vFresh.unlockVault('FreshRestore#2026!', { freshDemo: true, prodKdf: false });
    assert.equal(uFresh.ok, true, `uFresh unlock failed: ${uFresh.error}`);
    const rFromPass = await vFresh.importIntoLiveVault('aosvltbk1', liveExpPass.backup_hex, 'LiveBackup#2026!');
    assert.equal(rFromPass.ok, true, `live passphrase backup restore failed: ${rFromPass.error}`);
    assert.ok(rFromPass.entries.some((x) => x.label === 'ChromeSite'), 'restored passphrase backup must include live vault entries');
    const rFromRk = await vFresh.importIntoLiveVault('aosvltbk1', liveExpRk.backup_hex, `  ${liveExpRk.rk1_kit}\n`);
    assert.equal(rFromRk.ok, true, `whitespace-padded live RK1 backup restore failed: ${rFromRk.error}`);
    assert.ok(rFromRk.importedCount >= 3, 'matching RK1 kit MUST decrypt and restore live RK1 backup');

    vFresh.openBlindConsent(3);
    const lBef = await vFresh.decideBlindConsent(1, 2, { forceElapsedMs: 500 });
    assert.equal(lBef.ok, true);
    const rotRev = await vFresh.rotatePassphrase('FreshRestore#2026!', 'RotatedRevoke#2026!');
    assert.equal(rotRev.ok, true);
    const afterRot = await vFresh._callWorker('BLIND_EXEC', {
      leaseId: lBef.lease.id, agentDom: 13, entryId: 3, authMode: 1, topFrame: 1, chalHex: '',
    }, vFresh.lockEpoch, vFresh.authEpoch, false);
    assert.equal(afterRot.ok, false, 'active lease MUST be revoked inside vaultd.wasm after passphrase rotation');
    const postRotAdd = await vFresh.addEntry({ catId: 3, label: 'PostRotEntry', username: 'u', url: 'https://postrot.example', secret: 'PostRotSec#42!' });
    assert.equal(postRotAdd.ok, true, `addEntry immediately after rotatePassphrase failed: ${postRotAdd.error}`);
    const rkPrefExp = await vFresh.exportLiveBackup({ sealMode: 'passphrase', backupPass: 'AOSVLT-RK1-NotAnRk1Pass!' });
    assert.equal(rkPrefExp.ok, true, `RK1-prefix passphrase export failed: ${rkPrefExp.error}`);
    const rkPrefImp = await vFresh.importIntoLiveVault('aosvltbk1', rkPrefExp.backup_hex, 'AOSVLT-RK1-NotAnRk1Pass!');
    assert.equal(rkPrefImp.ok, true, `RK1-prefix passphrase restore must dispatch via header flag: ${rkPrefImp.error}`);
    await vFresh.onLockFence();
    const vPostRot = new AlienVaultBridge({ manifest, fetchFn: fetchAll, bootId: 32, testHarness: true });
    const uPostRot = await vPostRot.unlockVault('RotatedRevoke#2026!');
    assert.equal(uPostRot.ok, true, `unlock after post-rotate add failed: ${uPostRot.error}`);
    const prFound = uPostRot.entries.find((x) => x.label === 'PostRotEntry');
    assert.ok(prFound, 'entry added immediately after rotatePassphrase must persist');
    const prRev = await vPostRot.revealOrTotp(prFound.id, 19);
    assert.equal(prRev.ok, true);
    assert.equal(prRev.value, 'PostRotSec#42!', 'post-rotate entry must decrypt faithfully under rotated VMK');
    const prodToProdRot = await vPostRot.rotatePassphrase('RotatedRevoke#2026!', 'ProdToProd#2026!');
    assert.equal(prodToProdRot.ok, true, `prod->prod Argon2id rotation failed: ${prodToProdRot.error}`);
    assert.equal(prodToProdRot.prodKdf, true);

    // 11h. Headless DOM harness for mountAlienKeyPanel: file-size DoS cap, async file lock-fence race, stale editId cleanup & XSS safety!
    const { mountAlienKeyPanel } = await import('../../examples/alien_os/desktop/web/desktop_vault_ui.mjs');
    const mkEl = (tag) => {
      let _tc = '';
      const node = {
        tagName: tag.toUpperCase(), id: '', className: '', value: '', type: '',
        placeholder: '', autocomplete: '', accept: '', disabled: false, hidden: false,
        dataset: {}, children: [], listeners: new Map(), files: [],
        get textContent() { return _tc; },
        set textContent(val) { _tc = String(val ?? ''); this.children = []; },
        appendChild(ch) { this.children.push(ch); return ch; },
        addEventListener(ev, fn) { this.listeners.set(ev, fn); },
        click() { const fn = this.listeners.get('click'); if (fn) return fn({ isTrusted: true }); },
        findById(want) {
          if (this.id === want) return this;
          for (const ch of this.children) { const r = ch.findById?.(want); if (r) return r; }
          return null;
        },
        findByData(k, val) {
          if (this.dataset && this.dataset[k] === val) return this;
          for (const ch of this.children) { const r = ch.findByData?.(k, val); if (r) return r; }
          return null;
        },
        collectText() { return [this.textContent, ...this.children.map((c) => c.collectText())].join('\n'); },
      };
      return node;
    };
    const prevDoc = globalThis.document;
    globalThis.document = { createElement: mkEl };
    try {
      const xssAdd = await vPostRot.addEntry({ catId: 3, label: '=CMD|<img src=x onerror=alert(1)>', username: 'u', url: 'https://xss.example', secret: 'XssPass#2026!' });
      assert.equal(xssAdd.ok, true);
      const root = mkEl('section');
      const unmount = mountAlienKeyPanel(root, vPostRot);
      assert.ok(root.collectText().includes('=CMD|<img src=x onerror=alert(1)>'), 'XSS/formula label renders strictly as textContent');
      const editBtn = root.findByData('akEdit', String(xssAdd.entryId));
      assert.ok(editBtn); editBtn.click();
      assert.ok(root.findById('ak-edit-label'), 'edit form open before delete');
      await vPostRot.deleteEntry(xssAdd.entryId);
      assert.equal(root.findById('ak-edit-label'), null, 'deleting edited entry must clear stale editId');
      const v2Tab = root.findByData('akTab', 'V2LAB');
      assert.ok(v2Tab); v2Tab.click();
      const fInp = root.findById('ak-v2-file');
      assert.ok(fInp);
      let readCalled = false;
      fInp.files = [{ name: 'huge.csv', size: 10 * 1024 * 1024, text: async () => { readCalled = true; return ''; } }];
      await fInp.listeners.get('change')();
      assert.equal(readCalled, false, 'oversized CSV file MUST be rejected BEFORE calling file.text()');
      assert.match(vPostRot.lastStatus, /ERR_LIMIT/);
      let releaseFile = null;
      fInp.files = [{
        name: 'secrets.csv', size: 120,
        text: () => new Promise((res) => { releaseFile = () => res('label,username,url,password,totp_uri\nLeak,u,https://leak.example,TopSecret#99,\n'); }),
      }];
      const pFile = fInp.listeners.get('change')();
      await vPostRot.onLockFence();
      releaseFile();
      await pFile;
      assert.equal(vPostRot.locked, true);
      assert.ok(!vPostRot.lastStatus.includes('secrets.csv'), 'late file read after onLockFence must NOT overwrite locked status');
      unmount();
    } finally {
      globalThis.document = prevDoc;
    }
    await vPostRot.onLockFence();
  } finally {
    globalThis.localStorage = prevLS;
  }
});

// 12. Real MessageChannel regression gate against desktop_vault_worker.mjs directly:
//     (a) EXPORT_PORTABLE_CSV & IMPORT_ENTRY MUST fail closed with ERR_NOSYS on the Worker wire;
//     (b) _testAdvanceMs MUST be ignored inside the Worker so main-thread cannot warp/freeze Worker clock;
//     (c) oversized v2 lab input MUST return ERR_SIZE (NOT ERR_TRAP) and MUST NOT lock/wipe live v1 vault!
await test('12. desktop_vault_worker.mjs MessageChannel allowlist, clock-freeze & v2-lab isolation', async () => {
  const v1Bytes = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, 'vaultd.wasm')));
  const v2Bytes = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, 'vaultd_v2.wasm')));
  const v2Cid = crypto.createHash('sha256').update(v2Bytes).digest('hex');
  const prevSelf = globalThis.self;
  const fakeSelf = { onmessage: null };
  globalThis.self = fakeSelf;
  const { port1, port2 } = new MessageChannel();
  try {
    await import(pathToFileURL(path.join(DIST_DIR, 'desktop_vault_worker.mjs')).href + `?w=${Date.now()}`);
    assert.equal(typeof fakeSelf.onmessage, 'function', 'worker must register self.onmessage');
    const pending = new Map();
    let seq = 1;
    port1.onmessage = (ev) => {
      const m = ev.data;
      if (m && m.type) { const fn = pending.get('init'); pending.delete('init'); if (fn) fn(m); return; }
      const fn = pending.get(m.reqId);
      if (fn) { pending.delete(m.reqId); fn(m); }
    };
    const initP = new Promise((r) => pending.set('init', r));
    await fakeSelf.onmessage({
      data: { type: 'INIT_VAULT_WORKER', port: port2, wasmBytes: v1Bytes, bootId: 7, workerInc: 1, authEpoch: 1, lockEpoch: 1, v2Cid },
    });
    const initRes = await initP;
    assert.equal(initRes.type, 'INIT_OK', `worker init failed: ${initRes.error}`);
    const callW = (op, extra = {}) => new Promise((r) => {
      const reqId = seq++;
      pending.set(reqId, r);
      port1.postMessage({ ...extra, reqId, op, bootId: 7, workerInc: 1, authEpoch: 1, lockEpoch: 1 });
    });

    const initDemo = await callW('INIT_DEMO', { pass: 'WorkerIsoPass#2026!', prodKdf: false });
    assert.equal(initDemo.ok, true, `INIT_DEMO failed: ${initDemo.error}`);

    // (a) C1: plaintext direct ops MUST be rejected with ERR_NOSYS
    const csvRes = await callW('EXPORT_PORTABLE_CSV');
    assert.equal(csvRes.ok, false, 'EXPORT_PORTABLE_CSV MUST fail closed over Worker port');
    assert.match(String(csvRes.error), /ERR_NOSYS/);
    assert.equal(csvRes.csv, undefined, 'no CSV plaintext may leak over Worker port');
    const impRes = await callW('IMPORT_ENTRY', { label: 'X', url: 'https://x.test', secretHex: '6162' });
    assert.equal(impRes.ok, false, 'IMPORT_ENTRY MUST fail closed over Worker port');
    assert.match(String(impRes.error), /ERR_NOSYS/);

    // (b) H1: _testAdvanceMs MUST NOT warp or freeze the Worker monotonic clock
    const c1 = await callW('BEGIN_CONSENT', { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1, _testAdvanceMs: 2 ** 64 });
    assert.equal(c1.ok, true, `BEGIN_CONSENT failed: ${c1.error}`);
    await new Promise((r) => setTimeout(r, 25));
    const c2 = await callW('BEGIN_CONSENT', { entryId: 3, actMask: 1, agentDom: 13, authMode: 1, maxTier: 1 });
    assert.equal(c2.ok, true);
    assert.ok(Number(c2.armed_at_ms) > Number(c1.armed_at_ms), 'Worker clock must keep advancing even after hostile _testAdvanceMs');
    assert.ok(Math.abs(Number(c1.armed_at_ms) - Date.now()) < 60000, 'Worker clock must stay anchored to wall clock');

    // (c) M1: oversized v2 lab input MUST return ERR_SIZE (not ERR_TRAP) and keep live vault alive
    const bigLab = await callW('RUN_V2_LAB', {
      v2WasmBytes: v2Bytes, demoKind: 'import_user', importFormat: 'csv', importText: 'A'.repeat(1024 * 1024 + 16),
    });
    assert.equal(bigLab.ok, false);
    assert.match(String(bigLab.error), /^ERR_SIZE:/, `expected ERR_SIZE without ERR_TRAP prefix, got: ${bigLab.error}`);
    const aud = await callW('HEALTH_AUDIT');
    assert.equal(aud.ok, true, 'live v1 vault MUST stay alive after disposable v2 lab error');

    const wipe = await callW('WIPE_AND_ACK', { lockEpoch: 2 });
    assert.equal(wipe.ok, true);
  } finally {
    port1.close();
    port2.close();
    globalThis.self = prevSelf;
  }
});

console.log(`[PASS] desktop_vault_e2e_test: ${passed}/${passed} checks passed`);

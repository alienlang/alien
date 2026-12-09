#!/usr/bin/env node
// tests/web/desktop_e2e_test.mjs -- End-to-end verification suite for Track osh-5-wasm-desktop-bench.
// Runs BOTH:
//   1. Headless Node v24 E2E over compiled $ALIEN_DESKTOP_DIST (default dist/alien-os-desktop)
//      Wasm binaries: BOOT/AOSD1/EV-M goldens, non-forgeable host_token (C-1), sticky framed_ro
//      across reboots (C-2), PresentationGate W1 single-settlement across concurrent rejected draws,
//      report/cancelled orders, qstate!=RUNNING & post-freeze write-cut (C-3/W1), stripVerified &
//      view-change report checks (H-1/H-3), fail-closed Worker CID & binary schema certificate (H-4),
//      falsifiable W6 DecoderPoolController (64 completed tiles retiringSlots===0 + abort negative),
//      monotonic clock rewind refusal (M-4), mouse pointercancel PTR-RETIRE & bounded event ring
//      (M-5), and Worklet 8-credit posted-block retirement (M-8).
//   2. Real-browser Headless Chromium release gate (runs live when playwright-core + Chromium are
//      present; reports named [SKIP] otherwise): live 1280x800 & 390x844 boot, zero CSP/page
//      errors, real isTrusted filtering, real iframe framed_ro latch, real Web Worker + Transferable
//      detachment custody, and synchronous view_epoch bump on viewport resize.
// Specification: docs/ALIEN-OS-DESKTOP-SHELL-DESIGN.md Sections 10.1-10.4, 11.2, 11.3.

import assert from 'node:assert/strict';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

import {
  WasmDesktopKernel,
  DesktopHostShim,
  PresentationGate,
  DecoderPoolController,
  InputNormalizer,
} from '../../examples/alien_os/desktop/web/desktop_host.mjs';
import { validateWorkerWasmSchema, verifyExpectedCid } from '../../examples/alien_os/desktop/web/desktop_worker.mjs';
import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from '../../examples/alien_os/desktop/web/desktop_worklet.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, '../..');
const DIST_DIR = process.env.ALIEN_DESKTOP_DIST || path.join(REPO_ROOT, 'dist', 'alien-os-desktop');

const EXPECTED_AOSD1 = 'a7a2cdab9c62b4309ab039a16e5541c587d29e4e13209cf27117991d26b4deb4';
const EXPECTED_LOCK_512X300_SHA = '5cd15489e54de411809b9b2b2e566460e585af08255f995570271d5f5afc8b80';
const EXPECTED_UNLOCK_512X300_SHA = '1e3a547090444f63f312b65ee65f2437ea5790cfc280eb9968331de99b43c03b';

function sha256Hex(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

function makeLeb(n) {
  const out = [];
  let v = n >>> 0;
  do {
    let b = v & 0x7f;
    v >>>= 7;
    if (v !== 0) b |= 0x80;
    out.push(b);
  } while (v !== 0);
  return out;
}
function makeStr(s) {
  const b = [...new TextEncoder().encode(s)];
  return [...makeLeb(b.length), ...b];
}
function makeSec(id, body) {
  return [id, ...makeLeb(body.length), ...body];
}
function makeHostileWasm({ imports = [], definedMem = null, version = [1, 0, 0, 0] }) {
  const typeSec = makeSec(1, [1, 0x60, 0, 0]);
  const impEntries = [];
  for (const imp of imports) {
    impEntries.push(...makeStr(imp.mod), ...makeStr(imp.name));
    if (imp.kind === 'fn') {
      impEntries.push(0x00, 0x00);
    } else if (imp.kind === 'mem') {
      impEntries.push(0x02, imp.flags, ...makeLeb(imp.min));
      if ((imp.flags & 0x01) !== 0) impEntries.push(...makeLeb(imp.max));
    }
  }
  const impSec = imports.length > 0 ? makeSec(2, [...makeLeb(imports.length), ...impEntries]) : [];
  const memSec = definedMem ? makeSec(5, [1, definedMem.flags, ...makeLeb(definedMem.min), ...(definedMem.max != null ? makeLeb(definedMem.max) : [])]) : [];
  return new Uint8Array([0x00, 0x61, 0x73, 0x6d, ...version, ...typeSec, ...impSec, ...memSec]);
}

async function loadKernel() {
  const kpath = path.join(DIST_DIR, 'alien_os_desktop.wasm');
  assert.ok(fs.existsSync(kpath), `missing ${kpath} (run examples/alien_os/desktop/build_desktop.aln first)`);
  const bytes = fs.readFileSync(kpath);
  return WasmDesktopKernel.fromBytes(bytes);
}

// Group 1: Boot, pinned AOSD1 & EV-M framebuffer goldens, host_token auth (C-1), sticky framed_ro reboot (C-2), lock-screen resize.
async function testBootUnlockAndSecurityGates() {
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'manifest.json'), 'utf8'));
  assert.equal(manifest.aosd1_digest, EXPECTED_AOSD1, 'manifest AOSD1 golden digest mismatch');

  const hostSrc = fs.readFileSync(path.join(DIST_DIR, 'desktop_host.mjs'), 'utf8');
  assert.ok(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(hostSrc), 'forbidden DOM HTML sink in desktop_host.mjs');
  assert.ok(hostSrc.split('\n').length <= 1500, 'desktop_host.mjs exceeded 1500 LOC budget');

  for (const [fname, want] of Object.entries(manifest.web_digests)) {
    const actual = sha256Hex(fs.readFileSync(path.join(DIST_DIR, fname)));
    assert.equal(actual, want, `web digest drift for ${fname}`);
  }

  const k1 = await loadKernel();
  const shim1 = new DesktopHostShim(k1, { framedRo: false });
  const b1 = shim1.bootDesktop(390, 300, 1000);
  assert.equal(b1.ok, true);
  assert.equal(b1.host_token, undefined, 'boot status must never leak host_token (Neon #3)');
  assert.equal(b1.aosd1_digest, EXPECTED_AOSD1);
  assert.equal(b1.lock_state, 0, 'must boot NEVER-UNLOCKED');
  assert.equal(b1.strip_verified, true);
  // Pinned deterministic EV-M SHA-256 golden for locked mobile-scaled 512x300 framebuffer (min-strip-w = 512)!
  assert.equal(b1.fb_w, 512);
  assert.equal(b1.fb_sha256, EXPECTED_LOCK_512X300_SHA, 'pinned locked 512x300 EV-M golden mismatch');
  assert.equal(sha256Hex(k1.readFramebufferRgba(512, 300)), EXPECTED_LOCK_512X300_SHA);

  // Opus C-1 REGRESSION: forged host_ctrl without boot host_token MUST be refused ERR_PERM!
  const forged = k1.execJson({ ep: 'host', host_token: 'forged', host_ctrl: { op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 } });
  assert.equal(forged.code, 'ERR_PERM');

  // Neon #7 REGRESSION: resize while LOCKED uses 'lock' frame class and succeeds cleanly!
  const rLockResize = shim1.recomposeViewport(560, 320);
  assert.equal(rLockResize.ok, true);
  assert.equal(shim1.gate.writtenFrames, 2);

  // Wrong passphrase fails ERR_RIGHTS; valid passphrase unlocks to UNLOCKED (3) with pinned golden!
  const badU = shim1.unlockWithFixture('wrong-password', 1020);
  assert.equal(badU.ok, null);
  assert.equal(badU.code, 'ERR_RIGHTS');

  // Restore 512x300 and unlock -> assert pinned unlocked 512x300 golden!
  shim1.recomposeViewport(512, 300);
  const okU = shim1.unlockWithFixture('alien-demo-unlock', 1600);
  assert.equal(okU.ok, true);
  assert.equal(okU.lock_state, 3);
  assert.equal(okU.strip_verified, true);
  assert.equal(okU.fb_sha256, EXPECTED_UNLOCK_512X300_SHA, 'pinned unlocked 512x300 EV-M golden mismatch');

  // Opus M3 REGRESSION: unlock at 1600 advances kernel clock so exec at 1500 fails ERR_ARG!
  const postURew = k1.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 1, now_ms: 1500, wall_ms: 1500,
    body: JSON.stringify({ op: 'clock_now', args: [] }),
  });
  assert.equal(postURew.status, 'ERR_ARG');

  // Opus HIGH-2 REGRESSION: once camera indicator is live, a bare resize recompose MUST NOT drop it!
  const rCamOn = shim1.recomposeViewport(420, 320, { camInd: true });
  assert.deepEqual(rCamOn.required_indicators, ['camera']);
  const rAfterResize = shim1.recomposeViewport(460, 340);
  assert.deepEqual(rAfterResize.required_indicators, ['camera'], 'resize must never drop required camera indicator');
  assert.deepEqual(rAfterResize.indicators, ['camera']);

  // Opus C-2 / Neon #1 REGRESSION: framed_ro MUST be sticky across reboots of the Wasm instance!
  const kf = await loadKernel();
  const bf1 = kf.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: true });
  assert.equal(bf1.framed_ro, true);
  // Opus C-1 REGRESSION: authority-mutating host_ctrl refused while framed_ro = true!
  assert.equal(kf.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).code, 'ERR_STATE');
  const bf2 = kf.boot(8, { w: 390, h: 300, now_ms: 2000, framed_ro: false });
  assert.equal(bf2.framed_ro, true, 'framed_ro MUST stay true across os_k_boot reboot');

  // Unlock while camera indicator is live MUST preserve camera indicator in unlock frame & pass PresentationGate!
  const kCam = await loadKernel();
  const sCam = new DesktopHostShim(kCam, { framedRo: false });
  sCam.bootDesktop(512, 300, 1000);
  const camOn = sCam.recomposeViewport(512, 300, { camInd: true });
  assert.deepEqual(camOn.required_indicators, ['camera']);
  const writtenBeforeUnlock = sCam.gate.writtenFrames;
  const uCam = sCam.unlockWithFixture('alien-demo-unlock', 1100);
  assert.equal(uCam.ok, true);
  assert.deepEqual(uCam.indicators, ['camera'], 'unlock frame must preserve live camera indicator');
  assert.deepEqual(uCam.required_indicators, ['camera']);
  assert.equal(sCam.gate.writtenFrames, writtenBeforeUnlock + 1, 'unlock frame with live camera indicator must write');

  // Corrupt boot manifest JSON MUST fail closed (-2) instead of silently defaulting framed_ro=false!
  const kBad = await loadKernel();
  const badMan = new TextEncoder().encode('{"framed_ro": true, BAD_JSON');
  const bmp = kBad._allocBytes(badMan);
  const bop = kBad._allocBytes(new Uint8Array(8192));
  try {
    assert.equal(Number(kBad.e.os_k_boot(7n, 0n, bmp, BigInt(badMan.length), bop, 8192n)), -2);
  } finally {
    kBad.e.alien_wasm_free(bmp);
    kBad.e.alien_wasm_free(bop);
  }
  await assert.rejects(() => WasmDesktopKernel.fromBytes(1024), /Uint8Array or ArrayBuffer/);

  console.log(`[PASS] Group 1: Pinned EV-M goldens, C-1 host_token/framed_ro auth, C-2 sticky reboot & lock-screen resize`);
}

// Group 2: Live Wasm os_k_exec/os_k_read service calls, monotonic clock rewind refusal (M-4), ONESHOT burn & dom=11 confinement.
async function testServiceCallsAndNegatives() {
  const k = await loadKernel();
  const shim = new DesktopHostShim(k, { framedRo: false });
  shim.bootDesktop(640, 400, 1000);
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1050).ok, true);

  // 1. AlienFiles creates window + acks configure + admits object tile on kernel-authoritative slot 10.
  const fCr = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 1, now_ms: 1100, wall_ms: 1100,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 390, 300, 0] }),
  });
  assert.equal(fCr.ui_version, 1);
  assert.equal(fCr.status, 'OK');
  assert.ok(fCr.result.surface_handle > 0);
  const fAck = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 2, now_ms: 1110, wall_ms: 1110,
    body: JSON.stringify({ op: 'ui_configure_ack', args: [fCr.result.surface_handle, fCr.result.configure_seq] }),
  });
  assert.equal(fAck.status, 'OK');
  const fTile = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 3, now_ms: 1120, wall_ms: 1120,
    body: JSON.stringify({ op: 'ui_object_tile', args: [fCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }),
  });
  assert.equal(fTile.status, 'OK');
  assert.equal(fTile.result.admitted, true);
  assert.equal(fTile.result.job_id, undefined);

  // Opus M4 / Neon #6 REGRESSION: monotonic clock rewind (now_ms 500 < 1120) MUST fail ERR_ARG!
  const rew = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 4, now_ms: 500, wall_ms: 500,
    body: JSON.stringify({ op: 'clock_now', args: [] }),
  });
  assert.equal(rew.status, 'ERR_ARG');

  // 2. AlienPic: cannot tile AlienFiles slot 10; kernel ONESHOT net_flow_export burns slot 77 irreversibly!
  const pCr = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 1, now_ms: 1130, wall_ms: 1130,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 480, 320, 0] }),
  });
  assert.equal(pCr.status, 'OK');
  const pBadTile = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 2, now_ms: 1140, wall_ms: 1140,
    body: JSON.stringify({ op: 'ui_object_tile', args: [pCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }),
  });
  assert.equal(pBadTile.status, 'ERR_PERM');

  k.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 });
  const flw1 = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 3, now_ms: 1150, wall_ms: 1150,
    body: JSON.stringify({ op: 'net_flow_export', args: [77, 7] }),
  });
  assert.equal(flw1.status, 'OK');
  assert.equal(flw1.result.mode, 'FLOW_ONLY');
  const flw2 = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 4, now_ms: 1160, wall_ms: 1160,
    body: JSON.stringify({ op: 'net_flow_export', args: [77, 7] }),
  });
  assert.equal(flw2.status, 'ERR_STALE');

  // 3. Inspector (dom=11) confinement & redacted pages.
  const iCr = k.execJson({
    ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 1, now_ms: 1170, wall_ms: 1170,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 400, 300, 0] }),
  });
  assert.equal(iCr.status, 'ERR_RIGHTS');
  const iPg = k.execJson({
    ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 2, now_ms: 1180, wall_ms: 1180,
    body: JSON.stringify({ op: 'ui_inspect', args: [1, 1, 0] }),
  });
  assert.equal(iPg.status, 'OK');
  assert.ok(Array.isArray(iPg.result.rows) && iPg.result.rows.length >= 6);
  for (const row of iPg.result.rows) {
    assert.equal(row.cid, undefined);
    assert.equal(row.passphrase, undefined);
  }
  // Deeply nested JSON inside body string (depth 50 & depth 3000) MUST return committed ERR_ARG (never Wasm stack overflow / rid=0)!
  for (const depth of [50, 3000]) {
    const deepRes = k.execJson({
      ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 10 + depth, now_ms: 1200 + depth, wall_ms: 1200 + depth,
      body: '['.repeat(depth) + ']'.repeat(depth),
    });
    assert.equal(deepRes.status, 'ERR_ARG', `deep nested body depth=${depth} must return committed ERR_ARG`);
    assert.equal(deepRes.committed, true);
  }
  // Nested OBJECT bodies overflow the compact Wasm32 stack far earlier than arrays (about depth 21), so every
  // object depth MUST also return a committed ERR_ARG (never rid=0), and so must a wide-object chain!
  for (const depth of [16, 17, 21, 22, 30, 36, 37]) {
    const objRes = k.execJson({
      ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 4000 + depth, now_ms: 5000 + 1001 * depth, wall_ms: 5000 + 1001 * depth,
      body: '{"a":'.repeat(depth) + '1' + '}'.repeat(depth),
    });
    assert.equal(objRes.status, 'ERR_ARG', `nested object body depth=${depth} must return committed ERR_ARG (got ${objRes.code || objRes.status})`);
    assert.equal(objRes.committed, true);
  }
  // The outer envelope pre-scan MUST reject a deep extra object member before json/parse can overflow (-2, never 0)!
  const deepEnv = new TextEncoder().encode(`{"ep":"alien-files","inc":1,"dom":"alien-files","gen":1,"req_id":4100,"now_ms":90000,"wall_ms":90000,"body":"{}","x":${'{"a":'.repeat(23)}1${'}'.repeat(23)}}`);
  const dep = k._allocBytes(deepEnv);
  try {
    assert.equal(Number(k.e.os_k_exec(dep, BigInt(deepEnv.length))), -2, 'deep envelope object member must fail closed with -2');
  } finally {
    k.e.alien_wasm_free(dep);
  }
  console.log('[PASS] Group 2: Live Wasm service calls, monotonic clock rewind refusal (M-4), ONESHOT burn & dom=11 confinement');
}

// Group 3: Production Worker TC1 schema verification + fail-closed CID (H-4) + 9 hostile Wasm negatives.
async function testWorkerSchemaCertificates() {
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'manifest.json'), 'utf8'));
  for (const [name, info] of Object.entries(manifest.workers)) {
    const wb = fs.readFileSync(path.join(DIST_DIR, info.file));
    const cid = sha256Hex(wb);
    assert.equal(verifyExpectedCid(info.cid, cid), true, `CID mismatch for ${name}`);
    const res = validateWorkerWasmSchema(wb, { maxPages: info.max_pages, requireAllPorts: true });
    assert.equal(res.ok, true, `production worker ${name} failed schema check: ${res.detail}`);
    assert.deepEqual(res.fnImports, ['port_exec', 'port_read', 'port_wait']);
  }

  // Opus H-4 / Neon #4 REGRESSION: missing, short or non-hex CID MUST fail closed!
  assert.equal(verifyExpectedCid(undefined, EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid(null, EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid('not-64-hex', EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid(EXPECTED_AOSD1.toUpperCase(), EXPECTED_AOSD1), false);

  const basePorts = [
    { mod: 'env', name: 'port_exec', kind: 'fn' },
    { mod: 'env', name: 'port_read', kind: 'fn' },
    { mod: 'env', name: 'port_wait', kind: 'fn' },
  ];
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: basePorts, definedMem: { flags: 1, min: 1, max: 16 } })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 3, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 0, min: 16 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 5, min: 16, max: 64 }] })).ok, false); // memory64!
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'port_exec', kind: 'fn' }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false); // duplicate port!
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'fetch', kind: 'fn' }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 1024 }] }), { maxPages: 512 }).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }], version: [2, 0, 0, 0] })).ok, false);
  // Fail-closed Worker certificate checks: non-buffer input, duplicate section 2, empty section 5, bad UTF-8, out-of-range maxPages!
  assert.equal(validateWorkerWasmSchema(1024).ok, false);
  const dupSec2 = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
    0x02, 0x31, 0x03,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x65, 0x78, 0x65, 0x63, 0x00, 0x00,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x72, 0x65, 0x61, 0x64, 0x00, 0x00,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x77, 0x61, 0x69, 0x74, 0x00, 0x00,
    0x02, 0x10, 0x01,
    0x03, 0x65, 0x6e, 0x76, 0x06, 0x6d, 0x65, 0x6d, 0x6f, 0x72, 0x79, 0x02, 0x01, 0x10, 0x40,
  ]);
  const rDup = validateWorkerWasmSchema(dupSec2);
  assert.equal(rDup.ok, false);
  assert.match(rDup.detail, /duplicate wasm section id 2/);
  const emptySec5 = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
    0x02, 0x40, 0x04,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x65, 0x78, 0x65, 0x63, 0x00, 0x00,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x72, 0x65, 0x61, 0x64, 0x00, 0x00,
    0x03, 0x65, 0x6e, 0x76, 0x09, 0x70, 0x6f, 0x72, 0x74, 0x5f, 0x77, 0x61, 0x69, 0x74, 0x00, 0x00,
    0x03, 0x65, 0x6e, 0x76, 0x06, 0x6d, 0x65, 0x6d, 0x6f, 0x72, 0x79, 0x02, 0x01, 0x10, 0x40,
    0x05, 0x01, 0x00,
  ]);
  const rSec5 = validateWorkerWasmSchema(emptySec5);
  assert.equal(rSec5.ok, false);
  assert.match(rSec5.detail, /Section 5 forbidden/);
  const sec14 = new Uint8Array([...emptySec5.subarray(0, emptySec5.length - 3), 0x0e, 0x00]);
  assert.match(validateWorkerWasmSchema(sec14).detail, /invalid wasm section id 14/);
  const badUtf8 = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x02, 0x07, 0x01, 0x01, 0xff, 0x01, 0x61, 0x00, 0x00,
  ]);
  assert.equal(validateWorkerWasmSchema(badUtf8).code, 'ERR_CORRUPT', 'invalid UTF-8 names must fail as corrupt before the module-name check');
  const validUiDecode = fs.readFileSync(path.join(DIST_DIR, 'ui_decode.wasm'));
  assert.equal(validateWorkerWasmSchema(validUiDecode, { maxPages: 65536 }).ok, false);
  assert.equal(validateWorkerWasmSchema(validUiDecode, { maxPages: 0 }).ok, false);
  // A plain Array holding a certified module (or a bare length) must be refused before any Uint8Array conversion!
  assert.equal(validateWorkerWasmSchema([...validUiDecode]).ok, false);
  assert.equal(validateWorkerWasmSchema(validUiDecode).ok, true);
  assert.equal(Object.keys(manifest.workers).length, 5, 'expected 5 production TC1 workers');
  console.log('[PASS] Group 3: All 5 production TC1 Worker modules certified, fail-closed CID & 15 hostile Wasm schemas rejected');
}

// Group 4 (Deferred Finding W1 + Opus C-3 + H-1 + H-3): Single-settlement across concurrent rejected draws,
// both arrival orders, qstate != RUNNING, post-freeze write-cut, unverified strip & view-change rejection.
async function testW1SingleSettlement() {
  // 1. Production Wasm kernel dispatcher tests with qstate != RUNNING (quarantined = true):
  for (const order of [['write-cut', 'report', 'cancelled'], ['write-cut', 'cancelled', 'report']]) {
    const k = await loadKernel();
    k.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
    k.execHostCtrl({ op: 'host_w1_setup', draw_id: 77, quarantined: true });
    let settledCount = 0;
    let reqId = 1;
    for (const step of order) {
      const r = k.execJson({
        ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: reqId++, now_ms: 1050 + reqId * 10, wall_ms: 1050 + reqId * 10,
        body: JSON.stringify({ op: 'ui_host_present', args: step === 'write-cut' ? ['write-cut', 77, true] : [step, 77] }),
      });
      assert.equal(r.status, 'OK');
      if (r.result.settled_now === true) settledCount++;
    }
    assert.equal(settledCount, 1, `W1 violated for order ${order.join('->')}: settledCount=${settledCount}`);
  }

  // 2. Freeze whose first resumed entry is write-cut (>1000 ms gap): scheduling-gap prelude settles the
  //    pre-gap draw record ONCE (pending_draw_settled === true), so later report & cancelled BOTH return
  //    settled_now === false (zero double-settlement) and qstate stays RUNNING (0)!
  const kf = await loadKernel();
  kf.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
  kf.execHostCtrl({ op: 'host_w1_setup', draw_id: 88, quarantined: false });
  const rw = kf.execJson({
    ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: 1, now_ms: 3500, wall_ms: 3500,
    body: JSON.stringify({ op: 'ui_host_present', args: ['write-cut', 88, true] }),
  });
  assert.equal(rw.status, 'OK');
  assert.equal(rw.result.recorded, true);
  const rr = kf.execJson({
    ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: 2, now_ms: 3520, wall_ms: 3520,
    body: JSON.stringify({ op: 'ui_host_present', args: ['report', 88] }),
  });
  assert.equal(rr.status, 'OK');
  assert.equal(Boolean(rr.result.settled_now), false);
  const rc = kf.execJson({
    ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: 3, now_ms: 3530, wall_ms: 3530,
    body: JSON.stringify({ op: 'ui_host_present', args: ['cancelled', 88] }),
  });
  assert.equal(rc.status, 'OK');
  assert.equal(Boolean(rc.result.settled_now), false);
  const stAfter = kf.execHostCtrl({ op: 'host_status' });
  assert.equal(stAfter.pending_draw_settled, true, 'pre-gap draw must be settled exactly once by gap prelude');
  assert.equal(stAfter.qstate, 0, 'post-freeze write-cut MUST NOT trigger quarantine');

  // 3. Opus C-3 / Neon #2 REGRESSION: concurrent rejected tryWriteCut MUST NOT overwrite unsettled draw 1!
  const pg = new PresentationGate();
  pg.installAuthority(2, 'ordinary', ['camera']);
  const d1 = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => {});
  assert.equal(d1.written, true);
  // Concurrent attempt while d1 is unsettled -> SLOT_BUSY; d1 MUST still settle exactly once!
  const d2 = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 2, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(d2.written, false);
  assert.equal(d2.reason, 'SLOT_BUSY');
  // View changed at report cut -> settledNow true, qualified FALSE (Neon #3)!
  const s1 = pg.settleDraw(d1.drawId, 'report', { w: 410, qualified: true });
  assert.equal(s1.settledNow, true);
  assert.equal(s1.qualified, false, 'view change between draw & report must reject qualification');
  assert.equal(pg.settleDraw(d1.drawId, 'cancelled', { w: 390, qualified: true }).settledNow, false);
  // Opus H-1 REGRESSION: stripVerified: false MUST refuse putImageData!
  const dBadStrip = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 3, stripVerified: false, indicators: ['camera'] }, { w: 390, qualified: true }, () => { throw new Error('must not write unverified strip'); });
  assert.equal(dBadStrip.written, false);
  assert.equal(dBadStrip.reason, 'STRIP_UNVERIFIED');
  // Opus HIGH-1 / Neon #1 REGRESSION: authority takeover while draw 1 is unsettled MUST clear activeDrawId so
  // teardown draw 2 writes immediately while superseded draw 1 still settles ONCE with qualified=false!
  const pgT = new PresentationGate();
  pgT.installAuthority(2, 'ordinary', []);
  const td1 = pgT.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: [] }, { w: 390, qualified: true }, () => {});
  assert.equal(td1.written, true);
  pgT.installAuthority(3, 'teardown', ['camera']);
  const td2 = pgT.tryWriteCut({ authorityGen: 3, frameClass: 'teardown', submissionId: 2, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => {});
  assert.equal(td2.written, true, 'takeover frame must write immediately even while superseded draw is pending');
  const stTd1 = pgT.settleDraw(td1.drawId, 'report', { w: 390, qualified: true });
  assert.equal(stTd1.settledNow, true);
  assert.equal(stTd1.qualified, false);
  assert.equal(pgT.settleDraw(td1.drawId, 'cancelled', { w: 390, qualified: true }).settledNow, false);
  assert.equal(pgT.settleDraw(td2.drawId, 'report', { w: 390, qualified: true }).settledNow, true);

  // Fail-closed viewSnap qualification, indicator escalation supersession, strict submissionId/indicators & bounded unsettled tracking:
  const pgStrict = new PresentationGate();
  assert.equal(pgStrict.installAuthority(1, 'invalid_class', []), false);
  assert.equal(pgStrict.installAuthority(1, 'ordinary', []), true);
  const dEmptySnap = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: [] }, {}, () => {});
  assert.equal(pgStrict.settleDraw(dEmptySnap.drawId, 'report', {}).qualified, false, 'empty viewSnap must fail closed');
  const dNoCam = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 2, stripVerified: true, indicators: [] }, { w: 512, qualified: true }, () => {});
  assert.equal(dNoCam.written, true);
  // Escalating requiredIndicators under same authorityGen=1 must supersede dNoCam and allow camera frame immediately!
  assert.equal(pgStrict.installAuthority(1, 'ordinary', ['camera']), true);
  const dWithCam = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 3, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => {});
  assert.equal(dWithCam.written, true);
  // Reject non-array string indicators & Infinity submissionId with the slot FREE (so SLOT_BUSY cannot mask them)!
  pgStrict.settleDraw(dWithCam.drawId, 'report', { w: 512, qualified: true });
  const dStr = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 4, stripVerified: true, indicators: 'xcameray' }, { w: 512, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(dStr.written, false);
  assert.equal(dStr.reason, 'MISSING_INDICATOR', 'string indicators must never substring-match a required indicator');
  pgStrict.settleDraw(dStr.drawId, 'cancelled', { w: 512, qualified: true });
  const dInf = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: Infinity, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(dInf.written, false);
  pgStrict.settleDraw(dInf.drawId, 'cancelled', { w: 512, qualified: true });
  const dAfterInf = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 5, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => {});
  assert.equal(dAfterInf.written, true, 'a refused Infinity submission must not poison the per-authority HWM');
  pgStrict.settleDraw(dAfterInf.drawId, 'report', { w: 512, qualified: true });
  // Settle 80 newer draws while dNoCam stays unsettled: settledCount stays bounded <= 64 and dNoCam is NEVER evicted before settling!
  for (let i = 10; i < 90; i++) {
    const di = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: i, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => {});
    pgStrict.settleDraw(di.drawId, 'report', { w: 512, qualified: true });
  }
  assert.ok(pgStrict.settledCount.size <= 64);
  const sNoCam = pgStrict.settleDraw(dNoCam.drawId, 'report', { w: 512, qualified: true });
  assert.equal(sNoCam.settledNow, true);
  assert.equal(sNoCam.qualified, false);
  console.log('[PASS] Group 4 (W1/C-3/H-1/H-3/HIGH-1): Single-settlement, takeover-over-unsettled, qstate!=RUNNING & view/strip gates');
}

// Group 5 (Falsifiable W6 test - Opus H-6 / Neon #5): 64 real picker tiles complete with retiringSlots === 0,
// while an aborted/timed-out job DOES increment retiringSlots (proving the counter is live & falsifiable!).
async function testW6DecoderRetiringSlots() {
  const wb = fs.readFileSync(path.join(DIST_DIR, 'ui_decode.wasm'));
  const schema = validateWorkerWasmSchema(wb, { maxPages: 512, requireAllPorts: true });
  assert.equal(schema.ok, true);
  const mod = await WebAssembly.compile(wb);
  const pool = new DecoderPoolController(2);
  const t0 = performance.now();

  for (let tile = 1; tile <= 64; tile++) {
    assert.equal(pool.startJob(tile), true);
    const mem = new WebAssembly.Memory({ initial: schema.memMin, maximum: schema.memMax });
    const inst = await WebAssembly.instantiate(mod, {
      env: { memory: mem, port_exec: (op, arg) => op * 10n + arg, port_read: (s) => s + 1n, port_wait: (x) => x },
    });
    inst.exports.alien_lib_init();
    assert.ok(Number(inst.exports.worker_step(192n, 192n)) > 0);
    assert.equal(pool.completeJob(tile), true);
    assert.equal(pool.retiringSlots, 0, 'completed decode job must never consume a retiring slot');
  }
  const elapsedMs = performance.now() - t0;
  assert.equal(pool.completedCount, 64);

  // Falsifiability negative: an aborted/timed-out decoder job DOES consume a retiring slot until termination settles,
  // and 2 simultaneous retiring slots block new admissions (UI_DECODE_RETIRING_MAX = 2)!
  assert.equal(pool.startJob(65), true);
  assert.equal(pool.abortJob(65), true);
  assert.equal(pool.retiringSlots, 1);
  assert.equal(pool.startJob(66), true);
  assert.equal(pool.abortJob(66), true);
  assert.equal(pool.retiringSlots, 2);
  assert.equal(pool.canAdmit(), false, '2 retiring slots must cap admission');
  assert.equal(pool.onRetiringSettled(), true);
  assert.equal(pool.onRetiringSettled(), true);
  assert.equal(pool.retiringSlots, 0);
  assert.equal(pool.canAdmit(), true);
  console.log(`[PASS] Group 5 (W6): 64/64 picker tiles completed in ${elapsedMs.toFixed(1)} ms (retiringSlots=0) + falsifiable abort cap verified`);
}

// Group 6: Late framed_ro teardown, Worklet posted-block retirement (M-8), InputNormalizer mouse cancel & bounded ring (M-5), trap halt.
async function testFramedWorkletInputTrap() {
  const kl = await loadKernel();
  const sl = new DesktopHostShim(kl, { framedRo: false });
  sl.bootDesktop(512, 300, 1000);
  sl.unlockWithFixture('alien-demo-unlock', 1050);
  sl.recomposeViewport(600, 360);
  const lt = sl.latchLateFramedRo(true, false);
  assert.equal(lt.ok, true);
  assert.equal(lt.framed_ro, true);
  assert.equal(lt.cam_ind, true);
  assert.equal(lt.fb_w, 600, 'late framed_ro must use live resized dims, not stale boot dims');
  assert.equal(sl.deferredRender, null);
  assert.equal(sl.renderCurrentFramebuffer(NaN, 300, 'teardown', 99, lt.authority_gen, true, ['camera']).reason, 'BAD_DIMS');
  assert.equal(sl.unlockWithFixture('alien-demo-unlock', 1200).ok, false);

  // Host wire checks against a fake kernel: an aborted call (rid 0), truncated slices and bad dims all fail closed.
  const fk = Object.create(WasmDesktopKernel.prototype);
  let fkRid = 0n;
  fk.hostToken = '';
  fk.e = { memory: new WebAssembly.Memory({ initial: 2 }), alien_wasm_alloc: () => 64, alien_wasm_free: () => {}, os_k_exec: () => fkRid, os_k_read: () => 4n };
  assert.equal(fk.execJson({ ep: 'x' }).code, 'ERR_WIRE_0');
  assert.throws(() => fk.readFramebufferRgba(512, 200), /host_fb_slice failed \(0\)/);
  fkRid = 1000n;
  assert.throws(() => fk.readFramebufferRgba(512, 200), /truncated framebuffer slice/);
  assert.throws(() => fk.readFramebufferRgba(NaN, 200), /invalid framebuffer dimensions/);

  // Deferred rAF frames never survive boot, unlock, late framing or a trap, and a throwing replay halts the shim.
  const rafQ = [];
  globalThis.requestAnimationFrame = (cb) => { rafQ.push(cb); return rafQ.length; };
  try {
    const kd = await loadKernel();
    const sd = new DesktopHostShim(kd, { framedRo: false });
    const deferOne = () => {
      sd.recomposeViewport(600, 300);
      sd.recomposeViewport(620, 300);
      assert.notEqual(sd.deferredRender, null, 'second frame must be deferred behind the busy slot');
    };
    sd.bootDesktop(512, 300, 1000);
    deferOne();
    sd.bootDesktop(512, 300, 1001);
    assert.equal(sd.deferredRender, null, 'boot must drop deferred frames');
    deferOne();
    assert.equal(sd.unlockWithFixture('alien-demo-unlock', 1100).ok, true);
    assert.equal(sd.deferredRender, null, 'unlock must drop deferred frames');
    deferOne();
    const realRead = kd.readFramebufferRgba.bind(kd);
    while (rafQ.length && sd.gate.activeDrawId !== 0) rafQ.shift()();
    deferOne();
    kd.readFramebufferRgba = () => { throw new Error('synthetic slice failure'); };
    while (rafQ.length) rafQ.shift()();
    assert.equal(sd.halted, true, 'a throwing deferred replay must take the trap path');
    kd.readFramebufferRgba = realRead;
    const sd2 = new DesktopHostShim(await loadKernel(), { framedRo: false });
    sd2.bootDesktop(512, 300, 1000);
    sd2.recomposeViewport(600, 300);
    sd2.recomposeViewport(620, 300);
    sd2.latchLateFramedRo(false, false);
    assert.equal(sd2.deferredRender, null, 'late framed_ro must drop deferred frames');
    const sd3 = new DesktopHostShim(await loadKernel(), { framedRo: false });
    sd3.bootDesktop(512, 300, 1000);
    sd3.recomposeViewport(600, 300);
    sd3.recomposeViewport(620, 300);
    sd3.haltTrap('synthetic');
    assert.equal(sd3.deferredRender, null, 'trap halt must drop deferred frames');
    rafQ.length = 0;
  } finally {
    delete globalThis.requestAnimationFrame;
  }

  // Opus M-8 REGRESSION: Worklet posted blocks keep their credits until main-thread ingestion settles,
  // and completeWorkletRetire / onContextClose are idempotent & sticky fail-closed!
  const wc = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);
  for (let i = 0; i < 8; i++) assert.equal(wc.tryConsumeCredit(), true);
  assert.equal(wc.tryConsumeCredit(), false);
  wc.beginRetire();
  assert.equal(wc.completeWorkletRetire().ok, false, 'must refuse retire_ack while posted blocks are unsettled');
  for (let i = 0; i < 8; i++) assert.equal(wc.releaseCredit(1), true);
  assert.equal(wc.completeWorkletRetire().type, 'retire_ack');
  assert.equal(wc.completeWorkletRetire().ok, false, 'must not emit duplicate retire_ack');
  assert.equal(wc.canStartReplacement(), false);
  wc.onContextClose(true);
  assert.equal(wc.canStartReplacement(), true);
  const wcBad = new WorkletCreditController(2, UI_PCM_WORKLET_CREDITS);
  wcBad.beginRetire();
  wcBad.completeWorkletRetire();
  wcBad.onContextClose(false);
  assert.equal(wcBad.onContextClose(true), false, 'permanentlyHeld must reject later onContextClose(true)');
  assert.equal(wcBad.permanentlyHeld, true);
  assert.equal(wcBad.canStartReplacement(), false);

  // Opus M-5 / Neon #8 / Codex H6 & M5 REGRESSIONS:
  // 1) mouse buttons bit 1 maps to DOM button 2 (secondary), NOT 1;
  // 2) mouse pointercancel & lostpointercapture emit PTR-RETIRE;
  // 3) pointerId===0 preserved; SAK only fires on non-repeat keydown;
  // 4) event ring stays strictly bounded <= 256!
  const inp = new InputNormalizer();
  const v = { visible: true, w: 390, h: 844, dpr: 2, ox: 0, oy: 0, top: true, opener: false, inViewport: true, identityTransform: true };
  assert.deepEqual(inp.onPointerEvent({ isTrusted: false, type: 'pointerdown', pointerType: 'mouse', buttons: 1 }, v), []);
  const pid0 = inp.onPointerEvent({ isTrusted: true, type: 'pointerdown', pointerType: 'touch', pointerId: 0, clientX: 10, clientY: 10, timeStamp: 5 }, v);
  assert.equal(pid0[0].pointerId, 0, 'pointerId 0 must not be clobbered to 1');
  assert.equal(inp.onKeyEvent({ isTrusted: true, type: 'keyup', ctrlKey: true, altKey: true, code: 'KeyL', key: 'l', timeStamp: 6 }, v).kind, 'KEY-UP');
  assert.equal(inp.onKeyEvent({ isTrusted: true, type: 'keydown', repeat: true, ctrlKey: true, altKey: true, code: 'KeyL', key: 'l', timeStamp: 7 }, v).kind, 'KEY-DOWN');
  assert.equal(inp.onKeyEvent({ isTrusted: true, type: 'keydown', repeat: false, ctrlKey: true, altKey: true, code: 'KeyL', key: 'l', timeStamp: 8 }, v).kind, 'SAK');
  const d1 = inp.onPointerEvent({ isTrusted: true, type: 'pointerdown', pointerType: 'mouse', buttons: 1, clientX: 50, clientY: 80, timeStamp: 10 }, v);
  assert.equal(d1[0].button, 0);
  const d2 = inp.onPointerEvent({ isTrusted: true, type: 'pointermove', pointerType: 'mouse', buttons: 3, clientX: 52, clientY: 80, timeStamp: 12 }, v);
  assert.equal(d2[0].button, 2, 'mouse buttons bit 1 must map to DOM button 2 (secondary)');
  const canc = inp.onPointerEvent({ isTrusted: true, type: 'pointercancel', pointerType: 'mouse', buttons: 3, pointerId: 1, timeStamp: 14 }, v);
  assert.equal(canc[0].kind, 'PTR-RETIRE', 'mouse pointercancel must emit PTR-RETIRE');
  for (let i = 0; i < 350; i++) {
    inp.onPointerEvent({ isTrusted: true, type: 'pointermove', pointerType: 'mouse', buttons: 0, clientX: i, clientY: 10, timeStamp: 20 + i }, v);
  }
  assert.ok(inp.events.length <= 256, `input event ring must stay bounded <= 256, got ${inp.events.length}`);

  let trackStopped = 0;
  let workerKilled = 0;
  sl.activeTracks.push({ stop() { trackStopped++; } });
  sl.workers.set('w1', { terminate() { workerKilled++; } });
  let audioStopped = 0;
  sl.activeAudioSources.push({ stop() { audioStopped++; }, disconnect() {} });
  sl.teardownMediaAndWorkers();
  assert.equal(trackStopped, 1);
  assert.equal(workerKilled, 1);
  assert.equal(audioStopped, 1);
  assert.equal(sl.worklet.retiring, true);

  sl.mediaRecentlyActive = true;
  const h = sl.haltTrap('synthetic panic');
  assert.equal(h.halted, true);
  assert.equal(sl.gate.permittedClass, 'emergency');
  console.log('[PASS] Group 6: Late framed_ro dims/teardown, Worklet M-8 posted-block retirement, mouse cancel & bounded ring & trap');
}

async function findPlaywright() {
  const candidates = [
    process.env.PLAYWRIGHT_CORE_PATH,
    path.join(REPO_ROOT, 'node_modules', 'playwright-core'),
    path.join(REPO_ROOT, 'node_modules', 'playwright'),
  ].filter(Boolean);
  const req = createRequire(import.meta.url);
  for (const c of candidates) {
    if (fs.existsSync(c)) {
      try {
        return req(c);
      } catch (_) {}
    }
  }
  return null;
}

async function testRealBrowserGate() {
  const pw = await findPlaywright();
  if (!pw) {
    console.log('[SKIP] REAL-BROWSER GATE: playwright-core / Chromium not installed (isTrusted, DOM framing & Worker transfer untested)');
    return false;
  }

  const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.mjs': 'application/javascript; charset=utf-8',
    '.wasm': 'application/wasm',
    '.json': 'application/json; charset=utf-8',
  };
  const server = http.createServer((req, res) => {
    const urlPath = (req.url || '/').split('?')[0];
    if (urlPath === '/framed_test.html') {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end('<!doctype html><html><body><iframe id="f" src="/index.html?test_harness=1" width="400" height="320"></iframe></body></html>');
      return;
    }
    const rel = urlPath === '/' ? 'index.html' : urlPath.replace(/^\/+/, '');
    const full = path.join(DIST_DIR, rel);
    if (!full.startsWith(DIST_DIR) || !fs.existsSync(full)) {
      res.writeHead(404);
      res.end('not found');
      return;
    }
    res.writeHead(200, { 'Content-Type': MIME[path.extname(full)] || 'application/octet-stream' });
    fs.createReadStream(full).pipe(res);
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const baseUrl = `http://127.0.0.1:${port}`;
  let browser;
  try {
    try {
      browser = await pw.chromium.launch({ headless: true, args: ['--no-sandbox', '--disable-gpu'] });
    } catch (e) {
      if (String((e && e.message) || e).includes("Executable doesn't exist")) {
        console.log('[SKIP] REAL-BROWSER GATE: Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH');
        return false;
      }
      throw e;
    }

    const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 } });
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e)));
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

    // Verify default production URL does NOT expose mutating test controls!
    await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
    const prodMut = await page.evaluate(() => typeof window.__ALIEN_DESKTOP_HOST__.unlockFixture);
    assert.equal(prodMut, 'undefined', 'production page must not expose mutating test harness helpers');

    // Load test harness URL for full real-browser verification.
    await page.goto(`${baseUrl}/index.html?test_harness=1`, { waitUntil: 'networkidle' });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__?.unlockFixture), { timeout: 15000 });

    const bootInfo = await page.evaluate(() => ({
      boot: window.__ALIEN_DESKTOP_HOST__.getBoot(),
      framed: window.__ALIEN_DESKTOP_HOST__.getFramedRo(),
      epoch0: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(),
    }));
    assert.equal(bootInfo.boot.ok, true);
    assert.equal(bootInfo.boot.aosd1_digest, EXPECTED_AOSD1);
    assert.equal(bootInfo.boot.strip_verified, true);
    assert.equal(bootInfo.framed, false);

    // Untrusted synthetic DOM events dropped; trusted Playwright events admitted.
    await page.evaluate(() => {
      const c = document.getElementById('desktop-canvas');
      c.dispatchEvent(new PointerEvent('pointerdown', { clientX: 40, clientY: 40, buttons: 1, pointerType: 'mouse' }));
      c.dispatchEvent(new KeyboardEvent('keydown', { code: 'KeyA', key: 'a' }));
    });
    const afterSynth = await page.evaluate(() => ({
      dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(),
      admitted: window.__ALIEN_DESKTOP_HOST__.getInputEvents().length,
    }));
    assert.ok(afterSynth.dropped >= 2);
    assert.equal(afterSynth.admitted, 0);

    await page.mouse.click(120, 120);
    await page.keyboard.press('Enter');
    const afterTrusted = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getInputEvents().length);
    assert.ok(afterTrusted >= 2);

    const unl = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.unlockFixture('alien-demo-unlock'));
    assert.equal(unl.ok, true);
    assert.equal(unl.lock_state, 3);

    // Real Web Worker: fail-closed missing CID refused, valid CID boots once, duplicate boot refused, Transferable detached!
    const wrkRes = await page.evaluate(async () => {
      const manifest = await (await fetch('./manifest.json')).json();
      const info = manifest.workers.alien_pic;
      const wasmBytes1 = await (await fetch(`./${info.file}`)).arrayBuffer();
      const wBad = new Worker('./desktop_worker.mjs', { type: 'module' });
      const badCidRes = await new Promise((resolve) => {
        wBad.onmessage = (ev) => resolve(ev.data);
        wBad.postMessage({ type: 'boot', wasmBytes: wasmBytes1, maxPages: info.max_pages, dom: 6, gen: 1, ep: 'alien-pic' }, [wasmBytes1]);
      });
      wBad.terminate();

      const wasmBytes2 = await (await fetch(`./${info.file}`)).arrayBuffer();
      const wasmBytes3 = wasmBytes2.slice(0);
      const w = new Worker('./desktop_worker.mjs', { type: 'module' });
      // Neon #2 / Opus M2 REGRESSION: two concurrent async boot messages -> first succeeds, second fails ERR_STATE immediately!
      const bootPair = await new Promise((resolve) => {
        const msgs = [];
        w.onmessage = (ev) => { msgs.push(ev.data); if (msgs.length === 2) resolve(msgs); };
        w.postMessage({ type: 'boot', wasmBytes: wasmBytes2, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: 'alien-pic' }, [wasmBytes2]);
        w.postMessage({ type: 'boot', wasmBytes: wasmBytes3, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: 'alien-pic' }, [wasmBytes3]);
      });
      const bootOk = bootPair.find((x) => x.type === 'boot_ok');
      const dupBoot = bootPair.find((x) => x.type === 'boot_err');
      const frameBuf = new ArrayBuffer(4096);
      const ack1 = await new Promise((resolve) => {
        w.onmessage = (ev) => resolve(ev.data);
        w.postMessage({ type: 'deliver_buffer', return_move_id: 55, buffer: frameBuf }, [frameBuf]);
      });
      // Replay of same move_id 55 MUST be scrubbed, never copy_and_drop!
      const ack2 = await new Promise((resolve) => {
        w.onmessage = (ev) => resolve(ev.data);
        w.postMessage({ type: 'deliver_buffer', return_move_id: 55, buffer: new ArrayBuffer(64) });
      });
      w.terminate();
      return { badCidRes, bootOk, dupBoot, ack1, ack2, detachedLen: frameBuf.byteLength };
    });
    assert.equal(wrkRes.badCidRes.type, 'boot_err');
    assert.equal(wrkRes.bootOk.type, 'boot_ok');
    assert.equal(wrkRes.dupBoot.type, 'boot_err');
    assert.equal(wrkRes.ack1.kind, 'copy_and_drop');
    assert.equal(wrkRes.ack1.bytes, 4096);
    assert.equal(wrkRes.ack2.kind, 'scrub_and_drop');
    assert.equal(wrkRes.detachedLen, 0);

    await page.setViewportSize({ width: 390, height: 844 });
    await page.waitForTimeout(150);
    const afterResize = await page.evaluate(() => ({
      epoch: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(),
      cw: document.getElementById('desktop-canvas').width,
      ch: document.getElementById('desktop-canvas').height,
    }));
    assert.ok(afterResize.epoch > bootInfo.epoch0);
    assert.equal(afterResize.cw, 512, 'mobile 390x844 viewport clamps logical strip width to certified 512 px floor');
    assert.equal(afterResize.ch, 844);
    assert.deepEqual(errors, [], `unexpected browser console/CSP errors: ${errors.join('; ')}`);

    // Real iframe framed_ro latch test!
    const fpage = await ctx.newPage();
    await fpage.goto(`${baseUrl}/framed_test.html`, { waitUntil: 'networkidle' });
    const frame = fpage.frame({ url: /index\.html/ });
    assert.ok(frame);
    await frame.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
    const framedRes = await frame.evaluate(() => ({
      framed: window.__ALIEN_DESKTOP_HOST__.getFramedRo(),
      bootFramed: window.__ALIEN_DESKTOP_HOST__.getBoot().framed_ro,
      unlockAttempt: window.__ALIEN_DESKTOP_HOST__.unlockFixture('alien-demo-unlock'),
    }));
    assert.equal(framedRes.framed, true);
    assert.equal(framedRes.bootFramed, true);
    assert.equal(framedRes.unlockAttempt.ok, false);

    await ctx.close();
    console.log('[PASS] REAL-BROWSER GATE (Headless Chromium): 1280x800 & 390x844, prod-API lock, zero CSP errors, isTrusted, Worker CID/dup-boot/Transferable replay, resize view_epoch & iframe framed_ro OK');
    return true;
  } finally {
    if (browser) await browser.close();
    server.close();
  }
}

async function main() {
  await testBootUnlockAndSecurityGates();
  await testServiceCallsAndNegatives();
  await testWorkerSchemaCertificates();
  await testW1SingleSettlement();
  await testW6DecoderRetiringSlots();
  await testFramedWorkletInputTrap();
  const browserRan = await testRealBrowserGate();
  console.log(browserRan
    ? '[PASS] desktop_e2e_test: ALL 6 Node v24 E2E groups (incl. W1 & W6) + REAL-BROWSER Chromium gate OK'
    : '[PASS-WITH-SKIPS] desktop_e2e_test: ALL 6 Node v24 E2E groups (incl. W1 & W6) OK; real-browser gate skipped');
}

main().catch((err) => {
  console.error('[FAIL] desktop_e2e_test:', err);
  process.exit(1);
});

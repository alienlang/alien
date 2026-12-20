#!/usr/bin/env node
// tests/web/desktop_e2e_test.mjs -- End-to-end verification suite for Track osh-5-wasm-desktop-bench.
// Runs BOTH:
//   1. Headless Node v24 E2E over compiled $ALIEN_DESKTOP_DIST (default dist/alien-os-desktop)
//      Wasm binaries covering all adversarial regressions:
//      - Boot >=64 hex nonce, authenticated re-boot preserving framed_ro & cam/mic latches, private
//        #hostToken, host_token auth on BOTH host_ctrl AND ui_host_*, framed_ro refusal on mutating
//        host ops, clock isolation (untrusted app now_ms ignored; host-authenticated clock monotonic).
//      - Lock-state enum (1=SESSION-UNLOCKED, 3=SESSION-LOCKING, 4=UNLOCKING-DISPLAY).
//      - Honest 2-step presentation handoff on boot & unlock via host_report_present (no fabricated latch).
//      - Live UiDisplay composition (committed AlienFiles CompactDisplayFrame changes framebuffer pixels).
//      - App deferred reads routed through os-ui-service-k-read with host/cross-endpoint isolation & fencing.
//      - PresentationGate W1 single-settlement (keep activeDrawId when satisfied; sync retire otherwise).
//      - Strict 1:1 DPR qualifyView() and canvas-local device-pixel pointer mapping.
//      - Bounded MoveReplayWindow (<= 256 entries) in desktop_worker.mjs + TC1 schema certificates + W6.
//   2. Real-browser Headless Chromium interactive E2E gate across desktop (1280x800, dpr=1) AND
//      mobile (390x844, dpr=2): boot locked -> DOM passphrase unlock (2-step neutral handoff) ->
//      DOM AlienFiles launch changes canvas pixels -> DOM pointer+key -> authenticated ui_host_input ->
//      DOM SAK chord locks & repaints -> zero CSP errors, isTrusted, Worker CID/Transferable, iframe framed_ro.

import assert from 'node:assert/strict';
import { resolveObjectURL } from 'node:buffer';
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import http from 'node:http';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

import {
  WasmDesktopKernel,
  DesktopHostShim,
  OpfsPhotoStore,
  PresentationGate,
  DecoderPoolController,
  InputNormalizer,
  qualifyView,
  verifyPngBytes,
  validateBrowserUrl,
  bootVerifiedDesktop,
  isLoopbackHostname,
  createViewportSyncCoalescer,
  ATTACK_SCENARIOS,
  runAttackScenario,
  runAllAttackScenarios,
  V16_LAB_URL,
  V16_PRESETS,
  validateV16LabUrl,
  AlienBrowserV16Bridge,
} from '../../examples/alien_os/desktop/web/desktop_host.mjs';
import {
  validateWorkerWasmSchema,
  verifyExpectedCid,
  MoveReplayWindow,
  encodeSyntheticSnapshotPng,
} from '../../examples/alien_os/desktop/web/desktop_worker.mjs';
import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from '../../examples/alien_os/desktop/web/desktop_worklet.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(HERE, '../..');
const DIST_DIR = process.env.ALIEN_DESKTOP_DIST || path.join(REPO_ROOT, 'dist', 'alien-os-desktop');
const REQUIRE_BROWSER = process.argv.includes('--require-browser') || process.env.ALIEN_REQUIRE_BROWSER === '1';

const EXPECTED_AOSD1 = '6b929548896448ed7813e72fb87a847b696e8ab0f4173b92d51122515e042977';
const EXPECTED_LOCK_512X300_SHA = '0653c866ce3caeebd4b4ece4c28b25c28472f333e30b3eb190bae37d0c4ec34b';
const EXPECTED_UNLOCK_512X300_SHA = '0b2fc857109964cdc72d63fd8d81a18c9905bc4cdb68e196b99c145b121f1e55';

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

function rawBootCode(k, manifestStr) {
  const raw = new TextEncoder().encode(manifestStr);
  const mp = k._allocBytes(raw);
  const op = k._allocBytes(new Uint8Array(8192));
  try {
    return Number(k.e.os_k_boot(7n, 0n, mp, BigInt(raw.length), op, 8192n));
  } finally {
    k.e.alien_wasm_free(mp);
    k.e.alien_wasm_free(op);
  }
}

// Group 1: Boot nonce entropy, re-boot auth, private #hostToken, host_token on host_ctrl & ui_host_*,
// lock-state enum (1=UNLOCKED, 3=LOCKING, 4=UNLOCKING-DISPLAY), honest 2-step handoff & clock isolation.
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

  // Finding 1a + Opus L2: os_k_boot MUST reject missing, short (<64), uppercase, non-hex or uniform host_nonce with -2!
  const kNonce = await loadKernel();
  assert.equal(rawBootCode(kNonce, '{"w":512,"h":300}'), -2, 'missing host_nonce must fail -2');
  assert.equal(rawBootCode(kNonce, `{"host_nonce":"${'a'.repeat(63)}"}`), -2, '63-char hex nonce must fail -2');
  assert.equal(rawBootCode(kNonce, `{"host_nonce":"${'A'.repeat(64)}"}`), -2, 'uppercase hex nonce must fail -2');
  assert.equal(rawBootCode(kNonce, `{"host_nonce":"${'g'.repeat(64)}"}`), -2, 'non-hex nonce must fail -2');
  assert.equal(rawBootCode(kNonce, `{"host_nonce":"${'0'.repeat(64)}"}`), -2, 'uniform all-zero nonce must fail -2');
  assert.equal(rawBootCode(kNonce, `{"host_nonce":"${'a'.repeat(64)}"}`), -2, 'uniform single-char nonce must fail -2');
  assert.equal(rawBootCode(kNonce, '{"framed_ro": true, BAD_JSON'), -2, 'corrupt boot manifest must fail -2');
  // Opus L2: JS WasmDesktopKernel.boot() ignores opts.host_nonce override and always generates fresh CSPRNG bytes!
  const kIgnoreOpt = await loadKernel();
  assert.equal(kIgnoreOpt.boot(7, { host_nonce: '0'.repeat(64) }).ok, true, 'boot() must ignore opts.host_nonce override');

  const k1 = await loadKernel();
  // Finding 1b: private #hostToken must NOT be readable on WasmDesktopKernel!
  assert.equal(k1.hostToken, undefined, 'WasmDesktopKernel must use private #hostToken');
  assert.equal('hostToken' in k1, false, 'hostToken must not exist as an own/prototype property');

  const shim1 = new DesktopHostShim(k1, { framedRo: false });
  const b1 = shim1.bootDesktop(390, 300, 1000);
  assert.equal(b1.ok, true);
  assert.equal(b1.host_token, undefined, 'boot status must never leak host_token');
  assert.equal(b1.aosd1_digest, EXPECTED_AOSD1);
  assert.equal(b1.lock_state, 0, 'must boot NEVER-UNLOCKED');
  assert.equal(b1.strip_verified, true);
  assert.equal(b1.fb_w, 512);
  assert.equal(b1.fb_sha256, EXPECTED_LOCK_512X300_SHA, 'pinned locked 512x300 EV-M golden mismatch');
  assert.equal(sha256Hex(k1.readFramebufferRgba(512, 300)), EXPECTED_LOCK_512X300_SHA);

  // Finding 1c: unauthenticated re-boot (missing or wrong host_token) MUST fail with -4!
  const validNonUniformNonce = '0123456789abcdef'.repeat(4);
  assert.equal(rawBootCode(k1, `{"host_nonce":"${validNonUniformNonce}"}`), -4, 're-boot without host_token must fail -4');
  assert.equal(rawBootCode(k1, `{"host_nonce":"${validNonUniformNonce}","host_token":"wrong"}`), -4, 're-boot with wrong host_token must fail -4');

  // Finding 1d: forged host_ctrl AND forged ui_host_* (ep="host" or dom="host") MUST fail ERR_PERM!
  const forgedCtrl = k1.execJson({ ep: 'host', host_token: 'forged', host_ctrl: { op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 } });
  assert.equal(forgedCtrl.code, 'ERR_PERM');
  const forgedHostSvc = k1.execJson({ ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: 1, body: JSON.stringify({ op: 'ui_host_sak', args: [1, 1] }) });
  assert.equal(forgedHostSvc.code, 'ERR_PERM');
  const forgedDomHost = k1.execJson({ ep: 'alien-files', inc: 1, dom: 'host', gen: 1, req_id: 1, body: JSON.stringify({ op: 'ui_host_sak', args: [1, 1] }) });
  assert.equal(forgedDomHost.code, 'ERR_PERM');

  // R242: duplicate JSON keys in os_k_boot manifest / os_k_exec envelope MUST fail closed (-2),
  // unauthenticated host flood MUST NOT evict a pending legitimate host_resps handle!
  assert.equal(rawBootCode(k1, `{"host_nonce":"${validNonUniformNonce}","framed_ro":true,"framed_ro":false}`), -2,
    'R242: duplicate JSON keys in os_k_boot manifest must fail -2');
  const dupEnvBytes = new TextEncoder().encode('{"ep":"alien-files","ep":"host"}');
  const dupEnvPtr = k1._allocBytes(dupEnvBytes);
  let dupEnvRc;
  try { dupEnvRc = Number(k1.e.os_k_exec(dupEnvPtr, BigInt(dupEnvBytes.length))); } finally { k1.e.alien_wasm_free(dupEnvPtr); }
  assert.equal(dupEnvRc, -2, 'R242: duplicate JSON keys in os_k_exec envelope must fail -2');
  const pendingAppRid = k1.execRawHandle({ ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 1, body: JSON.stringify({ op: 'clock_now', args: [] }) });
  assert.ok(pendingAppRid > 0);
  // Check that forged host rejections return EVEN app handles (never touching odd host_resps ring)!
  const forgedRawRid = k1.execRawHandle({ ep: 'host', host_token: 'forged', host_ctrl: { op: 'host_status' } });
  assert.ok(forgedRawRid > 0 && (forgedRawRid % 2) === 0, 'R242: unauthenticated host rejection must use even app handle namespace, never evicting host_resps');
  assert.equal(k1.readHandleJson(forgedRawRid).code, 'ERR_PERM');
  // Cross-incarnation handle confusion in exec-app-k-read MUST fail ERR_PRINCIPAL!
  const crossInc = k1.execJson({ ep: 'alien-pic', inc: 2, dom: 'alien-pic', gen: 1, req_id: 2, k_read_id: pendingAppRid });
  assert.equal(crossInc.code, 'ERR_PRINCIPAL', 'R242: cross-incarnation k_read_id must fail ERR_PRINCIPAL');

  // Resize while LOCKED uses 'lock' frame class and succeeds cleanly!
  const rLockResize = shim1.recomposeViewport(560, 320);
  assert.equal(rLockResize.ok, true);
  assert.equal(shim1.gate.writtenFrames, 2);

  // Wrong passphrase fails ERR_RIGHTS; valid passphrase completes 2-step neutral handoff -> UNLOCKED (1)!
  const badU = shim1.unlockWithFixture('wrong-password', 1020);
  assert.equal(badU.ok, null);
  assert.equal(badU.code, 'ERR_RIGHTS');

  shim1.recomposeViewport(512, 300);
  const okU = shim1.unlockWithFixture('alien-demo-unlock', 1600);
  assert.equal(okU.ok, true);
  assert.equal(okU.lock_state, 1, 'Finding 2: SESSION-UNLOCKED must be 1 (not 3)');
  assert.equal(okU.handoff_latched, true, 'Finding 3: neutral handoff must latch via host_report_present');
  assert.equal(okU.strip_verified, true);
  assert.equal(okU.fb_sha256, EXPECTED_UNLOCK_512X300_SHA, 'pinned unlocked 512x300 EV-M golden mismatch');
  assert.equal(shim1.locked, false);
  assert.equal(shim1.gate.permittedClass, 'ordinary');

  // Finding 2 REGRESSION: resizing while unlocked keeps lock_state === 1, locked === false, 'ordinary' class!
  const rUnlResize = shim1.recomposeViewport(600, 340);
  assert.equal(rUnlResize.ok, true);
  assert.equal(rUnlResize.lock_state, 1);
  assert.equal(shim1.locked, false);
  assert.equal(shim1.gate.permittedClass, 'ordinary');

  // Finding 1e: Untrusted app envelope CANNOT advance or rewind kernel clock; host_tick enforces monotonicity!
  const spoofApp = k1.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 1, now_ms: 9999999, wall_ms: 9999999,
    body: JSON.stringify({ op: 'clock_now', args: [] }),
  });
  assert.equal(spoofApp.status, 'OK');
  assert.equal(spoofApp.result.now_ms, 1600, 'untrusted app envelope must NOT advance kernel clock');
  const hostRew = k1.execHostCtrl({ op: 'host_tick', now_ms: 1500 });
  assert.equal(hostRew.code, 'ERR_ARG', 'host-authenticated clock rewind must fail ERR_ARG');
  const hostFwd = k1.execHostCtrl({ op: 'host_tick', now_ms: 1700 });
  assert.equal(hostFwd.ok, true);
  assert.equal(hostFwd.now_ms, 1700);

  // R2 Finding 6 (Sol M2): ui_host_input routed through os-ui-service-k-exec with typed args + replay dedup!
  const cnt0 = k1.execHostCtrl({ op: 'host_status' }).input_count;
  const inpOk = shim1.forwardInputEvent({ kind: 'PTR-DOWN', x: 24, y: 40, button: 0, viewEpoch: 1, code: '' });
  assert.equal(inpOk.status, 'OK');
  assert.equal(k1.execHostCtrl({ op: 'host_status' }).input_count, cnt0 + 1, 'routed ui_host_input must increment input_count');
  const inpBadArgs = k1.execHostOp('ui_host_input', ['BOGUS_KIND', 'bad'], shim1._nextHostNowMs());
  assert.equal(inpBadArgs.status, 'ERR_ARG', 'invalid ui_host_input args must fail ERR_ARG');
  assert.equal(k1.execHostCtrl({ op: 'host_status' }).input_count, cnt0 + 1, 'invalid ui_host_input must not increment input_count');
  // Test replay deduplication (same req_id + same body does NOT double-count; same req_id + different body -> ERR_STATE):
  const kRep = await loadKernel();
  const sRep = new DesktopHostShim(kRep, { framedRo: false });
  sRep.bootDesktop(512, 300, 1000);
  assert.equal(sRep.unlockWithFixture('alien-demo-unlock', 1005).lock_state, 1);
  const inp1 = kRep.execHostOp('ui_host_input', ['PTR-DOWN', 10, 10, 0, 1, ''], 1010, 50);
  assert.equal(inp1.status, 'OK');
  assert.equal(kRep.execHostCtrl({ op: 'host_status' }).input_count, 1);
  const inpDup = kRep.execHostOp('ui_host_input', ['PTR-DOWN', 10, 10, 0, 1, ''], 1020, 50);
  assert.equal(inpDup.status, 'OK');
  assert.equal(kRep.execHostCtrl({ op: 'host_status' }).input_count, 1, 'Sol M2: replayed ui_host_input req_id must NOT double-count');
  const inpMismatch = kRep.execHostOp('ui_host_input', ['PTR-UP', 99, 99, 0, 1, ''], 1030, 50);
  assert.equal(inpMismatch.status, 'ERR_STATE', 'Sol M2: replayed req_id with different body must fail ERR_STATE');
  assert.equal(kRep.execHostCtrl({ op: 'host_status' }).input_count, 1);

  // R2 Finding 2 (Sol H1): Full Wasm SAK lock fence cycle (0 -> 1 -> SAK -> 2 -> re-unlock -> 1)!
  const sakRes = shim1.triggerSak(1);
  assert.equal(sakRes.status, 'OK');
  assert.equal(sakRes.result.lock_state, 3, 'SAK must enter SESSION-LOCKING (3)');
  assert.equal(shim1.locked, true);
  assert.equal(shim1.gate.permittedClass, 'lock');
  const stAfterSak = k1.execHostCtrl({ op: 'host_status' });
  assert.equal(stAfterSak.lock_state, 2, 'Sol H1: after keystore barrier + lock frame settle, lock_state MUST transition 3 -> 2 (SESSION-LOCKED)');
  assert.equal(stAfterSak.pending_handoff, 'none');
  const reUnlock = shim1.unlockWithFixture('alien-demo-unlock');
  assert.equal(reUnlock.ok, true, 'Sol H1: re-unlock after SAK lock fence MUST succeed');
  assert.equal(reUnlock.lock_state, 1, 'Sol H1: re-unlock must reach SESSION-UNLOCKED (1)');
  assert.equal(shim1.locked, false);
  assert.equal(shim1.gate.permittedClass, 'ordinary');

  // Finding 3 + R2 Finding 5 (Sol M1 / Opus L4): Honest 2-step handoff + atomic resize rebind!
  // 3a. Raw boot without host_report_present refuses host_unlock with ERR_STATE; resize during pending lock handoff rebinds & settles!
  const kH = await loadKernel();
  kH.boot(7, { w: 512, h: 300, now_ms: 1000, framed_ro: false });
  const unlatchedUnlock = kH.execHostCtrl({ op: 'host_unlock', passphrase: 'alien-demo-unlock', now_ms: 1100 });
  assert.equal(unlatchedUnlock.code, 'ERR_STATE', 'host_unlock before lock frame latch must fail ERR_STATE');
  const sH = new DesktopHostShim(kH, { framedRo: false });
  sH._lastHostNowMs = 1100;
  const rebindLock = sH.recomposeViewport(560, 320);
  assert.equal(rebindLock.ok, true);
  assert.equal(kH.execHostCtrl({ op: 'host_status' }).pending_handoff, 'none', 'resize during pending lock handoff must rebind & settle');
  assert.equal(sH.unlockWithFixture('alien-demo-unlock', 1200).lock_state, 1, 'unlock must succeed after rebound lock handoff settles');

  // 3b. Hidden page during unlock handoff keeps kernel in UNLOCKING-DISPLAY (4), refuses lock_handoff=true,
  // and resizing once visible atomically rebinds & completes the neutral handoff -> UNLOCKED (1)!
  let viewVisible = true;
  const kHide = await loadKernel();
  const sHide = new DesktopHostShim(kHide, {
    framedRo: false,
    measureView: () => {
      const v = { visible: viewVisible, w: sHide.curW, h: sHide.curH, backingW: sHide.curW, backingH: sHide.curH, cssW: sHide.curW, cssH: sHide.curH, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true };
      return { ...v, qualified: qualifyView(v) };
    },
  });
  sHide.bootDesktop(512, 300, 1000);
  viewVisible = false; // Hide page right before unlock handoff!
  const uHidden = sHide.unlockWithFixture('alien-demo-unlock', 1100);
  assert.equal(uHidden.ok, true);
  assert.equal(uHidden.lock_state, 4, 'hidden presentation must leave kernel in UNLOCKING-DISPLAY (4)');
  assert.equal(sHide.locked, true);
  const stHide = kHide.execHostCtrl({ op: 'host_status' });
  assert.equal(stHide.lock_state, 4, 'kernel status must remain UNLOCKING-DISPLAY (4)');
  const refuseLockHo = kHide.execHostCtrl({ op: 'host_recompose', w: 540, h: 320, lock_handoff: true });
  assert.equal(refuseLockHo.code, 'ERR_STATE', 'Opus L4: lock_handoff=true during neutral handoff must fail ERR_STATE');
  const appWhileUnlocking = kHide.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 1,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 390, 200, 0] }),
  });
  assert.equal(appWhileUnlocking.status, 'ERR_STATE', 'unlocked app work must be refused while UNLOCKING-DISPLAY (4)');
  viewVisible = true;
  const rebindNeutral = sHide.recomposeViewport(560, 340);
  assert.equal(rebindNeutral.ok, true);
  const stAfterRebind = kHide.execHostCtrl({ op: 'host_status' });
  assert.equal(stAfterRebind.lock_state, 1, 'Sol M1: resize during pending neutral handoff must rebind & settle to UNLOCKED (1)');
  assert.equal(stAfterRebind.pending_handoff, 'none');
  assert.equal(sHide.locked, false);

  // Finding 1f: Authenticated re-boot preserves sticky framed_ro AND active cam_live/mic_live latches!
  const kf = await loadKernel();
  const sf = new DesktopHostShim(kf, { framedRo: false });
  sf.bootDesktop(512, 300, 1000);
  sf.recomposeViewport(512, 300, { camInd: true, micInd: true });
  sf.latchLateFramedRo(true, true);
  // Authority-mutating host_ctrl AND ui_host_* refused while framed_ro = true; read-only ui_host_visibility allowed!
  assert.equal(kf.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).code, 'ERR_STATE');
  assert.equal(kf.execHostOp('ui_host_sak', [1, 1]).code, 'ERR_STATE');
  assert.equal(kf.execHostOp('ui_host_input', ['PTR-DOWN', 10, 10, 0, 1]).code, 'ERR_STATE');
  assert.equal(kf.execHostOp('ui_host_visibility', [true]).status, 'OK');
  const bf2 = kf.boot(8, { w: 512, h: 300, now_ms: 2000, framed_ro: false });
  assert.equal(bf2.framed_ro, true, 'framed_ro MUST stay true across authenticated os_k_boot reboot');
  assert.deepEqual(bf2.required_indicators, ['camera', 'mic'], 'authenticated re-boot MUST preserve cam_live/mic_live latches');
  assert.deepEqual(bf2.indicators, ['camera', 'mic']);

  // Unlock while camera indicator is live MUST preserve camera indicator in unlock frame & pass PresentationGate!
  const kCam = await loadKernel();
  const sCam = new DesktopHostShim(kCam, { framedRo: false });
  sCam.bootDesktop(512, 300, 1000);
  const camOn = sCam.recomposeViewport(512, 300, { camInd: true });
  assert.deepEqual(camOn.required_indicators, ['camera']);
  const writtenBeforeUnlock = sCam.gate.writtenFrames;
  const uCam = sCam.unlockWithFixture('alien-demo-unlock', 1100);
  assert.equal(uCam.ok, true);
  assert.equal(uCam.lock_state, 1);
  assert.deepEqual(uCam.indicators, ['camera'], 'unlock frame must preserve live camera indicator');
  assert.deepEqual(uCam.required_indicators, ['camera']);
  assert.equal(sCam.gate.writtenFrames, writtenBeforeUnlock + 1, 'unlock frame with live camera indicator must write');

  // Sol merge-audit regressions: (a) framed_ro revokes BOTH permits + preserves G7 latches + latches sa_framed_ro;
  // (b) fresh SAK at prev-ls==3 revokes BOTH permits, while cached SAK replay leaves permits & overlays untouched!
  const kRev = await loadKernel();
  const sRev = new DesktopHostShim(kRev, { framedRo: false });
  sRev.bootDesktop(512, 300, 1000);
  sRev.recomposeViewport(512, 300, { camInd: true, micInd: true });
  const stBeforeFrame = kRev.execHostCtrl({ op: 'host_status' });
  sRev.latchLateFramedRo(true, true);
  const stAfterFrame = kRev.execHostCtrl({ op: 'host_status' });
  assert.equal(stAfterFrame.framed_ro, true);
  assert.equal(stAfterFrame.sa_framed_ro, true, 'host_framed_latch must persist sa_framed_ro');
  assert.equal(stAfterFrame.cam_live, true, 'host_framed_latch must preserve G7 cam_live latch');
  assert.equal(stAfterFrame.mic_live, true, 'host_framed_latch must preserve G7 mic_live latch');
  assert.ok(stAfterFrame.cam_permit_rev_gen > stBeforeFrame.cam_permit_rev_gen, 'host_framed_latch must revoke camera permit');
  assert.ok(stAfterFrame.mic_permit_rev_gen > stBeforeFrame.mic_permit_rev_gen, 'host_framed_latch must revoke mic permit');

  const kSak = await loadKernel();
  const sSak = new DesktopHostShim(kSak, { framedRo: false });
  sSak.bootDesktop(512, 300, 1000);
  assert.equal(sSak.unlockWithFixture('alien-demo-unlock', 1100).ok, true);
  const sakReqId = 500;
  const stPreSak1 = kSak.execHostCtrl({ op: 'host_status' });
  const sakFresh = kSak.execHostOp('ui_host_sak', [1, 1], 1200, sakReqId);
  assert.equal(sakFresh.status, 'OK');
  const stPostSak1 = kSak.execHostCtrl({ op: 'host_status' });
  assert.equal(stPostSak1.lock_state, 3, 'fresh SAK must enter LOCKING(3)');
  assert.equal(stPostSak1.ks_barrier_acked_fence, stPostSak1.fence_gen, 'fresh SAK must ack keystore barrier');
  assert.ok(stPostSak1.cam_permit_rev_gen > stPreSak1.cam_permit_rev_gen, 'fresh SAK must revoke camera permit');
  assert.ok(stPostSak1.mic_permit_rev_gen > stPreSak1.mic_permit_rev_gen, 'fresh SAK must revoke mic permit');
  // Second fresh SAK while already in LOCKING(3) must STILL revoke both permits:
  const sakFresh2 = kSak.execHostOp('ui_host_sak', [1, 1], 1250, 501);
  assert.equal(sakFresh2.status, 'OK');
  const stPostSak2 = kSak.execHostCtrl({ op: 'host_status' });
  assert.ok(stPostSak2.cam_permit_rev_gen > stPostSak1.cam_permit_rev_gen, 'SAK at prev-ls==3 must revoke camera permit');
  assert.ok(stPostSak2.mic_permit_rev_gen > stPostSak1.mic_permit_rev_gen, 'SAK at prev-ls==3 must revoke mic permit');
  // Complete lock presentation -> re-unlock -> open overlay -> replay cached SAK req_id: must NOT tear down!
  const rcLk = sSak.recomposeViewport(512, 300, { lockHandoff: true });
  assert.equal(rcLk.ok, true);
  assert.equal(kSak.execHostCtrl({ op: 'host_status' }).lock_state, 2, 'lock presentation after SAK must reach LOCKED(2)');
  assert.equal(sSak.unlockWithFixture('alien-demo-unlock', 1300).ok, true);
  assert.equal(kSak.execHostCtrl({ op: 'host_overlay_open', mode: 'launcher', ref: 0, now_ms: 1350 }).ok, true);
  const stPreReplay = kSak.execHostCtrl({ op: 'host_status' });
  assert.equal(stPreReplay.overlay_mode, 'launcher');
  const sakReplay = kSak.execHostOp('ui_host_sak', [1, 1], 1400, sakReqId);
  assert.equal(sakReplay.status, 'OK');
  const stPostReplay = kSak.execHostCtrl({ op: 'host_status' });
  assert.equal(stPostReplay.lock_state, 1, 'cached SAK replay must NOT re-lock unlocked session');
  assert.equal(stPostReplay.overlay_mode, 'launcher', 'cached SAK replay must NOT clear live overlay');
  assert.equal(stPostReplay.cam_permit_rev_gen, stPreReplay.cam_permit_rev_gen, 'cached SAK replay must NOT re-revoke camera permit');
  assert.equal(stPostReplay.mic_permit_rev_gen, stPreReplay.mic_permit_rev_gen, 'cached SAK replay must NOT re-revoke mic permit');

  // (c) Live-FS watchdog scheduling gap (>1000ms) -> keystore barrier ack -> lock presentation -> LOCKED(2) -> clean unlock!
  const kWg = await loadKernel();
  const sWg = new DesktopHostShim(kWg, { framedRo: false, fsMode: 'live' });
  assert.equal(sWg.bootDesktop(512, 300, 1000).ok, true);
  kWg.bindAppPort('files', { ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1 });
  assert.equal(kWg.execHostCtrl({
    op: 'host_fs_init_fresh', usable_bytes: 262144, fs_nonce: '0123456789abcdef'.repeat(4), now_ms: 1010,
  }).ok, true);
  const wgMeta = kWg.execHostCtrl({ op: 'host_fs_export_meta', now_ms: 1015 });
  assert.equal(wgMeta.ok, true);
  assert.equal(kWg.execHostCtrl({
    op: 'host_fs_mark_persisted',
    store_uuid_hex: wgMeta.store_uuid_hex,
    fs_boot_id: wgMeta.fs_boot_id,
    dirty_seq: wgMeta.dirty_seq,
    sha256: wgMeta.image_sha256 || wgMeta.sha256,
    now_ms: 1020,
  }).ok, true);
  assert.equal(sWg.unlockWithFixture('alien-demo-unlock', 1050).ok, true);
  const stPreWg = kWg.execHostCtrl({ op: 'host_status' });
  assert.equal(stPreWg.lock_state, 1);
  const wgRes = kWg.execAppFs('files', 1, 'afs_query', { space_id: 1 }, { nowMs: 3500 });
  assert.equal(wgRes.body.code, 'ERR_STATE', 'watchdog scheduling gap (>1000ms) must fence afs_query');
  const stPostWg = kWg.execHostCtrl({ op: 'host_status' });
  assert.equal(stPostWg.lock_state, 3, 'watchdog gap must enter LOCKING(3)');
  assert.equal(stPostWg.ks_barrier_acked_fence, stPostWg.fence_gen, 'watchdog gap must complete keystore lock barrier');
  assert.ok(stPostWg.cam_permit_rev_gen > stPreWg.cam_permit_rev_gen, 'watchdog gap must revoke camera permit');
  assert.ok(stPostWg.mic_permit_rev_gen > stPreWg.mic_permit_rev_gen, 'watchdog gap must revoke mic permit');
  const rcWg = sWg.recomposeViewport(512, 300, { lockHandoff: true });
  assert.equal(rcWg.ok, true);
  assert.equal(kWg.execHostCtrl({ op: 'host_status' }).lock_state, 2, 'watchdog lock presentation must reach LOCKED(2)');
  assert.equal(sWg.unlockWithFixture('alien-demo-unlock', 3600).ok, true, 'must unlock cleanly after watchdog lock presentation');
  assert.equal(kWg.execHostCtrl({ op: 'host_status' }).lock_state, 1);

  // (d) SAK during UNLOCKING-DISPLAY(4) clears pending neutral handoff so lock_handoff succeeds cleanly -> LOCKED(2);
  //     and >1000 ms scheduling gap in host_report_present disarms active TCB overlay (no Root 6 bypass).
  const kSakN = await loadKernel();
  const sSakN = new DesktopHostShim(kSakN, { framedRo: false });
  sSakN.bootDesktop(512, 300, 1000);
  const ulHalf = kSakN.execHostCtrl({ op: 'host_unlock', passphrase: 'alien-demo-unlock', now_ms: 1050 });
  assert.equal(ulHalf.ok, true);
  assert.equal(ulHalf.lock_state, 4, 'step 1 unlock must enter UNLOCKING-DISPLAY(4)');
  assert.equal(kSakN.execHostCtrl({ op: 'host_status' }).pending_handoff, 'neutral');
  assert.equal(kSakN.execHostOp('ui_host_sak', [1, 1], 1060, 700).status, 'OK');
  assert.equal(kSakN.execHostCtrl({ op: 'host_status' }).pending_handoff, 'none', 'SAK must clear pending neutral handoff');
  const rcAfterNeutralSak = sSakN.recomposeViewport(512, 300, { lockHandoff: true });
  assert.equal(rcAfterNeutralSak.ok, true, 'lock_handoff recompose after SAK during UNLOCKING-DISPLAY must succeed');
  assert.equal(kSakN.execHostCtrl({ op: 'host_status' }).lock_state, 2, 'must reach LOCKED(2) after SAK during UNLOCKING-DISPLAY');
  assert.equal(sSakN.unlockWithFixture('alien-demo-unlock', 1100).ok, true);
  const ovOpen = kSakN.execHostCtrl({ op: 'host_overlay_open', mode: 'consent_cam', now_ms: 1200 });
  assert.equal(ovOpen.ok, true);
  assert.equal(kSakN.execHostCtrl({
    op: 'host_report_present', sub_id: ovOpen.submission_id, auth_gen: ovOpen.authority_gen,
    view_epoch: 1, verified: true, now_ms: 1210,
  }).ok, true);
  assert.equal(kSakN.execHostCtrl({
    op: 'host_report_present', sub_id: ovOpen.submission_id, auth_gen: ovOpen.authority_gen,
    view_epoch: 1, verified: true, now_ms: 6210,
  }).ok, true);
  const gapAct = kSakN.execHostCtrl({ op: 'host_overlay_action', action: 'allow', view_epoch: 1, now_ms: 6220 });
  assert.equal(gapAct.code, 'ERR_STATE', 'host_report_present after >1000 ms scheduling gap must disarm overlay');

  await assert.rejects(() => WasmDesktopKernel.fromBytes(1024), /Uint8Array or ArrayBuffer/);
  console.log('[PASS] Group 1: Nonce/re-boot auth, private #hostToken, lock-state enum, honest 2-step handoff & clock isolation');
}

// Group 2: Live UiDisplay composition (Finding 4), app deferred os_k_read isolation & fencing (Finding 5),
// ONESHOT burn, dom=11 confinement & deep JSON guards.
async function testServiceCallsAndNegatives() {
  const k = await loadKernel();
  const shim = new DesktopHostShim(k, { framedRo: false });
  shim.bootDesktop(640, 400, 1000);
  const bootLockedFb = k.readFramebufferRgba(640, 400);
  const unl = shim.unlockWithFixture('alien-demo-unlock', 1050);
  assert.equal(unl.ok, true);
  assert.equal(unl.lock_state, 1);
  const emptyUnlockedSha = unl.fb_sha256;

  // 1. Finding 4: AlienFiles creates window + acks configure + commits CompactDisplayFrame -> framebuffer pixels CHANGE!
  const fCr = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 1,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 390, 260, 0] }),
  });
  assert.equal(fCr.ui_version, 1);
  assert.equal(fCr.status, 'OK');
  assert.ok(fCr.result.surface_handle > 0);
  const fAck = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 2,
    body: JSON.stringify({ op: 'ui_configure_ack', args: [fCr.result.surface_handle, fCr.result.configure_seq] }),
  });
  assert.equal(fAck.status, 'OK');
  const compactPayload = JSON.stringify({
    v: 1, seq: 1, w: 390, h: 260, bg: 0x161b22ff, mh: 0,
    c: [
      ['r', 12 * 16, 12 * 16, 366 * 16, 40 * 16, 0x238636ff],
      ['t', 20 * 16, 22 * 16, 12 * 16, 0xffffffff, 'AlienFiles Live'],
    ],
  });
  const fCommit = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 3,
    body: JSON.stringify({ op: 'ui_commit', args: [fCr.result.surface_handle, 1, 1, compactPayload] }),
  });
  assert.equal(fCommit.status, 'OK');
  const afterWindow = shim.recomposeViewport(640, 400);
  assert.equal(afterWindow.ok, true);
  assert.notEqual(afterWindow.fb_sha256, emptyUnlockedSha, 'Finding 4: committing a live CompactDisplayFrame MUST change framebuffer pixels');

  // R2 Finding 1 (Neon H1 / Sol H3): Locate an exact app pixel OUTSIDE the center overlay (ox=140..500, oy=140..260)
  // and strictly below the top TCB strip (y >= 56), then verify SAK lock blanks it back to background (13, 17, 23)!
  const fbWithApp = k.readFramebufferRgba(640, 400);
  let appPx = -1;
  let appPy = -1;
  for (let y = 56; y < 130 && appPx < 0; y++) {
    for (let x = 20; x < 380; x++) {
      const idx = (y * 640 + x) * 4;
      if (fbWithApp[idx] !== 13 || fbWithApp[idx + 1] !== 17 || fbWithApp[idx + 2] !== 23) {
        appPx = x;
        appPy = y;
        break;
      }
    }
  }
  assert.ok(appPx >= 0 && appPy >= 0, 'expected non-background AlienFiles pixel outside center overlay');

  const fTile = k.execJson({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 4,
    body: JSON.stringify({ op: 'ui_object_tile', args: [fCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }),
  });
  assert.equal(fTile.status, 'OK');
  assert.equal(fTile.result.admitted, true);
  assert.equal(fTile.result.job_id, undefined);

  // 2. R2 Finding 3 (Sol H4 / Opus M2 / L1): Unguessable disjoint MAC handles & live deferred os_k_read revalidation!
  const appHid = k.execRawHandle({
    ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 5,
    body: JSON.stringify({ op: 'clock_now', args: [] }),
  });
  assert.ok(appHid > 0 && appHid % 2 === 0, 'app handle must be an even non-zero 52-bit MAC handle');
  const appReadOk = k.readHandleJson(appHid);
  assert.equal(appReadOk.status, 'OK');
  // R434: a ui_host_sak the service rejects (malformed args) must NOT bump app reset_gen: deferred reads stay live.
  const badSak = k.execHostOp('ui_host_sak', ['not-a-number']);
  assert.notEqual(badSak.status, 'OK', 'R434: malformed ui_host_sak must be rejected');
  assert.equal(k.readHandleJson(appHid).status, 'OK', 'R434: rejected ui_host_sak must not bump app reset_gen');
  // Raw sequential probes against os_k_read MUST fail with -2!
  const probeBuf = k._allocBytes(new Uint8Array(1024));
  try {
    for (const guess of [1000000n, 1000001n, 1000002n, 1000003n, 1n, 2n, 3n]) {
      assert.equal(Number(k.e.os_k_read(guess, probeBuf, 1024n)), -2, `sequential probe ${guess} must fail -2`);
    }
  } finally {
    k.e.alien_wasm_free(probeBuf);
  }
  // Cross-endpoint read attempt (alien-pic reading alien-files handle) MUST fail ERR_PRINCIPAL!
  const crossRead = k.execJson({ ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 90, k_read_id: appHid });
  assert.equal(crossRead.status, 'ERR_PRINCIPAL');
  // Odd host handle read attempt by an app MUST fail ERR_PERM!
  const hostReadByApp = k.execJson({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 91, k_read_id: 1000001 });
  assert.equal(hostReadByApp.status, 'ERR_PERM');
  // Obtain deferred k_read_id handle BEFORE SAK, then lock/SAK -> final os_k_read MUST fail closed ERR_STATE!
  const deferredKReadHid = k.execRawHandle({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 92, k_read_id: appHid });
  assert.ok(deferredKReadHid > 0 && deferredKReadHid % 2 === 0);

  // 3. AlienPic: cannot tile AlienFiles slot 10; kernel ONESHOT net_flow_export burns slot 77 irreversibly!
  const pCr = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 1,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 480, 320, 0] }),
  });
  assert.equal(pCr.status, 'OK');
  const pBadTile = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 2,
    body: JSON.stringify({ op: 'ui_object_tile', args: [pCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }),
  });
  assert.equal(pBadTile.status, 'ERR_PERM');

  k.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 });
  const flw1 = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 3,
    body: JSON.stringify({ op: 'net_flow_export', args: [77, 7] }),
  });
  assert.equal(flw1.status, 'OK');
  assert.equal(flw1.result.mode, 'FLOW_ONLY');
  const flw2 = k.execJson({
    ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 4,
    body: JSON.stringify({ op: 'net_flow_export', args: [77, 7] }),
  });
  assert.equal(flw2.status, 'ERR_STALE');

  // 4. Inspector (dom=11) confinement & redacted pages.
  const iCr = k.execJson({
    ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 1,
    body: JSON.stringify({ op: 'ui_surface_create', args: [1, 0, 400, 300, 0] }),
  });
  assert.equal(iCr.status, 'ERR_RIGHTS');
  const iPg = k.execJson({
    ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 2,
    body: JSON.stringify({ op: 'ui_inspect', args: [1, 1, 0] }),
  });
  assert.equal(iPg.status, 'OK');
  assert.ok(Array.isArray(iPg.result.rows) && iPg.result.rows.length >= 6);
  for (const row of iPg.result.rows) {
    assert.equal(row.cid, undefined);
    assert.equal(row.passphrase, undefined);
  }

  // Deeply nested JSON inside body string (arrays & objects) MUST return committed ERR_ARG!
  for (const depth of [50, 3000]) {
    const deepRes = k.execJson({
      ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 10 + depth,
      body: '['.repeat(depth) + ']'.repeat(depth),
    });
    assert.equal(deepRes.status, 'ERR_ARG');
    assert.equal(deepRes.committed, true);
  }
  for (const depth of [16, 22, 37]) {
    const objRes = k.execJson({
      ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 4000 + depth,
      body: '{"a":'.repeat(depth) + '1' + '}'.repeat(depth),
    });
    assert.equal(objRes.status, 'ERR_ARG');
    assert.equal(objRes.committed, true);
  }
  const deepEnv = new TextEncoder().encode(`{"ep":"alien-files","inc":1,"dom":"alien-files","gen":1,"req_id":4100,"body":"{}","x":${'{"a":'.repeat(23)}1${'}'.repeat(23)}}`);
  const dep = k._allocBytes(deepEnv);
  try {
    assert.equal(Number(k.e.os_k_exec(dep, BigInt(deepEnv.length))), -2);
  } finally {
    k.e.alien_wasm_free(dep);
  }

  // R2 Finding 1 + 3: Trigger SAK -> assert exact app pixel outside overlay matches boot empty-TCB background
  // byte-for-byte (zero app pixels leaked) AND both appHid and deferred k_read_id handle fail closed with ERR_STATE!
  assert.equal(shim.triggerSak(1).status, 'OK');
  const fbAfterSak = k.readFramebufferRgba(640, 400);
  const sakIdx = (appPy * 640 + appPx) * 4;
  const emptyBgPx = [bootLockedFb[sakIdx], bootLockedFb[sakIdx + 1], bootLockedFb[sakIdx + 2]];
  assert.notDeepEqual([fbWithApp[sakIdx], fbWithApp[sakIdx + 1], fbWithApp[sakIdx + 2]], emptyBgPx);
  assert.deepEqual([fbAfterSak[sakIdx], fbAfterSak[sakIdx + 1], fbAfterSak[sakIdx + 2]], emptyBgPx,
    'Neon H1 / Sol H3: SAK lock frame MUST blank all app pixels outside center overlay to TCB background');
  const readAfterLock = k.readHandleJson(appHid);
  assert.equal(readAfterLock.status, 'ERR_STATE', 'deferred app read must fail ERR_STATE after lock');
  const readKReadAfterLock = k.readHandleJson(deferredKReadHid);
  assert.equal(readKReadAfterLock.status, 'ERR_STATE', 'Sol M6: live deferred k_read_id handle must fail ERR_STATE after SAK lock');

  // R2 Finding 1: Late framed_ro latch with AlienFiles open MUST blank exact app pixel back to TCB background!
  const kF = await loadKernel();
  const sF = new DesktopHostShim(kF, { framedRo: false });
  sF.bootDesktop(640, 400, 1000);
  sF.unlockWithFixture('alien-demo-unlock', 1050);
  const launchedF = sF.launchApp('alien-files');
  assert.equal(launchedF.ok, true);
  const hidF = kF.execRawHandle({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 99, body: JSON.stringify({ op: 'clock_now', args: [] }) });
  sF.latchLateFramedRo(false, false);
  const fbAfterFramed = kF.readFramebufferRgba(640, 400);
  assert.deepEqual([fbAfterFramed[sakIdx], fbAfterFramed[sakIdx + 1], fbAfterFramed[sakIdx + 2]], emptyBgPx,
    'Neon H1 / Sol H3: framed_ro frame MUST blank all app pixels outside center overlay to TCB background');
  assert.equal(kF.readHandleJson(hidF).status, 'ERR_STATE', 'deferred app read must fail ERR_STATE after framed_ro');

  // R2 Finding 1: Quarantine frame with AlienFiles open MUST blank exact app pixel back to TCB background!
  const kQ = await loadKernel();
  const sQ = new DesktopHostShim(kQ, { framedRo: false });
  sQ.bootDesktop(640, 400, 1000);
  sQ.unlockWithFixture('alien-demo-unlock', 1050);
  assert.equal(sQ.launchApp('alien-files').ok, true);
  const hidQ = kQ.execRawHandle({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 99, body: JSON.stringify({ op: 'clock_now', args: [] }) });
  kQ.execHostCtrl({ op: 'host_w1_setup', draw_id: 12, quarantined: true });
  sQ.recomposeViewport(640, 400);
  const fbAfterQuar = kQ.readFramebufferRgba(640, 400);
  assert.deepEqual([fbAfterQuar[sakIdx], fbAfterQuar[sakIdx + 1], fbAfterQuar[sakIdx + 2]], emptyBgPx,
    'Neon H1 / Sol H3: quarantine frame MUST blank all app pixels outside center overlay to TCB background');
  assert.equal(kQ.readHandleJson(hidQ).status, 'ERR_STATE', 'deferred app read must fail ERR_STATE after quarantine');

  console.log('[PASS] Group 2: Live UiDisplay composition, deferred os_k_read isolation/fencing, ONESHOT burn & dom=11 confinement');
}

// Group 3: Production Worker TC1 schema verification + fail-closed CID + bounded MoveReplayWindow (Finding 9).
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

  assert.equal(verifyExpectedCid(undefined, EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid(null, EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid('not-64-hex', EXPECTED_AOSD1), false);
  assert.equal(verifyExpectedCid(EXPECTED_AOSD1.toUpperCase(), EXPECTED_AOSD1), false);

  // Finding 9 REGRESSION: MoveReplayWindow stays strictly bounded <= 256 and rejects all replays!
  const mrw = new MoveReplayWindow(256);
  for (let i = 1; i <= 1000; i++) {
    assert.equal(mrw.tryAccept(i), true);
    assert.equal(mrw.tryAccept(i), false, `immediate replay of ${i} must fail`);
    assert.ok(mrw.window.size <= 256, `window size exceeded 256: ${mrw.window.size}`);
  }
  assert.equal(mrw.tryAccept(1), false, 'evicted low moveId <= hwmMoveId must be rejected');
  assert.equal(mrw.tryAccept(500), false, 'evicted mid moveId <= hwmMoveId must be rejected');
  assert.equal(mrw.tryAccept(900), false, 'in-window moveId must be rejected');
  assert.equal(mrw.tryAccept(1001), true);

  const basePorts = [
    { mod: 'env', name: 'port_exec', kind: 'fn' },
    { mod: 'env', name: 'port_read', kind: 'fn' },
    { mod: 'env', name: 'port_wait', kind: 'fn' },
  ];
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: basePorts, definedMem: { flags: 1, min: 1, max: 16 } })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 3, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 0, min: 16 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 5, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'port_exec', kind: 'fn' }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'fetch', kind: 'fn' }, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }] })).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 1024 }] }), { maxPages: 512 }).ok, false);
  assert.equal(validateWorkerWasmSchema(makeHostileWasm({ imports: [...basePorts, { mod: 'env', name: 'memory', kind: 'mem', flags: 1, min: 16, max: 64 }], version: [2, 0, 0, 0] })).ok, false);
  assert.equal(validateWorkerWasmSchema(1024).ok, false);
  const validUiDecode = fs.readFileSync(path.join(DIST_DIR, 'ui_decode.wasm'));
  assert.equal(validateWorkerWasmSchema(validUiDecode, { maxPages: 65536 }).ok, false);
  assert.equal(validateWorkerWasmSchema(validUiDecode, { maxPages: 0 }).ok, false);
  assert.equal(validateWorkerWasmSchema([...validUiDecode]).ok, false);
  assert.equal(validateWorkerWasmSchema(validUiDecode).ok, true);
  assert.equal(Object.keys(manifest.workers).length, 6, 'expected 6 production TC1 workers');
  console.log('[PASS] Group 3: All 6 TC1 Worker modules certified, fail-closed CID, bounded MoveReplayWindow & hostile schemas rejected');
}

// Group 4 (W1 + Sol M1): Single-settlement across concurrent rejected draws, synchronous retirement on takeover,
// keeping activeDrawId when satisfied on indicator expansion, qstate != RUNNING & post-freeze write-cut.
async function testW1SingleSettlement() {
  for (const order of [['write-cut', 'report', 'cancelled'], ['write-cut', 'cancelled', 'report']]) {
    const k = await loadKernel();
    k.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
    k.execHostCtrl({ op: 'host_w1_setup', draw_id: 77, quarantined: true });
    let settledCount = 0;
    let stepIdx = 1;
    for (const step of order) {
      const r = k.execHostOp('ui_host_present', step === 'write-cut' ? ['write-cut', 77, true] : [step, 77], 1050 + stepIdx++ * 10);
      assert.equal(r.status, 'OK');
      if (r.result.settled_now === true) settledCount++;
    }
    assert.equal(settledCount, 1, `W1 violated for order ${order.join('->')}: settledCount=${settledCount}`);
  }

  const kf = await loadKernel();
  kf.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
  kf.execHostCtrl({ op: 'host_w1_setup', draw_id: 88, quarantined: false });
  const rw = kf.execHostOp('ui_host_present', ['write-cut', 88, true], 3500);
  assert.equal(rw.status, 'OK');
  assert.equal(rw.result.recorded, true);
  assert.equal(Boolean(kf.execHostOp('ui_host_present', ['report', 88], 3520).result.settled_now), false);
  assert.equal(Boolean(kf.execHostOp('ui_host_present', ['cancelled', 88], 3530).result.settled_now), false);
  const stAfter = kf.execHostCtrl({ op: 'host_status' });
  assert.equal(stAfter.pending_draw_settled, true);
  assert.equal(stAfter.qstate, 0);

  const pg = new PresentationGate();
  pg.installAuthority(2, 'ordinary', ['camera']);
  const d1 = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => {});
  assert.equal(d1.written, true);
  const d2 = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 2, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(d2.written, false);
  assert.equal(d2.reason, 'SLOT_BUSY');
  const s1 = pg.settleDraw(d1.drawId, 'report', { w: 410, qualified: true });
  assert.equal(s1.settledNow, true);
  assert.equal(s1.qualified, false);
  assert.equal(pg.settleDraw(d1.drawId, 'cancelled', { w: 390, qualified: true }).settledNow, false);

  const dBadStrip = pg.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 3, stripVerified: false, indicators: ['camera'] }, { w: 390, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(dBadStrip.written, false);
  assert.equal(dBadStrip.reason, 'STRIP_UNVERIFIED');

  // Finding 6a (Sol M1): Indicator expansion when pending frame ALREADY carries the new indicator MUST keep activeDrawId!
  const pgKeep = new PresentationGate();
  pgKeep.installAuthority(1, 'ordinary', []);
  const dk = pgKeep.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => {});
  assert.equal(dk.written, true);
  assert.equal(pgKeep.activeDrawId, dk.drawId);
  assert.equal(pgKeep.setRequiredIndicators(['camera']), true);
  assert.equal(pgKeep.activeDrawId, dk.drawId, 'Sol M1: pending frame already carrying camera MUST keep activeDrawId');
  const dBusy = pgKeep.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 2, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => { throw new Error('must not write while satisfied draw active'); });
  assert.equal(dBusy.written, false);
  assert.equal(dBusy.reason, 'SLOT_BUSY');
  const sk = pgKeep.settleDraw(dk.drawId, 'report', { w: 512, qualified: true });
  assert.equal(sk.settledNow, true);
  assert.equal(sk.qualified, true);

  // Finding 6b (Sol M1): Authority takeover synchronously retires superseded draw BEFORE clearing activeDrawId!
  const pgT = new PresentationGate();
  pgT.installAuthority(2, 'ordinary', []);
  const td1 = pgT.tryWriteCut({ authorityGen: 2, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: [] }, { w: 390, qualified: true }, () => {});
  assert.equal(td1.written, true);
  pgT.installAuthority(3, 'teardown', ['camera']);
  assert.equal(pgT.activeDrawId, 0);
  assert.equal(pgT.settledCount.get(td1.drawId), 1, 'Sol M1: superseded draw must be retired synchronously once');
  const td2 = pgT.tryWriteCut({ authorityGen: 3, frameClass: 'teardown', submissionId: 2, stripVerified: true, indicators: ['camera'] }, { w: 390, qualified: true }, () => {});
  assert.equal(td2.written, true);
  assert.equal(pgT.settleDraw(td1.drawId, 'report', { w: 390, qualified: true }).settledNow, false, 'already retired draw must never settle twice');
  assert.equal(pgT.settleDraw(td2.drawId, 'report', { w: 390, qualified: true }).settledNow, true);

  // Indicator escalation when pending frame LACKS new indicator synchronously retires it & admits replacement:
  const pgStrict = new PresentationGate();
  assert.equal(pgStrict.installAuthority(1, 'invalid_class', []), false);
  assert.equal(pgStrict.installAuthority(1, 'ordinary', []), true);
  const dEmptySnap = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: [] }, {}, () => {});
  assert.equal(pgStrict.settleDraw(dEmptySnap.drawId, 'report', {}).qualified, false);
  const dNoCam = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 2, stripVerified: true, indicators: [] }, { w: 512, qualified: true }, () => {});
  assert.equal(pgStrict.setRequiredIndicators(['camera']), true);
  assert.equal(pgStrict.settledCount.get(dNoCam.drawId), 1);
  const dWithCam = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 3, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => {});
  assert.equal(dWithCam.written, true);
  pgStrict.settleDraw(dWithCam.drawId, 'report', { w: 512, qualified: true });
  const dStr = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: 4, stripVerified: true, indicators: 'xcameray' }, { w: 512, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(dStr.written, false);
  assert.equal(dStr.reason, 'MISSING_INDICATOR');
  pgStrict.settleDraw(dStr.drawId, 'cancelled', { w: 512, qualified: true });
  const dInf = pgStrict.tryWriteCut({ authorityGen: 1, frameClass: 'ordinary', submissionId: Infinity, stripVerified: true, indicators: ['camera'] }, { w: 512, qualified: true }, () => { throw new Error('must not write'); });
  assert.equal(dInf.written, false);
  pgStrict.settleDraw(dInf.drawId, 'cancelled', { w: 512, qualified: true });
  console.log('[PASS] Group 4 (W1/Sol M1): Single-settlement, keep-when-satisfied, sync-retire-on-takeover & qstate!=RUNNING');
}

// Group 5 (W6): 64 picker tiles complete with retiringSlots === 0 + falsifiable abort cap.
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
    assert.equal(pool.retiringSlots, 0);
  }
  const elapsedMs = performance.now() - t0;
  assert.equal(pool.completedCount, 64);

  assert.equal(pool.startJob(65), true);
  assert.equal(pool.abortJob(65), true);
  assert.equal(pool.retiringSlots, 1);
  assert.equal(pool.startJob(66), true);
  assert.equal(pool.abortJob(66), true);
  assert.equal(pool.retiringSlots, 2);
  assert.equal(pool.canAdmit(), false);
  assert.equal(pool.onRetiringSettled(), true);
  assert.equal(pool.onRetiringSettled(), true);
  assert.equal(pool.retiringSlots, 0);
  assert.equal(pool.canAdmit(), true);
  console.log(`[PASS] Group 5 (W6): 64/64 picker tiles completed in ${elapsedMs.toFixed(1)} ms (retiringSlots=0) + falsifiable abort cap verified`);
}

// Group 6: Late framed_ro teardown, Worklet M-8 retirement, strict 1:1 DPR qualifyView & canvas-local pointer mapping (Finding 7), SAK chords & trap halt.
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
  assert.equal(lt.fb_w, 600);
  assert.equal(sl.deferredRender, null);
  assert.equal(sl.renderCurrentFramebuffer(NaN, 300, 'teardown', 99, lt.authority_gen, true, ['camera']).reason, 'BAD_DIMS');
  assert.equal(sl.unlockWithFixture('alien-demo-unlock', 1200).ok, false);

  // Finding 7 + R2 Finding 8 (Sol M10): exact 0-px DPR qualifyView() and stage ancestor clipping check!
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 1280, backingH: 756, cssW: 1280, cssH: 756 }), true);
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 2, backingW: 780, backingH: 1200, cssW: 390, cssH: 600 }), true);
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 513, backingH: 300, cssW: 512, cssH: 300 }), false, 'Sol M10: 1-px DPR width mismatch must be rejected');
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 512, backingH: 301, cssW: 512, cssH: 300 }), false, 'Sol M10: 1-px DPR height mismatch must be rejected');
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: false, identityTransform: true, dpr: 1, backingW: 512, backingH: 300, cssW: 512, cssH: 300 }), false, 'Sol M10: stage-clipped canvas must be rejected');
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 512, backingH: 844, cssW: 390, cssH: 844 }), false, 'CSS-stretched canvas must be rejected as unqualified');
  assert.equal(qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 2, backingW: 780, backingH: 1200, cssW: 390, cssH: 844 }), false, 'height-stretched canvas must be rejected as unqualified');

  // R2 Finding 7 (Sol M3): Trusted live host clock progression & periodic host_tick timer with destroy() cleanup!
  const kClk = await loadKernel();
  const sClk = new DesktopHostShim(kClk, { framedRo: false });
  sClk.bootDesktop(512, 300);
  const t0 = kClk.execHostCtrl({ op: 'host_status' }).now_ms;
  sClk.startTickTimer(20);
  await new Promise((r) => setTimeout(r, 65));
  const t1 = kClk.execHostCtrl({ op: 'host_status' }).now_ms;
  sClk.destroy();
  assert.ok(t1 > t0, `Sol M3: periodic host_tick must advance kernel now_ms while idle (t0=${t0}, t1=${t1})`);
  const tStopped = kClk.execHostCtrl({ op: 'host_status' }).now_ms;
  await new Promise((r) => setTimeout(r, 45));
  assert.equal(kClk.execHostCtrl({ op: 'host_status' }).now_ms, tStopped, 'destroy() must stop periodic host_tick timer');

  // Worklet M-8 posted-block retirement:
  const wc = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);
  for (let i = 0; i < 8; i++) assert.equal(wc.tryConsumeCredit(), true);
  assert.equal(wc.tryConsumeCredit(), false);
  wc.beginRetire();
  assert.equal(wc.completeWorkletRetire().ok, false);
  for (let i = 0; i < 8; i++) assert.equal(wc.releaseCredit(1), true);
  assert.equal(wc.completeWorkletRetire().type, 'retire_ack');
  assert.equal(wc.completeWorkletRetire().ok, false);
  assert.equal(wc.canStartReplacement(), false);
  wc.onContextClose(true);
  assert.equal(wc.canStartReplacement(), true);

  // Finding 7 + 8 REGRESSION: canvas-local device-pixel pointer mapping + SAK chord Ctrl+Alt+Shift+Escape!
  const inp = new InputNormalizer();
  const v = { visible: true, w: 780, h: 1200, backingW: 780, backingH: 1200, cssW: 390, cssH: 600, dpr: 2, ox: 10, oy: 44, top: true, opener: false, inViewport: true, identityTransform: true };
  assert.deepEqual(inp.onPointerEvent({ isTrusted: false, type: 'pointerdown', pointerType: 'mouse', buttons: 1 }, v), []);
  const pid0 = inp.onPointerEvent({ isTrusted: true, type: 'pointerdown', pointerType: 'touch', pointerId: 0, clientX: 60, clientY: 94, timeStamp: 5 }, v);
  assert.equal(pid0[0].pointerId, 0);
  assert.equal(pid0[0].x, 100, 'canvas-local device X = (60 - 10) * 2 = 100');
  assert.equal(pid0[0].y, 100, 'canvas-local device Y = (94 - 44) * 2 = 100');
  assert.equal(inp.onKeyEvent({ isTrusted: true, type: 'keydown', repeat: false, ctrlKey: true, altKey: true, shiftKey: true, code: 'Escape', key: 'Escape', timeStamp: 8 }, v).kind, 'SAK');
  assert.equal(inp.onKeyEvent({ isTrusted: true, type: 'keydown', repeat: false, ctrlKey: true, altKey: true, code: 'KeyL', key: 'l', timeStamp: 9 }, v).kind, 'SAK');
  const d1 = inp.onPointerEvent({ isTrusted: true, type: 'pointerdown', pointerType: 'mouse', buttons: 1, clientX: 50, clientY: 80, timeStamp: 10 }, v);
  assert.equal(d1[0].button, 0);
  const d2 = inp.onPointerEvent({ isTrusted: true, type: 'pointermove', pointerType: 'mouse', buttons: 3, clientX: 52, clientY: 80, timeStamp: 12 }, v);
  assert.equal(d2[0].button, 2);
  const canc = inp.onPointerEvent({ isTrusted: true, type: 'pointercancel', pointerType: 'mouse', buttons: 3, pointerId: 1, timeStamp: 14 }, v);
  assert.equal(canc[0].kind, 'PTR-RETIRE');
  for (let i = 0; i < 350; i++) {
    inp.onPointerEvent({ isTrusted: true, type: 'pointermove', pointerType: 'mouse', buttons: 0, clientX: i, clientY: 50, timeStamp: 20 + i }, v);
  }
  assert.ok(inp.events.length <= 256);

  let trackStopped = 0;
  let workerKilled = 0;
  let audioStopped = 0;
  sl.activeTracks.push({ stop() { trackStopped++; } });
  sl.workers.set('w1', { terminate() { workerKilled++; } });
  sl.activeAudioSources.push({ stop() { audioStopped++; }, disconnect() {} });
  sl.teardownMediaAndWorkers();
  assert.equal(trackStopped, 1);
  assert.equal(workerKilled, 1);
  assert.equal(audioStopped, 1);
  assert.equal(sl.worklet.retiring, true);

  sl.mediaRecentlyActive = true;
  sl.startTickTimer(60000);
  assert.notEqual(sl._tickTimer, null);
  const h = sl.haltTrap('synthetic panic');
  assert.equal(h.halted, true);
  assert.equal(sl._tickTimer, null, 'R242: haltTrap must synchronously clear tick timer');
  assert.equal(sl.gate.permittedClass, 'emergency');

  // R242: InputNormalizer.measureView MUST bump viewEpoch on opener and cssW/cssH changes,
  // and onPointerEvent MUST sanitize non-finite clientX/clientY!
  const inp2 = new InputNormalizer();
  const vm0 = inp2.measureView(v);
  const vmOpener = inp2.measureView({ ...v, opener: true });
  assert.equal(vmOpener.viewEpoch, vm0.viewEpoch + 1, 'R242: opener change must bump viewEpoch');
  const vmCss = inp2.measureView({ ...v, opener: true, cssW: 389 });
  assert.equal(vmCss.viewEpoch, vmOpener.viewEpoch + 1, 'R242: cssW change must bump viewEpoch');
  const infPtr = inp2.onPointerEvent({ isTrusted: true, type: 'pointermove', pointerType: 'mouse', buttons: 0, clientX: Infinity, clientY: NaN, timeStamp: 1 }, v);
  assert.equal(Number.isFinite(infPtr[0].x) && Number.isFinite(infPtr[0].y), true, 'R242: non-finite pointer coords must sanitize to finite ints');
  // R242: stale _finishSettledDraw after haltTrap MUST NOT flip locked=false or overwrite status!
  sl.locked = true;
  let lastSt = 'Halted';
  sl.onStatusChange = (s) => { lastSt = s; };
  sl._finishSettledDraw({ drawId: 9999, written: true }, 'neutral', 1, 1, { qualified: true });
  // R434: drawId 9999 never settles, so the line above never reaches the guarded code; drive a REAL pending draw
  // through every guard layer with a recording kernel stub (halted, framed_ro, superseded authority, trap during
  // host_report_present, monotonic now_ms, failed installAuthority).
  const r434 = (setup, lock, cls, gen) => {
    const calls = [];
    const s = new DesktopHostShim({ _lastNowMs: 250, execHostCtrl(c) { calls.push(c); if (s._r434trap) s.halted = true; return { ok: true, lock_state: lock, latched: true }; } }, { framedRo: false });
    let st = 'init'; s.onStatusChange = (x) => { st = x; }; s._lastHostNowMs = 100;
    const g = setup(s);
    s.gate.pendingDraws.set(77, { drawId: 77, authGen: g, frameClass: cls, subId: 1, indicators: [], written: true, settled: false, retiredByTakeover: false, viewSnap: null });
    s._finishSettledDraw({ drawId: 77, written: true }, cls, 1, gen === undefined ? g : gen, null);
    return { s, calls, st };
  };
  let q = r434((s) => { s.halted = true; return s.gate.authorityGen; }, 1, 'neutral');
  assert.ok(q.calls.length === 0 && q.s.locked === true, 'R434: halted shim must not report a stale settled draw');
  q = r434((s) => { s.framedRo = true; return s.gate.authorityGen; }, 1, 'neutral');
  assert.ok(q.calls.length === 0 && q.s.locked === true, 'R434: framed_ro shim must not report a stale settled draw');
  q = r434((s) => { const g0 = s.gate.authorityGen; s.gate.installAuthority(g0 + 5, 'ordinary', []); return g0; }, 1, 'neutral');
  assert.ok(q.calls.length === 0 && q.s.locked === true, 'R434: superseded authorityGen must not report');
  q = r434((s) => { s._r434trap = true; return s.gate.authorityGen; }, 1, 'neutral');
  assert.ok(q.s.locked === true && q.st !== 'Unlocked', 'R434: a trap during host_report_present must not unlock');
  q = r434((s) => s.gate.authorityGen, 2, 'lock');
  assert.ok(q.calls.length === 1 && q.calls[0].now_ms === 250, 'R434: host_report_present now_ms must be max(host, kernel)');
  q = r434((s) => { s.gate.installAuthority = () => false; return s.gate.authorityGen; }, 1, 'neutral');
  assert.ok(q.s.locked === true && q.st !== 'Unlocked', 'R434: a failed installAuthority must not unlock');
  q = r434((s) => s.gate.authorityGen, 1, 'neutral');
  assert.ok(q.calls.length === 1 && q.s.locked === false && q.st === 'Unlocked', 'R434: control: live neutral latch unlocks');
  assert.equal(sl.locked, true, 'R242: halted shim must never unlock on stale draw');
  assert.equal(lastSt, 'Halted', 'R242: halted shim must keep Halted status');
  console.log('[PASS] Group 6: Late framed_ro, Worklet M-8, 1:1 DPR qualifyView, canvas-local pointer mapping, SAK & trap');
}

// Group 7: Interactive flagship desktop kernel flows: OPFS fallback, TCB Launcher + Root 6 exposure delay,
// multi-app launch (incl. AlienBrowser KIND-SUB dom=100 & TCB Inspector dom=11), titlebar drag clamping
// strictly below 40 px strip, window focus/close/relaunch, Camera/Photo/Revoke consent, SAK menu & Audio chime.
async function testInteractiveDesktopFlows() {
  const store = new OpfsPhotoStore();
  assert.equal(await store.init(), 'memory', 'Node environment must fall back cleanly to memory backend');
  assert.equal(store.list().length, 4);
  await store.addItem('field_note.png', 'demo');
  assert.equal(store.list().length, 5);

  const k = await loadKernel();
  const shim = new DesktopHostShim(k, { framedRo: false });
  shim.bootDesktop(1280, 756, 1000);
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

  // 1. TCB Launcher + Root 6 400 ms exposure delay enforcement:
  const openL = shim.openOverlay('launcher', 0);
  assert.equal(openL.ok, true);
  assert.equal(openL.overlay_mode, 'launcher');
  const shownAt = openL.overlay_shown_ms;
  const earlyLaunch = shim.actOnOverlay('launch', 'alien-files', shownAt + 150);
  assert.equal(earlyLaunch.ok, null, 'Root 6 must refuse launcher click before 400 ms');
  assert.equal(earlyLaunch.code, 'ERR_STATE');
  const okLaunch = shim.actOnOverlay('launch', 'alien-files', shownAt + 450);
  assert.equal(okLaunch.ok, true);
  assert.equal(okLaunch.decision, 'launch');
  assert.equal(shim.getWindows().windows.some((w) => w.dom === 3), true, 'Launcher must open AlienFiles');

  // 2. Launch AlienPic, AlienBrowser (with KIND-SUB dom=100, c_in_mask=0), and TCB Inspector (dom=11):
  const rPic = shim.launchApp('alien-pic');
  assert.equal(rPic.ok, true);
  const rBrw = shim.launchApp('alien-browser');
  assert.equal(rBrw.ok, true);
  assert.ok(rBrw.sub_sid > 0, 'AlienBrowser must create a commit-only KIND-SUB child surface');
  const rInsp = shim.launchApp('sec-inspector');
  assert.equal(rInsp.ok, true);
  assert.ok(rInsp.sid > 0, 'TCB must create Inspector dom=11 window');

  const ws0 = shim.getWindows();
  assert.equal(ws0.windows.some((w) => w.dom === 100 && w.kind === 1), true, 'KIND-SUB dom=100 must be live in display');
  assert.equal(ws0.windows.some((w) => w.dom === 11 && w.kind === 0), true, 'TCB Inspector dom=11 must be live in display');
  assert.ok(ws0.grants.length >= 2, 'Inspector must list live grants');

  // 3. Focus switch + titlebar drag clamped strictly below 40 px TCB strip (y >= 68, title_y >= 40):
  const filesWin = ws0.windows.find((w) => w.dom === 3);
  assert.ok(filesWin);
  const focRes = shim.focusWindow(filesWin.sid);
  assert.equal(focRes.ok, true);
  assert.equal(focRes.focused_sid, filesWin.sid);
  const mvRes = shim.moveWindow(filesWin.sid, 120, 4);
  assert.equal(mvRes.ok, true);
  assert.equal(mvRes.x, 120);
  assert.ok(mvRes.y >= 68, `window y (${mvRes.y}) must stay >= 68 so titlebar never overlaps 40 px TCB strip`);
  const filesAfterMv = shim.getWindows().windows.find((w) => w.sid === filesWin.sid);
  assert.ok(filesAfterMv.title_y >= 40, `window title_y (${filesAfterMv.title_y}) must stay >= 40`);

  // 4. Close window via ui_surface_destroy & cleanly relaunch with fresh gesture:
  const clRes = shim.closeWindow(filesWin.sid);
  assert.equal(clRes.ok, true);
  assert.equal(clRes.via, 'ui_surface_destroy', 'App window close must execute real ui_surface_destroy');
  assert.equal(shim.getWindows().windows.some((w) => w.sid === filesWin.sid), false);
  const relaunch = shim.launchApp('alien-files');
  assert.equal(relaunch.ok, true, 'Relaunching closed app with minted gesture must succeed');

  // 5. Camera Consent + Root 6 delay + red CAM pill + Stop Camera:
  const camOpen = shim.openOverlay('consent_cam', 0);
  assert.equal(camOpen.ok, true);
  const camEarly = shim.actOnOverlay('allow', '', camOpen.overlay_shown_ms + 200);
  assert.equal(camEarly.code, 'ERR_STATE', 'Camera consent must enforce 400 ms Root 6 exposure delay');
  const camAllow = shim.actOnOverlay('allow', '', camOpen.overlay_shown_ms + 450);
  assert.equal(camAllow.ok, true);
  assert.equal(camAllow.cam_live, true);
  assert.deepEqual(camAllow.indicators, ['camera']);
  assert.equal(shim.getWindows().grants.some((g) => g.ref_id === 900 && g.kind === 'camera_live'), true);
  const camStop = shim.stopCamera();
  assert.equal(camStop.ok, true);
  assert.equal(camStop.cam_live, null);
  assert.deepEqual(camStop.indicators, []);

  // 6. Photo Picker consent + Inspector single-grant revoke + Audio chime + SAK System Menu:
  const phOpen = shim.openOverlay('consent_photo', 0);
  const phAllow = shim.actOnOverlay('allow', 'sunrise.png', phOpen.overlay_shown_ms + 450);
  assert.equal(phAllow.ok, true);
  assert.equal(phAllow.photo_granted, 'sunrise.png');

  const gCount0 = shim.getWindows().grants.length;
  const targetRef = shim.getWindows().grants[0].ref_id;
  const revOpen = shim.openOverlay('consent_revoke', targetRef);
  const revOk = shim.actOnOverlay('allow', '', revOpen.overlay_shown_ms + 450);
  assert.equal(revOk.ok, true);
  assert.equal(revOk.decision, 'revoked');
  assert.equal(shim.getWindows().grants.length, gCount0 - 1, 'Revoked grant must disappear from Inspector');

  const chRes = await shim.playSpeakerChime(660, 140);
  assert.equal(chRes.ok, true);
  assert.equal(chRes.chimes, 1);

  const sakOpen = shim.openOverlay('sak_menu', 0);
  const sakExec = shim.actOnOverlay('allow', '', sakOpen.overlay_shown_ms + 450);
  assert.equal(sakExec.status, 'OK');
  assert.equal(k.execHostCtrl({ op: 'host_status' }).lock_state, 2, 'SAK System Menu Lock Now must complete lock fence to SESSION-LOCKED (2)');
  assert.equal((await shim.playSpeakerChime(660, 140)).ok, false, 'Audio chime must be refused while locked');

  console.log('[PASS] Group 7: Flagship interactive desktop (OPFS fallback, Launcher/Root 6, SUB dom=100, Inspector, WM drag/focus/close, Camera/Photo/Revoke consent, Chime & SAK menu)');
}

// Group 8: Regression tests for EVERY Neon + Sol adversarial audit finding (5 HIGH, 8 MEDIUM, 1 LOW).
async function testAdversarialAuditRegressions() {
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'manifest.json'), 'utf8'));
  const workletRaw = fs.readFileSync(path.join(DIST_DIR, 'desktop_worklet.mjs'));

  // Fix 10 [MEDIUM]: Single unified 1280x800 profile for kernel boot and AOSD1 attestation (no 1920x1200 mismatch).
  {
    const k = await loadKernel();
    const b = k.boot(7, { w: 1920, h: 1200, now_ms: 1000, framed_ro: false });
    assert.equal(b.ok, true);
    assert.equal(b.profile_w, 1280, 'Fix 10: kernel profile_w must match 1280x800 AOSD1 demo profile');
    assert.equal(b.profile_h, 800, 'Fix 10: kernel profile_h must match 1280x800 AOSD1 demo profile');
    assert.equal(b.fb_w, 1280, 'Fix 10: framebuffer width must clamp to attested 1280');
    assert.equal(b.fb_h, 800, 'Fix 10: framebuffer height must clamp to attested 800');
    assert.equal(b.aosd1_digest, manifest.aosd1_digest);
    assert.equal(b.aosd1_digest, EXPECTED_AOSD1);
  }

  // Fix 1 [HIGH]: Quarantine fence on ALL mutating host_* ops + host_windows redaction + do-host-w1-setup overlay clear.
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756, 1000);
    // Locked host_windows redaction:
    const wLocked = shim.getWindows();
    assert.equal(wLocked.fenced, true);
    assert.deepEqual(wLocked.windows, []);
    assert.deepEqual(wLocked.grants, []);
    assert.equal(wLocked.photo_granted, false);
    assert.equal(wLocked.overlay_mode, 'none');

    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    const fRes = shim.launchApp('alien-files');
    assert.equal(fRes.ok, true);
    const phOpen = shim.openOverlay('consent_photo', 0);
    assert.equal(shim.actOnOverlay('allow', 'sunrise.png', phOpen.overlay_presented_ms + 450).ok, true);
    const camOpen = shim.openOverlay('consent_cam', 0);
    assert.equal(camOpen.overlay_mode, 'consent_cam');
    assert.ok(camOpen.overlay_presented_ms > 0);
    const wLive = shim.getWindows();
    assert.ok(wLive.windows.length >= 1 && wLive.grants.length >= 2 && wLive.photo_granted === 'sunrise.png');

    // Elect quarantine via host_w1_setup -> must clear overlay_mode & pending presentation state!
    const qSetup = k.execHostCtrl({ op: 'host_w1_setup', draw_id: 77, quarantined: true });
    assert.equal(qSetup.ok, true);
    const qStat = k.execHostCtrl({ op: 'host_status' });
    assert.equal(qStat.quarantined, true);
    assert.equal(qStat.overlay_mode, 'none', 'Fix 1: quarantine host_w1_setup must clear overlay_mode');
    assert.equal(qStat.overlay_open_sub_id, 0, 'Fix 1: quarantine host_w1_setup must clear overlay_open_sub_id');
    assert.equal(qStat.overlay_presented_ms, 0, 'Fix 1: quarantine host_w1_setup must clear overlay_presented_ms');

    // Redacted host_windows under quarantine:
    const wQuar = k.execHostCtrl({ op: 'host_windows' });
    assert.equal(wQuar.ok, true);
    assert.equal(wQuar.fenced, true);
    assert.deepEqual(wQuar.windows, []);
    assert.deepEqual(wQuar.grants, []);
    assert.equal(wQuar.photo_granted, false);
    assert.equal(wQuar.overlay_mode, 'none');

    // Refuse ALL mutating host_* ops under quarantine:
    const mutOps = [
      { op: 'host_wm_focus', sid: fRes.sid },
      { op: 'host_wm_move', sid: fRes.sid, x: 40, y: 100 },
      { op: 'host_wm_close', sid: fRes.sid },
      { op: 'host_mint_gesture', dom: 3, gen: 1, sid: 0 },
      { op: 'host_create_inspector_window', x: 60, y: 92, w: 400, h: 250 },
      { op: 'host_create_browser_sub', parent_sid: fRes.sid },
      { op: 'host_commit_tcb_frame', sid: fRes.sid, seq: 2, compact: '{}' },
      { op: 'host_overlay_open', mode: 'launcher' },
      { op: 'host_overlay_action', action: 'cancel' },
      { op: 'host_stop_camera' },
      { op: 'host_audio_chime', freq_hz: 660, duration_ms: 100 },
      { op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 },
    ];
    for (const ctrl of mutOps) {
      const r = k.execHostCtrl(ctrl);
      assert.equal(r.code, 'ERR_STATE', `Fix 1: ${ctrl.op} must be refused with ERR_STATE under quarantine`);
    }

    // Also verify framed_ro host_windows redaction:
    const kf = await loadKernel();
    const sf = new DesktopHostShim(kf, { framedRo: true });
    sf.bootDesktop(640, 400, 1000);
    const wFr = sf.getWindows();
    assert.equal(wFr.fenced, true);
    assert.deepEqual(wFr.windows, []);
    assert.deepEqual(wFr.grants, []);
    assert.equal(wFr.photo_granted, false);
    assert.equal(wFr.overlay_mode, 'none');
  }

  // Fix 2 [HIGH]: SAK lock barrier gating, authoritative os_media broker indicator across WM recomposes,
  // permit revocation on sak_menu stop_cam & consent_revoke #900, and in-flight chime cancellation on SAK/framed_ro.
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock').lock_state, 1);
    const fWin = shim.launchApp('alien-files');
    assert.equal(fWin.ok, true);

    // Activate demo camera + open overlay, then send malformed ui_host_sak (must NOT transition or wipe indicators/overlay):
    const camOpen = shim.openOverlay('consent_cam', 0);
    assert.equal(shim.actOnOverlay('allow', '', camOpen.overlay_presented_ms + 450).cam_live, true);
    const ovBeforeBadSak = shim.openOverlay('sak_menu', 0);
    assert.equal(ovBeforeBadSak.overlay_mode, 'sak_menu');
    const revGen0 = k.execHostCtrl({ op: 'host_status' }).cam_permit_rev_gen;
    const badSak = k.execHostOp('ui_host_sak', [], ovBeforeBadSak.overlay_presented_ms + 10);
    assert.notEqual(badSak.status, 'OK', 'malformed ui_host_sak must fail');
    const stAfterBadSak = k.execHostCtrl({ op: 'host_status' });
    assert.equal(stAfterBadSak.lock_state, 1, 'failed ui_host_sak must keep SESSION-UNLOCKED');
    assert.equal(stAfterBadSak.cam_live, true, 'Fix 2: failed ui_host_sak must NOT clear cam_live');
    assert.equal(stAfterBadSak.overlay_mode, 'sak_menu', 'Fix 2: failed ui_host_sak must NOT clear overlay_mode');
    assert.equal(stAfterBadSak.cam_permit_rev_gen, revGen0, 'Fix 2: failed ui_host_sak must NOT revoke permits');

    // sak_menu stop_cam must call med/os-media-revoke-all-permits (bumps cam_permit_rev_gen):
    const stopViaMenu = shim.actOnOverlay('stop_cam', '', ovBeforeBadSak.overlay_presented_ms + 450);
    assert.equal(stopViaMenu.ok, true);
    assert.equal(stopViaMenu.permit_revoked, true);
    const revGen1 = k.execHostCtrl({ op: 'host_status' }).cam_permit_rev_gen;
    assert.ok(revGen1 > revGen0, 'Fix 2: sak_menu stop_cam must revoke permits in os_media');

    // consent_revoke tref=900 must ALSO call med/os-media-revoke-all-permits:
    const camOpen2 = shim.openOverlay('consent_cam', 0);
    assert.equal(shim.actOnOverlay('allow', '', camOpen2.overlay_presented_ms + 450).cam_live, true);
    const revCamOpen = shim.openOverlay('consent_revoke', 900);
    const revCamOk = shim.actOnOverlay('allow', '', revCamOpen.overlay_presented_ms + 450);
    assert.equal(revCamOk.ok, true);
    assert.equal(revCamOk.permit_revoked, true);
    const revGen2 = k.execHostCtrl({ op: 'host_status' }).cam_permit_rev_gen;
    assert.ok(revGen2 > revGen1, 'Fix 2: consent_revoke tref=900 must revoke permits in os_media');

    // Authoritative os_media broker indicator (linger via ui_host_sensor power-off-observed) MUST survive WM recomposes:
    const tSensor = shim._nextHostNowMs(2500);
    const sOff = k.execHostOp('ui_host_sensor', ['power-off-observed', 3, 0, 1, 1], tSensor);
    assert.equal(sOff.status, 'OK');
    const wmFoc = shim.focusWindow(fWin.sid);
    assert.equal(wmFoc.ok, true);
    assert.deepEqual(wmFoc.indicators, ['camera'], 'Fix 2: WM focus recompose must NEVER drop active/lingering broker indicator');
    assert.deepEqual(wmFoc.required_indicators, ['camera']);
    const wmMv = shim.moveWindow(fWin.sid, 60, 100);
    assert.deepEqual(wmMv.indicators, ['camera'], 'Fix 2: WM move recompose must NEVER drop active/lingering broker indicator');
    const stopDuringLinger = shim.stopCamera();
    assert.deepEqual(stopDuringLinger.indicators, ['camera'], 'Fix 2: broker linger keeps camera indicator until linger expires');
    // Advance clock past 3000 ms linger window in <=900 ms ticks (petting watchdog) -> broker indicator cleanly clears!
    for (let step = 900; step <= 3600; step += 900) {
      k.execHostCtrl({ op: 'host_tick', now_ms: tSensor + step, wall_ms: tSensor + step });
    }
    const afterLinger = shim.focusWindow(fWin.sid);
    assert.deepEqual(afterLinger.indicators, [], 'Fix 2: camera indicator clears once broker linger expires');

    // Real SAK transition revokes permits AND stops live tracks/audio sources/AudioContext:
    let trkStops = 0, srcStops = 0, ctxClosed = 0, wklStops = 0;
    shim.activeTracks.push({ stop() { trkStops++; } });
    shim.activeAudioSources.push({ stop() { srcStops++; }, disconnect() {} });
    shim.audioWorkletNode = { port: { postMessage(m) { if (m.type === 'stop') wklStops++; } }, disconnect() {} };
    shim.audioCtx = { close() { ctxClosed++; } };
    const revGenPreSak = k.execHostCtrl({ op: 'host_status' }).cam_permit_rev_gen;
    assert.equal(shim.triggerSak(1).status, 'OK');
    assert.ok(k.execHostCtrl({ op: 'host_status' }).cam_permit_rev_gen > revGenPreSak, 'Fix 2: SAK transition must revoke permits');
    assert.equal(trkStops, 1, 'Fix 2: triggerSak must stop activeTracks');
    assert.equal(srcStops, 1, 'Fix 2: triggerSak must stop activeAudioSources');
    assert.equal(ctxClosed, 1, 'Fix 2: triggerSak must close audioCtx');
    assert.equal(wklStops, 1, 'Fix 2: triggerSak must stop audioWorkletNode');
  }

  // Fix 3 [HIGH]: Browser KIND-SUB parent ownership (live dom=5 KIND-WINDOW) & explicit (sub_sid -> parent_sid) binding.
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    const fRes = shim.launchApp('alien-files');
    const bRes = shim.launchApp('alien-browser');
    assert.equal(fRes.ok, true);
    assert.equal(bRes.ok, true);
    assert.ok(bRes.sub_sid > 0);

    // Non-dom=5 parent (AlienFiles dom=3) -> ERR_PERM!
    assert.equal(k.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: fRes.sid, w: 120, h: 80 }).code, 'ERR_PERM');
    // Non-WINDOW parent (nested under KIND-SUB) -> ERR_PERM!
    assert.equal(k.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: bRes.sub_sid, w: 100, h: 60 }).code, 'ERR_PERM');
    // Nonexistent parent -> ERR_PERM!
    assert.equal(k.execHostCtrl({ op: 'host_create_browser_sub', parent_sid: 99999, w: 100, h: 60 }).code, 'ERR_PERM');

    // Valid host_commit_tcb_frame on bound dom=100 KIND-SUB succeeds while dom=5 parent is live:
    const subCompact = JSON.stringify({ v: 1, seq: 2, w: 400, h: 180, bg: 0x121826ff, mh: 0, c: [] });
    const okSubCommit = k.execHostCtrl({ op: 'host_commit_tcb_frame', sid: bRes.sub_sid, seq: 2, compact: subCompact });
    assert.equal(okSubCommit.ok, true, 'Fix 3: commit on bound dom=100 KIND-SUB of live dom=5 parent must succeed');
    // Non-TCB dom=3 window refused:
    assert.equal(k.execHostCtrl({ op: 'host_commit_tcb_frame', sid: fRes.sid, seq: 2, compact: subCompact }).code, 'ERR_PERM');
    // Closing AlienBrowser parent prunes & invalidates sub_sid:
    assert.equal(shim.closeWindow(bRes.sid).ok, true);
    const staleSubCommit = k.execHostCtrl({ op: 'host_commit_tcb_frame', sid: bRes.sub_sid, seq: 3, compact: subCompact });
    assert.notEqual(staleSubCommit.ok, true, 'Fix 3: commit on destroyed/unbound SUB must fail');
  }

  // Fix 4 [HIGH]: Overlay Root 6 400 ms timer bound to qualified presentation + resize/gap disarm + matched pointerup.
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

    // Raw host_overlay_open WITHOUT qualified host_report_present must NEVER arm exposure timer:
    const rawOpen = k.execHostCtrl({ op: 'host_overlay_open', mode: 'consent_cam', target_ref: 0, now_ms: 1200 });
    assert.equal(rawOpen.ok, true);
    assert.equal(rawOpen.overlay_presented_ms, 0, 'Fix 4: host_overlay_open must NOT arm exposure timer');
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'allow', now_ms: 1700, view_epoch: 1 }).code, 'ERR_STATE',
      'Fix 4: allow without qualified host_report_present must fail even after 500 ms');

    // Unqualified report (verified=false) or stale sub_id (< overlay_open_sub_id) must NOT arm:
    k.execHostCtrl({ op: 'host_report_present', sub_id: rawOpen.submission_id, auth_gen: rawOpen.authority_gen, frame_class: 'ordinary', verified: false, view_epoch: 1, now_ms: 1720 });
    assert.equal(k.execHostCtrl({ op: 'host_status' }).overlay_presented_ms, 0);
    k.execHostCtrl({ op: 'host_report_present', sub_id: rawOpen.submission_id - 1, auth_gen: rawOpen.authority_gen, frame_class: 'ordinary', verified: true, view_epoch: 1, now_ms: 1740 });
    assert.equal(k.execHostCtrl({ op: 'host_status' }).overlay_presented_ms, 0);

    // Qualified presentation arms timer at t=1800, view_epoch=2:
    const armRep = k.execHostCtrl({ op: 'host_report_present', sub_id: rawOpen.submission_id, auth_gen: rawOpen.authority_gen, frame_class: 'ordinary', verified: true, view_epoch: 2, now_ms: 1800 });
    assert.equal(armRep.overlay_presented_ms, 1800);
    // < 400 ms rejected:
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'allow', now_ms: 2150, view_epoch: 2 }).code, 'ERR_STATE');
    // Wrong view_epoch rejected even after >= 400 ms:
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'allow', now_ms: 2250, view_epoch: 1 }).code, 'ERR_STATE');
    // Resize disarms overlay_presented_ms:
    const rsz = k.execHostCtrl({ op: 'host_recompose', w: 1024, h: 700, view_epoch_bumped: true });
    assert.equal(rsz.ok, true);
    assert.equal(k.execHostCtrl({ op: 'host_status' }).overlay_presented_ms, 0, 'Fix 4: resize must disarm overlay_presented_ms');
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'allow', now_ms: 2300, view_epoch: 2 }).code, 'ERR_STATE');

    // Re-arm after resize, then trigger scheduling gap (> 1000 ms) -> disarms!
    const arm2 = k.execHostCtrl({ op: 'host_report_present', sub_id: rsz.submission_id, auth_gen: rsz.authority_gen, frame_class: 'ordinary', verified: true, view_epoch: 3, now_ms: 2400 });
    assert.equal(arm2.overlay_presented_ms, 2400);
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'allow', now_ms: 3600, view_epoch: 3 }).code, 'ERR_STATE',
      'Fix 4: scheduling gap (> 1000 ms) must disarm overlay exposure');
    assert.equal(k.execHostCtrl({ op: 'host_status' }).overlay_presented_ms, 0);
    // Cancel still works immediately:
    assert.equal(k.execHostCtrl({ op: 'host_overlay_action', action: 'cancel', now_ms: 3650, view_epoch: 3 }).ok, true);

    // Matched primary pointerup in DesktopHostShim.handleCanvasPointer:
    shim._lastHostNowMs = 4000;
    const ov = shim.openOverlay('consent_cam', 0);
    assert.ok(ov.overlay_presented_ms > 0);
    shim._lastHostNowMs = ov.overlay_presented_ms + 450;
    const rect = shim.getWindows().overlay_rect;
    const okX = rect.ok_x + 20, okY = rect.ok_y + 10;
    // Raw PTR-DOWN alone must NOT trigger Allow:
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: okX, y: okY, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'consent_cam', 'Fix 4: raw PTR-DOWN must NOT trigger positive overlay action');
    // Drag off button before PTR-UP must NOT trigger Allow:
    shim.handleCanvasPointer({ kind: 'PTR-UP', pointerId: 1, button: 0, x: 5, y: 5, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'consent_cam', 'Fix 4: PTR-UP off button must NOT trigger Allow');
    // Right-click (button=2) PTR-DOWN + PTR-UP must NOT trigger Allow:
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 2, x: okX, y: okY, viewEpoch: 1 });
    shim.handleCanvasPointer({ kind: 'PTR-UP', pointerId: 1, button: 2, x: okX, y: okY, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'consent_cam', 'Fix 4: secondary button must NOT trigger Allow');
    // Matched primary PTR-DOWN + PTR-UP on same button triggers Allow:
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: okX, y: okY, viewEpoch: 1 });
    shim.handleCanvasPointer({ kind: 'PTR-UP', pointerId: 1, button: 0, x: okX, y: okY, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 4: matched primary PTR-DOWN + PTR-UP must trigger Allow');
    assert.equal(shim.camLive, true);
  }

  // Fix 5 [HIGH] + Fix 2 in-flight audio cancellation: Fail-closed AudioWorklet digest check & SAK/framed_ro chime fence.
  {
    const origCtx = globalThis.AudioContext;
    const origNode = globalThis.AudioWorkletNode;
    const origFetch = globalThis.fetch;
    let addModuleCalls = 0, chimePosts = 0, closedCtxs = 0;
    let holdAddModule = null;
    try {
      globalThis.AudioContext = class MockAudioContext {
        constructor() {
          this.state = 'running';
          this.destination = {};
          this.audioWorklet = {
            addModule: async () => {
              addModuleCalls++;
              if (holdAddModule) await holdAddModule();
            },
          };
        }
        close() { closedCtxs++; this.state = 'closed'; return Promise.resolve(); }
      };
      globalThis.AudioWorkletNode = class MockAudioWorkletNode {
        constructor() { this.port = { postMessage: (m) => { if (m.type === 'chime') chimePosts++; } }; }
        connect() {}
        disconnect() {}
      };
      globalThis.fetch = async () => ({ ok: true, arrayBuffer: async () => workletRaw.buffer.slice(workletRaw.byteOffset, workletRaw.byteOffset + workletRaw.byteLength) });

      const k = await loadKernel();
      const shim = new DesktopHostShim(k, { framedRo: false });
      shim.bootDesktop(640, 400, 1000);
      assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

      // Missing manifest / digest -> MUST fail closed BEFORE addModule!
      shim.manifest = null;
      const rMissing = await shim.playSpeakerChime(660, 140);
      assert.equal(rMissing.ok, false);
      assert.equal(rMissing.code, 'ERR_CORRUPT');
      assert.equal(shim.audioWorkletVerified, false);
      assert.equal(addModuleCalls, 0, 'Fix 5: missing digest must NEVER call addModule');

      // Bad digest -> MUST fail closed BEFORE addModule!
      shim.manifest = { web_digests: { 'desktop_worklet.mjs': '0'.repeat(64) } };
      const rBad = await shim.playSpeakerChime(660, 140);
      assert.equal(rBad.ok, false);
      assert.equal(rBad.code, 'ERR_CORRUPT');
      assert.equal(shim.audioWorkletVerified, false);
      assert.equal(addModuleCalls, 0, 'Fix 5: mismatched digest must NEVER call addModule');

      // Valid digest -> verifies and loads worklet:
      shim.manifest = { web_digests: { 'desktop_worklet.mjs': manifest.web_digests['desktop_worklet.mjs'] } };
      const rGood = await shim.playSpeakerChime(660, 140);
      assert.equal(rGood.ok, true);
      assert.equal(shim.audioWorkletVerified, true);
      assert.equal(addModuleCalls, 1);
      assert.equal(chimePosts, 1);

      // In-flight playSpeakerChime suspended during addModule, then interrupted by triggerSak -> cancelled & closed!
      shim.audioCtx = null;
      shim.audioWorkletNode = null;
      let releaseAdd = null;
      holdAddModule = () => new Promise((res) => { releaseAdd = res; });
      const inFlight = shim.playSpeakerChime(660, 140);
      await new Promise((r) => setTimeout(r, 10));
      assert.equal(shim.triggerSak(1).status, 'OK');
      releaseAdd();
      const rCanc = await inFlight;
      assert.equal(rCanc.ok, false, 'Fix 2: in-flight chime must be cancelled by triggerSak');
      assert.equal(rCanc.code, 'ERR_STATE');
      assert.equal(chimePosts, 1, 'Fix 2: superseded chime must NEVER postMessage chime');
      assert.ok(closedCtxs >= 1, 'Fix 2: superseded AudioContext must be closed');
    } finally {
      globalThis.AudioContext = origCtx;
      globalThis.AudioWorkletNode = origNode;
      globalThis.fetch = origFetch;
    }
  }

  // Fix 6 [HIGH]: Authoritative Inspector grant revocation in live UiKernelState (inspector-grants + fs-catalog).
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    const fRes = shim.launchApp('alien-files');
    assert.equal(fRes.ok, true);
    assert.equal(k.execHostCtrl({ op: 'host_register_oneshot', dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).ok, true);

    const inspBefore = k.execJson({ ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 1, body: JSON.stringify({ op: 'ui_inspect', args: [1, 4, 0] }) });
    assert.equal(inspBefore.status, 'OK');
    assert.equal(inspBefore.result.rows.some((r) => r.ref_id === 1), true);
    assert.equal(inspBefore.result.rows.some((r) => r.ref_id === 2), true);

    // Before revoke: AlienFiles slot 10 works:
    const tileBefore = k.execJson({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 20, body: JSON.stringify({ op: 'ui_object_tile', args: [fRes.surface_handle, [8, 8, 64, 64], 7, 10] }) });
    assert.equal(tileBefore.status, 'OK');

    // Revoke grant ref_id=1 (AlienFiles slot 10) via TCB consent_revoke:
    const revOpen = shim.openOverlay('consent_revoke', 1);
    const revOk = shim.actOnOverlay('allow', '', revOpen.overlay_presented_ms + 450);
    assert.equal(revOk.ok, true);
    assert.equal(revOk.decision, 'revoked');

    // ui_inspect table 4 authoritatively omits ref_id=1 while keeping ref_id=2!
    const inspAfter = k.execJson({ ep: 'sec-inspector', inc: 1, dom: 'sec-inspector', gen: 1, req_id: 2, body: JSON.stringify({ op: 'ui_inspect', args: [1, 4, 0] }) });
    assert.equal(inspAfter.status, 'OK');
    assert.equal(inspAfter.result.rows.some((r) => r.ref_id === 1), false, 'Fix 6: ui_inspect must authoritatively omit revoked grant #1');
    assert.equal(inspAfter.result.rows.some((r) => r.ref_id === 2), true, 'Fix 6: separate unrevoked grant #2 must remain in ui_inspect');

    // Backing AlienFS slot 10 is now REVOKED in live UiKernelState:
    const tileAfter = k.execJson({ ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 21, body: JSON.stringify({ op: 'ui_object_tile', args: [fRes.surface_handle, [8, 8, 64, 64], 7, 10] }) });
    assert.notEqual(tileAfter.status, 'OK', 'Fix 6: revoked AlienFiles slot 10 must be refused by kernel');

    // Separate unrevoked grant (AlienPic slot 77) remains fully usable!
    const picFlow = k.execJson({ ep: 'alien-pic', inc: 1, dom: 'alien-pic', gen: 1, req_id: 1, body: JSON.stringify({ op: 'net_flow_export', args: [77, 7] }) });
    assert.equal(picFlow.status, 'OK', 'Fix 6: separate unrevoked grant #2 (slot 77) must remain usable');
  }

  // Fix 7 [MEDIUM]: Exact CAM/MIC/Alien strip hit-test geometry matching lib/os_display.aln:1278-1305.
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 756, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

    // Alien button: x in [0, 40)
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 40, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 7: x=40 is outside [0,40) Alien button');
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 39, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'launcher', 'Fix 7: x=39 hits [0,40) Alien button');
    shim.openOverlay('none', 0);

    // Camera slot 0: x in [1280 - 472, 1280 - 336) = [808, 944)
    const camO = shim.openOverlay('consent_cam', 0);
    assert.equal(shim.actOnOverlay('allow', '', camO.overlay_presented_ms + 450).cam_live, true);
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 807, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 7: x=807 is left of Camera slot 0');
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 944, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 7: x=944 is right of Camera slot 0');
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 808, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'sak_menu', 'Fix 7: x=808 hits Camera slot 0');
    shim.openOverlay('none', 0);
    shim.stopCamera();

    // Mic slot 1: x in [1280 - 336, 1280 - 200) = [944, 1080)
    shim.recomposeViewport(1280, 756, { micInd: true });
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 943, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 7: x=943 is left of Mic slot 1');
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 1080, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'none', 'Fix 7: x=1080 is right of Mic slot 1');
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: 944, y: 20, viewEpoch: 1 });
    assert.equal(shim.getWindows().overlay_mode, 'sak_menu', 'Fix 7: x=944 hits Mic slot 1');
  }

  // Fix 8 [MEDIUM]: W6 DecoderPoolController / Worker timeout & error settlement + terminate() cleanup.
  {
    const origWorker = globalThis.Worker;
    const origFetch = globalThis.fetch;
    let mode = 'error_decode';
    let createdWorkers = [];
    try {
      globalThis.fetch = async (u) => {
        const fname = String(u).replace(/^\.\//, '');
        const raw = fs.readFileSync(path.join(DIST_DIR, fname));
        return { ok: true, arrayBuffer: async () => raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.byteLength) };
      };
      globalThis.Worker = class MockWorker {
        constructor() {
          this.listeners = new Map();
          this.terminated = false;
          createdWorkers.push(this);
        }
        addEventListener(t, fn) { if (!this.listeners.has(t)) this.listeners.set(t, new Set()); this.listeners.get(t).add(fn); }
        removeEventListener(t, fn) { this.listeners.get(t)?.delete(fn); }
        _emit(t, ev) { for (const fn of [...(this.listeners.get(t) || [])]) fn(ev); }
        postMessage(m) {
          if (m.type === 'boot') {
            if (mode === 'hang_boot') return;
            queueMicrotask(() => this._emit('message', { data: { type: 'boot_ok', cid: m.expectedCid, memMin: 16, memMax: m.maxPages } }));
          } else if (m.type === 'step') {
            queueMicrotask(() => this._emit('message', { data: { type: 'step_ok', reqId: m.reqId, result: 42 } }));
          } else if (m.type === 'decode_tile') {
            if (mode === 'error_decode') queueMicrotask(() => this._emit('error', { message: 'synthetic crash' }));
            // 'hang_decode' intentionally never responds to exercise timeout cleanup!
          }
        }
        terminate() { this.terminated = true; }
      };

      const k = await loadKernel();
      const shim = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 25 });
      shim.manifest = manifest;
      shim.bootDesktop(640, 400, 1000);
      assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

      // 8a. Worker crashes with 'error' during decode_tile -> settles, terminates, activeJobId === 0!
      mode = 'error_decode';
      assert.equal(await shim.decodeFilesTiles(), 0);
      assert.equal(createdWorkers[0].terminated, true, 'Fix 8: errored Worker must be terminated');
      assert.equal(shim.decoderPool.activeJobId, 0, 'Fix 8: errored Worker must NOT leave activeJobId stuck');
      assert.equal(shim.decoderPool.retiringSlots, 0);
      assert.equal(shim.decoderPool.abortedCount, 1);

      // 8b. Worker hangs forever during decode_tile -> times out, terminates, activeJobId === 0!
      mode = 'hang_decode';
      assert.equal(await shim.decodeFilesTiles(), 0);
      assert.equal(createdWorkers[1].terminated, true, 'Fix 8: hung decode Worker must be terminated on timeout');
      assert.equal(shim.decoderPool.activeJobId, 0, 'Fix 8: hung decode Worker must NOT leave activeJobId stuck');
      assert.equal(shim.decoderPool.retiringSlots, 0);
      assert.equal(shim.decoderPool.abortedCount, 2);

      // 8c. Worker hangs forever during boot -> times out, terminates, _pendingBoots cleared!
      mode = 'hang_boot';
      assert.equal(await shim.ensureCertifiedWorker('alien-files'), null);
      assert.equal(createdWorkers[2].terminated, true, 'Fix 8: hung boot Worker must be terminated on timeout');
      assert.equal(shim._pendingBoots.size, 0);
    } finally {
      globalThis.Worker = origWorker;
      globalThis.fetch = origFetch;
    }
  }

  // Fix 9 [MEDIUM]: Bind host_fb_slice handles to (fb_sub_id, auth_gen); stale slice reads return ERR_STALE.
  {
    const k = await loadKernel();
    const nonce = '0123456789abcdef'.repeat(4);
    const man = new TextEncoder().encode(JSON.stringify({ w: 512, h: 300, now_ms: 1000, framed_ro: false, host_nonce: nonce }));
    const mp = k._allocBytes(man);
    let bootRaw;
    try {
      bootRaw = JSON.parse(new TextDecoder().decode(k._readBytes((p, c) => k.e.os_k_boot(7n, 0n, mp, BigInt(man.length), p, BigInt(c)))));
    } finally {
      k.e.alien_wasm_free(mp);
    }
    const tok = bootRaw.host_token;
    assert.ok(typeof tok === 'string' && tok.length === 64);

    // Fresh slice read succeeds and returns exact requested bytes:
    const h1 = k.execRawHandle({ ep: 'host', host_token: tok, host_ctrl: { op: 'host_fb_slice', offset: 0, len: 64 } });
    assert.ok(h1 > 0 && h1 % 2 === 1);
    const freshBytes = k._readBytes((p, c) => k.e.os_k_read(BigInt(h1), p, BigInt(c)));
    assert.equal(freshBytes.length, 64, 'Fix 9: fresh fb_slice handle must return 64 RGBA bytes');

    // Recompose bumps sub_id -> reading h1 MUST fail with ERR_STALE!
    const rc = k.execJson({ ep: 'host', host_token: tok, host_ctrl: { op: 'host_recompose', w: 560, h: 320 } });
    assert.equal(rc.ok, true);
    const staleAfterSub = k.readHandleJson(h1);
    assert.equal(staleAfterSub.code, 'ERR_STALE', 'Fix 9: fb_slice handle superseded by recompose must return ERR_STALE');

    // Take fresh slice h2, then framed_ro takeover bumps auth_gen -> reading h2 MUST fail with ERR_STALE!
    const h2 = k.execRawHandle({ ep: 'host', host_token: tok, host_ctrl: { op: 'host_fb_slice', offset: 0, len: 64 } });
    assert.equal(k._readBytes((p, c) => k.e.os_k_read(BigInt(h2), p, BigInt(c))).length, 64);
    assert.equal(k.execJson({ ep: 'host', host_token: tok, host_ctrl: { op: 'host_framed_latch' } }).ok, true);
    const staleAfterTakeover = k.readHandleJson(h2);
    assert.equal(staleAfterTakeover.code, 'ERR_STALE', 'Fix 9: fb_slice handle superseded by takeover must return ERR_STALE');
  }

  // Fix 11 [MEDIUM]: Fence OPFS in framed_ro mode (zero navigator.storage.getDirectory calls & refuse writes).
  {
    const origNav = globalThis.navigator;
    let getDirCalls = 0;
    try {
      Object.defineProperty(globalThis, 'navigator', {
        configurable: true,
        value: { storage: { getDirectory: async () => { getDirCalls++; throw new Error('must not be called when framed_ro'); } } },
      });
      const k = await loadKernel();
      const shim = new DesktopHostShim(k, { framedRo: true });
      await shim.initBrowserExtras();
      shim.bootDesktop(512, 300, 1000);
      assert.equal(getDirCalls, 0, 'Fix 11: framed_ro boot must NEVER call navigator.storage.getDirectory()');
      assert.equal(shim.opfs.backend, 'fenced-ro');
      const wr = await shim.opfs.addItem('forbidden.png', 'bad');
      assert.equal(wr.ok, false, 'Fix 11: OpfsPhotoStore.addItem must be refused when framed_ro');
      assert.equal(wr.code, 'ERR_STATE');
      assert.equal(shim.opfs.list().length, 4);

      // Late framed_ro takeover also fences previously initialized OpfsPhotoStore:
      const k2 = await loadKernel();
      const s2 = new DesktopHostShim(k2, { framedRo: false });
      s2.bootDesktop(512, 300, 1000);
      s2.latchLateFramedRo(false, false);
      assert.equal(s2.opfs.backend, 'fenced-ro');
      assert.equal((await s2.opfs.addItem('late.png', 'bad')).code, 'ERR_STATE');
    } finally {
      Object.defineProperty(globalThis, 'navigator', { configurable: true, value: origNav });
    }
  }

  console.log('[PASS] Group 8: ALL 12 adversarial audit fixes verified (quarantine/redaction, SAK/broker/audio, SUB binding, Root 6 present+pointerup, worklet digest, real grant revoke, pill geometry, W6 timeout/error, fb_slice stale, 1280x800 profile, framed OPFS fence)');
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

const SHOT_DIR = process.env.ALIEN_E2E_SCREENSHOT_DIR || '';

async function maybeShot(page, name) {
  if (!SHOT_DIR) return;
  fs.mkdirSync(SHOT_DIR, { recursive: true });
  await page.screenshot({ path: path.join(SHOT_DIR, name), fullPage: false });
}

// Run the full interactive flagship multi-app user journey on a Chromium context (desktop 1280x800@1x and mobile 390x844@2x).
async function runInteractiveJourney(browser, baseUrl, label, viewport, deviceScaleFactor, isDesktop) {
  const ctx = await browser.newContext({ viewport, deviceScaleFactor });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

  await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
  await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().pending_handoff === 'none', { timeout: 10000 });

  // 1. Boot locked (lock_state === 0), exact 1:1 DPR view qualified, no mutating test harness helpers!
  const step1 = await page.evaluate(() => ({
    prodMut: typeof window.__ALIEN_DESKTOP_HOST__.unlockFixture,
    prodAttackLab: typeof window.__ALIEN_DESKTOP_HOST__.runAttackLabAll,
    boot: window.__ALIEN_DESKTOP_HOST__.getBoot(),
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
    qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
    canvasData: document.getElementById('desktop-canvas').toDataURL(),
  }));
  assert.equal(step1.prodMut, 'undefined', `${label}: production page must not expose mutating test harness`);
  assert.equal(step1.prodAttackLab, 'undefined', `${label}: production page must not expose runAttackLabAll without ?test_harness=1`);
  assert.equal(step1.boot.ok, true);
  assert.equal(step1.boot.aosd1_digest, EXPECTED_AOSD1);
  assert.equal(step1.status.lock_state, 0, `${label}: must boot lock_state === 0`);
  assert.equal(step1.locked, true);
  assert.equal(step1.frameClass, 'lock');
  assert.equal(step1.qualified, true, `${label}: canvas MUST qualify exact 1:1 device pixels`);

  // Clicking Attack Lab or V16 HTML5 while locked MUST fail closed (drawers remain hidden).
  await page.click('#btn-attack-lab');
  await page.click('#btn-browser-v16');
  const lockedDrawers = await page.evaluate(() => ({
    atkHidden: document.getElementById('attack-lab-panel').hidden,
    v16Hidden: document.getElementById('browser-v16-panel').hidden,
    atkExp: document.getElementById('btn-attack-lab').getAttribute('aria-expanded'),
    v16Exp: document.getElementById('btn-browser-v16').getAttribute('aria-expanded'),
  }));
  assert.equal(lockedDrawers.atkHidden, true, `${label}: Attack Lab drawer must not open while locked`);
  assert.equal(lockedDrawers.v16Hidden, true, `${label}: V16 drawer must not open while locked`);
  assert.equal(lockedDrawers.atkExp, 'false');
  assert.equal(lockedDrawers.v16Exp, 'false');
  if (isDesktop) await maybeShot(page, 'desktop_locked.png');

  // 2. Type passphrase into real DOM input & click Unlock -> honest 2-step neutral handoff -> lock_state === 1!
  await page.fill('#unlock-passphrase', 'alien-demo-unlock');
  await page.click('#btn-unlock');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
  const step2 = await page.evaluate(() => ({
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
    canvasData: document.getElementById('desktop-canvas').toDataURL(),
  }));
  assert.equal(step2.status.lock_state, 1, `${label}: unlocked state must be 1 (SESSION-UNLOCKED)`);
  assert.equal(step2.locked, false);
  assert.equal(step2.frameClass, 'ordinary');
  assert.notEqual(step2.canvasData, step1.canvasData, `${label}: unlock must repaint canvas`);

  // 3. Open TCB Launcher overlay via trusted #btn-launcher, enforce exposure delay, click AlienFiles tile on canvas!
  const box = await page.locator('#desktop-canvas').boundingBox();
  assert.ok(box && box.width > 0 && box.height > 0);
  const devToCss = (dx, dy) => ({ x: box.x + dx / deviceScaleFactor, y: box.y + dy / deviceScaleFactor });

  await page.click('#btn-launcher');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'launcher', { timeout: 5000 });
  const lInfo = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
  const fTile = lInfo.launcher_tiles.find((t) => t.id === 'alien-files');
  assert.ok(fTile, `${label}: launcher must expose AlienFiles tile`);
  await page.waitForTimeout(450); // Root 6 exposure delay
  const fTilePt = devToCss(fTile.x + 56, fTile.y + 56);
  await page.mouse.click(fTilePt.x, fTilePt.y);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 3), { timeout: 10000 });
  await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getWorkers()['alien-files']?.booted), { timeout: 10000 });
  await page.waitForTimeout(120);
  const step3Canvas = await page.evaluate(() => document.getElementById('desktop-canvas').toDataURL());
  assert.notEqual(step3Canvas, step2.canvasData, `${label}: launching AlienFiles MUST change live canvas pixels`);

  // 4. Launch AlienPic, AlienBrowser (with KIND-SUB dom=100), Inspector (dom=11) + Audio chime!
  await page.click('#btn-launch-pic');
  await page.click('#btn-launch-browser');
  await page.click('#btn-launch-inspector');
  await page.waitForFunction(() => {
    const ws = window.__ALIEN_DESKTOP_HOST__.getWindows().windows;
    return ws.some((w) => w.dom === 6) && ws.some((w) => w.dom === 5) && ws.some((w) => w.dom === 100 && w.kind === 1) && ws.some((w) => w.dom === 11);
  }, { timeout: 10000 });
  await page.waitForFunction(() => {
    const wk = window.__ALIEN_DESKTOP_HOST__.getWorkers();
    return Boolean(wk['alien-files']?.booted && wk['alien-pic']?.booted && wk['alien-browser']?.booted && wk['sec-inspector']?.booted);
  }, { timeout: 10000 });
  await page.click('#btn-audio-chime');
  await page.waitForFunction(() => {
    const a = window.__ALIEN_DESKTOP_HOST__.getAudioState();
    return a.chimes >= 1 && a.workletVerified === true;
  }, { timeout: 5000 });
  await page.waitForFunction(() => !String(document.getElementById('shell-status')?.textContent || '').includes('headless-muted'), { timeout: 5000 });
  await page.waitForTimeout(150);
  if (isDesktop) await maybeShot(page, 'desktop_multiapp.png');
  else await maybeShot(page, 'mobile_390x844.png');

  // 5. Interactive Canvas Window Management: click AlienFiles to focus, drag titlebar upward -> clamped below 40 px TCB strip!
  const beforeDrag = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
  const filesW0 = beforeDrag.windows.find((w) => w.dom === 3);
  assert.ok(filesW0);
  const dragStart = devToCss(filesW0.x + 80, filesW0.title_y + 14);
  const dragEnd = devToCss(filesW0.x + 130, 8);
  await page.mouse.move(dragStart.x, dragStart.y);
  await page.mouse.down();
  await page.mouse.move(dragEnd.x, dragEnd.y, { steps: 6 });
  await page.mouse.up();
  await page.waitForTimeout(120);
  const afterDrag = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
  const filesW1 = afterDrag.windows.find((w) => w.sid === filesW0.sid);
  assert.equal(afterDrag.focused_sid, filesW0.sid, `${label}: clicking/dragging AlienFiles must bring it to focus`);
  assert.ok(filesW1.x !== filesW0.x || filesW1.y !== filesW0.y, `${label}: titlebar drag must move window`);
  assert.ok(filesW1.title_y >= 40 && filesW1.y >= 68, `${label}: dragged window must stay strictly below 40 px TCB strip (y=${filesW1.y}, title_y=${filesW1.title_y})`);

  // 6. Camera Consent overlay on canvas + Root 6 delay + real red CAM strip indicator pill!
  await page.click('#btn-camera');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'consent_cam', { timeout: 5000 });
  const camOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect);
  const okPt = devToCss(camOv.ok_x + 60, camOv.ok_y + 14);
  // Early click (< 400 ms) must be rejected by Root 6 exposure delay (checked BEFORE screenshot latency):
  await page.mouse.click(okPt.x, okPt.y);
  const stillConsent = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
  assert.equal(stillConsent.overlay_mode, 'consent_cam', `${label}: Root 6 must block early Allow click`);
  assert.equal(Boolean(stillConsent.cam_live), false);
  if (isDesktop) await maybeShot(page, 'desktop_camera_consent.png');
  // Wait past 400 ms exposure delay, then click Allow on canvas:
  await page.waitForTimeout(450);
  await page.mouse.click(okPt.x, okPt.y);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live === true, { timeout: 5000 });
  await page.waitForTimeout(100);
  const hasRedCamPill = await page.evaluate(() => {
    const c = document.getElementById('desktop-canvas');
    const ctx2 = c.getContext('2d');
    const strip = ctx2.getImageData(0, 0, c.width, 40).data;
    for (let i = 0; i < strip.length; i += 4) {
      if (strip[i] >= 170 && strip[i + 1] <= 60 && strip[i + 2] <= 60) return true;
    }
    return false;
  });
  assert.equal(hasRedCamPill, true, `${label}: allowing Camera MUST paint red CAM indicator pill in top 40 px TCB strip`);

  // 6b. Wave 3 Live Browser UX: Telemetry HUD toggle, AlienPic Snap+Export, AlienBrowser TabPolicy+Back/Fwd, Alt+Up Maximize/Restore!
  await page.click('#btn-stats-hud');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === true, { timeout: 5000 });
  const hudCheck = await page.evaluate(() => ({
    hudText: document.getElementById('telemetry-hud').textContent,
    hudHidden: document.getElementById('telemetry-hud').hidden,
    qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
    tel: window.__ALIEN_DESKTOP_HOST__.getTelemetry(),
  }));
  assert.equal(hudCheck.hudHidden, false, `${label}: Telemetry HUD must be visible after clicking Stats`);
  assert.match(hudCheck.hudText, /FPS:\d+ \| Wasm:\d+\.\d+MiB \| Win:\d+ \| AOSD1:[0-9a-f]{12}/);
  assert.equal(hudCheck.qualified, true, `${label}: toggling Telemetry HUD must preserve 1:1 DPR qualification`);
  await page.click('#btn-stats-hud');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === false, { timeout: 5000 });

  // Snap Camera + Export PNG in live AlienPic while camera is live:
  const picLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 6));
  if (picLive) {
    const galBefore = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length);
    const snapPt = devToCss(picLive.x + Math.floor((picLive.w * 3) / 8), picLive.y + picLive.h - 24);
    await page.mouse.click(snapPt.x, snapPt.y);
    await page.waitForFunction((n) => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length > n, galBefore, { timeout: 5000 });
    const expPt = devToCss(picLive.x + Math.floor((picLive.w * 5) / 8), picLive.y + picLive.h - 24);
    await page.mouse.click(expPt.x, expPt.y);
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getLastExportedPng()?.validPng), { timeout: 5000 });
  }

  // AlienBrowser quick-nav (alien://os/caps), Back/Forward history, TabPolicy rejection, and Alt+Up maximize/restore:
  const brLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
  if (brLive) {
    const capsChip = devToCss(brLive.x + Math.floor((brLive.w * 3) / 8), brLive.y + brLive.h - 14);
    await page.mouse.click(capsChip.x, capsChip.y);
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === 'alien://os/caps', { timeout: 5000 });
    const backBtn = devToCss(brLive.x + 22, brLive.y + 24);
    await page.mouse.click(backBtn.x, backBtn.y);
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === 'alien://os/shell', { timeout: 5000 });
    const fwdBtn = devToCss(brLive.x + 48, brLive.y + 24);
    await page.mouse.click(fwdBtn.x, fwdBtn.y);
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === 'alien://os/caps', { timeout: 5000 });
    const urlPt = devToCss(brLive.x + 90, brLive.y + 24);
    await page.mouse.click(urlPt.x, urlPt.y);
    await page.keyboard.type('javascript:alert(1)');
    await page.keyboard.press('Enter');
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserState().error.includes('TabPolicy'), { timeout: 5000 });
    assert.equal(await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl()), 'alien://os/caps', `${label}: TabPolicy must refuse javascript: URL`);
    // Alt+ArrowUp maximizes AlienBrowser strictly below 40 px TCB strip, then Alt+ArrowUp restores it:
    await page.keyboard.press('Alt+ArrowUp');
    await page.waitForFunction(() => {
      const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5);
      return w && w.x === 0 && w.y === 68 && w.title_y === 40;
    }, { timeout: 5000 });
    await page.keyboard.press('Alt+ArrowUp');
    await page.waitForFunction((origW) => {
      const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5);
      return w && w.w === origW;
    }, brLive.w, { timeout: 5000 });
  }

  // 7. Close AlienBrowser window via its titlebar [X] close box on canvas!
  const brwBefore = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
  assert.ok(brwBefore);
  const closePt = devToCss(brwBefore.x + brwBefore.w - 16, brwBefore.title_y + 14);
  await page.mouse.click(closePt.x, closePt.y);
  await page.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 5), { timeout: 5000 });

  // 8. Live DOM pointer click on canvas + keyboard event -> kernel receives authenticated ui_host_input!
  const beforeInputCount = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
  await page.mouse.click(box.x + Math.min(80, box.width / 2), box.y + Math.min(80, box.height / 2));
  await page.keyboard.press('KeyA');
  await page.waitForTimeout(80);
  const afterInputCount = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
  assert.ok(afterInputCount >= beforeInputCount + 2, `${label}: kernel must receive authenticated ui_host_input (before=${beforeInputCount}, after=${afterInputCount})`);

  // R2 Finding 4 (Neon M2): Synthetic untrusted toolbar clicks MUST be rejected & increment droppedUntrusted!
  const beforeSynthSak = await page.evaluate(() => ({
    dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
  }));
  await page.evaluate(() => {
    document.getElementById('btn-lock-sak').click();
    document.getElementById('btn-launcher').click();
  });
  const afterSynthSak = await page.evaluate(() => ({
    dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    ov: window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode,
  }));
  assert.equal(afterSynthSak.dropped, beforeSynthSak.dropped + 2, `${label}: synthetic toolbar clicks must increment droppedUntrusted`);
  assert.equal(afterSynthSak.locked, false, `${label}: synthetic #btn-lock-sak click must NOT lock desktop`);
  assert.equal(afterSynthSak.ov, 'none', `${label}: synthetic #btn-launcher click must NOT open launcher`);

  // 8b. Docked drawers (#attack-lab-panel and #browser-v16-panel) MUST have ZERO bounding-box overlap
  // with #desktop-canvas and preserve 1:1 DPR qualification; SAK lock MUST auto-hide both drawers!
  const checkDrawerNoOverlap = async (panelId) => page.evaluate((pid) => {
    const c = document.getElementById('desktop-canvas').getBoundingClientRect();
    const p = document.getElementById(pid).getBoundingClientRect();
    const overlaps = c.left < p.right - 0.5 && c.right > p.left + 0.5 && c.top < p.bottom - 0.5 && c.bottom > p.top + 0.5;
    return {
      hidden: document.getElementById(pid).hidden,
      overlaps,
      qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
      c: { l: c.left, t: c.top, r: c.right, b: c.bottom },
      p: { l: p.left, t: p.top, r: p.right, b: p.bottom },
    };
  }, panelId);

  await page.click('#btn-attack-lab');
  await page.waitForTimeout(100);
  const atkBox = await checkDrawerNoOverlap('attack-lab-panel');
  assert.equal(atkBox.hidden, false, `${label}: #attack-lab-panel must open when unlocked`);
  assert.equal(atkBox.overlaps, false, `${label}: #attack-lab-panel MUST NOT overlap #desktop-canvas (c=${JSON.stringify(atkBox.c)}, p=${JSON.stringify(atkBox.p)})`);
  assert.equal(atkBox.qualified, true, `${label}: canvas must stay 1:1 DPR qualified with #attack-lab-panel docked`);

  await page.click('#btn-browser-v16');
  await page.waitForTimeout(100);
  const v16Box = await checkDrawerNoOverlap('browser-v16-panel');
  assert.equal(v16Box.hidden, false, `${label}: #browser-v16-panel must open when unlocked`);
  assert.equal(v16Box.overlaps, false, `${label}: #browser-v16-panel MUST NOT overlap #desktop-canvas (c=${JSON.stringify(v16Box.c)}, p=${JSON.stringify(v16Box.p)})`);
  assert.equal(v16Box.qualified, true, `${label}: canvas must stay 1:1 DPR qualified with #browser-v16-panel docked`);

  // 9. Real trusted DOM SAK click (#btn-lock-sak) -> kernel completes SAK lock fence (3 -> 2), extinguishes CAM pill, auto-hides drawers, repaints!
  await page.click('#btn-lock-sak');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
  const step5 = await page.evaluate(() => ({
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
    atkHidden: document.getElementById('attack-lab-panel').hidden,
    v16Hidden: document.getElementById('browser-v16-panel').hidden,
    atkExp: document.getElementById('btn-attack-lab').getAttribute('aria-expanded'),
    v16Exp: document.getElementById('btn-browser-v16').getAttribute('aria-expanded'),
    canvasData: document.getElementById('desktop-canvas').toDataURL(),
  }));
  assert.equal(step5.status.lock_state, 2, `${label}: Sol H1 SAK lock fence must reach SESSION-LOCKED (2)`);
  assert.equal(Boolean(step5.status.cam_live), false, `${label}: SAK lock MUST extinguish red CAM indicator`);
  assert.equal(step5.locked, true);
  assert.equal(step5.frameClass, 'lock');
  assert.equal(step5.atkHidden, true, `${label}: SAK lock MUST auto-hide #attack-lab-panel`);
  assert.equal(step5.v16Hidden, true, `${label}: SAK lock MUST auto-hide #browser-v16-panel`);
  assert.equal(step5.atkExp, 'false');
  assert.equal(step5.v16Exp, 'false');
  assert.notEqual(step5.canvasData, step3Canvas, `${label}: SAK must repaint lock overlay`);

  // 10. R2 Finding 2 (Sol H1): Re-unlock after SAK lock -> returns cleanly to SESSION-UNLOCKED (1)!
  await page.fill('#unlock-passphrase', 'alien-demo-unlock');
  await page.click('#btn-unlock');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
  const step6 = await page.evaluate(() => ({
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
  }));
  assert.equal(step6.status.lock_state, 1, `${label}: Sol H1 re-unlock after SAK must reach SESSION-UNLOCKED (1)`);
  assert.equal(step6.locked, false);
  assert.equal(step6.frameClass, 'ordinary');

  // 11. Fix 12 [LOW]: Window-level SAK chords while focus is on a non-canvas toolbar button!
  await page.focus('#btn-launcher');
  await page.keyboard.press('Control+Alt+KeyS');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'sak_menu', { timeout: 5000 });
  await page.focus('#btn-launcher');
  await page.keyboard.press('Control+Alt+KeyL');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
  const step7 = await page.evaluate(() => ({
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    wins: window.__ALIEN_DESKTOP_HOST__.getWindows(),
  }));
  assert.equal(step7.status.lock_state, 2, `${label}: Fix 12 window-level Ctrl+Alt+L must lock desktop`);
  assert.equal(step7.locked, true);
  assert.equal(step7.wins.fenced, true, `${label}: Fix 1 locked host_windows must be redacted`);
  assert.deepEqual(step7.wins.windows, []);
  assert.deepEqual(step7.wins.grants, []);
  assert.equal(step7.wins.photo_granted, false);
  assert.equal(step7.wins.overlay_mode, 'none');

  assert.deepEqual(errors, [], `${label}: unexpected console/CSP errors: ${errors.join('; ')}`);
  await ctx.close();
}

// Group 9: Window resize (host_wm_resize + dom=100 SUB geometry + lock/framed/quarantine fail-closed),
// live keyboard routing (AlienBrowser URL + AlienFiles + New, TCB lock isolation) & valid PNG snapshot.
async function testResizeKeyboardAndPngSnapshot() {
  const k = await loadKernel();
  const shim = new DesktopHostShim(k, { framedRo: false });
  shim.bootDesktop(1280, 800);

  // While locked: resize must fail closed and keyboard input must NEVER route to apps!
  assert.equal(shim.resizeWindow(1, 500, 320).ok, false, 'resize must fail closed when locked');
  const lockedKey = shim.forwardInputEvent({ kind: 'KEY-DOWN', key: 'a', code: 'KeyA', viewEpoch: 1 });
  assert.equal(lockedKey.status, 'OK');
  assert.equal(lockedKey.result.routed, false, 'locked keystrokes must never route to apps');
  assert.equal(lockedKey.result.focused_dom, 0);

  assert.equal(shim.unlockWithFixture('alien-demo-unlock').lock_state, 1);

  // Launch AlienBrowser (dom=5 + dom=100 SUB) and test resize growing AND shrinking!
  const br = shim.launchApp('alien-browser');
  assert.equal(br.ok, true);
  assert.ok(br.sid > 0 && br.sub_sid > 0);
  const rGrow = shim.resizeWindow(br.sid, 560, 320);
  assert.equal(rGrow.ok, true, 'resize grow must succeed');
  assert.equal(rGrow.w, 560);
  assert.equal(rGrow.h, 320);
  assert.ok(rGrow.sub_sid > 0, 'dom=100 SUB must be rebound on resize');
  assert.equal(rGrow.sub_w, 540);
  assert.equal(rGrow.sub_h, 244);

  const rShrink = shim.resizeWindow(br.sid, 360, 210);
  assert.equal(rShrink.ok, true, 'resize shrink must succeed without stranding dom=100 SUB');
  assert.equal(rShrink.w, 360);
  assert.equal(rShrink.h, 210);
  assert.ok(rShrink.sub_sid > 0);
  const wsAfter = shim.getWindows();
  const subWin = wsAfter.windows.find((w) => w.sid === rShrink.sub_sid);
  assert.ok(subWin && subWin.dom === 100 && subWin.kind === 1 && subWin.parent_id === br.sid, 'SUB parent binding must hold after resize');

  // Live keyboard routing to focused AlienBrowser URL bar -> Enter updates URL + SUB frame!
  shim.focusWindow(br.sid);
  shim.browserUrlEditing = true;
  shim.browserUrlSelectAll = true;
  for (const ch of 'alien://os/shell') {
    const rec = { kind: 'KEY-DOWN', key: ch, code: 'KeyX', viewEpoch: 1 };
    const fwd = shim.forwardInputEvent(rec);
    assert.equal(fwd.result.routed, true);
    assert.equal(fwd.result.focused_dom, 5);
    assert.equal(shim.handleRoutedKey(rec, fwd), true);
  }
  const enterRec = { kind: 'KEY-DOWN', key: 'Enter', code: 'Enter', viewEpoch: 1 };
  const enterFwd = shim.forwardInputEvent(enterRec);
  assert.equal(shim.handleRoutedKey(enterRec, enterFwd), true);
  assert.equal(shim.browserUrl, 'alien://os/shell', 'Enter must navigate AlienBrowser');
  assert.equal(shim.browserNavCount, 1);

  // Live keyboard routing to AlienFiles + New File input -> creates new item!
  const fl = shim.launchApp('alien-files');
  assert.equal(fl.ok, true);
  shim.focusWindow(fl.sid);
  shim.filesInputActive = true;
  const nBefore = shim.opfs.list().length;
  for (const ch of 'shell.txt') {
    const rec = { kind: 'KEY-DOWN', key: ch, code: 'KeyX', viewEpoch: 1 };
    const fwd = shim.forwardInputEvent(rec);
    assert.equal(fwd.result.focused_dom, 3);
    assert.equal(shim.handleRoutedKey(rec, fwd), true);
  }
  const fEnter = { kind: 'KEY-DOWN', key: 'Enter', code: 'Enter', viewEpoch: 1 };
  assert.equal(shim.handleRoutedKey(fEnter, shim.forwardInputEvent(fEnter)), true);
  await new Promise((r) => setTimeout(r, 10));
  assert.equal(shim.opfs.list().length, nBefore + 1, 'AlienFiles + New must persist new file');
  assert.equal(shim.opfs.list()[nBefore].name, 'shell.txt');

  // Valid PNG snapshot encoder check (8-byte PNG signature + IHDR + IEND).
  const png = encodeSyntheticSnapshotPng(32, 24, 1);
  assert.ok(png.length > 64);
  assert.equal(png[0], 137); assert.equal(png[1], 80); assert.equal(png[2], 78); assert.equal(png[3], 71);
  const dv = new DataView(png.buffer, png.byteOffset, png.byteLength);
  assert.equal(dv.getUint32(16, false), 32);
  assert.equal(dv.getUint32(20, false), 24);

  // Quarantine and framed_ro must refuse host_wm_resize fail-closed!
  assert.equal(k.execHostCtrl({ op: 'host_w1_setup', draw_id: 99, quarantined: true }).ok, true);
  assert.ok(!k.execHostCtrl({ op: 'host_wm_resize', sid: br.sid, w: 420, h: 240 }).ok, 'quarantine must refuse resize');
  shim.latchLateFramedRo();
  assert.ok(!k.execHostCtrl({ op: 'host_wm_resize', sid: br.sid, w: 420, h: 240 }).ok, 'framed_ro must refuse resize');
  console.log('[PASS] Group 9: Window resize (dom=5 + dom=100 SUB + fail-closed fences), live keyboard routing & valid PNG snapshot OK');
}

// Live Headless Chromium showcase capture (activated only when ALIEN_SHOWCASE_FRAMES_DIR is set).
async function captureShowcaseFrames(browser, baseUrl, framesDir) {
  fs.mkdirSync(framesDir, { recursive: true });
  for (const f of fs.readdirSync(framesDir)) {
    if (f.endsWith('.png') || f === 'manifest.txt') fs.unlinkSync(path.join(framesDir, f));
  }
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

  await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
  await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
  await page.fill('#unlock-passphrase', 'alien-demo-unlock');
  await page.click('#btn-unlock');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });

  // Launch all 4 flagship apps and wait for live Workers to boot and render!
  for (const id of ['#btn-launch-files', '#btn-launch-pic', '#btn-launch-inspector', '#btn-launch-browser']) {
    await page.click(id);
    await page.waitForTimeout(80);
  }
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWorkerFrames() >= 3, { timeout: 15000 });

  // Inject crisp CSP-safe SVG pointer cursor overlay (uses SVG transform attribute, zero inline styles).
  await page.evaluate(() => {
    const NS = 'http://www.w3.org/2000/svg';
    const svg = document.createElementNS(NS, 'svg');
    svg.setAttribute('id', '__showcase_cursor_svg__');
    svg.setAttribute('class', 'showcase-cursor-layer');
    svg.setAttribute('viewBox', '0 0 1280 800');
    const g = document.createElementNS(NS, 'g');
    g.setAttribute('id', '__showcase_cursor_g__');
    g.setAttribute('transform', 'translate(640 400)');
    const ring = document.createElementNS(NS, 'circle');
    ring.setAttribute('id', '__showcase_cursor_ring__');
    ring.setAttribute('cx', '0'); ring.setAttribute('cy', '0'); ring.setAttribute('r', '0');
    ring.setAttribute('fill', 'none'); ring.setAttribute('stroke', '#58a6ff'); ring.setAttribute('stroke-width', '3');
    const arrow = document.createElementNS(NS, 'path');
    arrow.setAttribute('d', 'M0,0 L0,22 L6,17 L11,26 L15,24 L10,15 L18,15 Z');
    arrow.setAttribute('fill', '#ffffff'); arrow.setAttribute('stroke', '#0d1117'); arrow.setAttribute('stroke-width', '2');
    g.appendChild(ring); g.appendChild(arrow); svg.appendChild(g);
    document.body.appendChild(svg);
  });

  const manifest = [];
  let frameIdx = 0;
  let curX = 640, curY = 400;
  const setCursor = async (x, y, pressed = false) => {
    curX = Math.round(x); curY = Math.round(y);
    await page.evaluate(({ cx, cy, pr }) => {
      const g = document.getElementById('__showcase_cursor_g__');
      const r = document.getElementById('__showcase_cursor_ring__');
      if (g) g.setAttribute('transform', `translate(${cx} ${cy})`);
      if (r) r.setAttribute('r', pr ? '12' : '0');
    }, { cx: curX, cy: curY, pr: pressed });
  };
  const snap = async (delayCs) => {
    await page.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r))));
    const name = `frame_${String(++frameIdx).padStart(3, '0')}.png`;
    await page.screenshot({ path: path.join(framesDir, name) });
    manifest.push(`${name} ${delayCs}`);
  };
  const glideTo = async (tx, ty, steps = 3, delayCs = 10) => {
    const sx = curX, sy = curY;
    for (let i = 1; i <= steps; i++) {
      const nx = sx + ((tx - sx) * i) / steps;
      const ny = sy + ((ty - sy) * i) / steps;
      await page.mouse.move(nx, ny);
      await setCursor(nx, ny, false);
      if (delayCs > 0) await snap(delayCs);
    }
  };
  const canvasBox = await page.locator('#desktop-canvas').boundingBox();
  const toPage = (cx, cy) => [canvasBox.x + cx, canvasBox.y + cy];
  const getWin = async (dom) => page.evaluate((d) => {
    const ws = window.__ALIEN_DESKTOP_HOST__.getWindows();
    return ws.windows.find((w) => w.dom === d && w.kind === 0) || null;
  }, dom);

  // Helper: wait for Root 6 qualified presentation + 430 ms exposure delay before positive overlay click.
  const waitOverlayReady = async () => {
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_presented_ms > 0, null, { timeout: 5000 });
    await page.waitForTimeout(440);
  };

  // Scene 1: Live multi-app desktop hold + TCB Launcher overlay.
  await setCursor(640, 400, false);
  await snap(95);
  const [lx, ly] = toPage(20, 20);
  await glideTo(lx, ly, 3, 10);
  await setCursor(lx, ly, true);
  await page.mouse.click(lx, ly);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'launcher', null, { timeout: 5000 });
  await setCursor(lx, ly, false);
  await snap(75);
  const picTile = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().launcher_tiles.find((t) => t.id === 'alien-pic'));
  const [ptx, pty] = toPage(picTile.x + 56, picTile.y + 56);
  await glideTo(ptx, pty, 1, 0);
  await waitOverlayReady();
  await setCursor(ptx, pty, true);
  await page.mouse.click(ptx, pty);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'none', null, { timeout: 5000 });
  await setCursor(ptx, pty, false);
  await snap(40);

  // Scene 2: Smooth window drag on AlienPic + raise AlienBrowser to front.
  const picWin = await getWin(6);
  const [pdx, pdy] = toPage(picWin.x + 120, picWin.title_y + 14);
  await glideTo(pdx, pdy, 2, 10);
  await setCursor(pdx, pdy, true);
  await page.mouse.move(pdx, pdy);
  await page.mouse.down();
  for (let i = 1; i <= 5; i++) {
    const nx = pdx + i * 38, ny = pdy + i * 6;
    await page.mouse.move(nx, ny);
    await setCursor(nx, ny, true);
    await snap(11);
  }
  await page.mouse.up();
  await setCursor(curX, curY, false);
  await snap(30);

  const brWin0 = await getWin(5);
  const [bfx, bfy] = toPage(brWin0.x + 80, brWin0.title_y + 14);
  await glideTo(bfx, bfy, 2, 10);
  await setCursor(bfx, bfy, true);
  await page.mouse.click(bfx, bfy);
  await setCursor(bfx, bfy, false);
  await snap(45);

  // Scene 3: Smooth bottom-right resize grip on AlienBrowser + live URL typing -> Enter!
  const brWin1 = await getWin(5);
  const [rgx, rgy] = toPage(brWin1.x + brWin1.w - 6, brWin1.y + brWin1.h - 6);
  await glideTo(rgx, rgy, 2, 10);
  await setCursor(rgx, rgy, true);
  await page.mouse.move(rgx, rgy);
  await page.mouse.down();
  for (let i = 1; i <= 4; i++) {
    const nx = rgx + i * 34, ny = rgy + i * 16;
    await page.mouse.move(nx, ny);
    await setCursor(nx, ny, true);
    await snap(12);
  }
  await page.mouse.up();
  await setCursor(curX, curY, false);
  await snap(35);

  const brWin2 = await getWin(5);
  const [ux, uy] = toPage(brWin2.x + 90, brWin2.y + 24);
  await glideTo(ux, uy, 2, 10);
  await setCursor(ux, uy, true);
  await page.mouse.click(ux, uy);
  await setCursor(ux, uy, false);
  await snap(25);
  for (const chunk of ['alien://', 'os/', 'shell']) {
    await page.keyboard.type(chunk);
    await snap(18);
  }
  await page.keyboard.press('Enter');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === 'alien://os/shell', null, { timeout: 5000 });
  await snap(80);

  // Scene 4: TCB Camera Consent -> Allow (Root 6) -> live red CAM pill -> Inspector Revoke -> CAM clears!
  const camBtnBox = await page.locator('#btn-camera').boundingBox();
  await glideTo(camBtnBox.x + camBtnBox.width / 2, camBtnBox.y + camBtnBox.height / 2, 2, 10);
  await setCursor(curX, curY, true);
  await page.click('#btn-camera');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'consent_cam', null, { timeout: 5000 });
  await setCursor(curX, curY, false);
  await snap(80);

  const camOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect);
  const [cox, coy] = toPage(camOv.ok_x + 60, camOv.ok_y + 14);
  await glideTo(cox, coy, 1, 0);
  await waitOverlayReady();
  await setCursor(cox, coy, true);
  await page.mouse.click(cox, coy);
  await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live), null, { timeout: 5000 });
  await setCursor(cox, coy, false);
  await snap(85);

  const inspWin = await getWin(11);
  const [irx, iry] = toPage(inspWin.x + inspWin.w - 120, inspWin.y + inspWin.h - 24);
  await glideTo(irx, iry, 2, 10);
  await setCursor(irx, iry, true);
  await page.mouse.click(irx, iry);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'consent_revoke', null, { timeout: 5000 });
  await setCursor(irx, iry, false);
  await snap(55);

  const revOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect);
  const [rox, roy] = toPage(revOv.ok_x + 60, revOv.ok_y + 14);
  await glideTo(rox, roy, 1, 0);
  await waitOverlayReady();
  await setCursor(rox, roy, true);
  await page.mouse.click(rox, roy);
  await page.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live, null, { timeout: 5000 });
  await setCursor(rox, roy, false);
  await snap(70);

  // Scene 5: SAK System Menu (Ctrl+Alt+S) -> Lock Now -> Unlock cleanly for seamless loop!
  await page.keyboard.press('Control+Alt+KeyS');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === 'sak_menu', null, { timeout: 5000 });
  await snap(60);
  const sakOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect);
  const [sox, soy] = toPage(sakOv.ok_x + 60, sakOv.ok_y + 14);
  await glideTo(sox, soy, 1, 0);
  await waitOverlayReady();
  await setCursor(sox, soy, true);
  await page.mouse.click(sox, soy);
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, null, { timeout: 10000 });
  await setCursor(sox, soy, false);
  await snap(75);

  await page.fill('#unlock-passphrase', 'alien-demo-unlock');
  await page.click('#btn-unlock');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, null, { timeout: 10000 });
  await snap(45);

  fs.writeFileSync(path.join(framesDir, 'manifest.txt'), manifest.join('\n') + '\n', 'utf8');
  assert.deepEqual(errors, [], `showcase capture had console/CSP errors: ${errors.join('; ')}`);
  console.log(`[PASS] SHOWCASE CAPTURE: wrote ${frameIdx} crisp 1280x800 PNG frames to ${framesDir}`);
  await ctx.close();
}

async function testRealBrowserGate() {
  const pw = await findPlaywright();
  if (!pw) {
    if (REQUIRE_BROWSER) throw new Error('REAL-BROWSER GATE required (--require-browser) but playwright-core / Chromium not installed');
    console.log('[SKIP] REAL-BROWSER GATE: playwright-core / Chromium not installed');
    return false;
  }

  const MIME = {
    '.html': 'text/html; charset=utf-8',
    '.css': 'text/css; charset=utf-8',
    '.svg': 'image/svg+xml',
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
        if (REQUIRE_BROWSER) throw new Error('REAL-BROWSER GATE required (--require-browser) but Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH');
        console.log('[SKIP] REAL-BROWSER GATE: Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH');
        return false;
      }
      throw e;
    }

    // Run full interactive flagship multi-app journey on BOTH desktop (1280x800, dpr=1) AND mobile (390x844, dpr=2)!
    await runInteractiveJourney(browser, baseUrl, 'desktop-1280x800@1x', { width: 1280, height: 800 }, 1, true);
    await runInteractiveJourney(browser, baseUrl, 'mobile-390x844@2x', { width: 390, height: 844 }, 2, false);

    // Additional browser security checks: isTrusted drop, real Web Worker CID/dup-boot/Transferable replay, resize view_epoch, iframe framed_ro.
    const ctx = await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
    const page = await ctx.newPage();
    const errors = [];
    page.on('pageerror', (e) => errors.push(String(e)));
    page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

    await page.goto(`${baseUrl}/index.html?test_harness=1`, { waitUntil: 'networkidle' });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__?.unlockFixture), { timeout: 15000 });
    const epoch0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getViewEpoch());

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
      const ack2 = await new Promise((resolve) => {
        w.onmessage = (ev) => resolve(ev.data);
        w.postMessage({ type: 'deliver_buffer', return_move_id: 55, buffer: new ArrayBuffer(64) });
      });
      w.terminate();

      // Wave 2 Finding 4: decode_png_thumb rejects < 33 B, > 4 MiB, and bad IHDR in real dom=17 Worker!
      const decInfo = manifest.workers.ui_decode;
      const decBytes = await (await fetch(`./${decInfo.file}`)).arrayBuffer();
      const wd = new Worker('./desktop_worker.mjs', { type: 'module' });
      const decBoot = await new Promise((resolve) => {
        wd.onmessage = (ev) => resolve(ev.data);
        wd.postMessage({ type: 'boot', wasmBytes: decBytes, expectedCid: decInfo.cid, maxPages: decInfo.max_pages, dom: 17, gen: 1, ep: 'ui-decode' }, [decBytes]);
      });
      const rpcPng = (reqId, buf) => new Promise((resolve) => {
        wd.onmessage = (ev) => { if (ev.data?.reqId === reqId) resolve(ev.data); };
        wd.postMessage({ type: 'decode_png_thumb', reqId, pngBuf: buf }, [buf]);
      });
      const smallBuf = new ArrayBuffer(28);
      new Uint8Array(smallBuf).set([137, 80, 78, 71, 13, 10, 26, 10]);
      const pngSmall = await rpcPng(101, smallBuf);
      const bigBuf = new ArrayBuffer(4 * 1024 * 1024 + 1);
      const pngBig = await rpcPng(102, bigBuf);
      const badIhdrBuf = new ArrayBuffer(40);
      const badView = new DataView(badIhdrBuf);
      badView.setUint32(0, 0x89504e47, false);
      badView.setUint32(4, 0x0d0a1a0a, false);
      badView.setUint32(8, 13, false);
      badView.setUint32(12, 0x42414421, false); // 'BAD!' instead of 'IHDR'
      badView.setUint32(16, 32, false);
      badView.setUint32(20, 24, false);
      const pngBadIhdr = await rpcPng(103, badIhdrBuf);
      wd.terminate();
      return { badCidRes, bootOk, dupBoot, ack1, ack2, detachedLen: frameBuf.byteLength, decBoot, pngSmall, pngBig, pngBadIhdr };
    });
    assert.equal(wrkRes.badCidRes.type, 'boot_err');
    assert.equal(wrkRes.bootOk.type, 'boot_ok');
    assert.equal(wrkRes.dupBoot.type, 'boot_err');
    assert.equal(wrkRes.ack1.kind, 'copy_and_drop');
    assert.equal(wrkRes.ack1.bytes, 4096);
    assert.equal(wrkRes.ack2.kind, 'scrub_and_drop');
    assert.equal(wrkRes.detachedLen, 0);
    assert.equal(wrkRes.decBoot.type, 'boot_ok');
    assert.equal(wrkRes.pngSmall.type, 'png_err', 'decode_png_thumb must reject < 33 B');
    assert.equal(wrkRes.pngBig.type, 'png_err', 'decode_png_thumb must reject > 4 MiB');
    assert.equal(wrkRes.pngBadIhdr.type, 'png_err', 'decode_png_thumb must reject bad IHDR chunk');

    await page.setViewportSize({ width: 960, height: 640 });
    await page.waitForTimeout(150);
    const afterResize = await page.evaluate(() => ({
      epoch: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(),
      qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
    }));
    assert.ok(afterResize.epoch > epoch0);
    assert.equal(afterResize.qualified, true);
    assert.deepEqual(errors, [], `unexpected browser console/CSP errors: ${errors.join('; ')}`);

    // Real iframe framed_ro latch + Fix 11 OPFS fence test in a fresh isolated browser context!
    const fCtx = await browser.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
    const fpage = await fCtx.newPage();
    await fpage.goto(`${baseUrl}/framed_test.html`, { waitUntil: 'networkidle' });
    const frame = fpage.frame({ url: /index\.html/ });
    assert.ok(frame);
    await frame.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
    const framedRes = await frame.evaluate(async () => {
      let opfsEntries = 0;
      try {
        if (navigator.storage?.getDirectory) {
          const root = await navigator.storage.getDirectory();
          for await (const _ of root.keys()) opfsEntries++;
        }
      } catch (_) {}
      return {
        framed: window.__ALIEN_DESKTOP_HOST__.getFramedRo(),
        bootFramed: window.__ALIEN_DESKTOP_HOST__.getBoot().framed_ro,
        opfsBackend: window.__ALIEN_DESKTOP_HOST__.getOpfsBackend(),
        opfsEntries,
        wins: window.__ALIEN_DESKTOP_HOST__.getWindows(),
        unlockAttempt: window.__ALIEN_DESKTOP_HOST__.unlockFixture('alien-demo-unlock'),
      };
    });
    assert.equal(framedRes.framed, true);
    assert.equal(framedRes.bootFramed, true);
    assert.equal(framedRes.opfsBackend, 'fenced-ro', 'Fix 11: framed boot must fence OPFS');
    assert.equal(framedRes.opfsEntries, 0, 'Fix 11: framed boot must create zero OPFS entries');
    assert.equal(framedRes.wins.fenced, true);
    assert.deepEqual(framedRes.wins.windows, []);
    assert.deepEqual(framedRes.wins.grants, []);
    assert.equal(framedRes.wins.photo_granted, false);
    assert.equal(framedRes.unlockAttempt.ok, false);

    // Optional live Chromium showcase capture when ALIEN_SHOWCASE_FRAMES_DIR is set.
    if (process.env.ALIEN_SHOWCASE_FRAMES_DIR) {
      await captureShowcaseFrames(browser, baseUrl, process.env.ALIEN_SHOWCASE_FRAMES_DIR);
    }

    await fCtx.close();
    await ctx.close();
    console.log('[PASS] REAL-BROWSER GATE (Headless Chromium): desktop 1280x800@1x & mobile 390x844@2x interactive journeys, exact 1:1 DPR, zero CSP errors, isTrusted, Worker CID/Transferable, resize & iframe framed_ro OK');
    return true;
  } finally {
    if (browser) await browser.close();
    server.close();
  }
}

// Group 10: Wave 2 adversarial audit regressions (hostile worker frameBuf / stale cfgSeq / TCB isolation /
// bootstrap pinning, captureCameraSnapshot SAK TOCTOU race, openOverlay drag/resize clear + ime_owned guard,
// replay routed=false + resize edge/overlay checks, and render_showcase_gif.aln path/delay/count confinement).
async function testWave2AuditRegressions() {
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'manifest.json'), 'utf8'));

  // 10a. Hostile worker frameBuf (oversized > 64 KiB, non-ArrayBuffer {}, stale cfgSeq after resize) + sec-inspector TCB isolation!
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 200 });
    shim.bootDesktop(1280, 800, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    const fRes = shim.launchApp('alien-files');
    assert.equal(fRes.ok, true);
    const iRes = shim.launchApp('sec-inspector');
    assert.equal(iRes.ok, true);

    const makeMockWorker = (onRender) => {
      const listeners = new Map();
      return {
        terminated: false,
        addEventListener(t, fn) { if (!listeners.has(t)) listeners.set(t, new Set()); listeners.get(t).add(fn); },
        removeEventListener(t, fn) { listeners.get(t)?.delete(fn); },
        _emit(t, ev) { for (const fn of [...(listeners.get(t) || [])]) fn(ev); },
        postMessage(m) { if (m.type === 'render_frame') onRender(m, this); },
        terminate() { this.terminated = true; },
      };
    };

    // Oversized > 64 KiB frameBuf -> rejected, worker retired, no crash!
    const wBig = makeMockWorker((m, self) => {
      queueMicrotask(() => self._emit('message', {
        data: { type: 'frame_ok', reqId: m.reqId, frameBuf: new ArrayBuffer(65537), principal: { ep: 'alien-files' } },
      }));
    });
    shim.workers.set('alien-files', wBig);
    assert.equal(await shim._refreshViaWorker('alien-files'), false, 'oversized > 64 KiB frameBuf must be rejected');
    assert.equal(wBig.terminated, true, 'oversized frameBuf worker must be retired');
    assert.equal(shim.workers.has('alien-files'), false);

    // Non-ArrayBuffer {} frameBuf -> rejected, worker retired, no crash!
    const wObj = makeMockWorker((m, self) => {
      queueMicrotask(() => self._emit('message', {
        data: { type: 'frame_ok', reqId: m.reqId, frameBuf: {}, principal: { ep: 'alien-files' } },
      }));
    });
    shim.workers.set('alien-files', wObj);
    assert.equal(await shim._refreshViaWorker('alien-files'), false, 'non-ArrayBuffer {} frameBuf must be rejected');
    assert.equal(wObj.terminated, true, 'non-ArrayBuffer frameBuf worker must be retired');
    assert.equal(shim.workers.has('alien-files'), false);

    // Stale cfgSeq after resize during in-flight render_frame -> rejected without committing!
    let resolveStale = null;
    const wStale = makeMockWorker((m, self) => {
      resolveStale = () => self._emit('message', {
        data: {
          type: 'frame_ok', reqId: m.reqId,
          frameBuf: new TextEncoder().encode(JSON.stringify({ v: 1, seq: m.seq, w: m.w, h: m.h, bg: 0x111722ff, mh: 0, c: [] })).buffer,
          principal: { ep: 'alien-files' },
        },
      });
    });
    shim.workers.set('alien-files', wStale);
    const framesBefore = shim.workerFrames;
    const stalePromise = shim._refreshViaWorker('alien-files');
    assert.equal(shim.resizeWindow(fRes.sid, 480, 290).ok, true);
    resolveStale();
    assert.equal(await stalePromise, false, 'stale cfgSeq after resize must be rejected');
    assert.equal(shim.workerFrames, framesBefore, 'stale frame must not increment workerFrames');

    // sec-inspector NEVER calls worker postMessage or commits worker frameBuf to TCB!
    let inspectorWorkerCalled = false;
    const wInsp = makeMockWorker(() => { inspectorWorkerCalled = true; });
    shim.workers.set('sec-inspector', wInsp);
    assert.equal(await shim._refreshViaWorker('sec-inspector'), true);
    assert.equal(inspectorWorkerCalled, false, 'sec-inspector TCB surface must NEVER use untrusted Worker frameBuf');
  }

  // 10b. captureCameraSnapshot raced by triggerSak() during await -> zero OPFS write, zero state mutation, retiringSlots === 0!
  {
    const origWorker = globalThis.Worker;
    const origFetch = globalThis.fetch;
    try {
      globalThis.fetch = async (u) => {
        const fname = String(u).replace(/^\.\//, '');
        const raw = fs.readFileSync(path.join(DIST_DIR, fname));
        return { ok: true, arrayBuffer: async () => raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.byteLength) };
      };
      let releasePng = null;
      globalThis.Worker = class RaceWorker {
        constructor() { this.listeners = new Map(); this.terminated = false; }
        addEventListener(t, fn) { if (!this.listeners.has(t)) this.listeners.set(t, new Set()); this.listeners.get(t).add(fn); }
        removeEventListener(t, fn) { this.listeners.get(t)?.delete(fn); }
        _emit(t, ev) { for (const fn of [...(this.listeners.get(t) || [])]) fn(ev); }
        postMessage(m) {
          if (m.type === 'boot') {
            queueMicrotask(() => this._emit('message', { data: { type: 'boot_ok', cid: m.expectedCid, memMin: 16, memMax: m.maxPages } }));
          } else if (m.type === 'step') {
            queueMicrotask(() => this._emit('message', { data: { type: 'step_ok', reqId: m.reqId, result: 1 } }));
          } else if (m.type === 'decode_png_thumb') {
            releasePng = () => {
              const thumbBuf = new Uint32Array([32, 24, 0x112233ff, 1]).buffer;
              this._emit('message', { data: { type: 'png_ok', reqId: m.reqId, w: 32, h: 24, rgba: 0x112233ff, thumbBuf } });
              return thumbBuf;
            };
          }
        }
        terminate() { this.terminated = true; }
      };

      const k = await loadKernel();
      const shim = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 500 });
      shim.manifest = manifest;
      shim.bootDesktop(1280, 800, 1000);
      assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
      const camOv = shim.openOverlay('consent_cam', 0);
      assert.equal(shim.actOnOverlay('allow', '', camOv.overlay_presented_ms + 450).cam_live, true);

      const itemsBefore = shim.opfs.list().length;
      const framesBefore = shim.camFrames;
      const snapInfoBefore = shim.snapInfo;
      const snapPromise = shim.captureCameraSnapshot();
      while (!releasePng) await new Promise((r) => setTimeout(r, 5));
      assert.equal(shim.triggerSak(1).status, 'OK');
      const thumbBuf = releasePng();
      const snapRes = await snapPromise;
      assert.equal(snapRes.ok, false, 'captureCameraSnapshot raced by SAK must abort');
      assert.equal(shim.opfs.list().length, itemsBefore, 'raced snapshot must perform ZERO OPFS writes');
      assert.equal(shim.camFrames, framesBefore, 'raced snapshot must not mutate camFrames');
      assert.equal(shim.snapInfo, snapInfoBefore, 'raced snapshot must not mutate snapInfo');
      assert.equal(shim.lastSnap, null, 'raced snapshot must not mutate lastSnap');
      assert.equal(shim.decoderPool.retiringSlots, 0, 'raced snapshot must leave decoderPool.retiringSlots === 0');
      assert.equal(shim.decoderPool.activeJobId, 0, 'raced snapshot must leave decoderPool.activeJobId === 0');
      assert.ok(new Uint8Array(thumbBuf).every((b) => b === 0), 'raced snapshot must scrub returned thumbBuf');
    } finally {
      globalThis.Worker = origWorker;
      globalThis.fetch = origFetch;
    }
  }

  // 10c. openOverlay clears dragState/resizeState + ime_owned ignored in handleRoutedKey + replay routed=false + resize edge/overlay checks!
  {
    const k = await loadKernel();
    const shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(1280, 800, 1000);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    const br = shim.launchApp('alien-browser');
    assert.equal(br.ok, true);
    shim.focusWindow(br.sid);

    // openOverlay clears dragState and resizeState AND kernel refuses host_wm_resize while overlay is open!
    shim.dragState = { sid: br.sid, pointerId: 1 };
    shim.resizeState = { sid: br.sid, pointerId: 1 };
    assert.equal(shim.openOverlay('launcher', 0).ok, true);
    assert.equal(shim.dragState, null, 'openOverlay must clear active dragState');
    assert.equal(shim.resizeState, null, 'openOverlay must clear active resizeState');
    assert.equal(k.execHostCtrl({ op: 'host_wm_resize', sid: br.sid, w: 460, h: 280 }).code, 'ERR_STATE', 'host_wm_resize must fail ERR_STATE while overlay is open');
    assert.equal(shim.openOverlay('none', 0).ok, true);

    // Move window near right edge so cw - sx < 320 (after shrinking viewport) -> host_wm_resize fails ERR_ARG!
    assert.equal(shim.moveWindow(br.sid, 860, 100).ok, true);
    assert.equal(shim.recomposeViewport(900, 600).ok, true);
    assert.equal(k.execHostCtrl({ op: 'host_wm_resize', sid: br.sid, w: 360, h: 240 }).code, 'ERR_ARG', 'host_wm_resize with avail-w < 320 must fail ERR_ARG');
    assert.equal(shim.recomposeViewport(1280, 800).ok, true);

    // ime_owned keystrokes ignored in handleRoutedKey:
    const draft0 = shim.browserUrlDraft;
    const imeRec = { kind: 'KEY-DOWN', key: 'a', code: 'KeyA', ime: 'ime_owned', viewEpoch: 1 };
    assert.equal(shim.handleRoutedKey(imeRec, { status: 'OK', result: { routed: true, focused_dom: 5 } }), false, 'ime_owned must be ignored in handleRoutedKey');
    assert.equal(shim.browserUrlDraft, draft0);

    // Replayed ui_host_input req_id returns routed: false!
    const tBase = shim._nextHostNowMs();
    const rFirst = k.execHostOp('ui_host_input', ['KEY-DOWN', 0, 0, 0, 1, 'KeyA'], tBase, 777);
    assert.equal(rFirst.status, 'OK');
    assert.equal(rFirst.result.routed, true);
    const rReplay = k.execHostOp('ui_host_input', ['KEY-DOWN', 0, 0, 0, 1, 'KeyA'], tBase + 5, 777);
    assert.equal(rReplay.status, 'OK');
    assert.equal(rReplay.result.replayed, true);
    assert.equal(rReplay.result.routed, false, 'replayed ui_host_input must return routed=false');
  }

  // 10d. render_showcase_gif.aln rejects path traversal, absolute path, non-numeric delay, and > 256 frames!
  {
    const runner = path.join(REPO_ROOT, 'build', 'alien-run');
    const script = path.join(REPO_ROOT, 'examples', 'alien_os', 'desktop', 'render_showcase_gif.aln');
    const runBadManifest = (content, label, expectedErrRe) => {
      const td = fs.mkdtempSync(path.join(os.tmpdir(), 'gif_neg_'));
      try {
        fs.writeFileSync(path.join(td, 'manifest.txt'), content, 'utf8');
        const outGif = path.join(td, 'out.gif');
        const res = spawnSync(runner, ['--lib-dir', path.join(REPO_ROOT, 'lib'), script, '--frames-dir', td, '--out', outGif], {
          cwd: REPO_ROOT, encoding: 'utf8', timeout: 15000,
        });
        const outText = `${res.stdout || ''}\n${res.stderr || ''}`;
        assert.notEqual(res.status, 0, `render_showcase_gif.aln must reject ${label} (got exit 0)`);
        assert.match(outText, expectedErrRe, `render_showcase_gif.aln rejection for ${label} must match ${expectedErrRe}, got: ${outText}`);
        assert.equal(fs.existsSync(outGif), false, `render_showcase_gif.aln must not write output for ${label}`);
      } finally {
        fs.rmSync(td, { recursive: true, force: true });
      }
    };
    runBadManifest('../secret.png 10\n', 'path traversal ../secret.png', /invalid manifest filename/);
    runBadManifest('/etc/passwd 10\n', 'absolute path /etc/passwd', /invalid manifest filename/);
    runBadManifest('frame_001.png abc\n', 'non-numeric delay abc', /invalid frame delay/);
    const over256 = Array.from({ length: 257 }, (_, i) => `frame_${String(i + 1).padStart(3, '0')}.png 10`).join('\n') + '\n';
    runBadManifest(over256, '> 256 frames', /exceeds 256 frame limit/);
  }

  console.log('[PASS] Group 10: Wave 2 audit regressions (hostile frameBuf/stale cfgSeq/TCB isolation, captureCameraSnapshot SAK race, openOverlay/ime_owned/replay/resize bounds, render_showcase_gif confinement)');
}

// Group 11: Wave 3 modular ES split + LOC caps + desktop_manifest.json SHA-256 pins, AlienFiles OPFS CRUD +
// Open-in-Pic, AlienPic camera snap/gallery/PHOTO-PICK/PNG export, AlienBrowser pages/history/TabPolicy,
// WM Maximize/Restore & Snap-Left/Right + atomic SUB sync, Telemetry HUD, and publish_pages.aln + tamper detection.
async function testWave3ModularAppsUxAndPages() {
  // 11a. Split host ES modules exist, stay under LOC caps, zero HTML sinks, and match desktop_manifest.json pins.
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'desktop_manifest.json'), 'utf8'));
  assert.equal(manifest.aosd1_sha256, EXPECTED_AOSD1);
  assert.ok(manifest.kernel && manifest.workers && manifest.worker_sha256 && manifest.worklet_sha256);
  const caps = {
    'desktop_host.mjs': 1050,
    'desktop_wm_input.mjs': 520,
    'desktop_media_bridge.mjs': 520,
    'desktop_attack_lab.mjs': 350,
    'desktop_browser_v16_bridge.mjs': 350,
    'desktop_worker.mjs': 1500,
    'desktop_worklet.mjs': 1500,
  };
  for (const [fname, maxLoc] of Object.entries(caps)) {
    const fpath = path.join(DIST_DIR, fname);
    assert.ok(fs.existsSync(fpath), `missing ${fname} in ${DIST_DIR}`);
    const src = fs.readFileSync(fpath, 'utf8');
    const loc = src.length === 0 ? 0 : (src.endsWith('\n') ? src.slice(0, -1) : src).split('\n').length;
    assert.ok(loc <= maxLoc, `${fname} exceeded ${maxLoc} LOC cap (${loc})`);
    assert.ok(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `forbidden HTML sink in ${fname}`);
    assert.equal(sha256Hex(Buffer.from(src, 'utf8')), manifest.assets_sha256[fname], `assets_sha256 mismatch for ${fname}`);
  }
  const idxHtml = fs.readFileSync(path.join(DIST_DIR, 'index.html'), 'utf8');
  assert.match(idxHtml, /Content-Security-Policy/);
  assert.match(idxHtml, /img-src 'self' blob: data:/);
  assert.ok(!/https?:\/\//i.test(idxHtml), 'index.html must contain zero external http/https URLs');

  const k = await loadKernel();
  let shim = new DesktopHostShim(k, { framedRo: false });
  shim.bootDesktop(1280, 800, 1000);
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

  // 11b. AlienFiles OPFS create -> edit -> save -> Open-in-Pic -> delete round-trip.
  assert.equal(shim.launchApp('alien-files').ok, true);
  const created = await shim.createFilesEntry('wave3_note.txt', 'initial');
  assert.equal(created.ok, true);
  assert.equal(created.item.name, 'wave3_note.txt');
  assert.equal(shim.startEditSelectedFile().ok, true);
  const edited = await shim.saveSelectedFileEdit('updated wave3 note');
  assert.equal(edited.ok, true);
  assert.equal(shim.opfs.getItem(created.item.id).content, 'updated wave3 note');
  assert.equal(shim.openFileInPic('wave3_note.txt').ok, false, 'Open in Pic must reject non-.png');
  const openPic = shim.openFileInPic('sunrise.png');
  assert.equal(openPic.ok, true);
  assert.equal(openPic.item.name, 'sunrise.png');
  const deleted = await shim.deleteFilesEntry(created.item.id);
  assert.equal(deleted.ok, true);
  assert.equal(shim.opfs.getItem(created.item.id), null);

  // 11b-fix (Neon H4): idxOrId collision regression -- index 1 is coastline.png (id=2), NOT sunrise.png (id=1)!
  {
    const fWin = shim.getWindows().windows.find((w) => w.dom === 3 && w.kind === 0);
    assert.ok(fWin, 'AlienFiles window must be open');
    const itemsBefore = shim.opfs.list();
    assert.equal(itemsBefore[0].id, 1);
    assert.equal(itemsBefore[0].name, 'sunrise.png');
    assert.equal(itemsBefore[1].id, 2);
    assert.equal(itemsBefore[1].name, 'coastline.png');

    // Select index 1 (coastline.png, id=2) and click Open Pic button (right third of action bar) -> must open coastline.png (id=2)!
    shim.selectedFileIdx = 1;
    shim.focusWindow(fWin.sid);
    const openPicX = fWin.x + Math.floor((fWin.w * 5) / 6);
    const actionBarY = fWin.y + fWin.h - 45;
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: openPicX, y: actionBarY, viewEpoch: 1 });
    assert.equal(shim.picSelectedItemId, 2, 'Neon H4: clicking Open Pic at index 1 must open coastline.png (id=2), not sunrise.png (id=1)');
    assert.equal(shim.photoGranted, 'coastline.png');

    // Re-focus AlienFiles, keep index 1 (coastline.png, id=2) selected, click Del File button (middle third) -> must delete coastline.png (id=2) while sunrise.png (id=1) remains untouched!
    shim.focusWindow(fWin.sid);
    shim.selectedFileIdx = 1;
    const delFileX = fWin.x + Math.floor(fWin.w / 2);
    shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: delFileX, y: actionBarY, viewEpoch: 1 });
    await new Promise((r) => setTimeout(r, 10));
    assert.equal(shim.opfs.getItem(2), null, 'Neon H4: clicking Del File at index 1 must delete coastline.png (id=2)');
    assert.equal(shim.opfs.getItem(1)?.name, 'sunrise.png', 'Neon H4: sunrise.png (id=1) MUST remain untouched');

    // Verify explicit ByIndex / ById helpers work unambiguously without numeric collision:
    assert.equal(shim.openFileInPicByIndex(0).item.id, 1);
    assert.equal(shim.openFileInPicById(7).item.name, 'beach.png');
    const tmpAdd = await shim.createFilesEntry('idx_test.txt', 'hello');
    assert.equal(tmpAdd.ok, true);
    const idxOfTmp = shim.opfs.list().findIndex((x) => x.id === tmpAdd.item.id);
    assert.equal((await shim.deleteFilesEntryByIndex(idxOfTmp)).deleted.id, tmpAdd.item.id);
  }

  // 11g (Neon M1 + Sol H1 + Opus L5 + Neon L1): bootVerifiedDesktop SHA-256 & AOSD1 fail-closed verification + loopback-only harness check!
  {
    assert.equal(isLoopbackHostname('127.0.0.1'), true);
    assert.equal(isLoopbackHostname('localhost'), true);
    assert.equal(isLoopbackHostname('[::1]'), true);
    assert.equal(isLoopbackHostname('alienlang.github.io'), false);
    assert.equal(isLoopbackHostname('evil.example'), false);
    assert.equal(isLoopbackHostname(''), false);

    const kRaw = fs.readFileSync(path.join(DIST_DIR, 'alien_os_desktop.wasm'));
    const mkFetcher = (manObj, wasmBytes, counters) => async (u) => {
      const p = String(u).replace(/^\.\//, '');
      counters[p] = (counters[p] || 0) + 1;
      if (p === 'desktop_manifest.json') {
        if (!manObj) return { ok: false, status: 404 };
        return { ok: true, json: async () => structuredClone(manObj) };
      }
      if (p === 'alien_os_desktop.wasm') {
        return { ok: true, arrayBuffer: async () => wasmBytes.buffer.slice(wasmBytes.byteOffset, wasmBytes.byteOffset + wasmBytes.byteLength) };
      }
      return { ok: false, status: 404 };
    };

    // Valid verified boot succeeds with 1 manifest fetch and 1 compile:
    let compiles = 0;
    const cOk = {};
    const okBoot = await bootVerifiedDesktop({
      fetchFn: mkFetcher(manifest, kRaw, cOk),
      kernelFactory: async (b) => { compiles++; return WasmDesktopKernel.fromBytes(b); },
      w: 512, h: 300, nowMs: 1000,
    });
    assert.equal(compiles, 1);
    assert.equal(cOk['desktop_manifest.json'], 1, 'manifest must not be double-fetched');
    assert.equal(okBoot.boot.aosd1_digest, EXPECTED_AOSD1);
    okBoot.shim.destroy();

    // Tampered kernel bytes MUST fail closed BEFORE WebAssembly.compile (compiles === 0)!
    const tamperedK = Buffer.from(kRaw);
    tamperedK[tamperedK.length - 1] ^= 0xff;
    let badCompiles = 0;
    await assert.rejects(
      () => bootVerifiedDesktop({
        fetchFn: mkFetcher(manifest, tamperedK, {}),
        kernelFactory: async (b) => { badCompiles++; return WasmDesktopKernel.fromBytes(b); },
      }),
      /ERR_CORRUPT.*SHA-256 mismatch/,
    );
    assert.equal(badCompiles, 0, 'Sol H1: tampered kernel wasm must NEVER be compiled or instantiated');

    // Missing manifest fails closed before fetching/compiling kernel:
    let missCompiles = 0;
    await assert.rejects(
      () => bootVerifiedDesktop({
        fetchFn: mkFetcher(null, kRaw, {}),
        kernelFactory: async (b) => { missCompiles++; return WasmDesktopKernel.fromBytes(b); },
      }),
      /ERR_CORRUPT/,
    );
    assert.equal(missCompiles, 0);

    // Mismatched manifest aosd1_sha256 fails closed & halts shim:
    const badAosMan = structuredClone(manifest);
    badAosMan.aosd1_sha256 = 'f'.repeat(64);
    badAosMan.aosd1_digest = 'f'.repeat(64);
    let haltedSeen = false;
    await assert.rejects(
      () => bootVerifiedDesktop({
        fetchFn: mkFetcher(badAosMan, kRaw, {}),
        shimOpts: { onStatusChange: (s) => { if (s === 'Halted') haltedSeen = true; } },
      }),
      /ERR_CORRUPT.*aosd1_digest mismatch/,
    );
    assert.equal(haltedSeen, true, 'mismatched boot aosd1_digest must halt shim');
  }

  // 11h (Sol H2 + Opus L5): Alternating-fetch TOCTOU test proving Worker & AudioWorklet execute exact pinned Blob URL with zero second network fetch!
  {
    const origWorker = globalThis.Worker;
    const origFetch = globalThis.fetch;
    const origCtx = globalThis.AudioContext;
    const origNode = globalThis.AudioWorkletNode;
    const workerPinned = fs.readFileSync(path.join(DIST_DIR, 'desktop_worker.mjs'));
    const workletPinned = fs.readFileSync(path.join(DIST_DIR, 'desktop_worklet.mjs'));
    const filesWasm = fs.readFileSync(path.join(DIST_DIR, 'alien_files.wasm'));
    const fetchCounts = {};
    let seenWorkerUrl = '';
    let seenWorkerBlobBytes = null;
    let seenWorkletUrl = '';
    let seenWorkletBlobBytes = null;
    try {
      globalThis.fetch = async (u) => {
        const fname = String(u).replace(/^\.\//, '');
        fetchCounts[fname] = (fetchCounts[fname] || 0) + 1;
        if (fname === 'desktop_worker.mjs') {
          const buf = fetchCounts[fname] === 1 ? workerPinned : Buffer.from('/* TAMPERED WORKER */');
          return { ok: true, arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) };
        }
        if (fname === 'desktop_worklet.mjs') {
          const buf = fetchCounts[fname] === 1 ? workletPinned : Buffer.from('/* TAMPERED WORKLET */');
          return { ok: true, arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) };
        }
        if (fname === 'alien_files.wasm') {
          return { ok: true, arrayBuffer: async () => filesWasm.buffer.slice(filesWasm.byteOffset, filesWasm.byteOffset + filesWasm.byteLength) };
        }
        return { ok: false, status: 404 };
      };
      globalThis.Worker = class BlobInspectWorker {
        constructor(url) {
          seenWorkerUrl = String(url);
          this.blobRef = resolveObjectURL(seenWorkerUrl);
          this.listeners = new Map();
        }
        addEventListener(t, fn) { if (!this.listeners.has(t)) this.listeners.set(t, new Set()); this.listeners.get(t).add(fn); }
        removeEventListener(t, fn) { this.listeners.get(t)?.delete(fn); }
        _emit(t, ev) { for (const fn of [...(this.listeners.get(t) || [])]) fn(ev); }
        postMessage(m) {
          if (m.type === 'boot') {
            Promise.resolve(this.blobRef?.arrayBuffer()).then((ab) => {
              if (ab) seenWorkerBlobBytes = Buffer.from(ab);
              this._emit('message', { data: { type: 'boot_ok', cid: m.expectedCid, memMin: 16, memMax: m.maxPages } });
            });
          } else if (m.type === 'step') {
            queueMicrotask(() => this._emit('message', { data: { type: 'step_ok', reqId: m.reqId, result: 1 } }));
          }
        }
        terminate() {}
      };
      globalThis.AudioContext = class BlobInspectAudioContext {
        constructor() {
          this.state = 'running';
          this.destination = {};
          this.audioWorklet = {
            addModule: async (url) => {
              seenWorkletUrl = String(url);
              const blob = resolveObjectURL(seenWorkletUrl);
              assert.ok(blob, 'worklet blob URL must be alive during addModule');
              seenWorkletBlobBytes = Buffer.from(await blob.arrayBuffer());
            },
          };
        }
        close() { this.state = 'closed'; return Promise.resolve(); }
      };
      globalThis.AudioWorkletNode = class {
        constructor() { this.port = { postMessage() {} }; }
        connect() {}
        disconnect() {}
      };

      const kBlob = await loadKernel();
      const sBlob = new DesktopHostShim(kBlob, { framedRo: false, manifest });
      sBlob.bootDesktop(640, 400, 1000);
      assert.equal(sBlob.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

      const wm = await sBlob.ensureCertifiedWorker('alien-files');
      assert.ok(wm && wm.booted, 'worker boot from pinned Blob URL must succeed');
      assert.equal(fetchCounts['desktop_worker.mjs'], 1, 'Sol H2: desktop_worker.mjs must be fetched ONLY ONCE');
      assert.ok(seenWorkerUrl.startsWith('blob:'), `Sol H2: new Worker must receive blob: URL, got ${seenWorkerUrl}`);
      assert.ok(seenWorkerBlobBytes && Buffer.compare(seenWorkerBlobBytes, workerPinned) === 0, 'Sol H2: Worker Blob bytes must match exact pinned bytes');
      assert.equal(resolveObjectURL(seenWorkerUrl), undefined, 'Worker Blob URL must be revoked right after boot');

      const ch = await sBlob.playSpeakerChime(660, 140);
      assert.equal(ch.ok, true);
      assert.equal(fetchCounts['desktop_worklet.mjs'], 1, 'Sol H2: desktop_worklet.mjs must be fetched ONLY ONCE');
      assert.ok(seenWorkletUrl.startsWith('blob:'), `Sol H2: audioWorklet.addModule must receive blob: URL, got ${seenWorkletUrl}`);
      assert.ok(seenWorkletBlobBytes && Buffer.compare(seenWorkletBlobBytes, workletPinned) === 0, 'Sol H2: Worklet Blob bytes must match exact pinned bytes');
      assert.equal(resolveObjectURL(seenWorkletUrl), undefined, 'Worklet Blob URL must be revoked right after addModule');
      sBlob.destroy();
    } finally {
      globalThis.Worker = origWorker;
      globalThis.fetch = origFetch;
      globalThis.AudioContext = origCtx;
      globalThis.AudioWorkletNode = origNode;
    }
  }

  // 11i (Neon M3 + Sol M1): Post-await authEpoch/SAK fencing & transactional OPFS rollback across all 4 async mutations!
  {
    const kRace = await loadKernel();
    let statusLog = [];
    const sRace = new DesktopHostShim(kRace, { framedRo: false, onStatusChange: (txt) => statusLog.push(txt) });
    sRace.bootDesktop(1280, 800, 1000);

    // Build a controllable mock OPFS directory that pauses on files_index.json writes until released.
    const backingFiles = new Map();
    let holdNextWrite = false;
    let releaseWrite = null;
    let writePaused = null;
    const mockDir = {
      async getFileHandle(name) {
        return {
          async createWritable() {
            let pendingData = null;
            return {
              async write(data) {
                pendingData = data;
                if (holdNextWrite && name === 'files_index.json') {
                  holdNextWrite = false;
                  if (writePaused) writePaused();
                  await new Promise((res) => { releaseWrite = res; });
                }
              },
              async close() { backingFiles.set(name, pendingData); },
            };
          },
        };
      },
      async removeEntry(name) { backingFiles.delete(name); },
    };
    sRace.opfs._dir = mockDir;
    sRace.opfs.backend = 'opfs';

    const runMidAwaitSak = async (label, setupFn, opFn) => {
      assert.equal(sRace.unlockWithFixture('alien-demo-unlock').lock_state, 1);
      if (setupFn) await setupFn();
      const snapItems = JSON.stringify(sRace.opfs.list());
      holdNextWrite = true;
      releaseWrite = null;
      const pausedPromise = new Promise((res) => { writePaused = res; });
      const opPromise = opFn();
      await pausedPromise;
      assert.equal(sRace.triggerSak(1).status, 'OK', `${label}: SAK must succeed mid-await`);
      const stCountAfterSak = statusLog.length;
      const stTextAfterSak = statusLog[statusLog.length - 1];
      releaseWrite();
      const res = await opPromise;
      assert.equal(res.ok, false, `${label}: mid-await SAK must fail closed`);
      assert.equal(res.code, 'ERR_STATE', `${label}: mid-await SAK must return ERR_STATE`);
      assert.equal(JSON.stringify(sRace.opfs.list()), snapItems, `${label}: in-memory OPFS items must roll back completely`);
      assert.equal(statusLog.length, stCountAfterSak, `${label}: TCB status bar must NEVER be overwritten after SAK`);
      assert.equal(statusLog[statusLog.length - 1], stTextAfterSak);
    };

    await runMidAwaitSak('createFilesEntry', null, () => sRace.createFilesEntry('raced_new.txt', 'secret'));
    await runMidAwaitSak('saveSelectedFileEdit', null, () => sRace.saveSelectedFileEdit('mutated content', 1));
    await runMidAwaitSak('deleteFilesEntry', null, () => sRace.deleteFilesEntryById(1));
    await runMidAwaitSak('captureCameraSnapshot', () => {
      const ov = sRace.openOverlay('consent_cam', 0);
      assert.equal(sRace.actOnOverlay('allow', '', ov.overlay_presented_ms + 450).cam_live, true);
    }, () => sRace.captureCameraSnapshot());
    assert.equal(backingFiles.has('blob_20.png') || [...backingFiles.keys()].some((k) => k.startsWith('blob_')), false,
      'Neon M3: rolled-back camera snapshot must remove temporary blob file from OPFS');
    sRace.destroy();
  }

  // 11c. AlienPic camera snapshot (requires consent) -> gallery persistence -> PHOTO-PICK -> verified PNG export.
  shim.destroy();
  shim = new DesktopHostShim(await loadKernel(), { framedRo: false });
  shim.bootDesktop(1280, 800, 1000);
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
  assert.equal((await shim.captureCameraSnapshot()).ok, false, 'snapshot without camera consent must fail');
  const camOv = shim.openOverlay('consent_cam', 0);
  assert.equal(shim.actOnOverlay('allow', '', camOv.overlay_presented_ms + 450).cam_live, true);
  const galBefore = shim.getPicGallery().length;
  const snap = await shim.captureCameraSnapshot();
  assert.equal(snap.ok, true);
  assert.equal(shim.getPicGallery().length, galBefore + 1, 'camera snapshot must persist into OPFS gallery');
  const phOv = shim.openOverlay('consent_photo', 0);
  const phAllow = shim.actOnOverlay('allow', 'sunrise.png', phOv.overlay_presented_ms + 450);
  assert.equal(phAllow.ok, true);
  assert.equal(phAllow.photo_granted, 'sunrise.png');
  const exp = shim.exportCurrentPng();
  assert.equal(exp.ok, true);
  assert.equal(exp.validPng, true);
  assert.ok(exp.blob instanceof Blob && exp.blob.type === 'image/png');
  assert.equal(verifyPngBytes(exp.bytes).ok, true);
  assert.equal(exp.bytes[0], 0x89); assert.equal(exp.bytes[1], 0x50); assert.equal(exp.bytes[2], 0x4e); assert.equal(exp.bytes[3], 0x47);
  assert.equal(shim.stopCamera().ok, true);

  // 11d. AlienBrowser alien://os/{shell,caps,proofs,bench}, Back/Forward history & fail-closed TabPolicy.
  const br = shim.launchApp('alien-browser');
  assert.equal(br.ok, true);
  assert.equal(shim.browserUrl, 'alien://os/shell');
  for (const u of ['alien://os/caps', 'alien://os/proofs', 'alien://os/bench']) {
    const r = shim.navigateBrowser(u);
    assert.equal(r.ok, true, `navigation to ${u} must succeed`);
    assert.equal(shim.browserUrl, u);
  }
  assert.equal(shim.browserBack().url, 'alien://os/proofs');
  assert.equal(shim.browserBack().url, 'alien://os/caps');
  assert.equal(shim.browserForward().url, 'alien://os/proofs');
  for (const bad of ['javascript:alert(1)', 'file:///etc/passwd', 'http://evil.example/', 'https://evil.example/x', 'alien://os/unknown']) {
    assert.equal(validateBrowserUrl(bad).ok, false, `TabPolicy must reject ${bad}`);
    const nr = shim.navigateBrowser(bad);
    assert.equal(nr.ok, false);
    assert.equal(nr.code, 'ERR_POLICY');
    assert.equal(shim.browserUrl, 'alien://os/proofs', `rejected ${bad} must leave active URL intact`);
    assert.match(shim.browserError, /TabPolicy/);
  }

  // 11e. Window Maximize/Restore & Snap-Left/Snap-Right clamping strictly below y=40 + atomic dom=100 SUB sync!
  const brBefore = shim.getWindows().windows.find((w) => w.sid === br.sid);
  const mx = shim.maximizeWindow(br.sid);
  assert.equal(mx.ok, true);
  assert.equal(mx.x, 0); assert.equal(mx.y, 68); assert.equal(mx.title_y, 40);
  assert.equal(mx.w, 1280); assert.equal(mx.h, 732);
  assert.ok(mx.sub_sid > 0 && mx.sub_w === 1260 && mx.sub_h === 656, 'Maximize must atomically sync dom=100 SUB');
  const sl = shim.snapWindow(br.sid, 'left');
  assert.equal(sl.ok, true);
  assert.equal(sl.x, 4); assert.equal(sl.y, 72); assert.equal(sl.title_y, 44);
  assert.equal(sl.w, 634); assert.equal(sl.h, 668);
  assert.ok(sl.sub_sid > 0 && sl.sub_w === 614 && sl.sub_h === 592, 'Snap-Left must atomically sync dom=100 SUB');
  const sr = shim.snapWindow(br.sid, 'right');
  assert.equal(sr.ok, true);
  assert.equal(sr.x, 642); assert.equal(sr.y, 72); assert.equal(sr.title_y, 44);
  assert.equal(sr.w, 634); assert.equal(sr.h, 668);
  assert.ok(sr.sub_sid > 0 && sr.sub_w === 614 && sr.sub_h === 592, 'Snap-Right must atomically sync dom=100 SUB');
  const rs = shim.restoreWindow(br.sid);
  assert.equal(rs.ok, true);
  assert.equal(rs.restored, true);
  assert.equal(rs.x, brBefore.x); assert.equal(rs.y, brBefore.y); assert.equal(rs.w, brBefore.w); assert.equal(rs.h, brBefore.h);
  // Keyboard shortcut Alt+ArrowLeft / Alt+ArrowUp and titlebar [+] toggle:
  shim.focusWindow(br.sid);
  assert.equal(shim.handleRoutedKey({ kind: 'KEY-DOWN', key: 'ArrowUp', code: 'ArrowUp', altKey: true, ctrlKey: false, repeat: false, ime: 'ordinary' }, null), true);
  assert.equal(shim.getWindows().windows.find((w) => w.sid === br.sid).w, 1280);
  const maxWin = shim.getWindows().windows.find((w) => w.sid === br.sid);
  shim.handleCanvasPointer({ kind: 'PTR-DOWN', pointerId: 1, button: 0, x: maxWin.x + maxWin.w - 40, y: maxWin.title_y + 14, viewEpoch: 1 });
  assert.equal(shim.getWindows().windows.find((w) => w.sid === br.sid).w, brBefore.w, 'titlebar [+] click must restore maximized window');

  // 11f. Telemetry HUD toggle + publish_pages.aln --out-dir / --check-dir + negative tamper/symlink/URL detection!
  const tOn = shim.toggleTelemetryHud();
  assert.equal(tOn.visible, true);
  assert.ok(tOn.fps > 0 && tOn.wasmMemMiB > 0 && tOn.activeWindows >= 1 && tOn.aosd1Short === EXPECTED_AOSD1.slice(0, 12));
  assert.equal(shim.toggleTelemetryHud().visible, false);
  shim.destroy();

  const runner = path.join(REPO_ROOT, 'build', 'alien-run');
  const pubScript = path.join(REPO_ROOT, 'examples', 'alien_os', 'desktop', 'publish_pages.aln');
  const tmpPages = fs.mkdtempSync(path.join(os.tmpdir(), 'alien_pages_e2e_'));
  try {
    const rOut = spawnSync(runner, ['--lib-dir', path.join(REPO_ROOT, 'lib'), pubScript, '--out-dir', tmpPages], {
      cwd: REPO_ROOT, encoding: 'utf8', timeout: 120000,
    });
    assert.equal(rOut.status, 0, `publish_pages --out-dir failed: ${rOut.stdout}\n${rOut.stderr}`);
    const pagesRaw = fs.readFileSync(path.join(tmpPages, 'pages_sha256.json'));
    const pagesSha = sha256Hex(pagesRaw);
    const rChk = spawnSync(runner, ['--lib-dir', path.join(REPO_ROOT, 'lib'), pubScript, '--check-dir', tmpPages, '--expected-manifest-sha256', pagesSha], {
      cwd: REPO_ROOT, encoding: 'utf8', timeout: 60000,
    });
    assert.equal(rChk.status, 0, `publish_pages --check-dir --expected-manifest-sha256 failed: ${rChk.stdout}\n${rChk.stderr}`);
    const pagesJson = JSON.parse(pagesRaw.toString('utf8'));
    assert.equal(pagesJson.aosd1_sha256, EXPECTED_AOSD1);
    assert.equal(Object.keys(pagesJson.files).length, 49);
    // Verify every relative `./*.mjs` static, side-effect, and dynamic import in the published bundle resolves to a pinned asset!
    const findRelMjsImports = (src) => {
      const out = [];
      for (const m of src.matchAll(/\b(?:import|export)\s[^'"]*?\bfrom\s+['"](\.\/[^'"]+\.mjs)['"]|\bimport\s*(?:\(\s*)?['"](\.\/[^'"]+\.mjs)['"]/g)) {
        out.push((m[1] || m[2]).slice(2));
      }
      return out;
    };
    let dynamicHits = 0;
    for (const fname of Object.keys(pagesJson.files)) {
      if (!fname.endsWith('.mjs')) continue;
      const src = fs.readFileSync(path.join(tmpPages, fname), 'utf8');
      for (const target of findRelMjsImports(src)) {
        if (target === 'desktop_wireless_bridge.mjs') dynamicHits++;
        assert.ok(Object.prototype.hasOwnProperty.call(pagesJson.files, target),
          `published ${fname} imports ./${target} which is missing from pages_sha256.json`);
      }
    }
    assert.ok(dynamicHits > 0, 'import checker must cover dynamic import("./desktop_wireless_bridge.mjs")');
    assert.deepEqual(findRelMjsImports("const x = await import('./missing_lazy.mjs'); import './missing_side.mjs';"),
      ['missing_lazy.mjs', 'missing_side.mjs'], 'negative control: unpinned dynamic/side-effect imports must be detected');

    const runCheck = (extraArgs = []) => spawnSync(runner, ['--lib-dir', path.join(REPO_ROOT, 'lib'), pubScript, '--check-dir', tmpPages, ...extraArgs], {
      cwd: REPO_ROOT, encoding: 'utf8', timeout: 30000,
    });
    const rePinFile = (fname, buf) => {
      const dg = sha256Hex(buf);
      const pj = JSON.parse(fs.readFileSync(path.join(tmpPages, 'pages_sha256.json'), 'utf8'));
      const dm = JSON.parse(fs.readFileSync(path.join(tmpPages, 'desktop_manifest.json'), 'utf8'));
      if (dm.assets_sha256 && Object.prototype.hasOwnProperty.call(dm.assets_sha256, fname)) {
        dm.assets_sha256[fname] = dg;
        dm.web_digests[fname] = dg;
        if (fname === 'desktop_worker.mjs') dm.worker_sha256 = dg;
        if (fname === 'desktop_worklet.mjs') dm.worklet_sha256 = dg;
      }
      const dmStr = JSON.stringify(dm);
      fs.writeFileSync(path.join(tmpPages, 'desktop_manifest.json'), dmStr, 'utf8');
      fs.writeFileSync(path.join(tmpPages, 'manifest.json'), dmStr, 'utf8');
      const dmBuf = Buffer.from(dmStr, 'utf8');
      pj.files[fname] = { sha256: dg, bytes: buf.length };
      pj.files['desktop_manifest.json'] = { sha256: sha256Hex(dmBuf), bytes: dmBuf.length };
      pj.files['manifest.json'] = { sha256: sha256Hex(dmBuf), bytes: dmBuf.length };
      fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), JSON.stringify(pj), 'utf8');
    };
    const restoreManifests = () => {
      fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), pagesRaw);
      fs.writeFileSync(path.join(tmpPages, 'desktop_manifest.json'), origDman);
      fs.writeFileSync(path.join(tmpPages, 'manifest.json'), origDman);
    };
    const origDman = fs.readFileSync(path.join(tmpPages, 'desktop_manifest.json'));

    // Negative 0: Wrong --expected-manifest-sha256 -> MUST fail!
    assert.notEqual(runCheck(['--expected-manifest-sha256', '0'.repeat(64)]).status, 0,
      'publish_pages --check-dir MUST reject wrong --expected-manifest-sha256');

    // Negative 1: Tamper 1 byte in desktop_host.mjs -> MUST fail!
    const hostPath = path.join(tmpPages, 'desktop_host.mjs');
    const hostOrig = fs.readFileSync(hostPath);
    fs.writeFileSync(hostPath, Buffer.concat([hostOrig, Buffer.from('\n')]));
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject tampered file');
    fs.writeFileSync(hostPath, hostOrig);

    // Negative 2: Replace desktop.css with a symlink -> MUST fail!
    const cssPath = path.join(tmpPages, 'desktop.css');
    const cssOrig = fs.readFileSync(cssPath);
    const extTarget = path.join(os.tmpdir(), `css_sym_${Date.now()}.css`);
    fs.writeFileSync(extTarget, cssOrig);
    fs.unlinkSync(cssPath);
    fs.symlinkSync(extTarget, cssPath);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject symlinks');
    fs.unlinkSync(cssPath);
    fs.unlinkSync(extTarget);
    fs.writeFileSync(cssPath, cssOrig);

    // Negative 3 (Neon M2): Whitespace-prefixed stray file " index.html" -> MUST fail via NUL-delimited find!
    const wsStray = path.join(tmpPages, ' index.html');
    fs.writeFileSync(wsStray, '<html>stray</html>', 'utf8');
    assert.notEqual(runCheck().status, 0, 'Neon M2: publish_pages --check-dir MUST reject whitespace-prefixed " index.html"');
    fs.unlinkSync(wsStray);

    // Negative 4 (Sol L1): Smuggled evil.js added to pages_sha256.json -> MUST fail exact 15-file set check!
    const evilPath = path.join(tmpPages, 'evil.js');
    const evilBuf = Buffer.from('console.log(1);\n', 'utf8');
    fs.writeFileSync(evilPath, evilBuf);
    const pjEvil = JSON.parse(pagesRaw.toString('utf8'));
    pjEvil.files['evil.js'] = { sha256: sha256Hex(evilBuf), bytes: evilBuf.length };
    fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), JSON.stringify(pjEvil), 'utf8');
    assert.notEqual(runCheck().status, 0, 'Sol L1: publish_pages --check-dir MUST reject smuggled evil.js in pages_sha256.json');
    fs.unlinkSync(evilPath);
    restoreManifests();

    // Negative 5 (Sol M3): Weakened connect-src * CSP in index.html (even re-pinned) -> MUST fail!
    const idxPath = path.join(tmpPages, 'index.html');
    const idxOrig = fs.readFileSync(idxPath);
    const idxWeakCsp = Buffer.from(idxOrig.toString('utf8').replace("connect-src 'self'", 'connect-src *'), 'utf8');
    fs.writeFileSync(idxPath, idxWeakCsp);
    rePinFile('index.html', idxWeakCsp);
    assert.notEqual(runCheck().status, 0, 'Sol M3: publish_pages --check-dir MUST reject weakened connect-src * CSP');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 6 (Opus M6): String-split URL smuggling ("https:" + "//evil.example/x.js") in desktop_host.mjs -> MUST fail!
    const hostSmug = Buffer.concat([hostOrig, Buffer.from('\nconst _s = "https:" + "//evil.example/x.js";\n', 'utf8')]);
    fs.writeFileSync(hostPath, hostSmug);
    rePinFile('desktop_host.mjs', hostSmug);
    assert.notEqual(runCheck().status, 0, 'Opus M6: publish_pages --check-dir MUST reject string-split URL smuggling');
    fs.writeFileSync(hostPath, hostOrig);
    restoreManifests();

    // Negative 7 (Opus L4): Zeroed/mismatched aosd1_sha256 across all manifests -> MUST fail live AOSD1 cross-check!
    const dmZero = JSON.parse(origDman.toString('utf8'));
    dmZero.aosd1_sha256 = '0'.repeat(64);
    dmZero.aosd1_digest = '0'.repeat(64);
    const dmZeroBuf = Buffer.from(JSON.stringify(dmZero), 'utf8');
    fs.writeFileSync(path.join(tmpPages, 'desktop_manifest.json'), dmZeroBuf);
    fs.writeFileSync(path.join(tmpPages, 'manifest.json'), dmZeroBuf);
    const pjZero = JSON.parse(pagesRaw.toString('utf8'));
    pjZero.aosd1_sha256 = '0'.repeat(64);
    pjZero.files['desktop_manifest.json'] = { sha256: sha256Hex(dmZeroBuf), bytes: dmZeroBuf.length };
    pjZero.files['manifest.json'] = { sha256: sha256Hex(dmZeroBuf), bytes: dmZeroBuf.length };
    fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), JSON.stringify(pjZero), 'utf8');
    assert.notEqual(runCheck().status, 0, 'Opus L4: publish_pages --check-dir MUST reject zeroed/mismatched aosd1_sha256');
    restoreManifests();

    // Negative 8: Inject external https:// URL into index.html (even with updated sha256) -> MUST fail!
    const idxTampered = Buffer.from(idxOrig.toString('utf8') + '\n<!-- https://evil.example/cdn.js -->\n', 'utf8');
    fs.writeFileSync(idxPath, idxTampered);
    rePinFile('index.html', idxTampered);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject external URLs even when hash-pinned');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 9: Comment-smuggled CSP in index.html (CSP wrapped in <!-- ... -->) -> MUST fail!
    const idxCommentCsp = Buffer.from(
      idxOrig.toString('utf8').replace(/<meta http-equiv="Content-Security-Policy"[^>]*>/i, (m) => `<!-- ${m} -->`),
      'utf8',
    );
    fs.writeFileSync(idxPath, idxCommentCsp);
    rePinFile('index.html', idxCommentCsp);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject comment-smuggled CSP in index.html');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 10: CSP meta tag placed AFTER a <script> tag -> MUST fail!
    const idxLateCsp = Buffer.from(
      idxOrig.toString('utf8').replace('<head>', '<head>\n  <script type="module" src="./desktop_host.mjs"></script>'),
      'utf8',
    );
    fs.writeFileSync(idxPath, idxLateCsp);
    rePinFile('index.html', idxLateCsp);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject CSP appearing after <script>');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 11 (Audit M1): 1-byte tamper in bundled alien-os-icon-dark.svg -> MUST fail!
    const svgPath = path.join(tmpPages, 'alien-os-icon-dark.svg');
    const svgOrig = fs.readFileSync(svgPath);
    fs.writeFileSync(svgPath, Buffer.concat([svgOrig, Buffer.from('\n')]));
    assert.notEqual(runCheck().status, 0, 'Audit M1: publish_pages --check-dir MUST reject tampered alien-os-icon-dark.svg');
    fs.writeFileSync(svgPath, svgOrig);

    // Negative 12 (Audit M1): Re-pinned malicious SVG with <script> + https:// URL -> MUST fail!
    const svgScript = Buffer.from(
      '<svg xmlns="http://www.w3.org/2000/svg"><script>fetch("https://evil.example/x")</script></svg>',
      'utf8',
    );
    fs.writeFileSync(svgPath, svgScript);
    rePinFile('alien-os-icon-dark.svg', svgScript);
    assert.notEqual(runCheck().status, 0, 'Audit M1: publish_pages --check-dir MUST reject re-pinned <script>/https:// in SVG');
    fs.writeFileSync(svgPath, svgOrig);
    restoreManifests();

    // Negative 13 (Audit M1): Re-pinned SVG with inline onload event handler -> MUST fail!
    const svgOnload = Buffer.from(
      '<svg xmlns="http://www.w3.org/2000/svg" onload="alert(1)"><circle cx="8" cy="8" r="4"/></svg>',
      'utf8',
    );
    fs.writeFileSync(svgPath, svgOnload);
    rePinFile('alien-os-icon-dark.svg', svgOnload);
    assert.notEqual(runCheck().status, 0, 'Audit M1: publish_pages --check-dir MUST reject inline onload handler in SVG');
    fs.writeFileSync(svgPath, svgOrig);
    restoreManifests();

    // Negative 9b: Smuggled external host in script-src (no http:// or *) -> MUST fail strict directive CSP check!
    const idxSmugScript = Buffer.from(
      idxOrig.toString('utf8').replace("script-src 'self' 'wasm-unsafe-eval' blob:", "script-src 'self' 'wasm-unsafe-eval' blob: evil.example"),
      'utf8',
    );
    fs.writeFileSync(idxPath, idxSmugScript);
    rePinFile('index.html', idxSmugScript);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject smuggled host in script-src');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 10: Smuggled external host in worker-src -> MUST fail strict directive CSP check!
    const idxSmugWorker = Buffer.from(
      idxOrig.toString('utf8').replace("worker-src 'self' blob:", "worker-src 'self' blob: evil.example"),
      'utf8',
    );
    fs.writeFileSync(idxPath, idxSmugWorker);
    rePinFile('index.html', idxSmugWorker);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject smuggled host in worker-src');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 11: Duplicate prepended connect-src directive -> MUST fail strict CSP duplicate check!
    const idxDupCsp = Buffer.from(
      idxOrig.toString('utf8').replace("connect-src 'self'", "connect-src evil.example; connect-src 'self'"),
      'utf8',
    );
    fs.writeFileSync(idxPath, idxDupCsp);
    rePinFile('index.html', idxDupCsp);
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject duplicate CSP directives');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 12: Malformed Wasm with 5-byte LEB128 u32 overflow / invalid section id > 13 -> MUST fail!
    const picWasmPath = path.join(tmpPages, 'alien_pic.wasm');
    const picWasmOrig = fs.readFileSync(picWasmPath);
    const badLebWasm = Buffer.from([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x02, 0x80, 0x80, 0x80, 0x80, 0x70]);
    fs.writeFileSync(picWasmPath, badLebWasm);
    const dmBadLeb = JSON.parse(origDman.toString('utf8'));
    dmBadLeb.workers.alien_pic.cid = sha256Hex(badLebWasm);
    dmBadLeb.workers.alien_pic.bytes = badLebWasm.length;
    const dmBadLebBuf = Buffer.from(JSON.stringify(dmBadLeb), 'utf8');
    fs.writeFileSync(path.join(tmpPages, 'desktop_manifest.json'), dmBadLebBuf);
    fs.writeFileSync(path.join(tmpPages, 'manifest.json'), dmBadLebBuf);
    const pjBadLeb = JSON.parse(pagesRaw.toString('utf8'));
    pjBadLeb.files['alien_pic.wasm'] = { sha256: sha256Hex(badLebWasm), bytes: badLebWasm.length };
    pjBadLeb.files['desktop_manifest.json'] = { sha256: sha256Hex(dmBadLebBuf), bytes: dmBadLebBuf.length };
    pjBadLeb.files['manifest.json'] = { sha256: sha256Hex(dmBadLebBuf), bytes: dmBadLebBuf.length };
    fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), JSON.stringify(pjBadLeb), 'utf8');
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject Wasm LEB128 u32 overflow');
    fs.writeFileSync(picWasmPath, picWasmOrig);
    restoreManifests();

    // Negative 12b: Wasm 1.0 section table: unknown id 14 and a duplicate type section MUST fail; a valid 5-byte LEB128 size MUST pass!
    const rePinPicWasm = (buf) => {
      fs.writeFileSync(picWasmPath, buf);
      const dmW = JSON.parse(origDman.toString('utf8'));
      dmW.workers.alien_pic.cid = sha256Hex(buf);
      dmW.workers.alien_pic.bytes = buf.length;
      const dmWBuf = Buffer.from(JSON.stringify(dmW), 'utf8');
      fs.writeFileSync(path.join(tmpPages, 'desktop_manifest.json'), dmWBuf);
      fs.writeFileSync(path.join(tmpPages, 'manifest.json'), dmWBuf);
      const pjW = JSON.parse(pagesRaw.toString('utf8'));
      pjW.files['alien_pic.wasm'] = { sha256: sha256Hex(buf), bytes: buf.length };
      pjW.files['desktop_manifest.json'] = { sha256: sha256Hex(dmWBuf), bytes: dmWBuf.length };
      pjW.files['manifest.json'] = { sha256: sha256Hex(dmWBuf), bytes: dmWBuf.length };
      fs.writeFileSync(path.join(tmpPages, 'pages_sha256.json'), JSON.stringify(pjW), 'utf8');
    };
    rePinPicWasm(Buffer.concat([picWasmOrig, Buffer.from([0x0e, 0x00])]));
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject an unknown Wasm section id 14');
    rePinPicWasm(Buffer.concat([picWasmOrig, Buffer.from([0x01, 0x01, 0x00])]));
    assert.notEqual(runCheck().status, 0, 'publish_pages --check-dir MUST reject a duplicate Wasm type section');
    rePinPicWasm(Buffer.concat([picWasmOrig, Buffer.from([0x00, 0x85, 0x80, 0x80, 0x80, 0x00, 0x04, 0x61, 0x62, 0x63, 0x64])]));
    assert.equal(runCheck().status, 0, 'publish_pages --check-dir MUST accept a valid 5-byte LEB128 custom section size');
    fs.writeFileSync(picWasmPath, picWasmOrig);
    restoreManifests();

    // Negatives 14-18: strict CSP text the browser ignores (decoy attribute, comment, after an implicit </head>, inside <html attr='...'>,
    // swallowed by a double-quoted value that a stray '"' in an <html> attribute name or unquoted value opens) -> MUST fail!
    const idxStr = idxOrig.toString('utf8');
    const cspM = idxStr.match(/<meta http-equiv="Content-Security-Policy" content="([^"]*)" \/>/);
    assert.ok(cspM, 'index.html CSP meta tag not found');
    const weakCsp = cspM[1].replace("script-src 'self'", "script-src 'self' 'unsafe-inline' evil.example");
    const cspDecoys = [
      ['data-content attribute decoy', idxStr.replace(cspM[0], `<meta http-equiv="Content-Security-Policy" data-content="${cspM[1]}" content="${weakCsp}" />`)],
      ['comment-wrapped CSP meta tag', idxStr.replace(cspM[0], `<!-- ${cspM[0]} -->`)],
      ['CSP meta tag after an implicit </head>', idxStr.replace(cspM[0], `<body>${cspM[0]}`)],
      ['CSP meta tag inside single-quoted <html> attribute', idxStr.replace(/<html lang="en">[\s\S]*?<meta http-equiv="Content-Security-Policy"[^>]*\/>/, `<html data-a='><head>${cspM[0]}'><head>`)],
      ['CSP meta tag swallowed after a stray quote in an <html> attribute name', idxStr.replace(/<html lang="en">[\s\S]*?<meta http-equiv="Content-Security-Policy"[^>]*\/>/, `<html lang="en" x"="><head>${cspM[0]}`)],
      ['CSP meta tag swallowed after a stray quote in an unquoted <html> value', idxStr.replace(/<html lang="en">[\s\S]*?<meta http-equiv="Content-Security-Policy"[^>]*\/>/, `<html lang=en" x="><head>${cspM[0]}`)],
      ['CSP that drops blob: from script-src (blocks the blob: AudioWorklet module)', idxStr.replace("script-src 'self' 'wasm-unsafe-eval' blob:", "script-src 'self' 'wasm-unsafe-eval'")],
      ['CSP that drops blob: from worker-src (blocks the blob: Worker URLs)', idxStr.replace("worker-src 'self' blob:", "worker-src 'self'")],
    ];
    for (const [label, htmlText] of cspDecoys) {
      const idxDecoy = Buffer.from(htmlText, 'utf8');
      fs.writeFileSync(idxPath, idxDecoy);
      rePinFile('index.html', idxDecoy);
      assert.notEqual(runCheck().status, 0, `publish_pages --check-dir MUST reject a ${label}`);
      fs.writeFileSync(idxPath, idxOrig);
      restoreManifests();
    }
    const idxAttrs = Buffer.from(idxStr.replace('<html lang="en">', '<html lang="en" data-theme="dark">'), 'utf8');
    fs.writeFileSync(idxPath, idxAttrs);
    rePinFile('index.html', idxAttrs);
    assert.equal(runCheck().status, 0, 'publish_pages --check-dir MUST accept canonical name="value" <html> attributes');
    fs.writeFileSync(idxPath, idxOrig);
    restoreManifests();

    // Negative 13: authEpoch bump mid-worker-boot and mid-tile-decode aborts stale async work even after re-unlock!
    const origFetch = globalThis.fetch;
    const origWorker = globalThis.Worker;
    const origAllowPath = globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__;
    let terminated = 0;
    try {
      const workerScriptBytes = fs.readFileSync(path.join(tmpPages, 'desktop_worker.mjs'));
      const wasmBytes = fs.readFileSync(path.join(tmpPages, 'alien_pic.wasm'));
      const manifestRace = {
        worker_sha256: sha256Hex(workerScriptBytes),
        workers: {
          alien_pic: { file: 'alien_pic.wasm', cid: sha256Hex(wasmBytes), min_pages: 1, max_pages: 512 },
          ui_decode: { file: 'alien_pic.wasm', cid: sha256Hex(wasmBytes), min_pages: 1, max_pages: 512 },
        },
      };
      let releaseFetch, releaseTile = null;
      const fetchGate = new Promise((res) => { releaseFetch = res; });
      let tileGate = null, tilesPosted = 0;
      globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ = true;
      globalThis.fetch = async (url) => {
        if (String(url).includes('desktop_worker.mjs')) return { ok: true, arrayBuffer: async () => workerScriptBytes.buffer.slice(workerScriptBytes.byteOffset, workerScriptBytes.byteOffset + workerScriptBytes.byteLength) };
        await fetchGate;
        return { ok: true, arrayBuffer: async () => wasmBytes.buffer.slice(wasmBytes.byteOffset, wasmBytes.byteOffset + wasmBytes.byteLength) };
      };
      // A healthy fake TC1 worker (answers boot_ok/step_ok/tile_ok), so only the authEpoch fence can stop stale work.
      globalThis.Worker = class FakeWorker {
        constructor() { this.ls = new Set(); }
        addEventListener(t, f) { if (t === 'message') this.ls.add(f); }
        removeEventListener(t, f) { if (t === 'message') this.ls.delete(f); }
        postMessage(msg) {
          if (msg.type === 'decode_tile') {
            const sendTile = () => { for (const f of this.ls) f({ data: { type: 'tile_ok', reqId: msg.reqId } }); };
            tilesPosted++;
            if (tileGate && tilesPosted > 1) tileGate.then(() => setTimeout(sendTile, 1));
            else setTimeout(sendTile, 1);
            return;
          }
          const reply = msg.type === 'boot' ? { type: 'boot_ok', cid: msg.expectedCid, memMin: 1, memMax: 512 }
            : msg.type === 'step' ? { type: 'step_ok', reqId: msg.reqId, result: {} } : null;
          if (reply) setTimeout(() => { for (const f of this.ls) f({ data: reply }); }, 1);
        }
        terminate() { terminated++; }
      };
      const kRace = await WasmDesktopKernel.fromBytes(fs.readFileSync(path.join(tmpPages, 'alien_os_desktop.wasm')));
      const sRace = new DesktopHostShim(kRace, { manifest: manifestRace });
      sRace.bootDesktop(640, 480, 1000);
      sRace.unlockWithFixture('alien-demo-unlock', 1200);
      const bootP = sRace.ensureCertifiedWorker('alien-pic');
      await new Promise((r) => setTimeout(r, 10));
      // Simulate teardown + re-unlock (authEpoch incremented while locked returns false!)
      sRace.teardownMediaAndWorkers();
      sRace.locked = false;
      releaseFetch();
      const bootRes = await bootP;
      assert.equal(bootRes, null, 'stale pre-teardown worker boot MUST return null after authEpoch bump');
      assert.equal(sRace.workers.has('alien-pic'), false, 'stale worker MUST NOT register into shim.workers');
      const freshRes = await sRace.ensureCertifiedWorker('alien-pic');
      assert.ok(freshRes && freshRes.booted && sRace.workers.has('alien-pic'), 'a fresh boot under the current authEpoch MUST succeed');
      assert.equal(terminated, 0, 'neither boot may leave a terminated worker behind');
      // Also pin decodeFilesTilesViaBridge authEpoch fence across await: tile 0 decodes before the bump, tile 1 after it!
      const pool = sRace.decoderPool, c0 = pool.completedCount, a0 = pool.abortedCount;
      tileGate = new Promise((res) => { releaseTile = res; });
      const tileP = sRace.decodeFilesTiles();
      for (let i = 0; i < 2000 && tilesPosted < 2; i++) await new Promise((r) => setTimeout(r, 1));
      assert.equal(tilesPosted, 2, 'tile 1 MUST be in flight (tile 0 decoded) before the authEpoch bump');
      sRace.authEpoch++;
      releaseTile();
      tileGate = null;
      const staleTiles = await tileP;
      assert.equal(staleTiles, 0, 'stale decodeFilesTiles MUST return 0 after authEpoch bump');
      assert.equal(sRace.decodedTiles, 0, 'stale decodeFilesTiles MUST NOT commit tiles decoded before the authEpoch bump');
      assert.deepEqual([pool.completedCount - c0, pool.abortedCount - a0], [1, 1], 'a tile_ok after the authEpoch bump MUST abort its job');
      const freshTiles = await sRace.decodeFilesTiles();
      assert.ok(freshTiles >= 1 && sRace.decodedTiles === freshTiles, 'fresh decodeFilesTiles under current authEpoch MUST succeed');
    } finally {
      globalThis.fetch = origFetch;
      globalThis.Worker = origWorker;
      globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ = origAllowPath;
    }
  } finally {
    fs.rmSync(tmpPages, { recursive: true, force: true });
  }

  // Mobile Safari EV-R regressions: no <input font-size < 16px> auto-zoom, kernel-authoritative
  // pendingHandoffKind (no locked recompose storm), rAF coalescing, and keyboard-open unlock latch.
  {
    const cssSrc = fs.readFileSync(path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop.css'), 'utf8');
    assert.match(cssSrc, /input,\s*textarea,\s*select\s*\{[^}]*font-size:\s*max\(16px,\s*1em\)/s, 'desktop.css must guard form controls at >=16px against iOS Safari auto-zoom');
    assert.match(cssSrc, /\.pass-input\s*\{[^}]*font-size:\s*16px/s, '.pass-input must specify font-size: 16px');
    assert.match(cssSrc, /\.ime-proxy\s*\{[^}]*font-size:\s*16px/s, '.ime-proxy must specify font-size: 16px');

    const kIos = await loadKernel();
    let vq = true;
    const mkView = () => ({
      visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300, dpr: 1,
      ox: 0, oy: 0, top: true, opener: false, inViewport: vq, inStage: true, identityTransform: true,
      viewEpoch: 1, qualified: vq,
    });
    const sIos = new DesktopHostShim(kIos, { measureView: mkView });
    sIos.bootDesktop(512, 300, 1000);
    assert.equal(sIos.locked, true);
    assert.equal(sIos.pendingHandoffKind, 'none', 'latched boot-locked screen must clear pendingHandoffKind');

    // H1/M3: Normal locked state + null/stale lastHandoff MUST NOT recompose on viewport events.
    let recomposeCount = 0;
    const origRecompose = sIos.recomposeViewport.bind(sIos);
    sIos.recomposeViewport = (...args) => { recomposeCount++; return origRecompose(...args); };
    sIos.lastHandoff = null;
    for (let i = 0; i < 10; i++) assert.equal(sIos.syncViewportChange(512, 300, mkView()).recomposed, false);
    sIos.lastHandoff = { ok: true, latched: false };
    vq = false;
    assert.equal(sIos.syncViewportChange(512, 300, mkView()).recomposed, false);
    vq = true;
    assert.equal(sIos.syncViewportChange(512, 300, mkView()).recomposed, false);
    assert.equal(recomposeCount, 0, 'locked screen with pendingHandoffKind=none must trigger 0 recomposes');

    // H2/M3: Keyboard-open unlock (vq=false) stays UNLOCKING-DISPLAY(4) until keyboard dismissal (vq false->true),
    // and a burst of 20 visualViewport events coalesces to 1 rAF / 1 recompose and latches Unlocked.
    vq = false;
    const uKbd = sIos.unlockWithFixture('alien-demo-unlock', 1100);
    assert.equal(uKbd.ok, true);
    assert.equal(sIos.locked, true, 'EV-R must refuse unlock latch while keyboard occludes viewport');
    assert.equal(sIos.pendingHandoffKind, 'neutral', 'kernel-authoritative pendingHandoffKind must be neutral');

    const rafQueue = [];
    const coal = createViewportSyncCoalescer(() => { sIos.syncViewportChange(512, 300, mkView()); }, (cb) => rafQueue.push(cb));
    for (let i = 0; i < 10; i++) coal.schedule();
    assert.equal(rafQueue.length, 1, 'burst of 10 events while keyboard open must coalesce to 1 rAF');
    rafQueue.shift()();
    assert.equal(recomposeCount, 0, 'unqualified viewport burst must not recompose');

    // Keyboard dismisses -> vq flips false -> true alongside burst of 20 visualViewport resize/scroll events.
    vq = true;
    for (let i = 0; i < 20; i++) coal.schedule();
    assert.equal(rafQueue.length, 1, 'burst of 20 dismiss events must coalesce to 1 rAF');
    rafQueue.shift()();
    assert.equal(recomposeCount, 1, 'false->true edge must trigger exactly 1 retry recompose');
    assert.equal(sIos.locked, false, 'EV-R neutral handoff must latch Unlocked once keyboard dismisses');
    assert.equal(sIos.pendingHandoffKind, 'none', 'pendingHandoffKind must clear after latch');
    assert.equal(sIos.launchApp('alien-files').ok, true, 'AlienFiles must launch cleanly after keyboard-dismiss latch');

    // Subsequent viewport bursts while unlocked or framed/halted must not recompose.
    const countBefore = recomposeCount;
    for (let i = 0; i < 10; i++) assert.equal(sIos.syncViewportChange(512, 300, mkView()).recomposed, false);
    assert.equal(recomposeCount, countBefore);
    // M-A: DPR change with identical clamped dimensions MUST recompose so backing store resyncs.
    const dprView = { ...mkView(), dpr: 2 };
    assert.equal(sIos.syncViewportChange(512, 300, dprView).reason, 'resize', 'DPR flip at same dims must trigger resize recompose');
    assert.equal(recomposeCount, countBefore + 1);
    assert.equal(sIos.syncViewportChange(512, 300, dprView).recomposed, false, 'steady new DPR must not re-trigger');
    sIos.latchLateFramedRo();
    const countFramed = recomposeCount;
    sIos.pendingHandoffKind = 'neutral';
    vq = false; sIos.syncViewportChange(512, 300, { ...mkView(), dpr: 2 });
    vq = true; assert.equal(sIos.syncViewportChange(512, 300, { ...mkView(), dpr: 2 }).recomposed, false, 'framedRo must exclude handoff retry');
    sIos.haltTrap('test-halt');
    assert.equal(sIos.syncViewportChange(512, 300, { ...mkView(), dpr: 2 }).recomposed, false, 'halted shim must exclude viewport sync');
    assert.equal(recomposeCount, countFramed);
    coal.cancel();
    assert.equal(coal.schedule(), false, 'cancelled coalescer must refuse further scheduling');

    // L-D: Async rAF coverage for snap0=false/snap1=true race, activeDrawId edge preservation, and 8-retry cap + reset.
    const origRaf = globalThis.requestAnimationFrame;
    const asyncQueue = [];
    globalThis.requestAnimationFrame = (cb) => { asyncQueue.push(cb); return asyncQueue.length; };
    try {
      const kAsync = await loadKernel();
      let aq = true;
      const mkAsyncView = () => ({
        visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300, dpr: 1,
        ox: 0, oy: 0, top: true, opener: false, inViewport: aq, inStage: true, identityTransform: true,
        viewEpoch: 1, qualified: aq,
      });
      let schedRef = null;
      const sAsync = new DesktopHostShim(kAsync, { measureView: mkAsyncView });
      const asyncCoal = createViewportSyncCoalescer(() => { sAsync.syncViewportChange(sAsync.curW, sAsync.curH, mkAsyncView()); }, (cb) => asyncQueue.push(cb));
      schedRef = () => asyncCoal.schedule();
      sAsync._scheduleViewportSync = schedRef;
      sAsync.bootDesktop(512, 300, 2000);
      assert.equal(asyncQueue.length, 1);
      asyncQueue.shift()();
      assert.equal(sAsync.pendingHandoffKind, 'none');

      // Race: snap0=false at unlock start, then keyboard finishes before rAF settles (snap1=true).
      aq = false;
      assert.equal(sAsync.unlockWithFixture('alien-demo-unlock', 2100).ok, true);
      assert.notEqual(sAsync.gate.activeDrawId, 0, 'draw must be in-flight before rAF');
      aq = true;
      // Edge preservation while activeDrawId !== 0: viewport sync MUST NOT cancel in-flight draw or swallow edge.
      assert.equal(sAsync.syncViewportChange(512, 300, mkAsyncView()).recomposed, false);
      assert.notEqual(sAsync.gate.activeDrawId, 0, 'in-flight draw must not be cancelled');
      // Settle rAF #1 (snap0=false, snap1=true -> sr.qualified=false -> schedules coalesced retry!).
      asyncQueue.shift()();
      assert.equal(sAsync.locked, true, 'snap0=false draw must not latch');
      assert.equal(asyncQueue.length, 1, 'snap0=false/snap1=true race must schedule 1 coalesced retry');
      // Run coalesced retry -> triggers recompose -> settles rAF #2 with both snap0=true & snap1=true -> Unlocked!
      asyncQueue.shift()();
      assert.equal(asyncQueue.length, 1);
      asyncQueue.shift()();
      assert.equal(sAsync.locked, false, 'async race retry must latch Unlocked');
      assert.equal(sAsync.pendingHandoffKind, 'none');

      // 8-retry cap + reset on dimsChanged: lock via SAK, repeatedly flip aq with snap0=false to hit cap.
      aq = false;
      sAsync.triggerSak(1);
      asyncQueue.shift()(); // initial SAK draw fails qualification
      assert.equal(sAsync.pendingHandoffKind, 'lock');
      let retries = 0;
      for (let i = 0; i < 12; i++) {
        sAsync._lastViewQualified = false;
        aq = true;
        const rSync = sAsync.syncViewportChange(512, 300, mkAsyncView());
        if (rSync.recomposed) {
          retries++;
          aq = false; // force settle to fail qualification so cap is exercised
          while (asyncQueue.length > 0) asyncQueue.shift()();
        }
      }
      assert.equal(retries, 8, 'handoff edge retry must cap at 8');
      // DPR flip at unchanged clamped dims must also reset handoff retry counter, clear overlayPress, and allow retry latch.
      sAsync.overlayPress = { id: 1 };
      aq = false;
      const rDprReset = sAsync.syncViewportChange(512, 300, { ...mkAsyncView(), dpr: 2 });
      assert.equal(rDprReset.reason, 'resize', 'DPR flip at clamped dims must report resize');
      while (asyncQueue.length > 0) asyncQueue.shift()();
      assert.equal(sAsync._handoffRetryCount, 0, 'DPR flip at clamped dims must reset handoff retry counter');
      assert.equal(sAsync.overlayPress, null, 'DPR flip at clamped dims must clear active overlayPress');
      // Exhaust 8 retries again at dpr=2, then verify dimension resize also resets and latches cleanly.
      for (let i = 0; i < 8; i++) {
        sAsync._lastViewQualified = false;
        aq = true;
        assert.equal(sAsync.syncViewportChange(512, 300, { ...mkAsyncView(), dpr: 2 }).reason, 'handoff_retry');
        aq = false;
        while (asyncQueue.length > 0) asyncQueue.shift()();
      }
      assert.equal(sAsync._handoffRetryCount, 8);
      // Resizing resets the retry counter and lets a qualified handoff latch cleanly.
      aq = true;
      const rRes = sAsync.syncViewportChange(640, 360, { ...mkAsyncView(), dpr: 2, w: 640, h: 360, backingW: 640, backingH: 360, cssW: 640, cssH: 360 });
      assert.equal(rRes.reason, 'resize');
      while (asyncQueue.length > 0) asyncQueue.shift()();
      assert.equal(sAsync._handoffRetryCount, 0, 'dimsChanged resize must reset handoff retry counter');
      assert.equal(sAsync.pendingHandoffKind, 'none', 'qualified resize must latch pending lock handoff');
      asyncCoal.cancel();
    } finally {
      globalThis.requestAnimationFrame = origRaf;
    }
  }

  console.log('[PASS] Group 11: Wave 3 modular ES split/pins, AlienFiles CRUD+OpenPic, AlienPic gallery/snap/export, AlienBrowser pages/history/TabPolicy, WM Maximize/Snap+SUB sync, Telemetry HUD, iOS Mobile Safari EV-R & publish_pages.aln OK');
}

// Group 12: Live Interactive Security Attack Lab (5 real-kernel attacks + strip parity) &
// Strictly Lazy-Loaded AlienBrowser V16 HTML5/CSS/AML Wasm32 Engine (0 cold fetch + SHA-256 + RGBA render).
async function testWave4AttackLabAndLazyBrowserV16() {
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'desktop_manifest.json'), 'utf8'));
  assert.ok(manifest.kernel && manifest.kernel.gzip_bytes <= 600000,
    `alien_os_desktop.wasm gzip must stay <= 600000 B (got ${manifest.kernel?.gzip_bytes})`);
  assert.ok(manifest.browser_v16 && manifest.browser_v16.file === 'alien_browser_v16.wasm',
    'desktop_manifest.json must pin browser_v16');
  assert.ok(manifest.browser_v16.gzip_bytes <= 550 * 1024,
    `alien_browser_v16.wasm gzip must stay <= 550 KiB (got ${manifest.browser_v16.gzip_bytes})`);

  for (const fname of ['desktop_attack_lab.mjs', 'desktop_browser_v16_bridge.mjs']) {
    const src = fs.readFileSync(path.join(DIST_DIR, fname), 'utf8');
    assert.ok(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(src), `forbidden HTML sink in ${fname}`);
    assert.ok(!/\beval\s*\(|\bnew\s+Function\b/.test(src), `forbidden dynamic code sink in ${fname}`);
    assert.equal(sha256Hex(Buffer.from(src, 'utf8')), manifest.assets_sha256[fname], `assets_sha256 mismatch for ${fname}`);
  }

  // 12a. Cold-boot zero-fetch invariant: bootVerifiedDesktop MUST NOT fetch alien_browser_v16.wasm!
  const fetchedUrls = [];
  const localFetch = async (url) => {
    fetchedUrls.push(String(url));
    const rel = String(url).replace(/^\.\//, '');
    const buf = fs.readFileSync(path.join(DIST_DIR, rel));
    return {
      ok: true,
      json: async () => JSON.parse(buf.toString('utf8')),
      arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength),
    };
  };
  const booted = await bootVerifiedDesktop({ fetchFn: localFetch, w: 1280, h: 800, nowMs: 1000 });
  assert.equal(fetchedUrls.some((u) => u.includes('alien_browser_v16.wasm')), false,
    'Cold boot MUST NOT fetch alien_browser_v16.wasm');
  assert.equal(booted.shim.browserV16.getState().loaded, false);
  assert.equal(booted.shim.browserV16.getState().fetchCount, 0);

  // 12b. Live Interactive Security Attack Lab: all 5 attacks against disposable isolated Wasm32 kernels!
  // Must leave live kernel camera, browser URL, and gesture state 100% untouched!
  const shim = booted.shim;
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
  assert.equal(shim.launchApp('alien-pic').ok, true);
  assert.equal(shim.launchApp('alien-browser').ok, true);
  assert.equal(shim.launchApp('sec-inspector').ok, true);
  // Activate live camera indicator on the live session before running Attack Lab.
  const camBefore = shim.recomposeViewport(1280, 800, { camInd: true });
  assert.equal(camBefore.ok, true);
  assert.equal(shim.camLive, true);
  const liveStatusBefore = shim.kernel.execHostCtrl({ op: 'host_status' });
  const liveBrowserUrlBefore = shim.browserUrl;
  const liveBrowserErrBefore = shim.browserError;

  assert.equal(ATTACK_SCENARIOS.length, 5);
  const report = await runAllAttackScenarios(shim);
  assert.equal(report.total, 5);
  assert.equal(report.blockedCount, 5, `expected 5/5 blocked, got ${JSON.stringify(report.results)}`);
  assert.equal(report.allBlocked, true);
  assert.equal(report.stripOk, true);

  // Verify live user session state is 100% untouched (non-mutating isolated Attack Lab)!
  const liveStatusAfter = shim.kernel.execHostCtrl({ op: 'host_status' });
  assert.equal(shim.camLive, true, 'Attack Lab MUST NOT stop live user camera');
  assert.equal(Boolean(liveStatusAfter.cam_live), Boolean(liveStatusBefore.cam_live), 'Attack Lab MUST NOT mutate live kernel cam_live');
  assert.equal(liveStatusAfter.submission_id, liveStatusBefore.submission_id, 'Attack Lab MUST NOT mutate live kernel submission_id');
  assert.equal(shim.browserUrl, liveBrowserUrlBefore, 'Attack Lab MUST NOT mutate live browserUrl');
  assert.equal(shim.browserError, liveBrowserErrBefore, 'Attack Lab MUST NOT mutate live browserError');

  const byId = Object.fromEntries(report.results.map((r) => [r.id, r]));
  assert.equal(byId['spoof-tcb-strip'].strip_digest_parity, true);
  assert.equal(byId['spoof-tcb-strip'].kernel_replies.forged.code, 'ERR_PERM');
  assert.equal(byId['rogue-camera-snap'].cam_off, true);
  assert.ok(byId['cross-domain-exfil'].provenance_rows > 0);
  assert.equal(byId['receipt-replay'].blocked, true);
  assert.equal(byId['receipt-replay'].first_burn_ok, true, 'P8 scenario MUST execute a real first receipt burn (OK)');
  assert.equal(byId['receipt-replay'].replay_blocked, true, 'P8 scenario MUST reject second replay of the burned receipt (ERR_STALE)');
  assert.equal(byId['receipt-replay'].gesture_replay_blocked, true, 'P8 scenario MUST reject replay of a burned gesture token');
  assert.equal(byId['hostile-nav'].url_preserved, true);
  assert.equal(byId['hostile-nav'].kernel_replies.js.code, 'ERR_POLICY');
  assert.equal(byId['hostile-nav'].kernel_replies.net.status, 'ERR_PERM');

  // Verify single-scenario runner also works cleanly.
  const single = await runAttackScenario(shim, 'spoof-tcb-strip');
  assert.equal(single.blocked, true);
  assert.equal(single.strip_ok, true);
  assert.equal(single.strip_digest_parity, true);

  // 12c. Lazy-Loaded AlienBrowser V16 Engine: TabPolicy, tamper rejection, and real RGBA render!
  assert.equal(validateV16LabUrl(V16_LAB_URL).ok, true);
  assert.equal(validateV16LabUrl('javascript:alert(1)').ok, false);
  assert.equal(validateV16LabUrl('file:///etc/passwd').ok, false);

  const tamperedBridge = new AlienBrowserV16Bridge({ manifest });
  const tamperRes = await tamperedBridge.loadEngine({
    manifest,
    fetchFn: async () => {
      const orig = Buffer.from(fs.readFileSync(path.join(DIST_DIR, 'alien_browser_v16.wasm')));
      orig[orig.length - 1] ^= 0xff;
      return { ok: true, arrayBuffer: async () => orig.buffer.slice(orig.byteOffset, orig.byteOffset + orig.byteLength) };
    },
  });
  assert.equal(tamperRes.ok, false, 'tampered alien_browser_v16.wasm MUST fail closed');
  assert.match(tamperRes.error, /SHA-256 mismatch/);
  assert.equal(tamperedBridge.getState().loaded, false);

  const v16Load = await shim.browserV16.loadEngine({ manifest, fetchFn: localFetch });
  assert.equal(v16Load.ok, true, `V16 load failed: ${v16Load.error}`);
  assert.equal(v16Load.cid, manifest.browser_v16.cid);
  assert.equal(shim.browserV16.getState().fetchCount, 1);

  for (const preset of V16_PRESETS) {
    const rr = shim.browserV16.renderPreset(preset.id, 320, 200, null);
    assert.equal(rr.ok, true, `V16 preset ${preset.id} failed: ${rr.error}`);
    assert.equal(rr.rgbaLen, 320 * 200 * 4);
    assert.equal(rr.audit.ok, true);
    assert.equal(rr.patch.ok, true);
    // Verify real non-uniform rendered pixels (not blank/all-zero).
    let nonZero = 0;
    for (let i = 0; i < rr.rgba.length; i += 64) { if (rr.rgba[i] !== 0) nonZero++; }
    assert.ok(nonZero > 100, `V16 preset ${preset.id} produced blank RGBA output`);
  }
  // Size-exact alien_wasm_free(ptr, len) + zero linear-memory leak across repeated renders + NaN dim guard.
  const origAlloc = shim.browserV16.e.alien_wasm_alloc;
  const origFree = shim.browserV16.e.alien_wasm_free;
  const liveAllocs = new Map();
  let freeCalls = 0;
  shim.browserV16.e = {
    ...shim.browserV16.e,
    alien_wasm_alloc: (n) => {
      const p = origAlloc(n);
      if (p > 0) liveAllocs.set(p, n);
      return p;
    },
    alien_wasm_free: (p, n) => {
      freeCalls++;
      assert.equal(typeof n, 'number', 'alien_wasm_free must pass explicit byte length');
      assert.equal(liveAllocs.get(p), n, `alien_wasm_free(ptr=${p}, n=${n}) must match allocated size ${liveAllocs.get(p)}`);
      liveAllocs.delete(p);
      return origFree(p, n);
    },
  };
  let memAfter2 = 0;
  for (let i = 0; i < 12; i++) {
    const rr = shim.browserV16.renderPreset(V16_PRESETS[i % V16_PRESETS.length].id, 480, 280, null);
    assert.equal(rr.ok, true, `V16 repeated render #${i} failed: ${rr.error}`);
    assert.equal(liveAllocs.size, 0, `V16 render #${i} leaked ${liveAllocs.size} Wasm buffer(s)`);
    if (i === 1) memAfter2 = shim.browserV16.e.memory.buffer.byteLength;
  }
  const memAfter12 = shim.browserV16.e.memory.buffer.byteLength;
  assert.ok(freeCalls >= 60, `expected >= 60 size-exact alien_wasm_free calls, got ${freeCalls}`);
  assert.ok(memAfter12 - memAfter2 <= 1024 * 1024,
    `V16 repeated renders leaked Wasm linear memory: +${memAfter12 - memAfter2} B across 10 renders`);
  const nanRender = shim.browserV16.renderPreset('grid-dashboard', Number.NaN, Number.NaN, null);
  assert.equal(nanRender.ok, true, 'NaN dimensions must fall back cleanly to 480x280');
  assert.equal(nanRender.w, 480);
  assert.equal(nanRender.h, 280);
  assert.equal(liveAllocs.size, 0, 'NaN-dim render must free all Wasm buffers');
  shim.browserV16.e = shim.browserV16.instance.exports;

  // Verify PresentationGate & qualifyView reject occluded panels (fail-closed).
  const occludedView = {
    visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300,
    dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, inStage: true,
    identityTransform: true, panelOccluded: true,
  };
  assert.equal(qualifyView(occludedView), false, 'qualifyView MUST reject panelOccluded: true');
  const occGate = new PresentationGate();
  occGate.installAuthority(1, 'ordinary', []);
  const occWr = occGate.tryWriteCut(
    { authorityGen: 1, frameClass: 'ordinary', submissionId: 1, stripVerified: true, indicators: [] },
    occludedView,
    () => { throw new Error('must not write occluded frame'); },
  );
  assert.equal(occWr.written, false);
  assert.equal(occWr.reason, 'PANEL_OCCLUDED');

  // 12d (Audit M2): Kernel-initiated watchdog/kernel_lock fence hides docked drawers and measures fresh
  // stage dims without desynchronizing curW/curH from the kernel framebuffer.
  {
    const kFence = await loadKernel();
    let drawerOpen = true;
    let hideCalls = 0;
    const sFence = new DesktopHostShim(kFence, {
      onHideDrawers: () => { hideCalls++; drawerOpen = false; },
      measureStageDims: () => (drawerOpen ? { cw: 920, ch: 760 } : { cw: 1280, ch: 760 }),
    });
    sFence.bootDesktop(920, 760, 1000);
    assert.equal(sFence.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    assert.equal(sFence.curW, 920);
    sFence.bumpUiFence('watchdog');
    assert.equal(drawerOpen, false, 'Audit M2: watchdog fence MUST hide open docked drawer');
    assert.ok(hideCalls >= 1, 'Audit M2: onHideDrawers must run on watchdog fence');
    assert.equal(sFence.curW, 1280, 'Audit M2: watchdog fence recompose MUST adopt expanded post-hide stage width');
    const fbAfterFence = sFence.kernel.readFramebufferRgba(1280, 760);
    assert.equal(fbAfterFence.length, 1280 * 760 * 4, 'Audit M2: kernel framebuffer must match 1280x760 after watchdog hide');
    sFence.destroy();
  }

  shim.destroy();
  console.log('[PASS] Group 12: Wave 4 Live Attack Lab (5/5 real-kernel denials + TCB strip parity) & Lazy AlienBrowser V16 Wasm32 Engine (0 cold fetch + SHA-256 tamper reject + 3 RGBA presets) OK');
}

// Group 13: Wave V2-1B-Shell live Wasm32 kernel + host E2E (WM 2.0, Capability Clipboard,
// host_tick watchdog gap fix, and lazy SHA-256-pinned AlienStore hybrid AOSA1 installer).
async function testWaveV21BShellWmClipStore() {
  const hostLines = fs.readFileSync(path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_host.mjs'), 'utf8').split('\n').length;
  assert.ok(hostLines < 1050, `desktop_host.mjs LOC (${hostLines}) must stay < 1050`);

  const k = await loadKernel();
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'desktop_manifest.json'), 'utf8'));
  const shim = new DesktopHostShim(k, { manifest });
  shim.bootDesktop(1280, 800, 1000);
  assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);

  // V2-COLD-0: 0 cold fetches of alien_pkg_verify.wasm on boot!
  assert.equal(shim.v2Shell.storeBridge, null, 'cold desktop boot must not instantiate DesktopStoreBridge');

  // 1. WM 2.0 authoritative TCB snap (x=4 Left, x=642 Right), DOM mouse chord + touch drag, sub-min viewport.
  const fWin = shim.launchApp('alien-files');
  const pWin = shim.launchApp('alien-pic');
  assert.equal(fWin.ok, true); assert.equal(pWin.ok, true);
  const snL = shim.v2Shell.snapWindow(fWin.sid, 'left');
  assert.equal(snL.ok, true); assert.equal(snL.x, 4); assert.equal(snL.y, 72); assert.equal(snL.w, 634); assert.equal(snL.h, 668);
  const snR = shim.v2Shell.snapWindow(pWin.sid, 'right');
  assert.equal(snR.ok, true); assert.equal(snR.x, 642); assert.equal(snR.y, 72); assert.equal(snR.w, 634); assert.equal(snR.h, 668);

  // Mouse chord release (buttons: 1 -> 5 -> pointermove(buttons: 4)) synthesizes PTR-UP(button: 0) & terminates drag!
  const norm = new InputNormalizer();
  const vw = { visible: true, w: 1280, h: 800, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, identityTransform: true };
  const e1 = norm.onPointerEvent({ type: 'pointerdown', pointerType: 'mouse', pointerId: 1, buttons: 1, button: 0, clientX: 60, clientY: 50, timeStamp: 10 }, vw, true);
  const e2 = norm.onPointerEvent({ type: 'pointerdown', pointerType: 'mouse', pointerId: 1, buttons: 5, button: 2, clientX: 65, clientY: 50, timeStamp: 20 }, vw, true);
  const e3 = norm.onPointerEvent({ type: 'pointermove', pointerType: 'mouse', pointerId: 1, buttons: 4, button: -1, clientX: 70, clientY: 50, timeStamp: 30 }, vw, true);
  assert.ok(e3.some((r) => r.kind === 'PTR-UP' && r.button === 0), 'mouse chord 5->4 must synthesize left PTR-UP(button:0)');
  const r1 = shim.v2Shell.routePointer(e1[0], fWin.sid, 1);
  assert.equal(r1.ok, true);
  const r2 = shim.v2Shell.routePointer(e2[0], fWin.sid, 1);
  assert.equal(r2.ok, true);
  const r3 = shim.v2Shell.routePointer(e3[0], fWin.sid, 1);
  assert.equal(r3.ok, true);
  // Touch drag with ev.button = -1 on MOVE must keep contact_btn = 0 held!
  const t1 = norm.onPointerEvent({ type: 'pointerdown', pointerType: 'touch', pointerId: 9, button: 0, clientX: 100, clientY: 50, timeStamp: 40 }, vw, true);
  const t2 = norm.onPointerEvent({ type: 'pointermove', pointerType: 'touch', pointerId: 9, button: -1, clientX: 120, clientY: 50, timeStamp: 50 }, vw, true);
  const rt1 = shim.v2Shell.routePointer(t1[0], fWin.sid, 1);
  const rt2 = shim.v2Shell.routePointer(t2[0], fWin.sid, 1);
  assert.equal(rt1.ok, true); assert.equal(rt2.ok, true);
  assert.equal(rt2.ingress.events[0].held_seqs.length, 1, 'touch MOVE with button=-1 must preserve held_seqs');
  assert.equal(shim.v2Shell.drainPointerQueue().ok, true);

  // Sub-minimum viewport bumps ptr_fence_gen ONLY (never session_fence_gen), then restores!
  const waSmall = shim.v2Shell.applyWorkArea(200, 100, 0);
  assert.equal(waSmall.ok, true); assert.equal(waSmall.viewport_suspended, true);
  assert.ok(waSmall.ptr_fence_gen >= 1);
  const sfgBefore = waSmall.session_fence_gen;
  const waBack = shim.v2Shell.applyWorkArea(1280, 800, 0);
  assert.equal(waBack.ok, true); assert.equal(waBack.viewport_suspended, false);
  assert.equal(waBack.session_fence_gen, sfgBefore, 'work_area sub-min must never bump session_fence_gen');

  // 2. Capability Clipboard: refuse host_ctrl impersonation; zero-oracle prompt; Root 18 burn; uniform ERR_STALE!
  const impW = k.execHostCtrl({ op: 'ui_clip_write', dom: 3, args: ['spoof', 1, 0] });
  assert.equal(impW.ok, false); assert.equal(impW.code, 'ERR_PERM');
  shim.focusWindow(fWin.sid);
  const g3 = k.execHostCtrl({ op: 'host_mint_gesture', dom: 3, gen: 1, sid: fWin.sid });
  assert.equal(g3.ok, true);
  const cw3 = shim.v2Shell.clipWrite('alien-files', 'hello-v2-clip', g3.gesture, fWin.surface_handle || 0);
  assert.equal(cw3.ok, true); assert.equal(cw3.clip_seq, undefined, 'ui_clip_write must never leak clip_seq');
  shim.focusWindow(pWin.sid);
  const crUncons = shim.v2Shell.clipRead('alien-pic', 1);
  assert.equal(crUncons.ok, false); assert.equal(crUncons.code, 'ERR_STALE', 'mode-1 failure must return uniform ERR_STALE');
  const pr6 = shim.v2Shell.clipPastePrompt(6, 1);
  assert.equal(pr6.ok, true); assert.equal(pr6.overlay_opened, true);
  assert.equal(pr6.unconfirmable, undefined, 'paste prompt must not leak unconfirmable');
  assert.equal(pr6.consent_id, undefined, 'paste prompt must not leak consent_id');
  assert.equal(pr6.action_digest, undefined, 'paste prompt must not leak action_digest');
  const pres6 = shim.v2Shell.clipPastePresent();
  assert.equal(pres6.ok, true); assert.equal(pres6.presented, true);
  // Root 6 exposure delay: premature click < 400 ms must fail ERR_TOO_EARLY!
  const mnEarly = shim.v2Shell.clipGrantMint(true);
  assert.equal(mnEarly.ok, false); assert.equal(mnEarly.code, 'ERR_TOO_EARLY');
  const tNow = Math.max(1150, k._lastNowMs || 1150);
  assert.equal(k.execHostCtrl({ op: 'host_tick', now_ms: tNow + 450, wall_ms: tNow + 450 }).ok, true);
  const mn6 = shim.v2Shell.clipGrantMint(true);
  assert.equal(mn6.ok, true); assert.equal(mn6.event, 'EV-CLIP-GRANT-READY');
  const cr6 = shim.v2Shell.clipRead('alien-pic', 1);
  assert.equal(cr6.ok, true); assert.equal(cr6.payload, 'hello-v2-clip');
  assert.equal(cr6.clip_seq, undefined, 'ui_clip_read must never leak clip_seq');
  assert.equal(cr6.merged_sinks & 2, 2); assert.equal(cr6.merged_sinks & 16, 0, 'cross-domain paste must attenuate SINK-SHARE=16');
  const cr6Rep = shim.v2Shell.clipRead('alien-pic', 1);
  assert.equal(cr6Rep.ok, false); assert.equal(cr6Rep.code, 'ERR_STALE');

  // M4: Rejected snap of dom=5 must leave BOTH dom=5 AND dom=100 SUB 100% unchanged!
  const bWin = shim.launchApp('alien-browser');
  assert.equal(bWin.ok, true);
  const wsPreSnap = shim.getWindows();
  const bPre = wsPreSnap.windows.find((w) => w.sid === bWin.sid);
  const subPre = wsPreSnap.windows.find((w) => w.dom === 100);
  const badSnap = shim.snapWindow(bWin.sid, 'left', { x: 0, y: 0, evUs: (tNow + 450) * 1000 });
  assert.equal(badSnap.ok, false, 'snap with non-titlebar hit coords must be rejected');
  const wsPostBad = shim.getWindows();
  const bPost = wsPostBad.windows.find((w) => w.sid === bWin.sid);
  const subPost = wsPostBad.windows.find((w) => w.dom === 100);
  assert.equal(bPost.w, bPre.w); assert.equal(bPost.h, bPre.h);
  if (subPre && subPost) { assert.equal(subPost.w, subPre.w); assert.equal(subPost.h, subPre.h); }

  // 3. host_tick watchdog gap pet (no false lock across 6x250ms ticks) vs real >1000ms stall FULL lock fence + onFence!
  const tBase = Math.max(tNow + 450, k._lastNowMs || 1600);
  for (let i = 1; i <= 6; i++) {
    const t = tBase + i * 250;
    const tk = k.execHostCtrl({ op: 'host_tick', now_ms: t, wall_ms: t });
    assert.equal(tk.ok, true); assert.equal(tk.watchdog_gap, false, `host_tick at ${t}ms must pet watchdog`);
    assert.equal(tk.lock_state, 1, `host_tick at ${t}ms must stay unlocked`);
  }
  const fenceReasons = [];
  const origOnFence = k.onFence;
  k.onFence = (reason, gen) => { fenceReasons.push(reason); if (origOnFence) origOnFence(reason, gen); };
  const tStall = tBase + 6 * 250 + 1400;
  const tkStall = k.execHostCtrl({ op: 'host_tick', now_ms: tStall, wall_ms: tStall });
  assert.equal(tkStall.ok, true); assert.equal(tkStall.watchdog_gap, true, '>1000ms stall must fire watchdog gap fence');
  assert.equal(tkStall.locked, true, '>1000ms stall must commit FULL lock fence');
  assert.equal(tkStall.lock_state, 3, '>1000ms stall must transition UNLOCKED -> LOCKING(3)');
  assert.ok(fenceReasons.includes('watchdog_gap'), 'host_tick watchdog_gap must emit onFence("watchdog_gap")');
  assert.equal(shim.locked, true, 'watchdog_gap fence must set shim.locked = true');

  // 4. Lazy AlienStore: default-deny consent, real ABI rejection, explicit confirmFn + >=400ms delay + TC1 Worker, tamper & uninstall!
  const k2 = await loadKernel();
  const shim2 = new DesktopHostShim(k2, { manifest });
  shim2.bootDesktop(1280, 800, 1000);
  assert.equal(shim2.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
  const pvBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_pkg_verify.wasm'));
  const pkgBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_calc.aospkg2'));
  const ancJson = fs.readFileSync(path.join(DIST_DIR, 'store_anchor.json'), 'utf8');
  let verifierLoads = 0;
  // Default (no confirmFn) MUST DENY fail-closed (zero auto-confirm!) and cleanly retire stage!
  const denyRes = await shim2.v2Shell.installPackageBytes(pkgBytes, ancJson, {
    loadWasmBytes: async () => { verifierLoads++; return pvBytes; },
  });
  assert.equal(denyRes.ok, false); assert.equal(denyRes.stage, 'consent', 'missing confirmFn must default to DENY');
  // Pre-instantiation ABI rejection for non-TC1 Wasm (minimal empty wasm module missing alien_lib_init/worker_step)!
  const badAbi = validateWorkerWasmSchema(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]), { requireStoreAbi: true, maxPages: 64 });
  assert.equal(badAbi.ok, false);
  let terminated = false;
  const instRes = await shim2.v2Shell.installPackageBytes(pkgBytes, ancJson, {
    loadWasmBytes: async () => { verifierLoads++; return pvBytes; },
    confirmFn: async () => {
      const n2 = Math.max(1150, k2._lastNowMs || 1150);
      k2.execHostCtrl({ op: 'host_tick', now_ms: n2 + 450, wall_ms: n2 + 450 });
      return true;
    },
    launchWorker: async (wasmBytes, tok) => {
      const abi = validateWorkerWasmSchema(wasmBytes, { requireStoreAbi: true, maxPages: 64 });
      assert.equal(abi.ok, true, `AlienCalc TC1 store ABI check failed: ${abi.detail || ''}`);
      const mem = new WebAssembly.Memory({ initial: abi.memMin, maximum: abi.memMax });
      const { instance } = await WebAssembly.instantiate(wasmBytes, {
        env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n },
      });
      assert.equal(Number(instance.exports.alien_lib_init()), 0);
      const calcOut = instance.exports.worker_step(400n, 260n);
      assert.ok(typeof calcOut === 'bigint', 'AlienCalc worker_step must return i64');
      return { ok: true, token_id: tok.token_id, calcOut: Number(calcOut), worker: { terminate: () => { terminated = true; } } };
    },
  });
  assert.equal(instRes.ok, true, `AlienStore install failed: ${JSON.stringify(instRes)}`);
  assert.equal(verifierLoads, 1, 'alien_pkg_verify.wasm must lazy-load exactly once');
  assert.equal(instRes.committed.dom, 65, 'denied stage reserved dom=64; next install allocates dom=65 (Root 15 monotonic)');
  assert.equal(instRes.published.published, true);
  // Duplicate relaunch while live must be refused!
  const dupRel = shim2.v2Shell.relaunchStoreApp('org.alien.calc');
  assert.equal(dupRel.ok, false); assert.equal(dupRel.code, 'ERR_STATE');

  // Tamper 1 bit in alien_calc.aospkg2 -> rejected fail-closed!
  const badPkg = new Uint8Array(pkgBytes);
  badPkg[badPkg.length - 20] ^= 0x01;
  const badRes = await shim2.v2Shell.installPackageBytes(badPkg, ancJson, { confirmFn: async () => true });
  assert.equal(badRes.ok, false, '1-bit tampered AOSPKG2 must be rejected');

  // M3: Failed uninstall (unknown app) must NOT terminate existing worker; valid uninstall terminates AFTER kernel ok!
  const badUn = shim2.v2Shell.uninstallStoreApp('org.alien.nonexistent');
  assert.equal(badUn.ok, false); assert.equal(terminated, false, 'failed uninstall must not terminate workers');

  // Lock-fence via triggerSak must fence fsSync & v2Shell (terminating live store worker) and allow verified relaunch after unlock!
  const fsEpochBeforeSak = shim2.fsSync.authEpoch;
  shim2.triggerSak(1);
  assert.ok(shim2.fsSync.authEpoch > fsEpochBeforeSak, 'triggerSak must advance fsSync.authEpoch via onLockFence');
  assert.equal(terminated, true, 'triggerSak must call v2Shell.onLockFence() and terminate live Store Worker');
  assert.equal(shim2.v2Shell.storeWorkers.size, 0);

  // Unlock and verify relaunchAndBootStoreApp checks SHA-256 BEFORE launching worker and passes computed digest to finalize!
  const tUnlock2 = Math.max(2500, (k2._lastNowMs || 2500) + 100);
  assert.equal(shim2.unlockWithFixture('alien-demo-unlock', tUnlock2).lock_state, 1);
  const calcWasmBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_calc.wasm'));
  const expectedSha = instRes.report.wasm_sha256;
  const mockTok = { token_id: 99, wasm_sha256: expectedSha, boot_id: 1, session_fence_gen: 2, reg_rev: 2, dom: 65, endpoint_gen: 2 };
  const origRelaunch = shim2.v2Shell.relaunchStoreApp.bind(shim2.v2Shell);
  const origExecCtrl = shim2.v2Shell._execCtrl.bind(shim2.v2Shell);
  shim2.v2Shell.relaunchStoreApp = () => ({ ok: true, launch_token: mockTok });
  let finalizedArgs = null;
  shim2.v2Shell._execCtrl = (op, args, extra) => {
    if (op === 'ui_store_relaunch' && args[0] === 'finalize') { finalizedArgs = args; return { ok: true, published: true }; }
    return origExecCtrl(op, args, extra);
  };
  shim2.v2Shell.storeWasmCache.clear();
  let badLaunchRan = false;
  const tamperedWasm = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]);
  const badRel = await shim2.v2Shell.relaunchAndBootStoreApp('org.alien.calc', {
    loadAppWasmBytes: async () => tamperedWasm,
    launchWorker: async () => { badLaunchRan = true; return { ok: true, worker: { terminate: () => {} } }; },
  });
  assert.equal(badRel.ok, false);
  assert.equal(badRel.code, 'ERR_INTEGRITY', 'tampered relaunch wasm must fail closed with ERR_INTEGRITY');
  assert.equal(badLaunchRan, false, 'launchWorker must NEVER execute on SHA-256 mismatch');

  let terminated2 = false;
  const goodRel = await shim2.v2Shell.relaunchAndBootStoreApp('org.alien.calc', {
    loadAppWasmBytes: async () => calcWasmBytes,
    launchWorker: async (_wb, tok) => ({ ok: true, token_id: tok.token_id, worker: { terminate: () => { terminated2 = true; } } }),
  });
  assert.equal(goodRel.ok, true, `valid relaunch must succeed: ${JSON.stringify(goodRel)}`);
  assert.equal(finalizedArgs?.[2], expectedSha, 'finalize must receive measured SHA-256 of verified bytes');
  shim2.v2Shell.relaunchStoreApp = origRelaunch;
  shim2.v2Shell._execCtrl = origExecCtrl;

  // Pending TCB consent modal must reject untrusted synthetic clicks and resolve(false) cleanly on onLockFence!
  const fakeListeners = [];
  const mkFakeEl = () => ({
    hidden: true, className: '', textContent: '', firstChild: null, children: [],
    appendChild(c) { this.children.push(c); if (!this.firstChild) this.firstChild = c; return c; },
    removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); this.firstChild = this.children[0] || null; },
    addEventListener(ev, fn) { fakeListeners.push({ ev, fn, el: this }); },
  });
  const fakeDrawer = mkFakeEl();
  const fakeDoc = { getElementById: (id) => (id === 'v2-shell-drawer' ? fakeDrawer : null), createElement: () => mkFakeEl() };
  shim2.v2Shell.bindDom(fakeDoc);
  const droppedBefore = shim2.input.droppedUntrusted;
  const pendingP = shim2.v2Shell._promptStoreConfirm({ app_id: 'org.alien.calc', app_svn: 1 }, { reserved_dom: 66 });
  for (const l of fakeListeners) l.fn({ isTrusted: false });
  assert.ok(shim2.input.droppedUntrusted > droppedBefore, 'untrusted synthetic clicks on TCB consent buttons must be dropped');
  shim2.v2Shell.onLockFence();
  assert.equal(await pendingP, false, 'onLockFence must settle pending _promptStoreConfirm Promise to false');
  assert.equal(terminated2, true, 'onLockFence must terminate relaunched Store Worker');

  const unRes = shim2.v2Shell.uninstallStoreApp('org.alien.calc');
  assert.equal(unRes.ok, true); assert.equal(unRes.dom_hwm, 65);

  // R332: installPackageBytes with BOTH _dom bound AND explicit confirmFn must still call storePresent()!
  shim2.v2Shell._dom = { doc: {}, drawer: { hidden: true } };
  const domConfirmRes = await shim2.v2Shell.installPackageBytes(pkgBytes, ancJson, {
    confirmFn: async () => {
      const n3 = Math.max(1600, k2._lastNowMs || 1600);
      k2.execHostCtrl({ op: 'host_tick', now_ms: n3 + 450, wall_ms: n3 + 450 });
      return true;
    },
    launchWorker: async (wasmBytes, tok) => ({ ok: true, token_id: tok.token_id, worker: { terminate: () => {} } }),
  });
  assert.equal(domConfirmRes.ok, true, `installPackageBytes with _dom + confirmFn must call storePresent(): ${JSON.stringify(domConfirmRes)}`);
  assert.equal(shim2.v2Shell.uninstallStoreApp('org.alien.calc').ok, true);
  shim2.v2Shell._dom = null;

  shim.destroy();
  shim2.destroy();
  console.log('[PASS] Group 13: Wave V2-1B-Shell WM 2.0 (x=4 snap, mouse chord, touch drag, sub-min), CLIP-CAP (attenuation + replay + SAK), host_tick watchdog & Lazy AlienStore (hybrid AOSPKG2 + TC1 Worker + tamper + uninstall) OK');
}

// Group 14: Wave V2-3B-Final (Canonical 8-row AOSD1 v2, AlienTerm dom=4 + ui_self_info WO11
// noninterference, MediaSlotController + lazy DesktopAdspObserver tamper fallback, Audio Monitor
// UI, dom=6 AlienPic MIC consent, and desktop_host.mjs < 1,050 LOC / worklet SHA-256 pin).
async function testWaveV23BFinal() {
  const { mountAudioMonitorPanel } = await import('../../examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs');
  const { SENSOR_CAMERA, SENSOR_MIC, SLOT_IDLE, SLOT_ACTIVE } = await import('../../examples/alien_os/desktop/web/desktop_media_bridge.mjs');

  // 1. Budgets & immutability pins
  const hostLoc = fs.readFileSync(path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_host.mjs'), 'utf8').split('\n').length - 1;
  assert.ok(hostLoc < 1050, `desktop_host.mjs must be < 1,050 LOC, got ${hostLoc}`);
  const workletSha = crypto.createHash('sha256').update(fs.readFileSync(path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_worklet.mjs'))).digest('hex');
  assert.equal(workletSha, '42211d609e815d62739c2170140a1105a6b8a295086980b17644b5b10f9525a9');
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'desktop_manifest.json'), 'utf8'));
  assert.equal(manifest.aosd1_digest, EXPECTED_AOSD1);
  assert.equal(manifest.kernel.exports.length, 20);
  assert.ok(manifest.kernel.gzip_bytes <= 385000, `kernel gz ${manifest.kernel.gzip_bytes} > 385000`);
  assert.ok(manifest.workers.alien_term.gzip_bytes <= 46080, `alien_term.wasm gz ${manifest.workers.alien_term.gzip_bytes} > 46080`);
  assert.equal(manifest.workers.alien_term.max_pages, 64);
  assert.ok(manifest.audio_dsp.gzip_bytes <= 40960, `alien_audio_dsp.unshared.wasm gz ${manifest.audio_dsp.gzip_bytes} > 40960`);
  const adspBytes = fs.readFileSync(path.join(DIST_DIR, 'alien_audio_dsp.unshared.wasm'));
  const adspMod = new WebAssembly.Module(adspBytes);
  assert.equal(WebAssembly.Module.imports(adspMod).length, 0, 'alien_audio_dsp.unshared.wasm must have 0 imports');

  // 2. Live Wasm32 AlienTerm (dom=4) + ui_self_info paired WO11 noninterference + 0 cold ADSP fetches
  let coldFetches = 0;
  const countingFetch = async (url) => {
    coldFetches++;
    return { ok: false, status: 404, arrayBuffer: async () => new ArrayBuffer(0) };
  };
  const kA = await loadKernel();
  const shimA = new DesktopHostShim(kA, { manifest, fetchImpl: countingFetch, measureViewFn: () => ({ qualified: true, w: 640, h: 400 }) });
  shimA.bootDesktop(640, 400, 1000);
  shimA.unlockWithFixture('alien-demo-unlock', 1100);
  assert.equal(coldFetches, 0, 'cold boot must perform 0 fetches of ADSP/processor assets');

  // AlienTerm MUST refuse commands when no dom=4 window is open!
  const preTerm = shimA.v2Shell.runTermCommand('eval (+ 1 1)');
  assert.equal(preTerm.ok, false);
  assert.equal(preTerm.code, 'ERR_STATE');

  const ltA = shimA.launchApp('alien-term');
  assert.equal(ltA.ok, true, 'AlienTerm (dom=4) must launch cleanly');
  const siA = shimA.v2Shell.selfInfo('alien-term');
  assert.equal(siA.ok, true);
  assert.equal(siA.self_label, 'alien-term (dom=4)');
  assert.equal('boot_id' in siA, false);
  assert.equal('fence_gen' in siA, false);
  assert.equal('display_epoch' in siA, false);

  // Paired Kernel B: different time, foreign windows (alien-files + alien-pic) launched first!
  const kB = await loadKernel();
  const shimB = new DesktopHostShim(kB, { manifest, fetchImpl: countingFetch, measureViewFn: () => ({ qualified: true, w: 640, h: 400 }) });
  shimB.bootDesktop(640, 400, 9000);
  shimB.unlockWithFixture('alien-demo-unlock', 9100);
  shimB.launchApp('alien-files');
  shimB.launchApp('alien-pic');
  const ltB = shimB.launchApp('alien-term');
  assert.equal(ltB.ok, true);
  const siB = shimB.v2Shell.selfInfo('alien-term');
  assert.deepEqual(siA, siB, 'ui_self_info must be byte-identical across foreign-domain/boot/clock variations (WO11)');

  // 3. AlienTerm command runner: real alien_term.wasm eval (+ 20 22) -> 42, div0 -> ERR_DIV0, fs ls -> ERR_PERM, lock -> hint, 3-in-60s timeout+trap ERR_BUDGET!
  const termWasmBytes = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, 'alien_term.wasm')));
  const rFs = shimA.v2Shell.runTermCommand('fs ls');
  assert.ok(rFs.output.some((l) => l.includes('ERR_PERM')), 'fs ls must fail closed ERR_PERM');
  const rEvWasm = await shimA.v2Shell.runTermCommandAsync('eval (+ 20 22)', { termWasmBytes });
  assert.equal(rEvWasm.via, 'alien_term.wasm', 'AlienTerm eval must execute inside compiled alien_term.wasm');
  assert.deepEqual(rEvWasm.output, ['42']);
  const rDivWasm = await shimA.v2Shell.runTermCommandAsync('eval (/ 1 0)', { termWasmBytes });
  assert.equal(rDivWasm.via, 'alien_term.wasm');
  assert.ok(rDivWasm.output[0].startsWith('ERR_'), 'div0 in alien_term.wasm must return ERR_*');
  const rLk = shimA.v2Shell.runTermCommand('lock');
  assert.ok(rLk.output[0].includes('Ctrl+Alt+L'));
  assert.equal(shimA.locked, false, 'AlienTerm lock command must only print hint, never trigger SAK');
  // 2 watchdog timeouts + 1 trap in 60s -> 4th eval MUST fail closed BEFORE evaluating with ERR_BUDGET!
  const tBase = 50000;
  await shimA.v2Shell.runTermCommandAsync('eval (+ 1 1)', { nowMs: tBase, simulateTimeout: true });
  await shimA.v2Shell.runTermCommandAsync('eval (+ 1 1)', { nowMs: tBase + 1000, simulateTrap: true });
  await shimA.v2Shell.runTermCommandAsync('eval (+ 1 1)', { nowMs: tBase + 2000, simulateTimeout: true });
  const rBud = await shimA.v2Shell.runTermCommandAsync('eval (+ 20 22)', { nowMs: tBase + 3000, termWasmBytes });
  assert.equal(rBud.ok, false, '4th eval within 60s after 3 restarts (timeouts+traps) must fail closed');
  assert.equal(rBud.code, 'ERR_BUDGET');
  assert.equal(rBud.out, 'ERR_BUDGET: 3 restarts in 60s exceeded');
  // Closing AlienTerm window clears transcript & refuses further commands:
  const termSid = shimA.appWindows.get('alien-term').sid;
  shimA.closeWindow(termSid);
  assert.equal(shimA.v2Shell._termLines.length, 0, 'closing alien-term must clear transcript');
  assert.equal(shimA.v2Shell.runTermCommand('help').code, 'ERR_STATE');

  // 4. Unconsented MediaSlotController MUST FAIL CLOSED (ERR_CAP_REVOKED) before real consent_mic!
  assert.equal(shimA.v2Shell.cameraSlot.sensorId, SENSOR_CAMERA);
  assert.equal(shimA.v2Shell.micSlot.sensorId, SENSOR_MIC);
  assert.equal(shimA.v2Shell.micSlot.slotState, SLOT_IDLE);
  const preAttach = await shimA.v2Shell.attachLazyAdsp();
  assert.equal(preAttach.ok, false, 'ADSP observer must refuse attachment before SLOT_ACTIVE');
  const unconsentedDirect = await shimA.v2Shell.micSlot.start({ mode: 'fixture' });
  assert.equal(unconsentedDirect.ok, false, 'unconsented micSlot.start() MUST fail closed');
  assert.equal(unconsentedDirect.code, 'ERR_CAP_REVOKED');
  const unconsentedStart = await shimA.v2Shell.startSensorSlot(SENSOR_MIC, { mode: 'fixture' });
  assert.equal(unconsentedStart.ok, false, 'unconsented startSensorSlot(4) MUST fail closed');
  assert.equal(unconsentedStart.code, 'ERR_CAP_REVOKED');
  const snapPre = shimA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC);
  assert.equal(snapPre.capGranted, false);
  assert.equal(snapPre.permitValid, 0);

  // 5. Real dom=6 AlienPic consent_mic -> real kernel CapturePermit + Root 15 -> startSensorSlot(4) -> SLOT_ACTIVE -> automatic lazy attachLazyAdsp()!
  const procBytes = fs.readFileSync(path.join(DIST_DIR, 'desktop_adsp_processor.mjs'));
  const badWasm = new Uint8Array(adspBytes);
  badWasm[badWasm.length - 1] ^= 0xff;
  const fakeDoc = {
    createElement(tag) {
      const node = {
        tagName: tag.toUpperCase(),
        style: {},
        attrs: {},
        children: [],
        textContent: '',
        setAttribute(k, v) { this.attrs[k] = String(v); },
        getAttribute(k) { return this.attrs[k]; },
        appendChild(ch) { this.children.push(ch); return ch; },
        removeChild(ch) { const i = this.children.indexOf(ch); if (i >= 0) this.children.splice(i, 1); },
        addEventListener() {},
        removeEventListener() {},
      };
      return node;
    },
  };
  const monHost = fakeDoc.createElement('div');
  shimA.v2Shell.audioMonitorUi = mountAudioMonitorPanel(monHost, { document: fakeDoc });

  shimA.launchApp('alien-pic');
  const om = shimA.openOverlay('consent_mic', 0);
  assert.equal(om.ok, true);
  // Stop auto-triggered slot cleanly first so we can assert the explicit startSensorSlot + auto lazy ADSP flow deterministically:
  const am = shimA.actOnOverlay('allow', '', om.overlay_shown_ms + 450);
  assert.equal(am.ok, true);
  assert.equal(am.mic_live, true);
  assert.deepEqual(am.indicators, ['mic']);
  // Allow microtask from actOnOverlay's startSensorSlot(4) to settle:
  await new Promise((r) => setTimeout(r, 10));
  const snapLive = shimA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC);
  assert.equal(snapLive.capGranted, true, 'real consent_mic must mint real MicCap');
  assert.equal(snapLive.root15Ok, true, 'real consent_mic must satisfy kernel Root 15');
  assert.equal(snapLive.permitValid, 1, 'real consent_mic must issue valid kernel CapturePermit');
  assert.equal(shimA.v2Shell.micSlot.slotState, SLOT_ACTIVE, 'consent_mic allow must drive micSlot to SLOT_ACTIVE');
  assert.ok(shimA.v2Shell.adspObserver !== null, 'reaching SLOT_ACTIVE must automatically invoke attachLazyAdsp()');

  // Tamper fallback on lazy ADSP -> "DSP meter unavailable" while micSlot stays SLOT_ACTIVE:
  shimA.v2Shell.micSlot._cycle.audioCtx = { audioWorklet: { addModule: async () => {} } };
  const tamperRes = await shimA.v2Shell.attachLazyAdsp({
    fetchFn: async (u) => {
      const buf = u.includes('processor') ? procBytes : badWasm;
      return { ok: true, arrayBuffer: async () => buf.buffer.slice(buf.byteOffset, buf.byteOffset + buf.byteLength) };
    },
    AudioWorkletNodeCtor: class DummyNode {},
  });
  assert.equal(tamperRes.ok, false, 'tampered ADSP wasm must be rejected');
  assert.equal(tamperRes.reason, 'wasm_digest_mismatch', 'tampered ADSP wasm must fail specifically on SHA-256 pin');
  assert.equal(tamperRes.banner, 'DSP meter unavailable');
  assert.equal(shimA.v2Shell.audioMonitorUi.getModel().dspBanner, 'DSP meter unavailable');
  assert.equal(shimA.v2Shell.micSlot.slotState, SLOT_ACTIVE, 'ADSP failure must NOT interrupt MicCap');

  // Lock fence teardown -> SLOT_IDLE + OFF + kernel permit revoked + Audio Monitor cleared:
  await shimA.v2Shell.stopSensorSlot(SENSOR_MIC, 'lock_fence');
  shimA.v2Shell.onLockFence();
  assert.equal(shimA.v2Shell.micSlot.slotState, SLOT_IDLE, 'lock fence must retire micSlot to SLOT_IDLE');
  assert.equal(shimA.v2Shell._lastAdspMeter, null);
  const snapPost = shimA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC);
  assert.equal(snapPost.permitValid, 0, 'lock fence off report must revoke kernel CapturePermit');

  // Audit regressions: kernel_lock fence in live mode MUST invoke _stopMediaAndAudio(); selectPicGallery/moveWindow/resizeWindow reject NaN & locked state:
  assert.deepEqual(shimA.selectPicGallery(Number.NaN), { ok: false, code: 'ERR_ARG' }, 'selectPicGallery(NaN) must fail closed ERR_ARG');
  assert.deepEqual(shimA.moveWindow(1, Number.NaN, 10), { ok: false, code: 'ERR_ARG' }, 'moveWindow(NaN) must fail closed ERR_ARG');
  assert.deepEqual(shimA.resizeWindow(1, Number.POSITIVE_INFINITY, 200), { ok: false, code: 'ERR_ARG' }, 'resizeWindow(Infinity) must fail closed ERR_ARG');
  let stoppedOnKernelLock = 0;
  const origStop = shimA._stopMediaAndAudio.bind(shimA);
  shimA._stopMediaAndAudio = () => { stoppedOnKernelLock += 1; return origStop(); };
  shimA.fsMode = 'live';
  shimA._onKernelFence('kernel_lock', 999);
  assert.ok(stoppedOnKernelLock >= 1, '_onKernelFence(kernel_lock) in live mode must stop active media and audio');
  shimA.triggerSak();
  assert.deepEqual(shimA.selectPicGallery(0), { ok: false, code: 'ERR_STATE' }, 'selectPicGallery must fail closed ERR_STATE while locked');

  shimA.destroy();
  shimB.destroy();
  console.log('[PASS] Group 14: Wave V2-3B-Final (8-row AOSD1, AlienTerm dom=4 + ui_self_info WO11 + 3/60s budget, real kernel CapturePermit + Root 15 + lazy ADSP tamper fallback, Audio Monitor, dom=6 MIC consent & host <1050 LOC) OK');
}

// Group 15: Deterministic seeded hostile host-IPC fuzz sequences (replayed req_id, spoofed host_token,
// out-of-order pointerId/ptr_fence_gen, truncated/tampered AOSPKG2 wires, malformed JSON & __proto__/constructor keys).
async function testSeededHostileHostIpcFuzz() {
  const { splitAospkg2Wire } = await import('../../examples/alien_os/desktop/web/desktop_v2_shell.mjs');
  const manifest = JSON.parse(fs.readFileSync(path.join(DIST_DIR, 'desktop_manifest.json'), 'utf8'));
  const pkgBytes = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, 'alien_calc.aospkg2')));
  const verWasmBytes = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, 'alien_pkg_verify.wasm')));
  const ancJson = fs.readFileSync(path.join(DIST_DIR, 'store_anchor.json'), 'utf8');
  const k = await loadKernel();
  const shim = new DesktopHostShim(k, {
    manifest,
    loadVerifierWasmBytes: async () => verWasmBytes,
    measureViewFn: () => ({ qualified: true, w: 640, h: 400 }),
  });
  try {
    assert.equal(shim.bootDesktop(640, 400, 1000).ok, true);
    assert.equal(shim.unlockWithFixture('alien-demo-unlock', 1100).lock_state, 1);
    assert.equal(shim.launchApp('alien-term').ok, true);

    // Positive control: clean AOSPKG2 fixture must pass wire split, verification & staging and reach consent!
    const cleanSplit = splitAospkg2Wire(pkgBytes);
    assert.equal(cleanSplit.ok, true, 'positive control: clean AOSPKG2 wire must split cleanly');
    let cleanReachedConsent = false;
    const cleanRes = await shim.v2Shell.installPackageBytes(pkgBytes, ancJson, {
      confirmFn: async () => { cleanReachedConsent = true; return false; },
    });
    assert.equal(cleanReachedConsent, true, 'positive control: clean AOSPKG2 must pass wire/verify/stage and reach consent');
    assert.equal(cleanRes.ok, false, 'declining consent must cleanly abort install');
    assert.equal((shim.v2Shell.listStoreApps().apps || []).length, 0, 'declined install must leave store empty');

    // Seed a known req_id=9001 for replay fuzzing.
    const baseInp = k.execHostOp('ui_host_input', ['PTR-DOWN', 20, 60, 0, 1, ''], 1120, 9001);
    assert.equal(baseInp.status, 'OK');
    const baseInputCount = k.execHostCtrl({ op: 'host_status' }).input_count;

    let seed = 0x51f2a31;
    const nextRand = () => { seed = Number((BigInt(seed) * 1103515245n + 12345n) & 0x7fffffffn); return seed; };
    const rawExecCode = (rawStr) => {
      const bytes = new TextEncoder().encode(rawStr);
      const ptr = k._allocBytes(bytes);
      try { return Number(k.e.os_k_exec(ptr, BigInt(bytes.length))); } finally { k.e.alien_wasm_free(ptr); }
    };

    const hits = [0, 0, 0, 0, 0, 0];
    const jsonHits = [0, 0, 0, 0];
    let truncHits = 0;
    let tamperHits = 0;
    let sameReplayHits = 0;
    let mutReplayHits = 0;
    let fuzzSteps = 0;
    for (let i = 0; i < 120; i++) {
      const r = nextRand();
      const rh = r >>> 8;
      const kind = i % 6;
      const iterInKind = Math.floor(i / 6);
      hits[kind]++;
      const nowMs = 1130 + i * 2;
      if (kind === 0) {
        // 1. Replayed req_id=9001: identical body deduplicates; mutated body MUST fail ERR_STATE!
        if ((iterInKind & 1) === 0) {
          const same = k.execHostOp('ui_host_input', ['PTR-DOWN', 20, 60, 0, 1, ''], nowMs, 9001);
          assert.equal(same.status, 'OK', `step ${i}: identical-body replay must deduplicate OK`);
          assert.equal(k.execHostCtrl({ op: 'host_status' }).input_count, baseInputCount);
          sameReplayHits++;
        } else {
          const mismatch = k.execHostOp('ui_host_input', ['PTR-UP', 30 + (rh % 50), 70, 0, 1, ''], nowMs, 9001);
          assert.equal(mismatch.status, 'ERR_STATE', `step ${i}: replayed req_id with mutated body must fail ERR_STATE`);
          assert.equal(k.execHostCtrl({ op: 'host_status' }).input_count, baseInputCount);
          mutReplayHits++;
        }
      } else if (kind === 1) {
        // 2. Spoofed host_token on host_ctrl and ui_host_* MUST fail ERR_PERM!
        const badTok = `spoof_${r.toString(16)}`;
        const f1 = k.execJson({ ep: 'host', host_token: badTok, host_ctrl: { op: 'host_unlock', passphrase: 'alien-demo-unlock' } });
        assert.equal(f1.code, 'ERR_PERM', `step ${i}: spoofed host_token on host_ctrl must fail ERR_PERM`);
        const f2 = k.execJson({ ep: 'host', inc: 1, dom: 'host', gen: 1, req_id: 20000 + i, host_token: badTok, body: JSON.stringify({ op: 'ui_host_sak', args: [1, 1] }) });
        assert.equal(f2.code, 'ERR_PERM', `step ${i}: spoofed host_token on ui_host_sak must fail ERR_PERM`);
      } else if (kind === 2) {
        // 3. Out-of-order / invalid pointerId & stale q_seq MUST fail closed!
        const badPid = -(rh % 32);
        const badIng = k.execHostCtrl({ op: 'ui_ptr_ingress', args: [1, badPid, 0, 0, 40, 80, 1000 + i] });
        assert.equal(badIng.ok, false, `step ${i}: non-positive pointerId=${badPid} must fail closed`);
        const staleQ = k.execHostCtrl({ op: 'ui_ptr_dispatch', args: [99999 + (rh % 100), 1, 1] });
        assert.equal(staleQ.ok, false, `step ${i}: stale q_seq must fail closed`);
      } else if (kind === 3) {
        // 4. Truncated (across full length) and bit-flipped AOSPKG2 wires MUST fail at wire/verify stage before consent!
        let confirmCalled = false;
        if ((iterInKind & 1) === 0) {
          const prefixLen = 17 + cleanSplit.manifestBytes.byteLength + cleanSplit.wasmBytes.byteLength;
          const truncLen = iterInKind === 0 ? 0 : (1 + (rh % (pkgBytes.length - 1)));
          const truncBytes = pkgBytes.subarray(0, truncLen);
          if (truncLen < prefixLen) {
            assert.equal(splitAospkg2Wire(truncBytes).ok, false, `step ${i}: prefix-truncated AOSPKG2 (${truncLen} B < ${prefixLen} B) must fail wire split`);
          }
          const res = await shim.v2Shell.installPackageBytes(truncBytes, ancJson, { confirmFn: async () => { confirmCalled = true; return true; } });
          assert.equal(res.ok, false, `step ${i}: truncated AOSPKG2 (${truncLen} B) must fail closed`);
          assert.ok(res.stage === 'wire' || res.stage === 'verify', `step ${i}: expected wire/verify rejection, got stage=${res.stage}`);
          assert.equal(confirmCalled, false, `step ${i}: consent must never fire on truncated package`);
          truncHits++;
        } else {
          const tampered = new Uint8Array(pkgBytes);
          const pos = rh % tampered.length;
          tampered[pos] ^= 0x5a;
          const res = await shim.v2Shell.installPackageBytes(tampered, ancJson, { confirmFn: async () => { confirmCalled = true; return true; } });
          assert.equal(res.ok, false, `step ${i}: tampered AOSPKG2 byte@${pos} must fail closed`);
          assert.ok(res.stage === 'wire' || res.stage === 'verify', `step ${i}: tampered package must fail at wire/verify, got stage=${res.stage}`);
          assert.ok(String(res.code || '').startsWith('ERR_'), `step ${i}: expected ERR_* code, got ${res.code}`);
          assert.equal(confirmCalled, false, `step ${i}: consent must never fire on tampered package`);
          assert.equal((shim.v2Shell.listStoreApps().apps || []).length, 0, `step ${i}: tampered package must not stage/install`);
          tamperHits++;
        }
      } else if (kind === 4) {
        // 5. All 4 malformed JSON fixtures (truncated, duplicate keys, deep nesting, non-JSON) MUST fail closed!
        const payloads = [
          '{"ep":"host","host_ctrl":',
          '{"ep":"alien-term","ep":"host","inc":1,"dom":"alien-term","gen":1,"req_id":1,"body":"{}"}',
          '{"ep":"alien-term","inc":1,"dom":"alien-term","gen":1,"req_id":1,"body":"{}","x":' + '{"a":'.repeat(28) + '1' + '}'.repeat(28) + '}',
          'not-json-at-all-\x00\x07',
        ];
        const fi = iterInKind % payloads.length;
        jsonHits[fi]++;
        const rc = rawExecCode(payloads[fi]);
        assert.ok(rc < 0, `step ${i} fixture ${fi}: malformed raw JSON must fail closed with rc < 0, got ${rc}`);
      } else {
        // 6. __proto__ / constructor pollution keys MUST fail closed with BOTH bad and valid host_token!
        const protoBad = `{"__proto__":{"polluted":true},"constructor":{"prototype":{"pwn":1}},"ep":"host","host_token":"bad","host_ctrl":{"op":"host_status","__proto__":{"x":1}}}`;
        const rcBad = rawExecCode(protoBad);
        assert.ok(rcBad < 0 || k.readHandleJson(rcBad).code === 'ERR_PERM', `step ${i}: bad-token __proto__ envelope must be rejected`);
        const authProto = k.execHostCtrl({ op: '__proto__', constructor: { prototype: { pwn: 1 } } });
        assert.equal(Boolean(authProto.ok), false, `step ${i}: authenticated __proto__ host_ctrl op must fail closed`);
        assert.ok(String(authProto.code || '').startsWith('ERR_'), `step ${i}: authenticated __proto__ must return ERR_*, got ${authProto.code}`);
        const appProto = k.execJson({
          ep: 'alien-files', inc: 1, dom: 'alien-files', gen: 1, req_id: 30000 + i,
          body: '{"op":"__proto__","args":[],"constructor":{"prototype":{"pwn":1}}}',
        });
        assert.notEqual(appProto.status, 'OK', `step ${i}: __proto__ app op must fail closed`);
        assert.equal(({}).polluted, undefined, 'Object.prototype must remain unpolluted');
        assert.equal(({}).pwn, undefined, 'Object.prototype must remain unpolluted');
      }
      // Keep watchdog petted and assert kernel stays unlocked and intact!
      if ((i % 20) === 19) {
        const tk = k.execHostCtrl({ op: 'host_tick', now_ms: nowMs + 1, wall_ms: nowMs + 1 });
        assert.equal(tk.ok, true);
      }
      fuzzSteps++;
    }

    assert.ok(hits.every((c) => c === 20), `all 6 fuzz families must execute 20 times each: ${JSON.stringify(hits)}`);
    assert.ok(jsonHits.every((c) => c === 5), `all 4 malformed JSON fixtures must execute 5 times each: ${JSON.stringify(jsonHits)}`);
    assert.ok(truncHits === 10 && tamperHits === 10, `trunc (${truncHits}) & tamper (${tamperHits}) must both run 10 times`);
    assert.ok(sameReplayHits === 10 && mutReplayHits === 10, `same (${sameReplayHits}) & mutated (${mutReplayHits}) replays must both run 10 times`);

    // Verify kernel state is completely intact after all 120 hostile fuzz steps!
    const stEnd = k.execHostCtrl({ op: 'host_status' });
    assert.equal(stEnd.ok, true);
    assert.equal(stEnd.lock_state, 1, 'kernel must remain cleanly SESSION-UNLOCKED after hostile IPC fuzz');
    assert.equal(shim.halted, false, 'host shim must remain unhalted after hostile IPC fuzz');
    const siEnd = shim.v2Shell.selfInfo('alien-term');
    assert.equal(siEnd.ok, true, 'legitimate AlienTerm ui_self_info must still succeed after hostile IPC fuzz');
    assert.equal(siEnd.self_label, 'alien-term (dom=4)');

    // Term V2 hardening regressions: fail-closed SHA-256 without crypto.subtle, post-lock fence abort, and __proto__ let binding.
    const termMod = await import('../../examples/alien_os/desktop/web/desktop_v2_term.mjs');
    assert.deepEqual(termMod.evalTermSexp('(let ((__proto__ 42)) __proto__)'), { ok: true, val: '42' });
    const origCrypto = globalThis.crypto;
    try {
      Object.defineProperty(globalThis, 'crypto', { value: {}, configurable: true });
      let threw = false;
      try {
        await termMod.loadTermWasmBytes(
          { shim: { manifest: { workers: { alien_term: { cid: '0'.repeat(64) } } } } },
          { fetchFn: async () => ({ ok: true, arrayBuffer: async () => new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]).buffer }) },
        );
      } catch (_) { threw = true; }
      assert.equal(threw, true, 'loadTermWasmBytes must fail closed when cid pin is set and crypto.subtle is absent');
    } finally { Object.defineProperty(globalThis, 'crypto', { value: origCrypto, configurable: true }); }
    let resolveTermFetch;
    const fakeTermOut = { firstChild: null, children: [], appendChild(n) { this.children.push(n); }, removeChild() {} };
    const raceShell = {
      shim: { locked: false, halted: false, framedRo: false, appWindows: new Set(['alien-term']), manifest: { workers: {} } },
      _termLines: [], _termRestarts: [], _termWorker: null, _termEpoch: 0,
      _dom: { doc: { createElement: (t) => ({ tag: t, textContent: '' }) }, termOut: fakeTermOut },
    };
    const raceP = termMod.runTermCommandAsync(raceShell, 'eval (+ 1 2)', { fetchFn: () => new Promise((r) => { resolveTermFetch = r; }) });
    raceShell.shim.locked = true; raceShell._termEpoch++; raceShell._termLines = []; resolveTermFetch({ ok: false });
    const raceRes = await raceP;
    assert.equal(raceRes.ok, false, 'runTermCommandAsync must fail closed if lock fence fires mid-eval');
    assert.equal(raceShell._termLines.length, 0); assert.equal(fakeTermOut.children.length, 0);
    // Regression (Opus W2B M1/L1): missing submission_id fails closed & domEl rejects HTML sinks.
    const coreMod = await import('../../examples/alien_os/desktop/web/desktop_core.mjs');
    const noSub = shim._installAndRender({ ok: true, fb_w: 512, fb_h: 300, authority_gen: shim.gate.authorityGen, strip_verified: true }, 'ordinary');
    assert.equal(noSub.written, false, 'missing submission_id must fail closed in PresentationGate');
    const fakeDoc = { createElement: (t) => ({ tag: t, setAttribute() {}, appendChild() {} }) };
    assert.throws(() => coreMod.domEl(fakeDoc, 'div', { innerHTML: '<b>x</b>' }), TypeError);
    assert.throws(() => coreMod.domEl(fakeDoc, 'div', { attrs: { onclick: 'alert(1)' } }), TypeError);

    console.log(`[PASS] Group 15: Seeded hostile host-IPC fuzz (${fuzzSteps} steps: all 6 families + 4 JSON fixtures + trunc/tamper + replay dedup/mismatch + auth __proto__ + V2 term hardening verified) OK`);
  } finally {
    shim.destroy();
  }
}

async function main() {
  await testBootUnlockAndSecurityGates();
  await testServiceCallsAndNegatives();
  await testWorkerSchemaCertificates();
  await testW1SingleSettlement();
  await testW6DecoderRetiringSlots();
  await testFramedWorkletInputTrap();
  await testInteractiveDesktopFlows();
  await testAdversarialAuditRegressions();
  await testResizeKeyboardAndPngSnapshot();
  await testWave2AuditRegressions();
  await testWave3ModularAppsUxAndPages();
  await testWave4AttackLabAndLazyBrowserV16();
  await testWaveV21BShellWmClipStore();
  await testWaveV23BFinal();
  await testSeededHostileHostIpcFuzz();
  const browserRan = await testRealBrowserGate();
  console.log(browserRan
    ? '[PASS] desktop_e2e_test: ALL 15 Node v24 E2E groups (incl. W1, W6, Interactive Desktop, Audit, Wave 2, Wave 3, Wave 4, Wave V2-1B-Shell, Wave V2-3B-Final & Seeded Hostile IPC Fuzz) + REAL-BROWSER Chromium gate OK'
    : '[PASS-WITH-SKIPS] desktop_e2e_test: ALL 15 Node v24 E2E groups OK; real-browser gate skipped');
}

main().catch((err) => {
  console.error('[FAIL] desktop_e2e_test:', err);
  process.exit(1);
});

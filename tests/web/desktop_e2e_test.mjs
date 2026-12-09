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
  qualifyView,
} from '../../examples/alien_os/desktop/web/desktop_host.mjs';
import {
  validateWorkerWasmSchema,
  verifyExpectedCid,
  MoveReplayWindow,
} from '../../examples/alien_os/desktop/web/desktop_worker.mjs';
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
  assert.equal(Object.keys(manifest.workers).length, 5, 'expected 5 production TC1 workers');
  console.log('[PASS] Group 3: All 5 TC1 Worker modules certified, fail-closed CID, bounded MoveReplayWindow & hostile schemas rejected');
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
  const h = sl.haltTrap('synthetic panic');
  assert.equal(h.halted, true);
  assert.equal(sl.gate.permittedClass, 'emergency');
  console.log('[PASS] Group 6: Late framed_ro, Worklet M-8, 1:1 DPR qualifyView, canvas-local pointer mapping, SAK & trap');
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

// Run the full interactive 5-step user journey on a Chromium context (used for BOTH desktop 1280x800@1x and mobile 390x844@2x).
async function runInteractiveJourney(browser, baseUrl, label, viewport, deviceScaleFactor) {
  const ctx = await browser.newContext({ viewport, deviceScaleFactor });
  const page = await ctx.newPage();
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));
  page.on('console', (m) => { if (m.type() === 'error') errors.push(m.text()); });

  await page.goto(`${baseUrl}/index.html`, { waitUntil: 'networkidle' });
  await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
  // Wait for boot rAF lock handoff to settle:
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().pending_handoff === 'none', { timeout: 10000 });

  // 1. Boot locked (lock_state === 0), exact 1:1 DPR view qualified, no mutating test harness helpers!
  const step1 = await page.evaluate(() => ({
    prodMut: typeof window.__ALIEN_DESKTOP_HOST__.unlockFixture,
    boot: window.__ALIEN_DESKTOP_HOST__.getBoot(),
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
    qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
    canvasData: document.getElementById('desktop-canvas').toDataURL(),
  }));
  assert.equal(step1.prodMut, 'undefined', `${label}: production page must not expose mutating test harness`);
  assert.equal(step1.boot.ok, true);
  assert.equal(step1.boot.aosd1_digest, EXPECTED_AOSD1);
  assert.equal(step1.status.lock_state, 0, `${label}: must boot lock_state === 0`);
  assert.equal(step1.locked, true);
  assert.equal(step1.frameClass, 'lock');
  assert.equal(step1.qualified, true, `${label}: canvas MUST qualify exact 1:1 device pixels`);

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

  // 3. Launch AlienFiles via real DOM button -> live window commits & changes canvas pixels!
  await page.click('#btn-launch-files');
  await page.waitForTimeout(100);
  const step3Canvas = await page.evaluate(() => document.getElementById('desktop-canvas').toDataURL());
  assert.notEqual(step3Canvas, step2.canvasData, `${label}: launching AlienFiles MUST change live canvas pixels`);

  // 4. Live DOM pointer click on canvas + keyboard event -> kernel receives authenticated ui_host_input!
  const beforeInputCount = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
  const box = await page.locator('#desktop-canvas').boundingBox();
  assert.ok(box && box.width > 0 && box.height > 0);
  await page.mouse.click(box.x + Math.min(80, box.width / 2), box.y + Math.min(80, box.height / 2));
  await page.keyboard.press('KeyA');
  await page.waitForTimeout(80);
  const afterInputCount = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
  assert.ok(afterInputCount >= beforeInputCount + 2, `${label}: kernel must receive authenticated ui_host_input (before=${beforeInputCount}, after=${afterInputCount})`);

  // R2 Finding 4 (Neon M2): Synthetic untrusted toolbar click on #btn-lock-sak MUST be rejected & increment droppedUntrusted!
  const beforeSynthSak = await page.evaluate(() => ({
    dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
  }));
  await page.evaluate(() => { document.getElementById('btn-lock-sak').click(); });
  const afterSynthSak = await page.evaluate(() => ({
    dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
  }));
  assert.equal(afterSynthSak.dropped, beforeSynthSak.dropped + 1, `${label}: synthetic toolbar click must increment droppedUntrusted`);
  assert.equal(afterSynthSak.locked, false, `${label}: synthetic #btn-lock-sak click must NOT lock desktop`);

  // 5. Real trusted DOM SAK click (#btn-lock-sak) -> kernel completes SAK lock fence (LOCKING 3 -> LOCKED 2), canvas repaints!
  await page.click('#btn-lock-sak');
  await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
  const step5 = await page.evaluate(() => ({
    status: window.__ALIEN_DESKTOP_HOST__.getStatus(),
    locked: window.__ALIEN_DESKTOP_HOST__.getLocked(),
    frameClass: window.__ALIEN_DESKTOP_HOST__.getFrameClass(),
    canvasData: document.getElementById('desktop-canvas').toDataURL(),
  }));
  assert.equal(step5.status.lock_state, 2, `${label}: Sol H1 SAK lock fence must reach SESSION-LOCKED (2)`);
  assert.equal(step5.locked, true);
  assert.equal(step5.frameClass, 'lock');
  assert.notEqual(step5.canvasData, step3Canvas, `${label}: SAK must repaint lock overlay`);

  // 6. R2 Finding 2 (Sol H1): Re-unlock after SAK lock -> returns cleanly to SESSION-UNLOCKED (1)!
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

  assert.deepEqual(errors, [], `${label}: unexpected console/CSP errors: ${errors.join('; ')}`);
  await ctx.close();
}

async function testRealBrowserGate() {
  const pw = await findPlaywright();
  if (!pw) {
    console.log('[SKIP] REAL-BROWSER GATE: playwright-core / Chromium not installed');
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

    // Run full 5-step interactive user journey on BOTH desktop (1280x800, dpr=1) AND mobile (390x844, dpr=2)!
    await runInteractiveJourney(browser, baseUrl, 'desktop-1280x800@1x', { width: 1280, height: 800 }, 1);
    await runInteractiveJourney(browser, baseUrl, 'mobile-390x844@2x', { width: 390, height: 844 }, 2);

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
      return { badCidRes, bootOk, dupBoot, ack1, ack2, detachedLen: frameBuf.byteLength };
    });
    assert.equal(wrkRes.badCidRes.type, 'boot_err');
    assert.equal(wrkRes.bootOk.type, 'boot_ok');
    assert.equal(wrkRes.dupBoot.type, 'boot_err');
    assert.equal(wrkRes.ack1.kind, 'copy_and_drop');
    assert.equal(wrkRes.ack1.bytes, 4096);
    assert.equal(wrkRes.ack2.kind, 'scrub_and_drop');
    assert.equal(wrkRes.detachedLen, 0);

    await page.setViewportSize({ width: 960, height: 640 });
    await page.waitForTimeout(150);
    const afterResize = await page.evaluate(() => ({
      epoch: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(),
      qualified: window.__ALIEN_DESKTOP_HOST__.getViewQualified(),
    }));
    assert.ok(afterResize.epoch > epoch0);
    assert.equal(afterResize.qualified, true);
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
    console.log('[PASS] REAL-BROWSER GATE (Headless Chromium): desktop 1280x800@1x & mobile 390x844@2x interactive journeys, exact 1:1 DPR, zero CSP errors, isTrusted, Worker CID/Transferable, resize & iframe framed_ro OK');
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
    ? '[PASS] desktop_e2e_test: ALL 6 Node v24 E2E groups (incl. W1 & W6) + REAL-BROWSER Chromium interactive gate OK'
    : '[PASS-WITH-SKIPS] desktop_e2e_test: ALL 6 Node v24 E2E groups (incl. W1 & W6) OK; real-browser gate skipped');
}

main().catch((err) => {
  console.error('[FAIL] desktop_e2e_test:', err);
  process.exit(1);
});

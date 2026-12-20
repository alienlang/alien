// tests/web/desktop_e2e_shim.mjs -- Thin Node V8 Wasm32/Worker/Worklet/DOM/Playwright runtime shim for tests/web/desktop_e2e_test.aln.
import { resolveObjectURL } from "node:buffer";
import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import {
  WasmDesktopKernel, DesktopHostShim, OpfsPhotoStore, PresentationGate,
  DecoderPoolController, InputNormalizer, qualifyView, verifyPngBytes,
  validateBrowserUrl, bootVerifiedDesktop, isLoopbackHostname,
  createViewportSyncCoalescer, ATTACK_SCENARIOS, runAttackScenario,
  runAllAttackScenarios, V16_LAB_URL, V16_PRESETS, validateV16LabUrl,
  AlienBrowserV16Bridge,
} from "../../examples/alien_os/desktop/web/desktop_host.mjs";
import {
  validateWorkerWasmSchema, verifyExpectedCid, MoveReplayWindow, encodeSyntheticSnapshotPng,
} from "../../examples/alien_os/desktop/web/desktop_worker.mjs";
import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from "../../examples/alien_os/desktop/web/desktop_worklet.mjs";
import { mountAudioMonitorPanel } from "../../examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs";
import { SENSOR_CAMERA, SENSOR_MIC, SLOT_IDLE, SLOT_ACTIVE } from "../../examples/alien_os/desktop/web/desktop_media_bridge.mjs";
import { splitAospkg2Wire } from "../../examples/alien_os/desktop/web/desktop_v2_shell.mjs";
import * as termMod from "../../examples/alien_os/desktop/web/desktop_v2_term.mjs";
import * as coreMod from "../../examples/alien_os/desktop/web/desktop_core.mjs";

const [, , DIST_DIR = "", EXPECTED_AOSD1 = ""] = process.argv;
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const SHOT_DIR = process.env.ALIEN_E2E_SCREENSHOT_DIR || "";
const SHOWCASE_DIR = process.env.ALIEN_SHOWCASE_FRAMES_DIR || "";
const canon = (o) => JSON.stringify(o && typeof o === "object" && !Array.isArray(o) ? Object.fromEntries(Object.entries(o).sort()) : o);
const sha256Hex = (b) => crypto.createHash("sha256").update(b).digest("hex");
const toAb = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const tryA = async (fn) => { try { return { ok: true, v: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e) }; } };
const tryS = (fn) => { try { return { ok: true, v: fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), name: e?.name || "", isTypeError: e instanceof TypeError }; } };

const makeLeb = (n) => { const o = []; let v = n >>> 0; do { let b = v & 0x7f; v >>>= 7; if (v) b |= 0x80; o.push(b); } while (v); return o; };
const makeStr = (s) => { const b = [...new TextEncoder().encode(s)]; return [...makeLeb(b.length), ...b]; };
const makeSec = (id, body) => [id, ...makeLeb(body.length), ...body];
function makeHostileWasm({ imports = [], definedMem = null, version = [1, 0, 0, 0] }) {
  const impE = [];
  for (const i of imports) {
    impE.push(...makeStr(i.mod), ...makeStr(i.name));
    if (i.kind === "fn") impE.push(0, 0);
    else if (i.kind === "mem") { impE.push(2, i.flags, ...makeLeb(i.min)); if (i.flags & 1) impE.push(...makeLeb(i.max)); }
  }
  const tS = makeSec(1, [1, 0x60, 0, 0]);
  const iS = imports.length ? makeSec(2, [...makeLeb(imports.length), ...impE]) : [];
  const mS = definedMem ? makeSec(5, [1, definedMem.flags, ...makeLeb(definedMem.min), ...(definedMem.max != null ? makeLeb(definedMem.max) : [])]) : [];
  return new Uint8Array([0, 97, 115, 109, ...version, ...tS, ...iS, ...mS]);
}

const loadKernel = () => WasmDesktopKernel.fromBytes(fs.readFileSync(path.join(DIST_DIR, "alien_os_desktop.wasm")));
function rawBootCode(k, s) {
  const raw = new TextEncoder().encode(s), mp = k._allocBytes(raw), op = k._allocBytes(new Uint8Array(8192));
  try { return Number(k.e.os_k_boot(7n, 0n, mp, BigInt(raw.length), op, 8192n)); }
  finally { k.e.alien_wasm_free(mp); k.e.alien_wasm_free(op); }
}
function rawExecCode(k, s) {
  const b = new TextEncoder().encode(s), p = k._allocBytes(b);
  try { return Number(k.e.os_k_exec(p, BigInt(b.length))); } finally { k.e.alien_wasm_free(p); }
}

const ops = {
  async g1() {
    const kN = await loadKernel();
    const badBoot = [
      rawBootCode(kN, '{"w":512,"h":300}'),
      rawBootCode(kN, `{"host_nonce":"${"a".repeat(63)}"}`),
      rawBootCode(kN, `{"host_nonce":"${"A".repeat(64)}"}`),
      rawBootCode(kN, `{"host_nonce":"${"g".repeat(64)}"}`),
      rawBootCode(kN, `{"host_nonce":"${"0".repeat(64)}"}`),
      rawBootCode(kN, `{"host_nonce":"${"a".repeat(64)}"}`),
      rawBootCode(kN, '{"framed_ro": true, BAD_JSON'),
    ];
    const ignOk = (await loadKernel()).boot(7, { host_nonce: "0".repeat(64) }).ok;
    const k1 = await loadKernel();
    const tokUndef = k1.hostToken === undefined && !("hostToken" in k1);
    const s1 = new DesktopHostShim(k1, { framedRo: false }), b1 = s1.bootDesktop(390, 300, 1000);
    const b1FbSha = sha256Hex(k1.readFramebufferRgba(512, 300));
    const vn = "0123456789abcdef".repeat(4);
    const rebootCodes = [rawBootCode(k1, `{"host_nonce":"${vn}"}`), rawBootCode(k1, `{"host_nonce":"${vn}","host_token":"wrong"}`)];
    const forged = [
      k1.execJson({ ep: "host", host_token: "forged", host_ctrl: { op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 } }).code,
      k1.execJson({ ep: "host", inc: 1, dom: "host", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_host_sak", args: [1, 1] }) }).code,
      k1.execJson({ ep: "alien-files", inc: 1, dom: "host", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_host_sak", args: [1, 1] }) }).code,
    ];
    const dupBoot = rawBootCode(k1, `{"host_nonce":"${vn}","framed_ro":true,"framed_ro":false}`);
    const dupExec = rawExecCode(k1, '{"ep":"alien-files","ep":"host"}');
    const pendApp = k1.execRawHandle({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 1, body: JSON.stringify({ op: "clock_now", args: [] }) });
    const fRid = k1.execRawHandle({ ep: "host", host_token: "forged", host_ctrl: { op: "host_status" } });
    const fRidCode = k1.readHandleJson(fRid).code;
    const crossInc = k1.execJson({ ep: "alien-pic", inc: 2, dom: "alien-pic", gen: 1, req_id: 2, k_read_id: pendApp }).code;
    const rLock = s1.recomposeViewport(560, 320), wf2 = s1.gate.writtenFrames;
    const badU = s1.unlockWithFixture("wrong-password", 1020);
    s1.recomposeViewport(512, 300);
    const okU = s1.unlockWithFixture("alien-demo-unlock", 1600), uLocked = s1.locked, uCls = s1.gate.permittedClass;
    const rUnl = s1.recomposeViewport(600, 340), rUnlLocked = s1.locked, rUnlCls = s1.gate.permittedClass;
    const spApp = k1.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 1, now_ms: 9999999, wall_ms: 9999999, body: JSON.stringify({ op: "clock_now", args: [] }) });
    const hRew = k1.execHostCtrl({ op: "host_tick", now_ms: 1500 }), hFwd = k1.execHostCtrl({ op: "host_tick", now_ms: 1700 });
    const cnt0 = k1.execHostCtrl({ op: "host_status" }).input_count;
    const inpOk = s1.forwardInputEvent({ kind: "PTR-DOWN", x: 24, y: 40, button: 0, viewEpoch: 1, code: "" });
    const cnt1 = k1.execHostCtrl({ op: "host_status" }).input_count;
    const inpBad = k1.execHostOp("ui_host_input", ["BOGUS_KIND", "bad"], s1._nextHostNowMs());
    const cnt2 = k1.execHostCtrl({ op: "host_status" }).input_count;
    const kR = await loadKernel(), sR = new DesktopHostShim(kR, { framedRo: false });
    sR.bootDesktop(512, 300, 1000); const rUnlLs = sR.unlockWithFixture("alien-demo-unlock", 1005).lock_state;
    const ri1 = kR.execHostOp("ui_host_input", ["PTR-DOWN", 10, 10, 0, 1, ""], 1010, 50), rc1 = kR.execHostCtrl({ op: "host_status" }).input_count;
    const ri2 = kR.execHostOp("ui_host_input", ["PTR-DOWN", 10, 10, 0, 1, ""], 1020, 50), rc2 = kR.execHostCtrl({ op: "host_status" }).input_count;
    const ri3 = kR.execHostOp("ui_host_input", ["PTR-UP", 99, 99, 0, 1, ""], 1030, 50), rc3 = kR.execHostCtrl({ op: "host_status" }).input_count;
    const sakR = s1.triggerSak(1), sakLocked = s1.locked, sakCls = s1.gate.permittedClass;
    const stSak = k1.execHostCtrl({ op: "host_status" }), reU = s1.unlockWithFixture("alien-demo-unlock");
    const reULocked = s1.locked, reUCls = s1.gate.permittedClass;
    // 3a
    const kH = await loadKernel(); kH.boot(7, { w: 512, h: 300, now_ms: 1000, framed_ro: false });
    const unlBeforeLatch = kH.execHostCtrl({ op: "host_unlock", passphrase: "alien-demo-unlock", now_ms: 1100 }).code;
    const sH = new DesktopHostShim(kH, { framedRo: false }); sH._lastHostNowMs = 1100;
    const rbL = sH.recomposeViewport(560, 320), pendH = kH.execHostCtrl({ op: "host_status" }).pending_handoff;
    const uAfterRb = sH.unlockWithFixture("alien-demo-unlock", 1200).lock_state;
    // 3b
    let vis = true; const kHi = await loadKernel();
    const sHi = new DesktopHostShim(kHi, { framedRo: false, measureView: () => { const v = { visible: vis, w: sHi.curW, h: sHi.curH, backingW: sHi.curW, backingH: sHi.curH, cssW: sHi.curW, cssH: sHi.curH, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true }; return { ...v, qualified: qualifyView(v) }; } });
    sHi.bootDesktop(512, 300, 1000); vis = false;
    const uHi = sHi.unlockWithFixture("alien-demo-unlock", 1100), hiLocked = sHi.locked;
    const stHi = kHi.execHostCtrl({ op: "host_status" }).lock_state;
    const refLockHo = kHi.execHostCtrl({ op: "host_recompose", w: 540, h: 320, lock_handoff: true }).code;
    const appUnl = kHi.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_surface_create", args: [1, 0, 390, 200, 0] }) }).status;
    vis = true; const rbN = sHi.recomposeViewport(560, 340), stRbN = kHi.execHostCtrl({ op: "host_status" }), hiLocked2 = sHi.locked;
    // 1f
    const kf = await loadKernel(), sf = new DesktopHostShim(kf, { framedRo: false });
    sf.bootDesktop(512, 300, 1000); sf.recomposeViewport(512, 300, { camInd: true, micInd: true }); sf.latchLateFramedRo(true, true);
    const frRef = [
      kf.execHostCtrl({ op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).code,
      kf.execHostOp("ui_host_sak", [1, 1]).code, kf.execHostOp("ui_host_input", ["PTR-DOWN", 10, 10, 0, 1]).code,
      kf.execHostOp("ui_host_visibility", [true]).status,
    ];
    const bf2 = kf.boot(8, { w: 512, h: 300, now_ms: 2000, framed_ro: false });
    // cam unlock
    const kC = await loadKernel(), sC = new DesktopHostShim(kC, { framedRo: false });
    sC.bootDesktop(512, 300, 1000); const camOn = sC.recomposeViewport(512, 300, { camInd: true }), wfPre = sC.gate.writtenFrames;
    const uCam = sC.unlockWithFixture("alien-demo-unlock", 1100), wfDiff = sC.gate.writtenFrames - wfPre;
    // Sol merge-audit (a)(b)(c)(d)
    const kRv = await loadKernel(), sRv = new DesktopHostShim(kRv, { framedRo: false });
    sRv.bootDesktop(512, 300, 1000); sRv.recomposeViewport(512, 300, { camInd: true, micInd: true });
    const stBf = kRv.execHostCtrl({ op: "host_status" }); sRv.latchLateFramedRo(true, true);
    const stAf = kRv.execHostCtrl({ op: "host_status" });
    const kSk = await loadKernel(), sSk = new DesktopHostShim(kSk, { framedRo: false });
    sSk.bootDesktop(512, 300, 1000); const sSkU1 = sSk.unlockWithFixture("alien-demo-unlock", 1100).ok;
    const preS1 = kSk.execHostCtrl({ op: "host_status" }), skF1 = kSk.execHostOp("ui_host_sak", [1, 1], 1200, 500).status;
    const postS1 = kSk.execHostCtrl({ op: "host_status" }), skF2 = kSk.execHostOp("ui_host_sak", [1, 1], 1250, 501).status;
    const postS2 = kSk.execHostCtrl({ op: "host_status" }), rcLk = sSk.recomposeViewport(512, 300, { lockHandoff: true }).ok;
    const lsLk = kSk.execHostCtrl({ op: "host_status" }).lock_state, sSkU2 = sSk.unlockWithFixture("alien-demo-unlock", 1300).ok;
    const ovO = kSk.execHostCtrl({ op: "host_overlay_open", mode: "launcher", ref: 0, now_ms: 1350 }).ok;
    const preRep = kSk.execHostCtrl({ op: "host_status" }), skRep = kSk.execHostOp("ui_host_sak", [1, 1], 1400, 500).status;
    const postRep = kSk.execHostCtrl({ op: "host_status" });
    const kWg = await loadKernel(), sWg = new DesktopHostShim(kWg, { framedRo: false, fsMode: "live" });
    const wgB = sWg.bootDesktop(512, 300, 1000).ok; kWg.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 1 });
    const wgI = kWg.execHostCtrl({ op: "host_fs_init_fresh", usable_bytes: 262144, fs_nonce: vn, now_ms: 1010 }).ok;
    const wgM = kWg.execHostCtrl({ op: "host_fs_export_meta", now_ms: 1015 });
    const wgMp = kWg.execHostCtrl({ op: "host_fs_mark_persisted", store_uuid_hex: wgM.store_uuid_hex, fs_boot_id: wgM.fs_boot_id, dirty_seq: wgM.dirty_seq, sha256: wgM.image_sha256 || wgM.sha256, now_ms: 1020 }).ok;
    const wgU1 = sWg.unlockWithFixture("alien-demo-unlock", 1050).ok, preWg = kWg.execHostCtrl({ op: "host_status" });
    const wgQ = kWg.execAppFs("files", 1, "afs_query", { space_id: 1 }, { nowMs: 3500 }).body.code;
    const postWg = kWg.execHostCtrl({ op: "host_status" }), rcWg = sWg.recomposeViewport(512, 300, { lockHandoff: true }).ok;
    const lsWg = kWg.execHostCtrl({ op: "host_status" }).lock_state, wgU2 = sWg.unlockWithFixture("alien-demo-unlock", 3600).ok;
    const lsWg2 = kWg.execHostCtrl({ op: "host_status" }).lock_state;
    const kSn = await loadKernel(), sSn = new DesktopHostShim(kSn, { framedRo: false });
    sSn.bootDesktop(512, 300, 1000); const ulH = kSn.execHostCtrl({ op: "host_unlock", passphrase: "alien-demo-unlock", now_ms: 1050 });
    const pendN0 = kSn.execHostCtrl({ op: "host_status" }).pending_handoff;
    const snSk = kSn.execHostOp("ui_host_sak", [1, 1], 1060, 700).status, pendN1 = kSn.execHostCtrl({ op: "host_status" }).pending_handoff;
    const rcNs = sSn.recomposeViewport(512, 300, { lockHandoff: true }).ok, lsNs = kSn.execHostCtrl({ op: "host_status" }).lock_state;
    const snU = sSn.unlockWithFixture("alien-demo-unlock", 1100).ok;
    const ovC = kSn.execHostCtrl({ op: "host_overlay_open", mode: "consent_cam", now_ms: 1200 });
    const pr1 = kSn.execHostCtrl({ op: "host_report_present", sub_id: ovC.submission_id, auth_gen: ovC.authority_gen, view_epoch: 1, verified: true, now_ms: 1210 }).ok;
    const pr2 = kSn.execHostCtrl({ op: "host_report_present", sub_id: ovC.submission_id, auth_gen: ovC.authority_gen, view_epoch: 1, verified: true, now_ms: 6210 }).ok;
    const gapAct = kSn.execHostCtrl({ op: "host_overlay_action", action: "allow", view_epoch: 1, now_ms: 6220 }).code;
    const badBytes = await tryA(() => WasmDesktopKernel.fromBytes(1024));
    return {
      badBoot, ignOk, tokUndef, b1: { ok: b1.ok, noTok: b1.host_token === undefined, aosd1: b1.aosd1_digest, ls: b1.lock_state, sv: b1.strip_verified, w: b1.fb_w, sha: b1.fb_sha256, fbSha: b1FbSha },
      rebootCodes, forged, dupBoot, dupExec, pendAppPos: pendApp > 0, fRidEven: fRid > 0 && fRid % 2 === 0, fRidCode, crossInc,
      rLockOk: rLock.ok, wf2, badUOkNull: badU.ok === null, badUCode: badU.code,
      okU: { ok: okU.ok, ls: okU.lock_state, hl: okU.handoff_latched, sv: okU.strip_verified, sha: okU.fb_sha256, locked: uLocked, cls: uCls },
      rUnl: { ok: rUnl.ok, ls: rUnl.lock_state, locked: rUnlLocked, cls: rUnlCls },
      clk: { st: spApp.status, now: spApp.result.now_ms, rew: hRew.code, fwdOk: hFwd.ok, fwdNow: hFwd.now_ms },
      inp: { st: inpOk.status, d1: cnt1 - cnt0, bad: inpBad.status, d2: cnt2 - cnt0, rUnlLs, ri1: ri1.status, rc1, ri2: ri2.status, rc2, ri3: ri3.status, rc3 },
      sak: { st: sakR.status, ls: sakR.result.lock_state, lk: sakLocked, cls: sakCls, stLs: stSak.lock_state, pend: stSak.pending_handoff, reOk: reU.ok, reLs: reU.lock_state, reLk: reULocked, reCls: reUCls },
      h3a: { unlBeforeLatch, rbOk: rbL.ok, pendH, uAfterRb },
      h3b: { ok: uHi.ok, ls: uHi.lock_state, lk: hiLocked, stHi, refLockHo, appUnl, rbOk: rbN.ok, ls2: stRbN.lock_state, pend2: stRbN.pending_handoff, lk2: hiLocked2 },
      f1: { frRef, fr: bf2.framed_ro, req: bf2.required_indicators, ind: bf2.indicators },
      cam: { req0: camOn.required_indicators, ok: uCam.ok, ls: uCam.lock_state, ind: uCam.indicators, req: uCam.required_indicators, wfDiff },
      solA: { fr: stAf.framed_ro, sa: stAf.sa_framed_ro, cl: stAf.cam_live, ml: stAf.mic_live, cUp: stAf.cam_permit_rev_gen > stBf.cam_permit_rev_gen, mUp: stAf.mic_permit_rev_gen > stBf.mic_permit_rev_gen },
      solB: { u1: sSkU1, f1: skF1, ls1: postS1.lock_state, ack1: postS1.ks_barrier_acked_fence === postS1.fence_gen, c1: postS1.cam_permit_rev_gen > preS1.cam_permit_rev_gen, m1: postS1.mic_permit_rev_gen > preS1.mic_permit_rev_gen, f2: skF2, c2: postS2.cam_permit_rev_gen > postS1.cam_permit_rev_gen, m2: postS2.mic_permit_rev_gen > postS1.mic_permit_rev_gen, rcLk, lsLk, u2: sSkU2, ovO, ov0: preRep.overlay_mode, skRep, lsR: postRep.lock_state, ovR: postRep.overlay_mode, cSame: postRep.cam_permit_rev_gen === preRep.cam_permit_rev_gen, mSame: postRep.mic_permit_rev_gen === preRep.mic_permit_rev_gen },
      solC: { wgB, wgI, wgMOk: wgM.ok, wgMp, wgU1, ls0: preWg.lock_state, wgQ, ls1: postWg.lock_state, ack: postWg.ks_barrier_acked_fence === postWg.fence_gen, cUp: postWg.cam_permit_rev_gen > preWg.cam_permit_rev_gen, mUp: postWg.mic_permit_rev_gen > preWg.mic_permit_rev_gen, rcWg, lsWg, wgU2, lsWg2 },
      solD: { ulOk: ulH.ok, ulLs: ulH.lock_state, pendN0, snSk, pendN1, rcNs, lsNs, snU, ovOk: ovC.ok, pr1, pr2, gapAct },
      badBytes,
    };
  },

  async g2() {
    const k = await loadKernel(), shim = new DesktopHostShim(k, { framedRo: false });
    shim.bootDesktop(640, 400, 1000);
    const bootFb = k.readFramebufferRgba(640, 400), unl = shim.unlockWithFixture("alien-demo-unlock", 1050);
    const fCr = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_surface_create", args: [1, 0, 390, 260, 0] }) });
    const fAck = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 2, body: JSON.stringify({ op: "ui_configure_ack", args: [fCr.result.surface_handle, fCr.result.configure_seq] }) });
    const cp = JSON.stringify({ v: 1, seq: 1, w: 390, h: 260, bg: 0x161b22ff, mh: 0, c: [["r", 192, 192, 5856, 640, 0x238636ff], ["t", 320, 352, 192, 0xffffffff, "AlienFiles Live"]] });
    const fCom = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 3, body: JSON.stringify({ op: "ui_commit", args: [fCr.result.surface_handle, 1, 1, cp] }) });
    const afterW = shim.recomposeViewport(640, 400), fbApp = k.readFramebufferRgba(640, 400);
    let ax = -1, ay = -1;
    for (let y = 56; y < 130 && ax < 0; y++) for (let x = 20; x < 380; x++) { const i = (y * 640 + x) * 4; if (fbApp[i] !== 13 || fbApp[i + 1] !== 17 || fbApp[i + 2] !== 23) { ax = x; ay = y; break; } }
    const fTile = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 4, body: JSON.stringify({ op: "ui_object_tile", args: [fCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }) });
    const appHid = k.execRawHandle({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 5, body: JSON.stringify({ op: "clock_now", args: [] }) });
    const appOk = k.readHandleJson(appHid).status, badSak = k.execHostOp("ui_host_sak", ["not-a-number"]).status, appOk2 = k.readHandleJson(appHid).status;
    const pb = k._allocBytes(new Uint8Array(1024)), probes = [];
    try { for (const g of [1000000n, 1000001n, 1000002n, 1000003n, 1n, 2n, 3n]) probes.push(Number(k.e.os_k_read(g, pb, 1024n))); } finally { k.e.alien_wasm_free(pb); }
    const crossR = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 90, k_read_id: appHid }).status;
    const hostByApp = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 91, k_read_id: 1000001 }).status;
    const defHid = k.execRawHandle({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 92, k_read_id: appHid });
    const pCr = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_surface_create", args: [1, 0, 480, 320, 0] }) });
    const pBad = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 2, body: JSON.stringify({ op: "ui_object_tile", args: [pCr.result.surface_handle, [8, 8, 64, 64], 7, 10] }) }).status;
    k.execHostCtrl({ op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 });
    const fl1 = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 3, body: JSON.stringify({ op: "net_flow_export", args: [77, 7] }) });
    const fl2 = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 4, body: JSON.stringify({ op: "net_flow_export", args: [77, 7] }) }).status;
    const iCr = k.execJson({ ep: "sec-inspector", inc: 1, dom: "sec-inspector", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_surface_create", args: [1, 0, 400, 300, 0] }) }).status;
    const iPg = k.execJson({ ep: "sec-inspector", inc: 1, dom: "sec-inspector", gen: 1, req_id: 2, body: JSON.stringify({ op: "ui_inspect", args: [1, 1, 0] }) });
    const rows = Array.isArray(iPg.result?.rows) ? iPg.result.rows.map((r) => ({ hasCid: r.cid !== undefined, hasPass: r.passphrase !== undefined })) : [];
    const deepArr = [50, 3000].map((d) => k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 10 + d, body: "[".repeat(d) + "]".repeat(d) }));
    const deepObj = [16, 22, 37].map((d) => k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 4000 + d, body: '{"a":'.repeat(d) + "1" + "}".repeat(d) }));
    const deepEnvRc = rawExecCode(k, `{"ep":"alien-files","inc":1,"dom":"alien-files","gen":1,"req_id":4100,"body":"{}","x":${'{"a":'.repeat(23)}1${"}".repeat(23)}}`);
    const sakSt = shim.triggerSak(1).status, fbSak = k.readFramebufferRgba(640, 400);
    const idx = (ay * 640 + ax) * 4, px = (fb) => [fb[idx], fb[idx + 1], fb[idx + 2]];
    const bgPx = px(bootFb), appPxRgb = px(fbApp), sakPx = px(fbSak);
    const rAfterLk = k.readHandleJson(appHid).status, rDefLk = k.readHandleJson(defHid).status;
    const kF = await loadKernel(), sF = new DesktopHostShim(kF, { framedRo: false });
    sF.bootDesktop(640, 400, 1000); sF.unlockWithFixture("alien-demo-unlock", 1050); const lfOk = sF.launchApp("alien-files").ok;
    const hidF = kF.execRawHandle({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 99, body: JSON.stringify({ op: "clock_now", args: [] }) });
    sF.latchLateFramedRo(false, false); const frPx = px(kF.readFramebufferRgba(640, 400)), frRead = kF.readHandleJson(hidF).status;
    const kQ = await loadKernel(), sQ = new DesktopHostShim(kQ, { framedRo: false });
    sQ.bootDesktop(640, 400, 1000); sQ.unlockWithFixture("alien-demo-unlock", 1050); const lqOk = sQ.launchApp("alien-files").ok;
    const hidQ = kQ.execRawHandle({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 99, body: JSON.stringify({ op: "clock_now", args: [] }) });
    kQ.execHostCtrl({ op: "host_w1_setup", draw_id: 12, quarantined: true }); sQ.recomposeViewport(640, 400);
    const qPx = px(kQ.readFramebufferRgba(640, 400)), qRead = kQ.readHandleJson(hidQ).status;
    return {
      unlOk: unl.ok, unlLs: unl.lock_state, fCrV: fCr.ui_version, fCrSt: fCr.status, fCrH: fCr.result.surface_handle > 0,
      fAckSt: fAck.status, fComSt: fCom.status, awOk: afterW.ok, fbChanged: afterW.fb_sha256 !== unl.fb_sha256,
      pxFound: ax >= 0 && ay >= 0, ftSt: fTile.status, ftAdm: fTile.result.admitted, ftNoJob: fTile.result.job_id === undefined,
      appEven: appHid > 0 && appHid % 2 === 0, appOk, badSak, appOk2, probes, crossR, hostByApp, defEven: defHid > 0 && defHid % 2 === 0,
      pCrSt: pCr.status, pBad, fl1St: fl1.status, fl1Mode: fl1.result.mode, fl2, iCr, iPgSt: iPg.status, rows,
      deepArr: deepArr.map((r) => ({ st: r.status, com: r.committed })),
      deepObj: deepObj.map((r) => ({ st: r.status, com: r.committed })), deepEnvRc,
      sakSt, bgPx, appPxRgb, sakPx, rAfterLk, rDefLk, lfOk, frPx, frRead, lqOk, qPx, qRead,
    };
  },

  async g3() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "manifest.json"), "utf8"));
    const workers = Object.entries(man.workers).map(([name, info]) => {
      const wb = fs.readFileSync(path.join(DIST_DIR, info.file)), cid = sha256Hex(wb);
      const res = validateWorkerWasmSchema(wb, { maxPages: info.max_pages, requireAllPorts: true });
      return { name, cidOk: verifyExpectedCid(info.cid, cid), ok: res.ok, imps: res.fnImports };
    });
    const badCids = [undefined, null, "not-64-hex", EXPECTED_AOSD1.toUpperCase()].map((c) => verifyExpectedCid(c, EXPECTED_AOSD1));
    const mrw = new MoveReplayWindow(256); let mrwAccepted = 0, mrwDupAccepted = 0, mrwMaxSize = 0;
    for (let i = 1; i <= 1000; i++) {
      if (mrw.tryAccept(i)) mrwAccepted++;
      if (mrw.tryAccept(i)) mrwDupAccepted++;
      if (mrw.window.size > mrwMaxSize) mrwMaxSize = mrw.window.size;
    }
    const mrwEnd = [mrw.tryAccept(1), mrw.tryAccept(500), mrw.tryAccept(900), mrw.tryAccept(1001)];
    const bp = [{ mod: "env", name: "port_exec", kind: "fn" }, { mod: "env", name: "port_read", kind: "fn" }, { mod: "env", name: "port_wait", kind: "fn" }];
    const dec = fs.readFileSync(path.join(DIST_DIR, "ui_decode.wasm"));
    const hostile = [
      validateWorkerWasmSchema(makeHostileWasm({ imports: bp, definedMem: { flags: 1, min: 1, max: 16 } })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 3, min: 16, max: 64 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 0, min: 16 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 5, min: 16, max: 64 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "port_exec", kind: "fn" }, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 64 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 64 }, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 64 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "fetch", kind: "fn" }, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 64 }] })).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 1024 }] }), { maxPages: 512 }).ok,
      validateWorkerWasmSchema(makeHostileWasm({ imports: [...bp, { mod: "env", name: "memory", kind: "mem", flags: 1, min: 16, max: 64 }], version: [2, 0, 0, 0] })).ok,
      validateWorkerWasmSchema(1024).ok, validateWorkerWasmSchema(dec, { maxPages: 65536 }).ok,
      validateWorkerWasmSchema(dec, { maxPages: 0 }).ok, validateWorkerWasmSchema([...dec]).ok,
    ];
    return { workers, badCids, mrwAccepted, mrwDupAccepted, mrwMaxSize, mrwEnd, hostile, validDec: validateWorkerWasmSchema(dec).ok };
  },

  async g4() {
    const orders = [];
    for (const ord of [["write-cut", "report", "cancelled"], ["write-cut", "cancelled", "report"]]) {
      const k = await loadKernel(); k.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
      k.execHostCtrl({ op: "host_w1_setup", draw_id: 77, quarantined: true });
      let sc = 0, okAll = true, i = 1;
      for (const st of ord) { const r = k.execHostOp("ui_host_present", st === "write-cut" ? ["write-cut", 77, true] : [st, 77], 1050 + i++ * 10); if (r.status !== "OK") okAll = false; if (r.result.settled_now === true) sc++; }
      orders.push({ okAll, sc });
    }
    const kf = await loadKernel(); kf.boot(7, { w: 390, h: 300, now_ms: 1000, framed_ro: false });
    kf.execHostCtrl({ op: "host_w1_setup", draw_id: 88, quarantined: false });
    const rw = kf.execHostOp("ui_host_present", ["write-cut", 88, true], 3500);
    const fr1 = Boolean(kf.execHostOp("ui_host_present", ["report", 88], 3520).result.settled_now);
    const fr2 = Boolean(kf.execHostOp("ui_host_present", ["cancelled", 88], 3530).result.settled_now);
    const stA = kf.execHostCtrl({ op: "host_status" });
    const pg = new PresentationGate(); pg.installAuthority(2, "ordinary", ["camera"]);
    const d1 = pg.tryWriteCut({ authorityGen: 2, frameClass: "ordinary", submissionId: 1, stripVerified: true, indicators: ["camera"] }, { w: 390, qualified: true }, () => {});
    const d2 = pg.tryWriteCut({ authorityGen: 2, frameClass: "ordinary", submissionId: 2, stripVerified: true, indicators: ["camera"] }, { w: 390, qualified: true }, () => { throw new Error("no"); });
    const s1 = pg.settleDraw(d1.drawId, "report", { w: 410, qualified: true });
    const s1Dup = pg.settleDraw(d1.drawId, "cancelled", { w: 390, qualified: true }).settledNow;
    const dBad = pg.tryWriteCut({ authorityGen: 2, frameClass: "ordinary", submissionId: 3, stripVerified: false, indicators: ["camera"] }, { w: 390, qualified: true }, () => { throw new Error("no"); });
    const pgK = new PresentationGate(); pgK.installAuthority(1, "ordinary", []);
    const dk = pgK.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 1, stripVerified: true, indicators: ["camera"] }, { w: 512, qualified: true }, () => {});
    const kPre = pgK.activeDrawId === dk.drawId, kSet = pgK.setRequiredIndicators(["camera"]), kKept = pgK.activeDrawId === dk.drawId;
    const dBusy = pgK.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 2, stripVerified: true, indicators: ["camera"] }, { w: 512, qualified: true }, () => { throw new Error("no"); });
    const sk = pgK.settleDraw(dk.drawId, "report", { w: 512, qualified: true });
    const pgT = new PresentationGate(); pgT.installAuthority(2, "ordinary", []);
    const td1 = pgT.tryWriteCut({ authorityGen: 2, frameClass: "ordinary", submissionId: 1, stripVerified: true, indicators: [] }, { w: 390, qualified: true }, () => {});
    pgT.installAuthority(3, "teardown", ["camera"]);
    const tAct = pgT.activeDrawId, tSc1 = pgT.settledCount.get(td1.drawId);
    const td2 = pgT.tryWriteCut({ authorityGen: 3, frameClass: "teardown", submissionId: 2, stripVerified: true, indicators: ["camera"] }, { w: 390, qualified: true }, () => {});
    const tS1 = pgT.settleDraw(td1.drawId, "report", { w: 390, qualified: true }).settledNow, tS2 = pgT.settleDraw(td2.drawId, "report", { w: 390, qualified: true }).settledNow;
    const pgS = new PresentationGate();
    const sInv = pgS.installAuthority(1, "invalid_class", []), sOrd = pgS.installAuthority(1, "ordinary", []);
    const dEmp = pgS.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 1, stripVerified: true, indicators: [] }, {}, () => {});
    const empQ = pgS.settleDraw(dEmp.drawId, "report", {}).qualified;
    const dNoC = pgS.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 2, stripVerified: true, indicators: [] }, { w: 512, qualified: true }, () => {});
    const escOk = pgS.setRequiredIndicators(["camera"]), escSc = pgS.settledCount.get(dNoC.drawId);
    const dWC = pgS.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 3, stripVerified: true, indicators: ["camera"] }, { w: 512, qualified: true }, () => {});
    pgS.settleDraw(dWC.drawId, "report", { w: 512, qualified: true });
    const dStr = pgS.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 4, stripVerified: true, indicators: "xcameray" }, { w: 512, qualified: true }, () => { throw new Error("no"); });
    pgS.settleDraw(dStr.drawId, "cancelled", { w: 512, qualified: true });
    const dInf = pgS.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: Infinity, stripVerified: true, indicators: ["camera"] }, { w: 512, qualified: true }, () => { throw new Error("no"); });
    pgS.settleDraw(dInf.drawId, "cancelled", { w: 512, qualified: true });
    return {
      orders, fr: { st: rw.status, rec: rw.result.recorded, fr1, fr2, pds: stA.pending_draw_settled, qs: stA.qstate },
      pg: { w1: d1.written, w2: d2.written, r2: d2.reason, s1Now: s1.settledNow, s1Q: s1.qualified, s1Dup, bW: dBad.written, bR: dBad.reason },
      keep: { w: dk.written, kPre, kSet, kKept, bW: dBusy.written, bR: dBusy.reason, skNow: sk.settledNow, skQ: sk.qualified },
      take: { w1: td1.written, tAct, tSc1, w2: td2.written, tS1, tS2 },
      strict: { sInv, sOrd, empQ, escOk, escSc, wC: dWC.written, sW: dStr.written, sR: dStr.reason, iW: dInf.written },
    };
  },

  async g5() {
    const wb = fs.readFileSync(path.join(DIST_DIR, "ui_decode.wasm"));
    const sc = validateWorkerWasmSchema(wb, { maxPages: 512, requireAllPorts: true }), mod = await WebAssembly.compile(wb);
    const pool = new DecoderPoolController(2), t0 = performance.now(); let allOk = true;
    for (let t = 1; t <= 64; t++) {
      if (!pool.startJob(t)) allOk = false;
      const mem = new WebAssembly.Memory({ initial: sc.memMin, maximum: sc.memMax });
      const ins = await WebAssembly.instantiate(mod, { env: { memory: mem, port_exec: (o, a) => o * 10n + a, port_read: (s) => s + 1n, port_wait: (x) => x } });
      ins.exports.alien_lib_init();
      if (!(Number(ins.exports.worker_step(192n, 192n)) > 0) || !pool.completeJob(t) || pool.retiringSlots !== 0) allOk = false;
    }
    const ms = performance.now() - t0, done = pool.completedCount;
    const ab = [pool.startJob(65), pool.abortJob(65), pool.retiringSlots, pool.startJob(66), pool.abortJob(66), pool.retiringSlots, pool.canAdmit(), pool.onRetiringSettled(), pool.onRetiringSettled(), pool.retiringSlots, pool.canAdmit()];
    return { scOk: sc.ok, allOk, done, ms, ab };
  },
  async g6() {
    const kl = await loadKernel(), sl = new DesktopHostShim(kl, { framedRo: false });
    sl.bootDesktop(512, 300, 1000); sl.unlockWithFixture("alien-demo-unlock", 1050); sl.recomposeViewport(600, 360);
    const lt = sl.latchLateFramedRo(true, false), defNull = sl.deferredRender === null;
    const badDim = sl.renderCurrentFramebuffer(NaN, 300, "teardown", 99, lt.authority_gen, true, ["camera"]).reason;
    const frUnl = sl.unlockWithFixture("alien-demo-unlock", 1200).ok;
    const qv = [
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 1280, backingH: 756, cssW: 1280, cssH: 756 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 2, backingW: 780, backingH: 1200, cssW: 390, cssH: 600 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 513, backingH: 300, cssW: 512, cssH: 300 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 512, backingH: 301, cssW: 512, cssH: 300 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: false, identityTransform: true, dpr: 1, backingW: 512, backingH: 300, cssW: 512, cssH: 300 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 1, backingW: 512, backingH: 844, cssW: 390, cssH: 844 }),
      qualifyView({ visible: true, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, dpr: 2, backingW: 780, backingH: 1200, cssW: 390, cssH: 844 }),
    ];
    const kC = await loadKernel(), sC = new DesktopHostShim(kC, { framedRo: false });
    sC.bootDesktop(512, 300); const t0 = kC.execHostCtrl({ op: "host_status" }).now_ms;
    sC.startTickTimer(20); await sleep(65); const t1 = kC.execHostCtrl({ op: "host_status" }).now_ms;
    sC.destroy(); const tS = kC.execHostCtrl({ op: "host_status" }).now_ms; await sleep(45);
    const tS2 = kC.execHostCtrl({ op: "host_status" }).now_ms;
    const wc = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);
    let c8 = true; for (let i = 0; i < 8; i++) if (!wc.tryConsumeCredit()) c8 = false;
    const c9 = wc.tryConsumeCredit(); wc.beginRetire(); const earlyRet = wc.completeWorkletRetire().ok;
    let r8 = true; for (let i = 0; i < 8; i++) if (!wc.releaseCredit(1)) r8 = false;
    const ret1 = wc.completeWorkletRetire().type, ret2 = wc.completeWorkletRetire().ok;
    const rep0 = wc.canStartReplacement(); wc.onContextClose(true); const rep1 = wc.canStartReplacement();
    const inp = new InputNormalizer();
    const v = { visible: true, w: 780, h: 1200, backingW: 780, backingH: 1200, cssW: 390, cssH: 600, dpr: 2, ox: 10, oy: 44, top: true, opener: false, inViewport: true, identityTransform: true };
    const uEmpty = inp.onPointerEvent({ isTrusted: false, type: "pointerdown", pointerType: "mouse", buttons: 1 }, v).length;
    const pid0 = inp.onPointerEvent({ isTrusted: true, type: "pointerdown", pointerType: "touch", pointerId: 0, clientX: 60, clientY: 94, timeStamp: 5 }, v)[0];
    const sak1 = inp.onKeyEvent({ isTrusted: true, type: "keydown", repeat: false, ctrlKey: true, altKey: true, shiftKey: true, code: "Escape", key: "Escape", timeStamp: 8 }, v).kind;
    const sak2 = inp.onKeyEvent({ isTrusted: true, type: "keydown", repeat: false, ctrlKey: true, altKey: true, code: "KeyL", key: "l", timeStamp: 9 }, v).kind;
    const m1 = inp.onPointerEvent({ isTrusted: true, type: "pointerdown", pointerType: "mouse", buttons: 1, clientX: 50, clientY: 80, timeStamp: 10 }, v)[0].button;
    const m2 = inp.onPointerEvent({ isTrusted: true, type: "pointermove", pointerType: "mouse", buttons: 3, clientX: 52, clientY: 80, timeStamp: 12 }, v)[0].button;
    const canc = inp.onPointerEvent({ isTrusted: true, type: "pointercancel", pointerType: "mouse", buttons: 3, pointerId: 1, timeStamp: 14 }, v)[0].kind;
    for (let i = 0; i < 350; i++) inp.onPointerEvent({ isTrusted: true, type: "pointermove", pointerType: "mouse", buttons: 0, clientX: i, clientY: 50, timeStamp: 20 + i }, v);
    const evCap = inp.events.length <= 256;
    let ts = 0, wk = 0, as = 0;
    sl.activeTracks.push({ stop() { ts++; } }); sl.workers.set("w1", { terminate() { wk++; } }); sl.activeAudioSources.push({ stop() { as++; }, disconnect() {} });
    sl.teardownMediaAndWorkers(); const wklRet = sl.worklet.retiring;
    sl.mediaRecentlyActive = true; sl.startTickTimer(60000); const timerSet = sl._tickTimer !== null;
    const h = sl.haltTrap("synthetic panic"), timerClr = sl._tickTimer === null, emCls = sl.gate.permittedClass;
    const inp2 = new InputNormalizer(), vm0 = inp2.measureView(v), vmOp = inp2.measureView({ ...v, opener: true }), vmCs = inp2.measureView({ ...v, opener: true, cssW: 389 });
    const infP = inp2.onPointerEvent({ isTrusted: true, type: "pointermove", pointerType: "mouse", buttons: 0, clientX: Infinity, clientY: NaN, timeStamp: 1 }, v)[0];
    const infFin = Number.isFinite(infP.x) && Number.isFinite(infP.y);
    sl.locked = true; let lastSt = "Halted"; sl.onStatusChange = (x) => { lastSt = x; };
    sl._finishSettledDraw({ drawId: 9999, written: true }, "neutral", 1, 1, { qualified: true });
    const r434 = (setup, lock, cls, gen) => {
      const calls = [], s = new DesktopHostShim({ _lastNowMs: 250, execHostCtrl(c) { calls.push(c); if (s._r434trap) s.halted = true; return { ok: true, lock_state: lock, latched: true }; } }, { framedRo: false });
      let st = "init"; s.onStatusChange = (x) => { st = x; }; s._lastHostNowMs = 100;
      const g = setup(s);
      s.gate.pendingDraws.set(77, { drawId: 77, authGen: g, frameClass: cls, subId: 1, indicators: [], written: true, settled: false, retiredByTakeover: false, viewSnap: null });
      s._finishSettledDraw({ drawId: 77, written: true }, cls, 1, gen === undefined ? g : gen, null);
      return { calls: calls.length, now0: calls[0]?.now_ms ?? -1, locked: s.locked, st };
    };
    const r434Res = [
      r434((s) => { s.halted = true; return s.gate.authorityGen; }, 1, "neutral"),
      r434((s) => { s.framedRo = true; return s.gate.authorityGen; }, 1, "neutral"),
      r434((s) => { const g0 = s.gate.authorityGen; s.gate.installAuthority(g0 + 5, "ordinary", []); return g0; }, 1, "neutral"),
      r434((s) => { s._r434trap = true; return s.gate.authorityGen; }, 1, "neutral"),
      r434((s) => s.gate.authorityGen, 2, "lock"),
      r434((s) => { s.gate.installAuthority = () => false; return s.gate.authorityGen; }, 1, "neutral"),
      r434((s) => s.gate.authorityGen, 1, "neutral"),
    ];
    return {
      lt: { ok: lt.ok, fr: lt.framed_ro, cam: lt.cam_ind, w: lt.fb_w, defNull, badDim, frUnl }, qv,
      clk: { adv: t1 > t0, stopped: tS2 === tS },
      wc: { c8, c9, earlyRet, r8, ret1, ret2, rep0, rep1 },
      inp: { uEmpty, pid0, sak1, sak2, m1, m2, canc, evCap, opDiff: vmOp.viewEpoch - vm0.viewEpoch, csDiff: vmCs.viewEpoch - vmOp.viewEpoch, infFin },
      td: { ts, wk, as, wklRet, timerSet, halted: h.halted, timerClr, emCls, slLk: sl.locked, lastSt }, r434Res,
    };
  },

  async g7() {
    const st = new OpfsPhotoStore(), be = await st.init(), l0 = st.list().length;
    await st.addItem("field_note.png", "demo"); const l1 = st.list().length;
    const k = await loadKernel(), sh = new DesktopHostShim(k, { framedRo: false });
    sh.bootDesktop(1280, 756, 1000); const unlLs = sh.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
    const opL = sh.openOverlay("launcher", 0), earlyL = sh.actOnOverlay("launch", "alien-files", opL.overlay_shown_ms + 150);
    const okL = sh.actOnOverlay("launch", "alien-files", opL.overlay_shown_ms + 450);
    const hasDom3 = sh.getWindows().windows.some((w) => w.dom === 3);
    const rPic = sh.launchApp("alien-pic"), rBrw = sh.launchApp("alien-browser"), rInsp = sh.launchApp("sec-inspector");
    const ws0 = sh.getWindows(), hasSub = ws0.windows.some((w) => w.dom === 100 && w.kind === 1), hasInsp = ws0.windows.some((w) => w.dom === 11 && w.kind === 0);
    const fw = ws0.windows.find((w) => w.dom === 3), foc = sh.focusWindow(fw.sid), mv = sh.moveWindow(fw.sid, 120, 4);
    const fwAfter = sh.getWindows().windows.find((w) => w.sid === fw.sid);
    const cl = sh.closeWindow(fw.sid), gone = !sh.getWindows().windows.some((w) => w.sid === fw.sid), rel = sh.launchApp("alien-files");
    const cO = sh.openOverlay("consent_cam", 0), cEarly = sh.actOnOverlay("allow", "", cO.overlay_shown_ms + 200).code;
    const cAll = sh.actOnOverlay("allow", "", cO.overlay_shown_ms + 450);
    const has900 = sh.getWindows().grants.some((g) => g.ref_id === 900 && g.kind === "camera_live");
    const cStop = sh.stopCamera();
    const pO = sh.openOverlay("consent_photo", 0), pAll = sh.actOnOverlay("allow", "sunrise.png", pO.overlay_shown_ms + 450);
    const g0 = sh.getWindows().grants.length, tRef = sh.getWindows().grants[0].ref_id;
    const rvO = sh.openOverlay("consent_revoke", tRef), rvAll = sh.actOnOverlay("allow", "", rvO.overlay_shown_ms + 450), g1 = sh.getWindows().grants.length;
    const ch1 = await sh.playSpeakerChime(660, 140);
    const skO = sh.openOverlay("sak_menu", 0), skE = sh.actOnOverlay("allow", "", skO.overlay_shown_ms + 450);
    const lkSt = k.execHostCtrl({ op: "host_status" }).lock_state, ch2 = await sh.playSpeakerChime(660, 140);
    return {
      opfs: { be, l0, l1 }, unlLs,
      lnch: { ok: opL.ok, mode: opL.overlay_mode, eNull: earlyL.ok === null, eCode: earlyL.code, okOk: okL.ok, dec: okL.decision, hasDom3 },
      apps: { pic: rPic.ok, brw: rBrw.ok, subPos: rBrw.sub_sid > 0, insp: rInsp.ok, inspPos: rInsp.sid > 0, hasSub, hasInsp, gLen: ws0.grants.length },
      wm: { focOk: foc.ok, focMatch: foc.focused_sid === fw.sid, mvOk: mv.ok, mvX: mv.x, mvY: mv.y, titleY: fwAfter.title_y, clOk: cl.ok, clVia: cl.via, gone, relOk: rel.ok },
      cam: { ok: cO.ok, cEarly, aOk: cAll.ok, live: cAll.cam_live, ind: cAll.indicators, has900, sOk: cStop.ok, sLiveNull: cStop.cam_live === null, sInd: cStop.indicators },
      ph: { ok: pAll.ok, granted: pAll.photo_granted, rvOk: rvAll.ok, rvDec: rvAll.decision, gDiff: g0 - g1, ch1Ok: ch1.ok, ch1N: ch1.chimes, skSt: skE.status, lkSt, ch2Ok: ch2.ok },
    };
  },

  async g8() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "manifest.json"), "utf8"));
    const wklRaw = fs.readFileSync(path.join(DIST_DIR, "desktop_worklet.mjs"));
    const res = {};
    // Fix 10
    { const b = (await loadKernel()).boot(7, { w: 1920, h: 1200, now_ms: 1000, framed_ro: false }); res.f10 = { ok: b.ok, pw: b.profile_w, ph: b.profile_h, fw: b.fb_w, fh: b.fb_h, aosd1: b.aosd1_digest }; }
    // Fix 1
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756, 1000);
      const wLk = s.getWindows(); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const fR = s.launchApp("alien-files"), pO = s.openOverlay("consent_photo", 0);
      const pA = s.actOnOverlay("allow", "sunrise.png", pO.overlay_presented_ms + 450).ok;
      const cO = s.openOverlay("consent_cam", 0), wLive = s.getWindows();
      const qS = k.execHostCtrl({ op: "host_w1_setup", draw_id: 77, quarantined: true }).ok, qSt = k.execHostCtrl({ op: "host_status" }), wQ = k.execHostCtrl({ op: "host_windows" });
      const mutOps = [
        { op: "host_wm_focus", sid: fR.sid }, { op: "host_wm_move", sid: fR.sid, x: 40, y: 100 }, { op: "host_wm_close", sid: fR.sid },
        { op: "host_mint_gesture", dom: 3, gen: 1, sid: 0 }, { op: "host_create_inspector_window", x: 60, y: 92, w: 400, h: 250 },
        { op: "host_create_browser_sub", parent_sid: fR.sid }, { op: "host_commit_tcb_frame", sid: fR.sid, seq: 2, compact: "{}" },
        { op: "host_overlay_open", mode: "launcher" }, { op: "host_overlay_action", action: "cancel" },
        { op: "host_stop_camera" }, { op: "host_audio_chime", freq_hz: 660, duration_ms: 100 },
        { op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 },
      ];
      const mutCodes = mutOps.map((c) => k.execHostCtrl(c).code);
      const kf = await loadKernel(), sf = new DesktopHostShim(kf, { framedRo: true }); sf.bootDesktop(640, 400, 1000);
      const wFr = sf.getWindows();
      const isRed = (w) => w.fenced === true && Array.isArray(w.windows) && w.windows.length === 0 && Array.isArray(w.grants) && w.grants.length === 0 && w.photo_granted === false && w.overlay_mode === "none";
      res.f1 = { lkRed: isRed(wLk), uLs, fOk: fR.ok, pA, cMode: cO.overlay_mode, cPres: cO.overlay_presented_ms > 0, liveOk: wLive.windows.length >= 1 && wLive.grants.length >= 2 && wLive.photo_granted === "sunrise.png", qS, qQuar: qSt.quarantined, qOv: qSt.overlay_mode, qSub: qSt.overlay_open_sub_id, qPres: qSt.overlay_presented_ms, wQOk: wQ.ok, qRed: isRed(wQ), mutCodes, frRed: isRed(wFr) };
    }
    // Fix 2
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756);
      const uLs = s.unlockWithFixture("alien-demo-unlock").lock_state, fW = s.launchApp("alien-files");
      const cO = s.openOverlay("consent_cam", 0), cLive = s.actOnOverlay("allow", "", cO.overlay_presented_ms + 450).cam_live;
      const ov0 = s.openOverlay("sak_menu", 0), rg0 = k.execHostCtrl({ op: "host_status" }).cam_permit_rev_gen;
      const badSak = k.execHostOp("ui_host_sak", [], ov0.overlay_presented_ms + 10).status, stBad = k.execHostCtrl({ op: "host_status" });
      const stopM = s.actOnOverlay("stop_cam", "", ov0.overlay_presented_ms + 450), rg1 = k.execHostCtrl({ op: "host_status" }).cam_permit_rev_gen;
      const cO2 = s.openOverlay("consent_cam", 0), cLive2 = s.actOnOverlay("allow", "", cO2.overlay_presented_ms + 450).cam_live === true;
      const rvO = s.openOverlay("consent_revoke", 900), rvOk = s.actOnOverlay("allow", "", rvO.overlay_presented_ms + 450), rg2 = k.execHostCtrl({ op: "host_status" }).cam_permit_rev_gen;
      const tS = s._nextHostNowMs(2500), sOff = k.execHostOp("ui_host_sensor", ["power-off-observed", 3, 0, 1, 1], tS).status;
      const wf = s.focusWindow(fW.sid), wm = s.moveWindow(fW.sid, 60, 100), stL = s.stopCamera();
      for (let st = 900; st <= 3600; st += 900) k.execHostCtrl({ op: "host_tick", now_ms: tS + st, wall_ms: tS + st });
      const afL = s.focusWindow(fW.sid);
      let ts = 0, ss = 0, cc = 0, ws = 0;
      s.activeTracks.push({ stop() { ts++; } }); s.activeAudioSources.push({ stop() { ss++; }, disconnect() {} });
      s.audioWorkletNode = { port: { postMessage(m) { if (m.type === "stop") ws++; } }, disconnect() {} };
      s.audioCtx = { close() { cc++; } };
      const rgPre = k.execHostCtrl({ op: "host_status" }).cam_permit_rev_gen, skSt = s.triggerSak(1).status, rgPost = k.execHostCtrl({ op: "host_status" }).cam_permit_rev_gen;
      res.f2 = { uLs, fOk: fW.ok, cLive, cLive2, ovMode: ov0.overlay_mode, badSakNotOk: badSak !== "OK", stBad: { ls: stBad.lock_state, cl: stBad.cam_live, ov: stBad.overlay_mode, rgEq: stBad.cam_permit_rev_gen === rg0 }, stopMOk: stopM.ok, stopMRev: stopM.permit_revoked, rg1Up: rg1 > rg0, rvOk: rvOk.ok, rvRev: rvOk.permit_revoked, rg2Up: rg2 > rg1, sOff, wfOk: wf.ok, wfInd: wf.indicators, wfReq: wf.required_indicators, wmInd: wm.indicators, stLInd: stL.indicators, afLInd: afL.indicators, skSt, rgSakUp: rgPost > rgPre, stops: [ts, ss, cc, ws] };
    }
    // Fix 3
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const fR = s.launchApp("alien-files"), bR = s.launchApp("alien-browser");
      const badP = [
        k.execHostCtrl({ op: "host_create_browser_sub", parent_sid: fR.sid, w: 120, h: 80 }).code,
        k.execHostCtrl({ op: "host_create_browser_sub", parent_sid: bR.sub_sid, w: 100, h: 60 }).code,
        k.execHostCtrl({ op: "host_create_browser_sub", parent_sid: 99999, w: 100, h: 60 }).code,
      ];
      const sc = JSON.stringify({ v: 1, seq: 2, w: 400, h: 180, bg: 0x121826ff, mh: 0, c: [] });
      const okSub = k.execHostCtrl({ op: "host_commit_tcb_frame", sid: bR.sub_sid, seq: 2, compact: sc }).ok;
      const nonTcb = k.execHostCtrl({ op: "host_commit_tcb_frame", sid: fR.sid, seq: 2, compact: sc }).code;
      const clB = s.closeWindow(bR.sid).ok, staleSub = k.execHostCtrl({ op: "host_commit_tcb_frame", sid: bR.sub_sid, seq: 3, compact: sc }).ok === true;
      res.f3 = { uLs, fOk: fR.ok, bOk: bR.ok, subPos: bR.sub_sid > 0, badP, okSub, nonTcb, clB, staleSub };
    }
    // Fix 4
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const ro = k.execHostCtrl({ op: "host_overlay_open", mode: "consent_cam", target_ref: 0, now_ms: 1200 });
      const noPres = k.execHostCtrl({ op: "host_overlay_action", action: "allow", now_ms: 1700, view_epoch: 1 }).code;
      k.execHostCtrl({ op: "host_report_present", sub_id: ro.submission_id, auth_gen: ro.authority_gen, frame_class: "ordinary", verified: false, view_epoch: 1, now_ms: 1720 });
      const pm1 = k.execHostCtrl({ op: "host_status" }).overlay_presented_ms;
      k.execHostCtrl({ op: "host_report_present", sub_id: ro.submission_id - 1, auth_gen: ro.authority_gen, frame_class: "ordinary", verified: true, view_epoch: 1, now_ms: 1740 });
      const pm2 = k.execHostCtrl({ op: "host_status" }).overlay_presented_ms;
      const arm1 = k.execHostCtrl({ op: "host_report_present", sub_id: ro.submission_id, auth_gen: ro.authority_gen, frame_class: "ordinary", verified: true, view_epoch: 2, now_ms: 1800 }).overlay_presented_ms;
      const early = k.execHostCtrl({ op: "host_overlay_action", action: "allow", now_ms: 2150, view_epoch: 2 }).code;
      const badEp = k.execHostCtrl({ op: "host_overlay_action", action: "allow", now_ms: 2250, view_epoch: 1 }).code;
      const rsz = k.execHostCtrl({ op: "host_recompose", w: 1024, h: 700, view_epoch_bumped: true });
      const pmRsz = k.execHostCtrl({ op: "host_status" }).overlay_presented_ms;
      const afRsz = k.execHostCtrl({ op: "host_overlay_action", action: "allow", now_ms: 2300, view_epoch: 2 }).code;
      const arm2 = k.execHostCtrl({ op: "host_report_present", sub_id: rsz.submission_id, auth_gen: rsz.authority_gen, frame_class: "ordinary", verified: true, view_epoch: 3, now_ms: 2400 }).overlay_presented_ms;
      const gap = k.execHostCtrl({ op: "host_overlay_action", action: "allow", now_ms: 3600, view_epoch: 3 }).code;
      const pmGap = k.execHostCtrl({ op: "host_status" }).overlay_presented_ms;
      const canc = k.execHostCtrl({ op: "host_overlay_action", action: "cancel", now_ms: 3650, view_epoch: 3 }).ok;
      s._lastHostNowMs = 4000; const ov = s.openOverlay("consent_cam", 0); s._lastHostNowMs = ov.overlay_presented_ms + 450;
      const rc = s.getWindows().overlay_rect, ox = rc.ok_x + 20, oy = rc.ok_y + 10;
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x: ox, y: oy, viewEpoch: 1 }); const m1 = s.getWindows().overlay_mode;
      s.handleCanvasPointer({ kind: "PTR-UP", pointerId: 1, button: 0, x: 5, y: 5, viewEpoch: 1 }); const m2 = s.getWindows().overlay_mode;
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 2, x: ox, y: oy, viewEpoch: 1 });
      s.handleCanvasPointer({ kind: "PTR-UP", pointerId: 1, button: 2, x: ox, y: oy, viewEpoch: 1 }); const m3 = s.getWindows().overlay_mode;
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x: ox, y: oy, viewEpoch: 1 });
      s.handleCanvasPointer({ kind: "PTR-UP", pointerId: 1, button: 0, x: ox, y: oy, viewEpoch: 1 }); const m4 = s.getWindows().overlay_mode;
      res.f4 = { uLs, roOk: ro.ok, roPm: ro.overlay_presented_ms, noPres, pm1, pm2, arm1, early, badEp, rszOk: rsz.ok, pmRsz, afRsz, arm2, gap, pmGap, canc, ovPm: ov.overlay_presented_ms > 0, m1, m2, m3, m4, camLive: s.camLive };
    }
    // Fix 5
    {
      const oC = globalThis.AudioContext, oN = globalThis.AudioWorkletNode, oF = globalThis.fetch;
      let am = 0, cp = 0, cl = 0, hold = null;
      try {
        globalThis.AudioContext = class { constructor() { this.state = "running"; this.destination = {}; this.audioWorklet = { addModule: async () => { am++; if (hold) await hold(); } }; } close() { cl++; this.state = "closed"; return Promise.resolve(); } };
        globalThis.AudioWorkletNode = class { constructor() { this.port = { postMessage: (m) => { if (m.type === "chime") cp++; } }; } connect() {} disconnect() {} };
        globalThis.fetch = async () => ({ ok: true, arrayBuffer: async () => toAb(wklRaw) });
        const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(640, 400, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
        s.manifest = null; const rM = await s.playSpeakerChime(660, 140), vM = s.audioWorkletVerified, amM = am;
        s.manifest = { web_digests: { "desktop_worklet.mjs": "0".repeat(64) } }; const rB = await s.playSpeakerChime(660, 140), vB = s.audioWorkletVerified, amB = am;
        s.manifest = { web_digests: { "desktop_worklet.mjs": man.web_digests["desktop_worklet.mjs"] } };
        const rG = await s.playSpeakerChime(660, 140), vG = s.audioWorkletVerified, amG = am, cpG = cp;
        s.audioCtx = null; s.audioWorkletNode = null; let relA = null; hold = () => new Promise((r) => { relA = r; });
        const inF = s.playSpeakerChime(660, 140); await sleep(10); const skSt = s.triggerSak(1).status; relA(); const rC = await inF;
        res.f5 = { uLs, rM, vM, amM, rB, vB, amB, rG, vG, amG, cpG, skSt, rC, cpEnd: cp, clEnd: cl };
      } finally { globalThis.AudioContext = oC; globalThis.AudioWorkletNode = oN; globalThis.fetch = oF; }
    }
    // Fix 6
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const fR = s.launchApp("alien-files"), reg = k.execHostCtrl({ op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).ok;
      const iB = k.execJson({ ep: "sec-inspector", inc: 1, dom: "sec-inspector", gen: 1, req_id: 1, body: JSON.stringify({ op: "ui_inspect", args: [1, 4, 0] }) });
      const tB = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 20, body: JSON.stringify({ op: "ui_object_tile", args: [fR.surface_handle, [8, 8, 64, 64], 7, 10] }) }).status;
      const rvO = s.openOverlay("consent_revoke", 1), rvOk = s.actOnOverlay("allow", "", rvO.overlay_presented_ms + 450);
      const iA = k.execJson({ ep: "sec-inspector", inc: 1, dom: "sec-inspector", gen: 1, req_id: 2, body: JSON.stringify({ op: "ui_inspect", args: [1, 4, 0] }) });
      const tA = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 21, body: JSON.stringify({ op: "ui_object_tile", args: [fR.surface_handle, [8, 8, 64, 64], 7, 10] }) }).status;
      const pf = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: 1, body: JSON.stringify({ op: "net_flow_export", args: [77, 7] }) }).status;
      res.f6 = { uLs, fOk: fR.ok, reg, iBSt: iB.status, has1B: iB.result.rows.some((r) => r.ref_id === 1), has2B: iB.result.rows.some((r) => r.ref_id === 2), tB, rvOk: rvOk.ok, rvDec: rvOk.decision, iASt: iA.status, has1A: iA.result.rows.some((r) => r.ref_id === 1), has2A: iA.result.rows.some((r) => r.ref_id === 2), tANotOk: tA !== "OK", pf };
    }
    // Fix 7
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 756, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const hit = (x) => { s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x, y: 20, viewEpoch: 1 }); return s.getWindows().overlay_mode; };
      const a1 = hit(40), a2 = hit(39); s.openOverlay("none", 0);
      const cO = s.openOverlay("consent_cam", 0), cLive = s.actOnOverlay("allow", "", cO.overlay_presented_ms + 450).cam_live === true;
      const c1 = hit(807), c2 = hit(944), c3 = hit(808); s.openOverlay("none", 0); s.stopCamera();
      s.recomposeViewport(1280, 756, { micInd: true });
      const m1 = hit(943), m2 = hit(1080), m3 = hit(944);
      res.f7 = { uLs, cLive, hits: [a1, a2, c1, c2, c3, m1, m2, m3] };
    }
    // Fix 8
    {
      const oW = globalThis.Worker, oF = globalThis.fetch; let mode = "error_decode"; const ws = [];
      try {
        globalThis.fetch = async (u) => { const raw = fs.readFileSync(path.join(DIST_DIR, String(u).replace(/^\.\//, ""))); return { ok: true, arrayBuffer: async () => toAb(raw) }; };
        globalThis.Worker = class {
          constructor() { this.ls = new Map(); this.terminated = false; ws.push(this); }
          addEventListener(t, fn) { if (!this.ls.has(t)) this.ls.set(t, new Set()); this.ls.get(t).add(fn); }
          removeEventListener(t, fn) { this.ls.get(t)?.delete(fn); }
          _e(t, ev) { for (const fn of [...(this.ls.get(t) || [])]) fn(ev); }
          postMessage(m) {
            if (m.type === "boot") { if (mode === "hang_boot") return; queueMicrotask(() => this._e("message", { data: { type: "boot_ok", cid: m.expectedCid, memMin: 16, memMax: m.maxPages } })); }
            else if (m.type === "step") queueMicrotask(() => this._e("message", { data: { type: "step_ok", reqId: m.reqId, result: 42 } }));
            else if (m.type === "decode_tile" && mode === "error_decode") queueMicrotask(() => this._e("error", { message: "crash" }));
          }
          terminate() { this.terminated = true; }
        };
        const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 25 }); s.manifest = man;
        s.bootDesktop(640, 400, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
        mode = "error_decode"; const d1 = await s.decodeFilesTiles(), st1 = { t: ws[0].terminated, aj: s.decoderPool.activeJobId, rs: s.decoderPool.retiringSlots, ab: s.decoderPool.abortedCount };
        mode = "hang_decode"; const d2 = await s.decodeFilesTiles(), st2 = { t: ws[1].terminated, aj: s.decoderPool.activeJobId, rs: s.decoderPool.retiringSlots, ab: s.decoderPool.abortedCount };
        mode = "hang_boot"; const d3 = await s.ensureCertifiedWorker("alien-files"), st3 = { t: ws[2].terminated, pb: s._pendingBoots.size };
        res.f8 = { uLs, d1, st1, d2, st2, d3Null: d3 === null, st3 };
      } finally { globalThis.Worker = oW; globalThis.fetch = oF; }
    }
    // Fix 9
    {
      const k = await loadKernel(), n = "0123456789abcdef".repeat(4);
      const mb = new TextEncoder().encode(JSON.stringify({ w: 512, h: 300, now_ms: 1000, framed_ro: false, host_nonce: n }));
      const mp = k._allocBytes(mb); let br;
      try { br = JSON.parse(new TextDecoder().decode(k._readBytes((p, c) => k.e.os_k_boot(7n, 0n, mp, BigInt(mb.length), p, BigInt(c))))); } finally { k.e.alien_wasm_free(mp); }
      const tok = br.host_token;
      const h1 = k.execRawHandle({ ep: "host", host_token: tok, host_ctrl: { op: "host_fb_slice", offset: 0, len: 64 } });
      const b1Len = k._readBytes((p, c) => k.e.os_k_read(BigInt(h1), p, BigInt(c))).length;
      const rcOk = k.execJson({ ep: "host", host_token: tok, host_ctrl: { op: "host_recompose", w: 560, h: 320 } }).ok;
      const st1 = k.readHandleJson(h1).code;
      const h2 = k.execRawHandle({ ep: "host", host_token: tok, host_ctrl: { op: "host_fb_slice", offset: 0, len: 64 } });
      const b2Len = k._readBytes((p, c) => k.e.os_k_read(BigInt(h2), p, BigInt(c))).length;
      const flOk = k.execJson({ ep: "host", host_token: tok, host_ctrl: { op: "host_framed_latch" } }).ok;
      const st2 = k.readHandleJson(h2).code;
      res.f9 = { tokLen: tok?.length, h1Odd: h1 > 0 && h1 % 2 === 1, b1Len, rcOk, st1, b2Len, flOk, st2 };
    }
    // Fix 11
    {
      const oN = globalThis.navigator; let gd = 0;
      try {
        Object.defineProperty(globalThis, "navigator", { configurable: true, value: { storage: { getDirectory: async () => { gd++; throw new Error("no"); } } } });
        const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: true }); await s.initBrowserExtras(); s.bootDesktop(512, 300, 1000);
        const wr1 = await s.opfs.addItem("forbidden.png", "bad"), len1 = s.opfs.list().length, be1 = s.opfs.backend;
        const k2 = await loadKernel(), s2 = new DesktopHostShim(k2, { framedRo: false }); s2.bootDesktop(512, 300, 1000); s2.latchLateFramedRo(false, false);
        const wr2 = await s2.opfs.addItem("late.png", "bad"), be2 = s2.opfs.backend;
        res.f11 = { gd, be1, wr1Ok: wr1.ok, wr1Code: wr1.code, len1, be2, wr2Code: wr2.code };
      } finally { Object.defineProperty(globalThis, "navigator", { configurable: true, value: oN }); }
    }
    return res;
  },

  async g9() {
    const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 800);
    const lkRsz = s.resizeWindow(1, 500, 320).ok;
    const lkKey = s.forwardInputEvent({ kind: "KEY-DOWN", key: "a", code: "KeyA", viewEpoch: 1 });
    const uLs = s.unlockWithFixture("alien-demo-unlock").lock_state, br = s.launchApp("alien-browser");
    const rG = s.resizeWindow(br.sid, 560, 320), rS = s.resizeWindow(br.sid, 360, 210);
    const subW = s.getWindows().windows.find((w) => w.sid === rS.sub_sid);
    s.focusWindow(br.sid); s.browserUrlEditing = true; s.browserUrlSelectAll = true;
    let urlKeysOk = true;
    for (const ch of "alien://os/shell") { const rec = { kind: "KEY-DOWN", key: ch, code: "KeyX", viewEpoch: 1 }, fwd = s.forwardInputEvent(rec); if (fwd.result.routed !== true || fwd.result.focused_dom !== 5 || s.handleRoutedKey(rec, fwd) !== true) urlKeysOk = false; }
    const eRec = { kind: "KEY-DOWN", key: "Enter", code: "Enter", viewEpoch: 1 }, eOk = s.handleRoutedKey(eRec, s.forwardInputEvent(eRec));
    const bUrl = s.browserUrl, bNav = s.browserNavCount;
    const fl = s.launchApp("alien-files"); s.focusWindow(fl.sid); s.filesInputActive = true;
    const n0 = s.opfs.list().length; let fKeysOk = true;
    for (const ch of "shell.txt") { const rec = { kind: "KEY-DOWN", key: ch, code: "KeyX", viewEpoch: 1 }, fwd = s.forwardInputEvent(rec); if (fwd.result.focused_dom !== 3 || !s.handleRoutedKey(rec, fwd)) fKeysOk = false; }
    const fE = { kind: "KEY-DOWN", key: "Enter", code: "Enter", viewEpoch: 1 }, fEOk = s.handleRoutedKey(fE, s.forwardInputEvent(fE));
    await sleep(10); const list1 = s.opfs.list();
    const png = encodeSyntheticSnapshotPng(32, 24, 1), dv = new DataView(png.buffer, png.byteOffset, png.byteLength);
    const qSet = k.execHostCtrl({ op: "host_w1_setup", draw_id: 99, quarantined: true }).ok;
    const qRsz = Boolean(k.execHostCtrl({ op: "host_wm_resize", sid: br.sid, w: 420, h: 240 }).ok);
    s.latchLateFramedRo(); const frRsz = Boolean(k.execHostCtrl({ op: "host_wm_resize", sid: br.sid, w: 420, h: 240 }).ok);
    return {
      lkRsz, lkKSt: lkKey.status, lkKR: lkKey.result.routed, lkKD: lkKey.result.focused_dom, uLs,
      brOk: br.ok && br.sid > 0 && br.sub_sid > 0, rG: { ok: rG.ok, w: rG.w, h: rG.h, subPos: rG.sub_sid > 0, sw: rG.sub_w, sh: rG.sub_h },
      rS: { ok: rS.ok, w: rS.w, h: rS.h, subPos: rS.sub_sid > 0 }, subBound: Boolean(subW && subW.dom === 100 && subW.kind === 1 && subW.parent_id === br.sid),
      urlKeysOk, eOk, bUrl, bNav, flOk: fl.ok, fKeysOk, fEOk, fAdded: list1.length === n0 + 1, fName: list1[n0]?.name,
      png: { lenOk: png.length > 64, sig: [png[0], png[1], png[2], png[3]], w: dv.getUint32(16, false), h: dv.getUint32(20, false) },
      qSet, qRsz, frRsz,
    };
  },

  async g10() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "manifest.json"), "utf8"));
    const out = {};
    // 10a
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 200 });
      s.bootDesktop(1280, 800, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const fR = s.launchApp("alien-files"), iR = s.launchApp("sec-inspector");
      const mkW = (onR) => { const ls = new Map(); return { terminated: false, addEventListener(t, f) { if (!ls.has(t)) ls.set(t, new Set()); ls.get(t).add(f); }, removeEventListener(t, f) { ls.get(t)?.delete(f); }, _e(t, e) { for (const f of [...(ls.get(t) || [])]) f(e); }, postMessage(m) { if (m.type === "render_frame") onR(m, this); }, terminate() { this.terminated = true; } }; };
      const wB = mkW((m, self) => queueMicrotask(() => self._e("message", { data: { type: "frame_ok", reqId: m.reqId, frameBuf: new ArrayBuffer(65537), principal: { ep: "alien-files" } } })));
      s.workers.set("alien-files", wB); const rB = await s._refreshViaWorker("alien-files"), wBT = wB.terminated, hB = s.workers.has("alien-files");
      const wO = mkW((m, self) => queueMicrotask(() => self._e("message", { data: { type: "frame_ok", reqId: m.reqId, frameBuf: {}, principal: { ep: "alien-files" } } })));
      s.workers.set("alien-files", wO); const rO = await s._refreshViaWorker("alien-files"), wOT = wO.terminated, hO = s.workers.has("alien-files");
      let relS = null;
      const wS = mkW((m, self) => { relS = () => self._e("message", { data: { type: "frame_ok", reqId: m.reqId, frameBuf: new TextEncoder().encode(JSON.stringify({ v: 1, seq: m.seq, w: m.w, h: m.h, bg: 0x111722ff, mh: 0, c: [] })).buffer, principal: { ep: "alien-files" } } }); });
      s.workers.set("alien-files", wS); const wf0 = s.workerFrames, stP = s._refreshViaWorker("alien-files");
      const rszOk = s.resizeWindow(fR.sid, 480, 290).ok; relS(); const rS = await stP, wfSame = s.workerFrames === wf0;
      let iCalled = false; const wI = mkW(() => { iCalled = true; }); s.workers.set("sec-inspector", wI);
      const rI = await s._refreshViaWorker("sec-inspector");
      out.a = { uLs, fOk: fR.ok, iOk: iR.ok, rB, wBT, hB, rO, wOT, hO, rszOk, rS, wfSame, rI, iCalled };
    }
    // 10b
    {
      const oW = globalThis.Worker, oF = globalThis.fetch;
      try {
        globalThis.fetch = async (u) => { const raw = fs.readFileSync(path.join(DIST_DIR, String(u).replace(/^\.\//, ""))); return { ok: true, arrayBuffer: async () => toAb(raw) }; };
        let relP = null;
        globalThis.Worker = class {
          constructor() { this.ls = new Map(); this.terminated = false; }
          addEventListener(t, f) { if (!this.ls.has(t)) this.ls.set(t, new Set()); this.ls.get(t).add(f); }
          removeEventListener(t, f) { this.ls.get(t)?.delete(f); }
          _e(t, e) { for (const f of [...(this.ls.get(t) || [])]) f(e); }
          postMessage(m) {
            if (m.type === "boot") queueMicrotask(() => this._e("message", { data: { type: "boot_ok", cid: m.expectedCid, memMin: 16, memMax: m.maxPages } }));
            else if (m.type === "step") queueMicrotask(() => this._e("message", { data: { type: "step_ok", reqId: m.reqId, result: 1 } }));
            else if (m.type === "decode_png_thumb") relP = () => { const tb = new Uint32Array([32, 24, 0x112233ff, 1]).buffer; this._e("message", { data: { type: "png_ok", reqId: m.reqId, w: 32, h: 24, rgba: 0x112233ff, thumbBuf: tb } }); return tb; };
          }
          terminate() { this.terminated = true; }
        };
        const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false, workerRpcTimeoutMs: 500 }); s.manifest = man;
        s.bootDesktop(1280, 800, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
        const cO = s.openOverlay("consent_cam", 0), cLive = s.actOnOverlay("allow", "", cO.overlay_presented_ms + 450).cam_live === true;
        if (!cLive) {
          out.b = { uLs, cLive };
        } else {
          const i0 = s.opfs.list().length, cf0 = s.camFrames, si0 = s.snapInfo;
          const sp = s.captureCameraSnapshot(); while (!relP) await sleep(5);
          const skSt = s.triggerSak(1).status, tb = relP(), sr = await sp;
          const tbU8 = new Uint8Array(tb); let tbNonZero = 0; for (let j = 0; j < tbU8.length; j++) if (tbU8[j] !== 0) tbNonZero++;
          out.b = { uLs, cLive, skSt, srOk: sr.ok, opfsSame: s.opfs.list().length === i0, cfSame: s.camFrames === cf0, siSame: s.snapInfo === si0, lsNull: s.lastSnap === null, rs: s.decoderPool.retiringSlots, aj: s.decoderPool.activeJobId, tbNonZero };
        }
      } finally { globalThis.Worker = oW; globalThis.fetch = oF; }
    }
    // 10c
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 800, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const br = s.launchApp("alien-browser"); s.focusWindow(br.sid);
      s.dragState = { sid: br.sid, pointerId: 1 }; s.resizeState = { sid: br.sid, pointerId: 1 };
      const ov1 = s.openOverlay("launcher", 0).ok, dNull = s.dragState === null, rNull = s.resizeState === null;
      const rszOv = k.execHostCtrl({ op: "host_wm_resize", sid: br.sid, w: 460, h: 280 }).code;
      const ov0 = s.openOverlay("none", 0).ok, mvOk = s.moveWindow(br.sid, 860, 100).ok, rc1 = s.recomposeViewport(900, 600).ok;
      const rszEdge = k.execHostCtrl({ op: "host_wm_resize", sid: br.sid, w: 360, h: 240 }).code;
      const rc2 = s.recomposeViewport(1280, 800).ok, dr0 = s.browserUrlDraft;
      const imeR = s.handleRoutedKey({ kind: "KEY-DOWN", key: "a", code: "KeyA", ime: "ime_owned", viewEpoch: 1 }, { status: "OK", result: { routed: true, focused_dom: 5 } });
      const drSame = s.browserUrlDraft === dr0, tb = s._nextHostNowMs();
      const rf1 = k.execHostOp("ui_host_input", ["KEY-DOWN", 0, 0, 0, 1, "KeyA"], tb, 777);
      const rf2 = k.execHostOp("ui_host_input", ["KEY-DOWN", 0, 0, 0, 1, "KeyA"], tb + 5, 777);
      out.c = { uLs, brOk: br.ok, ov1, dNull, rNull, rszOv, ov0, mvOk, rc1, rszEdge, rc2, imeR, drSame, rf1St: rf1.status, rf1R: rf1.result.routed, rf2St: rf2.status, rf2Rep: rf2.result.replayed, rf2R: rf2.result.routed };
    }
    return out;
  },
  async g11() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "desktop_manifest.json"), "utf8"));
    const out = {};
    // 11b + 11b-fix
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 800, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const lf = s.launchApp("alien-files").ok, cr = await s.createFilesEntry("wave3_note.txt", "initial");
      const se = s.startEditSelectedFile().ok, ed = await s.saveSelectedFileEdit("updated wave3 note"), edC = s.opfs.getItem(cr.item.id)?.content;
      const badP = s.openFileInPic("wave3_note.txt").ok, okP = s.openFileInPic("sunrise.png");
      const del = await s.deleteFilesEntry(cr.item.id), delGone = s.opfs.getItem(cr.item.id) === null;
      const fw = s.getWindows().windows.find((w) => w.dom === 3 && w.kind === 0), ib = s.opfs.list();
      s.selectedFileIdx = 1; s.focusWindow(fw.sid);
      const ay = fw.y + fw.h - 45;
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x: fw.x + Math.floor((fw.w * 5) / 6), y: ay, viewEpoch: 1 });
      const picId = s.picSelectedItemId, phG = s.photoGranted;
      s.focusWindow(fw.sid); s.selectedFileIdx = 1;
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x: fw.x + Math.floor(fw.w / 2), y: ay, viewEpoch: 1 });
      await sleep(10); const id2Gone = s.opfs.getItem(2) === null, id1Nm = s.opfs.getItem(1)?.name;
      const byIdx = s.openFileInPicByIndex(0).item.id, byId = s.openFileInPicById(7).item.name;
      const tmp = await s.createFilesEntry("idx_test.txt", "hello"), idxT = s.opfs.list().findIndex((x) => x.id === tmp.item.id);
      const delIdx = (await s.deleteFilesEntryByIndex(idxT)).deleted.id === tmp.item.id;
      s.destroy();
      out.b = { uLs, lf, crOk: cr.ok, crNm: cr.item.name, se, edOk: ed.ok, edC, badP, okPOk: okP.ok, okPNm: okP.item.name, delOk: del.ok, delGone, ib0: [ib[0].id, ib[0].name], ib1: [ib[1].id, ib[1].name], picId, phG, id2Gone, id1Nm, byIdx, byId, tmpOk: tmp.ok, delIdx };
    }
    // 11g
    {
      const lb = ["127.0.0.1", "localhost", "[::1]", "alienlang.github.io", "evil.example", ""].map((h) => isLoopbackHostname(h));
      const kRaw = fs.readFileSync(path.join(DIST_DIR, "alien_os_desktop.wasm"));
      const mkF = (m, wb, cs) => async (u) => { const p = String(u).replace(/^\.\//, ""); cs[p] = (cs[p] || 0) + 1; if (p === "desktop_manifest.json") return m ? { ok: true, json: async () => structuredClone(m) } : { ok: false, status: 404 }; if (p === "alien_os_desktop.wasm") return { ok: true, arrayBuffer: async () => toAb(wb) }; return { ok: false, status: 404 }; };
      let c1 = 0; const cs1 = {};
      const okB = await bootVerifiedDesktop({ fetchFn: mkF(man, kRaw, cs1), kernelFactory: async (b) => { c1++; return WasmDesktopKernel.fromBytes(b); }, w: 512, h: 300, nowMs: 1000 });
      const okAos = okB.boot.aosd1_digest; okB.shim.destroy();
      const tK = Buffer.from(kRaw); tK[tK.length - 1] ^= 0xff; let c2 = 0;
      const rTamp = await tryA(() => bootVerifiedDesktop({ fetchFn: mkF(man, tK, {}), kernelFactory: async (b) => { c2++; return WasmDesktopKernel.fromBytes(b); } }));
      let c3 = 0;
      const rMiss = await tryA(() => bootVerifiedDesktop({ fetchFn: mkF(null, kRaw, {}), kernelFactory: async (b) => { c3++; return WasmDesktopKernel.fromBytes(b); } }));
      const badM = structuredClone(man); badM.aosd1_sha256 = "f".repeat(64); badM.aosd1_digest = "f".repeat(64); let halted = false;
      const rBadA = await tryA(() => bootVerifiedDesktop({ fetchFn: mkF(badM, kRaw, {}), shimOpts: { onStatusChange: (s) => { if (s === "Halted") halted = true; } } }));
      out.g = { lb, c1, manFetch: cs1["desktop_manifest.json"], okAos, rTamp, c2, rMiss, c3, rBadA, halted };
    }
    // 11h
    {
      const oW = globalThis.Worker, oF = globalThis.fetch, oC = globalThis.AudioContext, oN = globalThis.AudioWorkletNode;
      const wp = fs.readFileSync(path.join(DIST_DIR, "desktop_worker.mjs")), wkp = fs.readFileSync(path.join(DIST_DIR, "desktop_worklet.mjs")), fw = fs.readFileSync(path.join(DIST_DIR, "alien_files.wasm"));
      const fc = {}; let wUrl = "", wB = null, wkUrl = "", wkB = null, wkAlive = false;
      try {
        globalThis.fetch = async (u) => {
          const fn = String(u).replace(/^\.\//, ""); fc[fn] = (fc[fn] || 0) + 1;
          const b = fn === "desktop_worker.mjs" ? (fc[fn] === 1 ? wp : Buffer.from("/*T*/")) : fn === "desktop_worklet.mjs" ? (fc[fn] === 1 ? wkp : Buffer.from("/*T*/")) : fn === "alien_files.wasm" ? fw : null;
          return b ? { ok: true, arrayBuffer: async () => toAb(b) } : { ok: false, status: 404 };
        };
        globalThis.Worker = class {
          constructor(u) { wUrl = String(u); this.br = resolveObjectURL(wUrl); this.ls = new Map(); }
          addEventListener(t, f) { if (!this.ls.has(t)) this.ls.set(t, new Set()); this.ls.get(t).add(f); }
          removeEventListener(t, f) { this.ls.get(t)?.delete(f); }
          _e(t, e) { for (const f of [...(this.ls.get(t) || [])]) f(e); }
          postMessage(m) {
            if (m.type === "boot") Promise.resolve(this.br?.arrayBuffer()).then((ab) => { if (ab) wB = Buffer.from(ab); this._e("message", { data: { type: "boot_ok", cid: m.expectedCid, memMin: 16, memMax: m.maxPages } }); });
            else if (m.type === "step") queueMicrotask(() => this._e("message", { data: { type: "step_ok", reqId: m.reqId, result: 1 } }));
          }
          terminate() {}
        };
        globalThis.AudioContext = class { constructor() { this.state = "running"; this.destination = {}; this.audioWorklet = { addModule: async (u) => { wkUrl = String(u); const bl = resolveObjectURL(wkUrl); wkAlive = Boolean(bl); if (bl) wkB = Buffer.from(await bl.arrayBuffer()); } }; } close() { this.state = "closed"; return Promise.resolve(); } };
        globalThis.AudioWorkletNode = class { constructor() { this.port = { postMessage() {} }; } connect() {} disconnect() {} };
        const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false, manifest: man });
        s.bootDesktop(640, 400, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
        const wm = await s.ensureCertifiedWorker("alien-files"), wRev = resolveObjectURL(wUrl) === undefined;
        const ch = await s.playSpeakerChime(660, 140), wkRev = resolveObjectURL(wkUrl) === undefined;
        s.destroy();
        out.h = { uLs, wmBoot: Boolean(wm?.booted), wFc: fc["desktop_worker.mjs"], wBlob: wUrl.startsWith("blob:"), wEq: Boolean(wB && Buffer.compare(wB, wp) === 0), wRev, chOk: ch.ok, wkFc: fc["desktop_worklet.mjs"], wkBlob: wkUrl.startsWith("blob:"), wkAlive, wkEq: Boolean(wkB && Buffer.compare(wkB, wkp) === 0), wkRev };
      } finally { globalThis.Worker = oW; globalThis.fetch = oF; globalThis.AudioContext = oC; globalThis.AudioWorkletNode = oN; }
    }
    // 11i
    {
      const k = await loadKernel(), stLog = [];
      const s = new DesktopHostShim(k, { framedRo: false, onStatusChange: (t) => stLog.push(t) }); s.bootDesktop(1280, 800, 1000);
      const bf = new Map(); let hold = false, rel = null, paused = null;
      s.opfs._dir = {
        async getFileHandle(n) { return { async createWritable() { let pd = null; return { async write(d) { pd = d; if (hold && n === "files_index.json") { hold = false; paused?.(); await new Promise((r) => { rel = r; }); } }, async close() { bf.set(n, pd); } }; } }; },
        async removeEntry(n) { bf.delete(n); },
      };
      s.opfs.backend = "opfs";
      const runR = async (setup, fn) => {
        const uLs = s.unlockWithFixture("alien-demo-unlock").lock_state;
        const sOk = setup ? await setup() : true;
        if (sOk !== true) return { uLs, sOk };
        const snap = JSON.stringify(s.opfs.list()); hold = true; rel = null;
        const pp = new Promise((r) => { paused = r; }), opP = fn(); await pp;
        const sk = s.triggerSak(1).status, l0 = stLog.length, t0 = stLog[l0 - 1]; rel();
        const r = await opP;
        return { uLs, sOk, sk, ok: r.ok, code: r.code, rolled: JSON.stringify(s.opfs.list()) === snap, stSame: stLog.length === l0 && stLog[stLog.length - 1] === t0 };
      };
      const r1 = await runR(null, () => s.createFilesEntry("raced_new.txt", "secret"));
      const r2 = await runR(null, () => s.saveSelectedFileEdit("mutated content", 1));
      const r3 = await runR(null, () => s.deleteFilesEntryById(1));
      const r4 = await runR(() => { const ov = s.openOverlay("consent_cam", 0); return s.actOnOverlay("allow", "", ov.overlay_presented_ms + 450).cam_live === true; }, () => s.captureCameraSnapshot());
      const noBlob = !bf.has("blob_20.png") && ![...bf.keys()].some((x) => x.startsWith("blob_"));
      s.destroy(); out.i = { rows: [r1, r2, r3, r4], noBlob };
    }
    // 11c + 11d + 11e + 11f-tel
    {
      const k = await loadKernel(), s = new DesktopHostShim(k, { framedRo: false }); s.bootDesktop(1280, 800, 1000); const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
      const sn0 = (await s.captureCameraSnapshot()).ok;
      const cO = s.openOverlay("consent_cam", 0), cA = s.actOnOverlay("allow", "", cO.overlay_presented_ms + 450).cam_live;
      const g0 = s.getPicGallery().length, sn1 = (await s.captureCameraSnapshot()).ok, g1 = s.getPicGallery().length;
      const pO = s.openOverlay("consent_photo", 0), pA = s.actOnOverlay("allow", "sunrise.png", pO.overlay_presented_ms + 450);
      const ex = s.exportCurrentPng(), stopC = s.stopCamera().ok;
      const br = s.launchApp("alien-browser"), u0 = s.browserUrl;
      const navRes = ["alien://os/caps", "alien://os/proofs", "alien://os/bench"].map((u) => ({ ok: s.navigateBrowser(u).ok === true, url: s.browserUrl }));
      const back1 = s.browserBack().url, back2 = s.browserBack().url, fwd1 = s.browserForward().url;
      const badUrls = ["javascript:alert(1)", "file:///etc/passwd", "http://evil.example/", "https://evil.example/x", "alien://os/unknown"].map((u) => { const v = validateBrowserUrl(u).ok, nr = s.navigateBrowser(u); return { vOk: v, nrOk: nr.ok, code: String(nr.code || ""), url: s.browserUrl, err: String(s.browserError || "") }; });
      const bBef = s.getWindows().windows.find((w) => w.sid === br.sid);
      const mx = s.maximizeWindow(br.sid), sl = s.snapWindow(br.sid, "left"), sr = s.snapWindow(br.sid, "right"), rs = s.restoreWindow(br.sid);
      s.focusWindow(br.sid);
      const altUp = s.handleRoutedKey({ kind: "KEY-DOWN", key: "ArrowUp", code: "ArrowUp", altKey: true, ctrlKey: false, repeat: false, ime: "ordinary" }, null);
      const mw = s.getWindows().windows.find((w) => w.sid === br.sid);
      s.handleCanvasPointer({ kind: "PTR-DOWN", pointerId: 1, button: 0, x: mw.x + mw.w - 40, y: mw.title_y + 14, viewEpoch: 1 });
      const restW = s.getWindows().windows.find((w) => w.sid === br.sid).w;
      const tOn = s.toggleTelemetryHud(), tOff = s.toggleTelemetryHud();
      s.destroy();
      out.cde = {
        uLs, sn0, cA, sn1, gDiff: g1 - g0, pAOk: pA.ok, pAG: pA.photo_granted, exOk: ex.ok && ex.validPng && ex.blob instanceof Blob && ex.blob.type === "image/png" && verifyPngBytes(ex.bytes).ok, exSig: [ex.bytes[0], ex.bytes[1], ex.bytes[2], ex.bytes[3]], stopC,
        brOk: br.ok, u0, navRes, back1, back2, fwd1, badUrls,
        mx: { ok: mx.ok, x: mx.x, y: mx.y, ty: mx.title_y, w: mx.w, h: mx.h, subOk: mx.sub_sid > 0 && mx.sub_w === 1260 && mx.sub_h === 656 },
        sl: { ok: sl.ok, x: sl.x, y: sl.y, ty: sl.title_y, w: sl.w, h: sl.h, subOk: sl.sub_sid > 0 && sl.sub_w === 614 && sl.sub_h === 592 },
        sr: { ok: sr.ok, x: sr.x, y: sr.y, ty: sr.title_y, w: sr.w, h: sr.h, subOk: sr.sub_sid > 0 && sr.sub_w === 614 && sr.sub_h === 592 },
        rs: { ok: rs.ok, restored: rs.restored, eq: rs.x === bBef.x && rs.y === bBef.y && rs.w === bBef.w && rs.h === bBef.h },
        altUp, mwW: mw.w, restEq: restW === bBef.w,
        tOn: { vis: tOn.visible, ok: tOn.fps > 0 && tOn.wasmMemMiB > 0 && tOn.activeWindows >= 1, aos: tOn.aosd1Short }, tOffVis: tOff.visible,
      };
    }
    // 11f-neg13: authEpoch race
    {
      const oF = globalThis.fetch, oW = globalThis.Worker, oA = globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__; let term = 0;
      try {
        const wsB = fs.readFileSync(path.join(DIST_DIR, "desktop_worker.mjs")), wb = fs.readFileSync(path.join(DIST_DIR, "alien_pic.wasm"));
        const mr = { worker_sha256: sha256Hex(wsB), workers: { alien_pic: { file: "alien_pic.wasm", cid: sha256Hex(wb), min_pages: 1, max_pages: 512 }, ui_decode: { file: "alien_pic.wasm", cid: sha256Hex(wb), min_pages: 1, max_pages: 512 } } };
        let relF, relT = null, tGate = null, tPost = 0; const fGate = new Promise((r) => { relF = r; });
        globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ = true;
        globalThis.fetch = async (u) => { if (String(u).includes("desktop_worker.mjs")) return { ok: true, arrayBuffer: async () => toAb(wsB) }; await fGate; return { ok: true, arrayBuffer: async () => toAb(wb) }; };
        globalThis.Worker = class {
          constructor() { this.ls = new Set(); } addEventListener(t, f) { if (t === "message") this.ls.add(f); } removeEventListener(t, f) { if (t === "message") this.ls.delete(f); }
          postMessage(m) {
            if (m.type === "decode_tile") { const sd = () => { for (const f of this.ls) f({ data: { type: "tile_ok", reqId: m.reqId } }); }; tPost++; if (tGate && tPost > 1) tGate.then(() => setTimeout(sd, 1)); else setTimeout(sd, 1); return; }
            const r = m.type === "boot" ? { type: "boot_ok", cid: m.expectedCid, memMin: 1, memMax: 512 } : m.type === "step" ? { type: "step_ok", reqId: m.reqId, result: {} } : null;
            if (r) setTimeout(() => { for (const f of this.ls) f({ data: r }); }, 1);
          }
          terminate() { term++; }
        };
        const s = new DesktopHostShim(await loadKernel(), { manifest: mr }); s.bootDesktop(640, 480, 1000); s.unlockWithFixture("alien-demo-unlock", 1200);
        const bp = s.ensureCertifiedWorker("alien-pic"); await sleep(10); s.teardownMediaAndWorkers(); s.locked = false; relF();
        const bRes = await bp, hasStale = s.workers.has("alien-pic"), fRes = await s.ensureCertifiedWorker("alien-pic"), hasFresh = s.workers.has("alien-pic"), term0 = term;
        const pool = s.decoderPool, c0 = pool.completedCount, a0 = pool.abortedCount; tGate = new Promise((r) => { relT = r; });
        const tp = s.decodeFilesTiles(); for (let i = 0; i < 2000 && tPost < 2; i++) await sleep(1);
        const tp2 = tPost; s.authEpoch++; relT(); tGate = null;
        const stT = await tp, dt0 = s.decodedTiles, dC = pool.completedCount - c0, dA = pool.abortedCount - a0;
        const frT = await s.decodeFilesTiles(), dt1 = s.decodedTiles;
        out.neg13 = { bNull: bRes === null, hasStale, fBoot: Boolean(fRes?.booted), hasFresh, term: term0, tp2, stT, dt0, dC, dA, frOk: frT >= 1 && dt1 === frT };
      } finally { globalThis.fetch = oF; globalThis.Worker = oW; globalThis.__ALIEN_TEST_ALLOW_PATH_WORKER__ = oA; }
    }
    // 11-ios-evr
    {
      const k = await loadKernel(); let vq = true;
      const mkV = () => ({ visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: vq, inStage: true, identityTransform: true, viewEpoch: 1, qualified: vq });
      const s = new DesktopHostShim(k, { measureView: mkV }); s.bootDesktop(512, 300, 1000);
      const lk0 = s.locked, pk0 = s.pendingHandoffKind; let rc = 0; const oR = s.recomposeViewport.bind(s); s.recomposeViewport = (...a) => { rc++; return oR(...a); };
      s.lastHandoff = null; let noStorm = true; for (let i = 0; i < 10; i++) if (s.syncViewportChange(512, 300, mkV()).recomposed !== false) noStorm = false;
      s.lastHandoff = { ok: true, latched: false }; vq = false; if (s.syncViewportChange(512, 300, mkV()).recomposed !== false) noStorm = false;
      vq = true; if (s.syncViewportChange(512, 300, mkV()).recomposed !== false) noStorm = false; const rc0 = rc;
      vq = false; const uK = s.unlockWithFixture("alien-demo-unlock", 1100), lkK = s.locked, pkK = s.pendingHandoffKind;
      const rq = [], coal = createViewportSyncCoalescer(() => { s.syncViewportChange(512, 300, mkV()); }, (cb) => rq.push(cb));
      for (let i = 0; i < 10; i++) coal.schedule(); const rq1 = rq.length; rq.shift()(); const rc1 = rc;
      vq = true; for (let i = 0; i < 20; i++) coal.schedule(); const rq2 = rq.length; rq.shift()();
      const rc2 = rc, lkA = s.locked, pkA = s.pendingHandoffKind, fOk = s.launchApp("alien-files").ok;
      const rcB = rc; let noU = true; for (let i = 0; i < 10; i++) if (s.syncViewportChange(512, 300, mkV()).recomposed !== false) noU = false;
      const dprV = { ...mkV(), dpr: 2 }, dprR = s.syncViewportChange(512, 300, dprV).reason, rcDpr = rc - rcB, dprSt = s.syncViewportChange(512, 300, dprV).recomposed;
      s.latchLateFramedRo(); const rcF = rc; s.pendingHandoffKind = "neutral";
      vq = false; s.syncViewportChange(512, 300, { ...mkV(), dpr: 2 }); vq = true; const frR = s.syncViewportChange(512, 300, { ...mkV(), dpr: 2 }).recomposed;
      s.haltTrap("test-halt"); const hlR = s.syncViewportChange(512, 300, { ...mkV(), dpr: 2 }).recomposed, rcEnd = rc - rcF;
      coal.cancel(); const cancS = coal.schedule();
      const oRaf = globalThis.requestAnimationFrame, aq = []; globalThis.requestAnimationFrame = (cb) => { aq.push(cb); return aq.length; };
      let asyncR;
      try {
        const kA = await loadKernel(); let qA = true;
        const mA = () => ({ visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: qA, inStage: true, identityTransform: true, viewEpoch: 1, qualified: qA });
        const sA = new DesktopHostShim(kA, { measureView: mA });
        const aC = createViewportSyncCoalescer(() => { sA.syncViewportChange(sA.curW, sA.curH, mA()); }, (cb) => aq.push(cb));
        sA._scheduleViewportSync = () => aC.schedule(); sA.bootDesktop(512, 300, 2000);
        const aq0 = aq.length; aq.shift()(); const pkA0 = sA.pendingHandoffKind;
        qA = false; const uA = sA.unlockWithFixture("alien-demo-unlock", 2100).ok, ad0 = sA.gate.activeDrawId !== 0;
        qA = true; const sy0 = sA.syncViewportChange(512, 300, mA()).recomposed, ad1 = sA.gate.activeDrawId !== 0;
        aq.shift()(); const lk1 = sA.locked, aq1 = aq.length; aq.shift()(); const aq2 = aq.length; aq.shift()();
        const lk2 = sA.locked, pkA1 = sA.pendingHandoffKind;
        qA = false; sA.triggerSak(1); aq.shift()(); const pkLk = sA.pendingHandoffKind;
        let ret = 0; for (let i = 0; i < 12; i++) { sA._lastViewQualified = false; qA = true; if (sA.syncViewportChange(512, 300, mA()).recomposed) { ret++; qA = false; while (aq.length) aq.shift()(); } }
        sA.overlayPress = { id: 1 }; qA = false; const dR = sA.syncViewportChange(512, 300, { ...mA(), dpr: 2 }).reason; while (aq.length) aq.shift()();
        const rcRst = sA._handoffRetryCount, ovClr = sA.overlayPress === null;
        let r8Ok = true; for (let i = 0; i < 8; i++) { sA._lastViewQualified = false; qA = true; if (sA.syncViewportChange(512, 300, { ...mA(), dpr: 2 }).reason !== "handoff_retry") r8Ok = false; qA = false; while (aq.length) aq.shift()(); }
        const rc8 = sA._handoffRetryCount; qA = true;
        const dimR = sA.syncViewportChange(640, 360, { ...mA(), dpr: 2, w: 640, h: 360, backingW: 640, backingH: 360, cssW: 640, cssH: 360 }).reason;
        while (aq.length) aq.shift()(); const rcFin = sA._handoffRetryCount, pkFin = sA.pendingHandoffKind; aC.cancel();
        asyncR = { aq0, pkA0, uA, ad0, sy0, ad1, lk1, aq1, aq2, lk2, pkA1, pkLk, ret, dR, rcRst, ovClr, r8Ok, rc8, dimR, rcFin, pkFin };
      } finally { globalThis.requestAnimationFrame = oRaf; }
      out.ios = { lk0, pk0, noStorm, rc0, uKOk: uK.ok, lkK, pkK, rq1, rc1, rq2, rc2, lkA, pkA, fOk, noU, dprR, rcDpr, dprSt, frR, hlR, rcEnd, cancS, asyncR };
    }
    return out;
  },

  async g12() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "desktop_manifest.json"), "utf8"));
    const fetched = [], lFetch = async (u) => { fetched.push(String(u)); const b = fs.readFileSync(path.join(DIST_DIR, String(u).replace(/^\.\//, ""))); return { ok: true, json: async () => JSON.parse(b.toString("utf8")), arrayBuffer: async () => toAb(b) }; };
    const booted = await bootVerifiedDesktop({ fetchFn: lFetch, w: 1280, h: 800, nowMs: 1000 });
    const coldV16 = fetched.some((u) => u.includes("alien_browser_v16.wasm")), st0 = booted.shim.browserV16.getState();
    const s = booted.shim; const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
    const apps = [s.launchApp("alien-pic").ok, s.launchApp("alien-browser").ok, s.launchApp("sec-inspector").ok];
    const cB = s.recomposeViewport(1280, 800, { camInd: true }).ok, cLive0 = s.camLive;
    const stB = s.kernel.execHostCtrl({ op: "host_status" }), uB = s.browserUrl, eB = s.browserError;
    const scLen = ATTACK_SCENARIOS.length, rep = await runAllAttackScenarios(s);
    const stA = s.kernel.execHostCtrl({ op: "host_status" });
    const untouched = s.camLive === true && Boolean(stA.cam_live) === Boolean(stB.cam_live) && stA.submission_id === stB.submission_id && s.browserUrl === uB && s.browserError === eB;
    const byId = Object.fromEntries(rep.results.map((r) => [r.id, r]));
    const single = await runAttackScenario(s, "spoof-tcb-strip");
    const vUrls = [validateV16LabUrl(V16_LAB_URL).ok, validateV16LabUrl("javascript:alert(1)").ok, validateV16LabUrl("file:///etc/passwd").ok];
    const tBr = new AlienBrowserV16Bridge({ manifest: man });
    const tRes = await tBr.loadEngine({ manifest: man, fetchFn: async () => { const o = Buffer.from(fs.readFileSync(path.join(DIST_DIR, "alien_browser_v16.wasm"))); o[o.length - 1] ^= 0xff; return { ok: true, arrayBuffer: async () => toAb(o) }; } });
    const vLoad = await s.browserV16.loadEngine({ manifest: man, fetchFn: lFetch }), fc1 = s.browserV16.getState().fetchCount;
    const presets = V16_PRESETS.map((p) => { const rr = s.browserV16.renderPreset(p.id, 320, 200, null); let nz = 0; for (let i = 0; i < (rr.rgba?.length || 0); i += 64) if (rr.rgba[i] !== 0) nz++; return { ok: rr.ok, len: rr.rgbaLen, aud: rr.audit?.ok, pat: rr.patch?.ok, nz }; });
    const oAl = s.browserV16.e.alien_wasm_alloc, oFr = s.browserV16.e.alien_wasm_free, live = new Map(); let fCalls = 0, freeOk = true;
    s.browserV16.e = { ...s.browserV16.e, alien_wasm_alloc: (n) => { const p = oAl(n); if (p > 0) live.set(p, n); return p; }, alien_wasm_free: (p, n) => { fCalls++; if (typeof n !== "number" || live.get(p) !== n) freeOk = false; live.delete(p); return oFr(p, n); } };
    let mem2 = 0, repOk = true;
    for (let i = 0; i < 12; i++) { const rr = s.browserV16.renderPreset(V16_PRESETS[i % V16_PRESETS.length].id, 480, 280, null); if (!rr.ok || live.size !== 0) repOk = false; if (i === 1) mem2 = s.browserV16.e.memory.buffer.byteLength; }
    const memGrow = s.browserV16.e.memory.buffer.byteLength - mem2;
    const nanR = s.browserV16.renderPreset("grid-dashboard", NaN, NaN, null), nanFree = live.size === 0;
    s.browserV16.e = s.browserV16.instance.exports;
    const occV = { visible: true, w: 512, h: 300, backingW: 512, backingH: 300, cssW: 512, cssH: 300, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, inStage: true, identityTransform: true, panelOccluded: true };
    const occQv = qualifyView(occV), occG = new PresentationGate(); occG.installAuthority(1, "ordinary", []);
    const occW = occG.tryWriteCut({ authorityGen: 1, frameClass: "ordinary", submissionId: 1, stripVerified: true, indicators: [] }, occV, () => { throw new Error("no"); });
    // 12d
    const kF = await loadKernel(); let dOpen = true, hCalls = 0;
    const sF = new DesktopHostShim(kF, { onHideDrawers: () => { hCalls++; dOpen = false; }, measureStageDims: () => (dOpen ? { cw: 920, ch: 760 } : { cw: 1280, ch: 760 }) });
    sF.bootDesktop(920, 760, 1000); const uLs12d = sF.unlockWithFixture("alien-demo-unlock", 1100).lock_state, cw0 = sF.curW;
    sF.bumpUiFence("watchdog"); const cw1 = sF.curW, fbLen = sF.kernel.readFramebufferRgba(1280, 760).length;
    sF.destroy(); s.destroy();
    return {
      coldV16, loaded0: st0.loaded, fc0: st0.fetchCount, uLs, apps, cB, cLive0, scLen,
      rep: { tot: rep.total, blk: rep.blockedCount, all: rep.allBlocked, strip: rep.stripOk }, untouched,
      atk: { spoofPar: byId["spoof-tcb-strip"].strip_digest_parity, spoofCode: byId["spoof-tcb-strip"].kernel_replies.forged.code, camOff: byId["rogue-camera-snap"].cam_off, prov: byId["cross-domain-exfil"].provenance_rows, rBlk: byId["receipt-replay"].blocked, rBurn: byId["receipt-replay"].first_burn_ok, rRep: byId["receipt-replay"].replay_blocked, rGest: byId["receipt-replay"].gesture_replay_blocked, navPres: byId["hostile-nav"].url_preserved, navJs: byId["hostile-nav"].kernel_replies.js.code, navNet: byId["hostile-nav"].kernel_replies.net.status },
      single: { blk: single.blocked, stOk: single.strip_ok, par: single.strip_digest_parity },
      vUrls, tOk: tRes.ok, tErr: tRes.error || "", tLoaded: tBr.getState().loaded, vLoadOk: vLoad.ok, vCidMatch: vLoad.cid === man.browser_v16.cid, fc1,
      presets, freeOk, repOk, fCalls, memGrow, nan: { ok: nanR.ok, w: nanR.w, h: nanR.h, free: nanFree },
      occQv, occW: occW.written, occR: occW.reason, f12d: { uLs: uLs12d, cw0, dOpen, hCalls, cw1, fbLen },
    };
  },

  async g13() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "desktop_manifest.json"), "utf8"));
    const k = await loadKernel(), s = new DesktopHostShim(k, { manifest: man }); s.bootDesktop(1280, 800, 1000);
    const uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state, coldNull = s.v2Shell.storeBridge === null;
    const fW = s.launchApp("alien-files"), pW = s.launchApp("alien-pic");
    const snL = s.v2Shell.snapWindow(fW.sid, "left"), snR = s.v2Shell.snapWindow(pW.sid, "right");
    const norm = new InputNormalizer(), vw = { visible: true, w: 1280, h: 800, dpr: 1, ox: 0, oy: 0, top: true, opener: false, inViewport: true, identityTransform: true };
    const e1 = norm.onPointerEvent({ type: "pointerdown", pointerType: "mouse", pointerId: 1, buttons: 1, button: 0, clientX: 60, clientY: 50, timeStamp: 10 }, vw, true);
    const e2 = norm.onPointerEvent({ type: "pointerdown", pointerType: "mouse", pointerId: 1, buttons: 5, button: 2, clientX: 65, clientY: 50, timeStamp: 20 }, vw, true);
    const e3 = norm.onPointerEvent({ type: "pointermove", pointerType: "mouse", pointerId: 1, buttons: 4, button: -1, clientX: 70, clientY: 50, timeStamp: 30 }, vw, true);
    const chordUp = e3.some((r) => r.kind === "PTR-UP" && r.button === 0);
    const rPtr = [s.v2Shell.routePointer(e1[0], fW.sid, 1).ok, s.v2Shell.routePointer(e2[0], fW.sid, 1).ok, s.v2Shell.routePointer(e3[0], fW.sid, 1).ok];
    const t1 = norm.onPointerEvent({ type: "pointerdown", pointerType: "touch", pointerId: 9, button: 0, clientX: 100, clientY: 50, timeStamp: 40 }, vw, true);
    const t2 = norm.onPointerEvent({ type: "pointermove", pointerType: "touch", pointerId: 9, button: -1, clientX: 120, clientY: 50, timeStamp: 50 }, vw, true);
    const rt1 = s.v2Shell.routePointer(t1[0], fW.sid, 1).ok, rt2 = s.v2Shell.routePointer(t2[0], fW.sid, 1), drainOk = s.v2Shell.drainPointerQueue().ok;
    const waS = s.v2Shell.applyWorkArea(200, 100, 0), waB = s.v2Shell.applyWorkArea(1280, 800, 0);
    const impW = k.execHostCtrl({ op: "ui_clip_write", dom: 3, args: ["spoof", 1, 0] });
    s.focusWindow(fW.sid); const g3 = k.execHostCtrl({ op: "host_mint_gesture", dom: 3, gen: 1, sid: fW.sid });
    const cw3 = s.v2Shell.clipWrite("alien-files", "hello-v2-clip", g3.gesture, fW.surface_handle || 0);
    s.focusWindow(pW.sid); const crU = s.v2Shell.clipRead("alien-pic", 1);
    const pr6 = s.v2Shell.clipPastePrompt(6, 1), pres6 = s.v2Shell.clipPastePresent(), mnE = s.v2Shell.clipGrantMint(true);
    const tNow = Math.max(1150, k._lastNowMs || 1150);
    const tkP = k.execHostCtrl({ op: "host_tick", now_ms: tNow + 450, wall_ms: tNow + 450 }).ok;
    const mn6 = s.v2Shell.clipGrantMint(true), cr6 = s.v2Shell.clipRead("alien-pic", 1), cr6R = s.v2Shell.clipRead("alien-pic", 1);
    const bW = s.launchApp("alien-browser"), wsPre = s.getWindows();
    const bPre = wsPre.windows.find((w) => w.sid === bW.sid), subPre = wsPre.windows.find((w) => w.dom === 100);
    const badSn = s.snapWindow(bW.sid, "left", { x: 0, y: 0, evUs: (tNow + 450) * 1000 }).ok;
    const wsPost = s.getWindows(), bPost = wsPost.windows.find((w) => w.sid === bW.sid), subPost = wsPost.windows.find((w) => w.dom === 100);
    const snapUnch = bPost.w === bPre.w && bPost.h === bPre.h && (!subPre || !subPost || (subPost.w === subPre.w && subPost.h === subPre.h));
    const tBase = Math.max(tNow + 450, k._lastNowMs || 1600); let petOk = true;
    for (let i = 1; i <= 6; i++) { const t = tBase + i * 250, tk = k.execHostCtrl({ op: "host_tick", now_ms: t, wall_ms: t }); if (tk.ok !== true || tk.watchdog_gap !== false || tk.lock_state !== 1) petOk = false; }
    const fReas = [], oF = k.onFence; k.onFence = (r, g) => { fReas.push(r); oF?.(r, g); };
    const tSt = tBase + 6 * 250 + 1400, tkSt = k.execHostCtrl({ op: "host_tick", now_ms: tSt, wall_ms: tSt }), sLk = s.locked;
    // Store
    const k2 = await loadKernel(), s2 = new DesktopHostShim(k2, { manifest: man }); s2.bootDesktop(1280, 800, 1000);
    const uLs2 = s2.unlockWithFixture("alien-demo-unlock", 1100).lock_state;
    const pvB = fs.readFileSync(path.join(DIST_DIR, "alien_pkg_verify.wasm")), pkgB = fs.readFileSync(path.join(DIST_DIR, "alien_calc.aospkg2")), anc = fs.readFileSync(path.join(DIST_DIR, "store_anchor.json"), "utf8");
    let vL = 0; const deny = await s2.v2Shell.installPackageBytes(pkgB, anc, { loadWasmBytes: async () => { vL++; return pvB; } });
    const badAbi = validateWorkerWasmSchema(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]), { requireStoreAbi: true, maxPages: 64 }).ok;
    let term1 = false, calcAbiOk = false, calcInitOk = false, calcBig = false;
    const inst = await s2.v2Shell.installPackageBytes(pkgB, anc, {
      loadWasmBytes: async () => { vL++; return pvB; },
      confirmFn: async () => { const n2 = Math.max(1150, k2._lastNowMs || 1150); k2.execHostCtrl({ op: "host_tick", now_ms: n2 + 450, wall_ms: n2 + 450 }); return true; },
      launchWorker: async (wb, tok) => {
        const abi = validateWorkerWasmSchema(wb, { requireStoreAbi: true, maxPages: 64 }); calcAbiOk = abi.ok;
        const mem = new WebAssembly.Memory({ initial: abi.memMin, maximum: abi.memMax });
        const { instance } = await WebAssembly.instantiate(wb, { env: { memory: mem, port_exec: () => 0n, port_read: () => 0n, port_wait: () => 0n } });
        calcInitOk = Number(instance.exports.alien_lib_init()) === 0; const co = instance.exports.worker_step(400n, 260n); calcBig = typeof co === "bigint";
        return { ok: true, token_id: tok.token_id, calcOut: Number(co), worker: { terminate: () => { term1 = true; } } };
      },
    });
    const dupRel = s2.v2Shell.relaunchStoreApp("org.alien.calc");
    const badP = new Uint8Array(pkgB); badP[badP.length - 20] ^= 1;
    const badPRes = (await s2.v2Shell.installPackageBytes(badP, anc, { confirmFn: async () => true })).ok;
    const badUn = s2.v2Shell.uninstallStoreApp("org.alien.nonexistent").ok, termAfterBadUn = term1;
    const fsEp0 = s2.fsSync.authEpoch; s2.triggerSak(1);
    const fsEpUp = s2.fsSync.authEpoch > fsEp0, termAfterSak = term1, swSize0 = s2.v2Shell.storeWorkers.size;
    const tU2 = Math.max(2500, (k2._lastNowMs || 2500) + 100), u2Ls = s2.unlockWithFixture("alien-demo-unlock", tU2).lock_state;
    const calcW = fs.readFileSync(path.join(DIST_DIR, "alien_calc.wasm")), expSha = inst.report.wasm_sha256;
    const mTok = { token_id: 99, wasm_sha256: expSha, boot_id: 1, session_fence_gen: 2, reg_rev: 2, dom: 65, endpoint_gen: 2 };
    const oRel = s2.v2Shell.relaunchStoreApp.bind(s2.v2Shell), oEx = s2.v2Shell._execCtrl.bind(s2.v2Shell);
    s2.v2Shell.relaunchStoreApp = () => ({ ok: true, launch_token: mTok }); let finArgs = null;
    s2.v2Shell._execCtrl = (op, a, e) => (op === "ui_store_relaunch" && a[0] === "finalize" ? ((finArgs = a), { ok: true, published: true }) : oEx(op, a, e));
    s2.v2Shell.storeWasmCache.clear(); let badLRan = false;
    const badRel = await s2.v2Shell.relaunchAndBootStoreApp("org.alien.calc", { loadAppWasmBytes: async () => new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]), launchWorker: async () => { badLRan = true; return { ok: true, worker: { terminate() {} } }; } });
    let term2 = false;
    const goodRel = await s2.v2Shell.relaunchAndBootStoreApp("org.alien.calc", { loadAppWasmBytes: async () => calcW, launchWorker: async (_w, tok) => ({ ok: true, token_id: tok.token_id, worker: { terminate: () => { term2 = true; } } }) });
    s2.v2Shell.relaunchStoreApp = oRel; s2.v2Shell._execCtrl = oEx;
    const fLs = [], mkF = () => ({ hidden: true, className: "", textContent: "", firstChild: null, children: [], appendChild(c) { this.children.push(c); if (!this.firstChild) this.firstChild = c; return c; }, removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); this.firstChild = this.children[0] || null; }, addEventListener(ev, fn) { fLs.push({ ev, fn, el: this }); } });
    const fDr = mkF(); s2.v2Shell.bindDom({ getElementById: (id) => (id === "v2-shell-drawer" ? fDr : null), createElement: () => mkF() });
    const dr0 = s2.input.droppedUntrusted, pP = s2.v2Shell._promptStoreConfirm({ app_id: "org.alien.calc", app_svn: 1 }, { reserved_dom: 66 });
    for (const l of fLs) l.fn({ isTrusted: false }); const drUp = s2.input.droppedUntrusted > dr0;
    s2.v2Shell.onLockFence(); const pRes = await pP, term2A = term2;
    const un1 = s2.v2Shell.uninstallStoreApp("org.alien.calc");
    s2.v2Shell._dom = { doc: {}, drawer: { hidden: true } };
    const domC = await s2.v2Shell.installPackageBytes(pkgB, anc, { confirmFn: async () => { const n3 = Math.max(1600, k2._lastNowMs || 1600); k2.execHostCtrl({ op: "host_tick", now_ms: n3 + 450, wall_ms: n3 + 450 }); return true; }, launchWorker: async (_w, tok) => ({ ok: true, token_id: tok.token_id, worker: { terminate() {} } }) });
    const un2 = s2.v2Shell.uninstallStoreApp("org.alien.calc").ok; s2.v2Shell._dom = null;
    s.destroy(); s2.destroy();
    return {
      uLs, coldNull, fOk: fW.ok, pOk: pW.ok, snL: [snL.ok, snL.x, snL.y, snL.w, snL.h], snR: [snR.ok, snR.x, snR.y, snR.w, snR.h],
      chordUp, rPtr, rt1, rt2Ok: rt2.ok, held1: rt2.ingress.events[0].held_seqs.length === 1, drainOk,
      wa: { sOk: waS.ok, susp: waS.viewport_suspended, pfg: waS.ptr_fence_gen >= 1, bOk: waB.ok, bSusp: waB.viewport_suspended, sfgEq: waB.session_fence_gen === waS.session_fence_gen },
      clip: { impOk: impW.ok, impC: impW.code, g3Ok: g3.ok, cwOk: cw3.ok, cwNoSeq: cw3.clip_seq === undefined, crUOk: crU.ok, crUC: crU.code, prOk: pr6.ok && pr6.overlay_opened, prClean: pr6.unconfirmable === undefined && pr6.consent_id === undefined && pr6.action_digest === undefined, presOk: pres6.ok && pres6.presented, mnEOk: mnE.ok, mnEC: mnE.code, tkP, mn6Ok: mn6.ok, mn6Ev: mn6.event, cr6Ok: cr6.ok, cr6P: cr6.payload, cr6NoSeq: cr6.clip_seq === undefined, cr6Sinks: (cr6.merged_sinks & 2) === 2 && (cr6.merged_sinks & 16) === 0, cr6ROk: cr6R.ok, cr6RC: cr6R.code },
      m4: { bOk: bW.ok, badSn, snapUnch },
      wd: { petOk, ok: tkSt.ok, gap: tkSt.watchdog_gap, lk: tkSt.locked, ls: tkSt.lock_state, hasReas: fReas.includes("watchdog_gap"), sLk },
      store: { uLs2, denyOk: deny.ok, denySt: deny.stage, badAbi, instOk: inst.ok, vL, dom: inst.committed?.dom, pub: inst.published?.published, calcAbiOk, calcInitOk, calcBig, dupOk: dupRel.ok, dupC: dupRel.code, badPRes, badUn, termAfterBadUn, fsEpUp, termAfterSak, swSize0, u2Ls, badRelOk: badRel.ok, badRelC: badRel.code, badLRan, goodRelOk: goodRel.ok, finShaOk: finArgs?.[2] === expSha, drUp, pRes, term2A, un1Ok: un1.ok, un1Hwm: un1.dom_hwm, domCOk: domC.ok, un2 },
    };
  },
  async g14() {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "desktop_manifest.json"), "utf8"));
    const adspB = fs.readFileSync(path.join(DIST_DIR, "alien_audio_dsp.unshared.wasm"));
    const adspImpLen = WebAssembly.Module.imports(new WebAssembly.Module(adspB)).length;
    let coldF = 0; const cFetch = async () => { coldF++; return { ok: false, status: 404, arrayBuffer: async () => new ArrayBuffer(0) }; };
    const kA = await loadKernel(), sA = new DesktopHostShim(kA, { manifest: man, fetchImpl: cFetch, measureViewFn: () => ({ qualified: true, w: 640, h: 400 }) });
    sA.bootDesktop(640, 400, 1000); sA.unlockWithFixture("alien-demo-unlock", 1100);
    const cold0 = coldF, preT = sA.v2Shell.runTermCommand("eval (+ 1 1)"), ltA = sA.launchApp("alien-term");
    const siA = sA.v2Shell.selfInfo("alien-term");
    const kB = await loadKernel(), sB = new DesktopHostShim(kB, { manifest: man, fetchImpl: cFetch, measureViewFn: () => ({ qualified: true, w: 640, h: 400 }) });
    sB.bootDesktop(640, 400, 9000); sB.unlockWithFixture("alien-demo-unlock", 9100); sB.launchApp("alien-files"); sB.launchApp("alien-pic");
    const ltB = sB.launchApp("alien-term"), siB = sB.v2Shell.selfInfo("alien-term");
    const twB = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, "alien_term.wasm")));
    const rFs = sA.v2Shell.runTermCommand("fs ls");
    const rEv = await sA.v2Shell.runTermCommandAsync("eval (+ 20 22)", { termWasmBytes: twB });
    const rDv = await sA.v2Shell.runTermCommandAsync("eval (/ 1 0)", { termWasmBytes: twB });
    const rLk = sA.v2Shell.runTermCommand("lock"), lkAfterHint = sA.locked;
    const tb = 50000;
    await sA.v2Shell.runTermCommandAsync("eval (+ 1 1)", { nowMs: tb, simulateTimeout: true });
    await sA.v2Shell.runTermCommandAsync("eval (+ 1 1)", { nowMs: tb + 1000, simulateTrap: true });
    await sA.v2Shell.runTermCommandAsync("eval (+ 1 1)", { nowMs: tb + 2000, simulateTimeout: true });
    const rBud = await sA.v2Shell.runTermCommandAsync("eval (+ 20 22)", { nowMs: tb + 3000, termWasmBytes: twB });
    sA.closeWindow(sA.appWindows.get("alien-term").sid);
    const tl0 = sA.v2Shell._termLines.length, postCl = sA.v2Shell.runTermCommand("help").code;
    const camId = sA.v2Shell.cameraSlot.sensorId, micId = sA.v2Shell.micSlot.sensorId, micSt0 = sA.v2Shell.micSlot.slotState;
    const preAtt = (await sA.v2Shell.attachLazyAdsp()).ok;
    const uncD = await sA.v2Shell.micSlot.start({ mode: "fixture" }), uncS = await sA.v2Shell.startSensorSlot(SENSOR_MIC, { mode: "fixture" });
    const snPre = sA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC);
    const procB = fs.readFileSync(path.join(DIST_DIR, "desktop_adsp_processor.mjs")), badW = new Uint8Array(adspB); badW[badW.length - 1] ^= 0xff;
    const fDoc = { createElement(t) { return { tagName: t.toUpperCase(), style: {}, attrs: {}, children: [], textContent: "", setAttribute(k, v) { this.attrs[k] = String(v); }, getAttribute(k) { return this.attrs[k]; }, appendChild(c) { this.children.push(c); return c; }, removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); }, addEventListener() {}, removeEventListener() {} }; } };
    sA.v2Shell.audioMonitorUi = mountAudioMonitorPanel(fDoc.createElement("div"), { document: fDoc });
    sA.launchApp("alien-pic"); const om = sA.openOverlay("consent_mic", 0), am = sA.actOnOverlay("allow", "", om.overlay_shown_ms + 450);
    await sleep(10);
    const snLive = sA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC), micSt1 = sA.v2Shell.micSlot.slotState, obsNonNull = sA.v2Shell.adspObserver !== null;
    sA.v2Shell.micSlot._cycle.audioCtx = { audioWorklet: { addModule: async () => {} } };
    const tRes = await sA.v2Shell.attachLazyAdsp({ fetchFn: async (u) => { const b = u.includes("processor") ? procB : badW; return { ok: true, arrayBuffer: async () => toAb(b) }; }, AudioWorkletNodeCtor: class {} });
    const monBan = sA.v2Shell.audioMonitorUi.getModel().dspBanner, micSt2 = sA.v2Shell.micSlot.slotState;
    await sA.v2Shell.stopSensorSlot(SENSOR_MIC, "lock_fence"); sA.v2Shell.onLockFence();
    const micSt3 = sA.v2Shell.micSlot.slotState, lmNull = sA.v2Shell._lastAdspMeter === null, snPost = sA.v2Shell.queryKernelPermitSnapshot(SENSOR_MIC);
    const nanSel = sA.selectPicGallery(NaN), nanMv = sA.moveWindow(1, NaN, 10), infRsz = sA.resizeWindow(1, Infinity, 200);
    let stopped = 0; const oSt = sA._stopMediaAndAudio.bind(sA); sA._stopMediaAndAudio = () => { stopped++; return oSt(); };
    sA.fsMode = "live"; sA._onKernelFence("kernel_lock", 999); sA.triggerSak(); const lkSel = sA.selectPicGallery(0);
    sA.destroy(); sB.destroy();
    return {
      cold0, preTOk: preT.ok, preTC: preT.code, ltAOk: ltA.ok, siAOk: siA.ok, siALbl: siA.self_label,
      siAClean: !("boot_id" in siA) && !("fence_gen" in siA) && !("display_epoch" in siA),
      ltBOk: ltB.ok, wo11Eq: JSON.stringify(siA) === JSON.stringify(siB),
      fsPerm: rFs.output.some((l) => l.includes("ERR_PERM")), rEvVia: rEv.via, rEvOut: rEv.output,
      rDvVia: rDv.via, rDvErr: (rDv.output[0] || "").startsWith("ERR_"), rLkHint: (rLk.output[0] || "").includes("Ctrl+Alt+L"), lkAfterHint,
      rBud: { ok: rBud.ok, code: rBud.code, out: rBud.out }, tl0, postCl,
      slots: { camId, micId, micSt0, preAtt, uncDOk: uncD.ok, uncDC: uncD.code, uncSOk: uncS.ok, uncSC: uncS.code, snPreCap: snPre.capGranted, snPreVal: snPre.permitValid, idle: SLOT_IDLE, act: SLOT_ACTIVE, camC: SENSOR_CAMERA, micC: SENSOR_MIC },
      mic: { omOk: om.ok, amOk: am.ok, live: am.mic_live, ind: am.indicators, snCap: snLive.capGranted, snR15: snLive.root15Ok, snVal: snLive.permitValid, micSt1, obsNonNull, tOk: tRes.ok, tReas: tRes.reason, tBan: tRes.banner, monBan, micSt2, micSt3, lmNull, snPostVal: snPost.permitValid },
      aud: { nanSel: canon(nanSel), nanMv: canon(nanMv), infRsz: canon(infRsz), stopped, lkSel: canon(lkSel) }, adspImpLen,
    };
  },

  async g15(plan = []) {
    const man = JSON.parse(fs.readFileSync(path.join(DIST_DIR, "desktop_manifest.json"), "utf8"));
    const pkgB = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, "alien_calc.aospkg2")));
    const verB = new Uint8Array(fs.readFileSync(path.join(DIST_DIR, "alien_pkg_verify.wasm")));
    const anc = fs.readFileSync(path.join(DIST_DIR, "store_anchor.json"), "utf8");
    const k = await loadKernel(), s = new DesktopHostShim(k, { manifest: man, loadVerifierWasmBytes: async () => verB, measureViewFn: () => ({ qualified: true, w: 640, h: 400 }) });
    try {
      const bOk = s.bootDesktop(640, 400, 1000).ok, uLs = s.unlockWithFixture("alien-demo-unlock", 1100).lock_state, tOk = s.launchApp("alien-term").ok;
      const clSp = splitAospkg2Wire(pkgB); let reached = false;
      const clR = await s.v2Shell.installPackageBytes(pkgB, anc, { confirmFn: async () => { reached = true; return false; } });
      const clLen = (s.v2Shell.listStoreApps().apps || []).length;
      const bInp = k.execHostOp("ui_host_input", ["PTR-DOWN", 20, 60, 0, 1, ""], 1120, 9001).status;
      const baseCnt = k.execHostCtrl({ op: "host_status" }).input_count;
      const ps = ['{"ep":"host","host_ctrl":', '{"ep":"alien-term","ep":"host","inc":1,"dom":"alien-term","gen":1,"req_id":1,"body":"{}"}', '{"ep":"alien-term","inc":1,"dom":"alien-term","gen":1,"req_id":1,"body":"{}","x":' + '{"a":'.repeat(28) + "1" + "}".repeat(28) + "}", "not-json-at-all-\x00\x07"];
      const pLen = 17 + clSp.manifestBytes.byteLength + clSp.wasmBytes.byteLength;
      const rows = [];
      for (const step of plan) {
        const { i, r, rh, kind, it, nowMs } = step;
        let row;
        if (kind === 0) {
          const odd = it & 1;
          const rep = odd === 0
            ? k.execHostOp("ui_host_input", ["PTR-DOWN", 20, 60, 0, 1, ""], nowMs, 9001)
            : k.execHostOp("ui_host_input", ["PTR-UP", 30 + (rh % 50), 70, 0, 1, ""], nowMs, 9001);
          row = { k: 0, odd, st: rep.status, cnt: k.execHostCtrl({ op: "host_status" }).input_count };
        } else if (kind === 1) {
          const bt = `spoof_${r.toString(16)}`;
          const f1 = k.execJson({ ep: "host", host_token: bt, host_ctrl: { op: "host_unlock", passphrase: "alien-demo-unlock" } });
          const f2 = k.execJson({ ep: "host", inc: 1, dom: "host", gen: 1, req_id: 20000 + i, host_token: bt, body: JSON.stringify({ op: "ui_host_sak", args: [1, 1] }) });
          row = { k: 1, c1: f1.code, c2: f2.code };
        } else if (kind === 2) {
          const bI = k.execHostCtrl({ op: "ui_ptr_ingress", args: [1, -(rh % 32), 0, 0, 40, 80, 1000 + i] });
          const sQ = k.execHostCtrl({ op: "ui_ptr_dispatch", args: [99999 + (rh % 100), 1, 1] });
          row = { k: 2, biOk: bI.ok, sqOk: sQ.ok };
        } else if (kind === 3) {
          const odd = it & 1; let cc = false;
          if (odd === 0) {
            const tLen = it === 0 ? 0 : 1 + (rh % (pkgB.length - 1)), tb = pkgB.subarray(0, tLen);
            const spOk = tLen < pLen ? splitAospkg2Wire(tb).ok : false;
            const res = await s.v2Shell.installPackageBytes(tb, anc, { confirmFn: async () => { cc = true; return true; } });
            row = { k: 3, odd: 0, spOk, ok: res.ok, stage: res.stage || "", code: String(res.code || ""), cc, appsLen: (s.v2Shell.listStoreApps().apps || []).length };
          } else {
            const tp = new Uint8Array(pkgB); tp[rh % tp.length] ^= 0x5a;
            const res = await s.v2Shell.installPackageBytes(tp, anc, { confirmFn: async () => { cc = true; return true; } });
            row = { k: 3, odd: 1, spOk: false, ok: res.ok, stage: res.stage || "", code: String(res.code || ""), cc, appsLen: (s.v2Shell.listStoreApps().apps || []).length };
          }
        } else if (kind === 4) {
          const fi = it % ps.length;
          row = { k: 4, fi, rc: rawExecCode(k, ps[fi]) };
        } else {
          const rcB = rawExecCode(k, '{"__proto__":{"polluted":true},"constructor":{"prototype":{"pwn":1}},"ep":"host","host_token":"bad","host_ctrl":{"op":"host_status","__proto__":{"x":1}}}');
          const rCode = rcB >= 0 ? String(k.readHandleJson(rcB).code || "") : "";
          const aP = k.execHostCtrl({ op: "__proto__", constructor: { prototype: { pwn: 1 } } });
          const appP = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 30000 + i, body: '{"op":"__proto__","args":[],"constructor":{"prototype":{"pwn":1}}}' });
          row = { k: 5, rcB, rCode, apOk: Boolean(aP.ok), apCode: String(aP.code || ""), appSt: appP.status, pol: ({}).polluted !== undefined, pwn: ({}).pwn !== undefined };
        }
        row.tk = i % 20 === 19 ? k.execHostCtrl({ op: "host_tick", now_ms: nowMs + 1, wall_ms: nowMs + 1 }).ok === true : true;
        rows.push(row);
      }
      const stEnd = k.execHostCtrl({ op: "host_status" }), halted = s.halted, siEnd = s.v2Shell.selfInfo("alien-term");
      const evProto = termMod.evalTermSexp("(let ((__proto__ 42)) __proto__)");
      const oCr = globalThis.crypto; let noSubThrew = false;
      try {
        Object.defineProperty(globalThis, "crypto", { value: {}, configurable: true });
        try { await termMod.loadTermWasmBytes({ shim: { manifest: { workers: { alien_term: { cid: "0".repeat(64) } } } } }, { fetchFn: async () => ({ ok: true, arrayBuffer: async () => new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]).buffer }) }); } catch { noSubThrew = true; }
      } finally { Object.defineProperty(globalThis, "crypto", { value: oCr, configurable: true }); }
      let relTF; const fTO = { firstChild: null, children: [], appendChild(n) { this.children.push(n); }, removeChild() {} };
      const rSh = { shim: { locked: false, halted: false, framedRo: false, appWindows: new Set(["alien-term"]), manifest: { workers: {} } }, _termLines: [], _termRestarts: [], _termWorker: null, _termEpoch: 0, _dom: { doc: { createElement: (t) => ({ tag: t, textContent: "" }) }, termOut: fTO } };
      const rP = termMod.runTermCommandAsync(rSh, "eval (+ 1 2)", { fetchFn: () => new Promise((r) => { relTF = r; }) });
      rSh.shim.locked = true; rSh._termEpoch++; rSh._termLines = []; relTF({ ok: false });
      const rRes = await rP;
      // Regression (Opus W2B M1/L1 from d8196eba0e): missing submission_id fails closed & domEl rejects HTML sinks.
      const noSub = s._installAndRender({ ok: true, fb_w: 512, fb_h: 300, authority_gen: s.gate.authorityGen, strip_verified: true }, "ordinary");
      const fDoc2 = { createElement: (t) => ({ tag: t, setAttribute() {}, appendChild() {} }) };
      const domErr1 = tryS(() => coreMod.domEl(fDoc2, "div", { innerHTML: "<b>x</b>" }));
      const domErr2 = tryS(() => coreMod.domEl(fDoc2, "div", { attrs: { onclick: "alert(1)" } }));
      return {
        bOk, uLs, tOk, clSpOk: clSp.ok, reached, clROk: clR.ok, clLen, bInp, baseCnt, rows,
        endOk: stEnd.ok, endLs: stEnd.lock_state, halted, siOk: siEnd.ok, siLbl: siEnd.self_label,
        evProto: canon(evProto), noSubThrew, raceOk: rRes.ok, raceLines: rSh._termLines.length, raceDom: fTO.children.length,
        noSubWritten: noSub.written, domErr1, domErr2,
      };
    } finally { s.destroy(); }
  },

  async browser() {
    const req = createRequire(import.meta.url); let pw = null;
    for (const c of [process.env.PLAYWRIGHT_CORE_PATH, path.join(REPO_ROOT, "node_modules", "playwright-core"), path.join(REPO_ROOT, "node_modules", "playwright")].filter(Boolean)) {
      if (fs.existsSync(c)) { try { pw = req(c); break; } catch {} }
    }
    if (!pw) return { skipped: true, reason: "playwright-core / Chromium not installed" };
    const MIME = { ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".svg": "image/svg+xml", ".mjs": "application/javascript; charset=utf-8", ".wasm": "application/wasm", ".json": "application/json; charset=utf-8" };
    const srv = http.createServer((rq, rs) => {
      const u = (rq.url || "/").split("?")[0];
      if (u === "/framed_test.html") { rs.writeHead(200, { "Content-Type": "text/html; charset=utf-8" }); rs.end('<!doctype html><html><body><iframe id="f" src="/index.html?test_harness=1" width="400" height="320"></iframe></body></html>'); return; }
      const full = path.join(DIST_DIR, u === "/" ? "index.html" : u.replace(/^\/+/, ""));
      if (!full.startsWith(DIST_DIR) || !fs.existsSync(full)) { rs.writeHead(404); rs.end("not found"); return; }
      rs.writeHead(200, { "Content-Type": MIME[path.extname(full)] || "application/octet-stream" }); fs.createReadStream(full).pipe(rs);
    });
    await new Promise((r) => srv.listen(0, "127.0.0.1", r));
    const baseUrl = `http://127.0.0.1:${srv.address().port}`; let br = null;
    const maybeShot = async (p, n) => { if (!SHOT_DIR) return; fs.mkdirSync(SHOT_DIR, { recursive: true }); await p.screenshot({ path: path.join(SHOT_DIR, n), fullPage: false }); };
    const runJourney = async (label, vp, dpr, isD) => {
      const ctx = await br.newContext({ viewport: vp, deviceScaleFactor: dpr }), page = await ctx.newPage(), errs = [];
      page.on("pageerror", (e) => errs.push(String(e))); page.on("console", (m) => { if (m.type() === "error") errs.push(m.text()); });
      await page.goto(`${baseUrl}/index.html`, { waitUntil: "networkidle" });
      await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().pending_handoff === "none", { timeout: 10000 });
      const s1 = await page.evaluate(() => ({ prodMut: typeof window.__ALIEN_DESKTOP_HOST__.unlockFixture, prodAtk: typeof window.__ALIEN_DESKTOP_HOST__.runAttackLabAll, boot: window.__ALIEN_DESKTOP_HOST__.getBoot(), status: window.__ALIEN_DESKTOP_HOST__.getStatus(), locked: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), q: window.__ALIEN_DESKTOP_HOST__.getViewQualified(), c: document.getElementById("desktop-canvas").toDataURL() }));
      await page.click("#btn-attack-lab"); await page.click("#btn-browser-v16");
      const ld = await page.evaluate(() => ({ ah: document.getElementById("attack-lab-panel").hidden, vh: document.getElementById("browser-v16-panel").hidden, ae: document.getElementById("btn-attack-lab").getAttribute("aria-expanded"), ve: document.getElementById("btn-browser-v16").getAttribute("aria-expanded") }));
      if (isD) await maybeShot(page, "desktop_locked.png");
      await page.fill("#unlock-passphrase", "alien-demo-unlock"); await page.click("#btn-unlock");
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
      const s2 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), c: document.getElementById("desktop-canvas").toDataURL() }));
      const box = await page.locator("#desktop-canvas").boundingBox(), toC = (dx, dy) => ({ x: box.x + dx / dpr, y: box.y + dy / dpr });
      await page.click("#btn-launcher"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "launcher", { timeout: 5000 });
      const fTile = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().launcher_tiles.find((t) => t.id === "alien-files"));
      await page.waitForTimeout(450); const ftP = toC(fTile.x + 56, fTile.y + 56); await page.mouse.click(ftP.x, ftP.y);
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 3), { timeout: 10000 });
      await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getWorkers()["alien-files"]?.booted), { timeout: 10000 });
      await page.waitForTimeout(120); const s3C = await page.evaluate(() => document.getElementById("desktop-canvas").toDataURL());
      await page.click("#btn-launch-pic"); await page.click("#btn-launch-browser"); await page.click("#btn-launch-inspector");
      await page.waitForFunction(() => { const ws = window.__ALIEN_DESKTOP_HOST__.getWindows().windows; return ws.some((w) => w.dom === 6) && ws.some((w) => w.dom === 5) && ws.some((w) => w.dom === 100 && w.kind === 1) && ws.some((w) => w.dom === 11); }, { timeout: 10000 });
      await page.waitForFunction(() => { const wk = window.__ALIEN_DESKTOP_HOST__.getWorkers(); return Boolean(wk["alien-files"]?.booted && wk["alien-pic"]?.booted && wk["alien-browser"]?.booted && wk["sec-inspector"]?.booted); }, { timeout: 10000 });
      await page.click("#btn-audio-chime");
      await page.waitForFunction(() => { const a = window.__ALIEN_DESKTOP_HOST__.getAudioState(); return a.chimes >= 1 && a.workletVerified === true; }, { timeout: 5000 });
      await page.waitForFunction(() => !String(document.getElementById("shell-status")?.textContent || "").includes("headless-muted"), { timeout: 5000 });
      await page.waitForTimeout(150); await maybeShot(page, isD ? "desktop_multiapp.png" : "mobile_390x844.png");
      const fw0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 3));
      const dS = toC(fw0.x + 80, fw0.title_y + 14), dE = toC(fw0.x + 130, 8);
      await page.mouse.move(dS.x, dS.y); await page.mouse.down(); await page.mouse.move(dE.x, dE.y, { steps: 6 }); await page.mouse.up(); await page.waitForTimeout(120);
      const afD = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows()), fw1 = afD.windows.find((w) => w.sid === fw0.sid);
      await page.click("#btn-camera"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_cam", { timeout: 5000 });
      const cOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), okP = toC(cOv.ok_x + 60, cOv.ok_y + 14);
      await page.mouse.click(okP.x, okP.y); const earlyC = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
      if (isD) await maybeShot(page, "desktop_camera_consent.png");
      await page.waitForTimeout(450); await page.mouse.click(okP.x, okP.y);
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live === true, { timeout: 5000 });
      await page.waitForTimeout(100);
      const redCam = await page.evaluate(() => { const c = document.getElementById("desktop-canvas"), d = c.getContext("2d").getImageData(0, 0, c.width, 40).data; for (let i = 0; i < d.length; i += 4) if (d[i] >= 170 && d[i + 1] <= 60 && d[i + 2] <= 60) return true; return false; });
      await page.click("#btn-stats-hud"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === true, { timeout: 5000 });
      const hud = await page.evaluate(() => ({ txt: document.getElementById("telemetry-hud").textContent, hid: document.getElementById("telemetry-hud").hidden, q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }));
      await page.click("#btn-stats-hud"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === false, { timeout: 5000 });
      const pLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 6));
      if (pLive) {
        const gB = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length);
        const sP = toC(pLive.x + Math.floor((pLive.w * 3) / 8), pLive.y + pLive.h - 24); await page.mouse.click(sP.x, sP.y);
        await page.waitForFunction((n) => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length > n, gB, { timeout: 5000 });
        const eP = toC(pLive.x + Math.floor((pLive.w * 5) / 8), pLive.y + pLive.h - 24); await page.mouse.click(eP.x, eP.y);
        await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getLastExportedPng()?.validPng), { timeout: 5000 });
      }
      let brUrlEnd = "alien://os/caps";
      const bLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
      if (bLive) {
        const cc = toC(bLive.x + Math.floor((bLive.w * 3) / 8), bLive.y + bLive.h - 14); await page.mouse.click(cc.x, cc.y);
        await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/caps", { timeout: 5000 });
        const bk = toC(bLive.x + 22, bLive.y + 24); await page.mouse.click(bk.x, bk.y);
        await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/shell", { timeout: 5000 });
        const fw = toC(bLive.x + 48, bLive.y + 24); await page.mouse.click(fw.x, fw.y);
        await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/caps", { timeout: 5000 });
        const up = toC(bLive.x + 90, bLive.y + 24); await page.mouse.click(up.x, up.y);
        await page.keyboard.type("javascript:alert(1)"); await page.keyboard.press("Enter");
        await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserState().error.includes("TabPolicy"), { timeout: 5000 });
        brUrlEnd = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl());
        await page.keyboard.press("Alt+ArrowUp");
        await page.waitForFunction(() => { const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5); return w && w.x === 0 && w.y === 68 && w.title_y === 40; }, { timeout: 5000 });
        await page.keyboard.press("Alt+ArrowUp");
        await page.waitForFunction((ow) => { const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5); return w && w.w === ow; }, bLive.w, { timeout: 5000 });
      }
      const bBef = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
      const clP = toC(bBef.x + bBef.w - 16, bBef.title_y + 14); await page.mouse.click(clP.x, clP.y);
      await page.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 5), { timeout: 5000 });
      const ic0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
      await page.mouse.click(box.x + Math.min(80, box.width / 2), box.y + Math.min(80, box.height / 2)); await page.keyboard.press("KeyA"); await page.waitForTimeout(80);
      const ic1 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
      const sy0 = await page.evaluate(() => ({ d: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), lk: window.__ALIEN_DESKTOP_HOST__.getLocked() }));
      await page.evaluate(() => { document.getElementById("btn-lock-sak").click(); document.getElementById("btn-launcher").click(); });
      const sy1 = await page.evaluate(() => ({ d: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), ov: window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode }));
      const chkDr = (pid) => page.evaluate((id) => { const c = document.getElementById("desktop-canvas").getBoundingClientRect(), p = document.getElementById(id).getBoundingClientRect(); return { hid: document.getElementById(id).hidden, ov: c.left < p.right - 0.5 && c.right > p.left + 0.5 && c.top < p.bottom - 0.5 && c.bottom > p.top + 0.5, q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }; }, pid);
      await page.click("#btn-attack-lab"); await page.waitForTimeout(100); const atkB = await chkDr("attack-lab-panel");
      await page.click("#btn-browser-v16"); await page.waitForTimeout(100); const v16B = await chkDr("browser-v16-panel");
      await page.click("#btn-lock-sak"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
      const s5 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, cam: Boolean(window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live), lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), ah: document.getElementById("attack-lab-panel").hidden, vh: document.getElementById("browser-v16-panel").hidden, ae: document.getElementById("btn-attack-lab").getAttribute("aria-expanded"), ve: document.getElementById("btn-browser-v16").getAttribute("aria-expanded"), c: document.getElementById("desktop-canvas").toDataURL() }));
      await page.fill("#unlock-passphrase", "alien-demo-unlock"); await page.click("#btn-unlock");
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
      const s6 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass() }));
      await page.focus("#btn-launcher"); await page.keyboard.press("Control+Alt+KeyS");
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "sak_menu", { timeout: 5000 });
      await page.focus("#btn-launcher"); await page.keyboard.press("Control+Alt+KeyL");
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
      const s7 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), w: window.__ALIEN_DESKTOP_HOST__.getWindows() }));
      await ctx.close();
      return { label, prodMut: s1.prodMut, prodAtk: s1.prodAtk, bootOk: s1.boot.ok, aosd1: s1.boot.aosd1_digest, ls1: s1.status.lock_state, lk1: s1.locked, cls1: s1.cls, q1: s1.q, ld, ls2: s2.ls, lk2: s2.lk, cls2: s2.cls, unlRepaint: s2.c !== s1.c, fTileOk: Boolean(fTile), fRepaint: s3C !== s2.c, dragFocus: afD.focused_sid === fw0.sid, dragMoved: fw1.x !== fw0.x || fw1.y !== fw0.y, dragClamp: fw1.title_y >= 40 && fw1.y >= 68, earlyMode: earlyC.overlay_mode, earlyCam: Boolean(earlyC.cam_live), redCam, hudHid: hud.hid, hudMatch: /FPS:\d+ \| Wasm:\d+\.\d+MiB \| Win:\d+ \| AOSD1:[0-9a-f]{12}/.test(hud.txt), hudQ: hud.q, brUrlEnd, inpDelta: ic1 - ic0, syDrop: sy1.d - sy0.d, syLk: sy1.lk, syOv: sy1.ov, atkB, v16B, s5: { ...s5, repaint: s5.c !== s3C, c: undefined }, s6, s7: { ls: s7.ls, lk: s7.lk, red: s7.w.fenced === true && Array.isArray(s7.w.windows) && s7.w.windows.length === 0 && Array.isArray(s7.w.grants) && s7.w.grants.length === 0 && s7.w.photo_granted === false && s7.w.overlay_mode === "none" }, errs };
    };
    try {
      try { br = await pw.chromium.launch({ headless: true, args: ["--no-sandbox", "--disable-gpu"] }); } catch (e) {
        if (String(e?.message || e).includes("Executable doesn't exist")) return { skipped: true, reason: "Chromium binary not installed in PLAYWRIGHT_BROWSERS_PATH" };
        throw e;
      }
      const jD = await runJourney("desktop-1280x800@1x", { width: 1280, height: 800 }, 1, true);
      const jM = await runJourney("mobile-390x844@2x", { width: 390, height: 844 }, 2, false);
      const ctx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), page = await ctx.newPage(), errs = [];
      page.on("pageerror", (e) => errs.push(String(e))); page.on("console", (m) => { if (m.type() === "error") errs.push(m.text()); });
      await page.goto(`${baseUrl}/index.html?test_harness=1`, { waitUntil: "networkidle" });
      await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__?.unlockFixture), { timeout: 15000 });
      const ep0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getViewEpoch());
      await page.evaluate(() => { const c = document.getElementById("desktop-canvas"); c.dispatchEvent(new PointerEvent("pointerdown", { clientX: 40, clientY: 40, buttons: 1, pointerType: "mouse" })); c.dispatchEvent(new KeyboardEvent("keydown", { code: "KeyA", key: "a" })); });
      const afS = await page.evaluate(() => ({ dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), admitted: window.__ALIEN_DESKTOP_HOST__.getInputEvents().length }));
      const wrk = await page.evaluate(async () => {
        const man = await (await fetch("./manifest.json")).json(), info = man.workers.alien_pic;
        const wb1 = await (await fetch(`./${info.file}`)).arrayBuffer(), wB = new Worker("./desktop_worker.mjs", { type: "module" });
        const badCid = await new Promise((r) => { wB.onmessage = (e) => r(e.data); wB.postMessage({ type: "boot", wasmBytes: wb1, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb1]); }); wB.terminate();
        const wb2 = await (await fetch(`./${info.file}`)).arrayBuffer(), wb3 = wb2.slice(0), w = new Worker("./desktop_worker.mjs", { type: "module" });
        const bp = await new Promise((r) => { const ms = []; w.onmessage = (e) => { ms.push(e.data); if (ms.length === 2) r(ms); }; w.postMessage({ type: "boot", wasmBytes: wb2, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb2]); w.postMessage({ type: "boot", wasmBytes: wb3, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb3]); });
        const fb = new ArrayBuffer(4096);
        const a1 = await new Promise((r) => { w.onmessage = (e) => r(e.data); w.postMessage({ type: "deliver_buffer", return_move_id: 55, buffer: fb }, [fb]); });
        const a2 = await new Promise((r) => { w.onmessage = (e) => r(e.data); w.postMessage({ type: "deliver_buffer", return_move_id: 55, buffer: new ArrayBuffer(64) }); }); w.terminate();
        const dI = man.workers.ui_decode, dB = await (await fetch(`./${dI.file}`)).arrayBuffer(), wd = new Worker("./desktop_worker.mjs", { type: "module" });
        const dBt = await new Promise((r) => { wd.onmessage = (e) => r(e.data); wd.postMessage({ type: "boot", wasmBytes: dB, expectedCid: dI.cid, maxPages: dI.max_pages, dom: 17, gen: 1, ep: "ui-decode" }, [dB]); });
        const rpc = (id, b) => new Promise((r) => { wd.onmessage = (e) => { if (e.data?.reqId === id) r(e.data); }; wd.postMessage({ type: "decode_png_thumb", reqId: id, pngBuf: b }, [b]); });
        const sm = new ArrayBuffer(28); new Uint8Array(sm).set([137, 80, 78, 71, 13, 10, 26, 10]);
        const bg = new ArrayBuffer(4 * 1024 * 1024 + 1), bi = new ArrayBuffer(40), bv = new DataView(bi);
        bv.setUint32(0, 0x89504e47, false); bv.setUint32(4, 0x0d0a1a0a, false); bv.setUint32(8, 13, false); bv.setUint32(12, 0x42414421, false); bv.setUint32(16, 32, false); bv.setUint32(20, 24, false);
        const pSm = await rpc(101, sm), pBg = await rpc(102, bg), pBi = await rpc(103, bi); wd.terminate();
        return { badCid: badCid.type, bootOk: bp.find((x) => x.type === "boot_ok")?.type, dupBoot: bp.find((x) => x.type === "boot_err")?.type, a1, a2, det: fb.byteLength, dBt: dBt.type, pSm: pSm.type, pBg: pBg.type, pBi: pBi.type };
      });
      await page.setViewportSize({ width: 960, height: 640 }); await page.waitForTimeout(150);
      const afR = await page.evaluate(() => ({ ep: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(), q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }));
      const fCtx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), fp = await fCtx.newPage();
      await fp.goto(`${baseUrl}/framed_test.html`, { waitUntil: "networkidle" });
      const fr = fp.frame({ url: /index\.html/ }); await fr.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
      const frR = await fr.evaluate(async () => {
        let oe = 0; try { if (navigator.storage?.getDirectory) { const rt = await navigator.storage.getDirectory(); for await (const _ of rt.keys()) oe++; } } catch {}
        const w = window.__ALIEN_DESKTOP_HOST__.getWindows();
        return { fr: window.__ALIEN_DESKTOP_HOST__.getFramedRo(), bFr: window.__ALIEN_DESKTOP_HOST__.getBoot().framed_ro, opfs: window.__ALIEN_DESKTOP_HOST__.getOpfsBackend(), oe, red: w.fenced === true && Array.isArray(w.windows) && w.windows.length === 0 && Array.isArray(w.grants) && w.grants.length === 0 && w.photo_granted === false && w.overlay_mode === "none", unlOk: window.__ALIEN_DESKTOP_HOST__.unlockFixture("alien-demo-unlock").ok };
      });
      let showcase = null;
      if (SHOWCASE_DIR) {
        fs.mkdirSync(SHOWCASE_DIR, { recursive: true });
        for (const f of fs.readdirSync(SHOWCASE_DIR)) if (f.endsWith(".png") || f === "manifest.txt") fs.unlinkSync(path.join(SHOWCASE_DIR, f));
        const sCtx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), sp = await sCtx.newPage(), sErrs = [];
        sp.on("pageerror", (e) => sErrs.push(String(e))); sp.on("console", (m) => { if (m.type() === "error") sErrs.push(m.text()); });
        await sp.goto(`${baseUrl}/index.html`, { waitUntil: "networkidle" });
        await sp.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
        await sp.fill("#unlock-passphrase", "alien-demo-unlock"); await sp.click("#btn-unlock");
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
        for (const id of ["#btn-launch-files", "#btn-launch-pic", "#btn-launch-inspector", "#btn-launch-browser"]) { await sp.click(id); await sp.waitForTimeout(80); }
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWorkerFrames() >= 3, { timeout: 15000 });
        await sp.evaluate(() => {
          const NS = "http://www.w3.org/2000/svg", svg = document.createElementNS(NS, "svg"), g = document.createElementNS(NS, "g"), ring = document.createElementNS(NS, "circle"), arr = document.createElementNS(NS, "path");
          svg.setAttribute("id", "__showcase_cursor_svg__"); svg.setAttribute("class", "showcase-cursor-layer"); svg.setAttribute("viewBox", "0 0 1280 800");
          g.setAttribute("id", "__showcase_cursor_g__"); g.setAttribute("transform", "translate(640 400)");
          ring.setAttribute("id", "__showcase_cursor_ring__"); ring.setAttribute("cx", "0"); ring.setAttribute("cy", "0"); ring.setAttribute("r", "0"); ring.setAttribute("fill", "none"); ring.setAttribute("stroke", "#58a6ff"); ring.setAttribute("stroke-width", "3");
          arr.setAttribute("d", "M0,0 L0,22 L6,17 L11,26 L15,24 L10,15 L18,15 Z"); arr.setAttribute("fill", "#ffffff"); arr.setAttribute("stroke", "#0d1117"); arr.setAttribute("stroke-width", "2");
          g.appendChild(ring); g.appendChild(arr); svg.appendChild(g); document.body.appendChild(svg);
        });
        const mf = []; let fi = 0, cx = 640, cy = 400;
        const setCur = async (x, y, pr = false) => { cx = Math.round(x); cy = Math.round(y); await sp.evaluate(({ x, y, pr }) => { const g = document.getElementById("__showcase_cursor_g__"), r = document.getElementById("__showcase_cursor_ring__"); if (g) g.setAttribute("transform", `translate(${x} ${y})`); if (r) r.setAttribute("r", pr ? "12" : "0"); }, { x: cx, y: cy, pr }); };
        const snap = async (d) => { await sp.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))); const nm = `frame_${String(++fi).padStart(3, "0")}.png`; await sp.screenshot({ path: path.join(SHOWCASE_DIR, nm) }); mf.push(`${nm} ${d}`); };
        const glide = async (tx, ty, steps = 3, d = 10) => { const sx = cx, sy = cy; for (let i = 1; i <= steps; i++) { const nx = sx + ((tx - sx) * i) / steps, ny = sy + ((ty - sy) * i) / steps; await sp.mouse.move(nx, ny); await setCur(nx, ny, false); if (d > 0) await snap(d); } };
        const cb = await sp.locator("#desktop-canvas").boundingBox(), toP = (x, y) => [cb.x + x, cb.y + y];
        const getW = (d) => sp.evaluate((dom) => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === dom && w.kind === 0) || null, d);
        const waitOv = async () => { await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_presented_ms > 0, null, { timeout: 5000 }); await sp.waitForTimeout(440); };
        await setCur(640, 400, false); await snap(95);
        const [lx, ly] = toP(20, 20); await glide(lx, ly, 3, 10); await setCur(lx, ly, true); await sp.mouse.click(lx, ly);
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "launcher", null, { timeout: 5000 }); await setCur(lx, ly, false); await snap(75);
        const pt = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().launcher_tiles.find((t) => t.id === "alien-pic"));
        const [ptx, pty] = toP(pt.x + 56, pt.y + 56); await glide(ptx, pty, 1, 0); await waitOv(); await setCur(ptx, pty, true); await sp.mouse.click(ptx, pty);
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "none", null, { timeout: 5000 }); await setCur(ptx, pty, false); await snap(40);
        const pw0 = await getW(6), [pdx, pdy] = toP(pw0.x + 120, pw0.title_y + 14); await glide(pdx, pdy, 2, 10); await setCur(pdx, pdy, true); await sp.mouse.move(pdx, pdy); await sp.mouse.down();
        for (let i = 1; i <= 5; i++) { const nx = pdx + i * 38, ny = pdy + i * 6; await sp.mouse.move(nx, ny); await setCur(nx, ny, true); await snap(11); }
        await sp.mouse.up(); await setCur(cx, cy, false); await snap(30);
        const bw0 = await getW(5), [bfx, bfy] = toP(bw0.x + 80, bw0.title_y + 14); await glide(bfx, bfy, 2, 10); await setCur(bfx, bfy, true); await sp.mouse.click(bfx, bfy); await setCur(bfx, bfy, false); await snap(45);
        const bw1 = await getW(5), [rgx, rgy] = toP(bw1.x + bw1.w - 6, bw1.y + bw1.h - 6); await glide(rgx, rgy, 2, 10); await setCur(rgx, rgy, true); await sp.mouse.move(rgx, rgy); await sp.mouse.down();
        for (let i = 1; i <= 4; i++) { const nx = rgx + i * 34, ny = rgy + i * 16; await sp.mouse.move(nx, ny); await setCur(nx, ny, true); await snap(12); }
        await sp.mouse.up(); await setCur(cx, cy, false); await snap(35);
        const bw2 = await getW(5), [ux, uy] = toP(bw2.x + 90, bw2.y + 24); await glide(ux, uy, 2, 10); await setCur(ux, uy, true); await sp.mouse.click(ux, uy); await setCur(ux, uy, false); await snap(25);
        for (const ch of ["alien://", "os/", "shell"]) { await sp.keyboard.type(ch); await snap(18); }
        await sp.keyboard.press("Enter"); await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/shell", null, { timeout: 5000 }); await snap(80);
        const cbb = await sp.locator("#btn-camera").boundingBox(); await glide(cbb.x + cbb.width / 2, cbb.y + cbb.height / 2, 2, 10); await setCur(cx, cy, true); await sp.click("#btn-camera");
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_cam", null, { timeout: 5000 }); await setCur(cx, cy, false); await snap(80);
        const cov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [cox, coy] = toP(cov.ok_x + 60, cov.ok_y + 14);
        await glide(cox, coy, 1, 0); await waitOv(); await setCur(cox, coy, true); await sp.mouse.click(cox, coy);
        await sp.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live), null, { timeout: 5000 }); await setCur(cox, coy, false); await snap(85);
        const iw = await getW(11), [irx, iry] = toP(iw.x + iw.w - 120, iw.y + iw.h - 24); await glide(irx, iry, 2, 10); await setCur(irx, iry, true); await sp.mouse.click(irx, iry);
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_revoke", null, { timeout: 5000 }); await setCur(irx, iry, false); await snap(55);
        const rov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [rox, roy] = toP(rov.ok_x + 60, rov.ok_y + 14);
        await glide(rox, roy, 1, 0); await waitOv(); await setCur(rox, roy, true); await sp.mouse.click(rox, roy);
        await sp.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live, null, { timeout: 5000 }); await setCur(rox, roy, false); await snap(70);
        await sp.keyboard.press("Control+Alt+KeyS"); await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "sak_menu", null, { timeout: 5000 }); await snap(60);
        const sov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [sox, soy] = toP(sov.ok_x + 60, sov.ok_y + 14);
        await glide(sox, soy, 1, 0); await waitOv(); await setCur(sox, soy, true); await sp.mouse.click(sox, soy);
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, null, { timeout: 10000 }); await setCur(sox, soy, false); await snap(75);
        await sp.fill("#unlock-passphrase", "alien-demo-unlock"); await sp.click("#btn-unlock");
        await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, null, { timeout: 10000 }); await snap(45);
        fs.writeFileSync(path.join(SHOWCASE_DIR, "manifest.txt"), mf.join("\n") + "\n", "utf8");
        await sCtx.close(); showcase = { frames: fi, errs: sErrs };
      }
      await fCtx.close(); await ctx.close();
      return { skipped: false, jD, jM, afS, wrk, epUp: afR.ep > ep0, rQ: afR.q, errs, frR, showcase };
    } finally { if (br) await br.close(); srv.close(); }
  },
};

const req = JSON.parse(fs.readFileSync(0, "utf8"));
const opList = Array.isArray(req) ? req : req.ops;
const out = {};
for (const k of opList) out[k] = k === "g15" ? await ops.g15(req.g15Plan || []) : await ops[k]();
process.stdout.write(JSON.stringify(out));

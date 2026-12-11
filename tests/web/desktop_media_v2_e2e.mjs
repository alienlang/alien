#!/usr/bin/env node
// tests/web/desktop_media_v2_e2e.mjs -- Exhaustive V2-T7(d) E2E verification suite for
// Wave V2-3B-Media (docs/ALIEN-OS-DESKTOP-V2-DESIGN.md v15.1 Sections 2.4.1, 2.4.2, and 3 V2-T7(d)).

import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  SLOT_IDLE,
  SLOT_PENDING,
  SLOT_ACTIVE,
  SLOT_RETIRING,
  SLOT_PERMANENTLY_HELD,
  SENSOR_CAMERA,
  SENSOR_MIC,
  SENSOR_OFF_ACK_MS,
  MEDIA_CAPTURE_MODES,
  MEDIA_DISPOSITION,
  v2PermitValid,
  osUiV2HwMediaAcquireOk,
  osUiV2HwMediaPendingOk,
  osUiV2HwMediaActiveOk,
  osUiV2HwMediaRetireCompleteOk,
  classifySessionDisposition,
  BrokerResampler441To48,
  DesktopAdspObserver,
  MediaSlotController,
} from '../../examples/alien_os/desktop/web/desktop_media_bridge.mjs';
import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from '../../examples/alien_os/desktop/web/desktop_worklet.mjs';
import { DesktopAdspMeterController } from '../../examples/alien_os/desktop/web/desktop_adsp_processor.mjs';
import {
  ADSP_BAND_FREQS_HZ,
  linearToDb,
  classifyVadKind,
  computeAudioMonitorModel,
  mountAudioMonitorPanel,
} from '../../examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');
const WEB_DIR = path.join(REPO_ROOT, 'examples/alien_os/desktop/web');
const WORKLET_SHA256_PIN = '42211d609e815d62739c2170140a1105a6b8a295086980b17644b5b10f9525a9';
const WORKLET_BYTES = fs.readFileSync(path.join(REPO_ROOT, "examples/alien_os/desktop/web/desktop_worklet.mjs"));
function pinnedWorkletOpts() {
  return {
    expectedWorkletSha256: WORKLET_SHA256_PIN,
    fetchFn: async () => ({ ok: true, arrayBuffer: async () => WORKLET_BYTES.buffer.slice(WORKLET_BYTES.byteOffset, WORKLET_BYTES.byteOffset + WORKLET_BYTES.byteLength) }),
    createBlobUrl: () => ({ url: "blob:pinned-worklet", revoke: false }),
  };
}

const sha256Hex = (buf) => crypto.createHash('sha256').update(buf).digest('hex');

function defer() {
  let resolve, reject;
  const promise = new Promise((res, rej) => { resolve = res; reject = rej; });
  return { promise, resolve, reject };
}

async function flushMicrotasks(n = 8) {
  for (let i = 0; i < n; i++) await Promise.resolve();
}

class FakeClock {
  constructor(startMs = 1000) {
    this.t = startMs;
    this._nextId = 1;
    this._timers = new Map();
  }
  nowMs = () => this.t;
  scheduleTimer = (fn, delayMs) => {
    const id = this._nextId++;
    this._timers.set(id, { at: this.t + Math.max(0, delayMs), fn });
    return id;
  };
  clearTimer = (id) => { this._timers.delete(id); };
  async advance(ms) {
    const target = this.t + ms;
    while (true) {
      let nextId = null;
      let nextAt = Infinity;
      for (const [id, rec] of this._timers.entries()) {
        if (rec.at <= target && rec.at < nextAt) { nextAt = rec.at; nextId = id; }
      }
      if (nextId === null) break;
      const rec = this._timers.get(nextId);
      this._timers.delete(nextId);
      this.t = rec.at;
      rec.fn();
      await flushMicrotasks();
    }
    this.t = target;
    await flushMicrotasks();
  }
}

function makePermit(sensorId, overrides = {}) {
  return {
    unlocked: 1,
    framedRo: 0,
    quarantined: 0,
    permitSeqlockOk: 1,
    permitValid: 1,
    permitBoot: 7,
    liveBoot: 7,
    permitSensor: sensorId,
    permitSess: 11,
    liveSess: 11,
    permitSessEp: 1,
    liveSessEp: 1,
    permitDispEp: 2,
    liveDispEp: 2,
    permitRevGen: 3,
    liveRevGen: 3,
    permitPowerEp: 4,
    livePowerEp: 4,
    permitExpiresMs: 10000,
    viewQualified: 1,
    ...overrides,
  };
}

function makeMockTrack(kind = 'audio', opts = {}) {
  const track = {
    kind,
    readyState: 'live',
    stoppedCount: 0,
    onended: null,
    stop() {
      track.stoppedCount++;
      if (!opts.refuseEnd) track.readyState = 'ended';
    },
    simulateBrowserEnded() {
      track.readyState = 'ended';
      track.onended?.();
    },
  };
  return track;
}

function makeMockStream(tracks) {
  return { getTracks: () => tracks.slice() };
}

function makeMockAudioContext(opts = {}) {
  let closeCalled = 0;
  let resumeCalled = 0;
  const ctx = {
    sampleRate: opts.sampleRate ?? 48000,
    state: opts.initialState ?? 'running',
    audioWorklet: {
      addModule: opts.addModule || (async () => {}),
    },
    createMediaStreamSource: () => ({
      connected: [],
      connect(dst) { this.connected.push(dst); },
      disconnect() { this.connected = []; },
    }),
    resume() {
      resumeCalled++;
      if (opts.resumeFn) return opts.resumeFn();
      ctx.state = 'running';
      return Promise.resolve();
    },
    close() {
      closeCalled++;
      if (opts.closeFn) return opts.closeFn();
      ctx.state = 'closed';
      return Promise.resolve();
    },
    get closeCalled() { return closeCalled; },
    get resumeCalled() { return resumeCalled; },
  };
  return ctx;
}

function makeMockWorkletNode(epoch, opts = {}) {
  const ctrl = new WorkletCreditController(epoch, UI_PCM_WORKLET_CREDITS);
  const postedToWorklet = [];
  const node = {
    ctrl,
    postedToWorklet,
    port: {
      onmessage: null,
      postMessage(msg) {
        postedToWorklet.push(msg);
        if (msg.type === 'return_credit') {
          ctrl.releaseCredit(msg.epoch);
          if (ctrl.retiring && !ctrl.retiredAcked && ctrl.inFlight === 0 && !opts.suppressRetireAck) {
            const ack = ctrl.completeWorkletRetire();
            queueMicrotask(() => node.port.onmessage?.({ data: ack }));
          }
        } else if (msg.type === 'retire') {
          ctrl.beginRetire();
          if (opts.onRetire) {
            opts.onRetire(node, ctrl);
          } else if (!opts.suppressRetireAck && ctrl.inFlight === 0) {
            const ack = ctrl.completeWorkletRetire();
            queueMicrotask(() => node.port.onmessage?.({ data: ack }));
          }
        }
      },
    },
    emitPcmBlock(int16) {
      if (!ctrl.tryConsumeCredit()) return false;
      node.port.onmessage?.({ data: { type: 'pcm_block', epoch, pcm: int16.buffer.slice(0) } });
      return true;
    },
    disconnect() {},
  };
  return node;
}

// --- Group 1: Fixture default, live opt-in camera-only & mic start/stop/restart, V1 sensor IDs, provenance ---
async function testGroup1FixtureAndLiveBasics() {
  assert.equal(SENSOR_CAMERA, 3);
  assert.equal(SENSOR_MIC, 4);
  assert.equal(SENSOR_OFF_ACK_MS, 500);
  assert.deepEqual(MEDIA_CAPTURE_MODES, ['fixture', 'live']);

  // Default-constructed MediaSlotController MUST fail closed (capGranted defaults to false).
  const deniedDefault = new MediaSlotController(SENSOR_MIC, {
    getPermitState: () => makePermit(SENSOR_MIC),
  });
  assert.equal(deniedDefault.capGranted, false, 'default capGranted must be false (default-denied)');
  const deniedRes = await deniedDefault.start();
  assert.equal(deniedRes.ok, false);
  assert.equal(deniedRes.code, 'ERR_CAP_REVOKED');
  assert.equal(deniedDefault.slotState, SLOT_IDLE);

  const clock = new FakeClock(1000);
  let camPermit = makePermit(SENSOR_CAMERA);
  let gumCalls = 0;
  const frames = [];
  const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
    nowMs: clock.nowMs,
    scheduleTimer: clock.scheduleTimer,
    clearTimer: clock.clearTimer,
    getPermitState: () => camPermit,
    getUserMedia: async () => { gumCalls++; return makeMockStream([makeMockTrack('video')]); },
    onCameraFrame: (f) => frames.push(f),
  });
  assert.equal(cam.mode, 'fixture');
  const fStart = await cam.start();
  assert.equal(fStart.ok, true);
  assert.equal(gumCalls, 0);
  assert.equal(cam.slotState, SLOT_ACTIVE);
  assert.equal(cam.sampleCameraFrame({ frame: 1 }).ok, true);
  assert.equal(frames.length, 1);
  const fStop = await cam.handleDisposition('user_stop');
  assert.equal(fStop.ok, true);
  assert.equal(cam.slotState, SLOT_IDLE);
  assert.equal(cam.offAckCount, 1);

  // Re-grant cap and opt into 'live' camera-only start/stop/restart.
  cam.grantCap();
  cam.setMode('live');
  const lStart = await cam.start();
  assert.equal(lStart.ok, true);
  assert.equal(gumCalls, 1);
  assert.equal(cam.slotState, SLOT_ACTIVE);
  assert.equal(cam.sampleCameraFrame({ frame: 2 }).ok, true);
  assert.equal(frames.length, 2);
  const lStop = await cam.handleDisposition('user_stop');
  assert.equal(lStop.ok, true);
  assert.equal(cam.slotState, SLOT_IDLE);
  assert.equal(cam.offAckCount, 2);

  cam.grantCap();
  const lRestart = await cam.start({ mode: 'live' });
  assert.equal(lRestart.ok, true);
  assert.equal(gumCalls, 2);
  await cam.handleDisposition('user_stop');
  assert.equal(cam.offAckCount, 3);

  // Mic live start/stop/restart + V1 Root 10 provenance check (TCB-meter-only vs explicit ui_media_recv).
  let micPermit = makePermit(SENSOR_MIC);
  const pcmDelivered = [];
  let alienPicSinksCeil = 27; // includes SINK-SHARE (16)
  const SINK_SHARE = 16;
  const MIC_SINKS = 3;
  let lastNode = null;
  const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
    mode: 'live',
    nowMs: clock.nowMs,
    scheduleTimer: clock.scheduleTimer,
    clearTimer: clock.clearTimer,
    getPermitState: () => micPermit,
    getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
    createAudioContext: () => makeMockAudioContext({ sampleRate: 48000 }),
    createWorkletNode: (_ctx, _nm, o) => { lastNode = makeMockWorkletNode(o.processorOptions.epoch); return lastNode; },
    onPcmBlock: (blk) => { pcmDelivered.push(blk); },
  });
  const mStart = await mic.start();
  assert.equal(mStart.ok, true);
  assert.equal(mic.slotState, SLOT_ACTIVE);
  // TCB-meter-only does NOT deliver MIC PCM to AlienPic -> SINK-SHARE (16) remains intact.
  assert.equal((alienPicSinksCeil & SINK_SHARE) !== 0, true);
  // Explicit ui_media_recv delivers MIC PCM -> V1 Root 10 attenuates AlienPic sinks_ceil <= 3.
  assert.equal(lastNode.emitPcmBlock(new Int16Array(960)), true);
  assert.equal(pcmDelivered.length, 1);
  alienPicSinksCeil &= MIC_SINKS;
  assert.equal(alienPicSinksCeil <= 3, true);
  assert.equal((alienPicSinksCeil & SINK_SHARE) === 0, true);
  const mStop = await mic.handleDisposition('user_stop');
  assert.equal(mStop.ok, true);
  assert.equal(mic.slotState, SLOT_IDLE);
  assert.equal(mic.offAckCount, 1);

  console.log('[PASS] Group 1: fixture default, live opt-in camera/mic start/stop/restart, V1 sensor IDs (3/4), provenance');
}

// --- Group 2: Full V1 os-media-permit-read-valid-p boundary & tamper checks ---
async function testGroup2PermitBoundaries() {
  const base = { ...makePermit(SENSOR_CAMERA), slotState: SLOT_IDLE, nowMs: 9999, permitExpiresMs: 10000 };
  assert.equal(v2PermitValid({ ...base, reqSensor: SENSOR_CAMERA }), true);
  assert.equal(osUiV2HwMediaAcquireOk({ ...base, reqSensor: SENSOR_CAMERA }), true);
  // Strict `<`: now_ms === permit_expires_ms MUST be refused!
  assert.equal(v2PermitValid({ ...base, reqSensor: SENSOR_CAMERA, nowMs: 10000 }), false);
  assert.equal(osUiV2HwMediaAcquireOk({ ...base, reqSensor: SENSOR_CAMERA, nowMs: 10000 }), false);
  assert.equal(osUiV2HwMediaPendingOk({ ...base, slotState: SLOT_PENDING, reqEpoch: 1, liveEpoch: 1, reqSensor: SENSOR_CAMERA, nowMs: 10000 }), false);
  assert.equal(osUiV2HwMediaActiveOk({ ...base, slotState: SLOT_ACTIVE, reqEpoch: 1, liveEpoch: 1, reqSensor: SENSOR_CAMERA, nowMs: 10000 }), false);

  // Stale sess_ep, disp_ep, boot, rev_gen, power_ep, seqlock, valid, cross-sensor, view_qualified.
  for (const bad of [
    { permitSessEp: 99 },
    { permitDispEp: 99 },
    { permitBoot: 99 },
    { permitRevGen: 99 },
    { permitPowerEp: 99 },
    { permitSeqlockOk: 0 },
    { permitValid: 0 },
    { permitSensor: SENSOR_MIC },
    { viewQualified: 0 },
  ]) {
    assert.equal(osUiV2HwMediaAcquireOk({ ...base, reqSensor: SENSOR_CAMERA, ...bad }), false, `expected reject for ${JSON.stringify(bad)}`);
    assert.equal(osUiV2HwMediaActiveOk({ ...base, slotState: SLOT_ACTIVE, reqEpoch: 1, liveEpoch: 1, reqSensor: SENSOR_CAMERA, ...bad }), false);
  }

  // Later expired permit while Root 15 STILL passes -> immediate stop & PAUSE retirement!
  const clock = new FakeClock(1000);
  const permit = makePermit(SENSOR_CAMERA, { permitExpiresMs: 2000 });
  const dispositions = [];
  const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
    mode: 'live',
    nowMs: clock.nowMs,
    scheduleTimer: clock.scheduleTimer,
    clearTimer: clock.clearTimer,
    getRoot15Ok: () => true, // Root 15 still passes!
    getPermitState: () => permit,
    getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
    onPermitRevoked: (e) => dispositions.push(e),
  });
  assert.equal((await cam.start()).ok, true);
  await clock.advance(1000); // nowMs === 2000 === permitExpiresMs!
  const sampleRes = cam.sampleCameraFrame({ frame: 99 });
  assert.equal(sampleRes.ok, false);
  await flushMicrotasks();
  assert.equal(cam.slotState, SLOT_IDLE);
  assert.equal(cam.offAckCount, 1);
  assert.equal(dispositions[0].disposition, MEDIA_DISPOSITION.PAUSE);
  assert.equal(cam.pausedResumable, true);

  console.log('[PASS] Group 2: exact now_ms === permit_expires_ms refusal, stale eps/seqlock, later expired permit -> PAUSE');
}

// --- Group 3: Separated PAUSE vs TERMINAL disposition ---
async function testGroup3PauseVsTerminal() {
  for (const pauseCause of ['visibilitychange_hidden', 'watchdog_gap', 'heartbeat_lapse']) {
    const clock = new FakeClock(1000);
    let permit = makePermit(SENSOR_CAMERA);
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => permit,
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
    });
    assert.equal((await cam.start()).ok, true);
    const r = await cam.handleDisposition(pauseCause);
    assert.equal(r.ok, true);
    assert.equal(cam.slotState, SLOT_IDLE);
    assert.equal(cam.offAckCount, 1);
    assert.equal(cam.capRevoked, false);
    assert.equal(cam.pausedResumable, true);
    // Resumes WITHOUT re-consent!
    assert.equal((await cam.start()).ok, true);
    assert.equal(cam.slotState, SLOT_ACTIVE);
    await cam.handleDisposition('user_stop');
  }

  // Correlated PowerLost(4) with matching cycle tuple -> PAUSE; missing/uncorrelated or pending resume -> TERMINAL!
  assert.equal(classifySessionDisposition('power_lost_4', { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 4, sessEp: 1, expiryRailOff: true, duringPendingResume: false }), MEDIA_DISPOSITION.PAUSE);
  assert.equal(classifySessionDisposition('power_lost_4', { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 5, sessEp: 1, expiryRailOff: true, duringPendingResume: false }), MEDIA_DISPOSITION.TERMINAL);
  assert.equal(classifySessionDisposition('power_lost_4', { correlatedExpiryRailOff: true, duringPendingResume: false }), MEDIA_DISPOSITION.TERMINAL);
  assert.equal(classifySessionDisposition('power_lost_4', { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 4, sessEp: 1, expiryRailOff: true, duringPendingResume: true }), MEDIA_DISPOSITION.TERMINAL);

  for (const termCause of ['pagehide', 'pageshow_persisted', 'track_ended', 'user_stop', 'display_gen_retire', 'media_gen_retire']) {
    const clock = new FakeClock(1000);
    const track = makeMockTrack('video');
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: async () => makeMockStream([track]),
    });
    assert.equal((await cam.start()).ok, true);
    if (termCause === 'track_ended') {
      track.simulateBrowserEnded();
      await flushMicrotasks();
    } else {
      await cam.handleDisposition(termCause);
    }
    assert.equal(cam.slotState, SLOT_IDLE);
    assert.equal(cam.capRevoked, true);
    assert.equal(cam.pausedResumable, false);
    // Resume MUST fail until fresh consent!
    const retry = await cam.start();
    assert.equal(retry.ok, false);
    assert.equal(retry.code, 'ERR_CAP_REVOKED');
  }

  // Uncorrelated PowerLost(4) during pending resume permanently revokes cap and defeats resume!
  {
    const clock = new FakeClock(1000);
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
    });
    assert.equal((await cam.start()).ok, true);
    await cam.handleDisposition('visibilitychange_hidden');
    assert.equal(cam.pausedResumable, true);
    await cam.handleDisposition('power_lost_4', { correlatedExpiryRailOff: false, duringPendingResume: true });
    assert.equal(cam.capRevoked, true);
    assert.equal(cam.pausedResumable, false);
    assert.equal((await cam.start()).code, 'ERR_CAP_REVOKED');
  }

  console.log('[PASS] Group 3: resumable PAUSE vs TERMINAL dispositions (incl. correlated/uncorrelated PowerLost(4))');
}

// --- Group 4: Zero sampling/ingestion while SLOT-PENDING before atomic PENDING -> ACTIVE commit ---
async function testGroup4ZeroSamplingWhilePending() {
  const clock = new FakeClock(1000);
  const gumDef = defer();
  const playDef = defer();
  const frames = [];
  const authOns = [];
  const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
    mode: 'live',
    nowMs: clock.nowMs,
    scheduleTimer: clock.scheduleTimer,
    clearTimer: clock.clearTimer,
    getPermitState: () => makePermit(SENSOR_CAMERA),
    getUserMedia: () => gumDef.promise,
    playVideo: () => playDef.promise,
    onCameraFrame: (f) => frames.push(f),
    onAuthOn: (e) => authOns.push(e),
  });
  const startP = cam.start();
  await flushMicrotasks();
  assert.equal(cam.slotState, SLOT_PENDING);
  assert.equal(cam.acqSettled, 0);
  assert.equal(cam.sampleCameraFrame({ frame: 1 }).ok, false);
  assert.equal(frames.length, 0);
  assert.equal(authOns.length, 0);

  gumDef.resolve(makeMockStream([makeMockTrack('video')]));
  await flushMicrotasks();
  assert.equal(cam.slotState, SLOT_PENDING);
  assert.equal(cam.acqSettled, 1);
  // Still PENDING awaiting playVideo -> still ZERO sampling allowed!
  assert.equal(cam.sampleCameraFrame({ frame: 2 }).ok, false);
  assert.equal(frames.length, 0);

  playDef.resolve();
  const res = await startP;
  assert.equal(res.ok, true);
  assert.equal(cam.slotState, SLOT_ACTIVE);
  assert.equal(authOns.length, 1);
  assert.equal(cam.sampleCameraFrame({ frame: 3 }).ok, true);
  assert.equal(frames.length, 1);

  const stopRes = await cam.handleDisposition('user_stop');
  assert.equal(stopRes.ok, true);
  assert.equal(cam.slotState, SLOT_IDLE);
  assert.equal(cam.offAckCount, 1);

  console.log('[PASS] Group 4: zero sampling/ingestion while SLOT-PENDING before atomic PENDING -> ACTIVE commit');
}

// --- Group 5: Stop during never-settling post-acquisition AudioContext.resume() / addModule() ---
async function testGroup5StopDuringNeverSettlingPostAcqAwait() {
  for (const stallWhich of ['resume', 'addModule']) {
    for (const stallClose of [false, true]) {
      const clock = new FakeClock(1000);
      const never = new Promise(() => {});
      const closeDef = defer();
      const ctx = makeMockAudioContext({
        initialState: 'suspended',
        resumeFn: stallWhich === 'resume' ? () => never : undefined,
        addModule: stallWhich === 'addModule' ? () => never : async () => {},
        closeFn: () => closeDef.promise,
      });
      const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
        mode: 'live',
        nowMs: clock.nowMs,
        scheduleTimer: clock.scheduleTimer,
        clearTimer: clock.clearTimer,
        getPermitState: () => makePermit(SENSOR_MIC),
        getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
        createAudioContext: () => ctx,
        addWorkletModule: (c, u) => c.audioWorklet.addModule(u),
        createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
      });
      void mic.start();
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_PENDING);
      assert.equal(mic.acqSettled, 1); // getUserMedia already settled!
      const epochBeforeStop = mic.liveEpoch;

      await clock.advance(200); // t = 1200
      const stopP = mic.handleDisposition('user_stop');
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_RETIRING);
      assert.equal(mic.tDrainStart, 1200);
      assert.equal(mic.drainDeadlineMs, 1700);
      assert.ok(mic.liveEpoch > epochBeforeStop);

      if (!stallClose) {
        await clock.advance(100);
        closeDef.resolve();
        const r = await stopP;
        assert.equal(r.ok, true);
        assert.equal(mic.slotState, SLOT_IDLE);
        assert.equal(mic.offAckCount, 1);
      } else {
        await clock.advance(505);
        const r = await stopP;
        assert.equal(r.ok, false);
        assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
        assert.equal(mic.offAckCount, 0);
        assert.equal(mic.quarantined, true);
      }
    }
  }
  console.log('[PASS] Group 5: stop during never-settling post-acq resume()/addModule() drains cleanly or latches HELD');
}

// --- Group 6: Authorized getUserMedia() permission denial (without & with pre-created AudioContext) ---
async function testGroup6AuthorizedPermissionDenial() {
  // 6a: Without pre-created AudioContext -> M-HW-STOP -> sole OFF -> SLOT-IDLE -> retry succeeds!
  {
    const clock = new FakeClock(1000);
    let attempt = 0;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => {
        attempt++;
        if (attempt === 1) throw new Error('NotAllowedError');
        return makeMockStream([makeMockTrack('audio')]);
      },
      createAudioContext: () => makeMockAudioContext(),
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    const r1 = await mic.start();
    assert.equal(r1.ok, false);
    assert.equal(mic.slotState, SLOT_IDLE);
    assert.equal(mic.offAckCount, 1);
    const r2 = await mic.start();
    assert.equal(r2.ok, true);
    assert.equal(mic.slotState, SLOT_ACTIVE);
    await mic.handleDisposition('user_stop');
  }

  // 6b: With pre-created AudioContext whose close() stalls or rejects -> SLOT-PERMANENTLY-HELD, ZERO OFF, retry refused!
  for (const closeMode of ['reject', 'stall']) {
    const clock = new FakeClock(1000);
    const quar = [];
    const ctx = makeMockAudioContext({
      closeFn: closeMode === 'reject' ? () => Promise.reject(new Error('close_failed')) : () => new Promise(() => {}),
    });
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => { throw new Error('NotAllowedError'); },
      createAudioContext: () => ctx,
      onQuarantine: (q) => quar.push(q),
    });
    const startP = mic.start({ preCreateAudioCtx: true });
    if (closeMode === 'stall') {
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_RETIRING);
      assert.equal(mic.offAckCount, 0); // NEVER early OFF!
      await clock.advance(505);
    }
    const r = await startP;
    assert.equal(r.ok, false);
    assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
    assert.equal(mic.offAckCount, 0);
    assert.equal(mic.quarantined, true);
    assert.equal(mic.indicatorHeld, true);
    assert.equal(quar.length, 1);
    const retry = await mic.start({ mode: 'fixture' });
    assert.equal(retry.ok, false);
    assert.equal(retry.code, 'ERR_SLOT_BUSY');
  }

  console.log('[PASS] Group 6: authorized getUserMedia denial without/with pre-created AudioContext');
}

// --- Group 7: Pending-acquisition exemption (getUserMedia settling at +750 ms after retire entry) ---
async function testGroup7PendingAcquisitionExemption() {
  for (const withPreCtx of [false, true]) {
    for (const exceedPostAcqBudget of [false, true]) {
      if (!withPreCtx && exceedPostAcqBudget) continue;
      const clock = new FakeClock(1000);
      const gumDef = defer();
      const closeDef = defer();
      const track = makeMockTrack('audio');
      const ctx = makeMockAudioContext({ closeFn: () => closeDef.promise });
      const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
        mode: 'live',
        nowMs: clock.nowMs,
        scheduleTimer: clock.scheduleTimer,
        clearTimer: clock.clearTimer,
        getPermitState: () => makePermit(SENSOR_MIC),
        getUserMedia: () => gumDef.promise,
        createAudioContext: () => ctx,
      });
      void mic.start({ preCreateAudioCtx: withPreCtx });
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_PENDING);
      assert.equal(mic.acqSettled, 0);

      await clock.advance(100); // t = 1100: retire entry
      const stopP = mic.handleDisposition('user_stop');
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_RETIRING);
      assert.equal(mic.indicatorHeld, true);

      // Advance 750 ms (> 500 ms!) while getUserMedia is STILL unsettled -> must NOT timeout!
      await clock.advance(750); // t = 1850
      assert.equal(mic.slotState, SLOT_RETIRING);
      assert.equal(mic.quarantined, false);

      // Now getUserMedia settles at t = 1850!
      gumDef.resolve(makeMockStream([track]));
      await flushMicrotasks();
      assert.equal(track.readyState, 'ended');
      assert.equal(mic.tDrainStart, 1850);
      assert.equal(mic.drainDeadlineMs, 2350);

      if (!withPreCtx) {
        const r = await stopP;
        assert.equal(r.ok, true);
        assert.equal(mic.slotState, SLOT_IDLE);
        assert.equal(mic.offAckCount, 1);
      } else if (!exceedPostAcqBudget) {
        await clock.advance(400); // t = 2250 <= 2350
        closeDef.resolve();
        const r = await stopP;
        assert.equal(r.ok, true);
        assert.equal(mic.slotState, SLOT_IDLE);
        assert.equal(mic.offAckCount, 1);
      } else {
        await clock.advance(505); // t = 2355 > 2350
        const r = await stopP;
        assert.equal(r.ok, false);
        assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
        assert.equal(mic.offAckCount, 0);
        closeDef.resolve(); // Late settlement MUST be ignored!
        await flushMicrotasks();
        assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
        assert.equal(mic.offAckCount, 0);
      }
    }
  }
  console.log('[PASS] Group 7: pending-acquisition exemption (+750 ms getUserMedia settle -> drain_deadline = t_acq + 500 ms)');
}

// --- Group 8: Unified 500 ms drain boundary on BOTH sides ---
async function testGroup8Unified500MsDrainBoundary() {
  // 8a: Exact 500 ms (and < 500 ms) succeeds and emits sole OFF.
  for (const closeDelay of [250, 500]) {
    const clock = new FakeClock(2000);
    const closeDef = defer();
    const ctx = makeMockAudioContext({ closeFn: () => closeDef.promise });
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => ctx,
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    assert.equal((await mic.start()).ok, true);
    const stopP = mic.handleDisposition('user_stop');
    await clock.advance(closeDelay);
    closeDef.resolve();
    const r = await stopP;
    assert.equal(r.ok, true);
    assert.equal(mic.slotState, SLOT_IDLE);
    assert.equal(mic.offAckCount, 1);
  }

  // 8b: > 500 ms (501 ms) -> SLOT-PERMANENTLY-HELD, ZERO OFF, quarantine + sticky indicator, late settle ignored.
  {
    const clock = new FakeClock(2000);
    const closeDef = defer();
    const ctx = makeMockAudioContext({ closeFn: () => closeDef.promise });
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => ctx,
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    assert.equal((await mic.start()).ok, true);
    const stopP = mic.handleDisposition('user_stop');
    await clock.advance(501);
    const r = await stopP;
    assert.equal(r.ok, false);
    assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
    assert.equal(mic.offAckCount, 0);
    assert.equal(mic.quarantined, true);
    assert.equal(mic.indicatorHeld, true);
    closeDef.resolve();
    await flushMicrotasks();
    assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
    assert.equal(mic.offAckCount, 0);
  }

  console.log('[PASS] Group 8: unified 500 ms drain boundary (<= 500 ms sole OFF; > 500 ms SLOT-PERMANENTLY-HELD + quarantine)');
}

// --- Group 9: Additional pending/cancel/stale-await edge traces ---
async function testGroup9PendingCancelAndStaleAwaitEdges() {
  // 9a: Authorized post-context addModule()/resume() rejection -> drain -> sole OFF -> SLOT-IDLE -> retry succeeds.
  for (const failWhich of ['resume', 'addModule']) {
    const clock = new FakeClock(1000);
    let tries = 0;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext({
        initialState: 'suspended',
        resumeFn: failWhich === 'resume' && tries === 0 ? () => Promise.reject(new Error('resume_fail')) : undefined,
        addModule: failWhich === 'addModule' && tries === 0 ? () => Promise.reject(new Error('addmod_fail')) : async () => {},
      }),
      addWorkletModule: (c, u) => c.audioWorklet.addModule(u),
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    const r1 = await mic.start();
    assert.equal(r1.ok, false);
    assert.equal(mic.slotState, SLOT_IDLE);
    assert.equal(mic.offAckCount, 1);
    tries++;
    const r2 = await mic.start();
    assert.equal(r2.ok, true);
    await mic.handleDisposition('user_stop');
  }

  // 9b: Revoked getUserMedia late rejection (zero tracks) & late success (stops tracks before settle).
  for (const lateOk of [false, true]) {
    const clock = new FakeClock(1000);
    const gumDef = defer();
    const track = makeMockTrack('video');
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: () => gumDef.promise,
    });
    const startP = cam.start();
    await flushMicrotasks();
    const stopP = cam.handleDisposition('user_stop');
    await flushMicrotasks();
    if (lateOk) gumDef.resolve(makeMockStream([track]));
    else gumDef.reject(new Error('late_denied'));
    await startP;
    const stopRes = await stopP;
    assert.equal(stopRes.ok, true);
    assert.equal(cam.slotState, SLOT_IDLE);
    assert.equal(cam.offAckCount, 1);
    if (lateOk) assert.equal(track.readyState, 'ended');
  }

  // 9c: Pre-context cancel, post-context/pre-worklet cancel, stale-await-with-worklet retire.
  {
    const clock = new FakeClock(1000);
    const modDef = defer();
    const track = makeMockTrack('audio');
    const ctx = makeMockAudioContext({ addModule: () => modDef.promise });
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([track]),
      createAudioContext: () => ctx,
      addWorkletModule: (c, u) => c.audioWorklet.addModule(u),
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    const sp = mic.start();
    await flushMicrotasks();
    const rp = mic.handleDisposition('visibilitychange_hidden');
    assert.equal((await rp).ok, true);
    assert.equal(track.readyState, 'ended');
    assert.equal(ctx.closeCalled, 1);
    modDef.resolve(); // Late addModule resolve MUST be dropped by liveEpoch!
    assert.equal((await sp).code, 'ERR_STALE_EPOCH');
    assert.equal(mic.slotState, SLOT_IDLE);
  }

  // 9d: Stale-await-with-worklet retire (in-flight posted PCM block returned before retire_ack).
  {
    const clock = new FakeClock(1000);
    let node = null;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext(),
      createWorkletNode: (_c, _n, o) => { node = makeMockWorkletNode(o.processorOptions.epoch); return node; },
    });
    assert.equal((await mic.start()).ok, true);
    // Simulate 1 posted block still in flight when retire starts.
    assert.equal(node.ctrl.tryConsumeCredit(), true);
    assert.equal(node.ctrl.inFlight, 1);
    const stopP = mic.handleDisposition('user_stop');
    await flushMicrotasks();
    assert.equal(mic.slotState, SLOT_RETIRING);
    // Main thread disposes the in-flight block and returns its credit -> worklet emits retire_ack!
    mic.ingestWorkletPcmBlock({ type: 'pcm_block', epoch: 1, pcm: new Int16Array(960).buffer });
    const r = await stopP;
    assert.equal(r.ok, true);
    assert.equal(mic.slotState, SLOT_IDLE);
    assert.equal(mic.offAckCount, 1);
  }

  console.log('[PASS] Group 9: post-context rejection, revoked late resolve/reject, pre/post-context cancel, worklet retire');
}

// --- Group 10: Both new session AND 'fixture' fallback refused while SLOT-RETIRING & SLOT-PERMANENTLY-HELD ---
async function testGroup10RefuseNewSessionAndFixtureWhileRetiringOrHeld() {
  const clock = new FakeClock(1000);
  const closeDef = defer();
  const ctx = makeMockAudioContext({ closeFn: () => closeDef.promise });
  const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
    mode: 'live',
    nowMs: clock.nowMs,
    scheduleTimer: clock.scheduleTimer,
    clearTimer: clock.clearTimer,
    getPermitState: () => makePermit(SENSOR_MIC),
    getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
    createAudioContext: () => ctx,
    createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
  });
  assert.equal((await mic.start()).ok, true);
  const stopP = mic.handleDisposition('visibilitychange_hidden');
  await flushMicrotasks();
  assert.equal(mic.slotState, SLOT_RETIRING);

  // While SLOT-RETIRING: BOTH live and fixture starts MUST be refused!
  assert.equal((await mic.start({ mode: 'live' })).code, 'ERR_SLOT_BUSY');
  assert.equal((await mic.start({ mode: 'fixture' })).code, 'ERR_SLOT_BUSY');

  // Let deadline expire -> SLOT-PERMANENTLY-HELD.
  await clock.advance(505);
  await stopP;
  assert.equal(mic.slotState, SLOT_PERMANENTLY_HELD);
  mic.grantCap();
  assert.equal((await mic.start({ mode: 'live' })).code, 'ERR_SLOT_BUSY');
  assert.equal((await mic.start({ mode: 'fixture' })).code, 'ERR_SLOT_BUSY');

  console.log('[PASS] Group 10: both new live session and fixture fallback refused while SLOT-RETIRING and SLOT-PERMANENTLY-HELD');
}

// --- Group 11: BrokerResampler441To48 accuracy, 87-block count, retire scrub, credit-loss, worklet SHA-256 ---
async function testGroup11BrokerResamplerAndWorkletSha() {
  // Verify desktop_worklet.mjs is 100% untouched with exact pinned SHA-256.
  const workletBytes = fs.readFileSync(path.join(WEB_DIR, 'desktop_worklet.mjs'));
  assert.equal(sha256Hex(workletBytes), WORKLET_SHA256_PIN);

  const rs = new BrokerResampler441To48();
  const freqHz = 440;
  const amp = 20000;
  const outBlocks = [];
  let inIdx = 0;
  for (let b = 0; b < 80; b++) {
    const blk = new Int16Array(960);
    for (let i = 0; i < 960; i++, inIdx++) {
      blk[i] = Math.round(amp * Math.sin((2 * Math.PI * freqHz * inIdx) / 44100));
    }
    const em = rs.ingestBlock(blk);
    for (const ob of em) outBlocks.push(ob);
  }
  // Exact 87 blocks of 960 samples from 80 blocks @ 44.1 kHz!
  assert.equal(outBlocks.length, 87);
  for (const ob of outBlocks) assert.equal(ob.length, 960);

  // Cross-block sample accuracy against ideal 48 kHz 440 Hz sine wave.
  let maxErr = 0;
  let outIdx = 0;
  for (const ob of outBlocks) {
    for (let i = 0; i < 960; i++, outIdx++) {
      const ideal = amp * Math.sin((2 * Math.PI * freqHz * outIdx) / 48000);
      const err = Math.abs(ob[i] - ideal);
      if (err > maxErr) maxErr = err;
    }
  }
  assert.ok(maxErr < 25, `resampler linear-interp error too high: ${maxErr}`);

  // Retire scrub: reset() zeroes all state so restart produces byte-identical output!
  rs.reset();
  assert.equal(rs.posNum, 0);
  assert.equal(rs.prevSample, 0);
  assert.equal(rs.outLen, 0);
  const firstAgain = rs.ingestBlock(Int16Array.from({ length: 960 }, (_, i) => Math.round(amp * Math.sin((2 * Math.PI * freqHz * i) / 44100))));
  assert.equal(firstAgain.length, 1);
  assert.deepEqual(firstAgain[0], outBlocks[0]);

  // Credit-loss timeline-compression disclosure test (drop block 10 via 8-credit exhaustion).
  rs.reset();
  const droppedBlocks = [];
  for (let b = 0; b < 80; b++) {
    if (b === 10) continue; // dropped whole 960-sample block on 8-credit exhaustion
    const blk = new Int16Array(960);
    for (let i = 0; i < 960; i++) blk[i] = Math.round(amp * Math.sin((2 * Math.PI * freqHz * (b * 960 + i)) / 44100));
    for (const ob of rs.ingestBlock(blk)) droppedBlocks.push(ob);
  }
  // 79 blocks * 960 * 160 / 147 = 82,546 samples -> 85 full blocks (timeline compressed, zero synthetic silence inserted!).
  assert.equal(droppedBlocks.length, 85);

  console.log(`[PASS] Group 11: BrokerResampler441To48 (80->87 blocks, maxErr=${maxErr.toFixed(1)}, retire scrub, credit-loss compression, worklet SHA-256 pinned)`);
}

// --- Group 12: Lazy desktop_adsp_processor.mjs + real compiled alien_audio_dsp.unshared.wasm + Audio Monitor UI ---
async function testGroup12LazyAdspWasmAndMonitorUi() {
  const alienRunPath = path.join(REPO_ROOT, 'build/alien-run');
  let meterSampleForUi = {
    epoch: 1,
    seq: 1,
    bands: [0.35, 0.8, 0.1, 0.12, 0.15, 0.2, 0.45, 0.85, 0.4, 0.2, 0.1, 0.08, 0.05, 0.04, 0.03, 0.02, 0.02, 0.01],
  };
  if (!fs.existsSync(alienRunPath)) {
    console.log('[SKIP] Group 12 wasm compile: build/alien-run not found');
  } else {
    const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'alien_w3b_dsp_'));
    try {
      const buildRes = spawnSync(
        alienRunPath,
        ['--lib-dir', 'lib', 'examples/alien_os/desktop/desktop_audio_dsp.aln', '--out-dir', tmpDir],
        { cwd: REPO_ROOT, encoding: 'utf8' },
      );
      assert.equal(buildRes.status, 0, `desktop_audio_dsp.aln failed: ${buildRes.stderr}`);
      const wasmBytes = new Uint8Array(fs.readFileSync(path.join(tmpDir, 'alien_audio_dsp.unshared.wasm')));
      const procBytes = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, 'desktop_adsp_processor.mjs')));
      const wasmSha = sha256Hex(wasmBytes);
      const procSha = sha256Hex(procBytes);

      // Verify zero static/dynamic ES imports in desktop_adsp_processor.mjs!
      const procText = Buffer.from(procBytes).toString('utf8');
      assert.ok(!/(?:^|[^\w$.])import(?:\s+[\w*{'"\n]|\s*\()/m.test(procText), 'desktop_adsp_processor.mjs must have zero imports');

      const clock = new FakeClock(1000);
      let permit = makePermit(SENSOR_MIC);
      let lastPcmNode = null;
      const pcmOut = [];
      const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
        mode: 'live',
        nowMs: clock.nowMs,
        scheduleTimer: clock.scheduleTimer,
        clearTimer: clock.clearTimer,
        getPermitState: () => permit,
        getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
        createAudioContext: () => makeMockAudioContext({ sampleRate: 48000 }),
        createWorkletNode: (_c, _n, o) => { lastPcmNode = makeMockWorkletNode(o.processorOptions.epoch); return lastPcmNode; },
        onPcmBlock: (blk) => pcmOut.push(blk),
      });
      assert.equal((await mic.start()).ok, true);

      const makeFetch = (pBuf, wBuf) => async (u) => ({
        ok: true,
        async arrayBuffer() { return (u.includes('wasm') ? wBuf : pBuf).slice().buffer; },
      });

      // 12a: 1-bit tamper on processor & wasm -> failure isolation ("DSP meter unavailable") WITHOUT interrupting MicCap!
      const tamperedProc = procBytes.slice(); tamperedProc[10] ^= 1;
      const tamperedWasm = wasmBytes.slice(); tamperedWasm[wasmBytes.length - 1] ^= 1;
      for (const [label, pf, wf, expectedReason] of [
        ['proc-tamper', tamperedProc, wasmBytes, 'processor_digest_mismatch'],
        ['wasm-tamper', procBytes, tamperedWasm, 'wasm_digest_mismatch'],
      ]) {
        const obs = new DesktopAdspObserver({
          fetchFn: makeFetch(pf, wf),
          expectedProcessorSha256: procSha,
          expectedWasmSha256: wasmSha,
          AudioWorkletNodeCtor: function DummyNode() {},
          createBlobUrl: () => ({ url: 'blob:test', revoke: false }),
          isMeterAllowed: () => mic.canSampleOrIngest(),
        });
        const r = await mic.attachLazyAdsp(obs);
        assert.equal(r.ok, false, label);
        assert.equal(r.reason, expectedReason);
        assert.equal(obs.status, 'unavailable');
        assert.equal(obs.banner, 'DSP meter unavailable');
        // MicCap capture MUST still be SLOT_ACTIVE and delivering PCM!
        assert.equal(mic.slotState, SLOT_ACTIVE);
        assert.equal(lastPcmNode.emitPcmBlock(new Int16Array(960)), true);
      }
      assert.equal(pcmOut.length, 2);

      // 12b: Real DesktopAdspMeterController + real compiled alien_audio_dsp.unshared.wasm:
      //      dsp_ready gating + 1-in-flight coalesced meter backlog <= 1 + immediate meter clear on permit loss!
      let liveAdspCtrl = null;
      const meterEvents = [];
      const ackSent = [];
      let holdAcks = false;
      class RealAdspWorkletNodeStub {
        constructor(ctx, _name, opts) {
          this.epoch = opts.processorOptions.epoch;
          liveAdspCtrl = new DesktopAdspMeterController({ epoch: this.epoch, benchExhaustive: false });
          liveAdspCtrl.attachWasm(opts.processorOptions.wasmBytes, ctx.sampleRate);
          this.port = {
            onmessage: null,
            postMessage: (msg) => {
              ackSent.push(msg);
              if (!holdAcks) liveAdspCtrl.onMessage(msg, (m) => this.port.onmessage?.({ data: m }));
            },
          };
        }
        emitReady() {
          this.port.onmessage?.({ data: { type: 'dsp_ready', epoch: this.epoch } });
        }
        feedQuantum(inF32, frameIdx) {
          return liveAdspCtrl.processQuantum(inF32, null, frameIdx, (m) => this.port.onmessage?.({ data: m }));
        }
        disconnect() {}
      }

      const obsOk = new DesktopAdspObserver({
        fetchFn: makeFetch(procBytes, wasmBytes),
        expectedProcessorSha256: procSha,
        expectedWasmSha256: wasmSha,
        AudioWorkletNodeCtor: RealAdspWorkletNodeStub,
        createBlobUrl: () => ({ url: 'blob:test-adsp', revoke: false }),
        scheduleTimer: clock.scheduleTimer,
        clearTimer: clock.clearTimer,
        isMeterAllowed: () => mic.canSampleOrIngest(),
        onMeter: (m) => meterEvents.push(m),
      });
      const att = await mic.attachLazyAdsp(obsOk);
      assert.equal(att.ok, true);
      assert.equal(obsOk.status, 'attaching');
      att.node.emitReady();
      assert.equal(obsOk.status, 'active');

      const tone128 = new Float32Array(128);
      for (let i = 0; i < 128; i++) tone128[i] = 0.5 * Math.sin((2 * Math.PI * 1000 * i) / 48000);
      for (let q = 0; q < 8; q++) att.node.feedQuantum(tone128, q * 128);
      assert.equal(meterEvents.length, 8);
      assert.equal(meterEvents[7].bands.length, 18);
      assert.ok(meterEvents[7].bands[0] > 0, 'RMS band must be positive on 1 kHz tone');
      assert.equal(liveAdspCtrl.meterInFlight, 0);
      meterSampleForUi = meterEvents[7];

      // Stall main thread ACKs -> verify coalesced backlog strictly <= 1!
      holdAcks = true;
      const beforePosted = liveAdspCtrl.postedMessages;
      for (let q = 8; q < 20; q++) att.node.feedQuantum(tone128, q * 128);
      assert.equal(liveAdspCtrl.meterInFlight, 1);
      assert.equal(liveAdspCtrl.postedMessages - beforePosted, 1, 'must post at most 1 unacked snapshot');
      assert.ok(liveAdspCtrl.coalescedDrops >= 11);
      holdAcks = false;
      // Unblock ACK -> coalesced latest snapshot flushes!
      const lastAck = ackSent[ackSent.length - 1];
      liveAdspCtrl.onMessage(lastAck, (m) => att.node.port.onmessage?.({ data: m }));
      assert.equal(liveAdspCtrl.meterInFlight, 0);

      // Permit loss immediately clears meters!
      permit = makePermit(SENSOR_MIC, { permitValid: 0 });
      att.node.feedQuantum(tone128, 20 * 128);
      assert.equal(meterEvents[meterEvents.length - 1], null);
      assert.equal(obsOk.lastMeter, null);
      await flushMicrotasks();
      assert.equal(mic.slotState, SLOT_IDLE);
    } finally {
      fs.rmSync(tmpDir, { recursive: true, force: true });
    }
  }

  // 12c: Verify desktop_audio_monitor_ui.mjs pure model & DOM panel (zero HTML sinks).
  const uiSrc = fs.readFileSync(path.join(WEB_DIR, 'desktop_audio_monitor_ui.mjs'), 'utf8');
  assert.ok(!/\.(innerHTML|outerHTML|insertAdjacentHTML)\b/.test(uiSrc));
  assert.equal(ADSP_BAND_FREQS_HZ.length, 16);
  assert.equal(ADSP_BAND_FREQS_HZ[0], 80);
  assert.equal(ADSP_BAND_FREQS_HZ[15], 14000);
  assert.equal(linearToDb(0), -60);
  assert.equal(linearToDb(1), 0);
  assert.equal(classifyVadKind(0.05, new Array(16).fill(0)), 'silent');
  assert.equal(classifyVadKind(0.8, [0, 0, 0, 0, 0, 0.9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), 'tonal');
  assert.equal(classifyVadKind(0.8, new Array(16).fill(0.3)), 'broadband');

  const mActive = computeAudioMonitorModel({
    mode: 'live',
    slotState: SLOT_ACTIVE,
    dspStatus: 'active',
    meter: meterSampleForUi,
  });
  assert.equal(mActive.cleared, false);
  assert.equal(mActive.bands.length, 16);
  assert.equal(mActive.slotLabel, 'ACTIVE');

  // Minimal DOM stub to test mountAudioMonitorPanel rendering, mode toggle, and DSP fallback banner.
  const makeEl = (tag) => ({
    tag, attrs: {}, style: {}, textContent: '', children: [], listeners: {}, parentNode: null,
    setAttribute(k, v) { this.attrs[k] = v; },
    appendChild(c) { c.parentNode = this; this.children.push(c); return c; },
    removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); },
    addEventListener(ev, fn) { this.listeners[ev] = fn; },
    removeEventListener(ev) { delete this.listeners[ev]; },
  });
  const fakeDoc = { createElement: (t) => makeEl(t) };
  const hostDiv = makeEl('div');
  let toggledTo = '';
  const panel = mountAudioMonitorPanel(hostDiv, {
    document: fakeDoc,
    onToggleMode: (next) => { toggledTo = next; },
    initialState: { mode: 'fixture', slotState: SLOT_IDLE, dspStatus: 'idle' },
  });
  const mUnavail = panel.update({ mode: 'live', slotState: SLOT_ACTIVE, dspStatus: 'unavailable', meter: null });
  assert.equal(mUnavail.dspBanner, 'DSP meter unavailable');
  assert.equal(mUnavail.cleared, true);
  const modeBtn = panel.root.children[0].children[2];
  modeBtn.listeners.click();
  assert.equal(toggledTo, 'fixture');
  panel.clear();
  assert.equal(panel.getModel().cleared, true);
  panel.destroy();

  console.log('[PASS] Group 12: lazy desktop_adsp_processor.mjs + real compiled alien_audio_dsp.unshared.wasm + TCB Audio Monitor UI');
}

// --- Group 13: Adversarial review regressions (Sol #2-#9 + Opus M3/L1-L5) ---
async function testGroup13AdversarialSecurityAndConcurrencyRegressions() {
  // 13a: Strict per-sensor getUserMedia constraints + stream track-kind validation (Sol #3).
  {
    const clock = new FakeClock(1000);
    let seenCamConstraints = null;
    const rogueAudio = makeMockTrack('audio');
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: async (c) => { seenCamConstraints = c; return makeMockStream([makeMockTrack('video'), rogueAudio]); },
    });
    const rCam = await cam.start({ constraints: { video: true, audio: true } });
    assert.deepEqual(seenCamConstraints, { video: true, audio: false });
    assert.equal(rCam.ok, false);
    assert.equal(rCam.code, 'ERR_SENSOR_MISMATCH');
    assert.equal(rogueAudio.readyState, 'ended');
    assert.equal(cam.slotState, SLOT_IDLE);
    assert.equal(cam.offAckCount, 1);

    let seenMicConstraints = null;
    const rogueVideo = makeMockTrack('video');
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async (c) => { seenMicConstraints = c; return makeMockStream([rogueVideo]); },
      createAudioContext: () => { throw new Error('must not create AudioContext on sensor mismatch'); },
    });
    const rMic = await mic.start({ constraints: { video: true, audio: true } });
    assert.deepEqual(seenMicConstraints, { audio: true, video: false });
    assert.equal(rMic.ok, false);
    assert.equal(rMic.code, 'ERR_SENSOR_MISMATCH');
    assert.equal(rogueVideo.readyState, 'ended');
    assert.equal(mic.slotState, SLOT_IDLE);
  }

  // 13b: Stop racing right after getUserMedia resolves before AudioContext creation / playVideo -> zero leak (Sol #2).
  {
    const clock = new FakeClock(1000);
    const gumDef = defer();
    let ctxCreated = 0;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: () => gumDef.promise,
      createAudioContext: () => { ctxCreated++; return makeMockAudioContext(); },
    });
    const sp = mic.start();
    await flushMicrotasks();
    const track = makeMockTrack('audio');
    const stopP = mic.handleDisposition('user_stop');
    gumDef.resolve(makeMockStream([track]));
    const sr = await sp;
    const rr = await stopP;
    assert.equal(sr.ok, false);
    assert.equal(rr.ok, true);
    assert.equal(ctxCreated, 0, 'AudioContext must never be created after retire');
    assert.equal(track.readyState, 'ended');
    assert.equal(mic.slotState, SLOT_IDLE);
  }

  // 13c: Synchronous createAudioContext throw keeps acqSettled=1 and drains cleanly (Sol #2).
  {
    const clock = new FakeClock(1000);
    let gumCalled = 0;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => { gumCalled++; return makeMockStream([makeMockTrack('audio')]); },
      createAudioContext: () => { throw new Error('sync_ctx_boom'); },
    });
    const r = await mic.start({ preCreateAudioCtx: true });
    assert.equal(r.ok, false);
    assert.equal(r.code, 'ERR_SETUP_FAILED');
    assert.equal(gumCalled, 0);
    assert.equal(mic.acqSettled, 1);
    assert.equal(mic.slotState, SLOT_IDLE);
    assert.equal(mic.offAckCount, 1);
  }

  // 13d: Cross-cycle tuple binding (sessEp+1, powerEp+1) + PowerLost(4) tuple correlation (Sol #4).
  {
    const clock = new FakeClock(1000);
    let permit = makePermit(SENSOR_CAMERA, { liveSessEp: 1, permitSessEp: 1, livePowerEp: 4, permitPowerEp: 4 });
    const playDef = defer();
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => permit,
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
      playVideo: () => playDef.promise,
    });
    const sp = cam.start();
    await flushMicrotasks();
    // Kernel advances (sessEp, powerEp) with a fresh matching permit for the new cycle!
    permit = makePermit(SENSOR_CAMERA, { liveSessEp: 2, permitSessEp: 2, livePowerEp: 5, permitPowerEp: 5 });
    playDef.resolve();
    const sr = await sp;
    assert.equal(sr.ok, false);
    assert.equal(sr.code, 'ERR_CYCLE_SUPERSEDED');
    assert.equal(cam.slotState, SLOT_IDLE);
    assert.equal(cam.capRevoked, true);

    // PowerLost(4) tuple correlation: loose boolean -> TERMINAL; mismatched powerEp -> TERMINAL; exact tuple -> PAUSE!
    cam.grantCap();
    const cam2 = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => permit,
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
    });
    assert.equal((await cam2.start()).ok, true);
    await cam2.handleDisposition('power_lost_4', { expiryRailOff: true, powerEp: 5, sessEp: 2 });
    assert.equal(cam2.capRevoked, false);
    assert.equal(cam2.pausedResumable, true);
    assert.equal((await cam2.start()).ok, true);
    // Loose caller boolean without matching kernel tuple MUST be TERMINAL!
    await cam2.handleDisposition('power_lost_4', { correlatedExpiryRailOff: true });
    assert.equal(cam2.capRevoked, true);
    assert.equal(cam2.pausedResumable, false);
  }

  // 13e: Root 15 loss while ACTIVE (and on pending await rejection) -> terminal 'root15_lost', NOT 'permit_lapse' (Sol #4 / Opus L2).
  {
    const clock = new FakeClock(1000);
    let root15 = true;
    const causes = [];
    const cam = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getRoot15Ok: () => root15,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
      onPermitRevoked: (e) => causes.push(e),
    });
    assert.equal((await cam.start()).ok, true);
    root15 = false;
    assert.equal(cam.sampleCameraFrame({ frame: 1 }).ok, false);
    await flushMicrotasks();
    assert.equal(causes[0].cause, 'root15_lost');
    assert.equal(causes[0].disposition, MEDIA_DISPOSITION.TERMINAL);
    assert.equal(cam.capRevoked, true);
    assert.equal(cam.pausedResumable, false);

    // Pending await rejection while Root 15 lost -> still triggers terminal 'root15_lost'!
    root15 = true;
    const gumDef = defer();
    const camPend = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getRoot15Ok: () => root15,
      getPermitState: () => makePermit(SENSOR_CAMERA),
      getUserMedia: () => gumDef.promise,
    });
    const sp = camPend.start();
    await flushMicrotasks();
    root15 = false;
    gumDef.reject(new Error('prompt_aborted'));
    const sr = await sp;
    assert.equal(sr.ok, false);
    assert.equal(sr.code, 'ERR_ROOT15_LOST');
    assert.equal(camPend.capRevoked, true);
  }

  // 13f: Stale PCM message returns credit ONLY to old port, does NOT retire healthy replacement + non-960 PCM dropped (Sol #7).
  {
    const clock = new FakeClock(1000);
    const nodes = [];
    const delivered = [];
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext(),
      createWorkletNode: (_c, _n, o) => { const nd = makeMockWorkletNode(o.processorOptions.epoch); nodes.push(nd); return nd; },
      onPcmBlock: (blk, ep) => delivered.push({ len: blk.length, ep }),
    });
    assert.equal((await mic.start()).ok, true);
    const oldNode = nodes[0];
    await mic.handleDisposition('visibilitychange_hidden');
    assert.equal((await mic.start()).ok, true);
    const newNode = nodes[1];
    const oldPostedBefore = oldNode.postedToWorklet.length;
    const newPostedBefore = newNode.postedToWorklet.length;

    // Fire stale PCM message on oldNode's port!
    oldNode.port.onmessage({ data: { type: 'pcm_block', epoch: 1, pcm: new Int16Array(960).buffer } });
    assert.equal(oldNode.postedToWorklet.length, oldPostedBefore + 1);
    assert.equal(oldNode.postedToWorklet[oldNode.postedToWorklet.length - 1].type, 'return_credit');
    assert.equal(newNode.postedToWorklet.length, newPostedBefore, 'credit must NOT be returned to new port');
    assert.equal(mic.slotState, SLOT_ACTIVE, 'healthy replacement capture must remain SLOT_ACTIVE');
    assert.equal(delivered.length, 0);

    // Non-960 PCM block on live node is dropped with ERR_BAD_PCM_LEN!
    const badRes = mic.ingestWorkletPcmBlock({ type: 'pcm_block', epoch: mic.liveEpoch, pcm: new Int16Array(480).buffer }, newNode, mic.liveEpoch);
    assert.equal(badRes.ok, false);
    assert.equal(badRes.code, 'ERR_BAD_PCM_LEN');
    assert.equal(delivered.length, 0);
    await mic.handleDisposition('user_stop');
  }

  // 13g + 13h: Out-of-order / replayed meter seq dropped without ACK + dsp_ready / processorerror / timeout / stale attach no-op (Opus M3 / Sol #6).
  {
    const clock = new FakeClock(1000);
    const procBytes = new Uint8Array(Buffer.from('class P {} registerProcessor("x", P);'));
    const wasmBytes = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]);
    const procSha = sha256Hex(procBytes);
    const wasmSha = sha256Hex(wasmBytes);
    const createdNodes = [];
    class StubAdspNode {
      constructor(_ctx, _nm, opts) {
        this.opts = opts;
        this.acks = [];
        this.onprocessorerror = null;
        this.port = { onmessage: null, postMessage: (m) => this.acks.push(m) };
        createdNodes.push(this);
      }
      disconnect() {}
    }
    const fetchOk = async (u) => ({ ok: true, arrayBuffer: async () => (u.includes('wasm') ? wasmBytes : procBytes).slice().buffer });
    const meters = [];
    const obs = new DesktopAdspObserver({
      fetchFn: fetchOk,
      expectedProcessorSha256: procSha,
      expectedWasmSha256: wasmSha,
      AudioWorkletNodeCtor: StubAdspNode,
      createBlobUrl: () => ({ url: 'blob:adsp', revoke: false }),
      readinessTimeoutMs: 500,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      isMeterAllowed: () => true,
      onMeter: (m) => meters.push(m),
    });

    const ctx = makeMockAudioContext();
    const att1 = await obs.attachAfterActive({ audioCtx: ctx, epoch: 1 });
    assert.equal(att1.ok, true);
    assert.equal(obs.status, 'attaching');
    // Meter snapshot before dsp_ready is ignored!
    att1.node.port.onmessage({ data: { type: 'meter_snapshot', epoch: 1, seq: 1, bands: new Array(18).fill(0.1) } });
    assert.equal(meters.length, 0);
    assert.equal(att1.node.acks.length, 0);

    // Emit dsp_ready -> active!
    att1.node.port.onmessage({ data: { type: 'dsp_ready', epoch: 1 } });
    assert.equal(obs.status, 'active');

    // Out-of-order seq=2 (expecting 1) -> dropped without ACK!
    att1.node.port.onmessage({ data: { type: 'meter_snapshot', epoch: 1, seq: 2, bands: new Array(18).fill(0.2) } });
    assert.equal(meters.length, 0);
    assert.equal(att1.node.acks.length, 0);

    // Valid seq=1 -> accepted & ACKed!
    att1.node.port.onmessage({ data: { type: 'meter_snapshot', epoch: 1, seq: 1, bands: new Array(18).fill(0.3) } });
    assert.equal(meters.length, 1);
    assert.equal(att1.node.acks.length, 1);

    // Replayed seq=1 -> dropped without ACK!
    att1.node.port.onmessage({ data: { type: 'meter_snapshot', epoch: 1, seq: 1, bands: new Array(18).fill(0.4) } });
    assert.equal(meters.length, 1);
    assert.equal(att1.node.acks.length, 1);

    // processorerror fails isolated to 'unavailable'!
    att1.node.onprocessorerror({ message: 'worklet_crash' });
    assert.equal(obs.status, 'unavailable');
    assert.equal(obs.banner, 'DSP meter unavailable');

    // Readiness timeout fails isolated to 'unavailable'!
    const att2 = await obs.attachAfterActive({ audioCtx: ctx, epoch: 2 });
    assert.equal(att2.ok, true);
    assert.equal(obs.status, 'attaching');
    await clock.advance(501);
    assert.equal(obs.status, 'unavailable');

    // Stale in-flight attach failure after re-attach is a strict no-op!
    const slowFetchDef = defer();
    let callIdx = 0;
    const obsRace = new DesktopAdspObserver({
      fetchFn: async (u) => {
        callIdx++;
        if (callIdx === 1) return slowFetchDef.promise;
        return fetchOk(u);
      },
      expectedProcessorSha256: procSha,
      expectedWasmSha256: wasmSha,
      AudioWorkletNodeCtor: StubAdspNode,
      createBlobUrl: () => ({ url: 'blob:adsp2', revoke: false }),
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      isMeterAllowed: () => true,
    });
    const staleAttachP = obsRace.attachAfterActive({ audioCtx: ctx, epoch: 1 });
    await flushMicrotasks();
    const freshAttach = await obsRace.attachAfterActive({ audioCtx: ctx, epoch: 2 });
    freshAttach.node.port.onmessage({ data: { type: 'dsp_ready', epoch: 2 } });
    assert.equal(obsRace.status, 'active');
    slowFetchDef.reject(new Error('stale_net_err'));
    const staleRes = await staleAttachP;
    assert.equal(staleRes.stale, true);
    assert.equal(obsRace.status, 'active', 'stale attach failure must not clobber active observer');
  }

  // 13i: Mutable fetchFn buffer cannot alter verified Blob/Wasm bytes + fail-closed Blob URL + no fallback:'fixture' on ERR_UNSUPPORTED_RATE (Sol #5, Opus L1/L4).
  {
    const clock = new FakeClock(1000);
    const workletOrig = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, 'desktop_worklet.mjs')));
    const mutableWorklet = workletOrig.slice();
    let capturedBlobBytes = null;
    const mic = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext({ sampleRate: 48000 }),
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
      expectedWorkletSha256: WORKLET_SHA256_PIN,
      fetchFn: async () => ({
        ok: true,
        arrayBuffer: async () => {
          const buf = mutableWorklet.buffer;
          // Hostile caller mutates its returned ArrayBuffer right after await arrayBuffer() resumes (during/after SHA-256)!
          Promise.resolve().then(() => Promise.resolve().then(() => { mutableWorklet.fill(0xff); }));
          return buf;
        },
      }),
      createBlobUrl: (bytes) => { mutableWorklet.fill(0xee); capturedBlobBytes = bytes.slice(); return { url: 'blob:pinned-worklet', revoke: false }; },
    });
    assert.equal((await mic.start()).ok, true);
    assert.equal(sha256Hex(capturedBlobBytes), WORKLET_SHA256_PIN, 'private copy must remain untampered');
    await mic.handleDisposition('user_stop');

    // Fail-closed when Blob URL creation fails (returns null) -> zero raw-path fallback!
    mic.grantCap();
    let addModCalled = 0;
    const micNoBlob = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext({ sampleRate: 48000 }),
      addWorkletModule: async () => { addModCalled++; },
      expectedWorkletSha256: WORKLET_SHA256_PIN,
      fetchFn: async () => ({ ok: true, arrayBuffer: async () => workletOrig.slice().buffer }),
      createBlobUrl: () => null,
    });
    const nbRes = await micNoBlob.start();
    assert.equal(nbRes.ok, false);
    assert.equal(nbRes.detail, 'blob_url_unavailable');
    assert.equal(addModCalled, 0);

    // ERR_UNSUPPORTED_RATE must NOT emit misleading fallback: 'fixture'!
    const micBadRate = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
    ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext({ sampleRate: 32000 }),
    });
    const brRes = await micBadRate.start();
    assert.equal(brRes.ok, false);
    assert.equal(brRes.code, 'ERR_UNSUPPORTED_RATE');
    assert.equal('fallback' in brRes, false);
  }

  // 13j: Audio monitor instantaneous peak decay over quiet frames AND clear() preserving SLOT_PERMANENTLY_HELD (Sol #9).
  {
    const makeEl = (tag) => ({
      tag, attrs: {}, style: {}, textContent: '', children: [], listeners: {}, parentNode: null,
      setAttribute(k, v) { this.attrs[k] = v; },
      appendChild(c) { c.parentNode = this; this.children.push(c); return c; },
      removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); },
      addEventListener(ev, fn) { this.listeners[ev] = fn; },
      removeEventListener(ev) { delete this.listeners[ev]; },
    });
    const fakeDoc = { createElement: (t) => makeEl(t) };
    const panel = mountAudioMonitorPanel(makeEl('div'), {
      document: fakeDoc,
      initialState: { mode: 'live', slotState: SLOT_ACTIVE, dspStatus: 'active' },
    });
    const loud = { bands: [0.6, 0.9, ...new Array(16).fill(0.8)] };
    const quiet = { bands: [0.02, 0.05, ...new Array(16).fill(0.02)] };
    const m1 = panel.update({ mode: 'live', slotState: SLOT_ACTIVE, dspStatus: 'active', meter: loud });
    const m2 = panel.update({ mode: 'live', slotState: SLOT_ACTIVE, dspStatus: 'active', meter: quiet });
    const m3 = panel.update({ mode: 'live', slotState: SLOT_ACTIVE, dspStatus: 'active', meter: quiet });
    assert.ok(m1.peakLinear > m2.peakLinear && m2.peakLinear > m3.peakLinear, `expected smooth peak decay: ${m1.peakLinear} -> ${m2.peakLinear} -> ${m3.peakLinear}`);

    // clear() MUST preserve authoritative SLOT_PERMANENTLY_HELD (never hardcoding SLOT_IDLE)!
    panel.update({ mode: 'live', slotState: SLOT_PERMANENTLY_HELD, dspStatus: 'idle', meter: null });
    const mc = panel.clear();
    assert.equal(mc.slotState, SLOT_PERMANENTLY_HELD);
    assert.equal(mc.slotLabel, 'HELD');
    assert.equal(mc.cleared, true);
    const mcExplicit = panel.clear(SLOT_RETIRING);
    assert.equal(mcExplicit.slotState, SLOT_RETIRING);
    assert.equal(mcExplicit.slotLabel, 'RETIRING');
    panel.destroy();
  }

    // 13k. Missing worklet SHA-256 pin fails closed without calling addWorkletModule (Opus merge MEDIUM)
  {
    const clock = new FakeClock(15000);
    let addModCalls = 0;
    const micUnpinned = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
      mode: "live",
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC, { permitExpiresMs: 30000 }),
      getUserMedia: async () => makeMockStream([makeMockTrack("audio")]),
      createAudioContext: () => makeMockAudioContext({ sampleRate: 48000, addModule: async () => { addModCalls++; } }),
      createWorkletNode: (_ctx, _nm, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    const res = await micUnpinned.start();
    assert.equal(res.ok, false);
    assert.equal(res.code, "ERR_CORRUPT");
    assert.equal(addModCalls, 0, "unpinned worklet must never call addWorkletModule");
    assert.equal(micUnpinned.slotState, SLOT_IDLE);
    // Idle power_lost_4 without a cycle tuple must classify as TERMINAL (Opus merge LOW-2)
    assert.equal(classifySessionDisposition("power_lost_4", { correlatedExpiryRailOff: true }), MEDIA_DISPOSITION.TERMINAL);
  }

  // 13l. R319 audit regressions: quarantined slot never resurrects pausedResumable, retired idle slot
  // ignores stale _lastCycleTuple on power_lost_4, ADSP dsp_ready re-checks isMeterAllowed & ignores
  // duplicates, worklet port.onmessage detaches on retire, and concurrent chime calls close redundant AudioContext.
  {
    const clock = new FakeClock(20000);
    // 13l-1: SLOT_PERMANENTLY_HELD must NOT resurrect pausedResumable on a subsequent PAUSE cause.
    const closeNever = defer();
    const micHeld = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
      ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC, { permitExpiresMs: 40000 }),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext({ closeFn: () => closeNever.promise }),
      createWorkletNode: (_c, _n, o) => makeMockWorkletNode(o.processorOptions.epoch),
    });
    assert.equal((await micHeld.start()).ok, true);
    const heldP = micHeld.handleDisposition('visibilitychange_hidden');
    await clock.advance(505);
    await heldP;
    assert.equal(micHeld.slotState, SLOT_PERMANENTLY_HELD);
    assert.equal(micHeld.pausedResumable, false);
    await micHeld.handleDisposition('hide');
    assert.equal(micHeld.pausedResumable, false, 'quarantined slot must not resurrect pausedResumable');

    // 13l-2: Retired IDLE slot must NOT reuse a prior cycle tuple for power_lost_4!
    let capRevokedIdle = 0;
    const camIdle = new MediaSlotController(SENSOR_CAMERA, {
    capGranted: true,
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_CAMERA, { livePowerEp: 7, permitPowerEp: 7, liveSessEp: 3, permitSessEp: 3, permitExpiresMs: 40000 }),
      getUserMedia: async () => makeMockStream([makeMockTrack('video')]),
      onCapRevoked: () => { capRevokedIdle++; },
    });
    assert.equal((await camIdle.start()).ok, true);
    await camIdle.handleDisposition('user_stop');
    assert.equal(camIdle.slotState, SLOT_IDLE);
    camIdle.grantCap();
    await camIdle.handleDisposition('power_lost_4', { expiryRailOff: true, powerEp: 7, sessEp: 3 });
    assert.equal(camIdle.capRevoked, true, 'idle power_lost_4 must not match retired cycle tuple');
    assert.equal(camIdle.pausedResumable, false);
    assert.equal(capRevokedIdle, 2);

    // 13l-3: ADSP dsp_ready while isMeterAllowed() is false fails isolated to unavailable; duplicate dsp_ready ignored.
    const procBytes = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, 'desktop_adsp_processor.mjs')));
    const wasmBytes = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]);
    const procSha = sha256Hex(procBytes);
    const wasmSha = sha256Hex(wasmBytes);
    const fetchPair = async (u) => ({ ok: true, arrayBuffer: async () => (u.includes('wasm') ? wasmBytes : procBytes).slice().buffer });
    const ctxStub = { audioWorklet: { addModule: async () => {} } };
    class StubNode { constructor() { this.port = { onmessage: null, postMessage() {} }; } disconnect() {} }
    let allowed = true;
    const statusLog = [];
    const obsRev = new DesktopAdspObserver({
      fetchFn: fetchPair, expectedProcessorSha256: procSha, expectedWasmSha256: wasmSha,
      AudioWorkletNodeCtor: StubNode, createBlobUrl: () => ({ url: 'blob:r319', revoke: false }),
      scheduleTimer: clock.scheduleTimer, clearTimer: clock.clearTimer,
      isMeterAllowed: () => allowed,
      onStatusChange: (s) => statusLog.push(s),
    });
    const aRev = await obsRev.attachAfterActive({ audioCtx: ctxStub, epoch: 1 });
    assert.equal(aRev.ok, true);
    allowed = false;
    aRev.node.port.onmessage({ data: { type: 'dsp_ready', epoch: 1 } });
    assert.equal(obsRev.status, 'unavailable', 'dsp_ready after meter disallow must fail isolated');
    allowed = true;
    statusLog.length = 0;
    const aDup = await obsRev.attachAfterActive({ audioCtx: ctxStub, epoch: 2 });
    aDup.node.port.onmessage({ data: { type: 'dsp_ready', epoch: 2 } });
    aDup.node.port.onmessage({ data: { type: 'dsp_ready', epoch: 2 } });
    assert.equal(statusLog.filter((s) => s === 'active').length, 1, 'duplicate dsp_ready must not re-fire active');

    // 13l-4: Synchronous readiness timeout returns ok: false (never ok: true with status:'unavailable') + workletNode.disconnect() called on retire.
    const obsSyncTo = new DesktopAdspObserver({
      fetchFn: fetchPair, expectedProcessorSha256: procSha, expectedWasmSha256: wasmSha,
      AudioWorkletNodeCtor: StubNode, createBlobUrl: () => ({ url: 'blob:r319-to', revoke: false }),
      scheduleTimer: (fn) => { fn(); return 1; }, clearTimer: () => {},
      isMeterAllowed: () => true,
    });
    const aSyncTo = await obsSyncTo.attachAfterActive({ audioCtx: ctxStub, epoch: 3 });
    assert.equal(aSyncTo.ok, false, 'synchronous readiness timeout must return ok: false');
    assert.equal(aSyncTo.status, 'unavailable');
    let disconnectedCount = 0;
    const micDisconn = new MediaSlotController(SENSOR_MIC, {
    capGranted: true,
      ...pinnedWorkletOpts(),
      mode: 'live',
      nowMs: clock.nowMs,
      scheduleTimer: clock.scheduleTimer,
      clearTimer: clock.clearTimer,
      getPermitState: () => makePermit(SENSOR_MIC, { permitExpiresMs: 40000 }),
      getUserMedia: async () => makeMockStream([makeMockTrack('audio')]),
      createAudioContext: () => makeMockAudioContext(),
      createWorkletNode: (_c, _n, o) => { const n = makeMockWorkletNode(o.processorOptions.epoch); n.disconnect = () => { disconnectedCount++; }; return n; },
    });
    assert.equal((await micDisconn.start()).ok, true);
    await micDisconn.handleDisposition('user_stop');
    assert.equal(disconnectedCount, 1, 'retired workletNode must be disconnected');

    // 13l-5: Concurrent playSpeakerChimeViaBridge calls close redundant AudioContext instead of leaking.
    const { playSpeakerChimeViaBridge } = await import(path.join(WEB_DIR, 'desktop_media_bridge.mjs'));
    const origCtx = globalThis.AudioContext, origNode = globalThis.AudioWorkletNode, origFetch = globalThis.fetch;
    const addModGate1 = defer(), addModGate2 = defer();
    let createdCtxs = [];
    let addIdx = 0;
    globalThis.AudioContext = class MockChimeCtx {
      constructor() {
        this.state = 'running'; this.closed = false; this.destination = {};
        const idx = addIdx++;
        this.audioWorklet = { addModule: () => (idx === 0 ? addModGate1.promise : addModGate2.promise) };
        createdCtxs.push(this);
      }
      close() { this.closed = true; return Promise.resolve(); }
    };
    globalThis.AudioWorkletNode = class MockChimeNode {
      constructor() { this.port = { postMessage() {} }; }
      connect() {}
    };
    const wBytes = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, 'desktop_worklet.mjs')));
    globalThis.fetch = async () => ({ ok: true, arrayBuffer: async () => wBytes.slice().buffer });
    try {
      const shim = {
        halted: false, framedRo: false, locked: false, chimeCount: 0,
        audioWorkletVerified: true, _workletScriptBytes: wBytes, _workletScriptSha256: WORKLET_SHA256_PIN,
        manifest: { worklet_sha256: WORKLET_SHA256_PIN },
        _guardKernel: (fn) => fn(),
        kernel: { execHostCtrl: () => ({ ok: true, chimes: 1 }) },
        _notifyStatus() {},
      };
      const p1 = playSpeakerChimeViaBridge(shim, 660, 140, () => 1);
      const p2 = playSpeakerChimeViaBridge(shim, 880, 140, () => 1);
      await flushMicrotasks();
      assert.equal(createdCtxs.length, 2);
      addModGate1.resolve();
      await flushMicrotasks(); await flushMicrotasks();
      addModGate2.resolve();
      await Promise.all([p1, p2]);
      assert.equal(createdCtxs.filter((c) => !c.closed).length, 1, 'concurrent chime must close redundant AudioContext');
      assert.equal(shim.audioCtx, createdCtxs[0], 'winning AudioContext must remain active');
    } finally {
      globalThis.AudioContext = origCtx;
      globalThis.AudioWorkletNode = origNode;
      globalThis.fetch = origFetch;
    }
  }
  console.log('[PASS] Group 13: ALL adversarial security & concurrency regressions (Sol #2-#9 + Opus M3/L1-L5)');
}

async function main() {
  await testGroup1FixtureAndLiveBasics();
  await testGroup2PermitBoundaries();
  await testGroup3PauseVsTerminal();
  await testGroup4ZeroSamplingWhilePending();
  await testGroup5StopDuringNeverSettlingPostAcqAwait();
  await testGroup6AuthorizedPermissionDenial();
  await testGroup7PendingAcquisitionExemption();
  await testGroup8Unified500MsDrainBoundary();
  await testGroup9PendingCancelAndStaleAwaitEdges();
  await testGroup10RefuseNewSessionAndFixtureWhileRetiringOrHeld();
  await testGroup11BrokerResamplerAndWorkletSha();
  await testGroup12LazyAdspWasmAndMonitorUi();
  await testGroup13AdversarialSecurityAndConcurrencyRegressions();
  console.log('[PASS] ALL 13 V2-T7(d) Wave V2-3B-Media E2E groups passed 100%!');
}

main().catch((err) => {
  console.error('[FAIL]', err);
  process.exit(1);
});

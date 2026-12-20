// tests/web/desktop_media_v2_shim.mjs -- Thin Node V8 Wasm32/AudioWorklet/DOM runtime shim for tests/web/desktop_media_v2_e2e.aln.
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  SLOT_IDLE, SLOT_PENDING, SLOT_ACTIVE, SLOT_RETIRING, SLOT_PERMANENTLY_HELD,
  SENSOR_CAMERA, SENSOR_MIC, SENSOR_OFF_ACK_MS, MEDIA_CAPTURE_MODES, MEDIA_DISPOSITION,
  v2PermitValid, osUiV2HwMediaAcquireOk, osUiV2HwMediaPendingOk, osUiV2HwMediaActiveOk,
  classifySessionDisposition, BrokerResampler441To48, DesktopAdspObserver, MediaSlotController,
  playSpeakerChimeViaBridge,
} from "../../examples/alien_os/desktop/web/desktop_media_bridge.mjs";
import { WorkletCreditController, UI_PCM_WORKLET_CREDITS } from "../../examples/alien_os/desktop/web/desktop_worklet.mjs";
import { DesktopAdspMeterController } from "../../examples/alien_os/desktop/web/desktop_adsp_processor.mjs";
import {
  ADSP_BAND_FREQS_HZ, linearToDb, classifyVadKind, computeAudioMonitorModel, mountAudioMonitorPanel,
} from "../../examples/alien_os/desktop/web/desktop_audio_monitor_ui.mjs";

const [, , workletShaPin = "", wasmPath = "", wasmSha = "", procSha = ""] = process.argv;
const WEB_DIR = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../examples/alien_os/desktop/web");
const WORKLET_BYTES = fs.readFileSync(path.join(WEB_DIR, "desktop_worklet.mjs"));
const sha256Hex = (buf) => crypto.createHash("sha256").update(buf).digest("hex");
const toAb = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);
const pinOpts = () => ({
  expectedWorkletSha256: workletShaPin,
  fetchFn: async () => ({ ok: true, arrayBuffer: async () => toAb(WORKLET_BYTES) }),
  createBlobUrl: () => ({ url: "blob:pinned-worklet", revoke: false }),
});
const defer = () => { let resolve, reject; const promise = new Promise((r, j) => { resolve = r; reject = j; }); return { promise, resolve, reject }; };
const flush = async (n = 8) => { for (let i = 0; i < n; i++) await Promise.resolve(); };

class FakeClock {
  constructor(t = 1000) { this.t = t; this._id = 1; this._ts = new Map(); }
  nowMs = () => this.t;
  scheduleTimer = (fn, d) => { const id = this._id++; this._ts.set(id, { at: this.t + Math.max(0, d), fn }); return id; };
  clearTimer = (id) => { this._ts.delete(id); };
  async advance(ms) {
    const tgt = this.t + ms;
    while (true) {
      let nid = null, nat = Infinity;
      for (const [id, r] of this._ts) if (r.at <= tgt && r.at < nat) { nat = r.at; nid = id; }
      if (nid === null) break;
      const r = this._ts.get(nid); this._ts.delete(nid); this.t = r.at; r.fn(); await flush();
    }
    this.t = tgt; await flush();
  }
}

const mkPermit = (s, o = {}) => ({
  unlocked: 1, framedRo: 0, quarantined: 0, permitSeqlockOk: 1, permitValid: 1,
  permitBoot: 7, liveBoot: 7, permitSensor: s, permitSess: 11, liveSess: 11,
  permitSessEp: 1, liveSessEp: 1, permitDispEp: 2, liveDispEp: 2, permitRevGen: 3, liveRevGen: 3,
  permitPowerEp: 4, livePowerEp: 4, permitExpiresMs: 10000, viewQualified: 1, ...o,
});
const mkTrack = (kind = "audio", o = {}) => {
  const tr = { kind, readyState: "live", stoppedCount: 0, onended: null,
    stop() { tr.stoppedCount++; if (!o.refuseEnd) tr.readyState = "ended"; },
    simulateBrowserEnded() { tr.readyState = "ended"; tr.onended?.(); } };
  return tr;
};
const mkStream = (ts) => ({ getTracks: () => ts.slice() });
const mkCtx = (o = {}) => {
  let closeCalled = 0, resumeCalled = 0;
  const ctx = {
    sampleRate: o.sampleRate ?? 48000, state: o.initialState ?? "running",
    audioWorklet: { addModule: o.addModule || (async () => {}) },
    createMediaStreamSource: () => ({ connected: [], connect(d) { this.connected.push(d); }, disconnect() { this.connected = []; } }),
    resume() { resumeCalled++; if (o.resumeFn) return o.resumeFn(); ctx.state = "running"; return Promise.resolve(); },
    close() { closeCalled++; if (o.closeFn) return o.closeFn(); ctx.state = "closed"; return Promise.resolve(); },
    get closeCalled() { return closeCalled; }, get resumeCalled() { return resumeCalled; },
  };
  return ctx;
};
const mkWkl = (epoch, o = {}) => {
  const ctrl = new WorkletCreditController(epoch, UI_PCM_WORKLET_CREDITS), posted = [];
  const node = {
    ctrl, postedToWorklet: posted, disconnect() {},
    port: {
      onmessage: null,
      postMessage(msg) {
        posted.push(msg);
        if (msg.type === "return_credit") {
          ctrl.releaseCredit(msg.epoch);
          if (ctrl.retiring && !ctrl.retiredAcked && ctrl.inFlight === 0 && !o.suppressRetireAck) {
            const ack = ctrl.completeWorkletRetire();
            queueMicrotask(() => node.port.onmessage?.({ data: ack }));
          }
        } else if (msg.type === "retire") {
          ctrl.beginRetire();
          if (o.onRetire) o.onRetire(node, ctrl);
          else if (!o.suppressRetireAck && ctrl.inFlight === 0) {
            const ack = ctrl.completeWorkletRetire();
            queueMicrotask(() => node.port.onmessage?.({ data: ack }));
          }
        }
      },
    },
    emitPcmBlock(i16) {
      if (!ctrl.tryConsumeCredit()) return false;
      node.port.onmessage?.({ data: { type: "pcm_block", epoch, pcm: i16.buffer.slice(0) } });
      return true;
    },
  };
  return node;
};
const mkEl = (tag) => ({
  tag, attrs: {}, style: {}, textContent: "", children: [], listeners: {}, parentNode: null,
  setAttribute(k, v) { this.attrs[k] = v; },
  appendChild(c) { c.parentNode = this; this.children.push(c); return c; },
  removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) this.children.splice(i, 1); },
  addEventListener(e, f) { this.listeners[e] = f; }, removeEventListener(e) { delete this.listeners[e]; },
});
const clockOpts = (c) => ({ nowMs: c.nowMs, scheduleTimer: c.scheduleTimer, clearTimer: c.clearTimer });

const ops = {
  async g1() {
    const def = new MediaSlotController(SENSOR_MIC, { getPermitState: () => mkPermit(SENSOR_MIC) });
    const defRes = await def.start();
    const clk = new FakeClock(1000); let gum = 0; const frames = [];
    const cam = new MediaSlotController(SENSOR_CAMERA, {
      capGranted: true, ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA),
      getUserMedia: async () => { gum++; return mkStream([mkTrack("video")]); }, onCameraFrame: (f) => frames.push(f),
    });
    const initMode = cam.mode, fStart = await cam.start(), gum0 = gum, fSt = cam.slotState;
    const fSamp = cam.sampleCameraFrame({ frame: 1 }), fl1 = frames.length, fStop = await cam.handleDisposition("user_stop");
    const fEndSt = cam.slotState, fOff1 = cam.offAckCount;
    cam.grantCap(); cam.setMode("live");
    const lStart = await cam.start(), gum1 = gum, lSt = cam.slotState, lSamp = cam.sampleCameraFrame({ frame: 2 });
    const fl2 = frames.length, lStop = await cam.handleDisposition("user_stop"), lEndSt = cam.slotState, lOff2 = cam.offAckCount;
    cam.grantCap(); const lRe = await cam.start({ mode: "live" }), gum2 = gum;
    await cam.handleDisposition("user_stop"); const lOff3 = cam.offAckCount;
    const pcm = []; let ln = null;
    const mic = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 48000 }),
      createWorkletNode: (_c, _n, o) => { ln = mkWkl(o.processorOptions.epoch); return ln; }, onPcmBlock: (b) => pcm.push(b),
    });
    const mStart = await mic.start(), mSt = mic.slotState, emitted = ln.emitPcmBlock(new Int16Array(960));
    const mStop = await mic.handleDisposition("user_stop");
    return {
      consts: { cam: SENSOR_CAMERA, mic: SENSOR_MIC, offMs: SENSOR_OFF_ACK_MS, modes: MEDIA_CAPTURE_MODES, idle: SLOT_IDLE, pending: SLOT_PENDING, active: SLOT_ACTIVE, retiring: SLOT_RETIRING, held: SLOT_PERMANENTLY_HELD, disp: MEDIA_DISPOSITION },
      defCap: def.capGranted, defOk: defRes.ok, defCode: defRes.code, defSt: def.slotState,
      initMode, fStartOk: fStart.ok, gum0, fSt, fSampOk: fSamp.ok, fl1, fStopOk: fStop.ok, fEndSt, fOff1,
      lStartOk: lStart.ok, gum1, lSt, lSampOk: lSamp.ok, fl2, lStopOk: lStop.ok, lEndSt, lOff2, lReOk: lRe.ok, gum2, lOff3,
      mStartOk: mStart.ok, mSt, emitted, pcmLen: pcm.length, mStopOk: mStop.ok, mEndSt: mic.slotState, mOff: mic.offAckCount,
    };
  },

  async g2(cfg) {
    const base = { ...mkPermit(SENSOR_CAMERA), slotState: SLOT_IDLE, nowMs: 9999, permitExpiresMs: 10000, reqSensor: SENSOR_CAMERA };
    const badRes = cfg.badCases.map((b) => ({
      acq: osUiV2HwMediaAcquireOk({ ...base, ...b }),
      act: osUiV2HwMediaActiveOk({ ...base, slotState: SLOT_ACTIVE, reqEpoch: 1, liveEpoch: 1, ...b }),
    }));
    const clk = new FakeClock(1000), permit = mkPermit(SENSOR_CAMERA, { permitExpiresMs: 2000 }), disps = [];
    const cam = new MediaSlotController(SENSOR_CAMERA, {
      capGranted: true, mode: "live", ...clockOpts(clk), getRoot15Ok: () => true, getPermitState: () => permit,
      getUserMedia: async () => mkStream([mkTrack("video")]), onPermitRevoked: (e) => disps.push(e),
    });
    const stOk = (await cam.start()).ok; await clk.advance(1000);
    const sRes = cam.sampleCameraFrame({ frame: 99 }); await flush();
    return {
      v9999: v2PermitValid(base), a9999: osUiV2HwMediaAcquireOk(base),
      v10000: v2PermitValid({ ...base, nowMs: 10000 }), a10000: osUiV2HwMediaAcquireOk({ ...base, nowMs: 10000 }),
      p10000: osUiV2HwMediaPendingOk({ ...base, slotState: SLOT_PENDING, reqEpoch: 1, liveEpoch: 1, nowMs: 10000 }),
      act10000: osUiV2HwMediaActiveOk({ ...base, slotState: SLOT_ACTIVE, reqEpoch: 1, liveEpoch: 1, nowMs: 10000 }),
      badRes, stOk, sOk: sRes.ok, endSt: cam.slotState, offAck: cam.offAckCount,
      disp0: disps[0]?.disposition, pausedRes: cam.pausedResumable,
    };
  },

  async g3(cfg) {
    const pauseOut = [];
    for (const c of cfg.pauseCauses) {
      const clk = new FakeClock(1000);
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: async () => mkStream([mkTrack("video")]) });
      const s1 = (await cam.start()).ok, r = await cam.handleDisposition(c);
      const mid = { st: cam.slotState, off: cam.offAckCount, rev: cam.capRevoked, pr: cam.pausedResumable };
      const s2 = (await cam.start()).ok, st2 = cam.slotState;
      await cam.handleDisposition("user_stop");
      pauseOut.push({ c, s1, rok: r.ok, ...mid, s2, st2 });
    }
    const pl = [
      classifySessionDisposition("power_lost_4", { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 4, sessEp: 1, expiryRailOff: true, duringPendingResume: false }),
      classifySessionDisposition("power_lost_4", { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 5, sessEp: 1, expiryRailOff: true, duringPendingResume: false }),
      classifySessionDisposition("power_lost_4", { correlatedExpiryRailOff: true, duringPendingResume: false }),
      classifySessionDisposition("power_lost_4", { cycleTuple: { powerEp: 4, sessEp: 1 }, powerEp: 4, sessEp: 1, expiryRailOff: true, duringPendingResume: true }),
    ];
    const termOut = [];
    for (const c of cfg.termCauses) {
      const clk = new FakeClock(1000), tr = mkTrack("video");
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: async () => mkStream([tr]) });
      const s1 = (await cam.start()).ok;
      if (c === "track_ended") { tr.simulateBrowserEnded(); await flush(); } else await cam.handleDisposition(c);
      const retry = await cam.start();
      termOut.push({ c, s1, st: cam.slotState, rev: cam.capRevoked, pr: cam.pausedResumable, rOk: retry.ok, rCode: retry.code });
    }
    const clk = new FakeClock(1000);
    const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: async () => mkStream([mkTrack("video")]) });
    const uS1 = (await cam.start()).ok; await cam.handleDisposition("visibilitychange_hidden");
    const uPr0 = cam.pausedResumable;
    await cam.handleDisposition("power_lost_4", { correlatedExpiryRailOff: false, duringPendingResume: true });
    const uRetry = await cam.start();
    return { pauseOut, pl, termOut, uncorr: { uS1, uPr0, rev: cam.capRevoked, pr: cam.pausedResumable, code: uRetry.code } };
  },

  async g4() {
    const clk = new FakeClock(1000), gD = defer(), pD = defer(), frames = [], aOns = [];
    const cam = new MediaSlotController(SENSOR_CAMERA, {
      capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA),
      getUserMedia: () => gD.promise, playVideo: () => pD.promise, onCameraFrame: (f) => frames.push(f), onAuthOn: (e) => aOns.push(e),
    });
    const sp = cam.start(); await flush();
    const s1 = { st: cam.slotState, acq: cam.acqSettled, samp: cam.sampleCameraFrame({ frame: 1 }).ok, fl: frames.length, ao: aOns.length };
    gD.resolve(mkStream([mkTrack("video")])); await flush();
    const s2 = { st: cam.slotState, acq: cam.acqSettled, samp: cam.sampleCameraFrame({ frame: 2 }).ok, fl: frames.length };
    pD.resolve(); const res = await sp;
    const s3 = { ok: res.ok, st: cam.slotState, ao: aOns.length, samp: cam.sampleCameraFrame({ frame: 3 }).ok, fl: frames.length };
    const stop = await cam.handleDisposition("user_stop");
    return { s1, s2, s3, stopOk: stop.ok, endSt: cam.slotState, offAck: cam.offAckCount };
  },

  async g5() {
    const rows = [];
    for (const which of ["resume", "addModule"]) {
      for (const stallClose of [false, true]) {
        const clk = new FakeClock(1000), never = new Promise(() => {}), cD = defer();
        const ctx = mkCtx({ initialState: "suspended", resumeFn: which === "resume" ? () => never : undefined, addModule: which === "addModule" ? () => never : async () => {}, closeFn: () => cD.promise });
        const mic = new MediaSlotController(SENSOR_MIC, {
          capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
          getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => ctx,
          addWorkletModule: (c, u) => c.audioWorklet.addModule(u), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
        });
        void mic.start(); await flush();
        const pSt = mic.slotState, acq = mic.acqSettled, ep0 = mic.liveEpoch;
        await clk.advance(200); const stopP = mic.handleDisposition("user_stop"); await flush();
        const rMid = { st: mic.slotState, tds: mic.tDrainStart, ddl: mic.drainDeadlineMs, epUp: mic.liveEpoch > ep0 };
        let r;
        if (!stallClose) { await clk.advance(100); cD.resolve(); r = await stopP; }
        else { await clk.advance(505); r = await stopP; }
        rows.push({ which, stallClose, pSt, acq, rMid, rok: r.ok, endSt: mic.slotState, off: mic.offAckCount, quar: mic.quarantined });
      }
    }
    return { rows };
  },

  async g6() {
    const clk = new FakeClock(1000); let att = 0;
    const m1 = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => { att++; if (att === 1) throw new Error("NotAllowedError"); return mkStream([mkTrack("audio")]); },
      createAudioContext: () => mkCtx(), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
    });
    const r1 = await m1.start(), st1 = m1.slotState, off1 = m1.offAckCount, r2 = await m1.start(), st2 = m1.slotState;
    await m1.handleDisposition("user_stop");
    const m6b = [];
    for (const cm of ["reject", "stall"]) {
      const c2 = new FakeClock(1000), quar = [];
      const ctx = mkCtx({ closeFn: cm === "reject" ? () => Promise.reject(new Error("close_failed")) : () => new Promise(() => {}) });
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(c2), getPermitState: () => mkPermit(SENSOR_MIC),
        getUserMedia: async () => { throw new Error("NotAllowedError"); }, createAudioContext: () => ctx, onQuarantine: (q) => quar.push(q),
      });
      const sp = mic.start({ preCreateAudioCtx: true });
      let midSt = -1, midOff = -1;
      if (cm === "stall") { await flush(); midSt = mic.slotState; midOff = mic.offAckCount; await c2.advance(505); }
      const r = await sp, retry = await mic.start({ mode: "fixture" });
      m6b.push({ cm, midSt, midOff, rok: r.ok, st: mic.slotState, off: mic.offAckCount, quar: mic.quarantined, ind: mic.indicatorHeld, qLen: quar.length, retOk: retry.ok, retCode: retry.code });
    }
    return { g6a: { r1Ok: r1.ok, st1, off1, r2Ok: r2.ok, st2 }, m6b };
  },

  async g7() {
    const rows = [];
    for (const [pre, exc] of [[false, false], [true, false], [true, true]]) {
      const clk = new FakeClock(1000), gD = defer(), cD = defer(), tr = mkTrack("audio");
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
        getUserMedia: () => gD.promise, createAudioContext: () => mkCtx({ closeFn: () => cD.promise }),
      });
      void mic.start({ preCreateAudioCtx: pre }); await flush();
      const s0 = { st: mic.slotState, acq: mic.acqSettled };
      await clk.advance(100); const stopP = mic.handleDisposition("user_stop"); await flush();
      const s1 = { st: mic.slotState, ind: mic.indicatorHeld };
      await clk.advance(750); const s2 = { st: mic.slotState, quar: mic.quarantined };
      gD.resolve(mkStream([tr])); await flush();
      const s3 = { tr: tr.readyState, tds: mic.tDrainStart, ddl: mic.drainDeadlineMs };
      let r, lateSt = -1, lateOff = -1;
      if (!pre) { r = await stopP; }
      else if (!exc) { await clk.advance(400); cD.resolve(); r = await stopP; }
      else { await clk.advance(505); r = await stopP; const endBeforeLate = { st: mic.slotState, off: mic.offAckCount }; cD.resolve(); await flush(); lateSt = mic.slotState; lateOff = mic.offAckCount; rows.push({ pre, exc, s0, s1, s2, s3, rok: r.ok, st: endBeforeLate.st, off: endBeforeLate.off, lateSt, lateOff }); continue; }
      rows.push({ pre, exc, s0, s1, s2, s3, rok: r.ok, st: mic.slotState, off: mic.offAckCount, lateSt, lateOff });
    }
    return { rows };
  },

  async g8() {
    const okRows = [];
    for (const d of [250, 500]) {
      const clk = new FakeClock(2000), cD = defer();
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
        getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ closeFn: () => cD.promise }),
        createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
      });
      const stOk = (await mic.start()).ok, stopP = mic.handleDisposition("user_stop");
      await clk.advance(d); cD.resolve(); const r = await stopP;
      okRows.push({ d, stOk, rok: r.ok, st: mic.slotState, off: mic.offAckCount });
    }
    const clk = new FakeClock(2000), cD = defer();
    const mic = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ closeFn: () => cD.promise }),
      createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
    });
    const stOk = (await mic.start()).ok, stopP = mic.handleDisposition("user_stop");
    await clk.advance(501); const r = await stopP;
    const pre = { rok: r.ok, st: mic.slotState, off: mic.offAckCount, quar: mic.quarantined, ind: mic.indicatorHeld };
    cD.resolve(); await flush();
    return { okRows, fail: { stOk, ...pre, lateSt: mic.slotState, lateOff: mic.offAckCount } };
  },

  async g9() {
    const r9a = [];
    for (const fw of ["resume", "addModule"]) {
      const clk = new FakeClock(1000); let tries = 0;
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
        getUserMedia: async () => mkStream([mkTrack("audio")]),
        createAudioContext: () => mkCtx({ initialState: "suspended", resumeFn: fw === "resume" && tries === 0 ? () => Promise.reject(new Error("resume_fail")) : undefined, addModule: fw === "addModule" && tries === 0 ? () => Promise.reject(new Error("addmod_fail")) : async () => {} }),
        addWorkletModule: (c, u) => c.audioWorklet.addModule(u), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
      });
      const r1 = await mic.start(), st1 = mic.slotState, off1 = mic.offAckCount; tries++;
      const r2 = await mic.start(); await mic.handleDisposition("user_stop");
      r9a.push({ fw, r1Ok: r1.ok, st1, off1, r2Ok: r2.ok });
    }
    const r9b = [];
    for (const lateOk of [false, true]) {
      const clk = new FakeClock(1000), gD = defer(), tr = mkTrack("video");
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: () => gD.promise });
      const sp = cam.start(); await flush(); const rp = cam.handleDisposition("user_stop"); await flush();
      if (lateOk) gD.resolve(mkStream([tr])); else gD.reject(new Error("late_denied"));
      await sp; const sr = await rp;
      r9b.push({ lateOk, rok: sr.ok, st: cam.slotState, off: cam.offAckCount, tr: tr.readyState });
    }
    const c9c = new FakeClock(1000), mD = defer(), tr9c = mkTrack("audio"), ctx9c = mkCtx({ addModule: () => mD.promise });
    const m9c = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(c9c), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => mkStream([tr9c]), createAudioContext: () => ctx9c,
      addWorkletModule: (c, u) => c.audioWorklet.addModule(u), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
    });
    const sp9c = m9c.start(); await flush(); const rp9c = await m9c.handleDisposition("visibilitychange_hidden");
    mD.resolve(); const spRes = await sp9c;
    const c9d = new FakeClock(1000); let n9d = null;
    const m9d = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(c9d), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx(),
      createWorkletNode: (_c, _n, o) => { n9d = mkWkl(o.processorOptions.epoch); return n9d; },
    });
    const s9d = (await m9d.start()).ok, cons = n9d.ctrl.tryConsumeCredit(), inFl = n9d.ctrl.inFlight;
    const rp9d = m9d.handleDisposition("user_stop"); await flush(); const mid9d = m9d.slotState;
    m9d.ingestWorkletPcmBlock({ type: "pcm_block", epoch: 1, pcm: new Int16Array(960).buffer });
    const fin9d = await rp9d;
    return { r9a, r9b, r9c: { rpOk: rp9c.ok, tr: tr9c.readyState, cc: ctx9c.closeCalled, spCode: spRes.code, st: m9c.slotState }, r9d: { s9d, cons, inFl, mid9d, finOk: fin9d.ok, st: m9d.slotState, off: m9d.offAckCount } };
  },

  async g10() {
    const clk = new FakeClock(1000), cD = defer();
    const mic = new MediaSlotController(SENSOR_MIC, {
      capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
      getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ closeFn: () => cD.promise }),
      createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch),
    });
    const stOk = (await mic.start()).ok, stopP = mic.handleDisposition("visibilitychange_hidden"); await flush();
    const retSt = mic.slotState, retLive = (await mic.start({ mode: "live" })).code, retFix = (await mic.start({ mode: "fixture" })).code;
    await clk.advance(505); await stopP; const heldSt = mic.slotState; mic.grantCap();
    const heldLive = (await mic.start({ mode: "live" })).code, heldFix = (await mic.start({ mode: "fixture" })).code;
    return { stOk, retSt, retLive, retFix, heldSt, heldLive, heldFix };
  },

  async g11() {
    const rs = new BrokerResampler441To48(), freq = 440, amp = 20000, out = []; let inI = 0;
    for (let b = 0; b < 80; b++) {
      const blk = new Int16Array(960);
      for (let i = 0; i < 960; i++, inI++) blk[i] = Math.round(amp * Math.sin((2 * Math.PI * freq * inI) / 44100));
      for (const ob of rs.ingestBlock(blk)) out.push(ob);
    }
    const outLens = out.map((ob) => ob.length);
    const flat = new Int16Array(out.length * 960);
    for (let b = 0; b < out.length; b++) flat.set(out[b], b * 960);
    const pcmB64 = Buffer.from(flat.buffer, flat.byteOffset, flat.byteLength).toString("base64");
    rs.reset();
    const resetState = { posNum: rs.posNum, prevSample: rs.prevSample, outLen: rs.outLen };
    const firstAgain = rs.ingestBlock(Int16Array.from({ length: 960 }, (_, i) => Math.round(amp * Math.sin((2 * Math.PI * freq * i) / 44100))));
    const firstAgainB64 = firstAgain.length > 0 ? Buffer.from(firstAgain[0].buffer, firstAgain[0].byteOffset, firstAgain[0].byteLength).toString("base64") : "";
    rs.reset(); const dropped = [];
    for (let b = 0; b < 80; b++) {
      if (b === 10) continue;
      const blk = new Int16Array(960);
      for (let i = 0; i < 960; i++) blk[i] = Math.round(amp * Math.sin((2 * Math.PI * freq * (b * 960 + i)) / 44100));
      for (const ob of rs.ingestBlock(blk)) dropped.push(ob);
    }
    return { outLen: out.length, outLens, pcmB64, resetState, firstAgainLen: firstAgain.length, firstAgainB64, droppedLen: dropped.length };
  },

  async g12() {
    let meterSample = { epoch: 1, seq: 1, bands: [0.35, 0.8, 0.1, 0.12, 0.15, 0.2, 0.45, 0.85, 0.4, 0.2, 0.1, 0.08, 0.05, 0.04, 0.03, 0.02, 0.02, 0.01] };
    let wasmRes = null;
    if (wasmPath) {
      const wasmBytes = new Uint8Array(fs.readFileSync(wasmPath));
      const procBytes = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, "desktop_adsp_processor.mjs")));
      const clk = new FakeClock(1000); let permit = mkPermit(SENSOR_MIC), lastNode = null; const pcmOut = [];
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => permit,
        getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 48000 }),
        createWorkletNode: (_c, _n, o) => { lastNode = mkWkl(o.processorOptions.epoch); return lastNode; }, onPcmBlock: (b) => pcmOut.push(b),
      });
      const startOk = (await mic.start()).ok;
      const mkF = (pB, wB) => async (u) => ({ ok: true, arrayBuffer: async () => (u.includes("wasm") ? wB : pB).slice().buffer });
      const tP = procBytes.slice(); tP[10] ^= 1; const tW = wasmBytes.slice(); tW[tW.length - 1] ^= 1;
      const tampRows = [];
      for (const [lbl, pf, wf] of [["proc-tamper", tP, wasmBytes], ["wasm-tamper", procBytes, tW]]) {
        const obs = new DesktopAdspObserver({ fetchFn: mkF(pf, wf), expectedProcessorSha256: procSha, expectedWasmSha256: wasmSha, AudioWorkletNodeCtor: function Dummy() {}, createBlobUrl: () => ({ url: "blob:t", revoke: false }), isMeterAllowed: () => mic.canSampleOrIngest() });
        const r = await mic.attachLazyAdsp(obs), em = lastNode.emitPcmBlock(new Int16Array(960));
        tampRows.push({ lbl, ok: r.ok, reason: r.reason, status: obs.status, banner: obs.banner, micSt: mic.slotState, em });
      }
      let liveCtrl = null, holdAcks = false; const mEvs = [], acks = [];
      class RealStub {
        constructor(ctx, _n, opts) {
          this.epoch = opts.processorOptions.epoch;
          liveCtrl = new DesktopAdspMeterController({ epoch: this.epoch, benchExhaustive: false });
          liveCtrl.attachWasm(opts.processorOptions.wasmBytes, ctx.sampleRate);
          this.port = { onmessage: null, postMessage: (m) => { acks.push(m); if (!holdAcks) liveCtrl.onMessage(m, (x) => this.port.onmessage?.({ data: x })); } };
        }
        emitReady() { this.port.onmessage?.({ data: { type: "dsp_ready", epoch: this.epoch } }); }
        feed(f32, idx) { return liveCtrl.processQuantum(f32, null, idx, (x) => this.port.onmessage?.({ data: x })); }
        disconnect() {}
      }
      const obsOk = new DesktopAdspObserver({ fetchFn: mkF(procBytes, wasmBytes), expectedProcessorSha256: procSha, expectedWasmSha256: wasmSha, AudioWorkletNodeCtor: RealStub, createBlobUrl: () => ({ url: "blob:ok", revoke: false }), scheduleTimer: clk.scheduleTimer, clearTimer: clk.clearTimer, isMeterAllowed: () => mic.canSampleOrIngest(), onMeter: (m) => mEvs.push(m) });
      const att = await mic.attachLazyAdsp(obsOk), stBeforeReady = obsOk.status;
      att.node.emitReady(); const stAfterReady = obsOk.status;
      const tone = new Float32Array(128);
      for (let i = 0; i < 128; i++) tone[i] = 0.5 * Math.sin((2 * Math.PI * 1000 * i) / 48000);
      for (let q = 0; q < 8; q++) att.node.feed(tone, q * 128);
      const q8 = { cnt: mEvs.length, bLen: mEvs[7]?.bands?.length, rmsPos: (mEvs[7]?.bands?.[0] || 0) > 0, inFl: liveCtrl.meterInFlight };
      meterSample = mEvs[7];
      holdAcks = true; const bp = liveCtrl.postedMessages;
      for (let q = 8; q < 20; q++) att.node.feed(tone, q * 128);
      const qHold = { inFl: liveCtrl.meterInFlight, delta: liveCtrl.postedMessages - bp, drops: liveCtrl.coalescedDrops };
      holdAcks = false; liveCtrl.onMessage(acks[acks.length - 1], (x) => att.node.port.onmessage?.({ data: x }));
      const inFlFlush = liveCtrl.meterInFlight;
      permit = mkPermit(SENSOR_MIC, { permitValid: 0 });
      att.node.feed(tone, 20 * 128);
      const lastNull = mEvs[mEvs.length - 1] === null, obsNull = obsOk.lastMeter === null;
      await flush();
      wasmRes = { startOk, tampRows, pcmOutLen: pcmOut.length, attOk: att.ok, stBeforeReady, stAfterReady, q8, qHold, inFlFlush, lastNull, obsNull, endSt: mic.slotState };
    }
    const mAct = computeAudioMonitorModel({ mode: "live", slotState: SLOT_ACTIVE, dspStatus: "active", meter: meterSample });
    const fDoc = { createElement: (t) => mkEl(t) }; let toggled = "";
    const pan = mountAudioMonitorPanel(mkEl("div"), { document: fDoc, onToggleMode: (n) => { toggled = n; }, initialState: { mode: "fixture", slotState: SLOT_IDLE, dspStatus: "idle" } });
    const mUn = pan.update({ mode: "live", slotState: SLOT_ACTIVE, dspStatus: "unavailable", meter: null });
    pan.root.children[0].children[2].listeners.click();
    pan.clear(); const clrAfter = pan.getModel().cleared; pan.destroy();
    return {
      wasmRes,
      ui: {
        freqLen: ADSP_BAND_FREQS_HZ.length, f0: ADSP_BAND_FREQS_HZ[0], f15: ADSP_BAND_FREQS_HZ[15],
        db0: linearToDb(0), db1: linearToDb(1),
        vSil: classifyVadKind(0.05, new Array(16).fill(0)),
        vTon: classifyVadKind(0.8, [0, 0, 0, 0, 0, 0.9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
        vBrd: classifyVadKind(0.8, new Array(16).fill(0.3)),
        mActCleared: mAct.cleared, mActBands: mAct.bands.length, mActLbl: mAct.slotLabel,
        mUnBanner: mUn.dspBanner, mUnCleared: mUn.cleared, toggled, clrAfter,
      },
    };
  },

  async g13() {
    const out = {};
    // 13a
    {
      const clk = new FakeClock(1000); let cC = null, mC = null; const rA = mkTrack("audio"), rV = mkTrack("video");
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: async (c) => { cC = c; return mkStream([mkTrack("video"), rA]); } });
      const rCam = await cam.start({ constraints: { video: true, audio: true } });
      const mic = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: async (c) => { mC = c; return mkStream([rV]); }, createAudioContext: () => { throw new Error("no ctx"); } });
      const rMic = await mic.start({ constraints: { video: true, audio: true } });
      const canon = (o) => JSON.stringify(o && typeof o === "object" && !Array.isArray(o) ? Object.fromEntries(Object.entries(o).sort()) : o);
      out.a = { cCJson: canon(cC), rCamOk: rCam.ok, rCamCode: rCam.code, rA: rA.readyState, cSt: cam.slotState, cOff: cam.offAckCount, mCJson: canon(mC), rMicOk: rMic.ok, rMicCode: rMic.code, rV: rV.readyState, mSt: mic.slotState };
    }
    // 13b
    {
      const clk = new FakeClock(1000), gD = defer(); let cc = 0;
      const mic = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: () => gD.promise, createAudioContext: () => { cc++; return mkCtx(); } });
      const sp = mic.start(); await flush(); const tr = mkTrack("audio"), rp = mic.handleDisposition("user_stop"); gD.resolve(mkStream([tr]));
      const sr = await sp, rr = await rp;
      out.b = { srOk: sr.ok, rrOk: rr.ok, cc, tr: tr.readyState, st: mic.slotState };
    }
    // 13c
    {
      const clk = new FakeClock(1000); let gC = 0;
      const mic = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: async () => { gC++; return mkStream([mkTrack("audio")]); }, createAudioContext: () => { throw new Error("sync_ctx_boom"); } });
      const r = await mic.start({ preCreateAudioCtx: true });
      out.c = { ok: r.ok, code: r.code, gC, acq: mic.acqSettled, st: mic.slotState, off: mic.offAckCount };
    }
    // 13d
    {
      const clk = new FakeClock(1000); let p = mkPermit(SENSOR_CAMERA, { liveSessEp: 1, permitSessEp: 1, livePowerEp: 4, permitPowerEp: 4 }); const pD = defer();
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => p, getUserMedia: async () => mkStream([mkTrack("video")]), playVideo: () => pD.promise });
      const sp = cam.start(); await flush(); p = mkPermit(SENSOR_CAMERA, { liveSessEp: 2, permitSessEp: 2, livePowerEp: 5, permitPowerEp: 5 }); pD.resolve(); const sr = await sp;
      const cam2 = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => p, getUserMedia: async () => mkStream([mkTrack("video")]) });
      const s2a = (await cam2.start()).ok; await cam2.handleDisposition("power_lost_4", { expiryRailOff: true, powerEp: 5, sessEp: 2 });
      const p1 = { rev: cam2.capRevoked, pr: cam2.pausedResumable };
      const s2b = (await cam2.start()).ok; await cam2.handleDisposition("power_lost_4", { correlatedExpiryRailOff: true });
      out.d = { srOk: sr.ok, srCode: sr.code, st: cam.slotState, rev: cam.capRevoked, s2a, p1, s2b, p2: { rev: cam2.capRevoked, pr: cam2.pausedResumable } };
    }
    // 13e
    {
      const clk = new FakeClock(1000); let r15 = true; const causes = [];
      const cam = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getRoot15Ok: () => r15, getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: async () => mkStream([mkTrack("video")]), onPermitRevoked: (e) => causes.push(e) });
      const s1 = (await cam.start()).ok; r15 = false; const smp = cam.sampleCameraFrame({ frame: 1 }).ok; await flush();
      r15 = true; const gD = defer();
      const camP = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getRoot15Ok: () => r15, getPermitState: () => mkPermit(SENSOR_CAMERA), getUserMedia: () => gD.promise });
      const sp = camP.start(); await flush(); r15 = false; gD.reject(new Error("prompt_aborted")); const sr = await sp;
      out.e = { s1, smp, c0: causes[0]?.cause, d0: causes[0]?.disposition, rev: cam.capRevoked, pr: cam.pausedResumable, srOk: sr.ok, srCode: sr.code, pRev: camP.capRevoked };
    }
    // 13f
    {
      const clk = new FakeClock(1000), nodes = [], del = [];
      const mic = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx(), createWorkletNode: (_c, _n, o) => { const n = mkWkl(o.processorOptions.epoch); nodes.push(n); return n; }, onPcmBlock: (b, ep) => del.push({ len: b.length, ep }) });
      const s1 = (await mic.start()).ok; const oN = nodes[0]; await mic.handleDisposition("visibilitychange_hidden"); const s2 = (await mic.start()).ok; const nN = nodes[1];
      const oB = oN.postedToWorklet.length, nB = nN.postedToWorklet.length;
      oN.port.onmessage({ data: { type: "pcm_block", epoch: 1, pcm: new Int16Array(960).buffer } });
      const oA = oN.postedToWorklet.length, oLast = oN.postedToWorklet[oA - 1]?.type, nA = nN.postedToWorklet.length, st = mic.slotState, del0 = del.length;
      const bad = mic.ingestWorkletPcmBlock({ type: "pcm_block", epoch: mic.liveEpoch, pcm: new Int16Array(480).buffer }, nN, mic.liveEpoch);
      await mic.handleDisposition("user_stop");
      out.f = { s1, s2, oDiff: oA - oB, oLast, nDiff: nA - nB, st, del0, badOk: bad.ok, badCode: bad.code, del1: del.length };
    }
    // 13g + 13h
    {
      const clk = new FakeClock(1000), pB = new Uint8Array(Buffer.from('class P {} registerProcessor("x", P);')), wB = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]);
      const pS = sha256Hex(pB), wS = sha256Hex(wB), fOk = async (u) => ({ ok: true, arrayBuffer: async () => (u.includes("wasm") ? wB : pB).slice().buffer });
      class Stub { constructor(_c, _n, o) { this.opts = o; this.acks = []; this.onprocessorerror = null; this.port = { onmessage: null, postMessage: (m) => this.acks.push(m) }; } disconnect() {} }
      const ms = [];
      const obs = new DesktopAdspObserver({ fetchFn: fOk, expectedProcessorSha256: pS, expectedWasmSha256: wS, AudioWorkletNodeCtor: Stub, createBlobUrl: () => ({ url: "blob:a", revoke: false }), readinessTimeoutMs: 500, scheduleTimer: clk.scheduleTimer, clearTimer: clk.clearTimer, isMeterAllowed: () => true, onMeter: (m) => ms.push(m) });
      const ctx = mkCtx(), a1 = await obs.attachAfterActive({ audioCtx: ctx, epoch: 1 }), st0 = obs.status;
      a1.node.port.onmessage({ data: { type: "meter_snapshot", epoch: 1, seq: 1, bands: new Array(18).fill(0.1) } });
      const pre = { m: ms.length, a: a1.node.acks.length };
      a1.node.port.onmessage({ data: { type: "dsp_ready", epoch: 1 } }); const st1 = obs.status;
      a1.node.port.onmessage({ data: { type: "meter_snapshot", epoch: 1, seq: 2, bands: new Array(18).fill(0.2) } });
      const ooo = { m: ms.length, a: a1.node.acks.length };
      a1.node.port.onmessage({ data: { type: "meter_snapshot", epoch: 1, seq: 1, bands: new Array(18).fill(0.3) } });
      const s1 = { m: ms.length, a: a1.node.acks.length };
      a1.node.port.onmessage({ data: { type: "meter_snapshot", epoch: 1, seq: 1, bands: new Array(18).fill(0.4) } });
      const rep = { m: ms.length, a: a1.node.acks.length };
      a1.node.onprocessorerror({ message: "worklet_crash" }); const pe = { st: obs.status, bn: obs.banner };
      const a2 = await obs.attachAfterActive({ audioCtx: ctx, epoch: 2 }), st2 = obs.status;
      await clk.advance(501); const stTo = obs.status;
      const slowD = defer(); let ci = 0;
      const obsR = new DesktopAdspObserver({ fetchFn: async (u) => { ci++; return ci === 1 ? slowD.promise : fOk(u); }, expectedProcessorSha256: pS, expectedWasmSha256: wS, AudioWorkletNodeCtor: Stub, createBlobUrl: () => ({ url: "blob:b", revoke: false }), scheduleTimer: clk.scheduleTimer, clearTimer: clk.clearTimer, isMeterAllowed: () => true });
      const staleP = obsR.attachAfterActive({ audioCtx: ctx, epoch: 1 }); await flush();
      const fresh = await obsR.attachAfterActive({ audioCtx: ctx, epoch: 2 }); fresh.node.port.onmessage({ data: { type: "dsp_ready", epoch: 2 } });
      const stFresh = obsR.status; slowD.reject(new Error("stale_net_err")); const staleRes = await staleP;
      out.gh = { a1Ok: a1.ok, st0, pre, st1, ooo, s1, rep, pe, a2Ok: a2.ok, st2, stTo, stFresh, stale: staleRes.stale, stEnd: obsR.status };
    }
    // 13i
    {
      const clk = new FakeClock(1000), mut = new Uint8Array(WORKLET_BYTES); let capB = null;
      const mic = new MediaSlotController(SENSOR_MIC, {
        capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC),
        getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 48000 }),
        createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch), expectedWorkletSha256: workletShaPin,
        fetchFn: async () => ({ ok: true, arrayBuffer: async () => { const b = mut.buffer; Promise.resolve().then(() => Promise.resolve().then(() => mut.fill(0xff))); return b; } }),
        createBlobUrl: (bytes) => { mut.fill(0xee); capB = bytes.slice(); return { url: "blob:p", revoke: false }; },
      });
      const sOk = (await mic.start()).ok, capSha = sha256Hex(capB); await mic.handleDisposition("user_stop");
      let amC = 0;
      const mNb = new MediaSlotController(SENSOR_MIC, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 48000 }), addWorkletModule: async () => { amC++; }, expectedWorkletSha256: workletShaPin, fetchFn: async () => ({ ok: true, arrayBuffer: async () => toAb(WORKLET_BYTES) }), createBlobUrl: () => null });
      const nb = await mNb.start();
      const mBr = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 32000 }) });
      const br = await mBr.start();
      out.i = { sOk, capSha, nbOk: nb.ok, nbDet: nb.detail, amC, brOk: br.ok, brCode: br.code, brHasFb: "fallback" in br };
    }
    // 13j
    {
      const fDoc = { createElement: (t) => mkEl(t) };
      const pan = mountAudioMonitorPanel(mkEl("div"), { document: fDoc, initialState: { mode: "live", slotState: SLOT_ACTIVE, dspStatus: "active" } });
      const loud = { bands: [0.6, 0.9, ...new Array(16).fill(0.8)] }, quiet = { bands: [0.02, 0.05, ...new Array(16).fill(0.02)] };
      const p1 = pan.update({ mode: "live", slotState: SLOT_ACTIVE, dspStatus: "active", meter: loud }).peakLinear;
      const p2 = pan.update({ mode: "live", slotState: SLOT_ACTIVE, dspStatus: "active", meter: quiet }).peakLinear;
      const p3 = pan.update({ mode: "live", slotState: SLOT_ACTIVE, dspStatus: "active", meter: quiet }).peakLinear;
      pan.update({ mode: "live", slotState: SLOT_PERMANENTLY_HELD, dspStatus: "idle", meter: null });
      const mc = pan.clear(), me = pan.clear(SLOT_RETIRING); pan.destroy();
      out.j = { decay: p1 > p2 && p2 > p3, mcSt: mc.slotState, mcLbl: mc.slotLabel, mcClr: mc.cleared, meSt: me.slotState, meLbl: me.slotLabel };
    }
    // 13k
    {
      const clk = new FakeClock(15000); let am = 0;
      const mU = new MediaSlotController(SENSOR_MIC, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC, { permitExpiresMs: 30000 }), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ sampleRate: 48000, addModule: async () => { am++; } }), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch) });
      const r = await mU.start();
      out.k = { ok: r.ok, code: r.code, am, st: mU.slotState, idlePl: classifySessionDisposition("power_lost_4", { correlatedExpiryRailOff: true }) };
    }
    // 13l
    {
      const clk = new FakeClock(20000), cN = defer();
      const mH = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC, { permitExpiresMs: 40000 }), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx({ closeFn: () => cN.promise }), createWorkletNode: (_c, _n, o) => mkWkl(o.processorOptions.epoch) });
      const hS = (await mH.start()).ok, hP = mH.handleDisposition("visibilitychange_hidden"); await clk.advance(505); await hP;
      const hSt = mH.slotState, hPr0 = mH.pausedResumable; await mH.handleDisposition("hide"); const hPr1 = mH.pausedResumable;
      let revCnt = 0;
      const cI = new MediaSlotController(SENSOR_CAMERA, { capGranted: true, mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_CAMERA, { livePowerEp: 7, permitPowerEp: 7, liveSessEp: 3, permitSessEp: 3, permitExpiresMs: 40000 }), getUserMedia: async () => mkStream([mkTrack("video")]), onCapRevoked: () => { revCnt++; } });
      const iS = (await cI.start()).ok; await cI.handleDisposition("user_stop"); const iSt0 = cI.slotState; cI.grantCap();
      await cI.handleDisposition("power_lost_4", { expiryRailOff: true, powerEp: 7, sessEp: 3 });
      const pB = new Uint8Array(fs.readFileSync(path.join(WEB_DIR, "desktop_adsp_processor.mjs"))), wB = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]);
      const fPair = async (u) => ({ ok: true, arrayBuffer: async () => (u.includes("wasm") ? wB : pB).slice().buffer });
      const ctxS = { audioWorklet: { addModule: async () => {} } };
      class SN { constructor() { this.port = { onmessage: null, postMessage() {} }; } disconnect() {} }
      let allowed = true; const sLog = [];
      const obsR = new DesktopAdspObserver({ fetchFn: fPair, expectedProcessorSha256: sha256Hex(pB), expectedWasmSha256: sha256Hex(wB), AudioWorkletNodeCtor: SN, createBlobUrl: () => ({ url: "blob:r", revoke: false }), scheduleTimer: clk.scheduleTimer, clearTimer: clk.clearTimer, isMeterAllowed: () => allowed, onStatusChange: (s) => sLog.push(s) });
      const aR = await obsR.attachAfterActive({ audioCtx: ctxS, epoch: 1 }); allowed = false; aR.node.port.onmessage({ data: { type: "dsp_ready", epoch: 1 } });
      const stDis = obsR.status; allowed = true; sLog.length = 0;
      const aD = await obsR.attachAfterActive({ audioCtx: ctxS, epoch: 2 });
      aD.node.port.onmessage({ data: { type: "dsp_ready", epoch: 2 } }); aD.node.port.onmessage({ data: { type: "dsp_ready", epoch: 2 } });
      const actCnt = sLog.filter((s) => s === "active").length;
      const obsST = new DesktopAdspObserver({ fetchFn: fPair, expectedProcessorSha256: sha256Hex(pB), expectedWasmSha256: sha256Hex(wB), AudioWorkletNodeCtor: SN, createBlobUrl: () => ({ url: "blob:t", revoke: false }), scheduleTimer: (fn) => { fn(); return 1; }, clearTimer: () => {}, isMeterAllowed: () => true });
      const aST = await obsST.attachAfterActive({ audioCtx: ctxS, epoch: 3 });
      let disCnt = 0;
      const mD = new MediaSlotController(SENSOR_MIC, { capGranted: true, ...pinOpts(), mode: "live", ...clockOpts(clk), getPermitState: () => mkPermit(SENSOR_MIC, { permitExpiresMs: 40000 }), getUserMedia: async () => mkStream([mkTrack("audio")]), createAudioContext: () => mkCtx(), createWorkletNode: (_c, _n, o) => { const n = mkWkl(o.processorOptions.epoch); n.disconnect = () => { disCnt++; }; return n; } });
      const dS = (await mD.start()).ok; await mD.handleDisposition("user_stop");
      const oCtx = globalThis.AudioContext, oNd = globalThis.AudioWorkletNode, oFt = globalThis.fetch;
      const g1 = defer(), g2 = defer(), ctxs = []; let ai = 0;
      globalThis.AudioContext = class { constructor() { this.state = "running"; this.closed = false; this.destination = {}; const idx = ai++; this.audioWorklet = { addModule: () => (idx === 0 ? g1.promise : g2.promise) }; ctxs.push(this); } close() { this.closed = true; return Promise.resolve(); } };
      globalThis.AudioWorkletNode = class { constructor() { this.port = { postMessage() {} }; } connect() {} };
      globalThis.fetch = async () => ({ ok: true, arrayBuffer: async () => toAb(WORKLET_BYTES) });
      let chRes = null;
      try {
        const sh = { halted: false, framedRo: false, locked: false, chimeCount: 0, audioWorkletVerified: true, _workletScriptBytes: new Uint8Array(WORKLET_BYTES), _workletScriptSha256: workletShaPin, manifest: { worklet_sha256: workletShaPin }, _guardKernel: (f) => f(), kernel: { execHostCtrl: () => ({ ok: true, chimes: 1 }) }, _notifyStatus() {} };
        const p1 = playSpeakerChimeViaBridge(sh, 660, 140, () => 1), p2 = playSpeakerChimeViaBridge(sh, 880, 140, () => 1);
        await flush(); const nCtx = ctxs.length; g1.resolve(); await flush(); await flush(); g2.resolve(); await Promise.all([p1, p2]);
        chRes = { nCtx, openCnt: ctxs.filter((c) => !c.closed).length, win0: sh.audioCtx === ctxs[0] };
      } finally { globalThis.AudioContext = oCtx; globalThis.AudioWorkletNode = oNd; globalThis.fetch = oFt; }
      out.l = { hS, hSt, hPr0, hPr1, iS, iSt0, iRev: cI.capRevoked, iPr: cI.pausedResumable, revCnt, aROk: aR.ok, stDis, actCnt, aSTOk: aST.ok, aSTSt: aST.status, dS, disCnt, chRes };
    }
    return out;
  },
};

const req = JSON.parse(fs.readFileSync(0, "utf8"));
const res = {};
for (const item of req) res[item.op] = await ops[item.op](item.cfg || {});
process.stdout.write(JSON.stringify(res));

#!/usr/bin/env node
// tests/web/games_w9_rollback_lab_test.mjs -- Headless E2E verification for:
//   1. AlienRollbackSession + SimulatedNetworkLink (100 ms latency, 15% packet loss)
//      on real compiled plasma_rift.wasm & hyperion_3d.wasm -> proves real rollbacks,
//      maxResimSteps <= 16 (Lean 4 G-P5 invariant), monotonic confirmedTick, and
//      100% BIT-EXACT AGST v1 snapshot convergence after packet drain!
//   2. AudioWorklet & reactive mutator-gen audio_rt module syntax/export checks.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import {
  AlienRollbackSession,
  SimulatedNetworkLink,
  combinePeerInputs,
  hashBytes32,
  inputEqual,
  sanitizeInput,
} from '../../ext/game/web/game_rollback_net.mjs';
import { AlienAudioRtEngine } from '../../ext/game/web/game_audio.mjs';
import { AlienCompositeRenderer } from '../../ext/game/web/game_render_gl.mjs';

const SITE = path.resolve('build/games-site');

async function verifyRollbackConvergence(gameId, wasmPath) {
  const bytes = new Uint8Array(fs.readFileSync(wasmPath));
  const hostA = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 });
  const hostB = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 });
  await hostA.boot(bytes, `${gameId}-rb-a`);
  await hostB.boot(bytes, `${gameId}-rb-b`);

  const sessA = new AlienRollbackSession(hostA, 0);
  const sessB = new AlienRollbackSession(hostB, 1);
  sessA.captureBootSnapshot();
  sessB.captureBootSnapshot();

  const linkAB = new SimulatedNetworkLink({ latencyTicks: 5, jitterTicks: 2, lossPct: 15, seed: 404 });
  const linkBA = new SimulatedNetworkLink({ latencyTicks: 6, jitterTicks: 2, lossPct: 15, seed: 505 });

  let prevConfA = 0, prevConfB = 0;
  for (let t = 0; t < 80; t++) {
    const inA = { keysDown: (t % 20) < 10 ? 8 : 4, keysPressed: (t % 17) === 0 ? 16 : 0, ptrX: 100 + (t * 7) % 160, ptrY: 480, ptrFlags: (t % 9) === 0 ? 1 : 0 };
    const inB = { keysDown: (t % 14) < 7 ? 4 : 8, keysPressed: (t % 13) === 0 ? 16 : 0, ptrX: 240 - (t * 5) % 140, ptrY: 460, ptrFlags: (t % 11) === 0 ? 1 : 0 };
    const aRes = await sessA.stepLocal(inA);
    const bRes = await sessB.stepLocal(inB);
    linkAB.send(aRes.tick, aRes.input, t);
    linkBA.send(bRes.tick, bRes.input, t);

    for (const b of linkAB.deliver(t)) await sessB.receiveRemoteBundle(b);
    for (const b of linkBA.deliver(t)) await sessA.receiveRemoteBundle(b);

    assert.ok(sessA.confirmedTick >= prevConfA, `${gameId} peer A confirmedTick regressed`);
    assert.ok(sessB.confirmedTick >= prevConfB, `${gameId} peer B confirmedTick regressed`);
    prevConfA = sessA.confirmedTick;
    prevConfB = sessB.confirmedTick;
  }

  // Drain remaining in-flight packets and verify 100% BIT-EXACT snapshot convergence!
  for (const b of linkAB.flushAll()) await sessB.receiveRemoteBundle(b);
  for (const b of linkBA.flushAll()) await sessA.receiveRemoteBundle(b);

  // Red-team regressions: malformed null-input packet & far-future tick DoS must be ignored safely
  const authBefore = sessA.remoteAuth.size;
  await sessA.receiveRemoteBundle([{ tick: 1 }, { tick: 999999999, input: { keysDown: 1 } }, null]);
  assert.equal(sessA.remoteAuth.size, authBefore, 'malformed or far-future packets must not pollute remoteAuth');

  const snapA = hostA.snapshot();
  const snapB = hostB.snapshot();
  assert.ok(snapA && snapB && snapA.byteLength > 64, `${gameId} snapshots missing`);
  assert.equal(hashBytes32(snapA), hashBytes32(snapB), `${gameId} peers diverged after rollback convergence!`);
  assert.deepEqual(snapA, snapB, `${gameId} AGST1 bytes must be bit-exact equal after rollback!`);
  const totalRb = sessA.rollbackCount + sessB.rollbackCount;
  const maxResim = Math.max(sessA.maxResimSteps, sessB.maxResimSteps);
  assert.ok(totalRb >= 10, `${gameId} expected >= 10 real rollbacks under 100ms/15% loss, got ${totalRb}`);
  assert.ok(maxResim <= 16, `${gameId} maxResimSteps ${maxResim} violated Lean G-P5 <= 16 cap`);
  return { totalRb, maxResim, dropped: linkAB.packetsDropped + linkBA.packetsDropped, hash: hashBytes32(snapA) };
}

async function verifyRollbackEdgeCases() {
  // 1. NaN / Infinity / malformed input sanitization parity between combinePeerInputs & inputEqual
  const bad = sanitizeInput({ ptrX: NaN, ptrY: Infinity, keysDown: -1, ptrFlags: 'bad' });
  assert.equal(bad.ptrX, 180);
  assert.equal(bad.ptrY, 480);
  assert.equal(bad.keysDown, 0xffffffff);
  const blended = combinePeerInputs({ ptrX: 180, ptrY: 480 }, { ptrX: NaN, ptrY: Infinity });
  assert.ok(Number.isFinite(blended.ptrX) && Number.isFinite(blended.ptrY), 'combinePeerInputs must never emit NaN/Infinity');
  assert.equal(inputEqual({ ptrX: NaN, ptrY: 480 }, { ptrX: 0, ptrY: 480 }), false, 'NaN defaults to 180, never equals 0');
  assert.equal(inputEqual({ ptrX: NaN, ptrY: 480 }, { ptrX: 180, ptrY: 480 }), true);

  // 2. Out-of-order remote bundles must not clobber lastKnownRemote backward
  let fallbackSteps = 0;
  const fakeHost = {
    ex: {
      memory: { buffer: new ArrayBuffer(4096) },
      ag_step: () => -2, // force fast-path negative rc -> must fall back to stepAndRender
    },
    slabs: { ensure: () => ({ ptr: 64, cap: 256 }) },
    snapshot: () => new Uint8Array(64),
    restore: () => 0,
    stepAndRender: async () => {
      await new Promise((r) => setTimeout(r, 2));
      fallbackSteps++;
      return { tick: fallbackSteps };
    },
  };
  const s = new AlienRollbackSession(fakeHost, 0);
  s.captureBootSnapshot();
  await Promise.all([s.stepLocal({ keysDown: 1 }), s.stepLocal({ keysDown: 2 })]);
  assert.equal(s.currentTick, 2, 'serialized concurrent stepLocal calls must preserve exact tick count');
  await s.receiveRemoteBundle([{ tick: 8, input: { keysDown: 8, ptrX: 220, ptrY: 410 } }]);
  await s.receiveRemoteBundle([{ tick: 0, input: { keysDown: 4, ptrX: 100, ptrY: 300 } }]);
  assert.equal(s.lastKnownRemote.keysDown, 8, 'older remote tick must not overwrite newer lastKnownRemote');
  assert.equal(s.highestRemoteTick, 8);
  assert.ok(fallbackSteps >= 4, 'negative ag_step rc in fast resim must fall back to stepAndRender');
}

async function verifyAudioWorkletAndEngine(sfxBytes) {
  // Instantiate real AlienAudioRtWorkletProcessor with a minimal AudioWorkletProcessor stub
  let RegisteredCls = null;
  const prevAWP = globalThis.AudioWorkletProcessor;
  const prevReg = globalThis.registerProcessor;
  const prevSR = globalThis.sampleRate;
  try {
    globalThis.sampleRate = 48000;
    globalThis.AudioWorkletProcessor = class {
      constructor() {
        this.sent = [];
        this.port = { onmessage: null, postMessage: (m) => this.sent.push(m) };
      }
    };
    globalThis.registerProcessor = (_name, Cls) => { RegisteredCls = Cls; };
    await import(`../../ext/game/web/game_audio_worklet.mjs?t=${Date.now()}`);
    assert.ok(RegisteredCls, 'worklet processor class must register');
    const proc = new RegisteredCls();
    const mod = await WebAssembly.compile(sfxBytes);
    await proc.port.onmessage({ data: { type: 'init', module: mod } });
    assert.equal(proc.ready, true, 'worklet must initialize with real adsp_game_sfx wasm');

    // Verify gain=0 actually mutes (does not fall back to 0.42!)
    await proc.port.onmessage({ data: { type: 'gain', value: 0 } });
    assert.equal(proc.masterGain, 0, 'gain=0 must set masterGain to 0');
    await proc.port.onmessage({ data: { type: 'cue', freq: 440, dur: 0.1, gain: 0.9 } });
    const outL = new Float32Array(128);
    const outR = new Float32Array(128);
    proc.process([], [[outL, outR]]);
    assert.ok(outL.every((v) => v === 0) && outR.every((v) => v === 0), 'gain=0 must output silence');

    // Verify mut_gen shimmer uses dedicated shimmerTtl (does not clobber voiceTtl[14])
    proc.voiceTtl[14] = 9999;
    await proc.port.onmessage({ data: { type: 'mut_gen', gen: 1 } });
    assert.equal(proc.voiceTtl[14], 9999, 'mut_gen must not clobber SFX voiceTtl[14]');
    assert.ok(proc.shimmerTtl > 0, 'mut_gen must arm dedicated shimmerTtl');

    // Verify non-positive max_frames() exits safely without infinite loop
    const realMax = proc.ex.max_frames;
    proc.ex = { ...proc.ex, max_frames: () => 0 };
    assert.equal(proc.process([], [[outL, outR]]), true, 'max_frames()<=0 must fail closed without infinite loop');
    proc.ex = { ...proc.ex, max_frames: realMax };
  } finally {
    globalThis.AudioWorkletProcessor = prevAWP;
    globalThis.registerProcessor = prevReg;
    globalThis.sampleRate = prevSR;
  }

  // Verify AlienAudioRtEngine._initWorklet single-flight guard + setMuted(true) worklet sync
  let createdNodes = 0;
  const posted = [];
  const prevAWN = globalThis.AudioWorkletNode;
  try {
    globalThis.AudioWorkletNode = class {
      constructor() {
        createdNodes++;
        this.port = { onmessage: null, postMessage: (m) => posted.push(m) };
      }
      connect() {}
    };
    const au = new AlienAudioRtEngine();
    await au.initWasm(sfxBytes);
    au.ctx = {
      state: 'running',
      sampleRate: 48000,
      destination: {},
      audioWorklet: { addModule: async () => new Promise((r) => setTimeout(r, 10)) },
    };
    await Promise.all([au._initWorklet(), au._initWorklet()]);
    assert.equal(createdNodes, 1, 'concurrent _initWorklet calls must create exactly 1 AudioWorkletNode');
    au.setMusicEnabled(true);
    au.setMuted(true);
    assert.ok(posted.some((m) => m.type === 'gain' && m.value === 0), 'setMuted(true) must post gain=0 to worklet');
    assert.ok(posted.some((m) => m.type === 'music' && m.enabled === false), 'setMuted(true) must disable worklet music');
    posted.length = 0;
    au.muted = false; // every game page toggles the property directly (never setMuted)
    assert.ok(posted.some((m) => m.type === 'gain' && m.value === 0.42) && posted.some((m) => m.type === 'music' && m.enabled === true),
      'unmuting through the muted property must restore worklet gain and music');
  } finally {
    globalThis.AudioWorkletNode = prevAWN;
  }
}

function verifyHtmlAndRendererGuards() {
  const sbHtml = fs.readFileSync(path.join(SITE, 'saucer_breaker/index.html'), 'utf8');
  assert.ok(sbHtml.includes('Content-Security-Policy'), 'saucer_breaker.html must declare CSP');
  assert.ok(sbHtml.includes("tag === 'TEXTAREA'"), 'saucer_breaker.html keydown must ignore TEXTAREA');
  assert.ok(!sbHtml.includes('hdr.innerHTML'), 'saucer_breaker.html must not use hdr.innerHTML');

  const rbHtml = fs.readFileSync(path.join(SITE, 'rollback-lab/index.html'), 'utf8');
  assert.ok(rbHtml.includes('ALLOWED_GAMES'), 'rollback_lab.html must allowlist game ids');
  assert.ok(rbHtml.includes('Offer error:') && rbHtml.includes('Answer error:'), 'rollback_lab.html must handle WebRTC token errors');

  // Verify AlienCompositeRenderer.render syncs glCanvas dimensions on resize
  const hudCanvas = { width: 360, height: 640, getContext: () => ({ clearRect() {}, save() {}, scale() {}, restore() {} }) };
  const comp = new AlienCompositeRenderer(hudCanvas, { webgl2: false });
  comp.glCanvas = { width: 360, height: 640 };
  hudCanvas.width = 720;
  hudCanvas.height = 1280;
  const fakeDv = new DataView(new ArrayBuffer(40));
  comp.render({ dv: fakeDv, totalBytes: 40, vw: 360, vh: 640, commitSeq: 1 }, () => {});
  assert.equal(comp.glCanvas.width, 720, 'AlienCompositeRenderer must sync glCanvas width on resize');
  assert.equal(comp.glCanvas.height, 1280, 'AlienCompositeRenderer must sync glCanvas height on resize');
}

// A Reset that lands while a lab tick awaits a macrotask (as fault recovery does while it instantiates a fresh Wasm)
// must not stop the rAF tick loop: run rollback_lab.html's real module script on the real game_rollback_net.mjs.
async function verifyLabTickLoopSurvivesReset() {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'w9-lab-'));
  const g = globalThis, keys = ['document', 'window', 'location', 'requestAnimationFrame', 'fetch', 'RTCPeerConnection'];
  const saved = Object.fromEntries(keys.map((k) => [k, g[k]]));
  const st = { steps: 0, boots: 0, slow: false, stop: false, h: new Map() };
  st.fire = (id, type) => { for (const f of (st.h.get(id + ':' + type) || [])) f({}); };
  g.__w9lab = st;
  try {
    fs.mkdirSync(path.join(dir, 'assets')); fs.mkdirSync(path.join(dir, 'rollback-lab'));
    fs.copyFileSync(path.join(SITE, 'assets/game_rollback_net.mjs'), path.join(dir, 'assets/game_rollback_net.mjs'));
    fs.writeFileSync(path.join(dir, 'assets/alien_game_host.mjs'), `const st = globalThis.__w9lab;
export function encodeAgin() { return new Uint8Array(16); }
export class AlienGameHost {
  constructor() { this.state = 7; this.tick = 0; }
  async boot() { await new Promise((r) => setTimeout(r, 2)); this.state = 7; this.tick = 0; st.boots++; return true; }
  snapshot() { const b = new Uint8Array(68); const dv = new DataView(b.buffer); dv.setUint32(0, this.state); dv.setUint32(4, this.tick); return b; }
  restore(s) { const dv = new DataView(s.buffer, s.byteOffset); this.state = dv.getUint32(0); this.tick = dv.getUint32(4); return 0; }
  async stepAndRender(agin) {
    if (st.slow) { st.slow = false; setTimeout(() => st.fire('btn-reset', 'click'), 1); await new Promise((r) => setTimeout(r, 20)); }
    this.state = Math.imul(this.state ^ (agin.keysDown | 0) ^ (agin.ptrX | 0), 16777619) >>> 0;
    this.tick++; st.steps++;
    return { tick: this.tick };
  }
  render() {}
}
`);
    const html = fs.readFileSync(path.join(SITE, 'rollback-lab/index.html'), 'utf8');
    fs.writeFileSync(path.join(dir, 'rollback-lab/page.mjs'), html.match(/<script type="module">([\s\S]*?)<\/script>/)[1]);
    const els = new Map();
    g.document = { getElementById: (id) => {
      if (!els.has(id)) els.set(id, { id, value: id === 'game-select' ? 'plasma_rift' : (id.includes('slider') ? '64' : ''), textContent: '', hidden: true, className: '',
        addEventListener(t, f) { const k = id + ':' + t; st.h.set(k, [...(st.h.get(k) || []), f]); }, getBoundingClientRect: () => ({ left: 0, top: 0, width: 360, height: 640 }) });
      return els.get(id);
    } };
    g.window = { addEventListener() {} };
    g.location = { search: '' };
    g.requestAnimationFrame = (cb) => (st.stop ? 0 : setTimeout(() => cb(0), 2));
    g.fetch = async () => ({ ok: true, arrayBuffer: async () => new ArrayBuffer(8) });
    g.RTCPeerConnection = class {};
    const until = async (pred, ms) => { const t0 = Date.now(); while (!pred()) { if (Date.now() - t0 > ms) return false; await new Promise((r) => setTimeout(r, 5)); } return true; };
    await import(pathToFileURL(path.join(dir, 'rollback-lab/page.mjs')).href);
    assert.ok(await until(() => st.steps >= 20, 10000), 'rollback_lab.html tick loop must start');
    const b0 = st.boots;
    st.slow = true;
    assert.ok(await until(() => st.boots >= b0 + 2, 10000), 'rollback_lab.html Reset must reboot both sessions');
    const s1 = st.steps;
    assert.ok(await until(() => st.steps >= s1 + 20, 10000), `rollback_lab.html tick loop must survive a Reset during an in-flight tick (steps ${s1} -> ${st.steps})`);
  } finally {
    st.stop = true;
    await new Promise((r) => setTimeout(r, 50));
    for (const k of keys) { if (saved[k] === undefined) delete g[k]; else g[k] = saved[k]; }
    delete g.__w9lab;
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

async function main() {
  const r2d = await verifyRollbackConvergence('plasma_rift', path.join(SITE, 'plasma_rift/plasma_rift.wasm'));
  const r3d = await verifyRollbackConvergence('hyperion_3d', path.join(SITE, 'hyperion_3d/hyperion_3d.wasm'));
  const rvs = await verifyRollbackConvergence('void_sentinel_3d', path.join(SITE, 'void_sentinel_3d/void_sentinel_3d.wasm'));
  await verifyRollbackEdgeCases();

  // Verify AudioWorklet asset & reactive synthwave API
  const workletSrc = fs.readFileSync(path.join(SITE, 'assets/game_audio_worklet.mjs'), 'utf8');
  assert.ok(workletSrc.includes("registerProcessor('alien-audio-rt'"), 'AudioWorklet processor missing');
  const sfxBytes = new Uint8Array(fs.readFileSync(path.join(SITE, 'assets/adsp_game_sfx.unshared.wasm')));
  await verifyAudioWorkletAndEngine(sfxBytes);
  verifyHtmlAndRendererGuards();
  await verifyLabTickLoopSurvivesReset();

  const au = new AlienAudioRtEngine();
  await au.initWasm(sfxBytes);
  au.setMusicEnabled(true);
  au.setMutatorGen(1);
  assert.equal(au.musicEnabled, true);
  assert.equal(au.lastMutatorGen, 1);

  console.log(`[PASS] games_w9_rollback_lab: Plasma Rift (${r2d.totalRb} rollbacks, max=${r2d.maxResim}<=16, ${r2d.dropped} drops, bit-exact 0x${r2d.hash.toString(16)}) + Hyperion 3D (${r3d.totalRb} rollbacks, max=${r3d.maxResim}<=16, bit-exact 0x${r3d.hash.toString(16)}) + Void Sentinel 3D (${rvs.totalRb} rollbacks, max=${rvs.maxResim}<=16, bit-exact 0x${rvs.hash.toString(16)}) + AudioWorklet + HTML/GL guards verified`);
}

main().catch((err) => { console.error('[FAIL] games_w9_rollback_lab:', err); process.exit(1); });

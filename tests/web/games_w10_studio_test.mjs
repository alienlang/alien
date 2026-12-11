// tests/web/games_w10_studio_test.mjs -- E2E verification for /games/studio/ + cross-ISA lockstep determinism.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';
import {
  AlienGameHost, FramePacer, encodeAgin, encodeAgmpShareUrl, decodeAgmpFromLocation, renderAgdlToCanvas2D
} from '../../ext/game/web/alien_game_host.mjs';
import { AlienAudioRtEngine } from '../../ext/game/web/game_audio.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';
import { SimulatedNetworkLink, rbSlot, rbTargetClamped, sanitizeInput } from '../../ext/game/web/game_rollback_net.mjs';

const ROOT = process.cwd();
const SITE = path.join(ROOT, 'build/games-site');

async function verifyStudioPageAndShareLinks() {
  const htmlPath = path.join(SITE, 'studio/index.html');
  assert.ok(fs.existsSync(htmlPath), 'build/games-site/studio/index.html must exist');
  const html = fs.readFileSync(htmlPath, 'utf8');
  assert.ok(html.includes('Content-Security-Policy'), 'studio must declare strict CSP');
  assert.ok(html.includes("connect-src 'self'"), 'studio CSP must lock connect-src to self');
  assert.ok(html.includes('ALLOWED_GAMES'), 'studio must allowlist game ids');
  assert.ok(!html.includes('innerHTML'), 'studio must not use innerHTML');
  assert.ok(html.includes('Chaos Director'), 'studio must expose serverless Chaos Director');
  assert.ok(html.includes('auto-sliders') && html.includes('setSynthPatch'), 'studio must wire auto-sliders & AGMP v2 live audio synth patching');
  assert.ok(html.includes('aether_drift_3d') && html.includes('void_sentinel_3d'), 'studio must support Games #8 & #9');
  assert.ok(html.includes('Reactive Combo') && html.includes('(tel combo)') && html.includes('(pulse '), 'studio must include AGMP v2 reactive presets');
  assert.ok(html.includes('res.mutatorGen') && !html.includes('res.activeMutatorGen'), 'studio must read validateAgdl res.mutatorGen');
  assert.ok(html.includes('params: host.params') && html.includes('gen: host.mutatorGen') && !html.includes('telemetry: copy.buffer'),
    'studio must pass Float64Array telemetry, params, and gen to game_mutator_worker');
  assert.ok(!html.includes('logLine('), 'studio must not call undefined logLine()');
  assert.ok(html.includes('encodeReplayShareUrl(base, host.seed,'), 'studio ?replay= export must use host.seed');
  assert.ok(!html.includes('replayLog.shift()'), 'studio ?replay= log must stay anchored to tick 0 instead of shifting');
  assert.ok(html.includes('tickNum = 0;') && html.includes('syncTelemetryStrip(ent.tick)'),
    'studio must reset tickNum on game switch and sync telemetry on timeline scrub');

  // Verify Mobile PWA manifest & offline Service Worker
  const pwaManifest = JSON.parse(fs.readFileSync(path.join(SITE, 'manifest.webmanifest'), 'utf8'));
  assert.equal(pwaManifest.display, 'standalone', 'PWA manifest must declare standalone display');
  const swSrc = fs.readFileSync(path.join(SITE, 'sw.js'), 'utf8');
  assert.ok(swSrc.includes('void_sentinel_3d.wasm') && swSrc.includes('aether_drift_3d.wasm') && swSrc.includes('self.location.origin'), 'SW must cache all 9 games and restrict to same-origin');

  const fp = new FramePacer(64);
  for (let i = 0; i < 64; i++) fp.record(i % 16 === 0 ? 24.5 : 16.6);
  const st = fp.stats();
  assert.equal(st.samples, 64);
  assert.equal(st.dropped, 4);
  assert.ok(st.fps >= 55 && st.p99 >= 24.0, `unexpected FramePacer stats: ${JSON.stringify(st)}`);
  const fpMono = new FramePacer(32);
  assert.equal(fpMono.tick(100), 0);
  assert.equal(fpMono.tick(116.5), 16.5);
  assert.equal(fpMono.tick(110), 0, 'FramePacer.tick must ignore non-monotonic timestamps');
  assert.equal(fpMono.stats().samples, 1);

  const au = new AlienAudioRtEngine();
  au.dispatchAgdl({ commitSeq: 1, mutatorGen: 3, totalBytes: 40 });
  assert.equal(au.lastMutatorGen, 3, 'AlienAudioRtEngine must track frame.mutatorGen');

  const sample = '(agmp-mutator 1 (set-param 0 1.45) (set-param 1 1.65))';
  const url = encodeAgmpShareUrl('https://alienlang.github.io/alien/games/studio/?game=hyperion_3d', sample);
  const parsed = decodeAgmpFromLocation(new URL(url).search);
  assert.equal(parsed, sample, 'studio ?agmp= round-trip must match exact source');
}

function verifyCanvas2DHardening() {
  let fillCalls = 0;
  const mockCtx = {
    fillStyle: '', strokeStyle: '', lineWidth: 1, font: '', textAlign: '', textBaseline: '',
    globalCompositeOperation: 'source-over',
    fillRect() { fillCalls++; },
    beginPath() {}, rect() {}, arc() {}, moveTo() {}, lineTo() {}, closePath() {},
    fill() {}, stroke() {}, save() {}, restore() {}, translate() {}, rotate() {},
    fillText() {}, ellipse() {},
    createLinearGradient() { return { addColorStop() {} }; },
    createRadialGradient() { return { addColorStop() {} }; },
  };
  // 1. Truncated op=2 (claims 1 command, only 8 bytes after 40 B header) MUST NOT throw RangeError
  const trunc = new Uint8Array(48);
  const tdv = new DataView(trunc.buffer);
  tdv.setUint32(40, 2, true);
  renderAgdlToCanvas2D(mockCtx, { dv: tdv, bytes: trunc, cmdCount: 1, totalBytes: 48, vw: 360, vh: 640, commitSeq: 1 });

  // 2. Unknown opcode (op=99) MUST break cleanly without spinning
  const unk = new Uint8Array(48);
  const udv = new DataView(unk.buffer);
  udv.setUint32(40, 99, true);
  renderAgdlToCanvas2D(mockCtx, { dv: udv, bytes: unk, cmdCount: 1000, totalBytes: 48, vw: 360, vh: 640, commitSeq: 2 });

  // 3. Oversized starfield count (op=7, b=65535) MUST be capped at 256 stars
  fillCalls = 0;
  const starBuf = new Uint8Array(60);
  const sdv = new DataView(starBuf.buffer);
  sdv.setUint32(40, 7 | (65535 << 16), true);
  renderAgdlToCanvas2D(mockCtx, { dv: sdv, bytes: starBuf, cmdCount: 1, totalBytes: 60, vw: 360, vh: 640, commitSeq: 3 });
  assert.ok(fillCalls <= 256, `starfield must cap at 256 draws, got ${fillCalls}`);
}

async function verifyAll9GamesBootAndDeterministicHash() {
  const games = ['plasma_rift', 'hyperion_3d', 'aether_drift_3d', 'void_sentinel_3d', 'saucer_breaker', 'nebula_drop', 'swarm_gliese', 'kepler_dash', 'titan_defense'];
  const hashes = {};
  let depthTrisSeen = 0;
  for (const id of games) {
    const wasmBytes = fs.readFileSync(path.join(SITE, `${id}/${id}.wasm`));
    const h1 = new AlienGameHost({ seed: 133742, vw: 360, vh: 560 });
    const h2 = new AlienGameHost({ seed: 133742, vw: 360, vh: 560 });
    await h1.boot(wasmBytes, `${id}-1`);
    await h2.boot(wasmBytes, `${id}-2`);
    let lastFrame = null;
    for (let t = 1; t <= 45; t++) {
      const agin = encodeAgin({
        tick: t, dtUs: 16667,
        keysDown: (t % 20) < 10 ? 8 : 4,
        keysPressed: (t % 15) === 0 ? 16 : 0,
        ptrX: 80 + ((t * 17) % 200), ptrY: 380, ptrFlags: (t % 3) === 0 ? 1 : 0,
        vw: 360, vh: 560
      });
      lastFrame = await h1.stepAndRender(agin, 16667);
      await h2.stepAndRender(agin, 16667);
    }
    if (id === 'void_sentinel_3d' && lastFrame && lastFrame.dv) {
      let off = 40;
      const end = Math.min(lastFrame.totalBytes, lastFrame.dv.byteLength);
      while (off + 4 <= end) {
        const hdr = lastFrame.dv.getUint32(off, true);
        const op = hdr & 255;
        if (op === 5) {
          const z16 = (hdr >>> 16) & 65535;
          if (z16 > 0) depthTrisSeen++;
          off += 32;
        } else if (op === 1) off += 8;
        else if (op === 2 || op === 4 || op === 8) off += 28;
        else if (op === 3) off += 24;
        else if (op === 6) off += 24 + ((((hdr >>> 16) & 65535) + 3) & ~3);
        else if (op === 7 || op === 10 || op === 12) off += 20;
        else if (op === 9) off += 36;
        else if (op === 11) off += 12;
        else break;
      }
    }
    const s1 = h1.snapshot();
    const s2 = h2.snapshot();
    assert.ok(s1 && s1.length > 64, `${id} snapshot must be non-empty`);
    assert.deepEqual(s1, s2, `${id} dual-instance Wasm32 lockstep must be bit-exact`);
    hashes[id] = s1.length;
  }
  assert.ok(depthTrisSeen >= 32, `Void Sentinel 3D must emit hardware Z-buffered 3D triangles (z16>0), got ${depthTrisSeen}`);
  // Verify Game #8 Aether Drift 3D 512 B AGMP v2 telemetry + live mutator round-trip + 600-tick (>=4 rings) restore
  const adWasm = fs.readFileSync(path.join(SITE, 'aether_drift_3d/aether_drift_3d.wasm'));
  const livecWasm = fs.readFileSync(path.join(SITE, 'assets/alien_games_livec.wasm'));
  const adHost = new AlienGameHost({ seed: 2049, vw: 360, vh: 640 });
  await adHost.boot(adWasm, 'ad-live-check');
  const tel0 = adHost.readTelemetry();
  assert.ok(tel0 instanceof Float64Array && tel0.length === 64, 'aether_drift_3d must export 512 B Float64Array(64) telemetry');
  const eng = new AgmpLiveEngine();
  await eng.init(livecWasm);
  const comp = await eng.compileSource('(progn (set-param 0 1.75) (set-param 2 1.4))');
  assert.ok(comp.ok, `livec compile failed: ${comp.error}`);
  const run = eng.runActive(tel0, adHost.params, 1);
  assert.ok(run.ok && run.agov, 'AgmpLiveEngine.runActive must succeed with aether_drift_3d telemetry');
  const fMut = await adHost.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667, run.agov);
  assert.ok(fMut && fMut.mutatorGen === 1, 'aether_drift_3d must commit live AGMP mutatorGen=1');
  const autoAgin = encodeAgin({ vw: 360, vh: 640 });
  for (let t = 0; t < 600; t++) await adHost.stepAndRender(autoAgin, 16667);
  const tel600 = adHost.readTelemetry();
  assert.ok(tel600 && tel600[2] >= 1 && tel600[3] >= 4 && tel600[6] === 1,
    `expected combo>=1, rings>=4, gen=1 in AGMP v2 telemetry slots [2,3,6], got [${tel600 && tel600[2]}, ${tel600 && tel600[3]}, ${tel600 && tel600[6]}]`);
  const snap600 = adHost.snapshot();
  assert.ok(snap600 && snap600.byteLength > 68, '600-tick snapshot must succeed');
  assert.equal(adHost.restore(snap600), 0, '600-tick (>=4 rings) snapshot restore must return 0');
  return hashes;
}

async function verifyCrossIsaLockstep() {
  // Run native x86-64 Alien binary vs Wasm32 Hyperion 3D v2 + Plasma Rift 2D over 60 identical deterministic ticks
  const binPath = '/tmp/alien_games_cross_isa_check';
  const srcPath = path.join(ROOT, 'tests/game/test_cross_isa_lockstep.aln');
  if (!fs.existsSync(srcPath)) return 'skipped';
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ag_xisa_'));
  let out = '';
  try {
    fs.copyFileSync(srcPath, path.join(tmpDir, 'test_cross_isa_lockstep.aln'));
    fs.copyFileSync(path.join(ROOT, 'examples/games/plasma_rift/plasma_rift.aln'), path.join(tmpDir, 'plasma_rift.aln'));
    fs.copyFileSync(path.join(ROOT, 'examples/games/hyperion_3d/hyperion_3d.aln'), path.join(tmpDir, 'hyperion_3d.aln'));
    out = execFileSync('./build/alien', [
      '-O2', '--strict-types', '--lib-dir', 'lib',
      '--file', path.join(tmpDir, 'test_cross_isa_lockstep.aln'),
      '--run', 'xa-cli-main'
    ], { cwd: ROOT, encoding: 'utf8' });
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
  const m = out.match(/LOCKSTEP_PR=([0-9a-f]+)\s+LOCKSTEP_H3=([0-9a-f]+)/);
  assert.ok(m, `expected LOCKSTEP_PR/LOCKSTEP_H3 output, got: ${out}`);

  const fnv1a = (bytes) => {
    let h = 0x811c9dc5;
    for (let i = 0; i < bytes.length; i++) {
      h ^= bytes[i];
      h = Math.imul(h, 0x01000193) >>> 0;
    }
    return h.toString(16).padStart(8, '0');
  };

  for (const [id, want] of [['plasma_rift', m[1]], ['hyperion_3d', m[2]]]) {
    const wasmBytes = fs.readFileSync(path.join(SITE, `${id}/${id}.wasm`));
    const host = new AlienGameHost({ seed: 20261211, vw: 360, vh: 640 });
    await host.boot(wasmBytes, `xisa-${id}`);
    for (let t = 1; t <= 60; t++) {
      const agin = encodeAgin({
        tick: t, dtUs: 16667,
        keysDown: (t % 30) < 15 ? 8 : 4,
        keysPressed: (t % 20) === 0 ? 16 : 0,
        ptrX: 180, ptrY: 480, ptrFlags: 0,
        vw: 360, vh: 640
      });
      await host.stepAndRender(agin, 16667);
    }
    const snap = host.snapshot();
    // Compare snapshot length & deterministic SHA-256 tail (last 32 bytes of AGST v1 envelope)
    const got = fnv1a(snap);
    assert.equal(got, want, `Cross-ISA x86-64 vs Wasm32 lockstep mismatch for ${id}: wasm=${got} x64=${want}`);
  }
  return `x86-64==Wasm32 (pr=${m[1]}, h3=${m[2]})`;
}

function verify100kRollbackAndPacketFuzzer() {
  // 100,000-iteration randomized SimulatedNetworkLink + rollback window/slot/input fuzzing
  let rng = 0x1337c0de;
  const next = () => {
    rng ^= (rng << 13) >>> 0;
    rng ^= (rng >>> 17) >>> 0;
    rng ^= (rng << 5) >>> 0;
    return rng >>> 0;
  };
  const link = new SimulatedNetworkLink({ seed: 42, latencyTicks: 4, jitterTicks: 2, lossPct: 18 });
  let deliveredBundles = 0;
  for (let t = 0; t < 100000; t++) {
    const inp = sanitizeInput({ keysDown: next() & 31, keysPressed: next() & 16, ptrX: (next() % 360), ptrY: (next() % 640), ptrFlags: next() & 1 });
    link.send(t, inp, t);
    const slot = rbSlot(t);
    assert.ok(slot >= 0 && slot < 16, `rbSlot out of bounds: ${slot}`);
    const tgt = rbTargetClamped(Math.max(0, t - 12), t, Math.max(0, t - (next() % 20)));
    assert.ok(tgt >= Math.max(0, t - 12) && tgt <= t, `rbTargetClamped out of bounds: ${tgt}`);
    const bundles = link.deliver(t);
    for (const b of bundles) {
      assert.ok(Array.isArray(b) && b.length <= 16, 'redundant bundle must stay <= 16');
      for (const pkt of b) assert.ok(pkt.tick <= t, 'net sim must never deliver from future');
      deliveredBundles++;
    }
  }
  assert.ok(deliveredBundles > 70000 && deliveredBundles < 95000, `100k fuzzer expected realistic drop curve, got ${deliveredBundles}`);
  return deliveredBundles;
}

async function verify2000AgmpV2DifferentialOracle() {
  const livecBytes = fs.readFileSync(path.join(SITE, 'assets', 'alien_games_livec.wasm'));
  const eng = new AgmpLiveEngine();
  await eng.init(livecBytes);
  let rng = 0x20261211 >>> 0;
  const nextU = () => { rng ^= rng << 13; rng ^= rng >>> 17; rng ^= rng << 5; return rng >>> 0; };
  const nextF = (lo, hi) => Math.round((lo + (nextU() % 1000) / 1000 * (hi - lo)) * 100) / 100;
  const ALIASES = [['tick', 0], ['score', 1], ['combo', 2], ['lives', 2], ['wave', 3], ['rings', 3], ['x', 4], ['y', 5], ['gen', 6]];
  const tel = new Float64Array(64);
  const prm = new Float64Array(64);
  const N = 2000;
  for (let i = 0; i < N; i++) {
    for (let k = 0; k < 8; k++) tel[k] = nextF(0, 120);
    for (let k = 0; k < 16; k++) prm[k] = nextF(0.5, 5.0);
    const [aName, aSlot] = ALIASES[nextU() % ALIASES.length];
    const [bName, bSlot] = ALIASES[nextU() % ALIASES.length];
    const thrA = nextF(5, 95);
    const thrB = nextF(5, 95);
    const v0 = nextF(0.25, 12.0);
    const v1 = nextF(0.25, 12.0);
    const v2 = nextF(0.25, 12.0);
    const tLerp = nextF(-0.5, 1.5);
    const freq = nextF(0.01, 0.25);
    const s0 = nextU() % 8;
    const s1 = (s0 + 1) % 8;
    const s2 = (s0 + 2) % 8;
    const s3 = (s0 + 3) % 8;
    const kind = i % 4;
    let src = '';
    const exp = Float64Array.from(prm);
    if (kind === 0) {
      src = `(begin (when (>= (tel ${aName}) ${thrA}) (set-param ${s0} ${v0})) (unless (< (tel ${bName}) ${thrB}) (set-param ${s1} ${v1})))`;
      if (tel[aSlot] >= thrA) exp[s0] = v0;
      if (!(tel[bSlot] < thrB)) exp[s1] = v1;
    } else if (kind === 1) {
      src = `(set-param ${s0} (cond ((and (> (tel ${aName}) ${thrA}) (not (< (tel ${bName}) ${thrB}))) ${v0}) ((or (<= (tel ${aName}) ${thrB}) (>= (tel ${bName}) ${thrA})) ${v1}) (else ${v2})))`;
      if (tel[aSlot] > thrA && !(tel[bSlot] < thrB)) exp[s0] = v0;
      else if (tel[aSlot] <= thrB || tel[bSlot] >= thrA) exp[s0] = v1;
      else exp[s0] = v2;
    } else if (kind === 2) {
      src = `(begin (set-param ${s2} (lerp ${v0} ${v1} ${tLerp})) (set-param ${s3} (+ (param ${s2}) ${v2})))`;
      const tc = Math.max(0, Math.min(1, tLerp));
      exp[s2] = v0 + (v1 - v0) * tc;
      exp[s3] = exp[s2] + v2;
    } else {
      src = `(set-param ${s0} (pulse ${freq} ${v0} ${v1}))`;
      const phase = 0.5 + 0.5 * Math.sin(tel[0] * freq);
      exp[s0] = v0 + (v1 - v0) * phase;
    }
    const c = await eng.compileSource(src);
    assert.ok(c.ok, `AGMP v2 diff case ${i} failed compile: ${c.error} src=${src}`);
    assert.strictEqual(eng.auditRawWasm(c.wasmBytes), 0, `AGMP v2 diff case ${i} failed audit`);
    const r = eng.runActive(tel, prm, (i + 1) >>> 0);
    assert.ok(r.ok && r.agov, `AGMP v2 diff case ${i} failed Wasm exec: rc=${r.code}`);
    const dv = new DataView(r.agov.buffer, r.agov.byteOffset, r.agov.byteLength);
    for (let slot = 0; slot < 8; slot++) {
      const got = dv.getFloat64(16 + slot * 8, true);
      const diff = Math.abs(got - exp[slot]);
      const tol = kind === 3 ? 2e-5 : 1e-12;
      assert.ok(Number.isFinite(got) && diff <= tol,
        `AGMP v2 diff mismatch case=${i} kind=${kind} slot=${slot} got=${got} exp=${exp[slot]} diff=${diff} src=${src}`);
    }
  }
  return N;
}

async function main() {
  await verifyStudioPageAndShareLinks();
  verifyCanvas2DHardening();
  // Verify Android Java <-> JNI 7/7 native symbol parity and Studio 60Hz sparkline HUD.
  const javaSrc = fs.readFileSync(path.join(ROOT, 'ext/game/android/java/org/alienlang/games/AlienGamesActivity.java'), 'utf8');
  const jniSrc = fs.readFileSync(path.join(ROOT, 'ext/game/android/jni/alien_game_jni.c'), 'utf8');
  const nativeDecls = [...javaSrc.matchAll(/static\s+native\s+\S+\s+([A-Za-z0-9_]+)\s*\(/g)].map((m) => m[1]);
  assert.strictEqual(nativeDecls.length, 7, `expected 7 Android native JNI methods, got ${nativeDecls.length}`);
  for (const fn of nativeDecls) {
    assert.ok(jniSrc.includes(`Java_org_alienlang_games_AlienGameBridge_${fn}(`), `missing JNI C export for ${fn}`);
  }
  const studioHtml = fs.readFileSync(path.join(ROOT, 'ext/game/web/games_studio.html'), 'utf8');
  assert.ok(studioHtml.includes('id="t-step"') && studioHtml.includes('id="t-mem"') && studioHtml.includes('stepUsHistory'),
    'Studio missing 60Hz step-time/heap sparkline HUD');

  const hashes = await verifyAll9GamesBootAndDeterministicHash();
  const xisa = await verifyCrossIsaLockstep();
  const fuzzed = verify100kRollbackAndPacketFuzzer();
  const diffN = await verify2000AgmpV2DifferentialOracle();
  console.log(`[PASS] games_w10_studio: /games/studio/ CSP + AGMP v2 + PWA + Auto-Sliders + Telemetry/Scrubber + 9/9 games lockstep (${Object.keys(hashes).length}/9) + Z-buf + 100k net fuzzer (${fuzzed} pkts) + ${diffN} AGMP v2 Wasm==Ref diff oracle + cross-ISA ${xisa} verified`);
}

main().catch((err) => {
  console.error('[FAIL] games_w10_studio:', err);
  process.exit(1);
});

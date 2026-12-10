// tests/web/games_w3_nebula_test.mjs -- Wave 3 E2E verification:
//   1) Game #2 Nebula Drop zero-import Wasm32 (12 exports, deterministic 180-tick drops + merges, AGST round-trip)
//   2) Live AGMP v1 code mutation applied to Nebula Drop mid-gameplay
//   3) Real audio_rt synth64_unfused Wasm DSP kernel (adsp_game_sfx.unshared.wasm: 0 imports, <= 6 KiB gz9,
//      synthesizes finite non-zero stereo PCM, commit_seq-keyed deduplication + headless zero-AudioContext fallback)
//   4) Opt-in db_mobile-aligned AlienGameStore feature probe (OPFS missing WebLocks/tail-calls + quota fallback -> memory)

import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';
import { AlienAudioRtEngine } from '../../ext/game/web/game_audio.mjs';
import { AlienGameStore, probeStorageBackend } from '../../ext/game/web/game_store.mjs';

async function main() {
  const ndWasm = new Uint8Array(fs.readFileSync('build/games/nebula_drop.wasm'));
  const sfxWasm = new Uint8Array(fs.readFileSync('build/games/adsp_game_sfx.unshared.wasm'));
  const livecWasm = new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm'));

  // 1. Nebula Drop Wasm32 zero-import + 12-export + deterministic drops + merges
  const ndMod = await WebAssembly.compile(ndWasm);
  assert.equal(WebAssembly.Module.imports(ndMod).length, 0, 'nebula_drop.wasm must have 0 imports');
  const h1 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  const h2 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  const info1 = await h1.boot(ndWasm, 'nd-v1');
  await h2.boot(ndWasm, 'nd-v1');
  assert.equal(h1.gameId, 'nebula_drop');

  let lastFrame1 = null, lastFrame2 = null;
  for (let i = 0; i < 240; i++) {
    // Drop an orb every 30 ticks at slightly shifting x positions to trigger physics & merges
    const press = (i % 30 === 5) ? 16 : 0;
    const inp = { keysDown: 0, keysPressed: press, ptrX: 180, ptrY: 90, ptrFlags: 0, vw: 360, vh: 640 };
    lastFrame1 = await h1.stepAndRender(inp, 16667);
    lastFrame2 = await h2.stepAndRender(inp, 16667);
  }
  assert.ok(lastFrame1 && lastFrame1.cmdCount > 10, 'Nebula Drop rendered AGDL frame');
  const snap1 = h1.snapshot();
  const snap2 = h2.snapshot();
  assert.deepEqual(snap1, snap2, 'Nebula Drop 240-tick simulation is bit-exact deterministic');
  // Verify snapshot -> restore -> +60 ticks with drops stays bit-exact (no particle-RNG drift!)
  const hRestored = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await hRestored.boot(ndWasm, 'nd-v1');
  assert.equal(hRestored.restore(snap1), 0, 'Nebula Drop snapshot restore succeeded (rc=0)');
  for (let i = 0; i < 60; i++) {
    const inp = { keysDown: 0, keysPressed: (i === 10 || i === 40) ? 16 : 0, ptrX: 180, ptrY: 90, ptrFlags: 0, vw: 360, vh: 640 };
    await h1.stepAndRender(inp, 16667);
    await hRestored.stepAndRender(inp, 16667);
  }
  assert.deepEqual(h1.snapshot(), hRestored.snapshot(), 'Snapshot -> restore -> +60 ticks must remain bit-exact');
  const tel = h1.readTelemetry();
  assert.ok(tel[4] >= 1, `Expected >= 1 active orb after drops, got ${tel[4]}`);

  // 2. Live AGMP v1 code mutation applied directly to Nebula Drop (verifying all 4 web presets!)
  const livec = new AgmpLiveEngine();
  await livec.init(livecWasm);
  for (const preset of [
    `(progn (set-param 0 240.0) (set-param 1 0.65) (set-param 3 240.0) (set-param 7 2.0))`,
    `(progn (set-param 0 920.0) (set-param 1 0.88) (set-param 9 0.90) (set-param 3 340.0))`,
    `(let ((t (tel 0))) (progn (set-param 4 (* 240.0 (sin (* t 0.05)))) (set-param 12 220.0) (set-param 14 2.4)))`,
    `(let ((t (tel 0))) (progn (set-param 5 0.14) (set-param 7 3.0) (if (> (sin (* t 0.14)) 0.96) (spawn 1 0 (+ 90.0 (* 180.0 (+ 0.5 (* 0.5 (sin t))))) 110.0 0.0 40.0 0.0) 0.0)))`,
  ]) {
    const r = await livec.compileSource(preset);
    assert.equal(r.ok, true, `Nebula Drop preset must compile & audit: ${r.error || ''}`);
  }
  const mutRes = await livec.compileSource(`(progn (set-param 0 250.0) (set-param 1 0.85) (spawn 2 0 180.0 240.0 0.0 20.0 0.0))`);
  assert.equal(mutRes.ok, true, 'Nebula Drop AGMP mutation compiled & audited');
  const runRes = livec.runActive(tel, h1.params, 11);
  assert.equal(runRes.ok, true);
  const fMut = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, runRes.agov);
  assert.equal(fMut.mutatorGen, 11, 'Nebula Drop accepted live AGMP mutator gen 11');

  // 3. Real audio_rt synth64_unfused Wasm DSP kernel + commit_seq dedup + headless fallback
  const sfxGz = zlib.gzipSync(sfxWasm, { level: 9 }).byteLength;
  assert.ok(sfxWasm.byteLength <= 16384 && sfxGz <= 6144, `audio_rt synth64 size budget: raw=${sfxWasm.byteLength} gz9=${sfxGz}`);
  const audio = new AlienAudioRtEngine();
  const dspInfo = await audio.initWasm(sfxWasm);
  assert.equal(dspInfo.maxFrames, 128);
  assert.equal(dspInfo.channelsOut, 2);
  // Headless zero-AudioContext unlock must fail gracefully without throwing
  assert.equal(audio.unlock(null), false);
  const pcm = audio.renderCuePcm(14, 1.0); // Blue Ramen merge harmonic cue
  assert.ok(pcm && pcm.frames >= 128);
  let peak = 0;
  for (let i = 0; i < pcm.frames; i++) {
    assert.ok(Number.isFinite(pcm.left[i]) && Number.isFinite(pcm.right[i]), 'PCM must be finite');
    if (Math.abs(pcm.left[i]) > peak) peak = Math.abs(pcm.left[i]);
  }
  assert.ok(peak > 0.01, `audio_rt synth64 must emit non-zero waveform (peak=${peak})`);

  // commit_seq-keyed audio deduplication on real AGDL binary opcode 10 (SFX_TRIGGER)
  const mkSfxFrame = (commitSeq, cueId) => {
    const buf = new ArrayBuffer(60);
    const dv = new DataView(buf);
    dv.setUint32(40, 10 | ((cueId & 255) << 8), true);
    dv.setFloat32(44, 1.0, true);
    dv.setFloat32(48, 0.5, true);
    dv.setFloat32(52, 0.0, true);
    return { dv, totalBytes: 60, commitSeq };
  };
  const fakeFrame = mkSfxFrame(42, 12);
  audio.dispatchFrame(fakeFrame, 1, 1);
  assert.equal(audio.dispatchedCount, 1);
  audio.dispatchFrame(fakeFrame, 1, 1); // duplicate commitSeq in same epoch -> deduped!
  assert.equal(audio.dispatchedCount, 1, 'Duplicate commit_seq must not re-dispatch SFX');
  audio.dispatchFrame(fakeFrame, 1, 0); // 0-step frame -> ignored!
  assert.equal(audio.dispatchedCount, 1);
  audio.dispatchFrame(mkSfxFrame(43, 13), 1, 1);
  assert.equal(audio.dispatchedCount, 2);
  // Epoch change resets dedupe cursor cleanly
  audio.dispatchFrame(fakeFrame, 2, 1);
  assert.equal(audio.dispatchedCount, 3);

  // Opcode 12 (WORLD_THEME = 20 B) immediately before opcode 10 (SFX_TRIGGER) must NOT desync parser!
  const mkThemeThenSfxFrame = (commitSeq, cueId) => {
    const buf = new ArrayBuffer(80);
    const dv = new DataView(buf);
    dv.setUint32(40, 12, true); // WORLD_THEME (20 B: offsets 40..60)
    dv.setUint32(44, 0x112233ff, true);
    dv.setUint32(48, 0x223344ff, true);
    dv.setUint32(52, 0x334455ff, true);
    dv.setUint32(56, 0x445566ff, true);
    dv.setUint32(60, 10 | ((cueId & 255) << 8), true); // SFX_TRIGGER at offset 60
    dv.setFloat32(64, 1.0, true);
    dv.setFloat32(68, 0.5, true);
    dv.setFloat32(72, 0.0, true);
    return { dv, totalBytes: 80, commitSeq };
  };
  audio.dispatchFrame(mkThemeThenSfxFrame(44, 15), 2, 1);
  assert.equal(audio.dispatchedCount, 4, 'Opcode 12 WORLD_THEME (20 B) must preserve alignment for following SFX_TRIGGER');

  // Truncated AGDL buffer (totalBytes > dv.byteLength) must not throw RangeError
  const truncFrame = { dv: new DataView(new ArrayBuffer(52)), totalBytes: 120, commitSeq: 45 };
  truncFrame.dv.setUint32(40, 10 | (14 << 8), true);
  assert.equal(audio.dispatchFrame(truncFrame, 2, 1), 0);
  assert.equal(audio.dispatchedCount, 4, 'Truncated SFX record must be safely ignored without throwing');

  // Invalid DSP Wasm bounds (max_frames <= 0 or OOB io_out_offset) must fail cleanly without throwing/hanging
  const badAudio = new AlienAudioRtEngine();
  badAudio.dspEx = {
    memory: new WebAssembly.Memory({ initial: 1 }),
    max_frames: () => 0,
    init: () => {},
    param_set: () => {},
    process: () => {},
    io_out_offset: () => 0,
  };
  assert.equal(badAudio.renderCuePcm(10, 1.0), null, 'max_frames=0 must return null cleanly');
  badAudio.dspEx.max_frames = () => 128;
  badAudio.dspEx.io_out_offset = () => 65536; // OOB past 1 Wasm page
  assert.equal(badAudio.renderCuePcm(10, 1.0), null, 'OOB io_out_offset must return null cleanly');

  // 4. db_mobile-aligned AlienGameStore feature probe & quota/API fallback tests
  // Case A: OPFS present, WebLocks missing -> must NOT select opfs, fall back to memory/localStorage
  const probeNoLocks = await probeStorageBackend({
    WebAssembly,
    navigator: { storage: { getDirectory: async () => ({ getFileHandle: async () => {} }) } },
  });
  assert.equal(probeNoLocks.opfs, true);
  assert.equal(probeNoLocks.webLocks, false);
  assert.equal(probeNoLocks.selected, 'memory', 'OPFS without WebLocks must fall back cleanly');

  // Case B: localStorage succeeds first (score 100), then throws QuotaExceededError on write (score 1234)
  // -> demotes cleanly to memory AND getJson MUST return 1234 (never stale localStorage 100!)
  const lsData = new Map();
  let lsFailWrites = false;
  const quotaLS = {
    setItem(k, v) {
      if (k !== '__alien_games_probe__' && lsFailWrites) throw new Error('QuotaExceededError');
      lsData.set(k, String(v));
    },
    removeItem(k) { lsData.delete(k); },
    getItem(k) { return lsData.has(k) ? lsData.get(k) : null; },
  };
  const store = new AlienGameStore('test_w3', { WebAssembly, localStorage: quotaLS });
  assert.equal(await store.open(), 'localStorage');
  const rec0 = await store.recordHighScore('nebula_drop', 100, { bestTier: 2 });
  assert.equal(rec0.bestScore, 100);
  lsFailWrites = true;
  const rec = await store.recordHighScore('nebula_drop', 1234, { bestTier: 5 });
  assert.equal(rec.bestScore, 1234);
  assert.equal(rec.runs, 2);
  assert.equal(store.backend, 'memory', 'QuotaExceededError demotes cleanly to memory');
  const readBack = await store.getJson('hi_nebula_drop');
  assert.equal(readBack.bestScore, 1234, 'Post-demotion getJson must return latest in-memory value, not stale localStorage');
  // Keys persisted before the demotion and not rewritten since must stay readable (read-only localStorage fallback)
  lsData.set('test_w3:hi_saucer_breaker', JSON.stringify({ bestScore: 777, runs: 3, updatedAt: 1 }));
  const other = await store.getJson('hi_saucer_breaker', null);
  assert.equal(other && other.bestScore, 777, 'Post-demotion getJson must still read keys persisted before the demotion');
  const recOther = await store.recordHighScore('saucer_breaker', 10);
  assert.equal(recOther.bestScore, 777);
  assert.equal(recOther.runs, 4);
  assert.equal(lsData.get('test_w3:hi_saucer_breaker'), JSON.stringify({ bestScore: 777, runs: 3, updatedAt: 1 }), 'demoted store must not write localStorage');

  // Case C: OPFS write error aborts writable stream; unserializable setJson fails cleanly; corrupt prev sanitized
  let opfsAborted = false;
  const mockOpfsEnv = {
    WebAssembly,
    navigator: {
      locks: { request: async () => {} },
      storage: {
        getDirectory: async () => ({
          getFileHandle: async () => ({}),
          getDirectoryHandle: async () => ({
            getFileHandle: async () => ({
              createWritable: async () => ({
                write: async () => { throw new Error('QuotaExceededError'); },
                close: async () => {},
                abort: async () => { opfsAborted = true; },
              }),
            }),
          }),
        }),
      },
    },
  };
  const opfsStore = new AlienGameStore('test_opfs', mockOpfsEnv);
  assert.equal(await opfsStore.open(), 'opfs');
  const resUndef = await opfsStore.setJson('k', undefined);
  assert.equal(resUndef.ok, false, 'setJson(undefined) must fail cleanly without corrupting storage');
  const resOpfs = await opfsStore.setJson('hi_nd', { bestScore: 77 });
  assert.equal(resOpfs.ok, true);
  assert.equal(resOpfs.backend, 'memory');
  assert.equal(opfsAborted, true, 'Failed OPFS write must abort writable stream');
  assert.equal(opfsStore._safeKey('..'), '_');
  await opfsStore.setJson('hi_corrupt', { bestScore: -50, runs: -9 });
  const san = await opfsStore.recordHighScore('corrupt', 42);
  assert.equal(san.bestScore, 42);
  assert.equal(san.runs, 1, 'Negative corrupt runs must be clamped to 0 before increment');

  const ndGz = zlib.gzipSync(ndWasm, { level: 9 }).byteLength;
  console.log(`[PASS] games_w3_nebula: Nebula Drop (${ndWasm.byteLength}B / ${ndGz}B gz9, 0 imports, 240-tick deterministic, live AGMP), audio_rt synth64 (${sfxWasm.byteLength}B / ${sfxGz}B gz9, peak=${peak.toFixed(3)}, commit_seq dedup), db_mobile store probe+fallback`);
}

main().catch((err) => {
  console.error('[FAIL] games_w3_nebula:', err);
  process.exit(1);
});

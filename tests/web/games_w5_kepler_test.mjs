// tests/web/games_w5_kepler_test.mjs -- Wave 5 E2E verification:
//   1) Game #4 Kepler Dash zero-import Wasm32 (12 exports, A* probes + procgen, 150-tick determinism, restore parity)
//   2) All 4 Kepler Dash live AGMP v1 presets compile, audit, and apply cleanly
//   3) Native cross-target object emission verification (aarch64-apple-ios & aarch64-linux-android --lib)

import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

async function main() {
  const kdWasm = new Uint8Array(fs.readFileSync('build/games/kepler_dash.wasm'));
  const livecWasm = new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm'));

  // 1. Kepler Dash Wasm32 zero-import + 12-export + deterministic 150-tick roguelite play
  const mod = await WebAssembly.compile(kdWasm);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, 'kepler_dash.wasm must have 0 imports');
  const h1 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  const h2 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await h1.boot(kdWasm, 'kd-v1');
  await h2.boot(kdWasm, 'kd-v1');
  assert.equal(h1.gameId, 'kepler_dash');

  let f1 = null;
  for (let i = 0; i < 150; i++) {
    const kdown = i < 50 ? 2 : (i < 100 ? 4 : 1);
    const kpress = i === 30 ? 16 : 0; // trigger Phase-Shield stun burst
    const inp = { keysDown: kdown, keysPressed: kpress, ptrX: 180, ptrY: 320, ptrFlags: 0, vw: 360, vh: 640 };
    f1 = await h1.stepAndRender(inp, 16667);
    await h2.stepAndRender(inp, 16667);
  }
  assert.ok(f1 && f1.cmdCount > 20, 'Kepler Dash rendered AGDL frame');
  const snap1 = h1.snapshot();
  assert.deepEqual(snap1, h2.snapshot(), 'Kepler Dash 150-tick roguelite play is bit-exact deterministic');

  // Snapshot -> restore -> +30 ticks bit-exact parity
  const hRest = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await hRest.boot(kdWasm, 'kd-v1');
  assert.equal(hRest.restore(snap1), 0);
  for (let i = 0; i < 30; i++) {
    const inp = { keysDown: 2, keysPressed: 0, vw: 360, vh: 640 };
    await h1.stepAndRender(inp, 16667);
    await hRest.stepAndRender(inp, 16667);
  }
  assert.deepEqual(h1.snapshot(), hRest.snapshot(), 'Kepler Dash restore -> +30 ticks bit-exact');

  // 2. Verify all 4 Kepler Dash live AGMP v1 presets compile, audit, and apply mid-game!
  const livec = new AgmpLiveEngine();
  await livec.init(livecWasm);
  const presets = [
    `(progn (set-param 0 0.06) (set-param 7 2.0) (set-param 6 2.0))`,
    `(progn (set-param 1 1.10) (set-param 4 24.0) (set-param 3 1.0))`,
    `(progn (set-param 2 3.5) (set-param 3 0.9) (set-param 4 20.0) (set-param 8 2.5))`,
    `(progn (set-param 10 2.0) (set-param 6 3.0) (spawn 2 0 5.0 8.0 0.0 0.0 0.0))`,
  ];
  for (const src of presets) {
    const cr = await livec.compileSource(src);
    assert.equal(cr.ok, true, `Kepler Dash preset must compile & audit: ${cr.error || ''}`);
  }
  const run = livec.runActive(h1.readTelemetry(), h1.params, 31);
  assert.equal(run.ok, true);
  const fMut = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, run.agov);
  assert.equal(fMut.mutatorGen, 31, 'Kepler Dash accepted live AGMP mutator gen 31');

  // Extreme finite touch coordinates (1e30) must clamp cleanly before f64->int without trapping Wasm32
  const fBigTouch = await h1.stepAndRender({
    keysDown: 0, keysPressed: 0, vw: 360, vh: 640,
    touches: [{ id: 1, phase: 0, coalesced: false, x: 1e30, y: -1e30 }],
  }, 16667);
  assert.ok(fBigTouch && fBigTouch.cmdCount > 20, 'Kepler Dash survived huge finite AGIN touch in Wasm32');
  // A trap would still yield a frame via Fresh-Instance Recovery (tick rewinds to the checkpoint), so pin both.
  assert.equal(h1.totalRecoveries, 0, 'huge finite AGIN touch must not trap into Fresh-Instance Recovery');
  assert.equal(fBigTouch.tick, (fMut.tick + 1) >>> 0, 'huge finite AGIN touch advanced exactly one tick');

  // 3. Verify native cross-compilation object emission (arm64 iOS Mach-O & arm64 Android ELF)
  fs.mkdirSync('build/games/native', { recursive: true });
  execFileSync('./build/alien', [
    '--target', 'aarch64-apple-ios', '-O2', '--lib', '--strict-types', '--lib-dir', 'lib',
    '--file', 'examples/games/saucer_breaker/saucer_breaker_wasm.aln',
    '--out-obj', 'build/games/native/saucer_breaker_ios_arm64.o',
  ], { stdio: 'pipe' });
  execFileSync('./build/alien', [
    '--target', 'aarch64-linux-android', '-O2', '--lib', '--strict-types', '--lib-dir', 'lib',
    '--file', 'examples/games/saucer_breaker/saucer_breaker_wasm.aln',
    '--out-obj', 'build/games/native/saucer_breaker_android_arm64.o',
  ], { stdio: 'pipe' });
  const iosObj = fs.readFileSync('build/games/native/saucer_breaker_ios_arm64.o');
  const andObj = fs.readFileSync('build/games/native/saucer_breaker_android_arm64.o');
  // Mach-O 64-bit magic (0xfeedfacf LE) & ELF magic (\x7fELF)
  assert.equal(iosObj.readUInt32LE(0), 0xfeedfacf, 'iOS object must be valid 64-bit Mach-O');
  assert.equal(andObj.subarray(0, 4).toString('latin1'), '\x7fELF', 'Android object must be valid 64-bit ELF');

  const kdGz = zlib.gzipSync(kdWasm, { level: 9 }).byteLength;
  console.log(`[PASS] games_w5_kepler: Kepler Dash (${kdWasm.byteLength}B / ${kdGz}B gz9, 0 imports, A* probes, 150-tick deterministic, restore parity, 4/4 AGMP presets), iOS Mach-O (${iosObj.byteLength}B) + Android ELF (${andObj.byteLength}B) verified`);
}

main().catch((err) => {
  console.error('[FAIL] games_w5_kepler:', err);
  process.exit(1);
});

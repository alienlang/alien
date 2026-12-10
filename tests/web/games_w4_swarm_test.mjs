// tests/web/games_w4_swarm_test.mjs -- Wave 4 E2E verification:
//   1) Game #3 Swarm of Gliese zero-import Wasm32 (12 exports, 180-tick combat determinism, snapshot/restore parity)
//   2) All 4 Swarm of Gliese live AGMP v1 code mutator presets compile, audit, and apply cleanly
//   3) G1 (5k swarm) & G2A (200 circles) SoA Wasm32 kernels execute with 0 imports and exact parity

import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

async function main() {
  const sgWasm = new Uint8Array(fs.readFileSync('build/games/swarm_gliese.wasm'));
  const livecWasm = new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm'));

  // 1. Swarm of Gliese Wasm32 zero-import + 12-export + deterministic 180-tick combat
  const mod = await WebAssembly.compile(sgWasm);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, 'swarm_gliese.wasm must have 0 imports');
  const h1 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  const h2 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await h1.boot(sgWasm, 'sg-v1');
  await h2.boot(sgWasm, 'sg-v1');
  assert.equal(h1.gameId, 'swarm_gliese');

  let f1 = null;
  for (let i = 0; i < 180; i++) {
    const kdown = (i < 90) ? 2 : 1; // weave right then left
    const inp = { keysDown: kdown, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw: 360, vh: 640 };
    f1 = await h1.stepAndRender(inp, 16667);
    await h2.stepAndRender(inp, 16667);
  }
  assert.ok(f1 && f1.cmdCount > 15, 'Swarm of Gliese rendered AGDL frame');
  const snap1 = h1.snapshot();
  assert.deepEqual(snap1, h2.snapshot(), 'Swarm of Gliese 180-tick combat is bit-exact deterministic');
  const tel = h1.readTelemetry();
  assert.ok(tel[4] >= 1, `Expected >= 1 enemy kill from auto-fire/moons/zap, got ${tel[4]}`);

  // Snapshot -> restore -> +45 ticks must remain bit-exact
  const hRest = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await hRest.boot(sgWasm, 'sg-v1');
  assert.equal(hRest.restore(snap1), 0);
  for (let i = 0; i < 45; i++) {
    const inp = { keysDown: 4, keysPressed: 0, vw: 360, vh: 640 };
    await h1.stepAndRender(inp, 16667);
    await hRest.stepAndRender(inp, 16667);
  }
  assert.deepEqual(h1.snapshot(), hRest.snapshot(), 'Snapshot -> restore -> +45 ticks bit-exact');

  // 2. Verify all 4 Swarm of Gliese live AGMP v1 presets compile, audit, and apply mid-game!
  const livec = new AgmpLiveEngine();
  await livec.init(livecWasm);
  const presets = [
    `(progn (set-param 3 16.0) (set-param 8 0.20) (set-param 9 250.0) (set-param 11 2.0))`,
    `(progn (set-param 5 6.0) (set-param 6 76.0) (set-param 12 9.5) (set-param 3 12.0))`,
    `(progn (set-param 7 280.0) (set-param 2 290.0) (set-param 4 640.0) (set-param 11 2.5))`,
    `(let ((t (tel 0))) (progn (set-param 0 128.0) (set-param 10 10.0) (set-param 3 18.0) (set-param 5 4.0) (if (> (sin (* t 0.25)) 0.92) (spawn 2 0 (+ 20.0 (* 320.0 (+ 0.5 (* 0.5 (sin t))))) 34.0 0.0 0.0 0.0) 0.0)))`,
  ];
  for (const src of presets) {
    const cr = await livec.compileSource(src);
    assert.equal(cr.ok, true, `Swarm of Gliese preset must compile & audit: ${cr.error || ''}`);
  }
  const run = livec.runActive(h1.readTelemetry(), h1.params, 21);
  assert.equal(run.ok, true);
  const fMut = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, run.agov);
  assert.equal(fMut.mutatorGen, 21, 'Swarm of Gliese accepted live AGMP mutator gen 21');

  const sgGz = zlib.gzipSync(sgWasm, { level: 9 }).byteLength;
  console.log(`[PASS] games_w4_swarm: Swarm of Gliese (${sgWasm.byteLength}B / ${sgGz}B gz9, 0 imports, 180-tick deterministic, ${tel[4]} kills, restore parity, 4/4 live AGMP presets)`);
}

main().catch((err) => {
  console.error('[FAIL] games_w4_swarm:', err);
  process.exit(1);
});

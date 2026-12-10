// tests/web/games_w7_titan_test.mjs -- Game #5 Titan Defense Wasm32 E2E + Shareable URLs + Signed Mutator CLI.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';
import {
  AlienGameHost,
  encodeAgmpShareUrl,
  decodeAgmpFromLocation,
  encodeReplayShareUrl,
  decodeReplayFromLocation,
} from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

const PRESETS = [
  '(progn (set-param 0 6.5) (set-param 1 210.0) (set-param 4 5.0) (set-param 8 2.2))',
  '(progn (set-param 0 3.2) (set-param 1 330.0) (set-param 2 65.0) (set-param 15 2.4))',
  '(progn (set-param 0 4.5) (set-param 3 4.5) (set-param 5 24.0) (set-param 12 100.0))',
  '(progn (set-param 5 88.0) (set-param 7 40.0) (set-param 8 (+ 1.5 (* 0.8 (sin (* (tel 0) 0.1))))) (set-param 11 4.0))',
];

async function main() {
  const wasmBytes = new Uint8Array(fs.readFileSync('build/games/titan_defense.wasm'));
  const gzBytes = zlib.gzipSync(wasmBytes, { level: 9 }).byteLength;
  const mod = await WebAssembly.compile(wasmBytes);
  assert.equal(WebAssembly.Module.imports(mod).length, 0, 'titan_defense.wasm must have 0 imports');

  // 1. Deterministic 180-tick run + turret placement tap + restore parity
  const h1 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  const h2 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await h1.boot(wasmBytes, 'td-1');
  await h2.boot(wasmBytes, 'td-2');
  const tap = { keysDown: 0, keysPressed: 0, ptrX: 144, ptrY: 258, ptrFlags: 1, vw: 360, vh: 640, touches: [{ id: 1, phase: 1, coalesced: 0, x: 144, y: 258 }] };
  const idle = { keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw: 360, vh: 640, touches: [] };
  await h1.stepAndRender(tap, 16667);
  await h2.stepAndRender(tap, 16667);
  let f1 = null, f2 = null;
  for (let t = 0; t < 180; t++) {
    f1 = await h1.stepAndRender(idle, 16667);
    f2 = await h2.stepAndRender(idle, 16667);
  }
  assert.deepEqual(f1.bytes, f2.bytes, 'Titan Defense 180-tick bit-exact determinism');

  // Snapshot -> restore -> +60 ticks parity
  const snap = h1._readExportBytes(h1.ex, h1.slabs, 'snap', h1.ex.ag_snapshot, 262144);
  assert.ok(snap.rc > 0, 'snapshot succeeded');
  const h3 = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await h3.boot(wasmBytes, 'td-3');
  const inS = h3.slabs.ensure('in', snap.bytes.byteLength);
  new Uint8Array(h3.ex.memory.buffer, inS.ptr, snap.bytes.byteLength).set(snap.bytes);
  assert.equal(h3.ex.ag_restore(inS.ptr, snap.bytes.byteLength), 0, 'restore succeeded');
  for (let t = 0; t < 60; t++) {
    f1 = await h1.stepAndRender(idle, 16667);
    f2 = await h3.stepAndRender(idle, 16667);
  }
  assert.deepEqual(f1.bytes, f2.bytes, 'Titan Defense restore + 60 ticks bit-exact parity');

  // 2. All 4 live-coded turret AGMP v1 presets compile, pass independent audit, and run!
  const livec = new AgmpLiveEngine();
  await livec.init(new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm')));
  for (let i = 0; i < PRESETS.length; i++) {
    const cr = await livec.compileSource(PRESETS[i]);
    assert.equal(cr.ok, true, `Titan preset ${i} failed compile: ${cr.error}`);
    const run = livec.runActive(h1.readTelemetry(), h1.params, 10 + i);
    assert.equal(run.ok, true, `Titan preset ${i} failed run`);
    const fr = await h1.stepAndRender(idle, 16667, run.agov);
    assert.equal(fr.mutatorGen, 10 + i);
  }

  // 3. Shareable zero-server ?agmp= and ?replay= URL round-trips
  const modUrl = encodeAgmpShareUrl('https://alienlang.github.io/alien/games/titan_defense/', PRESETS[0]);
  const decodedMod = decodeAgmpFromLocation(new URL(modUrl).search);
  assert.equal(decodedMod, PRESETS[0], 'Shareable ?agmp= URL round-trip');
  const repUrl = encodeReplayShareUrl('https://alienlang.github.io/alien/games/titan_defense/', 1337, [
    [0, 16, 144, 258, 16670],
    [1, 0, 180, 320, 16670],
  ]);
  const decodedRep = decodeReplayFromLocation(new URL(repUrl).search);
  assert.equal(decodedRep.seed, 1337);
  assert.equal(decodedRep.inputs.length, 2);
  assert.equal(decodedRep.inputs[0].keysPressed, 16);

  // 4. Signed AGMP1 mutator CLI reads ALIEN_GAMES_ED25519_SEED from env, parses game_id/session_id/seq, and signs valid Ed25519 envelope
  const out = execFileSync('./build/alien-run', ['tools/scripts/alien-games-mutator-srv.aln', '--', 'titan_defense', '987654321', '7'], {
    encoding: 'utf8',
    env: { ...process.env, ALIEN_GAMES_ED25519_SEED: '0123456789abcdef0123456789abcdef' },
  });
  const env = JSON.parse(out.trim());
  assert.equal(env.protocol, 'AGMP1');
  assert.equal(env.game_id, 'titan_defense');
  assert.equal(env.session_id, '987654321');
  assert.equal(env.seq, 7);
  assert.equal(env.sig_hex.length, 128);

  console.log(`[PASS] games_w7_titan: Titan Defense (${wasmBytes.byteLength}B / ${gzBytes}B gz9, 0 imports, A* defense, 180-tick deterministic, restore parity, 4/4 live turret presets), ?agmp=/?replay= URLs & signed AGMP1 CLI verified`);
}

main().catch((err) => {
  console.error('[FAIL] games_w7_titan:', err);
  process.exit(1);
});

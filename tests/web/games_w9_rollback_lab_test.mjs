#!/usr/bin/env node
// tests/web/games_w9_rollback_lab_test.mjs -- Headless E2E verification for:
//   1. AlienRollbackSession + SimulatedNetworkLink (100 ms latency, 15% packet loss)
//      on real compiled plasma_rift.wasm & hyperion_3d.wasm -> proves real rollbacks,
//      maxResimSteps <= 16 (Lean 4 G-P5 invariant), monotonic confirmedTick, and
//      100% BIT-EXACT AGST v1 snapshot convergence after packet drain!
//   2. AudioWorklet & reactive mutator-gen audio_rt module syntax/export checks.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AlienRollbackSession, SimulatedNetworkLink, hashBytes32 } from '../../ext/game/web/game_rollback_net.mjs';
import { AlienAudioRtEngine } from '../../ext/game/web/game_audio.mjs';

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

async function main() {
  const r2d = await verifyRollbackConvergence('plasma_rift', path.join(SITE, 'plasma_rift/plasma_rift.wasm'));
  const r3d = await verifyRollbackConvergence('hyperion_3d', path.join(SITE, 'hyperion_3d/hyperion_3d.wasm'));

  // Verify AudioWorklet asset & reactive synthwave API
  const workletSrc = fs.readFileSync(path.join(SITE, 'assets/game_audio_worklet.mjs'), 'utf8');
  assert.ok(workletSrc.includes("registerProcessor('alien-audio-rt'"), 'AudioWorklet processor missing');
  const au = new AlienAudioRtEngine();
  const sfxBytes = new Uint8Array(fs.readFileSync(path.join(SITE, 'assets/adsp_game_sfx.unshared.wasm')));
  await au.initWasm(sfxBytes);
  au.setMusicEnabled(true);
  au.setMutatorGen(1);
  assert.equal(au.musicEnabled, true);
  assert.equal(au.lastMutatorGen, 1);

  console.log(`[PASS] games_w9_rollback_lab: Plasma Rift (${r2d.totalRb} rollbacks, max=${r2d.maxResim}<=16, ${r2d.dropped} drops, bit-exact 0x${r2d.hash.toString(16)}) + Hyperion 3D (${r3d.totalRb} rollbacks, max=${r3d.maxResim}<=16, bit-exact 0x${r3d.hash.toString(16)}) + AudioWorklet verified`);
}

main().catch((err) => { console.error('[FAIL] games_w9_rollback_lab:', err); process.exit(1); });

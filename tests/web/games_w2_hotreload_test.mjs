// tests/web/games_w2_hotreload_test.mjs -- Wave 2 E2E tests:
// - In-browser AGMP v1 live compiler + independent auditor + live Saucer Breaker mutation
// - Fuel exhaustion fail-closed (-10) & adversarial Wasm audit rejections
// - §5.1 Hot-Reload + 120-tick probation + rollback + single pendingCandidate coalescing
// - R14-3 (> 2 MiB candidate & > 16 MiB wasmCache budget rejection before probation)
// - R15-1 (pre-swap old.ag_snapshot non-trapping failure aborts reload keeping old intact)
// - R15-2 (opt-in production replay ring cap trimming at checkpoint boundary)

import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {
  AlienGameHost,
  AG_ERR_LIMIT,
  AG_MAX_RELOAD_WASM_BYTES,
  AG_PROBATION_TICKS,
  encodeAgin,
} from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_WASM = path.join(ROOT, 'build', 'games', 'saucer_breaker.wasm');
const LIVEC_WASM = path.join(ROOT, 'build', 'games', 'alien_games_livec.wasm');

async function main() {
  const gameBytes = new Uint8Array(fs.readFileSync(GAME_WASM));
  const livecBytes = new Uint8Array(fs.readFileSync(LIVEC_WASM));

  // 1. Test AgmpLiveEngine compile -> audit -> execute -> live game AGOV injection
  const livec = new AgmpLiveEngine();
  assert.equal(await livec.init(livecBytes), 1);

  const mutSrc = `(mutate
    (let ((combo (tel 4)) (t (tel 0)))
      (set-param 0 (clamp (+ 300.0 (* combo 25.0)) 200.0 460.0))
      (set-param 4 (* (sin (* t 0.1)) 60.0))
      (spawn 1 0 180.0 420.0 -140.0 -260.0 0.0)
      (fx 1 4121044479 180.0 420.0 16.0)))`;
  const cRes = await livec.compileSource(mutSrc);
  assert.equal(cRes.ok, true, `AGMP compile failed: ${cRes.error}`);
  assert.ok(cRes.wasmBytes.byteLength > 100 && cRes.wasmBytes.byteLength < 8192);
  assert.equal(livec.auditRawWasm(cRes.wasmBytes), 0, 'Compiled mutator must pass independent audit');

  // Negative audit test: Wasm binary containing Import section (id=2) must be rejected
  const badImp = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 2, 1, 0, 0, 0, 0, 0, 0]);
  assert.ok(livec.auditRawWasm(badImp) < 0, 'Auditor must reject Wasm binary with Import section');

  // Fuel exhaustion test: nested repeat > 250,000 fuel must cleanly return -10 (AG_ERR_FUEL)
  const exhaustSrc = `(repeat 500 (repeat 500 1.0))`;
  const exComp = await livec.compileSource(exhaustSrc);
  assert.equal(exComp.ok, true, 'Fuel-exhaustion test program should compile');
  const exRun = livec.runActive(new Float64Array(64), new Float64Array(64), 1);
  assert.equal(exRun.ok, false);
  assert.equal(exRun.code, -10, `Expected AG_ERR_FUEL (-10), got ${exRun.code}`);

  // Recompile valid mutator & inject into live Saucer Breaker host
  assert.equal((await livec.compileSource(mutSrc)).ok, true);
  const host = new AlienGameHost({ seed: 20261209, vw: 360, vh: 640, replayEnabled: true });
  await host.boot(gameBytes, 'sb-v1');
  // Launch orb
  await host.stepAndRender(encodeAgin({ keysDown: 4, keysPressed: 4, vw: 360, vh: 640 }), 16667);
  const tel = host.readTelemetry();
  const runRes = livec.runActive(tel, host.params, 42);
  assert.equal(runRes.ok, true);
  assert.equal(runRes.agov.byteLength, 528 + 48 + 32, 'Expected 528 + 1 spawn (48) + 1 fx (32) = 608 B AGOV');
  const fMut = await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667, runRes.agov);
  assert.equal(fMut.mutatorGen, 42, 'Game must adopt live AGMP mutator gen=42');

  // 2. R14-3: reject candidate > 2 MiB AND reject candidate exceeding 16 MiB wasmCache budget
  const hugeCand = new Uint8Array(AG_MAX_RELOAD_WASM_BYTES + 16);
  const rHuge = await host.hotReload(hugeCand, 'huge-cand');
  assert.equal(rHuge.ok, false);
  assert.equal(rHuge.code, AG_ERR_LIMIT, 'R14-3: > 2 MiB candidate must be rejected with AG_ERR_LIMIT');
  assert.equal(host.lifecycleState, 'running');

  // Fill wasmCache with pinned dummy entries near 16 MiB cap to test active+candidate rejection
  const dummyChunk = new Uint8Array(15 * 1024 * 1024 + 900 * 1024);
  host.wasmCache.set('pinned-test-pad', { bytes: dummyChunk, refCount: 1 });
  const rCap = await host.hotReload(gameBytes, 'sb-over-cache-cap');
  assert.equal(rCap.ok, false);
  assert.equal(rCap.code, AG_ERR_LIMIT, 'R14-3: active+candidate > 16 MiB must be rejected before probation');
  assert.equal(host.lifecycleState, 'running');
  host.wasmCache.delete('pinned-test-pad');

  // 3. R15-1: pre-swap old.ag_snapshot non-trapping failure aborts reload keeping old intact in same epoch
  const origEx = host.ex;
  host.ex = { ...origEx, ag_snapshot: () => -1 };
  const tickBefore = host.lastTick;
  const rSnapFail = await host.hotReload(gameBytes, 'sb-v2-aborted');
  host.ex = origEx;
  assert.equal(rSnapFail.ok, false);
  assert.equal(host.lifecycleState, 'running', 'R15-1: non-trapping pre-swap snapshot failure must keep old running');
  assert.equal(host.activeExecCid, 'sb-v1');
  assert.equal(host.lastTick, tickBefore);

  // 4. §5.1 Hot-Reload + single pendingCandidate coalescing + 120-tick probation commit
  const rSwap = await host.hotReload(gameBytes, 'sb-v2');
  assert.equal(rSwap.ok, true);
  assert.equal(host.lifecycleState, 'probation');
  assert.equal(host.activeExecCid, 'sb-v2');
  // Submit two candidates during probation -> single pendingCandidate slot coalesces to latest ('sb-v4')
  const q1 = await host.hotReload(gameBytes, 'sb-v3');
  const q2 = await host.hotReload(gameBytes, 'sb-v4');
  assert.equal(q1.queued, true);
  assert.equal(q2.queued, true);
  assert.equal(host.pendingCandidate.execCid, 'sb-v4', 'Single pendingCandidate slot must coalesce to latest');

  // Step 120 healthy ticks -> sb-v2 commits and immediately transitions into sb-v4 probation
  for (let i = 0; i < AG_PROBATION_TICKS; i++) {
    const f = await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
    assert.ok(f);
  }
  assert.equal(host.activeExecCid, 'sb-v4', 'Pending coalesced candidate sb-v4 must launch after sb-v2 probation');
  assert.equal(host.lifecycleState, 'probation');

  // 5. Probation fault -> automatic rollback to sb-v2 pre-swap snapshot & replay rewind
  const logLenBeforeFault = host.probation.prevLogCursor;
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  host.ex = { ...host.ex, ag_step: () => -1 }; // inject fault during probation
  const fRollback = await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.ok(fRollback, 'Probation fault must roll back cleanly');
  assert.equal(host.lifecycleState, 'running');
  assert.equal(host.activeExecCid, 'sb-v2', 'Must roll back to previous verified exec_cid sb-v2');
  assert.equal(host.rollbackCount, 1);
  assert.equal(host.replayRecords.length, logLenBeforeFault, 'Rollback must rewind replay log to pre-swap cursor');
  assert.equal(host.wasmCache.has('sb-v4'), false, 'Failed probation candidate must be released from wasmCache');

  // 6. R15-2: verify replay ring trim at verified checkpoint boundary preserves cursor & refCount
  host.replayBytes = 8 * 1024 * 1024 + 64; // force ring trim on next tick
  const cpBefore = host.checkpoint;
  assert.ok(cpBefore.logCursor > 0);
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.checkpoint.logCursor, 0, 'R15-2: replay ring trim must re-anchor checkpoint logCursor to 0');
  assert.ok(host.wasmCache.get('sb-v2').refCount >= 2, 'R15-2: active & checkpoint execCid refCount preserved');

  host.destroy();
  assert.equal(host.wasmCache.size, 0);

  console.log(
    `[PASS] games_w2_hotreload: livec AGMP compile (${cRes.totalMs.toFixed(2)} ms), audit reject, fuel -10, ` +
    `probation commit + coalescing + rollback, R14-3, R15-1, R15-2 all verified`
  );
}

main().catch((err) => {
  console.error('[FAIL] games_w2_hotreload:', err);
  process.exit(1);
});

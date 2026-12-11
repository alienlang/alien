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
  AG_ERR_BAD_INPUT,
  AG_ERR_LIMIT,
  AG_MAX_RELOAD_WASM_BYTES,
  AG_PROBATION_TICKS,
  encodeAgin,
  validateAgdl,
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

  // 7. Regression tests: AGMP eval/wasm parity, >12-digit wrap rejection, worker boundary fail-closed,
  //    probation tick-regression/jump defense, rollback param restore, execCid collision, negative SPRITE_QUAD/RING_GLOW
  assert.equal((await livec.compileSource('(set-param 0 1152921504606846976)')).ok, false, '2^60 literal must be rejected');
  assert.equal((await livec.compileSource('(set-param 0 (repeat 3 42.0))')).ok, true);
  let pr = livec.runActive(new Float64Array(64), new Float64Array(64), 7);
  assert.equal(pr.ok, true);
  assert.equal(new DataView(pr.agov.buffer).getFloat64(16, true), 0.0, 'repeat must return 0.0 matching agmp_eval');
  assert.equal((await livec.compileSource('(set-param 0 (clamp 5.0 10.0 2.0))')).ok, true);
  pr = livec.runActive(new Float64Array(64), new Float64Array(64), 8);
  assert.equal(new DataView(pr.agov.buffer).getFloat64(16, true), 0.0, 'clamp(lo>hi) must return 0.0 matching agmp_eval');
  assert.equal((await livec.compileSource('(set-param 0 (clamp (clamp 7.0 1.0 5.0) (clamp 2.0 0.0 3.0) (clamp 6.0 1.0 4.0)))')).ok, true);
  pr = livec.runActive(new Float64Array(64), new Float64Array(64), 9);
  assert.equal(new DataView(pr.agov.buffer).getFloat64(16, true), 4.0, 'nested clamp must preserve outer lo/hi');
  assert.equal((await livec.compileSource('(set-param 0 (cos 1000000.0))')).ok, true);
  pr = livec.runActive(new Float64Array(64), new Float64Array(64), 10);
  assert.ok(Math.abs(new DataView(pr.agov.buffer).getFloat64(16, true) - Math.cos(1000000.0)) < 1e-5, 'cos(1e6) precision');
  assert.equal(livec.runActive(new Float64Array(10), new Float64Array(64), 1).ok, false, 'short telemetry rejected');
  assert.equal(livec.auditRawWasm(new Uint8Array(0)), -2, 'empty wasm rejected');

  // Auditor pins: callee fuel resets, helper call fan-out, i32 fuel-wrap/carry guards, and all non-equivalent walker/section guards
  const advWasm = {
    bypass_reset_count: '0061736d0100000001060160017f017f030a090000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500080a6d09040020000b040020000b040020000b040020000b040020000b040020000b040020000b0a004190a10f240020000b3d01017f4190a10f24000340230041016b2400230041004c044041760f0b200141016a210120014180ade2044f044020010f0b200010071a0c000b41000b',
    bypass_dag_count: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a9b03081500410028020041016a21004100200036020020000b3600200010001a200010001a200010001a200010001a200010001a200010001a200010001a200010001a200010001a200010001a20000b3600200010011a200010011a200010011a200010011a200010011a200010011a200010011a200010011a200010011a200010011a20000b3600200010021a200010021a200010021a200010021a200010021a200010021a200010021a200010021a200010021a200010021a20000b3600200010031a200010031a200010031a200010031a200010031a200010031a200010031a200010031a200010031a200010031a20000b3600200010041a200010041a200010041a200010041a200010041a200010041a200010041a200010041a200010041a200010041a20000b3600200010051a200010051a200010051a200010051a200010051a200010051a200010051a200010051a200010051a200010051a20000b3900200010061a200010061a200010061a200010061a200010061a200010061a200010061a200010061a200010061a200010061a41002802000b',
    reset_in_loop: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4c08040020000b040020000b040020000b040020000b040020000b040020000b040020000b27004190a10f24000340230041016b2400230041004c044041760f0b4190a10f24000c000b41000b',
    fuel_in_if: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4b08040020000b040020000b040020000b040020000b040020000b040020000b040020000b26004190a10f2400034020000440230041016b2400230041004c044041760f0b0b0c000b41000b',
    fuel_negative_w: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4608040020000b040020000b040020000b040020000b040020000b040020000b040020000b21004190a10f240003402300417f6b2400230041004c044041760f0b0c000b41000b',
    fuel_cmp_eq: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4608040020000b040020000b040020000b040020000b040020000b040020000b040020000b21004190a10f24000340230041036b24002300410046044041760f0b0c000b41000b',
    helper_sets_g0: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a5108040020000b08002000240020000b040020000b040020000b040020000b040020000b040020000b28004190a10f24000340230041016b2400230041004c044041760f0b4190a10f10011a0c000b41000b',
    reset_too_big: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2f08040020000b040020000b040020000b040020000b040020000b040020000b040020000b0a004191a10f240041000b',
    uleb32_overflow: '0061736d0100000001060160017f017f0309080000000000000000050801018180808010100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2908040020000b040020000b040020000b040020000b040020000b040020000b040020000b040020000b',
    sleb32_bad_top: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2d08040020000b040020000b040020000b040020000b040020000b040020000b040020000b08004180808080380b',
    sleb64_bad_10th: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a3508040020000b040020000b040020000b040020000b040020000b040020000b040020000b100042808080808080808080021a41000b',
    params17_nonexp: '0061736d01000000011b0260017f017f60117f7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f7f017f030a090000000000000000010504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4009040020000b040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b',
    export_helper: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500030a3b08040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b',
    immutable_g1: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0041000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2908040020000b040020000b040020000b040020000b040020000b040020000b040020000b040020000b',
    depth59: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070adb0108040020000b040020000b040020000b040020000b040020000b040020000b040020000bb50100024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400240024002400b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b41000b',
    else_in_block: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2d08040020000b040020000b040020000b040020000b040020000b040020000b040020000b08000240050b41000b',
    user_set_g1: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2d08040020000b040020000b040020000b040020000b040020000b040020000b040020000b08002000240141000b',
    three_resets: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a3b08040020000b040020000b040020000b040020000b040020000b040020000b040020000b16004190a10f24004190a10f24004190a10f240041000b',
    br_too_deep: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2e08040020000b040020000b040020000b040020000b040020000b040020000b040020000b090002400c020b41000b',
    trailing_after_end: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2c08040020000b040020000b040020000b040020000b040020000b040020000b040020000b070020000b20000b',
    mem_max17: '0061736d0100000001060160017f017f03090800000000000000000504010101110617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2908040020000b040020000b040020000b040020000b040020000b040020000b040020000b040020000b',
    user_set_g2_nonzero: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a2d08040020000b040020000b040020000b040020000b040020000b040020000b040020000b08004128240241000b',
    self_call_user: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a3108040020000b040020000b040020000b040020000b040020000b040020000b040020000b0c004190a10f2400200010070b',
    wrap_entry_w250k: '0061736d0100000001060160017f017f030b0a000000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500090a6e0a040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b1d0023004190a10f6b2400230041004c044041760f0b200010071a20000b14004190a10f2400200010081a200010081a20000b',
    carry_check_before_reset: '0061736d0100000001060160017f017f03090800000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500070a4308040020000b040020000b040020000b040020000b040020000b040020000b040020000b1e0023004190a10f6b2400230041004c044041760f0b4190a10f240020000b',
    carry_call_before_reset: '0061736d0100000001060160017f017f030a090000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500080a4b09040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b0f00200010071a4190a10f240020000b',
    carry_cond_reset: '0061736d0100000001060160017f017f030a090000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500080a5009040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b1400410004404190a10f24000b200010071a20000b',
    fueled_callee_reset: '0061736d0100000001060160017f017f030a090000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500080a6809040020000b040020000b040020000b040020000b040020000b040020000b040020000b1c00230041016b2400230041004c044041760f0b4190a10f240020000b26004190a10f24000340230041016b2400230041004c044041760f0b200010071a0c000b41000b',
    unfueled_user_dag: '0061736d0100000001060160017f017f030d0c0000000000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d7574617465000b0aa3010c040020000b040020000b040020000b040020000b040020000b040020000b040020000b11004100410028020041016a36020020000b1800200010071a200010071a200010071a200010071a20000b1800200010081a200010081a200010081a200010081a20000b1800200010091a200010091a200010091a200010091a20000b21004190a10f24002000100a1a2000100a1a2000100a1a2000100a1a41002802000b',
  };
  for (const [k, h] of Object.entries(advWasm)) {
    assert.equal(livec.auditRawWasm(Uint8Array.from(Buffer.from(h, 'hex'))), -2, `auditor must reject ${k}`);
  }
  const posFueledDag = '0061736d0100000001060160017f017f03100f0000000000000000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d7574617465000e0ac2040f040020000b040020000b040020000b040020000b040020000b040020000b040020000b2700230041016b2400230041004c044041760f0b410028020041016a21004100200036020020000b4800230041016b2400230041004c044041760f0b200010071a200010071a200010071a200010071a200010071a200010071a200010071a200010071a200010071a200010071a20000b4800230041016b2400230041004c044041760f0b200010081a200010081a200010081a200010081a200010081a200010081a200010081a200010081a200010081a200010081a20000b4800230041016b2400230041004c044041760f0b200010091a200010091a200010091a200010091a200010091a200010091a200010091a200010091a200010091a200010091a20000b4800230041016b2400230041004c044041760f0b2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a2000100a1a20000b4800230041016b2400230041004c044041760f0b2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a2000100b1a20000b4800230041016b2400230041004c044041760f0b2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a2000100c1a20000b3f004190a10f24002000100d1a2000100d1a2000100d1a2000100d1a2000100d1a2000100d1a2000100d1a2000100d1a2000100d1a2000100d1a41002802000b';
  assert.equal(livec.auditRawWasm(Uint8Array.from(Buffer.from(posFueledDag, 'hex'))), 0, 'fueled user-function DAG must pass audit');
  const posEntryW4096 = '0061736d0100000001060160017f017f030b0a000000000000000000000504010101100617047f014190a10f0b7f0141000b7f0141000b7f0141000b071802066d656d6f727902000b61676d705f6d757461746500090a6d0a040020000b040020000b040020000b040020000b040020000b040020000b040020000b1600230041016b2400230041004c044041760f0b20000b1c0023004180206b2400230041004c044041760f0b200010071a20000b14004190a10f2400200010081a200010081a20000b';
  assert.equal(livec.auditRawWasm(Uint8Array.from(Buffer.from(posEntryW4096, 'hex'))), 0, 'entry fuel check of w=4096 must pass audit');
  // Helper fan-out caps: helper calls cost no fuel, so f0 <= 256 B, f1..f6 <= 512 B with <= 8 calls each,
  // and <= 1,024 helper calls per user function (boundary pins; the compiler emits <= 5 calls per helper)
  const fanUleb = (v) => { const o = []; do { let x = v & 0x7f; v >>>= 7; if (v) x |= 0x80; o.push(x); } while (v); return o; };
  const fanFn = (code) => { const body = [0, ...code, 0x0b]; return [...fanUleb(body.length), ...body]; };
  const fanSec = (id, p) => [id, ...fanUleb(p.length), ...p];
  const fanLg0 = [0x20, 0x00];
  const fanNops = (n) => new Array(n).fill(0x01);
  const fanCalls = (t, n) => [...fanLg0, ...new Array(n).fill([0x10, t]).flat()];
  const fanMod = (f0, f1, f7) => Uint8Array.from([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0,
    ...fanSec(1, [1, 0x60, 1, 0x7f, 1, 0x7f]), ...fanSec(3, [8, 0, 0, 0, 0, 0, 0, 0, 0]), ...fanSec(5, [1, 1, 1, 16]),
    ...fanSec(6, [4, 0x7f, 1, 0x41, 0x90, 0xa1, 0x0f, 0x0b, 0x7f, 1, 0x41, 0, 0x0b, 0x7f, 1, 0x41, 0, 0x0b, 0x7f, 1, 0x41, 0, 0x0b]),
    ...fanSec(7, [2, 6, ...Buffer.from('memory'), 2, 0, 11, ...Buffer.from('agmp_mutate'), 0, 7]),
    ...fanSec(10, [8, ...[f0, f1, fanLg0, fanLg0, fanLg0, fanLg0, fanLg0, f7].map(fanFn).flat()])]);
  const fanCases = [
    ['helper_8calls', fanLg0, fanCalls(0, 8), fanCalls(1, 1), 0],
    ['helper_9calls', fanLg0, fanCalls(0, 9), fanCalls(1, 1), -2],
    ['f0_256B', [...fanLg0, ...fanNops(252)], fanLg0, fanCalls(1, 1), 0],
    ['f0_257B', [...fanLg0, ...fanNops(253)], fanLg0, fanCalls(1, 1), -2],
    ['f1_512B', fanLg0, [...fanCalls(0, 1), ...fanNops(506)], fanCalls(1, 1), 0],
    ['f1_513B', fanLg0, [...fanCalls(0, 1), ...fanNops(507)], fanCalls(1, 1), -2],
    ['user_1024_helper_calls', fanLg0, fanLg0, fanCalls(0, 1024), 0],
    ['user_1025_helper_calls', fanLg0, fanLg0, fanCalls(0, 1025), -2],
  ];
  for (const [k, f0, f1, f7, want] of fanCases) {
    assert.equal(livec.auditRawWasm(fanMod(f0, f1, f7)), want, `helper fan-out cap pin ${k}`);
  }
  // Memarg align <= 3: align bit 6 (0x40) is the multi-memory memidx flag, so the engine reads one more ULEB than an
  // MVP walk; the hidden-loop module runs an unfueled loop that the walker saw as i32.const + i64.mul
  const mmLoop = [0x42, 5, 0x41, 0, 0x29, 0x43, 0, 2, 0x7c, 0x41, 0, 0x28, 0x42, 0, 0x41, 3, 0x7e,
    0x0c, 0, 0x0b, 0x1a, 0x1a, 0x1a, 0x41, 0];
  const mmCases = [
    ['align3', [0x41, 0, 0x29, 3, 0, 0x1a, ...fanLg0], 0],
    ['align4', [0x41, 0, 0x29, 4, 0, 0x1a, ...fanLg0], -2],
    ['multi_memory_hidden_loop', mmLoop, -2],
  ];
  for (const [k, f7, want] of mmCases) {
    assert.equal(livec.auditRawWasm(fanMod(fanLg0, fanLg0, f7)), want, `memarg align pin ${k}`);
  }
  // R472 livec Wasm32 parser stack-overflow & auditor loop-credit DoS pins
  const fc1 = [0x23, 0, 0x41, 1, 0x6b, 0x24, 0, 0x23, 0, 0x41, 0, 0x4c, 0x04, 0x40, 0x41, 0x76, 0x0f, 0x0b];
  const lpHead = [0x41, 0x90, 0xa1, 0x0f, 0x24, 0, 0x03, 0x40, ...fc1];
  const lpTail = [0x0c, 0, 0x0b, 0x41, 0];
  assert.equal(livec.auditRawWasm(fanMod(fanLg0, fanCalls(0, 8), [...lpHead, ...fanCalls(1, 2), 0x1a, ...lpTail])), -2,
    'R472: loop calling helper twice per w=1 fuel must be rejected');
  assert.equal(livec.auditRawWasm(fanMod(fanLg0, fanCalls(0, 8),
    [...lpHead, 0x41, 0, 0x04, 0x40, ...fc1, ...fc1, 0x0b, ...fanCalls(1, 2), 0x1a, ...lpTail])), -2,
    'R472: dead-if fuel credit spoof inside loop must be rejected');
  assert.equal(livec.auditRawWasm(fanMod(fanLg0, fanLg0, [...lpHead, ...fanNops(50), ...lpTail])), -2,
    'R472: loop inline opcode flood per w=1 fuel must be rejected');
  const let200 = await livec.compileSource('(let (' + '(a 1)'.repeat(200) + ') a)');
  assert.equal(let200.ok, false, 'R472: 200 let bindings rejected');
  assert.equal(let200.code, -2, 'R472: 200 let bindings must reject cleanly (-2) without Wasm trap (-1)');
  const sin28 = await livec.compileSource('(sin '.repeat(28) + '(tel 0)' + ')'.repeat(28));
  assert.equal(sin28.ok, true, 'R472: depth-28 nested sin must compile without Wasm32 shadow-stack trap');
  const repSin24 = await livec.compileSource('(repeat 5 ' + '(sin '.repeat(24) + '(tel 0)' + ')'.repeat(24) + ')');
  assert.equal(repSin24.ok, true, 'R472: deep nested repeat(sin^24) must compile & pass amortized audit');
  // sin/cos must be bit-identical to agmp_eval (game.core/ag-sin-core), not merely close
  assert.equal((await livec.compileSource('(mutate (set-param 0 (sin 4.0)) (set-param 1 (sin 123456.789)) (set-param 2 (cos -777.25)) (set-param 3 (sin 999999.5)))')).ok, true);
  pr = livec.runActive(new Float64Array(64), new Float64Array(64), 11);
  const sinBits = ['bfe837b9ddd91901', 'bfeff50e4d1af0ad', 'bfd28ea73a56e84f', 'bfe833357b0b0ce8'];
  for (let i = 0; i < 4; i++) {
    assert.equal(new DataView(pr.agov.buffer).getBigUint64(16 + 8 * i, true).toString(16), sinBits[i], `sin/cos param ${i} must match agmp_eval bits`);
  }
  // repeat must charge 2 fuel/iter (1000*100*(2+1)=300000 > 250000 -> -10, whereas 1 fuel/iter would pass)
  assert.equal((await livec.compileSource('(repeat 1000 (repeat 100 1.0))')).ok, true);
  pr = livec.runActive(new Float64Array(64), new Float64Array(64), 12);
  assert.equal(pr.ok, false, 'nested repeat must exhaust 250k fuel with 2-fuel loop charge');
  assert.equal(pr.code, -10, 'nested repeat must return AG_ERR_FUEL (-10)');
  // AgmpLiveEngine boundary pins: non-string source, oversize compile output, tiny memory, bad AGOV magic, short AGOV len
  assert.equal((await livec.compileSource(12345)).code, -2, 'non-string source rejected');
  const savedLivecEx = livec.ex;
  livec.ex = { ...savedLivecEx, agmp_livec_compile: () => livec.outCap + 1 };
  assert.equal((await livec.compileSource('(set-param 0 1.0)')).code, -4, 'oversize compile len rejected');
  livec.ex = savedLivecEx;
  const savedMut = livec.activeMutInst;
  // Valid AGOV magic/version at 1024 so only the memory-size and length guards can reject (W04/W06)
  const agovHdr = (buf) => { const d = new DataView(buf); d.setUint32(1024, 0x564f4741, true); d.setUint16(1028, 1, true); return buf; };
  livec.activeMutInst = { exports: { memory: { buffer: agovHdr(new ArrayBuffer(4096)) }, agmp_mutate: () => 528 } };
  assert.equal(livec.runActive(new Float64Array(64), new Float64Array(64), 13).code, -7, 'tiny mutator memory rejected');
  livec.activeMutInst = { exports: { memory: { buffer: agovHdr(new ArrayBuffer(8192)) }, agmp_mutate: () => 16 } };
  assert.equal(livec.runActive(new Float64Array(64), new Float64Array(64), 14).code, -7, 'short AGOV length rejected');
  const fakeBuf = new ArrayBuffer(8192);
  livec.activeMutInst = { exports: { memory: { buffer: fakeBuf }, agmp_mutate: () => 528 } };
  assert.equal(livec.runActive(new Float64Array(64), new Float64Array(64), 15).code, -7, 'bad AGOV magic rejected');
  livec.activeMutInst = savedMut;
  // Probation tick-regression must roll back immediately (never commit on tick 1!)
  const p0Saved = host.params[0];
  assert.equal((await host.hotReload(gameBytes, 'sb-tick-regress')).ok, true);
  assert.ok(host.readTelemetry() instanceof Float64Array, 'readTelemetry must work during probation');
  assert.ok(host.snapshot() instanceof Uint8Array, 'snapshot must work during probation');
  const colRes = await host.hotReload(new Uint8Array([0, 1, 2, 3]), 'sb-v2');
  assert.equal(colRes.ok, false);
  assert.equal(colRes.code, AG_ERR_BAD_INPUT, 'execCid collision during probation must reject immediately');
  host.setParam(0, 415.0);
  const origR = host.ex.ag_render;
  host.ex = {
    ...host.ex,
    ag_render: (ptr, cap) => {
      const n = origR(ptr, cap);
      if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, 0, true);
      return n;
    },
  };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'running', 'Regressed tick during probation must roll back');
  assert.equal(host.activeExecCid, 'sb-v2', 'Must revert to sb-v2 on regressed tick');
  assert.equal(host.params[0], p0Saved, 'Probation rollback must restore pre-swap params');
  assert.equal(host.paramsDirty, false, 'Probation rollback must clear paramsDirty');

  // Probation tick jump (+200 in 1 step) must NOT commit before 120 real healthy host steps
  assert.equal((await host.hotReload(gameBytes, 'sb-tick-jump')).ok, true);
  const origR2 = host.ex.ag_render;
  const startT = host.probation.startTick;
  host.ex = {
    ...host.ex,
    ag_render: (ptr, cap) => {
      const n = origR2(ptr, cap);
      if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (startT + 200) >>> 0, true);
      return n;
    },
  };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'probation', 'Single-step tick jump must not bypass 120-tick probation');

  // Probation wraparound delta (>= 0x80000000) must NOT commit even at healthyTicks == 120
  host.probation.healthyTicks = 119;
  host.lastTick = (startT - 10) >>> 0;
  host.ex = {
    ...host.ex,
    ag_render: (ptr, cap) => {
      const n = origR2(ptr, cap);
      if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (startT - 5) >>> 0, true);
      return n;
    },
  };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'probation', 'Wrapped probTickDelta >= 0x80000000 must not commit');
  host.ex = { ...host.ex, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'running', 'Faulted probation candidate must revert to running');

  // Steady-state backward tick must NOT overwrite verified checkpoint; running fault must restore cp.params
  const cpTickSaved = host.checkpoint.tick;
  const cpParam0Saved = host.checkpoint.params[0];
  const origR3 = host.ex.ag_render;
  host.ex = {
    ...host.ex,
    ag_render: (ptr, cap) => {
      const n = origR3(ptr, cap);
      if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (cpTickSaved - 1) >>> 0, true);
      return n;
    },
  };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.checkpoint.tick, cpTickSaved, 'Backward tick in running state must not overwrite checkpoint');
  host.setParam(0, cpParam0Saved + 77.0);
  host.ex = { ...host.ex, ag_render: origR3, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'running', 'Running fault must recover from checkpoint');
  assert.equal(host.params[0], cpParam0Saved, 'Checkpoint recovery must restore saved checkpoint params');

  // validateAgdl must reject negative dimensions on SPRITE_QUAD (op=9) and RING_GLOW (op=8)
  const badQuad = new ArrayBuffer(40 + 36);
  const qdv = new DataView(badQuad);
  qdv.setUint32(0, 0x4c444741, true);
  qdv.setUint16(4, 1, true); qdv.setUint16(6, 0, true);
  qdv.setUint32(8, 1, true); qdv.setUint32(12, 76, true);
  qdv.setUint32(16, 360, true); qdv.setUint32(20, 640, true);
  qdv.setUint32(28, 1, true); qdv.setUint32(40, 9, true);
  qdv.setFloat32(44, 100, true); qdv.setFloat32(48, 100, true);
  qdv.setFloat32(52, -10, true); qdv.setFloat32(56, 20, true);
  assert.equal(validateAgdl(new Uint8Array(badQuad)), null, 'Negative SPRITE_QUAD width must be rejected');

  const badRing = new ArrayBuffer(40 + 28);
  const rdv = new DataView(badRing);
  rdv.setUint32(0, 0x4c444741, true);
  rdv.setUint16(4, 1, true); rdv.setUint16(6, 0, true);
  rdv.setUint32(8, 1, true); rdv.setUint32(12, 68, true);
  rdv.setUint32(16, 360, true); rdv.setUint32(20, 640, true);
  rdv.setUint32(28, 1, true); rdv.setUint32(40, 8, true);
  rdv.setFloat32(44, 100, true); rdv.setFloat32(48, 100, true);
  rdv.setFloat32(52, -5, true); rdv.setFloat32(56, 10, true);
  assert.equal(validateAgdl(new Uint8Array(badRing)), null, 'Negative RING_GLOW radius must be rejected');

  // _revertProbation catch path must release prevExecCid and clear activeExecCid on fatal rollback error
  assert.equal((await host.hotReload(gameBytes, 'sb-revert-catch')).ok, true);
  host.wasmCache.get('sb-v2').bytes = new Uint8Array([0, 1, 2, 3]);
  host.ex = { ...host.ex, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host.lifecycleState, 'halted', 'Corrupt rollback target must halt host');
  assert.equal(host.activeExecCid, null, 'Failed rollback must clear activeExecCid');
  assert.equal(host.wasmCache.get('sb-v2').refCount, 1, 'Failed rollback must release prevExecCid refCount');

  host.destroy();
  assert.equal(host.wasmCache.size, 0);

  // A fault before the first periodic checkpoint must restore the boot checkpoint's params (H15)
  const host2 = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 });
  await host2.boot(gameBytes, 'sb-boot-cp');
  const bootP0 = host2.params[0];
  host2.setParam(0, bootP0 + 55.0);
  host2.ex = { ...host2.ex, ag_step: () => -1 };
  await host2.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  assert.equal(host2.lifecycleState, 'running', 'Fault right after boot must recover from the boot checkpoint');
  assert.equal(host2.params[0], bootP0, 'Boot checkpoint recovery must restore boot params');
  host2.destroy();
  console.log(
    `[PASS] games_w2_hotreload: livec AGMP compile (${cRes.totalMs.toFixed(2)} ms), audit reject, fuel -10, ` +
    `probation commit + coalescing + rollback, R14-3, R15-1, R15-2 all verified`
  );
}

main().catch((err) => {
  console.error('[FAIL] games_w2_hotreload:', err);
  process.exit(1);
});

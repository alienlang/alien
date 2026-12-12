// bench/games/bench_g4.mjs -- G4 Compile & Live Hot-Reload Benchmarks (Section 9.1, L-r15a).
// Measures:
//   G4A: Cold/warm Wasm32 compile latency of Saucer Breaker (-O1 dev tier, -O2 release tier)
//   G4B: Headless Node AGMP v1 live-edit compile -> audit -> instantiate -> execute -> AGDL frame generation
//        across 100 submitted edits with OBS_WINDOW_MS = 250 ms (excludes browser Worker IPC & display RAF,
//        reporting all-submitted fractions and cutoff_cohort=null) with zero synthetic durations.

import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { AlienGameHost, encodeAgin } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const ALIEN_BIN = path.join(ROOT, 'build', 'alien');
const GAME_ENTRY = path.join(ROOT, 'examples', 'games', 'saucer_breaker', 'saucer_breaker_wasm.aln');
const GAME_WASM = path.join(ROOT, 'build', 'games', 'saucer_breaker.wasm');
const LIVEC_WASM = path.join(ROOT, 'build', 'games', 'alien_games_livec.wasm');
const OUT_JSON = path.join(ROOT, 'bench', 'games', 'results_g4.json');

const OBS_WINDOW_MS = 250.0;

function percentile(sorted, p, totalSubmitted) {
  const rank = Math.ceil((p / 100) * totalSubmitted) - 1;
  if (rank < 0) return sorted[0] ?? 'not-reached (> 250 ms)';
  if (rank >= sorted.length) return 'not-reached (> 250 ms)';
  return Number(sorted[rank].toFixed(3));
}

function benchG4A(optFlag, runs = 5) {
  const tmpOut = path.join('/tmp', `g4a_${optFlag}_${process.pid}.wasm`);
  const times = [];
  let rawBytes = 0, gzBytes = 0;
  for (let i = 0; i < runs; i++) {
    const t0 = performance.now();
    execFileSync(ALIEN_BIN, [
      '--target', 'wasm32-web', optFlag, '--lib', '--strict-types',
      '--wasm-compact', '--wasm-strip', '--wasm-no-eh',
      '--wasm-min-pages', '16', '--wasm-max-pages', '512',
      '--lib-dir', 'lib', '--file', GAME_ENTRY, '--out-obj', tmpOut,
    ], { cwd: ROOT, stdio: 'pipe' });
    times.push(performance.now() - t0);
    if (i === runs - 1) {
      const buf = fs.readFileSync(tmpOut);
      rawBytes = buf.byteLength;
      gzBytes = zlib.gzipSync(buf, { level: 9 }).byteLength;
    }
  }
  try { fs.unlinkSync(tmpOut); } catch (_) {}
  times.sort((a, b) => a - b);
  return {
    opt: optFlag,
    runs,
    median_ms: Number(times[Math.floor(times.length / 2)].toFixed(2)),
    min_ms: Number(times[0].toFixed(2)),
    max_ms: Number(times[times.length - 1].toFixed(2)),
    raw_bytes: rawBytes,
    gzip9_bytes: gzBytes,
  };
}

async function benchG4B(submitted = 100) {
  const gameBytes = new Uint8Array(fs.readFileSync(GAME_WASM));
  const livecBytes = new Uint8Array(fs.readFileSync(LIVEC_WASM));
  const livec = new AgmpLiveEngine();
  await livec.init(livecBytes);
  const host = new AlienGameHost({ seed: 20261209, vw: 360, vh: 640 });
  await host.boot(gameBytes, 'g4b-game');
  await host.stepAndRender(encodeAgin({ keysDown: 4, keysPressed: 4, vw: 360, vh: 640 }), 16667);

  // Warmup 5 edits
  for (let w = 0; w < 5; w++) {
    const src = `(mutate (set-param 0 ${260 + w}.0) (fx 1 1592448255 180.0 540.0 12.0))`;
    const c = await livec.compileSource(src);
    const r = livec.runActive(host.readTelemetry(), host.params, w + 1);
    await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667, r.agov);
    void c;
  }

  const appliedDurations = [];
  let appliedWithin16 = 0;
  let appliedWithin25 = 0;
  let appliedWithin250 = 0;
  let neverApplied = 0;
  const compileOnly = [];

  for (let i = 0; i < submitted; i++) {
    const spd = 240 + (i % 40) * 5;
    const grav = -40 + (i % 20) * 8;
    const src = `(mutate
      (let ((combo (tel 4)) (t (tel 0)))
        (set-param 0 (clamp (+ ${spd}.0 (* combo 20.0)) 180.0 480.0))
        (set-param 4 (+ ${grav}.0 (* (sin (* t 0.1)) 25.0)))
        (fx 1 1592448255 180.0 520.0 14.0)))`;
    const t0 = performance.now();
    const c = await livec.compileSource(src);
    if (!c.ok) { neverApplied++; continue; }
    compileOnly.push(c.compileMs);
    const tel = host.readTelemetry();
    const r = livec.runActive(tel, host.params, 100 + i);
    if (!r.ok || !r.agov) { neverApplied++; continue; }
    const frame = await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667, r.agov);
    const totalMs = performance.now() - t0;
    if (!frame || frame.mutatorGen !== 100 + i || totalMs > OBS_WINDOW_MS) {
      neverApplied++;
      continue;
    }
    appliedDurations.push(totalMs);
    appliedWithin250++;
    if (totalMs <= 16.67) appliedWithin16++;
    if (totalMs <= 25.0) appliedWithin25++;
  }

  host.destroy();
  appliedDurations.sort((a, b) => a - b);
  compileOnly.sort((a, b) => a - b);

  return {
    obs_window_ms: OBS_WINDOW_MS,
    submitted_edits: submitted,
    applied_within_250ms: appliedWithin250,
    never_applied_count: neverApplied,
    applied_fraction_16_67ms_all_submitted: Number((appliedWithin16 / submitted).toFixed(4)),
    // Browser RAF + Worker cutoff cohort is unavailable in headless Node; report null explicitly.
    applied_fraction_16_67ms_cutoff_cohort: null,
    applied_fraction_25ms_all_submitted: Number((appliedWithin25 / submitted).toFixed(4)),
    applied_fraction_250ms_all_submitted: Number((appliedWithin250 / submitted).toFixed(4)),
    p50_ms: percentile(appliedDurations, 50, submitted),
    p95_ms: percentile(appliedDurations, 95, submitted),
    p99_ms: percentile(appliedDurations, 99, submitted),
    max_applied_ms: appliedDurations.length ? Number(appliedDurations[appliedDurations.length - 1].toFixed(3)) : 'not-reached (> 250 ms)',
    livec_compile_p50_ms: compileOnly.length ? percentile(compileOnly, 50, compileOnly.length) : null,
    livec_wasm_bytes: livecBytes.byteLength,
    livec_wasm_gzip9_bytes: zlib.gzipSync(livecBytes, { level: 9 }).byteLength,
  };
}

async function main() {
  const g4a_o1 = benchG4A('-O1', 5);
  const g4a_o2 = benchG4A('-O2', 5);
  const g4b = await benchG4B(100);
  const out = {
    schema: 'alien_games_g4_v1',
    timestamp_utc: new Date().toISOString(),
    runtime: `Node ${process.version}`,
    g4a_saucer_breaker_o1: g4a_o1,
    g4a_saucer_breaker_o2: g4a_o2,
    g4b_agmp_live_mutation: g4b,
  };
  if (!process.argv.includes('--no-write')) {
    fs.writeFileSync(OUT_JSON, JSON.stringify(out, null, 2) + '\n');
  }
  console.log(JSON.stringify(out, null, 2));
}

main().catch((err) => {
  console.error('[FAIL] bench_g4:', err);
  process.exit(1);
});

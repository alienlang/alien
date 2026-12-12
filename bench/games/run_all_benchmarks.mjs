// bench/games/run_all_benchmarks.mjs -- Consolidated AlienGames G1-G4 benchmark runner.
// Produces bench/games/results.json covering:
//   - G1: 5,000-entity swarm + 1,000 XP gems + 512 projectiles (Alien Wasm32 -O2 vs JS Float64Array on Node V8 & Bun JSC, vs Go Wasm)
//   - G2A: 200-circle deterministic settling & pairwise collisions (same comparators, < 1e-4 raw cross-engine parity)
//   - G3: Cold payload sizes (raw & gzip-9) across all showcase Wasm32 games, Web host, audio_rt synth64, livec, and Go Wasm
//   - G4: Full game Wasm32 compile & headless Node AGMP v1 live mutation latency (imported from bench_g4.mjs)

import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';

function gz9(filePath) {
  const b = fs.readFileSync(filePath);
  return { raw_bytes: b.byteLength, gzip9_bytes: zlib.gzipSync(b, { level: 9 }).byteLength };
}

function runJson(cmd, args) {
  const out = execFileSync(cmd, args, { encoding: 'utf8', maxBuffer: 8 * 1024 * 1024 });
  return JSON.parse(out);
}

function runGoWasm() {
  let goroot;
  try {
    goroot = execFileSync('go', ['env', 'GOROOT'], { encoding: 'utf8', stdio: 'pipe' }).trim();
  } catch (err) {
    if (err && err.code === 'ENOENT') return { status: 'SKIP', reason: 'go not found in PATH' };
    throw err;
  }
  const candidates = [
    `${goroot}/lib/wasm/wasm_exec.js`,
    `${goroot}/misc/wasm/wasm_exec.js`,
  ];
  const wasmExec = candidates.find((p) => fs.existsSync(p));
  if (!wasmExec) return { status: 'SKIP', reason: 'wasm_exec.js not found in GOROOT' };
  execFileSync('go', ['build', '-o', 'build/games/bench_go.wasm', 'bench/games/g1_g2_go.go'], {
    env: { ...process.env, GOOS: 'js', GOARCH: 'wasm' },
    stdio: 'pipe',
  });
  const code = `
const fs = require("fs");
require(process.argv[1]);
const go = new Go();
const b = fs.readFileSync("build/games/bench_go.wasm");
WebAssembly.instantiate(b, go.importObject).then(({ instance }) => {
  go.run(instance);
  setTimeout(() => {
    globalThis.goBenchG1(20);
    globalThis.goBenchG2(20);
    const s1 = [], s2 = [];
    let c1 = null, c2 = null;
    for (let r = 0; r < 7; r++) {
      const t0 = performance.now(); const v = globalThis.goBenchG1(300); s1.push(performance.now()-t0);
      if (c1 === null) c1 = v; else if (v !== c1) throw new Error("Go G1 non-deterministic");
    }
    for (let r = 0; r < 7; r++) {
      const t0 = performance.now(); const v = globalThis.goBenchG2(300); s2.push(performance.now()-t0);
      if (c2 === null) c2 = v; else if (v !== c2) throw new Error("Go G2 non-deterministic");
    }
    s1.sort((a,b)=>a-b); s2.sort((a,b)=>a-b);
    console.log(JSON.stringify({
      g1: { ticks: 300, runs: 7, median_ms: +s1[3].toFixed(3), us_per_tick: +(s1[3]*1000/300).toFixed(2), checksum: +c1.toFixed(4), checksum_raw: c1 },
      g2: { ticks: 300, runs: 7, median_ms: +s2[3].toFixed(3), us_per_tick: +(s2[3]*1000/300).toFixed(2), checksum: +c2.toFixed(4), checksum_raw: c2 }
    }));
    process.exit(0);
  }, 50);
});`;
  const goRes = JSON.parse(execFileSync('node', ['-e', code, wasmExec], { encoding: 'utf8' }));
  return normalizeGoResult(goRes, gz9('build/games/bench_go.wasm'));
}

function normalizeGoResult(goRes, payload) {
  if (!goRes || typeof goRes !== 'object' || Array.isArray(goRes) || Object.prototype.hasOwnProperty.call(goRes, 'status')) {
    throw new Error('Malformed Go child JSON payload');
  }
  return { status: 'PASS', payload, g1: goRes.g1, g2: goRes.g2 };
}

function pickRun(label, r, requireRange = false) {
  if (!r || typeof r !== 'object' || Array.isArray(r)) throw new Error(`${label} missing run record`);
  if (!Number.isInteger(r.ticks) || r.ticks !== 300) throw new Error(`${label} invalid ticks: ${r.ticks}`);
  if (!Number.isInteger(r.runs) || r.runs !== 7) throw new Error(`${label} invalid runs: ${r.runs}`);
  if (typeof r.median_ms !== 'number' || !Number.isFinite(r.median_ms) || r.median_ms <= 0) {
    throw new Error(`${label} invalid median_ms: ${r.median_ms}`);
  }
  if (typeof r.checksum_raw !== 'number' || !Number.isFinite(r.checksum_raw)) {
    throw new Error(`${label} invalid checksum_raw: ${r.checksum_raw}`);
  }
  const hasMin = Object.prototype.hasOwnProperty.call(r, 'min_ms');
  const hasMax = Object.prototype.hasOwnProperty.call(r, 'max_ms');
  if (hasMin !== hasMax) throw new Error(`${label} mismatched min_ms/max_ms presence`);
  if (requireRange && !hasMin) throw new Error(`${label} missing required min_ms/max_ms range`);
  if (hasMin) {
    if (typeof r.min_ms !== 'number' || !Number.isFinite(r.min_ms) ||
        typeof r.max_ms !== 'number' || !Number.isFinite(r.max_ms) ||
        !(0 < r.min_ms && r.min_ms <= r.median_ms && r.median_ms <= r.max_ms)) {
      throw new Error(`${label} invalid range: min=${r.min_ms} med=${r.median_ms} max=${r.max_ms}`);
    }
  }
  return {
    ticks: r.ticks,
    runs: r.runs,
    median_ms: r.median_ms,
    us_per_tick: +((r.median_ms * 1000) / r.ticks).toFixed(2),
    ...(hasMin ? { min_ms: r.min_ms, max_ms: r.max_ms } : {}),
    checksum: +r.checksum_raw.toFixed(4),
    checksum_raw: r.checksum_raw,
  };
}

function pickPair(label, p) {
  const al = pickRun(`${label} Alien`, p.alien_wasm_o2, true);
  const js = pickRun(`${label} JS`, p.js_float64array, true);
  return {
    alien_wasm_o2: al,
    js_float64array: js,
    speedup_alien_vs_js: +(js.median_ms / al.median_ms).toFixed(2),
  };
}

function pickG4A(label, r, expectedOpt) {
  if (!r || typeof r !== 'object' || Array.isArray(r) || r.opt !== expectedOpt) {
    throw new Error(`${label} invalid G4A opt: ${r && r.opt}`);
  }
  if (!Number.isInteger(r.runs) || r.runs !== 5) throw new Error(`${label} invalid runs: ${r.runs}`);
  if (typeof r.min_ms !== 'number' || typeof r.median_ms !== 'number' || typeof r.max_ms !== 'number' ||
      !Number.isFinite(r.min_ms) || !Number.isFinite(r.median_ms) || !Number.isFinite(r.max_ms) ||
      !(0 < r.min_ms && r.min_ms <= r.median_ms && r.median_ms <= r.max_ms)) {
    throw new Error(`${label} invalid G4A timings`);
  }
  if (!Number.isInteger(r.raw_bytes) || r.raw_bytes <= 0 || !Number.isInteger(r.gzip9_bytes) || r.gzip9_bytes <= 0) {
    throw new Error(`${label} invalid G4A byte counts`);
  }
  return {
    opt: r.opt,
    runs: r.runs,
    median_ms: r.median_ms,
    min_ms: r.min_ms,
    max_ms: r.max_ms,
    raw_bytes: r.raw_bytes,
    gzip9_bytes: r.gzip9_bytes,
  };
}

function pickG4B(r) {
  if (!r || typeof r !== 'object' || Array.isArray(r)) throw new Error('Invalid G4B record');
  const isFrac = (v) => typeof v === 'number' && Number.isFinite(v) && v >= 0 && v <= 1;
  const isPos = (v) => typeof v === 'number' && Number.isFinite(v) && v > 0;
  const isLatOrNR = (v) => v === 'not-reached (> 250 ms)' || isPos(v);
  if (r.obs_window_ms !== 250 || r.submitted_edits !== 100 ||
      !Number.isInteger(r.applied_within_250ms) || r.applied_within_250ms < 0 || r.applied_within_250ms > r.submitted_edits ||
      !Number.isInteger(r.never_applied_count) || r.never_applied_count !== r.submitted_edits - r.applied_within_250ms) {
    throw new Error('Invalid G4B counts/window');
  }
  for (const k of ['applied_fraction_16_67ms_all_submitted', 'applied_fraction_25ms_all_submitted', 'applied_fraction_250ms_all_submitted']) {
    if (!isFrac(r[k])) throw new Error(`Invalid G4B fraction ${k}: ${r[k]}`);
  }
  if (r.applied_fraction_16_67ms_cutoff_cohort !== null) {
    throw new Error(`Headless Node G4B cutoff_cohort must be null (unmeasured without browser RAF), got ${r.applied_fraction_16_67ms_cutoff_cohort}`);
  }
  const expected250 = Number((r.applied_within_250ms / r.submitted_edits).toFixed(4));
  const isCompileVal = (v) => v === null || isPos(v);
  if (r.applied_within_250ms === 0) {
    if (r.applied_fraction_16_67ms_all_submitted !== 0 ||
        r.applied_fraction_25ms_all_submitted !== 0 || r.applied_fraction_250ms_all_submitted !== 0 ||
        r.p50_ms !== 'not-reached (> 250 ms)' || r.p95_ms !== 'not-reached (> 250 ms)' ||
        r.p99_ms !== 'not-reached (> 250 ms)' || r.max_applied_ms !== 'not-reached (> 250 ms)' ||
        !isCompileVal(r.livec_compile_p50_ms)) {
      throw new Error('Invalid G4B zero-applied record');
    }
  } else {
    const n16 = Math.round(r.applied_fraction_16_67ms_all_submitted * r.submitted_edits);
    const n25 = Math.round(r.applied_fraction_25ms_all_submitted * r.submitted_edits);
    const expected16All = Number((n16 / r.submitted_edits).toFixed(4));
    const expected25All = Number((n25 / r.submitted_edits).toFixed(4));
    if (Math.abs(r.applied_fraction_250ms_all_submitted - expected250) > 1e-4 ||
        Math.abs(r.applied_fraction_16_67ms_all_submitted - expected16All) > 1e-4 ||
        Math.abs(r.applied_fraction_25ms_all_submitted - expected25All) > 1e-4 ||
        n16 > n25 || n25 > r.applied_within_250ms) {
      throw new Error('Inconsistent G4B applied fractions');
    }
    if (!isLatOrNR(r.p50_ms) || !isLatOrNR(r.p95_ms) || !isLatOrNR(r.p99_ms) || !isPos(r.max_applied_ms) ||
        r.max_applied_ms > r.obs_window_ms + 0.001) {
      throw new Error('Invalid G4B latency fields or max exceeds obs_window_ms');
    }
    const numLats = [r.p50_ms, r.p95_ms, r.p99_ms].filter((v) => typeof v === 'number');
    for (let i = 1; i < numLats.length; i++) {
      if (numLats[i] < numLats[i - 1]) throw new Error('Invalid G4B latency percentile order');
    }
    if (numLats.length > 0 && numLats[numLats.length - 1] > r.max_applied_ms + 0.001) {
      throw new Error('G4B percentile exceeds max_applied_ms');
    }
    const chkPct = (val, p) => {
      const rank = Math.ceil((p / 100) * r.submitted_edits);
      if (rank > r.applied_within_250ms) {
        if (val !== 'not-reached (> 250 ms)') throw new Error(`G4B p${p} must be not-reached when applied < ${rank}`);
      } else if (typeof val !== 'number') {
        throw new Error(`G4B p${p} must be numeric when applied >= ${rank}`);
      } else {
        if (rank === r.applied_within_250ms && Math.abs(val - r.max_applied_ms) > 0.001) {
          throw new Error(`G4B p${p} must equal max_applied_ms when applied === ${rank}`);
        }
        if (val + 0.001 < 16.67 && n16 < rank) throw new Error(`G4B p${p} contradicts n16`);
        if (val - 0.001 > 16.67 && n16 >= rank) throw new Error(`G4B p${p} exceeds 16.67 despite n16 >= ${rank}`);
        if (val + 0.001 < 25.0 && n25 < rank) throw new Error(`G4B p${p} contradicts n25`);
        if (val - 0.001 > 25.0 && n25 >= rank) throw new Error(`G4B p${p} exceeds 25.0 despite n25 >= ${rank}`);
      }
    };
    chkPct(r.p50_ms, 50); chkPct(r.p95_ms, 95); chkPct(r.p99_ms, 99);
    if ((r.max_applied_ms + 0.001 < 16.67 && n16 < r.applied_within_250ms) ||
        (r.max_applied_ms - 0.001 > 16.67 && n16 === r.applied_within_250ms) ||
        (r.max_applied_ms + 0.001 < 25.0 && n25 < r.applied_within_250ms) ||
        (r.max_applied_ms - 0.001 > 25.0 && n25 === r.applied_within_250ms)) {
      throw new Error('G4B max_applied_ms contradicts threshold applied counts');
    }
    const compileOk = typeof r.p50_ms === 'number'
      ? (isPos(r.livec_compile_p50_ms) && r.livec_compile_p50_ms <= r.p50_ms + 0.001)
      : isPos(r.livec_compile_p50_ms);
    if (!compileOk) throw new Error('Invalid G4B livec compile p50');
  }
  if (!Number.isInteger(r.livec_wasm_bytes) || r.livec_wasm_bytes <= 0 ||
      !Number.isInteger(r.livec_wasm_gzip9_bytes) || r.livec_wasm_gzip9_bytes <= 0) {
    throw new Error('Invalid G4B livec byte counts');
  }
  return {
    obs_window_ms: r.obs_window_ms,
    submitted_edits: r.submitted_edits,
    applied_within_250ms: r.applied_within_250ms,
    never_applied_count: r.never_applied_count,
    applied_fraction_16_67ms_all_submitted: r.applied_fraction_16_67ms_all_submitted,
    applied_fraction_16_67ms_cutoff_cohort: r.applied_fraction_16_67ms_cutoff_cohort,
    applied_fraction_25ms_all_submitted: r.applied_fraction_25ms_all_submitted,
    applied_fraction_250ms_all_submitted: expected250,
    p50_ms: r.p50_ms,
    p95_ms: r.p95_ms,
    p99_ms: r.p99_ms,
    max_applied_ms: r.max_applied_ms,
    livec_compile_p50_ms: r.livec_compile_p50_ms,
    livec_wasm_bytes: r.livec_wasm_bytes,
    livec_wasm_gzip9_bytes: r.livec_wasm_gzip9_bytes,
  };
}

function pickG4(g4) {
  if (!g4 || typeof g4 !== 'object' || Array.isArray(g4) || Object.prototype.hasOwnProperty.call(g4, 'status')) {
    throw new Error('Invalid G4 object or unexpected status field');
  }
  if (g4.schema !== 'alien_games_g4_v1' || typeof g4.runtime !== 'string' || !g4.runtime.startsWith('Node ')) {
    throw new Error(`Invalid G4 schema/runtime: schema=${g4.schema} runtime=${g4.runtime}`);
  }
  return {
    g4a_saucer_breaker_o1: pickG4A('G4A -O1', g4.g4a_saucer_breaker_o1, '-O1'),
    g4a_saucer_breaker_o2: pickG4A('G4A -O2', g4.g4a_saucer_breaker_o2, '-O2'),
    g4b_agmp_live_mutation: pickG4B(g4.g4b_agmp_live_mutation),
  };
}

function validateComparators(nodeBench, bunBench, goBench, bunExecuted = true, goExecuted = true) {
  const isPlainObj = (o) => Boolean(o && typeof o === 'object' && !Array.isArray(o));
  const hasOwn = (o, k) => Boolean(o && Object.prototype.hasOwnProperty.call(o, k));
  const assertFinitePos = (label, v) => {
    if (typeof v !== 'number' || !Number.isFinite(v) || v <= 0) {
      throw new Error(`${label} invalid median_ms: ${v}`);
    }
  };
  const assertRawParity = (label, got, ref) => {
    if (typeof got !== 'number' || typeof ref !== 'number' || !Number.isFinite(got) || !Number.isFinite(ref) || Math.abs(got - ref) >= 1e-4) {
      throw new Error(`${label} checksum mismatch: got=${got} ref=${ref}`);
    }
  };
  if (!isPlainObj(nodeBench) || hasOwn(nodeBench, 'status') ||
      typeof nodeBench.runtime !== 'string' || !nodeBench.runtime.startsWith('Node ') ||
      !isPlainObj(nodeBench.g1_swarm_5k) || !isPlainObj(nodeBench.g2a_collide_200)) {
    throw new Error('Invalid Node benchmark output or runtime/status mismatch');
  }
  const alG1 = nodeBench.g1_swarm_5k.alien_wasm_o2 && nodeBench.g1_swarm_5k.alien_wasm_o2.checksum_raw;
  const alG2 = nodeBench.g2a_collide_200.alien_wasm_o2 && nodeBench.g2a_collide_200.alien_wasm_o2.checksum_raw;
  assertFinitePos('G1 Node Alien', nodeBench.g1_swarm_5k.alien_wasm_o2 && nodeBench.g1_swarm_5k.alien_wasm_o2.median_ms);
  assertFinitePos('G1 Node JS', nodeBench.g1_swarm_5k.js_float64array && nodeBench.g1_swarm_5k.js_float64array.median_ms);
  assertFinitePos('G2A Node Alien', nodeBench.g2a_collide_200.alien_wasm_o2 && nodeBench.g2a_collide_200.alien_wasm_o2.median_ms);
  assertFinitePos('G2A Node JS', nodeBench.g2a_collide_200.js_float64array && nodeBench.g2a_collide_200.js_float64array.median_ms);
  assertRawParity('G1 Node JS', nodeBench.g1_swarm_5k.js_float64array && nodeBench.g1_swarm_5k.js_float64array.checksum_raw, alG1);
  assertRawParity('G2A Node JS', nodeBench.g2a_collide_200.js_float64array && nodeBench.g2a_collide_200.js_float64array.checksum_raw, alG2);

  if (!isPlainObj(goBench)) throw new Error('Invalid Go benchmark output: expected JSON object');
  if (goExecuted && goBench.status !== 'PASS') {
    throw new Error(`Go comparator executed but returned non-PASS status: ${String(goBench.status)}`);
  }
  if (!goExecuted && goBench.status !== 'SKIP') {
    throw new Error(`Invalid Go SKIP status: ${String(goBench.status)}`);
  }
  const goOk = goExecuted;
  if (!goOk && (hasOwn(goBench, 'g1') || hasOwn(goBench, 'g2'))) {
    throw new Error('Malformed Go SKIP output containing measurement fields');
  }
  if (goOk) {
    assertFinitePos('G1 Go', goBench.g1 && goBench.g1.median_ms);
    assertFinitePos('G2A Go', goBench.g2 && goBench.g2.median_ms);
    assertRawParity('G1 Go', goBench.g1 && goBench.g1.checksum_raw, alG1);
    assertRawParity('G2A Go', goBench.g2 && goBench.g2.checksum_raw, alG2);
  }

  if (!isPlainObj(bunBench)) throw new Error('Invalid Bun benchmark output: expected JSON object');
  if (bunExecuted && hasOwn(bunBench, 'status')) {
    throw new Error(`Executed Bun child may not return status field: ${String(bunBench.status)}`);
  }
  if (!bunExecuted && (bunBench.status !== 'SKIP' || hasOwn(bunBench, 'g1_swarm_5k') || hasOwn(bunBench, 'g2a_collide_200'))) {
    throw new Error('Malformed parent Bun SKIP record');
  }
  const bunOk = bunExecuted;
  if (bunOk) {
    if (typeof bunBench.runtime !== 'string' || !bunBench.runtime.startsWith('Bun ')) {
      throw new Error(`Bun benchmark did not run on Bun JSC: runtime=${bunBench.runtime}`);
    }
    if (!isPlainObj(bunBench.g1_swarm_5k) || !isPlainObj(bunBench.g2a_collide_200)) {
      throw new Error('Incomplete Bun benchmark output: expected both g1_swarm_5k and g2a_collide_200');
    }
    assertFinitePos('G1 Bun Alien', bunBench.g1_swarm_5k.alien_wasm_o2 && bunBench.g1_swarm_5k.alien_wasm_o2.median_ms);
    assertFinitePos('G1 Bun JS', bunBench.g1_swarm_5k.js_float64array && bunBench.g1_swarm_5k.js_float64array.median_ms);
    assertFinitePos('G2A Bun Alien', bunBench.g2a_collide_200.alien_wasm_o2 && bunBench.g2a_collide_200.alien_wasm_o2.median_ms);
    assertFinitePos('G2A Bun JS', bunBench.g2a_collide_200.js_float64array && bunBench.g2a_collide_200.js_float64array.median_ms);
    assertRawParity('G1 Bun Alien', bunBench.g1_swarm_5k.alien_wasm_o2 && bunBench.g1_swarm_5k.alien_wasm_o2.checksum_raw, alG1);
    assertRawParity('G1 Bun JS', bunBench.g1_swarm_5k.js_float64array && bunBench.g1_swarm_5k.js_float64array.checksum_raw, alG1);
    assertRawParity('G2A Bun Alien', bunBench.g2a_collide_200.alien_wasm_o2 && bunBench.g2a_collide_200.alien_wasm_o2.checksum_raw, alG2);
    assertRawParity('G2A Bun JS', bunBench.g2a_collide_200.js_float64array && bunBench.g2a_collide_200.js_float64array.checksum_raw, alG2);
  }
  return { goOk, bunOk };
}

function selfTestValidator() {
  const mkRun = (ms, c, withRange = true) => ({
    ticks: 300,
    runs: 7,
    median_ms: ms,
    us_per_tick: +((ms * 1000) / 300).toFixed(2),
    ...(withRange ? { min_ms: ms - 0.5, max_ms: ms + 0.5 } : {}),
    checksum: +c.toFixed(4),
    checksum_raw: c,
  });
  const mkPair = (ms, c) => ({
    alien_wasm_o2: mkRun(ms, c, true),
    js_float64array: mkRun(ms + 1, c, true),
  });
  const okNode = { runtime: 'Node v24.0.0', g1_swarm_5k: mkPair(8, 100), g2a_collide_200: mkPair(10, 200) };
  const okBun = { runtime: 'Bun 1.3.0', g1_swarm_5k: mkPair(9, 100), g2a_collide_200: mkPair(10.5, 200) };
  const okGo = { status: 'PASS', g1: mkRun(14, 100, false), g2: mkRun(18, 200, false) };
  const okG4 = {
    schema: 'alien_games_g4_v1',
    runtime: 'Node v24.0.0',
    g4a_saucer_breaker_o1: { opt: '-O1', runs: 5, min_ms: 400, median_ms: 450, max_ms: 500, raw_bytes: 100000, gzip9_bytes: 40000 },
    g4a_saucer_breaker_o2: { opt: '-O2', runs: 5, min_ms: 600, median_ms: 650, max_ms: 700, raw_bytes: 120000, gzip9_bytes: 48000 },
    g4b_agmp_live_mutation: {
      obs_window_ms: 250, submitted_edits: 100, applied_within_250ms: 100, never_applied_count: 0,
      applied_fraction_16_67ms_all_submitted: 1, applied_fraction_16_67ms_cutoff_cohort: null,
      applied_fraction_25ms_all_submitted: 1, applied_fraction_250ms_all_submitted: 1,
      p50_ms: 1.5, p95_ms: 2.5, p99_ms: 3.5, max_applied_ms: 4.5,
      livec_compile_p50_ms: 0.25, livec_wasm_bytes: 80000, livec_wasm_gzip9_bytes: 29000,
    },
  };
  const expectThrow = (label, fn) => {
    let threw = false;
    try { fn(); } catch (_) { threw = true; }
    if (!threw) throw new Error(`Expected validation error for: ${label}`);
  };
  validateComparators(okNode, okBun, okGo, true, true);
  validateComparators(okNode, { status: 'SKIP', reason: 'no bun' }, { status: 'SKIP', reason: 'no go' }, false, false);
  pickPair('ok', okNode.g1_swarm_5k);
  pickRun('okGo', okGo.g1);
  pickG4(okG4);
  // Valid 0-of-100 applied cohort (all edits missed the 250 ms observation window).
  pickG4({
    ...okG4,
    g4b_agmp_live_mutation: {
      ...okG4.g4b_agmp_live_mutation,
      applied_within_250ms: 0, never_applied_count: 100,
      applied_fraction_16_67ms_all_submitted: 0, applied_fraction_16_67ms_cutoff_cohort: null,
      applied_fraction_25ms_all_submitted: 0, applied_fraction_250ms_all_submitted: 0,
      p50_ms: 'not-reached (> 250 ms)', p95_ms: 'not-reached (> 250 ms)', p99_ms: 'not-reached (> 250 ms)',
      max_applied_ms: 'not-reached (> 250 ms)', livec_compile_p50_ms: null,
    },
  });
  // Valid 49-of-100 applied cohort where all 100 compiled (0.241 ms compile p50) while E2E p50..p99 are not-reached.
  pickG4({
    ...okG4,
    g4b_agmp_live_mutation: {
      ...okG4.g4b_agmp_live_mutation,
      applied_within_250ms: 49, never_applied_count: 51,
      applied_fraction_16_67ms_all_submitted: 0.49, applied_fraction_16_67ms_cutoff_cohort: null,
      applied_fraction_25ms_all_submitted: 0.49, applied_fraction_250ms_all_submitted: 0.49,
      p50_ms: 'not-reached (> 250 ms)', p95_ms: 'not-reached (> 250 ms)', p99_ms: 'not-reached (> 250 ms)',
      max_applied_ms: 4.5, livec_compile_p50_ms: 0.241,
    },
  });
  expectThrow('Executed Bun impersonating SKIP', () => validateComparators(okNode, { status: 'SKIP' }, okGo, true, true));
  expectThrow('Executed Go impersonating SKIP', () => validateComparators(okNode, okBun, { status: 'SKIP' }, true, true));
  expectThrow('Go child injecting status into normalizeGoResult', () => normalizeGoResult({ status: 'SKIP', g1: okGo.g1, g2: okGo.g2 }, { raw_bytes: 1, gzip9_bytes: 1 }));
  const projPair = pickPair('proj', { ...okNode.g1_swarm_5k, status: 'SKIP', speedup_alien_vs_js: 999 });
  if (Object.prototype.hasOwnProperty.call(projPair, 'status') || projPair.speedup_alien_vs_js !== 1.13) {
    throw new Error('pickPair must strip extra keys and recompute speedup_alien_vs_js');
  }
  expectThrow('pickRun bad ticks', () => pickRun('bad', { ...okGo.g1, ticks: 1 }));
  expectThrow('pickRun bad range', () => pickRun('bad', { ...okNode.g1_swarm_5k.alien_wasm_o2, min_ms: 12, max_ms: 5 }, true));
  expectThrow('pickPair missing range', () => pickPair('bad', { alien_wasm_o2: mkRun(8, 100, false), js_float64array: mkRun(9, 100, true) }));
  expectThrow('pickG4A bad runs', () => pickG4({ ...okG4, g4a_saucer_breaker_o1: { ...okG4.g4a_saucer_breaker_o1, runs: 1 } }));
  expectThrow('pickG4B bad window', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, obs_window_ms: 1 } }));
  expectThrow('pickG4B zero applied', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_within_250ms: 0, never_applied_count: 100, applied_fraction_250ms_all_submitted: 0, applied_fraction_25ms_all_submitted: 0, applied_fraction_16_67ms_all_submitted: 0 } }));
  expectThrow('pickG4B max exceeds obs_window_ms', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, max_applied_ms: 300 } }));
  expectThrow('pickG4B bad 250ms fraction', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_fraction_250ms_all_submitted: 0 } }));
  expectThrow('pickG4B non-null headless cutoff cohort', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_fraction_16_67ms_cutoff_cohort: 1 } }));
  expectThrow('pickG4B latency contradicts 0 fraction', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_fraction_16_67ms_all_submitted: 0, applied_fraction_25ms_all_submitted: 0 } }));
  expectThrow('pickG4B p95 exceeds 16.67 despite 95% within 16.67', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_fraction_16_67ms_all_submitted: 0.95, p95_ms: 18, p99_ms: 19, max_applied_ms: 20 } }));
  expectThrow('pickG4B p99 != max when applied === 99', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_within_250ms: 99, never_applied_count: 1, applied_fraction_16_67ms_all_submitted: 0.99, applied_fraction_25ms_all_submitted: 0.99, applied_fraction_250ms_all_submitted: 0.99, p99_ms: 3.5, max_applied_ms: 4.5 } }));
  expectThrow('pickG4B compile p50 > E2E p50', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, livec_compile_p50_ms: 500 } }));
  expectThrow('pickG4B partial 99/100 null compile p50', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, applied_within_250ms: 99, never_applied_count: 1, applied_fraction_16_67ms_all_submitted: 0.99, applied_fraction_25ms_all_submitted: 0.99, applied_fraction_250ms_all_submitted: 0.99, p99_ms: 4.5, max_applied_ms: 4.5, livec_compile_p50_ms: null } }));
  expectThrow('pickG4 FAIL status', () => pickG4({ ...okG4, status: 'FAIL' }));
  expectThrow('pickG4 bad schema', () => pickG4({ ...okG4, schema: 'wrong' }));
  expectThrow('pickG4 bad runtime', () => pickG4({ ...okG4, runtime: 'Bun 1.3.0' }));
  expectThrow('Node FAIL status', () => validateComparators({ ...okNode, status: 'FAIL' }, okBun, okGo, true, true));
  expectThrow('Bun runtime impersonated by Node', () => validateComparators(okNode, { ...okBun, runtime: 'Node v24.0.0' }, okGo, true, true));
  expectThrow('pickG4 bad percentile order', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, p50_ms: 5.0, p95_ms: 2.0 } }));
  expectThrow('pickG4 bad counts', () => pickG4({ ...okG4, g4b_agmp_live_mutation: { ...okG4.g4b_agmp_live_mutation, never_applied_count: 5 } }));
  expectThrow('Go empty obj', () => validateComparators(okNode, okBun, {}, true, true));
  expectThrow('Go FAIL status', () => validateComparators(okNode, okBun, { status: 'FAIL' }, true, true));
  expectThrow('Go SKIP with g1', () => validateComparators(okNode, okBun, { status: 'SKIP', g1: null }, true, false));
  expectThrow('Go PASS missing median', () => validateComparators(okNode, okBun, { status: 'PASS', g1: { checksum_raw: 100 }, g2: { median_ms: 18, checksum_raw: 200 } }, true, true));
  expectThrow('Bun null', () => validateComparators(okNode, null, okGo, true, true));
  expectThrow('Bun FAIL with valid measurements', () => validateComparators(okNode, { status: 'FAIL', ...okBun }, okGo, true, true));
  expectThrow('Bun SKIP with null g1', () => validateComparators(okNode, { status: 'SKIP', g1_swarm_5k: null }, okGo, false, true));
  expectThrow('Bun partial', () => validateComparators(okNode, { g2a_collide_200: okBun.g2a_collide_200 }, okGo, true, true));
  expectThrow('Bun checksum drift', () => validateComparators(okNode, { ...okBun, g1_swarm_5k: mkPair(9, 100.001) }, okGo, true, true));
}

async function main() {
  selfTestValidator();
  if (process.argv.includes('--self-test')) {
    console.log('[PASS] run_all_benchmarks validator self-test');
    return;
  }
  // Rebuild all showcase games + livec + audio_rt_sfx from current compiler & sources so G3 is never stale.
  execFileSync('./build/alien-run', ['tools/scripts/build-games-site.aln'], { stdio: 'pipe' });
  // Compile Alien bench_kernels.wasm (-O2)
  execFileSync('./build/alien', [
    '--target', 'wasm32-web', '-O2', '--lib', '--strict-types', '--wasm-strip', '--wasm-no-eh',
    '--wasm-min-pages', '16', '--wasm-max-pages', '512', '--lib-dir', 'lib',
    '--file', 'bench/games/bench_kernels_wasm.aln', '--out-obj', 'build/games/bench_kernels.wasm',
  ], { stdio: 'pipe' });

  const nodeBench = runJson('node', ['bench/games/bench_w4.mjs']);
  let bunBench;
  let bunExecuted = false;
  const homeBun = process.env.HOME ? path.join(process.env.HOME, 'bin', 'bun') : null;
  const bunBin = process.env.BUN_BIN || (homeBun && fs.existsSync(homeBun) ? homeBun : 'bun');
  try {
    bunBench = runJson(bunBin, ['bench/games/bench_w4.mjs']);
    bunExecuted = true;
  } catch (err) {
    if (err && err.code === 'ENOENT' && !process.env.BUN_BIN) bunBench = { status: 'SKIP', reason: 'bun not found' };
    else throw err;
  }

  const goBench = runGoWasm();
  const goExecuted = goBench.status === 'PASS';
  const g4 = runJson('node', ['bench/games/bench_g4.mjs', '--no-write']);

  const { goOk, bunOk } = validateComparators(nodeBench, bunBench, goBench, bunExecuted, goExecuted);
  const validatedG4 = pickG4(g4);

  // Compute win summary dynamically from validated finite positive medians (never hardcoded).
  const wins = [];
  const checkCell = (label, alienMs, jsMs, goMs) => {
    const beatJs = alienMs < jsMs;
    const beatGo = goMs == null ? true : alienMs < goMs;
    const ok = beatJs && beatGo;
    wins.push({ label, ok });
    return ok;
  };
  checkCell('Node G1', nodeBench.g1_swarm_5k.alien_wasm_o2.median_ms, nodeBench.g1_swarm_5k.js_float64array.median_ms, goOk ? goBench.g1.median_ms : null);
  if (bunOk) checkCell('Bun G1', bunBench.g1_swarm_5k.alien_wasm_o2.median_ms, bunBench.g1_swarm_5k.js_float64array.median_ms, null);
  checkCell('Node G2A', nodeBench.g2a_collide_200.alien_wasm_o2.median_ms, nodeBench.g2a_collide_200.js_float64array.median_ms, goOk ? goBench.g2.median_ms : null);
  if (bunOk) checkCell('Bun G2A', bunBench.g2a_collide_200.alien_wasm_o2.median_ms, bunBench.g2a_collide_200.js_float64array.median_ms, null);
  const winCount = wins.filter((w) => w.ok).length;
  const totalCells = wins.length;
  const nodeG2Ratio = (nodeBench.g2a_collide_200.js_float64array.median_ms / nodeBench.g2a_collide_200.alien_wasm_o2.median_ms).toFixed(2);
  const bunG2Ratio = bunOk ? (bunBench.g2a_collide_200.js_float64array.median_ms / bunBench.g2a_collide_200.alien_wasm_o2.median_ms).toFixed(2) : null;
  const computedNote = `${winCount}/${totalCells} #1 vs measured JS Float64Array${goOk ? ' & Node V8 Go Wasm' : ''} (c11/rust Wasm not run by this harness): Node G2A ${nodeBench.g2a_collide_200.alien_wasm_o2.median_ms.toFixed(2)} ms (${nodeG2Ratio}x JS)${bunOk ? `; Bun G2A ${bunBench.g2a_collide_200.alien_wasm_o2.median_ms.toFixed(2)} ms (${bunG2Ratio}x JS)` : ''}.`;

  const results = {
    schema: 'alien_games_benchmarks_v1',
    timestamp_utc: new Date().toISOString(),
    comparators_skipped: {
      c11_wasm32: '[SKIP] c11_wasm32 comparator not run by this harness',
      rust_wasm32: '[SKIP] rust_wasm32 comparator not run by this harness',
      real_browser_raf: '[SKIP] browser requestAnimationFrame harness not run by this script',
    },
    g1_swarm_5k_kernel: {
      entities_per_tick: { enemies: 5000, xp_gems: 1000, projectiles: 512, total: 6512 },
      node_v8: pickPair('G1 Node', nodeBench.g1_swarm_5k),
      bun_jsc: bunOk ? pickPair('G1 Bun', bunBench.g1_swarm_5k) : { status: 'SKIP', reason: (bunBench && bunBench.reason) || 'bun not found' },
      go_wasm_gc_divider: goOk ? pickRun('G1 Go', goBench.g1) : { status: 'SKIP', reason: (goBench && goBench.reason) || 'go skipped' },
    },
    g2a_collide_200: {
      circles: 200,
      node_v8: pickPair('G2A Node', nodeBench.g2a_collide_200),
      bun_jsc: bunOk ? pickPair('G2A Bun', bunBench.g2a_collide_200) : { status: 'SKIP', reason: (bunBench && bunBench.reason) || 'bun not found' },
      go_wasm_gc_divider: goOk ? pickRun('G2A Go', goBench.g2) : { status: 'SKIP', reason: (goBench && goBench.reason) || 'go skipped' },
      compiler_ceiling_note: computedNote,
    },
    g3_payload_footprint: {
      plasma_rift_wasm: gz9('build/games/plasma_rift.wasm'),
      hyperion_3d_wasm: gz9('build/games/hyperion_3d.wasm'),
      aether_drift_3d_wasm: gz9('build/games/aether_drift_3d.wasm'),
      void_sentinel_3d_wasm: gz9('build/games/void_sentinel_3d.wasm'),
      saucer_breaker_wasm: gz9('build/games/saucer_breaker.wasm'),
      nebula_drop_wasm: gz9('build/games/nebula_drop.wasm'),
      swarm_gliese_wasm: gz9('build/games/swarm_gliese.wasm'),
      kepler_dash_wasm: gz9('build/games/kepler_dash.wasm'),
      titan_defense_wasm: gz9('build/games/titan_defense.wasm'),
      web_host_mjs: gz9('ext/game/web/alien_game_host.mjs'),
      webgl2_renderer_mjs: gz9('ext/game/web/game_render_gl.mjs'),
      lazy_audio_rt_synth64_wasm: gz9('build/games/adsp_game_sfx.unshared.wasm'),
      lazy_agmp_livec_wasm: gz9('build/games/alien_games_livec.wasm'),
      alien_bench_kernels_wasm: gz9('build/games/bench_kernels.wasm'),
      go_wasm_comparator: goBench.status === 'PASS' ? goBench.payload : goBench,
      size_ratio_go_vs_alien_kernel_gz9: goBench.status === 'PASS'
        ? +(goBench.payload.gzip9_bytes / gz9('build/games/bench_kernels.wasm').gzip9_bytes).toFixed(2)
        : null,
    },
    g4_compile_and_live_mutation: validatedG4,
  };

  fs.writeFileSync('bench/games/results_g4.json', JSON.stringify({
    schema: g4.schema,
    timestamp_utc: g4.timestamp_utc,
    runtime: g4.runtime,
    ...validatedG4,
  }, null, 2) + '\n');
  fs.writeFileSync('bench/games/results.json', JSON.stringify(results, null, 2) + '\n');
  console.log(JSON.stringify(results, null, 2));
}

main();

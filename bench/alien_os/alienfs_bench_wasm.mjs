#!/usr/bin/env node
// bench/alien_os/alienfs_bench_wasm.mjs -- Node v24 Wasm32 runner for AlienFS & Proven Access
// Section 6.2 benchmarks. Uses process.hrtime.bigint() for exact nanosecond/microsecond p50 & p99.

import fs from 'node:fs';

function percentile(arr, num, den) {
  const s = [...arr].sort((a, b) => a - b);
  const idx = s.length <= 1 ? 0 : Math.floor(((s.length - 1) * num) / den);
  return s[Math.min(s.length - 1, idx)];
}

function round2(v) {
  return Number(v.toFixed(2));
}

function measureOp(name, fn, batch, warmup, samples, targetP50Ns, targetP99Ns, check, extra = {}) {
  let sink = 0n;
  for (let w = 0; w < warmup; w++) {
    const rv = fn(BigInt(batch));
    check(rv, BigInt(batch));
    sink += rv;
  }
  const nsPerOp = [];
  for (let i = 0; i < samples; i++) {
    const t0 = process.hrtime.bigint();
    const rv = fn(BigInt(batch));
    const dt = Number(process.hrtime.bigint() - t0);
    check(rv, BigInt(batch));
    sink += rv;
    nsPerOp.push(dt / batch);
  }
  const p50Ns = round2(percentile(nsPerOp, 50, 100));
  const p99Ns = round2(percentile(nsPerOp, 99, 100));
  return {
    p50_ns: p50Ns,
    p99_ns: p99Ns,
    p50_us: round2(p50Ns / 1000),
    p99_us: round2(p99Ns / 1000),
    p99_kind: batch === 1 ? 'per_op' : 'batch_mean',
    target_p50_ns: targetP50Ns,
    target_p50_met: p50Ns < targetP50Ns,
    target_p99_ns: targetP99Ns,
    target_p99_met: p99Ns < targetP99Ns,
    samples,
    batch,
    sink: sink.toString(),
    ...extra,
  };
}

function main() {
  const wasmPath = process.argv[2];
  if (!wasmPath || !fs.existsSync(wasmPath)) {
    console.error('usage: node bench/alien_os/alienfs_bench_wasm.mjs <alienfs_bench_wasm.wasm>');
    process.exit(2);
  }
  const bytes = fs.readFileSync(wasmPath);
  const mod = new WebAssembly.Module(bytes);
  const inst = new WebAssembly.Instance(mod, {});
  const e = inst.exports;

  e.alien_lib_init();
  const initRc = e.bench_init();
  if (initRc !== 1n) {
    throw new Error(`bench_init returned ${initRc}`);
  }

  const posCheck = (label) => (v, n) => {
    if (v <= 0n) throw new Error(`${label} failed with return=${v} (n=${n})`);
  };
  const exactCheck = (label, mult) => (v, n) => {
    if (v !== n * mult) throw new Error(`${label} returned ${v}, expected ${n * mult}`);
  };

  const results = {
    runtime: `node ${process.version}`,
    wasm_bytes: bytes.length,
    ops: {
      op1_scalar_allowed: measureOp('op1_scalar_allowed', e.bench_op1, 20000, 5, 100, 2000, 8000, exactCheck('op1', 1n)),
      op2_wrapper_chain8: measureOp('op2_wrapper_chain8', e.bench_op2, 1000, 5, 100, 8000, 25000, exactCheck('op2', 1n)),
      op3_hot_blob_read_4k: measureOp('op3_hot_blob_read_4k', e.bench_op3, 500, 5, 100, 15000, 45000, posCheck('op3')),
      op4_log_append_128b: measureOp('op4_log_append_128b', e.bench_op4, 60, 5, 100, 5000, 15000, posCheck('op4')),
      op5_log_read_range_4k: measureOp('op5_log_read_range_4k', e.bench_op5, 100, 5, 100, 10000, 30000, posCheck('op5'), { read_bytes: 4096 }),
      op6_cold_blob_read_4k: measureOp('op6_cold_blob_read_4k', e.bench_op6, 1, 5, 100, 80000, 200000, posCheck('op6')),
      op7_inline_put_1k: measureOp('op7_inline_put_1k', e.bench_op7, 1, 5, 100, 120000, 300000, posCheck('op7')),
      op8_snapshot_10obj: measureOp('op8_snapshot_10obj', e.bench_op8_10, 1, 5, 100, 30000, 80000, posCheck('op8_10'), { space_objects: 10 }),
      op8_snapshot_100obj: measureOp('op8_snapshot_100obj', e.bench_op8_100, 1, 5, 100, 30000, 80000, posCheck('op8_100'), { space_objects: 100 }),
      op9_replay_100x1k: measureOp('op9_replay_100x1k', e.bench_op9, 1, 3, 100, 25000000, 60000000, exactCheck('op9', 100n)),
    },
  };

  console.log(JSON.stringify(results));
}

main();

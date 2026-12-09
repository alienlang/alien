#!/usr/bin/env node
// bench/db/bench_wasm_vs_sqljs.mjs -- Fair head-to-head wasm32 benchmark:
// Full and lite AlienDB embeddings vs sql.js (SQLite WASM) in the same process.
// Runs under Node.js and Bun. Checks independent JS checksums outside timed loops.
// The pure profiles do not retain database state across calls. The optional,
// import-free FFI adapter instead stages one row per host call in a caller-owned
// buffer. It bulk builds the index at commit; SQLite maintains it per INSERT.

import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);

const N_ROWS = 10000;
const PK_LOOKUPS = 50000;
const IDX_LOOKUPS = 10000;
const SHORT_IDX_LOOKUPS = 5000;
const AGG_ROWS = 50000;
const SUM_REPS = 50;
const SUM_THRESH = 50000;
const RUNS = 9;

function parseArgs(argv) {
  const opts = { wasm: '', liteWasm: '', hostRowsWasm: '', sqljs: process.env.SQLJS_DIR || '', outJson: '', gcSize: '' };
  for (let i = 2; i < argv.length; i++) {
    if (argv[i] === '--wasm' && i + 1 < argv.length) opts.wasm = argv[++i];
    else if (argv[i] === '--lite-wasm' && i + 1 < argv.length) opts.liteWasm = argv[++i];
    else if (argv[i] === '--host-rows-wasm' && i + 1 < argv.length) opts.hostRowsWasm = argv[++i];
    else if (argv[i] === '--sqljs' && i + 1 < argv.length) opts.sqljs = argv[++i];
    else if (argv[i] === '--json' && i + 1 < argv.length) opts.outJson = argv[++i];
    else if (argv[i] === '--gc-size' && i + 1 < argv.length) opts.gcSize = argv[++i];
    else throw new Error(`Invalid benchmark option: ${argv[i]}`);
  }
  if (opts.gcSize && (!/^[1-9]\d*$/.test(opts.gcSize) || Number(opts.gcSize) > 2 ** 32)) {
    throw new Error('--gc-size must be a byte count from 1 to 4294967296');
  }
  return opts;
}

function genBal(id) {
  return ((id * 7919) + 13) % 100000;
}

function genCode(id) {
  return ((id * 31337) + 7) % 5000;
}

function probeKey(i, n) {
  return ((i % n) * (2654435761 % n)) % n;
}

function median(arr) {
  const s = [...arr].sort((a, b) => a - b);
  return s[Math.floor(s.length / 2)];
}

function measureMedian(fn, runs = RUNS, verify = () => {}) {
  const times = [];
  let lastVal = null;
  for (let r = -1; r < runs; r++) {
    const t0 = performance.now();
    lastVal = fn();
    const elapsed = performance.now() - t0;
    verify(lastVal);
    if (r >= 0) times.push(elapsed);
  }
  return { ms: median(times), val: lastVal, samples: times };
}

function expect(label, want) {
  return got => { if (got !== want) throw new Error(`${label}: got ${got}, want ${want}`); };
}

function computeGroundTruth() {
  let wantPk = 0n;
  for (let i = 0; i < PK_LOOKUPS; i++) {
    wantPk += BigInt(genBal(probeKey(i, N_ROWS)));
  }
  const byCode = new Map();
  for (let id = 0; id < N_ROWS; id++) {
    const c = genCode(id);
    let arr = byCode.get(c);
    if (!arr) {
      arr = [];
      byCode.set(c, arr);
    }
    arr.push(genBal(id));
  }
  let wantBnd10k = 0n;
  for (let i = 0; i < IDX_LOOKUPS; i++) {
    wantBnd10k += BigInt(genBal(probeKey(i, N_ROWS)));
  }
  let wantIdx = 0n, wantIdx5k = 0n;
  for (let i = 0; i < IDX_LOOKUPS; i++) {
    const c = genCode(probeKey(i, N_ROWS));
    const arr = byCode.get(c);
    if (arr) {
      for (let j = 0; j < arr.length; j++) wantIdx += BigInt(arr[j]);
    }
    if (i + 1 === SHORT_IDX_LOOKUPS) wantIdx5k = wantIdx;
  }
  let wantSumGe = 0n, wantSum50k = 0n;
  for (let id = 0; id < AGG_ROWS; id++) {
    const b = genBal(id);
    if (b >= SUM_THRESH) {
      wantSum50k += BigInt(b);
      if (id < N_ROWS) wantSumGe += BigInt(b);
    }
  }
  const reactBals = new Array(256);
  for (let id = 0; id < 256; id++) reactBals[id] = genBal(id);
  for (let i = 0; i < 10000; i++) {
    const pk = (i * 37) % 256;
    reactBals[pk] = ((i * 7919) + 101) % 100000;
  }
  let wantReact = 0n;
  for (let id = 0; id < 256; id++) {
    if (reactBals[id] >= SUM_THRESH) wantReact += BigInt(reactBals[id]);
  }
  return { wantPk, wantBnd10k, wantIdx, wantIdx5k, wantSumGe, wantSum50k, wantReact };
}

function loadSqlJs(sqljsDir) {
  const candidates = [];
  if (sqljsDir) candidates.push(sqljsDir);
  candidates.push('sql.js');
  for (const cand of candidates) {
    try {
      const mod = require(cand);
      const resolved = require.resolve(cand);
      const distDir = path.dirname(resolved);
      return { initSqlJs: mod, distDir, entryPath: resolved };
    } catch (_) {
      // try next candidate
    }
  }
  throw new Error('sql.js not found; pass --sqljs <path-to-sql.js-pkg> or set SQLJS_DIR');
}

function buildAlienWasm(tmpDir, profile, caps, gcSize) {
  const outPath = path.join(tmpDir, `${profile}.wasm`);
  execFileSync(
    './build/alien',
    [
      '--target', 'wasm32', '--caps', caps, '--strict-types', '-O2',
      '--wasm-strip', '--wasm-compact', '--wasm-no-eh', '--wasm-min-pages', '16',
      ...(gcSize ? ['--gc-size', gcSize] : []),
      '--lib-dir', 'lib', '--file', `lib/db/${profile}.aln`,
      '--out-obj', outPath,
    ],
    { stdio: 'pipe' }
  );
  return outPath;
}

function measureColdStartFreshProc(mode, arg1, arg2, runs = RUNS) {
  const script = mode === 'sqljs'
    ? [
        'const fs = require("fs");',
        'const initSqlJs = require(process.argv[1]);',
        'const wasmBytes = fs.readFileSync(process.argv[2]);',
        '(async () => {',
        '  const t0 = performance.now();',
        '  const SQL = await initSqlJs({ wasmBinary: wasmBytes });',
        '  const db = new SQL.Database();',
        '  db.close();',
        '  console.log((performance.now() - t0).toFixed(6));',
        '})().catch((e) => { console.error(e); process.exit(1); });',
      ].join('\n')
    : [
        'const fs = require("fs");',
        'const wasmBytes = fs.readFileSync(process.argv[1]);',
        '(async () => {',
        '  const t0 = performance.now();',
        '  const { instance } = await WebAssembly.instantiate(wasmBytes, {});',
        '  const v = instance.exports.alndb_wasm_ping(42n);',
        '  if (v !== 32611n) throw new Error("ping mismatch: " + v);',
        '  console.log((performance.now() - t0).toFixed(6));',
        '})().catch((e) => { console.error(e); process.exit(1); });',
      ].join('\n');

  const samples = [];
  for (let r = 0; r < runs; r++) {
    const args = mode === 'sqljs' ? ['-e', script, arg1, arg2] : ['-e', script, arg1];
    const out = execFileSync(process.execPath, args, { encoding: 'utf8' }).trim();
    const ms = Number(out.split('\n').pop());
    if (!Number.isFinite(ms) || ms < 0) {
      throw new Error(`Invalid cold-start sample for ${mode}: ${out}`);
    }
    samples.push(ms);
  }
  return median(samples);
}

const ACCOUNTS_DDL = 'CREATE TABLE accounts (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, balance INTEGER NOT NULL, tier INTEGER NOT NULL)';
const INDEX_DDL = 'CREATE INDEX idx_code ON accounts(code)';

// Time BEGIN, individual prepared INSERT calls and COMMIT only. A live index is
// already present and maintained for each insert; schema/prepare are excluded.
function benchSqlTransaction(SQL, truth) {
  const times = [];
  for (let sample = 0; sample <= RUNS; sample++) {
    const db = new SQL.Database();
    try {
      db.run(ACCOUNTS_DDL);
      db.run(INDEX_DDL);
      const ins = db.prepare('INSERT INTO accounts VALUES (?, ?, ?, ?)');
      try {
        const t0 = performance.now();
        db.run('BEGIN');
        for (let id = 0; id < N_ROWS; id++) {
          ins.run([id, genCode(id), genBal(id), id & 3]);
        }
        db.run('COMMIT');
        const elapsed = performance.now() - t0;
        if (sample !== 0) times.push(elapsed);
      } finally {
        ins.free();
      }
      const [[count, sum]] = db.exec('SELECT COUNT(*), SUM(balance) FROM accounts WHERE balance >= 50000')[0].values;
      const [[total]] = db.exec('SELECT COUNT(*) FROM accounts')[0].values;
      if (count <= 0 || total !== N_ROWS || BigInt(sum) !== truth.wantSumGe) {
        throw new Error('sql.js per-row transaction checksum mismatch');
      }
    } finally {
      db.close();
    }
  }
  return median(times);
}

async function benchSqlJs(initSqlJs, distDir, entryPath, truth) {
  const wasmPath = path.join(distDir, 'sql-wasm.wasm');
  const jsPath = path.join(distDir, 'sql-wasm.js');
  const wasmBytes = fs.readFileSync(wasmPath);
  const jsBytes = fs.readFileSync(jsPath);
  const wasmGz = zlib.gzipSync(wasmBytes, { level: 9 }).length;
  const jsGz = zlib.gzipSync(jsBytes, { level: 9 }).length;

  // True cold start: fresh child process per sample so initSqlJsPromise and Wasm caches start cold.
  const coldStartMs = measureColdStartFreshProc('sqljs', entryPath, wasmPath, RUNS);

  const SQL = await initSqlJs({ wasmBinary: wasmBytes });

  // 10k inserts + secondary B-Tree index build
  function buildDb(n = N_ROWS) {
    const db = new SQL.Database();
    db.run(ACCOUNTS_DDL);
    db.run('BEGIN');
    const ins = db.prepare('INSERT INTO accounts VALUES (?, ?, ?, ?)');
    for (let id = 0; id < n; id++) {
      ins.run([id, genCode(id), genBal(id), id & 3]);
    }
    ins.free();
    db.run('COMMIT');
    db.run(INDEX_DDL);
    return db;
  }

  const buildRes = measureMedian(buildDb, RUNS, db => {
    try {
      const [[count, checksum]] = db.exec('SELECT COUNT(*), SUM(CASE WHEN balance >= 50000 THEN balance ELSE 0 END) FROM accounts')[0].values;
      expect('sql.js build count', N_ROWS)(count);
      expect('sql.js build checksum', truth.wantSumGe)(BigInt(checksum));
    } finally { db.close(); }
  });

  const db = buildDb();

  // 50k PK lookups (prepared statement)
  const pkStmt = db.prepare('SELECT balance FROM accounts WHERE id = ?');
  const pkRes = measureMedian(() => {
    let acc = 0n;
    for (let i = 0; i < PK_LOOKUPS; i++) {
      pkStmt.bind([probeKey(i, N_ROWS)]);
      if (pkStmt.step()) acc += BigInt(pkStmt.get()[0]);
      pkStmt.reset();
    }
    return acc;
  }, RUNS, expect('sql.js PK', truth.wantPk));
  pkStmt.free();
  if (pkRes.val !== truth.wantPk) {
    throw new Error(`sql.js PK checksum mismatch: got ${pkRes.val}, want ${truth.wantPk}`);
  }

  // 10k secondary index lookups (prepared statement)
  const idxStmt = db.prepare('SELECT balance FROM accounts WHERE code = ?');
  const runIdx = (n) => measureMedian(() => {
    let acc = 0n;
    for (let i = 0; i < n; i++) {
      idxStmt.bind([genCode(probeKey(i, N_ROWS))]);
      while (idxStmt.step()) acc += BigInt(idxStmt.get()[0]);
      idxStmt.reset();
    }
    return acc;
  }, RUNS, expect('sql.js secondary index', n === IDX_LOOKUPS ? truth.wantIdx : truth.wantIdx5k));
  const idxRes = runIdx(IDX_LOOKUPS);
  const idx5kRes = runIdx(SHORT_IDX_LOOKUPS);
  idxStmt.free();
  if (idxRes.val !== truth.wantIdx || idx5kRes.val !== truth.wantIdx5k) {
    throw new Error('sql.js secondary index checksum mismatch');
  }

  // 50 x filtered SUM(balance) WHERE balance >= 50000
  const sumStmt = db.prepare('SELECT SUM(balance) FROM accounts WHERE balance >= ?');
  const sumRes = measureMedian(() => {
    let last = 0n;
    for (let r = 0; r < SUM_REPS; r++) {
      sumStmt.bind([SUM_THRESH]);
      if (sumStmt.step()) last = BigInt(sumStmt.get()[0]);
      sumStmt.reset();
    }
    return last;
  });
  sumStmt.free();
  db.close();
  if (sumRes.val !== truth.wantSumGe) {
    throw new Error(`sql.js sum_ge checksum mismatch: got ${sumRes.val}, want ${truth.wantSumGe}`);
  }

  const aggDb = buildDb(AGG_ROWS);
  const aggStmt = aggDb.prepare('SELECT SUM(balance) FROM accounts WHERE balance >= ?');
  const agg50k = measureMedian(() => {
    aggStmt.bind([SUM_THRESH]);
    const value = aggStmt.step() ? BigInt(aggStmt.get()[0]) : 0n;
    aggStmt.reset();
    return value;
  }, RUNS, expect('sql.js aggregate', truth.wantSum50k));
  aggStmt.free();
  aggDb.close();
  if (agg50k.val !== truth.wantSum50k) throw new Error('sql.js 50k-row aggregate checksum mismatch');

  return {
    wasm_raw_bytes: wasmBytes.length,
    wasm_gzip_bytes: wasmGz,
    js_glue_raw_bytes: jsBytes.length,
    js_glue_gzip_bytes: jsGz,
    total_raw_bytes: wasmBytes.length + jsBytes.length,
    total_gzip_bytes: wasmGz + jsGz,
    cold_start_ms: +coldStartMs.toFixed(3),
    build_10k_ms: +buildRes.ms.toFixed(3),
    build_10k_samples_ms: buildRes.samples.map(n => +n.toFixed(3)),
    insert_10k_js_per_row_transaction_ms: +benchSqlTransaction(SQL, truth).toFixed(3),
    pk_50k_ms: +pkRes.ms.toFixed(3),
    idx_10k_ms: +idxRes.ms.toFixed(3),
    idx_5k_ms: +idx5kRes.ms.toFixed(3),
    sum_ge_50x_ms: +sumRes.ms.toFixed(3),
    sum_50k_rows_ms: +agg50k.ms.toFixed(3),
  };
}

// Hold the compiled module across independent instances for each measurement.
async function benchAlienWasm(wasmPath, truth, ingestOnly = false) {
  const wasmBytes = fs.readFileSync(wasmPath);
  const wasmGz = zlib.gzipSync(wasmBytes, { level: 9 }).length;

  // True cold start: fresh child process per sample matching sql.js measurement methodology.
  const coldStartMs = measureColdStartFreshProc('aliendb', wasmPath, '', RUNS);

  const mod = await WebAssembly.compile(wasmBytes);
  const freshExports = async () => (await WebAssembly.instantiate(mod, {})).exports;
  const ingest = {
    wasm_raw_bytes: wasmBytes.length,
    wasm_gzip_bytes: wasmGz,
    cold_start_ms: +coldStartMs.toFixed(3),
    ...await benchAlienIngest(freshExports, truth),
  };
  if (ingestOnly) return ingest;
  return {
    ...ingest,
    js_glue_raw_bytes: 0,
    js_glue_gzip_bytes: 0,
    total_raw_bytes: wasmBytes.length,
    total_gzip_bytes: wasmGz,
    ...await benchAlienQueries(freshExports, truth),
    multimodal: await benchAlienMultimodal(freshExports, truth),
  };
}

// Use an independent instance per sample for auxiliary in-Wasm build diagnostics.
async function diagnosticBuild(freshExports, name) {
  const times = [];
  for (let r = -1; r < RUNS; r++) {
    const e = await freshExports();
    const t0 = performance.now();
    const count = e[name](BigInt(N_ROWS));
    const elapsed = performance.now() - t0;
    expect(name, BigInt(N_ROWS))(count);
    if (r >= 0) times.push(elapsed);
  }
  return +median(times).toFixed(3);
}

// Time each ingest path independently; verify packed values outside timed samples.
async function benchAlienIngest(freshExports, truth) {
  // 10k transactional batch ingest FROM JS linear memory (pack 10k rows in JS + alndb_put_batch)
  const e = await freshExports();
  // Four little-endian stores per row, with the same non-NUL u28 wire format.
  const packedU28 = (v) => 0x80808080 | (v & 0x7f) | ((v & 0x3f80) << 1) |
    ((v & 0x1fc000) << 2) | ((v & 0xfe00000) << 3);
  const packedSamples = [];
  const sz = N_ROWS * 16 + 1;
  for (let r = -1; r < RUNS; r++) {
    const t0 = performance.now();
    const ptr = e.alien_wasm_alloc(sz);
    if (!ptr) throw new Error('alien_wasm_alloc failed');
    try {
      const data = new DataView(e.memory.buffer, ptr, sz);
      for (let id = 0; id < N_ROWS; id++) {
        const off = id * 16;
        data.setUint32(off, packedU28(id), true);
        data.setUint32(off + 4, packedU28(genCode(id)), true);
        data.setUint32(off + 8, packedU28(genBal(id)), true);
        data.setUint32(off + 12, 0x80808080 | (id & 3), true);
      }
      data.setUint8(sz - 1, 0);
      const count = e.alndb_put_batch(ptr, BigInt(N_ROWS), -1n);
      const elapsed = performance.now() - t0;
      expect('AlienDB packed count', BigInt(N_ROWS))(count);
      // Verify exactly the timed sample's bytes without changing its heap state.
      const verifier = await freshExports();
      const copy = verifier.alien_wasm_alloc(sz);
      if (!copy) throw new Error('verifier allocation failed');
      try {
        new Uint8Array(verifier.memory.buffer, copy, sz).set(new Uint8Array(e.memory.buffer, ptr, sz));
        expect('AlienDB packed checksum', truth.wantSumGe)(verifier.alndb_put_batch(copy, BigInt(N_ROWS), BigInt(SUM_THRESH)));
      } finally { verifier.alien_wasm_free(copy, sz); }
      if (r >= 0) packedSamples.push(elapsed);
    } finally { e.alien_wasm_free(ptr, sz); }
  }
  const packedMs = +median(packedSamples).toFixed(3);

  // The scored packed path above retains its instance across samples.
  const build = await diagnosticBuild(freshExports, 'alndb_wasm_build_10k');
  const single = await diagnosticBuild(freshExports, 'alndb_wasm_build_10k_single');
  const staged = await diagnosticBuild(freshExports, 'alndb_wasm_build_staged');
  return {
    build_10k_ms: packedMs,
    build_10k_js_batch_ms: packedMs,
    packed_10k_samples_ms: packedSamples.map(n => +n.toFixed(3)),
    build_10k_in_wasm_ms: build,
    build_10k_single_row_ms: single,
    build_10k_in_wasm_staged_ms: staged,
  };
}

// Report stateless query latency separately from estimates that exclude the snapshot build.
async function benchAlienQueries(freshExports, truth) {
  // Exact JS->Wasm per-call boundary cost (50k calls and 10k calls)
  let e = await freshExports();
  const bnd50kRes = measureMedian(() => {
    let acc = 0n;
    for (let i = 0; i < PK_LOOKUPS; i++) {
      acc += e.alndb_wasm_ping(BigInt(probeKey(i, N_ROWS)));
    }
    return acc;
  });
  if (bnd50kRes.val !== truth.wantPk) {
    throw new Error(`AlienDB ping boundary checksum mismatch: got ${bnd50kRes.val}`);
  }
  const bnd10kRes = measureMedian(() => {
    let acc = 0n;
    for (let i = 0; i < IDX_LOOKUPS; i++) {
      acc += e.alndb_wasm_ping(BigInt(probeKey(i, N_ROWS)));
    }
    return acc;
  });
  if (bnd10kRes.val !== truth.wantBnd10k) {
    throw new Error(`AlienDB 10k ping boundary checksum mismatch: got ${bnd10kRes.val}, want ${truth.wantBnd10k}`);
  }

  // 50k PK lookups: stateless E2E + differential pure in-Wasm batch (delta = 250k / 5)
  e = await freshExports();
  const pk50Res = measureMedian(() => e.alndb_wasm_pk_batch(BigInt(N_ROWS), BigInt(PK_LOOKUPS)), RUNS, expect('AlienDB PK', truth.wantPk));
  if (pk50Res.val !== truth.wantPk) {
    throw new Error(`AlienDB PK checksum mismatch: got ${pk50Res.val}, want ${truth.wantPk}`);
  }
  e = await freshExports();
  const pk300Res = measureMedian(() => e.alndb_wasm_pk_batch(BigInt(N_ROWS), BigInt(PK_LOOKUPS * 6)));
  if (pk300Res.val !== truth.wantPk * 6n) throw new Error('AlienDB wide PK sample checksum mismatch');
  const pkPure50kMs = Math.max(0.01, (pk300Res.ms - pk50Res.ms) / 5.0);

  // 10k secondary B+Tree index lookups: stateless E2E + differential pure in-Wasm batch (delta = 50k / 5)
  e = await freshExports();
  const idx10Res = measureMedian(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(IDX_LOOKUPS)));
  if (idx10Res.val !== truth.wantIdx) {
    throw new Error(`AlienDB idx checksum mismatch: got ${idx10Res.val}, want ${truth.wantIdx}`);
  }
  e = await freshExports();
  const idx60Res = measureMedian(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(IDX_LOOKUPS * 6)));
  if (idx60Res.val !== truth.wantIdx * 6n) throw new Error('AlienDB wide secondary sample checksum mismatch');
  const idxPure10kMs = Math.max(0.01, (idx60Res.ms - idx10Res.ms) / 5.0);

  e = await freshExports();
  const idx5k = measureMedian(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(SHORT_IDX_LOOKUPS)), RUNS, expect('AlienDB secondary index', truth.wantIdx5k));
  if (idx5k.val !== truth.wantIdx5k) throw new Error('AlienDB 5k secondary index checksum mismatch');

  // Match heap state in both arms of the 50x SUM differential.
  const sum50 = [], sumDiff = [];
  for (let r = -1; r < RUNS; r++) {
    const pair = [];
    for (const mult of r % 2 ? [11, 1] : [1, 11]) {
      e = await freshExports();
      const t0 = performance.now();
      const value = e.alndb_wasm_sum_ge(BigInt(N_ROWS), BigInt(SUM_THRESH), BigInt(SUM_REPS * mult));
      pair[mult === 1 ? 0 : 1] = performance.now() - t0;
      expect('AlienDB aggregate', truth.wantSumGe)(value);
    }
    if (r >= 0) { sum50.push(pair[0]); sumDiff.push((pair[1] - pair[0]) / 10); }
  }
  const sumPure50xMs = Math.max(0.01, median(sumDiff));

  // Use separate instances for large samples so repeated snapshot construction cannot
  // exhaust a single instance's heap. Instance creation is outside the timed interval.
  const aggPair = [];
  for (let sample = 0; sample <= RUNS; sample++) {
    const pair = [];
    for (const reps of sample % 2 ? [101n, 1n] : [1n, 101n]) {
      e = await freshExports();
      const start = performance.now();
      const value = e.alndb_wasm_sum_ge(BigInt(AGG_ROWS), BigInt(SUM_THRESH), reps);
      pair[reps === 1n ? 0 : 1] = performance.now() - start;
      if (value !== truth.wantSum50k) throw new Error('AlienDB 50k-row aggregate checksum mismatch');
    }
    if (sample > 0) aggPair.push(pair);
  }
  const aggStatelessMs = median(aggPair.map(([one]) => one));
  const aggMarginalMs = median(aggPair.map(([one, many]) => (many - one) / 100));
  return {
    pk_50k_in_wasm_batch_ms: +pkPure50kMs.toFixed(3),
    pk_50k_js_wasm_boundary_ms: +bnd50kRes.ms.toFixed(3),
    pk_50k_projected_per_call_ms: +(pkPure50kMs + bnd50kRes.ms).toFixed(3),
    pk_50k_stateless_e2e_ms: +pk50Res.ms.toFixed(3),
    idx_10k_in_wasm_batch_ms: +idxPure10kMs.toFixed(3),
    idx_10k_js_wasm_boundary_ms: +bnd10kRes.ms.toFixed(3),
    idx_10k_projected_per_call_ms: +(idxPure10kMs + bnd10kRes.ms).toFixed(3),
    idx_10k_stateless_e2e_ms: +idx10Res.ms.toFixed(3),
    idx_5k_stateless_e2e_ms: +idx5k.ms.toFixed(3),
    sum_50k_rows_stateless_e2e_ms: +aggStatelessMs.toFixed(3),
    sum_50k_rows_marginal_ms: aggMarginalMs > 0 ? +aggMarginalMs.toFixed(3) : null,
    sum_ge_50x_in_wasm_batch_ms: +sumPure50xMs.toFixed(3),
    sum_ge_50x_stateless_e2e_ms: +median(sum50).toFixed(3),
  };
}

// Verify full-profile operations that have no equivalent in the sql.js benchmark.
async function benchAlienMultimodal(freshExports, truth) {
  // Multimodal AQL 1: HNSW 1k x 64-d (build + 50 queries, pure 50 queries, exact brute-force Recall@10)
  let e = await freshExports();
  const hnsw50Res = measureMedian(() => e.alndb_wasm_hnsw_query(1000n, 64n, 50n, 10n), 3);
  e = await freshExports();
  const hnsw250Res = measureMedian(() => e.alndb_wasm_hnsw_query(1000n, 64n, 250n, 10n), 3);
  if (hnsw50Res.val <= 0n || hnsw250Res.val < hnsw50Res.val) {
    throw new Error(`AlienDB HNSW query checksum invalid: q50=${hnsw50Res.val}, q250=${hnsw250Res.val}`);
  }
  const hnswPure50qMs = Math.max(0.01, (hnsw250Res.ms - hnsw50Res.ms) / 4.0);
  const hnswBuildMs = Math.max(0.01, hnsw50Res.ms - hnswPure50qMs);
  e = await freshExports();
  const hnswRecallBps = Number(e.alndb_wasm_hnsw_recall_bps(1000n, 64n, 50n, 10n));
  if (hnswRecallBps < 9500) {
    throw new Error(`AlienDB HNSW Recall@10 too low: ${hnswRecallBps} bps`);
  }

  // Multimodal AQL 2: BM25 FTS 2k docs + 200 queries + ground-truth verification
  e = await freshExports();
  const fts200Res = measureMedian(() => e.alndb_wasm_fts_bench(2000n, 200n, 10n));
  e = await freshExports();
  const fts1200Res = measureMedian(() => e.alndb_wasm_fts_bench(2000n, 1200n, 10n));
  if (fts200Res.val <= 0n || fts1200Res.val < fts200Res.val) {
    throw new Error(`AlienDB FTS query checksum invalid: q200=${fts200Res.val}, q1200=${fts1200Res.val}`);
  }
  const ftsPure200qMs = Math.max(0.01, (fts1200Res.ms - fts200Res.ms) / 5.0);
  const ftsBuildMs = Math.max(0.01, fts200Res.ms - ftsPure200qMs);
  e = await freshExports();
  const ftsVerify = Number(e.alndb_wasm_fts_verify(2000n));
  if (ftsVerify !== 1) {
    throw new Error(`AlienDB FTS ground-truth verification failed: ${ftsVerify}`);
  }

  // Multimodal AQL 3: Reactive incremental view over real DbSnap (256 rows, 10k ticks)
  e = await freshExports();
  const reactRes = measureMedian(() => e.alndb_wasm_reactive_bench(256n, 10000n, BigInt(SUM_THRESH)));
  if (reactRes.val !== truth.wantReact) {
    throw new Error(`AlienDB reactive checksum mismatch: got ${reactRes.val}, want ${truth.wantReact}`);
  }

  return {
    hnsw_1k_64d_build_ms: +hnswBuildMs.toFixed(3),
    hnsw_1k_64d_50q_ms: +hnswPure50qMs.toFixed(3),
    hnsw_1k_64d_total_ms: +hnsw50Res.ms.toFixed(3),
    hnsw_50q_checksum: hnsw50Res.val.toString(),
    hnsw_recall_at_10_bps: hnswRecallBps,
    hnsw_recall_at_10_pct: +(hnswRecallBps / 100.0).toFixed(2),
    fts_2k_build_ms: +ftsBuildMs.toFixed(3),
    fts_2k_200q_ms: +ftsPure200qMs.toFixed(3),
    fts_2k_total_ms: +fts200Res.ms.toFixed(3),
    fts_200q_checksum: fts200Res.val.toString(),
    fts_ground_truth_verified: true,
    reactive_10k_ticks_ms: +reactRes.ms.toFixed(3),
    reactive_verified_sum: reactRes.val.toString(),
  };
}

// Match the per-row host-call shape without claiming a database write per call.
// Allocate/free outside the timed interval, like the SQL schema/prepare/close.
async function benchHostStaging(wasmPath, truth) {
  const bytes = fs.readFileSync(wasmPath);
  const module = await WebAssembly.compile(bytes);
  if (WebAssembly.Module.imports(module).length !== 0) throw new Error('Host staging adapter has imports');
  const e = new WebAssembly.Instance(module, {}).exports;
  const size = N_ROWS * 24;
  const totals = [], stages = [], commits = [];
  for (let sample = 0; sample <= RUNS; sample++) {
    const allocation = e.alien_wasm_alloc(size);
    if (!allocation) throw new Error('alien_wasm_alloc failed');
    const ptr = BigInt(allocation);
    try {
      const start = performance.now();
      for (let id = 0; id < N_ROWS; id++) {
        const pk = BigInt(id);
        if (e.alndb_stage_row(ptr, pk, pk, BigInt(genBal(id)), BigInt(genCode(id))) !== 1n) {
          throw new Error(`AlienDB host staging failed at row ${id}`);
        }
      }
      const staged = performance.now();
      const count = e.alndb_put_staged_batch(ptr, BigInt(N_ROWS), -1n);
      const end = performance.now();
      if (sample > 0) {
        totals.push(end - start);
        stages.push(staged - start);
        commits.push(end - staged);
      }
      if (count !== BigInt(N_ROWS)) throw new Error('AlienDB host staging count mismatch');
      // Verify these exact bytes on an isolated heap. A second unmeasured build
      // on the measured heap would change the next sample's GC state.
      const verifier = new WebAssembly.Instance(module, {}).exports;
      const copy = verifier.alien_wasm_alloc(size);
      if (!copy) throw new Error('verifier allocation failed');
      try {
        new Uint8Array(verifier.memory.buffer, copy, size).set(new Uint8Array(e.memory.buffer, allocation, size));
        expect(`AlienDB staging checksum, sample ${sample}`, truth.wantSumGe)(
          verifier.alndb_put_staged_batch(BigInt(copy), BigInt(N_ROWS), BigInt(SUM_THRESH)));
      } finally {
        verifier.alien_wasm_free(copy, size);
      }
    } finally {
      e.alien_wasm_free(allocation, size);
    }
  }
  return {
    wasm_raw_bytes: bytes.length,
    wasm_gzip_bytes: zlib.gzipSync(bytes, { level: 9 }).length,
    insert_10k_js_per_row_transaction_ms: +median(totals).toFixed(3),
    stage_10k_js_per_row_ms: +median(stages).toFixed(3),
    bulk_commit_10k_ms: +median(commits).toFixed(3),
    transaction_10k_samples_ms: totals.map(n => +n.toFixed(3)),
  };
}

async function main() {
  const opts = parseArgs(process.argv);
  const runtimeName = typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}`;
  const tmpDir = opts.wasm && opts.liteWasm && opts.hostRowsWasm ? '' : fs.mkdtempSync(path.join(os.tmpdir(), 'alndb_w10_bench_'));
  try {
    const wasmPath = opts.wasm || buildAlienWasm(tmpDir, 'embed_wasm', 'none', opts.gcSize);
    const litePath = opts.liteWasm || buildAlienWasm(tmpDir, 'embed_lite_wasm', 'none', opts.gcSize);
    const hostRowsPath = opts.hostRowsWasm || buildAlienWasm(tmpDir, 'embed_wasm_host_rows', 'ffi', opts.gcSize);
    const { initSqlJs, distDir, entryPath } = loadSqlJs(opts.sqljs);
    const truth = computeGroundTruth();

    const sqljs = await benchSqlJs(initSqlJs, distDir, entryPath, truth);
    const aliendb = await benchAlienWasm(wasmPath, truth);
    const lite = await benchAlienWasm(litePath, truth, true);
    const hostRows = await benchHostStaging(hostRowsPath, truth);

    const report = {
      runtime: runtimeName,
      alien_gc_size_bytes: opts.gcSize ? Number(opts.gcSize) : null,
      insert_methodology: {
        diagnostic_builds: 'The auxiliary builds entirely inside Wasm use fresh instances; instantiation is outside the timer. Scored packed and host staged ingestion reuse their instances.',
        build_10k_js_batch_ms: 'Exchange buffer allocation, JS packing and one Wasm bulk load with secondary index build. Verification and freeing are outside the timer.',
        build_10k_in_wasm_staged_ms: 'Full: generate and stage rows with the growing transaction buffer, then construct indexes and a balance ColSegment. Lite: known-size lanes plus indexed snapshot and ColSegment; not a public transaction benchmark.',
        build_10k_single_row_ms: 'One host call: 10k persistent row writes and index maintenance inside Wasm. Each sample uses a fresh instance, initialized outside its timer.',
        insert_10k_js_per_row_transaction_ms: 'AlienDB FFI adapter (zero Wasm imports, no persistent heap roots): 10k alndb_stage_row calls into caller-owned linear memory, then alndb_put_staged_batch builds the snapshot and index. Buffer allocation/free excluded. sql.js: BEGIN, one prepared insert per row with live secondary index, COMMIT. Schema and preparation excluded. Same per-row host-call shape, different index maintenance.',
      },
      dataset: {
        rows: N_ROWS,
        pk_lookups: PK_LOOKUPS,
        idx_lookups: IDX_LOOKUPS,
        short_idx_lookups: SHORT_IDX_LOOKUPS,
        large_aggregate_rows: AGG_ROWS,
        sum_reps: SUM_REPS,
        sum_thresh: SUM_THRESH,
        runs_median: RUNS,
      },
      checksums: {
        pk_50k: truth.wantPk.toString(),
        bnd_10k: truth.wantBnd10k.toString(),
        idx_10k: truth.wantIdx.toString(),
        idx_5k: truth.wantIdx5k.toString(),
        sum_ge: truth.wantSumGe.toString(),
        sum_ge_50k_rows: truth.wantSum50k.toString(),
        reactive_10k: truth.wantReact.toString(),
      },
      aliendb_aql_wasm32: aliendb,
      aliendb_lite_wasm32: lite,
      aliendb_host_rows_wasm32: hostRows,
      sql_js: sqljs,
      sweep_medians_ms: {
        // Directly measured stateless query latency where noted; aggregate excludes build.
        packed_10k: [aliendb.build_10k_js_batch_ms, sqljs.build_10k_ms],
        staged_10k_host_calls: [hostRows.insert_10k_js_per_row_transaction_ms, sqljs.insert_10k_js_per_row_transaction_ms],
        pk_50k_stateless: [aliendb.pk_50k_stateless_e2e_ms, sqljs.pk_50k_ms],
        secondary_5k_stateless: [aliendb.idx_5k_stateless_e2e_ms, sqljs.idx_5k_ms],
        aggregate_50k_rows_excluding_build: [aliendb.sum_50k_rows_marginal_ms, sqljs.sum_50k_rows_ms],
      },
      ratios: {
        insert_10k_js_per_row_transaction_speedup: +(sqljs.insert_10k_js_per_row_transaction_ms / hostRows.insert_10k_js_per_row_transaction_ms).toFixed(2),
        gzip_total_size_ratio_sqljs_over_aliendb: +(sqljs.total_gzip_bytes / aliendb.total_gzip_bytes).toFixed(2),
        cold_start_speedup: +(sqljs.cold_start_ms / aliendb.cold_start_ms).toFixed(2),
        build_10k_speedup: +(sqljs.build_10k_ms / aliendb.build_10k_js_batch_ms).toFixed(2),
        build_10k_js_batch_speedup: +(sqljs.build_10k_ms / aliendb.build_10k_js_batch_ms).toFixed(2),
        build_10k_in_wasm_speedup: +(sqljs.build_10k_ms / aliendb.build_10k_in_wasm_ms).toFixed(2),
        build_10k_single_row_speedup: +(sqljs.build_10k_ms / aliendb.build_10k_single_row_ms).toFixed(2),
        pk_50k_in_wasm_batch_speedup: +(sqljs.pk_50k_ms / aliendb.pk_50k_in_wasm_batch_ms).toFixed(2),
        pk_50k_projected_per_call_speedup: +(sqljs.pk_50k_ms / aliendb.pk_50k_projected_per_call_ms).toFixed(2),
        idx_10k_in_wasm_batch_speedup: +(sqljs.idx_10k_ms / aliendb.idx_10k_in_wasm_batch_ms).toFixed(2),
        idx_10k_projected_per_call_speedup: +(sqljs.idx_10k_ms / aliendb.idx_10k_projected_per_call_ms).toFixed(2),
        sum_ge_50x_in_wasm_batch_speedup: +(sqljs.sum_ge_50x_ms / aliendb.sum_ge_50x_in_wasm_batch_ms).toFixed(2),
      },
    };

    console.log(`=== AlienDB Pure AQL (wasm32) vs sql.js [${runtimeName}] ===`);
    console.log(`Wasm size (raw / gzip):  AlienDB=${aliendb.wasm_raw_bytes} B / ${aliendb.wasm_gzip_bytes} B (0 B JS glue) vs sql.js=${sqljs.total_raw_bytes} B / ${sqljs.total_gzip_bytes} B (${sqljs.wasm_gzip_bytes} B wasm + ${sqljs.js_glue_gzip_bytes} B js)`);
    console.log(`Cold start:              AlienDB=${aliendb.cold_start_ms} ms vs sql.js=${sqljs.cold_start_ms} ms (${report.ratios.cold_start_speedup}x)`);
    console.log(`10k insert + B+Tree idx: AlienDB JS-packed alndb_put_batch=${aliendb.build_10k_js_batch_ms} ms (in-wasm=${aliendb.build_10k_in_wasm_ms} ms, 1-by-1 single=${aliendb.build_10k_single_row_ms} ms) vs sql.js=${sqljs.build_10k_ms} ms (${report.ratios.build_10k_speedup}x JS-batch / ${report.ratios.build_10k_in_wasm_speedup}x in-wasm)`);
    console.log(`AlienDB-only 10k build and projection: full growing stage=${aliendb.build_10k_in_wasm_staged_ms} ms; lite known-size lanes=${lite.build_10k_in_wasm_staged_ms} ms`);
    console.log(`10k lite inserts: JS-packed=${lite.build_10k_js_batch_ms} ms, single-row writes inside Wasm=${lite.build_10k_single_row_ms} ms`);
    console.log(`10k per-row host calls: AlienDB FFI staging + bulk commit=${hostRows.insert_10k_js_per_row_transaction_ms} ms (staging=${hostRows.stage_10k_js_per_row_ms}, commit=${hostRows.bulk_commit_10k_ms} ms) vs sql.js BEGIN/INSERTs/COMMIT with live index=${sqljs.insert_10k_js_per_row_transaction_ms} ms (${report.ratios.insert_10k_js_per_row_transaction_speedup}x)`);
    console.log(`50k PK lookups:          AlienDB in-wasm=${aliendb.pk_50k_in_wasm_batch_ms} ms (+${aliendb.pk_50k_js_wasm_boundary_ms} ms 50k JS->Wasm = ${aliendb.pk_50k_projected_per_call_ms} ms per-call; stateless E2E=${aliendb.pk_50k_stateless_e2e_ms} ms) vs sql.js=${sqljs.pk_50k_ms} ms`);
    console.log(`10k B+Tree idx lookups:  AlienDB in-wasm=${aliendb.idx_10k_in_wasm_batch_ms} ms (+${aliendb.idx_10k_js_wasm_boundary_ms} ms 10k JS->Wasm = ${aliendb.idx_10k_projected_per_call_ms} ms per-call; stateless E2E=${aliendb.idx_10k_stateless_e2e_ms} ms) vs sql.js=${sqljs.idx_10k_ms} ms`);
    console.log(`50x SUM(bal>=50000):     AlienDB ColSegment=${aliendb.sum_ge_50x_in_wasm_batch_ms} ms (stateless E2E=${aliendb.sum_ge_50x_stateless_e2e_ms} ms) vs sql.js=${sqljs.sum_ge_50x_ms} ms (${report.ratios.sum_ge_50x_in_wasm_batch_speedup}x)`);
    console.log('Sweep comparison (ms, AlienDB / sql.js):', JSON.stringify(report.sweep_medians_ms));
    console.log(`Multimodal AQL (same .wasm, N/A in sql.js):`);
    console.log(`  HNSW 1k x 64-d:        build=${aliendb.multimodal.hnsw_1k_64d_build_ms} ms, 50q=${aliendb.multimodal.hnsw_1k_64d_50q_ms} ms, Recall@10=${aliendb.multimodal.hnsw_recall_at_10_pct}% (${aliendb.multimodal.hnsw_recall_at_10_bps} bps)`);
    console.log(`  BM25 FTS 2k docs:      build=${aliendb.multimodal.fts_2k_build_ms} ms, 200q=${aliendb.multimodal.fts_2k_200q_ms} ms, ground_truth=PASS`);
    console.log(`  Reactive 10k ticks:    ${aliendb.multimodal.reactive_10k_ticks_ms} ms (sum=${aliendb.multimodal.reactive_verified_sum}, ColSegment-verified=PASS)`);
    console.log('WASM_VS_SQLJS_BENCH_OK');

    if (opts.outJson) {
      fs.writeFileSync(opts.outJson, JSON.stringify(report, null, 2) + '\n');
    }
  } finally {
    if (tmpDir) fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

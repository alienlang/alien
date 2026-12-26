// bench/db/bench_wasm_vs_sqljs.mjs -- V8 or JavaScriptCore side of bench/db/bench_wasm_vs_sqljs.aln.
// AlienDB Wasm and sql.js run in this one process. The timed loops must stay in JavaScript: both databases pay the same
// host call costs. Options, builds, checks, statistics and the report are in Alien.
//
// Keep the work between the timers and the shape of these functions: both change the JIT code and the heap that a sample
// meets. With the read-back of staged rows in a helper, Node staged them 16% faster. Without main(), Bun ran the sql.js
// lookups 7% faster.
//
// usage: bench_wasm_vs_sqljs.mjs <job.json>, prints every elapsed time and every answer as JSON
// Each list but cold starts with the warm-up sample. Answers are read back between samples, outside the timer.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { execFileSync } from 'node:child_process';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const job = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const RUNS = job.runs;

// Sizes that the timed loops use. A size that differs from the one in Alien gives wrong answers there.
const N_ROWS = 10000;
const PK_LOOKUPS = 50000;
const IDX_LOOKUPS = 10000;
const SHORT_IDX_LOOKUPS = 5000;
const AGG_ROWS = 50000;
const SUM_REPS = 50;
const SUM_THRESH = 50000;

function genBal(id) {
  return ((id * 7919) + 13) % 100000;
}

function genCode(id) {
  return ((id * 31337) + 7) % 5000;
}

function probeKey(i, n) {
  return ((i % n) * (2654435761 % n)) % n;
}

// Checksums of every workload, computed before the first timer as they always were here. Alien computes them too and
// compares both. This work also shapes what follows: it trains the engine on the helpers above and fills its heap. On V8
// the sql.js inserts are otherwise up to 10% slower in some runs, which would favor AlienDB.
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

function measure(fn, runs = RUNS, answer = v => v) {
  const ms = [], got = [];
  let lastVal = null;
  for (let r = -1; r < runs; r++) {
    const t0 = performance.now();
    lastVal = fn();
    const elapsed = performance.now() - t0;
    got.push(answer(lastVal));
    ms.push(elapsed);
  }
  return { ms, got };
}

const sizes = bytes => ({ raw: bytes.length, gzip: zlib.gzipSync(bytes, { level: 9 }).length });

// Cold starts need a new process per sample: initSqlJs and the engine cache what an earlier call compiled.
const coldStarts = (script, ...args) => Array.from({ length: RUNS }, () =>
  Number(execFileSync(process.execPath, ['-e', script, ...args], { encoding: 'utf8' }).trim().split('\n').pop()));

const COLD_SQLJS = `
const fs = require("fs");
const initSqlJs = require(process.argv[1]);
const wasmBytes = fs.readFileSync(process.argv[2]);
(async () => {
  const t0 = performance.now();
  const SQL = await initSqlJs({ wasmBinary: wasmBytes });
  const db = new SQL.Database();
  db.close();
  console.log((performance.now() - t0).toFixed(6));
})().catch((e) => { console.error(e); process.exit(1); });`;

const COLD_ALIEN = `
const fs = require("fs");
const wasmBytes = fs.readFileSync(process.argv[1]);
(async () => {
  const t0 = performance.now();
  const { instance } = await WebAssembly.instantiate(wasmBytes, {});
  const v = instance.exports.alndb_wasm_ping(42n);
  if (v !== 32611n) throw new Error("ping mismatch: " + v);
  console.log((performance.now() - t0).toFixed(6));
})().catch((e) => { console.error(e); process.exit(1); });`;

function loadSqlJs() {
  for (const name of job.sqljs) {
    try { return [require(name), require.resolve(name)]; } catch { /* try the next one */ }
  }
  throw new Error('sql.js not found; pass --sqljs <path-to-sql.js-pkg> or set SQLJS_DIR');
}

const ACCOUNTS_DDL = 'CREATE TABLE accounts (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, balance INTEGER NOT NULL, tier INTEGER NOT NULL)';
const INDEX_DDL = 'CREATE INDEX idx_code ON accounts(code)';

// Time BEGIN, individual prepared INSERT calls and COMMIT only. A live index is
// already present and maintained for each insert; schema/prepare are excluded.
function sqlTransaction(SQL) {
  const ms = [], got = [];
  for (let sample = 0; sample <= RUNS; sample++) {
    const db = new SQL.Database();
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
      ms.push(elapsed);
    } finally {
      ins.free();
    }
    const [[, sum]] = db.exec('SELECT COUNT(*), SUM(balance) FROM accounts WHERE balance >= 50000')[0].values;
    const [[total]] = db.exec('SELECT COUNT(*) FROM accounts')[0].values;
    got.push([total, sum]);
    db.close();
  }
  return { ms, got };
}

async function sqlJs(initSqlJs, entry) {
  const wasmPath = path.join(path.dirname(entry), 'sql-wasm.wasm');
  const wasm = fs.readFileSync(wasmPath);
  const glue = fs.readFileSync(path.join(path.dirname(entry), 'sql-wasm.js'));
  const out = { wasm: sizes(wasm), glue: sizes(glue), cold: coldStarts(COLD_SQLJS, entry, wasmPath) };
  const SQL = await initSqlJs({ wasmBinary: wasm });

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

  out.build = measure(buildDb, RUNS, db => {
    const [totals] = db.exec('SELECT COUNT(*), SUM(CASE WHEN balance >= 50000 THEN balance ELSE 0 END) FROM accounts')[0].values;
    db.close();
    return totals;
  });
  const db = buildDb();
  const pkStmt = db.prepare('SELECT balance FROM accounts WHERE id = ?');
  out.pk = measure(() => {
    let acc = 0n;
    for (let i = 0; i < PK_LOOKUPS; i++) {
      pkStmt.bind([probeKey(i, N_ROWS)]);
      if (pkStmt.step()) acc += BigInt(pkStmt.get()[0]);
      pkStmt.reset();
    }
    return acc;
  });
  pkStmt.free();
  const idxStmt = db.prepare('SELECT balance FROM accounts WHERE code = ?');
  const runIdx = (n) => measure(() => {
    let acc = 0n;
    for (let i = 0; i < n; i++) {
      idxStmt.bind([genCode(probeKey(i, N_ROWS))]);
      while (idxStmt.step()) acc += BigInt(idxStmt.get()[0]);
      idxStmt.reset();
    }
    return acc;
  });
  out.idx = runIdx(IDX_LOOKUPS);
  out.idx5k = runIdx(SHORT_IDX_LOOKUPS);
  idxStmt.free();
  const sumStmt = db.prepare('SELECT SUM(balance) FROM accounts WHERE balance >= ?');
  out.sum = measure(() => {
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
  const aggDb = buildDb(AGG_ROWS);
  const aggStmt = aggDb.prepare('SELECT SUM(balance) FROM accounts WHERE balance >= ?');
  out.agg = measure(() => {
    aggStmt.bind([SUM_THRESH]);
    const value = aggStmt.step() ? BigInt(aggStmt.get()[0]) : 0n;
    aggStmt.reset();
    return value;
  });
  aggStmt.free();
  aggDb.close();
  out.txn = sqlTransaction(SQL);
  return out;
}

// Use an independent instance per sample for auxiliary in-Wasm build diagnostics.
async function diagnosticBuild(fresh, name) {
  const ms = [], got = [];
  for (let r = -1; r < RUNS; r++) {
    const e = await fresh();
    const t0 = performance.now();
    const count = e[name](BigInt(N_ROWS));
    const elapsed = performance.now() - t0;
    got.push(count);
    ms.push(elapsed);
  }
  return { ms, got };
}

// Pack 10k rows in JavaScript and load them with one alndb_put_batch call. One instance serves all samples.
async function packed(fresh) {
  const e = await fresh();
  // Four little-endian stores per row, with the same non-NUL u28 wire format.
  const packedU28 = (v) => 0x80808080 | (v & 0x7f) | ((v & 0x3f80) << 1) |
    ((v & 0x1fc000) << 2) | ((v & 0xfe00000) << 3);
  const ms = [], got = [];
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
      // Read back exactly the timed sample's bytes without changing its heap state.
      const verifier = await fresh();
      const copy = verifier.alien_wasm_alloc(sz);
      if (!copy) throw new Error('verifier allocation failed');
      try {
        new Uint8Array(verifier.memory.buffer, copy, sz).set(new Uint8Array(e.memory.buffer, ptr, sz));
        got.push([count, verifier.alndb_put_batch(copy, BigInt(N_ROWS), BigInt(SUM_THRESH))]);
      } finally { verifier.alien_wasm_free(copy, sz); }
      ms.push(elapsed);
    } finally { e.alien_wasm_free(ptr, sz); }
  }
  return { ms, got };
}

async function ingest(wasm) {
  const bytes = fs.readFileSync(wasm);
  const size = sizes(bytes), cold = coldStarts(COLD_ALIEN, wasm);
  const mod = await WebAssembly.compile(bytes);
  const fresh = async () => (await WebAssembly.instantiate(mod, {})).exports;
  return [fresh, {
    wasm: size,
    cold,
    packed: await packed(fresh),
    build: await diagnosticBuild(fresh, 'alndb_wasm_build_10k'),
    single: await diagnosticBuild(fresh, 'alndb_wasm_build_10k_single'),
    staged: await diagnosticBuild(fresh, 'alndb_wasm_build_staged'),
  }];
}

async function queries(fresh) {
  const out = {};
  let e = await fresh();
  out.ping50k = measure(() => {
    let acc = 0n;
    for (let i = 0; i < PK_LOOKUPS; i++) {
      acc += e.alndb_wasm_ping(BigInt(probeKey(i, N_ROWS)));
    }
    return acc;
  });
  out.ping10k = measure(() => {
    let acc = 0n;
    for (let i = 0; i < IDX_LOOKUPS; i++) {
      acc += e.alndb_wasm_ping(BigInt(probeKey(i, N_ROWS)));
    }
    return acc;
  });
  e = await fresh();
  out.pk = measure(() => e.alndb_wasm_pk_batch(BigInt(N_ROWS), BigInt(PK_LOOKUPS)));
  e = await fresh();
  out.pk6x = measure(() => e.alndb_wasm_pk_batch(BigInt(N_ROWS), BigInt(PK_LOOKUPS * 6)));
  e = await fresh();
  out.idx = measure(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(IDX_LOOKUPS)));
  e = await fresh();
  out.idx6x = measure(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(IDX_LOOKUPS * 6)));
  e = await fresh();
  out.idx5k = measure(() => e.alndb_wasm_idx_batch(BigInt(N_ROWS), BigInt(SHORT_IDX_LOOKUPS)));

  // Match heap state in both arms of the 50x SUM differential.
  out.sum = { one: [], many: [], got: [] };
  for (let r = -1; r < RUNS; r++) {
    const pair = [];
    for (const mult of r % 2 ? [11, 1] : [1, 11]) {
      e = await fresh();
      const t0 = performance.now();
      const value = e.alndb_wasm_sum_ge(BigInt(N_ROWS), BigInt(SUM_THRESH), BigInt(SUM_REPS * mult));
      pair[mult === 1 ? 0 : 1] = performance.now() - t0;
      out.sum.got.push(value);
    }
    out.sum.one.push(pair[0]);
    out.sum.many.push(pair[1]);
  }
  // Use separate instances for large samples so repeated snapshot construction cannot
  // exhaust a single instance's heap. Instance creation is outside the timed interval.
  out.agg = { one: [], many: [], got: [] };
  for (let sample = 0; sample <= RUNS; sample++) {
    const pair = [];
    for (const reps of sample % 2 ? [101n, 1n] : [1n, 101n]) {
      e = await fresh();
      const start = performance.now();
      const value = e.alndb_wasm_sum_ge(BigInt(AGG_ROWS), BigInt(SUM_THRESH), reps);
      pair[reps === 1n ? 0 : 1] = performance.now() - start;
      out.agg.got.push(value);
    }
    out.agg.one.push(pair[0]);
    out.agg.many.push(pair[1]);
  }
  return out;
}

// Full-profile operations that have no equivalent in the sql.js benchmark.
async function multimodal(fresh) {
  const out = {};
  let e = await fresh();
  out.hnsw50 = measure(() => e.alndb_wasm_hnsw_query(1000n, 64n, 50n, 10n), 3);
  e = await fresh();
  out.hnsw250 = measure(() => e.alndb_wasm_hnsw_query(1000n, 64n, 250n, 10n), 3);
  e = await fresh();
  out.recall = e.alndb_wasm_hnsw_recall_bps(1000n, 64n, 50n, 10n);
  e = await fresh();
  out.fts200 = measure(() => e.alndb_wasm_fts_bench(2000n, 200n, 10n));
  e = await fresh();
  out.fts1200 = measure(() => e.alndb_wasm_fts_bench(2000n, 1200n, 10n));
  e = await fresh();
  out.fts_verify = e.alndb_wasm_fts_verify(2000n);
  e = await fresh();
  out.reactive = measure(() => e.alndb_wasm_reactive_bench(256n, 10000n, BigInt(SUM_THRESH)));
  return out;
}

// Match the per-row host-call shape without claiming a database write per call.
// Allocate/free outside the timed interval, like the SQL schema/prepare/close.
async function hostStaging(wasm) {
  const bytes = fs.readFileSync(wasm);
  const module = await WebAssembly.compile(bytes);
  const e = new WebAssembly.Instance(module, {}).exports;
  const size = N_ROWS * 24;
  const total = [], stage = [], commit = [], got = [];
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
      total.push(end - start);
      stage.push(staged - start);
      commit.push(end - staged);
      // A second unmeasured build on the measured heap would change the next sample's GC state.
      const verifier = new WebAssembly.Instance(module, {}).exports;
      const copy = verifier.alien_wasm_alloc(size);
      if (!copy) throw new Error('verifier allocation failed');
      try {
        new Uint8Array(verifier.memory.buffer, copy, size).set(new Uint8Array(e.memory.buffer, allocation, size));
        got.push([count, verifier.alndb_put_staged_batch(BigInt(copy), BigInt(N_ROWS), BigInt(SUM_THRESH))]);
      } finally {
        verifier.alien_wasm_free(copy, size);
      }
    } finally {
      e.alien_wasm_free(allocation, size);
    }
  }
  return { wasm: sizes(bytes), imports: WebAssembly.Module.imports(module).length, total, stage, commit, got };
}

async function main() {
  const out = { runtime: typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}` };
  const sql = loadSqlJs();
  out.truth = Object.values(computeGroundTruth());
  out.sqljs = await sqlJs(...sql);
  const [fresh, full] = await ingest(job.wasm);
  out.full = { ...full, ...await queries(fresh), ...await multimodal(fresh) };
  [, out.lite] = await ingest(job.lite);
  out.host = await hostStaging(job.host_rows);
  console.log(JSON.stringify(out, (_, v) => typeof v === 'bigint' ? `${v}` : v));
}

main().catch(err => { console.error(err); process.exit(1); });

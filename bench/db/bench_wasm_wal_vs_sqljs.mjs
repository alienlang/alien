#!/usr/bin/env node
// Run from the repo root under Node or Bun: ...mjs [--json results.json].
// Uses real files as a durable host proxy for OPFS/IndexedDB, not a browser API benchmark.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import os from 'node:os';
import path from 'node:path';

const require = createRequire(import.meta.url);
const here = process.cwd();
const sqlEntry = require.resolve('sql.js');
const sqlVersion = JSON.parse(fs.readFileSync(path.join(path.dirname(sqlEntry), '../package.json'))).version;
const RUNS = 5;
const BASE = 10000;
const FRAMES = 1000;
const CAP = 2 ** 20;
const balance = id => (id * 7919 + 13) % 100000;
const code = id => (id * 31337 + 7) % 5000;
const sum = count => Array.from({ length: count }, (_, id) => (id + 1) * balance(id)).reduce((a, b) => a + b, 0);
const median = xs => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)];
const ms = n => +n.toFixed(3);
const duration = fn => { const t = performance.now(); fn(); return performance.now() - t; };

// File creation/replacement syncs both the complete staging file and its publication.
function publish(file, bytes) {
  const staged = `${file}.new`;
  const fd = fs.openSync(staged, 'w');
  try {
    fs.writeFileSync(fd, bytes);
    fs.fsyncSync(fd);
  } finally { fs.closeSync(fd); }
  fs.renameSync(staged, file);
  const dir = fs.openSync(path.dirname(file), 'r');
  try { fs.fsyncSync(dir); } finally { fs.closeSync(dir); }
}

function append(file, bytes) {
  const fd = fs.openSync(file, 'a');
  try {
    fs.writeFileSync(fd, bytes);
    fs.fdatasyncSync(fd);
  } finally { fs.closeSync(fd); }
}

function repair(file, offset) {
  const fd = fs.openSync(file, 'r+');
  try {
    fs.ftruncateSync(fd, offset);
    fs.fdatasyncSync(fd);
  } finally { fs.closeSync(fd); }
}

function insert(db, start, count) {
  db.run('BEGIN');
  const stmt = db.prepare('INSERT INTO accounts VALUES (?, ?, ?, ?)');
  try {
    for (let i = start; i < start + count; i++) stmt.run([i, code(i), balance(i), i & 3]);
  } finally { stmt.free(); }
  db.run('COMMIT');
}

function sqlQuery(db) {
  return db.exec('SELECT COUNT(*), SUM((id + 1) * balance) FROM accounts')[0].values[0];
}

function verifySql(SQL, bytes, count) {
  const db = new SQL.Database(bytes);
  try { assert.deepEqual(sqlQuery(db), [count, sum(count)]); }
  finally { db.close(); }
}

// Keep the Wasm exchange allocation alive, but reacquire views after memory growth.
function bridge(mod) {
  let checkpointStart;
  const e = new WebAssembly.Instance(mod, { env: { checkpoint_start: () => { checkpointStart = performance.now(); } } }).exports;
  const ptr = e.alien_wasm_alloc(CAP * 2);
  assert(ptr > 0);
  const output = ptr + CAP;
  const ptrSize = BigInt(CAP);
  function read(n) {
    assert(n > 0n && n <= ptrSize);
    return Buffer.from(new Uint8Array(e.memory.buffer, output, Number(n)));
  }
  function put(bytes) {
    assert(bytes.length <= CAP);
    new Uint8Array(e.memory.buffer, ptr, bytes.length).set(bytes);
  }
  return {
    base: () => read(e.wal_base(output, ptrSize)),
    frame: (lsn, start, count) => read(e.wal_append(output, ptrSize, BigInt(lsn), BigInt(start), BigInt(count))),
    replay(bytes, generation, lsn, count, checksum) {
      put(bytes);
      return Number(e.wal_replay_query(ptr, BigInt(bytes.length), BigInt(generation), BigInt(lsn), BigInt(count), BigInt(checksum)));
    },
    compact(bytes) {
      put(bytes);
      checkpointStart = undefined;
      const data = read(e.wal_compact(ptr, BigInt(bytes.length), output, ptrSize));
      assert(checkpointStart !== undefined);
      return { data, start: checkpointStart };
    },
  };
}

function measure(sample) {
  const samples = [];
  for (let i = 0; i <= RUNS; i++) {
    const value = sample(i % 2 === 1);
    if (i) samples.push(value);
  }
  const a = median(samples.map(s => s.alien));
  const b = median(samples.map(s => s.sql));
  const [first] = samples;
  for (const s of samples) assert.deepEqual(s.bytes, first.bytes);
  return { alien_ms: ms(a), sqljs_ms: ms(b), sqljs_over_alien: +(b / a).toFixed(3), bytes: first.bytes,
    samples_ms: samples.map(s => [ms(s.alien), ms(s.sql)]) };
}

function pair(alienFirst, a, b) {
  if (alienFirst) { const alien = a(); return { alien, sql: b() }; }
  const sql = b(); return { alien: a(), sql };
}

async function main() {
  assert(process.argv.length === 2 || (process.argv.length === 4 && process.argv[2] === '--json'));
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'alndb-w14-wal-'));
  try {
    const filesystem = Number(fs.statfsSync(tmp).type) >>> 0;
    assert(![0x01021994, 0x858458f6].includes(filesystem), 'Use TMPDIR on disk-backed storage, not tmpfs or ramfs');
    const wasm = path.join(tmp, 'wal.wasm');
    execFileSync(path.join(here, 'build/alien'), ['--target', 'wasm32', '--caps', 'ffi', '--strict-types', '-O2',
      '--gc-size', '16777216', '--lib', '--lib-dir', 'lib', '--file', 'bench/db/bench_wasm_wal_fixture.aln', '--out-obj', wasm]);
    const mod = new WebAssembly.Module(fs.readFileSync(wasm));
    assert.deepEqual(WebAssembly.Module.imports(mod).map(({ module, name, kind }) => ({ module, name, kind })),
      [{ module: 'env', name: 'checkpoint_start', kind: 'function' }]);
    const SQL = await require(sqlEntry)({ wasmBinary: fs.readFileSync(path.join(path.dirname(sqlEntry), 'sql-wasm.wasm')) });
    const baseline = new SQL.Database();
    baseline.run('CREATE TABLE accounts (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, balance INTEGER NOT NULL, tier INTEGER NOT NULL)');
    baseline.run('CREATE INDEX idx_code ON accounts(code)');
    insert(baseline, 0, BASE);
    const sqlBase = baseline.export();
    baseline.close();
    verifySql(SQL, sqlBase, BASE);
    const wal = bridge(mod);
    const base = wal.base();
    assert.equal(wal.replay(base, 1, 0, BASE, sum(BASE)), base.length);
    const log = path.join(tmp, 'accounts.wal');
    const sqlite = path.join(tmp, 'accounts.sqlite');

    function commit(count) {
      const checksum = sum(BASE + count);
      return measure(alienFirst => {
        const alien = bridge(mod);
        const db = new SQL.Database(sqlBase);
        insert(db, BASE, count); // Time persistence, not SQLite mutation.
        publish(log, base);
        let frameSize, exportSize;
        let times;
        try {
          times = pair(alienFirst, () => duration(() => {
            const frame = alien.frame(1, BASE, count);
            frameSize = frame.length;
            append(log, frame);
          }), () => duration(() => {
            const data = db.export();
            exportSize = data.length;
            publish(sqlite, data);
          }));
        } finally { db.close(); }
        const raw = fs.readFileSync(log);
        assert.equal(alien.replay(raw, 1, 1, BASE + count, checksum), raw.length);
        verifySql(SQL, fs.readFileSync(sqlite), BASE + count);
        return { ...times, bytes: { wal_delta: frameSize, sqlite_export: exportSize } };
      });
    }

    const frames = Array.from({ length: FRAMES }, (_, i) => wal.frame(i + 1, BASE + i, 1));
    const valid = Buffer.concat([base, ...frames]);
    const torn = Buffer.concat([valid, wal.frame(FRAMES + 1, BASE + FRAMES, 1).subarray(0, 27)]);
    const count = BASE + FRAMES;
    const checksum = sum(count);
    const final = new SQL.Database(sqlBase);
    insert(final, BASE, FRAMES);
    const sqlFinal = final.export();
    final.close();
    verifySql(SQL, sqlFinal, count);

    const result = {
      runtime: typeof Bun === 'undefined' ? `node ${process.version}` : `bun ${Bun.version}`,
      sqljs_version: sqlVersion, wasm_target: 'wasm32', nursery_bytes: 16777216, runs: RUNS,
      base_rows: BASE, replay_committed_frames: FRAMES, torn_tail_bytes: torn.length - valid.length,
      filesystem_magic: `0x${filesystem.toString(16)}`,
      methodology: {
        storage: 'POSIX filesystem proxy, not OPFS or IndexedDB latency. Includes caller-buffer copies and sync calls; no power-loss test.',
        commit: 'Persistence only: encode and fdatasync the WAL delta vs export and atomically publish the full SQLite image. Applying the transaction to the live DB is excluded on both sides.',
        reload: 'Read and recover 1000 commits plus repair the torn tail, then verify a weighted balance query. SQLite reads its last atomically published image, opens it, and runs the same query.',
        checkpoint: 'From already recovered state, encode and atomically publish generation 2 vs full SQLite export and publication. No old-generation deletion is timed.',
      },
      persist_100_row_commit: commit(100),
      persist_1000_row_commit: commit(1000),
      reload_and_query: measure(alienFirst => {
        const alien = bridge(mod);
        publish(log, torn);
        publish(sqlite, sqlFinal);
        let offset, query;
        const times = pair(alienFirst, () => duration(() => {
          offset = alien.replay(fs.readFileSync(log), 1, FRAMES, count, checksum);
          assert(offset >= 0);
          repair(log, offset);
        }), () => duration(() => {
          const db = new SQL.Database(fs.readFileSync(sqlite));
          try { query = sqlQuery(db); } finally { db.close(); }
        }));
        assert.deepEqual(query, [count, checksum]);
        assert.equal(offset, valid.length);
        assert.deepEqual(fs.readFileSync(log), valid);
        return { ...times, bytes: { wal_with_torn_tail: torn.length, sqlite_export: sqlFinal.length } };
      }),
      checkpoint: measure(alienFirst => {
        const alien = bridge(mod);
        const db = new SQL.Database(sqlFinal);
        let walSize, exportSize;
        const checkpoint = path.join(tmp, 'accounts.checkpoint');
        let times;
        try {
          times = pair(alienFirst, () => {
            const { data, start } = alien.compact(valid);
            walSize = data.length;
            publish(checkpoint, data);
            return performance.now() - start;
          }, () => duration(() => {
            const data = db.export();
            exportSize = data.length;
            publish(sqlite, data);
          }));
        } finally { db.close(); }
        const bytes = fs.readFileSync(checkpoint);
        assert.equal(alien.replay(bytes, 2, FRAMES, count, checksum), bytes.length);
        verifySql(SQL, fs.readFileSync(sqlite), count);
        return { ...times, bytes: { wal_checkpoint: walSize, sqlite_export: exportSize } };
      }),
    };
    const json = JSON.stringify(result, null, 2) + '\n';
    if (process.argv[3]) fs.writeFileSync(process.argv[3], json);
    process.stdout.write(json);
  } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
}

main().catch(err => { console.error(err); process.exitCode = 1; });

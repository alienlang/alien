// bench/db/bench_wasm_wal_vs_sqljs.mjs -- V8 or JavaScriptCore side of bench/db/bench_wasm_wal_vs_sqljs.aln.
// Both databases persist to real files from this one process, so the timed host work stays in JavaScript. Work
// between the timers keeps its old order and its checks, because the garbage it leaves decides when the next collection
// falls into a timer. Alien checks the answers again and holds the statistics and the report.
// usage: bench_wasm_wal_vs_sqljs.mjs <job.json>
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { createRequire } from 'node:module';
import path from 'node:path';

const require = createRequire(import.meta.url);
const { runs: RUNS, wasm, dir: tmp } = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
// Sizes that differ from the ones in Alien give wrong answers there.
const BASE = 10000;
const FRAMES = 1000;
const CAP = 2 ** 20;
const balance = id => (id * 7919 + 13) % 100000;
const code = id => (id * 31337 + 7) % 5000;
const sum = count => Array.from({ length: count }, (_, id) => (id + 1) * balance(id)).reduce((a, b) => a + b, 0);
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

// Balance query of a database with count rows, checked.
function verifySql(db, count) {
  try {
    const row = sqlQuery(db);
    assert.deepEqual(row, [count, sum(count)]);
    return row;
  } finally { db.close(); }
}

// Keep the Wasm exchange allocation alive, but reacquire views after memory growth.
function bridge(mod) {
  let checkpointStart, replayChecksum;
  const e = new WebAssembly.Instance(mod, { env: {
    checkpoint_start: () => { checkpointStart = performance.now(); },
    replay_checksum: value => { replayChecksum = value; },
  } }).exports;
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
    query(bytes, generation, lsn, count) {
      put(bytes);
      replayChecksum = undefined;
      return Number(e.wal_replay_query(ptr, BigInt(bytes.length), BigInt(generation), BigInt(lsn), BigInt(count)));
    },
    checksum(want) {
      assert.equal(replayChecksum, BigInt(want));
      return replayChecksum;
    },
    replay(bytes, generation, lsn, count, want) {
      return [this.query(bytes, generation, lsn, count), bytes.length, this.checksum(want)];
    },
    reload(bytes, generation, lsn, count) {
      put(bytes);
      return Number(e.wal_reload(ptr, BigInt(bytes.length), BigInt(generation), BigInt(lsn), BigInt(count)));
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

// One warm-up and RUNS samples in alternating order, each {alien, sql, bytes: [alien, sql], wal, sqlite}. wal is
// [bytes replayed, bytes given, checksum] and sqlite is [rows, checksum], both read back outside the timer.
function measure(sample) {
  return Array.from({ length: RUNS + 1 }, (_, i) => sample(i % 2 === 1));
}

function pair(alienFirst, a, b) {
  if (alienFirst) { const alien = a(); return { alien, sql: b() }; }
  const sql = b(); return { alien: a(), sql };
}

const mod = new WebAssembly.Module(fs.readFileSync(wasm));
const imports = WebAssembly.Module.imports(mod).map(({ module, name, kind }) => `${module}.${name}:${kind}`).sort();
const sqlEntry = require.resolve('sql.js');
const SQL = await require(sqlEntry)({ wasmBinary: fs.readFileSync(path.join(path.dirname(sqlEntry), 'sql-wasm.wasm')) });
const readSql = (bytes, count) => verifySql(new SQL.Database(bytes), count);
const baseline = new SQL.Database();
baseline.run('CREATE TABLE accounts (id INTEGER PRIMARY KEY, code INTEGER NOT NULL, balance INTEGER NOT NULL, tier INTEGER NOT NULL)');
baseline.run('CREATE INDEX idx_code ON accounts(code)');
insert(baseline, 0, BASE);
const sqlBase = baseline.export();
baseline.close();
const out = {
  runtime: typeof Bun === 'undefined' ? `node ${process.version}` : `bun ${Bun.version}`,
  sqljs_version: JSON.parse(fs.readFileSync(path.join(path.dirname(sqlEntry), '../package.json'))).version,
  imports,
  sql_base: readSql(sqlBase, BASE),
};
const wal = bridge(mod);
const base = wal.base();
out.wal_base = wal.replay(base, 1, 0, BASE, sum(BASE));
const log = path.join(tmp, 'accounts.wal');
const sqlite = path.join(tmp, 'accounts.sqlite');

const commit = (count, checksum = sum(BASE + count)) => measure(alienFirst => {
  const alien = bridge(mod);
  const db = new SQL.Database(sqlBase);
  insert(db, BASE, count); // Time persistence, not SQLite mutation.
  publish(log, base);
  let frameSize, exportSize;
  const times = pair(alienFirst, () => duration(() => {
    const frame = alien.frame(1, BASE, count);
    frameSize = frame.length;
    append(log, frame);
  }), () => duration(() => {
    const data = db.export();
    exportSize = data.length;
    publish(sqlite, data);
  }));
  db.close();
  return { ...times, bytes: [frameSize, exportSize], wal: alien.replay(fs.readFileSync(log), 1, 1, BASE + count, checksum),
    sqlite: readSql(fs.readFileSync(sqlite), BASE + count) };
});

const frames = Array.from({ length: FRAMES }, (_, i) => wal.frame(i + 1, BASE + i, 1));
const valid = Buffer.concat([base, ...frames]);
const torn = Buffer.concat([valid, wal.frame(FRAMES + 1, BASE + FRAMES, 1).subarray(0, 27)]);
const count = BASE + FRAMES;
const checksum = sum(count);
const final = new SQL.Database(sqlBase);
insert(final, BASE, FRAMES);
const sqlFinal = final.export();
final.close();
out.sql_final = readSql(sqlFinal, count);
out.torn_tail_bytes = torn.length - valid.length;

out.persist_100_row_commit = commit(100);
out.persist_1000_row_commit = commit(1000);
out.cold_checkpoint_reload = measure(alienFirst => {
  const alien = bridge(mod);
  let offset, db;
  const times = pair(alienFirst, () => duration(() => { offset = alien.reload(base, 1, 0, BASE); }),
    () => duration(() => { db = new SQL.Database(sqlBase); }));
  return { ...times, bytes: [base.length, sqlBase.length], reloaded: offset, wal: alien.replay(base, 1, 0, BASE, sum(BASE)),
    sqlite: verifySql(db, BASE) };
});
out.reload_and_query = measure(alienFirst => {
  const alien = bridge(mod);
  publish(log, torn);
  publish(sqlite, sqlFinal);
  let offset, query;
  const times = pair(alienFirst, () => duration(() => {
    offset = alien.query(fs.readFileSync(log), 1, FRAMES, count);
    if (offset < 0) throw new Error('WAL reload failed');
    repair(log, offset);
  }), () => duration(() => {
    const db = new SQL.Database(fs.readFileSync(sqlite));
    try { query = sqlQuery(db); } finally { db.close(); }
  }));
  return { ...times, bytes: [torn.length, sqlFinal.length], repaired: valid.equals(fs.readFileSync(log)),
    wal: [offset, valid.length, alien.checksum(checksum)], sqlite: query };
});
out.checkpoint_codec = measure(alienFirst => {
  const alien = bridge(mod);
  const db = new SQL.Database(sqlFinal);
  let checkpoint, sqlData;
  const times = pair(alienFirst, () => {
    const { data, start } = alien.compact(valid);
    checkpoint = data;
    return performance.now() - start;
  }, () => duration(() => { sqlData = db.export(); }));
  db.close();
  return { ...times, bytes: [checkpoint.length, sqlData.length], wal: alien.replay(checkpoint, 2, FRAMES, count, checksum),
    sqlite: readSql(sqlData, count) };
});
out.checkpoint = measure(alienFirst => {
  const alien = bridge(mod);
  const db = new SQL.Database(sqlFinal);
  let walSize, exportSize;
  const checkpoint = path.join(tmp, 'accounts.checkpoint');
  const times = pair(alienFirst, () => {
    const { data, start } = alien.compact(valid);
    walSize = data.length;
    publish(checkpoint, data);
    return performance.now() - start;
  }, () => duration(() => {
    const data = db.export();
    exportSize = data.length;
    publish(sqlite, data);
  }));
  db.close();
  return { ...times, bytes: [walSize, exportSize], wal: alien.replay(fs.readFileSync(checkpoint), 2, FRAMES, count, checksum),
    sqlite: readSql(fs.readFileSync(sqlite), count) };
});
console.log(JSON.stringify(out, (_, v) => typeof v === 'bigint' ? `${v}` : v));

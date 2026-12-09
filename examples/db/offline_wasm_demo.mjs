// Offline-first crash-recovery walkthrough for examples/db/offline_wasm_app.aln on Node 24 or Bun 1.3.
// Usage (repository root): node examples/db/offline_wasm_demo.mjs [module.wasm]
// Without an argument the module is built with build/alien into a private temp directory that is removed
// afterwards. Zero dependencies; the Wasm module has zero imports and owns every WAL byte format decision.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const runtime = typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}`;
let tmp = null;

// Build the module exactly as the README documents, unless the caller supplies one.
function wasmPath() {
  if (process.argv[2]) return process.argv[2];
  tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'alien-offline-'));
  const out = path.join(tmp, 'offline.wasm');
  const r = spawnSync('build/alien', ['--target', 'wasm32', '--lib', '--caps', 'none', '--strict-types', '-O2',
    '--wasm-strip', '--wasm-compact', '--wasm-no-eh', '--wasm-min-pages', '16', '--lib-dir', 'lib',
    '--file', 'examples/db/offline_wasm_app.aln', '--out-obj', out], { encoding: 'utf8', timeout: 120000 });
  assert.equal(r.status, 0, `build failed: ${r.stdout}${r.stderr}`);
  return out;
}

// Thin typed wrapper over the i64/c-str ABI: byte results arrive 7 bytes per call.
function openApp(file) {
  const mod = new WebAssembly.Module(fs.readFileSync(file));
  assert.deepEqual(WebAssembly.Module.imports(mod), [], 'module must need no host imports');
  const e = new WebAssembly.Instance(mod, {}).exports;
  assert.equal(e.ofl_abi(), 1n, 'ABI version');
  const enc = new TextEncoder();
  // Copy a NUL-terminated string into module memory for exactly one call.
  const withCStr = (s, fn) => {
    const b = enc.encode(s);
    assert(!b.includes(0), 'c-str arguments cannot contain NUL');
    const p = e.alien_wasm_alloc(b.length + 1);
    if (!p) throw new Error('alien_wasm_alloc failed');
    try {
      const m = new Uint8Array(e.memory.buffer, p, b.length + 1);
      m.set(b);
      m[b.length] = 0;
      return fn(p);
    } finally { e.alien_wasm_free(p, b.length + 1); }
  };
  // Collect an encoder result: k = -1 is the length, then words of 7 little-endian bytes.
  const bytes = (call) => {
    const n = call(-1n);
    if (n < 0n) throw new Error(`encoder rejected request (${n})`);
    const out = new Uint8Array(Number(n));
    for (let k = 0; k * 7 < out.length; k++) {
      let w = call(BigInt(k));
      for (let j = 0; j < 7 && k * 7 + j < out.length; j++) { out[k * 7 + j] = Number(w & 0xffn); w >>= 8n; }
    }
    return out;
  };
  const hex = (b) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
  return {
    init: (gen) => bytes((k) => e.ofl_init(BigInt(gen), k)),
    initWord: (gen, k) => e.ofl_init(BigInt(gen), BigInt(k)),
    put: (lsn, id, done, cost, title) =>
      withCStr(title, (p) => bytes((k) => e.ofl_put(BigInt(lsn), BigInt(id), done ? 1n : 0n, BigInt(cost), p, k))),
    putRaw: (lsn, id, done, cost, title) =>
      withCStr(title, (p) => e.ofl_put(BigInt(lsn), BigInt(id), done ? 1n : 0n, BigInt(cost), p, -1n)),
    del: (lsn, id) => bytes((k) => e.ofl_del(BigInt(lsn), BigInt(id), k)),
    checkpoint: (gen, log, newGen) =>
      withCStr(hex(log), (p) => bytes((k) => e.ofl_checkpoint(BigInt(gen), p, BigInt(newGen), k))),
    query: (gen, log, what, arg = 0) =>
      Number(withCStr(hex(log), (p) => e.ofl_replay(BigInt(gen), p, BigInt(what), BigInt(arg)))),
  };
}

// Stand-in for IndexedDB/OPFS: named byte blobs plus an atomically replaced manifest naming the live generation.
class OfflineStore {
  constructor() { this.blobs = new Map(); this.manifest = null; }
  append(name, frame) {
    const old = this.blobs.get(name) ?? new Uint8Array(0);
    const next = new Uint8Array(old.length + frame.length);
    next.set(old); next.set(frame, old.length);
    this.blobs.set(name, next);
  }
  read(name) { return this.blobs.get(name) ?? new Uint8Array(0); }
  truncate(name, n) { this.blobs.set(name, this.read(name).slice(0, n)); }
  publish(gen) { this.manifest = gen; }
  drop(name) { this.blobs.delete(name); }
}

// Recover the tab's state from storage: replay, truncate any torn tail, report the ledger.
function reload(app, store) {
  const gen = store.manifest;
  const name = `wal-${gen}`;
  const log = store.read(name);
  assert.equal(app.query(gen, log, 0), 0, `generation ${gen} log must replay`);
  const valid = app.query(gen, log, 2);
  if (valid < log.length) store.truncate(name, valid);
  return { gen, name, lsn: app.query(gen, log, 1), torn: log.length - valid, tasks: app.query(gen, log, 3),
    open: app.query(gen, log, 4), openCost: app.query(gen, log, 5), log: store.read(name) };
}

// Print one step and fail the run on any mismatch.
function step(label, ok) {
  assert(ok, label);
  console.log(`[PASS] ${label}`);
}

function main() {
  const app = openApp(wasmPath());
  const store = new OfflineStore();

  // 1. First launch: a new generation-1 WAL (header + empty base), published by the manifest.
  store.append('wal-1', app.init(1));
  store.publish(1);
  let s = reload(app, store);
  step('init: empty generation 1 replays at lsn 0', s.lsn === 0 && s.tasks === 0);

  // 2. Offline commits, each one frame appended to durable storage before it is acknowledged.
  store.append('wal-1', app.put(1, 1, false, 120, 'Buy filament'));
  store.append('wal-1', app.put(2, 2, false, 45, 'Café receipt, naïve UTF-8 ok'));
  store.append('wal-1', app.put(3, 3, false, 300, 'Replace printer belt'));
  store.append('wal-1', app.del(4, 2));
  store.append('wal-1', app.put(5, 3, true, 300, 'Replace printer belt'));
  s = reload(app, store);
  step('offline commits: 5 frames, 2 tasks, 1 open costing 120',
    s.lsn === 5 && s.tasks === 2 && s.open === 1 && s.openCost === 120);
  step('queries: task 2 deleted, task 3 done', app.query(1, s.log, 6, 2) === 0 && app.query(1, s.log, 7, 3) === 1);

  // 3. The tab dies mid-write: only part of the lsn-6 frame reached storage.
  const committed = s.log.length;
  const frame6 = app.put(6, 4, false, 80, 'Order nozzles');
  store.append('wal-1', frame6.slice(0, frame6.length - 9));
  s = reload(app, store);
  step(`crash: torn ${frame6.length - 9}-byte tail dropped, recovered lsn 5 at offset ${committed}`,
    s.lsn === 5 && s.torn === frame6.length - 9 && s.log.length === committed && s.tasks === 2);

  // 4. Retry after reload, appending at the recovered offset.
  store.append('wal-1', frame6);
  s = reload(app, store);
  step('retry: lsn 6 committed, 2 open tasks costing 200', s.lsn === 6 && s.open === 2 && s.openCost === 200);

  // 5. A flipped bit inside a complete frame is corruption, never a silent truncation.
  const bad = s.log.slice();
  bad[committed - 3] ^= 1;
  step('corruption: damaged complete frame is rejected', app.query(1, bad, 0) === -1);

  // 6. Compact to generation 2: write staging blob, publish the manifest, then delete generation 1.
  const ck = app.checkpoint(1, s.log, 2);
  store.append('wal-2', ck);
  store.publish(2);
  const stale = store.read('wal-1');
  store.drop('wal-1');
  s = reload(app, store);
  step(`checkpoint: generation 2 (${ck.length} B vs ${stale.length} B) keeps lsn 6 and every task`,
    s.gen === 2 && s.lsn === 6 && s.tasks === 3 && s.openCost === 200 && ck.length < stale.length);

  // 7. Anti-rollback: an old generation cannot be replayed as current, nor the new one as old.
  step('anti-rollback: stale generation 1 rejected under generation 2',
    app.query(2, stale, 0) === -1 && app.query(1, s.log, 0) === -1);

  // 8. Life goes on in the new generation, and out-of-range task costs are rejected fail-closed.
  store.append('wal-2', app.put(7, 4, true, 80, 'Order nozzles'));
  s = reload(app, store);
  step('post-checkpoint commit: lsn 7, 1 open task costing 120', s.lsn === 7 && s.open === 1 && s.openCost === 120);
  step('bounds: negative and oversized costs rejected so sentinels never collide and sums never overflow i61',
    app.putRaw(8, 5, false, -3, 'Bad cost') === -1n && app.putRaw(8, 5, false, -1, 'Bad cost') === -1n &&
    app.putRaw(8, 5, false, 1000000000001, 'Too huge') === -1n && app.putRaw(8, 5, false, 1000000000000, 'Max ok') > 0n);
  step('bounds: huge word index k returns -2 without fix61 multiply overflow',
    app.initWord(1, 164703072086692426n) === -2n && app.initWord(1, 1152921504606846975n) === -2n);

  // 9. Regression: committed logs > 33 KiB (> 65536 hex chars) replay and checkpoint cleanly.
  const longTitle = 'T'.repeat(200);
  for (let i = 0; i < 140; i++) {
    store.append('wal-2', app.put(8 + i, 100 + (i % 4), false, 10, longTitle));
  }
  const bigLog = store.read('wal-2');
  assert(bigLog.length > 33792, `expected > 33 KiB log, got ${bigLog.length} B`);
  s = reload(app, store);
  step(`large log (>33 KiB): ${bigLog.length} B (${bigLog.length * 2} hex) replays cleanly at lsn 147`,
    s.lsn === 147 && s.tasks === 7 && s.open === 5 && s.openCost === 160);
  const bigCk = app.checkpoint(2, s.log, 3);
  store.append('wal-3', bigCk);
  store.publish(3);
  store.drop('wal-2');
  s = reload(app, store);
  step(`large log checkpoint: generation 3 (${bigCk.length} B vs ${bigLog.length} B) preserves lsn 147 and all tasks`,
    s.gen === 3 && s.lsn === 147 && s.tasks === 7 && s.open === 5 && s.openCost === 160 && bigCk.length < bigLog.length);
}

let code = 0;
try {
  main();
} catch (err) {
  console.log(`[FAIL] ${err.message}`);
  code = 1;
} finally {
  if (tmp) fs.rmSync(tmp, { recursive: true, force: true });
}
const lingering = tmp && fs.existsSync(tmp) ? 1 : 0;
console.log(`lingering=${lingering}`);
console.log(`offline-wasm-demo (${runtime}): ${code === 0 && lingering === 0 ? 'PASS' : 'FAIL'}`);
process.exit(code === 0 && lingering === 0 ? 0 : 1);

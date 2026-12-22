// Offline-first crash-recovery walkthrough for examples/db/offline_wasm_app.aln (Node 24 or Bun 1.3, zero deps).
// Usage (repository root): node examples/db/offline_wasm_demo.mjs [module.wasm] (default: build into a temp dir).
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path';
const runtime = typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}`, B = BigInt;
const toHex = (b) => Array.from(b, (x) => x.toString(16).padStart(2, '0')).join('');
const step = (label, ok) => { assert(ok, label); console.log(`[PASS] ${label}`); };
let tmp = null, live = 0, code = 0, gen = 1, s = null;
function wasmPath() { // build exactly as the README documents, unless the caller supplies a module
  const out = process.argv[2] || path.join((tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'alien-offline-'))), 'o.wasm');
  const r = tmp && spawnSync('build/alien', ['--target', 'wasm32', '--lib', '--caps', 'none', '--strict-types', '-O2',
    '--wasm-strip', '--wasm-compact', '--wasm-no-eh', '--wasm-min-pages', '16', '--lib-dir', 'lib',
    '--file', 'examples/db/offline_wasm_app.aln', '--out-obj', out], { encoding: 'utf8', timeout: 120000 });
  assert(!r || r.status === 0, `build failed: ${r?.stdout}${r?.stderr}`); return out;
}
function openApp(file) { // thin typed wrapper over all 6 exports; c-str buffers freed (live count balanced) in finally
  const mod = new WebAssembly.Module(fs.readFileSync(file));
  assert.deepEqual(WebAssembly.Module.imports(mod), [], 'module must need no host imports');
  const e = new WebAssembly.Instance(mod, {}).exports; assert.equal(e.ofl_abi(), 1n, 'ABI version');
  const cstr = (s, fn) => {
    const b = new TextEncoder().encode(s), sz = b.length + 1; assert(!b.includes(0), 'NUL');
    const p = e.alien_wasm_alloc(sz); assert(p); try { live++; const m = new Uint8Array(e.memory.buffer, p, sz); m.set(b); m[b.length] = 0; return fn(p); }
    finally { try { e.alien_wasm_free(p, sz); } finally { live--; } }
  };
  const bytes = (call) => { // k = -1 is the length, then words of 7 little-endian bytes
    const n = call(-1n), out = new Uint8Array(n < 0n ? 0 : Number(n)); assert(n >= 0n, `encoder rejected (${n})`);
    for (let k = 0, w = 0n; k < out.length; k++, w >>= 8n) out[k] = Number((k % 7 ? w : (w = call(B(k / 7)))) & 0xffn);
    return out;
  };
  return { init: (gen, k) => (k === undefined ? bytes((w) => e.ofl_init(B(gen), w)) : e.ofl_init(B(gen), B(k))),
    put: (lsn, id, done, cost, t, raw) => cstr(t, (p) => (raw ? e.ofl_put(B(lsn), B(id), B(+done), B(cost), p, -1n)
      : bytes((k) => e.ofl_put(B(lsn), B(id), B(+done), B(cost), p, k)))),
    del: (lsn, id) => bytes((k) => e.ofl_del(B(lsn), B(id), k)),
    checkpoint: (gen, hex, ng) => cstr(hex, (p) => bytes((k) => e.ofl_checkpoint(B(gen), p, B(ng), k))),
    query: (gen, hex, what, arg = 0) => Number(cstr(hex, (p) => e.ofl_replay(B(gen), p, B(what), B(arg)))) };
}
function main() { // IndexedDB/OPFS stand-in: O(N) hex chunk lists (Array.push, one join) + atomic generation manifest
  const app = openApp(wasmPath()), wal = new Map(), add = (g, f) => (wal.get(g) ?? wal.set(g, []).get(g)).push(toHex(f));
  const read = (g) => { const v = (wal.get(g) ?? []).join(''); wal.set(g, [v]); return v; };
  const publish = (g, ck) => { const old = gen; add(g, ck); gen = g; wal.delete(old); }; // stage, flip manifest, drop old
  const recover = (label, want, ok = () => true) => { // reload published generation, slice off any torn tail, check
    const log = read(gen), q = (w) => app.query(gen, log, w), valid = (assert.equal(q(0), 0, 'log must replay'), q(2));
    s = { torn: log.length / 2 - valid, lsn: q(1), tasks: q(3), open: q(4), cost: q(5), log: log.slice(0, 2 * valid) };
    wal.set(gen, [s.log]); step(label, `${s.lsn},${s.tasks},${s.open},${s.cost}` === want && ok(s));
  };
  add(1, app.init(1)); recover('init: empty generation 1 replays at lsn 0', '0,0,0,0');
  add(1, app.put(1, 1, false, 120, 'Buy filament')); add(1, app.put(2, 2, false, 45, 'Caf\u00e9, na\u00efve UTF-8 ok'));
  add(1, app.put(3, 3, false, 300, 'Replace belt')); add(1, app.del(4, 2)); add(1, app.put(5, 3, true, 300, 'Belt'));
  recover('offline commits: 5 frames, 2 tasks, 1 open costing 120', '5,2,1,120');
  step('queries: task 2 deleted, task 3 done', app.query(1, s.log, 6, 2) === 0 && app.query(1, s.log, 7, 3) === 1);
  const at = s.log.length / 2, f6 = app.put(6, 4, false, 80, 'Order nozzles'), torn = f6.slice(0, f6.length - 9);
  add(1, torn); recover(`crash: torn ${torn.length} B tail truncated at ${at}`, '5,2,1,120', (r) => r.torn === torn.length);
  add(1, f6); recover('retry: lsn 6 committed, 2 open tasks costing 200', '6,3,2,200');
  const i = 2 * at - 5, bad = s.log.slice(0, i) + (parseInt(s.log[i], 16) ^ 1).toString(16) + s.log.slice(i + 1);
  step('corruption: damaged complete frame is rejected', app.query(1, bad, 0) === -1);
  const stale = s.log, ck = app.checkpoint(1, stale, 2); publish(2, ck);
  recover(`checkpoint: generation 2 (${ck.length} B) keeps lsn 6`, '6,3,2,200', () => ck.length < stale.length / 2);
  step('anti-rollback: stale generation rejected', app.query(2, stale, 0) === -1 && app.query(1, s.log, 0) === -1);
  add(2, app.put(7, 4, true, 80, 'Order nozzles')); recover('post-checkpoint: lsn 7, 1 open costing 120', '7,3,1,120');
  const raw = (c) => app.put(8, 5, false, c, 'Bound', true), hugeK = (k) => app.init(1, k) === -2n;
  step('bounds: bad costs rejected', raw(-3) === -1n && raw(-1) === -1n && raw(1e12 + 1) === -1n && raw(1e12) > 0n);
  step('bounds: huge word index k returns -2 (no fix61 overflow)', hugeK(164703072086692426n) && hugeK(2n ** 60n - 1n));
  for (let j = 0; j < 140; j++) add(2, app.put(8 + j, 100 + (j % 4), false, 10, 'T'.repeat(200)));
  recover('large c-str replay (>33 KiB, > 67584 hex chars) at lsn 147', '147,7,5,160', (r) => r.log.length > 67584);
  const big = s.log, bck = app.checkpoint(2, big, 3); publish(3, bck);
  recover(`large c-str checkpoint: generation 3 (${bck.length} B)`, '147,7,5,160', () => bck.length < big.length / 2);
}
try { main(); } catch (err) { console.log(`[FAIL] ${err.message}`); code = 1; }
finally { if (tmp) fs.rmSync(tmp, { recursive: true, force: true }); }
const lingering = (tmp && fs.existsSync(tmp) ? 1 : 0) + live, pass = code === 0 && lingering === 0;
console.log(`lingering=${lingering}\noffline-wasm-demo (${runtime}): ${pass ? 'PASS' : 'FAIL'}`); process.exit(pass ? 0 : 1);

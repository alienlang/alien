// Execute Alien call batches over Wasm32 exports and return raw IEEE words and clock deltas.
import fs from 'node:fs';

const [alienPath, cPath, benchPath, timersPath] = process.argv.slice(2);
const input = fs.readFileSync(0);
const end = input.indexOf(10);
const { cases, timing, tail, capacity } = JSON.parse(input.subarray(0, end));
const pack = input.subarray(end + 1);
const bench = fs.readFileSync(benchPath);
if (!Array.isArray(capacity) || capacity.length !== 3 || capacity.some(v => (v & 0x7fffffff) !== v))
  throw new Error('invalid Wasm capacity');
const instantiate = (path, kernels = {}) =>
  new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(path)), kernels).exports;
const a = instantiate(alienPath);
const c = cPath === '-' ? null : instantiate(cPath);
const cDot = c?.ampk_dot_q8_0_a8_32_wasm;
const w7 = new Map(Object.entries(a).map(([k, f]) => [k.replace('alien_q8_0_', ''), f]));
if (typeof a.alien_lib_init !== 'function') throw new Error('missing alien_lib_init export');
const init = Number(a.alien_lib_init());
if (init !== 0) throw new Error(`alien_lib_init failed: ${init}`);
let cw, ca;
if (c) {
  const pages = Math.max(8, Math.ceil((capacity[0] + 64 + capacity[1]) / 65536));
  try {
    cw = c.memory.grow(pages) * 65536;
  } catch {
    throw new Error('C11 Wasm allocation failed');
  }
  ca = cw + capacity[0] + 64;
}
const [w, x, out] = capacity.map(n => {
  const p = a.alien_wasm_alloc(n) >>> 0;
  if ((n > 0 && p === 0) || p + n > a.memory.buffer.byteLength)
    throw new Error('Wasm allocation failed');
  return p;
});
const put = (lib, p, bytes) => new Uint8Array(lib.memory.buffer, p, bytes.length).set(bytes);
const words = (n, p = out) => new Uint32Array(a.memory.buffer, p, n);
const bits = (type, v) => Array.from(new Uint32Array(type.of(v).buffer));
const load = (buf, s, m, e) => {
  for (const [lib, p, q] of c ? [[a, w, x], [c, cw, ca]] : [[a, w, x]]) {
    put(lib, p, buf.subarray(s, m));
    put(lib, q, buf.subarray(m, e));
  }
};

// Wasm cannot read host memory, so this loop stays here. It calls no Wasm function, and it reuses
// its views so that no garbage collection falls between the clock reads.
function copy(n, m, nb) {
  const row = bench.subarray(0, nb * 34);
  const act = bench.subarray(bench.length - nb * 36);
  const toW = new Uint8Array(a.memory.buffer, w, row.length);
  const toX = new Uint8Array(a.memory.buffer, x, act.length);
  for (let i = 0; i < n; i++) {
    toW.set(row);
    toX.set(act);
  }
  return n;
}
// Every other timer is the leaf of w7_wasm_timers.als with the name of the operation.
const kernels = { w7: Object.fromEntries(w7), c11: { dot: cDot ?? (() => NaN) } };
const leaves = timersPath === '-' ? {} : instantiate(timersPath, kernels);
const timers = new Map(Object.entries({ ...leaves, copy }));
const rowless = ['noop', 'gemv', 'bench_gemv_resident', 'c_gemv'];
function time(op, n, m, nb, mode) {
  const timer = timers.get(op);
  if (typeof timer !== 'function') throw new Error('unknown timing operation');
  if ([n, m, nb].some(v => v >>> 0 !== v) || m * nb * 34 > bench.length - nb * 36)
    throw new Error('timing shape exceeds bench payload');
  if (m * nb * 34 > capacity[0] || nb * 36 > capacity[1] || m * 4 > capacity[2])
    throw new Error('timing shape exceeds Wasm allocation');
  if (m === 0 && !rowless.includes(op)) throw new Error('row timing needs at least one row');
  const start = process.hrtime.bigint();
  const result = timer(n, m, nb, mode, w, x, out, cw, ca);
  return [Number(process.hrtime.bigint() - start), bits(Float64Array, result)];
}
const run = calls => calls.map(call => {
  const op = ops.get(call?.[0]);
  if (!op) throw new Error('unknown call operation');
  return op(...call.slice(1));
});
const ops = new Map(Object.entries({
  load: (...s) => load(pack, ...s),
  bench: (...s) => load(bench, ...s),
  memory: () => a.memory.buffer.byteLength,
  operands: (n, m) => [...words(n, w), ...words(m, x)],
  fill: (n, v) => { words(n).fill(v); },
  dot: (name, nb) => bits(Float32Array, w7.get(name)(w, x, BigInt(nb)))[0],
  cDot: nb => bits(Float32Array, cDot(cw, ca, nb))[0],
  gemv: (name, m, nb, n, ptr = out) =>
    [Number(w7.get(name)(w, x, BigInt(m), BigInt(nb), ptr)), Array.from(words(n))],
  resident: (...s) => bits(Float64Array, w7.get('bench_resident')(w, x, ...s.map(BigInt))),
  batch: run,
  time,
}));
console.log(JSON.stringify({
  init, hasDot: typeof cDot === 'function', maxNb: Number(w7.get('max_nb_i32')()),
  cases: cases.map(run), timing: run(timing), tail: run(tail),
}));
[w, x, out].forEach((p, i) => a.alien_wasm_free(p, capacity[i]));
a.alien_lib_shutdown?.();

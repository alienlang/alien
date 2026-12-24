// Alien supplies call batches and byte ranges into its binary pack. Return raw IEEE words and clock deltas.
import fs from 'node:fs';

const [alienPath, cPath, benchPath] = process.argv.slice(2);
const input = fs.readFileSync(0), end = input.indexOf(10);
const { cases, timing, tail, capacity } = JSON.parse(input.subarray(0, end));
// The i32 allocator parameter wraps a larger number, so check every capacity before it reaches Wasm.
if (!Array.isArray(capacity) || capacity.length !== 3 ||
    !capacity.every(n => Number.isSafeInteger(n) && n >= 0 && n <= 0x7fffffff)) {
  throw new Error('invalid Wasm capacity');
}
const pack = input.subarray(end + 1), bench = fs.readFileSync(benchPath);
const instantiate = file => {
  const mod = new WebAssembly.Module(fs.readFileSync(file));
  return [new WebAssembly.Instance(mod, {}).exports, WebAssembly.Module.imports(mod).length];
};
const [a, imports] = instantiate(alienPath);
const [c, cImports] = cPath === '-' ? [null, 0] : instantiate(cPath);
const cDot = c?.ampk_dot_q8_0_a8_32_wasm, allocs = [];
let w, x, out, cw = -1, ca = 0;
function allocate() {
  if (c) {
    // JS grow throws a RangeError where the Wasm instruction returns -1.
    const pages = Math.max(8, Math.ceil((capacity[0] + 64 + capacity[1]) / 65536));
    try { cw = c.memory.grow(pages) * 65536; } catch {}
    ca = cw + capacity[0] + 64;
    if (cw < 0 || ca + capacity[1] > c.memory.buffer.byteLength) throw new Error('C11 Wasm allocation failed');
  }
  for (const n of capacity) {
    const p = a.alien_wasm_alloc(n) >>> 0;
    if ((n > 0 && p === 0) || p + n > a.memory.buffer.byteLength) throw new Error('Wasm allocation failed');
    allocs.push([p, n]);
  }
  [w, x, out] = allocs.map(([p]) => p);
}
const put = (e, p, b) => new Uint8Array(e.memory.buffer, p, b.length).set(b);
const words = n => new Uint32Array(a.memory.buffer, out, n);
const f32 = v => new Uint32Array(Float32Array.of(v).buffer)[0];
const f64 = v => Array.from(new Uint32Array(Float64Array.of(v).buffer));
const fn = name => a['alien_q8_0_' + name];
const load = (buf, s, m, e) => {
  put(a, w, buf.subarray(s, m)); put(a, x, buf.subarray(m, e));
  if (c) { put(c, cw, buf.subarray(s, m)); put(c, ca, buf.subarray(m, e)); }
};

// [requiresRow, timedLoop]: Alien owns timing plan policy; JS enforces payload, allocation and row invariants.
const dotCopy = ({ k, n, m, bn, r, wt, act }) => {
  let s = 0;
  for (let i = 0; i < n; i++) {
    const o = (i % m) * r; put(a, w, wt.subarray(o, o + r)); put(a, x, act); s += k(w, x, bn);
  }
  return [s, 0n];
};
const timers = {
  noop: [0, ({ k, n }) => { let s = 0n; for (let i = 0; i < n; i++) s += k(BigInt(i)); return [0, s]; }],
  copy: [1, ({ n, act, f }) => { for (let i = 0; i < n; i++) { put(a, w, f); put(a, x, act); } return [0, 0n]; }],
  copy_only: [1, ({ k, n, m, bn, r }) => {
    let s = 0n; for (let i = 0; i < n; i++) s += k(w + (i % m) * r, x, bn); return [0, s];
  }],
  cDot: [1, ({ n, m, nb, r }) => {
    let s = 0; for (let i = 0; i < n; i++) s += cDot(cw + (i % m) * r, ca, nb); return [s, 0n];
  }],
  bench_resident: [1, ({ k, n, bm, bn, mode }) => [k(w, x, bm, bn, BigInt(n), BigInt(mode)), 0n]],
  dot_row: [1, dotCopy], dot_row_nocopy: [1, dotCopy],
  cGemv: [0, ({ n, m, nb, r }) => {
    for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) cDot(cw + j * r, ca, nb); return [0, 0n];
  }],
  bench_gemv_resident: [0, ({ k, n, bm, bn }) => { k(w, x, bm, bn, BigInt(n), out); return [0, 0n]; }],
  gemv: [0, ({ k, n, bm, bn, wt, act }) => {
    for (let i = 0; i < n; i++) { put(a, w, wt); put(a, x, act); k(w, x, bm, bn, out); } return [0, 0n];
  }],
};
function time([op, n, m, nb, mode]) {
  const r = nb * 34, actAt = bench.length - nb * 36, spec = Object.hasOwn(timers, op) ? timers[op] : null;
  if (!Number.isSafeInteger(n) || n < 0 || !Number.isSafeInteger(m) || !Number.isSafeInteger(nb) ||
      m < 0 || nb < 0 || m * r > actAt) throw new Error('timing shape exceeds bench payload');
  if (m * r > capacity[0] || nb * 36 > capacity[1] || m * 4 > capacity[2]) {
    throw new Error('timing shape exceeds Wasm allocation');
  }
  if (!spec) throw new Error('unknown timing operation');
  if (m === 0 && spec[0]) throw new Error('row timing needs at least one row');
  const wt = bench.subarray(0, m * r), act = bench.subarray(actAt), f = wt.subarray(0, r);
  const ctx = { k: fn(op), n, m, nb, bm: BigInt(m), bn: BigInt(nb), r, wt, act, f, mode };
  const t = process.hrtime.bigint(), [sum, sink] = spec[1](ctx);
  return [Number(process.hrtime.bigint() - t), f64(sum), Number(sink)];
}
const ops = {
  load: (...s) => load(pack, ...s), bench: (...s) => load(bench, ...s),
  memory: () => a.memory.buffer.byteLength, fill: (n, v) => { words(n).fill(v); },
  dot: (name, nb) => f32(fn(name)(w, x, BigInt(nb))), cDot: nb => f32(cDot(cw, ca, nb)),
  gemv: (name, m, nb, n, ptr = out) => [Number(fn(name)(w, x, BigInt(m), BigInt(nb), ptr)), Array.from(words(n))],
  resident: (m, nb, n, mode) => f64(fn('bench_resident')(w, x, BigInt(m), BigInt(nb), BigInt(n), BigInt(mode))),
  time,
};
const run = calls => calls.map(([op, ...args]) => ops[op](...args));
ops.batch = run;
if (typeof a.alien_lib_init !== 'function') throw new Error('missing alien_lib_init export');
const init = Number(a.alien_lib_init());
if (init !== 0) throw new Error(`alien_lib_init failed: ${init}`);
try {
  allocate();
  console.log(JSON.stringify({ imports, init, cImports, hasDot: typeof cDot === 'function',
    maxNb: Number(fn('max_nb_i32')()), cases: cases.map(run), timing: run(timing), tail: run(tail) }));
} finally {
  while (allocs.length) a.alien_wasm_free(...allocs.pop());
  a.alien_lib_shutdown?.();
}

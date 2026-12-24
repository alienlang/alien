// Alien supplies call batches and byte ranges into its binary pack. Return raw IEEE words and clock deltas.
import fs from 'node:fs';

const [alienPath, cPath, benchPath] = process.argv.slice(2);
const input = fs.readFileSync(0);
const end = input.indexOf(10);
const { cases, timing, tail, capacity } = JSON.parse(input.subarray(0, end));
// The i32 allocator parameter wraps a larger number, so check every capacity before it reaches Wasm.
if (!Array.isArray(capacity) || capacity.length !== 3 ||
    !capacity.every(n => Number.isSafeInteger(n) && n >= 0 && n <= 0x7fffffff)) {
  throw new Error('invalid Wasm capacity');
}
const pack = input.subarray(end + 1), bench = fs.readFileSync(benchPath);
function instantiate(file) {
  const mod = new WebAssembly.Module(fs.readFileSync(file));
  return [new WebAssembly.Instance(mod, {}).exports, WebAssembly.Module.imports(mod).length];
}
const [a, imports] = instantiate(alienPath);
const [c, cImports] = cPath === '-' ? [null, 0] : instantiate(cPath);
const cDot = c?.ampk_dot_q8_0_a8_32_wasm;
const allocs = [];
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
function load(buf, start, mid, stop) {
  put(a, w, buf.subarray(start, mid));
  put(a, x, buf.subarray(mid, stop));
  if (c) {
    put(c, cw, buf.subarray(start, mid));
    put(c, ca, buf.subarray(mid, stop));
  }
}
const ops = {
  load: (...span) => load(pack, ...span),
  bench: (...span) => load(bench, ...span),
  memory: () => a.memory.buffer.byteLength,
  fill: (n, v) => { words(n).fill(v); },
  dot: (name, nb) => f32(fn(name)(w, x, BigInt(nb))),
  cDot: nb => f32(cDot(cw, ca, nb)),
  gemv: (name, m, nb, n, ptr = out) => [Number(fn(name)(w, x, BigInt(m), BigInt(nb), ptr)), Array.from(words(n))],
  resident: (m, nb, count, mode) => f64(fn('bench_resident')(w, x, BigInt(m), BigInt(nb), BigInt(count), BigInt(mode))),
};
const run = calls => calls.map(([op, ...args]) => ops[op](...args));

// These timing operations read a row on every iteration, so they need at least one. GEMV accepts m = 0.
const rowOps = new Set(['copy', 'copy_only', 'cDot', 'bench_resident', 'dot_row', 'dot_row_nocopy']);

// Only the JS-to-Wasm crossing, host copies and hrtime interval belong inside each measurement. The
// activations close the payload, so an op timing fewer rows must not slice them from the end of its rows.
function time([op, count, m, nb, mode]) {
  const row = nb * 34, actAt = bench.length - nb * 36;
  if (!Number.isSafeInteger(m) || !Number.isSafeInteger(nb) || m < 0 || nb < 0 || m * row > actAt) {
    throw new Error('timing shape exceeds bench payload');
  }
  if (m * row > capacity[0] || nb * 36 > capacity[1] || m * 4 > capacity[2]) {
    throw new Error('timing shape exceeds Wasm allocation');
  }
  if (m === 0 && rowOps.has(op)) throw new Error('row timing needs at least one row');
  const weights = bench.subarray(0, m * row), act = bench.subarray(actAt);
  const first = weights.subarray(0, row), kernel = fn(op);
  let sink = 0n, sum = 0;
  const t = process.hrtime.bigint();
  switch (op) {
    case 'noop':
      for (let i = 0; i < count; i++) sink += kernel(BigInt(i));
      break;
    case 'copy':
      for (let i = 0; i < count; i++) {
        put(a, w, first);
        put(a, x, act);
      }
      break;
    case 'copy_only':
      for (let i = 0; i < count; i++) sink += kernel(w + (i % m) * row, x, BigInt(nb));
      break;
    case 'cDot':
      for (let i = 0; i < count; i++) sum += cDot(cw + (i % m) * row, ca, nb);
      break;
    case 'bench_resident':
      sum = kernel(w, x, BigInt(m), BigInt(nb), BigInt(count), BigInt(mode));
      break;
    case 'dot_row': case 'dot_row_nocopy':
      for (let i = 0; i < count; i++) {
        const offset = (i % m) * row;
        put(a, w, weights.subarray(offset, offset + row));
        put(a, x, act);
        sum += kernel(w, x, BigInt(nb));
      }
      break;
    case 'cGemv':
      for (let i = 0; i < count; i++) for (let r = 0; r < m; r++) cDot(cw + r * row, ca, nb);
      break;
    case 'bench_gemv_resident':
      kernel(w, x, BigInt(m), BigInt(nb), BigInt(count), out);
      break;
    case 'gemv':
      for (let i = 0; i < count; i++) {
        put(a, w, weights);
        put(a, x, act);
        kernel(w, x, BigInt(m), BigInt(nb), out);
      }
      break;
    default: throw new Error('unknown timing operation');
  }
  return [Number(process.hrtime.bigint() - t), f64(sum), Number(sink)];
}
ops.batch = run;
ops.time = time;
const init = a.alien_lib_init?.() ?? 0;
try {
  allocate();
  console.log(JSON.stringify({ imports, init, cImports, hasDot: typeof cDot === 'function',
    maxNb: Number(fn('max_nb_i32')()), cases: cases.map(run), timing: run(timing), tail: run(tail) }));
} finally {
  while (allocs.length) a.alien_wasm_free(...allocs.pop());
  if (init === 0) a.alien_lib_shutdown?.();
}

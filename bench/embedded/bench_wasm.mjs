// bench/embedded/bench_wasm.mjs -- V8 and JavaScriptCore side of bench/embedded/bench_wasm.aln.
//   node|bun bench_wasm.mjs <job.json> <output file>
// Runs a job, writes raw 64-bit words (sizes, call results and milliseconds) and prints the engine version.
import fs from "node:fs";
import zlib from "node:zlib";

const MAX_COUNT = 10_000_000;
const fail = (what, value, Kind = TypeError) => { throw new Kind(`${what}: ${JSON.stringify(value)}`); };
if (process.argv.length !== 4) fail("want a job and an output file, got", process.argv.slice(2));
const job = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const modules = job.modules.map((path) => fs.readFileSync(path))
  .map((bytes) => ({ bytes, exports: new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports }));
const output = [];
const emit = (words) => output.push(new Uint8Array(words.buffer));

// Names must be strings and positions numbers. JavaScript would turn any other JSON value into a key.
const own = (table, key, type = "string") =>
  (typeof key === type && Object.hasOwn(table, key) ? table[key] : fail("unknown name", key));
const kernel = (module, name) => own(own(modules, module, "number").exports, name);
const filled = (list) => (Array.isArray(list) && list.length > 0 ? list : fail("want a non-empty list, got", list));
const iterations = (n) => (Number.isSafeInteger(n) && n > 0 && n <= MAX_COUNT ? n : fail("bad count", n));
// BigInt64Array keeps the low 64 bits of a larger integer without an error. JSON numbers over 2 ** 53 are not exact.
const word = (x) => (BigInt.asIntN(64, x) === x ? x : fail("over 64 bits", `${x}`, RangeError));
const decimal = (x) => (typeof x === "string" && /^-?(0|[1-9]\d*)$/.test(x) ? word(BigInt(x)) : fail("not decimal", x));

// The timed loops. f and g are Wasm exports that take and return BigInt.
const loops = {
  dsp: (n, f) => { let s = 1n; for (let i = 0; i < n; ++i) s = f(s, 50000n); return s; },
  crc: (n, f, g) => {
    let a = 0n;
    for (let i = 0; i < n; ++i) a += g(f(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)));
    return a;
  },
  fsm: (n, f) => { let s = 0n, a = 0n; for (let i = 0; i < n; ++i) { s = f(s, BigInt(i & 7)); a += s; } return a; },
  power: (n, f, g) => {
    let a = 0n;
    for (let i = 0; i < n; ++i) a += g(BigInt(i & 511), f(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))), 1000n);
    return a;
  },
};
let armCount = 0;
const operations = {
  // Gzip level 9 size, memory size in bytes, and 1 if the memory could grow.
  inspect({ module }) {
    const { bytes, exports: { memory } } = own(modules, module, "number");
    const words = [zlib.gzipSync(bytes, { level: 9 }).length, memory.buffer.byteLength, 1];
    try { memory.grow(1); } catch { words[2] = 0; }
    emit(BigInt64Array.from(words, BigInt));
  },
  // One call per row of arguments: 1 and the result, or two zeros for a trap.
  call({ module, name, rows }) {
    const run = kernel(module, name);
    for (const args of filled(rows).map((row) => row.map(decimal))) {
      try { emit(BigInt64Array.of(1n, word(run(...args)))); } catch (error) {
        if (error instanceof WebAssembly.RuntimeError) emit(new BigInt64Array(2)); else throw error;
      }
    }
  },
  // Run every arm once, then the arms in the given order on the clock. Each arm gets its own function code, so that the
  // engine sees one kernel per call site. Engines share code between equal sources, so the text holds the arm's number.
  time({ loop, count, arms, order }) {
    const source = own(loops, loop);
    const n = iterations(count), turns = filled(order);
    const lanes = filled(arms).map(({ module, names }) =>
      [new Function(`return ${source}; /* arm ${armCount++} */`)(), ...names.map((name) => kernel(module, name))]);
    const results = lanes.map(([run, f, g]) => run(n, f, g));
    emit(Float64Array.from(turns, (i) => {
      const [run, f, g] = own(lanes, i, "number");
      const start = performance.now();
      const result = run(n, f, g);
      const elapsed = performance.now() - start;
      results.push(result);
      return elapsed;
    }));
    emit(BigInt64Array.from(results, word));
  },
};
for (const op of job.operations) own(operations, op.kind)(op);
fs.writeFileSync(process.argv[3], Buffer.concat(output));
process.stdout.write(`${process.version}\n`);

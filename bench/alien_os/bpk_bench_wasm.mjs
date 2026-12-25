// bench/alien_os/bpk_bench_wasm.mjs -- V8 and JavaScriptCore side of bench/alien_os/bpk_bench_wasm.aln.
//   node|bun bpk_bench_wasm.mjs <module.wasm> <job.json> <output file>
// Runs the job's operations in order and writes only raw 64-bit words: sizes, results and elapsed milliseconds.
// The engine version goes to stdout. Workloads, checks, statistics and the report are in Alien.
import crypto from "node:crypto";
import fs from "node:fs";
import { inspect } from "node:util";
import zlib from "node:zlib";

const fail = (what, value) => { throw new TypeError(`${what}: ${inspect(value)}`); };
const list = (x, n) => (Array.isArray(x) && x.length === (n ?? x.length) ? x : fail("malformed list", x));
const [modulePath, jobPath, outputPath] = list(process.argv, 5).slice(2);
const bytes = fs.readFileSync(modulePath);
const { exports } = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
const output = [];
const emit = (words) => output.push(new Uint8Array(words.buffer));
const integer = (x) => (Number.isSafeInteger(x) ? x : fail("not an exact integer", x));
const count = (x) => (integer(x) >= 1 && x <= 1000000 ? x : fail("not in 1..1000000", x));
const own = (map, key) => (typeof key === "string" && Object.hasOwn(map, key) ? map[key] : fail("unknown name", key));
const kernel = (n) => ({ name }, f = own(exports, name)) =>
  (typeof f === "function" && f.length === n ? f : fail(`not a function of arity ${n}`, f));
const hex = (x) => (typeof x === "string" && /^(?:[0-9a-f]{2})+$/.test(x) ? Buffer.from(x, "hex") : fail("not hex", x));
const word = (x) => (typeof x === "bigint" && BigInt.asIntN(64, x) === x ? x : fail("not an i64", x));
const types = { i64: word, i32: (x) => (integer(x) === (x | 0) ? BigInt(x) : fail("not an i32", x)) };

// Kinds of arms. bind makes an arm's input from its job entry. run does n units of work on it and returns their sum.
const kinds = {
  batch: { bind: kernel(1), run: (n, f) => f(n) },
  repeat: { bind: kernel(0), run: (n, f) => { let sum = 0n; for (let i = 0n; i < n; i++) sum += f(); return sum; } },
  merkle: {
    bind: ({ leaf, node, fill, size, chunk, want }) => ({ leaf: hex(leaf), node: hex(node), want: hex(want),
      data: Buffer.alloc(count(size), hex(fill)), chunk: count(chunk), createHash: crypto.createHash }),
    run: (n, { leaf, node, want, data, chunk, createHash }) => {
      let good = 0n;
      for (let i = 0n; i < n; i++) {
        const root = createHash("sha256").update(node);
        for (let at = 0; at < data.length; at += chunk) {
          root.update(createHash("sha256").update(leaf).update(data.subarray(at, at + chunk)).digest());
        }
        if (root.digest().equals(want)) good++;
      }
      return good;
    },
  },
  signature: {
    bind: ({ key, message, signature }) => ({ message: hex(message), signature: hex(signature),
      key: crypto.createPublicKey({ key: hex(key), format: "der", type: "spki" }), verify: crypto.verify }),
    run: (n, { message, signature, key, verify }) => {
      let good = 0n;
      for (let i = 0n; i < n; i++) if (verify(null, message, key, signature)) good++;
      return good;
    },
  },
};
const timer = `(n, input) => { const start = performance.now(); const result = run(n, input);
  const elapsed = performance.now() - start; return { elapsed, result }; }`;
let armCount = 0;
const operations = {
  measure: () => emit(BigInt64Array.of(BigInt(bytes.length), BigInt(zlib.gzipSync(bytes, { level: 9 }).length))),
  call: ({ name, args, result }) => emit(BigInt64Array.of(own(types, result)(
    kernel(list(args).length)({ name })(...args.map((x) => BigInt(integer(x))))))),
  // Run the [arm, count] pairs of warmup, then those of runs on the clock. Each arm gets its own function code, so that
  // every call site sees one target. Engines share code between equal sources, so the text holds the arm's number.
  time({ arms, warmup, runs }) {
    const lanes = list(arms).map((arm) => {
      const { bind, run } = own(kinds, arm.kind);
      const source = `const run = ${run}; return { run, time: ${timer} }; /* arm ${armCount++} */`;
      return { ...new Function(source)(), input: bind(arm) };
    });
    const step = ([arm, n]) => [lanes[integer(arm)] ?? fail("unknown arm", arm), BigInt(count(n))];
    const [warm, timed] = [warmup, runs].map((steps) => list(steps).map((pair) => step(list(pair, 2))));
    const results = warm.map(([lane, n]) => lane.run(n, lane.input));
    const samples = timed.map(([lane, n]) => lane.time(n, lane.input));
    emit(Float64Array.from(samples, ({ elapsed }) => elapsed));
    emit(BigInt64Array.from([...results, ...samples.map(({ result }) => result)], word));
  },
};
for (const op of list(JSON.parse(fs.readFileSync(jobPath, "utf8")))) own(operations, op.kind)(op);
fs.writeFileSync(outputPath, Buffer.concat(output));
process.stdout.write(`${process.version}\n`);

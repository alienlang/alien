// bench/playground/run_bench.mjs -- V8 and JavaScriptCore side of bench/playground/run_bench.aln.
// Runs the job's arms on the playground runtime and writes raw facts: zlib sizes, the engine's view of each module,
// elapsed milliseconds and what every call returned. Checks, statistics and the report are in Alien.
import fs from "node:fs";
import { pathToFileURL } from "node:url";
import zlib from "node:zlib";

if (process.argv.length !== 4) throw new TypeError("usage: run_bench.mjs <job.json> <result.json>");
const job = JSON.parse(fs.readFileSync(process.argv[2], "utf8")), TE = new TextEncoder();
if (![job.wasm, job.gzip, job.packs, job.arms].every(Array.isArray)) throw new TypeError("bad job: not a list");
const read = (name, encoding) => fs.readFileSync(`${job.dist}/${name}`, encoding);
const load = (name) => import(pathToFileURL(`${job.dist}/${name}`).href);
const { createStatelessWasmCaller, compileWasmModule } = await load("playground_wasm_rt.mjs");
const { createPlaygroundEngine } = await load("playground_engine.mjs");
const { createAlienOsHost } = await load("playground_os_host.mjs");
const { WAREHOUSE_PRESETS } = await load("playground_editor.mjs");

const wasm = job.wasm.map((name) => {
  const module = new WebAssembly.Module(read(name)), { memory } = new WebAssembly.Instance(module, {}).exports;
  return { imports: WebAssembly.Module.imports(module).length, memory_bytes: memory.buffer.byteLength };
});
const gzip = job.gzip.map((name) => zlib.gzipSync(read(name), { level: 9 }).length);
// Values that a request names instead of holding: packs, presets and what an earlier arm kept.
const inputs = new Map(Object.entries(WAREHOUSE_PRESETS).map(([name, text]) => [`preset:${name}`, text]));
for (const [name, file] of job.packs) inputs.set(`pack:${name}`, read(file).toString("base64"));
const callers = new Map(); // by label: a compiled module and the warm caller that all arms of the label share
async function open({ file, options }) {
  if (callers.has(options.label)) return callers.get(options.label);
  const module = await compileWasmModule(read(file)), warm = createStatelessWasmCaller({ module, ...options });
  callers.set(options.label, { module, warm });
  return { module, warm };
}
let engine = null; // shared by all requests
// A kind prepares an arm outside the clock. It returns the call to time and a view of the output to report.
const kinds = {
  async bytes({ caller, name, file, options }) {
    const { warm } = await open(caller), input = read(file);
    return [() => warm.callBytes(name, input, options), ({ ok, rc, bytes }) => ({ ok, rc, length: bytes.length })];
  },
  async json({ caller, cold, name, request, options, report, keep }) {
    const { module, warm } = await open(caller);
    const body = Object.fromEntries(request.map(([key, from, value]) => [key, from ? inputs.get(from) : value]));
    const target = () => (cold ? createStatelessWasmCaller({ module, ...caller.options, label: cold }) : warm);
    return [() => target().callJson(name, TE.encode(JSON.stringify(body)), options), (output) => {
      if (keep) inputs.set(keep.as, output[keep.field]?.slice(0, keep.count));
      return Object.fromEntries(report.map((key) => [key, output[key]]));
    }];
  },
  async request({ compiler, backend, source, request }) {
    if (!engine) {
      const binaries = { compilerWasmBytes: read(compiler), backendWasmBytes: read(backend) };
      engine = await createPlaygroundEngine({ ...binaries, framedReadOnly: true });
      await engine.init(read(source, "utf8"));
    }
    return [() => engine.request(request), ({ status, body }) => ({ status, body })];
  },
  async snapshot({ kernel, files }) {
    const initialFiles = Object.fromEntries(files.map(([name, file]) => [name, read(file, "utf8")]));
    const host = await createAlienOsHost({ osWasmBytes: read(kernel), initialFiles });
    return [() => host.refreshSnapshot({ notify: false }), (s) => ({ domains: Object.keys(s?.domains ?? {}) })];
  },
};
const sound = (arm) => typeof arm?.kind === "string" && Object.hasOwn(kinds, arm.kind) && arm.warmup + arm.runs > 0
  && [arm.warmup, arm.runs].every((n) => Number.isSafeInteger(n) && n >= 0 && n <= 10000);
if (!job.arms.every(sound)) throw new TypeError("bad arm");
const arms = [];
for (const arm of job.arms) {
  const [call, view] = await kinds[arm.kind](arm), outputs = [], elapsed = [];
  const store = (output) => outputs.push(JSON.parse(JSON.stringify(view(output)))); // a later call may change output
  for (let i = 0; i < arm.warmup + arm.runs; i++) {
    const timed = i >= arm.warmup, start = timed ? performance.now() : 0, raw = call();
    const output = typeof raw?.then === "function" ? await raw : raw; // without a promise, no microtask may run here
    if (timed) elapsed.push(performance.now() - start);
    store(output);
  }
  arms.push({ elapsed, outputs });
}
engine?.close();
fs.writeFileSync(process.argv[3], JSON.stringify({ versions: process.versions, wasm, gzip, arms }));
process.exit(0); // the runtime may still hold channels or timers

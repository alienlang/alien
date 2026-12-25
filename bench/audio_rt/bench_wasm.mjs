// bench/audio_rt/bench_wasm.mjs -- V8 and JavaScriptCore side of bench/audio_rt/bench_wasm.aln.
//   node|bun bench_wasm.mjs <job.json> <output file>
// Runs the job's operations in order and writes only raw bytes: memory read back, call results and elapsed
// milliseconds as float64. Engine versions go to stdout. Checks, statistics and reports are in Alien.

import fs from "node:fs";

const [jobPath, outputPath] = process.argv.slice(2);
const job = JSON.parse(fs.readFileSync(jobPath, "utf8"));
const memory = new WebAssembly.Memory({ initial: job.pages, maximum: job.pages });

const modules = job.modules.map(({ path, importsMemory }) => {
  const imports = importsMemory ? { env: { __linear_memory: memory } } : {};
  const instance = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(path)), imports);
  return { exports: instance.exports, memory: importsMemory ? memory : instance.exports.memory };
});

const output = [];
const emit = (numbers) => output.push(new Uint8Array(Float64Array.from(numbers).buffer));

// A range starts at a fixed offset, or where the module's own pointer export says.
function range({ module, offset, pointer, index, length }) {
  const { exports, memory } = modules[module];
  return new Uint8Array(memory.buffer, pointer ? exports[pointer](index) : offset, length);
}

// Each arm gets its own function code, so that the engine optimizes its call site for one kernel. Engines share code
// between equal sources, so the text holds the arm's number. Nothing but checked numbers goes into the text.
let armCount = 0;
function bind({ module, name, args }) {
  const id = armCount++;
  if (![module, id].every(Number.isSafeInteger) || !Array.isArray(args) || !args.every(Number.isFinite)) {
    throw new TypeError(`arm ${id}: module and arguments must be numbers`);
  }
  const source = `return () => kernel(${args.join(", ")}); /* arm ${id}, module ${module} */`;
  return new Function("kernel", source)(modules[module].exports[name]);
}

function repeat({ run, hasStatus }, count) {
  let status = 0;
  if (hasStatus) {
    for (let i = 0; i < count; i++) status |= run();
  } else {
    for (let i = 0; i < count; i++) run();
  }
  return status;
}

// Interleave the arms batch by batch. Emits per arm: warmup status, timed status, then one elapsed time per batch.
function time({ arms, warmup, batches, calls }) {
  const lanes = arms.map((arm) => ({
    run: bind(arm), hasStatus: arm.hasStatus, warm: 0, timed: 0, elapsed: new Float64Array(batches),
  }));
  for (let i = 0; i < warmup; i++) {
    for (const lane of lanes) lane.warm |= repeat(lane, 1);
  }
  for (let i = 0; i < batches; i++) {
    for (const lane of lanes) {
      const start = performance.now();
      const status = repeat(lane, calls);
      lane.elapsed[i] = performance.now() - start;
      lane.timed |= status;
    }
  }
  for (const { warm, timed, elapsed } of lanes) {
    emit([warm, timed]);
    output.push(new Uint8Array(elapsed.buffer));
  }
}

for (const op of job.operations) {
  if (op.kind === "write") range(op).set(Buffer.from(op.hex, "hex"));
  else if (op.kind === "read") output.push(range(op).slice());
  else if (op.kind === "call") emit([modules[op.module].exports[op.name](...op.args)]);
  else if (op.kind === "time") time(op);
  else throw new Error(`unknown operation: ${op.kind}`);
}
fs.writeFileSync(outputPath, "");
for (const bytes of output) fs.appendFileSync(outputPath, bytes);
process.stdout.write(`${JSON.stringify(process.versions)}\n`);

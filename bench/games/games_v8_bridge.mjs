// bench/games/games_v8_bridge.mjs -- V8 side of bench/games/run_all_benchmarks.aln.
//   go-wasm <wasm_exec.js> <go.wasm> <warmup> <ticks> <runs>: time the Go Wasm kernels on V8.
//   sizes <file>...: raw and gzip-9 byte counts from the zlib that bench_g4.mjs uses.
// It prints raw observations as one JSON line. Statistics, checks and reports are in Alien.

import fs from 'node:fs';
import { createRequire } from 'node:module';
import zlib from 'node:zlib';

function timeKernel(kernel, ticks, runs) {
  const samples = [];
  const checksums = [];
  for (let run = 0; run < runs; run++) {
    const start = performance.now();
    const checksum = kernel(ticks);
    samples.push(performance.now() - start);
    checksums.push(checksum);
  }
  return { samples, checksums };
}

async function goWasm([wasmExec, wasmPath, ...counts]) {
  const [warmup, ticks, runs] = counts.map(Number);
  globalThis.fs = fs;
  createRequire(import.meta.url)(wasmExec);
  const go = new globalThis.Go();
  const { instance } = await WebAssembly.instantiate(fs.readFileSync(wasmPath), go.importObject);
  go.run(instance);
  await new Promise((resolve) => setTimeout(resolve, 50));
  globalThis.goBenchG1(warmup);
  globalThis.goBenchG2(warmup);
  const g1 = timeKernel(globalThis.goBenchG1, ticks, runs);
  const g2 = timeKernel(globalThis.goBenchG2, ticks, runs);
  return { g1, g2 };
}

function sizes(paths) {
  return paths.map((path) => {
    const bytes = fs.readFileSync(path);
    return [bytes.byteLength, zlib.gzipSync(bytes, { level: 9 }).byteLength];
  });
}

const operations = { 'go-wasm': goWasm, sizes };
const [operation, ...args] = process.argv.slice(2);
if (!Object.hasOwn(operations, operation)) throw new Error(`unknown operation: ${operation}`);
const reply = await operations[operation](args);
fs.writeSync(1, JSON.stringify(reply) + '\n');
// The Go program never returns, so end the process here.
process.exit(0);

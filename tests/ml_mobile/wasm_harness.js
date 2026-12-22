// Runs an ml_mobile test program compiled to wasm32 with tests/ml_mobile/harness_wasm.c (the vector harness,
// format harness, tokenizer harness or dispatch test) under node or bun:
//   node wasm_harness.js MODULE.wasm INPUT_FILE [ARG]
//   node wasm_harness.js --probe-relaxed
//   node wasm_harness.js --expect-invalid MODULE.wasm
// Use INPUT_FILE = "-" when the program takes only ARG (e.g. dispatch_test).
// The exit status is the program's: 0 passed, 1 mismatch, 2 malformed input.
'use strict';
const fs = require('fs');
const RELAXED_DOT_PROBE = new Uint8Array([
  0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x01,0x08,0x01,0x60,0x03,0x7b,0x7b,0x7b,
  0x01,0x7b,0x03,0x02,0x01,0x00,0x0a,0x0d,0x01,0x0b,0x00,0x20,0x00,0x20,0x01,0x20,
  0x02,0xfd,0x93,0x02,0x0b,
]);
const args = process.argv.slice(2);
if (args[0] === '--probe-relaxed' && args.length === 1) {
  process.exit(WebAssembly.validate(RELAXED_DOT_PROBE) ? 0 : 1);
}
if (args[0] === '--expect-invalid' && args.length === 2) {
  if (WebAssembly.validate(fs.readFileSync(args[1]))) {
    console.error('[FAIL] wasm module unexpectedly validated on this engine');
    process.exit(1);
  }
  console.log('[PASS] engine cleanly rejected relaxed-SIMD module via WebAssembly.validate');
  process.exit(0);
}
const decoder = new TextDecoder();
const encoder = new TextEncoder();
let memory = null;
const imports = {
  env: {
    hx_js_write: (fd, ptr, len) => {
      const text = decoder.decode(new Uint8Array(memory.buffer, ptr, len));
      (fd === 2 ? process.stderr : process.stdout).write(text);
    },
  },
};
if (args[0] === '--dual' && args.length >= 4) {
  const [, cPath, aPath, inPath, extra] = args;
  const ab = encoder.encode(extra || '');
  if (ab.length >= 256) {
    console.error('[FAIL] wasm CLI argument exceeds 255 bytes');
    process.exitCode = 2;
  } else {
    memory = new WebAssembly.Memory({ initial: 2048, maximum: 4096 });
    const ce = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(cPath)),
      { env: { memory, hx_js_write: imports.env.hx_js_write } }).exports;
    const ae = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(aPath)),
      { env: Object.assign({ memory, hx_js_write: imports.env.hx_js_write }, ce) }).exports;
    ae.alien_lib_init();
    let flen = -1, ok = true;
    if (inPath !== '-') {
      const data = fs.readFileSync(inPath);
      if (data.length > ce.hx_wasm_capacity()) {
        console.error('[FAIL] the input file is larger than the wasm buffer');
        process.exitCode = 2;
        ok = false;
      } else {
        new Uint8Array(memory.buffer, ce.hx_wasm_buffer(), data.length).set(data);
        flen = data.length;
      }
    }
    if (ok) {
      const argPtr = ce.hx_wasm_arg_buffer();
      new Uint8Array(memory.buffer, argPtr, ab.length).set(ab);
      new Uint8Array(memory.buffer, argPtr + ab.length, 1)[0] = 0;
      process.exitCode = Number(ae.aln_wasm_run_arg(argPtr, BigInt(flen)));
    }
  }
} else {
const [wasmPath, vecPath, extraArg] = args;
if (!wasmPath || !vecPath) {
  console.error('usage: wasm_harness.js MODULE.wasm INPUT_FILE [ARG]');
  process.exit(2);
}
const instance = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(wasmPath)), imports);
const e = instance.exports;
memory = e.memory;
if (extraArg !== undefined && e.hx_wasm_arg_buffer && e.hx_wasm_run_arg) {
  const ab = encoder.encode(extraArg);
  if (ab.length >= 256) {
    console.error('[FAIL] wasm CLI argument exceeds 255 bytes');
    process.exit(2);
  }
  new Uint8Array(memory.buffer, e.hx_wasm_arg_buffer(), ab.length).set(ab);
  if (vecPath === '-') {
    process.exitCode = e.hx_wasm_run_arg(0xFFFFFFFF, ab.length);
  } else {
    const data = fs.readFileSync(vecPath);
    if (data.length > e.hx_wasm_capacity()) {
      console.error('[FAIL] the input file is larger than the wasm buffer');
      process.exit(2);
    }
    new Uint8Array(memory.buffer, e.hx_wasm_buffer(), data.length).set(data);
    process.exitCode = e.hx_wasm_run_arg(data.length, ab.length);
  }
} else {
  const data = fs.readFileSync(vecPath);
  if (data.length > e.hx_wasm_capacity()) {
    console.error('[FAIL] the input file is larger than the wasm buffer');
    process.exit(2);
  }
  new Uint8Array(memory.buffer, e.hx_wasm_buffer(), data.length).set(data);
  process.exitCode = e.hx_wasm_run(data.length);
}
}

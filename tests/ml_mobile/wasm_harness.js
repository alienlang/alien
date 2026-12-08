// Runs an ml_mobile test program compiled to wasm32 with tests/ml_mobile/harness_wasm.c (the vector harness or
// the format harness) under node or bun, over one input file:
//   node wasm_harness.js MODULE.wasm INPUT_FILE
// The exit status is the program's: 0 passed, 1 mismatch, 2 malformed input.
'use strict';
const fs = require('fs');
const [wasmPath, vecPath] = process.argv.slice(2);
if (!wasmPath || !vecPath) {
  console.error('usage: wasm_harness.js MODULE.wasm INPUT_FILE');
  process.exit(2);
}
let memory = null;
const decoder = new TextDecoder();
const imports = {
  env: {
    hx_js_write: (fd, ptr, len) => {
      const text = decoder.decode(new Uint8Array(memory.buffer, ptr, len));
      (fd === 2 ? process.stderr : process.stdout).write(text);
    },
  },
};
const instance = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(wasmPath)), imports);
const e = instance.exports;
memory = e.memory;
const data = fs.readFileSync(vecPath);
if (data.length > e.hx_wasm_capacity()) {
  console.error('[FAIL] the input file is larger than the wasm buffer');
  process.exit(2);
}
new Uint8Array(memory.buffer, e.hx_wasm_buffer(), data.length).set(data);
process.exitCode = e.hx_wasm_run(data.length);

// Wasm32 parity runner for exact_md_alien.wasm (executed in Node v24 and Bun).
import { readFileSync } from 'node:fs';

const wasmPath = process.argv[2];
if (!wasmPath) {
  console.error('Usage: node wasm_parity.mjs <exact_md_alien.wasm>');
  process.exit(2);
}

const bytes = readFileSync(wasmPath);
if (!WebAssembly.validate(bytes)) {
  console.error('[FAIL] WebAssembly.validate rejected', wasmPath);
  process.exit(1);
}

const { instance } = await WebAssembly.instantiate(bytes, {});
const exp = instance.exports;
const mem = exp.memory;
const alloc = exp.alien_wasm_alloc;
const free = exp.alien_wasm_free;
const styleWire = exp.exact_md_style_wire;

if (!mem || !alloc || !styleWire) {
  console.error('[FAIL] missing expected exports (memory, alien_wasm_alloc, exact_md_style_wire)');
  process.exit(1);
}

function callWasm(src, hasReveal = false, revStart = 0, revEnd = 0) {
  const enc = new TextEncoder().encode(src);
  const srcPtr = alloc(enc.length || 1);
  new Uint8Array(mem.buffer, srcPtr, enc.length).set(enc);
  let cap = Math.max(4096, enc.length * 4);
  while (true) {
    const outPtr = alloc(cap);
    const n = Number(styleWire(srcPtr, BigInt(enc.length), hasReveal ? 1 : 0, BigInt(revStart), BigInt(revEnd), outPtr, BigInt(cap)));
    if (n >= 0) {
      const out = new TextDecoder().decode(new Uint8Array(mem.buffer, outPtr, n));
      if (free) { free(outPtr, cap); free(srcPtr, enc.length || 1); }
      return out;
    }
    if (free) free(outPtr, cap);
    cap = -n;
  }
}

const smoke = callWasm('# Hello **world**');
const expected = '{"p":[[0,17,1,1,0,0]],"s":[[10,15,1,""]],"h":[[0,2],[8,10],[15,17]],"r":[]}';
if (smoke !== expected) {
  console.error('[FAIL] wasm smoke mismatch:', smoke, '!=', expected);
  process.exit(1);
}
console.log('[PASS] wasm32 parity smoke ok');

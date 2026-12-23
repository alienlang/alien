// Runs a dual-module (C bridge + Alien harness) ml_mobile wasm32 test under node or bun:
//   node wasm_harness.js --dual C_MOD.wasm ALN_MOD.wasm INPUT_FILE [ARG]
//   node wasm_harness.js --replay C_MOD.wasm ALN_MOD.wasm INPUT_FILE COUNT [MAX_PAGES [EXPECTED [ARG]]]
//   node wasm_harness.js --probe-relaxed
//   node wasm_harness.js --expect-invalid MODULE.wasm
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
const isReplay = args[0] === '--replay';
if ((!isReplay && (args[0] !== '--dual' || args.length < 4)) || (isReplay && (args.length < 5 || args.length > 8))) {
  console.error('usage: wasm_harness.js --dual|--replay C ALN IN [ARG|COUNT [MAX [EXP [ARG]]]]');
  process.exit(2);
}
const decoder = new TextDecoder();
const encoder = new TextEncoder();
const [, cPath, aPath, inPath, extra, maxArg, expPath, replayArg] = args;
const reps = isReplay ? Number(extra) : 1;
const maxPages = isReplay && maxArg !== undefined && maxArg !== '-' ? Number(maxArg) : 4096;
const expOut = isReplay && expPath !== undefined && expPath !== '-' ? fs.readFileSync(expPath, 'utf8') : null;
if (isReplay && (!Number.isInteger(reps) || reps < 1 || !Number.isInteger(maxPages) || maxPages < 2048)) {
  console.error('[FAIL] wasm replay count (>= 1) or maxPages (>= 2048) invalid');
  process.exit(2);
}
const ab = encoder.encode(isReplay ? (replayArg || '') : (extra || ''));
if (ab.length >= 256) {
  console.error('[FAIL] wasm CLI argument exceeds 255 bytes');
  process.exit(2);
}
const memory = new WebAssembly.Memory({ initial: isReplay ? maxPages : 2048, maximum: maxPages });
let cap = '', capErr = '';
const hx_js_write = (fd, ptr, len) => {
  const text = decoder.decode(new Uint8Array(memory.buffer, ptr, len));
  if (isReplay) {
    if (fd === 2) { capErr += text; process.stderr.write(text); } else { cap += text; }
    return;
  }
  (fd === 2 ? process.stderr : process.stdout).write(text);
};
const ce = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(cPath)),
  { env: { memory, hx_js_write } }).exports;
const ae = new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(aPath)),
  { env: Object.assign({ memory, hx_js_write }, ce) }).exports;
ae.alien_lib_init();
if (typeof ce.hx_stack_low !== 'function') {
  console.error('[FAIL] wasm harness: missing hx_stack_low export');
  process.exit(1);
}
const cBuf = ce.hx_wasm_buffer() >>> 0, cArg = ce.hx_wasm_arg_buffer() >>> 0;
const cSb = ce.hx_scratch_base() >>> 0, cSc = ce.hx_scratch_cap() >>> 0;
const cSp = ce.hx_stack_low() >>> 0;
const cLo = Math.min(cBuf, cArg, cSb, cSp), cHi = cSb + cSc;
const pinEnd = ((cHi + 65535) & ~65535) >>> 0, probe = 4194304;
if (typeof ae.alien_wasm_alloc !== 'function') {
  console.error('[FAIL] wasm harness: missing alien_wasm_alloc export');
  process.exit(1);
}
const p0 = ae.alien_wasm_alloc(probe) >>> 0, h1 = p0 + probe;
if (cLo < 67108864 || cSp >= cSb || cSc === 0 || p0 === 0 || h1 + 16 > 67108864 || pinEnd <= h1 + 16
    || pinEnd > memory.buffer.byteLength) {
  console.error('[FAIL] wasm harness: Alien/C memory overlap (h1=' + h1 + ', cLo=' + cLo
    + ', stackLow=' + cSp + ', pinEnd=' + pinEnd + ')');
  process.exit(1);
}
if ((ae.alien_wasm_alloc(pinEnd - h1 - 16) >>> 0) !== h1 + 16) {
  console.error('[FAIL] wasm harness: failed to pin C region [' + cLo + ', ' + pinEnd + ')');
  process.exit(1);
}
if (typeof ae.alien_wasm_free === 'function') ae.alien_wasm_free(p0, probe);
let flen = -1;
if (inPath !== '-') {
  const data = fs.readFileSync(inPath);
  if (data.length > ce.hx_wasm_capacity()) {
    console.error('[FAIL] the input file is larger than the wasm buffer');
    process.exit(2);
  }
  new Uint8Array(memory.buffer, ce.hx_wasm_buffer(), data.length).set(data);
  flen = data.length;
}
const argPtr = ce.hx_wasm_arg_buffer();
new Uint8Array(memory.buffer, argPtr, ab.length).set(ab);
new Uint8Array(memory.buffer, argPtr + ab.length, 1)[0] = 0;
if (!isReplay) {
  process.exitCode = Number(ae.aln_wasm_run_arg(argPtr, BigInt(flen)));
} else {
  if (typeof ae.wasm_alloc_live !== 'function') {
    console.error('[FAIL] wasm replay: missing wasm_alloc_live export');
    process.exit(1);
  }
  const baseMem = memory.buffer.byteLength;
  let first = '';
  for (let i = 0; i < reps; i++) {
    cap = ''; capErr = '';
    const rc = Number(ae.aln_wasm_run_arg(argPtr, BigInt(flen)));
    if (rc !== 0) {
      const out = cap.trim().slice(0, 400), err = capErr.trim().slice(0, 400);
      const info = (out ? ' stdout=' + out : '') + (err ? ' stderr=' + err : '');
      console.error('[FAIL] wasm replay #' + i + ' exit ' + rc + info);
      process.exit(1);
    }
    const live = Number(ae.wasm_alloc_live());
    if (live !== 0) { console.error('[FAIL] wasm replay #' + i + ' leaked ' + live + ' B'); process.exit(1); }
    if (memory.buffer.byteLength !== baseMem) {
      console.error('[FAIL] wasm replay #' + i + ' mem growth: ' + baseMem + ' -> ' + memory.buffer.byteLength);
      process.exit(1);
    }
    if (i === 0) {
      first = cap;
      if (first.length === 0) { console.error('[FAIL] wasm replay produced empty output'); process.exit(1); }
      if (expOut !== null && first !== expOut) {
        console.error('[FAIL] wasm replay #0 verdict mismatch vs expected'); process.exit(1);
      }
    } else if (cap !== first) {
      console.error('[FAIL] wasm replay #' + i + ' output drift');
      process.exit(1);
    }
    if (expOut === null && (cap.includes('[FAIL]') || cap.includes('ERR:') || capErr.includes('[FAIL]')
        || capErr.includes('ERR:'))) {
      console.error('[FAIL] wasm replay #' + i + ' captured failure output'); process.exit(1);
    }
  }
  const tag = expOut === null && first.indexOf('\n') === first.length - 1 ? ' [' + first.trim() + ']' : '';
  const desc = reps === 1 ? '1 call' : reps + ' identical calls';
  console.log('[PASS] wasm replay: ' + desc + ', live=0 B, 0 B linear growth (' + baseMem + ' B)' + tag);
}

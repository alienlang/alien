// Run a C bridge and Alien harness in disjoint regions of one Node/Bun Wasm memory.
'use strict';
const fs = require('fs');
const args = process.argv.slice(2);
const [mode, cPath, aPath, input, extra, maxArg, expected, replayArg] = args;
function fail(message, code = 1) {
  console.error('[FAIL] wasm ' + message);
  process.exit(code);
}
if (mode === '--probe-relaxed' && args.length === 1) {
  const dot = new Uint8Array([
    0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x01,0x08,0x01,0x60,0x03,0x7b,0x7b,0x7b,
    0x01,0x7b,0x03,0x02,0x01,0x00,0x0a,0x0d,0x01,0x0b,0x00,0x20,0x00,0x20,0x01,0x20,
    0x02,0xfd,0x93,0x02,0x0b,
  ]);
  process.exit(WebAssembly.validate(dot) ? 0 : 1);
}
if (mode === '--expect-invalid' && args.length === 2) {
  if (WebAssembly.validate(fs.readFileSync(cPath))) fail('module unexpectedly validated on this engine');
  console.log('[PASS] engine cleanly rejected relaxed-SIMD module via WebAssembly.validate');
  process.exit(0);
}
const replay = mode === '--replay';
if (replay ? args.length < 5 || args.length > 8 : mode !== '--dual' || args.length < 4) {
  fail('usage: wasm_harness.js --dual|--replay C ALN IN [ARG|COUNT [MAX [EXP [ARG]]]]', 2);
}
const reps = replay ? Number(extra) : 1;
const max = replay && maxArg !== undefined && maxArg !== '-' ? Number(maxArg) : 4096;
if (!Number.isSafeInteger(reps) || reps < 1 || !Number.isSafeInteger(max) || max < 2048) {
  fail('replay count (>= 1) or maxPages (>= 2048) invalid', 2);
}
const want = replay && expected !== undefined && expected !== '-' ? fs.readFileSync(expected, 'utf8') : null;
const arg = new TextEncoder().encode(((replay ? replayArg : extra) || '') + '\0');
if (arg.length > 256) fail('CLI argument exceeds 255 bytes', 2);
const memory = new WebAssembly.Memory({ initial: replay ? max : 2048, maximum: max });
const decoder = new TextDecoder();
let stdout, stderr;
function write(fd, ptr, len) {
  const text = decoder.decode(new Uint8Array(memory.buffer, ptr, Number(len)));
  if (!replay || fd === 2) (fd === 2 ? process.stderr : process.stdout).write(text);
  if (replay && fd === 2) stderr += text;
  if (replay && fd !== 2) stdout += text;
  return len;
}
function load(path, imports) {
  const mod = new WebAssembly.Module(fs.readFileSync(path));
  return new WebAssembly.Instance(mod, { env: { memory, write, ...imports } }).exports;
}
const c = load(cPath, {}), a = load(aPath, c);
a.alien_lib_init();
if (typeof c.hx_stack_low !== 'function') fail('harness: missing hx_stack_low export');
if (typeof a.alien_wasm_alloc !== 'function') fail('harness: missing alien_wasm_alloc export');
const buf = c.hx_wasm_buffer() >>> 0, argPtr = c.hx_wasm_arg_buffer() >>> 0;
const stack = c.hx_stack_low() >>> 0, scratch = c.hx_scratch_base() >>> 0, cap = c.hx_scratch_cap() >>> 0;
const low = Math.min(buf, argPtr, stack, scratch), end = Math.ceil((scratch + cap) / 65536) * 65536;
// Pin through the last C page. The second allocation must immediately follow the probe and its header.
const probe = 4194304, base = a.alien_wasm_alloc(probe) >>> 0, next = base + probe + 16;
if (low < 67108864 || stack >= scratch || !cap || !base || next > 67108864 || end <= next
    || end > memory.buffer.byteLength) {
  fail(`harness: Alien/C memory overlap (next=${next}, cLo=${low}, stackLow=${stack}, pinEnd=${end})`);
}
if ((a.alien_wasm_alloc(end - next) >>> 0) !== next) fail(`harness: failed to pin C region [${low}, ${end})`);
if (typeof a.alien_wasm_free === 'function') a.alien_wasm_free(base, probe);
const data = input === '-' ? null : fs.readFileSync(input);
if (data && data.length > c.hx_wasm_capacity()) fail('input file is larger than the wasm buffer', 2);
if (data) new Uint8Array(memory.buffer, buf, data.length).set(data);
new Uint8Array(memory.buffer, argPtr, arg.length).set(arg);
const run = () => Number(a.aln_wasm_run_arg(argPtr, BigInt(data ? data.length : -1)));
if (!replay) {
  process.exitCode = run();
} else {
  if (typeof a.wasm_alloc_live !== 'function') fail('replay: missing wasm_alloc_live export');
  const size = memory.buffer.byteLength;
  let first;
  for (let i = 0; i < reps; i++) {
    stdout = stderr = '';
    const rc = run(), label = `replay #${i}`;
    if (rc !== 0) {
      fail(`${label} exit ${rc} stdout=${stdout.trim().slice(0, 400)} stderr=${stderr.trim().slice(0, 400)}`);
    }
    const live = Number(a.wasm_alloc_live());
    if (live !== 0) fail(`${label} leaked ${live} B`);
    if (memory.buffer.byteLength !== size) fail(`${label} mem growth: ${size} -> ${memory.buffer.byteLength}`);
    if (!stdout) fail('replay produced empty output');
    if (/\[FAIL\]|ERR:/.test(stdout) || /\[FAIL\]|ERR:/.test(stderr)) fail(`${label} captured failure output`);
    if (i === 0) first = stdout;
    if (stdout !== first) fail(`${label} output drift`);
    if (want !== null && stdout !== want) fail(`${label} verdict mismatch vs expected`);
  }
  const tag = want === null && first.indexOf('\n') === first.length - 1 ? ` [${first.trim()}]` : '';
  const desc = reps === 1 ? '1 call' : `${reps} identical calls`;
  console.log(`[PASS] wasm replay: ${desc}, live=0 B, 0 B linear growth (${size} B)${tag}`);
}

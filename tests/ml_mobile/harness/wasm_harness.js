// Run a C bridge and Alien harness in disjoint regions of one Node/Bun Wasm memory.
'use strict';
const fs = require('fs');
const args = process.argv.slice(2);
const [mode, cPath, aPath, input, extra, maxArg, expected, replayArg] = args;
function fail(message, code = 1) {
  console.error('[FAIL] wasm ' + message);
  process.exit(code);
}
if (mode === '--validate' && args.length === 2) process.exit(WebAssembly.validate(fs.readFileSync(cPath)) ? 0 : 3);
const replay = mode === '--replay';
if (replay ? args.length < 5 || args.length > 8 : mode !== '--dual' || args.length < 4) {
  fail('usage: wasm_harness.js --dual|--replay C ALN IN [ARG|COUNT [MAX [- [ARG]]]]', 2);
}
const reps = replay ? Number(extra) : 1;
const max = replay && maxArg !== undefined && maxArg !== '-' ? Number(maxArg) : 4096;
if (!Number.isSafeInteger(reps) || reps < 1 || !Number.isSafeInteger(max) || max < 2048) {
  fail('replay count (>= 1) or maxPages (>= 2048) invalid', 2);
}
if (replay && expected !== undefined && expected !== '-') fail('replay expected output belongs to the Alien caller', 2);
const arg = new TextEncoder().encode(((replay ? replayArg : extra) || '') + '\0');
if (arg.length > 256) fail('CLI argument exceeds 255 bytes', 2);
const memory = new WebAssembly.Memory({ initial: replay ? max : 2048, maximum: max });
const decoder = new TextDecoder();
let stdout, stderr, fnBase = 0;
function write(fd, ptr, len) {
  const text = decoder.decode(new Uint8Array(memory.buffer, ptr, Number(len)));
  if (!replay) (fd === 2 ? process.stderr : process.stdout).write(text);
  if (replay && fd === 2) stderr += text;
  if (replay && fd !== 2) stdout += text;
  return len;
}
function load(path, imports) {
  const mod = new WebAssembly.Module(fs.readFileSync(path));
  return new WebAssembly.Instance(mod, { env: { memory, write, ...imports, hx_fn_base: () => fnBase } }).exports;
}
const c = load(cPath, {}), a = load(aPath, c);
// Alien calls C kernels through its own table, so append the C module functions after the
// entries Alien reserved and let hx_fn_base report where they landed. Null slots stay null.
const ct = c.__indirect_function_table, at = a.__indirect_function_table;
if (at && !ct) fail('harness: C module does not export its function table');
if (at) {
  fnBase = at.length;
  at.grow(ct.length);
  for (let i = 0; i < ct.length; i++) if (ct.get(i)) at.set(fnBase + i, ct.get(i));
}
a.alien_lib_init();
if (!(c.__stack_low instanceof WebAssembly.Global)) fail('harness: missing __stack_low export');
if (typeof a.alien_wasm_alloc !== 'function') fail('harness: missing alien_wasm_alloc export');
const buf = c.hx_wasm_buffer() >>> 0, argPtr = c.hx_wasm_arg_buffer() >>> 0;
const stack = c.__stack_low.value >>> 0, scratch = c.hx_scratch_base() >>> 0, cap = c.hx_scratch_cap() >>> 0;
const low = Math.min(buf, argPtr, stack, scratch), end = Math.ceil((scratch + cap) / 65536) * 65536;
// Pin through the last C page. The second allocation must immediately follow the probe and its header.
const probe = 4194304, base = a.alien_wasm_alloc(probe) >>> 0, next = base + probe + 16;
if (low < 67108864 || stack >= scratch || !cap || !base || next > 67108864 || end <= next
    || end > memory.buffer.byteLength) {
  fail(`harness: Alien/C memory overlap (next=${next}, cLo=${low}, stackLow=${stack}, pinEnd=${end})`);
}
if ((a.alien_wasm_alloc(end - next) >>> 0) !== next) fail(`harness: failed to pin C region [${low}, ${end})`);
if (typeof a.alien_wasm_free === 'function') a.alien_wasm_free(base, probe);
// IN "@symbols" stands for a "NAME ADDRESS" line per exported data symbol and per exported function in the table.
function symbols() {
  const lines = [];
  for (const [name, x] of Object.entries(c)) {
    if (x instanceof WebAssembly.Global) lines.push(name + ' ' + (x.value >>> 0));
    if (typeof x === 'function') for (let i = 0; i < ct.length; i++) if (ct.get(i) === x) lines.push(name + ' ' + i);
  }
  return Buffer.from(lines.join('\n'));
}
const data = input === '-' ? null : input === '@symbols' ? symbols() : fs.readFileSync(input);
if (data && data.length > c.hx_wasm_capacity()) fail('input file is larger than the wasm buffer', 2);
if (data) new Uint8Array(memory.buffer, buf, data.length).set(data);
new Uint8Array(memory.buffer, argPtr, arg.length).set(arg);
const run = () => Number(a.aln_wasm_run_arg(argPtr, BigInt(data ? data.length : -1)));
// An uncaught Alien trap (a null tier slot, say) returns the export sentinel and records its
// message here, so exit 0 alone never proves the call ran to the end.
function lastError() {
  const ptr = typeof a.alien_last_error === 'function' ? a.alien_last_error() >>> 0 : 0;
  if (!ptr) return '';
  const bytes = new Uint8Array(memory.buffer), nul = bytes.indexOf(0, ptr);
  return decoder.decode(bytes.subarray(ptr, Math.min(nul < 0 ? bytes.length : nul, ptr + 4096))).trim();
}
if (!replay) {
  process.exitCode = run();
  const err = lastError();
  if (err) { console.error('[FAIL] wasm harness: Alien recorded an uncaught error: ' + err); process.exitCode = 1; }
} else {
  if (typeof a.wasm_alloc_live !== 'function') fail('replay: missing wasm_alloc_live export');
  // Raw calls only: [initial bytes, [exit, live, bytes, stdout, stderr]...]. Alien judges them.
  // A failing call ends the set, because the instance may not be fit to call again.
  const size = memory.buffer.byteLength, records = [];
  for (let i = 0; i < reps; i++) {
    stdout = stderr = '';
    let rc;
    try {
      rc = run();
      if (lastError()) throw new Error('Alien recorded an uncaught error: ' + lastError());
    } catch (e) {
      // Keep the evidence a trap would otherwise bury: this call's output, then the finished ones.
      console.error('replay call ' + (i + 1) + ' stdout:\n' + stdout + 'replay call ' + (i + 1) + ' stderr:\n' + stderr);
      console.error('replay finished records: ' + JSON.stringify([size, records]));
      console.error('[FAIL] wasm replay call ' + (i + 1) + ' trapped: ' + (e && e.message ? e.message : e));
      process.exitCode = 1;
      break;
    }
    records.push([rc, Number(a.wasm_alloc_live()), memory.buffer.byteLength, stdout, stderr]);
    if (rc !== 0) break;
  }
  if (!process.exitCode) console.log(JSON.stringify([size, records]));
}

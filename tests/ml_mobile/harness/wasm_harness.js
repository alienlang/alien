// Run a C bridge and Alien harness in disjoint regions of one Node/Bun Wasm memory.
// Usage: --validate C, or C ALN IN INIT MAX with stdin ["run", arg] lines.
'use strict';
const fs = require('fs');
const args = process.argv.slice(2);
if (args[0] === '--validate') {
  if (args.length !== 2) fail('usage: wasm_harness.js --validate C', 2);
  process.exit(WebAssembly.validate(fs.readFileSync(args[1])) ? 0 : 3);
}
const [cPath, aPath, input, initPages, maxPages] = args;
// Requests are ["run", arg] lines composed by the Alien caller; the host only runs them.
const reqs = fs.readFileSync(0, 'utf8').split('\n').filter(l => l.trim()).map(l => JSON.parse(l)[1]);
const memory = new WebAssembly.Memory({ initial: +initPages, maximum: +maxPages });
const decoder = new TextDecoder();
let stdout = '', stderr = '', fnBase = 0;
function fail(message, code = 1) {
  console.error('[FAIL] wasm ' + message);
  process.exit(code);
}
function write(fd, ptr, len) {
  const text = decoder.decode(new Uint8Array(memory.buffer, ptr, Number(len)));
  if (fd === 2) stderr += text;
  else stdout += text;
  return len;
}
function load(path, imports) {
  const mod = new WebAssembly.Module(fs.readFileSync(path));
  const env = { memory, write, ...imports, hx_fn_base: () => fnBase };
  return new WebAssembly.Instance(mod, { env }).exports;
}
const c = load(cPath, {});
const a = load(aPath, c);
const ct = c.__indirect_function_table, at = a.__indirect_function_table;
if (at && !ct) fail('harness: C module does not export its function table');
if (at) {
  fnBase = at.length;
  at.grow(ct.length);
  for (let i = 0; i < ct.length; i++) {
    if (ct.get(i)) at.set(fnBase + i, ct.get(i));
  }
}
a.alien_lib_init();
if (!(c.__stack_low instanceof WebAssembly.Global)) fail('harness: missing __stack_low export');
if (typeof a.alien_wasm_alloc !== 'function') fail('harness: missing alien_wasm_alloc export');
if (typeof a.wasm_alloc_live !== 'function') fail('harness: missing wasm_alloc_live export');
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
const data = input === '-' ? null : fs.readFileSync(input);
if (data) {
  if (data.length > c.hx_wasm_capacity()) fail('input file is larger than the wasm buffer', 2);
  new Uint8Array(memory.buffer, buf, data.length).set(data);
}
function run(arg) {
  const argBuf = new TextEncoder().encode((arg || '') + '\0');
  if (argBuf.length > 256) fail('CLI argument exceeds 255 bytes', 2);
  new Uint8Array(memory.buffer, argPtr, argBuf.length).set(argBuf);
  stdout = stderr = '';
  const rc = Number(a.aln_wasm_run_arg(argPtr, BigInt(data ? data.length : -1)));
  const ptr = (typeof a.alien_last_error === 'function' ? a.alien_last_error() >>> 0 : 0);
  const bytes = new Uint8Array(memory.buffer);
  const nul = ptr ? bytes.indexOf(0, ptr) : -1;
  const lastError = ptr
    ? decoder.decode(bytes.subarray(ptr, Math.min(nul < 0 ? bytes.length : nul, ptr + 4096))).trim()
    : '';
  const live = Number(a.wasm_alloc_live());
  return [rc, live, memory.buffer.byteLength, stdout, stderr, lastError];
}
// One JSON line per stdin ["run", arg] request. Alien judges them.
for (const arg of reqs) {
  try {
    const rec = run(arg);
    console.log(JSON.stringify(rec));
    if (rec[0] !== 0 || rec[5] !== '') break;
  } catch (e) {
    console.log(JSON.stringify(['trap', stdout, stderr, e && e.message ? e.message : String(e)]));
    process.exitCode = 1;
    break;
  }
}

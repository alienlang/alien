// bench/u64/wasm32_parity.mjs <module.wasm> [argv...] -- V8 side of bench/u64/wasm32_parity.aln.
// Runs one WASI command and prints one JSON line: its exit status or trap text, and both output streams in hex.
import fs from 'node:fs';

const LIMIT = 16 * 1024 * 1024, EBADF = 8, EFAULT = 21, EXIT = new Error('proc_exit');
if (process.argv.length < 3) throw new TypeError('usage: node wasm32_parity.mjs <module.wasm> [argv...]');
const [path, ...argv] = process.argv.slice(2);
const fd = fs.openSync(path, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK);
const stat = fs.fstatSync(fd);
if (!stat.isFile() || stat.size > LIMIT) throw new TypeError(`not a regular file of at most 16 MiB: ${path}`);
const module = new WebAssembly.Module(fs.readFileSync(fd));

const args = argv.map((arg) => Buffer.from(`${arg}\0`)), argBytes = Buffer.concat(args);
const streams = { __proto__: null, 1: [], 2: [] };
let written = 0, status = 0, trap = null;
const memory = () => instance.exports.memory.buffer;
// True when size bytes at an address are in memory. Wasm passes i32 as signed numbers, and >>> 0 makes them unsigned.
const inside = (at, size) => (at >>> 0) + size <= memory().byteLength;
// Copy a typed array, whose elements are little-endian on every host of this check, and return the WASI status.
function store(at, data) {
  if (!inside(at, data.byteLength)) return EFAULT;
  new Uint8Array(memory()).set(new Uint8Array(data.buffer, data.byteOffset, data.byteLength), at >>> 0);
  return 0;
}
// Buffers of n iovecs, or null unless the array, every buffer and the word for the total are in memory.
function buffers(iovs, n, total) {
  if (!inside(iovs, 8 * (n >>> 0)) || !inside(total, 4)) return null;
  const words = new Uint32Array(memory().slice(iovs >>> 0, (iovs >>> 0) + 8 * (n >>> 0)));
  const spans = Array.from({ length: n >>> 0 }, (_, i) => [words[2 * i], words[2 * i + 1]]);
  return spans.every((span) => inside(...span)) ? spans.map((span) => new Uint8Array(memory(), ...span)) : null;
}

const wasi = {
  __proto__: null,
  fd_write(stream, iovs, n, total) {
    if (!(stream in streams)) return EBADF;
    const parts = buffers(iovs, n, total);
    if (!parts) return EFAULT;
    const size = parts.reduce((sum, part) => sum + part.length, 0);
    if ((written += size) > LIMIT) throw new RangeError('more than 16 MiB of output');
    streams[stream].push(Buffer.concat(parts));
    return store(total, Uint32Array.of(size));
  },
  fd_read: (stream, iovs, n, total) =>
    stream !== 0 ? EBADF : buffers(iovs, n, total) ? store(total, Uint32Array.of(0)) : EFAULT,
  clock_time_get: (id, precision, at) => store(at, BigUint64Array.of(1700000000000000000n)),
  proc_exit(code) { status = code >>> 0; throw EXIT; },
  args_sizes_get: (n, size) => store(n, Uint32Array.of(args.length)) || store(size, Uint32Array.of(argBytes.length)),
  args_get(table, start) {
    let at = start >>> 0;
    return store(at, argBytes) || store(table, Uint32Array.from(args, (arg) => (at += arg.length) - arg.length));
  },
  environ_sizes_get: (n, size) => store(n, Uint32Array.of(0)) || store(size, Uint32Array.of(0)),
  environ_get: () => 0,
};

const instance = new WebAssembly.Instance(module, { __proto__: null, wasi_snapshot_preview1: wasi });
try { instance.exports._start(); } catch (error) { if (error !== EXIT) trap = String(error); }
const [stdout, stderr] = [1, 2].map((stream) => Buffer.concat(streams[stream]).toString('hex'));
process.stdout.write(`${JSON.stringify({ exit: trap === null ? status : null, trap, stdout, stderr })}\n`);

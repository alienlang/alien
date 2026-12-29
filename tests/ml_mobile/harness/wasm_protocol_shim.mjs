// JSON requests, host callbacks and JS/Wasm effects; Alien owns scripted outcomes.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { StringDecoder } from 'node:string_decoder';
const [loader, ...paths] = process.argv.slice(2);
const api = createRequire(import.meta.url)(path.resolve(loader));
const files = paths.slice(3).map(p => fs.readFileSync(p));
let rt, pending = '';
const decoder = new StringDecoder('utf8');
const fds = new Map();
const view = () => rt._dv();
const u32 = p => view().getUint32(p, true);
const floatWords = f => Array.from(new Uint32Array(f.buffer, f.byteOffset, f.length));
function emit(value) {
  const data = Buffer.from(JSON.stringify(value) + '\n');
  for (let p = 0; p < data.length;) {
    p += fs.writeSync(1, data, p, data.length - p);
  }
}
const bytes = src => Array.isArray(src) ? Uint8Array.from(src) : files[src];
function line() {
  while (!pending.includes('\n')) {
    const b = Buffer.alloc(4096);
    const n = fs.readSync(0, b);
    if (!n && (pending || decoder.end())) throw new Error('truncated request');
    if (!n) return null;
    pending += decoder.write(b.subarray(0, n));
  }
  const p = pending.indexOf('\n');
  const result = pending.slice(0, p);
  pending = pending.slice(p + 1);
  return result;
}
function effect(name, ...args) {
  emit(['callback', name, args]);
  const [result, patches, state] = JSON.parse(line());
  for (const [p, data] of patches) rt._u8().set(data, p);
  if (state) Object.assign(args[0], state);
  return result;
}
const wasi_snapshot_preview1 = {
  fd_filestat_get: (fd, p) => effect('stat', fds.get(fd), p),
  fd_pread: (fd, ip, n, off, np) => !fds.has(fd) ? 8 :
    effect('pread', fds.get(fd), Array.from({ length: n },
      (_, i) => [u32(ip + 8 * i), u32(ip + 8 * i + 4)]), Number(off), np),
};
const host = {
  fd(fd, snapshot) { fds.set(fd, snapshot); },
  mock(...snapshot) {
    const ok = () => 0;
    const exports = { memory: new WebAssembly.Memory({ initial: 2 }), ampk_wasm_ctl_buf: ok,
      ampk_wasm_stage: () => 4096, ampk_prefill: ok, ampk_append: ok, ampk_sample: ok, ampk_reset: ok,
    };
    for (const name of ['ampk_logits', 'ampk_token_bytes']) {
      exports[name] = (...a) => effect(name, snapshot, ...a);
    }
    rt = new api.AmpkInstance({ exports }, 'wasm_simd128', 1 << 30);
  },
  u32, tier: api.detectWasmTier, ceiling: api.defaultCeilingBytes,
  extent: b => api.parseInitialMemoryBytes(b ? Uint8Array.from(b) : fs.readFileSync(paths[0])),
  async instantiate(mods, opts, wasi) {
    for (const key of Object.keys(mods)) mods[key] = fs.readFileSync(mods[key]);
    if (wasi) opts.imports = { wasi_snapshot_preview1 };
    rt = await api.instantiate(mods, opts);
    return [rt._ctl, rt._stage, rt.tier];
  },
  model(p) { rt._m = p; },
  store(p, v) { view().setUint32(p, v, true); },
  fill(p, n, v) { rt._u8().fill(v, p, p + n); },
  read: (p, n) => Array.from(new Uint8Array(rt._buf(), p, n)),
  words: (p, n) => Array.from({ length: n }, (_, i) => u32(p + i * 4)),
  stage(src, off, n) { rt._u8().set(bytes(src).subarray(off, off + n), rt._stage); },
  wasm: (name, ...args) => rt.e['ampk_' + name](...args),
  wasi: (name, ...args) => wasi_snapshot_preview1[name](...args),
  grow: n => rt.e.memory.grow(n),
  budget: (src, n, size, opts) => rt.budgetPrefix(bytes(src).subarray(0, n), size, opts),
  open: async (src, opts) => void await rt.open(bytes(src), opts),
  async reader(src, opts, size) {
    const data = bytes(src);
    const rd = { size: data.length, readAt: async (o, n) => data.subarray(o, o + n) };
    if (size !== undefined) rd.finalSize = async () => size;
    await rt.open(rd, opts);
  },
  logits: () => floatWords(rt.logits()),
  tokenize: (...args) => Array.from(rt.tokenize(...args)),
  audioEncode: n => rt.audioEncode(new Float32Array(n)),
  vadStep: n => rt.vadStep(new Float32Array(n)),
};
const revive = (_, v) => v === 'NaN' ? NaN : v === 'Infinity' ? Infinity :
  v?.i64 !== undefined ? BigInt(v.i64) : v;
for (let text; (text = line()) !== null;) {
  const [name, ...args] = JSON.parse(text, revive);
  try {
    const target = Object.hasOwn(host, name) ? host : rt;
    const value = await target[name](...args);
    emit([0, value]);
  } catch (e) {
    if (typeof e?.code !== 'number' || !e.code) throw e;
    emit([e.code, e.message]);
  }
}

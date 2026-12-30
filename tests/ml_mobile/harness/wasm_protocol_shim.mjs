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
const fds = new Map(), arr = Array.from;
const view = () => rt._dv();
const u32 = p => view().getUint32(p, true);
function emit(value) {
  const d = Buffer.from(JSON.stringify(value) + '\n');
  for (let p = 0; p < d.length;) p += fs.writeSync(1, d, p, d.length - p);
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
  const p = pending.indexOf('\n'), r = pending.slice(0, p);
  pending = pending.slice(p + 1);
  return r;
}
function effect(n, ...a) {
  emit(['callback', n, a]);
  const [r, patches, state] = JSON.parse(line());
  for (const [p, d] of patches) rt._u8().set(d, p);
  if (state) Object.assign(a[0], state);
  return r;
}
const wasi_snapshot_preview1 = {
  fd_filestat_get: (fd, p) => effect('stat', fds.get(fd), p),
  fd_pread: (fd, ip, n, off, np) => !fds.has(fd) ? 8 :
    effect('pread', fds.get(fd), arr({ length: n },
      (_, i) => [u32(ip + 8 * i), u32(ip + 8 * i + 4)]), Number(off), np),
};
const host = {
  fd(fd, s) { fds.set(fd, s); },
  mock(...s) {
    const ok = () => 0;
    const exports = { memory: new WebAssembly.Memory({ initial: 2 }), ampk_wasm_ctl_buf: ok,
      ampk_wasm_stage: () => 4096, ampk_prefill: ok, ampk_append: ok, ampk_sample: ok, ampk_reset: ok,
    };
    for (const n of ['ampk_logits', 'ampk_token_bytes']) exports[n] = (...a) => effect(n, s, ...a);
    rt = new api.AmpkInstance({ exports }, 'wasm_simd128', 1 << 30);
  },
  u32, tier: api.detectWasmTier, ceiling: api.defaultCeilingBytes,
  extent: b => api.parseInitialMemoryBytes(b ? Uint8Array.from(b) : fs.readFileSync(paths[0])),
  async instantiate(mods, opts, wasi) {
    for (const k in mods) mods[k] = fs.readFileSync(mods[k]);
    if (wasi) opts.imports = { wasi_snapshot_preview1 };
    rt = await api.instantiate(mods, opts);
    return [rt._ctl, rt._stage, rt.tier];
  },
  model(p) { rt._m = p; },
  store(p, v) { view().setUint32(p, v, true); },
  fill(p, n, v) { rt._u8().fill(v, p, p + n); },
  read: (p, n) => arr(new Uint8Array(rt._buf(), p, n)),
  words: (p, n) => arr({ length: n }, (_, i) => u32(p + i * 4)),
  stage(s, o, n) { rt._u8().set(bytes(s).subarray(o, o + n), rt._stage); },
  wasm: (n, ...a) => { const v = rt.e['ampk_' + n](...a); return typeof v == 'bigint' ? { i64: Number(v) } : v; },
  wasmTrap: (n, ...a) => { try { rt.e['ampk_' + n](...a); return 0; }
    catch (e) { return e instanceof WebAssembly.RuntimeError ? 1 : 2; } },
  wasi: (n, ...a) => wasi_snapshot_preview1[n](...a),
  grow: n => rt.e.memory.grow(n),
  budget: (src, n, size, opts) => rt.budgetPrefix(bytes(src).subarray(0, n), size, opts),
  open: async (src, opts) => void await rt.open(bytes(src), opts),
  async reader(src, opts, size) {
    const data = bytes(src);
    const rd = { size: data.length, readAt: async (o, n) => data.subarray(o, o + n) };
    if (size !== undefined) rd.finalSize = async () => size;
    await rt.open(rd, opts);
  },
  logits: () => { const f = rt.logits(); return arr(new Uint32Array(f.buffer, f.byteOffset, f.length)); },
  tokenize: (...a) => arr(rt.tokenize(...a)),
  audioEncode: n => rt.audioEncode(new Float32Array(n)),
  vadStep: n => rt.vadStep(new Float32Array(n)),
};
const revive = (_, v) => v === 'NaN' ? NaN : v === 'Infinity' ? Infinity :
  v?.i64 !== undefined ? BigInt(v.i64) : v;
for (let text; (text = line()) !== null;) {
  const [name, ...args] = JSON.parse(text, revive);
  try {
    const value = await (Object.hasOwn(host, name) ? host : rt)[name](...args);
    emit([0, value]);
  } catch (e) {
    if (typeof e?.code !== 'number' || !e.code) throw e;
    emit([e.code, e.message]);
  }
}

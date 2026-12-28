// One AmpkInstance per Alien driver. JSON lines carry calls and raw results.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { createInterface } from 'node:readline';

const [loader, ...paths] = process.argv.slice(2);
const api = createRequire(import.meta.url)(path.resolve(loader));
const [simd128, relaxed, wasi, ...files] = paths.map(p => fs.readFileSync(p));
let rt;
const view = () => rt._dv();
const u32 = p => view().getUint32(p, true);
const bytes = src => Array.isArray(src) ? Uint8Array.from(src) : files[src];

// WASI preview1 descriptors with scripted stat and short preads.
const fds = new Map();
const wasi_snapshot_preview1 = {
  fd_filestat_get(fd, p) {
    const f = fds.get(fd);
    if (!f) return 8;
    rt._u8().fill(0, p, p + 64);
    view().setUint8(p + 16, f.type);
    view().setBigUint64(p + 32, BigInt(f.size = f.sizes.shift() ?? f.size ?? f.data.length), true);
    return 0;
  },
  fd_pread(fd, ip, count, offset, np) {
    const f = fds.get(fd);
    if (!f) return 8;
    let n = 0;
    for (let i = 0; i < count; i++, ip += 8) {
      const off = Number(offset) + n;
      const part = f.data.subarray(off, off + Math.min(u32(ip + 4), f.chunk));
      if (part.length) rt._u8().set(part, u32(ip));
      n += part.length;
    }
    view().setUint32(np, n, true);
    return 0;
  },
};

// JS callbacks stand in for pointer-returning exports; Alien supplies the hostile pointer/length pairs.
function mock(lp, vocab, tp, len) {
  const memory = new WebAssembly.Memory({ initial: 2 });
  const ok = () => 0;
  const exports = {
    memory, ampk_wasm_ctl_buf: ok, ampk_wasm_stage: () => 4096,
    ampk_logits(_, p) {
      view().setUint32(p, vocab, true);
      return lp;
    },
    ampk_token_bytes(_, id, p, n) {
      view().setUint32(p, tp, true);
      view().setUint32(n, len, true);
      return id === 0 ? 0 : 1;
    },
    ampk_prefill: ok, ampk_append: ok, ampk_sample: ok, ampk_reset: ok,
  };
  rt = new api.AmpkInstance({ exports }, 'wasm_simd128', 1 << 30);
}

const host = {
  mock, u32, tier: api.detectWasmTier, ceiling: api.defaultCeilingBytes,
  extent: b => api.parseInitialMemoryBytes(b ? Uint8Array.from(b) : simd128),
  sizes: () => files.map(f => f.length),
  async instantiate(kind, opts) {
    const mods = { wasi: { simd128: wasi }, both: { simd128, relaxed }, simd: { simd128 } }[kind] ??
      { simd128: fs.readFileSync(kind) };
    if (kind === 'wasi') opts.imports = { wasi_snapshot_preview1 };
    rt = await api.instantiate(mods, opts);
    return [rt._ctl, rt._stage, rt.tier];
  },
  fd(fd, src, sizes, chunk = Infinity, type = 4) { fds.set(fd, { data: bytes(src), sizes, chunk, type }); },
  model(p) { rt._m = p; },
  store(p, v) { view().setUint32(p, v, true); },
  fill(p, n, v) { rt._u8().fill(v, p, p + n); },
  read: (p, n) => Array.from(new Uint8Array(rt._buf(), p, n)),
  words: (p, n) => Array.from({ length: n }, (_, i) => u32(p + i * 4)),
  stage(src, off, n) { rt._u8().set(bytes(src).subarray(off, off + n), rt._stage); },
  wasm: (name, ...args) => rt.e['ampk_' + name](...args),
  grow: n => rt.e.memory.grow(n),
  budget: (src, n, size, opts) => rt.budgetPrefix(bytes(src).subarray(0, n), size, opts),
  async open(src, opts, flip) {
    if (flip === undefined) return void await rt.open(bytes(src), opts);
    const copy = Buffer.from(bytes(src));
    copy[flip] ^= 255;
    await rt.open(copy, opts);
  },
  async reader(src, opts, size) {
    const data = bytes(src);
    const rd = { size: data.length, readAt: async (o, n) => data.subarray(o, o + n) };
    if (size !== undefined) rd.finalSize = async () => size;
    await rt.open(rd, opts);
  },
  logits() {
    const f = rt.logits();
    return Array.from(new Uint32Array(f.buffer, f.byteOffset, f.length));
  },
  tokenize: (...args) => Array.from(rt.tokenize(...args)),
  tokenBytes: id => rt.tokenBytes(id).length,
  audioEncode: n => rt.audioEncode(new Float32Array(n)),
  vadStep: n => rt.vadStep(new Float32Array(n)),
};

// Preserve JS-only numeric types (including Wasm i64) across the JSON pipe.
const revive = (_, v) => v === 'NaN' ? NaN : v === 'Infinity' ? Infinity : v?.i64 !== undefined ? BigInt(v.i64) : v;
for await (const line of createInterface({ input: process.stdin })) {
  const [name, ...args] = JSON.parse(line, revive);
  try {
    const target = Object.hasOwn(host, name) ? host : rt;
    const value = await target[name](...args);
    console.log(JSON.stringify([0, value]));
  } catch (e) {
    if (typeof e?.code !== 'number' || !e.code) throw e;
    console.log(JSON.stringify([e.code, e.message]));
  }
}

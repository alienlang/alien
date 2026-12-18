// Live Wasm32 benchmark & 1-page MCU footprint auditor for bench/embedded/run.aln.
// Usage: node bench/embedded/bench_wasm.mjs <work_dir>
import fs from "node:fs";
import zlib from "node:zlib";

const W = process.argv[2];
if (!W) throw new Error("usage: node bench_wasm.mjs <work_dir>");

function inspectWasm(path) {
  const buf = fs.readFileSync(path);
  const mod = new WebAssembly.Module(buf);
  const inst = new WebAssembly.Instance(mod);
  const imports = WebAssembly.Module.imports(mod).length;
  const pages = inst.exports.memory ? inst.exports.memory.buffer.byteLength / 65536 : 0;
  let hasTag = 0;
  let memCount = 0;
  let memMin = -1;
  let memMax = -1;
  let i = 8;
  const uleb = () => { let r = 0, s = 0; while (true) { const b = buf[i++]; r |= (b & 127) << s; if (!(b & 128)) return r; s += 7; } };
  while (i < buf.length) {
    const id = buf[i++];
    const sz = uleb();
    const end = i + sz;
    if (id === 5) {
      memCount = uleb();
      if (memCount > 0) {
        const flags = buf[i++];
        memMin = uleb();
        if (flags & 1) memMax = uleb();
      }
    } else if (id === 13) {
      hasTag = 1;
    }
    i = end;
  }
  return {
    exports: inst.exports,
    raw_bytes: buf.length,
    gz9_bytes: zlib.gzipSync(buf, { level: 9 }).length,
    pages,
    mem_count: memCount,
    min_pages: memMin,
    max_pages: memMax,
    imports,
    eh_tag: hasTag,
  };
}

const emb = {
  dsp_signal: inspectWasm(`${W}/alien_emb_dsp_signal.wasm`),
  interlock_fsm: inspectWasm(`${W}/alien_emb_interlock_fsm.wasm`),
  crc8_frame: inspectWasm(`${W}/alien_emb_crc8_frame.wasm`),
  power_budget: inspectWasm(`${W}/alien_emb_power_budget.wasm`),
};
const fast = {
  dsp_signal: inspectWasm(`${W}/alien_fast_dsp_signal.wasm`),
  interlock_fsm: inspectWasm(`${W}/alien_fast_interlock_fsm.wasm`),
  crc8_frame: inspectWasm(`${W}/alien_fast_crc8_frame.wasm`),
  power_budget: inspectWasm(`${W}/alien_fast_power_budget.wasm`),
};
const cO3 = inspectWasm(`${W}/c_kernels_O3.wasm`);
const cOz = inspectWasm(`${W}/c_kernels_Oz.wasm`);

for (const [k, m] of Object.entries(emb)) {
  if (m.pages !== 1 || m.imports !== 0 || m.eh_tag !== 0) {
    throw new Error(`MCU constraint failed on ${k}: pages=${m.pages} imports=${m.imports} eh_tag=${m.eh_tag}`);
  }
}

const ROUNDS = 7;
function stats(arr) {
  const s = [...arr].sort((a, b) => a - b);
  const mean = arr.reduce((a, b) => a + b, 0) / arr.length;
  const std = Math.sqrt(arr.reduce((a, b) => a + (b - mean) ** 2, 0) / arr.length);
  return { med: s[Math.floor(s.length / 2)], cv: mean > 0 ? std / mean : 0 };
}

function benchOne(id, ops, fFast, fEmb, fO3, fOz) {
  const fns = [fFast, fEmb, fO3, fOz];
  const r0 = fns.map((f) => f());
  if (r0[0] !== r0[1] || r0[0] !== r0[2] || r0[0] !== r0[3]) {
    throw new Error(`WASM PARITY MISMATCH ${id}: ${r0.join(" vs ")}`);
  }
  const ts = [[], [], [], []];
  for (let rep = 0; rep < ROUNDS; ++rep) {
    for (let k = 0; k < 4; ++k) {
      const idx = (rep + k) % 4;
      const t0 = performance.now();
      const rv = fns[idx]();
      const t1 = performance.now();
      if (rv !== r0[0]) throw new Error(`WASM DRIFT ${id}`);
      ts[idx].push(t1 - t0);
    }
  }
  const sFast = stats(ts[0]);
  const sEmb = stats(ts[1]);
  const sO3 = stats(ts[2]);
  const sOz = stats(ts[3]);
  return {
    id,
    ops,
    checksum: r0[0].toString(),
    alien_o2_ms: Number(sFast.med.toFixed(3)),
    alien_emb1p_ms: Number(sEmb.med.toFixed(3)),
    clang_o3_ms: Number(sO3.med.toFixed(3)),
    clang_oz_ms: Number(sOz.med.toFixed(3)),
    alien_o2_cv: Number(sFast.cv.toFixed(4)),
    clang_o3_cv: Number(sO3.cv.toFixed(4)),
    vs_clang_o3: Number((sO3.med / sFast.med).toFixed(3)),
    vs_clang_oz: Number((sOz.med / sFast.med).toFixed(3)),
  };
}

const benchmarks = [
  benchOne(
    "wasm_dsp_ring_fold",
    "400 x 50k ring fold",
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = fast.dsp_signal.exports.dsp_ring_fold(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = emb.dsp_signal.exports.dsp_ring_fold(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = cO3.exports.c_dsp_ring_fold(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = cOz.exports.c_dsp_ring_fold(s, 50000n); return s; }
  ),
  benchOne(
    "wasm_crc8_pack_verify",
    "500k pack+verify pairs",
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = fast.crc8_frame.exports.frame_pack_hdr(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += fast.crc8_frame.exports.frame_verify_hdr(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = emb.crc8_frame.exports.frame_pack_hdr(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += emb.crc8_frame.exports.frame_verify_hdr(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = cO3.exports.c_frame_pack_hdr(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += cO3.exports.c_frame_verify_hdr(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = cOz.exports.c_frame_pack_hdr(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += cOz.exports.c_frame_verify_hdr(h); } return a; }
  ),
  benchOne(
    "wasm_interlock_step",
    "2M FSM transitions",
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = fast.interlock_fsm.exports.interlock_step(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = emb.interlock_fsm.exports.interlock_step(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = cO3.exports.c_interlock_step(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = cOz.exports.c_interlock_step(st, BigInt(i & 7)); a += st; } return a; }
  ),
  benchOne(
    "wasm_power_duty_admit",
    "1M duty+admit pairs",
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = fast.power_budget.exports.power_duty_limit(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += fast.power_budget.exports.power_budget_admit(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = emb.power_budget.exports.power_duty_limit(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += emb.power_budget.exports.power_budget_admit(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = cO3.exports.c_power_duty_limit(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += cO3.exports.c_power_budget_admit(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = cOz.exports.c_power_duty_limit(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += cOz.exports.c_power_budget_admit(BigInt(i & 511), l, 1000n); } return a; }
  ),
];

const cPerModO3 = {
  dsp_signal: inspectWasm(`${W}/c_dsp_signal_O3.wasm`),
  interlock_fsm: inspectWasm(`${W}/c_interlock_fsm_O3.wasm`),
  crc8_frame: inspectWasm(`${W}/c_crc8_frame_O3.wasm`),
  power_budget: inspectWasm(`${W}/c_power_budget_O3.wasm`),
};
const cPerModOz = {
  dsp_signal: inspectWasm(`${W}/c_dsp_signal_Oz.wasm`),
  interlock_fsm: inspectWasm(`${W}/c_interlock_fsm_Oz.wasm`),
  crc8_frame: inspectWasm(`${W}/c_crc8_frame_Oz.wasm`),
  power_budget: inspectWasm(`${W}/c_power_budget_Oz.wasm`),
};

const modules = Object.entries(emb).map(([name, m]) => {
  if (m.mem_count !== 1 || m.pages !== 1 || m.min_pages !== 1 || m.max_pages !== 1) {
    throw new Error(`${name}: expected fixed 1-page memory (min=1,max=1), got count=${m.mem_count} init=${m.pages} min=${m.min_pages} max=${m.max_pages}`);
  }
  let grew = false;
  try { m.exports.memory.grow(1); grew = true; } catch (_) {}
  if (grew) throw new Error(`${name}: memory.grow(1) succeeded on 1-page MCU build`);
  return {
    name,
    raw_bytes: m.raw_bytes,
    gz9_bytes: m.gz9_bytes,
    clang_o3_raw_bytes: cPerModO3[name].raw_bytes,
    clang_o3_gz9_bytes: cPerModO3[name].gz9_bytes,
    clang_oz_raw_bytes: cPerModOz[name].raw_bytes,
    clang_oz_gz9_bytes: cPerModOz[name].gz9_bytes,
    pages: m.max_pages,
    ram_kib: m.max_pages * 64,
    imports: m.imports,
    eh_tag: m.eh_tag,
  };
});

console.log(JSON.stringify({
  engine: `Node.js ${process.version}`,
  clang_o3_wasm_bytes: cO3.raw_bytes,
  clang_o3_wasm_gz9: cO3.gz9_bytes,
  clang_oz_wasm_bytes: cOz.raw_bytes,
  clang_oz_wasm_gz9: cOz.gz9_bytes,
  modules,
  benchmarks,
}, null, 2));

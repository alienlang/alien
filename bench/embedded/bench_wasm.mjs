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

function benchOne(id, ops, fFast, fEmb, fO3, fOz, ceilingSpec = null) {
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
  const alienO2Ms = Number(sFast.med.toFixed(3));
  const alienEmbMs = Number(sEmb.med.toFixed(3));
  const clangO3Ms = Number(sO3.med.toFixed(3));
  const clangOzMs = Number(sOz.med.toFixed(3));
  const bestC = Math.min(clangO3Ms, clangOzMs);
  const row = {
    id,
    ops,
    checksum: r0[0].toString(),
    alien_o2_ms: alienO2Ms,
    alien_emb1p_ms: alienEmbMs,
    clang_o3_ms: clangO3Ms,
    clang_oz_ms: clangOzMs,
    alien_o2_cv: Number(sFast.cv.toFixed(4)),
    clang_o3_cv: Number(sO3.cv.toFixed(4)),
    vs_clang_o3: Number((clangO3Ms / alienO2Ms).toFixed(3)),
    vs_clang_oz: Number((clangOzMs / alienO2Ms).toFixed(3)),
  };
  // Classify using the exact serialized medians so producer and gen_charts.aln never disagree on rounding boundaries.
  if (ceilingSpec && alienO2Ms >= bestC && alienO2Ms <= bestC * ceilingSpec.maxRatio) {
    const deltaNs = ((alienO2Ms - bestC) * 1e6) / ceilingSpec.iters;
    row.ceiling_reason = `${ceilingSpec.label} (measured +${deltaNs.toFixed(2)} ns/pair)`;
  }
  return row;
}

const fDsp = fast.dsp_signal.exports.dsp_ring_fold;
const eDsp = emb.dsp_signal.exports.dsp_ring_fold;
const c3Dsp = cO3.exports.c_dsp_ring_fold;
const czDsp = cOz.exports.c_dsp_ring_fold;

const fCrcP = fast.crc8_frame.exports.frame_pack_hdr;
const fCrcV = fast.crc8_frame.exports.frame_verify_hdr;
const eCrcP = emb.crc8_frame.exports.frame_pack_hdr;
const eCrcV = emb.crc8_frame.exports.frame_verify_hdr;
const c3CrcP = cO3.exports.c_frame_pack_hdr;
const c3CrcV = cO3.exports.c_frame_verify_hdr;
const czCrcP = cOz.exports.c_frame_pack_hdr;
const czCrcV = cOz.exports.c_frame_verify_hdr;

const fIl = fast.interlock_fsm.exports.interlock_step;
const eIl = emb.interlock_fsm.exports.interlock_step;
const c3Il = cO3.exports.c_interlock_step;
const czIl = cOz.exports.c_interlock_step;

const fPwD = fast.power_budget.exports.power_duty_limit;
const fPwA = fast.power_budget.exports.power_budget_admit;
const ePwD = emb.power_budget.exports.power_duty_limit;
const ePwA = emb.power_budget.exports.power_budget_admit;
const c3PwD = cO3.exports.c_power_duty_limit;
const c3PwA = cO3.exports.c_power_budget_admit;
const czPwD = cOz.exports.c_power_duty_limit;
const czPwA = cOz.exports.c_power_budget_admit;

const benchmarks = [
  benchOne(
    "wasm_dsp_ring_fold",
    "400 x 50k ring fold",
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = fDsp(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = eDsp(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = c3Dsp(s, 50000n); return s; },
    () => { let s = 1n; for (let i = 0; i < 400; ++i) s = czDsp(s, 50000n); return s; }
  ),
  benchOne(
    "wasm_crc8_pack_verify",
    "500k pack+verify pairs",
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = fCrcP(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += fCrcV(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = eCrcP(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += eCrcV(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = c3CrcP(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += c3CrcV(h); } return a; },
    () => { let a = 0n; for (let i = 0; i < 500000; ++i) { const h = czCrcP(BigInt(i & 7), BigInt(i & 255), BigInt((i * 3) & 255)); a += czCrcV(h); } return a; }
  ),
  benchOne(
    "wasm_interlock_step",
    "2M FSM transitions",
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = fIl(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = eIl(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = c3Il(st, BigInt(i & 7)); a += st; } return a; },
    () => { let st = 0n, a = 0n; for (let i = 0; i < 2000000; ++i) { st = czIl(st, BigInt(i & 7)); a += st; } return a; }
  ),
  benchOne(
    "wasm_power_duty_admit",
    "1M duty+admit pairs",
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = fPwD(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += fPwA(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = ePwD(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += ePwA(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = c3PwD(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += c3PwA(BigInt(i & 511), l, 1000n); } return a; },
    () => { let a = 0n; for (let i = 0; i < 1000000; ++i) { const l = czPwD(BigInt(40 + (i & 63)), BigInt(100 + (i & 2047))); a += czPwA(BigInt(i & 511), l, 1000n); } return a; },
    {
      maxRatio: 1.08,
      iters: 1000000,
      label: "2x Wasm boundary calls with 5x 61-bit fixnum range checks + alien_last_error() ABI guard (absent in unsafe C)",
    }
  ),
];

const aPerKern = {
  dsp_signal: inspectWasm(`${W}/alien_kern_dsp_signal.wasm`),
  interlock_fsm: inspectWasm(`${W}/alien_kern_interlock_fsm.wasm`),
  crc8_frame: inspectWasm(`${W}/alien_kern_crc8_frame.wasm`),
  power_budget: inspectWasm(`${W}/alien_kern_power_budget.wasm`),
};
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
const cFullKitO3 = {
  dsp_signal: inspectWasm(`${W}/cfk_dsp_signal_O3.wasm`),
  interlock_fsm: inspectWasm(`${W}/cfk_interlock_fsm_O3.wasm`),
  crc8_frame: inspectWasm(`${W}/cfk_crc8_frame_O3.wasm`),
  power_budget: inspectWasm(`${W}/cfk_power_budget_O3.wasm`),
};
const cFullKitOz = {
  dsp_signal: inspectWasm(`${W}/cfk_dsp_signal_Oz.wasm`),
  interlock_fsm: inspectWasm(`${W}/cfk_interlock_fsm_Oz.wasm`),
  crc8_frame: inspectWasm(`${W}/cfk_crc8_frame_Oz.wasm`),
  power_budget: inspectWasm(`${W}/cfk_power_budget_Oz.wasm`),
};

// Verify bit-exact parity across ALL 14 full-kit functions (both Clang -O3 and -Oz) and all 4 per-kernel Alien modules.
function assertEq(tag, got, want) {
  if (got !== want) throw new Error(`PARITY MISMATCH ${tag}: got=${got} want=${want}`);
}
for (const [optName, cKit] of [["O3", cFullKitO3], ["Oz", cFullKitOz]]) {
  for (const [p, c] of [[100n, 200n], [-500n, 300n], [0n, 0n], [1000000n, -1000000n]]) {
    assertEq(`dsp_ema_step/${optName}`, emb.dsp_signal.exports.dsp_ema_step(p, c), cKit.dsp_signal.exports.c_dsp_ema_step(p, c));
  }
  for (const [s, n] of [[1n, 64n], [0n, 0n], [12345n, 200n]]) {
    assertEq(`dsp_ring_fold/${optName}`, emb.dsp_signal.exports.dsp_ring_fold(s, n), cKit.dsp_signal.exports.c_dsp_ring_fold(s, n));
  }
  for (const [v, lo, hi] of [[-5n, 0n, 1023n], [500n, 0n, 1023n], [2000n, 0n, 1023n], [-100n, -50n, -10n]]) {
    assertEq(`dsp_clamp/${optName}`, emb.dsp_signal.exports.dsp_clamp(v, lo, hi), cKit.dsp_signal.exports.c_dsp_clamp(v, lo, hi));
  }
  for (let st = 0n; st < 32n; ++st) {
    assertEq(`interlock_is_safe/${optName}/${st}`, emb.interlock_fsm.exports.interlock_is_safe(st), cKit.interlock_fsm.exports.c_interlock_is_safe(st));
    assertEq(`interlock_pack/${optName}/${st}`, emb.interlock_fsm.exports.interlock_pack(st & 1n, (st >> 1n) & 1n, (st >> 2n) & 1n, (st >> 3n) & 1n, (st >> 4n) & 1n), cKit.interlock_fsm.exports.c_interlock_pack(st & 1n, (st >> 1n) & 1n, (st >> 2n) & 1n, (st >> 3n) & 1n, (st >> 4n) & 1n));
    for (let a = 0n; a <= 9n; ++a) {
      assertEq(`interlock_step/${optName}/${st}/${a}`, emb.interlock_fsm.exports.interlock_step(st, a), cKit.interlock_fsm.exports.c_interlock_step(st, a));
    }
  }
  assertEq(`interlock_sweep_two/${optName}`, emb.interlock_fsm.exports.interlock_sweep_two(), cKit.interlock_fsm.exports.c_interlock_sweep_two());
  for (const [c0, b] of [[0n, 0x5an], [0xffn, 0x00n], [0x31n, 0xa7n]]) {
    assertEq(`crc8_byte/${optName}`, emb.crc8_frame.exports.crc8_byte(c0, b), cKit.crc8_frame.exports.c_crc8_byte(c0, b));
  }
  for (const [t, s, l] of [[1n, 2n, 3n], [255n, 128n, 64n], [0n, 0n, 0n]]) {
    const ah = emb.crc8_frame.exports.frame_pack_hdr(t, s, l);
    const ch = cKit.crc8_frame.exports.c_frame_pack_hdr(t, s, l);
    assertEq(`frame_pack_hdr/${optName}`, ah, ch);
    assertEq(`frame_verify_hdr/ok/${optName}`, emb.crc8_frame.exports.frame_verify_hdr(ah), cKit.crc8_frame.exports.c_frame_verify_hdr(ch));
    assertEq(`frame_verify_hdr/bad/${optName}`, emb.crc8_frame.exports.frame_verify_hdr(ah ^ 1n), cKit.crc8_frame.exports.c_frame_verify_hdr(ch ^ 1n));
  }
  for (const [hw, m, sq] of [[100n, 5n, 99n], [100n, 5n, 100n], [100n, 5n, 101n], [100n, 5n, 68n], [-1n, 0n, 0n]]) {
    assertEq(`replay_window_accept/${optName}`, emb.crc8_frame.exports.replay_window_accept(hw, m, sq), cKit.crc8_frame.exports.c_replay_window_accept(hw, m, sq));
  }
  for (const [p, c] of [[500n, 900n], [-10n, 20000n], [0n, 10000n]]) {
    assertEq(`power_ewma_step/${optName}`, emb.power_budget.exports.power_ewma_step(p, c), cKit.power_budget.exports.c_power_ewma_step(p, c));
  }
  for (const [tc, pm] of [[40n, 800n], [70n, 2000n], [85n, 500n], [50n, 3000n]]) {
    assertEq(`power_duty_limit/${optName}`, emb.power_budget.exports.power_duty_limit(tc, pm), cKit.power_budget.exports.c_power_duty_limit(tc, pm));
  }
  for (const [u, r, c] of [[100n, 200n, 1000n], [900n, 200n, 1000n], [-1n, 0n, 1000n], [1000n, 0n, 1000n]]) {
    assertEq(`power_budget_admit/${optName}`, emb.power_budget.exports.power_budget_admit(u, r, c), cKit.power_budget.exports.c_power_budget_admit(u, r, c));
  }
}
// Execute and verify each per-kernel Alien export independently against full-kit (including rejection cases).
for (const [s, n] of [[1n, 64n], [0n, 1n], [123n, 50n]]) {
  assertEq("kern/dsp", aPerKern.dsp_signal.exports.dsp_ring_fold(s, n), emb.dsp_signal.exports.dsp_ring_fold(s, n));
}
for (const [st, act] of [[0n, 1n], [5n, 3n], [2n, 4n], [7n, 6n]]) {
  assertEq("kern/fsm", aPerKern.interlock_fsm.exports.interlock_step(st, act), emb.interlock_fsm.exports.interlock_step(st, act));
}
for (const [ty, seq, pay] of [[3n, 7n, 19n], [0n, 0n, 0n], [7n, 255n, 255n]]) {
  const kh = aPerKern.crc8_frame.exports.frame_pack_hdr(ty, seq, pay);
  const fh = emb.crc8_frame.exports.frame_pack_hdr(ty, seq, pay);
  assertEq("kern/crc/pack", kh, fh);
  assertEq("kern/crc/verify-ok", aPerKern.crc8_frame.exports.frame_verify_hdr(kh), 1n);
  assertEq("kern/crc/verify-flip", aPerKern.crc8_frame.exports.frame_verify_hdr(kh ^ 1n), 0n);
}
assertEq("kern/crc/verify-bogus", aPerKern.crc8_frame.exports.frame_verify_hdr(1n), 0n);
for (const [tc, pm] of [[40n, 800n], [70n, 2000n], [85n, 500n], [50n, 3000n]]) {
  assertEq("kern/pwr/duty", aPerKern.power_budget.exports.power_duty_limit(tc, pm), emb.power_budget.exports.power_duty_limit(tc, pm));
}
for (const [u, r, c] of [[100n, 200n, 1000n], [900n, 200n, 1000n], [-1n, 0n, 1000n], [1000n, 0n, 1000n]]) {
  assertEq("kern/pwr/admit", aPerKern.power_budget.exports.power_budget_admit(u, r, c), emb.power_budget.exports.power_budget_admit(u, r, c));
}

function assertFixed1Page(label, mod) {
  if (mod.mem_count !== 1 || mod.pages !== 1 || mod.min_pages !== 1 || mod.max_pages !== 1) {
    throw new Error(`${label}: expected fixed 1-page memory (min=1,max=1), got count=${mod.mem_count} init=${mod.pages} min=${mod.min_pages} max=${mod.max_pages}`);
  }
  let grew = false;
  try { mod.exports.memory.grow(1); grew = true; } catch (_) {}
  if (grew) throw new Error(`${label}: memory.grow(1) succeeded on 1-page MCU build`);
}

const modules = Object.entries(emb).map(([name, m]) => {
  assertFixed1Page(`alien-fullkit/${name}`, m);
  const ak = aPerKern[name];
  if (ak.imports !== 0 || ak.eh_tag !== 0) {
    throw new Error(`${name}: per-kernel Alien MCU constraint failed`);
  }
  assertFixed1Page(`alien-kernel/${name}`, ak);
  const cf3 = cFullKitO3[name];
  const cfz = cFullKitOz[name];
  const ck3 = cPerModO3[name];
  const ckz = cPerModOz[name];
  assertFixed1Page(`clang-fullkit-O3/${name}`, cf3);
  assertFixed1Page(`clang-fullkit-Oz/${name}`, cfz);
  assertFixed1Page(`clang-kernel-O3/${name}`, ck3);
  assertFixed1Page(`clang-kernel-Oz/${name}`, ckz);
  return {
    name,
    raw_bytes: m.raw_bytes,
    gz9_bytes: m.gz9_bytes,
    alien_kernel_raw_bytes: ak.raw_bytes,
    alien_kernel_gz9_bytes: ak.gz9_bytes,
    clang_fullkit_o3_raw_bytes: cf3.raw_bytes,
    clang_fullkit_o3_gz9_bytes: cf3.gz9_bytes,
    clang_fullkit_oz_raw_bytes: cfz.raw_bytes,
    clang_fullkit_oz_gz9_bytes: cfz.gz9_bytes,
    clang_o3_raw_bytes: ck3.raw_bytes,
    clang_o3_gz9_bytes: ck3.gz9_bytes,
    clang_oz_raw_bytes: ckz.raw_bytes,
    clang_oz_gz9_bytes: ckz.gz9_bytes,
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

// Razor-thin Node/Bun WebAssembly instantiation and micro-timing runner for Wave 7 Q8_0 kernels
// (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
// Binary SIMD128/bloat audits and Q8_0 reference oracle vectors are produced in pure Alien by
// tests/ml_mobile/w7_wasm_audit.aln (lib/wasm_bin.aln + lib/ml_mobile/ref_numerics.aln).
//
// Usage: node|bun tests/ml_mobile/w7_wasm_test.mjs <alien_w7.wasm> <c11_w7.wasm|"-">
//                                                  <dq8_vectors.txt> <w7_wasm_extra.txt> <w7_wasm_bench.bin>
'use strict';

import fs from 'node:fs';

const f32Buf = new ArrayBuffer(4), f32View = new Float32Array(f32Buf), u32View = new Uint32Array(f32Buf);
const f32Bits = x => { f32View[0] = Math.fround(x); return u32View[0] >>> 0; };
const bitsToF32 = u => { u32View[0] = u >>> 0; return f32View[0]; };
const isF32NaN = x => { const u = f32Bits(x); return ((u & 0x7f800000) === 0x7f800000) && ((u & 0x007fffff) !== 0); };
const put = (e, p, b) => new Uint8Array(e.memory.buffer, p, b.length).set(b);
const hrNs = () => process.hrtime.bigint();
const parseDec = s => { if (!/^\d+$/.test(s)) throw new Error(`malformed decimal integer: ${s}`); return Number(s); };
const parseHex32 = s => { if (!/^[0-9a-fA-F]{8}$/.test(s)) throw new Error(`malformed 8-digit hex u32: ${s}`); return parseInt(s, 16) >>> 0; };
function hexToBytes(hex, expectLen) {
  if (hex.length !== expectLen * 2 || !/^[0-9a-fA-F]*$/.test(hex)) throw new Error(`bad hex payload len=${hex.length} want=${expectLen * 2}`);
  const out = new Uint8Array(expectLen);
  for (let i = 0; i < expectLen; i++) out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  return out;
}
const reportBench = (name, ns, iters) => console.log(`[BENCH] ${name}=${Number(ns / BigInt(iters))} ns/op (total=${ns} ns, iters=${iters})`);

const [alienPath, c11Path, vecPath, extraPath, benchBinPath] = process.argv.slice(2);
if (!alienPath || !c11Path || !vecPath || !extraPath || !benchBinPath) {
  console.error('usage: w7_wasm_test.mjs <alien.wasm> <c11.wasm|-> <dq8_vectors.txt> <w7_wasm_extra.txt> <bench.bin>');
  process.exit(2);
}

const alienMod = new WebAssembly.Module(fs.readFileSync(alienPath));
if (WebAssembly.Module.imports(alienMod).length !== 0) {
  console.error('[FAIL] alien_w7.wasm must have 0 imports');
  process.exit(1);
}
const ae = new WebAssembly.Instance(alienMod, {}).exports;
if (ae.alien_lib_init && ae.alien_lib_init() !== 0) {
  console.error('[FAIL] alien_lib_init failed in wasm32');
  process.exit(1);
}

let c11e = null, c11WPtr = 0, c11APtr = 0, c11Checks = 0;
if (c11Path !== '-') {
  const c11Mod = new WebAssembly.Module(fs.readFileSync(c11Path));
  if (WebAssembly.Module.imports(c11Mod).length !== 0) {
    console.error('[FAIL] c11 wasm32 module must have 0 imports');
    process.exit(1);
  }
  c11e = new WebAssembly.Instance(c11Mod, {}).exports;
  if (typeof c11e.ampk_dot_q8_0_a8_32_wasm !== 'function') {
    console.error('[FAIL] c11 wasm32 module missing ampk_dot_q8_0_a8_32_wasm export');
    process.exit(1);
  }
  const curPages = c11e.memory.buffer.byteLength >>> 16;
  c11e.memory.grow(8);
  c11WPtr = curPages << 16;
  c11APtr = c11WPtr + 64 * 64 * 34 + 64;
}

const MAX_NB_GUARD = Number(ae.alien_q8_0_max_nb_i32());
const wPtr = ae.alien_wasm_alloc(Math.max(64 * 64 * 34, MAX_NB_GUARD * 34));
const aPtr = ae.alien_wasm_alloc(Math.max(128 * 36, MAX_NB_GUARD * 36));
const outPtr = ae.alien_wasm_alloc(64 * 4);
if (wPtr === 0 || aPtr === 0 || outPtr === 0) {
  console.error('[FAIL] alien_wasm_alloc returned 0');
  process.exit(1);
}

let checks = 0, fails = 0;

function checkRow(label, w, a, nb, wantBits) {
  put(ae, wPtr, w); put(ae, aPtr, a);
  if (c11e) {
    put(c11e, c11WPtr, w); put(c11e, c11APtr, a);
    const c11Bits = f32Bits(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, nb));
    checks++; c11Checks++;
    if (c11Bits !== wantBits) {
      console.error(`[FAIL] ${label} c11 vs expected: got=0x${c11Bits.toString(16)} want=0x${wantBits.toString(16)}`);
      fails++;
    }
  }
  const res = [
    ['copy', f32Bits(ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(nb)))],
    ['nocopy', f32Bits(ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(nb)))],
    ['i32_simd', f32Bits(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb)))],
  ];
  checks += 3;
  for (const [nm, got] of res) {
    if (got !== wantBits) {
      console.error(`[FAIL] ${label} (${nm}): got=0x${got.toString(16)} want=0x${wantBits.toString(16)}`);
      fails++;
    }
  }
}

function checkNan(label, w, a, nb) {
  put(ae, wPtr, w); put(ae, aPtr, a);
  if (c11e) {
    put(c11e, c11WPtr, w); put(c11e, c11APtr, a);
    checks++; c11Checks++;
    if (!isF32NaN(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, nb))) {
      console.error(`[FAIL] ${label} c11 expected NaN`); fails++;
    }
  }
  checks += 3;
  if (!isF32NaN(ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(nb))) ||
      !isF32NaN(ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(nb))) ||
      !isF32NaN(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb)))) {
    console.error(`[FAIL] ${label} alien expected NaN`); fails++;
  }
}

function checkGemv(label, w, a, m, nb, wantBits) {
  put(ae, wPtr, w); put(ae, aPtr, a);
  for (const [nm, fn] of [['gemv', ae.alien_q8_0_gemv], ['gemv_nocopy', ae.alien_q8_0_gemv_nocopy]]) {
    const rc = fn(wPtr, aPtr, BigInt(m), BigInt(nb), outPtr);
    if (rc !== 0n) { console.error(`[FAIL] ${label} (${nm}): rc=${rc}`); fails++; continue; }
    const dv = new DataView(ae.memory.buffer, outPtr, m * 4);
    for (let r = 0; r < m; r++) {
      checks++;
      const got = dv.getUint32(r * 4, true);
      if (got !== wantBits[r]) {
        console.error(`[FAIL] ${label} (${nm}) row ${r}: got=0x${got.toString(16)} want=0x${wantBits[r].toString(16)}`);
        fails++; break;
      }
    }
  }
}

// 1. Canonical DQ8 vector file from test_kernels_bitexact.aln.
let canonRecs = 0;
{
  const lines = fs.readFileSync(vecPath, 'utf8').trim().split(/\r?\n/);
  const hdr = lines[0].trim().split(/\s+/);
  const wantCnt = hdr[0] === 'COUNT' && hdr.length === 2 ? parseDec(hdr[1]) : 0;
  if (wantCnt === 0 || lines.length - 1 !== wantCnt) {
    console.error(`[FAIL] malformed canonical DQ8 file: header=${hdr.join(' ')} lines=${lines.length - 1}`);
    process.exit(1);
  }
  for (let i = 1; i < lines.length; i++) {
    const p = lines[i].trim().split(/\s+/);
    if (p[0] !== 'DQ8' || p.length !== 5) { console.error(`[FAIL] bad DQ8 line ${i + 1}`); process.exit(1); }
    const nb = parseDec(p[1]);
    const w = hexToBytes(p[2], nb * 34), a = hexToBytes(p[3], nb * 36);
    const want = parseHex32(p[4]);
    checkRow(`canon_dq8_${i}`, w, a, nb, want);
    checkGemv(`canon_dq8_gemv_${i}`, w, a, 1, nb, [want]);
    canonRecs++;
  }
}

// 2. Pure-Alien generated edge, NaN, guard, sweep, GEMV, and benchmark records from w7_wasm_audit.aln.
const WANT_MAX_NB_GUARD = 480;
const wantRows = new Map([
  ['edge_zero_nb1', 1], ['edge_zero_nb2', 2], ['edge_zero_nb3', 3],
  ['edge_sat_neg128_pos127_maxf16', 1], ['edge_sat_neg128_neg128_negmaxf16', 1],
  ['edge_subnormal_min', 1], ['edge_subnormal_max_neg', 1],
  ['edge_two_acc_parity_cancel', 4], ['edge_tie_even_lsb', 3], ['edge_tie_odd_lsb', 5],
  ['edge_inf_pos', 1], ['edge_inf_neg', 1], ['edge_inf_double_neg', 1],
]);
for (const [nb, reps] of [[1, 10], [2, 10], [3, 10], [4, 10], [32, 3], [64, 3], [128, 3]]) {
  for (let t = 0; t < reps; t++) wantRows.set(`sweep_nb${nb}_${t}`, nb);
}
const wantNans = new Map([
  ['edge_nan_scale_0', 1], ['edge_nan_scale_1', 1], ['edge_nan_scale_2', 1], ['edge_nan_scale_3', 1],
]);
const wantGemvs = new Map([
  ['gemv_1x32', '1x1'], ['gemv_7x128', '7x4'], ['gemv_16x1024', '16x32'], ['gemv_64x2048', '64x64'],
]);
let benchSpec = null, guardSeen = false;
const seenRows = new Set(), seenNans = new Set(), seenGemvs = new Set();
for (const raw of fs.readFileSync(extraPath, 'utf8').trim().split(/\r?\n/)) {
  const p = raw.trim().split(/\s+/);
  if (p[0] === 'ROW' && p.length === 6) {
    const nb = parseDec(p[2]);
    if (wantRows.get(p[1]) !== nb || seenRows.has(p[1])) {
      console.error(`[FAIL] unexpected or duplicate ROW record: ${p[1]} nb=${nb}`); process.exit(1);
    }
    seenRows.add(p[1]);
    checkRow(p[1], hexToBytes(p[3], nb * 34), hexToBytes(p[4], nb * 36), nb, parseHex32(p[5]));
  } else if (p[0] === 'NAN' && p.length === 5) {
    const nb = parseDec(p[2]);
    if (wantNans.get(p[1]) !== nb || seenNans.has(p[1])) {
      console.error(`[FAIL] unexpected or duplicate NAN record: ${p[1]} nb=${nb}`); process.exit(1);
    }
    seenNans.add(p[1]);
    checkNan(p[1], hexToBytes(p[3], nb * 34), hexToBytes(p[4], nb * 36), nb);
  } else if (p[0] === 'GEMV' && p.length === 7) {
    const m = parseDec(p[2]), nb = parseDec(p[3]);
    if (wantGemvs.get(p[1]) !== `${m}x${nb}` || seenGemvs.has(p[1])) {
      console.error(`[FAIL] unexpected or duplicate GEMV record: ${p[1]} ${m}x${nb}`); process.exit(1);
    }
    seenGemvs.add(p[1]);
    const wants = p[6].split(',').map(h => parseHex32(h));
    if (wants.length !== m) { console.error(`[FAIL] GEMV ${p[1]} wants length ${wants.length} != m=${m}`); process.exit(1); }
    checkGemv(p[1], hexToBytes(p[4], m * nb * 34), hexToBytes(p[5], nb * 36), m, nb, wants);
  } else if (p[0] === 'GUARD' && p.length === 5) {
    if (guardSeen) { console.error('[FAIL] duplicate GUARD record in w7_wasm_extra'); process.exit(1); }
    guardSeen = true;
    const nb = parseDec(p[1]);
    const wMax = hexToBytes(p[2], nb * 34), aMax = hexToBytes(p[3], nb * 36);
    const wantMax = parseHex32(p[4]);
    checks += 6;
    if (MAX_NB_GUARD !== WANT_MAX_NB_GUARD || nb !== WANT_MAX_NB_GUARD ||
        f32Bits(ae.alien_q8_0_dot_row(wPtr, aPtr, 0n)) !== 0 ||
        ae.alien_q8_0_gemv(wPtr, aPtr, 0n, 1n, outPtr) !== 0n ||
        ae.alien_q8_0_gemv(wPtr, aPtr, 4n, 1n, 0) !== -1n) {
      console.error('[FAIL] wasm ABI guard mismatch'); fails++;
    }
    const memBefore = ae.memory.buffer.byteLength;
    new Uint8Array(ae.memory.buffer, wPtr, wMax.length).set(wMax);
    new Uint8Array(ae.memory.buffer, aPtr, aMax.length).set(aMax);
    if (f32Bits(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb))) !== wantMax ||
        !isF32NaN(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb + 1))) ||
        !isF32NaN(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, 50000n)) ||
        ae.memory.buffer.byteLength !== memBefore) {
      console.error(`[FAIL] wasm max_nb_i32=${nb} guard failed`); fails++;
    }
  } else if (p[0] === 'BENCH' && p.length === 5) {
    if (benchSpec) { console.error('[FAIL] duplicate BENCH record in w7_wasm_extra'); process.exit(1); }
    benchSpec = {
      m: parseDec(p[1]), mi32: parseDec(p[2]), nb: parseDec(p[3]),
      rowVals: p[4].split(',').map(h => bitsToF32(parseHex32(h))),
    };
  } else {
    console.error(`[FAIL] unknown w7_wasm_extra record: ${p[0]}`); process.exit(1);
  }
}
if (!guardSeen || !benchSpec || seenRows.size !== wantRows.size ||
    seenNans.size !== wantNans.size || seenGemvs.size !== wantGemvs.size) {
  console.error(`[FAIL] incomplete w7_wasm_extra inventory: rows=${seenRows.size}/${wantRows.size} nan=${seenNans.size}/${wantNans.size} gemv=${seenGemvs.size}/${wantGemvs.size} guard=${guardSeen} bench=${!!benchSpec}`);
  process.exit(1);
}

// 3. Benchmarks: crossing, host->linear copy, internal copy, resident & E2E dot/GEMV vs C11.
const { m: benchM, mi32: benchMI32, nb: benchNb, rowVals } = benchSpec;
const rowBytes = benchNb * 34;
const wantBenchBytes = benchM * rowBytes + benchNb * 36;
const rawBench = fs.readFileSync(benchBinPath);
if (benchM !== 64 || benchMI32 !== 4 || benchNb !== 64 || rowVals.length !== benchM || rawBench.length !== wantBenchBytes) {
  console.error(`[FAIL] malformed BENCH payload: m=${benchM} mi32=${benchMI32} nb=${benchNb} rows=${rowVals.length} bytes=${rawBench.length} want=${wantBenchBytes}`);
  process.exit(1);
}
const bw = rawBench.subarray(0, benchM * rowBytes);
const ba = rawBench.subarray(benchM * rowBytes, wantBenchBytes);
const bwRow = bw.subarray(0, rowBytes);
new Uint8Array(ae.memory.buffer, wPtr, bw.length).set(bw);
new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);

const noopIters = 100000, dotIters = 2000, gemvIters = 50;
let sink = 0n, t0 = hrNs();
for (let i = 0; i < noopIters; i++) sink += ae.alien_q8_0_noop(BigInt(i));
reportBench('wasm_call_crossing_noop', hrNs() - t0, noopIters);

t0 = hrNs();
for (let i = 0; i < dotIters; i++) {
  new Uint8Array(ae.memory.buffer, wPtr, bwRow.length).set(bwRow);
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
}
reportBench('wasm_host_to_linear_copy_k2048', hrNs() - t0, dotIters);

t0 = hrNs();
for (let i = 0; i < dotIters; i++) sink += ae.alien_q8_0_copy_only(wPtr + (i % benchM) * rowBytes, aPtr, BigInt(benchNb));
reportBench('wasm_alien_internal_copy_k2048', hrNs() - t0, dotIters);

let wantSum = 0.0, wantSumI32 = 0.0;
for (let i = 0; i < dotIters; i++) { wantSum += rowVals[i % benchM]; wantSumI32 += rowVals[i % benchMI32]; }

if (c11e) {
  new Uint8Array(c11e.memory.buffer, c11WPtr, bw.length).set(bw);
  new Uint8Array(c11e.memory.buffer, c11APtr, ba.length).set(ba);
  t0 = hrNs();
  let cSum = 0.0;
  for (let i = 0; i < dotIters; i++) cSum += c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr + (i % benchM) * rowBytes, c11APtr, benchNb);
  reportBench('wasm_c11_simd128_dot_k2048', hrNs() - t0, dotIters);
  if (cSum !== wantSum) { console.error('[FAIL] wasm c11 bench sum diverged'); fails++; }
}

t0 = hrNs();
const ru8 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), BigInt(dotIters), 0n);
reportBench('wasm_alien_resident_u8_dot_k2048', hrNs() - t0, dotIters);

t0 = hrNs();
const ri32 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchMI32), BigInt(benchNb), BigInt(dotIters), 1n);
reportBench('wasm_alien_resident_i32_simd_dot_k2048', hrNs() - t0, dotIters);

const memAfterWarmup = ae.memory.buffer.byteLength;
t0 = hrNs();
let re2e = 0.0;
for (let i = 0; i < dotIters; i++) {
  const rOff = (i % benchM) * rowBytes;
  new Uint8Array(ae.memory.buffer, wPtr, rowBytes).set(bw.subarray(rOff, rOff + rowBytes));
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
  re2e += ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(benchNb));
}
reportBench('wasm_alien_e2e_copy_dot_k2048', hrNs() - t0, dotIters);
checks++;
if (ae.memory.buffer.byteLength !== memAfterWarmup) {
  console.error(`[FAIL] wasm memory grew during arena dot loop: ${memAfterWarmup} -> ${ae.memory.buffer.byteLength}`);
  fails++;
}

t0 = hrNs();
let rnc = 0.0;
for (let i = 0; i < dotIters; i++) {
  const rOff = (i % benchM) * rowBytes;
  new Uint8Array(ae.memory.buffer, wPtr, rowBytes).set(bw.subarray(rOff, rOff + rowBytes));
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
  rnc += ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(benchNb));
}
reportBench('wasm_alien_e2e_nocopy_dot_k2048', hrNs() - t0, dotIters);

if (c11e) {
  t0 = hrNs();
  for (let it = 0; it < gemvIters; it++) {
    for (let r = 0; r < benchM; r++) c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr + r * rowBytes, c11APtr, benchNb);
  }
  reportBench('wasm_c11_simd128_gemv_64x2048', hrNs() - t0, gemvIters);
}
new Uint8Array(ae.memory.buffer, wPtr, bw.length).set(bw);
new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
t0 = hrNs();
ae.alien_q8_0_bench_gemv_resident(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), BigInt(gemvIters), outPtr);
reportBench('wasm_alien_resident_gemv_64x2048', hrNs() - t0, gemvIters);

t0 = hrNs();
for (let it = 0; it < gemvIters; it++) {
  new Uint8Array(ae.memory.buffer, wPtr, bw.length).set(bw);
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
  ae.alien_q8_0_gemv(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), outPtr);
}
reportBench('wasm_alien_e2e_copy_gemv_64x2048', hrNs() - t0, gemvIters);

if (ru8 !== wantSum || ri32 !== wantSumI32 || re2e !== wantSum || rnc !== wantSum) {
  console.error('[FAIL] wasm benchmark dot sum diverged from reference'); fails++;
}

// Zero-width no-copy GEMV (+0.0f for m=3, sentinel [3] intact), m=3 wrap (modes 0/1/2), and O(1) memory stability.
const zOut = new Uint32Array(ae.memory.buffer, outPtr, 4);
zOut.fill(0xbf800000);
checks += 3;
if (ae.alien_q8_0_gemv_nocopy(wPtr, aPtr, 3n, 0n, outPtr) !== 0n || zOut[0] || zOut[1] || zOut[2] || zOut[3] !== 0xbf800000) {
  console.error(`[FAIL] wasm zero-width gemv_nocopy mismatch: words=${Array.from(zOut)}`); fails++;
}
put(ae, wPtr, bw); put(ae, aPtr, ba);
let wantWrap3 = 0.0;
for (let i = 0; i < 7; i++) wantWrap3 += rowVals[i % 3];
for (const md of [0n, 1n, 2n]) {
  const rw = ae.alien_q8_0_bench_resident(wPtr, aPtr, 3n, BigInt(benchNb), 7n, md);
  if (rw !== wantWrap3) { console.error(`[FAIL] wasm bench_resident m=3 mode=${md} want=${wantWrap3} got=${rw}`); fails++; }
}
const memBeforeStress = ae.memory.buffer.byteLength;
for (const md of [0n, 1n, 2n]) ae.alien_q8_0_bench_resident(wPtr, aPtr, 3n, 1n, 2000n, md);
if (ae.memory.buffer.byteLength !== memBeforeStress) {
  console.error(`[FAIL] wasm memory grew during resident modes 0/1/2: ${memBeforeStress} -> ${ae.memory.buffer.byteLength}`); fails++;
}

ae.alien_wasm_free(outPtr); ae.alien_wasm_free(aPtr); ae.alien_wasm_free(wPtr);
if (ae.alien_lib_shutdown) ae.alien_lib_shutdown();
void sink;

if (fails !== 0) { console.error(`[FAIL] w7_wasm_test: ${fails} failure(s) out of ${checks} checks`); process.exit(1); }
if (c11e) console.log(`[PASS] w7 wasm32 c11 parity: ${c11Checks} bit-exact ULP=0 checks vs C11 ampk_tier_wasm.c SIMD128`);
console.log(`[PASS] w7_wasm_test: ${checks} bit-exact ULP=0 checks (${canonRecs} canonical DQ8 vectors)` + (c11e ? ' (vs C11 wasm_simd128 + Alien ref)' : ' (vs Alien ref)'));

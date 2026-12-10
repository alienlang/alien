// Wave 7 WebAssembly SIMD128 opcode audit, bit-exact ULP=0 differential parity vs C11
// ampk_tier_wasm.c (and exact binary32 JS reference), and call-crossing / copy-cost benchmark
// (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
//
// Usage: node|bun tests/ml_mobile/w7_wasm_test.mjs <alien_w7.wasm> <c11_w7.wasm | "-"> <gaps.wasm | "-">
'use strict';

import fs from 'node:fs';

// --- Exact IEEE-754 binary16 & binary32 helpers ---
const f32Buf = new ArrayBuffer(4);
const f32View = new Float32Array(f32Buf);
const u32View = new Uint32Array(f32Buf);

function f32Bits(x) {
  f32View[0] = Math.fround(x);
  return u32View[0] >>> 0;
}

function f16ToF32(h) {
  const s = (h >>> 15) & 1;
  const e = (h >>> 10) & 31;
  const m = h & 1023;
  let u;
  if (e === 0) {
    if (m === 0) {
      u = s << 31;
    } else {
      let em = -14;
      let mm = m;
      while ((mm & 1024) === 0) {
        mm <<= 1;
        em--;
      }
      u = (s << 31) | ((em + 127) << 23) | ((mm & 1023) << 13);
    }
  } else if (e === 31) {
    u = (s << 31) | 0x7f800000 | (m << 13);
  } else {
    u = (s << 31) | ((e + 112) << 23) | (m << 13);
  }
  u32View[0] = u >>> 0;
  return f32View[0];
}

// Independent exact Section 5.5 Q8_0 dot product over Uint8Array slices.
function refDotQ8(w, wOff, a, aOff, nb) {
  let acc0 = Math.fround(0);
  let acc1 = Math.fround(0);
  for (let b = 0; b < nb; b++) {
    const wb = wOff + b * 34;
    const ab = aOff + b * 36;
    let isum = 0;
    for (let j = 0; j < 32; j++) {
      const q = (w[wb + 2 + j] << 24) >> 24;
      const x = (a[ab + 4 + j] << 24) >> 24;
      isum += q * x;
    }
    const dw = f16ToF32(w[wb] | (w[wb + 1] << 8));
    const da = f16ToF32(a[ab] | (a[ab + 1] << 8));
    const scale = Math.fround(dw * da);
    const term = Math.fround(Math.fround(isum) * scale);
    if ((b & 1) === 0) acc0 = Math.fround(acc0 + term);
    else acc1 = Math.fround(acc1 + term);
  }
  return Math.fround(acc0 + acc1);
}

// --- Exact WebAssembly Code-section SIMD128 / Relaxed-SIMD opcode decoder ---
function readUleb(bytes, pos) {
  let v = 0, shift = 0;
  for (;;) {
    const b = bytes[pos++];
    v |= (b & 0x7f) << shift;
    if ((b & 0x80) === 0) return [v >>> 0, pos];
    shift += 7;
  }
}

function skipSleb(bytes, pos) {
  while ((bytes[pos++] & 0x80) !== 0) {}
  return pos;
}

const SIMD_NAMES = {
  0: 'v128.load', 11: 'v128.store', 12: 'v128.const', 13: 'i8x16.shuffle',
  17: 'i32x4.splat', 27: 'i32x4.extract_lane', 78: 'v128.and', 80: 'v128.or',
  81: 'v128.xor', 135: 'i16x8.extend_low_i8x16_s', 136: 'i16x8.extend_high_i8x16_s',
  174: 'i32x4.add', 177: 'i32x4.sub', 181: 'i32x4.mul', 186: 'i32x4.dot_i16x8_s',
  156: 'i16x8.extmul_low_i8x16_s', 158: 'i16x8.extmul_high_i8x16_s',
  126: 'i32x4.extadd_pairwise_i16x8_s',
};

function auditWasmSimd(bytes) {
  if (bytes.length < 8 || bytes[0] !== 0 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d) {
    throw new Error('invalid wasm magic');
  }
  const counts = Object.create(null);
  let totalSimd = 0;
  let relaxedCount = 0;
  let pos = 8;
  while (pos < bytes.length) {
    const secId = bytes[pos++];
    let secLen;
    [secLen, pos] = readUleb(bytes, pos);
    const secEnd = pos + secLen;
    if (secId !== 10) {
      pos = secEnd;
      continue;
    }
    let fnCount;
    [fnCount, pos] = readUleb(bytes, pos);
    for (let f = 0; f < fnCount; f++) {
      let bodyLen;
      [bodyLen, pos] = readUleb(bytes, pos);
      const bodyEnd = pos + bodyLen;
      let localDecls;
      [localDecls, pos] = readUleb(bytes, pos);
      for (let d = 0; d < localDecls; d++) {
        [, pos] = readUleb(bytes, pos);
        pos++; // valtype
      }
      while (pos < bodyEnd) {
        const op = bytes[pos++];
        if (op === 0x02 || op === 0x03 || op === 0x04) {
          const bt = bytes[pos];
          if (bt === 0x40 || bt === 0x7f || bt === 0x7e || bt === 0x7d || bt === 0x7c || bt === 0x7b) pos++;
          else pos = skipSleb(bytes, pos);
        } else if (op === 0x0c || op === 0x0d || op === 0x10 || op === 0x20 || op === 0x21 ||
                   op === 0x22 || op === 0x23 || op === 0x24 || op === 0x25 || op === 0x26 ||
                   op === 0x3f || op === 0x40 || op === 0xd2) {
          [, pos] = readUleb(bytes, pos);
        } else if (op === 0x1c) {
          let n;
          [n, pos] = readUleb(bytes, pos);
          pos += n;
        } else if (op === 0xd0) {
          pos = skipSleb(bytes, pos);
        } else if (op === 0x0e) {
          let n;
          [n, pos] = readUleb(bytes, pos);
          for (let k = 0; k <= n; k++) [, pos] = readUleb(bytes, pos);
        } else if (op === 0x11) {
          [, pos] = readUleb(bytes, pos);
          [, pos] = readUleb(bytes, pos);
        } else if (op >= 0x28 && op <= 0x3e) {
          [, pos] = readUleb(bytes, pos);
          [, pos] = readUleb(bytes, pos);
        } else if (op === 0x41 || op === 0x42) {
          pos = skipSleb(bytes, pos);
        } else if (op === 0x43) {
          pos += 4;
        } else if (op === 0x44) {
          pos += 8;
        } else if (op === 0xfc) {
          let sub;
          [sub, pos] = readUleb(bytes, pos);
          if (sub === 8 || sub === 12 || sub === 14) { [, pos] = readUleb(bytes, pos); [, pos] = readUleb(bytes, pos); }
          else if (sub === 9 || sub === 13 || sub === 15 || sub === 16 || sub === 17) { [, pos] = readUleb(bytes, pos); }
          else if (sub === 10) { pos += 2; }
          else if (sub === 11) { pos += 1; }
        } else if (op === 0xfd) {
          let sub;
          [sub, pos] = readUleb(bytes, pos);
          totalSimd++;
          if (sub >= 0x100) relaxedCount++;
          const nm = SIMD_NAMES[sub] || ('simd_0x' + sub.toString(16));
          counts[nm] = (counts[nm] || 0) + 1;
          if ((sub >= 0 && sub <= 11) || sub === 92 || sub === 93) {
            [, pos] = readUleb(bytes, pos);
            [, pos] = readUleb(bytes, pos);
          } else if (sub === 12 || sub === 13) {
            pos += 16;
          } else if (sub >= 21 && sub <= 34) {
            pos += 1;
          } else if (sub >= 84 && sub <= 91) {
            [, pos] = readUleb(bytes, pos);
            [, pos] = readUleb(bytes, pos);
            pos += 1;
          }
        }
      }
      if (pos !== bodyEnd) throw new Error(`wasm decode drift in fn ${f}: pos=${pos} end=${bodyEnd}`);
      pos = bodyEnd;
    }
    pos = secEnd;
  }
  return { totalSimd, relaxedCount, counts };
}

// --- Deterministic PRNG & block builders (matches w7_harness.c) ---
let prngState = 0x57415637 >>> 0;
function xs32() {
  let x = prngState;
  x = (x ^ (x << 13)) >>> 0;
  x = (x ^ (x >>> 17)) >>> 0;
  x = (x ^ (x << 5)) >>> 0;
  prngState = x;
  return x;
}

const EDGE_SCALES = [
  0x0000, 0x8000, 0x0001, 0x8001, 0x03ff, 0x83ff,
  0x0400, 0x3c00, 0xbc00, 0x7bff, 0xfbff, 0x3555,
];

function pickScale() {
  const r = xs32();
  if ((r & 3) === 0) return EDGE_SCALES[(r >>> 2) % EDGE_SCALES.length];
  const sign = r & 0x8000;
  const exp = 1 + ((r >>> 16) % 29);
  const man = r & 0x03ff;
  return (sign | (exp << 10) | man) & 0xffff;
}

function writeQ8Block(buf, off, dBits, qs) {
  buf[off] = dBits & 0xff;
  buf[off + 1] = (dBits >>> 8) & 0xff;
  for (let j = 0; j < 32; j++) buf[off + 2 + j] = qs[j] & 0xff;
}

function writeA8Block(buf, off, dBits, qs) {
  let s = 0;
  for (let j = 0; j < 32; j++) {
    const v = (qs[j] << 24) >> 24;
    buf[off + 4 + j] = v & 0xff;
    s += v;
  }
  buf[off] = dBits & 0xff;
  buf[off + 1] = (dBits >>> 8) & 0xff;
  buf[off + 2] = s & 0xff;
  buf[off + 3] = (s >>> 8) & 0xff;
}

function makeRandomBuffers(m, nb) {
  const w = new Uint8Array(m * nb * 34);
  const a = new Uint8Array(nb * 36);
  const qs = new Int8Array(32);
  for (let b = 0; b < nb; b++) {
    const da = pickScale();
    for (let j = 0; j < 32; j++) qs[j] = (xs32() % 255) - 127;
    writeA8Block(a, b * 36, da, qs);
  }
  for (let r = 0; r < m; r++) {
    for (let b = 0; b < nb; b++) {
      const dw = pickScale();
      for (let j = 0; j < 32; j++) qs[j] = (xs32() & 0xff) - 128;
      writeQ8Block(w, (r * nb + b) * 34, dw, qs);
    }
  }
  return { w, a };
}

function hrNs() {
  return process.hrtime.bigint();
}

// --- Main driver ---
const [alienPath, c11Path, gapsPath] = process.argv.slice(2);
if (!alienPath) {
  console.error('usage: w7_wasm_test.mjs <alien_w7.wasm> <c11_w7.wasm | "-"> <gaps.wasm | "-">');
  process.exit(2);
}

const alienBytes = fs.readFileSync(alienPath);
const simdAudit = auditWasmSimd(alienBytes);
if (simdAudit.relaxedCount !== 0) {
  console.error('[FAIL] alien_w7.wasm unexpectedly contains relaxed-SIMD opcodes:', simdAudit.relaxedCount);
  process.exit(1);
}
if (simdAudit.totalSimd === 0 || !(simdAudit.counts['i32x4.mul'] > 0) || !(simdAudit.counts['i32x4.add'] > 0)) {
  console.error('[FAIL] alien_w7.wasm missing expected SIMD128 opcodes:', simdAudit);
  process.exit(1);
}
const simdSummary = Object.keys(simdAudit.counts).sort().map(k => `${k}=${simdAudit.counts[k]}`).join(' ');
console.log(`[PASS] wasm32 SIMD128 audit (${alienBytes.length} B): total=${simdAudit.totalSimd} relaxed=0 (${simdSummary})`);

if (gapsPath && gapsPath !== '-') {
  const gapAudit = auditWasmSimd(fs.readFileSync(gapsPath));
  if (gapAudit.relaxedCount !== 0) {
    console.error('[FAIL] gaps.wasm unexpectedly emitted relaxed-SIMD opcodes');
    process.exit(1);
  }
  console.log(`[PASS] wasm32 compiler-gap audit: total_simd=${gapAudit.totalSimd} relaxed=${gapAudit.relaxedCount} (confirms relaxed_dot/nibble-shift gap)`);
}

const alienInst = new WebAssembly.Instance(new WebAssembly.Module(alienBytes), {});
const ae = alienInst.exports;
if (ae.alien_lib_init && ae.alien_lib_init() !== 0) {
  console.error('[FAIL] alien_lib_init failed in wasm32');
  process.exit(1);
}

let c11e = null;
let c11WPtr = 0, c11APtr = 0;
if (c11Path && c11Path !== '-') {
  const c11Bytes = fs.readFileSync(c11Path);
  const c11Audit = auditWasmSimd(c11Bytes);
  const c11Inst = new WebAssembly.Instance(new WebAssembly.Module(c11Bytes), {});
  c11e = c11Inst.exports;
  // Place C11 scratch buffers above its static data segment (aligned at 64 KiB).
  const curPages = c11e.memory.buffer.byteLength >>> 16;
  const needPages = 6;
  c11e.memory.grow(needPages);
  c11WPtr = curPages << 16;
  c11APtr = c11WPtr + 64 * 64 * 34 + 64;
  console.log(`[INFO] c11 wasm32 SIMD128 module (${c11Bytes.length} B): total_simd=${c11Audit.totalSimd} extmul_lo=${c11Audit.counts['i16x8.extmul_low_i8x16_s'] || 0} extadd=${c11Audit.counts['i32x4.extadd_pairwise_i16x8_s'] || 0}`);
}

const MAX_W = 64 * 64 * 34;
const MAX_A = 64 * 36;
const MAX_OUT = 64 * 4;
const wPtr = ae.alien_wasm_alloc(MAX_W);
const aPtr = ae.alien_wasm_alloc(MAX_A);
const outPtr = ae.alien_wasm_alloc(MAX_OUT);
if (wPtr === 0 || aPtr === 0 || outPtr === 0) {
  console.error('[FAIL] alien_wasm_alloc returned 0');
  process.exit(1);
}

let checks = 0;
let fails = 0;

function checkRow(label, w, a, nb) {
  new Uint8Array(ae.memory.buffer, wPtr, w.length).set(w);
  new Uint8Array(ae.memory.buffer, aPtr, a.length).set(a);
  const wantBits = f32Bits(refDotQ8(w, 0, a, 0, nb));
  if (c11e) {
    new Uint8Array(c11e.memory.buffer, c11WPtr, w.length).set(w);
    new Uint8Array(c11e.memory.buffer, c11APtr, a.length).set(a);
    const c11Bits = f32Bits(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, nb));
    checks++;
    if (c11Bits !== wantBits) {
      console.error(`[FAIL] ${label} c11 vs js-ref: got=0x${c11Bits.toString(16)} want=0x${wantBits.toString(16)}`);
      fails++;
    }
  }
  const bCopy = f32Bits(ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(nb)));
  const bNc = f32Bits(ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(nb)));
  const bI32 = f32Bits(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb)));
  checks += 3;
  for (const [nm, got] of [['copy', bCopy], ['nocopy', bNc], ['i32_simd', bI32]]) {
    if (got !== wantBits) {
      console.error(`[FAIL] ${label} (${nm}): got=0x${got.toString(16)} want=0x${wantBits.toString(16)}`);
      fails++;
    }
  }
}

function checkGemv(label, w, a, m, nb) {
  new Uint8Array(ae.memory.buffer, wPtr, w.length).set(w);
  new Uint8Array(ae.memory.buffer, aPtr, a.length).set(a);
  const wantBits = new Uint32Array(m);
  for (let r = 0; r < m; r++) {
    wantBits[r] = f32Bits(refDotQ8(w, r * nb * 34, a, 0, nb));
  }
  for (const [nm, fn] of [['gemv', ae.alien_q8_0_gemv], ['gemv_nocopy', ae.alien_q8_0_gemv_nocopy]]) {
    const rc = fn(wPtr, aPtr, BigInt(m), BigInt(nb), outPtr);
    if (rc !== 0n) {
      console.error(`[FAIL] ${label} (${nm}): rc=${rc}`);
      fails++;
      continue;
    }
    const dv = new DataView(ae.memory.buffer, outPtr, m * 4);
    for (let r = 0; r < m; r++) {
      checks++;
      const got = dv.getUint32(r * 4, true);
      if (got !== wantBits[r]) {
        console.error(`[FAIL] ${label} (${nm}) row ${r}: got=0x${got.toString(16)} want=0x${wantBits[r].toString(16)}`);
        fails++;
        break;
      }
    }
  }
}

// 1. Edge cases: zero, -0, saturation (-128/+127/-128), subnormals, max f16, parity cancellation, ABI guards.
{
  const w1 = new Uint8Array(34), a1 = new Uint8Array(36);
  const q0 = new Int8Array(32);
  writeQ8Block(w1, 0, 0x0000, q0);
  writeA8Block(a1, 0, 0x8000, q0);
  checkRow('edge_zero', w1, a1, 1);

  const qNeg128 = new Int8Array(32).fill(-128);
  const qPos127 = new Int8Array(32).fill(127);
  writeQ8Block(w1, 0, 0x7bff, qNeg128);
  writeA8Block(a1, 0, 0x7bff, qPos127);
  checkRow('edge_sat_neg128_pos127_maxf16', w1, a1, 1);

  writeQ8Block(w1, 0, 0xfbff, qNeg128);
  writeA8Block(a1, 0, 0x7bff, qNeg128);
  checkRow('edge_sat_neg128_neg128_negmaxf16', w1, a1, 1);

  const qAltW = new Int8Array(32), qAltA = new Int8Array(32);
  for (let j = 0; j < 32; j++) { qAltW[j] = (j & 1) ? 127 : -128; qAltA[j] = (j & 1) ? -127 : 127; }
  writeQ8Block(w1, 0, 0x0001, qAltW);
  writeA8Block(a1, 0, 0x0001, qAltA);
  checkRow('edge_subnormal_min', w1, a1, 1);

  writeQ8Block(w1, 0, 0x83ff, qAltW);
  writeA8Block(a1, 0, 0x03ff, qAltA);
  checkRow('edge_subnormal_max_neg', w1, a1, 1);

  const w4 = new Uint8Array(4 * 34), a4 = new Uint8Array(4 * 36);
  const q1 = new Int8Array(32).fill(1);
  writeQ8Block(w4, 0 * 34, 0x7800, q1); writeA8Block(a4, 0 * 36, 0x3c00, q1);
  writeQ8Block(w4, 1 * 34, 0xbc00, q1); writeA8Block(a4, 1 * 36, 0x3c00, q1);
  writeQ8Block(w4, 2 * 34, 0x3c00, q1); writeA8Block(a4, 2 * 36, 0x0001, q1);
  writeQ8Block(w4, 3 * 34, 0xf800, q1); writeA8Block(a4, 3 * 36, 0x3c00, q1);
  checkRow('edge_two_acc_parity_cancel', w4, a4, 4);

  // ABI guards: nb = 0, m = 0, null out.
  checks += 3;
  if (f32Bits(ae.alien_q8_0_dot_row(wPtr, aPtr, 0n)) !== 0 ||
      ae.alien_q8_0_gemv(wPtr, aPtr, 0n, 1n, outPtr) !== 0n ||
      ae.alien_q8_0_gemv(wPtr, aPtr, 4n, 1n, 0) !== -1n) {
    console.error('[FAIL] wasm ABI guard mismatch');
    fails++;
  }
}

// 2. Multi-block K=32, 64, 96, 128, 1024, 2048 sweeps + multi-row GEMV.
for (const nb of [1, 2, 3, 4, 32, 64]) {
  const reps = nb <= 4 ? 10 : 3;
  for (let t = 0; t < reps; t++) {
    const { w, a } = makeRandomBuffers(1, nb);
    checkRow(`sweep_nb${nb}_${t}`, w, a, nb);
  }
}
for (const [m, nb] of [[1, 1], [7, 4], [16, 32], [64, 64]]) {
  const { w, a } = makeRandomBuffers(m, nb);
  checkGemv(`gemv_${m}x${nb * 32}`, w, a, m, nb);
}

// 3. Benchmark: JS->Wasm call crossing, host->linear copy, Alien internal copy, resident & E2E dot/GEMV vs C11.
const benchNb = 64, benchM = 64;
const { w: bw, a: ba } = makeRandomBuffers(benchM, benchNb);
const bwRow = bw.subarray(0, benchNb * 34);
new Uint8Array(ae.memory.buffer, wPtr, bw.length).set(bw);
new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);

function reportBench(name, ns, iters) {
  const per = Number(ns / BigInt(iters));
  console.log(`[BENCH] ${name}=${per} ns/op (total=${ns} ns, iters=${iters})`);
}

const noopIters = 100000;
let t0 = hrNs();
let sink = 0n;
for (let i = 0; i < noopIters; i++) sink += ae.alien_q8_0_noop(BigInt(i));
reportBench('wasm_call_crossing_noop', hrNs() - t0, noopIters);

const dotIters = 2000;
t0 = hrNs();
for (let i = 0; i < dotIters; i++) {
  new Uint8Array(ae.memory.buffer, wPtr, bwRow.length).set(bwRow);
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
}
reportBench('wasm_host_to_linear_copy_k2048', hrNs() - t0, dotIters);

t0 = hrNs();
for (let i = 0; i < dotIters; i++) sink += ae.alien_q8_0_copy_only(wPtr, aPtr, BigInt(benchNb));
reportBench('wasm_alien_internal_copy_k2048', hrNs() - t0, dotIters);

if (c11e) {
  new Uint8Array(c11e.memory.buffer, c11WPtr, bw.length).set(bw);
  new Uint8Array(c11e.memory.buffer, c11APtr, ba.length).set(ba);
  t0 = hrNs();
  let cf = 0;
  for (let i = 0; i < dotIters; i++) cf = c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, benchNb);
  reportBench('wasm_c11_simd128_dot_k2048', hrNs() - t0, dotIters);
  if (f32Bits(cf) !== f32Bits(refDotQ8(bwRow, 0, ba, 0, benchNb))) fails++;
}

t0 = hrNs();
const ru8 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchNb), BigInt(dotIters), 0n);
reportBench('wasm_alien_resident_u8_dot_k2048', hrNs() - t0, dotIters);

t0 = hrNs();
const ri32 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchNb), BigInt(dotIters), 1n);
reportBench('wasm_alien_resident_i32_simd_dot_k2048', hrNs() - t0, dotIters);

// Verify arena reclamation: zero linear memory growth across 2,000 repeated calls after warmup.
const memAfterWarmup = ae.memory.buffer.byteLength;
t0 = hrNs();
let re2e = 0;
for (let i = 0; i < dotIters; i++) {
  new Uint8Array(ae.memory.buffer, wPtr, bwRow.length).set(bwRow);
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
  re2e = ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(benchNb));
}
reportBench('wasm_alien_e2e_copy_dot_k2048', hrNs() - t0, dotIters);
checks++;
if (ae.memory.buffer.byteLength !== memAfterWarmup) {
  console.error(`[FAIL] wasm memory grew during arena dot loop: ${memAfterWarmup} -> ${ae.memory.buffer.byteLength}`);
  fails++;
}

t0 = hrNs();
let rnc = 0;
for (let i = 0; i < dotIters; i++) {
  new Uint8Array(ae.memory.buffer, wPtr, bwRow.length).set(bwRow);
  new Uint8Array(ae.memory.buffer, aPtr, ba.length).set(ba);
  rnc = ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(benchNb));
}
reportBench('wasm_alien_e2e_nocopy_dot_k2048', hrNs() - t0, dotIters);

const gemvIters = 50;
if (c11e) {
  t0 = hrNs();
  for (let it = 0; it < gemvIters; it++) {
    for (let r = 0; r < benchM; r++) c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr + r * benchNb * 34, c11APtr, benchNb);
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

const wantBenchBits = f32Bits(refDotQ8(bwRow, 0, ba, 0, benchNb));
if (f32Bits(ru8) !== wantBenchBits || f32Bits(ri32) !== wantBenchBits ||
    f32Bits(re2e) !== wantBenchBits || f32Bits(rnc) !== wantBenchBits) {
  console.error('[FAIL] wasm benchmark dot diverged from reference');
  fails++;
}

ae.alien_wasm_free(outPtr);
ae.alien_wasm_free(aPtr);
ae.alien_wasm_free(wPtr);
if (ae.alien_lib_shutdown) ae.alien_lib_shutdown();
void sink;

if (fails !== 0) {
  console.error(`[FAIL] w7_wasm_test: ${fails} failure(s) out of ${checks} checks`);
  process.exit(1);
}
console.log(`[PASS] w7_wasm_test: ${checks} bit-exact ULP=0 checks` + (c11e ? ' (vs C11 wasm_simd128 + JS ref)' : ' (vs JS ref)'));

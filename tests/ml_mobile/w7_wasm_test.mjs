// Wave 7 WebAssembly SIMD128 per-function opcode audit, bit-exact ULP=0 differential parity vs C11
// ampk_tier_wasm.c (and canonical DQ8 vector file + JS reference), guard-bound verification, and
// call-crossing / copy-cost / resident benchmarks (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 12 Wave 7).
//
// Usage: node|bun tests/ml_mobile/w7_wasm_test.mjs <alien_w7.wasm> <alien_w7_named.wasm>
//                                                  <c11_w7.wasm | "-"> <gaps.wasm | "-"> <dq8_vectors.txt>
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

function isF32NaN(x) {
  const u = f32Bits(x);
  return ((u & 0x7f800000) === 0x7f800000) && ((u & 0x007fffff) !== 0);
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

// --- Exact WebAssembly Code-section + Name-section SIMD128 / Relaxed-SIMD decoder ---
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

function parseNameSection(bytes, start, end, funcNames) {
  let pos = start;
  while (pos < end) {
    const subId = bytes[pos++];
    let subLen;
    [subLen, pos] = readUleb(bytes, pos);
    const subEnd = pos + subLen;
    if (subId === 1) {
      let cnt;
      [cnt, pos] = readUleb(bytes, pos);
      for (let i = 0; i < cnt; i++) {
        let idx, nlen;
        [idx, pos] = readUleb(bytes, pos);
        [nlen, pos] = readUleb(bytes, pos);
        funcNames.set(idx, Buffer.from(bytes.subarray(pos, pos + nlen)).toString('utf8'));
        pos += nlen;
      }
    }
    pos = subEnd;
  }
}

function skipLimits(bytes, pos) {
  const flags = bytes[pos++];
  [, pos] = readUleb(bytes, pos);
  if ((flags & 1) !== 0) [, pos] = readUleb(bytes, pos);
  return pos;
}

function countImportedFuncs(bytes, start, end) {
  let pos = start;
  let cnt;
  [cnt, pos] = readUleb(bytes, pos);
  let impFuncs = 0;
  for (let i = 0; i < cnt; i++) {
    let ml, nl;
    [ml, pos] = readUleb(bytes, pos); pos += ml;
    [nl, pos] = readUleb(bytes, pos); pos += nl;
    const kind = bytes[pos++];
    if (kind === 0) { [, pos] = readUleb(bytes, pos); impFuncs++; }
    else if (kind === 1) { pos++; pos = skipLimits(bytes, pos); }
    else if (kind === 2) { pos = skipLimits(bytes, pos); }
    else if (kind === 3) { pos += 2; }
  }
  return impFuncs;
}

function auditWasmSimd(bytes) {
  if (bytes.length < 8 || bytes[0] !== 0 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d) {
    throw new Error('invalid wasm magic');
  }
  const counts = Object.create(null);
  const funcNames = new Map();
  const perFunc = new Map();
  const funcSizes = new Map();
  let codeSlice = null;
  let impFuncs = 0;
  let totalSimd = 0;
  let relaxedCount = 0;
  let pos = 8;
  while (pos < bytes.length) {
    const secId = bytes[pos++];
    let secLen;
    [secLen, pos] = readUleb(bytes, pos);
    const secEnd = pos + secLen;
    if (secId === 2) {
      impFuncs = countImportedFuncs(bytes, pos, secEnd);
      pos = secEnd;
      continue;
    }
    if (secId === 0) {
      let nlen;
      [nlen, pos] = readUleb(bytes, pos);
      const secName = Buffer.from(bytes.subarray(pos, pos + nlen)).toString('utf8');
      if (secName === 'name') parseNameSection(bytes, pos + nlen, secEnd, funcNames);
      pos = secEnd;
      continue;
    }
    if (secId !== 10) {
      pos = secEnd;
      continue;
    }
    codeSlice = bytes.subarray(pos, secEnd);
    let fnCount;
    [fnCount, pos] = readUleb(bytes, pos);
    for (let f = 0; f < fnCount; f++) {
      const fnIdx = impFuncs + f;
      const fnCounts = Object.create(null);
      let fnSimd = 0, fnRelaxed = 0;
      let bodyLen;
      [bodyLen, pos] = readUleb(bytes, pos);
      const bodyEnd = pos + bodyLen;
      let localDecls;
      [localDecls, pos] = readUleb(bytes, pos);
      for (let d = 0; d < localDecls; d++) {
        [, pos] = readUleb(bytes, pos);
        pos++;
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
          fnSimd++;
          if (sub >= 0x100) { relaxedCount++; fnRelaxed++; }
          const nm = SIMD_NAMES[sub] || ('simd_0x' + sub.toString(16));
          counts[nm] = (counts[nm] || 0) + 1;
          fnCounts[nm] = (fnCounts[nm] || 0) + 1;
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
      funcSizes.set(fnIdx, bodyLen);
      if (fnSimd > 0) perFunc.set(fnIdx, { simd: fnSimd, relaxed: fnRelaxed, counts: fnCounts });
      pos = bodyEnd;
    }
    pos = secEnd;
  }
  return { totalSimd, relaxedCount, counts, funcNames, perFunc, funcSizes, codeSlice };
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
  const exp = 1 + ((r >>> 16) % 30); // covers exponents 1..30 inclusive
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

function hexToBytes(hex, expectLen) {
  if (hex.length !== expectLen * 2) throw new Error(`bad hex len ${hex.length} != ${expectLen * 2}`);
  const out = new Uint8Array(expectLen);
  for (let i = 0; i < expectLen; i++) out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  return out;
}

function hrNs() {
  return process.hrtime.bigint();
}

// --- Main driver ---
const [alienPath, namedPath, c11Path, gapsPath, vecPath] = process.argv.slice(2);
if (!alienPath || !namedPath || !vecPath) {
  console.error('usage: w7_wasm_test.mjs <alien.wasm> <named.wasm> <c11.wasm|-> <gaps.wasm|-> <dq8_vectors.txt>');
  process.exit(2);
}

const alienBytes = fs.readFileSync(alienPath);
const namedBytes = fs.readFileSync(namedPath);
const stripAudit = auditWasmSimd(alienBytes);
const namedAudit = auditWasmSimd(namedBytes);

if (!stripAudit.codeSlice || !namedAudit.codeSlice || Buffer.compare(stripAudit.codeSlice, namedAudit.codeSlice) !== 0) {
  console.error('[FAIL] stripped and pre-strip named wasm Code sections differ');
  process.exit(1);
}
if (namedAudit.relaxedCount !== 0) {
  console.error('[FAIL] alien_w7.wasm unexpectedly contains relaxed-SIMD opcodes:', namedAudit.relaxedCount);
  process.exit(1);
}

// Attribute SIMD128 opcodes to both `ml_mobile.kernels_q8/block-isum-loop` (v.sdot) and `isum-i32-loop`.
let kernelSimdEntry = null;
let kernelFnName = null;
let u8SimdEntry = null;
let u8FnName = null;
for (const [idx, info] of namedAudit.perFunc.entries()) {
  const nm = namedAudit.funcNames.get(idx) || `fn_${idx}`;
  if (nm.includes('ml_mobile.kernels_q8/isum-i32-loop')) {
    kernelSimdEntry = info;
    kernelFnName = nm;
  } else if (nm.includes('ml_mobile.kernels_q8/block-isum-loop')) {
    u8SimdEntry = info;
    u8FnName = nm;
  }
}
if (!kernelSimdEntry || !(kernelSimdEntry.counts['i32x4.mul'] > 0) || !(kernelSimdEntry.counts['i32x4.add'] > 0)) {
  console.error('[FAIL] ml_mobile.kernels_q8/isum-i32-loop missing expected SIMD128 opcodes:', kernelSimdEntry);
  process.exit(1);
}
if (!u8SimdEntry || !(u8SimdEntry.counts['i32x4.dot_i16x8_s'] >= 2)) {
  console.error('[FAIL] ml_mobile.kernels_q8/block-isum-loop missing expected i32x4.dot_i16x8_s opcodes:', u8SimdEntry);
  process.exit(1);
}
const kSummary = Object.keys(kernelSimdEntry.counts).sort().map(k => `${k}=${kernelSimdEntry.counts[k]}`).join(' ');
const u8Summary = Object.keys(u8SimdEntry.counts).sort().map(k => `${k}=${u8SimdEntry.counts[k]}`).join(' ');
console.log(`[PASS] wasm32 SIMD128 per-function audit (${alienBytes.length} B stripped, ${namedBytes.length} B named): ${u8FnName} total=${u8SimdEntry.simd} (${u8Summary}); ${kernelFnName} total=${kernelSimdEntry.simd} relaxed=0 (${kSummary})`);

if (gapsPath && gapsPath !== '-') {
  const gapAudit = auditWasmSimd(fs.readFileSync(gapsPath));
  console.log(`[INFO] w7 wasm32 compiler-gap status: total_simd=${gapAudit.totalSimd} relaxed=${gapAudit.relaxedCount}`);
}

const alienMod = new WebAssembly.Module(alienBytes);
const alienImps = WebAssembly.Module.imports(alienMod);
if (alienImps.length !== 0) {
  console.error('[FAIL] alien_w7.wasm must have 0 imports, got:', alienImps);
  process.exit(1);
}

// Wave M3 polymorphic runtime bloat audit over pre-strip named Wasm32 Code section.
{
  const bkt = { gc: 0, arena: 0, poly: 0, vecnum: 0, ipa: 0, user: 0, other: 0 };
  let totalCode = 0;
  for (const [idx, sz] of namedAudit.funcSizes.entries()) {
    const nm = namedAudit.funcNames.get(idx) || `fn_${idx}`;
    totalCode += sz;
    if (nm.startsWith('ml_mobile.') || nm.startsWith('w7-') || nm.startsWith('ptr-') || nm.startsWith('bench-') ||
        nm.startsWith('gemv-') || nm.startsWith('write-') || nm.startsWith('unpack-') || nm.startsWith('copy-rot') ||
        nm.startsWith('alien_q8_')) bkt.user += sz;
    else if (nm.startsWith('__ipa_')) bkt.ipa += sz;
    else if (nm.includes('gc_') || nm.includes('remset') || nm.includes('alloc') || nm.includes('old_') || nm.includes('nursery')) bkt.gc += sz;
    else if (nm.includes('arena')) bkt.arena += sz;
    else if (nm.includes('str') || nm.includes('type_name') || nm.includes('err') || nm.includes('fatal') || nm.includes('b_')) bkt.poly += sz;
    else if (nm.includes('vec') || nm.includes('f32') || nm.includes('f64') || nm.includes('f16') || nm.includes('i32') || nm.includes('u8')) bkt.vecnum += sz;
    else bkt.other += sz;
  }
  if (alienBytes.length > 65536) {
    console.error(`[FAIL] alien_w7.wasm stripped size regression: ${alienBytes.length} B > 65536 B`);
    process.exit(1);
  }
  console.log(`[PASS] w7 wasm32 zero-import + polymorphic bloat audit: imports=0 stripped=${alienBytes.length}B code=${totalCode}B user=${bkt.user}B gc=${bkt.gc}B arena=${bkt.arena}B poly_err_str=${bkt.poly}B vec_num=${bkt.vecnum}B ipa=${bkt.ipa}B other=${bkt.other}B`);
}

const alienInst = new WebAssembly.Instance(alienMod, {});
const ae = alienInst.exports;
if (ae.alien_lib_init && ae.alien_lib_init() !== 0) {
  console.error('[FAIL] alien_lib_init failed in wasm32');
  process.exit(1);
}

let c11e = null;
let c11WPtr = 0, c11APtr = 0;
let c11Checks = 0;
if (c11Path && c11Path !== '-') {
  const c11Bytes = fs.readFileSync(c11Path);
  const c11Audit = auditWasmSimd(c11Bytes);
  const c11Mod = new WebAssembly.Module(c11Bytes);
  if (WebAssembly.Module.imports(c11Mod).length !== 0) {
    console.error('[FAIL] c11 wasm32 module must have 0 imports');
    process.exit(1);
  }
  const c11Inst = new WebAssembly.Instance(c11Mod, {});
  c11e = c11Inst.exports;
  if (typeof c11e.ampk_dot_q8_0_a8_32_wasm !== 'function') {
    console.error('[FAIL] c11 wasm32 module missing ampk_dot_q8_0_a8_32_wasm export');
    process.exit(1);
  }
  const curPages = c11e.memory.buffer.byteLength >>> 16;
  c11e.memory.grow(8);
  c11WPtr = curPages << 16;
  c11APtr = c11WPtr + 64 * 64 * 34 + 64;
  console.log(`[INFO] c11 wasm32 SIMD128 module (${c11Bytes.length} B): total_simd=${c11Audit.totalSimd} extmul_lo=${c11Audit.counts['i16x8.extmul_low_i8x16_s'] || 0} extadd=${c11Audit.counts['i32x4.extadd_pairwise_i16x8_s'] || 0}`);
}

const MAX_NB_GUARD = Number(ae.alien_q8_0_max_nb_i32());
const MAX_W = Math.max(64 * 64 * 34, MAX_NB_GUARD * 34);
const MAX_A = Math.max(128 * 36, MAX_NB_GUARD * 36);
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

function checkRow(label, w, a, nb, expectBits) {
  new Uint8Array(ae.memory.buffer, wPtr, w.length).set(w);
  new Uint8Array(ae.memory.buffer, aPtr, a.length).set(a);
  const wantBits = (expectBits !== undefined) ? expectBits : f32Bits(refDotQ8(w, 0, a, 0, nb));
  if (c11e) {
    new Uint8Array(c11e.memory.buffer, c11WPtr, w.length).set(w);
    new Uint8Array(c11e.memory.buffer, c11APtr, a.length).set(a);
    const c11Bits = f32Bits(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, nb));
    checks++;
    c11Checks++;
    if (c11Bits !== wantBits) {
      console.error(`[FAIL] ${label} c11 vs expected: got=0x${c11Bits.toString(16)} want=0x${wantBits.toString(16)}`);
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

function checkGemv(label, w, a, m, nb, expectRow0Bits) {
  new Uint8Array(ae.memory.buffer, wPtr, w.length).set(w);
  new Uint8Array(ae.memory.buffer, aPtr, a.length).set(a);
  const wantBits = new Uint32Array(m);
  for (let r = 0; r < m; r++) {
    wantBits[r] = (r === 0 && expectRow0Bits !== undefined) ? expectRow0Bits : f32Bits(refDotQ8(w, r * nb * 34, a, 0, nb));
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

// 1. Canonical DQ8 vector file (exact records produced by test_kernels_bitexact.aln).
let canonRecs = 0;
{
  const lines = fs.readFileSync(vecPath, 'utf8').trim().split(/\r?\n/);
  const hdr = lines[0].trim().split(/\s+/);
  if (hdr[0] !== 'COUNT' || hdr.length !== 2) {
    console.error('[FAIL] malformed canonical DQ8 COUNT header');
    process.exit(1);
  }
  const wantCnt = parseInt(hdr[1], 10);
  if (lines.length - 1 !== wantCnt || wantCnt === 0) {
    console.error(`[FAIL] canonical DQ8 count mismatch: header=${wantCnt} lines=${lines.length - 1}`);
    process.exit(1);
  }
  for (let i = 1; i < lines.length; i++) {
    const parts = lines[i].trim().split(/\s+/);
    if (parts[0] !== 'DQ8' || parts.length !== 5) {
      console.error(`[FAIL] malformed canonical DQ8 record at line ${i + 1}`);
      process.exit(1);
    }
    const nb = parseInt(parts[1], 10);
    const w = hexToBytes(parts[2], nb * 34);
    const a = hexToBytes(parts[3], nb * 36);
    const wantBits = parseInt(parts[4], 16) >>> 0;
    checkRow(`canon_dq8_${i}`, w, a, nb, wantBits);
    checkGemv(`canon_dq8_gemv_${i}`, w, a, 1, nb, wantBits);
    canonRecs++;
  }
}

// 2. Edge cases: multi-block -0 fold, saturation, subnormals, parity cancel, true tie-to-even, Inf/NaN, guards.
{
  const w3 = new Uint8Array(3 * 34), a3 = new Uint8Array(3 * 36);
  const q0 = new Int8Array(32);
  for (let b = 0; b < 3; b++) {
    writeQ8Block(w3, b * 34, 0xbc00, q0);
    writeA8Block(a3, b * 36, 0x3c00, q0);
  }
  checkRow('edge_zero_nb1', w3.subarray(0, 34), a3.subarray(0, 36), 1, 0);
  checkRow('edge_zero_nb2', w3.subarray(0, 68), a3.subarray(0, 72), 2, 0);
  checkRow('edge_zero_nb3', w3, a3, 3, 0);

  const w1 = new Uint8Array(34), a1 = new Uint8Array(36);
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

  // Two-accumulator parity separation + large-term cancellation across 4 blocks (not a rounding tie).
  const w4 = new Uint8Array(4 * 34), a4 = new Uint8Array(4 * 36);
  const q1All = new Int8Array(32).fill(1);
  writeQ8Block(w4, 0 * 34, 0x7800, q1All); writeA8Block(a4, 0 * 36, 0x3c00, q1All);
  writeQ8Block(w4, 1 * 34, 0xbc00, q1All); writeA8Block(a4, 1 * 36, 0x3c00, q1All);
  writeQ8Block(w4, 2 * 34, 0x3c00, q1All); writeA8Block(a4, 2 * 36, 0x0001, q1All);
  writeQ8Block(w4, 3 * 34, 0xf800, q1All); writeA8Block(a4, 3 * 36, 0x3c00, q1All);
  checkRow('edge_two_acc_parity_cancel', w4, a4, 4);

  // True IEEE-754 binary32 halfway tie-to-even cases: 2^24 + 1 -> 2^24 (0x4b800000); (2^24 + 2) + 1 -> 2^24 + 4 (0x4b800002).
  const qOne = new Int8Array(32); qOne[0] = 1;
  const wt5 = new Uint8Array(5 * 34), at5 = new Uint8Array(5 * 36);
  writeQ8Block(wt5, 0 * 34, 0x7800, qOne); writeA8Block(at5, 0 * 36, 0x6000, qOne);
  writeQ8Block(wt5, 1 * 34, 0x0000, q0);   writeA8Block(at5, 1 * 36, 0x0000, q0);
  writeQ8Block(wt5, 2 * 34, 0x3c00, qOne); writeA8Block(at5, 2 * 36, 0x3c00, qOne);
  checkRow('edge_tie_even_lsb', wt5.subarray(0, 3 * 34), at5.subarray(0, 3 * 36), 3, 0x4b800000);
  writeQ8Block(wt5, 2 * 34, 0x4000, qOne); writeA8Block(at5, 2 * 36, 0x3c00, qOne);
  writeQ8Block(wt5, 3 * 34, 0x0000, q0);   writeA8Block(at5, 3 * 36, 0x0000, q0);
  writeQ8Block(wt5, 4 * 34, 0x3c00, qOne); writeA8Block(at5, 4 * 36, 0x3c00, qOne);
  checkRow('edge_tie_odd_lsb', wt5, at5, 5, 0x4b800002);

  // Inf and NaN f16 scale cases (exact bits for +/-Inf; isF32NaN() for NaN per Section 5.7).
  const qNeg1 = new Int8Array(32).fill(-1);
  writeQ8Block(w1, 0, 0x7c00, q1All); writeA8Block(a1, 0, 0x3c00, q1All);
  checkRow('edge_inf_pos', w1, a1, 1, 0x7f800000);
  writeQ8Block(w1, 0, 0xfc00, q1All); writeA8Block(a1, 0, 0x3c00, q1All);
  checkRow('edge_inf_neg', w1, a1, 1, 0xff800000);
  writeQ8Block(w1, 0, 0x7c00, q1All); writeA8Block(a1, 0, 0xbc00, qNeg1);
  checkRow('edge_inf_double_neg', w1, a1, 1, 0x7f800000);

  for (const [dw, da] of [[0x7c00, 0x0000], [0x7e00, 0x3c00], [0xfe01, 0x3c00], [0x7d55, 0xbc00]]) {
    writeQ8Block(w1, 0, dw, q1All); writeA8Block(a1, 0, da, q1All);
    new Uint8Array(ae.memory.buffer, wPtr, 34).set(w1);
    new Uint8Array(ae.memory.buffer, aPtr, 36).set(a1);
    if (c11e) {
      new Uint8Array(c11e.memory.buffer, c11WPtr, 34).set(w1);
      new Uint8Array(c11e.memory.buffer, c11APtr, 36).set(a1);
      checks++; c11Checks++;
      if (!isF32NaN(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, 1))) {
        console.error('[FAIL] edge_nan_scale c11 expected NaN');
        fails++;
      }
    }
    const r1 = ae.alien_q8_0_dot_row(wPtr, aPtr, 1n);
    const r2 = ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, 1n);
    const r3 = ae.alien_q8_0_dot_row_i32(wPtr, aPtr, 1n);
    checks += 3;
    if (!isF32NaN(r1) || !isF32NaN(r2) || !isF32NaN(r3)) {
      console.error('[FAIL] edge_nan_scale alien expected NaN');
      fails++;
    }
  }

  // ABI guards + W7-10 Wasm32 max_nb_i32 guard check (at guard = ok & 0 memory growth; over guard = NaN, no trap).
  checks += 6;
  if (MAX_NB_GUARD !== 480 ||
      f32Bits(ae.alien_q8_0_dot_row(wPtr, aPtr, 0n)) !== 0 ||
      ae.alien_q8_0_gemv(wPtr, aPtr, 0n, 1n, outPtr) !== 0n ||
      ae.alien_q8_0_gemv(wPtr, aPtr, 4n, 1n, 0) !== -1n) {
    console.error('[FAIL] wasm ABI guard mismatch');
    fails++;
  }
  const { w: wMax, a: aMax } = makeRandomBuffers(1, MAX_NB_GUARD);
  const memBeforeGuard = ae.memory.buffer.byteLength;
  new Uint8Array(ae.memory.buffer, wPtr, wMax.length).set(wMax);
  new Uint8Array(ae.memory.buffer, aPtr, aMax.length).set(aMax);
  const gotMaxI32 = f32Bits(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(MAX_NB_GUARD)));
  const wantMaxI32 = f32Bits(refDotQ8(wMax, 0, aMax, 0, MAX_NB_GUARD));
  const gotOver1 = ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(MAX_NB_GUARD + 1));
  const gotOver50k = ae.alien_q8_0_dot_row_i32(wPtr, aPtr, 50000n);
  if (gotMaxI32 !== wantMaxI32 || !isF32NaN(gotOver1) || !isF32NaN(gotOver50k) ||
      ae.memory.buffer.byteLength !== memBeforeGuard) {
    console.error(`[FAIL] wasm max_nb_i32=${MAX_NB_GUARD} guard check failed: mem ${memBeforeGuard}->${ae.memory.buffer.byteLength}`);
    fails++;
  }
}

// 3. Extra random sweeps: K = 32, 64, 96, 128, 1024, 2048, 4096 (nb > 64) + multi-row GEMV.
for (const nb of [1, 2, 3, 4, 32, 64, 128]) {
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

// 4. Benchmark: JS->Wasm crossing, host->linear copy, Alien copy, LICM-proof resident & E2E dot/GEMV vs C11.
const benchNb = 64, benchM = 64, benchMI32 = 4;
const rowBytes = benchNb * 34;
const { w: bw, a: ba } = makeRandomBuffers(benchM, benchNb);
const bwRow = bw.subarray(0, rowBytes);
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
for (let i = 0; i < dotIters; i++) sink += ae.alien_q8_0_copy_only(wPtr + (i % benchM) * rowBytes, aPtr, BigInt(benchNb));
reportBench('wasm_alien_internal_copy_k2048', hrNs() - t0, dotIters);

let wantSum = 0.0, wantSumI32 = 0.0;
const rowVals = new Float32Array(benchM);
for (let r = 0; r < benchM; r++) rowVals[r] = refDotQ8(bw, r * rowBytes, ba, 0, benchNb);
for (let i = 0; i < dotIters; i++) {
  wantSum += rowVals[i % benchM];
  wantSumI32 += rowVals[i % benchMI32];
}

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

// Verify arena reclamation: zero linear memory growth across 2,000 repeated calls after warmup.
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

const gemvIters = 50;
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
  console.error('[FAIL] wasm benchmark dot sum diverged from reference');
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
if (c11e) {
  console.log(`[PASS] w7 wasm32 c11 parity: ${c11Checks} bit-exact ULP=0 checks vs C11 ampk_tier_wasm.c SIMD128`);
}
console.log(`[PASS] w7_wasm_test: ${checks} bit-exact ULP=0 checks (${canonRecs} canonical DQ8 vectors)` + (c11e ? ' (vs C11 wasm_simd128 + JS ref)' : ' (vs JS ref)'));

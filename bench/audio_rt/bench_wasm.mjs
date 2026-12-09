// bench/audio_rt/bench_wasm.mjs -- V8 (Node) and JavaScriptCore (Bun) matched-algorithm parity gate
// & interleaved engine benchmark comparing Alien direct wasm32 SIMD128 (unshared & shared) against
// LLVM clang++ --target=wasm32 -msimd128 -O3 C++ scalar and <wasm_simd128.h> intrinsics arms
// on W1 (biquad8), W2 (svf16), W3 (synth64), and W6 (comp_lim) (design §10.2, §10.3, §10.5).
import fs from "node:fs";

const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;

function fail(msg) {
  console.error(`[FAIL] ${engine}: ${msg}`);
  process.exit(1);
}

// Wrap a zero-relocation freestanding LLVM wasm32 `.o` file by synthesizing its Export section from the
// `linking` symbol table so it instantiates directly without requiring an external `wasm-ld` binary.
// Fails closed on malformed headers, truncated LEB128/sections, ANY `reloc.*` custom section,
// duplicate sections, unexpected section IDs, or non-`env.__linear_memory` imports.
function wrapWasmObject(objBytes) {
  if (objBytes.length < 8 ||
      objBytes[0] !== 0x00 || objBytes[1] !== 0x61 || objBytes[2] !== 0x73 || objBytes[3] !== 0x6d ||
      objBytes[4] !== 0x01 || objBytes[5] !== 0x00 || objBytes[6] !== 0x00 || objBytes[7] !== 0x00) {
    fail("C++ wasm32 object has invalid Wasm magic or version");
  }
  let p = 8;
  const u8 = (lim) => {
    if (p >= lim) fail("truncated C++ wasm32 object");
    return objBytes[p++];
  };
  const u32 = (lim) => {
    let r = 0, s = 0;
    for (let i = 0; i < 5; i++) {
      const x = u8(lim);
      if (i === 4 && (x & 0xF0) !== 0) fail("out-of-range 5th byte in ULEB32");
      r |= (x & 127) << s;
      if (!(x & 128)) return r >>> 0;
      s += 7;
    }
    fail("overlong LEB128 in C++ wasm32 object");
  };
  const readStr = (lim) => {
    const nl = u32(lim);
    if (p + nl > lim) fail("truncated string in C++ wasm32 object");
    const s = new TextDecoder().decode(objBytes.subarray(p, p + nl));
    p += nl;
    return s;
  };
  const encU32 = (v) => {
    const out = [];
    do {
      let x = v & 127;
      v >>>= 7;
      if (v) x |= 128;
      out.push(x);
    } while (v);
    return out;
  };
  const allowedIds = new Set([1, 2, 3, 10]);
  const secs = new Map();
  const exps = [];
  let sawLinking = false;
  while (p < objBytes.length) {
    const id = u8(objBytes.length);
    const sz = u32(objBytes.length);
    const start = p;
    const end = p + sz;
    if (end > objBytes.length) fail(`truncated section ${id} in C++ wasm32 object`);
    if (id === 0) {
      const name = readStr(end);
      if (name.startsWith("reloc.")) {
        fail(`C++ wasm32 comparator object unexpectedly contains ${name} relocations`);
      }
      if (name === "linking") {
        if (sawLinking) fail("duplicate linking custom section in C++ wasm32 object");
        sawLinking = true;
        const ver = u32(end);
        if (ver !== 2) fail(`unsupported linking metadata version ${ver}`);
        let sawSymtab = false;
        while (p < end) {
          const subId = u8(end);
          const subSz = u32(end);
          const subEnd = p + subSz;
          if (subEnd > end) fail("truncated linking subsection");
          if (subId === 6) fail("unexpected WASM_INIT_FUNCS static constructors in C++ wasm32 object");
          if (subId === 8) {
            if (sawSymtab) fail("duplicate WASM_SYMBOL_TABLE subsection");
            sawSymtab = true;
            const cnt = u32(subEnd);
            for (let i = 0; i < cnt; i++) {
              const kind = u8(subEnd);
              const flags = u32(subEnd);
              const isUndef = (flags & 0x10) !== 0;
              const explicitName = (flags & 0x40) !== 0;
              if (kind === 0) { // SYMTAB_FUNCTION
                const idx = u32(subEnd);
                const sname = (!isUndef || explicitName) ? readStr(subEnd) : "";
                if (!isUndef && sname && (flags & 2) === 0) exps.push({ name: sname, idx });
              } else if (kind === 1) { // SYMTAB_DATA
                readStr(subEnd);
                if (!isUndef) { u32(subEnd); u32(subEnd); u32(subEnd); }
              } else if (kind === 2 || kind === 4 || kind === 5) { // GLOBAL/EVENT/TABLE
                u32(subEnd);
                if (!isUndef || explicitName) readStr(subEnd);
              } else if (kind === 3) { // SYMTAB_SECTION
                u32(subEnd);
              } else {
                fail(`unsupported wasm symbol kind ${kind}`);
              }
            }
            if (p !== subEnd) fail("trailing garbage bytes in WASM_SYMBOL_TABLE subsection");
          }
          p = subEnd;
        }
      }
    } else {
      if (!allowedIds.has(id)) fail(`unexpected non-custom Wasm section ${id} in C++ object`);
      if (secs.has(id)) fail(`duplicate Wasm section ${id} in C++ object`);
      if (id === 2) {
        // Verify import section imports ONLY `env.__linear_memory`.
        const icnt = u32(end);
        for (let i = 0; i < icnt; i++) {
          const mod = readStr(end);
          const field = readStr(end);
          const kind = u8(end);
          if (mod !== "env" || field !== "__linear_memory" || kind !== 2) {
            fail(`unexpected C++ wasm32 import ${mod}.${field} (kind ${kind})`);
          }
          const limFlags = u8(end);
          u32(end);
          if (limFlags & 1) u32(end);
        }
      }
      secs.set(id, objBytes.subarray(start, end));
    }
    p = end;
  }
  if (!sawLinking || exps.length === 0) fail("C++ wasm32 object missing linking exports");
  const expBytes = [...encU32(exps.length)];
  const enc = new TextEncoder();
  for (const e of exps) {
    const nb = enc.encode(e.name);
    expBytes.push(...encU32(nb.length), ...nb, 0x00, ...encU32(e.idx));
  }
  const chunks = [new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00])];
  for (const id of [1, 2, 3]) {
    if (secs.has(id)) {
      const d = secs.get(id);
      chunks.push(new Uint8Array([id, ...encU32(d.length)]), d);
    }
  }
  chunks.push(new Uint8Array([7, ...encU32(expBytes.length), ...expBytes]));
  if (secs.has(10)) {
    const d = secs.get(10);
    chunks.push(new Uint8Array([10, ...encU32(d.length)]), d);
  }
  let tot = 0;
  for (const c of chunks) tot += c.length;
  const out = new Uint8Array(tot);
  let off = 0;
  for (const c of chunks) { out.set(c, off); off += c.length; }
  return out;
}

// Deterministic rational signal matching bench_native.c and run_bench.aln (no host libm drift vs audio_rt.sched).
function fillSignal(a, b) {
  for (let i = 0; i < 128; i++) {
    a[i] = Math.fround((((i * 5 + 1) % 16) - 7.5) * 0.1);
    b[i] = Math.fround((((i * 7 + 3) % 16) - 7.5) * 0.1);
  }
}

function checkBits(tag, aF32, bF32) {
  const au = new Uint32Array(aF32.buffer, aF32.byteOffset, aF32.length);
  const bu = new Uint32Array(bF32.buffer, bF32.byteOffset, bF32.length);
  for (let i = 0; i < au.length; i++) {
    if (au[i] !== bu[i]) {
      fail(`parity ${tag}[${i}]: lhs=0x${au[i].toString(16)} (${aF32[i]}) rhs=0x${bu[i].toString(16)} (${bF32[i]})`);
    }
  }
}

function checkRefHex(tag, gotF32, wantHexArr) {
  if (!wantHexArr) fail(`missing golden ref key for ${tag}`);
  const gu = new Uint32Array(gotF32.buffer, gotF32.byteOffset, gotF32.length);
  if (gu.length !== wantHexArr.length) fail(`ref length mismatch for ${tag}`);
  for (let i = 0; i < gu.length; i++) {
    if (gu[i] !== wantHexArr[i]) {
      fail(`ref_parity ${tag}[${i}]: got=0x${gu[i].toString(16)} want_sched=0x${wantHexArr[i].toString(16)}`);
    }
  }
}

function loadRefs(path) {
  if (!path) return null;
  const map = new Map();
  const hexRe = /^[0-9a-fA-F]{8}$/;
  for (const line of fs.readFileSync(path, "utf8").trim().split(/\r?\n/)) {
    const parts = line.trim().split(/\s+/);
    if (parts.length !== 129) fail(`malformed ref line for ${parts[0]}`);
    const vals = parts.slice(1).map((h) => {
      if (!hexRe.test(h)) fail(`invalid hex word '${h}' in ref line ${parts[0]}`);
      return parseInt(h, 16) >>> 0;
    });
    map.set(parts[0], vals);
  }
  return map;
}

function summarize(arr) {
  const s = Array.from(arr).sort((x, y) => x - y);
  const n = s.length;
  const med = s[n >> 1];
  const p99 = s[Math.floor((n - 1) * 0.99)];
  const mx = s[n - 1];
  return {
    us_median: Number(med.toFixed(4)),
    batch_us_p99: Number(p99.toFixed(4)),
    batch_us_max: Number(mx.toFixed(4)),
    rtf: Number(((128 / 48000 * 1e6) / med).toFixed(1)),
  };
}

function loadAlien(path) {
  const bytes = fs.readFileSync(path);
  const inst = new WebAssembly.Instance(new WebAssembly.Module(bytes));
  const ex = inst.exports;
  if (ex.init(48000) !== 0) fail(`init failed for ${path}`);
  return { ex, bytesLen: bytes.length };
}

const specPath = process.argv[2];
const parseArgInt = (raw, def, lo, hi, name) => {
  if (raw === undefined) return def;
  if (!/^\d+$/.test(raw)) fail(`invalid ${name}: ${raw}`);
  const v = Number(raw);
  if (!Number.isSafeInteger(v) || v < lo || v > hi) fail(`out-of-range ${name}: ${raw} (expected ${lo}..${hi})`);
  return v;
};
const iters = parseArgInt(process.argv[3], 15000, 100, 10000000, "iters");
const warmup = parseArgInt(process.argv[4], 2000, 0, 1000000, "warmup");
const rounds = parseArgInt(process.argv[5], 3, 1, 20, "rounds");
if (!specPath) fail("usage: bench_wasm.mjs <spec.json> [iters] [warmup] [rounds]");
const spec = JSON.parse(fs.readFileSync(specPath, "utf8"));

const cppWasmBytes = wrapWasmObject(new Uint8Array(fs.readFileSync(spec.cpp_wasm_obj)));
const cppMem = new WebAssembly.Memory({ initial: 4, maximum: 4 });
const cppEx = new WebAssembly.Instance(new WebAssembly.Module(cppWasmBytes), {
  env: { __linear_memory: cppMem },
}).exports;
const cppF32 = new Float32Array(cppMem.buffer);

// Fixed non-overlapping C++ linear memory map inside cppMem (all 64-byte aligned):
const OFF_IN0 = 64, OFF_IN1 = 1024;
const OFF_OUT0S = 2048, OFF_OUT1S = 3072, OFF_OUT0V = 4096, OFF_OUT1V = 5120;
const OFF_W1_ST = 6144, OFF_W1_BK = 6400;
const OFF_W2_STS = 7168, OFF_W2_STV = 7424, OFF_W2_SC = 7680;
const OFF_W3_STS = 8192, OFF_W3_STV = 10240, OFF_W3_PS = 12288;
const OFF_W6_CST = 14336, OFF_W6_CDL0 = 14400, OFF_W6_CDL1 = 14592;
const OFF_W6_LST = 14784, OFF_W6_LDL0 = 14848, OFF_W6_LDL1 = 15040;
const OFF_W6_DC = 15232, OFF_W6_PS = 15296;

const in0 = new Float32Array(cppMem.buffer, OFF_IN0, 128);
const in1 = new Float32Array(cppMem.buffer, OFF_IN1, 128);
fillSignal(in0, in1);

// Init C++ comparator state/params identically to Alien kernels.
const lp = [0.015505288, 0.031010576, 0.015505288, -1.6299355, 0.69195665];
for (let s = 0; s < 8; s++) for (let k = 0; k < 5; k++) cppF32[(OFF_W1_BK >> 2) + s * 5 + k] = Math.fround(lp[k]);

const svfSc = [0.25, 0.3125, 0.375, 0.4375, 0.5, 0.5625, 0.625, 0.6875,
               0.75, 0.875, 1.0, 1.125, 1.25, 1.5, 1.75, 2.0];
for (let i = 0; i < 16; i++) cppF32[(OFF_W2_SC >> 2) + i] = Math.fround(svfSc[i]);

for (let i = 0; i < 64; i++) {
  const ph = Math.fround(i / 64.0);
  cppF32[(OFF_W3_STS >> 2) + i] = ph;
  cppF32[(OFF_W3_STV >> 2) + i] = ph;
  const oct = (i / 16) | 0;
  const om = oct === 0 ? 0.5 : (oct === 1 ? 1.0 : (oct === 2 ? 2.0 : 4.0));
  const step = 1.0 + (i % 16) * 0.0615;
  const det = 1.0 + i * 0.00037;
  cppF32[(OFF_W3_PS >> 2) + i] = Math.fround(0.00229167 * om * step * det);
  cppF32[(OFF_W3_PS >> 2) + 64 + i] = 1.0;
}
cppF32[(OFF_W3_PS >> 2) + 128] = Math.fround(0.25);
cppF32[(OFF_W3_PS >> 2) + 129] = Math.fround(0.8);
cppF32[(OFF_W3_PS >> 2) + 130] = Math.fround(0.01);
cppF32[(OFF_W3_PS >> 2) + 131] = Math.fround(0.002);
cppF32[(OFF_W3_PS >> 2) + 132] = Math.fround(0.7);
cppF32[(OFF_W3_PS >> 2) + 133] = Math.fround(0.005);

const w6p = [0.25, 4.0, 0.9, 0.995, 1.5, 0.95, 0.995];
for (let i = 0; i < 7; i++) cppF32[(OFF_W6_PS >> 2) + i] = Math.fround(w6p[i]);

const w1U = loadAlien(spec.w1_u), w1S = loadAlien(spec.w1_s);
const w2U = loadAlien(spec.w2_u), w2S = loadAlien(spec.w2_s);
const w3U = loadAlien(spec.w3_u), w3S = loadAlien(spec.w3_s);
const w6U = loadAlien(spec.w6_u), w6S = loadAlien(spec.w6_s);

function bindIo(a, nIn, nOut) {
  const buf = a.ex.memory.buffer;
  const ins = [], outs = [];
  for (let i = 0; i < nIn; i++) ins.push(new Float32Array(buf, a.ex.io_in_offset(i), 128));
  for (let i = 0; i < nOut; i++) outs.push(new Float32Array(buf, a.ex.io_out_offset(i), 128));
  return { ins, outs };
}

const io1U = bindIo(w1U, 2, 2), io1S = bindIo(w1S, 2, 2);
const io2U = bindIo(w2U, 1, 1), io2S = bindIo(w2S, 1, 1);
const io3U = bindIo(w3U, 0, 2), io3S = bindIo(w3S, 0, 2);
const io6U = bindIo(w6U, 2, 2), io6S = bindIo(w6S, 2, 2);

io1U.ins[0].set(in0); io1U.ins[1].set(in1); io1S.ins[0].set(in0); io1S.ins[1].set(in1);
io2U.ins[0].set(in0); io2S.ins[0].set(in0);
io6U.ins[0].set(in0); io6U.ins[1].set(in1); io6S.ins[0].set(in0); io6S.ins[1].set(in1);

const out0S = new Float32Array(cppMem.buffer, OFF_OUT0S, 128);
const out1S = new Float32Array(cppMem.buffer, OFF_OUT1S, 128);
const out0V = new Float32Array(cppMem.buffer, OFF_OUT0V, 128);
const out1V = new Float32Array(cppMem.buffer, OFF_OUT1V, 128);

// ==================== BIT-EXACT PARITY GATE (ALL 4 BLOCKS = 512 FRAMES) ====================
const refs = loadRefs(spec.refs_path || null);
for (let t = 0; t < 4; t++) {
  if (w1U.ex.process(128) !== 0 || w1S.ex.process(128) !== 0) fail("W1 process status != 0");
  cppEx.cpp_w1_biquad8_scalar(OFF_W1_ST, OFF_W1_BK, OFF_IN0, OFF_IN1, OFF_OUT0S, OFF_OUT1S, 128);
  checkBits("W1.u.L", io1U.outs[0], out0S); checkBits("W1.u.R", io1U.outs[1], out1S);
  checkBits("W1.s.L", io1S.outs[0], out0S); checkBits("W1.s.R", io1S.outs[1], out1S);
  if (refs) {
    checkRefHex(`W1.L.sched[${t}]`, io1U.outs[0], refs.get(`W1_L_${t}`));
    checkRefHex(`W1.R.sched[${t}]`, io1U.outs[1], refs.get(`W1_R_${t}`));
  }

  if (w2U.ex.process(128) !== 0 || w2S.ex.process(128) !== 0) fail("W2 process status != 0");
  cppEx.cpp_w2_svf16_scalar(OFF_W2_STS, OFF_W2_SC, OFF_IN0, OFF_OUT0S, Math.fround(0.15), Math.fround(1.4142135), 128);
  cppEx.cpp_w2_svf16_simd(OFF_W2_STV, OFF_W2_SC, OFF_IN0, OFF_OUT0V, Math.fround(0.15), Math.fround(1.4142135), 128);
  checkBits("W2.scalar", io2U.outs[0], out0S); checkBits("W2.simd", io2U.outs[0], out0V);
  checkBits("W2.shared", io2S.outs[0], out0V);
  if (refs) checkRefHex(`W2.sched[${t}]`, io2U.outs[0], refs.get(`W2_O_${t}`));

  if (w3U.ex.process(128) !== 0 || w3S.ex.process(128) !== 0) fail("W3 process status != 0");
  cppEx.cpp_w3_synth64_scalar(OFF_W3_STS, OFF_W3_PS, OFF_OUT0S, OFF_OUT1S, 128);
  cppEx.cpp_w3_synth64_simd(OFF_W3_STV, OFF_W3_PS, OFF_OUT0V, OFF_OUT1V, 128);
  checkBits("W3.scalar.L", io3U.outs[0], out0S); checkBits("W3.scalar.R", io3U.outs[1], out1S);
  checkBits("W3.simd.L", io3U.outs[0], out0V); checkBits("W3.simd.R", io3U.outs[1], out1V);
  checkBits("W3.shared.L", io3S.outs[0], out0V); checkBits("W3.shared.R", io3S.outs[1], out1V);
  if (refs) {
    checkRefHex(`W3.L.sched[${t}]`, io3U.outs[0], refs.get(`W3_L_${t}`));
    checkRefHex(`W3.R.sched[${t}]`, io3U.outs[1], refs.get(`W3_R_${t}`));
  }

  if (w6U.ex.process(128) !== 0 || w6S.ex.process(128) !== 0) fail("W6 process status != 0");
  cppEx.cpp_w6_comp_lim_scalar(OFF_W6_CST, OFF_W6_CDL0, OFF_W6_CDL1, OFF_W6_LST, OFF_W6_LDL0, OFF_W6_LDL1,
                               OFF_W6_DC, OFF_W6_PS, OFF_IN0, OFF_IN1, OFF_OUT0S, OFF_OUT1S, 128);
  checkBits("W6.u.L", io6U.outs[0], out0S); checkBits("W6.u.R", io6U.outs[1], out1S);
  checkBits("W6.s.L", io6S.outs[0], out0S); checkBits("W6.s.R", io6S.outs[1], out1S);
  if (refs) {
    checkRefHex(`W6.L.sched[${t}]`, io6U.outs[0], refs.get(`W6_L_${t}`));
    checkRefHex(`W6.R.sched[${t}]`, io6U.outs[1], refs.get(`W6_R_${t}`));
  }
}

// ==================== INTERLEAVED BENCHMARK ====================
const batch = iters < 1000 ? 10 : 64;
const nBlocks = Math.max(10, Math.floor(iters / batch));

function runGroup(workload, arms, bSize, warmN) {
  for (let w = 0; w < warmN; w++) {
    for (const a of arms) {
      const r = a.fn();
      if (a.checkRc && r !== 0) fail(`${workload} ${a.name} warmup rc=${r}`);
    }
  }
  const samps = arms.map(() => new Float64Array(nBlocks * rounds));
  for (let r = 0; r < rounds; r++) {
    for (let b = 0; b < nBlocks; b++) {
      const idx = r * nBlocks + b;
      for (let ai = 0; ai < arms.length; ai++) {
        const a = arms[ai];
        const fn = a.fn;
        let rc = 0;
        const t0 = performance.now();
        if (a.checkRc) {
          for (let k = 0; k < bSize; k++) rc |= fn();
        } else {
          for (let k = 0; k < bSize; k++) fn();
        }
        samps[ai][idx] = ((performance.now() - t0) * 1000.0) / bSize;
        if (a.checkRc && rc !== 0) fail(`${workload} ${a.name} timed rc=${rc}`);
      }
    }
  }
  return arms.map((a, i) => ({
    workload,
    arm: a.name,
    cohort: a.cohort,
    boundary: a.boundary,
    calls_per_round: nBlocks * bSize,
    warmup_calls: warmN,
    batch_size: bSize,
    ...(a.bytes != null ? { wasm_bytes: a.bytes } : {}),
    ...summarize(samps[i]),
  }));
}

const results = [
  ...runGroup("W1_biquad8", [
    { name: "alien_wasm_unshared", cohort: "matched_full_abi", boundary: "full_abi_wasm_with_xfade_hist", checkRc: true, bytes: w1U.bytesLen, fn: () => w1U.ex.process(128) },
    { name: "alien_wasm_shared", cohort: "matched_full_abi", boundary: "full_abi_wasm_with_xfade_hist", checkRc: true, bytes: w1S.bytesLen, fn: () => w1S.ex.process(128) },
    { name: "cpp_wasm_scalar", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w1_biquad8_scalar(OFF_W1_ST, OFF_W1_BK, OFF_IN0, OFF_IN1, OFF_OUT0S, OFF_OUT1S, 128) },
  ], batch, warmup),
  ...runGroup("W2_svf16", [
    { name: "alien_wasm_unshared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w2U.bytesLen, fn: () => w2U.ex.process(128) },
    { name: "alien_wasm_shared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w2S.bytesLen, fn: () => w2S.ex.process(128) },
    { name: "cpp_wasm_scalar", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w2_svf16_scalar(OFF_W2_STS, OFF_W2_SC, OFF_IN0, OFF_OUT0S, 0.15, 1.4142135, 128) },
    { name: "cpp_wasm_simd128", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w2_svf16_simd(OFF_W2_STV, OFF_W2_SC, OFF_IN0, OFF_OUT0V, 0.15, 1.4142135, 128) },
  ], batch, warmup),
  ...runGroup("W3_synth64", [
    { name: "alien_wasm_unshared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w3U.bytesLen, fn: () => w3U.ex.process(128) },
    { name: "alien_wasm_shared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w3S.bytesLen, fn: () => w3S.ex.process(128) },
    { name: "cpp_wasm_scalar", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w3_synth64_scalar(OFF_W3_STS, OFF_W3_PS, OFF_OUT0S, OFF_OUT1S, 128) },
    { name: "cpp_wasm_simd128", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w3_synth64_simd(OFF_W3_STV, OFF_W3_PS, OFF_OUT0V, OFF_OUT1V, 128) },
  ], Math.max(2, batch >> 2), Math.floor(warmup / 4)),
  ...runGroup("W6_comp_lim", [
    { name: "alien_wasm_unshared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w6U.bytesLen, fn: () => w6U.ex.process(128) },
    { name: "alien_wasm_shared", cohort: "matched_full_abi", boundary: "full_abi_wasm", checkRc: true, bytes: w6S.bytesLen, fn: () => w6S.ex.process(128) },
    { name: "cpp_wasm_scalar", cohort: "matched_dsp_bare", boundary: "dsp_kernel_only", checkRc: false, bytes: null, fn: () => cppEx.cpp_w6_comp_lim_scalar(OFF_W6_CST, OFF_W6_CDL0, OFF_W6_CDL1, OFF_W6_LST, OFF_W6_LDL0, OFF_W6_LDL1, OFF_W6_DC, OFF_W6_PS, OFF_IN0, OFF_IN1, OFF_OUT0S, OFF_OUT1S, 128) },
  ], batch, warmup),
];

console.log(JSON.stringify({
  engine,
  tier: "LINUX_ENGINE",
  parity: "BIT_EXACT_0ULP",
  ref_verified: refs !== null,
  ref_frames: 512,
  cpp_wasm_bundle_bytes: cppWasmBytes.length,
  frames_per_call: 128,
  sample_rate: 48000,
  rounds,
  results,
}, null, 2));

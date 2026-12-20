// tests/ml_mobile/w7_wasm_shim.mjs -- Razor-thin Node/Bun Wasm32 instantiation & timing shim for tests/ml_mobile/w7_wasm_test.aln.
import fs from 'node:fs';

const [alienPath, c11Path, vecPath, extraPath, benchBinPath] = process.argv.slice(2);
const f32Buf = new ArrayBuffer(4), f32View = new Float32Array(f32Buf), u32View = new Uint32Array(f32Buf);
const f32Hex = (x) => { f32View[0] = Math.fround(x); return (u32View[0] >>> 0).toString(16).padStart(8, '0'); };
const hexBytes = (hex) => {
  if ((hex.length & 1) !== 0 || !/^[0-9a-fA-F]*$/.test(hex)) throw new Error(`invalid hex payload (len=${hex.length})`);
  const n = hex.length >>> 1, o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16); return o;
};
const put = (e, p, b) => new Uint8Array(e.memory.buffer, p, b.length).set(b);
const hrNs = () => process.hrtime.bigint();

const alienMod = new WebAssembly.Module(fs.readFileSync(alienPath));
const alienImps = WebAssembly.Module.imports(alienMod).length;
const ae = new WebAssembly.Instance(alienMod, {}).exports;
const initRc = ae.alien_lib_init ? ae.alien_lib_init() : 0;

let c11e = null, c11Imps = 0, c11HasFn = false, c11WPtr = 0, c11APtr = 0;
if (c11Path !== '-') {
  const c11Mod = new WebAssembly.Module(fs.readFileSync(c11Path));
  c11Imps = WebAssembly.Module.imports(c11Mod).length;
  c11e = new WebAssembly.Instance(c11Mod, {}).exports;
  c11HasFn = typeof c11e.ampk_dot_q8_0_a8_32_wasm === 'function';
  const curPages = c11e.memory.buffer.byteLength >>> 16;
  c11e.memory.grow(8);
  c11WPtr = curPages << 16;
  c11APtr = c11WPtr + 64 * 64 * 34 + 64;
}

const maxNbGuard = Number(ae.alien_q8_0_max_nb_i32());
const wPtr = ae.alien_wasm_alloc(Math.max(64 * 64 * 34, maxNbGuard * 34));
const aPtr = ae.alien_wasm_alloc(Math.max(128 * 36, maxNbGuard * 36));
const outPtr = ae.alien_wasm_alloc(64 * 4);

const evalRow = (w, a, nb) => {
  put(ae, wPtr, w); put(ae, aPtr, a);
  const out = [
    f32Hex(ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(nb))),
    f32Hex(ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(nb))),
    f32Hex(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb))),
  ];
  if (c11e) { put(c11e, c11WPtr, w); put(c11e, c11APtr, a); out.push(f32Hex(c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr, c11APtr, nb))); }
  return out;
};
const evalGemv = (w, a, m, nb) => {
  put(ae, wPtr, w); put(ae, aPtr, a);
  const res = [];
  for (const fn of [ae.alien_q8_0_gemv, ae.alien_q8_0_gemv_nocopy]) {
    const rc = Number(fn(wPtr, aPtr, BigInt(m), BigInt(nb), outPtr));
    const dv = new DataView(ae.memory.buffer, outPtr, m * 4), rows = [];
    for (let r = 0; r < m; r++) rows.push((dv.getUint32(r * 4, true) >>> 0).toString(16).padStart(8, '0'));
    res.push([rc, rows]);
  }
  return res;
};

const canon = [];
const vLines = fs.readFileSync(vecPath, 'utf8').trim().split(/\r?\n/);
for (let i = 1; i < vLines.length; i++) {
  const p = vLines[i].trim().split(/\s+/);
  const nb = Number(p[1]), w = hexBytes(p[2]), a = hexBytes(p[3]);
  canon.push([evalRow(w, a, nb), evalGemv(w, a, 1, nb)]);
}

const rows = {}, nans = {}, gemvs = {};
let guard = null, benchMeta = null;
for (const raw of fs.readFileSync(extraPath, 'utf8').trim().split(/\r?\n/)) {
  const p = raw.trim().split(/\s+/);
  if (p[0] === 'ROW') rows[p[1]] = evalRow(hexBytes(p[3]), hexBytes(p[4]), Number(p[2]));
  else if (p[0] === 'NAN') nans[p[1]] = evalRow(hexBytes(p[3]), hexBytes(p[4]), Number(p[2]));
  else if (p[0] === 'GEMV') gemvs[p[1]] = evalGemv(hexBytes(p[4]), hexBytes(p[5]), Number(p[2]), Number(p[3]));
  else if (p[0] === 'GUARD') {
    const nb = Number(p[1]), wMax = hexBytes(p[2]), aMax = hexBytes(p[3]);
    const g0 = f32Hex(ae.alien_q8_0_dot_row(wPtr, aPtr, 0n));
    const g1 = Number(ae.alien_q8_0_gemv(wPtr, aPtr, 0n, 1n, outPtr));
    const g2 = Number(ae.alien_q8_0_gemv(wPtr, aPtr, 4n, 1n, 0));
    const mem0 = ae.memory.buffer.byteLength;
    put(ae, wPtr, wMax); put(ae, aPtr, aMax);
    const gMax = f32Hex(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb)));
    const gOver = f32Hex(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, BigInt(nb + 1)));
    const gHuge = f32Hex(ae.alien_q8_0_dot_row_i32(wPtr, aPtr, 50000n));
    guard = { nb, g0, g1, g2, gMax, gOver, gHuge, memEq: ae.memory.buffer.byteLength === mem0 };
  } else if (p[0] === 'BENCH') {
    benchMeta = { m: Number(p[1]), mi32: Number(p[2]), nb: Number(p[3]), rowVals: p[4].split(',').map((h) => { if (!/^[0-9a-fA-F]{8}$/.test(h)) throw new Error(`invalid BENCH hex: ${h}`); u32View[0] = parseInt(h, 16) >>> 0; return f32View[0]; }) };
  }
}

const { m: benchM, mi32: benchMI32, nb: benchNb, rowVals } = benchMeta;
const rowBytes = benchNb * 34, wantBenchBytes = benchM * rowBytes + benchNb * 36;
const rawBench = fs.readFileSync(benchBinPath);
const bw = rawBench.subarray(0, benchM * rowBytes), ba = rawBench.subarray(benchM * rowBytes, wantBenchBytes), bwRow = bw.subarray(0, rowBytes);
put(ae, wPtr, bw); put(ae, aPtr, ba);

const benches = [], addB = (name, ns, iters) => benches.push([name, String(ns), iters]);
const noopIters = 100000, dotIters = 2000, gemvIters = 50;
let sink = 0n, t0 = hrNs();
for (let i = 0; i < noopIters; i++) sink += ae.alien_q8_0_noop(BigInt(i));
addB('wasm_call_crossing_noop', hrNs() - t0, noopIters);

t0 = hrNs();
for (let i = 0; i < dotIters; i++) { put(ae, wPtr, bwRow); put(ae, aPtr, ba); }
addB('wasm_host_to_linear_copy_k2048', hrNs() - t0, dotIters);

t0 = hrNs();
for (let i = 0; i < dotIters; i++) sink += ae.alien_q8_0_copy_only(wPtr + (i % benchM) * rowBytes, aPtr, BigInt(benchNb));
addB('wasm_alien_internal_copy_k2048', hrNs() - t0, dotIters);

let wantSum = 0.0, wantSumI32 = 0.0;
for (let i = 0; i < dotIters; i++) { wantSum += rowVals[i % benchM]; wantSumI32 += rowVals[i % benchMI32]; }
let c11SumOk = true;
if (c11e) {
  put(c11e, c11WPtr, bw); put(c11e, c11APtr, ba);
  t0 = hrNs(); let cSum = 0.0;
  for (let i = 0; i < dotIters; i++) cSum += c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr + (i % benchM) * rowBytes, c11APtr, benchNb);
  addB('wasm_c11_simd128_dot_k2048', hrNs() - t0, dotIters);
  c11SumOk = cSum === wantSum;
}

t0 = hrNs(); const ru8 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), BigInt(dotIters), 0n);
addB('wasm_alien_resident_u8_dot_k2048', hrNs() - t0, dotIters);
t0 = hrNs(); const ri32 = ae.alien_q8_0_bench_resident(wPtr, aPtr, BigInt(benchMI32), BigInt(benchNb), BigInt(dotIters), 1n);
addB('wasm_alien_resident_i32_simd_dot_k2048', hrNs() - t0, dotIters);

const memWarm = ae.memory.buffer.byteLength;
t0 = hrNs(); let re2e = 0.0;
for (let i = 0; i < dotIters; i++) { const ro = (i % benchM) * rowBytes; put(ae, wPtr, bw.subarray(ro, ro + rowBytes)); put(ae, aPtr, ba); re2e += ae.alien_q8_0_dot_row(wPtr, aPtr, BigInt(benchNb)); }
addB('wasm_alien_e2e_copy_dot_k2048', hrNs() - t0, dotIters);
const memDotEq = ae.memory.buffer.byteLength === memWarm;

t0 = hrNs(); let rnc = 0.0;
for (let i = 0; i < dotIters; i++) { const ro = (i % benchM) * rowBytes; put(ae, wPtr, bw.subarray(ro, ro + rowBytes)); put(ae, aPtr, ba); rnc += ae.alien_q8_0_dot_row_nocopy(wPtr, aPtr, BigInt(benchNb)); }
addB('wasm_alien_e2e_nocopy_dot_k2048', hrNs() - t0, dotIters);

if (c11e) {
  t0 = hrNs();
  for (let it = 0; it < gemvIters; it++) for (let r = 0; r < benchM; r++) c11e.ampk_dot_q8_0_a8_32_wasm(c11WPtr + r * rowBytes, c11APtr, benchNb);
  addB('wasm_c11_simd128_gemv_64x2048', hrNs() - t0, gemvIters);
}
put(ae, wPtr, bw); put(ae, aPtr, ba);
t0 = hrNs(); ae.alien_q8_0_bench_gemv_resident(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), BigInt(gemvIters), outPtr);
addB('wasm_alien_resident_gemv_64x2048', hrNs() - t0, gemvIters);
t0 = hrNs();
for (let it = 0; it < gemvIters; it++) { put(ae, wPtr, bw); put(ae, aPtr, ba); ae.alien_q8_0_gemv(wPtr, aPtr, BigInt(benchM), BigInt(benchNb), outPtr); }
addB('wasm_alien_e2e_copy_gemv_64x2048', hrNs() - t0, gemvIters);

const zOut = new Uint32Array(ae.memory.buffer, outPtr, 4); zOut.fill(0xbf800000);
const zRc = Number(ae.alien_q8_0_gemv_nocopy(wPtr, aPtr, 3n, 0n, outPtr));
const zWords = Array.from(zOut).map((u) => (u >>> 0).toString(16).padStart(8, '0'));
put(ae, wPtr, bw); put(ae, aPtr, ba);
let wantWrap3 = 0.0; for (let i = 0; i < 7; i++) wantWrap3 += rowVals[i % 3];
const wrapOk = [0n, 1n, 2n].every((md) => ae.alien_q8_0_bench_resident(wPtr, aPtr, 3n, BigInt(benchNb), 7n, md) === wantWrap3);
const memStress0 = ae.memory.buffer.byteLength;
for (const md of [0n, 1n, 2n]) ae.alien_q8_0_bench_resident(wPtr, aPtr, 3n, 1n, 2000n, md);
const memStressEq = ae.memory.buffer.byteLength === memStress0;

ae.alien_wasm_free(outPtr); ae.alien_wasm_free(aPtr); ae.alien_wasm_free(wPtr);
if (ae.alien_lib_shutdown) ae.alien_lib_shutdown();
void sink;

process.stdout.write(JSON.stringify({
  alienImps, initRc, c11Imps, c11HasFn, maxNbGuard, ptrsOk: wPtr !== 0 && aPtr !== 0 && outPtr !== 0,
  canon, rows, nans, gemvs, guard, benches, c11SumOk,
  sumsOk: ru8 === wantSum && ri32 === wantSumI32 && re2e === wantSum && rnc === wantSum,
  memDotEq, zRc, zWords, wrapOk, memStressEq,
}) + '\n');

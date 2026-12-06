'use strict';
// Clean Node.js Float64Array benchmark baseline for FFT, RFFT, 2D-FFT, GEMM, LU, Cholesky, QR.
const { performance } = require('perf_hooks');

function genVec(n, seed) {
  const out = new Float64Array(n);
  let s = seed >>> 0;
  for (let i = 0; i < n; i++) {
    s = (Math.imul(s, 1103515245) + 12345) & 0x7fffffff;
    out[i] = (s % 20000) / 10000.0 - 1.0;
  }
  return out;
}

function makePlan(n) {
  const twRe = new Float64Array(n);
  const twIm = new Float64Array(n);
  const bitrev = new Int32Array(n);
  let bits = 0;
  for (let t = n; t > 1; t >>= 1) bits++;
  const step = (2.0 * Math.PI) / n;
  for (let i = 0; i < n; i++) {
    let r = 0, x = i;
    for (let b = 0; b < bits; b++) { r = (r << 1) | (x & 1); x >>= 1; }
    bitrev[i] = r;
    const ang = step * i;
    twRe[i] = Math.cos(ang);
    twIm[i] = -Math.sin(ang);
  }
  return { n, twRe, twIm, bitrev };
}

function fftExec(inRe, inIm, re, im, p, off = 0) {
  const n = p.n, br = p.bitrev, wre = p.twRe, wim = p.twIm;
  for (let i = 0; i < n; i++) {
    const bi = off + br[i];
    re[off + i] = inRe[bi];
    im[off + i] = inIm[bi];
  }
  for (let len = 2; len <= n; len <<= 1) {
    const half = len >> 1, step = n / len;
    for (let i = 0; i < n; i += len) {
      for (let j = 0; j < half; j++) {
        const ti = j * step;
        const wr = wre[ti], wi = wim[ti];
        const u = off + i + j, v = u + half;
        const vr = re[v], vi = im[v];
        const tr = vr * wr - vi * wi;
        const ti2 = vr * wi + vi * wr;
        const ur = re[u], ui = im[u];
        re[u] = ur + tr; im[u] = ui + ti2;
        re[v] = ur - tr; im[v] = ui - ti2;
      }
    }
  }
}

function rfftExec(x, ore, oim, halfPlan, rwRe, rwIm, zre, zim, fre, fim) {
  const n = x.length, m = n >> 1;
  for (let k = 0; k < m; k++) { zre[k] = x[2 * k]; zim[k] = x[2 * k + 1]; }
  fftExec(zre, zim, fre, fim, halfPlan, 0);
  ore[0] = fre[0] + fim[0]; oim[0] = 0.0;
  ore[m] = fre[0] - fim[0]; oim[m] = 0.0;
  for (let k = 1; k <= (m >> 1); k++) {
    const mk = m - k;
    const zr1 = fre[k], zi1 = fim[k], zr2 = fre[mk], zi2 = fim[mk];
    const er = 0.5 * (zr1 + zr2), ei = 0.5 * (zi1 - zi2);
    const or0 = 0.5 * (zi1 + zi2), oi0 = 0.5 * (zr2 - zr1);
    const wr = rwRe[k], wi = rwIm[k];
    const tr = wr * or0 - wi * oi0, ti = wr * oi0 + wi * or0;
    ore[k] = er + tr; oim[k] = ei + ti;
    ore[mk] = er - tr; oim[mk] = ti - ei;
  }
}

function fft2Exec(inRe, inIm, re, im, n, p, tre, tim, cr, ci, dr, di) {
  for (let r = 0; r < n; r++) fftExec(inRe, inIm, tre, tim, p, r * n);
  for (let c = 0; c < n; c++) {
    for (let r = 0; r < n; r++) { cr[r] = tre[r * n + c]; ci[r] = tim[r * n + c]; }
    fftExec(cr, ci, dr, di, p, 0);
    for (let r = 0; r < n; r++) { re[r * n + c] = dr[r]; im[r * n + c] = di[r]; }
  }
}

function gemmBlocked(a, b, c, n) {
  c.fill(0.0);
  const bs = 32;
  for (let ii = 0; ii < n; ii += bs) {
    const i1 = Math.min(ii + bs, n);
    for (let kk = 0; kk < n; kk += bs) {
      const k1 = Math.min(kk + bs, n);
      for (let jj = 0; jj < n; jj += bs) {
        const j1 = Math.min(jj + bs, n);
        for (let i = ii; i < i1; i++) {
          const ioff = i * n;
          for (let k = kk; k < k1; k++) {
            const aik = a[ioff + k], koff = k * n;
            for (let j = jj; j < j1; j++) c[ioff + j] += aik * b[koff + j];
          }
        }
      }
    }
  }
}

function luSolve(aIn, bIn, x, n, lu, piv) {
  lu.set(aIn);
  for (let i = 0; i < n; i++) piv[i] = i;
  for (let k = 0; k < n; k++) {
    let p = k, mx = Math.abs(lu[k * n + k]);
    for (let i = k + 1; i < n; i++) {
      const v = Math.abs(lu[i * n + k]);
      if (v > mx) { mx = v; p = i; }
    }
    if (p !== k) {
      const tp = piv[k]; piv[k] = piv[p]; piv[p] = tp;
      for (let j = 0; j < n; j++) {
        const tmp = lu[k * n + j]; lu[k * n + j] = lu[p * n + j]; lu[p * n + j] = tmp;
      }
    }
    const invPv = 1.0 / lu[k * n + k];
    for (let i = k + 1; i < n; i++) {
      const mult = lu[i * n + k] * invPv;
      lu[i * n + k] = mult;
      const ioff = i * n, koff = k * n;
      for (let j = k + 1; j < n; j++) lu[ioff + j] -= mult * lu[koff + j];
    }
  }
  for (let i = 0; i < n; i++) x[i] = bIn[piv[i]];
  for (let i = 0; i < n; i++) {
    let s = x[i]; const ioff = i * n;
    for (let j = 0; j < i; j++) s -= lu[ioff + j] * x[j];
    x[i] = s;
  }
  for (let i = n - 1; i >= 0; i--) {
    let s = x[i]; const ioff = i * n;
    for (let j = i + 1; j < n; j++) s -= lu[ioff + j] * x[j];
    x[i] = s / lu[ioff + i];
  }
}

function cholExec(a, l, n) {
  l.fill(0.0);
  for (let i = 0; i < n; i++) {
    const ioff = i * n;
    for (let j = 0; j < i; j++) {
      const joff = j * n;
      let s = 0.0;
      for (let k = 0; k < j; k++) s += l[ioff + k] * l[joff + k];
      l[ioff + j] = (a[ioff + j] - s) / l[joff + j];
    }
    let s = 0.0;
    for (let k = 0; k < i; k++) s += l[ioff + k] * l[ioff + k];
    l[ioff + i] = Math.sqrt(a[ioff + i] - s);
  }
}

function qrExec(aIn, q, r, n, v) {
  r.set(aIn); q.fill(0.0);
  for (let i = 0; i < n; i++) q[i * n + i] = 1.0;
  const w = new Float64Array(n);
  for (let k = 0; k < n; k++) {
    let ss = 0.0;
    for (let i = k; i < n; i++) { const val = r[i * n + k]; v[i] = val; ss += val * val; }
    const norm = Math.sqrt(ss), x0 = v[k], rkk = x0 < 0.0 ? norm : -norm;
    v[k] = x0 - rkk;
    let vss = 0.0;
    for (let i = k; i < n; i++) vss += v[i] * v[i];
    const beta = vss > 0.0 ? 2.0 / vss : 0.0;
    for (let j = k; j < n; j++) w[j] = 0.0;
    for (let i = k; i < n; i++) {
      const vi = v[i], ioff = i * n;
      for (let j = k; j < n; j++) w[j] += vi * r[ioff + j];
    }
    for (let i = k; i < n; i++) {
      const sc = beta * v[i], ioff = i * n;
      for (let j = k; j < n; j++) r[ioff + j] -= sc * w[j];
    }
    for (let j = 0; j < n; j++) {
      let dot = 0.0; const joff = j * n;
      for (let i = k; i < n; i++) dot += q[joff + i] * v[i];
      const sc = beta * dot;
      for (let i = k; i < n; i++) q[joff + i] -= sc * v[i];
    }
  }
}

const wl = process.argv[2] || 'fft_64k';
const reps = Math.max(1, parseInt(process.argv[3] || '3', 10));

if (wl === 'fft_64k' || wl === 'fft_1m') {
  const n = wl === 'fft_64k' ? 65536 : 1048576;
  const s1 = n === 65536 ? 101 : 103, s2 = n === 65536 ? 102 : 104;
  const ire = genVec(n, s1), iim = genVec(n, s2);
  const ore = new Float64Array(n), oim = new Float64Array(n);
  const p = makePlan(n);
  fftExec(ire, iim, ore, oim, p, 0);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) fftExec(ire, iim, ore, oim, p, 0);
  const ms = (performance.now() - t0) / reps;
  const ck = ore[0] + oim[0] + (ore[17] - oim[17]) + ore[n / 2] + ore[n - 1];
  let et = 0.0, ef = 0.0;
  for (let i = 0; i < n; i++) { et += ire[i]*ire[i] + iim[i]*iim[i]; ef += ore[i]*ore[i] + oim[i]*oim[i]; }
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${ck} RESIDUAL ${(Math.abs(et - ef / n) / et).toExponential(6)}`);
} else if (wl === 'rfft_1m') {
  const n = 1048576, m = n >> 1;
  const x = genVec(n, 105);
  const ore = new Float64Array(m + 1), oim = new Float64Array(m + 1);
  const zre = new Float64Array(m), zim = new Float64Array(m), fre = new Float64Array(m), fim = new Float64Array(m);
  const rwRe = new Float64Array(m + 1), rwIm = new Float64Array(m + 1);
  for (let k = 0; k <= m; k++) { const a = 2.0 * Math.PI * k / n; rwRe[k] = Math.cos(a); rwIm[k] = -Math.sin(a); }
  const p = makePlan(m);
  rfftExec(x, ore, oim, p, rwRe, rwIm, zre, zim, fre, fim);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) rfftExec(x, ore, oim, p, rwRe, rwIm, zre, zim, fre, fim);
  const ms = (performance.now() - t0) / reps;
  const ck = ore[0] + (ore[17] - oim[17]) + ore[m];
  let et = 0.0, ef = 0.0;
  for (let i = 0; i < n; i++) et += x[i] * x[i];
  for (let i = 0; i <= m; i++) ef += ore[i]*ore[i] + oim[i]*oim[i];
  ef = (2.0 * ef - ore[0]*ore[0] - ore[m]*ore[m]) / n;
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${ck} RESIDUAL ${(Math.abs(et - ef) / et).toExponential(6)}`);
} else if (wl === 'fft2_512') {
  const m = 512, tot = m * m;
  const ire = genVec(tot, 106), iim = genVec(tot, 107);
  const ore = new Float64Array(tot), oim = new Float64Array(tot), tre = new Float64Array(tot), tim = new Float64Array(tot);
  const cr = new Float64Array(m), ci = new Float64Array(m), dr = new Float64Array(m), di = new Float64Array(m);
  const p = makePlan(m);
  fft2Exec(ire, iim, ore, oim, m, p, tre, tim, cr, ci, dr, di);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) fft2Exec(ire, iim, ore, oim, m, p, tre, tim, cr, ci, dr, di);
  const ms = (performance.now() - t0) / reps;
  const ck = ore[0] + oim[0] + (ore[513] - oim[513]) + ore[tot - 1];
  let et = 0.0, ef = 0.0;
  for (let i = 0; i < tot; i++) { et += ire[i]*ire[i] + iim[i]*iim[i]; ef += ore[i]*ore[i] + oim[i]*oim[i]; }
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${ck} RESIDUAL ${(Math.abs(et - ef / tot) / et).toExponential(6)}`);
} else if (wl === 'gemm_256_1c' || wl === 'gemm_512_1c') {
  const n = wl.includes('256') ? 256 : 512;
  const s1 = n === 256 ? 201 : 203, s2 = n === 256 ? 202 : 204;
  const a = genVec(n * n, s1), b = genVec(n * n, s2), c = new Float64Array(n * n);
  gemmBlocked(a, b, c, n);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) gemmBlocked(a, b, c, n);
  const ms = (performance.now() - t0) / reps;
  let sum = 0.0; for (let i = 0; i < n * n; i++) sum += c[i];
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${sum + (c[0] - c[n * n - 1])} RESIDUAL 0.0`);
} else if (wl === 'lu_solve_256') {
  const n = 256;
  const a = genVec(n * n, 301), b = genVec(n, 302);
  const x = new Float64Array(n), lu = new Float64Array(n * n), piv = new Int32Array(n);
  luSolve(a, b, x, n, lu, piv);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) luSolve(a, b, x, n, lu, piv);
  const ms = (performance.now() - t0) / reps;
  let sum = 0.0, rn = 0.0, bn = 0.0;
  for (let i = 0; i < n; i++) {
    sum += x[i]; bn += b[i] * b[i];
    let ax = 0.0; for (let j = 0; j < n; j++) ax += a[i * n + j] * x[j];
    const d = ax - b[i]; rn += d * d;
  }
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${sum + x[0] - x[n - 1]} RESIDUAL ${Math.sqrt(rn / bn).toExponential(6)}`);
} else if (wl === 'chol_256') {
  const n = 256;
  const m = genVec(n * n, 401), mt = new Float64Array(n * n), spd = new Float64Array(n * n), l = new Float64Array(n * n);
  for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) mt[j * n + i] = m[i * n + j];
  gemmBlocked(mt, m, spd, n);
  for (let i = 0; i < n; i++) spd[i * n + i] += n;
  cholExec(spd, l, n);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) cholExec(spd, l, n);
  const ms = (performance.now() - t0) / reps;
  let sum = 0.0, rn = 0.0, an = 0.0;
  for (let i = 0; i < n * n; i++) { sum += l[i]; an += spd[i] * spd[i]; }
  for (let i = 0; i < n; i++) for (let j = 0; j < n; j++) {
    const lim = Math.min(i, j);
    let s = 0.0; for (let k = 0; k <= lim; k++) s += l[i * n + k] * l[j * n + k];
    const d = spd[i * n + j] - s; rn += d * d;
  }
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${sum + l[0] + l[n * n - 1]} RESIDUAL ${Math.sqrt(rn / an).toExponential(6)}`);
} else if (wl === 'qr_256') {
  const n = 256;
  const a = genVec(n * n, 501), q = new Float64Array(n * n), rm = new Float64Array(n * n), v = new Float64Array(n);
  qrExec(a, q, rm, n, v);
  const t0 = performance.now();
  for (let r = 0; r < reps; r++) qrExec(a, q, rm, n, v);
  const ms = (performance.now() - t0) / reps;
  let ck = 0.0, an = 0.0, rn = 0.0;
  for (let i = 0; i < n; i++) ck += Math.abs(rm[i * n + i]);
  const qrp = new Float64Array(n * n);
  gemmBlocked(q, rm, qrp, n);
  for (let i = 0; i < n * n; i++) { an += a[i] * a[i]; const d = a[i] - qrp[i]; rn += d * d; }
  console.log(`WORKLOAD ${wl} MS ${ms.toFixed(6)} CHECKSUM ${ck} RESIDUAL ${Math.sqrt(rn / an).toExponential(6)}`);
}

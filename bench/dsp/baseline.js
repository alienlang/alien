// bench/dsp/baseline.js -- Node (V8) baseline arm for bench/dsp: SOS IIR, direct FIR, FFT overlap-add convolution,
// and polyphase resampling + mel spectrogram (single-threaded; resmel8 is not run for Node).
// Usage: node baseline.js <iir|fir|fftconv|resmel> <data-dir> <reps>
// Same algorithms and inputs as bench/dsp/baseline.c; prints "RESULT <workload> <median-ms> <checksum>" and writes
// out_node_<workload>.bin.
'use strict';
const fs = require('fs');

function readF64(dir, name) {
  const b = fs.readFileSync(dir + '/' + name);
  return new Float64Array(b.buffer.slice(b.byteOffset, b.byteOffset + b.length));
}

function writeF64(dir, name, v) {
  fs.writeFileSync(dir + '/' + name, Buffer.from(v.buffer, v.byteOffset, v.length * 8));
}

function sosfilt(sos, x) {
  const y = Float64Array.from(x);
  for (let s = 0; s + 5 < sos.length; s += 6) {
    const b0 = sos[s], b1 = sos[s + 1], b2 = sos[s + 2], a1 = sos[s + 4], a2 = sos[s + 5];
    let z1 = 0, z2 = 0;
    for (let i = 0; i < y.length; i++) {
      const xi = y[i];
      const yi = b0 * xi + z1;
      z1 = b1 * xi - a1 * yi + z2;
      z2 = b2 * xi - a2 * yi;
      y[i] = yi;
    }
  }
  return y;
}

// Sum h[k] * x[j - k] for k in [k0, k1) with four accumulators (exp.dsp's summation order).
function dot4(h, x, j, k0, k1) {
  const cnt = k1 - k0;
  if (cnt <= 0) return 0;
  const k4 = k0 + (cnt - (cnt & 3));
  let s0 = 0, s1 = 0, s2 = 0, s3 = 0, k = k0;
  for (; k < k4; k += 4) {
    const jk = j - k;
    s0 += h[k] * x[jk];
    s1 += h[k + 1] * x[jk - 1];
    s2 += h[k + 2] * x[jk - 2];
    s3 += h[k + 3] * x[jk - 3];
  }
  for (; k < k1; k++) s0 += h[k] * x[j - k];
  return (s0 + s1) + (s2 + s3);
}

function firFilter(h, x) {
  const nt = h.length, y = new Float64Array(x.length);
  for (let j = 0; j < x.length; j++) y[j] = dot4(h, x, j, 0, j + 1 < nt ? j + 1 : nt);
  return y;
}

function makeFft(n) {
  const wr = new Float64Array(n >> 1), wi = new Float64Array(n >> 1), rev = new Int32Array(n);
  for (let k = 0; k < n / 2; k++) { wr[k] = Math.cos(-2 * Math.PI * k / n); wi[k] = Math.sin(-2 * Math.PI * k / n); }
  let bits = 0;
  while ((1 << bits) < n) bits++;
  for (let i = 0; i < n; i++) {
    let r = 0;
    for (let b = 0; b < bits; b++) r |= ((i >> b) & 1) << (bits - 1 - b);
    rev[i] = r;
  }
  return { n, wr, wi, rev };
}

function fftExec(p, re, im) {
  const n = p.n;
  for (let i = 0; i < n; i++) {
    const r = p.rev[i];
    if (r > i) { let t = re[i]; re[i] = re[r]; re[r] = t; t = im[i]; im[i] = im[r]; im[r] = t; }
  }
  for (let len = 2; len <= n; len <<= 1) {
    const half = len >> 1, step = n / len;
    for (let i = 0; i < n; i += len) {
      for (let k = 0; k < half; k++) {
        const wr = p.wr[k * step], wi = p.wi[k * step], a = i + k, b = a + half;
        const tr = re[b] * wr - im[b] * wi, ti = re[b] * wi + im[b] * wr;
        re[b] = re[a] - tr; im[b] = im[a] - ti;
        re[a] += tr; im[a] += ti;
      }
    }
  }
}

function makeRfft(n) {
  const cr = new Float64Array(n / 2 + 1), ci = new Float64Array(n / 2 + 1);
  for (let k = 0; k <= n / 2; k++) { cr[k] = Math.cos(-2 * Math.PI * k / n); ci[k] = Math.sin(-2 * Math.PI * k / n); }
  return { n, half: makeFft(n / 2), cr, ci, zr: new Float64Array(n / 2), zi: new Float64Array(n / 2) };
}

function rfftForward(p, x, or, oi) {
  const m = p.n / 2, zr = p.zr, zi = p.zi;
  for (let k = 0; k < m; k++) { zr[k] = x[2 * k]; zi[k] = x[2 * k + 1]; }
  fftExec(p.half, zr, zi);
  or[0] = zr[0] + zi[0]; oi[0] = 0;
  or[m] = zr[0] - zi[0]; oi[m] = 0;
  for (let k = 1; k < m; k++) {
    const ar = zr[k], ai = zi[k], br = zr[m - k], bi = -zi[m - k];
    const er = 0.5 * (ar + br), ei = 0.5 * (ai + bi), odr = 0.5 * (ai - bi), odi = -0.5 * (ar - br);
    const wr = p.cr[k], wi = p.ci[k];
    or[k] = er + wr * odr - wi * odi;
    oi[k] = ei + wr * odi + wi * odr;
  }
}

function rfftInverse(p, sr, si, x) {
  const m = p.n / 2, zr = p.zr, zi = p.zi;
  for (let k = 0; k < m; k++) {
    const ar = sr[k], ai = si[k], br = sr[m - k], bi = -si[m - k];
    const er = 0.5 * (ar + br), ei = 0.5 * (ai + bi), dr = 0.5 * (ar - br), di = 0.5 * (ai - bi);
    const wr = p.cr[k], wi = -p.ci[k];
    const odr = dr * wr - di * wi, odi = dr * wi + di * wr;
    zr[k] = er - odi;
    zi[k] = -(ei + odr);
  }
  fftExec(p.half, zr, zi);
  const s = 1 / m;
  for (let k = 0; k < m; k++) { x[2 * k] = zr[k] * s; x[2 * k + 1] = -zi[k] * s; }
}

function fftConvolve(x, h) {
  const n = x.length, k = h.length;
  let m = 1;
  while (m < 4 * k) m <<= 1;
  const l = m - k + 1, total = n + k - 1, p = makeRfft(m);
  const buf = new Float64Array(m), hr = new Float64Array(m / 2 + 1), hi = new Float64Array(m / 2 + 1);
  const xr = new Float64Array(m / 2 + 1), xi = new Float64Array(m / 2 + 1), yb = new Float64Array(m);
  buf.set(h);
  rfftForward(p, buf, hr, hi);
  const y = new Float64Array(total);
  for (let start = 0; start < n; start += l) {
    const cnt = start + l < n ? l : n - start;
    buf.fill(0);
    buf.set(x.subarray(start, start + cnt));
    rfftForward(p, buf, xr, xi);
    for (let b = 0; b <= m / 2; b++) {
      const r = xr[b] * hr[b] - xi[b] * hi[b], i = xr[b] * hi[b] + xi[b] * hr[b];
      xr[b] = r; xi[b] = i;
    }
    rfftInverse(p, xr, xi, yb);
    const keep = start + m < total ? m : total - start;
    for (let i = 0; i < keep; i++) y[start + i] += yb[i];
  }
  return y;
}

function resmel(x, hp, win, fb, par) {
  const up = par[0], down = par[1], pre = par[2], nOut = par[3], nm = par[4], nIn = x.length;
  const ph = [];
  for (let p = 0; p < up; p++) {
    const a = [];
    for (let i = p; i < hp.length; i += up) a.push(hp[i]);
    ph.push(Float64Array.from(a));
  }
  const y = new Float64Array(nOut);
  for (let o = 0; o < nOut; o++) {
    const q = (o + pre) * down, ip = Math.floor(q / up), p = ph[q % up];
    const t0 = ip >= nIn ? ip - nIn + 1 : 0, tn = Math.min(ip + 1, p.length);
    y[o] = dot4(p, x, ip, t0, tn);
  }
  const nfft = win.length, pad = nfft / 2, nb = pad + 1;
  const sig = new Float64Array(nOut + 2 * pad);
  sig.set(y, pad);
  const frames = 1 + Math.floor((sig.length - nfft) / 512);
  const lo = new Int32Array(nm), hi = new Int32Array(nm);
  for (let m = 0; m < nm; m++) {
    let a = 0, z = nb - 1;
    while (a < nb && fb[m * nb + a] === 0) a++;
    while (z >= a && fb[m * nb + z] === 0) z--;
    lo[m] = a; hi[m] = Math.max(z + 1, a);
  }
  const out = new Float64Array(frames * nm), rp = makeRfft(nfft);
  const seg = new Float64Array(nfft), sr = new Float64Array(nb), si = new Float64Array(nb), pw = new Float64Array(nb);
  for (let f = 0; f < frames; f++) {
    const off = f * 512;
    for (let i = 0; i < nfft; i++) seg[i] = sig[off + i] * win[i];
    rfftForward(rp, seg, sr, si);
    for (let b = 0; b < nb; b++) pw[b] = sr[b] * sr[b] + si[b] * si[b];
    for (let m = 0; m < nm; m++) {
      let acc = 0;
      const base = m * nb;
      for (let b = lo[m]; b < hi[m]; b++) acc += fb[base + b] * pw[b];
      out[f * nm + m] = acc;
    }
  }
  return out;
}

function main() {
  const [wl, dir, repsArg] = process.argv.slice(2);
  const reps = Math.max(1, parseInt(repsArg || '1', 10));
  const x = readF64(dir, 'x.bin'), sos = readF64(dir, 'sos.bin'), fir = readF64(dir, 'fir.bin'), ir = readF64(dir, 'ir.bin');
  const hp = readF64(dir, 'hq.bin'), win = readF64(dir, 'win.bin'), fb = readF64(dir, 'melfb.bin');
  const par = Array.from(readF64(dir, 'params.bin'), (v) => Math.round(v));
  const times = [];
  let out = null;
  for (let rep = 0; rep <= reps; rep++) {
    const t0 = process.hrtime.bigint();
    if (wl === 'iir') out = sosfilt(sos, x);
    else if (wl === 'fir') out = firFilter(fir, x);
    else if (wl === 'fftconv') out = fftConvolve(x, ir);
    else if (wl === 'resmel') out = resmel(x, hp, win, fb, par);
    else { console.error('unknown workload ' + wl); process.exit(2); }
    if (rep > 0) times.push(Number(process.hrtime.bigint() - t0) / 1e6);
  }
  times.sort((a, b) => a - b);
  let sum = 0;
  for (let i = 0; i < out.length; i++) sum += out[i];
  writeF64(dir, 'out_node_' + wl + '.bin', out);
  console.log('RESULT ' + wl + ' ' + times[times.length >> 1].toFixed(3) + ' ' + sum);
}

main();

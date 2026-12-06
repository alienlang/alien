// bench/vision/vision_node.js -- Node.js V8 2048x2048 Computer Vision benchmark arm
// Implements the exact same algorithms as Alien, C, Go, and Python/NumPy with bit-exact checksum parity.
'use strict';

const W = 2048;
const H = 2048;
const NPIX = W * H;
const PI = 3.141592653589793;

function clampI(x, lo, hi) {
  return x < lo ? lo : (x > hi ? hi : x);
}

function roundU8(x) {
  if (!(x === x) || x <= 0.0) return 0;
  if (x >= 255.0) return 255;
  const v = (x + 0.5) | 0;
  return v < 0 ? 0 : (v > 255 ? 255 : v);
}

function fnv32U8(buf) {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < buf.length; i++) {
    h = Math.imul((h ^ buf[i]) >>> 0, 16777619) >>> 0;
  }
  return h;
}

function fnv32I32(buf) {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < buf.length; i++) {
    h = Math.imul((h ^ (buf[i] >>> 0)) >>> 0, 16777619) >>> 0;
  }
  return h;
}

function makeBenchImg() {
  const src = new Uint8Array(NPIX);
  let st = 20261206n;
  const A = 1103515245n, C = 12345n, M = 2147483647n;
  for (let y = 0; y < H; y++) {
    const ym = y & 255;
    const row = y * W;
    for (let x = 0; x < W; x++) {
      st = (st * A + C) & M;
      const noise = Number((st >> 16n) % 13n) - 6;
      const xm = x & 255;
      let base;
      if (xm >= 40 && xm < 140 && ym >= 40 && ym < 140) base = 220;
      else if (xm >= 160 && xm < 220 && ym >= 160 && ym < 220) base = 25;
      else base = 60 + (((x + y) * 110) >> 12);
      src[row + x] = clampI(base + noise, 0, 255);
    }
  }
  return src;
}

function buildGaussHalf(sigma) {
  const r = Math.max(1, Math.ceil(3.0 * sigma));
  const kh = new Float64Array(r + 1);
  const inv2s2 = -0.5 / (sigma * sigma);
  kh[0] = 1.0;
  let sum = 1.0;
  for (let j = 1; j <= r; j++) {
    const w = Math.exp(j * j * inv2s2);
    kh[j] = w;
    sum += 2.0 * w;
  }
  const inv = 1.0 / sum;
  for (let j = 0; j <= r; j++) kh[j] *= inv;
  return { kh, r };
}

function gaussBlurF64FromU8(src, tmp, dst, w, h, sigma) {
  const { kh, r } = buildGaussHalf(sigma);
  const k0 = kh[0];
  for (let y = 0; y < h; y++) {
    const ro = y * w;
    for (let x = 0; x < w; x++) {
      let acc = src[ro + x] * k0;
      for (let j = 1; j <= r; j++) {
        const xm = x - j < 0 ? 0 : x - j;
        const xp = x + j >= w ? w - 1 : x + j;
        acc += kh[j] * src[ro + xm];
        acc += kh[j] * src[ro + xp];
      }
      tmp[ro + x] = acc;
    }
  }
  for (let y = 0; y < h; y++) {
    const ro = y * w;
    for (let x = 0; x < w; x++) dst[ro + x] = tmp[ro + x] * k0;
    for (let j = 1; j <= r; j++) {
      const ym = y - j < 0 ? 0 : y - j;
      const yp = y + j >= h ? h - 1 : y + j;
      const rm = ym * w, rp = yp * w;
      const kj = kh[j];
      for (let x = 0; x < w; x++) {
        dst[ro + x] += kj * tmp[rm + x];
        dst[ro + x] += kj * tmp[rp + x];
      }
    }
  }
}

function gaussBlurF64Buf(src, tmp, dst, w, h, sigma) {
  const { kh, r } = buildGaussHalf(sigma);
  const k0 = kh[0];
  for (let y = 0; y < h; y++) {
    const ro = y * w;
    for (let x = 0; x < w; x++) {
      let acc = src[ro + x] * k0;
      for (let j = 1; j <= r; j++) {
        const xm = x - j < 0 ? 0 : x - j;
        const xp = x + j >= w ? w - 1 : x + j;
        acc += kh[j] * src[ro + xm];
        acc += kh[j] * src[ro + xp];
      }
      tmp[ro + x] = acc;
    }
  }
  for (let y = 0; y < h; y++) {
    const ro = y * w;
    for (let x = 0; x < w; x++) dst[ro + x] = tmp[ro + x] * k0;
    for (let j = 1; j <= r; j++) {
      const ym = y - j < 0 ? 0 : y - j;
      const yp = y + j >= h ? h - 1 : y + j;
      const rm = ym * w, rp = yp * w;
      const kj = kh[j];
      for (let x = 0; x < w; x++) {
        dst[ro + x] += kj * tmp[rm + x];
        dst[ro + x] += kj * tmp[rp + x];
      }
    }
  }
}

function runGauss(src, dst) {
  const tmp = new Float64Array(NPIX);
  const out = new Float64Array(NPIX);
  gaussBlurF64FromU8(src, tmp, out, W, H, 3.0);
  for (let i = 0; i < NPIX; i++) dst[i] = roundU8(out[i]);
}

function runCanny(src, edges) {
  const tmp = new Float64Array(NPIX);
  const blur = new Float64Array(NPIX);
  const m2 = new Float64Array(NPIX);
  const dir = new Uint8Array(NPIX);
  const stk = new Int32Array(NPIX);
  gaussBlurF64FromU8(src, tmp, blur, W, H, 1.4);
  for (let y = 1; y < H - 1; y++) {
    const r0 = (y - 1) * W, r1 = y * W, r2 = (y + 1) * W;
    for (let x = 1; x < W - 1; x++) {
      const gx = (blur[r0 + x + 1] - blur[r0 + x - 1]) + (blur[r2 + x + 1] - blur[r2 + x - 1]) + 2.0 * (blur[r1 + x + 1] - blur[r1 + x - 1]);
      const gy = (blur[r2 + x - 1] - blur[r0 + x - 1]) + (blur[r2 + x + 1] - blur[r0 + x + 1]) + 2.0 * (blur[r2 + x] - blur[r0 + x]);
      m2[r1 + x] = gx * gx + gy * gy;
      const ax = Math.abs(gx), ay = Math.abs(gy);
      let d;
      if (ay <= 0.41421356237309505 * ax) d = 0;
      else if (ay >= 2.414213562373095 * ax) d = 2;
      else if (gx * gy > 0.0) d = 1;
      else d = 3;
      dir[r1 + x] = d;
    }
  }
  edges.fill(0);
  const low2 = 35.0 * 35.0, high2 = 95.0 * 95.0;
  let sp = 0;
  for (let y = 1; y < H - 1; y++) {
    const r1 = y * W;
    for (let x = 1; x < W - 1; x++) {
      const c = r1 + x;
      const v = m2[c];
      if (v < low2) continue;
      const d = dir[c];
      let n1, n2;
      if (d === 0) { n1 = m2[c - 1]; n2 = m2[c + 1]; }
      else if (d === 1) { n1 = m2[c - W - 1]; n2 = m2[c + W + 1]; }
      else if (d === 2) { n1 = m2[c - W]; n2 = m2[c + W]; }
      else { n1 = m2[c - W + 1]; n2 = m2[c + W - 1]; }
      if (v >= n1 && v >= n2) {
        if (v >= high2) { edges[c] = 255; stk[sp++] = c; }
        else edges[c] = 128;
      }
    }
  }
  const offs = [-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1];
  while (sp > 0) {
    const idx = stk[--sp];
    const y = (idx / W) | 0, x = idx - y * W;
    if (x <= 0 || x >= W - 1 || y <= 0 || y >= H - 1) continue;
    for (let k = 0; k < 8; k++) {
      const nb = idx + offs[k];
      if (edges[nb] === 128) { edges[nb] = 255; stk[sp++] = nb; }
    }
  }
  for (let i = 0; i < NPIX; i++) if (edges[i] === 128) edges[i] = 0;
}

function sincPi(x) {
  const ax = Math.abs(x);
  if (ax < 1e-12) return 1.0;
  const px = PI * ax;
  return Math.sin(px) / px;
}

function lanczos3(x) {
  const ax = Math.abs(x);
  return ax < 3.0 ? sincPi(ax) * sincPi(ax * (1.0 / 3.0)) : 0.0;
}

function runLanczos(src, dst) {
  const dw = 1024, dh = 1024, maxTaps = 15;
  const ratio = 2.0, support = 6.0, invScale = 0.5;
  const lefts = new Int32Array(dw);
  const counts = new Int32Array(dw);
  const weights = new Float64Array(dw * maxTaps);
  for (let i = 0; i < dw; i++) {
    const center = (i + 0.5) * ratio - 0.5;
    const left = clampI(Math.floor(center - support), 0, W - 1);
    const right = clampI(Math.ceil(center + support), 0, W - 1);
    const cnt = Math.min(maxTaps, right - left + 1);
    lefts[i] = left;
    counts[i] = cnt;
    let sum = 0.0;
    const base = i * maxTaps;
    for (let k = 0; k < cnt; k++) {
      const wt = lanczos3(((left + k) - center) * invScale);
      weights[base + k] = wt;
      sum += wt;
    }
    const inv = 1.0 / sum;
    for (let k = 0; k < cnt; k++) weights[base + k] *= inv;
  }
  const tmp = new Float64Array(H * dw);
  for (let y = 0; y < H; y++) {
    const sro = y * W, tro = y * dw;
    for (let x = 0; x < dw; x++) {
      const l = lefts[x], cnt = counts[x], base = x * maxTaps;
      let acc = 0.0;
      for (let k = 0; k < cnt; k++) acc += weights[base + k] * src[sro + l + k];
      tmp[tro + x] = acc;
    }
  }
  const row = new Float64Array(dw);
  for (let y = 0; y < dh; y++) {
    const l = lefts[y], cnt = counts[y], base = y * maxTaps;
    row.fill(0.0);
    for (let k = 0; k < cnt; k++) {
      const tro = (l + k) * dw;
      const wv = weights[base + k];
      for (let x = 0; x < dw; x++) row[x] += wv * tmp[tro + x];
    }
    const dro = y * dw;
    for (let x = 0; x < dw; x++) dst[dro + x] = roundU8(row[x]);
  }
}

function ufUnion(parent, a, b) {
  while (a !== b) {
    const pa = parent[a], pb = parent[b];
    if (pa === a && pb === b) {
      if (a < b) parent[b] = a; else parent[a] = b;
      return;
    }
    if (pa !== a) { const gpa = parent[pa]; parent[a] = gpa; a = gpa; }
    else { const gpb = parent[pb]; parent[b] = gpb; b = gpb; }
  }
}

function runCcHarris(src) {
  const hist = new Int32Array(256);
  for (let i = 0; i < NPIX; i++) hist[src[i]]++;
  let sumAll = 0.0;
  for (let b = 0; b < 256; b++) sumAll += b * hist[b];
  let w0 = 0.0, sum0 = 0.0, bestVar = -1.0, otsu = 0;
  for (let t = 0; t < 256; t++) {
    w0 += hist[t];
    sum0 += t * hist[t];
    const w1 = NPIX - w0;
    if (w0 > 0.0 && w1 > 0.0) {
      const diff = sum0 / w0 - (sumAll - sum0) / w1;
      const vb = w0 * w1 * diff * diff;
      if (vb > bestVar) { bestVar = vb; otsu = t; }
    }
  }
  const labels = new Int32Array(NPIX);
  const parent = new Int32Array((NPIX >> 1) + 16);
  let nextId = 1;
  for (let y = 0; y < H; y++) {
    const row = y * W;
    for (let x = 0; x < W; x++) {
      const idx = row + x;
      if (src[idx] <= otsu) continue;
      const ll = x > 0 ? labels[idx - 1] : 0;
      const lu = y > 0 ? labels[idx - W] : 0;
      const lul = (y > 0 && x > 0) ? labels[idx - W - 1] : 0;
      const lur = (y > 0 && x + 1 < W) ? labels[idx - W + 1] : 0;
      const base = ll || lu || lul || lur;
      if (base === 0) {
        labels[idx] = nextId;
        parent[nextId] = nextId;
        nextId++;
      } else {
        if (lu && lu !== base) ufUnion(parent, base, lu);
        if (lul && lul !== base) ufUnion(parent, base, lul);
        if (lur && lur !== base) ufUnion(parent, base, lur);
        labels[idx] = base;
      }
    }
  }
  const remap = new Int32Array(nextId);
  let cnt = 0;
  for (let i = 1; i < nextId; i++) {
    if (parent[i] === i) remap[i] = ++cnt;
    else remap[i] = remap[parent[i]];
  }
  for (let i = 0; i < NPIX; i++) if (labels[i]) labels[i] = remap[labels[i]];
  const lh = fnv32I32(labels);

  const ixx = new Float64Array(NPIX);
  const iyy = new Float64Array(NPIX);
  const ixy = new Float64Array(NPIX);
  const tmp = new Float64Array(NPIX);
  const sxx = new Float64Array(NPIX);
  const syy = new Float64Array(NPIX);
  const sxy = new Float64Array(NPIX);
  const rmap = new Float64Array(NPIX);
  const sc = 4.901960784313726e-4;
  for (let y = 0; y < H; y++) {
    const ym = y > 0 ? y - 1 : 0, yp = y + 1 < H ? y + 1 : H - 1;
    const r0 = ym * W, r1 = y * W, r2 = yp * W;
    for (let x = 0; x < W; x++) {
      const xm = x > 0 ? x - 1 : 0, xp = x + 1 < W ? x + 1 : W - 1;
      const ix = ((src[r0 + xp] - src[r0 + xm]) + (src[r2 + xp] - src[r2 + xm]) + 2 * (src[r1 + xp] - src[r1 + xm])) * sc;
      const iy = ((src[r2 + xm] - src[r0 + xm]) + (src[r2 + xp] - src[r0 + xp]) + 2 * (src[r2 + x] - src[r0 + x])) * sc;
      const idx = r1 + x;
      ixx[idx] = ix * ix; iyy[idx] = iy * iy; ixy[idx] = ix * iy;
    }
  }
  gaussBlurF64Buf(ixx, tmp, sxx, W, H, 1.5);
  gaussBlurF64Buf(iyy, tmp, syy, W, H, 1.5);
  gaussBlurF64Buf(ixy, tmp, sxy, W, H, 1.5);
  for (let i = 0; i < NPIX; i++) {
    const a = sxx[i], b = syy[i], d = sxy[i];
    const tr = a + b;
    rmap[i] = (a * b - d * d) - 0.04 * tr * tr;
  }
  const cs = [];
  for (let y = 1; y < H - 1; y++) {
    for (let x = 1; x < W - 1; x++) {
      const v = rmap[y * W + x];
      if (v <= 1e-4) continue;
      let ok = true;
      for (let dy = -1; dy <= 1 && ok; dy++) {
        for (let dx = -1; dx <= 1; dx++) {
          if (dx === 0 && dy === 0) continue;
          const nv = rmap[(y + dy) * W + (x + dx)];
          if ((dy < 0 || (dy === 0 && dx < 0)) ? (nv >= v) : (nv > v)) { ok = false; break; }
        }
      }
      if (ok) cs.push({ x, y, r: v });
    }
  }
  cs.sort((a, b) => (b.r !== a.r ? b.r - a.r : (a.y !== b.y ? a.y - b.y : a.x - b.x)));
  const nc = Math.min(cs.length, 100000);
  const k = Math.min(nc, 100);
  let ch = lh;
  for (let i = 0; i < k; i++) {
    ch = Math.imul((ch ^ cs[i].x) >>> 0, 16777619) >>> 0;
    ch = Math.imul((ch ^ cs[i].y) >>> 0, 16777619) >>> 0;
  }
  return { cc: cnt, nc, hash: ch };
}

function nowMs() {
  return Number(process.hrtime.bigint()) / 1e6;
}

const wl = process.argv[2] || 'all';
const reps = Math.max(1, parseInt(process.argv[3] || '1', 10) || 1);
const src = makeBenchImg();

if (wl === 'all' || wl === 'gauss') {
  const dst = new Uint8Array(NPIX);
  runGauss(src, dst);
  const t0 = nowMs();
  for (let r = 0; r < reps; r++) runGauss(src, dst);
  const ms = (nowMs() - t0) / reps;
  let sum = 0; for (let i = 0; i < NPIX; i++) sum += dst[i];
  console.log(`WL=gauss MS=${ms.toFixed(4)} HASH=${fnv32U8(dst).toString(16).padStart(8, '0')} SUM=${sum}`);
}
if (wl === 'all' || wl === 'canny') {
  const dst = new Uint8Array(NPIX);
  runCanny(src, dst);
  const t0 = nowMs();
  for (let r = 0; r < reps; r++) runCanny(src, dst);
  const ms = (nowMs() - t0) / reps;
  let edges = 0; for (let i = 0; i < NPIX; i++) if (dst[i] === 255) edges++;
  console.log(`WL=canny MS=${ms.toFixed(4)} HASH=${fnv32U8(dst).toString(16).padStart(8, '0')} EDGES=${edges}`);
}
if (wl === 'all' || wl === 'lanczos') {
  const dst = new Uint8Array(1024 * 1024);
  runLanczos(src, dst);
  const t0 = nowMs();
  for (let r = 0; r < reps; r++) runLanczos(src, dst);
  const ms = (nowMs() - t0) / reps;
  let sum = 0; for (let i = 0; i < dst.length; i++) sum += dst[i];
  console.log(`WL=lanczos MS=${ms.toFixed(4)} HASH=${fnv32U8(dst).toString(16).padStart(8, '0')} SUM=${sum}`);
}
if (wl === 'all' || wl === 'cc_harris') {
  let res = runCcHarris(src);
  const t0 = nowMs();
  for (let r = 0; r < reps; r++) res = runCcHarris(src);
  const ms = (nowMs() - t0) / reps;
  console.log(`WL=cc_harris MS=${ms.toFixed(4)} HASH=${res.hash.toString(16).padStart(8, '0')} CC=${res.cc} CORNERS=${res.nc}`);
}

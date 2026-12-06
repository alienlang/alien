// Node baseline for bench/tsdb (port of tsdb_c.c): the exp.tsdb_gorilla chunk format (LSB-first Gorilla
// delta-of-delta timestamps and XOR values), decode + range aggregate, and the multi-series label query + rate +
// 1-minute rollup. 64-bit value bits are handled as two uint32 halves; timestamps are exact doubles (< 2^53).
// Usage: node tsdb_js.js <compress|decompress|query> <dir> <reps> [verify-out]
'use strict';
const fs = require('fs');

const f64 = new Float64Array(1);
const u32 = new Uint32Array(f64.buffer);

// ---------------------------------------------------------------- bit writer (LSB first, 32-bit words)
class Bw {
  constructor(cap) { this.buf = new Uint8Array(cap); this.len = 0; this.acc = 0; this.n = 0; }
  grow(k) {
    if (this.len + k > this.buf.length) {
      let c = this.buf.length * 2;
      while (this.len + k > c) c *= 2;
      const b = new Uint8Array(c);
      b.set(this.buf.subarray(0, this.len));
      this.buf = b;
    }
  }
  // Appends the low w (<= 32) bits of the uint32 b.
  put(b, w) {
    if (w === 0) return;
    const n = this.n;
    if (n + w < 32) { this.acc = (this.acc | (b << n)) >>> 0; this.n = n + w; return; }
    const word = (this.acc | (b << n)) >>> 0;
    this.grow(4);
    const buf = this.buf, l = this.len;
    buf[l] = word & 255; buf[l + 1] = (word >>> 8) & 255; buf[l + 2] = (word >>> 16) & 255; buf[l + 3] = word >>> 24;
    this.len = l + 4;
    this.acc = n === 0 ? 0 : (b >>> (32 - n)) >>> 0;
    this.n = n + w - 32;
    if (this.n === 0) this.acc = 0;
  }
  // Appends the low w (<= 64) bits of (hi, lo).
  put64(hi, lo, w) {
    if (w > 32) { this.put(lo, 32); this.put(w === 64 ? hi : (hi & (2 ** (w - 32) - 1)) >>> 0, w - 32); }
    else this.put(w === 32 ? lo : (lo & (2 ** w - 1)) >>> 0, w);
  }
  finish() {
    while (this.n > 0) { this.grow(1); this.buf[this.len++] = this.acc & 255; this.acc >>>= 8; this.n -= 8; }
    this.n = 0;
  }
  bytes(src) { this.grow(src.length); this.buf.set(src, this.len); this.len += src.length; }
}

function clz64(hi, lo) { return hi !== 0 ? Math.clz32(hi) : 32 + Math.clz32(lo); }
function ctz32(x) { return 31 - Math.clz32((x & -x) >>> 0); }
function ctz64(hi, lo) { return lo !== 0 ? ctz32(lo) : 32 + ctz32(hi); }
// (hi, lo) >> k as [hi, lo] for 0 <= k < 64.
function shr64(hi, lo, k) {
  if (k === 0) return [hi, lo];
  if (k >= 32) return [0, hi >>> (k - 32)];
  return [hi >>> k, ((lo >>> k) | (hi << (32 - k))) >>> 0];
}

function putDod(w, d) {
  if (d === 0) w.put(0, 1);
  else if (d >= -63 && d <= 64) w.put((1 | (((d & 127) >>> 0) << 2)) >>> 0, 9);
  else if (d >= -255 && d <= 256) w.put((3 | (((d & 511) >>> 0) << 3)) >>> 0, 12);
  else if (d >= -2047 && d <= 2048) w.put((7 | (((d & 4095) >>> 0) << 4)) >>> 0, 16);
  else if (d >= -2147483647 && d <= 2147483648) { w.put(15, 4); w.put(d >>> 0, 32); }
  else {
    const b = BigInt.asUintN(64, BigInt(d));
    w.put(15, 4); w.put(0, 32); w.put(Number(b & 0xffffffffn), 32); w.put(Number(b >> 32n), 32);
  }
}

const state = { pl: -1, pt: 0 };
function putXor(w, hi, lo) {
  if (hi === 0 && lo === 0) { w.put(0, 1); return; }
  let lead = clz64(hi, lo);
  const trail = ctz64(hi, lo);
  if (state.pl >= 0 && lead >= state.pl && trail >= state.pt) {
    const m = 64 - state.pl - state.pt;
    w.put(1, 2);
    const v = shr64(hi, lo, state.pt);
    w.put64(v[0], v[1], m);
    return;
  }
  if (lead > 31) lead = 31;
  const sig = 64 - lead - trail;
  w.put((3 | (lead << 2) | ((sig & 63) << 7)) >>> 0, 13);
  const v = shr64(hi, lo, trail);
  w.put64(v[0], v[1], sig);
  state.pl = lead;
  state.pt = trail;
}

// Encodes timestamps ts (doubles) and value bits (lo/hi halves in vlo, vhi).
function gorillaEncode(ts, vlo, vhi, n) {
  const w = new Bw(64 + n * 2);
  const hdr = Buffer.alloc(8);
  hdr.write('TSG1', 0, 'latin1');
  hdr.writeUInt32LE(n, 4);
  w.bytes(hdr);
  if (n > 0) {
    const h2 = Buffer.alloc(16);
    h2.writeBigInt64LE(BigInt(ts[0]), 0);
    h2.writeUInt32LE(vlo[0], 8);
    h2.writeUInt32LE(vhi[0], 12);
    w.bytes(h2);
    let pt = ts[0], pd = 0, plo = vlo[0], phi = vhi[0];
    state.pl = -1; state.pt = 0;
    for (let i = 1; i < n; i++) {
      const d = ts[i] - pt;
      putDod(w, d - pd);
      putXor(w, (vhi[i] ^ phi) >>> 0, (vlo[i] ^ plo) >>> 0);
      pt = ts[i]; pd = d; plo = vlo[i]; phi = vhi[i];
    }
    w.finish();
  }
  return w.buf.subarray(0, w.len);
}

// ---------------------------------------------------------------- decoder
// Reads 32 bits at bit position p of the padded byte array s.
function peek32(s, p) {
  const i = p >>> 3, k = p & 7;
  const lo = (s[i] | (s[i + 1] << 8) | (s[i + 2] << 16) | (s[i + 3] << 24)) >>> 0;
  return k === 0 ? lo : ((lo >>> k) | (s[i + 4] << (32 - k))) >>> 0;
}
function getb(s, p, w) {
  if (w === 0) return 0;
  const x = peek32(s, p);
  return w === 32 ? x : (x & (2 ** w - 1)) >>> 0;
}
function sfield(f, w) { return f > 2 ** (w - 1) ? f - 2 ** w : f; }

// Decodes a well-formed chunk (c carries 16 zero bytes of padding): {n, ts (Float64Array), lo, hi (Uint32Array)}.
function gorillaDecode(c) {
  const dv = new DataView(c.buffer, c.byteOffset, c.byteLength);
  const n = dv.getUint32(4, true);
  const ts = new Float64Array(n), lo = new Uint32Array(n), hi = new Uint32Array(n);
  if (n === 0) return { n, ts, lo, hi };
  ts[0] = Number(dv.getBigInt64(8, true));
  lo[0] = dv.getUint32(16, true);
  hi[0] = dv.getUint32(20, true);
  const s = c.subarray(24);
  let p = 0, t = ts[0], d = 0, vl = lo[0], vh = hi[0], pl = -1, pt = 0;
  for (let i = 1; i < n; i++) {
    const wd = peek32(s, p);
    let dd;
    if ((wd & 1) === 0) { dd = 0; p += 1; }
    else if ((wd & 2) === 0) { dd = sfield((wd >>> 2) & 127, 7); p += 9; }
    else if ((wd & 4) === 0) { dd = sfield((wd >>> 3) & 511, 9); p += 12; }
    else if ((wd & 8) === 0) { dd = sfield((wd >>> 4) & 4095, 12); p += 16; }
    else {
      const f = getb(s, p + 4, 32);
      if (f === 0) {
        const l32 = getb(s, p + 36, 32), h32 = getb(s, p + 68, 32);
        dd = Number(BigInt.asIntN(64, (BigInt(h32) << 32n) | BigInt(l32)));
        p += 100;
      } else { dd = sfield(f, 32); p += 36; }
    }
    d += dd;
    t += d;
    const wv = peek32(s, p);
    if ((wv & 1) === 0) { p += 1; }
    else {
      let l, tz;
      if ((wv & 2) === 0) { if (pl < 0) return null; l = pl; tz = pt; p += 2; }
      else {
        l = (wv >>> 2) & 31;
        const s6 = (wv >>> 7) & 63, sig = s6 === 0 ? 64 : s6;
        tz = 64 - l - sig;
        if (tz < 0) return null;
        pl = l; pt = tz; p += 13;
      }
      const m = 64 - l - tz;
      let xl, xh;
      if (m > 32) { xl = getb(s, p, 32); xh = getb(s, p + 32, m - 32); } else { xl = getb(s, p, m); xh = 0; }
      // (xh, xl) << tz
      if (tz >= 32) { xh = (xl << (tz - 32)) >>> 0; xl = 0; }
      else if (tz > 0) { xh = ((xh << tz) | (xl >>> (32 - tz))) >>> 0; xl = (xl << tz) >>> 0; }
      p += m;
      vl = (vl ^ xl) >>> 0;
      vh = (vh ^ xh) >>> 0;
    }
    ts[i] = t;
    lo[i] = vl;
    hi[i] = vh;
  }
  return { n, ts, lo, hi };
}

function toF(l, h) { u32[0] = l; u32[1] = h; return f64[0]; }
function hex8(x) { return (x >>> 0).toString(16).padStart(8, '0'); }
function putF(x) {
  if (x !== x) return 'nan';
  f64[0] = x;
  return hex8(u32[1]) + hex8(u32[0]);
}

function runCompress(dir, verify, reps) {
  const raw = fs.readFileSync(dir + '/samples.bin');
  const n = raw.length >>> 4;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  const ts = new Float64Array(n), vlo = new Uint32Array(n), vhi = new Uint32Array(n);
  for (let i = 0; i < n; i++) {
    ts[i] = Number(dv.getBigInt64(16 * i, true));
    vlo[i] = dv.getUint32(16 * i + 8, true);
    vhi[i] = dv.getUint32(16 * i + 12, true);
  }
  let best = Infinity, chunk = null;
  for (let r = 0; r < reps; r++) {
    const t0 = process.hrtime.bigint();
    chunk = gorillaEncode(ts, vlo, vhi, n);
    const dt = Number(process.hrtime.bigint() - t0);
    if (dt < best) best = dt;
  }
  if (verify) fs.writeFileSync(verify, chunk);
  else console.log(`n=${n} bytes=${chunk.length} kernel_ns=${best}`);
}

function padded(b) { const c = new Uint8Array(b.length + 16); c.set(b); return c; }

function runDecompress(dir, verify, reps) {
  const c = padded(fs.readFileSync(dir + '/chunk.bin'));
  const f = fs.readFileSync(dir + '/range.txt', 'latin1').trim().split(/\s+/).map(Number);
  const lo = f[0], hi = f[1];
  let best = Infinity, out = '';
  for (let r = 0; r < reps; r++) {
    const t0 = process.hrtime.bigint();
    const sm = gorillaDecode(c);
    let cnt = 0, sum = 0.0, mn = 0.0, mx = 0.0, have = false;
    const ts = sm.ts, vl = sm.lo, vh = sm.hi;
    for (let i = 0; i < sm.n; i++) {
      const t = ts[i];
      if (t < lo || t > hi) continue;
      const x = toF(vl[i], vh[i]);
      cnt++;
      sum += x;
      if (x === x) {
        if (!have || x < mn) mn = x;
        if (!have || x > mx) mx = x;
        have = true;
      }
    }
    const dt = Number(process.hrtime.bigint() - t0);
    if (dt < best) best = dt;
    out = `n=${sm.n} count=${cnt} sum=${putF(sum)} min=${putF(have ? mn : NaN)} max=${putF(have ? mx : NaN)}\n`;
  }
  if (verify) fs.writeFileSync(verify, out);
  else process.stdout.write(`${out}kernel_ns=${best}\n`);
}

// Prometheus extrapolatedRate over the samples with ts in (end - win, end], per second of window (NaN: none).
function promRate(ts, v, a, b, end, win) {
  if (b < a + 2) return null;
  const rs = end - win, re = end;
  let result = v[b - 1] - v[a], last = 0.0;
  for (let i = a; i < b; i++) { if (v[i] < last) result += last; last = v[i]; }
  const firstT = ts[a], lastT = ts[b - 1];
  let dstart = (firstT - rs) / 1000.0;
  const dend = (re - lastT) / 1000.0;
  const sampled = (lastT - firstT) / 1000.0;
  const avg = sampled / (b - a - 1);
  if (result > 0.0 && v[a] >= 0.0) {
    const dzero = sampled * (v[a] / result);
    if (dzero < dstart) dstart = dzero;
  }
  const thr = avg * 1.1;
  let ext = sampled;
  ext += dstart < thr ? dstart : avg / 2.0;
  ext += dend < thr ? dend : avg / 2.0;
  result = result * (ext / sampled);
  return result / (win / 1000.0);
}

function fnv(h, w) { return Math.imul((h ^ w) >>> 0, 16777619) >>> 0; }
function fnvF(h, x) {
  if (x !== x) return fnv(fnv(h, 0), 0x7ff80000);
  f64[0] = x;
  return fnv(fnv(h, u32[0]), u32[1]);
}

function runQuery(dir, verify, reps) {
  const raw = fs.readFileSync(dir + '/series.bin');
  const q = fs.readFileSync(dir + '/query.txt', 'latin1').trim().split(/\s+/);
  const start = Number(q[0]), end = Number(q[1]), step = Number(q[2]), win = Number(q[3]), bucket = Number(q[4]);
  const env = q[5], hostp = q[6];
  const ns = raw.readUInt32LE(0);
  let p = 4;
  const rdStr = () => { const n = raw.readUInt32LE(p); const s = raw.toString('latin1', p + 4, p + 4 + n); p += 4 + n; return s; };
  const ss = [];
  for (let i = 0; i < ns; i++) {
    const metric = rdStr();
    const nl = raw.readUInt32LE(p); p += 4;
    const labels = new Map();
    for (let k = 0; k < nl; k++) { const key = rdStr(); labels.set(key, rdStr()); }
    const clen = raw.readUInt32LE(p);
    const chunk = padded(raw.subarray(p + 4, p + 4 + clen));
    p += 4 + clen;
    ss.push({ metric, labels, chunk });
  }
  let best = Infinity, out = '';
  for (let r = 0; r < reps; r++) {
    const parts = [];
    let nsel = 0, nrateAll = 0, nbuckAll = 0;
    const t0 = process.hrtime.bigint();
    for (const s of ss) {
      if (s.metric !== 'http_requests_total') continue;
      const e = s.labels.get('env'), h = s.labels.get('host');
      if (e === undefined || e !== env || h === undefined || !h.startsWith(hostp)) continue;
      const sm = gorillaDecode(s.chunk);
      const ts = sm.ts, n = sm.n;
      let lo = 0, hi = n;
      while (lo < n && ts[lo] < start - win) lo++;
      while (hi > lo && ts[hi - 1] > end) hi--;
      const v = new Float64Array(n);
      for (let k = 0; k < n; k++) v[k] = toF(sm.lo[k], sm.hi[k]);
      let hash = 2166136261, nrate = 0, nbuck = 0, a = lo, b = lo;
      for (let t = start; t <= end; t += step) {
        while (b < hi && ts[b] <= t) b++;
        while (a < b && ts[a] <= t - win) a++;
        const rv = promRate(ts, v, a, b, t, win);
        if (rv !== null) { hash = fnvF(fnv(hash, t >>> 0), rv); nrate++; }
      }
      let k = lo;
      while (k < hi) {
        const bt = ts[k] - (((ts[k] % bucket) + bucket) % bucket);
        let sum = 0.0, mx = v[k], cnt = 0;
        while (k < hi && ts[k] < bt + bucket) { sum += v[k]; if (v[k] > mx) mx = v[k]; cnt++; k++; }
        hash = fnvF(fnvF(fnv(fnv(hash, bt >>> 0), cnt >>> 0), sum / cnt), mx);
        nbuck++;
      }
      parts.push(`S ${h} ${nrate} ${nbuck} ${hex8(hash)}\n`);
      nsel++; nrateAll += nrate; nbuckAll += nbuck;
    }
    parts.push(`T ${nsel} ${nrateAll} ${nbuckAll}\n`);
    out = parts.join('');
    const dt = Number(process.hrtime.bigint() - t0);
    if (dt < best) best = dt;
  }
  if (verify) fs.writeFileSync(verify, out, 'latin1');
  else console.log(`bytes=${Buffer.byteLength(out, 'latin1')} kernel_ns=${best}`);
}

function main() {
  const a = process.argv.slice(2);
  if (a.length < 3) { console.error('usage: node tsdb_js.js compress|decompress|query <dir> <reps> [verify-out]'); process.exit(2); }
  const reps = Math.max(1, parseInt(a[2], 10) || 1);
  const verify = a[3];
  if (a[0] === 'compress') runCompress(a[1], verify, reps);
  else if (a[0] === 'decompress') runDecompress(a[1], verify, reps);
  else if (a[0] === 'query') runQuery(a[1], verify, reps);
  else { console.error('unknown workload'); process.exit(2); }
}

main();

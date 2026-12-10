// bench/pathfind/baseline.js -- Node.js V8 reference baseline for bench/pathfind/run.aln.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { hrtime } = process;

const CARD = 93222358;
const DIAG = 131836323;
const DDIFF = 38613965;
const INF = 1e15;
const HMOD = 2147483647;
const SQRT2 = Math.SQRT2;

class Heap4 {
  constructor(cap) {
    this.k = new Float64Array(cap);
    this.v = new Int32Array(cap);
    this.sz = 0;
  }
  reset() { this.sz = 0; }
  push(key, val) {
    if (this.sz === this.k.length) {
      const nk = new Float64Array(this.k.length * 2);
      const nv = new Int32Array(this.v.length * 2);
      nk.set(this.k); nv.set(this.v);
      this.k = nk; this.v = nv;
    }
    let idx = this.sz++;
    const k = this.k, v = this.v;
    while (idx > 0) {
      const par = (idx - 1) >>> 2;
      if (key < k[par]) { k[idx] = k[par]; v[idx] = v[par]; idx = par; }
      else break;
    }
    k[idx] = key; v[idx] = val;
  }
  popVal() {
    const rv = this.v[0];
    const nsz = --this.sz;
    if (nsz === 0) return rv;
    const k = this.k, v = this.v;
    const lk = k[nsz], lv = v[nsz];
    let idx = 0;
    for (;;) {
      const c0 = (idx << 2) + 1;
      if (c0 >= nsz) break;
      let bi = c0, bk = k[c0];
      const end = c0 + 4 < nsz ? c0 + 4 : nsz;
      for (let c = c0 + 1; c < end; c++) {
        if (k[c] < bk) { bk = k[c]; bi = c; }
      }
      if (bk < lk) { k[idx] = bk; v[idx] = v[bi]; idx = bi; }
      else break;
    }
    k[idx] = lk; v[idx] = lv;
    return rv;
  }
}

function octile(x, y, gx, gy) {
  const dx = x > gx ? x - gx : gx - x;
  const dy = y > gy ? y - gy : gy - y;
  return dx < dy ? dy * CARD + dx * DDIFF : dx * CARD + dy * DDIFF;
}

function reconGrid(par, goal, s, expand, px, py) {
  let plen = 1, cur = goal;
  while (par[cur] >= 0) {
    const p = par[cur];
    if (!expand) plen++;
    else {
      const cy = (cur / s) | 0, cx = cur - cy * s;
      const py0 = (p / s) | 0, px0 = p - py0 * s;
      const dx = cx > px0 ? cx - px0 : px0 - cx;
      const dy = cy > py0 ? cy - py0 : py0 - cy;
      plen += dx > dy ? dx : dy;
    }
    cur = p;
  }
  let idx = plen - 1;
  cur = goal;
  while (par[cur] >= 0) {
    const cy = (cur / s) | 0, cx = cur - cy * s;
    const p = par[cur];
    if (!expand) {
      px[idx] = cx - 1; py[idx] = cy - 1; idx--;
    } else {
      const py0 = (p / s) | 0, px0 = p - py0 * s;
      const dx = px0 > cx ? 1 : (px0 < cx ? -1 : 0);
      const dy = py0 > cy ? 1 : (py0 < cy ? -1 : 0);
      const adx = cx > px0 ? cx - px0 : px0 - cx;
      const ady = cy > py0 ? cy - py0 : py0 - cy;
      const d = adx > ady ? adx : ady;
      let vx = cx - 1, vy = cy - 1;
      for (let k = 0; k < d; k++) { px[idx] = vx; py[idx] = vy; vx += dx; vy += dy; idx--; }
    }
    cur = p;
  }
  const sy = (cur / s) | 0, sx = cur - sy * s;
  px[0] = sx - 1; py[0] = sy - 1;
  let ncard = 0, ndiag = 0;
  for (let i = 1; i < plen; i++) {
    if (px[i] !== px[i - 1] && py[i] !== py[i - 1]) ndiag++;
    else ncard++;
  }
  return ncard + ndiag * SQRT2;
}

function loadGrid(dir) {
  const buf = fs.readFileSync(path.join(dir, 'grid.bin'));
  const w = buf.readUInt32LE(0), h = buf.readUInt32LE(4), q = buf.readUInt32LE(8);
  const s = w + 2, pn = s * (h + 2);
  const pad = new Uint8Array(pn).fill(1);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) if (buf[12 + y * w + x] === 0) pad[(y + 1) * s + (x + 1)] = 0;
  }
  const qoff = 12 + w * h;
  const sxs = new Int32Array(q), sys = new Int32Array(q), gxs = new Int32Array(q), gys = new Int32Array(q);
  for (let i = 0; i < q; i++) {
    sxs[i] = buf.readUInt32LE(qoff + i * 4);
    sys[i] = buf.readUInt32LE(qoff + (q + i) * 4);
    gxs[i] = buf.readUInt32LE(qoff + (2 * q + i) * 4);
    gys[i] = buf.readUInt32LE(qoff + (3 * q + i) * 4);
  }
  return { w, h, q, s, pn, pad, sxs, sys, gxs, gys };
}

function runGridAstar(dir) {
  const { q, s, pn, pad, sxs, sys, gxs, gys } = loadGrid(dir);
  const gdist = new Float64Array(pn), state = new Int32Array(pn), par = new Int32Array(pn);
  const px = new Int32Array(pn), py = new Int32Array(pn);
  const costs = new Float64Array(q), found = new Uint8Array(q);
  const heap = new Heap4(4096);
  const dxs = [0, 0, -1, 1, -1, 1, -1, 1];
  const dys = [-1, 1, 0, 0, -1, -1, 1, 1];
  const doff = [-s, s, -1, 1, -s - 1, -s + 1, s - 1, s + 1];
  const creq = [0, 0, 0, 0, 5, 9, 6, 10];

  const t0 = hrtime.bigint();
  let stamp = 2;
  for (let qi = 0; qi < q; qi++, stamp += 2) {
    const sx = sxs[qi] + 1, sy = sys[qi] + 1, gx = gxs[qi] + 1, gy = gys[qi] + 1;
    const sp = sy * s + sx, gp = gy * s + gx;
    if (pad[sp] || pad[gp]) continue;
    if (sp === gp) { found[qi] = 1; continue; }
    heap.reset();
    gdist[sp] = 0; state[sp] = stamp; par[sp] = -1;
    heap.push(octile(sx, sy, gx, gy), sp);
    let ok = 0;
    while (heap.sz > 0) {
      const u = heap.popVal();
      if (state[u] === stamp + 1) continue;
      if (u === gp) { ok = 1; break; }
      state[u] = stamp + 1;
      const gu = gdist[u];
      const uy = (u / s) | 0, ux = u - uy * s;
      let cm = 0;
      for (let d = 0; d < 8; d++) {
        const nv = u + doff[d];
        const walk = pad[nv] === 0;
        if (d < 4) { if (!walk) continue; cm |= 1 << d; }
        else { if (!walk || (cm & creq[d]) !== creq[d]) continue; }
        const st = state[nv];
        const ng = gu + (d < 4 ? CARD : DIAG);
        if (st === stamp + 1 || (st === stamp && ng >= gdist[nv])) continue;
        gdist[nv] = ng; state[nv] = stamp; par[nv] = u;
        heap.push(ng + octile(ux + dxs[d], uy + dys[d], gx, gy), nv);
      }
    }
    found[qi] = ok;
    if (ok) costs[qi] = reconGrid(par, gp, s, false, px, py);
  }
  const dt = hrtime.bigint() - t0;
  let hval = 0;
  for (let i = 0; i < q; i++) {
    const v = found[i] ? (1 + Math.floor(costs[i] * 1000000.0 + 0.5)) : 0;
    hval = (hval * 131 + (v % HMOD)) % HMOD;
  }
  console.log(`${hval} ${dt}`);
}

function jpsJumpH(pad, p, dx, goal, s) {
  while (pad[p] === 0) {
    if (p === goal) return p;
    if ((pad[p - dx - s] && !pad[p - s]) || (pad[p - dx + s] && !pad[p + s])) return p;
    p += dx;
  }
  return -1;
}
function jpsJumpV(pad, p, ds, goal) {
  while (pad[p] === 0) {
    if (p === goal) return p;
    if ((pad[p - ds - 1] && !pad[p - 1]) || (pad[p - ds + 1] && !pad[p + 1])) return p;
    p += ds;
  }
  return -1;
}
function jpsJumpD(pad, p, dx, ds, goal, s) {
  for (;;) {
    if (p === goal) return p;
    if (!pad[p + dx] && jpsJumpH(pad, p + dx, dx, goal, s) >= 0) return p;
    if (!pad[p + ds] && jpsJumpV(pad, p + ds, ds, goal) >= 0) return p;
    const np = p + dx + ds;
    if (!pad[np] && !pad[p + dx] && !pad[p + ds]) p = np;
    else return -1;
  }
}
function jpsBit(dx, dy) {
  if (dx === 0) return dy < 0 ? 1 : 2;
  if (dy === 0) return dx < 0 ? 4 : 8;
  if (dy < 0) return dx < 0 ? 16 : 32;
  return dx < 0 ? 64 : 128;
}
function jpsMask(pad, u, ux, uy, par, s) {
  if (par < 0) {
    const n = !pad[u - s], so = !pad[u + s], w = !pad[u - 1], e = !pad[u + 1];
    let m = (n ? 1 : 0) | (so ? 2 : 0) | (w ? 4 : 0) | (e ? 8 : 0);
    if (!pad[u - s - 1] && n && w) m |= 16;
    if (!pad[u - s + 1] && n && e) m |= 32;
    if (!pad[u + s - 1] && so && w) m |= 64;
    if (!pad[u + s + 1] && so && e) m |= 128;
    return m;
  }
  const py = (par / s) | 0, px = par - py * s;
  const dx = ux > px ? 1 : (ux < px ? -1 : 0);
  const dy = uy > py ? 1 : (uy < py ? -1 : 0);
  if (dy === 0) {
    const fwd = !pad[u + dx];
    let m = fwd ? jpsBit(dx, 0) : 0;
    if (pad[u - dx - s] && !pad[u - s]) { m |= jpsBit(0, -1); if (fwd && !pad[u + dx - s]) m |= jpsBit(dx, -1); }
    if (pad[u - dx + s] && !pad[u + s]) { m |= jpsBit(0, 1); if (fwd && !pad[u + dx + s]) m |= jpsBit(dx, 1); }
    return m;
  }
  if (dx === 0) {
    const ds = dy * s, fwd = !pad[u + ds];
    let m = fwd ? jpsBit(0, dy) : 0;
    if (pad[u - ds - 1] && !pad[u - 1]) { m |= jpsBit(-1, 0); if (fwd && !pad[u + ds - 1]) m |= jpsBit(-1, dy); }
    if (pad[u - ds + 1] && !pad[u + 1]) { m |= jpsBit(1, 0); if (fwd && !pad[u + ds + 1]) m |= jpsBit(1, dy); }
    return m;
  }
  const ds = dy * s, hok = !pad[u + dx], vok = !pad[u + ds];
  let m = (hok ? jpsBit(dx, 0) : 0) | (vok ? jpsBit(0, dy) : 0);
  if (hok && vok && !pad[u + dx + ds]) m |= jpsBit(dx, dy);
  return m;
}

function runGridJps(dir) {
  const { q, s, pn, pad, sxs, sys, gxs, gys } = loadGrid(dir);
  const gdist = new Float64Array(pn), state = new Int32Array(pn), par = new Int32Array(pn);
  const px = new Int32Array(pn), py = new Int32Array(pn);
  const costs = new Float64Array(q), found = new Uint8Array(q);
  const heap = new Heap4(1024);
  const dxs = [0, 0, -1, 1, -1, 1, -1, 1];
  const dys = [-1, 1, 0, 0, -1, -1, 1, 1];

  const t0 = hrtime.bigint();
  let stamp = 2;
  for (let qi = 0; qi < q; qi++, stamp += 2) {
    const sx = sxs[qi] + 1, sy = sys[qi] + 1, gx = gxs[qi] + 1, gy = gys[qi] + 1;
    const sp = sy * s + sx, gp = gy * s + gx;
    if (pad[sp] || pad[gp]) continue;
    if (sp === gp) { found[qi] = 1; continue; }
    heap.reset();
    gdist[sp] = 0; state[sp] = stamp; par[sp] = -1;
    heap.push(octile(sx, sy, gx, gy), sp);
    let ok = 0;
    while (heap.sz > 0) {
      const u = heap.popVal();
      if (state[u] === stamp + 1) continue;
      if (u === gp) { ok = 1; break; }
      state[u] = stamp + 1;
      const gu = gdist[u];
      const uy = (u / s) | 0, ux = u - uy * s;
      const dm = jpsMask(pad, u, ux, uy, par[u], s);
      for (let d = 0; d < 8; d++) {
        if ((dm & (1 << d)) === 0) continue;
        const dx = dxs[d], dy = dys[d];
        const jp = dy === 0 ? jpsJumpH(pad, u + dx, dx, gp, s)
                 : dx === 0 ? jpsJumpV(pad, u + dy * s, dy * s, gp)
                            : jpsJumpD(pad, u + dx + dy * s, dx, dy * s, gp, s);
        if (jp < 0) continue;
        const jy = (jp / s) | 0, jx = jp - jy * s;
        const adx = jx > ux ? jx - ux : ux - jx;
        const ady = jy > uy ? jy - uy : uy - jy;
        const ng = gu + ((adx === 0 || ady === 0) ? (adx + ady) * CARD : adx * DIAG);
        const st = state[jp];
        if (st === stamp + 1 || (st === stamp && ng >= gdist[jp])) continue;
        gdist[jp] = ng; state[jp] = stamp; par[jp] = u;
        heap.push(ng + octile(jx, jy, gx, gy), jp);
      }
    }
    found[qi] = ok;
    if (ok) costs[qi] = reconGrid(par, gp, s, true, px, py);
  }
  const dt = hrtime.bigint() - t0;
  let hval = 0;
  for (let i = 0; i < q; i++) {
    const v = found[i] ? (1 + Math.floor(costs[i] * 1000000.0 + 0.5)) : 0;
    hval = (hval * 131 + (v % HMOD)) % HMOD;
  }
  console.log(`${hval} ${dt}`);
}

function runRoadBidir(dir) {
  const buf = fs.readFileSync(path.join(dir, 'road.bin'));
  const n = buf.readUInt32LE(0), m = buf.readUInt32LE(4), qb = buf.readUInt32LE(8), qc = buf.readUInt32LE(12);
  const foff = new Int32Array(n + 1), roff = new Int32Array(n + 1);
  const ou = 16, ov = 16 + m * 4, ow = 16 + m * 8, os = 16 + m * 12, ot = os + qc * 4;
  for (let i = 0; i < m; i++) {
    foff[buf.readUInt32LE(ou + i * 4) + 1]++;
    roff[buf.readUInt32LE(ov + i * 4) + 1]++;
  }
  for (let i = 0; i < n; i++) { foff[i + 1] += foff[i]; roff[i + 1] += roff[i]; }
  const fto = new Int32Array(m), fw = new Float64Array(m);
  const rto = new Int32Array(m), rw = new Float64Array(m);
  const cur = new Int32Array(foff);
  for (let i = 0; i < m; i++) {
    const u = buf.readUInt32LE(ou + i * 4), v = buf.readUInt32LE(ov + i * 4), p = cur[u]++;
    fto[p] = v; fw[p] = buf.readUInt32LE(ow + i * 4);
  }
  cur.set(roff);
  for (let i = 0; i < m; i++) {
    const u = buf.readUInt32LE(ou + i * 4), v = buf.readUInt32LE(ov + i * 4), p = cur[v]++;
    rto[p] = u; rw[p] = buf.readUInt32LE(ow + i * 4);
  }
  const srcs = new Int32Array(qb), dsts = new Int32Array(qb);
  for (let i = 0; i < qb; i++) { srcs[i] = buf.readUInt32LE(os + i * 4); dsts[i] = buf.readUInt32LE(ot + i * 4); }
  const df = new Float64Array(n), db = new Float64Array(n);
  const stf = new Int32Array(n), stb = new Int32Array(n);
  const parf = new Int32Array(n), parb = new Int32Array(n), pbuf = new Int32Array(n);
  const ans = new Float64Array(qb);
  const hf = new Heap4(4096), hb = new Heap4(4096);

  const t0 = hrtime.bigint();
  let stamp = 2, sink = 0;
  for (let qi = 0; qi < qb; qi++, stamp += 2) {
    const s = srcs[qi], t = dsts[qi];
    if (s === t) { ans[qi] = 0; continue; }
    hf.reset(); hb.reset();
    df[s] = 0; stf[s] = stamp; parf[s] = -1;
    db[t] = 0; stb[t] = stamp; parb[t] = -1;
    hf.push(0, s); hb.push(0, t);
    let mu = INF, muU = -1, muV = -1;
    for (;;) {
      while (hf.sz > 0 && stf[hf.v[0]] === stamp + 1) hf.popVal();
      while (hb.sz > 0 && stb[hb.v[0]] === stamp + 1) hb.popVal();
      if (hf.sz === 0 || hb.sz === 0 || hf.k[0] + hb.k[0] >= mu) break;
      if (hf.k[0] <= hb.k[0]) {
        const du = hf.k[0], u = hf.popVal();
        stf[u] = stamp + 1;
        if (stb[u] === stamp + 1 && du + db[u] < mu) { mu = du + db[u]; muU = u; muV = u; }
        for (let ei = foff[u], hi = foff[u + 1]; ei < hi; ei++) {
          const v = fto[ei], nd = du + fw[ei];
          if (stb[v] === stamp + 1 && nd + db[v] < mu) { mu = nd + db[v]; muU = u; muV = v; }
          if (stf[v] === stamp + 1 || (stf[v] === stamp && nd >= df[v])) continue;
          df[v] = nd; stf[v] = stamp; parf[v] = u; hf.push(nd, v);
        }
      } else {
        const dv = hb.k[0], v = hb.popVal();
        stb[v] = stamp + 1;
        if (stf[v] === stamp + 1 && df[v] + dv < mu) { mu = df[v] + dv; muU = v; muV = v; }
        for (let ei = roff[v], hi = roff[v + 1]; ei < hi; ei++) {
          const u = rto[ei], nd = dv + rw[ei];
          if (stf[u] === stamp + 1 && df[u] + nd < mu) { mu = df[u] + nd; muU = u; muV = v; }
          if (stb[u] === stamp + 1 || (stb[u] === stamp && nd >= db[u])) continue;
          db[u] = nd; stb[u] = stamp; parb[u] = v; hb.push(nd, u);
        }
      }
    }
    if (muU >= 0) {
      let flen = 0;
      for (let x = muU; x >= 0; x = parf[x]) pbuf[flen++] = x;
      for (let l = 0, r = flen - 1; l < r; l++, r--) { const tmp = pbuf[l]; pbuf[l] = pbuf[r]; pbuf[r] = tmp; }
      for (let x = muU === muV ? parb[muV] : muV; x >= 0; x = parb[x]) pbuf[flen++] = x;
      sink += flen; ans[qi] = mu;
    } else ans[qi] = -1;
  }
  const dt = hrtime.bigint() - t0;
  if (sink < 0) console.error(sink);
  let hval = 0;
  for (let i = 0; i < qb; i++) {
    const v = ans[i] >= 0 ? (ans[i] + 1) : 0;
    hval = (hval * 131 + (v % HMOD)) % HMOD;
  }
  console.log(`${hval} ${dt}`);
}

function csrFind(to, lo, hi, target) {
  while (lo < hi) {
    const mid = (lo + hi) >>> 1, tv = to[mid];
    if (tv === target) return mid;
    if (tv < target) lo = mid + 1; else hi = mid;
  }
  return -1;
}

function runRoadCh(dir) {
  const rbuf = fs.readFileSync(path.join(dir, 'road.bin'));
  const cbuf = fs.readFileSync(path.join(dir, 'ch.bin'));
  const mOrig = rbuf.readUInt32LE(4), qc = rbuf.readUInt32LE(12);
  const os = 16 + mOrig * 12, ot = os + qc * 4;
  const srcs = new Int32Array(qc), dsts = new Int32Array(qc);
  for (let i = 0; i < qc; i++) { srcs[i] = rbuf.readUInt32LE(os + i * 4); dsts[i] = rbuf.readUInt32LE(ot + i * 4); }
  const n = cbuf.readUInt32LE(0), fm = cbuf.readUInt32LE(4), rm = cbuf.readUInt32LE(8);
  let off = 12;
  const rdI32 = (cnt) => { const a = new Int32Array(cnt); for (let i = 0; i < cnt; i++, off += 4) a[i] = cbuf.readInt32LE(off); return a; };
  const rdF64 = (cnt) => { const a = new Float64Array(cnt); for (let i = 0; i < cnt; i++, off += 4) a[i] = cbuf.readUInt32LE(off); return a; };
  const foff = rdI32(n + 1), fto = rdI32(fm), fw = rdF64(fm), fmid = rdI32(fm);
  const roff = rdI32(n + 1), rto = rdI32(rm), rw = rdF64(rm), rmid = rdI32(rm);

  const df = new Float64Array(n), db = new Float64Array(n);
  const stf = new Int32Array(n), stb = new Int32Array(n);
  const parf = new Int32Array(n), parb = new Int32Array(n);
  const edf = new Int32Array(n), edb = new Int32Array(n);
  const sa = new Int32Array(n + 16), sb = new Int32Array(n + 16), se = new Int32Array(n + 16);
  const ta = new Int32Array(n + 16), tb = new Int32Array(n + 16), te = new Int32Array(n + 16);
  const pbuf = new Int32Array(n + 16), ans = new Float64Array(qc);
  const hf = new Heap4(1024), hb = new Heap4(1024);

  const t0 = hrtime.bigint();
  let stamp = 2, sink = 0;
  for (let qi = 0; qi < qc; qi++, stamp += 2) {
    const s = srcs[qi], t = dsts[qi];
    if (s === t) { ans[qi] = 0; continue; }
    hf.reset(); hb.reset();
    df[s] = 0; stf[s] = stamp; parf[s] = -1; edf[s] = -1;
    db[t] = 0; stb[t] = stamp; parb[t] = -1; edb[t] = -1;
    hf.push(0, s); hb.push(0, t);
    let mu = INF, meet = -1, turn = true;
    for (;;) {
      const fok = hf.sz > 0 && hf.k[0] < mu;
      const bok = hb.sz > 0 && hb.k[0] < mu;
      if (!fok && !bok) break;
      if (fok && (!bok || turn)) {
        const u = hf.popVal();
        turn = false;
        if (stf[u] === stamp + 1) continue;
        stf[u] = stamp + 1;
        const du = df[u];
        if (stb[u] >= stamp && du + db[u] < mu) { mu = du + db[u]; meet = u; }
        let stalled = false;
        for (let ei = roff[u], hi = roff[u + 1]; ei < hi; ei++) {
          const x = rto[ei];
          if (stf[x] >= stamp && df[x] + rw[ei] < du) { stalled = true; break; }
        }
        if (stalled) continue;
        for (let ei = foff[u], hi = foff[u + 1]; ei < hi; ei++) {
          const v = fto[ei], nd = du + fw[ei];
          if (nd >= mu || stf[v] === stamp + 1 || (stf[v] === stamp && nd >= df[v])) continue;
          df[v] = nd; stf[v] = stamp; parf[v] = u; edf[v] = ei; hf.push(nd, v);
        }
      } else {
        const v = hb.popVal();
        turn = true;
        if (stb[v] === stamp + 1) continue;
        stb[v] = stamp + 1;
        const dv = db[v];
        if (stf[v] >= stamp && df[v] + dv < mu) { mu = df[v] + dv; meet = v; }
        let stalled = false;
        for (let ei = foff[v], hi = foff[v + 1]; ei < hi; ei++) {
          const y = fto[ei];
          if (stb[y] >= stamp && db[y] + fw[ei] < dv) { stalled = true; break; }
        }
        if (stalled) continue;
        for (let ei = roff[v], hi = roff[v + 1]; ei < hi; ei++) {
          const u = rto[ei], nd = dv + rw[ei];
          if (nd >= mu || stb[u] === stamp + 1 || (stb[u] === stamp && nd >= db[u])) continue;
          db[u] = nd; stb[u] = stamp; parb[u] = v; edb[u] = ei; hb.push(nd, u);
        }
      }
    }
    if (meet >= 0) {
      let tc = 0;
      for (let c = meet; parb[c] >= 0; c = parb[c]) { ta[tc] = c; tb[tc] = parb[c]; te[tc] = (edb[c] << 1) | 1; tc++; }
      let sp = 0;
      for (let i = tc - 1; i >= 0; i--) { sa[sp] = ta[i]; sb[sp] = tb[i]; se[sp] = te[i]; sp++; }
      for (let c = meet; parf[c] >= 0; c = parf[c]) { sa[sp] = parf[c]; sb[sp] = c; se[sp] = edf[c] << 1; sp++; }
      let olen = 0;
      pbuf[olen++] = s;
      while (sp > 0 && olen <= n) {
        sp--;
        const a = sa[sp], b = sb[sp], er = se[sp];
        const eid = er >>> 1, isRev = er & 1;
        const mid = isRev ? rmid[eid] : fmid[eid];
        if (mid < 0) pbuf[olen++] = b;
        else {
          const e1 = csrFind(rto, roff[mid], roff[mid + 1], a);
          const e2 = csrFind(fto, foff[mid], foff[mid + 1], b);
          if (e1 < 0 || e2 < 0) break;
          sa[sp] = mid; sb[sp] = b; se[sp] = e2 << 1; sp++;
          sa[sp] = a; sb[sp] = mid; se[sp] = (e1 << 1) | 1; sp++;
        }
      }
      sink += olen; ans[qi] = mu;
    } else ans[qi] = -1;
  }
  const dt = hrtime.bigint() - t0;
  if (sink < 0) console.error(sink);
  let hval = 0;
  for (let i = 0; i < qc; i++) {
    const v = ans[i] >= 0 ? (ans[i] + 1) : 0;
    hval = (hval * 131 + (v % HMOD)) % HMOD;
  }
  console.log(`${hval} ${dt}`);
}

const [work, dir] = process.argv.slice(2);
if (work === 'grid_astar') runGridAstar(dir);
else if (work === 'grid_jps') runGridJps(dir);
else if (work === 'road_bidir') runRoadBidir(dir);
else if (work === 'road_ch') runRoadCh(dir);
else process.exit(2);

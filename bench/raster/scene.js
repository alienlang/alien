// bench/raster/scene.js -- Node.js head-to-head analytic anti-aliased scanline rasterizer
// Matches bench/raster/scene.aln, scene.c, and scene.go bit-for-bit (SHA-256 verified).
'use strict';
const crypto = require('crypto');

const W = 1024, H = 1024, STRIP_H = 64, PI = 3.141592653589793;
function lcgNext(s) { return (Math.imul(s, 1103515245) + 12345) & 0x7fffffff; }
function lcgF64(s) { return s / 2147483648.0; }
function clampI(v, lo, hi) { return v < lo ? lo : (v > hi ? hi : v); }
function div255(v) { const t = v + 128; return (t + (t >> 8)) >> 8; }
function safeRound(x, lo, hi) {
  const v = x < 0.0 ? Math.trunc(x - 0.5) : Math.trunc(x + 0.5);
  return clampI(v, lo, hi);
}

function blendPixel(buf, off, sr, sg, sb, ea) {
  if (ea <= 0) return;
  if (ea >= 255) { buf[off]=sr; buf[off+1]=sg; buf[off+2]=sb; buf[off+3]=255; return; }
  const da = buf[off+3];
  if (da === 0) { buf[off]=sr; buf[off+1]=sg; buf[off+2]=sb; buf[off+3]=ea; return; }
  if (da === 255) {
    const inv = 255 - ea;
    buf[off]   = div255(sr * ea + buf[off]   * inv);
    buf[off+1] = div255(sg * ea + buf[off+1] * inv);
    buf[off+2] = div255(sb * ea + buf[off+2] * inv);
    return;
  }
  const inv = 255 - ea;
  const daRem = div255(da * inv);
  const oa = ea + daRem;
  const half = oa >> 1;
  buf[off]   = clampI(((sr * ea + buf[off]   * daRem + half) / oa) | 0, 0, 255);
  buf[off+1] = clampI(((sg * ea + buf[off+1] * daRem + half) / oa) | 0, 0, 255);
  buf[off+2] = clampI(((sb * ea + buf[off+2] * daRem + half) / oa) | 0, 0, 255);
  buf[off+3] = clampI(oa, 0, 255);
}

function accumRowSeg(delta, rowOff, bx0, bx1, fbx0, fbx1, sx0, sx1, sh) {
  const lx = sx0 < sx1 ? sx0 : sx1;
  const rx = sx0 < sx1 ? sx1 : sx0;
  if (rx <= fbx0) { delta[rowOff] += sh; return; }
  if (lx >= fbx1) return;
  const span = rx - lx;
  if (span < 1e-9) {
    const mid = 0.5 * (lx + rx);
    if (mid < fbx0) { delta[rowOff] += sh; return; }
    if (mid >= fbx1) return;
    const ix = clampI(Math.floor(mid), bx0, bx1 - 1);
    let fx = mid - ix; if (fx < 0) fx = 0; else if (fx > 1) fx = 1;
    const aIn = sh * (1.0 - fx);
    const idx = rowOff + (ix - bx0);
    delta[idx] += aIn; delta[idx + 1] += sh - aIn;
    return;
  }
  const shPerX = sh / span;
  const ix0 = clampI(Math.floor(lx), bx0 - 1, bx1);
  const ix1 = clampI(Math.floor(rx), bx0 - 1, bx1);
  if (ix0 === ix1 && ix0 >= bx0 && ix0 < bx1) {
    const mid = 0.5 * (lx + rx);
    let fx = mid - ix0; if (fx < 0) fx = 0; else if (fx > 1) fx = 1;
    const aIn = sh * (1.0 - fx);
    const idx = rowOff + (ix0 - bx0);
    delta[idx] += aIn; delta[idx + 1] += sh - aIn;
    return;
  }
  let cx = lx;
  if (lx < fbx0) { delta[rowOff] += (fbx0 - lx) * shPerX; cx = fbx0; }
  const ex = rx > fbx1 ? fbx1 : rx;
  let ix = clampI(Math.floor(cx), bx0, bx1 - 1);
  while (cx < ex && ix < bx1) {
    let nx = ix + 1; if (ex < nx) nx = ex;
    const subH = (nx - cx) * shPerX;
    const fx = 0.5 * (cx + nx) - ix;
    const aIn = subH * (1.0 - fx);
    const idx = rowOff + (ix - bx0);
    delta[idx] += aIn; delta[idx + 1] += subH - aIn;
    cx = nx; ix++;
  }
}

function buildLut2Stop(lut, r0, g0, b0, a0, r1, g1, b1, a1) {
  for (let i = 0; i < 256; i++) {
    const f = i / 255.0, u = 1.0 - f;
    const pa = u * a0 + f * a1;
    const oa = safeRound(pa, 0, 255);
    if (oa === 0) { lut[i*4]=lut[i*4+1]=lut[i*4+2]=lut[i*4+3]=0; }
    else {
      const inv = 1.0 / pa;
      lut[i*4]   = safeRound((u * r0 * a0 + f * r1 * a1) * inv, 0, 255);
      lut[i*4+1] = safeRound((u * g0 * a0 + f * g1 * a1) * inv, 0, 255);
      lut[i*4+2] = safeRound((u * b0 * a0 + f * b1 * a1) * inv, 0, 255);
      lut[i*4+3] = oa;
    }
  }
}

const gDelta = new Float64Array(STRIP_H * (W + 1));

function rasterEdges(buf, ex0, ey0, ex1, ey1, ecnt, mnx, mny, mxx, mxy,
                     kind, sr, sg, sb, sa, gx0, gy0, dtdx, dtdy, rcx, rcy, rr, lut) {
  if (ecnt <= 0) return;
  const bx0 = clampI(Math.floor(mnx), 0, W), by0 = clampI(Math.floor(mny), 0, H);
  const bx1 = clampI(Math.ceil(mxx), 0, W), by1 = clampI(Math.ceil(mxy), 0, H);
  const bw = bx1 - bx0;
  if (bw <= 0 || by1 <= by0) return;
  const stride = bw + 1;
  for (let sy0 = by0; sy0 < by1; sy0 += STRIP_H) {
    const sy1 = sy0 + STRIP_H < by1 ? sy0 + STRIP_H : by1;
    const rh = sy1 - sy0;
    gDelta.fill(0.0, 0, rh * stride);
    for (let k = 0; k < ecnt; k++) {
      const x0 = ex0[k], y0 = ey0[k], x1 = ex1[k], y1 = ey1[k];
      if (y0 === y1) continue;
      const down = y1 > y0;
      const ax0 = down ? x0 : x1, ay0 = down ? y0 : y1;
      const bx0p = down ? x1 : x0, by0p = down ? y1 : y0;
      const dir = down ? 1.0 : -1.0;
      if (by0p <= sy0 || ay0 >= sy1) continue;
      const dxDy = (bx0p - ax0) / (by0p - ay0);
      const ay = ay0 < sy0 ? sy0 : ay0;
      const ax = ay0 < sy0 ? ax0 + (sy0 - ay0) * dxDy : ax0;
      const by = by0p > sy1 ? sy1 : by0p;
      const bx = by0p > sy1 ? ax0 + (sy1 - ay0) * dxDy : bx0p;
      const ys = clampI(Math.floor(ay), sy0, sy1 - 1);
      const ye = clampI(Math.ceil(by), sy0, sy1);
      for (let y = ys; y < ye; y++) {
        const ry0 = ay > y ? ay : y;
        const ry1 = by < y + 1 ? by : y + 1;
        const h = ry1 - ry0;
        if (h <= 0.0) continue;
        const sx0 = ax + (ry0 - ay) * dxDy;
        const sx1 = ry1 === by ? bx : ax + (ry1 - ay) * dxDy;
        accumRowSeg(gDelta, (y - sy0) * stride, bx0, bx1, bx0, bx1, sx0, sx1, dir * h);
      }
    }
    for (let ry = 0; ry < rh; ry++) {
      const y = sy0 + ry;
      let pi = (y * W + bx0) * 4;
      const di = ry * stride;
      let acc = 0.0;
      if (kind === 0) {
        for (let x = 0; x < bw; x++, pi += 4) {
          acc += gDelta[di + x];
          let cov = Math.abs(acc); if (cov > 1.0) cov = 1.0;
          if (cov <= 0.00195) continue;
          const ea = cov >= 0.99805 ? sa : safeRound(sa * cov, 0, 255);
          blendPixel(buf, pi, sr, sg, sb, ea);
        }
      } else if (kind === 1) {
        let tc = (bx0 + 0.5 - gx0) * dtdx + (y + 0.5 - gy0) * dtdy;
        for (let x = 0; x < bw; x++, pi += 4, tc += dtdx) {
          acc += gDelta[di + x];
          let cov = Math.abs(acc); if (cov > 1.0) cov = 1.0;
          if (cov <= 0.00195) continue;
          const u = tc < 0.0 ? 0.0 : (tc > 1.0 ? 1.0 : tc);
          const loff = safeRound(u * 255.0, 0, 255) * 4;
          const lsa = lut[loff + 3];
          const ea = cov >= 0.99805 ? lsa : safeRound(lsa * cov, 0, 255);
          blendPixel(buf, pi, lut[loff], lut[loff + 1], lut[loff + 2], ea);
        }
      } else {
        const py = y + 0.5;
        for (let x = 0; x < bw; x++, pi += 4) {
          acc += gDelta[di + x];
          let cov = Math.abs(acc); if (cov > 1.0) cov = 1.0;
          if (cov <= 0.00195) continue;
          const tv = Math.hypot(bx0 + x + 0.5 - rcx, py - rcy) / rr;
          const u = tv < 0.0 ? 0.0 : (tv > 1.0 ? 1.0 : tv);
          const loff = safeRound(u * 255.0, 0, 255) * 4;
          const lsa = lut[loff + 3];
          const ea = cov >= 0.99805 ? lsa : safeRound(lsa * cov, 0, 255);
          blendPixel(buf, pi, lut[loff], lut[loff + 1], lut[loff + 2], ea);
        }
      }
    }
  }
}

function cubicSteps(x0, y0, c1x, c1y, c2x, c2y, x1, y1) {
  const d1 = Math.hypot(x0 + c2x - 2.0 * c1x, y0 + c2y - 2.0 * c1y);
  const d2 = Math.hypot(c1x + x1 - 2.0 * c2x, c1y + y1 - 2.0 * c2y);
  const d = d1 > d2 ? d1 : d2;
  return clampI(Math.ceil(Math.sqrt(0.75 * d / 0.15)), 1, 256);
}

const ex0 = new Float64Array(65536), ey0 = new Float64Array(65536);
const ex1 = new Float64Array(65536), ey1 = new Float64Array(65536);
const ptx = new Float64Array(2048), pty = new Float64Array(2048);
const dtx = new Float64Array(2048), dty = new Float64Array(2048);
const fanx = new Float64Array(32), fany = new Float64Array(32);

let ec = 0, mnx = 0, mny = 0, mxx = 0, mxy = 0;
function addEdge(ax, ay, bx, by) {
  if (ay === by) return;
  const k = ec++;
  ex0[k] = ax; ey0[k] = ay; ex1[k] = bx; ey1[k] = by;
  const lox = ax < bx ? ax : bx, hix = ax > bx ? ax : bx;
  const loy = ay < by ? ay : by, hiy = ay > by ? ay : by;
  if (k === 0) { mnx = lox; mny = loy; mxx = hix; mxy = hiy; }
  else { if (lox < mnx) mnx = lox; if (loy < mny) mny = loy; if (hix > mxx) mxx = hix; if (hiy > mxy) mxy = hiy; }
}
function addPoly(xs, ys, n) {
  for (let i = 0; i < n; i++) {
    const j = i + 1 === n ? 0 : i + 1;
    addEdge(xs[i], ys[i], xs[j], ys[j]);
  }
}

const qx = new Float64Array(4), qy = new Float64Array(4);
function strokeClosedSub(rn, hw) {
  let n = 0;
  for (let i = 0; i < rn; i++) {
    if (n === 0 || Math.hypot(ptx[i] - dtx[n-1], pty[i] - dty[n-1]) >= 1e-7) {
      dtx[n] = ptx[i]; dty[n] = pty[i]; n++;
    }
  }
  if (n > 1 && Math.hypot(dtx[n-1] - dtx[0], dty[n-1] - dty[0]) < 1e-7) n--;
  for (let i = 0; i < n; i++) {
    const j = i + 1 === n ? 0 : i + 1;
    const x0 = dtx[i], y0 = dty[i], x1 = dtx[j], y1 = dty[j];
    const dx = x1 - x0, dy = y1 - y0, sl = Math.hypot(dx, dy);
    if (sl < 1e-9) continue;
    const tx = dx / sl, ty = dy / sl, nx = -ty * hw, ny = tx * hw;
    qx[0]=x0-nx; qy[0]=y0-ny; qx[1]=x1-nx; qy[1]=y1-ny; qx[2]=x1+nx; qy[2]=y1+ny; qx[3]=x0+nx; qy[3]=y0+ny;
    addPoly(qx, qy, 4);
    const k = j + 1 === n ? 0 : j + 1;
    const dx2 = dtx[k] - x1, dy2 = dty[k] - y1, sl2 = Math.hypot(dx2, dy2);
    if (sl2 > 1e-9) {
      const t1x = dx2 / sl2, t1y = dy2 / sl2;
      const cross = tx * t1y - ty * t1x, dot = tx * t1x + ty * t1y;
      if (Math.abs(cross) >= 1e-7 || dot <= 0.0) {
        const sgn = cross < 0.0 ? 1.0 : -1.0;
        const a0 = Math.atan2(sgn * tx, sgn * (-ty)), a1 = Math.atan2(sgn * t1x, sgn * (-t1y));
        let da = a1 - a0;
        if (cross > 0.0 && da < 0.0) da += 2.0 * PI;
        else if (cross < 0.0 && da > 0.0) da -= 2.0 * PI;
        const ada = Math.abs(da);
        const steps = clampI(Math.ceil(ada * 0.5 * Math.sqrt(hw > 1.0 ? hw : 1.0)), 2, 24);
        const start = da < 0.0 ? a0 + da : a0;
        const stp = ada / steps;
        fanx[0] = x1; fany[0] = y1;
        for (let m = 0; m <= steps; m++) {
          const ang = start + m * stp;
          fanx[m + 1] = x1 + hw * Math.cos(ang);
          fany[m + 1] = y1 + hw * Math.sin(ang);
        }
        addPoly(fanx, fany, steps + 2);
      }
    }
  }
}

const buf = Buffer.alloc(W * H * 4);
const t0 = process.hrtime.bigint();
for (let i = 0; i < buf.length; i += 4) { buf[i]=248; buf[i+1]=250; buf[i+2]=252; buf[i+3]=255; }
let st = 42;
const lut = new Uint8Array(1024);
for (let i = 0; i < 500; i++) {
  const s1=lcgNext(st), s2=lcgNext(s1), s3=lcgNext(s2), s4=lcgNext(s3);
  const s5=lcgNext(s4), s6=lcgNext(s5), s7=lcgNext(s6);
  st = s7;
  const cx = 64.0 + lcgF64(s1) * 896.0, cy = 64.0 + lcgF64(s2) * 896.0;
  const rad = 24.0 + lcgF64(s3) * 76.0, ang = lcgF64(s4) * 6.283185307179586;
  const cr = s5 % 256, cg = s6 % 256, cb = s7 % 256, ca = 110 + ((s7 >> 8) % 130);
  const a = [ang, ang + 1.5707963267948966, ang + 3.141592653589793, ang + 4.71238898038469];
  const rIn = rad * 0.55, rCt = rad * 1.15;
  const px = [cx+rad*Math.cos(a[0]), cx+rIn*Math.cos(a[1]), cx+rad*Math.cos(a[2]), cx+rIn*Math.cos(a[3])];
  const py = [cy+rad*Math.sin(a[0]), cy+rIn*Math.sin(a[1]), cy+rad*Math.sin(a[2]), cy+rIn*Math.sin(a[3])];
  const c1x = [0,0,0,0], c1y = [0,0,0,0], c2x = [0,0,0,0], c2y = [0,0,0,0];
  for (let s = 0; s < 4; s++) {
    const nx = (s + 1) & 3;
    c1x[s]=cx+rCt*Math.cos(a[s]+0.5); c1y[s]=cy+rCt*Math.sin(a[s]+0.5);
    c2x[s]=cx+rCt*Math.cos(a[nx]-0.5); c2y[s]=cy+rCt*Math.sin(a[nx]-0.5);
  }
  ec = 0; let pn = 0;
  ptx[pn] = px[0]; pty[pn] = py[0]; pn++;
  let curx = px[0], cury = py[0];
  for (let s = 0; s < 4; s++) {
    const nx = (s + 1) & 3;
    const steps = cubicSteps(px[s], py[s], c1x[s], c1y[s], c2x[s], c2y[s], px[nx], py[nx]);
    for (let m = 1; m <= steps; m++) {
      const t = m === steps ? 1.0 : m / steps, u = 1.0 - t;
      const u2 = u*u, u3 = u2*u, t2 = t*t, t3 = t2*t;
      const b1 = 3.0*u2*t, b2 = 3.0*u*t2;
      const nx1 = u3*px[s] + b1*c1x[s] + b2*c2x[s] + t3*px[nx];
      const ny1 = u3*py[s] + b1*c1y[s] + b2*c2y[s] + t3*py[nx];
      addEdge(curx, cury, nx1, ny1);
      ptx[pn] = nx1; pty[pn] = ny1; pn++;
      curx = nx1; cury = ny1;
    }
  }
  const kind = i % 3;
  if (kind === 0) {
    rasterEdges(buf, ex0, ey0, ex1, ey1, ec, mnx, mny, mxx, mxy, 0, cr, cg, cb, ca, 0,0,0,0, 0,0,1, null);
  } else if (kind === 1) {
    buildLut2Stop(lut, cr, cg, cb, ca, 255-cr, 255-cg, 255-cb, ca);
    const x0 = cx-rad, y0 = cy-rad, dx = 2.0*rad, dy = 2.0*rad, inv = 1.0/(dx*dx+dy*dy);
    rasterEdges(buf, ex0, ey0, ex1, ey1, ec, mnx, mny, mxx, mxy, 1, 0,0,0,0, x0, y0, dx*inv, dy*inv, 0,0,1, lut);
  } else {
    buildLut2Stop(lut, 255, 255, 255, ca, cr, cg, cb, ca);
    rasterEdges(buf, ex0, ey0, ex1, ey1, ec, mnx, mny, mxx, mxy, 2, 0,0,0,0, 0,0,0,0, cx, cy, rad, lut);
  }
  if ((i & 1) === 0) {
    ec = 0;
    strokeClosedSub(pn, 1.0);
    rasterEdges(buf, ex0, ey0, ex1, ey1, ec, mnx, mny, mxx, mxy, 0, 15, 23, 42, 180, 0,0,0,0, 0,0,1, null);
  }
}
const ms = Number(process.hrtime.bigint() - t0) / 1e6;
const hex = crypto.createHash('sha256').update(buf).digest('hex');
console.log(`SCENE_OK ms=${ms.toFixed(3)} sha256=${hex}`);

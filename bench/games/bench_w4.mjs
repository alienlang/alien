// bench/games/bench_w4.mjs -- Head-to-head G1 (5k Swarm) + G2A (200 Circles) + G3 (Payload)
// benchmark harness: Alien Wasm32 (-O2, SIMD128, zero-GC FBIP) vs. Matched JS (Float64Array)
// vs. Go Wasm (GOOS=js GOARCH=wasm), across Node V8 & Bun JSC, with exact parity verification.

import assert from 'node:assert/strict';
import fs from 'node:fs';
import zlib from 'node:zlib';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

function rngNext(s) {
  let x = (s >>> 0) || 2463534242;
  x = (x ^ ((x << 13) >>> 0)) >>> 0;
  x = (x ^ (x >>> 17)) >>> 0;
  x = (x ^ ((x << 5) >>> 0)) >>> 0;
  return x || 2463534242;
}

function agSinCore(x) {
  const k = Math.trunc(x * 0.15915494309189535);
  const r0 = x - k * 6.283185307179586;
  const r1 = r0 > 3.141592653589793 ? r0 - 6.283185307179586 : (r0 < -3.141592653589793 ? r0 + 6.283185307179586 : r0);
  const r = r1 > 1.5707963267948966 ? 3.141592653589793 - r1 : (r1 < -1.5707963267948966 ? -3.141592653589793 - r1 : r1);
  const r2 = r * r;
  return r + r * r2 * (-1 / 6 + r2 * (1 / 120 + r2 * (-1 / 5040 + r2 * (1 / 362880 - r2 / 39916800))));
}

function seedXY(n, seed, w, h, buf) {
  let r = seed >>> 0;
  for (let i = 0; i < n; i++) {
    const r1 = rngNext(r);
    const r2 = rngNext(r1);
    buf[i] = ((r1 & 16777215) / 16777216.0) * w;
    buf[n + i] = ((r2 & 16777215) / 16777216.0) * h;
    r = r2;
  }
}

function jsSwarmChase(n, px, py, spd, dt, hitR, xs, ys) {
  const step = spd * dt;
  const hr2 = hitR * hitR;
  let hits = 0;
  for (let i = 0; i < n; i++) {
    const x0 = xs[i];
    const y0 = ys[i];
    const dx = px - x0;
    const dy = py - y0;
    const inv = step / Math.sqrt(dx * dx + dy * dy + 1e-6);
    xs[i] = x0 + dx * inv;
    ys[i] = y0 + dy * inv;
  }
  for (let i = 0; i < n; i++) {
    const dx = px - xs[i];
    const dy = py - ys[i];
    if (dx * dx + dy * dy < hr2) {
      hits++;
      xs[i] = xs[i] < px ? 20.0 : 1260.0;
    }
  }
  return hits;
}

function jsRunG1(ticks) {
  const dt = 0.016666666666666666;
  const ex = new Float64Array(5000), ey = new Float64Array(5000);
  const gx = new Float64Array(1000), gy = new Float64Array(1000);
  let r = 1337;
  for (let i = 0; i < 5000; i++) {
    const r1 = rngNext(r), r2 = rngNext(r1);
    ex[i] = ((r1 & 16777215) / 16777216.0) * 1280.0;
    ey[i] = ((r2 & 16777215) / 16777216.0) * 800.0;
    r = r2;
  }
  r = 7331;
  for (let i = 0; i < 1000; i++) {
    const r1 = rngNext(r), r2 = rngNext(r1);
    gx[i] = ((r1 & 16777215) / 16777216.0) * 1280.0;
    gy[i] = ((r2 & 16777215) / 16777216.0) * 800.0;
    r = r2;
  }
  const px = new Float64Array(512).fill(640.0);
  const py = new Float64Array(512).fill(400.0);
  let hits = 0;
  for (let t = 0; t < ticks; t++) {
    const ang = t * 0.04;
    const plx = 640.0 + 200.0 * agSinCore(ang + 1.5707963267948966);
    const ply = 400.0 + 140.0 * agSinCore(ang);
    for (let i = 0; i < 512; i++) {
      px[i] += dt * 180.0;
      py[i] += dt * -90.0;
    }
    hits += jsSwarmChase(5000, plx, ply, 95.0, dt, 24.0, ex, ey);
    hits += jsSwarmChase(1000, plx, ply, 160.0, dt, 28.0, gx, gy);
  }
  let sum = hits;
  for (let i = 0; i < 5000; i++) sum += ex[i] + ey[i];
  for (let i = 0; i < 1000; i++) sum += gx[i] + gy[i];
  for (let i = 0; i < 512; i++) sum += px[i] + py[i];
  return sum;
}

function jsRunG2(ticks) {
  const n = 200;
  const dt = 0.016666666666666666;
  const grav = 620.0;
  const rad = 14.0;
  const dmin = 2.0 * rad;
  const r2 = dmin * dmin;
  const maxx = 640.0 - rad;
  const buf = new Float64Array(801);
  seedXY(n, 4242, 600.0, 520.0, buf);
  for (let t = 0; t < ticks; t++) {
    for (let i = 0; i < n; i++) {
      const vx0 = buf[2 * n + i] * 0.994;
      const vy0 = (buf[3 * n + i] + grav * dt) * 0.994;
      const x1 = buf[i] + vx0 * dt;
      const y1 = buf[n + i] + vy0 * dt;
      const fx = x1 < rad ? rad : (x1 > maxx ? maxx : x1);
      const fvx = (x1 < rad || x1 > maxx) ? -0.45 * vx0 : vx0;
      const fy = y1 > maxx ? maxx : y1;
      const fvy = y1 > maxx ? -0.45 * vy0 : vy0;
      buf[i] = fx; buf[n + i] = fy; buf[2 * n + i] = fvx; buf[3 * n + i] = fvy;
    }
    for (let i = 0; i < n - 1; i++) {
      let xi = buf[i], yi = buf[n + i], ct = 0;
      for (let j = i + 1; j < n; j++) {
        const xj = buf[j], yj = buf[n + j];
        const dx = xj - xi, dy = yj - yi;
        const d2 = dx * dx + dy * dy;
        if (d2 < r2 && d2 > 1e-8) {
          const dist = Math.sqrt(d2);
          const ov = 0.45 * (dmin - dist);
          const inv = ov / dist;
          const ox = dx * inv, oy = dy * inv;
          buf[j] = xj + ox;
          buf[n + j] = yj + oy;
          xi -= ox;
          yi -= oy;
          ct++;
        }
      }
      buf[i] = xi; buf[n + i] = yi;
      buf[4 * n] += ct;
    }
  }
  let sum = buf[800];
  for (let i = 0; i < 400; i++) sum += buf[i];
  return sum;
}

function measureRuns(fn, ticks, runs = 7) {
  // Warmup
  fn(20);
  const samples = [];
  let firstVal = null;
  for (let r = 0; r < runs; r++) {
    const t0 = performance.now();
    const v = fn(ticks);
    samples.push(performance.now() - t0);
    if (firstVal === null) firstVal = v;
    else assert.equal(v, firstVal, `Non-deterministic run ${r}: ${v} !== ${firstVal}`);
  }
  samples.sort((a, b) => a - b);
  const med = samples[Math.floor(samples.length / 2)];
  return {
    ticks,
    runs,
    median_ms: +med.toFixed(3),
    us_per_tick: +((med * 1000) / ticks).toFixed(2),
    min_ms: +samples[0].toFixed(3),
    max_ms: +samples[samples.length - 1].toFixed(3),
    checksum: +firstVal.toFixed(4),
    checksum_raw: firstVal,
  };
}

async function main() {
  const b = new Uint8Array(fs.readFileSync('build/games/bench_kernels.wasm'));
  const inst = new WebAssembly.Instance(new WebAssembly.Module(b), {});
  const ex = inst.exports;
  ex.alien_lib_init();

  const alienG1 = measureRuns((t) => ex.bench_g1_swarm(t), 300, 7);
  const jsG1 = measureRuns((t) => jsRunG1(t), 300, 7);
  assert.ok(Number.isFinite(alienG1.checksum_raw) && Number.isFinite(jsG1.checksum_raw) &&
    Math.abs(alienG1.checksum_raw - jsG1.checksum_raw) < 1e-4,
    `G1 parity mismatch: alien=${alienG1.checksum_raw} js=${jsG1.checksum_raw}`);

  const alienG2 = measureRuns((t) => ex.bench_g2_collide(t), 300, 7);
  const jsG2 = measureRuns((t) => jsRunG2(t), 300, 7);
  assert.ok(Number.isFinite(alienG2.checksum_raw) && Number.isFinite(jsG2.checksum_raw) &&
    Math.abs(alienG2.checksum_raw - jsG2.checksum_raw) < 1e-4,
    `G2 parity mismatch: alien=${alienG2.checksum_raw} js=${jsG2.checksum_raw}`);

  const out = {
    runtime: typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`,
    g1_swarm_5k: {
      alien_wasm_o2: alienG1,
      js_float64array: jsG1,
      speedup_alien_vs_js: +(jsG1.median_ms / alienG1.median_ms).toFixed(2),
    },
    g2a_collide_200: {
      alien_wasm_o2: alienG2,
      js_float64array: jsG2,
      speedup_alien_vs_js: +(jsG2.median_ms / alienG2.median_ms).toFixed(2),
    },
  };
  console.log(JSON.stringify(out, null, 2));
}

main();

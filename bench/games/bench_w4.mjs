// bench/games/bench_w4.mjs -- V8/JSC Wasm + matched JS Float64Array worker for bench/games/bench_w4.aln.
import fs from 'node:fs'; import os from 'node:os'; import { spawnSync } from 'node:child_process';
function rngNext(s) { let x = (s >>> 0) || 2463534242;
  x = (x ^ ((x << 13) >>> 0)) >>> 0; x = (x ^ (x >>> 17)) >>> 0; x = (x ^ ((x << 5) >>> 0)) >>> 0;
  return x || 2463534242; }
function agSinCore(x) {
  const PI = 3.141592653589793, TAU = 6.283185307179586, HALF = 1.5707963267948966;
  const k = Math.trunc(x * 0.15915494309189535), r0 = x - k * TAU;
  const r1 = r0 > PI ? r0 - TAU : (r0 < -PI ? r0 + TAU : r0);
  const r = r1 > HALF ? PI - r1 : (r1 < -HALF ? -PI - r1 : r1), r2 = r * r;
  return r + r * r2 * (-1 / 6 + r2 * (1 / 120 + r2 * (-1 / 5040 + r2 * (1 / 362880 - r2 / 39916800)))); }
function seedXY(n, seed, w, h, buf) {
  for (let i = 0, r = seed >>> 0; i < n; i++) { const r1 = rngNext(r), r2 = rngNext(r1);
    buf[i] = ((r1 & 16777215) / 16777216.0) * w; buf[n + i] = ((r2 & 16777215) / 16777216.0) * h; r = r2; } }
function jsSwarmChase(n, px, py, spd, dt, hitR, xs, ys) {
  const step = spd * dt, hr2 = hitR * hitR; let hits = 0;
  for (let i = 0; i < n; i++) { const x0 = xs[i], y0 = ys[i], dx = px - x0, dy = py - y0;
    const inv = step / Math.sqrt(dx * dx + dy * dy + 1e-6); xs[i] = x0 + dx * inv; ys[i] = y0 + dy * inv; }
  for (let i = 0; i < n; i++) { const dx = px - xs[i], dy = py - ys[i];
    if (dx * dx + dy * dy < hr2) { hits++; xs[i] = xs[i] < px ? 20.0 : 1260.0; } }
  return hits; }
function jsRunG1(ticks) {
  const dt = 0.016666666666666666, ex = new Float64Array(5000), ey = new Float64Array(5000);
  const gx = new Float64Array(1000), gy = new Float64Array(1000);
  for (let i = 0, r = 1337; i < 5000; i++) { const r1 = rngNext(r), r2 = rngNext(r1);
    ex[i] = ((r1 & 16777215) / 16777216.0) * 1280.0; ey[i] = ((r2 & 16777215) / 16777216.0) * 800.0; r = r2; }
  for (let i = 0, r = 7331; i < 1000; i++) { const r1 = rngNext(r), r2 = rngNext(r1);
    gx[i] = ((r1 & 16777215) / 16777216.0) * 1280.0; gy[i] = ((r2 & 16777215) / 16777216.0) * 800.0; r = r2; }
  const px = new Float64Array(512).fill(640.0), py = new Float64Array(512).fill(400.0); let hits = 0;
  for (let t = 0; t < ticks; t++) {
    const ang = t * 0.04, plx = 640.0 + 200.0 * agSinCore(ang + 1.5707963267948966);
    const ply = 400.0 + 140.0 * agSinCore(ang);
    for (let i = 0; i < 512; i++) { px[i] += dt * 180.0; py[i] += dt * -90.0; }
    hits += jsSwarmChase(5000, plx, ply, 95.0, dt, 24.0, ex, ey);
    hits += jsSwarmChase(1000, plx, ply, 160.0, dt, 28.0, gx, gy); }
  let sum = hits; for (let i = 0; i < 5000; i++) sum += ex[i] + ey[i];
  for (let i = 0; i < 1000; i++) sum += gx[i] + gy[i];
  for (let i = 0; i < 512; i++) sum += px[i] + py[i]; return sum; }
function jsRunG2(ticks) {
  const n = 200, dt = 0.016666666666666666, grav = 620.0, rad = 14.0, dmin = 2.0 * rad, r2 = dmin * dmin;
  const maxx = 640.0 - rad, buf = new Float64Array(801); seedXY(n, 4242, 600.0, 520.0, buf);
  for (let t = 0; t < ticks; t++) {
    for (let i = 0; i < n; i++) { const vx0 = buf[2 * n + i] * 0.994, vy0 = (buf[3 * n + i] + grav * dt) * 0.994;
      const x1 = buf[i] + vx0 * dt, y1 = buf[n + i] + vy0 * dt;
      const fx = x1 < rad ? rad : (x1 > maxx ? maxx : x1), fvx = (x1 < rad || x1 > maxx) ? -0.45 * vx0 : vx0;
      const fy = y1 > maxx ? maxx : y1, fvy = y1 > maxx ? -0.45 * vy0 : vy0;
      buf[i] = fx; buf[n + i] = fy; buf[2 * n + i] = fvx; buf[3 * n + i] = fvy; }
    for (let i = 0; i < n - 1; i++) { let xi = buf[i], yi = buf[n + i], ct = 0;
      for (let j = i + 1; j < n; j++) { const xj = buf[j], yj = buf[n + j], dx = xj - xi, dy = yj - yi;
        const d2 = dx * dx + dy * dy;
        if (d2 < r2 && d2 > 1e-8) { const dist = Math.sqrt(d2), ov = 0.45 * (dmin - dist), inv = ov / dist;
          const ox = dx * inv, oy = dy * inv; buf[j] = xj + ox; buf[n + j] = yj + oy; xi -= ox; yi -= oy; ct++; } }
      buf[i] = xi; buf[n + i] = yi; buf[4 * n] += ct; } }
  let sum = buf[800]; for (let i = 0; i < 400; i++) sum += buf[i]; return sum; }
const C = fs.constants, readReg = (p) => { const fd = fs.openSync(p, C.O_RDONLY | C.O_NOFOLLOW | C.O_NONBLOCK);
  try { if (!fs.fstatSync(fd).isFile()) throw new Error(`not regular: ${p}`); return fs.readFileSync(fd); }
  finally { fs.closeSync(fd); } };
const time = (fn, w, t, runs) => { if (w > 0) fn(w); const samples = [], checksums = [];
  for (let r = 0; r < runs; r++) { const t0 = performance.now(), v = fn(t); samples.push(performance.now() - t0);
    checksums.push(v); } return { samples, checksums }; };
const args = process.argv.slice(2), okInt = (s, lo, hi) => /^\d{1,6}$/.test(s) && +s >= lo && +s <= hi;
if (args[0] !== '--worker') {
  const d = import.meta.dirname, rt = `${d}/../..`, hasE = args.some((a) => /^--engine(=|$)/.test(a));
  const ef = hasE ? [] : ['--engine', process.execPath, ...(process.execArgv || []).map((a) => `--engine-arg=${a}`)];
  const av = ['--lib-dir', `${rt}/lib`, '--lib-dir', d, `${d}/bench_w4.aln`, ...ef, ...args];
  const r = spawnSync(process.env.ALIEN_RUN || `${rt}/build/alien-run`, av, { stdio: 'inherit' });
  if (r.error) try { fs.writeSync(2, `bench_w4.mjs: ${r.error.message}\n`); } catch {}
  process.exit(r.error ? 1 : (r.signal ? 128 + (os.constants.signals[r.signal] || 1) : (r.status ?? 1))); }
const [, wp, ws, ts, rs] = args, w = +ws, t = +ts, r = +rs;
if (args.length !== 5 || !okInt(ws, 0, 10000) || !okInt(ts, 1, 100000) || !okInt(rs, 1, 1000)) throw new Error('usage');
const ex = new WebAssembly.Instance(new WebAssembly.Module(readReg(wp)), {}).exports; ex.alien_lib_init();
const runtime = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
const wire = (o) => JSON.stringify(o, (_, v) => (Object.is(v, -0) ? '-0' : v)).replaceAll('"-0"', '-0.0'); // Not 0.
fs.writeSync(1, `${wire({ runtime, warmup: w, ticks: t, runs: r, alien_g1: time(ex.bench_g1_swarm, w, t, r),
  js_g1: time(jsRunG1, w, t, r), alien_g2: time(ex.bench_g2_collide, w, t, r), js_g2: time(jsRunG2, w, t, r) })}\n`);

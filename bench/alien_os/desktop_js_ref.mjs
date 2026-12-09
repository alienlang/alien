#!/usr/bin/env node
// bench/alien_os/desktop_js_ref.mjs -- V8 JavaScript comparison twin + Wasm32 benchmark runner
// for AlienOS Desktop Shell Section 11.1 targets (Node v24).

import fs from 'node:fs';
import { performance } from 'node:perf_hooks';

function percentile(arr, p) {
  const s = [...arr].sort((a, b) => a - b);
  return s[Math.min(s.length - 1, Math.floor((s.length - 1) * p))];
}

function benchJsTwin() {
  const W = 1280, H = 800, SH = 40, ITERS = 60;
  const fb = new Uint8Array(W * H * 4);
  const surf10 = new Uint8Array(400 * 256 * 4).fill(0x55);
  const surf100 = new Uint8Array(W * (H - SH) * 4).fill(0x66);
  const stripRef = new Uint8Array(W * SH * 4).fill(0x22);
  let sink = 0;

  // 1. Root 6 commit check (non-constant inputs so V8 cannot constant-fold away)
  const r6 = [];
  const checkRoot6 = (live, boot, lboot, owner, dom, gen, lgen, rights, sinks, seq, lseq, acked, cfg) =>
    (live === 1 && boot === lboot && owner === dom && gen === lgen &&
     (rights & 1) === 1 && (sinks & 2) === 2 && seq > lseq && acked === cfg) ? 1 : 0;
  for (let i = 0; i < ITERS; i++) {
    const t0 = performance.now();
    let acc = 0;
    const b = 7 + (i & 1);
    for (let k = 0; k < 50000; k++) {
      acc += checkRoot6(1, b, b, 6, 6, 1, 1, 5, 2, k + 1, k, 1, 1);
    }
    r6.push(((performance.now() - t0) * 1e6) / 50000);
    sink ^= acc;
  }

  // 2. Composite 1280x800 @ 10% clustered damage (400x256)
  const blitOpaque = (dst, dw, dx, dy, src, sw, w, h) => {
    const rowBytes = w * 4;
    for (let row = 0; row < h; row++) {
      const doff = ((dy + row) * dw + dx) * 4;
      const soff = row * sw * 4;
      dst.set(src.subarray(soff, soff + rowBytes), doff);
    }
  };
  for (let i = 0; i < 5; i++) blitOpaque(fb, W, 80, 120, surf10, 400, 400, 256);
  const c10 = [];
  for (let i = 0; i < ITERS; i++) {
    const t0 = performance.now();
    blitOpaque(fb, W, 80, 120, surf10, 400, 400, 256);
    c10.push((performance.now() - t0) * 1000);
    sink ^= fb[(i * 97) & 65535];
  }

  // 3. Composite 1280x800 @ 100% full damage (contiguous fill + full-width set + strip set)
  const c100 = [];
  for (let i = 0; i < 5; i++) {
    fb.fill(0x11);
    fb.set(surf100, SH * W * 4);
    fb.set(stripRef, 0);
  }
  for (let i = 0; i < ITERS; i++) {
    const t0 = performance.now();
    fb.fill(0x11);
    fb.set(surf100, SH * W * 4);
    fb.set(stripRef, 0);
    c100.push((performance.now() - t0) * 1000);
    sink ^= fb[(i * 131) & 65535];
  }

  // 4. Matched strip render into fresh scratch buffer + full 204,800-byte self-check (with warmup)
  const fillRectJs = (buf, bw, bh, x0, y0, w, h, rgba) => {
    const r = (rgba >>> 24) & 255, g = (rgba >>> 16) & 255, b = (rgba >>> 8) & 255;
    const row0 = (y0 * bw + x0) * 4;
    for (let i = 0; i < w; i++) {
      const o = row0 + i * 4;
      buf[o] = r; buf[o + 1] = g; buf[o + 2] = b; buf[o + 3] = 255;
    }
    const span = buf.subarray(row0, row0 + w * 4);
    for (let y = y0 + 1; y < y0 + h; y++) buf.set(span, (y * bw + x0) * 4);
  };
  const drawTextJs = (buf, bw, bh, x, y, s, rgba) => {
    const r = (rgba >>> 24) & 255, g = (rgba >>> 16) & 255, b = (rgba >>> 8) & 255;
    for (let ci = 0; ci < s.length; ci++) {
      const ch = s.charCodeAt(ci), gx = x + ci * 8;
      if (gx >= bw) break;
      for (let row = 0; row < 16; row++) {
        const py = y + row;
        if (py < 0 || py >= bh) continue;
        const bits = (((ch * 31 + row * 17) ^ 0x5a) & 0x7e);
        for (let col = 0; col < 8; col++) {
          if ((bits & (1 << (7 - col))) && gx + col >= 0 && gx + col < bw) {
            const o = (py * bw + gx + col) * 4;
            buf[o] = r; buf[o + 1] = g; buf[o + 2] = b; buf[o + 3] = 255;
          }
        }
      }
    }
  };
  const renderStripJs = (buf) => {
    fillRectJs(buf, W, SH, 0, 0, W, SH, 0x161b22ff);
    fillRectJs(buf, W, SH, 0, SH - 1, W, 1, 0x30363dff);
    fillRectJs(buf, W, SH, 4, 4, 88, SH - 8, 0x1f6febff);
    drawTextJs(buf, W, SH, 12, 12, 'Alien', 0xf0f6fcff);
    drawTextJs(buf, W, SH, 108, 12, 'AlienPic [app]', 0xe6edf3ff);
    const sx = W - 104 - 3 * 124;
    fillRectJs(buf, W, SH, sx, 4, 118, SH - 8, 0xda3633ff);
    drawTextJs(buf, W, SH, sx + 8, 12, 'CAM:AlienPic', 0xffffffff);
    fillRectJs(buf, W, SH, sx + 124, 4, 118, SH - 8, 0x21262dff);
    fillRectJs(buf, W, SH, sx + 248, 4, 118, SH - 8, 0x21262dff);
    drawTextJs(buf, W, SH, W - 92, 12, '12:00', 0xc9d1d9ff);
  };
  renderStripJs(stripRef);
  fb.set(stripRef, 0);
  const st = [];
  for (let i = 0; i < 5; i++) {
    const sc = new Uint8Array(W * SH * 4);
    renderStripJs(sc);
    if (Buffer.compare(Buffer.from(fb.buffer, 0, sc.length), Buffer.from(sc.buffer)) !== 0) throw new Error('js strip mismatch');
  }
  for (let i = 0; i < ITERS; i++) {
    const t0 = performance.now();
    const sc = new Uint8Array(W * SH * 4);
    renderStripJs(sc);
    const eq = Buffer.compare(Buffer.from(fb.buffer, 0, sc.length), Buffer.from(sc.buffer)) === 0 ? 1 : 0;
    st.push((performance.now() - t0) * 1000);
    if (eq !== 1) throw new Error('js strip verify failed');
    sink ^= eq;
  }

  return {
    sink,
    root6_ns: { p50: Number(percentile(r6, 0.5).toFixed(2)), p99: Number(percentile(r6, 0.99).toFixed(2)) },
    comp10_us: { p50: Number(percentile(c10, 0.5).toFixed(2)), p99: Number(percentile(c10, 0.99).toFixed(2)) },
    comp100_us: { p50: Number(percentile(c100, 0.5).toFixed(2)), p99: Number(percentile(c100, 0.99).toFixed(2)) },
    strip_us: { p50: Number(percentile(st, 0.5).toFixed(2)), p99: Number(percentile(st, 0.99).toFixed(2)) },
  };
}

async function benchWasmModule(wasmPath) {
  if (!wasmPath || !fs.existsSync(wasmPath)) return null;
  const bytes = fs.readFileSync(wasmPath);
  const inst = new WebAssembly.Instance(new WebAssembly.Module(bytes), {});
  const e = inst.exports;
  e.alien_lib_init();
  e.bench_init();
  const sample = (fn, iters, div = 1, check = null) => {
    for (let i = 0; i < 3; i++) {
      const rv = fn();
      if (check) check(rv);
    }
    const out = [];
    for (let i = 0; i < iters; i++) {
      const t0 = performance.now();
      const rv = fn();
      out.push(((performance.now() - t0) * 1000) / div);
      if (check) check(rv);
    }
    return { p50: Number(percentile(out, 0.5).toFixed(2)), p99: Number(percentile(out, 0.99).toFixed(2)) };
  };
  // Measure pure kernel loops amortized over reps and validate every Wasm result outside timing.
  const r6 = sample(() => e.bench_root6(50000n), 40, 50, (v) => { if (v !== 50000n) throw new Error(`root6=${v}`); });
  const compact48 = sample(() => e.bench_compact48(20n), 30, 20, (v) => { if (v !== 20n) throw new Error(`compact48=${v}`); });
  const route = sample(() => e.bench_route(200n), 40, 200, (v) => { if (v <= 0n) throw new Error(`route=${v}`); });
  const comp10 = sample(() => e.bench_comp10(80n), 25, 80, (v) => { if (v !== 85n) throw new Error(`comp10=${v}`); });
  const comp100 = sample(() => e.bench_comp100(120n), 15, 120, (v) => {
    const want = 34n + (102n << 8n) + (102n << 16n);
    if (v !== want) throw new Error(`comp100=${v} want=${want}`);
  });
  const strip = sample(() => e.bench_strip(25n), 25, 25, (v) => { if (v !== 25n) throw new Error(`strip=${v}`); });
  const still = sample(() => e.bench_still_png(1n), 10, 1, (v) => { if (v <= 0n) throw new Error(`still=${v}`); });
  return {
    root6_ns: { p50: Number(r6.p50.toFixed(2)), p99: Number(r6.p99.toFixed(2)) },
    compact48_us: compact48,
    route_us: route,
    comp10_us: comp10,
    comp100_us: comp100,
    strip_us: strip,
    still_ms: { p50: Number((still.p50 / 1000).toFixed(2)), p99: Number((still.p99 / 1000).toFixed(2)) },
  };
}

const wasmArg = process.argv[2] || '';
const jsRes = benchJsTwin();
const wasmRes = await benchWasmModule(wasmArg);
console.log(JSON.stringify({ js_v8: jsRes, alien_wasm32: wasmRes }));

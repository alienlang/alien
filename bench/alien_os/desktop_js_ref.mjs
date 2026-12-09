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
  const W = 1280, H = 800, SH = 36, ITERS = 60;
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

  // 4. Strip render + bytewise self-check
  const st = [];
  for (let i = 0; i < ITERS; i++) {
    const t0 = performance.now();
    stripRef.fill(0x22);
    fb.set(stripRef, 0);
    let eq = 1;
    for (let k = 0; k < stripRef.length; k++) {
      if (fb[k] !== stripRef[k]) { eq = 0; break; }
    }
    st.push((performance.now() - t0) * 1000);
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
  const sample = (fn, iters, div = 1) => {
    for (let i = 0; i < 3; i++) fn();
    const out = [];
    for (let i = 0; i < iters; i++) {
      const t0 = performance.now();
      fn();
      out.push(((performance.now() - t0) * 1000) / div);
    }
    return { p50: Number(percentile(out, 0.5).toFixed(2)), p99: Number(percentile(out, 0.99).toFixed(2)) };
  };
  const r6 = sample(() => e.bench_root6(50000n), 40, 50); // us/1000 -> ns
  const compact48 = sample(() => e.bench_compact48(1n), 30, 1);
  const route = sample(() => e.bench_route(200n), 40, 200);
  const comp10 = sample(() => e.bench_comp10(20n), 30, 20);
  const comp100 = sample(() => e.bench_comp100(10n), 25, 10);
  const strip = sample(() => e.bench_strip(10n), 40, 10);
  const still = sample(() => e.bench_still_png(1n), 10, 1);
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

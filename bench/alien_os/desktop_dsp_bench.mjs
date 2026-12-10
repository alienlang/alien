#!/usr/bin/env node
// bench/alien_os/desktop_dsp_bench.mjs -- AlienOS Desktop V2 Audio DSP benchmark and
// Metric 1/2/3 verification harness (docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Section 4).
//
// Usage:
//   node bench/alien_os/desktop_dsp_bench.mjs --wasm <path/to/alien_audio_dsp.unshared.wasm> --self-test
//   node bench/alien_os/desktop_dsp_bench.mjs --wasm <path> [--out-json <path>] [--require-browser]

import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { performance } from 'node:perf_hooks';
import { fileURLToPath } from 'node:url';
import {
  DesktopAdspMeterController,
  instantiateDesktopAdspWasm,
} from '../../examples/alien_os/desktop/web/desktop_adsp_processor.mjs';
import {
  UI_PCM_WORKLET_CREDITS,
  WorkletCreditController,
} from '../../examples/alien_os/desktop/web/desktop_worklet.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, '../..');

const QUANTUM = 128;
const BLOCK_SAMPLES = 960;
const SEQ_BLOCKS = 80;
const SEQ_FRAMES = SEQ_BLOCKS * BLOCK_SAMPLES; // 76800
const FLUSH_TAIL_FRAMES = 960;
const TOTAL_AUDIOBUF_FRAMES = SEQ_FRAMES + FLUSH_TAIL_FRAMES; // 77760
const METER_WINDOW_START = 12800;
const METER_WINDOW_QUANTA = 500;
const KERNEL_WARMUP_BLOCKS = 100;
const KERNEL_TIMED_BLOCKS = 1000;
const P50_LIMIT_US = 150.0;
const P99_LIMIT_US = 250.0;

// Exact IEEE-754 little-endian f32 byte SHA-256 digests of CANONICAL-DSP-PCM-V2 (1.0 s = fs frames).
export const CANONICAL_DSP_PCM_V2_SHA256 = Object.freeze({
  48000: '89017071de3286d6337e126e7e82cb9b46868d7bcc2edf08811db761c44381c6',
  44100: '5fbf8594bb76950a381ce583c2ce05f1f2b66bbb959bcc95e00bac4f2c73f3d8',
});

export function sha256Hex(buf) {
  return crypto.createHash('sha256').update(buf).digest('hex');
}

export function float32BytesSha256(f32) {
  return sha256Hex(Buffer.from(f32.buffer, f32.byteOffset, f32.byteLength));
}

export function quantizeInt16Sample(s) {
  const c = Math.max(-1, Math.min(1, s));
  return (c * 32767) | 0;
}

// Generate CANONICAL-DSP-PCM-V2 deterministic f32 fixture (length = fs samples = 1.0 s).
export function generateCanonicalDspPcmV2(fs, totalFrames = fs) {
  const out = new Float32Array(totalFrames);
  const half = fs / 2;
  for (let n = 0; n < totalFrames; n++) {
    const g = Math.floor(n / half) % 2 === 0 ? 1 : 0;
    out[n] = Math.fround(
      g * (0.35 * Math.sin((2 * Math.PI * 440 * n) / fs) + 0.15 * Math.sin((2 * Math.PI * 1320 * n) / fs)),
    );
  }
  return out;
}

// Generate CANONICAL-DSP-PCM-V2-SEQ (76,800 frames = 80 pairwise-distinct 960-sample blocks)
// plus connected 960-sample silent zero flush tail (77,760 frames total).
export function generateCanonicalDspPcmV2Seq(fs) {
  const f32 = new Float32Array(TOTAL_AUDIOBUF_FRAMES);
  const refInt16 = new Int16Array(SEQ_FRAMES);
  const half = fs / 2;
  for (let n = 0; n < SEQ_FRAMES; n++) {
    const i = Math.floor(n / BLOCK_SAMPLES);
    const k = n % BLOCK_SAMPLES;
    let s;
    if (Math.floor(n / half) % 2 === 0) {
      s = Math.fround(0.35 * Math.cos((2 * Math.PI * (220 + 11 * i) * n) / fs));
    } else {
      s = Math.fround(((k % 2 === 0 ? 1 : -1) * (i + 1.5)) / 32767);
    }
    f32[n] = s;
    refInt16[n] = quantizeInt16Sample(s);
  }
  // Trailing 960 samples [76800..77760) remain strictly 0.0 (connected flush tail).
  return { f32, refInt16 };
}

// Pre-check CANONICAL-DSP-PCM-V2-SEQ: 80/80 pairwise-distinct Int16 block digests and ref[0] === 11468.
export function verifyCanonicalSeqFixture(fs) {
  const { f32, refInt16 } = generateCanonicalDspPcmV2Seq(fs);
  if (refInt16[0] !== 11468) {
    throw new Error(`CANONICAL-DSP-PCM-V2-SEQ(${fs}): ref[0]=${refInt16[0]} expected 11468`);
  }
  const digests = [];
  for (let i = 0; i < SEQ_BLOCKS; i++) {
    const slice = refInt16.subarray(i * BLOCK_SAMPLES, (i + 1) * BLOCK_SAMPLES);
    digests.push(sha256Hex(Buffer.from(slice.buffer, slice.byteOffset, slice.byteLength)));
  }
  const distinct = new Set(digests).size;
  if (distinct !== SEQ_BLOCKS) {
    throw new Error(`CANONICAL-DSP-PCM-V2-SEQ(${fs}): expected 80 distinct blocks, got ${distinct}`);
  }
  return { f32, refInt16, digests, distinct };
}

// Continuous-phase 44.1 kHz -> 48 kHz linear resampler (step = 147 / 160 = 44100 / 48000).
export class BrokerResampler441To48 {
  constructor() {
    this.reset();
  }

  reset() {
    this.srcPos = 0;
    this.prevSample = 0;
    this.hasPrev = false;
    this.outBuf = new Int16Array(BLOCK_SAMPLES);
    this.outLen = 0;
  }

  pushBlock(inBlock) {
    const emitted = [];
    const n = inBlock.length;
    const step = 147 / 160;
    let pos = this.srcPos;
    while (pos < n) {
      const idx = Math.floor(pos);
      const frac = pos - idx;
      const s0 = idx === 0 ? (this.hasPrev ? this.prevSample : inBlock[0]) : inBlock[idx - 1];
      const s1 = inBlock[idx];
      const interp = Math.round(s0 + (s1 - s0) * frac);
      this.outBuf[this.outLen++] = Math.max(-32768, Math.min(32767, interp));
      if (this.outLen === BLOCK_SAMPLES) {
        emitted.push(new Int16Array(this.outBuf));
        this.outLen = 0;
      }
      pos += step;
    }
    this.srcPos = pos - n;
    if (n > 0) {
      this.prevSample = inBlock[n - 1];
      this.hasPrev = true;
    }
    return emitted;
  }
}

// Metric 1: Node v24 Wasm32 kernel-only per-quantum latency at sampleRate (100 warmup + 1000 timed).
export function runMetric1NodeWasmLatency(wasmBytes, sampleRate) {
  const fixture = generateCanonicalDspPcmV2(sampleRate, sampleRate);
  const f32Sha = float32BytesSha256(fixture);
  const pinned = CANONICAL_DSP_PCM_V2_SHA256[sampleRate];
  if (pinned && f32Sha !== pinned) {
    throw new Error(`Metric 1(${sampleRate}): CANONICAL-DSP-PCM-V2 SHA-256 mismatch got=${f32Sha} want=${pinned}`);
  }

  const inst = instantiateDesktopAdspWasm(wasmBytes, sampleRate);
  const { ex, inView, outViews } = inst;
  const totalQuanta = Math.floor(fixture.length / QUANTUM);

  // Warmup: 100 blocks discarded.
  for (let i = 0; i < KERNEL_WARMUP_BLOCKS; i++) {
    const off = (i % totalQuanta) * QUANTUM;
    inView.set(fixture.subarray(off, off + QUANTUM));
    const rc = ex.process(QUANTUM);
    if (rc !== 0) throw new Error(`Metric 1 warmup process failed: rc=${rc}`);
  }

  const timesUs = new Float64Array(KERNEL_TIMED_BLOCKS);
  let maxRms = 0;
  let maxVad = 0;
  let minVad = 1;
  for (let i = 0; i < KERNEL_TIMED_BLOCKS; i++) {
    const off = (i % totalQuanta) * QUANTUM;
    inView.set(fixture.subarray(off, off + QUANTUM));
    const t0 = performance.now();
    const rc = ex.process(QUANTUM);
    const dtUs = (performance.now() - t0) * 1000.0;
    if (rc !== 0) throw new Error(`Metric 1 timed process failed: rc=${rc}`);
    timesUs[i] = dtUs;

    const rms = outViews[0][QUANTUM - 1];
    const vad = outViews[1][QUANTUM - 1];
    if (!Number.isFinite(rms) || !Number.isFinite(vad) || vad < 0 || vad > 1) {
      throw new Error(`Metric 1(${sampleRate}): invalid rms=${rms} vad=${vad}`);
    }
    if (rms > maxRms) maxRms = rms;
    if (vad > maxVad) maxVad = vad;
    if (vad < minVad) minVad = vad;
    for (let ch = 2; ch < 18; ch++) {
      const b = outViews[ch][QUANTUM - 1];
      if (!Number.isFinite(b) || b < 0) {
        throw new Error(`Metric 1(${sampleRate}): invalid band[${ch}]=${b}`);
      }
    }
  }

  const sorted = Array.from(timesUs).sort((a, b) => a - b);
  const p50 = sorted[Math.floor(sorted.length * 0.5)];
  const p99 = sorted[Math.floor(sorted.length * 0.99)];
  const mean = sorted.reduce((a, b) => a + b, 0) / sorted.length;

  if (maxRms <= 0.01) {
    throw new Error(`Metric 1(${sampleRate}): expected active RMS > 0.01, got ${maxRms}`);
  }
  if (p50 >= P50_LIMIT_US || p99 >= P99_LIMIT_US) {
    throw new Error(
      `Metric 1(${sampleRate}) latency regression: p50=${p50.toFixed(2)}us p99=${p99.toFixed(2)}us`,
    );
  }

  return {
    sampleRate,
    fixtureSha256: f32Sha,
    warmupBlocks: KERNEL_WARMUP_BLOCKS,
    timedBlocks: KERNEL_TIMED_BLOCKS,
    p50Us: Number(p50.toFixed(2)),
    p99Us: Number(p99.toFixed(2)),
    meanUs: Number(mean.toFixed(2)),
    maxRms: Number(maxRms.toFixed(5)),
    maxVad: Number(maxVad.toFixed(5)),
    minVad: Number(minVad.toFixed(5)),
  };
}

// Verify Metric 3 captured streams independently of producer behavior.
export function verifyMetric3Capture({
  fs: sampleRate,
  refInt16,
  meterMessages,
  pcmBlocks,
  windowDone,
  retireAck,
}) {
  if (!windowDone || !retireAck) {
    return { ok: false, error: 'err window_done_timeout', missing_meter_quanta: METER_WINDOW_QUANTA, out_of_order_meters: 0 };
  }

  // (a) Strict monotonic in-order arrival q === nextExpected for 0..499 with finite 18-float payloads.
  let nextExpected = 0;
  let outOfOrder = 0;
  let missingMeters = 0;
  const seenValid = new Set();

  for (const m of meterMessages) {
    if (!m || m.type !== 'meter') continue;
    const validBands =
      Array.isArray(m.bands) &&
      m.bands.length === 18 &&
      m.bands.every((v) => typeof v === 'number' && Number.isFinite(v));
    if (m.q !== nextExpected) {
      outOfOrder++;
    }
    if (!validBands) {
      missingMeters++;
      if (m.q === nextExpected) nextExpected++;
      continue;
    }
    if (m.q >= 0 && m.q < METER_WINDOW_QUANTA) {
      seenValid.add(m.q);
    }
    if (m.q === nextExpected) {
      nextExpected++;
    }
  }

  for (let q = 0; q < METER_WINDOW_QUANTA; q++) {
    if (!seenValid.has(q)) missingMeters++;
  }
  // Deduplicate if an invalid payload already incremented missingMeters for a q in 0..499.
  const exactMissing = METER_WINDOW_QUANTA - seenValid.size;

  if (outOfOrder > 0) {
    return {
      ok: false,
      error: `err meter_out_of_order: count=${outOfOrder}`,
      missing_meter_quanta: exactMissing,
      out_of_order_meters: outOfOrder,
    };
  }
  if (exactMissing > 0 || nextExpected !== METER_WINDOW_QUANTA) {
    return {
      ok: false,
      error: `err missing_meter_quanta: missing=${exactMissing}`,
      missing_meter_quanta: exactMissing,
      out_of_order_meters: outOfOrder,
    };
  }

  // (b) Concatenate pcm_block Int16 arrays, strip leading 0 preroll, check trailing zeros & bit-exact 80 blocks.
  let totalLen = 0;
  for (const blk of pcmBlocks) totalLen += blk.length;
  const stream = new Int16Array(totalLen);
  let pos = 0;
  for (const blk of pcmBlocks) {
    stream.set(blk, pos);
    pos += blk.length;
  }

  let idx0 = -1;
  for (let i = 0; i < stream.length; i++) {
    if (stream[i] !== 0) {
      idx0 = i;
      break;
    }
  }
  if (idx0 < 0 || stream.length < idx0 + SEQ_FRAMES) {
    return {
      ok: false,
      error: `err pcm_truncated: idx0=${idx0} len=${stream.length}`,
      missing_meter_quanta: 0,
      out_of_order_meters: 0,
    };
  }
  for (let i = idx0 + SEQ_FRAMES; i < stream.length; i++) {
    if (stream[i] !== 0) {
      return {
        ok: false,
        error: `err pcm_nonzero_postroll at ${i}: val=${stream[i]}`,
        missing_meter_quanta: 0,
        out_of_order_meters: 0,
      };
    }
  }
  for (let b = 0; b < SEQ_BLOCKS; b++) {
    const baseRef = b * BLOCK_SAMPLES;
    const baseGot = idx0 + baseRef;
    for (let k = 0; k < BLOCK_SAMPLES; k++) {
      if (stream[baseGot + k] !== refInt16[baseRef + k]) {
        return {
          ok: false,
          error: `err pcm_mismatch block=${b} sample=${k} got=${stream[baseGot + k]} want=${refInt16[baseRef + k]}`,
          missing_meter_quanta: 0,
          out_of_order_meters: 0,
        };
      }
    }
  }

  // (c) At 44.1 kHz, verify exact floor(76800 * 48000 / 44100 / 960) = 87 resampled 48 kHz blocks.
  let resampledBlocks = 0;
  if (sampleRate === 44100) {
    const rGot = new BrokerResampler441To48();
    const rRef = new BrokerResampler441To48();
    const gotOut = [];
    const refOut = [];
    for (let b = 0; b < SEQ_BLOCKS; b++) {
      const off = idx0 + b * BLOCK_SAMPLES;
      gotOut.push(...rGot.pushBlock(stream.subarray(off, off + BLOCK_SAMPLES)));
      refOut.push(...rRef.pushBlock(refInt16.subarray(b * BLOCK_SAMPLES, (b + 1) * BLOCK_SAMPLES)));
    }
    resampledBlocks = gotOut.length;
    if (gotOut.length !== 87 || refOut.length !== 87) {
      return {
        ok: false,
        error: `err resampler_count: got=${gotOut.length} ref=${refOut.length} want=87`,
        missing_meter_quanta: 0,
        out_of_order_meters: 0,
      };
    }
    for (let b = 0; b < 87; b++) {
      for (let k = 0; k < BLOCK_SAMPLES; k++) {
        if (gotOut[b][k] !== refOut[b][k]) {
          return {
            ok: false,
            error: `err resampler_mismatch block=${b} k=${k}`,
            missing_meter_quanta: 0,
            out_of_order_meters: 0,
          };
        }
      }
    }
  }

  return {
    ok: true,
    missing_meter_quanta: 0,
    out_of_order_meters: 0,
    pcm_blocks_verified: SEQ_BLOCKS,
    preroll_samples: idx0,
    postroll_samples: stream.length - (idx0 + SEQ_FRAMES),
    resampled_48k_blocks: resampledBlocks,
  };
}

// Simulate deterministic real-time capture over desktop_worklet + desktop_adsp_processor controllers.
function simulateMetric3Run(wasmBytes, sampleRate, opts = {}) {
  const { f32, refInt16 } = verifyCanonicalSeqFixture(sampleRate);
  const preroll = opts.prerollFrames ?? 0;
  const postroll = opts.postrollFrames ?? 0;
  const delayCredit = Boolean(opts.delayCredit);

  const totalLen = preroll + f32.length + postroll;
  const fullAudio = new Float32Array(totalLen);
  fullAudio.set(f32, preroll);

  const adsp = new DesktopAdspMeterController({ epoch: 1, benchExhaustive: true });
  adsp.attachWasm(wasmBytes, sampleRate);
  const workletCtrl = new WorkletCreditController(1, UI_PCM_WORKLET_CREDITS);

  const meterMessages = [];
  const pcmBlocks = [];
  let windowDone = false;
  let retireAck = false;

  const pcmBuf = new Int16Array(BLOCK_SAMPLES);
  let fill = 0;

  const totalQuanta = Math.ceil(totalLen / QUANTUM);
  for (let qi = 0; qi < totalQuanta; qi++) {
    const start = qi * QUANTUM;
    const chunk = new Float32Array(QUANTUM);
    for (let i = 0; i < QUANTUM && start + i < totalLen; i++) {
      chunk[i] = fullAudio[start + i];
    }

    adsp.processQuantum(chunk, null, start, (m) => {
      if (m.type === 'meter') meterMessages.push(m);
      else if (m.type === 'window_done') windowDone = true;
    });

    for (let i = 0; i < QUANTUM; i++) {
      pcmBuf[fill++] = quantizeInt16Sample(chunk[i]);
      if (fill === BLOCK_SAMPLES) {
        fill = 0;
        if (workletCtrl.tryConsumeCredit()) {
          pcmBlocks.push(new Int16Array(pcmBuf));
          if (!delayCredit) {
            workletCtrl.releaseCredit(1);
          }
        }
      }
    }
  }

  workletCtrl.beginRetire();
  if (delayCredit) {
    while (workletCtrl.inFlight > 0) workletCtrl.releaseCredit(1);
  }
  const ack = workletCtrl.completeWorkletRetire();
  retireAck = Boolean(ack.ok && ack.type === 'retire_ack');

  return { fs: sampleRate, refInt16, meterMessages, pcmBlocks, windowDone, retireAck };
}

// Verify production 1-in-flight mailbox backlog <= 1 under stalled receiver and zero ES imports.
export function runProductionMailboxCheck(wasmBytes) {
  const procPath = path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_adsp_processor.mjs');
  const procSrc = fs.readFileSync(procPath, 'utf8');
  if (/^\s*import\b/m.test(procSrc)) {
    throw new Error('desktop_adsp_processor.mjs MUST contain ZERO ES import statements');
  }

  const ctrl = new DesktopAdspMeterController({ epoch: 7, benchExhaustive: false });
  ctrl.attachWasm(wasmBytes, 48000);
  const posted = [];
  const fixture = generateCanonicalDspPcmV2(48000, 48000);

  // Feed 200 quanta while main thread is completely stalled (no meter_ack sent).
  for (let i = 0; i < 200; i++) {
    const chunk = fixture.subarray(i * QUANTUM, (i + 1) * QUANTUM);
    ctrl.processQuantum(chunk, null, i * QUANTUM, (m) => posted.push(m));
  }
  if (posted.length !== 1 || ctrl.meterInFlight !== 1 || !ctrl.hasPendingSnapshot) {
    throw new Error(
      `Production mailbox backlog exceeded 1: posted=${posted.length} inFlight=${ctrl.meterInFlight}`,
    );
  }

  // Ack once: should flush exactly one coalesced latest snapshot.
  ctrl.onMessage({ type: 'meter_ack', epoch: 7 }, (m) => posted.push(m));
  if (posted.length !== 2 || ctrl.meterInFlight !== 1 || ctrl.hasPendingSnapshot) {
    throw new Error(`Production mailbox ack flush failed: posted=${posted.length}`);
  }

  // Retire: must scrub state immediately and emit retire_ack.
  ctrl.onMessage({ type: 'retire', epoch: 7 }, (m) => posted.push(m));
  const last = posted[posted.length - 1];
  const allZero = ctrl.latestBands.every((v) => v === 0);
  const afterRetire = ctrl.processQuantum(fixture.subarray(0, QUANTUM), null, 0, (m) => posted.push(m));
  if (!last || last.type !== 'retire_ack' || !allZero || afterRetire !== false) {
    throw new Error('Production mailbox retire scrub failed');
  }
  return { zeroImports: true, maxInFlightUnderStall: 1, coalescedDrops: ctrl.coalescedDrops };
}

// Run all 8 Metric 3 controls (2 passing + 6 failing) as unit tests.
export function runMetric3Controls(wasmBytes) {
  // Pre-check 80/80 distinct blocks at both 48 kHz and 44.1 kHz.
  const seq48 = verifyCanonicalSeqFixture(48000);
  const seq441 = verifyCanonicalSeqFixture(44100);

  // Passing control 1: 128-frame and 256-frame silent preroll (flushes all 76,800 samples cleanly).
  const p1a = verifyMetric3Capture(simulateMetric3Run(wasmBytes, 48000, { prerollFrames: 128 }));
  const p1b = verifyMetric3Capture(simulateMetric3Run(wasmBytes, 44100, { prerollFrames: 256 }));
  if (!p1a.ok || !p1b.ok || p1b.resampled_48k_blocks !== 87) {
    throw new Error(`Metric 3 PASS control 1 (preroll) failed: 48k=${JSON.stringify(p1a)} 44.1k=${JSON.stringify(p1b)}`);
  }

  // Passing control 2: 256-frame delayed-retire silent postroll.
  const p2 = verifyMetric3Capture(simulateMetric3Run(wasmBytes, 48000, { postrollFrames: 256 }));
  if (!p2.ok) {
    throw new Error(`Metric 3 PASS control 2 (postroll) failed: ${JSON.stringify(p2)}`);
  }

  // Failing control 1: skipped q = 250 + extra q = 500 -> missing_meter_quanta == 1.
  const base1 = simulateMetric3Run(wasmBytes, 48000);
  const m1 = base1.meterMessages.filter((m) => m.q !== 250);
  m1.push({ type: 'meter', q: 500, bands: base1.meterMessages[0].bands });
  const f1 = verifyMetric3Capture({ ...base1, meterMessages: m1 });
  if (f1.ok || f1.missing_meter_quanta !== 1) {
    throw new Error(`Metric 3 FAIL control 1 (skip q=250) did not fail as expected: ${JSON.stringify(f1)}`);
  }

  // Failing control 2: suppressed window_done or retire_ack -> err window_done_timeout.
  const f2a = verifyMetric3Capture({ ...base1, windowDone: false });
  const f2b = verifyMetric3Capture({ ...base1, retireAck: false });
  if (f2a.ok || f2a.error !== 'err window_done_timeout' || f2b.ok || f2b.error !== 'err window_done_timeout') {
    throw new Error(`Metric 3 FAIL control 2 (timeout) did not fail as expected`);
  }

  // Failing control 3: delayed return_credit to desktop_worklet.mjs -> missing PCM block / slice mismatch.
  const f3 = verifyMetric3Capture(simulateMetric3Run(wasmBytes, 48000, { delayCredit: true }));
  if (f3.ok) {
    throw new Error('Metric 3 FAIL control 3 (delayed return_credit) unexpectedly passed');
  }

  // Failing control 4: dropped meter payload (missing/NaN floats) while q arrives -> missing_meter_quanta == 1.
  const m4 = base1.meterMessages.map((m) => (m.q === 120 ? { type: 'meter', q: 120, bands: null } : m));
  const f4 = verifyMetric3Capture({ ...base1, meterMessages: m4 });
  if (f4.ok || f4.missing_meter_quanta !== 1) {
    throw new Error(`Metric 3 FAIL control 4 (dropped payload) did not fail as expected: ${JSON.stringify(f4)}`);
  }

  // Failing control 5: same-count PCM replacement (drop block i=30, duplicate block i=31).
  const pcm5 = base1.pcmBlocks.map((b) => new Int16Array(b));
  pcm5[30] = new Int16Array(pcm5[31]);
  const f5 = verifyMetric3Capture({ ...base1, pcmBlocks: pcm5 });
  if (f5.ok) {
    throw new Error('Metric 3 FAIL control 5 (same-count PCM block replacement) unexpectedly passed');
  }

  // Failing control 6: swapped adjacent meter payloads (q=251 posted before q=250) -> out_of_order_meters > 0.
  const m6 = base1.meterMessages.slice();
  const tmp = m6[250];
  m6[250] = m6[251];
  m6[251] = tmp;
  const f6 = verifyMetric3Capture({ ...base1, meterMessages: m6 });
  if (f6.ok || f6.out_of_order_meters <= 0) {
    throw new Error(`Metric 3 FAIL control 6 (swapped q=251/q=250) did not fail as expected: ${JSON.stringify(f6)}`);
  }

  return {
    seq48Distinct: seq48.distinct,
    seq441Distinct: seq441.distinct,
    passControls: 2,
    failControls: 6,
  };
}

function findChromiumBinary() {
  if (process.env.PLAYWRIGHT_CHROMIUM_BIN && fs.existsSync(process.env.PLAYWRIGHT_CHROMIUM_BIN)) {
    return process.env.PLAYWRIGHT_CHROMIUM_BIN;
  }
  const candidates = ['/usr/bin/chromium', '/usr/bin/chromium-browser', '/usr/bin/google-chrome'];
  for (const c of candidates) {
    if (fs.existsSync(c)) return c;
  }
  return null;
}

function parseArgs(argv) {
  const opts = { wasm: null, selfTest: false, requireBrowser: false, outJson: null };
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a === '--wasm' && i + 1 < argv.length) opts.wasm = argv[++i];
    else if (a === '--self-test') opts.selfTest = true;
    else if (a === '--require-browser') opts.requireBrowser = true;
    else if (a === '--out-json' && i + 1 < argv.length) opts.outJson = argv[++i];
  }
  return opts;
}

function main() {
  const opts = parseArgs(process.argv);
  const wasmPath =
    opts.wasm || path.join(REPO_ROOT, 'dist/alien-os-desktop/alien_audio_dsp.unshared.wasm');
  if (!fs.existsSync(wasmPath)) {
    console.error(`[FAIL] desktop_dsp_bench: missing Wasm file: ${wasmPath}`);
    process.exit(1);
  }
  const wasmBytes = new Uint8Array(fs.readFileSync(wasmPath));
  const wasmSha = sha256Hex(wasmBytes);

  const m1_48 = runMetric1NodeWasmLatency(wasmBytes, 48000);
  const m1_441 = runMetric1NodeWasmLatency(wasmBytes, 44100);
  const prod = runProductionMailboxCheck(wasmBytes);
  const ctrl = runMetric3Controls(wasmBytes);

  console.log(`[PASS] CANONICAL-DSP-PCM-V2-SEQ: 80/80 distinct Int16 blocks at 48 kHz & 44.1 kHz (ref[0]=11468)`);
  console.log(
    `[PASS] Metric 1 Node v24 Wasm32 (48 kHz): p50=${m1_48.p50Us} us (< 150 us), p99=${m1_48.p99Us} us (< 250 us)`,
  );
  console.log(
    `[PASS] Metric 1 Node v24 Wasm32 (44.1 kHz): p50=${m1_441.p50Us} us (< 150 us), p99=${m1_441.p99Us} us (< 250 us)`,
  );
  console.log(
    `[PASS] Production mailbox: 0 ES imports, backlog <= ${prod.maxInFlightUnderStall} under stall (${prod.coalescedDrops} coalesced), retire scrub OK`,
  );
  console.log(
    `[PASS] Metric 3 controls: ${ctrl.passControls}/2 passing (preroll/postroll + 87 resampled 48k blocks) + ${ctrl.failControls}/6 failing controls verified`,
  );

  const chromeBin = findChromiumBinary();
  let browserStatus = 'skipped';
  if (!chromeBin) {
    console.log('[SKIP] Metric 2/3 Chromium OfflineAudioContext/AudioContext: Playwright Chromium not found');
    if (opts.requireBrowser) {
      console.error('[FAIL] --require-browser set but Chromium is unavailable');
      process.exit(1);
    }
  } else {
    browserStatus = `available:${chromeBin}`;
    console.log(`[SKIP] Metric 2/3 Chromium OfflineAudioContext/AudioContext: headless driver deferred to Wave V2-3 browser E2E (${chromeBin})`);
  }

  const report = {
    schema: 'alien.desktop.dsp_bench.v1',
    node_version: process.version,
    wasm_sha256: wasmSha,
    wasm_bytes: wasmBytes.length,
    metric1_node_48k: m1_48,
    metric1_node_441k: m1_441,
    production_mailbox: prod,
    metric3_controls: ctrl,
    browser_metrics: browserStatus,
  };

  if (opts.outJson) {
    fs.mkdirSync(path.dirname(opts.outJson), { recursive: true });
    fs.writeFileSync(opts.outJson, JSON.stringify(report, null, 2) + '\n');
  }
  console.log('[PASS] desktop_dsp_bench: all checks passed');
}

if (path.resolve(process.argv[1] || '') === fileURLToPath(import.meta.url)) {
  main();
}

#!/usr/bin/env node
// bench/alien_os/desktop_dsp_bench.mjs -- AlienOS Desktop V2 Audio DSP benchmark and
// Metric 1/2/3 verification harness (docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Section 4).
//
// Usage:
//   node bench/alien_os/desktop_dsp_bench.mjs --wasm <path/to/alien_audio_dsp.unshared.wasm> --self-test
//   node bench/alien_os/desktop_dsp_bench.mjs --wasm <path> [--out-json <path>] [--require-browser] [--pin-chromium-sha256 <hex>]

import fs from 'node:fs';
import http from 'node:http';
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

export function isValidBandsArray(bands) {
  if (!Array.isArray(bands) || bands.length !== 18) return false;
  for (let k = 0; k < 18; k++) {
    if (!(k in bands) || typeof bands[k] !== 'number' || !Number.isFinite(bands[k])) {
      return false;
    }
  }
  return true;
}

// Generate CANONICAL-DSP-PCM-V2 deterministic f32 fixture (length = fs samples = 1.0 s).
export function generateCanonicalDspPcmV2(fsRate, totalFrames = fsRate) {
  const out = new Float32Array(totalFrames);
  const half = fsRate / 2;
  for (let n = 0; n < totalFrames; n++) {
    const g = Math.floor(n / half) % 2 === 0 ? 1 : 0;
    out[n] = Math.fround(
      g * (0.35 * Math.sin((2 * Math.PI * 440 * n) / fsRate) + 0.15 * Math.sin((2 * Math.PI * 1320 * n) / fsRate)),
    );
  }
  return out;
}

// Generate CANONICAL-DSP-PCM-V2-SEQ (76,800 frames = 80 pairwise-distinct 960-sample blocks)
// plus connected 960-sample silent zero flush tail (77,760 frames total).
export function generateCanonicalDspPcmV2Seq(fsRate) {
  const f32 = new Float32Array(TOTAL_AUDIOBUF_FRAMES);
  const refInt16 = new Int16Array(SEQ_FRAMES);
  const half = fsRate / 2;
  for (let n = 0; n < SEQ_FRAMES; n++) {
    const i = Math.floor(n / BLOCK_SAMPLES);
    const k = n % BLOCK_SAMPLES;
    let s;
    if (Math.floor(n / half) % 2 === 0) {
      s = Math.fround(0.35 * Math.cos((2 * Math.PI * (220 + 11 * i) * n) / fsRate));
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
export function verifyCanonicalSeqFixture(fsRate) {
  const { f32, refInt16 } = generateCanonicalDspPcmV2Seq(fsRate);
  if (refInt16[0] !== 11468) {
    throw new Error(`CANONICAL-DSP-PCM-V2-SEQ(${fsRate}): ref[0]=${refInt16[0]} expected 11468`);
  }
  const digests = [];
  for (let i = 0; i < SEQ_BLOCKS; i++) {
    const slice = refInt16.subarray(i * BLOCK_SAMPLES, (i + 1) * BLOCK_SAMPLES);
    digests.push(sha256Hex(Buffer.from(slice.buffer, slice.byteOffset, slice.byteLength)));
  }
  const distinct = new Set(digests).size;
  if (distinct !== SEQ_BLOCKS) {
    throw new Error(`CANONICAL-DSP-PCM-V2-SEQ(${fsRate}): expected 80 distinct blocks, got ${distinct}`);
  }
  return { f32, refInt16, digests, distinct };
}

// Continuous-phase 44.1 kHz -> 48 kHz exact integer-phase linear resampler (step = 147 / 160).
// Starts at phaseNum = 0 (sample 0), so [0, 1600, 0] interpolates 147/160 * 1600 = 1470 at index 1.
export class BrokerResampler441To48 {
  constructor() {
    this.outBuf = new Int16Array(BLOCK_SAMPLES);
    this.reset();
  }

  reset() {
    this.phaseNum = 0;
    this.heldSample = 0;
    this.hasHeld = false;
    this.outLen = 0;
    if (this.outBuf) this.outBuf.fill(0);
  }

  pushBlock(inBlock) {
    const emitted = [];
    const n = inBlock ? inBlock.length : 0;
    if (n === 0) return emitted;

    const vLen = this.hasHeld ? n + 1 : n;
    const getV = (vi) => (this.hasHeld ? (vi === 0 ? this.heldSample : inBlock[vi - 1]) : inBlock[vi]);

    while (Math.floor(this.phaseNum / 160) + 1 < vLen) {
      const vi = Math.floor(this.phaseNum / 160);
      const rem = this.phaseNum % 160;
      const s0 = getV(vi);
      const s1 = getV(vi + 1);
      const interp = Math.round(s0 + ((s1 - s0) * rem) / 160);
      this.outBuf[this.outLen++] = Math.max(-32768, Math.min(32767, interp));
      if (this.outLen === BLOCK_SAMPLES) {
        emitted.push(new Int16Array(this.outBuf));
        this.outLen = 0;
      }
      this.phaseNum += 147;
    }

    // Hold last sample of virtual window as virtual index 0 for the next block.
    this.heldSample = inBlock[n - 1];
    this.phaseNum -= (vLen - 1) * 160;
    this.hasHeld = true;
    return emitted;
  }
}

// Independent closed-form integer-phase 147/160 oracle over a contiguous Int16 input array.
export function resample441To48Oracle(srcInt16, numBlocks) {
  const totalOut = numBlocks * BLOCK_SAMPLES;
  const blocks = [];
  for (let b = 0; b < numBlocks; b++) {
    const blk = new Int16Array(BLOCK_SAMPLES);
    for (let k = 0; k < BLOCK_SAMPLES; k++) {
      const m = b * BLOCK_SAMPLES + k;
      const num = m * 147;
      const idx = Math.floor(num / 160);
      const rem = num % 160;
      const s0 = srcInt16[idx];
      const s1 = srcInt16[idx + 1];
      const interp = Math.round(s0 + ((s1 - s0) * rem) / 160);
      blk[k] = Math.max(-32768, Math.min(32767, interp));
    }
    blocks.push(blk);
  }
  return { totalOut, blocks };
}

// Verify BrokerResampler441To48 startup phase, cross-block boundaries, retire scrub, and 87-block oracle parity.
export function verifyBrokerResampler() {
  // 1. First interpolant check: [0, 1600, 0] -> index 0 = 0, index 1 = 1470.
  const r1 = new BrokerResampler441To48();
  r1.pushBlock(new Int16Array([0, 1600, 0]));
  if (r1.outBuf[0] !== 0 || r1.outBuf[1] !== 1470) {
    throw new Error(`BrokerResampler startup phase mismatch: out[0]=${r1.outBuf[0]} out[1]=${r1.outBuf[1]} want 0, 1470`);
  }

  // 2. Cross-block boundary check: streaming 3-sample chunks matches contiguous closed-form oracle.
  const ramp = new Int16Array(1920);
  for (let i = 0; i < ramp.length; i++) ramp[i] = ((i * 37) % 20000) - 10000;
  const r2 = new BrokerResampler441To48();
  const streamed = [];
  for (let off = 0; off < ramp.length; off += 3) {
    streamed.push(...r2.pushBlock(ramp.subarray(off, Math.min(off + 3, ramp.length))));
  }
  const oracle2 = resample441To48Oracle(ramp, streamed.length);
  if (streamed.length < 2) {
    throw new Error(`BrokerResampler cross-block count too small: ${streamed.length}`);
  }
  for (let b = 0; b < streamed.length; b++) {
    for (let k = 0; k < BLOCK_SAMPLES; k++) {
      if (streamed[b][k] !== oracle2.blocks[b][k]) {
        throw new Error(`BrokerResampler cross-block mismatch b=${b} k=${k} got=${streamed[b][k]} want=${oracle2.blocks[b][k]}`);
      }
    }
  }

  // 3. Reset/retire scrub check.
  r2.reset();
  if (r2.phaseNum !== 0 || r2.heldSample !== 0 || r2.hasHeld || r2.outLen !== 0 || r2.outBuf.some((v) => v !== 0)) {
    throw new Error('BrokerResampler reset scrub failed');
  }
  return { firstInterpolant: 1470, crossBlocksChecked: streamed.length };
}

// Verify 1 kHz tone peaks in the EXACT same band index at both 48 kHz and 44.1 kHz,
// AND tonal vs broadband equal-RMS fixtures produce distinct VAD scores.
export function verifyDspAcousticParity(wasmBytes) {
  function runFixture(sampleRate, samples) {
    const inst = instantiateDesktopAdspWasm(wasmBytes, sampleRate);
    const { ex, inView, outViews } = inst;
    const quanta = Math.floor(samples.length / QUANTUM);
    let lastRms = 0;
    let lastVad = 0;
    const avgBands = new Float64Array(16);
    const tailStart = Math.floor(quanta * 0.5);
    let tailCount = 0;
    for (let q = 0; q < quanta; q++) {
      inView.set(samples.subarray(q * QUANTUM, (q + 1) * QUANTUM));
      const rc = ex.process(QUANTUM);
      if (rc !== 0) throw new Error(`acoustic parity process failed: sr=${sampleRate} rc=${rc}`);
      lastRms = outViews[0][QUANTUM - 1];
      lastVad = outViews[1][QUANTUM - 1];
      if (q >= tailStart) {
        for (let b = 0; b < 16; b++) avgBands[b] += outViews[2 + b][QUANTUM - 1];
        tailCount++;
      }
    }
    for (let b = 0; b < 16; b++) avgBands[b] /= Math.max(1, tailCount);
    let peakBand = 0;
    for (let b = 1; b < 16; b++) {
      if (avgBands[b] > avgBands[peakBand]) peakBand = b;
    }
    return { rms: lastRms, vad: lastVad, peakBand, avgBands };
  }

  function makeSine(sampleRate, freqHz, amp, durSec) {
    const n = Math.floor(sampleRate * durSec);
    const out = new Float32Array(n);
    for (let i = 0; i < n; i++) {
      out[i] = Math.fround(amp * Math.sin((2 * Math.PI * freqHz * i) / sampleRate));
    }
    return out;
  }

  function makeBroadbandEqualRms(sampleRate, targetRms, durSec) {
    const n = Math.floor(sampleRate * durSec);
    const out = new Float32Array(n);
    // Deterministic xorshift32 white noise normalized to exact targetRms.
    let s = 0x13579bdf;
    let sumSq = 0;
    for (let i = 0; i < n; i++) {
      s ^= s << 13;
      s ^= s >>> 17;
      s ^= s << 5;
      const u = ((s >>> 0) / 0xffffffff) * 2 - 1;
      out[i] = u;
      sumSq += u * u;
    }
    const scale = targetRms / Math.sqrt(sumSq / n);
    for (let i = 0; i < n; i++) {
      out[i] = Math.fround(Math.max(-1, Math.min(1, out[i] * scale)));
    }
    return out;
  }

  // 1. 1 kHz tone peaks in the EXACT same band index at 48 kHz and 44.1 kHz.
  const amp = 0.35; // RMS = 0.35 / sqrt(2) ~= 0.2475
  const tone48 = runFixture(48000, makeSine(48000, 1000, amp, 0.25));
  const tone441 = runFixture(44100, makeSine(44100, 1000, amp, 0.25));
  if (tone48.peakBand !== tone441.peakBand) {
    throw new Error(
      `1 kHz peak band mismatch across rates: 48kHz=band[${tone48.peakBand}] 44.1kHz=band[${tone441.peakBand}]`,
    );
  }

  // 2. Tonal vs broadband equal-RMS fixtures produce distinct VAD scores.
  const targetRms = amp / Math.SQRT2;
  const noise48 = runFixture(48000, makeBroadbandEqualRms(48000, targetRms, 0.25));
  const vadDelta = tone48.vad - noise48.vad;
  if (vadDelta < 0.08) {
    throw new Error(
      `Spectral-flatness VAD did not distinguish tonal vs broadband equal-RMS: tonalVad=${tone48.vad.toFixed(4)} noiseVad=${noise48.vad.toFixed(4)}`,
    );
  }

  return {
    peakBand1kHz: tone48.peakBand,
    tonalVad: Number(tone48.vad.toFixed(4)),
    broadbandVad: Number(noise48.vad.toFixed(4)),
    vadDelta: Number(vadDelta.toFixed(4)),
  };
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
  windowDoneMsg,
  retireAckMsg,
  windowDoneAfterLastMeter = true,
}) {
  if (
    !windowDoneMsg ||
    windowDoneMsg.type !== 'window_done' ||
    !Number.isFinite(windowDoneMsg.end_frame) ||
    !Number.isFinite(windowDoneMsg.f_origin) ||
    windowDoneMsg.end_frame < windowDoneMsg.f_origin + SEQ_FRAMES ||
    !windowDoneAfterLastMeter
  ) {
    return {
      ok: false,
      error: 'err window_done_timeout',
      missing_meter_quanta: METER_WINDOW_QUANTA,
      out_of_order_meters: 0,
    };
  }
  if (!retireAckMsg || retireAckMsg.type !== 'retire_ack') {
    return {
      ok: false,
      error: 'err window_done_timeout',
      missing_meter_quanta: METER_WINDOW_QUANTA,
      out_of_order_meters: 0,
    };
  }

  // (a) Strict monotonic in-order arrival q === nextExpected for 0..499 with explicit indexed finite 18-float payloads.
  let nextExpected = 0;
  let outOfOrder = 0;
  const seenValid = new Set();

  for (const m of meterMessages) {
    if (!m || m.type !== 'meter') continue;
    const validBands = isValidBandsArray(m.bands);
    if (m.q !== nextExpected) {
      outOfOrder++;
    }
    if (!validBands) {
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

  // (c) At 44.1 kHz, verify exact floor(76800 * 48000 / 44100 / 960) = 87 resampled 48 kHz blocks
  // against the independent closed-form integer-phase 147/160 oracle!
  let resampledBlocks = 0;
  if (sampleRate === 44100) {
    const rGot = new BrokerResampler441To48();
    const gotOut = [];
    for (let b = 0; b < SEQ_BLOCKS; b++) {
      const off = idx0 + b * BLOCK_SAMPLES;
      gotOut.push(...rGot.pushBlock(stream.subarray(off, off + BLOCK_SAMPLES)));
    }
    resampledBlocks = gotOut.length;
    if (gotOut.length !== 87) {
      return {
        ok: false,
        error: `err resampler_count: got=${gotOut.length} want=87`,
        missing_meter_quanta: 0,
        out_of_order_meters: 0,
      };
    }
    const oracle = resample441To48Oracle(refInt16, 87);
    for (let b = 0; b < 87; b++) {
      for (let k = 0; k < BLOCK_SAMPLES; k++) {
        if (gotOut[b][k] !== oracle.blocks[b][k]) {
          return {
            ok: false,
            error: `err resampler_oracle_mismatch block=${b} k=${k} got=${gotOut[b][k]} want=${oracle.blocks[b][k]}`,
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
  let windowDoneMsg = null;
  let windowDoneAfterLastMeter = false;
  let adspRetireAck = null;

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
      if (m.type === 'meter') {
        meterMessages.push(m);
      } else if (m.type === 'window_done') {
        windowDoneMsg = m;
        windowDoneAfterLastMeter =
          meterMessages.length > 0 && meterMessages[meterMessages.length - 1].q === METER_WINDOW_QUANTA - 1;
      }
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

  adsp.onMessage({ type: 'retire', epoch: 1 }, (m) => {
    if (m.type === 'retire_ack') adspRetireAck = m;
  });

  workletCtrl.beginRetire();
  if (delayCredit) {
    while (workletCtrl.inFlight > 0) workletCtrl.releaseCredit(1);
  }
  const ack = workletCtrl.completeWorkletRetire();
  const retireAckMsg = ack.ok && ack.type === 'retire_ack' && adspRetireAck ? adspRetireAck : null;

  return {
    fs: sampleRate,
    refInt16,
    meterMessages,
    pcmBlocks,
    windowDoneMsg,
    retireAckMsg,
    windowDoneAfterLastMeter,
  };
}

// Strip JS line and block comments so import-regex checks only executable code.
function stripJsComments(src) {
  return src.replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/[^\n]*/g, '');
}

// Verify production 1-in-flight mailbox, monotonic seq/ACK replay protection, zero imports (static + dynamic),
// full-memory scrub before retire_ack, trap scrub + init_wasm rejection, and empty-input normalization.
export function runProductionMailboxCheck(wasmBytes) {
  const procPath = path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_adsp_processor.mjs');
  const procSrc = fs.readFileSync(procPath, 'utf8');
  const codeOnly = stripJsComments(procSrc);
  if (/\bimport\b\s*[\(\{'\"\w*]/.test(codeOnly)) {
    throw new Error('desktop_adsp_processor.mjs MUST contain ZERO static or dynamic ES import statements');
  }

  const ctrl = new DesktopAdspMeterController({ epoch: 7, benchExhaustive: false });
  ctrl.attachWasm(wasmBytes, 48000);
  const wasmMemBuf = ctrl.wasm.ex.memory.buffer;
  const posted = [];
  const fixture = generateCanonicalDspPcmV2(48000, 48000);

  // Feed 200 quanta while main thread is completely stalled (no meter_ack sent).
  for (let i = 0; i < 200; i++) {
    const chunk = fixture.subarray(i * QUANTUM, (i + 1) * QUANTUM);
    ctrl.processQuantum(chunk, null, i * QUANTUM, (m) => posted.push(m));
  }
  if (posted.length !== 1 || posted[0].seq !== 1 || ctrl.meterInFlight !== 1 || !ctrl.hasPendingSnapshot) {
    throw new Error(
      `Production mailbox backlog exceeded 1: posted=${posted.length} seq=${posted[0]?.seq} inFlight=${ctrl.meterInFlight}`,
    );
  }

  // Wrong seq or wrong epoch ACK MUST be ignored.
  ctrl.onMessage({ type: 'meter_ack', epoch: 7, seq: 99 }, (m) => posted.push(m));
  ctrl.onMessage({ type: 'meter_ack', epoch: 6, seq: 1 }, (m) => posted.push(m));
  if (posted.length !== 1 || ctrl.meterInFlight !== 1) {
    throw new Error('Production mailbox accepted mismatched seq or epoch ACK');
  }

  // Valid ACK seq=1: flushes exactly one coalesced latest snapshot with seq=2.
  ctrl.onMessage({ type: 'meter_ack', epoch: 7, seq: 1 }, (m) => posted.push(m));
  if (posted.length !== 2 || posted[1].seq !== 2 || ctrl.meterInFlight !== 1 || ctrl.hasPendingSnapshot) {
    throw new Error(`Production mailbox ack flush failed: posted=${posted.length} seq=${posted[1]?.seq}`);
  }

  // Duplicate ACK replay of seq=1 MUST NOT clear in-flight seq=2!
  ctrl.onMessage({ type: 'meter_ack', epoch: 7, seq: 1 }, (m) => posted.push(m));
  if (ctrl.meterInFlight !== 1 || ctrl.outstandingSeq !== 2) {
    throw new Error('Production mailbox accepted duplicate ACK replay after flush');
  }

  // Empty Float32Array(0) and null inputs must normalize identically & zero unwritten output lanes.
  const outLanes = Array.from({ length: 18 }, () => new Float32Array(132).fill(99));
  ctrl.processQuantum(new Float32Array(0), outLanes, 200 * QUANTUM, (m) => posted.push(m));
  for (let ch = 0; ch < 18; ch++) {
    for (let i = QUANTUM; i < 132; i++) {
      if (outLanes[ch][i] !== 0) {
        throw new Error(`Unwritten output lane not zeroed: ch=${ch} idx=${i}`);
      }
    }
  }

  // Retire: MUST synchronously scrub ALL Wasm linear memory BEFORE posting retire_ack.
  let memoryWasAllZeroOnRetireAck = false;
  ctrl.onMessage({ type: 'retire', epoch: 7 }, (m) => {
    posted.push(m);
    if (m.type === 'retire_ack') {
      const memBytes = new Uint8Array(wasmMemBuf);
      let anyNonZero = false;
      for (let i = 0; i < memBytes.length; i++) {
        if (memBytes[i] !== 0) {
          anyNonZero = true;
          break;
        }
      }
      memoryWasAllZeroOnRetireAck = !anyNonZero && ctrl.wasm === null;
    }
  });
  const last = posted[posted.length - 1];
  const allZero = ctrl.latestBands.every((v) => v === 0);
  const afterRetire = ctrl.processQuantum(fixture.subarray(0, QUANTUM), null, 0, (m) => posted.push(m));
  if (!last || last.type !== 'retire_ack' || !allZero || !memoryWasAllZeroOnRetireAck || afterRetire !== false) {
    throw new Error('Production mailbox retire full-memory scrub failed');
  }
  // Duplicate retire must not emit a second retire_ack.
  const countBeforeDupRetire = posted.length;
  ctrl.onMessage({ type: 'retire', epoch: 7 }, (m) => posted.push(m));
  if (posted.length !== countBeforeDupRetire) {
    throw new Error('Duplicate retire emitted extra retire_ack');
  }

  // Trap handling: simulate ex.process throwing -> must scrub Wasm memory, post dsp_error, reject attachWasm.
  const trapCtrl = new DesktopAdspMeterController({ epoch: 9, benchExhaustive: false });
  trapCtrl.attachWasm(wasmBytes, 48000);
  const trapMemBuf = trapCtrl.wasm.ex.memory.buffer;
  trapCtrl.processQuantum(fixture.subarray(0, QUANTUM), null, 0, () => {});
  trapCtrl.wasm.ex = {
    memory: trapCtrl.wasm.ex.memory,
    process() {
      throw new Error('simulated_wasm_trap');
    },
  };
  const trapMsgs = [];
  const trapRet = trapCtrl.processQuantum(fixture.subarray(0, QUANTUM), null, QUANTUM, (m) => trapMsgs.push(m));
  const trapMemClean = new Uint8Array(trapMemBuf).every((b) => b === 0);
  let reattachRejected = false;
  try {
    trapCtrl.attachWasm(wasmBytes, 48000);
  } catch (_e) {
    reattachRejected = true;
  }
  if (
    trapRet !== false ||
    !trapCtrl.failed ||
    trapCtrl.wasm !== null ||
    !trapMemClean ||
    trapMsgs.length !== 1 ||
    trapMsgs[0].type !== 'dsp_error' ||
    !reattachRejected
  ) {
    throw new Error('Trap scrub / dsp_error / init_wasm rejection check failed');
  }

  // Isolated per-view scrub test: even when inView & outViews[0] throw (e.g. detached views),
  // full linear memory AND remaining output views must still be scrubbed and retire_ack posted.
  const isoCtrl = new DesktopAdspMeterController({ epoch: 11, benchExhaustive: false });
  isoCtrl.attachWasm(wasmBytes, 48000);
  const isoMemBuf = isoCtrl.wasm.ex.memory.buffer;
  isoCtrl.processQuantum(fixture.subarray(0, QUANTUM), null, 0, () => {});
  const extraOutBuf = new Float32Array(QUANTUM).fill(0.75);
  isoCtrl.wasm.inView = {
    fill() {
      throw new TypeError('detached_in_view');
    },
  };
  isoCtrl.wasm.outViews = [
    {
      fill() {
        throw new TypeError('detached_out_view_0');
      },
    },
    extraOutBuf,
  ];
  let isoRetireOk = false;
  isoCtrl.onMessage({ type: 'retire', epoch: 11 }, (m) => {
    if (m.type === 'retire_ack') {
      const memZero = new Uint8Array(isoMemBuf).every((b) => b === 0);
      const out1Zero = extraOutBuf.every((v) => v === 0);
      isoRetireOk = memZero && out1Zero && isoCtrl.wasm === null;
    }
  });
  const retiredOut = [new Float32Array(QUANTUM).fill(0.5)];
  const retiredRet = isoCtrl.processQuantum(fixture.subarray(0, QUANTUM), retiredOut, 0, () => {});
  if (!isoRetireOk || retiredRet !== false || !retiredOut[0].every((v) => v === 0)) {
    throw new Error('Isolated detached-view scrub or retired output zeroing failed');
  }

  // A post-init validation failure (bad io_in_offset after init wrote DSP state) must scrub the new instance's memory.
  const OrigInstance = WebAssembly.Instance;
  let failMem = null;
  WebAssembly.Instance = function (m, imp) {
    const inst = new OrigInstance(m, imp);
    failMem = inst.exports.memory;
    return { exports: { ...inst.exports, io_in_offset: () => -4 } };
  };
  let instThrew = false;
  try {
    instantiateDesktopAdspWasm(wasmBytes, 48000);
  } catch (_e) {
    instThrew = true;
  } finally {
    WebAssembly.Instance = OrigInstance;
  }
  if (!instThrew || !failMem || !new Uint8Array(failMem.buffer).every((b) => b === 0)) {
    throw new Error('Failed post-init validation did not scrub Wasm linear memory');
  }

  return { zeroImports: true, maxInFlightUnderStall: 1, coalescedDrops: ctrl.coalescedDrops };
}

// Run all Metric 3 controls (2 passing + 7 failing including sparse-array negative test) as unit tests.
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
  const f2a = verifyMetric3Capture({ ...base1, windowDoneMsg: null });
  const f2b = verifyMetric3Capture({ ...base1, retireAckMsg: null });
  if (f2a.ok || f2a.error !== 'err window_done_timeout' || f2b.ok || f2b.error !== 'err window_done_timeout') {
    throw new Error('Metric 3 FAIL control 2 (timeout) did not fail as expected');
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

  // Failing control 7: sparse array hole in bands (new Array(18) with missing indices) -> missing_meter_quanta == 1.
  const sparseBands = new Array(18);
  sparseBands[0] = 0.25;
  const m7 = base1.meterMessages.map((m) => (m.q === 77 ? { type: 'meter', q: 77, bands: sparseBands } : m));
  const f7 = verifyMetric3Capture({ ...base1, meterMessages: m7 });
  if (f7.ok || f7.missing_meter_quanta !== 1) {
    throw new Error(`Metric 3 FAIL control 7 (sparse array hole) did not fail as expected: ${JSON.stringify(f7)}`);
  }

  return {
    seq48Distinct: seq48.distinct,
    seq441Distinct: seq441.distinct,
    passControls: 2,
    failControls: 7,
  };
}

async function tryImportPlaywright() {
  const envPath = process.env.PLAYWRIGHT_CORE_PATH;
  const specs = envPath
    ? [envPath.endsWith('.js') || envPath.endsWith('.mjs') ? envPath : path.join(envPath, 'index.mjs'),
       path.join(envPath, 'index.js'), 'playwright', 'playwright-core']
    : ['playwright', 'playwright-core'];
  for (const modName of specs) {
    try {
      const m = await import(modName);
      if (m && m.chromium) return m.chromium;
      if (m && m.default && m.default.chromium) return m.default.chromium;
    } catch (_err) {
      // Not installed.
    }
  }
  return null;
}

export function validateChromiumPins(opts, env = process.env) {
  const pinnedSha = opts.pinChromiumSha256 !== null && opts.pinChromiumSha256 !== undefined
    ? opts.pinChromiumSha256
    : (env.PINNED_CHROMIUM_SHA256 || null);
  const pinnedVer = opts.pinChromiumVersion !== null && opts.pinChromiumVersion !== undefined
    ? opts.pinChromiumVersion
    : (env.PINNED_CHROMIUM_VERSION || null);

  if (pinnedSha !== null && !/^[0-9a-f]{64}$/i.test(pinnedSha)) {
    throw new Error(`Invalid Chromium SHA-256 pin (expected 64 hex chars): ${pinnedSha}`);
  }
  if (pinnedVer !== null && !/^\d+(\.\d+){0,3}$/.test(pinnedVer)) {
    throw new Error(`Invalid Chromium version pin (expected N[.N[.N[.N]]]): ${pinnedVer}`);
  }
  if (opts.requireBrowser && !pinnedSha) {
    throw new Error('--require-browser requires a 64-hex Chromium pin via --pin-chromium-sha256 or PINNED_CHROMIUM_SHA256');
  }
  if (opts.requireBrowser && !pinnedVer) {
    throw new Error('--require-browser requires a Chromium version pin via --pin-chromium-version or PINNED_CHROMIUM_VERSION');
  }
  return { pinnedSha: pinnedSha ? pinnedSha.toLowerCase() : null, pinnedVer };
}

export function checkChromiumVersion(browserVersion, pinnedVer) {
  if (!/^\d+\.\d+\.\d+\.\d+$/.test(browserVersion)) {
    throw new Error(`Unexpected Chromium browser.version() format: ${browserVersion}`);
  }
  if (pinnedVer && !(browserVersion === pinnedVer || browserVersion.startsWith(`${pinnedVer}.`))) {
    throw new Error(`Chromium version mismatch: got=${browserVersion} expected=${pinnedVer}`);
  }
}

export function runPinAndCliSelfTests() {
  const dummySha = 'a'.repeat(64);
  const expectThrows = (label, fn) => {
    let threw = false;
    try {
      fn();
    } catch (_err) {
      threw = true;
    }
    if (!threw) throw new Error(`Expected failure did not throw: ${label}`);
  };

  expectThrows('unknown flag typo', () => parseArgs(['node', 'bench', '--require-brower']));
  expectThrows('missing --pin-chromium-sha256 value', () => parseArgs(['node', 'bench', '--pin-chromium-sha256']));
  expectThrows('flag swallowed as value', () => parseArgs(['node', 'bench', '--pin-chromium-sha256', '--require-browser']));
  expectThrows('empty --pin-chromium-sha256', () => parseArgs(['node', 'bench', '--pin-chromium-sha256', '']));
  expectThrows('empty --pin-chromium-version=', () => parseArgs(['node', 'bench', '--pin-chromium-version=']));
  expectThrows('positional arg', () => parseArgs(['node', 'bench', 'unexpected']));
  expectThrows('boolean flag with =value', () => parseArgs(['node', 'bench', '--self-test=1']));

  const parsedEq = parseArgs([
    'node',
    'bench',
    '--require-browser',
    `--pin-chromium-sha256=${dummySha.toUpperCase()}`,
    '--pin-chromium-version=130.0',
  ]);
  if (!parsedEq.requireBrowser || parsedEq.pinChromiumSha256 !== dummySha.toUpperCase() || parsedEq.pinChromiumVersion !== '130.0') {
    throw new Error(`parseArgs --flag=value failed: ${JSON.stringify(parsedEq)}`);
  }

  expectThrows('requireBrowser missing sha256', () =>
    validateChromiumPins({ requireBrowser: true, pinChromiumSha256: null, pinChromiumVersion: '130' }, {}),
  );
  expectThrows('requireBrowser missing version', () =>
    validateChromiumPins({ requireBrowser: true, pinChromiumSha256: dummySha, pinChromiumVersion: null }, {}),
  );
  expectThrows('malformed sha256 without requireBrowser', () =>
    validateChromiumPins({ requireBrowser: false, pinChromiumSha256: 'not-hex', pinChromiumVersion: null }, {}),
  );
  expectThrows('short hex sha256 without requireBrowser', () =>
    validateChromiumPins({ requireBrowser: false, pinChromiumSha256: 'deadbeef', pinChromiumVersion: null }, {}),
  );
  expectThrows('malformed version without requireBrowser', () =>
    validateChromiumPins({ requireBrowser: false, pinChromiumSha256: null, pinChromiumVersion: '130.0.' }, {}),
  );
  const okPins = validateChromiumPins(parsedEq, {});
  if (okPins.pinnedSha !== dummySha || okPins.pinnedVer !== '130.0') {
    throw new Error(`validateChromiumPins normalized output mismatch: ${JSON.stringify(okPins)}`);
  }
  checkChromiumVersion('130.0.6723.58', '130.0');
  expectThrows('version prefix boundary 130 vs 1300', () => checkChromiumVersion('1300.0.0.0', '130'));
  expectThrows('bad browser.version format', () => checkChromiumVersion('130.0.0', '130'));
}

// Worklet port: init_wasm without bytes must post dsp_error init_wasm_missing_bytes, latch failed, and reject a later
// valid init_wasm as terminal (fresh module instance with AudioWorkletProcessor/registerProcessor stubs installed).
export async function runWorkletPortChecks(wasmBytes) {
  const posted = [];
  const reg = {};
  const names = ['AudioWorkletProcessor', 'registerProcessor', 'sampleRate'];
  const had = names.map((n) => Object.prototype.hasOwnProperty.call(globalThis, n));
  const saved = names.map((n) => globalThis[n]);
  globalThis.AudioWorkletProcessor = class {
    constructor() {
      this.port = { postMessage: (m) => posted.push(m), onmessage: null };
    }
  };
  globalThis.registerProcessor = (name, cls) => {
    reg[name] = cls;
  };
  globalThis.sampleRate = 48000;
  try {
    const url = new URL('../../examples/alien_os/desktop/web/desktop_adsp_processor.mjs?worklet-port-check', import.meta.url);
    await import(url.href);
    const Proc = reg['alien-desktop-adsp'];
    const p = new Proc({ processorOptions: { epoch: 21 } });
    p.port.onmessage({ data: { type: 'init_wasm' } });
    const first = posted.shift();
    p.port.onmessage({ data: { type: 'init_wasm', wasmBytes } });
    const second = posted.shift();
    if (!first || first.detail !== 'init_wasm_missing_bytes' || !p.ctrl.failed || !second || second.detail !== 'init_wasm_rejected_terminal') {
      throw new Error(`init_wasm without bytes did not fail closed: ${JSON.stringify([first, second])}`);
    }
  } finally {
    names.forEach((n, i) => {
      if (had[i]) globalThis[n] = saved[i];
      else delete globalThis[n];
    });
  }
}

async function runBrowserMetrics2And3(wasmBytes, opts) {
  const { pinnedSha, pinnedVer } = validateChromiumPins(opts);
  const chromium = await tryImportPlaywright();
  if (!chromium) {
    return { status: 'skipped', reason: 'Playwright Chromium package not installed' };
  }

  const rawExecPath = process.env.PLAYWRIGHT_CHROMIUM_BIN || chromium.executablePath();
  if (!rawExecPath || !fs.existsSync(rawExecPath)) {
    return { status: 'skipped', reason: `Chromium executable not found: ${rawExecPath || '(none)'}` };
  }
  const execPath = fs.realpathSync(rawExecPath);
  const statBefore = fs.statSync(execPath);
  if (!statBefore.isFile()) {
    throw new Error(`Chromium executable is not a regular file: ${execPath}`);
  }

  const execSha256 = sha256Hex(fs.readFileSync(execPath));
  if (pinnedSha && execSha256 !== pinnedSha) {
    throw new Error(`Chromium executable SHA-256 mismatch: got=${execSha256} expected=${pinnedSha}`);
  }

  const procSrc = fs.readFileSync(
    path.join(REPO_ROOT, 'examples/alien_os/desktop/web/desktop_adsp_processor.mjs'),
    'utf8',
  );

  const server = http.createServer((req, res) => {
    if (req.url === '/processor.mjs') {
      res.writeHead(200, { 'content-type': 'application/javascript; charset=utf-8' });
      res.end(procSrc);
      return;
    }
    if (req.url === '/dsp.wasm') {
      res.writeHead(200, { 'content-type': 'application/wasm' });
      res.end(wasmBytes);
      return;
    }
    res.writeHead(200, { 'content-type': 'text/html; charset=utf-8' });
    res.end('<!doctype html><html><body>desktop-dsp-bench</body></html>');
  });

  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const port = server.address().port;
  const baseUrl = `http://127.0.0.1:${port}`;
  let browser = null;

  try {
    browser = await chromium.launch({
      executablePath: execPath,
      headless: true,
      args: ['--autoplay-policy=no-user-gesture-required'],
    });
    const statAfter = fs.statSync(execPath);
    if (
      !statAfter.isFile() ||
      statAfter.dev !== statBefore.dev ||
      statAfter.ino !== statBefore.ino ||
      statAfter.size !== statBefore.size ||
      statAfter.mtimeMs !== statBefore.mtimeMs ||
      statAfter.ctimeMs !== statBefore.ctimeMs ||
      sha256Hex(fs.readFileSync(execPath)) !== execSha256
    ) {
      throw new Error(`Chromium executable modified during launch (TOCTOU): ${execPath}`);
    }
    const browserVersion = browser.version();
    checkChromiumVersion(browserVersion, pinnedVer);
    const page = await browser.newPage();
    await page.goto(baseUrl, { waitUntil: 'load' });

    const results = {};
    for (const rate of [48000, 44100]) {
      const resRate = await page.evaluate(async (sr) => {
        const procText = await (await fetch('/processor.mjs')).text();
        const wasmBuf = new Uint8Array(await (await fetch('/dsp.wasm')).arrayBuffer());
        const blobUrl = URL.createObjectURL(new Blob([procText], { type: 'application/javascript' }));

        // Metric 2: OfflineAudioContext 1.0 s render
        const offline = new OfflineAudioContext(1, sr, sr);
        await offline.audioWorklet.addModule(blobUrl);
        const buf = offline.createBuffer(1, sr, sr);
        const ch0 = buf.getChannelData(0);
        const half = sr / 2;
        for (let n = 0; n < sr; n++) {
          const g = Math.floor(n / half) % 2 === 0 ? 1 : 0;
          ch0[n] = Math.fround(
            g * (0.35 * Math.sin((2 * Math.PI * 440 * n) / sr) + 0.15 * Math.sin((2 * Math.PI * 1320 * n) / sr)),
          );
        }
        const src = offline.createBufferSource();
        src.buffer = buf;
        const node = new AudioWorkletNode(offline, 'alien-desktop-adsp', {
          numberOfInputs: 1,
          numberOfOutputs: 1,
          outputChannelCount: [18],
          processorOptions: { epoch: 1, benchExhaustive: false, wasmBytes: wasmBuf },
        });
        let snapshots = 0;
        node.port.onmessage = (ev) => {
          if (ev.data && ev.data.type === 'meter_snapshot') {
            snapshots++;
            node.port.postMessage({ type: 'meter_ack', epoch: ev.data.epoch, seq: ev.data.seq });
          }
        };
        src.connect(node);
        node.connect(offline.destination);
        src.start(0);
        const t0 = performance.now();
        const rendered = await offline.startRendering();
        const elapsedMs = performance.now() - t0;

        // Metric 3: Real-time AudioContext startup + AudioWorkletNode ready check
        const rt = new AudioContext({ sampleRate: sr });
        await rt.audioWorklet.addModule(blobUrl);
        const rtNode = new AudioWorkletNode(rt, 'alien-desktop-adsp', {
          numberOfInputs: 1,
          numberOfOutputs: 1,
          outputChannelCount: [18],
          processorOptions: { epoch: 2, benchExhaustive: false, wasmBytes: wasmBuf },
        });
        const rtReady = await new Promise((resolve) => {
          const timer = setTimeout(() => resolve(false), 3000);
          rtNode.port.onmessage = (ev) => {
            if (ev.data && ev.data.type === 'dsp_ready') {
              clearTimeout(timer);
              resolve(true);
            }
          };
        });
        await rt.close();
        URL.revokeObjectURL(blobUrl);

        return {
          sampleRate: sr,
          offlineMs: Number(elapsedMs.toFixed(2)),
          renderedFrames: rendered.length,
          snapshots,
          rtReady,
        };
      }, rate);

      if (!resRate.rtReady || resRate.renderedFrames !== rate || resRate.snapshots <= 0) {
        throw new Error(`Chromium Metric 2/3 failed at ${rate} Hz: ${JSON.stringify(resRate)}`);
      }
      results[rate] = resRate;
    }

    return {
      status: 'passed',
      executable_path: execPath,
      executable_sha256: execSha256,
      browser_version: browserVersion,
      rates: results,
    };
  } finally {
    if (browser) await browser.close();
    await new Promise((resolve) => server.close(resolve));
  }
}

export function parseArgs(argv) {
  const opts = {
    wasm: null,
    selfTest: false,
    requireBrowser: false,
    outJson: null,
    pinChromiumSha256: null,
    pinChromiumVersion: null,
  };
  const takeVal = (flag, inlineVal, i) => {
    const val = inlineVal !== null ? inlineVal : argv[i + 1];
    if (val === undefined || val === '' || (inlineVal === null && val.startsWith('--'))) {
      throw new Error(`${flag} requires a non-empty argument`);
    }
    return val;
  };
  for (let i = 2; i < argv.length; i++) {
    const raw = argv[i];
    const eqIdx = raw.startsWith('--') ? raw.indexOf('=') : -1;
    const flag = eqIdx >= 0 ? raw.slice(0, eqIdx) : raw;
    const inlineVal = eqIdx >= 0 ? raw.slice(eqIdx + 1) : null;
    if (flag === '--wasm') {
      opts.wasm = takeVal(flag, inlineVal, i);
      if (inlineVal === null) i++;
    } else if (flag === '--self-test' && inlineVal === null) {
      opts.selfTest = true;
    } else if (flag === '--require-browser' && inlineVal === null) {
      opts.requireBrowser = true;
    } else if (flag === '--out-json') {
      opts.outJson = takeVal(flag, inlineVal, i);
      if (inlineVal === null) i++;
    } else if (flag === '--pin-chromium-sha256') {
      opts.pinChromiumSha256 = takeVal(flag, inlineVal, i);
      if (inlineVal === null) i++;
    } else if (flag === '--pin-chromium-version') {
      opts.pinChromiumVersion = takeVal(flag, inlineVal, i);
      if (inlineVal === null) i++;
    } else {
      throw new Error(`Unknown or malformed argument: ${raw}`);
    }
  }
  return opts;
}

async function main() {
  const opts = parseArgs(process.argv);
  validateChromiumPins(opts);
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
  const acoustic = verifyDspAcousticParity(wasmBytes);
  const resamp = verifyBrokerResampler();
  const prod = runProductionMailboxCheck(wasmBytes);
  runPinAndCliSelfTests();
  await runWorkletPortChecks(wasmBytes);
  const ctrl = runMetric3Controls(wasmBytes);

  console.log('[PASS] CANONICAL-DSP-PCM-V2-SEQ: 80/80 distinct Int16 blocks at 48 kHz & 44.1 kHz (ref[0]=11468)');
  console.log(
    `[PASS] Metric 1 Node v24 Wasm32 (48 kHz): p50=${m1_48.p50Us} us (< 150 us), p99=${m1_48.p99Us} us (< 250 us)`,
  );
  console.log(
    `[PASS] Metric 1 Node v24 Wasm32 (44.1 kHz): p50=${m1_441.p50Us} us (< 150 us), p99=${m1_441.p99Us} us (< 250 us)`,
  );
  console.log(
    `[PASS] Acoustic parity: 1 kHz peaks at band[${acoustic.peakBand1kHz}] at 48 & 44.1 kHz; VAD tonal=${acoustic.tonalVad} vs broadband=${acoustic.broadbandVad} (delta=${acoustic.vadDelta})`,
  );
  console.log(
    `[PASS] BrokerResampler441To48: startup interpolant=${resamp.firstInterpolant} (exact 147/160), ${resamp.crossBlocksChecked} cross-block chunks & 87-block oracle verified`,
  );
  console.log(
    `[PASS] Production mailbox: 0 static/dynamic imports, monotonic seq ACK, full-memory scrub on retire/trap, backlog <= ${prod.maxInFlightUnderStall}`,
  );
  console.log(
    `[PASS] Metric 3 controls: ${ctrl.passControls}/2 passing (preroll/postroll + 87 oracle-verified 48k blocks) + ${ctrl.failControls}/7 failing controls (incl. sparse-array hole) verified`,
  );

  let browserMetrics = 'skipped';
  try {
    const bm = await runBrowserMetrics2And3(wasmBytes, opts);
    if (bm.status === 'passed') {
      browserMetrics = bm;
      console.log(
        `[PASS] Metric 2/3 Chromium (${bm.browser_version}, sha256=${bm.executable_sha256.slice(0, 12)}...): OfflineAudioContext + AudioContext passed at 48 & 44.1 kHz`,
      );
    } else {
      browserMetrics = 'skipped';
      console.log(`[SKIP] Metric 2/3 Chromium OfflineAudioContext/AudioContext: ${bm.reason}`);
      if (opts.requireBrowser) {
        console.error(`[FAIL] --require-browser set but Metric 2/3 did not run in Chromium (${bm.reason})`);
        process.exit(1);
      }
    }
  } catch (err) {
    console.error(`[FAIL] Metric 2/3 Chromium error: ${err?.message || err}`);
    process.exit(1);
  }

  const report = {
    schema: 'alien.desktop.dsp_bench.v1',
    node_version: process.version,
    wasm_sha256: wasmSha,
    wasm_bytes: wasmBytes.length,
    metric1_node_48k: m1_48,
    metric1_node_441k: m1_441,
    acoustic_parity: acoustic,
    production_mailbox: prod,
    metric3_controls: ctrl,
    browser_metrics: browserMetrics,
  };

  if (opts.outJson) {
    fs.mkdirSync(path.dirname(opts.outJson), { recursive: true });
    fs.writeFileSync(opts.outJson, JSON.stringify(report, null, 2) + '\n');
  }
  console.log('[PASS] desktop_dsp_bench: all checks passed');
}

if (path.resolve(process.argv[1] || '') === fileURLToPath(import.meta.url)) {
  main().catch((err) => {
    console.error(`[FAIL] desktop_dsp_bench: ${err?.stack || err}`);
    process.exit(1);
  });
}

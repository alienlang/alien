/**
 * AlienAudio DSP Studio: Live Direct Wasm32 SIMD128 AudioWorklet UI.
 * Zero external dependencies, strict offline CSP, COOP/COEP SharedArrayBuffer + MessagePort fallback.
 * Uses the exact 4-argument `createAdspWorklet(ctx, manifest, artifacts, options)` and
 * 3-argument `detectVariant(bytesShared, bytesUnshared, options)` APIs from `ext/audio_rt/web/adsp_main.mjs`.
 */
import { createAdspWorklet, detectVariant } from "./adsp_main.mjs";
import {
  ADSP_OK,
  EV_BANK,
  EV_BANK_COEF,
  EV_FLAG_HEAD,
  EV_FLAG_MEMBER,
  EV_FLAG_SINGLE,
  EV_PARAM,
} from "./adsp_ring.mjs";

export const STUDIO_MODULE_KEYS = Object.freeze([
  "synth64",
  "biquad8",
  "freeverb",
  "convolver_1s",
  "ns_48k",
  "vad_48k",
  "aec_dual",
  "rnn_vad",
  "binaural_hrtf",
  "pitch_shift",
  "multiband_comp3",
  "chorus",
  "w8b_neural_ns",
  "fm4_synth",
  "wt_synth",
  "granular",
  "zdf_ladder",
  "tape_sat",
  "shimmer_delay",
]);

/** Build an 8-frame x 256-sample band-limited morphing wavetable atlas for `wt_synth` KTable 0. */
export function buildWavetableAtlas() {
  const out = new Float32Array(8 * 256);
  for (let f = 0; f < 8; f++) {
    const maxHarm = 1 + f * 3;
    for (let i = 0; i < 256; i++) {
      const ph = (2 * Math.PI * i) / 256;
      let v = 0;
      for (let h = 1; h <= maxHarm; h++) {
        const w = (f % 2 === 0) ? (1 / h) : ((h % 2 === 1) ? (1 / (h * h)) : 0);
        v += w * Math.sin(h * ph);
      }
      out[f * 256 + i] = Math.fround(v * 0.55);
    }
  }
  return [{ id: 0, values: out }];
}

const NOTES = [
  { midi: 60, name: "C4", sharp: false }, { midi: 61, name: "C#4", sharp: true },
  { midi: 62, name: "D4", sharp: false }, { midi: 63, name: "D#4", sharp: true },
  { midi: 64, name: "E4", sharp: false }, { midi: 65, name: "F4", sharp: false },
  { midi: 66, name: "F#4", sharp: true }, { midi: 67, name: "G4", sharp: false },
  { midi: 68, name: "G#4", sharp: true }, { midi: 69, name: "A4", sharp: false },
  { midi: 70, name: "A#4", sharp: true }, { midi: 71, name: "B4", sharp: false },
  { midi: 72, name: "C5", sharp: false }, { midi: 74, name: "D5", sharp: false },
];

const EQ_BANDS = ["60Hz", "170Hz", "350Hz", "1kHz", "2.5kHz", "5kHz", "10kHz", "14kHz"];
const EQ_FREQS = [60, 170, 350, 1000, 2500, 5000, 10000, 14000];
const ARP_PATTERN = [60, 64, 67, 71, 72, 67, 64, 62];
const PROCESSOR_NAME = "adsp-audio-worklet";

/**
 * Compute 5-coeff Jury-stable EQ biquad (b0, b1, b2, a1, a2) for W1 biquad8 bank updates.
 * Guarantees margin >= 0.002 (> biquad8's 0.001 Jury limit) across all 8 bands and -12..+12 dB,
 * sanitizing non-finite or out-of-range inputs to unity [1, 0, 0, 0, 0].
 */
export function peakingCoeffs(freq, sr, gainDb, q = 1.2) {
  if (!Number.isFinite(freq) || !Number.isFinite(sr) || !Number.isFinite(gainDb) || !Number.isFinite(q)) {
    return [1, 0, 0, 0, 0];
  }
  if (freq <= 0 || sr <= 0 || q <= 0 || Math.abs(gainDb) < 1e-6) return [1, 0, 0, 0, 0];
  const clampedGain = Math.max(-24, Math.min(24, gainDb));
  // Sub-500 Hz bands use a 1st-order shelf (a2=0, 1+a1 >= 0.015) so poles never approach z=+1 too closely.
  if (freq < 500) {
    const g = Math.pow(10, clampedGain / 20);
    const p = Math.min(0.985, Math.max(0.5, Math.exp((-2 * Math.PI * freq) / Math.max(8000, sr))));
    const b0 = 1 + (g - 1) * (1 - p);
    const b1 = -p;
    const out = [b0, b1, 0, -p, 0];
    return biquadSectionAdmissible(out) ? out : [1, 0, 0, 0, 0];
  }
  const A = Math.pow(10, clampedGain / 40);
  const w0 = (2 * Math.PI * Math.min(freq, sr * 0.45)) / sr;
  const cw = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);
  const a0 = 1 + alpha / A;
  const b0 = (1 + alpha * A) / a0;
  const b1 = (-2 * cw) / a0;
  const b2 = (1 - alpha * A) / a0;
  let a1 = (-2 * cw) / a0;
  let a2 = (1 - alpha / A) / a0;
  if (Math.abs(a2) >= 0.997 || 1 + a1 + a2 <= 0.002 || 1 - a1 + a2 <= 0.002) {
    const r = 0.99;
    a1 *= r;
    a2 *= r * r;
  }
  const out = [b0, b1, b2, a1, a2];
  return biquadSectionAdmissible(out) ? out : [1, 0, 0, 0, 0];
}

/** Check Schur-Cohn stability margin (> 0.001) and magnitude bound (<= 100) for a 5-coeff biquad section. */
export function biquadSectionAdmissible(c) {
  if (!c || c.length < 5) return false;
  for (let j = 0; j < 5; j++) if (!Number.isFinite(c[j]) || Math.abs(c[j]) > 100.0) return false;
  return Math.abs(c[4]) < 1 - 0.0011 && Math.abs(c[3]) < 1 + c[4] - 0.0011;
}

/** Build the 40-element Float64Array biquad8 bank image for startup `setupBanks`. */
export function buildEqBankCoeffs(gainsDb, sr = 48000) {
  const out = new Float64Array(40);
  for (let i = 0; i < 8; i++) {
    let c = peakingCoeffs(EQ_FREQS[i], sr, gainsDb ? gainsDb[i] : 0);
    if (!biquadSectionAdmissible(c)) c = [1, 0, 0, 0, 0];
    for (let j = 0; j < 5; j++) out[i * 5 + j] = c[j];
  }
  return out;
}

/** Compatibility alias returning a 40-element Float32Array biquad8 bank image. */
export function buildEqBank(sr = 48000, gainsDb = null) {
  return Float32Array.from(buildEqBankCoeffs(gainsDb, sr));
}

/** Build valid ADSP EV_PARAM event records for `shared` (`when`) or `unshared` (`offset`) mode. */
export function buildParamEvents(paramPairs, mode = "unshared", whenFrame = 0) {
  const isShared = mode === "shared";
  const stamp = isShared ? (whenFrame >>> 0) : 0;
  return paramPairs.map(({ id, value }) => {
    const num = Number(value);
    const rec = {
      kind: EV_PARAM,
      flags: EV_FLAG_SINGLE,
      target: id >>> 0,
      group: 0,
      value: Number.isFinite(num) ? num : 0.0,
    };
    if (isShared) rec.when = stamp;
    else rec.offset = stamp;
    return rec;
  });
}

/** Build a valid 6-record partial-bank unit (EV_BANK head + 5 EV_BANK_COEF members, fits group_cap=8). */
export function buildBankBandEvents(bankId, bandIdx, coeffs5, mode = "unshared", whenFrame = 0) {
  const isShared = mode === "shared";
  const stamp = isShared ? (whenFrame >>> 0) : 0;
  const safeCoeffs = biquadSectionAdmissible(coeffs5) ? coeffs5 : [1, 0, 0, 0, 0];
  const base = (bandIdx | 0) * 5;
  const head = {
    kind: EV_BANK,
    flags: EV_FLAG_HEAD,
    target: bankId >>> 0,
    group: 6,
    value: 0,
  };
  if (isShared) head.when = stamp;
  else head.offset = stamp;
  const events = [head];
  for (let k = 0; k < 5; k++) {
    const m = {
      kind: EV_BANK_COEF,
      flags: EV_FLAG_MEMBER,
      target: (base + k) >>> 0,
      group: 0,
      value: Number(safeCoeffs[k]),
    };
    if (isShared) m.when = stamp;
    else m.offset = stamp;
    events.push(m);
  }
  return events;
}

/** Dispatch validated EV_PARAM updates to either SharedRingProducer or UnsharedGrantProducer. */
export function sendParamUpdates(handle, paramPairs) {
  if (!handle || !handle.producer || !Array.isArray(paramPairs) || paramPairs.length === 0) {
    return ADSP_OK;
  }
  const mode = handle.variant === "shared" ? "shared" : "unshared";
  if (mode === "shared") {
    const pos = handle.producer.position();
    const when = pos >= 0 ? pos : 0;
    const gcap = (handle.manifest && handle.manifest.group_cap) ? handle.manifest.group_cap : 8;
    const all = buildParamEvents(paramPairs, "shared", when);
    for (let i = 0; i < all.length; i += gcap) {
      const rc = handle.producer.pushBatch(all.slice(i, i + gcap));
      if (rc !== ADSP_OK) return rc;
    }
    return ADSP_OK;
  }
  const all = buildParamEvents(paramPairs, "unshared", 0);
  for (let i = 0; i < all.length; i++) {
    const rc = handle.producer.enqueueUnit([all[i]]);
    if (rc !== ADSP_OK) return rc;
  }
  return ADSP_OK;
}

/** Dispatch one 5-coeff partial-bank update unit (6 records) to biquad8. */
export function sendBankBandUpdate(handle, bankId, bandIdx, coeffs5) {
  if (!handle || !handle.producer) return ADSP_OK;
  const mode = handle.variant === "shared" ? "shared" : "unshared";
  if (mode === "shared") {
    const pos = handle.producer.position();
    const when = pos >= 0 ? pos : 0;
    const unit = buildBankBandEvents(bankId, bandIdx, coeffs5, "shared", when);
    return handle.producer.pushBatch(unit);
  }
  const unit = buildBankBandEvents(bankId, bandIdx, coeffs5, "unshared", 0);
  return handle.producer.enqueueUnit(unit);
}

/** In-place radix-2 Cooley-Tukey forward FFT of length 256 (zero external deps). */
export function fft256(re, im) {
  const N = 256;
  for (let i = 1, j = 0; i < N; i++) {
    let bit = N >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;
    if (i < j) {
      const tr = re[i]; re[i] = re[j]; re[j] = tr;
      const ti = im[i]; im[i] = im[j]; im[j] = ti;
    }
  }
  for (let len = 2; len <= N; len <<= 1) {
    const ang = (-2 * Math.PI) / len;
    const wlenR = Math.cos(ang);
    const wlenI = Math.sin(ang);
    const half = len >> 1;
    for (let i = 0; i < N; i += len) {
      let wR = 1;
      let wI = 0;
      for (let j = 0; j < half; j++) {
        const uR = re[i + j];
        const uI = im[i + j];
        const vR = re[i + j + half] * wR - im[i + j + half] * wI;
        const vI = re[i + j + half] * wI + im[i + j + half] * wR;
        re[i + j] = uR + vR;
        im[i + j] = uI + vI;
        re[i + j + half] = uR - vR;
        im[i + j + half] = uI - vI;
        const nR = wR * wlenR - wI * wlenI;
        wI = wR * wlenI + wI * wlenR;
        wR = nR;
      }
    }
  }
}

/**
 * Synthesize 4 transposed W4 KTable arrays (`h_lr, h_lm, h_rr, h_rm`, length `nParts * 132` each)
 * for runtime IR upload into `convolver_1s` (`hall`, `plate`, or `chamber`).
 */
export function buildConvolverTables(kind = "hall", sr = 48000, nParts = 375) {
  const totalSamples = nParts * 128;
  const decay = kind === "hall" ? 6.9 : kind === "plate" ? 10.2 : 15.5;
  const tailGain = kind === "hall" ? 0.14 : kind === "plate" ? 0.17 : 0.12;
  let sL = kind === "hall" ? 13371337 : kind === "plate" ? 79197919 : 42114211;
  let sR = (sL ^ 0x5a5a5a5a) >>> 0;
  const rndL = () => {
    sL = (Math.imul(sL, 1664525) + 1013904223) >>> 0;
    return (sL / 4294967296) * 2 - 1;
  };
  const rndR = () => {
    sR = (Math.imul(sR, 1664525) + 1013904223) >>> 0;
    return (sR / 4294967296) * 2 - 1;
  };

  const irL = new Float32Array(totalSamples);
  const irR = new Float32Array(totalSamples);
  irL[0] = 0.45;
  irR[0] = 0.45;
  const erTaps = kind === "hall" ? [211, 479, 863, 1427] : kind === "plate" ? [103, 251, 521, 907] : [67, 173, 359, 619];
  for (let t = 0; t < erTaps.length; t++) {
    const idx = erTaps[t];
    if (idx < totalSamples) {
      irL[idx] += 0.22 / (t + 1);
      irR[Math.min(totalSamples - 1, idx + 19)] += 0.20 / (t + 1);
    }
  }
  for (let i = 1; i < totalSamples; i++) {
    const env = Math.exp((-decay * i) / Math.max(1, sr));
    irL[i] += tailGain * env * rndL();
    irR[i] += tailGain * env * rndR();
  }

  const hLen = nParts * 132;
  const hLr = new Float32Array(hLen);
  const hLm = new Float32Array(hLen);
  const hRr = new Float32Array(hLen);
  const hRm = new Float32Array(hLen);
  const re = new Float64Array(256);
  const im = new Float64Array(256);
  const packChan = (src, outRe, outIm) => {
    for (let p = 0; p < nParts; p++) {
      re.fill(0);
      im.fill(0);
      const base = p * 128;
      for (let i = 0; i < 128; i++) re[i] = src[base + i];
      fft256(re, im);
      for (let j = 0; j < 33; j++) {
        const jOff = j * 4 * nParts + p * 4;
        for (let lane = 0; lane < 4; lane++) {
          const k = j * 4 + lane;
          if (k <= 128) {
            outRe[jOff + lane] = Math.fround(re[k]);
            outIm[jOff + lane] = (k === 0 || k === 128) ? 0 : Math.fround(im[k]);
          }
        }
      }
    }
  };
  packChan(irL, hLr, hLm);
  packChan(irR, hRr, hRm);
  return [
    { id: 0, values: hLr },
    { id: 1, values: hLm },
    { id: 2, values: hRr },
    { id: 3, values: hRm },
  ];
}

/**
 * Synthesize a 24-direction procedural spherical-head binaural HRTF atlas (`M * P * 528` floats)
 * matching `lib/audio_rt/hrtf_synth.aln` layout (`[dir][HL_r(132), HL_m(132), HR_r(132), HR_m(132)]`).
 */
export function buildHrtfAtlasTable(nDirs = 24, nParts = 1, sr = 48000, elevDeg = 0) {
  const dirStride = nParts * 528;
  const atlas = new Float32Array(nDirs * dirStride);
  const tapsLen = nParts * 128;
  const re = new Float64Array(256);
  const im = new Float64Array(256);
  const hL = new Float64Array(tapsLen);
  const hR = new Float64Array(tapsLen);
  const elevRad = (elevDeg * Math.PI) / 180;
  const pinnaShift = 1 + 0.15 * Math.sin(elevRad);

  const synthEar = (out, delaySamp, shadowAlpha) => {
    out.fill(0);
    const hw = 10;
    let sum = 0;
    for (let i = 0; i < tapsLen; i++) {
      const dt = i - delaySamp;
      if (Math.abs(dt) < hw) {
        const sinc = Math.abs(dt) < 1e-9 ? 1.0 : Math.sin(Math.PI * dt) / (Math.PI * dt);
        const u = (dt + hw) / (2 * hw);
        const win = 0.42 - 0.5 * Math.cos(2 * Math.PI * u) + 0.08 * Math.cos(4 * Math.PI * u);
        out[i] = sinc * win;
        sum += out[i];
      }
    }
    const inv = sum > 1e-6 ? 1 / sum : 1;
    let y1 = 0;
    for (let i = 0; i < tapsLen; i++) {
      const x = out[i] * inv;
      const y = (1 - shadowAlpha) * x + shadowAlpha * y1;
      y1 = y;
      out[i] = y;
    }
  };

  for (let d = 0; d < nDirs; d++) {
    const azDeg = -180 + d * (360 / nDirs);
    const azRad = (azDeg * Math.PI) / 180;
    const sinAz = Math.sin(azRad) * Math.cos(elevRad);
    // Woodworth-Schlosberg ITD (~0.65 ms max at +/-90 deg)
    const maxItdSamp = 0.00065 * sr;
    const baseDelay = 20.0 * pinnaShift;
    const itd = maxItdSamp * sinAz;
    const dL = Math.max(4, baseDelay - 0.5 * itd);
    const dR = Math.max(4, baseDelay + 0.5 * itd);
    const shL = Math.max(0.02, Math.min(0.65, 0.18 + 0.32 * sinAz));
    const shR = Math.max(0.02, Math.min(0.65, 0.18 - 0.32 * sinAz));
    synthEar(hL, dL, shL);
    synthEar(hR, dR, shR);

    const dOff = d * dirStride;
    const subStride = nParts * 132;
    const packEar = (src, reOff, imOff) => {
      for (let p = 0; p < nParts; p++) {
        re.fill(0);
        im.fill(0);
        for (let i = 0; i < 128; i++) re[i] = src[p * 128 + i];
        fft256(re, im);
        for (let j = 0; j < 33; j++) {
          const jOff = j * 4 * nParts + p * 4;
          for (let lane = 0; lane < 4; lane++) {
            const k = j * 4 + lane;
            if (k <= 128) {
              atlas[reOff + jOff + lane] = Math.fround(re[k]);
              atlas[imOff + jOff + lane] = (k === 0 || k === 128) ? 0 : Math.fround(im[k]);
            }
          }
        }
      }
    };
    packEar(hL, dOff, dOff + subStride);
    packEar(hR, dOff + 2 * subStride, dOff + 3 * subStride);
  }
  return [{ id: 0, values: atlas }];
}

/** Build validated `setupParams`, `setupTables`, and `setupBanks` options for any Studio module. */
export function buildModuleSetupOptions(key, manifest, sr = 48000, opts = {}) {
  const setup = {};
  if (key === "synth64") {
    const params = [];
    for (let v = 0; v < 64; v++) params.push({ id: 64 + v, value: 0.0 });
    setup.setupParams = params;
  } else if (key === "biquad8" && Array.isArray(manifest.banks) && manifest.banks.length > 0) {
    setup.setupBanks = [{ id: 0, coeffs: buildEqBankCoeffs(opts.eqGainsDb || null, sr) }];
  } else if (key === "convolver_1s" && Array.isArray(manifest.tables) && manifest.tables.length === 4) {
    const tlen = manifest.tables[0].length;
    const nParts = Math.max(1, Math.floor(tlen / 132));
    setup.setupTables = buildConvolverTables(opts.activeIr || "hall", sr, nParts);
  } else if (key === "binaural_hrtf" && Array.isArray(manifest.tables) && manifest.tables.length === 1) {
    const tlen = manifest.tables[0].length;
    const nDirs = Math.max(1, Math.floor(tlen / 528));
    setup.setupTables = buildHrtfAtlasTable(nDirs, 1, sr, opts.elevDeg || 0);
  } else if (key === "wt_synth" && Array.isArray(manifest.tables) && manifest.tables.length >= 1) {
    setup.setupTables = buildWavetableAtlas();
  }
  return setup;
}

/** Compatibility alias for manifest-driven convolver setup table construction. */
export function buildConvolverSetupTables(kind, manifestTables, sr = 48000) {
  const tlen = Array.isArray(manifestTables) && manifestTables.length > 0 ? manifestTables[0].length : 132 * 375;
  const nParts = Math.max(1, Math.floor(tlen / 132));
  return buildConvolverTables(kind || "hall", sr, nParts);
}

/** Compatibility alias for Studio bundle createAdspWorklet setup options. */
export function studioBundleOptions(key, mJson, sr = 48000, irKind = "hall", gainsDb = null) {
  return buildModuleSetupOptions(key, mJson, sr, { activeIr: irKind, eqGainsDb: gainsDb });
}

/** Compatibility alias dispatching `{target, value}` or `{id, value}` parameter pairs. */
export function sendParamEvents(handle, pairs) {
  return sendParamUpdates(handle, (pairs || []).map((p) => ({
    id: (p.id !== undefined ? p.id : p.target) >>> 0,
    value: Number(p.value),
  })));
}

/** Compatibility alias updating all 8 sections of a 40-coeff biquad bank via partial-bank units. */
export function sendBankUpdate(handle, bankId, coeffs) {
  if (!handle || !coeffs || coeffs.length < 40) return ADSP_OK;
  for (let b = 0; b < 8; b++) {
    const rc = sendBankBandUpdate(handle, bankId, b, coeffs.subarray ? coeffs.subarray(b * 5, b * 5 + 5) : coeffs.slice(b * 5, b * 5 + 5));
    if (rc !== ADSP_OK) return rc;
  }
  return ADSP_OK;
}

/** Compute RMS amplitude of a Float32Array time-domain buffer (ignoring non-finite samples). */
export function computeRms(buf) {
  let acc = 0;
  for (let i = 0; i < buf.length; i++) {
    const v = buf[i];
    if (Number.isFinite(v)) acc += v * v;
  }
  return Math.sqrt(acc / Math.max(1, buf.length));
}

/** Compute non-negative attenuation / ERLE in dB from pre and post RMS levels. */
export function computeDbReduction(preRms, postRms) {
  if (!Number.isFinite(preRms) || !(preRms > 1e-5)) return 0;
  const safePost = Number.isFinite(postRms) ? postRms : 0;
  const ratio = preRms / Math.max(safePost, 1e-6);
  return Math.max(0, Math.min(60, 20 * Math.log10(ratio)));
}

const state = {
  manifest: null,
  ctx: null,
  variant: "unshared",
  artifactsCache: {},
  handles: {},
  nodes: {},
  bypass: {
    eq: false,
    chorus: true,
    pitch: true,
    hrtf: true,
    mbcomp: false,
    fx: false,
    ladder: true,
    tape: true,
    gran: true,
    shimmer: true,
  },
  activeSource: "synth64",
  neuralNsOn: true,
  seqSteps: [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1],
  seqNotes: [60, 64, 67, 71, 72, 67, 64, 60, 62, 65, 69, 72, 74, 71, 67, 64],
  seqTimer: null,
  seqPos: 0,
  worker: null,
  workerReqId: 0,
  workerPending: new Map(),
  arpTimer: null,
  arpStep: 0,
  probeTimer: null,
  voiceTestActive: false,
  voiceMonitor: false,
  micActive: false,
  micStream: null,
  micSource: null,
  eqGainsDb: new Float32Array(8),
  activeIr: "hall",
  elevDeg: 0,
  swappingIr: false,
  pendingIr: null,
  swappingHrtf: false,
  pendingElev: null,
  voiceOscs: null,
};

const $ = (id) => (typeof document !== "undefined" ? document.getElementById(id) : null);

function setStatus(text) {
  const el = $("status-pill");
  if (el) el.textContent = text;
}

function fmtBytes(n) {
  if (!Number.isFinite(n)) return "--";
  if (n >= 1024) return `${(n / 1024).toFixed(1)} KB`;
  return `${n} B`;
}

async function fetchJson(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} for ${url}`);
  return r.json();
}

async function fetchBytes(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error(`HTTP ${r.status} for ${url}`);
  return new Uint8Array(await r.arrayBuffer());
}

async function fetchModuleArtifacts(key) {
  if (state.artifactsCache[key]) return state.artifactsCache[key];
  const entry = state.manifest && state.manifest.modules && state.manifest.modules[key];
  if (!entry) throw new Error(`missing studio manifest module: ${key}`);
  const [manifest, wasmShared, wasmUnshared] = await Promise.all([
    fetchJson(`./${entry.manifest}`),
    fetchBytes(`./${entry.shared}`),
    fetchBytes(`./${entry.unshared}`),
  ]);
  const picked = detectVariant(wasmShared, wasmUnshared);
  if (!picked) throw new Error(`${key}: no supported SIMD128 wasm32 variant`);
  const cached = { manifest, wasmShared, wasmUnshared, variant: picked.variant };
  state.artifactsCache[key] = cached;
  return cached;
}

async function loadWorkletBundle(key, extraOpts = {}) {
  const art = await fetchModuleArtifacts(key);
  const setup = buildModuleSetupOptions(key, art.manifest, state.ctx.sampleRate, {
    eqGainsDb: state.eqGainsDb,
    activeIr: state.activeIr,
    elevDeg: state.elevDeg,
    ...extraOpts,
  });
  return createAdspWorklet(
    state.ctx,
    art.manifest,
    { wasmShared: art.wasmShared, wasmUnshared: art.wasmUnshared },
    {
      processorName: PROCESSOR_NAME,
      ...setup,
    },
  );
}

function buildKeyboard() {
  const kb = $("keyboard");
  if (!kb) return;
  kb.textContent = "";
  for (const n of NOTES) {
    const el = document.createElement("button");
    el.type = "button";
    el.className = n.sharp ? "key sharp" : "key";
    el.textContent = n.name;
    el.dataset.midi = String(n.midi);
    const onDown = (ev) => {
      ev.preventDefault();
      el.classList.add("active");
      triggerNote(n.midi, 0.85);
    };
    const onUp = () => {
      el.classList.remove("active");
      triggerNote(n.midi, 0.0);
    };
    el.addEventListener("pointerdown", onDown);
    el.addEventListener("pointerup", onUp);
    el.addEventListener("pointerleave", onUp);
    el.addEventListener("pointercancel", onUp);
    kb.appendChild(el);
  }
}

function buildEqUi() {
  const box = $("eq-sliders");
  if (!box) return;
  box.textContent = "";
  EQ_BANDS.forEach((lbl, idx) => {
    const wrap = document.createElement("div");
    wrap.className = "eq-band";
    const inp = document.createElement("input");
    inp.type = "range";
    inp.min = "-12";
    inp.max = "12";
    inp.step = "0.5";
    inp.value = "0";
    inp.setAttribute("aria-label", `EQ ${lbl}`);
    const val = document.createElement("span");
    val.textContent = "0dB";
    inp.addEventListener("input", () => {
      const db = Number(inp.value);
      state.eqGainsDb[idx] = db;
      val.textContent = `${db > 0 ? "+" : ""}${db}dB`;
      pushEqBand(idx);
    });
    const name = document.createElement("span");
    name.textContent = lbl;
    wrap.append(val, inp, name);
    box.appendChild(wrap);
  });
}

function checkRc(label, rc) {
  if (rc !== ADSP_OK) {
    console.warn(`[studio] ${label} event returned rc=${rc}`);
  }
}

function triggerNote(midi, velocity) {
  if (!state.ctx) return;
  const freq = 440.0 * Math.pow(2, (midi - 69) / 12);
  const dt = Math.min(0.45, Math.max(0.00001, freq / state.ctx.sampleRate));
  const gate = velocity > 0 ? Math.min(1.0, velocity) : 0.0;
  const send64 = (h) => {
    if (!h) return;
    const vIdx = ((midi % 64) + 64) % 64;
    checkRc("synth64 note", sendParamUpdates(h, [{ id: vIdx, value: dt }, { id: 64 + vIdx, value: gate }]));
  };
  const send8 = (h, label) => {
    if (!h) return;
    const vIdx = ((midi % 8) + 8) % 8;
    checkRc(label, sendParamUpdates(h, [{ id: vIdx, value: dt }, { id: 8 + vIdx, value: gate }]));
  };
  if (gate === 0.0) {
    send64(state.handles.synth64);
    send8(state.handles.fm4_synth, "fm4_synth note");
    send8(state.handles.wt_synth, "wt_synth note");
    return;
  }
  if (state.activeSource === "fm4_synth") send8(state.handles.fm4_synth, "fm4_synth note");
  else if (state.activeSource === "wt_synth") send8(state.handles.wt_synth, "wt_synth note");
  else send64(state.handles.synth64);
}

function pushSynthGlobals() {
  const h = state.handles.synth64;
  if (!h || !state.ctx) return;
  const cutoffHz = Number($("p-cutoff").value);
  const g = Math.min(1.5, Math.max(0.01, Math.tan((Math.PI * cutoffHz) / state.ctx.sampleRate)));
  const relSec = Number($("p-release").value);
  const rel = Math.min(1.0, Math.max(0.0001, 1.0 / (relSec * state.ctx.sampleRate * 0.05)));
  checkRc("synth64 globals", sendParamUpdates(h, [
    { id: 128, value: g },
    { id: 133, value: rel },
  ]));
}

function pushEqBand(bandIdx) {
  const h = state.handles.biquad8;
  if (!h || !state.ctx) return;
  const db = state.bypass.eq ? 0 : state.eqGainsDb[bandIdx];
  const coeffs = peakingCoeffs(EQ_FREQS[bandIdx], state.ctx.sampleRate, db);
  checkRc(`biquad8 band ${bandIdx}`, sendBankBandUpdate(h, 0, bandIdx, coeffs));
}

function pushAllEqBands() {
  for (let i = 0; i < 8; i++) pushEqBand(i);
}

function pushChorusParams() {
  const rate = Number($("p-chorus-rate").value);
  const depth = Number($("p-chorus-depth").value);
  const rawMix = Number($("p-chorus-mix").value);
  $("val-chorus-rate").textContent = rate.toFixed(2);
  $("val-chorus-depth").textContent = depth.toFixed(1);
  $("val-chorus-mix").textContent = String(Math.round(rawMix * 100));
  const h = state.handles.chorus;
  if (!h) return;
  const mix = state.bypass.chorus ? 0.0 : rawMix;
  checkRc("chorus", sendParamUpdates(h, [
    { id: 0, value: rate },
    { id: 1, value: depth },
    { id: 4, value: mix },
  ]));
}

function pushPitchParams() {
  const h = state.handles.pitch_shift;
  const raw = Number($("p-pitch").value);
  $("val-pitch").textContent = raw.toFixed(2);
  if (!h) return;
  const ratio = state.bypass.pitch ? 1.0 : raw;
  checkRc("pitch_shift", sendParamUpdates(h, [{ id: 0, value: ratio }]));
}

function pushHrtfAzimuth() {
  const az = Number($("p-az").value);
  $("val-az").textContent = String(az);
  const h = state.handles.binaural_hrtf;
  if (!h) return;
  const dirIdx = ((Math.round((az + 180) / 15) % 24) + 24) % 24;
  checkRc("binaural_hrtf", sendParamUpdates(h, [{ id: 0, value: dirIdx }]));
  updateSpatialMixGains();
}

function pushMultibandParams() {
  const drive = Number($("p-mbcomp").value);
  const thr = Number($("p-mbthr").value);
  $("val-mbcomp").textContent = String(Math.round(drive * 100));
  $("val-mbthr").textContent = thr.toFixed(2);
  const h = state.handles.multiband_comp3;
  if (!h) return;
  const ratio = 1.0 + drive * 7.0;
  const makeup = 1.0 + drive * 1.2;
  checkRc("multiband_comp3", sendParamUpdates(h, [
    { id: 0, value: thr }, { id: 1, value: ratio }, { id: 4, value: makeup },
    { id: 5, value: thr }, { id: 6, value: ratio }, { id: 9, value: makeup },
    { id: 10, value: thr }, { id: 11, value: ratio }, { id: 14, value: makeup },
  ]));
  updateMultibandBypassGains();
}

function pushFreeverbParams() {
  const h = state.handles.freeverb;
  const room = Number($("p-rvb-room").value);
  const damp = Number($("p-rvb-damp").value);
  const wet = Number($("p-rvb-wet").value);
  if (h) {
    checkRc("freeverb", sendParamUpdates(h, [
      { id: 0, value: room },
      { id: 1, value: damp },
      { id: 2, value: wet },
      { id: 3, value: 0.0 },
    ]));
  }
  if (state.nodes.rvbWet && state.ctx) {
    state.nodes.rvbWet.gain.setTargetAtTime(state.bypass.fx ? 0 : wet, state.ctx.currentTime, 0.015);
  }
}

function pushNsParams() {
  const h = state.handles.ns_48k;
  if (!h) return;
  const lvl = $("t-ns").checked ? Number($("p-ns-level").value) : 0;
  checkRc("ns_48k", sendParamUpdates(h, [{ id: 0, value: lvl }]));
}

function updateSpatialMixGains() {
  if (!state.ctx || !state.nodes.hrtfDry || !state.nodes.hrtfWet) return;
  const t = state.ctx.currentTime;
  const on = !state.bypass.hrtf && Boolean(state.handles.binaural_hrtf);
  state.nodes.hrtfDry.gain.setTargetAtTime(on ? 0.0 : 1.0, t, 0.015);
  state.nodes.hrtfWet.gain.setTargetAtTime(on ? 1.0 : 0.0, t, 0.015);
}

function updateMultibandBypassGains() {
  if (!state.ctx || !state.nodes.mbDry || !state.nodes.mbWet) return;
  const t = state.ctx.currentTime;
  const on = !state.bypass.mbcomp && Boolean(state.handles.multiband_comp3);
  state.nodes.mbDry.gain.setTargetAtTime(on ? 0.0 : 1.0, t, 0.015);
  state.nodes.mbWet.gain.setTargetAtTime(on ? 1.0 : 0.0, t, 0.015);
}

async function swapConvolverIr(kind) {
  state.activeIr = kind;
  if (!state.ctx || !state.nodes.fxSendBus || !state.nodes.convWet) {
    setStatus(`1s Convolver IR preset selected: ${kind}`);
    return;
  }
  if (state.swappingIr) {
    state.pendingIr = kind;
    return;
  }
  state.swappingIr = true;
  setStatus(`Uploading 4x49500 KTable IR (${kind}) to convolver_1s...`);
  try {
    const oldH = state.handles.convolver_1s;
    const newH = await loadWorkletBundle("convolver_1s", { activeIr: kind });
    state.nodes.fxSendBus.connect(newH.inputGains[0]);
    newH.node.connect(state.nodes.convWet);
    state.handles.convolver_1s = newH;
    if (oldH) {
      try { state.nodes.fxSendBus.disconnect(oldH.inputGains[0]); } catch (_) {}
      try { oldH.node.disconnect(state.nodes.convWet); } catch (_) {}
      await oldH.retire();
    }
    setStatus(`1s Convolver KTable IR active: ${kind}`);
  } catch (err) {
    setStatus(`Convolver IR upload error: ${err.message}`);
  } finally {
    state.swappingIr = false;
    if (state.pendingIr && state.pendingIr !== kind) {
      const next = state.pendingIr;
      state.pendingIr = null;
      swapConvolverIr(next);
    } else {
      state.pendingIr = null;
    }
  }
}

async function swapHrtfElevation(elevDeg) {
  state.elevDeg = elevDeg;
  if (!state.ctx || !state.nodes.hrtfMonoIn || !state.nodes.hrtfWet) return;
  if (state.swappingHrtf) {
    state.pendingElev = elevDeg;
    return;
  }
  state.swappingHrtf = true;
  try {
    const oldH = state.handles.binaural_hrtf;
    const newH = await loadWorkletBundle("binaural_hrtf", { elevDeg });
    state.nodes.hrtfMonoIn.connect(newH.inputGains[0]);
    newH.node.connect(state.nodes.hrtfWet);
    state.handles.binaural_hrtf = newH;
    pushHrtfAzimuth();
    if (oldH) {
      try { state.nodes.hrtfMonoIn.disconnect(oldH.inputGains[0]); } catch (_) {}
      try { oldH.node.disconnect(state.nodes.hrtfWet); } catch (_) {}
      await oldH.retire();
    }
  } catch (err) {
    setStatus(`HRTF elevation swap error: ${err.message}`);
  } finally {
    state.swappingHrtf = false;
    if (state.pendingElev !== null && state.pendingElev !== elevDeg) {
      const next = state.pendingElev;
      state.pendingElev = null;
      swapHrtfElevation(next);
    } else {
      state.pendingElev = null;
    }
  }
}

function buildSyntheticVoiceSource(ctx) {
  const bus = ctx.createGain();
  bus.gain.value = 0.0;
  // Formant-like voiced tone + pink-ish broadband noise bed for live W8 NS / W7 VAD / RNN-VAD / W9 AEC
  const osc1 = ctx.createOscillator();
  osc1.type = "sawtooth";
  osc1.frequency.value = 155;
  const osc2 = ctx.createOscillator();
  osc2.type = "triangle";
  osc2.frequency.value = 310;
  const bp = ctx.createBiquadFilter();
  bp.type = "bandpass";
  bp.frequency.value = 720;
  bp.Q.value = 2.2;
  const voiceGate = ctx.createGain();
  voiceGate.gain.value = 0.25;
  const lfo = ctx.createOscillator();
  lfo.frequency.value = 1.6;
  const lfoDepth = ctx.createGain();
  lfoDepth.gain.value = 0.22;
  lfo.connect(lfoDepth);
  lfoDepth.connect(voiceGate.gain);

  const noiseBuf = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate);
  const nd = noiseBuf.getChannelData(0);
  let s = 2463534242;
  for (let i = 0; i < nd.length; i++) {
    s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
    nd[i] = ((s / 4294967296) * 2 - 1) * 0.08;
  }
  const noiseSrc = ctx.createBufferSource();
  noiseSrc.buffer = noiseBuf;
  noiseSrc.loop = true;

  const farOsc = ctx.createOscillator();
  farOsc.type = "sine";
  farOsc.frequency.value = 420;
  const farGain = ctx.createGain();
  farGain.gain.value = 0.0;

  osc1.connect(bp);
  osc2.connect(bp);
  bp.connect(voiceGate);
  voiceGate.connect(bus);
  noiseSrc.connect(bus);
  farOsc.connect(farGain);

  osc1.start();
  osc2.start();
  lfo.start();
  noiseSrc.start();
  farOsc.start();
  return { bus, farGain, osc1, osc2, lfo, noiseSrc, farOsc };
}

function updateVoiceLabGains() {
  if (!state.ctx || !state.voiceOscs) return;
  const t = state.ctx.currentTime;
  const synthOn = state.voiceTestActive && !state.micActive;
  state.voiceOscs.bus.gain.setTargetAtTime(synthOn ? 0.85 : 0.0, t, 0.02);
  state.voiceOscs.farGain.gain.setTargetAtTime((state.voiceTestActive || state.micActive) ? 0.35 : 0.0, t, 0.02);
  if (state.nodes.voiceMonGain && state.nodes.neuralNsMon) {
    const mon = state.voiceMonitor ? 0.35 : 0.0;
    state.nodes.neuralNsMon.gain.setTargetAtTime(state.neuralNsOn ? mon : 0.0, t, 0.02);
    state.nodes.voiceMonGain.gain.setTargetAtTime(state.neuralNsOn ? 0.0 : mon, t, 0.02);
  } else if (state.nodes.voiceMonGain) {
    state.nodes.voiceMonGain.gain.setTargetAtTime(state.voiceMonitor ? 0.35 : 0.0, t, 0.02);
  }
}

async function toggleMic() {
  const btn = $("btn-mic");
  if (!state.ctx) return;
  if (state.micActive) {
    state.micActive = false;
    if (state.micSource) {
      try { state.micSource.disconnect(); } catch (_) {}
      state.micSource = null;
    }
    if (state.micStream) {
      for (const tr of state.micStream.getTracks()) tr.stop();
      state.micStream = null;
    }
    btn.textContent = "Live Mic: OFF";
    btn.classList.remove("active");
    updateVoiceLabGains();
    setStatus("Live microphone stopped");
    return;
  }
  if (!navigator.mediaDevices || typeof navigator.mediaDevices.getUserMedia !== "function") {
    state.voiceTestActive = true;
    $("btn-voice-run").textContent = "Voice Test: ON";
    $("btn-voice-run").classList.add("active");
    updateVoiceLabGains();
    setStatus("getUserMedia unavailable; running synthetic Voice Lab signal");
    return;
  }
  try {
    const stream = await navigator.mediaDevices.getUserMedia({
      audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false },
    });
    const src = state.ctx.createMediaStreamSource(stream);
    src.connect(state.nodes.voiceMicBus);
    state.micStream = stream;
    state.micSource = src;
    state.micActive = true;
    btn.textContent = "Live Mic: ON";
    btn.classList.add("active");
    updateVoiceLabGains();
    setStatus("Live microphone routed into W9 AEC, W8 NS, W7 VAD, and Neural RNN-VAD");
  } catch (err) {
    state.voiceTestActive = true;
    $("btn-voice-run").textContent = "Voice Test: ON";
    $("btn-voice-run").classList.add("active");
    updateVoiceLabGains();
    setStatus(`Mic denied (${err.name || "error"}); switched to synthetic Voice Lab`);
  }
}

function updateModuleChips() {
  const list = $("module-table");
  if (!list || !state.manifest) return;
  const mods = state.manifest.modules || {};
  list.textContent = "";
  let liveCount = 0;
  for (const k of STUDIO_MODULE_KEYS) {
    const v = mods[k];
    if (!v) continue;
    const isLive = Boolean(state.handles[k]);
    if (isLive) liveCount++;
    const chip = document.createElement("span");
    chip.className = isLive ? "mod-chip live" : "mod-chip";
    chip.textContent = `${k}: ${fmtBytes(v.unshared_bytes)}${isLive ? " [LIVE]" : ""}`;
    list.appendChild(chip);
  }
  const rtfEl = $("m-rtf");
  if (rtfEl) rtfEl.textContent = `${liveCount} / ${STUDIO_MODULE_KEYS.length}`;
}

async function startEngine() {
  const btn = $("btn-start");
  btn.disabled = true;
  setStatus("Loading 12 audited wasm32 SIMD128 AudioWorklets...");
  try {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    const ctx = new AudioCtx({ sampleRate: 48000, latencyHint: "interactive" });
    if (ctx.state === "suspended") await ctx.resume();
    state.ctx = ctx;
    await ctx.audioWorklet.addModule("./adsp_processor.mjs");

    // Load ALL 12 audited Wasm32 modules using exact 4-argument createAdspWorklet API
    const loaded = await Promise.all(STUDIO_MODULE_KEYS.map((k) => loadWorkletBundle(k)));
    for (let i = 0; i < STUDIO_MODULE_KEYS.length; i++) {
      state.handles[STUDIO_MODULE_KEYS[i]] = loaded[i];
    }
    const h = state.handles;
    state.variant = h.synth64.variant;

    // Main Music / Spatial / Studio Chain:
    // synth64 -> biquad8 -> chorus -> pitch_shift -> (binaural_hrtf | stereo dry) ->
    // (dry + freeverb + convolver_1s) -> (multiband_comp3 | dry) -> master -> analyser -> destination
    const analyser = ctx.createAnalyser();
    analyser.fftSize = 1024;
    const master = ctx.createGain();
    master.gain.value = Number($("p-master").value);

    const hrtfMonoIn = ctx.createGain();
    hrtfMonoIn.channelCountMode = "explicit";
    hrtfMonoIn.channelCount = 1;
    const hrtfDry = ctx.createGain();
    const hrtfWet = ctx.createGain();
    const fxSendBus = ctx.createGain();
    const dryFx = ctx.createGain();
    dryFx.gain.value = 0.78;
    const rvbWet = ctx.createGain();
    rvbWet.gain.value = Number($("p-rvb-wet").value);
    const convWet = ctx.createGain();
    convWet.gain.value = Number($("p-conv-wet").value);
    const postFxBus = ctx.createGain();
    const mbDry = ctx.createGain();
    const mbWet = ctx.createGain();

    const srcBus = ctx.createGain();
    const srcGains = {
      synth64: ctx.createGain(),
      fm4_synth: ctx.createGain(),
      wt_synth: ctx.createGain(),
    };
    srcGains.synth64.gain.value = 1.0;
    srcGains.fm4_synth.gain.value = 0.0;
    srcGains.wt_synth.gain.value = 0.0;
    h.synth64.node.connect(srcGains.synth64);
    h.fm4_synth.node.connect(srcGains.fm4_synth);
    h.wt_synth.node.connect(srcGains.wt_synth);
    srcGains.synth64.connect(srcBus);
    srcGains.fm4_synth.connect(srcBus);
    srcGains.wt_synth.connect(srcBus);

    // Optional ZDF Ladder + 31-Tap Tape Sat insert
    const ladderDry = ctx.createGain();
    const ladderWet = ctx.createGain();
    const preTapeBus = ctx.createGain();
    const tapeDry = ctx.createGain();
    const tapeWet = ctx.createGain();
    const preEqBus = ctx.createGain();
    srcBus.connect(ladderDry);
    srcBus.connect(h.zdf_ladder.inputGains[0]);
    h.zdf_ladder.node.connect(ladderWet);
    ladderDry.connect(preTapeBus);
    ladderWet.connect(preTapeBus);
    preTapeBus.connect(tapeDry);
    preTapeBus.connect(h.tape_sat.inputGains[0]);
    h.tape_sat.node.connect(tapeWet);
    tapeDry.connect(preEqBus);
    tapeWet.connect(preEqBus);

    const granDry = ctx.createGain();
    const granWet = ctx.createGain();
    const shimWet = ctx.createGain();

    preEqBus.connect(h.biquad8.inputGains[0]);
    h.biquad8.node.connect(h.chorus.inputGains[0]);
    h.chorus.node.connect(h.pitch_shift.inputGains[0]);

    h.pitch_shift.node.connect(granDry);
    h.pitch_shift.node.connect(h.granular.inputGains[0]);
    h.granular.node.connect(granWet);

    const preHrtfBus = ctx.createGain();
    granDry.connect(preHrtfBus);
    granWet.connect(preHrtfBus);
    preHrtfBus.connect(hrtfDry);
    preHrtfBus.connect(hrtfMonoIn);
    hrtfMonoIn.connect(h.binaural_hrtf.inputGains[0]);
    h.binaural_hrtf.node.connect(hrtfWet);
    hrtfDry.connect(fxSendBus);
    hrtfWet.connect(fxSendBus);

    fxSendBus.connect(dryFx);
    fxSendBus.connect(h.freeverb.inputGains[0]);
    fxSendBus.connect(h.convolver_1s.inputGains[0]);
    fxSendBus.connect(h.shimmer_delay.inputGains[0]);
    dryFx.connect(postFxBus);
    h.freeverb.node.connect(rvbWet);
    rvbWet.connect(postFxBus);
    h.convolver_1s.node.connect(convWet);
    convWet.connect(postFxBus);
    h.shimmer_delay.node.connect(shimWet);
    shimWet.connect(postFxBus);

    postFxBus.connect(mbDry);
    postFxBus.connect(h.multiband_comp3.inputGains[0]);
    h.multiband_comp3.node.connect(mbWet);
    mbDry.connect(master);
    mbWet.connect(master);

    master.connect(analyser);
    analyser.connect(ctx.destination);

    // Voice & Neural DSP Lab Chain (ns_48k, vad_48k, aec_dual, rnn_vad):
    const voiceMicBus = ctx.createGain();
    const voiceOscs = buildSyntheticVoiceSource(ctx);
    state.voiceOscs = voiceOscs;
    voiceOscs.bus.connect(voiceMicBus);

    const echoDelay = ctx.createDelay(0.1);
    echoDelay.delayTime.value = 0.012;
    const echoGain = ctx.createGain();
    echoGain.gain.value = 0.55;
    voiceOscs.farGain.connect(echoDelay);
    echoDelay.connect(echoGain);

    const aecMicMix = ctx.createGain();
    voiceMicBus.connect(aecMicMix);
    echoGain.connect(aecMicMix);

    const capValidSrc = ctx.createConstantSource();
    capValidSrc.offset.value = 1.0;
    capValidSrc.start();

    const aecMerger = ctx.createChannelMerger(3);
    aecMicMix.connect(aecMerger, 0, 0);
    voiceOscs.farGain.connect(aecMerger, 0, 1);
    capValidSrc.connect(aecMerger, 0, 2);
    aecMerger.connect(h.aec_dual.inputGains[0]);

    const aecSplitter = ctx.createChannelSplitter(2);
    h.aec_dual.node.connect(aecSplitter);

    const aecMicAnalyser = ctx.createAnalyser();
    aecMicAnalyser.fftSize = 512;
    aecMicMix.connect(aecMicAnalyser);

    const aecSendAnalyser = ctx.createAnalyser();
    aecSendAnalyser.fftSize = 512;
    aecSplitter.connect(aecSendAnalyser, 1);

    // Route post-AEC send into W8 NS, W8b Neural NS (RNNoise), W7 VAD, and Neural RNN-VAD
    aecSplitter.connect(h.ns_48k.inputGains[0], 1);
    aecSplitter.connect(h.w8b_neural_ns.inputGains[0], 1);
    const nsOutAnalyser = ctx.createAnalyser();
    nsOutAnalyser.fftSize = 512;
    h.ns_48k.node.connect(nsOutAnalyser);

    h.ns_48k.node.connect(h.vad_48k.inputGains[0]);
    const w7VadAnalyser = ctx.createAnalyser();
    w7VadAnalyser.fftSize = 256;
    h.vad_48k.node.connect(w7VadAnalyser);

    h.ns_48k.node.connect(h.rnn_vad.inputGains[0]);
    const rnnVadAnalyser = ctx.createAnalyser();
    rnnVadAnalyser.fftSize = 256;
    h.rnn_vad.node.connect(rnnVadAnalyser);

    // Keep voice analysers pulled by AudioContext graph (silent unless Monitor is enabled)
    const voiceSink = ctx.createGain();
    voiceSink.gain.value = 0.0;
    const voiceMonGain = ctx.createGain();
    voiceMonGain.gain.value = 0.0;
    const neuralNsMon = ctx.createGain();
    neuralNsMon.gain.value = 0.0;
    h.ns_48k.node.connect(voiceMonGain);
    h.w8b_neural_ns.node.connect(neuralNsMon);
    voiceMonGain.connect(ctx.destination);
    neuralNsMon.connect(ctx.destination);
    aecSplitter.connect(voiceSink, 0);
    h.w8b_neural_ns.node.connect(voiceSink);
    w7VadAnalyser.connect(voiceSink);
    rnnVadAnalyser.connect(voiceSink);
    voiceSink.connect(ctx.destination);

    state.nodes = {
      analyser,
      master,
      srcGains,
      ladderDry,
      ladderWet,
      tapeDry,
      tapeWet,
      granDry,
      granWet,
      shimWet,
      hrtfMonoIn,
      hrtfDry,
      hrtfWet,
      fxSendBus,
      dryFx,
      rvbWet,
      convWet,
      postFxBus,
      mbDry,
      mbWet,
      voiceMicBus,
      voiceMonGain,
      neuralNsMon,
      aecMicAnalyser,
      aecSendAnalyser,
      nsOutAnalyser,
      w7VadAnalyser,
      rnnVadAnalyser,
    };

    pushSynthGlobals();
    pushChorusParams();
    pushPitchParams();
    pushHrtfAzimuth();
    pushMultibandParams();
    pushFreeverbParams();
    pushNsParams();
    pushP3FxParams();
    updateSpatialMixGains();
    updateMultibandBypassGains();
    updateVoiceLabGains();
    updateModuleChips();

    $("m-transport").textContent = state.variant === "shared" ? "SharedArrayBuffer" : "MessagePort (unshared)";
    $("m-sr").textContent = `${ctx.sampleRate.toLocaleString()} Hz`;
    $("btn-arp").disabled = false;
    $("btn-mic").disabled = false;
    $("btn-voice-run").disabled = false;
    $("btn-voice-mon").disabled = false;
    if ($("btn-seq")) $("btn-seq").disabled = false;
    btn.textContent = "Engine Live";
    btn.classList.add("active");
    setStatus(`Live: 19/19 wasm32 SIMD128 + 2 Worker Wasm (${state.variant === "shared" ? "SAB" : "MessagePort"})`);

    // Play a short welcoming chord
    [60, 64, 67, 71].forEach((m, i) => {
      setTimeout(() => triggerNote(m, 0.72), i * 70);
      setTimeout(() => triggerNote(m, 0.0), 620 + i * 70);
    });
    startVisualizerLoop();
    startWorkletProbeLoop();
  } catch (err) {
    console.error(err);
    for (const k of Object.keys(state.handles)) {
      const hd = state.handles[k];
      if (hd && typeof hd.retire === "function") {
        try { await hd.retire(); } catch (_) {}
      }
      delete state.handles[k];
    }
    if (state.ctx && typeof state.ctx.close === "function") {
      try { await state.ctx.close(); } catch (_) {}
    }
    state.ctx = null;
    updateModuleChips();
    setStatus(`Error: ${err.message}`);
    btn.disabled = false;
  }
}

function startWorkletProbeLoop() {
  if (state.probeTimer) clearInterval(state.probeTimer);
  state.probeTimer = setInterval(async () => {
    const h = state.handles.synth64;
    if (!h || h.retired) return;
    const p = await h.probe(150);
    if (p) {
      const latMs = state.ctx && Number.isFinite(state.ctx.baseLatency)
        ? ` | ${(state.ctx.baseLatency * 1000).toFixed(1)} ms`
        : "";
      $("m-cpu").textContent = `${p.kernelCalls} q${latMs}`;
    }
  }, 500);
}

function toggleArp() {
  const btn = $("btn-arp");
  if (state.arpTimer) {
    clearInterval(state.arpTimer);
    state.arpTimer = null;
    btn.textContent = "Auto-Arp: OFF";
    btn.classList.remove("active");
    return;
  }
  btn.textContent = "Auto-Arp: ON";
  btn.classList.add("active");
  state.arpTimer = setInterval(() => {
    const midi = ARP_PATTERN[state.arpStep % ARP_PATTERN.length];
    state.arpStep++;
    triggerNote(midi, 0.75);
    setTimeout(() => triggerNote(midi, 0.0), 150);
  }, 190);
}

function startVisualizerLoop() {
  const scope = $("scope");
  const spec = $("spec");
  const sCtx = scope.getContext("2d");
  const fCtx = spec.getContext("2d");
  const timeData = new Float32Array(state.nodes.analyser.fftSize);
  const freqData = new Uint8Array(state.nodes.analyser.frequencyBinCount);
  const micBuf = new Float32Array(512);
  const sendBuf = new Float32Array(512);
  const nsBuf = new Float32Array(512);
  const w7Buf = new Float32Array(256);
  const rnnBuf = new Float32Array(256);

  const draw = () => {
    if (!state.nodes.analyser) return;
    requestAnimationFrame(draw);
    state.nodes.analyser.getFloatTimeDomainData(timeData);
    state.nodes.analyser.getByteFrequencyData(freqData);

    // Oscilloscope
    sCtx.fillStyle = "#070b16";
    sCtx.fillRect(0, 0, scope.width, scope.height);
    sCtx.strokeStyle = "#1d2a49";
    sCtx.beginPath();
    sCtx.moveTo(0, scope.height / 2);
    sCtx.lineTo(scope.width, scope.height / 2);
    sCtx.stroke();
    sCtx.strokeStyle = "#38bdf8";
    sCtx.lineWidth = 2;
    sCtx.beginPath();
    for (let i = 0; i < timeData.length; i++) {
      const x = (i / (timeData.length - 1)) * scope.width;
      const y = (0.5 - timeData[i] * 0.45) * scope.height;
      if (i === 0) sCtx.moveTo(x, y); else sCtx.lineTo(x, y);
    }
    sCtx.stroke();

    // Spectrum
    fCtx.fillStyle = "#070b16";
    fCtx.fillRect(0, 0, spec.width, spec.height);
    const bars = 64;
    const bw = spec.width / bars;
    for (let b = 0; b < bars; b++) {
      const idx = Math.min(freqData.length - 1, Math.floor(Math.pow(b / bars, 1.7) * freqData.length));
      const h = (freqData[idx] / 255) * (spec.height - 8);
      fCtx.fillStyle = b < 20 ? "#38bdf8" : b < 44 ? "#818cf8" : "#34d399";
      fCtx.fillRect(b * bw + 1, spec.height - h, Math.max(1, bw - 2), h);
    }

    // Live Voice DSP Lab meters read directly from the 4 live Wasm32 AudioWorklets
    if (state.nodes.aecMicAnalyser) {
      state.nodes.aecMicAnalyser.getFloatTimeDomainData(micBuf);
      state.nodes.aecSendAnalyser.getFloatTimeDomainData(sendBuf);
      state.nodes.nsOutAnalyser.getFloatTimeDomainData(nsBuf);
      state.nodes.w7VadAnalyser.getFloatTimeDomainData(w7Buf);
      state.nodes.rnnVadAnalyser.getFloatTimeDomainData(rnnBuf);

      const vadOn = $("t-vad").checked;
      const aecOn = $("t-aec").checked;
      const nsOn = $("t-ns").checked;
      const rawRnn = rnnBuf[rnnBuf.length - 1];
      const rawW7 = w7Buf[w7Buf.length - 1];
      const rnnProb = vadOn && Number.isFinite(rawRnn) ? Math.max(0, Math.min(1, rawRnn)) : 0;
      const w7Gate = vadOn && Number.isFinite(rawW7) ? Math.max(0, Math.min(1, rawW7)) : 0;
      const preAec = computeRms(micBuf);
      const postAec = computeRms(sendBuf);
      const postNs = computeRms(nsBuf);
      const erle = aecOn ? computeDbReduction(preAec, postAec) : 0;
      const nsDb = nsOn ? computeDbReduction(postAec, postNs) : 0;

      $("bar-vad").style.width = `${Math.round(rnnProb * 100)}%`;
      $("val-vad").textContent = `${Math.round(rnnProb * 100)}%`;
      $("bar-w7vad").style.width = `${Math.round(w7Gate * 100)}%`;
      $("val-w7vad").textContent = `${Math.round(w7Gate * 100)}%`;
      $("bar-erle").style.width = `${Math.min(100, Math.round((erle / 55) * 100))}%`;
      $("val-erle").textContent = `${erle.toFixed(1)} dB`;
      $("bar-ns").style.width = `${Math.min(100, Math.round((nsDb / 30) * 100))}%`;
      $("val-ns").textContent = `${nsDb.toFixed(1)} dB`;
    }
  };
  requestAnimationFrame(draw);
}

async function init() {
  buildKeyboard();
  buildEqUi();
  const canIsolated = Boolean(globalThis.crossOriginIsolated) && typeof SharedArrayBuffer !== "undefined";
  $("m-transport").textContent = canIsolated ? "SAB Ready" : "MessagePort Ready";
  try {
    state.manifest = await fetchJson("./studio_manifest.json");
    const mods = state.manifest.modules || {};
    if (mods.synth64) $("b-synth").textContent = fmtBytes(mods.synth64.unshared_bytes);
    if (mods.biquad8) $("b-eq").textContent = fmtBytes(mods.biquad8.unshared_bytes);
    if (mods.chorus && mods.pitch_shift) {
      $("b-mod").textContent = `${fmtBytes(mods.chorus.unshared_bytes)} + ${fmtBytes(mods.pitch_shift.unshared_bytes)}`;
    }
    if (mods.binaural_hrtf && mods.multiband_comp3) {
      $("b-spatial").textContent = `${fmtBytes(mods.binaural_hrtf.unshared_bytes)} + ${fmtBytes(mods.multiband_comp3.unshared_bytes)}`;
    }
    if (mods.convolver_1s) {
      $("b-conv").textContent = fmtBytes(mods.convolver_1s.unshared_bytes);
      $("m-conv-sz").textContent = fmtBytes(mods.convolver_1s.unshared_bytes);
    }
    if (mods.rnn_vad) $("b-voice").textContent = `RNN-VAD ${fmtBytes(mods.rnn_vad.unshared_bytes)}`;
    updateModuleChips();
  } catch (err) {
    setStatus(`Manifest load error: ${err.message}`);
  }

  $("btn-start").addEventListener("click", startEngine);
  $("btn-arp").addEventListener("click", toggleArp);
  $("btn-mic").addEventListener("click", toggleMic);
  $("btn-voice-run").addEventListener("click", () => {
    state.voiceTestActive = !state.voiceTestActive;
    $("btn-voice-run").textContent = state.voiceTestActive ? "Voice Test: ON" : "Voice Test: OFF";
    $("btn-voice-run").classList.toggle("active", state.voiceTestActive);
    updateVoiceLabGains();
  });
  $("btn-voice-mon").addEventListener("click", () => {
    state.voiceMonitor = !state.voiceMonitor;
    $("btn-voice-mon").textContent = state.voiceMonitor ? "Monitor: ON" : "Monitor: OFF";
    $("btn-voice-mon").classList.toggle("active", state.voiceMonitor);
    updateVoiceLabGains();
  });

  $("btn-eq-flat").addEventListener("click", () => {
    state.eqGainsDb.fill(0);
    document.querySelectorAll("#eq-sliders input").forEach((el) => { el.value = "0"; });
    document.querySelectorAll("#eq-sliders .eq-band span:first-child").forEach((el) => { el.textContent = "0dB"; });
    pushAllEqBands();
  });
  $("btn-bypass-eq").addEventListener("click", () => {
    state.bypass.eq = !state.bypass.eq;
    $("btn-bypass-eq").textContent = state.bypass.eq ? "Bypassed" : "Active";
    $("btn-bypass-eq").classList.toggle("active", !state.bypass.eq);
    pushAllEqBands();
  });

  $("btn-bypass-chorus").addEventListener("click", () => {
    state.bypass.chorus = !state.bypass.chorus;
    $("btn-bypass-chorus").textContent = state.bypass.chorus ? "Chorus: Bypass" : "Chorus: Active";
    $("btn-bypass-chorus").classList.toggle("active", !state.bypass.chorus);
    pushChorusParams();
  });
  $("btn-bypass-pitch").addEventListener("click", () => {
    state.bypass.pitch = !state.bypass.pitch;
    $("btn-bypass-pitch").textContent = state.bypass.pitch ? "Pitch: Bypass" : "Pitch: Active";
    $("btn-bypass-pitch").classList.toggle("active", !state.bypass.pitch);
    pushPitchParams();
  });
  $("btn-bypass-hrtf").addEventListener("click", () => {
    state.bypass.hrtf = !state.bypass.hrtf;
    $("btn-bypass-hrtf").textContent = state.bypass.hrtf ? "HRTF: Bypass" : "HRTF: Active";
    $("btn-bypass-hrtf").classList.toggle("active", !state.bypass.hrtf);
    updateSpatialMixGains();
  });
  $("btn-bypass-mbcomp").addEventListener("click", () => {
    state.bypass.mbcomp = !state.bypass.mbcomp;
    $("btn-bypass-mbcomp").textContent = state.bypass.mbcomp ? "Comp3: Bypass" : "Comp3: Active";
    $("btn-bypass-mbcomp").classList.toggle("active", !state.bypass.mbcomp);
    updateMultibandBypassGains();
  });

  $("p-master").addEventListener("input", (e) => {
    if (state.nodes.master && state.ctx) {
      state.nodes.master.gain.setTargetAtTime(Number(e.target.value), state.ctx.currentTime, 0.015);
    }
  });
  $("p-cutoff").addEventListener("input", pushSynthGlobals);
  $("p-release").addEventListener("input", pushSynthGlobals);
  $("p-chorus-rate").addEventListener("input", pushChorusParams);
  $("p-chorus-depth").addEventListener("input", pushChorusParams);
  $("p-chorus-mix").addEventListener("input", pushChorusParams);
  $("p-pitch").addEventListener("input", pushPitchParams);
  $("p-az").addEventListener("input", pushHrtfAzimuth);
  $("p-el").addEventListener("input", (e) => {
    const elDeg = Number(e.target.value);
    $("val-el").textContent = String(elDeg);
    swapHrtfElevation(elDeg);
  });
  $("p-mbcomp").addEventListener("input", pushMultibandParams);
  $("p-mbthr").addEventListener("input", pushMultibandParams);
  $("p-rvb-room").addEventListener("input", pushFreeverbParams);
  $("p-rvb-damp").addEventListener("input", pushFreeverbParams);
  $("p-rvb-wet").addEventListener("input", pushFreeverbParams);
  $("p-conv-wet").addEventListener("input", (e) => {
    if (state.nodes.convWet && state.ctx) {
      state.nodes.convWet.gain.setTargetAtTime(
        state.bypass.fx ? 0 : Number(e.target.value),
        state.ctx.currentTime,
        0.015,
      );
    }
  });
  $("btn-bypass-fx").addEventListener("click", () => {
    state.bypass.fx = !state.bypass.fx;
    $("btn-bypass-fx").textContent = state.bypass.fx ? "Bypassed" : "Active";
    $("btn-bypass-fx").classList.toggle("active", !state.bypass.fx);
    pushFreeverbParams();
    if (state.nodes.convWet && state.ctx) {
      state.nodes.convWet.gain.setTargetAtTime(
        state.bypass.fx ? 0 : Number($("p-conv-wet").value),
        state.ctx.currentTime,
        0.015,
      );
    }
  });
  document.querySelectorAll(".ir-btn").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".ir-btn").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      swapConvolverIr(btn.dataset.ir || "hall");
    });
  });
  $("t-ns").addEventListener("change", pushNsParams);
  $("p-ns-level").addEventListener("input", pushNsParams);
  initV3ModularAndWorkerUi();

  // Desktop keyboard shortcuts (A W S E D F T G Y H U J K)
  const keyMap = { a: 60, w: 61, s: 62, e: 63, d: 64, f: 65, t: 66, g: 67, y: 68, h: 69, u: 70, j: 71, k: 72 };
  const held = new Set();
  window.addEventListener("keydown", (e) => {
    const m = keyMap[e.key.toLowerCase()];
    if (m && !held.has(m)) { held.add(m); triggerNote(m, 0.8); }
  });
  window.addEventListener("keyup", (e) => {
    const m = keyMap[e.key.toLowerCase()];
    if (m && held.has(m)) { held.delete(m); triggerNote(m, 0.0); }
  });
}

if (typeof document !== "undefined" && typeof window !== "undefined") {
  init();
}

function pushP3FxParams() {
  if (!state.ctx) return;
  const t = state.ctx.currentTime;
  const n = state.nodes;
  if (n.ladderDry && n.ladderWet) {
    n.ladderDry.gain.setTargetAtTime(state.bypass.ladder ? 1.0 : 0.0, t, 0.015);
    n.ladderWet.gain.setTargetAtTime(state.bypass.ladder ? 0.0 : 1.0, t, 0.015);
  }
  if (n.tapeDry && n.tapeWet) {
    n.tapeDry.gain.setTargetAtTime(state.bypass.tape ? 1.0 : 0.0, t, 0.015);
    n.tapeWet.gain.setTargetAtTime(state.bypass.tape ? 0.0 : 1.0, t, 0.015);
  }
  if (n.granDry && n.granWet) {
    const gm = state.bypass.gran ? 0.0 : Number(($("p-gran-mix") && $("p-gran-mix").value) || 0.35);
    n.granDry.gain.setTargetAtTime(1.0 - gm * 0.5, t, 0.015);
    n.granWet.gain.setTargetAtTime(gm, t, 0.015);
  }
  if (n.shimWet) {
    const sw = state.bypass.shimmer ? 0.0 : Number(($("p-shim-wet") && $("p-shim-wet").value) || 0.30);
    n.shimWet.gain.setTargetAtTime(sw, t, 0.015);
  }
  if (state.handles.zdf_ladder && $("p-zdf-cut") && $("p-zdf-res")) {
    const cut = Number($("p-zdf-cut").value);
    const res = Number($("p-zdf-res").value);
    if ($("val-zdf-cut")) $("val-zdf-cut").textContent = String(cut);
    if ($("val-zdf-res")) $("val-zdf-res").textContent = res.toFixed(2);
    sendParamUpdates(state.handles.zdf_ladder, [{ id: 0, value: cut }, { id: 1, value: res }]);
  }
  if (state.handles.tape_sat && $("p-tape-drv")) {
    const drv = Number($("p-tape-drv").value);
    if ($("val-tape-drv")) $("val-tape-drv").textContent = drv.toFixed(1);
    sendParamUpdates(state.handles.tape_sat, [{ id: 0, value: drv }]);
  }
  if ($("p-gran-mix") && $("val-gran-mix")) {
    $("val-gran-mix").textContent = String(Math.round(Number($("p-gran-mix").value) * 100));
  }
  if ($("p-shim-wet") && $("val-shim-wet")) {
    $("val-shim-wet").textContent = String(Math.round(Number($("p-shim-wet").value) * 100));
  }
  if (state.handles.wt_synth && $("p-wt-morph")) {
    sendParamUpdates(state.handles.wt_synth, [{ id: 16, value: Number($("p-wt-morph").value) }]);
  }
}

function selectRackSource(srcKey) {
  state.activeSource = srcKey;
  document.querySelectorAll(".src-btn").forEach((b) => {
    b.classList.toggle("active", b.dataset.src === srcKey);
  });
  if (state.nodes.srcGains && state.ctx) {
    const t = state.ctx.currentTime;
    for (const k of ["synth64", "fm4_synth", "wt_synth"]) {
      const g = state.nodes.srcGains[k];
      if (g) g.gain.setTargetAtTime(k === srcKey ? 1.0 : 0.0, t, 0.015);
    }
  }
}

function failAllWorkerPending(reason) {
  for (const entry of state.workerPending.values()) {
    entry.reject(new Error(reason));
  }
  state.workerPending.clear();
  if (state.worker) {
    try { state.worker.terminate(); } catch (_) {}
    state.worker = null;
  }
}

function getStudioWorker() {
  if (state.worker) return state.worker;
  const w = new Worker("./studio_worker.mjs", { type: "module" });
  w.onmessage = (ev) => {
    const d = ev.data || {};
    const entry = state.workerPending.get(d.id);
    if (!entry) return;
    state.workerPending.delete(d.id);
    if (d.ok) entry.resolve(d);
    else entry.reject(new Error(d.error || "worker failed"));
  };
  w.onerror = (ev) => {
    failAllWorkerPending((ev && ev.message) || "studio worker error");
  };
  w.onmessageerror = () => {
    failAllWorkerPending("studio worker message deserialization error");
  };
  state.worker = w;
  return w;
}

function callStudioWorker(msg, transfer = []) {
  const id = ++state.workerReqId;
  return new Promise((resolve, reject) => {
    state.workerPending.set(id, { resolve, reject });
    getStudioWorker().postMessage({ ...msg, id }, transfer);
  });
}

function synthDemoPcmI16(seconds = 1.0, sr = 48000) {
  const frames = Math.floor(seconds * sr);
  const pcm = new Int16Array(frames * 2);
  const chord = [261.63, 329.63, 392.0, 493.88];
  for (let i = 0; i < frames; i++) {
    const t = i / sr;
    const env = Math.min(1, t * 25) * Math.exp(-t * 1.4);
    let l = 0;
    let r = 0;
    for (let k = 0; k < chord.length; k++) {
      const ph = 2 * Math.PI * chord[k] * t;
      l += Math.sin(ph) * (k % 2 === 0 ? 0.28 : 0.16);
      r += Math.sin(ph + 0.35) * (k % 2 === 1 ? 0.28 : 0.16);
    }
    pcm[i * 2] = Math.max(-32767, Math.min(32767, Math.round(l * env * 22000)));
    pcm[i * 2 + 1] = Math.max(-32767, Math.min(32767, Math.round(r * env * 22000)));
  }
  return pcm;
}

function initV3ModularAndWorkerUi() {
  const seqEl = $("sequencer");
  if (seqEl) {
    seqEl.textContent = "";
    for (let i = 0; i < 16; i++) {
      const b = document.createElement("button");
      b.type = "button";
      b.className = `seq-step${state.seqSteps[i] ? " on" : ""}`;
      b.textContent = String(i + 1);
      b.dataset.step = String(i);
      b.addEventListener("click", () => {
        state.seqSteps[i] = state.seqSteps[i] ? 0 : 1;
        b.classList.toggle("on", !!state.seqSteps[i]);
      });
      seqEl.appendChild(b);
    }
  }
  document.querySelectorAll(".src-btn").forEach((b) => {
    b.addEventListener("click", () => selectRackSource(b.dataset.src || "synth64"));
  });
  const toggleBtn = (id, key, label) => {
    const el = $(id);
    if (!el) return;
    el.addEventListener("click", () => {
      state.bypass[key] = !state.bypass[key];
      el.textContent = `${label}: ${state.bypass[key] ? "Bypass" : "Active"}`;
      el.classList.toggle("active", !state.bypass[key]);
      pushP3FxParams();
    });
  };
  toggleBtn("btn-bypass-ladder", "ladder", "Ladder");
  toggleBtn("btn-bypass-tape", "tape", "Tape");
  toggleBtn("btn-bypass-gran", "gran", "Gran");
  toggleBtn("btn-bypass-shimmer", "shimmer", "Shimmer");
  ["p-zdf-cut", "p-zdf-res", "p-tape-drv", "p-gran-mix", "p-shim-wet", "p-wt-morph"].forEach((id) => {
    if ($(id)) $(id).addEventListener("input", pushP3FxParams);
  });
  if ($("btn-neural-ns")) {
    $("btn-neural-ns").addEventListener("click", () => {
      state.neuralNsOn = !state.neuralNsOn;
      $("btn-neural-ns").textContent = state.neuralNsOn ? "Neural Denoise: ON" : "Neural Denoise: OFF";
      $("btn-neural-ns").classList.toggle("active", state.neuralNsOn);
      updateVoiceLabGains();
    });
  }
  const runSeqTick = () => {
    const s = state.seqPos % 16;
    state.seqPos = (s + 1) % 16;
    document.querySelectorAll(".seq-step").forEach((el, idx) => el.classList.toggle("now", idx === s));
    if (state.seqSteps[s]) {
      const m = state.seqNotes[s];
      triggerNote(m, 0.72);
      setTimeout(() => triggerNote(m, 0.0), 110);
    }
  };
  if ($("p-bpm") && $("val-bpm")) {
    $("p-bpm").addEventListener("input", () => {
      $("val-bpm").textContent = $("p-bpm").value;
      if (state.seqTimer) {
        clearInterval(state.seqTimer);
        const bpm = Math.max(40, Number($("p-bpm").value) || 118);
        state.seqTimer = setInterval(runSeqTick, Math.round(60000 / bpm / 4));
      }
    });
  }
  if ($("btn-seq")) {
    $("btn-seq").addEventListener("click", () => {
      if (state.seqTimer) {
        clearInterval(state.seqTimer);
        state.seqTimer = null;
        $("btn-seq").textContent = "16-Step Seq: OFF";
        $("btn-seq").classList.remove("active");
        document.querySelectorAll(".seq-step.now").forEach((el) => el.classList.remove("now"));
        return;
      }
      $("btn-seq").textContent = "16-Step Seq: ON";
      $("btn-seq").classList.add("active");
      const bpm = Math.max(40, Number(($("p-bpm") && $("p-bpm").value) || 118));
      state.seqTimer = setInterval(runSeqTick, Math.round(60000 / bpm / 4));
      runSeqTick();
    });
  }
  document.querySelectorAll(".opus-btn").forEach((btn) => {
    btn.addEventListener("click", async () => {
      document.querySelectorAll(".opus-btn").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      const bps = Number(btn.dataset.bps || 64000);
      const st = $("opus-status");
      if (st) st.textContent = `Encoding ${bps / 1000} kbps Opus in Worker...`;
      try {
        const pcm = synthDemoPcmI16(0.6, 48000);
        const res = await callStudioWorker({ cmd: "opus_audition", channels: 2, bitrate: bps, pcmBuffer: pcm.buffer }, [pcm.buffer]);
        if (st) st.textContent = `Opus ${bps / 1000} kbps: ${res.avgPktBytes.toFixed(1)} B/20ms (${res.elapsedMs.toFixed(1)} ms)`;
        if (state.ctx) {
          const dec = new Int16Array(res.outBuffer);
          const nfr = Math.floor(dec.length / 2);
          const ab = state.ctx.createBuffer(2, nfr, 48000);
          const ch0 = ab.getChannelData(0);
          const ch1 = ab.getChannelData(1);
          for (let i = 0; i < nfr; i++) { ch0[i] = dec[i * 2] / 32768; ch1[i] = dec[i * 2 + 1] / 32768; }
          const bs = state.ctx.createBufferSource();
          bs.buffer = ab;
          bs.connect(state.ctx.destination);
          bs.start();
        }
      } catch (err) {
        if (st) st.textContent = `Opus Worker error: ${err.message}`;
      }
    });
  });
  const bindExport = (btnId, fmt) => {
    const el = $(btnId);
    if (!el) return;
    el.addEventListener("click", async () => {
      const st = $("export-status");
      if (st) st.textContent = `Encoding ${fmt.toUpperCase()} in Worker...`;
      try {
        const pcm = synthDemoPcmI16(1.0, 48000);
        const res = await callStudioWorker({ cmd: "export_audio", format: fmt, channels: 2, sampleRate: 48000, level: 5, pcmBuffer: pcm.buffer }, [pcm.buffer]);
        if (st) st.textContent = `${fmt.toUpperCase()} ready: ${(res.bytes / 1024).toFixed(1)} KB (${res.elapsedMs.toFixed(1)} ms)`;
        const blob = new Blob([res.fileBuffer], { type: fmt === "flac" ? "audio/flac" : "audio/wav" });
        const url = URL.createObjectURL(blob);
        const a = document.createElement("a");
        a.href = url;
        a.download = `alien-audio-studio.${fmt}`;
        a.click();
        setTimeout(() => URL.revokeObjectURL(url), 5000);
      } catch (err) {
        if (st) st.textContent = `Export error: ${err.message}`;
      }
    });
  };
  bindExport("btn-export-wav", "wav");
  bindExport("btn-export-flac", "flac");
}

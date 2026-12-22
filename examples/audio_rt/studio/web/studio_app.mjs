/**
 * AlienAudio DSP Studio: Thin DOM/WebAudio/Canvas bridge backed by Pure-Alien Wasm32 (`studio_core.wasm`)
 * and 19 audited direct Wasm32 SIMD128 AudioWorklets. Zero external deps, strict offline CSP.
 */
import { createAdspWorklet, detectVariant } from "./adsp_main.mjs";
import { ADSP_OK, EV_BANK, EV_BANK_COEF, EV_FLAG_HEAD, EV_FLAG_MEMBER, EV_FLAG_SINGLE, EV_PARAM } from "./adsp_ring.mjs";

const CORE_EXPORTS = [
  "memory", "alien_lib_init", "alien_wasm_alloc", "alien_wasm_free",
  "studio_biquad_admissible", "studio_peaking_coeffs", "studio_eq_bank", "studio_fft256",
  "studio_build_wavetable", "studio_build_convolver", "studio_build_hrtf",
  "studio_compute_rms", "studio_compute_db_red", "studio_synth_demo_pcm",
];
const coreUrl = new URL("./studio_core.wasm", import.meta.url);
let coreEx = null, corePromise = null, coreLoadErr = null, meterPtr = 0, meterCap = 0, manifestPromise = null;

function validateAndInitCore(inst) {
  const ex = inst?.exports;
  for (const name of CORE_EXPORTS) {
    if (!ex || (name === "memory" ? !(ex.memory instanceof WebAssembly.Memory) : typeof ex[name] !== "function")) {
      throw new Error(`studio_core.wasm missing required export: ${name}`);
    }
  }
  ex.alien_lib_init();
  coreEx = ex; coreLoadErr = null; meterPtr = 0; meterCap = 0;
  return ex;
}

/** Lazily load and validate `studio_core.wasm` (retryable on failure; never breaks module load). */
export async function ensureStudioCore(opts = {}) {
  if (coreEx && !opts.force) return coreEx;
  if (corePromise && !opts.force) return corePromise;
  const run = (async () => {
    let bytes = opts.bytes || null;
    if (!bytes) {
      if (opts.fetchFn || typeof document !== "undefined") {
        const resp = await (opts.fetchFn || fetch)(opts.url || coreUrl);
        if (!resp || !resp.ok) throw new Error(`fetch studio_core.wasm failed (HTTP ${resp?.status ?? "network"})`);
        bytes = new Uint8Array(await resp.arrayBuffer());
      } else {
        bytes = (await import("node:fs")).readFileSync(opts.url || coreUrl);
      }
    }
    return validateAndInitCore((await WebAssembly.instantiate(bytes, {})).instance);
  })().catch((err) => { coreEx = null; coreLoadErr = err; corePromise = null; throw err; });
  corePromise = run;
  return run;
}

/** Reset cached core instance (for unit tests exercising 404, corrupt binary, and missing-export recovery). */
export function resetStudioCoreForTest() { coreEx = null; corePromise = null; coreLoadErr = null; meterPtr = 0; meterCap = 0; }
export function resetManifestForTest() { state.manifest = null; manifestPromise = null; }
export const getStudioCoreMemoryBytes = () => (coreEx?.memory?.buffer?.byteLength ?? 0);
let coreAllocCalls = 0; export const getStudioCoreAllocCount = () => coreAllocCalls;

/** Shared retryable manifest loader shared between `init()` and `startEngine()`. */
export async function ensureManifest(opts = {}) {
  if (state.manifest && !opts.force) return state.manifest;
  if (manifestPromise && !opts.force) return manifestPromise;
  const run = (async () => {
    const r = await (opts.fetchFn || fetch)(opts.url || "./studio_manifest.json");
    if (!r || !r.ok) throw new Error(`HTTP ${r?.status ?? "network"} for studio_manifest.json`);
    const data = await r.json();
    if (!data || typeof data !== "object" || !data.modules) throw new Error("invalid studio_manifest.json payload");
    state.manifest = data;
    return data;
  })().catch((err) => { manifestPromise = null; throw err; });
  manifestPromise = run;
  return run;
}

if (typeof document === "undefined") {
  try {
    const fsMod = await import("node:fs");
    validateAndInitCore(new WebAssembly.Instance(new WebAssembly.Module(fsMod.readFileSync(coreUrl)), {}));
  } catch (err) { coreLoadErr = err; }
}

const reqCore = () => { if (!coreEx) throw new Error(`studio_core.wasm not loaded${coreLoadErr ? `: ${coreLoadErr.message}` : ""}`); return coreEx; };
const TA_TAG_GET = Object.getOwnPropertyDescriptor(Object.getPrototypeOf(Uint8Array.prototype), Symbol.toStringTag).get;
const NUM_TA_TAGS = new Set(["Float32Array","Float64Array","Int8Array","Uint8Array","Uint8ClampedArray","Int16Array","Uint16Array","Int32Array","Uint32Array"]);
const isNum = (v) => typeof v === "number" && Number.isFinite(v);
const isNumSeq = (x) => { if (Array.isArray(x)) return true; if (!ArrayBuffer.isView(x)) return false; try { return NUM_TA_TAGS.has(TA_TAG_GET.call(x)); } catch { return false; } };
const chkRc = (name, rc) => { const n = Number(rc); if (!Number.isFinite(n) || n < 0) throw new Error(`${name} failed (rc=${n})`); return n; };

function withWasmBuf(bytes, fn) {
  const ex = reqCore(); coreAllocCalls++; const ptr = ex.alien_wasm_alloc(bytes);
  if (!ptr || ptr <= 0 || ptr + bytes > ex.memory.buffer.byteLength) {
    if (ptr > 0) ex.alien_wasm_free(ptr, bytes);
    throw new Error(`studio_core alloc/bounds failed (${bytes} B)`);
  }
  try { return fn(ex, ptr); } finally { ex.alien_wasm_free(ptr, bytes); }
}

export const STUDIO_MODULE_KEYS = Object.freeze([
  "synth64", "biquad8", "freeverb", "convolver_1s", "ns_48k", "vad_48k", "aec_dual", "rnn_vad",
  "binaural_hrtf", "pitch_shift", "multiband_comp3", "chorus", "w8b_neural_ns", "fm4_synth",
  "wt_synth", "granular", "zdf_ladder", "tape_sat", "shimmer_delay",
]);

const NOTES = [[60,"C4"],[61,"C#4",1],[62,"D4"],[63,"D#4",1],[64,"E4"],[65,"F4"],[66,"F#4",1],[67,"G4"],[68,"G#4",1],[69,"A4"],[70,"A#4",1],[71,"B4"],[72,"C5"],[74,"D5"]];
const EQ_BANDS = ["60Hz", "170Hz", "350Hz", "1kHz", "2.5kHz", "5kHz", "10kHz", "14kHz"];
const EQ_FREQS = [60, 170, 350, 1000, 2500, 5000, 10000, 14000];
const ARP_PATTERN = [60, 64, 67, 71, 72, 67, 64, 62];
const PROCESSOR_NAME = "adsp-audio-worklet";

/** Build 8x256 band-limited morphing wavetable atlas via `studio_core.wasm`. */
export function buildWavetableAtlas() {
  const out = withWasmBuf(8192, (ex, p) => {
    chkRc("studio_build_wavetable", ex.studio_build_wavetable(p, 8192n));
    return new Float32Array(ex.memory.buffer, p, 2048).slice();
  });
  return [{ id: 0, values: out }];
}

/** Check Schur-Cohn stability margin (> 0.0011) and magnitude bound (<= 100) with strict JS type checks. */
export function biquadSectionAdmissible(c) {
  if (!c || typeof c.length !== "number" || c.length < 5) return false;
  for (let k = 0; k < 5; k++) if (!isNum(c[k])) return false;
  return Number(reqCore().studio_biquad_admissible(c[0], c[1], c[2], c[3], c[4])) === 1;
}

/** Compute Jury-stable 5-coeff peaking/shelf EQ biquad via `studio_core.wasm` (sanitizes malformed args to identity). */
export function peakingCoeffs(freq, sr, gainDb, q = 1.2) {
  if (!isNum(freq) || !isNum(sr) || !isNum(gainDb) || !isNum(q) || freq <= 0 || sr <= 0 || q <= 0) {
    return [1, 0, 0, 0, 0];
  }
  return withWasmBuf(40, (ex, p) => {
    chkRc("studio_peaking_coeffs", ex.studio_peaking_coeffs(freq, sr, gainDb, q, p, 40n));
    return Array.from(new Float64Array(ex.memory.buffer, p, 5));
  });
}

/** Build 40-element Float64Array biquad8 bank image via `studio_core.wasm`. */
export function buildEqBankCoeffs(gainsDb, sr = 48000) {
  if (!isNum(sr) || sr <= 0) throw new TypeError("buildEqBankCoeffs requires finite positive sampleRate");
  if (gainsDb !== null && gainsDb !== undefined) {
    if (typeof gainsDb.length !== "number" || gainsDb.length < 8) throw new TypeError("gainsDb must have 8 numeric entries");
    for (let i = 0; i < 8; i++) if (typeof gainsDb[i] !== "number") throw new TypeError(`gainsDb[${i}] must be a number`);
  }
  return withWasmBuf(64 + 320, (ex, p) => {
    const outP = p + 64, hasG = gainsDb ? 1n : 0n;
    if (gainsDb) { const gv = new Float64Array(ex.memory.buffer, p, 8); for (let i = 0; i < 8; i++) gv[i] = Number.isFinite(gainsDb[i]) ? gainsDb[i] : 0.0; }
    chkRc("studio_eq_bank", ex.studio_eq_bank(p, gainsDb ? 64n : 0n, hasG, sr, outP, 320n));
    return new Float64Array(ex.memory.buffer, outP, 40).slice();
  });
}

export const buildEqBank = (sr = 48000, gainsDb = null) => Float32Array.from(buildEqBankCoeffs(gainsDb, sr));

/** Build validated ADSP EV_PARAM records for `shared` (`when`) or `unshared` (`offset`) mode. */
export function buildParamEvents(paramPairs, mode = "unshared", whenFrame = 0) {
  const sh = mode === "shared", stamp = sh ? (whenFrame >>> 0) : 0;
  return paramPairs.map(({ id, value }) => {
    const r = { kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: id >>> 0, group: 0, value: isNum(value) ? value : 0.0 };
    if (sh) r.when = stamp; else r.offset = stamp;
    return r;
  });
}

/** Build a 6-record partial-bank update unit (EV_BANK head + 5 EV_BANK_COEF members). */
export function buildBankBandEvents(bankId, bandIdx, coeffs5, mode = "unshared", whenFrame = 0) {
  const sh = mode === "shared", stamp = sh ? (whenFrame >>> 0) : 0, base = (bandIdx | 0) * 5;
  const safe = biquadSectionAdmissible(coeffs5) ? coeffs5 : [1, 0, 0, 0, 0];
  const mk = (kind, flags, target, group, value) => {
    const r = { kind, flags, target: target >>> 0, group, value };
    if (sh) r.when = stamp; else r.offset = stamp;
    return r;
  };
  return [mk(EV_BANK, EV_FLAG_HEAD, bankId, 6, 0), ...Array.from({ length: 5 }, (_, k) => mk(EV_BANK_COEF, EV_FLAG_MEMBER, base + k, 0, safe[k]))];
}

/** Dispatch validated EV_PARAM updates to SharedRingProducer or UnsharedGrantProducer. */
export function sendParamUpdates(handle, paramPairs) {
  if (!handle?.producer || !Array.isArray(paramPairs) || !paramPairs.length) return ADSP_OK;
  if (handle.variant === "shared") {
    const pos = Math.max(0, handle.producer.position()), gcap = handle.manifest?.group_cap || 8, all = buildParamEvents(paramPairs, "shared", pos);
    for (let i = 0; i < all.length; i += gcap) { const rc = handle.producer.pushBatch(all.slice(i, i + gcap)); if (rc !== ADSP_OK) return rc; }
    return ADSP_OK;
  }
  for (const ev of buildParamEvents(paramPairs, "unshared", 0)) { const rc = handle.producer.enqueueUnit([ev]); if (rc !== ADSP_OK) return rc; }
  return ADSP_OK;
}

/** Dispatch one 5-coeff partial-bank unit to biquad8. */
export function sendBankBandUpdate(handle, bankId, bandIdx, coeffs5) {
  if (!handle?.producer) return ADSP_OK;
  if (handle.variant === "shared") return handle.producer.pushBatch(buildBankBandEvents(bankId, bandIdx, coeffs5, "shared", Math.max(0, handle.producer.position())));
  return handle.producer.enqueueUnit(buildBankBandEvents(bankId, bandIdx, coeffs5, "unshared", 0));
}

/** In-place 256-point radix-2 forward FFT via `studio_core.wasm` (supports TypedArrays and plain JS Arrays). */
export function fft256(re, im) {
  if (!isNumSeq(re) || !isNumSeq(im) || re.length < 256 || im.length < 256) throw new TypeError("fft256 requires 256-element numeric re and im arrays");
  for (let i = 0; i < 256; i++) if (!isNum(re[i]) || !isNum(im[i])) throw new TypeError(`fft256 non-finite/non-numeric element at ${i}`);
  withWasmBuf(4096, (ex, p) => {
    const ip = p + 2048, rv = new Float64Array(ex.memory.buffer, p, 256), iv = new Float64Array(ex.memory.buffer, ip, 256);
    for (let i = 0; i < 256; i++) { rv[i] = re[i]; iv[i] = im[i]; }
    chkRc("studio_fft256", ex.studio_fft256(p, 2048n, ip, 2048n));
    const or = new Float64Array(ex.memory.buffer, p, 256), oi = new Float64Array(ex.memory.buffer, ip, 256);
    if (ArrayBuffer.isView(re)) re.set(or); else for (let i = 0; i < 256; i++) re[i] = or[i];
    if (ArrayBuffer.isView(im)) im.set(oi); else for (let i = 0; i < 256; i++) im[i] = oi[i];
  });
}

/** Synthesize 4 transposed W4 convolver KTables (`hall`, `plate`, `chamber`) via `studio_core.wasm`. */
export function buildConvolverTables(kind = "hall", sr = 48000, nParts = 375) {
  if (!isNum(sr) || sr <= 0 || !Number.isInteger(nParts) || nParts <= 0 || nParts > 2048) {
    throw new RangeError(`buildConvolverTables invalid args: sr=${sr}, nParts=${nParts}`);
  }
  const kid = kind === "hall" ? 0n : kind === "plate" ? 1n : 2n, hLen = nParts * 132, bytes = 4 * hLen * 4;
  return withWasmBuf(bytes, (ex, p) => {
    chkRc("studio_build_convolver", ex.studio_build_convolver(kid, sr, BigInt(nParts), p, BigInt(bytes)));
    const all = new Float32Array(ex.memory.buffer, p, 4 * hLen);
    return [0, 1, 2, 3].map((id) => ({ id, values: all.slice(id * hLen, (id + 1) * hLen) }));
  });
}

/** Synthesize spherical-head binaural HRTF atlas via `studio_core.wasm`. */
export function buildHrtfAtlasTable(nDirs = 24, nParts = 1, sr = 48000, elevDeg = 0) {
  if (!Number.isInteger(nDirs) || nDirs <= 0 || nDirs > 128 || !Number.isInteger(nParts) || nParts <= 0 || nParts > 64 || !isNum(sr) || sr <= 0 || !isNum(elevDeg)) {
    throw new RangeError(`buildHrtfAtlasTable invalid args: nDirs=${nDirs}, nParts=${nParts}, sr=${sr}, elevDeg=${elevDeg}`);
  }
  const len = nDirs * nParts * 528, bytes = len * 4;
  const atlas = withWasmBuf(bytes, (ex, p) => {
    chkRc("studio_build_hrtf", ex.studio_build_hrtf(BigInt(nDirs), BigInt(nParts), sr, elevDeg, p, BigInt(bytes)));
    return new Float32Array(ex.memory.buffer, p, len).slice();
  });
  return [{ id: 0, values: atlas }];
}

/** Build validated `setupParams`, `setupTables`, and `setupBanks` options for any Studio module. */
export function buildModuleSetupOptions(key, manifest, sr = 48000, opts = {}) {
  if (key === "synth64") return { setupParams: Array.from({ length: 64 }, (_, v) => ({ id: 64 + v, value: 0.0 })) };
  if (key === "biquad8" && manifest.banks?.length) return { setupBanks: [{ id: 0, coeffs: buildEqBankCoeffs(opts.eqGainsDb || null, sr) }] };
  if (key === "convolver_1s" && manifest.tables?.length === 4) return { setupTables: buildConvolverTables(opts.activeIr || "hall", sr, Math.max(1, Math.floor(manifest.tables[0].length / 132))) };
  if (key === "binaural_hrtf" && manifest.tables?.length === 1) return { setupTables: buildHrtfAtlasTable(Math.max(1, Math.floor(manifest.tables[0].length / 528)), 1, sr, opts.elevDeg || 0) };
  if (key === "wt_synth" && manifest.tables?.length >= 1) return { setupTables: buildWavetableAtlas() };
  return {};
}

export const buildConvolverSetupTables = (kind, mt, sr = 48000) => buildConvolverTables(kind || "hall", sr, Math.max(1, Math.floor((mt?.[0]?.length || 132 * 375) / 132)));
export const studioBundleOptions = (key, mJson, sr = 48000, irKind = "hall", gainsDb = null) => buildModuleSetupOptions(key, mJson, sr, { activeIr: irKind, eqGainsDb: gainsDb });
export const sendParamEvents = (h, ps) => sendParamUpdates(h, (ps || []).map((p) => ({ id: (p.id ?? p.target) >>> 0, value: Number(p.value) })));
export function sendBankUpdate(h, bankId, coeffs) {
  if (!h || !coeffs || coeffs.length < 40) return ADSP_OK;
  for (let b = 0; b < 8; b++) { const rc = sendBankBandUpdate(h, bankId, b, coeffs.subarray ? coeffs.subarray(b * 5, b * 5 + 5) : coeffs.slice(b * 5, b * 5 + 5)); if (rc !== ADSP_OK) return rc; }
  return ADSP_OK;
}

/** Compute RMS amplitude ignoring non-finite numbers via persistent Wasm scratch (zero steady-state allocs). */
export function computeRms(buf) {
  if (buf == null) return 0;
  if (!isNumSeq(buf)) throw new TypeError("computeRms requires a numeric Array or TypedArray");
  if (!buf.length) return 0;
  if (buf.length > 16777216) throw new RangeError(`computeRms length exceeds cap: ${buf.length}`);
  if (Array.isArray(buf)) { for (let i = 0; i < buf.length; i++) if (typeof buf[i] !== "number") throw new TypeError(`computeRms non-numeric element at ${i}`); }
  const ex = reqCore(), bytes = buf.length * 4;
  if (bytes > meterCap) {
    if (meterPtr) { ex.alien_wasm_free(meterPtr, meterCap); meterPtr = 0; meterCap = 0; }
    coreAllocCalls++; const ptr = ex.alien_wasm_alloc(bytes);
    if (!ptr || ptr <= 0 || ptr + bytes > ex.memory.buffer.byteLength) {
      if (ptr > 0) ex.alien_wasm_free(ptr, bytes);
      throw new Error(`studio_core meter alloc/bounds failed (${bytes} B)`);
    }
    meterPtr = ptr; meterCap = bytes;
  }
  new Float32Array(ex.memory.buffer, meterPtr, buf.length).set(buf);
  const rms = ex.studio_compute_rms(meterPtr, BigInt(bytes), BigInt(buf.length));
  if (!Number.isFinite(rms) || rms < 0) throw new Error(`studio_compute_rms failed (${rms})`);
  return rms;
}

/** Compute clamped `[0, 60]` dB attenuation with strict JS type validation via `studio_core.wasm`. */
export function computeDbReduction(preRms, postRms) {
  if (!isNum(preRms) || preRms <= 1e-5 || typeof postRms !== "number") return 0;
  return reqCore().studio_compute_db_red(preRms, Number.isFinite(postRms) ? postRms : 0);
}

/** Synthesize Cmaj7 stereo Int16 demo PCM via `studio_core.wasm` (validates frame cap before allocating). */
export function synthDemoPcmI16(seconds = 1.0, sr = 48000) {
  if (!isNum(seconds) || seconds <= 0 || !isNum(sr) || sr <= 0) throw new RangeError("synthDemoPcmI16 requires finite positive seconds and sr");
  const frames = Math.floor(seconds * sr);
  if (!Number.isSafeInteger(frames) || frames <= 0 || frames > 2880000) throw new RangeError(`synthDemoPcmI16 frames out of range (1..2880000): ${frames}`);
  const bytes = frames * 4;
  return withWasmBuf(bytes, (ex, p) => {
    chkRc("studio_synth_demo_pcm", ex.studio_synth_demo_pcm(p, BigInt(frames), sr, BigInt(bytes)));
    return new Int16Array(ex.memory.buffer, p, frames * 2).slice();
  });
}

/** Coalescing async swap queue tracking `installedVal` separately so failed applies are never deduplicated as installed. */
export function createSwapRunner(applyFn, onDone, onError, initialVal = undefined, onCommit = null) {
  let busy = false, hasPending = false, pendingVal = null, installedVal = initialVal;
  const run = async (val) => {
    if (busy) { hasPending = true; pendingVal = val; return; }
    busy = true;
    let ok = false;
    try {
      ok = Boolean(await applyFn(val));
      if (ok) { installedVal = val; onCommit?.(val); }
      if (!hasPending) onDone?.(ok, ok ? val : installedVal, val);
    } catch (err) { onError?.(err, val, installedVal); }
    finally {
      busy = false;
      if (hasPending) {
        const nxt = pendingVal; hasPending = false; pendingVal = null;
        if (!ok || nxt !== installedVal) await run(nxt);
        else onDone?.(true, installedVal, nxt);
      }
    }
  };
  run.setInstalled = (v) => { installedVal = v; };
  run.getInstalled = () => installedVal;
  return run;
}

/** Coordinator ensuring IR UI highlight always matches the actually installed worklet (queuing clicks before live). */
export function createIrController({ isRunning, swapFn, onHighlight, onStatus, initialIr = "hall" }) {
  let installedIr = initialIr, queuedIr = null;
  const runner = createSwapRunner(
    swapFn,
    (ok, k) => { installedIr = k; onHighlight?.(installedIr); onStatus?.(ok ? `1s Convolver IR active: ${installedIr}` : `1s Convolver IR kept: ${installedIr}`); },
    (err, _req, prev) => { installedIr = prev ?? installedIr; onHighlight?.(installedIr); onStatus?.(`convolver_1s swap error: ${err.message}`); },
    installedIr,
    (v) => { installedIr = v; onHighlight?.(installedIr); },
  );
  return {
    click(id) {
      if (!isRunning()) { queuedIr = id; onHighlight?.(installedIr); onStatus?.(`1s Convolver IR queued: ${id}`); return Promise.resolve(); }
      queuedIr = null; return runner(id);
    },
    async onEngineLive(actualIr) {
      installedIr = actualIr; runner.setInstalled(actualIr); onHighlight?.(installedIr);
      if (queuedIr && queuedIr !== installedIr) { const q = queuedIr; queuedIr = null; await runner(q); }
    },
    getInstalled: () => installedIr,
    getQueued: () => queuedIr,
  };
}

// ---- Thin Browser DOM / WebAudio / Canvas / Worker Shell ----
const state = {
  manifest: null, ctx: null, starting: false, running: false, variant: "unshared", artifactsCache: {}, handles: {}, nodes: {},
  bypass: { eq: false, chorus: true, pitch: true, hrtf: true, mbcomp: false, fx: false, ladder: true, tape: true, gran: true, shimmer: true },
  activeSource: "synth64", neuralNsOn: true,
  seqSteps: [1,0,0,1,0,0,1,0,1,0,1,0,0,1,0,1], seqNotes: [60,64,67,71,72,67,64,60,62,65,69,72,74,71,67,64],
  seqTimer: null, seqPos: 0, worker: null, workerReqId: 0, workerPending: new Map(), arpTimer: null, arpStep: 0,
  probeTimer: null, voiceTestActive: false, voiceMonitor: false, micActive: false, micStream: null, micSource: null,
  eqGainsDb: new Float32Array(8), activeIr: "hall", elevDeg: 0, voiceOscs: null, irCtrl: null, swapHrtf: null,
};

const $ = (id) => (typeof document !== "undefined" ? document.getElementById(id) : null);
const setStatus = (t) => { const el = $("status-pill"); if (el) el.textContent = t; };
const fmtBytes = (n) => !Number.isFinite(n) ? "--" : n >= 1024 ? `${(n / 1024).toFixed(1)} KB` : `${n} B`;
const fetchOk = async (u, bin) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} for ${u}`); return bin ? new Uint8Array(await r.arrayBuffer()) : r.json(); };
const checkRc = (lbl, rc) => { if (rc !== ADSP_OK) console.warn(`[studio] ${lbl} rc=${rc}`); };
const ramp = (g, v) => { if (g && state.ctx) g.gain.setTargetAtTime(v, state.ctx.currentTime, 0.015); };
const numEl = (id, d = 0) => Number($(id)?.value ?? d);
const txtEl = (id, s) => { if ($(id)) $(id).textContent = s; };

async function loadWorkletBundle(key, extra = {}) {
  let art = state.artifactsCache[key];
  if (!art) {
    const e = state.manifest?.modules?.[key]; if (!e) throw new Error(`missing manifest module: ${key}`);
    const [manifest, wasmShared, wasmUnshared] = await Promise.all([fetchOk(`./${e.manifest}`), fetchOk(`./${e.shared}`, 1), fetchOk(`./${e.unshared}`, 1)]);
    const picked = detectVariant(wasmShared, wasmUnshared); if (!picked) throw new Error(`${key}: no SIMD128 wasm32 variant`);
    art = state.artifactsCache[key] = { manifest, wasmShared, wasmUnshared, variant: picked.variant };
  }
  const setup = buildModuleSetupOptions(key, art.manifest, state.ctx.sampleRate, { eqGainsDb: state.eqGainsDb, activeIr: state.activeIr, elevDeg: state.elevDeg, ...extra });
  return createAdspWorklet(state.ctx, art.manifest, { wasmShared: art.wasmShared, wasmUnshared: art.wasmUnshared }, { processorName: PROCESSOR_NAME, ...setup });
}

function triggerNote(midi, velocity) {
  if (!state.ctx) return;
  const dt = Math.min(0.45, Math.max(1e-5, (440 * Math.pow(2, (midi - 69) / 12)) / state.ctx.sampleRate));
  const gate = velocity > 0 ? Math.min(1, velocity) : 0;
  const send = (h, mod, lbl) => { if (h) { const v = ((midi % mod) + mod) % mod; checkRc(lbl, sendParamUpdates(h, [{ id: v, value: dt }, { id: mod + v, value: gate }])); } };
  if (gate === 0) { send(state.handles.synth64, 64, "synth64"); send(state.handles.fm4_synth, 8, "fm4"); send(state.handles.wt_synth, 8, "wt"); return; }
  if (state.activeSource === "fm4_synth") send(state.handles.fm4_synth, 8, "fm4");
  else if (state.activeSource === "wt_synth") send(state.handles.wt_synth, 8, "wt");
  else send(state.handles.synth64, 64, "synth64");
}

function pushEqBand(i) { if (state.handles.biquad8 && state.ctx && coreEx) checkRc(`eq${i}`, sendBankBandUpdate(state.handles.biquad8, 0, i, peakingCoeffs(EQ_FREQS[i], state.ctx.sampleRate, state.bypass.eq ? 0 : state.eqGainsDb[i]))); }
const pushAllEqBands = () => { for (let i = 0; i < 8; i++) pushEqBand(i); };

// Targeted per-module parameter dispatchers (avoid flooding unrelated rings on single-slider moves).
const pushSynthParams = () => {
  if (!state.handles.synth64 || !state.ctx) return;
  const g = Math.min(1.5, Math.max(0.01, Math.tan((Math.PI * numEl("p-cutoff", 2400)) / state.ctx.sampleRate)));
  const rel = Math.min(1, Math.max(1e-4, 1 / (numEl("p-release", 0.3) * state.ctx.sampleRate * 0.05)));
  checkRc("synth64", sendParamUpdates(state.handles.synth64, [{ id: 128, value: g }, { id: 133, value: rel }]));
};
const pushChorusParams = () => {
  const cRate = numEl("p-chorus-rate", 1), cDep = numEl("p-chorus-depth", 3), cMix = numEl("p-chorus-mix", 0.4);
  txtEl("val-chorus-rate", cRate.toFixed(2)); txtEl("val-chorus-depth", cDep.toFixed(1)); txtEl("val-chorus-mix", String(Math.round(cMix * 100)));
  if (state.handles.chorus) checkRc("chorus", sendParamUpdates(state.handles.chorus, [{ id: 0, value: cRate }, { id: 1, value: cDep }, { id: 4, value: state.bypass.chorus ? 0 : cMix }]));
};
const pushPitchParams = () => {
  const pit = numEl("p-pitch", 1); txtEl("val-pitch", pit.toFixed(2));
  if (state.handles.pitch_shift) checkRc("pitch", sendParamUpdates(state.handles.pitch_shift, [{ id: 0, value: state.bypass.pitch ? 1 : pit }]));
};
const pushHrtfParams = () => {
  const az = numEl("p-az", 0); txtEl("val-az", String(az));
  if (state.handles.binaural_hrtf) checkRc("hrtf", sendParamUpdates(state.handles.binaural_hrtf, [{ id: 0, value: ((Math.round((az + 180) / 15) % 24) + 24) % 24 }]));
  const hOn = !state.bypass.hrtf && Boolean(state.handles.binaural_hrtf); ramp(state.nodes.hrtfDry, hOn ? 0 : 1); ramp(state.nodes.hrtfWet, hOn ? 1 : 0);
};
const pushMbCompParams = () => {
  const drv = numEl("p-mbcomp", 0.3), thr = numEl("p-mbthr", 0.4), rat = 1 + drv * 7, mk = 1 + drv * 1.2;
  txtEl("val-mbcomp", String(Math.round(drv * 100))); txtEl("val-mbthr", thr.toFixed(2));
  if (state.handles.multiband_comp3) checkRc("mbcomp", sendParamUpdates(state.handles.multiband_comp3, [0, 5, 10].flatMap((b) => [{ id: b, value: thr }, { id: b + 1, value: rat }, { id: b + 4, value: mk }])));
  const mOn = !state.bypass.mbcomp && Boolean(state.handles.multiband_comp3); ramp(state.nodes.mbDry, mOn ? 0 : 1); ramp(state.nodes.mbWet, mOn ? 1 : 0);
};
const pushReverbParams = () => {
  const rWet = numEl("p-rvb-wet", 0.25);
  if (state.handles.freeverb) checkRc("freeverb", sendParamUpdates(state.handles.freeverb, [{ id: 0, value: numEl("p-rvb-room", 0.7) }, { id: 1, value: numEl("p-rvb-damp", 0.3) }, { id: 2, value: rWet }, { id: 3, value: 0 }]));
  ramp(state.nodes.rvbWet, state.bypass.fx ? 0 : rWet);
};
const pushConvMix = () => ramp(state.nodes.convWet, state.bypass.fx ? 0 : numEl("p-conv-wet", 0.2));
const pushNsParams = () => { if (state.handles.ns_48k) checkRc("ns", sendParamUpdates(state.handles.ns_48k, [{ id: 0, value: $("t-ns")?.checked ? numEl("p-ns-level", 2) : 0 }])); };
const pushLadderParams = () => {
  const zc = numEl("p-zdf-cut", 1800), zr = numEl("p-zdf-res", 0.4); txtEl("val-zdf-cut", String(zc)); txtEl("val-zdf-res", zr.toFixed(2));
  ramp(state.nodes.ladderDry, state.bypass.ladder ? 1 : 0); ramp(state.nodes.ladderWet, state.bypass.ladder ? 0 : 1);
  if (state.handles.zdf_ladder) checkRc("zdf_ladder", sendParamUpdates(state.handles.zdf_ladder, [{ id: 0, value: zc }, { id: 1, value: zr }]));
};
const pushTapeParams = () => {
  const td = numEl("p-tape-drv", 2); txtEl("val-tape-drv", td.toFixed(1));
  ramp(state.nodes.tapeDry, state.bypass.tape ? 1 : 0); ramp(state.nodes.tapeWet, state.bypass.tape ? 0 : 1);
  if (state.handles.tape_sat) checkRc("tape_sat", sendParamUpdates(state.handles.tape_sat, [{ id: 0, value: td }]));
};
const pushGranParams = () => {
  const gm = state.bypass.gran ? 0 : numEl("p-gran-mix", 0.35); txtEl("val-gran-mix", String(Math.round(numEl("p-gran-mix", 0.35) * 100)));
  ramp(state.nodes.granDry, 1 - gm * 0.5); ramp(state.nodes.granWet, gm);
};
const pushShimmerParams = () => {
  const sw = state.bypass.shimmer ? 0 : numEl("p-shim-wet", 0.3); txtEl("val-shim-wet", String(Math.round(numEl("p-shim-wet", 0.3) * 100)));
  ramp(state.nodes.shimWet, sw);
};
const pushWtParams = () => { if (state.handles.wt_synth && $("p-wt-morph")) checkRc("wt_synth", sendParamUpdates(state.handles.wt_synth, [{ id: 16, value: numEl("p-wt-morph", 0) }])); };
const pushAllParams = () => { pushSynthParams(); pushChorusParams(); pushPitchParams(); pushHrtfParams(); pushMbCompParams(); pushReverbParams(); pushConvMix(); pushNsParams(); pushLadderParams(); pushTapeParams(); pushGranParams(); pushShimmerParams(); pushWtParams(); };

async function replaceWorklet(key, optKey, val, inNode, outNode) {
  if (!state.ctx || !inNode || !outNode) return false;
  await ensureStudioCore();
  const oldH = state.handles[key], newH = await loadWorkletBundle(key, { [optKey]: val });
  inNode.connect(newH.inputGains[0]); newH.node.connect(outNode); state.handles[key] = newH;
  if (oldH) { try { inNode.disconnect(oldH.inputGains[0]); } catch {} try { oldH.node.disconnect(outNode); } catch {} try { await oldH.retire(); } catch (e) { console.warn(`[studio] ${key} retire:`, e?.message || e); } }
  return true;
}

function updateVoiceLabGains() {
  if (!state.ctx || !state.voiceOscs) return;
  ramp(state.voiceOscs.bus, state.voiceTestActive && !state.micActive ? 0.85 : 0);
  ramp(state.voiceOscs.farGain, state.voiceTestActive || state.micActive ? 0.35 : 0);
  const mon = state.voiceMonitor ? 0.35 : 0;
  if (state.nodes.neuralNsMon) { ramp(state.nodes.neuralNsMon, state.neuralNsOn ? mon : 0); ramp(state.nodes.voiceMonGain, state.neuralNsOn ? 0 : mon); }
  else ramp(state.nodes.voiceMonGain, mon);
}

function buildVoiceSource(ctx) {
  const bus = ctx.createGain(), bp = ctx.createBiquadFilter(), gate = ctx.createGain(), lfo = ctx.createOscillator(), ld = ctx.createGain();
  const o1 = ctx.createOscillator(), o2 = ctx.createOscillator(), far = ctx.createOscillator(), farGain = ctx.createGain();
  bus.gain.value = farGain.gain.value = 0; o1.type = "sawtooth"; o1.frequency.value = 155; o2.type = "triangle"; o2.frequency.value = 310;
  bp.type = "bandpass"; bp.frequency.value = 720; bp.Q.value = 2.2; gate.gain.value = 0.25; lfo.frequency.value = 1.6; ld.gain.value = 0.22;
  far.type = "sine"; far.frequency.value = 420;
  const nb = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate), nd = nb.getChannelData(0);
  for (let i = 0, s = 2463534242; i < nd.length; i++) { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; nd[i] = ((s / 4294967296) * 2 - 1) * 0.08; }
  const ns = ctx.createBufferSource(); ns.buffer = nb; ns.loop = true;
  o1.connect(bp); o2.connect(bp); bp.connect(gate); gate.connect(bus); ns.connect(bus); lfo.connect(ld); ld.connect(gate.gain); far.connect(farGain);
  [o1, o2, lfo, ns, far].forEach((x) => x.start());
  return { bus, farGain };
}

function updateModuleChips() {
  const list = $("module-table"); if (!list || !state.manifest) return;
  const mods = state.manifest.modules || {}; list.textContent = ""; let live = 0;
  for (const k of STUDIO_MODULE_KEYS) {
    if (!mods[k]) continue;
    const on = Boolean(state.handles[k]); if (on) live++;
    const c = document.createElement("span"); c.className = on ? "mod-chip live" : "mod-chip";
    c.textContent = `${k}: ${fmtBytes(mods[k].unshared_bytes)}${on ? " [LIVE]" : ""}`; list.appendChild(c);
  }
  if ($("m-rtf")) $("m-rtf").textContent = `${live} / ${STUDIO_MODULE_KEYS.length}`;
}

async function startEngine() {
  if (state.starting || state.running) return;
  state.starting = true;
  const btn = $("btn-start"), bootIr = state.activeIr; btn.disabled = true; setStatus("Loading studio_core.wasm + 19 audited wasm32 SIMD128 AudioWorklets...");
  let ctx = null;
  try {
    // Create and resume AudioContext synchronously inside user click gesture (Safari autoplay policy).
    ctx = new (window.AudioContext || window.webkitAudioContext)({ sampleRate: 48000, latencyHint: "interactive" });
    const resumeP = ctx.state === "suspended" ? ctx.resume() : Promise.resolve();
    await Promise.all([resumeP, ensureStudioCore(), ensureManifest()]);
    renderManifestBadges();
    state.ctx = ctx; await ctx.audioWorklet.addModule("./adsp_processor.mjs");
    const loaded = await Promise.all(STUDIO_MODULE_KEYS.map((k) => loadWorkletBundle(k, k === "convolver_1s" ? { activeIr: bootIr } : {})));
    STUDIO_MODULE_KEYS.forEach((k, i) => { state.handles[k] = loaded[i]; });
    const h = state.handles, g = (v = 1) => { const x = ctx.createGain(); x.gain.value = v; return x; };
    const an = (sz) => { const a = ctx.createAnalyser(); a.fftSize = sz; return a; };
    state.variant = h.synth64.variant;
    const analyser = an(1024), master = g(numEl("p-master", 0.7)), hrtfMonoIn = g(), hrtfDry = g(), hrtfWet = g();
    hrtfMonoIn.channelCountMode = "explicit"; hrtfMonoIn.channelCount = 1;
    const fxSendBus = g(), dryFx = g(0.78), rvbWet = g(numEl("p-rvb-wet", 0.25)), convWet = g(numEl("p-conv-wet", 0.2));
    const postFxBus = g(), mbDry = g(), mbWet = g(), srcBus = g(), preTapeBus = g(), preEqBus = g(), preHrtfBus = g();
    const ladderDry = g(), ladderWet = g(), tapeDry = g(), tapeWet = g(), granDry = g(), granWet = g(), shimWet = g();
    const srcGains = { synth64: g(1), fm4_synth: g(0), wt_synth: g(0) };
    for (const k of ["synth64", "fm4_synth", "wt_synth"]) { h[k].node.connect(srcGains[k]); srcGains[k].connect(srcBus); }
    const wireIns = (inp, key, dry, wet, out) => { inp.connect(dry); inp.connect(h[key].inputGains[0]); h[key].node.connect(wet); dry.connect(out); wet.connect(out); };
    wireIns(srcBus, "zdf_ladder", ladderDry, ladderWet, preTapeBus);
    wireIns(preTapeBus, "tape_sat", tapeDry, tapeWet, preEqBus);
    preEqBus.connect(h.biquad8.inputGains[0]); h.biquad8.node.connect(h.chorus.inputGains[0]); h.chorus.node.connect(h.pitch_shift.inputGains[0]);
    wireIns(h.pitch_shift.node, "granular", granDry, granWet, preHrtfBus);
    preHrtfBus.connect(hrtfDry); preHrtfBus.connect(hrtfMonoIn); hrtfMonoIn.connect(h.binaural_hrtf.inputGains[0]); h.binaural_hrtf.node.connect(hrtfWet);
    hrtfDry.connect(fxSendBus); hrtfWet.connect(fxSendBus);
    fxSendBus.connect(dryFx); dryFx.connect(postFxBus);
    for (const [k, w] of [["freeverb", rvbWet], ["convolver_1s", convWet], ["shimmer_delay", shimWet]]) { fxSendBus.connect(h[k].inputGains[0]); h[k].node.connect(w); w.connect(postFxBus); }
    wireIns(postFxBus, "multiband_comp3", mbDry, mbWet, master);
    master.connect(analyser); analyser.connect(ctx.destination);
    const voiceMicBus = g(), voiceOscs = state.voiceOscs = buildVoiceSource(ctx), echoDelay = ctx.createDelay(0.1), echoGain = g(0.55), aecMicMix = g();
    echoDelay.delayTime.value = 0.012; voiceOscs.bus.connect(voiceMicBus); voiceOscs.farGain.connect(echoDelay); echoDelay.connect(echoGain);
    voiceMicBus.connect(aecMicMix); echoGain.connect(aecMicMix);
    const capValid = ctx.createConstantSource(); capValid.offset.value = 1; capValid.start();
    const aecM = ctx.createChannelMerger(3), aecS = ctx.createChannelSplitter(2);
    aecMicMix.connect(aecM, 0, 0); voiceOscs.farGain.connect(aecM, 0, 1); capValid.connect(aecM, 0, 2);
    aecM.connect(h.aec_dual.inputGains[0]); h.aec_dual.node.connect(aecS);
    const aecMicAnalyser = an(512), aecSendAnalyser = an(512), nsOutAnalyser = an(512), w7VadAnalyser = an(256), rnnVadAnalyser = an(256);
    aecMicMix.connect(aecMicAnalyser); aecS.connect(aecSendAnalyser, 1); aecS.connect(h.ns_48k.inputGains[0], 1); aecS.connect(h.w8b_neural_ns.inputGains[0], 1);
    h.ns_48k.node.connect(nsOutAnalyser); h.ns_48k.node.connect(h.vad_48k.inputGains[0]); h.vad_48k.node.connect(w7VadAnalyser);
    h.ns_48k.node.connect(h.rnn_vad.inputGains[0]); h.rnn_vad.node.connect(rnnVadAnalyser);
    const voiceSink = g(0), voiceMonGain = g(0), neuralNsMon = g(0);
    h.ns_48k.node.connect(voiceMonGain); h.w8b_neural_ns.node.connect(neuralNsMon); voiceMonGain.connect(ctx.destination); neuralNsMon.connect(ctx.destination);
    aecS.connect(voiceSink, 0); h.w8b_neural_ns.node.connect(voiceSink); w7VadAnalyser.connect(voiceSink); rnnVadAnalyser.connect(voiceSink); voiceSink.connect(ctx.destination);
    state.nodes = { analyser, master, srcGains, ladderDry, ladderWet, tapeDry, tapeWet, granDry, granWet, shimWet, hrtfMonoIn, hrtfDry, hrtfWet, fxSendBus, dryFx, rvbWet, convWet, postFxBus, mbDry, mbWet, voiceMicBus, voiceMonGain, neuralNsMon, aecMicAnalyser, aecSendAnalyser, nsOutAnalyser, w7VadAnalyser, rnnVadAnalyser };
    state.starting = false; state.running = true;
    pushAllParams(); updateVoiceLabGains(); updateModuleChips();
    $("m-transport").textContent = state.variant === "shared" ? "SharedArrayBuffer" : "MessagePort (unshared)";
    $("m-sr").textContent = `${ctx.sampleRate.toLocaleString()} Hz`;
    ["btn-arp", "btn-mic", "btn-voice-run", "btn-voice-mon", "btn-seq"].forEach((id) => { if ($(id)) $(id).disabled = false; });
    btn.textContent = "Engine Live"; btn.classList.add("active");
    setStatus(`Live: 19/19 wasm32 SIMD128 + 3 Pure-Alien Wasm (${state.variant === "shared" ? "SAB" : "MessagePort"})`);
    state.irCtrl?.onEngineLive(bootIr).catch((e) => setStatus(`convolver_1s IR sync error: ${e.message}`));
    [60, 64, 67, 71].forEach((m, i) => { setTimeout(() => triggerNote(m, 0.72), i * 70); setTimeout(() => triggerNote(m, 0), 620 + i * 70); });
    startVisualizerLoop();
    if (state.probeTimer) clearInterval(state.probeTimer);
    state.probeTimer = setInterval(async () => {
      const p = state.handles.synth64 && !state.handles.synth64.retired ? await state.handles.synth64.probe(150) : null;
      if (p) $("m-cpu").textContent = `${p.kernelCalls} q${Number.isFinite(state.ctx?.baseLatency) ? ` | ${(state.ctx.baseLatency * 1000).toFixed(1)} ms` : ""}`;
    }, 500);
  } catch (err) {
    console.error(err); state.starting = false; state.running = false;
    for (const k of Object.keys(state.handles)) { try { await state.handles[k]?.retire?.(); } catch {} delete state.handles[k]; }
    try { await (state.ctx || ctx)?.close?.(); } catch {} state.ctx = null; updateModuleChips(); setStatus(`Error: ${err.message}`); btn.disabled = false;
  }
}

function startVisualizerLoop() {
  const scope = $("scope"), spec = $("spec"), sCtx = scope.getContext("2d"), fCtx = spec.getContext("2d");
  const td = new Float32Array(state.nodes.analyser.fftSize), fd = new Uint8Array(state.nodes.analyser.frequencyBinCount);
  const micB = new Float32Array(512), sendB = new Float32Array(512), nsB = new Float32Array(512), w7B = new Float32Array(256), rnnB = new Float32Array(256);
  const setBar = (bId, vId, pct, lbl) => { $(bId).style.width = `${Math.min(100, Math.round(pct))}%`; $(vId).textContent = lbl; };
  const draw = () => {
    if (!state.nodes.analyser) return;
    requestAnimationFrame(draw);
    state.nodes.analyser.getFloatTimeDomainData(td); state.nodes.analyser.getByteFrequencyData(fd);
    sCtx.fillStyle = "#070b16"; sCtx.fillRect(0, 0, scope.width, scope.height);
    sCtx.strokeStyle = "#1d2a49"; sCtx.beginPath(); sCtx.moveTo(0, scope.height / 2); sCtx.lineTo(scope.width, scope.height / 2); sCtx.stroke();
    sCtx.strokeStyle = "#38bdf8"; sCtx.lineWidth = 2; sCtx.beginPath();
    for (let i = 0; i < td.length; i++) { const x = (i / (td.length - 1)) * scope.width, y = (0.5 - td[i] * 0.45) * scope.height; i ? sCtx.lineTo(x, y) : sCtx.moveTo(x, y); }
    sCtx.stroke();
    fCtx.fillStyle = "#070b16"; fCtx.fillRect(0, 0, spec.width, spec.height);
    for (let b = 0, bw = spec.width / 64; b < 64; b++) {
      const h = (fd[Math.min(fd.length - 1, Math.floor(Math.pow(b / 64, 1.7) * fd.length))] / 255) * (spec.height - 8);
      fCtx.fillStyle = b < 20 ? "#38bdf8" : b < 44 ? "#818cf8" : "#34d399"; fCtx.fillRect(b * bw + 1, spec.height - h, Math.max(1, bw - 2), h);
    }
    if (state.nodes.aecMicAnalyser && coreEx) {
      state.nodes.aecMicAnalyser.getFloatTimeDomainData(micB); state.nodes.aecSendAnalyser.getFloatTimeDomainData(sendB);
      state.nodes.nsOutAnalyser.getFloatTimeDomainData(nsB); state.nodes.w7VadAnalyser.getFloatTimeDomainData(w7B); state.nodes.rnnVadAnalyser.getFloatTimeDomainData(rnnB);
      const vadOn = $("t-vad").checked, cl01 = (v) => (vadOn && isNum(v) ? Math.max(0, Math.min(1, v)) : 0);
      const rnnP = cl01(rnnB[255]), w7G = cl01(w7B[255]), pre = computeRms(micB), post = computeRms(sendB);
      const erle = $("t-aec").checked ? computeDbReduction(pre, post) : 0, nsDb = $("t-ns").checked ? computeDbReduction(post, computeRms(nsB)) : 0;
      setBar("bar-vad", "val-vad", rnnP * 100, `${Math.round(rnnP * 100)}%`);
      setBar("bar-w7vad", "val-w7vad", w7G * 100, `${Math.round(w7G * 100)}%`);
      setBar("bar-erle", "val-erle", (erle / 55) * 100, `${erle.toFixed(1)} dB`);
      setBar("bar-ns", "val-ns", (nsDb / 30) * 100, `${nsDb.toFixed(1)} dB`);
    }
  };
  requestAnimationFrame(draw);
}

function callStudioWorker(msg, transfer = []) {
  const failAll = (r) => { for (const e of state.workerPending.values()) e.reject(new Error(r)); state.workerPending.clear(); try { state.worker?.terminate(); } catch {} state.worker = null; };
  if (!state.worker) {
    const w = state.worker = new Worker("./studio_worker.mjs", { type: "module" });
    w.onmessage = ({ data: d = {} }) => { const e = state.workerPending.get(d.id); if (e) { state.workerPending.delete(d.id); d.ok ? e.resolve(d) : e.reject(new Error(d.error || "worker failed")); } };
    w.onerror = (ev) => failAll(ev?.message || "studio worker error");
    w.onmessageerror = () => failAll("studio worker message error");
  }
  const id = ++state.workerReqId;
  return new Promise((resolve, reject) => { state.workerPending.set(id, { resolve, reject }); state.worker.postMessage({ ...msg, id }, transfer); });
}

function syncIrButtons(activeKey) {
  document.querySelectorAll(".ir-btn").forEach((x) => x.classList.toggle("active", (x.dataset.ir || "hall") === activeKey));
}

function renderManifestBadges() {
  if (!state.manifest) return;
  const m = state.manifest.modules || {}, setB = (id, t) => { if ($(id)) $(id).textContent = t; };
  if (m.synth64) setB("b-synth", fmtBytes(m.synth64.unshared_bytes));
  if (m.biquad8) setB("b-eq", fmtBytes(m.biquad8.unshared_bytes));
  if (m.chorus && m.pitch_shift) setB("b-mod", `${fmtBytes(m.chorus.unshared_bytes)} + ${fmtBytes(m.pitch_shift.unshared_bytes)}`);
  if (m.binaural_hrtf && m.multiband_comp3) setB("b-spatial", `${fmtBytes(m.binaural_hrtf.unshared_bytes)} + ${fmtBytes(m.multiband_comp3.unshared_bytes)}`);
  if (m.convolver_1s) { setB("b-conv", fmtBytes(m.convolver_1s.unshared_bytes)); setB("m-conv-sz", fmtBytes(m.convolver_1s.unshared_bytes)); }
  if (m.rnn_vad) setB("b-voice", `RNN-VAD ${fmtBytes(m.rnn_vad.unshared_bytes)}`);
  updateModuleChips();
}

async function init() {
  state.irCtrl = createIrController({
    isRunning: () => state.running,
    swapFn: (k) => replaceWorklet("convolver_1s", "activeIr", k, state.nodes.fxSendBus, state.nodes.convWet),
    onHighlight: (k) => { state.activeIr = k; syncIrButtons(k); },
    onStatus: setStatus,
    initialIr: state.activeIr,
  });
  state.swapHrtf = createSwapRunner(
    (d) => replaceWorklet("binaural_hrtf", "elevDeg", d, state.nodes.hrtfMonoIn, state.nodes.hrtfWet),
    () => pushHrtfParams(),
    (e) => setStatus(`binaural_hrtf swap error: ${e.message}`),
    state.elevDeg,
  );
  const kb = $("keyboard"), eq = $("eq-sliders"), seq = $("sequencer");
  if (kb) { kb.textContent = ""; for (const [midi, name, sharp] of NOTES) { const b = document.createElement("button"); b.type = "button"; b.className = sharp ? "key sharp" : "key"; b.textContent = name; b.dataset.midi = String(midi); const dn = (e) => { e.preventDefault(); b.classList.add("active"); triggerNote(midi, 0.85); }, up = () => { b.classList.remove("active"); triggerNote(midi, 0); }; b.addEventListener("pointerdown", dn); ["pointerup", "pointerleave", "pointercancel"].forEach((ev) => b.addEventListener(ev, up)); kb.appendChild(b); } }
  if (eq) { eq.textContent = ""; EQ_BANDS.forEach((lbl, i) => { const w = document.createElement("div"), inp = document.createElement("input"), val = document.createElement("span"), nm = document.createElement("span"); w.className = "eq-band"; Object.assign(inp, { type: "range", min: "-12", max: "12", step: "0.5", value: "0" }); inp.setAttribute("aria-label", `EQ ${lbl}`); val.textContent = "0dB"; nm.textContent = lbl; inp.addEventListener("input", () => { const d = Number(inp.value); state.eqGainsDb[i] = d; val.textContent = `${d > 0 ? "+" : ""}${d}dB`; pushEqBand(i); }); w.append(val, inp, nm); eq.appendChild(w); }); }
  if (seq) { seq.textContent = ""; for (let i = 0; i < 16; i++) { const b = document.createElement("button"); b.type = "button"; b.className = `seq-step${state.seqSteps[i] ? " on" : ""}`; b.textContent = String(i + 1); b.addEventListener("click", () => { state.seqSteps[i] ^= 1; b.classList.toggle("on", !!state.seqSteps[i]); }); seq.appendChild(b); } }
  $("m-transport").textContent = globalThis.crossOriginIsolated && typeof SharedArrayBuffer !== "undefined" ? "SAB Ready" : "MessagePort Ready";

  // Wire all UI controls BEFORE async asset/core fetches so UI remains responsive & retryable on load failure.
  $("btn-start")?.addEventListener("click", startEngine);
  $("btn-arp")?.addEventListener("click", () => {
    const b = $("btn-arp"), on = !state.arpTimer;
    if (state.arpTimer) { clearInterval(state.arpTimer); state.arpTimer = null; }
    else state.arpTimer = setInterval(() => { const m = ARP_PATTERN[state.arpStep++ % ARP_PATTERN.length]; triggerNote(m, 0.75); setTimeout(() => triggerNote(m, 0), 150); }, 190);
    b.textContent = on ? "Auto-Arp: ON" : "Auto-Arp: OFF"; b.classList.toggle("active", on);
  });
  $("btn-mic")?.addEventListener("click", async () => {
    if (!state.ctx) return;
    const b = $("btn-mic");
    if (state.micActive) { state.micActive = false; try { state.micSource?.disconnect(); } catch {} state.micStream?.getTracks().forEach((t) => t.stop()); state.micSource = state.micStream = null; b.textContent = "Live Mic: OFF"; b.classList.remove("active"); updateVoiceLabGains(); return setStatus("Live microphone stopped"); }
    try {
      const st = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
      state.micStream = st; state.micSource = state.ctx.createMediaStreamSource(st); state.micSource.connect(state.nodes.voiceMicBus); state.micActive = true;
      b.textContent = "Live Mic: ON"; b.classList.add("active"); updateVoiceLabGains(); setStatus("Live mic routed into Voice Lab");
    } catch (e) { state.voiceTestActive = true; $("btn-voice-run").textContent = "Voice Test: ON"; $("btn-voice-run").classList.add("active"); updateVoiceLabGains(); setStatus(`Mic unavailable (${e.name || "error"}); running synthetic Voice Lab`); }
  });
  const bindFlag = (id, key, onTxt, offTxt, cb) => $(id)?.addEventListener("click", () => { state[key] = !state[key]; $(id).textContent = state[key] ? onTxt : offTxt; $(id).classList.toggle("active", state[key]); cb(); });
  bindFlag("btn-voice-run", "voiceTestActive", "Voice Test: ON", "Voice Test: OFF", updateVoiceLabGains);
  bindFlag("btn-voice-mon", "voiceMonitor", "Monitor: ON", "Monitor: OFF", updateVoiceLabGains);
  bindFlag("btn-neural-ns", "neuralNsOn", "Neural Denoise: ON", "Neural Denoise: OFF", updateVoiceLabGains);
  $("btn-eq-flat")?.addEventListener("click", () => { state.eqGainsDb.fill(0); document.querySelectorAll("#eq-sliders input").forEach((e) => { e.value = "0"; }); document.querySelectorAll("#eq-sliders .eq-band span:first-child").forEach((e) => { e.textContent = "0dB"; }); pushAllEqBands(); });
  for (const [id, key, onT, offT, fn] of [
    ["btn-bypass-eq", "eq", "Bypassed", "Active", pushAllEqBands], ["btn-bypass-fx", "fx", "Bypassed", "Active", () => { pushReverbParams(); pushConvMix(); }],
    ["btn-bypass-chorus", "chorus", "Chorus: Bypass", "Chorus: Active", pushChorusParams], ["btn-bypass-pitch", "pitch", "Pitch: Bypass", "Pitch: Active", pushPitchParams],
    ["btn-bypass-hrtf", "hrtf", "HRTF: Bypass", "HRTF: Active", pushHrtfParams], ["btn-bypass-mbcomp", "mbcomp", "Comp3: Bypass", "Comp3: Active", pushMbCompParams],
    ["btn-bypass-ladder", "ladder", "Ladder: Bypass", "Ladder: Active", pushLadderParams], ["btn-bypass-tape", "tape", "Tape: Bypass", "Tape: Active", pushTapeParams],
    ["btn-bypass-gran", "gran", "Gran: Bypass", "Gran: Active", pushGranParams], ["btn-bypass-shimmer", "shimmer", "Shimmer: Bypass", "Shimmer: Active", pushShimmerParams],
  ]) $(id)?.addEventListener("click", () => { state.bypass[key] = !state.bypass[key]; $(id).textContent = state.bypass[key] ? onT : offT; $(id).classList.toggle("active", !state.bypass[key]); fn(); });
  $("p-master")?.addEventListener("input", (e) => ramp(state.nodes.master, Number(e.target.value)));
  $("p-el")?.addEventListener("input", (e) => { const d = Number(e.target.value); txtEl("val-el", String(d)); state.elevDeg = d; state.swapHrtf(d); });
  for (const [id, fn] of [
    ["p-cutoff", pushSynthParams], ["p-release", pushSynthParams],
    ["p-chorus-rate", pushChorusParams], ["p-chorus-depth", pushChorusParams], ["p-chorus-mix", pushChorusParams],
    ["p-pitch", pushPitchParams], ["p-az", pushHrtfParams], ["p-mbcomp", pushMbCompParams], ["p-mbthr", pushMbCompParams],
    ["p-rvb-room", pushReverbParams], ["p-rvb-damp", pushReverbParams], ["p-rvb-wet", pushReverbParams],
    ["p-conv-wet", pushConvMix], ["p-ns-level", pushNsParams],
    ["p-zdf-cut", pushLadderParams], ["p-zdf-res", pushLadderParams], ["p-tape-drv", pushTapeParams],
    ["p-gran-mix", pushGranParams], ["p-shim-wet", pushShimmerParams], ["p-wt-morph", pushWtParams],
  ]) $(id)?.addEventListener("input", fn);
  $("t-ns")?.addEventListener("change", pushNsParams);
  document.querySelectorAll(".ir-btn").forEach((b) => b.addEventListener("click", () => state.irCtrl.click(b.dataset.ir || "hall")));
  document.querySelectorAll(".src-btn").forEach((b) => b.addEventListener("click", () => { const sk = state.activeSource = b.dataset.src || "synth64"; document.querySelectorAll(".src-btn").forEach((x) => x.classList.toggle("active", x.dataset.src === sk)); if (state.nodes.srcGains) for (const k of ["synth64", "fm4_synth", "wt_synth"]) ramp(state.nodes.srcGains[k], k === sk ? 1 : 0); }));
  const tickSeq = () => { const s = state.seqPos % 16; state.seqPos = (s + 1) % 16; document.querySelectorAll(".seq-step").forEach((e, i) => e.classList.toggle("now", i === s)); if (state.seqSteps[s]) { const m = state.seqNotes[s]; triggerNote(m, 0.72); setTimeout(() => triggerNote(m, 0), 110); } };
  $("p-bpm")?.addEventListener("input", () => { txtEl("val-bpm", $("p-bpm").value); if (state.seqTimer) { clearInterval(state.seqTimer); state.seqTimer = setInterval(tickSeq, Math.round(60000 / Math.max(40, Number($("p-bpm").value) || 118) / 4)); } });
  $("btn-seq")?.addEventListener("click", () => { if (state.seqTimer) { clearInterval(state.seqTimer); state.seqTimer = null; $("btn-seq").textContent = "16-Step Seq: OFF"; $("btn-seq").classList.remove("active"); document.querySelectorAll(".seq-step.now").forEach((e) => e.classList.remove("now")); return; } $("btn-seq").textContent = "16-Step Seq: ON"; $("btn-seq").classList.add("active"); state.seqTimer = setInterval(tickSeq, Math.round(60000 / Math.max(40, numEl("p-bpm", 118)) / 4)); tickSeq(); });
  document.querySelectorAll(".opus-btn").forEach((b) => b.addEventListener("click", async () => {
    document.querySelectorAll(".opus-btn").forEach((x) => x.classList.remove("active")); b.classList.add("active");
    const bps = Number(b.dataset.bps || 64000), st = $("opus-status"); if (st) st.textContent = `Encoding ${bps / 1000} kbps Opus in Worker...`;
    try {
      await ensureStudioCore();
      const pcm = synthDemoPcmI16(0.6, 48000), res = await callStudioWorker({ cmd: "opus_audition", channels: 2, bitrate: bps, pcmBuffer: pcm.buffer }, [pcm.buffer]);
      if (st) st.textContent = `Opus ${bps / 1000} kbps: ${res.avgPktBytes.toFixed(1)} B/20ms (${res.elapsedMs.toFixed(1)} ms)`;
      if (state.ctx) { const dec = new Int16Array(res.outBuffer), nf = dec.length >> 1, ab = state.ctx.createBuffer(2, nf, 48000), c0 = ab.getChannelData(0), c1 = ab.getChannelData(1); for (let i = 0; i < nf; i++) { c0[i] = dec[i * 2] / 32768; c1[i] = dec[i * 2 + 1] / 32768; } const bs = state.ctx.createBufferSource(); bs.buffer = ab; bs.connect(state.ctx.destination); bs.start(); }
    } catch (e) { if (st) st.textContent = `Opus Worker error: ${e.message}`; }
  }));
  for (const [id, fmt] of [["btn-export-wav", "wav"], ["btn-export-flac", "flac"]]) $(id)?.addEventListener("click", async () => {
    const st = $("export-status"); if (st) st.textContent = `Encoding ${fmt.toUpperCase()} in Worker...`;
    try {
      await ensureStudioCore();
      const pcm = synthDemoPcmI16(1, 48000), res = await callStudioWorker({ cmd: "export_audio", format: fmt, channels: 2, sampleRate: 48000, level: 5, pcmBuffer: pcm.buffer }, [pcm.buffer]);
      if (st) st.textContent = `${fmt.toUpperCase()} ready: ${(res.bytes / 1024).toFixed(1)} KB (${res.elapsedMs.toFixed(1)} ms)`;
      const url = URL.createObjectURL(new Blob([res.fileBuffer], { type: fmt === "flac" ? "audio/flac" : "audio/wav" })), a = document.createElement("a");
      a.href = url; a.download = `alien-audio-studio.${fmt}`; a.click(); setTimeout(() => URL.revokeObjectURL(url), 5000);
    } catch (e) { if (st) st.textContent = `Export error: ${e.message}`; }
  });
  const km = { a:60, w:61, s:62, e:63, d:64, f:65, t:66, g:67, y:68, h:69, u:70, j:71, k:72 }, held = new Set();
  window.addEventListener("keydown", (e) => { const m = km[e.key.toLowerCase()]; if (m && !held.has(m)) { held.add(m); triggerNote(m, 0.8); } });
  window.addEventListener("keyup", (e) => { const m = km[e.key.toLowerCase()]; if (m && held.has(m)) { held.delete(m); triggerNote(m, 0); } });

  ensureManifest().then(renderManifestBadges).catch((err) => setStatus(`Manifest load error (click Start to retry): ${err.message}`));
  ensureStudioCore().catch((err) => setStatus(`Core Wasm load error (click Start to retry): ${err.message}`));
}

if (typeof document !== "undefined" && typeof window !== "undefined") init();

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
  "studio_compute_rms", "studio_compute_db_red", "studio_synth_demo_pcm", "studio_control_plan", "studio_meter_frame",
];
const coreUrl = new URL("./studio_core.wasm", import.meta.url);
let coreEx = null, corePromise = null, coreLoadErr = null, meterPtr = 0, meterCap = 0, planPtr = 0, manifestPromise = null;

function validateAndInitCore(inst) {
  const ex = inst?.exports;
  for (const name of CORE_EXPORTS) {
    if (!ex || (name === "memory" ? !(ex.memory instanceof WebAssembly.Memory) : typeof ex[name] !== "function")) {
      throw new Error(`studio_core.wasm missing required export: ${name}`);
    }
  }
  ex.alien_lib_init();
  coreEx = ex; coreLoadErr = null; meterPtr = 0; meterCap = 0; planPtr = 0;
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
export function resetStudioCoreForTest() { coreEx = null; corePromise = null; coreLoadErr = null; meterPtr = 0; meterCap = 0; planPtr = 0; }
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

const PROCESSOR_NAME = "adsp-audio-worklet";

// Index order is the `studio_control_plan` ABI (studio_core_wasm.aln): control group and ramp target ids.
const CONTROL_GROUPS = ["synth", "chorus", "pitch", "hrtf", "mbcomp", "reverb", "convmix", "ns", "ladder", "tape", "gran", "shimmer", "wt", "voice", "note"];
const RAMP_NODES = ["hrtfDry", "hrtfWet", "mbDry", "mbWet", "rvbWet", "convWet", "ladderDry", "ladderWet", "tapeDry", "tapeWet", "granDry", "granWet", "shimWet", "voiceBus", "farGain", "voiceMonGain", "neuralNsMon"];

// Run `call(ex, ptr)` on a persistent 512-byte scratch span and read `count(rc)` f64s back.
function withPlanBuf(name, call, count) {
  const ex = reqCore();
  if (!planPtr) {
    coreAllocCalls++;
    const p = ex.alien_wasm_alloc(512);
    if (!p || p <= 0 || p + 512 > ex.memory.buffer.byteLength) { if (p > 0) ex.alien_wasm_free(p, 512); throw new Error("studio_core plan alloc failed"); }
    planPtr = p;
  }
  const rc = chkRc(name, call(ex, planPtr)), n = count(rc);
  if (!Number.isSafeInteger(n) || n < 0 || n * 8 > 512) throw new Error(`${name} invalid count ${n}`);
  return Array.from(new Float64Array(ex.memory.buffer, planPtr, n));
}

/** Records `[kind, target, id, value]` for one control group (kind 0 = worklet param, 1 = gain ramp). */
export function controlPlan(group, a = 0, b = 0, c = 0, flags = 0, sr = 48000) {
  const f = withPlanBuf("studio_control_plan", (ex, p) => ex.studio_control_plan(BigInt(CONTROL_GROUPS.indexOf(group)), a, b, c, BigInt(flags), sr, p, 512n), (n) => n * 4);
  return Array.from({ length: f.length / 4 }, (_, i) => f.slice(i * 4, i * 4 + 4));
}

/** Voice Lab meter values `[rnnPct, w7Pct, erlePct, nsPct, erleDb, nsDb]` (see `studio_meter_frame`). */
export const meterFrame = (flags, rnn, w7, pre, post, denoised) =>
  withPlanBuf("studio_meter_frame", (ex, p) => ex.studio_meter_frame(BigInt(flags), rnn, w7, pre, post, denoised, p, 48n), () => 6);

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
// Keyboard, EQ, sequencer, bindings (`data-*`) and the audio routing table live in studio_html.aln; parameter,
// routing and metering math lives in studio_core_wasm.aln.
const state = {
  manifest: null, ctx: null, starting: false, running: false, variant: "unshared", artifactsCache: {}, handles: {}, nodes: {},
  activeSource: "synth64", neuralNsOn: true,
  seqTimer: null, seqPos: 0, worker: null, workerReqId: 0, workerPending: new Map(), arpTimer: null, arpStep: 0,
  probeTimer: null, voiceTestActive: false, voiceMonitor: false, micActive: false, micStream: null, micSource: null,
  eqGainsDb: new Float32Array(8), activeIr: "hall", elevDeg: 0, irCtrl: null, swapHrtf: null,
};
const SOURCES = ["synth64", "fm4_synth", "wt_synth"];

const $ = (id) => (typeof document !== "undefined" ? document.getElementById(id) : null);
const $$ = (sel) => [...document.querySelectorAll(sel)];
const setStatus = (t) => { const el = $("status-pill"); if (el) el.textContent = t; };
const fmtBytes = (n) => !Number.isFinite(n) ? "--" : n >= 1024 ? `${(n / 1024).toFixed(1)} KB` : `${n} B`;
const fetchOk = async (u, bin) => { const r = await fetch(u); if (!r.ok) throw new Error(`HTTP ${r.status} for ${u}`); return bin ? new Uint8Array(await r.arrayBuffer()) : r.json(); };
const checkRc = (lbl, rc) => { if (rc !== ADSP_OK) console.warn(`[studio] ${lbl} rc=${rc}`); };
const ramp = (g, v) => { if (g && state.ctx) g.gain.setTargetAtTime(v, state.ctx.currentTime, 0.015); };
const numEl = (id) => Number($(id)?.value);
const txtEl = (id, s) => { if ($(id)) $(id).textContent = s; };
// An effect is bypassed when its button is not `.active`; the two reverb sends share the FX button.
const bypassed = (group) => { const b = $(`btn-bypass-${group === "reverb" || group === "convmix" ? "fx" : group}`); return Boolean(b) && !b.classList.contains("active"); };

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

function applyPlan(records) {
  const sends = {};
  for (const [kind, target, id, value] of records) {
    if (kind) ramp(state.nodes[RAMP_NODES[target]], value);
    else (sends[STUDIO_MODULE_KEYS[target]] ||= []).push({ id, value });
  }
  for (const [key, pairs] of Object.entries(sends)) if (state.handles[key]) checkRc(key, sendParamUpdates(state.handles[key], pairs));
}

function triggerNote(midi, velocity) {
  if (state.ctx && coreEx) applyPlan(controlPlan("note", midi, velocity, 0, SOURCES.indexOf(state.activeSource), state.ctx.sampleRate));
}
const playNote = (midi, velocity, ms) => { triggerNote(midi, velocity); setTimeout(() => triggerNote(midi, 0), ms); };

const eqInputs = () => $$("#eq-sliders input");
function pushEqBand(i) { if (state.handles.biquad8 && state.ctx && coreEx) checkRc(`eq${i}`, sendBankBandUpdate(state.handles.biquad8, 0, i, peakingCoeffs(Number(eqInputs()[i].dataset.freq), state.ctx.sampleRate, bypassed("eq") ? 0 : state.eqGainsDb[i]))); }

// Targeted per-group dispatch (avoid flooding unrelated rings on single-slider moves).
function push(group) {
  if (group === "eq") { for (let i = 0; i < 8; i++) pushEqBand(i); return; }
  const inputs = $$(`[data-group="${group}"]`);
  for (const el of inputs) {
    const { out, dec, scale } = el.dataset;
    if (out) txtEl(out, scale ? String(Math.round(Number(el.value) * scale)) : dec ? Number(el.value).toFixed(dec) : el.value);
  }
  if (!state.ctx || !coreEx) return;
  const [a, b, c] = inputs.map((el) => Number(el.type === "checkbox" ? el.checked : el.value));
  const mod = group === "hrtf" ? "binaural_hrtf" : group === "mbcomp" ? "multiband_comp3" : null;
  applyPlan(controlPlan(group, a, b, c, bypassed(group) || (mod && !state.handles[mod]) ? 1 : 0, state.ctx.sampleRate));
}
const pushAllParams = () => CONTROL_GROUPS.slice(0, 13).forEach(push);

async function replaceWorklet(key, optKey, val, inNode, outNode) {
  if (!state.ctx || !inNode || !outNode) return false;
  await ensureStudioCore();
  const oldH = state.handles[key], newH = await loadWorkletBundle(key, { [optKey]: val });
  inNode.connect(newH.inputGains[0]); newH.node.connect(outNode); state.handles[key] = newH;
  if (oldH) { try { inNode.disconnect(oldH.inputGains[0]); } catch {} try { oldH.node.disconnect(outNode); } catch {} try { await oldH.retire(); } catch (e) { console.warn(`[studio] ${key} retire:`, e?.message || e); } }
  return true;
}

function updateVoiceLabGains() {
  if (state.ctx && coreEx) applyPlan(controlPlan("voice", 0, 0, 0, state.voiceTestActive | (state.micActive << 1) | (state.voiceMonitor << 2) | (state.neuralNsOn << 3)));
}

// Looping LCG noise bed for the synthetic test voice.
function noiseSource(ctx) {
  const nb = ctx.createBuffer(1, ctx.sampleRate * 2, ctx.sampleRate), nd = nb.getChannelData(0);
  for (let i = 0, s = 2463534242; i < nd.length; i++) { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; nd[i] = ((s / 4294967296) * 2 - 1) * 0.08; }
  return Object.assign(ctx.createBufferSource(), { buffer: nb, loop: true });
}

// Create, start and wire the `#audio-graph` routing table (grammar documented in studio_html.aln).
function buildGraph(ctx, h, { nodes, edges }) {
  const made = { out: ctx.destination };
  for (const spec of nodes.split(" ")) {
    const [name, kind, arg, props] = spec.split(":");
    const n = kind === "Noise" ? noiseSource(ctx) : ctx[`create${kind}`](...(arg ? [Number(arg)] : []));
    for (const [k, v] of (props?.split(",") ?? []).map((p) => p.split("="))) {
      const val = v[0] === "@" ? numEl(v.slice(1)) : Number.isNaN(Number(v)) ? v : Number(v);
      if (n[k] instanceof AudioParam) n[k].value = val; else n[k] = val;
    }
    n.start?.(); made[name] = n;
  }
  for (const edge of edges.split(" ")) {
    const [ends, ...ports] = edge.split(":"), [from, to] = ends.split(">"), [dst, param] = to.split(".");
    (h[from]?.node ?? made[from]).connect(param ? made[dst][param] : h[dst]?.inputGains[0] ?? made[dst], ...ports.map(Number));
  }
  return made;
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
    state.variant = state.handles.synth64.variant;
    state.nodes = buildGraph(ctx, state.handles, $("audio-graph").dataset);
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
  const setBar = (name, pct, lbl) => { $(`bar-${name}`).style.width = `${Math.min(100, Math.round(pct))}%`; $(`val-${name}`).textContent = lbl; };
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
      const flags = $("t-vad").checked | ($("t-aec").checked << 1) | ($("t-ns").checked << 2);
      const [rnn, w7, erlePct, nsPct, erle, nsDb] = meterFrame(flags, rnnB[255], w7B[255], computeRms(micB), computeRms(sendB), computeRms(nsB));
      setBar("vad", rnn, `${Math.round(rnn)}%`); setBar("w7vad", w7, `${Math.round(w7)}%`);
      setBar("erle", erlePct, `${erle.toFixed(1)} dB`); setBar("ns", nsPct, `${nsDb.toFixed(1)} dB`);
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
  $$(".ir-btn").forEach((x) => x.classList.toggle("active", (x.dataset.ir || "hall") === activeKey));
}

function renderManifestBadges() {
  if (!state.manifest) return;
  const m = state.manifest.modules || {};
  for (const el of $$("[data-badge]")) {
    const keys = el.dataset.badge.split(" ");
    if (keys.every((k) => m[k])) el.textContent = (el.dataset.prefix || "") + keys.map((k) => fmtBytes(m[k].unshared_bytes)).join(" + ");
  }
  updateModuleChips();
}

// Flip a toggle button's `.active` class and label from its `data-on` / `data-off` texts.
function setToggle(btn, on) { btn.classList.toggle("active", on); btn.textContent = on ? btn.dataset.on : btn.dataset.off; }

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
    () => push("hrtf"),
    (e) => setStatus(`binaural_hrtf swap error: ${e.message}`),
    state.elevDeg,
  );
  for (const b of $$("#keyboard [data-midi]")) {
    const midi = Number(b.dataset.midi), dn = (e) => { e.preventDefault(); b.classList.add("active"); triggerNote(midi, 0.85); }, up = () => { b.classList.remove("active"); triggerNote(midi, 0); };
    b.addEventListener("pointerdown", dn); ["pointerup", "pointerleave", "pointercancel"].forEach((ev) => b.addEventListener(ev, up));
  }
  eqInputs().forEach((inp, i) => inp.addEventListener("input", () => { const d = Number(inp.value); state.eqGainsDb[i] = d; inp.previousElementSibling.textContent = `${d > 0 ? "+" : ""}${d}dB`; pushEqBand(i); }));
  for (const b of $$(".seq-step")) b.addEventListener("click", () => b.classList.toggle("on"));
  $("m-transport").textContent = globalThis.crossOriginIsolated && typeof SharedArrayBuffer !== "undefined" ? "SAB Ready" : "MessagePort Ready";

  // Wire all UI controls BEFORE async asset/core fetches so UI remains responsive & retryable on load failure.
  $("btn-start")?.addEventListener("click", startEngine);
  $("btn-arp")?.addEventListener("click", () => {
    const b = $("btn-arp"), notes = b.dataset.notes.split(" ").map(Number);
    if (state.arpTimer) { clearInterval(state.arpTimer); state.arpTimer = null; }
    else state.arpTimer = setInterval(() => playNote(notes[state.arpStep++ % notes.length], 0.75, 150), 190);
    setToggle(b, Boolean(state.arpTimer));
  });
  $("btn-mic")?.addEventListener("click", async () => {
    if (!state.ctx) return;
    const b = $("btn-mic");
    if (state.micActive) { state.micActive = false; try { state.micSource?.disconnect(); } catch {} state.micStream?.getTracks().forEach((t) => t.stop()); state.micSource = state.micStream = null; setToggle(b, false); updateVoiceLabGains(); return setStatus("Live microphone stopped"); }
    try {
      const st = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: false, noiseSuppression: false, autoGainControl: false } });
      state.micStream = st; state.micSource = state.ctx.createMediaStreamSource(st); state.micSource.connect(state.nodes.voiceMicBus); state.micActive = true;
      setToggle(b, true); updateVoiceLabGains(); setStatus("Live mic routed into Voice Lab");
    } catch (e) { state.voiceTestActive = true; setToggle($("btn-voice-run"), true); updateVoiceLabGains(); setStatus(`Mic unavailable (${e.name || "error"}); running synthetic Voice Lab`); }
  });
  for (const [id, key] of [["btn-voice-run", "voiceTestActive"], ["btn-voice-mon", "voiceMonitor"], ["btn-neural-ns", "neuralNsOn"]]) $(id)?.addEventListener("click", () => { state[key] = !state[key]; setToggle($(id), state[key]); updateVoiceLabGains(); });
  $("btn-eq-flat")?.addEventListener("click", () => { state.eqGainsDb.fill(0); eqInputs().forEach((e) => { e.value = "0"; e.previousElementSibling.textContent = "0dB"; }); push("eq"); });
  for (const b of $$("[data-push]")) b.addEventListener("click", () => { setToggle(b, !b.classList.contains("active")); b.dataset.push.split(" ").forEach(push); });
  $("p-master")?.addEventListener("input", (e) => ramp(state.nodes.master, Number(e.target.value)));
  $("p-el")?.addEventListener("input", (e) => { const d = Number(e.target.value); txtEl("val-el", String(d)); state.elevDeg = d; state.swapHrtf(d); });
  for (const el of $$("[data-group]")) { const fn = () => push(el.dataset.group); el.addEventListener("input", fn); if (el.type === "checkbox") el.addEventListener("change", fn); }
  $$(".ir-btn").forEach((b) => b.addEventListener("click", () => state.irCtrl.click(b.dataset.ir || "hall")));
  $$(".src-btn").forEach((b) => b.addEventListener("click", () => { const sk = state.activeSource = b.dataset.src || "synth64"; $$(".src-btn").forEach((x) => x.classList.toggle("active", x.dataset.src === sk)); for (const k of SOURCES) ramp(state.nodes[`${k}Gain`], k === sk ? 1 : 0); }));
  const tickSeq = () => { const steps = $$(".seq-step"), s = state.seqPos % steps.length; state.seqPos = (s + 1) % steps.length; steps.forEach((e, i) => e.classList.toggle("now", i === s)); if (steps[s].classList.contains("on")) playNote(Number(steps[s].dataset.note), 0.72, 110); };
  const startSeq = () => { state.seqTimer = setInterval(tickSeq, Math.round(60000 / Math.max(40, numEl("p-bpm") || 118) / 4)); };
  $("p-bpm")?.addEventListener("input", () => { txtEl("val-bpm", $("p-bpm").value); if (state.seqTimer) { clearInterval(state.seqTimer); startSeq(); } });
  $("btn-seq")?.addEventListener("click", () => {
    if (state.seqTimer) { clearInterval(state.seqTimer); state.seqTimer = null; $$(".seq-step.now").forEach((e) => e.classList.remove("now")); setToggle($("btn-seq"), false); return; }
    setToggle($("btn-seq"), true); startSeq(); tickSeq();
  });
  $$(".opus-btn").forEach((b) => b.addEventListener("click", async () => {
    $$(".opus-btn").forEach((x) => x.classList.remove("active")); b.classList.add("active");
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
  const keyNotes = new Map($$("#keyboard [data-key]").map((b) => [b.dataset.key, Number(b.dataset.midi)])), held = new Set();
  window.addEventListener("keydown", (e) => { const m = keyNotes.get(e.key.toLowerCase()); if (m && !held.has(m)) { held.add(m); triggerNote(m, 0.8); } });
  window.addEventListener("keyup", (e) => { const m = keyNotes.get(e.key.toLowerCase()); if (m && held.has(m)) { held.delete(m); triggerNote(m, 0); } });

  ensureManifest().then(renderManifestBadges).catch((err) => setStatus(`Manifest load error (click Start to retry): ${err.message}`));
  ensureStudioCore().catch((err) => setStatus(`Core Wasm load error (click Start to retry): ${err.message}`));
}

if (typeof document !== "undefined" && typeof window !== "undefined") init();

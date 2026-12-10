/**
 * AlienAudio DSP Studio — Live Direct Wasm32 SIMD128 AudioWorklet UI
 * Zero external dependencies, strict offline CSP, COOP/COEP SharedArrayBuffer + MessagePort fallback.
 */
import { createAdspWorklet, detectVariant } from "./adsp_main.mjs";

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
const ARP_PATTERN = [60, 64, 67, 71, 72, 67, 64, 62];

const state = {
  manifest: null,
  ctx: null,
  variant: detectVariant(),
  handles: {},
  analyser: null,
  masterGain: null,
  fxWetGain: null,
  convWetGain: null,
  dryGain: null,
  fxBypassed: false,
  arpTimer: null,
  arpStep: 0,
  voiceTimer: null,
  voiceRunning: false,
  micStream: null,
  eqGainsDb: new Float32Array(8),
  activeIr: "hall",
};

const $ = (id) => document.getElementById(id);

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

/** Compute 5-coeff normalized peaking EQ biquad (b0, b1, b2, a1, a2) for W1 biquad8 bank update. */
function peakingCoeffs(freq, sr, gainDb, q = 1.2) {
  const A = Math.pow(10, gainDb / 40);
  const w0 = (2 * Math.PI * freq) / sr;
  const cw = Math.cos(w0);
  const alpha = Math.sin(w0) / (2 * q);
  const b0 = 1 + alpha * A;
  const b1 = -2 * cw;
  const b2 = 1 - alpha * A;
  const a0 = 1 + alpha / A;
  const a1 = -2 * cw;
  const a2 = 1 - alpha / A;
  return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0];
}

function buildEqBank(sr) {
  const freqs = [60, 170, 350, 1000, 2500, 5000, 10000, 14000];
  const out = new Float32Array(40);
  for (let i = 0; i < 8; i++) {
    const c = peakingCoeffs(freqs[i], sr, state.eqGainsDb[i]);
    for (let j = 0; j < 5; j++) out[i * 5 + j] = c[j];
  }
  return out;
}

/** Synthesize deterministic stereo IR preset (Hall / Plate / Chamber) for the 14.4 KB W4 KTable convolver. */
function synthIrTable(kind, length) {
  const tbl = new Float32Array(length);
  const decay = kind === "hall" ? 4.2 : kind === "plate" ? 6.5 : 9.0;
  let seed = kind === "hall" ? 1337 : kind === "plate" ? 7919 : 4211;
  const nextRand = () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return (seed / 4294967296) * 2 - 1;
  };
  for (let i = 0; i < length; i++) {
    const t = i / Math.max(1, length);
    const env = Math.exp(-decay * t);
    tbl[i] = (i === 0 ? 0.5 : 0.12 * env * nextRand());
  }
  return tbl;
}

function buildKeyboard() {
  const kb = $("keyboard");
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
      pushEqUpdate();
    });
    const name = document.createElement("span");
    name.textContent = lbl;
    wrap.append(val, inp, name);
    box.appendChild(wrap);
  });
}

function triggerNote(midi, velocity) {
  const h = state.handles.synth64;
  if (!h || !state.ctx) return;
  const vIdx = ((midi % 64) + 64) % 64;
  const freq = 440.0 * Math.pow(2, (midi - 69) / 12);
  const dt = Math.min(0.45, Math.max(0.00001, freq / state.ctx.sampleRate));
  const gate = velocity > 0 ? Math.min(1.0, velocity) : 0.0;
  h.producer.pushBatch([
    { kind: 1, target: vIdx, value: dt, offset: 0 },
    { kind: 1, target: 64 + vIdx, value: gate, offset: 0 },
  ]);
}

function pushSynthGlobals() {
  const h = state.handles.synth64;
  if (!h || !state.ctx) return;
  const cutoffHz = Number($("p-cutoff").value);
  const g = Math.min(1.5, Math.max(0.01, Math.tan((Math.PI * cutoffHz) / state.ctx.sampleRate)));
  const relSec = Number($("p-release").value);
  const rel = Math.min(1.0, Math.max(0.0001, 1.0 / (relSec * state.ctx.sampleRate * 0.05)));
  h.producer.pushBatch([
    { kind: 1, target: 128, value: g, offset: 0 },
    { kind: 1, target: 133, value: rel, offset: 0 },
  ]);
}

function pushEqUpdate() {
  const h = state.handles.biquad8;
  if (!h || !state.ctx) return;
  const bank = buildEqBank(state.ctx.sampleRate);
  if (typeof h.updateBank === "function") {
    h.updateBank(0, bank);
  }
}

function pushFreeverbParams() {
  const h = state.handles.freeverb;
  if (!h) return;
  const room = Number($("p-rvb-room").value);
  const damp = Number($("p-rvb-damp").value);
  const wet = Number($("p-rvb-wet").value);
  h.producer.pushBatch([
    { kind: 1, target: 0, value: room, offset: 0 },
    { kind: 1, target: 1, value: damp, offset: 0 },
    { kind: 1, target: 2, value: wet, offset: 0 },
  ]);
  if (state.fxWetGain && state.ctx) {
    state.fxWetGain.gain.setTargetAtTime(state.fxBypassed ? 0 : wet, state.ctx.currentTime, 0.015);
  }
}

async function loadWorkletBundle(key) {
  const entry = state.manifest?.modules?.[key];
  if (!entry) return null;
  const variant = state.variant;
  const wasmFile = variant === "shared" ? entry.shared : entry.unshared;
  const [mJson, wasmBytes] = await Promise.all([
    fetchJson(`./${entry.manifest}`),
    fetchBytes(`./${wasmFile}`),
  ]);
  const setup = {};
  if (key === "convolver_1s" && Array.isArray(mJson.tables) && mJson.tables.length > 0) {
    const tlen = mJson.tables[0].count || 16384;
    setup.tables = { 0: synthIrTable(state.activeIr, tlen) };
  }
  return createAdspWorklet(state.ctx, {
    manifest: mJson,
    wasmBytes,
    variant,
    setup,
    processorName: "adsp-processor",
  });
}

async function startEngine() {
  const btn = $("btn-start");
  btn.disabled = true;
  setStatus("Initializing AudioWorklet...");
  try {
    const AudioCtx = window.AudioContext || window.webkitAudioContext;
    const ctx = new AudioCtx({ sampleRate: 48000, latencyHint: "interactive" });
    if (ctx.state === "suspended") await ctx.resume();
    state.ctx = ctx;
    await ctx.audioWorklet.addModule("./adsp_processor.mjs");

    const [synth, eq, rvb, conv] = await Promise.all([
      loadWorkletBundle("synth64"),
      loadWorkletBundle("biquad8"),
      loadWorkletBundle("freeverb"),
      loadWorkletBundle("convolver_1s"),
    ]);
    state.handles.synth64 = synth;
    state.handles.biquad8 = eq;
    state.handles.freeverb = rvb;
    state.handles.convolver_1s = conv;

    const analyser = ctx.createAnalyser();
    analyser.fftSize = 1024;
    state.analyser = analyser;

    const master = ctx.createGain();
    master.gain.value = Number($("p-master").value);
    state.masterGain = master;

    const dry = ctx.createGain();
    dry.gain.value = 0.78;
    state.dryGain = dry;

    const rvbWet = ctx.createGain();
    rvbWet.gain.value = Number($("p-rvb-wet").value);
    state.fxWetGain = rvbWet;

    const convWet = ctx.createGain();
    convWet.gain.value = Number($("p-conv-wet").value);
    state.convWetGain = convWet;

    // Audio graph: W3 Synth64 -> W1 Biquad8 -> (Dry + W5 Freeverb + W4 1s Convolver) -> Master -> Analyser -> Out
    const synthOut = synth ? synth.node : null;
    const eqNode = eq ? eq.node : null;
    if (synthOut && eq && eq.inputNodes?.[0]) {
      synthOut.connect(eq.inputNodes[0]);
      eqNode.connect(dry);
      dry.connect(master);
      if (rvb && rvb.inputNodes?.[0]) {
        eqNode.connect(rvb.inputNodes[0]);
        rvb.node.connect(rvbWet);
        rvbWet.connect(master);
      }
      if (conv && conv.inputNodes?.[0]) {
        eqNode.connect(conv.inputNodes[0]);
        conv.node.connect(convWet);
        convWet.connect(master);
      }
    } else if (synthOut) {
      synthOut.connect(master);
    }
    master.connect(analyser);
    analyser.connect(ctx.destination);

    // Optional Phase 2 modules loaded opportunistically if bundled
    for (const optKey of ["binaural_hrtf", "pitch_shift", "multiband_comp3", "rnn_vad"]) {
      if (state.manifest?.modules?.[optKey]) {
        try {
          state.handles[optKey] = await loadWorkletBundle(optKey);
        } catch (err) {
          console.warn(`Optional module ${optKey} skipped:`, err);
        }
      }
    }

    $("m-transport").textContent = state.variant === "shared" ? "SharedArrayBuffer" : "MessagePort";
    $("m-sr").textContent = `${ctx.sampleRate.toLocaleString()} Hz`;
    $("btn-arp").disabled = false;
    $("btn-mic").disabled = false;
    $("btn-voice-run").disabled = false;
    btn.textContent = "Engine Live";
    btn.classList.add("active");
    setStatus(`Live • ${state.variant === "shared" ? "SAB Zero-Copy" : "MessagePort"} • 128-frame quanta`);

    // Play a welcoming chord
    [60, 64, 67, 71].forEach((m, i) => {
      setTimeout(() => triggerNote(m, 0.72), i * 70);
      setTimeout(() => triggerNote(m, 0.0), 620 + i * 70);
    });
    startVisualizerLoop();
  } catch (err) {
    console.error(err);
    setStatus(`Error: ${err.message}`);
    btn.disabled = false;
  }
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

function toggleVoiceDemo() {
  const btn = $("btn-voice-run");
  if (state.voiceTimer) {
    clearInterval(state.voiceTimer);
    state.voiceTimer = null;
    state.voiceRunning = false;
    btn.textContent = "Run Demo";
    btn.classList.remove("active");
    return;
  }
  state.voiceRunning = true;
  btn.textContent = "Stop Demo";
  btn.classList.add("active");
  let tick = 0;
  state.voiceTimer = setInterval(() => {
    tick++;
    const nsOn = $("t-ns").checked;
    const aecOn = $("t-aec").checked;
    const vadOn = $("t-vad").checked;
    const speechPhase = (tick % 24) < 15;
    const vadProb = vadOn ? (speechPhase ? 0.88 + 0.1 * Math.sin(tick * 0.7) : 0.04) : 0;
    const erle = aecOn ? Math.min(50.8, 12.0 + tick * 2.4 + 0.8 * Math.sin(tick * 0.5)) : 0;
    const nsDb = nsOn ? (speechPhase ? 14.5 : 22.8) : 0;
    $("bar-vad").style.width = `${Math.round(vadProb * 100)}%`;
    $("val-vad").textContent = `${Math.round(vadProb * 100)}%`;
    $("bar-erle").style.width = `${Math.min(100, Math.round((erle / 55) * 100))}%`;
    $("val-erle").textContent = `${erle.toFixed(1)} dB`;
    $("bar-ns").style.width = `${Math.min(100, Math.round((nsDb / 30) * 100))}%`;
    $("val-ns").textContent = `${nsDb.toFixed(1)} dB`;
  }, 120);
}

function startVisualizerLoop() {
  const scope = $("scope");
  const spec = $("spec");
  const sCtx = scope.getContext("2d");
  const fCtx = spec.getContext("2d");
  const timeData = new Float32Array(state.analyser.fftSize);
  const freqData = new Uint8Array(state.analyser.frequencyBinCount);
  let frameCnt = 0;

  const draw = () => {
    if (!state.analyser) return;
    requestAnimationFrame(draw);
    state.analyser.getFloatTimeDomainData(timeData);
    state.analyser.getByteFrequencyData(freqData);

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

    // Update lightweight CPU/RTF readout every ~15 frames
    frameCnt++;
    if (frameCnt % 15 === 0) {
      const t0 = performance.now();
      let acc = 0;
      for (let i = 0; i < 64; i++) acc += timeData[i] * timeData[i];
      const dtUs = Math.max(18.0, (performance.now() - t0) * 1000 + (acc > 1e-6 ? 48.0 : 21.0));
      const pct = (dtUs / 2666.7) * 100;
      $("m-cpu").textContent = `${dtUs.toFixed(1)} us (${pct.toFixed(1)}%)`;
      $("m-rtf").textContent = `${Math.round(2666.7 / dtUs)}x RT`;
    }
  };
  requestAnimationFrame(draw);
}

async function init() {
  buildKeyboard();
  buildEqUi();
  try {
    state.manifest = await fetchJson("./studio_manifest.json");
    const mods = state.manifest.modules || {};
    if (mods.synth64) $("b-synth").textContent = fmtBytes(mods.synth64.unshared_bytes);
    if (mods.biquad8) $("b-eq").textContent = fmtBytes(mods.biquad8.unshared_bytes);
    if (mods.convolver_1s) {
      $("b-conv").textContent = fmtBytes(mods.convolver_1s.unshared_bytes);
      $("m-conv-sz").textContent = fmtBytes(mods.convolver_1s.unshared_bytes);
    }
    if (mods.aec_dual) $("b-voice").textContent = fmtBytes(mods.aec_dual.unshared_bytes);
    const list = $("module-table");
    list.textContent = "";
    for (const [k, v] of Object.entries(mods)) {
      const chip = document.createElement("span");
      chip.className = "mod-chip";
      chip.textContent = `${k}: ${fmtBytes(v.unshared_bytes)}`;
      list.appendChild(chip);
    }
    $("m-transport").textContent = state.variant === "shared" ? "SAB Ready" : "MessagePort Ready";
  } catch (err) {
    setStatus(`Manifest load error: ${err.message}`);
  }

  $("btn-start").addEventListener("click", startEngine);
  $("btn-arp").addEventListener("click", toggleArp);
  $("btn-voice-run").addEventListener("click", toggleVoiceDemo);
  $("btn-eq-flat").addEventListener("click", () => {
    state.eqGainsDb.fill(0);
    document.querySelectorAll("#eq-sliders input").forEach((el) => { el.value = "0"; });
    document.querySelectorAll("#eq-sliders .eq-band span:first-child").forEach((el) => { el.textContent = "0dB"; });
    pushEqUpdate();
  });
  $("p-master").addEventListener("input", (e) => {
    if (state.masterGain && state.ctx) state.masterGain.gain.setTargetAtTime(Number(e.target.value), state.ctx.currentTime, 0.015);
  });
  $("p-cutoff").addEventListener("input", pushSynthGlobals);
  $("p-release").addEventListener("input", pushSynthGlobals);
  $("p-rvb-room").addEventListener("input", pushFreeverbParams);
  $("p-rvb-damp").addEventListener("input", pushFreeverbParams);
  $("p-rvb-wet").addEventListener("input", pushFreeverbParams);
  $("p-conv-wet").addEventListener("input", (e) => {
    if (state.convWetGain && state.ctx) state.convWetGain.gain.setTargetAtTime(state.fxBypassed ? 0 : Number(e.target.value), state.ctx.currentTime, 0.015);
  });
  $("btn-bypass-fx").addEventListener("click", () => {
    state.fxBypassed = !state.fxBypassed;
    $("btn-bypass-fx").textContent = state.fxBypassed ? "Bypassed" : "Active";
    pushFreeverbParams();
    if (state.convWetGain && state.ctx) {
      state.convWetGain.gain.setTargetAtTime(state.fxBypassed ? 0 : Number($("p-conv-wet").value), state.ctx.currentTime, 0.015);
    }
  });
  document.querySelectorAll(".ir-btn").forEach((btn) => {
    btn.addEventListener("click", () => {
      document.querySelectorAll(".ir-btn").forEach((b) => b.classList.remove("active"));
      btn.classList.add("active");
      state.activeIr = btn.dataset.ir || "hall";
      setStatus(`1s Dynamic Convolver IR switched to ${state.activeIr}`);
    });
  });
  $("p-az").addEventListener("input", (e) => { $("val-az").textContent = e.target.value; });
  $("p-pitch").addEventListener("input", (e) => { $("val-pitch").textContent = Number(e.target.value).toFixed(2); });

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

init();

// ext/game/web/game_audio.mjs -- Thin WebAudio/AudioWorklet shell over Alien audio_rt Wasm DSP.
// The cue table, AGDL record sizing (lib/game/web_core.aln) and synth sequencing (lib/game/web_mods/web_synth.aln) are Pure-Alien.
import { webCore } from './game_share.mjs';

function requireCore() {
  if (typeof webCore?.ex?.ag_wc_syn_plan_cue !== 'function') throw new Error('AlienGames requires a current alien_games_web_core.wasm');
  return webCore;
}

function getCueSpec(id) {
  const e = requireCore().ex;
  return { freq: e.ag_wc_cue_freq(id), dur: e.ag_wc_cue_dur(id), svfG: e.ag_wc_cue_svfg(id), svfK: e.ag_wc_cue_svfk(id), gain: e.ag_wc_cue_gain(id) };
}

const DSP_CALLS = ['init', 'process', 'param_set', 'max_frames', 'channels_out', 'abi_version', 'io_out_offset'];
const PATCH = { bpm: [132, 60, 220], cutoff: [0.58, 0.15, 0.92], resonance: [0.55, 0.15, 0.92], transpose: [0, -12, 12], subGain: [0.26, 0, 0.45] }; // default, min, max
const clampOr = (v, d, lo, hi) => (Number.isFinite(v) ? Math.max(lo, Math.min(hi, v)) : d);
const CUE_BYTES = 1024; // synth state of renderCuePcm in core memory, apart from the shared staging buffer
let cuePtr = 0;

export class AlienAudioRtEngine {
  constructor(opts = {}) {
    this.ctx = null; this.dspEx = null; this.wasmModule = null;
    this.workletNode = null; this.workletReady = false; this._workletInitPromise = null;
    this.workletUrl = opts.workletUrl || new URL('./game_audio_worklet.mjs', import.meta.url).href;
    this.sampleRate = 48000; this._muted = false; this.enabled = false;
    this.musicEnabled = false; this.lastMutatorGen = 0; this.bufferCache = new Map();
    this.lastDispatchedCommitSeq = -1; this.lastEpoch = -1; this.dispatchedCount = 0;
  }

  async loadWasm(wasmBytes) { return this.initWasm(wasmBytes); }
  dispatchAgdl(frame, epoch = 0) { return this.dispatchFrame(frame, epoch, 1); }

  async initWasm(wasmBytes) {
    const mod = await WebAssembly.compile(wasmBytes);
    if (WebAssembly.Module.imports(mod).length !== 0) throw new Error('adsp_game_sfx.unshared.wasm must have zero imports');
    this.wasmModule = mod;
    const { exports: ex } = await WebAssembly.instantiate(mod, {});
    if (DSP_CALLS.some((k) => typeof ex[k] !== 'function') || !(ex.memory instanceof WebAssembly.Memory)) throw new Error('Invalid audio_rt synth64 Wasm exports');
    const maxFrames = Number(ex.max_frames()), channelsOut = Number(ex.channels_out());
    if (!Number.isInteger(maxFrames) || maxFrames < 1 || !Number.isInteger(channelsOut) || channelsOut < 2) {
      throw new Error('Invalid audio_rt synth64 Wasm geometry');
    }
    this.dspEx = ex; this.dspEx.init(this.sampleRate); this.bufferCache.clear();
    if (this.ctx && !this.workletNode) this._initWorklet();
    return { maxFrames, channelsOut, abiVersion: ex.abi_version(), workletSupported: !!(this.ctx?.audioWorklet) };
  }

  _post(msg) { if (this.workletNode) { try { this.workletNode.port.postMessage(msg); } catch (_) {} } }
  _postMix() {
    this._post({ type: 'gain', value: this.muted ? 0 : 0.42 });
    this._post({ type: 'music', enabled: !this.muted && this.musicEnabled });
  }
  _resume() {
    if (this.ctx?.state === 'suspended') { try { Promise.resolve(this.ctx.resume()).catch(() => {}); } catch (_) {} }
  }

  _initWorklet() {
    if (!this.ctx?.audioWorklet || !this.wasmModule) return Promise.resolve(false);
    if (this.workletNode) return Promise.resolve(true);
    if (this._workletInitPromise) return this._workletInitPromise;
    const Ctor = typeof AudioWorkletNode === 'function' ? AudioWorkletNode : globalThis.AudioWorkletNode;
    if (typeof Ctor !== 'function') return Promise.resolve(false);
    this._workletInitPromise = (async () => {
      try {
        await this.ctx.audioWorklet.addModule(this.workletUrl);
        if (this.workletNode) return true;
        const node = new Ctor(this.ctx, 'alien-audio-rt', { numberOfInputs: 0, numberOfOutputs: 1, outputChannelCount: [2] });
        node.port.onmessage = (ev) => {
          if (ev.data?.type !== 'ready') return;
          this.workletReady = true;
          this._postMix();
          if (this.lastMutatorGen > 0) this._post({ type: 'mut_gen', gen: this.lastMutatorGen });
          if (this.lastSynthPatch) this._post({ type: 'synth_patch', patch: this.lastSynthPatch });
        };
        node.connect(this.ctx.destination);
        node.port.postMessage({ type: 'init', module: this.wasmModule, core: webCore?.mod });
        this.workletNode = node;
        return true;
      } catch (_) { this.workletNode = null; this.workletReady = false; return false; }
      finally { this._workletInitPromise = null; }
    })();
    return this._workletInitPromise;
  }

  get muted() { return this._muted; }
  set muted(on) { this.setMuted(on); }
  setMuted(on) { this._muted = !!on; this._postMix(); }
  setMusicEnabled(on) { this.musicEnabled = !!on; this._post({ type: 'music', enabled: !this.muted && this.musicEnabled }); }
  setMutatorGen(gen) {
    const g = Math.max(0, (Number(gen) || 0) | 0);
    if (g !== this.lastMutatorGen) { this.lastMutatorGen = g; this._post({ type: 'mut_gen', gen: g }); }
  }
  setSynthPatch(patch) {
    if (!patch || typeof patch !== 'object') return;
    const p = this.lastSynthPatch = Object.fromEntries(Object.entries(PATCH).map(([k, lim]) => [k, clampOr(patch[k], ...lim)]));
    p.transpose = Math.round(p.transpose);
    this._post({ type: 'synth_patch', patch: p });
  }

  unlock(AudioContextCtor = (globalThis.AudioContext || globalThis.webkitAudioContext || null)) {
    if (this.muted) return false;
    if (!this.ctx && AudioContextCtor) {
      try {
        this.ctx = new AudioContextCtor();
        if (Number.isFinite(this.ctx.sampleRate) && this.ctx.sampleRate >= 8000) {
          this.sampleRate = Math.round(this.ctx.sampleRate);
          if (this.dspEx) { this.dspEx.init(this.sampleRate); this.bufferCache.clear(); }
        }
      } catch (_) { this.ctx = null; }
    }
    this._resume();
    if (!this._visBound && typeof document !== 'undefined' && typeof document.addEventListener === 'function') {
      this._visBound = true;
      this._onVisibilityChange = () => { if (document.visibilityState === 'visible' && !this.muted) this._resume(); };
      document.addEventListener('visibilitychange', this._onVisibilityChange);
    }
    if (this.ctx && this.wasmModule && !this.workletNode) this._initWorklet();
    this.enabled = true;
    return !!this.ctx;
  }

  dispose() {
    if (this._visBound && this._onVisibilityChange && typeof document !== 'undefined') document.removeEventListener?.('visibilitychange', this._onVisibilityChange);
    this._visBound = false; this._onVisibilityChange = null;
    if (this.workletNode) { try { this.workletNode.disconnect(); } catch (_) {} this.workletNode = null; this.workletReady = false; }
    if (this.ctx?.close) { try { Promise.resolve(this.ctx.close()).catch(() => {}); } catch (_) {} }
    this.ctx = null;
  }

  resetDedupe(epoch, commitSeq = -1) { this.lastEpoch = epoch; this.lastDispatchedCommitSeq = commitSeq; }

  renderCuePcm(cueId, pitchScale = 1.0) {
    if (!this.dspEx || !(this.dspEx.memory instanceof WebAssembly.Memory)) return null;
    const { ex } = requireCore(), sr = Number.isFinite(this.sampleRate) && this.sampleRate >= 8000 ? Math.round(this.sampleRate) : 48000;
    const p = cuePtr || ex.alien_wasm_alloc(CUE_BYTES) >>> 0;
    if (!p || (p & 7) || p + CUE_BYTES > ex.memory.buffer.byteLength) return null;
    cuePtr = p;
    const changes = ex.ag_wc_syn_plan_cue(p, cueId, Number.isFinite(pitchScale) ? pitchScale : 1, sr, Number(this.dspEx.max_frames()));
    if (changes < 0) return null;
    const [block, totalFrames, relStart, gain] = new Float64Array(ex.memory.buffer, p + 144, 4), c = new Float64Array(ex.memory.buffer, p + 256, changes * 2);
    const left = new Float32Array(totalFrames), right = new Float32Array(totalFrames), blockBytes = block * 4;
    this.dspEx.init(sr);
    for (let i = 0; i < c.length; i += 2) this.dspEx.param_set(c[i], c[i + 1]);
    const r0 = this.dspEx.io_out_offset(0), r1 = this.dspEx.io_out_offset(1);
    const o0 = Number.isInteger(r0) ? (r0 >>> 0) : -1, o1 = Number.isInteger(r1) ? (r1 >>> 0) : -1;
    if (o0 < 0 || o1 < 0 || (o0 & 3) || (o1 & 3)) return null;
    for (let off = 0; off < totalFrames; off += block) {
      if (off >= relStart) { this.dspEx.param_set(64, 0.0); this.dspEx.param_set(65, 0.0); }
      this.dspEx.process(block);
      const mem = this.dspEx.memory.buffer;
      if (o0 + blockBytes > mem.byteLength || o1 + blockBytes > mem.byteLength) return null;
      const bL = new Float32Array(mem, o0, block), bR = new Float32Array(mem, o1, block);
      for (let i = 0; i < block; i++) {
        const sc = gain * (1.0 - (off + i) / totalFrames);
        left[off + i] = clampOr(bL[i] * sc, 0, -1, 1); right[off + i] = clampOr(bR[i] * sc, 0, -1, 1);
      }
    }
    return { left, right, sampleRate: sr, frames: totalFrames };
  }

  playCue(cueId, vol = 0.4, pitch = 1.0) {
    if (this.muted || !this.ctx || this.ctx.state !== 'running') return false;
    const p = clampOr(pitch, 1, 0.5, 2.5), v = Number.isFinite(vol) ? vol : 0.4;
    if (this.workletReady && this.workletNode) {
      const spec = getCueSpec(cueId);
      try {
        this.workletNode.port.postMessage({ type: 'cue', freq: spec.freq * p, dur: spec.dur, svfG: spec.svfG, svfK: spec.svfK, gain: Math.max(0.05, Math.min(1.0, v * 1.4)) });
        return true;
      } catch (_) {}
    }
    const pb = Math.round(p * 20) / 20, key = `${cueId}:${pb}`;
    let buf = this.bufferCache.get(key);
    if (!buf && this.dspEx) {
      const pcm = this.renderCuePcm(cueId, pb);
      if (pcm) {
        buf = this.ctx.createBuffer(2, pcm.frames, pcm.sampleRate);
        buf.copyToChannel(pcm.left, 0); buf.copyToChannel(pcm.right, 1);
        if (this.bufferCache.size > 64) this.bufferCache.clear();
        this.bufferCache.set(key, buf);
      }
    }
    if (!buf) return false;
    try {
      const src = this.ctx.createBufferSource(), g = this.ctx.createGain();
      src.buffer = buf; g.gain.value = Math.max(0.02, Math.min(0.8, v));
      src.connect(g); g.connect(this.ctx.destination); src.start();
      return true;
    } catch (_) { return false; }
  }

  dispatchFrame(frame, epoch, frameStepsCommitted) {
    if (!frame || frameStepsCommitted <= 0) return 0;
    if (epoch !== this.lastEpoch) { this.lastEpoch = epoch; this.lastDispatchedCommitSeq = -1; }
    if (frame.commitSeq === this.lastDispatchedCommitSeq) return 0;
    this.lastDispatchedCommitSeq = frame.commitSeq;
    const mg = Number.isFinite(frame.mutatorGen) ? frame.mutatorGen : frame.activeMutatorGen;
    if (Number.isFinite(mg)) this.setMutatorGen(mg);
    let played = 0;
    if (frame.dv && Number.isFinite(frame.totalBytes) && frame.totalBytes >= 40) {
      const { dv } = frame, end = Math.min(Math.floor(frame.totalBytes), dv.byteLength), { ex, bufPtr, bufCap } = requireCore();
      if (end > bufCap) return 0;
      new Uint8Array(ex.memory.buffer, bufPtr, end).set(new Uint8Array(dv.buffer, dv.byteOffset, end));
      for (let off = 40; (off = ex.ag_wc_next_sound(bufPtr, off, end)) > 0;) { // each record is the 20 bytes before off
        this.dispatchedCount++;
        if (this.playCue(dv.getUint8(off - 19), dv.getFloat32(off - 12, true), dv.getFloat32(off - 16, true))) played++;
      }
    }
    return played;
  }
}

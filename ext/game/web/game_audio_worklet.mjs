// ext/game/web/game_audio_worklet.mjs -- Thin AudioWorkletProcessor shell over Alien's zero-import audio_rt synth64 Wasm kernel.
const ARP_BASE = [110.0, 130.81, 164.81, 196.0, 220.0, 196.0, 164.81, 146.83];
const ARP_OVERDRIVE = [146.83, 174.61, 220.0, 261.63, 293.66, 329.63, 261.63, 220.0];
const cl = (v, d, lo, hi) => (typeof v === 'number' && Number.isFinite(v) ? Math.max(lo, Math.min(hi, v)) : d);
function zeroOut(chL, chR) { chL.fill(0); if (chR !== chL) chR.fill(0); return true; }

class AlienAudioRtWorkletProcessor extends AudioWorkletProcessor {
  constructor() {
    super();
    this.ex = null; this.ready = false;
    this.sr = typeof sampleRate === 'number' && sampleRate >= 8000 ? sampleRate : 48000;
    this.voiceTtl = new Int32Array(16); this.shimmerTtl = 0; this.nextVoice = 0;
    this.musicEnabled = false; this.mutGen = 0; this.arpStep = 0; this.arpSamplesLeft = 0;
    this.masterGain = 0.42; this.patchBpm = 0; this.patchCutoff = 0;
    this.patchRes = 0.55; this.patchTranspose = 0; this.patchSubGain = 0.26;
    this.port.onmessage = async ({ data: m }) => {
      if (!m || typeof m !== 'object') return;
      if (m.type === 'init' && m.module instanceof WebAssembly.Module) {
        try {
          if (WebAssembly.Module.imports(m.module).length !== 0) return;
          const { exports: ex } = await WebAssembly.instantiate(m.module, {});
          if (typeof ex.init !== 'function' || typeof ex.process !== 'function' || typeof ex.param_set !== 'function' ||
              typeof ex.io_out_offset !== 'function' || typeof ex.max_frames !== 'function' ||
              !(ex.memory instanceof WebAssembly.Memory)) return;
          ex.init(this.sr);
          ex.param_set(128, 0.48); ex.param_set(129, 0.55); ex.param_set(130, 0.06);
          ex.param_set(131, 0.02); ex.param_set(132, 0.50); ex.param_set(133, 0.06);
          this.ex = ex; this.ready = true;
          this.port.postMessage({ type: 'ready', sampleRate: this.sr });
        } catch (err) { this.port.postMessage({ type: 'error', message: String(err) }); }
      } else if (m.type === 'cue' && this.ready && this.ex) {
        const freq = Math.max(55, Math.min(4000, Number(m.freq) || 330));
        const dur = Math.max(0.04, Math.min(0.8, Number(m.dur) || 0.14));
        const gain = Math.max(0.05, Math.min(1.0, Number(m.gain) || 0.5));
        const v = this.nextVoice; this.nextVoice = (v + 2) & 14;
        this.ex.param_set(128, Math.max(0.15, Math.min(0.92, Number(m.svfG) || 0.5)));
        this.ex.param_set(129, Math.max(0.2, Math.min(0.95, Number(m.svfK) || 0.55)));
        this.ex.param_set(v, Math.min(0.45, freq / this.sr)); this.ex.param_set(64 + v, gain);
        this.ex.param_set(v + 1, Math.min(0.45, (freq * 1.498) / this.sr)); this.ex.param_set(65 + v, gain * 0.45);
        this.voiceTtl[v] = this.voiceTtl[v + 1] = Math.max(128, Math.round(dur * this.sr));
      } else if (m.type === 'music') {
        this.musicEnabled = !!m.enabled;
        if (!this.musicEnabled && this.ex) { this.ex.param_set(80, 0.0); this.ex.param_set(81, 0.0); }
      } else if (m.type === 'mut_gen') {
        const g = Math.max(0, (Number(m.gen) || 0) | 0);
        if (g !== this.mutGen) {
          this.mutGen = g;
          if (this.ex && g > 0) {
            this.ex.param_set(128, 0.82); this.ex.param_set(129, 0.35);
            this.ex.param_set(18, Math.min(0.45, 523.25 / this.sr)); this.ex.param_set(82, 0.42);
            this.ex.param_set(19, Math.min(0.45, 783.99 / this.sr)); this.ex.param_set(83, 0.34);
            this.shimmerTtl = Math.max(128, Math.round(0.22 * this.sr));
          }
        }
      } else if (m.type === 'gain') {
        const gv = Number(m.value); this.masterGain = Number.isFinite(gv) ? Math.max(0, Math.min(0.9, gv)) : 0.42;
      } else if (m.type === 'synth_patch' && m.patch && typeof m.patch === 'object') {
        const p = m.patch;
        if (typeof p.bpm === 'number' && Number.isFinite(p.bpm)) this.patchBpm = cl(p.bpm, 0, 60, 220);
        if (typeof p.cutoff === 'number' && Number.isFinite(p.cutoff)) this.patchCutoff = cl(p.cutoff, 0, 0.15, 0.92);
        if (typeof p.resonance === 'number' && Number.isFinite(p.resonance)) this.patchRes = cl(p.resonance, 0.55, 0.15, 0.92);
        if (typeof p.transpose === 'number' && Number.isFinite(p.transpose)) this.patchTranspose = Math.round(cl(p.transpose, 0, -12, 12));
        if (typeof p.subGain === 'number' && Number.isFinite(p.subGain)) this.patchSubGain = cl(p.subGain, 0.26, 0, 0.45);
        if (this.ex && this.patchCutoff > 0) { this.ex.param_set(128, this.patchCutoff); this.ex.param_set(129, this.patchRes); }
      }
    };
  }

  process(_inputs, outputs) {
    const out = outputs[0]; if (!out?.length) return true;
    const chL = out[0], chR = out[1] || chL, frames = chL.length;
    if (!this.ready || !this.ex) return zeroOut(chL, chR);
    for (let v = 0; v < 16; v++) {
      if (this.voiceTtl[v] > 0 && (this.voiceTtl[v] -= frames) <= 0) { this.voiceTtl[v] = 0; this.ex.param_set(64 + v, 0.0); }
    }
    if (this.shimmerTtl > 0 && (this.shimmerTtl -= frames) <= 0) { this.shimmerTtl = 0; this.ex.param_set(82, 0.0); this.ex.param_set(83, 0.0); }
    if (this.musicEnabled && (this.arpSamplesLeft -= frames) <= 0) {
      const notes = this.mutGen > 0 ? ARP_OVERDRIVE : ARP_BASE;
      const bpm = this.patchBpm > 0 ? this.patchBpm : (this.mutGen > 0 ? 148 : 118);
      this.arpSamplesLeft = Math.round((this.sr * 60) / (bpm * 2));
      const f = notes[this.arpStep % notes.length] * Math.pow(2, this.patchTranspose / 12);
      this.arpStep = (this.arpStep + 1) & 1023;
      this.ex.param_set(128, this.patchCutoff > 0 ? this.patchCutoff : (this.mutGen > 0 ? 0.68 : 0.44));
      this.ex.param_set(129, this.patchRes);
      this.ex.param_set(16, Math.min(0.45, f / this.sr)); this.ex.param_set(80, 0.22);
      this.ex.param_set(17, Math.min(0.45, (f * 0.5) / this.sr)); this.ex.param_set(81, this.patchSubGain);
    }
    const rawMax = Number(this.ex.max_frames());
    if (!Number.isInteger(rawMax) || rawMax < 1) return zeroOut(chL, chR);
    const block = Math.max(1, Math.min(frames, rawMax));
    const r0 = this.ex.io_out_offset(0), r1 = this.ex.io_out_offset(1);
    const o0 = Number.isInteger(r0) ? (r0 >>> 0) : -1, o1 = Number.isInteger(r1) ? (r1 >>> 0) : -1;
    if (o0 < 0 || o1 < 0 || (o0 & 3) || (o1 & 3)) return zeroOut(chL, chR);
    const g = this.masterGain;
    for (let off = 0; off < frames; off += block) {
      const n = Math.min(block, frames - off);
      this.ex.process(n);
      const mem = this.ex.memory.buffer;
      if (o0 + n * 4 > mem.byteLength || o1 + n * 4 > mem.byteLength) return zeroOut(chL, chR);
      const bL = new Float32Array(mem, o0, n), bR = new Float32Array(mem, o1, n);
      for (let i = 0; i < n; i++) {
        chL[off + i] = Number.isFinite(bL[i]) ? Math.max(-1, Math.min(1, bL[i] * g)) : 0;
        if (chR !== chL) chR[off + i] = Number.isFinite(bR[i]) ? Math.max(-1, Math.min(1, bR[i] * g)) : 0;
      }
    }
    return true;
  }
}

registerProcessor('alien-audio-rt', AlienAudioRtWorkletProcessor);

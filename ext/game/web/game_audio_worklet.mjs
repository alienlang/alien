// ext/game/web/game_audio_worklet.mjs -- Thin AudioWorkletProcessor shell over Alien's zero-import audio_rt synth64 Wasm
// kernel. Cue voices, patches, the mutator shimmer and the arpeggio are sequenced by lib/game/web_mods/web_synth.aln (web core).
const SEQ_BYTES = 1024, SEQ_CHANGES = 256; // sequencer state size and offset of its parameter changes
function zeroOut(chL, chR) { chL.fill(0); if (chR !== chL) chR.fill(0); return true; }

class AlienAudioRtWorkletProcessor extends AudioWorkletProcessor {
  constructor() {
    super();
    this.ex = null; this.core = null; this.seq = 0; this.ready = false; this.masterGain = 0.42;
    this.sr = typeof sampleRate === 'number' && sampleRate >= 8000 ? sampleRate : 48000;
    this.port.onmessage = async ({ data: m }) => {
      if (!m || typeof m !== 'object') return;
      const { core, seq } = this;
      if (m.type === 'init' && m.module instanceof WebAssembly.Module) {
        try {
          for (const mod of [m.module, m.core]) if (WebAssembly.Module.imports(mod).length !== 0) return;
          const { exports: ex } = await WebAssembly.instantiate(m.module, {});
          if (typeof ex.init !== 'function' || typeof ex.process !== 'function' || typeof ex.param_set !== 'function' ||
              typeof ex.io_out_offset !== 'function' || typeof ex.max_frames !== 'function' ||
              !(ex.memory instanceof WebAssembly.Memory)) return;
          this.core = (await WebAssembly.instantiate(m.core, {})).exports;
          this.core.alien_lib_init?.();
          const p = this.seq = this.core.alien_wasm_alloc(SEQ_BYTES) >>> 0;
          if (!p || (p & 7) || p + SEQ_BYTES > this.core.memory.buffer.byteLength) throw new Error('web core allocation failed');
          ex.init(this.sr); this.ex = ex;
          this._apply(this.core.ag_wc_syn_init(this.seq, this.sr)); this.ready = true;
          this.port.postMessage({ type: 'ready', sampleRate: this.sr });
        } catch (err) { this.port.postMessage({ type: 'error', message: String(err) }); }
      } else if (m.type === 'gain') {
        const gv = Number(m.value); this.masterGain = Number.isFinite(gv) ? Math.max(0, Math.min(0.9, gv)) : 0.42;
      } else if (!this.ready) return;
      else if (m.type === 'cue') this._apply(core.ag_wc_syn_cue(seq, m.freq, m.dur, m.svfG, m.svfK, m.gain));
      else if (m.type === 'music') this._apply(core.ag_wc_syn_music(seq, !!m.enabled));
      else if (m.type === 'mut_gen') this._apply(core.ag_wc_syn_mutator(seq, m.gen));
      else if (m.type === 'synth_patch' && m.patch) {
        const num = (v) => (typeof v === 'number' ? v : NaN), p = m.patch; // NaN keeps the old field
        this._apply(core.ag_wc_syn_patch(seq, num(p.bpm), num(p.cutoff), num(p.resonance), num(p.transpose), num(p.subGain)));
      }
    };
  }

  // Forward the n parameter changes the sequencer just listed to the synth kernel.
  _apply(n) {
    if (n <= 0) return;
    const c = new Float64Array(this.core.memory.buffer, this.seq + SEQ_CHANGES, n * 2);
    for (let i = 0; i < c.length; i += 2) this.ex.param_set(c[i], c[i + 1]);
  }

  process(_inputs, outputs) {
    const out = outputs[0]; if (!out?.length) return true;
    const chL = out[0], chR = out[1] || chL, frames = chL.length;
    if (!this.ready || !this.ex) return zeroOut(chL, chR);
    this._apply(this.core.ag_wc_syn_tick(this.seq, frames));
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

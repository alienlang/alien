// examples/alien_os/desktop/web/desktop_adsp_processor.mjs -- Self-contained zero-dependency
// AudioWorkletProcessor for the compiled lib/audio_rt 1-in -> 18-out AlienOS Desktop Audio
// Monitor DSP module (alien_audio_dsp.unshared.wasm). Zero static/dynamic ES module dependencies.

const ADSP_ABI_VERSION = 1, ADSP_CHANS_IN = 1, ADSP_CHANS_OUT = 18, ADSP_QUANTUM = 128;
const BENCH_WINDOW_START = 12800, BENCH_WINDOW_QUANTA = 500, BENCH_TOTAL_FRAMES = 76800;

const finiteOrZero = (v) => (Number.isFinite(v) ? v : 0);
const safeZero = (view) => { try { if (view) view.fill(0); } catch (_) {} };
const scrubMem = (mem) => { try { if (mem?.buffer) new Uint8Array(mem.buffer).fill(0); } catch (_) {} };
const zeroOutputs = (outs) => { if (outs) for (let ch = 0; ch < outs.length; ch++) outs[ch]?.fill(0); };

function f32ViewAt(buf, off, errMsg) {
  if (off < 0 || (off & 3) !== 0 || off + ADSP_QUANTUM * 4 > buf.byteLength) throw new Error(errMsg);
  return new Float32Array(buf, off, ADSP_QUANTUM);
}

export function instantiateDesktopAdspWasm(wasmBytes, sampleRate) {
  const rate = sampleRate | 0;
  const mod = new WebAssembly.Module(wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes));
  const imps = WebAssembly.Module.imports(mod);
  if (imps.length !== 0) throw new Error(`adsp_wasm_imports_nonzero: ${imps.length}`);
  const ex = new WebAssembly.Instance(mod, {}).exports;
  if (!ex?.memory || typeof ex.process !== 'function' || typeof ex.init !== 'function') throw new Error('adsp_wasm_missing_exports');
  try {
    if (ex.abi_version() !== ADSP_ABI_VERSION) throw new Error(`adsp_abi_mismatch: ${ex.abi_version()}`);
    if (ex.channels_in() !== ADSP_CHANS_IN || ex.channels_out() !== ADSP_CHANS_OUT) throw new Error(`adsp_channels_mismatch: ${ex.channels_in()}->${ex.channels_out()}`);
    if (ex.max_frames() < ADSP_QUANTUM) throw new Error(`adsp_max_frames_too_small: ${ex.max_frames()}`);
    const initRc = ex.init(rate);
    if (initRc !== 0) throw new Error(`adsp_init_failed: rate=${rate} rc=${initRc}`);
    if (typeof ex.param_set === 'function') {
      const prc = ex.param_set(0, rate === 44100 ? 1.0 : 0.0);
      if (prc !== 0) throw new Error(`adsp_param_set_failed: rate=${rate} rc=${prc}`);
    }
    const buf = ex.memory.buffer, inOff = ex.io_in_offset(0);
    const inView = f32ViewAt(buf, inOff, `adsp_bad_io_in_offset: ${inOff}`);
    const outViews = Array.from({ length: ADSP_CHANS_OUT }, (_, ch) => {
      const off = ex.io_out_offset(ch);
      return f32ViewAt(buf, off, `adsp_bad_io_out_offset: ch=${ch} off=${off}`);
    });
    return { ex, inView, outViews, sampleRate: rate };
  } catch (err) {
    scrubMem(ex.memory);
    throw err;
  }
}

export class DesktopAdspMeterController {
  constructor(opts = {}) {
    Object.assign(this, {
      epoch: opts.epoch ?? 1, benchExhaustive: Boolean(opts.benchExhaustive),
      // Hard-coded normative benchmark window (never caller-overridable).
      benchWindowStart: BENCH_WINDOW_START, benchWindowQuanta: BENCH_WINDOW_QUANTA, benchTotalFrames: BENCH_TOTAL_FRAMES,
      retired: false, failed: false, latestBands: new Float32Array(ADSP_CHANS_OUT), wasm: null,
    });
    this._resetRuntimeState();
  }

  _resetRuntimeState() {
    Object.assign(this, {
      meterInFlight: 0, hasPendingSnapshot: false, nextSeq: 1, outstandingSeq: 0,
      fOrigin: -1, nextBenchQ: 0, windowDoneSent: false, lastEndFrame: -1, postedMessages: 0, coalescedDrops: 0,
    });
    this.latestBands.fill(0);
  }

  attachWasm(wasmBytes, sampleRate) {
    if (this.retired || this.failed) throw new Error(`adsp_attach_rejected: retired=${this.retired} failed=${this.failed}`);
    this.scrubState(); this._resetRuntimeState(); this.wasm = instantiateDesktopAdspWasm(wasmBytes, sampleRate);
  }
  scrubState() {
    this.latestBands.fill(0);
    if (this.wasm) { scrubMem(this.wasm.ex?.memory); safeZero(this.wasm.inView); if (this.wasm.outViews) for (const ov of this.wasm.outViews) safeZero(ov); this.wasm = null; }
    this.meterInFlight = 0; this.hasPendingSnapshot = false; this.outstandingSeq = 0;
  }
  _failAndScrub(outputChannels, postFn, detail) { zeroOutputs(outputChannels); this.failed = true; this.scrubState(); postFn({ type: 'dsp_error', epoch: this.epoch, detail: String(detail) }); return false; }
  _postSnapshot(postFn) {
    const seq = this.nextSeq++; this.outstandingSeq = seq; this.meterInFlight = 1; this.hasPendingSnapshot = false; this.postedMessages++;
    postFn({ type: 'meter_snapshot', epoch: this.epoch, seq, bands: Array.from(this.latestBands) });
  }

  onMessage(msg, postFn) {
    if (!msg || typeof msg !== 'object') return;
    if (msg.type === 'retire') {
      if (this.retired) return;
      this.retired = true; this.scrubState();
      postFn({ type: 'retire_ack', epoch: this.epoch });
    } else if (msg.type === 'meter_ack') {
      if (this.retired || this.failed || msg.epoch !== this.epoch || this.meterInFlight !== 1 || msg.seq !== this.outstandingSeq) return;
      this.meterInFlight = 0; this.outstandingSeq = 0;
      if (this.hasPendingSnapshot) this._postSnapshot(postFn);
    }
  }

  processQuantum(inputCh0, outputChannels, frameIndex, postFn) {
    if (this.retired || this.failed) { zeroOutputs(outputChannels); return false; }
    if (!this.wasm) { zeroOutputs(outputChannels); return true; }
    const { ex, inView, outViews } = this.wasm;
    if (inputCh0 && inputCh0.length > 0) {
      const m = Math.min(ADSP_QUANTUM, inputCh0.length);
      for (let i = 0; i < m; i++) inView[i] = finiteOrZero(inputCh0[i]);
      if (m < ADSP_QUANTUM) inView.fill(0, m);
    } else inView.fill(0);

    try {
      const rc = ex.process(ADSP_QUANTUM);
      if (rc !== 0) return this._failAndScrub(outputChannels, postFn, `process_rc=${rc}`);
      for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
        const ov = outViews[ch], dst = outputChannels?.[ch];
        this.latestBands[ch] = finiteOrZero(ov[ADSP_QUANTUM - 1]);
        if (dst) {
          const m = Math.min(dst.length, ADSP_QUANTUM);
          for (let i = 0; i < m; i++) dst[i] = finiteOrZero(ov[i]);
          if (m < dst.length) dst.fill(0, m);
        }
      }
      if (outputChannels) for (let ch = ADSP_CHANS_OUT; ch < outputChannels.length; ch++) outputChannels[ch]?.fill(0);
    } catch (err) {
      return this._failAndScrub(outputChannels, postFn, err?.message || err);
    }

    if (this.benchExhaustive) return this._emitBenchMeters(inView, outViews, frameIndex, outputChannels, postFn);
    if (this.meterInFlight === 0) this._postSnapshot(postFn);
    else { this.hasPendingSnapshot = true; this.coalescedDrops++; }
    return true;
  }

  _emitBenchMeters(inView, outViews, frameIndex, outputChannels, postFn) {
    if (!Number.isFinite(frameIndex) || frameIndex < 0) return this._failAndScrub(outputChannels, postFn, `bad_frame_index=${frameIndex}`);
    if (this.lastEndFrame >= 0 && frameIndex !== this.lastEndFrame) {
      return this._failAndScrub(outputChannels, postFn, `missing_frame_span: expected=${this.lastEndFrame} got=${frameIndex}`);
    }
    const endFrame = frameIndex + ADSP_QUANTUM;
    this.lastEndFrame = endFrame;
    if (this.fOrigin < 0) for (let i = 0; i < ADSP_QUANTUM; i++) if (inView[i] !== 0) { this.fOrigin = frameIndex + i; break; }
    if (this.fOrigin < 0 || this.windowDoneSent) return true;

    if (this.nextBenchQ < BENCH_WINDOW_QUANTA) {
      const qEnd = this.fOrigin + BENCH_WINDOW_START + (this.nextBenchQ + 1) * ADSP_QUANTUM;
      if (qEnd > frameIndex && qEnd <= endFrame) {
        const sIdx = qEnd - frameIndex - 1;
        postFn({ type: 'meter', q: this.nextBenchQ++, bands: Array.from({ length: ADSP_CHANS_OUT }, (_, ch) => finiteOrZero(outViews[ch][sIdx])) });
      } else if (qEnd <= frameIndex) return this._failAndScrub(outputChannels, postFn, `missed_meter_q=${this.nextBenchQ}`);
    }
    if (this.nextBenchQ >= BENCH_WINDOW_QUANTA && frameIndex >= this.fOrigin + BENCH_TOTAL_FRAMES) {
      this.windowDoneSent = true;
      postFn({ type: 'window_done', end_frame: frameIndex, f_origin: this.fOrigin });
    }
    return true;
  }
}

if (typeof AudioWorkletProcessor !== 'undefined' && typeof registerProcessor === 'function') {
  class AlienDesktopAdspProcessor extends AudioWorkletProcessor {
    constructor(options) {
      super();
      const popts = options?.processorOptions || {};
      this.ctrl = new DesktopAdspMeterController({ epoch: popts.epoch ?? 1, benchExhaustive: Boolean(popts.benchExhaustive) });
      this._post = (m) => this.port.postMessage(m);
      if (popts.wasmBytes) this._tryAttach(popts.wasmBytes);
      this.port.onmessage = (ev) => {
        const m = ev.data;
        if (m?.type === 'init_wasm') {
          if (this.ctrl.retired || this.ctrl.failed) this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: 'init_wasm_rejected_terminal' });
          else if (!m.wasmBytes) this._fail('init_wasm_missing_bytes');
          else this._tryAttach(m.wasmBytes);
          return;
        }
        this.ctrl.onMessage(m, this._post);
      };
    }
    _fail(detail) { this.ctrl.failed = true; this.ctrl.scrubState(); this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: String(detail) }); }
    _tryAttach(wasmBytes) {
      try { this.ctrl.attachWasm(wasmBytes, sampleRate); this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate }); }
      catch (err) { this._fail(err?.message || err); }
    }
    process(inputs, outputs) { return this.ctrl.processQuantum(inputs?.[0]?.[0] || null, outputs?.[0] || null, currentFrame, this._post); }
  }
  registerProcessor('alien-desktop-adsp', AlienDesktopAdspProcessor);
}

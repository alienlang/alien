// examples/alien_os/desktop/web/desktop_adsp_processor.mjs -- Self-contained zero-import
// AudioWorkletProcessor for the compiled lib/audio_rt 1-in -> 18-out AlienOS Desktop Audio
// Monitor DSP module (alien_audio_dsp.unshared.wasm).
//
// Specification: docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Sections 2.4.2 and 4.
//   - Zero static or dynamic ES module imports (compatible with verified-bytes Blob URL addModule).
//   - Default production mode: strict 1-in-flight latest-value coalesced mailbox with per-snapshot
//     monotonic seq (`meterInFlight in {0, 1}`, `{ type: 'meter_snapshot', epoch, seq, bands }` /
//     `{ type: 'meter_ack', epoch, seq }`), immediate full-memory scrub on `{ type: 'retire' }`
//     or trap (`dsp_error`).
//   - Benchmark-only mode (`{ benchExhaustive: true }`): hard-coded normative window
//     (start=12800, quanta=500, total=76800), detects F_origin strictly on sanitized finite non-zero
//     samples, snapshots exact endpoints from output planes, rejects missing frame spans, and emits
//     `{ type: 'window_done', end_frame }` once strictly when currentFrame >= F_origin + 76800.

const ADSP_ABI_VERSION = 1;
const ADSP_CHANS_IN = 1;
const ADSP_CHANS_OUT = 18;
const ADSP_QUANTUM = 128;
const BENCH_WINDOW_START = 12800;
const BENCH_WINDOW_QUANTA = 500;
const BENCH_TOTAL_FRAMES = 76800;

function finiteOrZero(v) {
  return Number.isFinite(v) ? v : 0;
}

function zeroOutputs(outputChannels) {
  if (!outputChannels) return;
  for (let ch = 0; ch < outputChannels.length; ch++) {
    if (outputChannels[ch]) outputChannels[ch].fill(0);
  }
}

export function instantiateDesktopAdspWasm(wasmBytes, sampleRate) {
  const rate = sampleRate | 0;
  const bytes = wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes);
  const mod = new WebAssembly.Module(bytes);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) {
    throw new Error(`adsp_wasm_imports_nonzero: ${imports.length}`);
  }
  const inst = new WebAssembly.Instance(mod, {});
  const ex = inst.exports;
  if (!ex || !ex.memory || typeof ex.process !== 'function' || typeof ex.init !== 'function') {
    throw new Error('adsp_wasm_missing_exports');
  }
  try {
    if (ex.abi_version() !== ADSP_ABI_VERSION) {
      throw new Error(`adsp_abi_mismatch: ${ex.abi_version()}`);
    }
    if (ex.channels_in() !== ADSP_CHANS_IN || ex.channels_out() !== ADSP_CHANS_OUT) {
      throw new Error(`adsp_channels_mismatch: ${ex.channels_in()}->${ex.channels_out()}`);
    }
    if (ex.max_frames() < ADSP_QUANTUM) {
      throw new Error(`adsp_max_frames_too_small: ${ex.max_frames()}`);
    }
    const initRc = ex.init(rate);
    if (initRc !== 0) {
      throw new Error(`adsp_init_failed: rate=${rate} rc=${initRc}`);
    }
    if (typeof ex.param_set === 'function') {
      const rateIdx = rate === 44100 ? 1.0 : 0.0;
      const prc = ex.param_set(0, rateIdx);
      if (prc !== 0) {
        throw new Error(`adsp_param_set_failed: rate=${rate} rc=${prc}`);
      }
    }
    const buf = ex.memory.buffer;
    const inOff = ex.io_in_offset(0);
    if (inOff < 0 || (inOff & 3) !== 0 || inOff + ADSP_QUANTUM * 4 > buf.byteLength) {
      throw new Error(`adsp_bad_io_in_offset: ${inOff}`);
    }
    const inView = new Float32Array(buf, inOff, ADSP_QUANTUM);
    const outViews = new Array(ADSP_CHANS_OUT);
    for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
      const off = ex.io_out_offset(ch);
      if (off < 0 || (off & 3) !== 0 || off + ADSP_QUANTUM * 4 > buf.byteLength) {
        throw new Error(`adsp_bad_io_out_offset: ch=${ch} off=${off}`);
      }
      outViews[ch] = new Float32Array(buf, off, ADSP_QUANTUM);
    }
    return { ex, inView, outViews, sampleRate: rate };
  } catch (err) {
    try {
      if (ex.memory && ex.memory.buffer) {
        new Uint8Array(ex.memory.buffer).fill(0);
      }
    } catch (_scrubErr) {
      // Ignore detached linear memory during failed instantiation teardown.
    }
    throw err;
  }
}

export class DesktopAdspMeterController {
  constructor(opts = {}) {
    this.epoch = opts.epoch ?? 1;
    this.benchExhaustive = Boolean(opts.benchExhaustive);
    // Hard-coded normative benchmark window (never caller-overridable).
    this.benchWindowStart = BENCH_WINDOW_START;
    this.benchWindowQuanta = BENCH_WINDOW_QUANTA;
    this.benchTotalFrames = BENCH_TOTAL_FRAMES;
    this.retired = false;
    this.failed = false;
    this.latestBands = new Float32Array(ADSP_CHANS_OUT);
    this.wasm = null;
    this._resetRuntimeState();
  }

  _resetRuntimeState() {
    this.meterInFlight = 0;
    this.hasPendingSnapshot = false;
    this.nextSeq = 1;
    this.outstandingSeq = 0;
    this.latestBands.fill(0);
    this.fOrigin = -1;
    this.nextBenchQ = 0;
    this.windowDoneSent = false;
    this.lastEndFrame = -1;
    this.postedMessages = 0;
    this.coalescedDrops = 0;
  }

  attachWasm(wasmBytes, sampleRate) {
    if (this.retired || this.failed) {
      throw new Error(`adsp_attach_rejected: retired=${this.retired} failed=${this.failed}`);
    }
    this.scrubState();
    this._resetRuntimeState();
    this.wasm = instantiateDesktopAdspWasm(wasmBytes, sampleRate);
  }

  scrubState() {
    this.latestBands.fill(0);
    if (this.wasm) {
      try {
        if (this.wasm.ex && this.wasm.ex.memory && this.wasm.ex.memory.buffer) {
          new Uint8Array(this.wasm.ex.memory.buffer).fill(0);
        }
      } catch (_err) {
        // Ignore detached linear memory during teardown.
      }
      try {
        if (this.wasm.inView) this.wasm.inView.fill(0);
      } catch (_err) {
        // Ignore detached input view.
      }
      for (let ch = 0; ch < (this.wasm.outViews ? this.wasm.outViews.length : 0); ch++) {
        try {
          if (this.wasm.outViews[ch]) this.wasm.outViews[ch].fill(0);
        } catch (_err) {
          // Ignore detached output view.
        }
      }
      this.wasm = null;
    }
    this.meterInFlight = 0;
    this.hasPendingSnapshot = false;
    this.outstandingSeq = 0;
  }

  _failAndScrub(outputChannels, postFn, detail) {
    zeroOutputs(outputChannels);
    this.failed = true;
    this.scrubState();
    postFn({ type: 'dsp_error', epoch: this.epoch, detail: String(detail) });
    return false;
  }

  onMessage(msg, postFn) {
    if (!msg || typeof msg !== 'object') return;
    if (msg.type === 'retire') {
      if (this.retired) return;
      this.retired = true;
      this.scrubState();
      postFn({ type: 'retire_ack', epoch: this.epoch });
      return;
    }
    if (msg.type === 'meter_ack') {
      if (
        this.retired ||
        this.failed ||
        msg.epoch !== this.epoch ||
        this.meterInFlight !== 1 ||
        msg.seq !== this.outstandingSeq
      ) {
        return;
      }
      this.meterInFlight = 0;
      this.outstandingSeq = 0;
      if (this.hasPendingSnapshot) {
        this.hasPendingSnapshot = false;
        const seq = this.nextSeq++;
        this.outstandingSeq = seq;
        this.meterInFlight = 1;
        this.postedMessages++;
        postFn({
          type: 'meter_snapshot',
          epoch: this.epoch,
          seq,
          bands: Array.from(this.latestBands),
        });
      }
    }
  }

  processQuantum(inputCh0, outputChannels, frameIndex, postFn) {
    if (this.retired || this.failed) {
      zeroOutputs(outputChannels);
      return false;
    }
    if (!this.wasm) {
      zeroOutputs(outputChannels);
      return true;
    }

    const { ex, inView, outViews } = this.wasm;
    // Normalize missing or empty Float32Array(0) inputs to the exact zero-filled 128-sample path.
    if (inputCh0 && inputCh0.length > 0) {
      const m = Math.min(ADSP_QUANTUM, inputCh0.length);
      for (let i = 0; i < m; i++) {
        inView[i] = finiteOrZero(inputCh0[i]);
      }
      for (let i = m; i < ADSP_QUANTUM; i++) {
        inView[i] = 0;
      }
    } else {
      inView.fill(0);
    }

    try {
      const rc = ex.process(ADSP_QUANTUM);
      if (rc !== 0) {
        return this._failAndScrub(outputChannels, postFn, `process_rc=${rc}`);
      }
      for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
        const ov = outViews[ch];
        this.latestBands[ch] = finiteOrZero(ov[ADSP_QUANTUM - 1]);
        if (outputChannels && ch < outputChannels.length && outputChannels[ch]) {
          const dst = outputChannels[ch];
          const m = Math.min(dst.length, ADSP_QUANTUM);
          for (let i = 0; i < m; i++) {
            dst[i] = finiteOrZero(ov[i]);
          }
          for (let i = m; i < dst.length; i++) {
            dst[i] = 0;
          }
        }
      }
      if (outputChannels) {
        for (let ch = ADSP_CHANS_OUT; ch < outputChannels.length; ch++) {
          if (outputChannels[ch]) outputChannels[ch].fill(0);
        }
      }
    } catch (err) {
      return this._failAndScrub(outputChannels, postFn, err?.message || err);
    }

    if (this.benchExhaustive) {
      return this._emitBenchMeters(inView, outViews, frameIndex, outputChannels, postFn);
    }

    if (this.meterInFlight === 0) {
      const seq = this.nextSeq++;
      this.outstandingSeq = seq;
      this.meterInFlight = 1;
      this.hasPendingSnapshot = false;
      this.postedMessages++;
      postFn({
        type: 'meter_snapshot',
        epoch: this.epoch,
        seq,
        bands: Array.from(this.latestBands),
      });
    } else {
      this.hasPendingSnapshot = true;
      this.coalescedDrops++;
    }
    return true;
  }

  _emitBenchMeters(inView, outViews, frameIndex, outputChannels, postFn) {
    if (!Number.isFinite(frameIndex) || frameIndex < 0) {
      return this._failAndScrub(outputChannels, postFn, `bad_frame_index=${frameIndex}`);
    }
    if (this.lastEndFrame >= 0 && frameIndex !== this.lastEndFrame) {
      return this._failAndScrub(
        outputChannels,
        postFn,
        `missing_frame_span: expected=${this.lastEndFrame} got=${frameIndex}`,
      );
    }
    const endFrame = frameIndex + ADSP_QUANTUM;
    this.lastEndFrame = endFrame;

    // Detect F_origin strictly on sanitized finite non-zero input samples.
    if (this.fOrigin < 0) {
      for (let i = 0; i < ADSP_QUANTUM; i++) {
        if (inView[i] !== 0) {
          this.fOrigin = frameIndex + i;
          break;
        }
      }
    }
    if (this.fOrigin < 0 || this.windowDoneSent) return true;

    if (this.nextBenchQ < BENCH_WINDOW_QUANTA) {
      const qEnd = this.fOrigin + BENCH_WINDOW_START + (this.nextBenchQ + 1) * ADSP_QUANTUM;
      if (qEnd > frameIndex && qEnd <= endFrame) {
        const sampleIdx = qEnd - frameIndex - 1;
        const bands = new Array(ADSP_CHANS_OUT);
        for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
          bands[ch] = finiteOrZero(outViews[ch][sampleIdx]);
        }
        postFn({ type: 'meter', q: this.nextBenchQ, bands });
        this.nextBenchQ++;
      } else if (qEnd <= frameIndex) {
        return this._failAndScrub(outputChannels, postFn, `missed_meter_q=${this.nextBenchQ}`);
      }
    }

    if (
      this.nextBenchQ >= BENCH_WINDOW_QUANTA &&
      frameIndex >= this.fOrigin + BENCH_TOTAL_FRAMES
    ) {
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
      this.ctrl = new DesktopAdspMeterController({
        epoch: popts.epoch ?? 1,
        benchExhaustive: Boolean(popts.benchExhaustive),
      });
      this._post = (m) => this.port.postMessage(m);
      if (popts.wasmBytes) {
        try {
          this.ctrl.attachWasm(popts.wasmBytes, sampleRate);
          this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate });
        } catch (err) {
          this.ctrl.failed = true;
          this.ctrl.scrubState();
          this._post({
            type: 'dsp_error',
            epoch: this.ctrl.epoch,
            detail: String(err?.message || err),
          });
        }
      }
      this.port.onmessage = (ev) => {
        const m = ev.data;
        if (m && m.type === 'init_wasm') {
          if (this.ctrl.retired || this.ctrl.failed) {
            this._post({
              type: 'dsp_error',
              epoch: this.ctrl.epoch,
              detail: 'init_wasm_rejected_terminal',
            });
            return;
          }
          if (!m.wasmBytes) {
            this.ctrl.failed = true;
            this.ctrl.scrubState();
            this._post({
              type: 'dsp_error',
              epoch: this.ctrl.epoch,
              detail: 'init_wasm_missing_bytes',
            });
            return;
          }
          try {
            this.ctrl.attachWasm(m.wasmBytes, sampleRate);
            this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate });
          } catch (err) {
            this.ctrl.failed = true;
            this.ctrl.scrubState();
            this._post({
              type: 'dsp_error',
              epoch: this.ctrl.epoch,
              detail: String(err?.message || err),
            });
          }
          return;
        }
        this.ctrl.onMessage(m, this._post);
      };
    }

    process(inputs, outputs) {
      const inCh0 = inputs?.[0]?.[0] || null;
      const outChs = outputs?.[0] || null;
      return this.ctrl.processQuantum(inCh0, outChs, currentFrame, this._post);
    }
  }

  registerProcessor('alien-desktop-adsp', AlienDesktopAdspProcessor);
}

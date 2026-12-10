// examples/alien_os/desktop/web/desktop_adsp_processor.mjs -- Self-contained zero-import
// AudioWorkletProcessor for the compiled lib/audio_rt 1-in -> 18-out AlienOS Desktop Audio
// Monitor DSP module (alien_audio_dsp.unshared.wasm).
//
// Specification: docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Sections 2.4.2 and 4.
//   - Contains ZERO ES `import` statements (compatible with verified-bytes Blob URL addModule).
//   - Default production mode: strict 1-in-flight latest-value coalesced mailbox
//     (`meterInFlight in {0, 1}`, `{ type: 'meter_snapshot', epoch, bands }` /
//      `{ type: 'meter_ack', epoch }`), immediate scrub on `{ type: 'retire' }`.
//   - Benchmark-only mode (`{ benchExhaustive: true }`): locates F_origin at the exact first
//     non-zero sample offset, emits ordered `{ type: 'meter', q, bands }` for q in [0, 500),
//     and emits `{ type: 'window_done', end_frame }` once currentFrame >= F_origin + 76800.

const ADSP_ABI_VERSION = 1;
const ADSP_CHANS_IN = 1;
const ADSP_CHANS_OUT = 18;
const ADSP_QUANTUM = 128;

export function instantiateDesktopAdspWasm(wasmBytes, sampleRate) {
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
  if (ex.abi_version() !== ADSP_ABI_VERSION) {
    throw new Error(`adsp_abi_mismatch: ${ex.abi_version()}`);
  }
  if (ex.channels_in() !== ADSP_CHANS_IN || ex.channels_out() !== ADSP_CHANS_OUT) {
    throw new Error(`adsp_channels_mismatch: ${ex.channels_in()}->${ex.channels_out()}`);
  }
  if (ex.max_frames() < ADSP_QUANTUM) {
    throw new Error(`adsp_max_frames_too_small: ${ex.max_frames()}`);
  }
  const initRc = ex.init(sampleRate | 0);
  if (initRc !== 0) {
    throw new Error(`adsp_init_failed: rate=${sampleRate} rc=${initRc}`);
  }
  const buf = ex.memory.buffer;
  const inOff = ex.io_in_offset(0);
  if (inOff < 0 || (inOff & 3) !== 0) {
    throw new Error(`adsp_bad_io_in_offset: ${inOff}`);
  }
  const inView = new Float32Array(buf, inOff, ADSP_QUANTUM);
  const outViews = new Array(ADSP_CHANS_OUT);
  for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
    const off = ex.io_out_offset(ch);
    if (off < 0 || (off & 3) !== 0) {
      throw new Error(`adsp_bad_io_out_offset: ch=${ch} off=${off}`);
    }
    outViews[ch] = new Float32Array(buf, off, ADSP_QUANTUM);
  }
  return { ex, inView, outViews, sampleRate: sampleRate | 0 };
}

export class DesktopAdspMeterController {
  constructor(opts = {}) {
    this.epoch = opts.epoch ?? 1;
    this.benchExhaustive = Boolean(opts.benchExhaustive);
    this.benchWindowStart = opts.benchWindowStart ?? 12800;
    this.benchWindowQuanta = opts.benchWindowQuanta ?? 500;
    this.benchTotalFrames = opts.benchTotalFrames ?? 76800;
    this.meterInFlight = 0;
    this.hasPendingSnapshot = false;
    this.retired = false;
    this.failed = false;
    this.latestBands = new Float32Array(ADSP_CHANS_OUT);
    this.wasm = null;
    this.fOrigin = -1;
    this.nextBenchQ = 0;
    this.windowDoneSent = false;
    this.postedMessages = 0;
    this.coalescedDrops = 0;
  }

  attachWasm(wasmBytes, sampleRate) {
    this.wasm = instantiateDesktopAdspWasm(wasmBytes, sampleRate);
    this.failed = false;
  }

  scrubState() {
    this.latestBands.fill(0);
    if (this.wasm) {
      this.wasm.inView.fill(0);
    }
    this.meterInFlight = 0;
    this.hasPendingSnapshot = false;
  }

  onMessage(msg, postFn) {
    if (!msg || typeof msg !== 'object') return;
    if (msg.type === 'retire') {
      this.retired = true;
      this.scrubState();
      postFn({ type: 'retire_ack', epoch: this.epoch });
      return;
    }
    if (msg.type === 'meter_ack') {
      if (this.retired || msg.epoch !== this.epoch || this.meterInFlight <= 0) return;
      this.meterInFlight = 0;
      if (this.hasPendingSnapshot) {
        this.hasPendingSnapshot = false;
        this.meterInFlight = 1;
        this.postedMessages++;
        postFn({ type: 'meter_snapshot', epoch: this.epoch, bands: Array.from(this.latestBands) });
      }
    }
  }

  processQuantum(inputCh0, outputChannels, frameIndex, postFn) {
    if (this.retired || this.failed) return false;
    const n = inputCh0 ? Math.min(ADSP_QUANTUM, inputCh0.length) : ADSP_QUANTUM;
    if (!this.wasm) {
      if (outputChannels) {
        for (let ch = 0; ch < outputChannels.length; ch++) {
          if (outputChannels[ch]) outputChannels[ch].fill(0);
        }
      }
      return true;
    }

    const { ex, inView, outViews } = this.wasm;
    if (inputCh0 && inputCh0.length >= n) {
      for (let i = 0; i < n; i++) {
        inView[i] = inputCh0[i];
      }
    } else {
      inView.fill(0);
    }

    const rc = ex.process(n);
    if (rc !== 0) {
      this.failed = true;
      this.scrubState();
      postFn({ type: 'dsp_error', epoch: this.epoch, detail: `process_rc=${rc}` });
      return false;
    }

    const lastIdx = n > 0 ? n - 1 : 0;
    for (let ch = 0; ch < ADSP_CHANS_OUT; ch++) {
      const ov = outViews[ch];
      this.latestBands[ch] = ov[lastIdx];
      if (outputChannels && ch < outputChannels.length && outputChannels[ch]) {
        const dst = outputChannels[ch];
        const m = Math.min(dst.length, n);
        for (let i = 0; i < m; i++) {
          dst[i] = ov[i];
        }
      }
    }

    if (this.benchExhaustive) {
      this._emitBenchMeters(inputCh0, n, frameIndex, postFn);
    } else {
      if (this.meterInFlight === 0) {
        this.meterInFlight = 1;
        this.hasPendingSnapshot = false;
        this.postedMessages++;
        postFn({ type: 'meter_snapshot', epoch: this.epoch, bands: Array.from(this.latestBands) });
      } else {
        this.hasPendingSnapshot = true;
        this.coalescedDrops++;
      }
    }
    return true;
  }

  _emitBenchMeters(inputCh0, n, frameIndex, postFn) {
    if (this.fOrigin < 0 && inputCh0) {
      for (let i = 0; i < n; i++) {
        if (inputCh0[i] !== 0) {
          this.fOrigin = frameIndex + i;
          break;
        }
      }
    }
    if (this.fOrigin < 0 || this.windowDoneSent) return;

    const endFrame = frameIndex + n;
    const relEnd = endFrame - this.fOrigin;
    while (this.nextBenchQ < this.benchWindowQuanta) {
      const qEnd = this.benchWindowStart + (this.nextBenchQ + 1) * ADSP_QUANTUM;
      if (relEnd >= qEnd) {
        postFn({ type: 'meter', q: this.nextBenchQ, bands: Array.from(this.latestBands) });
        this.nextBenchQ++;
      } else {
        break;
      }
    }
    if (this.nextBenchQ >= this.benchWindowQuanta && relEnd >= this.benchTotalFrames) {
      this.windowDoneSent = true;
      postFn({ type: 'window_done', end_frame: endFrame, f_origin: this.fOrigin });
    }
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
        benchWindowStart: popts.benchWindowStart ?? 12800,
        benchWindowQuanta: popts.benchWindowQuanta ?? 500,
        benchTotalFrames: popts.benchTotalFrames ?? 76800,
      });
      this._post = (m) => this.port.postMessage(m);
      if (popts.wasmBytes) {
        try {
          this.ctrl.attachWasm(popts.wasmBytes, sampleRate);
          this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate });
        } catch (err) {
          this.ctrl.failed = true;
          this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: String(err?.message || err) });
        }
      }
      this.port.onmessage = (ev) => {
        const m = ev.data;
        if (m && m.type === 'init_wasm' && m.wasmBytes && !this.ctrl.retired) {
          try {
            this.ctrl.attachWasm(m.wasmBytes, sampleRate);
            this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate });
          } catch (err) {
            this.ctrl.failed = true;
            this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: String(err?.message || err) });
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

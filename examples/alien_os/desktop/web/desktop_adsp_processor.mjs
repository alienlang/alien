// examples/alien_os/desktop/web/desktop_adsp_processor.mjs -- Self-contained AudioWorkletProcessor (zero ES dependencies).
const ABI_VER = 1, CH_IN = 1, CH_OUT = 18, QUANT = 128, B_START = 12800, B_QUANTA = 500, B_TOTAL = 76800;
const fin0 = (v) => (Number.isFinite(v) ? v : 0), zArr = (v) => { try { v?.fill(0); } catch (_) {} }, scrubMem = (m) => { try { if (m?.buffer) new Uint8Array(m.buffer).fill(0); } catch (_) {} };
const zOuts = (o) => { if (o) for (let c = 0; c < o.length; c++) o[c]?.fill(0); }, f32At = (b, off, msg) => { if (off < 0 || (off & 3) !== 0 || off + QUANT * 4 > b.byteLength) throw new Error(msg); return new Float32Array(b, off, QUANT); };

export function instantiateDesktopAdspWasm(wasmBytes, sampleRate) {
  const rate = sampleRate | 0, mod = new WebAssembly.Module(wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes)), imps = WebAssembly.Module.imports(mod);
  if (imps.length !== 0) throw new Error(`adsp_wasm_imports_nonzero: ${imps.length}`);
  const ex = new WebAssembly.Instance(mod, {}).exports; if (!ex?.memory || typeof ex.process !== 'function' || typeof ex.init !== 'function') throw new Error('adsp_wasm_missing_exports');
  try {
    if (ex.abi_version() !== ABI_VER) throw new Error(`adsp_abi_mismatch: ${ex.abi_version()}`);
    if (ex.channels_in() !== CH_IN || ex.channels_out() !== CH_OUT) throw new Error(`adsp_channels_mismatch: ${ex.channels_in()}->${ex.channels_out()}`);
    if (ex.max_frames() < QUANT) throw new Error(`adsp_max_frames_too_small: ${ex.max_frames()}`);
    const rc = ex.init(rate); if (rc !== 0) throw new Error(`adsp_init_failed: rate=${rate} rc=${rc}`);
    if (typeof ex.param_set === 'function') { const p = ex.param_set(0, rate === 44100 ? 1.0 : 0.0); if (p !== 0) throw new Error(`adsp_param_set_failed: rate=${rate} rc=${p}`); }
    const b = ex.memory.buffer, io = ex.io_in_offset(0);
    return { ex, sampleRate: rate, inView: f32At(b, io, `adsp_bad_io_in_offset: ${io}`), outViews: Array.from({ length: CH_OUT }, (_, ch) => { const o = ex.io_out_offset(ch);
      return f32At(b, o, `adsp_bad_io_out_offset: ch=${ch} off=${o}`); }) };
  } catch (err) { scrubMem(ex.memory); throw err; }
}

export class DesktopAdspMeterController {
  constructor(opts = {}) { Object.assign(this, { epoch: opts.epoch ?? 1, benchExhaustive: Boolean(opts.benchExhaustive), benchWindowStart: B_START, benchWindowQuanta: B_QUANTA, benchTotalFrames: B_TOTAL, retired: false, failed: false,
    latestBands: new Float32Array(CH_OUT), wasm: null });
    this._reset(); }
  _reset() { Object.assign(this, { meterInFlight: 0, hasPendingSnapshot: false, nextSeq: 1, outstandingSeq: 0, fOrigin: -1, nextBenchQ: 0, windowDoneSent: false, lastEndFrame: -1, postedMessages: 0, coalescedDrops: 0 });
    this.latestBands.fill(0); }
  attachWasm(wb, rate) { if (this.retired || this.failed) throw new Error(`adsp_attach_rejected: retired=${this.retired} failed=${this.failed}`); this.scrubState(); this._reset(); this.wasm = instantiateDesktopAdspWasm(wb, rate); }
  scrubState() { this.latestBands.fill(0);
    if (this.wasm) { scrubMem(this.wasm.ex?.memory); zArr(this.wasm.inView); if (this.wasm.outViews) for (const o of this.wasm.outViews) zArr(o); this.wasm = null; } this.meterInFlight = this.outstandingSeq = 0;
    this.hasPendingSnapshot = false; }
  _fail(outs, post, d) { zOuts(outs); this.failed = true; this.scrubState(); post({ type: 'dsp_error', epoch: this.epoch, detail: String(d) }); return false; }
  _postSnap(post) { const seq = this.nextSeq++; this.outstandingSeq = seq; this.meterInFlight = 1; this.hasPendingSnapshot = false; this.postedMessages++;
    post({ type: 'meter_snapshot', epoch: this.epoch, seq, bands: Array.from(this.latestBands) }); }
  onMessage(m, post) {
    if (!m || typeof m !== 'object') return;
    if (m.type === 'retire') { if (!this.retired) { this.retired = true; this.scrubState(); post({ type: 'retire_ack', epoch: this.epoch }); } }
    else if (m.type === 'meter_ack' && !this.retired && !this.failed && m.epoch === this.epoch && this.meterInFlight === 1 && m.seq === this.outstandingSeq) { this.meterInFlight = this.outstandingSeq = 0;
      if (this.hasPendingSnapshot) this._postSnap(post); }
  }
  processQuantum(in0, outs, fi, post) {
    if (this.retired || this.failed) { zOuts(outs); return false; } if (!this.wasm) { zOuts(outs); return true; }
    const { ex, inView, outViews } = this.wasm;
    if (in0?.length > 0) { const m = Math.min(QUANT, in0.length); for (let i = 0; i < m; i++) inView[i] = fin0(in0[i]); if (m < QUANT) inView.fill(0, m); } else inView.fill(0);
    try {
      const rc = ex.process(QUANT); if (rc !== 0) return this._fail(outs, post, `process_rc=${rc}`);
      for (let c = 0; c < CH_OUT; c++) { const ov = outViews[c], dst = outs?.[c]; this.latestBands[c] = fin0(ov[QUANT - 1]);
        if (dst) { const m = Math.min(dst.length, QUANT); for (let i = 0; i < m; i++) dst[i] = fin0(ov[i]); if (m < dst.length) dst.fill(0, m); } }
      if (outs) for (let c = CH_OUT; c < outs.length; c++) outs[c]?.fill(0);
    } catch (e) { return this._fail(outs, post, e?.message || e); }
    if (!this.benchExhaustive) { if (this.meterInFlight === 0) this._postSnap(post); else { this.hasPendingSnapshot = true; this.coalescedDrops++; } return true; }
    if (!Number.isFinite(fi) || fi < 0) return this._fail(outs, post, `bad_frame_index=${fi}`);
    if (this.lastEndFrame >= 0 && fi !== this.lastEndFrame) return this._fail(outs, post, `missing_frame_span: expected=${this.lastEndFrame} got=${fi}`);
    const endF = (this.lastEndFrame = fi + QUANT); if (this.fOrigin < 0) for (let i = 0; i < QUANT; i++) if (inView[i] !== 0) { this.fOrigin = fi + i; break; }
    if (this.fOrigin < 0 || this.windowDoneSent) return true;
    if (this.nextBenchQ < B_QUANTA) { const qEnd = this.fOrigin + B_START + (this.nextBenchQ + 1) * QUANT;
      if (qEnd > fi && qEnd <= endF) { const sIdx = qEnd - fi - 1;
        post({ type: 'meter', q: this.nextBenchQ++, bands: Array.from({ length: CH_OUT }, (_, c) => fin0(outViews[c][sIdx])) }); } else if (qEnd <= fi) return this._fail(outs, post, `missed_meter_q=${this.nextBenchQ}`); }
    if (this.nextBenchQ >= B_QUANTA && fi >= this.fOrigin + B_TOTAL) { this.windowDoneSent = true; post({ type: 'window_done', end_frame: fi, f_origin: this.fOrigin }); }
    return true;
  }
}

if (typeof AudioWorkletProcessor !== 'undefined' && typeof registerProcessor === 'function') {
  class AlienDesktopAdspProcessor extends AudioWorkletProcessor {
    constructor(opts) {
      super(); const po = opts?.processorOptions || {}; this.ctrl = new DesktopAdspMeterController({ epoch: po.epoch ?? 1, benchExhaustive: Boolean(po.benchExhaustive) }); this._post = (m) => this.port.postMessage(m);
      if (po.wasmBytes) this._tryAttach(po.wasmBytes);
      this.port.onmessage = ({ data: m }) => { if (m?.type === 'init_wasm') { if (this.ctrl.retired || this.ctrl.failed) this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: 'init_wasm_rejected_terminal' });
        else if (!m.wasmBytes) this._fail('init_wasm_missing_bytes'); else this._tryAttach(m.wasmBytes); } else this.ctrl.onMessage(m, this._post); };
    }
    _fail(d) { this.ctrl.failed = true; this.ctrl.scrubState(); this._post({ type: 'dsp_error', epoch: this.ctrl.epoch, detail: String(d) }); }
    _tryAttach(wb) { try { this.ctrl.attachWasm(wb, sampleRate); this._post({ type: 'dsp_ready', epoch: this.ctrl.epoch, sampleRate }); } catch (e) { this._fail(e?.message || e); } }
    process(ins, outs) { return this.ctrl.processQuantum(ins?.[0]?.[0] || null, outs?.[0] || null, currentFrame, this._post); }
  }
  registerProcessor('alien-desktop-adsp', AlienDesktopAdspProcessor);
}

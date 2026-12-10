// Alien audio_rt AudioWorkletProcessor core (docs/ALIEN-AUDIO-DSP-DESIGN.md §§5.6, 8.3, 8.5).
// Steady-state `process()` allocates zero JS objects, closures, or typed-array views.

import {
  ADSP_ABI,
  ADSP_EV_STRIDE,
  ADSP_OK,
  GEN_MAX,
  GEN_MIN,
  classifyEventUnit,
  snapshotEvents,
  validateEventBatch,
  validateManifestLayoutBounds,
  writeEventRecord,
} from "./adsp_ring.mjs";

const REQUIRED_FN_EXPORTS = [
  "abi_version",
  "layout_hash",
  "slab_offset",
  "slab_bytes",
  "max_frames",
  "channels_in",
  "channels_out",
  "latency_frames",
  "ring_capacity",
  "mailbox_offset",
  "io_in_offset",
  "io_out_offset",
  "table_stage_offset",
  "bank_stage_offset",
  "init",
  "param_set",
  "table_commit",
  "bank_commit",
  "position",
  "ring_push_n",
  "process",
];

function busesMatch(a, b) {
  if (!a || !b || !Array.isArray(a.inputs) || !Array.isArray(b.inputs)) return false;
  if (!Array.isArray(a.outputs) || !Array.isArray(b.outputs)) return false;
  if (a.inputs.length !== b.inputs.length || a.outputs.length !== b.outputs.length) return false;
  for (let i = 0; i < a.inputs.length; i++) {
    if (!a.inputs[i] || !b.inputs[i]) return false;
    if (a.inputs[i].kind !== b.inputs[i].kind || a.inputs[i].width !== b.inputs[i].width) return false;
  }
  for (let i = 0; i < a.outputs.length; i++) {
    if (!a.outputs[i] || !b.outputs[i]) return false;
    const ak = a.outputs[i].kind || "audio";
    const bk = b.outputs[i].kind || "audio";
    if (ak !== bk || a.outputs[i].width !== b.outputs[i].width) return false;
  }
  return true;
}

// Resolve and validate bus descriptors from `manifest.buses` (rejecting any contradictory caller `busLayout`).
export function resolveBusLayout(manifest, callerLayout) {
  if (!manifest || !Number.isInteger(manifest.channels_in) || !Number.isInteger(manifest.channels_out)) {
    return null;
  }
  const chIn = manifest.channels_in;
  const chOut = manifest.channels_out;
  if (chIn < 0 || chOut <= 0) return null;

  const mBuses = manifest.buses;
  if (
    !mBuses ||
    !Array.isArray(mBuses.inputs) ||
    !Array.isArray(mBuses.outputs)
  ) {
    return null;
  }
  if (callerLayout && !busesMatch(mBuses, callerLayout)) {
    return null;
  }

  let audioInCount = 0;
  let totalIn = 0;
  let capBusIdx = -1;
  let capWidth = 0;
  let capFlatBase = -1;
  let valFlatIdx = -1;
  const inBusWidths = [];
  const inBusBases = [];
  const inBusIsCap = [];

  for (let i = 0; i < mBuses.inputs.length; i++) {
    const b = mBuses.inputs[i];
    if (!b || !Number.isInteger(b.width) || b.width <= 0) return null;
    if (b.offset !== undefined && b.offset !== totalIn) return null;
    if (b.kind === "validity") {
      if (b.width !== 1 || valFlatIdx >= 0) return null;
      valFlatIdx = totalIn;
      totalIn += 1;
    } else if (b.kind === "capture") {
      if (capBusIdx >= 0) return null;
      capBusIdx = audioInCount;
      capWidth = b.width;
      capFlatBase = totalIn;
      inBusWidths.push(b.width);
      inBusBases.push(totalIn);
      inBusIsCap.push(1);
      audioInCount += 1;
      totalIn += b.width;
    } else if (b.kind === "audio") {
      inBusWidths.push(b.width);
      inBusBases.push(totalIn);
      inBusIsCap.push(0);
      audioInCount += 1;
      totalIn += b.width;
    } else {
      return null;
    }
  }
  if (totalIn !== chIn) return null;
  if ((capBusIdx >= 0) !== (valFlatIdx >= 0)) return null;

  let totalOut = 0;
  const outBusWidths = [];
  const outBusBases = [];
  for (let i = 0; i < mBuses.outputs.length; i++) {
    const b = mBuses.outputs[i];
    if (!b || (b.kind && b.kind !== "audio") || !Number.isInteger(b.width) || b.width <= 0) return null;
    if (b.offset !== undefined && b.offset !== totalOut) return null;
    outBusWidths.push(b.width);
    outBusBases.push(totalOut);
    totalOut += b.width;
  }
  if (totalOut !== chOut) return null;

  return {
    inBusWidths: new Int32Array(inBusWidths),
    inBusBases: new Int32Array(inBusBases),
    inBusIsCap: new Uint8Array(inBusIsCap),
    outBusWidths: new Int32Array(outBusWidths),
    outBusBases: new Int32Array(outBusBases),
    hasCapture: capBusIdx >= 0,
    capBusIdx,
    capWidth,
    capFlatBase,
    valFlatIdx,
  };
}

function zeroAllOutputs(outputs) {
  if (!outputs) return;
  for (let b = 0; b < outputs.length; b++) {
    const bus = outputs[b];
    if (!bus) continue;
    for (let c = 0; c < bus.length; c++) {
      if (bus[c]) bus[c].fill(0);
    }
  }
}

// Build an AudioWorkletProcessor subclass bound to the given host base class and clock getters.
export function createAdspProcessorClass(BaseClass, getSampleRate, getCurrentFrame) {
  return class AdspAudioWorkletProcessor extends BaseClass {
    constructor(options) {
      super(options);
      this._ready = false;
      this._disposed = false;
      this._variant = "unshared";
      this._manifest = null;
      this._ex = null;
      this._memBuf = null;
      this._hdrI32 = null;
      this._mbDv = null;
      this._ioInViews = null;
      this._ioOutViews = null;
      this._ioInAddrs = null;
      this._ioOutAddrs = null;
      this._viewFrames = 0;
      this._maxFrames = 0;
      this._ringCap = 0;
      this._groupCap = 0;
      this._prodIdx = 0;
      this._consIdx = 0;
      this._mbBase = 0;
      this._bus = null;
      this._pendingGap = true;
      this._lastValidGen = -1;
      this._lead = 0;
      this._grantOut = false;
      this._grantMsg = null;

      this.processCalls = 0;
      this.postDisposeProcessCalls = 0;
      this.kernelCalls = 0;
      this.shapeErrors = 0;
      this.kernelErrors = 0;
      this.viewResizeCount = 0;
      this.raisedStamps = 0;
      this.rejectedAnswers = 0;
      this.captureAbsentQuanta = 0;

      this.port.onmessage = (ev) => this._onMessage(ev.data);
      try {
        this._initFromOptions(options && options.processorOptions);
      } catch (err) {
        this._failStart("EXCEPTION", String(err));
      }
    }

    _failStart(code, message) {
      this._ready = false;
      this._ex = null;
      this.port.postMessage({ type: "error", code, message });
    }

    _initFromOptions(po) {
      if (!po || !po.manifest || po.manifest.schema !== "adsp-wasm32-bundle-v1") {
        this._failStart("MANIFEST", "missing or invalid adsp-wasm32-bundle-v1 manifest");
        return;
      }
      const m = po.manifest;
      const variant = po.variant === "shared" ? "shared" : "unshared";
      const qSize = Number.isInteger(po.renderQuantumSize) && po.renderQuantumSize > 0
        ? po.renderQuantumSize
        : 128;
      const bus = resolveBusLayout(m, po.busLayout);
      if (!bus) {
        this._failStart("BUS_LAYOUT", "bus layout missing or disagrees with manifest");
        return;
      }

      let mod = po.wasmModule || null;
      if (!mod) {
        if (!(po.wasmBytes instanceof Uint8Array)) {
          this._failStart("MODULE", "missing wasmModule and wasmBytes");
          return;
        }
        mod = new WebAssembly.Module(po.wasmBytes);
      }

      const inst = new WebAssembly.Instance(mod);
      const ex = inst.exports;
      if (!(ex.memory instanceof WebAssembly.Memory)) {
        this._failStart("EXPORT", "missing or invalid memory export");
        return;
      }
      for (let i = 0; i < REQUIRED_FN_EXPORTS.length; i++) {
        if (typeof ex[REQUIRED_FN_EXPORTS[i]] !== "function") {
          this._failStart("EXPORT", `missing or non-function export ${REQUIRED_FN_EXPORTS[i]}`);
          return;
        }
      }

      const buf = ex.memory.buffer;
      const isSab = typeof SharedArrayBuffer !== "undefined" && buf instanceof SharedArrayBuffer;
      if ((variant === "shared") !== isSab) {
        this._failStart("MEMORY_VARIANT", `memory buffer does not match ${variant} variant`);
        return;
      }

      const boundsErr = validateManifestLayoutBounds(m, buf.byteLength);
      if (boundsErr) {
        this._failStart("LAYOUT_BOUNDS", boundsErr);
        return;
      }

      let manifestHash;
      try {
        if (typeof m.layout_hash !== "string" || !/^[0-9]+$/.test(m.layout_hash)) {
          this._failStart("LAYOUT_HASH", "malformed manifest layout_hash");
          return;
        }
        manifestHash = BigInt(m.layout_hash);
      } catch (err) {
        this._failStart("LAYOUT_HASH", String(err));
        return;
      }

      // §5.6: compare EVERY scalar and indexed getter with the manifest BEFORE `init` or any setup write.
      if ((ex.abi_version() | 0) !== ADSP_ABI || m.abi_version !== ADSP_ABI) {
        this._failStart("ABI", "ABI version mismatch");
        return;
      }
      if (BigInt.asUintN(64, ex.layout_hash()) !== manifestHash) {
        this._failStart("LAYOUT_HASH", "module layout_hash does not match manifest");
        return;
      }
      if (
        (ex.slab_offset() >>> 0) !== m.slab_offset ||
        (ex.slab_bytes() >>> 0) !== m.slab_bytes ||
        (ex.max_frames() | 0) !== m.max_frames ||
        (ex.channels_in() | 0) !== m.channels_in ||
        (ex.channels_out() | 0) !== m.channels_out ||
        (ex.latency_frames() | 0) !== m.latency_frames ||
        (ex.ring_capacity() >>> 0) !== m.ring_cap ||
        (ex.mailbox_offset() >>> 0) !== m.wasm_offsets.mailbox
      ) {
        this._failStart("GETTER_MISMATCH", "module scalar getters disagree with manifest");
        return;
      }

      const chIn = m.channels_in;
      const chOut = m.channels_out;
      const inAddrs = new Int32Array(chIn);
      const outAddrs = new Int32Array(chOut);
      for (let i = 0; i < chIn; i++) {
        const a = ex.io_in_offset(i) | 0;
        if (a < 0 || a !== m.wasm_offsets.io_in[i]) {
          this._failStart("IO_IN_ADDR", `io_in_offset(${i}) mismatch`);
          return;
        }
        inAddrs[i] = a;
      }
      for (let i = 0; i < chOut; i++) {
        const a = ex.io_out_offset(i) | 0;
        if (a < 0 || a !== m.wasm_offsets.io_out[i]) {
          this._failStart("IO_OUT_ADDR", `io_out_offset(${i}) mismatch`);
          return;
        }
        outAddrs[i] = a;
      }

      const nTables = Array.isArray(m.tables) ? m.tables.length : 0;
      if (m.table_count !== nTables || !Array.isArray(m.wasm_offsets.table_stage) || m.wasm_offsets.table_stage.length !== nTables) {
        this._failStart("TABLE_META", "manifest table metadata mismatch");
        return;
      }
      for (let t = 0; t < nTables; t++) {
        const off = ex.table_stage_offset(t) | 0;
        const mOff = m.wasm_offsets.table_stage[t];
        const tb = m.tables[t];
        if (
          off < 0 ||
          off !== mOff ||
          !tb || tb.id !== t || tb.stage_offset !== mOff ||
          !Number.isInteger(tb.length) || tb.length <= 0 ||
          (off & 3) !== 0 || off + tb.length * 4 > buf.byteLength
        ) {
          this._failStart("TABLE_STAGE_ADDR", `table_stage_offset(${t}) mismatch or out of bounds`);
          return;
        }
      }

      const nBanks = Array.isArray(m.banks) ? m.banks.length : 0;
      if (m.bank_count !== nBanks || !Array.isArray(m.wasm_offsets.bank_stage) || m.wasm_offsets.bank_stage.length !== nBanks) {
        this._failStart("BANK_META", "manifest bank metadata mismatch");
        return;
      }
      for (let b = 0; b < nBanks; b++) {
        const off = ex.bank_stage_offset(b) | 0;
        const mOff = m.wasm_offsets.bank_stage[b];
        const bk = m.banks[b];
        if (
          off < 0 ||
          off !== mOff ||
          !bk || bk.id !== b ||
          !Number.isInteger(bk.size) || bk.size <= 0 ||
          (off & 7) !== 0 || off + bk.size * 8 > buf.byteLength
        ) {
          this._failStart("BANK_STAGE_ADDR", `bank_stage_offset(${b}) mismatch or out of bounds`);
          return;
        }
      }

      const maxFrames = m.max_frames;
      if (maxFrames < qSize) {
        this._failStart("QUANTUM_SIZE", `max_frames (${maxFrames}) < renderQuantumSize (${qSize})`);
        return;
      }

      const sr = getSampleRate();
      if (!Number.isInteger(sr) || sr <= 0) {
        this._failStart("INIT", `unsupported non-integer sampleRate (${sr})`);
        return;
      }
      const irc = ex.init(sr) | 0;
      if (irc !== ADSP_OK) {
        this._failStart("INIT", `kernel init(${sr}) failed with rc=${irc}`);
        return;
      }

      if (!this._applySetup(ex, buf, m, po)) return;

      this._variant = variant;
      this._manifest = m;
      this._ex = ex;
      this._memBuf = buf;
      this._hdrI32 = new Int32Array(buf);
      this._mbDv = new DataView(buf);
      this._ioInAddrs = inAddrs;
      this._ioOutAddrs = outAddrs;
      this._maxFrames = maxFrames;
      this._ringCap = m.ring_cap >>> 0;
      this._groupCap = m.group_cap | 0;
      this._prodIdx = ((m.slab_offset >>> 0) + (m.header_offsets.prod >>> 0)) >>> 2;
      this._consIdx = ((m.slab_offset >>> 0) + (m.header_offsets.cons >>> 0)) >>> 2;
      this._mbBase = m.wasm_offsets.mailbox >>> 0;
      this._bus = bus;
      this._pendingGap = true;
      this._lastValidGen = -1;
      this._lead = 0;
      this._grantOut = false;
      this._grantMsg = { type: "grant", slots: this._groupCap };
      this._buildViews(qSize);
      this._ready = true;

      if (variant === "shared") {
        this.port.postMessage({
          type: "ready",
          variant: "shared",
          sampleRate: sr,
          maxFrames,
          latencyFrames: m.latency_frames | 0,
          memoryBuffer: buf,
        });
      } else {
        this.port.postMessage({
          type: "ready",
          variant: "unshared",
          sampleRate: sr,
          maxFrames,
          latencyFrames: m.latency_frames | 0,
        });
        this._maybeGrant();
      }
    }

    _applySetup(ex, buf, m, po) {
      if (po.setupParams !== undefined && po.setupParams !== null) {
        if (!Array.isArray(po.setupParams)) {
          this._failStart("SETUP_PARAM", "setupParams must be an array");
          return false;
        }
        for (let i = 0; i < po.setupParams.length; i++) {
          const sp = po.setupParams[i];
          if (
            !sp ||
            !Number.isInteger(sp.id) ||
            sp.id < 0 ||
            sp.id >= m.param_count ||
            typeof sp.value !== "number"
          ) {
            this._failStart("SETUP_PARAM", `invalid setupParams[${i}]`);
            return false;
          }
          const rc = ex.param_set(sp.id, sp.value) | 0;
          if (rc !== ADSP_OK) {
            this._failStart("SETUP_PARAM", `param_set(${sp.id}) failed rc=${rc}`);
            return false;
          }
        }
      }

      if (po.setupTables !== undefined && po.setupTables !== null) {
        if (!Array.isArray(po.setupTables)) {
          this._failStart("SETUP_TABLE", "setupTables must be an array");
          return false;
        }
        for (let i = 0; i < po.setupTables.length; i++) {
          const st = po.setupTables[i];
          if (!st || !Number.isInteger(st.id) || st.id < 0 || st.id >= m.table_count) {
            this._failStart("SETUP_TABLE", `invalid setupTables[${i}] id`);
            return false;
          }
          const tb = m.tables[st.id];
          const vals = st.values;
          if (
            !vals ||
            typeof vals.length !== "number" ||
            vals.length !== tb.length
          ) {
            this._failStart("SETUP_TABLE", `setupTables[${i}] length mismatch`);
            return false;
          }
          const off = m.wasm_offsets.table_stage[st.id];
          if ((off & 3) !== 0 || off + tb.length * 4 > buf.byteLength) {
            this._failStart("SETUP_TABLE", `setupTables[${i}] stage out of bounds`);
            return false;
          }
          const view = new Float32Array(buf, off, tb.length);
          view.set(vals);
          const rc = ex.table_commit(st.id, tb.length) | 0;
          if (rc !== ADSP_OK) {
            this._failStart("SETUP_TABLE", `table_commit(${st.id}) failed rc=${rc}`);
            return false;
          }
        }
      }

      if (po.setupBanks !== undefined && po.setupBanks !== null) {
        if (!Array.isArray(po.setupBanks)) {
          this._failStart("SETUP_BANK", "setupBanks must be an array");
          return false;
        }
        for (let i = 0; i < po.setupBanks.length; i++) {
          const sb = po.setupBanks[i];
          if (!sb || !Number.isInteger(sb.id) || sb.id < 0 || sb.id >= m.bank_count) {
            this._failStart("SETUP_BANK", `invalid setupBanks[${i}] id`);
            return false;
          }
          const bk = m.banks[sb.id];
          const coeffs = sb.coeffs;
          if (
            !coeffs ||
            typeof coeffs.length !== "number" ||
            coeffs.length !== bk.size
          ) {
            this._failStart("SETUP_BANK", `setupBanks[${i}] length mismatch`);
            return false;
          }
          const off = m.wasm_offsets.bank_stage[sb.id];
          if ((off & 7) !== 0 || off + bk.size * 8 > buf.byteLength) {
            this._failStart("SETUP_BANK", `setupBanks[${i}] stage out of bounds`);
            return false;
          }
          const view = new Float64Array(buf, off, bk.size);
          view.set(coeffs);
          const rc = ex.bank_commit(sb.id, bk.size) | 0;
          if (rc !== ADSP_OK) {
            this._failStart("SETUP_BANK", `bank_commit(${sb.id}) failed rc=${rc}`);
            return false;
          }
        }
      }
      return true;
    }

    _buildViews(frames) {
      const buf = this._memBuf;
      const inA = this._ioInAddrs;
      const outA = this._ioOutAddrs;
      const inV = new Array(inA.length);
      const outV = new Array(outA.length);
      for (let i = 0; i < inA.length; i++) inV[i] = new Float32Array(buf, inA[i], frames);
      for (let i = 0; i < outA.length; i++) outV[i] = new Float32Array(buf, outA[i], frames);
      this._ioInViews = inV;
      this._ioOutViews = outV;
      this._viewFrames = frames;
    }

    _freeSlots() {
      const a = this._hdrI32;
      const prod = this._variant === "shared"
        ? (Atomics.load(a, this._prodIdx) >>> 0)
        : (a[this._prodIdx] >>> 0);
      const cons = this._variant === "shared"
        ? (Atomics.load(a, this._consIdx) >>> 0)
        : (a[this._consIdx] >>> 0);
      const used = (prod - cons) >>> 0;
      return used >= this._ringCap ? 0 : (this._ringCap - used);
    }

    _maybeGrant() {
      if (this._disposed || !this._ready || this._variant !== "unshared") return;
      if (this._grantOut) return;
      if (this._freeSlots() >= this._groupCap) {
        this._grantOut = true;
        this.port.postMessage(this._grantMsg);
      }
    }

    _onMessage(msg) {
      if (!msg || typeof msg !== "object") return;
      if (msg.type === "probe") {
        this.port.postMessage({
          type: "probe_reply",
          probeId: msg.probeId ?? 0,
          processCalls: this.processCalls,
          postDisposeProcessCalls: this.postDisposeProcessCalls,
          kernelCalls: this.kernelCalls,
          currentFrame: getCurrentFrame(),
          disposed: this._disposed,
        });
        return;
      }
      if (this._disposed) return;
      if (msg.type === "dispose") {
        this._disposed = true;
        this._ready = false;
        this._ex = null;
        this._grantOut = false;
        this.port.postMessage({ type: "disposed" });
        return;
      }
      if (msg.type === "answer" && this._variant === "unshared" && this._ready) {
        this._handleAnswer(msg.events);
      }
    }

    _handleAnswer(events) {
      if (!this._grantOut) {
        this.rejectedAnswers++;
        return;
      }
      try {
        const m = this._manifest;
        if (!Array.isArray(events)) {
          this.rejectedAnswers++;
          return;
        }
        const snap = snapshotEvents(events, true);
        const vrc = validateEventBatch(m, snap, true);
        if (vrc !== ADSP_OK) {
          this.rejectedAnswers++;
          return;
        }
        const pos = this._ex.position() >>> 0;
        let lead = this._lead;
        let raised = 0;
        const dv = this._mbDv;
        const mb = this._mbBase;
        const n = snap.length;
        let i = 0;
        while (i < n) {
          const sz = classifyEventUnit(m, snap, i, true);
          const off = snap[i].offset | 0;
          const eff = off < lead ? lead : off;
          if (eff > off) raised++;
          const when = (pos + eff) >>> 0;
          for (let j = 0; j < sz; j++) {
            const e = snap[i + j];
            writeEventRecord(dv, mb + (i + j) * ADSP_EV_STRIDE, e.kind, e.flags, e.target, when, e.group, e.value);
          }
          lead = eff;
          i += sz;
        }
        const rc = this._ex.ring_push_n(n) | 0;
        if (rc === ADSP_OK) {
          this._lead = lead;
          this.raisedStamps += raised;
        } else {
          this.rejectedAnswers++;
        }
      } catch (_) {
        this.rejectedAnswers++;
      } finally {
        this._grantOut = false;
        this._maybeGrant();
      }
    }

    // Zero-GC steady-state audio callback (§§8.3, 8.5).
    process(inputs, outputs, _parameters) {
      if (this._disposed) {
        this.postDisposeProcessCalls++;
        return false;
      }
      this.processCalls++;
      if (!this._ready) {
        zeroAllOutputs(outputs);
        return true;
      }

      const bus = this._bus;
      const outW = bus.outBusWidths;
      const outBase = bus.outBusBases;
      const nOutBuses = outW.length;

      // 1. Validate output bus shape before touching slab.
      let frames = -1;
      let shapeOk = outputs !== null && outputs !== undefined && outputs.length >= nOutBuses;
      if (shapeOk) {
        for (let b = 0; b < nOutBuses; b++) {
          const ob = outputs[b];
          const w = outW[b];
          if (!ob || ob.length !== w) {
            shapeOk = false;
            break;
          }
          for (let c = 0; c < w; c++) {
            const ch = ob[c];
            if (!ch) {
              shapeOk = false;
              break;
            }
            const len = ch.length | 0;
            if (frames < 0) frames = len;
            else if (len !== frames) {
              shapeOk = false;
              break;
            }
          }
          if (!shapeOk) break;
        }
      }
      if (!shapeOk || frames <= 0 || frames > this._maxFrames) {
        this.shapeErrors++;
        if (bus.hasCapture) this._pendingGap = true;
        zeroAllOutputs(outputs);
        return true;
      }

      if (frames !== this._viewFrames) {
        this._buildViews(frames);
        this.viewResizeCount++;
      }

      // 2. Copy declared input buses + evaluate §8.5 capture-generation validity.
      const inV = this._ioInViews;
      const inW = bus.inBusWidths;
      const inBase = bus.inBusBases;
      const inCap = bus.inBusIsCap;
      const nInBuses = inW.length;
      let capValid = false;
      let capGen = -1;

      for (let b = 0; b < nInBuses; b++) {
        const w = inW[b];
        const base = inBase[b];
        const ib = inputs && b < inputs.length ? inputs[b] : null;
        if (inCap[b] === 0) {
          for (let c = 0; c < w; c++) {
            const src = ib && c < ib.length ? ib[c] : null;
            if (src && src.length === frames) inV[base + c].set(src);
            else inV[base + c].fill(0);
          }
        } else {
          let ok = ib !== null && ib !== undefined && ib.length > w;
          let m0 = 0;
          if (ok) {
            const mCh = ib[w];
            if (!mCh || mCh.length !== frames) {
              ok = false;
            } else {
              m0 = mCh[0];
              if (!(m0 >= GEN_MIN && m0 < GEN_MAX) || m0 !== (m0 | 0)) {
                ok = false;
              } else {
                for (let f = 1; f < frames; f++) {
                  if (mCh[f] !== m0) {
                    ok = false;
                    break;
                  }
                }
              }
            }
            if (ok) {
              for (let c = 0; c < w; c++) {
                if (!ib[c] || ib[c].length !== frames) {
                  ok = false;
                  break;
                }
              }
            }
          }
          const valView = inV[bus.valFlatIdx];
          if (!ok) {
            for (let c = 0; c < w; c++) inV[base + c].fill(0);
            valView.fill(0);
            this._pendingGap = true;
            this.captureAbsentQuanta++;
          } else {
            for (let c = 0; c < w; c++) inV[base + c].set(ib[c]);
            valView.fill(1);
            if (this._pendingGap || (this._lastValidGen >= 0 && m0 !== this._lastValidGen)) {
              valView[0] = 0;
            }
            capValid = true;
            capGen = m0;
          }
        }
      }

      // 3. Execute kernel.
      this.kernelCalls++;
      const rc = this._ex.process(frames) | 0;
      if (rc < 0) {
        this.kernelErrors++;
        if (bus.hasCapture) this._pendingGap = true;
        zeroAllOutputs(outputs);
        return true;
      }

      // 4. Copy outputs back and advance lead / capture generation state.
      const outV = this._ioOutViews;
      for (let b = 0; b < nOutBuses; b++) {
        const ob = outputs[b];
        const w = outW[b];
        const base = outBase[b];
        for (let c = 0; c < w; c++) ob[c].set(outV[base + c]);
      }

      if (this._lead > frames) this._lead -= frames;
      else this._lead = 0;

      if (capValid) {
        this._lastValidGen = capGen;
        this._pendingGap = false;
      }

      // In steady-state zero-event unshared mode, _grantOut stays true (zero postMessage / zero GC).
      if (this._variant === "unshared" && !this._grantOut) {
        this._maybeGrant();
      }
      return true;
    }
  };
}

// Register the production AudioWorkletProcessor when loaded inside an AudioWorkletGlobalScope.
export function registerAdspProcessor(name = "adsp-audio-worklet") {
  if (typeof globalThis.AudioWorkletProcessor === "function" && typeof globalThis.registerProcessor === "function") {
    const Cls = createAdspProcessorClass(
      globalThis.AudioWorkletProcessor,
      () => globalThis.sampleRate,
      () => globalThis.currentFrame,
    );
    globalThis.registerProcessor(name, Cls);
    return Cls;
  }
  return null;
}

registerAdspProcessor();

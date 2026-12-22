// Alien audio_rt AudioWorkletProcessor core (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 8.3, 8.5).
// Steady-state `process()` allocates zero JS objects, closures, or typed-array views.

import {
  ADSP_ABI, ADSP_EV_STRIDE, ADSP_OK, EV_BANK, EV_FLAG_HEAD, EV_FLAG_MEMBER, EV_FLAG_SINGLE,
  EV_PARAM, EV_PARAM_GROUP, GEN_MAX, GEN_MIN, classifyEventUnit, freezeBanks, snapshotEvents,
  validateEventBatch, validateManifestLayoutBounds, writeEventRecord,
} from "./adsp_ring.mjs";

export const ADSP_RACK_LATENCY = 512, ADSP_SWAP_FADE_FRAMES = 64;

// Build exact endpoint-continuous 64-frame raised-cosine blend table: w(0) === 0.0, w(63) === 1.0.
export function buildSwapFadeTable() {
  const tbl = new Float64Array(ADSP_SWAP_FADE_FRAMES), denom = ADSP_SWAP_FADE_FRAMES - 1;
  for (let t = 0; t < ADSP_SWAP_FADE_FRAMES; t++) tbl[t] = 0.5 - 0.5 * Math.cos((Math.PI * t) / denom);
  tbl[0] = 0.0; tbl[denom] = 1.0;
  return tbl;
}

const REQUIRED_FN_EXPORTS = [
  "abi_version", "layout_hash", "slab_offset", "slab_bytes", "max_frames", "channels_in", "channels_out",
  "latency_frames", "ring_capacity", "mailbox_offset", "io_in_offset", "io_out_offset", "table_stage_offset",
  "bank_stage_offset", "init", "param_set", "table_commit", "bank_commit", "position", "ring_push_n", "process",
];

function busesMatch(a, b) {
  if (!a || !b || !Array.isArray(a.inputs) || !Array.isArray(b.inputs) || !Array.isArray(a.outputs) || !Array.isArray(b.outputs)) return false;
  if (a.inputs.length !== b.inputs.length || a.outputs.length !== b.outputs.length) return false;
  for (let i = 0; i < a.inputs.length; i++)
    if (!a.inputs[i] || !b.inputs[i] || a.inputs[i].kind !== b.inputs[i].kind || a.inputs[i].width !== b.inputs[i].width) return false;
  for (let i = 0; i < a.outputs.length; i++)
    if (!a.outputs[i] || !b.outputs[i] || (a.outputs[i].kind || "audio") !== (b.outputs[i].kind || "audio") || a.outputs[i].width !== b.outputs[i].width) return false;
  return true;
}

// Resolve and validate bus descriptors from `manifest.buses` (rejecting any contradictory caller `busLayout`).
export function resolveBusLayout(manifest, callerLayout) {
  if (!manifest || !Number.isInteger(manifest.channels_in) || !Number.isInteger(manifest.channels_out)) return null;
  const chIn = manifest.channels_in, chOut = manifest.channels_out, mBuses = manifest.buses;
  if (chIn < 0 || chOut <= 0 || !mBuses || !Array.isArray(mBuses.inputs) || !Array.isArray(mBuses.outputs)) return null;
  if (callerLayout && !busesMatch(mBuses, callerLayout)) return null;

  let audioInCount = 0, totalIn = 0, capBusIdx = -1, capWidth = 0, capFlatBase = -1, valFlatIdx = -1;
  const inBusWidths = [], inBusBases = [], inBusIsCap = [], outBusWidths = [], outBusBases = [];
  for (const b of mBuses.inputs) {
    if (!b || !Number.isInteger(b.width) || b.width <= 0 || (b.offset !== undefined && b.offset !== totalIn)) return null;
    if (b.kind === "validity") {
      if (b.width !== 1 || valFlatIdx >= 0) return null;
      valFlatIdx = totalIn; totalIn += 1;
    } else if (b.kind === "capture" || b.kind === "audio") {
      const isCap = b.kind === "capture";
      if (isCap) { if (capBusIdx >= 0) return null; capBusIdx = audioInCount; capWidth = b.width; capFlatBase = totalIn; }
      inBusWidths.push(b.width); inBusBases.push(totalIn); inBusIsCap.push(isCap ? 1 : 0);
      audioInCount++; totalIn += b.width;
    } else return null;
  }
  if (totalIn !== chIn || (capBusIdx >= 0) !== (valFlatIdx >= 0)) return null;

  let totalOut = 0;
  for (const b of mBuses.outputs) {
    if (!b || (b.kind && b.kind !== "audio") || !Number.isInteger(b.width) || b.width <= 0 || (b.offset !== undefined && b.offset !== totalOut)) return null;
    outBusWidths.push(b.width); outBusBases.push(totalOut); totalOut += b.width;
  }
  if (totalOut !== chOut) return null;

  return {
    inBusWidths: new Int32Array(inBusWidths), inBusBases: new Int32Array(inBusBases), inBusIsCap: new Uint8Array(inBusIsCap),
    outBusWidths: new Int32Array(outBusWidths), outBusBases: new Int32Array(outBusBases),
    hasCapture: capBusIdx >= 0, capBusIdx, capWidth, capFlatBase, valFlatIdx,
  };
}

function zeroAllOutputs(outputs) {
  if (!outputs) return;
  for (let b = 0; b < outputs.length; b++) {
    const bus = outputs[b];
    if (bus) for (let c = 0; c < bus.length; c++) if (bus[c]) bus[c].fill(0);
  }
}

function copyScratchToOutputs(outputs, outW, outBase, scr, frames) {
  for (let b = 0; b < outW.length; b++) {
    const ob = outputs[b], w = outW[b], base = outBase[b];
    for (let c = 0; c < w; c++) {
      const dst = ob[c], src = scr[base + c];
      for (let i = 0; i < frames; i++) dst[i] = src[i];
    }
  }
}

function makeIoViews(buf, addrs, frames) {
  const out = new Array(addrs.length);
  for (let i = 0; i < addrs.length; i++) out[i] = new Float32Array(buf, addrs[i], frames);
  return out;
}

// Non-capturing zero-GC pool writer used by steady-state shared-mode swap event mirroring.
function setPoolEvent(pool, idx, kind, flags, target, whenVal, group, value) {
  const d = pool[idx];
  d.kind = kind; d.flags = flags; d.target = target;
  d.when = whenVal; d.offset = 0; d.group = group; d.value = value;
}

// Strict nested Map lookup for bank matching by (name:string, size:int, unit_size:int, partial:bool)
// with zero string/boolean coercion (`1 !== "1"`, `"false"` rejected) and zero `toString()` on untrusted objects.
function buildStrictBankMap(banksA, banksB, nBanksA, nBanksB) {
  const out = new Int32Array(nBanksA).fill(-1);
  if (!Array.isArray(banksA) || !Array.isArray(banksB)) return out;
  const root = new Map();
  for (const bB of banksB) {
    if (!bB || typeof bB.name !== "string" || !Number.isInteger(bB.id) || bB.id < 0 || bB.id >= nBanksB) continue;
    if (!Number.isInteger(bB.size) || !Number.isInteger(bB.unit_size) || typeof bB.partial !== "boolean") continue;
    let mSize = root.get(bB.name);
    if (!mSize) { mSize = new Map(); root.set(bB.name, mSize); }
    let mUnit = mSize.get(bB.size);
    if (!mUnit) { mUnit = new Map(); mSize.set(bB.size, mUnit); }
    let mPart = mUnit.get(bB.unit_size);
    if (!mPart) { mPart = new Map(); mUnit.set(bB.unit_size, mPart); }
    if (!mPart.has(bB.partial)) mPart.set(bB.partial, bB.id);
  }
  for (const bA of banksA) {
    if (!bA || typeof bA.name !== "string" || !Number.isInteger(bA.id) || bA.id < 0 || bA.id >= nBanksA) continue;
    if (!Number.isInteger(bA.size) || !Number.isInteger(bA.unit_size) || typeof bA.partial !== "boolean") continue;
    const mSize = root.get(bA.name);
    const mUnit = mSize ? mSize.get(bA.size) : null;
    const mPart = mUnit ? mUnit.get(bA.unit_size) : null;
    const bid = mPart ? mPart.get(bA.partial) : undefined;
    if (bid !== undefined) out[bA.id] = bid;
  }
  return out;
}

// Apply persistent power-of-two (512-frame) compensation delay line across all output channels (zero allocation).
function applyCompDelay(srcViews, rings, wp0, delay, dstViews, frames) {
  const nCh = srcViews.length;
  if (delay <= 0) { for (let c = 0; c < nCh; c++) dstViews[c].set(srcViews[c]); return wp0; }
  const mask = ADSP_RACK_LATENCY - 1, off = ADSP_RACK_LATENCY - delay;
  let wpEnd = wp0;
  for (let c = 0; c < nCh; c++) {
    const src = srcViews[c], dst = dstViews[c], ring = rings[c];
    let p = wp0;
    for (let i = 0; i < frames; i++) { dst[i] = ring[(p + off) & mask]; ring[p] = src[i]; p = (p + 1) & mask; }
    wpEnd = p;
  }
  return wpEnd;
}

const slotErr = (code, message) => ({ ok: false, code, message });

// Build an AudioWorkletProcessor subclass bound to the given host base class and clock getters.
export function createAdspProcessorClass(BaseClass, getSampleRate, getCurrentFrame) {
  return class AdspAudioWorkletProcessor extends BaseClass {
    constructor(options) {
      super(options);
      this._ready = false; this._disposed = false; this._variant = "unshared"; this._sampleRate = 0;
      this._manifest = null; this._ex = null; this._memBuf = null; this._hdrI32 = null; this._mbDv = null;
      this._ioInViews = null; this._ioOutViews = null; this._ioInAddrs = null; this._ioOutAddrs = null;
      this._viewFrames = 0; this._maxFrames = 0; this._ringCap = 0; this._groupCap = 0;
      this._prodIdx = 0; this._consIdx = 0; this._mbBase = 0; this._ringBase = 0; this._ringMask = 0;
      this._bus = null; this._pendingGap = true; this._lastValidGen = -1; this._lead = 0;
      this._grantOut = false; this._paramVals = null; this._paramHas = null;
      // Reusable fixed-shape messages mutated in place: zero JS heap allocation inside process() on grant/swap retire/abort.
      // postMessage() structured-clones synchronously at the MessagePort boundary, so later in-place mutation is safe.
      this._grantMsg = { type: "grant", slots: 0 };
      this._swapDoneMsg = { type: "swap_complete", swapId: 0, latencyFrames: 0, rackLatency: ADSP_RACK_LATENCY, memoryBuffer: null };
      this._swapAbortMsg = { type: "swap_aborted", swapId: 0, rc: 0 };
      this._rackMode = false; this._rackLatency = ADSP_RACK_LATENCY;
      this._compA = null; this._compB = null; this._compWpA = 0; this._compWpB = 0; this._delayA = 0; this._delayB = 0;
      this._scratchA = null; this._scratchB = null; this._fadeTable = null;
      this._slotB = null; this._paramMapAtoB = null; this._bankMapAtoB = null;
      this._swapId = 0; this._swapPrerollLeft = 0; this._swapFadePos = 0;
      this._mirrorCursorA = 0; this._mirrorPoolA = null; this._mirrorPoolB = null; this._mirrorMem = null;
      this.processCalls = 0; this.postDisposeProcessCalls = 0; this.kernelCalls = 0; this.shapeErrors = 0;
      this.kernelErrors = 0; this.viewResizeCount = 0; this.raisedStamps = 0; this.rejectedAnswers = 0;
      this.captureAbsentQuanta = 0; this.swapCount = 0; this.rejectedSwaps = 0;

      this.port.onmessage = (ev) => this._onMessage(ev.data);
      try { this._initFromOptions(options && options.processorOptions); }
      catch (err) { this._failStart("EXCEPTION", String(err)); }
    }

    _failStart(code, message) {
      this._ready = false; this._ex = null;
      this.port.postMessage({ type: "error", code, message });
    }

    _clearSwapState() {
      this._slotB = null; this._paramMapAtoB = null; this._bankMapAtoB = null;
      this._mirrorCursorA = 0; this._swapPrerollLeft = 0; this._swapFadePos = 0;
      this._delayB = 0; this._compWpB = 0;
    }

    _instantiateSlot(po, sr, qSize) {
      if (!po || !po.manifest || po.manifest.schema !== "adsp-wasm32-bundle-v1")
        return slotErr("MANIFEST", "missing or invalid adsp-wasm32-bundle-v1 manifest");
      const m = po.manifest, variant = po.variant === "shared" ? "shared" : "unshared";
      const bus = resolveBusLayout(m, po.busLayout);
      if (!bus) return slotErr("BUS_LAYOUT", "bus layout missing or disagrees with manifest");

      let mod = po.wasmModule || null;
      if (!mod) {
        if (!(po.wasmBytes instanceof Uint8Array)) return slotErr("MODULE", "missing wasmModule and wasmBytes");
        mod = new WebAssembly.Module(po.wasmBytes);
      }
      const ex = new WebAssembly.Instance(mod).exports;
      if (!(ex.memory instanceof WebAssembly.Memory)) return slotErr("EXPORT", "missing or invalid memory export");
      for (const fn of REQUIRED_FN_EXPORTS) if (typeof ex[fn] !== "function") return slotErr("EXPORT", `missing or non-function export ${fn}`);

      const buf = ex.memory.buffer;
      const isSab = typeof SharedArrayBuffer !== "undefined" && buf instanceof SharedArrayBuffer;
      if ((variant === "shared") !== isSab) return slotErr("MEMORY_VARIANT", `memory buffer does not match ${variant} variant`);
      const boundsErr = validateManifestLayoutBounds(m, buf.byteLength);
      if (boundsErr) return slotErr("LAYOUT_BOUNDS", boundsErr);

      let manifestHash;
      try {
        if (typeof m.layout_hash !== "string" || !/^[0-9]+$/.test(m.layout_hash)) return slotErr("LAYOUT_HASH", "malformed manifest layout_hash");
        manifestHash = BigInt(m.layout_hash);
      } catch (err) { return slotErr("LAYOUT_HASH", String(err)); }

      if ((ex.abi_version() | 0) !== ADSP_ABI || m.abi_version !== ADSP_ABI) return slotErr("ABI", "ABI version mismatch");
      if (BigInt.asUintN(64, ex.layout_hash()) !== manifestHash) return slotErr("LAYOUT_HASH", "module layout_hash does not match manifest");
      if ((ex.slab_offset() >>> 0) !== m.slab_offset || (ex.slab_bytes() >>> 0) !== m.slab_bytes ||
          (ex.max_frames() | 0) !== m.max_frames || (ex.channels_in() | 0) !== m.channels_in ||
          (ex.channels_out() | 0) !== m.channels_out || (ex.latency_frames() | 0) !== m.latency_frames ||
          (ex.ring_capacity() >>> 0) !== m.ring_cap || (ex.mailbox_offset() >>> 0) !== m.wasm_offsets.mailbox)
        return slotErr("GETTER_MISMATCH", "module scalar getters disagree with manifest");

      const chIn = m.channels_in, chOut = m.channels_out;
      const inAddrs = new Uint32Array(chIn);
      const outAddrs = new Uint32Array(chOut);
      for (let i = 0; i < chIn; i++) {
        const a = ex.io_in_offset(i) >>> 0;
        if (a !== m.wasm_offsets.io_in[i]) return slotErr("IO_IN_ADDR", `io_in_offset(${i}) mismatch`);
        inAddrs[i] = a;
      }
      for (let i = 0; i < chOut; i++) {
        const a = ex.io_out_offset(i) >>> 0;
        if (a !== m.wasm_offsets.io_out[i]) return slotErr("IO_OUT_ADDR", `io_out_offset(${i}) mismatch`);
        outAddrs[i] = a;
      }

      const nTables = Array.isArray(m.tables) ? m.tables.length : 0;
      if (m.table_count !== nTables || !Array.isArray(m.wasm_offsets.table_stage) || m.wasm_offsets.table_stage.length !== nTables)
        return slotErr("TABLE_META", "manifest table metadata mismatch");
      for (let t = 0; t < nTables; t++) {
        const off = ex.table_stage_offset(t) >>> 0, mOff = m.wasm_offsets.table_stage[t], tb = m.tables[t];
        if (off !== mOff || !tb || tb.id !== t || tb.stage_offset !== mOff || !Number.isInteger(tb.length) || tb.length <= 0 ||
            (off & 3) !== 0 || off + tb.length * 4 > buf.byteLength)
          return slotErr("TABLE_STAGE_ADDR", `table_stage_offset(${t}) mismatch or out of bounds`);
      }

      const nBanks = Array.isArray(m.banks) ? m.banks.length : 0;
      if (m.bank_count !== nBanks || !Array.isArray(m.wasm_offsets.bank_stage) || m.wasm_offsets.bank_stage.length !== nBanks)
        return slotErr("BANK_META", "manifest bank metadata mismatch");
      for (let b = 0; b < nBanks; b++) {
        const off = ex.bank_stage_offset(b) >>> 0, mOff = m.wasm_offsets.bank_stage[b], bk = m.banks[b];
        if (!bk || typeof bk.partial !== "boolean")
          return slotErr("BANK_META", `invalid bank[${b}] partial flag (must be boolean)`);
        if (off !== mOff || bk.id !== b || !Number.isInteger(bk.size) || bk.size <= 0 ||
            !Number.isInteger(bk.unit_size) || bk.unit_size <= 0 || (off & 7) !== 0 || off + bk.size * 8 > buf.byteLength)
          return slotErr("BANK_STAGE_ADDR", `bank_stage_offset(${b}) mismatch or out of bounds`);
      }
      const slotManifest = { ...m, banks: freezeBanks(m.banks) };

      const maxFrames = m.max_frames;
      if (maxFrames < qSize) return slotErr("QUANTUM_SIZE", `max_frames (${maxFrames}) < renderQuantumSize (${qSize})`);
      const irc = ex.init(sr) | 0;
      if (irc !== ADSP_OK) return slotErr("INIT", `kernel init(${sr}) failed with rc=${irc}`);
      const setupErr = this._applySetupSlot(ex, buf, m, po);
      if (setupErr) return setupErr;

      const nParams = Number.isInteger(m.param_count) && m.param_count > 0 ? m.param_count : 0;
      const paramVals = new Float64Array(nParams), paramHas = new Uint8Array(nParams);
      if (Array.isArray(po.setupParams)) {
        for (const sp of po.setupParams) if (sp && sp.id >= 0 && sp.id < nParams) { paramVals[sp.id] = sp.value; paramHas[sp.id] = 1; }
      }

      return {
        ok: true,
        slot: {
          variant, manifest: slotManifest, ex, memBuf: buf, hdrI32: new Int32Array(buf), mbDv: new DataView(buf),
          ioInAddrs: inAddrs, ioOutAddrs: outAddrs, ioInViews: makeIoViews(buf, inAddrs, qSize), ioOutViews: makeIoViews(buf, outAddrs, qSize),
          viewFrames: qSize, maxFrames, latencyFrames: m.latency_frames | 0, ringCap: m.ring_cap >>> 0, groupCap: m.group_cap | 0,
          prodIdx: ((m.slab_offset >>> 0) + (m.header_offsets.prod >>> 0)) >>> 2,
          consIdx: ((m.slab_offset >>> 0) + (m.header_offsets.cons >>> 0)) >>> 2,
          mbBase: m.wasm_offsets.mailbox >>> 0, ringBase: m.wasm_offsets.ring >>> 0, ringMask: ((m.ring_cap >>> 0) - 1) >>> 0,
          bus, lead: 0, paramVals, paramHas,
        },
      };
    }

    _initFromOptions(po) {
      const qSize = po && Number.isInteger(po.renderQuantumSize) && po.renderQuantumSize > 0 ? po.renderQuantumSize : 128;
      const sr = getSampleRate();
      if (!Number.isInteger(sr) || sr <= 0) { this._failStart("INIT", `unsupported non-integer sampleRate (${sr})`); return; }
      const rackMode = Boolean(po && po.rackMode);
      if (rackMode && po && po.manifest && (!Number.isInteger(po.manifest.latency_frames) || po.manifest.latency_frames < 0 || po.manifest.latency_frames > ADSP_RACK_LATENCY)) {
        this._failStart("RACK_LATENCY", `initial latency_frames (${po.manifest.latency_frames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
        return;
      }
      const res = this._instantiateSlot(po, sr, qSize);
      if (!res.ok) { this._failStart(res.code, res.message); return; }
      const s = res.slot;
      if (rackMode && (s.latencyFrames < 0 || s.latencyFrames > ADSP_RACK_LATENCY)) {
        this._failStart("RACK_LATENCY", `initial latency_frames (${s.latencyFrames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
        return;
      }
      this._sampleRate = sr; this._applyActiveSlot(s);
      this._pendingGap = true; this._lastValidGen = -1; this._grantOut = false; this._rackMode = rackMode;
      if (rackMode) {
        const chOut = s.manifest.channels_out;
        this._compA = Array.from({ length: chOut }, () => new Float32Array(ADSP_RACK_LATENCY));
        this._compB = Array.from({ length: chOut }, () => new Float32Array(ADSP_RACK_LATENCY));
        this._scratchA = Array.from({ length: chOut }, () => new Float32Array(s.maxFrames));
        this._scratchB = Array.from({ length: chOut }, () => new Float32Array(s.maxFrames));
        this._compWpA = 0; this._compWpB = 0; this._delayA = ADSP_RACK_LATENCY - s.latencyFrames; this._delayB = 0;
        this._fadeTable = buildSwapFadeTable();
      }
      this._ready = true;
      const readyMsg = {
        type: "ready", variant: s.variant, sampleRate: sr, maxFrames: s.maxFrames,
        latencyFrames: rackMode ? ADSP_RACK_LATENCY : s.latencyFrames, rackMode,
      };
      if (s.variant === "shared") { readyMsg.memoryBuffer = s.memBuf; this.port.postMessage(readyMsg); }
      else { this.port.postMessage(readyMsg); this._maybeGrant(); }
    }

    _applyActiveSlot(s) {
      this._variant = s.variant; this._manifest = s.manifest; this._ex = s.ex; this._memBuf = s.memBuf;
      this._hdrI32 = s.hdrI32; this._mbDv = s.mbDv; this._ioInAddrs = s.ioInAddrs; this._ioOutAddrs = s.ioOutAddrs;
      this._ioInViews = s.ioInViews; this._ioOutViews = s.ioOutViews; this._viewFrames = s.viewFrames;
      this._maxFrames = s.maxFrames; this._ringCap = s.ringCap; this._groupCap = s.groupCap;
      this._prodIdx = s.prodIdx; this._consIdx = s.consIdx; this._mbBase = s.mbBase;
      this._ringBase = s.ringBase; this._ringMask = s.ringMask; this._bus = s.bus; this._lead = s.lead;
      this._paramVals = s.paramVals; this._paramHas = s.paramHas; this._shadowCursorA = undefined;
      this._grantMsg.slots = s.groupCap;
    }

    _applySetupSlot(ex, buf, m, po) {
      if (po.setupParams != null) {
        if (!Array.isArray(po.setupParams)) return slotErr("SETUP_PARAM", "setupParams must be an array");
        for (let i = 0; i < po.setupParams.length; i++) {
          const sp = po.setupParams[i];
          if (!sp || !Number.isInteger(sp.id) || sp.id < 0 || sp.id >= m.param_count || typeof sp.value !== "number" || !Number.isFinite(sp.value))
            return slotErr("SETUP_PARAM", `invalid setupParams[${i}]`);
          const rc = ex.param_set(sp.id, sp.value) | 0;
          if (rc !== ADSP_OK) return slotErr("SETUP_PARAM", `param_set(${sp.id}) failed rc=${rc}`);
        }
      }
      const applyStage = (items, code, label, commitName, count, metaArr, offs, lenKey, valKey, elemBytes, ViewCtor, commitFn) => {
        if (items == null) return null;
        if (!Array.isArray(items)) return slotErr(code, `${label} must be an array`);
        for (let i = 0; i < items.length; i++) {
          const it = items[i];
          if (!it || !Number.isInteger(it.id) || it.id < 0 || it.id >= count) return slotErr(code, `invalid ${label}[${i}] id`);
          const need = metaArr[it.id][lenKey], vals = it[valKey], off = offs[it.id];
          if (!vals || typeof vals.length !== "number" || vals.length !== need) return slotErr(code, `${label}[${i}] length mismatch`);
          if ((off & (elemBytes - 1)) !== 0 || off + need * elemBytes > buf.byteLength) return slotErr(code, `${label}[${i}] stage out of bounds`);
          new ViewCtor(buf, off, need).set(vals);
          const rc = commitFn(it.id, need) | 0;
          if (rc !== ADSP_OK) return slotErr(code, `${commitName}(${it.id}) failed rc=${rc}`);
        }
        return null;
      };
      return applyStage(po.setupTables, "SETUP_TABLE", "setupTables", "table_commit", m.table_count, m.tables, m.wasm_offsets.table_stage, "length", "values", 4, Float32Array, ex.table_commit) ||
        applyStage(po.setupBanks, "SETUP_BANK", "setupBanks", "bank_commit", m.bank_count, m.banks, m.wasm_offsets.bank_stage, "size", "coeffs", 8, Float64Array, ex.bank_commit);
    }

    _buildViews(frames) {
      this._ioInViews = makeIoViews(this._memBuf, this._ioInAddrs, frames);
      this._ioOutViews = makeIoViews(this._memBuf, this._ioOutAddrs, frames);
      this._viewFrames = frames;
      if (this._slotB !== null) {
        const sb = this._slotB;
        sb.ioInViews = makeIoViews(sb.memBuf, sb.ioInAddrs, frames);
        sb.ioOutViews = makeIoViews(sb.memBuf, sb.ioOutAddrs, frames);
        sb.viewFrames = frames;
      }
    }

    _freeSlots() {
      const a = this._hdrI32, sh = this._variant === "shared";
      const prod = (sh ? Atomics.load(a, this._prodIdx) : a[this._prodIdx]) >>> 0;
      const cons = (sh ? Atomics.load(a, this._consIdx) : a[this._consIdx]) >>> 0;
      const used = (prod - cons) >>> 0;
      return used >= this._ringCap ? 0 : (this._ringCap - used);
    }

    _maybeGrant() {
      if (!this._disposed && this._ready && this._variant === "unshared" && !this._grantOut && this._freeSlots() >= this._groupCap) {
        this._grantOut = true;
        this.port.postMessage(this._grantMsg);
      }
    }

    _onMessage(msg) {
      if (!msg || typeof msg !== "object") return;
      if (msg.type === "probe") {
        this.port.postMessage({
          type: "probe_reply", probeId: msg.probeId ?? 0, processCalls: this.processCalls,
          postDisposeProcessCalls: this.postDisposeProcessCalls, kernelCalls: this.kernelCalls,
          currentFrame: getCurrentFrame(), disposed: this._disposed, rackMode: this._rackMode,
          swapCount: this.swapCount, rejectedSwaps: this.rejectedSwaps, swapActive: this._slotB !== null,
          activeLatencyFrames: this._manifest ? (this._manifest.latency_frames | 0) : -1,
        });
        return;
      }
      if (this._disposed) return;
      if (msg.type === "dispose") {
        this._disposed = true; this._ready = false; this._ex = null;
        this._clearSwapState(); this._shadowCursorA = undefined; this._grantOut = false;
        this.port.postMessage({ type: "disposed" });
      } else if (msg.type === "swap") this._handleSwap(msg);
      else if (msg.type === "answer" && this._variant === "unshared" && this._ready) this._handleAnswer(msg.events);
    }

    _rejectSwap(swapId, code, message) {
      this.rejectedSwaps++;
      this.port.postMessage({ type: "swap_rejected", swapId, code, message });
    }

    // Dual-slot modular rack hot-swap admission gate (section 6.3).
    _handleSwap(msg) {
      const swapId = msg.swapId ?? 0;
      try {
        const mA = this._manifest, mB = msg.manifest;
        if (!this._rackMode) return this._rejectSwap(swapId, "RACK_DISABLED", "hot-swap requires processorOptions.rackMode === true");
        if (!this._ready || !mA) return this._rejectSwap(swapId, "NOT_READY", "processor is not ready");
        if (this._slotB !== null) return this._rejectSwap(swapId, "SWAP_BUSY", "a dual-slot swap is already in progress");
        if (!mB || mB.schema !== "adsp-wasm32-bundle-v1") return this._rejectSwap(swapId, "MANIFEST", "missing or invalid incoming manifest");
        if (mB.channels_in !== mA.channels_in) return this._rejectSwap(swapId, "CHANNELS_IN", `channels_in mismatch (${mB.channels_in} !== ${mA.channels_in})`);
        if (mB.channels_out !== mA.channels_out) return this._rejectSwap(swapId, "CHANNELS_OUT", `channels_out mismatch (${mB.channels_out} !== ${mA.channels_out})`);
        if (mB.max_frames !== mA.max_frames) return this._rejectSwap(swapId, "MAX_FRAMES", `max_frames mismatch (${mB.max_frames} !== ${mA.max_frames})`);
        if (!Number.isInteger(mB.latency_frames) || mB.latency_frames < 0 || mB.latency_frames > ADSP_RACK_LATENCY)
          return this._rejectSwap(swapId, "RACK_LATENCY", `latency_frames (${mB.latency_frames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
        const inVariant = msg.variant === "shared" ? "shared" : "unshared";
        if (inVariant !== this._variant) return this._rejectSwap(swapId, "VARIANT", `variant mismatch (${inVariant} !== ${this._variant})`);
        if (!busesMatch(mA.buses, mB.buses)) return this._rejectSwap(swapId, "BUS_LAYOUT", "incoming bus layout does not match active slot");
        if (!(msg.wasmModule instanceof WebAssembly.Module))
          return this._rejectSwap(swapId, "WASM_MODULE", "swap requires pre-compiled WebAssembly.Module (sync compile on audio thread forbidden)");

        const res = this._instantiateSlot(msg, this._sampleRate, this._viewFrames || 128);
        if (!res.ok) return this._rejectSwap(swapId, res.code, res.message);
        const sb = res.slot;
        if (sb.latencyFrames < 0 || sb.latencyFrames > ADSP_RACK_LATENCY)
          return this._rejectSwap(swapId, "RACK_LATENCY", `module latency_frames (${sb.latencyFrames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);

        // O(P_A + P_B) parameter map & snapshot replication to slot B.
        const nParamsA = this._paramHas ? this._paramHas.length : 0;
        const paramMapAtoB = new Int32Array(nParamsA).fill(-1);
        if (Array.isArray(mA.params) && Array.isArray(mB.params)) {
          const bByName = new Map();
          for (const pB of mB.params)
            if (pB && typeof pB.name === "string" && !bByName.has(pB.name) && Number.isInteger(pB.id) && pB.id >= 0 && pB.id < sb.paramHas.length)
              bByName.set(pB.name, pB.id);
          for (const pA of mA.params)
            if (pA && typeof pA.name === "string" && Number.isInteger(pA.id) && pA.id >= 0 && pA.id < nParamsA && bByName.has(pA.name))
              paramMapAtoB[pA.id] = bByName.get(pA.name);
        } else if (mA.layout_hash === mB.layout_hash && mA.param_count === mB.param_count) {
          for (let id = 0, lim = Math.min(nParamsA, sb.paramHas.length); id < lim; id++) paramMapAtoB[id] = id;
        }
        if (msg.replicateParams !== false) {
          for (let aId = 0; aId < nParamsA; aId++) {
            const bId = paramMapAtoB[aId];
            if (bId >= 0 && this._paramHas[aId] && sb.paramHas[bId] === 0 && Number.isFinite(this._paramVals[aId])) {
              if ((sb.ex.param_set(bId, this._paramVals[aId]) | 0) === ADSP_OK) {
                sb.paramVals[bId] = this._paramVals[aId]; sb.paramHas[bId] = 1;
              }
            }
          }
        }

        const nBanksA = Number.isInteger(mA.bank_count) && mA.bank_count > 0 ? mA.bank_count : 0;
        const bankMapAtoB = buildStrictBankMap(mA.banks, mB.banks, nBanksA, mB.bank_count | 0);

        if (this._variant === "shared") {
          const cap = this._ringCap;
          if (!this._mirrorPoolA || this._mirrorPoolA.length < cap ||
              !this._mirrorPoolB || this._mirrorPoolB.length < cap ||
              !this._mirrorMem || this._mirrorMem.length < cap) {
            const poolA = Array.from({ length: cap }, () => ({ kind: 0, flags: 0, target: 0, when: 0, offset: 0, group: 0, value: 0 }));
            const poolB = Array.from({ length: cap }, () => ({ kind: 0, flags: 0, target: 0, when: 0, offset: 0, group: 0, value: 0 }));
            const mem = new Int32Array(cap);
            this._mirrorPoolA = poolA;
            this._mirrorPoolB = poolB;
            this._mirrorMem = mem;
          }
          this._mirrorCursorA = Atomics.load(this._hdrI32, this._consIdx) >>> 0;
        }

        for (let c = 0; c < this._compB.length; c++) this._compB[c].fill(0);
        this._compWpB = 0; this._delayB = ADSP_RACK_LATENCY - sb.latencyFrames;
        this._paramMapAtoB = paramMapAtoB; this._bankMapAtoB = bankMapAtoB;
        this._swapId = swapId; this._swapPrerollLeft = ADSP_RACK_LATENCY; this._swapFadePos = 0;
        // Publish `_slotB` last so any earlier error never leaves a half-initialized swap active.
        this._slotB = sb;

        this.port.postMessage({
          type: "swap_accepted", swapId, latencyFrames: sb.latencyFrames,
          rackLatency: ADSP_RACK_LATENCY, memoryBuffer: sb.variant === "shared" ? sb.memBuf : null,
        });
      } catch (err) {
        this._clearSwapState();
        this._rejectSwap(swapId, "EXCEPTION", String(err));
      }
    }

    // Unshared hot-swap replication: preserves strict whole-batch rejection via `validateEventBatch(mB, mapped, true)`.
    _replicateEventsToSlotB(snap) {
      const sb = this._slotB;
      if (!sb || sb.variant !== "unshared") return;
      const mA = this._manifest, mB = sb.manifest, pMap = this._paramMapAtoB, bMap = this._bankMapAtoB;
      const mapped = [];
      for (let si = 0; si < snap.length;) {
        const sz = classifyEventUnit(mA, snap, si, true);
        if (sz <= 0) break;
        const head = snap[si];
        if (head.kind === EV_PARAM_GROUP) {
          const members = [];
          for (let j = 1; j < sz; j++) {
            const m = snap[si + j];
            if (pMap && m.target >= 0 && m.target < pMap.length && pMap[m.target] >= 0)
              members.push({ kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: pMap[m.target], offset: m.offset, group: 0, value: m.value });
          }
          if (members.length === 1) {
            const m0 = members[0];
            mapped.push({ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: m0.target, offset: m0.offset, group: 0, value: m0.value });
          } else if (members.length > 1) {
            mapped.push({ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: head.target, offset: head.offset, group: members.length + 1, value: head.value });
            for (const mm of members) mapped.push(mm);
          }
        } else if (head.kind === EV_PARAM) {
          if (pMap && head.target >= 0 && head.target < pMap.length && pMap[head.target] >= 0)
            mapped.push({ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: pMap[head.target], offset: head.offset, group: 0, value: head.value });
        } else if (head.kind === EV_BANK) {
          if (bMap && head.target >= 0 && head.target < bMap.length && bMap[head.target] >= 0) {
            mapped.push({ kind: head.kind, flags: head.flags, target: bMap[head.target], offset: head.offset, group: head.group, value: head.value });
            for (let j = 1; j < sz; j++) mapped.push(snap[si + j]);
          }
        }
        si += sz;
      }
      if (mapped.length === 0 || validateEventBatch(mB, mapped, true) !== ADSP_OK) return;
      const pos = sb.ex.position() >>> 0, n = mapped.length;
      let lead = sb.lead;
      for (let i = 0; i < n;) {
        const sz = classifyEventUnit(mB, mapped, i, true);
        if (sz <= 0) return;
        const off = mapped[i].offset | 0, eff = off < lead ? lead : off, when = (pos + eff) >>> 0;
        for (let j = 0; j < sz; j++) {
          const e = mapped[i + j];
          writeEventRecord(sb.mbDv, sb.mbBase + (i + j) * ADSP_EV_STRIDE, e.kind, e.flags, e.target, when, e.group, e.value);
        }
        lead = eff; i += sz;
      }
      if ((sb.ex.ring_push_n(n) | 0) === ADSP_OK) {
        sb.lead = lead;
        for (let k = 0; k < n; k++) {
          const e = mapped[k];
          if (e.kind === EV_PARAM && e.target >= 0 && e.target < sb.paramVals.length) {
            sb.paramVals[e.target] = e.value; sb.paramHas[e.target] = 1;
          }
        }
      }
    }

    // Zero-allocation steady-state shared-mode parameter tracker so _handleSwap snapshots live SAB params.
    _trackSharedParams() {
      if (this._variant !== "shared" || !this._paramVals) return;
      const a = this._hdrI32, prodA = Atomics.load(a, this._prodIdx) >>> 0, consA = Atomics.load(a, this._consIdx) >>> 0;
      let cursor = this._shadowCursorA === undefined ? consA : (this._shadowCursorA >>> 0);
      if (((prodA - cursor) >>> 0) > this._ringCap) cursor = consA;
      const n = (prodA - cursor) >>> 0;
      if (n === 0 || n > this._ringCap) return;
      const dvA = this._mbDv, rBase = this._ringBase, rMask = this._ringMask, pv = this._paramVals, ph = this._paramHas;
      for (let k = 0; k < n; k++) {
        const off = rBase + (((cursor + k) & rMask) >>> 0) * ADSP_EV_STRIDE;
        if (dvA.getUint16(off, true) === EV_PARAM) {
          const tgt = dvA.getUint32(off + 4, true);
          if (tgt < pv.length) { pv[tgt] = dvA.getFloat64(off + 16, true); ph[tgt] = 1; }
        }
      }
      this._shadowCursorA = prodA;
    }

    // Zero-allocation shared-mode SAB ring event mirroring from Slot A -> Slot B during the swap window.
    _mirrorSharedEventsToSlotB() {
      const sb = this._slotB;
      if (!sb || this._variant !== "shared" || sb.variant !== "shared") return;
      const a = this._hdrI32, prodA = Atomics.load(a, this._prodIdx) >>> 0, consA = Atomics.load(a, this._consIdx) >>> 0;
      let cursor = this._mirrorCursorA >>> 0;
      if (((prodA - cursor) >>> 0) > this._ringCap) cursor = consA;
      const n = (prodA - cursor) >>> 0;
      if (n === 0 || n > this._ringCap) return;

      const dvA = this._mbDv, rBaseA = this._ringBase, rMaskA = this._ringMask;
      const poolA = this._mirrorPoolA, poolB = this._mirrorPoolB, memBuf = this._mirrorMem;
      for (let k = 0; k < n; k++) {
        const off = rBaseA + (((cursor + k) & rMaskA) >>> 0) * ADSP_EV_STRIDE, rec = poolA[k];
        rec.kind = dvA.getUint16(off, true); rec.flags = dvA.getUint16(off + 2, true);
        rec.target = dvA.getUint32(off + 4, true); rec.when = dvA.getUint32(off + 8, true);
        rec.group = dvA.getUint32(off + 12, true); rec.value = dvA.getFloat64(off + 16, true);
      }

      const mA = this._manifest, mB = sb.manifest, pMap = this._paramMapAtoB, bMap = this._bankMapAtoB;
      const gbB = mB.group_cap | 0, posA = this._ex.position() >>> 0, posB = sb.ex.position() >>> 0;
      let outCnt = 0;
      for (let si = 0; si < n;) {
        const sz = classifyEventUnit(mA, poolA, si, false, n);
        if (sz <= 0) { si++; continue; }
        const head = poolA[si], dWhen = (head.when - posA) | 0, whenB = (posB + (dWhen > 0 ? dWhen : 0)) >>> 0;
        if (head.kind === EV_PARAM_GROUP) {
          let mCnt = 0;
          for (let j = 1; j < sz; j++) {
            const m = poolA[si + j];
            if (pMap && m.target >= 0 && m.target < pMap.length && pMap[m.target] >= 0) memBuf[mCnt++] = si + j;
          }
          if (mCnt === 1 && outCnt < poolB.length) {
            const m = poolA[memBuf[0]];
            setPoolEvent(poolB, outCnt++, EV_PARAM, EV_FLAG_SINGLE, pMap[m.target], whenB, 0, m.value);
          } else if (mCnt > 1 && mCnt + 1 <= gbB && outCnt + 1 + mCnt <= poolB.length) {
            setPoolEvent(poolB, outCnt++, EV_PARAM_GROUP, EV_FLAG_HEAD, head.target, whenB, mCnt + 1, head.value);
            for (let j = 0; j < mCnt; j++) {
              const m = poolA[memBuf[j]];
              setPoolEvent(poolB, outCnt++, EV_PARAM, EV_FLAG_MEMBER, pMap[m.target], whenB, 0, m.value);
            }
          } else if (mCnt > 1 && mCnt + 1 > gbB && outCnt + mCnt <= poolB.length) {
            for (let j = 0; j < mCnt; j++) {
              const m = poolA[memBuf[j]];
              setPoolEvent(poolB, outCnt++, EV_PARAM, EV_FLAG_SINGLE, pMap[m.target], whenB, 0, m.value);
            }
          }
        } else if (head.kind === EV_PARAM) {
          if (pMap && head.target >= 0 && head.target < pMap.length && pMap[head.target] >= 0 && outCnt < poolB.length)
            setPoolEvent(poolB, outCnt++, EV_PARAM, EV_FLAG_SINGLE, pMap[head.target], whenB, 0, head.value);
        } else if (head.kind === EV_BANK) {
          if (bMap && head.target >= 0 && head.target < bMap.length && bMap[head.target] >= 0 && outCnt + sz <= poolB.length) {
            const baseOut = outCnt;
            setPoolEvent(poolB, outCnt++, head.kind, head.flags, bMap[head.target], whenB, head.group, head.value);
            for (let j = 1; j < sz; j++) {
              const s = poolA[si + j];
              setPoolEvent(poolB, outCnt++, s.kind, s.flags, s.target, whenB, s.group, s.value);
            }
            if (classifyEventUnit(mB, poolB, baseOut, false, outCnt) !== sz) outCnt = baseOut;
          }
        }
        si += sz;
      }

      if (outCnt === 0) { this._mirrorCursorA = prodA; return; }
      const bI32 = sb.hdrI32, prodB = Atomics.load(bI32, sb.prodIdx) >>> 0, consB = Atomics.load(bI32, sb.consIdx) >>> 0;
      const usedB = (prodB - consB) >>> 0;
      if (usedB > sb.ringCap || (sb.ringCap - usedB) < outCnt) return;
      for (let k = 0; k < outCnt; k++) {
        const e = poolB[k];
        writeEventRecord(sb.mbDv, sb.ringBase + (((prodB + k) & sb.ringMask) >>> 0) * ADSP_EV_STRIDE,
          e.kind, e.flags, e.target, e.when, e.group, e.value);
        if (e.kind === EV_PARAM && e.target >= 0 && e.target < sb.paramVals.length) {
          sb.paramVals[e.target] = e.value; sb.paramHas[e.target] = 1;
        }
      }
      Atomics.store(bI32, sb.prodIdx, (prodB + outCnt) | 0);
      this._mirrorCursorA = prodA;
    }

    _handleAnswer(events) {
      if (!this._grantOut) { this.rejectedAnswers++; return; }
      try {
        const m = this._manifest;
        if (!Array.isArray(events)) { this.rejectedAnswers++; return; }
        const snap = snapshotEvents(events, true);
        if (validateEventBatch(m, snap, true) !== ADSP_OK) { this.rejectedAnswers++; return; }
        const pos = this._ex.position() >>> 0, n = snap.length;
        let lead = this._lead, raised = 0;
        for (let i = 0; i < n;) {
          const sz = classifyEventUnit(m, snap, i, true), off = snap[i].offset | 0;
          const eff = off < lead ? lead : off, when = (pos + eff) >>> 0;
          if (eff > off) raised++;
          for (let j = 0; j < sz; j++) {
            const e = snap[i + j];
            writeEventRecord(this._mbDv, this._mbBase + (i + j) * ADSP_EV_STRIDE, e.kind, e.flags, e.target, when, e.group, e.value);
          }
          lead = eff; i += sz;
        }
        if ((this._ex.ring_push_n(n) | 0) === ADSP_OK) {
          this._lead = lead; this.raisedStamps += raised;
          if (this._paramVals) {
            for (let k = 0; k < n; k++) {
              const e = snap[k];
              if (e.kind === EV_PARAM && e.target >= 0 && e.target < this._paramVals.length) {
                this._paramVals[e.target] = e.value; this._paramHas[e.target] = 1;
              }
            }
          }
          if (this._slotB !== null) { try { this._replicateEventsToSlotB(snap); } catch (_) {} }
        } else this.rejectedAnswers++;
      } catch (_) {
        this.rejectedAnswers++;
      } finally {
        this._grantOut = false; this._maybeGrant();
      }
    }

    // Zero-GC steady-state audio callback (sections 8.3, 8.5).
    process(inputs, outputs, _parameters) {
      if (this._disposed) { this.postDisposeProcessCalls++; return false; }
      this.processCalls++;
      if (!this._ready) { zeroAllOutputs(outputs); return true; }

      const bus = this._bus, outW = bus.outBusWidths, outBase = bus.outBusBases, nOutBuses = outW.length;
      let frames = -1, shapeOk = outputs != null && outputs.length >= nOutBuses;
      if (shapeOk) {
        for (let b = 0; b < nOutBuses && shapeOk; b++) {
          const ob = outputs[b], w = outW[b];
          if (!ob || ob.length !== w) { shapeOk = false; break; }
          for (let c = 0; c < w; c++) {
            const ch = ob[c];
            if (!ch) { shapeOk = false; break; }
            const len = ch.length | 0;
            if (frames < 0) frames = len; else if (len !== frames) { shapeOk = false; break; }
          }
        }
      }
      if (!shapeOk || frames <= 0 || frames > this._maxFrames) {
        this.shapeErrors++;
        if (bus.hasCapture) this._pendingGap = true;
        zeroAllOutputs(outputs); return true;
      }
      if (frames !== this._viewFrames) { this._buildViews(frames); this.viewResizeCount++; }

      const inV = this._ioInViews, inW = bus.inBusWidths, inBase = bus.inBusBases, inCap = bus.inBusIsCap;
      let capValid = false, capGen = -1;
      for (let b = 0; b < inW.length; b++) {
        const w = inW[b], base = inBase[b], ib = inputs && b < inputs.length ? inputs[b] : null;
        if (inCap[b] === 0) {
          for (let c = 0; c < w; c++) {
            const src = ib && c < ib.length ? ib[c] : null;
            if (src && src.length === frames) inV[base + c].set(src); else inV[base + c].fill(0);
          }
        } else {
          let ok = ib != null && ib.length > w, m0 = 0;
          if (ok) {
            const mCh = ib[w];
            if (!mCh || mCh.length !== frames) ok = false;
            else {
              m0 = mCh[0];
              if (!(m0 >= GEN_MIN && m0 < GEN_MAX) || m0 !== (m0 | 0)) ok = false;
              else for (let f = 1; f < frames; f++) if (mCh[f] !== m0) { ok = false; break; }
            }
            if (ok) for (let c = 0; c < w; c++) if (!ib[c] || ib[c].length !== frames) { ok = false; break; }
          }
          const valView = inV[bus.valFlatIdx];
          if (!ok) {
            for (let c = 0; c < w; c++) inV[base + c].fill(0);
            valView.fill(0); this._pendingGap = true; this.captureAbsentQuanta++;
          } else {
            for (let c = 0; c < w; c++) inV[base + c].set(ib[c]);
            valView.fill(1);
            if (this._pendingGap || (this._lastValidGen >= 0 && m0 !== this._lastValidGen)) valView[0] = 0;
            capValid = true; capGen = m0;
          }
        }
      }

      if (this._variant === "shared") {
        this._trackSharedParams();
        if (this._slotB !== null) this._mirrorSharedEventsToSlotB();
      }
      this.kernelCalls++;
      if ((this._ex.process(frames) | 0) < 0) {
        this.kernelErrors++;
        if (bus.hasCapture) this._pendingGap = true;
        zeroAllOutputs(outputs); return true;
      }

      let swappedThisQuantum = false;
      const outV = this._ioOutViews;
      if (!this._rackMode) {
        for (let b = 0; b < nOutBuses; b++) {
          const ob = outputs[b], w = outW[b], base = outBase[b];
          for (let c = 0; c < w; c++) ob[c].set(outV[base + c]);
        }
      } else {
        const scrA = this._scratchA, sb = this._slotB;
        this._compWpA = applyCompDelay(outV, this._compA, this._compWpA, this._delayA, scrA, frames);
        if (sb === null) {
          copyScratchToOutputs(outputs, outW, outBase, scrA, frames);
        } else {
          for (let i = 0; i < inV.length; i++) sb.ioInViews[i].set(inV[i]);
          const rcB = sb.ex.process(frames) | 0;
          if (rcB < 0) {
            this.kernelErrors++; this._clearSwapState();
            const abortMsg = this._swapAbortMsg;
            abortMsg.swapId = this._swapId; abortMsg.rc = rcB;
            this.port.postMessage(abortMsg);
            copyScratchToOutputs(outputs, outW, outBase, scrA, frames);
          } else {
            const scrB = this._scratchB, fadeTbl = this._fadeTable;
            let preroll = this._swapPrerollLeft, fadePos = this._swapFadePos;
            this._compWpB = applyCompDelay(sb.ioOutViews, this._compB, this._compWpB, this._delayB, scrB, frames);
            for (let i = 0; i < frames; i++) {
              if (preroll > 0) {
                for (let b = 0; b < nOutBuses; b++) {
                  const ob = outputs[b], w = outW[b], base = outBase[b];
                  for (let c = 0; c < w; c++) ob[c][i] = scrA[base + c][i];
                }
                preroll--;
              } else if (fadePos < ADSP_SWAP_FADE_FRAMES) {
                const wt = fadeTbl[fadePos], omw = 1.0 - wt;
                for (let b = 0; b < nOutBuses; b++) {
                  const ob = outputs[b], w = outW[b], base = outBase[b];
                  for (let c = 0; c < w; c++) {
                    const idx = base + c;
                    ob[c][i] = omw * scrA[idx][i] + wt * scrB[idx][i];
                  }
                }
                fadePos++;
              } else {
                for (let b = 0; b < nOutBuses; b++) {
                  const ob = outputs[b], w = outW[b], base = outBase[b];
                  for (let c = 0; c < w; c++) ob[c][i] = scrB[base + c][i];
                }
              }
            }
            this._swapPrerollLeft = preroll; this._swapFadePos = fadePos;
            sb.lead = sb.lead > frames ? sb.lead - frames : 0;
            if (fadePos >= ADSP_SWAP_FADE_FRAMES) {
              const oldComp = this._compA;
              this._compA = this._compB; this._compB = oldComp;
              this._compWpA = this._compWpB; this._delayA = this._delayB;
              this._applyActiveSlot(sb); this._clearSwapState();
              swappedThisQuantum = true; this.swapCount++;
              const doneMsg = this._swapDoneMsg;
              doneMsg.swapId = this._swapId; doneMsg.latencyFrames = this._manifest.latency_frames | 0;
              doneMsg.memoryBuffer = this._variant === "shared" ? this._memBuf : null;
              this.port.postMessage(doneMsg);
            }
          }
        }
      }

      if (!swappedThisQuantum) this._lead = this._lead > frames ? this._lead - frames : 0;
      if (capValid) { this._lastValidGen = capGen; this._pendingGap = false; }
      if (this._variant === "unshared" && !this._grantOut) this._maybeGrant();
      return true;
    }
  };
}

// Register the production AudioWorkletProcessor when loaded inside an AudioWorkletGlobalScope.
export function registerAdspProcessor(name = "adsp-audio-worklet") {
  if (typeof globalThis.AudioWorkletProcessor === "function" && typeof globalThis.registerProcessor === "function") {
    const Cls = createAdspProcessorClass(globalThis.AudioWorkletProcessor, () => globalThis.sampleRate, () => globalThis.currentFrame);
    globalThis.registerProcessor(name, Cls);
    return Cls;
  }
  return null;
}

registerAdspProcessor();

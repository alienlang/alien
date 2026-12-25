// Alien audio_rt AudioWorkletProcessor core (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 8.3, 8.5).
// Steady-state `process()` allocates zero JS objects, closures, or typed-array views.

import {
  ADSP_ABI, ADSP_EV_STRIDE, ADSP_OK, EV_BANK, EV_FLAG_HEAD, EV_FLAG_MEMBER, EV_FLAG_SINGLE,
  EV_PARAM, EV_PARAM_GROUP, GEN_MAX, GEN_MIN, classifyEventUnit, freezeBanks, snapshotEvents,
  validateEventBatch, validateManifestLayoutBounds, writeEventRecord,
} from "./adsp_ring.mjs";

export const ADSP_RACK_LATENCY = 512, ADSP_SWAP_FADE_FRAMES = 64;
const SHADOW = 0, MIRROR = 1, HAS_SHADOW = 2, PROD = 3, CONS = 4, isInt = Number.isInteger, isArr = Array.isArray;
const POS_NAME = [112, 111, 115, 105, 116, 105, 111, 110];

let cursorModule, cursorHelperDisabled = false;

// Raised cosine with exact endpoints.
export function buildSwapFadeTable() {
  const tbl = new Float64Array(ADSP_SWAP_FADE_FRAMES), denom = ADSP_SWAP_FADE_FRAMES - 1;
  for (let t = 0; t < ADSP_SWAP_FADE_FRAMES; t++) tbl[t] = 0.5 - 0.5 * Math.cos((Math.PI * t) / denom);
  tbl[0] = 0.0; tbl[denom] = 1.0;
  return tbl;
}

const REQUIRED_FN_EXPORTS = (
  "abi_version layout_hash slab_offset slab_bytes max_frames channels_in channels_out latency_frames ring_capacity " +
  "mailbox_offset io_in_offset io_out_offset table_stage_offset bank_stage_offset init param_set table_commit " +
  "bank_commit position ring_push_n process"
).split(" ");

function busesMatch(a, b) {
  if (!a || !b || !isArr(a.inputs) || !isArr(b.inputs) || !isArr(a.outputs) || !isArr(b.outputs)) return false;
  const ai = a.inputs, bi = b.inputs, ao = a.outputs, bo = b.outputs;
  if (ai.length !== bi.length || ao.length !== bo.length) return false;
  for (let i = 0; i < ai.length; i++) if (!ai[i] || !bi[i] || ai[i].kind !== bi[i].kind || ai[i].width !== bi[i].width) return false;
  for (let i = 0; i < ao.length; i++) if (!ao[i] || !bo[i] || (ao[i].kind || "audio") !== (bo[i].kind || "audio") || ao[i].width !== bo[i].width) return false;
  return true;
}

// Reject caller layouts that contradict the manifest.
export function resolveBusLayout(manifest, callerLayout) {
  if (!manifest || !isInt(manifest.channels_in) || !isInt(manifest.channels_out)) return null;
  const chIn = manifest.channels_in, chOut = manifest.channels_out, mBuses = manifest.buses;
  if (chIn < 0 || chOut <= 0 || !mBuses || !isArr(mBuses.inputs) || !isArr(mBuses.outputs)) return null;
  if (callerLayout && !busesMatch(mBuses, callerLayout)) return null;

  let audioInCount = 0, totalIn = 0, capBusIdx = -1, capWidth = 0, capFlatBase = -1, valFlatIdx = -1, totalOut = 0;
  const inBusWidths = [], inBusBases = [], inBusIsCap = [], outBusWidths = [], outBusBases = [];
  for (const b of mBuses.inputs) {
    if (!b || !isInt(b.width) || b.width <= 0 || (b.offset !== undefined && b.offset !== totalIn)) return null;
    if (b.kind === "validity") { if (b.width !== 1 || valFlatIdx >= 0) return null; valFlatIdx = totalIn; totalIn += 1; }
    else if (b.kind === "capture" || b.kind === "audio") {
      const isCap = b.kind === "capture";
      if (isCap) { if (capBusIdx >= 0) return null; capBusIdx = audioInCount; capWidth = b.width; capFlatBase = totalIn; }
      inBusWidths.push(b.width); inBusBases.push(totalIn); inBusIsCap.push(isCap ? 1 : 0); audioInCount++; totalIn += b.width;
    } else return null;
  }
  if (totalIn !== chIn || (capBusIdx >= 0) !== (valFlatIdx >= 0)) return null;
  for (const b of mBuses.outputs) {
    if (!b || (b.kind && b.kind !== "audio") || !isInt(b.width) || b.width <= 0 || (b.offset !== undefined && b.offset !== totalOut)) return null;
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
  for (let b = 0; b < outputs.length; b++) if (outputs[b]) for (let c = 0; c < outputs[b].length; c++) if (outputs[b][c]) outputs[b][c].fill(0);
}

function copyScratchToOutputs(outputs, outW, outBase, scr, frames) {
  for (let b = 0; b < outW.length; b++) {
    const ob = outputs[b], w = outW[b], base = outBase[b];
    for (let c = 0; c < w; c++) { const dst = ob[c], src = scr[base + c]; for (let i = 0; i < frames; i++) dst[i] = src[i]; }
  }
}

function makeIoViews(buf, addrs, frames) {
  const out = new Array(addrs.length);
  for (let i = 0; i < addrs.length; i++) out[i] = new Float32Array(buf, addrs[i], frames);
  return out;
}

// Pass records, not doubles: V8 boxes arguments on non-inlined calls.
function setPoolEvent(pool, idx, s, flags, target, group) {
  const d = pool[idx];
  d.kind = s.kind; d.flags = flags; d.target = target; d.when = s.when; d.group = group; d.value = s.value;
}

// Match bank name, size, unit size and partial flag without coercing untrusted values.
function buildStrictBankMap(banksA, banksB, nBanksA, nBanksB) {
  const out = new Int32Array(nBanksA).fill(-1);
  if (!isArr(banksA) || !isArr(banksB)) return out;
  const root = new Map();
  const ok = (b, n) => b && typeof b.name === "string" && isInt(b.id) && b.id >= 0 && b.id < n &&
    isInt(b.size) && isInt(b.unit_size) && typeof b.partial === "boolean";
  const child = (m, k) => m.get(k) || (m.set(k, new Map()), m.get(k));
  for (const b of banksB) if (ok(b, nBanksB)) { const m = child(child(child(root, b.name), b.size), b.unit_size); if (!m.has(b.partial)) m.set(b.partial, b.id); }
  for (const b of banksA) if (ok(b, nBanksA)) { const id = root.get(b.name)?.get(b.size)?.get(b.unit_size)?.get(b.partial); if (id !== undefined) out[b.id] = id; }
  return out;
}

// Validate Wasm bytes for `position: () -> i32` when compiling raw `wasmBytes` without the Wasm helper.
export function hasI32PositionExport(b) {
  if (!(b instanceof Uint8Array) || !WebAssembly.validate(b)) return false;
  let o = 8, lim = b.length, found = false;
  const u = (sig) => {
    let n = 0, s = 0, c;
    do {
      if (o >= lim) return -1;
      c = b[o++];
      if (s === 28 && (sig ? (c & 0xf0) && (c & 0xf0) !== 0x70 : c & 0xf0)) return -1;
      n |= (c & 127) << s; s += 7;
    } while (c & 128);
    return n >>> 0;
  };
  const vt = () => { const t = o < lim ? b[o++] : -1; return (t === 0x63 || t === 0x64) && u(1) < 0 ? -1 : t; };
  const skip = (m) => { let r = -1; for (let i = 0; i < m; i++) { const t = vt(); if (t < 0) return -2; if (!i) r = t; } return r; };
  const types = [], fns = [];
  while (o < b.length) {
    const id = b[o++], len = u(), end = o + len;
    if (len < 0 || end > b.length) return false;
    lim = end;
    if (id === 1 || id === 2 || id === 3 || id === 7) {
      let n = u();
      if (n < 0) return false;
      while (n-- > 0) {
        if (id === 1) {
          if (o >= lim || b[o++] !== 0x60) return false; // 0x60 functypes only
          const np = u(); if (np < 0 || skip(np) === -2) return false;
          const nr = u(), r0 = nr < 0 ? -2 : skip(nr); if (r0 === -2) return false;
          types.push(!np && nr === 1 && r0 === 0x7f);
        } else if (id === 2) {
          for (let i = 0; i < 2; i++) { const l = u(); if (l < 0 || (o += l) > lim) return false; }
          if (o >= lim) return false;
          const k = b[o++];
          if (k === 0) { const t = u(); if (t < 0) return false; fns.push(t); }
          else if (k === 1 || k === 2) { if ((k === 1 && vt() < 0) || o >= lim) return false; const f = b[o++]; if (u() < 0 || ((f & 1) && u() < 0)) return false; }
          else if (k === 3) { if (vt() < 0 || ++o > lim) return false; }
          else if (k === 4) { if (++o >= lim || u() < 0) return false; }
          else return false;
        } else if (id === 3) { const t = u(); if (t < 0) return false; fns.push(t); }
        else {
          const nl = u(), no = o; if (nl < 0 || (o += nl) >= lim) return false;
          const k = b[o++], idx = u(); if (idx < 0) return false;
          if (nl === 8 && POS_NAME.every((c, j) => b[no + j] === c)) {
            if (k !== 0 || idx >= fns.length || !types[fns[idx]]) return false;
            found = true;
          }
        }
      }
      if (o !== end) return false;
    }
    o = end; lim = b.length;
  }
  return found;
}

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

export function createAdspProcessorClass(BaseClass, getSampleRate, getCurrentFrame) {
  return class AdspAudioWorkletProcessor extends BaseClass {
    constructor(options) {
      super(options);
      this._ready = false; this._disposed = false; this._variant = "unshared"; this._sampleRate = 0;
      this._manifest = this._ex = this._memBuf = this._hdrI32 = this._mbDv = this._bus = this._paramVals = this._paramHas = null;
      this._ioInViews = this._ioOutViews = this._ioInAddrs = this._ioOutAddrs = this._cursors = null;
      this._viewFrames = this._maxFrames = this._ringCap = this._groupCap = this._prodIdx = this._consIdx = 0;
      this._mbBase = this._ringBase = this._ringMask = this._lead = this._compWpA = this._delayA = this._swapId = 0;
      this._pendingGap = true; this._lastValidGen = -1; this._grantOut = this._rackMode = false;
      // postMessage clones synchronously, so process() can reuse these messages.
      this._grantMsg = { type: "grant", slots: 0 };
      this._swapDoneMsg = { type: "swap_complete", swapId: 0, latencyFrames: 0, rackLatency: ADSP_RACK_LATENCY, memoryBuffer: null };
      this._swapAbortMsg = { type: "swap_aborted", swapId: 0, rc: 0 };
      this._rackLatency = ADSP_RACK_LATENCY;
      this._compA = this._compB = this._scratchA = this._scratchB = this._fadeTable = null;
      // Every i32 is a valid cursor. Keep validity separate and avoid boxing beyond 31-bit Smis.
      this._rtI32 = new Int32Array(5); this._mirrorPoolA = this._mirrorPoolB = this._mirrorMem = null;
      this._clearSwapState();
      this.processCalls = this.postDisposeProcessCalls = this.kernelCalls = this.shapeErrors = this.kernelErrors = 0;
      this.viewResizeCount = this.raisedStamps = this.rejectedAnswers = this.captureAbsentQuanta = this.swapCount = this.rejectedSwaps = 0;

      this.port.onmessage = (ev) => this._onMessage(ev.data);
      try { this._initFromOptions(options?.processorOptions); }
      catch (err) { this._failStart("EXCEPTION", String(err)); }
    }

    _failStart(code, message) {
      this._ready = false; this._ex = null;
      this.port.postMessage({ type: "error", code, message });
    }

    _clearSwapState() {
      this._slotB = this._paramMapAtoB = this._bankMapAtoB = null;
      this._rtI32[MIRROR] = this._swapPrerollLeft = this._swapFadePos = this._delayB = this._compWpB = 0;
    }

    // Split i32s in Wasm: V8 boxes wide Atomics and polymorphic Wasm results in JS.
    _bindCursors({ memory: m, position: p }) {
      if (cursorHelperDisabled || (this._ready && !this._cursors)) return null;
      try {
        cursorModule ??= new WebAssembly.Module(new Uint8Array([
          0,97,115,109,1,0,0,0,1,16,3,96,1,127,1,127,96,3,127,127,127,0,96,0,1,127,
          2,15,2,0,1,109,2,3,0,128,128,4,0,1,112,0,2, // shared memory m, position p
          3,5,4,0,0,1,2,6,6,1,127,1,65,0,11, // per-slot global h
          7,17,4,1,108,0,2,1,104,3,0,1,115,0,3,1,112,0,4,10,59,4,
          16,0,32,0,65,16,118,36,0,32,0,65,255,255,3,113,11, // split(v): h = v >>> 16; return v & 65535
          13,0,32,0,65,2,116,254,16,2,0,16,1,11, // l(i): split(i32.atomic.load(i << 2))
          19,0,32,0,65,2,116,32,1,32,2,65,16,116,114,254,23,2,0,11, // s(i, lo, hi): atomic store
          6,0,16,0,16,1,11, // p(): split(position())
        ]));
      } catch (e) { if (!(e instanceof WebAssembly.CompileError)) throw e; cursorHelperDisabled = true; return null; }
      return new WebAssembly.Instance(cursorModule, { "": { m, p } }).exports;
    }

    _instantiateSlot(po, sr, qSize) {
      if (po?.manifest?.schema !== "adsp-wasm32-bundle-v1") return slotErr("MANIFEST", "missing or invalid adsp-wasm32-bundle-v1 manifest");
      const m = po.manifest, variant = po.variant === "shared" ? "shared" : "unshared";
      const bus = resolveBusLayout(m, po.busLayout);
      if (!bus) return slotErr("BUS_LAYOUT", "bus layout missing or disagrees with manifest");

      const pm = po.wasmModule, wb = pm ? null : po.wasmBytes, raw = wb instanceof Uint8Array ? new Uint8Array(wb) : null;
      const mod = pm || (raw ? new WebAssembly.Module(raw) : null);
      if (!mod) return slotErr("MODULE", "missing wasmModule and wasmBytes");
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
      const wo = m.wasm_offsets;
      if ((ex.slab_offset() >>> 0) !== m.slab_offset || (ex.slab_bytes() >>> 0) !== m.slab_bytes ||
          (ex.max_frames() | 0) !== m.max_frames || (ex.channels_in() | 0) !== m.channels_in ||
          (ex.channels_out() | 0) !== m.channels_out || (ex.latency_frames() | 0) !== m.latency_frames ||
          (ex.ring_capacity() >>> 0) !== m.ring_cap || (ex.mailbox_offset() >>> 0) !== wo.mailbox)
        return slotErr("GETTER_MISMATCH", "module scalar getters disagree with manifest");

      const chIn = m.channels_in, chOut = m.channels_out, inAddrs = new Uint32Array(chIn), outAddrs = new Uint32Array(chOut);
      for (let i = 0; i < chIn; i++) if ((inAddrs[i] = ex.io_in_offset(i) >>> 0) !== wo.io_in[i]) return slotErr("IO_IN_ADDR", `io_in_offset(${i}) mismatch`);
      for (let i = 0; i < chOut; i++) if ((outAddrs[i] = ex.io_out_offset(i) >>> 0) !== wo.io_out[i]) return slotErr("IO_OUT_ADDR", `io_out_offset(${i}) mismatch`);

      const nTables = isArr(m.tables) ? m.tables.length : 0;
      if (m.table_count !== nTables || !isArr(wo.table_stage) || wo.table_stage.length !== nTables)
        return slotErr("TABLE_META", "manifest table metadata mismatch");
      for (let t = 0; t < nTables; t++) {
        const off = ex.table_stage_offset(t) >>> 0, mOff = wo.table_stage[t], tb = m.tables[t];
        if (off !== mOff || !tb || tb.id !== t || tb.stage_offset !== mOff || !isInt(tb.length) || tb.length <= 0 ||
            (off & 3) !== 0 || off + tb.length * 4 > buf.byteLength)
          return slotErr("TABLE_STAGE_ADDR", `table_stage_offset(${t}) mismatch or out of bounds`);
      }

      const nBanks = isArr(m.banks) ? m.banks.length : 0;
      if (m.bank_count !== nBanks || !isArr(wo.bank_stage) || wo.bank_stage.length !== nBanks)
        return slotErr("BANK_META", "manifest bank metadata mismatch");
      for (let b = 0; b < nBanks; b++) {
        const off = ex.bank_stage_offset(b) >>> 0, mOff = wo.bank_stage[b], bk = m.banks[b];
        if (!bk || typeof bk.partial !== "boolean") return slotErr("BANK_META", `invalid bank[${b}] partial flag (must be boolean)`);
        if (off !== mOff || bk.id !== b || !isInt(bk.size) || bk.size <= 0 ||
            !isInt(bk.unit_size) || bk.unit_size <= 0 || (off & 7) !== 0 || off + bk.size * 8 > buf.byteLength)
          return slotErr("BANK_STAGE_ADDR", `bank_stage_offset(${b}) mismatch or out of bounds`);
      }
      const slotManifest = { ...m, banks: freezeBanks(m.banks) }, maxFrames = m.max_frames;
      if (maxFrames < qSize) return slotErr("QUANTUM_SIZE", `max_frames (${maxFrames}) < renderQuantumSize (${qSize})`);
      const irc = ex.init(sr) | 0;
      if (irc !== ADSP_OK) return slotErr("INIT", `kernel init(${sr}) failed with rc=${irc}`);
      const setupErr = this._applySetupSlot(ex, buf, m, po);
      if (setupErr) return setupErr;

      const nParams = isInt(m.param_count) && m.param_count > 0 ? m.param_count : 0;
      const paramVals = new Float64Array(nParams), paramHas = new Uint8Array(nParams);
      if (isArr(po.setupParams)) for (const sp of po.setupParams) if (sp && sp.id >= 0 && sp.id < nParams) { paramVals[sp.id] = sp.value; paramHas[sp.id] = 1; }

      const prodIdx = (m.slab_offset + m.header_offsets.prod) >>> 2;
      let cursors = null, valid;
      try { // Validate the clock and warm each Wasm entry point before publishing.
        if (!ex.position.length) {
          cursors = isSab ? this._bindCursors(ex) : null;
          if (cursors) cursors.s(prodIdx, cursors.l(prodIdx), cursors.h.value);
          // Check raw bytes when no helper is active (unshared or CSP-blocked); opaque wasmModule cannot reflect result types.
          if (cursors || !raw || hasI32PositionExport(raw)) {
            const p = cursors ? cursors.p() : ex.position();
            valid = p === (p | 0);
          }
        }
      } catch (_) {}
      if (!valid) return slotErr("EXPORT", "invalid position export");
      return {
        ok: true,
        slot: {
          variant, manifest: slotManifest, ex, memBuf: buf, hdrI32: new Int32Array(buf), mbDv: new DataView(buf), cursors,
          ioInAddrs: inAddrs, ioOutAddrs: outAddrs, ioInViews: makeIoViews(buf, inAddrs, qSize), ioOutViews: makeIoViews(buf, outAddrs, qSize),
          viewFrames: qSize, maxFrames, latencyFrames: m.latency_frames | 0, ringCap: m.ring_cap, groupCap: m.group_cap | 0,
          prodIdx, consIdx: (m.slab_offset + m.header_offsets.cons) >>> 2,
          mbBase: m.wasm_offsets.mailbox, ringBase: m.wasm_offsets.ring, ringMask: m.ring_cap - 1,
          bus, lead: 0, paramVals, paramHas,
        },
      };
    }

    _initFromOptions(po) {
      const qSize = isInt(po?.renderQuantumSize) && po.renderQuantumSize > 0 ? po.renderQuantumSize : 128, sr = getSampleRate();
      if (!isInt(sr) || sr <= 0) return this._failStart("INIT", `unsupported non-integer sampleRate (${sr})`);
      const rackMode = Boolean(po?.rackMode), latBad = (v) => !isInt(v) || v < 0 || v > ADSP_RACK_LATENCY;
      if (rackMode && po?.manifest && latBad(po.manifest.latency_frames))
        return this._failStart("RACK_LATENCY", `initial latency_frames (${po.manifest.latency_frames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
      const res = this._instantiateSlot(po, sr, qSize);
      if (!res.ok) return this._failStart(res.code, res.message);
      const s = res.slot;
      if (rackMode && latBad(s.latencyFrames))
        return this._failStart("RACK_LATENCY", `initial latency_frames (${s.latencyFrames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
      this._sampleRate = sr; this._applyActiveSlot(s);
      this._pendingGap = true; this._lastValidGen = -1; this._grantOut = false; this._rackMode = rackMode;
      if (rackMode) {
        const mk = (n) => Array.from({ length: s.manifest.channels_out }, () => new Float32Array(n));
        this._compA = mk(ADSP_RACK_LATENCY); this._compB = mk(ADSP_RACK_LATENCY);
        this._scratchA = mk(s.maxFrames); this._scratchB = mk(s.maxFrames);
        this._compWpA = this._compWpB = this._delayB = 0; this._delayA = ADSP_RACK_LATENCY - s.latencyFrames;
        this._fadeTable = buildSwapFadeTable();
      }
      this._ready = true;
      const readyMsg = {
        type: "ready", variant: s.variant, sampleRate: sr, maxFrames: s.maxFrames,
        latencyFrames: rackMode ? ADSP_RACK_LATENCY : s.latencyFrames, rackMode,
      };
      if (s.variant === "shared") readyMsg.memoryBuffer = s.memBuf;
      this.port.postMessage(readyMsg);
      if (s.variant !== "shared") this._maybeGrant();
    }

    _applyActiveSlot(s) {
      this._variant = s.variant; this._manifest = s.manifest; this._ex = s.ex; this._memBuf = s.memBuf;
      this._hdrI32 = s.hdrI32; this._mbDv = s.mbDv; this._ioInAddrs = s.ioInAddrs; this._ioOutAddrs = s.ioOutAddrs;
      this._ioInViews = s.ioInViews; this._ioOutViews = s.ioOutViews; this._viewFrames = s.viewFrames;
      this._maxFrames = s.maxFrames; this._ringCap = s.ringCap; this._groupCap = s.groupCap;
      this._prodIdx = s.prodIdx; this._consIdx = s.consIdx; this._mbBase = s.mbBase;
      this._ringBase = s.ringBase; this._ringMask = s.ringMask; this._bus = s.bus; this._lead = s.lead;
      this._paramVals = s.paramVals; this._paramHas = s.paramHas; this._rtI32[HAS_SHADOW] = 0;
      this._cursors = s.cursors; this._grantMsg.slots = s.groupCap;
    }

    _applySetupSlot(ex, buf, m, po) {
      const ps = po.setupParams;
      if (ps != null) {
        if (!isArr(ps)) return slotErr("SETUP_PARAM", "setupParams must be an array");
        for (let i = 0; i < ps.length; i++) {
          const sp = ps[i];
          if (!sp || !isInt(sp.id) || sp.id < 0 || sp.id >= m.param_count || typeof sp.value !== "number" || !Number.isFinite(sp.value))
            return slotErr("SETUP_PARAM", `invalid setupParams[${i}]`);
          const rc = ex.param_set(sp.id, sp.value) | 0;
          if (rc !== ADSP_OK) return slotErr("SETUP_PARAM", `param_set(${sp.id}) failed rc=${rc}`);
        }
      }
      const st = (items, code, label, cname, count, meta, offs, lk, vk, eb, Ctor, commit) => {
        if (items == null) return null;
        if (!isArr(items)) return slotErr(code, `${label} must be an array`);
        for (let i = 0; i < items.length; i++) {
          const it = items[i];
          if (!it || !isInt(it.id) || it.id < 0 || it.id >= count) return slotErr(code, `invalid ${label}[${i}] id`);
          const need = meta[it.id][lk], vals = it[vk], off = offs[it.id];
          if (!vals || typeof vals.length !== "number" || vals.length !== need) return slotErr(code, `${label}[${i}] length mismatch`);
          if ((off & (eb - 1)) || off + need * eb > buf.byteLength) return slotErr(code, `${label}[${i}] stage out of bounds`);
          new Ctor(buf, off, need).set(vals);
          const rc = commit(it.id, need) | 0;
          if (rc !== ADSP_OK) return slotErr(code, `${cname}(${it.id}) failed rc=${rc}`);
        }
        return null;
      };
      return st(po.setupTables, "SETUP_TABLE", "setupTables", "table_commit", m.table_count, m.tables, m.wasm_offsets.table_stage, "length", "values", 4, Float32Array, ex.table_commit) ||
        st(po.setupBanks, "SETUP_BANK", "setupBanks", "bank_commit", m.bank_count, m.banks, m.wasm_offsets.bank_stage, "size", "coeffs", 8, Float64Array, ex.bank_commit);
    }

    _buildViews(frames) {
      this._ioInViews = makeIoViews(this._memBuf, this._ioInAddrs, frames);
      this._ioOutViews = makeIoViews(this._memBuf, this._ioOutAddrs, frames);
      this._viewFrames = frames;
      const sb = this._slotB;
      if (sb !== null) { sb.ioInViews = makeIoViews(sb.memBuf, sb.ioInAddrs, frames); sb.ioOutViews = makeIoViews(sb.memBuf, sb.ioOutAddrs, frames); sb.viewFrames = frames; }
    }

    _freeSlots() {
      const a = this._hdrI32, sh = this._variant === "shared";
      const used = ((sh ? Atomics.load(a, this._prodIdx) : a[this._prodIdx]) - (sh ? Atomics.load(a, this._consIdx) : a[this._consIdx])) | 0;
      return used < 0 || used >= this._ringCap ? 0 : this._ringCap - used;
    }

    _maybeGrant() {
      if (!this._disposed && this._ready && this._variant === "unshared" && !this._grantOut && this._freeSlots() >= this._groupCap) {
        this._grantOut = true; this.port.postMessage(this._grantMsg);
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
        this._clearSwapState(); this._rtI32[HAS_SHADOW] = 0; this._grantOut = false;
        this.port.postMessage({ type: "disposed" });
      } else if (msg.type === "swap") this._handleSwap(msg);
      else if (msg.type === "answer" && this._variant === "unshared" && this._ready) this._handleAnswer(msg.events);
    }

    _rejectSwap(swapId, code, message) {
      this.rejectedSwaps++;
      this.port.postMessage({ type: "swap_rejected", swapId, code, message });
    }

    _handleSwap(msg) {
      const swapId = msg.swapId ?? 0, rej = (c, m) => this._rejectSwap(swapId, c, m);
      try {
        const mA = this._manifest, mB = msg.manifest;
        if (!this._rackMode) return rej("RACK_DISABLED", "hot-swap requires processorOptions.rackMode === true");
        if (!this._ready || !mA) return rej("NOT_READY", "processor is not ready");
        if (this._slotB !== null) return rej("SWAP_BUSY", "a dual-slot swap is already in progress");
        if (!mB || mB.schema !== "adsp-wasm32-bundle-v1") return rej("MANIFEST", "missing or invalid incoming manifest");
        if (mB.channels_in !== mA.channels_in) return rej("CHANNELS_IN", `channels_in mismatch (${mB.channels_in} !== ${mA.channels_in})`);
        if (mB.channels_out !== mA.channels_out) return rej("CHANNELS_OUT", `channels_out mismatch (${mB.channels_out} !== ${mA.channels_out})`);
        if (mB.max_frames !== mA.max_frames) return rej("MAX_FRAMES", `max_frames mismatch (${mB.max_frames} !== ${mA.max_frames})`);
        if (!isInt(mB.latency_frames) || mB.latency_frames < 0 || mB.latency_frames > ADSP_RACK_LATENCY)
          return rej("RACK_LATENCY", `latency_frames (${mB.latency_frames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);
        const inVariant = msg.variant === "shared" ? "shared" : "unshared";
        if (inVariant !== this._variant) return rej("VARIANT", `variant mismatch (${inVariant} !== ${this._variant})`);
        if (!busesMatch(mA.buses, mB.buses)) return rej("BUS_LAYOUT", "incoming bus layout does not match active slot");
        if (!(msg.wasmModule instanceof WebAssembly.Module))
          return rej("WASM_MODULE", "swap requires pre-compiled WebAssembly.Module (sync compile on audio thread forbidden)");

        const res = this._instantiateSlot(msg, this._sampleRate, this._viewFrames || 128);
        if (!res.ok) return rej(res.code, res.message);
        const sb = res.slot;
        if (sb.latencyFrames < 0 || sb.latencyFrames > ADSP_RACK_LATENCY)
          return rej("RACK_LATENCY", `module latency_frames (${sb.latencyFrames}) exceeds L_rack (${ADSP_RACK_LATENCY})`);

        // O(P_A + P_B) parameter map & snapshot replication to slot B.
        const nParamsA = this._paramHas ? this._paramHas.length : 0, paramMapAtoB = new Int32Array(nParamsA).fill(-1);
        if (isArr(mA.params) && isArr(mB.params)) {
          const bByName = new Map();
          for (const pB of mB.params)
            if (pB && typeof pB.name === "string" && !bByName.has(pB.name) && isInt(pB.id) && pB.id >= 0 && pB.id < sb.paramHas.length) bByName.set(pB.name, pB.id);
          for (const pA of mA.params)
            if (pA && typeof pA.name === "string" && isInt(pA.id) && pA.id >= 0 && pA.id < nParamsA && bByName.has(pA.name)) paramMapAtoB[pA.id] = bByName.get(pA.name);
        } else if (mA.layout_hash === mB.layout_hash && mA.param_count === mB.param_count) {
          for (let id = 0, lim = Math.min(nParamsA, sb.paramHas.length); id < lim; id++) paramMapAtoB[id] = id;
        }
        if (msg.replicateParams !== false) {
          for (let aId = 0; aId < nParamsA; aId++) {
            const bId = paramMapAtoB[aId];
            if (bId >= 0 && this._paramHas[aId] && sb.paramHas[bId] === 0 && Number.isFinite(this._paramVals[aId]) &&
                (sb.ex.param_set(bId, this._paramVals[aId]) | 0) === ADSP_OK) { sb.paramVals[bId] = this._paramVals[aId]; sb.paramHas[bId] = 1; }
          }
        }

        const nBanksA = isInt(mA.bank_count) && mA.bank_count > 0 ? mA.bank_count : 0;
        const bankMapAtoB = buildStrictBankMap(mA.banks, mB.banks, nBanksA, mB.bank_count | 0);

        if (this._variant === "shared") {
          const cap = this._ringCap;
          if (!(this._mirrorPoolA?.length >= cap && this._mirrorPoolB?.length >= cap && this._mirrorMem?.length >= cap)) {
            const poolA = Array.from({ length: cap }, () => ({ kind: 0, flags: 0, target: 0, when: 0, stamp: 0, tag: 0, group: 0, value: 0 }));
            const poolB = Array.from({ length: cap }, () => ({ kind: 0, flags: 0, target: 0, when: 0, group: 0, value: 0 }));
            const mem = new Int32Array(cap);
            this._mirrorPoolA = poolA; this._mirrorPoolB = poolB; this._mirrorMem = mem;
          }
          this._rtI32[MIRROR] = Atomics.load(this._hdrI32, this._consIdx);
        }

        for (let c = 0; c < this._compB.length; c++) this._compB[c].fill(0);
        this._compWpB = 0; this._delayB = ADSP_RACK_LATENCY - sb.latencyFrames;
        this._paramMapAtoB = paramMapAtoB; this._bankMapAtoB = bankMapAtoB;
        this._swapId = swapId; this._swapPrerollLeft = ADSP_RACK_LATENCY; this._swapFadePos = 0;
        this._slotB = sb; // Publish only after setup succeeds.
        this.port.postMessage({ type: "swap_accepted", swapId, latencyFrames: sb.latencyFrames,
          rackLatency: ADSP_RACK_LATENCY, memoryBuffer: sb.variant === "shared" ? sb.memBuf : null });
      } catch (err) {
        this._clearSwapState(); rej("EXCEPTION", String(err));
      }
    }

    _replicateEventsToSlotB(snap) {
      const sb = this._slotB;
      if (!sb || sb.variant !== "unshared") return;
      const mA = this._manifest, mB = sb.manifest, pMap = this._paramMapAtoB, bMap = this._bankMapAtoB, mapped = [];
      const mk = (kind, flags, target, offset, group, value) => ({ kind, flags, target, offset, group, value });
      for (let si = 0; si < snap.length;) {
        const sz = classifyEventUnit(mA, snap, si, true);
        if (sz <= 0) break;
        const h = snap[si];
        if (h.kind === EV_PARAM_GROUP) {
          const members = [];
          for (let j = 1; j < sz; j++) {
            const m = snap[si + j];
            if (pMap && m.target >= 0 && m.target < pMap.length && pMap[m.target] >= 0)
              members.push(mk(EV_PARAM, EV_FLAG_MEMBER, pMap[m.target], m.offset, 0, m.value));
          }
          if (members.length === 1) {
            const m0 = members[0];
            mapped.push(mk(EV_PARAM, EV_FLAG_SINGLE, m0.target, m0.offset, 0, m0.value));
          } else if (members.length > 1) {
            mapped.push(mk(EV_PARAM_GROUP, EV_FLAG_HEAD, h.target, h.offset, members.length + 1, h.value));
            for (const mm of members) mapped.push(mm);
          }
        } else if (h.kind === EV_PARAM) {
          if (pMap && h.target >= 0 && h.target < pMap.length && pMap[h.target] >= 0)
            mapped.push(mk(EV_PARAM, EV_FLAG_SINGLE, pMap[h.target], h.offset, 0, h.value));
        } else if (h.kind === EV_BANK && bMap && h.target >= 0 && h.target < bMap.length && bMap[h.target] >= 0) {
          mapped.push(mk(h.kind, h.flags, bMap[h.target], h.offset, h.group, h.value));
          for (let j = 1; j < sz; j++) mapped.push(snap[si + j]);
        }
        si += sz;
      }
      if (mapped.length && validateEventBatch(mB, mapped, true) === ADSP_OK) this._pushRelative(mapped, sb);
    }

    // Publish a validated unshared batch. Update lead and parameter shadows only on success.
    _pushRelative(events, sb) {
      const ex = sb ? sb.ex : this._ex, m = sb ? sb.manifest : this._manifest;
      const dv = sb ? sb.mbDv : this._mbDv, base = sb ? sb.mbBase : this._mbBase;
      const pos = ex.position() | 0, n = events.length;
      let lead = sb ? sb.lead : this._lead, raised = 0;
      for (let i = 0; i < n;) {
        const sz = classifyEventUnit(m, events, i, true);
        if (sz <= 0) return false;
        const off = events[i].offset | 0, eff = off < lead ? lead : off, when = (pos + eff) | 0;
        if (eff > off) raised++;
        for (let j = 0; j < sz; j++) {
          const e = events[i + j];
          writeEventRecord(dv, base + (i + j) * ADSP_EV_STRIDE, e.kind, e.flags, e.target, when, e.group, e.value);
        }
        lead = eff; i += sz;
      }
      if ((ex.ring_push_n(n) | 0) !== ADSP_OK) return false;
      if (sb) sb.lead = lead;
      else { this._lead = lead; this.raisedStamps += raised; }
      const vals = sb ? sb.paramVals : this._paramVals, has = sb ? sb.paramHas : this._paramHas;
      if (vals) for (let i = 0; i < n; i++) {
        const e = events[i], id = e.target;
        if (e.kind === EV_PARAM && id >= 0 && id < vals.length) { vals[id] = e.value; has[id] = 1; }
      }
      return true;
    }

    _readCursors(sb) {
      const rt = this._rtI32, w = sb ? sb.cursors : this._cursors, a = sb ? sb.hdrI32 : this._hdrI32;
      const p = sb ? sb.prodIdx : this._prodIdx, c = sb ? sb.consIdx : this._consIdx;
      rt[PROD] = w ? w.l(p) | (w.h.value << 16) : Atomics.load(a, p);
      rt[CONS] = w ? w.l(c) | (w.h.value << 16) : Atomics.load(a, c);
      return rt;
    }

    // Track live parameters for the next swap.
    _trackSharedParams() {
      if (this._variant !== "shared" || !this._paramVals) return;
      const rt = this._readCursors(null), prodA = rt[PROD], consA = rt[CONS];
      let cursor = (rt[HAS_SHADOW] ? rt[SHADOW] : consA) | 0, n = (prodA - cursor) | 0;
      if (n < 0 || n > this._ringCap) { cursor = consA; n = (prodA - cursor) | 0; }
      if (n <= 0 || n > this._ringCap) return;
      const dvA = this._mbDv, rBase = this._ringBase, rMask = this._ringMask, pv = this._paramVals, ph = this._paramHas;
      for (let k = 0; k < n; k++) {
        const off = rBase + ((cursor + k) & rMask) * ADSP_EV_STRIDE;
        if (dvA.getUint16(off, true) !== EV_PARAM) continue;
        const tgt = dvA.getInt32(off + 4, true);
        if (tgt >= 0 && tgt < pv.length) { pv[tgt] = dvA.getFloat64(off + 16, true); ph[tgt] = 1; }
      }
      rt[SHADOW] = prodA; rt[HAS_SHADOW] = 1;
    }

    _mirrorSharedEventsToSlotB() {
      const sb = this._slotB;
      if (!sb || this._variant !== "shared" || sb.variant !== "shared") return;
      const rt = this._readCursors(null), prodA = rt[PROD], consA = rt[CONS];
      let cursor = rt[MIRROR], n = (prodA - cursor) | 0;
      if (n < 0 || n > this._ringCap) { cursor = consA; n = (prodA - cursor) | 0; }
      if (n <= 0 || n > this._ringCap) return;

      const dvA = this._mbDv, rBaseA = this._ringBase, rMaskA = this._ringMask;
      const poolA = this._mirrorPoolA, poolB = this._mirrorPoolB, memBuf = this._mirrorMem;
      // Pass small keys to helpers: run start for equal stamps in contiguous groups, record index for opaque tags.
      for (let k = 0; k < n; k++) {
        const off = rBaseA + ((cursor + k) & rMaskA) * ADSP_EV_STRIDE, rec = poolA[k];
        rec.kind = dvA.getUint16(off, true); rec.flags = dvA.getUint16(off + 2, true);
        rec.stamp = dvA.getInt32(off + 8, true); rec.tag = dvA.getInt32(off + 4, true);
        rec.when = k > 0 && rec.stamp === poolA[k - 1].stamp ? poolA[k - 1].when : k;
        rec.target = rec.kind === EV_PARAM_GROUP ? k : rec.tag;
        rec.group = dvA.getInt32(off + 12, true); rec.value = dvA.getFloat64(off + 16, true);
      }

      const mA = this._manifest, mB = sb.manifest, pMap = this._paramMapAtoB, bMap = this._bankMapAtoB;
      const gbB = mB.group_cap | 0, a = this._cursors, b = sb.cursors;
      let posA, posB;
      try {
        posA = a ? a.p() | (a.h.value << 16) : this._ex.position() | 0;
        posB = b ? b.p() | (b.h.value << 16) : sb.ex.position() | 0;
      } catch (_) { this.kernelErrors++; return; }
      let outCnt = 0;
      for (let si = 0; si < n;) {
        const sz = classifyEventUnit(mA, poolA, si, false, n);
        if (sz <= 0) { si++; continue; }
        const head = poolA[si];
        if (head.kind === EV_PARAM_GROUP) {
          let mCnt = 0;
          for (let j = 1; j < sz; j++) {
            const m = poolA[si + j];
            if (pMap && m.target >= 0 && m.target < pMap.length && pMap[m.target] >= 0) memBuf[mCnt++] = si + j;
          }
          const grouped = mCnt > 1 && mCnt + 1 <= gbB;
          if (outCnt + mCnt + (grouped ? 1 : 0) <= poolB.length) {
            if (grouped) setPoolEvent(poolB, outCnt++, head, EV_FLAG_HEAD, head.target, mCnt + 1);
            for (let j = 0; j < mCnt; j++) {
              const m = poolA[memBuf[j]];
              setPoolEvent(poolB, outCnt++, m, grouped ? EV_FLAG_MEMBER : EV_FLAG_SINGLE, pMap[m.target], 0);
            }
          }
        } else if (head.kind === EV_PARAM) {
          if (pMap && head.target >= 0 && head.target < pMap.length && pMap[head.target] >= 0 && outCnt < poolB.length)
            setPoolEvent(poolB, outCnt++, head, EV_FLAG_SINGLE, pMap[head.target], 0);
        } else if (head.kind === EV_BANK) {
          if (bMap && head.target >= 0 && head.target < bMap.length && bMap[head.target] >= 0 && outCnt + sz <= poolB.length) {
            const baseOut = outCnt;
            setPoolEvent(poolB, outCnt++, head, head.flags, bMap[head.target], head.group);
            for (let j = 1; j < sz; j++) {
              const s = poolA[si + j];
              setPoolEvent(poolB, outCnt++, s, s.flags, s.target, s.group);
            }
            if (classifyEventUnit(mB, poolB, baseOut, false, outCnt) !== sz) outCnt = baseOut;
          }
        }
        si += sz;
      }

      if (outCnt === 0) { rt[MIRROR] = prodA; return; }
      this._readCursors(sb);
      const prodB = rt[PROD], usedB = (prodB - rt[CONS]) | 0;
      if (usedB < 0 || sb.ringCap - usedB < outCnt) return;
      for (let k = 0; k < outCnt; k++) {
        const e = poolB[k], dv = sb.mbDv, o = sb.ringBase + ((prodB + k) & sb.ringMask) * ADSP_EV_STRIDE;
        const delta = (poolA[e.when].stamp - posA) | 0, when = (posB + (delta > 0 ? delta : 0)) | 0;
        dv.setUint16(o, e.kind, true); dv.setUint16(o + 2, e.flags, true);
        if (e.kind === EV_PARAM_GROUP) dv.setInt32(o + 4, poolA[e.target].tag, true);
        else dv.setInt32(o + 4, e.target, true);
        dv.setInt32(o + 8, when, true); dv.setInt32(o + 12, e.group, true); dv.setFloat64(o + 16, e.value, true);
        if (e.kind === EV_PARAM && e.target >= 0 && e.target < sb.paramVals.length) {
          sb.paramVals[e.target] = e.value; sb.paramHas[e.target] = 1;
        }
      }
      const next = (prodB + outCnt) | 0;
      if (sb.cursors) sb.cursors.s(sb.prodIdx, next & 65535, next >>> 16);
      else Atomics.store(sb.hdrI32, sb.prodIdx, next);
      rt[MIRROR] = prodA;
    }

    _handleAnswer(events) {
      if (!this._grantOut) { this.rejectedAnswers++; return; }
      try {
        if (!isArr(events)) { this.rejectedAnswers++; return; }
        const m = this._manifest, snap = snapshotEvents(events, true);
        if (validateEventBatch(m, snap, true) !== ADSP_OK || !this._pushRelative(snap, null)) this.rejectedAnswers++;
        else if (this._slotB !== null) { try { this._replicateEventsToSlotB(snap); } catch (_) {} }
      } catch (_) { this.rejectedAnswers++; }
      finally { this._grantOut = false; this._maybeGrant(); }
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
        this.shapeErrors++; if (bus.hasCapture) this._pendingGap = true; zeroAllOutputs(outputs); return true;
      }
      if (frames !== this._viewFrames) { this._buildViews(frames); this.viewResizeCount++; }

      const inV = this._ioInViews, inW = bus.inBusWidths, inBase = bus.inBusBases, inCap = bus.inBusIsCap;
      let capValid = false, capGen = -1;
      for (let b = 0; b < inW.length; b++) {
        const w = inW[b], base = inBase[b], ib = inputs && b < inputs.length ? inputs[b] : null;
        if (inCap[b] === 0) {
          for (let c = 0; c < w; c++) { const src = ib && c < ib.length ? ib[c] : null; if (src && src.length === frames) inV[base + c].set(src); else inV[base + c].fill(0); }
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
        this.kernelErrors++; if (bus.hasCapture) this._pendingGap = true; zeroAllOutputs(outputs); return true;
      }

      let swappedThisQuantum = false;
      const outV = this._ioOutViews;
      if (!this._rackMode) {
        for (let b = 0; b < nOutBuses; b++) { const ob = outputs[b], w = outW[b], base = outBase[b]; for (let c = 0; c < w; c++) ob[c].set(outV[base + c]); }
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
            const abortMsg = this._swapAbortMsg; abortMsg.swapId = this._swapId; abortMsg.rc = rcB;
            this.port.postMessage(abortMsg); copyScratchToOutputs(outputs, outW, outBase, scrA, frames);
          } else {
            const scrB = this._scratchB, fadeTbl = this._fadeTable;
            let preroll = this._swapPrerollLeft, fadePos = this._swapFadePos;
            this._compWpB = applyCompDelay(sb.ioOutViews, this._compB, this._compWpB, this._delayB, scrB, frames);
            for (let i = 0; i < frames; i++) {
              let mode = 2, wt = 0;
              if (preroll > 0) { mode = 0; preroll--; }
              else if (fadePos < ADSP_SWAP_FADE_FRAMES) { mode = 1; wt = fadeTbl[fadePos++]; }
              const omw = 1.0 - wt;
              for (let b = 0; b < nOutBuses; b++) {
                const ob = outputs[b], w = outW[b], base = outBase[b];
                for (let c = 0; c < w; c++) {
                  const idx = base + c;
                  ob[c][i] = mode === 0 ? scrA[idx][i] : mode === 2 ? scrB[idx][i] : omw * scrA[idx][i] + wt * scrB[idx][i];
                }
              }
            }
            this._swapPrerollLeft = preroll; this._swapFadePos = fadePos;
            sb.lead = sb.lead > frames ? sb.lead - frames : 0;
            if (fadePos >= ADSP_SWAP_FADE_FRAMES) {
              const oldComp = this._compA; this._compA = this._compB; this._compB = oldComp;
              this._compWpA = this._compWpB; this._delayA = this._delayB;
              this._applyActiveSlot(sb); this._clearSwapState(); swappedThisQuantum = true; this.swapCount++;
              const doneMsg = this._swapDoneMsg; doneMsg.swapId = this._swapId; doneMsg.latencyFrames = this._manifest.latency_frames | 0;
              doneMsg.memoryBuffer = this._variant === "shared" ? this._memBuf : null; this.port.postMessage(doneMsg);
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

export function registerAdspProcessor(name = "adsp-audio-worklet") {
  const g = globalThis;
  if (typeof g.AudioWorkletProcessor !== "function" || typeof g.registerProcessor !== "function") return null;
  const Cls = createAdspProcessorClass(g.AudioWorkletProcessor, () => g.sampleRate, () => g.currentFrame);
  g.registerProcessor(name, Cls);
  return Cls;
}

registerAdspProcessor();

// Alien audio_rt web ring and event-batch helpers (docs/ALIEN-AUDIO-DSP-DESIGN.md §§5.5, 5.6, 8.3).
// Shared by main-thread producers (SAB and MessagePort grant modes) and the AudioWorklet processor.

export const ADSP_ABI = 1;
export const ADSP_MAGIC = 0x50534441;
export const ADSP_INIT_READY = 1;
export const ADSP_EV_STRIDE = 24;
export const ADSP_HDR_BYTES = 384;

export const ADSP_OK = 0;
export const ADSP_ERR_SLAB = -1;
export const ADSP_ERR_ARG = -2;
export const ADSP_ERR_FULL = -3;
export const ADSP_ERR_MALFORMED = -4;
export const ADSP_ERR_UNSTABLE = -5;

export const EV_FLAG_SINGLE = 0;
export const EV_FLAG_HEAD = 1;
export const EV_FLAG_MEMBER = 2;

export const EV_PARAM = 1;
export const EV_PARAM_GROUP = 2;
export const EV_BANK = 3;
export const EV_BANK_COEF = 4;

export const MAX_REL_OFFSET = 0x40000000;
export const GEN_MIN = 8388608;
export const GEN_MAX = 16777216;

function isU32(v) {
  return Number.isInteger(v) && v >= 0 && v <= 0xffffffff;
}

function isPow2(v) {
  return Number.isInteger(v) && v > 0 && (v & (v - 1)) === 0;
}

function rangesOverlap(a0, a1, b0, b1) {
  return a0 < b1 && b0 < a1;
}

// Validate canonical header offsets, slab bounds, ring disjointness from I/O, and mailbox bounds (§5.6).
export function validateManifestLayoutBounds(manifest, bufByteLen) {
  if (!manifest || manifest.schema !== "adsp-wasm32-bundle-v1") return "invalid manifest schema";
  const ho = manifest.header_offsets;
  if (
    !ho ||
    ho.magic !== 0 ||
    ho.init !== 4 ||
    ho.hash !== 8 ||
    ho.size !== 16 ||
    ho.prod !== 128 ||
    ho.cons !== 256 ||
    ho.pos !== 260
  ) {
    return "non-canonical header_offsets";
  }
  const sb = manifest.slab_offset;
  const sbytes = manifest.slab_bytes;
  const rcap = manifest.ring_cap;
  const gcap = manifest.group_cap;
  const maxFr = manifest.max_frames;
  const chIn = manifest.channels_in;
  const chOut = manifest.channels_out;
  const wo = manifest.wasm_offsets;
  if (
    !Number.isInteger(sb) || sb < 16 || (sb & 7) !== 0 ||
    !Number.isInteger(sbytes) || sbytes < ADSP_HDR_BYTES ||
    sb + sbytes > bufByteLen ||
    !isPow2(rcap) ||
    !Number.isInteger(gcap) || gcap < 1 || gcap > rcap ||
    !Number.isInteger(maxFr) || maxFr < 1 ||
    !Number.isInteger(chIn) || chIn < 0 ||
    !Number.isInteger(chOut) || chOut < 0 ||
    !wo ||
    !Number.isInteger(wo.ring) || !Number.isInteger(wo.mailbox) ||
    !Array.isArray(wo.io_in) || wo.io_in.length !== chIn ||
    !Array.isArray(wo.io_out) || wo.io_out.length !== chOut
  ) {
    return "invalid manifest geometry fields";
  }

  const ringStart = wo.ring;
  const ringBytes = rcap * ADSP_EV_STRIDE;
  const ringEnd = ringStart + ringBytes;
  if ((ringStart & 7) !== 0 || ringStart < sb + ADSP_HDR_BYTES || ringEnd > sb + sbytes) {
    return "ring offset out of slab bounds or misaligned";
  }

  const ioBytes = maxFr * 4;
  for (let i = 0; i < chIn; i++) {
    const a = wo.io_in[i];
    if (!Number.isInteger(a) || (a & 3) !== 0 || a < sb + ADSP_HDR_BYTES || a + ioBytes > sb + sbytes) {
      return `io_in[${i}] out of slab bounds`;
    }
    if (rangesOverlap(ringStart, ringEnd, a, a + ioBytes)) {
      return `ring overlaps io_in[${i}]`;
    }
  }
  for (let i = 0; i < chOut; i++) {
    const a = wo.io_out[i];
    if (!Number.isInteger(a) || (a & 3) !== 0 || a < sb + ADSP_HDR_BYTES || a + ioBytes > sb + sbytes) {
      return `io_out[${i}] out of slab bounds`;
    }
    if (rangesOverlap(ringStart, ringEnd, a, a + ioBytes)) {
      return `ring overlaps io_out[${i}]`;
    }
  }

  const mbStart = wo.mailbox;
  const mbEnd = mbStart + gcap * ADSP_EV_STRIDE;
  if ((mbStart & 7) !== 0 || mbStart < sb + sbytes || mbEnd > bufByteLen) {
    return "mailbox out of linear memory bounds or overlaps slab";
  }

  return "";
}

function bankById(manifest, bid) {
  const bs = manifest.banks;
  if (!Array.isArray(bs)) return null;
  for (let i = 0; i < bs.length; i++) {
    if (bs[i] && bs[i].id === bid) return bs[i];
  }
  return null;
}

function checkTime(ev, relative) {
  const t = relative ? ev.offset : ev.when;
  if (relative) return Number.isInteger(t) && t >= 0 && t < MAX_REL_OFFSET;
  return isU32(t);
}

function checkBankUnit(manifest, events, pos, avail, head, relative) {
  const gr = head.group;
  if (!isU32(head.target)) return -1;
  const bk = bankById(manifest, head.target);
  if (!bk || gr < 2 || gr > avail) return -1;
  const nmem = gr - 1;
  const bsz = bk.size;
  const bus = bk.unit_size;
  if (!Number.isInteger(bsz) || bsz <= 0 || !Number.isInteger(bus) || bus <= 0) return -1;
  const hTime = relative ? head.offset : head.when;

  if (!bk.partial) {
    if (nmem !== bsz) return -1;
    for (let j = 0; j < bsz; j++) {
      const m = events[pos + 1 + j];
      if (!m || typeof m !== "object") return -1;
      const mt = relative ? m.offset : m.when;
      if (m.flags !== EV_FLAG_MEMBER || m.kind !== EV_BANK_COEF) return -1;
      if (m.group !== 0 || m.target !== j || mt !== hTime || typeof m.value !== "number") return -1;
    }
    return gr;
  }

  if (nmem % bus !== 0) return -1;
  let prevEnd = -1;
  for (let j = 0; j < nmem; j += bus) {
    const first = events[pos + 1 + j];
    if (!first || typeof first !== "object" || !isU32(first.target)) return -1;
    const base = first.target;
    if (base >= bsz || base <= prevEnd || base % bus !== 0 || base + bus > bsz) return -1;
    for (let k = 0; k < bus; k++) {
      const m = events[pos + 1 + j + k];
      if (!m || typeof m !== "object") return -1;
      const mt = relative ? m.offset : m.when;
      if (m.flags !== EV_FLAG_MEMBER || m.kind !== EV_BANK_COEF) return -1;
      if (m.group !== 0 || m.target !== base + k || mt !== hTime || typeof m.value !== "number") return -1;
    }
    prevEnd = base + bus - 1;
  }
  return gr;
}

// Validate one event unit starting at `events[pos]` (bounded by `end`); returns unit record count or -1.
export function classifyEventUnit(manifest, events, pos, relative = false, end = events.length) {
  const avail = end - pos;
  if (avail <= 0) return -1;
  const ev = events[pos];
  if (!ev || typeof ev !== "object" || !checkTime(ev, relative)) return -1;
  if (typeof ev.value !== "number") return -1;
  const np = manifest.param_count | 0;
  const gb = manifest.group_cap | 0;

  if (ev.flags === EV_FLAG_SINGLE) {
    if (ev.group !== 0) return -1;
    if (ev.kind === EV_PARAM) {
      if (!isU32(ev.target) || ev.target >= np) return -1;
      return 1;
    }
    return -1;
  }

  if (ev.flags === EV_FLAG_HEAD) {
    const gr = ev.group;
    if (!Number.isInteger(gr) || gr < 1 || gr > gb || gr > avail) return -1;
    if (!isU32(ev.target)) return -1;
    const hTime = relative ? ev.offset : ev.when;
    if (ev.kind === EV_PARAM_GROUP) {
      for (let j = 1; j < gr; j++) {
        const m = events[pos + j];
        if (!m || typeof m !== "object") return -1;
        const mt = relative ? m.offset : m.when;
        if (m.flags !== EV_FLAG_MEMBER || m.kind !== EV_PARAM) return -1;
        if (m.group !== 0 || !isU32(m.target) || m.target >= np || mt !== hTime) return -1;
        if (typeof m.value !== "number") return -1;
      }
      return gr;
    }
    if (ev.kind === EV_BANK) {
      return checkBankUnit(manifest, events, pos, avail, ev, relative);
    }
  }
  return -1;
}

// Validate a full batch against the §5.5 grammar.
// When `relative` is true (unshared MessagePort answer), enforces non-decreasing `offset` in [0, 2^30).
export function validateEventBatch(manifest, events, relative = false) {
  if (!Array.isArray(events)) return ADSP_ERR_ARG;
  const n = events.length;
  const gb = manifest.group_cap | 0;
  if (n < 1 || n > gb) return ADSP_ERR_ARG;
  let pos = 0;
  let prevOff = -1;
  while (pos < n) {
    const sz = classifyEventUnit(manifest, events, pos, relative);
    if (sz <= 0 || pos + sz > n) return ADSP_ERR_MALFORMED;
    if (relative) {
      const off = events[pos].offset;
      if (off < prevOff) return ADSP_ERR_MALFORMED;
      prevOff = off;
    }
    pos += sz;
  }
  return ADSP_OK;
}

// Snapshot validated event records into flat primitives so getters cannot mutate values between check and write.
export function snapshotEvents(events, relative = false) {
  const n = events.length;
  const out = new Array(n);
  for (let i = 0; i < n; i++) {
    const e = events[i];
    if (!e || typeof e !== "object") {
      out[i] = null;
      continue;
    }
    out[i] = {
      kind: e.kind,
      flags: e.flags,
      target: e.target,
      when: relative ? 0 : e.when,
      offset: relative ? e.offset : 0,
      group: e.group,
      value: e.value,
    };
  }
  return out;
}

// Encode one 24-byte ADSP event record into a DataView at `byteOff`.
export function writeEventRecord(dv, byteOff, kind, flags, target, whenU32, group, value) {
  dv.setUint16(byteOff + 0, kind & 0xffff, true);
  dv.setUint16(byteOff + 2, flags & 0xffff, true);
  dv.setUint32(byteOff + 4, target >>> 0, true);
  dv.setUint32(byteOff + 8, whenU32 >>> 0, true);
  dv.setUint32(byteOff + 12, group >>> 0, true);
  dv.setFloat64(byteOff + 16, value, true);
}

// Shared-memory SPSC producer for the COOP/COEP `SharedArrayBuffer` AudioWorklet variant (§8.3).
export class SharedRingProducer {
  constructor(sab, manifest) {
    if (typeof SharedArrayBuffer === "undefined" || !(sab instanceof SharedArrayBuffer)) {
      throw new TypeError("SharedRingProducer requires a SharedArrayBuffer");
    }
    const err = validateManifestLayoutBounds(manifest, sab.byteLength);
    if (err) throw new RangeError(`SharedRingProducer manifest invalid: ${err}`);

    this.manifest = manifest;
    this.stopped = false;
    const sb = manifest.slab_offset >>> 0;
    const ho = manifest.header_offsets;
    this._i32 = new Int32Array(sab);
    this._dv = new DataView(sab);
    this._magicIdx = (sb + ho.magic) >>> 2;
    this._initIdx = (sb + ho.init) >>> 2;
    this._hashLoIdx = (sb + ho.hash) >>> 2;
    this._hashHiIdx = (sb + ho.hash + 4) >>> 2;
    this._sizeIdx = (sb + ho.size) >>> 2;
    this._prodIdx = (sb + ho.prod) >>> 2;
    this._consIdx = (sb + ho.cons) >>> 2;
    this._posIdx = (sb + ho.pos) >>> 2;
    this._ringBase = manifest.wasm_offsets.ring >>> 0;
    this._ringCap = manifest.ring_cap >>> 0;
    this._ringMask = (this._ringCap - 1) >>> 0;
    this._slabBytes = manifest.slab_bytes >>> 0;
    const h = BigInt(manifest.layout_hash);
    this._hashLo = Number(h & 0xffffffffn) >>> 0;
    this._hashHi = Number((h >> 32n) & 0xffffffffn) >>> 0;
  }

  _slabOk() {
    const a = this._i32;
    if ((Atomics.load(a, this._magicIdx) >>> 0) !== ADSP_MAGIC) return false;
    if ((Atomics.load(a, this._initIdx) >>> 0) !== ADSP_INIT_READY) return false;
    if ((Atomics.load(a, this._hashLoIdx) >>> 0) !== this._hashLo) return false;
    if ((Atomics.load(a, this._hashHiIdx) >>> 0) !== this._hashHi) return false;
    if ((Atomics.load(a, this._sizeIdx) >>> 0) !== this._slabBytes) return false;
    return true;
  }

  // Return live 32-bit unsigned frame position, or -1 if stopped or slab header invalid.
  position() {
    if (this.stopped || !this._slabOk()) return -1;
    return Atomics.load(this._i32, this._posIdx) >>> 0;
  }

  pushBatch(events) {
    if (this.stopped || !this._slabOk()) return ADSP_ERR_SLAB;
    if (!Array.isArray(events)) return ADSP_ERR_ARG;
    const snap = snapshotEvents(events, false);
    const vrc = validateEventBatch(this.manifest, snap, false);
    if (vrc !== ADSP_OK) return vrc;
    const n = snap.length;
    const a = this._i32;
    const prod = Atomics.load(a, this._prodIdx) >>> 0;
    const cons = Atomics.load(a, this._consIdx) >>> 0;
    const used = (prod - cons) >>> 0;
    if (used > this._ringCap || this._ringCap - used < n) return ADSP_ERR_FULL;
    const dv = this._dv;
    const base = this._ringBase;
    const mask = this._ringMask;
    for (let k = 0; k < n; k++) {
      const e = snap[k];
      const off = base + (((prod + k) & mask) >>> 0) * ADSP_EV_STRIDE;
      writeEventRecord(dv, off, e.kind, e.flags, e.target, e.when, e.group, e.value);
    }
    Atomics.store(a, this._prodIdx, (prod + n) | 0);
    return ADSP_OK;
  }

  stop() {
    this.stopped = true;
  }
}

// Demand-driven single-grant producer for the unshared MessagePort variant (§8.3).
export class UnsharedGrantProducer {
  constructor(port, manifest, options = {}) {
    const lim = options.maxQueuedUnits === undefined ? 256 : options.maxQueuedUnits;
    if (!Number.isSafeInteger(lim) || lim < 0) {
      throw new RangeError("UnsharedGrantProducer maxQueuedUnits must be a non-negative safe integer");
    }
    this.port = port;
    this.manifest = manifest;
    this.maxQueuedUnits = lim;
    this.groupCap = manifest.group_cap | 0;
    this.hasGrant = false;
    this.stopped = false;
    this.queue = [];
    this.droppedUnits = 0;
    this.sentAnswers = 0;
    this.grantsReceived = 0;
  }

  // Enqueue one whole validated event unit whose records use integer `offset` in [0, 2^30).
  enqueueUnit(unitEvents) {
    if (this.stopped) return ADSP_ERR_SLAB;
    if (!Array.isArray(unitEvents) || unitEvents.length < 1 || unitEvents.length > this.groupCap) {
      return ADSP_ERR_ARG;
    }
    const snap = snapshotEvents(unitEvents, true);
    const sz = classifyEventUnit(this.manifest, snap, 0, true);
    if (sz !== snap.length) return ADSP_ERR_MALFORMED;
    if (this.queue.length >= this.maxQueuedUnits) {
      this.droppedUnits++;
      return ADSP_ERR_FULL;
    }
    this.queue.push(snap);
    this._flush();
    return ADSP_OK;
  }

  // Called when the worklet processor delivers a grant reserving `group_cap` slots.
  onGrant() {
    if (this.stopped) return;
    this.grantsReceived++;
    this.hasGrant = true;
    this._flush();
  }

  _flush() {
    if (this.stopped || !this.hasGrant || this.queue.length === 0) return;
    const batch = [];
    let lastOff = -1;
    while (this.queue.length > 0) {
      const u = this.queue[0];
      if (batch.length + u.length > this.groupCap) break;
      const uOff = u[0].offset;
      if (batch.length > 0 && uOff < lastOff) break;
      this.queue.shift();
      lastOff = uOff;
      for (let i = 0; i < u.length; i++) batch.push(u[i]);
    }
    if (batch.length === 0) return;
    this.hasGrant = false;
    this.sentAnswers++;
    this.port.postMessage({ type: "answer", events: batch });
  }

  stop() {
    this.stopped = true;
    this.hasGrant = false;
    this.queue.length = 0;
  }
}

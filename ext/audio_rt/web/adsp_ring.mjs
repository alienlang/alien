// Alien audio_rt web ring and event-batch helpers (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.5, 5.6, 8.3).
// Shared by main-thread producers (SAB and MessagePort grant modes) and the AudioWorklet processor.

export const ADSP_ABI = 1, ADSP_MAGIC = 0x50534441, ADSP_INIT_READY = 1, ADSP_EV_STRIDE = 24, ADSP_HDR_BYTES = 384;
export const ADSP_OK = 0, ADSP_ERR_SLAB = -1, ADSP_ERR_ARG = -2, ADSP_ERR_FULL = -3, ADSP_ERR_MALFORMED = -4, ADSP_ERR_UNSTABLE = -5;
export const EV_FLAG_SINGLE = 0, EV_FLAG_HEAD = 1, EV_FLAG_MEMBER = 2;
export const EV_PARAM = 1, EV_PARAM_GROUP = 2, EV_BANK = 3, EV_BANK_COEF = 4;
export const MAX_REL_OFFSET = 0x40000000, GEN_MIN = 8388608, GEN_MAX = 16777216;

const isInt = Number.isInteger;
const isU32 = (v) => isInt(v) && v >= 0 && v <= 0xffffffff;
const isPow2 = (v) => isInt(v) && v > 0 && (v & (v - 1)) === 0;
const evTime = (e, rel) => (rel ? e.offset : e.when);
const checkTimeVal = (t, rel) => (rel ? isInt(t) && t >= 0 && t < MAX_REL_OFFSET : isU32(t));

function checkIoAddrs(addrs, label, sb, sbytes, ioBytes, r0, r1) {
  for (let i = 0; i < addrs.length; i++) {
    const a = addrs[i];
    if (!isInt(a) || (a & 3) !== 0 || a < sb + ADSP_HDR_BYTES || a + ioBytes > sb + sbytes)
      return `${label}[${i}] out of slab bounds`;
    if (r0 < a + ioBytes && a < r1) return `ring overlaps ${label}[${i}]`;
  }
  return "";
}

// Validate canonical header offsets, slab bounds, ring disjointness from I/O, and mailbox bounds (section 5.6).
export function validateManifestLayoutBounds(manifest, bufByteLen) {
  if (!manifest || manifest.schema !== "adsp-wasm32-bundle-v1") return "invalid manifest schema";
  const ho = manifest.header_offsets;
  if (!ho || ho.magic !== 0 || ho.init !== 4 || ho.hash !== 8 || ho.size !== 16 || ho.prod !== 128 || ho.cons !== 256 || ho.pos !== 260)
    return "non-canonical header_offsets";
  const { slab_offset: sb, slab_bytes: sbytes, ring_cap: rcap, group_cap: gcap, max_frames: maxFr, channels_in: chIn, channels_out: chOut, wasm_offsets: wo } = manifest;
  if (!isInt(sb) || sb < 16 || (sb & 7) !== 0 || !isInt(sbytes) || sbytes < ADSP_HDR_BYTES || sb + sbytes > bufByteLen ||
      !isPow2(rcap) || !isInt(gcap) || gcap < 1 || gcap > rcap || !isInt(maxFr) || maxFr < 1 ||
      !isInt(chIn) || chIn < 0 || !isInt(chOut) || chOut < 0 || !wo || !isInt(wo.ring) || !isInt(wo.mailbox) ||
      !Array.isArray(wo.io_in) || wo.io_in.length !== chIn || !Array.isArray(wo.io_out) || wo.io_out.length !== chOut)
    return "invalid manifest geometry fields";

  const r0 = wo.ring, r1 = r0 + rcap * ADSP_EV_STRIDE;
  if ((r0 & 7) !== 0 || r0 < sb + ADSP_HDR_BYTES || r1 > sb + sbytes) return "ring offset out of slab bounds or misaligned";
  const ioBytes = maxFr * 4;
  const eIn = checkIoAddrs(wo.io_in, "io_in", sb, sbytes, ioBytes, r0, r1);
  if (eIn) return eIn;
  const eOut = checkIoAddrs(wo.io_out, "io_out", sb, sbytes, ioBytes, r0, r1);
  if (eOut) return eOut;
  const mb0 = wo.mailbox, mb1 = mb0 + gcap * ADSP_EV_STRIDE;
  if ((mb0 & 7) !== 0 || mb0 < sb + sbytes || mb1 > bufByteLen) return "mailbox out of linear memory bounds or overlaps slab";
  return "";
}

function checkBankCoefs(events, start, base, count, hTime, rel) {
  for (let k = 0; k < count; k++) {
    const m = events[start + k];
    if (!m || typeof m !== "object" || m.flags !== EV_FLAG_MEMBER || m.kind !== EV_BANK_COEF ||
        m.group !== 0 || m.target !== base + k || evTime(m, rel) !== hTime || typeof m.value !== "number")
      return false;
  }
  return true;
}

// Private immutable lookup descriptors keyed ONLY by `freezeBanks()` output arrays. The WeakMap key set doubles as
// the private brand: no other array (frozen, getter-backed, or Proxy) can ever enter it, and descriptors never escape.
const FROZEN_BANK_IDX = new WeakMap();

// Build a lookup descriptor in one O(B) pass (sparse layouts take a second O(B) Map pass); reads each entry/id once.
function buildBankIndex(banks) {
  if (!Array.isArray(banks)) return null;
  const n = banks.length;
  let dense = true;
  for (let i = 0; i < n; i++) {
    const b = banks[i];
    if (!b || typeof b !== "object" || b.id !== i) { dense = false; break; }
  }
  let map = null;
  if (!dense) {
    map = new Map();
    for (let i = 0; i < n; i++) {
      const b = banks[i];
      if (!b || typeof b !== "object") continue;
      const id = b.id;
      if (isU32(id) && !map.has(id)) map.set(id, b);
    }
  }
  return { banks, n, dense, map };
}

// Return the cached descriptor for `freezeBanks()` output, else a fresh per-call descriptor (never cached).
function bankIndexOf(banks) {
  const c = FROZEN_BANK_IDX.get(banks);
  return c !== undefined ? c : buildBankIndex(banks);
}

// Resolve bank `target` through a descriptor in O(1) (dense re-checks the entry id; sparse uses the Map).
function lookupBank(idx, target) {
  if (!idx.dense) return idx.map.get(target) || null;
  if (target >= idx.n) return null;
  const cand = idx.banks[target];
  return cand && typeof cand === "object" && cand.id === target ? cand : null;
}

// Copy `banks` into frozen plain-data entries (each field read once, no getters survive) and prime the private index.
export function freezeBanks(banks) {
  const n = Array.isArray(banks) ? banks.length : 0;
  const out = new Array(n);
  for (let i = 0; i < n; i++) {
    const b = banks[i];
    if (!b || typeof b !== "object") { out[i] = null; continue; }
    const id = b.id, name = b.name, size = b.size, unitSize = b.unit_size, partial = b.partial;
    out[i] = Object.freeze({
      id: typeof id === "number" ? id : NaN, name: typeof name === "string" ? name : undefined,
      size: typeof size === "number" ? size : NaN, unit_size: typeof unitSize === "number" ? unitSize : NaN,
      partial: typeof partial === "boolean" ? partial : undefined,
    });
  }
  Object.freeze(out);
  FROZEN_BANK_IDX.set(out, buildBankIndex(out));
  return out;
}

// Report whether `banks` carries a primed immutable O(1) index (true ONLY for `freezeBanks()` output); never leaks it.
export function primeBankIndex(banks) {
  return FROZEN_BANK_IDX.has(banks);
}

function checkBankUnit(events, pos, avail, head, hTime, rel, bidx) {
  const gr = head.group, tgt = head.target;
  if (!isU32(tgt) || bidx === null) return -1;
  const bk = lookupBank(bidx, tgt);
  if (!bk || gr < 2 || gr > avail) return -1;
  const partial = bk.partial, bsz = bk.size, bus = bk.unit_size;
  if (typeof partial !== "boolean") return -1;
  const nmem = gr - 1;
  if (!isInt(bsz) || bsz <= 0 || !isInt(bus) || bus <= 0) return -1;
  if (!partial) return nmem === bsz && checkBankCoefs(events, pos + 1, 0, bsz, hTime, rel) ? gr : -1;
  if (nmem % bus !== 0) return -1;
  let prevEnd = -1;
  for (let j = 0; j < nmem; j += bus) {
    const first = events[pos + 1 + j];
    if (!first || typeof first !== "object" || !isU32(first.target)) return -1;
    const base = first.target;
    if (base >= bsz || base <= prevEnd || base % bus !== 0 || base + bus > bsz) return -1;
    if (!checkBankCoefs(events, pos + 1 + j, base, bus, hTime, rel)) return -1;
    prevEnd = base + bus - 1;
  }
  return gr;
}

// Classify one unit from its once-resolved head `ev`, `kind`, and `hTime` (getters cannot flip between checks);
// `bidx` is a batch-shared bank descriptor, or `undefined` to build one lazily for a bank head.
function classifyUnitIdx(manifest, events, pos, ev, kind, hTime, relative, end, bidx) {
  const avail = end - pos;
  if (avail <= 0) return -1;
  if (!ev || typeof ev !== "object" || !checkTimeVal(hTime, relative) || typeof ev.value !== "number") return -1;
  const np = manifest.param_count | 0, gb = manifest.group_cap | 0;
  if (ev.flags === EV_FLAG_SINGLE)
    return ev.group === 0 && kind === EV_PARAM && isU32(ev.target) && ev.target < np ? 1 : -1;
  if (ev.flags === EV_FLAG_HEAD) {
    const gr = ev.group;
    if (!isInt(gr) || gr < 1 || gr > gb || gr > avail || !isU32(ev.target)) return -1;
    if (kind === EV_PARAM_GROUP) {
      for (let j = 1; j < gr; j++) {
        const m = events[pos + j];
        if (!m || typeof m !== "object" || m.flags !== EV_FLAG_MEMBER || m.kind !== EV_PARAM ||
            m.group !== 0 || !isU32(m.target) || m.target >= np || evTime(m, relative) !== hTime || typeof m.value !== "number")
          return -1;
      }
      return gr;
    }
    if (kind === EV_BANK)
      return checkBankUnit(events, pos, avail, ev, hTime, relative, bidx === undefined ? bankIndexOf(manifest.banks) : bidx);
  }
  return -1;
}

// Validate one event unit starting at `events[pos]` (bounded by `end`); returns unit record count or -1.
export function classifyEventUnit(manifest, events, pos, relative = false, end = events.length) {
  if (end - pos <= 0) return -1;
  const ev = events[pos], isObj = ev && typeof ev === "object";
  return classifyUnitIdx(manifest, events, pos, ev, isObj ? ev.kind : undefined, isObj ? evTime(ev, relative) : undefined, relative, end, undefined);
}

// Validate a full batch against the section 5.5 grammar: each head, its kind, and its time/offset are resolved once per
// unit, and the bank index is built at most once per batch (O(B + U)) even under hostile flipping getters.
export function validateEventBatch(manifest, events, relative = false) {
  if (!Array.isArray(events)) return ADSP_ERR_ARG;
  const n = events.length, gb = manifest.group_cap | 0;
  if (n < 1 || n > gb) return ADSP_ERR_ARG;
  let bidx;
  for (let pos = 0, prevOff = -1; pos < n;) {
    const ev = events[pos], isObj = ev && typeof ev === "object";
    const kind = isObj ? ev.kind : undefined, hTime = isObj ? evTime(ev, relative) : undefined;
    if (bidx === undefined && kind === EV_BANK) bidx = bankIndexOf(manifest.banks);
    const sz = classifyUnitIdx(manifest, events, pos, ev, kind, hTime, relative, n, bidx);
    if (sz <= 0 || pos + sz > n) return ADSP_ERR_MALFORMED;
    if (relative) {
      if (hTime < prevOff) return ADSP_ERR_MALFORMED;
      prevOff = hTime;
    }
    pos += sz;
  }
  return ADSP_OK;
}

// Snapshot validated event records into flat primitives so getters cannot mutate values between check and write.
export function snapshotEvents(events, relative = false) {
  const n = events.length, out = new Array(n);
  for (let i = 0; i < n; i++) {
    const e = events[i];
    out[i] = !e || typeof e !== "object"
      ? null
      : { kind: e.kind, flags: e.flags, target: e.target, when: relative ? 0 : e.when, offset: relative ? e.offset : 0, group: e.group, value: e.value };
  }
  return out;
}

// Encode one 24-byte ADSP event record into a DataView at `byteOff`.
export function writeEventRecord(dv, byteOff, kind, flags, target, whenU32, group, value) {
  dv.setUint16(byteOff, kind & 0xffff, true);
  dv.setUint16(byteOff + 2, flags & 0xffff, true);
  dv.setUint32(byteOff + 4, target >>> 0, true);
  dv.setUint32(byteOff + 8, whenU32 >>> 0, true);
  dv.setUint32(byteOff + 12, group >>> 0, true);
  dv.setFloat64(byteOff + 16, value, true);
}

// Shared-memory SPSC producer for the COOP/COEP `SharedArrayBuffer` AudioWorklet variant (section 8.3).
export class SharedRingProducer {
  constructor(sab, manifest) {
    if (typeof SharedArrayBuffer === "undefined" || !(sab instanceof SharedArrayBuffer))
      throw new TypeError("SharedRingProducer requires a SharedArrayBuffer");
    const err = validateManifestLayoutBounds(manifest, sab.byteLength);
    if (err) throw new RangeError(`SharedRingProducer manifest invalid: ${err}`);
    this.manifest = manifest;
    this.stopped = false;
    const sb = manifest.slab_offset >>> 0, ho = manifest.header_offsets, h = BigInt(manifest.layout_hash);
    this._i32 = new Int32Array(sab);
    this._dv = new DataView(sab);
    this._magicIdx = (sb + ho.magic) >>> 2;  this._initIdx = (sb + ho.init) >>> 2;
    this._hashLoIdx = (sb + ho.hash) >>> 2;  this._hashHiIdx = (sb + ho.hash + 4) >>> 2;
    this._sizeIdx = (sb + ho.size) >>> 2;    this._prodIdx = (sb + ho.prod) >>> 2;
    this._consIdx = (sb + ho.cons) >>> 2;    this._posIdx = (sb + ho.pos) >>> 2;
    this._ringBase = manifest.wasm_offsets.ring >>> 0;
    this._ringCap = manifest.ring_cap >>> 0;
    this._ringMask = (this._ringCap - 1) >>> 0;
    this._slabBytes = manifest.slab_bytes >>> 0;
    this._hashLo = Number(h & 0xffffffffn) >>> 0;
    this._hashHi = Number((h >> 32n) & 0xffffffffn) >>> 0;
  }

  _slabOk() {
    const a = this._i32;
    return (Atomics.load(a, this._magicIdx) >>> 0) === ADSP_MAGIC &&
      (Atomics.load(a, this._initIdx) >>> 0) === ADSP_INIT_READY &&
      (Atomics.load(a, this._hashLoIdx) >>> 0) === this._hashLo &&
      (Atomics.load(a, this._hashHiIdx) >>> 0) === this._hashHi &&
      (Atomics.load(a, this._sizeIdx) >>> 0) === this._slabBytes;
  }

  position() { return this.stopped || !this._slabOk() ? -1 : (Atomics.load(this._i32, this._posIdx) >>> 0); }

  pushBatch(events) {
    if (this.stopped || !this._slabOk()) return ADSP_ERR_SLAB;
    if (!Array.isArray(events)) return ADSP_ERR_ARG;
    const snap = snapshotEvents(events, false);
    const vrc = validateEventBatch(this.manifest, snap, false);
    if (vrc !== ADSP_OK) return vrc;
    const n = snap.length, a = this._i32;
    const prod = Atomics.load(a, this._prodIdx) >>> 0, cons = Atomics.load(a, this._consIdx) >>> 0;
    const used = (prod - cons) >>> 0;
    if (used > this._ringCap || this._ringCap - used < n) return ADSP_ERR_FULL;
    for (let k = 0; k < n; k++) {
      const e = snap[k];
      writeEventRecord(this._dv, this._ringBase + (((prod + k) & this._ringMask) >>> 0) * ADSP_EV_STRIDE,
        e.kind, e.flags, e.target, e.when, e.group, e.value);
    }
    Atomics.store(a, this._prodIdx, (prod + n) | 0);
    return ADSP_OK;
  }

  stop() { this.stopped = true; }
}

// Demand-driven single-grant producer for the unshared MessagePort variant (section 8.3).
export class UnsharedGrantProducer {
  constructor(port, manifest, options = {}) {
    const lim = options.maxQueuedUnits === undefined ? 256 : options.maxQueuedUnits;
    if (!Number.isSafeInteger(lim) || lim < 0)
      throw new RangeError("UnsharedGrantProducer maxQueuedUnits must be a non-negative safe integer");
    this.port = port; this.manifest = manifest; this.maxQueuedUnits = lim; this.groupCap = manifest.group_cap | 0;
    this.hasGrant = false; this.stopped = false; this.queue = []; this._qHead = 0;
    this.droppedUnits = 0; this.sentAnswers = 0; this.grantsReceived = 0;
  }

  enqueueUnit(unitEvents) {
    if (this.stopped) return ADSP_ERR_SLAB;
    if (!Array.isArray(unitEvents) || unitEvents.length < 1 || unitEvents.length > this.groupCap) return ADSP_ERR_ARG;
    const snap = snapshotEvents(unitEvents, true);
    if (classifyEventUnit(this.manifest, snap, 0, true) !== snap.length) return ADSP_ERR_MALFORMED;
    if (this.queue.length - this._qHead >= this.maxQueuedUnits) { this.droppedUnits++; return ADSP_ERR_FULL; }
    this.queue.push(snap);
    this._flush();
    return ADSP_OK;
  }

  onGrant() { if (!this.stopped) { this.grantsReceived++; this.hasGrant = true; this._flush(); } }

  _flush() {
    if (this.stopped || !this.hasGrant || this._qHead >= this.queue.length) return;
    const batch = [];
    for (let lastOff = -1; this._qHead < this.queue.length;) {
      const u = this.queue[this._qHead];
      if (batch.length + u.length > this.groupCap || (batch.length > 0 && u[0].offset < lastOff)) break;
      this.queue[this._qHead++] = undefined;
      lastOff = u[0].offset;
      for (let i = 0; i < u.length; i++) batch.push(u[i]);
    }
    if (this._qHead >= this.queue.length) {
      this.queue.length = 0;
      this._qHead = 0;
    } else if (this._qHead >= 64 && this._qHead * 2 >= this.queue.length) {
      this.queue.copyWithin(0, this._qHead);
      this.queue.length -= this._qHead;
      this._qHead = 0;
    }
    if (batch.length === 0) return;
    this.hasGrant = false;
    this.sentAnswers++;
    this.port.postMessage({ type: "answer", events: batch });
  }

  stop() { this.stopped = true; this.hasGrant = false; this.queue.length = 0; this._qHead = 0; }
}

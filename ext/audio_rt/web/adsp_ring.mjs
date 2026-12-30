// Alien audio_rt web ring and event-batch helpers (design sections 5.5, 5.6, 8.3).
// Shared by main-thread producers (SAB and MessagePort grant modes) and the AudioWorklet processor.

export const ADSP_ABI = 1, ADSP_MAGIC = 0x50534441, ADSP_INIT_READY = 1, ADSP_EV_STRIDE = 24;
export const ADSP_HDR_BYTES = 384, ADSP_OK = 0, ADSP_ERR_SLAB = -1, ADSP_ERR_ARG = -2, ADSP_ERR_FULL = -3;
export const ADSP_ERR_MALFORMED = -4, ADSP_ERR_UNSTABLE = -5, EV_FLAG_SINGLE = 0, EV_FLAG_HEAD = 1;
export const EV_BANK = 3, EV_BANK_COEF = 4, EV_FLAG_MEMBER = 2, EV_PARAM = 1, EV_PARAM_GROUP = 2;
export const MAX_REL_OFFSET = 0x40000000, GEN_MIN = 8388608, GEN_MAX = 16777216;

const isInt = Number.isInteger, isArr = Array.isArray;
const isObj = (v) => v !== null && typeof v === "object";
const intGe = (v, lo) => isInt(v) && v >= lo, isU32 = (v) => isInt(v) && v >= 0 && v <= 0xffffffff;
const evTime = (e, rel) => (rel ? e.offset : e.when);
const keep = (v, type, other) => (typeof v === type ? v : other); // Plain-data fields for freezeBanks.
const spanBad = (a, n, lo, hi, mask) => !isInt(a) || (a & mask) !== 0 || a < lo || a + n > hi;

function checkIoAddrs(addrs, label, sb, sbytes, ioBytes, r0, r1) {
  for (let i = 0; i < addrs.length; i++) {
    const a = addrs[i];
    if (spanBad(a, ioBytes, sb + ADSP_HDR_BYTES, sb + sbytes, 3)) return `${label}[${i}] out of slab bounds`;
    if (r0 < a + ioBytes && a < r1) return `ring overlaps ${label}[${i}]`;
  }
  return "";
}

// Validate canonical header offsets, slab bounds, ring disjointness from I/O, and mailbox bounds (5.6).
export function validateManifestLayoutBounds(manifest, bufByteLen) {
  if (!manifest || manifest.schema !== "adsp-wasm32-bundle-v1") return "invalid manifest schema";
  const ho = manifest.header_offsets;
  if (!ho || ho.magic !== 0 || ho.init !== 4 || ho.hash !== 8 || ho.size !== 16 || ho.prod !== 128 ||
      ho.cons !== 256 || ho.pos !== 260) return "non-canonical header_offsets";
  const { slab_offset: sb, slab_bytes: sbytes, ring_cap: rcap, group_cap: gcap, max_frames: maxFr,
          channels_in: chIn, channels_out: chOut, wasm_offsets: wo } = manifest;
  if (!intGe(sb, 16) || (sb & 7) !== 0 || !intGe(sbytes, ADSP_HDR_BYTES) || sb + sbytes > bufByteLen ||
      !isInt(rcap) || rcap <= 0 || (rcap & (rcap - 1)) !== 0 || !intGe(gcap, 1) || gcap > rcap ||
      !intGe(maxFr, 1) || !intGe(chIn, 0) || !intGe(chOut, 0) || !wo || !isInt(wo.ring) ||
      !isInt(wo.mailbox) || !isArr(wo.io_in) || wo.io_in.length !== chIn || !isArr(wo.io_out) ||
      wo.io_out.length !== chOut) return "invalid manifest geometry fields";
  const r0 = wo.ring, r1 = r0 + rcap * ADSP_EV_STRIDE, slabEnd = sb + sbytes, ioBytes = maxFr * 4;
  if (spanBad(r0, rcap * ADSP_EV_STRIDE, sb + ADSP_HDR_BYTES, slabEnd, 7))
    return "ring offset out of slab bounds or misaligned";
  const ioErr = checkIoAddrs(wo.io_in, "io_in", sb, sbytes, ioBytes, r0, r1) ||
    checkIoAddrs(wo.io_out, "io_out", sb, sbytes, ioBytes, r0, r1);
  if (ioErr) return ioErr;
  return spanBad(wo.mailbox, gcap * ADSP_EV_STRIDE, slabEnd, bufByteLen, 7)
    ? "mailbox out of linear memory bounds or overlaps slab" : "";
}

// Check `count` unit members in shape, target, time, value order, so hostile getters see one protocol.
// Bank coefficients run sequentially from `baseOrCap`; parameter targets must stay below it.
function membersOk(events, start, count, kind, baseOrCap, hTime, rel) {
  const coef = kind === EV_BANK_COEF;
  for (let k = 0; k < count; k++) {
    const m = events[start + k];
    if (!isObj(m) || m.flags !== EV_FLAG_MEMBER || m.kind !== kind || m.group !== 0 ||
        (coef ? m.target !== baseOrCap + k : !isU32(m.target) || m.target >= baseOrCap) ||
        (rel ? m.offset : m.when) !== hTime || typeof m.value !== "number") return false;
  }
  return true;
}

// Private immutable descriptors keyed ONLY by `freezeBanks()` output: the WeakMap key set is the
// brand, so no caller array can be cached and no descriptor ever escapes.
const FROZEN_BANK_IDX = new WeakMap();

// One O(B) descriptor pass, plus a second Map pass for sparse layouts; length is read exactly once.
function buildBankIndex(banks) {
  if (!isArr(banks)) return null;
  const n = banks.length;
  let dense = true;
  for (let i = 0; dense && i < n; i++) { const b = banks[i]; dense = isObj(b) && b.id === i; }
  const map = dense ? null : new Map();
  if (map) for (let i = 0; i < n; i++) {
    const b = banks[i];
    if (isObj(b)) { const id = b.id; if (isU32(id) && !map.has(id)) map.set(id, b); }
  }
  return { banks, n, dense, map };
}
const bankIndexOf = (banks) => FROZEN_BANK_IDX.get(banks) ?? buildBankIndex(banks);

// Copy `banks` into frozen plain-data entries (each field read once) and prime the private index.
export function freezeBanks(banks) {
  const n = isArr(banks) ? banks.length : 0, out = new Array(n);
  for (let i = 0; i < n; i++) {
    const b = banks[i];
    out[i] = !isObj(b) ? null : Object.freeze({ id: keep(b.id, "number", NaN),
      name: keep(b.name, "string", undefined), size: keep(b.size, "number", NaN),
      unit_size: keep(b.unit_size, "number", NaN), partial: keep(b.partial, "boolean", undefined) });
  }
  Object.freeze(out); FROZEN_BANK_IDX.set(out, buildBankIndex(out));
  return out;
}
// Report whether `banks` carries a primed index (true only for `freezeBanks()` output).
export function primeBankIndex(banks) { return FROZEN_BANK_IDX.has(banks); }

function checkBankUnit(events, pos, avail, tgt, gr, hTime, rel, bidx) {
  if (!isU32(tgt) || bidx === null) return -1;
  // Dense layouts re-check the entry id below; sparse ones keep the Map entry from the build pass.
  const bk = bidx.dense ? (tgt < bidx.n ? bidx.banks[tgt] : null) : bidx.map.get(tgt) || null;
  if (!isObj(bk) || (bidx.dense && bk.id !== tgt) || gr < 2 || gr > avail) return -1;
  const partial = bk.partial, bsz = bk.size, bus = bk.unit_size, nmem = gr - 1;
  if (typeof partial !== "boolean" || !intGe(bsz, 1) || !intGe(bus, 1)) return -1;
  if (!partial) return nmem === bsz && membersOk(events, pos + 1, bsz, EV_BANK_COEF, 0, hTime, rel) ? gr : -1;
  if (nmem % bus !== 0) return -1;
  let prevEnd = -1;
  for (let j = 0; j < nmem; j += bus) {
    const first = events[pos + 1 + j];
    if (!isObj(first) || !isU32(first.target)) return -1;
    const base = first.target;
    if (base >= bsz || base <= prevEnd || base % bus !== 0 || base + bus > bsz ||
        !membersOk(events, pos + 1 + j, bus, EV_BANK_COEF, base, hTime, rel)) return -1;
    prevEnd = base + bus - 1;
  }
  return gr;
}

// Classify from the once-resolved head, kind, and time. `bidx` is batch-shared, or undefined for lazy.
function classifyUnitIdx(manifest, events, pos, ev, kind, hTime, relative, avail, bidx) {
  if (!isObj(ev) || !(relative ? isInt(hTime) && hTime >= 0 && hTime < MAX_REL_OFFSET : isU32(hTime)) ||
      typeof ev.value !== "number") return -1;
  const np = manifest.param_count | 0, gb = manifest.group_cap | 0;
  if (ev.flags === EV_FLAG_SINGLE)
    return ev.group === 0 && kind === EV_PARAM && isU32(ev.target) && ev.target < np ? 1 : -1;
  if (ev.flags !== EV_FLAG_HEAD) return -1;
  const gr = ev.group;
  if (!isInt(gr) || gr < 1 || gr > gb || gr > avail) return -1;
  const tgt = ev.target;
  if (!isU32(tgt)) return -1;
  if (kind === EV_PARAM_GROUP)
    return membersOk(events, pos + 1, gr - 1, EV_PARAM, np, hTime, relative) ? gr : -1;
  return kind === EV_BANK ? checkBankUnit(events, pos, avail, tgt, gr, hTime, relative,
    bidx === undefined ? bankIndexOf(manifest.banks) : bidx) : -1;
}

// Validate one unit at `events[pos]`, bounded by `end`; returns its record count or -1.
export function classifyEventUnit(manifest, events, pos, relative = false, end = events.length) {
  const avail = end - pos;
  if (avail <= 0) return -1;
  const ev = events[pos], obj = isObj(ev);
  return classifyUnitIdx(manifest, events, pos, ev, obj ? ev.kind : undefined,
    obj ? evTime(ev, relative) : undefined, relative, avail, undefined);
}

// Validate a batch against the 5.5 grammar in O(B + U): heads resolve once, the bank index builds at
// most once, and classification already bounds every unit by the records that remain.
export function validateEventBatch(manifest, events, relative = false) {
  if (!isArr(events)) return ADSP_ERR_ARG;
  const n = events.length, gb = manifest.group_cap | 0;
  if (n < 1 || n > gb) return ADSP_ERR_ARG;
  let bidx;
  for (let pos = 0, prevOff = -1; pos < n;) {
    const ev = events[pos], obj = isObj(ev);
    const kind = obj ? ev.kind : undefined, hTime = obj ? evTime(ev, relative) : undefined;
    if (bidx === undefined && kind === EV_BANK) bidx = bankIndexOf(manifest.banks);
    const sz = classifyUnitIdx(manifest, events, pos, ev, kind, hTime, relative, n - pos, bidx);
    if (sz <= 0 || (relative && hTime < prevOff)) return ADSP_ERR_MALFORMED;
    prevOff = hTime; pos += sz;
  }
  return ADSP_OK;
}

// Snapshot into flat primitives so getters cannot mutate values between check and write.
export function snapshotEvents(events, relative = false) {
  const n = events.length, out = new Array(n);
  for (let i = 0; i < n; i++) {
    const e = events[i];
    out[i] = !isObj(e) ? null : { kind: e.kind, flags: e.flags, target: e.target,
      when: relative ? 0 : e.when, offset: relative ? e.offset : 0, group: e.group, value: e.value };
  }
  return out;
}

// Encode one 24-byte event record into `dv` at `byteOff` (little-endian).
export function writeEventRecord(dv, byteOff, kind, flags, target, whenU32, group, value) {
  dv.setUint16(byteOff, kind & 0xffff, true); dv.setUint16(byteOff + 2, flags & 0xffff, true);
  dv.setUint32(byteOff + 4, target >>> 0, true); dv.setUint32(byteOff + 8, whenU32 >>> 0, true);
  dv.setUint32(byteOff + 12, group >>> 0, true); dv.setFloat64(byteOff + 16, value, true);
}

// Shared-memory SPSC producer for the COOP/COEP `SharedArrayBuffer` worklet variant (8.3). Layout
// validation pins the header words, so _hdr needs no index table: magic/init/hash/size are words
// 0..4 and prod/cons/pos are 32/64/65. Its one BigInt runs here; ring operations use plain numbers.
export class SharedRingProducer {
  constructor(sab, manifest) {
    if (typeof SharedArrayBuffer === "undefined" || !(sab instanceof SharedArrayBuffer))
      throw new TypeError("SharedRingProducer requires a SharedArrayBuffer");
    const err = validateManifestLayoutBounds(manifest, sab.byteLength);
    if (err) throw new RangeError(`SharedRingProducer manifest invalid: ${err}`);
    this.manifest = manifest; this.stopped = false;
    const sb = manifest.slab_offset >>> 0, h = BigInt(manifest.layout_hash);
    this._i32 = new Int32Array(sab); this._dv = new DataView(sab); this._hdr = sb >>> 2;
    this._ringBase = manifest.wasm_offsets.ring >>> 0; this._ringCap = manifest.ring_cap >>> 0;
    this._ringMask = (this._ringCap - 1) >>> 0; this._slabBytes = manifest.slab_bytes | 0;
    this._hashLo = Number(h & 0xffffffffn) | 0; this._hashHi = Number((h >> 32n) & 0xffffffffn) | 0;
  }
  _slabOk() {
    const a = this._i32, h = this._hdr;
    return Atomics.load(a, h) === ADSP_MAGIC && Atomics.load(a, h + 1) === ADSP_INIT_READY &&
      Atomics.load(a, h + 2) === this._hashLo && Atomics.load(a, h + 3) === this._hashHi &&
      Atomics.load(a, h + 4) === this._slabBytes;
  }
  position() { return this.stopped || !this._slabOk() ? -1 : Atomics.load(this._i32, this._hdr + 65) >>> 0; }
  pushBatch(events) {
    if (this.stopped || !this._slabOk()) return ADSP_ERR_SLAB;
    if (!isArr(events)) return ADSP_ERR_ARG;
    const snap = snapshotEvents(events, false), vrc = validateEventBatch(this.manifest, snap, false);
    if (vrc !== ADSP_OK) return vrc;
    const n = snap.length, a = this._i32, h = this._hdr;
    const prod = Atomics.load(a, h + 32) >>> 0, used = (prod - Atomics.load(a, h + 64)) >>> 0;
    if (used > this._ringCap || this._ringCap - used < n) return ADSP_ERR_FULL;
    for (let k = 0; k < n; k++) {
      const e = snap[k];
      writeEventRecord(this._dv, this._ringBase + (((prod + k) & this._ringMask) >>> 0) * ADSP_EV_STRIDE,
        e.kind, e.flags, e.target, e.when, e.group, e.value);
    }
    Atomics.store(a, h + 32, (prod + n) | 0); // Publish last.
    return ADSP_OK;
  }
  stop() { this.stopped = true; }
}

// Demand-driven single-grant producer for the unshared MessagePort variant (8.3).
export class UnsharedGrantProducer {
  constructor(port, manifest, options = {}) {
    const lim = options.maxQueuedUnits === undefined ? 256 : options.maxQueuedUnits;
    if (!Number.isSafeInteger(lim) || lim < 0)
      throw new RangeError("UnsharedGrantProducer maxQueuedUnits must be a non-negative safe integer");
    this.port = port; this.manifest = manifest; this.maxQueuedUnits = lim;
    this.groupCap = manifest.group_cap | 0; this.hasGrant = false; this.stopped = false;
    this.queue = []; this._qHead = 0; this.droppedUnits = 0; this.sentAnswers = 0; this.grantsReceived = 0;
  }
  enqueueUnit(unitEvents) {
    if (this.stopped) return ADSP_ERR_SLAB;
    if (!isArr(unitEvents) || unitEvents.length < 1 || unitEvents.length > this.groupCap) return ADSP_ERR_ARG;
    const snap = snapshotEvents(unitEvents, true);
    if (classifyEventUnit(this.manifest, snap, 0, true) !== snap.length) return ADSP_ERR_MALFORMED;
    if (this.queue.length - this._qHead >= this.maxQueuedUnits) { this.droppedUnits++; return ADSP_ERR_FULL; }
    this.queue.push(snap); this._flush();
    return ADSP_OK;
  }
  onGrant() { if (!this.stopped) { this.grantsReceived++; this.hasGrant = true; this._flush(); } }
  _flush() {
    if (this.stopped || !this.hasGrant || this._qHead >= this.queue.length) return;
    const batch = [];
    for (let lastOff = -1; this._qHead < this.queue.length;) {
      const u = this.queue[this._qHead];
      if (batch.length + u.length > this.groupCap || (batch.length > 0 && u[0].offset < lastOff)) break;
      this.queue[this._qHead++] = undefined; lastOff = u[0].offset;
      for (let i = 0; i < u.length; i++) batch.push(u[i]);
    }
    // The entry guard keeps _qHead <= length, so one compaction covers both.
    if (this._qHead >= this.queue.length || (this._qHead >= 64 && this._qHead * 2 >= this.queue.length)) {
      if (this._qHead > 0 && this._qHead < this.queue.length) this.queue.copyWithin(0, this._qHead);
      this.queue.length -= this._qHead; this._qHead = 0;
    }
    if (batch.length === 0) return;
    this.hasGrant = false; this.sentAnswers++;
    this.port.postMessage({ type: "answer", events: batch });
  }
  stop() { this.stopped = true; this.hasGrant = false; this.queue.length = 0; this._qHead = 0; }
}

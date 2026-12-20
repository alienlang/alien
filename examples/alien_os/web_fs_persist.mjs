// examples/alien_os/web_fs_persist.mjs -- AlienFS T3-Wasm Host Persistence Bridge
//
// Browser OPFS A/B (`OpfsPersistBackend`), IndexedDB strict-durability (`IdbPersistBackend`),
// in-memory (`MemoryPersistBackend`), Castagnoli CRC-32C, Section 3.1 safe-u52 guard, and
// zero-import Wasm32 `AlienFsWasmHost` wrapper.

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1 (Section 3.1)

const OPFS_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4f, 0x50, 0x46, 0x53, 0x31]); // "AOSOPFS1"
const META_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4d, 0x45, 0x54, 0x41, 0x31]); // "AOSMETA1"
const OPFS_HDR_LEN = 28;
const OPFS_OVERHEAD = 32; // 28B header + 4B CRC-32C trailer
const MAX_OPFS_SLOT_BYTES = 16777216 + OPFS_OVERHEAD; // 16 MiB + 32B
const META_FRAME_LEN = 53;
const AOSB_SLOT_STRIDE = 112;
const AOSB_BLOCK = 4096;
const OPFS_NAME_RE = /^[A-Za-z0-9._-]+$/;
const UUID_HEX_RE = /^[0-9a-f]{32}$/;

const CRC32C_TABLE = (() => {
  const tbl = new Uint32Array(256);
  for (let i = 0; i < 256; i += 1) {
    let c = i;
    for (let k = 0; k < 8; k += 1) c = (c & 1) !== 0 ? (0x82f63b78 ^ (c >>> 1)) >>> 0 : c >>> 1;
    tbl[i] = c >>> 0;
  }
  return tbl;
})();

export function crc32c(bytes, offset = 0, len = bytes.byteLength - offset) {
  let c = 0xffffffff;
  const end = offset + len;
  for (let i = offset; i < end; i += 1) c = CRC32C_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

export function assertSafeU52(x, name = "value") {
  if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) {
    throw new RangeError(`ERR_ARG: ${name} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  }
  return x;
}

const optU52 = (x, name, def) => assertSafeU52(x === undefined ? def : x, name);
const optStr = (x, name, def) => {
  if (x === undefined) return def;
  if (typeof x !== "string") throw new TypeError(`ERR_ARG: ${name} must be a string, got ${typeof x}`);
  return x;
};
const optBool = (x, name, def) => {
  if (x === undefined) return def;
  if (typeof x !== "boolean") throw new TypeError(`ERR_ARG: ${name} must be a boolean, got ${typeof x}`);
  return x;
};
const optStrArr = (x, name) => {
  if (x === undefined) return [];
  if (!Array.isArray(x) || !x.every((el) => typeof el === "string")) {
    throw new TypeError(`ERR_ARG: ${name} must be an array of strings`);
  }
  return x;
};

const emptyMeta = () => ({ storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false });
const isNotFound = (err) => Boolean(err && (err.name === "NotFoundError" || err.code === "ENOENT"));
const hasMagic = (raw, magic) => {
  for (let i = 0; i < magic.length; i += 1) if (raw[i] !== magic[i]) return false;
  return true;
};

function encodeOpfsSlotFrame(payload, gen, bootId) {
  if (payload.byteLength > 0xffffffff) throw new RangeError("ERR_ARG: OPFS payload exceeds 32-bit length field");
  const frame = new Uint8Array(OPFS_OVERHEAD + payload.byteLength);
  frame.set(OPFS_MAGIC, 0);
  const dv = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
  dv.setBigUint64(8, BigInt(gen), true);
  dv.setBigUint64(16, BigInt(bootId), true);
  dv.setUint32(24, payload.byteLength, true);
  frame.set(payload, OPFS_HDR_LEN);
  dv.setUint32(OPFS_HDR_LEN + payload.byteLength, crc32c(frame, 0, OPFS_HDR_LEN + payload.byteLength), true);
  return frame;
}

function decodeOpfsSlotFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength < OPFS_OVERHEAD || !hasMagic(raw, OPFS_MAGIC)) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  const genBig = dv.getBigUint64(8, true);
  const bootBig = dv.getBigUint64(16, true);
  const payloadLen = dv.getUint32(24, true);
  if (raw.byteLength !== OPFS_OVERHEAD + payloadLen) return null;
  if (genBig < 1n || genBig > BigInt(ACC_MAX_ID) || bootBig > BigInt(ACC_MAX_ID)) return null;
  if (crc32c(raw, 0, OPFS_HDR_LEN + payloadLen) !== dv.getUint32(OPFS_HDR_LEN + payloadLen, true)) return null;
  return { gen: Number(genBig), bootId: Number(bootBig), bytes: raw.slice(OPFS_HDR_LEN, OPFS_HDR_LEN + payloadLen) };
}

function uuidHexToBytes16(hex) {
  const out = new Uint8Array(16);
  if (!hex) return out;
  if (typeof hex !== "string" || !UUID_HEX_RE.test(hex)) {
    throw new RangeError("ERR_ARG: storeUuid must be empty or 32 lowercase hex chars");
  }
  for (let i = 0; i < 16; i += 1) out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  return out;
}

function bytes16ToUuidHex(u8) {
  let allZero = true;
  let s = "";
  for (let i = 0; i < 16; i += 1) {
    if (u8[i] !== 0) allZero = false;
    s += u8[i].toString(16).padStart(2, "0");
  }
  return allZero ? "" : s;
}

function extractEmbeddedStoreUuid(imgBytes) {
  if (!(imgBytes instanceof Uint8Array) || imgBytes.byteLength < 100) return "";
  const seen = new Set();
  for (const base of [0, AOSB_BLOCK]) {
    for (let off = base; off + 100 <= Math.min(base + AOSB_BLOCK, imgBytes.byteLength); off += AOSB_SLOT_STRIDE) {
      if (imgBytes[off] !== 0x41 || imgBytes[off + 1] !== 0x4f || imgBytes[off + 2] !== 0x53 || imgBytes[off + 3] !== 0x42) continue;
      const dv = new DataView(imgBytes.buffer, imgBytes.byteOffset + off, 100);
      if (dv.getUint32(96, true) === crc32c(imgBytes, off, 96)) seen.add(bytes16ToUuidHex(imgBytes.subarray(off + 72, off + 88)));
    }
  }
  return seen.size > 1 ? "conflict" : seen.size === 1 ? [...seen][0] : "";
}

function encodeOpfsMetaFrame({ metaGen, bootId, writeGen, intentActive, quarantined, storeUuid }) {
  assertSafeU52(metaGen, "metaGen");
  assertSafeU52(bootId, "bootId");
  assertSafeU52(writeGen, "writeGen");
  const frame = new Uint8Array(META_FRAME_LEN);
  frame.set(META_MAGIC, 0);
  const dv = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
  dv.setBigUint64(8, BigInt(metaGen), true);
  dv.setBigUint64(16, BigInt(bootId), true);
  dv.setBigUint64(24, BigInt(writeGen), true);
  frame[32] = (intentActive ? 1 : 0) | (quarantined ? 2 : 0);
  frame.set(uuidHexToBytes16(storeUuid || ""), 33);
  dv.setUint32(49, crc32c(frame, 0, 49), true);
  return frame;
}

function decodeOpfsMetaFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength !== META_FRAME_LEN || !hasMagic(raw, META_MAGIC)) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  if (dv.getUint32(49, true) !== crc32c(raw, 0, 49)) return null;
  const metaGen = dv.getBigUint64(8, true);
  const bootId = dv.getBigUint64(16, true);
  const writeGen = dv.getBigUint64(24, true);
  const flags = raw[32];
  if (metaGen < 1n || metaGen > BigInt(ACC_MAX_ID) || bootId > BigInt(ACC_MAX_ID) || writeGen > BigInt(ACC_MAX_ID) || (flags & ~3) !== 0) {
    return null;
  }
  return {
    metaGen: Number(metaGen),
    bootId: Number(bootId),
    writeGen: Number(writeGen),
    intentActive: (flags & 1) !== 0,
    quarantined: (flags & 2) !== 0,
    storeUuid: bytes16ToUuidHex(raw.subarray(33, 49)),
  };
}

function validateDesktopWriteOpts(opts, requireClearIntent = false) {
  if (!opts || typeof opts !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
  const expectedWriteGen = assertSafeU52(opts.expectedWriteGen ?? 0, "expectedWriteGen");
  const storeUuid = optStr(opts.storeUuid, "storeUuid", "");
  if (storeUuid && !UUID_HEX_RE.test(storeUuid)) throw new RangeError("ERR_ARG: storeUuid must be 32 lowercase hex chars");
  return {
    expectedWriteGen,
    storeUuid,
    quarantined: optBool(opts.quarantined, "quarantined", false),
    clearIntent: requireClearIntent ? optBool(opts.clearIntent, "clearIntent", true) : false,
  };
}

function checkPreCommit(shouldCommit) {
  if (typeof shouldCommit === "function" && shouldCommit() !== true) {
    throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
  }
}

export class OpfsPersistBackend {
  constructor(fileName = "alienfs-store.img", storageOrOpts = null, maybeOpts = null) {
    if (typeof fileName !== "string" || fileName.length === 0 || fileName.length > 200 ||
        fileName === "." || fileName === ".." || !OPFS_NAME_RE.test(fileName)) {
      throw new RangeError("ERR_ARG: OpfsPersistBackend fileName must match /^[A-Za-z0-9._-]+$/ and not be '.' or '..'");
    }
    let storage = storageOrOpts;
    let opts = maybeOpts || {};
    if (storageOrOpts && typeof storageOrOpts === "object" && typeof storageOrOpts.getDirectory !== "function" &&
        ("desktopMeta" in storageOrOpts || "storage" in storageOrOpts)) {
      opts = storageOrOpts;
      storage = opts.storage || null;
    }
    this.fileName = fileName;
    this.storage = storage || (typeof navigator !== "undefined" ? navigator.storage : null);
    this.desktopMeta = Boolean(opts.desktopMeta);
    this.saveCount = 0;
    this.flushCount = 0;
    this.persistedGranted = null;
    this._activeSlot = null;
    this._activeGen = 0;
    this._activeMetaSlot = null;
    this._activeMetaGen = 0;
    this._heldHandles = new Map();
    this._cachedMeta = emptyMeta();
  }

  pinActiveSlot(slot, gen) {
    if (slot !== "a" && slot !== "b") throw new RangeError("ERR_ARG: slot must be 'a' or 'b'");
    this._activeSlot = slot;
    this._activeGen = assertSafeU52(gen, "opfsGen");
  }

  getState() { return { ...this._cachedMeta, activeSlot: this._activeSlot, activeGen: this._activeGen }; }

  async close() {
    const errs = [];
    for (const [k, h] of this._heldHandles.entries()) {
      this._heldHandles.delete(k);
      try { await h.close(); } catch (e) { errs.push(e); }
    }
    if (errs.length > 0) throw errs[0];
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
  }

  durabilityNote() {
    return "OPFS crash-atomic A/B SyncAccessHandle.flush() writes only the inactive slot with CRC-32C " +
      "and flushes once; eviction resistance requires navigator.storage.persist() grant from the browser.";
  }

  async requestPersistentStorage() {
    if (!this.storage || typeof this.storage.persist !== "function") return (this.persistedGranted = false);
    return (this.persistedGranted = Boolean(await this.storage.persist()));
  }

  _slotFileName(slot) { return `${this.fileName}.${slot}`; }
  _metaFileName(slot) { return `${this.fileName}.meta.${slot}`; }

  async _openSyncHandle(slotName, create) {
    if (this.desktopMeta && this._heldHandles.has(slotName)) {
      return { handle: this._heldHandles.get(slotName), held: true };
    }
    if (!this.storage || typeof this.storage.getDirectory !== "function") {
      throw new Error("ERR_NOSYS: navigator.storage.getDirectory() unavailable");
    }
    const rootDir = await this.storage.getDirectory();
    let fh;
    try { fh = await rootDir.getFileHandle(slotName, { create }); }
    catch (err) { if (!create && isNotFound(err)) return null; throw err; }
    if (!fh) return null;
    if (typeof fh.createSyncAccessHandle !== "function") {
      throw new Error("ERR_NOSYS: FileSystemFileHandle.createSyncAccessHandle() requires a Worker");
    }
    let handle;
    try { handle = await fh.createSyncAccessHandle(); }
    catch (err) {
      if (err && (err.name === "NoModificationAllowedError" || String(err.message).includes("ERR_BUSY"))) {
        throw new Error(`ERR_BUSY: OPFS SyncAccessHandle locked for ${slotName}`);
      }
      throw err;
    }
    if (this.desktopMeta) {
      this._heldHandles.set(slotName, handle);
      return { handle, held: true };
    }
    return { handle, held: false };
  }

  async _withHandle(slotName, create, fn) {
    const opened = await this._openSyncHandle(slotName, create);
    if (!opened) {
      if (create) throw new Error(`ERR_IO: OPFS create handle failed for ${slotName}`);
      return null;
    }
    let primaryErr = null;
    try { return await fn(opened.handle); }
    catch (err) { primaryErr = err; throw err; }
    finally {
      if (!opened.held) {
        try { await opened.handle.close(); } catch (closeErr) { if (!primaryErr) throw closeErr; }
      }
    }
  }

  async _readSlotRaw(slotName, maxBytes) {
    const res = await this._withHandle(slotName, false, async (handle) => {
      const sz = await handle.getSize();
      if (sz > maxBytes) return { exists: true, oversized: true, sz, buf: null };
      if (sz === 0) return { exists: true, buf: new Uint8Array(0) };
      const buf = new Uint8Array(sz);
      const got = await handle.read(buf, { at: 0 });
      if (got !== sz) throw new Error(`ERR_IO: OPFS short read on ${slotName} (${got} != ${sz})`);
      return { exists: true, buf };
    });
    return res || { exists: false, buf: null };
  }

  async _writeRawFile(slotName, frame, shouldCommit = null) {
    await this._withHandle(slotName, true, async (handle) => {
      checkPreCommit(shouldCommit);
      if (typeof handle.truncate === "function") await handle.truncate(frame.byteLength);
      checkPreCommit(shouldCommit);
      const written = await handle.write(frame, { at: 0 });
      if (written !== frame.byteLength) throw new Error(`ERR_IO: OPFS short write (${written} != ${frame.byteLength})`);
      await handle.flush();
    });
  }

  async _readSlot(slot) {
    const res = await this._readSlotRaw(this._slotFileName(slot), MAX_OPFS_SLOT_BYTES);
    if (res.exists && res.oversized) throw new Error(`ERR_SIZE: OPFS slot ${slot} exceeds ${MAX_OPFS_SLOT_BYTES} B`);
    if (!res.exists || !res.buf || res.buf.byteLength === 0) return null;
    const parsed = decodeOpfsSlotFrame(res.buf);
    return parsed ? { slot, ...parsed } : null;
  }

  async _scanMetaSlots() {
    const valid = [];
    let anyExists = false;
    for (const slot of ["a", "b"]) {
      const r = await this._readSlotRaw(this._metaFileName(slot), META_FRAME_LEN);
      if (!r.exists) continue;
      anyExists = true;
      if (r.oversized || !r.buf) continue;
      const parsed = decodeOpfsMetaFrame(r.buf);
      if (parsed) valid.push({ slot, ...parsed });
    }
    valid.sort((x, y) => y.metaGen - x.metaGen);
    const uuids = new Set(valid.map((v) => v.storeUuid).filter(Boolean));
    const eqDiff = valid.length === 2 && valid[0].metaGen === valid[1].metaGen && (
      valid[0].writeGen !== valid[1].writeGen || valid[0].storeUuid !== valid[1].storeUuid ||
      valid[0].bootId !== valid[1].bootId || Boolean(valid[0].intentActive) !== Boolean(valid[1].intentActive) ||
      Boolean(valid[0].quarantined) !== Boolean(valid[1].quarantined));
    return { best: valid[0] || null, anyExists, conflict: uuids.size > 1 || eqDiff, maxBootId: Math.max(0, ...valid.map((v) => v.bootId)) };
  }

  async _writeMetaSlot(metaObj, writeBoth = false, shouldCommit = null) {
    const inactive = this._activeMetaSlot === "a" ? "b" : "a";
    const slots = writeBoth ? [inactive, inactive === "a" ? "b" : "a"] : [inactive];
    for (const targetSlot of slots) {
      const nextMetaGen = assertSafeU52(this._activeMetaGen + 1, "metaGen");
      await this._writeRawFile(this._metaFileName(targetSlot), encodeOpfsMetaFrame({ ...metaObj, metaGen: nextMetaGen }), shouldCommit);
      this._activeMetaSlot = targetSlot;
      this._activeMetaGen = nextMetaGen;
      this.flushCount += 1;
    }
    this._cachedMeta = {
      storeUuid: metaObj.storeUuid || "",
      writeGen: metaObj.writeGen,
      highestBootId: Math.max(this._cachedMeta.highestBootId, metaObj.bootId),
      intentActive: Boolean(metaObj.intentActive),
      quarantined: Boolean(metaObj.quarantined),
    };
  }

  async _assertMetaCas(expectedWriteGen, storeUuid) {
    const scanned = await this._scanMetaSlots();
    if (scanned.conflict) throw new Error("ERR_CORRUPT: conflicting OPFS metadata sidecars");
    if (scanned.anyExists && !scanned.best) {
      throw new Error("ERR_CORRUPT: OPFS metadata sidecars exist but none is valid (never treated as generation 0)");
    }
    const curGen = scanned.best ? scanned.best.writeGen : 0;
    const curUuid = scanned.best ? scanned.best.storeUuid : "";
    if (curGen !== expectedWriteGen) throw new Error(`ERR_CAS: OPFS writeGen mismatch (expected ${expectedWriteGen}, found ${curGen})`);
    if (curUuid && curUuid !== storeUuid) throw new Error("ERR_CAS: OPFS storeUuid mismatch (initialized store requires exact storeUuid)");
    if (scanned.best) { this._activeMetaSlot = scanned.best.slot; this._activeMetaGen = scanned.best.metaGen; }
    return scanned.best;
  }

  async _metaTransition(op, { expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }, intentActive, forceQuarantined, writeBoth = false) {
    this._requireDesktopMeta(op);
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
    if (!intentActive) checkPreCommit(shouldCommit);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({
      bootId: Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId),
      writeGen: nextWg,
      intentActive,
      quarantined: forceQuarantined || Boolean(prev && prev.quarantined),
      storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    }, writeBoth, intentActive ? null : shouldCommit);
    return { writeGen: nextWg };
  }

  beginWriteIntent(opts) { return this._metaTransition("beginWriteIntent", opts, true, false, false); }
  clearWriteIntent(opts) { return this._metaTransition("clearWriteIntent", opts, false, false, false); }
  markQuarantined(opts) { return this._metaTransition("markQuarantined", opts, true, true, true); }

  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    try {
      const candidates = [];
      let anyImgExists = false;
      for (const slot of ["a", "b"]) {
        const r = await this._readSlotRaw(this._slotFileName(slot), MAX_OPFS_SLOT_BYTES);
        if (!r.exists) continue;
        anyImgExists = true;
        if (r.oversized) return { status: "corrupt", detail: `OPFS slot ${slot} exceeds MAX_OPFS_SLOT_BYTES` };
        if (!r.buf || r.buf.byteLength === 0) continue;
        const parsed = decodeOpfsSlotFrame(r.buf);
        if (parsed) {
          const embUuid = extractEmbeddedStoreUuid(parsed.bytes);
          if (embUuid === "conflict") return { status: "corrupt", detail: `OPFS slot ${slot} has conflicting AOSB store_uuid` };
          candidates.push({ slot, gen: parsed.gen, bootId: parsed.bootId, bytes: parsed.bytes, storeUuid: embUuid });
        }
      }
      const metaScan = await this._scanMetaSlots();
      if (!anyImgExists && !metaScan.anyExists) return { status: "absent" };
      if (candidates.length === 0) return { status: "corrupt", detail: "OPFS slot files exist but none passed CRC-32C" };
      if (metaScan.anyExists && !metaScan.best) return { status: "corrupt", detail: "OPFS metadata sidecar files exist but none passed CRC-32C" };
      if (metaScan.conflict) return { status: "corrupt", detail: "OPFS metadata sidecars disagree at equal generation or on storeUuid" };
      if (candidates.length === 2 && candidates[0].gen === candidates[1].gen) return { status: "corrupt", detail: "OPFS slots carry equal generation" };
      candidates.sort((x, y) => y.gen - x.gen);
      const uuids = new Set(candidates.map((c) => c.storeUuid).filter(Boolean));
      if (uuids.size > 1) return { status: "corrupt", detail: "conflicting embedded store_uuid across OPFS slots" };
      const embUuid = uuids.size === 1 ? [...uuids][0] : "";
      const metaUuid = metaScan.best ? metaScan.best.storeUuid : "";
      if (metaUuid && embUuid && metaUuid !== embUuid) return { status: "corrupt", detail: "OPFS metadata storeUuid disagrees with embedded superblock" };
      this._activeSlot = candidates[0].slot;
      this._activeGen = candidates[0].gen;
      if (metaScan.best) { this._activeMetaSlot = metaScan.best.slot; this._activeMetaGen = metaScan.best.metaGen; }
      const meta = {
        storeUuid: metaUuid || embUuid,
        writeGen: metaScan.best ? metaScan.best.writeGen : 0,
        highestBootId: Math.max(0, ...candidates.map((c) => c.bootId), metaScan.maxBootId),
        intentActive: metaScan.best ? metaScan.best.intentActive : false,
        quarantined: metaScan.best ? metaScan.best.quarantined : false,
      };
      this._cachedMeta = { ...meta };
      return { status: "ok", candidates, meta };
    } catch (err) {
      const msg = String(err && err.message ? err.message : err);
      if (msg.includes("ERR_BUSY") || msg.includes("ERR_NOSYS")) throw err;
      return { status: "io_error", detail: msg };
    }
  }

  async deleteStore() {
    this._requireDesktopMeta("deleteStore");
    await this.close();
    if (!this.storage || typeof this.storage.getDirectory !== "function") return;
    const rootDir = await this.storage.getDirectory();
    if (typeof rootDir.removeEntry !== "function") throw new Error("ERR_NOSYS: removeEntry unavailable");
    const failed = [];
    for (const name of [this._slotFileName("a"), this._slotFileName("b"), this._metaFileName("a"), this._metaFileName("b")]) {
      try { await rootDir.removeEntry(name); } catch (err) { if (!isNotFound(err)) failed.push(name); }
    }
    if (failed.length > 0) throw new Error(`ERR_IO: partial OPFS store deletion (${failed.join(", ")})`);
    this._activeSlot = null;
    this._activeGen = 0;
    this._activeMetaSlot = null;
    this._activeMetaGen = 0;
    this._cachedMeta = emptyMeta();
  }

  async _scanSlots() {
    let best = null;
    let ioErr = null;
    for (const slot of ["a", "b"]) {
      try {
        const rec = await this._readSlot(slot);
        if (rec && (!best || rec.gen > best.gen)) best = rec;
      } catch (err) {
        if (String(err && err.message).includes("ERR_NOSYS")) throw err;
        if (!ioErr) ioErr = err;
      }
    }
    if (best) { this._activeSlot = best.slot; this._activeGen = best.gen; return best; }
    if (ioErr) throw ioErr;
    return null;
  }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) throw new TypeError("ERR_ARG: OpfsPersistBackend.save expects Uint8Array");
    assertSafeU52(bootId, "bootId");
    if (bytes.byteLength + OPFS_OVERHEAD > MAX_OPFS_SLOT_BYTES) {
      throw new RangeError(`ERR_SIZE: image exceeds ${MAX_OPFS_SLOT_BYTES - OPFS_OVERHEAD} B OPFS slot limit`);
    }
    let metaPlan = null;
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      metaPlan = { v, prev: await this._assertMetaCas(v.expectedWriteGen, v.storeUuid) };
    } else if (this._activeSlot === null) {
      try { await this._scanSlots(); } catch (err) { if (String(err && err.message).includes("ERR_NOSYS")) throw err; }
    }
    const nextGen = assertSafeU52(this._activeGen + 1, "opfsGen");
    const targetSlot = this._activeSlot === "a" ? "b" : "a";
    await this._writeRawFile(this._slotFileName(targetSlot), encodeOpfsSlotFrame(bytes, nextGen, bootId));
    this._activeSlot = targetSlot;
    this._activeGen = nextGen;
    this.saveCount += 1;
    this.flushCount += 1;
    if (!metaPlan) return;
    const { v, prev } = metaPlan;
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({
      bootId: Math.max(bootId, prev ? prev.bootId : 0),
      writeGen: nextWg,
      intentActive: !v.clearIntent,
      quarantined: v.quarantined,
      storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    });
    return { writeGen: nextWg, slot: targetSlot, gen: nextGen };
  }

  async flush() {
    if (!this._activeSlot) return;
    await this._withHandle(this._slotFileName(this._activeSlot), false, async (handle) => {
      await handle.flush();
      this.flushCount += 1;
    });
  }

  async load() {
    const best = await this._scanSlots();
    return best ? { bytes: best.bytes, bootId: best.bootId } : null;
  }
}

export class IdbPersistBackend {
  constructor(opts = {}) {
    this.dbName = opts.dbName || "alienfs-persist";
    this.storeName = opts.storeName || "images";
    this.key = opts.key || "primary";
    this.idb = opts.indexedDB || (typeof indexedDB !== "undefined" ? indexedDB : null);
    this.desktopMeta = Boolean(opts.desktopMeta);
    this.saveCount = 0;
    this.flushCount = 0;
    this._cachedMeta = emptyMeta();
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
  }

  getState() { return { ...this._cachedMeta }; }
  async close() {}

  async _openDb() {
    if (!this.idb || typeof this.idb.open !== "function") throw new Error("ERR_NOSYS: indexedDB.open() unavailable");
    return await new Promise((resolve, reject) => {
      const req = this.idb.open(this.dbName, 1);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains(this.storeName)) db.createObjectStore(this.storeName);
      };
      req.onblocked = () => reject(new Error("ERR_BUSY: indexedDB open blocked by another connection"));
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error || new Error("ERR_IO: indexedDB open failed"));
    });
  }

  async _withDb(fn) {
    const db = await this._openDb();
    let primaryErr = null;
    try { return await fn(db); }
    catch (err) { primaryErr = err; throw err; }
    finally {
      try { if (typeof db.close === "function") db.close(); }
      catch (closeErr) { if (!primaryErr) throw closeErr; }
    }
  }

  _runTx(db, mode, txOpts, label, body) {
    return new Promise((resolve, reject) => {
      const tx = txOpts ? db.transaction([this.storeName], mode, txOpts) : db.transaction([this.storeName], mode);
      let settled = false;
      const done = (fn, arg) => { if (!settled) { settled = true; fn(arg); } };
      if (mode === "readwrite") tx.oncomplete = () => done(resolve);
      tx.onerror = () => done(reject, tx.error || new Error(`ERR_IO: IDB ${label} tx error`));
      tx.onabort = () => done(reject, tx.error || new Error(`ERR_IO: IDB ${label} tx aborted`));
      body(tx.objectStore(this.storeName), tx, done, resolve, reject);
    });
  }

  async _casMutate(expectedWriteGen, storeUuid, buildNext) {
    let nextRec = null;
    await this._withDb((db) => this._runTx(db, "readwrite", { durability: "strict" }, "strict", (store, tx, done, _res, reject) => {
      const getReq = store.get(this.key);
      getReq.onerror = () => done(reject, getReq.error || new Error("ERR_IO: IDB get failed"));
      getReq.onsuccess = () => {
        const cur = getReq.result || null;
        const fail = (msg) => { try { tx.abort(); } catch (_) {} return done(reject, new Error(msg)); };
        if (cur && cur.writeGen !== undefined && !Number.isSafeInteger(cur.writeGen)) {
          return fail("ERR_CORRUPT: IDB record carries an invalid writeGen (never treated as generation 0)");
        }
        const curWg = cur && typeof cur.writeGen === "number" ? cur.writeGen : 0;
        const curUuid = cur && typeof cur.storeUuid === "string" ? cur.storeUuid : "";
        if (curWg !== expectedWriteGen) return fail(`ERR_CAS: IDB writeGen mismatch (expected ${expectedWriteGen}, found ${curWg})`);
        if (curUuid && curUuid !== storeUuid) return fail("ERR_CAS: IDB storeUuid mismatch (initialized store requires exact storeUuid)");
        if (!Number.isSafeInteger(curWg) || curWg < 0 || curWg + 1 > ACC_MAX_ID) return fail("ERR_LIMIT: IDB writeGen out of range");
        try { nextRec = buildNext(cur, curWg + 1, curUuid); }
        catch (err) { try { tx.abort(); } catch (_) {} return done(reject, err); }
        const putReq = store.put(nextRec, this.key);
        if (putReq && typeof putReq === "object") putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
      };
    }));
    this.saveCount += 1;
    this.flushCount += 1;
    this._cachedMeta = {
      storeUuid: nextRec.storeUuid || "",
      writeGen: nextRec.writeGen,
      highestBootId: Math.max(this._cachedMeta.highestBootId, nextRec.bootId || 0),
      intentActive: Boolean(nextRec.intentActive),
      quarantined: Boolean(nextRec.quarantined),
    };
    return { writeGen: nextRec.writeGen };
  }

  _metaTransition(op, { expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }, intentActive, forceQuarantined) {
    this._requireDesktopMeta(op);
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    return this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => {
      if (!intentActive) checkPreCommit(shouldCommit);
      return {
        image: cur && cur.image ? cur.image : new Uint8Array(0),
        bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0),
        storeUuid: v.storeUuid || curUuid,
        writeGen: nextWg,
        quarantined: forceQuarantined || Boolean(cur && cur.quarantined),
        intentActive,
      };
    });
  }

  beginWriteIntent(opts) { return this._metaTransition("beginWriteIntent", opts, true, false); }
  clearWriteIntent(opts) { return this._metaTransition("clearWriteIntent", opts, false, false); }
  markQuarantined(opts) { return this._metaTransition("markQuarantined", opts, true, true); }

  async deleteStore() {
    this._requireDesktopMeta("deleteStore");
    await this._withDb((db) => this._runTx(db, "readwrite", { durability: "strict" }, "delete", (store) => store.delete(this.key)));
    this._cachedMeta = emptyMeta();
  }

  _readRaw(db) {
    return this._runTx(db, "readonly", null, "readonly", (store, _tx, done, resolve, reject) => {
      const req = store.get(this.key);
      req.onsuccess = () => done(resolve, req.result || null);
      req.onerror = () => done(reject, req.error || new Error("ERR_IO: IDB read failed"));
    });
  }

  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    try {
      return await this._withDb(async (db) => {
        const val = await this._readRaw(db);
        if (!val) return { status: "absent" };
        const rawImg = val instanceof Uint8Array || val instanceof ArrayBuffer ? val : val.image;
        const bytes = rawImg instanceof Uint8Array ? rawImg.slice() : rawImg instanceof ArrayBuffer ? new Uint8Array(rawImg).slice() : null;
        if (!bytes || bytes.byteLength === 0) return { status: "corrupt", detail: "IDB record has empty or invalid image" };
        const bid = val.bootId === undefined ? 0 : assertSafeU52(val.bootId, "bootId");
        const wg = val.writeGen === undefined ? 0 : assertSafeU52(val.writeGen, "writeGen");
        const embUuid = extractEmbeddedStoreUuid(bytes);
        if (embUuid === "conflict") return { status: "corrupt", detail: "IDB image has conflicting AOSB store_uuid" };
        const recUuid = typeof val.storeUuid === "string" ? val.storeUuid : "";
        if (recUuid && embUuid && recUuid !== embUuid) return { status: "corrupt", detail: "IDB storeUuid disagrees with embedded superblock" };
        const meta = { storeUuid: recUuid || embUuid, writeGen: wg, highestBootId: bid, intentActive: Boolean(val.intentActive), quarantined: Boolean(val.quarantined) };
        this._cachedMeta = { ...meta };
        return { status: "ok", candidates: [{ bytes, bootId: bid, writeGen: wg, storeUuid: meta.storeUuid }], meta };
      });
    } catch (err) {
      const msg = String(err && err.message ? err.message : err);
      if (msg.includes("ERR_BUSY") || msg.includes("ERR_NOSYS")) throw err;
      return { status: "io_error", detail: msg };
    }
  }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) throw new TypeError("ERR_ARG: IdbPersistBackend.save expects Uint8Array");
    assertSafeU52(bootId, "bootId");
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      return await this._casMutate(v.expectedWriteGen, v.storeUuid, (_cur, nextWg, curUuid) => ({
        image: bytes.slice(), bootId, storeUuid: v.storeUuid || curUuid,
        writeGen: nextWg, quarantined: v.quarantined, intentActive: !v.clearIntent,
      }));
    }
    await this._withDb((db) => this._runTx(db, "readwrite", { durability: "strict" }, "strict", (store, _tx, done, _res, reject) => {
      const putReq = store.put({ image: bytes.slice(), bootId }, this.key);
      if (putReq && typeof putReq === "object") putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
    }));
    this.saveCount += 1;
    this.flushCount += 1;
  }

  async flush() {}

  async load() {
    return await this._withDb(async (db) => {
      const val = await this._readRaw(db);
      if (!val) return null;
      if (val instanceof Uint8Array) return { bytes: val.slice(), bootId: 0 };
      if (val instanceof ArrayBuffer) return { bytes: new Uint8Array(val).slice(), bootId: 0 };
      if (typeof val === "object") {
        let bid = val.bootId === undefined ? 0 : val.bootId;
        try { bid = assertSafeU52(bid, "bootId"); } catch (e) { throw new Error(`ERR_CORRUPT: invalid IDB bootId (${e.message})`); }
        if (val.image instanceof Uint8Array) return { bytes: val.image.slice(), bootId: bid };
        if (val.image instanceof ArrayBuffer) return { bytes: new Uint8Array(val.image).slice(), bootId: bid };
      }
      throw new Error("ERR_CORRUPT: unexpected IDB image value type");
    });
  }
}

export class MemoryPersistBackend {
  constructor(opts = {}) {
    this._record = null;
    this.desktopMeta = Boolean(opts.desktopMeta);
    this.saveCount = 0;
    this.flushCount = 0;
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
  }

  getState() {
    if (!this._record) return emptyMeta();
    return {
      storeUuid: this._record.storeUuid || "",
      writeGen: this._record.writeGen || 0,
      highestBootId: this._record.bootId || 0,
      intentActive: Boolean(this._record.intentActive),
      quarantined: Boolean(this._record.quarantined),
    };
  }

  async close() {}

  _assertCas(expectedWriteGen, storeUuid) {
    const curWg = this._record ? this._record.writeGen || 0 : 0;
    const curUuid = this._record ? this._record.storeUuid || "" : "";
    if (curWg !== expectedWriteGen) throw new Error(`ERR_CAS: Memory writeGen mismatch (expected ${expectedWriteGen}, found ${curWg})`);
    if (curUuid && curUuid !== storeUuid) throw new Error("ERR_CAS: Memory storeUuid mismatch (initialized store requires exact storeUuid)");
  }

  async _metaTransition(op, { expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }, intentActive, forceQuarantined) {
    this._requireDesktopMeta(op);
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    this._assertCas(v.expectedWriteGen, v.storeUuid);
    if (!intentActive) checkPreCommit(shouldCommit);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._record = {
      bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0),
      bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
      storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
      writeGen: nextWg,
      intentActive,
      quarantined: forceQuarantined || Boolean(this._record && this._record.quarantined),
    };
    this.saveCount += 1;
    this.flushCount += 1;
    return { writeGen: nextWg };
  }

  beginWriteIntent(opts) { return this._metaTransition("beginWriteIntent", opts, true, false); }
  clearWriteIntent(opts) { return this._metaTransition("clearWriteIntent", opts, false, false); }
  markQuarantined(opts) { return this._metaTransition("markQuarantined", opts, true, true); }

  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    if (!this._record) return { status: "absent" };
    if (!this._record.bytes || this._record.bytes.byteLength === 0) return { status: "corrupt", detail: "Memory record has empty image" };
    const embUuid = extractEmbeddedStoreUuid(this._record.bytes);
    if (embUuid === "conflict") return { status: "corrupt", detail: "Memory image has conflicting AOSB store_uuid" };
    const recUuid = this._record.storeUuid || "";
    if (recUuid && embUuid && recUuid !== embUuid) return { status: "corrupt", detail: "Memory storeUuid disagrees with embedded superblock" };
    const meta = {
      storeUuid: recUuid || embUuid,
      writeGen: this._record.writeGen || 0,
      highestBootId: this._record.bootId || 0,
      intentActive: Boolean(this._record.intentActive),
      quarantined: Boolean(this._record.quarantined),
    };
    return { status: "ok", candidates: [{ bytes: this._record.bytes.slice(), bootId: this._record.bootId, writeGen: meta.writeGen, storeUuid: meta.storeUuid }], meta };
  }

  async deleteStore() { this._requireDesktopMeta("deleteStore"); this._record = null; }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) throw new TypeError("ERR_ARG: MemoryPersistBackend.save expects Uint8Array");
    assertSafeU52(bootId, "bootId");
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      this._assertCas(v.expectedWriteGen, v.storeUuid);
      const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
      this._record = {
        bytes: bytes.slice(), bootId, storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
        writeGen: nextWg, intentActive: !v.clearIntent, quarantined: v.quarantined,
      };
      this.saveCount += 1;
      this.flushCount += 1;
      return { writeGen: nextWg };
    }
    this._record = { bytes: bytes.slice(), bootId };
    this.saveCount += 1;
    this.flushCount += 1;
  }

  async flush() {}
  async load() { return this._record ? { bytes: this._record.bytes.slice(), bootId: this._record.bootId } : null; }
  clear() { this._record = null; }
}

function unpackLoadedRecord(loaded) {
  if (!loaded) return null;
  if (loaded instanceof Uint8Array) return loaded.byteLength > 0 ? { bytes: loaded, bootId: 0 } : null;
  if (typeof loaded === "object" && loaded.bytes instanceof Uint8Array) {
    if (loaded.bytes.byteLength === 0) return null;
    return { bytes: loaded.bytes, bootId: loaded.bootId === undefined ? 0 : assertSafeU52(loaded.bootId, "bootId") };
  }
  throw new Error("ERR_CORRUPT: persistence backend load() returned unexpected record shape");
}

function withOptDomSlot(req, opts) {
  if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
  if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
  return req;
}

export class AlienFsWasmHost {
  constructor(wasmModule, instance, backend, opts = {}) {
    this.wasmModule = wasmModule;
    this.instance = instance;
    this.e = instance.exports;
    this.backend = backend;
    this.autoPersist = opts.autoPersist !== false;
    this.reloadCount = 0;
    this.lastBootId = 0;
    if (typeof this.e.alien_lib_init === "function") this.e.alien_lib_init();
  }

  static async create({ wasmBytes, backend = new MemoryPersistBackend(), usableBytes = 262144, autoPersist = true }) {
    assertSafeU52(usableBytes, "usableBytes");
    if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) {
      throw new TypeError("ERR_ARG: wasmBytes must be Uint8Array or ArrayBuffer");
    }
    const bytes = wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes);
    const mod = await WebAssembly.compile(bytes);
    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) throw new Error(`ERR_CORRUPT: fs_wasm.wasm must have zero imports, found ${imports.length}`);
    const host = new AlienFsWasmHost(mod, await WebAssembly.instantiate(mod, {}), backend, { autoPersist });
    const existing = unpackLoadedRecord(await backend.load());
    if (existing) host._loadImageBytes(existing.bytes, existing.bootId);
    else {
      const rc = Number(host.e.fs_wasm_init(BigInt(usableBytes)));
      if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_init(${usableBytes}) failed with ${rc}`);
    }
    const stNow = host.status();
    if (!stNow || !stNow.ok || typeof stNow.boot_id !== "number") {
      throw new Error(`ERR_STATE: ${existing ? "mounted" : "initialized"} Wasm store returned invalid status`);
    }
    host.lastBootId = assertSafeU52(stNow.boot_id, "lastBootId");
    if (autoPersist) await host.persist();
    return host;
  }

  _requireLive() { if (!this.instance || !this.e) throw new Error("ERR_STATE: Wasm instance is destroyed"); }

  _checkMemSpan(ptr, len, label) {
    if (typeof ptr !== "number" || !Number.isInteger(ptr) || typeof len !== "number" || !Number.isInteger(len) || len < 0) {
      throw new Error(`ERR_STATE: ${label} invalid linear-memory span (ptr=${ptr}, len=${len})`);
    }
    const uptr = ptr >>> 0;
    const memLen = this.e.memory.buffer.byteLength;
    if (uptr === 0 || uptr + len > memLen) {
      throw new Error(`ERR_STATE: ${label} out-of-bounds linear memory (ptr=${uptr}, len=${len}, mem=${memLen})`);
    }
    return uptr;
  }

  _allocBytes(bytes) {
    const n = bytes.byteLength;
    const allocLen = n > 0 ? n : 1;
    const rawPtr = this.e.alien_wasm_alloc(allocLen);
    if (typeof rawPtr !== "number" || (rawPtr >>> 0) === 0) throw new Error("ERR_NOMEM: alien_wasm_alloc failed");
    const uptr = rawPtr >>> 0;
    try {
      const memLen = this.e.memory.buffer.byteLength;
      if (uptr + allocLen > memLen) throw new Error(`ERR_STATE: _allocBytes out-of-bounds linear memory (ptr=${uptr}, len=${allocLen}, mem=${memLen})`);
      if (n > 0) new Uint8Array(this.e.memory.buffer, uptr, n).set(bytes);
      return uptr;
    } catch (err) {
      try { this.e.alien_wasm_free(uptr, allocLen); } catch (_) {}
      throw err;
    }
  }

  _loadImageBytes(bytes, prevBootId = 0) {
    this._requireLive();
    assertSafeU52(bytes.byteLength, "imageBytes.length");
    assertSafeU52(prevBootId, "prevBootId");
    if (typeof this.e.fs_wasm_set_prev_boot_id === "function" && prevBootId > 0) {
      const s = Number(this.e.fs_wasm_set_prev_boot_id(BigInt(prevBootId)));
      if (s !== 0) throw new Error(`ERR_ARG: fs_wasm_set_prev_boot_id(${prevBootId}) failed with ${s}`);
    }
    const ptr = this._allocBytes(bytes);
    try {
      const rc = Number(this.e.fs_wasm_load_image(ptr, BigInt(bytes.byteLength)));
      if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_load_image failed with ${rc}`);
    } finally { this.e.alien_wasm_free(ptr, Math.max(1, bytes.byteLength)); }
  }

  exportImage() {
    this._requireLive();
    const ptr = Number(this.e.fs_wasm_export_image_ptr());
    const len = Number(this.e.fs_wasm_export_image_len());
    if (len <= 0) throw new Error(`ERR_STATE: exportImage returned invalid span (ptr=${ptr}, len=${len})`);
    return new Uint8Array(this.e.memory.buffer, this._checkMemSpan(ptr, len, "exportImage"), len).slice();
  }

  async persist() {
    const img = this.exportImage();
    if (this.lastBootId <= 0) {
      const st = this.status();
      if (st && st.ok && typeof st.boot_id === "number") this.lastBootId = assertSafeU52(st.boot_id, "lastBootId");
    }
    await this.backend.save(img, this.lastBootId);
    return img.byteLength;
  }

  async reload() {
    if (this.instance && this.e) {
      const stPrev = this.status();
      if (stPrev && stPrev.ok && typeof stPrev.boot_id === "number") this.lastBootId = assertSafeU52(stPrev.boot_id, "lastBootId");
    }
    this.instance = null;
    this.e = null;
    const saved = unpackLoadedRecord(await this.backend.load());
    if (!saved) throw new Error("ERR_NOT_FOUND: persistence backend holds no saved media image");
    this.instance = await WebAssembly.instantiate(this.wasmModule, {});
    this.e = this.instance.exports;
    if (typeof this.e.alien_lib_init === "function") this.e.alien_lib_init();
    this._loadImageBytes(saved.bytes, Math.max(this.lastBootId, saved.bootId));
    this.reloadCount += 1;
    const stNow = this.status();
    if (stNow && stNow.ok && typeof stNow.boot_id === "number") this.lastBootId = assertSafeU52(stNow.boot_id, "lastBootId");
    if (this.autoPersist) await this.persist();
    return stNow;
  }

  execRawJson(rawJson) {
    this._requireLive();
    if (typeof rawJson !== "string") throw new TypeError("ERR_ARG: rawJson must be a string");
    const bytes = TE.encode(rawJson);
    const ptr = this._allocBytes(bytes);
    try {
      const rlen = Number(this.e.fs_wasm_cmd(ptr, BigInt(bytes.byteLength)));
      if (rlen < 0) throw new Error(`ERR_STATE: fs_wasm_cmd returned ${rlen}`);
      const rptr = Number(this.e.fs_wasm_resp_ptr());
      const storedLen = Number(this.e.fs_wasm_resp_len());
      if (storedLen !== rlen) throw new Error(`ERR_STATE: invalid response buffer (ptr=${rptr}, len=${storedLen}, expected=${rlen})`);
      return JSON.parse(TD.decode(new Uint8Array(this.e.memory.buffer, this._checkMemSpan(rptr, rlen, "execRawJson"), rlen).slice()));
    } finally { this.e.alien_wasm_free(ptr, Math.max(1, bytes.byteLength)); }
  }

  async _exec(payload, mutates = false, onChangedOnly = false) {
    const res = this.execRawJson(JSON.stringify(payload));
    const shouldPersist = onChangedOnly
      ? (res && (res.outcome_kind === 2 || res.media_changed === true))
      : (res && (res.ok === true || res.outcome_kind === 2 || res.committed === true || res.media_changed === true));
    if (mutates && this.autoPersist && shouldPersist) await this.persist();
    return res;
  }

  async createSpace(opts = {}) {
    const req = {
      op: "create_space", name: optStr(opts.name, "name", "space"), owner_dom: optU52(opts.ownerDom, "ownerDom", 1),
      min_cls: optU52(opts.minCls, "minCls", 0), max_bytes: optU52(opts.maxBytes, "maxBytes", 65536),
      max_snap_bytes: optU52(opts.maxSnapBytes, "maxSnapBytes", 32768), max_objs: optU52(opts.maxObjs, "maxObjs", 64),
      max_snapshots: optU52(opts.maxSnapshots, "maxSnapshots", 4), max_ckpt_bytes: optU52(opts.maxCkptBytes, "maxCkptBytes", 4096),
      chunk_size: optU52(opts.chunkSize, "chunkSize", 4096),
    };
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    if (opts.nowMs !== undefined) req.now_ms = assertSafeU52(opts.nowMs, "nowMs");
    return this._exec(req, true);
  }

  async put(opts = {}) {
    return this._exec(withOptDomSlot({
      op: "put", space_id: assertSafeU52(opts.spaceId, "spaceId"), now_ms: optU52(opts.nowMs, "nowMs", 0),
      type_bit: optU52(opts.typeBit, "typeBit", 2), req_cls: optU52(opts.reqCls, "reqCls", 0),
      req_sinks: optU52(opts.reqSinks, "reqSinks", 63), label: optStr(opts.label, "label", "obj"),
      tags: optStrArr(opts.tags, "tags"), is_log: optBool(opts.isLog, "isLog", false), payload: optStr(opts.payload, "payload", ""),
    }, opts), true);
  }

  read(opts = {}) {
    return this.execRawJson(JSON.stringify(withOptDomSlot({
      op: "read", space_id: assertSafeU52(opts.spaceId, "spaceId"), obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optU52(opts.nowMs, "nowMs", 0),
    }, opts)));
  }

  query(opts = {}) {
    return this.execRawJson(JSON.stringify(withOptDomSlot({
      op: "query", space_id: assertSafeU52(opts.spaceId, "spaceId"), now_ms: optU52(opts.nowMs, "nowMs", 0),
      tag: optStr(opts.tag, "tag", ""), label_prefix: optStr(opts.labelPrefix, "labelPrefix", ""),
      type_mask: optU52(opts.typeMask, "typeMask", 0), sort_by: optStr(opts.sortBy, "sortBy", "obj_id"),
      limit: optU52(opts.limit, "limit", 64), offset: optU52(opts.offset, "offset", 0),
    }, opts)));
  }

  async snapshot(opts = {}) {
    return this._exec(withOptDomSlot({
      op: "snapshot", space_id: assertSafeU52(opts.spaceId, "spaceId"), now_ms: optU52(opts.nowMs, "nowMs", 0),
      name: optStr(opts.name, "name", "snap-1"),
    }, opts), true);
  }

  async logAppend(opts = {}) {
    return this._exec(withOptDomSlot({
      op: "log_append", space_id: assertSafeU52(opts.spaceId, "spaceId"), obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optU52(opts.nowMs, "nowMs", 0), entry: optStr(opts.entry, "entry", ""),
    }, opts), true, true);
  }

  async logFlush(opts = {}) {
    return this._exec(withOptDomSlot({
      op: "log_flush", space_id: assertSafeU52(opts.spaceId, "spaceId"), obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optU52(opts.nowMs, "nowMs", 0),
    }, opts), true);
  }

  logRead(opts = {}) {
    return this.execRawJson(JSON.stringify(withOptDomSlot({
      op: "log_read", space_id: assertSafeU52(opts.spaceId, "spaceId"), obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optU52(opts.nowMs, "nowMs", 0), start_off: optU52(opts.startOff, "startOff", 0),
      max_bytes: optU52(opts.maxBytes, "maxBytes", 4096),
    }, opts)));
  }

  async compact() { return this._exec({ op: "compact" }, true); }

  compatRead(opts = {}) {
    return this.execRawJson(JSON.stringify(withOptDomSlot({
      op: "compat_read", space_id: assertSafeU52(opts.spaceId, "spaceId"), now_ms: optU52(opts.nowMs, "nowMs", 0),
      path: optStr(opts.path, "path", ""),
    }, opts)));
  }

  shellStatus(cmd = "ps") { return this.execRawJson(JSON.stringify({ op: "shell_status", cmd: optStr(cmd, "cmd", "ps") })); }

  status(nowMs) {
    const req = { op: "status" };
    if (nowMs !== undefined) req.now_ms = assertSafeU52(nowMs, "nowMs");
    return this.execRawJson(JSON.stringify(req));
  }
}

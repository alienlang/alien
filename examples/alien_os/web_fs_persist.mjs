// examples/alien_os/web_fs_persist.mjs -- AlienFS T3-Wasm Host Persistence Bridge
// OPFS A/B (`OpfsPersistBackend`), IndexedDB strict (`IdbPersistBackend`), in-memory (`MemoryPersistBackend`),
// Castagnoli CRC-32C, Section 3.1 safe-u52 guard, and zero-import Wasm32 `AlienFsWasmHost`.

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true });
export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1 (Section 3.1)

const OPFS_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4f, 0x50, 0x46, 0x53, 0x31]); // "AOSOPFS1"
const META_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4d, 0x45, 0x54, 0x41, 0x31]); // "AOSMETA1"
const OPFS_HDR_LEN = 28, OPFS_OVERHEAD = 32, MAX_OPFS_SLOT_BYTES = 16777216 + OPFS_OVERHEAD;
const META_FRAME_LEN = 53, AOSB_SLOT_STRIDE = 112, AOSB_BLOCK = 4096;
const OPFS_NAME_RE = /^[A-Za-z0-9._-]+$/, UUID_HEX_RE = /^[0-9a-f]{32}$/;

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
  for (let i = offset, end = offset + len; i < end; i += 1) c = CRC32C_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

export function assertSafeU52(x, name = "value") {
  if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) {
    throw new RangeError(`ERR_ARG: ${name} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  }
  return x;
}

const optU52 = (x, name, def) => assertSafeU52(x === undefined ? def : x, name);
const optType = (x, name, def, typ) => {
  if (x === undefined) return def;
  if (typeof x !== typ) throw new TypeError(`ERR_ARG: ${name} must be a ${typ}, got ${typeof x}`);
  return x;
};
const optStr = (x, name, def) => optType(x, name, def, "string");
const optBool = (x, name, def) => optType(x, name, def, "boolean");
const optStrArr = (x, name) => {
  if (x === undefined) return [];
  if (!Array.isArray(x) || !x.every((el) => typeof el === "string")) throw new TypeError(`ERR_ARG: ${name} must be an array of strings`);
  return x;
};
const emptyMeta = () => ({ storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false });
const isNotFound = (err) => Boolean(err && (err.name === "NotFoundError" || err.code === "ENOENT"));
const hasMagic = (raw, magic) => magic.every((b, i) => raw[i] === b);
const extractImgBytes = (raw) => raw instanceof Uint8Array ? raw.slice() : raw instanceof ArrayBuffer ? new Uint8Array(raw).slice() : null;
const corrupt = (detail) => ({ status: "corrupt", detail });

function mapLoadError(err) {
  const msg = String(err && err.message ? err.message : err);
  if (msg.includes("ERR_BUSY") || msg.includes("ERR_NOSYS")) throw err;
  return { status: "io_error", detail: msg };
}

function encodeFrame(magic, size, fill) {
  const frame = new Uint8Array(size);
  frame.set(magic, 0);
  const dv = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
  fill(frame, dv);
  dv.setUint32(size - 4, crc32c(frame, 0, size - 4), true);
  return frame;
}

function encodeOpfsSlotFrame(payload, gen, bootId) {
  if (payload.byteLength > 0xffffffff) throw new RangeError("ERR_ARG: OPFS payload exceeds 32-bit length field");
  return encodeFrame(OPFS_MAGIC, OPFS_OVERHEAD + payload.byteLength, (frame, dv) => {
    dv.setBigUint64(8, BigInt(gen), true); dv.setBigUint64(16, BigInt(bootId), true);
    dv.setUint32(24, payload.byteLength, true); frame.set(payload, OPFS_HDR_LEN);
  });
}

function decodeOpfsSlotFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength < OPFS_OVERHEAD || !hasMagic(raw, OPFS_MAGIC)) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  const genBig = dv.getBigUint64(8, true), bootBig = dv.getBigUint64(16, true), payloadLen = dv.getUint32(24, true);
  if (raw.byteLength !== OPFS_OVERHEAD + payloadLen || genBig < 1n || genBig > BigInt(ACC_MAX_ID) || bootBig > BigInt(ACC_MAX_ID)) return null;
  if (crc32c(raw, 0, OPFS_HDR_LEN + payloadLen) !== dv.getUint32(OPFS_HDR_LEN + payloadLen, true)) return null;
  return { gen: Number(genBig), bootId: Number(bootBig), bytes: raw.slice(OPFS_HDR_LEN, OPFS_HDR_LEN + payloadLen) };
}

function uuidHexToBytes16(hex) {
  const out = new Uint8Array(16);
  if (!hex) return out;
  if (typeof hex !== "string" || !UUID_HEX_RE.test(hex)) throw new RangeError("ERR_ARG: storeUuid must be empty or 32 lowercase hex chars");
  for (let i = 0; i < 16; i += 1) out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  return out;
}

function bytes16ToUuidHex(u8) {
  let allZero = true, s = "";
  for (let i = 0; i < 16; i += 1) { if (u8[i] !== 0) allZero = false; s += u8[i].toString(16).padStart(2, "0"); }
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

function buildSingleCandidate(tag, bytes, bid, wg, recUuid, intentActive, quarantined) {
  const embUuid = extractEmbeddedStoreUuid(bytes);
  if (embUuid === "conflict") return corrupt(`${tag} image has conflicting AOSB store_uuid`);
  if (recUuid && embUuid && recUuid !== embUuid) return corrupt(`${tag} storeUuid disagrees with embedded superblock`);
  const meta = { storeUuid: recUuid || embUuid, writeGen: wg, highestBootId: bid, intentActive: Boolean(intentActive), quarantined: Boolean(quarantined) };
  return { status: "ok", candidates: [{ bytes, bootId: bid, writeGen: wg, storeUuid: meta.storeUuid }], meta };
}

function encodeOpfsMetaFrame({ metaGen, bootId, writeGen, intentActive, quarantined, storeUuid }) {
  assertSafeU52(metaGen, "metaGen"); assertSafeU52(bootId, "bootId"); assertSafeU52(writeGen, "writeGen");
  return encodeFrame(META_MAGIC, META_FRAME_LEN, (frame, dv) => {
    dv.setBigUint64(8, BigInt(metaGen), true); dv.setBigUint64(16, BigInt(bootId), true); dv.setBigUint64(24, BigInt(writeGen), true);
    frame[32] = (intentActive ? 1 : 0) | (quarantined ? 2 : 0);
    frame.set(uuidHexToBytes16(storeUuid || ""), 33);
  });
}

function decodeOpfsMetaFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength !== META_FRAME_LEN || !hasMagic(raw, META_MAGIC)) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  if (dv.getUint32(49, true) !== crc32c(raw, 0, 49)) return null;
  const metaGen = dv.getBigUint64(8, true), bootId = dv.getBigUint64(16, true), writeGen = dv.getBigUint64(24, true), flags = raw[32];
  if (metaGen < 1n || metaGen > BigInt(ACC_MAX_ID) || bootId > BigInt(ACC_MAX_ID) || writeGen > BigInt(ACC_MAX_ID) || (flags & ~3) !== 0) return null;
  return {
    metaGen: Number(metaGen), bootId: Number(bootId), writeGen: Number(writeGen),
    intentActive: (flags & 1) !== 0, quarantined: (flags & 2) !== 0, storeUuid: bytes16ToUuidHex(raw.subarray(33, 49)),
  };
}

function validateDesktopWriteOpts(opts, requireClearIntent = false) {
  if (!opts || typeof opts !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
  const expectedWriteGen = assertSafeU52(opts.expectedWriteGen ?? 0, "expectedWriteGen");
  const storeUuid = optStr(opts.storeUuid, "storeUuid", "");
  if (storeUuid && !UUID_HEX_RE.test(storeUuid)) throw new RangeError("ERR_ARG: storeUuid must be 32 lowercase hex chars");
  return {
    expectedWriteGen, storeUuid,
    quarantined: optBool(opts.quarantined, "quarantined", false),
    clearIntent: requireClearIntent ? optBool(opts.clearIntent, "clearIntent", true) : false,
  };
}

const checkPreCommit = (fn) => { if (typeof fn === "function" && fn() !== true) throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard"); };

function assertCasPair(tag, curWg, curUuid, expectedWriteGen, storeUuid) {
  if (curWg !== expectedWriteGen) throw new Error(`ERR_CAS: ${tag} writeGen mismatch (expected ${expectedWriteGen}, found ${curWg})`);
  if (curUuid && curUuid !== storeUuid) throw new Error(`ERR_CAS: ${tag} storeUuid mismatch (initialized store requires exact storeUuid)`);
}

class PersistBackendBase {
  constructor(desktopMeta) {
    this.desktopMeta = Boolean(desktopMeta);
    this.saveCount = 0; this.flushCount = 0; this._cachedMeta = emptyMeta();
  }
  _requireDesktopMeta(op) { if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`); }
  _checkSaveArgs(clsName, bytes, bootId) {
    if (!(bytes instanceof Uint8Array)) throw new TypeError(`ERR_ARG: ${clsName}.save expects Uint8Array`);
    assertSafeU52(bootId, "bootId");
  }
  _updateCachedMeta(rec) {
    this._cachedMeta = {
      storeUuid: rec.storeUuid || "", writeGen: rec.writeGen,
      highestBootId: Math.max(this._cachedMeta.highestBootId, rec.bootId || 0),
      intentActive: Boolean(rec.intentActive), quarantined: Boolean(rec.quarantined),
    };
  }
  async _metaTransition(op, opts, intentActive, forceQuarantined, writeBoth = false) {
    this._requireDesktopMeta(op);
    if (!opts || typeof opts !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
    const { expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null } = opts;
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    return await this._commitMeta(v, bootId, intentActive, forceQuarantined, shouldCommit, writeBoth);
  }
  getState() { return { ...this._cachedMeta }; }
  async close() {}
  async flush() {}
  beginWriteIntent(opts) { return this._metaTransition("beginWriteIntent", opts, true, false, false); }
  clearWriteIntent(opts) { return this._metaTransition("clearWriteIntent", opts, false, false, false); }
  markQuarantined(opts) { return this._metaTransition("markQuarantined", opts, true, true, false); }
}

export class OpfsPersistBackend extends PersistBackendBase {
  constructor(fileName = "alienfs-store.img", storageOrOpts = null, maybeOpts = null) {
    if (typeof fileName !== "string" || !fileName || fileName.length > 200 ||
        fileName === "." || fileName === ".." || !OPFS_NAME_RE.test(fileName)) {
      throw new RangeError("ERR_ARG: OpfsPersistBackend fileName must match /^[A-Za-z0-9._-]+$/ and not be '.' or '..'");
    }
    let storage = storageOrOpts, opts = maybeOpts || {};
    if (storageOrOpts && typeof storageOrOpts === "object" && typeof storageOrOpts.getDirectory !== "function" &&
        ("desktopMeta" in storageOrOpts || "storage" in storageOrOpts)) {
      opts = storageOrOpts; storage = opts.storage || null;
    }
    super(opts.desktopMeta);
    this.fileName = fileName;
    this.storage = storage || (typeof navigator !== "undefined" ? navigator.storage : null);
    this.persistedGranted = null;
    this._activeSlot = this._activeMetaSlot = null;
    this._activeGen = this._activeMetaGen = 0;
    this._heldHandles = new Map();
  }
  pinActiveSlot(slot, gen) {
    if (slot !== "a" && slot !== "b") throw new RangeError("ERR_ARG: slot must be 'a' or 'b'");
    this._activeSlot = slot; this._activeGen = assertSafeU52(gen, "opfsGen");
  }
  getState() { return { ...this._cachedMeta, activeSlot: this._activeSlot, activeGen: this._activeGen }; }
  markQuarantined(opts) { return this._metaTransition("markQuarantined", opts, true, true, true); }
  _slotFileName(slot) { return `${this.fileName}.${slot}`; }
  _metaFileName(slot) { return `${this.fileName}.meta.${slot}`; }
  durabilityNote() {
    return "OPFS crash-atomic A/B SyncAccessHandle.flush() writes only the inactive slot with CRC-32C " +
      "and flushes once; eviction resistance requires navigator.storage.persist() grant from the browser.";
  }
  async requestPersistentStorage() {
    if (!this.storage || typeof this.storage.persist !== "function") return (this.persistedGranted = false);
    return (this.persistedGranted = Boolean(await this.storage.persist()));
  }
  async close() {
    const errs = [];
    for (const [k, h] of this._heldHandles.entries()) { this._heldHandles.delete(k); try { await h.close(); } catch (e) { errs.push(e); } }
    if (errs.length > 0) throw errs[0];
  }
  async _openSyncHandle(slotName, create) {
    if (this.desktopMeta && this._heldHandles.has(slotName)) return { handle: this._heldHandles.get(slotName), held: true };
    if (!this.storage || typeof this.storage.getDirectory !== "function") throw new Error("ERR_NOSYS: navigator.storage.getDirectory() unavailable");
    const rootDir = await this.storage.getDirectory();
    let fh, handle;
    try { fh = await rootDir.getFileHandle(slotName, { create }); }
    catch (err) { if (!create && isNotFound(err)) return null; throw err; }
    if (!fh) return null;
    if (typeof fh.createSyncAccessHandle !== "function") throw new Error("ERR_NOSYS: FileSystemFileHandle.createSyncAccessHandle() requires a Worker");
    try { handle = await fh.createSyncAccessHandle(); }
    catch (err) {
      if (err && (err.name === "NoModificationAllowedError" || String(err.message).includes("ERR_BUSY"))) throw new Error(`ERR_BUSY: OPFS SyncAccessHandle locked for ${slotName}`);
      throw err;
    }
    if (this.desktopMeta) this._heldHandles.set(slotName, handle);
    return { handle, held: this.desktopMeta };
  }
  async _withHandle(slotName, create, fn) {
    const opened = await this._openSyncHandle(slotName, create);
    if (!opened) { if (create) throw new Error(`ERR_IO: OPFS create handle failed for ${slotName}`); return null; }
    let primaryErr = null;
    try { return await fn(opened.handle); } catch (err) { primaryErr = err; throw err; }
    finally { if (!opened.held) { try { await opened.handle.close(); } catch (closeErr) { if (!primaryErr) throw closeErr; } } }
  }
  async _readSlotRaw(slotName, maxBytes) {
    const res = await this._withHandle(slotName, false, async (handle) => {
      const sz = await handle.getSize();
      if (sz > maxBytes) return { exists: true, oversized: true, sz, buf: null };
      if (sz === 0) return { exists: true, buf: new Uint8Array(0) };
      const buf = new Uint8Array(sz), got = await handle.read(buf, { at: 0 });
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
    const parsed = res.exists && res.buf && res.buf.byteLength > 0 ? decodeOpfsSlotFrame(res.buf) : null;
    return parsed ? { slot, ...parsed } : null;
  }
  async _scanMetaSlots() {
    const valid = [];
    let anyExists = false;
    for (const slot of ["a", "b"]) {
      const r = await this._readSlotRaw(this._metaFileName(slot), META_FRAME_LEN);
      if (!r.exists) continue;
      anyExists = true;
      const parsed = !r.oversized && r.buf ? decodeOpfsMetaFrame(r.buf) : null;
      if (parsed) valid.push({ slot, ...parsed });
    }
    valid.sort((x, y) => y.metaGen - x.metaGen);
    const uuids = new Set(valid.map((v) => v.storeUuid).filter(Boolean));
    const eqDiff = valid.length === 2 && valid[0].metaGen === valid[1].metaGen && ["writeGen", "storeUuid", "bootId", "intentActive", "quarantined"].some((k) => valid[0][k] !== valid[1][k]);
    return { best: valid[0] || null, anyExists, conflict: uuids.size > 1 || eqDiff, maxBootId: Math.max(0, ...valid.map((v) => v.bootId)) };
  }
  async _writeMetaSlot(metaObj, writeBoth = false, shouldCommit = null) {
    const inactive = this._activeMetaSlot === "a" ? "b" : "a";
    for (const targetSlot of (writeBoth ? [inactive, inactive === "a" ? "b" : "a"] : [inactive])) {
      const nextMetaGen = assertSafeU52(this._activeMetaGen + 1, "metaGen");
      await this._writeRawFile(this._metaFileName(targetSlot), encodeOpfsMetaFrame({ ...metaObj, metaGen: nextMetaGen }), shouldCommit);
      this._activeMetaSlot = targetSlot; this._activeMetaGen = nextMetaGen; this.flushCount += 1;
    }
    this._updateCachedMeta(metaObj);
  }
  async _assertMetaCas(expectedWriteGen, storeUuid) {
    const scanned = await this._scanMetaSlots();
    if (scanned.conflict) throw new Error("ERR_CORRUPT: conflicting OPFS metadata sidecars");
    if (scanned.anyExists && !scanned.best) throw new Error("ERR_CORRUPT: OPFS metadata sidecars exist but none is valid (never treated as generation 0)");
    assertCasPair("OPFS", scanned.best ? scanned.best.writeGen : 0, scanned.best ? scanned.best.storeUuid : "", expectedWriteGen, storeUuid);
    if (scanned.best) { this._activeMetaSlot = scanned.best.slot; this._activeMetaGen = scanned.best.metaGen; }
    return scanned.best;
  }
  async _commitMeta(v, bootId, intentActive, forceQuarantined, shouldCommit, writeBoth) {
    const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
    if (!intentActive) checkPreCommit(shouldCommit);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({
      bootId: Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId),
      writeGen: nextWg, intentActive, quarantined: forceQuarantined || Boolean(prev && prev.quarantined),
      storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    }, writeBoth, intentActive ? null : shouldCommit);
    return { writeGen: nextWg };
  }
  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    try {
      const candidates = [];
      let anyImgExists = false;
      for (const slot of ["a", "b"]) {
        const r = await this._readSlotRaw(this._slotFileName(slot), MAX_OPFS_SLOT_BYTES);
        if (!r.exists) continue;
        anyImgExists = true;
        if (r.oversized) return corrupt(`OPFS slot ${slot} exceeds MAX_OPFS_SLOT_BYTES`);
        const parsed = r.buf && r.buf.byteLength > 0 ? decodeOpfsSlotFrame(r.buf) : null;
        if (parsed) {
          const embUuid = extractEmbeddedStoreUuid(parsed.bytes);
          if (embUuid === "conflict") return corrupt(`OPFS slot ${slot} has conflicting AOSB store_uuid`);
          candidates.push({ slot, gen: parsed.gen, bootId: parsed.bootId, bytes: parsed.bytes, storeUuid: embUuid });
        }
      }
      const metaScan = await this._scanMetaSlots();
      if (!anyImgExists && !metaScan.anyExists) return { status: "absent" };
      if (candidates.length === 0) return corrupt("OPFS slot files exist but none passed CRC-32C");
      if (metaScan.anyExists && !metaScan.best) return corrupt("OPFS metadata sidecar files exist but none passed CRC-32C");
      if (metaScan.conflict) return corrupt("OPFS metadata sidecars disagree at equal generation or on storeUuid");
      if (candidates.length === 2 && candidates[0].gen === candidates[1].gen) return corrupt("OPFS slots carry equal generation");
      candidates.sort((x, y) => y.gen - x.gen);
      const uuids = new Set(candidates.map((c) => c.storeUuid).filter(Boolean));
      if (uuids.size > 1) return corrupt("conflicting embedded store_uuid across OPFS slots");
      const embUuid = uuids.size === 1 ? [...uuids][0] : "", metaUuid = metaScan.best ? metaScan.best.storeUuid : "";
      if (metaUuid && embUuid && metaUuid !== embUuid) return corrupt("OPFS metadata storeUuid disagrees with embedded superblock");
      this._activeSlot = candidates[0].slot; this._activeGen = candidates[0].gen;
      if (metaScan.best) { this._activeMetaSlot = metaScan.best.slot; this._activeMetaGen = metaScan.best.metaGen; }
      const meta = {
        storeUuid: metaUuid || embUuid, writeGen: metaScan.best ? metaScan.best.writeGen : 0,
        highestBootId: Math.max(0, ...candidates.map((c) => c.bootId), metaScan.maxBootId),
        intentActive: Boolean(metaScan.best && metaScan.best.intentActive),
        quarantined: Boolean(metaScan.best && metaScan.best.quarantined),
      };
      this._cachedMeta = { ...meta };
      return { status: "ok", candidates, meta };
    } catch (err) { return mapLoadError(err); }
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
    this._activeSlot = this._activeMetaSlot = null; this._activeGen = this._activeMetaGen = 0; this._cachedMeta = emptyMeta();
  }
  async _scanSlots() {
    let best = null, ioErr = null;
    for (const slot of ["a", "b"]) {
      try { const rec = await this._readSlot(slot); if (rec && (!best || rec.gen > best.gen)) best = rec; }
      catch (err) { if (String(err && err.message).includes("ERR_NOSYS")) throw err; if (!ioErr) ioErr = err; }
    }
    if (best) { this._activeSlot = best.slot; this._activeGen = best.gen; return best; }
    if (ioErr) throw ioErr;
    return null;
  }
  async save(bytes, bootId = 0, desktopOpts = undefined) {
    this._checkSaveArgs("OpfsPersistBackend", bytes, bootId);
    if (bytes.byteLength + OPFS_OVERHEAD > MAX_OPFS_SLOT_BYTES) throw new RangeError(`ERR_SIZE: image exceeds ${MAX_OPFS_SLOT_BYTES - OPFS_OVERHEAD} B OPFS slot limit`);
    let metaPlan = null;
    if (this.desktopMeta) { const v = validateDesktopWriteOpts(desktopOpts, true); metaPlan = { v, prev: await this._assertMetaCas(v.expectedWriteGen, v.storeUuid) }; }
    else if (this._activeSlot === null) { try { await this._scanSlots(); } catch (err) { if (String(err && err.message).includes("ERR_NOSYS")) throw err; } }
    const nextGen = assertSafeU52(this._activeGen + 1, "opfsGen"), targetSlot = this._activeSlot === "a" ? "b" : "a";
    await this._writeRawFile(this._slotFileName(targetSlot), encodeOpfsSlotFrame(bytes, nextGen, bootId));
    this._activeSlot = targetSlot; this._activeGen = nextGen; this.saveCount += 1; this.flushCount += 1;
    if (!metaPlan) return;
    const { v, prev } = metaPlan, nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({
      bootId: Math.max(bootId, prev ? prev.bootId : 0), writeGen: nextWg,
      intentActive: !v.clearIntent, quarantined: v.quarantined, storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    });
    return { writeGen: nextWg, slot: targetSlot, gen: nextGen };
  }
  async flush() {
    if (!this._activeSlot) return;
    await this._withHandle(this._slotFileName(this._activeSlot), false, async (h) => { await h.flush(); this.flushCount += 1; });
  }
  async load() { const best = await this._scanSlots(); return best ? { bytes: best.bytes, bootId: best.bootId } : null; }
}

export class IdbPersistBackend extends PersistBackendBase {
  constructor(opts = {}) {
    super(opts.desktopMeta);
    this.dbName = opts.dbName || "alienfs-persist";
    this.storeName = opts.storeName || "images";
    this.key = opts.key || "primary";
    this.idb = opts.indexedDB || (typeof indexedDB !== "undefined" ? indexedDB : null);
  }
  async _openDb() {
    if (!this.idb || typeof this.idb.open !== "function") throw new Error("ERR_NOSYS: indexedDB.open() unavailable");
    return await new Promise((resolve, reject) => {
      const req = this.idb.open(this.dbName, 1);
      req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains(this.storeName)) req.result.createObjectStore(this.storeName); };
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
    finally { try { if (typeof db.close === "function") db.close(); } catch (closeErr) { if (!primaryErr) throw closeErr; } }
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
  _withStrictTx(label, body) { return this._withDb((db) => this._runTx(db, "readwrite", { durability: "strict" }, label, body)); }
  async _casMutate(expectedWriteGen, storeUuid, buildNext) {
    let nextRec = null;
    await this._withStrictTx("strict", (store, tx, done, _res, reject) => {
      const getReq = store.get(this.key);
      getReq.onerror = () => done(reject, getReq.error || new Error("ERR_IO: IDB get failed"));
      getReq.onsuccess = () => {
        const cur = getReq.result || null;
        const fail = (err) => { try { tx.abort(); } catch (_) {} return done(reject, typeof err === "string" ? new Error(err) : err); };
        if (cur && cur.writeGen !== undefined && !Number.isSafeInteger(cur.writeGen)) return fail("ERR_CORRUPT: IDB record carries an invalid writeGen (never treated as generation 0)");
        const curWg = cur && typeof cur.writeGen === "number" ? cur.writeGen : 0, curUuid = cur && typeof cur.storeUuid === "string" ? cur.storeUuid : "";
        try { assertCasPair("IDB", curWg, curUuid, expectedWriteGen, storeUuid); } catch (e) { return fail(e); }
        if (!Number.isSafeInteger(curWg) || curWg < 0 || curWg + 1 > ACC_MAX_ID) return fail("ERR_LIMIT: IDB writeGen out of range");
        try { nextRec = buildNext(cur, curWg + 1, curUuid); } catch (err) { return fail(err); }
        const putReq = store.put(nextRec, this.key);
        if (putReq && typeof putReq === "object") putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
      };
    });
    this.saveCount += 1; this.flushCount += 1; this._updateCachedMeta(nextRec);
    return { writeGen: nextRec.writeGen };
  }
  _commitMeta(v, bootId, intentActive, forceQuarantined, shouldCommit) {
    return this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => {
      if (!intentActive) checkPreCommit(shouldCommit);
      return {
        image: cur && cur.image ? cur.image : new Uint8Array(0),
        bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0),
        storeUuid: v.storeUuid || curUuid, writeGen: nextWg,
        quarantined: forceQuarantined || Boolean(cur && cur.quarantined), intentActive,
      };
    });
  }
  async deleteStore() {
    this._requireDesktopMeta("deleteStore");
    await this._withStrictTx("delete", (store) => store.delete(this.key));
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
        const bytes = extractImgBytes(val instanceof Uint8Array || val instanceof ArrayBuffer ? val : val.image);
        if (!bytes || bytes.byteLength === 0) return corrupt("IDB record has empty or invalid image");
        const bid = val.bootId === undefined ? 0 : assertSafeU52(val.bootId, "bootId");
        const wg = val.writeGen === undefined ? 0 : assertSafeU52(val.writeGen, "writeGen");
        const res = buildSingleCandidate("IDB", bytes, bid, wg, typeof val.storeUuid === "string" ? val.storeUuid : "", val.intentActive, val.quarantined);
        if (res.status === "ok") this._cachedMeta = { ...res.meta };
        return res;
      });
    } catch (err) { return mapLoadError(err); }
  }
  async save(bytes, bootId = 0, desktopOpts = undefined) {
    this._checkSaveArgs("IdbPersistBackend", bytes, bootId);
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      return await this._casMutate(v.expectedWriteGen, v.storeUuid, (_cur, nextWg, curUuid) => ({
        image: bytes.slice(), bootId, storeUuid: v.storeUuid || curUuid,
        writeGen: nextWg, quarantined: v.quarantined, intentActive: !v.clearIntent,
      }));
    }
    await this._withStrictTx("strict", (store, _tx, done, _res, reject) => {
      const putReq = store.put({ image: bytes.slice(), bootId }, this.key);
      if (putReq && typeof putReq === "object") putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
    });
    this.saveCount += 1; this.flushCount += 1;
  }
  async load() {
    return await this._withDb(async (db) => {
      const val = await this._readRaw(db);
      if (!val) return null;
      const direct = extractImgBytes(val);
      if (direct) return { bytes: direct, bootId: 0 };
      if (typeof val === "object") {
        let bid = val.bootId === undefined ? 0 : val.bootId;
        try { bid = assertSafeU52(bid, "bootId"); } catch (e) { throw new Error(`ERR_CORRUPT: invalid IDB bootId (${e.message})`); }
        const img = extractImgBytes(val.image);
        if (img) return { bytes: img, bootId: bid };
      }
      throw new Error("ERR_CORRUPT: unexpected IDB image value type");
    });
  }
}

export class MemoryPersistBackend extends PersistBackendBase {
  constructor(opts = {}) { super(opts.desktopMeta); this._record = null; }
  getState() {
    return this._record ? {
      storeUuid: this._record.storeUuid || "", writeGen: this._record.writeGen || 0,
      highestBootId: this._record.bootId || 0, intentActive: Boolean(this._record.intentActive),
      quarantined: Boolean(this._record.quarantined),
    } : emptyMeta();
  }
  _assertCas(expectedWriteGen, storeUuid) {
    assertCasPair("Memory", this._record ? this._record.writeGen || 0 : 0, this._record ? this._record.storeUuid || "" : "", expectedWriteGen, storeUuid);
  }
  _writeRec(rec) { this._record = rec; this.saveCount += 1; this.flushCount += 1; }
  async _commitMeta(v, bootId, intentActive, forceQuarantined, shouldCommit) {
    this._assertCas(v.expectedWriteGen, v.storeUuid);
    if (!intentActive) checkPreCommit(shouldCommit);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._writeRec({
      bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0),
      bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
      storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
      writeGen: nextWg, intentActive, quarantined: forceQuarantined || Boolean(this._record && this._record.quarantined),
    });
    return { writeGen: nextWg };
  }
  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    if (!this._record) return { status: "absent" };
    if (!this._record.bytes || this._record.bytes.byteLength === 0) return corrupt("Memory record has empty image");
    return buildSingleCandidate("Memory", this._record.bytes.slice(), this._record.bootId || 0, this._record.writeGen || 0,
      this._record.storeUuid || "", this._record.intentActive, this._record.quarantined);
  }
  async deleteStore() { this._requireDesktopMeta("deleteStore"); this._record = null; }
  async save(bytes, bootId = 0, desktopOpts = undefined) {
    this._checkSaveArgs("MemoryPersistBackend", bytes, bootId);
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      this._assertCas(v.expectedWriteGen, v.storeUuid);
      const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
      this._writeRec({
        bytes: bytes.slice(), bootId, storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
        writeGen: nextWg, intentActive: !v.clearIntent, quarantined: v.quarantined,
      });
      return { writeGen: nextWg };
    }
    this._writeRec({ bytes: bytes.slice(), bootId });
  }
  async load() { return this._record ? { bytes: this._record.bytes.slice(), bootId: this._record.bootId } : null; }
  clear() { this._record = null; }
}

function unpackLoadedRecord(loaded) {
  if (!loaded) return null;
  if (loaded instanceof Uint8Array) return loaded.byteLength > 0 ? { bytes: loaded, bootId: 0 } : null;
  if (typeof loaded === "object" && loaded.bytes instanceof Uint8Array) {
    return loaded.bytes.byteLength === 0 ? null : { bytes: loaded.bytes, bootId: loaded.bootId === undefined ? 0 : assertSafeU52(loaded.bootId, "bootId") };
  }
  throw new Error("ERR_CORRUPT: persistence backend load() returned unexpected record shape");
}

function pickOpts(opts, spec) {
  const out = {};
  for (const [kind, prop, key, def] of spec) {
    const v = opts[prop];
    out[key] = kind === "u" ? optU52(v, prop, def) : kind === "s" ? optStr(v, prop, def)
      : kind === "b" ? optBool(v, prop, def) : kind === "sa" ? optStrArr(v, prop) : assertSafeU52(v, prop);
  }
  return out;
}

function spaceReq(op, opts, spec = []) {
  const req = { op, space_id: assertSafeU52(opts.spaceId, "spaceId"), now_ms: optU52(opts.nowMs, "nowMs", 0), ...pickOpts(opts, spec) };
  if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
  if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
  return req;
}

export class AlienFsWasmHost {
  constructor(wasmModule, instance, backend, opts = {}) {
    this.wasmModule = wasmModule; this.backend = backend;
    this.autoPersist = opts.autoPersist !== false;
    this.reloadCount = 0; this.lastBootId = 0;
    this._bindInstance(instance);
  }
  _bindInstance(instance) {
    this.instance = instance; this.e = instance.exports;
    if (typeof this.e.alien_lib_init === "function") this.e.alien_lib_init();
  }
  static async create({ wasmBytes, backend = new MemoryPersistBackend(), usableBytes = 262144, autoPersist = true }) {
    assertSafeU52(usableBytes, "usableBytes");
    if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) throw new TypeError("ERR_ARG: wasmBytes must be Uint8Array or ArrayBuffer");
    const mod = await WebAssembly.compile(wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes));
    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) throw new Error(`ERR_CORRUPT: fs_wasm.wasm must have zero imports, found ${imports.length}`);
    const host = new AlienFsWasmHost(mod, await WebAssembly.instantiate(mod, {}), backend, { autoPersist });
    const existing = unpackLoadedRecord(await backend.load());
    if (existing) host._loadImageBytes(existing.bytes, existing.bootId);
    else { const rc = Number(host.e.fs_wasm_init(BigInt(usableBytes))); if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_init(${usableBytes}) failed with ${rc}`); }
    host._syncBootId(true, existing ? "mounted" : "initialized");
    if (autoPersist) await host.persist();
    return host;
  }
  _requireLive() { if (!this.instance || !this.e) throw new Error("ERR_STATE: Wasm instance is destroyed"); }
  _syncBootId(strict = false, label = "") {
    const st = this.status();
    if (st && st.ok && typeof st.boot_id === "number") this.lastBootId = assertSafeU52(st.boot_id, "lastBootId");
    else if (strict) throw new Error(`ERR_STATE: ${label} Wasm store returned invalid status`);
    return st;
  }
  _checkMemSpan(ptr, len, label) {
    if (typeof ptr !== "number" || !Number.isInteger(ptr) || typeof len !== "number" || !Number.isInteger(len) || len < 0) {
      throw new Error(`ERR_STATE: ${label} invalid linear-memory span (ptr=${ptr}, len=${len})`);
    }
    const uptr = ptr >>> 0, memLen = this.e.memory.buffer.byteLength;
    if (uptr === 0 || uptr + len > memLen) throw new Error(`ERR_STATE: ${label} out-of-bounds linear memory (ptr=${uptr}, len=${len}, mem=${memLen})`);
    return uptr;
  }
  _allocBytes(bytes) {
    const n = bytes.byteLength, allocLen = n > 0 ? n : 1, rawPtr = this.e.alien_wasm_alloc(allocLen);
    if (typeof rawPtr !== "number" || (rawPtr >>> 0) === 0) throw new Error("ERR_NOMEM: alien_wasm_alloc failed");
    const uptr = rawPtr >>> 0;
    try {
      this._checkMemSpan(uptr, allocLen, "_allocBytes");
      if (n > 0) new Uint8Array(this.e.memory.buffer, uptr, n).set(bytes);
      return uptr;
    } catch (err) { try { this.e.alien_wasm_free(uptr, allocLen); } catch (_) {} throw err; }
  }
  _withBytes(bytes, fn) {
    const ptr = this._allocBytes(bytes);
    try { return fn(ptr); } finally { this.e.alien_wasm_free(ptr, Math.max(1, bytes.byteLength)); }
  }
  _loadImageBytes(bytes, prevBootId = 0) {
    this._requireLive();
    assertSafeU52(bytes.byteLength, "imageBytes.length"); assertSafeU52(prevBootId, "prevBootId");
    if (typeof this.e.fs_wasm_set_prev_boot_id === "function" && prevBootId > 0) {
      const s = Number(this.e.fs_wasm_set_prev_boot_id(BigInt(prevBootId)));
      if (s !== 0) throw new Error(`ERR_ARG: fs_wasm_set_prev_boot_id(${prevBootId}) failed with ${s}`);
    }
    this._withBytes(bytes, (ptr) => {
      const rc = Number(this.e.fs_wasm_load_image(ptr, BigInt(bytes.byteLength)));
      if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_load_image failed with ${rc}`);
    });
  }
  exportImage() {
    this._requireLive();
    const ptr = Number(this.e.fs_wasm_export_image_ptr()), len = Number(this.e.fs_wasm_export_image_len());
    if (len <= 0) throw new Error(`ERR_STATE: exportImage returned invalid span (ptr=${ptr}, len=${len})`);
    return new Uint8Array(this.e.memory.buffer, this._checkMemSpan(ptr, len, "exportImage"), len).slice();
  }
  async persist() {
    const img = this.exportImage();
    if (this.lastBootId <= 0) this._syncBootId();
    await this.backend.save(img, this.lastBootId);
    return img.byteLength;
  }
  async reload() {
    if (this.instance && this.e) this._syncBootId();
    this.instance = this.e = null;
    const saved = unpackLoadedRecord(await this.backend.load());
    if (!saved) throw new Error("ERR_NOT_FOUND: persistence backend holds no saved media image");
    this._bindInstance(await WebAssembly.instantiate(this.wasmModule, {}));
    this._loadImageBytes(saved.bytes, Math.max(this.lastBootId, saved.bootId));
    this.reloadCount += 1;
    const stNow = this._syncBootId();
    if (this.autoPersist) await this.persist();
    return stNow;
  }
  execRawJson(rawJson) {
    this._requireLive();
    if (typeof rawJson !== "string") throw new TypeError("ERR_ARG: rawJson must be a string");
    const bytes = TE.encode(rawJson);
    return this._withBytes(bytes, (ptr) => {
      const rlen = Number(this.e.fs_wasm_cmd(ptr, BigInt(bytes.byteLength)));
      if (rlen < 0) throw new Error(`ERR_STATE: fs_wasm_cmd returned ${rlen}`);
      const rptr = Number(this.e.fs_wasm_resp_ptr()), storedLen = Number(this.e.fs_wasm_resp_len());
      if (storedLen !== rlen) throw new Error(`ERR_STATE: invalid response buffer (ptr=${rptr}, len=${storedLen}, expected=${rlen})`);
      return JSON.parse(TD.decode(new Uint8Array(this.e.memory.buffer, this._checkMemSpan(rptr, rlen, "execRawJson"), rlen).slice()));
    });
  }
  _callJson(req) { return this.execRawJson(JSON.stringify(req)); }
  async _exec(payload, mutates = false, onChangedOnly = false) {
    const res = this._callJson(payload);
    const changed = onChangedOnly
      ? (res && (res.outcome_kind === 2 || res.media_changed === true))
      : (res && (res.ok === true || res.outcome_kind === 2 || res.committed === true || res.media_changed === true));
    if (mutates && this.autoPersist && changed) await this.persist();
    return res;
  }
  async createSpace(opts = {}) {
    const req = { op: "create_space", ...pickOpts(opts, [
      ["s", "name", "name", "space"], ["u", "ownerDom", "owner_dom", 1], ["u", "minCls", "min_cls", 0],
      ["u", "maxBytes", "max_bytes", 65536], ["u", "maxSnapBytes", "max_snap_bytes", 32768], ["u", "maxObjs", "max_objs", 64],
      ["u", "maxSnapshots", "max_snapshots", 4], ["u", "maxCkptBytes", "max_ckpt_bytes", 4096], ["u", "chunkSize", "chunk_size", 4096],
    ]) };
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    if (opts.nowMs !== undefined) req.now_ms = assertSafeU52(opts.nowMs, "nowMs");
    return await this._exec(req, true);
  }
  async put(opts = {}) {
    return await this._exec(spaceReq("put", opts, [
      ["u", "typeBit", "type_bit", 2], ["u", "reqCls", "req_cls", 0], ["u", "reqSinks", "req_sinks", 63],
      ["s", "label", "label", "obj"], ["sa", "tags", "tags"], ["b", "isLog", "is_log", false], ["s", "payload", "payload", ""],
    ]), true);
  }
  read(opts = {}) { return this._callJson(spaceReq("read", opts, [["r", "objId", "obj_id"]])); }
  query(opts = {}) {
    return this._callJson(spaceReq("query", opts, [
      ["s", "tag", "tag", ""], ["s", "labelPrefix", "label_prefix", ""], ["u", "typeMask", "type_mask", 0],
      ["s", "sortBy", "sort_by", "obj_id"], ["u", "limit", "limit", 64], ["u", "offset", "offset", 0],
    ]));
  }
  async snapshot(opts = {}) { return await this._exec(spaceReq("snapshot", opts, [["s", "name", "name", "snap-1"]]), true); }
  async logAppend(opts = {}) { return await this._exec(spaceReq("log_append", opts, [["r", "objId", "obj_id"], ["s", "entry", "entry", ""]]), true, true); }
  async logFlush(opts = {}) { return await this._exec(spaceReq("log_flush", opts, [["r", "objId", "obj_id"]]), true); }
  logRead(opts = {}) { return this._callJson(spaceReq("log_read", opts, [["r", "objId", "obj_id"], ["u", "startOff", "start_off", 0], ["u", "maxBytes", "max_bytes", 4096]])); }
  async compact() { return await this._exec({ op: "compact" }, true); }
  compatRead(opts = {}) { return this._callJson(spaceReq("compat_read", opts, [["s", "path", "path", ""]])); }
  shellStatus(cmd = "ps") { return this._callJson({ op: "shell_status", cmd: optStr(cmd, "cmd", "ps") }); }
  status(nowMs) { return this._callJson(nowMs !== undefined ? { op: "status", now_ms: assertSafeU52(nowMs, "nowMs") } : { op: "status" }); }
}

// examples/alien_os/web_fs_persist.mjs -- AlienFS T3-Wasm Host Persistence Bridge
//
// Implements:
//   - Section 3.1 Wasm/JS safe-integer boundary guard (`assertSafeU52`, [0, 2^52 - 1], fail-closed ERR_ARG).
//   - OpfsPersistBackend: Crash-atomic A/B dual-file Origin Private File System persistence
//     (`<fileName>.a` / `<fileName>.b`, 28B header + payload + 4B Castagnoli CRC-32C trailer,
//     single `write()` + `flush()` per `save()`, strict basename validation).
//   - IdbPersistBackend: IndexedDB persistence (`{ image, bootId }`, `durability: "strict"`,
//     `onblocked`, `tx.onabort`, `tx.onerror`, guaranteed `db.close()`).
//   - MemoryPersistBackend: In-memory `{ bytes, bootId }` backend for headless Node v24 E2E testing.
//   - AlienFsWasmHost: Zero-import Wasm32 host binding `fs_wasm.wasm` with monotonic `boot_id`
//     persistence across cold reloads, explicit unsigned linear-memory bounds checks, and `--self-test`.

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { fatal: true });

export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1 (Section 3.1)

const OPFS_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4f, 0x50, 0x46, 0x53, 0x31]); // "AOSOPFS1"
const OPFS_HDR_LEN = 28;
const OPFS_CRC_LEN = 4;
const OPFS_OVERHEAD = OPFS_HDR_LEN + OPFS_CRC_LEN; // 32 bytes
const MAX_OPFS_SLOT_BYTES = 16777216 + OPFS_OVERHEAD; // 16 MiB + 32B frame overhead
const META_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4d, 0x45, 0x54, 0x41, 0x31]); // "AOSMETA1"
const META_FRAME_LEN = 53; // 8 magic + 8 metaGen + 8 bootId + 8 writeGen + 1 flags + 16 uuid + 4 crc32c
const META_FLAG_INTENT = 1;
const META_FLAG_QUARANTINED = 2;
const OPFS_NAME_RE = /^[A-Za-z0-9._-]+$/;
const UUID_HEX_RE = /^[0-9a-f]{32}$/;

// Reflected Castagnoli CRC-32C lookup table (polynomial 0x82F63B78).
const CRC32C_TABLE = (() => {
  const tbl = new Uint32Array(256);
  for (let i = 0; i < 256; i += 1) {
    let c = i;
    for (let k = 0; k < 8; k += 1) {
      c = (c & 1) !== 0 ? (0x82f63b78 ^ (c >>> 1)) >>> 0 : c >>> 1;
    }
    tbl[i] = c >>> 0;
  }
  return tbl;
})();

/**
 * Compute Castagnoli CRC-32C over `bytes[offset .. offset + len)` ("123456789" -> 0xE3069283).
 */
export function crc32c(bytes, offset = 0, len = bytes.byteLength - offset) {
  let c = 0xffffffff;
  const end = offset + len;
  for (let i = offset; i < end; i += 1) {
    c = CRC32C_TABLE[(c ^ bytes[i]) & 0xff] ^ (c >>> 8);
  }
  return (c ^ 0xffffffff) >>> 0;
}

/**
 * Enforce strict Section 3.1 Wasm/JS boundary safe-integer validation.
 * Rejects non-numbers, floats, BigInts, NaN, +/-Infinity, negative values, and values > 2^52 - 1
 * fail-closed with `ERR_ARG` BEFORE crossing into WebAssembly.
 */
function isSafeU52(x) {
  return typeof x === "number" && Number.isSafeInteger(x) && x >= 0 && x <= ACC_MAX_ID;
}

export function assertSafeU52(x, name = "value") {
  if (!isSafeU52(x)) {
    throw new RangeError(
      `ERR_ARG: ${name} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`
    );
  }
  return x;
}

/**
 * Validate an optional safe u52 parameter, returning `defaultVal` when `x === undefined`.
 */
function optSafeU52(x, name, defaultVal) {
  if (x === undefined) return assertSafeU52(defaultVal, name);
  return assertSafeU52(x, name);
}

/**
 * Validate an optional string parameter, rejecting non-strings fail-closed with `ERR_ARG`.
 */
function optStr(x, name, defaultVal) {
  if (x === undefined) return defaultVal;
  if (typeof x !== "string") {
    throw new TypeError(`ERR_ARG: ${name} must be a string, got ${typeof x}`);
  }
  return x;
}

/**
 * Validate an optional boolean parameter, rejecting non-booleans fail-closed with `ERR_ARG`.
 */
function optBool(x, name, defaultVal) {
  if (x === undefined) return defaultVal;
  if (typeof x !== "boolean") {
    throw new TypeError(`ERR_ARG: ${name} must be a boolean, got ${typeof x}`);
  }
  return x;
}

/**
 * Validate an optional array-of-strings parameter, rejecting non-arrays or non-string entries with `ERR_ARG`.
 */
function optStrArray(x, name) {
  if (x === undefined) return [];
  if (!Array.isArray(x) || !x.every((el) => typeof el === "string")) {
    throw new TypeError(`ERR_ARG: ${name} must be an array of strings`);
  }
  return x;
}

/**
 * Encode one OPFS A/B slot frame:
 * `"AOSOPFS1"` (8B) + `u64_le(gen)` (8B) + `u64_le(bootId)` (8B) + `u32_le(payloadLen)` (4B) +
 * `payload` + `u32_le(crc32c)` (4B over header + payload).
 */
function encodeOpfsSlotFrame(payload, gen, bootId) {
  if (payload.byteLength > 0xffffffff) {
    throw new RangeError("ERR_ARG: OPFS payload exceeds 32-bit length field");
  }
  const frame = new Uint8Array(OPFS_OVERHEAD + payload.byteLength);
  frame.set(OPFS_MAGIC, 0);
  const dv = new DataView(frame.buffer, frame.byteOffset, frame.byteLength);
  dv.setBigUint64(8, BigInt(gen), true);
  dv.setBigUint64(16, BigInt(bootId), true);
  dv.setUint32(24, payload.byteLength, true);
  frame.set(payload, OPFS_HDR_LEN);
  const crc = crc32c(frame, 0, OPFS_HDR_LEN + payload.byteLength);
  dv.setUint32(OPFS_HDR_LEN + payload.byteLength, crc, true);
  return frame;
}

/**
 * Decode and verify one OPFS A/B slot frame, returning `{ gen, bootId, bytes }` or `null` if torn/corrupt.
 */
function decodeOpfsSlotFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength < OPFS_OVERHEAD) return null;
  for (let i = 0; i < OPFS_MAGIC.length; i += 1) {
    if (raw[i] !== OPFS_MAGIC[i]) return null;
  }
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  const genBig = dv.getBigUint64(8, true);
  const bootBig = dv.getBigUint64(16, true);
  const payloadLen = dv.getUint32(24, true);
  if (raw.byteLength !== OPFS_OVERHEAD + payloadLen) return null;
  if (genBig < 1n || genBig > BigInt(ACC_MAX_ID) || bootBig > BigInt(ACC_MAX_ID)) return null;
  const expectedCrc = dv.getUint32(OPFS_HDR_LEN + payloadLen, true);
  const actualCrc = crc32c(raw, 0, OPFS_HDR_LEN + payloadLen);
  if (actualCrc !== expectedCrc) return null;
  return {
    gen: Number(genBig),
    bootId: Number(bootBig),
    bytes: raw.slice(OPFS_HDR_LEN, OPFS_HDR_LEN + payloadLen),
  };
}

function uuidHexToBytes16(hex) {
  const out = new Uint8Array(16);
  if (!hex) return out;
  if (typeof hex !== "string" || !UUID_HEX_RE.test(hex)) {
    throw new RangeError("ERR_ARG: storeUuid must be empty or 32 lowercase hex chars");
  }
  for (let i = 0; i < 16; i += 1) {
    out[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16);
  }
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

const AOSB_SLOT_STRIDE = 112; // 100-byte superblock rounded up to the 16-byte desktop program unit
const AOSB_BLOCK = 4096;

/**
 * Extract the embedded 16-byte store_uuid hex from EVERY CRC-valid AOSB superblock slot of both
 * mirror blocks (magic "AOSB" at +0, store_uuid at +72..88, crc32c at +96). Returns "" when none is
 * valid and the sentinel "conflict" when valid slots disagree.
 */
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
  if (seen.size > 1) return "conflict";
  return seen.size === 1 ? [...seen][0] : "";
}

/**
 * Encode one 53-byte CRC-32C desktop metadata/intent sidecar frame ("AOSMETA1").
 */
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
  frame[32] = (intentActive ? META_FLAG_INTENT : 0) | (quarantined ? META_FLAG_QUARANTINED : 0);
  frame.set(uuidHexToBytes16(storeUuid || ""), 33);
  dv.setUint32(49, crc32c(frame, 0, 49), true);
  return frame;
}

/**
 * Decode and verify one 53-byte "AOSMETA1" sidecar frame, returning null if corrupt.
 */
function decodeOpfsMetaFrame(raw) {
  if (!(raw instanceof Uint8Array) || raw.byteLength !== META_FRAME_LEN) return null;
  for (let i = 0; i < META_MAGIC.length; i += 1) {
    if (raw[i] !== META_MAGIC[i]) return null;
  }
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  if (dv.getUint32(49, true) !== crc32c(raw, 0, 49)) return null;
  const metaGen = dv.getBigUint64(8, true);
  const bootId = dv.getBigUint64(16, true);
  const writeGen = dv.getBigUint64(24, true);
  const flags = raw[32];
  if (
    metaGen < 1n ||
    metaGen > BigInt(ACC_MAX_ID) ||
    bootId > BigInt(ACC_MAX_ID) ||
    writeGen > BigInt(ACC_MAX_ID) ||
    (flags & ~3) !== 0
  ) {
    return null;
  }
  return {
    metaGen: Number(metaGen),
    bootId: Number(bootId),
    writeGen: Number(writeGen),
    intentActive: (flags & META_FLAG_INTENT) !== 0,
    quarantined: (flags & META_FLAG_QUARANTINED) !== 0,
    storeUuid: bytes16ToUuidHex(raw.subarray(33, 49)),
  };
}

function validateDesktopWriteOpts(opts, requireClearIntent = false) {
  if (!opts || typeof opts !== "object") {
    throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
  }
  const expectedWriteGen = assertSafeU52(opts.expectedWriteGen ?? 0, "expectedWriteGen");
  const storeUuid = optStr(opts.storeUuid, "storeUuid", "");
  if (storeUuid && !UUID_HEX_RE.test(storeUuid)) {
    throw new RangeError("ERR_ARG: storeUuid must be 32 lowercase hex chars");
  }
  const quarantined = optBool(opts.quarantined, "quarantined", false);
  const clearIntent = requireClearIntent ? optBool(opts.clearIntent, "clearIntent", true) : false;
  return { expectedWriteGen, storeUuid, quarantined, clearIntent };
}

/**
 * Crash-atomic A/B dual-file OPFS persistence adapter (`<fileName>.a` and `<fileName>.b`).
 *
 * Durability note: `SyncAccessHandle.flush()` forces buffered writes to the inactive slot file on
 * disk, which is the strongest synchronous flush exposed to browser Workers. Writing only the
 * inactive slot with a CRC-32C trailer preserves the older intact slot across mid-write power loss.
 * Browsers may still evict origin storage under disk pressure unless `navigator.storage.persist()`
 * has been granted by the user agent.
 */
export class OpfsPersistBackend {
  constructor(fileName = "alienfs-store.img", storageOrOpts = null, maybeOpts = null) {
    if (
      typeof fileName !== "string" ||
      fileName.length === 0 ||
      fileName.length > 200 ||
      fileName === "." ||
      fileName === ".." ||
      !OPFS_NAME_RE.test(fileName)
    ) {
      throw new RangeError(
        "ERR_ARG: OpfsPersistBackend fileName must match /^[A-Za-z0-9._-]+$/ and not be '.' or '..'"
      );
    }
    let storage = storageOrOpts;
    let opts = maybeOpts || {};
    if (
      storageOrOpts &&
      typeof storageOrOpts === "object" &&
      typeof storageOrOpts.getDirectory !== "function" &&
      ("desktopMeta" in storageOrOpts || "storage" in storageOrOpts)
    ) {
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
    this._cachedMeta = { storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false };
  }

  pinActiveSlot(slot, gen) {
    if (slot !== "a" && slot !== "b") {
      throw new RangeError("ERR_ARG: slot must be 'a' or 'b'");
    }
    this._activeSlot = slot;
    this._activeGen = assertSafeU52(gen, "opfsGen");
  }

  getState() {
    return { ...this._cachedMeta, activeSlot: this._activeSlot, activeGen: this._activeGen };
  }

  async close() {
    const errs = [];
    for (const [k, h] of this._heldHandles.entries()) {
      this._heldHandles.delete(k);
      try {
        await h.close();
      } catch (e) {
        errs.push(e);
      }
    }
    if (errs.length > 0) throw errs[0];
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) {
      throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
    }
  }

  /**
   * Honest durability disclaimer for browser OPFS storage.
   */
  durabilityNote() {
    return (
      "OPFS crash-atomic A/B SyncAccessHandle.flush() writes only the inactive slot with CRC-32C " +
      "and flushes once; eviction resistance requires navigator.storage.persist() grant from the browser."
    );
  }

  async requestPersistentStorage() {
    if (!this.storage || typeof this.storage.persist !== "function") {
      this.persistedGranted = false;
      return false;
    }
    this.persistedGranted = Boolean(await this.storage.persist());
    return this.persistedGranted;
  }

  _slotFileName(slot) {
    return `${this.fileName}.${slot}`;
  }

  _metaFileName(slot) {
    return `${this.fileName}.meta.${slot}`;
  }

  async _openSyncHandle(slotName, create) {
    if (this.desktopMeta && this._heldHandles.has(slotName)) {
      return { handle: this._heldHandles.get(slotName), held: true };
    }
    if (!this.storage || typeof this.storage.getDirectory !== "function") {
      throw new Error("ERR_NOSYS: navigator.storage.getDirectory() unavailable");
    }
    const rootDir = await this.storage.getDirectory();
    let fh;
    try {
      fh = await rootDir.getFileHandle(slotName, { create });
    } catch (err) {
      if (!create && err && (err.name === "NotFoundError" || err.code === "ENOENT")) {
        return null;
      }
      throw err;
    }
    if (!fh) return null;
    if (typeof fh.createSyncAccessHandle !== "function") {
      throw new Error("ERR_NOSYS: FileSystemFileHandle.createSyncAccessHandle() requires a Worker");
    }
    let handle;
    try {
      handle = await fh.createSyncAccessHandle();
    } catch (err) {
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

  async _readSlotRaw(slotName, maxBytes) {
    const opened = await this._openSyncHandle(slotName, false);
    if (!opened) return { exists: false, buf: null };
    const { handle, held } = opened;
    let primaryErr = null;
    try {
      const sz = await handle.getSize();
      if (sz > maxBytes) {
        return { exists: true, oversized: true, sz, buf: null };
      }
      if (sz === 0) return { exists: true, buf: new Uint8Array(0) };
      const buf = new Uint8Array(sz);
      const got = await handle.read(buf, { at: 0 });
      if (got !== sz) {
        throw new Error(`ERR_IO: OPFS short read on ${slotName} (${got} != ${sz})`);
      }
      return { exists: true, buf };
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      if (!held) {
        try {
          await handle.close();
        } catch (closeErr) {
          if (!primaryErr) throw closeErr;
        }
      }
    }
  }

  async _writeRawFile(slotName, frame, shouldCommit = null) {
    const opened = await this._openSyncHandle(slotName, true);
    const { handle, held } = opened;
    let primaryErr = null;
    try {
      if (typeof shouldCommit === "function" && shouldCommit() !== true) {
        throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
      }
      if (typeof handle.truncate === "function") {
        await handle.truncate(frame.byteLength);
      }
      if (typeof shouldCommit === "function" && shouldCommit() !== true) {
        throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
      }
      const written = await handle.write(frame, { at: 0 });
      if (written !== frame.byteLength) {
        throw new Error(`ERR_IO: OPFS short write (${written} != ${frame.byteLength})`);
      }
      await handle.flush();
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      if (!held) {
        try {
          await handle.close();
        } catch (closeErr) {
          if (!primaryErr) throw closeErr;
        }
      }
    }
  }

  async _readSlot(slot) {
    const res = await this._readSlotRaw(this._slotFileName(slot), MAX_OPFS_SLOT_BYTES);
    if (res.exists && res.oversized) throw new Error(`ERR_SIZE: OPFS slot ${slot} exceeds ${MAX_OPFS_SLOT_BYTES} B`);
    if (!res.exists || !res.buf || res.buf.byteLength === 0) return null;
    const parsed = decodeOpfsSlotFrame(res.buf);
    if (!parsed) return null;
    return { slot, ...parsed };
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
    const best = valid[0] || null;
    const uuids = new Set(valid.map((v) => v.storeUuid).filter(Boolean));
    // Equal-generation sidecars must agree on EVERY field (identity, writeGen, bootId, intent and quarantine flags).
    const conflict =
      uuids.size > 1 ||
      (valid.length === 2 && valid[0].metaGen === valid[1].metaGen &&
        (valid[0].writeGen !== valid[1].writeGen || valid[0].storeUuid !== valid[1].storeUuid || valid[0].bootId !== valid[1].bootId ||
          Boolean(valid[0].intentActive) !== Boolean(valid[1].intentActive) || Boolean(valid[0].quarantined) !== Boolean(valid[1].quarantined)));
    const maxBootId = Math.max(0, ...valid.map((v) => v.bootId));
    return { best, anyExists, conflict, maxBootId };
  }

  async _writeMetaSlot(metaObj, writeBoth = false, shouldCommit = null) {
    const slots = writeBoth
      ? [this._activeMetaSlot === "a" ? "b" : "a", this._activeMetaSlot === "a" ? "a" : "b"]
      : [this._activeMetaSlot === "a" ? "b" : "a"];
    for (const targetSlot of slots) {
      const nextMetaGen = assertSafeU52(this._activeMetaGen + 1, "metaGen");
      const frame = encodeOpfsMetaFrame({ ...metaObj, metaGen: nextMetaGen });
      await this._writeRawFile(this._metaFileName(targetSlot), frame, shouldCommit);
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
    const curGen = scanned.best ? scanned.best.writeGen : 0;
    const curUuid = scanned.best ? scanned.best.storeUuid : "";
    if (scanned.conflict) throw new Error("ERR_CORRUPT: conflicting OPFS metadata sidecars");
    if (scanned.anyExists && !scanned.best) throw new Error("ERR_CORRUPT: OPFS metadata sidecars exist but none is valid (never treated as generation 0)");
    if (curGen !== expectedWriteGen) {
      throw new Error(`ERR_CAS: OPFS writeGen mismatch (expected ${expectedWriteGen}, found ${curGen})`);
    }
    if (curUuid && curUuid !== storeUuid) {
      throw new Error(`ERR_CAS: OPFS storeUuid mismatch (initialized store requires exact storeUuid)`);
    }
    if (scanned.best) {
      this._activeMetaSlot = scanned.best.slot;
      this._activeMetaGen = scanned.best.metaGen;
    }
    return scanned.best;
  }

  async beginWriteIntent({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("beginWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    const effBid = Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId);
    await this._writeMetaSlot({
      bootId: effBid,
      writeGen: nextWg,
      intentActive: true,
      quarantined: prev ? prev.quarantined : false,
      storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    });
    return { writeGen: nextWg };
  }

  async clearWriteIntent({ expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }) {
    this._requireDesktopMeta("clearWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
    if (typeof shouldCommit === "function" && shouldCommit() !== true) {
      throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
    }
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    const effBid = Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId);
    await this._writeMetaSlot({
      bootId: effBid,
      writeGen: nextWg,
      intentActive: false,
      quarantined: prev ? prev.quarantined : false,
      storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
    }, false, shouldCommit);
    return { writeGen: nextWg };
  }

  async markQuarantined({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("markQuarantined");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    const effBid = Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId);
    await this._writeMetaSlot(
      {
        bootId: effBid,
        writeGen: nextWg,
        intentActive: true,
        quarantined: true,
        storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
      },
      true
    );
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
        if (r.oversized) {
          return { status: "corrupt", detail: `OPFS slot ${slot} exceeds MAX_OPFS_SLOT_BYTES` };
        }
        if (!r.buf || r.buf.byteLength === 0) continue;
        const parsed = decodeOpfsSlotFrame(r.buf);
        if (parsed) {
          const embUuid = extractEmbeddedStoreUuid(parsed.bytes);
          if (embUuid === "conflict") return { status: "corrupt", detail: `OPFS slot ${slot} has conflicting AOSB store_uuid` };
          candidates.push({ slot, gen: parsed.gen, bootId: parsed.bootId, bytes: parsed.bytes, storeUuid: embUuid });
        }
      }
      const metaScan = await this._scanMetaSlots();
      if (!anyImgExists && !metaScan.anyExists) {
        return { status: "absent" };
      }
      if (candidates.length === 0) {
        return { status: "corrupt", detail: "OPFS slot files exist but none passed CRC-32C" };
      }
      if (metaScan.anyExists && !metaScan.best) {
        return { status: "corrupt", detail: "OPFS metadata sidecar files exist but none passed CRC-32C" };
      }
      if (metaScan.conflict) {
        return { status: "corrupt", detail: "OPFS metadata sidecars disagree at equal generation or on storeUuid" };
      }
      if (candidates.length === 2 && candidates[0].gen === candidates[1].gen) {
        return { status: "corrupt", detail: "OPFS slots carry equal generation" };
      }
      candidates.sort((x, y) => y.gen - x.gen);
      const uuids = new Set(candidates.map((c) => c.storeUuid).filter(Boolean));
      if (uuids.size > 1) {
        return { status: "corrupt", detail: "conflicting embedded store_uuid across OPFS slots" };
      }
      const embUuid = uuids.size === 1 ? [...uuids][0] : "";
      const metaUuid = metaScan.best ? metaScan.best.storeUuid : "";
      if (metaUuid && embUuid && metaUuid !== embUuid) {
        return { status: "corrupt", detail: "OPFS metadata storeUuid disagrees with embedded superblock" };
      }
      this._activeSlot = candidates[0].slot;
      this._activeGen = candidates[0].gen;
      if (metaScan.best) {
        this._activeMetaSlot = metaScan.best.slot;
        this._activeMetaGen = metaScan.best.metaGen;
      }
      const highestBootId = Math.max(0, ...candidates.map((c) => c.bootId), metaScan.maxBootId);
      const meta = {
        storeUuid: metaUuid || embUuid,
        writeGen: metaScan.best ? metaScan.best.writeGen : 0,
        highestBootId,
        intentActive: metaScan.best ? metaScan.best.intentActive : false,
        quarantined: metaScan.best ? metaScan.best.quarantined : false,
      };
      this._cachedMeta = { ...meta };
      return { status: "ok", candidates, meta };
    } catch (err) {
      if (String(err && err.message).includes("ERR_BUSY") || String(err && err.message).includes("ERR_NOSYS")) {
        throw err;
      }
      return { status: "io_error", detail: String(err && err.message ? err.message : err) };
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
      try {
        await rootDir.removeEntry(name);
      } catch (err) {
        if (!(err && (err.name === "NotFoundError" || err.code === "ENOENT"))) failed.push(name);
      }
    }
    if (failed.length > 0) throw new Error(`ERR_IO: partial OPFS store deletion (${failed.join(", ")})`);
    this._activeSlot = null;
    this._activeGen = 0;
    this._activeMetaSlot = null;
    this._activeMetaGen = 0;
    this._cachedMeta = { storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false };
  }

  async _scanSlots() {
    let best = null;
    let ioErr = null;
    for (const slot of ["a", "b"]) {
      try {
        const rec = await this._readSlot(slot);
        if (rec && (!best || rec.gen > best.gen)) {
          best = rec;
        }
      } catch (err) {
        if (String(err && err.message).includes("ERR_NOSYS")) {
          throw err;
        }
        if (!ioErr) ioErr = err;
      }
    }
    if (best) {
      this._activeSlot = best.slot;
      this._activeGen = best.gen;
      return best;
    }
    if (ioErr) throw ioErr;
    return null;
  }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) {
      throw new TypeError("ERR_ARG: OpfsPersistBackend.save expects Uint8Array");
    }
    assertSafeU52(bootId, "bootId");
    if (bytes.byteLength + OPFS_OVERHEAD > MAX_OPFS_SLOT_BYTES) {
      throw new RangeError(`ERR_SIZE: image exceeds ${MAX_OPFS_SLOT_BYTES - OPFS_OVERHEAD} B OPFS slot limit`);
    }
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid);
      if (prev && prev.quarantined && !v.quarantined) {
        throw new Error("ERR_STATE: cannot clear durable quarantine flag via save");
      }
      const effBid = Math.max(bootId, prev ? prev.bootId : 0, this._cachedMeta.highestBootId);
      const nextGen = assertSafeU52(this._activeGen + 1, "opfsGen");
      const targetSlot = this._activeSlot === "a" ? "b" : "a";
      const frame = encodeOpfsSlotFrame(bytes, nextGen, effBid);
      await this._writeRawFile(this._slotFileName(targetSlot), frame);
      this._activeSlot = targetSlot;
      this._activeGen = nextGen;
      this.saveCount += 1;
      this.flushCount += 1;
      const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
      await this._writeMetaSlot({
        bootId: effBid,
        writeGen: nextWg,
        intentActive: !v.clearIntent,
        quarantined: v.quarantined || Boolean(prev && prev.quarantined),
        storeUuid: v.storeUuid || (prev ? prev.storeUuid : ""),
      });
      return { writeGen: nextWg, slot: targetSlot, gen: nextGen };
    }
    if (this._activeSlot === null) {
      try {
        await this._scanSlots();
      } catch (err) {
        if (String(err && err.message).includes("ERR_NOSYS")) throw err;
      }
    }
    const nextGen = assertSafeU52(this._activeGen + 1, "opfsGen");
    const targetSlot = this._activeSlot === "a" ? "b" : "a";
    const frame = encodeOpfsSlotFrame(bytes, nextGen, bootId);
    await this._writeRawFile(this._slotFileName(targetSlot), frame);
    this._activeSlot = targetSlot;
    this._activeGen = nextGen;
    this.saveCount += 1;
    this.flushCount += 1;
  }

  async flush() {
    if (!this._activeSlot) return;
    const opened = await this._openSyncHandle(this._slotFileName(this._activeSlot), false);
    if (!opened) return;
    const { handle, held } = opened;
    let primaryErr = null;
    try {
      await handle.flush();
      this.flushCount += 1;
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      if (!held) {
        try {
          await handle.close();
        } catch (closeErr) {
          if (!primaryErr) throw closeErr;
        }
      }
    }
  }

  async load() {
    const best = await this._scanSlots();
    if (!best) return null;
    return { bytes: best.bytes, bootId: best.bootId };
  }
}

/**
 * IndexedDB persistence adapter storing `{ image, bootId }` with strict transaction durability:
 * `db.transaction([storeName], "readwrite", { durability: "strict" })`.
 */
export class IdbPersistBackend {
  constructor(opts = {}) {
    this.dbName = opts.dbName || "alienfs-persist";
    this.storeName = opts.storeName || "images";
    this.key = opts.key || "primary";
    this.idb = opts.indexedDB || (typeof indexedDB !== "undefined" ? indexedDB : null);
    this.desktopMeta = Boolean(opts.desktopMeta);
    this.saveCount = 0;
    this.flushCount = 0;
    this._cachedMeta = { storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false };
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) {
      throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
    }
  }

  getState() {
    return { ...this._cachedMeta };
  }

  async close() {}

  async _openDb() {
    if (!this.idb || typeof this.idb.open !== "function") {
      throw new Error("ERR_NOSYS: indexedDB.open() unavailable");
    }
    return await new Promise((resolve, reject) => {
      const req = this.idb.open(this.dbName, 1);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains(this.storeName)) {
          db.createObjectStore(this.storeName);
        }
      };
      req.onblocked = () => reject(new Error("ERR_BUSY: indexedDB open blocked by another connection"));
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error || new Error("ERR_IO: indexedDB open failed"));
    });
  }

  async _casMutate(expectedWriteGen, storeUuid, buildNext) {
    const db = await this._openDb();
    let primaryErr = null;
    let nextRec = null;
    try {
      await new Promise((resolve, reject) => {
        const tx = db.transaction([this.storeName], "readwrite", { durability: "strict" });
        const store = tx.objectStore(this.storeName);
        let settled = false;
        const done = (fn, arg) => {
          if (settled) return;
          settled = true;
          fn(arg);
        };
        tx.oncomplete = () => done(resolve);
        tx.onerror = () => done(reject, tx.error || new Error("ERR_IO: IDB strict tx error"));
        tx.onabort = () => done(reject, tx.error || new Error("ERR_IO: IDB strict tx aborted"));
        const getReq = store.get(this.key);
        getReq.onerror = () => done(reject, getReq.error || new Error("ERR_IO: IDB get failed"));
        getReq.onsuccess = () => {
          const cur = getReq.result || null;
          if (cur && cur.writeGen !== undefined && !isSafeU52(cur.writeGen)) {
            try { tx.abort(); } catch (_) {}
            return done(reject, new Error("ERR_CORRUPT: IDB record carries an invalid writeGen (never treated as generation 0)"));
          }
          if (cur && cur.bootId !== undefined && !isSafeU52(cur.bootId)) {
            try { tx.abort(); } catch (_) {}
            return done(reject, new Error("ERR_CORRUPT: IDB record carries an invalid bootId"));
          }
          const curWg = cur && typeof cur.writeGen === "number" ? cur.writeGen : 0;
          const curUuid = cur && typeof cur.storeUuid === "string" ? cur.storeUuid : "";
          if (curWg !== expectedWriteGen) {
            try { tx.abort(); } catch (_) {}
            return done(reject, new Error(`ERR_CAS: IDB writeGen mismatch (expected ${expectedWriteGen}, found ${curWg})`));
          }
          if (curUuid && curUuid !== storeUuid) {
            try { tx.abort(); } catch (_) {}
            return done(reject, new Error("ERR_CAS: IDB storeUuid mismatch (initialized store requires exact storeUuid)"));
          }
          if (!Number.isSafeInteger(curWg) || curWg < 0 || curWg + 1 > ACC_MAX_ID) {
            try { tx.abort(); } catch (_) {}
            return done(reject, new Error("ERR_LIMIT: IDB writeGen out of range"));
          }
          try {
            nextRec = buildNext(cur, curWg + 1, curUuid);
          } catch (err) {
            try { tx.abort(); } catch (_) {}
            return done(reject, err);
          }
          const putReq = store.put(nextRec, this.key);
          if (putReq && typeof putReq === "object") {
            putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
          }
        };
      });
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
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      try {
        if (typeof db.close === "function") db.close();
      } catch (closeErr) {
        if (!primaryErr) throw closeErr;
      }
    }
  }

  async beginWriteIntent({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("beginWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    return await this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => ({
      image: cur && cur.image ? cur.image : new Uint8Array(0),
      bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0),
      storeUuid: v.storeUuid || curUuid,
      writeGen: nextWg,
      quarantined: Boolean(cur && cur.quarantined),
      intentActive: true,
    }));
  }

  async clearWriteIntent({ expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }) {
    this._requireDesktopMeta("clearWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    return await this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => {
      if (typeof shouldCommit === "function" && shouldCommit() !== true) {
        throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
      }
      return {
        image: cur && cur.image ? cur.image : new Uint8Array(0),
        bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0),
        storeUuid: v.storeUuid || curUuid,
        writeGen: nextWg,
        quarantined: Boolean(cur && cur.quarantined),
        intentActive: false,
      };
    });
  }

  async markQuarantined({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("markQuarantined");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    return await this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => ({
      image: cur && cur.image ? cur.image : new Uint8Array(0),
      bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0),
      storeUuid: v.storeUuid || curUuid,
      writeGen: nextWg,
      quarantined: true,
      intentActive: true,
    }));
  }

  async deleteStore() {
    this._requireDesktopMeta("deleteStore");
    const db = await this._openDb();
    let primaryErr = null;
    try {
      await new Promise((resolve, reject) => {
        const tx = db.transaction([this.storeName], "readwrite", { durability: "strict" });
        const store = tx.objectStore(this.storeName);
        tx.oncomplete = () => resolve();
        tx.onerror = () => reject(tx.error || new Error("ERR_IO: IDB delete tx error"));
        tx.onabort = () => reject(tx.error || new Error("ERR_IO: IDB delete tx aborted"));
        store.delete(this.key);
      });
      this._cachedMeta = { storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false };
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      try {
        if (typeof db.close === "function") db.close();
      } catch (closeErr) {
        if (!primaryErr) throw closeErr;
      }
    }
  }

  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    try {
      const db = await this._openDb();
      let primaryErr = null;
      try {
        const val = await new Promise((resolve, reject) => {
          const tx = db.transaction([this.storeName], "readonly");
          const store = tx.objectStore(this.storeName);
          tx.onerror = () => reject(tx.error || new Error("ERR_IO: IDB readonly tx error"));
          tx.onabort = () => reject(tx.error || new Error("ERR_IO: IDB readonly tx aborted"));
          const req = store.get(this.key);
          req.onsuccess = () => resolve(req.result || null);
          req.onerror = () => reject(req.error || new Error("ERR_IO: IDB read failed"));
        });
        if (!val) return { status: "absent" };
        const rawImg = val instanceof Uint8Array ? val : val instanceof ArrayBuffer ? new Uint8Array(val) : val.image;
        const bytes = rawImg instanceof Uint8Array ? rawImg.slice() : rawImg instanceof ArrayBuffer ? new Uint8Array(rawImg).slice() : null;
        if (!bytes || bytes.byteLength === 0) {
          return { status: "corrupt", detail: "IDB record has empty or invalid image" };
        }
        if (val.bootId !== undefined && !isSafeU52(val.bootId)) {
          return { status: "corrupt", detail: "IDB record carries an invalid bootId" };
        }
        if (val.writeGen !== undefined && !isSafeU52(val.writeGen)) {
          return { status: "corrupt", detail: "IDB record carries an invalid writeGen" };
        }
        const bid = val.bootId === undefined ? 0 : val.bootId;
        const wg = val.writeGen === undefined ? 0 : val.writeGen;
        const embUuid = extractEmbeddedStoreUuid(bytes);
        if (embUuid === "conflict") return { status: "corrupt", detail: "IDB image has conflicting AOSB store_uuid" };
        const recUuid = typeof val.storeUuid === "string" ? val.storeUuid : "";
        if (recUuid && embUuid && recUuid !== embUuid) {
          return { status: "corrupt", detail: "IDB storeUuid disagrees with embedded superblock" };
        }
        const meta = {
          storeUuid: recUuid || embUuid,
          writeGen: wg,
          highestBootId: bid,
          intentActive: Boolean(val.intentActive),
          quarantined: Boolean(val.quarantined),
        };
        this._cachedMeta = { ...meta };
        return { status: "ok", candidates: [{ bytes, bootId: bid, writeGen: wg, storeUuid: meta.storeUuid }], meta };
      } catch (err) {
        primaryErr = err;
        throw err;
      } finally {
        try {
          if (typeof db.close === "function") db.close();
        } catch (closeErr) {
          if (!primaryErr) throw closeErr;
        }
      }
    } catch (err) {
      if (String(err && err.message).includes("ERR_BUSY") || String(err && err.message).includes("ERR_NOSYS")) {
        throw err;
      }
      return { status: "io_error", detail: String(err && err.message ? err.message : err) };
    }
  }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) {
      throw new TypeError("ERR_ARG: IdbPersistBackend.save expects Uint8Array");
    }
    assertSafeU52(bootId, "bootId");
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      return await this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, nextWg, curUuid) => {
        if (cur && cur.quarantined && !v.quarantined) {
          throw new Error("ERR_STATE: cannot clear durable quarantine flag via save");
        }
        return {
          image: bytes.slice(),
          bootId: Math.max(bootId, cur && typeof cur.bootId === "number" ? cur.bootId : 0, this._cachedMeta.highestBootId),
          storeUuid: v.storeUuid || curUuid,
          writeGen: nextWg,
          quarantined: v.quarantined || Boolean(cur && cur.quarantined),
          intentActive: !v.clearIntent,
        };
      });
    }
    const db = await this._openDb();
    let primaryErr = null;
    try {
      await new Promise((resolve, reject) => {
        const tx = db.transaction([this.storeName], "readwrite", { durability: "strict" });
        const store = tx.objectStore(this.storeName);
        let settled = false;
        const done = (fn, arg) => {
          if (settled) return;
          settled = true;
          fn(arg);
        };
        tx.oncomplete = () => done(resolve);
        tx.onerror = () => done(reject, tx.error || new Error("ERR_IO: IDB strict tx error"));
        tx.onabort = () => done(reject, tx.error || new Error("ERR_IO: IDB strict tx aborted"));
        const putReq = store.put({ image: bytes.slice(), bootId }, this.key);
        if (putReq && typeof putReq === "object") {
          putReq.onerror = () => done(reject, putReq.error || new Error("ERR_IO: IDB put failed"));
        }
      });
      this.saveCount += 1;
      this.flushCount += 1;
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      try {
        if (typeof db.close === "function") db.close();
      } catch (closeErr) {
        if (!primaryErr) throw closeErr;
      }
    }
  }

  async flush() {
    // IndexedDB durability: "strict" commits durably on tx.oncomplete inside save().
  }

  async load() {
    const db = await this._openDb();
    let primaryErr = null;
    try {
      return await new Promise((resolve, reject) => {
        const tx = db.transaction([this.storeName], "readonly");
        const store = tx.objectStore(this.storeName);
        let settled = false;
        const done = (fn, arg) => {
          if (settled) return;
          settled = true;
          fn(arg);
        };
        tx.onerror = () => done(reject, tx.error || new Error("ERR_IO: IDB readonly tx error"));
        tx.onabort = () => done(reject, tx.error || new Error("ERR_IO: IDB readonly tx aborted"));
        const req = store.get(this.key);
        req.onsuccess = () => {
          const val = req.result;
          if (!val) return done(resolve, null);
          if (val instanceof Uint8Array) return done(resolve, { bytes: val.slice(), bootId: 0 });
          if (val instanceof ArrayBuffer) return done(resolve, { bytes: new Uint8Array(val).slice(), bootId: 0 });
          if (val && typeof val === "object") {
            const rawImg = val.image;
            const bid = val.bootId === undefined ? 0 : val.bootId;
            try {
              assertSafeU52(bid, "bootId");
            } catch (e) {
              return done(reject, new Error(`ERR_CORRUPT: invalid IDB bootId (${e.message})`));
            }
            if (rawImg instanceof Uint8Array) return done(resolve, { bytes: rawImg.slice(), bootId: bid });
            if (rawImg instanceof ArrayBuffer) {
              return done(resolve, { bytes: new Uint8Array(rawImg).slice(), bootId: bid });
            }
          }
          done(reject, new Error("ERR_CORRUPT: unexpected IDB image value type"));
        };
        req.onerror = () => done(reject, req.error || new Error("ERR_IO: IDB read failed"));
      });
    } catch (err) {
      primaryErr = err;
      throw err;
    } finally {
      try {
        if (typeof db.close === "function") db.close();
      } catch (closeErr) {
        if (!primaryErr) throw closeErr;
      }
    }
  }
}

/**
 * In-memory `{ bytes, bootId }` persistence backend for headless Node v24 E2E verification.
 */
export class MemoryPersistBackend {
  constructor(opts = {}) {
    this._record = null;
    this.desktopMeta = Boolean(opts.desktopMeta);
    this.saveCount = 0;
    this.flushCount = 0;
  }

  _requireDesktopMeta(op) {
    if (!this.desktopMeta) {
      throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`);
    }
  }

  getState() {
    if (!this._record) {
      return { storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false };
    }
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
    if (this._record && this._record.writeGen !== undefined && !isSafeU52(this._record.writeGen)) {
      throw new Error("ERR_CORRUPT: Memory record carries an invalid writeGen");
    }
    if (this._record && this._record.bootId !== undefined && !isSafeU52(this._record.bootId)) {
      throw new Error("ERR_CORRUPT: Memory record carries an invalid bootId");
    }
    const curWg = this._record ? this._record.writeGen || 0 : 0;
    const curUuid = this._record ? this._record.storeUuid || "" : "";
    if (curWg !== expectedWriteGen) {
      throw new Error(`ERR_CAS: Memory writeGen mismatch (expected ${expectedWriteGen}, found ${curWg})`);
    }
    if (curUuid && curUuid !== storeUuid) {
      throw new Error("ERR_CAS: Memory storeUuid mismatch (initialized store requires exact storeUuid)");
    }
  }

  async beginWriteIntent({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("beginWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    this._assertCas(v.expectedWriteGen, v.storeUuid);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._record = {
      bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0),
      bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
      storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
      writeGen: nextWg,
      intentActive: true,
      quarantined: Boolean(this._record && this._record.quarantined),
    };
    this.saveCount += 1;
    this.flushCount += 1;
    return { writeGen: nextWg };
  }

  async clearWriteIntent({ expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null }) {
    this._requireDesktopMeta("clearWriteIntent");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    this._assertCas(v.expectedWriteGen, v.storeUuid);
    if (typeof shouldCommit === "function" && shouldCommit() !== true) {
      throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard");
    }
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._record = {
      bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0),
      bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
      storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
      writeGen: nextWg,
      intentActive: false,
      quarantined: Boolean(this._record && this._record.quarantined),
    };
    this.saveCount += 1;
    this.flushCount += 1;
    return { writeGen: nextWg };
  }

  async markQuarantined({ expectedWriteGen, storeUuid, bootId = 0 }) {
    this._requireDesktopMeta("markQuarantined");
    const v = validateDesktopWriteOpts({ expectedWriteGen, storeUuid });
    assertSafeU52(bootId, "bootId");
    this._assertCas(v.expectedWriteGen, v.storeUuid);
    const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._record = {
      bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0),
      bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
      storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
      writeGen: nextWg,
      intentActive: true,
      quarantined: true,
    };
    this.saveCount += 1;
    this.flushCount += 1;
    return { writeGen: nextWg };
  }

  async loadCandidates() {
    this._requireDesktopMeta("loadCandidates");
    if (!this._record) return { status: "absent" };
    if (!this._record.bytes || this._record.bytes.byteLength === 0) {
      return { status: "corrupt", detail: "Memory record has empty image" };
    }
    if (this._record.bootId !== undefined && !isSafeU52(this._record.bootId)) {
      return { status: "corrupt", detail: "Memory record carries an invalid bootId" };
    }
    if (this._record.writeGen !== undefined && !isSafeU52(this._record.writeGen)) {
      return { status: "corrupt", detail: "Memory record carries an invalid writeGen" };
    }
    const embUuid = extractEmbeddedStoreUuid(this._record.bytes);
    if (embUuid === "conflict") return { status: "corrupt", detail: "Memory image has conflicting AOSB store_uuid" };
    const recUuid = this._record.storeUuid || "";
    if (recUuid && embUuid && recUuid !== embUuid) {
      return { status: "corrupt", detail: "Memory storeUuid disagrees with embedded superblock" };
    }
    const meta = {
      storeUuid: recUuid || embUuid,
      writeGen: this._record.writeGen || 0,
      highestBootId: this._record.bootId || 0,
      intentActive: Boolean(this._record.intentActive),
      quarantined: Boolean(this._record.quarantined),
    };
    return {
      status: "ok",
      candidates: [{ bytes: this._record.bytes.slice(), bootId: this._record.bootId, writeGen: meta.writeGen, storeUuid: meta.storeUuid }],
      meta,
    };
  }

  async deleteStore() {
    this._requireDesktopMeta("deleteStore");
    this._record = null;
  }

  async save(bytes, bootId = 0, desktopOpts = undefined) {
    if (!(bytes instanceof Uint8Array)) {
      throw new TypeError("ERR_ARG: MemoryPersistBackend.save expects Uint8Array");
    }
    assertSafeU52(bootId, "bootId");
    if (this.desktopMeta) {
      const v = validateDesktopWriteOpts(desktopOpts, true);
      this._assertCas(v.expectedWriteGen, v.storeUuid);
      if (this._record && this._record.quarantined && !v.quarantined) {
        throw new Error("ERR_STATE: cannot clear durable quarantine flag via save");
      }
      const nextWg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
      this._record = {
        bytes: bytes.slice(),
        bootId: Math.max(bootId, this._record ? this._record.bootId : 0),
        storeUuid: v.storeUuid || (this._record ? this._record.storeUuid : ""),
        writeGen: nextWg,
        intentActive: !v.clearIntent,
        quarantined: v.quarantined || Boolean(this._record && this._record.quarantined),
      };
      this.saveCount += 1;
      this.flushCount += 1;
      return { writeGen: nextWg };
    }
    this._record = { bytes: bytes.slice(), bootId };
    this.saveCount += 1;
    this.flushCount += 1;
  }

  async flush() {
    // save() already commits atomically.
  }

  async load() {
    if (!this._record) return null;
    return { bytes: this._record.bytes.slice(), bootId: this._record.bootId };
  }

  clear() {
    this._record = null;
  }
}

/**
 * Normalize a loaded backend record (`{ bytes, bootId }` or legacy `Uint8Array`) or return `null`.
 */
function unpackLoadedRecord(loaded) {
  if (!loaded) return null;
  if (loaded instanceof Uint8Array) {
    return loaded.byteLength > 0 ? { bytes: loaded, bootId: 0 } : null;
  }
  if (typeof loaded === "object" && loaded.bytes instanceof Uint8Array) {
    if (loaded.bytes.byteLength === 0) return null;
    return {
      bytes: loaded.bytes,
      bootId: loaded.bootId === undefined ? 0 : assertSafeU52(loaded.bootId, "bootId"),
    };
  }
  throw new Error("ERR_CORRUPT: persistence backend load() returned unexpected record shape");
}

/**
 * Zero-import Wasm32 AlienFS host wrapper with strict u52 validation, persistence, and cold reload.
 */
export class AlienFsWasmHost {
  constructor(wasmModule, instance, backend, opts = {}) {
    this.wasmModule = wasmModule;
    this.instance = instance;
    this.e = instance.exports;
    this.backend = backend;
    this.autoPersist = opts.autoPersist !== false;
    this.reloadCount = 0;
    this.lastBootId = 0;
    if (typeof this.e.alien_lib_init === "function") {
      this.e.alien_lib_init();
    }
  }

  /**
   * Compile `fs_wasm.wasm` (verifying zero Wasm imports), instantiate, and mount or format.
   * Restores persisted `bootId` before remounting and persists the updated `bootId` watermark so
   * back-to-back cold page reloads with zero intervening writes remain strictly boot-monotonic.
   */
  static async create({ wasmBytes, backend = new MemoryPersistBackend(), usableBytes = 262144, autoPersist = true }) {
    assertSafeU52(usableBytes, "usableBytes");
    if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) {
      throw new TypeError("ERR_ARG: wasmBytes must be Uint8Array or ArrayBuffer");
    }
    const bytes = wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes);
    const mod = await WebAssembly.compile(bytes);
    const imports = WebAssembly.Module.imports(mod);
    if (imports.length !== 0) {
      throw new Error(`ERR_CORRUPT: fs_wasm.wasm must have zero imports, found ${imports.length}`);
    }
    const inst = await WebAssembly.instantiate(mod, {});
    const host = new AlienFsWasmHost(mod, inst, backend, { autoPersist });
    const existing = unpackLoadedRecord(await backend.load());
    if (existing) {
      host._loadImageBytes(existing.bytes, existing.bootId);
      const stNow = host.status();
      if (!stNow || !stNow.ok || typeof stNow.boot_id !== "number") {
        throw new Error("ERR_STATE: mounted Wasm store returned invalid status");
      }
      host.lastBootId = assertSafeU52(stNow.boot_id, "lastBootId");
      if (autoPersist) {
        await host.persist();
      }
    } else {
      const rc = Number(host.e.fs_wasm_init(BigInt(usableBytes)));
      if (rc !== 0) {
        throw new Error(`ERR_STATE: fs_wasm_init(${usableBytes}) failed with ${rc}`);
      }
      const stNow = host.status();
      if (!stNow || !stNow.ok || typeof stNow.boot_id !== "number") {
        throw new Error("ERR_STATE: initialized Wasm store returned invalid status");
      }
      host.lastBootId = assertSafeU52(stNow.boot_id, "lastBootId");
      if (autoPersist) {
        await host.persist();
      }
    }
    return host;
  }

  _requireLive() {
    if (!this.instance || !this.e) {
      throw new Error("ERR_STATE: Wasm instance is destroyed");
    }
  }

  _checkMemSpan(ptr, len, label) {
    if (
      typeof ptr !== "number" ||
      !Number.isInteger(ptr) ||
      typeof len !== "number" ||
      !Number.isInteger(len) ||
      len < 0
    ) {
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
    if (typeof rawPtr !== "number" || (rawPtr >>> 0) === 0) {
      throw new Error("ERR_NOMEM: alien_wasm_alloc failed");
    }
    const uptr = rawPtr >>> 0;
    try {
      const memLen = this.e.memory.buffer.byteLength;
      if (uptr + allocLen > memLen) {
        throw new Error(`ERR_STATE: _allocBytes out-of-bounds linear memory (ptr=${uptr}, len=${allocLen}, mem=${memLen})`);
      }
      if (n > 0) {
        new Uint8Array(this.e.memory.buffer, uptr, n).set(bytes);
      }
      return uptr;
    } catch (err) {
      try {
        this.e.alien_wasm_free(uptr, allocLen);
      } catch (_) {
        // Preserve original allocation/copy failure.
      }
      throw err;
    }
  }

  _loadImageBytes(bytes, prevBootId = 0) {
    this._requireLive();
    assertSafeU52(bytes.byteLength, "imageBytes.length");
    assertSafeU52(prevBootId, "prevBootId");
    if (typeof this.e.fs_wasm_set_prev_boot_id === "function" && prevBootId > 0) {
      const s = Number(this.e.fs_wasm_set_prev_boot_id(BigInt(prevBootId)));
      if (s !== 0) {
        throw new Error(`ERR_ARG: fs_wasm_set_prev_boot_id(${prevBootId}) failed with ${s}`);
      }
    }
    const ptr = this._allocBytes(bytes);
    try {
      const rc = Number(this.e.fs_wasm_load_image(ptr, BigInt(bytes.byteLength)));
      if (rc !== 0) {
        throw new Error(`ERR_STATE: fs_wasm_load_image failed with ${rc}`);
      }
    } finally {
      this.e.alien_wasm_free(ptr, Math.max(1, bytes.byteLength));
    }
  }

  /**
   * Export current raw SimMedia image bytes from Wasm linear memory with explicit bounds check.
   */
  exportImage() {
    this._requireLive();
    const ptr = Number(this.e.fs_wasm_export_image_ptr());
    const len = Number(this.e.fs_wasm_export_image_len());
    if (len <= 0) {
      throw new Error(`ERR_STATE: exportImage returned invalid span (ptr=${ptr}, len=${len})`);
    }
    const uptr = this._checkMemSpan(ptr, len, "exportImage");
    return new Uint8Array(this.e.memory.buffer, uptr, len).slice();
  }

  /**
   * Export and durably persist current media image + `lastBootId` via one atomic `backend.save()`.
   */
  async persist() {
    const img = this.exportImage();
    let bid = this.lastBootId;
    if (bid <= 0) {
      const st = this.status();
      if (st && st.ok && typeof st.boot_id === "number") {
        bid = assertSafeU52(st.boot_id, "lastBootId");
        this.lastBootId = bid;
      }
    }
    await this.backend.save(img, bid);
    return img.byteLength;
  }

  /**
   * Destroy the current Wasm instance, instantiate a fresh Wasm instance, and cold-remount from
   * persisted backend bytes (proving crash-atomic persistence across full browser/Worker reload).
   */
  async reload() {
    if (this.instance && this.e) {
      const stPrev = this.status();
      if (stPrev && stPrev.ok && typeof stPrev.boot_id === "number") {
        this.lastBootId = assertSafeU52(stPrev.boot_id, "lastBootId");
      }
    }
    this.instance = null;
    this.e = null;
    const saved = unpackLoadedRecord(await this.backend.load());
    if (!saved) {
      throw new Error("ERR_NOT_FOUND: persistence backend holds no saved media image");
    }
    const prevBootId = Math.max(this.lastBootId, saved.bootId);
    const freshInst = await WebAssembly.instantiate(this.wasmModule, {});
    this.instance = freshInst;
    this.e = freshInst.exports;
    if (typeof this.e.alien_lib_init === "function") {
      this.e.alien_lib_init();
    }
    this._loadImageBytes(saved.bytes, prevBootId);
    this.reloadCount += 1;
    const stNow = this.status();
    if (stNow && stNow.ok && typeof stNow.boot_id === "number") {
      this.lastBootId = assertSafeU52(stNow.boot_id, "lastBootId");
    }
    if (this.autoPersist) {
      await this.persist();
    }
    return stNow;
  }

  /**
   * Send a raw JSON string directly to `fs_wasm_cmd` (used by validated helpers and negative tests).
   */
  execRawJson(rawJson) {
    this._requireLive();
    if (typeof rawJson !== "string") {
      throw new TypeError("ERR_ARG: rawJson must be a string");
    }
    const bytes = TE.encode(rawJson);
    const ptr = this._allocBytes(bytes);
    try {
      const rlen = Number(this.e.fs_wasm_cmd(ptr, BigInt(bytes.byteLength)));
      if (rlen < 0) {
        throw new Error(`ERR_STATE: fs_wasm_cmd returned ${rlen}`);
      }
      const rptr = Number(this.e.fs_wasm_resp_ptr());
      const storedLen = Number(this.e.fs_wasm_resp_len());
      if (storedLen !== rlen) {
        throw new Error(`ERR_STATE: invalid response buffer (ptr=${rptr}, len=${storedLen}, expected=${rlen})`);
      }
      const urptr = this._checkMemSpan(rptr, rlen, "execRawJson");
      const out = new Uint8Array(this.e.memory.buffer, urptr, rlen).slice();
      return JSON.parse(TD.decode(out));
    } finally {
      this.e.alien_wasm_free(ptr, Math.max(1, bytes.byteLength));
    }
  }

  async _exec(payload, mutates = false) {
    const res = this.execRawJson(JSON.stringify(payload));
    if (
      mutates &&
      res &&
      this.autoPersist &&
      (res.ok === true || res.outcome_kind === 2 || res.committed === true || res.media_changed === true)
    ) {
      await this.persist();
    }
    return res;
  }

  async createSpace(opts = {}) {
    const req = {
      op: "create_space",
      name: optStr(opts.name, "name", "space"),
      owner_dom: optSafeU52(opts.ownerDom, "ownerDom", 1),
      min_cls: optSafeU52(opts.minCls, "minCls", 0),
      max_bytes: optSafeU52(opts.maxBytes, "maxBytes", 65536),
      max_snap_bytes: optSafeU52(opts.maxSnapBytes, "maxSnapBytes", 32768),
      max_objs: optSafeU52(opts.maxObjs, "maxObjs", 64),
      max_snapshots: optSafeU52(opts.maxSnapshots, "maxSnapshots", 4),
      max_ckpt_bytes: optSafeU52(opts.maxCkptBytes, "maxCkptBytes", 4096),
      chunk_size: optSafeU52(opts.chunkSize, "chunkSize", 4096),
    };
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    if (opts.nowMs !== undefined) req.now_ms = assertSafeU52(opts.nowMs, "nowMs");
    return await this._exec(req, true);
  }

  async put(opts = {}) {
    const req = {
      op: "put",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      type_bit: optSafeU52(opts.typeBit, "typeBit", 2),
      req_cls: optSafeU52(opts.reqCls, "reqCls", 0),
      req_sinks: optSafeU52(opts.reqSinks, "reqSinks", 63),
      label: optStr(opts.label, "label", "obj"),
      tags: optStrArray(opts.tags, "tags"),
      is_log: optBool(opts.isLog, "isLog", false),
      payload: optStr(opts.payload, "payload", ""),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return await this._exec(req, true);
  }

  read(opts = {}) {
    const req = {
      op: "read",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return this.execRawJson(JSON.stringify(req));
  }

  query(opts = {}) {
    const req = {
      op: "query",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      tag: optStr(opts.tag, "tag", ""),
      label_prefix: optStr(opts.labelPrefix, "labelPrefix", ""),
      type_mask: optSafeU52(opts.typeMask, "typeMask", 0),
      sort_by: optStr(opts.sortBy, "sortBy", "obj_id"),
      limit: optSafeU52(opts.limit, "limit", 64),
      offset: optSafeU52(opts.offset, "offset", 0),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return this.execRawJson(JSON.stringify(req));
  }

  async snapshot(opts = {}) {
    const req = {
      op: "snapshot",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      name: optStr(opts.name, "name", "snap-1"),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return await this._exec(req, true);
  }

  async logAppend(opts = {}) {
    const req = {
      op: "log_append",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      entry: optStr(opts.entry, "entry", ""),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    const res = this.execRawJson(JSON.stringify(req));
    if (res && this.autoPersist && (res.outcome_kind === 2 || res.media_changed === true)) {
      await this.persist();
    }
    return res;
  }

  async logFlush(opts = {}) {
    const req = {
      op: "log_flush",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return await this._exec(req, true);
  }

  logRead(opts = {}) {
    const req = {
      op: "log_read",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      obj_id: assertSafeU52(opts.objId, "objId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      start_off: optSafeU52(opts.startOff, "startOff", 0),
      max_bytes: optSafeU52(opts.maxBytes, "maxBytes", 4096),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return this.execRawJson(JSON.stringify(req));
  }

  async compact() {
    return await this._exec({ op: "compact" }, true);
  }

  compatRead(opts = {}) {
    const req = {
      op: "compat_read",
      space_id: assertSafeU52(opts.spaceId, "spaceId"),
      now_ms: optSafeU52(opts.nowMs, "nowMs", 0),
      path: optStr(opts.path, "path", ""),
    };
    if (opts.slot !== undefined) req.slot = assertSafeU52(opts.slot, "slot");
    if (opts.callerDom !== undefined) req.caller_dom = assertSafeU52(opts.callerDom, "callerDom");
    return this.execRawJson(JSON.stringify(req));
  }

  shellStatus(cmd = "ps") {
    return this.execRawJson(JSON.stringify({ op: "shell_status", cmd: optStr(cmd, "cmd", "ps") }));
  }

  status(nowMs) {
    const req = { op: "status" };
    if (nowMs !== undefined) req.now_ms = assertSafeU52(nowMs, "nowMs");
    return this.execRawJson(JSON.stringify(req));
  }
}

// ---------------------------------------------------------------------------
// Mock OPFS & IndexedDB adapter contract & error-path self-checks (headless Node)
// ---------------------------------------------------------------------------

function assertEq(actual, expected, msg) {
  if (actual !== expected) {
    throw new Error(`FAIL: ${msg} (got ${JSON.stringify(actual)}, expected ${JSON.stringify(expected)})`);
  }
}

async function assertRejectsWith(fn, token, msg) {
  let caught = null;
  try {
    await fn();
  } catch (e) {
    caught = e;
  }
  if (!caught || !String(caught.message || caught).includes(token)) {
    throw new Error(`FAIL: ${msg} (expected error containing ${token}, got ${String(caught)})`);
  }
}

function assertThrowsWith(fn, token, msg) {
  let caught = null;
  try {
    fn();
  } catch (e) {
    caught = e;
  }
  if (!caught || !String(caught.message || caught).includes(token)) {
    throw new Error(`FAIL: ${msg} (expected error containing ${token}, got ${String(caught)})`);
  }
}

function makeMockOpfsStorage(opts = {}) {
  const files = new Map();
  const stats = { flushes: 0, closes: 0, writes: 0 };
  const storage = {
    persist: async () => true,
    getDirectory: async () => ({
      getFileHandle: async (name, { create = false } = {}) => {
        if (!files.has(name)) {
          if (!create) {
            const err = new Error(`NotFound: ${name}`);
            err.name = "NotFoundError";
            throw err;
          }
          files.set(name, new Uint8Array(0));
        }
        return {
          createSyncAccessHandle: async () => ({
            truncate: async (sz) => {
              files.set(name, new Uint8Array(sz));
            },
            write: async (src, { at = 0 } = {}) => {
              stats.writes += 1;
              if (opts.shortWrite) return Math.max(0, src.byteLength - 1);
              let cur = files.get(name) || new Uint8Array(0);
              if (at + src.byteLength > cur.byteLength) {
                const next = new Uint8Array(at + src.byteLength);
                next.set(cur);
                cur = next;
              }
              cur.set(src, at);
              files.set(name, cur);
              return src.byteLength;
            },
            flush: async () => {
              stats.flushes += 1;
              if (opts.failFlush) throw new Error("ERR_IO: injected flush failure");
            },
            getSize: async () => (files.get(name) || new Uint8Array(0)).byteLength,
            read: async (dst, { at = 0 } = {}) => {
              const cur = files.get(name) || new Uint8Array(0);
              const slice = cur.subarray(at, at + dst.byteLength);
              dst.set(slice);
              if (opts.shortRead) return Math.max(0, slice.byteLength - 1);
              return slice.byteLength;
            },
            close: async () => {
              stats.closes += 1;
              if (opts.failClose) throw new Error("ERR_IO: injected close failure");
            },
          }),
        };
      },
    }),
  };
  return { storage, files, stats };
}

async function verifyOpfsAndIdbAdapters() {
  // Verify CRC-32C standard test vector.
  assertEq(crc32c(TE.encode("123456789")), 0xe3069283, "crc32c('123456789') == 0xE3069283");

  // 1. Strict fileName validation.
  for (const badName of ["", ".", "..", "a/b", "a\\b", "bad\0name", "space name.img"]) {
    assertThrowsWith(() => new OpfsPersistBackend(badName, null), "ERR_ARG", `OPFS rejects fileName=${JSON.stringify(badName)}`);
  }

  // 2. Crash-atomic A/B OPFS save/load + torn slot B fallback to intact slot A + single flush per save.
  const m1 = makeMockOpfsStorage();
  const opfs = new OpfsPersistBackend("test.img", m1.storage);
  assertEq(await opfs.requestPersistentStorage(), true, "OPFS mock persist()");

  const v1 = new Uint8Array([1, 2, 3, 4, 250, 251]);
  await opfs.save(v1, 101);
  assertEq(opfs.saveCount, 1, "OPFS saveCount == 1");
  assertEq(opfs.flushCount, 1, "OPFS single flush per save");
  assertEq(m1.stats.flushes, 1, "OPFS underlying handle.flush called once");

  const v2 = new Uint8Array([9, 8, 7, 6, 5, 4, 3]);
  await opfs.save(v2, 202);
  assertEq(opfs.saveCount, 2, "OPFS saveCount == 2");
  assertEq(opfs.flushCount, 2, "OPFS flushCount == 2");
  assertEq(m1.files.has("test.img.a"), true, "OPFS slot A exists");
  assertEq(m1.files.has("test.img.b"), true, "OPFS slot B exists");

  const loadedV2 = await opfs.load();
  assertEq(loadedV2.bootId, 202, "OPFS loads newer slot B bootId");
  assertEq(loadedV2.bytes.byteLength, v2.byteLength, "OPFS loads newer slot B len");
  assertEq(loadedV2.bytes[0], 9, "OPFS loads newer slot B byte 0");

  // Simulate torn mid-write corruption in slot B -> fresh backend instance MUST fall back to intact slot A!
  const rawB = m1.files.get("test.img.b").slice();
  rawB[rawB.byteLength - 1] ^= 0xff; // flip CRC byte (torn write)
  m1.files.set("test.img.b", rawB);
  const opfsFresh = new OpfsPersistBackend("test.img", m1.storage);
  const fallbackA = await opfsFresh.load();
  assertEq(fallbackA !== null, true, "OPFS torn slot B falls back to intact slot A");
  assertEq(fallbackA.bootId, 101, "OPFS fallback recovers slot A bootId");
  assertEq(fallbackA.bytes.byteLength, v1.byteLength, "OPFS fallback recovers slot A bytes len");
  assertEq(fallbackA.bytes[5], 251, "OPFS fallback recovers slot A byte 5");

  // 3. OPFS short write (`ERR_IO`), short read (`ERR_IO`), and flush rejection + close cleanup (no masking).
  const mSW = makeMockOpfsStorage({ shortWrite: true });
  await assertRejectsWith(
    () => new OpfsPersistBackend("sw.img", mSW.storage).save(v1, 1),
    "ERR_IO",
    "OPFS short write throws ERR_IO"
  );
  assertEq(mSW.stats.closes >= 1, true, "OPFS short write closes handle");

  const mSR = makeMockOpfsStorage({ shortRead: true });
  mSR.files.set("sr.img.a", encodeOpfsSlotFrame(v1, 1, 77));
  await assertRejectsWith(
    () => new OpfsPersistBackend("sr.img", mSR.storage).load(),
    "ERR_IO",
    "OPFS short read throws ERR_IO"
  );
  assertEq(mSR.stats.closes >= 1, true, "OPFS short read closes handle");

  const mFF = makeMockOpfsStorage({ failFlush: true, failClose: true });
  await assertRejectsWith(
    () => new OpfsPersistBackend("ff.img", mFF.storage).save(v1, 1),
    "injected flush failure",
    "OPFS flush failure is not masked by close() rejection"
  );
  assertEq(mFF.stats.closes, 1, "OPFS flush failure still awaits handle.close()");

  // 4. Missing OPFS / IDB APIs (`ERR_NOSYS`).
  await assertRejectsWith(
    () => new OpfsPersistBackend("none.img", {}).load(),
    "ERR_NOSYS",
    "OPFS missing getDirectory throws ERR_NOSYS"
  );
  await assertRejectsWith(
    () => new IdbPersistBackend({ indexedDB: null }).load(),
    "ERR_NOSYS",
    "IDB missing indexedDB throws ERR_NOSYS"
  );

  // 5. IDB happy path with `{ image, bootId }` + strict durability + error/abort/blocked cleanup.
  let idbStrictSeen = false;
  let idbCloses = 0;
  const idbData = new Map();
  const makeMockIdb = (modeFail = null) => ({
    open: () => {
      const req = {};
      queueMicrotask(() => {
        if (modeFail === "blocked") {
          if (req.onblocked) req.onblocked();
          return;
        }
        req.result = {
          objectStoreNames: { contains: () => true },
          createObjectStore: () => {},
          transaction: (_stores, mode, opts) => {
            if (mode === "readwrite" && opts && opts.durability === "strict") {
              idbStrictSeen = true;
            }
            const tx = {
              error: modeFail ? new Error(`ERR_IO: injected IDB ${modeFail}`) : null,
              objectStore: () => ({
                put: (val, k) => {
                  const preq = {};
                  queueMicrotask(() => {
                    if (modeFail === "tx_error") {
                      if (tx.onerror) tx.onerror();
                    } else if (modeFail === "tx_abort") {
                      if (tx.onabort) tx.onabort();
                    } else {
                      idbData.set(k, val);
                      if (tx.oncomplete) tx.oncomplete();
                    }
                  });
                  return preq;
                },
                get: (k) => {
                  const greq = {};
                  queueMicrotask(() => {
                    if (modeFail === "tx_abort") {
                      if (tx.onabort) tx.onabort();
                      return;
                    }
                    greq.result = idbData.get(k);
                    if (greq.onsuccess) greq.onsuccess();
                  });
                  return greq;
                },
              }),
            };
            return tx;
          },
          close: () => {
            idbCloses += 1;
          },
        };
        if (req.onsuccess) req.onsuccess();
      });
      return req;
    },
  });

  const idb = new IdbPersistBackend({ indexedDB: makeMockIdb(null) });
  await idb.save(v1, 303);
  const backIdb = await idb.load();
  assertEq(idbStrictSeen, true, "IDB strict durability used");
  assertEq(backIdb !== null && backIdb.bootId === 303, true, "IDB persists bootId");
  assertEq(backIdb.bytes.byteLength, v1.byteLength, "IDB roundtrip length");
  assertEq(backIdb.bytes[4], 250, "IDB roundtrip byte 4");

  await assertRejectsWith(
    () => new IdbPersistBackend({ indexedDB: makeMockIdb("blocked") }).load(),
    "ERR_BUSY",
    "IDB onblocked rejects with ERR_BUSY"
  );
  const cBeforeErr = idbCloses;
  await assertRejectsWith(
    () => new IdbPersistBackend({ indexedDB: makeMockIdb("tx_error") }).save(v1, 1),
    "ERR_IO",
    "IDB tx.onerror rejects with ERR_IO"
  );
  assertEq(idbCloses, cBeforeErr + 1, "IDB tx.onerror closes db");

  const cBeforeAbort = idbCloses;
  await assertRejectsWith(
    () => new IdbPersistBackend({ indexedDB: makeMockIdb("tx_abort") }).save(v1, 1),
    "ERR_IO",
    "IDB tx.onabort rejects with ERR_IO"
  );
  assertEq(idbCloses, cBeforeAbort + 1, "IDB tx.onabort closes db");

  const cBeforeReadAbort = idbCloses;
  await assertRejectsWith(
    () => new IdbPersistBackend({ indexedDB: makeMockIdb("tx_abort") }).load(),
    "ERR_IO",
    "IDB readonly tx.onabort rejects with ERR_IO"
  );
  assertEq(idbCloses, cBeforeReadAbort + 1, "IDB readonly tx.onabort closes db");
}

/**
 * Full Node v24 E2E self-test covering all persistence, crash-recovery, HWM taint, UAF/double-free,
 * monotonic clock/boot_id, explicit caller_dom, input validation, and OPFS/IDB negative paths.
 */
async function runSelfTest(wasmPath) {
  const { readFileSync } = await import("node:fs");
  const wasmBytes = readFileSync(wasmPath);
  await verifyOpfsAndIdbAdapters();

  // 1. Negative Section 3.1 safe-integer boundary tests BEFORE touching Wasm.
  const badInts = [-1, -42, NaN, Infinity, -Infinity, 4503599627370496, Number.MAX_SAFE_INTEGER, 1.5, "42", null, undefined, 42n];
  for (const bad of badInts) {
    assertThrowsWith(() => assertSafeU52(bad, "probe"), "ERR_ARG", `assertSafeU52 rejects ${String(bad)}`);
  }
  assertEq(assertSafeU52(0, "zero"), 0, "assertSafeU52(0)");
  assertEq(assertSafeU52(ACC_MAX_ID, "max"), ACC_MAX_ID, "assertSafeU52(ACC_MAX_ID)");

  // 2. Instantiate zero-import Wasm32 guest + format 256 KiB SimMedia store.
  const backend = new MemoryPersistBackend();
  const host = await AlienFsWasmHost.create({ wasmBytes, backend, usableBytes: 262144 });
  const st0 = host.status();
  assertEq(st0.ok, true, "initial status ok");
  assertEq(st0.space_count, 0, "initial space_count == 0");
  assertEq(host.lastBootId, st0.boot_id, "host.lastBootId initialized from status().boot_id");

  // Linear-memory bounds check negative probes + FsCommittedRepairPending (outcome_kind === 2) persist check.
  assertThrowsWith(() => host._checkMemSpan(0, 16, "probe"), "ERR_STATE", "_checkMemSpan rejects null ptr");
  assertThrowsWith(
    () => host._checkMemSpan(host.e.memory.buffer.byteLength - 4, 16, "probe"),
    "ERR_STATE",
    "_checkMemSpan rejects OOB span"
  );
  const savesBeforeKind2 = backend.saveCount;
  const origExecRaw = host.execRawJson.bind(host);
  host.execRawJson = () => ({ ok: false, code: "ERR_STATE", detail: "repair_pending", outcome_kind: 2 });
  try {
    const rKind2 = await host._exec({ op: "put" }, true);
    assertEq(rKind2.outcome_kind, 2, "outcome_kind === 2 propagated");
    assertEq(backend.saveCount, savesBeforeKind2 + 1, "outcome_kind === 2 (FsCommittedRepairPending) triggers persist()");
  } finally {
    host.execRawJson = origExecRaw;
  }

  // 3. Create Space, put objects, read back, query, snapshot, verify outcome_kind & canonical error codes.
  const sp = await host.createSpace({ name: "photos", ownerDom: 3, minCls: 0, chunkSize: 128 });
  assertEq(sp.ok, true, "createSpace ok");
  assertEq(sp.outcome_kind, 0, "createSpace outcome_kind == 0");
  const sid = sp.space_id;

  const p1 = await host.put({
    spaceId: sid,
    nowMs: 100,
    typeBit: 32,
    reqCls: 1,
    label: "sunrise.png",
    tags: ["photo", "fav"],
    payload: "hello-wasm-alienfs-v1",
  });
  assertEq(p1.ok, true, "put sunrise.png ok");
  assertEq(p1.outcome_kind, 0, "put sunrise.png outcome_kind == 0");
  assertEq(p1.conf_cls, 1, "put sunrise.png conf_cls == 1");

  // Duplicate label must return canonical ERR_EXIST + outcome_kind == 1 (NOT ERR_STATE).
  const dup = await host.put({ spaceId: sid, label: "sunrise.png", payload: "dup" });
  assertEq(dup.ok, false, "duplicate label fails");
  assertEq(dup.code, "ERR_EXIST", "duplicate label returns canonical ERR_EXIST");
  assertEq(dup.outcome_kind, 1, "duplicate label outcome_kind == 1 (FsErrClean)");

  const p2 = await host.put({
    spaceId: sid,
    nowMs: 101,
    typeBit: 2,
    reqCls: 0,
    label: "notes.txt",
    tags: ["doc"],
    payload: "persisted-across-reload",
  });
  assertEq(p2.ok, true, "put notes.txt ok");

  const r1 = host.read({ spaceId: sid, objId: p1.obj_id, nowMs: 102 });
  assertEq(r1.ok, true, "read sunrise.png ok");
  assertEq(r1.data, "hello-wasm-alienfs-v1", "read sunrise.png payload");

  const q1 = host.query({ spaceId: sid, nowMs: 103, tag: "fav", limit: 10 });
  assertEq(q1.ok, true, "query tag=fav ok");
  assertEq(q1.total_matched, 1, "query tag=fav total_matched");
  assertEq(q1.rows[0].label, "sunrise.png", "query tag=fav label");

  const sn = await host.snapshot({ spaceId: sid, nowMs: 104, name: "snap-v1" });
  assertEq(sn.ok, true, "snapshot ok");
  assertEq(sn.outcome_kind, 0, "snapshot outcome_kind == 0");
  if (!(sn.snap_id >= 1)) throw new Error("FAIL: snap_id < 1");

  // 4. Hot append-only log create -> append (including auto-seal persist!) -> flush -> read.
  const plog = await host.put({
    spaceId: sid,
    nowMs: 105,
    typeBit: 2,
    reqCls: 0,
    label: "events.log",
    isLog: true,
  });
  assertEq(plog.ok, true, "put events.log ok");
  const la1 = await host.logAppend({ spaceId: sid, objId: plog.obj_id, nowMs: 106, entry: "ev-1:boot" });
  assertEq(la1.ok, true, "logAppend 1 ok");
  assertEq(la1.outcome_kind, 0, "logAppend 1 outcome_kind == 0");
  // Trigger chunk auto-seal (> 128B chunk) and verify automatic persistence without explicit logFlush!
  const savesBeforeAutoSeal = backend.saveCount;
  const bigEntry = "ev-2:autoseal-" + "x".repeat(100);
  const la2 = await host.logAppend({ spaceId: sid, objId: plog.obj_id, nowMs: 107, entry: bigEntry });
  assertEq(la2.ok, true, "logAppend 2 (auto-seal trigger) ok");
  const la3 = await host.logAppend({ spaceId: sid, objId: plog.obj_id, nowMs: 108, entry: "ev-3:post-seal" });
  assertEq(la3.ok, true, "logAppend 3 ok");
  if (!(la2.media_changed || la3.media_changed) || !(backend.saveCount > savesBeforeAutoSeal)) {
    throw new Error("FAIL: logAppend auto-seal did not persist changed media bytes");
  }
  const fl = await host.logFlush({ spaceId: sid, objId: plog.obj_id, nowMs: 109 });
  assertEq(fl.ok, true, "logFlush ok");
  assertEq(fl.outcome_kind, 0, "logFlush outcome_kind == 0");
  const lr0 = host.logRead({ spaceId: sid, objId: plog.obj_id, nowMs: 110, startOff: 0, maxBytes: 128 });
  const lr1 = host.logRead({ spaceId: sid, objId: plog.obj_id, nowMs: 111, startOff: 128, maxBytes: 128 });
  const lr2 = host.logRead({ spaceId: sid, objId: plog.obj_id, nowMs: 112, startOff: 256, maxBytes: 128 });
  assertEq(lr0.ok, true, "logRead chunk 0 ok");
  assertEq(lr1.ok, true, "logRead chunk 1 ok");
  assertEq(lr2.ok, true, "logRead chunk 2 ok");
  const logAll = lr0.data + lr1.data + lr2.data;
  if (!logAll.includes("ev-1:boot") || !logAll.includes("ev-2:autoseal-") || !logAll.includes("ev-3:post-seal")) {
    throw new Error(`FAIL: logRead missing expected entries: ${JSON.stringify(logAll)}`);
  }

  // 5. Read-only os_fs_compat OsDriver trap + HWM provenance taint propagation test!
  // Create a dedicated Space owned by domain 6 (alien-pic) so HWM taint is tested cleanly from hwm=0.
  const spHwm = await host.createSpace({ name: "hwm-test", ownerDom: 6, minCls: 0 });
  assertEq(spHwm.ok, true, "createSpace hwm-test (dom 6) ok");
  const sidHwm = spHwm.space_id;
  const pSec = await host.put({
    spaceId: sidHwm,
    typeBit: 2,
    reqCls: 3, // CLS-SENSITIVE
    reqSinks: 63,
    label: "secret.txt",
    payload: "top-secret-payload",
  });
  assertEq(pSec.ok, true, "put secret.txt (CLS-SENSITIVE) ok");
  assertEq(pSec.conf_cls, 3, "secret.txt conf_cls == 3");

  const crSec = host.compatRead({ spaceId: sidHwm, path: "/secret.txt" });
  assertEq(crSec.ok, true, "compatRead secret.txt ok");
  assertEq(crSec.data, "top-secret-payload", "compatRead secret.txt data");
  assertEq(crSec.ro_write_rejected, true, "compatRead secret.txt ro_write_rejected");

  const pAfterCompat = await host.put({
    spaceId: sidHwm,
    typeBit: 2,
    reqCls: 0,
    reqSinks: 63,
    label: "after_compat.txt",
    payload: "derived-after-compat-read",
  });
  assertEq(pAfterCompat.ok, true, "put after_compat.txt ok");
  assertEq(pAfterCompat.conf_cls, 3, "HWM taint from compatRead clamps after_compat.txt to conf_cls === 3");
  const qHwm = host.query({ spaceId: sidHwm, labelPrefix: "after_compat.txt", limit: 5 });
  assertEq(qHwm.ok, true, "query after_compat.txt ok");
  assertEq(qHwm.rows.length, 1, "query after_compat.txt row count");
  assertEq(qHwm.rows[0].conf_cls, 3, "query confirms after_compat.txt conf_cls === 3");

  // Also test compatRead on photos Space + shellStatus.
  const cr = host.compatRead({ spaceId: sid, path: "/sunrise.png" });
  assertEq(cr.ok, true, "compatRead sunrise.png ok");
  assertEq(cr.data, "hello-wasm-alienfs-v1", "compatRead sunrise.png data");
  assertEq(cr.ro_write_rejected, true, "compatRead sunrise.png ro_write_rejected");

  const sh = host.shellStatus("ps");
  assertEq(sh.ok, true, "shellStatus ok");
  if (typeof sh.output !== "string" || sh.output.length === 0) {
    throw new Error("FAIL: shellStatus output empty");
  }

  // 6. Kernel-authoritative monotonic clock_ms enforcement.
  const stClockHi = host.status(5000);
  assertEq(stClockHi.ok, true, "status(5000) ok");
  assertEq(stClockHi.clock_ms >= 5000, true, "clock_ms advanced to >= 5000");
  const rBack = host.read({ spaceId: sid, objId: p1.obj_id, nowMs: 10 });
  assertEq(rBack.ok, true, "read with backward nowMs still succeeds under kernel clock");
  assertEq(rBack.clock_ms > stClockHi.clock_ms, true, "backward nowMs cannot rewind kernel clock_ms");
  const stClockAfter = host.status(1);
  assertEq(stClockAfter.clock_ms > rBack.clock_ms, true, "kernel clock_ms strictly monotonic on status(1)");

  // 7. Explicit caller_dom & ERR_RIGHTS vs ERR_ARG enforcement.
  const badDomPut = await host.put({ spaceId: sid, callerDom: 6, label: "forged.txt", payload: "x" });
  assertEq(badDomPut.ok, false, "mismatched callerDom fails closed");
  assertEq(badDomPut.code, "ERR_RIGHTS", "mismatched callerDom returns ERR_RIGHTS");
  const unkDomRead = host.read({ spaceId: sid, objId: p1.obj_id, callerDom: 99 });
  assertEq(unkDomRead.ok, false, "unknown callerDom fails closed");
  assertEq(unkDomRead.code, "ERR_RIGHTS", "unknown callerDom returns ERR_RIGHTS");
  const unkSpaceRead = host.read({ spaceId: 999, objId: 1 });
  assertEq(unkSpaceRead.ok, false, "unknown space_id fails closed");
  assertEq(unkSpaceRead.code, "ERR_RIGHTS", "unknown space_id returns ERR_RIGHTS (not ERR_ARG)");
  const nonSupCreate = await host.createSpace({ name: "unauth", callerDom: 6, ownerDom: 6 });
  assertEq(nonSupCreate.ok, false, "non-supervisor createSpace fails closed");
  assertEq(nonSupCreate.code, "ERR_RIGHTS", "non-supervisor createSpace returns ERR_RIGHTS");

  // 8. Negative UAF & double-free test on failed fs_wasm_load_image on a LIVE instance!
  const corruptBuf = new Uint8Array(131072);
  corruptBuf.fill(0x5a);
  const cptr1 = host._allocBytes(corruptBuf);
  let rcCorrupt1;
  try {
    rcCorrupt1 = Number(host.e.fs_wasm_load_image(cptr1, BigInt(corruptBuf.byteLength)));
  } finally {
    host.e.alien_wasm_free(cptr1, corruptBuf.byteLength);
  }
  assertEq(rcCorrupt1, -2, "corrupt fs_wasm_load_image #1 returns -2");
  assertEq(host.status().ok, true, "live status() survives corrupt fs_wasm_load_image #1 (zero UAF)");
  assertEq(host.read({ spaceId: sid, objId: p1.obj_id }).data, "hello-wasm-alienfs-v1", "live read() survives corrupt load #1");

  const cptr2 = host._allocBytes(corruptBuf);
  let rcCorrupt2;
  try {
    rcCorrupt2 = Number(host.e.fs_wasm_load_image(cptr2, BigInt(corruptBuf.byteLength)));
  } finally {
    host.e.alien_wasm_free(cptr2, corruptBuf.byteLength);
  }
  assertEq(rcCorrupt2, -2, "corrupt fs_wasm_load_image #2 returns -2 (zero double-free)");
  assertEq(host.status().ok, true, "live status() survives corrupt fs_wasm_load_image #2");
  assertEq(host.read({ spaceId: sid, objId: p2.obj_id }).data, "persisted-across-reload", "live read() survives corrupt load #2");

  // 9. Compact and persist image (verifying single flush per save: saveCount === flushCount).
  const cp = await host.compact();
  assertEq(cp.ok, true, "compact ok");
  assertEq(cp.outcome_kind, 0, "compact outcome_kind == 0");
  assertEq(backend.saveCount, backend.flushCount, "persist() invokes save() once with zero redundant flush()");
  const bootBefore = host.status().boot_id;

  // 10. FULL WASM INSTANCE DESTROY + RELOAD -> COLD REMOUNT -> EXACT READBACK!
  const stAfter = await host.reload();
  assertEq(stAfter.ok, true, "reload status ok");
  assertEq(stAfter.space_count, 2, "cold remount space_count == 2");
  if (!(stAfter.boot_id > bootBefore)) {
    throw new Error(`FAIL: reboot-monotonic boot_id did not advance (${stAfter.boot_id} <= ${bootBefore})`);
  }

  assertEq(host.read({ spaceId: sid, objId: p1.obj_id }).data, "hello-wasm-alienfs-v1", "post-reload sunrise.png exact readback");
  assertEq(host.read({ spaceId: sid, objId: p2.obj_id }).data, "persisted-across-reload", "post-reload notes.txt exact readback");
  assertEq(host.query({ spaceId: sid, tag: "fav", limit: 10 }).total_matched, 1, "post-reload query total_matched");
  const lrAfter0 = host.logRead({ spaceId: sid, objId: plog.obj_id, startOff: 0, maxBytes: 128 });
  const lrAfter2 = host.logRead({ spaceId: sid, objId: plog.obj_id, startOff: 256, maxBytes: 128 });
  assertEq(lrAfter0.ok, true, "post-reload logRead chunk 0 ok");
  assertEq(lrAfter2.ok, true, "post-reload logRead chunk 2 ok");
  if (!lrAfter0.data.includes("ev-1:boot") || !lrAfter2.data.includes("ev-3:post-seal")) {
    throw new Error("FAIL: post-reload logRead missing persisted entries");
  }
  const crAfter = host.compatRead({ spaceId: sid, path: "/sunrise.png" });
  assertEq(crAfter.ok, true, "post-reload compatRead ok");
  assertEq(crAfter.data, "hello-wasm-alienfs-v1", "post-reload compatRead data");

  // 11. Real cold AlienFsWasmHost.create() page-reload test: TWO fresh instances back-to-back
  //     with ZERO intervening writes -> strictly monotonic boot_id_1 < boot_id_2 < boot_id_3!
  const bootId1 = host.status().boot_id;
  const coldHost2 = await AlienFsWasmHost.create({ wasmBytes, backend });
  const bootId2 = coldHost2.status().boot_id;
  const coldHost3 = await AlienFsWasmHost.create({ wasmBytes, backend });
  const bootId3 = coldHost3.status().boot_id;
  if (!(bootId1 < bootId2 && bootId2 < bootId3)) {
    throw new Error(`FAIL: cold create() boot_ids not strictly monotonic: ${bootId1}, ${bootId2}, ${bootId3}`);
  }
  assertEq(coldHost3.read({ spaceId: sid, objId: p1.obj_id }).data, "hello-wasm-alienfs-v1", "coldHost3 exact readback");

  // 12. Non-string / non-bool input ERR_ARG rejection (both JS wrapper AND raw Wasm guest JSON boundary).
  await assertRejectsWith(() => coldHost3.createSpace({ name: 123 }), "ERR_ARG", "createSpace rejects non-string name");
  await assertRejectsWith(() => coldHost3.put({ spaceId: sid, label: 42, payload: "ok" }), "ERR_ARG", "put rejects non-string label");
  await assertRejectsWith(() => coldHost3.put({ spaceId: sid, label: "ok", payload: 999 }), "ERR_ARG", "put rejects non-string payload");
  await assertRejectsWith(() => coldHost3.put({ spaceId: sid, label: "ok", isLog: "false" }), "ERR_ARG", "put rejects string isLog");
  await assertRejectsWith(() => coldHost3.snapshot({ spaceId: sid, name: {} }), "ERR_ARG", "snapshot rejects non-string name");
  assertThrowsWith(() => coldHost3.read({ spaceId: -1, objId: 1 }), "ERR_ARG", "read rejects negative spaceId");
  assertThrowsWith(() => coldHost3.read({ spaceId: 4503599627370496, objId: 1 }), "ERR_ARG", "read rejects 2^52 spaceId");

  const guestNeg = coldHost3.execRawJson('{"op":"read","space_id":-1,"obj_id":1}');
  assertEq(guestNeg.ok, false, "Wasm guest rejects negative space_id");
  assertEq(guestNeg.code, "ERR_ARG", "Wasm guest negative code == ERR_ARG");

  const guestBig = coldHost3.execRawJson('{"op":"read","space_id":4503599627370496,"obj_id":1}');
  assertEq(guestBig.ok, false, "Wasm guest rejects 2^52 space_id");
  assertEq(guestBig.code, "ERR_ARG", "Wasm guest 2^52 code == ERR_ARG");

  const guestFloat = coldHost3.execRawJson('{"op":"read","space_id":1.5,"obj_id":1}');
  assertEq(guestFloat.ok, false, "Wasm guest rejects float space_id");
  assertEq(guestFloat.code, "ERR_ARG", "Wasm guest float code == ERR_ARG");

  const guestStrBool = coldHost3.execRawJson(`{"op":"put","space_id":${sid},"label":"x","payload":"y","is_log":"false"}`);
  assertEq(guestStrBool.ok, false, "Wasm guest rejects string is_log='false'");
  assertEq(guestStrBool.code, "ERR_ARG", "Wasm guest is_log='false' code == ERR_ARG");

  const guestBadPayload = coldHost3.execRawJson(`{"op":"put","space_id":${sid},"label":"x","payload":123}`);
  assertEq(guestBadPayload.ok, false, "Wasm guest rejects non-string payload");
  assertEq(guestBadPayload.code, "ERR_ARG", "Wasm guest non-string payload code == ERR_ARG");

  console.log(
    `[PASS] web_fs_persist self-test: wasm=${wasmBytes.byteLength}B imports=0 ` +
    `saves=${backend.saveCount} flushes=${backend.flushCount} ` +
    `boot=${bootBefore}->${bootId1}->${bootId2}->${bootId3} reloads=${host.reloadCount}+2cold ` +
    `hwm_compat=ok uaf_neg=ok clock_mono=ok caller_dom=ok u52_neg_checks=${badInts.length}+12 OPFS_AB+IDB_neg=ok`
  );
}

// CLI entrypoint when invoked directly with `--self-test <path-to-fs_wasm.wasm>`.
if (typeof process !== "undefined" && Array.isArray(process.argv)) {
  const idx = process.argv.indexOf("--self-test");
  if (idx >= 0) {
    const wasmPath = process.argv[idx + 1];
    if (!wasmPath) {
      console.error("Usage: node examples/alien_os/web_fs_persist.mjs --self-test /path/to/fs_wasm.wasm");
      process.exit(2);
    }
    runSelfTest(wasmPath).catch((err) => {
      console.error("[FAIL] web_fs_persist self-test:", err && err.stack ? err.stack : err);
      process.exit(1);
    });
  }
}

// examples/alien_browser/web/browser_persist_alienfs.mjs -- Lazy AlienFS AOSOPFS1 A/B Persistence Bridge
// Strictly lazy-loaded OFF cold boot (0 B cold-boot cost).
// Wire-identical to `examples/alien_os/web_fs_persist.mjs` (`12f847d3e`):
//   - Section 3.1 safe-integer guard (`assertSafeU52`, [0, 2^52 - 1], fail-closed ERR_ARG).
//   - 28 B header ("AOSOPFS1" + gen u64-le + boot_id u64-le + payload_len u32-le) + payload + 4 B Castagnoli CRC-32C.
//   - Crash-atomic A/B dual-slot persistence (`<name>.a` / `<name>.b`), serialized FIFO per backend (and cross-tab
//     via `navigator.locks` when present), choosing highest valid generation on load and ensuring initial load before save.
//   - Cascade: OPFS (when createWritable available) -> IndexedDB (durability: "strict", namespaced by fileName) -> Memory.

export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1
export const OPFS_HDR_LEN = 28;
export const OPFS_CRC_LEN = 4;
export const OPFS_OVERHEAD = 32;
export const MAX_ORIGIN_BYTES = 262144; // 256 KiB

const OPFS_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4f, 0x50, 0x46, 0x53, 0x31]); // "AOSOPFS1"
const NAME_RE = /^[A-Za-z0-9._-]+$/;

const CRC32C_TABLE = (() => {
  const t = new Uint32Array(256);
  for (let i = 0; i < 256; i += 1) {
    let c = i;
    for (let k = 0; k < 8; k += 1) c = (c & 1) !== 0 ? (0x82f63b78 ^ (c >>> 1)) >>> 0 : c >>> 1;
    t[i] = c >>> 0;
  }
  return t;
})();

function toByteView(input) {
  if (input instanceof Uint8Array) return input;
  if (ArrayBuffer.isView(input)) return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
  if (input instanceof ArrayBuffer) return new Uint8Array(input);
  throw new TypeError("ERR_ARG: expected Uint8Array, ArrayBufferView, or ArrayBuffer");
}

export function crc32c(bytes, offset = 0, len = undefined) {
  const u = toByteView(bytes);
  const actualLen = len === undefined ? u.byteLength - offset : len;
  if (!Number.isSafeInteger(offset) || offset < 0 || offset > u.byteLength) {
    throw new RangeError(`ERR_ARG: crc32c offset out of bounds: ${String(offset)}`);
  }
  if (!Number.isSafeInteger(actualLen) || actualLen < 0 || actualLen > u.byteLength - offset) {
    throw new RangeError(`ERR_ARG: crc32c len out of bounds: ${String(actualLen)}`);
  }
  let c = 0xffffffff;
  const end = offset + actualLen;
  for (let i = offset; i < end; i += 1) c = CRC32C_TABLE[(c ^ u[i]) & 0xff] ^ (c >>> 8);
  return (c ^ 0xffffffff) >>> 0;
}

export function assertSafeU52(x, name = "value") {
  if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) {
    throw new RangeError(`ERR_ARG: ${name} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  }
  return x;
}

function writeU64LE(dv, off, val) {
  assertSafeU52(val, "u64");
  const lo = val >>> 0;
  const hi = Math.floor(val / 0x100000000) >>> 0;
  dv.setUint32(off, lo, true);
  dv.setUint32(off + 4, hi, true);
}

function readU52LE(dv, off) {
  const lo = dv.getUint32(off, true);
  const hi = dv.getUint32(off + 4, true);
  if (hi > 0xfffff) return -1;
  return hi * 0x100000000 + lo;
}

export function encodeOpfsFrame(gen, bootId, payloadBytes) {
  assertSafeU52(gen, "gen");
  assertSafeU52(bootId, "bootId");
  const payload = toByteView(payloadBytes);
  const total = OPFS_OVERHEAD + payload.byteLength;
  if (total > MAX_ORIGIN_BYTES) {
    throw new RangeError(`ERR_QUOTA: AOSOPFS1 frame (${total} B) exceeds ${MAX_ORIGIN_BYTES} B`);
  }
  const out = new Uint8Array(total);
  out.set(OPFS_MAGIC, 0);
  const dv = new DataView(out.buffer, out.byteOffset, out.byteLength);
  writeU64LE(dv, 8, gen);
  writeU64LE(dv, 16, bootId);
  dv.setUint32(24, payload.byteLength, true);
  out.set(payload, OPFS_HDR_LEN);
  const crc = crc32c(out, 0, total - OPFS_CRC_LEN);
  dv.setUint32(total - OPFS_CRC_LEN, crc, true);
  return out;
}

export function decodeOpfsFrame(rawBytes) {
  if (!rawBytes) return null;
  let u;
  try { u = toByteView(rawBytes); } catch { return null; }
  if (u.byteLength < OPFS_OVERHEAD || u.byteLength > MAX_ORIGIN_BYTES) return null;
  for (let i = 0; i < 8; i += 1) if (u[i] !== OPFS_MAGIC[i]) return null;
  const dv = new DataView(u.buffer, u.byteOffset, u.byteLength);
  const gen = readU52LE(dv, 8);
  const bootId = readU52LE(dv, 16);
  const plen = dv.getUint32(24, true);
  if (gen < 0 || bootId < 0 || OPFS_OVERHEAD + plen !== u.byteLength) return null;
  const wantCrc = dv.getUint32(u.byteLength - OPFS_CRC_LEN, true);
  const gotCrc = crc32c(u, 0, u.byteLength - OPFS_CRC_LEN);
  if (wantCrc !== gotCrc) return null;
  return { gen, bootId, payload: u.slice(OPFS_HDR_LEN, u.byteLength - OPFS_CRC_LEN), crc32c: gotCrc };
}

export function selectAbSlot(slotABytes, slotBBytes) {
  const a = decodeOpfsFrame(slotABytes);
  const b = decodeOpfsFrame(slotBBytes);
  if (a && b) return b.gen >= a.gen ? { slot: "b", frame: b } : { slot: "a", frame: a };
  if (a) return { slot: "a", frame: a };
  if (b) return { slot: "b", frame: b };
  return null;
}

function withExclusiveLock(lockName, fn) {
  if (typeof navigator !== "undefined" && navigator.locks && typeof navigator.locks.request === "function") {
    return navigator.locks.request(lockName, { mode: "exclusive" }, fn);
  }
  return fn();
}

// In-memory crash-atomic A/B dual-slot backend (serialized FIFO; supports torn-write fault injection in Node v24 tests).
export class MemAbPersistBackend {
  constructor() {
    this.slotA = null;
    this.slotB = null;
    this.lastSlot = "b";
    this.gen = 0;
    this.bootId = 1;
    this.durable = false;
    this.kind = "memory-ab";
    this._queue = Promise.resolve();
  }
  _enqueue(fn) {
    const p = this._queue.then(fn, fn);
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  load() {
    return this._enqueue(async () => {
      const pick = selectAbSlot(this.slotA, this.slotB);
      if (!pick) return null;
      this.lastSlot = pick.slot;
      this.gen = pick.frame.gen;
      this.bootId = pick.frame.bootId;
      return pick.frame;
    });
  }
  save(payloadBytes, { faultMode = "none" } = {}) {
    return this._enqueue(async () => {
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, payloadBytes);
      const target = this.lastSlot === "a" ? "b" : "a";
      let written = frame;
      if (faultMode === "truncate") written = frame.slice(0, Math.max(16, Math.floor(frame.byteLength / 2)));
      else if (faultMode === "flip-crc") {
        written = new Uint8Array(frame);
        written[written.byteLength - 1] ^= 0xff;
      } else if (faultMode === "flip-payload") {
        written = new Uint8Array(frame);
        if (written.byteLength > OPFS_HDR_LEN) written[OPFS_HDR_LEN] ^= 0x01;
      }
      if (target === "a") this.slotA = written;
      else this.slotB = written;
      if (faultMode === "none") {
        this.lastSlot = target;
        this.gen = nextGen;
      }
      return { slot: target, gen: nextGen, bytes: written.byteLength, faulted: faultMode !== "none" };
    });
  }
  update(transformFn) {
    return this._enqueue(async () => {
      const pick = selectAbSlot(this.slotA, this.slotB);
      if (pick) { this.lastSlot = pick.slot; this.gen = pick.frame.gen; this.bootId = pick.frame.bootId; }
      const nextPayload = await transformFn(pick ? pick.frame.payload : null);
      if (nextPayload === null || nextPayload === undefined) return null;
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload);
      const target = this.lastSlot === "a" ? "b" : "a";
      if (target === "a") this.slotA = frame;
      else this.slotB = frame;
      this.lastSlot = target;
      this.gen = nextGen;
      return { slot: target, gen: nextGen, bytes: frame.byteLength, durable: false };
    });
  }
}

// Browser OPFS dual-file crash-atomic backend (`<fileName>.a` / `<fileName>.b`), FIFO & cross-tab lock serialized.
export class OpfsAbPersistBackend {
  constructor(fileName = "alien_browser_state") {
    if (typeof fileName !== "string" || !NAME_RE.test(fileName)) {
      throw new RangeError("ERR_ARG: invalid OPFS basename");
    }
    this.fileName = fileName;
    this.lastSlot = "b";
    this.gen = 0;
    this.bootId = 1;
    this.durable = true;
    this.kind = "opfs-ab";
    this._loaded = false;
    this._queue = Promise.resolve();
  }
  _enqueue(fn) {
    const p = this._queue.then(
      () => withExclusiveLock(`alienfs:${this.fileName}`, fn),
      () => withExclusiveLock(`alienfs:${this.fileName}`, fn),
    );
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  async _readFile(root, name) {
    let fh;
    try {
      fh = await root.getFileHandle(name);
    } catch (err) {
      if (err && err.name === "NotFoundError") return null;
      throw err;
    }
    const file = await fh.getFile();
    if (file.size < OPFS_OVERHEAD || file.size > MAX_ORIGIN_BYTES) return null;
    return new Uint8Array(await file.arrayBuffer());
  }
  async _writeFile(root, name, bytes) {
    const fh = await root.getFileHandle(name, { create: true });
    const w = await fh.createWritable();
    await w.write(bytes);
    await w.close();
  }
  async _loadUnlocked() {
    if (typeof navigator === "undefined" || !navigator.storage?.getDirectory) return null;
    const root = await navigator.storage.getDirectory();
    const [a, b] = await Promise.all([
      this._readFile(root, `${this.fileName}.a`),
      this._readFile(root, `${this.fileName}.b`),
    ]);
    const pick = selectAbSlot(a, b);
    this._loaded = true;
    if (!pick) return null;
    this.lastSlot = pick.slot;
    this.gen = pick.frame.gen;
    this.bootId = pick.frame.bootId;
    return pick.frame;
  }
  load() {
    return this._enqueue(() => this._loadUnlocked());
  }
  save(payloadBytes) {
    return this.update(() => payloadBytes);
  }
  update(transformFn) {
    return this._enqueue(async () => {
      if (typeof navigator === "undefined" || !navigator.storage?.getDirectory) {
        throw new Error("ERR_NOSYS: OPFS unavailable");
      }
      const curFrame = await this._loadUnlocked();
      const nextPayload = await transformFn(curFrame ? curFrame.payload : null);
      if (nextPayload === null || nextPayload === undefined) return null;
      const root = await navigator.storage.getDirectory();
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload);
      const target = this.lastSlot === "a" ? "b" : "a";
      await this._writeFile(root, `${this.fileName}.${target}`, frame);
      this.lastSlot = target;
      this.gen = nextGen;
      return { slot: target, gen: nextGen, bytes: frame.byteLength, durable: true };
    });
  }
}

// Strict-durability IndexedDB fallback storing AOSOPFS1 CRC-32C verified frames, namespaced by `key`.
export class IdbPersistBackend {
  constructor(dbName = "alien_browser_alienfs_v14", key = "alien_browser_state") {
    if (typeof key !== "string" || !NAME_RE.test(key)) throw new RangeError("ERR_ARG: invalid persistence key");
    this.dbName = dbName;
    this.key = key;
    this.gen = 0;
    this.bootId = 1;
    this.durable = true;
    this.kind = "idb-strict";
    this._loaded = false;
    this._queue = Promise.resolve();
  }
  _enqueue(fn) {
    const p = this._queue.then(
      () => withExclusiveLock(`alienfs-idb:${this.dbName}:${this.key}`, fn),
      () => withExclusiveLock(`alienfs-idb:${this.dbName}:${this.key}`, fn),
    );
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  _open() {
    return new Promise((resolve, reject) => {
      if (typeof indexedDB === "undefined") {
        reject(new Error("ERR_NOSYS: indexedDB unavailable"));
        return;
      }
      const req = indexedDB.open(this.dbName, 1);
      req.onupgradeneeded = () => {
        if (!req.result.objectStoreNames.contains("frames")) req.result.createObjectStore("frames");
      };
      req.onblocked = () => reject(new Error("ERR_BUSY: indexedDB blocked"));
      req.onerror = () => reject(req.error || new Error("ERR_IO: indexedDB open failed"));
      req.onsuccess = () => resolve(req.result);
    });
  }
  async _loadUnlocked() {
    let db = null;
    try {
      db = await this._open();
      const raw = await new Promise((resolve, reject) => {
        const tx = db.transaction("frames", "readonly");
        tx.onabort = () => reject(tx.error || new Error("ERR_IO: idb abort"));
        tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
        const req = tx.objectStore("frames").get(this.key);
        req.onsuccess = () => resolve(req.result || null);
        req.onerror = () => reject(req.error || new Error("ERR_IO: idb get failed"));
      });
      this._loaded = true;
      const frame = decodeOpfsFrame(raw);
      if (frame) {
        this.gen = frame.gen;
        this.bootId = frame.bootId;
      }
      return frame;
    } finally {
      if (db) db.close();
    }
  }
  load() {
    return this._enqueue(() => this._loadUnlocked());
  }
  save(payloadBytes) {
    return this.update(() => payloadBytes);
  }
  update(transformFn) {
    return this._enqueue(async () => {
      let db = null;
      try {
        db = await this._open();
        return await new Promise((resolve, reject) => {
          const tx = db.transaction("frames", "readwrite", { durability: "strict" });
          const store = tx.objectStore("frames");
          let result = null;
          tx.oncomplete = () => resolve(result);
          tx.onabort = () => reject(tx.error || new Error("ERR_IO: idb abort"));
          tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
          const greq = store.get(this.key);
          greq.onerror = () => reject(greq.error || new Error("ERR_IO: idb get failed"));
          greq.onsuccess = () => {
            try {
              const curFrame = decodeOpfsFrame(greq.result || null);
              this._loaded = true;
              if (curFrame) { this.gen = curFrame.gen; this.bootId = curFrame.bootId; }
              const nextPayload = transformFn(curFrame ? curFrame.payload : null);
              if (nextPayload === null || nextPayload === undefined) { result = null; return; }
              const nextGen = assertSafeU52(this.gen + 1, "gen");
              const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload);
              const preq = store.put(frame, this.key);
              preq.onerror = () => reject(preq.error || new Error("ERR_IO: idb put failed"));
              preq.onsuccess = () => {
                this.gen = nextGen;
                result = { slot: "idb", gen: nextGen, bytes: frame.byteLength, durable: true };
              };
            } catch (err) {
              try { tx.abort(); } catch {}
              reject(err);
            }
          };
        });
      } finally {
        if (db) db.close();
      }
    });
  }
}

// Create the best available crash-atomic AlienFS persistence backend for the current browser environment.
export async function createAlienFsPersist(fileName = "alien_browser_state") {
  if (typeof fileName !== "string" || !NAME_RE.test(fileName)) {
    throw new RangeError("ERR_ARG: invalid OPFS basename");
  }
  if (typeof navigator !== "undefined" && navigator.storage && typeof navigator.storage.getDirectory === "function") {
    let root = null;
    const probeName = `${fileName}.probe`;
    let createdProbe = false;
    try {
      root = await navigator.storage.getDirectory();
      if (root && typeof root.getFileHandle === "function") {
        const probe = await root.getFileHandle(probeName, { create: true });
        createdProbe = true;
        if (typeof probe.createWritable === "function") {
          return new OpfsAbPersistBackend(fileName);
        }
      }
    } catch {
      // Fall through to strict IndexedDB
    } finally {
      if (root && createdProbe) {
        try { await root.removeEntry(probeName); } catch {}
      }
    }
  }
  if (typeof indexedDB !== "undefined") return new IdbPersistBackend("alien_browser_alienfs_v14", fileName);
  return new MemAbPersistBackend();
}

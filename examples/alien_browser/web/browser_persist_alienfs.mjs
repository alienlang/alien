// examples/alien_browser/web/browser_persist_alienfs.mjs -- Lazy AlienFS AOSOPFS1 A/B Persistence Bridge
// Strictly lazy-loaded OFF cold boot (0 B cold-boot cost).
// Castagnoli CRC-32C and AOSOPFS1 binary frame encoding/decoding execute in compiled Pure-Alien
// `alien_browser_media.wasm` (0 Wasm imports); JS holds only browser OPFS / IndexedDB / Web Locks I/O.

export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1
export const OPFS_HDR_LEN = 28;
export const OPFS_CRC_LEN = 4;
export const OPFS_OVERHEAD = 32;
export const MAX_ORIGIN_BYTES = 262144; // 256 KiB

const NAME_RE = /^[A-Za-z0-9._-]+$/;
let boundMediaWasm = null;

export function setPersistMediaWasm(mw) {
  boundMediaWasm = mw || null;
}

function needWasm(mw, fn) {
  const w = mw || boundMediaWasm;
  if (!w || !w.e || typeof w.e[fn] !== "function") throw new Error(`ERR_NOSYS: ${fn} requires alien_browser_media.wasm`);
  return w;
}

function toByteView(input) {
  if (input instanceof Uint8Array) return input;
  if (ArrayBuffer.isView(input)) return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
  if (input instanceof ArrayBuffer) return new Uint8Array(input);
  throw new TypeError("ERR_ARG: expected Uint8Array, ArrayBufferView, or ArrayBuffer");
}

export function assertSafeU52(x, name = "value") {
  if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) {
    throw new RangeError(`ERR_ARG: ${name} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  }
  return x;
}

export function crc32c(bytes, offset = 0, len = undefined, mw = null) {
  const u = toByteView(bytes);
  const actualLen = len === undefined ? u.byteLength - offset : len;
  if (!Number.isSafeInteger(offset) || offset < 0 || offset > u.byteLength) {
    throw new RangeError(`ERR_ARG: crc32c offset out of bounds: ${String(offset)}`);
  }
  if (!Number.isSafeInteger(actualLen) || actualLen < 0 || actualLen > u.byteLength - offset) {
    throw new RangeError(`ERR_ARG: crc32c len out of bounds: ${String(actualLen)}`);
  }
  const w = needWasm(mw, "browser_media_opfs_crc32c");
  const slice = offset === 0 && actualLen === u.byteLength ? u : u.subarray(offset, offset + actualLen);
  const rc = w.withStrings([slice], ([p, n]) => Number(w.e.browser_media_opfs_crc32c(p.v, n)));
  if (rc < 0) throw new RangeError("ERR_ARG: crc32c input rejected");
  return rc >>> 0;
}

export function encodeOpfsFrame(gen, bootId, payloadBytes, mw = null) {
  assertSafeU52(gen, "gen");
  assertSafeU52(bootId, "bootId");
  const payload = toByteView(payloadBytes);
  const total = OPFS_OVERHEAD + payload.byteLength;
  if (total > MAX_ORIGIN_BYTES) {
    throw new RangeError(`ERR_QUOTA: AOSOPFS1 frame (${total} B) exceeds ${MAX_ORIGIN_BYTES} B`);
  }
  const w = needWasm(mw, "browser_media_opfs_encode");
  const out = w.withStrings([payload], (p) =>
    w.callRawBytes("browser_media_opfs_encode", [BigInt(gen), BigInt(bootId), ...p], w.json, total, MAX_ORIGIN_BYTES));
  if (!out || out.byteLength !== total) throw new Error("ERR_IO: AOSOPFS1 encode failed");
  return out;
}

export function decodeOpfsFrame(rawBytes, mw = null) {
  if (!rawBytes) return null;
  let u;
  try { u = toByteView(rawBytes); } catch { return null; }
  if (u.byteLength < OPFS_OVERHEAD || u.byteLength > MAX_ORIGIN_BYTES) return null;
  const w = mw || boundMediaWasm;
  if (!w || !w.e || typeof w.e.browser_media_opfs_decode !== "function") return null;
  const dec = w.withStrings([u], (r) =>
    w.callRawBytes("browser_media_opfs_decode", r, w.json, Math.max(64, u.byteLength), MAX_ORIGIN_BYTES));
  if (!dec || dec.byteLength < 20) return null;
  const dv = new DataView(dec.buffer, dec.byteOffset, 20);
  const gen = Number(dv.getBigUint64(0, true));
  const bootId = Number(dv.getBigUint64(8, true));
  const crc = dv.getUint32(16, true);
  return { gen, bootId, payload: dec.slice(20), crc32c: crc };
}

export function selectAbSlot(slotABytes, slotBBytes, mw = null) {
  const a = decodeOpfsFrame(slotABytes, mw);
  const b = decodeOpfsFrame(slotBBytes, mw);
  if (a && b) return b.gen >= a.gen ? { slot: "b", frame: b } : { slot: "a", frame: a };
  return a ? { slot: "a", frame: a } : b ? { slot: "b", frame: b } : null;
}

function withExclusiveLock(lockName, fn) {
  if (typeof navigator !== "undefined" && navigator.locks && typeof navigator.locks.request === "function") {
    return navigator.locks.request(lockName, { mode: "exclusive" }, fn);
  }
  return fn();
}

class AbPersistBase {
  constructor(kind, durable, lockName = null, mw = null) {
    this.lastSlot = "b";
    this.gen = 0;
    this.bootId = 1;
    this.durable = durable;
    this.kind = kind;
    this._lockName = lockName;
    this._mw = mw;
    this._queue = Promise.resolve();
  }
  _enqueue(fn) {
    const run = this._lockName ? () => withExclusiveLock(this._lockName, fn) : fn;
    const p = this._queue.then(run, run);
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  _applyPick(pick) {
    if (!pick) return null;
    this.lastSlot = pick.slot;
    this.gen = pick.frame.gen;
    this.bootId = pick.frame.bootId;
    return pick.frame;
  }
  save(payloadBytes) {
    return this.update(() => payloadBytes);
  }
}

export class MemAbPersistBackend extends AbPersistBase {
  constructor(mw = null) {
    super("memory-ab", false, null, mw);
    this.slotA = null;
    this.slotB = null;
  }
  load() {
    return this._enqueue(async () => this._applyPick(selectAbSlot(this.slotA, this.slotB, this._mw)));
  }
  save(payloadBytes, { faultMode = "none" } = {}) {
    return this._enqueue(async () => {
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, payloadBytes, this._mw);
      const target = this.lastSlot === "a" ? "b" : "a";
      let written = frame;
      if (faultMode === "truncate") written = frame.slice(0, Math.max(16, Math.floor(frame.byteLength / 2)));
      else if (faultMode === "flip-crc") { written = new Uint8Array(frame); written[written.byteLength - 1] ^= 0xff; }
      else if (faultMode === "flip-payload") { written = new Uint8Array(frame); if (written.byteLength > OPFS_HDR_LEN) written[OPFS_HDR_LEN] ^= 0x01; }
      if (target === "a") this.slotA = written; else this.slotB = written;
      if (faultMode === "none") { this.lastSlot = target; this.gen = nextGen; }
      return { slot: target, gen: nextGen, bytes: written.byteLength, faulted: faultMode !== "none" };
    });
  }
  update(transformFn) {
    return this._enqueue(async () => {
      const cur = this._applyPick(selectAbSlot(this.slotA, this.slotB, this._mw));
      const nextPayload = await transformFn(cur ? cur.payload : null);
      if (nextPayload === null || nextPayload === undefined) return null;
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload, this._mw);
      const target = this.lastSlot === "a" ? "b" : "a";
      if (target === "a") this.slotA = frame; else this.slotB = frame;
      this.lastSlot = target;
      this.gen = nextGen;
      return { slot: target, gen: nextGen, bytes: frame.byteLength, durable: false };
    });
  }
}

export class OpfsAbPersistBackend extends AbPersistBase {
  constructor(fileName = "alien_browser_state", mw = null) {
    if (typeof fileName !== "string" || !NAME_RE.test(fileName)) throw new RangeError("ERR_ARG: invalid OPFS basename");
    super("opfs-ab", true, `alienfs:${fileName}`, mw);
    this.fileName = fileName;
  }
  async _readFile(root, name) {
    let fh;
    try { fh = await root.getFileHandle(name); }
    catch (err) { if (err && err.name === "NotFoundError") return null; throw err; }
    const file = await fh.getFile();
    return file.size >= OPFS_OVERHEAD && file.size <= MAX_ORIGIN_BYTES ? new Uint8Array(await file.arrayBuffer()) : null;
  }
  async _loadUnlocked() {
    if (typeof navigator === "undefined" || !navigator.storage?.getDirectory) return null;
    const root = await navigator.storage.getDirectory();
    const [a, b] = await Promise.all([this._readFile(root, `${this.fileName}.a`), this._readFile(root, `${this.fileName}.b`)]);
    return this._applyPick(selectAbSlot(a, b, this._mw));
  }
  load() { return this._enqueue(() => this._loadUnlocked()); }
  update(transformFn) {
    return this._enqueue(async () => {
      if (typeof navigator === "undefined" || !navigator.storage?.getDirectory) throw new Error("ERR_NOSYS: OPFS unavailable");
      const cur = await this._loadUnlocked();
      const nextPayload = await transformFn(cur ? cur.payload : null);
      if (nextPayload === null || nextPayload === undefined) return null;
      const root = await navigator.storage.getDirectory();
      const nextGen = assertSafeU52(this.gen + 1, "gen");
      const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload, this._mw);
      const target = this.lastSlot === "a" ? "b" : "a";
      const fh = await root.getFileHandle(`${this.fileName}.${target}`, { create: true });
      const w = await fh.createWritable();
      await w.write(frame);
      await w.close();
      this.lastSlot = target;
      this.gen = nextGen;
      return { slot: target, gen: nextGen, bytes: frame.byteLength, durable: true };
    });
  }
}

export class IdbPersistBackend extends AbPersistBase {
  constructor(dbName = "alien_browser_alienfs_v14", key = "alien_browser_state", mw = null) {
    if (typeof key !== "string" || !NAME_RE.test(key)) throw new RangeError("ERR_ARG: invalid persistence key");
    super("idb-strict", true, `alienfs-idb:${dbName}:${key}`, mw);
    this.dbName = dbName;
    this.key = key;
  }
  _open() {
    return new Promise((resolve, reject) => {
      if (typeof indexedDB === "undefined") { reject(new Error("ERR_NOSYS: indexedDB unavailable")); return; }
      const req = indexedDB.open(this.dbName, 1);
      req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains("frames")) req.result.createObjectStore("frames"); };
      req.onblocked = () => reject(new Error("ERR_BUSY: indexedDB blocked"));
      req.onerror = () => reject(req.error || new Error("ERR_IO: indexedDB open failed"));
      req.onsuccess = () => resolve(req.result);
    });
  }
  load() {
    return this._enqueue(async () => {
      let db = null;
      try {
        db = await this._open();
        const raw = await new Promise((resolve, reject) => {
          const tx = db.transaction("frames", "readonly");
          tx.onabort = tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
          const req = tx.objectStore("frames").get(this.key);
          req.onsuccess = () => resolve(req.result || null);
          req.onerror = () => reject(req.error || new Error("ERR_IO: idb get failed"));
        });
        const frame = decodeOpfsFrame(raw, this._mw);
        if (frame) { this.gen = frame.gen; this.bootId = frame.bootId; }
        return frame;
      } finally { if (db) db.close(); }
    });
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
          tx.onabort = tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
          const greq = store.get(this.key);
          greq.onerror = () => reject(greq.error || new Error("ERR_IO: idb get failed"));
          greq.onsuccess = () => {
            try {
              const cur = decodeOpfsFrame(greq.result || null, this._mw);
              if (cur) { this.gen = cur.gen; this.bootId = cur.bootId; }
              const nextPayload = transformFn(cur ? cur.payload : null);
              if (nextPayload === null || nextPayload === undefined) { result = null; return; }
              const nextGen = assertSafeU52(this.gen + 1, "gen");
              const frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload, this._mw);
              const preq = store.put(frame, this.key);
              preq.onerror = () => reject(preq.error || new Error("ERR_IO: idb put failed"));
              preq.onsuccess = () => { this.gen = nextGen; result = { slot: "idb", gen: nextGen, bytes: frame.byteLength, durable: true }; };
            } catch (err) { try { tx.abort(); } catch {} reject(err); }
          };
        });
      } finally { if (db) db.close(); }
    });
  }
}

export async function createAlienFsPersist(fileName = "alien_browser_state", mw = null) {
  if (typeof fileName !== "string" || !NAME_RE.test(fileName)) throw new RangeError("ERR_ARG: invalid OPFS basename");
  if (mw) setPersistMediaWasm(mw);
  if (typeof navigator !== "undefined" && navigator.storage?.getDirectory) {
    let root = null, createdProbe = false;
    const probeName = `${fileName}.probe`;
    try {
      root = await navigator.storage.getDirectory();
      if (root && typeof root.getFileHandle === "function") {
        const probe = await root.getFileHandle(probeName, { create: true });
        createdProbe = true;
        if (typeof probe.createWritable === "function") return new OpfsAbPersistBackend(fileName, mw);
      }
    } catch {} finally {
      if (root && createdProbe) { try { await root.removeEntry(probeName); } catch {} }
    }
  }
  if (typeof indexedDB !== "undefined") return new IdbPersistBackend("alien_browser_alienfs_v14", fileName, mw);
  return new MemAbPersistBackend(mw);
}

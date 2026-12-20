// examples/alien_browser/web/browser_persist_alienfs.mjs -- Lazy AlienFS AOSOPFS1 A/B Persistence Bridge
// Castagnoli CRC-32C and AOSOPFS1 framing/A-B selection run in compiled Pure-Alien alien_browser_media.wasm.

export const ACC_MAX_ID = 4503599627370495; // 2^52 - 1
export const OPFS_HDR_LEN = 28, OPFS_CRC_LEN = 4, OPFS_OVERHEAD = 32, MAX_ORIGIN_BYTES = 262144;

const NAME_RE = /^[A-Za-z0-9._-]+$/;
let boundMediaWasm = null;

export const setPersistMediaWasm = (mw) => { boundMediaWasm = mw || null; };

const needWasm = (mw, fn) => {
  const w = mw || boundMediaWasm;
  if (!w?.e || typeof w.e[fn] !== "function") throw new Error(`ERR_NOSYS: ${fn} requires alien_browser_media.wasm`);
  return w;
};

const toByteView = (input) => {
  if (input instanceof Uint8Array) return input;
  if (ArrayBuffer.isView(input)) return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
  if (input instanceof ArrayBuffer) return new Uint8Array(input);
  throw new TypeError("ERR_ARG: expected Uint8Array, ArrayBufferView, or ArrayBuffer");
};

const tryBytes = (raw) => {
  if (!raw) return null;
  try {
    const u = toByteView(raw);
    return u.byteLength >= OPFS_OVERHEAD && u.byteLength <= MAX_ORIGIN_BYTES ? u : null;
  } catch { return null; }
};

const parsePackedFrame = (dec, off = 0) => {
  const dv = new DataView(dec.buffer, dec.byteOffset + off, 20);
  return {
    gen: Number(dv.getBigUint64(0, true)),
    bootId: Number(dv.getBigUint64(8, true)),
    payload: dec.slice(off + 20),
    crc32c: dv.getUint32(16, true),
  };
};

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
  const payload = toByteView(payloadBytes), total = OPFS_OVERHEAD + payload.byteLength;
  if (total > MAX_ORIGIN_BYTES) throw new RangeError(`ERR_QUOTA: AOSOPFS1 frame (${total} B) exceeds ${MAX_ORIGIN_BYTES} B`);
  const w = needWasm(mw, "browser_media_opfs_encode");
  const out = w.withStrings([payload], (p) =>
    w.callRawBytes("browser_media_opfs_encode", [BigInt(gen), BigInt(bootId), ...p], w.json, total, MAX_ORIGIN_BYTES));
  if (!out || out.byteLength !== total) throw new Error("ERR_IO: AOSOPFS1 encode failed");
  return out;
}

export function decodeOpfsFrame(rawBytes, mw = null) {
  const u = tryBytes(rawBytes), w = mw || boundMediaWasm;
  if (!u || typeof w?.e?.browser_media_opfs_decode !== "function") return null;
  const dec = w.withStrings([u], (r) =>
    w.callRawBytes("browser_media_opfs_decode", r, w.json, Math.max(64, u.byteLength), MAX_ORIGIN_BYTES));
  return dec && dec.byteLength >= 20 ? parsePackedFrame(dec, 0) : null;
}

export function selectAbSlot(slotABytes, slotBBytes, mw = null) {
  const w = mw || boundMediaWasm, a = tryBytes(slotABytes), b = tryBytes(slotBBytes);
  if (typeof w?.e?.browser_media_opfs_select_ab === "function") {
    if (!a && !b) return null;
    const cap = Math.max(64, (a?.byteLength || 0) + 1, (b?.byteLength || 0) + 1);
    const dec = w.withStrings([a || new Uint8Array(0), b || new Uint8Array(0)], (pa, pb) =>
      w.callRawBytes("browser_media_opfs_select_ab", [...pa, ...pb], w.json, cap, MAX_ORIGIN_BYTES + 1));
    return dec && dec.byteLength >= 21 ? { slot: dec[0] === 2 ? "b" : "a", frame: parsePackedFrame(dec, 1) } : null;
  }
  const fa = decodeOpfsFrame(a, mw), fb = decodeOpfsFrame(b, mw);
  if (fa && fb) return fb.gen >= fa.gen ? { slot: "b", frame: fb } : { slot: "a", frame: fa };
  return fa ? { slot: "a", frame: fa } : fb ? { slot: "b", frame: fb } : null;
}

const withExclusiveLock = (name, fn) =>
  typeof navigator !== "undefined" && typeof navigator.locks?.request === "function"
    ? navigator.locks.request(name, { mode: "exclusive" }, fn)
    : fn();

class AbPersistBase {
  constructor(kind, durable, lockName = null, mw = null) {
    Object.assign(this, { lastSlot: "b", gen: 0, bootId: 1, durable, kind, _lockName: lockName, _mw: mw, _queue: Promise.resolve() });
  }
  _enqueue(fn) {
    const run = this._lockName ? () => withExclusiveLock(this._lockName, fn) : fn;
    const p = this._queue.then(run, run);
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  _applyPick(pick) {
    if (!pick) return null;
    this.lastSlot = pick.slot; this.gen = pick.frame.gen; this.bootId = pick.frame.bootId;
    return pick.frame;
  }
  _nextFrame(payload) {
    const nextGen = assertSafeU52(this.gen + 1, "gen");
    return { nextGen, target: this.lastSlot === "a" ? "b" : "a", frame: encodeOpfsFrame(nextGen, this.bootId, payload, this._mw) };
  }
  _runAbUpdate(readCur, writeTarget, transformFn, durable) {
    return this._enqueue(async () => {
      const cur = await readCur();
      const nextPayload = await transformFn(cur ? cur.payload : null);
      if (nextPayload == null) return null;
      const { nextGen, target, frame } = this._nextFrame(nextPayload);
      await writeTarget(target, frame);
      this.lastSlot = target; this.gen = nextGen;
      return { slot: target, gen: nextGen, bytes: frame.byteLength, durable };
    });
  }
  save(payloadBytes) { return this.update(() => payloadBytes); }
}

export class MemAbPersistBackend extends AbPersistBase {
  constructor(mw = null) { super("memory-ab", false, null, mw); this.slotA = this.slotB = null; }
  _readCur() { return this._applyPick(selectAbSlot(this.slotA, this.slotB, this._mw)); }
  load() { return this._enqueue(async () => this._readCur()); }
  save(payloadBytes, { faultMode = "none" } = {}) {
    return this._enqueue(async () => {
      const { nextGen, target, frame } = this._nextFrame(payloadBytes);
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
    return this._runAbUpdate(() => this._readCur(), (t, f) => { if (t === "a") this.slotA = f; else this.slotB = f; }, transformFn, false);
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
    try { fh = await root.getFileHandle(name); } catch (err) { if (err?.name === "NotFoundError") return null; throw err; }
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
    return this._runAbUpdate(
      async () => {
        if (typeof navigator === "undefined" || !navigator.storage?.getDirectory) throw new Error("ERR_NOSYS: OPFS unavailable");
        return this._loadUnlocked();
      },
      async (target, frame) => {
        const root = await navigator.storage.getDirectory();
        const w = await (await root.getFileHandle(`${this.fileName}.${target}`, { create: true })).createWritable();
        await w.write(frame); await w.close();
      },
      transformFn, true,
    );
  }
}

export class IdbPersistBackend extends AbPersistBase {
  constructor(dbName = "alien_browser_alienfs_v14", key = "alien_browser_state", mw = null) {
    if (typeof key !== "string" || !NAME_RE.test(key)) throw new RangeError("ERR_ARG: invalid persistence key");
    super("idb-strict", true, `alienfs-idb:${dbName}:${key}`, mw);
    this.dbName = dbName; this.key = key;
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
  async _withDb(fn) {
    let db = null;
    try { db = await this._open(); return await fn(db); } finally { db?.close(); }
  }
  _txGet(mode, opts, onGot) {
    return this._enqueue(() => this._withDb((db) => new Promise((resolve, reject) => {
      const tx = opts ? db.transaction("frames", mode, opts) : db.transaction("frames", mode), store = tx.objectStore("frames");
      let res = null;
      tx.oncomplete = () => resolve(res);
      tx.onabort = tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
      const greq = store.get(this.key);
      greq.onerror = () => reject(greq.error || new Error("ERR_IO: idb get failed"));
      greq.onsuccess = () => {
        try { onGot(greq.result || null, store, tx, (v) => { res = v; }, reject); }
        catch (err) { try { tx.abort(); } catch {} reject(err); }
      };
    })));
  }
  load() {
    return this._txGet("readonly", null, (raw, _s, _t, setRes) => {
      const frame = decodeOpfsFrame(raw, this._mw);
      if (frame) { this.gen = frame.gen; this.bootId = frame.bootId; }
      setRes(frame);
    });
  }
  update(transformFn) {
    return this._txGet("readwrite", { durability: "strict" }, (raw, store, _t, setRes, reject) => {
      const cur = decodeOpfsFrame(raw, this._mw);
      if (cur) { this.gen = cur.gen; this.bootId = cur.bootId; }
      const nextPayload = transformFn(cur ? cur.payload : null);
      if (nextPayload == null) { setRes(null); return; }
      const nextGen = assertSafeU52(this.gen + 1, "gen"), frame = encodeOpfsFrame(nextGen, this.bootId, nextPayload, this._mw);
      const preq = store.put(frame, this.key);
      preq.onerror = () => reject(preq.error || new Error("ERR_IO: idb put failed"));
      preq.onsuccess = () => { this.gen = nextGen; setRes({ slot: "idb", gen: nextGen, bytes: frame.byteLength, durable: true }); };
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
      if (typeof root?.getFileHandle === "function") {
        const probe = await root.getFileHandle(probeName, { create: true });
        createdProbe = true;
        if (typeof probe.createWritable === "function") return new OpfsAbPersistBackend(fileName, mw);
      }
    } catch {} finally { if (root && createdProbe) { try { await root.removeEntry(probeName); } catch {} } }
  }
  return typeof indexedDB !== "undefined"
    ? new IdbPersistBackend("alien_browser_alienfs_v14", fileName, mw)
    : new MemAbPersistBackend(mw);
}

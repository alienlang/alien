// examples/alien_browser/web/browser_persist_alienfs.mjs -- Lazy AlienFS AOSOPFS1 A/B Persistence Bridge
// Castagnoli CRC-32C, AOSOPFS1 framing, A/B selection, and fault mutation run in alien_browser_media.wasm.

import { requireMedia } from "./browser_wasm_host.mjs?v=18.2";
export const ACC_MAX_ID = 4503599627370495, OPFS_HDR_LEN = 28, OPFS_CRC_LEN = 4, OPFS_OVERHEAD = 32, MAX_ORIGIN_BYTES = 262144;
const NAME_RE = /^[A-Za-z0-9._-]+$/, EMPTY_U8 = new Uint8Array(0);
const FAULT_MODES = { truncate: 1n, "flip-crc": 2n, "flip-payload": 3n };
let boundMediaWasm = null;
export const setPersistMediaWasm = (mw) => { boundMediaWasm = mw || null; };

const needWasm = (mw, fn) => requireMedia(mw || boundMediaWasm, fn);
const checkName = (n, label) => { if (typeof n !== "string" || !NAME_RE.test(n)) throw new RangeError(`ERR_ARG: invalid ${label}`); };
const requireUpdate = (fn) => { if (typeof fn !== "function") throw new TypeError("update callback must be a function"); };
const toByteView = (x) => {
  if (x instanceof Uint8Array) return x;
  if (ArrayBuffer.isView(x)) return new Uint8Array(x.buffer, x.byteOffset, x.byteLength);
  if (x instanceof ArrayBuffer) return new Uint8Array(x);
  throw new TypeError("ERR_ARG: expected Uint8Array, ArrayBufferView, or ArrayBuffer");
};
const tryBytes = (raw) => {
  if (!raw) return null;
  try { const u = toByteView(raw); return u.byteLength >= OPFS_OVERHEAD && u.byteLength <= MAX_ORIGIN_BYTES ? u : null; } catch { return null; }
};
const parsePackedFrame = (dec, off = 0) => {
  const dv = new DataView(dec.buffer, dec.byteOffset + off, 20);
  return { gen: Number(dv.getBigUint64(0, true)), bootId: Number(dv.getBigUint64(8, true)), payload: dec.slice(off + 20), crc32c: dv.getUint32(16, true) };
};
const hasOpfs = () => typeof navigator !== "undefined" && typeof navigator.storage?.getDirectory === "function";

export function assertSafeU52(x, name = "value") {
  if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) throw new RangeError(`ERR_ARG: ${name} out of u52 range`);
  return x;
}

export function crc32c(bytes, offset = 0, len = undefined, mw = null) {
  const u = toByteView(bytes), n = len === undefined ? u.byteLength - offset : len;
  if (!Number.isSafeInteger(offset) || offset < 0 || offset > u.byteLength || !Number.isSafeInteger(n) || n < 0 || n > u.byteLength - offset) {
    throw new RangeError("ERR_ARG: crc32c bounds");
  }
  const fn = "browser_media_opfs_crc32c", rc = needWasm(mw, fn).callStrRc(fn, [u.subarray(offset, offset + n)]);
  if (rc < 0) throw new RangeError("ERR_ARG: crc32c input rejected");
  return rc >>> 0;
}

function checkedPayload(gen, bootId, bytes) {
  assertSafeU52(gen, "gen"); assertSafeU52(bootId, "bootId");
  const payload = toByteView(bytes), total = OPFS_OVERHEAD + payload.byteLength;
  if (total > MAX_ORIGIN_BYTES) throw new RangeError(`ERR_QUOTA: AOSOPFS1 frame (${total} B) exceeds ${MAX_ORIGIN_BYTES} B`);
  return payload;
}
export function encodeOpfsFrame(gen, bootId, payloadBytes, mw = null) {
  const payload = checkedPayload(gen, bootId, payloadBytes), total = OPFS_OVERHEAD + payload.byteLength;
  const fn = "browser_media_opfs_encode", w = needWasm(mw, fn);
  const out = w.withStrings([payload], (p) => w.callRawBytes(fn, [BigInt(gen), BigInt(bootId), ...p], w.json, total, MAX_ORIGIN_BYTES));
  if (!out || out.byteLength !== total) throw new Error("ERR_IO: AOSOPFS1 encode failed");
  return out;
}

export function decodeOpfsFrame(rawBytes, mw = null) {
  const u = tryBytes(rawBytes), w = mw || boundMediaWasm;
  if (!u || typeof w?.e?.browser_media_opfs_decode !== "function") return null;
  const dec = w.callStrRaw("browser_media_opfs_decode", [u], [], w.json, Math.max(64, u.byteLength), MAX_ORIGIN_BYTES);
  return dec && dec.byteLength >= 20 ? parsePackedFrame(dec, 0) : null;
}

export function selectAbSlot(slotABytes, slotBBytes, mw = null) {
  const w = mw || boundMediaWasm, a = tryBytes(slotABytes), b = tryBytes(slotBBytes);
  if ((!a && !b) || typeof w?.e?.browser_media_opfs_select_ab !== "function") return null;
  const cap = Math.max(64, (a?.byteLength || 0) + 1, (b?.byteLength || 0) + 1);
  const dec = w.callStrRaw("browser_media_opfs_select_ab", [a || EMPTY_U8, b || EMPTY_U8], [], w.json, cap, MAX_ORIGIN_BYTES + 1);
  return dec && dec.byteLength >= 21 ? { slot: dec[0] === 2 ? "b" : "a", frame: parsePackedFrame(dec, 1) } : null;
}

class AbPersistBase {
  constructor(kind, durable, lockName = null, mw = null) {
    Object.assign(this, { lastSlot: "b", gen: 0, bootId: 1, durable, kind, _lockName: lockName, _mw: mw, _queue: Promise.resolve() });
  }
  _enqueue(fn) {
    const run = this._lockName && typeof navigator !== "undefined" && typeof navigator.locks?.request === "function"
      ? () => navigator.locks.request(this._lockName, { mode: "exclusive" }, fn) : fn;
    const p = this._queue.then(run, run);
    this._queue = p.then(() => {}, () => {});
    return p;
  }
  _applyPick(pick) {
    if (!pick) return null;
    this.lastSlot = pick.slot; this.gen = pick.frame.gen; this.bootId = pick.frame.bootId;
    return pick.frame;
  }
  _nextFrame(bytes, faultMode = "none") {
    const payload = checkedPayload(this.gen + 1, this.bootId, bytes), w = needWasm(this._mw, "browser_media_opfs_next");
    const mode = Object.hasOwn(FAULT_MODES, faultMode) ? FAULT_MODES[faultMode] : 0n;
    const size = payload.length + OPFS_OVERHEAD, args = [this.gen, this.bootId, this.lastSlot === "a", mode];
    const out = w.callStrRaw("browser_media_opfs_next", [payload], args, w.json, size + 1);
    if (out?.length !== 1 + (mode === 1n ? size >> 1 : size) || out[0] !== (this.lastSlot === "a" ? 98 : 97)) throw new Error("ERR_IO: AOSOPFS1 encode failed");
    const gen = Number(new DataView(out.buffer, out.byteOffset + 9, 8).getBigUint64(0, true));
    return { slot: String.fromCharCode(out[0]), gen, frame: out.slice(1) };
  }
  load() { return this._enqueue(() => this._loadUnlocked()); }
  async update(transformFn) {
    requireUpdate(transformFn);
    return this._enqueue(async () => {
      const cur = await this._loadUnlocked(), payload = await transformFn(cur ? cur.payload : null);
      if (payload == null) return null;
      const { slot, gen, frame } = this._nextFrame(payload);
      await this._write(slot, frame);
      this.lastSlot = slot; this.gen = gen;
      return { slot, gen, bytes: frame.byteLength, durable: this.durable };
    });
  }
  save(payloadBytes) { return this.update(() => payloadBytes); }
}

export class MemAbPersistBackend extends AbPersistBase {
  constructor(mw = null) { super("memory-ab", false, null, mw); this.slotA = this.slotB = null; }
  _write(t, f) { if (t === "a") this.slotA = f; else this.slotB = f; }
  _loadUnlocked() { return this._applyPick(selectAbSlot(this.slotA, this.slotB, this._mw)); }
  save(payloadBytes, { faultMode = "none" } = {}) {
    return this._enqueue(() => {
      const { slot, gen, frame } = this._nextFrame(payloadBytes, faultMode), faulted = faultMode !== "none";
      this._write(slot, frame);
      if (!faulted) { this.lastSlot = slot; this.gen = gen; }
      return { slot, gen, bytes: frame.byteLength, faulted };
    });
  }
}

export class OpfsAbPersistBackend extends AbPersistBase {
  constructor(fileName = "alien_browser_state", mw = null) { checkName(fileName, "OPFS basename"); super("opfs-ab", true, `alienfs:${fileName}`, mw); this.fileName = fileName; }
  async _readFile(root, name) {
    let fh; try { fh = await root.getFileHandle(name); } catch (err) { if (err?.name === "NotFoundError") return null; throw err; }
    const file = await fh.getFile();
    return file.size >= OPFS_OVERHEAD && file.size <= MAX_ORIGIN_BYTES ? new Uint8Array(await file.arrayBuffer()) : null;
  }
  async _loadUnlocked() {
    if (!hasOpfs()) throw new Error("ERR_NOSYS: OPFS unavailable");
    const root = await navigator.storage.getDirectory();
    const [a, b] = await Promise.all([this._readFile(root, `${this.fileName}.a`), this._readFile(root, `${this.fileName}.b`)]);
    return this._applyPick(selectAbSlot(a, b, this._mw));
  }
  load() { return this._enqueue(() => hasOpfs() ? this._loadUnlocked() : null); }
  async _write(target, frame) {
    const root = await navigator.storage.getDirectory();
    const fh = await root.getFileHandle(`${this.fileName}.${target}`, { create: true });
    const w = await fh.createWritable(); await w.write(frame); await w.close();
  }
}

export class IdbPersistBackend extends AbPersistBase {
  constructor(dbName = "alien_browser_alienfs_v14", key = "alien_browser_state", mw = null) {
    checkName(key, "persistence key"); super("idb-strict", true, `alienfs-idb:${dbName}:${key}`, mw); this.dbName = dbName; this.key = key;
  }
  _txGet(mode, opts, onGot) {
    return this._enqueue(async () => {
      if (typeof indexedDB === "undefined") throw new Error("ERR_NOSYS: indexedDB unavailable");
      const db = await new Promise((resolve, reject) => {
        const req = indexedDB.open(this.dbName, 1);
        req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains("frames")) req.result.createObjectStore("frames"); };
        req.onblocked = () => reject(new Error("ERR_BUSY: indexedDB blocked"));
        req.onerror = () => reject(req.error || new Error("ERR_IO: indexedDB open failed"));
        req.onsuccess = () => resolve(req.result);
      });
      try {
        return await new Promise((resolve, reject) => {
          const tx = opts ? db.transaction("frames", mode, opts) : db.transaction("frames", mode), store = tx.objectStore("frames");
          let res = null;
          tx.oncomplete = () => resolve(res);
          tx.onabort = tx.onerror = () => reject(tx.error || new Error("ERR_IO: idb error"));
          const greq = store.get(this.key);
          greq.onerror = () => reject(greq.error || new Error("ERR_IO: idb get failed"));
          greq.onsuccess = () => {
            try { const cur = decodeOpfsFrame(greq.result || null, this._mw); if (cur) { this.gen = cur.gen; this.bootId = cur.bootId; } onGot(cur, store, (v) => { res = v; }, reject); }
            catch (err) { try { tx.abort(); } catch {} reject(err); }
          };
        });
      } finally { db.close(); }
    });
  }
  load() { return this._txGet("readonly", null, (cur, _s, setRes) => setRes(cur)); }
  async update(transformFn) {
    requireUpdate(transformFn);
    return this._txGet("readwrite", { durability: "strict" }, (cur, store, setRes, reject) => {
      const nextPayload = transformFn(cur ? cur.payload : null);
      if (nextPayload == null) { setRes(null); return; }
      const { gen: nextGen, frame } = this._nextFrame(nextPayload);
      const preq = store.put(frame, this.key);
      preq.onerror = () => reject(preq.error || new Error("ERR_IO: idb put failed"));
      preq.onsuccess = () => { this.gen = nextGen; setRes({ slot: "idb", gen: nextGen, bytes: frame.byteLength, durable: true }); };
    });
  }
}

export async function createAlienFsPersist(fileName = "alien_browser_state", mw = null) {
  checkName(fileName, "OPFS basename");
  if (mw) setPersistMediaWasm(mw);
  if (hasOpfs()) {
    let root = null, created = false; const probeName = `${fileName}.probe`;
    try {
      root = await navigator.storage.getDirectory();
      if (typeof root?.getFileHandle === "function") {
        const probe = await root.getFileHandle(probeName, { create: true }); created = true;
        if (typeof probe.createWritable === "function") return new OpfsAbPersistBackend(fileName, mw);
      }
    } catch {} finally { if (root && created) { try { await root.removeEntry(probeName); } catch {} } }
  }
  return typeof indexedDB !== "undefined" ? new IdbPersistBackend("alien_browser_alienfs_v14", fileName, mw) : new MemAbPersistBackend(mw);
}

// examples/alien_os/web_fs_persist.mjs -- AlienFS T3-Wasm Host Persistence Bridge
// OPFS A/B (`OpfsPersistBackend`), IndexedDB strict (`IdbPersistBackend`), in-memory (`MemoryPersistBackend`),
// Castagnoli CRC-32C, Section 3.1 safe-u52 guard, and zero-import Wasm32 `AlienFsWasmHost`.
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true });
export const ACC_MAX_ID = 4503599627370495;
const OPFS_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4f, 0x50, 0x46, 0x53, 0x31]), META_MAGIC = new Uint8Array([0x41, 0x4f, 0x53, 0x4d, 0x45, 0x54, 0x41, 0x31]);
const OPFS_HDR = 28, OPFS_OVH = 32, MAX_OPFS_SLOT = 16777216 + OPFS_OVH, META_LEN = 53, OPFS_NAME_RE = /^[A-Za-z0-9._-]+$/, UUID_RE = /^[0-9a-f]{32}$/;
const CRC32C_TBL = (() => { const t = new Uint32Array(256); for (let i = 0; i < 256; i++) { let c = i; for (let k = 0; k < 8; k++) c = (c & 1) ? (0x82f63b78 ^ (c >>> 1)) >>> 0 : c >>> 1; t[i] = c >>> 0; } return t; })();
export const crc32c = (b, o = 0, l = b.byteLength - o) => { let c = 0xffffffff; for (let i = o, e = o + l; i < e; i++) c = CRC32C_TBL[(c ^ b[i]) & 0xff] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; };
export const assertSafeU52 = (x, n = "value") => { if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) throw new RangeError(`ERR_ARG: ${n} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  return x; };
const optU52 = (x, n, d) => assertSafeU52(x === undefined ? d : x, n), optTyp = (x, n, d, t) => { if (x === undefined) return d; if (typeof x !== t) throw new TypeError(`ERR_ARG: ${n} must be a ${t}, got ${typeof x}`); return x; };
const optStr = (x, n, d) => optTyp(x, n, d, "string"), optBool = (x, n, d) => optTyp(x, n, d, "boolean");
const optStrArr = (x, n) => { if (x === undefined) return []; if (!Array.isArray(x) || !x.every((e) => typeof e === "string")) throw new TypeError(`ERR_ARG: ${n} must be an array of strings`); return x; };
const emptyMeta = () => ({ storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false });
const isNotFound = (e) => Boolean(e && (e.name === "NotFoundError" || e.code === "ENOENT")), hasMagic = (r, m) => m.every((b, i) => r[i] === b);
const toImgBytes = (r) => (r instanceof Uint8Array ? r.slice() : r instanceof ArrayBuffer ? new Uint8Array(r).slice() : null), corrupt = (detail) => ({ status: "corrupt", detail });
const mapLoadErr = (e) => { const m = String(e?.message || e); if (m.includes("ERR_BUSY") || m.includes("ERR_NOSYS")) throw e; return { status: "io_error", detail: m }; };
const checkPre = (fn) => { if (typeof fn === "function" && fn() !== true) throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard"); };
const encFrame = (magic, sz, fill) => { const f = new Uint8Array(sz); f.set(magic, 0); const dv = new DataView(f.buffer, f.byteOffset, f.byteLength); fill(f, dv); dv.setUint32(sz - 4, crc32c(f, 0, sz - 4), true); return f; };
const encSlot = (pay, gen, bid) => { if (pay.byteLength > 0xffffffff) throw new RangeError("ERR_ARG: OPFS payload exceeds 32-bit length field");
  return encFrame(OPFS_MAGIC, OPFS_OVH + pay.byteLength, (f, dv) => { dv.setBigUint64(8, BigInt(gen), true); dv.setBigUint64(16, BigInt(bid), true); dv.setUint32(24, pay.byteLength, true); f.set(pay, OPFS_HDR); }); };
const decSlot = (raw) => { if (!(raw instanceof Uint8Array) || raw.byteLength < OPFS_OVH || !hasMagic(raw, OPFS_MAGIC)) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength), gen = dv.getBigUint64(8, true), bid = dv.getBigUint64(16, true), n = dv.getUint32(24, true);
  return raw.byteLength !== OPFS_OVH + n || gen < 1n || gen > BigInt(ACC_MAX_ID) || bid > BigInt(ACC_MAX_ID) || crc32c(raw, 0, OPFS_HDR + n) !== dv.getUint32(OPFS_HDR + n, true) ? null : { gen: Number(gen), bootId: Number(bid),
    bytes: raw.slice(OPFS_HDR, OPFS_HDR + n) }; };
const uuidToBytes = (hex) => { const o = new Uint8Array(16); if (!hex) return o; if (typeof hex !== "string" || !UUID_RE.test(hex)) throw new RangeError("ERR_ARG: storeUuid must be empty or 32 lowercase hex chars");
  for (let i = 0; i < 16; i++) o[i] = parseInt(hex.slice(i * 2, i * 2 + 2), 16); return o; };
const bytesToUuid = (u8) => { let z = true, s = ""; for (let i = 0; i < 16; i++) { if (u8[i]) z = false; s += u8[i].toString(16).padStart(2, "0"); } return z ? "" : s; };
const scanAosbUuid = (img) => { if (!(img instanceof Uint8Array) || img.byteLength < 100) return ""; const seen = new Set();
  for (const b of [0, 4096]) for (let o = b; o + 100 <= Math.min(b + 4096, img.byteLength); o += 112) if (img[o] === 0x41 && img[o + 1] === 0x4f && img[o + 2] === 0x53 && img[o + 3] === 0x42 && new DataView(img.buffer, img.byteOffset + o,
    100).getUint32(96, true) === crc32c(img, o, 96)) seen.add(bytesToUuid(img.subarray(o + 72, o + 88)));
  return seen.size > 1 ? "conflict" : seen.size === 1 ? [...seen][0] : ""; };
const singleCand = (tag, bytes, bid, wg, recUuid, intent, quar) => { const emb = scanAosbUuid(bytes); if (emb === "conflict") return corrupt(`${tag} image has conflicting AOSB store_uuid`);
  if (recUuid && emb && recUuid !== emb) return corrupt(`${tag} storeUuid disagrees with embedded superblock`);
  const meta = { storeUuid: recUuid || emb, writeGen: wg, highestBootId: bid, intentActive: Boolean(intent), quarantined: Boolean(quar) };
  return { status: "ok", candidates: [{ bytes, bootId: bid, writeGen: wg, storeUuid: meta.storeUuid }], meta }; };
const encMeta = ({ metaGen, bootId, writeGen, intentActive, quarantined, storeUuid }) => { assertSafeU52(metaGen, "metaGen"); assertSafeU52(bootId, "bootId"); assertSafeU52(writeGen, "writeGen");
  return encFrame(META_MAGIC, META_LEN, (f, dv) => { dv.setBigUint64(8, BigInt(metaGen), true); dv.setBigUint64(16, BigInt(bootId), true); dv.setBigUint64(24, BigInt(writeGen), true);
    f[32] = (intentActive ? 1 : 0) | (quarantined ? 2 : 0); f.set(uuidToBytes(storeUuid || ""), 33); }); };
const decMeta = (raw) => { if (!(raw instanceof Uint8Array) || raw.byteLength !== META_LEN || !hasMagic(raw, META_MAGIC)) return null; const dv = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
  if (dv.getUint32(49, true) !== crc32c(raw, 0, 49)) return null; const mg = dv.getBigUint64(8, true), bid = dv.getBigUint64(16, true), wg = dv.getBigUint64(24, true), fl = raw[32];
  return mg < 1n || mg > BigInt(ACC_MAX_ID) || bid > BigInt(ACC_MAX_ID) || wg > BigInt(ACC_MAX_ID) || (fl & ~3) !== 0 ? null : { metaGen: Number(mg), bootId: Number(bid), writeGen: Number(wg), intentActive: (fl & 1) !== 0,
    quarantined: (fl & 2) !== 0, storeUuid: bytesToUuid(raw.subarray(33, 49)) }; };
const checkDesktopOpts = (opts, reqClear = false) => { if (!opts || typeof opts !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
  const expectedWriteGen = assertSafeU52(opts.expectedWriteGen ?? 0, "expectedWriteGen"), storeUuid = optStr(opts.storeUuid, "storeUuid", "");
  if (storeUuid && !UUID_RE.test(storeUuid)) throw new RangeError("ERR_ARG: storeUuid must be 32 lowercase hex chars");
  return { expectedWriteGen, storeUuid, quarantined: optBool(opts.quarantined, "quarantined", false), clearIntent: reqClear ? optBool(opts.clearIntent, "clearIntent", true) : false }; };
const assertCas = (tag, curWg, curUuid, expWg, uuid) => { if (curWg !== expWg) throw new Error(`ERR_CAS: ${tag} writeGen mismatch (expected ${expWg}, found ${curWg})`);
  if (curUuid && curUuid !== uuid) throw new Error(`ERR_CAS: ${tag} storeUuid mismatch (initialized store requires exact storeUuid)`); };

class PersistBackendBase {
  constructor(desktopMeta) { this.desktopMeta = Boolean(desktopMeta); this.saveCount = this.flushCount = 0; this._cachedMeta = emptyMeta(); }
  _needMeta(op) { if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`); }
  _checkSave(cls, bytes, bid) { if (!(bytes instanceof Uint8Array)) throw new TypeError(`ERR_ARG: ${cls}.save expects Uint8Array`); assertSafeU52(bid, "bootId"); }
  _cacheMeta(r) { this._cachedMeta = { storeUuid: r.storeUuid || "", writeGen: r.writeGen, highestBootId: Math.max(this._cachedMeta.highestBootId, r.bootId || 0), intentActive: Boolean(r.intentActive),
    quarantined: Boolean(r.quarantined) }; }
  async _metaTx(op, opts, intent, quar, both = false) { this._needMeta(op); if (!opts || typeof opts !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
    const { expectedWriteGen, storeUuid, bootId = 0, shouldCommit = null } = opts, v = checkDesktopOpts({ expectedWriteGen, storeUuid }); assertSafeU52(bootId, "bootId");
    return await this._commitMeta(v, bootId, intent, quar, shouldCommit, both); }
  getState() { return { ...this._cachedMeta }; }
  async close() {} async flush() {}
  beginWriteIntent(o) { return this._metaTx("beginWriteIntent", o, true, false, false); }
  clearWriteIntent(o) { return this._metaTx("clearWriteIntent", o, false, false, false); }
  markQuarantined(o) { return this._metaTx("markQuarantined", o, true, true, false); }
}

export class OpfsPersistBackend extends PersistBackendBase {
  constructor(fileName = "alienfs-store.img", storageOrOpts = null, maybeOpts = null) {
    if (typeof fileName !== "string" || !fileName || fileName.length > 200 || fileName === "." || fileName === ".." ||
      !OPFS_NAME_RE.test(fileName)) throw new RangeError("ERR_ARG: OpfsPersistBackend fileName must match /^[A-Za-z0-9._-]+$/ and not be '.' or '..'");
    let storage = storageOrOpts, opts = maybeOpts || {};
    if (storageOrOpts && typeof storageOrOpts === "object" && typeof storageOrOpts.getDirectory !== "function" && ("desktopMeta" in storageOrOpts || "storage" in storageOrOpts)) { opts = storageOrOpts; storage = opts.storage || null; }
    super(opts.desktopMeta);
    Object.assign(this, { fileName, storage: storage || (typeof navigator !== "undefined" ? navigator.storage : null), persistedGranted: null, _activeSlot: null, _activeMetaSlot: null, _activeGen: 0, _activeMetaGen: 0,
      _heldHandles: new Map() });
  }
  pinActiveSlot(slot, gen) { if (slot !== "a" && slot !== "b") throw new RangeError("ERR_ARG: slot must be 'a' or 'b'"); this._activeSlot = slot; this._activeGen = assertSafeU52(gen, "opfsGen"); }
  getState() { return { ...this._cachedMeta, activeSlot: this._activeSlot, activeGen: this._activeGen }; }
  markQuarantined(o) { return this._metaTx("markQuarantined", o, true, true, true); }
  _sName(s) { return `${this.fileName}.${s}`; } _mName(s) { return `${this.fileName}.meta.${s}`; }
  durabilityNote() { return "OPFS crash-atomic A/B SyncAccessHandle.flush() writes only the inactive slot with CRC-32C and flushes once; eviction resistance requires navigator.storage.persist() grant from the browser."; }
  async requestPersistentStorage() { return (this.persistedGranted = typeof this.storage?.persist === "function" ? Boolean(await this.storage.persist()) : false); }
  async close() { const errs = []; for (const [k, h] of this._heldHandles.entries()) { this._heldHandles.delete(k); try { await h.close(); } catch (e) { errs.push(e); } } if (errs.length) throw errs[0]; }
  async _openSyncHandle(name, create) {
    if (this.desktopMeta && this._heldHandles.has(name)) return { handle: this._heldHandles.get(name), held: true };
    if (typeof this.storage?.getDirectory !== "function") throw new Error("ERR_NOSYS: navigator.storage.getDirectory() unavailable");
    const root = await this.storage.getDirectory(); let fh, h;
    try { fh = await root.getFileHandle(name, { create }); } catch (e) { if (!create && isNotFound(e)) return null; throw e; }
    if (!fh) return null;
    if (typeof fh.createSyncAccessHandle !== "function") throw new Error("ERR_NOSYS: FileSystemFileHandle.createSyncAccessHandle() requires a Worker");
    try { h = await fh.createSyncAccessHandle(); } catch (e) { if (e && (e.name === "NoModificationAllowedError" || String(e.message).includes("ERR_BUSY"))) throw new Error(`ERR_BUSY: OPFS SyncAccessHandle locked for ${name}`); throw e; }
    if (this.desktopMeta) this._heldHandles.set(name, h); return { handle: h, held: this.desktopMeta };
  }
  async _withHandle(name, create, fn) { const o = await this._openSyncHandle(name, create); if (!o) { if (create) throw new Error(`ERR_IO: OPFS create handle failed for ${name}`); return null; } let pe = null;
    try { return await fn(o.handle); } catch (e) { pe = e; throw e; } finally { if (!o.held) { try { await o.handle.close(); } catch (ce) { if (!pe) throw ce; } } } }
  async _readRaw(name, maxB) { return (await this._withHandle(name, false, async (h) => { const sz = await h.getSize(); if (sz > maxB) return { exists: true, oversized: true, buf: null };
    if (!sz) return { exists: true, buf: new Uint8Array(0) }; const buf = new Uint8Array(sz), got = await h.read(buf, { at: 0 }); if (got !== sz) throw new Error(`ERR_IO: OPFS short read on ${name} (${got} != ${sz})`);
    return { exists: true, buf }; })) || { exists: false, buf: null }; }
  async _writeRaw(name, frame, pre = null) { await this._withHandle(name, true, async (h) => { checkPre(pre); if (typeof h.truncate === "function") await h.truncate(frame.byteLength); checkPre(pre);
    const w = await h.write(frame, { at: 0 }); if (w !== frame.byteLength) throw new Error(`ERR_IO: OPFS short write (${w} != ${frame.byteLength})`); await h.flush(); }); }
  async _readSlot(s) { const r = await this._readRaw(this._sName(s), MAX_OPFS_SLOT); if (r.exists && r.oversized) throw new Error(`ERR_SIZE: OPFS slot ${s} exceeds ${MAX_OPFS_SLOT} B`);
    const p = r.exists && r.buf?.byteLength > 0 ? decSlot(r.buf) : null; return p ? { slot: s, ...p } : null; }
  async _scanMeta() {
    const valid = []; let any = false;
    for (const s of ["a", "b"]) { const r = await this._readRaw(this._mName(s), META_LEN); if (!r.exists) continue; any = true; const p = !r.oversized && r.buf ? decMeta(r.buf) : null; if (p) valid.push({ slot: s, ...p }); }
    valid.sort((x, y) => y.metaGen - x.metaGen);
    const uuids = new Set(valid.map((v) => v.storeUuid).filter(Boolean)), eqDiff = valid.length === 2 && valid[0].metaGen === valid[1].metaGen && ["writeGen", "storeUuid", "bootId", "intentActive",
      "quarantined"].some((k) => valid[0][k] !== valid[1][k]);
    return { best: valid[0] || null, any, conflict: uuids.size > 1 || eqDiff, maxBid: Math.max(0, ...valid.map((v) => v.bootId)) };
  }
  async _writeMetaSlot(m, both = false, pre = null) { const inact = this._activeMetaSlot === "a" ? "b" : "a";
    for (const t of (both ? [inact, inact === "a" ? "b" : "a"] : [inact])) { const mg = assertSafeU52(this._activeMetaGen + 1, "metaGen"); await this._writeRaw(this._mName(t), encMeta({ ...m, metaGen: mg }), pre);
      this._activeMetaSlot = t; this._activeMetaGen = mg; this.flushCount += 1; } this._cacheMeta(m); }
  async _assertMetaCas(expWg, uuid) { const sc = await this._scanMeta(); if (sc.conflict) throw new Error("ERR_CORRUPT: conflicting OPFS metadata sidecars");
    if (sc.any && !sc.best) throw new Error("ERR_CORRUPT: OPFS metadata sidecars exist but none is valid"); assertCas("OPFS", sc.best ? sc.best.writeGen : 0, sc.best ? sc.best.storeUuid : "", expWg, uuid);
    if (sc.best) { this._activeMetaSlot = sc.best.slot; this._activeMetaGen = sc.best.metaGen; } return sc.best; }
  async _commitMeta(v, bid, intent, quar, pre, both) { const prev = await this._assertMetaCas(v.expectedWriteGen, v.storeUuid); if (!intent) checkPre(pre); const wg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({ bootId: Math.max(bid, prev?.bootId || 0, this._cachedMeta.highestBootId), writeGen: wg, intentActive: intent, quarantined: quar || Boolean(prev?.quarantined), storeUuid: v.storeUuid || prev?.storeUuid ||
      "" }, both, intent ? null : pre);
    return { writeGen: wg }; }
  async loadCandidates() {
    this._needMeta("loadCandidates");
    try {
      const cands = []; let anyImg = false;
      for (const s of ["a", "b"]) {
        const r = await this._readRaw(this._sName(s), MAX_OPFS_SLOT); if (!r.exists) continue;
        anyImg = true; if (r.oversized) return corrupt(`OPFS slot ${s} exceeds MAX_OPFS_SLOT_BYTES`);
        const p = r.buf?.byteLength > 0 ? decSlot(r.buf) : null;
        if (p) { const emb = scanAosbUuid(p.bytes); if (emb === "conflict") return corrupt(`OPFS slot ${s} has conflicting AOSB store_uuid`); cands.push({ slot: s, gen: p.gen, bootId: p.bootId, bytes: p.bytes, storeUuid: emb }); }
      }
      const ms = await this._scanMeta();
      if (!anyImg && !ms.any) return { status: "absent" };
      if (!cands.length) return corrupt("OPFS slot files exist but none passed CRC-32C");
      if (ms.any && !ms.best) return corrupt("OPFS metadata sidecar files exist but none passed CRC-32C");
      if (ms.conflict) return corrupt("OPFS metadata sidecars disagree at equal generation or on storeUuid");
      if (cands.length === 2 && cands[0].gen === cands[1].gen) return corrupt("OPFS slots carry equal generation");
      cands.sort((x, y) => y.gen - x.gen);
      const uuids = new Set(cands.map((c) => c.storeUuid).filter(Boolean)); if (uuids.size > 1) return corrupt("conflicting embedded store_uuid across OPFS slots");
      const emb = uuids.size === 1 ? [...uuids][0] : "", mUuid = ms.best ? ms.best.storeUuid : "";
      if (mUuid && emb && mUuid !== emb) return corrupt("OPFS metadata storeUuid disagrees with embedded superblock");
      this._activeSlot = cands[0].slot; this._activeGen = cands[0].gen; if (ms.best) { this._activeMetaSlot = ms.best.slot; this._activeMetaGen = ms.best.metaGen; }
      const meta = { storeUuid: mUuid || emb, writeGen: ms.best ? ms.best.writeGen : 0, highestBootId: Math.max(0, ...cands.map((c) => c.bootId), ms.maxBid), intentActive: Boolean(ms.best?.intentActive),
        quarantined: Boolean(ms.best?.quarantined) };
      this._cachedMeta = { ...meta }; return { status: "ok", candidates: cands, meta };
    } catch (e) { return mapLoadErr(e); }
  }
  async deleteStore() { this._needMeta("deleteStore"); await this.close(); if (typeof this.storage?.getDirectory !== "function") return; const root = await this.storage.getDirectory();
    if (typeof root.removeEntry !== "function") throw new Error("ERR_NOSYS: removeEntry unavailable"); const bad = [];
    for (const n of [this._sName("a"), this._sName("b"), this._mName("a"),
      this._mName("b")]) { try { await root.removeEntry(n); } catch (e) { if (!isNotFound(e)) bad.push(n); } } if (bad.length) throw new Error(`ERR_IO: partial OPFS store deletion (${bad.join(", ")})`);
    this._activeSlot = this._activeMetaSlot = null; this._activeGen = this._activeMetaGen = 0; this._cachedMeta = emptyMeta(); }
  async _scanSlots() { let best = null, err = null;
    for (const s of ["a", "b"]) { try { const r = await this._readSlot(s); if (r && (!best || r.gen > best.gen)) best = r; } catch (e) { if (String(e?.message).includes("ERR_NOSYS")) throw e;
      if (!err) err = e; } } if (best) { this._activeSlot = best.slot;
      this._activeGen = best.gen; return best; } if (err) throw err;
    return null; }
  async save(bytes, bootId = 0, desktopOpts = undefined) {
    this._checkSave("OpfsPersistBackend", bytes, bootId); if (bytes.byteLength + OPFS_OVH > MAX_OPFS_SLOT) throw new RangeError(`ERR_SIZE: image exceeds ${MAX_OPFS_SLOT - OPFS_OVH} B OPFS slot limit`);
    let plan = null;
    if (this.desktopMeta) { const v = checkDesktopOpts(desktopOpts, true); plan = { v, prev: await this._assertMetaCas(v.expectedWriteGen, v.storeUuid) }; }
    else if (this._activeSlot === null) { try { await this._scanSlots(); } catch (e) { if (String(e?.message).includes("ERR_NOSYS")) throw e; } }
    const gen = assertSafeU52(this._activeGen + 1, "opfsGen"), tgt = this._activeSlot === "a" ? "b" : "a";
    await this._writeRaw(this._sName(tgt), encSlot(bytes, gen, bootId)); this._activeSlot = tgt; this._activeGen = gen; this.saveCount += 1; this.flushCount += 1;
    if (!plan) return;
    const { v, prev } = plan, wg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    await this._writeMetaSlot({ bootId: Math.max(bootId, prev?.bootId || 0), writeGen: wg, intentActive: !v.clearIntent, quarantined: v.quarantined, storeUuid: v.storeUuid || prev?.storeUuid || "" });
    return { writeGen: wg, slot: tgt, gen };
  }
  async flush() { if (this._activeSlot) await this._withHandle(this._sName(this._activeSlot), false, async (h) => { await h.flush(); this.flushCount += 1; }); }
  async load() { const b = await this._scanSlots(); return b ? { bytes: b.bytes, bootId: b.bootId } : null; }
}

export class IdbPersistBackend extends PersistBackendBase {
  constructor(opts = {}) { super(opts.desktopMeta);
    Object.assign(this, { dbName: opts.dbName || "alienfs-persist", storeName: opts.storeName || "images", key: opts.key || "primary", idb: opts.indexedDB || (typeof indexedDB !== "undefined" ? indexedDB : null) }); }
  async _openDb() { if (typeof this.idb?.open !== "function") throw new Error("ERR_NOSYS: indexedDB.open() unavailable");
    return await new Promise((res, rej) => { const r = this.idb.open(this.dbName, 1); r.onupgradeneeded = () => { if (!r.result.objectStoreNames.contains(this.storeName)) r.result.createObjectStore(this.storeName); };
      r.onblocked = () => rej(new Error("ERR_BUSY: indexedDB open blocked")); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error || new Error("ERR_IO: indexedDB open failed")); }); }
  async _withDb(fn) { const db = await this._openDb(); let pe = null; try { return await fn(db); } catch (e) { pe = e; throw e; } finally { try { db.close?.(); } catch (e) { if (!pe) throw e; } } }
  _tx(db, mode, opts, lbl, body) { return new Promise((res, rej) => { const tx = opts ? db.transaction([this.storeName], mode, opts) : db.transaction([this.storeName], mode); let s = false;
    const done = (fn, a) => { if (!s) { s = true; fn(a); } }; if (mode === "readwrite") tx.oncomplete = () => done(res); tx.onerror = () => done(rej, tx.error || new Error(`ERR_IO: IDB ${lbl} tx error`));
    tx.onabort = () => done(rej, tx.error || new Error(`ERR_IO: IDB ${lbl} tx aborted`)); body(tx.objectStore(this.storeName), tx, done, res, rej); }); }
  _strictTx(lbl, body) { return this._withDb((db) => this._tx(db, "readwrite", { durability: "strict" }, lbl, body)); }
  async _casMutate(expWg, uuid, build) {
    let next = null;
    await this._strictTx("strict", (st, tx, done, _res, rej) => {
      const gr = st.get(this.key); gr.onerror = () => done(rej, gr.error || new Error("ERR_IO: IDB get failed"));
      gr.onsuccess = () => {
        const cur = gr.result || null, fail = (e) => { try { tx.abort(); } catch (_) {} return done(rej, typeof e === "string" ? new Error(e) : e); };
        if (cur && cur.writeGen !== undefined && !Number.isSafeInteger(cur.writeGen)) return fail("ERR_CORRUPT: IDB record carries an invalid writeGen");
        const cWg = cur && typeof cur.writeGen === "number" ? cur.writeGen : 0, cUuid = cur && typeof cur.storeUuid === "string" ? cur.storeUuid : "";
        try { assertCas("IDB", cWg, cUuid, expWg, uuid); } catch (e) { return fail(e); }
        if (!Number.isSafeInteger(cWg) || cWg < 0 || cWg + 1 > ACC_MAX_ID) return fail("ERR_LIMIT: IDB writeGen out of range");
        try { next = build(cur, cWg + 1, cUuid); } catch (e) { return fail(e); }
        const pr = st.put(next, this.key); if (pr && typeof pr === "object") pr.onerror = () => done(rej, pr.error || new Error("ERR_IO: IDB put failed"));
      };
    });
    this.saveCount += 1; this.flushCount += 1; this._cacheMeta(next); return { writeGen: next.writeGen };
  }
  _commitMeta(v, bid, intent, quar, pre) { return this._casMutate(v.expectedWriteGen, v.storeUuid, (cur, wg, cUuid) => { if (!intent) checkPre(pre);
    return { image: cur?.image || new Uint8Array(0), bootId: Math.max(bid, typeof cur?.bootId === "number" ? cur.bootId : 0), storeUuid: v.storeUuid || cUuid, writeGen: wg, quarantined: quar || Boolean(cur?.quarantined),
      intentActive: intent }; }); }
  async deleteStore() { this._needMeta("deleteStore"); await this._strictTx("delete", (st) => st.delete(this.key)); this._cachedMeta = emptyMeta(); }
  _readRaw(db) { return this._tx(db, "readonly", null, "readonly", (st, _tx, done, res, rej) => { const r = st.get(this.key); r.onsuccess = () => done(res, r.result || null);
    r.onerror = () => done(rej, r.error || new Error("ERR_IO: IDB read failed")); }); }
  async loadCandidates() { this._needMeta("loadCandidates");
    try { return await this._withDb(async (db) => { const v = await this._readRaw(db); if (!v) return { status: "absent" }; const b = toImgBytes(v instanceof Uint8Array || v instanceof ArrayBuffer ? v : v.image);
      if (!b?.byteLength) return corrupt("IDB record has empty or invalid image");
      const r = singleCand("IDB", b, v.bootId === undefined ? 0 : assertSafeU52(v.bootId, "bootId"), v.writeGen === undefined ? 0 : assertSafeU52(v.writeGen, "writeGen"), typeof v.storeUuid === "string" ? v.storeUuid : "",
        v.intentActive, v.quarantined);
      if (r.status === "ok") this._cachedMeta = { ...r.meta }; return r; }); } catch (e) { return mapLoadErr(e); } }
  async save(bytes, bootId = 0, desktopOpts = undefined) { this._checkSave("IdbPersistBackend", bytes, bootId);
    if (this.desktopMeta) { const v = checkDesktopOpts(desktopOpts, true);
      return await this._casMutate(v.expectedWriteGen, v.storeUuid,
        (_c, wg, cUuid) => ({ image: bytes.slice(), bootId, storeUuid: v.storeUuid || cUuid, writeGen: wg, quarantined: v.quarantined, intentActive: !v.clearIntent })); } await this._strictTx("strict", (st, _tx, done, _r,
        rej) => { const pr = st.put({ image: bytes.slice(), bootId }, this.key);
        if (pr && typeof pr === "object") pr.onerror = () => done(rej, pr.error || new Error("ERR_IO: IDB put failed")); });
    this.saveCount += 1; this.flushCount += 1; }
  async load() { return await this._withDb(async (db) => { const v = await this._readRaw(db); if (!v) return null; const d = toImgBytes(v); if (d) return { bytes: d, bootId: 0 };
    if (typeof v === "object") { let bid = v.bootId === undefined ? 0 : v.bootId;
      try { bid = assertSafeU52(bid, "bootId"); } catch (e) { throw new Error(`ERR_CORRUPT: invalid IDB bootId (${e.message})`); } const img = toImgBytes(v.image);
      if (img) return { bytes: img, bootId: bid }; } throw new Error("ERR_CORRUPT: unexpected IDB image value type"); }); }
}

export class MemoryPersistBackend extends PersistBackendBase {
  constructor(opts = {}) { super(opts.desktopMeta); this._record = null; }
  getState() { return this._record ? { storeUuid: this._record.storeUuid || "", writeGen: this._record.writeGen || 0, highestBootId: this._record.bootId || 0, intentActive: Boolean(this._record.intentActive),
    quarantined: Boolean(this._record.quarantined) } : emptyMeta(); }
  _writeRec(r) { this._record = r; this.saveCount += 1; this.flushCount += 1; }
  async _commitMeta(v, bid, intent, quar, pre) { assertCas("Memory", this._record?.writeGen || 0, this._record?.storeUuid || "", v.expectedWriteGen, v.storeUuid); if (!intent) checkPre(pre);
    const wg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._writeRec({ bytes: this._record ? this._record.bytes.slice() : new Uint8Array(0), bootId: Math.max(bid, this._record?.bootId || 0), storeUuid: v.storeUuid || this._record?.storeUuid || "", writeGen: wg, intentActive: intent,
      quarantined: quar || Boolean(this._record?.quarantined) });
    return { writeGen: wg }; }
  async loadCandidates() { this._needMeta("loadCandidates"); if (!this._record) return { status: "absent" }; if (!this._record.bytes?.byteLength) return corrupt("Memory record has empty image");
    return singleCand("Memory", this._record.bytes.slice(), this._record.bootId || 0, this._record.writeGen || 0, this._record.storeUuid || "", this._record.intentActive, this._record.quarantined); }
  async deleteStore() { this._needMeta("deleteStore"); this._record = null; }
  async save(bytes, bootId = 0, desktopOpts = undefined) { this._checkSave("MemoryPersistBackend", bytes, bootId); if (!this.desktopMeta) return this._writeRec({ bytes: bytes.slice(), bootId });
    const v = checkDesktopOpts(desktopOpts, true); assertCas("Memory", this._record?.writeGen || 0, this._record?.storeUuid || "", v.expectedWriteGen, v.storeUuid); const wg = assertSafeU52(v.expectedWriteGen + 1, "writeGen");
    this._writeRec({ bytes: bytes.slice(), bootId, storeUuid: v.storeUuid || this._record?.storeUuid || "", writeGen: wg, intentActive: !v.clearIntent, quarantined: v.quarantined }); return { writeGen: wg }; }
  async load() { return this._record ? { bytes: this._record.bytes.slice(), bootId: this._record.bootId } : null; }
  clear() { this._record = null; }
}

const unpackRec = (l) => { if (!l) return null; if (l instanceof Uint8Array) return l.byteLength ? { bytes: l, bootId: 0 } : null;
  if (typeof l === "object" && l.bytes instanceof Uint8Array) return l.bytes.byteLength ? { bytes: l.bytes, bootId: l.bootId === undefined ? 0 : assertSafeU52(l.bootId, "bootId") } : null;
  throw new Error("ERR_CORRUPT: persistence backend load() returned unexpected record shape"); };
const pickOpts = (o, spec) => { const out = {};
  for (const [k, p, key, d] of spec) { const v = o[p]; out[key] = k === "u" ? optU52(v, p, d) : k === "s" ? optStr(v, p, d) : k === "b" ? optBool(v, p, d) : k === "sa" ? optStrArr(v, p) : assertSafeU52(v, p); } return out; };
const spReq = (op, o, spec = []) => { const r = { op, space_id: assertSafeU52(o.spaceId, "spaceId"), now_ms: optU52(o.nowMs, "nowMs", 0), ...pickOpts(o, spec) }; if (o.slot !== undefined) r.slot = assertSafeU52(o.slot, "slot");
  if (o.callerDom !== undefined) r.caller_dom = assertSafeU52(o.callerDom, "callerDom"); return r; };

export class AlienFsWasmHost {
  constructor(wasmModule, instance, backend, opts = {}) { Object.assign(this, { wasmModule, backend, autoPersist: opts.autoPersist !== false, reloadCount: 0, lastBootId: 0 }); this._bind(instance); }
  _bind(inst) { this.instance = inst; this.e = inst.exports; this.e.alien_lib_init?.(); }
  static async create({ wasmBytes, backend = new MemoryPersistBackend(), usableBytes = 262144, autoPersist = true }) {
    assertSafeU52(usableBytes, "usableBytes"); if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) throw new TypeError("ERR_ARG: wasmBytes must be Uint8Array or ArrayBuffer");
    const mod = await WebAssembly.compile(wasmBytes instanceof Uint8Array ? wasmBytes : new Uint8Array(wasmBytes)), imps = WebAssembly.Module.imports(mod);
    if (imps.length) throw new Error(`ERR_CORRUPT: fs_wasm.wasm must have zero imports, found ${imps.length}`);
    const host = new AlienFsWasmHost(mod, await WebAssembly.instantiate(mod, {}), backend, { autoPersist }), ex = unpackRec(await backend.load());
    if (ex) host._loadImg(ex.bytes, ex.bootId); else { const rc = Number(host.e.fs_wasm_init(BigInt(usableBytes))); if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_init(${usableBytes}) failed with ${rc}`); }
    host._syncBid(true, ex ? "mounted" : "initialized"); if (autoPersist) await host.persist(); return host;
  }
  _live() { if (!this.instance || !this.e) throw new Error("ERR_STATE: Wasm instance is destroyed"); }
  _syncBid(strict = false, lbl = "") { const st = this.status(); if (st?.ok && typeof st.boot_id === "number") this.lastBootId = assertSafeU52(st.boot_id, "lastBootId");
    else if (strict) throw new Error(`ERR_STATE: ${lbl} Wasm store returned invalid status`); return st; }
  _checkMemSpan(ptr, len, lbl) { if (typeof ptr !== "number" || !Number.isInteger(ptr) || typeof len !== "number" || !Number.isInteger(len) || len < 0) throw new Error(`ERR_STATE: ${lbl} invalid linear-memory span`);
    const u = ptr >>> 0, m = this.e.memory.buffer.byteLength; if (u === 0 || u + len > m) throw new Error(`ERR_STATE: ${lbl} out-of-bounds linear memory`); return u; }
  _allocBytes(b) { const n = b.byteLength, al = n || 1, rp = this.e.alien_wasm_alloc(al); if (typeof rp !== "number" || (rp >>> 0) === 0) throw new Error("ERR_NOMEM: alien_wasm_alloc failed"); const u = rp >>> 0;
    try { this._checkMemSpan(u, al, "_allocBytes"); if (n > 0) new Uint8Array(this.e.memory.buffer, u, n).set(b); return u; } catch (e) { try { this.e.alien_wasm_free(u, al); } catch (_) {} throw e; } }
  _withBytes(b, fn) { const p = this._allocBytes(b); try { return fn(p); } finally { this.e.alien_wasm_free(p, b.byteLength || 1); } }
  _loadImg(b, prev = 0) { this._live(); assertSafeU52(b.byteLength, "imageBytes.length"); assertSafeU52(prev, "prevBootId");
    if (typeof this.e.fs_wasm_set_prev_boot_id === "function" && prev > 0) { const s = Number(this.e.fs_wasm_set_prev_boot_id(BigInt(prev)));
      if (s !== 0) throw new Error(`ERR_ARG: fs_wasm_set_prev_boot_id failed with ${s}`); } this._withBytes(b, (p) => { const rc = Number(this.e.fs_wasm_load_image(p, BigInt(b.byteLength)));
        if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_load_image failed with ${rc}`); }); }
  exportImage() { this._live(); const p = Number(this.e.fs_wasm_export_image_ptr()), n = Number(this.e.fs_wasm_export_image_len()); if (n <= 0) throw new Error("ERR_STATE: exportImage returned invalid span");
    return new Uint8Array(this.e.memory.buffer, this._checkMemSpan(p, n, "exportImage"), n).slice(); }
  async persist() { const img = this.exportImage(); if (this.lastBootId <= 0) this._syncBid(); await this.backend.save(img, this.lastBootId); return img.byteLength; }
  async reload() { if (this.instance && this.e) this._syncBid(); this.instance = this.e = null; const sv = unpackRec(await this.backend.load()); if (!sv) throw new Error("ERR_NOT_FOUND: persistence backend holds no saved media image");
    this._bind(await WebAssembly.instantiate(this.wasmModule, {})); this._loadImg(sv.bytes, Math.max(this.lastBootId, sv.bootId)); this.reloadCount += 1; const st = this._syncBid(); if (this.autoPersist) await this.persist(); return st; }
  execRawJson(raw) { this._live(); if (typeof raw !== "string") throw new TypeError("ERR_ARG: rawJson must be a string"); const b = TE.encode(raw);
    return this._withBytes(b, (p) => { const rn = Number(this.e.fs_wasm_cmd(p, BigInt(b.byteLength))); if (rn < 0) throw new Error(`ERR_STATE: fs_wasm_cmd returned ${rn}`);
      const rp = Number(this.e.fs_wasm_resp_ptr()), sl = Number(this.e.fs_wasm_resp_len()); if (sl !== rn) throw new Error("ERR_STATE: invalid response buffer");
      return JSON.parse(TD.decode(new Uint8Array(this.e.memory.buffer, this._checkMemSpan(rp, rn, "execRawJson"), rn).slice())); }); }
  _call(req) { return this.execRawJson(JSON.stringify(req)); }
  async _exec(p, mut = false, onChg = false) { const r = this._call(p), chg = onChg ? (r && (r.outcome_kind === 2 || r.media_changed === true)) : (r &&
    (r.ok === true || r.outcome_kind === 2 || r.committed === true || r.media_changed === true));
    if (mut && this.autoPersist && chg) await this.persist(); return r; }
  async createSpace(o = {}) { const r = { op: "create_space", ...pickOpts(o,
    [["s", "name", "name", "space"], ["u", "ownerDom", "owner_dom", 1], ["u", "minCls", "min_cls", 0], ["u", "maxBytes", "max_bytes", 65536], ["u", "maxSnapBytes", "max_snap_bytes", 32768], ["u", "maxObjs", "max_objs", 64], ["u",
      "maxSnapshots", "max_snapshots", 4], ["u", "maxCkptBytes", "max_ckpt_bytes", 4096], ["u", "chunkSize", "chunk_size", 4096]]) };
    if (o.callerDom !== undefined) r.caller_dom = assertSafeU52(o.callerDom, "callerDom"); if (o.nowMs !== undefined) r.now_ms = assertSafeU52(o.nowMs, "nowMs"); return await this._exec(r, true); }
  async put(o = {}) { return await this._exec(spReq("put", o,
    [["u", "typeBit", "type_bit", 2], ["u", "reqCls", "req_cls", 0], ["u", "reqSinks", "req_sinks", 63], ["s", "label", "label", "obj"], ["sa", "tags", "tags"], ["b", "isLog", "is_log", false], ["s", "payload", "payload", ""]]), true); }
  read(o = {}) { return this._call(spReq("read", o, [["r", "objId", "obj_id"]])); }
  query(o = {}) { return this._call(spReq("query", o, [["s", "tag", "tag", ""], ["s", "labelPrefix", "label_prefix", ""], ["u", "typeMask", "type_mask", 0], ["s", "sortBy", "sort_by", "obj_id"], ["u", "limit", "limit", 64],
    ["u", "offset", "offset", 0]])); }
  async snapshot(o = {}) { return await this._exec(spReq("snapshot", o, [["s", "name", "name", "snap-1"]]), true); }
  async logAppend(o = {}) { return await this._exec(spReq("log_append", o, [["r", "objId", "obj_id"], ["s", "entry", "entry", ""]]), true, true); }
  async logFlush(o = {}) { return await this._exec(spReq("log_flush", o, [["r", "objId", "obj_id"]]), true); }
  logRead(o = {}) { return this._call(spReq("log_read", o, [["r", "objId", "obj_id"], ["u", "startOff", "start_off", 0], ["u", "maxBytes", "max_bytes", 4096]])); }
  async compact() { return await this._exec({ op: "compact" }, true); }
  compatRead(o = {}) { return this._call(spReq("compat_read", o, [["s", "path", "path", ""]])); }
  shellStatus(cmd = "ps") { return this._call({ op: "shell_status", cmd: optStr(cmd, "cmd", "ps") }); }
  status(nowMs) { return this._call(nowMs !== undefined ? { op: "status", now_ms: assertSafeU52(nowMs, "nowMs") } : { op: "status" }); }
}

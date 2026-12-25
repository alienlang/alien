// examples/alien_os/web_fs_persist.mjs -- AlienFS T3-Wasm Host Persistence Bridge
// OPFS A/B (`OpfsPersistBackend`), IndexedDB strict (`IdbPersistBackend`), in-memory (`MemoryPersistBackend`) and the zero-import
// Wasm32 `AlienFsWasmHost`. Framing, CRC-32C, superblock scans and mount decisions are Pure Alien (desktop_ui_persist.aln).
import { hexBytes, ui } from "./desktop/web/desktop_core.mjs";
const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true });
export const ACC_MAX_ID = 4503599627370495;
const HDR = 28, OVH = 32, MAX_SLOT = 16777216 + OVH, META_LEN = 53, NAME_RE = /^[A-Za-z0-9._-]+$/, UUID_RE = /^[0-9a-f]{32}$/, AB = ["a", "b"];
export const crc32c = (b, o = 0, l = b.byteLength - o) => ui("crc32c", null, b.subarray(o, o + l));
export const assertSafeU52 = (x, n = "value") => { if (typeof x !== "number" || !Number.isSafeInteger(x) || x < 0 || x > ACC_MAX_ID) throw new RangeError(`ERR_ARG: ${n} must be a safe integer in [0, ${ACC_MAX_ID}], got ${String(x)}`);
  return x; };
const opt = (x, n, d, t) => { if (x === undefined) return d; if (typeof x !== t) throw new TypeError(`ERR_ARG: ${n} must be a ${t}, got ${typeof x}`); return x; }, msgOf = (e) => String(e?.message || e);
const emptyMeta = () => ({ storeUuid: "", writeGen: 0, highestBootId: 0, intentActive: false, quarantined: false }), corrupt = (detail) => ({ status: "corrupt", detail }), other = (s) => (s === "a" ? "b" : "a");
const isNotFound = (e) => Boolean(e && (e.name === "NotFoundError" || e.code === "ENOENT")), toImgBytes = (r) => (r instanceof Uint8Array ? r.slice() : r instanceof ArrayBuffer ? new Uint8Array(r).slice() : null);
const checkPre = (fn) => { if (typeof fn === "function" && fn() !== true) throw new Error("ERR_STATE: clearWriteIntent aborted by pre-commit guard"); };
const encSlot = (pay, gen, bid) => { const [hdr, crc] = ui("slot_hdr", { gen, bootId: bid }, pay), f = new Uint8Array(OVH + pay.byteLength); f.set(hexBytes(hdr)); f.set(pay, HDR); new DataView(f.buffer).setUint32(HDR + pay.byteLength, crc,
  true); return f; };
const decSlot = (raw) => { const r = raw?.byteLength ? ui("slot_dec", null, raw) : null; return r && { gen: r.gen, bootId: r.bootId, uuid: r.uuid, bytes: raw.slice(HDR, HDR + r.len) }; };
const checkOpts = (o, clear = false) => { if (!o || typeof o !== "object") throw new TypeError("ERR_ARG: desktopMeta mode requires options object");
  const expectedWriteGen = assertSafeU52(o.expectedWriteGen ?? 0, "expectedWriteGen"), storeUuid = opt(o.storeUuid, "storeUuid", "", "string");
  if (storeUuid && !UUID_RE.test(storeUuid)) throw new RangeError("ERR_ARG: storeUuid must be 32 lowercase hex chars");
  return { expectedWriteGen, storeUuid, quarantined: opt(o.quarantined, "quarantined", false, "boolean"), clearIntent: clear && opt(o.clearIntent, "clearIntent", true, "boolean") }; };
const cnt = (v, n) => assertSafeU52(v === undefined ? 0 : v, n);
const assertCas = (tag, wg, uuid, v) => { if (wg !== v.expectedWriteGen) throw new Error(`ERR_CAS: ${tag} writeGen mismatch (expected ${v.expectedWriteGen}, found ${wg})`);
  if (uuid && uuid !== v.storeUuid) throw new Error(`ERR_CAS: ${tag} storeUuid mismatch (initialized store requires exact storeUuid)`);
  if (tag === "IDB" && wg >= ACC_MAX_ID) throw new Error("ERR_LIMIT: IDB writeGen out of range"); return assertSafeU52(wg + 1, "writeGen"); };

class PersistBackendBase {
  constructor(desktopMeta) { this.desktopMeta = Boolean(desktopMeta); this.saveCount = this.flushCount = 0; this._cachedMeta = emptyMeta(); }
  _needMeta(op) { if (!this.desktopMeta) throw new Error(`ERR_STATE: ${op} requires { desktopMeta: true }`); }
  _checkSave(bytes, bid) { if (!(bytes instanceof Uint8Array)) throw new TypeError(`ERR_ARG: ${this.constructor.name}.save expects Uint8Array`); assertSafeU52(bid, "bootId"); }
  _saved() { this.saveCount += 1; this.flushCount += 1; }
  _cacheMeta(r) { this._cachedMeta = { storeUuid: r.storeUuid || "", writeGen: r.writeGen, highestBootId: Math.max(this._cachedMeta.highestBootId, r.bootId || 0), intentActive: Boolean(r.intentActive), quarantined: Boolean(r.quarantined) };
    }
  async _metaTx(op, opts, intent, quar) { this._needMeta(op); const v = checkOpts(opts && { expectedWriteGen: opts.expectedWriteGen, storeUuid: opts.storeUuid });
    return await this._commitMeta(v, cnt(opts.bootId, "bootId"), intent, quar, intent ? null : opts.shouldCommit); }
  async loadCandidates() { this._needMeta("loadCandidates"); try { return await this._candidates(); } catch (e) { if (/ERR_BUSY|ERR_NOSYS/.test(msgOf(e))) throw e; return { status: "io_error", detail: msgOf(e) }; } }
  getState() { return { ...this._cachedMeta }; }
  async close() {} async flush() {}
  beginWriteIntent(o) { return this._metaTx("beginWriteIntent", o, true, false); }
  clearWriteIntent(o) { return this._metaTx("clearWriteIntent", o, false, false); }
  markQuarantined(o) { return this._metaTx("markQuarantined", o, true, true); }
}

export class OpfsPersistBackend extends PersistBackendBase {
  constructor(fileName = "alienfs-store.img", storageOrOpts = null, maybeOpts = null) {
    if (typeof fileName !== "string" || fileName.length > 200 || /^\.{0,2}$/.test(fileName) || !NAME_RE.test(fileName)) throw new RangeError("ERR_ARG: OpfsPersistBackend fileName must match /^[A-Za-z0-9._-]+$/ and not be '.' or '..'");
    const isOpts = storageOrOpts && typeof storageOrOpts.getDirectory !== "function" && ("desktopMeta" in storageOrOpts || "storage" in storageOrOpts), opts = (isOpts ? storageOrOpts : maybeOpts) || {}; super(opts.desktopMeta);
    Object.assign(this, { fileName, storage: (isOpts ? opts.storage : storageOrOpts) || (typeof navigator !== "undefined" ? navigator.storage : null), persistedGranted: null, _activeSlot: null, _activeMetaSlot: null, _activeGen: 0,
      _activeMetaGen: 0, _heldHandles: new Map() });
  }
  pinActiveSlot(slot, gen) { if (!AB.includes(slot)) throw new RangeError("ERR_ARG: slot must be 'a' or 'b'"); this._activeSlot = slot; this._activeGen = assertSafeU52(gen, "opfsGen"); }
  getState() { return { ...this._cachedMeta, activeSlot: this._activeSlot, activeGen: this._activeGen }; }
  _sName(s) { return `${this.fileName}.${s}`; } _mName(s) { return `${this.fileName}.meta.${s}`; }
  durabilityNote() { return "OPFS crash-atomic A/B SyncAccessHandle.flush() writes only the inactive slot with CRC-32C and flushes once; eviction resistance requires navigator.storage.persist() grant from the browser."; }
  async requestPersistentStorage() { return (this.persistedGranted = typeof this.storage?.persist === "function" ? Boolean(await this.storage.persist()) : false); }
  async close() { const errs = []; for (const [k, h] of [...this._heldHandles]) { this._heldHandles.delete(k); try { await h.close(); } catch (e) { errs.push(e); } } if (errs.length) throw errs[0]; }
  async _root() { if (typeof this.storage?.getDirectory !== "function") throw new Error("ERR_NOSYS: navigator.storage.getDirectory() unavailable"); return this.storage.getDirectory(); }
  // SyncAccessHandle of name, or null when absent. desktopMeta mode holds handles for the session as a writer fence.
  async _openSyncHandle(name, create) {
    if (this._heldHandles.has(name)) return { handle: this._heldHandles.get(name) }; const root = await this._root(); let fh = null, handle;
    try { fh = await root.getFileHandle(name, { create }); } catch (e) { if (create || !isNotFound(e)) throw e; } if (!fh) { if (create) throw new Error(`ERR_IO: OPFS create handle failed for ${name}`); return null; }
    if (typeof fh.createSyncAccessHandle !== "function") throw new Error("ERR_NOSYS: FileSystemFileHandle.createSyncAccessHandle() requires a Worker");
    try { handle = await fh.createSyncAccessHandle(); } catch (e) { throw e?.name === "NoModificationAllowedError" || msgOf(e).includes("ERR_BUSY") ? new Error(`ERR_BUSY: OPFS SyncAccessHandle locked for ${name}`) : e; }
    if (this.desktopMeta) this._heldHandles.set(name, handle); return { handle };
  }
  async _withHandle(name, create, fn) { const o = await this._openSyncHandle(name, create); if (!o) return null; let pe = null;
    try { return await fn(o.handle); } catch (e) { pe = e; throw e; } finally { if (!this.desktopMeta) { try { await o.handle.close(); } catch (ce) { if (!pe) throw ce; } } } }
  // Raw file bytes, null when absent, or "oversized" above maxB.
  _readRaw(name, maxB) { return this._withHandle(name, false, async (h) => { const sz = await h.getSize(); if (sz > maxB) return "oversized"; const buf = new Uint8Array(sz), got = sz ? await h.read(buf, { at: 0 }) : 0;
    if (got !== sz) throw new Error(`ERR_IO: OPFS short read on ${name} (${got} != ${sz})`); return buf; }); }
  _writeRaw(name, frame, pre = null) { return this._withHandle(name, true, async (h) => { checkPre(pre); if (typeof h.truncate === "function") await h.truncate(frame.byteLength); checkPre(pre);
    const w = await h.write(frame, { at: 0 }); if (w !== frame.byteLength) throw new Error(`ERR_IO: OPFS short write (${w} != ${frame.byteLength})`); await h.flush(); this.flushCount += 1; }); }
  async _scanMeta() {
    const got = []; for (const s of AB) { const r = await this._readRaw(this._mName(s), META_LEN), m = r?.byteLength ? ui("meta_dec", null, r) : null; got.push({ there: r !== null, m: m && { slot: s, ...m } }); }
    return { any: got.some((g) => g.there), ...ui("meta_pick", got.map((g) => g.m)) };
  }
  _adoptMeta(best) { if (best) { this._activeMetaSlot = best.slot; this._activeMetaGen = best.metaGen; } return best; }
  async _assertMetaCas(v) { const sc = await this._scanMeta(); if (sc.conflict) throw new Error("ERR_CORRUPT: conflicting OPFS metadata sidecars");
    if (sc.any && !sc.best) throw new Error("ERR_CORRUPT: OPFS metadata sidecars exist but none is valid");
    assertCas("OPFS", sc.best?.writeGen ?? 0, sc.best?.storeUuid ?? "", v); return this._adoptMeta(sc.best); }
  async _writeMetaSlot(m, both, pre) { const t = other(this._activeMetaSlot === "a" ? "a" : "b");
    for (const s of both ? [t, other(t)] : [t]) { const mg = assertSafeU52(this._activeMetaGen + 1, "metaGen"); await this._writeRaw(this._mName(s), hexBytes(ui("meta_enc", { ...m, metaGen: mg })), pre); this._activeMetaSlot = s;
      this._activeMetaGen = mg; }
    this._cacheMeta(m); return { writeGen: m.writeGen }; }
  async _commitMeta(v, bid, intent, quar, pre) { const prev = await this._assertMetaCas(v); checkPre(pre);
    return this._writeMetaSlot({ bootId: Math.max(bid, prev?.bootId || 0, this._cachedMeta.highestBootId), writeGen: assertSafeU52(v.expectedWriteGen + 1, "writeGen"), intentActive: intent, quarantined: quar || Boolean(prev?.quarantined),
      storeUuid: v.storeUuid || prev?.storeUuid || "" }, quar, pre); }
  async _candidates() {
    const cs = []; let anyImg = false;
    for (const s of AB) { const r = await this._readRaw(this._sName(s), MAX_SLOT); if (r === null) continue; anyImg = true; if (r === "oversized") return corrupt(`OPFS slot ${s} exceeds MAX_OPFS_SLOT_BYTES`); const p = decSlot(r);
      if (p) cs.push({ slot: s, ...p }); }
    const scan = await this._scanMeta(), v = ui("slots_pick", { slots: cs.map(({ gen, bootId, uuid }) => ({ gen, bootId, uuid })), anyImg, anyMeta: scan.any, scan }); if (v.status !== "ok") return v;
    const candidates = v.order.map((i) => ({ slot: cs[i].slot, gen: cs[i].gen, bootId: cs[i].bootId, bytes: cs[i].bytes, storeUuid: cs[i].uuid }));
    this._activeSlot = candidates[0].slot; this._activeGen = candidates[0].gen; this._adoptMeta(scan.best); this._cachedMeta = { ...v.meta }; return { status: "ok", candidates, meta: v.meta };
  }
  async deleteStore() { this._needMeta("deleteStore"); await this.close(); if (typeof this.storage?.getDirectory !== "function") return; const root = await this.storage.getDirectory(), bad = [];
    if (typeof root.removeEntry !== "function") throw new Error("ERR_NOSYS: removeEntry unavailable");
    for (const n of AB.flatMap((s) => [this._sName(s), this._mName(s)])) try { await root.removeEntry(n); } catch (e) { if (!isNotFound(e)) bad.push(n);
      } if (bad.length) throw new Error(`ERR_IO: partial OPFS store deletion (${bad.join(", ")})`);
    this._activeSlot = this._activeMetaSlot = null; this._activeGen = this._activeMetaGen = 0; this._cachedMeta = emptyMeta(); }
  async _scanSlots() { let best = null, err = null;
    for (const s of AB) try { const r = await this._readRaw(this._sName(s), MAX_SLOT); if (r === "oversized") throw new Error(`ERR_SIZE: OPFS slot ${s} exceeds ${MAX_SLOT} B`); const p = decSlot(r);
      if (p && (!best || p.gen > best.gen)) best = { slot: s, ...p }; }
      catch (e) { if (msgOf(e).includes("ERR_NOSYS")) throw e; err ||= e; }
    if (best) this.pinActiveSlot(best.slot, best.gen); else if (err) throw err; return best; }
  async save(bytes, bootId = 0, desktopOpts = undefined) {
    this._checkSave(bytes, bootId); if (bytes.byteLength + OVH > MAX_SLOT) throw new RangeError(`ERR_SIZE: image exceeds ${MAX_SLOT - OVH} B OPFS slot limit`);
    const v = this.desktopMeta ? checkOpts(desktopOpts, true) : null, prev = v && await this._assertMetaCas(v); if (!v && this._activeSlot === null) try { await this._scanSlots(); } catch (e) { if (msgOf(e).includes("ERR_NOSYS")) throw e; }
    const gen = assertSafeU52(this._activeGen + 1, "opfsGen"), slot = this._activeSlot === "a" ? "b" : "a"; await this._writeRaw(this._sName(slot), encSlot(bytes, gen, bootId)); this._activeSlot = slot; this._activeGen = gen;
      this.saveCount += 1; if (!v) return;
    const { writeGen } = await this._writeMetaSlot({ bootId: Math.max(bootId, prev?.bootId || 0), writeGen: assertSafeU52(v.expectedWriteGen + 1, "writeGen"), intentActive: !v.clearIntent, quarantined: v.quarantined,
      storeUuid: v.storeUuid || prev?.storeUuid || "" }, false, null);
    return { writeGen, slot, gen };
  }
  async flush() { if (this._activeSlot) await this._withHandle(this._sName(this._activeSlot), false, async (h) => { await h.flush(); this.flushCount += 1; }); }
  async load() { const b = await this._scanSlots(); return b && { bytes: b.bytes, bootId: b.bootId }; }
}

// One-record stores share save, intent and candidate logic over three primitives: _get(), _put(rec) and _cas(v, build).
class RecordBackend extends PersistBackendBase {
  _commitMeta(v, bid, intent, quar, pre) { return this._cas(v, (cur, writeGen) => { checkPre(pre);
    return { image: cur?.image || new Uint8Array(0), bootId: Math.max(bid, cur?.bootId || 0), storeUuid: v.storeUuid || cur?.storeUuid || "", writeGen, quarantined: quar || Boolean(cur?.quarantined), intentActive: intent }; }); }
  async save(bytes, bootId = 0, desktopOpts = undefined) { this._checkSave(bytes, bootId); if (!this.desktopMeta) { await this._put({ image: bytes.slice(), bootId }); return this._saved(); } const v = checkOpts(desktopOpts, true);
    return await this._cas(v, (cur, writeGen) => ({ image: bytes.slice(), bootId, storeUuid: v.storeUuid || cur?.storeUuid || "", writeGen, quarantined: v.quarantined, intentActive: !v.clearIntent })); }
  async _candidates() {
    const r = await this._get(); if (!r) return { status: "absent" }; const raw = toImgBytes(r) || toImgBytes(r.image); if (!raw?.byteLength) return corrupt(`${this.tag} record has empty or invalid image`);
    const bootId = cnt(r.bootId, "bootId"), writeGen = cnt(r.writeGen, "writeGen"), p = ui("single_pick", { tag: this.tag, uuid: typeof r.storeUuid === "string" ? r.storeUuid : "" }, raw.subarray(0, 8192));
      if (p.status !== "ok") return p;
    const meta = { storeUuid: p.storeUuid, writeGen, highestBootId: bootId, intentActive: Boolean(r.intentActive), quarantined: Boolean(r.quarantined) }; this._cachedMeta = { ...meta };
    return { status: "ok", candidates: [{ bytes: raw, bootId, writeGen, storeUuid: p.storeUuid }], meta };
  }
  async load() { const r = await this._get(); if (!r) return null; const whole = toImgBytes(r), img = whole || toImgBytes(r.image); let bootId = 0;
    if (!whole) try { bootId = cnt(r.bootId, "bootId"); } catch (e) { throw new Error(`ERR_CORRUPT: invalid ${this.tag} bootId (${e.message})`);
      } if (!img) throw new Error(`ERR_CORRUPT: unexpected ${this.tag} image value type`); return { bytes: img, bootId }; }
  async deleteStore() { this._needMeta("deleteStore"); await this._del(); this._cachedMeta = emptyMeta(); }
}

export class IdbPersistBackend extends RecordBackend {
  constructor(opts = {}) { super(opts.desktopMeta);
    Object.assign(this, { tag: "IDB", dbName: opts.dbName || "alienfs-persist", storeName: opts.storeName || "images", key: opts.key || "primary", idb: opts.indexedDB || (typeof indexedDB !== "undefined" ? indexedDB : null) }); }
  async _withDb(fn) { if (typeof this.idb?.open !== "function") throw new Error("ERR_NOSYS: indexedDB.open() unavailable");
    const db = await new Promise((res, rej) => { const r = this.idb.open(this.dbName, 1); r.onupgradeneeded = () => { if (!r.result.objectStoreNames.contains(this.storeName)) r.result.createObjectStore(this.storeName); };
      r.onblocked = () => rej(new Error("ERR_BUSY: indexedDB open blocked")); r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error || new Error("ERR_IO: indexedDB open failed")); }); let pe = null;
    try { return await fn(db); } catch (e) { pe = e; throw e; } finally { try { db.close?.(); } catch (e) { if (!pe) throw e; } } }
  // One transaction; readwrite uses strict durability and resolves only on commit. body(store, fail, done) may settle it early.
  _tx(mode, body) { return this._withDb((db) => new Promise((res, rej) => {
    const rw = mode === "readwrite", tx = rw ? db.transaction([this.storeName], mode, { durability: "strict" }) : db.transaction([this.storeName], mode); let s = false;
    const settle = (fn, a) => { if (!s) { s = true; fn(a); } }, bad = (what) => () => settle(rej, tx.error || new Error(`ERR_IO: IDB ${mode} tx ${what}`)); if (rw) tx.oncomplete = () => settle(res); tx.onerror = bad("error");
      tx.onabort = bad("aborted");
    const watch = (r, ok) => { if (r && typeof r === "object") { r.onerror = () => settle(rej, r.error || new Error("ERR_IO: IDB request failed")); if (ok) r.onsuccess = () => ok(r.result || null); } };
    body(tx.objectStore(this.storeName), watch, (v) => settle(res, v), (e) => { try { tx.abort(); } catch (_) {} settle(rej, e); });
  })); }
  _get() { return this._tx("readonly", (st, watch, done) => watch(st.get(this.key), done)); } _put(rec) { return this._tx("readwrite", (st, watch) => watch(st.put(rec, this.key))); } _del() { return this._tx("readwrite", (st) => {
    st.delete(this.key); }); }
  async _cas(v, build) {
    let next = null;
    await this._tx("readwrite", (st, watch, _done, fail) => watch(st.get(this.key), (cur) => { try { if (cur?.writeGen !== undefined &&
      !Number.isSafeInteger(cur.writeGen)) throw new Error("ERR_CORRUPT: IDB record carries an invalid writeGen");
      next = build(cur, assertCas("IDB", cur?.writeGen ?? 0, typeof cur?.storeUuid === "string" ? cur.storeUuid : "", v)); } catch (e) { return fail(e); } watch(st.put(next, this.key)); }));
    this._saved(); this._cacheMeta(next); return { writeGen: next.writeGen };
  }
}

export class MemoryPersistBackend extends RecordBackend {
  constructor(opts = {}) { super(opts.desktopMeta); this.tag = "Memory"; this._record = null; }
  getState() { const r = this._record; return r ? { storeUuid: r.storeUuid || "", writeGen: r.writeGen || 0, highestBootId: r.bootId || 0, intentActive: Boolean(r.intentActive), quarantined: Boolean(r.quarantined) } : emptyMeta(); }
  async _get() { return this._record; } async _put(rec) { this._record = rec; } async _del() { this._record = null; } clear() { this._record = null; }
  async _cas(v, build) { const wg = assertCas("Memory", this._record?.writeGen || 0, this._record?.storeUuid || "", v); this._record = build(this._record, wg); this._saved(); return { writeGen: wg }; }
}

const unpackRec = (l) => { if (!l) return null; const b = l instanceof Uint8Array ? l : l.bytes; if (!(b instanceof Uint8Array)) throw new Error("ERR_CORRUPT: persistence backend load() returned unexpected record shape");
  return b.byteLength ? { bytes: b, bootId: cnt(l.bootId, "bootId") } : null; };
// Only these caller fields reach the guest, under the names given here; the operation itself is never caller-controlled.
const FS_FIELDS = "spaceId,objId,slot,callerDom,nowMs,name,ownerDom,minCls,maxBytes,maxSnapBytes,maxObjs,maxSnapshots,maxCkptBytes,chunkSize,typeBit,reqCls,reqSinks,label,tags,isLog,payload,tag,labelPrefix,typeMask,sortBy,limit,offset,entry,startOff,path,cmd"
  .split(",").map((k) => [k, k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`)]);
// Read each field once, so the checked value is the one sent. Values JSON would drop or change are refused, never defaulted.
const wire = (op, o, need) => { const r = { op }; for (const [k, w] of FS_FIELDS) { let v = o[k]; if (need.includes(k)) assertSafeU52(v, k); if (v === undefined) continue; if (Array.isArray(v)) v = [...v];
  if (!(typeof v === "string" || typeof v === "boolean" || Number.isFinite(v) || (Array.isArray(v) && v.every((e) => typeof e === "string")))) throw new TypeError(`ERR_ARG: ${k} has an unsupported type`); r[w] = v; } return r; };

// Node / browser host of fs_wasm.wasm. The guest owns defaults and field validation; an ERR_ARG reply is thrown.
export class AlienFsWasmHost {
  constructor(wasmModule, instance, backend, opts = {}) { Object.assign(this, { wasmModule, backend, autoPersist: opts.autoPersist !== false, reloadCount: 0, lastBootId: 0 }); this._bind(instance); }
  _bind(inst) { this.instance = inst; this.e = inst.exports; this.e.alien_lib_init?.(); }
  static async create({ wasmBytes, backend = new MemoryPersistBackend(), usableBytes = 262144, autoPersist = true }) {
    assertSafeU52(usableBytes, "usableBytes"); if (!(wasmBytes instanceof Uint8Array) && !(wasmBytes instanceof ArrayBuffer)) throw new TypeError("ERR_ARG: wasmBytes must be Uint8Array or ArrayBuffer");
    const mod = await WebAssembly.compile(wasmBytes), imps = WebAssembly.Module.imports(mod); if (imps.length) throw new Error(`ERR_CORRUPT: fs_wasm.wasm must have zero imports, found ${imps.length}`);
    const host = new AlienFsWasmHost(mod, await WebAssembly.instantiate(mod, {}), backend, { autoPersist }), ex = unpackRec(await backend.load());
    if (ex) host._loadImg(ex.bytes, ex.bootId); else { const rc = Number(host.e.fs_wasm_init(BigInt(usableBytes))); if (rc !== 0) throw new Error(`ERR_STATE: fs_wasm_init(${usableBytes}) failed with ${rc}`); }
    host._syncBid(true); if (autoPersist) await host.persist(); return host;
  }
  _syncBid(strict = false) { const st = this.status(); if (st?.ok && typeof st.boot_id === "number") this.lastBootId = assertSafeU52(st.boot_id, "lastBootId");
    else if (strict) throw new Error("ERR_STATE: Wasm store returned invalid status"); return st; }
  _checkMemSpan(ptr, len, lbl) { const u = ptr >>> 0; if (!this.e) throw new Error("ERR_STATE: Wasm instance is destroyed");
    if (!Number.isInteger(ptr) || !Number.isInteger(len) || len < 0 || u === 0 || u + len > this.e.memory.buffer.byteLength) throw new Error(`ERR_STATE: ${lbl} out-of-bounds linear memory`); return u; }
  _allocBytes(b) { if (!this.e) throw new Error("ERR_STATE: Wasm instance is destroyed"); const p = this.e.alien_wasm_alloc(b.byteLength || 1) >>> 0; if (!p) throw new Error("ERR_NOMEM: alien_wasm_alloc failed");
    new Uint8Array(this.e.memory.buffer, this._checkMemSpan(p, b.byteLength || 1, "_allocBytes"), b.byteLength).set(b); return p; }
  _withBytes(b, fn) { const p = this._allocBytes(b); try { return fn(p); } finally { this.e.alien_wasm_free(p, b.byteLength || 1); } }
  _loadImg(b, prev = 0) { const chk = (fn, ...a) => { const rc = Number(this.e[fn](...a)); if (rc !== 0) throw new Error(`ERR_STATE: ${fn} failed with ${rc}`); }; if (assertSafeU52(prev, "prevBootId") > 0) chk("fs_wasm_set_prev_boot_id",
    BigInt(prev));
    this._withBytes(b, (p) => chk("fs_wasm_load_image", p, BigInt(b.byteLength))); }
  _slice(p, n, lbl) { return new Uint8Array(this.e.memory.buffer, this._checkMemSpan(p, n, lbl), n).slice(); }
  exportImage() { const p = Number(this.e.fs_wasm_export_image_ptr()), n = Number(this.e.fs_wasm_export_image_len()); if (n <= 0) throw new Error("ERR_STATE: exportImage returned invalid span"); return this._slice(p, n, "exportImage"); }
  async persist() { const img = this.exportImage(); if (this.lastBootId <= 0) this._syncBid(); await this.backend.save(img, this.lastBootId); return img.byteLength; }
  async reload() { if (this.e) this._syncBid(); this.instance = this.e = null; const sv = unpackRec(await this.backend.load()); if (!sv) throw new Error("ERR_NOT_FOUND: persistence backend holds no saved media image");
    this._bind(await WebAssembly.instantiate(this.wasmModule, {})); this._loadImg(sv.bytes, Math.max(this.lastBootId, sv.bootId)); this.reloadCount += 1; const st = this._syncBid(); if (this.autoPersist) await this.persist(); return st; }
  execRawJson(raw) { if (typeof raw !== "string") throw new TypeError("ERR_ARG: rawJson must be a string"); const b = TE.encode(raw);
    return this._withBytes(b, (p) => { const n = Number(this.e.fs_wasm_cmd(p, BigInt(b.byteLength))); if (n < 0 || Number(this.e.fs_wasm_resp_len()) !== n) throw new Error(`ERR_STATE: fs_wasm_cmd returned ${n}`);
      return JSON.parse(TD.decode(this._slice(Number(this.e.fs_wasm_resp_ptr()), n, "execRawJson"))); }); }
  _call(op, o = {}, need = []) { const r = this.execRawJson(JSON.stringify(wire(op, o, need)));
    if (r?.code === "ERR_ARG") throw new RangeError(`ERR_ARG: ${op}: ${r.detail || "invalid argument"}`); return r; }
  async _keep(r, onChange = false) { if (this.autoPersist && r && (r.outcome_kind === 2 || r.media_changed === true || (!onChange && (r.ok === true || r.committed === true)))) await this.persist(); return r; }
  async _exec(req, mut = false, onChange = false) { const r = this.execRawJson(JSON.stringify(req)); return mut ? this._keep(r, onChange) : r; }
  async createSpace(o) { return this._keep(this._call("create_space", o)); } async put(o) { return this._keep(this._call("put", o, ["spaceId"])); } async snapshot(o) { return this._keep(this._call("snapshot", o, ["spaceId"])); }
  async logAppend(o) { return this._keep(this._call("log_append", o, ["spaceId", "objId"]), true); } async logFlush(o) { return this._keep(this._call("log_flush", o, ["spaceId", "objId"]));
    } async compact() { return this._keep(this._call("compact")); }
  read(o) { return this._call("read", o, ["spaceId", "objId"]); } query(o) { return this._call("query", o, ["spaceId"]); } logRead(o) { return this._call("log_read", o, ["spaceId", "objId"]);
    } compatRead(o) { return this._call("compat_read", o, ["spaceId"]); }
  shellStatus(cmd) { return this._call("shell_status", { cmd }); } status(nowMs) { return this._call("status", { nowMs }); }
}

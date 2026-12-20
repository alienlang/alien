// tests/db_mobile/web_sdk_shim.mjs -- Thin Node/Bun V8/JSC OPFS/WebLocks/Worker/Wasm32 host shim for tests/db_mobile/web_sdk_suite.aln.
import fs from "node:fs";
import path from "node:path";
import { MessageChannel } from "node:worker_threads";
import * as C from "../../ext/db_mobile/web/admp_codec.mjs";
import { WasmBridge, WasmSealBridge, profileLevelFromName } from "../../ext/db_mobile/web/wasm_bridge.mjs";
import { ED_STATE, OPFS_ROOT_DIR, OpfsAdapter, QuarantineRegistry, classifyEditionValues, resolveDestroyGate } from "../../ext/db_mobile/web/opfs_adapter.mjs";
import { AlienDBWorkerHost, BOOTSTRAP_ALLOWANCE } from "../../ext/db_mobile/web/worker.mjs";
import { AlienDBMobile, checkPlatformSupport, disposeSharedWorker } from "../../ext/db_mobile/web/index.mjs";

const [, , wasmDir, modeFlag] = process.argv;
const disableCodec = modeFlag === "--no-codec";
const domErr = (name, msg) => { const e = new Error(msg); e.name = name; return e; };
const trySync = (fn) => { try { return { ok: true, v: fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), code: e?.code || "", status: e?.status ?? null, trapped: Boolean(e?.details?.trapped), isAdm: e instanceof C.AlienDBError }; } };
const tryAsync = async (fn) => { try { return { ok: true, v: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), code: e?.code || "", status: e?.status ?? null, trapped: Boolean(e?.details?.trapped), isAdm: e instanceof C.AlienDBError }; } };

const webCodecBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, "web_codec.wasm")));
const webCodecMod = new WebAssembly.Module(webCodecBytes);
const initCodecRc = disableCodec ? C.initWebCodec(null) : C.initWebCodec(webCodecMod);
const hasCodecInit = C.hasWebCodec();
const coreWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, "profile_core.wasm")));
const searchWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, "profile_search.wasm")));
const fullWasmBytes = new Uint8Array(fs.readFileSync(path.join(wasmDir, "profile_full.wasm")));
const sealWasmPath = path.join(wasmDir, "profile_seal.wasm");
const sealWasmBytes = fs.existsSync(sealWasmPath) ? new Uint8Array(fs.readFileSync(sealWasmPath)) : null;
const coreWasmMod = new WebAssembly.Module(coreWasmBytes);
const searchWasmMod = new WebAssembly.Module(searchWasmBytes);
const fullWasmMod = new WebAssembly.Module(fullWasmBytes);

class MockWebLocks {
  constructor() { this._held = new Set(); }
  request(name, options, callback) {
    const opts = typeof options === "function" ? {} : options || {};
    const cb = typeof options === "function" ? options : callback;
    if (this._held.has(name)) {
      if (opts.ifAvailable) return Promise.resolve().then(() => cb(null));
      return Promise.reject(domErr("AbortError", `lock ${name} busy`));
    }
    this._held.add(name);
    return Promise.resolve().then(() => cb({ name, mode: opts.mode || "exclusive" })).finally(() => { this._held.delete(name); });
  }
}
class MockFileNode { constructor(name) { this.kind = "file"; this.name = name; this.pending = new Uint8Array(0); this.durable = new Uint8Array(0); this.openHandle = false; } }
class MockDirNode { constructor(name) { this.kind = "directory"; this.name = name; this.children = new Map(); this.version = 0; } }

class MockOpfs {
  constructor() {
    this.root = new MockDirNode(""); this.locks = new MockWebLocks();
    this.estimateValue = { quota: 512 * 1024 * 1024, usage: 1024 * 1024 };
    this.estimateReject = false; this.estimateCalls = 0; this.flushCount = 0; this.writeCount = 0;
    this.openHandleCount = 0; this.peakOpenHandleCount = 0;
    this.failRead = new Map(); this.failList = new Map(); this.failWrite = new Map(); this.failFlush = new Map();
    this.shortWrite = new Set(); this.failSyncLocked = new Set(); this.failRemove = new Map();
    this.stallRemove = new Map(); this.stallSyncOpen = new Map();
  }
  _mf(m, fp, bn) { return m.has(fp) ? m.get(fp) : m.has(bn) ? m.get(bn) : null; }
  _hf(s, fp, bn) { return s.has(fp) || s.has(bn); }
  simulateCrashDropUnflushed() {
    const walk = (d) => { for (const c of d.children.values()) { if (c.kind === "directory") walk(c); else { c.pending = c.durable.slice(); c.openHandle = false; } } };
    walk(this.root); this.openHandleCount = 0;
  }
  getNode(rel) { let cur = this.root; for (const p of rel.split("/").filter(Boolean)) { if (cur.kind !== "directory" || !cur.children.has(p)) return null; cur = cur.children.get(p); } return cur; }
  putRawFile(rel, bytes, { durable = true } = {}) {
    const parts = rel.split("/").filter(Boolean); let cur = this.root;
    for (let i = 0; i < parts.length - 1; i++) { if (!cur.children.has(parts[i])) { cur.children.set(parts[i], new MockDirNode(parts[i])); cur.version++; } cur = cur.children.get(parts[i]); }
    const fn = parts[parts.length - 1], n = new MockFileNode(fn);
    n.pending = bytes.slice(); n.durable = durable ? bytes.slice() : new Uint8Array(0);
    cur.children.set(fn, n); cur.version++; return n;
  }
  makeDirHandle(dn, dp) {
    const o = this;
    return {
      kind: "directory", name: dn.name,
      async getDirectoryHandle(name, opts = {}) {
        const full = dp ? `${dp}/${name}` : name, f = o._mf(o.failRead, full, name); if (f) throw f;
        if (dn.children.has(name)) { const ch = dn.children.get(name); if (ch.kind !== "directory") throw domErr("TypeMismatchError", name); return o.makeDirHandle(ch, full); }
        if (!opts.create) throw domErr("NotFoundError", name);
        const cr = new MockDirNode(name); dn.children.set(name, cr); dn.version++; return o.makeDirHandle(cr, full);
      },
      async getFileHandle(name, opts = {}) {
        const full = dp ? `${dp}/${name}` : name, f = o._mf(o.failRead, full, name); if (f) throw f;
        if (dn.children.has(name)) { const ch = dn.children.get(name); if (ch.kind !== "file") throw domErr("TypeMismatchError", name); return o.makeFileHandle(ch, full); }
        if (!opts.create) throw domErr("NotFoundError", name);
        const cr = new MockFileNode(name); dn.children.set(name, cr); dn.version++; return o.makeFileHandle(cr, full);
      },
      async removeEntry(name, opts = {}) {
        const full = dp ? `${dp}/${name}` : name, st = o._mf(o.stallRemove, full, name); if (st) await st();
        const f = o._mf(o.failRemove, full, name); if (f) throw f;
        if (!dn.children.has(name)) throw domErr("NotFoundError", name);
        const ch = dn.children.get(name); if (ch.kind === "directory" && ch.children.size > 0 && !opts.recursive) throw domErr("InvalidModificationError", name);
        dn.children.delete(name); dn.version++;
      },
      async *entries() {
        const f = o._mf(o.failList, dp, dn.name); if (f) throw f;
        const sv = dn.version;
        for (const [k, v] of Array.from(dn.children.entries())) {
          if (dn.version !== sv) throw new Error(`OPFS directory ${dp} mutated during active iteration!`);
          const full = dp ? `${dp}/${k}` : k;
          yield [k, v.kind === "directory" ? o.makeDirHandle(v, full) : o.makeFileHandle(v, full)];
        }
      },
    };
  }
  makeFileHandle(fn, fp) {
    const o = this;
    return {
      kind: "file", name: fn.name,
      async createSyncAccessHandle() {
        const st = o._mf(o.stallSyncOpen, fp, fn.name); if (st) await st();
        if (fn.openHandle || o._hf(o.failSyncLocked, fp, fn.name)) throw domErr("NoModificationAllowedError", fp);
        const rf = o._mf(o.failRead, fp, fn.name); if (rf) throw rf;
        fn.openHandle = true; o.openHandleCount++; if (o.openHandleCount > o.peakOpenHandleCount) o.peakOpenHandleCount = o.openHandleCount;
        let closed = false;
        return {
          getSize() { if (closed) throw domErr("InvalidStateError", "closed"); return fn.pending.byteLength; },
          read(buf, opts = {}) { if (closed) throw domErr("InvalidStateError", "closed"); const rf2 = o._mf(o.failRead, fp, fn.name); if (rf2) throw rf2; const at = opts.at ?? 0, n = Math.min(buf.byteLength, Math.max(0, fn.pending.byteLength - at)); buf.set(fn.pending.subarray(at, at + n), 0); return n; },
          write(buf, opts = {}) {
            if (closed) throw domErr("InvalidStateError", "closed"); o.writeCount++;
            const wf = o._mf(o.failWrite, fp, fn.name); if (wf) throw wf;
            const at = opts.at ?? 0, src = buf instanceof Uint8Array ? buf : new Uint8Array(buf.buffer, buf.byteOffset, buf.byteLength);
            const n = o._hf(o.shortWrite, fp, fn.name) ? Math.max(0, src.byteLength - 1) : src.byteLength;
            if (at + n > fn.pending.byteLength) { const nx = new Uint8Array(at + n); nx.set(fn.pending, 0); fn.pending = nx; }
            fn.pending.set(src.subarray(0, n), at); return n;
          },
          truncate(sz) { if (closed) throw domErr("InvalidStateError", "closed"); const nx = new Uint8Array(sz); nx.set(fn.pending.subarray(0, Math.min(sz, fn.pending.byteLength)), 0); fn.pending = nx; },
          flush() { if (closed) throw domErr("InvalidStateError", "closed"); o.flushCount++; const ff = o._mf(o.failFlush, fp, fn.name); if (ff) throw ff; fn.durable = fn.pending.slice(); },
          close() { if (closed) return; closed = true; fn.openHandle = false; o.openHandleCount = Math.max(0, o.openHandleCount - 1); },
        };
      },
    };
  }
  get storageProvider() {
    const o = this;
    return { async getDirectory() { return o.makeDirHandle(o.root, ""); }, async estimate() { o.estimateCalls++; if (o.estimateReject) throw new Error("estimate rejected"); return o.estimateValue; } };
  }
}

const makeDetRng = (seed = 1) => { let s = seed >>> 0; return (n) => { const out = new Uint8Array(n); for (let i = 0; i < n; i++) { s = (Math.imul(s, 1664525) + 1013904223) >>> 0; out[i] = (s >>> 24) & 0xff; } return out; }; };
const mkAdmn = ({ generation = 1n, mode = C.DUR_MODE_NORMAL, cls = C.DUR_CLASS_TERM, heapBudget = 16777216n } = {}) => {
  const b = new Uint8Array(C.ADMN_SLOT_BYTES), dv = new DataView(b.buffer);
  b[0] = 65; b[1] = 68; b[2] = 77; b[3] = 78; dv.setUint32(4, 1, true); dv.setBigUint64(8, generation, true);
  b[16] = mode; b[17] = cls; dv.setBigUint64(20, heapBudget, true); dv.setUint32(C.ADMN_SLOT_BYTES - 4, C.crc32c(b, 0, C.ADMN_SLOT_BYTES - 4), true); return b;
};
const NOTES_SCHEMA = [{ id: 1n, name: "notes", version: 1n, pkColumn: "id", syncGranularity: "local", columns: [{ id: 1n, name: "id", type: "i64", nullable: false }, { id: 2n, name: "title", type: "str", nullable: false, maxBytes: 256n }, { id: 3n, name: "score", type: "i64", nullable: true }] }];
const SYNC_SCHEMA = [{ id: 1n, name: "tasks", version: 1n, pkColumn: "id", syncGranularity: "cell", columns: [{ id: 1n, name: "id", type: "i64", nullable: false }, { id: 2n, name: "title", type: "str", nullable: false, maxBytes: 256n }, { id: 3n, name: "score", type: "i64", nullable: false }] }];
const mkHost = (opfs, seed, mods = { core: coreWasmMod }, extra = {}) => new AlienDBWorkerHost({ storage: opfs.storageProvider, locks: opfs.locks, randomBytes: makeDetRng(seed), wasmModules: mods, reqBufBytes: 512 * 1024, respBufBytes: 512 * 1024, ...extra });
const mkTrapInst = (b64) => new WebAssembly.Instance(new WebAssembly.Module(new Uint8Array(Buffer.from(b64, "base64"))));
const rowEq = (r, pk, v1, v2) => Boolean(r && r.pk === pk && Array.isArray(r.values) && r.values.length === 3 && r.values[0] === pk && r.values[1] === v1 && r.values[2] === v2);

async function runCodecAndStates(c) {
  const sample = [null, false, true, 0n, C.I61_MIN, C.I61_MAX, 3.141592653589793, -0.5, "hello UTF-8 \uD83D\uDE80", new Uint8Array([0, 1, 2, 255]), [1n, [2n, [3n]]]];
  const enc = C.admqEncode(C.OP.WRITE, sample), dec = C.admqDecode(enc);
  const decR = C.admrDecode(C.admrEncode(0, [42n, "ok"]));
  let deep = 1n; for (let i = 0; i < C.ADMP_MAX_DEPTH; i++) deep = [deep];
  const badCrc = enc.slice(); badCrc[badCrc.length - 1] ^= 1;
  const extra = new Uint8Array(enc.length + 1); extra.set(enc.subarray(0, enc.length - 4), 0);
  new DataView(extra.buffer).setUint32(8, extra.length, true); new DataView(extra.buffer).setUint32(extra.length - 4, C.crc32c(extra, 0, extra.length - 4), true);
  const badUtf8 = C.admqEncode(C.OP.STATS, new Uint8Array([0xff, 0xfe])); badUtf8[16] = 5;
  new DataView(badUtf8.buffer).setUint32(badUtf8.length - 4, C.crc32c(badUtf8, 0, badUtf8.length - 4), true);
  const s1 = {
    initCodecRc, hasCodecInit, crc9: C.crc32c(new TextEncoder().encode("123456789")),
    codeEq: dec.code === C.OP.WRITE && decR.code === 0 && decR.body[0] === 42n && decR.body[1] === "ok",
    rtEq: dec.body[0] === null && dec.body[1] === false && dec.body[2] === true && dec.body[3] === 0n && dec.body[4] === C.I61_MIN && dec.body[5] === C.I61_MAX && dec.body[6] === 3.141592653589793 && dec.body[7] === -0.5 && dec.body[8] === sample[8] && dec.body[9].length === 4 && dec.body[9][3] === 255 && dec.body[10][1][1][0] === 3n,
    errs: [
      trySync(() => C.assertI61((1n << 64n) + 7n)), trySync(() => C.assertI61(-(1n << 62n))), trySync(() => C.assertI61(C.I61_MAX + 1n)),
      trySync(() => C.assertI61(C.I61_MIN - 1n)), trySync(() => C.assertI61(7)), trySync(() => C.admqEncode(C.OP.GET, [1n, (1n << 64n) + 7n])),
      trySync(() => C.admqEncode(C.OP.GET, [1n, -(1n << 62n)])), trySync(() => C.assertU60(-1n)), trySync(() => C.assertU60(C.U60_MAX + 1n)),
      trySync(() => C.admqEncode(C.OP.STATS, NaN)), trySync(() => C.admqEncode(C.OP.STATS, Infinity)), trySync(() => C.admqEncode(C.OP.STATS, deep)),
      trySync(() => C.admqDecode(badCrc)), trySync(() => C.admqDecode(extra)), trySync(() => C.admqDecode(badUtf8)),
    ],
    budgets: [C.admqWasmBudget(100, C.ADMP_WASM_TOTAL_CAP), C.admqWasmBudget(C.ADMP_WASM_TOTAL_CAP, C.ADMP_WASM_TOTAL_CAP), C.admqWasmBudget(C.ADMP_WASM_TOTAL_CAP + 1, C.ADMP_WASM_TOTAL_CAP), C.ADMP_WASM_TOTAL_CAP - 100],
  };
  const ed = "0123456789abcdef", en = C.encodeDbName("NotesDB"), cre = { mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_TERM, heapBudget: 16777216n, edId: ed, encName: en };
  const kb = C.admkEncode(cre), tb = C.admtEncode(cre), db = C.admdEncode({ mode: C.DUR_MODE_NORMAL, cls: C.DUR_CLASS_TERM, edId: ed, encName: en }), fb = C.admfEncode({ bootKnown: false, bootId: "", edId: ed, encName: en }), fbb = C.admfEncode({ bootKnown: true, bootId: "boot-42", edId: ed, encName: en });
  const wb = new WasmBridge(coreWasmMod, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 }); let m0;
  try {
    const r = wb.exec(C.OP.CREATE, [[ [1n, "notes", 1n, "id", 0n, 0n, [[1n, "id", 0n, false, false, 0n, false, 0n, 0n], [2n, "title", 3n, false, true, 256n, false, 0n, 0n]]] ], 1n, BigInt(C.DUR_MODE_NORMAL), BigInt(C.DUR_CLASS_TERM), 16777216n, 1048576n, 99n, new Uint8Array(8).fill(7), 1n], { throwOnError: true });
    m0 = r.body[2];
  } finally { wb.dispose(); }
  const hdr = C.parseAdmnSlotHeader(m0);
  const s2 = {
    encNames: [C.encodeDbName("MyDB_1-a"), C.encodeDbName("mydb_1-a"), C.encodeDbName("MyDB") !== C.encodeDbName("mydb")],
    valFlags: [C.isValidEncodedName("+my+d+b_1-a"), C.isValidEncodedName("+A"), C.isValidDbName("a".repeat(120)), C.isValidDbName("a".repeat(121)), C.isEngineFileName("manifest.0"), C.isEngineFileName("log-1.adml"), C.isEngineFileName("seg-1-0.adms"), C.isEngineFileName(".created"), C.isPostCreateEngineFile("log-1.adml"), C.isPostCreateEngineFile("log-2.adml"), C.isPostCreateEngineFile("seg-1-0.adms")],
    badNames: [trySync(() => C.encodeDbName("a".repeat(121))), trySync(() => C.encodeDbName("bad/name"))],
    lens: [kb.length, 42 + en.length, db.length, 34 + en.length, fb.length, 36 + en.length],
    decOk: [C.admkDecode(kb, ed, en)?.heapBudget === 16777216n, C.admkDecode(kb, "fedcba9876543210", en) === null, C.admtDecode(tb, ed, en)?.heapBudget === 16777216n, C.admkDecode(tb, ed, en) === null, C.admdDecode(db, ed, en)?.mode === C.DUR_MODE_NORMAL, C.admfDecode(fb, ed, en)?.bootKnown === false, C.admfDecode(fbb, ed, en)?.bootId === "boot-42"],
    admn: [m0.byteLength === C.ADMN_SLOT_BYTES, C.isAdmnStructurallyValid(m0), hdr.generation === 1n, hdr.mode === C.DUR_MODE_NORMAL, hdr.cls === C.DUR_CLASS_TERM, hdr.heapBudget === 16777216n],
  };
  const rec = { mode: C.DUR_MODE_NORMAL, cls: C.DUR_CLASS_TERM, heapBudget: 8388608n, edId: ed, encName: "appdb" };
  const ab = { kind: "absent" }, un = { kind: "unreadable" }, bs = { destRv: ab, creRv: ab, stbRv: ab, slot0Rv: ab, slot1Rv: ab, log1Stat: { kind: "size", size: C.ADML_HEADER_BYTES }, filesLv: { kind: "ok", files: ["manifest.0", "manifest.1", "genesis.adms", "log-1.adml"] } };
  const s3 = {
    states: [
      classifyEditionValues(ed, "appdb", { ...bs, destRv: { kind: "ok", bytes: C.admdEncode({ mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_TERM, edId: ed, encName: "appdb" }) }, creRv: un, slot0Rv: un, filesLv: un }).state === ED_STATE.DESTROYING,
      classifyEditionValues(ed, "appdb", { ...bs, creRv: un }).state === ED_STATE.UNREADABLE_META,
      classifyEditionValues(ed, "appdb", { ...bs, slot1Rv: un }).state === ED_STATE.UNREADABLE_META,
      classifyEditionValues(ed, "appdb", { ...bs, log1Stat: un }).state === ED_STATE.UNREADABLE_META,
      classifyEditionValues(ed, "appdb", { ...bs, filesLv: un }).state === ED_STATE.UNREADABLE_META,
      classifyEditionValues(ed, "appdb", { ...bs, creRv: { kind: "ok", bytes: C.admkEncode(rec) }, stbRv: { kind: "ok", bytes: C.admtEncode(rec) } }).state === ED_STATE.STABLE,
      classifyEditionValues(ed, "appdb", { ...bs, creRv: { kind: "ok", bytes: C.admkEncode(rec) }, stbRv: { kind: "ok", bytes: new Uint8Array([1, 2, 3]) } }).state === ED_STATE.UNSTABLE,
      classifyEditionValues(ed, "appdb", { ...bs, slot1Rv: { kind: "ok", bytes: mkAdmn({ generation: 1n }) } }).state === ED_STATE.CORRUPT,
      classifyEditionValues(ed, "appdb", { ...bs, slot0Rv: { kind: "ok", bytes: mkAdmn({ generation: 2n }) } }).state === ED_STATE.CORRUPT,
      classifyEditionValues(ed, "appdb", { ...bs, log1Stat: { kind: "size", size: C.ADML_HEADER_BYTES + 1 } }).state === ED_STATE.CORRUPT,
      classifyEditionValues(ed, "appdb", { ...bs, filesLv: { kind: "ok", files: ["log-2.adml"] } }).state === ED_STATE.CORRUPT,
      classifyEditionValues(ed, "appdb", { ...bs, creRv: { kind: "ok", bytes: C.admkEncode(rec) }, stbRv: { kind: "ok", bytes: C.admtEncode({ ...rec, heapBudget: 4194304n }) } }).state === ED_STATE.CORRUPT,
      classifyEditionValues(ed, "appdb", bs).state === ED_STATE.GARBAGE,
    ],
    gates: [
      resolveDestroyGate(ed, "appdb", C.DUR_CLASS_TERM, C.DUR_CLASS_TERM, { ...bs, destRv: un }).ok === false,
      (() => { const g = resolveDestroyGate(ed, "appdb", C.DUR_CLASS_TERM, C.DUR_CLASS_TERM, { ...bs, slot0Rv: { kind: "ok", bytes: mkAdmn({ mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_POWER }) } }); return g.ok && g.cls === C.DUR_CLASS_POWER; })(),
      (() => { const g = resolveDestroyGate(ed, "appdb", C.DUR_CLASS_TERM, C.DUR_CLASS_TERM, { ...bs, slot0Rv: { kind: "ok", bytes: new Uint8Array(10) }, slot1Rv: ab }); return g.ok && g.cls === C.DUR_CLASS_TERM; })(),
    ],
  };
  const s14 = c.statusCodes.map((st) => C.errorCodeFromStatus(st));
  const bZ = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 }); bZ._exports = { ...bZ._exports, adm_exec: () => 0n };
  const bS = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 }); bS._exports = { ...bS._exports, adm_exec: () => 5n };
  const bM = new WasmBridge(coreWasmMod, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 }); const rEx = bM._exports.adm_exec; bM._exports = { ...bM._exports, adm_exec: (...a) => rEx(...a), adm_read_response: () => 22n };
  const s15 = { rZ: trySync(() => bZ.exec(C.OP.STATS, null)), zFlags: [bZ.trapped, bZ.disposed], rS: trySync(() => bS.exec(C.OP.STATS, null)), sFlags: [bS.poisoned, bS.disposed], rS2: trySync(() => bS.exec(C.OP.STATS, null)), rM: trySync(() => bM.exec(C.OP.STATS, null)), mFlags: [bM.poisoned, bM.disposed] };
  return { s1, s2, s3, s14, s15, s34: await runWave1bCodec() };
}

async function runWave1bCodec() {
  const wrongMod = trySync(() => C.initWebCodec(coreWasmMod));
  const f9 = new TextEncoder().encode("123456789");
  const c9 = C.crc32cUpdate(C.crc32cUpdate(0, f9, 0, 4), f9, 4, 5);
  const big = new Uint8Array(300000); for (let i = 0; i < big.length; i++) big[i] = (i * 31) & 0xff;
  const bigEq = C.crc32c(big) === C.crc32cUpdate(C.crc32cUpdate(0, big, 0, 140000), big, 140000, 160000);
  const mem0 = C.webCodecMemoryBytes();
  const lf = C.admqEncode(C.OP.WRITE, [new Uint8Array(350000).fill(0x5a)]);
  const lfLen = C.admqDecode(lf).body[0].byteLength;
  const mem1 = C.webCodecMemoryBytes();
  const stableRec = C.admtEncode({ mode: 1, cls: 1, heapBudget: 65536n, edId: "0123456789abcdef", encName: "alpha" });
  const nb = Buffer.from(stableRec), om = nb.readUInt32LE(0), ds = C.admtDecode(nb, "0123456789abcdef", "alpha");
  const bu = new Uint8Array(stableRec); bu[22] = 0xff; C.writeU32LE(bu, bu.byteLength - 4, C.crc32c(bu, 0, bu.byteLength - 4));
  const mkSeg = (fn) => {
    const slen = 14, dirOff = 38, rowsOff = 62, pkOff = 62, offsOff = 70, dsOff = 78, endOff = 80, pt = new Uint8Array(164);
    C.writeU32LE(pt, 0, 0x534d4441); C.writeU32LE(pt, 4, 1); pt[8] = 2; C.writeU64LE(pt, 64, 80n);
    C.writeU32LE(pt, 80, 0x53524441); C.writeU32LE(pt, 84, 2); C.writeU32LE(pt, 88, 1); C.writeU32LE(pt, 92, dirOff); C.writeU32LE(pt, 96, rowsOff); C.writeU32LE(pt, 100, slen);
    C.writeU32LE(pt, 104, 0x43534441); C.writeU32LE(pt, 108, 1); C.writeU64LE(pt, 80 + dirOff, 1n); C.writeU32LE(pt, 88 + dirOff, 1);
    C.writeU32LE(pt, 92 + dirOff, pkOff); C.writeU32LE(pt, 96 + dirOff, offsOff); C.writeU32LE(pt, 100 + dirOff, endOff);
    C.writeU64LE(pt, 80 + pkOff, 42n); C.writeU32LE(pt, 80 + offsOff, dsOff); C.writeU32LE(pt, 84 + offsOff, endOff);
    if (fn) fn(pt, 80, { offsOff, endOff });
    const crc = C.crc32c(pt, 0, 160); C.writeU32LE(pt, 160, crc); return { pt, crc, payLen: 80 };
  };
  const gs = mkSeg(), bsc = mkSeg((pt, p) => C.writeU32LE(pt, p + 24, 0xdeadbeef)), bof = mkSeg((pt, p, m) => C.writeU32LE(pt, p + m.offsOff + 4, m.endOff - 1));
  const fsh = { read: (dst, { at }) => { dst.set(gs.pt.subarray(at, at + dst.byteLength)); return dst.byteLength; } };
  const opfs2 = new MockOpfs(), h2 = mkHost(opfs2, 999);
  const initR = await h2.initCodec({ codecWasmBytes: disableCodec ? undefined : webCodecMod });
  await AlienDBMobile.create({ name: "AsyncArgDb", tables: NOTES_SCHEMA, profile: "core", host: h2 });
  const dba = await AlienDBMobile.open({ name: "AsyncArgDb", profile: "core", requireWritable: true, host: h2 });
  const pbg = dba.get("not-bigint", 1n); const isP = typeof pbg.then === "function"; const bgR = await tryAsync(() => pbg);
  await dba.close(); await AlienDBMobile.destroy("AsyncArgDb", { host: h2 });
  return {
    hasCodec: C.hasWebCodec(), wrongMod, c9, bigEq, lfLen, memEq: mem1 === mem0, memLe2m: mem1 <= 2 * 1024 * 1024,
    guards: [
      C.admqOpValid(2 ** 32 + 1), C.admqOpValid(1.5), C.admqOpValid("1"), C.admrStatusValid(2 ** 32), C.admrStatusValid(-1),
      C.isDurabilityValid(256, 0), C.isDurabilityValid(1, 257), C.isDurabilityValid(1, 1.5),
      C.errorCodeFromStatus(2 ** 32 + 901) === "protocol-error", C.errorCodeFromStatus(NaN) === "protocol-error",
      C.isLogFileName("log-1.adml"), C.isLogFileName("log-0.adml"), C.isLogFileName("log-01.adml"),
      C.isSegFileName("seg-1-0.adms"), C.isSegFileName("seg-0-0.adms"), C.isSegFileName("seg-111111111111111111-11111111111.adms"),
      C.isValidEditionId("0123456789abcdef"), C.isValidEditionId("0123456789ABCDEF"), C.isValidEditionDir("ed-0123456789abcdef"),
      C.isValidEditionDir("ed-0123456789abcde"), C.isValidBootId("boot-1:2_3.a"), C.isValidBootId("unknown"), C.isValidBootId(".."),
      C.findManifestSegMeta(new Uint8Array(C.ADMN_SLOT_BYTES), "x".repeat(33)) === null,
    ],
    badAdmk: trySync(() => C.admkEncode({ mode: 257, cls: 1, heapBudget: 1n, edId: "0123456789abcdef", encName: "a" })),
    charges: [C.mvHeapCharge([1n, "abc", new Uint8Array(8)]), C.mvHeapCharge(null, -1), C.mvHeapCharge(NaN, 1024), C.mvHeapCharge({}, 1024), C.mvHeapCharge([[[[[[[[[1n]]]]]]]]], 1024)],
    bufOk: [ds?.heapBudget === 65536n, nb.readUInt32LE(0) === om, C.admtDecode(bu, "0123456789abcdef", "alpha") === null],
    segOk: [C.verifySealedInnerV1(gs.pt, 164, gs.crc, 2), C.verifySealedInnerV1(bsc.pt, 164, bsc.crc, 2), C.verifySealedInnerV1(bof.pt, 164, bof.crc, 2), C.verifyAdrsFullStructSh(fsh, 80, new Uint8Array(65536))],
    protoRej: trySync(() => profileLevelFromName("toString")), initBool: typeof initR.active === "boolean", isP, bgR,
  };
}

async function runOpfsFaults() {
  const o4 = new MockOpfs(), h4 = mkHost(o4, 101);
  o4.failWrite.set(".created", domErr("AbortError", "crash")); const c1 = await tryAsync(() => h4.create({ name: "CrashCre", tables: NOTES_SCHEMA })); o4.failWrite.clear();
  const c2 = await tryAsync(() => h4.open({ name: "CrashCre" })); const c3 = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("CrashCre")}`).children.size;
  o4.failFlush.set(".stable", domErr("AbortError", "fs")); const q1 = await tryAsync(() => h4.create({ name: "QuarCreDb", tables: NOTES_SCHEMA })); o4.failFlush.clear();
  const qn = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("QuarCreDb")}`), [qe] = Array.from(qn.children.keys());
  const qHas = [h4.adapter.quarantineRegistry.has(`${C.encodeDbName("QuarCreDb")}/${qe.slice(3)}`), qn.children.get(qe).children.has(".write-failed")];
  const qRw = await tryAsync(() => h4.open({ name: "QuarCreDb", requireWritable: true })), qRo = await h4.open({ name: "QuarCreDb", requireWritable: false });
  await h4.close(qRo.dbId); await h4.destroy("QuarCreDb");
  o4.failFlush.set(".created", domErr("IOError", "fc")); const q2 = await tryAsync(() => h4.create({ name: "QuarCreDb2", tables: NOTES_SCHEMA })); o4.failFlush.clear();
  const q2n = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("QuarCreDb2")}`), [q2e] = Array.from(q2n.children.keys());
  const q2Has = h4.adapter.quarantineRegistry.has(`${C.encodeDbName("QuarCreDb2")}/${q2e.slice(3)}`); await h4.destroy("QuarCreDb2");
  o4.failWrite.set(".stable", domErr("AbortError", "ws")); const u1 = await tryAsync(() => h4.create({ name: "UnstableDb", tables: NOTES_SCHEMA })); o4.failWrite.clear();
  const un = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("UnstableDb")}`), [ue] = Array.from(un.children.keys());
  o4.putRawFile(`${OPFS_ROOT_DIR}/${C.encodeDbName("UnstableDb")}/${ue}/.stable`, new Uint8Array([9, 9, 9]));
  const uEx = await tryAsync(() => h4.create({ name: "UnstableDb", tables: NOTES_SCHEMA })), uOp = await h4.open({ name: "UnstableDb" }); await h4.close(uOp.dbId);
  o4.failFlush.set(".created", domErr("IOError", "bf")); const roFb = await h4.open({ name: "UnstableDb", requireWritable: false }); await h4.close(roFb.dbId); o4.failFlush.clear();
  const roRw = await tryAsync(() => h4.open({ name: "UnstableDb", requireWritable: true })), roQ = await h4.open({ name: "UnstableDb", requireWritable: false }); await h4.close(roQ.dbId);
  o4.failFlush.set(".destroying", domErr("QuotaExceededError", "qd")); const qd1 = await tryAsync(() => h4.destroy("UnstableDb"));
  const qdRem = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("UnstableDb")}/${ue}`).children.has(".destroying"); o4.failFlush.clear();
  await h4.destroy("UnstableDb"); const unSz = un.children.size;
  await h4.create({ name: "UnrDest", tables: NOTES_SCHEMA, durabilityMode: "none" });
  const udn = o4.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("UnrDest")}`), [ude] = Array.from(udn.children.keys());
  o4.putRawFile(`${OPFS_ROOT_DIR}/${C.encodeDbName("UnrDest")}/${ude}/.destroying`, new Uint8Array([1, 2]));
  o4.failRead.set(".destroying", domErr("NotReadableError", "ur")); const flB = o4.flushCount, prB = h4.classProbeCount;
  const urR = await tryAsync(() => h4.destroy("UnrDest")); const urNoFl = o4.flushCount === flB && h4.classProbeCount === prB; o4.failRead.clear(); await h4.destroy("UnrDest");
  const ep = C.encodeDbName("PowerDb"), edp = "aabbccddeeff0011";
  o4.putRawFile(`${OPFS_ROOT_DIR}/${ep}/ed-${edp}/manifest.0`, mkAdmn({ generation: 1n, mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_POWER }));
  o4.putRawFile(`${OPFS_ROOT_DIR}/${ep}/ed-${edp}/.created`, C.admkEncode({ mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_POWER, heapBudget: 16777216n, edId: edp, encName: ep }));
  o4.putRawFile(`${OPFS_ROOT_DIR}/${ep}/ed-${edp}/.stable`, C.admtEncode({ mode: C.DUR_MODE_FULL, cls: C.DUR_CLASS_POWER, heapBudget: 16777216n, edId: edp, encName: ep }));
  const pw1 = await tryAsync(() => h4.destroy("PowerDb"));
  o4.putRawFile(`${OPFS_ROOT_DIR}/${ep}/ed-${edp}/manifest.0`, new Uint8Array(10)); await h4.destroy("PowerDb");
  const pwSz = o4.getNode(`${OPFS_ROOT_DIR}/${ep}`).children.size;

  const o5 = new MockOpfs(), h5 = mkHost(o5, 202);
  await h5.create({ name: "LockDb", tables: NOTES_SCHEMA }); const db1 = await h5.open({ name: "LockDb" });
  const lOp = await tryAsync(() => h5.open({ name: "LockDb" })), lDs = await tryAsync(() => h5.destroy("LockDb")); await h5.close(db1.dbId);
  let relExt; const extP = o5.locks.request(`${OPFS_ROOT_DIR}/${C.encodeDbName("LockDb")}`, { mode: "exclusive" }, () => new Promise((r) => { relExt = r; }));
  await Promise.resolve(); const lExt = await tryAsync(() => h5.open({ name: "LockDb" })); relExt(); await extP;
  o5.failSyncLocked.add("manifest.0"); const lSync = await tryAsync(() => h5.open({ name: "LockDb" })); o5.failSyncLocked.clear();
  const reg = new QuarantineRegistry(C.STORE_QUAR_CAP); let preOk = true;
  for (let i = 0; i < C.STORE_QUAR_CAP; i++) { reg.mark(`db/${i}`); if (reg.latched) preOk = false; }
  const rMid = [reg.count, reg.has("db/unseen")]; reg.mark("db/65th"); const rEnd = [reg.latched, reg.count, reg.has("db/unseen"), reg.has("db/0")];

  const o6 = new MockOpfs(), h6 = mkHost(o6, 303);
  const fl0 = o6.flushCount, pr0 = h6.classProbeCount;
  await h6.create({ name: "NoneDb", tables: NOTES_SCHEMA, durabilityMode: "none" }); const ndb = await h6.open({ name: "NoneDb" });
  await h6.write(ndb.dbId, [{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "fast", 10n] } }]); await h6.close(ndb.dbId); await h6.destroy("NoneDb");
  const noneZero = o6.flushCount === fl0 && h6.classProbeCount === pr0;
  await h6.create({ name: "SegDb", tables: NOTES_SCHEMA, durabilityMode: "normal" }); const sdb = await h6.open({ name: "SegDb" });
  const sess = h6.getDbInternalForTest(sdb.dbId).session; o6.peakOpenHandleCount = o6.openHandleCount; let lruOk = true;
  for (let i = 0; i < 464; i++) { await sess.writeFile(`seg-1-${i}.adms`, new Uint8Array([i & 255, 1, 2, 3])); if (sess.openHandleCount > 20 || sess.cachedHandleCount > C.STORE_HANDLE_CACHE_CAP) lruOk = false; }
  const ef448 = sess.earlyFlushCount, flBH = o6.flushCount, didFl = await sess.flushFile("seg-1-100.adms"), ef447 = sess.earlyFlushCount, noExFl = o6.flushCount === flBH;
  await sess.writeFile("seg-2-0.adms", new Uint8Array([7, 7])); o6.failFlush.set("seg-2-0.adms", domErr("IOError", "ev"));
  let evErr = null; for (let i = 1; i <= 20; i++) { try { await sess.writeFile(`seg-2-${i}.adms`, new Uint8Array([8, 8])); } catch (e) { evErr = e; break; } }
  o6.failFlush.clear(); const evOk = [evErr instanceof C.AlienDBError && evErr.code === "persist-failed", sess.poisoned, h6.adapter.quarantineRegistry.has(sess.quarantineKey)]; await h6.close(sdb.dbId);

  const o7 = new MockOpfs(); let now = 10000; const ad = new OpfsAdapter({ storage: o7.storageProvider, locks: o7.locks, nowMs: () => now });
  o7.estimateValue = { quota: 1000, usage: 200 }; const e1 = await ad.sampleFreeSpace(), ec1 = o7.estimateCalls;
  ad.recordBytesWritten(150); now += 500; const e2 = await ad.sampleFreeSpace(), ec2 = o7.estimateCalls;
  now += 600; o7.estimateValue = { quota: 2000, usage: 500 }; const e3 = await ad.sampleFreeSpace(), ec3 = o7.estimateCalls;
  ad.invalidateSpaceSample(); const e4 = await ad.sampleFreeSpace(), ec4 = o7.estimateCalls;
  o7.estimateValue = { quota: 1n << 70n, usage: 0n }; const e5 = await ad.sampleFreeSpace(true);
  o7.estimateValue = { quota: NaN, usage: 0 }; const e6 = await ad.sampleFreeSpace(true);
  o7.estimateReject = true; const e7 = await ad.sampleFreeSpace(true);

  return {
    s4: { c1, c2, c3, q1, qHas, qRw, qRo: [qRo.readOnly, qRo.durabilityDegraded], q2, q2Has, u1, uEx, uOpRo: uOp.readOnly, roFb: [roFb.readOnly, roFb.durabilityDegraded], roRw, roQ: [roQ.readOnly, roQ.durabilityDegraded], qd1, qdRem, unSz, urR, urNoFl, pw1, pwSz },
    s5: { lOp, lDs, lExt, lSync, preOk, rMid, rEnd },
    s6: { noneZero, lruOk, peakLe20: o6.peakOpenHandleCount <= 20, ef448, didFl, noExFl, ef447, evOk },
    s7: { vals: [e1 === 800n, ec1 === 1, e2 === 650n, ec2 === 1, e3 === 1500n, ec3 === 2, e4 === 1500n, ec4 === 3, e5 === C.U60_MAX, e6 === 0n, e7 === 0n] },
  };
}

async function runLiveProfiles() {
  const o8 = new MockOpfs(), h8 = mkHost(o8, 404, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  const { port1, port2 } = new MessageChannel(), detach = h8.attachPort(port1);
  const env = { isSecureContext: true, WebAssembly, Worker: function W() {}, navigator: { storage: { ...o8.storageProvider, persist: async () => true }, locks: o8.locks } };
  let s8;
  try {
    const cr = await AlienDBMobile.create({ name: "CoreApp", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "core", port: port2, env });
    const db = await AlienDBMobile.open({ name: "CoreApp", profile: "core", port: port2, env });
    const id1 = await db.newId(), id2 = await db.newId();
    const it = db.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator]();
    const ev0 = await it.next();
    const w1 = await db.write([{ kind: "insert", tableId: 1n, row: { pk: id1, values: [id1, "AlienDB Mobile", 95n] } }, { kind: "insert", tableId: 1n, row: { pk: id2, values: [id2, "OPFS Storage", 88n] } }, { kind: "update", tableId: 1n, pk: id1, patches: [[2n, 99n]] }]);
    const ev1 = await it.next();
    const r1 = await db.get(1n, id1), q = await db.query({ tableId: 1n, predicate: [5n, 2n, 90n] });
    await it.return(); await db.close();
    const db2 = await AlienDBMobile.open({ name: "CoreApp", profile: "core", port: port2, env });
    const r1a = await db2.get(1n, id1), r2a = await db2.get(1n, id2), st = await db2.stats(); await db2.close();
    await AlienDBMobile.destroy("CoreApp", { port: port2, env });
    const afterD = await tryAsync(() => AlienDBMobile.open({ name: "CoreApp", profile: "core", port: port2, env }));
    s8 = {
      ok: [cr.created, cr.persisted, !db.readOnly, db.persisted, typeof id1 === "bigint" && id1 >= 1n && id1 <= C.U60_MAX && id1 !== id2, !ev0.done && ev0.value.type === "initial" && ev0.value.result.rows.length === 0, w1.lsn === 1n && w1.publishedLsn === 1n && w1.durableFrontier === 1n, !ev1.done && ev1.value.type === "update" && ev1.value.result.rows.length === 2, r1?.values[1] === "AlienDB Mobile" && r1?.values[2] === 99n, q.rows.length === 1 && q.rows[0].pk === id1, r1a?.values[2] === 99n && r2a?.values[1] === "OPFS Storage", st.publishedLsn === 1n],
      afterD,
    };
  } finally { detach(); port1.close(); port2.close(); }

  const o9 = new MockOpfs(), h9 = mkHost(o9, 505, { search: searchWasmMod, full: fullWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "SearchApp", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "search", host: h9 });
  const sdb = await AlienDBMobile.open({ name: "SearchApp", profile: "search", host: h9 });
  await sdb.maintain([10n, 1n, 1n, [[1n, 2.0]], false, 0n, false]);
  await sdb.write([{ kind: "insert", tableId: 1n, row: { pk: 10n, values: [10n, "quantum physics handbook", 50n] } }, { kind: "insert", tableId: 1n, row: { pk: 20n, values: [20n, "quick brown fox recipe", 60n] } }, { kind: "insert", tableId: 1n, row: { pk: 30n, values: [30n, "quantum computing primer", 70n] } }]);
  const sr = await sdb.search({ tableId: 1n, query: "quant", k: 5n, allPrefix: true }); await sdb.close(); await AlienDBMobile.destroy("SearchApp", { host: h9 });
  await AlienDBMobile.create({ name: "FullApp", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "full", host: h9 });
  const fdb = await AlienDBMobile.open({ name: "FullApp", profile: "full", host: h9 });
  await fdb.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]); await fdb.maintain([20n, 100n, 2n, 4n, 1048576n, 1n]);
  await fdb.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "local vector search engine", 10n] } }, { kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "remote cloud storage guide", 20n] } }]);
  await fdb.maintain([21n, 100n, 1n, [1.0, 0.0, 0.0, 0.0], 1n, 0n]); await fdb.maintain([21n, 100n, 2n, [0.0, 1.0, 0.0, 0.0], 2n, 0n]);
  const vh = await fdb.vectorSearch({ structId: 100n, vector: [0.98, 0.02, 0.0, 0.0], k: 2n, efSearch: 16n, exact: true });
  const bm = await fdb.search({ tableId: 1n, query: "vector", k: 5n, allPrefix: true });
  const fu = await fdb.vectorSearch({ structId: 100n, vector: [0.98, 0.02, 0.0, 0.0], k: 2n, exact: true, bm25Pks: bm.hits.map((h) => h.pk), rrfK: 60.0 });
  await fdb.close(); await AlienDBMobile.destroy("FullApp", { host: h9 });

  const fullEnv = { isSecureContext: true, WebAssembly, FileSystemSyncAccessHandle: function S() {}, Worker: function W() {}, navigator: { storage: { getDirectory: async () => ({}) }, locks: { request: async () => {} } } };
  const ons = new MockOpfs(), hns = new AlienDBWorkerHost({ storage: ons.storageProvider, locks: ons.locks, wasmModules: { core: coreWasmMod }, workerEnv: {}, enforceSyncHandleProbe: true });
  const s10 = {
    ok: checkPlatformSupport(fullEnv), noSync: checkPlatformSupport({ isSecureContext: true, WebAssembly, Worker: function W() {}, navigator: { storage: { getDirectory: async () => ({}) }, locks: { request: async () => {} } } }),
    undefSec: checkPlatformSupport({ ...fullEnv, isSecureContext: undefined }), optIn: checkPlatformSupport({ ...fullEnv, isSecureContext: undefined }, { allowInsecureTestHost: true }),
    noLocks: checkPlatformSupport({ ...fullEnv, navigator: { storage: fullEnv.navigator.storage } }), insec: checkPlatformSupport({ ...fullEnv, isSecureContext: false }),
    openBad: await tryAsync(() => AlienDBMobile.open({ name: "X", env: { ...fullEnv, navigator: {} } })),
    noSyncCre: await tryAsync(() => hns.create({ name: "NoSyncDb", tables: NOTES_SCHEMA })), noSyncClean: ons.root.children.size === 0,
  };

  const o11 = new MockOpfs(), rb = 256 * 1024, dbH = 2 * 1024 * 1024, per = 2 * 1024 * 1024 + rb * 2 + BOOTSTRAP_ALLOWANCE + dbH;
  const hb = mkHost(o11, 606, { core: coreWasmMod }, { reqBufBytes: rb, respBufBytes: rb, maxSlots: 4, workerMemoryBudget: per * 2 + 128 * 1024 });
  for (const n of ["B1", "B2", "B3"]) await hb.create({ name: n, tables: NOTES_SCHEMA, heapBudget: BigInt(dbH) });
  const bo1 = await hb.open({ name: "B1" }), bo2 = await hb.open({ name: "B2" }), bo3 = await tryAsync(() => hb.open({ name: "B3" })), u2 = hb.admission.usedSlots;
  await hb.close(bo1.dbId); await hb.close(bo2.dbId); const u0 = hb.admission.usedSlots;
  const hs = mkHost(o11, 607, { core: coreWasmMod }, { reqBufBytes: rb, respBufBytes: rb, maxSlots: 4, workerMemoryBudget: 128 * 1024 * 1024 });
  for (let i = 1; i <= 5; i++) await hs.create({ name: `S${i}`, tables: NOTES_SCHEMA, heapBudget: BigInt(dbH) });
  const ops = []; for (let i = 1; i <= 4; i++) ops.push(await hs.open({ name: `S${i}` }));
  const u4 = hs.admission.usedSlots, s5o = await tryAsync(() => hs.open({ name: "S5" })), s5d = await tryAsync(() => hs.destroy("S5"));
  for (const x of ops) await hs.close(x.dbId);
  return { s8, s9: { sPks: sr.hits.map((h) => Number(h.pk)).sort((a, b) => a - b), vhLen: vh.length, vh0: Number(vh[0].pk), fu0: Number(fu[0].pk) }, s10, s11: { bo3, u2, u0, u4, s5o, s5d, uEnd: hs.admission.usedSlots } };
}

async function runTrapAndExchange(c) {
  const trapInst = mkTrapInst(c.trapWasmB64);
  const o12 = new MockOpfs(), h12 = mkHost(o12, 707);
  await h12.create({ name: "TrapA", tables: NOTES_SCHEMA, durabilityMode: "normal" }); await h12.create({ name: "HealthyB", tables: NOTES_SCHEMA, durabilityMode: "full" });
  const dbA = await AlienDBMobile.open({ name: "TrapA", host: h12 }), dbB = await AlienDBMobile.open({ name: "HealthyB", host: h12 });
  await dbA.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "unflushed-frame", 42n] } }]);
  await dbB.write([{ kind: "insert", tableId: 1n, row: { pk: 9n, values: [9n, "healthy-b", 100n] } }]);
  const itA = dbA.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator](); const ev0 = (await itA.next()).value;
  let settle; h12.trackStorageOp(dbA.dbId, new Promise((r) => { settle = r; }));
  const intA = h12.getDbInternalForTest(dbA.dbId), incA = intA.incarnation;
  o12.failFlush.set(`${OPFS_ROOT_DIR}/${C.encodeDbName("TrapA")}/ed-${intA.session.edId}/${intA.activeLogName}`, domErr("IOError", "df"));
  const rAe = intA.bridge._exports.adm_exec; let armed = true;
  intA.bridge._exports = { ...intA.bridge._exports, adm_exec(...a) { if (armed) { armed = false; trapInst.exports.trap(); } return rAe(...a); } };
  const p1 = dbA.get(1n, 1n), p2 = dbA.stats();
  const r1 = await tryAsync(() => p1), r2 = await tryAsync(() => p2);
  const lck = await tryAsync(() => AlienDBMobile.open({ name: "TrapA", host: h12 })), sl2 = h12.admission.usedSlots;
  const dr0 = h12.droppedLateReports, lateR = h12.deliverStorageReport(dbA.dbId, incA, C.OP.FLUSHED, [1n]), dr1 = h12.droppedLateReports;
  await dbB.write([{ kind: "insert", tableId: 1n, row: { pk: 10n, values: [10n, "still-alive", 200n] } }]);
  const bRow = await dbB.get(1n, 10n);
  settle(); await h12.awaitDrain(dbA.dbId); o12.failFlush.clear();
  const evD = (await itA.next()).value, evC = (await itA.next()).value, evDone = (await itA.next()).done, sl1 = h12.admission.usedSlots;
  const dbAR = await AlienDBMobile.open({ name: "TrapA", host: h12 }); const arFlags = [dbAR.readOnly, dbAR.durabilityDegraded]; await dbAR.close();
  await h12.create({ name: "TrapFlushOk", tables: NOTES_SCHEMA, durabilityMode: "normal" }); const dbOk = await AlienDBMobile.open({ name: "TrapFlushOk", host: h12 });
  await dbOk.write([{ kind: "insert", tableId: 1n, row: { pk: 77n, values: [77n, "drained-durable", 777n] } }]);
  const itOk = dbOk.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator](); await itOk.next();
  h12.getDbInternalForTest(dbOk.dbId).bridge._exports = { ...h12.getDbInternalForTest(dbOk.dbId).bridge._exports, adm_exec() { trapInst.exports.trap(); } };
  const okTrap = await tryAsync(() => dbOk.stats()); await h12.awaitDrain(dbOk.dbId); const evOkE = (await itOk.next()).value, okDone = (await itOk.next()).done;
  o12.simulateCrashDropUnflushed(); const dbOkR = await AlienDBMobile.open({ name: "TrapFlushOk", host: h12 }), okRow = await dbOkR.get(1n, 77n); const okRo = dbOkR.readOnly; await dbOkR.close();
  await h12.create({ name: "TrapNone", tables: NOTES_SCHEMA, durabilityMode: "none" }); const dbN = await AlienDBMobile.open({ name: "TrapNone", host: h12 });
  await dbN.write([{ kind: "insert", tableId: 1n, row: { pk: 5n, values: [5n, "none-row", 1n] } }]);
  h12.getDbInternalForTest(dbN.dbId).bridge._exports = { ...h12.getDbInternalForTest(dbN.dbId).bridge._exports, adm_exec() { trapInst.exports.trap(); } };
  const flN = o12.flushCount; const nTrap = await tryAsync(() => dbN.stats()); await h12.awaitDrain(dbN.dbId); const nNoFl = o12.flushCount === flN;
  await dbB.close(); const slEnd = h12.admission.usedSlots;

  const br = new WasmBridge(coreWasmMod); let s13;
  try {
    const a0 = br.allocCount, rp = br.reqPtr, sp = br.respPtr;
    br.exec(C.OP.CREATE, [[ [1n, "blobs", 1n, "id", 0n, 0n, [[1n, "id", 0n, false, false, 0n, false, 0n, 0n], [2n, "payload", 4n, false, true, 524288n, false, 0n, 0n]]] ], 1n, BigInt(C.DUR_MODE_NONE), BigInt(C.DUR_CLASS_NONE), 16777216n, 1048576n, 1n, new Uint8Array(8).fill(3), 1n], { throwOnError: true });
    const m0 = br.memoryByteLength, lb = new Uint8Array(256 * 1024).fill(0xab), sb = new Uint8Array(32).fill(0xcd); let loopOk = true;
    for (let i = 1; i <= 12; i++) {
      const pk = BigInt(i), bl = i % 2 === 0 ? lb : sb;
      const w = br.exec(C.OP.WRITE, [[[1n, 1n, [pk, [pk, bl]]]], 67108864n], { throwOnError: true }); br.exec(C.OP.PERSISTED, [w.body[0]], { throwOnError: true });
      const g = br.exec(C.OP.GET, [1n, pk], { throwOnError: true }); if (!g.body[0] || g.body[1][1][1].byteLength !== bl.byteLength) loopOk = false;
    }
    const ov = trySync(() => br.execRaw(new Uint8Array(C.ADMP_WASM_TOTAL_CAP)));
    s13 = { ok: [a0 === 2, loopOk, br.allocCount === 2, br.reqPtr === rp, br.respPtr === sp, br.memoryByteLength <= m0 + 64 * 1024 * 1024], ov };
  } finally { br.dispose(); }
  return {
    s12: { ev0: ev0.type, r1, r2, lck, sl2, lateOk: lateR === null && dr1 === dr0 + 1, bOk: bRow?.values[1] === "still-alive" && bRow?.values[2] === 200n, evD: [evD.type, Number(evD.fromLsn), Number(evD.toLsn)], evC: [evC.type, evC.reason, evDone], sl1, arFlags, okTrap, evOkE: [evOkE.type, evOkE.reason, okDone], okSurv: !okRo && okRow?.values[1] === "drained-durable" && okRow?.values[2] === 777n, nTrap, nNoFl, slEnd },
    s13, ...await runAdversarialTrapsAndWorker(trapInst),
  };
}

async function runAdversarialTrapsAndWorker(trapInst) {
  const o16 = new MockOpfs(), h16 = mkHost(o16, 801, { core: coreWasmMod, full: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  const m1 = await tryAsync(() => h16.create({ name: "ProfMis", tables: NOTES_SCHEMA, profile: "full", wasmBytes: coreWasmBytes })), m1Sz = o16.root.children.size;
  const m2 = await tryAsync(() => h16.create({ name: "ProfBad", tables: NOTES_SCHEMA, profile: "ultra" }));
  await h16.create({ name: "CoreOnly", tables: NOTES_SCHEMA, profile: "core" });
  const m3 = await tryAsync(() => h16.open({ name: "CoreOnly", profile: "full" })), m3Sl = h16.admission.usedSlots;

  const o17 = new MockOpfs(), h17 = mkHost(o17, 802, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  let unh = 0; const onU = () => { unh++; }; process.on("unhandledRejection", onU); let s17;
  try {
    await h17.create({ name: "QuotaPlain", tables: NOTES_SCHEMA, durabilityMode: "full" }); const db = await AlienDBMobile.open({ name: "QuotaPlain", host: h17 });
    const idb = h17.getDbInternalForTest(db.dbId); o17.failWrite.set(idb.activeLogName, domErr("QuotaExceededError", "full"));
    const wR = await tryAsync(() => db.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "tb", 1n] } }])); o17.failWrite.clear();
    const qFlags = [idb.session.poisoned, h17.adapter.quarantineRegistry.has(idb.session.quarantineKey), o17.getNode(`${OPFS_ROOT_DIR}/${C.encodeDbName("QuotaPlain")}/ed-${idb.session.edId}`).children.has(".write-failed")];
    await db.close(); const db2 = await AlienDBMobile.open({ name: "QuotaPlain", requireWritable: true, host: h17 }); const ro2 = db2.readOnly;
    await db2.write([{ kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "af", 2n] } }]); await db2.close();
    await new Promise((r) => setImmediate(r)); s17 = { wR, qFlags, ro2, unh };
  } finally { process.off("unhandledRejection", onU); }

  const o18 = new MockOpfs(), h18 = mkHost(o18, 803, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  await h18.create({ name: "PoisonDrain", tables: NOTES_SCHEMA, durabilityMode: "normal" }); const db18 = await AlienDBMobile.open({ name: "PoisonDrain", host: h18 });
  const it18 = db18.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator](); await it18.next();
  await db18.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "u", 1n] } }]); await it18.next();
  const i18 = h18.getDbInternalForTest(db18.dbId); o18.failFlush.set(i18.activeLogName, domErr("IOError", "ff"));
  const fl18 = await tryAsync(() => db18.flush()); o18.failFlush.clear(); const p18 = i18.session.poisoned, fc18 = o18.flushCount;
  i18.bridge._exports = { ...i18.bridge._exports, adm_exec() { trapInst.exports.trap(); } };
  const st18 = await tryAsync(() => db18.stats()); await h18.awaitDrain(db18.dbId);
  const s18 = { fl18, p18, st18, noReflush: o18.flushCount === fc18, evD: (await it18.next()).value, evE: (await it18.next()).value };

  const o19 = new MockOpfs(), h19 = mkHost(o19, 804, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  await h19.create({ name: "SubTrap", tables: NOTES_SCHEMA, durabilityMode: "full" }); const d19a = await AlienDBMobile.open({ name: "SubTrap", host: h19 });
  const s19a = d19a.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator](); await s19a.next();
  const i19a = h19.getDbInternalForTest(d19a.dbId), ox1 = i19a.bridge.exec.bind(i19a.bridge);
  i19a.bridge.exec = (op, body, opts) => { if (op === C.OP.SUBSCRIPTION_RESULT) throw i19a.bridge._onTrap(new WebAssembly.RuntimeError("sub"), "adm_exec"); return ox1(op, body, opts); };
  const r19a = await tryAsync(() => d19a.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "t", 1n] } }])); await h19.awaitDrain(d19a.dbId);
  const ev19a = (await s19a.next()).value, sl19a = h19.admission.usedSlots;
  await h19.create({ name: "CloseTrap", tables: NOTES_SCHEMA, durabilityMode: "full" }); const d19b = await AlienDBMobile.open({ name: "CloseTrap", host: h19 });
  const s19b = d19b.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })[Symbol.asyncIterator](); await s19b.next();
  const i19b = h19.getDbInternalForTest(d19b.dbId), ox2 = i19b.bridge.exec.bind(i19b.bridge);
  i19b.bridge.exec = (op, body, opts) => { if (op === C.OP.MAINTAIN) throw i19b.bridge._onTrap(new WebAssembly.RuntimeError("cls"), "adm_exec"); return ox2(op, body, opts); };
  await d19b.close(); const ev19b = (await s19b.next()).value, sl19b = h19.admission.usedSlots;

  const o20 = new MockOpfs(), h20 = mkHost(o20, 805, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  const e0 = o20.estimateCalls; await h20.create({ name: "NoneEst", tables: NOTES_SCHEMA, durabilityMode: "none" }); const e1 = o20.estimateCalls;
  const d20 = await AlienDBMobile.open({ name: "NoneEst", host: h20 }); const e2 = o20.estimateCalls; h20.adapter.invalidateSpaceSample();
  await d20.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "ne", 1n] } }]); const e3 = o20.estimateCalls, fl20 = o20.flushCount, pr20 = h20.classProbeCount; await d20.close();
  const enc20 = C.encodeDbName("NoneEst"), nn20 = o20.getNode(`${OPFS_ROOT_DIR}/${enc20}`), [ed20] = Array.from(nn20.children.keys());
  o20.putRawFile(`${OPFS_ROOT_DIR}/${enc20}/${ed20}/.write-failed`, new Uint8Array(4096).fill(0x55));
  const ro20 = await h20.open({ name: "NoneEst", requireWritable: false }); const ro20F = ro20.readOnly; await h20.close(ro20.dbId);
  nn20.children.get(ed20).children.set("stray-subdir", new MockDirNode("stray-subdir"));
  const d20Err = await tryAsync(() => h20.destroy("NoneEst"));

  const o21 = new MockOpfs(), h21 = mkHost(o21, 806, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024 });
  await h21.create({ name: "StallOpfs", tables: NOTES_SCHEMA, durabilityMode: "normal" }); const d21 = await AlienDBMobile.open({ name: "StallOpfs", host: h21 });
  const i21 = h21.getDbInternalForTest(d21.dbId); let rel21; o21.stallRemove.set("obsolete-temp.adms", () => new Promise((r) => { rel21 = r; }));
  o21.putRawFile(`${OPFS_ROOT_DIR}/${C.encodeDbName("StallOpfs")}/ed-${i21.session.edId}/obsolete-temp.adms`, new Uint8Array([1]));
  const rmOp = h21.trackStorageOp(d21.dbId, i21.session.deleteFile("obsolete-temp.adms"));
  i21.bridge._exports = { ...i21.bridge._exports, adm_exec() { trapInst.exports.trap(); } };
  const st21 = await tryAsync(() => d21.stats()), lk21 = await tryAsync(() => AlienDBMobile.open({ name: "StallOpfs", host: h21 })), sl21a = h21.admission.usedSlots;
  rel21(); await rmOp; await h21.awaitDrain(d21.dbId); const sl21b = h21.admission.usedSlots, re21 = await AlienDBMobile.open({ name: "StallOpfs", host: h21 }); await re21.close();

  disposeSharedWorker(); const o22 = new MockOpfs(); let spW = 0, tmW = 0;
  class MockDedicatedWorker {
    constructor() { spW++; this._t = false; this._h = mkHost(o22, 807 + spW, { core: coreWasmMod }, { reqBufBytes: 256 * 1024, respBufBytes: 256 * 1024, maxSlots: 4 }); const { port1, port2 } = new MessageChannel(); this._p1 = port1; this._p2 = port2; this._d = this._h.attachPort(port1); }
    postMessage(m) { this._p2.postMessage(m); } addEventListener(t, f) { this._p2.addEventListener(t, f); } start() { this._p2.start(); }
    terminate() { if (this._t) return; this._t = true; tmW++; this._d(); this._p1.close(); this._p2.close(); }
  }
  const env22 = { isSecureContext: true, WebAssembly, FileSystemSyncAccessHandle: function S() {}, Worker: MockDedicatedWorker, navigator: { storage: { ...o22.storageProvider, persist: async () => true }, locks: o22.locks } };
  let s22;
  try {
    for (let i = 1; i <= 5; i++) await AlienDBMobile.create({ name: `Sh${i}`, tables: NOTES_SCHEMA, heapBudget: 2n * 1024n * 1024n, env: env22 });
    const sp1 = spW, dbs = []; for (let i = 1; i <= 4; i++) dbs.push(await AlienDBMobile.open({ name: `Sh${i}`, env: env22 }));
    const sp2 = spW, idStr = typeof dbs[0].dbId === "string", sh5 = await tryAsync(() => AlienDBMobile.open({ name: "Sh5", env: env22 }));
    for (const d of dbs) await d.close(); await AlienDBMobile.destroy("Sh5", { env: env22 }); const sp3 = spW;
    await AlienDBMobile.create({ name: "TransDb", tables: NOTES_SCHEMA, heapBudget: 2n * 1024n * 1024n, dedicatedWorker: true, env: env22 }); const tr1 = [spW, tmW];
    const tdb = await AlienDBMobile.open({ name: "TransDb", dedicatedWorker: true, env: env22 }); const tr2 = [spW, tmW]; await tdb.close(); const tr3 = tmW;
    await AlienDBMobile.destroy("TransDb", { dedicatedWorker: true, env: env22 }); const tr4 = [spW, tmW];
    s22 = { sp1, sp2, idStr, sh5, sp3, tr1, tr2, tr3, tr4 };
  } finally { disposeSharedWorker(); }
  s22.tmEnd = tmW;
  return { s16: { m1, m1Sz, m2, m3, m3Sl }, s17, s18, s19: { r19a, ev19a, sl19a, ev19b, sl19b }, s20: { est: [e1 > e0, e2 > e1, e3 > e2, fl20 === 0, pr20 === 0], ro20F, d20Err }, s21: { st21, lk21, sl21a, sl21b }, s22 };
}

async function runCkptSyncAndClose() {
  const o23 = new MockOpfs(), h23 = mkHost(o23, 901, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "CkptApp", tables: NOTES_SCHEMA, durabilityMode: "normal", profile: "core", host: h23 });
  const d23 = await AlienDBMobile.open({ name: "CkptApp", profile: "core", host: h23 });
  await d23.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "alpha-before-ckpt", 10n] } }, { kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "beta-before-ckpt", 20n] } }]);
  const ck1 = await d23.maintainCheckpoint();
  await d23.write([{ kind: "insert", tableId: 1n, row: { pk: 3n, values: [3n, "gamma-after-ck1", 30n] } }]);
  const ck2 = await d23.maintainCheckpoint(), edF = [];
  for await (const [fn] of h23.getDbInternalForTest(d23.dbId).session.edDir.entries()) edF.push(fn);
  await d23.close();
  const d23b = await AlienDBMobile.open({ name: "CkptApp", profile: "core", host: h23 });
  const g23 = [await d23b.get(1n, 1n), await d23b.get(1n, 2n), await d23b.get(1n, 3n)], st23 = await d23b.stats();
  await d23b.close(); await AlienDBMobile.destroy("CkptApp", { host: h23 });

  const o24 = new MockOpfs(), h24 = mkHost(o24, 902, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "SyncRepA", tables: SYNC_SCHEMA, durabilityMode: "full", replicaId: 101n, profile: "core", host: h24 });
  await AlienDBMobile.create({ name: "SyncRepB", tables: SYNC_SCHEMA, durabilityMode: "full", replicaId: 202n, profile: "core", host: h24 });
  const da = await AlienDBMobile.open({ name: "SyncRepA", profile: "core", host: h24 }), db = await AlienDBMobile.open({ name: "SyncRepB", profile: "core", host: h24 });
  const gA = await da.syncCreateGroup(888n), gB = await db.syncJoin(888n);
  await da.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "web-from-A", 10n] } }], { physicalTimeMs: 1000n });
  await db.write([{ kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "web-from-B", 20n] } }], { physicalTimeMs: 1001n });
  let sA = await da.syncPass("repB", 1n, 16n); const sA0Ok = sA.kind === 1n && sA.wire instanceof Uint8Array && sA.wire.length > 0;
  let roundOk = true;
  for (let rt = 0; rt < 16 && sA.kind === 1n && sA.wire; rt++) {
    const rB = await db.syncStep({ role: 0n, peerId: "repA", wire: sA.wire, physicalTimeMs: BigInt(2000 + rt), maxRespRows: 256n });
    if (rB.role !== 0n || !(rB.responseWire instanceof Uint8Array) || rB.responseWire.length === 0) roundOk = false;
    sA = await da.syncStep({ role: 1n, peerId: "repB", wire: rB.responseWire, physicalTimeMs: BigInt(2100 + rt), maxRespRows: 256n });
    if (sA.role !== 1n) roundOk = false;
  }
  const ckA = await da.maintainCheckpoint(), ckB = await db.maintainCheckpoint(); await da.close(); await db.close();
  const da2 = await AlienDBMobile.open({ name: "SyncRepA", profile: "core", host: h24 }), db2 = await AlienDBMobile.open({ name: "SyncRepB", profile: "core", host: h24 });
  const convOk = rowEq(await da2.get(1n, 1n), 1n, "web-from-A", 10n) && rowEq(await da2.get(1n, 2n), 2n, "web-from-B", 20n) && rowEq(await db2.get(1n, 1n), 1n, "web-from-A", 10n) && rowEq(await db2.get(1n, 2n), 2n, "web-from-B", 20n);
  const p2 = await da2.syncPass("repB", 2n, 8n), ab2 = await da2.syncAbort("repB");
  await da2.close(); await db2.close(); await AlienDBMobile.destroy("SyncRepA", { host: h24 }); await AlienDBMobile.destroy("SyncRepB", { host: h24 });

  const o25 = new MockOpfs(), h25 = mkHost(o25, 951, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "AdvWebDb", profile: "core", durabilityMode: "normal", tables: NOTES_SCHEMA, host: h25 });
  const d25 = await AlienDBMobile.open({ name: "AdvWebDb", profile: "core", host: h25 });
  const rm1 = await tryAsync(() => d25.maintain([1n, 1n, 1000n])), rm2 = await tryAsync(() => d25.maintain([2n, 2n, new Uint8Array(8)]));
  const rec25 = h25.getDbInternalForTest(d25.dbId), protErrs = [];
  for (const p of ["manifest.0", "manifest.1", "genesis.adms", ".lock", ".stable", ".destroying", rec25.activeLogName]) protErrs.push(await tryAsync(() => rec25.session.deleteFile(p)));
  await d25.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "keep-seg", 10n] } }], { explicitFlush: true });
  const oWm = rec25.session.writeManifestSlot.bind(rec25.session); rec25.session.writeManifestSlot = async () => { throw new C.AlienDBError("persist-failed", "mf"); };
  const mfR = await tryAsync(() => d25.maintainCheckpoint()); rec25.session.writeManifestSlot = oWm;
  const keptSeg = (await rec25.session.listEngineFiles()).some((f) => /^seg-[0-9]+-[0-9]+\.adms$/.test(f));
  await d25.close(); await AlienDBMobile.destroy("AdvWebDb", { host: h25 });
  await AlienDBMobile.create({ name: "AdvCloseFailDb", profile: "core", durabilityMode: "normal", tables: NOTES_SCHEMA, host: h25 });
  const d25b = await AlienDBMobile.open({ name: "AdvCloseFailDb", profile: "core", host: h25 }), ev25 = [];
  const pump = (async () => { for await (const e of d25b.subscribe({ targetTableIds: [1n], query: { tableId: 1n } })) ev25.push(e.type); })();
  await d25b.write([{ kind: "insert", tableId: 1n, row: { pk: 7n, values: [7n, "unflushed-normal", 77n] } }]);
  const r25b = h25.getDbInternalForTest(d25b.dbId), oFf = r25b.session.flushFile.bind(r25b.session);
  r25b.session.flushFile = async () => { throw new C.AlienDBError("persist-failed", "cf"); };
  const cfR = await tryAsync(() => d25b.close()); r25b.session.flushFile = oFf; await pump; await AlienDBMobile.destroy("AdvCloseFailDb", { host: h25 });

  const o26 = new MockOpfs(), h26 = mkHost(o26, 952, { full: fullWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "FullCkptReopenDb", profile: "full", durabilityMode: "full", tables: NOTES_SCHEMA, host: h26 });
  const d26 = await AlienDBMobile.open({ name: "FullCkptReopenDb", profile: "full", host: h26 });
  await d26.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "quantum vector engine", 10n] } }, { kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "solar wind turbine", 20n] } }]);
  await d26.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]); await d26.maintain([20n, 100n, 2n, 4n, 1048576n, 1n]);
  await d26.maintain([21n, 100n, 1n, [1.0, 0.0, 0.0, 0.0], 1n, 0n]); await d26.maintain([21n, 100n, 2n, [0.0, 1.0, 0.0, 0.0], 2n, 0n]);
  await d26.maintain([11n, 1n]); const [sg, sni, sp] = await d26.maintain([13n, 1n]), [admv] = await d26.maintain([25n, 100n]);
  const ck26 = await d26.maintainCheckpoint(); await d26.close();
  const d26b = await AlienDBMobile.open({ name: "FullCkptReopenDb", profile: "full", host: h26 }); const r26 = await d26b.get(1n, 1n);
  await d26b.maintain([10n, 1n, 1n, [[1n, 1.5]], false, 0n, false]); await d26b.maintain([14n, 1n, sg, sni, sp]); await d26b.maintain([26n, 100n, 1048576n, admv, 1n]);
  const sr26 = await d26b.search({ tableId: 1n, query: "quant", k: 5n, allPrefix: true });
  const vh26 = await d26b.vectorSearch({ structId: 100n, vector: [0.95, 0.05, 0.0, 0.0], k: 2n, efSearch: 16n, exact: true });
  await d26b.close(); await AlienDBMobile.destroy("FullCkptReopenDb", { host: h26 });

  const o27 = new MockOpfs(), h27 = mkHost(o27, 953, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "CloseFenceDb", profile: "core", tables: NOTES_SCHEMA, durabilityMode: "full", host: h27 });
  const d27 = await AlienDBMobile.open({ name: "CloseFenceDb", profile: "core", host: h27 });
  const e27 = h27._openDbs.get(d27._dbId), oAp = e27.session.appendLog.bind(e27.session);
  let relAp, stAp; const apGate = new Promise((r) => { relAp = r; }), apEnt = new Promise((r) => { stAp = r; }); let first = true;
  e27.session.appendLog = async (n, b) => { if (first) { first = false; stAp(); await apGate; } return await oAp(n, b); };
  const preW = d27.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "pre-close", 10n] } }]); await apEnt;
  const c1 = d27.close(), c2 = d27.close(), postW = d27.write([{ kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "post-close", 20n] } }]);
  const postWR = await tryAsync(() => postW); relAp();
  const [prR, c1R, c2R] = await Promise.allSettled([preW, c1, c2]);
  const d27b = await AlienDBMobile.open({ name: "CloseFenceDb", profile: "core", host: h27 });
  const f1 = await d27b.get(1n, 1n), f2 = await d27b.get(1n, 2n); await d27b.close(); await AlienDBMobile.destroy("CloseFenceDb", { host: h27 });

  return {
    s23: { ok: [ck1.checkpointId === 1n, ck1.segmentName.startsWith("seg-1-"), ck1.registerSegmentName === null, ck2.checkpointId === 2n, ck2.obsoleteFiles.includes(ck1.segmentName), !edF.includes(ck1.segmentName), edF.includes(ck2.segmentName), rowEq(g23[0], 1n, "alpha-before-ckpt", 10n), rowEq(g23[1], 2n, "beta-before-ckpt", 20n), rowEq(g23[2], 3n, "gamma-after-ck1", 30n), st23.cutLsn >= 2n] },
    s24: { ok: [gA.groupId === 888n && gA.flushBeforePublish, gB.groupId === 888n && gB.flushBeforePublish, sA0Ok, roundOk, sA.kind === 2n, Boolean(ckA.registerSegmentName?.startsWith("seg-1-2")), Boolean(ckB.registerSegmentName?.startsWith("seg-1-2")), convOk, p2.kind === 1n, ab2.remainingPasses === 0n] },
    s25: { rm1, rm2, protErrs, mfR, keptSeg, cfR, hasDurLost: ev25.includes("durability-lost") },
    s26: { ok: [Array.isArray(sp) && sp.length === 1, admv instanceof Uint8Array && admv.length > 0, Boolean(ck26.segmentName?.startsWith("seg-1-")), rowEq(r26, 1n, "quantum vector engine", 10n), sr26.hits.length === 1 && sr26.hits[0].pk === 1n, vh26.length === 2 && vh26[0].pk === 1n] },
    s27: { c207: C.errorCodeFromStatus(207), postWR, statuses: [prR.status, c1R.status, c2R.status], rowsOk: rowEq(f1, 1n, "pre-close", 10n) && f2 === null },
  };
}

async function runSealE2e() {
  const mkKey = (s, step = 1) => { const b = new Uint8Array(32); for (let i = 0; i < 32; i++) b[i] = (s + i * step) & 255; return b; };
  const o28 = new MockOpfs(), h28 = mkHost(o28, 997, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  const preSeal = h28._compiledModules.has("seal");
  const dbId = mkKey(17), dek = mkKey(65), dSync = mkKey(129), cfg = { dbId, dekAtRest: dek, groupId: 42n, dekSync: dSync };
  await AlienDBMobile.create({ name: "SealedWebDb", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "core", seal: cfg, sealWasmBytes, host: h28 });
  const postSeal = h28._compiledModules.has("seal");
  const db = await AlienDBMobile.open({ name: "SealedWebDb", profile: "core", requireWritable: true, seal: cfg, host: h28 });
  await db.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "sealed-alpha", 100n] } }, { kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "sealed-beta", 200n] } }], { flush: true });
  await db.maintainCheckpoint();
  await db.write([{ kind: "insert", tableId: 1n, row: { pk: 3n, values: [3n, "post-ckpt-gamma", 300n] } }], { flush: true });
  const mkAdmc = (k, gid) => { const b = new Uint8Array(68), dv = new DataView(b.buffer); b.set([0x41, 0x44, 0x4d, 0x43, 1, k, 0, 0], 0); dv.setBigUint64(8, gid, true); for (let i = 0; i < 32; i++) b[16 + i] = 0x30 + (i % 10); dv.setBigUint64(48, 1n, true); dv.setBigUint64(56, 1n, true); dv.setUint32(64, C.crc32c(b.subarray(0, 64)), true); return b; };
  const rq = mkAdmc(1, 42n), rs = mkAdmc(2, 42n), srq = await db.syncSeal(1, rq), srs = await db.syncSeal(2, rs);
  const rtOk = Buffer.from(await db.syncOpen(1, srq)).equals(Buffer.from(rq)) && Buffer.from(await db.syncOpen(2, srs)).equals(Buffer.from(rs));
  const dirErr = await tryAsync(() => db.syncOpen(2, srq)); const tamp = srq.slice(); tamp[tamp.length - 1] ^= 255; const tampErr = await tryAsync(() => db.syncOpen(1, tamp));
  await db.close();
  const snap = (n, p = "") => { const a = []; for (const [k, ch] of n.children.entries()) { const fp = p ? `${p}/${k}` : k; if (ch.kind === "directory") a.push(...snap(ch, fp)); else a.push(`${fp}:${ch.pending.byteLength}:${C.crc32c(ch.pending)}:${ch.durable.byteLength}:${C.crc32c(ch.durable)}`); } return a.sort().join("|"); };
  const sn0 = snap(o28.root);
  const rejOpens = [
    await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", host: h28 })),
    await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", seal: { dbId, dekAtRest: mkKey(201) }, host: h28 })),
    await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", seal: { dbId, dekAtRest: new Uint8Array(32) }, host: h28 })),
    await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", seal: { ...cfg, minGeneration: -1n }, host: h28 })),
    await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", seal: { ...cfg, minGeneration: 1n << 64n }, host: h28 })),
  ];
  const snapEq = snap(o28.root) === sn0;
  const db2 = await AlienDBMobile.open({ name: "SealedWebDb", profile: "core", requireWritable: true, seal: cfg, host: h28 });
  const g2Ok = db2.manifestGeneration >= 3n && (await db2.get(1n, 1n))?.values[1] === "sealed-alpha" && (await db2.get(1n, 2n))?.values[1] === "sealed-beta" && (await db2.get(1n, 3n))?.values[1] === "post-ckpt-gamma";
  await db2.write([{ kind: "insert", tableId: 1n, row: { pk: 4n, values: [4n, "before-crash", 400n] } }], { flush: true });
  await h28._openDbs.get(db2._dbId).session.appendLog(h28._openDbs.get(db2._dbId).activeLogName, new Uint8Array([0xde, 0xad, 0xbe, 0xef, 1, 2]));
  const gPre = db2.manifestGeneration; await db2.close();
  const rbErr = await tryAsync(() => AlienDBMobile.open({ name: "SealedWebDb", profile: "core", seal: { ...cfg, minGeneration: gPre + 10n }, host: h28 }));
  const db3 = await AlienDBMobile.open({ name: "SealedWebDb", profile: "core", requireWritable: true, seal: { ...cfg, minGeneration: gPre }, host: h28 });
  const g3Ok = (await db3.get(1n, 1n))?.values[1] === "sealed-alpha" && (await db3.get(1n, 3n))?.values[1] === "post-ckpt-gamma" && (await db3.get(1n, 4n))?.values[1] === "before-crash";
  await db3.close(); await AlienDBMobile.destroy("SealedWebDb", { host: h28 });
  await AlienDBMobile.create({ name: "PlainWebDb", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "core", host: h28 });
  const plainErr = await tryAsync(() => AlienDBMobile.open({ name: "PlainWebDb", profile: "core", seal: cfg, host: h28 }));
  await AlienDBMobile.destroy("PlainWebDb", { host: h28 });

  const o29 = new MockOpfs(), h29 = mkHost(o29, 998, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  const sk = mkKey(77, 3), sA = { dbId: mkKey(11, 3), dekAtRest: mkKey(22, 3), groupId: 777n, dekSync: sk }, sB = { dbId: mkKey(33, 3), dekAtRest: mkKey(44, 3), groupId: 777n, dekSync: sk };
  await AlienDBMobile.create({ name: "SealedSyncA", tables: SYNC_SCHEMA, durabilityMode: "full", replicaId: 101n, profile: "core", seal: sA, sealWasmBytes, host: h29 });
  await AlienDBMobile.create({ name: "SealedSyncB", tables: SYNC_SCHEMA, durabilityMode: "full", replicaId: 202n, profile: "core", seal: sB, host: h29 });
  const dA = await AlienDBMobile.open({ name: "SealedSyncA", profile: "core", seal: sA, host: h29 }), dB = await AlienDBMobile.open({ name: "SealedSyncB", profile: "core", seal: sB, host: h29 });
  await dA.syncCreateGroup(777n); await dB.syncJoin(777n);
  await dA.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "sealed-A", 10n] } }], { physicalTimeMs: 1000n });
  await dB.write([{ kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "sealed-B", 20n] } }], { physicalTimeMs: 1001n });
  let stA = await dA.syncPass("repB", 1n, 16n); const admeHdr = new TextDecoder().decode(stA.wire.subarray(0, 4));
  const dgErr = await tryAsync(() => dB.syncStep({ role: 0n, peerId: "repA", wire: stA.wire, sealed: false }));
  let respAdme = true;
  for (let rt = 0; rt < 16 && stA.kind === 1n && stA.wire; rt++) {
    const rB = await dB.syncStep({ role: 0n, peerId: "repA", wire: stA.wire, physicalTimeMs: BigInt(2000 + rt), maxRespRows: 256n });
    if (new TextDecoder().decode(rB.responseWire.subarray(0, 4)) !== "ADME") respAdme = false;
    stA = await dA.syncStep({ role: 1n, peerId: "repB", wire: rB.responseWire, physicalTimeMs: BigInt(2100 + rt), maxRespRows: 256n });
  }
  const s29Conv = stA.kind === 2n && (await dA.get(1n, 2n))?.values[1] === "sealed-B" && (await dB.get(1n, 1n))?.values[1] === "sealed-A";
  const ck29 = await dA.maintainCheckpoint(); await dA.close(); await dB.close();
  await AlienDBMobile.destroy("SealedSyncA", { host: h29 }); await AlienDBMobile.destroy("SealedSyncB", { host: h29 });

  const o30 = new MockOpfs(), h30 = mkHost(o30, 999, { core: coreWasmMod }, { reqBufBytes: 8 * 1024 * 1024, respBufBytes: 1024 * 1024 });
  const BIG = [{ id: 1n, name: "blobs", version: 1n, pkColumn: "id", columns: [{ id: 1n, name: "id", type: "i64", nullable: false }, { id: 2n, name: "payload", type: "bytes", nullable: false, maxBytes: 262144n }] }];
  const c30 = { dbId: mkKey(51, 5), dekAtRest: mkKey(61, 5) };
  await AlienDBMobile.create({ name: "SealedBigDb", tables: BIG, durabilityMode: "normal", heapBudget: 32n * 1024n * 1024n, profile: "core", seal: c30, sealWasmBytes, host: h30 });
  const d30 = await AlienDBMobile.open({ name: "SealedBigDb", profile: "core", requireWritable: true, seal: c30, host: h30 });
  const ch = new Uint8Array(100 * 1024); for (let i = 0; i < ch.length; i++) ch[i] = (i * 13 + 7) & 255;
  for (let r = 1; r <= 45; r++) { ch[0] = r; await d30.write([{ kind: "insert", tableId: 1n, row: { pk: BigInt(r), values: [BigInt(r), ch] } }]); }
  await d30.flush(); const bigLog = h30.getDbInternalForTest(d30._dbId).activeLogOffset > 4n * 1024n * 1024n; await d30.close();
  const d30b = await AlienDBMobile.open({ name: "SealedBigDb", profile: "core", requireWritable: true, seal: c30, host: h30 });
  const r1 = await d30b.get(1n, 1n), r45 = await d30b.get(1n, 45n);
  const rec30 = h30.getDbInternalForTest(d30b._dbId), saltRef = rec30.activeLogSalt, saltNz = saltRef.some((b) => b !== 0);
  rec30.sealBridge._exports = { ...rec30.sealBridge._exports, adm_seal_log_frame_seal: () => { throw new WebAssembly.RuntimeError("seal trap"); } };
  const st30 = await tryAsync(() => d30b.write([{ kind: "insert", tableId: 1n, row: { pk: 46n, values: [46n, new Uint8Array([1, 2, 3])] } }]));
  await h30.awaitDrain(d30b._dbId);
  const clean30 = [rec30.sealBridge === null, rec30.sealKr === 0n, rec30.sealLogs.length === 0, saltRef.every((b) => b === 0), h30.openDbCount === 0];
  await AlienDBMobile.destroy("SealedBigDb", { host: h30 });
  return {
    s28: { hasSealBytes: Boolean(sealWasmBytes?.byteLength > 0), preSeal, postSeal, rtOk, dirErr, tampErr, rejOpens, snapEq, g2Ok, rbErr, g3Ok, plainErr },
    s29: { admeHdr, dgErr, respAdme, s29Conv, genOk: ck29.manifestGeneration >= 3n },
    s30: { bigLog, rowsOk: r1.values[1].byteLength === 102400 && r1.values[1][0] === 1 && r45.values[1].byteLength === 102400 && r45.values[1][0] === 45, saltNz, st30, clean30 },
  };
}

async function runR2Sdk() {
  const o31 = new MockOpfs(), h31 = mkHost(o31, 977, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "R2WebCancelDb", durabilityMode: "full", tables: NOTES_SCHEMA, profile: "core", host: h31 });
  const d31 = await AlienDBMobile.open({ name: "R2WebCancelDb", profile: "core", requireWritable: true, host: h31 });
  const preAb = new AbortController(); preAb.abort(); const r31 = h31.getDbInternalForTest(d31._dbId), ck0 = r31.nextCkptId ?? 1n;
  const ab1 = await tryAsync(() => d31.maintainCheckpoint({ signal: preAb.signal })); const ckSame = (r31.nextCkptId ?? 1n) === ck0;
  await d31.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "r2-web-row", 10n] } }]);
  const blk = d31.write([{ kind: "insert", tableId: 1n, row: { pk: 2n, values: [2n, "r2-web-row-2", 20n] } }]);
  const cs = [], ps = []; for (let i = 0; i < 5; i++) { const ac = new AbortController(); cs.push(ac); ps.push(d31.maintainCheckpoint({ signal: ac.signal })); }
  for (const ac of cs) ac.abort(); await blk; const qAbs = []; for (const p of ps) qAbs.push(await tryAsync(() => p));
  const staleF = h31.cancelCheckpoint(d31._dbId, 999999), ckOk = (await d31.maintainCheckpoint()).checkpointId >= 1n;
  const edDir = r31.session.edDir; await r31.session.writeFileChunk("seg-77-0.adms", 0, new Uint8Array(4096).fill(0x41));
  const sz2 = await r31.session.writeFileChunk("seg-77-0.adms", 4096, new Uint8Array(2048).fill(0x42)); await d31.close();
  const rd1 = await h31.adapter._readFileChunk(edDir, "seg-77-0.adms", 0, 4096), rd2 = await h31.adapter._readFileChunk(edDir, "seg-77-0.adms", 4096, 4096);
  await AlienDBMobile.destroy("R2WebCancelDb", { host: h31 });

  const opRt = [C.OP.LOAD_CHUNK, C.OP.OPEN_DEFS, C.OP.CHECKPOINT_READ_CHUNK, C.OP.CHECKPOINT_ATTACH_EXT].every((op) => { const d = C.admqDecode(C.admqEncode(op, [1n])); return d.code === op && d.body[0] === 1n; });
  const badOps = [trySync(() => C.admqEncode(11, null)), trySync(() => C.admqEncode(73, null))];
  const odm = C.admqEncode(C.OP.OPEN_DEFS, [[1n, 2n, [[1n, 2.5], [3n, 1.0]], true, 4n, true]]);
  const golden = Array.from(odm.slice(16, odm.byteLength - 4));
  const o32 = new MockOpfs(), h32 = mkHost(o32, 988, { search: searchWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "OpenDefsWebDb", tables: NOTES_SCHEMA, durabilityMode: "full", profile: "search", host: h32 });
  const d32 = await AlienDBMobile.open({ name: "OpenDefsWebDb", profile: "search", requireWritable: true, host: h32 });
  await d32.maintain([10n, 1n, 1n, [[1n, 2.0]], false, 0n, false]); await d32.maintainCheckpoint();
  await d32.write([{ kind: "insert", tableId: 1n, row: { pk: 10n, values: [10n, "quantum physics handbook", 50n] } }, { kind: "insert", tableId: 1n, row: { pk: 20n, values: [20n, "quick brown fox recipe", 60n] } }, { kind: "insert", tableId: 1n, row: { pk: 30n, values: [30n, "quantum computing primer", 70n] } }]);
  await d32.flush(); await d32.close();
  const badVer = await tryAsync(() => AlienDBMobile.open({ name: "OpenDefsWebDb", profile: "search", requireWritable: true, searchDefs: [{ tableId: 1n, defVersion: 2n, fields: [[1n, 2.0]], hasRank: false, rankCol: 0n, rankDesc: false }], host: h32 }));
  const dNoD = await AlienDBMobile.open({ name: "OpenDefsWebDb", profile: "search", requireWritable: true, host: h32 });
  const noDefS = await tryAsync(() => dNoD.search({ tableId: 1n, query: "quant", k: 5n, allPrefix: true })); await dNoD.close();
  const dDef = await AlienDBMobile.open({ name: "OpenDefsWebDb", profile: "search", requireWritable: true, searchDefs: [{ tableId: 1n, defVersion: 1n, fields: [[1n, 2.0]], hasRank: false, rankCol: 0n, rankDesc: false }], host: h32 });
  const sr32 = await dDef.search({ tableId: 1n, query: "quant", k: 5n, allPrefix: true }); await dDef.close(); await AlienDBMobile.destroy("OpenDefsWebDb", { host: h32 });

  return {
    s31: { ab1, ckSame, qAbs, staleF, ckOk, sz2, chOk: rd1.kind === "ok" && rd1.bytes.length === 4096 && rd1.bytes[0] === 0x41 && rd2.kind === "ok" && rd2.bytes.length === 2048 && rd2.bytes[0] === 0x42 && rd2.done === true },
    s32: { opRt, badOps, golden, badVer, noDefS, pks: sr32.hits.map((h) => Number(h.pk)).sort((a, b) => a - b) },
    s33: await runR2Phase2Part2(),
  };
}

async function runR2Phase2Part2() {
  const stMap = [C.errorCodeFromStatus(C.STATUS.BUSY), C.errorCodeFromStatus(110), C.errorCodeFromStatus(1), C.errorCodeFromStatus(C.STATUS.CORRUPT), C.STATUS.CORRUPT];
  const opfs = new MockOpfs(), host = mkHost(opfs, 1203, { core: coreWasmMod }, { reqBufBytes: 1024 * 1024, respBufBytes: 1024 * 1024 });
  await AlienDBMobile.create({ name: "R2P2WebV2Db", durabilityMode: "full", tables: NOTES_SCHEMA, profile: "core", host });
  const db = await AlienDBMobile.open({ name: "R2P2WebV2Db", profile: "core", requireWritable: true, host });
  const act30 = [await tryAsync(() => db.maintain([30, 2, 1n << 50n])), await tryAsync(() => db.maintain([30n, 2n, 1n << 50n]))];
  const blk = db.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "row-1", 10n] } }]);
  const mutA = [6n], pM = db.maintain(mutA); mutA[0] = 30n; mutA.push(2n, 1n << 50n); await blk; await pM; await db.close();
  const db2 = await AlienDBMobile.open({ name: "R2P2WebV2Db", profile: "core", requireWritable: true, host });
  const sf2 = (await db2.setSegFormat(2)).segFormat;
  const pad = "x".repeat(200), batch = []; for (let i = 2; i <= 350; i++) batch.push({ kind: "insert", tableId: 1n, row: { pk: BigInt(i), values: [BigInt(i), pad, BigInt(i * 3)] } });
  await db2.write(batch);
  const g0 = (await db2.stats()).manifestGen, rbErrs = [];
  for (const mode of ["payload", "trailer", "eof"]) {
    host._ckptPostFlushHook = async (s, fn) => {
      const e = await s._acquireHandle(fn, false), sz = e.handle.getSize(), b = new Uint8Array(1);
      if (mode === "payload") { e.handle.read(b, { at: 120 }); b[0] ^= 1; e.handle.write(b, { at: 120 }); }
      else if (mode === "trailer") { e.handle.read(b, { at: sz - 1 }); b[0] ^= 1; e.handle.write(b, { at: sz - 1 }); }
      else e.handle.write(new Uint8Array([0x5a]), { at: sz });
      e.handle.flush();
    };
    const r = await tryAsync(() => db2.maintainCheckpoint()); host._ckptPostFlushHook = null;
    rbErrs.push({ r, same: (await db2.stats()).manifestGen === g0 });
  }
  await db2.maintainCheckpoint(); const g1Ok = (await db2.stats()).manifestGen === g0 + 1n; await db2.close();
  const dLw = await AlienDBMobile.open({ name: "R2P2WebV2Db", profile: "core", requireWritable: true, openVerify: "lazy-block", segFormat: 2, host });
  for (let i = 0; i < 3; i++) await dLw.maintainCheckpoint();
  const lwOk = (await dLw.get(1n, 1n))?.pk === 1n && (await dLw.get(1n, 150n))?.pk === 150n;
  await dLw.write([{ kind: "insert", tableId: 1n, row: { pk: 901n, values: [901n, "post-3-ckpt", 9n] } }]); await dLw.maintainCheckpoint(); await dLw.close();

  const dBd = await AlienDBMobile.open({ name: "R2P2WebV2Db", profile: "core", requireWritable: true, segFormat: 2, host }); const gBd = (await dBd.stats()).manifestGen;
  host._ckptPostFlushHook = async (s, fn) => {
    const e = await s._acquireHandle(fn, false), buf = new Uint8Array(e.handle.getSize()); e.handle.read(buf, { at: 0 });
    const dv = new DataView(buf.buffer), pl = Number(dv.getBigUint64(64, true));
    if (dv.getUint32(4, true) === 2 && pl >= 48) {
      dv.setUint32(80 + dv.getUint32(92, true) + 8, 999999, true);
      const nb = (pl + 65535) >>> 16, ftOff = 80 + pl, ftLen = 20 + nb * 4;
      dv.setUint32(ftOff + 16, C.crc32c(buf, 80, Math.min(65536, pl)), true);
      const mb = new Uint8Array(80 + ftLen - 4); mb.set(buf.subarray(0, 80), 0); mb.set(buf.subarray(ftOff, ftOff + ftLen - 4), 80);
      dv.setUint32(ftOff + ftLen - 4, C.crc32c(mb, 0, mb.byteLength), true); e.handle.write(buf, { at: 0 }); e.handle.flush();
    }
  };
  const bdR = await tryAsync(() => dBd.maintainCheckpoint()); host._ckptPostFlushHook = null; const bdSame = (await dBd.stats()).manifestGen === gBd; await dBd.close();

  await AlienDBMobile.create({ name: "R2P2WebAdrgDb", durabilityMode: "full", tables: SYNC_SCHEMA, profile: "core", host });
  const dRg = await AlienDBMobile.open({ name: "R2P2WebAdrgDb", profile: "core", requireWritable: true, host });
  await dRg.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "sync-v1", 1n] } }]); const rg0 = (await dRg.stats()).manifestGen;
  host._ckptPostFlushHook = async (s, fn) => { if (!fn.endsWith("-2.adms")) return; const e = await s._acquireHandle(fn, false), b = new Uint8Array(1); e.handle.read(b, { at: 85 }); b[0] ^= 1; e.handle.write(b, { at: 85 }); e.handle.flush(); };
  const rgR = await tryAsync(() => dRg.maintainCheckpoint()); host._ckptPostFlushHook = null; const rgSame = (await dRg.stats()).manifestGen === rg0;
  await dRg.maintainCheckpoint(); const rgOk = (await dRg.stats()).manifestGen === rg0 + 1n; await dRg.close();
  await AlienDBMobile.destroy("R2P2WebAdrgDb", { host }); await AlienDBMobile.destroy("R2P2WebV2Db", { host });

  const sCfg = { dbId: new Uint8Array(32).fill(0x31), dekAtRest: new Uint8Array(32).fill(0x52) };
  await AlienDBMobile.create({ name: "R2P2WebSealDb", durabilityMode: "full", tables: NOTES_SCHEMA, profile: "core", seal: sCfg, sealWasmBytes, host });
  const sOp2 = await tryAsync(() => AlienDBMobile.open({ name: "R2P2WebSealDb", profile: "core", requireWritable: true, seal: sCfg, sealWasmBytes, segFormat: 2, host }));
  const sdb = await AlienDBMobile.open({ name: "R2P2WebSealDb", profile: "core", requireWritable: true, seal: sCfg, sealWasmBytes, host });
  const sSf2 = await tryAsync(() => sdb.setSegFormat(2)), sA30 = await tryAsync(() => sdb.maintain([30n, 2n, 1n << 50n]));
  await sdb.write([{ kind: "insert", tableId: 1n, row: { pk: 1n, values: [1n, "sealed-row", 42n] } }]); const sg0 = (await sdb.stats()).manifestGen;
  host._ckptPostFlushHook = async (s, fn) => { const e = await s._acquireHandle(fn, false), b = new Uint8Array(1); e.handle.read(b, { at: 90 }); b[0] ^= 1; e.handle.write(b, { at: 90 }); e.handle.flush(); };
  const sTamp = await tryAsync(() => sdb.maintainCheckpoint()); host._ckptPostFlushHook = null; const sgSame = (await sdb.stats()).manifestGen === sg0;
  await sdb.maintainCheckpoint(); const sgOk = (await sdb.stats()).manifestGen === sg0 + 1n; await sdb.close(); await AlienDBMobile.destroy("R2P2WebSealDb", { host });

  await AlienDBMobile.create({ name: "R2P2WebFenceDb", durabilityMode: "full", tables: NOTES_SCHEMA, profile: "core", host }); let lGen = 1n;
  for (let i = 1; i <= 12; i++) { const f = await AlienDBMobile.open({ name: "R2P2WebFenceDb", profile: "core", requireWritable: true, host }); await f.write([{ kind: "insert", tableId: 1n, row: { pk: BigInt(i), values: [BigInt(i), `fence-${i}`, BigInt(i)] } }]); lGen = (await f.stats()).manifestGen; await f.close(); }
  const fDb = await AlienDBMobile.open({ name: "R2P2WebFenceDb", profile: "core", requireWritable: true, host });
  const fGenOk = (await fDb.stats()).manifestGen === lGen + 2n, fPend = (await fDb.poll()).rebuildFencePending;
  await fDb.write([{ kind: "insert", tableId: 1n, row: { pk: 13n, values: [13n, "post-fence", 13n] } }]);
  const g13 = (await fDb.get(1n, 13n))?.values[1]; await fDb.close(); await AlienDBMobile.destroy("R2P2WebFenceDb", { host });

  const bom = C.admrDecode(C.admrEncode(0, ["\uFEFFabc", "\uFEFF"])).body;
  const fb = Object.create(WasmSealBridge.prototype); fb._checkLive = () => {};
  const sb1 = trySync(() => fb.sealSync(1n, 1n, new Uint8Array(10), new Uint8Array(1))), sb2 = trySync(() => fb.openSync(1n, 1n, new Uint8Array(3670017)));
  return { stMap, act30, sf2, rbErrs, g1Ok, lwOk, bdR, bdSame, rgR, rgSame, rgOk, sOp2, sSf2, sA30, sTamp, sgSame, sgOk, fGenOk, fPend, g13, bomOk: bom[0] === "\uFEFFabc" && bom[1] === "\uFEFF", sb1, sb2 };
}

const out = [];
for (const c of JSON.parse(fs.readFileSync(0, "utf8"))) {
  if (c.op === "codec_states") out.push(await runCodecAndStates(c));
  else if (c.op === "opfs_faults") out.push(await runOpfsFaults());
  else if (c.op === "live_profiles") out.push(await runLiveProfiles());
  else if (c.op === "trap_exchange") out.push(await runTrapAndExchange(c));
  else if (c.op === "ckpt_sync") out.push(await runCkptSyncAndClose());
  else if (c.op === "seal_e2e") out.push(await runSealE2e());
  else if (c.op === "r2_sdk") out.push(await runR2Sdk());
  else throw new Error(`unknown op: ${c.op}`);
}
process.stdout.write(JSON.stringify(out, (_k, v) => (typeof v === "bigint" ? Number(v) : v)));

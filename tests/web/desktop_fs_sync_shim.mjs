// tests/web/desktop_fs_sync_shim.mjs -- Thin Node V8 Wasm32/OPFS/IDB/DOM/Playwright runner for tests/web/desktop_fs_sync_e2e.aln.
import fs from "node:fs";
import path from "node:path";
import http from "node:http";
import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { WasmDesktopKernel, DesktopHostShim, mountRecoveryControls } from "../../examples/alien_os/desktop/web/desktop_host.mjs";
import { DesktopFsBridge, selectPinnedDesktopBackend } from "../../examples/alien_os/desktop/web/desktop_fs_bridge.mjs";
import { AlienFsSyncBridge, mapWasmSentinel } from "../../examples/alien_os/desktop/web/desktop_fs_sync_bridge.mjs";
import { mountFsLabPanel } from "../../examples/alien_os/desktop/web/desktop_fs_lab_ui.mjs";
import { OpfsPersistBackend, IdbPersistBackend, MemoryPersistBackend, crc32c } from "../../examples/alien_os/web_fs_persist.mjs";

const [, , wasmPath = "", syncWasmPath = "", syncCid = "", dumpDir = ""] = process.argv;
const dumpRaw = (name, buf) => { if (dumpDir && buf) fs.writeFileSync(path.join(dumpDir, name), buf); };
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const WASM_BYTES = wasmPath ? new Uint8Array(fs.readFileSync(wasmPath)) : new Uint8Array(0);
const TRUSTED = Object.freeze({ testTrustedGesture: true });
const mkBridge = (k, be, extra = {}) => new DesktopFsBridge(k, { backend: be, requireWebLock: false, gestureCheck: (ev) => ev === TRUSTED, ...extra });
const kNow = (k) => { const s = k.execHostCtrl({ op: "host_status" }); return Math.max(s && Number.isSafeInteger(s.now_ms) ? s.now_ms : 0, k._lastNowMs); };
const nowAfter = (k, d = 10) => kNow(k) + d;
const tryA = async (fn) => { try { return { ok: true, v: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e) }; } };
const tryS = (fn) => { try { return { ok: true, v: fn() }; } catch (e) { return { ok: false, err: String(e?.message || e) }; } };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const toAb = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);

function makeMockOpfs() {
  const files = new Map(), durable = new Map(), locks = new Set();
  let flushFail = null;
  const rootDir = {
    async getFileHandle(name, { create = false } = {}) {
      if (!files.has(name)) {
        if (!create) { const e = new Error(`ENOENT: ${name}`); e.name = "NotFoundError"; throw e; }
        files.set(name, new Uint8Array(0));
      }
      return {
        async createSyncAccessHandle() {
          if (locks.has(name)) { const e = new Error(`ERR_BUSY: ${name}`); e.name = "NoModificationAllowedError"; throw e; }
          locks.add(name); let closed = false;
          return {
            async getSize() { return files.get(name).byteLength; },
            async read(buf, { at = 0 } = {}) { const c = files.get(name), t = Math.min(buf.byteLength, Math.max(0, c.byteLength - at)); buf.set(c.subarray(at, at + t), 0); return t; },
            async truncate(n) { const c = files.get(name), nx = new Uint8Array(n); nx.set(c.subarray(0, Math.min(n, c.byteLength))); files.set(name, nx); },
            async write(buf, { at = 0 } = {}) { const c = files.get(name), nx = new Uint8Array(Math.max(c.byteLength, at + buf.byteLength)); nx.set(c); nx.set(buf, at); files.set(name, nx); return buf.byteLength; },
            async flush() { if (flushFail && flushFail(name)) { flushFail = null; throw new Error(`ERR_IO: injected flush failure on ${name}`); } durable.set(name, files.get(name).slice()); },
            async close() { if (!closed) { closed = true; locks.delete(name); } },
          };
        },
      };
    },
    async removeEntry(name) { files.delete(name); durable.delete(name); },
  };
  return { files, durable, locks, crash: () => { files.clear(); for (const [n, b] of durable) files.set(n, b.slice()); locks.clear(); },
    setFile: (n, b) => { files.set(n, b); durable.set(n, b.slice()); }, failFlush: (p) => { flushFail = p; },
    storage: { async getDirectory() { return rootDir; }, async persist() { return true; } } };
}

function makeMockIdb(opts = {}) {
  const stores = new Map();
  return {
    stores,
    indexedDB: {
      open(dbName) {
        const req = { result: null, error: null, onupgradeneeded: null, onsuccess: null, onerror: null, onblocked: null };
        queueMicrotask(() => {
          if (!stores.has(dbName)) stores.set(dbName, new Map());
          const dbMap = stores.get(dbName);
          const db = {
            objectStoreNames: { contains: (n) => dbMap.has(n) },
            createObjectStore: (n) => { if (!dbMap.has(n)) dbMap.set(n, new Map()); },
            transaction: ([sn], mode) => {
              const tx = { oncomplete: null, onerror: null, onabort: null, error: null, _aborted: false };
              const map = dbMap.get(sn) || new Map(), pend = [];
              tx.abort = () => { tx._aborted = true; queueMicrotask(() => tx.onabort && tx.onabort()); };
              tx.objectStore = () => ({
                get(k) { const r = { result: map.get(k), onsuccess: null, onerror: null }; queueMicrotask(() => { if (tx._aborted) return; r.onsuccess?.(); if (mode === "readonly") queueMicrotask(() => !tx._aborted && tx.oncomplete?.()); }); return r; },
                put(v, k) { const r = { onsuccess: null, onerror: null }; if (opts.abortPut) { tx.error = new Error("ERR_IO: IDB tx abort"); tx.abort(); return r; } pend.push(() => map.set(k, v)); queueMicrotask(() => { if (tx._aborted) return; for (const f of pend.splice(0)) f(); r.onsuccess?.(); tx.oncomplete?.(); }); return r; },
                delete(k) { queueMicrotask(() => { if (!tx._aborted) { map.delete(k); tx.oncomplete?.(); } }); },
              });
              return tx;
            },
            close() {},
          };
          req.result = db; req.onupgradeneeded?.(); req.onsuccess?.();
        });
        return req;
      },
    },
  };
}

let bootLog = [];
let unlockLog = [];
async function bootLive(nowMs = 1000) {
  const k = await WasmDesktopKernel.fromBytes(WASM_BYTES);
  const shim = new DesktopHostShim(k, { framedRo: false, fsMode: "live" });
  shim._nextHostNowMs = (minMs) => (shim._lastHostNowMs = Math.max(Number.isSafeInteger(minMs) ? minMs : 0, Math.max(shim._lastHostNowMs, kNow(k)) + 1));
  const boot = shim.bootDesktop(512, 300, nowMs);
  bootLog.push({ ok: boot?.ok, fs_mode: boot?.fs_mode, mount_phase: boot?.mount_phase });
  k.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 1 });
  k.bindAppPort("inspector", { ep: "sec-inspector", inc: 1, dom: "sec-inspector", gen: 1 });
  return { k, shim, boot };
}
const unlockLive = (s, ms = 1200) => {
  const ls = s.unlockWithFixture("alien-demo-unlock", ms).lock_state;
  unlockLog.push(ls);
  return ls;
};
const findBtns = (r, p, o = []) => { if (r.tagName === "BUTTON" && p(r)) o.push(r); for (const c of (r.children || [])) findBtns(c, p, o); return o; };
const makeMiniDom = () => {
  const mk = (tag) => ({
    tagName: tag.toUpperCase(), className: "", textContent: "", value: "", placeholder: "", type: "", disabled: false, hidden: false,
    dataset: {}, children: [], _ls: new Map(), ownerDocument: null,
    setAttribute(k, v) { this[k] = v; }, appendChild(c) { this.children.push(c); return c; },
    append(...cs) { for (const c of cs) this.children.push(c); }, replaceChildren(...cs) { this.children = [...cs]; },
    addEventListener(e, f) { if (!this._ls.has(e)) this._ls.set(e, []); this._ls.get(e).push(f); },
    dispatch(e, o = {}) { for (const f of (this._ls.get(e) || [])) f(o); },
  });
  const doc = { _ls: new Map(), createElement(t) { const n = mk(t); n.ownerDocument = doc; return n; },
    addEventListener(e, f) { if (!this._ls.has(e)) this._ls.set(e, []); this._ls.get(e).push(f); },
    dispatch(e, o = {}) { for (const f of (this._ls.get(e) || [])) f(o); } };
  return doc;
};
const makeRecDom = () => {
  const mk = (tag) => {
    const ls = new Map();
    return { tag, id: "", className: "", type: "", textContent: "", hidden: false, disabled: false, dataset: {}, children: [], href: "", download: "", clicked: 0,
      appendChild(c) { this.children.push(c); return c; }, addEventListener(t, f) { ls.set(t, f); }, click() { this.clicked++; },
      clickUntrusted() { ls.get("click")?.({ type: "click", isTrusted: false, target: this }); },
      clickTrusted() { ls.get("click")?.({ type: "click", isTrusted: true, target: this }); } };
  };
  return { createElement: mk, root: mk("div") };
};

const PROBE_MJS = `import { IdbPersistBackend } from '/examples/alien_os/web_fs_persist.mjs';
import { DesktopFsBridge } from '/examples/alien_os/desktop/web/desktop_fs_bridge.mjs';
const U = '0123456789abcdef0123456789abcdef';
const idb = () => new IdbPersistBackend({ dbName: 'aos-probe', storeName: 's', key: 'k', desktopMeta: true });
window.__idbWrite = async () => { const be = idb();
  const r0 = await be.save(new Uint8Array(64).fill(0x11), 1, { expectedWriteGen: 0, storeUuid: U, clearIntent: true });
  const r = await be.beginWriteIntent({ expectedWriteGen: r0.writeGen, storeUuid: U, bootId: 1 });
  let cas = ''; try { await be.save(new Uint8Array(64).fill(0x99), 2, { expectedWriteGen: 0, storeUuid: U, clearIntent: true }); } catch (e) { cas = String(e.message).slice(0, 7); }
  const afterAbort = await be.loadCandidates();
  const r2 = await be.save(new Uint8Array(64).fill(0x22), 2, { expectedWriteGen: r.writeGen, storeUuid: U, quarantined: false, clearIntent: false });
  return { wg: r2.writeGen, cas, intentWg: r.writeGen, afterAbortWg: afterAbort.meta?.writeGen, afterAbortByte: afterAbort.candidates?.[0]?.bytes?.[0] }; };
window.__idbRead = async () => { const lc = await idb().loadCandidates(); return { status: lc.status, wg: lc.meta?.writeGen, intent: lc.meta?.intentActive, firstByte: lc.candidates?.[0]?.bytes?.[0] }; };
window.__holdLock = () => new Promise((res) => navigator.locks.request('alien-os-desktop-fs-writer', { ifAvailable: true }, (l) => { res(Boolean(l)); return new Promise(() => {}); }));
window.__bridgeBusy = async () => { try { await new DesktopFsBridge({ execHostCtrl: () => ({ ok: false }) }, { backend: idb() }).restoreOrSeedPersist(1000); return 'resolved'; } catch (e) { return String(e.message); } };
window.__opfsWorker = () => new Promise((res) => { const w = new Worker('/fsprobe_worker.mjs', { type: 'module' }); w.onmessage = (ev) => { res(ev.data); w.terminate(); }; w.onerror = (e) => res({ error: String(e.message) }); });`;
const PROBE_WORKER = `import { OpfsPersistBackend } from '/examples/alien_os/web_fs_persist.mjs';
const U = '0123456789abcdef0123456789abcdef';
(async () => { const out = {}; try {
  const root = await navigator.storage.getDirectory();
  for (const n of ['w.img.a', 'w.img.b', 'w.img.meta.a', 'w.img.meta.b']) { try { await root.removeEntry(n); } catch (_) {} }
  const a = new OpfsPersistBackend('w.img', { desktopMeta: true });
  let r = await a.save(new Uint8Array(4096).fill(1), 1, { expectedWriteGen: 0, storeUuid: U, clearIntent: true });
  r = await a.save(new Uint8Array(4096).fill(2), 2, { expectedWriteGen: r.writeGen, storeUuid: U, clearIntent: true });
  const b = new OpfsPersistBackend('w.img', { desktopMeta: true });
  try { await b.loadCandidates(); out.busy = 'none'; } catch (e) { out.busy = String(e.message).slice(0, 8); }
  const lc0 = await a.loadCandidates(); out.cands = lc0.candidates.length; out.active = a.getState().activeSlot;
  await a.markQuarantined({ expectedWriteGen: r.writeGen, storeUuid: U, bootId: 2 }); await a.close();
  const fh = await root.getFileHandle('w.img.' + out.active); const h = await fh.createSyncAccessHandle();
  const buf = new Uint8Array(1); h.read(buf, { at: 40 }); buf[0] ^= 255; h.write(buf, { at: 40 }); h.flush(); h.close();
  const c = new OpfsPersistBackend('w.img', { desktopMeta: true }); const lc = await c.loadCandidates(); await c.close();
  Object.assign(out, { status: lc.status, left: lc.candidates.length, firstByte: lc.candidates[0]?.bytes[0], quarantined: lc.meta?.quarantined });
} catch (e) { out.error = String(e && e.message); } postMessage(out); })();`;

const ops = {
  async e2() {
    const mock = makeMockOpfs();
    const { k: k1, shim: s1, boot } = await bootLive(1000);
    const earlyU = k1.execHostCtrl({ op: "host_unlock", passphrase: "alien-demo-unlock", now_ms: 1050 });
    const earlyO = k1.execHostCtrl({ op: "host_register_oneshot", dom: 6, gen: 1, slot: 77, space_id: 1, obj_id: 7, sink: 16 }).code;
    const br1 = mkBridge(k1, new OpfsPersistBackend("desktop.img", mock.storage, { desktopMeta: true }));
    const st1 = await br1.restoreOrSeedPersist(1100);
    const ul1 = unlockLive(s1, 1200);
    let rq = 1;
    const q0 = k1.execAppFs("files", rq++, "afs_query", { space_id: 1, tag: "fav" }, { nowMs: 1210 }).body;
    const beachId = q0.rows[0].obj_id;
    const unauth = k1.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 99, body: JSON.stringify({ op: "afs_query", args: { space_id: 1 } }) }).code;
    const inspOk = k1.execAppFs("inspector", 1, "afs_inspect_caps", { cap_offset: 0, cap_limit: 64 }, { nowMs: 1215 }).body;
    const inspDeny = k1.execAppFs("inspector", 2, "afs_read", { space_id: 1, obj_id: beachId }, { nowMs: 1216 }).body;
    const rd0 = k1.execAppFs("files", rq++, "afs_read", { space_id: 1, obj_id: beachId, offset: 0, max_bytes: 9 }, { nowMs: 1220 }).body;
    const sp3 = await br1.runMutatingOp(() => k1.execHostCtrl({ op: "host_fs_app_state_put", label: "layout.json", payload_hex: Buffer.from('{"grid":2}').toString("hex"), now_ms: 1230 }));
    const snap = await br1.runMutatingOp(() => k1.execAppFs("files", rq++, "afs_snapshot", { space_id: 1, name: "snap-v1" }, { nowMs: 1240 }).body);
    const put = await br1.runMutatingOp(() => k1.execAppFs("files", rq++, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "alps.png", tags: ["photo", "winter"], payload_hex: Buffer.from("AOSPHOTO1:alps_payload").toString("hex") }, { nowMs: 1250 }).body);
    const ren = await br1.runMutatingOp(() => k1.execAppFs("files", rq++, "afs_rename", { space_id: 1, obj_id: put.obj_id, new_label: "alps_renamed.png" }, { nowMs: 1260 }).body);
    const rb = await br1.runMutatingOp(() => k1.execAppFs("files", rq++, "afs_rollback", { space_id: 1, snap_id: snap.snap_id }, { nowMs: 1270 }).body);
    const putF = await br1.runMutatingOp(() => k1.execAppFs("files", rq++, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "persisted_ok.png", tags: ["photo", "keep"], payload_hex: Buffer.from("AOSPHOTO1:persisted_bytes").toString("hex") }, { nowMs: 1280 }).body);
    const badNow = k1.execHostCtrl({ op: "host_fs_compact", now_ms: 900 }).code;
    await br1.close();
    const { k: k2, shim: s2 } = await bootLive(2000);
    const br2 = mkBridge(k2, new OpfsPersistBackend("desktop.img", mock.storage, { desktopMeta: true }));
    const st2 = await br2.restoreOrSeedPersist(2100); unlockLive(s2, 2200);
    const q2 = k2.execAppFs("files", 1, "afs_query", { space_id: 1, tag: "keep" }, { nowMs: 2210 }).body;
    const cb = k2.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_space", space_id: 1, now_ms: 2220 });
    const badRev = k2.execHostCtrl({ op: "host_fs_revoke_space", space_id: 1, confirm_token: "deadbeef", now_ms: 2221 }).code;
    const revSp = await br2.runMutatingOp(() => k2.execHostCtrl({ op: "host_fs_revoke_space", space_id: 1, confirm_token: cb.confirm_token, now_ms: 2225 }));
    const qAfter = k2.execAppFs("files", 2, "afs_query", { space_id: 1 }, { nowMs: 2230 }).body.ok;
    await br2.close();
    const { k: k3, shim: s3 } = await bootLive(3000);
    const br3 = mkBridge(k3, new OpfsPersistBackend("desktop.img", mock.storage, { desktopMeta: true }));
    const st3 = await br3.restoreOrSeedPersist(3100); unlockLive(s3, 3200);
    const insp3 = k3.execAppFs("inspector", 1, "afs_inspect_caps", { cap_offset: 0, cap_limit: 64 }, { nowMs: 3210 }).body;
    await br3.close();
    return { wasmValid: WebAssembly.validate(WASM_BYTES), boot, earlyUOk: earlyU.ok, earlyUCode: earlyU.code, earlyO, st1, ul1, q0, unauth, inspOk: inspOk.ok, inspSpaces: inspOk.spaces.length, inspDeny, rd0, rdTxt: Buffer.from(rd0.payload_hex, "hex").toString("utf8"), sp3Ok: sp3.ok, snapOk: snap.ok, putOk: put.ok, putObjId: put.obj_id, renOk: ren.ok, renObjId: ren.obj_id, rbOk: rb.ok, putFOk: putF.ok, badNow, st2, q2, cbOk: cb.ok, badRev, revSp, qAfter, st3, sp0: insp3.spaces[0] };
  },
  async e3() {
    const mock = makeMockOpfs();
    const be1 = new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true });
    const { k: k1, shim: s1 } = await bootLive(1000);
    const br1 = mkBridge(k1, be1); await br1.restoreOrSeedPersist(1100); unlockLive(s1, 1200);
    await br1.runMutatingOp(() => k1.execAppFs("files", 1, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "v1_safe.png", tags: ["v1"], payload_hex: "5631" }, { nowMs: 1210 }).body);
    await br1.runMutatingOp(() => k1.execAppFs("files", 2, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "v2_torn.png", tags: ["v2"], payload_hex: "5632" }, { nowMs: 1220 }).body);
    const act = be1.getState().activeSlot; await br1.close();
    const fl = mock.files.get(`crash.img.${act}`).slice(); fl[64] ^= 0xff; mock.setFile(`crash.img.${act}`, fl);
    const { k: k2, shim: s2 } = await bootLive(2000);
    const br2 = mkBridge(k2, new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true }));
    const st2 = await br2.restoreOrSeedPersist(2100); unlockLive(s2, 2200);
    const qv1 = k2.execAppFs("files", 1, "afs_query", { space_id: 1, tag: "v1" }, { nowMs: 2210 }).body.total_matched;
    const qv2 = k2.execAppFs("files", 2, "afs_query", { space_id: 1, tag: "v2" }, { nowMs: 2215 }).body.total_matched;
    const crInt = await tryA(() => br2.runMutatingOp(() => {}, { crashAfterIntent: true })); await br2.close();
    const { k: k3, shim: s3 } = await bootLive(3000);
    const br3 = mkBridge(k3, new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true }));
    const st3 = await br3.restoreOrSeedPersist(3100); const r3 = br3.recoveryReason; unlockLive(s3, 3200);
    const roPut = k3.execAppFs("files", 1, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "b.png", tags: [], payload_hex: "00" }, { nowMs: 3210 }).body.code;
    const cfNo = await tryA(() => br3.confirmIntentRecovery()), cfFg = await tryA(() => br3.confirmIntentRecovery({ isTrusted: true }));
    const cfOk = (await br3.confirmIntentRecovery(TRUSTED)).ok; await br3.close();
    const beQ = new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true });
    const lcQ = await beQ.loadCandidates();
    await beQ.markQuarantined({ expectedWriteGen: lcQ.meta.writeGen, storeUuid: lcQ.meta.storeUuid, bootId: lcQ.meta.highestBootId }); await beQ.close();
    const { k: k4 } = await bootLive(4000);
    const br4 = mkBridge(k4, new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true }));
    const st4 = await br4.restoreOrSeedPersist(4100), tel4 = k4.execHostCtrl({ op: "host_fs_telemetry" }); await br4.close();
    mock.setFile("crash.img.a", new Uint8Array(128)); mock.setFile("crash.img.b", new Uint8Array(128));
    const { k: k5 } = await bootLive(5000);
    const br5 = mkBridge(k5, new OpfsPersistBackend("crash.img", mock.storage, { desktopMeta: true }));
    const dbl = await tryA(() => br5.restoreOrSeedPersist(5100)); await br5.close();
    const midb = makeMockIdb(), idb1 = new IdbPersistBackend({ dbName: "tdb", storeName: "imgs", key: "k", indexedDB: midb.indexedDB, desktopMeta: true });
    const { k: k6, shim: s6 } = await bootLive(6000);
    const br6 = mkBridge(k6, idb1); await br6.restoreOrSeedPersist(6100); unlockLive(s6, 6200);
    const idbCas = await tryA(() => idb1.save(new Uint8Array(16), 99, { expectedWriteGen: 0, storeUuid: br6.storeUuid, clearIntent: true }));
    let unc = null;
    const recFail = await tryA(() => br6.runMutatingOp(() => (unc = k6.execAppFs("files", 1, "afs_put", { space_id: 1, type_bit: 32, req_cls: 3, req_sinks: 7, label: "u.png", tags: [], payload_hex: "4142" }, { nowMs: nowAfter(k6) }).body), { failReceipt: true }));
    const uncPhase = k6.execHostCtrl({ op: "host_fs_status" }).mount_phase; await br6.close();
    return { st2Phase: st2.mount_phase, qv1, qv2, crInt, st3Phase: st3.mount_phase, r3, roPut, cfNo, cfFg, cfOk, st4, tel4, dbl, idbCas, recFail, uncOk: Boolean(unc?.ok), uncPhase };
  },
  async e3b() {
    const mock = makeMockOpfs();
    const { k: k1, shim: s1 } = await bootLive(1000);
    const br1 = mkBridge(k1, new OpfsPersistBackend("deg.img", mock.storage, { desktopMeta: true }));
    await br1.restoreOrSeedPersist(1100); unlockLive(s1, 1200);
    await br1.runMutatingOp(() => k1.execAppFs("files", 1, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "keep.md", tags: ["deg"], payload_hex: "4b" }, { nowMs: nowAfter(k1) }).body);
    const newest = br1.backend.getState().activeSlot; await br1.close();
    const raw = mock.files.get(`deg.img.${newest}`), dvr = new DataView(raw.buffer, raw.byteOffset, raw.byteLength);
    const plen = dvr.getUint32(24, true), bogusBoot = Number(dvr.getBigUint64(16, true)) + 5000;
    const fr = new Uint8Array(raw.byteLength); fr.set(raw.subarray(0, 28)); const dvf = new DataView(fr.buffer);
    dvf.setBigUint64(16, BigInt(bogusBoot), true); dvf.setUint32(28 + plen, crc32c(fr, 0, 28 + plen), true);
    mock.setFile(`deg.img.${newest}`, fr);
    const { k: k2, shim: s2 } = await bootLive(2000);
    const br2 = mkBridge(k2, new OpfsPersistBackend("deg.img", mock.storage, { desktopMeta: true }));
    const st2 = await br2.restoreOrSeedPersist(2100), r2 = br2.recoveryReason; unlockLive(s2, nowAfter(k2, 100));
    const ro2 = k2.execAppFs("files", 1, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "x.md", tags: [], payload_hex: "41" }, { nowMs: nowAfter(k2) }).body.code;
    const rep2 = (await br2.repairDegradedSlot(TRUSTED)).ok; await br2.close();
    const { k: k3, shim: s3 } = await bootLive(3000);
    const br3 = mkBridge(k3, new OpfsPersistBackend("deg.img", mock.storage, { desktopMeta: true }));
    const st3 = await br3.restoreOrSeedPersist(3100); unlockLive(s3, nowAfter(k3, 100));
    const degCnt = k3.execAppFs("files", 1, "afs_query", { space_id: 2, tag: "deg" }, { nowMs: nowAfter(k3) }).body.total_matched;
    const cb = k3.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_space", space_id: 1, now_ms: nowAfter(k3) });
    const fcCr = await tryA(() => br3.runMutatingOp(() => k3.execHostCtrl({ op: "host_fs_revoke_space", space_id: 1, confirm_token: cb.confirm_token, now_ms: nowAfter(k3) }), { crashAfterFirstFenceWrite: true }));
    await br3.close();
    const { k: k4, shim: s4 } = await bootLive(4000);
    const br4 = mkBridge(k4, new OpfsPersistBackend("deg.img", mock.storage, { desktopMeta: true }));
    const st4 = await br4.restoreOrSeedPersist(4100), r4 = br4.recoveryReason; unlockLive(s4, nowAfter(k4, 100));
    const sp0Rev = k4.execAppFs("inspector", 1, "afs_inspect_caps", { cap_offset: 0, cap_limit: 8 }, { nowMs: nowAfter(k4) }).body.spaces[0].op_revoked;
    await br4.close();
    const m2 = makeMockOpfs();
    const { k: k5, shim: s5 } = await bootLive(5000);
    const br5 = mkBridge(k5, new OpfsPersistBackend("pl.img", m2.storage, { desktopMeta: true }));
    await br5.restoreOrSeedPersist(5100); unlockLive(s5, nowAfter(k5, 100));
    const origW = br5.backend._writeMetaSlot.bind(br5.backend); let mw = 0;
    br5.backend._writeMetaSlot = async (...a) => { mw++; if (mw === 2) m2.failFlush((n) => n.startsWith("pl.img.meta.")); return origW(...a); };
    const plFail = await tryA(() => br5.runMutatingOp(() => k5.execAppFs("files", 1, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "pl.md", tags: ["pl"], payload_hex: "50" }, { nowMs: nowAfter(k5) }).body));
    await br5.close(); m2.crash();
    const lcPl = await new OpfsPersistBackend("pl.img", m2.storage, { desktopMeta: true }).loadCandidates();
    return { st2Phase: st2.mount_phase, r2, st2BootId: st2.fs_boot_id, bogusBoot, ro2, rep2, st3Phase: st3.mount_phase, st3BootId: st3.fs_boot_id, degCnt, fcCr, st4Phase: st4.mount_phase, r4, sp0Rev, plFail, plStatus: lcPl.status, plIntent: lcPl.meta?.intentActive };
  },
  async e4() {
    const mock = makeMockOpfs();
    const { k, shim } = await bootLive(1000);
    const br = mkBridge(k, new OpfsPersistBackend("fence.img", mock.storage, { desktopMeta: true }));
    await br.restoreOrSeedPersist(1100); unlockLive(shim, 1200);
    let rq = 1;
    const tickOk = k.execHostCtrl({ op: "host_tick", now_ms: 1800, wall_ms: 1800 }).ok;
    const codes = [
      k.execAppFs("files", rq++, "afs_query", { space_id: 1 }, { nowMs: 1500 }).body.code,
      k.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_slot", space_id: 1, target_slot: 1, now_ms: 1501 }).code,
      k.execHostCtrl({ op: "host_fs_status", now_ms: 1700 }).code,
      k.execHostCtrl({ op: "host_fs_export_meta", purpose: "normal", now_ms: "x" }).code,
      k.execAppFs("files", rq++, "afs_tag", { space_id: 1, obj_id: 1, tags: "photo" }, { nowMs: 1810 }).body.code,
      k.execAppFs("files", rq++, "afs_put", { space_id: 1, label: "x.png", payload_hex: 5 }, { nowMs: 1811 }).body.code,
      k.execAppFs("files", rq++, "afs_query", { space_id: 1, limit: 100 }, { nowMs: 1812 }).body.code,
      k.execAppFs("files", rq++, "afs_read", { space_id: "1", obj_id: 1 }, { nowMs: 1813 }).body.code,
      k.execAppFs("files", rq++, "afs_put", { space_id: 1, label: "y.png", payload_hex: "41" }, { nowMs: 1814 }).body.code,
      k.execAppFs("files", rq++, "afs_put", { label: "y.png", payload_hex: "41", type_bit: 32, req_cls: 3, req_sinks: 7 }, { nowMs: 1815 }).body.code,
      k.execAppFs("files", rq++, "afs_read", { space_id: 1 }, { nowMs: 1816 }).body.code,
      k.execAppFs("files", rq++, "afs_query", [1], { nowMs: 1817 }).body.code,
    ];
    const hid = k.execRawHandle({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: rq++, host_token: undefined, body: JSON.stringify({ op: "afs_query", args: { space_id: 1 } }) });
    const krPerm = k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: rq++, k_read_id: hid }).code;
    const r0 = k.execAppFs("files", rq++, "afs_query", { space_id: 1, tag: "fav" }, { nowMs: 1817 });
    k.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 2 }); const d1 = k.deliverAppFs(r0);
    k.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 1 }); const d2 = k.deliverAppFs(r0);
    const beach = k.execAppFs("files", rq++, "afs_query", { space_id: 1, tag: "fav" }, { nowMs: 1818 }).body.rows[0].obj_id;
    const dr = k.execAppFs("files", rq++, "afs_read", { space_id: 1, obj_id: beach, offset: 0, max_bytes: 4 }, { nowMs: 1819, deferRead: true });
    await br.runMutatingOp(() => k.execAppFs("files", rq++, "afs_tag", { space_id: 1, obj_id: beach, tags: ["photo"] }, { nowMs: 1820 }).body);
    const tiny = k.e.alien_wasm_alloc(4); const tinyRc = Number(k.e.os_k_read(BigInt(dr.rid), tiny, 4n)); k.e.alien_wasm_free(tiny, 4);
    const drCode = k.readHandleJson(dr.rid).code, drReplay = tryS(() => k.readHandleJson(dr.rid));
    const fw = shim.launchApp("alien-files");
    const tile = (oid, sl) => k.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: rq++, body: JSON.stringify({ op: "ui_object_tile", args: [fw.surface_handle, [8, 8, 64, 64], oid, sl] }) });
    const tj1 = tile(beach, 1).status, stJ1 = k.execHostCtrl({ op: "host_status" }), jid1 = stJ1.tile_job_ids[0];
    const tj2 = tile(beach, 1).status, stJ2 = k.execHostCtrl({ op: "host_status" }), jid2 = stJ2.tile_job_ids.find((id) => id !== jid1);
    const dec1 = k.execJson({ ep: "ui-decode", inc: 1, dom: "ui-decode", gen: 1, req_id: rq++, body: JSON.stringify({ op: "ui_decode_reply", args: [jid1, 64, 64, 16384] }) }).status;
    const dec1Dup = k.execJson({ ep: "ui-decode", inc: 1, dom: "ui-decode", gen: 1, req_id: rq++, body: JSON.stringify({ op: "ui_decode_reply", args: [jid1, 64, 64, 16384] }) }).status;
    await br.runMutatingOp(() => k.execAppFs("files", rq++, "afs_tag", { space_id: 1, obj_id: beach, tags: [] }, { nowMs: nowAfter(k) }).body);
    const stRet = k.execHostCtrl({ op: "host_status" });
    const dec2 = k.execJson({ ep: "ui-decode", inc: 1, dom: "ui-decode", gen: 1, req_id: rq++, body: JSON.stringify({ op: "ui_decode_reply", args: [jid2, 64, 64, 16384] }) }).status;
    const tBadSl = tile(beach, 77).status, tBadObj = tile(99999, 1).status;
    const nfeBad = k.execJson({ ep: "alien-pic", inc: 1, dom: "alien-pic", gen: 1, req_id: rq++, body: JSON.stringify({ op: "net_flow_export", args: [99999, beach] }) }).status;
    shim._afsReq = rq + 1; shim._liveRows = null;
    const rowsLen = shim._fileItems().length, fbBef = k.readFramebufferRgba(512, 300);
    const pre = k.execAppFs("shim:files", shim._afsReq++, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k) });
    const unr = k.execAppFs("shim:files", shim._afsReq++, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k), deferRead: true });
    const gapCode = k.execAppFs("shim:files", shim._afsReq++, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k, 5000) }).body.code;
    dumpRaw("e4_gap_pre.rgba", fbBef); dumpRaw("e4_gap_post.rgba", k.readFramebufferRgba(512, 300));
    const lockStAfterGap = k.execHostCtrl({ op: "host_status" }).lock_state;
    const { k: kD, shim: sD } = await bootLive(8000);
    const brD = mkBridge(kD, new OpfsPersistBackend("det_lock.img", makeMockOpfs().storage, { desktopMeta: true }), { lockName: "det-lock-test" });
    await brD.restoreOrSeedPersist(8100); unlockLive(sD, 8200);
    const detL = sD.launchApp("alien-files").ok; sD.recomposeViewport(512, 300);
    const fbDB = kD.readFramebufferRgba(512, 300); kD.onFence = null;
    const detGap = kD.execAppFs("shim:files", 1, "afs_query", { space_id: 1 }, { nowMs: nowAfter(kD, 5000), deferRead: true });
    const detSt = kD.execHostCtrl({ op: "host_status" });
    dumpRaw("e4_det_pre.rgba", fbDB); dumpRaw("e4_det_post.rgba", kD.readFramebufferRgba(512, 300));
    const detDeliv = kD.deliverAppFs(detGap); await brD.close();
    const droM = makeMockOpfs();
    const { k: kd1, shim: sd1 } = await bootLive(8500);
    const brD1 = mkBridge(kd1, new OpfsPersistBackend("dro_ro.img", droM.storage, { desktopMeta: true }), { lockName: "dro-ro-test" });
    await brD1.restoreOrSeedPersist(8600); unlockLive(sd1, 8700);
    const droCr = await tryA(() => brD1.runMutatingOp(() => ({ ok: true }), { crashAfterIntent: true })); await brD1.close();
    const { k: kd2, shim: sd2 } = await bootLive(8800);
    const brD2 = mkBridge(kd2, new OpfsPersistBackend("dro_ro.img", droM.storage, { desktopMeta: true }), { lockName: "dro-ro-test" });
    const droPhase = (await brD2.restoreOrSeedPersist(8900)).mount_phase; unlockLive(sd2, 9000);
    kd2.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 1 });
    const droQ = kd2.deliverAppFs(kd2.execAppFs("files", 1, "afs_query", { space_id: 1 }, { nowMs: 9010 }));
    const droMut = kd2.deliverAppFs(kd2.execAppFs("files", 2, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "n.md", tags: [], payload_hex: "41" }, { nowMs: 9020 }));
    await brD2.close();
    const preDel = k.deliverAppFs(pre), unrDel = k.deliverAppFs(unr), unrRead = tryS(() => k.readHandleJson(unr.rid));
    const shimRowsNull = shim._liveRows === null, shimLocked = shim.locked;
    const shimAfs = shim._afs("shim:files", "afs_query", { space_id: 1 });
    const postGapCode = k.execAppFs("shim:files", shim._afsReq++, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k) }).body.code;
    await shim.destroy({ pagehide: false }); shim.fsBridge = br; await shim.destroy({ pagehide: true });
    const phPhase = k.execHostCtrl({ op: "host_fs_status" }).mount_phase;
    const kf = await WasmDesktopKernel.fromBytes(WASM_BYTES), sf = new DesktopHostShim(kf, { framedRo: true, fsMode: "live" });
    const frBoot = sf.bootDesktop(512, 300, 1000).framed_ro;
    const brf = mkBridge(kf, new OpfsPersistBackend("fr.img", makeMockOpfs().storage, { desktopMeta: true }));
    const frRest = await tryA(() => brf.restoreOrSeedPersist(1100)); await brf.close();
    kf.bindAppPort("files", { ep: "alien-files", inc: 1, dom: "alien-files", gen: 1 });
    const fq = kf.execAppFs("files", 1, "afs_query", { space_id: 1 }, { nowMs: 1200 });
    return { tickOk, codes, hid, krPerm, r0Ok: r0.body.ok, d1Null: d1 === null, d2Null: d2 === null, tinyRc, drCode, drReplay, fwOk: fw.ok, tj1, jid1, res1: stJ1.tile_resident_3, tj2, jid2: Number(jid2 || 0), res2: stJ2.tile_resident_3, dec1, dec1Dup, retCnt: stRet.tile_jobs_count, retRes: stRet.tile_resident_3, dec2, tBadSl, tBadObj, nfeBad, rowsLen, preRows: pre.body.rows.length, gapCode, lockStAfterGap, detL, detLock: detSt.lock_state, detHand: detSt.pending_handoff, detDelivNull: detDeliv === null, droCr, droPhase, droQOk: droQ?.ok, droQRowsIsArr: Array.isArray(droQ?.rows), droQRowsLen: Array.isArray(droQ?.rows) ? droQ.rows.length : -1, droMutNull: droMut === null, preDelNull: preDel === null, unrDelNull: unrDel === null, unrRead, shimRowsNull, shimLocked, shimAfsNull: shimAfs === null, postGapCode, phPhase, frBoot, frRest, fqOk: fq?.body?.ok, fqDelNull: kf.deliverAppFs(fq) === null };
  },
  async e5() {
    const mock = makeMockOpfs();
    const { k: k1, shim: s1 } = await bootLive(1000);
    const br1 = mkBridge(k1, new OpfsPersistBackend("fence2.img", mock.storage, { desktopMeta: true }));
    await br1.restoreOrSeedPersist(1100); unlockLive(s1, 1200);
    const cb = k1.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_space", space_id: 1, now_ms: 1210 });
    const revOk = (await br1.runMutatingOp(() => k1.execHostCtrl({ op: "host_fs_revoke_space", space_id: 1, confirm_token: cb.confirm_token, now_ms: 1220 }))).ok;
    const newest = br1.backend.getState().activeSlot; await br1.close();
    const f = mock.files.get(`fence2.img.${newest}`).slice(); f[40] ^= 0xff; mock.setFile(`fence2.img.${newest}`, f);
    const { k: k2, shim: s2 } = await bootLive(2000);
    const br2 = mkBridge(k2, new OpfsPersistBackend("fence2.img", mock.storage, { desktopMeta: true }));
    await br2.restoreOrSeedPersist(2100); unlockLive(s2, 2200);
    const sp0Rev = k2.execAppFs("inspector", 1, "afs_inspect_caps", { cap_offset: 0, cap_limit: 8 }, { nowMs: 2210 }).body.spaces[0].op_revoked;
    const q1Fail = k2.execAppFs("files", 1, "afs_query", { space_id: 1 }, { nowMs: 2220 }).body.ok;
    const origSave = br2.backend.save.bind(br2.backend);
    br2.backend.save = async () => { throw new Error("ERR_IO: injected save failure"); };
    const injSave = await tryA(() => br2.runMutatingOp(() => k2.execAppFs("files", 2, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "n.md", tags: [], payload_hex: "41" }, { nowMs: 2230 }).body));
    br2.backend.save = origSave;
    const poisPhase = k2.execHostCtrl({ op: "host_fs_status" }).mount_phase, poisoned = Boolean(br2.poisoned);
    const poisMut = await tryA(() => br2.runMutatingOp(() => ({}))), poisDirty = await tryA(() => br2.persistIfDirty());
    await br2.close();
    const { k: k3 } = await bootLive(3000);
    const be3 = new OpfsPersistBackend("fence3.img", mock.storage, { desktopMeta: true });
    const br3 = new DesktopFsBridge(k3, { backend: be3, requireWebLock: false }); await br3.restoreOrSeedPersist(3100);
    const dg0 = await tryA(() => br3.discardQuarantinedStore()), dg1 = await tryA(() => br3.discardQuarantinedStore({ isTrusted: true })), dg2 = await tryA(() => br3.discardQuarantinedStore(new Event("click")));
    const dgHealthy = await tryA(() => mkBridge(k3, be3).discardQuarantinedStore(TRUSTED));
    const healthyPresent = mock.files.has("fence3.img.a") || mock.files.has("fence3.img.b"); await br3.close();
    const beQ = new OpfsPersistBackend("fence3.img", mock.storage, { desktopMeta: true }); const lq = await beQ.loadCandidates();
    await beQ.markQuarantined({ expectedWriteGen: lq.meta.writeGen, storeUuid: lq.meta.storeUuid, bootId: lq.meta.highestBootId }); await beQ.close();
    const { k: k4 } = await bootLive(4000);
    const br4 = mkBridge(k4, new OpfsPersistBackend("fence3.img", mock.storage, { desktopMeta: true })); await br4.restoreOrSeedPersist(4100);
    const discBeforeExp = await tryA(() => br4.discardQuarantinedStore(TRUSTED));
    const ex = await br4.exportQuarantinedStore(TRUSTED);
    const discAfterExp = (await br4.discardQuarantinedStore(TRUSTED)).ok;
    const filesGone = !mock.files.has("fence3.img.a") && !mock.files.has("fence3.img.b"); await br4.close();
    const { k: k5 } = await bootLive(5000);
    const be5 = new OpfsPersistBackend("lock.img", makeMockOpfs().storage, { desktopMeta: true });
    const lkNull = await tryA(() => new DesktopFsBridge(k5, { backend: be5, locksApi: null }).restoreOrSeedPersist(5100));
    const lkBusy = await tryA(() => new DesktopFsBridge(k5, { backend: be5, locksApi: { request: async (_n, _o, cb) => cb(null) } }).restoreOrSeedPersist(5100));
    const noRam = tryS(() => selectPinnedDesktopBackend({}));
    const m6 = makeMockOpfs(), be6 = new OpfsPersistBackend("id.img", m6.storage, { desktopMeta: true }), U = "0123456789abcdef0123456789abcdef";
    await be6.save(new Uint8Array(64), 1, { expectedWriteGen: 0, storeUuid: U, clearIntent: true });
    const emptyUuid = await tryA(() => be6.beginWriteIntent({ expectedWriteGen: 1, storeUuid: "" })); await be6.close();
    m6.setFile("id.img.meta.b", m6.files.get("id.img.meta.a").slice());
    const bad = m6.files.get("id.img.meta.b"); bad[24] ^= 1; new DataView(bad.buffer).setUint32(49, crc32c(bad, 0, 49), true);
    const be6b = new OpfsPersistBackend("id.img", m6.storage, { desktopMeta: true }); const sc1 = (await be6b.loadCandidates()).status; await be6b.close();
    const fl = m6.files.get("id.img.meta.a").slice(); fl[32] ^= 1; new DataView(fl.buffer).setUint32(49, crc32c(fl, 0, 49), true); m6.setFile("id.img.meta.b", fl);
    const be6c = new OpfsPersistBackend("id.img", m6.storage, { desktopMeta: true }); const sc2 = (await be6c.loadCandidates()).status; await be6c.close();
    m6.setFile("id.img.meta.a", new Uint8Array(53)); m6.setFile("id.img.meta.b", new Uint8Array(53));
    const be6d = new OpfsPersistBackend("id.img", m6.storage, { desktopMeta: true }); const scZero = await tryA(() => be6d.beginWriteIntent({ expectedWriteGen: 0, storeUuid: U })); await be6d.close();
    const root6 = await m6.storage.getDirectory(), origRm = root6.removeEntry;
    root6.removeEntry = async (n) => { if (n.endsWith(".b")) { const e = new Error("denied"); e.name = "NoModificationAllowedError"; throw e; } return origRm(n); };
    const partDel = await tryA(() => be6.deleteStore()); root6.removeEntry = origRm;
    const legSave = await tryA(() => new OpfsPersistBackend("legacy.img", makeMockOpfs().storage).save(new Uint8Array(16777217), 1));
    const m7 = makeMockOpfs(); m7.setFile("big.img.a", new Uint8Array(16777280));
    const legLoad = await tryA(() => new OpfsPersistBackend("big.img", m7.storage).load());
    const idbAb = await tryA(() => new IdbPersistBackend({ dbName: "ab", storeName: "s", key: "k", indexedDB: makeMockIdb({ abortPut: true }).indexedDB, desktopMeta: true }).save(new Uint8Array(8), 1, { expectedWriteGen: 0, storeUuid: U, clearIntent: true }));
    const mIdb2 = makeMockIdb(), idb2 = new IdbPersistBackend({ dbName: "iv", storeName: "s", key: "k", indexedDB: mIdb2.indexedDB, desktopMeta: true });
    await idb2.save(new Uint8Array(8), 1, { expectedWriteGen: 0, storeUuid: U, clearIntent: true });
    mIdb2.stores.get("iv").get("s").get("k").writeGen = "x";
    const idbBadWg = await tryA(() => idb2.beginWriteIntent({ expectedWriteGen: 0, storeUuid: U }));
    const antiRb = [];
    for (const code of ["ERR_STATE", "ERR_LIMIT", "ERR_ARG", "ERR_IO"]) {
      let n = 0;
      const fk = { execHostCtrl(c) { if (c.op === "host_fs_status") return { ok: true, mount_phase: "awaiting_restore", fence_seq: 0 }; if (c.op === "host_fs_mount") { n++; return { ok: false, code }; } return { ok: true }; } };
      const fbe = { async loadCandidates() { return { status: "ok", candidates: [{ slot: "b", gen: 2, bootId: 5, bytes: new Uint8Array(64).fill(2), storeUuid: "c".repeat(32) }, { slot: "a", gen: 1, bootId: 4, bytes: new Uint8Array(64).fill(1), storeUuid: "c".repeat(32) }], meta: { storeUuid: "c".repeat(32), writeGen: 2, highestBootId: 5, intentActive: false, quarantined: false } }; } };
      const brx = new DesktopFsBridge(fk, { backend: fbe, locksApi: null, requireWebLock: false });
      const res = await tryA(() => brx.restoreOrSeedPersist(1000)); await brx.close();
      antiRb.push({ code, res, calls: n });
    }
    return { revOk, sp0Rev, q1Fail, injSave, poisPhase, poisoned, poisMut, poisDirty, dg0, dg1, dg2, dgHealthy, healthyPresent, discBeforeExp, exLen: ex.rawExport.byteLength, exCandLens: ex.candidates.map((c) => c.bytes.byteLength), discAfterExp, filesGone, lkNull, lkBusy, noRam, emptyUuid, sc1, sc2, scZero, partDel, legSave, legLoad, idbAb, idbBadWg, antiRb };
  },
  async e5b() {
    const mock = makeMockOpfs();
    const { k, shim } = await bootLive(1000);
    const br = mkBridge(k, new OpfsPersistBackend("ph.img", mock.storage, { desktopMeta: true }));
    await br.restoreOrSeedPersist(1100); unlockLive(shim, 1200);
    const origSave = br.backend.save.bind(br.backend); let rel, ent;
    const gate = new Promise((r) => { rel = r; }), inS = new Promise((r) => { ent = r; });
    br.backend.save = async (...a) => { ent(); await gate; return origSave(...a); };
    const mutP = br.runMutatingOp(() => k.execAppFs("files", 1, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "ph.md", tags: [], payload_hex: "41" }, { nowMs: nowAfter(k) }).body);
    await inS; const clP = br.close({ fromPagehide: true }); rel();
    const phMut = await tryA(() => mutP); await clP;
    const phIntent = (await new OpfsPersistBackend("ph.img", mock.storage, { desktopMeta: true }).loadCandidates()).meta.intentActive;
    const { k: k2, shim: s2 } = await bootLive(2000);
    await s2.restoreFsPersistence(2100, { backend: new OpfsPersistBackend("prod.img", makeMockOpfs().storage, { desktopMeta: true }), requireWebLock: false });
    unlockLive(s2, nowAfter(k2, 100));
    const noteOk = Boolean((await s2.saveLiveNote("hello from AlienFiles"))?.ok), noteDirty = k2.execHostCtrl({ op: "host_fs_status" }).dirty;
    const arm = (await s2.revokeLiveSpaceConfirmed(1)).armed, qArmed = k2.execAppFs("files", 9, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k2) }).body.ok;
    const rv = await s2.revokeLiveSpaceConfirmed(1), qRv = k2.execAppFs("files", 10, "afs_query", { space_id: 1 }, { nowMs: nowAfter(k2) }).body.ok;
    const fw2 = s2.launchApp("alien-files");
    const tileRv = k2.execJson({ ep: "alien-files", inc: 1, dom: "alien-files", gen: 1, req_id: 90, body: JSON.stringify({ op: "ui_object_tile", args: [fw2.surface_handle, [8, 8, 64, 64], 1, 1] }) }).status;
    await s2.destroy();
    const liveM = makeMockOpfs();
    const { k: kn1, shim: sn1 } = await bootLive(3000);
    await sn1.restoreFsPersistence(3100, { backend: new OpfsPersistBackend("newlive.img", liveM.storage, { desktopMeta: true }), requireWebLock: false });
    unlockLive(sn1, nowAfter(kn1, 100)); const fwN = sn1.launchApp("alien-files").ok, wg0 = sn1.fsBridge.writeGen;
    sn1.filesInputActive = true; sn1.filesNewName = "kbd_live.txt";
    const kbdH = sn1.handleRoutedKey({ kind: "KEY-DOWN", key: "Enter", ime: "ordinary" }, { status: "OK", result: { routed: true, focused_dom: 3 } });
    const kbdOk = (await sn1._lastFilesCreate).ok, wg1 = sn1.fsBridge.writeGen, kbdNames = sn1._fileItems().map((i) => i.name);
    const fWin = sn1.getWindows().windows.find((w) => w.dom === 3);
    sn1.filesInputActive = true; sn1.filesNewName = "ptr_live.txt";
    sn1.handleCanvasPointer({ kind: "PTR-DOWN", x: fWin.x + fWin.w - 30, y: fWin.y + 20, pointerId: 1, button: 0 });
    const ptrOk = (await sn1._lastFilesCreate).ok, wg2 = sn1.fsBridge.writeGen, ptrNames = sn1._fileItems().map((i) => i.name);
    await sn1.destroy();
    const { k: kn2, shim: sn2 } = await bootLive(4000);
    await sn2.restoreFsPersistence(4100, { backend: new OpfsPersistBackend("newlive.img", liveM.storage, { desktopMeta: true }), requireWebLock: false });
    unlockLive(sn2, nowAfter(kn2, 100));
    const wgRel = sn2.fsBridge.writeGen, relNames = sn2._fileItems().map((i) => i.name); await sn2.destroy();
    const fM = makeMockOpfs();
    const { k: kf1, shim: sf1 } = await bootLive(5000);
    const brF = mkBridge(kf1, new OpfsPersistBackend("fw_close.img", fM.storage, { desktopMeta: true }));
    await brF.restoreOrSeedPersist(5100); unlockLive(sf1, 5200);
    const cbF = kf1.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_space", space_id: 1, now_ms: 5210 });
    const oSF = brF.backend.save.bind(brF.backend); let fSaves = 0, relF, hitF;
    const gF = new Promise((r) => { relF = r; }), inF = new Promise((r) => { hitF = r; });
    brF.backend.save = async (...a) => { fSaves++; if (fSaves === 1) { hitF(); await gF; } return oSF(...a); };
    const fMutP = brF.runMutatingOp(() => kf1.execHostCtrl({ op: "host_fs_revoke_space", space_id: 1, confirm_token: cbF.confirm_token, now_ms: 5220 }));
    await inF; const clF = brF.close({ fromPagehide: true }); relF();
    const fMut = await tryA(() => fMutP); await clF;
    const { k: kr1 } = await bootLive(6000), beR = new OpfsPersistBackend("fw_close.img", fM.storage, { desktopMeta: true }), brR = mkBridge(kr1, beR);
    const oLd = beR.loadCandidates.bind(beR); let relR, hitR;
    const gR = new Promise((r) => { relR = r; }), inR = new Promise((r) => { hitR = r; });
    beR.loadCandidates = async () => { hitR(); await gR; return oLd(); };
    const restP = brR.restoreOrSeedPersist(6100); await inR; const clR = brR.close(); relR();
    const restCl = await tryA(() => restP); await clR;
    const restPhase = kr1.execHostCtrl({ op: "host_fs_status" }).mount_phase;
    const puBe = new MemoryPersistBackend({ desktopMeta: true });
    const { k: kpu, shim: spu } = await bootLive(6500); const brPu = mkBridge(kpu, puBe);
    await brPu.restoreOrSeedPersist(6600); unlockLive(spu, 6700);
    const puInOp = await tryA(() => brPu.runMutatingOp(() => { kpu.execHostCtrl({ op: "host_fs_mark_persist_uncertain", reason: "inj" }); return { ok: true }; }));
    const puPh = kpu.execHostCtrl({ op: "host_fs_status" }).mount_phase, puInt = (await puBe.loadCandidates()).meta.intentActive; await brPu.close();
    const puBe2 = new MemoryPersistBackend({ desktopMeta: true });
    const { k: kpu2, shim: spu2 } = await bootLive(6800); const brPu2 = mkBridge(kpu2, puBe2);
    await brPu2.restoreOrSeedPersist(6900); unlockLive(spu2, 6950);
    let hitC, relC; const inC = new Promise((r) => { hitC = r; }), gC = new Promise((r) => { relC = r; });
    const oClr = puBe2.clearWriteIntent.bind(puBe2); puBe2.clearWriteIntent = async (o) => { hitC(); await gC; return oClr(o); };
    const mutP2 = brPu2.runMutatingOp(() => ({ ok: true })); await inC; const clP2 = brPu2.close({ fromPagehide: true }); relC();
    const clrRace = await tryA(() => mutP2); await clP2;
    const clrPh = kpu2.execHostCtrl({ op: "host_status" }).fs_mount_phase, clrInt = (await puBe2.loadCandidates()).meta.intentActive;
    const opM = makeMockOpfs(), opBe = new OpfsPersistBackend("opfs-h2.img", opM.storage, { desktopMeta: true });
    const { k: koP, shim: soP } = await bootLive(6960); const brOp = mkBridge(koP, opBe, { lockName: "opfs-h2-lock" });
    await brOp.restoreOrSeedPersist(6970); unlockLive(soP, 6980);
    let hitO, relO, pauseO = false, destW = 0; const inO = new Promise((r) => { hitO = r; }), gO = new Promise((r) => { relO = r; });
    const oOS = opBe._openSyncHandle.bind(opBe);
    opBe._openSyncHandle = async (n, cr) => { if (pauseO && cr === true && n.includes(".meta.")) { pauseO = false; hitO(); await gO; const op = await oOS(n, cr); const ow = op.handle.write.bind(op.handle); op.handle.write = async (...a) => { destW++; return ow(...a); }; return op; } return oOS(n, cr); };
    const oOC = opBe.clearWriteIntent.bind(opBe); opBe.clearWriteIntent = async (o) => { pauseO = true; return oOC(o); };
    const opMutP = brOp.runMutatingOp(() => ({ ok: true })); await inO; const opCl = brOp.close({ fromPagehide: true }); relO();
    const opRace = await tryA(() => opMutP); await opCl;
    const opInt = (await opBe.loadCandidates()).meta.intentActive;
    const memBe = new MemoryPersistBackend({ desktopMeta: true });
    const { k: km1, shim: sm1 } = await bootLive(7000); const brM1 = mkBridge(km1, memBe);
    await brM1.restoreOrSeedPersist(7100);
    const lockRecompOk = km1.execHostCtrl({ op: "host_recompose", w: 512, h: 300 }).ok, fbLockN = km1.readFramebufferRgba(512, 300);
    unlockLive(sm1, 7120); const launchFilesOk = sm1.launchApp("alien-files").ok; sm1.recomposeViewport(512, 300); const fbUnl = km1.readFramebufferRgba(512, 300);
    const puSameOk = km1.execHostCtrl({ op: "host_fs_mark_persist_uncertain", reason: "same_kernel_h1" }).ok;
    const puSamePhase = km1.execHostCtrl({ op: "host_fs_status" }).mount_phase;
    await memBe.markQuarantined({ expectedWriteGen: brM1.writeGen, storeUuid: brM1.storeUuid, bootId: 1 });
    const qpSameOk = km1.execHostCtrl({ op: "host_fs_mark_quarantined_persisted", store_uuid_hex: brM1.storeUuid }).ok;
    const qpSamePhase = km1.execHostCtrl({ op: "host_fs_status" }).mount_phase;
    const qRec1 = km1.execHostCtrl({ op: "host_recompose", w: 512, h: 300 }), fbQ1 = km1.readFramebufferRgba(512, 300);
    dumpRaw("e5b_lock.rgba", fbLockN); dumpRaw("e5b_unl.rgba", fbUnl); dumpRaw("e5b_q1.rgba", fbQ1);
    await brM1.close();
    const { k: km2, shim: sm2 } = await bootLive(7200);
    const brM2 = new DesktopFsBridge(km2, { backend: memBe, requireWebLock: false,
      gestureCheck: (ev, act) => ev?.isTrusted === true && ev?.type === "click" &&
        (ev.target?.dataset?.alienConfirm === act || ev.target?.dataset?.alienConfirm === { export_quarantined_store: "export-quarantine", discard_quarantined_store: "discard-quarantine" }[act]) });
    await brM2.restoreOrSeedPersist(7300);
    const qUnl = sm2.unlockWithFixture("alien-demo-unlock", 7310)?.ok;
    const km2Phase = km2.execHostCtrl({ op: "host_fs_status" }).mount_phase;
    const qRec2 = km2.execHostCtrl({ op: "host_recompose", w: 512, h: 300 }), fbQ2 = km2.readFramebufferRgba(512, 300);
    dumpRaw("e5b_q2.rgba", fbQ2);
    const iqBe = new MemoryPersistBackend({ desktopMeta: true });
    const memRecBytesLen = memBe._record.bytes.byteLength;
    iqBe._record = { bytes: memBe._record.bytes.slice(), bootId: 1, storeUuid: memBe._record.storeUuid, writeGen: 2, intentActive: true, quarantined: false };
    const { k: kmIQ } = await bootLive(7350), oEIQ = kmIQ.execHostCtrl.bind(kmIQ);
    kmIQ.execHostCtrl = (c, m) => oEIQ(c?.op === "host_fs_load_begin" ? { ...c, force_ro_quarantine: true } : c, m);
    const brIQ = mkBridge(kmIQ, iqBe, { lockName: "intent-quar-test" });
    const stIQ = await brIQ.restoreOrSeedPersist(7360), iqReason = brIQ.recoveryReason;
    const expIQRes = await brIQ.exportQuarantinedStore(TRUSTED), expIQ = expIQRes.ok, expIQRawLen = expIQRes.rawExport?.byteLength || 0;
    const discIQ = (await brIQ.discardQuarantinedStore(TRUSTED)).ok, iqGone = iqBe._record === null;
    await brIQ.close();
    const dND = makeRecDom(), evND = [];
    const uiND = mountRecoveryControls(dND, dND.root, brM2, (a, r, e) => evND.push({ a, ok: Boolean(r?.ok), err: e?.message || "" }), { urlApi: { createObjectURL: () => "blob:1", revokeObjectURL: () => {} } });
    uiND.buttons["export-quarantine"].clickTrusted(); await sleep(20);
    const ndHid1 = uiND.buttons["discard-quarantine"].hidden, ndDis1 = uiND.buttons["discard-quarantine"].disabled, ndConfHid1 = uiND.buttons["confirm-export-saved"].hidden;
    uiND.buttons["confirm-export-saved"].clickUntrusted(); const ndHidUntr = uiND.buttons["discard-quarantine"].hidden;
    uiND.buttons["confirm-export-saved"].clickTrusted();
    const ndHidTr = uiND.buttons["discard-quarantine"].hidden, ndDisTr = uiND.buttons["discard-quarantine"].disabled, ndConfHidAfter = uiND.buttons["confirm-export-saved"].hidden;
    const dNS = makeRecDom(), evNS = [];
    const uiNS = mountRecoveryControls(dNS, dNS.root, brM2, (a, r, e) => evNS.push({ a, ok: Boolean(r?.ok), err: e?.message || "" }), { urlApi: null });
    uiNS.buttons["export-quarantine"].clickTrusted(); await sleep(20);
    const dAF = makeRecDom(), evAF = []; let resAF;
    const uiAF = mountRecoveryControls(dAF, dAF.root, brM2, (a, r, e) => evAF.push({ a, ok: Boolean(r?.ok), err: e?.message || "" }), { urlApi: null, onExport: () => new Promise((r) => { resAF = r; }) });
    uiAF.buttons["export-quarantine"].clickTrusted(); await sleep(20);
    const afPendHid = uiAF.buttons["discard-quarantine"].hidden, afPendDis = uiAF.buttons["discard-quarantine"].disabled; resAF(false); await sleep(20);
    const afFalseHid = uiAF.buttons["discard-quarantine"].hidden, afFalseDis = uiAF.buttons["discard-quarantine"].disabled;
    const dT = makeRecDom(), evT = [], delEx = []; let resT;
    const uiT = mountRecoveryControls(dT, dT.root, brM2, (a, r, e) => evT.push({ a, ok: Boolean(r?.ok), err: e?.message || "" }), { urlApi: null, onExport: (p) => new Promise((r) => { delEx.push(p); resT = r; }) });
    const tInitExpHid = uiT.buttons["export-quarantine"].hidden, tInitDiscHid = uiT.buttons["discard-quarantine"].hidden, tInitConfHid = uiT.buttons["confirm-intent"].hidden;
    const savedRec = memBe._record.bytes.slice(), savedRecLen = savedRec.byteLength; memBe._record.bytes[0] ^= 0xff;
    const memTamp = await tryA(() => brM2.exportQuarantinedStore({ type: "click", isTrusted: true, target: uiT.buttons["export-quarantine"] }));
    memBe._record.bytes = savedRec;
    uiT.buttons["export-quarantine"].clickTrusted(); await sleep(20);
    const tPendHid = uiT.buttons["discard-quarantine"].hidden, tDelLen = delEx.length;
    dumpRaw("e5b_saved.bin", savedRec);
    if (delEx.length === 1) dumpRaw("e5b_del.bin", delEx[0].bytes);
    resT(true); await sleep(20);
    const tUnlHid = uiT.buttons["discard-quarantine"].hidden, tLastExpLen = uiT.lastExport?.bytes?.byteLength || 0, tShaLen = uiT.lastExport?.sha256?.length || 0;
    uiT.buttons["discard-quarantine"].clickTrusted(); await sleep(20);
    const tLastExpNull = uiT.lastExport === null, tMemRecNull = memBe._record === null; await brM2.close();
    return { phMut, phIntent, noteOk, noteDirty, arm, qArmed, rvResOk: rv.ok, rvOpRevoked: rv.op_revoked, qRv, tileRv, fwN, kbdH, kbdOk, wg0, wg1, kbdNames, ptrOk, wg2, ptrNames, wgRel, relNames, fMut, fSaves, restCl, restPhase, puInOp, puPh, puInt, clrRace, clrPh, clrInt, opRace, destW, opInt, lockRecompOk, launchFilesOk, puSameOk, puSamePhase, qpSameOk, qpSamePhase, qRec1OkVal: qRec1.ok, qRec1Strip: qRec1.strip_verified, qUnl, km2Phase, qRec2OkVal: qRec2.ok, qRec2Strip: qRec2.strip_verified, stIQPhase: stIQ.mount_phase, iqReason, expIQ, expIQRawLen, memRecBytesLen, discIQ, iqGone, ndAct: evND[0]?.a || "", ndOk: evND[0]?.ok, ndHid1, ndDis1, ndConfHid1, ndHidUntr, ndHidTr, ndDisTr, ndConfHidAfter, nsOk: evNS[0]?.ok, nsHid: uiNS.buttons["discard-quarantine"].hidden, afPendHid, afPendDis, afFalseOk: evAF[0]?.ok, afFalseHid, afFalseDis, tInitExpHid, tInitDiscHid, tInitConfHid, memTamp, tPendHid, tDelLen, tUnlHid, tLastExpLen, savedRecLen, tShaLen, tEv0Act: evT[0]?.a || "", tEv0: evT[0]?.ok, tEv1Act: evT[1]?.a || "", tEv1: evT[1]?.ok, tLastExpNull, tMemRecNull };
  },
  async e6() {
    const { k, shim } = await bootLive(1000);
    const br = mkBridge(k, new OpfsPersistBackend("mem.img", makeMockOpfs().storage, { desktopMeta: true }));
    await br.restoreOrSeedPersist(1100, { usableBytes: 1048576 }); unlockLive(shim, 1200);
    const big = k.execAppFs("files", 1, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "big.md", tags: [], payload_hex: "61".repeat(65536) }, { nowMs: 1205 }).body.code;
    const put = await br.runMutatingOp(() => k.execAppFs("files", 2, "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "big2.md", tags: [], payload_hex: "61".repeat(40960) }, { nowMs: 1210 }).body);
    const peak = k.e.memory.buffer.byteLength; await br.close();
    return { big, putOk: put.ok, peak };
  },
  async e7() {
    const be1 = new MemoryPersistBackend({ desktopMeta: true });
    let { k, shim } = await bootLive(2000); await shim.restoreFsPersistence(2100, { backend: be1, requireWebLock: false }); unlockLive(shim, 2200);
    const putR = await shim.mutateFs(() => shim._afs("shim:files", "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "tt.md", tags: ["v2"], payload_hex: "68656c6c6f" }));
    const snapR = await shim.mutateFs(() => shim._afs("shim:files", "afs_snapshot", { space_id: 2, name: "before-del" }));
    const delR = await shim.mutateFs(() => shim._afs("shim:files", "afs_delete", { space_id: 2, obj_id: putR.obj_id }));
    const afterDelLabels = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 32 }).rows.map((r) => r.label);
    const rbR = await shim.mutateFs(() => shim._afs("shim:files", "afs_rollback", { space_id: 2, snap_id: snapR.snap_id }));
    const afterRbLabels = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 32 }).rows.map((r) => r.label);
    await shim.destroy();
    ({ k, shim } = await bootLive(3000)); await shim.restoreFsPersistence(3100, { backend: be1, requireWebLock: false }); unlockLive(shim, 3200);
    const afterRelLabels = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 32 }).rows.map((r) => r.label);
    const itemsBef = shim._fileItems().length;
    const sp1Slot = shim._afs("shim:inspector", "afs_inspect_caps", { cap_offset: 0, cap_limit: 64, snap_offset: 0, snap_limit: 16 }).caps.find((c) => c.owner_dom === 3 && c.space_id === 1 && c.active);
    const arm1 = k.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_slot", space_id: 1, target_slot: sp1Slot.slot_id, now_ms: shim._nextHostNowMs() });
    const rev1 = k.execHostCtrl({ op: "host_fs_revoke_slot", space_id: 1, target_slot: sp1Slot.slot_id, confirm_token: arm1.confirm_token, now_ms: shim._nextHostNowMs() });
    shim.bumpUiFence("fs_revoke_slot");
    const itemsAft = shim._fileItems().length, sp1Code = shim._afs("shim:files", "afs_query", { space_id: 1, limit: 1 }).code;
    await shim.destroy();
    ({ k, shim } = await bootLive(4000)); await shim.restoreFsPersistence(4100, { backend: be1, requireWebLock: false }); unlockLive(shim, 4200);
    const sp2Slot = shim._afs("shim:inspector", "afs_inspect_caps", { cap_offset: 0, cap_limit: 64, snap_offset: 0, snap_limit: 16 }).caps.find((c) => c.owner_dom === 3 && c.space_id === 2 && c.active);
    const arm2 = k.execHostCtrl({ op: "host_fs_confirm_begin", action: "revoke_slot", space_id: 2, target_slot: sp2Slot.slot_id, now_ms: shim._nextHostNowMs() });
    const rev2 = k.execHostCtrl({ op: "host_fs_revoke_slot", space_id: 2, target_slot: sp2Slot.slot_id, confirm_token: arm2.confirm_token, now_ms: shim._nextHostNowMs() });
    const sp2Rev = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).code;
    const sp1Put = (await shim.mutateFs(() => shim._afs("shim:files", "afs_put", { space_id: 1, type_bit: 1, req_cls: 3, req_sinks: 7, label: "p.txt", tags: ["p"], payload_hex: "6f6b" }))).ok;
    await shim.destroy();
    ({ k, shim } = await bootLive(5000)); await shim.restoreFsPersistence(5100, { backend: be1, requireWebLock: false }); unlockLive(shim, 5200);
    const sp2Restored = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).ok; await shim.destroy();
    const beP = new MemoryPersistBackend({ desktopMeta: true }); let pRel = null, pArm = null;
    const oBeg = beP.beginWriteIntent.bind(beP);
    beP.beginWriteIntent = async (o) => { const r = await oBeg(o); if (pArm) { const g = pArm; pArm = null; await g; } return r; };
    ({ k, shim } = await bootLive(6000)); await shim.restoreFsPersistence(6100, { backend: beP, requireWebLock: false }); unlockLive(shim, 6200);
    const doc = makeMiniDom(), panel = doc.createElement("section"); let fCnt = 0, thisOk = true;
    const syncBytes = new Uint8Array(fs.readFileSync(syncWasmPath));
    const fsSync = new AlienFsSyncBridge({ manifest: { fs_sync: { file: "alien_fs_sync.wasm", cid: syncCid } }, testHarness: true,
      fetchFn: function () { if (this === fsSync) thisOk = false; fCnt++; return Promise.resolve({ ok: true, arrayBuffer: async () => toAb(syncBytes) }); } });
    fsSync.setAuthEpoch(shim.authEpoch);
    const ctrl = mountFsLabPanel(panel, shim, fsSync, {}); const f0 = fCnt;
    const dBef = shim.input.droppedUntrusted, pBtn = findBtns(panel, (b) => b.textContent === "+ Put File")[0];
    pBtn.dispatch("click", { isTrusted: false }); const dAft = shim.input.droppedUntrusted;
    const cBef5a = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 32 }).total_matched;
    pArm = new Promise((r) => { pRel = r; }); pBtn.dispatch("click", { isTrusted: true }); await sleep(15);
    shim.authEpoch++; pRel(); await sleep(30);
    const ph5a = k.execHostCtrl({ op: "host_fs_status" }).mount_phase, cAft5a = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 32 }).total_matched, pan5a = panel.children.length;
    ctrl.refresh(); findBtns(panel, (b) => b.textContent === "Revoke & Caps")[0].dispatch("click", { isTrusted: true }); const fTab2 = fCnt;
    findBtns(panel, (b) => b.textContent === "Arm Space Revoke")[1].dispatch("click", { isTrusted: true });
    let cfBtn = findBtns(panel, (b) => b.dataset.alienConfirm === "revoke-space")[0];
    const cfDis0 = cfBtn.disabled; cfBtn.dispatch("click", { isTrusted: true });
    const ok600 = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).ok;
    await sleep(660); cfBtn = findBtns(panel, (b) => b.dataset.alienConfirm === "revoke-space")[0];
    const cfBtnDisAfter = cfBtn.disabled;
    pArm = new Promise((r) => { pRel = r; }); cfBtn.dispatch("click", { isTrusted: true }); await sleep(15);
    ctrl.onFence("fs_mutation"); pRel(); await sleep(30);
    const ph5b = k.execHostCtrl({ op: "host_fs_status" }).mount_phase, ok5b = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).ok;
    const panE = doc.createElement("section"); mountFsLabPanel(panE, shim, fsSync, { confirmDelayMs: 20, confirmTtlMs: 80 });
    findBtns(panE, (b) => b.textContent === "Revoke & Caps")[0].dispatch("click", { isTrusted: true });
    findBtns(panE, (b) => b.textContent === "Arm Space Revoke")[1].dispatch("click", { isTrusted: true }); await sleep(30);
    pArm = new Promise((r) => { pRel = r; }); findBtns(panE, (b) => b.dataset.alienConfirm === "revoke-space")[0].dispatch("click", { isTrusted: true });
    await sleep(75); pRel(); await sleep(30);
    const ph5c = k.execHostCtrl({ op: "host_fs_status" }).mount_phase, ok5c = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).ok;
    const snapPre = await shim.mutateFs(() => shim._afs("shim:files", "afs_snapshot", { space_id: 2, name: "pre-revoke" }));
    const fPre = k.execHostCtrl({ op: "host_fs_status" }).fence_seq;
    findBtns(panel, (b) => b.textContent === "Arm Space Revoke")[1].dispatch("click", { isTrusted: true }); await sleep(660);
    findBtns(panel, (b) => b.dataset.alienConfirm === "revoke-space")[0].dispatch("click", { isTrusted: true }); await sleep(15);
    await shim.fsBridge.runSerialized(() => {});
    const fAft = k.execHostCtrl({ op: "host_fs_status" }).fence_seq;
    const sp2Rev5d = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }).code;
    const rbRev5d = shim._afs("shim:files", "afs_rollback", { space_id: 2, snap_id: snapPre.snap_id }).code; await shim.destroy();
    ({ k, shim } = await bootLive(7000)); await shim.restoreFsPersistence(7100, { backend: beP, requireWebLock: false }); unlockLive(shim, 7200);
    const sp2RelRev = shim._afs("shim:inspector", "afs_inspect_caps", { cap_offset: 0, cap_limit: 64, snap_offset: 0, snap_limit: 16 }).spaces.find((s) => s.space_id === 2).op_revoked;
    await shim.destroy();
    const badB = syncBytes.slice(); badB[12] ^= 1;
    const badBr = new AlienFsSyncBridge({ manifest: { fs_sync: { file: "alien_fs_sync.wasm", cid: syncCid } }, fetchFn: async () => ({ ok: true, arrayBuffer: async () => badB.buffer }) });
    const tampLoad = await tryA(() => badBr.ensureLoaded()), tampExec = await badBr.execCmd({ op: "init" });
    const extMod = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 3, 1, 0, 1, 7, 8, 1, 4, 101, 118, 105, 108, 2, 0]);
    const extCid = (await crypto.subtle.digest("SHA-256", extMod)); const extHex = Buffer.from(extCid).toString("hex");
    const extBr = new AlienFsSyncBridge({ manifest: { fs_sync: { file: "alien_fs_sync.wasm", cid: extHex } }, fetchFn: async () => ({ ok: true, arrayBuffer: async () => extMod.buffer }) });
    const extLoad = await tryA(() => extBr.ensureLoaded());
    const sents = [mapWasmSentinel(-1n).code, mapWasmSentinel(-3n).code, mapWasmSentinel(-4n).code];
    const rInit = await fsSync.initDemo(), f1 = fCnt, rawE = fsSync.rawExports;
    const aReq = new TextEncoder().encode(JSON.stringify({ op: "put_a", label: "atomic.md", text: "hello", syncable: true, max_resp_bytes: 16 }));
    const aPtr = Number(rawE.fs_sync_req_ptr(BigInt(aReq.byteLength))); new Uint8Array(rawE.memory.buffer, aPtr, aReq.byteLength).set(aReq);
    const aRcRaw = rawE.fs_sync_cmd(BigInt(aReq.byteLength)), aLenRaw = rawE.fs_sync_resp_len();
    const aRcStr = String(aRcRaw), aRcType = typeof aRcRaw, aLenStr = String(aLenRaw), aLenType = typeof aLenRaw;
    const stAtom = await fsSync.fetchState(), atomLabels = stAtom.node_a.objects.map((o) => o.label);
    const rPutOk = await fsSync.putNodeA("atomic.md", "hello", true), putALabels = (rPutOk.node_a?.objects || []).map((o) => o.label);
    const rExp1 = await fsSync.exportDelta(), rImp1 = await fsSync.importNodeB(), rDupExp = (await fsSync.exportDelta()).code;
    const rAck1 = await fsSync.ackNodeA(), rPutR2 = await fsSync.putNodeA("r2.md", "reuse", true);
    const rExp2 = await fsSync.exportDelta(), probes = await fsSync.runAllAttackProbes();
    const probeMatches = probes.map((p) => p?.exact_match);
    fsSync.onLockFence(); const rstLenRaw = rawE.fs_sync_resp_len(), rstLenStr = String(rstLenRaw), rstLenType = typeof rstLenRaw;
    const rstReady = (await fsSync.fetchState()).ready;
    const ep0 = fsSync.authEpoch; fsSync.onLockFence(); fsSync.onLockFence(); const epH = fsSync.authEpoch; fsSync.setAuthEpoch(1); const epAft = fsSync.authEpoch;
    let instCnt = 0;
    const tBr = new AlienFsSyncBridge({ manifest: { fs_sync: { file: "alien_fs_sync.wasm", cid: syncCid } }, fetchFn: async () => ({ ok: true, arrayBuffer: async () => toAb(syncBytes) }),
      instantiateFn: async (m) => { instCnt++; const ins = await WebAssembly.instantiate(m, {}); return instCnt === 1 ? { exports: { ...ins.exports, fs_sync_cmd: () => { throw new WebAssembly.RuntimeError("OOM"); } } } : ins; } });
    const rTrap = await tBr.initDemo(), trapLoaded = tBr.loaded, rRec = await tBr.initDemo();
    const prodNull = new AlienFsSyncBridge({ manifest: { fs_sync: { file: "alien_fs_sync.wasm", cid: syncCid } } }).rawExports === null;
    const beTk = new MemoryPersistBackend({ desktopMeta: true });
    ({ k, shim } = await bootLive(10000)); await shim.restoreFsPersistence(10100, { backend: beTk, requireWebLock: false }); unlockLive(shim, 15200);
    let simT = 15200; shim._nextHostNowMs = (m) => (shim._lastHostNowMs = Math.max(m || simT, shim._lastHostNowMs + 1));
    const tickRes = []; for (let i = 0; i < 7; i++) { simT += 250; const tr = shim.tickHost(); tickRes.push({ ok: tr?.ok, locked: shim.locked }); }
    simT += 50; const rTkPut = (await shim.mutateFs(() => shim._afs("shim:files", "afs_put", { space_id: 2, type_bit: 32, req_cls: 3, req_sinks: 7, label: "after_idle.md", tags: ["t"], payload_hex: "6f6b" }))).ok;
    simT += 1500; const rStall = shim._afs("shim:files", "afs_query", { space_id: 2, limit: 1 }), stallLocked = shim.locked; await shim.destroy();
    return { putROk: putR.ok, snapROk: snapR.ok, delROk: delR.ok, rbROk: rbR.ok, afterDelLabels, afterRbLabels, afterRelLabels, itemsBef, itemsAft, arm1Ok: arm1.ok, rev1Ok: rev1.ok, sp1Code, arm2Ok: arm2.ok, rev2Ok: rev2.ok, sp2Rev, sp1Put, sp2Restored, thisOk, f0, dBef, dAft, ph5a, cBef5a, cAft5a, pan5a, fTab2, cfDis0, ok600, cfBtnDisAfter, ph5b, ok5b, ph5c, ok5c, snapPreOk: snapPre.ok, fPre, fAft, sp2Rev5d, rbRev5d, sp2RelRev, tampLoad, tampExec, extLoad, sents, rInitOk: rInit.ok, aCnt: rInit.node_a.obj_count, bCnt: rInit.node_b.obj_count, f1, aRcStr, aRcType, aLenStr, aLenType, atomCnt: stAtom.node_a.obj_count, atomLabels, putAOk: rPutOk.ok, putALabels, exp1: rExp1.export, imp1Ph: rImp1.phase, rDupExp, ack1Ph: rAck1.phase, ack1Out: rAck1.outbound_acked, rPutR2Ok: rPutR2.ok, exp2: rExp2.export, probeMatches, rstLenStr, rstLenType, rstReady, ep0, epH, epAft, rTrapOk: rTrap.ok, rTrapCode: rTrap.code, trapLoaded, rRecOk: rRec.ok, instCnt, tLoadedAft: tBr.loaded, prodNull, tickRes, rTkPut, stallLocked, rStallNull: rStall === null };
  },
  async browser() {
    const req = createRequire(import.meta.url); let pw = null;
    for (const c of [process.env.PLAYWRIGHT_CORE_PATH, path.join(REPO_ROOT, "node_modules", "playwright-core"), path.join(REPO_ROOT, "node_modules", "playwright")].filter(Boolean)) {
      if (fs.existsSync(c)) { try { pw = req(c); break; } catch {} }
    }
    if (!pw) return { skipped: true, reason: "playwright-core / Chromium not installed" };
    const ALLOWED_FIXTURES = new Map([
      ["/examples/alien_os/web_fs_persist.mjs", path.join(REPO_ROOT, "examples/alien_os/web_fs_persist.mjs")],
      ["/examples/alien_os/desktop/web/desktop_fs_bridge.mjs", path.join(REPO_ROOT, "examples/alien_os/desktop/web/desktop_fs_bridge.mjs")],
    ]);
    const srv = http.createServer((rq, rs) => {
      const u = (rq.url || "/").split("?")[0], s = (t, b) => { rs.writeHead(200, { "Content-Type": t }); rs.end(b); };
      if (u === "/fsprobe.html") return s("text/html; charset=utf-8", '<!doctype html><script type="module" src="/fsprobe.mjs"></script>');
      if (u === "/fsprobe.mjs") return s("application/javascript", PROBE_MJS);
      if (u === "/fsprobe_worker.mjs") return s("application/javascript", PROBE_WORKER);
      const full = ALLOWED_FIXTURES.get(u);
      if (!full || !fs.existsSync(full)) { rs.writeHead(404); rs.end(); return; }
      s("application/javascript; charset=utf-8", fs.readFileSync(full));
    });
    await new Promise((r) => srv.listen(0, "127.0.0.1", r));
    const base = `http://127.0.0.1:${srv.address().port}`; let br = null;
    try {
      try { br = await pw.chromium.launch({ headless: true, args: ["--no-sandbox"] }); } catch (e) { return { skipped: true, reason: `Chromium launch failed (${String(e.message).slice(0, 60)})` }; }
      const ctx = await br.newContext(), p1 = await ctx.newPage();
      await p1.goto(`${base}/fsprobe.html`); await p1.waitForFunction(() => typeof window.__idbWrite === "function");
      const w = await p1.evaluate(() => window.__idbWrite());
      await p1.reload(); await p1.waitForFunction(() => typeof window.__idbRead === "function");
      const r = await p1.evaluate(() => window.__idbRead()), held = await p1.evaluate(() => window.__holdLock());
      const p2 = await ctx.newPage(); await p2.goto(`${base}/fsprobe.html`); await p2.waitForFunction(() => typeof window.__bridgeBusy === "function");
      const busy = await p2.evaluate(() => window.__bridgeBusy()), o = await p1.evaluate(() => window.__opfsWorker());
      return { skipped: false, w, r, held, busy, o };
    } finally { if (br) await br.close(); srv.close(); }
  },
};

const out = {};
for (const k of JSON.parse(fs.readFileSync(0, "utf8"))) {
  bootLog = []; unlockLog = [];
  const res = await ops[k]();
  out[k] = k === "browser" ? res : { ...res, bootLog, unlockLog };
}
process.stdout.write(JSON.stringify(out));

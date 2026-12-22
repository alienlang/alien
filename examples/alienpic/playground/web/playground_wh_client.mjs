// examples/alienpic/playground/web/playground_wh_client.mjs
// Thin browser IDB/Worker/Watchdog coordinator for AlienDW backed by Pure-Alien pg_wh_app_core.aln.

import { bytesToBase64 } from "./playground_packs.mjs";
import { createTrustedWorkerUrl } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

const WH_IDB_NAME = "alien_playground_wh_delta_v2", WH_IDB_STORE = "state";
export const MAX_DELTA_ROWS = 1000;
const defaultStoreState = () => ({ resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] });
const deadlineErr = (msg) => Object.assign(new Error(msg), { code: "WH_DEADLINE" });

const applyDeltaAppend = (cur, table, row, expectedEpoch, maxRows) => {
  const r = pgCoreCall("wh_delta_append", { state: cur, table, row, expectedEpoch, maxRows }, 262144);
  if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_append failed");
  return { out: { committed: Boolean(r.committed), state: r.state }, put: r.committed ? r.state : null };
};
const applyDeltaReset = (cur) => {
  const r = pgCoreCall("wh_delta_reset", { state: cur });
  if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_reset failed");
  return { out: r.state, put: r.state };
};

function createMemDeltaStore() {
  let state = defaultStoreState();
  const run = async (deadlineAt, label, fn) => {
    if (Date.now() >= deadlineAt) throw deadlineErr(`${label} aborted: deadline exceeded before write`);
    const { out, put } = fn(state);
    if (put) state = put;
    return structuredClone(out);
  };
  return {
    read: async () => structuredClone(state),
    appendAtomic: (t, row, ep, max = MAX_DELTA_ROWS, dl = Infinity) => run(dl, "Warehouse delta append", (s) => applyDeltaAppend(s, t, row, ep, max)),
    bumpEpochReset: (dl = Infinity) => run(dl, "Warehouse reset", applyDeltaReset),
  };
}

function createIdbDeltaStore() {
  if (typeof indexedDB === "undefined") return createMemDeltaStore();
  const openDb = () => new Promise((res, rej) => {
    const req = indexedDB.open(WH_IDB_NAME, 1);
    req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains(WH_IDB_STORE)) req.result.createObjectStore(WH_IDB_STORE); };
    req.onsuccess = () => res(req.result); req.onerror = () => rej(req.error);
  });
  async function runMut(dl, label, fn) {
    const db = await openDb();
    if (Date.now() >= dl) { db.close(); throw deadlineErr(`${label} aborted: deadline exceeded before transaction`); }
    return new Promise((resolve, reject) => {
      const tx = db.transaction(WH_IDB_STORE, "readwrite"), st = tx.objectStore(WH_IDB_STORE), g = st.get("wh_state");
      let out = null, abortedByDl = false, trErr = null;
      g.onsuccess = () => {
        if (Date.now() >= dl) { abortedByDl = true; tx.abort(); return; }
        const cur = g.result && typeof g.result.resetEpoch === "number" ? g.result : defaultStoreState();
        let res; try { res = fn(cur); } catch (e) { trErr = e; tx.abort(); return; }
        out = res.out; if (res.put) st.put(res.put, "wh_state");
      };
      tx.oncomplete = () => { db.close(); resolve(out); };
      tx.onabort = () => { db.close(); reject(trErr || (abortedByDl ? deadlineErr(`${label} aborted: deadline exceeded`) : new Error(`${label} tx aborted`))); };
      tx.onerror = () => { db.close(); reject(trErr || tx.error); };
    });
  }
  return {
    async read() {
      try {
        const db = await openDb();
        return await new Promise((resolve, reject) => {
          const tx = db.transaction(WH_IDB_STORE, "readonly"), req = tx.objectStore(WH_IDB_STORE).get("wh_state");
          tx.oncomplete = () => { db.close(); resolve(req.result && typeof req.result.resetEpoch === "number" ? req.result : defaultStoreState()); };
          tx.onerror = () => { db.close(); reject(tx.error); };
        });
      } catch { return defaultStoreState(); }
    },
    appendAtomic: (t, row, ep, max = MAX_DELTA_ROWS, dl = Infinity) => runMut(dl, "Warehouse delta append", (s) => applyDeltaAppend(s, t, row, ep, max)),
    bumpEpochReset: (dl = Infinity) => runMut(dl, "Warehouse reset", applyDeltaReset),
  };
}

function raceDeadline(promise, dl, label = "Warehouse operation") {
  const rem = dl - Date.now();
  if (rem <= 0) return Promise.reject(deadlineErr(`${label}: 10 s deadline exceeded`));
  let t; const timeout = new Promise((_, rej) => { t = setTimeout(() => rej(deadlineErr(`${label}: 10 s deadline exceeded`)), rem); });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(t));
}

function createWhWorkerController(st, cfg) {
  function killWorker(reason = "Warehouse worker terminated", noRetry = false) {
    st.workerReady = false;
    if (st.worker) { try { st.worker.terminate(); } catch {} st.worker = null; }
    for (const [, p] of st.pending) { clearTimeout(p.timer); const err = new Error(reason); if (noRetry) err.noRetry = true; p.reject(err); }
    st.pending.clear();
  }
  function spawnWorker() {
    killWorker();
    const gen = ++st.workerGen, w = cfg.createWorker ? cfg.createWorker(gen) : new Worker(createTrustedWorkerUrl("./playground_wh_worker.mjs", import.meta.url), { type: "module" });
    st.worker = w;
    w.onmessage = (ev) => {
      if (w !== st.worker) return;
      const msg = ev.data || {}, entry = st.pending.get(msg.id); if (!entry) return;
      const { expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev } = entry;
      if (!pgCoreCall("wh_admit_reply", { msg: { workerGen: Number(msg.workerGen || 0), resetEpoch: Number(msg.resetEpoch || 0), catalogRev: Number(msg.catalogRev || 0) }, entry: { expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev } }).admit) return;
      clearTimeout(entry.timer); st.pending.delete(msg.id); entry.resolve(msg);
    };
    w.onerror = (err) => { if (w !== st.worker) return; st.workerReady = false; for (const [, p] of st.pending) { clearTimeout(p.timer); p.reject(new Error(err?.message || "Warehouse worker crashed")); } st.pending.clear(); };
    return gen;
  }
  const remainingAttemptMs = (dl) => { const rem = dl - Date.now(); if (rem <= 0) throw deadlineErr("Warehouse 10 s queued-query deadline exceeded"); return Math.min(cfg.attemptTimeoutMs, rem); };
  function postAttempt(payload, { deadlineAt, checkEpoch = true, checkRev = false, expectEpoch = st.resetEpoch, expectCatalogRev = st.catalogRev, transfer = null } = {}) {
    if (!st.worker) spawnWorker();
    const timeoutMs = remainingAttemptMs(deadlineAt), id = st.nextReqId++, expectWorkerGen = st.workerGen;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => { st.pending.delete(id); reject(Object.assign(new Error(`Warehouse operation ${payload.type} timed out after ${timeoutMs} ms`), { code: "WH_TIMEOUT" })); }, timeoutMs);
      st.pending.set(id, { resolve, reject, timer, expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev });
      try { transfer?.length ? st.worker.postMessage({ ...payload, id }, transfer) : st.worker.postMessage({ ...payload, id }); }
      catch (e) { clearTimeout(timer); st.pending.delete(id); reject(e); }
    });
  }
  function applyFilteredState(s) {
    const f = pgCoreCall("wh_delta_filter", { state: s, maxRows: MAX_DELTA_ROWS }, 262144);
    if (!f?.ok) throw new Error(f?.error || "wh_delta_filter failed");
    st.resetEpoch = f.resetEpoch; st.targetStateRev = f.stateRev; st.deltaRowsAccount = f.accountDeltas; st.deltaRowsEngagement = f.engagementDeltas; st.deltaCount = f.deltaCount;
    st.catalog = { ...st.catalog, account_delta_b64: "", engagement_delta_b64: "" }; st.catalogRev++; st.workerReady = false;
  }
  async function reconcileFromStore(dl) {
    const s = await raceDeadline(st.store.read(), dl, "Warehouse IndexedDB read");
    if ((s.resetEpoch | 0) !== st.resetEpoch || (s.stateRev | 0) !== st.hydratedStateRev) applyFilteredState(s);
    return s;
  }
  async function encodeDeltaStripe(table, rows, dl) {
    if (!rows.length) return "";
    const r = await postAttempt({ type: "ENCODE_DELTA", table, rows }, { deadlineAt: dl, checkEpoch: false });
    if (!r.ok) throw new Error(r.error || `ENCODE_DELTA ${table} failed during hydration`);
    return r.data?.stripe_b64 || r.data?.alndw_b64 || "";
  }
  async function initAndHydrateOnce(dl) {
    if (!st.worker) {
      const ir = await postAttempt({ type: "INIT", workerGen: spawnWorker(), resetEpoch: st.resetEpoch, catalogRev: st.catalogRev, wasmUrl: cfg.wasmUrl, wasmModule: cfg.wasmModule, wasmBytes: cfg.wasmBytes }, { deadlineAt: dl, checkEpoch: false });
      if (!ir.ok) throw new Error(ir.error || "Warehouse INIT failed");
    }
    const hydratedCat = { ...st.catalog, account_delta_b64: await encodeDeltaStripe("account_events", st.deltaRowsAccount, dl), engagement_delta_b64: await encodeDeltaStripe("engagement_events", st.deltaRowsEngagement, dl) };
    const lr = await postAttempt({ type: "LOAD_CATALOG", resetEpoch: st.resetEpoch, catalogRev: st.catalogRev, catalog: hydratedCat }, { deadlineAt: dl, checkEpoch: true, checkRev: true, expectEpoch: st.resetEpoch, expectCatalogRev: st.catalogRev });
    if (!lr.ok) throw new Error(lr.error || "Warehouse LOAD_CATALOG failed");
    st.catalog = hydratedCat; st.hydratedStateRev = st.targetStateRev; st.workerReady = true;
    return lr.data;
  }
  async function runWithRecovery(dl, opFn, { allowRecovery = true, requireReady = true } = {}) {
    const startAbort = st.abortEpoch; let spawns = 0;
    for (;;) {
      remainingAttemptMs(dl);
      try { if (!st.worker || (requireReady && !st.workerReady)) await initAndHydrateOnce(dl); return await opFn(dl); }
      catch (e) {
        killWorker();
        if (st.abortEpoch !== startAbort || !allowRecovery || e?.noRetry || spawns >= cfg.maxRecoverySpawns || Date.now() >= dl) throw e;
        spawns++; cfg.onStatus?.(`Warehouse worker timeout/error; respawning (${spawns}/${cfg.maxRecoverySpawns})...`);
      }
    }
  }
  function enqueue(fn, { bypassAdmission = false } = {}) {
    if (st.admissionClosed && !bypassAdmission) return Promise.reject(Object.assign(new Error("Warehouse domain is quiescing/recovering"), { code: "ERR_DOMAIN_RECOVERING", noRetry: true }));
    const dl = Date.now() + cfg.totalDeadlineMs, step = () => { remainingAttemptMs(dl); return fn(dl); };
    const work = st.queue.then(step, step); st.queue = work.catch(() => {});
    return raceDeadline(work, dl, "Warehouse queued operation");
  }
  const stageAndCommitCatalog = (dl, ov) => runWithRecovery(dl, async (d2) => {
    const candRev = st.catalogRev + 1, candCatalog = { ...st.catalog, ...ov };
    const r = await postAttempt({ type: "LOAD_CATALOG", resetEpoch: st.resetEpoch, catalogRev: candRev, catalog: candCatalog }, { deadlineAt: d2, checkEpoch: false });
    if (!r.ok) throw Object.assign(new Error(r.error || "LOAD_CATALOG rejected candidate catalog"), { noRetry: true });
    if ((r.resetEpoch | 0) !== st.resetEpoch || (r.catalogRev | 0) !== candRev) throw new Error("Stale LOAD_CATALOG reply rejected");
    st.catalog = candCatalog; st.catalogRev = candRev; st.workerReady = true;
    return r.data;
  });
  return { killWorker, postAttempt, applyFilteredState, reconcileFromStore, initAndHydrateOnce, runWithRecovery, enqueue, stageAndCommitCatalog };
}

export function createWarehouseClient({
  wasmUrl = "./alienpic_warehouse.wasm", wasmModule = null, wasmBytes = null,
  framedReadOnly = false, deltaStore = null, createWorker = null,
  attemptTimeoutMs = 5000, totalDeadlineMs = 10000, maxRecoverySpawns = 2,
  onStatus = null, osCheckOp = null, osTransfer = null,
} = {}) {
  const st = {
    store: deltaStore || (framedReadOnly ? createMemDeltaStore() : createIdbDeltaStore()),
    worker: null, workerReady: false, initialized: false, admissionClosed: false,
    abortEpoch: 0, workerGen: 0, resetEpoch: 1, hydratedStateRev: -1, targetStateRev: 0, catalogRev: 0, nextReqId: 1,
    pending: new Map(), queue: Promise.resolve(), deltaCount: 0, deltaRowsAccount: [], deltaRowsEngagement: [],
    catalog: { users_dim_b64: "", account_events_b64: "", engagement_events_b64: "", account_delta_b64: "", engagement_delta_b64: "" }, bc: null,
  };
  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    st.bc = new BroadcastChannel("alienpic-wh-epoch-v2");
    st.bc.onmessage = (ev) => { if (ev.data?.type === "EPOCH_BUMP") st.workerReady = false; };
  }
  const ctrl = createWhWorkerController(st, { wasmUrl, wasmModule, wasmBytes, createWorker, attemptTimeoutMs, totalDeadlineMs, maxRecoverySpawns, onStatus });
  const enforceOsCheckSync = (op, meta = {}) => {
    if (!osCheckOp) return null;
    const chk = (r) => { if (r && r.ok === false) throw Object.assign(new Error(r.error || `ERR_CAP_DENIED: ${op}`), { noRetry: true }); };
    const res = osCheckOp(op, meta);
    return res && typeof res.then === "function" ? res.then(chk) : (chk(res), null);
  };
  const enforceOsCheck = async (op, meta = {}) => { const p = enforceOsCheckSync(op, meta); if (p) await p; };
  const roGuard = (verb) => framedReadOnly ? Promise.reject(new Error(`Framed read-only preview: ${verb} is disabled.`)) : null;
  const enqueueRead = (payload, callerDomain = "workbench", wrap = false) => ctrl.enqueue(async (dl) => {
    await enforceOsCheck("wh_query", { framedReadOnly, callerDomain }); await ctrl.reconcileFromStore(dl);
    return ctrl.runWithRecovery(dl, async (d2) => {
      if (wrap) { const p = enforceOsCheckSync("wh_query", { framedReadOnly, callerDomain }); if (p) await p; }
      const r = await ctrl.postAttempt(payload, { deadlineAt: d2, checkEpoch: true, checkRev: true });
      if (wrap) return { ...r.data, ok: !!r.ok, error: r.error || r.data?.error || "", ms: r.ms };
      if (!r.ok) throw new Error(r.error || `${payload.type} failed`); return r.data;
    });
  });

  return {
    init: ({ usersBytes, accountBytes, engagementBytes }) => ctrl.enqueue(async (dl) => {
      await enforceOsCheck("wh_bootstrap", { framedReadOnly });
      const s = await raceDeadline(st.store.read(), dl, "Warehouse init IDB read");
      st.hydratedStateRev = -1;
      st.catalog = { users_dim_b64: bytesToBase64(usersBytes), account_events_b64: bytesToBase64(accountBytes), engagement_events_b64: bytesToBase64(engagementBytes), account_delta_b64: "", engagement_delta_b64: "" };
      ctrl.applyFilteredState(s);
      const res = await ctrl.initAndHydrateOnce(dl); st.initialized = true; return res;
    }),
    loadPacks: ({ usersBytes = null, accountBytes = null, engagementBytes = null }) => roGuard("loading optional Warehouse packs") || ctrl.enqueue(async (dl) => {
      await enforceOsCheck("wh_load_packs", { framedReadOnly }); await ctrl.reconcileFromStore(dl);
      const ov = {};
      if (usersBytes) ov.users_dim_b64 = bytesToBase64(usersBytes);
      if (accountBytes) ov.account_events_b64 = bytesToBase64(accountBytes);
      if (engagementBytes) ov.engagement_events_b64 = bytesToBase64(engagementBytes);
      return ctrl.stageAndCommitCatalog(dl, ov);
    }),
    validateAndImportPack: (bytes) => roGuard("importing .alndw packs") || ctrl.enqueue(async (dl) => {
      await enforceOsCheck("wh_import", { framedReadOnly, byteLength: bytes?.length || 0 }); await ctrl.reconcileFromStore(dl);
      const rawBytes = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0), b64 = bytesToBase64(rawBytes);
      const val = await ctrl.runWithRecovery(dl, async (d2) => {
        const r = osTransfer
          ? await osTransfer({
            src: "workbench", dst: "aliendw", chanOid: "o_ipc_dw", label: "alndw-import", bytes: rawBytes,
            stagePost: (xid, transferBuf) => ctrl.postAttempt({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_IMPORT", transferBuf }, { deadlineAt: d2, checkEpoch: true, transfer: [transferBuf] }),
            releasePost: (xid) => ctrl.postAttempt({ type: "IPC_RELEASE", xid }, { deadlineAt: d2, checkEpoch: true }),
            discardPost: (xid) => ctrl.postAttempt({ type: "IPC_DISCARD", xid }, { deadlineAt: d2, checkEpoch: false }).catch(() => {}),
          })
          : await (() => { const txBuf = rawBytes.slice().buffer; return ctrl.postAttempt({ type: "VALIDATE_IMPORT", transferBuf: txBuf }, { deadlineAt: d2, checkEpoch: true, transfer: [txBuf] }); })();
        if (!r.ok) throw Object.assign(new Error(r.error || "Invalid ALNDW1 pack"), { noRetry: true });
        return r.data;
      }, { allowRecovery: false });
      const field = pgCoreCall("wh_table_field", { table: String(val.table || "") }).field;
      if (!field) throw new Error(`Unsupported Warehouse table in import: ${val.table}`);
      return { validation: val, summary: await ctrl.stageAndCommitCatalog(dl, { [field]: b64 }) };
    }),
    appendDeltaEvent: (table, row) => framedReadOnly ? Promise.resolve(null) : ctrl.enqueue(async (dl) => {
      await enforceOsCheck("wh_delta_write", { table }); await ctrl.reconcileFromStore(dl);
      const res = await raceDeadline(st.store.appendAtomic(table, row, st.resetEpoch, MAX_DELTA_ROWS, dl), dl, "Warehouse delta append");
      ctrl.applyFilteredState(res.state);
      if (!res.committed) return { deltaCount: st.deltaCount, resetEpoch: st.resetEpoch, catalogRev: st.catalogRev, droppedByEpoch: true };
      await ctrl.runWithRecovery(dl, async () => true);
      return { deltaCount: st.deltaCount, resetEpoch: st.resetEpoch, catalogRev: st.catalogRev };
    }),
    resetDeltas: () => roGuard("resetting Warehouse deltas") || ctrl.enqueue(async (dl) => {
      await enforceOsCheck("wh_reset", { framedReadOnly });
      ctrl.applyFilteredState(await raceDeadline(st.store.bumpEpochReset(dl), dl, "Warehouse reset epoch"));
      st.bc?.postMessage({ type: "EPOCH_BUMP", resetEpoch: st.resetEpoch });
      return ctrl.runWithRecovery(dl, async (d2) => (await ctrl.postAttempt({ type: "SUMMARY_FAST" }, { deadlineAt: d2, checkEpoch: true, checkRev: true })).data);
    }),
    queryAql: (aql, { callerDomain = "workbench" } = {}) => enqueueRead({ type: "QUERY_AQL", aql }, callerDomain, true),
    summaryFast: () => enqueueRead({ type: "SUMMARY_FAST" }),
    extractMlSplit: ({ maxTrain = 240, maxVal = 140 } = {}) => enqueueRead({ type: "EXTRACT_ML_SPLIT", maxTrain, maxVal }),
    async forceCrashAndRespawn({ onBeginCrash = null, onBeginRecovery = null, onFinishRespawn = null } = {}) {
      st.admissionClosed = true; st.abortEpoch++; ctrl.killWorker("Warehouse domain crashed by supervisor", true);
      try {
        return await ctrl.enqueue(async (dl) => {
          await onBeginCrash?.(); ctrl.killWorker("Warehouse domain quiescing", true);
          let summary = null, ok = false;
          try {
            await onBeginRecovery?.();
            if (st.initialized) { await ctrl.reconcileFromStore(dl); st.catalog = { ...st.catalog, account_delta_b64: "", engagement_delta_b64: "" }; st.catalogRev++; st.hydratedStateRev = -1; summary = await ctrl.initAndHydrateOnce(dl); }
            ok = true;
          } finally { await onFinishRespawn?.(ok); }
          return { ok, initialized: st.initialized, workerGen: st.workerGen, summary };
        }, { bypassAdmission: true });
      } finally { st.admissionClosed = false; }
    },
    getState: () => ({ workerGen: st.workerGen, resetEpoch: st.resetEpoch, hydratedStateRev: st.hydratedStateRev, targetStateRev: st.targetStateRev, catalogRev: st.catalogRev, deltaCount: st.deltaCount, hasDelta: st.deltaCount > 0, workerReady: st.workerReady, initialized: st.initialized }),
    close() { st.admissionClosed = true; st.abortEpoch++; ctrl.killWorker("Warehouse client closed", true); st.bc?.close(); },
  };
}

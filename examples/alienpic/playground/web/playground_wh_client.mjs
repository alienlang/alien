// examples/alienpic/playground/web/playground_wh_client.mjs
// Thin browser IDB/Worker/Watchdog coordinator for AlienDW backed by Pure-Alien pg_wh_app_core.aln.

import { bytesToBase64 } from "./playground_packs.mjs";
import { createTrustedWorkerUrl } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

const WH_IDB_NAME = "alien_playground_wh_delta_v2";
const WH_IDB_STORE = "state";
export const MAX_DELTA_ROWS = 1000;

const defaultStoreState = () => ({ resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] });
const deadlineErr = (msg) => Object.assign(new Error(msg), { code: "WH_DEADLINE" });

function createMemDeltaStore() {
  let state = defaultStoreState();
  return {
    read: async () => structuredClone(state),
    async appendAtomic(table, row, expectedEpoch, maxRows = MAX_DELTA_ROWS, deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) throw deadlineErr("Warehouse delta append aborted: deadline exceeded before write");
      const r = pgCoreCall("wh_delta_append", { state, table, row, expectedEpoch, maxRows }, 262144);
      if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_append failed");
      if (r.committed) state = r.state;
      return { committed: Boolean(r.committed), state: structuredClone(r.state) };
    },
    async bumpEpochReset(deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) throw deadlineErr("Warehouse reset aborted: deadline exceeded before write");
      const r = pgCoreCall("wh_delta_reset", { state });
      if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_reset failed");
      state = r.state;
      return structuredClone(state);
    },
  };
}

function createIdbDeltaStore() {
  if (typeof indexedDB === "undefined") return createMemDeltaStore();
  const openDb = () => new Promise((resolve, reject) => {
    const req = indexedDB.open(WH_IDB_NAME, 1);
    req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains(WH_IDB_STORE)) req.result.createObjectStore(WH_IDB_STORE); };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
  async function runMut(deadlineAt, label, transform) {
    const db = await openDb();
    if (Date.now() >= deadlineAt) { db.close(); throw deadlineErr(`${label} aborted: deadline exceeded before transaction`); }
    return new Promise((resolve, reject) => {
      const tx = db.transaction(WH_IDB_STORE, "readwrite");
      const st = tx.objectStore(WH_IDB_STORE);
      const getReq = st.get("wh_state");
      let out = null, abortedByDeadline = false, transformErr = null;
      getReq.onsuccess = () => {
        if (Date.now() >= deadlineAt) { abortedByDeadline = true; tx.abort(); return; }
        const cur = getReq.result && typeof getReq.result.resetEpoch === "number" ? getReq.result : defaultStoreState();
        let res;
        try { res = transform(cur); } catch (e) { transformErr = e; tx.abort(); return; }
        out = res.out;
        if (res.put) st.put(res.put, "wh_state");
      };
      tx.oncomplete = () => { db.close(); resolve(out); };
      tx.onabort = () => { db.close(); reject(transformErr || (abortedByDeadline ? deadlineErr(`${label} aborted: deadline exceeded`) : new Error(`${label} tx aborted`))); };
      tx.onerror = () => { db.close(); reject(transformErr || tx.error); };
    });
  }
  return {
    async read() {
      try {
        const db = await openDb();
        return await new Promise((resolve, reject) => {
          const tx = db.transaction(WH_IDB_STORE, "readonly");
          const req = tx.objectStore(WH_IDB_STORE).get("wh_state");
          tx.oncomplete = () => { db.close(); resolve(req.result && typeof req.result.resetEpoch === "number" ? req.result : defaultStoreState()); };
          tx.onerror = () => { db.close(); reject(tx.error); };
        });
      } catch { return defaultStoreState(); }
    },
    appendAtomic: (table, row, expectedEpoch, maxRows = MAX_DELTA_ROWS, deadlineAt = Infinity) =>
      runMut(deadlineAt, "Warehouse delta append", (cur) => {
        const r = pgCoreCall("wh_delta_append", { state: cur, table, row, expectedEpoch, maxRows }, 262144);
        if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_append failed");
        return { out: { committed: Boolean(r.committed), state: r.state }, put: r.committed ? r.state : null };
      }),
    bumpEpochReset: (deadlineAt = Infinity) =>
      runMut(deadlineAt, "Warehouse reset", (cur) => {
        const r = pgCoreCall("wh_delta_reset", { state: cur });
        if (!r?.ok || !r.state) throw new Error(r?.error || "wh_delta_reset failed");
        return { out: r.state, put: r.state };
      }),
  };
}

function raceDeadline(promise, deadlineAt, label = "Warehouse operation") {
  const rem = deadlineAt - Date.now();
  if (rem <= 0) return Promise.reject(deadlineErr(`${label}: 10 s deadline exceeded`));
  let t;
  const timeout = new Promise((_, reject) => { t = setTimeout(() => reject(deadlineErr(`${label}: 10 s deadline exceeded`)), rem); });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(t));
}

export function createWarehouseClient({
  wasmUrl = "./alienpic_warehouse.wasm", wasmModule = null, wasmBytes = null,
  framedReadOnly = false, deltaStore = null, createWorker = null,
  attemptTimeoutMs = 5000, totalDeadlineMs = 10000, maxRecoverySpawns = 2,
  onStatus = null, osCheckOp = null, osTransfer = null,
} = {}) {
  const store = deltaStore || (framedReadOnly ? createMemDeltaStore() : createIdbDeltaStore());
  let worker = null, workerReady = false, initialized = false, admissionClosed = false;
  let abortEpoch = 0, workerGen = 0, resetEpoch = 1, hydratedStateRev = -1, targetStateRev = 0, catalogRev = 0, nextReqId = 1;
  const pending = new Map();
  let queue = Promise.resolve(), deltaCount = 0, deltaRowsAccount = [], deltaRowsEngagement = [];
  let catalog = { users_dim_b64: "", account_events_b64: "", engagement_events_b64: "", account_delta_b64: "", engagement_delta_b64: "" };

  let bc = null;
  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wh-epoch-v2");
    bc.onmessage = (ev) => { if (ev.data?.type === "EPOCH_BUMP") workerReady = false; };
  }

  function killWorker(reason = "Warehouse worker terminated", noRetry = false) {
    workerReady = false;
    if (worker) { try { worker.terminate(); } catch { /* ignore */ } worker = null; }
    for (const [, p] of pending) {
      clearTimeout(p.timer);
      const err = new Error(reason);
      if (noRetry) err.noRetry = true;
      p.reject(err);
    }
    pending.clear();
  }

  function spawnWorker() {
    killWorker();
    const gen = ++workerGen;
    const w = createWorker ? createWorker(gen) : new Worker(createTrustedWorkerUrl("./playground_wh_worker.mjs", import.meta.url), { type: "module" });
    worker = w;
    w.onmessage = (ev) => {
      if (w !== worker) return;
      const msg = ev.data || {}, entry = pending.get(msg.id);
      if (!entry) return;
      const { expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev } = entry;
      if (!pgCoreCall("wh_admit_reply", { msg: { workerGen: Number(msg.workerGen || 0), resetEpoch: Number(msg.resetEpoch || 0), catalogRev: Number(msg.catalogRev || 0) }, entry: { expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev } }).admit) return;
      clearTimeout(entry.timer); pending.delete(msg.id); entry.resolve(msg);
    };
    w.onerror = (err) => {
      if (w !== worker) return;
      workerReady = false;
      for (const [, p] of pending) { clearTimeout(p.timer); p.reject(new Error(err?.message || "Warehouse worker crashed")); }
      pending.clear();
    };
    return gen;
  }

  function remainingAttemptMs(deadlineAt) {
    const rem = deadlineAt - Date.now();
    if (rem <= 0) throw deadlineErr("Warehouse 10 s queued-query deadline exceeded");
    return Math.min(attemptTimeoutMs, rem);
  }

  function postAttempt(payload, { deadlineAt, checkEpoch = true, checkRev = false, expectEpoch = resetEpoch, expectCatalogRev = catalogRev, transfer = null } = {}) {
    if (!worker) spawnWorker();
    const timeoutMs = remainingAttemptMs(deadlineAt), id = nextReqId++, expectWorkerGen = workerGen;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => { pending.delete(id); reject(Object.assign(new Error(`Warehouse operation ${payload.type} timed out after ${timeoutMs} ms`), { code: "WH_TIMEOUT" })); }, timeoutMs);
      pending.set(id, { resolve, reject, timer, expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev });
      try {
        if (transfer?.length) worker.postMessage({ ...payload, id }, transfer);
        else worker.postMessage({ ...payload, id });
      } catch (e) { clearTimeout(timer); pending.delete(id); reject(e); }
    });
  }

  function applyFilteredState(st) {
    const f = pgCoreCall("wh_delta_filter", { state: st, maxRows: MAX_DELTA_ROWS }, 262144);
    if (!f?.ok) throw new Error(f?.error || "wh_delta_filter failed");
    resetEpoch = f.resetEpoch; targetStateRev = f.stateRev;
    deltaRowsAccount = f.accountDeltas; deltaRowsEngagement = f.engagementDeltas; deltaCount = f.deltaCount;
    catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
    catalogRev++; workerReady = false;
  }

  async function reconcileFromStore(deadlineAt) {
    const st = await raceDeadline(store.read(), deadlineAt, "Warehouse IndexedDB read");
    if ((st.resetEpoch | 0) !== resetEpoch || (st.stateRev | 0) !== hydratedStateRev) applyFilteredState(st);
    return st;
  }

  async function initAndHydrateOnce(deadlineAt) {
    if (!worker) {
      const gen = spawnWorker();
      const ir = await postAttempt({ type: "INIT", workerGen: gen, resetEpoch, catalogRev, wasmUrl, wasmModule, wasmBytes }, { deadlineAt, checkEpoch: false });
      if (!ir.ok) throw new Error(ir.error || "Warehouse INIT failed");
    }
    let acctDeltaB64 = "", engDeltaB64 = "";
    if (deltaRowsAccount.length) {
      const ra = await postAttempt({ type: "ENCODE_DELTA", table: "account_events", rows: deltaRowsAccount }, { deadlineAt, checkEpoch: false });
      if (!ra.ok) throw new Error(ra.error || "ENCODE_DELTA account failed during hydration");
      acctDeltaB64 = ra.data?.stripe_b64 || ra.data?.alndw_b64 || "";
    }
    if (deltaRowsEngagement.length) {
      const re = await postAttempt({ type: "ENCODE_DELTA", table: "engagement_events", rows: deltaRowsEngagement }, { deadlineAt, checkEpoch: false });
      if (!re.ok) throw new Error(re.error || "ENCODE_DELTA engagement failed during hydration");
      engDeltaB64 = re.data?.stripe_b64 || re.data?.alndw_b64 || "";
    }
    const hydratedCat = { ...catalog, account_delta_b64: acctDeltaB64, engagement_delta_b64: engDeltaB64 };
    const lr = await postAttempt({ type: "LOAD_CATALOG", resetEpoch, catalogRev, catalog: hydratedCat }, { deadlineAt, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev });
    if (!lr.ok) throw new Error(lr.error || "Warehouse LOAD_CATALOG failed");
    catalog = hydratedCat; hydratedStateRev = targetStateRev; workerReady = true;
    return lr.data;
  }

  async function runWithRecovery(deadlineAt, opFn, { allowRecovery = true, requireReady = true } = {}) {
    const startAbortEpoch = abortEpoch;
    let recoverySpawns = 0;
    for (;;) {
      remainingAttemptMs(deadlineAt);
      try {
        if (!worker || (requireReady && !workerReady)) await initAndHydrateOnce(deadlineAt);
        return await opFn(deadlineAt);
      } catch (e) {
        killWorker();
        if (abortEpoch !== startAbortEpoch || !allowRecovery || e?.noRetry || recoverySpawns >= maxRecoverySpawns || Date.now() >= deadlineAt) throw e;
        recoverySpawns++;
        onStatus?.(`Warehouse worker timeout/error; respawning (${recoverySpawns}/${maxRecoverySpawns})...`);
      }
    }
  }

  function enqueue(fn, { bypassAdmission = false } = {}) {
    if (admissionClosed && !bypassAdmission) return Promise.reject(Object.assign(new Error("Warehouse domain is quiescing/recovering"), { code: "ERR_DOMAIN_RECOVERING", noRetry: true }));
    const deadlineAt = Date.now() + totalDeadlineMs;
    const step = () => { remainingAttemptMs(deadlineAt); return fn(deadlineAt); };
    const work = queue.then(step, step);
    queue = work.catch(() => {});
    return raceDeadline(work, deadlineAt, "Warehouse queued operation");
  }

  const stageAndCommitCatalog = (deadlineAt, baseOverrides) => runWithRecovery(deadlineAt, async (dl) => {
    const candRev = catalogRev + 1, candCatalog = { ...catalog, ...baseOverrides };
    const r = await postAttempt({ type: "LOAD_CATALOG", resetEpoch, catalogRev: candRev, catalog: candCatalog }, { deadlineAt: dl, checkEpoch: false });
    if (!r.ok) throw Object.assign(new Error(r.error || "LOAD_CATALOG rejected candidate catalog"), { noRetry: true });
    if ((r.resetEpoch | 0) !== resetEpoch || (r.catalogRev | 0) !== candRev) throw new Error("Stale LOAD_CATALOG reply rejected");
    catalog = candCatalog; catalogRev = candRev; workerReady = true;
    return r.data;
  });

  function enforceOsCheckSync(op, meta = {}) {
    if (!osCheckOp) return null;
    const check = (r) => { if (r && r.ok === false) throw Object.assign(new Error(r.error || `ERR_CAP_DENIED: ${op}`), { noRetry: true }); };
    const res = osCheckOp(op, meta);
    return res && typeof res.then === "function" ? res.then(check) : (check(res), null);
  }
  const enforceOsCheck = async (op, meta = {}) => { const p = enforceOsCheckSync(op, meta); if (p) await p; };

  return {
    init: ({ usersBytes, accountBytes, engagementBytes }) => enqueue(async (dl) => {
      await enforceOsCheck("wh_bootstrap", { framedReadOnly });
      const st = await raceDeadline(store.read(), dl, "Warehouse init IDB read");
      hydratedStateRev = -1;
      catalog = { users_dim_b64: bytesToBase64(usersBytes), account_events_b64: bytesToBase64(accountBytes), engagement_events_b64: bytesToBase64(engagementBytes), account_delta_b64: "", engagement_delta_b64: "" };
      applyFilteredState(st);
      const res = await initAndHydrateOnce(dl);
      initialized = true;
      return res;
    }),
    loadPacks: ({ usersBytes = null, accountBytes = null, engagementBytes = null }) => {
      if (framedReadOnly) return Promise.reject(new Error("Framed read-only preview: loading optional Warehouse packs is disabled."));
      return enqueue(async (dl) => {
        await enforceOsCheck("wh_load_packs", { framedReadOnly });
        await reconcileFromStore(dl);
        const ov = {};
        if (usersBytes) ov.users_dim_b64 = bytesToBase64(usersBytes);
        if (accountBytes) ov.account_events_b64 = bytesToBase64(accountBytes);
        if (engagementBytes) ov.engagement_events_b64 = bytesToBase64(engagementBytes);
        return stageAndCommitCatalog(dl, ov);
      });
    },
    validateAndImportPack: (bytes) => {
      if (framedReadOnly) return Promise.reject(new Error("Framed read-only preview: importing .alndw packs is disabled."));
      return enqueue(async (dl) => {
        await enforceOsCheck("wh_import", { framedReadOnly, byteLength: bytes?.length || 0 });
        await reconcileFromStore(dl);
        const rawBytes = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
        const b64 = bytesToBase64(rawBytes);
        const val = await runWithRecovery(dl, async (d2) => {
          if (osTransfer) {
            const r = await osTransfer({
              src: "workbench", dst: "aliendw", chanOid: "o_ipc_dw", label: "alndw-import", bytes: rawBytes,
              stagePost: (xid, transferBuf) => postAttempt({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_IMPORT", transferBuf }, { deadlineAt: d2, checkEpoch: true, transfer: [transferBuf] }),
              releasePost: (xid) => postAttempt({ type: "IPC_RELEASE", xid }, { deadlineAt: d2, checkEpoch: true }),
              discardPost: (xid) => postAttempt({ type: "IPC_DISCARD", xid }, { deadlineAt: d2, checkEpoch: false }).catch(() => {}),
            });
            if (!r.ok) throw Object.assign(new Error(r.error || "Invalid ALNDW1 pack"), { noRetry: true });
            return r.data;
          }
          const txBuf = rawBytes.slice().buffer;
          const r = await postAttempt({ type: "VALIDATE_IMPORT", transferBuf: txBuf }, { deadlineAt: d2, checkEpoch: true, transfer: [txBuf] });
          if (!r.ok) throw Object.assign(new Error(r.error || "Invalid ALNDW1 pack"), { noRetry: true });
          return r.data;
        }, { allowRecovery: false });
        const field = pgCoreCall("wh_table_field", { table: String(val.table || "") }).field;
        if (!field) throw new Error(`Unsupported Warehouse table in import: ${val.table}`);
        return { validation: val, summary: await stageAndCommitCatalog(dl, { [field]: b64 }) };
      });
    },
    appendDeltaEvent: (table, row) => framedReadOnly ? Promise.resolve(null) : enqueue(async (dl) => {
      await enforceOsCheck("wh_delta_write", { table });
      await reconcileFromStore(dl);
      const res = await raceDeadline(store.appendAtomic(table, row, resetEpoch, MAX_DELTA_ROWS, dl), dl, "Warehouse delta append");
      applyFilteredState(res.state);
      if (!res.committed) return { deltaCount, resetEpoch, catalogRev, droppedByEpoch: true };
      await runWithRecovery(dl, async () => true);
      return { deltaCount, resetEpoch, catalogRev };
    }),
    resetDeltas: () => {
      if (framedReadOnly) return Promise.reject(new Error("Framed read-only preview: resetting Warehouse deltas is disabled."));
      return enqueue(async (dl) => {
        await enforceOsCheck("wh_reset", { framedReadOnly });
        const next = await raceDeadline(store.bumpEpochReset(dl), dl, "Warehouse reset epoch");
        applyFilteredState(next);
        bc?.postMessage({ type: "EPOCH_BUMP", resetEpoch });
        return runWithRecovery(dl, async (d2) => (await postAttempt({ type: "SUMMARY_FAST" }, { deadlineAt: d2, checkEpoch: true, checkRev: true })).data);
      });
    },
    queryAql: (aql, { callerDomain = "workbench" } = {}) => enqueue(async (dl) => {
      await enforceOsCheck("wh_query", { framedReadOnly, callerDomain });
      await reconcileFromStore(dl);
      return runWithRecovery(dl, async (d2) => {
        const p = enforceOsCheckSync("wh_query", { framedReadOnly, callerDomain });
        if (p) await p;
        const r = await postAttempt({ type: "QUERY_AQL", aql }, { deadlineAt: d2, checkEpoch: true, checkRev: true });
        return { ...r.data, ok: !!r.ok, error: r.error || r.data?.error || "", ms: r.ms };
      });
    }),
    summaryFast: () => enqueue(async (dl) => {
      await enforceOsCheck("wh_query", { framedReadOnly });
      await reconcileFromStore(dl);
      return runWithRecovery(dl, async (d2) => {
        const r = await postAttempt({ type: "SUMMARY_FAST" }, { deadlineAt: d2, checkEpoch: true, checkRev: true });
        if (!r.ok) throw new Error(r.error || "SUMMARY_FAST failed");
        return r.data;
      });
    }),
    extractMlSplit: ({ maxTrain = 240, maxVal = 140 } = {}) => enqueue(async (dl) => {
      await enforceOsCheck("wh_query", { framedReadOnly });
      await reconcileFromStore(dl);
      return runWithRecovery(dl, async (d2) => {
        const r = await postAttempt({ type: "EXTRACT_ML_SPLIT", maxTrain, maxVal }, { deadlineAt: d2, checkEpoch: true, checkRev: true });
        if (!r.ok) throw new Error(r.error || "EXTRACT_ML_SPLIT failed");
        return r.data;
      });
    }),
    async forceCrashAndRespawn({ onBeginCrash = null, onBeginRecovery = null, onFinishRespawn = null } = {}) {
      admissionClosed = true; abortEpoch++;
      killWorker("Warehouse domain crashed by supervisor", true);
      try {
        return await enqueue(async (dl) => {
          await onBeginCrash?.();
          killWorker("Warehouse domain quiescing", true);
          let summary = null, ok = false;
          try {
            await onBeginRecovery?.();
            if (initialized) {
              await reconcileFromStore(dl);
              catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
              catalogRev++; hydratedStateRev = -1;
              summary = await initAndHydrateOnce(dl);
            }
            ok = true;
          } finally { await onFinishRespawn?.(ok); }
          return { ok, initialized, workerGen, summary };
        }, { bypassAdmission: true });
      } finally { admissionClosed = false; }
    },
    getState: () => ({ workerGen, resetEpoch, hydratedStateRev, targetStateRev, catalogRev, deltaCount, hasDelta: deltaCount > 0, workerReady, initialized }),
    close() { admissionClosed = true; abortEpoch++; killWorker("Warehouse client closed", true); bc?.close(); },
  };
}

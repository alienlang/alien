// examples/alienpic/playground/web/playground_wh_client.mjs
// Host-side AlienDW Warehouse Worker coordinator implementing the converged v7.4 state machine:
//   - Atomic single-transaction IndexedDB store `alien_playground_wh_delta_v2` with monotonic
//     `resetEpoch`, `stateRev`, and `nextEventId` allocation (zero duplicate PKs across reloads/tabs!)
//   - Shared MAX_DELTA_ROWS = 1000 matching warehouse_wasm.aln wh_encode_delta limit
//   - Transactional catalog staging (failed imports roll back cleanly without poisoning live catalog)
//   - Reset immediately clears encoded host delta stripes so failed hydration recovery never resurrects deltas
//   - Advisory-only BroadcastChannel ("alienpic-wh-epoch-v2") triggering authoritative IDB reconciliation
//   - Submission-time 10 s deadline bounding queue waits, storage reads, AND per-attempt 5 s watchdog
//   - Separate workerReady flag + 3-tuple admission checks (workerGen, resetEpoch, catalogRev)

import { bytesToBase64 } from "./playground_packs.mjs";
import { createTrustedWorkerUrl } from "./playground_wasm_rt.mjs";

const WH_IDB_NAME = "alien_playground_wh_delta_v2";
const WH_IDB_STORE = "state";
export const MAX_DELTA_ROWS = 1000;

function defaultStoreState() {
  return { resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] };
}

function createMemDeltaStore() {
  let state = defaultStoreState();
  return {
    async read() { return structuredClone(state); },
    async appendAtomic(table, row, expectedEpoch, maxRows = MAX_DELTA_ROWS, deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) {
        const e = new Error("Warehouse delta append aborted: deadline exceeded before write");
        e.code = "WH_DEADLINE";
        throw e;
      }
      if ((state.resetEpoch | 0) !== (expectedEpoch | 0)) {
        return { committed: false, state: structuredClone(state) };
      }
      const nextId = (state.nextEventId || 900000) + 1;
      const tagged = { ...row, event_id: nextId, _epoch: state.resetEpoch | 0 };
      const key = table === "account_events" ? "accountDeltas" : "engagementDeltas";
      const filtered = (state[key] || []).filter((r) => (r._epoch | 0) === (state.resetEpoch | 0));
      state = {
        ...state,
        stateRev: (state.stateRev | 0) + 1,
        nextEventId: nextId,
        [key]: [...filtered, tagged].slice(-maxRows),
      };
      return { committed: true, state: structuredClone(state) };
    },
    async bumpEpochReset(deadlineAt = Infinity) {
      if (Date.now() >= deadlineAt) {
        const e = new Error("Warehouse reset aborted: deadline exceeded before write");
        e.code = "WH_DEADLINE";
        throw e;
      }
      state = {
        resetEpoch: (state.resetEpoch | 0) + 1,
        stateRev: (state.stateRev | 0) + 1,
        nextEventId: state.nextEventId || 900000,
        accountDeltas: [],
        engagementDeltas: [],
      };
      return structuredClone(state);
    },
  };
}

function createIdbDeltaStore() {
  if (typeof indexedDB === "undefined") return createMemDeltaStore();
  const openDb = () => new Promise((resolve, reject) => {
    const req = indexedDB.open(WH_IDB_NAME, 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains(WH_IDB_STORE)) {
        req.result.createObjectStore(WH_IDB_STORE);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
  return {
    async read() {
      try {
        const db = await openDb();
        return await new Promise((resolve, reject) => {
          const tx = db.transaction(WH_IDB_STORE, "readonly");
          const req = tx.objectStore(WH_IDB_STORE).get("wh_state");
          tx.oncomplete = () => {
            db.close();
            const cur = req.result;
            resolve(cur && typeof cur.resetEpoch === "number" ? cur : defaultStoreState());
          };
          tx.onerror = () => { db.close(); reject(tx.error); };
        });
      } catch {
        return defaultStoreState();
      }
    },
    // Single atomic readwrite transaction: check deadline + check epoch + allocate unique event_id + merge delta + bump stateRev!
    async appendAtomic(table, row, expectedEpoch, maxRows = MAX_DELTA_ROWS, deadlineAt = Infinity) {
      const db = await openDb();
      if (Date.now() >= deadlineAt) {
        db.close();
        const e = new Error("Warehouse delta append aborted: deadline exceeded before transaction");
        e.code = "WH_DEADLINE";
        throw e;
      }
      return new Promise((resolve, reject) => {
        const tx = db.transaction(WH_IDB_STORE, "readwrite");
        const st = tx.objectStore(WH_IDB_STORE);
        const getReq = st.get("wh_state");
        let outcome = { committed: false, state: defaultStoreState() };
        let abortedByDeadline = false;
        getReq.onsuccess = () => {
          if (Date.now() >= deadlineAt) {
            abortedByDeadline = true;
            tx.abort();
            return;
          }
          const cur = (getReq.result && typeof getReq.result.resetEpoch === "number")
            ? getReq.result
            : defaultStoreState();
          const curEpoch = cur.resetEpoch | 0;
          if (curEpoch !== (expectedEpoch | 0)) {
            outcome = { committed: false, state: cur };
            return;
          }
          const nextId = (cur.nextEventId || 900000) + 1;
          const key = table === "account_events" ? "accountDeltas" : "engagementDeltas";
          const existing = (cur[key] || []).filter((r) => (r._epoch | 0) === curEpoch);
          const next = {
            resetEpoch: curEpoch,
            stateRev: (cur.stateRev | 0) + 1,
            nextEventId: nextId,
            accountDeltas: key === "accountDeltas"
              ? [...existing, { ...row, event_id: nextId, _epoch: curEpoch }].slice(-maxRows)
              : (cur.accountDeltas || []).filter((r) => (r._epoch | 0) === curEpoch),
            engagementDeltas: key === "engagementDeltas"
              ? [...existing, { ...row, event_id: nextId, _epoch: curEpoch }].slice(-maxRows)
              : (cur.engagementDeltas || []).filter((r) => (r._epoch | 0) === curEpoch),
          };
          st.put(next, "wh_state");
          outcome = { committed: true, state: next };
        };
        tx.oncomplete = () => { db.close(); resolve(outcome); };
        tx.onabort = () => {
          db.close();
          const e = new Error(abortedByDeadline ? "Warehouse delta append aborted: deadline exceeded" : "Warehouse delta tx aborted");
          if (abortedByDeadline) e.code = "WH_DEADLINE";
          reject(e);
        };
        tx.onerror = () => { db.close(); reject(tx.error); };
      });
    },
    async bumpEpochReset(deadlineAt = Infinity) {
      const db = await openDb();
      if (Date.now() >= deadlineAt) {
        db.close();
        const e = new Error("Warehouse reset aborted: deadline exceeded before transaction");
        e.code = "WH_DEADLINE";
        throw e;
      }
      return new Promise((resolve, reject) => {
        const tx = db.transaction(WH_IDB_STORE, "readwrite");
        const st = tx.objectStore(WH_IDB_STORE);
        const getReq = st.get("wh_state");
        let next = { ...defaultStoreState(), resetEpoch: 2, stateRev: 1 };
        let abortedByDeadline = false;
        getReq.onsuccess = () => {
          if (Date.now() >= deadlineAt) {
            abortedByDeadline = true;
            tx.abort();
            return;
          }
          const cur = getReq.result;
          const curEpoch = (cur && typeof cur.resetEpoch === "number") ? (cur.resetEpoch | 0) : 1;
          const curRev = (cur && typeof cur.stateRev === "number") ? (cur.stateRev | 0) : 0;
          const curNextId = (cur && typeof cur.nextEventId === "number") ? cur.nextEventId : 900000;
          next = {
            resetEpoch: curEpoch + 1,
            stateRev: curRev + 1,
            nextEventId: curNextId,
            accountDeltas: [],
            engagementDeltas: [],
          };
          st.put(next, "wh_state");
        };
        tx.oncomplete = () => { db.close(); resolve(next); };
        tx.onabort = () => {
          db.close();
          const e = new Error(abortedByDeadline ? "Warehouse reset aborted: deadline exceeded" : "Warehouse reset tx aborted");
          if (abortedByDeadline) e.code = "WH_DEADLINE";
          reject(e);
        };
        tx.onerror = () => { db.close(); reject(tx.error); };
      });
    },
  };
}

/** Race any promise (queue wait or IndexedDB call) against an absolute deadline. */
function raceDeadline(promise, deadlineAt, label = "Warehouse operation") {
  const rem = deadlineAt - Date.now();
  if (rem <= 0) {
    const e = new Error(`${label}: 10 s deadline exceeded`);
    e.code = "WH_DEADLINE";
    return Promise.reject(e);
  }
  let t;
  const timeout = new Promise((_, reject) => {
    t = setTimeout(() => {
      const e = new Error(`${label}: 10 s deadline exceeded`);
      e.code = "WH_DEADLINE";
      reject(e);
    }, rem);
  });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(t));
}

/**
 * Create the host-side Warehouse coordinator with atomic epoch+stateRev fencing,
 * transactional catalog staging, 5 s watchdog, 10 s submission deadline, and 0..2 recoverySpawns.
 */
export function createWarehouseClient({
  wasmUrl = "./alienpic_warehouse.wasm",
  wasmModule = null,
  wasmBytes = null,
  framedReadOnly = false,
  deltaStore = null,
  createWorker = null,
  attemptTimeoutMs = 5000,
  totalDeadlineMs = 10000,
  maxRecoverySpawns = 2,
  onStatus = null,
  osCheckOp = null,
  osTransfer = null,
} = {}) {
  const store = deltaStore || (framedReadOnly ? createMemDeltaStore() : createIdbDeltaStore());
  let worker = null;
  let workerReady = false;
  let initialized = false;
  let admissionClosed = false;
  let abortEpoch = 0;
  let workerGen = 0;
  let resetEpoch = 1;
  let hydratedStateRev = -1;
  let targetStateRev = 0;
  let catalogRev = 0;
  let nextReqId = 1;
  const pending = new Map();
  let queue = Promise.resolve();
  let deltaCount = 0;
  let deltaRowsAccount = [];
  let deltaRowsEngagement = [];

  // Host-side authoritative last-acknowledged catalog snapshot (survives timeout respawns!)
  let catalog = {
    users_dim_b64: "",
    account_events_b64: "",
    engagement_events_b64: "",
    account_delta_b64: "",
    engagement_delta_b64: "",
  };

  let bc = null;
  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wh-epoch-v2");
    bc.onmessage = (ev) => {
      if (ev.data?.type === "EPOCH_BUMP") {
        // Advisory wake-up: mark workerReady = false so next op reconciles authoritative IDB state & rehydrates!
        workerReady = false;
      }
    };
  }

  function killWorker(reason = "Warehouse worker terminated", noRetry = false) {
    workerReady = false;
    if (worker) {
      try { worker.terminate(); } catch { /* ignore */ }
      worker = null;
    }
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
    workerGen++;
    const gen = workerGen;
    const w = createWorker
      ? createWorker(gen)
      : new Worker(createTrustedWorkerUrl("./playground_wh_worker.mjs", import.meta.url), { type: "module" });
    worker = w;

    w.onmessage = (ev) => {
      if (w !== worker) return;
      const msg = ev.data || {};
      const entry = pending.get(msg.id);
      if (!entry) return;
      if (
        Number(msg.workerGen || 0) !== entry.expectWorkerGen ||
        (entry.checkEpoch && Number(msg.resetEpoch || 0) !== entry.expectEpoch) ||
        (entry.checkRev && Number(msg.catalogRev || 0) !== entry.expectCatalogRev)
      ) {
        return; // Strictly discard stale replies (3-tuple admission check)
      }
      clearTimeout(entry.timer);
      pending.delete(msg.id);
      entry.resolve(msg);
    };

    w.onerror = (err) => {
      if (w !== worker) return;
      workerReady = false;
      for (const [, p] of pending) {
        clearTimeout(p.timer);
        p.reject(new Error(err?.message || "Warehouse worker crashed"));
      }
      pending.clear();
    };
    return gen;
  }

  function remainingAttemptMs(deadlineAt) {
    const rem = deadlineAt - Date.now();
    if (rem <= 0) {
      const e = new Error("Warehouse 10 s queued-query deadline exceeded");
      e.code = "WH_DEADLINE";
      throw e;
    }
    return Math.min(attemptTimeoutMs, rem);
  }

  function postAttempt(payload, { deadlineAt, checkEpoch = true, checkRev = false, expectEpoch = resetEpoch, expectCatalogRev = catalogRev, transfer = null } = {}) {
    if (!worker) spawnWorker();
    const timeoutMs = remainingAttemptMs(deadlineAt);
    const id = nextReqId++;
    const expectWorkerGen = workerGen;
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => {
        pending.delete(id);
        const err = new Error(`Warehouse operation ${payload.type} timed out after ${timeoutMs} ms`);
        err.code = "WH_TIMEOUT";
        reject(err);
      }, timeoutMs);
      pending.set(id, { resolve, reject, timer, expectWorkerGen, checkEpoch, checkRev, expectEpoch, expectCatalogRev });
      try {
        if (transfer && transfer.length > 0) worker.postMessage({ ...payload, id }, transfer);
        else worker.postMessage({ ...payload, id });
      } catch (e) {
        clearTimeout(timer);
        pending.delete(id);
        reject(e);
      }
    });
  }

  /** Reconcile host delta arrays with durable IndexedDB; hydratedStateRev only advances after LOAD_CATALOG ACK! */
  async function reconcileFromStore(deadlineAt) {
    const st = await raceDeadline(store.read(), deadlineAt, "Warehouse IndexedDB read");
    const persistedEpoch = st.resetEpoch | 0;
    const persistedRev = st.stateRev | 0;
    if (persistedEpoch !== resetEpoch || persistedRev !== hydratedStateRev) {
      const acct = (st.accountDeltas || []).filter((r) => (r._epoch | 0) === persistedEpoch).slice(-MAX_DELTA_ROWS);
      const eng = (st.engagementDeltas || []).filter((r) => (r._epoch | 0) === persistedEpoch).slice(-MAX_DELTA_ROWS);
      resetEpoch = persistedEpoch;
      targetStateRev = persistedRev;
      deltaRowsAccount = acct;
      deltaRowsEngagement = eng;
      deltaCount = acct.length + eng.length;
      catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
      catalogRev++;
      workerReady = false;
    }
    return st;
  }

  async function initAndHydrateOnce(deadlineAt) {
    if (!worker) {
      const gen = spawnWorker();
      const initRes = await postAttempt(
        { type: "INIT", workerGen: gen, resetEpoch, catalogRev, wasmUrl, wasmModule, wasmBytes },
        { deadlineAt, checkEpoch: false, checkRev: false },
      );
      if (!initRes.ok) throw new Error(initRes.error || "Warehouse INIT failed");
    }

    // Always derive BOTH tables' encoded delta stripes from the authoritative reconciled row arrays!
    let acctDeltaB64 = "";
    let engDeltaB64 = "";
    if (deltaRowsAccount.length > 0) {
      const ra = await postAttempt({ type: "ENCODE_DELTA", table: "account_events", rows: deltaRowsAccount }, { deadlineAt, checkEpoch: false });
      if (!ra.ok) throw new Error(ra.error || "ENCODE_DELTA account failed during hydration");
      acctDeltaB64 = ra.data?.stripe_b64 || ra.data?.alndw_b64 || "";
    }
    if (deltaRowsEngagement.length > 0) {
      const re = await postAttempt({ type: "ENCODE_DELTA", table: "engagement_events", rows: deltaRowsEngagement }, { deadlineAt, checkEpoch: false });
      if (!re.ok) throw new Error(re.error || "ENCODE_DELTA engagement failed during hydration");
      engDeltaB64 = re.data?.stripe_b64 || re.data?.alndw_b64 || "";
    }
    const hydratedCat = { ...catalog, account_delta_b64: acctDeltaB64, engagement_delta_b64: engDeltaB64 };
    const loadRes = await postAttempt(
      { type: "LOAD_CATALOG", resetEpoch, catalogRev, catalog: hydratedCat },
      { deadlineAt, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev },
    );
    if (!loadRes.ok) throw new Error(loadRes.error || "Warehouse LOAD_CATALOG failed");
    catalog = hydratedCat;
    hydratedStateRev = targetStateRev;
    workerReady = true;
    return loadRes.data;
  }

  /** Run a worker operation under submission-time 10 s deadline, 5 s watchdog, and 0..2 recoverySpawns. */
  async function runWithRecovery(deadlineAt, opFn, { allowRecovery = true, requireReady = true } = {}) {
    const startAbortEpoch = abortEpoch;
    let recoverySpawns = 0;
    while (true) {
      remainingAttemptMs(deadlineAt);
      try {
        if (!worker || (requireReady && !workerReady)) {
          await initAndHydrateOnce(deadlineAt);
        }
        return await opFn(deadlineAt);
      } catch (e) {
        killWorker();
        if (abortEpoch !== startAbortEpoch || !allowRecovery || e?.noRetry || recoverySpawns >= maxRecoverySpawns || Date.now() >= deadlineAt) {
          throw e;
        }
        recoverySpawns++;
        onStatus?.(`Warehouse worker timeout/error; respawning (${recoverySpawns}/${maxRecoverySpawns})...`);
      }
    }
  }

  // Capture submission deadline IMMEDIATELY and race BOTH queue wait and execution against it!
  function enqueue(fn, { bypassAdmission = false } = {}) {
    if (admissionClosed && !bypassAdmission) {
      return Promise.reject(Object.assign(new Error("Warehouse domain is quiescing/recovering"), { code: "ERR_DOMAIN_RECOVERING", noRetry: true }));
    }
    const deadlineAt = Date.now() + totalDeadlineMs;
    const work = queue.then(() => {
      remainingAttemptMs(deadlineAt);
      return fn(deadlineAt);
    }, () => {
      remainingAttemptMs(deadlineAt);
      return fn(deadlineAt);
    });
    queue = work.catch(() => {});
    return raceDeadline(work, deadlineAt, "Warehouse queued operation");
  }

  /** Stage a candidate base-pack change in the worker (preserving hydrated deltas!) and commit ONLY after LOAD_CATALOG ACKs ok. */
  async function stageAndCommitCatalog(deadlineAt, baseOverrides) {
    const summary = await runWithRecovery(deadlineAt, async (dl) => {
      const candRev = catalogRev + 1;
      const candCatalog = { ...catalog, ...baseOverrides };
      const r = await postAttempt(
        { type: "LOAD_CATALOG", resetEpoch, catalogRev: candRev, catalog: candCatalog },
        { deadlineAt: dl, checkEpoch: false, checkRev: false },
      );
      if (!r.ok) {
        const err = new Error(r.error || "LOAD_CATALOG rejected candidate catalog");
        err.noRetry = true;
        throw err;
      }
      if ((r.resetEpoch | 0) !== resetEpoch || (r.catalogRev | 0) !== candRev) {
        throw new Error("Stale LOAD_CATALOG reply rejected");
      }
      catalog = candCatalog;
      catalogRev = candRev;
      workerReady = true;
      return r.data;
    }, { allowRecovery: true, requireReady: true });
    return summary;
  }

  function enforceOsCheckSync(op, meta = {}) {
    if (!osCheckOp) return null;
    const res = osCheckOp(op, meta);
    if (res && typeof res.then === "function") {
      return res.then((r) => {
        if (r && r.ok === false) {
          const e = new Error(r.error || `ERR_CAP_DENIED: ${op}`);
          e.noRetry = true;
          throw e;
        }
      });
    }
    if (res && res.ok === false) {
      const e = new Error(res.error || `ERR_CAP_DENIED: ${op}`);
      e.noRetry = true;
      throw e;
    }
    return null;
  }

  async function enforceOsCheck(op, meta = {}) {
    const p = enforceOsCheckSync(op, meta);
    if (p) await p;
  }

  async function init({ usersBytes, accountBytes, engagementBytes }) {
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_bootstrap", { framedReadOnly });
      const st = await raceDeadline(store.read(), deadlineAt, "Warehouse init IDB read");
      resetEpoch = st.resetEpoch | 0;
      targetStateRev = st.stateRev | 0;
      hydratedStateRev = -1;
      deltaRowsAccount = (st.accountDeltas || []).filter((r) => (r._epoch | 0) === resetEpoch).slice(-MAX_DELTA_ROWS);
      deltaRowsEngagement = (st.engagementDeltas || []).filter((r) => (r._epoch | 0) === resetEpoch).slice(-MAX_DELTA_ROWS);
      deltaCount = deltaRowsAccount.length + deltaRowsEngagement.length;
      catalog = {
        users_dim_b64: bytesToBase64(usersBytes),
        account_events_b64: bytesToBase64(accountBytes),
        engagement_events_b64: bytesToBase64(engagementBytes),
        account_delta_b64: "",
        engagement_delta_b64: "",
      };
      catalogRev++;
      const res = await initAndHydrateOnce(deadlineAt);
      initialized = true;
      return res;
    });
  }

  async function loadPacks({ usersBytes = null, accountBytes = null, engagementBytes = null }) {
    if (framedReadOnly) throw new Error("Framed read-only preview: loading optional Warehouse packs is disabled.");
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_load_packs", { framedReadOnly });
      await reconcileFromStore(deadlineAt);
      const baseOverrides = {};
      if (usersBytes) baseOverrides.users_dim_b64 = bytesToBase64(usersBytes);
      if (accountBytes) baseOverrides.account_events_b64 = bytesToBase64(accountBytes);
      if (engagementBytes) baseOverrides.engagement_events_b64 = bytesToBase64(engagementBytes);
      return stageAndCommitCatalog(deadlineAt, baseOverrides);
    });
  }

  async function validateAndImportPack(bytes) {
    if (framedReadOnly) throw new Error("Framed read-only preview: importing .alndw packs is disabled.");
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_import", { framedReadOnly, byteLength: bytes?.length || 0 });
      await reconcileFromStore(deadlineAt);
      // Retain immutable base64 copy BEFORE any linear buffer transfer so staging cannot see a detached buffer!
      const rawBytes = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
      const b64 = bytesToBase64(rawBytes);
      const val = await runWithRecovery(deadlineAt, async (dl) => {
        if (osTransfer) {
          const r = await osTransfer({
            src: "workbench",
            dst: "aliendw",
            chanOid: "o_ipc_dw",
            label: "alndw-import",
            bytes: rawBytes,
            stagePost: (xid, transferBuf) =>
              postAttempt({ type: "STAGE_TRANSFER", xid, op: "VALIDATE_IMPORT", transferBuf }, { deadlineAt: dl, checkEpoch: true, transfer: [transferBuf] }),
            releasePost: (xid) =>
              postAttempt({ type: "IPC_RELEASE", xid }, { deadlineAt: dl, checkEpoch: true }),
            discardPost: (xid) =>
              postAttempt({ type: "IPC_DISCARD", xid }, { deadlineAt: dl, checkEpoch: false }).catch(() => {}),
          });
          if (!r.ok) {
            const e = new Error(r.error || "Invalid ALNDW1 pack");
            e.noRetry = true;
            throw e;
          }
          return r.data;
        }
        const txBuf = rawBytes.slice().buffer;
        const r = await postAttempt({ type: "VALIDATE_IMPORT", transferBuf: txBuf }, { deadlineAt: dl, checkEpoch: true, transfer: [txBuf] });
        if (!r.ok) {
          const e = new Error(r.error || "Invalid ALNDW1 pack");
          e.noRetry = true;
          throw e;
        }
        return r.data;
      }, { allowRecovery: false });
      const baseOverrides = {};
      if (val.table === "users_dim") baseOverrides.users_dim_b64 = b64;
      else if (val.table === "account_events") baseOverrides.account_events_b64 = b64;
      else if (val.table === "engagement_events") baseOverrides.engagement_events_b64 = b64;
      else throw new Error(`Unsupported Warehouse table in import: ${val.table}`);
      const summary = await stageAndCommitCatalog(deadlineAt, baseOverrides);
      return { validation: val, summary };
    });
  }

  async function appendDeltaEvent(table, row) {
    if (framedReadOnly) return null;
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_delta_write", { table });
      await reconcileFromStore(deadlineAt);
      const res = await raceDeadline(store.appendAtomic(table, row, resetEpoch, MAX_DELTA_ROWS, deadlineAt), deadlineAt, "Warehouse delta append");
      const curEpoch = res.state.resetEpoch | 0;
      const nextAcct = (res.state.accountDeltas || []).filter((r) => (r._epoch | 0) === curEpoch).slice(-MAX_DELTA_ROWS);
      const nextEng = (res.state.engagementDeltas || []).filter((r) => (r._epoch | 0) === curEpoch).slice(-MAX_DELTA_ROWS);
      resetEpoch = curEpoch;
      targetStateRev = res.state.stateRev | 0;
      deltaRowsAccount = nextAcct;
      deltaRowsEngagement = nextEng;
      deltaCount = nextAcct.length + nextEng.length;
      // Clear cached stripes & mark workerReady = false so hydration re-encodes BOTH tables atomically
      // and ONLY advances hydratedStateRev once LOAD_CATALOG ACKs ok!
      catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
      catalogRev++;
      workerReady = false;
      if (!res.committed) {
        return { deltaCount, resetEpoch, catalogRev, droppedByEpoch: true };
      }
      await runWithRecovery(deadlineAt, async () => true);
      return { deltaCount, resetEpoch, catalogRev };
    });
  }

  async function resetDeltas() {
    if (framedReadOnly) throw new Error("Framed read-only preview: resetting Warehouse deltas is disabled.");
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_reset", { framedReadOnly });
      const next = await raceDeadline(store.bumpEpochReset(deadlineAt), deadlineAt, "Warehouse reset epoch");
      resetEpoch = next.resetEpoch | 0;
      targetStateRev = next.stateRev | 0;
      deltaRowsAccount = [];
      deltaRowsEngagement = [];
      deltaCount = 0;
      catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
      catalogRev++;
      workerReady = false;
      bc?.postMessage({ type: "EPOCH_BUMP", resetEpoch });
      return runWithRecovery(deadlineAt, async (dl) => {
        return (await postAttempt(
          { type: "SUMMARY_FAST" },
          { deadlineAt: dl, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev },
        )).data;
      });
    });
  }

  async function queryAql(aql, { callerDomain = "workbench" } = {}) {
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_query", { framedReadOnly, callerDomain });
      await reconcileFromStore(deadlineAt);
      return runWithRecovery(deadlineAt, async (dl) => {
        // Re-authorize synchronously right before postAttempt (no microtask yield when osCheckOp is synchronous!)
        const maybeP = enforceOsCheckSync("wh_query", { framedReadOnly, callerDomain });
        if (maybeP) await maybeP;
        const r = await postAttempt(
          { type: "QUERY_AQL", aql },
          { deadlineAt: dl, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev },
        );
        return { ...r.data, ok: !!r.ok, error: r.error || r.data?.error || "", ms: r.ms };
      });
    });
  }

  async function summaryFast() {
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_query", { framedReadOnly });
      await reconcileFromStore(deadlineAt);
      return runWithRecovery(deadlineAt, async (dl) => {
        const r = await postAttempt(
          { type: "SUMMARY_FAST" },
          { deadlineAt: dl, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev },
        );
        if (!r.ok) throw new Error(r.error || "SUMMARY_FAST failed");
        return r.data;
      });
    });
  }

  async function extractMlSplit({ maxTrain = 240, maxVal = 140 } = {}) {
    return enqueue(async (deadlineAt) => {
      await enforceOsCheck("wh_query", { framedReadOnly });
      await reconcileFromStore(deadlineAt);
      return runWithRecovery(deadlineAt, async (dl) => {
        const r = await postAttempt(
          { type: "EXTRACT_ML_SPLIT", maxTrain, maxVal },
          { deadlineAt: dl, checkEpoch: true, checkRev: true, expectEpoch: resetEpoch, expectCatalogRev: catalogRev },
        );
        if (!r.ok) throw new Error(r.error || "EXTRACT_ML_SPLIT failed");
        return r.data;
      });
    });
  }

  /**
   * Serialized AlienOS crash & supervisor respawn: closes admission and aborts in-flight retries
   * BEFORE taking the exclusive queue (preventing self-deadlock), kills concrete Worker, and
   * preserves both lazy unopened state AND last-ACKed local .alndw imports across crash recovery.
   */
  async function forceCrashAndRespawn({ onBeginCrash = null, onBeginRecovery = null, onFinishRespawn = null } = {}) {
    admissionClosed = true;
    abortEpoch++;
    killWorker("Warehouse domain crashed by supervisor", true);
    try {
      return await enqueue(async (deadlineAt) => {
        await onBeginCrash?.();
        killWorker("Warehouse domain quiescing", true);
        let summary = null;
        let ok = false;
        try {
          await onBeginRecovery?.();
          if (initialized) {
            await reconcileFromStore(deadlineAt);
            catalog = { ...catalog, account_delta_b64: "", engagement_delta_b64: "" };
            catalogRev++;
            hydratedStateRev = -1;
            summary = await initAndHydrateOnce(deadlineAt);
          }
          ok = true;
        } finally {
          await onFinishRespawn?.(ok);
        }
        return { ok, initialized, workerGen, summary };
      }, { bypassAdmission: true });
    } finally {
      admissionClosed = false;
    }
  }

  function close() {
    admissionClosed = true;
    abortEpoch++;
    killWorker("Warehouse client closed", true);
    bc?.close();
  }

  return {
    init,
    loadPacks,
    validateAndImportPack,
    appendDeltaEvent,
    resetDeltas,
    queryAql,
    summaryFast,
    extractMlSplit,
    forceCrashAndRespawn,
    getState: () => ({ workerGen, resetEpoch, hydratedStateRev, targetStateRev, catalogRev, deltaCount, hasDelta: deltaCount > 0, workerReady, initialized }),
    close,
  };
}

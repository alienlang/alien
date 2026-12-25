// examples/alienpic/playground/web/playground_wh_client.mjs
// Thin browser IDB/Worker/Watchdog coordinator for AlienDW over Pure-Alien pg_wh_app_core.aln.

import { bytesToBase64, createWorkerRpc, openKv, spawnWorkerRpc } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

export const MAX_DELTA_ROWS = 1000;
const NO_DELTAS = { account_delta_b64: "", engagement_delta_b64: "" };
const NO_STRIPES = { users_dim_b64: "", account_events_b64: "", engagement_events_b64: "", ...NO_DELTAS };
const STRIPES = { usersBytes: "users_dim_b64", accountBytes: "account_events_b64", engagementBytes: "engagement_events_b64" };
/** Catalog fields of the given raw packs ({usersBytes, accountBytes, engagementBytes}; absent ones are left out). */
const stripesOf = (packs) => Object.fromEntries(Object.entries(STRIPES).filter(([k]) => packs[k])
  .map(([k, field]) => [field, bytesToBase64(packs[k])]));
const deadlineErr = (msg) => Object.assign(new Error(msg), { code: "WH_DEADLINE" });
const noRetryErr = (msg) => Object.assign(new Error(msg), { noRetry: true });

/** Epoch-fenced Warehouse delta store (Pure-Alien state machine); a write past its deadline never lands. */
function createDeltaStore(mem) {
  const tx = openKv("alien_playground_wh_delta_v2", "state", mem);
  const stateOf = (s) => (typeof s?.resetEpoch === "number" ? s
    : { resetEpoch: 1, stateRev: 0, nextEventId: 900000, accountDeltas: [], engagementDeltas: [] });
  const mutate = (op, params, dl, label) => tx("readwrite", (s, ret) => s.get("wh_state", (cur) => {
    if (Date.now() >= dl) throw deadlineErr(`${label} aborted: deadline exceeded`);
    const r = pgCoreCall(op, { state: stateOf(cur), ...params }, 262144);
    if (!r?.ok || !r.state) throw new Error(r?.error || `${op} failed`);
    if (r.committed !== false) s.put("wh_state", r.state);
    ret(r);
  }));
  return {
    read: () => tx("readonly", (s, ret) => s.get("wh_state", (v) => ret(stateOf(v)))).catch(() => stateOf(null)),
    appendAtomic: (table, row, expectedEpoch, maxRows = MAX_DELTA_ROWS, dl = Infinity) =>
      mutate("wh_delta_append", { table, row, expectedEpoch, maxRows }, dl, "Warehouse delta append"),
    bumpEpochReset: async (dl = Infinity) => (await mutate("wh_delta_reset", {}, dl, "Warehouse reset")).state,
  };
}

function raceDeadline(promise, dl, label = "Warehouse operation") {
  const rem = dl - Date.now();
  if (rem <= 0) return Promise.reject(deadlineErr(`${label}: 10 s deadline exceeded`));
  let t; const timeout = new Promise((_, rej) => { t = setTimeout(() => rej(deadlineErr(`${label}: 10 s deadline exceeded`)), rem); });
  return Promise.race([promise, timeout]).finally(() => clearTimeout(t));
}

function createWhWorkerController(st, cfg) {
  const killWorker = (why, props) => { st.workerReady = false; st.rpc?.terminate(why, props); st.rpc = null; };
  /** Pure-Alien fence check of a reply against its call's worker gen, reset epoch, and catalog revision. */
  const admit = (m, entry) => pgCoreCall("wh_admit_reply", { entry, msg: { workerGen: Number(m.workerGen || 0),
    resetEpoch: Number(m.resetEpoch || 0), catalogRev: Number(m.catalogRev || 0) } }).admit;
  function spawnWorker() {
    killWorker();
    const gen = ++st.workerGen;
    st.rpc = cfg.createWorker ? createWorkerRpc(cfg.createWorker(gen), admit)
      : spawnWorkerRpc("./playground_wh_worker.mjs", admit);
    return gen;
  }
  const remainingAttemptMs = (dl) => {
    const rem = dl - Date.now();
    if (rem <= 0) throw deadlineErr("Warehouse 10 s queued-query deadline exceeded");
    return Math.min(cfg.attemptTimeoutMs, rem);
  };
  /** One Worker call bounded by the attempt timeout and the deadline dl (posted in the caller's turn). */
  async function post(dl, payload, { checkEpoch = true, checkRev = false, transfer = [] } = {}) {
    const timeoutMs = remainingAttemptMs(dl);
    if (!st.rpc) spawnWorker();
    const ctx = { expectWorkerGen: st.workerGen, checkEpoch, checkRev, expectEpoch: st.resetEpoch,
      expectCatalogRev: st.catalogRev };
    return st.rpc.call(payload, transfer, { ctx, timeoutMs, timeoutCode: "WH_TIMEOUT" });
  }
  function applyFilteredState(s) {
    const f = pgCoreCall("wh_delta_filter", { state: s, maxRows: MAX_DELTA_ROWS }, 262144);
    if (!f?.ok) throw new Error(f?.error || "wh_delta_filter failed");
    Object.assign(st, { resetEpoch: f.resetEpoch, targetStateRev: f.stateRev, deltaRowsAccount: f.accountDeltas,
      deltaRowsEngagement: f.engagementDeltas, deltaCount: f.deltaCount, workerReady: false });
    st.catalog = { ...st.catalog, ...NO_DELTAS };
    st.catalogRev++;
  }
  async function reconcileFromStore(dl) {
    const s = await raceDeadline(st.store.read(), dl, "Warehouse IndexedDB read");
    if ((s.resetEpoch | 0) !== st.resetEpoch || (s.stateRev | 0) !== st.hydratedStateRev) applyFilteredState(s);
  }
  async function encodeDeltaStripe(table, rows, dl) {
    if (!rows.length) return "";
    const r = await post(dl, { type: "ENCODE_DELTA", table, rows }, { checkEpoch: false });
    if (!r.ok) throw new Error(r.error || `ENCODE_DELTA ${table} failed during hydration`);
    return r.data?.stripe_b64 || r.data?.alndw_b64 || "";
  }
  const loadCatalog = (dl, catalogRev, catalog, fences) =>
    post(dl, { type: "LOAD_CATALOG", resetEpoch: st.resetEpoch, catalogRev, catalog }, fences);
  async function initAndHydrateOnce(dl) {
    if (!st.rpc || st.rpc.isDead()) {
      const ir = await post(dl, { type: "INIT", workerGen: spawnWorker(), resetEpoch: st.resetEpoch,
        catalogRev: st.catalogRev, ...cfg.wasm }, { checkEpoch: false });
      if (!ir.ok) throw new Error(ir.error || "Warehouse INIT failed");
    }
    const catalog = { ...st.catalog,
      account_delta_b64: await encodeDeltaStripe("account_events", st.deltaRowsAccount, dl),
      engagement_delta_b64: await encodeDeltaStripe("engagement_events", st.deltaRowsEngagement, dl) };
    const lr = await loadCatalog(dl, st.catalogRev, catalog, { checkRev: true });
    if (!lr.ok) throw new Error(lr.error || "Warehouse LOAD_CATALOG failed");
    Object.assign(st, { catalog, hydratedStateRev: st.targetStateRev, workerReady: true });
    return lr.data;
  }
  async function runWithRecovery(dl, opFn, { allowRecovery = true } = {}) {
    const startAbort = st.abortEpoch;
    for (let spawns = 0; ;) {
      remainingAttemptMs(dl);
      try {
        if (!st.workerReady || !st.rpc || st.rpc.isDead()) await initAndHydrateOnce(dl);
        return await opFn(dl);
      } catch (e) {
        killWorker();
        if (st.abortEpoch !== startAbort || !allowRecovery || e?.noRetry || spawns >= cfg.maxRecoverySpawns || Date.now() >= dl) throw e;
        spawns++; cfg.onStatus?.(`Warehouse worker timeout/error; respawning (${spawns}/${cfg.maxRecoverySpawns})...`);
      }
    }
  }
  function enqueue(fn, { bypassAdmission = false } = {}) {
    if (st.admissionClosed && !bypassAdmission) {
      const closed = noRetryErr("Warehouse domain is quiescing/recovering");
      return Promise.reject(Object.assign(closed, { code: "ERR_DOMAIN_RECOVERING" }));
    }
    const dl = Date.now() + cfg.totalDeadlineMs, step = () => { remainingAttemptMs(dl); return fn(dl); };
    const work = st.queue.then(step, step); st.queue = work.catch(() => {});
    return raceDeadline(work, dl, "Warehouse queued operation");
  }
  const stageAndCommitCatalog = (dl, ov) => runWithRecovery(dl, async (d2) => {
    const catalogRev = st.catalogRev + 1, catalog = { ...st.catalog, ...ov };
    const r = await loadCatalog(d2, catalogRev, catalog, { checkEpoch: false });
    if (!r.ok) throw noRetryErr(r.error || "LOAD_CATALOG rejected candidate catalog");
    if ((r.resetEpoch | 0) !== st.resetEpoch || (r.catalogRev | 0) !== catalogRev) throw new Error("Stale LOAD_CATALOG reply rejected");
    Object.assign(st, { catalog, catalogRev, workerReady: true });
    return r.data;
  });
  return { killWorker, post, applyFilteredState, reconcileFromStore, initAndHydrateOnce, runWithRecovery, enqueue,
    stageAndCommitCatalog };
}

export function createWarehouseClient({
  wasmUrl = "./alienpic_warehouse.wasm", wasmModule = null, wasmBytes = null,
  framedReadOnly = false, deltaStore = null, createWorker = null,
  attemptTimeoutMs = 5000, totalDeadlineMs = 10000, maxRecoverySpawns = 2,
  onStatus = null, osCheckOp = null, osTransfer = null,
} = {}) {
  const st = {
    store: deltaStore || createDeltaStore(framedReadOnly), rpc: null, workerReady: false, initialized: false,
    admissionClosed: false, abortEpoch: 0, workerGen: 0, resetEpoch: 1, hydratedStateRev: -1, targetStateRev: 0,
    catalogRev: 0, queue: Promise.resolve(), deltaCount: 0, deltaRowsAccount: [], deltaRowsEngagement: [], bc: null,
    catalog: NO_STRIPES,
  };
  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    st.bc = new BroadcastChannel("alienpic-wh-epoch-v2");
    st.bc.onmessage = (ev) => { if (ev.data?.type === "EPOCH_BUMP") st.workerReady = false; };
  }
  const ctrl = createWhWorkerController(st, { wasm: { wasmUrl, wasmModule, wasmBytes }, createWorker, attemptTimeoutMs,
    totalDeadlineMs, maxRecoverySpawns, onStatus });
  /** AlienOS capability check of op: a synchronous gate settles in this turn (null), else a Promise to await. */
  const osCheck = (op, meta = {}) => {
    const chk = (r) => { if (r?.ok === false) throw noRetryErr(r.error || `ERR_CAP_DENIED: ${op}`); };
    const res = osCheckOp?.(op, meta);
    return typeof res?.then === "function" ? res.then(chk) : (chk(res), null);
  };
  /** Queue fn(dl) behind the capability check of op; sync also reconciles the persisted deltas first. */
  const gated = (op, meta, fn, sync = true) => ctrl.enqueue(async (dl) => {
    await osCheck(op, meta);
    if (sync) await ctrl.reconcileFromStore(dl);
    return fn(dl);
  });
  const mutating = (verb, ...a) => (framedReadOnly
    ? Promise.reject(new Error(`Framed read-only preview: ${verb} is disabled.`)) : gated(...a));
  const query = (payload, callerDomain, wrap) => {
    const meta = { framedReadOnly, callerDomain };
    return gated("wh_query", meta, (dl) => ctrl.runWithRecovery(dl, async (d2) => {
      const p = wrap ? osCheck("wh_query", meta) : null; // a synchronous re-check never yields before the post
      if (p) await p;
      const r = await ctrl.post(d2, payload, { checkRev: true });
      if (wrap) return { ...r.data, ok: !!r.ok, error: r.error || r.data?.error || "", ms: r.ms };
      if (!r.ok) throw new Error(r.error || `${payload.type} failed`);
      return r.data;
    }));
  };
  /** Validate raw ALNDW1 bytes in the Worker (over AlienOS linear IPC when osTransfer is wired). */
  const validatePack = async (dl, bytes) => {
    const buf = (transferBuf) => ({ transfer: [transferBuf] }), copy = osTransfer ? null : bytes.slice().buffer;
    const r = await (osTransfer ? osTransfer({ src: "workbench", dst: "aliendw", chanOid: "o_ipc_dw", label: "alndw-import", bytes,
      stagePost: (xid, b) => ctrl.post(dl, { type: "STAGE_TRANSFER", xid, op: "VALIDATE_IMPORT", transferBuf: b }, buf(b)),
      releasePost: (xid) => ctrl.post(dl, { type: "IPC_RELEASE", xid }),
      discardPost: (xid) => ctrl.post(dl, { type: "IPC_DISCARD", xid }, { checkEpoch: false }).catch(() => {}),
    }) : ctrl.post(dl, { type: "VALIDATE_IMPORT", transferBuf: copy }, buf(copy)));
    if (!r.ok) throw noRetryErr(r.error || "Invalid ALNDW1 pack");
    return r.data;
  };

  return {
    init: (packs) => gated("wh_bootstrap", { framedReadOnly }, async (dl) => {
      const s = await raceDeadline(st.store.read(), dl, "Warehouse init IDB read");
      st.hydratedStateRev = -1;
      st.catalog = { ...NO_STRIPES, ...stripesOf(packs) };
      ctrl.applyFilteredState(s);
      const res = await ctrl.initAndHydrateOnce(dl); st.initialized = true; return res;
    }, false),
    loadPacks: (packs) => mutating("loading optional Warehouse packs", "wh_load_packs", { framedReadOnly },
      (dl) => ctrl.stageAndCommitCatalog(dl, stripesOf(packs))),
    validateAndImportPack: (bytes) => mutating("importing .alndw packs", "wh_import",
      { framedReadOnly, byteLength: bytes?.length || 0 }, async (dl) => {
        const raw = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0), b64 = bytesToBase64(raw);
        const validation = await ctrl.runWithRecovery(dl, (d2) => validatePack(d2, raw), { allowRecovery: false });
        const field = pgCoreCall("wh_table_field", { table: String(validation.table || "") }).field;
        if (!field) throw new Error(`Unsupported Warehouse table in import: ${validation.table}`);
        return { validation, summary: await ctrl.stageAndCommitCatalog(dl, { [field]: b64 }) };
      }),
    appendDeltaEvent: async (table, row) => (framedReadOnly ? null : gated("wh_delta_write", { table }, async (dl) => {
      const res = await raceDeadline(st.store.appendAtomic(table, row, st.resetEpoch, MAX_DELTA_ROWS, dl), dl, "Warehouse delta append");
      ctrl.applyFilteredState(res.state);
      if (res.committed) await ctrl.runWithRecovery(dl, async () => true);
      return { deltaCount: st.deltaCount, resetEpoch: st.resetEpoch, catalogRev: st.catalogRev,
        ...(res.committed ? {} : { droppedByEpoch: true }) };
    })),
    resetDeltas: () => mutating("resetting Warehouse deltas", "wh_reset", { framedReadOnly }, async (dl) => {
      ctrl.applyFilteredState(await raceDeadline(st.store.bumpEpochReset(dl), dl, "Warehouse reset epoch"));
      st.bc?.postMessage({ type: "EPOCH_BUMP", resetEpoch: st.resetEpoch });
      return ctrl.runWithRecovery(dl, async (d2) => (await ctrl.post(d2, { type: "SUMMARY_FAST" }, { checkRev: true })).data);
    }, false),
    queryAql: (aql, { callerDomain = "workbench" } = {}) => query({ type: "QUERY_AQL", aql }, callerDomain, true),
    summaryFast: () => query({ type: "SUMMARY_FAST" }, "workbench", false),
    extractMlSplit: ({ maxTrain = 240, maxVal = 140 } = {}) =>
      query({ type: "EXTRACT_ML_SPLIT", maxTrain, maxVal }, "workbench", false),
    async forceCrashAndRespawn() {
      st.admissionClosed = true; st.abortEpoch++;
      ctrl.killWorker("Warehouse domain crashed by supervisor", { noRetry: true });
      try {
        return await ctrl.enqueue(async (dl) => {
          ctrl.killWorker("Warehouse domain quiescing", { noRetry: true });
          let summary = null;
          if (st.initialized) {
            await ctrl.reconcileFromStore(dl);
            st.catalog = { ...st.catalog, ...NO_DELTAS }; st.catalogRev++; st.hydratedStateRev = -1;
            summary = await ctrl.initAndHydrateOnce(dl);
          }
          return { ok: true, initialized: st.initialized, workerGen: st.workerGen, summary };
        }, { bypassAdmission: true });
      } finally { st.admissionClosed = false; }
    },
    getState: () => ({ workerGen: st.workerGen, resetEpoch: st.resetEpoch, hydratedStateRev: st.hydratedStateRev, targetStateRev: st.targetStateRev, catalogRev: st.catalogRev, deltaCount: st.deltaCount, hasDelta: st.deltaCount > 0, workerReady: Boolean(st.workerReady && st.rpc && !st.rpc.isDead()), initialized: st.initialized }),
    close() {
      st.admissionClosed = true; st.abortEpoch++;
      ctrl.killWorker("Warehouse client closed", { noRetry: true }); st.bc?.close();
    },
  };
}

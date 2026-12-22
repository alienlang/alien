// examples/alienpic/playground/web/playground_wh_worker.mjs
// Thin ES-module Web Worker hosting alienpic_warehouse.wasm with 3-tuple fencing & 2-phase linear IPC.

import { attachWorkerLoop, bytesToBase64, initWorkerWasmCaller, rawTransferBytes } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), stagedTransfers = new Map();
const ALLOWED_FIELDS = new Set(["users_dim_b64", "account_events_b64", "engagement_events_b64", "account_delta_b64", "engagement_delta_b64"]);
let wasmCaller = null, workerGen = 0, resetEpoch = 0, catalogRev = 0;
let catalog = { users_dim_b64: "", account_events_b64: "", engagement_events_b64: "", account_delta_b64: "", engagement_delta_b64: "" };

const callWasm = (fn, bytes, initCap = 524288) => { if (!wasmCaller) throw new Error("Warehouse Wasm not initialized"); return wasmCaller.callJson(fn, bytes, { initCap }); };
const callJsonObj = (fn, obj, initCap = 524288) => callWasm(fn, TE.encode(JSON.stringify(obj)), initCap);
const reply = (id, type, t0, extra) => ({ id, type, workerGen, resetEpoch, catalogRev, ms: performance.now() - t0, ...extra });

function applyCatalog(cand, nextEp, nextRev, id, type, t0) {
  const sum = callJsonObj("wh_summary_fast", cand);
  if (!sum.ok) return reply(id, type, t0, { ok: false, data: sum, error: sum.error || "LOAD_CATALOG rejected" });
  resetEpoch = Number(nextEp || 0); catalogRev = Number(nextRev || 0); catalog = cand;
  return reply(id, type, t0, { ok: true, data: sum, error: "" });
}

attachWorkerLoop(async (msg) => {
  const t0 = performance.now(), { id, type } = msg;
  if (type === "INIT") {
    workerGen = Number(msg.workerGen || 0); resetEpoch = Number(msg.resetEpoch || 0); catalogRev = Number(msg.catalogRev || 0);
    stagedTransfers.clear();
    wasmCaller = await initWorkerWasmCaller(msg, "./alienpic_warehouse.wasm", { maxLinearBytes: 64 << 20, largePayloadThreshold: 48 << 20, label: "warehouse" });
    return reply(id, type, t0, { ok: true });
  }
  if (type === "STAGE_TRANSFER") {
    const xid = String(msg.xid || ""); if (!xid) return reply(id, type, t0, { ok: false, error: "Missing transfer xid", ms: 0 });
    const buf = rawTransferBytes(msg); stagedTransfers.set(xid, { bytes: buf, op: String(msg.op || ""), meta: msg.meta || {} });
    return reply(id, type, t0, { ok: true, xid, byteLength: buf.length });
  }
  if (type === "IPC_DISCARD") { const xid = String(msg.xid || ""); stagedTransfers.delete(xid); return reply(id, type, t0, { ok: true, xid }); }
  if (type === "IPC_RELEASE") {
    const xid = String(msg.xid || ""), st = stagedTransfers.get(xid);
    if (!st) return reply(id, type, t0, { ok: false, xid, error: `Unknown staged transfer ${xid}`, ms: 0 });
    stagedTransfers.delete(xid);
    if (st.op === "VALIDATE_IMPORT") { const r = callWasm("wh_validate_import", st.bytes, 65536); return reply(id, type, t0, { ok: !!r.ok, xid, data: r, error: r.error || "" }); }
    if (st.op === "STAGE_TABLE" || st.op === "BOOTSTRAP_STARTER_TABLE") {
      const field = String(st.meta?.field || "");
      if (!ALLOWED_FIELDS.has(field)) return reply(id, type, t0, { ok: false, xid, error: `Invalid catalog field ${field}`, ms: 0 });
      return { ...applyCatalog({ ...catalog, [field]: bytesToBase64(st.bytes) }, st.meta?.resetEpoch ?? resetEpoch, st.meta?.catalogRev ?? catalogRev, id, type, t0), xid };
    }
    return reply(id, type, t0, { ok: false, xid, error: `Unsupported staged op ${st.op}`, ms: 0 });
  }
  if (type === "LOAD_CATALOG" || type === "BOOTSTRAP_STARTER") {
    const c = msg.catalog || {};
    return applyCatalog({
      users_dim_b64: c.users_dim_b64 || "", account_events_b64: c.account_events_b64 || "",
      engagement_events_b64: c.engagement_events_b64 || "", account_delta_b64: c.account_delta_b64 || "", engagement_delta_b64: c.engagement_delta_b64 || "",
    }, msg.resetEpoch, msg.catalogRev, id, type, t0);
  }
  if (type === "VALIDATE_IMPORT") { const r = callWasm("wh_validate_import", rawTransferBytes(msg), 65536); return reply(id, type, t0, { ok: !!r.ok, data: r, error: r.error || "" }); }
  if (type === "QUERY_AQL") { const r = callJsonObj("wh_query_aql", { ...catalog, aql: String(msg.aql || "") }); return reply(id, type, t0, { ok: !!r.ok, data: r, error: r.error || "" }); }
  if (type === "SUMMARY_FAST") { const r = callJsonObj("wh_summary_fast", catalog, 65536); return reply(id, type, t0, { ok: !!r.ok, data: r, error: r.error || "" }); }
  if (type === "EXTRACT_ML_SPLIT") { const r = callJsonObj("wh_extract_ml_split", { engagement_events_b64: catalog.engagement_events_b64, engagement_delta_b64: catalog.engagement_delta_b64, max_train: msg.maxTrain || 240, max_val: msg.maxVal || 140 }); return reply(id, type, t0, { ok: !!r.ok, data: r, error: r.error || "" }); }
  if (type === "ENCODE_DELTA") { const r = callJsonObj("wh_encode_delta", { table: msg.table, rows: msg.rows || [] }, 262144); return reply(id, type, t0, { ok: !!r.ok, data: r, error: r.error || "" }); }
  return reply(id, type, t0, { ok: false, error: `Unknown WH message: ${type}`, ms: 0 });
}, () => ({ workerGen, resetEpoch, catalogRev }));

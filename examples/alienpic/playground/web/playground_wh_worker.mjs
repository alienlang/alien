// examples/alienpic/playground/web/playground_wh_worker.mjs
// Thin ES-module Web Worker hosting alienpic_warehouse.wasm with 3-tuple fencing & 2-phase linear IPC.

import { bytesToBase64, initWorkerWasmCaller } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const ALLOWED_FIELDS = new Set(["users_dim_b64", "account_events_b64", "engagement_events_b64", "account_delta_b64", "engagement_delta_b64"]);
let wasmCaller = null, workerGen = 0, resetEpoch = 0, catalogRev = 0;
const stagedTransfers = new Map();
let catalog = { users_dim_b64: "", account_events_b64: "", engagement_events_b64: "", account_delta_b64: "", engagement_delta_b64: "" };

const callWasm = (fn, bytes, initCap = 524288) => {
  if (!wasmCaller) throw new Error("Warehouse Wasm not initialized");
  return wasmCaller.callJson(fn, bytes, { initCap });
};
const reply = (id, type, extra) => ({ id, type, workerGen, resetEpoch, catalogRev, ...extra });
const rawOf = (m) => (m.transferBuf instanceof ArrayBuffer ? new Uint8Array(m.transferBuf) : (m.bytes instanceof Uint8Array ? m.bytes : new Uint8Array(m.bytes || 0)));

function applyCatalog(cand, nextEp, nextRev, id, type, t0) {
  const sum = callWasm("wh_summary_fast", TE.encode(JSON.stringify(cand)));
  if (!sum.ok) return reply(id, type, { ok: false, data: sum, error: sum.error || "LOAD_CATALOG rejected", ms: performance.now() - t0 });
  resetEpoch = Number(nextEp || 0); catalogRev = Number(nextRev || 0); catalog = cand;
  return reply(id, type, { ok: true, data: sum, error: "", ms: performance.now() - t0 });
}

async function handleMsg(msg) {
  const t0 = performance.now(), { id, type } = msg;
  if (type === "INIT") {
    workerGen = Number(msg.workerGen || 0); resetEpoch = Number(msg.resetEpoch || 0); catalogRev = Number(msg.catalogRev || 0);
    stagedTransfers.clear();
    wasmCaller = await initWorkerWasmCaller(msg, "./alienpic_warehouse.wasm", { maxLinearBytes: 64 << 20, largePayloadThreshold: 48 << 20, label: "warehouse" });
    return reply(id, type, { ok: true, ms: performance.now() - t0 });
  }
  if (type === "STAGE_TRANSFER") {
    const xid = String(msg.xid || "");
    if (!xid) return reply(id, type, { ok: false, error: "Missing transfer xid", ms: 0 });
    const buf = rawOf(msg);
    stagedTransfers.set(xid, { bytes: buf, op: String(msg.op || ""), meta: msg.meta || {} });
    return reply(id, type, { ok: true, xid, byteLength: buf.length, ms: performance.now() - t0 });
  }
  if (type === "IPC_DISCARD") {
    const xid = String(msg.xid || ""); stagedTransfers.delete(xid);
    return reply(id, type, { ok: true, xid, ms: performance.now() - t0 });
  }
  if (type === "IPC_RELEASE") {
    const xid = String(msg.xid || ""), st = stagedTransfers.get(xid);
    if (!st) return reply(id, type, { ok: false, xid, error: `Unknown staged transfer ${xid}`, ms: 0 });
    stagedTransfers.delete(xid);
    if (st.op === "VALIDATE_IMPORT") {
      const r = callWasm("wh_validate_import", st.bytes, 65536);
      return reply(id, type, { ok: !!r.ok, xid, data: r, error: r.error || "", ms: performance.now() - t0 });
    }
    if (st.op === "STAGE_TABLE" || st.op === "BOOTSTRAP_STARTER_TABLE") {
      const field = String(st.meta?.field || "");
      if (!ALLOWED_FIELDS.has(field)) return reply(id, type, { ok: false, xid, error: `Invalid catalog field ${field}`, ms: 0 });
      return { ...applyCatalog({ ...catalog, [field]: bytesToBase64(st.bytes) }, st.meta?.resetEpoch ?? resetEpoch, st.meta?.catalogRev ?? catalogRev, id, type, t0), xid };
    }
    return reply(id, type, { ok: false, xid, error: `Unsupported staged op ${st.op}`, ms: 0 });
  }
  if (type === "LOAD_CATALOG" || type === "BOOTSTRAP_STARTER") {
    const c = msg.catalog || {};
    return applyCatalog({
      users_dim_b64: c.users_dim_b64 || "", account_events_b64: c.account_events_b64 || "",
      engagement_events_b64: c.engagement_events_b64 || "", account_delta_b64: c.account_delta_b64 || "", engagement_delta_b64: c.engagement_delta_b64 || "",
    }, msg.resetEpoch, msg.catalogRev, id, type, t0);
  }
  if (type === "VALIDATE_IMPORT") {
    const r = callWasm("wh_validate_import", rawOf(msg), 65536);
    return reply(id, type, { ok: !!r.ok, data: r, error: r.error || "", ms: performance.now() - t0 });
  }
  if (type === "QUERY_AQL") {
    const r = callWasm("wh_query_aql", TE.encode(JSON.stringify({ ...catalog, aql: String(msg.aql || "") })), 524288);
    return reply(id, type, { ok: !!r.ok, data: r, error: r.error || "", ms: performance.now() - t0 });
  }
  if (type === "SUMMARY_FAST") {
    const r = callWasm("wh_summary_fast", TE.encode(JSON.stringify(catalog)), 65536);
    return reply(id, type, { ok: !!r.ok, data: r, error: r.error || "", ms: performance.now() - t0 });
  }
  if (type === "EXTRACT_ML_SPLIT") {
    const r = callWasm("wh_extract_ml_split", TE.encode(JSON.stringify({ engagement_events_b64: catalog.engagement_events_b64, engagement_delta_b64: catalog.engagement_delta_b64, max_train: msg.maxTrain || 240, max_val: msg.maxVal || 140 })), 524288);
    return reply(id, type, { ok: !!r.ok, data: r, error: r.error || "", ms: performance.now() - t0 });
  }
  if (type === "ENCODE_DELTA") {
    const r = callWasm("wh_encode_delta", TE.encode(JSON.stringify({ table: msg.table, rows: msg.rows || [] })), 262144);
    return reply(id, type, { ok: !!r.ok, data: r, error: r.error || "", ms: performance.now() - t0 });
  }
  return reply(id, type, { ok: false, error: `Unknown WH message: ${type}`, ms: 0 });
}

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  try { self.postMessage(await handleMsg(msg)); }
  catch (e) { self.postMessage(reply(msg.id, msg.type, { ok: false, error: String(e?.message || e), ms: 0 })); }
};

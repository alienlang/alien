// examples/alienpic/playground/web/playground_wh_worker.mjs
// Thin Worker hosting alienpic_warehouse.wasm; fences, staging, stripe allowlist & plans run in Pure-Alien whw_step.

import { attachWorkerLoop, bytesToBase64, initWorkerWasmCaller, plain, rawTransferBytes, tag }
  from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), stagedTransfers = new Map();
const WH_EXPORTS = new Set(["wh_validate_import", "wh_summary_fast", "wh_query_aql", "wh_extract_ml_split",
  "wh_encode_delta"]);
let wasmCaller = null, S = { workerGen: 0, resetEpoch: 0, catalogRev: 0 }, catalog = {}; // stripes: ""
const fence = (v) => (v == null ? undefined : Number.isFinite(v) ? v : 0); // JS Number(v || 0); absent stays absent
const F = ["workerGen", "resetEpoch", "catalogRev"], R = F.slice(1), ARGS = { __proto__: null, INIT: F, LOAD_CATALOG: R,
  BOOTSTRAP_STARTER: R, QUERY_AQL: ["aql"], EXTRACT_ML_SPLIT: ["maxTrain", "maxVal"], ENCODE_DELTA: ["rows", "table"] };
const pick = (o, ks) => Object.fromEntries(ks.map((k) => [k, F.includes(k) ? fence(o?.[k]) : o?.[k]]));
/** Only the msg fields whw_step reads for type t cross into Alien (ASCII tags / fences). */
const whMsg = (m, t, xid, n) => ({ type: tag(t), ...(t === "STAGE_TRANSFER"
  ? { xid, n, op: tag(m.op), meta: { field: tag(m.meta?.field), ...pick(m.meta, R) } }
  : t === "IPC_RELEASE" || t === "IPC_DISCARD" ? { xid } : pick(m, ARGS[t] || [])) });

attachWorkerLoop(async (msg, { pgCoreCall }) => {
  const t0 = performance.now(), { id, type, catalog: c } = msg, stage = type === "STAGE_TRANSFER";
  if (type === "INIT") { // INIT invalidates before any fallible work: a failed INIT never stays callable
    stagedTransfers.clear();
    wasmCaller = catalog = null;
  }
  const xid = tag(msg.xid), st = type === "IPC_RELEASE" ? stagedTransfers.get(xid) : null;
  if (type === "IPC_RELEASE" || type === "IPC_DISCARD") stagedTransfers.delete(xid); // consumed before fallible work
  const raw = stage || type === "VALIDATE_IMPORT" ? rawTransferBytes(msg) : null; // O(1) otherwise
  const p = pgCoreCall("whw_step", { S, msg: whMsg(msg, type, xid, raw ? raw.length : 0), staged: st?.info });
  if (p?.ok !== true || !plain(p.S) || !plain(p.reply)) throw new Error(p?.error || "whw_step: malformed plan");
  S = p.S; // INIT adopts its fences before awaiting Wasm (a failed init still reports them)
  if (p.init === true) {
    wasmCaller = await initWorkerWasmCaller(msg, "./alienpic_warehouse.wasm", { maxLinearBytes: 64 << 20,
      largePayloadThreshold: 48 << 20, label: "warehouse" });
  }
  if (plain(p.stage)) stagedTransfers.set(xid, { bytes: raw, info: p.stage }); // info: Alien-normalized {op, meta}
  let out = {};
  if (p.call !== undefined) { // one allowlisted call: raw bytes, a candidate catalog, or catalog fields + args as JSON
    const [fn, src, cat, args, cap, field] = Array.isArray(p.call) && WH_EXPORTS.has(p.call[0]) ? p.call : [];
    if (!fn) throw new Error("whw_step: unexpected Warehouse Wasm call (fail-closed)");
    const base = src === "msg" ? c : src === "table" ? { ...catalog, [field]: bytesToBase64(st.bytes) } : catalog;
    const cand = { ...Object.fromEntries(cat.map((k) => [k, base?.[k] || ""])), ...args }; // msg / table: 5 stripes
    const input = src === "staged" ? st.bytes : src === "bytes" ? raw : TE.encode(JSON.stringify(cand));
    if (!wasmCaller) throw new Error("Warehouse Wasm not initialized");
    const r = wasmCaller.callJson(fn, input, { initCap: cap }), ok = Boolean(r?.ok), adopt = ok && plain(p.adopt);
    if (adopt) [catalog, S] = [cand, { ...S, ...p.adopt }]; // a candidate commits only once wh_summary_fast passes
    out = { ok, data: r, error: adopt ? "" : r?.error || p.dflt || "" };
  }
  return { id, type, ...S, ms: performance.now() - t0, ...p.reply, ...out };
}, () => ({ ...S }), import("./playground_core_bridge.mjs")); // lazy: no TLA stall

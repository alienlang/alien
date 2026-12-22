// examples/alienpic/playground/web/playground_ml_worker.mjs
// Thin ES-module Web Worker hosting alienpic_ml.wasm with 2-phase linear IPC & generation fencing.

import { attachWorkerLoop, base64ToBytes, bytesToBase64, initWorkerWasmCaller, rawTransferBytes } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), stagedTransfers = new Map();
let wasmCaller = null, activePackB64 = "", activeOptStateB64 = "", activeOptStep = 0;
let stagedPackB64 = "", stagedOptStateB64 = "", stagedOptStep = 0, stagedModelGen = 0;
let workerBootId = 1, workerGen = 0, modelGen = 0;

const clearStaged = () => { stagedPackB64 = ""; stagedOptStateB64 = ""; stagedOptStep = 0; stagedModelGen = 0; };
const callWasm = (fn, bytes, initCap = 524288) => { if (!wasmCaller) throw new Error("ML Wasm not initialized"); return wasmCaller.callJson(fn, bytes, { initCap }); };
const callJsonObj = (fn, obj, initCap = 262144) => callWasm(fn, TE.encode(JSON.stringify(obj)), initCap);
const commitActive = (b64, opt = "", step = 0) => { activePackB64 = b64; activeOptStateB64 = opt; activeOptStep = step; clearStaged(); modelGen++; };
const fenceErr = (msg, verb, chkSt = false, chkAct = false) => {
  if (typeof msg.expectBootId === "number" && Number(msg.expectBootId) !== workerBootId) return `${verb}: stale OS boot ID.`;
  if (typeof msg.expectWorkerGen === "number" && Number(msg.expectWorkerGen) !== workerGen) return `${verb}: stale alienml worker generation.`;
  if (chkSt && (!stagedPackB64 || stagedModelGen === 0 || (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== stagedModelGen))) return `${verb}: staged checkpoint was superseded or discarded.`;
  if (chkAct && typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== modelGen) return `${verb}: model checkpoint was replaced mid-run.`;
  return "";
};

attachWorkerLoop(async (msg) => {
  const t0 = performance.now(), { id, type } = msg;
  const ret = (extra) => ({ id, type, bootId: workerBootId, workerGen, modelGen, ms: performance.now() - t0, ...extra });

  if (type === "INIT") {
    workerBootId = Number(msg.bootId || 1); workerGen = Number(msg.workerGen || 0); stagedTransfers.clear();
    wasmCaller = await initWorkerWasmCaller(msg, "./alienpic_ml.wasm", { maxLinearBytes: 24 << 20, label: "ml" });
    if (msg.packB64) {
      const v = callWasm("ml_validate_pack", base64ToBytes(msg.packB64), 65536);
      if (!v.ok) return ret({ ok: false, error: v.error || "Invalid initial ALNM1 pack" });
      commitActive(msg.packB64);
    }
    return ret({ ok: true });
  }
  if (type === "STAGE_TRANSFER") {
    const xid = String(msg.xid || ""), buf = rawTransferBytes(msg);
    if (!xid) return ret({ ok: false, error: "Missing transfer xid", ms: 0 });
    if (!buf.length) return ret({ ok: false, xid, error: "Empty or detached transfer buffer", ms: 0 });
    stagedTransfers.set(xid, { bytes: buf, op: String(msg.op || "") });
    return ret({ ok: true, xid, byteLength: buf.length });
  }
  if (type === "IPC_DISCARD") { const xid = String(msg.xid || ""); stagedTransfers.delete(xid); return ret({ ok: true, xid }); }
  if (type === "IPC_RELEASE") {
    const xid = String(msg.xid || ""), st = stagedTransfers.get(xid);
    if (!st) return ret({ ok: false, xid, error: `Unknown staged transfer ${xid}`, ms: 0 });
    stagedTransfers.delete(xid);
    if (st.op === "VALIDATE_PACK" || st.op === "BOOTSTRAP_PRETRAINED" || st.op === "SET_PACK") {
      const v = callWasm("ml_validate_pack", st.bytes, 65536);
      if (!v.ok) return ret({ ok: false, xid, error: v.error || "Invalid ALNM1 pack" });
      if (st.op !== "VALIDATE_PACK") commitActive(bytesToBase64(st.bytes));
      return ret({ ok: true, xid, data: v });
    }
    return ret({ ok: false, xid, error: `Unsupported ML staged op ${st.op}`, ms: 0 });
  }
  if (type === "SET_PACK" || type === "BOOTSTRAP_PRETRAINED") {
    const raw = rawTransferBytes(msg), v = callWasm("ml_validate_pack", raw, 65536);
    if (!v.ok) return ret({ ok: false, error: v.error || "Invalid ALNM1 pack" });
    commitActive(msg.packB64 || bytesToBase64(raw));
    return ret({ ok: true, data: v });
  }
  if (type === "GET_PACK") return ret({ ok: true, pack_b64: activePackB64 });
  if (type === "CHECK_CONFIG") { const r = callWasm("ml_check_config", TE.encode(String(msg.modelSrc || "")), 65536); return ret({ ok: !!r.ok, data: r, error: r.error || "" }); }
  if (type === "DISCARD_STAGED") { clearStaged(); return ret({ ok: true }); }
  if (type === "PREPARE_STAGED") {
    const fe = fenceErr(msg, "Prepare rejected", true); if (fe) return ret({ ok: false, error: fe });
    const v = callWasm("ml_validate_pack", base64ToBytes(stagedPackB64), 65536);
    if (!v.ok) { clearStaged(); return ret({ ok: false, error: v.error || "Staged ALNM1 pack failed validation" }); }
    return ret({ ok: true, modelGen: stagedModelGen, pack_b64: stagedPackB64 });
  }
  if (type === "INIT_PACK") {
    const fe = fenceErr(msg, "INIT_PACK rejected"); if (fe) return ret({ ok: false, error: fe });
    const r = callJsonObj("ml_init_pack", { model_src: String(msg.modelSrc || ""), world_priors_json: msg.worldPriorsJson || "", seed: msg.seed || 42 });
    if (r.ok && r.pack_b64) {
      const v = callWasm("ml_validate_pack", base64ToBytes(r.pack_b64), 65536);
      if (!v.ok) return ret({ ok: false, error: v.error || "Generated ALNM1 pack failed validation" });
      if (msg.staged) { stagedPackB64 = r.pack_b64; stagedOptStateB64 = ""; stagedOptStep = 0; stagedModelGen = ++modelGen; return ret({ ok: true, modelGen: stagedModelGen, data: r, error: "" }); }
      commitActive(r.pack_b64);
    }
    return ret({ ok: !!r.ok, data: r, error: r.error || "" });
  }
  if (type === "TRAIN_STEP") {
    const fe = fenceErr(msg, "Training aborted", Boolean(msg.staged), !msg.staged); if (fe) return ret({ ok: false, error: fe });
    const foreign = !msg.staged && Boolean(msg.packB64 && msg.packB64 !== activePackB64);
    const useOpt = (msg.resetOpt || foreign) ? "" : (msg.staged ? stagedOptStateB64 : (msg.optStateB64 !== undefined ? String(msg.optStateB64) : activeOptStateB64));
    const useStep = (msg.resetOpt || foreign) ? 0 : (msg.staged ? stagedOptStep : (msg.step !== undefined ? Number(msg.step) : activeOptStep));
    const r = callJsonObj("ml_train_step", { pack_b64: msg.staged ? stagedPackB64 : (msg.packB64 || activePackB64), batch: msg.batch || [], lr: msg.lr ?? 0.035, optimizer: msg.optimizer || "adamw", opt_state_b64: useOpt, step: useStep });
    if (r.ok && r.pack_b64) {
      const v = callWasm("ml_validate_pack", base64ToBytes(r.pack_b64), 65536);
      if (!v.ok) return ret({ ok: false, error: v.error || "Updated ALNM1 pack failed validation" });
      const nextOpt = typeof r.opt_state_b64 === "string" ? r.opt_state_b64 : "";
      if (msg.staged) { stagedPackB64 = r.pack_b64; stagedOptStateB64 = nextOpt; stagedOptStep = typeof r.step === "number" ? r.step : stagedOptStep + 1; stagedModelGen = ++modelGen; return ret({ ok: true, modelGen: stagedModelGen, data: r, error: "" }); }
      commitActive(r.pack_b64, nextOpt, typeof r.step === "number" ? r.step : useStep + 1);
    }
    return ret({ ok: !!r.ok, modelGen: msg.staged ? stagedModelGen : modelGen, data: r, error: r.error || "" });
  }
  if (type === "EVAL_SPLIT") {
    const fe = fenceErr(msg, "Eval aborted", Boolean(msg.staged), !msg.staged); if (fe) return ret({ ok: false, error: fe });
    const r = callJsonObj("ml_eval_split", { pack_b64: msg.staged ? stagedPackB64 : (msg.packB64 || activePackB64), rows: msg.rows || [] }, 131072);
    return ret({ ok: !!r.ok, modelGen: msg.staged ? stagedModelGen : modelGen, data: r, error: r.error || "" });
  }
  if (type === "SCORE_ONLINE") {
    const r = callJsonObj("ml_score_online", { pack_b64: msg.packB64 || activePackB64, mode: msg.mode || "engagement", explorer_world: msg.explorerWorld || "Europa", now_unix: msg.nowUnix || Math.floor(Date.now() / 1000), posts: msg.posts || [] });
    return ret({ ok: !!r.ok, data: r, error: r.error || "" });
  }
  return ret({ ok: false, error: `Unknown ML message: ${type}`, ms: 0 });
}, () => ({ workerGen, modelGen }));

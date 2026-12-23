// examples/alienpic/playground/web/playground_ml_worker.mjs
// Thin Worker hosting alienpic_ml.wasm; checkpoints, staging & gen fences run in Pure-Alien mlw_step.

import { attachWorkerLoop, base64ToBytes, bytesToBase64, initWorkerWasmCaller, plain, rawTransferBytes, tag }
  from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), stagedTransfers = new Map(), ML_EXPORTS = new Set(["ml_validate_pack", "ml_init_pack",
  "ml_train_step", "ml_eval_split", "ml_score_online", "ml_check_config"]);
/** Exact msg fields mlw_step reads per type; mlMsg reads only these, once. */
const F = "expectBootId expectWorkerGen expectModelGen", FIELDS = new Map(Object.entries({
  INIT: "bootId workerGen packB64", SET_PACK: "packB64", BOOTSTRAP_PRETRAINED: "packB64", CHECK_CONFIG: "modelSrc",
  PREPARE_STAGED: F, INIT_PACK: `${F} staged modelSrc worldPriorsJson seed`, EVAL_SPLIT: `${F} staged packB64 rows`,
  TRAIN_STEP: `${F} staged packB64 resetOpt step optStateB64 batch lr optimizer`, STAGE_TRANSFER: "xid op",
  SCORE_ONLINE: "staged packB64 mode explorerWorld nowUnix posts", IPC_DISCARD: "xid", IPC_RELEASE: "xid" }));
const mlMsg = (msg, type) => (FIELDS.get(type)?.split(" ") ?? [])
  .reduce((m, k) => Object.assign(m, { [k]: k === "op" || k === "xid" ? tag(msg[k]) : msg[k] }), { type });
let wasmCaller = null, S = { bootId: 1, workerGen: 0, modelGen: 0 };
/** Disjoint mlw_step shapes: an allowlisted call (one of b64 / text, plus k) XOR a terminal {S, reply}. */
const isCall = (s) => s?.ok === true && plain(s.call) && plain(s.k) && s.S === undefined && s.reply === undefined
  && ML_EXPORTS.has(s.call.fn) && (typeof s.call.b64 === "string") !== (typeof s.call.text === "string");
const terminalOf = (s) => {
  if (s?.ok === true && s.call === undefined && s.k === undefined && plain(s.S) && plain(s.reply)) return s;
  throw new Error(s?.error || "mlw_step: malformed or unfinished worker step (fail-closed)");
};

attachWorkerLoop(async (msg, { pgCoreCall }) => {
  const t0 = performance.now(), { id, type } = msg, lite = type === "STAGE_TRANSFER" || type === "IPC_DISCARD";
  const req = { msg: mlMsg(msg, type), now: Math.floor(Date.now() / 1000) }, xid = req.msg.xid ?? ""; // staging only
  let wc = wasmCaller; // lite: O(1), S.ready + xid / op / byte count
  if (type === "INIT") { // adopt boot/gen, drop staging before awaiting Wasm
    stagedTransfers.clear();
    wasmCaller = null;
    S = { ...S, ready: false, aPack: "", aOpt: "", aStep: 0, sPack: "", sOpt: "", sStep: 0, sGen: 0 }; // throw-safe
    S = terminalOf(pgCoreCall("mlw_step", { S, ...req, begin: true })).S; // Alien rejects INIT_BEGIN
    wc = await initWorkerWasmCaller(msg, "./alienpic_ml.wasm", { maxLinearBytes: 24 << 20, label: "ml" });
  } else if (type === "IPC_DISCARD" || type === "IPC_RELEASE") { // a release hands the staged bytes over exactly once
    const st = stagedTransfers.get(xid);
    stagedTransfers.delete(xid);
    if (type === "IPC_RELEASE") Object.assign(req, { raw: st ? bytesToBase64(st.bytes) : null, xop: st?.op || "" });
  } else if (type === "SET_PACK" || type === "BOOTSTRAP_PRETRAINED") req.raw = bytesToBase64(rawTransferBytes(msg));
  const sb = type === "STAGE_TRANSFER" ? rawTransferBytes(msg) : null; // staged bytes read ONCE, never on a discard
  let s = pgCoreCall("mlw_step", lite ? { S: { ready: S.ready }, msg: req.msg, n: sb?.length ?? 0 } : { S, ...req });
  for (let n = 0; !lite && isCall(s) && n < 16; n++) { // <= 16 allowlisted ML Wasm calls per message
    if (!wc) throw new Error("ML Wasm not initialized");
    const { fn, b64, text, cap } = s.call, input = typeof b64 === "string" ? base64ToBytes(b64) : TE.encode(text);
    s = pgCoreCall("mlw_step", { S, ...req, k: s.k, res: wc.callJson(fn, input, { initCap: cap }) });
  }
  const fin = terminalOf(s);
  if (!lite) S = fin.S;
  if (type === "INIT" && S.ready === true) wasmCaller = wc; // installed only once its pack validates
  if (sb && plain(fin.stage)) stagedTransfers.set(xid, { bytes: sb, op: fin.stage.op }); // normalized op
  return { id, type, bootId: S.bootId, workerGen: S.workerGen, modelGen: S.modelGen, ms: performance.now() - t0,
    ...fin.reply };
}, () => ({ workerGen: S.workerGen, modelGen: S.modelGen }), import("./playground_core_bridge.mjs"));

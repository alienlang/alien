// examples/alienpic/playground/web/playground_ml_worker.mjs
// Dedicated ES-module Web Worker hosting alienpic_ml.wasm (Alien-ML RecSys DCNv2 + 2-head Virality MLP).
// Supports AlienOS 2-phase staged linear ArrayBuffer transfers (STAGE_TRANSFER -> IPC_RELEASE/IPC_DISCARD)
// and echoes workerGen + modelGen for generation-fenced continuations.

import { compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const ML_RECYCLE_BYTES = 24 * 1024 * 1024;

let wasmCaller = null;
let activePackB64 = "";
let activeOptStateB64 = "";
let activeOptStep = 0;
let stagedPackB64 = "";
let stagedOptStateB64 = "";
let stagedOptStep = 0;
let stagedModelGen = 0;
let workerBootId = 1;
let workerGen = 0;
let modelGen = 0;
const stagedTransfers = new Map();

function clearStagedTraining() {
  stagedPackB64 = "";
  stagedOptStateB64 = "";
  stagedOptStep = 0;
  stagedModelGen = 0;
}

function b64ToBytes(b64) {
  if (!b64) return new Uint8Array(0);
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function bytesToB64(bytes) {
  if (!bytes || bytes.length === 0) return "";
  let bin = "";
  const chunk = 8192;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

function callWasm(fnName, inBytes, initCap = 524288) {
  if (!wasmCaller) throw new Error("ML Wasm not initialized");
  return wasmCaller.callJson(fnName, inBytes, { initCap });
}

async function handleMsg(msg) {
  const t0 = performance.now();
  const { id, type } = msg;
  if (type === "INIT") {
    workerBootId = Number(msg.bootId || 1);
    workerGen = Number(msg.workerGen || 0);
    stagedTransfers.clear();
    let mod;
    if (msg.wasmModule instanceof WebAssembly.Module) {
      mod = msg.wasmModule;
    } else if (msg.wasmBytes) {
      mod = await compileWasmModule(msg.wasmBytes);
    } else {
      const resp = await fetch(msg.wasmUrl || "./alienpic_ml.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ml wasm`);
      mod = await compileWasmModule(await resp.arrayBuffer());
    }
    wasmCaller = createStatelessWasmCaller({
      module: mod,
      maxLinearBytes: ML_RECYCLE_BYTES,
      label: "ml",
    });
    if (msg.packB64) {
      const raw = b64ToBytes(msg.packB64);
      const v = callWasm("ml_validate_pack", raw, 65536);
      if (!v.ok) {
        return { id, type, ok: false, workerGen, modelGen, error: v.error || "Invalid initial ALNM1 pack", ms: performance.now() - t0 };
      }
      activePackB64 = msg.packB64;
      activeOptStateB64 = "";
      activeOptStep = 0;
      clearStagedTraining();
      modelGen++;
    }
    return { id, type, ok: true, workerGen, modelGen, ms: performance.now() - t0 };
  }

  if (type === "STAGE_TRANSFER") {
    const xid = String(msg.xid || "");
    if (!xid) return { id, type, ok: false, workerGen, modelGen, error: "Missing transfer xid", ms: 0 };
    const buf = msg.transferBuf instanceof ArrayBuffer
      ? new Uint8Array(msg.transferBuf)
      : (msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(0));
    if (buf.length === 0) {
      return { id, type, ok: false, workerGen, modelGen, xid, error: "Empty or detached transfer buffer", ms: 0 };
    }
    stagedTransfers.set(xid, { bytes: buf, op: String(msg.op || "") });
    return { id, type, ok: true, workerGen, modelGen, xid, byteLength: buf.length, ms: performance.now() - t0 };
  }

  if (type === "IPC_DISCARD") {
    const xid = String(msg.xid || "");
    stagedTransfers.delete(xid);
    return { id, type, ok: true, workerGen, modelGen, xid, ms: performance.now() - t0 };
  }

  if (type === "IPC_RELEASE") {
    const xid = String(msg.xid || "");
    const staged = stagedTransfers.get(xid);
    if (!staged) return { id, type, ok: false, workerGen, modelGen, xid, error: `Unknown staged transfer ${xid}`, ms: 0 };
    stagedTransfers.delete(xid);
    if (staged.op === "VALIDATE_PACK") {
      const v = callWasm("ml_validate_pack", staged.bytes, 65536);
      if (!v.ok) return { id, type, ok: false, workerGen, modelGen, xid, error: v.error || "Invalid ALNM1 pack", ms: performance.now() - t0 };
      // Validate only without mutating activePackB64; host performs final synchronous write-cap check & publishes mlLastPackB64!
      return { id, type, ok: true, workerGen, modelGen, xid, data: v, ms: performance.now() - t0 };
    }
    if (staged.op === "BOOTSTRAP_PRETRAINED" || staged.op === "SET_PACK") {
      const v = callWasm("ml_validate_pack", staged.bytes, 65536);
      if (!v.ok) return { id, type, ok: false, workerGen, modelGen, xid, error: v.error || "Invalid ALNM1 pack", ms: performance.now() - t0 };
      activePackB64 = bytesToB64(staged.bytes);
      activeOptStateB64 = "";
      activeOptStep = 0;
      clearStagedTraining();
      modelGen++;
      return { id, type, ok: true, workerGen, modelGen, xid, data: v, ms: performance.now() - t0 };
    }
    return { id, type, ok: false, workerGen, modelGen, xid, error: `Unsupported ML staged op ${staged.op}`, ms: 0 };
  }

  if (type === "SET_PACK" || type === "BOOTSTRAP_PRETRAINED") {
    const raw = msg.transferBuf instanceof ArrayBuffer
      ? new Uint8Array(msg.transferBuf)
      : (msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(msg.bytes || 0));
    const v = callWasm("ml_validate_pack", raw, 65536);
    if (!v.ok) return { id, type, ok: false, workerGen, modelGen, error: v.error || "Invalid ALNM1 pack", ms: performance.now() - t0 };
    activePackB64 = msg.packB64 || bytesToB64(raw);
    activeOptStateB64 = "";
    activeOptStep = 0;
    clearStagedTraining();
    modelGen++;
    return { id, type, ok: true, workerGen, modelGen, data: v, ms: performance.now() - t0 };
  }

  if (type === "GET_PACK") {
    return { id, type, ok: true, bootId: workerBootId, workerGen, modelGen, pack_b64: activePackB64, ms: performance.now() - t0 };
  }

  if (type === "CHECK_CONFIG") {
    const res = callWasm("ml_check_config", TE.encode(String(msg.modelSrc || "")), 65536);
    return { id, type, ok: !!res.ok, workerGen, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "DISCARD_STAGED") {
    clearStagedTraining();
    return { id, type, ok: true, bootId: workerBootId, workerGen, modelGen, ms: performance.now() - t0 };
  }

  if (type === "PREPARE_STAGED") {
    if (typeof msg.expectBootId === "number" && Number(msg.expectBootId) !== workerBootId) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Prepare rejected: stale OS boot ID.", ms: performance.now() - t0 };
    }
    if (typeof msg.expectWorkerGen === "number" && Number(msg.expectWorkerGen) !== workerGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Prepare rejected: stale alienml worker generation.", ms: performance.now() - t0 };
    }
    if (!stagedPackB64 || stagedModelGen === 0 || (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== stagedModelGen)) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Prepare rejected: staged checkpoint was superseded or discarded.", ms: performance.now() - t0 };
    }
    const v = callWasm("ml_validate_pack", b64ToBytes(stagedPackB64), 65536);
    if (!v.ok) {
      clearStagedTraining();
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: v.error || "Staged ALNM1 pack failed validation", ms: performance.now() - t0 };
    }
    // Return validated staged bytes without mutating activePackB64; host performs final synchronous check & publishes mlLastPackB64.
    return { id, type, ok: true, bootId: workerBootId, workerGen, modelGen: stagedModelGen, pack_b64: stagedPackB64, ms: performance.now() - t0 };
  }

  if (type === "INIT_PACK") {
    if (typeof msg.expectBootId === "number" && Number(msg.expectBootId) !== workerBootId) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "INIT_PACK rejected: stale OS boot ID.", ms: performance.now() - t0 };
    }
    if (typeof msg.expectWorkerGen === "number" && Number(msg.expectWorkerGen) !== workerGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "INIT_PACK rejected: stale alienml worker generation.", ms: performance.now() - t0 };
    }
    const req = {
      model_src: String(msg.modelSrc || ""),
      world_priors_json: msg.worldPriorsJson || "",
      seed: msg.seed || 42,
    };
    const res = callWasm("ml_init_pack", TE.encode(JSON.stringify(req)), 262144);
    if (res.ok && res.pack_b64) {
      const v = callWasm("ml_validate_pack", b64ToBytes(res.pack_b64), 65536);
      if (!v.ok) {
        return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: v.error || "Generated ALNM1 pack failed validation", ms: performance.now() - t0 };
      }
      if (msg.staged) {
        stagedPackB64 = res.pack_b64;
        stagedOptStateB64 = "";
        stagedOptStep = 0;
        stagedModelGen = ++modelGen;
        return { id, type, ok: true, bootId: workerBootId, workerGen, modelGen: stagedModelGen, data: res, error: "", ms: performance.now() - t0 };
      }
      activePackB64 = res.pack_b64;
      activeOptStateB64 = "";
      activeOptStep = 0;
      clearStagedTraining();
      modelGen++;
    }
    return { id, type, ok: !!res.ok, bootId: workerBootId, workerGen, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "TRAIN_STEP") {
    if (typeof msg.expectBootId === "number" && Number(msg.expectBootId) !== workerBootId) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Training aborted: OS boot ID changed.", ms: performance.now() - t0 };
    }
    if (typeof msg.expectWorkerGen === "number" && Number(msg.expectWorkerGen) !== workerGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Training aborted: alienml domain generation changed.", ms: performance.now() - t0 };
    }
    if (msg.staged) {
      if (!stagedPackB64 || stagedModelGen === 0 || (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== stagedModelGen)) {
        return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Training aborted: staged checkpoint was superseded or cleared.", ms: performance.now() - t0 };
      }
      const req = {
        pack_b64: stagedPackB64,
        batch: msg.batch || [],
        lr: msg.lr ?? 0.035,
        optimizer: msg.optimizer || "adamw",
        opt_state_b64: msg.resetOpt ? "" : stagedOptStateB64,
        step: msg.resetOpt ? 0 : stagedOptStep,
      };
      const res = callWasm("ml_train_step", TE.encode(JSON.stringify(req)), 262144);
      if (res.ok && res.pack_b64) {
        const v = callWasm("ml_validate_pack", b64ToBytes(res.pack_b64), 65536);
        if (!v.ok) {
          return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: v.error || "Updated staged ALNM1 pack failed validation", ms: performance.now() - t0 };
        }
        stagedPackB64 = res.pack_b64;
        stagedOptStateB64 = typeof res.opt_state_b64 === "string" ? res.opt_state_b64 : "";
        stagedOptStep = typeof res.step === "number" ? res.step : (stagedOptStep + 1);
        stagedModelGen = ++modelGen;
      }
      return { id, type, ok: !!res.ok, bootId: workerBootId, workerGen, modelGen: stagedModelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
    }
    if (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== modelGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Training aborted: model checkpoint was replaced mid-run.", ms: performance.now() - t0 };
    }
    const foreignPack = Boolean(msg.packB64 && msg.packB64 !== activePackB64);
    const useOpt = (msg.resetOpt || foreignPack) ? "" : (msg.optStateB64 !== undefined ? String(msg.optStateB64) : activeOptStateB64);
    const useStep = (msg.resetOpt || foreignPack) ? 0 : (msg.step !== undefined ? Number(msg.step) : activeOptStep);
    const req = {
      pack_b64: msg.packB64 || activePackB64,
      batch: msg.batch || [],
      lr: msg.lr ?? 0.035,
      optimizer: msg.optimizer || "adamw",
      opt_state_b64: useOpt,
      step: useStep,
    };
    const res = callWasm("ml_train_step", TE.encode(JSON.stringify(req)), 262144);
    if (res.ok && res.pack_b64) {
      const v = callWasm("ml_validate_pack", b64ToBytes(res.pack_b64), 65536);
      if (!v.ok) {
        return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: v.error || "Updated ALNM1 pack failed validation", ms: performance.now() - t0 };
      }
      activePackB64 = res.pack_b64;
      activeOptStateB64 = typeof res.opt_state_b64 === "string" ? res.opt_state_b64 : "";
      activeOptStep = typeof res.step === "number" ? res.step : (useStep + 1);
      clearStagedTraining();
      modelGen++;
    }
    return { id, type, ok: !!res.ok, bootId: workerBootId, workerGen, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "EVAL_SPLIT") {
    if (typeof msg.expectBootId === "number" && Number(msg.expectBootId) !== workerBootId) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Eval aborted: OS boot ID changed.", ms: performance.now() - t0 };
    }
    if (typeof msg.expectWorkerGen === "number" && Number(msg.expectWorkerGen) !== workerGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Eval aborted: alienml domain generation changed.", ms: performance.now() - t0 };
    }
    if (msg.staged) {
      if (!stagedPackB64 || stagedModelGen === 0 || (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== stagedModelGen)) {
        return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Eval aborted: staged model checkpoint changed.", ms: performance.now() - t0 };
      }
      const req = { pack_b64: stagedPackB64, rows: msg.rows || [] };
      const res = callWasm("ml_eval_split", TE.encode(JSON.stringify(req)), 131072);
      return { id, type, ok: !!res.ok, bootId: workerBootId, workerGen, modelGen: stagedModelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
    }
    if (typeof msg.expectModelGen === "number" && Number(msg.expectModelGen) !== modelGen) {
      return { id, type, ok: false, bootId: workerBootId, workerGen, modelGen, error: "Eval aborted: model checkpoint changed.", ms: performance.now() - t0 };
    }
    const req = { pack_b64: msg.packB64 || activePackB64, rows: msg.rows || [] };
    const res = callWasm("ml_eval_split", TE.encode(JSON.stringify(req)), 131072);
    return { id, type, ok: !!res.ok, bootId: workerBootId, workerGen, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "SCORE_ONLINE") {
    const req = {
      pack_b64: msg.packB64 || activePackB64,
      mode: msg.mode || "engagement",
      explorer_world: msg.explorerWorld || "Europa",
      now_unix: msg.nowUnix || Math.floor(Date.now() / 1000),
      posts: msg.posts || [],
    };
    const res = callWasm("ml_score_online", TE.encode(JSON.stringify(req)), 262144);
    return { id, type, ok: !!res.ok, workerGen, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  return { id, type, ok: false, workerGen, modelGen, error: `Unknown ML message: ${type}`, ms: 0 };
}

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  try {
    self.postMessage(await handleMsg(msg));
  } catch (e) {
    self.postMessage({ id: msg.id, type: msg.type, ok: false, workerGen, modelGen, error: String(e?.message || e), ms: 0 });
  }
};

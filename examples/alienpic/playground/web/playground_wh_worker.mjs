// examples/alienpic/playground/web/playground_wh_worker.mjs
// Dedicated ES-module Web Worker hosting alienpic_warehouse.wasm (AlienDW ALNDW1 + Wave 9 AlienQL).
// Echoes (workerGen, resetEpoch, catalogRev) on every response for host 3-tuple admission checks,
// and supports AlienOS 2-phase staged linear ArrayBuffer transfers (STAGE_TRANSFER -> IPC_RELEASE/IPC_DISCARD).

const TE = new TextEncoder();
const TD = new TextDecoder();
const WH_RECYCLE_BYTES = 24 * 1024 * 1024;

let wasmMod = null;
let exp = null;
let workerGen = 0;
let resetEpoch = 0;
let catalogRev = 0;
const stagedTransfers = new Map();
let catalog = {
  users_dim_b64: "",
  account_events_b64: "",
  engagement_events_b64: "",
  account_delta_b64: "",
  engagement_delta_b64: "",
};

function bytesToB64(bytes) {
  if (!bytes || bytes.length === 0) return "";
  let bin = "";
  const chunk = 8192;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

/** Recycle stateless Warehouse Wasm instance from cached WebAssembly.Module (~0.2 ms) so 50K queries never OOM. */
function ensureFreshInstance(force = false) {
  if (!wasmMod) throw new Error("Warehouse Wasm not initialized");
  if (force || !exp || exp.memory.buffer.byteLength >= WH_RECYCLE_BYTES) {
    exp = new WebAssembly.Instance(wasmMod, {}).exports;
  }
}

function callWasm(fnName, inBytes, initCap = 524288) {
  ensureFreshInstance(inBytes.length >= 262144 && exp && exp.memory.buffer.byteLength >= 8 * 1024 * 1024);
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  const inLen = inBytes.length;
  const inPtr = alloc(Math.max(1, inLen));
  if (!inPtr) {
    exp = new WebAssembly.Instance(wasmMod, {}).exports;
    throw new Error("warehouse wasm alloc OOM (in)");
  }
  if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
  let cap = initCap;
  let outPtr = alloc(cap);
  if (!outPtr) {
    exp = new WebAssembly.Instance(wasmMod, {}).exports;
    throw new Error("warehouse wasm alloc OOM (out)");
  }
  let needRecycle = true;
  try {
    let rc = Number(exp[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    if (rc <= -2) {
      free(outPtr, cap);
      cap = -rc - 1;
      outPtr = alloc(cap);
      if (!outPtr) throw new Error("warehouse wasm alloc OOM (resize)");
      rc = Number(exp[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    }
    if (rc <= 0) {
      let errMsg = `${fnName} failed (rc=${rc})`;
      if (typeof exp.alien_last_error === "function") {
        const ep = exp.alien_last_error();
        const mem = new Uint8Array(memory.buffer);
        let q = ep;
        while (q < mem.length && mem[q]) q++;
        const s = TD.decode(mem.subarray(ep, q)).trim();
        if (s) errMsg = s;
      }
      return { ok: false, error: errMsg };
    }
    const parsed = JSON.parse(TD.decode(new Uint8Array(memory.buffer, outPtr, rc)));
    needRecycle = false;
    return parsed;
  } finally {
    if (!needRecycle) {
      try {
        free(inPtr, Math.max(1, inLen));
        free(outPtr, cap);
      } catch {
        needRecycle = true;
      }
    }
    if (needRecycle || (exp && exp.memory.buffer.byteLength >= WH_RECYCLE_BYTES)) {
      exp = new WebAssembly.Instance(wasmMod, {}).exports;
    }
  }
}

function applyCatalogPayload(candCatalog, nextResetEpoch, nextCatalogRev, id, type, t0) {
  const summary = callWasm("wh_summary_fast", TE.encode(JSON.stringify(candCatalog)));
  if (!summary.ok) {
    return {
      id, type, workerGen, resetEpoch, catalogRev,
      ok: false, data: summary, error: summary.error || "LOAD_CATALOG rejected", ms: performance.now() - t0,
    };
  }
  resetEpoch = Number(nextResetEpoch || 0);
  catalogRev = Number(nextCatalogRev || 0);
  catalog = candCatalog;
  return { id, type, workerGen, resetEpoch, catalogRev, ok: true, data: summary, error: "", ms: performance.now() - t0 };
}

async function handleMsg(msg) {
  const t0 = performance.now();
  const { id, type } = msg;
  if (type === "INIT") {
    workerGen = Number(msg.workerGen || 0);
    resetEpoch = Number(msg.resetEpoch || 0);
    catalogRev = Number(msg.catalogRev || 0);
    stagedTransfers.clear();
    if (msg.wasmModule instanceof WebAssembly.Module) {
      wasmMod = msg.wasmModule;
    } else if (msg.wasmBytes) {
      wasmMod = await WebAssembly.compile(msg.wasmBytes);
    } else {
      const resp = await fetch(msg.wasmUrl || "./alienpic_warehouse.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching warehouse wasm`);
      wasmMod = await WebAssembly.compile(await resp.arrayBuffer());
    }
    exp = new WebAssembly.Instance(wasmMod, {}).exports;
    return { id, type, workerGen, resetEpoch, catalogRev, ok: true, ms: performance.now() - t0 };
  }

  // AlienOS 2-phase linear IPC staging: store transferred ArrayBuffer without applying until IPC_RELEASE!
  if (type === "STAGE_TRANSFER") {
    const xid = String(msg.xid || "");
    if (!xid) return { id, type, workerGen, resetEpoch, catalogRev, ok: false, error: "Missing transfer xid", ms: 0 };
    const buf = msg.transferBuf instanceof ArrayBuffer
      ? new Uint8Array(msg.transferBuf)
      : (msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(0));
    stagedTransfers.set(xid, { bytes: buf, op: String(msg.op || ""), meta: msg.meta || {} });
    return { id, type, workerGen, resetEpoch, catalogRev, ok: true, xid, byteLength: buf.length, ms: performance.now() - t0 };
  }

  if (type === "IPC_DISCARD") {
    const xid = String(msg.xid || "");
    stagedTransfers.delete(xid);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: true, xid, ms: performance.now() - t0 };
  }

  if (type === "IPC_RELEASE") {
    const xid = String(msg.xid || "");
    const staged = stagedTransfers.get(xid);
    if (!staged) {
      return { id, type, workerGen, resetEpoch, catalogRev, ok: false, xid, error: `Unknown staged transfer ${xid}`, ms: 0 };
    }
    stagedTransfers.delete(xid);
    if (staged.op === "VALIDATE_IMPORT") {
      const res = callWasm("wh_validate_import", staged.bytes, 65536);
      return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, xid, data: res, error: res.error || "", ms: performance.now() - t0 };
    }
    if (staged.op === "STAGE_TABLE" || staged.op === "BOOTSTRAP_STARTER_TABLE") {
      const field = String(staged.meta?.field || "");
      const allowed = new Set(["users_dim_b64", "account_events_b64", "engagement_events_b64", "account_delta_b64", "engagement_delta_b64"]);
      if (!allowed.has(field)) {
        return { id, type, workerGen, resetEpoch, catalogRev, ok: false, xid, error: `Invalid catalog field ${field}`, ms: 0 };
      }
      const cand = { ...catalog, [field]: bytesToB64(staged.bytes) };
      const r = applyCatalogPayload(cand, staged.meta?.resetEpoch ?? resetEpoch, staged.meta?.catalogRev ?? catalogRev, id, type, t0);
      return { ...r, xid };
    }
    return { id, type, workerGen, resetEpoch, catalogRev, ok: false, xid, error: `Unsupported staged op ${staged.op}`, ms: 0 };
  }

  if (type === "LOAD_CATALOG" || type === "BOOTSTRAP_STARTER") {
    const candCatalog = {
      users_dim_b64: msg.catalog?.users_dim_b64 || "",
      account_events_b64: msg.catalog?.account_events_b64 || "",
      engagement_events_b64: msg.catalog?.engagement_events_b64 || "",
      account_delta_b64: msg.catalog?.account_delta_b64 || "",
      engagement_delta_b64: msg.catalog?.engagement_delta_b64 || "",
    };
    return applyCatalogPayload(candCatalog, msg.resetEpoch, msg.catalogRev, id, type, t0);
  }

  if (type === "VALIDATE_IMPORT") {
    const rawBytes = msg.transferBuf instanceof ArrayBuffer
      ? new Uint8Array(msg.transferBuf)
      : (msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(msg.bytes || 0));
    const res = callWasm("wh_validate_import", rawBytes, 65536);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "QUERY_AQL") {
    const req = { ...catalog, aql: String(msg.aql || "") };
    const res = callWasm("wh_query_aql", TE.encode(JSON.stringify(req)), 524288);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "SUMMARY_FAST") {
    const res = callWasm("wh_summary_fast", TE.encode(JSON.stringify(catalog)), 65536);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "EXTRACT_ML_SPLIT") {
    const req = {
      engagement_events_b64: catalog.engagement_events_b64,
      engagement_delta_b64: catalog.engagement_delta_b64,
      max_train: msg.maxTrain || 240,
      max_val: msg.maxVal || 140,
    };
    const res = callWasm("wh_extract_ml_split", TE.encode(JSON.stringify(req)), 524288);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "ENCODE_DELTA") {
    const req = { table: msg.table, rows: msg.rows || [] };
    const res = callWasm("wh_encode_delta", TE.encode(JSON.stringify(req)), 262144);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  return { id, type, workerGen, resetEpoch, catalogRev, ok: false, error: `Unknown WH message: ${type}`, ms: 0 };
}

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  try {
    const reply = await handleMsg(msg);
    self.postMessage(reply);
  } catch (e) {
    self.postMessage({
      id: msg.id,
      type: msg.type,
      workerGen,
      resetEpoch,
      catalogRev,
      ok: false,
      error: String(e?.message || e),
      ms: 0,
    });
  }
};

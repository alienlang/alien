// examples/alienpic/playground/web/playground_wh_worker.mjs
// Dedicated ES-module Web Worker hosting alienpic_warehouse.wasm (AlienDW ALNDW1 + SQL-99).
// Echoes (workerGen, resetEpoch, catalogRev) on every response for host 3-tuple admission checks.

const TE = new TextEncoder();
const TD = new TextDecoder();

let exp = null;
let workerGen = 0;
let resetEpoch = 0;
let catalogRev = 0;
let catalog = {
  users_dim_b64: "",
  account_events_b64: "",
  engagement_events_b64: "",
  account_delta_b64: "",
  engagement_delta_b64: "",
};

function callWasm(fnName, inBytes, initCap = 524288) {
  if (!exp) throw new Error("Warehouse Wasm not initialized");
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  const inLen = inBytes.length;
  const inPtr = alloc(Math.max(1, inLen));
  if (!inPtr) throw new Error("warehouse wasm alloc OOM (in)");
  if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
  let cap = initCap;
  let outPtr = alloc(cap);
  if (!outPtr) { free(inPtr, Math.max(1, inLen)); throw new Error("warehouse wasm alloc OOM (out)"); }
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
    return JSON.parse(TD.decode(new Uint8Array(memory.buffer, outPtr, rc)));
  } finally {
    free(inPtr, Math.max(1, inLen));
    free(outPtr, cap);
  }
}

async function handleMsg(msg) {
  const t0 = performance.now();
  const { id, type } = msg;
  if (type === "INIT") {
    workerGen = msg.workerGen | 0;
    resetEpoch = msg.resetEpoch | 0;
    catalogRev = msg.catalogRev | 0;
    let inst;
    if (msg.wasmModule instanceof WebAssembly.Module) {
      inst = await WebAssembly.instantiate(msg.wasmModule, {});
    } else if (msg.wasmBytes) {
      ({ instance: inst } = await WebAssembly.instantiate(msg.wasmBytes, {}));
    } else {
      const resp = await fetch(msg.wasmUrl || "./alienpic_warehouse.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching warehouse wasm`);
      ({ instance: inst } = await WebAssembly.instantiate(await resp.arrayBuffer(), {}));
    }
    exp = inst.exports;
    return { id, type, workerGen, resetEpoch, catalogRev, ok: true, ms: performance.now() - t0 };
  }

  if (type === "LOAD_CATALOG") {
    const candCatalog = {
      users_dim_b64: msg.catalog?.users_dim_b64 || "",
      account_events_b64: msg.catalog?.account_events_b64 || "",
      engagement_events_b64: msg.catalog?.engagement_events_b64 || "",
      account_delta_b64: msg.catalog?.account_delta_b64 || "",
      engagement_delta_b64: msg.catalog?.engagement_delta_b64 || "",
    };
    const summary = callWasm("wh_summary_fast", TE.encode(JSON.stringify(candCatalog)));
    if (!summary.ok) {
      return { id, type, workerGen, resetEpoch, catalogRev, ok: false, data: summary, error: summary.error || "LOAD_CATALOG rejected", ms: performance.now() - t0 };
    }
    resetEpoch = msg.resetEpoch | 0;
    catalogRev = msg.catalogRev | 0;
    catalog = candCatalog;
    return { id, type, workerGen, resetEpoch, catalogRev, ok: true, data: summary, error: "", ms: performance.now() - t0 };
  }

  if (type === "VALIDATE_IMPORT") {
    const rawBytes = msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(msg.bytes || 0);
    const res = callWasm("wh_validate_import", rawBytes, 65536);
    return { id, type, workerGen, resetEpoch, catalogRev, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "QUERY_SQL") {
    const req = { ...catalog, sql: String(msg.sql || "") };
    const res = callWasm("wh_query_sql", TE.encode(JSON.stringify(req)), 524288);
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

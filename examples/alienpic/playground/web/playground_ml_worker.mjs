// examples/alienpic/playground/web/playground_ml_worker.mjs
// Dedicated ES-module Web Worker hosting alienpic_ml.wasm (Alien-ML RecSys DCNv2 + 2-head Virality MLP).

const TE = new TextEncoder();
const TD = new TextDecoder();

let exp = null;
let activePackB64 = "";
let modelGen = 0;

function callWasm(fnName, inBytes, initCap = 524288) {
  if (!exp) throw new Error("ML Wasm not initialized");
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  const inLen = inBytes.length;
  const inPtr = alloc(Math.max(1, inLen));
  if (!inPtr) throw new Error("ml wasm alloc OOM (in)");
  if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
  let cap = initCap;
  let outPtr = alloc(cap);
  if (!outPtr) { free(inPtr, Math.max(1, inLen)); throw new Error("ml wasm alloc OOM (out)"); }
  try {
    let rc = Number(exp[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    if (rc <= -2) {
      free(outPtr, cap);
      cap = -rc - 1;
      outPtr = alloc(cap);
      if (!outPtr) throw new Error("ml wasm alloc OOM (resize)");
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
    let inst;
    if (msg.wasmModule instanceof WebAssembly.Module) {
      inst = await WebAssembly.instantiate(msg.wasmModule, {});
    } else if (msg.wasmBytes) {
      ({ instance: inst } = await WebAssembly.instantiate(msg.wasmBytes, {}));
    } else {
      const resp = await fetch(msg.wasmUrl || "./alienpic_ml.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ml wasm`);
      ({ instance: inst } = await WebAssembly.instantiate(await resp.arrayBuffer(), {}));
    }
    exp = inst.exports;
    if (msg.packB64) {
      activePackB64 = msg.packB64;
      modelGen++;
    }
    return { id, type, ok: true, modelGen, ms: performance.now() - t0 };
  }

  if (type === "SET_PACK") {
    const raw = msg.bytes instanceof Uint8Array ? msg.bytes : new Uint8Array(msg.bytes || 0);
    const v = callWasm("ml_validate_pack", raw, 65536);
    if (!v.ok) return { id, type, ok: false, error: v.error || "Invalid ALNM1 pack", ms: performance.now() - t0 };
    activePackB64 = msg.packB64;
    modelGen++;
    return { id, type, ok: true, modelGen, data: v, ms: performance.now() - t0 };
  }

  if (type === "GET_PACK") {
    return { id, type, ok: true, modelGen, pack_b64: activePackB64, ms: performance.now() - t0 };
  }

  if (type === "CHECK_CONFIG") {
    const res = callWasm("ml_check_config", TE.encode(String(msg.modelSrc || "")), 65536);
    return { id, type, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "INIT_PACK") {
    const req = {
      model_src: String(msg.modelSrc || ""),
      world_priors_json: msg.worldPriorsJson || "",
      seed: msg.seed || 42,
    };
    const res = callWasm("ml_init_pack", TE.encode(JSON.stringify(req)), 262144);
    if (res.ok && res.pack_b64) {
      activePackB64 = res.pack_b64;
      modelGen++;
    }
    return { id, type, ok: !!res.ok, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "TRAIN_STEP") {
    if (typeof msg.expectModelGen === "number" && (msg.expectModelGen | 0) !== modelGen) {
      return { id, type, ok: false, modelGen, error: "Training aborted: model checkpoint was replaced mid-run.", ms: performance.now() - t0 };
    }
    const req = {
      pack_b64: msg.packB64 || activePackB64,
      batch: msg.batch || [],
      lr: msg.lr ?? 0.035,
      optimizer: msg.optimizer || "adamw",
    };
    const res = callWasm("ml_train_step", TE.encode(JSON.stringify(req)), 262144);
    if (res.ok && res.pack_b64) {
      activePackB64 = res.pack_b64;
      modelGen++;
    }
    return { id, type, ok: !!res.ok, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  if (type === "EVAL_SPLIT") {
    const req = { pack_b64: msg.packB64 || activePackB64, rows: msg.rows || [] };
    const res = callWasm("ml_eval_split", TE.encode(JSON.stringify(req)), 131072);
    return { id, type, ok: !!res.ok, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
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
    return { id, type, ok: !!res.ok, modelGen, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  return { id, type, ok: false, error: `Unknown ML message: ${type}`, ms: 0 };
}

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  try {
    self.postMessage(await handleMsg(msg));
  } catch (e) {
    self.postMessage({ id: msg.id, type: msg.type, ok: false, modelGen, error: String(e?.message || e), ms: 0 });
  }
};

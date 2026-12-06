// examples/alienpic/playground/web/playground_llm_worker.mjs
// On-demand, unloadable ES-module Web Worker hosting alienpic_llm.wasm (KV-cached Mini-GPT).
// Emits terminal status ("complete" | "truncated" | "error") bound to llmGenId so the host
// never triggers agentic tool side effects on stopped or truncated generations.

const TE = new TextEncoder();
const TD = new TextDecoder();

let exp = null;
let packB64 = "";
let packMeta = null;

function callWasm(fnName, inBytes, initCap = 262144) {
  if (!exp) throw new Error("LLM Wasm not initialized");
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  const inLen = inBytes.length;
  const inPtr = alloc(Math.max(1, inLen));
  if (!inPtr) throw new Error("llm wasm alloc OOM (in)");
  if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
  let cap = initCap;
  let outPtr = alloc(cap);
  if (!outPtr) { free(inPtr, Math.max(1, inLen)); throw new Error("llm wasm alloc OOM (out)"); }
  try {
    let rc = Number(exp[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    if (rc <= -2) {
      free(outPtr, cap);
      cap = -rc - 1;
      outPtr = alloc(cap);
      if (!outPtr) throw new Error("llm wasm alloc OOM (resize)");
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
      const resp = await fetch(msg.wasmUrl || "./alienpic_llm.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching llm wasm`);
      ({ instance: inst } = await WebAssembly.instantiate(await resp.arrayBuffer(), {}));
    }
    exp = inst.exports;
    if (msg.packBytes) {
      const raw = msg.packBytes instanceof Uint8Array ? msg.packBytes : new Uint8Array(msg.packBytes);
      const v = callWasm("llm_validate_pack", raw, 65536);
      if (!v.ok) return { id, type, ok: false, error: v.error || "Invalid LLM ALNM1 pack", ms: performance.now() - t0 };
      packMeta = v;
      packB64 = msg.packB64;
    }
    return { id, type, ok: true, data: packMeta, ms: performance.now() - t0 };
  }

  if (type === "GENERATE") {
    const llmGenId = msg.llmGenId | 0;
    const rawPrompt = String(msg.prompt || "").trim().slice(0, 200);
    const fullPrompt = rawPrompt.startsWith("U: ") ? rawPrompt : `U: ${rawPrompt}\nA: `;
    const req = {
      pack_b64: msg.packB64 || packB64,
      prompt: fullPrompt,
      max_new_tokens: Math.min(48, Math.max(1, msg.maxNewTokens || 32)),
      temperature: msg.temperature ?? 0.0,
      seed: msg.seed || 7,
      json_grammar: !!msg.jsonGrammar,
    };
    const res = callWasm("llm_generate", TE.encode(JSON.stringify(req)), 131072);
    const dt = performance.now() - t0;
    if (!res.ok) {
      return { id, type, llmGenId, ok: false, status: "error", error: res.error || "generation failed", ms: dt };
    }
    let parsedTool = null;
    if (res.status === "complete") {
      try {
        const obj = JSON.parse(String(res.text || "").trim());
        if (obj && typeof obj === "object" && !Array.isArray(obj) && typeof obj.tool === "string") {
          parsedTool = obj;
        }
      } catch {
        // Invalid JSON -> stays null, treated as no-op
      }
    }
    return {
      id,
      type,
      llmGenId,
      ok: true,
      status: res.status || "truncated",
      text: res.text || "",
      parsedTool,
      prompt_tokens: res.prompt_tokens || 0,
      gen_tokens: res.gen_tokens || 0,
      tok_per_sec: dt > 0 ? (res.gen_tokens || 0) / (dt / 1000) : 0,
      ms: dt,
    };
  }

  if (type === "PARITY_CHECK") {
    const req = { pack_b64: msg.packB64 || packB64, token_ids: msg.tokenIds || [85, 58, 32, 115, 104, 111, 119] };
    const res = callWasm("llm_parity_check", TE.encode(JSON.stringify(req)), 65536);
    return { id, type, ok: !!res.ok, data: res, error: res.error || "", ms: performance.now() - t0 };
  }

  return { id, type, ok: false, error: `Unknown LLM message: ${type}`, ms: 0 };
}

self.onmessage = async (ev) => {
  const msg = ev.data || {};
  try {
    self.postMessage(await handleMsg(msg));
  } catch (e) {
    self.postMessage({ id: msg.id, type: msg.type, llmGenId: msg.llmGenId | 0, ok: false, status: "error", error: String(e?.message || e), ms: 0 });
  }
};

// examples/alienpic/playground/web/playground_llm_worker.mjs
// On-demand, unloadable ES-module Web Worker hosting alienpic_llm.wasm (KV-cached Mini-GPT).
// Emits terminal status ("complete" | "truncated" | "error") bound to llmGenId so the host
// never triggers agentic tool side effects on stopped or truncated generations.

import { compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const LLM_RECYCLE_BYTES = 64 * 1024 * 1024;
const LLM_LARGE_THRESHOLD = 48 * 1024 * 1024;

let wasmCaller = null;
let packB64 = "";
let packMeta = null;

function callWasm(fnName, inBytes, initCap = 262144) {
  if (!wasmCaller) throw new Error("LLM Wasm not initialized");
  return wasmCaller.callJson(fnName, inBytes, { initCap });
}

async function handleMsg(msg) {
  const t0 = performance.now();
  const { id, type } = msg;
  if (type === "INIT") {
    let mod;
    if (msg.wasmModule instanceof WebAssembly.Module) {
      mod = msg.wasmModule;
    } else if (msg.wasmBytes) {
      mod = await compileWasmModule(msg.wasmBytes);
    } else {
      const resp = await fetch(msg.wasmUrl || "./alienpic_llm.wasm");
      if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching llm wasm`);
      mod = await compileWasmModule(await resp.arrayBuffer());
    }
    wasmCaller = createStatelessWasmCaller({
      module: mod,
      maxLinearBytes: LLM_RECYCLE_BYTES,
      largePayloadThreshold: LLM_LARGE_THRESHOLD,
      label: "llm",
    });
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

  if (type === "EVAL_LOGITS") {
    const req = { pack_b64: msg.packB64 || packB64, token_ids: msg.tokenIds || [85, 58, 32, 115, 104, 111, 119] };
    const res = callWasm("llm_eval_logits", TE.encode(JSON.stringify(req)), 262144);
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

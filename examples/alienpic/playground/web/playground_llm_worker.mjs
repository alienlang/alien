// examples/alienpic/playground/web/playground_llm_worker.mjs
// Thin Worker hosting alienpic_llm.wasm (Mini-GPT); routing, framing, clamps & replies run in Pure-Alien llmw_step.

import { attachWorkerLoop, initWorkerWasmCaller, plain, rawTransferBytes } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder(), LLM_EXPORTS = new Set(["llm_validate_pack", "llm_generate", "llm_eval_logits"]);
const FIELDS = { __proto__: null, INIT: ["hasPack"], EVAL_LOGITS: ["tokenIds"], // exact msg fields llmw_step reads
  GENERATE: "prompt maxNewTokens temperature seed jsonGrammar llmGenId".split(" ") };
let wasmCaller = null, packB64 = "", packMeta = null;

attachWorkerLoop(async (msg, { pgCoreCall }) => {
  const t0 = performance.now(), { id, type, packBytes, packB64: pk } = msg;
  if (type === "INIT") {
    wasmCaller = await initWorkerWasmCaller(msg, "./alienpic_llm.wasm", { maxLinearBytes: 64 << 20,
      largePayloadThreshold: 48 << 20, label: "llm" });
  }
  const pick = (k) => [k, k === "hasPack" ? !!packBytes : msg[k]];
  const base = { msg: Object.fromEntries([["type", type], ...(FIELDS[type] ?? []).map(pick)]), meta: packMeta };
  let s = pgCoreCall("llmw_step", base);
  if (s?.call !== undefined) { // one allowlisted LLM Wasm call; the large ALNM1 pack never enters Alien
    const { fn, req, cap } = plain(s.call) && LLM_EXPORTS.has(s.call.fn) && plain(s.k) ? s.call : {};
    if (!fn) throw new Error("llmw_step: unexpected LLM Wasm call (fail-closed)");
    const input = req ? TE.encode(JSON.stringify({ ...req, pack_b64: pk || packB64 }))
      : rawTransferBytes({ bytes: packBytes });
    if (!wasmCaller) throw new Error("LLM Wasm not initialized");
    const res = wasmCaller.callJson(fn, input, { initCap: cap });
    s = pgCoreCall("llmw_step", { ...base, k: s.k, res, ms: performance.now() - t0 });
  }
  if (s?.ok !== true || s.call !== undefined || !plain(s.reply)) throw new Error(s?.error || "llmw_step: bad reply");
  if (s.adopt === true) [packMeta, packB64] = [s.reply.data, pk];
  return { id, type, ms: performance.now() - t0, ...s.reply };
}, (m) => ({ llmGenId: typeof m.llmGenId === "number" ? m.llmGenId | 0 : 0, status: "error" }), // non-throwing
  import("./playground_core_bridge.mjs"));

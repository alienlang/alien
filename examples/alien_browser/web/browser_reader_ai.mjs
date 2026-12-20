// examples/alien_browser/web/browser_reader_ai.mjs -- Thin Opt-In Lazy On-Device Reader AI Bridge
// Strictly lazy-loaded on "AI Summarize"; parsing, HTML stripping, and summarization run in alien_browser_media.wasm.

const GIB = 1024 ** 3;
const SIMD_PROBE = new Uint8Array([0,97,115,109,1,0,0,0,1,7,1,96,2,123,123,1,123,3,2,1,0,10,11,1,9,0,32,0,32,1,253,156,1,11]);
const RELAXED_PROBE = new Uint8Array([0,97,115,109,1,0,0,0,1,8,1,96,3,123,123,123,1,123,3,2,1,0,10,13,1,11,0,32,0,32,1,32,2,253,147,2,11]);

let boundMediaWasm = null;
export const setReaderAiMediaWasm = (mw) => { boundMediaWasm = mw || null; };

const needWasm = (mw, fn) => {
  const w = mw || boundMediaWasm;
  if (!w?.e || typeof w.e[fn] !== "function") throw new Error(`ERR_NOSYS: ${fn} requires alien_browser_media.wasm`);
  return w;
};

export const detectAmpkWasmTier = () =>
  typeof WebAssembly !== "object" || typeof WebAssembly.validate !== "function" ? "none"
    : WebAssembly.validate(RELAXED_PROBE) ? "relaxed"
    : WebAssembly.validate(SIMD_PROBE) ? "simd128" : "none";

export function defaultAmpkCeilingBytes(nav) {
  const n = nav !== undefined ? nav : (typeof navigator !== "undefined" ? navigator : null);
  const dm = typeof n?.deviceMemory === "number" ? n.deviceMemory : NaN;
  return Number.isFinite(dm) && dm > 0 ? Math.min(Math.floor((dm / 2) * GIB), 4 * GIB) : GIB;
}

const withTierMeta = (res) => ({ ...res, wasmTier: detectAmpkWasmTier(), ceilingBytes: defaultAmpkCeilingBytes() });

export function parseWasmInitialMemoryBytes(bytes, mw = null) {
  const u = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  const w = needWasm(mw, "browser_media_wasm_init_mem_bytes");
  const rc = w.withStrings([u], ([p, len]) => Number(w.e.browser_media_wasm_init_mem_bytes(p.v, len)));
  if (rc < 0) throw new Error("ERR_FORMAT: invalid wasm v1 memory section");
  return rc;
}

export function inspectAmpkPrefix(bytes, mw = null) {
  const u = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  const w = needWasm(mw, "browser_media_inspect_ampk_json");
  const res = w.withStrings([u], (b) => w.callJson("browser_media_inspect_ampk_json", b));
  return res?.ok ? withTierMeta(res) : (res || { ok: false, error: "ERR_FORMAT: invalid AMPK prefix" });
}

export function summarizeReaderText(rawText, { maxBullets = 3, title = "", wasm = null } = {}) {
  const w = needWasm(wasm, "browser_media_summarize_reader_json");
  const k = Number.isFinite(maxBullets) ? Math.floor(maxBullets) : 3;
  const res = w.withStrings([String(rawText || "").slice(0, 131072), String(title || "").slice(0, 4096)], (r, t) =>
    w.callJson("browser_media_summarize_reader_json", [...r, ...t, BigInt(k)]));
  if (!res?.ok) throw new Error("ERR_IO: reader summary failed");
  return withTierMeta(res);
}

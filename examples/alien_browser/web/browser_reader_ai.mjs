// examples/alien_browser/web/browser_reader_ai.mjs -- Thin Opt-In Lazy On-Device Reader AI Bridge
// Strictly lazy-loaded ONLY when the user clicks "AI Summarize" in Reader Mode (0 B cold-boot cost).
// Hardware capability probes (`WebAssembly.validate` + `navigator.deviceMemory`) stay in JS;
// Wasm memory-header parsing, `.ampk` header validation, HTML stripping, and extractive summarization
// execute natively inside compiled Pure-Alien `alien_browser_media.wasm` (0 Wasm imports).

const GIB = 1024 * 1024 * 1024;
const SIMD_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x07, 0x01, 0x60, 0x02, 0x7b, 0x7b, 0x01,
  0x7b, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0b, 0x01, 0x09, 0x00, 0x20, 0x00, 0x20, 0x01, 0xfd, 0x9c, 0x01, 0x0b,
]);
const RELAXED_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x01, 0x60, 0x03, 0x7b, 0x7b, 0x7b,
  0x01, 0x7b, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0d, 0x01, 0x0b, 0x00, 0x20, 0x00, 0x20, 0x01, 0x20,
  0x02, 0xfd, 0x93, 0x02, 0x0b,
]);

let boundMediaWasm = null;

export function setReaderAiMediaWasm(mw) {
  boundMediaWasm = mw || null;
}

function needWasm(mw, fn) {
  const w = mw || boundMediaWasm;
  if (!w || !w.e || typeof w.e[fn] !== "function") throw new Error(`ERR_NOSYS: ${fn} requires alien_browser_media.wasm`);
  return w;
}

export function detectAmpkWasmTier() {
  if (typeof WebAssembly !== "object" || typeof WebAssembly.validate !== "function") return "none";
  if (WebAssembly.validate(RELAXED_PROBE)) return "relaxed";
  if (WebAssembly.validate(SIMD_PROBE)) return "simd128";
  return "none";
}

export function defaultAmpkCeilingBytes(nav) {
  const n = nav !== undefined ? nav : (typeof navigator !== "undefined" ? navigator : null);
  const dm = n && typeof n.deviceMemory === "number" ? n.deviceMemory : NaN;
  return Number.isFinite(dm) && dm > 0 ? Math.min(Math.floor((dm / 2) * GIB), 4 * GIB) : GIB;
}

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
  if (!res || !res.ok) return res || { ok: false, error: "ERR_FORMAT: invalid AMPK prefix" };
  return { ...res, wasmTier: detectAmpkWasmTier(), ceilingBytes: defaultAmpkCeilingBytes() };
}

export function summarizeReaderText(rawText, { maxBullets = 3, title = "", wasm = null } = {}) {
  const w = needWasm(wasm, "browser_media_summarize_reader_json");
  const k = Number.isFinite(maxBullets) ? Math.floor(maxBullets) : 3;
  const bounded = String(rawText || "").slice(0, 131072);
  const res = w.withStrings([bounded, String(title || "").slice(0, 4096)], (r, t) =>
    w.callJson("browser_media_summarize_reader_json", [...r, ...t, BigInt(k)]));
  if (!res || !res.ok) throw new Error("ERR_IO: reader summary failed");
  return { ...res, wasmTier: detectAmpkWasmTier(), ceilingBytes: defaultAmpkCeilingBytes() };
}

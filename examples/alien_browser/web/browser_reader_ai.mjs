// examples/alien_browser/web/browser_reader_ai.mjs -- Thin Opt-In Lazy On-Device Reader AI Bridge
// Strictly lazy-loaded on "AI Summarize"; parsing, HTML stripping, and summarization run in alien_browser_media.wasm.

import { requireMedia, boundedUtf8 } from "./browser_wasm_host.mjs?v=18.4";
const GIB = 1024 ** 3;
const SIMD_PROBE = new Uint8Array([0,97,115,109,1,0,0,0,1,7,1,96,2,123,123,1,123,3,2,1,0,10,11,1,9,0,32,0,32,1,253,156,1,11]);
const RELAXED_PROBE = new Uint8Array([0,97,115,109,1,0,0,0,1,8,1,96,3,123,123,123,1,123,3,2,1,0,10,13,1,11,0,32,0,32,1,32,2,253,147,2,11]);

let boundMediaWasm = null;
export const setReaderAiMediaWasm = (mw) => { boundMediaWasm = mw || null; };
const needWasm = (mw, fn) => requireMedia(mw || boundMediaWasm, fn);
const toU8 = (b) => (b instanceof Uint8Array ? b : new Uint8Array(b));

export const detectAmpkWasmTier = () =>
  typeof WebAssembly !== "object" || typeof WebAssembly.validate !== "function" ? "none"
    : WebAssembly.validate(RELAXED_PROBE) ? "relaxed" : WebAssembly.validate(SIMD_PROBE) ? "simd128" : "none";

export function defaultAmpkCeilingBytes(nav) {
  const dm = (nav !== undefined ? nav : (typeof navigator !== "undefined" ? navigator : null))?.deviceMemory;
  return typeof dm === "number" && Number.isFinite(dm) && dm > 0 ? Math.min(Math.floor((dm / 2) * GIB), 4 * GIB) : GIB;
}
const withTierMeta = (res) => ({ ...res, wasmTier: detectAmpkWasmTier(), ceilingBytes: defaultAmpkCeilingBytes() });

export function parseWasmInitialMemoryBytes(bytes, mw = null) {
  const fn = "browser_media_wasm_init_mem_bytes", rc = needWasm(mw, fn).callStrRc(fn, [toU8(bytes)]);
  if (rc < 0) throw new Error("ERR_FORMAT: invalid wasm v1 memory section");
  return rc;
}

export function inspectAmpkPrefix(bytes, mw = null) {
  const fn = "browser_media_inspect_ampk_json", res = needWasm(mw, fn).callStrJson(fn, [toU8(bytes)]);
  return res?.ok ? withTierMeta(res) : (res || { ok: false, error: "ERR_FORMAT: invalid AMPK prefix" });
}

export function summarizeReaderText(rawText, { maxBullets = 3, title = "", wasm = null } = {}) {
  const fn = "browser_media_summarize_reader_json", w = needWasm(wasm, fn);
  const k = Number.isFinite(maxBullets) ? Math.floor(maxBullets) : 3;
  const res = w.callStrJson(fn, [boundedUtf8(rawText, 131072), boundedUtf8(title, 4096)], [BigInt(k)]);
  if (!res?.ok) throw new Error("ERR_IO: reader summary failed");
  return withTierMeta(res);
}

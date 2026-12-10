// examples/alien_browser/web/browser_reader_ai.mjs -- Opt-In Lazy On-Device Reader AI Summarize Module
// Strictly lazy-loaded ONLY when the user clicks "AI Summarize" in Reader Mode (0 B cold-boot cost).
// Reuses the exact Wasm32 SIMD128 / Relaxed-SIMD probes, pre-instantiation Memory section validator, and
// device-memory ceiling guards from `ext/ml_mobile/ampk_wasm_loader.js` (`db7666b64`, ML-Mobile Wave 3).
// Supports:
//   1. Hardware capability detection (`relaxed` | `simd128` | `none`) + strict `.ampk` header/budget checks
//      for local user-selected quantized models (SmolLM2 / Qwen2.5 / Qwen3, zero network fetches).
//   2. Instant deterministic offline extractive summarization (TF + lead-position scoring, bounded <= 64 KiB)
//      when no local `.ampk` weights are attached.

const PAGE = 65536;
const GIB = 1024 * 1024 * 1024;
const AMPK_MAGIC = [0x41, 0x4d, 0x50, 0x4b]; // "AMPK"

const SIMD_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x07, 0x01, 0x60, 0x02, 0x7b, 0x7b, 0x01,
  0x7b, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0b, 0x01, 0x09, 0x00, 0x20, 0x00, 0x20, 0x01, 0xfd, 0x9c, 0x01, 0x0b,
]);

const RELAXED_PROBE = new Uint8Array([
  0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x01, 0x60, 0x03, 0x7b, 0x7b, 0x7b,
  0x01, 0x7b, 0x03, 0x02, 0x01, 0x00, 0x0a, 0x0d, 0x01, 0x0b, 0x00, 0x20, 0x00, 0x20, 0x01, 0x20,
  0x02, 0xfd, 0x93, 0x02, 0x0b,
]);

const STOPWORDS = new Set([
  "the", "and", "for", "that", "with", "this", "from", "are", "was", "were", "have", "has", "had",
  "not", "but", "you", "your", "can", "will", "all", "into", "over", "more", "than", "also", "its",
  "they", "their", "them", "been", "being", "about", "which", "when", "what", "where", "there",
]);

export function detectAmpkWasmTier() {
  if (typeof WebAssembly !== "object" || typeof WebAssembly.validate !== "function") return "none";
  if (WebAssembly.validate(RELAXED_PROBE)) return "relaxed";
  if (WebAssembly.validate(SIMD_PROBE)) return "simd128";
  return "none";
}

export function defaultAmpkCeilingBytes(nav) {
  const n = nav !== undefined ? nav : (typeof navigator !== "undefined" ? navigator : null);
  const dm = n && typeof n.deviceMemory === "number" ? n.deviceMemory : NaN;
  if (Number.isFinite(dm) && dm > 0) return Math.min(Math.floor((dm / 2) * GIB), 4 * GIB);
  return GIB;
}

// Strict pre-instantiation Wasm v1 Memory section extent check (mirrors `ampk_wasm_loader.js` Section 7.9).
export function parseWasmInitialMemoryBytes(bytes) {
  const u = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  if (u.length < 8 || u[0] !== 0 || u[1] !== 0x61 || u[2] !== 0x73 || u[3] !== 0x6d ||
      u[4] !== 1 || u[5] !== 0 || u[6] !== 0 || u[7] !== 0) {
    throw new Error("ERR_FORMAT: invalid wasm v1 header");
  }
  let p = 8;
  const uleb = (lim) => {
    let v = 0;
    let s = 0;
    for (let i = 0; i < 5; i += 1) {
      if (p >= lim) throw new Error("ERR_FORMAT: truncated leb128");
      const b = u[p++];
      if (i === 4 && (b & 0xf0) !== 0) throw new Error("ERR_FORMAT: uleb32 overflow");
      v |= (b & 0x7f) << s;
      if ((b & 0x80) === 0) return v >>> 0;
      s += 7;
    }
    throw new Error("ERR_FORMAT: bad leb128");
  };
  let initPages = null;
  while (p < u.length) {
    const id = u[p++];
    const sz = uleb(u.length);
    const end = p + sz;
    if (end > u.length) throw new Error("ERR_FORMAT: truncated wasm section");
    if (id === 5) {
      if (initPages !== null) throw new Error("ERR_FORMAT: duplicate memory section");
      const cnt = uleb(end);
      if (cnt !== 1) throw new Error("ERR_FORMAT: expected single wasm32 memory");
      if (p >= end) throw new Error("ERR_FORMAT: truncated memory limits");
      const flags = u[p++];
      if ((flags & ~0x01) !== 0) throw new Error("ERR_FORMAT: shared/64-bit/unknown memory flags forbidden");
      initPages = uleb(end);
      if ((flags & 0x01) !== 0) uleb(end);
      if (p !== end) throw new Error("ERR_FORMAT: trailing bytes in memory section");
    }
    p = end;
  }
  if (initPages === null) throw new Error("ERR_FORMAT: missing memory section");
  return initPages * PAGE;
}

// Inspect a local `.ampk` header prefix (`16..1152` B) fail-closed before staging weights.
export function inspectAmpkPrefix(bytes) {
  const u = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  if (u.length < 16 || u.length > 1152) return { ok: false, error: "ERR_FORMAT: .ampk prefix must be 16..1152 B" };
  for (let i = 0; i < 4; i += 1) {
    if (u[i] !== AMPK_MAGIC[i]) return { ok: false, error: "ERR_FORMAT: invalid AMPK magic" };
  }
  const dv = new DataView(u.buffer, u.byteOffset, u.byteLength);
  const version = dv.getUint32(4, true);
  return {
    ok: true,
    version,
    bytes: u.byteLength,
    wasmTier: detectAmpkWasmTier(),
    ceilingBytes: defaultAmpkCeilingBytes(),
  };
}

// Deterministic bounded offline extractive key-sentence summarizer (<= 64 KiB, <= 512 sentences, ReDoS-free).
export function summarizeReaderText(rawText, { maxBullets = 3, title = "" } = {}) {
  const text = String(rawText || "").slice(0, 65536).replace(/\s+/g, " ").trim();
  const tier = detectAmpkWasmTier();
  const ceilingBytes = defaultAmpkCeilingBytes();
  if (!text) {
    return { ok: true, mode: "extractive", wasmTier: tier, ceilingBytes, title, bullets: [], sentences: 0 };
  }
  // Linear sentence split (no backtracking regex).
  const sents = [];
  let start = 0;
  for (let i = 0; i < text.length && sents.length < 512; i += 1) {
    const ch = text.charCodeAt(i);
    if ((ch === 46 || ch === 33 || ch === 63) && (i + 1 === text.length || text.charCodeAt(i + 1) === 32)) {
      const s = text.slice(start, i + 1).trim();
      if (s.length >= 20) sents.push(s);
      start = i + 1;
    }
  }
  if (start < text.length && sents.length < 512) {
    const tail = text.slice(start).trim();
    if (tail.length >= 16) sents.push(tail);
  }
  if (sents.length === 0) {
    return { ok: true, mode: "extractive", wasmTier: tier, ceilingBytes, title, bullets: [text.slice(0, 220)], sentences: 1 };
  }
  // Term frequency across non-stopword tokens.
  const tf = new Map();
  const tokWords = (s) => {
    const out = [];
    let cur = "";
    for (let i = 0; i < s.length; i += 1) {
      const c = s.charCodeAt(i);
      const lo = c >= 65 && c <= 90 ? c + 32 : c;
      if ((lo >= 97 && lo <= 122) || (lo >= 48 && lo <= 57)) cur += String.fromCharCode(lo);
      else if (cur.length > 0) {
        if (cur.length >= 3 && !STOPWORDS.has(cur)) out.push(cur);
        cur = "";
      }
    }
    if (cur.length >= 3 && !STOPWORDS.has(cur)) out.push(cur);
    return out;
  };
  const sentWords = sents.map((s) => {
    const ws = tokWords(s);
    for (const w of ws) tf.set(w, (tf.get(w) || 0) + 1);
    return ws;
  });
  const wantK = Number.isFinite(maxBullets) ? Math.floor(maxBullets) : 3;
  const k = Math.max(1, Math.min(wantK, sents.length));
  const scored = sents.map((s, idx) => {
    const ws = sentWords[idx];
    let score = idx === 0 ? 1.5 : (idx <= 2 ? 0.6 : 0);
    for (const w of ws) score += (tf.get(w) || 0);
    score = ws.length > 0 ? score / Math.sqrt(ws.length) : 0;
    return { idx, score, text: s.length > 220 ? `${s.slice(0, 217)}...` : s };
  });
  scored.sort((a, b) => (b.score !== a.score ? b.score - a.score : a.idx - b.idx));
  const top = scored.slice(0, k).sort((a, b) => a.idx - b.idx);
  return {
    ok: true,
    mode: "extractive-offline",
    wasmTier: tier,
    ceilingBytes,
    title,
    sentences: sents.length,
    bullets: top.map((x) => x.text),
  };
}

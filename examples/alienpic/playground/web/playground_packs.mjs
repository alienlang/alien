// examples/alienpic/playground/web/playground_packs.mjs
// Thin browser Fetch + Cache API + WebCrypto SHA-256 pack loader with framed read-only lockout.

import { base64ToBytes, bytesToBase64 } from "./playground_wasm_rt.mjs";
export { base64ToBytes, bytesToBase64 };

const CACHE_NAME = "alienpic-playground-packs-v2";
export const MAX_IMPORT_ALNDW_BYTES = 8 * 1024 * 1024;
export const MAX_IMPORT_ALNM_BYTES = 4 * 1024 * 1024;
const MAX_PACK_DOWNLOAD_BYTES = 8 * 1024 * 1024;

async function readResponseBounded(resp, maxBytes, onProgress = null) {
  const cap = Math.min(MAX_PACK_DOWNLOAD_BYTES, Math.max(1, maxBytes || MAX_PACK_DOWNLOAD_BYTES));
  const cl = Number(resp.headers?.get?.("content-length") || 0);
  if (cl > cap) {
    try { await resp.body?.cancel?.(); } catch { /* ignore */ }
    throw new Error(`Pack content-length (${cl} B) exceeds cap (${cap} B)`);
  }
  if (resp.body?.getReader) {
    const reader = resp.body.getReader();
    const chunks = [];
    let received = 0;
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        received += value.length;
        if (received > cap) { await reader.cancel(); throw new Error(`Pack stream exceeded byte cap (${cap} B)`); }
        chunks.push(value);
        onProgress?.(received, cap);
      }
    } finally {
      try { reader.releaseLock(); } catch { /* ignore */ }
    }
    const bytes = new Uint8Array(received);
    let off = 0;
    for (const c of chunks) { bytes.set(c, off); off += c.length; }
    return bytes;
  }
  const bytes = new Uint8Array(await resp.arrayBuffer());
  if (bytes.length > cap) throw new Error(`Pack size (${bytes.length} B) exceeds cap (${cap} B)`);
  onProgress?.(bytes.length, cap);
  return bytes;
}

export function isFramedReadOnly(win = typeof window !== "undefined" ? window : null) {
  if (!win) return false;
  try { return win.top !== win.self; } catch { return true; }
}

export async function sha256Hex(bytes) {
  const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  if (globalThis.crypto?.subtle) {
    const buf = await globalThis.crypto.subtle.digest("SHA-256", u8);
    return Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, "0")).join("");
  }
  const { createHash } = await import("node:crypto");
  return createHash("sha256").update(u8).digest("hex");
}

export function createPackManager({
  packsBase = "./packs/",
  framedReadOnly = isFramedReadOnly(),
  fetchImpl = typeof fetch === "function" ? fetch.bind(globalThis) : null,
  cachesImpl = typeof caches !== "undefined" ? caches : null,
} = {}) {
  const memCache = new Map();
  let manifest = null, manifestPromise = null;

  async function loadManifest() {
    if (manifest) return manifest;
    if (manifestPromise) return manifestPromise;
    if (!fetchImpl) throw new Error("fetch unavailable");
    manifestPromise = (async () => {
      try {
        const r = await fetchImpl(`${packsBase}manifest.json`, { cache: "no-cache" });
        if (!r.ok) throw new Error(`HTTP ${r.status} loading packs/manifest.json`);
        manifest = await r.json();
        return manifest;
      } finally { manifestPromise = null; }
    })();
    return manifestPromise;
  }

  async function loadPack(key, { onProgress = null, optional = false, preCacheCheck = null } = {}) {
    if (optional && framedReadOnly) throw new Error("Optional pack downloads are disabled inside framed read-only preview. Open in a new tab.");
    const entry = (await loadManifest()).packs?.[key];
    if (!entry) throw new Error(`Unknown pack key: ${key}`);
    const url = `${packsBase}${entry.file}`, cacheKey = `${key}:${entry.sha256}`;
    if (memCache.has(cacheKey)) {
      const cached = memCache.get(cacheKey);
      onProgress?.(cached.length, cached.length);
      return { bytes: cached, entry, fromCache: true };
    }
    const maxBytes = entry.bytes ? Math.min(entry.bytes, MAX_PACK_DOWNLOAD_BYTES) : MAX_PACK_DOWNLOAD_BYTES;
    if (!framedReadOnly && cachesImpl) {
      try {
        const cache = await cachesImpl.open(CACHE_NAME);
        const hit = await cache.match(url);
        if (hit?.ok) {
          const bytes = await readResponseBounded(hit, maxBytes, onProgress);
          if (bytes.length === entry.bytes && (await sha256Hex(bytes)) === entry.sha256) {
            memCache.set(cacheKey, bytes);
            return { bytes, entry, fromCache: true };
          }
          await cache.delete(url);
        }
      } catch { /* fall back to network */ }
    }
    if (!fetchImpl) throw new Error("fetch unavailable");
    const resp = await fetchImpl(url);
    if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ${entry.file}`);
    const bytes = await readResponseBounded(resp, maxBytes, onProgress);
    if (entry.bytes && bytes.length !== entry.bytes) throw new Error(`Pack ${entry.file} size mismatch: got ${bytes.length}, expected ${entry.bytes}`);
    const digest = await sha256Hex(bytes);
    if (digest !== entry.sha256) throw new Error(`Pack ${entry.file} SHA-256 mismatch: got ${digest.slice(0, 12)}, expected ${entry.sha256.slice(0, 12)}`);
    if (typeof preCacheCheck === "function") { const p = preCacheCheck(); if (p?.then) await p; }
    memCache.set(cacheKey, bytes);
    if (!framedReadOnly && cachesImpl) {
      let cache = null;
      try { cache = await cachesImpl.open(CACHE_NAME); } catch { cache = null; }
      if (cache) {
        if (typeof preCacheCheck === "function") {
          try { const p2 = preCacheCheck(); if (p2?.then) await p2; } catch (e) { memCache.delete(cacheKey); throw e; }
        }
        try { await cache.put(url, new Response(bytes, { headers: { "Content-Type": "application/octet-stream", "X-Pack-SHA256": digest } })); } catch { /* quota */ }
      }
    }
    return { bytes, entry, fromCache: false };
  }

  async function readLocalImportFile(file, kind) {
    if (framedReadOnly) throw new Error("Local file import is disabled in framed read-only preview.");
    const cap = kind === "alndw" ? MAX_IMPORT_ALNDW_BYTES : MAX_IMPORT_ALNM_BYTES;
    if (!file || typeof file.arrayBuffer !== "function") throw new Error("Invalid file selection.");
    if (file.size <= 0 || file.size > cap) throw new Error(`File ${file.name} (${file.size} B) exceeds ${kind.toUpperCase()} cap (${cap} B).`);
    const bytes = new Uint8Array(await file.arrayBuffer());
    if (bytes.length > cap) throw new Error(`File ${file.name} exceeds ${kind.toUpperCase()} cap (${cap} B).`);
    return { name: file.name, bytes, sha256: await sha256Hex(bytes) };
  }

  return {
    isFramedReadOnly: () => framedReadOnly,
    loadManifest, loadPack, readLocalImportFile,
    async clearCache() {
      memCache.clear();
      if (!framedReadOnly && cachesImpl) try { await cachesImpl.delete(CACHE_NAME); } catch { /* ignore */ }
    },
  };
}

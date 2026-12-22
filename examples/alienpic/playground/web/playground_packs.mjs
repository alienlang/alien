// examples/alienpic/playground/web/playground_packs.mjs
// Thin browser Fetch + Cache API + WebCrypto SHA-256 pack loader backed by Pure-Alien pg_packs_core.aln.

import { base64ToBytes, bytesToBase64 } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";
export { base64ToBytes, bytesToBase64 };

const CACHE_NAME = "alienpic-playground-packs-v2";
export const MAX_IMPORT_ALNDW_BYTES = 8 * 1024 * 1024;
export const MAX_IMPORT_ALNM_BYTES = 4 * 1024 * 1024;

async function readResponseBounded(resp, maxBytes, onProgress = null) {
  const cap = Math.max(1, maxBytes || MAX_IMPORT_ALNDW_BYTES);
  const cl = Number(resp.headers?.get?.("content-length") || 0);
  if (cl > cap) { try { await resp.body?.cancel?.(); } catch {} throw new Error(`Pack content-length (${cl} B) exceeds cap (${cap} B)`); }
  if (resp.body?.getReader) {
    const reader = resp.body.getReader(), chunks = [];
    let received = 0;
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        received += value.length;
        if (received > cap) { await reader.cancel(); throw new Error(`Pack stream exceeded byte cap (${cap} B)`); }
        chunks.push(value); onProgress?.(received, cap);
      }
    } finally { try { reader.releaseLock(); } catch {} }
    const bytes = new Uint8Array(received);
    for (let i = 0, off = 0; i < chunks.length; off += chunks[i++].length) bytes.set(chunks[i], off);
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
  packsBase = "./packs/", framedReadOnly = isFramedReadOnly(),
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
        return (manifest = await r.json());
      } finally { manifestPromise = null; }
    })();
    return manifestPromise;
  }

  async function loadPack(key, opts = {}) {
    const k = String(key), onProgress = opts?.onProgress ?? null, optional = Boolean(opts?.optional), preCacheCheck = opts?.preCacheCheck ?? null;
    if (optional && framedReadOnly) throw new Error("Optional pack downloads are disabled inside framed read-only preview. Open in a new tab.");
    const man = await loadManifest();
    const rawPacks = man?.packs, packsObj = rawPacks && typeof rawPacks === "object" ? rawPacks : null;
    const entry = packsObj && Object.prototype.hasOwnProperty.call(packsObj, k) ? packsObj[k] : null;
    const plan = pgCoreCall("pack_plan_load", { entry, key: k, optional, framedReadOnly: Boolean(framedReadOnly), packsBase });
    if (!plan.ok) throw new Error(plan.error);
    const { url, cacheKey, maxBytes, expectedBytes, expectedSha256, file } = plan;
    const hitMem = memCache.get(cacheKey);
    if (hitMem && hitMem.sha256 === expectedSha256 && hitMem.expectedBytes === expectedBytes && hitMem.bytes.length === expectedBytes) {
      onProgress?.(hitMem.bytes.length, hitMem.bytes.length);
      return { bytes: hitMem.bytes.slice(), entry, fromCache: true };
    }
    if (!framedReadOnly && cachesImpl) {
      try {
        const cache = await cachesImpl.open(CACHE_NAME), hit = await cache.match(url);
        if (hit?.ok) {
          const owned = (await readResponseBounded(hit, maxBytes, onProgress)).slice();
          const v = pgCoreCall("pack_verify_bytes", { file, gotBytes: owned.length, expectedBytes, gotSha256: await sha256Hex(owned), expectedSha256 });
          if (v.ok) {
            memCache.set(cacheKey, { bytes: owned, sha256: expectedSha256, expectedBytes });
            return { bytes: owned.slice(), entry, fromCache: true };
          }
          await cache.delete(url);
        }
      } catch { /* fall back to network */ }
    }
    if (!fetchImpl) throw new Error("fetch unavailable");
    const resp = await fetchImpl(url);
    if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ${file}`);
    const owned = (await readResponseBounded(resp, maxBytes, onProgress)).slice(), digest = await sha256Hex(owned);
    const ver = pgCoreCall("pack_verify_bytes", { file, gotBytes: owned.length, expectedBytes, gotSha256: digest, expectedSha256 });
    if (!ver.ok) throw new Error(ver.error);
    if (typeof preCacheCheck === "function") await preCacheCheck();
    memCache.set(cacheKey, { bytes: owned, sha256: expectedSha256, expectedBytes });
    if (!framedReadOnly && cachesImpl) {
      let cache = null;
      try { cache = await cachesImpl.open(CACHE_NAME); } catch {}
      if (cache) {
        if (typeof preCacheCheck === "function") { try { await preCacheCheck(); } catch (e) { memCache.delete(cacheKey); throw e; } }
        try { await cache.put(url, new Response(owned.slice(), { headers: { "Content-Type": "application/octet-stream", "X-Pack-SHA256": digest } })); } catch {}
      }
    }
    return { bytes: owned.slice(), entry, fromCache: false };
  }

  async function readLocalImportFile(file, kind) {
    const abFn = file?.arrayBuffer;
    if (!file || typeof abFn !== "function") throw new Error("Invalid file selection.");
    const fname = String(file.name || ""), fsize = Number(file.size || 0), fkind = String(kind || ""), ro = Boolean(framedReadOnly);
    const v = pgCoreCall("pack_validate_import", { name: fname, size: fsize, kind: fkind, framedReadOnly: ro });
    if (!v.ok) throw new Error(v.error);
    const bytes = new Uint8Array(await abFn.call(file));
    const v2 = pgCoreCall("pack_validate_import", { name: fname, size: bytes.length, kind: fkind, framedReadOnly: ro });
    if (!v2.ok) throw new Error(v2.error);
    return { name: fname, bytes, sha256: await sha256Hex(bytes) };
  }

  return {
    isFramedReadOnly: () => framedReadOnly, loadManifest, loadPack, readLocalImportFile,
    async clearCache() { memCache.clear(); if (!framedReadOnly && cachesImpl) try { await cachesImpl.delete(CACHE_NAME); } catch {} },
  };
}

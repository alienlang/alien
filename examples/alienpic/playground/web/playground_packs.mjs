// examples/alienpic/playground/web/playground_packs.mjs
// Thin browser Fetch + Cache API + WebCrypto SHA-256 pack loader backed by Pure-Alien pg_packs_core.aln.

import { base64ToBytes, bytesToBase64 } from "./playground_wasm_rt.mjs";
import { pgCoreCall, pgRunScript } from "./playground_core_bridge.mjs";
export { base64ToBytes, bytesToBase64 };

const CACHE_NAME = "alienpic-playground-packs-v2";
export const MAX_IMPORT_ALNDW_BYTES = 8 * 1024 * 1024;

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

  /** Run the Pure-Alien "pack_load" flow: manifest plan, memory hit, Cache API hit, then network (all verified). */
  async function loadPack(key, opts = {}) {
    const k = String(key), onProgress = opts?.onProgress ?? null;
    const preCacheCheck = typeof opts?.preCacheCheck === "function" ? opts.preCacheCheck : null;
    let entry = null, plan = null, owned = null, digest = "";
    const read = async (resp) => { // bounded read + SHA-256 of an owned copy (never a caller-mutable buffer)
      owned = (await readResponseBounded(resp, plan.maxBytes, onProgress)).slice(); digest = await sha256Hex(owned);
      return { n: owned.length, sha: digest };
    };
    const cacheOp = async (fn) => { // Cache API failures fall back to the network (never fatal)
      try { return await fn(await cachesImpl.open(CACHE_NAME)); } catch { return null; }
    };
    const args = { key: k, optional: Boolean(opts?.optional), framed: Boolean(framedReadOnly), base: packsBase,
      caches: Boolean(!framedReadOnly && cachesImpl) };
    const r = await pgRunScript("host_script", "pack_load", args, {
      manifest: async () => {
        const packs = (await loadManifest())?.packs, obj = packs && typeof packs === "object" ? packs : null;
        return (entry = obj && Object.prototype.hasOwnProperty.call(obj, k) ? obj[k] : null);
      },
      mem: (p) => {
        plan = p; const hit = memCache.get(p.cacheKey);
        if (!hit || hit.sha256 !== p.expectedSha256 || hit.bytes.length !== p.expectedBytes) return false;
        onProgress?.(hit.bytes.length, hit.bytes.length); owned = hit.bytes; return true;
      },
      cached: () => cacheOp(async (c) => { const hit = await c.match(plan.url); return hit?.ok ? read(hit) : null; }),
      evict: () => cacheOp((c) => c.delete(plan.url)),
      fetch: async () => {
        if (!fetchImpl) throw new Error("fetch unavailable");
        const resp = await fetchImpl(plan.url);
        return resp.ok ? read(resp) : { status: resp.status };
      },
      pre: () => preCacheCheck?.(),
      remember: () => void memCache.set(plan.cacheKey, { bytes: owned, sha256: plan.expectedSha256 }),
      put: async () => { // re-check the capability right before the durable Cache API write
        const cache = await cacheOp((c) => c);
        if (!cache) return;
        if (preCacheCheck) try { await preCacheCheck(); } catch (e) { memCache.delete(plan.cacheKey); throw e; }
        const headers = { "Content-Type": "application/octet-stream", "X-Pack-SHA256": digest };
        try { await cache.put(plan.url, new Response(owned.slice(), { headers })); } catch {}
      },
    });
    if (!r.ok) throw new Error(r.error);
    return { bytes: owned.slice(), entry, fromCache: r.fromCache === true };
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

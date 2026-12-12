// examples/alienpic/playground/web/playground_packs.mjs
// Content-hashed binary pack loader with SHA-256 verification, Cache API persistence,
// local .alndw/.alnm file import caps, and strict framed read-only lockout.

const CACHE_NAME = "alienpic-playground-packs-v2";
export const MAX_IMPORT_ALNDW_BYTES = 8 * 1024 * 1024; // 8 MiB
export const MAX_IMPORT_ALNM_BYTES = 4 * 1024 * 1024;  // 4 MiB
const MAX_PACK_DOWNLOAD_BYTES = 8 * 1024 * 1024;        // Hard streaming ceiling

/** Read a Response stream enforcing maxBytes BEFORE buffering the entire body. */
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
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        received += value.length;
        if (received > cap) {
          await reader.cancel();
          throw new Error(`Pack stream exceeded byte cap (${cap} B)`);
        }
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

/** Detect whether the playground is embedded in an iframe (clickjacking lockout). */
export function isFramedReadOnly(win = typeof window !== "undefined" ? window : null) {
  if (!win) return false;
  try {
    return win.top !== win.self;
  } catch {
    return true;
  }
}

/** Compute lowercase hex SHA-256 digest of Uint8Array using WebCrypto (or Node crypto fallback). */
export async function sha256Hex(bytes) {
  const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes);
  if (globalThis.crypto?.subtle) {
    const buf = await globalThis.crypto.subtle.digest("SHA-256", u8);
    return Array.from(new Uint8Array(buf), (b) => b.toString(16).padStart(2, "0")).join("");
  }
  const { createHash } = await import("node:crypto");
  return createHash("sha256").update(u8).digest("hex");
}

/** Base64 encode Uint8Array safely without stack overflow on large buffers. */
export function bytesToBase64(bytes) {
  if (!bytes || bytes.length === 0) return "";
  if (typeof Buffer !== "undefined") return Buffer.from(bytes).toString("base64");
  let bin = "";
  const chunk = 8192;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

/** Base64 decode string into Uint8Array. */
export function base64ToBytes(b64) {
  if (!b64) return new Uint8Array(0);
  if (typeof Buffer !== "undefined") return new Uint8Array(Buffer.from(b64, "base64"));
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** Create a pack manager bound to a manifest URL and optional framed read-only flag. */
export function createPackManager({
  packsBase = "./packs/",
  framedReadOnly = isFramedReadOnly(),
  fetchImpl = typeof fetch === "function" ? fetch.bind(globalThis) : null,
  cachesImpl = typeof caches !== "undefined" ? caches : null,
} = {}) {
  const memCache = new Map();
  let manifest = null;
  let manifestPromise = null;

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
      } finally {
        manifestPromise = null;
      }
    })();
    return manifestPromise;
  }

  /** Fetch, SHA-256 verify, and cache a named pack entry from manifest.json. */
  async function loadPack(key, { onProgress = null, optional = false, preCacheCheck = null } = {}) {
    if (optional && framedReadOnly) {
      throw new Error("Optional pack downloads are disabled inside framed read-only preview. Open in a new tab.");
    }
    const mf = await loadManifest();
    const entry = mf.packs?.[key];
    if (!entry) throw new Error(`Unknown pack key: ${key}`);
    const url = `${packsBase}${entry.file}`;
    const cacheKey = `${key}:${entry.sha256}`;

    if (memCache.has(cacheKey)) {
      const cached = memCache.get(cacheKey);
      onProgress?.(cached.length, cached.length);
      return { bytes: cached, entry, fromCache: true };
    }

    const maxBytes = entry.bytes ? Math.min(entry.bytes, MAX_PACK_DOWNLOAD_BYTES) : MAX_PACK_DOWNLOAD_BYTES;

    // Read Cache API only when not in framed read-only lockout, enforcing hard byte cap during read
    if (!framedReadOnly && cachesImpl) {
      try {
        const cache = await cachesImpl.open(CACHE_NAME);
        const hit = await cache.match(url);
        if (hit && hit.ok) {
          const bytes = await readResponseBounded(hit, maxBytes, onProgress);
          const digest = await sha256Hex(bytes);
          if (digest === entry.sha256 && bytes.length === entry.bytes) {
            memCache.set(cacheKey, bytes);
            return { bytes, entry, fromCache: true };
          }
          await cache.delete(url);
        }
      } catch {
        // Ignore Cache API errors (private mode / quota / bad entry) and fall back to network
      }
    }

    if (!fetchImpl) throw new Error("fetch unavailable");
    const resp = await fetchImpl(url);
    if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ${entry.file}`);
    const bytes = await readResponseBounded(resp, maxBytes, onProgress);

    if (entry.bytes && bytes.length !== entry.bytes) {
      throw new Error(`Pack ${entry.file} size mismatch: got ${bytes.length}, expected ${entry.bytes}`);
    }
    const digest = await sha256Hex(bytes);
    if (digest !== entry.sha256) {
      throw new Error(`Pack ${entry.file} SHA-256 mismatch: got ${digest.slice(0, 12)}, expected ${entry.sha256.slice(0, 12)}`);
    }

    // Re-authorize synchronously right before memCache.set (zero microtask yield when preCacheCheck is synchronous!),
    // and handle Cache API authorization failures strictly outside the storage-quota try/catch so NO denial is ever swallowed!
    if (typeof preCacheCheck === "function") {
      const p1 = preCacheCheck();
      if (p1 && typeof p1.then === "function") await p1;
    }

    memCache.set(cacheKey, bytes);
    if (!framedReadOnly && cachesImpl) {
      let cache = null;
      try {
        cache = await cachesImpl.open(CACHE_NAME);
      } catch {
        cache = null;
      }
      if (cache) {
        if (typeof preCacheCheck === "function") {
          try {
            const p2 = preCacheCheck();
            if (p2 && typeof p2.then === "function") await p2;
          } catch (authErr) {
            memCache.delete(cacheKey);
            throw authErr;
          }
        }
        try {
          await cache.put(url, new Response(bytes, {
            headers: { "Content-Type": "application/octet-stream", "X-Pack-SHA256": digest },
          }));
        } catch {
          // Ignore storage quota errors only (authorization already succeeded above)
        }
      }
    }
    return { bytes, entry, fromCache: false };
  }

  /** Validate size cap and read a user-selected local .alndw or .alnm File before handing to a Worker. */
  async function readLocalImportFile(file, kind) {
    if (framedReadOnly) {
      throw new Error("Local file import is disabled in framed read-only preview.");
    }
    const cap = kind === "alndw" ? MAX_IMPORT_ALNDW_BYTES : MAX_IMPORT_ALNM_BYTES;
    if (!file || typeof file.arrayBuffer !== "function") {
      throw new Error("Invalid file selection.");
    }
    if (file.size <= 0 || file.size > cap) {
      throw new Error(`File ${file.name} (${file.size} B) exceeds ${kind.toUpperCase()} cap (${cap} B).`);
    }
    const bytes = new Uint8Array(await file.arrayBuffer());
    if (bytes.length > cap) {
      throw new Error(`File ${file.name} exceeds ${kind.toUpperCase()} cap (${cap} B).`);
    }
    const digest = await sha256Hex(bytes);
    return { name: file.name, bytes, sha256: digest };
  }

  async function clearCache() {
    memCache.clear();
    if (!framedReadOnly && cachesImpl) {
      try { await cachesImpl.delete(CACHE_NAME); } catch { /* ignore */ }
    }
  }

  return {
    isFramedReadOnly: () => framedReadOnly,
    loadManifest,
    loadPack,
    readLocalImportFile,
    clearCache,
  };
}

// examples/alienpic/playground/web/playground_engine.mjs
// Browser & Node.js Wasm runtime bridge for the Zero-Server AlienPic Full-Stack Playground.
// Coordinates:
//   1. alien_mobile_compiler.wasm (exp.mobile.bc_emit -> live AMBC v1 compilation + AMSD schema hash)
//   2. alienpic_backend.wasm      (exp.web.* + exp.db.* -> AlienWeb routes, SafeHtml SSR, JWT/CSRF,
//                                  RFC 7578 upload, AlienDB MVCC + AlienGraph + ADBM/ADBC/ADBW WAL)
//   3. IndexedDB persistence (with clean in-memory fallback for Node tests) & BroadcastChannel CDC.

const TE = new TextEncoder();
const TD = new TextDecoder();
const WAL_COMPACT_THRESHOLD = 32768;
const IDB_NAME = "alienpic_wasm_playground_v1";
const IDB_STORE = "kv";

function b64ToBytes(b64) {
  if (!b64) return new Uint8Array(0);
  if (typeof Buffer !== "undefined") return new Uint8Array(Buffer.from(b64, "base64"));
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function bytesToB64(bytes) {
  if (!bytes || bytes.length === 0) return "";
  if (typeof Buffer !== "undefined") return Buffer.from(bytes).toString("base64");
  let bin = "";
  const chunk = 8192;
  for (let i = 0; i < bytes.length; i += chunk) {
    bin += String.fromCharCode(...bytes.subarray(i, i + chunk));
  }
  return btoa(bin);
}

function concatBytes(a, b) {
  if (!a.length) return b.slice();
  if (!b.length) return a.slice();
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0);
  out.set(b, a.length);
  return out;
}

function createMemoryStorage() {
  const m = new Map();
  return {
    async get(k) { return m.has(k) ? m.get(k) : null; },
    async set(k, v) { m.set(k, v); },
    async del(k) { m.delete(k); },
    async clear() { m.clear(); },
  };
}

function createIdbStorage() {
  if (typeof indexedDB === "undefined") return createMemoryStorage();
  const openDb = () => new Promise((resolve, reject) => {
    const req = indexedDB.open(IDB_NAME, 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains(IDB_STORE)) {
        req.result.createObjectStore(IDB_STORE);
      }
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error);
  });
  const run = async (mode, fn) => {
    try {
      const db = await openDb();
      return await new Promise((resolve, reject) => {
        const tx = db.transaction(IDB_STORE, mode);
        const st = tx.objectStore(IDB_STORE);
        const r = fn(st);
        tx.oncomplete = () => { db.close(); resolve(r?.result ?? null); };
        tx.onerror = () => { db.close(); reject(tx.error); };
      });
    } catch {
      return null;
    }
  };
  return {
    get: (k) => run("readonly", (s) => s.get(k)),
    set: (k, v) => run("readwrite", (s) => s.put(v, k)),
    del: (k) => run("readwrite", (s) => s.delete(k)),
    clear: () => run("readwrite", (s) => s.clear()),
  };
}

function callWasmBytes(exp, fn, inBytes = null, initCap = 65536, hasErrSentinel = false) {
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = exp;
  let inPtr = 0;
  let inLen = 0;
  if (inBytes !== null) {
    inLen = inBytes.length;
    inPtr = alloc(Math.max(1, inLen));
    if (!inPtr) throw new Error("wasm alloc OOM (in)");
    if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
  }
  let cap = initCap;
  let outPtr = alloc(cap);
  if (!outPtr) {
    if (inPtr) free(inPtr, Math.max(1, inLen));
    throw new Error("wasm alloc OOM (out)");
  }
  try {
    let rc = Number(inBytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    const needsResize = hasErrSentinel ? (rc <= -2 && rc > -1000000) : (rc <= -2);
    if (needsResize) {
      free(outPtr, cap);
      outPtr = 0;
      cap = -rc - 1;
      outPtr = alloc(cap);
      if (!outPtr) throw new Error("wasm alloc OOM (resize)");
      rc = Number(inBytes === null ? fn(outPtr, BigInt(cap)) : fn(inPtr, BigInt(inLen), outPtr, BigInt(cap)));
    }
    if (rc >= 0) {
      return { ok: true, rc, bytes: new Uint8Array(memory.buffer, outPtr, rc).slice() };
    }
    if (hasErrSentinel && rc <= -1000000) {
      const n = -rc - 1000000;
      if (n <= cap) return { ok: false, rc, bytes: new Uint8Array(memory.buffer, outPtr, n).slice() };
    }
    return { ok: false, rc, bytes: new Uint8Array(0) };
  } finally {
    if (inPtr) free(inPtr, Math.max(1, inLen));
    if (outPtr) free(outPtr, cap);
  }
}

export async function createPlaygroundEngine({
  compilerWasmBytes,
  backendWasmBytes,
  storage = null,
  onNetwork = null,
  onCdc = null,
  nowFn = () => performance.now(),
} = {}) {
  const [compMod, backMod] = await Promise.all([
    WebAssembly.instantiate(compilerWasmBytes, {}),
    WebAssembly.instantiate(backendWasmBytes, {}),
  ]);
  const cExp = compMod.instance.exports;
  const bExp = backMod.instance.exports;
  const store = storage || createIdbStorage();

  let manifestB64 = "";
  let ckptB64 = "";
  let walBytes = new Uint8Array(0);
  let backendSrc = "";
  let authSession = null;
  const mediaCache = new Map();
  const reqTimestamps = [];
  let dbChain = Promise.resolve();
  let bc = null;

  function withDbLock(fn) {
    const next = dbChain.then(fn, fn);
    dbChain = next.catch(() => {});
    return next;
  }

  if (typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wasm-cdc");
    bc.onmessage = (ev) => {
      if (ev.data?.type === "WAL_SYNC") {
        withDbLock(async () => {
          await loadPersistedDb();
          onCdc?.(ev.data);
        });
      }
    };
  }

  async function persistDb() {
    await store.set("db_bundle", {
      manifest_b64: manifestB64,
      ckpt_b64: ckptB64,
      wal_b64: bytesToB64(walBytes),
    });
  }

  async function loadPersistedDb() {
    const bundle = await store.get("db_bundle");
    if (bundle && bundle.manifest_b64 && bundle.ckpt_b64) {
      manifestB64 = bundle.manifest_b64;
      ckptB64 = bundle.ckpt_b64;
      walBytes = b64ToBytes(bundle.wal_b64 || "");
      return true;
    }
    return false;
  }

  async function seed() {
    const r = callWasmBytes(bExp, bExp.backend_seed, null, 65536, false);
    if (!r.ok) throw new Error("backend_seed failed");
    const parsed = JSON.parse(TD.decode(r.bytes));
    if (!parsed.ok) throw new Error(parsed.error || "seed failed");
    manifestB64 = parsed.manifest_b64;
    ckptB64 = parsed.ckpt_b64;
    walBytes = b64ToBytes(parsed.wal_b64);
    await persistDb();
    return parsed.stats;
  }

  async function init(initialBackendSrc = "") {
    await withDbLock(async () => {
      backendSrc = initialBackendSrc;
      const loaded = await loadPersistedDb();
      if (!loaded) await seed();
      const savedMedia = await store.get("media_map");
      if (savedMedia && typeof savedMedia === "object") {
        for (const [k, v] of Object.entries(savedMedia)) mediaCache.set(k, v);
      }
    });
    await ensureSession();
  }

  async function resetDb() {
    const stats = await withDbLock(async () => {
      mediaCache.clear();
      reqTimestamps.length = 0;
      await store.clear();
      const st = await seed();
      bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: st.tx_id });
      return st;
    });
    await ensureSession();
    return stats;
  }

  async function compactIfNeeded() {
    if (walBytes.length < WAL_COMPACT_THRESHOLD) return;
    const req = JSON.stringify({ manifest_b64: manifestB64, ckpt_b64: ckptB64, wal_b64: bytesToB64(walBytes) });
    const r = callWasmBytes(bExp, bExp.backend_compact, TE.encode(req), 65536, false);
    if (!r.ok) return;
    const parsed = JSON.parse(TD.decode(r.bytes));
    if (parsed.ok) {
      manifestB64 = parsed.manifest_b64;
      ckptB64 = parsed.ckpt_b64;
      walBytes = b64ToBytes(parsed.wal_b64);
      await persistDb();
    }
  }

  function compileUi(src) {
    const t0 = nowFn();
    const srcBytes = TE.encode(src);
    const comp = callWasmBytes(cExp, cExp.ambc_compile, srcBytes, 65536, true);
    const ms = nowFn() - t0;
    if (!comp.ok) {
      let msg = `compile error (rc=${comp.rc})`;
      if (comp.bytes.length > 0) {
        try {
          const j = JSON.parse(TD.decode(comp.bytes));
          msg = `[${j.code}] ${j.msg}`;
        } catch {
          msg = TD.decode(comp.bytes);
        }
      }
      return { ok: false, error: msg, ms };
    }
    const h = callWasmBytes(cExp, cExp.ambc_schema_hash, srcBytes, 256, true);
    const schemaHash = h.ok ? TD.decode(h.bytes) : "";
    return { ok: true, ambc: comp.bytes, schemaHash, ms };
  }

  function checkBackend(src) {
    const t0 = nowFn();
    const r = callWasmBytes(bExp, bExp.backend_check, TE.encode(src), 4096, false);
    const ms = nowFn() - t0;
    if (!r.ok) return { ok: false, error: `backend_check rc=${r.rc}`, ms };
    const parsed = JSON.parse(TD.decode(r.bytes));
    return { ...parsed, ms };
  }

  function setBackendSrc(src) {
    const chk = checkBackend(src);
    if (chk.ok) backendSrc = src;
    return chk;
  }

  async function ensureSession() {
    const r = await request({ method: "POST", path: "/api/auth/session", silent: true });
    if (r.status === 200) {
      try { authSession = JSON.parse(r.body); } catch { /* ignore */ }
    }
    return authSession;
  }

  async function saveMedia(id, dataUrl) {
    mediaCache.set(id, dataUrl);
    await store.set("media_map", Object.fromEntries(mediaCache.entries()));
  }

  function getMediaUrl(id) {
    return mediaCache.get(id) || null;
  }

  function request({
    method = "GET",
    path = "/api/feed",
    query = "",
    contentType = "application/json",
    body = "",
    bodyBytes = null,
    useAuth = true,
    silent = false,
  } = {}) {
    return withDbLock(async () => {
      const t0 = nowFn();
      const nowMs = Date.now();
      while (reqTimestamps.length && nowMs - reqTimestamps[0] > 60000) reqTimestamps.shift();
      if (!silent) reqTimestamps.push(nowMs);
      const env = {
        manifest_b64: manifestB64,
        ckpt_b64: ckptB64,
        wal_b64: bytesToB64(walBytes),
        backend_src: backendSrc,
        method,
        path,
        query,
        content_type: contentType,
        body: bodyBytes ? "" : body,
        body_b64: bodyBytes ? bytesToB64(bodyBytes) : "",
        now_unix: Math.floor(nowMs / 1000),
        window_reqs: silent ? 0 : reqTimestamps.length,
        authorization: useAuth && authSession?.jwt ? `Bearer ${authSession.jwt}` : "",
        csrf_header: useAuth && authSession?.csrf ? authSession.csrf : "",
        csrf_cookie: useAuth && authSession?.csrf ? authSession.csrf : "",
      };
      const r = callWasmBytes(bExp, bExp.backend_handle, TE.encode(JSON.stringify(env)), 65536, false);
      const ms = nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const parsed = JSON.parse(TD.decode(r.bytes));

      if (parsed.wal_append_b64) {
        walBytes = concatBytes(walBytes, b64ToBytes(parsed.wal_append_b64));
        await persistDb();
        await compactIfNeeded();
        if (parsed.media_id && parsed.media_b64) {
          await saveMedia(parsed.media_id, `data:image/jpeg;base64,${parsed.media_b64}`);
        }
        bc?.postMessage({ type: "WAL_SYNC", sse: parsed.sse_event, tx_id: parsed.tx_id });
      }

      const entry = {
        method,
        path: query ? `${path}?${query}` : path,
        status: parsed.status,
        route: parsed.route,
        contentType: parsed.content_type,
        body: parsed.body,
        txId: parsed.tx_id,
        lsn: parsed.lsn,
        walBytes: walBytes.length,
        ckptBytes: b64ToBytes(ckptB64).length,
        sseEvent: parsed.sse_event,
        stats: parsed.stats,
        ms,
      };
      if (!silent) onNetwork?.(entry);
      return entry;
    });
  }

  return {
    init,
    resetDb,
    compileUi,
    checkBackend,
    setBackendSrc,
    getBackendSrc: () => backendSrc,
    ensureSession,
    request,
    saveMedia,
    getMediaUrl,
    getStorageStats: () => ({
      manifestBytes: b64ToBytes(manifestB64).length,
      ckptBytes: b64ToBytes(ckptB64).length,
      walBytes: walBytes.length,
      uploadedPhotos: mediaCache.size,
    }),
    close() { bc?.close(); },
  };
}

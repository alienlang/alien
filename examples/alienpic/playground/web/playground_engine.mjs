// examples/alienpic/playground/web/playground_engine.mjs
// Browser & Node.js Wasm runtime bridge for the Zero-Server AlienPic Full-Stack Playground v2.
// Coordinates:
//   1. alien_touch_compiler.wasm (touch.bc_emit -> live AMBC v1 compilation + AMSD schema hash)
//   2. alienpic_backend.wasm      (web.* + db.* -> AlienWeb routes, SafeHtml SSR, JWT/CSRF,
//                                  RFC 7578 upload, AlienDB MVCC + AlienGraph + ADBM/ADBC/ADBW WAL,
//                                  GET /api/feed?candidates=1 for real-time Alien-ML ranking)
//   3. Framed read-only clickjacking lockout (pure in-memory storage, zero writes/mutations)
//   4. Live OLTP -> Warehouse delta event emitter + strict Agentic Tool Confirm dispatcher.

import { compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();
const WAL_COMPACT_THRESHOLD = 32768;
const IDB_NAME = "alienpic_wasm_playground_v1";
const IDB_STORE = "kv";

const ALLOWED_WORLDS = new Set(["All", "Europa", "Mars", "Kepler", "Pandora", "Titan", "Gliese"]);
const ALLOWED_SORTS = new Set(["newest", "top-likes"]);
const ALLOWED_WH_PRESETS = new Set(["funnel", "events", "devices", "top_users"]);
const ALLOWED_DB_PRESETS = new Set(["summary", "top_posts", "recent_comments"]);
const ALLOWED_ML_MODES = new Set(["off", "engagement", "virality"]);
const INTERNAL_SESSION_TOKEN = Symbol("internal_session");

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
    async loadAllMedia() {
      const out = new Map();
      const legacy = m.get("media_map");
      if (legacy && typeof legacy === "object") {
        for (const [k, v] of Object.entries(legacy)) out.set(k, v);
      }
      for (const [k, v] of m.entries()) {
        if (k.startsWith("media:")) out.set(k.slice(6), v);
      }
      return out;
    },
    async commitBundleAtomic({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false }) {
      if (clearAll) {
        m.clear();
      } else if (expectedBundleVer !== null) {
        const cur = m.get("db_bundle");
        const curVer = cur ? Number(cur.bundle_ver || 0) : 0;
        if (curVer !== expectedBundleVer) {
          throw Object.assign(new Error(`Storage bundle version conflict (${curVer} != ${expectedBundleVer})`), { code: "ERR_STORAGE_CONFLICT" });
        }
      }
      m.set("db_bundle", bundle);
      if (mediaId && mediaDataUrl) m.set(`media:${mediaId}`, mediaDataUrl);
      return true;
    },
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
    req.onerror = () => reject(req.error || new Error("IndexedDB open failed"));
  });
  const run = async (mode, fn) => {
    const db = await openDb();
    return await new Promise((resolve, reject) => {
      const tx = db.transaction(IDB_STORE, mode);
      const st = tx.objectStore(IDB_STORE);
      let outVal = null;
      const r = fn(st, (v) => { outVal = v; });
      tx.oncomplete = () => { db.close(); resolve(r && "result" in r ? (r.result ?? null) : outVal); };
      tx.onabort = () => { db.close(); reject(tx.error || new Error("IndexedDB transaction aborted")); };
      tx.onerror = () => { db.close(); reject(tx.error || new Error("IndexedDB transaction failed")); };
    });
  };
  return {
    get: (k) => run("readonly", (s) => s.get(k)),
    set: (k, v) => run("readwrite", (s) => s.put(v, k)),
    del: (k) => run("readwrite", (s) => s.delete(k)),
    clear: () => run("readwrite", (s) => s.clear()),
    async loadAllMedia() {
      const db = await openDb();
      return await new Promise((resolve, reject) => {
        const tx = db.transaction(IDB_STORE, "readonly");
        const st = tx.objectStore(IDB_STORE);
        const out = new Map();
        const curReq = st.openCursor();
        curReq.onsuccess = () => {
          const cursor = curReq.result;
          if (!cursor) return;
          const k = String(cursor.key || "");
          if (k === "media_map" && cursor.value && typeof cursor.value === "object") {
            for (const [mk, mv] of Object.entries(cursor.value)) {
              if (!out.has(mk)) out.set(mk, mv);
            }
          } else if (k.startsWith("media:")) {
            out.set(k.slice(6), cursor.value);
          }
          cursor.continue();
        };
        tx.oncomplete = () => { db.close(); resolve(out); };
        tx.onabort = () => { db.close(); reject(tx.error || new Error("IndexedDB media load aborted")); };
        tx.onerror = () => { db.close(); reject(tx.error || new Error("IndexedDB media load failed")); };
      });
    },
    async commitBundleAtomic({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false }) {
      const db = await openDb();
      return await new Promise((resolve, reject) => {
        const tx = db.transaction(IDB_STORE, "readwrite");
        const st = tx.objectStore(IDB_STORE);
        let conflictErr = null;
        if (clearAll) {
          st.clear();
          st.put(bundle, "db_bundle");
          if (mediaId && mediaDataUrl) st.put(mediaDataUrl, `media:${mediaId}`);
        } else {
          const g = st.get("db_bundle");
          g.onsuccess = () => {
            const cur = g.result;
            const curVer = cur ? Number(cur.bundle_ver || 0) : 0;
            if (expectedBundleVer !== null && curVer !== expectedBundleVer) {
              conflictErr = Object.assign(new Error(`Storage bundle version conflict (${curVer} != ${expectedBundleVer})`), { code: "ERR_STORAGE_CONFLICT" });
              tx.abort();
              return;
            }
            st.put(bundle, "db_bundle");
            if (mediaId && mediaDataUrl) st.put(mediaDataUrl, `media:${mediaId}`);
          };
        }
        tx.oncomplete = () => { db.close(); resolve(true); };
        tx.onabort = () => { db.close(); reject(conflictErr || tx.error || new Error("IndexedDB commit aborted")); };
        tx.onerror = () => { db.close(); reject(conflictErr || tx.error || new Error("IndexedDB commit failed")); };
      });
    },
  };
}

function callWasmBytes(caller, fnName, inBytes = null, initCap = 65536, hasErrSentinel = false) {
  return caller.callBytes(fnName, inBytes, { initCap, hasErrSentinel });
}

/**
 * Validate and normalize an AlienAI Mini-GPT JSON tool call against the strict allowlist.
 * Returns { ok, kind: "readonly"|"mutating"|"unknown", action, normalizedArgs, summary, error }.
 */
export function validateAgentToolCall(rawTool, { status = "complete", framedReadOnly = false } = {}) {
  // Never fire any tool side effects on stopped, truncated, or errored generations!
  if (status !== "complete") {
    return { ok: false, kind: "unknown", error: `Generation ended with status=${status}; ignoring tool call.` };
  }
  if (!rawTool || typeof rawTool !== "object" || Array.isArray(rawTool) || typeof rawTool.tool !== "string") {
    return { ok: false, kind: "unknown", error: "Output is not a valid AlienPic tool JSON object." };
  }
  const t = rawTool.tool;
  if (t === "unknown") {
    return { ok: true, kind: "unknown", action: "unknown", normalizedArgs: {}, summary: "Request is outside AlienPic tools." };
  }
  if (t === "filter_world") {
    const world = ALLOWED_WORLDS.has(rawTool.world) ? rawTool.world : "All";
    const sort = ALLOWED_SORTS.has(rawTool.sort) ? rawTool.sort : "newest";
    return { ok: true, kind: "readonly", action: t, normalizedArgs: { world, sort }, summary: `Filter feed to ${world} (${sort})` };
  }
  if (t === "query_warehouse_preset") {
    const preset = ALLOWED_WH_PRESETS.has(rawTool.preset) ? rawTool.preset : "funnel";
    return { ok: true, kind: "readonly", action: t, normalizedArgs: { preset }, summary: `Run Warehouse preset "${preset}"` };
  }
  if (t === "query_db_preset") {
    const preset = ALLOWED_DB_PRESETS.has(rawTool.preset) ? rawTool.preset : "summary";
    return { ok: true, kind: "readonly", action: t, normalizedArgs: { preset }, summary: `Run AlienDB preset "${preset}"` };
  }
  if (t === "inspect_ml") {
    return { ok: true, kind: "readonly", action: t, normalizedArgs: {}, summary: "Open Alien-ML evaluation metrics" };
  }
  if (t === "set_ml_rank") {
    const mode = ALLOWED_ML_MODES.has(rawTool.mode) ? rawTool.mode : "off";
    return { ok: true, kind: "readonly", action: t, normalizedArgs: { mode }, summary: `Set live ML feed ranking to "${mode}"` };
  }
  if (t === "like_post") {
    if (framedReadOnly) return { ok: false, kind: "mutating", error: "Mutating tool blocked in framed read-only preview." };
    const pid = Number(rawTool.post_id);
    if (!Number.isInteger(pid) || pid <= 0 || pid > 1000000) {
      return { ok: false, kind: "mutating", error: "Invalid post_id for like_post." };
    }
    return { ok: true, kind: "mutating", action: t, normalizedArgs: { post_id: pid }, summary: `Like Post #${pid} (commits to AlienDB WAL)` };
  }
  if (t === "draft_caption") {
    if (framedReadOnly) return { ok: false, kind: "mutating", error: "Mutating tool blocked in framed read-only preview." };
    const world = ALLOWED_WORLDS.has(rawTool.world) && rawTool.world !== "All" ? rawTool.world : "Europa";
    const captions = {
      Europa: "Subsurface ice fissures glowing beneath Jupiter's twilight arc on Europa.",
      Mars: "Dust-veiled Olympus caldera illuminated by a pale Martian sunset.",
      Kepler: "Bioluminescent cloud banks drifting over Kepler-186f horizon ridges.",
      Pandora: "Floating sandstone arches shimmering in Pandora's ionized mist.",
      Titan: "Liquid methane shoreline reflecting amber Saturnian rings on Titan.",
      Gliese: "Tidal-locked twilight glacier gleaming across Gliese 667Cc.",
    };
    return {
      ok: true,
      kind: "mutating",
      action: t,
      normalizedArgs: { world, caption: captions[world] },
      summary: `Pre-fill Upload Composer for ${world} (does not auto-submit)`,
    };
  }
  return { ok: false, kind: "unknown", error: `Unknown tool "${t}" rejected by allowlist.` };
}

export async function createPlaygroundEngine({
  compilerWasmBytes,
  backendWasmBytes,
  storage = null,
  framedReadOnly = false,
  onNetwork = null,
  onCdc = null,
  onWarehouseDelta = null,
  osGate = null,
  nowFn = () => performance.now(),
} = {}) {
  const [compMod, backMod] = await Promise.all([
    compileWasmModule(compilerWasmBytes),
    compileWasmModule(backendWasmBytes),
  ]);
  const cWasm = createStatelessWasmCaller({ module: compMod, label: "compiler" });
  const bWasm = createStatelessWasmCaller({ module: backMod, label: "backend" });
  // Framed read-only lockout: NEVER touch IndexedDB on cold boot OR crash recovery; force pure in-memory store!
  const store = framedReadOnly ? createMemoryStorage() : (storage || createIdbStorage());

  let manifestB64 = "";
  let ckptB64 = "";
  let walBytes = new Uint8Array(0);
  let backendSrc = "";
  let backendRev = 1;
  let authSession = null;
  let lastTxId = 0;
  let dbIncarnation = 1;
  let bundleVer = 0;
  let nextEventId = 900000;
  const mediaCache = new Map();
  const reqTimestamps = [];
  const pendingConfirmTokens = new Map();
  let dbChain = Promise.resolve();
  let bc = null;

  function withDbLock(fn) {
    const runExclusive = () => {
      if (!framedReadOnly && typeof navigator !== "undefined" && navigator.locks?.request) {
        return navigator.locks.request("alienpic_db_lock_v2", () => fn());
      }
      return fn();
    };
    const next = dbChain.then(runExclusive, runExclusive);
    dbChain = next.catch(() => {});
    return next;
  }

  function invalidateConfirmTokens() {
    for (const rec of pendingConfirmTokens.values()) {
      rec.cancelled = true;
      if (rec.state === "PENDING") rec.state = "CANCELLED";
    }
    pendingConfirmTokens.clear();
  }

  // BroadcastChannel is strictly an advisory wake-up signal: NEVER advance tx_id directly from BC payload!
  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wasm-cdc");
    bc.onmessage = (ev) => {
      if (ev.data?.type === "WAL_SYNC") {
        withDbLock(async () => {
          const prevTx = lastTxId;
          const prevInc = dbIncarnation;
          await loadPersistedDb();
          if (lastTxId !== prevTx || dbIncarnation !== prevInc || ev.data?.reason === "reset") {
            invalidateConfirmTokens();
          }
          onCdc?.(ev.data);
        });
      }
    };
  }

  async function commitStagedBundle(cand, { expectedBundleVer = bundleVer, mediaId = null, mediaDataUrl = null, clearAll = false } = {}) {
    if (framedReadOnly) return;
    const bundle = {
      manifest_b64: cand.manifestB64,
      ckpt_b64: cand.ckptB64,
      wal_b64: bytesToB64(cand.walBytes),
      tx_id: cand.txId,
      db_incarnation: cand.dbIncarnation,
      bundle_ver: cand.bundleVer,
    };
    if (typeof store.commitBundleAtomic === "function") {
      await store.commitBundleAtomic({ bundle, expectedBundleVer, mediaId, mediaDataUrl, clearAll });
    } else {
      if (clearAll) await store.clear();
      await store.set("db_bundle", bundle);
      if (mediaId && mediaDataUrl) {
        const nextMap = Object.fromEntries(mediaCache.entries());
        nextMap[mediaId] = mediaDataUrl;
        await store.set("media_map", nextMap);
      }
    }
  }

  async function loadPersistedDb() {
    if (framedReadOnly) return false;
    const bundle = await store.get("db_bundle");
    if (bundle && bundle.manifest_b64 && bundle.ckpt_b64) {
      manifestB64 = bundle.manifest_b64;
      ckptB64 = bundle.ckpt_b64;
      walBytes = b64ToBytes(bundle.wal_b64 || "");
      if (typeof bundle.tx_id === "number") lastTxId = Number(bundle.tx_id);
      if (typeof bundle.db_incarnation === "number" && bundle.db_incarnation >= 1) {
        dbIncarnation = Number(bundle.db_incarnation);
      }
      if (typeof bundle.bundle_ver === "number" && bundle.bundle_ver >= 0) {
        bundleVer = Number(bundle.bundle_ver);
      }
      if (typeof store.loadAllMedia === "function") {
        const m = await store.loadAllMedia();
        mediaCache.clear();
        for (const [k, v] of m.entries()) mediaCache.set(k, v);
      } else {
        const savedMedia = await store.get("media_map");
        if (savedMedia && typeof savedMedia === "object") {
          for (const [k, v] of Object.entries(savedMedia)) mediaCache.set(k, v);
        }
      }
      return true;
    }
    return false;
  }

  async function seed({ clearAll = false, bumpIncarnation = false } = {}) {
    const r = callWasmBytes(bWasm, "backend_seed", null, 65536, false);
    if (!r.ok) throw new Error("backend_seed failed");
    const parsed = JSON.parse(TD.decode(r.bytes));
    if (!parsed.ok) throw new Error(parsed.error || "seed failed");
    const nextInc = bumpIncarnation ? dbIncarnation + 1 : dbIncarnation;
    const nextVer = clearAll ? 1 : bundleVer + 1;
    const cand = {
      manifestB64: parsed.manifest_b64,
      ckptB64: parsed.ckpt_b64,
      walBytes: b64ToBytes(parsed.wal_b64),
      txId: Number(parsed.stats?.tx_id || 0),
      dbIncarnation: nextInc,
      bundleVer: nextVer,
    };
    await commitStagedBundle(cand, { expectedBundleVer: clearAll ? null : bundleVer, clearAll });
    manifestB64 = cand.manifestB64;
    ckptB64 = cand.ckptB64;
    walBytes = cand.walBytes;
    lastTxId = cand.txId;
    dbIncarnation = cand.dbIncarnation;
    bundleVer = cand.bundleVer;
    return parsed.stats;
  }

  async function init(initialBackendSrc = "") {
    await withDbLock(async () => {
      backendSrc = initialBackendSrc;
      const loaded = await loadPersistedDb();
      if (!loaded) await seed();
    });
    await ensureSession();
  }

  async function resetDb() {
    if (framedReadOnly) {
      throw new Error("Framed read-only preview: open in a new tab to reset AlienDB.");
    }
    if (osGate?.checkDbWrite) {
      const g = await osGate.checkDbWrite("reset_db");
      if (g && g.ok === false) throw new Error(g.error || "ERR_CAP_DENIED");
    }
    const stats = await withDbLock(async () => {
      invalidateConfirmTokens();
      reqTimestamps.length = 0;
      const st = await seed({ clearAll: true, bumpIncarnation: true });
      mediaCache.clear();
      bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: st.tx_id });
      return st;
    });
    await ensureSession();
    return stats;
  }

  /** Cooperative AlienOS crash & supervisor respawn for dom:aliendb inside withDbLock! */
  async function crashAndRespawnBackend({ onBeginCrash = null, onBeginRecovery = null, onReloadBackendSrc = null, onFinishRespawn = null } = {}) {
    return withDbLock(async () => {
      await onBeginCrash?.();
      invalidateConfirmTokens();
      authSession = null;
      manifestB64 = "";
      ckptB64 = "";
      walBytes = new Uint8Array(0);
      mediaCache.clear();
      reqTimestamps.length = 0;
      let ok = false;
      try {
        await onBeginRecovery?.();
        bWasm.recycle();
        if (onReloadBackendSrc) {
          const reloadedSrc = await onReloadBackendSrc();
          if (typeof reloadedSrc === "string" && reloadedSrc.length > 0) {
            const chk = checkBackend(reloadedSrc);
            if (chk.ok) backendSrc = reloadedSrc;
          }
        }
        if (framedReadOnly) {
          await seed();
        } else {
          const loaded = await loadPersistedDb();
          if (!loaded) await seed();
        }
        const sessRes = await runRequestDirectUnlocked({
          method: "POST",
          path: "/api/auth/session",
          silent: true,
          _internalToken: INTERNAL_SESSION_TOKEN,
          skipReload: true,
        });
        if (sessRes.status === 200) {
          try { authSession = JSON.parse(sessRes.body); } catch { /* ignore */ }
        }
        ok = true;
      } finally {
        await onFinishRespawn?.(ok);
      }
      return { ok, txId: lastTxId, dbIncarnation, uploadedPhotos: mediaCache.size };
    });
  }

  function compactCandidate(cand) {
    if (framedReadOnly || cand.walBytes.length < WAL_COMPACT_THRESHOLD) return cand;
    const req = JSON.stringify({ manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToB64(cand.walBytes) });
    const r = callWasmBytes(bWasm, "backend_compact", TE.encode(req), 65536, false);
    if (!r.ok) return cand;
    const parsed = JSON.parse(TD.decode(r.bytes));
    if (!parsed.ok) return cand;
    return {
      ...cand,
      manifestB64: parsed.manifest_b64,
      ckptB64: parsed.ckpt_b64,
      walBytes: b64ToBytes(parsed.wal_b64),
    };
  }

  let lastCompiledUiBytes = null;
  let lastCompiledAmbc = null;
  let lastCompiledSchemaHash = "";

  function setUiBase(src, ambc, schemaHash = "") {
    if (typeof src === "string" && src.length > 0 && ambc instanceof Uint8Array && ambc.length > 0) {
      lastCompiledUiBytes = TE.encode(src);
      lastCompiledAmbc = ambc.slice();
      lastCompiledSchemaHash = typeof schemaHash === "string" ? schemaHash : "";
    } else {
      lastCompiledUiBytes = null;
      lastCompiledAmbc = null;
      lastCompiledSchemaHash = "";
    }
  }

  function compileUi(src) {
    const t0 = nowFn();
    const srcBytes = TE.encode(src);
    if (cWasm.hasExport("ambc_inc_diff")) {
      const hasBase = Boolean(lastCompiledUiBytes && lastCompiledAmbc && lastCompiledAmbc.length > 0);
      const prev = hasBase ? lastCompiledUiBytes : new Uint8Array(0);
      const req = new Uint8Array(4 + prev.length + srcBytes.length);
      new DataView(req.buffer).setUint32(0, prev.length, true);
      if (prev.length > 0) req.set(prev, 4);
      req.set(srcBytes, 4 + prev.length);
      const inc = callWasmBytes(cWasm, "ambc_inc_diff", req, 98304, true);
      const ms = nowFn() - t0;
      if (!inc.ok) {
        let msg = `compile error (rc=${inc.rc})`;
        if (inc.bytes.length > 0) {
          try {
            const j = JSON.parse(TD.decode(inc.bytes));
            msg = `[${j.code}] ${j.msg}`;
          } catch {
            msg = TD.decode(inc.bytes);
          }
        }
        return { ok: false, error: msg, ms };
      }
      if (inc.bytes.length >= 12) {
        const dv = new DataView(inc.bytes.buffer, inc.bytes.byteOffset, inc.bytes.byteLength);
        const mode = dv.getUint8(0);
        const recompiledFns = dv.getUint16(1, true);
        const amdpLen = dv.getUint32(4, true);
        const ambcLen = dv.getUint32(8, true);
        if (12 + amdpLen + ambcLen === inc.bytes.length) {
          const amdp = inc.bytes.slice(12, 12 + amdpLen);
          let ambc = inc.bytes.slice(12 + amdpLen, 12 + amdpLen + ambcLen);
          const modeNames = ["noop", "fast", "full", "schema"];
          const modeName = modeNames[mode] || "full";
          if (mode === 0 && hasBase) {
            ambc = lastCompiledAmbc.slice();
            lastCompiledUiBytes = srcBytes;
            return { ok: true, ambc, amdp, mode, modeName, recompiledFns: 0, schemaHash: lastCompiledSchemaHash, ms };
          }
          if (ambc.length > 0) {
            const h = callWasmBytes(cWasm, "ambc_schema_hash", srcBytes, 256, true);
            const schemaHash = h.ok ? TD.decode(h.bytes) : "";
            lastCompiledUiBytes = srcBytes;
            lastCompiledAmbc = ambc.slice();
            lastCompiledSchemaHash = schemaHash;
            return { ok: true, ambc, amdp, mode, modeName, recompiledFns, schemaHash, ms };
          }
        }
      }
    }
    const comp = callWasmBytes(cWasm, "ambc_compile", srcBytes, 65536, true);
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
    const h = callWasmBytes(cWasm, "ambc_schema_hash", srcBytes, 256, true);
    const schemaHash = h.ok ? TD.decode(h.bytes) : "";
    lastCompiledUiBytes = srcBytes;
    lastCompiledAmbc = comp.bytes.slice();
    lastCompiledSchemaHash = schemaHash;
    return { ok: true, ambc: comp.bytes, amdp: new Uint8Array(0), mode: 2, modeName: "full", recompiledFns: 0, schemaHash, ms };
  }

  function checkBackend(src) {
    const t0 = nowFn();
    const r = callWasmBytes(bWasm, "backend_check", TE.encode(src), 4096, false);
    const ms = nowFn() - t0;
    if (!r.ok) return { ok: false, error: `backend_check rc=${r.rc}`, ms };
    const parsed = JSON.parse(TD.decode(r.bytes));
    return { ...parsed, ms };
  }

  function setBackendSrc(src) {
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview: editing backend.aln is disabled.", ms: 0 };
    if (osGate?.checkDbWrite) {
      const g = osGate.checkDbWrite("set_backend_src");
      if (g && g.ok === false) return { ok: false, error: g.error || "ERR_CAP_DENIED", ms: 0 };
    }
    const chk = checkBackend(src);
    if (chk.ok) {
      backendSrc = src;
      backendRev++;
      invalidateConfirmTokens();
    }
    return chk;
  }

  async function ensureSession() {
    const r = await requestInternal({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN });
    if (r.status === 200) {
      try { authSession = JSON.parse(r.body); } catch { /* ignore */ }
    }
    return authSession;
  }

  async function saveMedia(id, dataUrl) {
    if (framedReadOnly) return;
    if (osGate?.checkDbWrite) {
      const g = await osGate.checkDbWrite("save_media");
      if (g && g.ok === false) throw new Error(g.error || "ERR_CAP_DENIED");
    }
    await withDbLock(async () => {
      if (typeof store.commitBundleAtomic === "function") {
        await store.set(`media:${id}`, dataUrl);
      } else {
        const nextMap = Object.fromEntries(mediaCache.entries());
        nextMap[id] = dataUrl;
        await store.set("media_map", nextMap);
      }
      mediaCache.set(id, dataUrl);
    });
  }

  function getMediaUrl(id) {
    return mediaCache.get(id) || null;
  }

  /**
   * Quote- and comment-aware single-form read-only AlienQL (AQL) classifier.
   * Skips `;` line comments and double-quoted string literals (with backslash escapes), verifies balanced
   * parentheses for exactly ONE top-level S-expression, and allows ONLY read-only verbs
   * (`query`, `tables`, `render-sql`, `render-ddl`). Multi-form inputs, raw SQL, malformed forms,
   * and mutations (`insert`, `update`, `delete`) fail closed.
   */
  function isReadOnlyAql(aqlText) {
    const raw = String(aqlText || "");
    const n = raw.length;
    let i = 0;
    const skipWsComm = () => {
      while (i < n) {
        const ch = raw[i];
        if (ch === " " || ch === "\t" || ch === "\r" || ch === "\n") { i++; continue; }
        if (ch === ";") {
          const nl = raw.indexOf("\n", i + 1);
          i = nl < 0 ? n : nl + 1;
          continue;
        }
        break;
      }
    };
    skipWsComm();
    if (i >= n || raw[i] !== "(") return false;
    i++; // consume opening '('
    skipWsComm();
    const headStart = i;
    while (i < n && !/[\s()";]/.test(raw[i])) i++;
    const head = raw.slice(headStart, i).toLowerCase();
    if (head !== "query" && head !== "tables" && head !== "render-sql" && head !== "render-ddl") {
      return false;
    }
    let depth = 1;
    while (i < n && depth > 0) {
      const ch = raw[i];
      if (ch === ";") {
        const nl = raw.indexOf("\n", i + 1);
        i = nl < 0 ? n : nl + 1;
        continue;
      }
      if (ch === "\"") {
        i++;
        let closed = false;
        while (i < n) {
          if (raw[i] === "\\") { i += 2; continue; }
          if (raw[i] === "\"") { closed = true; i++; break; }
          i++;
        }
        if (!closed) return false;
        continue;
      }
      if (ch === "(") depth++;
      else if (ch === ")") depth--;
      i++;
    }
    if (depth !== 0) return false;
    skipWsComm();
    return i >= n;
  }

  function emitDeltaForMutation(method, path, parsed, nowUnix) {
    if (!onWarehouseDelta || framedReadOnly) return;
    const hr = new Date(nowUnix * 1000).getUTCHours();
    if (method === "POST" && path === "/api/posts" && parsed.status === 201) {
      let body = {};
      try { body = JSON.parse(parsed.body); } catch { /* ignore */ }
      onWarehouseDelta("account_events", {
        event_id: nextEventId++,
        user_id: 1,
        event_type: "photo_uploaded",
        device: "web",
        session_sec: 120,
        ts_sec: nowUnix,
      });
      onWarehouseDelta("engagement_events", {
        event_id: nextEventId++,
        user_id: 1,
        post_id: body.id | 0,
        creator_world: body.world || "Europa",
        user_world: "Europa",
        event_type: "upload",
        hour_of_day: hr,
        post_age_hr: 0,
        author_pop: 80,
        caption_len: (body.caption || "").length,
        prior_likes: 1,
        prior_comments: 0,
        engaged: 1,
        saved: 0,
        future_viral: 0,
        ts_sec: nowUnix,
      });
    } else if (method === "POST" && /^\/api\/posts\/\d+\/(like|bookmark|comments)$/.test(path) && parsed.status < 300) {
      const m = path.match(/^\/api\/posts\/(\d+)\/(like|bookmark|comments)$/);
      const pid = parseInt(m[1], 10) | 0;
      const evType = m[2] === "comments" ? "comment" : m[2];
      onWarehouseDelta("engagement_events", {
        event_id: nextEventId++,
        user_id: 1,
        post_id: pid,
        creator_world: "Europa",
        user_world: "Europa",
        event_type: evType,
        hour_of_day: hr,
        post_age_hr: 1,
        author_pop: 78,
        caption_len: 56,
        prior_likes: 40,
        prior_comments: 3,
        engaged: 1,
        saved: evType === "bookmark" ? 1 : 0,
        future_viral: 0,
        ts_sec: nowUnix,
      });
    }
  }

  function runRequestDirectUnlocked({
    method = "GET",
    path = "/api/feed",
    query = "",
    contentType = "application/json",
    body = "",
    bodyBytes = null,
    useAuth = true,
    silent = false,
    callerDomain = "workbench",
    _internalToken = null,
    skipReload = false,
    skipOsGate = false,
  } = {}) {
    // Snapshot mutable caller-supplied bodyBytes synchronously into freshly owned bytes
    // before any await (`.slice()` guarantees a copy even for ArrayBuffer / SharedArrayBuffer).
    const ownedBodyBytes = bodyBytes == null
      ? null
      : (ArrayBuffer.isView(bodyBytes)
          ? new Uint8Array(bodyBytes.buffer, bodyBytes.byteOffset, bodyBytes.byteLength).slice()
          : new Uint8Array(bodyBytes).slice());
    bodyBytes = ownedBodyBytes;
    return (async () => {
      const t0 = nowFn();
      const isInternalSession = _internalToken === INTERNAL_SESSION_TOKEN && method === "POST" && path === "/api/auth/session";
      const isMutVerb = method !== "GET" && method !== "HEAD";
      const effectivePayload = bodyBytes ? TD.decode(bodyBytes) : body;
      const isReadAql = method === "POST" && path === "/api/aql" && isReadOnlyAql((() => {
        try { return JSON.parse(effectivePayload).aql; } catch { return effectivePayload; }
      })());
      const requiresWrite = isMutVerb && !isReadAql && !isInternalSession;

      // Framed read-only lockout enforced inside dispatch (inspects exact body or bodyBytes payload!)
      if (framedReadOnly && requiresWrite) {
        const entry = {
          method,
          path: query ? `${path}?${query}` : path,
          status: 403,
          route: "framed_readonly_lockout",
          contentType: "application/json",
          body: JSON.stringify({ ok: false, error: "Framed read-only preview: open in a new tab to mutate state." }),
          txId: lastTxId,
          lsn: 0,
          walBytes: walBytes.length,
          ckptBytes: b64ToBytes(ckptB64).length,
          sseEvent: "",
          stats: null,
          ms: nowFn() - t0,
        };
        if (!silent) onNetwork?.(entry);
        return entry;
      }

      // Reload persisted DB bundle under the cross-tab Web Lock before any non-GET request so sibling tab commits are never clobbered!
      if (!skipReload && !framedReadOnly && isMutVerb && !isInternalSession) {
        const prevTx = lastTxId;
        const prevInc = dbIncarnation;
        await loadPersistedDb();
        if (lastTxId !== prevTx || dbIncarnation !== prevInc) invalidateConfirmTokens();
      }

      // Run synchronous zero-yield capability gate AFTER any async persistence reload and IMMEDIATELY before backend_handle!
      if (!skipOsGate && !isInternalSession && osGate) {
        const rawDom = callerDomain === undefined ? "workbench" : callerDomain;
        const validDom = rawDom === "workbench" || rawDom === "alienpic-ui" || rawDom === "alienai";
        let gateRes;
        if (!validDom) {
          gateRes = { ok: false, error: `ERR_UNKNOWN_DOMAIN: unsupported callerDomain '${String(rawDom)}'` };
        } else {
          const maybeGate = requiresWrite
            ? (osGate.checkDbWrite ? osGate.checkDbWrite(`${method} ${path}`, rawDom) : { ok: true })
            : (osGate.checkDbRead ? osGate.checkDbRead(`${method} ${path}`, rawDom) : { ok: true });
          gateRes = (maybeGate && typeof maybeGate.then === "function") ? await maybeGate : maybeGate;
        }
        if (gateRes && gateRes.ok === false) {
          const entry = {
            method,
            path: query ? `${path}?${query}` : path,
            status: 403,
            route: "alienos_cap_denied",
            contentType: "application/json",
            body: JSON.stringify({ ok: false, error: gateRes.error || "ERR_CAP_DENIED" }),
            txId: lastTxId,
            lsn: 0,
            walBytes: walBytes.length,
            ckptBytes: b64ToBytes(ckptB64).length,
            sseEvent: "",
            stats: null,
            ms: nowFn() - t0,
          };
          if (!silent) onNetwork?.(entry);
          return entry;
        }
      }
      const nowMs = Date.now();
      const nowUnix = Math.floor(nowMs / 1000);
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
        now_unix: nowUnix,
        window_reqs: silent ? 0 : reqTimestamps.length,
        authorization: useAuth && authSession?.jwt ? `Bearer ${authSession.jwt}` : "",
        csrf_header: useAuth && authSession?.csrf ? authSession.csrf : "",
        csrf_cookie: useAuth && authSession?.csrf ? authSession.csrf : "",
      };
      const r = callWasmBytes(bWasm, "backend_handle", TE.encode(JSON.stringify(env)), 65536, false);
      const ms = nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const parsed = JSON.parse(TD.decode(r.bytes));

      // Defense-in-depth: reject unexpected WAL output when executing in framed read-only OR read-only-classified mode!
      if ((framedReadOnly || (!requiresWrite && !isInternalSession)) && parsed.wal_append_b64) {
        const entry = {
          method,
          path: query ? `${path}?${query}` : path,
          status: 403,
          route: framedReadOnly ? "framed_readonly_mutation_blocked" : "readonly_mutation_blocked",
          contentType: "application/json",
          body: JSON.stringify({ ok: false, error: "Unexpected WAL mutation output rejected for read-only request." }),
          txId: lastTxId,
          lsn: 0,
          walBytes: walBytes.length,
          ckptBytes: b64ToBytes(ckptB64).length,
          sseEvent: "",
          stats: null,
          ms,
        };
        if (!silent) onNetwork?.(entry);
        return entry;
      }

      if (parsed.wal_append_b64) {
        // Stage-then-publish: build candidate WAL + optional compaction + optional media and publish ONLY on atomic commit!
        const nextWal = concatBytes(walBytes, b64ToBytes(parsed.wal_append_b64));
        const nextTx = parsed.tx_id ? Number(parsed.tx_id) : lastTxId;
        let cand = {
          manifestB64,
          ckptB64,
          walBytes: nextWal,
          txId: nextTx,
          dbIncarnation,
          bundleVer: bundleVer + 1,
        };
        cand = compactCandidate(cand);
        const mediaId = parsed.media_id || null;
        const mediaDataUrl = parsed.media_id && parsed.media_b64 ? `data:image/jpeg;base64,${parsed.media_b64}` : null;
        await commitStagedBundle(cand, { expectedBundleVer: bundleVer, mediaId, mediaDataUrl });
        // Publish to live memory ONLY after tx.oncomplete succeeded!
        manifestB64 = cand.manifestB64;
        ckptB64 = cand.ckptB64;
        walBytes = cand.walBytes;
        lastTxId = cand.txId;
        bundleVer = cand.bundleVer;
        if (mediaId && mediaDataUrl) mediaCache.set(mediaId, mediaDataUrl);
        emitDeltaForMutation(method, path, parsed, nowUnix);
        bc?.postMessage({ type: "WAL_SYNC", sse: parsed.sse_event, tx_id: parsed.tx_id });
      } else if (parsed.tx_id) {
        lastTxId = Number(parsed.tx_id);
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
    })();
  }

  function requestInternal(opts) {
    return withDbLock(() => runRequestDirectUnlocked(opts));
  }

  function request(opts = {}) {
    // Public callers cannot pass internal session exemption tokens or bypass flags!
    const { _internalToken: _i1, skipReload: _i2, skipOsGate: _i3, ...safeOpts } = opts;
    return withDbLock(() => runRequestDirectUnlocked(safeOpts));
  }

  /** Fetch up to 100 feed candidate posts with canonical raw caption_len + author_pop for ML scoring. */
  async function getFeedCandidates({ world = "All", sort = "", callerDomain = "workbench" } = {}) {
    const parts = ["candidates=1"];
    if (world && world !== "All") parts.push(`world=${encodeURIComponent(world)}`);
    if (sort) parts.push(`sort=${encodeURIComponent(sort)}`);
    const r = await request({ method: "GET", path: "/api/feed", query: parts.join("&"), silent: true, callerDomain });
    if (r.status !== 200) return { ok: false, status: r.status, posts: [] };
    return { ok: true, ...JSON.parse(r.body), txId: r.txId };
  }

  /** Create an immutable single-use full-argument confirmation record bound to exact action + full live context (including AlienOS bootId). */
  function createPendingConfirmToken({ action, normalizedArgs, llmGenId, actingExplorer = "@explorer", aiGen = 1, uiGen = 1, osBootId = null }) {
    const nonce = `${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    const liveBoot = osBootId !== null ? Number(osBootId) : Number(osGate?.getBootId?.() ?? 1);
    const record = {
      nonce,
      action,
      normalizedArgs: structuredClone(normalizedArgs),
      actingExplorer,
      dbTx: lastTxId,
      dbIncarnation,
      backendRev,
      llmGenId: Number(llmGenId || 0),
      aiGen: Number(aiGen || 1),
      uiGen: Number(uiGen || 1),
      osBootId: liveBoot,
      state: "PENDING",
      cancelled: false,
      used: false,
    };
    pendingConfirmTokens.set(nonce, record);
    return record;
  }

  /** Consume a single-use confirmation token only if it matches exact action, args, explorer, incarnation, backendRev, dbTx, osBootId, and llmGenId. */
  function consumeConfirmToken(nonce, { action, normalizedArgs, llmGenId, actingExplorer = "@explorer", liveBootId = null }) {
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview blocks mutating tool confirmations." };
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return { ok: false, error: "Confirmation token not found or expired." };
    if (rec.used || rec.state === "CONSUMED") return { ok: false, error: "Confirmation token already consumed (replay blocked)." };
    if (rec.cancelled || rec.state !== "PENDING") return { ok: false, error: "Confirmation token was cancelled or is already executing." };
    const curBoot = liveBootId !== null ? Number(liveBootId) : Number(osGate?.getBootId?.() ?? rec.osBootId);
    if (
      rec.action !== action ||
      rec.actingExplorer !== actingExplorer ||
      rec.llmGenId !== Number(llmGenId || 0) ||
      rec.osBootId !== curBoot ||
      rec.dbTx !== lastTxId ||
      rec.dbIncarnation !== dbIncarnation ||
      rec.backendRev !== backendRev ||
      JSON.stringify(rec.normalizedArgs) !== JSON.stringify(normalizedArgs)
    ) {
      return { ok: false, error: "Confirmation token mismatch (arguments, OS boot, or DB state changed since preview)." };
    }
    rec.used = true;
    rec.state = "CONSUMED";
    return { ok: true, record: rec };
  }

  /**
   * Atomically claim confirmation record, reload persisted DB ONCE inside withDbLock,
   * revalidate full live context (including live AlienOS bootId after the final await), derive+consume AlienOS one-shot cap,
   * and execute direct no-reload DB mutation!
   */
  function executeConfirmedLike(nonce, { postId, llmGenId, actingExplorer = "@explorer", liveAiGen = null, liveLlmGenId = null, liveBootId = null } = {}) {
    if (framedReadOnly) return Promise.resolve({ ok: false, error: "Framed read-only preview blocks mutating tool confirmations." });
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return Promise.resolve({ ok: false, error: "Confirmation token not found or expired." });
    if (rec.used || rec.state === "CONSUMED") return Promise.resolve({ ok: false, error: "Confirmation token already consumed (replay blocked)." });
    if (rec.cancelled || rec.state !== "PENDING") return Promise.resolve({ ok: false, error: "Confirmation token cancelled or already executing." });
    rec.state = "EXECUTING";

    return withDbLock(async () => {
      if (!framedReadOnly) {
        const prevTx = lastTxId;
        const prevInc = dbIncarnation;
        await loadPersistedDb();
        if (lastTxId !== prevTx || dbIncarnation !== prevInc) {
          rec.cancelled = true;
        }
      }
      const curLlmGen = liveLlmGenId !== null ? Number(liveLlmGenId) : Number(llmGenId || 0);
      const curAiGen = liveAiGen !== null ? Number(liveAiGen) : rec.aiGen;
      // Re-read LIVE kernel bootId AFTER final await (not a stale pre-await snapshot!)
      const curBoot = osGate?.getBootId ? Number(osGate.getBootId()) : (liveBootId !== null ? Number(liveBootId) : rec.osBootId);
      if (
        rec.cancelled ||
        rec.action !== "like_post" ||
        rec.normalizedArgs?.post_id !== postId ||
        rec.actingExplorer !== actingExplorer ||
        rec.llmGenId !== curLlmGen ||
        rec.aiGen !== curAiGen ||
        rec.osBootId !== curBoot ||
        rec.dbTx !== lastTxId ||
        rec.dbIncarnation !== dbIncarnation ||
        rec.backendRev !== backendRev
      ) {
        rec.state = "STALE";
        return { ok: false, error: "Confirmation invalidated: state, OS boot, explorer, or generation changed before commit." };
      }

      // Optional AlienOS synchronous derive + atomic consume hook (zero await between cap_consume and backend_handle!)
      if (osGate?.authorizeConfirmedLike) {
        const capRes = osGate.authorizeConfirmedLike(rec);
        const postAuthBoot = osGate?.getBootId ? Number(osGate.getBootId()) : rec.osBootId;
        if (!capRes || !capRes.ok || rec.cancelled || postAuthBoot !== rec.osBootId) {
          rec.state = "STALE";
          return { ok: false, error: capRes?.ok ? "Confirmation invalidated: OS boot changed during authorization." : (capRes?.error || "ERR_CAP_DENIED") };
        }
      }

      let res;
      try {
        res = await runRequestDirectUnlocked({
          method: "POST",
          path: `/api/posts/${rec.normalizedArgs.post_id}/like`,
          skipReload: true,
          skipOsGate: true,
        });
      } catch (err) {
        rec.state = "STALE";
        return { ok: false, error: String(err?.message || err) };
      }
      if (!res || res.status < 200 || res.status >= 300) {
        rec.state = "STALE";
        return { ok: false, error: `HTTP ${res?.status ?? 0}: ${res?.body || "like failed"}`, response: res };
      }
      rec.used = true;
      rec.state = "CONSUMED";
      return { ok: true, response: res };
    });
  }

  /** Single-use confirmation executor for UI-only draft_caption (NEVER mints o_db WRITE!). */
  function executeConfirmedDraft(nonce, { world, caption, llmGenId, actingExplorer = "@explorer", liveAiGen = null, liveUiGen = null, liveBootId = null } = {}) {
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview blocks mutating tool confirmations." };
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return { ok: false, error: "Confirmation token not found or expired." };
    if (rec.used || rec.state === "CONSUMED") return { ok: false, error: "Confirmation token already consumed (replay blocked)." };
    if (rec.cancelled || rec.state !== "PENDING") return { ok: false, error: "Confirmation token cancelled or already executing." };
    const curAiGen = liveAiGen !== null ? Number(liveAiGen) : rec.aiGen;
    const curUiGen = liveUiGen !== null ? Number(liveUiGen) : rec.uiGen;
    const curBoot = osGate?.getBootId ? Number(osGate.getBootId()) : (liveBootId !== null ? Number(liveBootId) : rec.osBootId);
    if (
      rec.action !== "draft_caption" ||
      rec.normalizedArgs?.world !== world ||
      rec.normalizedArgs?.caption !== caption ||
      rec.actingExplorer !== actingExplorer ||
      rec.llmGenId !== Number(llmGenId || 0) ||
      rec.aiGen !== curAiGen ||
      rec.uiGen !== curUiGen ||
      rec.osBootId !== curBoot
    ) {
      rec.state = "STALE";
      return { ok: false, error: "Confirmation mismatch (arguments, OS boot, or UI generation changed)." };
    }
    if (osGate?.authorizeConfirmedDraft) {
      const capRes = osGate.authorizeConfirmedDraft(rec);
      const postAuthBoot = osGate?.getBootId ? Number(osGate.getBootId()) : rec.osBootId;
      if (!capRes || !capRes.ok || rec.cancelled || postAuthBoot !== rec.osBootId) {
        rec.state = "STALE";
        return { ok: false, error: capRes?.ok ? "Confirmation invalidated: OS boot changed during authorization." : (capRes?.error || "ERR_CAP_DENIED") };
      }
    }
    rec.used = true;
    rec.state = "CONSUMED";
    return { ok: true, record: rec };
  }

  function cancelConfirmToken(nonce) {
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return false;
    rec.cancelled = true;
    if (rec.state === "PENDING") rec.state = "CANCELLED";
    pendingConfirmTokens.delete(nonce);
    return true;
  }

  return {
    init,
    resetDb,
    crashAndRespawnBackend,
    compileUi,
    setUiBase,
    checkBackend,
    setBackendSrc,
    getBackendSrc: () => backendSrc,
    getBackendRev: () => backendRev,
    getDbIncarnation: () => dbIncarnation,
    ensureSession,
    request,
    getFeedCandidates,
    saveMedia,
    getMediaUrl,
    isReadOnlyAql,
    createPendingConfirmToken,
    consumeConfirmToken,
    executeConfirmedLike,
    executeConfirmedDraft,
    cancelConfirmToken,
    invalidateConfirmTokens,
    isFramedReadOnly: () => framedReadOnly,
    getCurrentTxId: () => lastTxId,
    getStorageStats: () => ({
      manifestBytes: b64ToBytes(manifestB64).length,
      ckptBytes: b64ToBytes(ckptB64).length,
      walBytes: walBytes.length,
      uploadedPhotos: mediaCache.size,
      txId: lastTxId,
      dbIncarnation,
      bundleVer,
    }),
    close() { bc?.close(); },
  };
}

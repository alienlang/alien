// examples/alienpic/playground/web/playground_engine.mjs
// Thin browser/Node Wasm persistence & lock coordinator backed by Pure-Alien pg_engine_core.aln.

import { base64ToBytes, bytesToBase64, compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";
import { pgCoreCall } from "./playground_core_bridge.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();
const WAL_COMPACT_THRESHOLD = 32768;
const IDB_NAME = "alienpic_wasm_playground_v1";
const IDB_STORE = "kv";
const INTERNAL_SESSION_TOKEN = Symbol("internal_session");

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
    get: async (k) => (m.has(k) ? m.get(k) : null),
    set: async (k, v) => { m.set(k, v); },
    del: async (k) => { m.delete(k); },
    clear: async () => { m.clear(); },
    async loadAllMedia() {
      const out = new Map(Object.entries(m.get("media_map") || {}));
      for (const [k, v] of m.entries()) if (k.startsWith("media:")) out.set(k.slice(6), v);
      return out;
    },
    async commitBundleAtomic({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false }) {
      if (clearAll) m.clear();
      else if (expectedBundleVer !== null) {
        const curVer = Number(m.get("db_bundle")?.bundle_ver || 0);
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
      if (!req.result.objectStoreNames.contains(IDB_STORE)) req.result.createObjectStore(IDB_STORE);
    };
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error || new Error("IndexedDB open failed"));
  });
  const runTx = async (mode, fn) => {
    const db = await openDb();
    return new Promise((resolve, reject) => {
      const tx = db.transaction(IDB_STORE, mode);
      let res = null;
      let err = null;
      const r = fn(tx.objectStore(IDB_STORE), tx, (v) => { res = v; }, (e) => { err = e; });
      tx.oncomplete = () => { db.close(); resolve(r && "result" in r ? (r.result ?? null) : res); };
      tx.onabort = () => { db.close(); reject(err || tx.error || new Error("IndexedDB aborted")); };
      tx.onerror = () => { db.close(); reject(err || tx.error || new Error("IndexedDB failed")); };
    });
  };
  return {
    get: (k) => runTx("readonly", (s) => s.get(k)),
    set: (k, v) => runTx("readwrite", (s) => s.put(v, k)),
    del: (k) => runTx("readwrite", (s) => s.delete(k)),
    clear: () => runTx("readwrite", (s) => s.clear()),
    loadAllMedia: () => runTx("readonly", (s, _tx, setRes) => {
      const out = new Map();
      setRes(out);
      const curReq = s.openCursor();
      curReq.onsuccess = () => {
        const cur = curReq.result;
        if (!cur) return;
        const k = String(cur.key || "");
        if (k === "media_map" && cur.value && typeof cur.value === "object") {
          for (const [mk, mv] of Object.entries(cur.value)) if (!out.has(mk)) out.set(mk, mv);
        } else if (k.startsWith("media:")) out.set(k.slice(6), cur.value);
        cur.continue();
      };
    }),
    commitBundleAtomic: ({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false }) =>
      runTx("readwrite", (s, tx, setRes, setErr) => {
        setRes(true);
        if (clearAll) {
          s.clear(); s.put(bundle, "db_bundle");
          if (mediaId && mediaDataUrl) s.put(mediaDataUrl, `media:${mediaId}`);
          return;
        }
        const g = s.get("db_bundle");
        g.onsuccess = () => {
          const curVer = Number(g.result?.bundle_ver || 0);
          if (expectedBundleVer !== null && curVer !== expectedBundleVer) {
            setErr(Object.assign(new Error(`Storage bundle version conflict (${curVer} != ${expectedBundleVer})`), { code: "ERR_STORAGE_CONFLICT" }));
            tx.abort();
            return;
          }
          s.put(bundle, "db_bundle");
          if (mediaId && mediaDataUrl) s.put(mediaDataUrl, `media:${mediaId}`);
        };
      }),
  };
}

/** Validate and normalize an AlienAI Mini-GPT JSON tool call via Pure-Alien pg_engine_core.aln. */
export function validateAgentToolCall(rawTool, opts = {}) {
  const payload = { rawTool: rawTool ?? null, framedReadOnly: Boolean(opts?.framedReadOnly) };
  if (opts && Object.prototype.hasOwnProperty.call(opts, "status")) {
    const st = opts.status;
    payload.status = typeof st === "string" ? st : null;
  }
  return pgCoreCall("validate_tool", payload);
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
  const [compMod, backMod] = await Promise.all([compileWasmModule(compilerWasmBytes), compileWasmModule(backendWasmBytes)]);
  const cWasm = createStatelessWasmCaller({ module: compMod, label: "compiler" });
  const bWasm = createStatelessWasmCaller({ module: backMod, label: "backend" });
  const store = framedReadOnly ? createMemoryStorage() : (storage || createIdbStorage());

  let manifestB64 = "", ckptB64 = "", walBytes = new Uint8Array(0);
  let backendSrc = "", backendRev = 1, authSession = null;
  let lastTxId = 0, dbIncarnation = 1, bundleVer = 0, nextEventId = 900000;
  let lastUiBytes = null, lastAmbc = null, lastSchemaHash = "";
  const mediaCache = new Map();
  const reqTimestamps = [];
  const pendingConfirmTokens = new Map();
  let dbChain = Promise.resolve();
  let bc = null;

  const withDbLock = (fn) => {
    const run = () => (!framedReadOnly && typeof navigator !== "undefined" && navigator.locks?.request
      ? navigator.locks.request("alienpic_db_lock_v2", () => fn()) : fn());
    const next = dbChain.then(run, run);
    dbChain = next.catch(() => {});
    return next;
  };

  function invalidateConfirmTokens() {
    for (const rec of pendingConfirmTokens.values()) {
      rec.cancelled = true;
      if (rec.state === "PENDING") rec.state = "CANCELLED";
    }
    pendingConfirmTokens.clear();
  }

  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wasm-cdc");
    bc.onmessage = (ev) => {
      if (ev.data?.type === "WAL_SYNC") {
        withDbLock(async () => {
          const prevTx = lastTxId, prevInc = dbIncarnation;
          await loadPersistedDb();
          if (lastTxId !== prevTx || dbIncarnation !== prevInc || ev.data?.reason === "reset") invalidateConfirmTokens();
          onCdc?.(ev.data);
        });
      }
    };
  }

  async function commitStagedBundle(cand, { expectedBundleVer = bundleVer, mediaId = null, mediaDataUrl = null, clearAll = false } = {}) {
    if (framedReadOnly) return;
    const bundle = {
      manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes),
      tx_id: cand.txId, db_incarnation: cand.dbIncarnation, bundle_ver: cand.bundleVer,
    };
    if (typeof store.commitBundleAtomic === "function") {
      await store.commitBundleAtomic({ bundle, expectedBundleVer, mediaId, mediaDataUrl, clearAll });
    } else {
      if (clearAll) await store.clear();
      await store.set("db_bundle", bundle);
      if (mediaId && mediaDataUrl) await store.set("media_map", { ...Object.fromEntries(mediaCache), [mediaId]: mediaDataUrl });
    }
  }

  async function loadPersistedDb() {
    if (framedReadOnly) return false;
    const bundle = await store.get("db_bundle");
    if (!bundle?.manifest_b64 || !bundle?.ckpt_b64) return false;
    manifestB64 = bundle.manifest_b64;
    ckptB64 = bundle.ckpt_b64;
    walBytes = base64ToBytes(bundle.wal_b64 || "");
    if (typeof bundle.tx_id === "number") lastTxId = Number(bundle.tx_id);
    if (typeof bundle.db_incarnation === "number" && bundle.db_incarnation >= 1) dbIncarnation = Number(bundle.db_incarnation);
    if (typeof bundle.bundle_ver === "number" && bundle.bundle_ver >= 0) bundleVer = Number(bundle.bundle_ver);
    if (typeof store.loadAllMedia === "function") {
      mediaCache.clear();
      for (const [k, v] of (await store.loadAllMedia()).entries()) mediaCache.set(k, v);
    } else {
      const savedMedia = await store.get("media_map");
      if (savedMedia && typeof savedMedia === "object") for (const [k, v] of Object.entries(savedMedia)) mediaCache.set(k, v);
    }
    return true;
  }

  async function seed({ clearAll = false, bumpIncarnation = false } = {}) {
    const r = bWasm.callBytes("backend_seed", null, { initCap: 65536 });
    if (!r.ok) throw new Error("backend_seed failed");
    const parsed = JSON.parse(TD.decode(r.bytes));
    if (!parsed.ok) throw new Error(parsed.error || "seed failed");
    const cand = {
      manifestB64: parsed.manifest_b64, ckptB64: parsed.ckpt_b64, walBytes: base64ToBytes(parsed.wal_b64),
      txId: Number(parsed.stats?.tx_id || 0), dbIncarnation: bumpIncarnation ? dbIncarnation + 1 : dbIncarnation,
      bundleVer: clearAll ? 1 : bundleVer + 1,
    };
    await commitStagedBundle(cand, { expectedBundleVer: clearAll ? null : bundleVer, clearAll });
    ({ manifestB64, ckptB64, walBytes, txId: lastTxId, dbIncarnation, bundleVer } = cand);
    return parsed.stats;
  }

  async function ensureSession() {
    const r = await withDbLock(() => runRequestDirectUnlocked({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN }));
    if (r.status === 200) try { authSession = JSON.parse(r.body); } catch { /* ignore */ }
    return authSession;
  }

  async function init(initialBackendSrc = "") {
    await withDbLock(async () => {
      backendSrc = initialBackendSrc;
      if (!(await loadPersistedDb())) await seed();
    });
    await ensureSession();
  }

  async function resetDb() {
    if (framedReadOnly) throw new Error("Framed read-only preview: open in a new tab to reset AlienDB.");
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

  async function crashAndRespawnBackend({ onBeginCrash = null, onBeginRecovery = null, onReloadBackendSrc = null, onFinishRespawn = null } = {}) {
    return withDbLock(async () => {
      await onBeginCrash?.();
      invalidateConfirmTokens();
      authSession = null; manifestB64 = ""; ckptB64 = ""; walBytes = new Uint8Array(0);
      mediaCache.clear(); reqTimestamps.length = 0;
      let ok = false;
      try {
        await onBeginRecovery?.();
        bWasm.recycle();
        const reloadedSrc = onReloadBackendSrc ? await onReloadBackendSrc() : null;
        if (typeof reloadedSrc === "string" && reloadedSrc.length > 0 && checkBackend(reloadedSrc).ok) backendSrc = reloadedSrc;
        if (framedReadOnly || !(await loadPersistedDb())) await seed();
        const sr = await runRequestDirectUnlocked({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN, skipReload: true });
        if (sr.status === 200) try { authSession = JSON.parse(sr.body); } catch { /* ignore */ }
        ok = true;
      } finally {
        await onFinishRespawn?.(ok);
      }
      return { ok, txId: lastTxId, dbIncarnation, uploadedPhotos: mediaCache.size };
    });
  }

  function setUiBase(src, ambc, schemaHash = "") {
    if (typeof src === "string" && src.length > 0 && ambc instanceof Uint8Array && ambc.length > 0) {
      lastUiBytes = TE.encode(src); lastAmbc = ambc.slice(); lastSchemaHash = String(schemaHash || "");
    } else {
      lastUiBytes = null; lastAmbc = null; lastSchemaHash = "";
    }
  }

  function fmtCompileErr(r) {
    if (!r.bytes.length) return `compile error (rc=${r.rc})`;
    try { const j = JSON.parse(TD.decode(r.bytes)); return `[${j.code}] ${j.msg}`; } catch { return TD.decode(r.bytes); }
  }

  function compileUi(src) {
    const t0 = nowFn();
    const srcBytes = TE.encode(src);
    if (cWasm.hasExport("ambc_inc_diff")) {
      const hasBase = Boolean(lastUiBytes && lastAmbc?.length > 0);
      const prev = hasBase ? lastUiBytes : new Uint8Array(0);
      const req = new Uint8Array(4 + prev.length + srcBytes.length);
      new DataView(req.buffer).setUint32(0, prev.length, true);
      if (prev.length > 0) req.set(prev, 4);
      req.set(srcBytes, 4 + prev.length);
      const inc = cWasm.callBytes("ambc_inc_diff", req, { initCap: 98304, hasErrSentinel: true });
      const ms = nowFn() - t0;
      if (!inc.ok) return { ok: false, error: fmtCompileErr(inc), ms };
      if (inc.bytes.length >= 12) {
        const dv = new DataView(inc.bytes.buffer, inc.bytes.byteOffset, inc.bytes.byteLength);
        const mode = dv.getUint8(0), recompiledFns = dv.getUint16(1, true);
        const amdpLen = dv.getUint32(4, true), ambcLen = dv.getUint32(8, true);
        if (12 + amdpLen + ambcLen === inc.bytes.length) {
          const amdp = inc.bytes.slice(12, 12 + amdpLen);
          const modeName = ["noop", "fast", "full", "schema"][mode] || "full";
          if (mode === 0 && hasBase) {
            lastUiBytes = srcBytes;
            return { ok: true, ambc: lastAmbc.slice(), amdp, mode, modeName, recompiledFns: 0, schemaHash: lastSchemaHash, ms };
          }
          const ambc = inc.bytes.slice(12 + amdpLen, 12 + amdpLen + ambcLen);
          if (ambc.length > 0) {
            const h = cWasm.callBytes("ambc_schema_hash", srcBytes, { initCap: 256, hasErrSentinel: true });
            const schemaHash = h.ok ? TD.decode(h.bytes) : "";
            lastUiBytes = srcBytes; lastAmbc = ambc.slice(); lastSchemaHash = schemaHash;
            return { ok: true, ambc, amdp, mode, modeName, recompiledFns, schemaHash, ms };
          }
        }
      }
    }
    const comp = cWasm.callBytes("ambc_compile", srcBytes, { initCap: 65536, hasErrSentinel: true });
    const ms = nowFn() - t0;
    if (!comp.ok) return { ok: false, error: fmtCompileErr(comp), ms };
    const h = cWasm.callBytes("ambc_schema_hash", srcBytes, { initCap: 256, hasErrSentinel: true });
    const schemaHash = h.ok ? TD.decode(h.bytes) : "";
    lastUiBytes = srcBytes; lastAmbc = comp.bytes.slice(); lastSchemaHash = schemaHash;
    return { ok: true, ambc: comp.bytes, amdp: new Uint8Array(0), mode: 2, modeName: "full", recompiledFns: 0, schemaHash, ms };
  }

  function checkBackend(src) {
    const t0 = nowFn();
    const r = bWasm.callBytes("backend_check", TE.encode(src), { initCap: 4096 });
    const ms = nowFn() - t0;
    return r.ok ? { ...JSON.parse(TD.decode(r.bytes)), ms } : { ok: false, error: `backend_check rc=${r.rc}`, ms };
  }

  function setBackendSrc(src) {
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview: editing backend.aln is disabled.", ms: 0 };
    if (osGate?.checkDbWrite) {
      const g = osGate.checkDbWrite("set_backend_src");
      if (g && g.ok === false) return { ok: false, error: g.error || "ERR_CAP_DENIED", ms: 0 };
    }
    const chk = checkBackend(src);
    if (chk.ok) { backendSrc = src; backendRev++; invalidateConfirmTokens(); }
    return chk;
  }

  const isReadOnlyAql = (aqlText) => Boolean(pgCoreCall("is_readonly_aql", { aql: String(aqlText || "") }).value);

  function mkBlockedEntry(method, path, query, route, errMsg, ms) {
    return {
      method, path: query ? `${path}?${query}` : path, status: 403, route,
      contentType: "application/json", body: JSON.stringify({ ok: false, error: errMsg }),
      txId: lastTxId, lsn: 0, walBytes: walBytes.length, ckptBytes: base64ToBytes(ckptB64).length,
      sseEvent: "", stats: null, ms,
    };
  }

  function runRequestDirectUnlocked({
    method = "GET", path = "/api/feed", query = "", contentType = "application/json",
    body = "", bodyBytes = null, useAuth = true, silent = false, callerDomain = "workbench",
    _internalToken = null, skipReload = false, skipOsGate = false,
  } = {}) {
    const ownedBytes = bodyBytes == null ? null : (ArrayBuffer.isView(bodyBytes)
      ? new Uint8Array(bodyBytes.buffer, bodyBytes.byteOffset, bodyBytes.byteLength).slice()
      : new Uint8Array(bodyBytes).slice());
    return (async () => {
      const t0 = nowFn();
      const isInternal = _internalToken === INTERNAL_SESSION_TOKEN && method === "POST" && path === "/api/auth/session";
      const aqlPayload = (method === "POST" && path === "/api/aql") ? (ownedBytes ? TD.decode(ownedBytes) : body) : "";
      const cls = pgCoreCall("classify_request", { method, path, payload: aqlPayload, isInternal });
      if (!cls?.ok) {
        const entry = mkBlockedEntry(method, path, query, "request_classification_failed", cls?.error || "Request classification failed (fail-closed).", nowFn() - t0);
        if (!silent) onNetwork?.(entry);
        return entry;
      }
      if (framedReadOnly && cls.requiresWrite) {
        const entry = mkBlockedEntry(method, path, query, "framed_readonly_lockout", "Framed read-only preview: open in a new tab to mutate state.", nowFn() - t0);
        if (!silent) onNetwork?.(entry);
        return entry;
      }
      if (!skipReload && !framedReadOnly && cls.isMutVerb && !isInternal) {
        const prevTx = lastTxId, prevInc = dbIncarnation;
        await loadPersistedDb();
        if (lastTxId !== prevTx || dbIncarnation !== prevInc) invalidateConfirmTokens();
      }
      if (!skipOsGate && !isInternal && osGate) {
        const rawDom = callerDomain === undefined ? "workbench" : callerDomain;
        let gateRes;
        if (rawDom !== "workbench" && rawDom !== "alienpic-ui" && rawDom !== "alienai") {
          gateRes = { ok: false, error: `ERR_UNKNOWN_DOMAIN: unsupported callerDomain '${String(rawDom)}'` };
        } else {
          const fn = cls.requiresWrite ? osGate.checkDbWrite : osGate.checkDbRead;
          const m = fn ? fn(`${method} ${path}`, rawDom) : { ok: true };
          gateRes = m && typeof m.then === "function" ? await m : m;
        }
        if (gateRes && gateRes.ok === false) {
          const entry = mkBlockedEntry(method, path, query, "alienos_cap_denied", gateRes.error || "ERR_CAP_DENIED", nowFn() - t0);
          if (!silent) onNetwork?.(entry);
          return entry;
        }
      }
      const nowMs = Date.now(), nowUnix = Math.floor(nowMs / 1000);
      while (reqTimestamps.length && nowMs - reqTimestamps[0] > 60000) reqTimestamps.shift();
      if (!silent) reqTimestamps.push(nowMs);
      const env = {
        manifest_b64: manifestB64, ckpt_b64: ckptB64, wal_b64: bytesToBase64(walBytes), backend_src: backendSrc,
        method, path, query, content_type: contentType,
        body: ownedBytes ? "" : body, body_b64: ownedBytes ? bytesToBase64(ownedBytes) : "",
        now_unix: nowUnix, window_reqs: silent ? 0 : reqTimestamps.length,
        authorization: useAuth && authSession?.jwt ? `Bearer ${authSession.jwt}` : "",
        csrf_header: useAuth && authSession?.csrf ? authSession.csrf : "",
        csrf_cookie: useAuth && authSession?.csrf ? authSession.csrf : "",
      };
      const r = bWasm.callBytes("backend_handle", TE.encode(JSON.stringify(env)), { initCap: 65536 });
      const ms = nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const parsed = JSON.parse(TD.decode(r.bytes));
      if ((framedReadOnly || (!cls.requiresWrite && !isInternal)) && parsed.wal_append_b64) {
        const entry = mkBlockedEntry(method, path, query, framedReadOnly ? "framed_readonly_mutation_blocked" : "readonly_mutation_blocked",
          "Unexpected WAL mutation output rejected for read-only request.", ms);
        if (!silent) onNetwork?.(entry);
        return entry;
      }
      if (parsed.wal_append_b64) {
        let cand = {
          manifestB64, ckptB64, walBytes: concatBytes(walBytes, base64ToBytes(parsed.wal_append_b64)),
          txId: parsed.tx_id ? Number(parsed.tx_id) : lastTxId, dbIncarnation, bundleVer: bundleVer + 1,
        };
        if (!framedReadOnly && cand.walBytes.length >= WAL_COMPACT_THRESHOLD) {
          const cr = bWasm.callBytes("backend_compact", TE.encode(JSON.stringify({ manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes) })), { initCap: 65536 });
          if (cr.ok) {
            const cp = JSON.parse(TD.decode(cr.bytes));
            if (cp.ok) cand = { ...cand, manifestB64: cp.manifest_b64, ckptB64: cp.ckpt_b64, walBytes: base64ToBytes(cp.wal_b64) };
          }
        }
        const mediaId = parsed.media_id || null;
        const mediaDataUrl = mediaId && parsed.media_b64 ? `data:image/jpeg;base64,${parsed.media_b64}` : null;
        await commitStagedBundle(cand, { expectedBundleVer: bundleVer, mediaId, mediaDataUrl });
        ({ manifestB64, ckptB64, walBytes, txId: lastTxId, bundleVer } = cand);
        if (mediaId && mediaDataUrl) mediaCache.set(mediaId, mediaDataUrl);
        if (onWarehouseDelta && !framedReadOnly) {
          const dRes = pgCoreCall("build_delta_events", { method, path, status: parsed.status, body: parsed.body || "", nowUnix, nextEventId });
          if (dRes.ok) {
            nextEventId = dRes.nextEventId;
            for (const ev of dRes.events || []) onWarehouseDelta(ev.table, ev.row);
          }
        }
        bc?.postMessage({ type: "WAL_SYNC", sse: parsed.sse_event, tx_id: parsed.tx_id });
      } else if (parsed.tx_id) {
        lastTxId = Number(parsed.tx_id);
      }
      const entry = {
        method, path: query ? `${path}?${query}` : path, status: parsed.status, route: parsed.route,
        contentType: parsed.content_type, body: parsed.body, txId: parsed.tx_id, lsn: parsed.lsn,
        walBytes: walBytes.length, ckptBytes: base64ToBytes(ckptB64).length, sseEvent: parsed.sse_event, stats: parsed.stats, ms,
      };
      if (!silent) onNetwork?.(entry);
      return entry;
    })();
  }

  function request(opts = {}) {
    const { _internalToken: _1, skipReload: _2, skipOsGate: _3, ...safe } = opts;
    return withDbLock(() => runRequestDirectUnlocked(safe));
  }

  async function getFeedCandidates({ world = "All", sort = "", callerDomain = "workbench" } = {}) {
    const parts = ["candidates=1"];
    if (world && world !== "All") parts.push(`world=${encodeURIComponent(world)}`);
    if (sort) parts.push(`sort=${encodeURIComponent(sort)}`);
    const r = await request({ method: "GET", path: "/api/feed", query: parts.join("&"), silent: true, callerDomain });
    return r.status === 200 ? { ok: true, ...JSON.parse(r.body), txId: r.txId } : { ok: false, status: r.status, posts: [] };
  }

  function createPendingConfirmToken({ action, normalizedArgs, llmGenId, actingExplorer = "@explorer", aiGen = 1, uiGen = 1, osBootId = null }) {
    const nonce = `${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    const rec = {
      nonce, action, normalizedArgs: structuredClone(normalizedArgs), actingExplorer,
      dbTx: lastTxId, dbIncarnation, backendRev, llmGenId: Number(llmGenId || 0),
      aiGen: Number(aiGen || 1), uiGen: Number(uiGen || 1),
      osBootId: osBootId !== null ? Number(osBootId) : Number(osGate?.getBootId?.() ?? 1),
      state: "PENDING", cancelled: false, used: false,
    };
    pendingConfirmTokens.set(nonce, rec);
    return rec;
  }

  function checkTokenHeader(nonce) {
    if (framedReadOnly) return { err: "Framed read-only preview blocks mutating tool confirmations." };
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return { err: "Confirmation token not found or expired." };
    if (rec.used || rec.state === "CONSUMED") return { err: "Confirmation token already consumed (replay blocked)." };
    if (rec.cancelled || rec.state !== "PENDING") return { err: "Confirmation token was cancelled or is already executing." };
    return { rec };
  }

  function consumeConfirmToken(nonce, { action, normalizedArgs, llmGenId, actingExplorer = "@explorer", liveBootId = null }) {
    const { rec, err } = checkTokenHeader(nonce);
    if (err) return { ok: false, error: err };
    const curBoot = liveBootId !== null ? Number(liveBootId) : Number(osGate?.getBootId?.() ?? rec.osBootId);
    const v = pgCoreCall("verify_confirm", {
      mode: "consume", rec,
      live: { action, normalizedArgs, actingExplorer, llmGenId: Number(llmGenId || 0), osBootId: curBoot, dbTx: lastTxId, dbIncarnation, backendRev },
    });
    if (!v.ok) return v;
    rec.used = true; rec.state = "CONSUMED";
    return { ok: true, record: rec };
  }

  function executeConfirmedLike(nonce, { postId, llmGenId, actingExplorer = "@explorer", liveAiGen = null, liveLlmGenId = null, liveBootId = null } = {}) {
    const { rec, err } = checkTokenHeader(nonce);
    if (err) return Promise.resolve({ ok: false, error: err });
    rec.state = "EXECUTING";
    return withDbLock(async () => {
      if (!framedReadOnly) {
        const prevTx = lastTxId, prevInc = dbIncarnation;
        await loadPersistedDb();
        if (lastTxId !== prevTx || dbIncarnation !== prevInc) rec.cancelled = true;
      }
      const curBoot = osGate?.getBootId ? Number(osGate.getBootId()) : (liveBootId !== null ? Number(liveBootId) : rec.osBootId);
      const v = pgCoreCall("verify_confirm", {
        mode: "like", rec,
        live: {
          postId, actingExplorer, llmGenId: liveLlmGenId !== null ? Number(liveLlmGenId) : Number(llmGenId || 0),
          aiGen: liveAiGen !== null ? Number(liveAiGen) : rec.aiGen, osBootId: curBoot, dbTx: lastTxId, dbIncarnation, backendRev,
        },
      });
      if (!v.ok) { rec.state = "STALE"; return v; }
      if (osGate?.authorizeConfirmedLike) {
        const capRes = osGate.authorizeConfirmedLike(rec);
        const postBoot = osGate?.getBootId ? Number(osGate.getBootId()) : rec.osBootId;
        if (!capRes?.ok || rec.cancelled || postBoot !== rec.osBootId) {
          rec.state = "STALE";
          return { ok: false, error: capRes?.ok ? "Confirmation invalidated: OS boot changed during authorization." : (capRes?.error || "ERR_CAP_DENIED") };
        }
      }
      let res;
      try {
        res = await runRequestDirectUnlocked({ method: "POST", path: `/api/posts/${rec.normalizedArgs.post_id}/like`, skipReload: true, skipOsGate: true });
      } catch (e) { rec.state = "STALE"; return { ok: false, error: String(e?.message || e) }; }
      if (!res || res.status < 200 || res.status >= 300) {
        rec.state = "STALE";
        return { ok: false, error: `HTTP ${res?.status ?? 0}: ${res?.body || "like failed"}`, response: res };
      }
      rec.used = true; rec.state = "CONSUMED";
      return { ok: true, response: res };
    });
  }

  function executeConfirmedDraft(nonce, { world, caption, llmGenId, actingExplorer = "@explorer", liveAiGen = null, liveUiGen = null, liveBootId = null } = {}) {
    const { rec, err } = checkTokenHeader(nonce);
    if (err) return { ok: false, error: err };
    const curBoot = osGate?.getBootId ? Number(osGate.getBootId()) : (liveBootId !== null ? Number(liveBootId) : rec.osBootId);
    const v = pgCoreCall("verify_confirm", {
      mode: "draft", rec,
      live: {
        world, caption, actingExplorer, llmGenId: Number(llmGenId || 0),
        aiGen: liveAiGen !== null ? Number(liveAiGen) : rec.aiGen,
        uiGen: liveUiGen !== null ? Number(liveUiGen) : rec.uiGen, osBootId: curBoot,
      },
    });
    if (!v.ok) { rec.state = "STALE"; return v; }
    if (osGate?.authorizeConfirmedDraft) {
      const capRes = osGate.authorizeConfirmedDraft(rec);
      const postBoot = osGate?.getBootId ? Number(osGate.getBootId()) : rec.osBootId;
      if (!capRes?.ok || rec.cancelled || postBoot !== rec.osBootId) {
        rec.state = "STALE";
        return { ok: false, error: capRes?.ok ? "Confirmation invalidated: OS boot changed during authorization." : (capRes?.error || "ERR_CAP_DENIED") };
      }
    }
    rec.used = true; rec.state = "CONSUMED";
    return { ok: true, record: rec };
  }

  return {
    init, resetDb, crashAndRespawnBackend, compileUi, setUiBase, checkBackend, setBackendSrc,
    getBackendSrc: () => backendSrc, getBackendRev: () => backendRev, getDbIncarnation: () => dbIncarnation,
    ensureSession, request, getFeedCandidates,
    async saveMedia(id, dataUrl) {
      if (framedReadOnly) return;
      if (osGate?.checkDbWrite) { const g = await osGate.checkDbWrite("save_media"); if (g && g.ok === false) throw new Error(g.error || "ERR_CAP_DENIED"); }
      await withDbLock(async () => {
        if (typeof store.commitBundleAtomic === "function") await store.set(`media:${id}`, dataUrl);
        else await store.set("media_map", { ...Object.fromEntries(mediaCache), [id]: dataUrl });
        mediaCache.set(id, dataUrl);
      });
    },
    getMediaUrl: (id) => mediaCache.get(id) || null,
    isReadOnlyAql, createPendingConfirmToken, consumeConfirmToken, executeConfirmedLike, executeConfirmedDraft,
    cancelConfirmToken(nonce) {
      const rec = pendingConfirmTokens.get(nonce);
      if (!rec) return false;
      rec.cancelled = true;
      if (rec.state === "PENDING") rec.state = "CANCELLED";
      pendingConfirmTokens.delete(nonce);
      return true;
    },
    invalidateConfirmTokens,
    isFramedReadOnly: () => framedReadOnly,
    getCurrentTxId: () => lastTxId,
    getStorageStats: () => ({
      manifestBytes: base64ToBytes(manifestB64).length, ckptBytes: base64ToBytes(ckptB64).length,
      walBytes: walBytes.length, uploadedPhotos: mediaCache.size, txId: lastTxId, dbIncarnation, bundleVer,
    }),
    close() { bc?.close(); },
  };
}

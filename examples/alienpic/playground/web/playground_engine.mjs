// examples/alienpic/playground/web/playground_engine.mjs
// Browser & Node.js Wasm runtime bridge for the Zero-Server AlienPic Full-Stack Playground v2.
// Coordinates:
//   1. alien_mobile_compiler.wasm (exp.mobile.bc_emit -> live AMBC v1 compilation + AMSD schema hash)
//   2. alienpic_backend.wasm      (exp.web.* + exp.db.* -> AlienWeb routes, SafeHtml SSR, JWT/CSRF,
//                                  RFC 7578 upload, AlienDB MVCC + AlienGraph + ADBM/ADBC/ADBW WAL,
//                                  GET /api/feed?candidates=1 for real-time Alien-ML ranking)
//   3. Framed read-only clickjacking lockout (pure in-memory storage, zero writes/mutations)
//   4. Live OLTP -> Warehouse delta event emitter + strict Agentic Tool Confirm dispatcher.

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
  nowFn = () => performance.now(),
} = {}) {
  const [compMod, backMod] = await Promise.all([
    WebAssembly.instantiate(compilerWasmBytes, {}),
    WebAssembly.instantiate(backendWasmBytes, {}),
  ]);
  const cExp = compMod.instance.exports;
  const bExp = backMod.instance.exports;
  // Framed read-only lockout: NEVER touch IndexedDB on cold boot; force pure in-memory store!
  const store = framedReadOnly ? createMemoryStorage() : (storage || createIdbStorage());

  let manifestB64 = "";
  let ckptB64 = "";
  let walBytes = new Uint8Array(0);
  let backendSrc = "";
  let authSession = null;
  let lastTxId = 0;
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

  if (!framedReadOnly && typeof BroadcastChannel !== "undefined") {
    bc = new BroadcastChannel("alienpic-wasm-cdc");
    bc.onmessage = (ev) => {
      if (ev.data?.type === "WAL_SYNC") {
        withDbLock(async () => {
          const prevTx = lastTxId;
          await loadPersistedDb();
          if (typeof ev.data?.tx_id === "number" && (ev.data.tx_id | 0) > lastTxId) {
            lastTxId = ev.data.tx_id | 0;
          }
          if (lastTxId !== prevTx || ev.data?.reason === "reset") {
            pendingConfirmTokens.clear();
          }
          onCdc?.(ev.data);
        });
      }
    };
  }

  async function persistDb() {
    if (framedReadOnly) return;
    await store.set("db_bundle", {
      manifest_b64: manifestB64,
      ckpt_b64: ckptB64,
      wal_b64: bytesToB64(walBytes),
      tx_id: lastTxId,
    });
  }

  async function loadPersistedDb() {
    if (framedReadOnly) return false;
    const bundle = await store.get("db_bundle");
    if (bundle && bundle.manifest_b64 && bundle.ckpt_b64) {
      manifestB64 = bundle.manifest_b64;
      ckptB64 = bundle.ckpt_b64;
      walBytes = b64ToBytes(bundle.wal_b64 || "");
      if (typeof bundle.tx_id === "number") lastTxId = bundle.tx_id | 0;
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
    lastTxId = parsed.stats?.tx_id | 0;
    await persistDb();
    return parsed.stats;
  }

  async function init(initialBackendSrc = "") {
    await withDbLock(async () => {
      backendSrc = initialBackendSrc;
      const loaded = await loadPersistedDb();
      if (!loaded) await seed();
      if (!framedReadOnly) {
        const savedMedia = await store.get("media_map");
        if (savedMedia && typeof savedMedia === "object") {
          for (const [k, v] of Object.entries(savedMedia)) mediaCache.set(k, v);
        }
      }
    });
    await ensureSession();
  }

  async function resetDb() {
    if (framedReadOnly) {
      throw new Error("Framed read-only preview: open in a new tab to reset AlienDB.");
    }
    const stats = await withDbLock(async () => {
      mediaCache.clear();
      reqTimestamps.length = 0;
      pendingConfirmTokens.clear();
      await store.clear();
      const st = await seed();
      bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: st.tx_id });
      return st;
    });
    await ensureSession();
    return stats;
  }

  async function compactIfNeeded() {
    if (framedReadOnly || walBytes.length < WAL_COMPACT_THRESHOLD) return;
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
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview: editing backend.aln is disabled.", ms: 0 };
    const chk = checkBackend(src);
    if (chk.ok) backendSrc = src;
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
    mediaCache.set(id, dataUrl);
    await store.set("media_map", Object.fromEntries(mediaCache.entries()));
  }

  function getMediaUrl(id) {
    return mediaCache.get(id) || null;
  }

  /** Strip leading SQL whitespace, -- line comments, and block comments, then allowlist strictly read-only SELECT / SHOW. */
  function isReadOnlySql(sqlText) {
    let s = String(sqlText || "");
    while (true) {
      s = s.replace(/^\s+/, "");
      if (s.startsWith("--")) {
        const nl = s.indexOf("\n");
        s = nl < 0 ? "" : s.slice(nl + 1);
      } else if (s.startsWith("/*")) {
        const end = s.indexOf("*/", 2);
        s = end < 0 ? "" : s.slice(end + 2);
      } else {
        break;
      }
    }
    const upper = s.toUpperCase();
    // Reject multi-statement batches (semicolon followed by non-whitespace) and allow only SELECT / SHOW TABLES
    const semi = upper.indexOf(";");
    if (semi >= 0 && upper.slice(semi + 1).trim().length > 0) return false;
    return /^(SELECT|SHOW)\b/.test(upper);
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

  function runRequestUnlocked({
    method = "GET",
    path = "/api/feed",
    query = "",
    contentType = "application/json",
    body = "",
    bodyBytes = null,
    useAuth = true,
    silent = false,
    _internalToken = null,
  } = {}) {
    return (async () => {
      const t0 = nowFn();
      const isInternalSession = _internalToken === INTERNAL_SESSION_TOKEN && method === "POST" && path === "/api/auth/session";
      // Framed read-only lockout enforced inside dispatch (inspects exact body or bodyBytes payload!)
      if (framedReadOnly && !isInternalSession) {
        const isMutVerb = method !== "GET" && method !== "HEAD";
        const effectivePayload = bodyBytes ? TD.decode(bodyBytes) : body;
        const isReadSql = method === "POST" && path === "/api/sql" && isReadOnlySql((() => {
          try { return JSON.parse(effectivePayload).sql; } catch { return effectivePayload; }
        })());
        if (isMutVerb && !isReadSql) {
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
      }

      const nowMs = Date.now();
      const nowUnix = Math.floor(nowMs / 1000);
      // Reload persisted DB bundle under the cross-tab Web Lock before any non-GET request so sibling tab commits are never clobbered!
      if (!framedReadOnly && method !== "GET" && method !== "HEAD" && !isInternalSession) {
        const prevTx = lastTxId;
        await loadPersistedDb();
        if (lastTxId !== prevTx) pendingConfirmTokens.clear();
      }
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
      const r = callWasmBytes(bExp, bExp.backend_handle, TE.encode(JSON.stringify(env)), 65536, false);
      const ms = nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const parsed = JSON.parse(TD.decode(r.bytes));
      if (parsed.tx_id) lastTxId = parsed.tx_id | 0;

      if (parsed.wal_append_b64) {
        walBytes = concatBytes(walBytes, b64ToBytes(parsed.wal_append_b64));
        await persistDb();
        await compactIfNeeded();
        if (parsed.media_id && parsed.media_b64) {
          await saveMedia(parsed.media_id, `data:image/jpeg;base64,${parsed.media_b64}`);
        }
        emitDeltaForMutation(method, path, parsed, nowUnix);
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
    })();
  }

  function requestInternal(opts) {
    return withDbLock(() => runRequestUnlocked(opts));
  }

  function request(opts = {}) {
    // Public callers cannot pass internal session exemption tokens!
    const { _internalToken: _ignored, ...safeOpts } = opts;
    return withDbLock(() => runRequestUnlocked(safeOpts));
  }

  /** Fetch up to 100 feed candidate posts with canonical raw caption_len + author_pop for ML scoring. */
  async function getFeedCandidates({ world = "All", sort = "" } = {}) {
    const parts = ["candidates=1"];
    if (world && world !== "All") parts.push(`world=${encodeURIComponent(world)}`);
    if (sort) parts.push(`sort=${encodeURIComponent(sort)}`);
    const r = await request({ method: "GET", path: "/api/feed", query: parts.join("&"), silent: true });
    if (r.status !== 200) return { ok: false, status: r.status, posts: [] };
    return { ok: true, ...JSON.parse(r.body), txId: r.txId };
  }

  /** Create a single-use full-argument confirmation token bound to exact action + state snapshot. */
  function createPendingConfirmToken({ action, normalizedArgs, llmGenId, actingExplorer = "@explorer" }) {
    const nonce = `${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    const record = {
      nonce,
      action,
      normalizedArgs: structuredClone(normalizedArgs),
      actingExplorer,
      dbTx: lastTxId,
      llmGenId: llmGenId | 0,
      used: false,
    };
    pendingConfirmTokens.set(nonce, record);
    return record;
  }

  /** Consume a single-use confirmation token only if it matches exact action, args, explorer, dbTx, and llmGenId. */
  function consumeConfirmToken(nonce, { action, normalizedArgs, llmGenId, actingExplorer = "@explorer" }) {
    if (framedReadOnly) return { ok: false, error: "Framed read-only preview blocks mutating tool confirmations." };
    const rec = pendingConfirmTokens.get(nonce);
    if (!rec) return { ok: false, error: "Confirmation token not found or expired." };
    if (rec.used) return { ok: false, error: "Confirmation token already consumed (replay blocked)." };
    if (
      rec.action !== action ||
      rec.actingExplorer !== actingExplorer ||
      rec.llmGenId !== (llmGenId | 0) ||
      rec.dbTx !== lastTxId ||
      JSON.stringify(rec.normalizedArgs) !== JSON.stringify(normalizedArgs)
    ) {
      return { ok: false, error: "Confirmation token mismatch (arguments or DB state changed since preview)." };
    }
    rec.used = true;
    return { ok: true, record: rec };
  }

  /** Atomically reconcile persisted tx_id, verify + consume Confirm token, AND dispatch DB mutation inside withDbLock! */
  function executeConfirmedLike(nonce, { postId, llmGenId, actingExplorer = "@explorer" }) {
    return withDbLock(async () => {
      if (!framedReadOnly) {
        const prevTx = lastTxId;
        await loadPersistedDb();
        if (lastTxId !== prevTx) pendingConfirmTokens.clear();
      }
      const check = consumeConfirmToken(nonce, {
        action: "like_post",
        normalizedArgs: { post_id: postId },
        llmGenId,
        actingExplorer,
      });
      if (!check.ok) return { ok: false, error: check.error };
      const res = await runRequestUnlocked({ method: "POST", path: `/api/posts/${postId}/like` });
      return { ok: true, response: res };
    });
  }

  /** Invalidate all pending mutating-tool Confirm tokens (called on LLM unload or new generation). */
  function invalidateConfirmTokens() {
    pendingConfirmTokens.clear();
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
    getFeedCandidates,
    saveMedia,
    getMediaUrl,
    createPendingConfirmToken,
    consumeConfirmToken,
    executeConfirmedLike,
    invalidateConfirmTokens,
    isFramedReadOnly: () => framedReadOnly,
    getCurrentTxId: () => lastTxId,
    getStorageStats: () => ({
      manifestBytes: b64ToBytes(manifestB64).length,
      ckptBytes: b64ToBytes(ckptB64).length,
      walBytes: walBytes.length,
      uploadedPhotos: mediaCache.size,
      txId: lastTxId,
    }),
    close() { bc?.close(); },
  };
}

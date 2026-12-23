// examples/alienpic/playground/web/playground_engine.mjs
// Thin browser/Node Wasm persistence & lock coordinator backed by Pure-Alien pg_engine_core.aln.

import { base64ToBytes, bytesToBase64, compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";
import { pgCoreCall, pgRunScript, pgRunScriptSync, pgRunScriptThen } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const NUMERIC_OVERRIDES = new Set(["postId", "llmGenId", "liveLlmGenId", "liveAiGen", "liveUiGen", "liveBootId"]);
/** Durable commit guard: evaluated inside the storage write (transaction) immediately before persisting. */
const assertGuard = (guard) => {
  if (guard && !guard()) {
    throw Object.assign(new Error("Confirmation invalidated at durable commit"), { code: "ERR_CONFIRM_STALE" });
  }
};
const WAL_COMPACT_THRESHOLD = 32768, IDB_NAME = "alienpic_wasm_playground_v1", IDB_STORE = "kv";
const INTERNAL_SESSION_TOKEN = Symbol("internal_session");

function base64DecodedLen(b64) {
  if (!b64 || typeof b64 !== "string") return 0;
  const n = b64.length, pad = b64.endsWith("==") ? 2 : (b64.endsWith("=") ? 1 : 0);
  return Math.max(0, Math.floor((n * 3) / 4) - pad);
}

function concatBytes(a, b) {
  if (!a.length) return b.slice();
  if (!b.length) return a.slice();
  const out = new Uint8Array(a.length + b.length);
  out.set(a, 0); out.set(b, a.length);
  return out;
}

function mkBlockedEntry(method, path, query, route, errMsg, txId, walLen, ckptLen, ms) {
  return {
    method, path: query ? `${path}?${query}` : path, status: 403, route, contentType: "application/json",
    body: JSON.stringify({ ok: false, error: errMsg }), txId, lsn: 0, walBytes: walLen, ckptBytes: ckptLen, sseEvent: "", stats: null, ms,
  };
}

function createMemoryStorage() {
  const m = new Map();
  return {
    get: async (k) => (m.has(k) ? m.get(k) : null), set: async (k, v) => { m.set(k, v); },
    del: async (k) => { m.delete(k); }, clear: async () => { m.clear(); },
    async loadAllMedia() {
      const out = new Map(Object.entries(m.get("media_map") || {}));
      for (const [k, v] of m.entries()) if (k.startsWith("media:")) out.set(k.slice(6), v);
      return out;
    },
    async commitBundleAtomic({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false,
      guard = null }) {
      assertGuard(guard);
      if (clearAll) m.clear();
      else if (expectedBundleVer !== null) {
        const curVer = Number(m.get("db_bundle")?.bundle_ver || 0);
        if (curVer !== expectedBundleVer) throw Object.assign(new Error(`Storage bundle version conflict (${curVer} != ${expectedBundleVer})`), { code: "ERR_STORAGE_CONFLICT" });
      }
      m.set("db_bundle", bundle);
      if (mediaId && mediaDataUrl) m.set(`media:${mediaId}`, mediaDataUrl);
      return true;
    },
  };
}

function createIdbStorage() {
  if (typeof indexedDB === "undefined") return createMemoryStorage();
  const openDb = () => new Promise((res, rej) => {
    const req = indexedDB.open(IDB_NAME, 1);
    req.onupgradeneeded = () => { if (!req.result.objectStoreNames.contains(IDB_STORE)) req.result.createObjectStore(IDB_STORE); };
    req.onsuccess = () => res(req.result); req.onerror = () => rej(req.error || new Error("IndexedDB open failed"));
  });
  const runTx = async (mode, fn) => {
    const db = await openDb();
    return new Promise((res, rej) => {
      const tx = db.transaction(IDB_STORE, mode); let out = null, err = null;
      const r = fn(tx.objectStore(IDB_STORE), tx, (v) => { out = v; }, (e) => { err = e; });
      tx.oncomplete = () => { db.close(); res(r && "result" in r ? (r.result ?? null) : out); };
      tx.onabort = () => { db.close(); rej(err || tx.error || new Error("IndexedDB aborted")); };
      tx.onerror = () => { db.close(); rej(err || tx.error || new Error("IndexedDB failed")); };
    });
  };
  return {
    get: (k) => runTx("readonly", (s) => s.get(k)), set: (k, v) => runTx("readwrite", (s) => s.put(v, k)),
    del: (k) => runTx("readwrite", (s) => s.delete(k)), clear: () => runTx("readwrite", (s) => s.clear()),
    loadAllMedia: () => runTx("readonly", (s, _tx, setRes) => {
      const out = new Map(); setRes(out);
      const curReq = s.openCursor();
      curReq.onsuccess = () => {
        const cur = curReq.result; if (!cur) return;
        const k = String(cur.key || "");
        if (k === "media_map" && cur.value && typeof cur.value === "object") { for (const [mk, mv] of Object.entries(cur.value)) if (!out.has(mk)) out.set(mk, mv); }
        else if (k.startsWith("media:")) out.set(k.slice(6), cur.value);
        cur.continue();
      };
    }),
    commitBundleAtomic: ({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false,
      guard = null }) =>
      runTx("readwrite", (s, tx, setRes, setErr) => {
        setRes(true);
        const putAll = () => {
          try { assertGuard(guard); } catch (e) { setErr(e); tx.abort(); return; }
          s.put(bundle, "db_bundle"); if (mediaId && mediaDataUrl) s.put(mediaDataUrl, `media:${mediaId}`);
        };
        if (clearAll) { s.clear(); putAll(); return; }
        const g = s.get("db_bundle");
        g.onsuccess = () => {
          const curVer = Number(g.result?.bundle_ver || 0);
          if (expectedBundleVer !== null && curVer !== expectedBundleVer) {
            setErr(Object.assign(new Error(`Storage bundle version conflict (${curVer} != ${expectedBundleVer})`), { code: "ERR_STORAGE_CONFLICT" }));
            tx.abort(); return;
          }
          putAll();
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

function createUiCompiler(st) {
  const fmtCompileErr = (r) => pgCoreCall("engine_compile_err", { raw: r.bytes.length ? TD.decode(r.bytes) : "", rc: r.rc }).error;
  const schemaHashOf = (srcBytes) => { const h = st.cWasm.callBytes("ambc_schema_hash", srcBytes, { initCap: 256, hasErrSentinel: true }); return h.ok ? TD.decode(h.bytes) : ""; };
  function setUiBase(src, ambc, schemaHash = "") {
    if (typeof src === "string" && src.length > 0 && ambc instanceof Uint8Array && ambc.length > 0) {
      st.lastUiBytes = TE.encode(src); st.lastAmbc = ambc.slice(); st.lastSchemaHash = String(schemaHash || "");
    } else { st.lastUiBytes = null; st.lastAmbc = null; st.lastSchemaHash = ""; }
  }
  function compileUi(src) {
    const t0 = st.nowFn(), srcBytes = TE.encode(src);
    if (st.cWasm.hasExport("ambc_inc_diff")) {
      const hasBase = Boolean(st.lastUiBytes && st.lastAmbc?.length > 0), prev = hasBase ? st.lastUiBytes : new Uint8Array(0);
      const req = new Uint8Array(4 + prev.length + srcBytes.length);
      new DataView(req.buffer).setUint32(0, prev.length, true);
      if (prev.length > 0) req.set(prev, 4); req.set(srcBytes, 4 + prev.length);
      const inc = st.cWasm.callBytes("ambc_inc_diff", req, { initCap: 98304, hasErrSentinel: true }), ms = st.nowFn() - t0;
      if (!inc.ok) return { ok: false, error: fmtCompileErr(inc), ms };
      if (inc.bytes.length >= 12) {
        const dv = new DataView(inc.bytes.buffer, inc.bytes.byteOffset, inc.bytes.byteLength);
        const mode = dv.getUint8(0), recompiledFns = dv.getUint16(1, true), amdpLen = dv.getUint32(4, true), ambcLen = dv.getUint32(8, true);
        if (12 + amdpLen + ambcLen === inc.bytes.length) {
          const amdp = inc.bytes.slice(12, 12 + amdpLen), modeName = ["noop", "fast", "full", "schema"][mode] || "full";
          if (mode === 0 && hasBase) { st.lastUiBytes = srcBytes; return { ok: true, ambc: st.lastAmbc.slice(), amdp, mode, modeName, recompiledFns: 0, schemaHash: st.lastSchemaHash, ms }; }
          const ambc = inc.bytes.slice(12 + amdpLen, 12 + amdpLen + ambcLen);
          if (ambc.length > 0) { const sh = schemaHashOf(srcBytes); st.lastUiBytes = srcBytes; st.lastAmbc = ambc.slice(); st.lastSchemaHash = sh; return { ok: true, ambc, amdp, mode, modeName, recompiledFns, schemaHash: sh, ms }; }
        }
      }
    }
    const comp = st.cWasm.callBytes("ambc_compile", srcBytes, { initCap: 65536, hasErrSentinel: true }), ms = st.nowFn() - t0;
    if (!comp.ok) return { ok: false, error: fmtCompileErr(comp), ms };
    const sh = schemaHashOf(srcBytes); st.lastUiBytes = srcBytes; st.lastAmbc = comp.bytes.slice(); st.lastSchemaHash = sh;
    return { ok: true, ambc: comp.bytes, amdp: new Uint8Array(0), mode: 2, modeName: "full", recompiledFns: 0, schemaHash: sh, ms };
  }
  function checkBackend(src) {
    const t0 = st.nowFn(), r = st.bWasm.callBytes("backend_check", TE.encode(src), { initCap: 4096 }), ms = st.nowFn() - t0;
    return r.ok ? { ...JSON.parse(TD.decode(r.bytes)), ms } : { ok: false, error: `backend_check rc=${r.rc}`, ms };
  }
  function setBackendSrc(src) {
    if (st.framedReadOnly) return { ok: false, error: "Framed read-only preview: editing backend.aln is disabled.", ms: 0 };
    if (st.osGate?.checkDbWrite) { const g = st.osGate.checkDbWrite("set_backend_src"); if (g && g.ok === false) return { ok: false, error: g.error || "ERR_CAP_DENIED", ms: 0 }; }
    const chk = checkBackend(src);
    if (chk.ok) { st.backendSrc = src; st.backendRev++; st.invalidateConfirmTokens(); }
    return chk;
  }
  return { setUiBase, compileUi, checkBackend, setBackendSrc };
}

function createRequestExecutor(st, io) {
  function runRequestDirectUnlocked({
    method = "GET", path = "/api/feed", query = "", contentType = "application/json",
    body = "", bodyBytes = null, useAuth = true, silent = false, callerDomain = "workbench",
    _internalToken = null, skipReload = false, skipOsGate = false, _commitGuard = null,
  } = {}) {
    const ownedBytes = bodyBytes == null ? null : (ArrayBuffer.isView(bodyBytes)
      ? new Uint8Array(bodyBytes.buffer, bodyBytes.byteOffset, bodyBytes.byteLength).slice() : new Uint8Array(bodyBytes).slice());
    const t0 = st.nowFn(), ckptLen = base64DecodedLen(st.ckptB64), g = st.osGate;
    const isInternal = _internalToken === INTERNAL_SESSION_TOKEN && method === "POST" && path === "/api/auth/session";
    const aqlPayload = (method === "POST" && path === "/api/aql") ? (ownedBytes ? TD.decode(ownedBytes) : body) : "";
    const call = (op, p) => { // a throwing core call fails closed (never an unclassified request)
      try { return pgCoreCall(op, p); } catch (e) { return { ok: false, error: String(e?.message || e) }; }
    };
    let wBoot = null, wDom = "workbench", wGen = null; // write-gate boot/domain/gen (commit re-binds to live auth)
    const liveAuth = () => wBoot === null || (typeof g.getBootId === "function" // missing hooks fail closed
      && Number(g.getBootId()) === wBoot && typeof g.probeDbWrite === "function" && g.probeDbWrite(wDom) === true
      && (wGen === null || Number(g.getDomainGen(wDom)) === wGen));
    const steps = { // Pure-Alien callerDomain check, precheck, persisted reload, and AlienOS DB gate
      reload: async () => { if (await io.reloadChanged()) st.invalidateConfirmTokens(); },
      gate: (write, label, dom) => {
        if (write) { wBoot = Number(g.getBootId?.() ?? 0); wDom = dom; }
        if (write) wGen = typeof g.getDomainGen === "function" ? Number(g.getDomainGen(dom)) : null;
        return write ? g.checkDbWrite?.(label, dom) : g.checkDbRead?.(label, dom);
      },
    };
    const finish = async (pre) => { // same JS turn as the gate: a synchronous gate never yields before dispatch
      if (!pre?.ok || pre.blocked) {
        const entry = pre?.entry || mkBlockedEntry(method, path, query, "request_classification_failed", pre?.error || "Request classification failed (fail-closed).", st.lastTxId, st.walBytes.length, ckptLen, st.nowFn() - t0);
        if (!silent) st.onNetwork?.(entry); return entry;
      }
      const nowMs = Date.now(), nowUnix = Math.floor(nowMs / 1000);
      while (st.reqTsHead < st.reqTimestamps.length && nowMs - st.reqTimestamps[st.reqTsHead] > 60000) st.reqTsHead++;
      if (st.reqTsHead > 64 && st.reqTsHead * 2 >= st.reqTimestamps.length) { st.reqTimestamps.splice(0, st.reqTsHead); st.reqTsHead = 0; }
      if (!silent) st.reqTimestamps.push(nowMs);
      const env = {
        manifest_b64: st.manifestB64, ckpt_b64: st.ckptB64, wal_b64: bytesToBase64(st.walBytes), backend_src: st.backendSrc,
        method, path, query, content_type: contentType, body: ownedBytes ? "" : body, body_b64: ownedBytes ? bytesToBase64(ownedBytes) : "",
        now_unix: nowUnix, window_reqs: silent ? 0 : (st.reqTimestamps.length - st.reqTsHead),
        authorization: useAuth && st.authSession?.jwt ? `Bearer ${st.authSession.jwt}` : "",
        csrf_header: useAuth && st.authSession?.csrf ? st.authSession.csrf : "", csrf_cookie: useAuth && st.authSession?.csrf ? st.authSession.csrf : "",
      };
      const r = st.bWasm.callBytes("backend_handle", TE.encode(JSON.stringify(env)), { initCap: 65536 }), ms = st.nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const parsed = JSON.parse(TD.decode(r.bytes)), hasWal = Boolean(parsed.wal_append_b64);
      let post;
      try {
        post = pgCoreCall("engine_postcheck", {
          method, path, query, status: parsed.status | 0, route: parsed.route || "", contentType: parsed.content_type || "", body: parsed.body || "",
          txId: Number(parsed.tx_id || st.lastTxId), lsn: Number(parsed.lsn || 0), sseEvent: parsed.sse_event || "", hasWal, requiresWrite: pre.requiresWrite,
          isInternal, framedReadOnly: st.framedReadOnly, nowUnix, nextEventId: st.nextEventId, walBytes: st.walBytes.length, ckptBytes: ckptLen, ms, emitDelta: Boolean(st.onWarehouseDelta),
        });
      } catch (e) { post = { ok: false, error: String(e?.message || e) }; }
      if (!post?.ok || post.blocked) {
        const entry = post?.entry ? { ...post.entry, stats: null } : mkBlockedEntry(method, path, query, "postcheck_failed", post?.error || "Response postcheck failed (fail-closed).", st.lastTxId, st.walBytes.length, ckptLen, ms);
        if (!silent) st.onNetwork?.(entry); return entry;
      }
      if (hasWal) {
        let cand = { manifestB64: st.manifestB64, ckptB64: st.ckptB64, walBytes: concatBytes(st.walBytes, base64ToBytes(parsed.wal_append_b64)), txId: parsed.tx_id ? Number(parsed.tx_id) : st.lastTxId, dbIncarnation: st.dbIncarnation, bundleVer: st.bundleVer + 1 };
        if (!st.framedReadOnly && cand.walBytes.length >= WAL_COMPACT_THRESHOLD) {
          const cr = st.bWasm.callBytes("backend_compact", TE.encode(JSON.stringify({ manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes) })), { initCap: 65536 });
          if (cr.ok) { const cp = JSON.parse(TD.decode(cr.bytes)); if (cp.ok) cand = { ...cand, manifestB64: cp.manifest_b64, ckptB64: cp.ckpt_b64, walBytes: base64ToBytes(cp.wal_b64) }; }
        }
        const mediaId = parsed.media_id || null, mediaDataUrl = mediaId && parsed.media_b64 ? `data:image/jpeg;base64,${parsed.media_b64}` : null;
        const guard = _commitGuard ? () => _commitGuard() && liveAuth() : liveAuth;
        const commitOpts = { expectedBundleVer: st.bundleVer, mediaId, mediaDataUrl, guard };
        await io.commitStagedBundle(cand, commitOpts);
        st.manifestB64 = cand.manifestB64; st.ckptB64 = cand.ckptB64; st.walBytes = cand.walBytes; st.lastTxId = cand.txId; st.bundleVer = cand.bundleVer;
        if (mediaId && mediaDataUrl) st.mediaCache.set(mediaId, mediaDataUrl);
        if (st.onWarehouseDelta && !st.framedReadOnly) { st.nextEventId = post.nextEventId; for (const ev of post.events || []) st.onWarehouseDelta(ev.table, ev.row); }
        st.bc?.postMessage({ type: "WAL_SYNC", sse: parsed.sse_event, tx_id: parsed.tx_id });
      } else if (parsed.tx_id) st.lastTxId = Number(parsed.tx_id);
      const entry = { ...post.entry, walBytes: st.walBytes.length, ckptBytes: base64DecodedLen(st.ckptB64), stats: parsed.stats };
      if (!silent) st.onNetwork?.(entry); return entry;
    };
    const live = () => ({ ms: st.nowFn() - t0, lastTxId: st.lastTxId, walBytes: st.walBytes.length,
      ckptBytes: ckptLen });
    const args = { method, path, query, payload: aqlPayload, internal: isInternal, dom: callerDomain,
      framed: st.framedReadOnly, gate: Boolean(!skipOsGate && g), reload: !skipReload };
    return (async () => pgRunScriptThen("host_script", "engine_req", args, steps, live, call, finish))();
  }
  return { runRequestDirectUnlocked };
}

function createConfirmHandlers(st, io, runReq) {
  function createPendingConfirmToken({ action, normalizedArgs, llmGenId, actingExplorer = "@explorer", aiGen = 1, uiGen = 1, osBootId = null }) {
    const nonce = `${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    const rec = { nonce, action, normalizedArgs: structuredClone(normalizedArgs), actingExplorer, dbTx: st.lastTxId, dbIncarnation: st.dbIncarnation, backendRev: st.backendRev, llmGenId: Number(llmGenId || 0), aiGen: Number(aiGen || 1), uiGen: Number(uiGen || 1), osBootId: osBootId !== null ? Number(osBootId) : Number(st.osGate?.getBootId?.() ?? 1), state: "PENDING", cancelled: false, used: false };
    st.pendingConfirmTokens.set(nonce, rec); return rec;
  }
  /** Run the Pure-Alien pg_app_script "confirm_exec" flow (header, lock + reload, verify, AlienOS one-shot auth). */
  function runConfirm(mode, nonce, rawOpts = {}) {
    const rec = st.pendingConfirmTokens.get(nonce) ?? null, gate = st.osGate;
    const opts = Object.fromEntries(Object.entries(rawOpts || {}) // non-finite overrides never decay to JSON null
      .map(([k, v]) => [k, NUMERIC_OVERRIDES.has(k) && typeof v === "number" && !Number.isFinite(v) ? String(v) : v]));
    let response = null, release = null, claimed = false;
    const guard = () => !rec.cancelled && rec.state === "EXECUTING" && st.backendRev === rec.backendRev
      && st.dbIncarnation === rec.dbIncarnation && (!gate?.getBootId || Number(gate.getBootId()) === rec.osBootId)
      && (typeof gate?.getDomainGen !== "function" || Number(gate.getDomainGen("alienai")) === rec.aiGen)
      && (typeof gate?.probeDbWrite !== "function" || gate.probeDbWrite() === true); // live o_db write authority
    const steps = {
      state: (s) => { if (s === "EXECUTING") claimed = true; rec.state = s; },
      consume: () => { rec.used = true; rec.state = "CONSUMED"; },
      auth: (m) => {
        if (typeof gate?.[m] !== "function") return { skip: true };
        const c = gate[m].call(gate, rec);
        const postBoot = gate.getBootId ? Number(gate.getBootId()) : rec.osBootId;
        return { capOk: Boolean(c?.ok), capErr: String(c?.error || ""),
          postBoot: Number.isFinite(postBoot) ? postBoot : String(postBoot) };
      },
      lock: () => new Promise((acq, rej) => {
        io.withDbLock(() => new Promise((rel) => { release = rel; acq(); })).catch(rej);
      }),
      reload: async () => { if (await io.reloadChanged()) rec.cancelled = true; },
      like: async () => {
        const path = `/api/posts/${rec.normalizedArgs.post_id}/like`;
        const req = { method: "POST", path, skipReload: true, skipOsGate: true, _commitGuard: guard };
        try { response = await runReq(req); }
        catch (e) { return { err: String(e?.message || e) }; }
        return { status: response?.status ?? 0, body: response?.body || "" };
      },
    };
    const gateBoot = () => { // fail closed: a non-numeric gate boot never matches the record
      const b = gate?.getBootId ? Number(gate.getBootId()) : null;
      return b === null || Number.isFinite(b) ? b : String(b);
    };
    const live = () => ({ rec, framed: st.framedReadOnly, dbTx: st.lastTxId, dbInc: st.dbIncarnation,
      backendRev: st.backendRev, gateBoot: gateBoot() });
    const args = { mode, opts };
    if (mode !== "like") {
      const r = pgRunScriptSync("app_script", "confirm_exec", args, steps, live, pgCoreCall);
      return r.ok ? { ok: true, record: rec } : r;
    }
    const stale = () => { if (claimed && rec?.state === "EXECUTING") rec.state = "STALE"; }; // only our own claim
    return pgRunScript("app_script", "confirm_exec", args, steps, live, pgCoreCall).finally(() => release?.())
      .then((r) => {
        if (r.ok) return { ok: true, response };
        stale();
        return r.resp ? { ok: false, error: r.error, response } : r;
      }, (e) => { stale(); throw e; });
  }
  const consumeConfirmToken = (nonce, opts) => runConfirm("consume", nonce, opts);
  const executeConfirmedLike = (nonce, opts) => runConfirm("like", nonce, opts);
  const executeConfirmedDraft = (nonce, opts) => runConfirm("draft", nonce, opts);
  const cancelConfirmToken = (nonce) => {
    const rec = st.pendingConfirmTokens.get(nonce); if (!rec) return false;
    rec.cancelled = true; if (rec.state === "PENDING") rec.state = "CANCELLED"; st.pendingConfirmTokens.delete(nonce); return true;
  };
  return { createPendingConfirmToken, consumeConfirmToken, executeConfirmedLike, executeConfirmedDraft, cancelConfirmToken };
}

export async function createPlaygroundEngine({
  compilerWasmBytes, backendWasmBytes, storage = null, framedReadOnly = false,
  onNetwork = null, onCdc = null, onWarehouseDelta = null, osGate = null, nowFn = () => performance.now(),
} = {}) {
  const [compMod, backMod] = await Promise.all([compileWasmModule(compilerWasmBytes), compileWasmModule(backendWasmBytes)]);
  const st = {
    cWasm: createStatelessWasmCaller({ module: compMod, label: "compiler" }), bWasm: createStatelessWasmCaller({ module: backMod, label: "backend" }),
    store: framedReadOnly ? createMemoryStorage() : (storage || createIdbStorage()), framedReadOnly: Boolean(framedReadOnly),
    onNetwork, onCdc, onWarehouseDelta, osGate, nowFn, manifestB64: "", ckptB64: "", walBytes: new Uint8Array(0), backendSrc: "", backendRev: 1,
    authSession: null, lastTxId: 0, dbIncarnation: 1, bundleVer: 0, nextEventId: 900000, lastUiBytes: null, lastAmbc: null, lastSchemaHash: "",
    dbChain: Promise.resolve(), bc: null, mediaCache: new Map(), reqTimestamps: [], reqTsHead: 0, pendingConfirmTokens: new Map(),
    invalidateConfirmTokens() { for (const r of st.pendingConfirmTokens.values()) { r.cancelled = true; if (r.state === "PENDING") r.state = "CANCELLED"; } st.pendingConfirmTokens.clear(); },
  };
  const withDbLock = (fn) => {
    const run = () => (!st.framedReadOnly && typeof navigator !== "undefined" && navigator.locks?.request ? navigator.locks.request("alienpic_db_lock_v2", () => fn()) : fn());
    const next = st.dbChain.then(run, run); st.dbChain = next.catch(() => {}); return next;
  };
  async function commitStagedBundle(cand, { expectedBundleVer = st.bundleVer, mediaId = null, mediaDataUrl = null,
    clearAll = false, guard = null } = {}) {
    if (st.framedReadOnly) return assertGuard(guard);
    const bundle = { manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes), tx_id: cand.txId, db_incarnation: cand.dbIncarnation, bundle_ver: cand.bundleVer };
    if (typeof st.store.commitBundleAtomic === "function") {
      return st.store.commitBundleAtomic({ bundle, expectedBundleVer, mediaId, mediaDataUrl, clearAll, guard });
    }
    assertGuard(guard); if (clearAll) await st.store.clear();
    await st.store.set("db_bundle", bundle);
    if (mediaId && mediaDataUrl) {
      await st.store.set("media_map", { ...Object.fromEntries(st.mediaCache), [mediaId]: mediaDataUrl });
    }
  }
  async function loadPersistedDb() {
    if (st.framedReadOnly) return false;
    const bundle = await st.store.get("db_bundle"); if (!bundle?.manifest_b64 || !bundle?.ckpt_b64) return false;
    st.manifestB64 = bundle.manifest_b64; st.ckptB64 = bundle.ckpt_b64; st.walBytes = base64ToBytes(bundle.wal_b64 || "");
    if (typeof bundle.tx_id === "number") st.lastTxId = Number(bundle.tx_id);
    if (typeof bundle.db_incarnation === "number" && bundle.db_incarnation >= 1) st.dbIncarnation = Number(bundle.db_incarnation);
    if (typeof bundle.bundle_ver === "number" && bundle.bundle_ver >= 0) st.bundleVer = Number(bundle.bundle_ver);
    if (typeof st.store.loadAllMedia === "function") { st.mediaCache.clear(); for (const [k, v] of (await st.store.loadAllMedia()).entries()) st.mediaCache.set(k, v); }
    else { const sm = await st.store.get("media_map"); if (sm && typeof sm === "object") for (const [k, v] of Object.entries(sm)) st.mediaCache.set(k, v); }
    return true;
  }
  /** Reload the persisted bundle; true when another tab moved the DB (tx id or incarnation changed). */
  const reloadChanged = async () => {
    const tx = st.lastTxId, inc = st.dbIncarnation; await loadPersistedDb();
    return st.lastTxId !== tx || st.dbIncarnation !== inc;
  };
  if (!st.framedReadOnly && typeof BroadcastChannel !== "undefined") {
    st.bc = new BroadcastChannel("alienpic-wasm-cdc");
    st.bc.onmessage = (ev) => {
      if (ev.data?.type === "WAL_SYNC") withDbLock(async () => {
        if ((await reloadChanged()) || ev.data?.reason === "reset") st.invalidateConfirmTokens();
        st.onCdc?.(ev.data);
      });
    };
  }
  async function seed({ clearAll = false, bumpIncarnation = false } = {}) {
    const r = st.bWasm.callBytes("backend_seed", null, { initCap: 65536 }); if (!r.ok) throw new Error("backend_seed failed");
    const parsed = JSON.parse(TD.decode(r.bytes)); if (!parsed.ok) throw new Error(parsed.error || "seed failed");
    const cand = { manifestB64: parsed.manifest_b64, ckptB64: parsed.ckpt_b64, walBytes: base64ToBytes(parsed.wal_b64), txId: Number(parsed.stats?.tx_id || 0), dbIncarnation: bumpIncarnation ? st.dbIncarnation + 1 : st.dbIncarnation, bundleVer: clearAll ? 1 : st.bundleVer + 1 };
    await commitStagedBundle(cand, { expectedBundleVer: clearAll ? null : st.bundleVer, clearAll });
    st.manifestB64 = cand.manifestB64; st.ckptB64 = cand.ckptB64; st.walBytes = cand.walBytes; st.lastTxId = cand.txId; st.dbIncarnation = cand.dbIncarnation; st.bundleVer = cand.bundleVer;
    return parsed.stats;
  }
  const io = { withDbLock, commitStagedBundle, reloadChanged }, ui = createUiCompiler(st);
  const { runRequestDirectUnlocked } = createRequestExecutor(st, io), conf = createConfirmHandlers(st, io, runRequestDirectUnlocked);
  const ensureSession = async () => { const r = await withDbLock(() => runRequestDirectUnlocked({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN })); if (r.status === 200) try { st.authSession = JSON.parse(r.body); } catch {} return st.authSession; };
  const request = (opts = {}) => {
    const { _internalToken: _1, skipReload: _2, skipOsGate: _3, _commitGuard: _4, ...safe } = opts;
    return withDbLock(() => runRequestDirectUnlocked(safe));
  };
  return {
    async init(initialBackendSrc = "") { await withDbLock(async () => { st.backendSrc = initialBackendSrc; if (!(await loadPersistedDb())) await seed(); }); await ensureSession(); },
    async resetDb() {
      if (st.framedReadOnly) throw new Error("Framed read-only preview: open in a new tab to reset AlienDB.");
      if (st.osGate?.checkDbWrite) { const g = await st.osGate.checkDbWrite("reset_db"); if (g && g.ok === false) throw new Error(g.error || "ERR_CAP_DENIED"); }
      const stats = await withDbLock(async () => { st.invalidateConfirmTokens(); st.reqTimestamps.length = 0; st.reqTsHead = 0; const s = await seed({ clearAll: true, bumpIncarnation: true }); st.mediaCache.clear(); st.bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: s.tx_id }); return s; });
      await ensureSession(); return stats;
    },
    crashAndRespawnBackend({ onBeginCrash = null, onBeginRecovery = null, onReloadBackendSrc = null, onFinishRespawn = null } = {}) {
      return withDbLock(async () => {
        await onBeginCrash?.(); st.invalidateConfirmTokens(); st.authSession = null; st.manifestB64 = ""; st.ckptB64 = ""; st.walBytes = new Uint8Array(0); st.mediaCache.clear(); st.reqTimestamps.length = 0; st.reqTsHead = 0;
        let ok = false;
        try {
          await onBeginRecovery?.(); st.bWasm.recycle();
          const reloadedSrc = onReloadBackendSrc ? await onReloadBackendSrc() : null;
          if (typeof reloadedSrc === "string" && reloadedSrc.length > 0 && ui.checkBackend(reloadedSrc).ok) st.backendSrc = reloadedSrc;
          if (st.framedReadOnly || !(await loadPersistedDb())) await seed();
          const sr = await runRequestDirectUnlocked({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN, skipReload: true });
          if (sr.status === 200) try { st.authSession = JSON.parse(sr.body); } catch {}
          ok = true;
        } finally { await onFinishRespawn?.(ok); }
        return { ok, txId: st.lastTxId, dbIncarnation: st.dbIncarnation, uploadedPhotos: st.mediaCache.size };
      });
    },
    ...ui, ...conf, ensureSession, request,
    getBackendSrc: () => st.backendSrc, getBackendRev: () => st.backendRev, getDbIncarnation: () => st.dbIncarnation,
    async getFeedCandidates({ world = "All", sort = "", callerDomain = "workbench" } = {}) {
      const query = pgCoreCall("engine_feed_query", { world: String(world || "All"), sort: String(sort || "") }).query;
      const r = await request({ method: "GET", path: "/api/feed", query, silent: true, callerDomain });
      return r.status === 200 ? { ok: true, ...JSON.parse(r.body), txId: r.txId } : { ok: false, status: r.status, posts: [] };
    },
    async saveMedia(id, dataUrl) {
      if (st.framedReadOnly) return;
      if (st.osGate?.checkDbWrite) { const g = await st.osGate.checkDbWrite("save_media"); if (g && g.ok === false) throw new Error(g.error || "ERR_CAP_DENIED"); }
      await withDbLock(async () => {
        if (typeof st.store.commitBundleAtomic === "function") await st.store.set(`media:${id}`, dataUrl);
        else await st.store.set("media_map", { ...Object.fromEntries(st.mediaCache), [id]: dataUrl });
        st.mediaCache.set(id, dataUrl);
      });
    },
    getMediaUrl: (id) => st.mediaCache.get(id) || null,
    isReadOnlyAql: (aqlText) => Boolean(pgCoreCall("is_readonly_aql", { aql: String(aqlText || "") }).value),
    invalidateConfirmTokens: st.invalidateConfirmTokens, isFramedReadOnly: () => st.framedReadOnly, getCurrentTxId: () => st.lastTxId,
    getStorageStats: () => ({ manifestBytes: base64DecodedLen(st.manifestB64), ckptBytes: base64DecodedLen(st.ckptB64), walBytes: st.walBytes.length, uploadedPhotos: st.mediaCache.size, txId: st.lastTxId, dbIncarnation: st.dbIncarnation, bundleVer: st.bundleVer }),
    close() { st.bc?.close(); },
  };
}

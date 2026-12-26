// examples/alienpic/playground/web/playground_engine.mjs
// Thin browser/Node Wasm persistence & lock coordinator over Pure-Alien pg_engine_core.aln (request checks) and
// alienpic_backend.wasm (handling, WAL append + compaction), whose images pg_image.aln admits.

import { bytesToBase64, compileWasmModule, createStatelessWasmCaller, openKv, plain } from "./playground_wasm_rt.mjs";
import { frame2, pgCheck, pgCoreCall, pgRunScript, pgRunScriptSync, pgRunScriptThen, wellFormed } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const NUMERIC_OVERRIDES = new Set(["postId", "llmGenId", "liveLlmGenId", "liveAiGen", "liveUiGen", "liveBootId"]);
/** Durable commit guard: evaluated inside the storage write (transaction) immediately before persisting. */
const assertGuard = (guard) => {
  if (guard && !guard()) {
    throw Object.assign(new Error("Confirmation invalidated at durable commit"), { code: "ERR_CONFIRM_STALE" });
  }
};
const EMPTY_IMAGE = { manifest_b64: "", ckpt_b64: "", wal_b64: "" };
const INTERNAL_SESSION_TOKEN = Symbol("internal_session");

/** Decoded byte length of canonical base64 s. */
const b64Len = (s) => ((s.length * 3) >> 2) - (s.endsWith("==") ? 2 : s.endsWith("=") ? 1 : 0);

/** The database after the image x a Wasm reply offers, with its end tip, or null. Pure Alien (pg_image) judges x by its own
 *  bytes: a write adds one transaction to the WAL of db and may compact it; only a seed replaces the whole image.
 *  delta describes the request behind a write, for its Warehouse delta events. */
function nextImage({ db, tip }, x, { seed = false, delta } = {}) {
  const { manifest_b64: mf, ckpt_b64: ck, wal_b64: wal } = plain(x) ? x : {}, old = seed ? "" : db.wal_b64;
  const k = seed ? 0 : Math.max(48, old.length - 4), full = seed || mf !== undefined || ck !== undefined;
  if (typeof wal !== "string" || !wal.startsWith(old.slice(0, k)) || (full && typeof ck !== "string")) return null;
  const r = pgCheck({ kind: seed ? "seed" : "write", mf0: db.manifest_b64, old: old.slice(k), wal: wal.slice(k), full, mf,
    delta, lsn: tip.lsn, tx: tip.tx }, ck);
  if (!Number.isSafeInteger(r?.tx)) return null;
  const next = { ...db, ...(full && { manifest_b64: mf, ckpt_b64: ck }), wal_b64: full ? wal.slice(0, 48) : wal, tx_id: r.tx };
  return { ...r, db: next, tip: { mf: next.manifest_b64, wal: next.wal_b64, lsn: r.lsn, tx: r.tx } };
}
/** Reply p is complete for a database at transaction tx: an entry, plus the uploaded media ("" for none) of its
 *  image or an explicit null image (optional on an error). A transaction that changed no row has no image but counts itself. */
function isReply(p, tx) {
  const { entry: e, image, media_id: mid, media_b64: photo } = plain(p) ? p : {};
  if (!plain(e) || !Number.isInteger(e.status)) return false;
  if (!image) return e.status >= 400 || (image === null && (e.txId === tx || e.txId === tx + 1));
  return e.txId === tx && (photo === "" || (typeof photo === "string" && typeof mid === "string" && mid !== ""));
}

/** AlienDB bundle + media storage over IndexedDB (in-memory when mem); version check + commit guard run inside the
 *  write transaction, immediately before the puts. */
export function createKvStorage(mem) {
  const tx = openKv("alienpic_wasm_playground_v1", "kv", mem);
  return {
    get: (k) => tx("readonly", (s, ret) => s.get(k, (v) => ret(v ?? null))),
    set: (k, v) => tx("readwrite", (s) => s.put(k, v)),
    loadAllMedia: () => tx("readonly", (s, ret) => {
      const out = new Map();
      ret(out);
      s.each((k, v) => { // media:<id> rows win over the legacy media_map
        if (String(k).startsWith("media:")) out.set(k.slice(6), v);
        else if (k === "media_map") for (const [id, url] of Object.entries(v || {})) if (!out.has(id)) out.set(id, url);
      });
    }),
    commitBundleAtomic: ({ bundle, expectedBundleVer = null, mediaId = null, mediaDataUrl = null, clearAll = false,
      guard = null }) => tx("readwrite", (s, ret) => s.get("db_bundle", (cur) => {
      const ver = Number(cur?.bundle_ver || 0);
      if (!clearAll && expectedBundleVer !== null && ver !== expectedBundleVer) {
        const msg = `Storage bundle version conflict (${ver} != ${expectedBundleVer})`;
        throw Object.assign(new Error(msg), { code: "ERR_STORAGE_CONFLICT" });
      }
      assertGuard(guard);
      if (clearAll) s.clear();
      s.put("db_bundle", bundle);
      if (mediaId && mediaDataUrl) s.put(`media:${mediaId}`, mediaDataUrl);
      ret(true);
    })),
  };
}

/** Validate + normalize an AlienAI Mini-GPT JSON tool call (Pure-Alien pg_engine_core). */
export function validateAgentToolCall(rawTool, opts = {}) {
  const payload = { rawTool: rawTool ?? null, framedReadOnly: Boolean(opts?.framedReadOnly) };
  if (opts && Object.prototype.hasOwnProperty.call(opts, "status")) {
    const st = opts.status;
    payload.status = typeof st === "string" ? st : null;
  }
  return pgCoreCall("validate_tool", payload);
}

function createUiCompiler(st) {
  const adopt = (srcBytes, ambc, hash) =>
    Object.assign(st, { lastUiBytes: srcBytes, lastAmbc: ambc?.slice() ?? null, lastSchemaHash: String(hash || "") });
  function setUiBase(src, ambc, schemaHash = "") {
    if (typeof src === "string" && src.length > 0 && ambc instanceof Uint8Array && ambc.length > 0) adopt(TE.encode(src), ambc, schemaHash);
    else adopt(null, null, "");
  }
  /** Compile against the adopted base (incremental, no-op, or full: decided in Alien); success adopts the result. */
  function compileUi(src) {
    const t0 = st.nowFn(), next = TE.encode(src), prev = st.lastAmbc ? st.lastUiBytes : [];
    const r = st.cWasm.callBytes("ambc_inc_diff", frame2(prev, next), { initCap: 98304, hasErrSentinel: true }), ms = st.nowFn() - t0;
    if (!r.ok) return { ok: false, error: TD.decode(r.bytes) || `compile error (rc=${r.rc})`, ms };
    const b = r.bytes, c = pgCheck({ kind: "compile", base: Boolean(st.lastAmbc) }, b); // mode, delta and bytecode headers
    if (!c) return { ok: false, error: "malformed compiler reply", ms };
    if (c.mode === 0) st.lastUiBytes = next; // no-op: the adopted image stays
    else adopt(next, b.subarray(c.at, c.end), c.hash);
    return { ok: true, ambc: st.lastAmbc.slice(), amdp: b.slice(12, c.at), mode: c.mode, recompiledFns: c.fns, schemaHash: st.lastSchemaHash, ms };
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
    const t0 = st.nowFn(), g = st.osGate;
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
        return refuse(pre, "request_classification_failed", "Request classification failed (fail-closed).");
      }
      const nowMs = Date.now();
      while (st.reqTsHead < st.reqTimestamps.length && nowMs - st.reqTimestamps[st.reqTsHead] > 60000) st.reqTsHead++;
      if (st.reqTsHead > 64 && st.reqTsHead * 2 >= st.reqTimestamps.length) { st.reqTimestamps.splice(0, st.reqTsHead); st.reqTsHead = 0; }
      if (!silent) st.reqTimestamps.push(nowMs);
      const auth = (useAuth && st.authSession) || {}, csrf = auth.csrf || "";
      const mayWrite = pre.requiresWrite === true || isInternal, env = {
        ...st.db, backend_src: st.backendSrc, method, path, query, content_type: contentType, body: ownedBytes ? "" : body,
        body_b64: ownedBytes ? bytesToBase64(ownedBytes) : "", now_unix: Math.floor(nowMs / 1000),
        window_reqs: silent ? 0 : (st.reqTimestamps.length - st.reqTsHead),
        authorization: auth.jwt ? `Bearer ${auth.jwt}` : "", csrf_header: csrf, csrf_cookie: csrf,
      };
      const req = TE.encode(JSON.stringify(env)), initCap = Math.min(1 << 24, 65536 + req.length); // fits any reply in one run
      const r = st.bWasm.callBytes("backend_handle", req, { initCap }), ms = st.nowFn() - t0;
      if (!r.ok) throw new Error(`backend_handle failed rc=${r.rc}`);
      const p = JSON.parse(TD.decode(r.bytes)), { image, media_id: mediaId } = p ?? {};
      if (image && (!mayWrite || st.framedReadOnly)) {
        return refuse({ error: "Unexpected WAL mutation output rejected for read-only request." },
          `${st.framedReadOnly ? "framed_" : ""}readonly_mutation_blocked`, "", ms);
      }
      const delta = st.onWarehouseDelta && { method, path, status: p?.entry?.status, body: p?.entry?.body, now: env.now_unix, eid: st.nextEventId };
      const next = image ? nextImage(st, image, { delta }) : null; // checked before any write
      if (!isReply(p, (next?.db ?? st.db).tx_id) || (image && !next)) {
        return refuse(null, "postcheck_failed", "Response postcheck failed (fail-closed).", ms);
      }
      const entry = { ...base(), ...p.entry };
      if (next) { // WAL appended (and compacted) in Alien
        const guard = _commitGuard ? () => _commitGuard() && liveAuth() : liveAuth;
        const mediaDataUrl = p.media_b64 ? `data:image/jpeg;base64,${p.media_b64}` : null;
        await io.commitImage({ ...next.db, bundle_ver: next.db.bundle_ver + 1 }, next.tip, { mediaId, mediaDataUrl, guard });
        if (mediaDataUrl) st.mediaCache.set(mediaId, mediaDataUrl);
        if (delta) { st.nextEventId = next.nextEventId; for (const ev of next.events) st.onWarehouseDelta(ev.table, ev.row); }
        st.bc?.postMessage({ type: "WAL_SYNC", sse: entry.sseEvent, tx_id: entry.txId });
      }
      return report({ ...entry, ...sizes(), ms, stats: p.stats });
    };
    const sizes = () => ({ walBytes: b64Len(st.db.wal_b64), ckptBytes: b64Len(st.db.ckpt_b64) });
    const report = (entry) => { if (!silent) st.onNetwork?.(entry); return entry; };
    const base = () => ({ method, path: wellFormed(query ? `${path}?${query}` : path), route: "", txId: st.db.tx_id, lsn: 0, sseEvent: "" });
    /** Report the 403 entry of a refused request / reply check r (a core failure without one fails closed on route). */
    const refuse = (r, route, dflt, ms = st.nowFn() - t0) => report({ ...base(), route, contentType: "application/json",
      body: JSON.stringify({ ok: false, error: r?.error || dflt }), ...sizes(), ms, ...r?.entry, status: 403, stats: null });
    const live = () => ({ ms: st.nowFn() - t0, lastTxId: st.db.tx_id, ...sizes() });
    const args = { method, path, query, payload: aqlPayload, internal: isInternal, dom: callerDomain,
      framed: st.framedReadOnly, gate: Boolean(!skipOsGate && g), reload: !skipReload };
    return (async () => pgRunScriptThen("host_script", "engine_req", args, steps, live, call, finish))();
  }
  return { runRequestDirectUnlocked };
}

function createConfirmHandlers(st, io, runReq) {
  function createPendingConfirmToken({ action, normalizedArgs, llmGenId, actingExplorer = "@explorer", aiGen = 1, uiGen = 1, osBootId = null }) {
    const nonce = `${Date.now().toString(36)}_${Math.random().toString(36).slice(2, 10)}`;
    const rec = { nonce, action, normalizedArgs: structuredClone(normalizedArgs), actingExplorer, dbTx: st.db.tx_id, dbIncarnation: st.db.db_incarnation, backendRev: st.backendRev, llmGenId: Number(llmGenId || 0), aiGen: Number(aiGen || 1), uiGen: Number(uiGen || 1), osBootId: osBootId !== null ? Number(osBootId) : Number(st.osGate?.getBootId?.() ?? 1), state: "PENDING", cancelled: false, used: false };
    st.pendingConfirmTokens.set(nonce, rec); return rec;
  }
  /** Run the Pure-Alien "confirm_exec" flow (header, lock + reload, verify, AlienOS one-shot auth). */
  function runConfirm(mode, nonce, rawOpts = {}) {
    const rec = st.pendingConfirmTokens.get(nonce) ?? null, gate = st.osGate;
    const opts = Object.fromEntries(Object.entries(rawOpts || {}) // non-finite overrides never decay to JSON null
      .map(([k, v]) => [k, NUMERIC_OVERRIDES.has(k) && typeof v === "number" && !Number.isFinite(v) ? String(v) : v]));
    let response = null, release = null, claimed = false;
    const guard = () => !rec.cancelled && rec.state === "EXECUTING" && st.backendRev === rec.backendRev
      && st.db.db_incarnation === rec.dbIncarnation && (!gate?.getBootId || Number(gate.getBootId()) === rec.osBootId)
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
    const live = () => ({ rec, framed: st.framedReadOnly, dbTx: st.db.tx_id, dbInc: st.db.db_incarnation,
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
    store: (!framedReadOnly && storage) || createKvStorage(framedReadOnly), framedReadOnly: Boolean(framedReadOnly),
    onNetwork, onCdc, onWarehouseDelta, osGate, nowFn, backendSrc: "", backendRev: 1,
    db: { ...EMPTY_IMAGE, tx_id: 0, db_incarnation: 1, bundle_ver: 0 }, tip: {}, authSession: null, nextEventId: 900000, lastUiBytes: null, lastAmbc: null, lastSchemaHash: "",
    dbChain: Promise.resolve(), bc: null, mediaCache: new Map(), reqTimestamps: [], reqTsHead: 0, pendingConfirmTokens: new Map(),
    invalidateConfirmTokens() { for (const r of st.pendingConfirmTokens.values()) { r.cancelled = true; if (r.state === "PENDING") r.state = "CANCELLED"; } st.pendingConfirmTokens.clear(); },
  };
  const withDbLock = (fn) => {
    const run = () => (!st.framedReadOnly && typeof navigator !== "undefined" && navigator.locks?.request ? navigator.locks.request("alienpic_db_lock_v2", () => fn()) : fn());
    const next = st.dbChain.then(run, run); st.dbChain = next.catch(() => {}); return next;
  };
  /** Persist the next database image (unless framed) under the commit guard, then adopt it with its end tip. */
  async function commitImage(bundle, tip, { mediaId, mediaDataUrl, clearAll = false, guard = null } = {}) {
    if (st.framedReadOnly) assertGuard(guard);
    else await st.store.commitBundleAtomic({ bundle, expectedBundleVer: clearAll ? null : st.db.bundle_ver, mediaId, mediaDataUrl, clearAll, guard });
    Object.assign(st, { db: bundle, tip });
  }
  async function loadPersistedDb() {
    const b = st.framedReadOnly ? null : await st.store.get("db_bundle");
    if (!b?.manifest_b64 || !b.ckpt_b64) return false;
    const num = (k, min) => (typeof b[k] === "number" && b[k] >= min ? b[k] : st.db[k]);
    const mf = b.manifest_b64, wal = b.wal_b64 || "";
    if (st.tip.lsn === undefined || st.tip.mf !== mf || st.tip.wal !== wal) {
      st.tip = { mf, wal, ...pgCheck({ kind: "stored", mf0: mf, wal }) }; // header included: a damaged one takes no write
    }
    // the saved tx_id only stands in for an unreadable image
    st.db = { manifest_b64: mf, ckpt_b64: b.ckpt_b64, wal_b64: wal, tx_id: st.tip.tx ?? num("tx_id", -Infinity),
      db_incarnation: num("db_incarnation", 1), bundle_ver: num("bundle_ver", 0) };
    st.mediaCache = new Map(await st.store.loadAllMedia());
    return true;
  }
  /** Reload the persisted bundle; true when another tab moved the DB (tx id or incarnation changed). */
  const reloadChanged = async () => {
    const { tx_id, db_incarnation } = st.db; await loadPersistedDb();
    return st.db.tx_id !== tx_id || st.db.db_incarnation !== db_incarnation;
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
  async function seed(clearAll = false) { // clearAll: a reset (new incarnation, storage wiped)
    const s = st.bWasm.callJson("backend_seed", null, { initCap: 65536 }), { db_incarnation: inc, bundle_ver: ver } = st.db;
    const next = s?.ok === true ? nextImage(st, s.image, { seed: true }) : null;
    if (!next || s.stats?.tx_id !== next.db.tx_id) throw new Error(s?.error || "seed failed"); // before anything is cleared
    await commitImage({ ...next.db, db_incarnation: clearAll ? inc + 1 : inc, bundle_ver: clearAll ? 1 : ver + 1 }, next.tip, { clearAll });
    return s.stats;
  }
  const io = { withDbLock, commitImage, reloadChanged }, ui = createUiCompiler(st);
  const { runRequestDirectUnlocked } = createRequestExecutor(st, io), conf = createConfirmHandlers(st, io, runRequestDirectUnlocked);
  const openSession = async (opts = {}) => { // under the DB lock
    const r = await runRequestDirectUnlocked({ method: "POST", path: "/api/auth/session", silent: true, _internalToken: INTERNAL_SESSION_TOKEN, ...opts });
    if (r.status === 200) try { st.authSession = JSON.parse(r.body); } catch {}
    return st.authSession;
  };
  const ensureSession = () => withDbLock(openSession);
  /** Drop pending confirmations, cached media, and the rate-limit window (reset / crash). */
  const resetVolatile = () => { st.invalidateConfirmTokens(); st.mediaCache.clear(); st.reqTimestamps.length = 0; st.reqTsHead = 0; };
  const request = (opts = {}) => {
    const { _internalToken: _1, skipReload: _2, skipOsGate: _3, _commitGuard: _4, ...safe } = opts;
    return withDbLock(() => runRequestDirectUnlocked(safe));
  };
  return {
    async init(initialBackendSrc = "") { await withDbLock(async () => { st.backendSrc = initialBackendSrc; if (!(await loadPersistedDb())) await seed(); }); await ensureSession(); },
    async resetDb() {
      if (st.framedReadOnly) throw new Error("Framed read-only preview: open in a new tab to reset AlienDB.");
      const g = await st.osGate?.checkDbWrite?.("reset_db");
      if (g?.ok === false) throw new Error(g.error || "ERR_CAP_DENIED");
      const stats = await withDbLock(async () => {
        st.invalidateConfirmTokens();
        const s = await seed(true);
        resetVolatile(); st.bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: s.tx_id });
        return s;
      });
      await ensureSession(); return stats;
    },
    crashAndRespawnBackend({ onReloadBackendSrc = null } = {}) {
      return withDbLock(async () => {
        resetVolatile(); st.authSession = null; st.db = { ...st.db, ...EMPTY_IMAGE };
        st.bWasm.recycle();
        const src = await onReloadBackendSrc?.();
        if (typeof src === "string" && src.length > 0 && ui.checkBackend(src).ok) st.backendSrc = src;
        if (st.framedReadOnly || !(await loadPersistedDb())) await seed();
        await openSession({ skipReload: true });
        return { ok: true, txId: st.db.tx_id, dbIncarnation: st.db.db_incarnation, uploadedPhotos: st.mediaCache.size };
      });
    },
    ...ui, ...conf, request,
    async getFeedCandidates({ world = "All", sort = "", callerDomain = "workbench" } = {}) {
      const query = pgCoreCall("engine_feed_query", { world: String(world || "All"), sort: String(sort || "") }).query;
      const r = await request({ method: "GET", path: "/api/feed", query, silent: true, callerDomain });
      return r.status === 200 ? { ok: true, ...JSON.parse(r.body), txId: r.txId } : { ok: false, status: r.status, posts: [] };
    },
    getMediaUrl: (id) => st.mediaCache.get(id) || null,
    isReadOnlyAql: (aqlText) => Boolean(pgCoreCall("is_readonly_aql", { aql: String(aqlText || "") }).value),
    invalidateConfirmTokens: st.invalidateConfirmTokens, isFramedReadOnly: () => st.framedReadOnly, getCurrentTxId: () => st.db.tx_id,
    getStorageStats: () => ({ ckptBytes: b64Len(st.db.ckpt_b64), walBytes: b64Len(st.db.wal_b64), uploadedPhotos: st.mediaCache.size, txId: st.db.tx_id, dbIncarnation: st.db.db_incarnation }),
    close() { st.bc?.close(); },
  };
}

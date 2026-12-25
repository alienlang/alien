// examples/alienpic/playground/web/playground_engine.mjs
// Thin browser/Node Wasm persistence & lock coordinator over Pure-Alien pg_engine_core.aln.

import { base64ToBytes, bytesToBase64, compileWasmModule, createStatelessWasmCaller, openKv } from "./playground_wasm_rt.mjs";
import { pgCoreCall, pgRunScript, pgRunScriptSync, pgRunScriptThen } from "./playground_core_bridge.mjs";

const TE = new TextEncoder(), TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const NUMERIC_OVERRIDES = new Set(["postId", "llmGenId", "liveLlmGenId", "liveAiGen", "liveUiGen", "liveBootId"]);
/** Durable commit guard: evaluated inside the storage write (transaction) immediately before persisting. */
const assertGuard = (guard) => {
  if (guard && !guard()) {
    throw Object.assign(new Error("Confirmation invalidated at durable commit"), { code: "ERR_CONFIRM_STALE" });
  }
};
const WAL_COMPACT_THRESHOLD = 32768;
const INTERNAL_SESSION_TOKEN = Symbol("internal_session");

function base64DecodedLen(b64) {
  if (!b64 || typeof b64 !== "string") return 0;
  const n = b64.length, pad = b64.endsWith("==") ? 2 : (b64.endsWith("=") ? 1 : 0);
  return Math.max(0, Math.floor((n * 3) / 4) - pad);
}

function concatBytes(...parts) { // always a fresh copy
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  parts.reduce((off, p) => { out.set(p, off); return off + p.length; }, 0);
  return out;
}

function mkBlockedEntry(method, path, query, route, errMsg, txId, walLen, ckptLen, ms) {
  return {
    method, path: query ? `${path}?${query}` : path, status: 403, route, contentType: "application/json",
    body: JSON.stringify({ ok: false, error: errMsg }), txId, lsn: 0, walBytes: walLen, ckptBytes: ckptLen, sseEvent: "", stats: null, ms,
  };
}

/** AlienDB bundle + media storage over IndexedDB (in-memory when mem); version check + commit guard run inside the
 *  write transaction, immediately before the puts. */
function createKvStorage(mem) {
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
  const fmtCompileErr = (r) => pgCoreCall("engine_compile_err", { raw: r.bytes.length ? TD.decode(r.bytes) : "", rc: r.rc }).error;
  const schemaHashOf = (srcBytes) => { const h = st.cWasm.callBytes("ambc_schema_hash", srcBytes, { initCap: 256, hasErrSentinel: true }); return h.ok ? TD.decode(h.bytes) : ""; };
  const adopt = (srcBytes, ambc, hash) =>
    Object.assign(st, { lastUiBytes: srcBytes, lastAmbc: ambc?.slice() ?? null, lastSchemaHash: String(hash || "") });
  function setUiBase(src, ambc, schemaHash = "") {
    if (typeof src === "string" && src.length > 0 && ambc instanceof Uint8Array && ambc.length > 0) adopt(TE.encode(src), ambc, schemaHash);
    else adopt(null, null, "");
  }
  /** Incremental (AMBC + AMDP delta) compile against the adopted base, else a full compile; success adopts the result. */
  function compileUi(src) {
    const t0 = st.nowFn(), srcBytes = TE.encode(src);
    const compiled = (ambc, ms, delta = {}) => {
      const schemaHash = schemaHashOf(srcBytes);
      adopt(srcBytes, ambc, schemaHash);
      return { ok: true, ambc, amdp: new Uint8Array(0), mode: 2, modeName: "full", recompiledFns: 0, schemaHash, ms, ...delta };
    };
    if (st.cWasm.hasExport("ambc_inc_diff")) {
      const hasBase = Boolean(st.lastUiBytes && st.lastAmbc?.length > 0), prev = hasBase ? st.lastUiBytes : [];
      const req = concatBytes(new Uint8Array(4), prev, srcBytes); // [prev_len:u32_le] + prev + src
      new DataView(req.buffer).setUint32(0, prev.length, true);
      const inc = st.cWasm.callBytes("ambc_inc_diff", req, { initCap: 98304, hasErrSentinel: true }), ms = st.nowFn() - t0;
      if (!inc.ok) return { ok: false, error: fmtCompileErr(inc), ms };
      const b = inc.bytes, dv = new DataView(b.buffer, b.byteOffset, b.byteLength), hdr = b.length >= 12;
      const amdpEnd = hdr ? 12 + dv.getUint32(4, true) : 0; // [mode:u8][fns:u16][0][amdp_len:u32][ambc_len:u32]
      if (hdr && amdpEnd + dv.getUint32(8, true) === b.length) {
        const mode = b[0], modeName = ["noop", "fast", "full", "schema"][mode] || "full", amdp = b.slice(12, amdpEnd);
        if (mode === 0 && hasBase) {
          st.lastUiBytes = srcBytes;
          return { ok: true, ambc: st.lastAmbc.slice(), amdp, mode, modeName, recompiledFns: 0, schemaHash: st.lastSchemaHash, ms };
        }
        if (amdpEnd < b.length) return compiled(b.slice(amdpEnd), ms, { amdp, mode, modeName, recompiledFns: dv.getUint16(1, true) });
      }
    }
    const comp = st.cWasm.callBytes("ambc_compile", srcBytes, { initCap: 65536, hasErrSentinel: true }), ms = st.nowFn() - t0;
    return comp.ok ? compiled(comp.bytes, ms) : { ok: false, error: fmtCompileErr(comp), ms };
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
        return refuse(pre, "request_classification_failed", "Request classification failed (fail-closed).");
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
      const post = call("engine_postcheck", {
        method, path, query, status: parsed.status | 0, route: parsed.route || "", contentType: parsed.content_type || "", body: parsed.body || "",
        txId: Number(parsed.tx_id || st.lastTxId), lsn: Number(parsed.lsn || 0), sseEvent: parsed.sse_event || "", hasWal, requiresWrite: pre.requiresWrite,
        isInternal, framedReadOnly: st.framedReadOnly, nowUnix, nextEventId: st.nextEventId, walBytes: st.walBytes.length, ckptBytes: ckptLen, ms, emitDelta: Boolean(st.onWarehouseDelta),
      });
      if (!post?.ok || post.blocked) return refuse(post, "postcheck_failed", "Response postcheck failed (fail-closed).", ms);
      if (hasWal) {
        let cand = { manifestB64: st.manifestB64, ckptB64: st.ckptB64, walBytes: concatBytes(st.walBytes, base64ToBytes(parsed.wal_append_b64)), txId: parsed.tx_id ? Number(parsed.tx_id) : st.lastTxId, dbIncarnation: st.dbIncarnation, bundleVer: st.bundleVer + 1 };
        if (!st.framedReadOnly && cand.walBytes.length >= WAL_COMPACT_THRESHOLD) {
          const cr = st.bWasm.callBytes("backend_compact", TE.encode(JSON.stringify({ manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes) })), { initCap: 65536 });
          if (cr.ok) { const cp = JSON.parse(TD.decode(cr.bytes)); if (cp.ok) cand = { ...cand, manifestB64: cp.manifest_b64, ckptB64: cp.ckpt_b64, walBytes: base64ToBytes(cp.wal_b64) }; }
        }
        const mediaId = parsed.media_id || null, mediaDataUrl = mediaId && parsed.media_b64 ? `data:image/jpeg;base64,${parsed.media_b64}` : null;
        const guard = _commitGuard ? () => _commitGuard() && liveAuth() : liveAuth;
        await io.commitStagedBundle(cand, { mediaId, mediaDataUrl, guard });
        if (mediaId && mediaDataUrl) st.mediaCache.set(mediaId, mediaDataUrl);
        if (st.onWarehouseDelta && !st.framedReadOnly) { st.nextEventId = post.nextEventId; for (const ev of post.events || []) st.onWarehouseDelta(ev.table, ev.row); }
        st.bc?.postMessage({ type: "WAL_SYNC", sse: parsed.sse_event, tx_id: parsed.tx_id });
      } else if (parsed.tx_id) st.lastTxId = Number(parsed.tx_id);
      return report({ ...post.entry, walBytes: st.walBytes.length, ckptBytes: base64DecodedLen(st.ckptB64), stats: parsed.stats });
    };
    const report = (entry) => { if (!silent) st.onNetwork?.(entry); return entry; };
    /** Report the 403 entry of a refused pre / post check r (a core failure without one fails closed on route). */
    const refuse = (r, route, dflt, ms = st.nowFn() - t0) => report(r?.entry ? { ...r.entry, stats: null }
      : mkBlockedEntry(method, path, query, route, r?.error || dflt, st.lastTxId, st.walBytes.length, ckptLen, ms));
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
  /** Run the Pure-Alien "confirm_exec" flow (header, lock + reload, verify, AlienOS one-shot auth). */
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
    store: (!framedReadOnly && storage) || createKvStorage(framedReadOnly), framedReadOnly: Boolean(framedReadOnly),
    onNetwork, onCdc, onWarehouseDelta, osGate, nowFn, manifestB64: "", ckptB64: "", walBytes: new Uint8Array(0), backendSrc: "", backendRev: 1,
    authSession: null, lastTxId: 0, dbIncarnation: 1, bundleVer: 0, nextEventId: 900000, lastUiBytes: null, lastAmbc: null, lastSchemaHash: "",
    dbChain: Promise.resolve(), bc: null, mediaCache: new Map(), reqTimestamps: [], reqTsHead: 0, pendingConfirmTokens: new Map(),
    invalidateConfirmTokens() { for (const r of st.pendingConfirmTokens.values()) { r.cancelled = true; if (r.state === "PENDING") r.state = "CANCELLED"; } st.pendingConfirmTokens.clear(); },
  };
  const withDbLock = (fn) => {
    const run = () => (!st.framedReadOnly && typeof navigator !== "undefined" && navigator.locks?.request ? navigator.locks.request("alienpic_db_lock_v2", () => fn()) : fn());
    const next = st.dbChain.then(run, run); st.dbChain = next.catch(() => {}); return next;
  };
  /** Persist cand (unless framed) under the commit guard, then adopt it as the live database image. */
  async function commitStagedBundle(cand, { mediaId = null, mediaDataUrl = null, clearAll = false, guard = null } = {}) {
    const bundle = { manifest_b64: cand.manifestB64, ckpt_b64: cand.ckptB64, wal_b64: bytesToBase64(cand.walBytes), tx_id: cand.txId, db_incarnation: cand.dbIncarnation, bundle_ver: cand.bundleVer };
    if (!st.framedReadOnly && typeof st.store.commitBundleAtomic === "function") {
      const expectedBundleVer = clearAll ? null : st.bundleVer;
      await st.store.commitBundleAtomic({ bundle, expectedBundleVer, mediaId, mediaDataUrl, clearAll, guard });
    } else {
      assertGuard(guard);
      if (!st.framedReadOnly) {
        if (clearAll) await st.store.clear();
        await st.store.set("db_bundle", bundle);
        if (mediaId && mediaDataUrl) await st.store.set("media_map", { ...Object.fromEntries(st.mediaCache), [mediaId]: mediaDataUrl });
      }
    }
    const { txId: lastTxId, ...image } = cand;
    Object.assign(st, image, { lastTxId });
  }
  async function loadPersistedDb() {
    if (st.framedReadOnly) return false;
    const bundle = await st.store.get("db_bundle"); if (!bundle?.manifest_b64 || !bundle?.ckpt_b64) return false;
    st.manifestB64 = bundle.manifest_b64; st.ckptB64 = bundle.ckpt_b64; st.walBytes = base64ToBytes(bundle.wal_b64 || "");
    for (const [key, field, min] of [["lastTxId", "tx_id", -Infinity], ["dbIncarnation", "db_incarnation", 1], ["bundleVer", "bundle_ver", 0]]) {
      if (typeof bundle[field] === "number" && bundle[field] >= min) st[key] = bundle[field];
    }
    if (typeof st.store.loadAllMedia === "function") st.mediaCache = new Map(await st.store.loadAllMedia());
    else for (const [k, v] of Object.entries((await st.store.get("media_map")) || {})) st.mediaCache.set(k, v);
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
    await commitStagedBundle(cand, { clearAll });
    return parsed.stats;
  }
  const io = { withDbLock, commitStagedBundle, reloadChanged }, ui = createUiCompiler(st);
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
        const s = await seed({ clearAll: true, bumpIncarnation: true });
        resetVolatile(); st.bc?.postMessage({ type: "WAL_SYNC", reason: "reset", tx_id: s.tx_id });
        return s;
      });
      await ensureSession(); return stats;
    },
    crashAndRespawnBackend({ onReloadBackendSrc = null } = {}) {
      return withDbLock(async () => {
        resetVolatile(); st.authSession = null; st.manifestB64 = ""; st.ckptB64 = ""; st.walBytes = new Uint8Array(0);
        st.bWasm.recycle();
        const src = await onReloadBackendSrc?.();
        if (typeof src === "string" && src.length > 0 && ui.checkBackend(src).ok) st.backendSrc = src;
        if (st.framedReadOnly || !(await loadPersistedDb())) await seed();
        await openSession({ skipReload: true });
        return { ok: true, txId: st.lastTxId, dbIncarnation: st.dbIncarnation, uploadedPhotos: st.mediaCache.size };
      });
    },
    ...ui, ...conf, ensureSession, request,
    getBackendSrc: () => st.backendSrc, getBackendRev: () => st.backendRev, getDbIncarnation: () => st.dbIncarnation,
    async getFeedCandidates({ world = "All", sort = "", callerDomain = "workbench" } = {}) {
      const query = pgCoreCall("engine_feed_query", { world: String(world || "All"), sort: String(sort || "") }).query;
      const r = await request({ method: "GET", path: "/api/feed", query, silent: true, callerDomain });
      return r.status === 200 ? { ok: true, ...JSON.parse(r.body), txId: r.txId } : { ok: false, status: r.status, posts: [] };
    },
    getMediaUrl: (id) => st.mediaCache.get(id) || null,
    isReadOnlyAql: (aqlText) => Boolean(pgCoreCall("is_readonly_aql", { aql: String(aqlText || "") }).value),
    invalidateConfirmTokens: st.invalidateConfirmTokens, isFramedReadOnly: () => st.framedReadOnly, getCurrentTxId: () => st.lastTxId,
    getStorageStats: () => ({ manifestBytes: base64DecodedLen(st.manifestB64), ckptBytes: base64DecodedLen(st.ckptB64), walBytes: st.walBytes.length, uploadedPhotos: st.mediaCache.size, txId: st.lastTxId, dbIncarnation: st.dbIncarnation, bundleVer: st.bundleVer }),
    close() { st.bc?.close(); },
  };
}

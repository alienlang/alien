// examples/alien_os/web_net_bridge.mjs -- Browser JS Fetch + BYOB host bridge for T3-Wasm.
// Trusted host bridge connecting AlienOS T3-Wasm KernelPort to browser Fetch API (zero guest DOM/fetch access).

const LIVE_BYOB_VIEW_MAX = 65536, LIVE_PACKED_HEAD_MAX_BYTES = 65536, LIVE_PACKED_HEAD_MAX_FIELDS = 128;
const LOCKED_FETCH_INIT = Object.freeze({
  credentials: "omit", redirect: "error", mode: "cors", cache: "no-store", referrerPolicy: "no-referrer", keepalive: false,
});

export const BRIDGE_ACTIVE = 1, BRIDGE_ABORTING = 2, BRIDGE_RETIRED = 3;

const defaultNav = () => (typeof navigator !== "undefined" ? navigator : null);
const errInd = (code) => ({ ok: false, result: "NetErrIndeterminate", code });
const fail = (code, reason) => (reason === undefined ? { ok: false, code } : { ok: false, code, reason });
const viewToSlice = (v) => v.buffer.slice(v.byteOffset, v.byteOffset + v.byteLength);
const isActive = (rec, sig) => rec.state === BRIDGE_ACTIVE && !sig.aborted;
const isSafeNonNegInt = (v) => typeof v === "number" && Number.isSafeInteger(v) && v >= 0;
const cancelQuiet = async (s) => { if (s && typeof s.cancel === "function") { try { await s.cancel(); } catch (_) {} } };

function hdrEntries(headers) {
  if (headers === null || headers === undefined) return [];
  if (typeof headers === "string") return null;
  let raw;
  try {
    raw = Array.isArray(headers) ? headers
      : typeof headers.entries === "function" ? Array.from(headers.entries())
      : typeof headers[Symbol.iterator] === "function" ? Array.from(headers)
      : typeof headers === "object" ? Object.entries(headers) : null;
  } catch (_) { return null; }
  if (!raw) return null;
  const out = [];
  for (const item of raw) {
    if (!item || typeof item !== "object" || typeof item[Symbol.iterator] !== "function") return null;
    const pair = Array.isArray(item) ? item : Array.from(item);
    if (pair.length !== 2) return null;
    out.push(pair);
  }
  return out;
}

const normalizeOrigin = (s) => {
  const raw = String(s || "");
  if (!raw) return "";
  try { return new URL(raw).origin; } catch (_) { return raw; }
};

export function checkByobSupport() {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try { new ReadableStream({ type: "bytes", pull(c) { c.close(); } }).getReader({ mode: "byob" }).releaseLock(); return true; }
  catch (_) { return false; }
}

export function buildCspConnectSrc(grants, mockMode = false) {
  if (mockMode) return "'none'";
  const out = [];
  for (const g of grants) {
    if (g.hostPattern === "*") return "https:";
    out.push(`https://${g.hostPattern}${g.port && g.port !== 443 ? `:${g.port}` : ""}`);
  }
  return out.length > 0 ? out.join(" ") : "'none'";
}

export function isServiceWorkerClean(nav) {
  if (!nav || typeof nav !== "object") return false;
  if (!("serviceWorker" in nav)) return true;
  return nav.serviceWorker !== null && typeof nav.serviceWorker === "object" && nav.serviceWorker.controller === null;
}

export function buildBrowserEnv(canonicalUrl, nav = defaultNav()) {
  let urlRoundtripHref = "";
  try { urlRoundtripHref = new URL(canonicalUrl).href; } catch (_) {}
  return { byobSupported: checkByobSupport(), swControllerNull: isServiceWorkerClean(nav), urlRoundtripHref };
}

export function checkBrowserEnvSync(canonicalUrl, nav = defaultNav()) {
  if (!isServiceWorkerClean(nav)) return fail("ERR_STATE", "service_worker_controller_present");
  let href = "";
  try { href = new URL(canonicalUrl).href; } catch (_) { return fail("ERR_ARG", "invalid_url"); }
  return href === canonicalUrl ? { ok: true } : fail("ERR_STATE", "canonical_url_mismatch");
}

function normalizeStagedBody(body) {
  if (body instanceof ArrayBuffer) return { ok: true, buffer: body };
  if (ArrayBuffer.isView(body)) return { ok: true, buffer: viewToSlice(body) };
  if (body === null || body === undefined || body === "") return { ok: true, buffer: new ArrayBuffer(0) };
  return fail("ERR_ARG");
}

function buildLockedRequest(url, method, headers, body, hasBody, signal) {
  const init = { ...LOCKED_FETCH_INIT, method, headers, signal };
  if (hasBody) {
    const norm = normalizeStagedBody(body);
    if (!norm.ok) return norm;
    init.body = norm.buffer;
  }
  try { return { ok: true, request: new Request(url, init) }; } catch (_) { return fail("ERR_ARG"); }
}

function awaitWithAbort(promise, signal) {
  const wrapped = Promise.resolve(promise);
  if (signal.aborted) { wrapped.catch(() => {}); return Promise.resolve(); }
  let onAbort;
  const ap = new Promise((res) => { onAbort = () => { wrapped.catch(() => {}); res(); }; signal.addEventListener("abort", onAbort, { once: true }); });
  return Promise.race([wrapped, ap]).finally(() => signal.removeEventListener("abort", onAbort));
}

function yieldMacrotaskWithAbort(signal) {
  if (signal.aborted) return Promise.resolve();
  let tid;
  return new Promise((res) => {
    const onAbort = () => { clearTimeout(tid); res(); };
    signal.addEventListener("abort", onAbort, { once: true });
    tid = setTimeout(() => { signal.removeEventListener("abort", onAbort); res(); }, 0);
  });
}

export function createNetBridge(callbacks = {}, options = {}) {
  const byobEnabled = checkByobSupport(), bridges = new Map();
  const allowUnboundedTestCollector = Boolean(options?.allowUnboundedTestCollector === true);

  function settleBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state === BRIDGE_RETIRED) return;
    rec.state = BRIDGE_RETIRED; bridges.delete(bridgeId);
    callbacks.onSettle?.(bridgeId);
  }
  function abortBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state !== BRIDGE_ACTIVE) return;
    rec.state = BRIDGE_ABORTING; rec.abortRequested = true;
    try { rec.controller.abort(); } catch (_) {}
  }
  async function abortAndFail(bridgeId, stream, code, notifyErr = false) {
    abortBridge(bridgeId); await cancelQuiet(stream);
    if (notifyErr) callbacks.onError?.(bridgeId, code);
    return errInd(code);
  }

  async function waitByobPlan(id, rec, signal, waitCb) {
    let viewLen = callbacks.onByobPlan(id);
    while (viewLen === 0 && isActive(rec, signal)) {
      await (waitCb ? awaitWithAbort(waitCb(id), signal) : yieldMacrotaskWithAbort(signal));
      if (!isActive(rec, signal)) break;
      viewLen = callbacks.onByobPlan(id);
      if (viewLen === 0 && waitCb && isActive(rec, signal)) {
        await yieldMacrotaskWithAbort(signal);
        if (!isActive(rec, signal)) break;
        viewLen = callbacks.onByobPlan(id);
      }
    }
    return viewLen;
  }

  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    if (!cmd || typeof cmd.bridgeId !== "number" || !Number.isSafeInteger(cmd.bridgeId)) return errInd("ERR_ARG");
    if (bridges.has(cmd.bridgeId)) return errInd("ERR_EXIST");
    const controller = new AbortController(), id = cmd.bridgeId;
    const rec = { bridgeId: id, controller, state: BRIDGE_ACTIVE, abortRequested: false, delivered: 0, maxRespBytes };
    bridges.set(id, rec);
    const failEarly = (code) => { callbacks.onError?.(id, code); return errInd(code); };
    const pushChunk = (u8, done) => callbacks.onChunk(id, u8, done);
    let response = null, reader = null;
    try {
      if (!isSafeNonNegInt(maxRespBytes)) return failEarly("ERR_ARG");
      if (!byobEnabled) return failEarly("ERR_NOSYS");
      const envCheck = checkBrowserEnvSync(cmd.url, nav);
      if (!envCheck.ok) return failEarly(envCheck.code);
      const reqRes = buildLockedRequest(cmd.url, cmd.method, cmd.headers || [], cmd.body, cmd.hasBody, controller.signal);
      if (!reqRes.ok) return failEarly(reqRes.code);
      if (!isActive(rec, controller.signal) || (callbacks.isBridgeActive && !callbacks.isBridgeActive(id))) return errInd("cancelled");
      try { response = await fetchImpl(reqRes.request); } catch (_) {
        if (rec.state !== BRIDGE_ACTIVE) return errInd("cancelled");
        callbacks.onFetchRejected?.(id); return errInd("fetch_rejected");
      }
      if (rec.state !== BRIDGE_ACTIVE) { await cancelQuiet(response.body); return errInd("cancelled"); }
      const status = response.status;
      if (callbacks.onHeadBegin) {
        const br = callbacks.onHeadBegin(id, status);
        if (br && br.ok === false) return await abortAndFail(id, response.body, br.code || "fetch_rejected");
      }
      let packedBytes = 16, fieldCount = 0;
      const packedHeaders = [];
      for (const [name, value] of response.headers.entries()) {
        fieldCount += 1; packedBytes += 8 + name.length + value.length;
        if (fieldCount > LIVE_PACKED_HEAD_MAX_FIELDS || packedBytes > LIVE_PACKED_HEAD_MAX_BYTES) return await abortAndFail(id, response.body, "head_too_large", true);
        if (callbacks.onHeadField) {
          const fr = callbacks.onHeadField(id, name, value);
          if (fr && fr.ok === false) return await abortAndFail(id, response.body, fr.code || "head_too_large");
        }
        packedHeaders.push([name, value]);
      }
      const head = { status, headers: packedHeaders, contentLength: -1 };
      if (callbacks.onHeadCommit) {
        const cr = callbacks.onHeadCommit(id, -1);
        if (cr && cr.ok === false) return await abortAndFail(id, response.body, cr.code || "ERR_STATE");
      }
      callbacks.onHead?.(id, head);

      const hasByobPlan = typeof callbacks.onByobPlan === "function", hasOnChunk = typeof callbacks.onChunk === "function";
      if (cmd.method === "HEAD" || status === 204 || status === 304) return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      if (!allowUnboundedTestCollector && (!hasByobPlan || !hasOnChunk)) return await abortAndFail(id, response.body, "read_failed", true);
      if (!response.body) {
        if (hasOnChunk) { const cr = pushChunk(new Uint8Array(0), true); if (cr && cr.ok === false) { abortBridge(id); return errInd(cr.code || "read_failed"); } }
        return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      }
      try { reader = response.body.getReader({ mode: "byob" }); } catch (_) { return await abortAndFail(id, response.body, "read_failed", true); }
      const chunks = hasOnChunk ? null : [], waitCb = callbacks.onWaitBackpressure || callbacks.waitForCredit;
      const guestMaxRespBytes = typeof cmd.guestMaxRespBytes === "number" && cmd.guestMaxRespBytes >= 0 ? cmd.guestMaxRespBytes : maxRespBytes;
      while (rec.state === BRIDGE_ACTIVE) {
        const remaining = rec.maxRespBytes - rec.delivered, probe = remaining <= 0;
        const maxView = probe ? 1 : Math.min(LIVE_BYOB_VIEW_MAX, remaining);
        let viewLen = maxView;
        if (hasByobPlan) {
          viewLen = await waitByobPlan(id, rec, controller.signal, waitCb);
          if (viewLen < 0) { abortBridge(id); break; }
          if (!isActive(rec, controller.signal)) break;
          if (viewLen > maxView) viewLen = maxView;
        }
        const { value, done } = await reader.read(new Uint8Array(new ArrayBuffer(viewLen)));
        if (rec.state !== BRIDGE_ACTIVE) { await cancelQuiet(reader); return errInd("cancelled"); }
        if (probe) {
          if (!value || value.byteLength === 0) {
            if (hasOnChunk) {
              const cr = pushChunk(new Uint8Array(0), Boolean(done));
              if (cr && cr.ok === false) return done ? (abortBridge(id), errInd(cr.code || "read_failed")) : await abortAndFail(id, reader, cr.code || "read_failed");
            }
            if (done) return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
            await yieldMacrotaskWithAbort(controller.signal);
            continue;
          }
          let errCode = "response_too_large";
          if (hasOnChunk && rec.maxRespBytes >= guestMaxRespBytes) {
            const cr = pushChunk(new Uint8Array(value.buffer, value.byteOffset, value.byteLength), Boolean(done));
            if (cr && cr.ok === false && cr.code) errCode = cr.code;
          } else callbacks.onError?.(id, "response_too_large");
          return await abortAndFail(id, reader, errCode);
        }
        if (value && value.byteLength > 0) {
          if (value.byteLength > remaining || value.byteLength > viewLen) return await abortAndFail(id, reader, "response_too_large", true);
          const copy = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
          rec.delivered += copy.byteLength;
          if (hasOnChunk) {
            const cr = pushChunk(copy, Boolean(done));
            if (cr && cr.ok === false) return await abortAndFail(id, reader, cr.code || "read_failed");
          } else chunks.push(copy);
        } else if (hasOnChunk) {
          const cr = pushChunk(new Uint8Array(0), Boolean(done));
          if (cr && cr.ok === false) return await abortAndFail(id, reader, cr.code || "read_failed");
          if (!done) await yieldMacrotaskWithAbort(controller.signal);
        }
        if (done) return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
      }
      await cancelQuiet(reader);
      return errInd("cancelled");
    } catch (_) {
      abortBridge(id); await cancelQuiet(reader || response?.body);
      try { callbacks.onError?.(id, "read_failed"); } catch (_) {}
      return errInd("read_failed");
    } finally {
      if (reader) { try { reader.releaseLock(); } catch (_) {} }
      if (bridges.get(id) === rec) settleBridge(id);
    }
  }
  return { byobEnabled, bridges, buildBrowserEnv, executeFetchCmd, abortBridge, settleBridge };
}

export function createWasmNetHost(wasmExports, options = {}) {
  if (!wasmExports || !(wasmExports.memory instanceof WebAssembly.Memory)) throw new TypeError("createWasmNetHost requires compiled net_wasm.wasm exports with memory");
  if (typeof wasmExports.net_wasm_bridge_active !== "function") throw new TypeError("createWasmNetHost requires net_wasm_bridge_active export");
  const TE = new TextEncoder(), TD = new TextDecoder(), ex = wasmExports;
  const alloc = ex.alien_wasm_alloc, free = ex.alien_wasm_free, pendingCmds = new Map();
  let booted = false;

  const toByteSnapshot = (b) => b instanceof ArrayBuffer ? new Uint8Array(b.slice(0))
    : ArrayBuffer.isView(b) ? new Uint8Array(viewToSlice(b)) : (b === null || b === undefined) ? new Uint8Array(0) : TE.encode(String(b));

  function allocTracked(ptrs, bytes) {
    const u8 = toByteSnapshot(bytes);
    if (u8.byteLength === 0) return { ptr: 0, len: 0, bytes: u8 };
    const ptr = alloc(u8.byteLength);
    if (!ptr) throw new Error("alien_wasm_alloc failed");
    const rec = { ptr, len: u8.byteLength, bytes: u8 };
    ptrs.push(rec);
    new Uint8Array(ex.memory.buffer, ptr, u8.byteLength).set(u8);
    return rec;
  }
  function withPtrs(fn) {
    const ptrs = [];
    try { return fn(ptrs); } finally {
      for (let i = ptrs.length - 1; i >= 0; i--) if (ptrs[i]?.ptr && ptrs[i].len > 0) free(ptrs[i].ptr, ptrs[i].len);
    }
  }
  function callOutRaw(invokeFn, initCap = 4096) {
    let cap = Math.max(64, initCap), outPtr = alloc(cap);
    if (!outPtr) throw new Error("alien_wasm_alloc failed");
    try {
      let rc = Number(invokeFn(outPtr, BigInt(cap)));
      if (rc <= -1000) {
        const needed = -(rc + 1000);
        free(outPtr, cap); outPtr = 0; cap = 0; outPtr = alloc(needed);
        if (!outPtr) throw new Error("alien_wasm_alloc resize failed");
        cap = needed; rc = Number(invokeFn(outPtr, BigInt(cap)));
      }
      return { rc, bytes: rc > 0 ? new Uint8Array(ex.memory.buffer, outPtr, rc).slice() : new Uint8Array(0) };
    } finally { if (outPtr && cap > 0) free(outPtr, cap); }
  }
  function callOutJson(invokeFn, initCap = 4096) {
    const { rc, bytes } = callOutRaw(invokeFn, initCap);
    if (rc < 0) throw new Error(`net_wasm call failed rc=${rc}`);
    return JSON.parse(TD.decode(bytes));
  }
  const callBi = (fn, ...args) => callOutJson((p, c) => fn(...args.map(BigInt), p, c));

  const bridge = createNetBridge({
    isBridgeActive: (id) => Number(ex.net_wasm_bridge_active(BigInt(id))) === 1,
    onHeadBegin: (id, st) => callBi(ex.net_wasm_b9_head_begin, id, st),
    onHeadField: (id, name, val) => withPtrs((ptrs) => {
      const nb = allocTracked(ptrs, name), vb = allocTracked(ptrs, val);
      return callOutJson((p, c) => ex.net_wasm_b9_head_field(BigInt(id), nb.ptr, BigInt(nb.len), vb.ptr, BigInt(vb.len), p, c));
    }),
    onHeadCommit: (id, len) => callBi(ex.net_wasm_b9_head_commit, id, len),
    onByobPlan: (id) => { const v = Number(ex.net_wasm_b9_byob_plan(BigInt(id))); if (v === 0) options.onBackpressure?.(id); return v; },
    onChunk: (id, u8, done) => withPtrs((ptrs) => {
      const cb = allocTracked(ptrs, u8);
      return callOutJson((p, c) => ex.net_wasm_b9_byob_chunk(BigInt(id), cb.ptr, BigInt(cb.len), BigInt(done ? 1 : 0), 0n, p, c));
    }),
    onFetchRejected: (id) => callBi(ex.net_wasm_b9_fetch_rejected, id),
    onError: (id, code) => {
      if (code === "read_failed") callOutJson((p, c) => ex.net_wasm_b9_byob_chunk(BigInt(id), 0, 0n, 0n, 1n, p, c));
      else ex.net_wasm_abort(BigInt(id));
    },
    onSettle: (id) => { ex.net_wasm_settle(BigInt(id)); options.onSettle?.(id); },
    onWaitBackpressure: options.onWaitBackpressure,
  }, options);

  function boot(bootId = 1, nowMs = 1000, byobSupported = bridge.byobEnabled) {
    if (!booted && typeof ex.alien_lib_init === "function") {
      const initRc = Number(ex.alien_lib_init());
      if (initRc !== 0) throw new Error(`alien_lib_init failed rc=${initRc}`);
    }
    const rc = Number(ex.net_wasm_boot(BigInt(bootId), BigInt(nowMs), BigInt(byobSupported ? 1 : 0)));
    if (rc === 0) booted = true;
    return rc;
  }
  function b1Dispatch(domId, domGen, slotId, rawUrl, method = "GET", body = null, nav = defaultNav()) {
    const env = buildBrowserEnv(rawUrl, nav), hasBody = body !== null && body !== undefined, bodySnap = hasBody ? toByteSnapshot(body) : new Uint8Array(0);
    return withPtrs((ptrs) => {
      const ub = allocTracked(ptrs, rawUrl), mb = allocTracked(ptrs, method), bb = hasBody ? allocTracked(ptrs, bodySnap) : { ptr: 0, len: 0 }, rb = allocTracked(ptrs, env.urlRoundtripHref);
      const res = callOutJson((p, c) => ex.net_wasm_b1_dispatch(
        BigInt(domId), BigInt(domGen), BigInt(slotId), ub.ptr, BigInt(ub.len), mb.ptr, BigInt(mb.len),
        bb.ptr, BigInt(bb.len), BigInt(hasBody ? 1 : 0), BigInt(env.swControllerNull ? 1 : 0), rb.ptr, BigInt(rb.len), p, c,
      ));
      if (res.ok && res.bridgeId > 0) {
        pendingCmds.set(res.bridgeId, {
          bridgeId: res.bridgeId, url: res.url, method: res.method, hasBody: Boolean(res.hasBody), body: bodySnap,
          maxRespBytes: res.maxRespBytes, redirect: res.redirect, credentials: res.credentials, mode: res.mode,
          cache: res.cache, referrerPolicy: res.referrerPolicy, keepalive: Boolean(res.keepalive), consumed: false, aborted: false,
        });
        if (hasBody) res.body = bodySnap.slice();
      }
      return res;
    });
  }
  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    const pending = typeof cmd?.bridgeId === "number" ? pendingCmds.get(cmd.bridgeId) : null;
    if (!pending || pending.consumed || pending.aborted) return errInd("cancelled");
    pending.consumed = true; pendingCmds.delete(cmd.bridgeId);
    if (Number(ex.net_wasm_bridge_active(BigInt(pending.bridgeId))) !== 1) { ex.net_wasm_settle(BigInt(pending.bridgeId)); return errInd("cancelled"); }
    const effMax = typeof maxRespBytes === "number" && maxRespBytes >= 0 && maxRespBytes < pending.maxRespBytes ? maxRespBytes : pending.maxRespBytes;
    return bridge.executeFetchCmd({ ...pending, body: pending.hasBody ? pending.body.slice() : undefined, guestMaxRespBytes: pending.maxRespBytes }, effMax, fetchImpl, nav);
  }
  function recv(domId, domGen, handle, handleGen, maxBytes = 65536) {
    const { rc, bytes } = callOutRaw(
      (p, c) => ex.net_wasm_recv(BigInt(domId), BigInt(domGen), BigInt(handle), BigInt(handleGen), BigInt(maxBytes), p, c),
      Math.min(65536, Math.max(64, maxBytes)),
    );
    if (rc > 0) return { ok: true, eof: false, code: "", bytes };
    if (rc === 0) return { ok: true, eof: false, code: "pending", bytes };
    if (rc === -8) return { ok: true, eof: true, code: "eof", bytes };
    return { ok: false, eof: false, code: rc === -7 ? "ERR_RECV" : rc === -5 ? "ERR_NOT_BOOTED" : "ERR_ARG", bytes };
  }
  function abortPending(bid) {
    const p = pendingCmds.get(bid);
    if (!p) return false;
    p.aborted = true; pendingCmds.delete(bid); ex.net_wasm_settle(BigInt(bid));
    return true;
  }
  function close(domId, domGen, handle, handleGen) {
    const res = callBi(ex.net_wasm_close, domId, domGen, handle, handleGen);
    if (res.abortBridgeId > 0 && !abortPending(res.abortBridgeId)) bridge.abortBridge(res.abortBridgeId);
    return res;
  }
  function quarantine(reason = "host_quarantine") {
    return withPtrs((ptrs) => {
      let truncBytes;
      if (typeof reason === "string") { const buf = new Uint8Array(256); truncBytes = buf.subarray(0, TE.encodeInto(reason, buf).written); }
      else { const raw = toByteSnapshot(reason); truncBytes = raw.byteLength > 256 ? raw.subarray(0, 256) : raw; }
      const rb = allocTracked(ptrs, truncBytes), rc = Number(ex.net_wasm_quarantine(rb.ptr, BigInt(rb.len)));
      if (rc === 0) {
        for (const bid of Array.from(pendingCmds.keys())) abortPending(bid);
        for (const bid of Array.from(bridge.bridges.keys())) bridge.abortBridge(bid);
      }
      return rc;
    });
  }
  return {
    activeBridgeCount: () => bridge.bridges.size, boot, setNow: (ms) => Number(ex.net_wasm_set_now(BigInt(ms))),
    b1Dispatch, executeFetchCmd, recv, close, quarantine,
    poll: (d, dg, h, hg) => callBi(ex.net_wasm_poll, d, dg, h, hg),
    stats: (d, dg) => callBi(ex.net_wasm_stats, d, dg),
  };
}

const V2_SAFE_METHODS = new Set(["GET", "HEAD", "POST"]);
const V2_CT_ESSENCES = new Set(["application/x-www-form-urlencoded", "multipart/form-data", "text/plain"]);
const V2_REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);
const V2_UNSAFE_HDR_RE = /[^\x20-\x7e]|["():<>?@[\\\]\{\}]/, V2_CRLF_RE = /[\r\n\x00]/, V2_LANG_HDR_RE = /^[0-9A-Za-z *,\-.;=]*$/;
const V2_HDR_SINGLE_MAX = 128, V2_HDR_AGG_MAX = 1024, V2_MAX_RESP_BYTES_DEFAULT = 2 * 1024 * 1024;
const V2_RESTRICTED_HDRS = new Set([
  "origin", "cookie", "cookie2", "authorization", "proxy-authorization", "host",
  "connection", "keep-alive", "transfer-encoding", "te", "upgrade", "referer", "set-cookie", "set-cookie2",
]);

export function checkV2RestrictedHeaders(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) return fail("ERR_ARG", "method_not_allowed");
  const entries = hdrEntries(headers);
  if (!entries) return fail("ERR_ARG", "invalid_headers");
  for (const [rawName, rawVal] of entries) {
    const rn = String(rawName), rv = rawVal === undefined || rawVal === null ? "" : String(rawVal);
    if (V2_CRLF_RE.test(rn) || V2_CRLF_RE.test(rv)) return fail("ERR_ARG", "crlf_header");
    const name = rn.trim().toLowerCase();
    if (!name || V2_RESTRICTED_HDRS.has(name) || name.startsWith("proxy-") || name.startsWith("sec-")) return fail("ERR_RIGHTS", "restricted_header");
  }
  return { ok: true };
}

async function readV2BodyBounded(response, maxRespBytes, rec, controller) {
  if (!response || response.body === null || response.body === undefined) return { ok: true, bytes: new Uint8Array(0) };
  let reader, useByob = false;
  try { reader = response.body.getReader({ mode: "byob" }); useByob = true; }
  catch (_) { if (typeof response.body.getReader === "function") reader = response.body.getReader(); else return fail("read_failed"); }
  const chunks = [];
  let total = 0;
  try {
    while (true) {
      if (!isActive(rec, controller.signal)) { await cancelQuiet(reader); return fail("cancelled"); }
      const step = useByob ? await reader.read(new Uint8Array(new ArrayBuffer(Math.max(1, Math.min(65536, maxRespBytes - total + 1))))) : await reader.read();
      if (!isActive(rec, controller.signal)) { await cancelQuiet(reader); return fail("cancelled"); }
      if (step.done) break;
      const val = step.value;
      const u8 = val instanceof ArrayBuffer ? new Uint8Array(val) : ArrayBuffer.isView(val) ? new Uint8Array(val.buffer, val.byteOffset, val.byteLength) : null;
      if (!u8) { await cancelQuiet(reader); return fail("read_failed"); }
      if (u8.byteLength === 0) { await yieldMacrotaskWithAbort(controller.signal); continue; }
      if (total + u8.byteLength > maxRespBytes) { await cancelQuiet(reader); return fail("ERR_LIMIT"); }
      const copy = new Uint8Array(u8.byteLength); copy.set(u8); chunks.push(copy); total += copy.byteLength;
    }
  } catch (_) {
    await cancelQuiet(reader);
    return fail(!isActive(rec, controller.signal) ? "cancelled" : "read_failed");
  } finally { try { reader.releaseLock(); } catch (_) {} }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) { out.set(c, off); off += c.byteLength; }
  return { ok: true, bytes: out };
}

export function checkV2NoPreflight(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) return fail("ERR_ARG", "method_not_safelisted");
  const entries = hdrEntries(headers);
  if (!entries) return fail("ERR_ARG", "invalid_headers");
  let aggBytes = 0;
  for (const [rawName, rawVal] of entries) {
    const name = String(rawName).trim().toLowerCase(), val = String(rawVal).trim();
    if (!name || val.length > V2_HDR_SINGLE_MAX) return fail("ERR_ARG", "header_too_large");
    if (name === "accept") { if (V2_UNSAFE_HDR_RE.test(val)) return fail("ERR_ARG", "unsafe_accept_header"); }
    else if (name === "accept-language" || name === "content-language") { if (!V2_LANG_HDR_RE.test(val)) return fail("ERR_ARG", "unsafe_lang_header"); }
    else if (name === "content-type") {
      if (V2_UNSAFE_HDR_RE.test(val)) return fail("ERR_ARG", "unsafe_content_type");
      const semi = val.indexOf(";");
      if (!V2_CT_ESSENCES.has((semi < 0 ? val : val.slice(0, semi)).trim().toLowerCase())) return fail("ERR_ARG", "content_type_not_safelisted");
    } else return fail("ERR_ARG", "header_not_safelisted");
    aggBytes += val.length;
    if (aggBytes > V2_HDR_AGG_MAX) return fail("ERR_ARG", "header_agg_exceeds_1024");
  }
  return { ok: true, aggBytes };
}

export function checkV2ResponseAcaoAnd3xx(status, responseType, tabOrigin, hostOrigin, acaoVal) {
  if (responseType === "opaqueredirect" || responseType === "opaque" || responseType === "error" || V2_REDIRECT_STATUSES.has(status)) return fail("fetch_rejected");
  if (status >= 300 && status <= 399) return fail("ERR_PROTO");
  if (status < 100 || status > 599) return fail("fetch_rejected");
  if (tabOrigin !== hostOrigin) {
    const exposed = typeof acaoVal === "string" && acaoVal.length > 0;
    if (!exposed || (acaoVal !== "*" && acaoVal !== tabOrigin)) return fail("ERR_PERM");
  }
  return { ok: true };
}

export function createV2TabFetchBridge(hostBinding, wasmDeliverFn, options = {}) {
  if (!hostBinding || typeof hostBinding !== "object") throw new TypeError("createV2TabFetchBridge requires hostBinding");
  if (typeof wasmDeliverFn !== "function") throw new TypeError("createV2TabFetchBridge requires wasmDeliverFn (wasm_ipc_deliver_gen_prov)");
  const wasmAdmitFn = options.wasmAdmitFn || hostBinding.wasmAdmitFn;
  const authSlot = String(hostBinding.authSlot || ""), authGen = Number(hostBinding.authGen || 0);
  const tabSlot = String(hostBinding.tabSlot || ""), tabGen = Number(hostBinding.tabGen || 0);
  const navTokenStr = String(hostBinding.navTokenStr || ""), hostOrigin = normalizeOrigin(hostBinding.hostOrigin), tabOrigin = normalizeOrigin(hostBinding.tabOrigin);
  const allowHostOrigin = Boolean(hostBinding.allowHostOrigin === true), activeTickets = new Map();
  const ownerKey = (id) => `${authSlot}#${authGen}#${tabSlot}#${tabGen}#${id}`;

  const abortRec = (rec) => { rec.state = BRIDGE_ABORTING; try { rec.controller.abort(); } catch (_) {} };
  function cancelTicket(dispatchId) {
    const rec = activeTickets.get(ownerKey(dispatchId));
    if (!rec || rec.state !== BRIDGE_ACTIVE) return false;
    abortRec(rec);
    return true;
  }
  function teardownTabGen() {
    for (const rec of activeTickets.values()) abortRec(rec);
    activeTickets.clear();
  }
  async function executeV2Ticket(req, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    const dispatchId = Number(req?.dispatchId);
    if (!Number.isSafeInteger(dispatchId) || dispatchId < 1 || dispatchId > 4503599627370495) return fail("ERR_ARG");
    if (!checkByobSupport()) return fail("ERR_NOSYS");
    const rawUrlStr = String(req?.url || "");
    let parsedUrl;
    try { parsedUrl = new URL(rawUrlStr); } catch (_) { return fail("ERR_ARG"); }
    if (parsedUrl.protocol !== "https:" || parsedUrl.username || parsedUrl.password || parsedUrl.hash) return fail("ERR_RIGHTS");
    const envCheck = checkBrowserEnvSync(rawUrlStr, nav);
    if (!envCheck.ok) return fail(envCheck.code);
    const targetOrigin = parsedUrl.origin;
    if (targetOrigin === hostOrigin && !allowHostOrigin) return fail("ERR_PERM");
    const method = String(req.method || "GET"), rawHeaders = req.headers || [];
    const maxRespBytes = isSafeNonNegInt(req.maxRespBytes) && req.maxRespBytes > 0
      ? Math.min(req.maxRespBytes, V2_MAX_RESP_BYTES_DEFAULT) : V2_MAX_RESP_BYTES_DEFAULT;
    const preRestr = checkV2RestrictedHeaders(method, rawHeaders);
    if (!preRestr.ok) return fail(preRestr.code);
    const key = ownerKey(dispatchId);
    if (activeTickets.has(key)) return fail("ERR_EXIST");
    const controller = new AbortController();
    const reqRes = buildLockedRequest(parsedUrl.href, method, rawHeaders, req.body, method === "POST" && req.body !== undefined && req.body !== null, controller.signal);
    if (!reqRes.ok) return fail(reqRes.code);
    const request = reqRes.request;
    const normRestr = checkV2RestrictedHeaders(request.method, request.headers);
    if (!normRestr.ok) return fail(normRestr.code);
    if (targetOrigin !== hostOrigin) { const np = checkV2NoPreflight(request.method, request.headers); if (!np.ok) return fail(np.code); }
    if (typeof wasmAdmitFn !== "function") return fail("ERR_NOSYS");
    const admitRes = wasmAdmitFn({
      authSlot, authGen, tabSlot, tabGen, navTokenStr, tabOrigin, dispatchId,
      url: parsedUrl.href, method: request.method, headers: Array.from(request.headers.entries()),
    });
    if (!admitRes || admitRes.ok !== true) return fail(admitRes?.code || "ERR_PERM");
    const rec = { key, dispatchId, controller, state: BRIDGE_ACTIVE };
    activeTickets.set(key, rec);
    try {
      let response;
      try { response = await fetchImpl(request); } catch (_) { return fail(rec.state !== BRIDGE_ACTIVE ? "cancelled" : "fetch_rejected"); }
      if (!isActive(rec, controller.signal)) { await cancelQuiet(response?.body); return fail("cancelled"); }
      const acaoVal = response.headers ? response.headers.get("access-control-allow-origin") : null;
      const respCheck = checkV2ResponseAcaoAnd3xx(response.status, response.type || "cors", tabOrigin, hostOrigin, acaoVal);
      if (!respCheck.ok) { await cancelQuiet(response?.body); return fail(respCheck.code); }
      const bodyStep = (method === "HEAD" || response.status === 204)
        ? (await cancelQuiet(response?.body), { ok: true, bytes: new Uint8Array(0) })
        : await readV2BodyBounded(response, maxRespBytes, rec, controller);
      if (!bodyStep.ok) return fail(bodyStep.code);
      if (!isActive(rec, controller.signal)) return fail("cancelled");
      const acaoExposed = typeof acaoVal === "string" && acaoVal.length > 0;
      const commitRes = wasmDeliverFn({
        authSlot, authGen, tabSlot, tabGen, navTokenStr, dispatchId,
        status: response.status, acaoExposed, acaoVal: acaoExposed ? acaoVal : "", bodyBytes: bodyStep.bytes,
      });
      if (!commitRes || commitRes.ok !== true) return fail(commitRes?.code || "ERR_PERM");
      return { ok: true, code: "delivered", status: response.status, bodyBytes: bodyStep.bytes };
    } finally {
      rec.state = BRIDGE_RETIRED;
      if (activeTickets.get(key) === rec) activeTickets.delete(key);
      options.onSettle?.(dispatchId);
    }
  }
  return { activeCount: () => activeTickets.size, executeV2Ticket, cancelTicket, teardownTabGen };
}

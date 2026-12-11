// examples/alien_os/web_net_bridge.mjs -- Browser JS Fetch + BYOB host bridge for T3-Wasm.
// Trusted host bridge connecting AlienOS T3-Wasm KernelPort to browser Fetch API (zero guest DOM/fetch access).

const LIVE_BYOB_VIEW_MAX = 65536;
const LIVE_PACKED_HEAD_MAX_BYTES = 65536;
const LIVE_PACKED_HEAD_MAX_FIELDS = 128;
const LOCKED_FETCH_INIT = Object.freeze({
  credentials: "omit",
  redirect: "error",
  mode: "cors",
  cache: "no-store",
  referrerPolicy: "no-referrer",
  keepalive: false,
});

export const BRIDGE_ACTIVE = 1;
export const BRIDGE_ABORTING = 2;
export const BRIDGE_RETIRED = 3;

const defaultNav = () => (typeof navigator !== "undefined" ? navigator : null);
const errInd = (code) => ({ ok: false, result: "NetErrIndeterminate", code });

async function cancelQuiet(stream) {
  if (stream && typeof stream.cancel === "function") {
    try { await stream.cancel(); } catch (_e) { /* ignore */ }
  }
}

function viewToSlice(v) {
  return v.buffer.slice(v.byteOffset, v.byteOffset + v.byteLength);
}

function hdrEntries(headers) {
  if (headers === null || headers === undefined) return [];
  if (typeof headers === "string") return null;
  let raw;
  try {
    if (Array.isArray(headers)) raw = headers;
    else if (typeof headers.entries === "function") raw = Array.from(headers.entries());
    else if (typeof headers[Symbol.iterator] === "function") raw = Array.from(headers);
    else if (typeof headers === "object") raw = Object.entries(headers);
    else return null;
  } catch (_e) {
    return null;
  }
  const out = [];
  for (const item of raw) {
    if (!item || typeof item !== "object" || typeof item[Symbol.iterator] !== "function") return null;
    const pair = Array.isArray(item) ? item : Array.from(item);
    if (pair.length !== 2) return null;
    out.push(pair);
  }
  return out;
}

function normalizeOrigin(s) {
  const raw = String(s || "");
  if (!raw) return "";
  try { return new URL(raw).origin; } catch (_e) { return raw; }
}

// Probe ReadableStreamBYOBReader support once at boot (absent -> browser-live disabled).
export function checkByobSupport() {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try {
    const r = new ReadableStream({ type: "bytes", pull(c) { c.close(); } }).getReader({ mode: "byob" });
    r.releaseLock();
    return true;
  } catch (_e) {
    return false;
  }
}

// Derive Profile B CSP connect-src directives from certified browser-live grants.
export function buildCspConnectSrc(grants, mockMode = false) {
  if (mockMode) return "'none'";
  const out = [];
  for (const g of grants) {
    if (g.hostPattern === "*") return "https:";
    out.push(`https://${g.hostPattern}${g.port && g.port !== 443 ? `:${g.port}` : ""}`);
  }
  return out.length > 0 ? out.join(" ") : "'none'";
}

// Fail closed if nav is not an object or nav.serviceWorker.controller is non-null.
export function isServiceWorkerClean(nav) {
  if (!nav || typeof nav !== "object") return false;
  if (!("serviceWorker" in nav)) return true;
  const sw = nav.serviceWorker;
  return sw !== null && typeof sw === "object" && sw.controller === null;
}

// Build synchronous BrowserEnv snapshot before Alien B1 dispatch.
export function buildBrowserEnv(canonicalUrl, nav = defaultNav()) {
  let urlRoundtripHref = "";
  try { urlRoundtripHref = new URL(canonicalUrl).href; } catch (_e) { /* invalid */ }
  return { byobSupported: checkByobSupport(), swControllerNull: isServiceWorkerClean(nav), urlRoundtripHref };
}

// Check deployment invariants synchronously before Alien B1 dispatch.
export function checkBrowserEnvSync(canonicalUrl, nav = defaultNav()) {
  if (!isServiceWorkerClean(nav)) return { ok: false, code: "ERR_STATE", reason: "service_worker_controller_present" };
  let href = "";
  try { href = new URL(canonicalUrl).href; } catch (_e) { return { ok: false, code: "ERR_ARG", reason: "invalid_url" }; }
  if (href !== canonicalUrl) return { ok: false, code: "ERR_STATE", reason: "canonical_url_mismatch" };
  return { ok: true };
}

function normalizeStagedBody(body) {
  if (body instanceof ArrayBuffer) return { ok: true, buffer: body };
  if (ArrayBuffer.isView(body)) return { ok: true, buffer: viewToSlice(body) };
  if (body === null || body === undefined || body === "") return { ok: true, buffer: new ArrayBuffer(0) };
  return { ok: false, code: "ERR_ARG" };
}

function awaitWithAbort(promise, signal) {
  const wrapped = Promise.resolve(promise);
  if (signal.aborted) { wrapped.catch(() => {}); return Promise.resolve(); }
  let onAbort;
  const ap = new Promise((res) => {
    onAbort = () => { wrapped.catch(() => {}); res(); };
    signal.addEventListener("abort", onAbort, { once: true });
  });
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

// Construct single-threaded T3-Wasm browser-live Fetch bridge.
export function createNetBridge(callbacks = {}, options = {}) {
  const byobEnabled = checkByobSupport();
  const allowUnboundedTestCollector = Boolean(options && options.allowUnboundedTestCollector === true);
  const bridges = new Map();

  function settleBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state === BRIDGE_RETIRED) return;
    rec.state = BRIDGE_RETIRED;
    bridges.delete(bridgeId);
    if (callbacks.onSettle) callbacks.onSettle(bridgeId);
  }

  function abortBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state !== BRIDGE_ACTIVE) return;
    rec.state = BRIDGE_ABORTING;
    rec.abortRequested = true;
    try { rec.controller.abort(); } catch (_e) { /* best-effort */ }
  }

  async function abortAndFail(bridgeId, stream, code, notifyErr = false) {
    abortBridge(bridgeId);
    await cancelQuiet(stream);
    if (notifyErr && callbacks.onError) callbacks.onError(bridgeId, code);
    return errInd(code);
  }

  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    if (!cmd || typeof cmd.bridgeId !== "number" || !Number.isSafeInteger(cmd.bridgeId)) return errInd("ERR_ARG");
    if (bridges.has(cmd.bridgeId)) return errInd("ERR_EXIST");
    const controller = new AbortController();
    const rec = { bridgeId: cmd.bridgeId, controller, state: BRIDGE_ACTIVE, abortRequested: false, delivered: 0, maxRespBytes };
    bridges.set(cmd.bridgeId, rec);
    let response = null;
    let reader = null;
    try {
      if (typeof maxRespBytes !== "number" || !Number.isSafeInteger(maxRespBytes) || maxRespBytes < 0) {
        if (callbacks.onError) callbacks.onError(cmd.bridgeId, "ERR_ARG");
        return errInd("ERR_ARG");
      }
      if (!byobEnabled) {
        if (callbacks.onError) callbacks.onError(cmd.bridgeId, "ERR_NOSYS");
        return errInd("ERR_NOSYS");
      }
      const envCheck = checkBrowserEnvSync(cmd.url, nav);
      if (!envCheck.ok) {
        if (callbacks.onError) callbacks.onError(cmd.bridgeId, envCheck.code);
        return errInd(envCheck.code);
      }
      const init = { ...LOCKED_FETCH_INIT, method: cmd.method, headers: cmd.headers || [], signal: controller.signal };
      if (cmd.hasBody) {
        const norm = normalizeStagedBody(cmd.body);
        if (!norm.ok) {
          if (callbacks.onError) callbacks.onError(cmd.bridgeId, norm.code);
          return errInd(norm.code);
        }
        init.body = norm.buffer;
      }
      let request;
      try { request = new Request(cmd.url, init); } catch (_e) {
        if (callbacks.onError) callbacks.onError(cmd.bridgeId, "ERR_ARG");
        return errInd("ERR_ARG");
      }
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted || (callbacks.isBridgeActive && !callbacks.isBridgeActive(cmd.bridgeId))) {
        return errInd("cancelled");
      }
      try { response = await fetchImpl(request); } catch (_e) {
        if (rec.state !== BRIDGE_ACTIVE) return errInd("cancelled");
        if (callbacks.onFetchRejected) callbacks.onFetchRejected(cmd.bridgeId);
        return errInd("fetch_rejected");
      }
      if (rec.state !== BRIDGE_ACTIVE) {
        await cancelQuiet(response.body);
        return errInd("cancelled");
      }
      const status = response.status;
      if (callbacks.onHeadBegin) {
        const br = callbacks.onHeadBegin(cmd.bridgeId, status);
        if (br && br.ok === false) return await abortAndFail(cmd.bridgeId, response.body, br.code || "fetch_rejected");
      }
      let packedBytes = 16;
      let fieldCount = 0;
      const packedHeaders = [];
      for (const [name, value] of response.headers.entries()) {
        fieldCount += 1;
        packedBytes += 8 + name.length + value.length;
        if (fieldCount > LIVE_PACKED_HEAD_MAX_FIELDS || packedBytes > LIVE_PACKED_HEAD_MAX_BYTES) {
          return await abortAndFail(cmd.bridgeId, response.body, "head_too_large", true);
        }
        if (callbacks.onHeadField) {
          const fr = callbacks.onHeadField(cmd.bridgeId, name, value);
          if (fr && fr.ok === false) return await abortAndFail(cmd.bridgeId, response.body, fr.code || "head_too_large");
        }
        packedHeaders.push([name, value]);
      }
      const head = { status, headers: packedHeaders, contentLength: -1 };
      if (callbacks.onHeadCommit) {
        const cr = callbacks.onHeadCommit(cmd.bridgeId, -1);
        if (cr && cr.ok === false) return await abortAndFail(cmd.bridgeId, response.body, cr.code || "ERR_STATE");
      }
      if (callbacks.onHead) callbacks.onHead(cmd.bridgeId, head);

      const hasByobPlan = typeof callbacks.onByobPlan === "function";
      const hasOnChunk = typeof callbacks.onChunk === "function";
      if (cmd.method === "HEAD" || status === 204 || status === 304) {
        return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      }
      if (!allowUnboundedTestCollector && (!hasByobPlan || !hasOnChunk)) {
        return await abortAndFail(cmd.bridgeId, response.body, "read_failed", true);
      }
      if (!response.body) {
        if (hasOnChunk) {
          const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), true);
          if (cr && cr.ok === false) { abortBridge(cmd.bridgeId); return errInd(cr.code || "read_failed"); }
        }
        return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      }
      try { reader = response.body.getReader({ mode: "byob" }); } catch (_e) {
        return await abortAndFail(cmd.bridgeId, response.body, "read_failed", true);
      }
      const chunks = hasOnChunk ? null : [];
      const waitCb = callbacks.onWaitBackpressure || callbacks.waitForCredit;
      const guestMaxRespBytes = typeof cmd.guestMaxRespBytes === "number" && cmd.guestMaxRespBytes >= 0 ? cmd.guestMaxRespBytes : maxRespBytes;
      while (rec.state === BRIDGE_ACTIVE) {
        const remaining = rec.maxRespBytes - rec.delivered;
        const probe = remaining <= 0;
        const maxView = probe ? 1 : Math.min(LIVE_BYOB_VIEW_MAX, remaining);
        let viewLen = maxView;
        if (hasByobPlan) {
          viewLen = callbacks.onByobPlan(cmd.bridgeId);
          if (viewLen < 0) { abortBridge(cmd.bridgeId); break; }
          while (viewLen === 0 && rec.state === BRIDGE_ACTIVE && !controller.signal.aborted) {
            await (waitCb ? awaitWithAbort(waitCb(cmd.bridgeId), controller.signal) : yieldMacrotaskWithAbort(controller.signal));
            if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) break;
            viewLen = callbacks.onByobPlan(cmd.bridgeId);
            if (viewLen < 0) { abortBridge(cmd.bridgeId); break; }
            if (viewLen === 0 && waitCb && rec.state === BRIDGE_ACTIVE && !controller.signal.aborted) {
              await yieldMacrotaskWithAbort(controller.signal);
              if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) break;
              viewLen = callbacks.onByobPlan(cmd.bridgeId);
              if (viewLen < 0) { abortBridge(cmd.bridgeId); break; }
            }
          }
          if (viewLen < 0 || rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) break;
          if (viewLen > maxView) viewLen = maxView;
        }
        const { value, done } = await reader.read(new Uint8Array(new ArrayBuffer(viewLen)));
        if (rec.state !== BRIDGE_ACTIVE) { await cancelQuiet(reader); return errInd("cancelled"); }
        if (probe) {
          if (!value || value.byteLength === 0) {
            if (done) {
              if (hasOnChunk) {
                const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), true);
                if (cr && cr.ok === false) { abortBridge(cmd.bridgeId); return errInd(cr.code || "read_failed"); }
              }
              return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
            }
            if (hasOnChunk) {
              const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), false);
              if (cr && cr.ok === false) return await abortAndFail(cmd.bridgeId, reader, cr.code || "read_failed");
            }
            await yieldMacrotaskWithAbort(controller.signal);
            continue;
          }
          let errCode = "response_too_large";
          if (hasOnChunk && rec.maxRespBytes >= guestMaxRespBytes) {
            const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(value.buffer, value.byteOffset, value.byteLength), Boolean(done));
            if (cr && cr.ok === false && cr.code) errCode = cr.code;
          } else if (callbacks.onError) {
            callbacks.onError(cmd.bridgeId, "response_too_large");
          }
          return await abortAndFail(cmd.bridgeId, reader, errCode);
        }
        if (value && value.byteLength > 0) {
          if (value.byteLength > remaining || value.byteLength > viewLen) {
            return await abortAndFail(cmd.bridgeId, reader, "response_too_large", true);
          }
          const copy = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
          rec.delivered += copy.byteLength;
          if (hasOnChunk) {
            const cr = callbacks.onChunk(cmd.bridgeId, copy, Boolean(done));
            if (cr && cr.ok === false) return await abortAndFail(cmd.bridgeId, reader, cr.code || "read_failed");
          } else {
            chunks.push(copy);
          }
        } else if (hasOnChunk) {
          const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), Boolean(done));
          if (cr && cr.ok === false) return await abortAndFail(cmd.bridgeId, reader, cr.code || "read_failed");
          if (!done) await yieldMacrotaskWithAbort(controller.signal);
        }
        if (done) return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
      }
      await cancelQuiet(reader);
      return errInd("cancelled");
    } catch (_e) {
      abortBridge(cmd.bridgeId);
      await cancelQuiet(reader || (response && response.body));
      if (callbacks.onError) { try { callbacks.onError(cmd.bridgeId, "read_failed"); } catch (_e2) { /* ignore */ } }
      return errInd("read_failed");
    } finally {
      if (reader) { try { reader.releaseLock(); } catch (_e) { /* ignore */ } }
      if (bridges.get(cmd.bridgeId) === rec) settleBridge(cmd.bridgeId);
    }
  }

  return { byobEnabled, bridges, buildBrowserEnv, executeFetchCmd, abortBridge, settleBridge };
}

// Connect a compiled net_wasm.wasm guest instance directly to createNetBridge.
export function createWasmNetHost(wasmExports, options = {}) {
  if (!wasmExports || !(wasmExports.memory instanceof WebAssembly.Memory)) {
    throw new TypeError("createWasmNetHost requires compiled net_wasm.wasm exports with memory");
  }
  if (typeof wasmExports.net_wasm_bridge_active !== "function") {
    throw new TypeError("createWasmNetHost requires net_wasm_bridge_active export");
  }
  const TE = new TextEncoder();
  const TD = new TextDecoder();
  const alloc = wasmExports.alien_wasm_alloc;
  const free = wasmExports.alien_wasm_free;
  const pendingCmds = new Map();
  let booted = false;

  function toByteSnapshot(bytes) {
    if (bytes instanceof ArrayBuffer) return new Uint8Array(bytes.slice(0));
    if (ArrayBuffer.isView(bytes)) return new Uint8Array(viewToSlice(bytes));
    if (bytes === null || bytes === undefined) return new Uint8Array(0);
    return TE.encode(String(bytes));
  }

  function allocTracked(ptrs, bytes) {
    const u8 = toByteSnapshot(bytes);
    if (u8.byteLength === 0) return { ptr: 0, len: 0, bytes: u8 };
    const ptr = alloc(u8.byteLength);
    if (!ptr) throw new Error("alien_wasm_alloc failed");
    const rec = { ptr, len: u8.byteLength, bytes: u8 };
    ptrs.push(rec);
    new Uint8Array(wasmExports.memory.buffer, ptr, u8.byteLength).set(u8);
    return rec;
  }

  function withPtrs(fn) {
    const ptrs = [];
    try { return fn(ptrs); } finally {
      for (let i = ptrs.length - 1; i >= 0; i--) {
        const b = ptrs[i];
        if (b && b.ptr && b.len > 0) free(b.ptr, b.len);
      }
    }
  }

  function callOutRaw(invokeFn, initCap = 4096) {
    let cap = Math.max(64, initCap);
    let outPtr = alloc(cap);
    if (!outPtr) throw new Error("alien_wasm_alloc failed");
    try {
      let rc = Number(invokeFn(outPtr, BigInt(cap)));
      if (rc <= -1000) {
        const needed = -(rc + 1000);
        free(outPtr, cap);
        outPtr = 0;
        cap = 0;
        outPtr = alloc(needed);
        if (!outPtr) throw new Error("alien_wasm_alloc resize failed");
        cap = needed;
        rc = Number(invokeFn(outPtr, BigInt(cap)));
      }
      return { rc, bytes: rc > 0 ? new Uint8Array(wasmExports.memory.buffer, outPtr, rc).slice() : new Uint8Array(0) };
    } finally {
      if (outPtr && cap > 0) free(outPtr, cap);
    }
  }

  function callOutJson(invokeFn, initCap = 4096) {
    const { rc, bytes } = callOutRaw(invokeFn, initCap);
    if (rc < 0) throw new Error(`net_wasm call failed rc=${rc}`);
    return JSON.parse(TD.decode(bytes));
  }

  const bridge = createNetBridge(
    {
      isBridgeActive: (id) => Number(wasmExports.net_wasm_bridge_active(BigInt(id))) === 1,
      onHeadBegin: (id, st) => callOutJson((p, c) => wasmExports.net_wasm_b9_head_begin(BigInt(id), BigInt(st), p, c)),
      onHeadField: (id, name, val) => withPtrs((ptrs) => {
        const nb = allocTracked(ptrs, name);
        const vb = allocTracked(ptrs, val);
        return callOutJson((p, c) => wasmExports.net_wasm_b9_head_field(BigInt(id), nb.ptr, BigInt(nb.len), vb.ptr, BigInt(vb.len), p, c));
      }),
      onHeadCommit: (id, len) => callOutJson((p, c) => wasmExports.net_wasm_b9_head_commit(BigInt(id), BigInt(len), p, c)),
      onByobPlan: (id) => {
        const v = Number(wasmExports.net_wasm_b9_byob_plan(BigInt(id)));
        if (v === 0 && options.onBackpressure) options.onBackpressure(id);
        return v;
      },
      onChunk: (id, u8, done) => withPtrs((ptrs) => {
        const cb = allocTracked(ptrs, u8);
        return callOutJson((p, c) => wasmExports.net_wasm_b9_byob_chunk(BigInt(id), cb.ptr, BigInt(cb.len), BigInt(done ? 1 : 0), 0n, p, c));
      }),
      onFetchRejected: (id) => callOutJson((p, c) => wasmExports.net_wasm_b9_fetch_rejected(BigInt(id), p, c)),
      onError: (id, code) => {
        if (code === "read_failed") callOutJson((p, c) => wasmExports.net_wasm_b9_byob_chunk(BigInt(id), 0, 0n, 0n, 1n, p, c));
        else wasmExports.net_wasm_abort(BigInt(id));
      },
      onSettle: (id) => {
        wasmExports.net_wasm_settle(BigInt(id));
        if (options.onSettle) options.onSettle(id);
      },
      onWaitBackpressure: options.onWaitBackpressure,
    },
    options,
  );

  function boot(bootId = 1, nowMs = 1000, byobSupported = bridge.byobEnabled) {
    if (!booted && typeof wasmExports.alien_lib_init === "function") {
      const initRc = Number(wasmExports.alien_lib_init());
      if (initRc !== 0) throw new Error(`alien_lib_init failed rc=${initRc}`);
    }
    const rc = Number(wasmExports.net_wasm_boot(BigInt(bootId), BigInt(nowMs), BigInt(byobSupported ? 1 : 0)));
    if (rc === 0) booted = true;
    return rc;
  }

  function b1Dispatch(domId, domGen, slotId, rawUrl, method = "GET", body = null, nav = defaultNav()) {
    const env = buildBrowserEnv(rawUrl, nav);
    const hasBody = body !== null && body !== undefined;
    const bodySnap = hasBody ? toByteSnapshot(body) : new Uint8Array(0);
    return withPtrs((ptrs) => {
      const ub = allocTracked(ptrs, rawUrl);
      const mb = allocTracked(ptrs, method);
      const bb = hasBody ? allocTracked(ptrs, bodySnap) : { ptr: 0, len: 0 };
      const rb = allocTracked(ptrs, env.urlRoundtripHref);
      const res = callOutJson((p, c) => wasmExports.net_wasm_b1_dispatch(
        BigInt(domId), BigInt(domGen), BigInt(slotId),
        ub.ptr, BigInt(ub.len), mb.ptr, BigInt(mb.len), bb.ptr, BigInt(bb.len),
        BigInt(hasBody ? 1 : 0), BigInt(env.swControllerNull ? 1 : 0), rb.ptr, BigInt(rb.len), p, c,
      ));
      if (res.ok && res.bridgeId > 0) {
        pendingCmds.set(res.bridgeId, {
          bridgeId: res.bridgeId, url: res.url, method: res.method,
          hasBody: Boolean(res.hasBody), body: bodySnap, maxRespBytes: res.maxRespBytes,
          redirect: res.redirect, credentials: res.credentials, mode: res.mode,
          cache: res.cache, referrerPolicy: res.referrerPolicy, keepalive: Boolean(res.keepalive),
          consumed: false, aborted: false,
        });
        if (hasBody) res.body = bodySnap.slice();
      }
      return res;
    });
  }

  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    const bid = cmd ? cmd.bridgeId : null;
    if (typeof bid !== "number") return errInd("cancelled");
    const pending = pendingCmds.get(bid);
    if (!pending || pending.consumed || pending.aborted) return errInd("cancelled");
    pending.consumed = true;
    pendingCmds.delete(bid);
    if (Number(wasmExports.net_wasm_bridge_active(BigInt(pending.bridgeId))) !== 1) {
      wasmExports.net_wasm_settle(BigInt(pending.bridgeId));
      return errInd("cancelled");
    }
    const effMax = typeof maxRespBytes === "number" && maxRespBytes >= 0 && maxRespBytes < pending.maxRespBytes ? maxRespBytes : pending.maxRespBytes;
    const trustedCmd = {
      bridgeId: pending.bridgeId, url: pending.url, method: pending.method,
      hasBody: pending.hasBody, body: pending.hasBody ? pending.body.slice() : undefined,
      maxRespBytes: pending.maxRespBytes, guestMaxRespBytes: pending.maxRespBytes,
      redirect: pending.redirect, credentials: pending.credentials, mode: pending.mode,
      cache: pending.cache, referrerPolicy: pending.referrerPolicy, keepalive: pending.keepalive,
    };
    return bridge.executeFetchCmd(trustedCmd, effMax, fetchImpl, nav);
  }

  function recv(domId, domGen, handle, handleGen, maxBytes = 65536) {
    const { rc, bytes } = callOutRaw(
      (p, c) => wasmExports.net_wasm_recv(BigInt(domId), BigInt(domGen), BigInt(handle), BigInt(handleGen), BigInt(maxBytes), p, c),
      Math.min(65536, Math.max(64, maxBytes)),
    );
    if (rc > 0) return { ok: true, eof: false, code: "", bytes };
    if (rc === 0) return { ok: true, eof: false, code: "pending", bytes };
    if (rc === -8) return { ok: true, eof: true, code: "eof", bytes };
    return { ok: false, eof: false, code: rc === -7 ? "ERR_RECV" : rc === -5 ? "ERR_NOT_BOOTED" : "ERR_ARG", bytes };
  }

  function close(domId, domGen, handle, handleGen) {
    const res = callOutJson((p, c) => wasmExports.net_wasm_close(BigInt(domId), BigInt(domGen), BigInt(handle), BigInt(handleGen), p, c));
    if (res.abortBridgeId && res.abortBridgeId > 0) {
      const bid = res.abortBridgeId;
      const pending = pendingCmds.get(bid);
      if (pending) { pending.aborted = true; pendingCmds.delete(bid); wasmExports.net_wasm_settle(BigInt(bid)); }
      else bridge.abortBridge(bid);
    }
    return res;
  }

  function quarantine(reason = "host_quarantine") {
    return withPtrs((ptrs) => {
      let truncBytes;
      if (typeof reason === "string") {
        const buf = new Uint8Array(256);
        truncBytes = buf.subarray(0, TE.encodeInto(reason, buf).written);
      } else {
        const raw = toByteSnapshot(reason);
        truncBytes = raw.byteLength > 256 ? raw.subarray(0, 256) : raw;
      }
      const rb = allocTracked(ptrs, truncBytes);
      const rc = Number(wasmExports.net_wasm_quarantine(rb.ptr, BigInt(rb.len)));
      if (rc === 0) {
        for (const [bid, p] of pendingCmds.entries()) { p.aborted = true; wasmExports.net_wasm_settle(BigInt(bid)); }
        pendingCmds.clear();
        for (const bid of Array.from(bridge.bridges.keys())) bridge.abortBridge(bid);
      }
      return rc;
    });
  }

  return {
    activeBridgeCount: () => bridge.bridges.size,
    boot,
    setNow: (ms) => Number(wasmExports.net_wasm_set_now(BigInt(ms))),
    b1Dispatch,
    executeFetchCmd,
    poll: (d, dg, h, hg) => callOutJson((p, c) => wasmExports.net_wasm_poll(BigInt(d), BigInt(dg), BigInt(h), BigInt(hg), p, c)),
    recv,
    close,
    quarantine,
    stats: (d, dg) => callOutJson((p, c) => wasmExports.net_wasm_stats(BigInt(d), BigInt(dg), p, c)),
  };
}

// ---------------------------------------------------------------------------
// Host-Bound V2 TabFetchTicket Browser Bridge (v3 Section 6.1)
// ---------------------------------------------------------------------------

const V2_SAFE_METHODS = new Set(["GET", "HEAD", "POST"]);
const V2_CT_ESSENCES = new Set(["application/x-www-form-urlencoded", "multipart/form-data", "text/plain"]);
const V2_REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);
const V2_UNSAFE_HDR_RE = /[^\x20-\x7e]|["():<>?@[\\\]\{\}]/;
const V2_CRLF_RE = /[\r\n\x00]/;
const V2_LANG_HDR_RE = /^[0-9A-Za-z *,\-.;=]*$/;
const V2_HDR_SINGLE_MAX = 128;
const V2_HDR_AGG_MAX = 1024;
const V2_MAX_RESP_BYTES_DEFAULT = 2 * 1024 * 1024;
const V2_RESTRICTED_HDRS = new Set([
  "origin", "cookie", "cookie2", "authorization", "proxy-authorization", "host",
  "connection", "keep-alive", "transfer-encoding", "te", "upgrade", "referer", "set-cookie", "set-cookie2",
]);

// Reject restricted headers, CRLF injection, and non-{GET,HEAD,POST} methods unconditionally.
export function checkV2RestrictedHeaders(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) {
    return { ok: false, code: "ERR_ARG", reason: "method_not_allowed" };
  }
  const entries = hdrEntries(headers);
  if (!entries) return { ok: false, code: "ERR_ARG", reason: "invalid_headers" };
  for (const [rawName, rawVal] of entries) {
    const rn = String(rawName);
    const rv = rawVal === undefined || rawVal === null ? "" : String(rawVal);
    if (V2_CRLF_RE.test(rn) || V2_CRLF_RE.test(rv)) {
      return { ok: false, code: "ERR_ARG", reason: "crlf_header" };
    }
    const name = rn.trim().toLowerCase();
    if (!name || V2_RESTRICTED_HDRS.has(name) || name.startsWith("proxy-") || name.startsWith("sec-")) {
      return { ok: false, code: "ERR_RIGHTS", reason: "restricted_header" };
    }
  }
  return { ok: true };
}

async function readV2BodyBounded(response, maxRespBytes, rec, controller) {
  if (!response || response.body === null || response.body === undefined) return { ok: true, bytes: new Uint8Array(0) };
  let reader;
  let useByob = false;
  try {
    reader = response.body.getReader({ mode: "byob" });
    useByob = true;
  } catch (_e) {
    if (typeof response.body.getReader === "function") reader = response.body.getReader();
    else return { ok: false, code: "read_failed" };
  }
  const chunks = [];
  let total = 0;
  try {
    while (true) {
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        await cancelQuiet(reader);
        return { ok: false, code: "cancelled" };
      }
      const pullSize = Math.min(65536, maxRespBytes - total + 1);
      const step = useByob ? await reader.read(new Uint8Array(new ArrayBuffer(Math.max(1, pullSize)))) : await reader.read();
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        await cancelQuiet(reader);
        return { ok: false, code: "cancelled" };
      }
      if (step.done) break;
      const val = step.value;
      const u8 = val instanceof ArrayBuffer
        ? new Uint8Array(val)
        : ArrayBuffer.isView(val)
          ? new Uint8Array(val.buffer, val.byteOffset, val.byteLength)
          : null;
      if (!u8) { await cancelQuiet(reader); return { ok: false, code: "read_failed" }; }
      if (u8.byteLength === 0) { await yieldMacrotaskWithAbort(controller.signal); continue; }
      if (total + u8.byteLength > maxRespBytes) { await cancelQuiet(reader); return { ok: false, code: "ERR_LIMIT" }; }
      const copy = new Uint8Array(u8.byteLength);
      copy.set(u8);
      chunks.push(copy);
      total += copy.byteLength;
    }
  } catch (_e) {
    await cancelQuiet(reader);
    return { ok: false, code: rec.state !== BRIDGE_ACTIVE || controller.signal.aborted ? "cancelled" : "read_failed" };
  } finally {
    try { reader.releaseLock(); } catch (_e) { /* ignore */ }
  }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) { out.set(c, off); off += c.byteLength; }
  return { ok: true, bytes: out };
}

// Evaluate Fetch CORS-safelisted no-preflight predicate against actual browser host_origin.
export function checkV2NoPreflight(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) {
    return { ok: false, code: "ERR_ARG", reason: "method_not_safelisted" };
  }
  const entries = hdrEntries(headers);
  if (!entries) return { ok: false, code: "ERR_ARG", reason: "invalid_headers" };
  let aggBytes = 0;
  for (const [rawName, rawVal] of entries) {
    const name = String(rawName).trim().toLowerCase();
    const val = String(rawVal).trim();
    if (!name || val.length > V2_HDR_SINGLE_MAX) return { ok: false, code: "ERR_ARG", reason: "header_too_large" };
    if (name === "accept") {
      if (V2_UNSAFE_HDR_RE.test(val)) return { ok: false, code: "ERR_ARG", reason: "unsafe_accept_header" };
    } else if (name === "accept-language" || name === "content-language") {
      if (!V2_LANG_HDR_RE.test(val)) return { ok: false, code: "ERR_ARG", reason: "unsafe_lang_header" };
    } else if (name === "content-type") {
      if (V2_UNSAFE_HDR_RE.test(val)) return { ok: false, code: "ERR_ARG", reason: "unsafe_content_type" };
      const semi = val.indexOf(";");
      const essence = (semi < 0 ? val : val.slice(0, semi)).trim().toLowerCase();
      if (!V2_CT_ESSENCES.has(essence)) return { ok: false, code: "ERR_ARG", reason: "content_type_not_safelisted" };
    } else {
      return { ok: false, code: "ERR_ARG", reason: "header_not_safelisted" };
    }
    aggBytes += val.length;
    if (aggBytes > V2_HDR_AGG_MAX) return { ok: false, code: "ERR_ARG", reason: "header_agg_exceeds_1024" };
  }
  return { ok: true, aggBytes };
}

// Distinguish redirect 3xx from non-redirect 3xx (304) and enforce exposed ACAO readability.
export function checkV2ResponseAcaoAnd3xx(status, responseType, tabOrigin, hostOrigin, acaoVal) {
  if (responseType === "opaqueredirect" || responseType === "opaque" || responseType === "error" || V2_REDIRECT_STATUSES.has(status)) {
    return { ok: false, code: "fetch_rejected" };
  }
  if (status >= 300 && status <= 399) return { ok: false, code: "ERR_PROTO" };
  if (status < 100 || status > 599) return { ok: false, code: "fetch_rejected" };
  if (tabOrigin !== hostOrigin) {
    const exposed = typeof acaoVal === "string" && acaoVal.length > 0;
    if (!exposed || (acaoVal !== "*" && acaoVal !== tabOrigin)) return { ok: false, code: "ERR_PERM" };
  }
  return { ok: true };
}

// Host-bound V2 TabFetchTicket browser bridge capturing host-authenticated credentials in closure scope.
export function createV2TabFetchBridge(hostBinding, wasmDeliverFn, options = {}) {
  if (!hostBinding || typeof hostBinding !== "object") throw new TypeError("createV2TabFetchBridge requires hostBinding");
  if (typeof wasmDeliverFn !== "function") throw new TypeError("createV2TabFetchBridge requires wasmDeliverFn (wasm_ipc_deliver_gen_prov)");
  const wasmAdmitFn = options.wasmAdmitFn || hostBinding.wasmAdmitFn;
  const authSlot = String(hostBinding.authSlot || "");
  const authGen = Number(hostBinding.authGen || 0);
  const tabSlot = String(hostBinding.tabSlot || "");
  const tabGen = Number(hostBinding.tabGen || 0);
  const navTokenStr = String(hostBinding.navTokenStr || "");
  const hostOrigin = normalizeOrigin(hostBinding.hostOrigin);
  const tabOrigin = normalizeOrigin(hostBinding.tabOrigin);
  const allowHostOrigin = Boolean(hostBinding.allowHostOrigin === true);
  const activeTickets = new Map();
  const ownerKey = (id) => `${authSlot}#${authGen}#${tabSlot}#${tabGen}#${id}`;

  function cancelTicket(dispatchId) {
    const rec = activeTickets.get(ownerKey(dispatchId));
    if (!rec || rec.state !== BRIDGE_ACTIVE) return false;
    rec.state = BRIDGE_ABORTING;
    try { rec.controller.abort(); } catch (_e) { /* best-effort */ }
    return true;
  }

  function teardownTabGen() {
    for (const rec of activeTickets.values()) {
      rec.state = BRIDGE_ABORTING;
      try { rec.controller.abort(); } catch (_e) { /* best-effort */ }
    }
    activeTickets.clear();
  }

  async function executeV2Ticket(req, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    const dispatchId = Number(req && req.dispatchId);
    if (!Number.isSafeInteger(dispatchId) || dispatchId < 1 || dispatchId > 4503599627370495) return { ok: false, code: "ERR_ARG" };
    if (!checkByobSupport()) return { ok: false, code: "ERR_NOSYS" };
    const rawUrlStr = String((req && req.url) || "");
    let parsedUrl;
    try { parsedUrl = new URL(rawUrlStr); } catch (_e) { return { ok: false, code: "ERR_ARG" }; }
    if (parsedUrl.protocol !== "https:" || parsedUrl.username || parsedUrl.password || parsedUrl.hash) return { ok: false, code: "ERR_RIGHTS" };
    const envCheck = checkBrowserEnvSync(rawUrlStr, nav);
    if (!envCheck.ok) return { ok: false, code: envCheck.code };
    const targetOrigin = parsedUrl.origin;
    if (targetOrigin === hostOrigin && !allowHostOrigin) return { ok: false, code: "ERR_PERM" };
    const method = String(req.method || "GET");
    const rawHeaders = req.headers || [];
    const maxRespBytes = typeof req.maxRespBytes === "number" && Number.isSafeInteger(req.maxRespBytes) && req.maxRespBytes > 0
      ? Math.min(req.maxRespBytes, V2_MAX_RESP_BYTES_DEFAULT) : V2_MAX_RESP_BYTES_DEFAULT;
    const preRestr = checkV2RestrictedHeaders(method, rawHeaders);
    if (!preRestr.ok) return { ok: false, code: preRestr.code };
    const key = ownerKey(dispatchId);
    if (activeTickets.has(key)) return { ok: false, code: "ERR_EXIST" };
    const controller = new AbortController();
    const init = { ...LOCKED_FETCH_INIT, method, headers: rawHeaders, signal: controller.signal };
    if (method === "POST" && req.body !== undefined && req.body !== null) {
      const norm = normalizeStagedBody(req.body);
      if (!norm.ok) return { ok: false, code: norm.code };
      init.body = norm.buffer;
    }
    let request;
    try { request = new Request(parsedUrl.href, init); } catch (_e) { return { ok: false, code: "ERR_ARG" }; }
    const normRestr = checkV2RestrictedHeaders(request.method, request.headers);
    if (!normRestr.ok) return { ok: false, code: normRestr.code };
    if (targetOrigin !== hostOrigin) {
      const np = checkV2NoPreflight(request.method, request.headers);
      if (!np.ok) return { ok: false, code: np.code };
    }
    if (typeof wasmAdmitFn !== "function") return { ok: false, code: "ERR_NOSYS" };
    const admitRes = wasmAdmitFn({
      authSlot, authGen, tabSlot, tabGen, navTokenStr, tabOrigin, dispatchId,
      url: parsedUrl.href, method: request.method, headers: Array.from(request.headers.entries()),
    });
    if (!admitRes || admitRes.ok !== true) return { ok: false, code: (admitRes && admitRes.code) || "ERR_PERM" };
    const rec = { key, dispatchId, controller, state: BRIDGE_ACTIVE };
    activeTickets.set(key, rec);
    try {
      let response;
      try { response = await fetchImpl(request); } catch (_e) {
        return { ok: false, code: rec.state !== BRIDGE_ACTIVE ? "cancelled" : "fetch_rejected" };
      }
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        await cancelQuiet(response && response.body);
        return { ok: false, code: "cancelled" };
      }
      const acaoVal = response.headers ? response.headers.get("access-control-allow-origin") : null;
      const respCheck = checkV2ResponseAcaoAnd3xx(response.status, response.type || "cors", tabOrigin, hostOrigin, acaoVal);
      if (!respCheck.ok) {
        await cancelQuiet(response && response.body);
        return { ok: false, code: respCheck.code };
      }
      let bodyStep;
      if (method === "HEAD" || response.status === 204) {
        await cancelQuiet(response && response.body);
        bodyStep = { ok: true, bytes: new Uint8Array(0) };
      } else {
        bodyStep = await readV2BodyBounded(response, maxRespBytes, rec, controller);
      }
      if (!bodyStep.ok) return { ok: false, code: bodyStep.code };
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) return { ok: false, code: "cancelled" };
      const acaoExposed = typeof acaoVal === "string" && acaoVal.length > 0;
      const commitRes = wasmDeliverFn({
        authSlot, authGen, tabSlot, tabGen, navTokenStr, dispatchId,
        status: response.status, acaoExposed, acaoVal: acaoExposed ? acaoVal : "", bodyBytes: bodyStep.bytes,
      });
      if (!commitRes || commitRes.ok !== true) return { ok: false, code: (commitRes && commitRes.code) || "ERR_PERM" };
      return { ok: true, code: "delivered", status: response.status, bodyBytes: bodyStep.bytes };
    } finally {
      rec.state = BRIDGE_RETIRED;
      if (activeTickets.get(key) === rec) activeTickets.delete(key);
      if (options.onSettle) options.onSettle(dispatchId);
    }
  }

  return { activeCount: () => activeTickets.size, executeV2Ticket, cancelTicket, teardownTabGen };
}

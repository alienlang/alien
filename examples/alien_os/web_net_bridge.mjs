// examples/alien_os/web_net_bridge.mjs -- Browser JS Fetch + BYOB host bridge for T3-Wasm (Sections 8.1, 8.2).
//
// Trusted host bridge connecting the AlienOS T3-Wasm KernelPort to the browser Fetch API.
// Guest Wasm modules never receive references to fetch, WebSocket, XMLHttpRequest, EventSource,
// navigator.sendBeacon, or DOM network sinks (Section 8.1 Confinement).
//
// Specification: docs/ALIEN-OS-NETWORKING-DESIGN.md Sections 8.1 and 8.2.

const LIVE_BYOB_VIEW_MAX = 65536;
const LIVE_PACKED_HEAD_MAX_BYTES = 65536;
const LIVE_PACKED_HEAD_MAX_FIELDS = 128;

export const BRIDGE_ACTIVE = 1;
export const BRIDGE_ABORTING = 2;
export const BRIDGE_RETIRED = 3;

/**
 * Probe ReadableStreamBYOBReader support once at boot (Section 8.2 B9).
 * If absent, browser-live MUST be disabled (never falls back to unbounded reads).
 */
export function checkByobSupport() {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") {
    return false;
  }
  try {
    const rs = new ReadableStream({
      type: "bytes",
      pull(controller) {
        controller.close();
      },
    });
    const reader = rs.getReader({ mode: "byob" });
    reader.releaseLock();
    return true;
  } catch (_err) {
    return false;
  }
}

/**
 * Derive Profile B CSP connect-src directives from certified browser-live grants (Section 8.1).
 * In mock mode (mockMode === true), returns "'none'".
 */
export function buildCspConnectSrc(grants, mockMode = false) {
  if (mockMode) {
    return "'none'";
  }
  const sources = [];
  for (const g of grants) {
    if (g.hostPattern === "*") {
      return "https:";
    }
    const portSuffix = g.port && g.port !== 443 ? `:${g.port}` : "";
    sources.push(`https://${g.hostPattern}${portSuffix}`);
  }
  return sources.length > 0 ? sources.join(" ") : "'none'";
}

/**
 * Check Section 8.2 B1(c) ServiceWorker invariant synchronously:
 * Fail closed if nav is not an object; if "serviceWorker" is absent return true;
 * otherwise require nav.serviceWorker to be a non-null object with controller === null.
 */
export function isServiceWorkerClean(nav) {
  if (!nav || typeof nav !== "object") {
    return false;
  }
  if (!("serviceWorker" in nav)) {
    return true;
  }
  const sw = nav.serviceWorker;
  return sw !== null && typeof sw === "object" && sw.controller === null;
}

/**
 * Build a synchronous BrowserEnv snapshot BEFORE invoking Alien B1 dispatch (Section 8.2 B1(c)):
 *   1. byobSupported: ReadableStreamBYOBReader probed at boot
 *   2. swControllerNull: isServiceWorkerClean(nav)
 *   3. urlRoundtripHref: new URL(canonicalUrl).href (or "" on parse error)
 */
export function buildBrowserEnv(canonicalUrl, nav = typeof navigator !== "undefined" ? navigator : null) {
  const byobSupported = checkByobSupport();
  const swControllerNull = isServiceWorkerClean(nav);
  let urlRoundtripHref = "";
  try {
    urlRoundtripHref = new URL(canonicalUrl).href;
  } catch (_err) {
    urlRoundtripHref = "";
  }
  return { byobSupported, swControllerNull, urlRoundtripHref };
}

/**
 * Check Section 8.2 B1(c) deployment invariants synchronously before invoking Alien B1:
 *   1. isServiceWorkerClean(nav)
 *   2. new URL(canonicalUrl).href === canonicalUrl
 */
export function checkBrowserEnvSync(canonicalUrl, nav = typeof navigator !== "undefined" ? navigator : null) {
  if (!isServiceWorkerClean(nav)) {
    return { ok: false, code: "ERR_STATE", reason: "service_worker_controller_present" };
  }
  let roundtrip = "";
  try {
    roundtrip = new URL(canonicalUrl).href;
  } catch (_err) {
    return { ok: false, code: "ERR_ARG", reason: "invalid_url" };
  }
  if (roundtrip !== canonicalUrl) {
    return { ok: false, code: "ERR_STATE", reason: "canonical_url_mismatch" };
  }
  return { ok: true };
}

/**
 * Normalize a staged request body into an exact ArrayBuffer without UTF-8 re-encoding (Section 8.2 G3).
 * Accepts ArrayBuffer, ArrayBufferView (Uint8Array, etc.), or empty/null for zero-byte bodies.
 */
function normalizeStagedBody(body) {
  if (body instanceof ArrayBuffer) {
    return { ok: true, buffer: body };
  }
  if (ArrayBuffer.isView(body)) {
    return { ok: true, buffer: body.buffer.slice(body.byteOffset, body.byteOffset + body.byteLength) };
  }
  if (body === null || body === undefined || body === "") {
    return { ok: true, buffer: new ArrayBuffer(0) };
  }
  return { ok: false, code: "ERR_ARG" };
}

/**
 * Race an async wait promise against AbortSignal, removing the abort listener on settle.
 */
function awaitWithAbort(promise, signal) {
  const wrapped = Promise.resolve(promise);
  if (signal.aborted) {
    wrapped.catch(() => {});
    return Promise.resolve();
  }
  let onAbort;
  const abortPromise = new Promise((resolve) => {
    onAbort = () => {
      wrapped.catch(() => {});
      resolve();
    };
    signal.addEventListener("abort", onAbort, { once: true });
  });
  return Promise.race([wrapped, abortPromise]).finally(() => {
    signal.removeEventListener("abort", onAbort);
  });
}

/**
 * Yield one macrotask (setTimeout 0), interruptible immediately by AbortSignal.
 */
function yieldMacrotaskWithAbort(signal) {
  if (signal.aborted) {
    return Promise.resolve();
  }
  let timerId;
  let onAbort;
  return new Promise((resolve) => {
    onAbort = () => {
      clearTimeout(timerId);
      resolve();
    };
    signal.addEventListener("abort", onAbort, { once: true });
    timerId = setTimeout(() => {
      signal.removeEventListener("abort", onAbort);
      resolve();
    }, 0);
  });
}

/**
 * Construct a single-threaded T3-Wasm browser-live Fetch bridge (Section 8.2).
 * All broker state and fetch() dispatch run on one JavaScript thread.
 * Live body reads require both callbacks.onByobPlan and callbacks.onChunk unless
 * options.allowUnboundedTestCollector === true (test-only opt-in).
 */
export function createNetBridge(callbacks = {}, options = {}) {
  const byobEnabled = checkByobSupport();
  const allowUnboundedTestCollector = Boolean(options && options.allowUnboundedTestCollector === true);
  const bridges = new Map();

  function settleBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state === BRIDGE_RETIRED) {
      return;
    }
    rec.state = BRIDGE_RETIRED;
    bridges.delete(bridgeId);
    if (callbacks.onSettle) {
      callbacks.onSettle(bridgeId);
    }
  }

  function abortBridge(bridgeId) {
    const rec = bridges.get(bridgeId);
    if (!rec || rec.state !== BRIDGE_ACTIVE) {
      return;
    }
    rec.state = BRIDGE_ABORTING;
    rec.abortRequested = true;
    try {
      rec.controller.abort();
    } catch (_err) {
      // AbortController.abort() is best-effort per Section 8.2.
    }
  }

  async function cancelBodyQuiet(stream) {
    if (!stream) {
      return;
    }
    try {
      await stream.cancel();
    } catch (_e) {
      // ignore cancel error
    }
  }

  /**
   * B1(e) + B9: Execute one FetchCmd emitted by os_net_wasm B1 dispatch.
   * Caller should check buildBrowserEnv / checkBrowserEnvSync BEFORE calling Alien B1.
   * Once B1 has emitted FetchCmd, every exit path settles through settleBridge so credits never leak.
   */
  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = typeof navigator !== "undefined" ? navigator : null) {
    const controller = new AbortController();
    const rec = {
      bridgeId: cmd.bridgeId,
      controller,
      state: BRIDGE_ACTIVE,
      abortRequested: false,
      delivered: 0,
      maxRespBytes,
    };
    bridges.set(cmd.bridgeId, rec);

    let response = null;
    let reader = null;
    try {
      if (!byobEnabled) {
        if (callbacks.onError) {
          callbacks.onError(cmd.bridgeId, "ERR_NOSYS");
        }
        return { ok: false, result: "NetErrIndeterminate", code: "ERR_NOSYS" };
      }
      const envCheck = checkBrowserEnvSync(cmd.url, nav);
      if (!envCheck.ok) {
        if (callbacks.onError) {
          callbacks.onError(cmd.bridgeId, envCheck.code);
        }
        return { ok: false, result: "NetErrIndeterminate", code: envCheck.code };
      }

      // Bodyless GET/HEAD must omit body (never pass an empty ArrayBuffer);
      // empty POST/PUT/DELETE passes an empty ArrayBuffer; raw bytes use ArrayBuffer/Uint8Array only.
      const init = {
        method: cmd.method,
        headers: cmd.headers || [],
        signal: controller.signal,
        credentials: "omit",
        redirect: "error",
        mode: "cors",
        cache: "no-store",
        referrerPolicy: "no-referrer",
        keepalive: false,
      };
      if (cmd.hasBody) {
        const norm = normalizeStagedBody(cmd.body);
        if (!norm.ok) {
          if (callbacks.onError) {
            callbacks.onError(cmd.bridgeId, norm.code);
          }
          return { ok: false, result: "NetErrIndeterminate", code: norm.code };
        }
        init.body = norm.buffer;
      }

      let request;
      try {
        request = new Request(cmd.url, init);
      } catch (_err) {
        if (callbacks.onError) {
          callbacks.onError(cmd.bridgeId, "ERR_ARG");
        }
        return { ok: false, result: "NetErrIndeterminate", code: "ERR_ARG" };
      }

      // Re-check controller abort and guest bridge liveness immediately before fetchImpl
      // so a synchronous close/quarantine during env checks or Request construction never fires fetch.
      if (
        rec.state !== BRIDGE_ACTIVE ||
        controller.signal.aborted ||
        (callbacks.isBridgeActive && !callbacks.isBridgeActive(cmd.bridgeId))
      ) {
        return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
      }

      try {
        response = await fetchImpl(request);
      } catch (_err) {
        if (rec.state !== BRIDGE_ACTIVE) {
          return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
        }
        // Redirects under redirect:"error", CORS failures, and network errors all map to
        // NetErrIndeterminate("fetch_rejected") with no status or Location exposed (Section 8.2).
        if (callbacks.onFetchRejected) {
          callbacks.onFetchRejected(cmd.bridgeId);
        }
        return { ok: false, result: "NetErrIndeterminate", code: "fetch_rejected" };
      }

      // Re-check ACTIVE immediately after await fetchImpl: an aborted bridge must never publish.
      if (rec.state !== BRIDGE_ACTIVE) {
        await cancelBodyQuiet(response.body);
        return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
      }

      // B9 incremental packed response head: <= 64 KiB incl. 8 B offset per field, <= 128 fields.
      const status = response.status;
      if (callbacks.onHeadBegin) {
        const br = callbacks.onHeadBegin(cmd.bridgeId, status);
        if (br && br.ok === false) {
          abortBridge(cmd.bridgeId);
          await cancelBodyQuiet(response.body);
          return { ok: false, result: "NetErrIndeterminate", code: br.code || "fetch_rejected" };
        }
      }

      let packedBytes = 16;
      let fieldCount = 0;
      const packedHeaders = [];
      for (const [name, value] of response.headers.entries()) {
        fieldCount += 1;
        packedBytes += 8 + name.length + value.length;
        if (fieldCount > LIVE_PACKED_HEAD_MAX_FIELDS || packedBytes > LIVE_PACKED_HEAD_MAX_BYTES) {
          abortBridge(cmd.bridgeId);
          await cancelBodyQuiet(response.body);
          if (callbacks.onError) {
            callbacks.onError(cmd.bridgeId, "head_too_large");
          }
          return { ok: false, result: "NetErrIndeterminate", code: "head_too_large" };
        }
        if (callbacks.onHeadField) {
          const fr = callbacks.onHeadField(cmd.bridgeId, name, value);
          if (fr && fr.ok === false) {
            abortBridge(cmd.bridgeId);
            await cancelBodyQuiet(response.body);
            return { ok: false, result: "NetErrIndeterminate", code: fr.code || "head_too_large" };
          }
        }
        packedHeaders.push([name, value]);
      }

      // Content-Length is wire metadata, not a delivered-length promise (Section 8.2 B9).
      const head = { status, headers: packedHeaders, contentLength: -1 };
      if (callbacks.onHeadCommit) {
        const cr = callbacks.onHeadCommit(cmd.bridgeId, -1);
        if (cr && cr.ok === false) {
          abortBridge(cmd.bridgeId);
          await cancelBodyQuiet(response.body);
          return { ok: false, result: "NetErrIndeterminate", code: cr.code || "ERR_STATE" };
        }
      }
      if (callbacks.onHead) {
        callbacks.onHead(cmd.bridgeId, head);
      }

      const hasByobPlan = typeof callbacks.onByobPlan === "function";
      const hasOnChunk = typeof callbacks.onChunk === "function";
      const protocolNullBody = cmd.method === "HEAD" || status === 204 || status === 304;
      if (protocolNullBody) {
        return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      }

      // Live path MUST supply both onByobPlan and onChunk (including non-protocol null-body responses)
      // so no body or EOF notification can bypass the broker's 2 MiB BYOB pool and state machine.
      if (!allowUnboundedTestCollector && (!hasByobPlan || !hasOnChunk)) {
        abortBridge(cmd.bridgeId);
        await cancelBodyQuiet(response.body);
        if (callbacks.onError) {
          callbacks.onError(cmd.bridgeId, "read_failed");
        }
        return { ok: false, result: "NetErrIndeterminate", code: "read_failed" };
      }

      if (!response.body) {
        if (hasOnChunk) {
          const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), true);
          if (cr && cr.ok === false) {
            abortBridge(cmd.bridgeId);
            return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
          }
        }
        return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      }

      // B9 BYOB streaming with broker backpressure (onByobPlan) and 1-byte end-of-body probe.
      try {
        reader = response.body.getReader({ mode: "byob" });
      } catch (_err) {
        abortBridge(cmd.bridgeId);
        await cancelBodyQuiet(response.body);
        if (callbacks.onError) {
          callbacks.onError(cmd.bridgeId, "read_failed");
        }
        return { ok: false, result: "NetErrIndeterminate", code: "read_failed" };
      }

      const chunks = hasOnChunk ? null : [];
      const waitCb = callbacks.onWaitBackpressure || callbacks.waitForCredit;
      const guestMaxRespBytes =
        typeof cmd.guestMaxRespBytes === "number" && cmd.guestMaxRespBytes >= 0
          ? cmd.guestMaxRespBytes
          : maxRespBytes;
      while (rec.state === BRIDGE_ACTIVE) {
        const remaining = rec.maxRespBytes - rec.delivered;
        const probe = remaining <= 0;
        const maxView = probe ? 1 : Math.min(LIVE_BYOB_VIEW_MAX, remaining);
        let viewLen = maxView;
        if (hasByobPlan) {
          viewLen = callbacks.onByobPlan(cmd.bridgeId);
          if (viewLen < 0) {
            abortBridge(cmd.bridgeId);
            break;
          }
          while (viewLen === 0 && rec.state === BRIDGE_ACTIVE && !controller.signal.aborted) {
            if (waitCb) {
              await awaitWithAbort(waitCb(cmd.bridgeId), controller.signal);
            } else {
              await yieldMacrotaskWithAbort(controller.signal);
            }
            if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
              break;
            }
            viewLen = callbacks.onByobPlan(cmd.bridgeId);
            if (viewLen < 0) {
              abortBridge(cmd.bridgeId);
              break;
            }
            if (viewLen === 0 && waitCb && rec.state === BRIDGE_ACTIVE && !controller.signal.aborted) {
              await yieldMacrotaskWithAbort(controller.signal);
              if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
                break;
              }
              viewLen = callbacks.onByobPlan(cmd.bridgeId);
              if (viewLen < 0) {
                abortBridge(cmd.bridgeId);
                break;
              }
            }
          }
          if (viewLen < 0 || rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
            break;
          }
          if (viewLen > maxView) {
            viewLen = maxView;
          }
        }
        const buf = new ArrayBuffer(viewLen);
        const view = new Uint8Array(buf);
        const { value, done } = await reader.read(view);
        // Re-check ACTIVE immediately after await reader.read: aborted bridge must never publish.
        if (rec.state !== BRIDGE_ACTIVE) {
          await cancelBodyQuiet(reader);
          return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
        }
        if (probe) {
          if (!value || value.byteLength === 0) {
            if (done) {
              if (hasOnChunk) {
                const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), true);
                if (cr && cr.ok === false) {
                  abortBridge(cmd.bridgeId);
                  return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
                }
              }
              return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
            }
            // Empty non-final BYOB read during 1-byte end-of-body probe: notify broker to clear
            // the planned view and yield one macrotask before re-probing.
            if (hasOnChunk) {
              const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), false);
              if (cr && cr.ok === false) {
                abortBridge(cmd.bridgeId);
                await cancelBodyQuiet(reader);
                return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
              }
            }
            await yieldMacrotaskWithAbort(controller.signal);
            continue;
          }
          let errCode = "response_too_large";
          if (hasOnChunk && rec.maxRespBytes >= guestMaxRespBytes) {
            const probeBytes = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
            const cr = callbacks.onChunk(cmd.bridgeId, probeBytes, Boolean(done));
            if (cr && cr.ok === false && cr.code) {
              errCode = cr.code;
            }
          } else if (callbacks.onError) {
            callbacks.onError(cmd.bridgeId, "response_too_large");
          }
          abortBridge(cmd.bridgeId);
          await cancelBodyQuiet(reader);
          return { ok: false, result: "NetErrIndeterminate", code: errCode };
        }
        if (value && value.byteLength > 0) {
          if (value.byteLength > remaining || value.byteLength > viewLen) {
            abortBridge(cmd.bridgeId);
            await cancelBodyQuiet(reader);
            if (callbacks.onError) {
              callbacks.onError(cmd.bridgeId, "response_too_large");
            }
            return { ok: false, result: "NetErrIndeterminate", code: "response_too_large" };
          }
          const copy = new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
          rec.delivered += copy.byteLength;
          if (hasOnChunk) {
            const cr = callbacks.onChunk(cmd.bridgeId, copy, Boolean(done));
            if (cr && cr.ok === false) {
              abortBridge(cmd.bridgeId);
              await cancelBodyQuiet(reader);
              return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
            }
          } else {
            chunks.push(copy);
          }
        } else if (hasOnChunk) {
          const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), Boolean(done));
          if (cr && cr.ok === false) {
            abortBridge(cmd.bridgeId);
            await cancelBodyQuiet(reader);
            return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
          }
          if (!done) {
            // A non-conforming body can return empty non-final reads forever: yield one macrotask so
            // timers and abort signals still run between them.
            await yieldMacrotaskWithAbort(controller.signal);
          }
        }
        if (done) {
          return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
        }
      }
      await cancelBodyQuiet(reader);
      return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
    } catch (_err) {
      abortBridge(cmd.bridgeId);
      if (reader) {
        await cancelBodyQuiet(reader);
      } else if (response && response.body) {
        await cancelBodyQuiet(response.body);
      }
      if (callbacks.onError) {
        try {
          callbacks.onError(cmd.bridgeId, "read_failed");
        } catch (_e2) {
          // ignore secondary callback error during cleanup
        }
      }
      return { ok: false, result: "NetErrIndeterminate", code: "read_failed" };
    } finally {
      if (reader) {
        try {
          reader.releaseLock();
        } catch (_e) {
          // already released
        }
      }
      settleBridge(cmd.bridgeId);
    }
  }

  return {
    byobEnabled,
    bridges,
    buildBrowserEnv,
    executeFetchCmd,
    abortBridge,
    settleBridge,
  };
}

/**
 * Connect a compiled net_wasm.wasm guest instance directly to createNetBridge (Sections 8.1, 8.2).
 * Handles linear-memory allocation, resize-retry output marshalling, B1 dispatch, B9 streaming
 * callbacks, recv/poll/close/abort/settle/quarantine, and AbortController propagation.
 */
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
    if (bytes instanceof ArrayBuffer) {
      return new Uint8Array(bytes.slice(0));
    }
    if (ArrayBuffer.isView(bytes)) {
      return new Uint8Array(bytes.buffer.slice(bytes.byteOffset, bytes.byteOffset + bytes.byteLength));
    }
    if (bytes === null || bytes === undefined) {
      return new Uint8Array(0);
    }
    return TE.encode(String(bytes));
  }

  function freeBuf(buf) {
    if (buf && buf.ptr && buf.len > 0) {
      free(buf.ptr, buf.len);
    }
  }

  function allocTracked(ptrs, bytes) {
    const u8 = toByteSnapshot(bytes);
    if (u8.byteLength === 0) {
      return { ptr: 0, len: 0, bytes: u8 };
    }
    const ptr = alloc(u8.byteLength);
    if (!ptr) {
      throw new Error("alien_wasm_alloc failed");
    }
    const rec = { ptr, len: u8.byteLength, bytes: u8 };
    ptrs.push(rec);
    new Uint8Array(wasmExports.memory.buffer, ptr, u8.byteLength).set(u8);
    return rec;
  }

  function freeAll(ptrs) {
    for (let i = ptrs.length - 1; i >= 0; i--) {
      freeBuf(ptrs[i]);
    }
    ptrs.length = 0;
  }

  function callOutRaw(invokeFn, initCap = 4096) {
    let cap = Math.max(64, initCap);
    let outPtr = alloc(cap);
    if (!outPtr) {
      throw new Error("alien_wasm_alloc failed");
    }
    try {
      let rc = Number(invokeFn(outPtr, BigInt(cap)));
      if (rc <= -1000) {
        const needed = -(rc + 1000);
        free(outPtr, cap);
        outPtr = 0;
        cap = 0;
        outPtr = alloc(needed);
        if (!outPtr) {
          throw new Error("alien_wasm_alloc resize failed");
        }
        cap = needed;
        rc = Number(invokeFn(outPtr, BigInt(cap)));
      }
      const bytes = rc > 0 ? new Uint8Array(wasmExports.memory.buffer, outPtr, rc).slice() : new Uint8Array(0);
      return { rc, bytes };
    } finally {
      if (outPtr && cap > 0) {
        free(outPtr, cap);
      }
    }
  }

  function callOutBytes(invokeFn, initCap = 4096) {
    const { rc, bytes } = callOutRaw(invokeFn, initCap);
    if (rc < 0) {
      throw new Error(`net_wasm call failed rc=${rc}`);
    }
    return bytes;
  }

  function callOutJson(invokeFn, initCap = 4096) {
    return JSON.parse(TD.decode(callOutBytes(invokeFn, initCap)));
  }

  const bridge = createNetBridge(
    {
      isBridgeActive(bridgeId) {
        return Number(wasmExports.net_wasm_bridge_active(BigInt(bridgeId))) === 1;
      },
      onHeadBegin(bridgeId, status) {
        return callOutJson((p, c) => wasmExports.net_wasm_b9_head_begin(BigInt(bridgeId), BigInt(status), p, c));
      },
      onHeadField(bridgeId, name, val) {
        const ptrs = [];
        try {
          const nb = allocTracked(ptrs, name);
          const vb = allocTracked(ptrs, val);
          return callOutJson((p, c) =>
            wasmExports.net_wasm_b9_head_field(
              BigInt(bridgeId),
              nb.ptr,
              BigInt(nb.len),
              vb.ptr,
              BigInt(vb.len),
              p,
              c,
            ),
          );
        } finally {
          freeAll(ptrs);
        }
      },
      onHeadCommit(bridgeId, contentLen) {
        return callOutJson((p, c) =>
          wasmExports.net_wasm_b9_head_commit(BigInt(bridgeId), BigInt(contentLen), p, c),
        );
      },
      onByobPlan(bridgeId) {
        const v = Number(wasmExports.net_wasm_b9_byob_plan(BigInt(bridgeId)));
        if (v === 0 && options.onBackpressure) {
          options.onBackpressure(bridgeId);
        }
        return v;
      },
      onChunk(bridgeId, u8, done) {
        const ptrs = [];
        try {
          const cb = allocTracked(ptrs, u8);
          return callOutJson((p, c) =>
            wasmExports.net_wasm_b9_byob_chunk(
              BigInt(bridgeId),
              cb.ptr,
              BigInt(cb.len),
              BigInt(done ? 1 : 0),
              0n,
              p,
              c,
            ),
          );
        } finally {
          freeAll(ptrs);
        }
      },
      onFetchRejected(bridgeId) {
        return callOutJson((p, c) => wasmExports.net_wasm_b9_fetch_rejected(BigInt(bridgeId), p, c));
      },
      onError(bridgeId, code) {
        if (code === "read_failed") {
          callOutJson((p, c) => wasmExports.net_wasm_b9_byob_chunk(BigInt(bridgeId), 0, 0n, 0n, 1n, p, c));
        } else {
          wasmExports.net_wasm_abort(BigInt(bridgeId));
        }
      },
      onSettle(bridgeId) {
        wasmExports.net_wasm_settle(BigInt(bridgeId));
        if (options.onSettle) {
          options.onSettle(bridgeId);
        }
      },
      onWaitBackpressure: options.onWaitBackpressure,
    },
    options,
  );

  function boot(bootId = 1, nowMs = 1000, byobSupported = bridge.byobEnabled) {
    if (booted) {
      return Number(wasmExports.net_wasm_boot(BigInt(bootId), BigInt(nowMs), BigInt(byobSupported ? 1 : 0)));
    }
    if (typeof wasmExports.alien_lib_init === "function") {
      const initRc = Number(wasmExports.alien_lib_init());
      if (initRc !== 0) {
        throw new Error(`alien_lib_init failed rc=${initRc}`);
      }
    }
    const rc = Number(wasmExports.net_wasm_boot(BigInt(bootId), BigInt(nowMs), BigInt(byobSupported ? 1 : 0)));
    if (rc === 0) {
      booted = true;
    }
    return rc;
  }

  function setNow(nowMs) {
    return Number(wasmExports.net_wasm_set_now(BigInt(nowMs)));
  }

  function b1Dispatch(domId, domGen, slotId, rawUrl, method = "GET", body = null, nav = typeof navigator !== "undefined" ? navigator : null) {
    const env = buildBrowserEnv(rawUrl, nav);
    const hasBody = body !== null && body !== undefined;
    const bodySnap = hasBody ? toByteSnapshot(body) : new Uint8Array(0);
    const ptrs = [];
    try {
      const ub = allocTracked(ptrs, rawUrl);
      const mb = allocTracked(ptrs, method);
      const bb = hasBody ? allocTracked(ptrs, bodySnap) : { ptr: 0, len: 0 };
      const rb = allocTracked(ptrs, env.urlRoundtripHref);
      const res = callOutJson((p, c) =>
        wasmExports.net_wasm_b1_dispatch(
          BigInt(domId),
          BigInt(domGen),
          BigInt(slotId),
          ub.ptr,
          BigInt(ub.len),
          mb.ptr,
          BigInt(mb.len),
          bb.ptr,
          BigInt(bb.len),
          BigInt(hasBody ? 1 : 0),
          BigInt(env.swControllerNull ? 1 : 0),
          rb.ptr,
          BigInt(rb.len),
          p,
          c,
        ),
      );
      if (res.ok && res.bridgeId > 0) {
        pendingCmds.set(res.bridgeId, {
          bridgeId: res.bridgeId,
          url: res.url,
          method: res.method,
          hasBody: Boolean(res.hasBody),
          body: bodySnap,
          maxRespBytes: res.maxRespBytes,
          redirect: res.redirect,
          credentials: res.credentials,
          mode: res.mode,
          cache: res.cache,
          referrerPolicy: res.referrerPolicy,
          keepalive: Boolean(res.keepalive),
          consumed: false,
          aborted: false,
        });
        if (hasBody) {
          res.body = bodySnap.slice();
        }
      }
      return res;
    } finally {
      freeAll(ptrs);
    }
  }

  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = typeof navigator !== "undefined" ? navigator : null) {
    const bid = cmd ? cmd.bridgeId : null;
    if (typeof bid !== "number") {
      return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
    }
    const pending = pendingCmds.get(bid);
    if (!pending || pending.consumed || pending.aborted) {
      return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
    }
    pending.consumed = true;
    pendingCmds.delete(bid);
    if (Number(wasmExports.net_wasm_bridge_active(BigInt(pending.bridgeId))) !== 1) {
      wasmExports.net_wasm_settle(BigInt(pending.bridgeId));
      return { ok: false, result: "NetErrIndeterminate", code: "cancelled" };
    }
    const effMax =
      typeof maxRespBytes === "number" && maxRespBytes >= 0 && maxRespBytes < pending.maxRespBytes
        ? maxRespBytes
        : pending.maxRespBytes;
    const trustedCmd = {
      bridgeId: pending.bridgeId,
      url: pending.url,
      method: pending.method,
      hasBody: pending.hasBody,
      body: pending.hasBody ? pending.body.slice() : undefined,
      guestMaxRespBytes: pending.maxRespBytes,
      redirect: pending.redirect,
      credentials: pending.credentials,
      mode: pending.mode,
      cache: pending.cache,
      referrerPolicy: pending.referrerPolicy,
      keepalive: pending.keepalive,
    };
    return bridge.executeFetchCmd(trustedCmd, effMax, fetchImpl, nav);
  }

  function poll(domId, domGen, handle, handleGen) {
    return callOutJson((p, c) =>
      wasmExports.net_wasm_poll(BigInt(domId), BigInt(domGen), BigInt(handle), BigInt(handleGen), p, c),
    );
  }

  function recv(domId, domGen, handle, handleGen, maxBytes = 65536) {
    const { rc, bytes } = callOutRaw(
      (p, c) =>
        wasmExports.net_wasm_recv(
          BigInt(domId),
          BigInt(domGen),
          BigInt(handle),
          BigInt(handleGen),
          BigInt(maxBytes),
          p,
          c,
        ),
      Math.min(65536, Math.max(64, maxBytes)),
    );
    if (rc > 0) {
      return { ok: true, eof: false, code: "", bytes };
    }
    if (rc === 0) {
      return { ok: true, eof: false, code: "pending", bytes };
    }
    if (rc === -8) {
      return { ok: true, eof: true, code: "eof", bytes };
    }
    if (rc === -7) {
      return { ok: false, eof: false, code: "ERR_RECV", bytes };
    }
    if (rc === -5) {
      return { ok: false, eof: false, code: "ERR_NOT_BOOTED", bytes };
    }
    return { ok: false, eof: false, code: "ERR_ARG", bytes };
  }

  function close(domId, domGen, handle, handleGen) {
    const res = callOutJson((p, c) =>
      wasmExports.net_wasm_close(BigInt(domId), BigInt(domGen), BigInt(handle), BigInt(handleGen), p, c),
    );
    if (res.abortBridgeId && res.abortBridgeId > 0) {
      const bid = res.abortBridgeId;
      const pending = pendingCmds.get(bid);
      if (pending) {
        pending.aborted = true;
        pendingCmds.delete(bid);
        wasmExports.net_wasm_settle(BigInt(bid));
      } else {
        bridge.abortBridge(bid);
      }
    }
    return res;
  }

  function quarantine(reason = "host_quarantine") {
    const ptrs = [];
    try {
      let truncBytes;
      if (typeof reason === "string") {
        const buf = new Uint8Array(256);
        const { written } = TE.encodeInto(reason, buf);
        truncBytes = buf.subarray(0, written);
      } else {
        const rawBytes = toByteSnapshot(reason);
        truncBytes = rawBytes.byteLength > 256 ? rawBytes.subarray(0, 256) : rawBytes;
      }
      const rb = allocTracked(ptrs, truncBytes);
      const rc = Number(wasmExports.net_wasm_quarantine(rb.ptr, BigInt(rb.len)));
      if (rc === 0) {
        for (const [bid, pending] of pendingCmds.entries()) {
          pending.aborted = true;
          wasmExports.net_wasm_settle(BigInt(bid));
        }
        pendingCmds.clear();
        for (const bid of Array.from(bridge.bridges.keys())) {
          bridge.abortBridge(bid);
        }
      }
      return rc;
    } finally {
      freeAll(ptrs);
    }
  }

  function stats(domId, domGen) {
    return callOutJson((p, c) => wasmExports.net_wasm_stats(BigInt(domId), BigInt(domGen), p, c));
  }

  return {
    activeBridgeCount: () => bridge.bridges.size,
    boot,
    setNow,
    b1Dispatch,
    executeFetchCmd,
    poll,
    recv,
    close,
    quarantine,
    stats,
  };
}

// ---------------------------------------------------------------------------
// Wave anet-v3-4 Host-Bound V2 TabFetchTicket Browser Bridge (v3 Section 6.1)
// ---------------------------------------------------------------------------

const V2_SAFE_METHODS = new Set(["GET", "HEAD", "POST"]);
const V2_CT_ESSENCES = new Set([
  "application/x-www-form-urlencoded",
  "multipart/form-data",
  "text/plain",
]);
const V2_REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);
const V2_UNSAFE_HDR_RE = /[\x00-\x1f\x7f"():<>?@[\\\]\{\}]/;
const V2_LANG_HDR_RE = /^[0-9A-Za-z *,\-.;=]*$/;
const V2_HDR_SINGLE_MAX = 128;
const V2_HDR_AGG_MAX = 1024;
const V2_MAX_RESP_BYTES_DEFAULT = 2 * 1024 * 1024;
const V2_RESTRICTED_HDRS = new Set([
  "origin",
  "cookie",
  "cookie2",
  "authorization",
  "proxy-authorization",
  "host",
  "connection",
  "keep-alive",
  "transfer-encoding",
  "te",
  "upgrade",
  "referer",
  "set-cookie",
]);

/**
 * Unconditionally reject restricted headers (Origin, Cookie, Authorization, Proxy-*, Sec-*, etc.)
 * and non-{GET,HEAD,POST} methods even on same-host requests (v3 Section 6.1).
 */
export function checkV2RestrictedHeaders(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) {
    return { ok: false, code: "ERR_ARG", reason: "method_not_allowed" };
  }
  const entries = Array.isArray(headers)
    ? headers
    : headers && typeof headers.entries === "function"
      ? Array.from(headers.entries())
      : Object.entries(headers || {});
  for (const [rawName] of entries) {
    const name = String(rawName).trim().toLowerCase();
    if (!name || V2_RESTRICTED_HDRS.has(name) || name.startsWith("proxy-") || name.startsWith("sec-")) {
      return { ok: false, code: "ERR_RIGHTS", reason: "restricted_header" };
    }
  }
  return { ok: true };
}

/**
 * Bounded BYOB/chunk response body reader enforcing maxRespBytes on raw bytes without UTF-8 decode.
 * Cancels the underlying stream and fails closed on overflow or abort.
 */
async function readV2BodyBounded(response, maxRespBytes, rec, controller) {
  if (!response || response.body === null || response.body === undefined) {
    return { ok: true, bytes: new Uint8Array(0) };
  }
  let reader;
  let useByob = false;
  try {
    reader = response.body.getReader({ mode: "byob" });
    useByob = true;
  } catch (_err) {
    if (typeof response.body.getReader === "function") {
      reader = response.body.getReader();
    } else {
      return { ok: false, code: "read_failed" };
    }
  }
  const chunks = [];
  let total = 0;
  try {
    while (true) {
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        try { await reader.cancel(); } catch (_e) { /* ignore */ }
        return { ok: false, code: "cancelled" };
      }
      const rem = maxRespBytes - total;
      const pullSize = Math.min(65536, rem + 1);
      let step;
      if (useByob) {
        step = await reader.read(new Uint8Array(new ArrayBuffer(Math.max(1, pullSize))));
      } else {
        step = await reader.read();
      }
      if (step.done) {
        break;
      }
      const val = step.value;
      let u8;
      if (val instanceof Uint8Array) {
        u8 = new Uint8Array(val.buffer, val.byteOffset, val.byteLength);
      } else if (val instanceof ArrayBuffer) {
        u8 = new Uint8Array(val);
      } else if (ArrayBuffer.isView(val)) {
        u8 = new Uint8Array(val.buffer, val.byteOffset, val.byteLength);
      } else {
        try { await reader.cancel(); } catch (_e) { /* ignore */ }
        return { ok: false, code: "read_failed" };
      }
      if (u8.byteLength === 0) {
        continue;
      }
      if (total + u8.byteLength > maxRespBytes) {
        try { await reader.cancel(); } catch (_e) { /* ignore */ }
        return { ok: false, code: "ERR_LIMIT" };
      }
      const copy = new Uint8Array(u8.byteLength);
      copy.set(u8);
      chunks.push(copy);
      total += copy.byteLength;
    }
  } catch (_err) {
    try { await reader.cancel(); } catch (_e) { /* ignore */ }
    return { ok: false, code: rec.state !== BRIDGE_ACTIVE || controller.signal.aborted ? "cancelled" : "read_failed" };
  } finally {
    try { reader.releaseLock(); } catch (_e) { /* ignore */ }
  }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) {
    out.set(c, off);
    off += c.byteLength;
  }
  return { ok: true, bytes: out };
}

/**
 * Exact browser/cors.aln 4-header safelist + {GET, HEAD, POST} + <= 128 B single / <= 1,024 B agg
 * no-preflight predicate evaluated strictly against actual browser host_origin (v3 Section 6.1).
 */
export function checkV2NoPreflight(method, headers = []) {
  if (typeof method !== "string" || !V2_SAFE_METHODS.has(method)) {
    return { ok: false, code: "ERR_ARG", reason: "method_not_safelisted" };
  }
  const entries = Array.isArray(headers)
    ? headers
    : headers && typeof headers.entries === "function"
      ? Array.from(headers.entries())
      : Object.entries(headers || {});
  let aggBytes = 0;
  for (const [rawName, rawVal] of entries) {
    const name = String(rawName).trim().toLowerCase();
    const val = String(rawVal).trim();
    if (!name || val.length > V2_HDR_SINGLE_MAX) {
      return { ok: false, code: "ERR_ARG", reason: "header_too_large" };
    }
    if (name === "accept") {
      if (V2_UNSAFE_HDR_RE.test(val)) {
        return { ok: false, code: "ERR_ARG", reason: "unsafe_accept_header" };
      }
    } else if (name === "accept-language" || name === "content-language") {
      if (!V2_LANG_HDR_RE.test(val)) {
        return { ok: false, code: "ERR_ARG", reason: "unsafe_lang_header" };
      }
    } else if (name === "content-type") {
      if (V2_UNSAFE_HDR_RE.test(val)) {
        return { ok: false, code: "ERR_ARG", reason: "unsafe_content_type" };
      }
      const semi = val.indexOf(";");
      const essence = (semi < 0 ? val : val.slice(0, semi)).trim().toLowerCase();
      if (!V2_CT_ESSENCES.has(essence)) {
        return { ok: false, code: "ERR_ARG", reason: "content_type_not_safelisted" };
      }
    } else {
      return { ok: false, code: "ERR_ARG", reason: "header_not_safelisted" };
    }
    aggBytes += val.length;
    if (aggBytes > V2_HDR_AGG_MAX) {
      return { ok: false, code: "ERR_ARG", reason: "header_agg_exceeds_1024" };
    }
  }
  return { ok: true, aggBytes };
}

/**
 * Fail-closed V2 response check distinguishing redirect 3xx (301/302/303/307/308 or opaqueredirect)
 * from non-redirect 3xx (e.g. 304) and enforcing exposed ACAO readability (v3 Section 6.1).
 */
export function checkV2ResponseAcaoAnd3xx(status, responseType, tabOrigin, hostOrigin, acaoVal) {
  if (responseType === "opaqueredirect" || responseType === "opaque" || responseType === "error" || V2_REDIRECT_STATUSES.has(status)) {
    return { ok: false, code: "fetch_rejected" };
  }
  if (status >= 300 && status <= 399) {
    return { ok: false, code: "ERR_PROTO" };
  }
  if (status < 100 || status > 599) {
    return { ok: false, code: "fetch_rejected" };
  }
  if (tabOrigin !== hostOrigin) {
    const exposed = typeof acaoVal === "string" && acaoVal.length > 0;
    if (!exposed || (acaoVal !== "*" && acaoVal !== tabOrigin)) {
      return { ok: false, code: "ERR_PERM" };
    }
  }
  return { ok: true };
}

/**
 * Host-bound V2 TabFetchTicket browser bridge (v3 Section 6.1).
 * Captures host-authenticated (authSlot, authGen, tabSlot, tabGen, navTokenStr, hostOrigin, tabOrigin)
 * inside JS closure scope so guest Wasm code can never forge or override credentials.
 * Requires a pre-fetch Wasm admission/ACTIVE check (options.wasmAdmitFn), BYOB + ServiceWorker-clean
 * environment checks, normalized Request preflight/restricted-header checks, unconditional fetch()
 * security locks (credentials:"omit", redirect:"error", referrerPolicy:"no-referrer", mode:"cors",
 * cache:"no-store", keepalive:false), bounded BYOB raw-byte body reading, and wasmDeliverFn
 * (JS -> Wasm wasm_ipc_deliver_gen_prov) as the single commit owner.
 */
export function createV2TabFetchBridge(hostBinding, wasmDeliverFn, options = {}) {
  if (!hostBinding || typeof hostBinding !== "object") {
    throw new TypeError("createV2TabFetchBridge requires hostBinding");
  }
  if (typeof wasmDeliverFn !== "function") {
    throw new TypeError("createV2TabFetchBridge requires wasmDeliverFn (wasm_ipc_deliver_gen_prov)");
  }
  const wasmAdmitFn = options.wasmAdmitFn || hostBinding.wasmAdmitFn;
  const authSlot = String(hostBinding.authSlot || "");
  const authGen = Number(hostBinding.authGen || 0);
  const tabSlot = String(hostBinding.tabSlot || "");
  const tabGen = Number(hostBinding.tabGen || 0);
  const navTokenStr = String(hostBinding.navTokenStr || "");
  const hostOrigin = String(hostBinding.hostOrigin || "");
  const tabOrigin = String(hostBinding.tabOrigin || "");
  const allowHostOrigin = Boolean(hostBinding.allowHostOrigin === true);
  const activeTickets = new Map();

  function ownerKey(dispatchId) {
    return `${authSlot}#${authGen}#${tabSlot}#${tabGen}#${dispatchId}`;
  }

  function cancelTicket(dispatchId) {
    const rec = activeTickets.get(ownerKey(dispatchId));
    if (!rec || rec.state !== BRIDGE_ACTIVE) {
      return false;
    }
    rec.state = BRIDGE_ABORTING;
    try {
      rec.controller.abort();
    } catch (_err) {
      // best-effort abort
    }
    return true;
  }

  function teardownTabGen() {
    for (const rec of activeTickets.values()) {
      rec.state = BRIDGE_ABORTING;
      try {
        rec.controller.abort();
      } catch (_err) {
        // best-effort abort
      }
    }
    activeTickets.clear();
  }

  async function executeV2Ticket(
    req,
    fetchImpl = globalThis.fetch,
    nav = typeof navigator !== "undefined" ? navigator : null,
  ) {
    const dispatchId = Number(req && req.dispatchId);
    if (!Number.isSafeInteger(dispatchId) || dispatchId < 1 || dispatchId > 4503599627370495) {
      return { ok: false, code: "ERR_ARG" };
    }
    if (!checkByobSupport()) {
      return { ok: false, code: "ERR_NOSYS" };
    }
    const rawUrlStr = String((req && req.url) || "");
    let parsedUrl;
    try {
      parsedUrl = new URL(rawUrlStr);
    } catch (_err) {
      return { ok: false, code: "ERR_ARG" };
    }
    if (parsedUrl.protocol !== "https:" || parsedUrl.username || parsedUrl.password || parsedUrl.hash) {
      return { ok: false, code: "ERR_RIGHTS" };
    }
    const envCheck = checkBrowserEnvSync(rawUrlStr, nav);
    if (!envCheck.ok) {
      return { ok: false, code: envCheck.code };
    }
    const targetOrigin = parsedUrl.origin;
    if (targetOrigin === hostOrigin && !allowHostOrigin) {
      return { ok: false, code: "ERR_PERM" };
    }
    const method = String(req.method || "GET");
    const rawHeaders = req.headers || [];
    const maxRespBytes =
      typeof req.maxRespBytes === "number" && Number.isSafeInteger(req.maxRespBytes) && req.maxRespBytes > 0
        ? Math.min(req.maxRespBytes, V2_MAX_RESP_BYTES_DEFAULT)
        : V2_MAX_RESP_BYTES_DEFAULT;
    // Check restricted headers BEFORE and AFTER Request normalization (unconditional even on same-host).
    const preRestr = checkV2RestrictedHeaders(method, rawHeaders);
    if (!preRestr.ok) {
      return { ok: false, code: preRestr.code };
    }
    const key = ownerKey(dispatchId);
    if (activeTickets.has(key)) {
      return { ok: false, code: "ERR_EXIST" };
    }
    const controller = new AbortController();
    // Unconditional fetch() security locks: ignore all guest-supplied fetch init fields.
    const init = {
      method,
      headers: rawHeaders,
      signal: controller.signal,
      credentials: "omit",
      redirect: "error",
      referrerPolicy: "no-referrer",
      mode: "cors",
      cache: "no-store",
      keepalive: false,
    };
    if (method === "POST" && req.body !== undefined && req.body !== null) {
      const norm = normalizeStagedBody(req.body);
      if (!norm.ok) {
        return { ok: false, code: norm.code };
      }
      init.body = norm.buffer;
    }
    let request;
    try {
      request = new Request(parsedUrl.href, init);
    } catch (_err) {
      return { ok: false, code: "ERR_ARG" };
    }
    // Validate on the final normalized Request (catches combined duplicate headers > 128 B).
    const normRestr = checkV2RestrictedHeaders(request.method, request.headers);
    if (!normRestr.ok) {
      return { ok: false, code: normRestr.code };
    }
    if (targetOrigin !== hostOrigin) {
      const np = checkV2NoPreflight(request.method, request.headers);
      if (!np.ok) {
        return { ok: false, code: np.code };
      }
    }
    // Require Wasm admission / ACTIVE receipt verification BEFORE firing fetchImpl (zero unadmitted egress).
    if (typeof wasmAdmitFn !== "function") {
      return { ok: false, code: "ERR_NOSYS" };
    }
    const admitRes = wasmAdmitFn({
      authSlot,
      authGen,
      tabSlot,
      tabGen,
      navTokenStr,
      tabOrigin,
      dispatchId,
      url: parsedUrl.href,
      method: request.method,
      headers: Array.from(request.headers.entries()),
    });
    if (!admitRes || admitRes.ok !== true) {
      return { ok: false, code: (admitRes && admitRes.code) || "ERR_PERM" };
    }
    const rec = { key, dispatchId, controller, state: BRIDGE_ACTIVE };
    activeTickets.set(key, rec);
    try {
      let response;
      try {
        response = await fetchImpl(request);
      } catch (_err) {
        return { ok: false, code: rec.state !== BRIDGE_ACTIVE ? "cancelled" : "fetch_rejected" };
      }
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        return { ok: false, code: "cancelled" };
      }
      const acaoVal = response.headers ? response.headers.get("access-control-allow-origin") : null;
      const respCheck = checkV2ResponseAcaoAnd3xx(
        response.status,
        response.type || "cors",
        tabOrigin,
        hostOrigin,
        acaoVal,
      );
      if (!respCheck.ok) {
        if (response && response.body && typeof response.body.cancel === "function") {
          try { await response.body.cancel(); } catch (_e) { /* ignore */ }
        }
        return { ok: false, code: respCheck.code };
      }
      const bodyStep = method === "HEAD"
        ? { ok: true, bytes: new Uint8Array(0) }
        : await readV2BodyBounded(response, maxRespBytes, rec, controller);
      if (!bodyStep.ok) {
        return { ok: false, code: bodyStep.code };
      }
      if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
        return { ok: false, code: "cancelled" };
      }
      const acaoExposed = typeof acaoVal === "string" && acaoVal.length > 0;
      const commitRes = wasmDeliverFn({
        authSlot,
        authGen,
        tabSlot,
        tabGen,
        navTokenStr,
        dispatchId,
        status: response.status,
        acaoExposed,
        acaoVal: acaoExposed ? acaoVal : "",
        bodyBytes: bodyStep.bytes,
      });
      if (!commitRes || commitRes.ok !== true) {
        return { ok: false, code: (commitRes && commitRes.code) || "ERR_PERM" };
      }
      return { ok: true, code: "delivered", status: response.status, bodyBytes: bodyStep.bytes };
    } finally {
      rec.state = BRIDGE_RETIRED;
      activeTickets.delete(key);
      if (options.onSettle) {
        options.onSettle(dispatchId);
      }
    }
  }

  return {
    activeCount: () => activeTickets.size,
    executeV2Ticket,
    cancelTicket,
    teardownTabGen,
  };
}

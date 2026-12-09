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
      while (rec.state === BRIDGE_ACTIVE) {
        const remaining = rec.maxRespBytes - rec.delivered;
        const probe = remaining <= 0;
        let viewLen = probe ? 1 : Math.min(LIVE_BYOB_VIEW_MAX, remaining);
        if (hasByobPlan) {
          viewLen = callbacks.onByobPlan(cmd.bridgeId);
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
            if (viewLen === 0 && waitCb && rec.state === BRIDGE_ACTIVE && !controller.signal.aborted) {
              await yieldMacrotaskWithAbort(controller.signal);
              if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
                break;
              }
              viewLen = callbacks.onByobPlan(cmd.bridgeId);
            }
          }
          if (rec.state !== BRIDGE_ACTIVE || controller.signal.aborted) {
            break;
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
          if (done && (!value || value.byteLength === 0)) {
            if (hasOnChunk) {
              const cr = callbacks.onChunk(cmd.bridgeId, new Uint8Array(0), true);
              if (cr && cr.ok === false) {
                abortBridge(cmd.bridgeId);
                return { ok: false, result: "NetErrIndeterminate", code: cr.code || "read_failed" };
              }
            }
            return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
          }
          let errCode = "response_too_large";
          if (hasOnChunk) {
            const probeBytes =
              value && value.byteLength > 0
                ? new Uint8Array(value.buffer, value.byteOffset, value.byteLength)
                : new Uint8Array(0);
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

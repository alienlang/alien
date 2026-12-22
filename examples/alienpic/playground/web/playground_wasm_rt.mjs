// examples/alienpic/playground/web/playground_wasm_rt.mjs
// Shared fail-closed Wasm32 host runtime, Trusted Types bridge, and Worker harness.

const TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const ALLOWED_WORKERS = new Set(["playground_wh_worker.mjs", "playground_ml_worker.mjs", "playground_llm_worker.mjs"]);
let workerPolicy = null, ssrPolicy = null;

/** Base64 encode Uint8Array safely without stack overflow on large buffers. */
export function bytesToBase64(bytes) {
  if (!bytes || bytes.length === 0) return "";
  if (typeof Buffer !== "undefined") return Buffer.from(bytes).toString("base64");
  let bin = "";
  for (let i = 0; i < bytes.length; i += 8192) bin += String.fromCharCode(...bytes.subarray(i, i + 8192));
  return btoa(bin);
}

/** Base64 decode string into Uint8Array. */
export function base64ToBytes(b64) {
  if (!b64) return new Uint8Array(0);
  if (typeof Buffer !== "undefined") return new Uint8Array(Buffer.from(b64, "base64"));
  const bin = atob(b64), out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

/** Validate an unsigned 32-bit Wasm linear memory region [ptr, ptr + len) strictly in bounds. */
export function assertWasmRegion(memory, ptr, len, label = "wasm") {
  if (!memory || !(memory.buffer instanceof ArrayBuffer)) throw new Error(`Wasm memory invalid (${label})`);
  const memLen = memory.buffer.byteLength;
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0 || ptr > 0xffffffff) {
    throw new Error(`Wasm pointer out of bounds (${label}): ptr=${ptr}`);
  }
  if (typeof len !== "number" || !Number.isInteger(len) || len < 0 || ptr + len > 0xffffffff || ptr + len > memLen) {
    throw new Error(`Wasm region out of bounds (${label}): ptr=${ptr} len=${len} mem=${memLen}`);
  }
}

/** Reject overlapping [p1, p1 + l1) and [p2, p2 + l2) regions in Wasm linear memory. */
export function assertDisjointRegions(p1, l1, p2, l2, label = "wasm") {
  if (l1 > 0 && l2 > 0 && p1 + l1 > p2 && p2 + l2 > p1) {
    throw new Error(`Wasm overlapping regions (${label}): [${p1}..${p1 + l1}) vs [${p2}..${p2 + l2})`);
  }
}

/** Safely read a bounded NUL-terminated UTF-8 error string from Wasm linear memory. */
export function readWasmCString(memory, ptr, maxBytes = 4096) {
  if (!memory || !(memory.buffer instanceof ArrayBuffer)) return "";
  const memLen = memory.buffer.byteLength;
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0 || ptr >= memLen) return "";
  const mem = new Uint8Array(memory.buffer), limit = Math.min(memLen, ptr + maxBytes);
  let q = ptr;
  while (q < limit && mem[q] !== 0) q++;
  try { return TD.decode(mem.subarray(ptr, q)).trim(); } catch { return ""; } // diagnostics only: never mask the trap
}

/** Compile a WebAssembly.Module from raw bytes, ArrayBuffer, or return an existing Module. */
export async function compileWasmModule(source) {
  if (source instanceof WebAssembly.Module) return source;
  if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) return WebAssembly.compile(source);
  throw new Error("Invalid Wasm module source");
}

/** Load and instantiate a stateless Wasm caller inside an ES-module Web Worker. */
export async function initWorkerWasmCaller(msg, defaultUrl, opts) {
  const wm = msg.wasmModule, wb = msg.wasmBytes, wu = msg.wasmUrl;
  let mod;
  if (wm instanceof WebAssembly.Module) mod = wm;
  else if (wb) mod = await compileWasmModule(wb);
  else {
    const resp = await fetch(wu || defaultUrl);
    if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching ${opts.label} wasm`);
    mod = await compileWasmModule(await resp.arrayBuffer());
  }
  return createStatelessWasmCaller({ module: mod, ...opts });
}

/** Extract transferred or byte-view payload from a Worker message. */
export function rawTransferBytes(m) {
  const tb = m.transferBuf;
  if (tb instanceof ArrayBuffer) return new Uint8Array(tb);
  const mb = m.bytes;
  return mb instanceof Uint8Array ? mb : new Uint8Array(mb || 0);
}

/** Attach a uniform error-isolated self.onmessage loop for Playground ES-module Web Workers. */
export function attachWorkerLoop(handler, errExtra = () => ({})) {
  self.onmessage = async (ev) => {
    const msg = ev.data || {};
    try { self.postMessage(await handler(msg)); }
    catch (e) { self.postMessage({ id: msg.id, type: msg.type, ok: false, error: String(e?.message || e), ms: 0, ...errExtra(msg) }); }
  };
}

function validateWorkerHref(urlStr, expectedBaseUrl) {
  const base = new URL(String(expectedBaseUrl || "")), u = new URL(String(urlStr || ""), base);
  if (u.protocol !== "https:" && u.protocol !== "http:" && u.protocol !== "file:") throw new Error(`Worker protocol rejected: ${u.protocol}`);
  if (u.protocol !== base.protocol || u.origin !== base.origin) throw new Error(`Worker origin mismatch rejected: ${u.origin}`);
  if (u.username !== "" || u.password !== "") throw new Error(`Worker URL credentials rejected: ${u.href}`);
  if (u.search !== "" || u.hash !== "") throw new Error(`Worker URL query/hash rejected: ${u.href}`);
  const baseDir = new URL("./", base).pathname;
  const fileName = u.pathname.startsWith(baseDir) ? u.pathname.slice(baseDir.length) : "";
  if (!ALLOWED_WORKERS.has(fileName)) throw new Error(`Unauthorized worker script rejected: ${u.pathname}`);
  return u;
}

/** Resolve and validate one of the 3 allowlisted same-directory Playground Worker URLs (Trusted Types safe). */
export function createTrustedWorkerUrl(relPath, baseUrl) {
  const u = validateWorkerHref(relPath, baseUrl);
  if (!workerPolicy && typeof globalThis !== "undefined" && globalThis.trustedTypes?.createPolicy) {
    workerPolicy = globalThis.trustedTypes.createPolicy("alien-pg-worker", {
      createScriptURL: (urlStr, bUrl) => validateWorkerHref(urlStr, bUrl).href,
    });
  }
  return workerPolicy ? workerPolicy.createScriptURL(u.href, String(baseUrl || "")) : u;
}

/** Assign HTML into a strictly sandbox="" SSR preview iframe using the pinned Trusted Types policy. */
export function assignTrustedSsrSrcdoc(frameEl, htmlStr) {
  if (!frameEl || typeof frameEl.getAttribute !== "function" || frameEl.getAttribute("sandbox") !== ""
      || (frameEl.tagName && String(frameEl.tagName).toUpperCase() !== "IFRAME")) {
    throw new Error("Refused to assign SSR srcdoc into non-sandboxed frame");
  }
  const s = String(htmlStr || "");
  if (!s.startsWith("<!doctype html>")) throw new Error("SSR TrustedHTML must start with <!doctype html>");
  if (!ssrPolicy && typeof globalThis !== "undefined" && globalThis.trustedTypes?.createPolicy) {
    ssrPolicy = globalThis.trustedTypes.createPolicy("alien-pg-ssr", {
      createHTML: (h) => {
        const str = String(h || "");
        if (!str.startsWith("<!doctype html>")) throw new Error("SSR TrustedHTML must start with <!doctype html>");
        return str;
      },
    });
  }
  frameEl.srcdoc = ssrPolicy ? ssrPolicy.createHTML(s) : s;
}

/** Create a fail-closed stateless Wasm32 caller with bounds/overlap checks and trap/OOM recycling. */
export function createStatelessWasmCaller({
  module, imports = {}, maxLinearBytes = 24 << 20, largePayloadBytes = 262144,
  largePayloadThreshold = 8 << 20, maxResizeBytes = 16 << 20, label = "wasm", instantiate = null,
} = {}) {
  if (!(module instanceof WebAssembly.Module) && typeof instantiate !== "function") {
    throw new Error(`createStatelessWasmCaller(${label}): WebAssembly.Module required`);
  }
  let exp = null, recycleCount = 0;
  function makeExports() {
    const inst = typeof instantiate === "function" ? instantiate(module, imports) : new WebAssembly.Instance(module, imports);
    const e = inst?.exports || inst;
    if (!e || !e.memory || typeof e.alien_wasm_alloc !== "function" || typeof e.alien_wasm_free !== "function") {
      throw new Error(`${label}: missing required memory / alien_wasm_alloc / alien_wasm_free exports`);
    }
    return e;
  }
  const recycle = () => { exp = null; exp = makeExports(); recycleCount++; return exp; };
  exp = makeExports();

  function callBytes(fnName, inBytes = null, { initCap = 65536, hasErrSentinel = false, treatZeroAsError = false } = {}) {
    if (!Number.isInteger(initCap) || initCap <= 0 || initCap > maxResizeBytes) throw new Error(`${label}.${fnName}: invalid initCap=${initCap}`);
    const hasIn = inBytes !== null && inBytes !== undefined, inLen = hasIn ? inBytes.length : 0;
    if (!exp || exp.memory.buffer.byteLength >= maxLinearBytes || (hasIn && inLen >= largePayloadBytes && exp.memory.buffer.byteLength >= largePayloadThreshold)) recycle();
    const cur = exp, { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    if (typeof cur[fnName] !== "function") throw new Error(`${label}: missing Wasm export ${fnName}`);
    let inPtr = 0, outPtr = 0, cap = initCap, needRecycle = true;
    const inAlloc = hasIn ? Math.max(1, inLen) : 0;
    try {
      if (hasIn) {
        inPtr = alloc(inAlloc);
        assertWasmRegion(memory, inPtr, inAlloc, `${label}.${fnName}.in`);
        if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
      }
      outPtr = alloc(cap);
      assertWasmRegion(memory, outPtr, cap, `${label}.${fnName}.out`);
      if (hasIn) assertDisjointRegions(inPtr, inAlloc, outPtr, cap, `${label}.${fnName}`);
      const invoke = () => Number(hasIn ? cur[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap)) : cur[fnName](outPtr, BigInt(cap)));
      let rc = invoke();
      if (hasErrSentinel ? (rc <= -2 && rc > -1000000) : (rc <= -2)) {
        const nextCap = -rc - 1;
        if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > maxResizeBytes) throw new Error(`${label}.${fnName}: invalid resize cap=${nextCap}`);
        free(outPtr, cap); outPtr = 0; cap = nextCap; outPtr = alloc(cap);
        assertWasmRegion(memory, outPtr, cap, `${label}.${fnName}.resize`);
        if (hasIn) assertDisjointRegions(inPtr, inAlloc, outPtr, cap, `${label}.${fnName}.resize`);
        rc = invoke();
      }
      if (rc > 0 || (rc === 0 && !treatZeroAsError)) {
        if (!Number.isSafeInteger(rc) || rc > cap) throw new Error(`${label}.${fnName}: output length out of bounds rc=${rc} cap=${cap}`);
        assertWasmRegion(memory, outPtr, rc, `${label}.${fnName}.ret`);
        needRecycle = false;
        return { ok: true, rc, bytes: new Uint8Array(memory.buffer, outPtr, rc).slice(), error: "" };
      }
      if (hasErrSentinel && rc <= -1000000) {
        const n = -rc - 1000000;
        if (Number.isSafeInteger(n) && n >= 0 && n <= cap) {
          assertWasmRegion(memory, outPtr, n, `${label}.${fnName}.err`);
          needRecycle = false;
          return { ok: false, rc, bytes: new Uint8Array(memory.buffer, outPtr, n).slice(), error: "" };
        }
      }
      const cstr = typeof cur.alien_last_error === "function" ? readWasmCString(memory, cur.alien_last_error()) : "";
      return { ok: false, rc, bytes: new Uint8Array(0), error: cstr || `${fnName} failed (rc=${rc})` };
    } finally {
      if (!needRecycle) { try { if (inPtr) free(inPtr, inAlloc); if (outPtr) free(outPtr, cap); } catch { needRecycle = true; } }
      if (needRecycle || (exp && exp.memory.buffer.byteLength >= maxLinearBytes)) recycle();
    }
  }

  function callJson(fnName, inBytes, { initCap = 524288 } = {}) {
    const r = callBytes(fnName, inBytes, { initCap, hasErrSentinel: false, treatZeroAsError: true });
    if (!r.ok) return { ok: false, error: r.error || `${fnName} failed (rc=${r.rc})` };
    try { return JSON.parse(TD.decode(r.bytes)); } catch (e) { recycle(); throw e; }
  }

  return {
    callBytes, callJson, recycle,
    hasExport: (fnName) => Boolean(exp && typeof exp[fnName] === "function"),
    getStats: () => ({ recycleCount, memoryBytes: exp?.memory ? exp.memory.buffer.byteLength : 0 }),
  };
}

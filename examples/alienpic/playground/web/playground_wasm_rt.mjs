// examples/alienpic/playground/web/playground_wasm_rt.mjs
// Shared fail-closed Wasm32 host runtime & Trusted Types bridge for AlienPic Playground.
// Enforces unsigned in-bounds non-overlapping pointer validation on every Wasm call,
// bounded resize limits, fail-closed trap/OOM instance recycling, and CSP-pinned Trusted Types.

const TD = new TextDecoder();
const ALLOWED_WORKER_FILES = new Set([
  "playground_wh_worker.mjs",
  "playground_ml_worker.mjs",
  "playground_llm_worker.mjs",
]);

let workerPolicy = null;
let ssrPolicy = null;

/** Validate an unsigned 32-bit Wasm linear memory region [ptr, ptr + len) strictly in bounds. */
export function assertWasmRegion(memory, ptr, len, label = "wasm") {
  if (!memory || !(memory.buffer instanceof ArrayBuffer)) {
    throw new Error(`Wasm memory invalid (${label})`);
  }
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
  if (l1 <= 0 || l2 <= 0) return;
  if (p1 + l1 > p2 && p2 + l2 > p1) {
    throw new Error(`Wasm overlapping regions (${label}): [${p1}..${p1 + l1}) vs [${p2}..${p2 + l2})`);
  }
}

/** Safely read a bounded NUL-terminated UTF-8 error string from Wasm linear memory. */
export function readWasmCString(memory, ptr, maxBytes = 4096) {
  if (!memory || !(memory.buffer instanceof ArrayBuffer)) return "";
  const memLen = memory.buffer.byteLength;
  if (typeof ptr !== "number" || !Number.isInteger(ptr) || ptr <= 0 || ptr >= memLen) return "";
  const mem = new Uint8Array(memory.buffer);
  const limit = Math.min(memLen, ptr + maxBytes);
  let q = ptr;
  while (q < limit && mem[q] !== 0) q++;
  return TD.decode(mem.subarray(ptr, q)).trim();
}

/** Compile a WebAssembly.Module from raw bytes, ArrayBuffer, or return an existing Module. */
export async function compileWasmModule(source) {
  if (source instanceof WebAssembly.Module) return source;
  if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) {
    return WebAssembly.compile(source);
  }
  throw new Error("Invalid Wasm module source");
}

function validateWorkerHref(urlStr, expectedBaseUrl) {
  const base = new URL(String(expectedBaseUrl || ""));
  const u = new URL(String(urlStr || ""), base);
  if (u.protocol !== "https:" && u.protocol !== "http:" && u.protocol !== "file:") {
    throw new Error(`Worker protocol rejected: ${u.protocol}`);
  }
  if (u.protocol !== base.protocol || u.origin !== base.origin) {
    throw new Error(`Worker origin mismatch rejected: ${u.origin}`);
  }
  if (u.username !== "" || u.password !== "") {
    throw new Error(`Worker URL credentials rejected: ${u.href}`);
  }
  if (u.search !== "" || u.hash !== "") {
    throw new Error(`Worker URL query/hash rejected: ${u.href}`);
  }
  const baseDir = new URL("./", base).pathname;
  const fileName = u.pathname.startsWith(baseDir) ? u.pathname.slice(baseDir.length) : "";
  if (!ALLOWED_WORKER_FILES.has(fileName)) {
    throw new Error(`Unauthorized worker script rejected: ${u.pathname}`);
  }
  return u;
}

function resolveWorkerPolicy() {
  if (workerPolicy) return workerPolicy;
  if (typeof globalThis !== "undefined" && globalThis.trustedTypes && typeof globalThis.trustedTypes.createPolicy === "function") {
    workerPolicy = globalThis.trustedTypes.createPolicy("alien-pg-worker", {
      createScriptURL: (urlStr, baseUrl) => validateWorkerHref(urlStr, baseUrl).href,
    });
  }
  return workerPolicy;
}

function resolveSsrPolicy() {
  if (ssrPolicy) return ssrPolicy;
  if (typeof globalThis !== "undefined" && globalThis.trustedTypes && typeof globalThis.trustedTypes.createPolicy === "function") {
    ssrPolicy = globalThis.trustedTypes.createPolicy("alien-pg-ssr", {
      createHTML: (htmlStr) => {
        const s = String(htmlStr || "");
        if (!s.startsWith("<!doctype html>")) {
          throw new Error("SSR TrustedHTML must start with <!doctype html>");
        }
        return s;
      },
    });
  }
  return ssrPolicy;
}

/** Resolve and validate one of the 3 allowlisted same-directory Playground Worker URLs (Trusted Types safe). */
export function createTrustedWorkerUrl(relPath, baseUrl) {
  const u = validateWorkerHref(relPath, baseUrl);
  const pol = resolveWorkerPolicy();
  return pol ? pol.createScriptURL(u.href, String(baseUrl || "")) : u;
}

/** Assign HTML into a strictly sandbox="" SSR preview iframe using the pinned Trusted Types policy. */
export function assignTrustedSsrSrcdoc(frameEl, htmlStr) {
  if (!frameEl || typeof frameEl.getAttribute !== "function" || frameEl.getAttribute("sandbox") !== ""
      || (frameEl.tagName && String(frameEl.tagName).toUpperCase() !== "IFRAME")) {
    throw new Error("Refused to assign SSR srcdoc into non-sandboxed frame");
  }
  const s = String(htmlStr || "");
  if (!s.startsWith("<!doctype html>")) {
    throw new Error("SSR TrustedHTML must start with <!doctype html>");
  }
  const pol = resolveSsrPolicy();
  frameEl.srcdoc = pol ? pol.createHTML(s) : s;
}

/**
 * Create a fail-closed stateless Wasm32 caller with cached WebAssembly.Module,
 * strict unsigned pointer/bounds/overlap checks, resize caps, and automatic
 * instance recycling on any trap, alloc/resize OOM, error, or memory threshold.
 */
export function createStatelessWasmCaller({
  module,
  imports = {},
  maxLinearBytes = 24 * 1024 * 1024,
  largePayloadBytes = 262144,
  largePayloadThreshold = 8 * 1024 * 1024,
  maxResizeBytes = 16 * 1024 * 1024,
  label = "wasm",
  instantiate = null,
} = {}) {
  if (!(module instanceof WebAssembly.Module) && typeof instantiate !== "function") {
    throw new Error(`createStatelessWasmCaller(${label}): WebAssembly.Module required`);
  }
  let exp = null;
  let recycleCount = 0;

  function makeExports() {
    const inst = typeof instantiate === "function"
      ? instantiate(module, imports)
      : new WebAssembly.Instance(module, imports);
    const e = inst && inst.exports ? inst.exports : inst;
    if (!e || !e.memory || typeof e.alien_wasm_alloc !== "function" || typeof e.alien_wasm_free !== "function") {
      throw new Error(`${label}: missing required memory / alien_wasm_alloc / alien_wasm_free exports`);
    }
    return e;
  }

  function recycle() {
    exp = null;
    exp = makeExports();
    recycleCount++;
    return exp;
  }

  function ensureReady(force = false) {
    if (force || !exp || exp.memory.buffer.byteLength >= maxLinearBytes) {
      recycle();
    }
    return exp;
  }

  // Instantiate eagerly so ABI checks fail fast on startup.
  exp = makeExports();

  function callBytes(fnName, inBytes = null, {
    initCap = 65536,
    hasErrSentinel = false,
    treatZeroAsError = false,
  } = {}) {
    if (!Number.isInteger(initCap) || initCap <= 0 || initCap > maxResizeBytes) {
      throw new Error(`${label}.${fnName}: invalid initCap=${initCap}`);
    }
    const hasIn = inBytes !== null && inBytes !== undefined;
    const inLen = hasIn ? inBytes.length : 0;
    ensureReady(hasIn && inLen >= largePayloadBytes && exp && exp.memory.buffer.byteLength >= largePayloadThreshold);
    const cur = exp;
    const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    if (typeof cur[fnName] !== "function") {
      throw new Error(`${label}: missing Wasm export ${fnName}`);
    }
    let inPtr = 0;
    const inAlloc = hasIn ? Math.max(1, inLen) : 0;
    let outPtr = 0;
    let cap = initCap;
    let needRecycle = true;
    try {
      if (hasIn) {
        inPtr = alloc(inAlloc);
        assertWasmRegion(memory, inPtr, inAlloc, `${label}.${fnName}.in`);
        if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
      }
      outPtr = alloc(cap);
      assertWasmRegion(memory, outPtr, cap, `${label}.${fnName}.out`);
      if (hasIn) assertDisjointRegions(inPtr, inAlloc, outPtr, cap, `${label}.${fnName}`);

      let rc = Number(hasIn
        ? cur[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap))
        : cur[fnName](outPtr, BigInt(cap)));
      const needsResize = hasErrSentinel ? (rc <= -2 && rc > -1000000) : (rc <= -2);
      if (needsResize) {
        const nextCap = -rc - 1;
        if (!Number.isSafeInteger(nextCap) || nextCap <= cap || nextCap > maxResizeBytes) {
          throw new Error(`${label}.${fnName}: invalid resize cap=${nextCap}`);
        }
        free(outPtr, cap);
        outPtr = 0;
        cap = nextCap;
        outPtr = alloc(cap);
        assertWasmRegion(memory, outPtr, cap, `${label}.${fnName}.resize`);
        if (hasIn) assertDisjointRegions(inPtr, inAlloc, outPtr, cap, `${label}.${fnName}.resize`);
        rc = Number(hasIn
          ? cur[fnName](inPtr, BigInt(inLen), outPtr, BigInt(cap))
          : cur[fnName](outPtr, BigInt(cap)));
      }
      if (rc > 0 || (rc === 0 && !treatZeroAsError)) {
        if (!Number.isSafeInteger(rc) || rc > cap) {
          throw new Error(`${label}.${fnName}: output length out of bounds rc=${rc} cap=${cap}`);
        }
        assertWasmRegion(memory, outPtr, rc, `${label}.${fnName}.ret`);
        const bytes = new Uint8Array(memory.buffer, outPtr, rc).slice();
        needRecycle = false;
        return { ok: true, rc, bytes, error: "" };
      }
      if (hasErrSentinel && rc <= -1000000) {
        const n = -rc - 1000000;
        if (Number.isSafeInteger(n) && n >= 0 && n <= cap) {
          assertWasmRegion(memory, outPtr, n, `${label}.${fnName}.err`);
          const bytes = new Uint8Array(memory.buffer, outPtr, n).slice();
          needRecycle = false;
          return { ok: false, rc, bytes, error: "" };
        }
      }
      let errMsg = `${fnName} failed (rc=${rc})`;
      if (typeof cur.alien_last_error === "function") {
        const s = readWasmCString(memory, cur.alien_last_error());
        if (s) errMsg = s;
      }
      return { ok: false, rc, bytes: new Uint8Array(0), error: errMsg };
    } finally {
      if (!needRecycle) {
        try {
          if (inPtr) free(inPtr, inAlloc);
          if (outPtr) free(outPtr, cap);
        } catch {
          needRecycle = true;
        }
      }
      if (needRecycle || (exp && exp.memory.buffer.byteLength >= maxLinearBytes)) {
        recycle();
      }
    }
  }

  function callJson(fnName, inBytes, { initCap = 524288 } = {}) {
    const r = callBytes(fnName, inBytes, { initCap, hasErrSentinel: false, treatZeroAsError: true });
    if (!r.ok) return { ok: false, error: r.error || `${fnName} failed (rc=${r.rc})` };
    try {
      return JSON.parse(TD.decode(r.bytes));
    } catch (e) {
      recycle();
      throw e;
    }
  }

  return {
    callBytes,
    callJson,
    recycle,
    hasExport(fnName) { return Boolean(exp && typeof exp[fnName] === "function"); },
    getStats() {
      return {
        recycleCount,
        memoryBytes: exp && exp.memory ? exp.memory.buffer.byteLength : 0,
      };
    },
  };
}

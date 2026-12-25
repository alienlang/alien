// examples/alienpic/playground/web/playground_wasm_rt.mjs
// Shared fail-closed Wasm32 host runtime, Trusted Types bridge, Worker harness, IndexedDB KV, and stream reader.

const TD = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true });
const ALLOWED_WORKERS = new Set(["playground_wh_worker.mjs", "playground_ml_worker.mjs", "playground_llm_worker.mjs"]);
let workerPolicy = null, ssrPolicy = null;

/** Base64 encode a Uint8Array (chunked: no stack overflow). */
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
  if (!Number.isInteger(ptr) || ptr <= 0 || ptr > 0xffffffff) {
    throw new Error(`Wasm pointer out of bounds (${label}): ptr=${ptr}`);
  }
  if (!Number.isInteger(len) || len < 0 || ptr + len > 0xffffffff || ptr + len > memLen) {
    throw new Error(`Wasm region out of bounds (${label}): ptr=${ptr} len=${len} mem=${memLen}`);
  }
}

/** Reject overlapping [p1, p1 + l1) and [p2, p2 + l2) regions in Wasm linear memory. */
export function assertDisjointRegions(p1, l1, p2, l2, label = "wasm") {
  if (l1 > 0 && l2 > 0 && p1 + l1 > p2 && p2 + l2 > p1) {
    throw new Error(`Wasm overlapping regions (${label}): [${p1}..${p1 + l1}) vs [${p2}..${p2 + l2})`);
  }
}

export function allocWasmRegion(memory, alloc, n, label, p2 = 0, l2 = 0) {
  const p = alloc(n);
  assertWasmRegion(memory, p, n, label);
  assertDisjointRegions(p2, l2, p, n, label);
  return p;
}

/** Run invoke(outPtr, BigInt(cap)) over a fresh out region; when grows(rc), retry once at the exact -1 - rc bytes it asks
 *  for (at most maxCap). Returns { ptr, cap, rc }; a throw leaves the regions for the caller to recycle. */
export function invokeResizable({ memory, alien_wasm_alloc: alloc, alien_wasm_free: free }, invoke, {
  label, cap, maxCap, grows, inPtr = 0, inLen = 0,
}) {
  const run = (n, tag) => {
    const ptr = allocWasmRegion(memory, alloc, n, `${label}.${tag}`, inPtr, inLen);
    return { ptr, cap: n, rc: Number(invoke(ptr, BigInt(n))) };
  };
  const first = run(cap, "out"), need = -first.rc - 1;
  if (!grows(first.rc)) return first;
  if (!Number.isSafeInteger(need) || need <= cap || need > maxCap) throw new Error(`${label}: invalid resize cap=${need}`);
  free(first.ptr, cap);
  return run(need, "resize");
}

/** Read a bounded NUL-terminated UTF-8 error string from Wasm linear memory. */
export function readWasmCString(memory, ptr, maxBytes = 4096) {
  if (!memory || !(memory.buffer instanceof ArrayBuffer)) return "";
  if (!Number.isInteger(ptr) || ptr <= 0 || ptr >= memory.buffer.byteLength || maxBytes <= 0) return "";
  const s = new Uint8Array(memory.buffer).subarray(ptr, ptr + maxBytes), q = s.indexOf(0);
  try { return TD.decode(q < 0 ? s : s.subarray(0, q)).trim(); } catch { return ""; } // never mask the trap
}

/** Compile a WebAssembly.Module from raw bytes, ArrayBuffer, or return an existing Module. */
export async function compileWasmModule(source) {
  if (source instanceof WebAssembly.Module) return source;
  if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) return WebAssembly.compile(source);
  throw new Error("Invalid Wasm module source");
}

/** Load a stateless Wasm caller inside a Web Worker (a Module, else bytes, else the URL). */
export async function initWorkerWasmCaller(msg, defaultUrl, opts) {
  const wm = msg.wasmModule, wb = msg.wasmBytes, wu = msg.wasmUrl, isMod = wm instanceof WebAssembly.Module;
  const resp = isMod || wb ? null : await fetch(wu || defaultUrl);
  if (resp && !resp.ok) throw new Error(`HTTP ${resp.status} fetching ${opts.label} wasm`);
  const src = isMod ? wm : resp ? await resp.arrayBuffer() : wb;
  return createStatelessWasmCaller({ module: await compileWasmModule(src), ...opts });
}

/** Extract transferred or byte-view payload from a Worker message. */
export function rawTransferBytes(m) {
  const tb = m.transferBuf;
  if (tb instanceof ArrayBuffer) return new Uint8Array(tb);
  const mb = m.bytes;
  return mb instanceof Uint8Array ? mb : new Uint8Array(mb || 0);
}

export const plain = (o) => !!o && typeof o === "object" && !Array.isArray(o);
export const tag = (v) => (typeof v === "string" && /^[\w.:@-]{1,32}$/.test(v) ? v : "");

/** FIFO error-isolated self.onmessage, set synchronously: handler(msg, await ready). */
export function attachWorkerLoop(handler, errExtra = () => ({}), ready = Promise.resolve()) {
  const run = async (ev) => {
    const msg = ev.data || {};
    try { self.postMessage(await handler(msg, await ready)); }
    catch (e) { self.postMessage({ id: msg.id, type: msg.type, ok: false, error: String(e?.message || e), ms: 0, ...errExtra(msg) }); }
  };
  let q = ready.catch(() => {}); // failed ready: error replies
  self.onmessage = (ev) => (q = q.then(() => run(ev)).catch((e) => console.error(e)));
}

/** Correlated request/reply RPC over a module Worker. A Worker error or terminate() rejects every inflight call;
 *  admit(reply, ctx) filters stale replies (the call keeps waiting). */
export function createWorkerRpc(worker, admit = () => true) {
  const inflight = new Map();
  let nextId = 1, dead = null;
  const close = (err) => {
    dead ||= err;
    for (const [id, p] of [...inflight]) { inflight.delete(id); p.reject(err); }
  };
  worker.onmessage = (ev) => {
    const m = ev.data || {}, p = inflight.get(m.id);
    if (p && admit(m, p.ctx)) { inflight.delete(m.id); p.resolve(m); }
  };
  worker.onerror = (e) => close(new Error(e?.message || "Worker error"));
  return {
    isDead: () => dead !== null,
    call(payload, transfer = [], { ctx = null, timeoutMs = 0, timeoutCode = "" } = {}) {
      if (dead) return Promise.reject(dead);
      const id = nextId++;
      let timer;
      return new Promise((resolve, reject) => {
        inflight.set(id, { resolve, reject, ctx });
        const late = () => {
          inflight.delete(id);
          const e = new Error(`Worker operation ${payload.type} timed out after ${timeoutMs} ms`);
          if (timeoutCode) e.code = timeoutCode;
          reject(e);
        };
        if (Number.isFinite(timeoutMs) && timeoutMs > 0) timer = setTimeout(late, timeoutMs);
        worker.postMessage({ ...payload, id }, transfer);
      }).finally(() => { clearTimeout(timer); inflight.delete(id); });
    },
    terminate(why = "Worker terminated", props = {}) { close(Object.assign(new Error(why), props)); try { worker.terminate(); } catch {} },
  };
}

/** One-store IndexedDB KV (an in-memory Map when mem or without IndexedDB): tx(mode, fn) runs the callback-style
 *  fn(store, setResult) inside one transaction; a throw in it aborts the transaction and rejects tx with that error. */
export function openKv(dbName, storeName, mem = false) {
  if (mem || typeof indexedDB === "undefined") {
    let m = new Map();
    return async (_mode, fn) => {
      const work = new Map(m);
      let out = null;
      const store = { get: (k, cb) => cb(work.get(k)), put: (k, v) => void work.set(k, v),
        clear: () => work.clear(), each: (cb) => work.forEach((v, k) => cb(k, v)) };
      fn(store, (v) => { out = v; });
      m = work;
      return out;
    };
  }
  const openDb = () => new Promise((res, rej) => {
    const req = indexedDB.open(dbName, 1);
    req.onupgradeneeded = () => {
      if (!req.result.objectStoreNames.contains(storeName)) req.result.createObjectStore(storeName);
    };
    req.onsuccess = () => res(req.result);
    req.onerror = () => rej(req.error || new Error("IndexedDB open failed"));
  });
  return async (mode, fn) => {
    const db = await openDb();
    return new Promise((res, rej) => {
      let tx, s;
      try { tx = db.transaction(storeName, mode); s = tx.objectStore(storeName); }
      catch (e) { db.close(); rej(e); return; }
      let out = null, err = null;
      const end = (f) => () => { db.close(); f(); };
      const run = (f, ...a) => { try { f(...a); } catch (e) { err = e; tx.abort(); } };
      const on = (req, cb) => { req.onsuccess = () => run(cb, req.result); };
      tx.oncomplete = end(() => res(out));
      tx.onabort = tx.onerror = end(() => rej(err || tx.error || new Error("IndexedDB transaction failed")));
      run(fn, { get: (k, cb) => on(s.get(k), cb), put: (k, v) => void s.put(v, k), clear: () => void s.clear(),
        each: (cb) => on(s.openCursor(), (c) => { if (c) { cb(c.key, c.value); c.continue(); } }) },
      (v) => { out = v; });
    });
  };
}

/** Drain a ReadableStream into one Uint8Array of at most cap bytes (over cap: cancel it, then throw tooBig). */
export async function readStreamBounded(stream, cap, tooBig, onProgress = null) {
  if (!Number.isSafeInteger(cap) || cap < 0) throw new Error(tooBig);
  const reader = stream.getReader(), chunks = [];
  let n = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) {
        const out = new Uint8Array(n);
        for (let off = 0, i = 0; i < chunks.length; i++) { out.set(chunks[i], off); off += chunks[i].byteLength; }
        return out;
      }
      if (!ArrayBuffer.isView(value)) throw new Error("Invalid stream chunk");
      const bytes = value instanceof Uint8Array ? value : new Uint8Array(value.buffer, value.byteOffset, value.byteLength);
      n += bytes.byteLength;
      if (n > cap) throw new Error(tooBig);
      chunks.push(bytes);
      onProgress?.(n, cap);
    }
  } catch (e) {
    reader.cancel().catch(() => {});
    throw e;
  } finally {
    try { reader.releaseLock(); } catch {}
  }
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

/** Resolve and validate one of the 3 allowlisted same-directory Worker URLs (Trusted Types safe). */
export function createTrustedWorkerUrl(relPath, baseUrl) {
  const u = validateWorkerHref(relPath, baseUrl);
  if (!workerPolicy && globalThis.trustedTypes?.createPolicy) {
    workerPolicy = globalThis.trustedTypes.createPolicy("alien-pg-worker", {
      createScriptURL: (urlStr, bUrl) => validateWorkerHref(urlStr, bUrl).href,
    });
  }
  return workerPolicy ? workerPolicy.createScriptURL(u.href, String(baseUrl || "")) : u;
}

/** RPC over an allowlisted same-directory module Worker (rel: "./playground_*_worker.mjs"). */
export const spawnWorkerRpc = (rel, admit) =>
  createWorkerRpc(new Worker(createTrustedWorkerUrl(rel, import.meta.url), { type: "module" }), admit);

function ssrHtml(h) {
  const s = String(h || "");
  if (!s.startsWith("<!doctype html>")) throw new Error("SSR TrustedHTML must start with <!doctype html>");
  return s;
}

/** Assign HTML into a strictly sandbox="" SSR preview iframe using the pinned Trusted Types policy. */
export function assignTrustedSsrSrcdoc(frameEl, htmlStr) {
  if (!frameEl || typeof frameEl.getAttribute !== "function" || frameEl.getAttribute("sandbox") !== ""
      || (frameEl.tagName && String(frameEl.tagName).toUpperCase() !== "IFRAME")) {
    throw new Error("Refused to assign SSR srcdoc into non-sandboxed frame");
  }
  const s = ssrHtml(htmlStr);
  ssrPolicy ||= globalThis.trustedTypes?.createPolicy?.("alien-pg-ssr", { createHTML: ssrHtml });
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

  function callBytes(fnName, inBytes = null, opts = {}) { // 3 own options only
    const [initCap = 65536, hasErrSentinel, treatZeroAsError] = ["initCap", "hasErrSentinel", "treatZeroAsError"]
      .map((k) => (Object.hasOwn(Object(opts), k) ? opts[k] : undefined));
    if (!Number.isInteger(initCap) || initCap <= 0 || initCap > maxResizeBytes) throw new Error(`${label}.${fnName}: invalid initCap=${initCap}`);
    const hasIn = inBytes !== null && inBytes !== undefined, inLen = hasIn ? inBytes.length : 0;
    if (!exp || exp.memory.buffer.byteLength >= maxLinearBytes || (hasIn && inLen >= largePayloadBytes && exp.memory.buffer.byteLength >= largePayloadThreshold)) recycle();
    const cur = exp, { memory, alien_wasm_alloc: alloc, alien_wasm_free: free } = cur;
    if (typeof cur[fnName] !== "function") throw new Error(`${label}: missing Wasm export ${fnName}`);
    let inPtr = 0, outPtr = 0, cap = initCap, needRecycle = true;
    const L = `${label}.${fnName}`, inAlloc = hasIn ? Math.max(1, inLen) : 0;
    try {
      if (hasIn) {
        inPtr = allocWasmRegion(memory, alloc, inAlloc, `${L}.in`);
        if (inLen > 0) new Uint8Array(memory.buffer, inPtr, inLen).set(inBytes);
      }
      const o = invokeResizable(cur, (p, n) => (hasIn ? cur[fnName](inPtr, BigInt(inLen), p, n) : cur[fnName](p, n)), {
        label: L, cap, maxCap: maxResizeBytes, inPtr, inLen: inAlloc,
        grows: (r) => r <= -2 && !(hasErrSentinel && r <= -1000000),
      });
      const { rc } = o;
      [outPtr, cap] = [o.ptr, o.cap];
      if (rc > 0 || (rc === 0 && !treatZeroAsError)) {
        if (!Number.isSafeInteger(rc) || rc > cap) throw new Error(`${label}.${fnName}: output length out of bounds rc=${rc} cap=${cap}`);
        assertWasmRegion(memory, outPtr, rc, `${L}.ret`);
        needRecycle = false;
        return { ok: true, rc, bytes: new Uint8Array(memory.buffer, outPtr, rc).slice(), error: "" };
      }
      if (hasErrSentinel && rc <= -1000000) {
        const n = -rc - 1000000;
        if (Number.isSafeInteger(n) && n >= 0 && n <= cap) {
          assertWasmRegion(memory, outPtr, n, `${L}.err`);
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
    const r = callBytes(fnName, inBytes, { initCap, treatZeroAsError: true });
    if (!r.ok) return { ok: false, error: r.error };
    try { return JSON.parse(TD.decode(r.bytes)); } catch (e) { recycle(); throw e; }
  }

  return {
    callBytes, callJson, recycle, hasExport: (fnName) => Boolean(exp && typeof exp[fnName] === "function"),
    getStats: () => ({ recycleCount, memoryBytes: exp?.memory?.buffer.byteLength ?? 0 }),
  };
}

// examples/alienpic/playground/web/playground_core_bridge.mjs
// Thin browser/Node bridge loading the Pure-Alien playground_core.wasm Wasm32 library.

import { compileWasmModule, createStatelessWasmCaller } from "./playground_wasm_rt.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder("utf-8", { ignoreBOM: true });
const wellFormed = (s) => (typeof s.toWellFormed === "function" ? s.toWellFormed() : TD.decode(TE.encode(s)));

function normalizeWellFormed(v) {
  if (typeof v === "string") return wellFormed(v);
  if (typeof v === "function") return undefined;
  if (Array.isArray(v)) {
    const out = new Array(v.length);
    for (let i = 0; i < v.length; i++) out[i] = normalizeWellFormed(v[i]);
    return out;
  }
  if (ArrayBuffer.isView(v)) throw new TypeError("TypedArray not allowed in JSON RPC params");
  if (v && typeof v === "object") {
    const out = Object.create(null);
    for (const [k, val] of Object.entries(v)) {
      if (k === "toJSON" || typeof val === "function") continue;
      Object.defineProperty(out, wellFormed(k), {
        value: normalizeWellFormed(val), enumerable: true, configurable: true, writable: true,
      });
    }
    return out;
  }
  return v;
}

async function loadCoreBytes() {
  const url = new URL("./playground_core.wasm", import.meta.url);
  if (url.protocol === "file:") {
    const fs = await import("node:fs");
    return fs.readFileSync(url);
  }
  const resp = await fetch(url);
  if (!resp.ok) throw new Error(`HTTP ${resp.status} fetching playground_core.wasm`);
  return new Uint8Array(await resp.arrayBuffer());
}

const coreCaller = createStatelessWasmCaller({
  module: await compileWasmModule(await loadCoreBytes()),
  label: "pg_core",
});

export function pgCoreCall(op, params = {}, initCap = 65536) {
  const req = params && typeof params === "object" ? normalizeWellFormed(params) : Object.create(null);
  Object.defineProperty(req, "op", { value: wellFormed(String(op)), enumerable: true, configurable: true, writable: true });
  return coreCaller.callJson("pg_core_call", TE.encode(JSON.stringify(req)), { initCap });
}

export function pgB64uEncode(bytes) {
  const u8 = bytes instanceof Uint8Array ? bytes : new Uint8Array(bytes || 0);
  const r = coreCaller.callBytes("pg_b64u_encode", u8, { initCap: Math.max(64, Math.ceil((u8.length * 4) / 3) + 16) });
  if (!r.ok) throw new Error(r.error || "pg_b64u_encode failed");
  return TD.decode(r.bytes);
}

export function pgB64uDecode(b64u, maxBytes) {
  if (!Number.isSafeInteger(maxBytes) || maxBytes < 0 || maxBytes > 0x7fffffff) {
    throw new Error(`Invalid maxBytes for pgB64uDecode: ${maxBytes}`);
  }
  const ascii = TE.encode(String(b64u ?? ""));
  const inp = new Uint8Array(4 + ascii.length);
  new DataView(inp.buffer).setUint32(0, maxBytes, true);
  inp.set(ascii, 4);
  const initCap = Math.min(Math.max(64, maxBytes + 64), 65536);
  const r = coreCaller.callBytes("pg_b64u_decode", inp, { initCap, hasErrSentinel: false });
  if (!r.ok || r.bytes.length < 1) throw new Error(r.error || "Invalid base64url share payload");
  const payload = r.bytes.subarray(1);
  if (r.bytes[0] !== 0) throw new Error(payload.length ? TD.decode(payload) : "Invalid base64url share payload");
  return payload.slice();
}

export function pgBuildMultipart(meta, photoBytes) {
  const metaBytes = TE.encode(JSON.stringify(normalizeWellFormed(meta)));
  const ph = photoBytes && photoBytes.length > 0 ? photoBytes : new Uint8Array(0);
  const inp = new Uint8Array(4 + metaBytes.length + ph.length);
  new DataView(inp.buffer).setUint32(0, metaBytes.length, true);
  inp.set(metaBytes, 4);
  if (ph.length > 0) inp.set(ph, 4 + metaBytes.length);
  const r = coreCaller.callBytes("pg_build_multipart", inp, { initCap: inp.length + 1024 });
  if (!r.ok || r.bytes.length < 4) throw new Error(r.error || "pg_build_multipart failed");
  const ctLen = new DataView(r.bytes.buffer, r.bytes.byteOffset, 4).getUint32(0, true);
  return {
    contentType: TD.decode(r.bytes.subarray(4, 4 + ctLen)),
    bodyBytes: r.bytes.slice(4 + ctLen),
  };
}

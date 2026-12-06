// lib/exp/web/wasm_bridge.mjs -- Browser & Node.js transport shim for pure-Alien wasm32-web ALNR v1 clients
// Enforces docs/ALIEN-WEB-DESIGN.md Section 7.5:
//   - Strict signed 61-bit i61 range check [-2^60, 2^60-1] before calling Wasm,
//   - BigInt for Wasm i64, fresh Uint8Array(memory.buffer) views after every Wasm call (memory.grow safe),
//   - exact alien_wasm_free(ptr, size) in finally blocks, streaming response byte cap <= 1 MiB,
//   - absolute fetch AbortController deadline, body.cancel() on error, media-type + rpc-status validation,
//   - <= 16 concurrent calls, synchronous .slice() before any await fetch(...).

const MAX_FRAME_BYTES = 1024 * 1024;
const MAX_INFLIGHT = 16;
const DEFAULT_TIMEOUT_MS = 30000;
const I61_MIN = -(1n << 60n);
const I61_MAX = (1n << 60n) - 1n;

function toCheckedI61(val) {
  let b;
  if (typeof val === 'bigint') {
    b = val;
  } else if (typeof val === 'number') {
    if (!Number.isSafeInteger(val)) throw new RangeError(`alien-web-wasm: unsafe JS integer ${val}`);
    b = BigInt(val);
  } else {
    throw new TypeError('alien-web-wasm: expected bigint or safe integer');
  }
  if (b < I61_MIN || b > I61_MAX) {
    throw new RangeError(`alien-web-wasm: value ${b} outside signed 61-bit range [${I61_MIN}, ${I61_MAX}]`);
  }
  return b;
}

async function readBoundedBytes(resp, maxBytes) {
  const clHdr = resp.headers.get('content-length');
  if (clHdr !== null) {
    const cl = Number(clHdr);
    if (!Number.isFinite(cl) || cl < 0 || cl > maxBytes) {
      await resp.body?.cancel();
      throw new Error(`alien-web-wasm: content-length ${clHdr} exceeds ${maxBytes} B browser cap`);
    }
  }
  if (!resp.body || typeof resp.body.getReader !== 'function') {
    throw new Error('alien-web-wasm: streaming ReadableStream body required to enforce response cap');
  }
  const reader = resp.body.getReader();
  const chunks = [];
  let total = 0;
  try {
    for (;;) {
      const { done, value } = await reader.read();
      if (done) break;
      total += value.byteLength;
      if (total > maxBytes) {
        await reader.cancel();
        throw new Error(`alien-web-wasm: streamed response exceeds ${maxBytes} B browser cap`);
      }
      chunks.push(value);
    }
  } finally {
    reader.releaseLock();
  }
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) {
    out.set(c, off);
    off += c.byteLength;
  }
  return out;
}

export async function createAlienRpcWasmClient(wasmBytes) {
  if (!WebAssembly.validate(wasmBytes)) {
    throw new Error('alien-web-wasm: invalid WebAssembly module');
  }
  const { instance } = await WebAssembly.instantiate(wasmBytes, {});
  const exp = instance.exports;
  const { memory, alien_wasm_alloc: alloc, alien_wasm_free: free, alien_last_error: lastErrPtr } = exp;
  if (!memory || !alloc || !free || !lastErrPtr) {
    throw new Error('alien-web-wasm: missing required Alien Wasm ABI exports');
  }
  let inflight = 0;

  function readLastError() {
    const p = lastErrPtr();
    if (!p) return '';
    const v = new Uint8Array(memory.buffer);
    let e = p;
    while (e < v.length && v[e] !== 0) e++;
    return new TextDecoder().decode(v.subarray(p, e));
  }

  function encodeI61(val) {
    const bv = toCheckedI61(val);
    const q = Number(exp.aln_rpc_encode_i61(bv, 0, 0n));
    if (q === -1) throw new Error(`aln_rpc_encode_i61 failed: ${readLastError()}`);
    const need = q <= -2 ? -q - 1 : q;
    if (need > MAX_FRAME_BYTES) throw new Error(`frame exceeds ${MAX_FRAME_BYTES} B browser cap`);
    const outPtr = need > 0 ? alloc(need) : 0;
    if (need > 0 && outPtr === 0) throw new Error('alien_wasm_alloc OOM');
    try {
      const w = Number(exp.aln_rpc_encode_i61(bv, outPtr, BigInt(need)));
      if (w !== need) throw new Error(`encode wrote ${w}, expected ${need}`);
      return new Uint8Array(memory.buffer, outPtr, w).slice();
    } finally {
      if (need > 0) free(outPtr, need);
    }
  }

  function decodeI61Text(respBytes) {
    if (!(respBytes instanceof Uint8Array)) {
      throw new TypeError('alien-web-wasm: decodeI61Text expects Uint8Array');
    }
    const n = respBytes.length;
    if (n > MAX_FRAME_BYTES) throw new Error(`response exceeds ${MAX_FRAME_BYTES} B browser cap`);
    const inPtr = n > 0 ? alloc(n) : 0;
    if (n > 0 && inPtr === 0) throw new Error('alien_wasm_alloc OOM');
    try {
      if (n > 0) new Uint8Array(memory.buffer, inPtr, n).set(respBytes);
      const q = Number(exp.aln_rpc_decode_i61_text(inPtr, BigInt(n), 0, 0n));
      if (q === -1) throw new Error(`aln_rpc_decode_i61_text failed: ${readLastError()}`);
      const need = q <= -2 ? -q - 1 : q;
      if (need > MAX_FRAME_BYTES) throw new Error(`decoded text exceeds ${MAX_FRAME_BYTES} B`);
      const outPtr = need > 0 ? alloc(need) : 0;
      if (need > 0 && outPtr === 0) throw new Error('alien_wasm_alloc OOM');
      try {
        const w = Number(exp.aln_rpc_decode_i61_text(inPtr, BigInt(n), outPtr, BigInt(need)));
        if (w !== need) throw new Error(`decode wrote ${w}, expected ${need}`);
        return new TextDecoder().decode(new Uint8Array(memory.buffer, outPtr, w).slice());
      } finally {
        if (need > 0) free(outPtr, need);
      }
    } finally {
      if (n > 0) free(inPtr, n);
    }
  }

  async function callHttpUnaryI61(url, val, schemaHash, timeoutMs = DEFAULT_TIMEOUT_MS) {
    if (inflight >= MAX_INFLIGHT) throw new Error('alien-web-wasm: max inflight browser RPC cap reached');
    inflight++;
    const ac = new AbortController();
    const timer = setTimeout(() => ac.abort(new Error('alien-web-wasm: request deadline exceeded')), timeoutMs);
    try {
      const body = encodeI61(val);
      const headers = { 'content-type': 'application/x-alien-rpc' };
      if (schemaHash !== undefined && schemaHash !== null) headers['x-alien-schema-hash'] = String(schemaHash);
      const resp = await fetch(url, { method: 'POST', headers, body, signal: ac.signal });
      const rpcSt = resp.headers.get('x-alien-rpc-status');
      if (!resp.ok || (rpcSt !== null && rpcSt !== '0')) {
        await resp.body?.cancel();
        throw new Error(`HTTP ${resp.status} (rpc-status=${rpcSt || ''})`);
      }
      const ct = (resp.headers.get('content-type') || '').split(';')[0].trim().toLowerCase();
      if (ct !== 'application/x-alien-rpc') {
        await resp.body?.cancel();
        throw new Error(`alien-web-wasm: unexpected response content-type '${ct}'`);
      }
      const raw = await readBoundedBytes(resp, MAX_FRAME_BYTES);
      return decodeI61Text(raw);
    } finally {
      clearTimeout(timer);
      inflight--;
    }
  }

  return { encodeI61, decodeI61Text, callHttpUnaryI61 };
}

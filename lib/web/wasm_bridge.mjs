// lib/web/wasm_bridge.mjs -- Browser & Node.js transport shim for pure-Alien wasm32-web ALNR v1 clients
// Enforces docs/ALIEN-WEB-DESIGN.md Section 7.5:
//   - Strict signed 61-bit i61 range check [-2^60, 2^60-1] before calling Wasm,
//   - BigInt for Wasm i64, fresh Uint8Array(memory.buffer) views after every Wasm call (memory.grow safe),
//   - Reusable 64-byte Wasm scratch buffers for zero-alloc unary encode/decode with exact alien_wasm_free
//     in finally blocks on dynamic fallback paths,
//   - Streaming response byte cap <= 1 MiB, absolute request deadline, body.cancel() on error,
//   - Media-type + x-alien-rpc-status validation, <= 16 concurrent calls, synchronous copy before await.

const MAX_FRAME_BYTES = 1024 * 1024;
const MAX_INFLIGHT = 16;
const DEFAULT_TIMEOUT_MS = 30000;
const SCRATCH_BYTES = 64;
const I61_MIN = -(1n << 60n);
const I61_MAX = (1n << 60n) - 1n;
const UTF8_DECODER = new TextDecoder();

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

function parseStrictContentLength(val) {
  if (typeof val !== 'string' || !/^[0-9]+$/.test(val)) return -1;
  const n = Number(val);
  return Number.isSafeInteger(n) ? n : -1;
}

async function readBoundedBytes(resp, maxBytes) {
  const clHdr = resp.headers.get('content-length');
  if (clHdr !== null) {
    const cl = parseStrictContentLength(clHdr.trim());
    if (cl < 0 || cl > maxBytes) {
      await resp.body?.cancel();
      throw new Error(`alien-web-wasm: content-length ${clHdr} invalid or exceeds ${maxBytes} B browser cap`);
    }
  }
  if (!resp.body || typeof resp.body.getReader !== 'function') {
    throw new Error('alien-web-wasm: streaming ReadableStream body required to enforce response cap');
  }
  const reader = resp.body.getReader();
  let first = null;
  let chunks = null;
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
      if (first === null) {
        first = value;
      } else {
        if (chunks === null) chunks = [first];
        chunks.push(value);
      }
    }
  } finally {
    reader.releaseLock();
  }
  if (first === null) return new Uint8Array(0);
  if (chunks === null) return first;
  const out = new Uint8Array(total);
  let off = 0;
  for (const c of chunks) {
    out.set(c, off);
    off += c.byteLength;
  }
  return out;
}

function parseHttpResponseHeader(hdrStr) {
  const firstEnd = hdrStr.indexOf('\r\n');
  const statusLine = firstEnd >= 0 ? hdrStr.slice(0, firstEnd) : hdrStr;
  const sp1 = statusLine.indexOf(' ');
  const statusStr = sp1 >= 0 ? statusLine.slice(sp1 + 1, sp1 + 4) : '';
  const status = /^[0-9]{3}$/.test(statusStr) ? Number(statusStr) : 0;
  let contentLength = -1;
  let seenContentLength = false;
  let badContentLength = false;
  let contentType = '';
  let rpcStatus = null;
  let pos = firstEnd >= 0 ? firstEnd + 2 : hdrStr.length;
  while (pos < hdrStr.length) {
    const next = hdrStr.indexOf('\r\n', pos);
    const end = next >= 0 ? next : hdrStr.length;
    const colon = hdrStr.indexOf(':', pos);
    if (colon > pos && colon < end) {
      const name = hdrStr.slice(pos, colon).trim().toLowerCase();
      const val = hdrStr.slice(colon + 1, end).trim();
      if (name === 'content-length') {
        if (seenContentLength) {
          badContentLength = true;
        } else {
          seenContentLength = true;
          const parsed = parseStrictContentLength(val);
          if (parsed < 0) badContentLength = true;
          else contentLength = parsed;
        }
      } else if (name === 'content-type') {
        contentType = val.split(';')[0].trim().toLowerCase();
      } else if (name === 'x-alien-rpc-status') {
        rpcStatus = val;
      }
    }
    if (next < 0) break;
    pos = next + 2;
  }
  if (badContentLength) contentLength = -1;
  return { status, contentLength, contentType, rpcStatus };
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
  let inScratch = alloc(SCRATCH_BYTES) >>> 0;
  let outScratch = alloc(SCRATCH_BYTES) >>> 0;
  if (inScratch === 0 || outScratch === 0) {
    if (inScratch !== 0) free(inScratch, SCRATCH_BYTES);
    if (outScratch !== 0) free(outScratch, SCRATCH_BYTES);
    throw new Error('alien-web-wasm: scratch alien_wasm_alloc OOM');
  }
  let closed = false;
  let inflight = 0;

  function readLastError() {
    const p = lastErrPtr() >>> 0;
    if (p === 0) return '';
    const v = new Uint8Array(memory.buffer);
    let e = p;
    while (e < v.length && v[e] !== 0) e++;
    return UTF8_DECODER.decode(v.subarray(p, e));
  }

  function encodeI61Into(val, dst, offset) {
    if (closed) throw new Error('alien-web-wasm: client is closed');
    const bv = toCheckedI61(val);
    const w = Number(exp.aln_rpc_encode_i61(bv, outScratch, BigInt(SCRATCH_BYTES)));
    if (w >= 0) {
      dst.set(new Uint8Array(memory.buffer, outScratch, w), offset);
      return w;
    }
    if (w === -1) throw new Error(`aln_rpc_encode_i61 failed: ${readLastError()}`);
    const need = -w - 1;
    if (need > MAX_FRAME_BYTES) throw new Error(`frame exceeds ${MAX_FRAME_BYTES} B browser cap`);
    const outPtr = alloc(need) >>> 0;
    if (outPtr === 0) throw new Error('alien_wasm_alloc OOM');
    try {
      const w2 = Number(exp.aln_rpc_encode_i61(bv, outPtr, BigInt(need)));
      if (w2 !== need) throw new Error(`encode wrote ${w2}, expected ${need}`);
      dst.set(new Uint8Array(memory.buffer, outPtr, w2), offset);
      return w2;
    } finally {
      free(outPtr, need);
    }
  }

  function encodeI61(val) {
    if (closed) throw new Error('alien-web-wasm: client is closed');
    const bv = toCheckedI61(val);
    const w = Number(exp.aln_rpc_encode_i61(bv, outScratch, BigInt(SCRATCH_BYTES)));
    if (w >= 0) {
      return new Uint8Array(memory.buffer, outScratch, w).slice();
    }
    if (w === -1) throw new Error(`aln_rpc_encode_i61 failed: ${readLastError()}`);
    const need = -w - 1;
    if (need > MAX_FRAME_BYTES) throw new Error(`frame exceeds ${MAX_FRAME_BYTES} B browser cap`);
    const outPtr = alloc(need) >>> 0;
    if (outPtr === 0) throw new Error('alien_wasm_alloc OOM');
    try {
      const w2 = Number(exp.aln_rpc_encode_i61(bv, outPtr, BigInt(need)));
      if (w2 !== need) throw new Error(`encode wrote ${w2}, expected ${need}`);
      return new Uint8Array(memory.buffer, outPtr, w2).slice();
    } finally {
      free(outPtr, need);
    }
  }

  function decodeI61Text(respBytes) {
    if (closed) throw new Error('alien-web-wasm: client is closed');
    if (!(respBytes instanceof Uint8Array)) {
      throw new TypeError('alien-web-wasm: decodeI61Text expects Uint8Array');
    }
    const n = respBytes.length;
    if (n > MAX_FRAME_BYTES) throw new Error(`response exceeds ${MAX_FRAME_BYTES} B browser cap`);
    const useScratchIn = n <= SCRATCH_BYTES;
    const inPtr = useScratchIn ? inScratch : (alloc(n) >>> 0);
    if (!useScratchIn && inPtr === 0) throw new Error('alien_wasm_alloc OOM');
    try {
      if (n > 0) new Uint8Array(memory.buffer, inPtr, n).set(respBytes);
      const w = Number(exp.aln_rpc_decode_i61_text(inPtr, BigInt(n), outScratch, BigInt(SCRATCH_BYTES)));
      if (w >= 0) {
        return UTF8_DECODER.decode(new Uint8Array(memory.buffer, outScratch, w));
      }
      if (w === -1) throw new Error(`aln_rpc_decode_i61_text failed: ${readLastError()}`);
      const need = -w - 1;
      if (need > MAX_FRAME_BYTES) throw new Error(`decoded text exceeds ${MAX_FRAME_BYTES} B`);
      const outPtr = alloc(need) >>> 0;
      if (outPtr === 0) throw new Error('alien_wasm_alloc OOM');
      try {
        const w2 = Number(exp.aln_rpc_decode_i61_text(inPtr, BigInt(n), outPtr, BigInt(need)));
        if (w2 !== need) throw new Error(`decode wrote ${w2}, expected ${need}`);
        return UTF8_DECODER.decode(new Uint8Array(memory.buffer, outPtr, w2));
      } finally {
        free(outPtr, need);
      }
    } finally {
      if (!useScratchIn && n > 0) free(inPtr, n);
    }
  }

  async function callHttpUnaryI61(url, val, schemaHash, timeoutMs = DEFAULT_TIMEOUT_MS) {
    if (inflight >= MAX_INFLIGHT) throw new Error('alien-web-wasm: max inflight browser RPC cap reached');
    inflight++;
    const hasTimeoutSignal = typeof AbortSignal !== 'undefined' && typeof AbortSignal.timeout === 'function';
    const ac = hasTimeoutSignal ? null : new AbortController();
    const timer = ac ? setTimeout(() => ac.abort(new Error('alien-web-wasm: request deadline exceeded')), timeoutMs) : null;
    try {
      const body = encodeI61(val);
      const headers = { 'content-type': 'application/x-alien-rpc' };
      if (schemaHash !== undefined && schemaHash !== null) headers['x-alien-schema-hash'] = String(schemaHash);
      const signal = hasTimeoutSignal ? AbortSignal.timeout(timeoutMs) : ac.signal;
      const resp = await fetch(url, { method: 'POST', headers, body, signal });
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
      if (timer !== null) clearTimeout(timer);
      inflight--;
    }
  }

  async function createHttpKeepAlivePool(urlStr, schemaHash, poolSize = MAX_INFLIGHT, timeoutMs = DEFAULT_TIMEOUT_MS) {
    if (closed) throw new Error('alien-web-wasm: client is closed');
    const u = new URL(urlStr);
    if (u.protocol !== 'http:') {
      throw new Error(`alien-web-wasm: keep-alive pool supports http: only, got '${u.protocol}'`);
    }
    const net = await import('node:net');
    const host = u.hostname;
    const port = Number(u.port || 80);
    const size = Math.max(1, Math.min(MAX_INFLIGHT, poolSize));
    const shLine = schemaHash !== undefined && schemaHash !== null ? `X-Alien-Schema-Hash: ${String(schemaHash)}\r\n` : '';
    const hdrStr =
      `POST ${u.pathname}${u.search} HTTP/1.1\r\n` +
      `Host: ${u.host}\r\n` +
      `Content-Type: application/x-alien-rpc\r\n` +
      `${shLine}` +
      `Content-Length: 8\r\n` +
      `Connection: keep-alive\r\n\r\n`;
    const hdrBuf = Buffer.from(hdrStr, 'latin1');

    function openSlot() {
      return new Promise((resolve, reject) => {
        const sock = net.createConnection({ host, port });
        sock.setNoDelay(true);
        const reqBuf = Buffer.allocUnsafe(hdrBuf.length + 8);
        hdrBuf.copy(reqBuf, 0);
        let rxBuf = Buffer.alloc(0);
        let pending = null;
        let dead = false;
        let connected = false;

        const settlePending = (isOk, valOrErr) => {
          if (!pending) return;
          const p = pending;
          pending = null;
          clearTimeout(p.timer);
          inflight--;
          if (isOk) p.resolve(valOrErr);
          else p.reject(valOrErr);
        };

        const killSlot = (err) => {
          dead = true;
          rxBuf = Buffer.alloc(0);
          sock.destroy();
          if (pending) settlePending(false, err);
        };

        const tryParse = () => {
          if (!pending) return;
          const hdrEnd = rxBuf.indexOf('\r\n\r\n');
          if (hdrEnd < 0) {
            if (rxBuf.length > 65536) killSlot(new Error('alien-web-wasm: response header exceeds 64 KiB'));
            return;
          }
          if (hdrEnd > 65536) {
            killSlot(new Error('alien-web-wasm: response header exceeds 64 KiB'));
            return;
          }
          const h = parseHttpResponseHeader(rxBuf.subarray(0, hdrEnd).toString('latin1'));
          if (h.contentLength < 0 || h.contentLength > MAX_FRAME_BYTES) {
            killSlot(new Error(`alien-web-wasm: invalid content-length ${h.contentLength}`));
            return;
          }
          const total = hdrEnd + 4 + h.contentLength;
          if (rxBuf.length < total) return;
          if (rxBuf.length > total) {
            killSlot(new Error('alien-web-wasm: unsolicited trailing bytes on keep-alive socket'));
            return;
          }
          const body = rxBuf.subarray(hdrEnd + 4, total);
          rxBuf = Buffer.alloc(0);
          if (h.status < 200 || h.status >= 300 || (h.rpcStatus !== null && h.rpcStatus !== '0')) {
            settlePending(false, new Error(`HTTP ${h.status} (rpc-status=${h.rpcStatus || ''})`));
            return;
          }
          if (h.contentType !== 'application/x-alien-rpc') {
            settlePending(false, new Error(`alien-web-wasm: unexpected response content-type '${h.contentType}'`));
            return;
          }
          try {
            const decoded = decodeI61Text(new Uint8Array(body.buffer, body.byteOffset, body.byteLength));
            settlePending(true, decoded);
          } catch (e) {
            settlePending(false, e);
          }
        };

        sock.on('data', (chunk) => {
          if (dead || !pending) {
            killSlot(new Error('alien-web-wasm: unsolicited data on idle keep-alive socket'));
            return;
          }
          rxBuf = rxBuf.length === 0 ? chunk : Buffer.concat([rxBuf, chunk]);
          tryParse();
        });
        sock.on('error', (err) => {
          dead = true;
          if (pending) killSlot(err);
          else if (!connected) reject(err);
        });
        sock.on('close', () => {
          dead = true;
          if (pending) killSlot(new Error('alien-web-wasm: keep-alive connection closed'));
          else if (!connected) reject(new Error('alien-web-wasm: keep-alive connection closed before connect'));
        });
        sock.on('connect', () => {
          connected = true;
          resolve({
            call(val) {
              if (closed) return Promise.reject(new Error('alien-web-wasm: client is closed'));
              if (dead || sock.destroyed) return Promise.reject(new Error('alien-web-wasm: keep-alive slot is closed'));
              if (pending) return Promise.reject(new Error('alien-web-wasm: slot already busy'));
              if (inflight >= MAX_INFLIGHT) return Promise.reject(new Error('alien-web-wasm: max inflight browser RPC cap reached'));
              let written;
              try {
                written = encodeI61Into(val, reqBuf, hdrBuf.length);
              } catch (e) {
                return Promise.reject(e);
              }
              if (written !== 8) return Promise.reject(new Error(`alien-web-wasm: unexpected frame length ${written}`));
              inflight++;
              return new Promise((res, rej) => {
                const timer = setTimeout(() => killSlot(new Error('alien-web-wasm: request deadline exceeded')), timeoutMs);
                pending = { resolve: res, reject: rej, timer };
                sock.write(reqBuf);
              });
            },
            close() {
              killSlot(new Error('alien-web-wasm: keep-alive pool closed'));
            },
          });
        });
      });
    }

    const slots = await Promise.all(Array.from({ length: size }, () => openSlot()));
    return {
      callSlot(slotIdx, val) {
        if (!Number.isInteger(slotIdx) || slotIdx < 0 || slotIdx >= slots.length) {
          return Promise.reject(new RangeError(`alien-web-wasm: invalid slot index ${slotIdx}`));
        }
        return slots[slotIdx].call(val);
      },
      close() {
        for (const s of slots) s.close();
      },
    };
  }

  function close() {
    if (closed) return;
    closed = true;
    free(inScratch, SCRATCH_BYTES);
    free(outScratch, SCRATCH_BYTES);
    inScratch = 0;
    outScratch = 0;
  }

  return { encodeI61, encodeI61Into, decodeI61Text, callHttpUnaryI61, createHttpKeepAlivePool, close };
}

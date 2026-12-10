// examples/alien_os/desktop/web/desktop_store_bridge.mjs -- Lazy-loaded SHA-256-pinned
// AlienStore AOSPKG2 verifier bridge (`alien_pkg_verify.wasm`).
//
// Security invariants (docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Sections 2.1, 2.2.3, 5 Wave V2-1):
//   - Zero network/CDN dependencies; pure ES module runnable in browsers and Node v24.
//   - Strict lazy loading (V2-COLD-0): ZERO fetch/compile on construction; single-flight ensureLoaded().
//   - SHA-256 verification of alien_pkg_verify.wasm against pinned expectedWasmSha256 BEFORE compile.
//   - Pre-compile Wasm 1.0 check enforcing 0 imports (Section 2 == 0) and 1 defined memory (Section 5 == 1).
//   - Bounded streaming ingress (<= 2,097,152 B) checked BEFORE appending every chunk (never trusting declared sizes).

const TE = new TextEncoder();
const TD = new TextDecoder('utf-8', { fatal: true });
const HEX64_RE = /^[0-9a-f]{64}$/;

export const MAX_AOSPKG2_BYTES = 2097152;
const MAX_VERIFIER_WASM_BYTES = 4194304;

function makeCodedError(code, message) {
  const err = new Error(`${code}: ${message}`);
  err.code = code;
  return err;
}

function toUint8Array(chunk) {
  if (chunk instanceof Uint8Array) return chunk;
  if (chunk instanceof ArrayBuffer) return new Uint8Array(chunk);
  if (ArrayBuffer.isView(chunk)) {
    return new Uint8Array(chunk.buffer, chunk.byteOffset, chunk.byteLength);
  }
  throw makeCodedError('ERR_ARG', 'stream chunk must be a Uint8Array or ArrayBufferView');
}

export async function sha256Hex(rawBytes) {
  const bytes = toUint8Array(rawBytes);
  if (!globalThis.crypto || !globalThis.crypto.subtle || typeof globalThis.crypto.subtle.digest !== 'function') {
    throw makeCodedError('ERR_CRYPTO', 'Web Crypto subtle.digest unavailable');
  }
  const digest = new Uint8Array(await globalThis.crypto.subtle.digest('SHA-256', bytes));
  let out = '';
  for (let i = 0; i < digest.length; i++) {
    out += digest[i].toString(16).padStart(2, '0');
  }
  return out;
}

function readLebU32(bytes, offset, end) {
  let v = 0;
  let shift = 0;
  let pos = offset;
  while (pos < end && shift <= 28) {
    const b = bytes[pos++];
    if (shift === 28 && (b & 0xf0) !== 0) {
      throw makeCodedError('ERR_CORRUPT', 'LEB128 u32 overflow in wasm binary');
    }
    v |= (b & 0x7f) << shift;
    if ((b & 0x80) === 0) return [v >>> 0, pos];
    shift += 7;
  }
  throw makeCodedError('ERR_CORRUPT', 'truncated LEB128 in wasm binary');
}

// Verify that alien_pkg_verify.wasm is valid Wasm 1.0 with 0 imports and 1 defined memory before compile.
export function validateVerifierWasmZeroImports(rawBytes) {
  const bytes = toUint8Array(rawBytes);
  if (
    bytes.length < 8 ||
    bytes[0] !== 0x00 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d ||
    bytes[4] !== 0x01 || bytes[5] !== 0x00 || bytes[6] !== 0x00 || bytes[7] !== 0x00
  ) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'invalid wasm 1.0 magic/version header' };
  }
  let pos = 8;
  let impSecs = 0;
  let memSecs = 0;
  const seen = new Set();
  try {
    while (pos < bytes.length) {
      const id = bytes[pos++];
      if (id > 13) return { ok: false, code: 'ERR_CORRUPT', err: `invalid wasm section id ${id}` };
      if (id !== 0) {
        if (seen.has(id)) return { ok: false, code: 'ERR_CORRUPT', err: `duplicate wasm section id ${id}` };
        seen.add(id);
      }
      const [sz, bodyStart] = readLebU32(bytes, pos, bytes.length);
      const bodyEnd = bodyStart + sz;
      if (bodyEnd > bytes.length) {
        return { ok: false, code: 'ERR_CORRUPT', err: 'truncated wasm section' };
      }
      if (id === 2) impSecs++;
      if (id === 5) memSecs++;
      pos = bodyEnd;
    }
  } catch (e) {
    return { ok: false, code: 'ERR_CORRUPT', err: String(e && e.message ? e.message : e) };
  }
  if (impSecs !== 0) {
    return { ok: false, code: 'ERR_RIGHTS', err: `verifier wasm must have 0 import sections, got ${impSecs}` };
  }
  if (memSecs !== 1) {
    return { ok: false, code: 'ERR_RIGHTS', err: `verifier wasm must have 1 defined memory section, got ${memSecs}` };
  }
  return { ok: true, impSecs, memSecs };
}

// Accumulate bytes from a stream/iterable/buffer enforcing total + chunk.byteLength <= maxBytes BEFORE appending.
export async function readBoundedStream(source, maxBytes = MAX_AOSPKG2_BYTES) {
  if (!Number.isInteger(maxBytes) || maxBytes < 1) {
    throw makeCodedError('ERR_ARG', 'maxBytes must be a positive integer');
  }
  if (source instanceof Uint8Array || source instanceof ArrayBuffer || ArrayBuffer.isView(source)) {
    const view = toUint8Array(source);
    if (view.byteLength > maxBytes) {
      throw makeCodedError('ERR_LIMIT', `stream exceeds ${maxBytes} B cap before append (${view.byteLength} B)`);
    }
    return view.slice();
  }
  if (source && typeof source === 'object' && source.body && typeof source.body.getReader === 'function') {
    return readBoundedStream(source.body, maxBytes);
  }
  if (source && typeof source === 'object' && typeof source.getReader === 'function') {
    const reader = source.getReader();
    const chunks = [];
    let total = 0;
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        const c = toUint8Array(value);
        if (c.byteLength === 0) continue;
        if (total + c.byteLength > maxBytes) {
          try { await reader.cancel('ERR_LIMIT'); } catch (_) {}
          throw makeCodedError('ERR_LIMIT', `stream exceeds ${maxBytes} B cap before append`);
        }
        chunks.push(c.slice());
        total += c.byteLength;
      }
    } finally {
      try { reader.releaseLock(); } catch (_) {}
    }
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) { out.set(c, off); off += c.byteLength; }
    return out;
  }
  if (source && typeof source[Symbol.asyncIterator] === 'function') {
    const chunks = [];
    let total = 0;
    for await (const item of source) {
      const c = toUint8Array(item);
      if (c.byteLength === 0) continue;
      if (total + c.byteLength > maxBytes) {
        throw makeCodedError('ERR_LIMIT', `stream exceeds ${maxBytes} B cap before append`);
      }
      chunks.push(c.slice());
      total += c.byteLength;
    }
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) { out.set(c, off); off += c.byteLength; }
    return out;
  }
  if (source && typeof source[Symbol.iterator] === 'function') {
    const chunks = [];
    let total = 0;
    for (const item of source) {
      const c = toUint8Array(item);
      if (c.byteLength === 0) continue;
      if (total + c.byteLength > maxBytes) {
        throw makeCodedError('ERR_LIMIT', `stream exceeds ${maxBytes} B cap before append`);
      }
      chunks.push(c.slice());
      total += c.byteLength;
    }
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) { out.set(c, off); off += c.byteLength; }
    return out;
  }
  throw makeCodedError('ERR_ARG', 'unsupported package stream source');
}

export class DesktopStoreBridge {
  constructor(opts = {}) {
    this.wasmUrl = opts.wasmUrl || './alien_pkg_verify.wasm';
    this.expectedWasmSha256 = typeof opts.expectedWasmSha256 === 'string'
      ? opts.expectedWasmSha256.toLowerCase()
      : '';
    this.loadWasmBytes = typeof opts.loadWasmBytes === 'function' ? opts.loadWasmBytes : null;
    this.fetchImpl = typeof opts.fetchImpl === 'function'
      ? opts.fetchImpl
      : (typeof globalThis.fetch === 'function' ? globalThis.fetch.bind(globalThis) : null);
    this.maxPkgBytes = Number.isInteger(opts.maxPkgBytes) && opts.maxPkgBytes > 0
      ? Math.min(opts.maxPkgBytes, MAX_AOSPKG2_BYTES)
      : MAX_AOSPKG2_BYTES;
    this._inst = null;
    this._loadPromise = null;
    this._fetchCount = 0;
  }

  isLoaded() {
    return this._inst !== null;
  }

  fetchCount() {
    return this._fetchCount;
  }

  async _fetchVerifierBytes() {
    this._fetchCount++;
    if (this.loadWasmBytes) {
      const raw = await this.loadWasmBytes(this.wasmUrl);
      return readBoundedStream(raw, MAX_VERIFIER_WASM_BYTES);
    }
    if (!this.fetchImpl) {
      throw makeCodedError('ERR_NOSYS', 'no fetch or loadWasmBytes implementation provided');
    }
    const resp = await this.fetchImpl(this.wasmUrl);
    if (!resp || (typeof resp.ok === 'boolean' && !resp.ok)) {
      const st = resp && resp.status !== undefined ? resp.status : 'unknown';
      throw makeCodedError('ERR_IO', `failed to fetch verifier wasm (${st})`);
    }
    return readBoundedStream(resp, MAX_VERIFIER_WASM_BYTES);
  }

  async ensureLoaded() {
    if (this._inst) return this._inst;
    if (this._loadPromise) return this._loadPromise;
    this._loadPromise = (async () => {
      if (!HEX64_RE.test(this.expectedWasmSha256)) {
        throw makeCodedError('ERR_INTEGRITY', 'missing or malformed pinned expectedWasmSha256');
      }
      const wasmBytes = await this._fetchVerifierBytes();
      const actualSha = await sha256Hex(wasmBytes);
      if (actualSha !== this.expectedWasmSha256) {
        throw makeCodedError(
          'ERR_INTEGRITY',
          `alien_pkg_verify.wasm SHA-256 mismatch (expected ${this.expectedWasmSha256}, got ${actualSha})`,
        );
      }
      const schema = validateVerifierWasmZeroImports(wasmBytes);
      if (!schema.ok) {
        throw makeCodedError(schema.code, schema.err);
      }
      const mod = await WebAssembly.compile(wasmBytes);
      const inst = await WebAssembly.instantiate(mod, {});
      const e = inst.exports;
      const req = [
        'memory', 'alien_lib_init', 'pv_init', 'pv_buf_ptr',
        'pv_buf_cap', 'pv_out_ptr', 'pv_out_len', 'pv_verify_aospkg2',
      ];
      for (const name of req) {
        if (!e[name]) {
          throw makeCodedError('ERR_CORRUPT', `alien_pkg_verify.wasm missing export ${name}`);
        }
      }
      const initRc = Number(e.alien_lib_init());
      if (initRc !== 0) {
        throw makeCodedError('ERR_STATE', `alien_lib_init failed (${initRc})`);
      }
      const pvRc = Number(e.pv_init());
      if (pvRc !== 0) {
        throw makeCodedError('ERR_STATE', `pv_init failed (${pvRc})`);
      }
      this._inst = inst;
      return inst;
    })();
    try {
      return await this._loadPromise;
    } catch (err) {
      this._loadPromise = null;
      throw err;
    }
  }

  async verifyPackageBytes(rawPkgBytes, anchorObjOrStr) {
    const pkgBytes = toUint8Array(rawPkgBytes);
    if (pkgBytes.byteLength > this.maxPkgBytes) {
      return {
        ok: false,
        code: 'ERR_LIMIT',
        err: `AOSPKG2 exceeds ${this.maxPkgBytes} B cap`,
      };
    }
    const anchorStr = typeof anchorObjOrStr === 'string'
      ? anchorObjOrStr
      : JSON.stringify(anchorObjOrStr ?? {});
    const anchorBytes = TE.encode(anchorStr);
    const inst = await this.ensureLoaded();
    const e = inst.exports;
    const bufPtr = Number(e.pv_buf_ptr());
    const bufCap = Number(e.pv_buf_cap());
    if (bufPtr <= 0 || pkgBytes.byteLength + anchorBytes.byteLength > bufCap) {
      return {
        ok: false,
        code: 'ERR_LIMIT',
        err: 'package + anchor exceeds verifier scratch buffer capacity',
      };
    }
    const memIn = new Uint8Array(e.memory.buffer);
    memIn.set(pkgBytes, bufPtr);
    memIn.set(anchorBytes, bufPtr + pkgBytes.byteLength);
    e.pv_verify_aospkg2(
      0n,
      BigInt(pkgBytes.byteLength),
      BigInt(pkgBytes.byteLength),
      BigInt(anchorBytes.byteLength),
    );
    const outPtr = Number(e.pv_out_ptr());
    const outLen = Number(e.pv_out_len());
    const outBytes = new Uint8Array(e.memory.buffer, outPtr, outLen).slice();
    return JSON.parse(TD.decode(outBytes));
  }

  async verifyPackageStream(pkgSource, anchorObjOrStr) {
    let pkgBytes;
    try {
      pkgBytes = await readBoundedStream(pkgSource, this.maxPkgBytes);
    } catch (e) {
      if (e && e.code === 'ERR_LIMIT') {
        return { ok: false, code: 'ERR_LIMIT', err: e.message };
      }
      throw e;
    }
    return this.verifyPackageBytes(pkgBytes, anchorObjOrStr);
  }

  destroy() {
    this._inst = null;
    this._loadPromise = null;
  }
}

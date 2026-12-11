// examples/alien_os/desktop/web/desktop_store_bridge.mjs -- Lazy-loaded SHA-256-pinned
// AlienStore AOSPKG2 verifier bridge (`alien_pkg_verify.wasm`).
//
// Security invariants (docs/ALIEN-OS-DESKTOP-V2-DESIGN.md Sections 2.1, 2.2.3, 5 Wave V2-1):
//   - Zero network/CDN dependencies; pure ES module runnable in browsers and Node v24.
//   - Strict lazy loading (V2-COLD-0): ZERO fetch/compile on construction; generation-fenced ensureLoaded().
//   - Intrinsic private non-aliased byte copying (rejects SharedArrayBuffer, detached buffers, .slice() overrides).
//   - SHA-256 verification of alien_pkg_verify.wasm against pinned expectedWasmSha256 BEFORE compile.
//   - Pre-compile Wasm 1.0 check enforcing 0 imports, 1 defined memory definition, no Start, and exact export kinds.
//   - Single-buffer bounded streaming ingress (<= 2,097,152 B) checked BEFORE copying every chunk.

const TE = new TextEncoder();
const TD = new TextDecoder('utf-8', { fatal: true });
const HEX64_RE = /^[0-9a-f]{64}$/;

export const MAX_AOSPKG2_BYTES = 2097152;
const MAX_VERIFIER_WASM_BYTES = 4194304;
const MAX_ANCHOR_JSON_BYTES = 65536;
const MAX_REPORT_BYTES = 65536;

const TypedArrayProto = Object.getPrototypeOf(Uint8Array.prototype);
const typedArrayBufferGet = Object.getOwnPropertyDescriptor(TypedArrayProto, 'buffer').get;
const typedArrayByteOffsetGet = Object.getOwnPropertyDescriptor(TypedArrayProto, 'byteOffset').get;
const typedArrayByteLengthGet = Object.getOwnPropertyDescriptor(TypedArrayProto, 'byteLength').get;
const dataViewBufferGet = Object.getOwnPropertyDescriptor(DataView.prototype, 'buffer').get;
const dataViewByteOffsetGet = Object.getOwnPropertyDescriptor(DataView.prototype, 'byteOffset').get;
const dataViewByteLengthGet = Object.getOwnPropertyDescriptor(DataView.prototype, 'byteLength').get;
const arrayBufferByteLengthGet = Object.getOwnPropertyDescriptor(ArrayBuffer.prototype, 'byteLength').get;
const arrayBufferDetachedGet = Object.getOwnPropertyDescriptor(ArrayBuffer.prototype, 'detached')?.get ?? null;
const uint8Set = Uint8Array.prototype.set;

const REQUIRED_VERIFIER_FUNC_EXPORTS = [
  'alien_lib_init',
  'pv_init',
  'pv_buf_ptr',
  'pv_buf_cap',
  'pv_out_ptr',
  'pv_out_len',
  'pv_verify_aospkg2',
];

function makeCodedError(code, message) {
  const err = new Error(`${code}: ${message}`);
  err.code = code;
  return err;
}

function getArrayBufferLengthStrict(buf) {
  let len;
  try {
    len = arrayBufferByteLengthGet.call(buf);
  } catch (_) {
    throw makeCodedError('ERR_ARG', 'SharedArrayBuffer or non-ArrayBuffer backing store is forbidden');
  }
  if (arrayBufferDetachedGet && arrayBufferDetachedGet.call(buf)) {
    throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden');
  }
  return len;
}

function extractViewSpec(input) {
  if (input === null || typeof input !== 'object') {
    throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
  }
  try {
    const abLen = arrayBufferByteLengthGet.call(input);
    if (arrayBufferDetachedGet && arrayBufferDetachedGet.call(input)) {
      throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden');
    }
    return { buf: input, off: 0, len: abLen };
  } catch (e) {
    if (e && e.code === 'ERR_ARG') throw e;
  }
  try {
    const buf = dataViewBufferGet.call(input);
    const abLen = getArrayBufferLengthStrict(buf);
    const off = dataViewByteOffsetGet.call(input);
    const len = dataViewByteLengthGet.call(input);
    if (off < 0 || len < 0 || off > abLen || len > abLen - off) {
      throw makeCodedError('ERR_ARG', 'DataView bounds exceed backing ArrayBuffer');
    }
    return { buf, off, len };
  } catch (e) {
    if (e && e.code === 'ERR_ARG') throw e;
  }
  try {
    const buf = typedArrayBufferGet.call(input);
    const abLen = getArrayBufferLengthStrict(buf);
    const off = typedArrayByteOffsetGet.call(input);
    const len = typedArrayByteLengthGet.call(input);
    if (off < 0 || len < 0 || off > abLen || len > abLen - off) {
      throw makeCodedError('ERR_ARG', 'TypedArray bounds exceed backing ArrayBuffer');
    }
    return { buf, off, len };
  } catch (e) {
    if (e && e.code === 'ERR_ARG') throw e;
  }
  throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
}

function isBinaryInput(input) {
  if (input === null || typeof input !== 'object') return false;
  try { arrayBufferByteLengthGet.call(input); return true; } catch (_) {}
  try { dataViewBufferGet.call(input); return true; } catch (_) {}
  try { typedArrayBufferGet.call(input); return true; } catch (_) {}
  if (typeof SharedArrayBuffer === 'function' && input instanceof SharedArrayBuffer) return true;
  return false;
}

// Copy any non-shared ArrayBuffer or ArrayBufferView into a brand-new private fixed-length Uint8Array.
export function copyPrivateBytes(input, maxBytes = undefined) {
  const { buf, off, len } = extractViewSpec(input);
  if (maxBytes !== undefined && len > maxBytes) {
    throw makeCodedError('ERR_LIMIT', `input exceeds ${maxBytes} B cap (${len} B)`);
  }
  const out = new Uint8Array(new ArrayBuffer(len));
  if (len > 0) {
    uint8Set.call(out, new Uint8Array(buf, off, len), 0);
  }
  return out;
}

export async function sha256Hex(rawBytes) {
  const bytes = copyPrivateBytes(rawBytes);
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

function parseVerifierMemSection(bytes, start, end) {
  const [count, p0] = readLebU32(bytes, start, end);
  let pos = p0;
  for (let i = 0; i < count; i++) {
    if (pos >= end) throw makeCodedError('ERR_CORRUPT', 'truncated memory limits');
    const flags = bytes[pos++];
    if (flags !== 0 && flags !== 1) {
      throw makeCodedError('ERR_CORRUPT', `invalid memory limits flags ${flags}`);
    }
    const [mmin, p1] = readLebU32(bytes, pos, end);
    if (mmin > 1024) {
      throw makeCodedError('ERR_LIMIT', `verifier memory min pages ${mmin} exceeds 1024 cap`);
    }
    pos = p1;
    if (flags === 1) {
      const [mmax, p2] = readLebU32(bytes, pos, end);
      if (mmax < mmin || mmax > 1024) {
        throw makeCodedError('ERR_LIMIT', `verifier memory limits [${mmin}, ${mmax}] invalid or exceed 1024 cap`);
      }
      pos = p2;
    }
  }
  if (pos !== end) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in memory section');
  return count;
}

function parseVerifierExportSection(bytes, start, end) {
  const [count, p0] = readLebU32(bytes, start, end);
  let pos = p0;
  const exps = new Map();
  for (let i = 0; i < count; i++) {
    const [nlen, np] = readLebU32(bytes, pos, end);
    if (nlen > end - np) throw makeCodedError('ERR_CORRUPT', 'truncated export name');
    const name = TD.decode(bytes.subarray(np, np + nlen));
    const kp = np + nlen;
    if (kp >= end) throw makeCodedError('ERR_CORRUPT', 'truncated export kind');
    const kind = bytes[kp];
    const [, nxt] = readLebU32(bytes, kp + 1, end);
    if (exps.has(name)) throw makeCodedError('ERR_CORRUPT', `duplicate export ${name}`);
    exps.set(name, kind);
    pos = nxt;
  }
  if (pos !== end) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in export section');
  return exps;
}

// Verify alien_pkg_verify.wasm is valid Wasm 1.0 with 0 imports, 1 defined memory definition, no Start, and exact export kinds.
export function validateVerifierWasmZeroImports(rawBytes) {
  let bytes;
  try {
    bytes = copyPrivateBytes(rawBytes, MAX_VERIFIER_WASM_BYTES);
  } catch (e) {
    return { ok: false, code: e && e.code ? e.code : 'ERR_ARG', err: String(e && e.message ? e.message : e) };
  }
  if (
    bytes.length < 8 ||
    bytes[0] !== 0x00 || bytes[1] !== 0x61 || bytes[2] !== 0x73 || bytes[3] !== 0x6d ||
    bytes[4] !== 0x01 || bytes[5] !== 0x00 || bytes[6] !== 0x00 || bytes[7] !== 0x00
  ) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'invalid wasm 1.0 magic/version header' };
  }
  let pos = 8;
  let lastSec = 0;
  let impSecs = 0;
  let memSecs = 0;
  let memDefCount = 0;
  let exportsMap = null;
  const seen = new Set();
  try {
    while (pos < bytes.length) {
      const id = bytes[pos++];
      if (id > 11) return { ok: false, code: 'ERR_CORRUPT', err: `invalid wasm section id ${id}` };
      if (id !== 0) {
        if (seen.has(id)) return { ok: false, code: 'ERR_CORRUPT', err: `duplicate wasm section id ${id}` };
        if (id <= lastSec) return { ok: false, code: 'ERR_CORRUPT', err: `out-of-order wasm section id ${id}` };
        seen.add(id);
        lastSec = id;
      }
      const [sz, bodyStart] = readLebU32(bytes, pos, bytes.length);
      if (sz > bytes.length - bodyStart) {
        return { ok: false, code: 'ERR_CORRUPT', err: 'truncated wasm section' };
      }
      const bodyEnd = bodyStart + sz;
      if (id === 2) impSecs++;
      if (id === 5) {
        memSecs++;
        memDefCount = parseVerifierMemSection(bytes, bodyStart, bodyEnd);
      }
      if (id === 7) exportsMap = parseVerifierExportSection(bytes, bodyStart, bodyEnd);
      if (id === 8) return { ok: false, code: 'ERR_RIGHTS', err: 'start section 8 forbidden in verifier wasm' };
      pos = bodyEnd;
    }
  } catch (e) {
    return { ok: false, code: 'ERR_CORRUPT', err: String(e && e.message ? e.message : e) };
  }
  if (impSecs !== 0) {
    return { ok: false, code: 'ERR_RIGHTS', err: `verifier wasm must have 0 import sections, got ${impSecs}` };
  }
  if (memSecs !== 1 || memDefCount !== 1) {
    return {
      ok: false,
      code: 'ERR_RIGHTS',
      err: `verifier wasm must define exactly 1 memory (sections=${memSecs}, defs=${memDefCount})`,
    };
  }
  if (!exportsMap || exportsMap.get('memory') !== 2) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'verifier wasm must export memory as kind=2' };
  }
  for (const name of REQUIRED_VERIFIER_FUNC_EXPORTS) {
    if (exportsMap.get(name) !== 0) {
      return { ok: false, code: 'ERR_CORRUPT', err: `verifier wasm must export ${name} as FUNC (kind=0)` };
    }
  }
  return { ok: true, impSecs, memSecs, memDefCount };
}

// Single owned bounded buffer accumulator (never retains chunk arrays; checks len <= cap - used BEFORE copying).
class BoundedByteAccumulator {
  constructor(maxBytes) {
    this.maxBytes = maxBytes;
    this.buf = new Uint8Array(new ArrayBuffer(Math.min(65536, maxBytes)));
    this.used = 0;
  }

  append(chunk) {
    const { buf, off, len } = extractViewSpec(chunk);
    if (len === 0) return;
    if (len > this.maxBytes - this.used) {
      throw makeCodedError('ERR_LIMIT', `stream exceeds ${this.maxBytes} B cap before append`);
    }
    const needed = this.used + len;
    if (needed > this.buf.byteLength) {
      let nextCap = this.buf.byteLength || 1024;
      while (nextCap < needed) {
        nextCap = Math.min(this.maxBytes, nextCap * 2);
      }
      const next = new Uint8Array(new ArrayBuffer(nextCap));
      if (this.used > 0) {
        uint8Set.call(next, this.buf.subarray(0, this.used), 0);
      }
      this.buf = next;
    }
    uint8Set.call(this.buf, new Uint8Array(buf, off, len), this.used);
    this.used = needed;
  }

  finish() {
    if (this.used === this.buf.byteLength) return this.buf;
    const out = new Uint8Array(new ArrayBuffer(this.used));
    if (this.used > 0) {
      uint8Set.call(out, this.buf.subarray(0, this.used), 0);
    }
    return out;
  }
}

// Accumulate bytes from a stream/iterable/buffer enforcing len <= maxBytes - used BEFORE copying.
export async function readBoundedStream(source, maxBytes = MAX_AOSPKG2_BYTES) {
  if (!Number.isInteger(maxBytes) || maxBytes < 1) {
    throw makeCodedError('ERR_ARG', 'maxBytes must be a positive integer');
  }
  if (isBinaryInput(source)) {
    return copyPrivateBytes(source, maxBytes);
  }
  if (source && typeof source === 'object' && source.body && typeof source.body.getReader === 'function') {
    return readBoundedStream(source.body, maxBytes);
  }
  if (source && typeof source === 'object' && typeof source.getReader === 'function') {
    const reader = source.getReader();
    const acc = new BoundedByteAccumulator(maxBytes);
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        try {
          acc.append(value);
        } catch (err) {
          if (err && err.code === 'ERR_LIMIT') {
            try { await reader.cancel('ERR_LIMIT'); } catch (_) {}
          }
          throw err;
        }
      }
    } finally {
      try { reader.releaseLock(); } catch (_) {}
    }
    return acc.finish();
  }
  if (source && typeof source[Symbol.asyncIterator] === 'function') {
    const acc = new BoundedByteAccumulator(maxBytes);
    for await (const item of source) {
      acc.append(item);
    }
    return acc.finish();
  }
  if (source && typeof source[Symbol.iterator] === 'function') {
    const acc = new BoundedByteAccumulator(maxBytes);
    for (const item of source) {
      acc.append(item);
    }
    return acc.finish();
  }
  throw makeCodedError('ERR_ARG', 'unsupported package stream source');
}

function encodeAnchorBounded(anchorObjOrStr) {
  let anchorStr;
  if (typeof anchorObjOrStr === 'string') {
    anchorStr = anchorObjOrStr;
  } else {
    try {
      anchorStr = JSON.stringify(anchorObjOrStr ?? {});
    } catch (_) {
      return { ok: false, code: 'ERR_ANCHOR', err: 'anchor JSON serialization failed' };
    }
    if (typeof anchorStr !== 'string') {
      return { ok: false, code: 'ERR_ANCHOR', err: 'anchor JSON must serialize to a string' };
    }
  }
  if (anchorStr.length > MAX_ANCHOR_JSON_BYTES) {
    return { ok: false, code: 'ERR_LIMIT', err: `anchor JSON exceeds ${MAX_ANCHOR_JSON_BYTES} B cap` };
  }
  const anchorBytes = TE.encode(anchorStr);
  if (anchorBytes.byteLength > MAX_ANCHOR_JSON_BYTES) {
    return { ok: false, code: 'ERR_LIMIT', err: `anchor JSON exceeds ${MAX_ANCHOR_JSON_BYTES} B cap` };
  }
  return { ok: true, bytes: anchorBytes };
}

function extractAospkg2Parts(pkgBytes) {
  if (pkgBytes.byteLength < 17) return null;
  const dv = new DataView(pkgBytes.buffer, pkgBytes.byteOffset, pkgBytes.byteLength);
  const sbLen = dv.getUint32(9, true);
  if (sbLen < 4 || sbLen > pkgBytes.byteLength - 17) return null;
  const aosaLen = dv.getUint32(13, true);
  if (aosaLen <= 0 || aosaLen > sbLen - 4) return null;
  const wasmOff = 17 + aosaLen;
  const wasmLen = sbLen - 4 - aosaLen;
  if (wasmLen <= 0 || wasmOff + wasmLen > pkgBytes.byteLength) return null;
  return {
    aosaBytes: pkgBytes.subarray(17, wasmOff),
    wasmPayload: pkgBytes.subarray(wasmOff, wasmOff + wasmLen),
  };
}

function extractExpectedAnchorKeyId(anchorObjOrStr) {
  if (anchorObjOrStr && typeof anchorObjOrStr === 'object' && typeof anchorObjOrStr.key_id === 'string') {
    return anchorObjOrStr.key_id;
  }
  if (typeof anchorObjOrStr === 'string') {
    try {
      const parsed = JSON.parse(anchorObjOrStr);
      if (parsed && typeof parsed === 'object' && typeof parsed.key_id === 'string') {
        return parsed.key_id;
      }
    } catch (_) {}
  }
  return '';
}

async function validateOkReportAndPayload(report, pkgBytes, expectedAnchorKeyId) {
  if (
    report.code !== 'OK' ||
    typeof report.manifest_sha256 !== 'string' || !HEX64_RE.test(report.manifest_sha256) ||
    typeof report.wasm_sha256 !== 'string' || !HEX64_RE.test(report.wasm_sha256) ||
    typeof report.anchor_key_id !== 'string' || !HEX64_RE.test(report.anchor_key_id) ||
    (expectedAnchorKeyId && report.anchor_key_id !== expectedAnchorKeyId) ||
    report.tc1_ok !== 1 ||
    !Number.isInteger(report.thr_store) || report.thr_store < 1 ||
    !Number.isInteger(report.n_store) || report.n_store < report.thr_store ||
    report.trust_class !== 2 ||
    report.sig_policy !== 1 ||
    report.anchor_id_ok !== 1 ||
    !Number.isInteger(report.wasm_len) || report.wasm_len <= 0
  ) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'verifier ok report failed required field invariants' };
  }
  const parts = extractAospkg2Parts(pkgBytes);
  if (!parts || parts.wasmPayload.byteLength !== report.wasm_len) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'verified wasm payload length mismatch' };
  }
  const actualManSha = await sha256Hex(parts.aosaBytes);
  if (actualManSha !== report.manifest_sha256) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'verified manifest AOSA1 SHA-256 mismatch' };
  }
  const actualWasmSha = await sha256Hex(parts.wasmPayload);
  if (actualWasmSha !== report.wasm_sha256) {
    return { ok: false, code: 'ERR_CORRUPT', err: 'verified wasm payload SHA-256 mismatch' };
  }
  if (!WebAssembly.validate(parts.wasmPayload)) {
    return { ok: false, code: 'ERR_WASM_ABI', err: 'WebAssembly.validate rejected verified wasm payload' };
  }
  return report;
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
    this._gen = 0;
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
    const gen = this._gen;
    const loadP = (async () => {
      if (!HEX64_RE.test(this.expectedWasmSha256)) {
        throw makeCodedError('ERR_INTEGRITY', 'missing or malformed pinned expectedWasmSha256');
      }
      const rawWasmBytes = await this._fetchVerifierBytes();
      if (gen !== this._gen) {
        throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load');
      }
      const wasmBytes = copyPrivateBytes(rawWasmBytes, MAX_VERIFIER_WASM_BYTES);
      const actualSha = await sha256Hex(wasmBytes);
      if (gen !== this._gen) {
        throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load');
      }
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
      if (gen !== this._gen) {
        throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load');
      }
      const inst = await WebAssembly.instantiate(mod, {});
      if (gen !== this._gen) {
        throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load');
      }
      const e = inst.exports;
      if (!(e.memory instanceof WebAssembly.Memory)) {
        throw makeCodedError('ERR_CORRUPT', 'alien_pkg_verify.wasm missing WebAssembly.Memory export');
      }
      for (const name of REQUIRED_VERIFIER_FUNC_EXPORTS) {
        if (typeof e[name] !== 'function') {
          throw makeCodedError('ERR_CORRUPT', `alien_pkg_verify.wasm missing function export ${name}`);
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
      if (gen !== this._gen) {
        throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load');
      }
      this._inst = inst;
      return inst;
    })();
    this._loadPromise = loadP;
    try {
      return await loadP;
    } catch (err) {
      if (gen === this._gen && this._loadPromise === loadP) {
        this._loadPromise = null;
      }
      throw err;
    }
  }

  async verifyPackageBytes(rawPkgBytes, anchorObjOrStr) {
    let pkgBytes;
    try {
      pkgBytes = copyPrivateBytes(rawPkgBytes, this.maxPkgBytes);
    } catch (e) {
      if (e && e.code === 'ERR_LIMIT') {
        return { ok: false, code: 'ERR_LIMIT', err: e.message };
      }
      throw e;
    }
    const ancEnc = encodeAnchorBounded(anchorObjOrStr);
    if (!ancEnc.ok) {
      return { ok: false, code: ancEnc.code, err: ancEnc.err };
    }
    const anchorBytes = ancEnc.bytes;
    const inst = await this.ensureLoaded();
    const e = inst.exports;
    const bufPtr = Number(e.pv_buf_ptr());
    const bufCap = Number(e.pv_buf_cap());
    const memLenIn = e.memory.buffer.byteLength;
    if (
      !Number.isInteger(bufPtr) || !Number.isInteger(bufCap) ||
      bufPtr <= 0 || bufCap <= 0 || bufPtr > memLenIn || bufCap > memLenIn - bufPtr ||
      pkgBytes.byteLength > bufCap || anchorBytes.byteLength > bufCap - pkgBytes.byteLength
    ) {
      return {
        ok: false,
        code: 'ERR_LIMIT',
        err: 'package + anchor exceeds verifier scratch buffer capacity',
      };
    }
    const memIn = new Uint8Array(e.memory.buffer);
    uint8Set.call(memIn, pkgBytes, bufPtr);
    uint8Set.call(memIn, anchorBytes, bufPtr + pkgBytes.byteLength);
    const rc = Number(e.pv_verify_aospkg2(
      0n,
      BigInt(pkgBytes.byteLength),
      BigInt(pkgBytes.byteLength),
      BigInt(anchorBytes.byteLength),
    ));
    if (rc !== 0 && rc !== 1) {
      return { ok: false, code: 'ERR_CORRUPT', err: `verifier returned invalid status code ${rc}` };
    }
    const memLenOut = e.memory.buffer.byteLength;
    const outPtr = Number(e.pv_out_ptr());
    const outLen = Number(e.pv_out_len());
    if (
      !Number.isInteger(outPtr) || !Number.isInteger(outLen) ||
      outPtr < 0 || outLen <= 0 || outLen > MAX_REPORT_BYTES ||
      outPtr > memLenOut || outLen > memLenOut - outPtr
    ) {
      return { ok: false, code: 'ERR_CORRUPT', err: 'verifier output buffer slice out of bounds' };
    }
    let report;
    try {
      const outBytes = new Uint8Array(new ArrayBuffer(outLen));
      uint8Set.call(outBytes, new Uint8Array(e.memory.buffer, outPtr, outLen), 0);
      report = JSON.parse(TD.decode(outBytes));
    } catch (err) {
      return {
        ok: false,
        code: 'ERR_CORRUPT',
        err: `invalid verifier report JSON: ${String(err && err.message ? err.message : err)}`,
      };
    }
    if (!report || typeof report !== 'object' || typeof report.ok !== 'boolean' || report.ok !== (rc === 1)) {
      return { ok: false, code: 'ERR_CORRUPT', err: 'verifier report ok flag disagrees with return code' };
    }
    if (rc === 1) {
      return validateOkReportAndPayload(report, pkgBytes, extractExpectedAnchorKeyId(anchorObjOrStr));
    }
    return report;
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
    this._gen++;
    this._inst = null;
    this._loadPromise = null;
  }
}

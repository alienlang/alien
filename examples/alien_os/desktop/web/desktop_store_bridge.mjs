// examples/alien_os/desktop/web/desktop_store_bridge.mjs -- Lazy-loaded SHA-256-pinned
// AlienStore AOSPKG2 verifier bridge (`alien_pkg_verify.wasm`).

import { HEX64_RE, sha256HexBrowser, readLebU32, makeCodedError } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { fatal: true });
export const MAX_AOSPKG2_BYTES = 2097152;
const MAX_VERIFIER_WASM_BYTES = 4194304, MAX_ANCHOR_JSON_BYTES = 65536, MAX_REPORT_BYTES = 65536;
const getDesc = (p, k) => Object.getOwnPropertyDescriptor(p, k)?.get ?? null;
const taProto = Object.getPrototypeOf(Uint8Array.prototype), uint8Set = Uint8Array.prototype.set;
const taBuf = getDesc(taProto, 'buffer'), taOff = getDesc(taProto, 'byteOffset'), taLen = getDesc(taProto, 'byteLength');
const dvBuf = getDesc(DataView.prototype, 'buffer'), dvOff = getDesc(DataView.prototype, 'byteOffset'), dvLen = getDesc(DataView.prototype, 'byteLength');
const abLen = getDesc(ArrayBuffer.prototype, 'byteLength'), abDetached = getDesc(ArrayBuffer.prototype, 'detached');
const REQUIRED_VERIFIER_FUNC_EXPORTS = ['alien_lib_init', 'pv_init', 'pv_buf_ptr', 'pv_buf_cap', 'pv_out_ptr', 'pv_out_len', 'pv_verify_aospkg2'];
const isHex64 = (v) => typeof v === 'string' && HEX64_RE.test(v), fail = (code, err) => ({ ok: false, code, err });

function getArrayBufferLengthStrict(buf) {
  let len; try { len = abLen.call(buf); } catch (_) { throw makeCodedError('ERR_ARG', 'SharedArrayBuffer or non-ArrayBuffer backing store is forbidden'); }
  if (abDetached?.call(buf)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden');
  return len;
}
function extractViewSpec(input) {
  if (input === null || typeof input !== 'object') throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
  try { const len = abLen.call(input); if (abDetached?.call(input)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden'); return { buf: input, off: 0, len }; } catch (e) { if (e?.code === 'ERR_ARG') throw e; }
  for (const [gBuf, gOff, gLen, name] of [[dvBuf, dvOff, dvLen, 'DataView'], [taBuf, taOff, taLen, 'TypedArray']]) {
    try {
      const buf = gBuf.call(input), backing = getArrayBufferLengthStrict(buf), off = gOff.call(input), len = gLen.call(input);
      if (off < 0 || len < 0 || off > backing || len > backing - off) throw makeCodedError('ERR_ARG', `${name} bounds exceed backing ArrayBuffer`);
      return { buf, off, len };
    } catch (e) { if (e?.code === 'ERR_ARG') throw e; }
  }
  throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
}
function isBinaryInput(input) {
  if (input === null || typeof input !== 'object') return false;
  for (const g of [abLen, dvBuf, taBuf]) { try { g.call(input); return true; } catch (_) {} }
  return typeof SharedArrayBuffer === 'function' && input instanceof SharedArrayBuffer;
}
export function copyPrivateBytes(input, maxBytes = undefined) {
  const { buf, off, len } = extractViewSpec(input);
  if (maxBytes !== undefined && len > maxBytes) throw makeCodedError('ERR_LIMIT', `input exceeds ${maxBytes} B cap (${len} B)`);
  const out = new Uint8Array(new ArrayBuffer(len)); if (len > 0) uint8Set.call(out, new Uint8Array(buf, off, len), 0); return out;
}
export const sha256Hex = async (rawBytes) => sha256HexBrowser(copyPrivateBytes(rawBytes));

function parseVerifierMemSection(bytes, start, end) {
  let [count, pos] = readLebU32(bytes, start, end);
  for (let i = 0; i < count; i++) {
    if (pos >= end) throw makeCodedError('ERR_CORRUPT', 'truncated memory limits');
    const flags = bytes[pos++]; if (flags !== 0 && flags !== 1) throw makeCodedError('ERR_CORRUPT', `invalid memory limits flags ${flags}`);
    let mmin; [mmin, pos] = readLebU32(bytes, pos, end); if (mmin > 1024) throw makeCodedError('ERR_LIMIT', `verifier memory min pages ${mmin} exceeds 1024 cap`);
    if (flags === 1) { let mmax; [mmax, pos] = readLebU32(bytes, pos, end); if (mmax < mmin || mmax > 1024) throw makeCodedError('ERR_LIMIT', `verifier memory limits [${mmin}, ${mmax}] invalid or exceed 1024 cap`); }
  }
  if (pos !== end) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in memory section'); return count;
}
function parseVerifierExportSection(bytes, start, end) {
  let [count, pos] = readLebU32(bytes, start, end); const exps = new Map();
  for (let i = 0; i < count; i++) {
    const [nlen, np] = readLebU32(bytes, pos, end); if (nlen > end - np) throw makeCodedError('ERR_CORRUPT', 'truncated export name');
    const name = TD.decode(bytes.subarray(np, np + nlen)), kp = np + nlen; if (kp >= end) throw makeCodedError('ERR_CORRUPT', 'truncated export kind');
    const kind = bytes[kp], [, nxt] = readLebU32(bytes, kp + 1, end); if (exps.has(name)) throw makeCodedError('ERR_CORRUPT', `duplicate export ${name}`);
    exps.set(name, kind); pos = nxt;
  }
  if (pos !== end) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in export section'); return exps;
}
export function validateVerifierWasmZeroImports(rawBytes) {
  let bytes; try { bytes = copyPrivateBytes(rawBytes, MAX_VERIFIER_WASM_BYTES); } catch (e) { return fail(e?.code || 'ERR_ARG', String(e?.message || e)); }
  if (bytes.length < 8 || [0, 0x61, 0x73, 0x6d, 1, 0, 0, 0].some((b, i) => bytes[i] !== b)) return fail('ERR_CORRUPT', 'invalid wasm 1.0 magic/version header');
  let pos = 8, lastSec = 0, impSecs = 0, memSecs = 0, memDefCount = 0, exportsMap = null; const seen = new Set();
  try {
    while (pos < bytes.length) {
      const id = bytes[pos++]; if (id > 11) return fail('ERR_CORRUPT', `invalid wasm section id ${id}`);
      if (id !== 0) { if (seen.has(id)) return fail('ERR_CORRUPT', `duplicate wasm section id ${id}`); if (id <= lastSec) return fail('ERR_CORRUPT', `out-of-order wasm section id ${id}`); seen.add(id); lastSec = id; }
      const [sz, bodyStart] = readLebU32(bytes, pos, bytes.length); if (sz > bytes.length - bodyStart) return fail('ERR_CORRUPT', 'truncated wasm section');
      const bodyEnd = bodyStart + sz;
      if (id === 2) impSecs++; else if (id === 5) { memSecs++; memDefCount = parseVerifierMemSection(bytes, bodyStart, bodyEnd); }
      else if (id === 7) exportsMap = parseVerifierExportSection(bytes, bodyStart, bodyEnd); else if (id === 8) return fail('ERR_RIGHTS', 'start section 8 forbidden in verifier wasm');
      pos = bodyEnd;
    }
  } catch (e) { return fail('ERR_CORRUPT', String(e?.message || e)); }
  if (impSecs !== 0) return fail('ERR_RIGHTS', `verifier wasm must have 0 import sections, got ${impSecs}`);
  if (memSecs !== 1 || memDefCount !== 1) return fail('ERR_RIGHTS', `verifier wasm must define exactly 1 memory (sections=${memSecs}, defs=${memDefCount})`);
  if (!exportsMap || exportsMap.get('memory') !== 2) return fail('ERR_CORRUPT', 'verifier wasm must export memory as kind=2');
  for (const name of REQUIRED_VERIFIER_FUNC_EXPORTS) if (exportsMap.get(name) !== 0) return fail('ERR_CORRUPT', `verifier wasm must export ${name} as FUNC (kind=0)`);
  return { ok: true, impSecs, memSecs, memDefCount };
}

class BoundedByteAccumulator {
  constructor(maxBytes) { this.maxBytes = maxBytes; this.buf = new Uint8Array(new ArrayBuffer(Math.min(65536, maxBytes))); this.used = 0; }
  append(chunk) {
    const { buf, off, len } = extractViewSpec(chunk); if (len === 0) return;
    if (len > this.maxBytes - this.used) throw makeCodedError('ERR_LIMIT', `stream exceeds ${this.maxBytes} B cap before append`);
    const needed = this.used + len;
    if (needed > this.buf.byteLength) {
      let nextCap = this.buf.byteLength || 1024; while (nextCap < needed) nextCap = Math.min(this.maxBytes, nextCap * 2);
      const next = new Uint8Array(new ArrayBuffer(nextCap)); if (this.used > 0) uint8Set.call(next, this.buf.subarray(0, this.used), 0); this.buf = next;
    }
    uint8Set.call(this.buf, new Uint8Array(buf, off, len), this.used); this.used = needed;
  }
  finish() { if (this.used === this.buf.byteLength) return this.buf; const out = new Uint8Array(new ArrayBuffer(this.used)); if (this.used > 0) uint8Set.call(out, this.buf.subarray(0, this.used), 0); return out; }
}

export async function readBoundedStream(source, maxBytes = MAX_AOSPKG2_BYTES) {
  if (!Number.isInteger(maxBytes) || maxBytes < 1) throw makeCodedError('ERR_ARG', 'maxBytes must be a positive integer');
  if (isBinaryInput(source)) return copyPrivateBytes(source, maxBytes);
  if (typeof source?.body?.getReader === 'function') return readBoundedStream(source.body, maxBytes);
  const acc = new BoundedByteAccumulator(maxBytes);
  if (typeof source?.getReader === 'function') {
    const reader = source.getReader();
    try { for (;;) { const { done, value } = await reader.read(); if (done) break; try { acc.append(value); } catch (err) { if (err?.code === 'ERR_LIMIT') try { await reader.cancel('ERR_LIMIT'); } catch (_) {} throw err; } } }
    finally { try { reader.releaseLock(); } catch (_) {} }
    return acc.finish();
  }
  if (typeof source?.[Symbol.asyncIterator] === 'function') { for await (const item of source) acc.append(item); return acc.finish(); }
  if (typeof source?.[Symbol.iterator] === 'function') { for (const item of source) acc.append(item); return acc.finish(); }
  throw makeCodedError('ERR_ARG', 'unsupported package stream source');
}

function encodeAnchorBounded(a) {
  let s; if (typeof a === 'string') s = a; else { try { s = JSON.stringify(a ?? {}); } catch (_) { return fail('ERR_ANCHOR', 'anchor JSON serialization failed'); } if (typeof s !== 'string') return fail('ERR_ANCHOR', 'anchor JSON must serialize to a string'); }
  if (s.length > MAX_ANCHOR_JSON_BYTES) return fail('ERR_LIMIT', `anchor JSON exceeds ${MAX_ANCHOR_JSON_BYTES} B cap`);
  const bytes = TE.encode(s); return bytes.byteLength > MAX_ANCHOR_JSON_BYTES ? fail('ERR_LIMIT', `anchor JSON exceeds ${MAX_ANCHOR_JSON_BYTES} B cap`) : { ok: true, bytes };
}
function extractAospkg2Parts(pkg) {
  if (pkg.byteLength < 17) return null;
  const dv = new DataView(pkg.buffer, pkg.byteOffset, pkg.byteLength), sbLen = dv.getUint32(9, true);
  if (sbLen < 4 || sbLen > pkg.byteLength - 17) return null;
  const aosaLen = dv.getUint32(13, true), wasmOff = 17 + aosaLen, wasmLen = sbLen - 4 - aosaLen;
  return (aosaLen <= 0 || aosaLen > sbLen - 4 || wasmLen <= 0 || wasmOff + wasmLen > pkg.byteLength) ? null : { aosaBytes: pkg.subarray(17, wasmOff), wasmPayload: pkg.subarray(wasmOff, wasmOff + wasmLen) };
}
function extractExpectedAnchorKeyId(a) { if (typeof a?.key_id === 'string') return a.key_id; if (typeof a === 'string') try { const p = JSON.parse(a); if (typeof p?.key_id === 'string') return p.key_id; } catch (_) {} return ''; }

async function validateOkReportAndPayload(report, pkgBytes, expectedKeyId) {
  if (report.code !== 'OK' || !isHex64(report.manifest_sha256) || !isHex64(report.wasm_sha256) || !isHex64(report.anchor_key_id) ||
      (expectedKeyId && report.anchor_key_id !== expectedKeyId) || report.tc1_ok !== 1 || !Number.isInteger(report.thr_store) || report.thr_store < 1 ||
      !Number.isInteger(report.n_store) || report.n_store < report.thr_store || report.trust_class !== 2 || report.sig_policy !== 1 || report.anchor_id_ok !== 1 || !Number.isInteger(report.wasm_len) || report.wasm_len <= 0) {
    return fail('ERR_CORRUPT', 'verifier ok report failed required field invariants');
  }
  const parts = extractAospkg2Parts(pkgBytes); if (!parts || parts.wasmPayload.byteLength !== report.wasm_len) return fail('ERR_CORRUPT', 'verified wasm payload length mismatch');
  if ((await sha256Hex(parts.aosaBytes)) !== report.manifest_sha256) return fail('ERR_CORRUPT', 'verified manifest AOSA1 SHA-256 mismatch');
  if ((await sha256Hex(parts.wasmPayload)) !== report.wasm_sha256) return fail('ERR_CORRUPT', 'verified wasm payload SHA-256 mismatch');
  return WebAssembly.validate(parts.wasmPayload) ? report : fail('ERR_WASM_ABI', 'WebAssembly.validate rejected verified wasm payload');
}

export class DesktopStoreBridge {
  constructor(opts = {}) {
    Object.assign(this, {
      wasmUrl: opts.wasmUrl || './alien_pkg_verify.wasm', expectedWasmSha256: typeof opts.expectedWasmSha256 === 'string' ? opts.expectedWasmSha256.toLowerCase() : '',
      loadWasmBytes: typeof opts.loadWasmBytes === 'function' ? opts.loadWasmBytes : null,
      fetchImpl: typeof opts.fetchImpl === 'function' ? opts.fetchImpl : (typeof globalThis.fetch === 'function' ? globalThis.fetch.bind(globalThis) : null),
      maxPkgBytes: Number.isInteger(opts.maxPkgBytes) && opts.maxPkgBytes > 0 ? Math.min(opts.maxPkgBytes, MAX_AOSPKG2_BYTES) : MAX_AOSPKG2_BYTES,
      _inst: null, _loadPromise: null, _fetchCount: 0, _gen: 0,
    });
  }
  isLoaded() { return this._inst !== null; }
  fetchCount() { return this._fetchCount; }
  destroy() { this._gen++; this._inst = null; this._loadPromise = null; }
  async _fetchVerifierBytes() {
    this._fetchCount++;
    if (this.loadWasmBytes) return readBoundedStream(await this.loadWasmBytes(this.wasmUrl), MAX_VERIFIER_WASM_BYTES);
    if (!this.fetchImpl) throw makeCodedError('ERR_NOSYS', 'no fetch or loadWasmBytes implementation provided');
    const resp = await this.fetchImpl(this.wasmUrl);
    if (!resp || (typeof resp.ok === 'boolean' && !resp.ok)) throw makeCodedError('ERR_IO', `failed to fetch verifier wasm (${resp?.status ?? 'unknown'})`);
    return readBoundedStream(resp, MAX_VERIFIER_WASM_BYTES);
  }
  async ensureLoaded() {
    if (this._inst) return this._inst; if (this._loadPromise) return this._loadPromise;
    const gen = this._gen, checkLive = () => { if (gen !== this._gen) throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load'); };
    const loadP = (async () => {
      if (!HEX64_RE.test(this.expectedWasmSha256)) throw makeCodedError('ERR_INTEGRITY', 'missing or malformed pinned expectedWasmSha256');
      const wasmBytes = copyPrivateBytes(await this._fetchVerifierBytes(), MAX_VERIFIER_WASM_BYTES); checkLive();
      const actualSha = await sha256Hex(wasmBytes); checkLive();
      if (actualSha !== this.expectedWasmSha256) throw makeCodedError('ERR_INTEGRITY', `alien_pkg_verify.wasm SHA-256 mismatch (expected ${this.expectedWasmSha256}, got ${actualSha})`);
      const schema = validateVerifierWasmZeroImports(wasmBytes); if (!schema.ok) throw makeCodedError(schema.code, schema.err);
      const inst = await WebAssembly.instantiate(await WebAssembly.compile(wasmBytes), {}); checkLive();
      const e = inst.exports; if (!(e.memory instanceof WebAssembly.Memory)) throw makeCodedError('ERR_CORRUPT', 'alien_pkg_verify.wasm missing WebAssembly.Memory export');
      for (const name of REQUIRED_VERIFIER_FUNC_EXPORTS) if (typeof e[name] !== 'function') throw makeCodedError('ERR_CORRUPT', `alien_pkg_verify.wasm missing function export ${name}`);
      const initRc = Number(e.alien_lib_init()); if (initRc !== 0) throw makeCodedError('ERR_STATE', `alien_lib_init failed (${initRc})`);
      const pvRc = Number(e.pv_init()); if (pvRc !== 0) throw makeCodedError('ERR_STATE', `pv_init failed (${pvRc})`);
      checkLive(); return (this._inst = inst);
    })();
    this._loadPromise = loadP;
    try { return await loadP; } catch (err) { if (gen === this._gen && this._loadPromise === loadP) this._loadPromise = null; throw err; }
  }
  async verifyPackageBytes(rawPkgBytes, anchorObjOrStr) {
    let pkgBytes; try { pkgBytes = copyPrivateBytes(rawPkgBytes, this.maxPkgBytes); } catch (e) { if (e?.code === 'ERR_LIMIT') return fail('ERR_LIMIT', e.message); throw e; }
    const ancEnc = encodeAnchorBounded(anchorObjOrStr); if (!ancEnc.ok) return fail(ancEnc.code, ancEnc.err);
    const anchorBytes = ancEnc.bytes, e = (await this.ensureLoaded()).exports, bufPtr = Number(e.pv_buf_ptr()), bufCap = Number(e.pv_buf_cap()), memLenIn = e.memory.buffer.byteLength;
    if (!Number.isInteger(bufPtr) || !Number.isInteger(bufCap) || bufPtr <= 0 || bufCap <= 0 || bufPtr > memLenIn || bufCap > memLenIn - bufPtr || pkgBytes.byteLength > bufCap || anchorBytes.byteLength > bufCap - pkgBytes.byteLength) return fail('ERR_LIMIT', 'package + anchor exceeds verifier scratch buffer capacity');
    const memIn = new Uint8Array(e.memory.buffer); uint8Set.call(memIn, pkgBytes, bufPtr); uint8Set.call(memIn, anchorBytes, bufPtr + pkgBytes.byteLength);
    const rc = Number(e.pv_verify_aospkg2(0n, BigInt(pkgBytes.byteLength), BigInt(pkgBytes.byteLength), BigInt(anchorBytes.byteLength)));
    if (rc !== 0 && rc !== 1) return fail('ERR_CORRUPT', `verifier returned invalid status code ${rc}`);
    const memLenOut = e.memory.buffer.byteLength, outPtr = Number(e.pv_out_ptr()), outLen = Number(e.pv_out_len());
    if (!Number.isInteger(outPtr) || !Number.isInteger(outLen) || outPtr < 0 || outLen <= 0 || outLen > MAX_REPORT_BYTES || outPtr > memLenOut || outLen > memLenOut - outPtr) return fail('ERR_CORRUPT', 'verifier output buffer slice out of bounds');
    let report;
    try { const outBytes = new Uint8Array(new ArrayBuffer(outLen)); uint8Set.call(outBytes, new Uint8Array(e.memory.buffer, outPtr, outLen), 0); report = JSON.parse(TD.decode(outBytes)); }
    catch (err) { return fail('ERR_CORRUPT', `invalid verifier report JSON: ${String(err?.message || err)}`); }
    if (!report || typeof report !== 'object' || typeof report.ok !== 'boolean' || report.ok !== (rc === 1)) return fail('ERR_CORRUPT', 'verifier report ok flag disagrees with return code');
    return rc === 1 ? validateOkReportAndPayload(report, pkgBytes, extractExpectedAnchorKeyId(anchorObjOrStr)) : report;
  }
  async verifyPackageStream(pkgSource, anchorObjOrStr) {
    let pkgBytes; try { pkgBytes = await readBoundedStream(pkgSource, this.maxPkgBytes); } catch (e) { if (e?.code === 'ERR_LIMIT') return fail('ERR_LIMIT', e.message); throw e; }
    return this.verifyPackageBytes(pkgBytes, anchorObjOrStr);
  }
}

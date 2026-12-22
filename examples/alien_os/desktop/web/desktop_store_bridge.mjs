// examples/alien_os/desktop/web/desktop_store_bridge.mjs -- Lazy SHA-256-pinned AlienStore AOSPKG2 verifier bridge.
import { HEX64_RE, sha256HexBrowser, readLebU32, makeCodedError } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { fatal: true });
export const MAX_AOSPKG2_BYTES = 2097152;
const MAX_WASM = 4194304, MAX_ANC = 65536, MAX_REP = 65536, gd = (p, k) => Object.getOwnPropertyDescriptor(p, k)?.get ?? null, taP = Object.getPrototypeOf(Uint8Array.prototype), u8Set = Uint8Array.prototype.set;
const [taB, taO, taL] = [gd(taP, 'buffer'), gd(taP, 'byteOffset'), gd(taP, 'byteLength')], [dvB, dvO, dvL] = [gd(DataView.prototype, 'buffer'), gd(DataView.prototype, 'byteOffset'), gd(DataView.prototype, 'byteLength')], [abL,
  abD] = [gd(ArrayBuffer.prototype, 'byteLength'), gd(ArrayBuffer.prototype, 'detached')];
const REQ_EXPS = ['alien_lib_init', 'pv_init', 'pv_buf_ptr', 'pv_buf_cap', 'pv_out_ptr', 'pv_out_len', 'pv_verify_aospkg2'], isHex64 = (v) => typeof v === 'string' && HEX64_RE.test(v), fail = (code, err) => ({ ok: false, code, err });

function viewSpec(inp) {
  if (!inp || typeof inp !== 'object') throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
  const abStrict = (b) => { let l;
    try { l = abL.call(b); } catch (_) { throw makeCodedError('ERR_ARG', 'SharedArrayBuffer or non-ArrayBuffer backing store is forbidden'); } if (abD?.call(b)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden');
    return l; };
  try { const len = abL.call(inp); if (abD?.call(inp)) throw makeCodedError('ERR_ARG', 'detached ArrayBuffer is forbidden'); return { buf: inp, off: 0, len }; } catch (e) { if (e?.code === 'ERR_ARG') throw e; }
  for (const [gB, gO, gL, nm] of [[dvB, dvO, dvL, 'DataView'], [taB, taO, taL, 'TypedArray']]) { try { const buf = gB.call(inp), bak = abStrict(buf), off = gO.call(inp), len = gL.call(inp);
    if (off < 0 || len < 0 || off > bak || len > bak - off) throw makeCodedError('ERR_ARG', `${nm} bounds exceed backing ArrayBuffer`); return { buf, off, len }; } catch (e) { if (e?.code === 'ERR_ARG') throw e; } }
  throw makeCodedError('ERR_ARG', 'byte input must be a non-shared ArrayBuffer or ArrayBufferView');
}
const isBin = (x) => Boolean(x && typeof x === 'object' && ([abL, dvB, taB].some((g) => { try { g.call(x); return true; } catch (_) { return false; } }) || (typeof SharedArrayBuffer === 'function' && x instanceof SharedArrayBuffer)));
export function copyPrivateBytes(inp, maxB = undefined) { const { buf, off, len } = viewSpec(inp); if (maxB !== undefined && len > maxB) throw makeCodedError('ERR_LIMIT', `input exceeds ${maxB} B cap (${len} B)`);
  const out = new Uint8Array(new ArrayBuffer(len)); if (len > 0) u8Set.call(out, new Uint8Array(buf, off, len), 0); return out; }
export const sha256Hex = async (b) => sha256HexBrowser(copyPrivateBytes(b));

export function validateVerifierWasmZeroImports(raw) {
  let bytes; try { bytes = copyPrivateBytes(raw, MAX_WASM); } catch (e) { return fail(e?.code || 'ERR_ARG', String(e?.message || e)); }
  if (bytes.length < 8 || [0, 0x61, 0x73, 0x6d, 1, 0, 0, 0].some((b, i) => bytes[i] !== b)) return fail('ERR_CORRUPT', 'invalid wasm 1.0 magic/version header');
  let pos = 8, lastSec = 0, impSecs = 0, memSecs = 0, memDefCount = 0, exps = null; const seen = new Set();
  try {
    while (pos < bytes.length) {
      const id = bytes[pos++]; if (id > 11) return fail('ERR_CORRUPT', `invalid wasm section id ${id}`);
      if (id !== 0) { if (seen.has(id)) return fail('ERR_CORRUPT', `duplicate wasm section id ${id}`); if (id <= lastSec) return fail('ERR_CORRUPT', `out-of-order wasm section id ${id}`); seen.add(id); lastSec = id; }
      const [sz, bs] = readLebU32(bytes, pos, bytes.length); if (sz > bytes.length - bs) return fail('ERR_CORRUPT', 'truncated wasm section'); const be = bs + sz;
      if (id === 2) impSecs++;
      else if (id === 5) {
        memSecs++; let [cnt, p] = readLebU32(bytes, bs, be);
        for (let i = 0; i < cnt; i++) { if (p >= be) throw makeCodedError('ERR_CORRUPT', 'truncated memory limits'); const fl = bytes[p++];
          if (fl !== 0 && fl !== 1) throw makeCodedError('ERR_CORRUPT', `invalid memory limits flags ${fl}`); let mn, mx; [mn, p] = readLebU32(bytes, p, be);
          if (mn > 1024) throw makeCodedError('ERR_LIMIT', `verifier memory min pages ${mn} exceeds 1024 cap`);
          if (fl === 1) { [mx, p] = readLebU32(bytes, p, be); if (mx < mn || mx > 1024) throw makeCodedError('ERR_LIMIT', `verifier memory limits [${mn}, ${mx}] invalid or exceed 1024 cap`); } }
        if (p !== be) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in memory section'); memDefCount = cnt;
      } else if (id === 7) {
        let [cnt, p] = readLebU32(bytes, bs, be); exps = new Map();
        for (let i = 0; i < cnt; i++) { const [nl, np] = readLebU32(bytes, p, be); if (nl > be - np) throw makeCodedError('ERR_CORRUPT', 'truncated export name'); const nm = TD.decode(bytes.subarray(np, np + nl)), kp = np + nl;
          if (kp >= be) throw makeCodedError('ERR_CORRUPT', 'truncated export kind'); const kind = bytes[kp], [, nx] = readLebU32(bytes, kp + 1, be); if (exps.has(nm)) throw makeCodedError('ERR_CORRUPT', `duplicate export ${nm}`);
          exps.set(nm, kind); p = nx; }
        if (p !== be) throw makeCodedError('ERR_CORRUPT', 'trailing bytes in export section');
      } else if (id === 8) return fail('ERR_RIGHTS', 'start section 8 forbidden in verifier wasm');
      pos = be;
    }
  } catch (e) { return fail('ERR_CORRUPT', String(e?.message || e)); }
  if (impSecs !== 0) return fail('ERR_RIGHTS', `verifier wasm must have 0 import sections, got ${impSecs}`);
  if (memSecs !== 1 || memDefCount !== 1) return fail('ERR_RIGHTS', `verifier wasm must define exactly 1 memory (sections=${memSecs}, defs=${memDefCount})`);
  if (!exps || exps.get('memory') !== 2) return fail('ERR_CORRUPT', 'verifier wasm must export memory as kind=2');
  for (const nm of REQ_EXPS) if (exps.get(nm) !== 0) return fail('ERR_CORRUPT', `verifier wasm must export ${nm} as FUNC (kind=0)`); return { ok: true, impSecs, memSecs, memDefCount };
}

export async function readBoundedStream(src, maxB = MAX_AOSPKG2_BYTES) {
  if (!Number.isInteger(maxB) || maxB < 1) throw makeCodedError('ERR_ARG', 'maxBytes must be a positive integer');
  if (isBin(src)) return copyPrivateBytes(src, maxB); if (typeof src?.body?.getReader === 'function') return readBoundedStream(src.body, maxB);
  let buf = new Uint8Array(new ArrayBuffer(Math.min(65536, maxB))), used = 0;
  const push = (ch) => { const { buf: b, off, len } = viewSpec(ch); if (!len) return; if (len > maxB - used) throw makeCodedError('ERR_LIMIT', `stream exceeds ${maxB} B cap before append`);
    if (used + len > buf.byteLength) { let nc = buf.byteLength || 1024; while (nc < used + len) nc = Math.min(maxB, nc * 2); const nx = new Uint8Array(new ArrayBuffer(nc)); if (used) u8Set.call(nx, buf.subarray(0, used), 0);
      buf = nx; } u8Set.call(buf, new Uint8Array(b, off, len), used);
    used += len; };
  const fin = () => { if (used === buf.byteLength) return buf; const o = new Uint8Array(new ArrayBuffer(used)); if (used) u8Set.call(o, buf.subarray(0, used), 0); return o; };
  if (typeof src?.getReader === 'function') { const r = src.getReader();
    try { for (;;) { const { done, value } = await r.read(); if (done) break;
      try { push(value); } catch (e) { if (e?.code === 'ERR_LIMIT') try { await r.cancel('ERR_LIMIT'); } catch (_) {} throw e; } } } finally { try { r.releaseLock(); } catch (_) {} } return fin(); }
  if (typeof src?.[Symbol.asyncIterator] === 'function') { for await (const x of src) push(x); return fin(); } if (typeof src?.[Symbol.iterator] === 'function') { for (const x of src) push(x); return fin(); }
  throw makeCodedError('ERR_ARG', 'unsupported package stream source');
}

async function checkOkReport(rep, pkg, expKid) {
  if (rep.code !== 'OK' || !isHex64(rep.manifest_sha256) || !isHex64(rep.wasm_sha256) || !isHex64(rep.anchor_key_id) || (expKid && rep.anchor_key_id !== expKid) || rep.tc1_ok !== 1 || !Number.isInteger(rep.thr_store) ||
    rep.thr_store < 1 || !Number.isInteger(rep.n_store) || rep.n_store < rep.thr_store || rep.trust_class !== 2 || rep.sig_policy !== 1 || rep.anchor_id_ok !== 1 || !Number.isInteger(rep.wasm_len) || rep.wasm_len <= 0 ||
    pkg.byteLength < 17) return fail('ERR_CORRUPT', 'verifier ok report failed required field invariants');
  const dv = new DataView(pkg.buffer, pkg.byteOffset, pkg.byteLength), sbLen = dv.getUint32(9, true), aLen = dv.getUint32(13, true), wOff = 17 + aLen, wLen = sbLen - 4 - aLen;
  if (sbLen < 4 || sbLen > pkg.byteLength - 17 || aLen <= 0 || aLen > sbLen - 4 || wLen <= 0 || wOff + wLen > pkg.byteLength || wLen !== rep.wasm_len) return fail('ERR_CORRUPT', 'verified wasm payload length mismatch');
  if ((await sha256Hex(pkg.subarray(17, wOff))) !== rep.manifest_sha256) return fail('ERR_CORRUPT', 'verified manifest AOSA1 SHA-256 mismatch');
  const wp = pkg.subarray(wOff, wOff + wLen); if ((await sha256Hex(wp)) !== rep.wasm_sha256) return fail('ERR_CORRUPT', 'verified wasm payload SHA-256 mismatch');
  return WebAssembly.validate(wp) ? rep : fail('ERR_WASM_ABI', 'WebAssembly.validate rejected verified wasm payload');
}

export class DesktopStoreBridge {
  constructor(opts = {}) { Object.assign(this, { wasmUrl: opts.wasmUrl || './alien_pkg_verify.wasm', expectedWasmSha256: typeof opts.expectedWasmSha256 === 'string' ? opts.expectedWasmSha256.toLowerCase() : '',
    loadWasmBytes: typeof opts.loadWasmBytes === 'function' ? opts.loadWasmBytes : null,
    fetchImpl: typeof opts.fetchImpl === 'function' ? opts.fetchImpl : (typeof globalThis.fetch === 'function' ? globalThis.fetch.bind(globalThis) : null), maxPkgBytes: Number.isInteger(opts.maxPkgBytes) &&
    opts.maxPkgBytes > 0 ? Math.min(opts.maxPkgBytes, MAX_AOSPKG2_BYTES) : MAX_AOSPKG2_BYTES, _inst: null, _loadPromise: null, _fetchCount: 0, _gen: 0 }); }
  isLoaded() { return this._inst !== null; } fetchCount() { return this._fetchCount; } destroy() { this._gen++; this._inst = this._loadPromise = null; }
  async ensureLoaded() {
    if (this._inst) return this._inst; if (this._loadPromise) return this._loadPromise;
    const gen = this._gen, live = () => { if (gen !== this._gen) throw makeCodedError('ERR_STATE', 'DesktopStoreBridge was destroyed during load'); };
    const lp = (async () => {
      if (!HEX64_RE.test(this.expectedWasmSha256)) throw makeCodedError('ERR_INTEGRITY', 'missing or malformed pinned expectedWasmSha256');
      this._fetchCount++; let raw;
      if (this.loadWasmBytes) raw = await readBoundedStream(await this.loadWasmBytes(this.wasmUrl), MAX_WASM);
      else { if (!this.fetchImpl) throw makeCodedError('ERR_NOSYS', 'no fetch or loadWasmBytes implementation provided'); const resp = await this.fetchImpl(this.wasmUrl);
        if (!resp || (typeof resp.ok === 'boolean' && !resp.ok)) throw makeCodedError('ERR_IO', `failed to fetch verifier wasm (${resp?.status ?? 'unknown'})`); raw = await readBoundedStream(resp, MAX_WASM); }
      const wb = copyPrivateBytes(raw, MAX_WASM); live(); const sha = await sha256Hex(wb); live();
      if (sha !== this.expectedWasmSha256) throw makeCodedError('ERR_INTEGRITY', `alien_pkg_verify.wasm SHA-256 mismatch (expected ${this.expectedWasmSha256}, got ${sha})`);
      const sc = validateVerifierWasmZeroImports(wb); if (!sc.ok) throw makeCodedError(sc.code, sc.err);
      const inst = await WebAssembly.instantiate(await WebAssembly.compile(wb), {}), e = inst.exports; live();
      if (!(e.memory instanceof WebAssembly.Memory)) throw makeCodedError('ERR_CORRUPT', 'alien_pkg_verify.wasm missing WebAssembly.Memory export');
      for (const nm of REQ_EXPS) if (typeof e[nm] !== 'function') throw makeCodedError('ERR_CORRUPT', `alien_pkg_verify.wasm missing function export ${nm}`);
      const r0 = Number(e.alien_lib_init()); if (r0 !== 0) throw makeCodedError('ERR_STATE', `alien_lib_init failed (${r0})`); const r1 = Number(e.pv_init()); if (r1 !== 0) throw makeCodedError('ERR_STATE', `pv_init failed (${r1})`);
      live(); return (this._inst = inst);
    })();
    this._loadPromise = lp; try { return await lp; } catch (e) { if (gen === this._gen && this._loadPromise === lp) this._loadPromise = null; throw e; }
  }
  async verifyPackageBytes(rawPkg, anchor) {
    let pkg; try { pkg = copyPrivateBytes(rawPkg, this.maxPkgBytes); } catch (e) { if (e?.code === 'ERR_LIMIT') return fail('ERR_LIMIT', e.message); throw e; }
    let aStr; if (typeof anchor === 'string') aStr = anchor;
    else { try { aStr = JSON.stringify(anchor ?? {}); } catch (_) { return fail('ERR_ANCHOR', 'anchor JSON serialization failed'); } if (typeof aStr !== 'string') return fail('ERR_ANCHOR', 'anchor JSON must serialize to a string'); }
    if (aStr.length > MAX_ANC) return fail('ERR_LIMIT', `anchor JSON exceeds ${MAX_ANC} B cap`); const aBytes = TE.encode(aStr); if (aBytes.byteLength > MAX_ANC) return fail('ERR_LIMIT', `anchor JSON exceeds ${MAX_ANC} B cap`);
    const e = (await this.ensureLoaded()).exports, bp = Number(e.pv_buf_ptr()), bc = Number(e.pv_buf_cap()), ml = e.memory.buffer.byteLength;
    if (!Number.isInteger(bp) || !Number.isInteger(bc) || bp <= 0 || bc <= 0 || bp > ml || bc > ml - bp || pkg.byteLength > bc || aBytes.byteLength > bc - pkg.byteLength) return fail('ERR_LIMIT',
      'package + anchor exceeds verifier scratch buffer capacity');
    const mem = new Uint8Array(e.memory.buffer); u8Set.call(mem, pkg, bp); u8Set.call(mem, aBytes, bp + pkg.byteLength);
    const rc = Number(e.pv_verify_aospkg2(0n, BigInt(pkg.byteLength), BigInt(pkg.byteLength), BigInt(aBytes.byteLength))); if (rc !== 0 && rc !== 1) return fail('ERR_CORRUPT', `verifier returned invalid status code ${rc}`);
    const op = Number(e.pv_out_ptr()), ol = Number(e.pv_out_len()), mo = e.memory.buffer.byteLength;
    if (!Number.isInteger(op) || !Number.isInteger(ol) || op < 0 || ol <= 0 || ol > MAX_REP || op > mo || ol > mo - op) return fail('ERR_CORRUPT', 'verifier output buffer slice out of bounds');
    let rep; try { const ob = new Uint8Array(new ArrayBuffer(ol)); u8Set.call(ob, new Uint8Array(e.memory.buffer, op, ol), 0); rep = JSON.parse(TD.decode(ob)); } catch (err) { return fail('ERR_CORRUPT',
      `invalid verifier report JSON: ${String(err?.message || err)}`); }
    if (!rep || typeof rep !== 'object' || typeof rep.ok !== 'boolean' || rep.ok !== (rc === 1)) return fail('ERR_CORRUPT', 'verifier report ok flag disagrees with return code');
    let kid = typeof anchor?.key_id === 'string' ? anchor.key_id : ''; if (!kid && typeof anchor === 'string') try { const p = JSON.parse(anchor); if (typeof p?.key_id === 'string') kid = p.key_id; } catch (_) {}
    return rc === 1 ? checkOkReport(rep, pkg, kid) : rep;
  }
  async verifyPackageStream(src, anchor) { let pkg;
    try { pkg = await readBoundedStream(src, this.maxPkgBytes); } catch (e) { if (e?.code === 'ERR_LIMIT') return fail('ERR_LIMIT', e.message); throw e; } return this.verifyPackageBytes(pkg, anchor); }
}

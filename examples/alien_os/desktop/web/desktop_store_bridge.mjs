// examples/alien_os/desktop/web/desktop_store_bridge.mjs -- Lazy SHA-256-pinned AlienStore AOSPKG2 verifier bridge.
import { copyPrivateBytes, HEX64_RE, isBinaryInput, isHex64, makeCodedError, sha256HexBrowser, ui } from './desktop_core.mjs';
export { copyPrivateBytes };

const TE = new TextEncoder(), TD = new TextDecoder('utf-8', { fatal: true }), u8Set = Uint8Array.prototype.set;
export const MAX_AOSPKG2_BYTES = 2097152;
const MAX_WASM = 4194304, MAX_ANC = 65536, MAX_REP = 65536;
const REQ_EXPS = ['alien_lib_init', 'pv_init', 'pv_buf_ptr', 'pv_buf_cap', 'pv_out_ptr', 'pv_out_len', 'pv_verify_aospkg2'], fail = (code, err) => ({ ok: false, code, err });
export const sha256Hex = async (b) => sha256HexBrowser(copyPrivateBytes(b));

export function validateVerifierWasmZeroImports(raw) { try { return ui('verifier_schema', null, copyPrivateBytes(raw, MAX_WASM)); } catch (e) { return fail(e?.code || 'ERR_ARG', String(e?.message || e)); } }

export async function readBoundedStream(src, maxB = MAX_AOSPKG2_BYTES) {
  if (!Number.isInteger(maxB) || maxB < 1) throw makeCodedError('ERR_ARG', 'maxBytes must be a positive integer');
  if (isBinaryInput(src)) return copyPrivateBytes(src, maxB); if (typeof src?.body?.getReader === 'function') return readBoundedStream(src.body, maxB);
  let buf = new Uint8Array(new ArrayBuffer(Math.min(65536, maxB))), used = 0; const grow = (n) => { const b = new Uint8Array(new ArrayBuffer(n)); u8Set.call(b, buf.subarray(0, used), 0); return b; }, fin = () => (used === buf.length ? buf : grow(used));
  const push = (ch) => { const c = copyPrivateBytes(ch, maxB - used); if (used + c.length > buf.length) buf = grow(Math.min(maxB, Math.max(buf.length * 2, used + c.length))); u8Set.call(buf, c, used); used += c.length; };
  if (typeof src?.getReader === 'function') { const r = src.getReader(); try { for (;;) { const { done, value } = await r.read(); if (done) return fin(); push(value); } } catch (e) { if (e?.code === 'ERR_LIMIT') try {
    await r.cancel('ERR_LIMIT'); } catch (_) {} throw e; } finally { try { r.releaseLock(); } catch (_) {} } }
  if (typeof src?.[Symbol.asyncIterator] === 'function' || typeof src?.[Symbol.iterator] === 'function') { for await (const x of src) push(x); return fin(); }
  throw makeCodedError('ERR_ARG', 'unsupported package stream source');
}

// Bind a verifier ok-report to the package bytes: field invariants and layout are checked in Alien, hashes here.
async function checkOkReport(rep, pkg, expKid) {
  const lay = ui('store_report', { rep, kid: expKid, size: pkg.byteLength }, pkg.subarray(0, 17)); if (!lay.ok) return lay; const wp = pkg.subarray(lay.wasmOff, lay.wasmOff + rep.wasm_len);
  if ((await sha256Hex(pkg.subarray(17, lay.wasmOff))) !== rep.manifest_sha256) return fail('ERR_CORRUPT', 'verified manifest AOSA1 SHA-256 mismatch'); if ((await sha256Hex(wp)) !== rep.wasm_sha256) return fail('ERR_CORRUPT',
    'verified wasm payload SHA-256 mismatch');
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

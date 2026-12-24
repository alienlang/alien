/**
 * Hardened Wasm32 FFI bridges for AlienDB Mobile (`WasmBridge` + lazy-loaded `WasmSealBridge`).
 * Enforces owned snapshots, (ptr, size) frees, bounds/disjoint checks, trap poisoning, and zeroized
 * scratch while routing profile, ABI, seal request headers, manifest selection and errors through `web_codec.wasm`.
 */
import * as C from './admp_codec.mjs';
const SEAL_MAX_BUF = 68 * 1024 * 1024, { dbErr, zeroSpan, safeFree } = C, toView = C.toOwnedBytes.view;
const ENGINE_EXPORTS = (
  'adm_profile_level adm_open adm_exec adm_read_response adm_close alien_wasm_alloc alien_wasm_free'
).split(' ');
const SEAL_EXPORTS = ['alien_wasm_alloc', 'alien_wasm_free'].concat(
  ('version suite is_sealed_manifest is_sealed_magic keyring_open keyring_close manifest_seal '
    + 'manifest_select_open segment_seal segment_open log_header_seal log_header_open log_frame_seal '
    + 'log_frame_open log_unseal sync_seal sync_open').split(' ').map((s) => `adm_seal_${s}`),
);
export function profileLevelFromName(p) {
  const l = C.rpcEnum(6, p);
  return C.need(l < 0 ? null : l, 'unsupported-profile', 'unsupported profile');
}
const sealU60 = (v) => {
  try { return C.assertU60(BigInt(v ?? 0n)); } catch { throw dbErr('bad-argument', 'seal u60'); }
};
const ta = Object.getPrototypeOf(Uint8Array.prototype), intrinsic = (k) => Object.getOwnPropertyDescriptor(ta, k).get;
const tagOf = intrinsic(Symbol.toStringTag), taLen = intrinsic('byteLength');
const u8 = (b) => (tagOf.call(b) === 'Uint8Array' ? b : null);
// Null view: non-binary, detached or shrunk. set() reads slots, so live Uint8Arrays need none.
const byteView = (b) => { try { return toView(b); } catch { return null; } };
const src = (b) => (u8(b) && taLen.call(b) ? b : byteView(b));
const salt = (s) => byteView(u8(s));
function spanLen(b, max = SEAL_MAX_BUF, min = 0, code = 'bad-argument') {
  const v = src(b), n = v ? taLen.call(v) : -1;
  return C.need(n < min || n > max ? null : n, n > max && max === SEAL_MAX_BUF ? 'capacity-exceeded' : code, 'span');
}
function disposePair(b, p, n, q, m) {
  const e = b._exports;
  if (!e) return;
  b._disposed = true;
  zeroSpan(e, p, n);
  zeroSpan(e, q, m);
  if (!b._trapped) {
    if (b._handle) try { e.adm_close(b._handle); } catch {}
    safeFree(e, q, m);
    safeFree(e, p, n);
  }
  b._instance = b._exports = null;
}
export class WasmBridge {
  constructor(wasmSource, options = {}) {
    const o = options ?? {}, reqB = o.reqBufBytes ?? C.ADMQ_MAX_BYTES, respB = o.respBufBytes ?? C.ADMR_MAX_BYTES;
    if (reqB < C.ADMP_MIN_BYTES || reqB > C.ADMQ_MAX_BYTES) throw dbErr('bad-argument', `reqB ${reqB}`);
    if (respB < C.ADMP_MIN_BYTES || respB > C.ADMR_MAX_BYTES) throw dbErr('bad-argument', `respB ${respB}`);
    const { inst, e } = C.instantiateZeroImportMod(wasmSource, 'engine', ENGINE_EXPORTS);
    const [reqPtr, respPtr] = C.allocDisjointPair(e, reqB, respB, 'req alloc', 'resp alloc');
    Object.assign(this, {
      _instance: inst, _exports: e, _reqCap: reqB, _respCap: respB, _decodeCap: o.decodeCap ?? C.ADMP_WASM_TOTAL_CAP,
      _trapped: false, _poisoned: false, _disposed: false, _allocCount: 2, _reqPtr: reqPtr, _respPtr: respPtr,
      _profileLevel: Number(e.adm_profile_level()),
    });
    try {
      const lvl = o.expectedProfileLevel !== undefined ? o.expectedProfileLevel
        : o.profile !== undefined ? profileLevelFromName(o.profile) : null;
      if (lvl !== null && this._profileLevel !== lvl) throw dbErr('unsupported-profile', `profile != ${lvl}`);
      const h = e.adm_open();
      if (typeof h !== 'bigint' || h < 1n) throw C.mapAbiError(BigInt(h), 'adm_open');
      this._handle = C.assertI61(h, 'h');
      this._initialMemoryBytes = e.memory.buffer.byteLength;
    } finally { if (!this._handle) this.dispose(); }
  }
  get memoryByteLength() { return this._exports ? this._exports.memory.buffer.byteLength : 0; }
  _discard(c, m, d) {
    this._trapped = this._poisoned = true;
    this.dispose();
    return dbErr(c, m, 0, d);
  }
  _onTrap(cause, ctx) {
    return this._discard('unknown-outcome', `trap(${ctx}): ${cause?.message ?? cause}`, { trapped: true, cause });
  }
  _onAbi(msg) { return this._discard('protocol-error', msg, { trapped: true, abiViolation: true }); }
  _callAbi(ctx, fn) {
    let rc; try { rc = fn(); } catch (err) { throw this._onTrap(err, ctx); }
    if (typeof rc !== 'bigint') throw this._onTrap(new Error(`non-bigint ${ctx}`), ctx);
    if (rc < 0n) { if (rc === C.ABI_ERR.POISONED) this._poisoned = true; throw C.mapAbiError(rc, ctx); }
    return rc;
  }
  execRaw(reqBytes, callerBudget = this._decodeCap) {
    if (this._disposed || this._trapped || !this._exports || this._poisoned) throw dbErr('handle-poisoned', 'closed');
    const len = spanLen(u8(reqBytes), this._reqCap, C.ADMP_MIN_BYTES), e = this._exports, h = C.assertI61(this._handle);
    if (C.admqWasmBudget(len, callerBudget) < C.ADMP_VALUE_CHARGE) throw dbErr('capacity-exceeded', '12 MiB cap');
    if (this._reqPtr + len > e.memory.buffer.byteLength) throw this._onAbi('req OOB');
    let wipeResp = 0;
    try {
      new Uint8Array(e.memory.buffer, this._reqPtr, len).set(reqBytes);
      const rlen = this._callAbi('adm_exec', () => e.adm_exec(h, this._reqPtr, BigInt(len)));
      if (rlen === 0n) throw this._onTrap(new Error('adm_exec 0'), 'adm_exec');
      if (rlen < BigInt(C.ADMP_MIN_BYTES) || rlen > BigInt(this._respCap)) throw this._onAbi(`rlen ${rlen}`);
      wipeResp = this._respCap;
      const read = () => e.adm_read_response(h, this._respPtr, BigInt(this._respCap));
      if (this._callAbi('adm_read_response', read) !== rlen) throw this._onAbi('response length');
      if (!C.isValidSpan(e, this._respPtr, Number(rlen))) throw this._onAbi('resp OOB');
      wipeResp = Number(rlen);
      return new Uint8Array(new Uint8Array(e.memory.buffer, this._respPtr, wipeResp));
    } finally {
      zeroSpan(this._exports, this._reqPtr, this._reqCap, len);
      zeroSpan(this._exports, this._respPtr, this._respCap, wipeResp);
    }
  }
  exec(op, body, { callerBudget = this._decodeCap, throwOnError = false } = {}) {
    const raw = this.execRaw(C.admqEncode(op, body), callerBudget), dec = C.admrDecode(raw);
    if (throwOnError && dec.code !== 0)
      throw dbErr(C.errorCodeFromStatus(dec.code), typeof dec.body === 'string' ? dec.body : `s${dec.code}`, dec.code);
    return { status: dec.code, body: dec.body, raw };
  }
  dispose() { disposePair(this, this._reqPtr, this._reqCap, this._respPtr, this._respCap); }
}
C.roProps(WasmBridge,
  'profileLevel handle reqPtr respPtr reqCap respCap allocCount initialMemoryBytes trapped poisoned disposed');
export class WasmSealBridge {
  constructor(wasmSource, options = {}) {
    const o = options ?? {}, inC = Math.min(SEAL_MAX_BUF, Math.max(65536, o.inBufBytes ?? 1048576));
    const outC = Math.min(SEAL_MAX_BUF, Math.max(65536, o.outBufBytes ?? 1048576));
    const { inst, e } = C.instantiateZeroImportMod(wasmSource, 'seal', SEAL_EXPORTS, 'unsupported-profile');
    const [inPtr, outPtr] = C.allocDisjointPair(e, inC, outC, 'seal in', 'seal out');
    const own = { _instance: inst, _exports: e, _inPtr: inPtr, _outPtr: outPtr, _inCap: inC, _outCap: outC };
    Object.assign(this, own, { _disposed: false, _trapped: false });
  }
  get trapped() { return this._trapped; }
  _checkLive() { if (this._disposed || this._trapped || !this._exports) throw dbErr('handle-poisoned', 'seal gone'); }
  _poisonAbi(msg, discardOnly = false) {
    this._trapped = true;
    if (discardOnly) { this._disposed = true; this._instance = this._exports = null; } else this.dispose();
    return dbErr('protocol-error', msg, 0, { trapped: true });
  }
  _call(ctx, fn) {
    try { return fn(); } catch {
      this._trapped = true; this.dispose(); throw dbErr('handle-poisoned', `${ctx}: trap`, null, { trapped: true });
    }
  }
  _growBuf(isOut, need) {
    if (!Number.isSafeInteger(need) || need < 0 || need > SEAL_MAX_BUF) throw dbErr('capacity-exceeded', 'seal cap');
    const cap = isOut ? this._outCap : this._inCap; if (need <= cap) return;
    const nextCap = Math.min(SEAL_MAX_BUF, Math.max(need, cap * 2)), e = this._exports;
    const newPtr = this._call('alien_wasm_alloc', () => Number(e.alien_wasm_alloc(nextCap)) >>> 0);
    if (!newPtr) throw dbErr('capacity-exceeded', `grow ${nextCap}`);
    const otherPtr = isOut ? this._inPtr : this._outPtr, otherCap = isOut ? this._inCap : this._outCap;
    const oldPtr = isOut ? this._outPtr : this._inPtr;
    try {
      C.assertDisjointPair(e, newPtr, nextCap, oldPtr, cap, 'sealGrow(old)');
      C.assertDisjointPair(e, newPtr, nextCap, otherPtr, otherCap, 'sealGrow(other)');
    } catch (err) {
      // On overlap or OOB allocation, discard faulty core without wiping or freeing aliased spans.
      throw this._poisonAbi(err instanceof Error ? err.message : String(err), true);
    }
    zeroSpan(e, oldPtr, cap); this._call('alien_wasm_free', () => e.alien_wasm_free(oldPtr, cap));
    if (isOut) { this._outPtr = newPtr; this._outCap = nextCap; } else { this._inPtr = newPtr; this._inCap = nextCap; }
  }
  _writeIn(bytes, off = 0, key = false) {
    const len = key ? spanLen(u8(bytes), 32, 32, 'wrong-key') : spanLen(bytes);
    this._growBuf(false, off + len);
    try { new Uint8Array(this._exports.memory.buffer, this._inPtr + off, len).set(src(bytes)); }
    catch { throw dbErr('bad-argument', 'buffer bounds'); }
    return len;
  }
  _execSeal(ctx, req, outCap, okFn, invoke, header = null) {
    let rc = 0n, inLen = 0, dirty = 0;
    try {
      this._checkLive(); this._growBuf(true, outCap);
      const len = spanLen(req), extra = header?.[2];
      this._growBuf(false, len + (header ? 540 : 0) + (extra ? spanLen(extra, 65536) : 0));
      const lateView = () => (this._checkLive(), new Uint8Array(this._exports.memory.buffer, this._inPtr, this._inCap));
      if (header) inLen = C.need(C.wcCtlIn(header[0], header[1], lateView), 'bad-argument', 'seal prefix');
      if (header && len !== spanLen(req)) throw dbErr('bad-argument', 'payload changed');
      inLen += this._writeIn(req, inLen);
      if (extra) inLen += this._writeIn(extra, inLen);
      dirty = this._outCap;
      rc = this._call(ctx, () => invoke(this._inPtr, BigInt(inLen), this._outPtr, BigInt(this._outCap)));
      if (rc < 0n) dirty = 0; // A seal_ffi rejection writes nothing.
      if (!okFn(rc)) throw C.mapSealError(rc, ctx);
      const n = Number(rc);
      if (n > outCap || !C.isValidSpan(this._exports, this._outPtr, n)) throw this._poisonAbi(`${ctx}: out OOB`);
      dirty = n;
      return new Uint8Array(new Uint8Array(this._exports.memory.buffer, this._outPtr, n));
    } finally {
      zeroSpan(this._exports, this._outPtr, this._outCap, dirty);
      if (inLen > 0) zeroSpan(this._exports, this._inPtr, this._inCap, inLen);
    }
  }
  _probe(ctx, b, prefix = 0) {
    this._checkLive();
    const len = this._writeIn(prefix && spanLen(b, Infinity) > prefix ? byteView(b).subarray(0, prefix) : b);
    try { return this._call(ctx, () => this._exports[ctx](this._inPtr, BigInt(len))) === 1n; }
    finally { zeroSpan(this._exports, this._inPtr, this._inCap, len); }
  }
  isSealedManifest(s) { return this._probe('adm_seal_is_sealed_manifest', s); }
  isSealedMagic(b) { return this._probe('adm_seal_is_sealed_magic', b, 4); }
  openKeyring(cfg) {
    this._checkLive();
    const { dbId, dekAtRest, groupId = 0n, dekSync = null } = cfg ?? {};
    const gid = sealU60(groupId), p = this._inPtr, ctx = 'adm_seal_keyring_open', sync = dekSync != null;
    try {
      this._writeIn(dbId, 0, true);
      this._writeIn(dekAtRest, 32, true);
      if (sync) this._writeIn(dekSync, 64, true);
      const h = this._call(ctx, () => this._exports[ctx](p, 32n, p + 32, 32n, gid, sync ? p + 64 : 0, sync ? 32n : 0n));
      if (h < 1n) throw C.mapSealError(h, ctx);
      return h;
    } finally { zeroSpan(this._exports, p, this._inCap, 96); }
  }
  closeKeyring(kr) {
    if (!this._disposed && this._exports && kr && kr >= 1n) try { this._exports.adm_seal_keyring_close(kr); } catch {}
  }
  _s(fn, pre, req, cap, ok, head = null) {
    return this._execSeal(fn, req, cap, ok, (p, l, o, c) => this._exports[fn](...pre, p, l, o, c), head);
  }
  _packS(fn, pre, req, cap, header = null, ok = (r) => r > 0n) {
    return this._s(`adm_seal_${fn}`, pre, req, cap, ok, header);
  }
  sealManifest(kr, slot, ms24, ls) {
    const xs = C.mapCap(ls, (l) => [l.seq, salt(l.salt)], 16, 'seal logs');
    return this._packS('manifest_seal', [kr], slot, 65536,
      [40, [salt(ms24), xs.length, ...xs.flat()]], r => r === 65536n);
  }
  selectAndOpenManifest(kr, minGen, slot0, slot1) {
    // Owned slots, taken before minGen.valueOf(); a slot over 64 KiB counts as empty so its sibling recovers.
    const [a, b] = [slot0, slot1].map((v) => new Uint8Array(!v || spanLen(v) > 65536 ? 0 : src(v)));
    const out = this._packS('manifest_select_open', [kr, sealU60(minGen)], a, 66344,
      [41, [spanLen(a), spanLen(b)], b], r => r >= 65576n);
    try {
      // Wasm op 17 validates the full layout and parses header, 48B seal-log ring, and unsealed slot.
      const sel = C.wcCtl(17, [out]);
      if (!sel) throw this._poisonAbi('select_open layout');
      return sel;
    } finally { out.fill(0); }
  }
  sealSegment(kr, sk, fn, s24, raw, cs = 65536) {
    return this._packS('segment_seal', [kr, sealU60(sk)], raw, spanLen(raw) + 263268, [42, [salt(s24), cs, fn]]);
  }
  openSegment(kr, ek, fn, sb) {
    return this._packS('segment_open', [kr, sealU60(ek)], sb, spanLen(sb), [43, [fn]]);
  }
  sealLogHeader(kr, seq, fl, s24) {
    const s = sealU60(seq), f = sealU60(fl);
    spanLen(s24), spanLen(s24, 24, 24);
    return this._execSeal('adm_seal_log_header_seal', s24, 100, (r) => r === 100n,
      (p, _l, o, c) => this._exports.adm_seal_log_header_seal(kr, s, f, p, o, c));
  }
  openLogHeader(kr, raw) {
    const o = this._s('adm_seal_log_header_open', [kr], raw, 40, (r) => r === 40n);
    try { return { logSeq: C.readU64LE(o, 0), firstLsn: C.readU64LE(o, 8), salt: o.slice(16, 40) }; }
    finally { o.fill(0); }
  }
  sealLogFrame(kr, seq, s24, off, lsn, op, pay) {
    return this._packS('log_frame_seal', [kr], pay, spanLen(pay) + 64, [45, [seq, salt(s24), off, lsn, op]]);
  }
  unsealLog(kr, seq, s24, fL, cL, rL, eL, eR, mF, raw) {
    const big = typeof eL === 'bigint', end = (big || Number.isSafeInteger(eL)) && eL < 0 ? 0n : big ? eL + 1n : null;
    return this._packS('log_unseal', [kr], raw, spanLen(raw) + 4096,
      [46, [seq, salt(s24), fL, cL, rL, end, eR ? 1 : 0, mF]]); // 0: unbounded.
  }
  checkHigherUnlistedLog(kr, seq, raw) {
    return this._packS('log_unseal', [kr], raw, 64,
      [46, [seq, new Uint8Array(24).fill(1), 1n, 0n, 0n, 0n, 2, 0]], (r) => r === 36n);
  }
  sealSync(kr, dir, s24, admc) {
    spanLen(s24, 24, 24);
    return this._packS('sync_seal', [kr, sealU60(dir)], admc, spanLen(admc, 3669952) + 128, [47, [salt(s24)]]);
  }
  openSync(kr, dir, env) {
    return this._s('adm_seal_sync_open', [kr, sealU60(dir)], env, spanLen(env, 3670016), (r) => r > 0n);
  }
  dispose() { disposePair(this, this._inPtr, this._inCap, this._outPtr, this._outCap); }
}

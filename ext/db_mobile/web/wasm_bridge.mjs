// To use either bridge outside the SDK, first call initWebCodec (admp_codec.mjs) with ABI 17 web_codec.wasm.
import * as C from './admp_codec.mjs';
const SEAL_MAX_BUF = 68 * 1024 * 1024, { dbErr, zeroSpan, safeFree } = C, toView = C.toOwnedBytes.view;
const ALLOC_EXPORTS = ['alien_wasm_alloc', 'alien_wasm_free'];
const ENGINE_EXPORTS = 'adm_profile_level adm_open adm_exec adm_read_response adm_close'.split(' ')
  .concat(ALLOC_EXPORTS);
const SEAL_EXPORTS = ALLOC_EXPORTS.concat(('version suite is_sealed_manifest is_sealed_magic keyring_open '
  + 'keyring_close manifest_seal manifest_select_open segment_seal segment_open log_header_seal log_header_open '
  + 'log_frame_seal log_frame_open log_unseal sync_seal sync_open').split(' ').map((s) => `adm_seal_${s}`));
const bridgeLive = (s) => !s._disposed && !s._trapped && s._exports;
const wipeSpan = (s, k, n) => zeroSpan(s._exports, s[`_${k}Ptr`], s[`_${k}Cap`], n);
const mem8 = (e, p, n) => new Uint8Array(e.memory.buffer, p, n), badArg = (m) => dbErr('bad-argument', m);
export function profileLevelFromName(p) {
  const l = C.rpcEnum(6, p);
  return C.need(l < 0 ? null : l, 'unsupported-profile', 'unsupported profile');
}
const sealU60 = (v) => { try { return C.assertU60(BigInt(v ?? 0n)); } catch { throw badArg('seal u60'); } };
const { tagOf, lenOf: taLen, sub8 } = C.toOwnedBytes.intrinsics, { apply } = Reflect, { hasOwn } = Object;
const u8 = (b) => tagOf.call(b) === 'Uint8Array' ? b : null;
// Null view: non-binary, detached or shrunk. set() reads slots, so live Uint8Arrays need none.
const byteView = (b) => { try { return toView(b); } catch { return null; } };
const src = (b) => u8(b) && taLen.call(b) ? b : byteView(b);
const salt = (s) => byteView(u8(s));
function spanLen(b, max = SEAL_MAX_BUF, min = 0, code = 'bad-argument') {
  const v = src(b), n = v ? taLen.call(v) : -1;
  return C.need(n < min || n > max ? null : n, n > max && max === SEAL_MAX_BUF ? 'capacity-exceeded' : code, 'span');
}
export class WasmBridge {
  constructor(wasmSource, options = {}) {
    const o = options ?? {}, reqB = o.reqBufBytes ?? C.ADMQ_MAX_BYTES, respB = o.respBufBytes ?? C.ADMR_MAX_BYTES;
    const cap = (n, max, k) => { if (n < C.ADMP_MIN_BYTES || n > max) throw badArg(`${k} ${n}`); };
    cap(reqB, C.ADMQ_MAX_BYTES, 'reqB'); cap(respB, C.ADMR_MAX_BYTES, 'respB');
    const { e } = C.instantiateZeroImportMod(wasmSource, 'engine', ENGINE_EXPORTS);
    const [_reqPtr, _respPtr] = C.allocDisjointPair(e, reqB, respB, 'req alloc', 'resp alloc');
    Object.assign(this, {
      _exports: e, _reqCap: reqB, _respCap: respB, _decodeCap: o.decodeCap ?? C.ADMP_WASM_TOTAL_CAP,
      _trapped: false, _poisoned: false, _disposed: false, _allocCount: 2, _reqPtr, _respPtr,
      _profileLevel: Number(e.adm_profile_level()),
    });
    try {
      let lvl = o.expectedProfileLevel;
      if (lvl === undefined) { const p = o.profile; lvl = p === undefined ? null : profileLevelFromName(p); }
      if (lvl !== null && this._profileLevel !== lvl) throw dbErr('unsupported-profile', `profile != ${lvl}`);
      const h = e.adm_open();
      if (typeof h !== 'bigint' || h < 1n) throw C.mapAbiError(BigInt(h), 'adm_open');
      this._handle = C.assertI61(h, 'h');
      this._initialMemoryBytes = e.memory.buffer.byteLength;
    } finally { if (!this._handle) this.dispose(); }
  }
  get memoryByteLength() { return this._exports?.memory.buffer.byteLength ?? 0; }
  _discard(c, m, d) { this._poisoned = this._trapped = true; this.dispose(); return dbErr(c, m, 0, d); }
  _onTrap(cause, ctx) {
    return this._discard('unknown-outcome', `trap(${ctx}): ${cause?.message ?? cause}`, { trapped: true, cause });
  }
  _onAbi(msg) { return this._discard('protocol-error', msg, { trapped: true, abiViolation: true }); }
  execRaw(reqBytes, callerBudget = this._decodeCap) {
    if (!bridgeLive(this) || this._poisoned) throw dbErr('handle-poisoned', 'closed');
    const len = spanLen(u8(reqBytes), this._reqCap, C.ADMP_MIN_BYTES), e = this._exports, h = C.assertI61(this._handle);
    if (C.admqWasmBudget(len, callerBudget) < C.ADMP_VALUE_CHARGE) throw dbErr('capacity-exceeded', '12 MiB cap');
    const p = this._reqPtr; if (p + len > e.memory.buffer.byteLength) throw this._onAbi('req OOB');
    let wipeResp = 0;
    const call = (ctx, args) => {
      let rc; try { rc = apply(e[ctx], e, args); } catch (err) { throw this._onTrap(err, ctx); }
      if (typeof rc !== 'bigint') throw this._onTrap(new Error(`non-bigint ${ctx}`), ctx);
      if (rc < 0n) { this._poisoned ||= rc === C.ABI_ERR.POISONED; throw C.mapAbiError(rc, ctx); }
      return rc;
    };
    try {
      mem8(e, p, len).set(reqBytes);
      const rlen = call('adm_exec', [h, p, BigInt(len)]);
      if (rlen === 0n) throw this._onTrap(new Error('adm_exec 0'), 'adm_exec');
      wipeResp = this._respCap;
      if (rlen < BigInt(C.ADMP_MIN_BYTES) || rlen > BigInt(wipeResp)) throw this._onAbi(`rlen ${rlen}`);
      if (call('adm_read_response', [h, this._respPtr, BigInt(wipeResp)]) !== rlen)
        throw this._onAbi('response length');
      const n = Number(rlen), q = this._respPtr; if (!C.isValidSpan(e, q, n)) throw this._onAbi('resp OOB');
      wipeResp = n; return new Uint8Array(mem8(e, q, n));
    } finally { wipeSpan(this, 'req', len); wipeSpan(this, 'resp', wipeResp); }
  }
  exec(op, body, { callerBudget, throwOnError } = {}) {
    const raw = this.execRaw(C.admqEncode(op, body), callerBudget), { code, body: out } = C.admrDecode(raw);
    if (throwOnError && code !== 0)
      throw dbErr(C.errorCodeFromStatus(code), typeof out === 'string' ? out : `s${code}`, code);
    return { status: code, body: out, raw };
  }
  dispose() {
    const { _exports: e, _reqPtr: p, _reqCap: n, _respPtr: q, _respCap: m, _trapped: t, _handle: h } = this;
    if (!e) return;
    this._disposed = true;
    zeroSpan(e, p, n); zeroSpan(e, q, m);
    if (!t) {
      if (h) try { e.adm_close(h); } catch {}
      safeFree(e, q, m); safeFree(e, p, n);
    }
    this._exports = null;
  }
}
C.roProps(WasmBridge,
  'profileLevel handle reqPtr respPtr reqCap respCap allocCount initialMemoryBytes trapped poisoned disposed');
export class WasmSealBridge {
  constructor(wasmSource, options = {}) {
    const o = options ?? {}, cap = (n) => Math.min(SEAL_MAX_BUF, Math.max(65536, n ?? 1048576));
    const _inCap = cap(o.inBufBytes), _outCap = cap(o.outBufBytes);
    const { e } = C.instantiateZeroImportMod(wasmSource, 'seal', SEAL_EXPORTS, 'unsupported-profile');
    const [_inPtr, _outPtr] = C.allocDisjointPair(e, _inCap, _outCap, 'seal in', 'seal out');
    Object.assign(this, { _exports: e, _inPtr, _outPtr, _inCap, _outCap, _disposed: false,
      _trapped: false });
  }
  get trapped() { return this._trapped; }
  _checkLive() { if (!bridgeLive(this)) throw dbErr('handle-poisoned', 'seal gone'); }
  _poisonAbi(msg, code = 'protocol-error', status = 0) {
    this._trapped = true; this.dispose(); return dbErr(code, msg, status, { trapped: true });
  }
  _call(ctx, args) {
    this._checkLive(); const e = this._exports; try { return apply(e[ctx], e, args); } catch {
      throw this._poisonAbi(`${ctx}: trap`, 'handle-poisoned', null);
    }
  }
  _growBuf(isOut, need) {
    if (!Number.isSafeInteger(need) || need < 0 || need > SEAL_MAX_BUF) throw dbErr('capacity-exceeded', 'seal cap');
    const a = isOut ? '_out' : '_in', b = isOut ? '_in' : '_out', cap = this[`${a}Cap`]; if (need <= cap) return;
    const nextCap = Math.min(SEAL_MAX_BUF, Math.max(need, cap * 2)), e = this._exports;
    const newPtr = C.need(Number(this._call('alien_wasm_alloc', [nextCap])) >>> 0 || null, 'capacity-exceeded',
      `grow ${nextCap}`);
    const otherPtr = this[`${b}Ptr`], otherCap = this[`${b}Cap`], oldPtr = this[`${a}Ptr`];
    const disjoint = (p, n, k) => C.assertDisjointPair(e, newPtr, nextCap, p, n, `sealGrow(${k})`);
    try { disjoint(oldPtr, cap, 'old'); disjoint(otherPtr, otherCap, 'other'); }
    catch (err) { throw this._poisonAbi(C.errStr(err)); }
    zeroSpan(e, oldPtr, cap); this._call('alien_wasm_free', [oldPtr, cap]);
    this[`${a}Ptr`] = newPtr; this[`${a}Cap`] = nextCap;
  }
  _writeIn(bytes, off, len) { // Callers checked len and capacity, in their required order.
    try { mem8(this._exports, this._inPtr + off, len).set(src(bytes)); }
    catch { throw badArg('buffer bounds'); }
    return len;
  }
  _packS(fn, pre, req, outCap, header, ok = (r) => r > 0n, decode) {
    const ctx = `adm_seal_${fn}`, np = pre.length;
    let inLen = 0, dirty = 0;
    try {
      this._checkLive(); if (np) C.assertU60(pre[0], ctx); this._growBuf(true, outCap ?? 0);
      const len = spanLen(req), extra = header?.length > 2 ? header[2] : null, xLen = extra ? spanLen(extra, 65536) : 0;
      this._growBuf(false, len + (header ? 540 + xLen : 0));
      if (header) {
        inLen = C.need(C.wcCtlIn(header[0], header[1],
          () => (this._checkLive(), mem8(this._exports, this._inPtr, this._inCap))), 'bad-argument', 'seal prefix');
        if (len !== spanLen(req)) throw badArg('payload changed');
      }
      inLen += this._writeIn(req, inLen, len);
      if (extra) inLen += this._writeIn(extra, inLen, xLen);
      if (outCap === undefined) return this._call(ctx, [this._inPtr, BigInt(inLen)]) === 1n;
      dirty = this._outCap;
      // No spread (Array iterator) for FFI args. log_header_seal (3 pre) has no input length.
      const rc = this._call(ctx, pre.concat(this._inPtr, np < 3 ? BigInt(inLen) : [], this._outPtr,
        BigInt(dirty)));
      if (rc < 0n) dirty = 0; // A seal_ffi rejection writes nothing.
      if (!ok(rc)) throw C.mapSealError(rc, ctx);
      const n = Number(rc), p = this._outPtr;
      if (n > outCap || !C.isValidSpan(this._exports, p, n)) throw this._poisonAbi(`${ctx}: out OOB`);
      dirty = n; const out = mem8(this._exports, p, n);
      if (!decode) return new Uint8Array(out);
      // Ops 81 and 112 check the record before decoding. Only bad wire poisons the bridge.
      let res;
      try { res = C.wcCtl(decode, [out]); }
      catch (e) { if (!(e instanceof TypeError || e?.code === 'protocol-error')) throw e; }
      if (!res) throw this._poisonAbi(`${decode === 17 ? 'select_open' : fn} layout`);
      return res;
    } finally { wipeSpan(this, 'out', dirty); wipeSpan(this, 'in', inLen); }
  }
  isSealedManifest(s) { return this._packS('is_sealed_manifest', [], s); }
  isSealedMagic(b) { const v = byteView(b); return this._packS('is_sealed_magic', [], v && sub8(v, 0, 4)); }
  openKeyring(cfg) {
    this._checkLive();
    const { dbId, dekAtRest, groupId = 0n, dekSync = null } = cfg ?? {};
    const gid = sealU60(groupId), p = this._inPtr, ctx = 'adm_seal_keyring_open', sync = dekSync != null;
    try {
      this._checkLive(); const keys = [dbId, dekAtRest, dekSync];
      for (let i = 0; i < 2 + sync; i++) this._writeIn(keys[i], i * 32, spanLen(u8(keys[i]), 32, 32, 'wrong-key'));
      const h = this._call(ctx, [p, 32n, p + 32, 32n, gid, sync ? p + 64 : 0, sync ? 32n : 0n]);
      if (h < 1n) throw C.mapSealError(h, ctx);
      return h;
    } finally { zeroSpan(this._exports, p, this._inCap, 96); }
  }
  closeKeyring(kr) {
    if (!this._disposed) try { if (C.assertU60(kr)) this._call('adm_seal_keyring_close', [kr]); } catch {}
  }
  sealManifest(kr, slot, ms24, ls) {
    const n = Array.isArray(ls) ? ls.length : -1; // One read; no numeric setter.
    if (!Number.isInteger(n) || n < 0 || n > 16) throw badArg('seal logs');
    let xs = [salt(ms24), n]; // Check each field at the point of use: a seq getter may delete salt.
    for (let i = 0; i < n; i++) {
      const l = hasOwn(ls, i) && ls[i];
      if (l && hasOwn(l, 'seq')) xs = xs.concat([l.seq, hasOwn(l, 'salt') && salt(l.salt)]);
    }
    return this._packS('manifest_seal', [kr], slot, 65536, [40, xs], r => r === 65536n);
  }
  selectAndOpenManifest(kr, minGen, slot0, slot1) {
    // Owned slots, taken before minGen.valueOf(); a slot over 64 KiB counts as empty so its sibling recovers.
    const slot = (v) => new Uint8Array(!v || spanLen(v) > 65536 ? 0 : src(v)), a = slot(slot0), b = slot(slot1);
    return this._packS('manifest_select_open', [kr, sealU60(minGen)], a, 66344,
      [41, [spanLen(a), spanLen(b)], b], r => r >= 65576n, 17);
  }
  sealSegment(kr, sk, fn, s24, raw, cs = 65536) {
    return this._packS('segment_seal', [kr, sealU60(sk)], raw, spanLen(raw) + 263268, [42, [salt(s24), cs, fn]]);
  }
  openSegment(kr, ek, fn, sb) { return this._packS('segment_open', [kr, sealU60(ek)], sb, spanLen(sb), [43, [fn]]); }
  sealLogHeader(kr, seq, fl, s24) {
    const s = sealU60(seq), f = sealU60(fl);
    spanLen(s24), spanLen(s24, 24, 24);
    return this._packS('log_header_seal', [kr, s, f], s24, 100, null, r => r === 100n);
  }
  openLogHeader(kr, raw) { return this._packS('log_header_open', [kr], raw, 40, null, r => r === 40n, 48); }
  sealLogFrame(kr, seq, s24, off, lsn, op, pay) {
    return this._packS('log_frame_seal', [kr], pay, spanLen(pay) + 64, [45, [seq, salt(s24), off, lsn, op]]);
  }
  unsealLog(kr, seq, s24, fL, cL, rL, eL, eR, mF, raw) {
    const big = typeof eL === 'bigint', end = (big || Number.isSafeInteger(eL)) && eL < 0 ? -1n : big ? eL : null;
    return this._packS('log_unseal', [kr], raw, spanLen(raw) + 4096,
      [50, [seq, salt(s24), fL, cL, rL, end, eR ? 1 : 0, mF]]); // Negative: unbounded.
  }
  checkHigherUnlistedLog(kr, seq, raw) { return this._packS('log_unseal', [kr], raw, 64, [50, [seq]], r => r === 36n); }
  sealSync(kr, dir, s24, admc) {
    spanLen(s24, 24, 24);
    return this._packS('sync_seal', [kr, sealU60(dir)], admc, spanLen(admc, 3669952) + 128, [47, [salt(s24)]]);
  }
  openSync(kr, dir, env) { return this._packS('sync_open', [kr, sealU60(dir)], env, spanLen(env, 3670016)); }
  // Wipe all memory in JS; repeat to retry.
  dispose() {
    const e = this._exports; this._disposed = true;
    if (e) try { new Uint8Array(e.memory.buffer).fill(0); this._exports = null; } catch {}
  }
}

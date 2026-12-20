/**
 * Wasm32 FFI bridges for AlienDB Mobile (`WasmBridge` + lazy-loaded `WasmSealBridge`).
 * Keeps JS strictly to WebAssembly.Instance lifecycle, fixed exchange buffer management,
 * memory-growth view refresh, trap poisoning, and seal scratch-buffer zeroization.
 */

import {
  ABI_ERR, ADMP_MIN_BYTES, ADMP_VALUE_CHARGE, ADMP_WASM_TOTAL_CAP, ADMQ_MAX_BYTES, ADMR_MAX_BYTES,
  AlienDBError, PROFILE_CORE, PROFILE_FULL, PROFILE_LOCAL, PROFILE_SEARCH, U60_MAX,
  admqEncode, admqWasmBudget, admrDecode, assertI61, errorCodeFromStatus, readU64LE, writeU32LE, writeU64LE,
} from './admp_codec.mjs';

const PROFILE_MAP = Object.assign(Object.create(null), { local: PROFILE_LOCAL, core: PROFILE_CORE, search: PROFILE_SEARCH, full: PROFILE_FULL });
const SEAL_MAX_BUF_BYTES = 68 * 1024 * 1024, te = new TextEncoder();

export function profileLevelFromName(profile) {
  if (typeof profile === 'string' && Object.hasOwn(PROFILE_MAP, profile)) return PROFILE_MAP[profile];
  throw new AlienDBError('unsupported-profile', `unknown profile: ${String(profile)}`);
}

const ABI_ERR_MAP = new Map([
  [ABI_ERR.BAD_HANDLE, ['handle-poisoned', 'bad handle', -1]], [ABI_ERR.SPAN, ['bad-argument', 'invalid buffer span', -2]],
  [ABI_ERR.RANGE, ['bad-argument', 'integer outside i61 range', -4]], [ABI_ERR.NO_RESP, ['protocol-error', 'no response pending', -5]],
  [ABI_ERR.RESP_PENDING, ['protocol-error', 'response still pending', -6]], [ABI_ERR.POISONED, ['handle-poisoned', 'handle is poisoned', -7]],
  [ABI_ERR.BUSY, ['locked', 'handle busy', -8]], [ABI_ERR.FULL, ['capacity-exceeded', 'handle table full', -9]],
]);
const mapAbiError = (rc, ctx) => {
  const ent = ABI_ERR_MAP.get(rc);
  return ent ? new AlienDBError(ent[0], `${ctx}: ${ent[1]}`, ent[2]) : new AlienDBError('protocol-error', `${ctx}: unexpected ABI error ${rc}`, Number(rc));
};

function instantiateZeroImport(wasmSource, label, requiredExports, missingCode) {
  const mod = wasmSource instanceof WebAssembly.Module ? wasmSource : new WebAssembly.Module(wasmSource);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) throw new AlienDBError('unsupported-platform', `${label} wasm module has ${imports.length} unexpected imports (expected 0)`);
  const inst = new WebAssembly.Instance(mod, {}), e = inst.exports;
  for (const sym of requiredExports) if (!Object.hasOwn(e, sym)) throw new AlienDBError(missingCode, `${label} wasm missing required export ${sym}`);
  if (typeof e.alien_lib_init === 'function') { const rc = e.alien_lib_init(); if (rc !== 0 && rc !== 0n) throw new AlienDBError('unsupported-platform', `${label} alien_lib_init failed: ${rc}`); }
  return { inst, e };
}

function allocPair(e, capA, capB, msgA, msgB) {
  const ptrA = Number(e.alien_wasm_alloc(capA)) >>> 0;
  if (!ptrA) throw new AlienDBError('capacity-exceeded', msgA);
  const ptrB = Number(e.alien_wasm_alloc(capB)) >>> 0;
  if (!ptrB) { e.alien_wasm_free(ptrA); throw new AlienDBError('capacity-exceeded', msgB); }
  return [ptrA, ptrB];
}

const ENGINE_EXPORTS = ['memory', 'adm_profile_level', 'adm_open', 'adm_exec', 'adm_read_response', 'adm_close', 'alien_wasm_alloc', 'alien_wasm_free'];

export class WasmBridge {
  constructor(wasmSource, options = {}) {
    const reqBufBytes = options.reqBufBytes ?? ADMQ_MAX_BYTES, respBufBytes = options.respBufBytes ?? ADMR_MAX_BYTES;
    if (reqBufBytes < ADMP_MIN_BYTES || reqBufBytes > ADMQ_MAX_BYTES) throw new AlienDBError('bad-argument', `invalid reqBufBytes ${reqBufBytes}`);
    if (respBufBytes < ADMP_MIN_BYTES || respBufBytes > ADMR_MAX_BYTES) throw new AlienDBError('bad-argument', `invalid respBufBytes ${respBufBytes}`);
    const { inst, e } = instantiateZeroImport(wasmSource, 'engine', ENGINE_EXPORTS, 'unsupported-platform');
    const [reqPtr, respPtr] = allocPair(e, reqBufBytes, respBufBytes, 'failed to allocate fixed Wasm request exchange buffer', 'failed to allocate fixed Wasm response exchange buffer');
    Object.assign(this, {
      _instance: inst, _exports: e, _reqCap: reqBufBytes, _respCap: respBufBytes, _decodeCap: options.decodeCap ?? ADMP_WASM_TOTAL_CAP,
      _trapped: false, _poisoned: false, _disposed: false, _allocCount: 2, _reqPtr: reqPtr, _respPtr: respPtr, _profileLevel: Number(e.adm_profile_level()),
    });
    const expLvl = options.expectedProfileLevel !== undefined ? options.expectedProfileLevel : options.profile !== undefined ? profileLevelFromName(options.profile) : null;
    if (expLvl !== null && this._profileLevel !== expLvl) {
      e.alien_wasm_free(respPtr); e.alien_wasm_free(reqPtr); this._disposed = true; this._instance = null; this._exports = null;
      throw new AlienDBError('unsupported-profile', `wasm module profile level ${this._profileLevel} does not match requested profile level ${expLvl}`);
    }
    const h = e.adm_open();
    if (typeof h !== 'bigint' || h < 1n) { e.alien_wasm_free(respPtr); e.alien_wasm_free(reqPtr); throw mapAbiError(typeof h === 'bigint' ? h : BigInt(h), 'adm_open'); }
    this._handle = assertI61(h, 'adm_open handle');
    this._initialMemoryBytes = e.memory.buffer.byteLength;
  }

  get profileLevel() { return this._profileLevel; }
  get handle() { return this._handle; }
  get reqPtr() { return this._reqPtr; }
  get respPtr() { return this._respPtr; }
  get reqCap() { return this._reqCap; }
  get respCap() { return this._respCap; }
  get allocCount() { return this._allocCount; }
  get initialMemoryBytes() { return this._initialMemoryBytes; }
  get memoryByteLength() { return this._exports ? this._exports.memory.buffer.byteLength : 0; }
  get trapped() { return this._trapped; }
  get poisoned() { return this._poisoned; }
  get disposed() { return this._disposed; }

  _discardTrapped(code, message, details) {
    this._trapped = this._poisoned = this._disposed = true; this._instance = this._exports = null;
    return new AlienDBError(code, message, 0, details);
  }
  _onTrap(cause, ctx) { return this._discardTrapped('unknown-outcome', `wasm trap during ${ctx}: ${cause instanceof Error ? cause.message : String(cause)}`, { trapped: true, cause }); }
  _onAbiViolation(msg) { return this._discardTrapped('protocol-error', msg, { trapped: true, abiViolation: true }); }
  _callAbi(ctx, fn) {
    let rc;
    try { rc = fn(); } catch (err) { throw this._onTrap(err, ctx); }
    if (typeof rc !== 'bigint') throw this._onTrap(new Error(`non-bigint ${ctx} return: ${typeof rc}`), ctx);
    if (rc < 0n) { if (rc === ABI_ERR.POISONED) this._poisoned = true; throw mapAbiError(rc, ctx); }
    return rc;
  }

  execRaw(reqBytes, callerBudget = this._decodeCap) {
    if (this._disposed || this._trapped || !this._exports) throw new AlienDBError('handle-poisoned', 'wasm bridge is disposed or trapped');
    if (this._poisoned) throw new AlienDBError('handle-poisoned', 'wasm handle is poisoned');
    if (!(reqBytes instanceof Uint8Array)) throw new AlienDBError('bad-argument', 'execRaw requires Uint8Array');
    const len = reqBytes.byteLength;
    if (len < ADMP_MIN_BYTES || len > this._reqCap) throw new AlienDBError('bad-argument', `request length ${len} outside [21, ${this._reqCap}]`);
    if (admqWasmBudget(len, callerBudget) < ADMP_VALUE_CHARGE) throw new AlienDBError('capacity-exceeded', `request length ${len} exceeds persistent wasm32 12 MiB combined budget`);
    const e = this._exports, h = assertI61(this._handle, 'handle'), len64 = assertI61(BigInt(len), 'reqLen');
    new Uint8Array(e.memory.buffer, this._reqPtr, len).set(reqBytes);
    const rlen = this._callAbi('adm_exec', () => e.adm_exec(h, this._reqPtr, len64));
    if (rlen === 0n) throw this._onTrap(new Error('adm_exec returned 0 trap sentinel'), 'adm_exec');
    if (rlen < BigInt(ADMP_MIN_BYTES) || rlen > BigInt(this._respCap)) throw this._onAbiViolation(`response length ${rlen} outside [${ADMP_MIN_BYTES}, ${this._respCap}]`);
    const readRc = this._callAbi('adm_read_response', () => e.adm_read_response(h, this._respPtr, assertI61(BigInt(this._respCap), 'respCap')));
    if (readRc !== rlen || readRc < BigInt(ADMP_MIN_BYTES) || readRc > BigInt(this._respCap)) throw this._onAbiViolation(`adm_read_response length mismatch: got ${readRc}, expected ${rlen} (cap ${this._respCap})`);
    const outLen = Number(readRc);
    if (this._respPtr + outLen > e.memory.buffer.byteLength) throw this._onAbiViolation(`response span [${this._respPtr}, ${this._respPtr + outLen}) exceeds linear memory (${e.memory.buffer.byteLength})`);
    return new Uint8Array(e.memory.buffer, this._respPtr, outLen).slice();
  }

  exec(op, body, { callerBudget = this._decodeCap, throwOnError = false } = {}) {
    const respRaw = this.execRaw(admqEncode(op, body), callerBudget), decoded = admrDecode(respRaw);
    if (throwOnError && decoded.code !== 0) throw new AlienDBError(errorCodeFromStatus(decoded.code), typeof decoded.body === 'string' ? decoded.body : `engine error status ${decoded.code}`, decoded.code);
    return { status: decoded.code, body: decoded.body, raw: respRaw };
  }

  dispose() {
    if (this._disposed) return;
    this._disposed = true;
    const e = this._exports;
    if (e && !this._trapped) for (const fn of [() => e.adm_close(this._handle), () => e.alien_wasm_free(this._respPtr), () => e.alien_wasm_free(this._reqPtr)]) try { fn(); } catch {}
    this._instance = this._exports = null;
  }
}

function validateSealU60(val, name) {
  let b;
  try { b = BigInt(val ?? 0n); } catch { throw new AlienDBError('bad-argument', `${name} must be an integer in [0, 2^60 - 1]`); }
  if (b < 0n || b > U60_MAX) throw new AlienDBError('bad-argument', `${name} out of range [0, 2^60 - 1]: ${b}`);
  return b;
}

const SEAL_ERR_MAP = new Map([
  [-1, ['unsupported-profile', 'unsupported seal cipher suite or domain']], [-18, ['unsupported-profile', 'unsupported seal cipher suite or domain']],
  [-2, ['wrong-key', 'invalid or wrong key']], [-3, ['wrong-key', 'invalid or wrong key']], [-6, ['wrong-key', 'invalid or wrong key']], [-19, ['wrong-key', 'invalid or wrong key']],
  [-7, ['auth-failed', 'authentication or rollback check failed']], [-8, ['auth-failed', 'authentication or rollback check failed']], [-20, ['auth-failed', 'authentication or rollback check failed']],
  [-104, ['capacity-exceeded', 'seal capacity exceeded']], [-105, ['capacity-exceeded', 'seal capacity exceeded']],
  [-101, ['bad-argument', 'invalid seal FFI argument']], [-102, ['bad-argument', 'invalid seal FFI argument']], [-103, ['bad-argument', 'invalid seal FFI argument']],
]);
const mapSealError = (rc, ctx) => { const n = Number(rc), [code, msg] = SEAL_ERR_MAP.get(n) ?? ['database-corrupt', 'sealed data corrupt']; return new AlienDBError(code, `${ctx}: ${msg} (${n})`, n); };

const SEAL_EXPORTS = [
  'memory', 'adm_seal_version', 'adm_seal_suite', 'adm_seal_is_sealed_manifest', 'adm_seal_is_sealed_magic', 'adm_seal_keyring_open', 'adm_seal_keyring_close',
  'adm_seal_manifest_seal', 'adm_seal_manifest_select_open', 'adm_seal_segment_seal', 'adm_seal_segment_open', 'adm_seal_log_header_seal',
  'adm_seal_log_header_open', 'adm_seal_log_frame_seal', 'adm_seal_log_frame_open', 'adm_seal_log_unseal', 'adm_seal_sync_seal', 'adm_seal_sync_open',
  'alien_wasm_alloc', 'alien_wasm_free',
];

/** Opt-in Wasm32 ADME v1 sealing bridge wrapping `profile_seal.wasm` (Option 6A, zeroed scratch buffers). */
export class WasmSealBridge {
  constructor(wasmSource, options = {}) {
    const inCap = Math.min(SEAL_MAX_BUF_BYTES, Math.max(65536, options.inBufBytes ?? 1048576));
    const outCap = Math.min(SEAL_MAX_BUF_BYTES, Math.max(65536, options.outBufBytes ?? 1048576));
    const { inst, e } = instantiateZeroImport(wasmSource, 'seal', SEAL_EXPORTS, 'unsupported-profile');
    const [inPtr, outPtr] = allocPair(e, inCap, outCap, 'failed to allocate seal input buffer', 'failed to allocate seal output buffer');
    Object.assign(this, { _instance: inst, _exports: e, _inPtr: inPtr, _outPtr: outPtr, _inCap: inCap, _outCap: outCap, _disposed: false, _trapped: false });
  }

  get trapped() { return this._trapped; }
  _checkLive() { if (this._disposed || this._trapped || !this._exports) throw new AlienDBError('handle-poisoned', 'seal bridge is disposed'); }
  _callExport(ctx, fn) {
    try { return fn(); } catch (err) { this._trapped = true; this.dispose(); throw new AlienDBError('handle-poisoned', `${ctx}: seal wasm trapped (${err?.message ?? err})`, null, { trapped: true }); }
  }
  _zeroSpan(ptr, cap, len) { if (!this._disposed && this._exports && len > 0) try { new Uint8Array(this._exports.memory.buffer, ptr, Math.min(len, cap)).fill(0); } catch {} }

  _growBuf(isOut, need) {
    const cap = isOut ? this._outCap : this._inCap;
    if (need <= cap) return;
    if (need > SEAL_MAX_BUF_BYTES) throw new AlienDBError('capacity-exceeded', `seal ${isOut ? 'output' : 'input'} ${need} exceeds max cap ${SEAL_MAX_BUF_BYTES}`);
    const nextCap = Math.min(SEAL_MAX_BUF_BYTES, Math.max(need, cap * 2)), tag = isOut ? 'out' : 'in';
    const newPtr = this._callExport(`alien_wasm_alloc(${tag})`, () => Number(this._exports.alien_wasm_alloc(nextCap)) >>> 0);
    if (!newPtr) throw new AlienDBError('capacity-exceeded', `failed to grow seal buffer to ${nextCap}`);
    const oldPtr = isOut ? this._outPtr : this._inPtr;
    this._zeroSpan(oldPtr, cap, cap);
    this._callExport(`alien_wasm_free(${tag})`, () => this._exports.alien_wasm_free(oldPtr));
    if (isOut) { this._outPtr = newPtr; this._outCap = nextCap; } else { this._inPtr = newPtr; this._inCap = nextCap; }
  }

  _writeIn(bytes, offset = 0) {
    this._growBuf(false, offset + bytes.byteLength);
    new Uint8Array(this._exports.memory.buffer, this._inPtr + offset, bytes.byteLength).set(bytes);
    return this._inPtr + offset;
  }

  _execSeal(ctx, req, outCap, checkRc, invoke, wipeReq = true) {
    let rc = 0n, written = false;
    try {
      this._checkLive(); this._growBuf(true, outCap);
      const ptr = this._writeIn(req, 0); written = true;
      rc = this._callExport(ctx, () => invoke(ptr, BigInt(req.byteLength), this._outPtr, BigInt(this._outCap)));
      if (!checkRc(rc)) throw mapSealError(rc, ctx);
      const out = new Uint8Array(this._exports.memory.buffer, this._outPtr, Number(rc)).slice();
      this._zeroSpan(this._outPtr, this._outCap, Number(rc));
      return out;
    } finally {
      if (wipeReq && req) req.fill(0);
      if (written) this._zeroSpan(this._inPtr, this._inCap, req.byteLength);
      if (rc > 0n) this._zeroSpan(this._outPtr, this._outCap, Number(rc));
    }
  }

  _probeFlag(ctx, bytes, fn) {
    this._checkLive();
    const ptr = this._writeIn(bytes, 0);
    try { return this._callExport(ctx, () => fn(ptr, BigInt(bytes.byteLength))) === 1n; } finally { this._zeroSpan(this._inPtr, this._inCap, bytes.byteLength); }
  }
  isSealedManifest(slotBytes) { return this._probeFlag('adm_seal_is_sealed_manifest', slotBytes, (p, l) => this._exports.adm_seal_is_sealed_manifest(p, l)); }
  isSealedMagic(bytes) { this._checkLive(); return this._probeFlag('adm_seal_is_sealed_magic', bytes.subarray(0, Math.min(bytes.byteLength, 4)), (p, l) => this._exports.adm_seal_is_sealed_magic(p, l)); }

  openKeyring({ dbId, dekAtRest, groupId = 0n, dekSync = null }) {
    this._checkLive();
    const chk32 = (v, nm) => { if (!(v instanceof Uint8Array) || v.byteLength !== 32) throw new AlienDBError('wrong-key', `${nm} must be 32 bytes`); };
    chk32(dbId, 'dbId'); chk32(dekAtRest, 'dekAtRest'); if (dekSync != null) chk32(dekSync, 'dekSync');
    const gid = validateSealU60(groupId ?? 0n, 'groupId');
    let h;
    try {
      const didPtr = this._writeIn(dbId, 0), arPtr = this._writeIn(dekAtRest, 32), syPtr = dekSync != null ? this._writeIn(dekSync, 64) : 0;
      h = this._callExport('adm_seal_keyring_open', () => this._exports.adm_seal_keyring_open(didPtr, 32n, arPtr, 32n, gid, syPtr, dekSync != null ? 32n : 0n));
    } finally { this._zeroSpan(this._inPtr, this._inCap, 96); }
    if (h < 1n) throw mapSealError(h, 'adm_seal_keyring_open');
    return h;
  }
  closeKeyring(kr) { if (!this._disposed && this._exports && kr && kr >= 1n) try { this._exports.adm_seal_keyring_close(kr); } catch {} }

  sealManifest(kr, unsealedSlot64k, msalt24, logSalts) {
    const req = new Uint8Array(28 + logSalts.length * 32 + 65536);
    req.set(msalt24, 0); writeU32LE(req, 24, logSalts.length);
    for (let i = 0; i < logSalts.length; i++) { writeU64LE(req, 28 + i * 32, logSalts[i].seq); req.set(logSalts[i].salt, 36 + i * 32); }
    req.set(unsealedSlot64k, 28 + logSalts.length * 32);
    return this._execSeal('adm_seal_manifest_seal', req, 65536, (r) => r === 65536n, (p, l, o, c) => this._exports.adm_seal_manifest_seal(kr, p, l, o, c));
  }

  selectAndOpenManifest(kr, minGen, slot0, slot1) {
    const minGenBig = validateSealU60(minGen ?? 0n, 'minGeneration'), s0 = slot0 ?? new Uint8Array(0), s1 = slot1 ?? new Uint8Array(0);
    const req = new Uint8Array(8 + s0.byteLength + s1.byteLength);
    writeU32LE(req, 0, s0.byteLength); writeU32LE(req, 4, s1.byteLength); req.set(s0, 8); req.set(s1, 8 + s0.byteLength);
    const out = this._execSeal('adm_seal_manifest_select_open', req, 40 + 16 * 48 + 65536, (r) => r >= 40n + 65536n, (p, l, o, c) => this._exports.adm_seal_manifest_select_open(kr, minGenBig, p, l, o, c));
    const numLogs = Number(readU64LE(out, 32)), logs = [];
    for (let i = 0; i < numLogs; i++) { const off = 40 + i * 48; logs.push({ seq: readU64LE(out, off), salt: out.slice(off + 8, off + 32), firstLsn: readU64LE(out, off + 32), replayEndLsn: readU64LE(out, off + 40) }); }
    const res = { selectedSlot: Number(readU64LE(out, 0)), generation: readU64LE(out, 8), cutLsn: readU64LE(out, 16), durableFrontier: readU64LE(out, 24), logs, unsealedSlot: out.slice(40 + numLogs * 48, 40 + numLogs * 48 + 65536) };
    out.fill(0); return res;
  }

  sealSegment(kr, segKind, fname, salt24, rawAdms, chunkSize = 65536) {
    const sk = validateSealU60(segKind, 'segKind'), fn = te.encode(fname), req = new Uint8Array(32 + fn.byteLength + rawAdms.byteLength);
    req.set(salt24, 0); writeU32LE(req, 24, chunkSize); writeU32LE(req, 28, fn.byteLength); req.set(fn, 32); req.set(rawAdms, 32 + fn.byteLength);
    return this._execSeal('adm_seal_segment_seal', req, rawAdms.byteLength + 263268, (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_segment_seal(kr, sk, p, l, o, c));
  }
  openSegment(kr, expectedKind, fname, sealedBytes) {
    const ek = validateSealU60(expectedKind, 'expectedKind'), fn = te.encode(fname), req = new Uint8Array(4 + fn.byteLength + sealedBytes.byteLength);
    writeU32LE(req, 0, fn.byteLength); req.set(fn, 4); req.set(sealedBytes, 4 + fn.byteLength);
    return this._execSeal('adm_seal_segment_open', req, Math.max(1024, sealedBytes.byteLength), (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_segment_open(kr, ek, p, l, o, c));
  }
  sealLogHeader(kr, logSeq, firstLsn, salt24) {
    const seq = validateSealU60(logSeq, 'logSeq'), first = validateSealU60(firstLsn, 'firstLsn');
    return this._execSeal('adm_seal_log_header_seal', salt24, 100, (r) => r === 100n, (p, _l, o, c) => this._exports.adm_seal_log_header_seal(kr, seq, first, p, o, c), false);
  }
  openLogHeader(kr, rawBytes) {
    const out = this._execSeal('adm_seal_log_header_open', rawBytes, 40, (r) => r === 40n, (p, l, o, c) => this._exports.adm_seal_log_header_open(kr, p, l, o, c), false);
    const res = { logSeq: readU64LE(out, 0), firstLsn: readU64LE(out, 8), salt: out.slice(16, 40) }; out.fill(0); return res;
  }
  sealLogFrame(kr, logSeq, salt24, fileOffset, lsn, opcode, payload) {
    const req = new Uint8Array(52 + payload.byteLength);
    writeU64LE(req, 0, validateSealU60(logSeq, 'logSeq')); req.set(salt24, 8);
    writeU64LE(req, 32, validateSealU60(fileOffset, 'fileOffset')); writeU64LE(req, 40, validateSealU60(lsn, 'lsn')); writeU32LE(req, 48, opcode); req.set(payload, 52);
    return this._execSeal('adm_seal_log_frame_seal', req, payload.byteLength + 64, (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_log_frame_seal(kr, p, l, o, c));
  }
  unsealLog(kr, logSeq, salt24, firstLsn, cutLsn, reqLsn, endLsn, endRecorded, maxFrames, rawBytes) {
    const req = new Uint8Array(72 + rawBytes.byteLength);
    writeU64LE(req, 0, validateSealU60(logSeq, 'logSeq')); req.set(salt24, 8);
    writeU64LE(req, 32, firstLsn); writeU64LE(req, 40, cutLsn); writeU64LE(req, 48, reqLsn);
    writeU64LE(req, 56, endLsn < 0n ? 0n : endLsn + 1n); writeU32LE(req, 64, endRecorded ? 1 : 0); writeU32LE(req, 68, maxFrames); req.set(rawBytes, 72);
    return this._execSeal('adm_seal_log_unseal', req, rawBytes.byteLength + 4096, (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_log_unseal(kr, p, l, o, c));
  }
  checkHigherUnlistedLog(kr, expectedSeq, rawBytes) {
    const req = new Uint8Array(72 + rawBytes.byteLength);
    writeU64LE(req, 0, validateSealU60(expectedSeq, 'expectedSeq')); req.fill(1, 8, 32); writeU64LE(req, 32, 1n); writeU32LE(req, 64, 2); req.set(rawBytes, 72);
    return this._execSeal('adm_seal_log_unseal(suspect)', req, 64, (r) => r === 36n, (p, l, o, c) => this._exports.adm_seal_log_unseal(kr, p, l, o, c));
  }
  sealSync(kr, direction, salt24, rawAdmc) {
    const dir = validateSealU60(direction, 'direction');
    if (!(salt24 instanceof Uint8Array) || salt24.byteLength !== 24) throw new AlienDBError('bad-argument', 'sealSync: salt24 must be 24-byte Uint8Array');
    if (!(rawAdmc instanceof Uint8Array) || rawAdmc.byteLength > 3669952) throw new AlienDBError('bad-argument', 'sealSync: rawAdmc must be Uint8Array <= 3669952 bytes');
    const req = new Uint8Array(24 + rawAdmc.byteLength); req.set(salt24, 0); req.set(rawAdmc, 24);
    return this._execSeal('adm_seal_sync_seal', req, rawAdmc.byteLength + 128, (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_sync_seal(kr, dir, p, l, o, c));
  }
  openSync(kr, expectedDir, sealedEnv) {
    const dir = validateSealU60(expectedDir, 'expectedDir');
    if (!(sealedEnv instanceof Uint8Array) || sealedEnv.byteLength > 3670016) throw new AlienDBError('bad-argument', 'openSync: sealedEnv must be Uint8Array <= 3670016 bytes');
    return this._execSeal('adm_seal_sync_open', sealedEnv, Math.max(1024, sealedEnv.byteLength), (r) => r > 0n, (p, l, o, c) => this._exports.adm_seal_sync_open(kr, dir, p, l, o, c), false);
  }

  dispose() {
    if (this._disposed) return;
    const e = this._exports;
    if (e) {
      this._zeroSpan(this._inPtr, this._inCap, this._inCap); this._zeroSpan(this._outPtr, this._outCap, this._outCap);
      if (!this._trapped) { try { e.alien_wasm_free(this._outPtr); } catch {} try { e.alien_wasm_free(this._inPtr); } catch {} }
    }
    this._disposed = true; this._instance = this._exports = null;
  }
}

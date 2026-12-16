// [Alien pure view (js) | 146 fns, 10 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a, b) { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s) { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out = [];
  for (const ch of s) {
    const c = ch.codePointAt(0);
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i) { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v, i) { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v) { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s, i, j) { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a, b) { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_tls_sansio_core

// export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansio-stage-hrr-sent, sansio-stage-cr-done, sansio-hrr-stage-ok-p, sansio-record-len-ok-p, sansio-strip-inner-ct, sansioclientcred, make-sansioclientcred, sansioclientcred-cert-der, sansioclientcred-ed25519-seed, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansiocorectx-hs-frag-pieces, sansiocorectx-hs-frag-len, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-on-hs-record-mtls, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

// import result as r

// import acr_tls_crypto as tc

// import acr_tls_pqc as pqc

// import crypto as c

// import crypto_mlkem as kem

// import x509 as x509

// import x509_ext as xext

// import x509_verify as xver

// import x509_crypto as xc

// import x509_pqc as xpqc

/** IANA TLS 1.3 cipher suite identifiers. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioCsAes128Gcm() {
  return 4865n;
}

/** IANA TLS_AES_256_GCM_SHA384 (0x1302). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioCsAes256Gcm() {
  return 4866n;
}

/** IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioCsChacha20() {
  return 4867n;
}

/** OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioSuiteGcm() {
  return 1n;
}

/** OsNet cipher-suite-id for ChaCha20-Poly1305. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioSuiteChacha() {
  return 2n;
}

/** Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioLimitGcm() {
  return 8388608n;
}

/** Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioLimitChacha() {
  return 281474976710655n;
}

/** Handshake progression stages encoded in hs-state. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageChSent() {
  return 1n;
}

/** ServerHello verified; handshake secrets installed in SecretSlots. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageShDone() {
  return 2n;
}

/** EncryptedExtensions verified. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageEeDone() {
  return 3n;
}

/** Server Certificate message parsed. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageCertDone() {
  return 4n;
}

/** Server CertificateVerify signature verified against leaf key. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageCvDone() {
  return 5n;
}

/** Handshake complete; application SecretSlots installed. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageReady() {
  return 6n;
}

/** HelloRetryRequest processed and ClientHello2 emitted (forbids any second HRR per RFC 8446 Section 4.1.4). */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageHrrSent() {
  return 7n;
}

/** Server CertificateRequest (mTLS, type 13) received after EncryptedExtensions. */
/** @returns {bigint} */
function acr_tls_sansio_core__sansioStageCrDone() {
  return 8n;
}

/** Pure guard (Lean-extracted): HelloRetryRequest is permitted ONLY in stage CH_SENT (single-HRR invariant). */
/** @param {bigint} stage @returns {boolean} */
function acr_tls_sansio_core__sansioHrrStageOkP(stage) {
  return al_bool((stage === acr_tls_sansio_core__sansioStageChSent()));
}

/** Pure guard (Lean-extracted): TLS 1.3 outer record length rlen and u16 header length wlen lie within RFC 8446 bounds. */
/** @param {bigint} rlen @param {bigint} wlen @returns {boolean} */
function acr_tls_sansio_core__sansioRecordLenOkP(rlen, wlen) {
  return (
    al_bool((rlen >= 22n)) &&
    (
      al_bool((rlen <= 16645n)) &&
      (
        al_bool((al_wrap((5n + wlen)) === rlen)) &&
        al_bool((wlen <= acr_tls_sansio_core__maxCiphertext()))
      )
    )
  );
}

/** Opt-in mTLS client identity (leaf X.509 DER certificate and 32-byte Ed25519 private seed). */
class AcrTlsSansioCore__SansIoClientCred {
  constructor(certDer, ed25519Seed) {
    this.certDer = certDer;
    this.ed25519Seed = ed25519Seed;
    Object.freeze(this);
  }
}

/** Hard resource caps aligned with RFC 8446 and os_net_tls_native. */
// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxPlaintext() {
  return 16384n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxCiphertext() {
  return 16640n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxTranscript() {
  return 24576n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxHsFrag() {
  return 16384n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxCertChainBytes() {
  return 12288n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxClassicalCerts() {
  return 4n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__maxPqcCerts() {
  return 2n;
}

/** TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem). */
// local
/** @returns {bigint} */
function acr_tls_sansio_core__grpX25519() {
  return 29n;
}

// local
/** @returns {bigint} */
function acr_tls_sansio_core__grpX25519Mlkem768() {
  return 4588n;
}

/** Client configuration projected from TlsSansIoConfig. */
class AcrTlsSansioCore__SansIoCfg {
  constructor(tlsMode, kexPolicy, sni, alpn, caDers, pins, txRecordLimit) {
    this.tlsMode = tlsMode;
    this.kexPolicy = kexPolicy;
    this.sni = sni;
    this.alpn = alpn;
    this.caDers = caDers;
    this.pins = pins;
    this.txRecordLimit = txRecordLimit;
    Object.freeze(this);
  }
}

/** Authenticated server certificate and session facts produced on HANDSHAKE_DONE. */
class AcrTlsSansioCore__SansIoPeerInfo {
  constructor(leafPubkey, certVerifyPubkey, sanDns, sanIp, sanOk, chainOk, pinOk, kexHybrid, alpn, notBeforeMs, notAfterMs, certCount, certChainBytes, certBounds, aeadLimit) {
    this.leafPubkey = leafPubkey;
    this.certVerifyPubkey = certVerifyPubkey;
    this.sanDns = sanDns;
    this.sanIp = sanIp;
    this.sanOk = sanOk;
    this.chainOk = chainOk;
    this.pinOk = pinOk;
    this.kexHybrid = kexHybrid;
    this.alpn = alpn;
    this.notBeforeMs = notBeforeMs;
    this.notAfterMs = notAfterMs;
    this.certCount = certCount;
    this.certChainBytes = certChainBytes;
    this.certBounds = certBounds;
    this.aeadLimit = aeadLimit;
    Object.freeze(this);
  }
}

/** Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state + structured HS fragments. */
class AcrTlsSansioCore__SansIoCoreCtx {
  constructor(ctxId, epoch, txSeq, rxSeq, aeadLimit, suiteId, wiped, slotHandle, hsState, hsFragPieces, hsFragLen) {
    this.ctxId = ctxId;
    this.epoch = epoch;
    this.txSeq = txSeq;
    this.rxSeq = rxSeq;
    this.aeadLimit = aeadLimit;
    this.suiteId = suiteId;
    this.wiped = wiped;
    this.slotHandle = slotHandle;
    this.hsState = hsState;
    this.hsFragPieces = hsFragPieces;
    this.hsFragLen = hsFragLen;
    Object.freeze(this);
  }
}

/** Decrypted post-handshake application/control event emitted ONLY post-AEAD. */
/** @typedef {{ tag: "AcrTlsSansioCore__SansEvNone" } | { tag: "AcrTlsSansioCore__SansEvPlaintext", data: string } | { tag: "AcrTlsSansioCore__SansEvCloseNotify" } | { tag: "AcrTlsSansioCore__SansEvKeyUpdate", updateReq: boolean } | { tag: "AcrTlsSansioCore__SansEvFatalAlert", desc: bigint }} AcrTlsSansioCore__SansIoAppEv */
/** @returns {AcrTlsSansioCore__SansIoAppEv} */
function AcrTlsSansioCore__SansEvNone() { return { tag: "AcrTlsSansioCore__SansEvNone" }; }
/** @param {string} data @returns {AcrTlsSansioCore__SansIoAppEv} */
function AcrTlsSansioCore__SansEvPlaintext(data) { return { tag: "AcrTlsSansioCore__SansEvPlaintext", data }; }
/** @returns {AcrTlsSansioCore__SansIoAppEv} */
function AcrTlsSansioCore__SansEvCloseNotify() { return { tag: "AcrTlsSansioCore__SansEvCloseNotify" }; }
/** @param {boolean} updateReq @returns {AcrTlsSansioCore__SansIoAppEv} */
function AcrTlsSansioCore__SansEvKeyUpdate(updateReq) { return { tag: "AcrTlsSansioCore__SansEvKeyUpdate", updateReq }; }
/** @param {bigint} desc @returns {AcrTlsSansioCore__SansIoAppEv} */
function AcrTlsSansioCore__SansEvFatalAlert(desc) { return { tag: "AcrTlsSansioCore__SansEvFatalAlert", desc }; }

/** Disjoint affine outcome for every core operation. */
/** @typedef {{ tag: "AcrTlsSansioCore__SansStepOk", ctx: AcrTlsSansioCore__SansIoCoreCtx, outBytes: string, ev: AcrTlsSansioCore__SansIoAppEv } | { tag: "AcrTlsSansioCore__SansStepDone", ctx: AcrTlsSansioCore__SansIoCoreCtx, outBytes: string, peer: AcrTlsSansioCore__SansIoPeerInfo } | { tag: "AcrTlsSansioCore__SansStepRetry", ctx: AcrTlsSansioCore__SansIoCoreCtx, code: string } | { tag: "AcrTlsSansioCore__SansStepFatal", ctxId: bigint, code: string }} AcrTlsSansioCore__SansIoStep */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} outBytes @param {AcrTlsSansioCore__SansIoAppEv} ev @returns {AcrTlsSansioCore__SansIoStep} */
function AcrTlsSansioCore__SansStepOk(ctx, outBytes, ev) { return { tag: "AcrTlsSansioCore__SansStepOk", ctx, outBytes, ev }; }
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} outBytes @param {AcrTlsSansioCore__SansIoPeerInfo} peer @returns {AcrTlsSansioCore__SansIoStep} */
function AcrTlsSansioCore__SansStepDone(ctx, outBytes, peer) { return { tag: "AcrTlsSansioCore__SansStepDone", ctx, outBytes, peer }; }
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} code @returns {AcrTlsSansioCore__SansIoStep} */
function AcrTlsSansioCore__SansStepRetry(ctx, code) { return { tag: "AcrTlsSansioCore__SansStepRetry", ctx, code }; }
/** @param {bigint} ctxId @param {string} code @returns {AcrTlsSansioCore__SansIoStep} */
function AcrTlsSansioCore__SansStepFatal(ctxId, code) { return { tag: "AcrTlsSansioCore__SansStepFatal", ctxId, code }; }

/**
 * Internal unpacked handshake progress blob (zero plaintext secret keys; cr-ctx is "" or "1"||req-ctx).
 * Pending encrypted HS fragments are stored as a reversed piece stack (newest first) + exact byte length.
 */
class AcrTlsSansioCore__HsState {
  constructor(stage, kexHybrid, hsRxSeq, wrappedSec, transcript, fragPieces, fragLen, alpn, certDers, cvPubkey, crCtx) {
    this.stage = stage;
    this.kexHybrid = kexHybrid;
    this.hsRxSeq = hsRxSeq;
    this.wrappedSec = wrappedSec;
    this.transcript = transcript;
    this.fragPieces = fragPieces;
    this.fragLen = fragLen;
    this.alpn = alpn;
    this.certDers = certDers;
    this.cvPubkey = cvPubkey;
    this.crCtx = crCtx;
    Object.freeze(this);
  }
}

/** Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes). */
class AcrTlsSansioCore__SlotBag {
  constructor(ctag, s0, s1, s2, s3) {
    this.ctag = ctag;
    this.s0 = s0;
    this.s1 = s1;
    this.s2 = s2;
    this.s3 = s3;
    Object.freeze(this);
  }
}

/** Append a 16-bit big-endian unsigned integer to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU16Be(sb, v) {
  const s1 = strbufPushByteBang(sb, ((v >> 8n) & 255n)); // !unique
  return strbufPushByteBang(s1, (v & 255n));
}

/** Append a 24-bit big-endian unsigned integer to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU24Be(sb, v) {
  const s1 = strbufPushByteBang(sb, ((v >> 16n) & 255n)); // !unique
  const s2 = strbufPushByteBang(s1, ((v >> 8n) & 255n)); // !unique
  return strbufPushByteBang(s2, (v & 255n));
}

/** Append a 32-bit big-endian unsigned integer to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU32Be(sb, v) {
  const s1 = strbufPushByteBang(sb, ((v >> 24n) & 255n)); // !unique
  const s2 = strbufPushByteBang(s1, ((v >> 16n) & 255n)); // !unique
  const s3 = strbufPushByteBang(s2, ((v >> 8n) & 255n)); // !unique
  return strbufPushByteBang(s3, (v & 255n));
}

/** Append a 16-bit little-endian unsigned integer to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU16Le(sb, v) {
  const s1 = strbufPushByteBang(sb, (v & 255n)); // !unique
  return strbufPushByteBang(s1, ((v >> 8n) & 255n));
}

/** Append a 64-bit little-endian unsigned integer to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU64Le(sb, v) {
  const s1 = strbufPushByteBang(sb, (v & 255n)); // !unique
  const s2 = strbufPushByteBang(s1, ((v >> 8n) & 255n)); // !unique
  const s3 = strbufPushByteBang(s2, ((v >> 16n) & 255n)); // !unique
  const s4 = strbufPushByteBang(s3, ((v >> 24n) & 255n)); // !unique
  const s5 = strbufPushByteBang(s4, ((v >> 32n) & 255n)); // !unique
  const s6 = strbufPushByteBang(s5, ((v >> 40n) & 255n)); // !unique
  const s7 = strbufPushByteBang(s6, ((v >> 48n) & 255n)); // !unique
  return strbufPushByteBang(s7, ((v >> 56n) & 255n));
}

/** Decode an unsigned 32-bit big-endian integer from s at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls_sansio_core__u32BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 24n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 2n))) << 8n)) | al_at(s, al_wrap((i + 3n))))));
}

/** Append a 32-bit length-prefixed byte string to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {string} s @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushLv32(sb, s) {
  const s1 = acr_tls_sansio_core__pushU32Be(sb, al_len(s)); // !unique
  return strbufPushStrBang(s1, s);
}

/** Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off). */
// local
/** @param {string} blob @param {bigint} off @returns {([string, bigint] | null)} */
function acr_tls_sansio_core__readLv32(blob, off) {
  const n = al_len(blob);
  if ((al_wrap((off + 4n)) > n)) {
    return null;
  } else {
    const l = acr_tls_sansio_core__u32BeAt(blob, off);
    const st = al_wrap((off + 4n));
    const en = al_wrap((st + l));
    if (((l < 0n) || (en > n))) {
      return null;
    } else {
      return cons(al_sub(blob, st, en), en);
    }
  }
}

/** Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf. */
// local
/** @param {Strbuf} sb @param {bigint} v @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function acr_tls_sansio_core__pushU64Be(sb, v) {
  return acr_tls_sansio_core__pushU32Be(acr_tls_sansio_core__pushU32Be(sb, (v >> 32n)), v);
}

/** Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_tls_sansio_core__u64BeAt(s, i) {
  const hi = acr_tls_sansio_core__u32BeAt(s, i);
  const lo = acr_tls_sansio_core__u32BeAt(s, al_wrap((i + 4n)));
  return (al_wrap((hi << 32n)) | lo);
}

/** Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles). */
// local
/** @param {bigint} tagByte @param {AcrTlsSansioCore__SlotBag} b @returns {string} */
function acr_tls_sansio_core__encodeSlotBag(tagByte, b) {
  const sb = strbufNew(34n); // !unique
  const sb_2 = strbufPushByteBang(sb, tagByte); // !unique
  const sb_3 = strbufPushByteBang(sb_2, (acr_tls_sansio_core__slotbagCtag(b) & 3n)); // !unique
  const sb_4 = acr_tls_sansio_core__pushU64Be(sb_3, acr_tls_sansio_core__slotbagS0(b)); // !unique
  const sb_5 = acr_tls_sansio_core__pushU64Be(sb_4, acr_tls_sansio_core__slotbagS1(b)); // !unique
  const sb_6 = acr_tls_sansio_core__pushU64Be(sb_5, acr_tls_sansio_core__slotbagS2(b)); // !unique
  const sb_7 = acr_tls_sansio_core__pushU64Be(sb_6, acr_tls_sansio_core__slotbagS3(b)); // !unique
  return strbufToStr(sb_7);
}

/** Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H'). */
// local
/** @param {string} s @param {bigint} wantTag @returns {(AcrTlsSansioCore__SlotBag | null)} */
function acr_tls_sansio_core__decodeSlotBag(s, wantTag) {
  if ((al_len(s) < 34n)) {
    return null;
  } else {
    const tb = al_at(s, 0n);
    const ct = al_at(s, 1n);
    if (((ct > 3n) ||
      ((wantTag === 0n) && (!((tb === 82n) || (tb === 72n)))) ||
      ((wantTag > 0n) && (!(tb === wantTag))))) {
      return null;
    } else {
      return acr_tls_sansio_core__makeSlotbag(
        ct,
        acr_tls_sansio_core__u64BeAt(s, 2n),
        acr_tls_sansio_core__u64BeAt(s, 10n),
        acr_tls_sansio_core__u64BeAt(s, 18n),
        acr_tls_sansio_core__u64BeAt(s, 26n)
      );
    }
  }
}

/** Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0. */
// local
/** @param {bigint} ctag @returns {bigint} */
function acr_tls_sansio_core__ctagToCipher(ctag) {
  if ((ctag === 1n)) {
    return acr_tls_sansio_core__sansioCsAes128Gcm();
  } else if ((ctag === 2n)) {
    return acr_tls_sansio_core__sansioCsAes256Gcm();
  } else if ((ctag === 3n)) {
    return acr_tls_sansio_core__sansioCsChacha20();
  } else {
    return 0n;
  }
}

/** Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0. */
// local
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_sansio_core__cipherToCtag(cipher) {
  if ((cipher === acr_tls_sansio_core__sansioCsAes128Gcm())) {
    return 1n;
  } else if ((cipher === acr_tls_sansio_core__sansioCsAes256Gcm())) {
    return 2n;
  } else if ((cipher === acr_tls_sansio_core__sansioCsChacha20())) {
    return 3n;
  } else {
    return 0n;
  }
}

/** Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384). */
// local
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_sansio_core__cipherToHalg(cipher) {
  if ((cipher === acr_tls_sansio_core__sansioCsAes256Gcm())) {
    return 2n;
  } else {
    return 1n;
  }
}

/** Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20). */
// local
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_sansio_core__cipherToSuiteId(cipher) {
  if ((cipher === acr_tls_sansio_core__sansioCsChacha20())) {
    return acr_tls_sansio_core__sansioSuiteChacha();
  } else {
    return acr_tls_sansio_core__sansioSuiteGcm();
  }
}

/** Map IANA cipher suite ID to its per-key AEAD sequence ceiling. */
// local
/** @param {bigint} cipher @returns {bigint} */
function acr_tls_sansio_core__cipherToAeadLimit(cipher) {
  if ((cipher === acr_tls_sansio_core__sansioCsChacha20())) {
    return acr_tls_sansio_core__sansioLimitChacha();
  } else {
    return acr_tls_sansio_core__sansioLimitGcm();
  }
}

/** Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped). */
// local
/** @param {AcrTlsSansioCore__SlotBag} b @returns {boolean} */
function acr_tls_sansio_core__wipeSlotBagBang(b) {
  return pqc.tlsSlotWipeAllBang(
    acr_tls_sansio_core__slotbagS0(b),
    acr_tls_sansio_core__slotbagS1(b),
    acr_tls_sansio_core__slotbagS2(b),
    acr_tls_sansio_core__slotbagS3(b)
  );
}

/** Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle). */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {boolean} */
function acr_tls_sansio_core__sansioWipeCtxSlotsBang(ctx) {
  const sh = acr_tls_sansio_core__sansiocorectxSlotHandle(ctx);
  const bag = acr_tls_sansio_core__decodeSlotBag(acr_tls_sansio_core__sansiocorectxHsState(ctx), 0n);
  const _w1 = ((!(bag === null)) ? acr_tls_sansio_core__wipeSlotBagBang(bag) : true);
  const _w2 = ((sh > 0n) ? secretSlotWipeBang(sh) : null);
  return true;
}

/** Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid). */
// local
/** @param {bigint} suiteId @param {bigint} pairLen @returns {bigint} */
function acr_tls_sansio_core__readySlotCipher(suiteId, pairLen) {
  if (((suiteId === acr_tls_sansio_core__sansioSuiteGcm()) && (pairLen === 64n))) {
    return acr_tls_sansio_core__sansioCsAes128Gcm();
  } else if (((suiteId === acr_tls_sansio_core__sansioSuiteGcm()) && (pairLen === 96n))) {
    return acr_tls_sansio_core__sansioCsAes256Gcm();
  } else if (((suiteId === acr_tls_sansio_core__sansioSuiteChacha()) && (pairLen === 64n))) {
    return acr_tls_sansio_core__sansioCsChacha20();
  } else {
    return 0n;
  }
}

/** Resolve cipher tag (1=AES-128-GCM, 2=AES-256-GCM, 3=ChaCha20) for a live post-Ready ctx, else 0. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {bigint} */
function acr_tls_sansio_core__readySlotStag(ctx) {
  const sh = acr_tls_sansio_core__sansiocorectxSlotHandle(ctx);
  if ((al_truthy(acr_tls_sansio_core__sansiocorectxWiped(ctx)) ||
    (acr_tls_sansio_core__sansiocorectxEpoch(ctx) < 1n) ||
    (!(al_equal(acr_tls_sansio_core__sansiocorectxHsState(ctx), ""))) ||
    (!(acr_tls_sansio_core__sansiocorectxHsFragPieces(ctx) === null)) ||
    (!(acr_tls_sansio_core__sansiocorectxHsFragLen(ctx) === 0n)) ||
    (sh <= 0n) ||
    (!al_truthy(secretSlotLiveP(sh))))) {
    return 0n;
  } else {
    return acr_tls_sansio_core__cipherToCtag(acr_tls_sansio_core__readySlotCipher(acr_tls_sansio_core__sansiocorectxSuiteId(ctx), secretSlotLen(sh)));
  }
}

/** True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live. */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {boolean} */
function acr_tls_sansio_core__sansioCtxSlotsLiveP(ctx) {
  return al_bool((acr_tls_sansio_core__readySlotStag(ctx) > 0n));
}

/** Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH). */
/** @param {bigint} recType @param {bigint} verLo @param {string} payload @returns {string} */
function acr_tls_sansio_core__sansioBuildRecord(recType, verLo, payload) {
  const plen = al_len(payload);
  const sb = strbufNew(al_wrap((5n + plen))); // !unique
  const sb_2 = strbufPushByteBang(sb, (recType & 255n)); // !unique
  const sb_3 = strbufPushByteBang(sb_2, 3n); // !unique
  const sb_4 = strbufPushByteBang(sb_3, (verLo & 255n)); // !unique
  const sb_5 = acr_tls_sansio_core__pushU16Be(sb_4, plen); // !unique
  const sb_6 = strbufPushStrBang(sb_5, payload); // !unique
  return strbufToStr(sb_6);
}

/** Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12. */
/** @param {bigint} outLen @param {string} label @param {string} context @returns {string} */
function acr_tls_sansio_core__sansioHkdfLabel(outLen, label, context) {
  const full = ("tls13 " + label);
  const sb = strbufNew(al_wrap((4n + al_wrap((al_len(full) + al_len(context)))))); // !unique
  const sb_2 = acr_tls_sansio_core__pushU16Be(sb, outLen); // !unique
  const sb_3 = strbufPushByteBang(sb_2, al_len(full)); // !unique
  const sb_4 = strbufPushStrBang(sb_3, full); // !unique
  const sb_5 = strbufPushByteBang(sb_4, al_len(context)); // !unique
  const sb_6 = strbufPushStrBang(sb_5, context); // !unique
  return strbufToStr(sb_6);
}

/** Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)). */
/** @param {string} iv @param {bigint} seq @returns {string} */
function acr_tls_sansio_core__sansioTlsNonce(iv, seq) {
  const sb = strbufNew(12n); // !unique
  const sb_2 = strbufPushByteBang(sb, al_at(iv, 0n)); // !unique
  const sb_3 = strbufPushByteBang(sb_2, al_at(iv, 1n)); // !unique
  const sb_4 = strbufPushByteBang(sb_3, al_at(iv, 2n)); // !unique
  const sb_5 = strbufPushByteBang(sb_4, al_at(iv, 3n)); // !unique
  const sb_6 = strbufPushByteBang(sb_5, (al_at(iv, 4n) ^ ((seq >> 56n) & 255n))); // !unique
  const sb_7 = strbufPushByteBang(sb_6, (al_at(iv, 5n) ^ ((seq >> 48n) & 255n))); // !unique
  const sb_8 = strbufPushByteBang(sb_7, (al_at(iv, 6n) ^ ((seq >> 40n) & 255n))); // !unique
  const sb_9 = strbufPushByteBang(sb_8, (al_at(iv, 7n) ^ ((seq >> 32n) & 255n))); // !unique
  const sb_10 = strbufPushByteBang(sb_9, (al_at(iv, 8n) ^ ((seq >> 24n) & 255n))); // !unique
  const sb_11 = strbufPushByteBang(sb_10, (al_at(iv, 9n) ^ ((seq >> 16n) & 255n))); // !unique
  const sb_12 = strbufPushByteBang(sb_11, (al_at(iv, 10n) ^ ((seq >> 8n) & 255n))); // !unique
  const sb_13 = strbufPushByteBang(sb_12, (al_at(iv, 11n) ^ (seq & 255n))); // !unique
  return strbufToStr(sb_13);
}

/**
 * Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
 * Branchless constant-time scan over inner[0..i] tracking the rightmost non-zero byte (ict) and its index (pos).
 */
// local
/** @param {string} inner @param {bigint} i @param {bigint} found @param {bigint} ict @param {bigint} pos @returns {[bigint, bigint]} */
function acr_tls_sansio_core__stripInnerCtLoop(inner, i, found, ict, pos) {
  if ((i < 0n)) {
    return cons(ict, pos);
  } else {
    const b = al_at(inner, i);
    const nzM = ((b | al_wrap((0n - b))) >> 60n);
    const take = ((found ^ -1n) & nzM);
    const nfound = (found | take);
    const nict = ((take & b) | ((take ^ -1n) & ict));
    const npos = ((take & i) | ((take ^ -1n) & pos));
    return acr_tls_sansio_core__stripInnerCtLoop(inner, al_wrap((i - 1n)), nfound, nict, npos);
  }
}

/**
 * Strictly constant-time RFC 8446 Section 5.4 trailing-zero strip returning (ict . body-len),
 * or (0 . 0) for empty/all-zero inner plaintext (zero secret-dependent branches; CT-taint audited).
 */
/** @param {string} inner @returns {[bigint, bigint]} */
function acr_tls_sansio_core__sansioStripInnerCt(inner) {
  const n = al_len(inner);
  if ((n <= 0n)) {
    return cons(0n, 0n);
  } else {
    return acr_tls_sansio_core__stripInnerCtLoop(inner, al_wrap((n - 1n)), 0n, 0n, 0n);
  }
}

/** Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero. */
// local
/** @param {string} inner @returns {([bigint, string] | null)} */
function acr_tls_sansio_core__stripInner(inner) {
  const p = acr_tls_sansio_core__sansioStripInnerCt(inner);
  if ((head(p) === 0n)) {
    return null;
  } else {
    return cons(head(p), al_sub(inner, 0n, tail(p)));
  }
}

/** Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure). */
// local
/** @param {string} seed32 @returns {bigint} */
function acr_tls_sansio_core__seedToCtxId(seed32) {
  const d = sha256(("AOS-TLS13-CTXID-V1" + seed32));
  const lo = acr_tls_sansio_core__u32BeAt(d, 0n);
  const hi = (acr_tls_sansio_core__u32BeAt(d, 4n) & 1048575n);
  const v = (al_wrap((hi << 32n)) | lo);
  if ((v <= 0n)) {
    return 1n;
  } else {
    return v;
  }
}

/** Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ... */
// local
/** @param {readonly string[]} ders @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function acr_tls_sansio_core__encodeDerListLoop(ders, sb) {
  if ((ders === null)) {
    return strbufToStr(sb);
  } else {
    return acr_tls_sansio_core__encodeDerListLoop(tail(ders), acr_tls_sansio_core__pushLv32(sb, head(ders)));
  }
}

/** Serialize list of certificate DER blobs into one length-prefixed binary blob. */
// local
/** @param {readonly string[]} ders @returns {string} */
function acr_tls_sansio_core__encodeDerList(ders) {
  return acr_tls_sansio_core__encodeDerListLoop(ders, acr_tls_sansio_core__pushU16Be(strbufNew(64n), al_len(ders)));
}

/** Decode count length-prefixed DER blobs from blob starting at off. */
// local
/** @param {string} blob @param {bigint} off @param {bigint} rem @param {readonly string[]} acc @returns {r.Result<readonly string[], string>} */
function acr_tls_sansio_core__decodeDerListLoop(blob, off, rem, acc) {
  if ((rem <= 0n)) {
    if ((off === al_len(blob))) {
      return r.ok(reverse(acc));
    } else {
      return r.err("ERR_STATE");
    }
  } else {
    const pr = acr_tls_sansio_core__readLv32(blob, off);
    if ((pr === null)) {
      return r.err("ERR_STATE");
    } else {
      return acr_tls_sansio_core__decodeDerListLoop(blob, tail(pr), al_wrap((rem - 1n)), cons(head(pr), acc));
    }
  }
}

/** Decode an encoded DER certificate list blob. */
// local
/** @param {string} blob @returns {r.Result<readonly string[], string>} */
function acr_tls_sansio_core__decodeDerList(blob) {
  if ((al_len(blob) < 2n)) {
    return r.err("ERR_STATE");
  } else {
    return acr_tls_sansio_core__decodeDerListLoop(blob, 2n, tc.u16BeAt(blob, 0n), null);
  }
}

/**
 * Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake;
 * live pending fragments stay structured on SansIoCoreCtx.hs-frag-pieces (embedded frag-buf stays empty).
 */
// local
/** @param {AcrTlsSansioCore__HsState} hs @returns {string} */
function acr_tls_sansio_core__encodeHsState(hs) {
  const cdBlob = acr_tls_sansio_core__encodeDerList(acr_tls_sansio_core__hsstateCertDers(hs));
  const sb = strbufNew(256n); // !unique
  const sb_2 = strbufPushByteBang(sb, acr_tls_sansio_core__hsstateStage(hs)); // !unique
  const sb_3 = strbufPushByteBang(sb_2, (al_truthy(acr_tls_sansio_core__hsstateKexHybrid(hs)) ? 1n : 0n)); // !unique
  const sb_4 = acr_tls_sansio_core__pushU32Be(sb_3, acr_tls_sansio_core__hsstateHsRxSeq(hs)); // !unique
  const sb_5 = acr_tls_sansio_core__pushLv32(sb_4, acr_tls_sansio_core__hsstateWrappedSec(hs)); // !unique
  const sb_6 = acr_tls_sansio_core__pushLv32(sb_5, acr_tls_sansio_core__hsstateTranscript(hs)); // !unique
  const sb_7 = acr_tls_sansio_core__pushU32Be(sb_6, 0n); // !unique
  const sb_8 = acr_tls_sansio_core__pushLv32(sb_7, acr_tls_sansio_core__hsstateAlpn(hs)); // !unique
  const sb_9 = acr_tls_sansio_core__pushLv32(sb_8, cdBlob); // !unique
  const sb_10 = acr_tls_sansio_core__pushLv32(sb_9, acr_tls_sansio_core__hsstateCvPubkey(hs)); // !unique
  const sb_11 = acr_tls_sansio_core__pushLv32(sb_10, acr_tls_sansio_core__hsstateCrCtx(hs)); // !unique
  return strbufToStr(sb_11);
}

/** Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string. */
// local
/** @param {AcrTlsSansioCore__SlotBag} bag @param {AcrTlsSansioCore__HsState} hs @returns {string} */
function acr_tls_sansio_core__encodeHsBlob(bag, hs) {
  return (acr_tls_sansio_core__encodeSlotBag(72n, bag) + acr_tls_sansio_core__encodeHsState(hs));
}

/** Decode opaque binary HsState string; returns nil on any truncation or framing error. */
// local
/** @param {string} s @returns {(AcrTlsSansioCore__HsState | null)} */
function acr_tls_sansio_core__decodeHsState(s) {
  if ((al_len(s) < 6n)) {
    return null;
  } else {
    const stage = al_at(s, 0n);
    const hyb = al_bool((al_at(s, 1n) === 1n));
    const rxSeq = acr_tls_sansio_core__u32BeAt(s, 2n);
    const p1 = acr_tls_sansio_core__readLv32(s, 6n);
    const p2 = ((p1 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p1)));
    const p3 = ((p2 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p2)));
    const p4 = ((p3 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p3)));
    const p5 = ((p4 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p4)));
    const p6 = ((p5 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p5)));
    const p7 = ((p6 === null) ? null : acr_tls_sansio_core__readLv32(s, tail(p6)));
    if (((p1 === null) ||
      (p2 === null) ||
      (p3 === null) ||
      (p4 === null) ||
      (p5 === null) ||
      (p6 === null) ||
      (p7 === null) ||
      (!(tail(p7) === al_len(s))))) {
      return null;
    } else {
      const __xar_m = acr_tls_sansio_core__decodeDerList(head(p5));
      if (false) {
        return null;
      }
      if (false) {
        const fl = al_len(head(p3));
        return acr_tls_sansio_core__makeHsstate(
          stage,
          hyb,
          rxSeq,
          head(p1),
          head(p2),
          ((fl === 0n) ? null : [head(p3)]),
          fl,
          head(p4),
          ders,
          head(p6),
          head(p7)
        );
      }
      return null;
    }
  }
}

/** Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error. */
// local
/** @param {string} s @returns {([AcrTlsSansioCore__SlotBag, AcrTlsSansioCore__HsState] | null)} */
function acr_tls_sansio_core__decodeHsBlob(s) {
  const bag = acr_tls_sansio_core__decodeSlotBag(s, 72n);
  if ((bag === null)) {
    return null;
  } else {
    const hs = acr_tls_sansio_core__decodeHsState(al_sub(s, 34n, al_len(s)));
    if ((hs === null)) {
      return null;
    } else {
      return cons(bag, hs);
    }
  }
}

/** Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body. */
// local
/** @param {bigint} typ @param {string} body @returns {string} */
function acr_tls_sansio_core__hsMsg(typ, body) {
  const sb = strbufNew(al_wrap((4n + al_len(body)))); // !unique
  const sb_2 = strbufPushByteBang(sb, (typ & 255n)); // !unique
  const sb_3 = acr_tls_sansio_core__pushU24Be(sb_2, al_len(body)); // !unique
  const sb_4 = strbufPushStrBang(sb_3, body); // !unique
  return strbufToStr(sb_4);
}

/** Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body). */
// local
/** @param {bigint} typ @param {string} body @returns {string} */
function acr_tls_sansio_core__tlsExt(typ, body) {
  const sb = strbufNew(al_wrap((4n + al_len(body)))); // !unique
  const sb_2 = acr_tls_sansio_core__pushU16Be(sb, typ); // !unique
  const sb_3 = acr_tls_sansio_core__pushU16Be(sb_2, al_len(body)); // !unique
  const sb_4 = strbufPushStrBang(sb_3, body); // !unique
  return strbufToStr(sb_4);
}

/** True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3). */
// local
/** @param {string} sni @returns {boolean} */
function acr_tls_sansio_core__sniIsDnsP(sni) {
  if ((al_len(sni) === 0n)) {
    return null;
  } else {
    const __xar_m = xext.x509ParseIpBytes(sni);
    if (false) {
      return null;
    }
    if (false) {
      return true;
    }
    return null;
  }
}

/** Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal. */
// local
/** @param {string} sni @returns {string} */
function acr_tls_sansio_core__buildSniExt(sni) {
  if ((!al_truthy(acr_tls_sansio_core__sniIsDnsP(sni)))) {
    return "";
  } else {
    const hl = al_len(sni);
    const sb = strbufNew(al_wrap((5n + hl))); // !unique
    const sb_2 = acr_tls_sansio_core__pushU16Be(sb, al_wrap((3n + hl))); // !unique
    const sb_3 = strbufPushByteBang(sb_2, 0n); // !unique
    const sb_4 = acr_tls_sansio_core__pushU16Be(sb_3, hl); // !unique
    const sb_5 = strbufPushStrBang(sb_4, sni); // !unique
    return acr_tls_sansio_core__tlsExt(0n, strbufToStr(sb_5));
  }
}

/** Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty. */
// local
/** @param {string} alpn @returns {string} */
function acr_tls_sansio_core__buildAlpnExt(alpn) {
  const al = al_len(alpn);
  if (((al <= 0n) || (al > 255n))) {
    return "";
  } else {
    const sb = strbufNew(al_wrap((3n + al))); // !unique
    const sb_2 = acr_tls_sansio_core__pushU16Be(sb, al_wrap((1n + al))); // !unique
    const sb_3 = strbufPushByteBang(sb_2, al); // !unique
    const sb_4 = strbufPushStrBang(sb_3, alpn); // !unique
    return acr_tls_sansio_core__tlsExt(16n, strbufToStr(sb_4));
  }
}

/** Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA. */
// local
/** @returns {string} */
function acr_tls_sansio_core__buildSigalgsExt() {
  const sb = strbufNew(22n); // !unique
  const sb_2 = acr_tls_sansio_core__pushU16Be(sb, 20n); // !unique
  const sb_3 = acr_tls_sansio_core__pushU16Be(sb_2, 2055n); // !unique
  const sb_4 = acr_tls_sansio_core__pushU16Be(sb_3, 1027n); // !unique
  const sb_5 = acr_tls_sansio_core__pushU16Be(sb_4, 1283n); // !unique
  const sb_6 = acr_tls_sansio_core__pushU16Be(sb_5, 1539n); // !unique
  const sb_7 = acr_tls_sansio_core__pushU16Be(sb_6, 2052n); // !unique
  const sb_8 = acr_tls_sansio_core__pushU16Be(sb_7, 2053n); // !unique
  const sb_9 = acr_tls_sansio_core__pushU16Be(sb_8, 2054n); // !unique
  const sb_10 = acr_tls_sansio_core__pushU16Be(sb_9, 2308n); // !unique
  const sb_11 = acr_tls_sansio_core__pushU16Be(sb_10, 2309n); // !unique
  const sb_12 = acr_tls_sansio_core__pushU16Be(sb_11, 2310n); // !unique
  return acr_tls_sansio_core__tlsExt(13n, strbufToStr(sb_12));
}

/** Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange). */
// local
/** @param {bigint} grp @param {string} share @returns {string} */
function acr_tls_sansio_core__encodeKeyShareEntry(grp, share) {
  const sb = strbufNew(al_wrap((4n + al_len(share)))); // !unique
  const sb_2 = acr_tls_sansio_core__pushU16Be(sb, grp); // !unique
  const sb_3 = acr_tls_sansio_core__pushU16Be(sb_2, al_len(share)); // !unique
  const sb_4 = strbufPushStrBang(sb_3, share); // !unique
  return strbufToStr(sb_4);
}

/**
 * Build RFC 8446 ClientHello (CH1 when sel-grp == 0; HRR CH2 with sel-grp key share & optional cookie).
 * kex-policy: 0 = hybrid-preferred (X25519MLKEM768 + X25519), 1 = hybrid-only, 2 = classic X25519-only.
 */
// local
/** @param {string} chRand @param {string} hybShare @param {string} xShare @param {bigint} kexPolicy @param {string} sni @param {string} alpn @param {bigint} selGrp @param {string} cookie @returns {string} */
function acr_tls_sansio_core__buildClientHelloOpts(chRand, hybShare, xShare, kexPolicy, sni, alpn, selGrp, cookie) {
  const groupsBody = ((kexPolicy === 1n) ? (tc.bytesU16Be(2n) + tc.bytesU16Be(acr_tls_sansio_core__grpX25519Mlkem768())) : ((kexPolicy === 2n) ? (tc.bytesU16Be(2n) + tc.bytesU16Be(acr_tls_sansio_core__grpX25519())) : (tc.bytesU16Be(4n) + (tc.bytesU16Be(acr_tls_sansio_core__grpX25519Mlkem768()) + tc.bytesU16Be(acr_tls_sansio_core__grpX25519())))));
  const ksEntries = (((selGrp === acr_tls_sansio_core__grpX25519()) || (kexPolicy === 2n)) ? acr_tls_sansio_core__encodeKeyShareEntry(acr_tls_sansio_core__grpX25519(), xShare) : (((selGrp === acr_tls_sansio_core__grpX25519Mlkem768()) || (kexPolicy === 1n)) ? acr_tls_sansio_core__encodeKeyShareEntry(acr_tls_sansio_core__grpX25519Mlkem768(), hybShare) : (acr_tls_sansio_core__encodeKeyShareEntry(acr_tls_sansio_core__grpX25519Mlkem768(), hybShare) + acr_tls_sansio_core__encodeKeyShareEntry(acr_tls_sansio_core__grpX25519(), xShare))));
  const ksBody = (tc.bytesU16Be(al_len(ksEntries)) + ksEntries);
  const ckExt = (
    (al_len(cookie) === 0n)
      ? ""
      : acr_tls_sansio_core__tlsExt(44n, (tc.bytesU16Be(al_len(cookie)) + cookie))
  );
  const svBody = (bytesByte(2n) + (bytesByte(3n) + bytesByte(4n)));
  const exts = (acr_tls_sansio_core__buildSniExt(sni) + (acr_tls_sansio_core__tlsExt(43n, svBody) + (acr_tls_sansio_core__tlsExt(10n, groupsBody) + (acr_tls_sansio_core__tlsExt(51n, ksBody) + (ckExt + (acr_tls_sansio_core__buildSigalgsExt() + acr_tls_sansio_core__buildAlpnExt(alpn)))))));
  const sb = strbufNew(al_wrap((64n + al_len(exts)))); // !unique
  const sb_2 = strbufPushByteBang(sb, 3n); // !unique
  const sb_3 = strbufPushByteBang(sb_2, 3n); // !unique
  const sb_4 = strbufPushStrBang(sb_3, chRand); // !unique
  const sb_5 = strbufPushByteBang(sb_4, 0n); // !unique
  const sb_6 = acr_tls_sansio_core__pushU16Be(sb_5, 6n); // !unique
  const sb_7 = acr_tls_sansio_core__pushU16Be(sb_6, acr_tls_sansio_core__sansioCsAes128Gcm()); // !unique
  const sb_8 = acr_tls_sansio_core__pushU16Be(sb_7, acr_tls_sansio_core__sansioCsAes256Gcm()); // !unique
  const sb_9 = acr_tls_sansio_core__pushU16Be(sb_8, acr_tls_sansio_core__sansioCsChacha20()); // !unique
  const sb_10 = strbufPushByteBang(sb_9, 1n); // !unique
  const sb_11 = strbufPushByteBang(sb_10, 0n); // !unique
  const sb_12 = acr_tls_sansio_core__pushU16Be(sb_11, al_len(exts)); // !unique
  const sb_13 = strbufPushStrBang(sb_12, exts); // !unique
  return acr_tls_sansio_core__hsMsg(1n, strbufToStr(sb_13));
}

/** Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed). */
// local
/** @param {string} chRand @param {string} hybShare @param {string} xShare @param {bigint} kexPolicy @param {string} sni @param {string} alpn @returns {string} */
function acr_tls_sansio_core__buildClientHello(chRand, hybShare, xShare, kexPolicy, sni, alpn) {
  return acr_tls_sansio_core__buildClientHelloOpts(chRand, hybShare, xShare, kexPolicy, sni, alpn, 0n, "");
}

/** Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation). */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {ReadonlyMap<bigint, string>} acc @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_tls_sansio_core__parseExtsLoop(s, pos, end, acc) {
  if ((pos === end)) {
    return acc;
  } else if ((al_wrap((pos + 4n)) > end)) {
    return null;
  } else {
    const et = tc.u16BeAt(s, pos);
    const el = tc.u16BeAt(s, al_wrap((pos + 2n)));
    const vs = al_wrap((pos + 4n));
    const ve = al_wrap((vs + el));
    if (((ve > end) || acc.has(et))) {
      return null;
    } else {
      return acr_tls_sansio_core__parseExtsLoop(s, ve, end, mapPut(acc, et, al_sub(s, vs, ve)));
    }
  }
}

/** Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s). */
// local
/** @param {string} s @param {bigint} off @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_tls_sansio_core__parseExtsExact(s, off) {
  const n = al_len(s);
  if ((al_wrap((off + 2n)) > n)) {
    return null;
  } else {
    const el = tc.u16BeAt(s, off);
    const st = al_wrap((off + 2n));
    const en = al_wrap((st + el));
    if ((!(en === n))) {
      return null;
    } else {
      return acr_tls_sansio_core__parseExtsLoop(s, st, en, new Map());
    }
  }
}

/** RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel = SHA-256("HelloRetryRequest"). */
// local
/** @returns {string} */
function acr_tls_sansio_core__hrrMagicRandom() {
  return tc.tlsHash(32n, "HelloRetryRequest");
}

/** True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel. */
// local
/** @param {string} rnd @returns {boolean} */
function acr_tls_sansio_core__serverRandomBadP(rnd) {
  return (
    al_bool((!(al_len(rnd) === 32n))) ||
    (
      al_equal(rnd, acr_tls_sansio_core__hrrMagicRandom()) ||
      (
        al_equal(al_sub(rnd, 24n, 31n), "DOWNGRD") &&
        (al_bool((al_at(rnd, 31n) === 0n)) || al_bool((al_at(rnd, 31n) === 1n)))
      )
    )
  );
}

/** Parsed HelloRetryRequest fields (cipher, optional selected-group or 0, optional cookie or ""). */
class AcrTlsSansioCore__ParsedHrr {
  constructor(cipher, group, cookie) {
    this.cipher = cipher;
    this.group = group;
    this.cookie = cookie;
    Object.freeze(this);
  }
}

/** Parse and validate an RFC 8446 Section 4.1.4 HelloRetryRequest against kex-policy, or nil. */
// local
/** @param {string} msg @param {bigint} kexPolicy @returns {(AcrTlsSansioCore__ParsedHrr | null)} */
function acr_tls_sansio_core__parseHrr(msg, kexPolicy) {
  const n = al_len(msg);
  if (((n < 42n) ||
    (!(al_at(msg, 0n) === 2n)) ||
    (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)) ||
    (!(al_at(msg, 4n) === 3n)) ||
    (!(al_at(msg, 5n) === 3n)))) {
    return null;
  } else {
    const rnd = al_sub(msg, 6n, 38n);
    const sidLen = al_at(msg, 38n);
    const csOff = al_wrap((39n + sidLen));
    if (((!(al_equal(rnd, acr_tls_sansio_core__hrrMagicRandom()))) ||
      (!(sidLen === 0n)) ||
      (al_wrap((csOff + 3n)) > n))) {
      return null;
    } else {
      const cipher = tc.u16BeAt(msg, csOff);
      const comp = al_at(msg, al_wrap((csOff + 2n)));
      const exts = acr_tls_sansio_core__parseExtsExact(msg, al_wrap((csOff + 3n)));
      if (((!(comp === 0n)) ||
        (acr_tls_sansio_core__cipherToCtag(cipher) === 0n) ||
        (exts === null) ||
        (!exts.has(43n)))) {
        return null;
      } else {
        const sv = (exts.get(43n) ?? null);
        const hasKs = al_bool(exts.has(51n));
        const hasCk = al_bool(exts.has(44n));
        const expN = al_wrap((1n + al_wrap(((al_truthy(hasKs) ? 1n : 0n) + (al_truthy(hasCk) ? 1n : 0n)))));
        const svOk = (
          al_bool((al_len(sv) === 2n)) &&
          (al_bool((al_at(sv, 0n) === 3n)) && al_bool((al_at(sv, 1n) === 4n)))
        );
        const grp = (
          al_truthy(hasKs)
            ? (() => {
              const ks = (exts.get(51n) ?? null);
              if ((al_len(ks) === 2n)) {
                return tc.u16BeAt(ks, 0n);
              } else {
                return -1n;
              }
            })()
            : 0n
        );
        const grpOk = (
          al_bool((grp === 0n)) ||
          (
            (al_bool((!(kexPolicy === 2n))) && al_bool((grp === acr_tls_sansio_core__grpX25519Mlkem768()))) ||
            (al_bool((!(kexPolicy === 1n))) && al_bool((grp === acr_tls_sansio_core__grpX25519())))
          )
        );
        const ck = (
          al_truthy(hasCk)
            ? (() => {
              const cb = (exts.get(44n) ?? null);
              if (((al_len(cb) >= 3n) && (al_wrap((2n + tc.u16BeAt(cb, 0n))) === al_len(cb)))) {
                return al_sub(cb, 2n, al_len(cb));
              } else {
                return null;
              }
            })()
            : ""
        );
        if (((!al_truthy(svOk)) ||
          (!al_truthy(grpOk)) ||
          (ck === null) ||
          (!(al_len(exts) === expN)) ||
          ((!al_truthy(hasKs)) && (!al_truthy(hasCk))))) {
          return null;
        } else {
          return acr_tls_sansio_core__makeParsedhrr(cipher, grp, ck);
        }
      }
    }
  }
}

/** Parse RFC 8446 Section 4.3.2 CertificateRequest (msg_type = 13), returning (ctx . offers-ed25519) or nil. */
// local
/** @param {string} msg @returns {([string, boolean] | null)} */
function acr_tls_sansio_core__parseCertReq(msg) {
  const n = al_len(msg);
  if (((n < 7n) || (!(al_at(msg, 0n) === 13n)) || (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)))) {
    return null;
  } else {
    const clen = al_at(msg, 4n);
    const eoff = al_wrap((5n + clen));
    if ((al_wrap((eoff + 2n)) > n)) {
      return null;
    } else {
      const exts = acr_tls_sansio_core__parseExtsExact(msg, eoff);
      if (((exts === null) || (!exts.has(13n)))) {
        return null;
      } else {
        const sa = (exts.get(13n) ?? null);
        const sal = al_len(sa);
        if (((sal < 4n) || (!(al_wrap((2n + tc.u16BeAt(sa, 0n))) === sal)) || (!((sal & 1n) === 0n)))) {
          return null;
        } else {
          return cons(al_sub(msg, 5n, eoff), acr_tls_sansio_core__u16ListHasP(sa, 2n, sal, 2055n));
        }
      }
    }
  }
}

/** True iff big-endian u16 array s[i..end) contains target. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} target @returns {boolean} */
function acr_tls_sansio_core__u16ListHasP(s, i, end, target) {
  if ((i >= end)) {
    return null;
  } else if ((tc.u16BeAt(s, i) === target)) {
    return true;
  } else {
    return acr_tls_sansio_core__u16ListHasP(s, al_wrap((i + 2n)), end, target);
  }
}

/** Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes). */
class AcrTlsSansioCore__ParsedSH {
  constructor(cipher, group, share) {
    this.cipher = cipher;
    this.group = group;
    this.share = share;
    Object.freeze(this);
  }
}

/** Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy. */
// local
/** @param {string} msg @param {bigint} kexPolicy @returns {(AcrTlsSansioCore__ParsedSH | null)} */
function acr_tls_sansio_core__parseServerHello(msg, kexPolicy) {
  const n = al_len(msg);
  if (((n < 42n) ||
    (!(al_at(msg, 0n) === 2n)) ||
    (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)) ||
    (!(al_at(msg, 4n) === 3n)) ||
    (!(al_at(msg, 5n) === 3n)))) {
    return null;
  } else {
    const rnd = al_sub(msg, 6n, 38n);
    const sidLen = al_at(msg, 38n);
    const csOff = al_wrap((39n + sidLen));
    if ((al_truthy(acr_tls_sansio_core__serverRandomBadP(rnd)) ||
      (!(sidLen === 0n)) ||
      (al_wrap((csOff + 3n)) > n))) {
      return null;
    } else {
      const cipher = tc.u16BeAt(msg, csOff);
      const comp = al_at(msg, al_wrap((csOff + 2n)));
      const exts = acr_tls_sansio_core__parseExtsExact(msg, al_wrap((csOff + 3n)));
      if (((!(comp === 0n)) ||
        (acr_tls_sansio_core__cipherToCtag(cipher) === 0n) ||
        (exts === null) ||
        (!(al_len(exts) === 2n)) ||
        (!exts.has(43n)) ||
        (!exts.has(51n)))) {
        return null;
      } else {
        const sv = (exts.get(43n) ?? null);
        const ks = (exts.get(51n) ?? null);
        if (((!(al_len(sv) === 2n)) ||
          (!(al_at(sv, 0n) === 3n)) ||
          (!(al_at(sv, 1n) === 4n)) ||
          (al_len(ks) < 4n))) {
          return null;
        } else {
          const grp = tc.u16BeAt(ks, 0n);
          const klen = tc.u16BeAt(ks, 2n);
          const share = ((al_wrap((4n + klen)) === al_len(ks)) ? al_sub(ks, 4n, al_len(ks)) : "");
          if (((!(kexPolicy === 2n)) &&
            (grp === acr_tls_sansio_core__grpX25519Mlkem768()) &&
            (klen === 1120n) &&
            (al_len(share) === 1120n))) {
            return acr_tls_sansio_core__makeParsedsh(cipher, grp, share);
          } else if (((!(kexPolicy === 1n)) &&
            (grp === acr_tls_sansio_core__grpX25519()) &&
            (klen === 32n) &&
            (al_len(share) === 32n))) {
            return acr_tls_sansio_core__makeParsedsh(cipher, grp, share);
          } else {
            return null;
          }
        }
      }
    }
  }
}

/** Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation. */
// local
/** @param {string} msg @param {string} offeredAlpn @returns {(string | null)} */
function acr_tls_sansio_core__parseEncryptedExts(msg, offeredAlpn) {
  const n = al_len(msg);
  if (((n < 6n) || (!(al_at(msg, 0n) === 8n)) || (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)))) {
    return null;
  } else {
    const exts = acr_tls_sansio_core__parseExtsExact(msg, 4n);
    if ((exts === null)) {
      return null;
    } else {
      const hasSni = al_bool(exts.has(0n));
      const hasGrp = al_bool(exts.has(10n));
      const hasAlpn = al_bool(exts.has(16n));
      const expectedN = al_wrap(((al_truthy(hasSni) ? 1n : 0n) + al_wrap(((al_truthy(hasGrp) ? 1n : 0n) + (al_truthy(hasAlpn) ? 1n : 0n)))));
      const sniOk = (al_bool((!al_truthy(hasSni))) || al_equal((exts.get(0n) ?? null), ""));
      const grpOk = (
        (!al_truthy(hasGrp))
          ? true
          : (() => {
            const g = (exts.get(10n) ?? null);
            const gl = al_len(g);
            return (
              al_bool((gl >= 4n)) &&
              (al_bool(((gl & 1n) === 0n)) && al_bool((tc.u16BeAt(g, 0n) === al_wrap((gl - 2n)))))
            );
          })()
      );
      if (((!(al_len(exts) === expectedN)) || (!al_truthy(sniOk)) || (!al_truthy(grpOk)))) {
        return null;
      } else if ((!al_truthy(hasAlpn))) {
        return "";
      } else {
        const ab = (exts.get(16n) ?? null);
        const an = al_len(ab);
        if (((an < 4n) || (!(tc.u16BeAt(ab, 0n) === al_wrap((an - 2n)))))) {
          return null;
        } else {
          const nl = al_at(ab, 2n);
          if (((nl <= 0n) || (!(al_wrap((3n + nl)) === an)))) {
            return null;
          } else {
            const sel = al_sub(ab, 3n, an);
            if (((al_len(offeredAlpn) > 0n) && al_equal(sel, offeredAlpn))) {
              return sel;
            } else {
              return null;
            }
          }
        }
      }
    }
  }
}

/** Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts. */
// local
/** @param {string} s @param {bigint} pos @param {bigint} end @param {bigint} cnt @param {bigint} tot @param {readonly string[]} acc @returns {(readonly string[] | null)} */
function acr_tls_sansio_core__parseCertEntries(s, pos, end, cnt, tot, acc) {
  if ((pos === end)) {
    if ((acc === null)) {
      return null;
    } else {
      return reverse(acc);
    }
  } else if (((cnt >= acr_tls_sansio_core__maxClassicalCerts()) || (al_wrap((pos + 3n)) > end))) {
    return null;
  } else {
    const clen = tc.u24BeAt(s, pos);
    const cs = al_wrap((pos + 3n));
    const ce = al_wrap((cs + clen));
    if (((clen <= 0n) ||
      (al_wrap((ce + 2n)) > end) ||
      (al_wrap((tot + clen)) > acr_tls_sansio_core__maxCertChainBytes()))) {
      return null;
    } else {
      const extLen = tc.u16BeAt(s, ce);
      if ((!(extLen === 0n))) {
        return null;
      } else {
        return acr_tls_sansio_core__parseCertEntries(s, al_wrap((ce + 2n)), end, al_wrap((cnt + 1n)), al_wrap((tot + clen)), cons(al_sub(s, cs, ce), acc));
      }
    }
  }
}

/** Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil. */
// local
/** @param {string} msg @returns {(readonly string[] | null)} */
function acr_tls_sansio_core__parseCertMsg(msg) {
  const n = al_len(msg);
  if (((n < 8n) ||
    (!(al_at(msg, 0n) === 11n)) ||
    (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)) ||
    (!(al_at(msg, 4n) === 0n)))) {
    return null;
  } else {
    const listLen = tc.u24BeAt(msg, 5n);
    if (((listLen <= 0n) || (!(al_wrap((8n + listLen)) === n)))) {
      return null;
    } else {
      return acr_tls_sansio_core__parseCertEntries(msg, 8n, n, 0n, 0n, null);
    }
  }
}

/** Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil. */
// local
/** @param {string} msg @returns {([bigint, string] | null)} */
function acr_tls_sansio_core__parseCertVerifyMsg(msg) {
  const n = al_len(msg);
  if (((n < 8n) || (!(al_at(msg, 0n) === 15n)) || (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)))) {
    return null;
  } else {
    const scheme = tc.u16BeAt(msg, 4n);
    const slen = tc.u16BeAt(msg, 6n);
    if (((slen <= 0n) || (!(al_wrap((8n + slen)) === n)))) {
      return null;
    } else {
      return cons(scheme, al_sub(msg, 8n, n));
    }
  }
}

/** Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8). */
// local
/** @param {bigint} n @param {bigint} bits @returns {(string | null)} */
function acr_tls_sansio_core__rsaModulusBytes(n, bits) {
  const w = (al_wrap((bits + 7n)) >> 3n);
  if ((w <= 0n)) {
    return null;
  } else {
    const __xar_m = xc.uintToBytesBe(n, w);
    if (false) {
      return b;
    }
    if (false) {
      return null;
    }
    return null;
  }
}

/** Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey. */
// local
/** @param {xext.X509publickey} pub @returns {([string, string, bigint] | null)} */
function acr_tls_sansio_core__spkiPinTuple(pub) {
  const __xar_m = pub;
  if (false) {
    if ((al_len(k) === 32n)) {
      return ["ed25519", k, 0n];
    } else {
      return null;
    }
  }
  if (false) {
    if ((al_eq(curve, sym("p256")) && (al_len(pt) === 65n))) {
      return ["p256", pt, 0n];
    } else {
      return null;
    }
  }
  if (false) {
    if (((e < 3n) || (e > 4294967295n))) {
      return null;
    } else {
      const ei = f64ToInt(f64(e));
      const nb = acr_tls_sansio_core__rsaModulusBytes(n, bits);
      if (((nb === null) || ((ei & 1n) === 0n))) {
        return null;
      } else {
        return ["rsa", nb, ei];
      }
    }
  }
  if (false) {
    if (((e < 3n) || (e > 4294967295n))) {
      return null;
    } else {
      const ei = f64ToInt(f64(e));
      const nb = acr_tls_sansio_core__rsaModulusBytes(n, bits);
      if (((nb === null) || ((ei & 1n) === 0n))) {
        return null;
      } else {
        return ["rsa", nb, ei];
      }
    }
  }
  if (false) {
    const ks = ((lvl === 44n) ? "mldsa44" : ((lvl === 65n) ? "mldsa65" : ((lvl === 87n) ? "mldsa87" : "")));
    if (((al_len(ks) > 0n) && (al_len(k) === xpqc.mldsaPkLen(lvl)))) {
      return [ks, k, 0n];
    } else {
      return null;
    }
  }
  if (false) {
    return null;
  }
  return null;
}

/**
 * Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
 * SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
 */
/** @param {xext.X509publickey} pub @returns {r.Result<string, string>} */
function acr_tls_sansio_core__sansioX509PubkeyPin(pub) {
  const tup = acr_tls_sansio_core__spkiPinTuple(pub);
  if ((tup === null)) {
    return r.err("ERR_ARG");
  } else {
    const ks = al_at(tup, 0n);
    const kb = al_at(tup, 1n);
    const exp = al_at(tup, 2n);
    const sb = strbufNew(al_wrap((23n + al_wrap((al_len(ks) + al_len(kb)))))); // !unique
    const sb_2 = strbufPushStrBang(sb, "AOSN1-PK-V1"); // !unique
    const sb_3 = acr_tls_sansio_core__pushU16Le(sb_2, al_len(ks)); // !unique
    const sb_4 = strbufPushStrBang(sb_3, ks); // !unique
    const sb_5 = acr_tls_sansio_core__pushU16Le(sb_4, al_len(kb)); // !unique
    const sb_6 = strbufPushStrBang(sb_5, kb); // !unique
    const sb_7 = acr_tls_sansio_core__pushU64Le(sb_6, exp); // !unique
    return r.ok(sha256(strbufToStr(sb_7)));
  }
}

/** Return non-empty canonical leaf public key bytes for K15 consistency checks. */
// local
/** @param {xext.X509publickey} pub @returns {string} */
function acr_tls_sansio_core__spkiCanonicalBytes(pub) {
  const __xar_m = pub;
  if (false) {
    return k;
  }
  if (false) {
    return pt;
  }
  if (false) {
    const nb = acr_tls_sansio_core__rsaModulusBytes(n, bits);
    if ((nb === null)) {
      return "";
    } else {
      return nb;
    }
  }
  if (false) {
    const nb = acr_tls_sansio_core__rsaModulusBytes(n, bits);
    if ((nb === null)) {
      return "";
    } else {
      return nb;
    }
  }
  if (false) {
    return k;
  }
  if (false) {
    return "";
  }
  return null;
}

/** Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality. */
// local
/** @param {string} pin @param {readonly string[]} pins @returns {boolean} */
function acr_tls_sansio_core__pinMatchesAnyP(pin, pins) {
  if ((pins === null)) {
    return null;
  } else if (((al_len(pin) === 32n) &&
    (al_len(head(pins)) === 32n) &&
    al_truthy(tc.bytesCtEq(pin, head(pins))))) {
    return true;
  } else {
    return acr_tls_sansio_core__pinMatchesAnyP(pin, tail(pins));
  }
}

/** Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding. */
// local
/** @param {bigint} scheme @param {string} sig @param {xext.X509publickey} pub @param {string} thCert @returns {boolean} */
function acr_tls_sansio_core__verifyServerCv(scheme, sig, pub, thCert) {
  const cvMsg = ("                                                                " + ("TLS 1.3, server CertificateVerify" + (bytesByte(0n) + thCert)));
  const salg = ((scheme === 2055n) ? xext.makeSigalg("", sym("ed25519"), null) : ((scheme === 1027n) ? xext.makeSigalg("", sym("ecdsa-sha256"), null) : ((scheme === 1283n) ? xext.makeSigalg("", sym("ecdsa-sha384"), null) : ((scheme === 1539n) ? xext.makeSigalg("", sym("ecdsa-sha512"), null) : ((scheme === 2052n) ? xext.makeSigalg("", sym("rsa-pss"), xext.makePssparams(sym("sha256"), sym("sha256"), 32n)) : ((scheme === 2053n) ? xext.makeSigalg("", sym("rsa-pss"), xext.makePssparams(sym("sha384"), sym("sha384"), 48n)) : ((scheme === 2054n) ? xext.makeSigalg("", sym("rsa-pss"), xext.makePssparams(sym("sha512"), sym("sha512"), 64n)) : ((scheme === 2308n) ? xext.makeSigalg("", sym("mldsa44"), null) : ((scheme === 2309n) ? xext.makeSigalg("", sym("mldsa65"), null) : ((scheme === 2310n) ? xext.makeSigalg("", sym("mldsa87"), null) : null))))))))));
  const curveOk = (() => {
    const __xar_m = pub;
    if (false) {
      if ((scheme === 1027n)) {
        return al_eq(curve, sym("p256"));
      } else if ((scheme === 1283n)) {
        return al_eq(curve, sym("p384"));
      } else if ((scheme === 1539n)) {
        return al_eq(curve, sym("p521"));
      } else {
        return null;
      }
    }
    return true;
  })();
  if (((salg === null) || (!al_truthy(curveOk)))) {
    return null;
  } else {
    const __xar_m = xver.x509VerifySignature(cvMsg, salg, sig, pub, 2048n, null);
    if (false) {
      return ok;
    }
    if (false) {
      return null;
    }
    return null;
  }
}

/** Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999. */
// local
/** @param {readonly string[]} ders @param {readonly xext.X509cert[]} acc @ensures al_truthy([xext.x509cert]) @returns {P} */
function acr_tls_sansio_core__parseDerCertsLoop(ders, acc) {
  if ((ders === null)) {
    return reverse(acc);
  } else {
    const __xar_m = x509.x509ParseDer(head(ders));
    if (false) {
      return null;
    }
    if (false) {
      const nb = xext.x509certNotBeforeUnix(cert);
      const na = xext.x509certNotAfterUnix(cert);
      if (((nb < 0n) || (na < 0n) || (nb > na) || (nb > 253402300799n) || (na > 253402300799n))) {
        return null;
      } else {
        return acr_tls_sansio_core__parseDerCertsLoop(tail(ders), cons(cert, acc));
      }
    }
    return null;
  }
}

/** True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap). */
// local
/** @param {readonly xext.X509cert[]} cs @returns {boolean} */
function acr_tls_sansio_core__anyMldsaCertP(cs) {
  if ((cs === null)) {
    return null;
  } else {
    const isPq = (() => {
      const __xar_m = xext.x509certSpki(head(cs));
      if (false) {
        return true;
      }
      return null;
    })();
    if (al_truthy(isPq)) {
      return true;
    } else {
      return acr_tls_sansio_core__anyMldsaCertP(tail(cs));
    }
  }
}

/** Sum raw DER byte lengths across a list of DER strings. */
// local
/** @param {readonly string[]} ders @param {bigint} acc @returns {bigint} */
function acr_tls_sansio_core__sumDerBytes(ders, acc) {
  if ((ders === null)) {
    return acc;
  } else {
    return acr_tls_sansio_core__sumDerBytes(tail(ders), al_wrap((acc + al_len(head(ders)))));
  }
}

/** Project (not-before-ms . not-after-ms) bounds for every certificate in a list. */
// local
/** @param {readonly xext.X509cert[]} cs @param {readonly [bigint, bigint][]} acc @returns {readonly [bigint, bigint][]} */
function acr_tls_sansio_core__certsToBoundsMs(cs, acc) {
  if ((cs === null)) {
    return reverse(acc);
  } else {
    const c0 = head(cs);
    const nb = al_wrap((xext.x509certNotBeforeUnix(c0) * 1000n));
    const na = al_wrap((xext.x509certNotAfterUnix(c0) * 1000n));
    return acr_tls_sansio_core__certsToBoundsMs(tail(cs), cons(cons(nb, na), acc));
  }
}

/** Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds. */
// local
/** @param {readonly [bigint, bigint][]} bounds @param {bigint} loMs @param {bigint} hiMs @returns {boolean} */
function acr_tls_sansio_core__boundsCoverIntervalP(bounds, loMs, hiMs) {
  if ((bounds === null)) {
    return true;
  } else if (((loMs < head(head(bounds))) || (hiMs > tail(head(bounds))))) {
    return null;
  } else {
    return acr_tls_sansio_core__boundsCoverIntervalP(tail(bounds), loMs, hiMs);
  }
}

/** Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification. */
// local
/** @param {AcrTlsSansioCore__SansIoCfg} cfg @param {AcrTlsSansioCore__HsState} hs @param {bigint} cipher @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @returns {r.Result<AcrTlsSansioCore__SansIoPeerInfo, string>} */
function acr_tls_sansio_core__evaluatePeerInfo(cfg, hs, cipher, tq, loMs, hiMs) {
  const ders = acr_tls_sansio_core__hsstateCertDers(hs);
  const certs = acr_tls_sansio_core__parseDerCertsLoop(ders, null);
  if (((certs === null) ||
    (al_truthy(acr_tls_sansio_core__anyMldsaCertP(certs)) &&
      (al_len(certs) > acr_tls_sansio_core__maxPqcCerts())))) {
    return r.err("ERR_NET_PROTO");
  } else {
    const leaf = head(certs);
    const inters = tail(certs);
    const pub = xext.x509certSpki(leaf);
    const leafPk = acr_tls_sansio_core__spkiCanonicalBytes(pub);
    const cvPk = acr_tls_sansio_core__hsstateCvPubkey(hs);
    const san = xext.x509extensionsSan(xext.x509certExtensions(leaf));
    const sni = acr_tls_sansio_core__sansiocfgSni(cfg);
    const sanOk = (
      (al_len(sni) > 0n)
        ? (() => {
          const __xar_m = xext.x509VerifyHost(leaf, sni, true);
          if (false) {
            return b;
          }
          if (false) {
            return null;
          }
          return null;
        })()
        : null
    );
    const pinOk = (() => {
      const __xar_m = acr_tls_sansio_core__sansioX509PubkeyPin(pub);
      if (false) {
        return acr_tls_sansio_core__pinMatchesAnyP(lpin, acr_tls_sansio_core__sansiocfgPins(cfg));
      }
      if (false) {
        return null;
      }
      return null;
    })();
    const mode = acr_tls_sansio_core__sansiocfgTlsMode(cfg);
    const totBytes = acr_tls_sansio_core__sumDerBytes(ders, 0n);
    const aeadLim = acr_tls_sansio_core__cipherToAeadLimit(cipher);
    if (((al_len(leafPk) === 0n) || (!(al_equal(leafPk, cvPk))))) {
      return r.err("ERR_NET_PROTO");
    } else if ((mode === 3n)) {
      if ((!al_truthy(pinOk))) {
        return r.err("ERR_NET_PROTO");
      } else {
        const cbounds = acr_tls_sansio_core__certsToBoundsMs(certs, null);
        return r.ok(
          acr_tls_sansio_core__makeSansiopeerinfo(
            leafPk,
            cvPk,
            xext.subjectaltnameDnsNames(san),
            xext.subjectaltnameIpStrings(san),
            sanOk,
            null,
            true,
            acr_tls_sansio_core__hsstateKexHybrid(hs),
            acr_tls_sansio_core__hsstateAlpn(hs),
            al_wrap((xext.x509certNotBeforeUnix(leaf) * 1000n)),
            al_wrap((xext.x509certNotAfterUnix(leaf) * 1000n)),
            al_len(certs),
            totBytes,
            cbounds,
            aeadLim
          )
        );
      }
    } else if (((mode === 1n) || (mode === 2n))) {
      if (((!(tq === 3n)) || (loMs < 0n) || (loMs > hiMs))) {
        return r.err("ERR_STATE");
      } else {
        const roots = acr_tls_sansio_core__parseDerCertsLoop(acr_tls_sansio_core__sansiocfgCaDers(cfg), null);
        if ((roots === null)) {
          return r.err("ERR_ARG");
        } else {
          const loS = al_wrap(al_div(loMs, 1000n));
          const hOpt = ((al_len(sni) > 0n) ? sni : null);
          const optsLo = xver.verifyoptsWithMinRsaBits(
            xver.verifyoptsWithStrictSan(
              xver.verifyoptsWithEku(
                xver.verifyoptsWithHostname(xver.x509VerifyOpts(loS), hOpt),
                xext.oidEkuServerAuth()
              ),
              true
            ),
            2048n
          );
          const rLo = xver.x509VerifyChain(leaf, inters, roots, optsLo);
          const __xar_m = rLo;
          if (false) {
            return r.err("ERR_NET_PROTO");
          }
          if (false) {
            const vchain = xver.verifyresultChain(vrLo);
            const vbounds = acr_tls_sansio_core__certsToBoundsMs(vchain, null);
            if ((!(al_truthy(acr_tls_sansio_core__boundsCoverIntervalP(vbounds, loMs, hiMs))))) {
              return r.err("ERR_STATE");
            } else if (((mode === 2n) && (!al_truthy(pinOk)))) {
              return r.err("ERR_NET_PROTO");
            } else if ((!al_truthy(sanOk))) {
              return r.err("ERR_NET_PROTO");
            } else {
              return r.ok(
                acr_tls_sansio_core__makeSansiopeerinfo(
                  leafPk,
                  cvPk,
                  xext.subjectaltnameDnsNames(san),
                  xext.subjectaltnameIpStrings(san),
                  true,
                  true,
                  pinOk,
                  acr_tls_sansio_core__hsstateKexHybrid(hs),
                  acr_tls_sansio_core__hsstateAlpn(hs),
                  al_wrap((xext.x509certNotBeforeUnix(leaf) * 1000n)),
                  al_wrap((xext.x509certNotAfterUnix(leaf) * 1000n)),
                  al_len(vchain),
                  totBytes,
                  vbounds,
                  aeadLim
                )
              );
            }
          }
          return null;
        }
      }
    } else {
      return r.err("ERR_ARG");
    }
  }
}

/** Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot. */
// local
/** @returns {string} */
function acr_tls_sansio_core__ephWrapNonce() {
  return "AOS-EPH-N12!";
}

/** Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot. */
// local
/** @returns {string} */
function acr_tls_sansio_core__ephWrapAad() {
  return "AOS-TLS13-EPH-SEED-V1";
}

/** Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot. */
// local
/** @returns {string} */
function acr_tls_sansio_core__cfWrapNonce() {
  return "AOS-CFW-N12!";
}

/** Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot. */
// local
/** @returns {string} */
function acr_tls_sansio_core__cfWrapAad() {
  return "AOS-TLS13-CF-WRAP-V1";
}

/** Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32. */
// local
/** @param {string} seed32 @returns {[string, string, string]} */
function acr_tls_sansio_core__deriveEphMaterials(seed32) {
  return [
    tc.hkdfExpandLabelH(32n, seed32, "alien x25519 sk", "", 32n),
    tc.hkdfExpandLabelH(32n, seed32, "alien mlkem seed", "", 64n),
    tc.hkdfExpandLabelH(32n, seed32, "alien ch random", "", 32n)
  ];
}

/**
 * Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
 * Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
 */
/** @param {AcrTlsSansioCore__SansIoCfg} cfg @param {string} seed32 @param {bigint} outCap @returns {r.Result<[AcrTlsSansioCore__SansIoCoreCtx, string], string>} */
function acr_tls_sansio_core__sansioInitCh(cfg, seed32, outCap) {
  if ((!(al_len(seed32) === 32n))) {
    return r.err("ERR_ENTROPY");
  } else {
    const mats = acr_tls_sansio_core__deriveEphMaterials(seed32);
    const xSk = al_at(mats, 0n);
    const mlSeed = al_at(mats, 1n);
    const chRand = al_at(mats, 2n);
    const kexPol = acr_tls_sansio_core__sansiocfgKexPolicy(cfg);
    const sharesR = (
      (kexPol === 2n)
        ? (() => {
          const __xar_m = c.x25519Base(xSk);
          if (false) {
            return r.err("ERR_STATE");
          }
          if (false) {
            return r.ok(cons("", xp));
          }
          return null;
        })()
        : (() => {
          const __xar_m = kem.x25519Mlkem768ClientShare(mlSeed, xSk);
          if (false) {
            return r.err("ERR_STATE");
          }
          if (false) {
            return r.ok(cons(hs, al_sub(hs, 1184n, 1216n)));
          }
          return null;
        })()
    );
    const __xar_m = sharesR;
    if (false) {
      return r.err("ERR_STATE");
    }
    if (false) {
      const chMsg = acr_tls_sansio_core__buildClientHello(chRand, head(sp), tail(sp), kexPol, acr_tls_sansio_core__sansiocfgSni(cfg), acr_tls_sansio_core__sansiocfgAlpn(cfg));
      const chRec = acr_tls_sansio_core__sansioBuildRecord(22n, 1n, chMsg);
      if ((outCap < al_len(chRec))) {
        return r.err("ERR_SIZE");
      } else {
        const wrapKey = sha256(("AOS-TLS13-SANSIO-EPH-WRAP-V1" + seed32));
        const ephSlot = secretSlotFromBytes(wrapKey);
        const wrapped = (
          (ephSlot > 0n)
            ? secretSlotAeadSeal(
              3n,
              ephSlot,
              acr_tls_sansio_core__ephWrapNonce(),
              acr_tls_sansio_core__ephWrapAad(),
              seed32
            )
            : ""
        );
        if (((ephSlot <= 0n) || (!(al_len(wrapped) === 48n)))) {
          if ((ephSlot > 0n)) {
            secretSlotWipeBang(ephSlot);
          }
          return r.err("ERR_STATE");
        } else {
          const cid = acr_tls_sansio_core__seedToCtxId(seed32);
          const bag0 = acr_tls_sansio_core__makeSlotbag(0n, ephSlot, 0n, 0n, 0n);
          const hs0 = acr_tls_sansio_core__makeHsstate(
            acr_tls_sansio_core__sansioStageChSent(),
            null,
            0n,
            wrapped,
            chMsg,
            null,
            0n,
            "",
            null,
            "",
            ""
          );
          const ctx0 = acr_tls_sansio_core__makeSansiocorectx(
            cid,
            0n,
            0n,
            0n,
            acr_tls_sansio_core__sansioLimitGcm(),
            acr_tls_sansio_core__sansioSuiteGcm(),
            null,
            ephSlot,
            acr_tls_sansio_core__encodeHsBlob(bag0, hs0),
            null,
            0n
          );
          return r.ok(cons(ctx0, chRec));
        }
      }
    }
    return null;
  }
}

/** Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share. */
// local
/** @param {string} seed32 @param {bigint} grp @param {string} peerShare @returns {r.Result<string, string>} */
function acr_tls_sansio_core__computeKexShared(seed32, grp, peerShare) {
  {
    // with-arena
    const mats = acr_tls_sansio_core__deriveEphMaterials(seed32);
    const xSk = al_at(mats, 0n);
    const mlSeed = al_at(mats, 1n);
    if ((grp === acr_tls_sansio_core__grpX25519Mlkem768())) {
      return kem.x25519Mlkem768ClientDecaps(mlSeed, xSk, peerShare);
    } else {
      return c.x25519(xSk, peerShare);
    }
  }
}

/**
 * Process an RFC 8446 Section 4.1.4 HelloRetryRequest in stage CH_SENT (rejects second HRR fail-closed),
 * emitting ClientHello2 with message_hash transcript replacement while keeping eph-slot live for SH2.
 */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {string} shMsg @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__stepHrr(ctx, cfg, bag0, hs, shMsg, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const ephSlot = acr_tls_sansio_core__slotbagS0(bag0);
  const ph = (
    al_truthy(acr_tls_sansio_core__sansioHrrStageOkP(acr_tls_sansio_core__hsstateStage(hs)))
      ? acr_tls_sansio_core__parseHrr(shMsg, acr_tls_sansio_core__sansiocfgKexPolicy(cfg))
      : null
  );
  if ((ph === null)) {
    acr_tls_sansio_core__wipeSlotBagBang(bag0);
    return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO");
  } else {
    const seedOpt = secretSlotAeadOpen(
      3n,
      ephSlot,
      acr_tls_sansio_core__ephWrapNonce(),
      acr_tls_sansio_core__ephWrapAad(),
      acr_tls_sansio_core__hsstateWrappedSec(hs)
    );
    if (((seedOpt === null) || (!(al_len(seedOpt) === 32n)))) {
      acr_tls_sansio_core__wipeSlotBagBang(bag0);
      return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE");
    } else {
      const mats = acr_tls_sansio_core__deriveEphMaterials(seedOpt);
      const xSk = al_at(mats, 0n);
      const mlSeed = al_at(mats, 1n);
      const chRand = al_at(mats, 2n);
      const cipher = acr_tls_sansio_core__parsedhrrCipher(ph);
      const grp = acr_tls_sansio_core__parsedhrrGroup(ph);
      const sharesR = (
        ((grp === acr_tls_sansio_core__grpX25519()) ||
          (acr_tls_sansio_core__sansiocfgKexPolicy(cfg) === 2n))
          ? (() => {
            const __xar_m = c.x25519Base(xSk);
            if (false) {
              return r.err("ERR_STATE");
            }
            if (false) {
              return r.ok(cons("", xp));
            }
            return null;
          })()
          : (() => {
            const __xar_m = kem.x25519Mlkem768ClientShare(mlSeed, xSk);
            if (false) {
              return r.err("ERR_STATE");
            }
            if (false) {
              return r.ok(cons(hs, al_sub(hs, 1184n, 1216n)));
            }
            return null;
          })()
      );
      const __xar_m = sharesR;
      if (false) {
        acr_tls_sansio_core__wipeSlotBagBang(bag0);
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE");
      }
      if (false) {
        const hl = tc.tlsCipherHashLen(cipher);
        const ch2Msg = acr_tls_sansio_core__buildClientHelloOpts(chRand, head(sp), tail(sp), acr_tls_sansio_core__sansiocfgKexPolicy(cfg), acr_tls_sansio_core__sansiocfgSni(cfg), acr_tls_sansio_core__sansiocfgAlpn(cfg), grp, acr_tls_sansio_core__parsedhrrCookie(ph));
        const ch2Rec = acr_tls_sansio_core__sansioBuildRecord(22n, 3n, ch2Msg);
        if ((outCap < al_len(ch2Rec))) {
          return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
        } else {
          const mhMsg = acr_tls_sansio_core__hsMsg(254n, tc.tlsHash(hl, acr_tls_sansio_core__hsstateTranscript(hs)));
          const trHrr = (mhMsg + (shMsg + ch2Msg));
          const hrrPin = (al_wrap((cipher << 16n)) | grp);
          const hs1 = acr_tls_sansio_core__makeHsstate(
            acr_tls_sansio_core__sansioStageHrrSent(),
            null,
            hrrPin,
            acr_tls_sansio_core__hsstateWrappedSec(hs),
            trHrr,
            null,
            0n,
            "",
            null,
            "",
            ""
          );
          const ctx1 = acr_tls_sansio_core__makeSansiocorectx(
            cid,
            0n,
            0n,
            0n,
            acr_tls_sansio_core__cipherToAeadLimit(cipher),
            acr_tls_sansio_core__cipherToSuiteId(cipher),
            null,
            ephSlot,
            acr_tls_sansio_core__encodeHsBlob(bag0, hs1),
            null,
            0n
          );
          return AcrTlsSansioCore__SansStepOk(ctx1, ch2Rec, AcrTlsSansioCore__SansEvNone());
        }
      }
      return null;
    }
  }
}

/** Process a plaintext ServerHello (or HelloRetryRequest) record (type 22) in stage CH_SENT or HRR_SENT. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {string} rec @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__stepServerHello(ctx, cfg, bag0, hs, rec, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const ephSlot = acr_tls_sansio_core__slotbagS0(bag0);
  const failBang = ((code) => {
    acr_tls_sansio_core__wipeSlotBagBang(bag0);
    return AcrTlsSansioCore__SansStepFatal(cid, code);
  });
  if (((al_len(rec) < 5n) ||
    (!(al_at(rec, 0n) === 22n)) ||
    (!(al_at(rec, 1n) === 3n)) ||
    (!(al_at(rec, 2n) === 3n)) ||
    (!(al_wrap((5n + tc.u16BeAt(rec, 3n))) === al_len(rec))) ||
    (ephSlot <= 0n) ||
    (!al_truthy(secretSlotLiveP(ephSlot))) ||
    (!(al_len(acr_tls_sansio_core__hsstateWrappedSec(hs)) === 48n)))) {
    return failBang("ERR_NET_PROTO");
  } else {
    const shMsg = al_sub(rec, 5n, al_len(rec));
    if (((al_len(shMsg) >= 38n) &&
      al_equal(al_sub(shMsg, 6n, 38n), acr_tls_sansio_core__hrrMagicRandom()))) {
      return acr_tls_sansio_core__stepHrr(ctx, cfg, bag0, hs, shMsg, outCap);
    } else {
      const psh = acr_tls_sansio_core__parseServerHello(shMsg, acr_tls_sansio_core__sansiocfgKexPolicy(cfg));
      if (((psh === null) ||
        ((acr_tls_sansio_core__hsstateStage(hs) === acr_tls_sansio_core__sansioStageHrrSent()) &&
          al_truthy((() => {
            const hc = (acr_tls_sansio_core__hsstateHsRxSeq(hs) >> 16n);
            const hg = (acr_tls_sansio_core__hsstateHsRxSeq(hs) & 65535n);
            return (
              al_bool((!(acr_tls_sansio_core__parsedshCipher(psh) === hc))) ||
              (al_bool((hg > 0n)) && al_bool((!(acr_tls_sansio_core__parsedshGroup(psh) === hg))))
            );
          })())))) {
        return failBang("ERR_NET_PROTO");
      } else {
        const seedOpt = secretSlotAeadOpen(
          3n,
          ephSlot,
          acr_tls_sansio_core__ephWrapNonce(),
          acr_tls_sansio_core__ephWrapAad(),
          acr_tls_sansio_core__hsstateWrappedSec(hs)
        );
        secretSlotWipeBang(ephSlot);
        if (((seedOpt === null) || (!(al_len(seedOpt) === 32n)))) {
          return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE");
        } else {
          const __xar_m = acr_tls_sansio_core__computeKexShared(seedOpt, acr_tls_sansio_core__parsedshGroup(psh), acr_tls_sansio_core__parsedshShare(psh));
          if (false) {
            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO");
          }
          if (false) {
            const cipher = acr_tls_sansio_core__parsedshCipher(psh);
            const ctag = acr_tls_sansio_core__cipherToCtag(cipher);
            const hl = tc.tlsCipherHashLen(cipher);
            const halg = acr_tls_sansio_core__cipherToHalg(cipher);
            const kl = ((cipher === acr_tls_sansio_core__sansioCsAes128Gcm()) ? 16n : 32n);
            const tr1 = (acr_tls_sansio_core__hsstateTranscript(hs) + shMsg);
            const slotsAndWrap = (() => {
              const thSh = tc.tlsHash(hl, tr1);
              const emptyH = tc.tlsHash(hl, "");
              const z = tc.zeroBytes(hl);
              const early = tc.hkdfExtractH(hl, z, z);
              const dEarly = tc.hkdfExpandLabelH(hl, early, "derived", emptyH, hl);
              const hsSec = tc.hkdfExtractH(hl, dEarly, shared);
              const cHs = tc.hkdfExpandLabelH(hl, hsSec, "c hs traffic", thSh, hl);
              const sHs = tc.hkdfExpandLabelH(hl, hsSec, "s hs traffic", thSh, hl);
              const dHs = tc.hkdfExpandLabelH(hl, hsSec, "derived", emptyH, hl);
              const master = tc.hkdfExtractH(hl, dHs, z);
              const cfWrapK = tc.hkdfExpandLabelH(hl, cHs, "alien cf wrap", "", 32n);
              const sMaster = secretSlotFromBytes(master);
              const sCfw = secretSlotFromBytes(cfWrapK);
              const sShs = secretSlotFromBytes(sHs);
              const sShk = (
                (sShs > 0n)
                  ? secretSlotHkdfExpand(halg, sShs, acr_tls_sansio_core__sansioHkdfLabel(kl, "key", ""), kl)
                  : 0n
              );
              const wchs = (
                (sCfw > 0n)
                  ? secretSlotAeadSeal(
                    3n,
                    sCfw,
                    acr_tls_sansio_core__cfWrapNonce(),
                    acr_tls_sansio_core__cfWrapAad(),
                    cHs
                  )
                  : ""
              );
              return cons(acr_tls_sansio_core__makeSlotbag(ctag, sMaster, sCfw, sShs, sShk), wchs);
            })();
            const bag1 = head(slotsAndWrap);
            const wrappedChs = tail(slotsAndWrap);
            if (((acr_tls_sansio_core__slotbagS0(bag1) <= 0n) ||
              (acr_tls_sansio_core__slotbagS1(bag1) <= 0n) ||
              (acr_tls_sansio_core__slotbagS2(bag1) <= 0n) ||
              (acr_tls_sansio_core__slotbagS3(bag1) <= 0n) ||
              (!(al_len(wrappedChs) === al_wrap((hl + 16n)))))) {
              acr_tls_sansio_core__wipeSlotBagBang(bag1);
              return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE");
            } else {
              const hs1 = acr_tls_sansio_core__makeHsstate(
                acr_tls_sansio_core__sansioStageShDone(),
                al_bool((acr_tls_sansio_core__parsedshGroup(psh) === acr_tls_sansio_core__grpX25519Mlkem768())),
                0n,
                wrappedChs,
                tr1,
                null,
                0n,
                "",
                null,
                "",
                ""
              );
              const ctx1 = acr_tls_sansio_core__makeSansiocorectx(
                cid,
                0n,
                0n,
                0n,
                acr_tls_sansio_core__cipherToAeadLimit(cipher),
                acr_tls_sansio_core__cipherToSuiteId(cipher),
                null,
                acr_tls_sansio_core__slotbagS3(bag1),
                acr_tls_sansio_core__encodeHsBlob(bag1, hs1),
                null,
                0n
              );
              return AcrTlsSansioCore__SansStepOk(ctx1, "", AcrTlsSansioCore__SansEvNone());
            }
          }
          return null;
        }
      }
    }
  }
}

/** Verify server Finished verify_data in constant time directly inside SecretSlots. */
// local
/** @param {bigint} cipher @param {bigint} sShs @param {string} thCv @param {string} verifyData @returns {boolean} */
function acr_tls_sansio_core__verifyServerFinishedSlot(cipher, sShs, thCv, verifyData) {
  const hl = tc.tlsCipherHashLen(cipher);
  const halg = acr_tls_sansio_core__cipherToHalg(cipher);
  if (((!(al_len(verifyData) === hl)) || (sShs <= 0n) || (!al_truthy(secretSlotLiveP(sShs))))) {
    return null;
  } else {
    const fkSl = secretSlotHkdfExpand(halg, sShs, acr_tls_sansio_core__sansioHkdfLabel(hl, "finished", ""), hl);
    const macSl = ((fkSl > 0n) ? secretSlotHmacInto(halg, fkSl, thCv) : 0n);
    const gotSl = ((macSl > 0n) ? secretSlotFromBytes(verifyData) : 0n);
    const ok = ((gotSl > 0n) ? secretSlotCtEq(macSl, gotSl) : null);
    const _w = pqc.tlsSlotWipeAllBang(fkSl, macSl, gotSl, 0n);
    return ok;
  }
}

/** Build encrypted Client flight record (optional mTLS Certificate + CertificateVerify, plus Client Finished). */
// local
/** @param {bigint} cipher @param {string} cHs @param {string} trSf @param {string} crCtx @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @returns {(string | null)} */
function acr_tls_sansio_core__buildClientFlightRec(cipher, cHs, trSf, crCtx, cred) {
  if (((!(cred === null)) &&
    ((al_len(acr_tls_sansio_core__sansioclientcredCertDer(cred)) <= 0n) ||
      (!(al_len(acr_tls_sansio_core__sansioclientcredEd25519Seed(cred)) === 32n))))) {
    return null;
  } else {
    const hl = tc.tlsCipherHashLen(cipher);
    const mtlsP = al_bool((al_len(crCtx) > 0n));
    const rawCtx = (al_truthy(mtlsP) ? al_sub(crCtx, 1n, al_len(crCtx)) : "");
    const ccMsg = (
      (!al_truthy(mtlsP))
        ? ""
        : (() => {
          const entries = (
            (cred === null)
              ? ""
              : (() => {
                const d = acr_tls_sansio_core__sansioclientcredCertDer(cred);
                const sb = strbufNew(al_wrap((5n + al_len(d)))); // !unique
                const sb_2 = acr_tls_sansio_core__pushU24Be(sb, al_len(d)); // !unique
                const sb_3 = strbufPushStrBang(sb_2, d); // !unique
                const sb_4 = acr_tls_sansio_core__pushU16Be(sb_3, 0n); // !unique
                return strbufToStr(sb_4);
              })()
          );
          const sb = strbufNew(al_wrap((4n + al_wrap((al_len(rawCtx) + al_len(entries)))))); // !unique
          const sb_2 = strbufPushByteBang(sb, al_len(rawCtx)); // !unique
          const sb_3 = strbufPushStrBang(sb_2, rawCtx); // !unique
          const sb_4 = acr_tls_sansio_core__pushU24Be(sb_3, al_len(entries)); // !unique
          const sb_5 = strbufPushStrBang(sb_4, entries); // !unique
          return acr_tls_sansio_core__hsMsg(11n, strbufToStr(sb_5));
        })()
    );
    const trCc = (trSf + ccMsg);
    const ccvMsg = (
      ((!al_truthy(mtlsP)) || (cred === null))
        ? ""
        : (() => {
          const cvIn = ("                                                                " + "TLS 1.3, client CertificateVerify" + bytesByte(0n) + tc.tlsHash(hl, trCc));
          const __xar_m = c.ed25519Sign(acr_tls_sansio_core__sansioclientcredEd25519Seed(cred), cvIn);
          if (false) {
            return "ERR";
          }
          if (false) {
            const sb = strbufNew(al_wrap((4n + al_len(sig)))); // !unique
            const sb_2 = acr_tls_sansio_core__pushU16Be(sb, 2055n); // !unique
            const sb_3 = acr_tls_sansio_core__pushU16Be(sb_2, al_len(sig)); // !unique
            const sb_4 = strbufPushStrBang(sb_3, sig); // !unique
            return acr_tls_sansio_core__hsMsg(15n, strbufToStr(sb_4));
          }
          return null;
        })()
    );
    if (al_equal(ccvMsg, "ERR")) {
      return null;
    } else {
      const trFin = (trCc + ccvMsg);
      const fk = tc.hkdfExpandLabelH(hl, cHs, "finished", "", hl);
      const vd = tc.tlsHmac(hl, fk, tc.tlsHash(hl, trFin));
      const flight = (ccMsg + (ccvMsg + acr_tls_sansio_core__hsMsg(20n, vd)));
      const inner = (flight + bytesByte(22n));
      const ckeySl = pqc.tlsSlotFromKey(tc.tlsTrafficKey(cipher, cHs));
      const civ = tc.tlsTrafficIv(cipher, cHs);
      const hdr = acr_tls_sansio_core__sansioBuildRecord(23n, 3n, tc.zeroBytes(0n));
      const aad = (al_sub(hdr, 0n, 3n) + tc.bytesU16Be(al_wrap((al_len(inner) + 16n))));
      if (((ckeySl <= 0n) ||
        (!(al_len(civ) === 12n)) ||
        (al_len(flight) > acr_tls_sansio_core__maxPlaintext()))) {
        if ((ckeySl > 0n)) {
          secretSlotWipeBang(ckeySl);
        }
        return null;
      } else {
        const ct = pqc.tlsSlotSeal(cipher, ckeySl, acr_tls_sansio_core__sansioTlsNonce(civ, 0n), aad, inner);
        const _w = secretSlotWipeBang(ckeySl);
        if ((!(al_len(ct) === al_wrap((al_len(inner) + 16n))))) {
          return null;
        } else {
          return (aad + ct);
        }
      }
    }
  }
}

/** Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client flight. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {string} finMsg @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__finishHandshake(ctx, cfg, cred, bag0, hs, finMsg, tq, loMs, hiMs, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const sMaster = acr_tls_sansio_core__slotbagS0(bag0);
  const sCfw = acr_tls_sansio_core__slotbagS1(bag0);
  const sShs = acr_tls_sansio_core__slotbagS2(bag0);
  const ctag = acr_tls_sansio_core__slotbagCtag(bag0);
  const cipher = acr_tls_sansio_core__ctagToCipher(ctag);
  const hl = tc.tlsCipherHashLen(cipher);
  const halg = acr_tls_sansio_core__cipherToHalg(cipher);
  const failBang = ((code) => {
    acr_tls_sansio_core__wipeSlotBagBang(bag0);
    return AcrTlsSansioCore__SansStepFatal(cid, code);
  });
  if (((!(al_len(finMsg) === al_wrap((4n + hl)))) ||
    (!(al_at(finMsg, 0n) === 20n)) ||
    (!(tc.u24BeAt(finMsg, 1n) === hl)))) {
    return failBang("ERR_NET_PROTO");
  } else {
    const thCv = tc.tlsHash(hl, acr_tls_sansio_core__hsstateTranscript(hs));
    const vd = al_sub(finMsg, 4n, al_wrap((4n + hl)));
    if ((!(al_truthy(acr_tls_sansio_core__verifyServerFinishedSlot(cipher, sShs, thCv, vd))))) {
      return failBang("ERR_TLS_BAD_RECORD_MAC");
    } else {
      const __xar_m = acr_tls_sansio_core__evaluatePeerInfo(cfg, hs, cipher, tq, loMs, hiMs);
      if (false) {
        return failBang(e);
      }
      if (false) {
        const crCtx = acr_tls_sansio_core__hsstateCrCtx(hs);
        const extra = (
          (al_len(crCtx) === 0n)
            ? 0n
            : al_wrap((16n + al_wrap((al_len(crCtx) + (
              (cred === null)
                ? 0n
                : al_wrap((76n + al_len(acr_tls_sansio_core__sansioclientcredCertDer(cred))))
            )))))
        );
        const needOut = al_wrap((al_wrap((26n + hl)) + extra));
        if ((outCap < needOut)) {
          return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
        } else {
          const trSf = (acr_tls_sansio_core__hsstateTranscript(hs) + finMsg);
          const thSf = tc.tlsHash(hl, trSf);
          const chsOpt = secretSlotAeadOpen(
            3n,
            sCfw,
            acr_tls_sansio_core__cfWrapNonce(),
            acr_tls_sansio_core__cfWrapAad(),
            acr_tls_sansio_core__hsstateWrappedSec(hs)
          );
          const cfinRec = (
            ((!(chsOpt === null)) && (al_len(chsOpt) === hl))
              ? acr_tls_sansio_core__buildClientFlightRec(cipher, chsOpt, trSf, crCtx, cred)
              : null
          );
          if ((cfinRec === null)) {
            return failBang("ERR_STATE");
          } else {
            const cApSec = secretSlotHkdfExpand(
              halg,
              sMaster,
              acr_tls_sansio_core__sansioHkdfLabel(hl, "c ap traffic", thSf),
              hl
            );
            const sApSec = (
              (cApSec > 0n)
                ? secretSlotHkdfExpand(
                  halg,
                  sMaster,
                  acr_tls_sansio_core__sansioHkdfLabel(hl, "s ap traffic", thSf),
                  hl
                )
                : 0n
            );
            const pairSl = (((cApSec > 0n) && (sApSec > 0n)) ? secretSlotConcat(cApSec, sApSec) : 0n);
            const _wt = pqc.tlsSlotWipeAllBang(cApSec, sApSec, 0n, 0n);
            acr_tls_sansio_core__wipeSlotBagBang(bag0);
            if ((pairSl <= 0n)) {
              return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE");
            } else {
              const ctxRdy = acr_tls_sansio_core__makeSansiocorectx(
                cid,
                1n,
                0n,
                0n,
                acr_tls_sansio_core__cipherToAeadLimit(cipher),
                acr_tls_sansio_core__cipherToSuiteId(cipher),
                null,
                pairSl,
                "",
                null,
                0n
              );
              return AcrTlsSansioCore__SansStepDone(ctxRdy, cfinRec, pinfo);
            }
          }
        }
      }
      return null;
    }
  }
}

/** Push fragment s onto reversed piece stack (newest first), keeping O(log N) pieces and O(N log N) copies. */
// local
/** @param {readonly string[]} pieces @param {string} s @returns {readonly string[]} */
function acr_tls_sansio_core__fragPiecePush(pieces, s) {
  if (((!(pieces === null)) && (al_len(head(pieces)) < al_wrap((2n * al_len(s)))))) {
    return acr_tls_sansio_core__fragPiecePush(tail(pieces), (head(pieces) + s));
  } else {
    return cons(s, pieces);
  }
}

/** Sum byte lengths across piece stack (O(log N) <= 14 pieces) to validate hs-frag-len integrity. */
// local
/** @param {readonly string[]} ps @param {bigint} acc @returns {bigint} */
function acr_tls_sansio_core__fragPiecesSum(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_tls_sansio_core__fragPiecesSum(tail(ps), al_wrap((acc + al_len(head(ps)))));
  }
}

/** Collect the first need (<= 4) bytes from oldest-first piece list into sb without flattening large fragments. */
// local
/** @param {readonly string[]} ps @param {bigint} need @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function acr_tls_sansio_core__fragHead4(ps, need, sb) {
  if (((need <= 0n) || (ps === null))) {
    return strbufToStr(sb);
  } else {
    const p = head(ps);
    const pl = al_len(p);
    const k = ((pl < need) ? pl : need);
    return acr_tls_sansio_core__fragHead4(tail(ps), al_wrap((need - k)), strbufPushStrBang(sb, ((k === pl) ? p : al_sub(p, 0n, k))));
  }
}

/** Read 4 + u24_be(frag[1..4]) from reversed piece stack (requires frag-len >= 4) without joining the full buffer. */
// local
/** @param {readonly string[]} pieces @returns {bigint} */
function acr_tls_sansio_core__fragPeekMlen(pieces) {
  const rev = reverse(pieces);
  const h = ((al_len(head(rev)) >= 4n) ? head(rev) : acr_tls_sansio_core__fragHead4(rev, 4n, strbufNew(4n)));
  return al_wrap((4n + tc.u24BeAt(h, 1n)));
}

/** Flatten reversed piece stack into one contiguous string (O(1) for 0/1 pieces, single bytes-concat otherwise). */
// local
/** @param {readonly string[]} pieces @returns {string} */
function acr_tls_sansio_core__fragJoin(pieces) {
  if ((pieces === null)) {
    return "";
  } else if ((tail(pieces) === null)) {
    return head(pieces);
  } else {
    return bytesConcat(reverse(pieces));
  }
}

/** True iff stage is one of the post-ServerHello encrypted handshake stages. */
// local
/** @param {bigint} st @returns {boolean} */
function acr_tls_sansio_core__encHsStageP(st) {
  return (
    al_bool((st === acr_tls_sansio_core__sansioStageShDone())) ||
    (
      al_bool((st === acr_tls_sansio_core__sansioStageEeDone())) ||
      (
        al_bool((st === acr_tls_sansio_core__sansioStageCertDone())) ||
        (
          al_bool((st === acr_tls_sansio_core__sansioStageCvDone())) ||
          al_bool((st === acr_tls_sansio_core__sansioStageCrDone()))
        )
      )
    )
  );
}

/** Advance past one u32-be length-prefixed field in s[off..lim), returning next offset or -1 on error. */
// local
/** @param {string} s @param {bigint} off @param {bigint} lim @returns {bigint} */
function acr_tls_sansio_core__skipLv32(s, off, lim) {
  if (((off < 0n) || (al_wrap((off + 4n)) > lim))) {
    return -1n;
  } else {
    const l = acr_tls_sansio_core__u32BeAt(s, off);
    const nxt = al_wrap((al_wrap((off + 4n)) + l));
    if (((l < 0n) || (nxt > lim))) {
      return -1n;
    } else {
      return nxt;
    }
  }
}

/** Zero-alloc structural validation of an encoded DER certificate list inside s[off..lim). */
// local
/** @param {string} s @param {bigint} off @param {bigint} lim @param {bigint} rem @returns {boolean} */
function acr_tls_sansio_core__derListValidLoop(s, off, lim, rem) {
  if ((rem <= 0n)) {
    return al_bool((off === lim));
  } else {
    const nxt = acr_tls_sansio_core__skipLv32(s, off, lim);
    if ((nxt < 0n)) {
      return null;
    } else {
      return acr_tls_sansio_core__derListValidLoop(s, nxt, lim, al_wrap((rem - 1n)));
    }
  }
}

/** True iff ctx's structured hs-frag-pieces/hs-frag-len invariants hold (checked before CCS and HS fast paths). */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {boolean} */
function acr_tls_sansio_core__ctxFragsValidP(ctx) {
  const ps = acr_tls_sansio_core__sansiocorectxHsFragPieces(ctx);
  const fl = acr_tls_sansio_core__sansiocorectxHsFragLen(ctx);
  return (
    al_bool((fl >= 0n)) &&
    (
      al_bool((fl <= acr_tls_sansio_core__maxHsFrag())) &&
      al_bool((acr_tls_sansio_core__fragPiecesSum(ps, 0n) === fl))
    )
  );
}

/**
 * O(1) zero-alloc probe: validate full HsState framing (p1..p7 + DER list + exact end) in an encrypted HS stage
 * with empty embedded frag-buf; return blob rx-seq, or -1 if malformed/non-fast.
 */
// local
/** @param {string} s @returns {bigint} */
function acr_tls_sansio_core__encHsFastSeq(s) {
  const n = al_len(s);
  if (((n < 44n) || (!(al_truthy(acr_tls_sansio_core__encHsStageP(al_at(s, 34n))))))) {
    return -1n;
  } else {
    const o1 = acr_tls_sansio_core__skipLv32(s, 40n, n);
    const o2 = ((o1 < 0n) ? -1n : acr_tls_sansio_core__skipLv32(s, o1, n));
    const o3 = (
      ((o2 >= 0n) && (al_wrap((o2 + 4n)) <= n) && (acr_tls_sansio_core__u32BeAt(s, o2) === 0n))
        ? al_wrap((o2 + 4n))
        : -1n
    );
    const o4 = ((o3 < 0n) ? -1n : acr_tls_sansio_core__skipLv32(s, o3, n));
    const o5 = ((o4 < 0n) ? -1n : acr_tls_sansio_core__skipLv32(s, o4, n));
    const o6 = ((o5 < 0n) ? -1n : acr_tls_sansio_core__skipLv32(s, o5, n));
    const o7 = ((o6 < 0n) ? -1n : acr_tls_sansio_core__skipLv32(s, o6, n));
    const d5s = al_wrap((o4 + 4n));
    if (((o7 === n) &&
      (al_wrap((o5 - d5s)) >= 2n) &&
      al_truthy(acr_tls_sansio_core__derListValidLoop(s, al_wrap((d5s + 2n)), o5, tc.u16BeAt(s, d5s))))) {
      return acr_tls_sansio_core__u32BeAt(s, 36n);
    } else {
      return -1n;
    }
  }
}

/** Decode (bag . hs) from ctx, merging live structured hs-frag-pieces/rx-seq or honoring an embedded frag-buf. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {([AcrTlsSansioCore__SlotBag, AcrTlsSansioCore__HsState] | null)} */
function acr_tls_sansio_core__decodeCtxHs(ctx) {
  const cur = acr_tls_sansio_core__decodeHsBlob(acr_tls_sansio_core__sansiocorectxHsState(ctx));
  if ((cur === null)) {
    return null;
  } else {
    const bag = head(cur);
    const hs = tail(cur);
    const st = acr_tls_sansio_core__hsstateStage(hs);
    const cseq = acr_tls_sansio_core__sansiocorectxRxSeq(ctx);
    const bseq = acr_tls_sansio_core__hsstateHsRxSeq(hs);
    const cps = acr_tls_sansio_core__sansiocorectxHsFragPieces(ctx);
    const cfl = acr_tls_sansio_core__sansiocorectxHsFragLen(ctx);
    const hasLive = (al_bool((!(cps === null))) || al_bool((!(cfl === 0n))));
    if (((cseq < 0n) || (cfl < 0n) || (cfl > acr_tls_sansio_core__maxHsFrag()))) {
      return null;
    } else if ((!al_truthy(acr_tls_sansio_core__encHsStageP(st)))) {
      if (al_truthy(hasLive)) {
        return null;
      } else {
        return cur;
      }
    } else if (((al_truthy(hasLive) || (cseq > 0n)) && (cseq < bseq))) {
      return null;
    } else if ((al_truthy(hasLive) &&
      ((acr_tls_sansio_core__hsstateFragLen(hs) > 0n) ||
        (!(acr_tls_sansio_core__fragPiecesSum(cps, 0n) === cfl))))) {
      return null;
    } else {
      return cons(
        bag,
        acr_tls_sansio_core__makeHsstate(
          st,
          acr_tls_sansio_core__hsstateKexHybrid(hs),
          ((cseq > bseq) ? cseq : bseq),
          acr_tls_sansio_core__hsstateWrappedSec(hs),
          acr_tls_sansio_core__hsstateTranscript(hs),
          (al_truthy(hasLive) ? cps : acr_tls_sansio_core__hsstateFragPieces(hs)),
          (al_truthy(hasLive) ? cfl : acr_tls_sansio_core__hsstateFragLen(hs)),
          acr_tls_sansio_core__hsstateAlpn(hs),
          acr_tls_sansio_core__hsstateCertDers(hs),
          acr_tls_sansio_core__hsstateCvPubkey(hs),
          acr_tls_sansio_core__hsstateCrCtx(hs)
        )
      );
    }
  }
}

/** Return ctx updated with serialized (bag, hs) metadata (empty embedded frag-buf) + structured hs-frag-pieces. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SlotBag} bag @param {AcrTlsSansioCore__HsState} hs @returns {AcrTlsSansioCore__SansIoCoreCtx} */
function acr_tls_sansio_core__ctxWithHs(ctx, bag, hs) {
  return acr_tls_sansio_core__makeSansiocorectx(
    acr_tls_sansio_core__sansiocorectxCtxId(ctx),
    0n,
    0n,
    acr_tls_sansio_core__hsstateHsRxSeq(hs),
    acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
    acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
    null,
    acr_tls_sansio_core__sansiocorectxSlotHandle(ctx),
    acr_tls_sansio_core__encodeHsBlob(bag, hs),
    acr_tls_sansio_core__hsstateFragPieces(hs),
    acr_tls_sansio_core__hsstateFragLen(hs)
  );
}

/** Advance only rx-seq + structured hs-frag-pieces/hs-frag-len on partial HS records, reusing hs-state by pointer. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {bigint} rxSeq @param {readonly string[]} ps @param {bigint} fl @returns {AcrTlsSansioCore__SansIoCoreCtx} */
function acr_tls_sansio_core__ctxWithFrags(ctx, rxSeq, ps, fl) {
  return acr_tls_sansio_core__makeSansiocorectx(
    acr_tls_sansio_core__sansiocorectxCtxId(ctx),
    0n,
    0n,
    rxSeq,
    acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
    acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
    null,
    acr_tls_sansio_core__sansiocorectxSlotHandle(ctx),
    acr_tls_sansio_core__sansiocorectxHsState(ctx),
    ps,
    fl
  );
}

/** Wipe all live SecretSlots on ctx and return a terminal SansStepFatal with zero hot-path closure allocation. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} code @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__failStep(ctx, code) {
  acr_tls_sansio_core__sansioWipeCtxSlotsBang(ctx);
  return AcrTlsSansioCore__SansStepFatal(acr_tls_sansio_core__sansiocorectxCtxId(ctx), code);
}

/** Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order (incl. optional CR). */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {string} msg @param {readonly string[]} restPs @param {bigint} restLen @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {r.Result<[AcrTlsSansioCore__HsState, r.Option<AcrTlsSansioCore__SansIoStep>], string>} */
function acr_tls_sansio_core__applyEncHsMsg(ctx, cfg, cred, bag0, hs, msg, restPs, restLen, tq, loMs, hiMs, outCap) {
  const stage = acr_tls_sansio_core__hsstateStage(hs);
  const typ = al_at(msg, 0n);
  const tr0 = acr_tls_sansio_core__hsstateTranscript(hs);
  const tr1 = (tr0 + msg);
  if ((al_len(tr1) > acr_tls_sansio_core__maxTranscript())) {
    return r.err("ERR_SIZE");
  } else if (((stage === acr_tls_sansio_core__sansioStageShDone()) && (typ === 8n))) {
    const alpn = acr_tls_sansio_core__parseEncryptedExts(msg, acr_tls_sansio_core__sansiocfgAlpn(cfg));
    if ((alpn === null)) {
      return r.err("ERR_NET_PROTO");
    } else {
      return r.ok(
        cons(
          acr_tls_sansio_core__makeHsstate(
            acr_tls_sansio_core__sansioStageEeDone(),
            acr_tls_sansio_core__hsstateKexHybrid(hs),
            acr_tls_sansio_core__hsstateHsRxSeq(hs),
            acr_tls_sansio_core__hsstateWrappedSec(hs),
            tr1,
            restPs,
            restLen,
            alpn,
            null,
            "",
            ""
          ),
          r.none()
        )
      );
    }
  } else if (((stage === acr_tls_sansio_core__sansioStageEeDone()) && (typ === 13n))) {
    const cr = acr_tls_sansio_core__parseCertReq(msg);
    if (((cr === null) || ((!(cred === null)) && (!al_truthy(tail(cr)))))) {
      return r.err("ERR_NET_PROTO");
    } else {
      return r.ok(
        cons(
          acr_tls_sansio_core__makeHsstate(
            acr_tls_sansio_core__sansioStageCrDone(),
            acr_tls_sansio_core__hsstateKexHybrid(hs),
            acr_tls_sansio_core__hsstateHsRxSeq(hs),
            acr_tls_sansio_core__hsstateWrappedSec(hs),
            tr1,
            restPs,
            restLen,
            acr_tls_sansio_core__hsstateAlpn(hs),
            null,
            "",
            ("1" + head(cr))
          ),
          r.none()
        )
      );
    }
  } else if ((((stage === acr_tls_sansio_core__sansioStageEeDone()) ||
      (stage === acr_tls_sansio_core__sansioStageCrDone())) &&
    (typ === 11n))) {
    const ders = acr_tls_sansio_core__parseCertMsg(msg);
    if ((ders === null)) {
      return r.err("ERR_NET_PROTO");
    } else {
      return r.ok(
        cons(
          acr_tls_sansio_core__makeHsstate(
            acr_tls_sansio_core__sansioStageCertDone(),
            acr_tls_sansio_core__hsstateKexHybrid(hs),
            acr_tls_sansio_core__hsstateHsRxSeq(hs),
            acr_tls_sansio_core__hsstateWrappedSec(hs),
            tr1,
            restPs,
            restLen,
            acr_tls_sansio_core__hsstateAlpn(hs),
            ders,
            "",
            acr_tls_sansio_core__hsstateCrCtx(hs)
          ),
          r.none()
        )
      );
    }
  } else if (((stage === acr_tls_sansio_core__sansioStageCertDone()) && (typ === 15n))) {
    const cv = acr_tls_sansio_core__parseCertVerifyMsg(msg);
    const ders = acr_tls_sansio_core__hsstateCertDers(hs);
    const hl = tc.tlsCipherHashLen(acr_tls_sansio_core__ctagToCipher(acr_tls_sansio_core__slotbagCtag(bag0)));
    if (((cv === null) || (ders === null))) {
      return r.err("ERR_NET_PROTO");
    } else {
      const __xar_m = x509.x509ParseDer(head(ders));
      if (false) {
        return r.err("ERR_NET_PROTO");
      }
      if (false) {
        const pub = xext.x509certSpki(leaf);
        const thCert = tc.tlsHash(hl, tr0);
        if ((!(al_truthy(acr_tls_sansio_core__verifyServerCv(head(cv), tail(cv), pub, thCert))))) {
          return r.err("ERR_NET_PROTO");
        } else {
          return r.ok(
            cons(
              acr_tls_sansio_core__makeHsstate(
                acr_tls_sansio_core__sansioStageCvDone(),
                acr_tls_sansio_core__hsstateKexHybrid(hs),
                acr_tls_sansio_core__hsstateHsRxSeq(hs),
                acr_tls_sansio_core__hsstateWrappedSec(hs),
                tr1,
                restPs,
                restLen,
                acr_tls_sansio_core__hsstateAlpn(hs),
                ders,
                acr_tls_sansio_core__spkiCanonicalBytes(pub),
                acr_tls_sansio_core__hsstateCrCtx(hs)
              ),
              r.none()
            )
          );
        }
      }
      return null;
    }
  } else if (((stage === acr_tls_sansio_core__sansioStageCvDone()) && (typ === 20n))) {
    if ((restLen > 0n)) {
      return r.err("ERR_NET_PROTO");
    } else {
      return r.ok(
        cons(
          hs,
          r.some(acr_tls_sansio_core__finishHandshake(ctx, cfg, cred, bag0, hs, msg, tq, loMs, hiMs, outCap))
        )
      );
    }
  } else {
    return r.err("ERR_NET_PROTO");
  }
}

/** Drain all complete 4-byte-framed handshake messages buffered in hs.frag-pieces, joining only once ready. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {r.Result<[AcrTlsSansioCore__HsState, r.Option<AcrTlsSansioCore__SansIoStep>], string>} */
function acr_tls_sansio_core__drainEncHsMsgs(ctx, cfg, cred, bag0, hs, tq, loMs, hiMs, outCap) {
  const fl = acr_tls_sansio_core__hsstateFragLen(hs);
  if ((fl < 4n)) {
    return r.ok(cons(hs, r.none()));
  } else {
    const mlen = acr_tls_sansio_core__fragPeekMlen(acr_tls_sansio_core__hsstateFragPieces(hs));
    if ((mlen > acr_tls_sansio_core__maxHsFrag())) {
      return r.err("ERR_SIZE");
    } else if ((fl < mlen)) {
      return r.ok(cons(hs, r.none()));
    } else {
      const fb = acr_tls_sansio_core__fragJoin(acr_tls_sansio_core__hsstateFragPieces(hs));
      const msg = al_sub(fb, 0n, mlen);
      const rem = al_wrap((fl - mlen));
      const restPs = ((rem === 0n) ? null : [al_sub(fb, mlen, fl)]);
      const __xar_m = acr_tls_sansio_core__applyEncHsMsg(ctx, cfg, cred, bag0, hs, msg, restPs, rem, tq, loMs, hiMs, outCap);
      if (false) {
        return r.err(e);
      }
      if (false) {
        const __xar_m_2 = tail(pr);
        if (false) {
          return r.ok(pr);
        }
        if (false) {
          return acr_tls_sansio_core__drainEncHsMsgs(ctx, cfg, cred, bag0, head(pr), tq, loMs, hiMs, outCap);
        }
        return null;
      }
      return null;
    }
  }
}

/** Decrypt and validate one encrypted server handshake record (type 23), returning its non-empty HS fragment. */
// local
/** @param {AcrTlsSansioCore__SlotBag} bag0 @param {bigint} seq @param {bigint} fl @param {string} rec @returns {r.Result<string, string>} */
function acr_tls_sansio_core__decryptHsFrag(bag0, seq, fl, rec) {
  const cipher = acr_tls_sansio_core__ctagToCipher(acr_tls_sansio_core__slotbagCtag(bag0));
  const halg = acr_tls_sansio_core__cipherToHalg(cipher);
  const sShs = acr_tls_sansio_core__slotbagS2(bag0);
  const sShk = acr_tls_sansio_core__slotbagS3(bag0);
  if (((al_len(rec) < 22n) ||
    (!(al_at(rec, 0n) === 23n)) ||
    (!(al_at(rec, 1n) === 3n)) ||
    (!(al_at(rec, 2n) === 3n)) ||
    (!(al_wrap((5n + tc.u16BeAt(rec, 3n))) === al_len(rec))) ||
    (tc.u16BeAt(rec, 3n) > acr_tls_sansio_core__maxCiphertext()) ||
    (cipher <= 0n) ||
    (sShs <= 0n) ||
    (sShk <= 0n) ||
    (!al_truthy(secretSlotLiveP(sShs))) ||
    (!al_truthy(secretSlotLiveP(sShk))))) {
    return r.err("ERR_NET_PROTO");
  } else if ((seq >= 64n)) {
    return r.err("ERR_LIMIT");
  } else {
    const hdr = al_sub(rec, 0n, 5n);
    const ct = al_sub(rec, 5n, al_len(rec));
    const iv = secretSlotHkdfIv12(halg, sShs, acr_tls_sansio_core__sansioHkdfLabel(12n, "iv", ""));
    const inner = (
      (al_len(iv) === 12n)
        ? pqc.tlsSlotOpen(cipher, sShk, acr_tls_sansio_core__sansioTlsNonce(iv, seq), hdr, ct)
        : null
    );
    if ((inner === null)) {
      return r.err("ERR_TLS_BAD_RECORD_MAC");
    } else {
      const sp = acr_tls_sansio_core__stripInner(inner);
      if (((sp === null) || (!(head(sp) === 22n)))) {
        return r.err("ERR_NET_PROTO");
      } else if (((al_len(tail(sp)) === 0n) || (al_len(tail(sp)) > acr_tls_sansio_core__maxPlaintext()))) {
        return r.err("ERR_NET_PROTO");
      } else if ((al_wrap((fl + al_len(tail(sp)))) > acr_tls_sansio_core__maxHsFrag())) {
        return r.err("ERR_SIZE");
      } else {
        return r.ok(tail(sp));
      }
    }
  }
}

/** Decrypt one encrypted server handshake record (type 23) and push its inner HS fragment onto the piece stack. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {AcrTlsSansioCore__SlotBag} bag0 @param {AcrTlsSansioCore__HsState} hs @param {string} rec @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {r.Result<[AcrTlsSansioCore__HsState, r.Option<AcrTlsSansioCore__SansIoStep>], string>} */
function acr_tls_sansio_core__stepEncHsRecord(ctx, cfg, cred, bag0, hs, rec, tq, loMs, hiMs, outCap) {
  const seq = acr_tls_sansio_core__hsstateHsRxSeq(hs);
  const fl = acr_tls_sansio_core__hsstateFragLen(hs);
  const __xar_m = acr_tls_sansio_core__decryptHsFrag(bag0, seq, fl, rec);
  if (false) {
    return r.err(e);
  }
  if (false) {
    return acr_tls_sansio_core__drainEncHsMsgs(ctx, cfg, cred, bag0, acr_tls_sansio_core__makeHsstate(
      acr_tls_sansio_core__hsstateStage(hs),
      acr_tls_sansio_core__hsstateKexHybrid(hs),
      al_wrap((seq + 1n)),
      acr_tls_sansio_core__hsstateWrappedSec(hs),
      acr_tls_sansio_core__hsstateTranscript(hs),
      acr_tls_sansio_core__fragPiecePush(acr_tls_sansio_core__hsstateFragPieces(hs), frag),
      al_wrap((fl + al_len(frag))),
      acr_tls_sansio_core__hsstateAlpn(hs),
      acr_tls_sansio_core__hsstateCertDers(hs),
      acr_tls_sansio_core__hsstateCvPubkey(hs),
      acr_tls_sansio_core__hsstateCrCtx(hs)
    ), tq, loMs, hiMs, outCap);
  }
  return null;
}

/**
 * Zero-reencode fast path for encrypted HS records when dec is nil and hs-state has empty embedded frag-buf:
 * partial fragments update only ctx.(rx-seq, hs-frag-pieces, hs-frag-len) in O(log N); decodes hs-state only once ready.
 */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {AcrTlsSansioCore__SlotBag} bag0 @param {bigint} cseq @param {readonly string[]} ps0 @param {bigint} fl0 @param {string} rec @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {r.Result<[AcrTlsSansioCore__SansIoCoreCtx, r.Option<[AcrTlsSansioCore__HsState, r.Option<AcrTlsSansioCore__SansIoStep>]>], string>} */
function acr_tls_sansio_core__stepEncHsFast(ctx, cfg, cred, bag0, cseq, ps0, fl0, rec, tq, loMs, hiMs, outCap) {
  if ((!al_truthy(acr_tls_sansio_core__ctxFragsValidP(ctx)))) {
    return r.err("ERR_STATE");
  } else {
    const __xar_m = acr_tls_sansio_core__decryptHsFrag(bag0, cseq, fl0, rec);
    if (false) {
      return r.err(e);
    }
    if (false) {
      const ps1 = acr_tls_sansio_core__fragPiecePush(ps0, frag);
      const fl1 = al_wrap((fl0 + al_len(frag)));
      const nseq = al_wrap((cseq + 1n));
      if ((fl1 < 4n)) {
        return r.ok(cons(acr_tls_sansio_core__ctxWithFrags(ctx, nseq, ps1, fl1), r.none()));
      } else {
        const mlen = acr_tls_sansio_core__fragPeekMlen(ps1);
        if ((mlen > acr_tls_sansio_core__maxHsFrag())) {
          return r.err("ERR_SIZE");
        } else if ((fl1 < mlen)) {
          return r.ok(cons(acr_tls_sansio_core__ctxWithFrags(ctx, nseq, ps1, fl1), r.none()));
        } else {
          const blob = acr_tls_sansio_core__sansiocorectxHsState(ctx);
          const hs0 = acr_tls_sansio_core__decodeHsState(al_sub(blob, 34n, al_len(blob)));
          if ((hs0 === null)) {
            return r.err("ERR_STATE");
          } else {
            const __xar_m_2 = acr_tls_sansio_core__drainEncHsMsgs(ctx, cfg, cred, bag0, acr_tls_sansio_core__makeHsstate(
  acr_tls_sansio_core__hsstateStage(hs0),
  acr_tls_sansio_core__hsstateKexHybrid(hs0),
  nseq,
  acr_tls_sansio_core__hsstateWrappedSec(hs0),
  acr_tls_sansio_core__hsstateTranscript(hs0),
  ps1,
  fl1,
  acr_tls_sansio_core__hsstateAlpn(hs0),
  acr_tls_sansio_core__hsstateCertDers(hs0),
  acr_tls_sansio_core__hsstateCvPubkey(hs0),
  acr_tls_sansio_core__hsstateCrCtx(hs0)
), tq, loMs, hiMs, outCap);
            if (false) {
              return r.err(e);
            }
            if (false) {
              return r.ok(cons(ctx, r.some(pr)));
            }
            return null;
          }
        }
      }
    }
    return null;
  }
}

/** True iff rec is the 6-byte RFC 8446 Section D.4 middlebox ChangeCipherSpec dummy record. */
// local
/** @param {string} rec @returns {boolean} */
function acr_tls_sansio_core__ccsRecordP(rec) {
  return (
    al_bool((al_len(rec) === 6n)) &&
    (
      al_bool((al_at(rec, 0n) === 20n)) &&
      (
        al_bool((al_at(rec, 1n) === 3n)) &&
        (
          al_bool((al_at(rec, 2n) === 3n)) &&
          (
            al_bool((al_at(rec, 3n) === 0n)) &&
            (al_bool((al_at(rec, 4n) === 1n)) && al_bool((al_at(rec, 5n) === 1n)))
          )
        )
      )
    )
  );
}

/** Finalize a terminal SansIoStep returned by drain-enc-hs-msgs, rejecting trailing bytes on Done/Ok fail-closed. */
// local
/** @param {AcrTlsSansioCore__SansIoStep} step @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {([AcrTlsSansioCore__SlotBag, AcrTlsSansioCore__HsState] | null)} dec @param {AcrTlsSansioCore__SlotBag} bag0 @param {(AcrTlsSansioCore__HsState | null)} hs0 @param {bigint} cid @param {bigint} end @param {bigint} n @param {string} outAcc @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__finishEncStep(step, ctx, dec, bag0, hs0, cid, end, n, outAcc) {
  const __xar_m = step;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepDone")) {
    const ctxRdy = __xar_m.ctx;
    const cfin = __xar_m.outBytes;
    const pinfo = __xar_m.peer;
    if (((end === n) && (al_len(outAcc) === 0n))) {
      return AcrTlsSansioCore__SansStepDone(ctxRdy, cfin, pinfo);
    } else {
      return acr_tls_sansio_core__failStep(ctxRdy, "ERR_NET_PROTO");
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepRetry")) {
    const code = __xar_m.code;
    return AcrTlsSansioCore__SansStepRetry(
      (((dec === null) || (hs0 === null)) ? ctx : acr_tls_sansio_core__ctxWithHs(ctx, bag0, hs0)),
      code
    );
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepFatal")) {
    const code = __xar_m.code;
    return acr_tls_sansio_core__failStep(ctx, code);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepOk")) {
    const ctx1 = __xar_m.ctx;
    const out1 = __xar_m.outBytes;
    if ((end === n)) {
      return AcrTlsSansioCore__SansStepOk(ctx1, out1, AcrTlsSansioCore__SansEvNone());
    } else {
      return acr_tls_sansio_core__failStep(ctx1, "ERR_NET_PROTO");
    }
  }
  return null;
}

/**
 * Loop over one or more concatenated 5-byte-framed handshake records, retaining structured fragments across
 * both batched records and single-record provider calls with zero per-record closure or hs-state re-encoding.
 */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {string} buf @param {bigint} off @param {string} outAcc @param {([AcrTlsSansioCore__SlotBag, AcrTlsSansioCore__HsState] | null)} dec @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__onHsRecordsLoop(ctx, cfg, cred, buf, off, outAcc, dec, tq, loMs, hiMs, outCap) {
  const n = al_len(buf);
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  if ((off === n)) {
    return AcrTlsSansioCore__SansStepOk(
      ((dec === null) ? ctx : acr_tls_sansio_core__ctxWithHs(ctx, head(dec), tail(dec))),
      outAcc,
      AcrTlsSansioCore__SansEvNone()
    );
  } else if ((al_wrap((off + 5n)) > n)) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
  } else {
    const plen = tc.u16BeAt(buf, al_wrap((off + 3n)));
    const end = al_wrap((al_wrap((off + 5n)) + plen));
    if (((plen > acr_tls_sansio_core__maxCiphertext()) || (end > n))) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
    } else if ((al_truthy(acr_tls_sansio_core__sansiocorectxWiped(ctx)) ||
      (acr_tls_sansio_core__sansiocorectxEpoch(ctx) > 0n) ||
      (acr_tls_sansio_core__sansiocorectxSlotHandle(ctx) <= 0n))) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
    } else {
      const rec = al_sub(buf, off, end);
      if (((al_len(outAcc) > 0n) && (!al_truthy(acr_tls_sansio_core__ccsRecordP(rec))))) {
        return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
      } else if (al_truthy(acr_tls_sansio_core__ccsRecordP(rec))) {
        if (((dec === null) && (!al_truthy(acr_tls_sansio_core__ctxFragsValidP(ctx))))) {
          return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
        } else {
          return acr_tls_sansio_core__onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, dec, tq, loMs, hiMs, outCap);
        }
      } else {
        const hsBlob = acr_tls_sansio_core__sansiocorectxHsState(ctx);
        const bagF = ((dec === null) ? acr_tls_sansio_core__decodeSlotBag(hsBlob, 72n) : null);
        const bseq = ((bagF === null) ? -1n : acr_tls_sansio_core__encHsFastSeq(hsBlob));
        const cseq = acr_tls_sansio_core__sansiocorectxRxSeq(ctx);
        if (((dec === null) && (!(bagF === null)) && (bseq >= 0n) && (cseq >= bseq))) {
          const __xar_m = acr_tls_sansio_core__stepEncHsFast(ctx, cfg, cred, bagF, cseq, acr_tls_sansio_core__sansiocorectxHsFragPieces(ctx), acr_tls_sansio_core__sansiocorectxHsFragLen(ctx), rec, tq, loMs, hiMs, outCap);
          if (false) {
            acr_tls_sansio_core__wipeSlotBagBang(bagF);
            return acr_tls_sansio_core__failStep(ctx, e);
          }
          if (false) {
            const __xar_m_2 = tail(fr);
            if (false) {
              return acr_tls_sansio_core__onHsRecordsLoop(head(fr), cfg, cred, buf, end, outAcc, null, tq, loMs, hiMs, outCap);
            }
            if (false) {
              const __xar_m_3 = tail(pr);
              if (false) {
                return acr_tls_sansio_core__onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, cons(bagF, head(pr)), tq, loMs, hiMs, outCap);
              }
              if (false) {
                return acr_tls_sansio_core__finishEncStep(step, ctx, null, bagF, null, cid, end, n, outAcc);
              }
              return null;
            }
            return null;
          }
          return null;
        } else {
          const cur = ((dec === null) ? acr_tls_sansio_core__decodeCtxHs(ctx) : dec);
          if ((cur === null)) {
            return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
          } else {
            const bag0 = head(cur);
            const hs = tail(cur);
            if (((acr_tls_sansio_core__hsstateStage(hs) === acr_tls_sansio_core__sansioStageChSent()) ||
              (acr_tls_sansio_core__hsstateStage(hs) === acr_tls_sansio_core__sansioStageHrrSent()))) {
              const __xar_m = acr_tls_sansio_core__stepServerHello(ctx, cfg, bag0, hs, rec, outCap);
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepOk")) {
                const ctx1 = __xar_m.ctx;
                const out1 = __xar_m.outBytes;
                return acr_tls_sansio_core__onHsRecordsLoop(ctx1, cfg, cred, buf, end, ((al_len(out1) === 0n) ? outAcc : (outAcc + out1)), null, tq, loMs, hiMs, outCap);
              }
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepDone")) {
                const ctxRdy = __xar_m.ctx;
                return acr_tls_sansio_core__failStep(ctxRdy, "ERR_NET_PROTO");
              }
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepRetry")) {
                const ctxR = __xar_m.ctx;
                const code = __xar_m.code;
                return AcrTlsSansioCore__SansStepRetry(ctxR, code);
              }
              if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepFatal")) {
                const fid = __xar_m.ctxId;
                const code = __xar_m.code;
                return AcrTlsSansioCore__SansStepFatal(fid, code);
              }
              return null;
            } else {
              const __xar_m = acr_tls_sansio_core__stepEncHsRecord(ctx, cfg, cred, bag0, hs, rec, tq, loMs, hiMs, outCap);
              if (false) {
                acr_tls_sansio_core__wipeSlotBagBang(bag0);
                return acr_tls_sansio_core__failStep(ctx, e);
              }
              if (false) {
                const __xar_m_2 = tail(pr);
                if (false) {
                  return acr_tls_sansio_core__onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, cons(bag0, head(pr)), tq, loMs, hiMs, outCap);
                }
                if (false) {
                  return acr_tls_sansio_core__finishEncStep(step, ctx, dec, bag0, hs, cid, end, n, outAcc);
                }
                return null;
              }
              return null;
            }
          }
        }
      }
    }
  }
}

/** Advance the sans-I/O TLS 1.3 handshake with optional mTLS client credential (handles HRR and CertificateRequest). */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {(AcrTlsSansioCore__SansIoClientCred | null)} cred @param {string} recBytes @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioOnHsRecordMtls(ctx, cfg, cred, recBytes, tq, loMs, hiMs, outCap) {
  if ((al_len(recBytes) <= 0n)) {
    acr_tls_sansio_core__sansioWipeCtxSlotsBang(ctx);
    return AcrTlsSansioCore__SansStepFatal(acr_tls_sansio_core__sansiocorectxCtxId(ctx), "ERR_NET_PROTO");
  } else {
    const multi = (
      al_bool((al_len(recBytes) >= 5n)) &&
      al_bool((al_wrap((5n + tc.u16BeAt(recBytes, 3n))) < al_len(recBytes)))
    );
    const minCap = (
      (cred === null)
        ? 352n
        : al_wrap((432n + al_len(acr_tls_sansio_core__sansioclientcredCertDer(cred))))
    );
    if ((al_truthy(multi) && (outCap < minCap))) {
      return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
    } else {
      return acr_tls_sansio_core__onHsRecordsLoop(ctx, cfg, cred, recBytes, 0n, "", null, tq, loMs, hiMs, outCap);
    }
  }
}

/** Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight). */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {AcrTlsSansioCore__SansIoCfg} cfg @param {string} recBytes @param {bigint} tq @param {bigint} loMs @param {bigint} hiMs @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioOnHsRecord(ctx, cfg, recBytes, tq, loMs, hiMs, outCap) {
  return acr_tls_sansio_core__sansioOnHsRecordMtls(ctx, cfg, null, recBytes, tq, loMs, hiMs, outCap);
}

/** Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body. */
// local
/** @param {string} body @param {bigint} off @param {bigint} n @param {bigint} cnt @returns {boolean} */
function acr_tls_sansio_core__validNstLoop(body, off, n, cnt) {
  if ((off === n)) {
    return al_bool((cnt > 0n));
  } else if (((cnt >= 8n) || (al_wrap((off + 17n)) > n) || (!(al_at(body, off) === 4n)))) {
    return null;
  } else {
    const mlen = al_wrap((4n + tc.u24BeAt(body, al_wrap((off + 1n)))));
    const end = al_wrap((off + mlen));
    if (((mlen < 17n) || (end > n))) {
      return null;
    } else {
      const msg = al_sub(body, off, end);
      const tOff = al_wrap((13n + al_at(msg, 12n)));
      if ((al_wrap((tOff + 2n)) > mlen)) {
        return null;
      } else {
        const tlen = tc.u16BeAt(msg, tOff);
        if (((tlen <= 0n) ||
          (acr_tls_sansio_core__parseExtsExact(msg, al_wrap((al_wrap((tOff + 2n)) + tlen))) === null))) {
          return null;
        } else {
          return acr_tls_sansio_core__validNstLoop(body, end, n, al_wrap((cnt + 1n)));
        }
      }
    }
  }
}

/** True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly). */
// local
/** @param {string} body @returns {boolean} */
function acr_tls_sansio_core__validNstP(body) {
  return acr_tls_sansio_core__validNstLoop(body, 0n, al_len(body), 0n);
}

/**
 * Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
 * Uses cached epoch RX key/IV/AES-GCM schedule with zero-copy in-place RFC 8446 §5.4 padding strip inside
 * secret-slot-tls13-open; advances rx-seq (or rotates RX half on KeyUpdate); wipes on fatal error/alert.
 */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} recBytes @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioOpenApp(ctx, recBytes, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const pairSl = acr_tls_sansio_core__sansiocorectxSlotHandle(ctx);
  const stag = acr_tls_sansio_core__readySlotStag(ctx);
  if ((stag <= 0n)) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
  } else if (((acr_tls_sansio_core__sansiocorectxRxSeq(ctx) < 0n) ||
    (acr_tls_sansio_core__sansiocorectxRxSeq(ctx) >= acr_tls_sansio_core__sansiocorectxAeadLimit(ctx)))) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_LIMIT");
  } else if (((al_len(recBytes) < 22n) ||
    (!(al_at(recBytes, 0n) === 23n)) ||
    (!(al_at(recBytes, 1n) === 3n)) ||
    (!(al_at(recBytes, 2n) === 3n)) ||
    (!(al_wrap((5n + tc.u16BeAt(recBytes, 3n))) === al_len(recBytes))) ||
    (tc.u16BeAt(recBytes, 3n) > acr_tls_sansio_core__maxCiphertext()))) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
  } else {
    const sp = secretSlotTls13Open(stag, pairSl, acr_tls_sansio_core__sansiocorectxRxSeq(ctx), recBytes);
    if ((sp === null)) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_TLS_BAD_RECORD_MAC");
    } else {
      const ict = head(sp);
      const body = tail(sp);
      if ((ict === 0n)) {
        return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
      } else {
        const ctxNext = acr_tls_sansio_core__makeSansiocorectx(
          cid,
          acr_tls_sansio_core__sansiocorectxEpoch(ctx),
          acr_tls_sansio_core__sansiocorectxTxSeq(ctx),
          al_wrap((acr_tls_sansio_core__sansiocorectxRxSeq(ctx) + 1n)),
          acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
          acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
          null,
          pairSl,
          "",
          null,
          0n
        );
        if ((ict === 23n)) {
          if ((al_len(body) > acr_tls_sansio_core__maxPlaintext())) {
            return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
          } else if ((al_len(body) > outCap)) {
            return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
          } else {
            return AcrTlsSansioCore__SansStepOk(ctxNext, body, AcrTlsSansioCore__SansEvPlaintext(body));
          }
        } else if ((ict === 21n)) {
          if ((!(al_len(body) === 2n))) {
            return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
          } else {
            const lvl = al_at(body, 0n);
            const desc = al_at(body, 1n);
            if ((!((lvl === 1n) || (lvl === 2n)))) {
              return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
            } else if ((desc === 0n)) {
              return AcrTlsSansioCore__SansStepOk(ctxNext, "", AcrTlsSansioCore__SansEvCloseNotify());
            } else if (((lvl === 1n) && (desc === 90n))) {
              return AcrTlsSansioCore__SansStepOk(ctxNext, "", AcrTlsSansioCore__SansEvNone());
            } else {
              const ctxW = acr_tls_sansio_core__sansioScrubCtxBang(ctxNext);
              return AcrTlsSansioCore__SansStepOk(ctxW, "", AcrTlsSansioCore__SansEvFatalAlert(desc));
            }
          }
        } else if ((ict === 22n)) {
          if (((al_len(body) === 5n) &&
            (al_at(body, 0n) === 24n) &&
            (tc.u24BeAt(body, 1n) === 1n) &&
            (al_at(body, 4n) <= 1n))) {
            const req = al_bool((al_at(body, 4n) === 1n));
            const cipher = acr_tls_sansio_core__ctagToCipher(stag);
            const hl = tc.tlsCipherHashLen(cipher);
            const halg = acr_tls_sansio_core__cipherToHalg(cipher);
            const txSec = secretSlotSlice(pairSl, 0n, hl);
            const rxSec = secretSlotSlice(pairSl, hl, hl);
            const nrxSec = (
              (rxSec > 0n)
                ? secretSlotHkdfExpand(halg, rxSec, acr_tls_sansio_core__sansioHkdfLabel(hl, "traffic upd", ""), hl)
                : 0n
            );
            const newPair = (((txSec > 0n) && (nrxSec > 0n)) ? secretSlotConcat(txSec, nrxSec) : 0n);
            const _w = pqc.tlsSlotWipeAllBang(txSec, rxSec, nrxSec, 0n);
            if ((newPair <= 0n)) {
              return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
            } else {
              secretSlotWipeBang(pairSl);
              const ctxKu = acr_tls_sansio_core__makeSansiocorectx(
                cid,
                al_wrap((acr_tls_sansio_core__sansiocorectxEpoch(ctx) + 1n)),
                acr_tls_sansio_core__sansiocorectxTxSeq(ctx),
                0n,
                acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
                acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
                null,
                newPair,
                "",
                null,
                0n
              );
              return AcrTlsSansioCore__SansStepOk(ctxKu, "", AcrTlsSansioCore__SansEvKeyUpdate(req));
            }
          } else if (al_truthy(acr_tls_sansio_core__validNstP(body))) {
            return AcrTlsSansioCore__SansStepOk(ctxNext, "", AcrTlsSansioCore__SansEvNone());
          } else {
            return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
          }
        } else {
          return acr_tls_sansio_core__failStep(ctx, "ERR_NET_PROTO");
        }
      }
    }
  }
}

/** Seal an inner plaintext with content type ict using cached TX key/IV/AES-GCM schedule for pair-slot at tx-seq. */
// local
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {bigint} ict @param {string} body @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sealInnerRecord(ctx, ict, body, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const pairSl = acr_tls_sansio_core__sansiocorectxSlotHandle(ctx);
  const need = al_wrap((22n + al_len(body)));
  if ((al_truthy(acr_tls_sansio_core__sansiocorectxWiped(ctx)) || (pairSl <= 0n))) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
  } else if ((acr_tls_sansio_core__sansiocorectxEpoch(ctx) < 1n)) {
    return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_STATE");
  } else {
    const stag = acr_tls_sansio_core__readySlotStag(ctx);
    if ((stag <= 0n)) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
    } else if (((acr_tls_sansio_core__sansiocorectxTxSeq(ctx) < 0n) ||
      (acr_tls_sansio_core__sansiocorectxTxSeq(ctx) >= acr_tls_sansio_core__sansiocorectxAeadLimit(ctx)))) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_LIMIT");
    } else if ((al_len(body) > acr_tls_sansio_core__maxPlaintext())) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_SIZE");
    } else if ((outCap < need)) {
      return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
    } else {
      const wire = secretSlotTls13Seal(stag, pairSl, acr_tls_sansio_core__sansiocorectxTxSeq(ctx), ict, body);
      if ((!(al_len(wire) === need))) {
        return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
      } else {
        return AcrTlsSansioCore__SansStepOk(
          acr_tls_sansio_core__makeSansiocorectx(
            cid,
            acr_tls_sansio_core__sansiocorectxEpoch(ctx),
            al_wrap((acr_tls_sansio_core__sansiocorectxTxSeq(ctx) + 1n)),
            acr_tls_sansio_core__sansiocorectxRxSeq(ctx),
            acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
            acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
            null,
            pairSl,
            "",
            null,
            0n
          ),
          wire,
          AcrTlsSansioCore__SansEvNone()
        );
      }
    }
  }
}

/** Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap. */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {string} pt @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioSealApp(ctx, pt, outCap) {
  return acr_tls_sansio_core__sealInnerRecord(ctx, 23n, pt, outCap);
}

/** Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing. */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {boolean} updateReq @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioSealKeyUpdate(ctx, updateReq, outCap) {
  const cid = acr_tls_sansio_core__sansiocorectxCtxId(ctx);
  const pairSl = acr_tls_sansio_core__sansiocorectxSlotHandle(ctx);
  const kuBody = acr_tls_sansio_core__hsMsg(24n, bytesByte((al_truthy(updateReq) ? 1n : 0n)));
  if ((!al_truthy(acr_tls_sansio_core__sansioCtxSlotsLiveP(ctx)))) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
  } else if ((outCap < 27n)) {
    return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE");
  } else {
    const __xar_m = acr_tls_sansio_core__sealInnerRecord(ctx, 22n, kuBody, outCap);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepOk")) {
      const wire = __xar_m.outBytes;
      const cipher = acr_tls_sansio_core__readySlotCipher(acr_tls_sansio_core__sansiocorectxSuiteId(ctx), secretSlotLen(pairSl));
      const hl = tc.tlsCipherHashLen(cipher);
      const halg = acr_tls_sansio_core__cipherToHalg(cipher);
      const txSec = secretSlotSlice(pairSl, 0n, hl);
      const rxSec = secretSlotSlice(pairSl, hl, hl);
      const ntxSec = (
        (txSec > 0n)
          ? secretSlotHkdfExpand(halg, txSec, acr_tls_sansio_core__sansioHkdfLabel(hl, "traffic upd", ""), hl)
          : 0n
      );
      const newPair = (((ntxSec > 0n) && (rxSec > 0n)) ? secretSlotConcat(ntxSec, rxSec) : 0n);
      const _w = pqc.tlsSlotWipeAllBang(txSec, rxSec, ntxSec, 0n);
      if ((newPair <= 0n)) {
        return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
      } else {
        secretSlotWipeBang(pairSl);
        return AcrTlsSansioCore__SansStepOk(
          acr_tls_sansio_core__makeSansiocorectx(
            cid,
            al_wrap((acr_tls_sansio_core__sansiocorectxEpoch(ctx) + 1n)),
            0n,
            acr_tls_sansio_core__sansiocorectxRxSeq(ctx),
            acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
            acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
            null,
            newPair,
            "",
            null,
            0n
          ),
          wire,
          AcrTlsSansioCore__SansEvNone()
        );
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepRetry")) {
      const ctxR = __xar_m.ctx;
      const code = __xar_m.code;
      return AcrTlsSansioCore__SansStepRetry(ctxR, code);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepFatal")) {
      const fid = __xar_m.ctxId;
      const code = __xar_m.code;
      return AcrTlsSansioCore__SansStepFatal(fid, code);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrTlsSansioCore__SansStepDone")) {
      return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
    }
    return null;
  }
}

/** Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key. */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @param {bigint} outCap @returns {AcrTlsSansioCore__SansIoStep} */
function acr_tls_sansio_core__sansioSealCloseNotify(ctx, outCap) {
  if ((!al_truthy(acr_tls_sansio_core__sansioCtxSlotsLiveP(ctx)))) {
    return acr_tls_sansio_core__failStep(ctx, "ERR_STATE");
  } else {
    return acr_tls_sansio_core__sealInnerRecord(ctx, 21n, (bytesByte(1n) + bytesByte(0n)), outCap);
  }
}

/** Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx. */
/** @param {AcrTlsSansioCore__SansIoCoreCtx} ctx @returns {AcrTlsSansioCore__SansIoCoreCtx} */
function acr_tls_sansio_core__sansioScrubCtxBang(ctx) {
  const _w = acr_tls_sansio_core__sansioWipeCtxSlotsBang(ctx);
  return acr_tls_sansio_core__makeSansiocorectx(
    acr_tls_sansio_core__sansiocorectxCtxId(ctx),
    acr_tls_sansio_core__sansiocorectxEpoch(ctx),
    acr_tls_sansio_core__sansiocorectxTxSeq(ctx),
    acr_tls_sansio_core__sansiocorectxRxSeq(ctx),
    acr_tls_sansio_core__sansiocorectxAeadLimit(ctx),
    acr_tls_sansio_core__sansiocorectxSuiteId(ctx),
    true,
    0n,
    "",
    null,
    0n
  );
}

/** Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share). */
// local
/** @param {string} shRand @param {bigint} cipher @param {bigint} grp @param {string} share @returns {string} */
function acr_tls_sansio_core__buildServerHelloMsg(shRand, cipher, grp, share) {
  const exts = (acr_tls_sansio_core__tlsExt(43n, (bytesByte(3n) + bytesByte(4n))) + acr_tls_sansio_core__tlsExt(51n, acr_tls_sansio_core__encodeKeyShareEntry(grp, share)));
  const sb = strbufNew(al_wrap((48n + al_len(exts)))); // !unique
  const sb_2 = strbufPushByteBang(strbufPushByteBang(sb, 3n), 3n); // !unique
  const sb_3 = strbufPushByteBang(strbufPushStrBang(sb_2, shRand), 0n); // !unique
  const sb_4 = strbufPushByteBang(acr_tls_sansio_core__pushU16Be(sb_3, cipher), 0n); // !unique
  const sb_5 = strbufPushStrBang(acr_tls_sansio_core__pushU16Be(sb_4, al_len(exts)), exts); // !unique
  return acr_tls_sansio_core__hsMsg(2n, strbufToStr(sb_5));
}

/** Build an RFC 8446 Certificate handshake message from DER cert list. */
// local
/** @param {readonly string[]} ders @param {Strbuf} sb @unique sb: !strbuf @returns {string} */
function acr_tls_sansio_core__buildCertEntriesLoop(ders, sb) {
  if ((ders === null)) {
    return strbufToStr(sb);
  } else {
    const d = head(ders);
    const s1 = acr_tls_sansio_core__pushU16Be(strbufPushStrBang(acr_tls_sansio_core__pushU24Be(sb, al_len(d)), d), 0n); // !unique
    return acr_tls_sansio_core__buildCertEntriesLoop(tail(ders), s1);
  }
}

/** Encode an RFC 8446 Certificate handshake message with empty context. */
// local
/** @param {readonly string[]} ders @returns {string} */
function acr_tls_sansio_core__buildCertMsg(ders) {
  const entries = acr_tls_sansio_core__buildCertEntriesLoop(ders, strbufNew(256n));
  const sb = strbufPushStrBang(
    acr_tls_sansio_core__pushU24Be(strbufPushByteBang(strbufNew(al_wrap((4n + al_len(entries)))), 0n), al_len(entries)),
    entries
  ); // !unique
  return acr_tls_sansio_core__hsMsg(11n, strbufToStr(sb));
}

/** Parse ClientHello record header & first key_share entry with full bounds checks. */
// local
/** @param {string} chRec @returns {r.Result<[string, bigint, string], string>} */
function acr_tls_sansio_core__extractChFirstKex(chRec) {
  if (((al_len(chRec) < 50n) ||
    (!(al_at(chRec, 0n) === 22n)) ||
    (!(al_wrap((5n + tc.u16BeAt(chRec, 3n))) === al_len(chRec))))) {
    return r.err("ERR_NET_PROTO");
  } else {
    const chMsg = al_sub(chRec, 5n, al_len(chRec));
    const clen = al_len(chMsg);
    if (((clen < 42n) ||
      (!(al_at(chMsg, 0n) === 1n)) ||
      (!(al_wrap((4n + tc.u24BeAt(chMsg, 1n))) === clen)))) {
      return r.err("ERR_NET_PROTO");
    } else {
      const csOff = al_wrap((39n + al_at(chMsg, 38n)));
      if ((al_wrap((csOff + 2n)) > clen)) {
        return r.err("ERR_NET_PROTO");
      } else {
        const compOff = al_wrap((al_wrap((csOff + 2n)) + tc.u16BeAt(chMsg, csOff)));
        if ((al_wrap((compOff + 1n)) > clen)) {
          return r.err("ERR_NET_PROTO");
        } else {
          const extOff = al_wrap((al_wrap((compOff + 1n)) + al_at(chMsg, compOff)));
          if ((extOff > clen)) {
            return r.err("ERR_NET_PROTO");
          } else {
            const exts = acr_tls_sansio_core__parseExtsExact(chMsg, extOff);
            if (((exts === null) || (!exts.has(51n)))) {
              return r.err("ERR_NET_PROTO");
            } else {
              const ks = (exts.get(51n) ?? null);
              if ((al_len(ks) < 6n)) {
                return r.err("ERR_NET_PROTO");
              } else {
                const grp = tc.u16BeAt(ks, 2n);
                const klen = tc.u16BeAt(ks, 4n);
                if (((klen <= 0n) || (al_wrap((6n + klen)) > al_len(ks)))) {
                  return r.err("ERR_NET_PROTO");
                } else {
                  return r.ok([chMsg, grp, al_sub(ks, 6n, al_wrap((6n + klen)))]);
                }
              }
            }
          }
        }
      }
    }
  }
}

/**
 * Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
 * answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
 */
/** @param {string} chRec @param {bigint} cipher @param {string} alpn @param {readonly string[]} certDers @param {string} ed25519Seed32 @param {string} srvSeed32 @returns {r.Result<[string, [string, string]], string>} */
function acr_tls_sansio_core__sansioBuildServerFlight(chRec, cipher, alpn, certDers, ed25519Seed32, srvSeed32) {
  if (((!(al_len(ed25519Seed32) === 32n)) || (!(al_len(srvSeed32) === 32n)) || (certDers === null))) {
    return r.err("ERR_ARG");
  } else {
    const __xar_m = acr_tls_sansio_core__extractChFirstKex(chRec);
    if (false) {
      return r.err(e);
    }
    if (false) {
      const chMsg = al_at(parsed, 0n);
      const grp = al_at(parsed, 1n);
      const cShare = al_at(parsed, 2n);
      const shRand = tc.hkdfExpandLabelH(32n, srvSeed32, "srv sh rand", "", 32n);
      const sxSk = tc.hkdfExpandLabelH(32n, srvSeed32, "srv x25519 sk", "", 32n);
      const mlM = tc.hkdfExpandLabelH(32n, srvSeed32, "srv mlkem m", "", 32n);
      const kexR = (
        (grp === acr_tls_sansio_core__grpX25519Mlkem768())
          ? (() => {
            const __xar_m_2 = kem.x25519Mlkem768ServerEncaps(cShare, mlM, sxSk);
            if (false) {
              return r.err(e);
            }
            if (false) {
              return r.ok(cons(kem.kemencCt(enc), kem.kemencSs(enc)));
            }
            return null;
          })()
          : (() => {
            const __xar_m_2 = c.x25519Base(sxSk);
            if (false) {
              return r.err(e);
            }
            if (false) {
              const __xar_m_3 = c.x25519(sxSk, cShare);
              if (false) {
                return r.err(e);
              }
              if (false) {
                return r.ok(cons(spub, sh));
              }
              return null;
            }
            return null;
          })()
      );
      const __xar_m_2 = kexR;
      if (false) {
        return r.err("ERR_STATE");
      }
      if (false) {
        const sShare = head(kpr);
        const shared = tail(kpr);
        const shMsg = acr_tls_sansio_core__buildServerHelloMsg(shRand, cipher, grp, sShare);
        const hl = tc.tlsCipherHashLen(cipher);
        const z = tc.zeroBytes(hl);
        const emptyH = tc.tlsHash(hl, "");
        const early = tc.hkdfExtractH(hl, z, z);
        const dEarly = tc.hkdfExpandLabelH(hl, early, "derived", emptyH, hl);
        const hsSec = tc.hkdfExtractH(hl, dEarly, shared);
        const trSh = (chMsg + shMsg);
        const thSh = tc.tlsHash(hl, trSh);
        const sHs = tc.hkdfExpandLabelH(hl, hsSec, "s hs traffic", thSh, hl);
        const master = tc.hkdfExtractH(hl, tc.hkdfExpandLabelH(hl, hsSec, "derived", emptyH, hl), z);
        const eeExts = acr_tls_sansio_core__buildAlpnExt(alpn);
        const eeMsg = acr_tls_sansio_core__hsMsg(8n, (tc.bytesU16Be(al_len(eeExts)) + eeExts));
        const certMsg = acr_tls_sansio_core__buildCertMsg(certDers);
        const trCert = (trSh + (eeMsg + certMsg));
        const thCert = tc.tlsHash(hl, trCert);
        const cvInput = ("                                                                " + ("TLS 1.3, server CertificateVerify" + (bytesByte(0n) + thCert)));
        const __xar_m_3 = c.ed25519Sign(ed25519Seed32, cvInput);
        if (false) {
          return r.err("ERR_STATE");
        }
        if (false) {
          const cvMsg = acr_tls_sansio_core__hsMsg(15n, (tc.bytesU16Be(2055n) + (tc.bytesU16Be(al_len(cvSig)) + cvSig)));
          const trCv = (trCert + cvMsg);
          const thCv = tc.tlsHash(hl, trCv);
          const sfk = tc.hkdfExpandLabelH(hl, sHs, "finished", "", hl);
          const sfinMsg = acr_tls_sansio_core__hsMsg(20n, tc.tlsHmac(hl, sfk, thCv));
          const thSf = tc.tlsHash(hl, (trCv + sfinMsg));
          const sAp = tc.hkdfExpandLabelH(hl, master, "s ap traffic", thSf, hl);
          const cAp = tc.hkdfExpandLabelH(hl, master, "c ap traffic", thSf, hl);
          const inner = (eeMsg + (certMsg + (cvMsg + (sfinMsg + bytesByte(22n)))));
          const skeySl = pqc.tlsSlotFromKey(tc.tlsTrafficKey(cipher, sHs));
          const siv = tc.tlsTrafficIv(cipher, sHs);
          const aad = (bytesByte(23n) + (bytesByte(3n) + (bytesByte(3n) + tc.bytesU16Be(al_wrap((al_len(inner) + 16n))))));
          if (((skeySl <= 0n) || (!(al_len(siv) === 12n)))) {
            if ((skeySl > 0n)) {
              secretSlotWipeBang(skeySl);
            }
            return r.err("ERR_STATE");
          } else {
            const ct = pqc.tlsSlotSeal(cipher, skeySl, acr_tls_sansio_core__sansioTlsNonce(siv, 0n), aad, inner);
            const _w = secretSlotWipeBang(skeySl);
            if ((!(al_len(ct) === al_wrap((al_len(inner) + 16n))))) {
              return r.err("ERR_STATE");
            } else {
              return r.ok(cons((acr_tls_sansio_core__sansioBuildRecord(22n, 3n, shMsg) + (aad + ct)), cons(sAp, cAp)));
            }
          }
        }
        return null;
      }
      return null;
    }
    return null;
  }
}

/**
 * Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
 * os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
 * Returns (self-test-pin32 . self-test-flight-wire).
 */
/** @returns {[string, string]} */
function acr_tls_sansio_core__sansioSelfTestFixture() {
  const srvEdSeed = ("SelftestEd25519K" + "eySeed0123456789");
  const srvKexSeed = ("SelftestKexSeed!" + "9876543210fedcba");
  const cliSeed32 = ("0123456789abcdef" + "fedcba9876543210");
  const edPub = (() => {
    const __xar_m = c.ed25519PublicKey(srvEdSeed);
    if (false) {
      return p;
    }
    if (false) {
      return "";
    }
    return null;
  })();
  const spec = x509.makeCertbuildspec(
    1n,
    [cons("CN", "selftest.lan")],
    [cons("CN", "selftest.lan")],
    1700000000n,
    1700000500n,
    null,
    null,
    0n,
    xext.kuDigitalSignature(),
    [xext.oidEkuServerAuth()],
    ["selftest.lan"],
    null,
    null,
    null,
    null,
    null,
    null,
    null
  );
  const certDer = (() => {
    const __xar_m = x509.x509BuildSelfSigned(spec, x509.prived25519(srvEdSeed, edPub));
    if (false) {
      return d;
    }
    if (false) {
      return "";
    }
    return null;
  })();
  const pin32 = (() => {
    const __xar_m = acr_tls_sansio_core__sansioX509PubkeyPin(xext.pked25519(edPub));
    if (false) {
      return p;
    }
    if (false) {
      return "";
    }
    return null;
  })();
  const cfg = acr_tls_sansio_core__makeSansiocfg(3n, 1n, "selftest.lan", "http/1.1", null, [pin32], 100n);
  const __xar_m = acr_tls_sansio_core__sansioInitCh(cfg, cliSeed32, 4096n);
  if (false) {
    return cons("", "");
  }
  if (false) {
    const _w = acr_tls_sansio_core__sansioScrubCtxBang(head(initPr));
    const __xar_m_2 = acr_tls_sansio_core__sansioBuildServerFlight(tail(initPr), acr_tls_sansio_core__sansioCsAes128Gcm(), "http/1.1", [certDer], srvEdSeed, srvKexSeed);
    if (false) {
      return cons("", "");
    }
    if (false) {
      return cons(pin32, head(tup));
    }
    return null;
  }
  return null;
}


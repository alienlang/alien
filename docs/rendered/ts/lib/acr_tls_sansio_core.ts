// [Alien pure view (ts) | 146 fns, 10 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_bytes(s: any): any { // UTF-8 bytes of a string; a lone surrogate U+DC80..U+DCFF stands for the raw byte 0x80..0xFF
  const out: number[] = [];
  for (const ch of s) {
    const c = ch.codePointAt(0)!;
    if (c >= 0xDC80 && c <= 0xDCFF) out.push(c - 0xDC00);
    else for (const b of new TextEncoder().encode(ch)) out.push(b);
  }
  return Uint8Array.from(out);
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_at(v: any, i: any): any { // at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
  if (v === null) return null;
  const b = typeof v === "string" ? al_bytes(v) : v; // strings are byte strings (UTF-8)
  const k = i < 0 ? b.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= b.length) throw new Error("Index out of bounds");
  return (b instanceof Uint8Array || b instanceof Int32Array) ? BigInt(b[k]) : b[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_len(v: any): any { // len: nil -> 0n, strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
  if (v === null) return 0n;
  return BigInt(typeof v === "string" ? al_bytes(v).length : (v instanceof Map ? v.size : v.length));
}
function al_sub(s: any, i: any, j: any): any { // sub: byte-string slice. APPROXIMATE: a cut inside a multi-byte character decodes to U+FFFD (JS strings cannot hold raw bytes)
  if (typeof s !== "string") return s.slice(al_idx(i), al_idx(j));
  return new TextDecoder().decode(al_bytes(s).slice(al_idx(i), al_idx(j)));
}
function al_div(a: any, b: any): any { // integers (BigInt): floored division (rounds toward -infinity); f64: true division; mixing is an error
  if (typeof a === "bigint" && typeof b === "bigint") {
    if (b === 0n) throw new Error("division by zero");
    const q = a / b; return (a % b !== 0n && (a < 0n) !== (b < 0n)) ? q - 1n : q;
  }
  if (typeof a === "number" && typeof b === "number") return a / b;
  throw new TypeError("Cannot mix integer and float operands");
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as r from "./result";

import * as tc from "./acr_tls_crypto";

import * as pqc from "./acr_tls_pqc";

import * as c from "./crypto";

import * as kem from "./crypto_mlkem";

import * as x509 from "./x509";

import * as xext from "./x509_ext";

import * as xver from "./x509_verify";

import * as xc from "./x509_crypto";

import * as xpqc from "./x509_pqc";

export namespace acr_tls_sansio_core {
  // export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansio-stage-hrr-sent, sansio-stage-cr-done, sansio-hrr-stage-ok-p, sansio-record-len-ok-p, sansio-strip-inner-ct, sansioclientcred, make-sansioclientcred, sansioclientcred-cert-der, sansioclientcred-ed25519-seed, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansiocorectx-hs-frag-pieces, sansiocorectx-hs-frag-len, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-on-hs-record-mtls, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

  /** IANA TLS 1.3 cipher suite identifiers. */
  export function sansioCsAes128Gcm(): bigint {
    return 4865n;
  }

  /** IANA TLS_AES_256_GCM_SHA384 (0x1302). */
  export function sansioCsAes256Gcm(): bigint {
    return 4866n;
  }

  /** IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303). */
  export function sansioCsChacha20(): bigint {
    return 4867n;
  }

  /** OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305). */
  export function sansioSuiteGcm(): bigint {
    return 1n;
  }

  /** OsNet cipher-suite-id for ChaCha20-Poly1305. */
  export function sansioSuiteChacha(): bigint {
    return 2n;
  }

  /** Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20). */
  export function sansioLimitGcm(): bigint {
    return 8388608n;
  }

  /** Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1). */
  export function sansioLimitChacha(): bigint {
    return 281474976710655n;
  }

  /** Handshake progression stages encoded in hs-state. */
  export function sansioStageChSent(): bigint {
    return 1n;
  }

  /** ServerHello verified; handshake secrets installed in SecretSlots. */
  export function sansioStageShDone(): bigint {
    return 2n;
  }

  /** EncryptedExtensions verified. */
  export function sansioStageEeDone(): bigint {
    return 3n;
  }

  /** Server Certificate message parsed. */
  export function sansioStageCertDone(): bigint {
    return 4n;
  }

  /** Server CertificateVerify signature verified against leaf key. */
  export function sansioStageCvDone(): bigint {
    return 5n;
  }

  /** Handshake complete; application SecretSlots installed. */
  export function sansioStageReady(): bigint {
    return 6n;
  }

  /** HelloRetryRequest processed and ClientHello2 emitted (forbids any second HRR per RFC 8446 Section 4.1.4). */
  export function sansioStageHrrSent(): bigint {
    return 7n;
  }

  /** Server CertificateRequest (mTLS, type 13) received after EncryptedExtensions. */
  export function sansioStageCrDone(): bigint {
    return 8n;
  }

  /** Pure guard (Lean-extracted): HelloRetryRequest is permitted ONLY in stage CH_SENT (single-HRR invariant). */
  export function sansioHrrStageOkP(stage: bigint): boolean {
    return al_bool((stage === sansioStageChSent()));
  }

  /** Pure guard (Lean-extracted): TLS 1.3 outer record length rlen and u16 header length wlen lie within RFC 8446 bounds. */
  export function sansioRecordLenOkP(rlen: bigint, wlen: bigint): boolean {
    return (
      al_bool((rlen >= 22n)) &&
      (
        al_bool((rlen <= 16645n)) &&
        (al_bool((al_wrap((5n + wlen)) === rlen)) && al_bool((wlen <= maxCiphertext())))
      )
    );
  }

  /** Opt-in mTLS client identity (leaf X.509 DER certificate and 32-byte Ed25519 private seed). */
  export interface SansIoClientCred {
    readonly certDer: string;
    readonly ed25519Seed: string;
  }

  /** Hard resource caps aligned with RFC 8446 and os_net_tls_native. */
  // local
  function maxPlaintext(): bigint {
    return 16384n;
  }

  // local
  function maxCiphertext(): bigint {
    return 16640n;
  }

  // local
  function maxTranscript(): bigint {
    return 24576n;
  }

  // local
  function maxHsFrag(): bigint {
    return 16384n;
  }

  // local
  function maxCertChainBytes(): bigint {
    return 12288n;
  }

  // local
  function maxClassicalCerts(): bigint {
    return 4n;
  }

  // local
  function maxPqcCerts(): bigint {
    return 2n;
  }

  /** TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem). */
  // local
  function grpX25519(): bigint {
    return 29n;
  }

  // local
  function grpX25519Mlkem768(): bigint {
    return 4588n;
  }

  /** Client configuration projected from TlsSansIoConfig. */
  export interface SansIoCfg {
    readonly tlsMode: bigint;
    readonly kexPolicy: bigint;
    readonly sni: string;
    readonly alpn: string;
    readonly caDers: readonly string[];
    readonly pins: readonly string[];
    readonly txRecordLimit: bigint;
  }

  /** Authenticated server certificate and session facts produced on HANDSHAKE_DONE. */
  export interface SansIoPeerInfo {
    readonly leafPubkey: string;
    readonly certVerifyPubkey: string;
    readonly sanDns: readonly string[];
    readonly sanIp: readonly string[];
    readonly sanOk: boolean;
    readonly chainOk: boolean;
    readonly pinOk: boolean;
    readonly kexHybrid: boolean;
    readonly alpn: string;
    readonly notBeforeMs: bigint;
    readonly notAfterMs: bigint;
    readonly certCount: bigint;
    readonly certChainBytes: bigint;
    readonly certBounds: readonly [bigint, bigint][];
    readonly aeadLimit: bigint;
  }

  /** Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state + structured HS fragments. */
  export interface SansIoCoreCtx {
    readonly ctxId: bigint;
    readonly epoch: bigint;
    readonly txSeq: bigint;
    readonly rxSeq: bigint;
    readonly aeadLimit: bigint;
    readonly suiteId: bigint;
    readonly wiped: boolean;
    readonly slotHandle: bigint;
    readonly hsState: string;
    readonly hsFragPieces: readonly string[];
    readonly hsFragLen: bigint;
  }

  /** Decrypted post-handshake application/control event emitted ONLY post-AEAD. */
  export type SansIoAppEv = { tag: "SansEvNone" } | { tag: "SansEvPlaintext"; data: string } | { tag: "SansEvCloseNotify" } | { tag: "SansEvKeyUpdate"; updateReq: boolean } | { tag: "SansEvFatalAlert"; desc: bigint };
  export function SansEvNone(): SansIoAppEv { return { tag: "SansEvNone" }; }
  export function SansEvPlaintext(data: string): SansIoAppEv { return { tag: "SansEvPlaintext", data }; }
  export function SansEvCloseNotify(): SansIoAppEv { return { tag: "SansEvCloseNotify" }; }
  export function SansEvKeyUpdate(updateReq: boolean): SansIoAppEv { return { tag: "SansEvKeyUpdate", updateReq }; }
  export function SansEvFatalAlert(desc: bigint): SansIoAppEv { return { tag: "SansEvFatalAlert", desc }; }

  /** Disjoint affine outcome for every core operation. */
  export type SansIoStep = { tag: "SansStepOk"; ctx: SansIoCoreCtx; outBytes: string; ev: SansIoAppEv } | { tag: "SansStepDone"; ctx: SansIoCoreCtx; outBytes: string; peer: SansIoPeerInfo } | { tag: "SansStepRetry"; ctx: SansIoCoreCtx; code: string } | { tag: "SansStepFatal"; ctxId: bigint; code: string };
  export function SansStepOk(ctx: SansIoCoreCtx, outBytes: string, ev: SansIoAppEv): SansIoStep { return { tag: "SansStepOk", ctx, outBytes, ev }; }
  export function SansStepDone(ctx: SansIoCoreCtx, outBytes: string, peer: SansIoPeerInfo): SansIoStep { return { tag: "SansStepDone", ctx, outBytes, peer }; }
  export function SansStepRetry(ctx: SansIoCoreCtx, code: string): SansIoStep { return { tag: "SansStepRetry", ctx, code }; }
  export function SansStepFatal(ctxId: bigint, code: string): SansIoStep { return { tag: "SansStepFatal", ctxId, code }; }

  /**
   * Internal unpacked handshake progress blob (zero plaintext secret keys; cr-ctx is "" or "1"||req-ctx).
   * Pending encrypted HS fragments are stored as a reversed piece stack (newest first) + exact byte length.
   */
  export interface HsState {
    readonly stage: bigint;
    readonly kexHybrid: boolean;
    readonly hsRxSeq: bigint;
    readonly wrappedSec: string;
    readonly transcript: string;
    readonly fragPieces: readonly string[];
    readonly fragLen: bigint;
    readonly alpn: string;
    readonly certDers: readonly string[];
    readonly cvPubkey: string;
    readonly crCtx: string;
  }

  /** Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes). */
  export interface SlotBag {
    readonly ctag: bigint;
    readonly s0: bigint;
    readonly s1: bigint;
    readonly s2: bigint;
    readonly s3: bigint;
  }

  /** Append a 16-bit big-endian unsigned integer to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU16Be(sb: Strbuf, v: bigint): Strbuf {
    const s1: Strbuf = strbufPushByteBang(sb, ((v >> 8n) & 255n)); // !unique
    return strbufPushByteBang(s1, (v & 255n));
  }

  /** Append a 24-bit big-endian unsigned integer to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU24Be(sb: Strbuf, v: bigint): Strbuf {
    const s1: Strbuf = strbufPushByteBang(sb, ((v >> 16n) & 255n)); // !unique
    const s2: Strbuf = strbufPushByteBang(s1, ((v >> 8n) & 255n)); // !unique
    return strbufPushByteBang(s2, (v & 255n));
  }

  /** Append a 32-bit big-endian unsigned integer to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU32Be(sb: Strbuf, v: bigint): Strbuf {
    const s1: Strbuf = strbufPushByteBang(sb, ((v >> 24n) & 255n)); // !unique
    const s2: Strbuf = strbufPushByteBang(s1, ((v >> 16n) & 255n)); // !unique
    const s3: Strbuf = strbufPushByteBang(s2, ((v >> 8n) & 255n)); // !unique
    return strbufPushByteBang(s3, (v & 255n));
  }

  /** Append a 16-bit little-endian unsigned integer to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU16Le(sb: Strbuf, v: bigint): Strbuf {
    const s1: Strbuf = strbufPushByteBang(sb, (v & 255n)); // !unique
    return strbufPushByteBang(s1, ((v >> 8n) & 255n));
  }

  /** Append a 64-bit little-endian unsigned integer to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU64Le(sb: Strbuf, v: bigint): Strbuf {
    const s1: Strbuf = strbufPushByteBang(sb, (v & 255n)); // !unique
    const s2: Strbuf = strbufPushByteBang(s1, ((v >> 8n) & 255n)); // !unique
    const s3: Strbuf = strbufPushByteBang(s2, ((v >> 16n) & 255n)); // !unique
    const s4: Strbuf = strbufPushByteBang(s3, ((v >> 24n) & 255n)); // !unique
    const s5: Strbuf = strbufPushByteBang(s4, ((v >> 32n) & 255n)); // !unique
    const s6: Strbuf = strbufPushByteBang(s5, ((v >> 40n) & 255n)); // !unique
    const s7: Strbuf = strbufPushByteBang(s6, ((v >> 48n) & 255n)); // !unique
    return strbufPushByteBang(s7, ((v >> 56n) & 255n));
  }

  /** Decode an unsigned 32-bit big-endian integer from s at offset i. */
  // local
  function u32BeAt(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 24n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 2n))) << 8n)) | al_at(s, al_wrap((i + 3n))))));
  }

  /** Append a 32-bit length-prefixed byte string to an affine strbuf. */
  // local
  /** @unique sb: !strbuf, -> !strbuf */
  function pushLv32(sb: Strbuf, s: string): Strbuf {
    const s1: Strbuf = pushU32Be(sb, al_len(s)); // !unique
    return strbufPushStrBang(s1, s);
  }

  /** Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off). */
  // local
  function readLv32(blob: string, off: bigint): [string, bigint] | null {
    const n = al_len(blob);
    if ((al_wrap((off + 4n)) > n)) {
      return null;
    } else {
      const l = u32BeAt(blob, off);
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
  /** @unique sb: !strbuf, -> !strbuf */
  function pushU64Be(sb: Strbuf, v: bigint): Strbuf {
    return pushU32Be(pushU32Be(sb, (v >> 32n)), v);
  }

  /** Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i. */
  // local
  function u64BeAt(s: string, i: bigint): bigint {
    const hi = u32BeAt(s, i);
    const lo = u32BeAt(s, al_wrap((i + 4n)));
    return (al_wrap((hi << 32n)) | lo);
  }

  /** Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles). */
  // local
  function encodeSlotBag(tagByte: bigint, b: SlotBag): string {
    const sb: Strbuf = strbufNew(34n); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, tagByte); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, (slotbagCtag(b) & 3n)); // !unique
    const sb_4: Strbuf = pushU64Be(sb_3, slotbagS0(b)); // !unique
    const sb_5: Strbuf = pushU64Be(sb_4, slotbagS1(b)); // !unique
    const sb_6: Strbuf = pushU64Be(sb_5, slotbagS2(b)); // !unique
    const sb_7: Strbuf = pushU64Be(sb_6, slotbagS3(b)); // !unique
    return strbufToStr(sb_7);
  }

  /** Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H'). */
  // local
  function decodeSlotBag(s: string, wantTag: bigint): SlotBag | null {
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
        return makeSlotbag(ct, u64BeAt(s, 2n), u64BeAt(s, 10n), u64BeAt(s, 18n), u64BeAt(s, 26n));
      }
    }
  }

  /** Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0. */
  // local
  function ctagToCipher(ctag: bigint): bigint {
    if ((ctag === 1n)) {
      return sansioCsAes128Gcm();
    } else if ((ctag === 2n)) {
      return sansioCsAes256Gcm();
    } else if ((ctag === 3n)) {
      return sansioCsChacha20();
    } else {
      return 0n;
    }
  }

  /** Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0. */
  // local
  function cipherToCtag(cipher: bigint): bigint {
    if ((cipher === sansioCsAes128Gcm())) {
      return 1n;
    } else if ((cipher === sansioCsAes256Gcm())) {
      return 2n;
    } else if ((cipher === sansioCsChacha20())) {
      return 3n;
    } else {
      return 0n;
    }
  }

  /** Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384). */
  // local
  function cipherToHalg(cipher: bigint): bigint {
    if ((cipher === sansioCsAes256Gcm())) {
      return 2n;
    } else {
      return 1n;
    }
  }

  /** Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20). */
  // local
  function cipherToSuiteId(cipher: bigint): bigint {
    if ((cipher === sansioCsChacha20())) {
      return sansioSuiteChacha();
    } else {
      return sansioSuiteGcm();
    }
  }

  /** Map IANA cipher suite ID to its per-key AEAD sequence ceiling. */
  // local
  function cipherToAeadLimit(cipher: bigint): bigint {
    if ((cipher === sansioCsChacha20())) {
      return sansioLimitChacha();
    } else {
      return sansioLimitGcm();
    }
  }

  /** Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped). */
  // local
  function wipeSlotBagBang(b: SlotBag): boolean {
    return pqc.tlsSlotWipeAllBang(slotbagS0(b), slotbagS1(b), slotbagS2(b), slotbagS3(b));
  }

  /** Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle). */
  export function sansioWipeCtxSlotsBang(ctx: SansIoCoreCtx): boolean {
    const sh = sansiocorectxSlotHandle(ctx);
    const bag = decodeSlotBag(sansiocorectxHsState(ctx), 0n);
    const _w1 = ((!(bag === null)) ? wipeSlotBagBang(bag) : true);
    const _w2 = ((sh > 0n) ? secretSlotWipeBang(sh) : null);
    return true;
  }

  /** Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid). */
  // local
  function readySlotCipher(suiteId: bigint, pairLen: bigint): bigint {
    if (((suiteId === sansioSuiteGcm()) && (pairLen === 64n))) {
      return sansioCsAes128Gcm();
    } else if (((suiteId === sansioSuiteGcm()) && (pairLen === 96n))) {
      return sansioCsAes256Gcm();
    } else if (((suiteId === sansioSuiteChacha()) && (pairLen === 64n))) {
      return sansioCsChacha20();
    } else {
      return 0n;
    }
  }

  /** Resolve cipher tag (1=AES-128-GCM, 2=AES-256-GCM, 3=ChaCha20) for a live post-Ready ctx, else 0. */
  // local
  function readySlotStag(ctx: SansIoCoreCtx): bigint {
    const sh = sansiocorectxSlotHandle(ctx);
    if ((al_truthy(sansiocorectxWiped(ctx)) ||
      (sansiocorectxEpoch(ctx) < 1n) ||
      (!(al_equal(sansiocorectxHsState(ctx), ""))) ||
      (!(sansiocorectxHsFragPieces(ctx) === null)) ||
      (!(sansiocorectxHsFragLen(ctx) === 0n)) ||
      (sh <= 0n) ||
      (!al_truthy(secretSlotLiveP(sh))))) {
      return 0n;
    } else {
      return cipherToCtag(readySlotCipher(sansiocorectxSuiteId(ctx), secretSlotLen(sh)));
    }
  }

  /** True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live. */
  export function sansioCtxSlotsLiveP(ctx: SansIoCoreCtx): boolean {
    return al_bool((readySlotStag(ctx) > 0n));
  }

  /** Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH). */
  export function sansioBuildRecord(recType: bigint, verLo: bigint, payload: string): string {
    const plen = al_len(payload);
    const sb: Strbuf = strbufNew(al_wrap((5n + plen))); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, (recType & 255n)); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, 3n); // !unique
    const sb_4: Strbuf = strbufPushByteBang(sb_3, (verLo & 255n)); // !unique
    const sb_5: Strbuf = pushU16Be(sb_4, plen); // !unique
    const sb_6: Strbuf = strbufPushStrBang(sb_5, payload); // !unique
    return strbufToStr(sb_6);
  }

  /** Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12. */
  export function sansioHkdfLabel(outLen: bigint, label: string, context: string): string {
    const full = ("tls13 " + label);
    const sb: Strbuf = strbufNew(al_wrap((4n + al_wrap((al_len(full) + al_len(context)))))); // !unique
    const sb_2: Strbuf = pushU16Be(sb, outLen); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, al_len(full)); // !unique
    const sb_4: Strbuf = strbufPushStrBang(sb_3, full); // !unique
    const sb_5: Strbuf = strbufPushByteBang(sb_4, al_len(context)); // !unique
    const sb_6: Strbuf = strbufPushStrBang(sb_5, context); // !unique
    return strbufToStr(sb_6);
  }

  /** Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)). */
  export function sansioTlsNonce(iv: string, seq: bigint): string {
    const sb: Strbuf = strbufNew(12n); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, al_at(iv, 0n)); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, al_at(iv, 1n)); // !unique
    const sb_4: Strbuf = strbufPushByteBang(sb_3, al_at(iv, 2n)); // !unique
    const sb_5: Strbuf = strbufPushByteBang(sb_4, al_at(iv, 3n)); // !unique
    const sb_6: Strbuf = strbufPushByteBang(sb_5, (al_at(iv, 4n) ^ ((seq >> 56n) & 255n))); // !unique
    const sb_7: Strbuf = strbufPushByteBang(sb_6, (al_at(iv, 5n) ^ ((seq >> 48n) & 255n))); // !unique
    const sb_8: Strbuf = strbufPushByteBang(sb_7, (al_at(iv, 6n) ^ ((seq >> 40n) & 255n))); // !unique
    const sb_9: Strbuf = strbufPushByteBang(sb_8, (al_at(iv, 7n) ^ ((seq >> 32n) & 255n))); // !unique
    const sb_10: Strbuf = strbufPushByteBang(sb_9, (al_at(iv, 8n) ^ ((seq >> 24n) & 255n))); // !unique
    const sb_11: Strbuf = strbufPushByteBang(sb_10, (al_at(iv, 9n) ^ ((seq >> 16n) & 255n))); // !unique
    const sb_12: Strbuf = strbufPushByteBang(sb_11, (al_at(iv, 10n) ^ ((seq >> 8n) & 255n))); // !unique
    const sb_13: Strbuf = strbufPushByteBang(sb_12, (al_at(iv, 11n) ^ (seq & 255n))); // !unique
    return strbufToStr(sb_13);
  }

  /**
   * Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
   * Branchless constant-time scan over inner[0..i] tracking the rightmost non-zero byte (ict) and its index (pos).
   */
  // local
  function stripInnerCtLoop(inner: string, i: bigint, found: bigint, ict: bigint, pos: bigint): [bigint, bigint] {
    if ((i < 0n)) {
      return cons(ict, pos);
    } else {
      const b = al_at(inner, i);
      const nzM = ((b | al_wrap((0n - b))) >> 60n);
      const take = ((found ^ -1n) & nzM);
      const nfound = (found | take);
      const nict = ((take & b) | ((take ^ -1n) & ict));
      const npos = ((take & i) | ((take ^ -1n) & pos));
      return stripInnerCtLoop(inner, al_wrap((i - 1n)), nfound, nict, npos);
    }
  }

  /**
   * Strictly constant-time RFC 8446 Section 5.4 trailing-zero strip returning (ict . body-len),
   * or (0 . 0) for empty/all-zero inner plaintext (zero secret-dependent branches; CT-taint audited).
   */
  export function sansioStripInnerCt(inner: string): [bigint, bigint] {
    const n = al_len(inner);
    if ((n <= 0n)) {
      return cons(0n, 0n);
    } else {
      return stripInnerCtLoop(inner, al_wrap((n - 1n)), 0n, 0n, 0n);
    }
  }

  /** Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero. */
  // local
  function stripInner(inner: string): [bigint, string] | null {
    const p = sansioStripInnerCt(inner);
    if ((p[0] === 0n)) {
      return null;
    } else {
      return cons(p[0], al_sub(inner, 0n, p[1]));
    }
  }

  /** Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure). */
  // local
  function seedToCtxId(seed32: string): bigint {
    const d = sha256(("AOS-TLS13-CTXID-V1" + seed32));
    const lo = u32BeAt(d, 0n);
    const hi = (u32BeAt(d, 4n) & 1048575n);
    const v = (al_wrap((hi << 32n)) | lo);
    if ((v <= 0n)) {
      return 1n;
    } else {
      return v;
    }
  }

  /** Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ... */
  // local
  /** @unique sb: !strbuf */
  function encodeDerListLoop(ders: readonly string[], sb: Strbuf): string {
    if ((ders === null)) {
      return strbufToStr(sb);
    } else {
      return encodeDerListLoop(tail(ders), pushLv32(sb, head(ders)));
    }
  }

  /** Serialize list of certificate DER blobs into one length-prefixed binary blob. */
  // local
  function encodeDerList(ders: readonly string[]): string {
    return encodeDerListLoop(ders, pushU16Be(strbufNew(64n), al_len(ders)));
  }

  /** Decode count length-prefixed DER blobs from blob starting at off. */
  // local
  function decodeDerListLoop(blob: string, off: bigint, rem: bigint, acc: readonly string[]): r.Result<readonly string[], string> {
    if ((rem <= 0n)) {
      if ((off === al_len(blob))) {
        return r.ok(reverse(acc));
      } else {
        return r.err("ERR_STATE");
      }
    } else {
      const pr = readLv32(blob, off);
      if ((pr === null)) {
        return r.err("ERR_STATE");
      } else {
        return decodeDerListLoop(blob, tail(pr), al_wrap((rem - 1n)), cons(head(pr), acc));
      }
    }
  }

  /** Decode an encoded DER certificate list blob. */
  // local
  function decodeDerList(blob: string): r.Result<readonly string[], string> {
    if ((al_len(blob) < 2n)) {
      return r.err("ERR_STATE");
    } else {
      return decodeDerListLoop(blob, 2n, tc.u16BeAt(blob, 0n), null);
    }
  }

  /**
   * Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake;
   * live pending fragments stay structured on SansIoCoreCtx.hs-frag-pieces (embedded frag-buf stays empty).
   */
  // local
  function encodeHsState(hs: HsState): string {
    const cdBlob = encodeDerList(hsstateCertDers(hs));
    const sb: Strbuf = strbufNew(256n); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, hsstateStage(hs)); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, (al_truthy(hsstateKexHybrid(hs)) ? 1n : 0n)); // !unique
    const sb_4: Strbuf = pushU32Be(sb_3, hsstateHsRxSeq(hs)); // !unique
    const sb_5: Strbuf = pushLv32(sb_4, hsstateWrappedSec(hs)); // !unique
    const sb_6: Strbuf = pushLv32(sb_5, hsstateTranscript(hs)); // !unique
    const sb_7: Strbuf = pushU32Be(sb_6, 0n); // !unique
    const sb_8: Strbuf = pushLv32(sb_7, hsstateAlpn(hs)); // !unique
    const sb_9: Strbuf = pushLv32(sb_8, cdBlob); // !unique
    const sb_10: Strbuf = pushLv32(sb_9, hsstateCvPubkey(hs)); // !unique
    const sb_11: Strbuf = pushLv32(sb_10, hsstateCrCtx(hs)); // !unique
    return strbufToStr(sb_11);
  }

  /** Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string. */
  // local
  function encodeHsBlob(bag: SlotBag, hs: HsState): string {
    return (encodeSlotBag(72n, bag) + encodeHsState(hs));
  }

  /** Decode opaque binary HsState string; returns nil on any truncation or framing error. */
  // local
  function decodeHsState(s: string): HsState | null {
    if ((al_len(s) < 6n)) {
      return null;
    } else {
      const stage = al_at(s, 0n);
      const hyb = al_bool((al_at(s, 1n) === 1n));
      const rxSeq = u32BeAt(s, 2n);
      const p1 = readLv32(s, 6n);
      const p2 = ((p1 === null) ? null : readLv32(s, tail(p1)));
      const p3 = ((p2 === null) ? null : readLv32(s, tail(p2)));
      const p4 = ((p3 === null) ? null : readLv32(s, tail(p3)));
      const p5 = ((p4 === null) ? null : readLv32(s, tail(p4)));
      const p6 = ((p5 === null) ? null : readLv32(s, tail(p5)));
      const p7 = ((p6 === null) ? null : readLv32(s, tail(p6)));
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
        const __xar_m = decodeDerList(head(p5));
        if (false) {
          return null;
        }
        if (false) {
          const fl = al_len(head(p3));
          return makeHsstate(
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
  function decodeHsBlob(s: string): [SlotBag, HsState] | null {
    const bag = decodeSlotBag(s, 72n);
    if ((bag === null)) {
      return null;
    } else {
      const hs = decodeHsState(al_sub(s, 34n, al_len(s)));
      if ((hs === null)) {
        return null;
      } else {
        return cons(bag, hs);
      }
    }
  }

  /** Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body. */
  // local
  function hsMsg(typ: bigint, body: string): string {
    const sb: Strbuf = strbufNew(al_wrap((4n + al_len(body)))); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, (typ & 255n)); // !unique
    const sb_3: Strbuf = pushU24Be(sb_2, al_len(body)); // !unique
    const sb_4: Strbuf = strbufPushStrBang(sb_3, body); // !unique
    return strbufToStr(sb_4);
  }

  /** Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body). */
  // local
  function tlsExt(typ: bigint, body: string): string {
    const sb: Strbuf = strbufNew(al_wrap((4n + al_len(body)))); // !unique
    const sb_2: Strbuf = pushU16Be(sb, typ); // !unique
    const sb_3: Strbuf = pushU16Be(sb_2, al_len(body)); // !unique
    const sb_4: Strbuf = strbufPushStrBang(sb_3, body); // !unique
    return strbufToStr(sb_4);
  }

  /** True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3). */
  // local
  function sniIsDnsP(sni: string): boolean {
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
  function buildSniExt(sni: string): string {
    if ((!al_truthy(sniIsDnsP(sni)))) {
      return "";
    } else {
      const hl = al_len(sni);
      const sb: Strbuf = strbufNew(al_wrap((5n + hl))); // !unique
      const sb_2: Strbuf = pushU16Be(sb, al_wrap((3n + hl))); // !unique
      const sb_3: Strbuf = strbufPushByteBang(sb_2, 0n); // !unique
      const sb_4: Strbuf = pushU16Be(sb_3, hl); // !unique
      const sb_5: Strbuf = strbufPushStrBang(sb_4, sni); // !unique
      return tlsExt(0n, strbufToStr(sb_5));
    }
  }

  /** Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty. */
  // local
  function buildAlpnExt(alpn: string): string {
    const al = al_len(alpn);
    if (((al <= 0n) || (al > 255n))) {
      return "";
    } else {
      const sb: Strbuf = strbufNew(al_wrap((3n + al))); // !unique
      const sb_2: Strbuf = pushU16Be(sb, al_wrap((1n + al))); // !unique
      const sb_3: Strbuf = strbufPushByteBang(sb_2, al); // !unique
      const sb_4: Strbuf = strbufPushStrBang(sb_3, alpn); // !unique
      return tlsExt(16n, strbufToStr(sb_4));
    }
  }

  /** Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA. */
  // local
  function buildSigalgsExt(): string {
    const sb: Strbuf = strbufNew(22n); // !unique
    const sb_2: Strbuf = pushU16Be(sb, 20n); // !unique
    const sb_3: Strbuf = pushU16Be(sb_2, 2055n); // !unique
    const sb_4: Strbuf = pushU16Be(sb_3, 1027n); // !unique
    const sb_5: Strbuf = pushU16Be(sb_4, 1283n); // !unique
    const sb_6: Strbuf = pushU16Be(sb_5, 1539n); // !unique
    const sb_7: Strbuf = pushU16Be(sb_6, 2052n); // !unique
    const sb_8: Strbuf = pushU16Be(sb_7, 2053n); // !unique
    const sb_9: Strbuf = pushU16Be(sb_8, 2054n); // !unique
    const sb_10: Strbuf = pushU16Be(sb_9, 2308n); // !unique
    const sb_11: Strbuf = pushU16Be(sb_10, 2309n); // !unique
    const sb_12: Strbuf = pushU16Be(sb_11, 2310n); // !unique
    return tlsExt(13n, strbufToStr(sb_12));
  }

  /** Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange). */
  // local
  function encodeKeyShareEntry(grp: bigint, share: string): string {
    const sb: Strbuf = strbufNew(al_wrap((4n + al_len(share)))); // !unique
    const sb_2: Strbuf = pushU16Be(sb, grp); // !unique
    const sb_3: Strbuf = pushU16Be(sb_2, al_len(share)); // !unique
    const sb_4: Strbuf = strbufPushStrBang(sb_3, share); // !unique
    return strbufToStr(sb_4);
  }

  /**
   * Build RFC 8446 ClientHello (CH1 when sel-grp == 0; HRR CH2 with sel-grp key share & optional cookie).
   * kex-policy: 0 = hybrid-preferred (X25519MLKEM768 + X25519), 1 = hybrid-only, 2 = classic X25519-only.
   */
  // local
  function buildClientHelloOpts(chRand: string, hybShare: string, xShare: string, kexPolicy: bigint, sni: string, alpn: string, selGrp: bigint, cookie: string): string {
    const groupsBody = ((kexPolicy === 1n) ? (tc.bytesU16Be(2n) + tc.bytesU16Be(grpX25519Mlkem768())) : ((kexPolicy === 2n) ? (tc.bytesU16Be(2n) + tc.bytesU16Be(grpX25519())) : (tc.bytesU16Be(4n) + (tc.bytesU16Be(grpX25519Mlkem768()) + tc.bytesU16Be(grpX25519())))));
    const ksEntries = (((selGrp === grpX25519()) || (kexPolicy === 2n)) ? encodeKeyShareEntry(grpX25519(), xShare) : (((selGrp === grpX25519Mlkem768()) || (kexPolicy === 1n)) ? encodeKeyShareEntry(grpX25519Mlkem768(), hybShare) : (encodeKeyShareEntry(grpX25519Mlkem768(), hybShare) + encodeKeyShareEntry(grpX25519(), xShare))));
    const ksBody = (tc.bytesU16Be(al_len(ksEntries)) + ksEntries);
    const ckExt = ((al_len(cookie) === 0n) ? "" : tlsExt(44n, (tc.bytesU16Be(al_len(cookie)) + cookie)));
    const svBody = (bytesByte(2n) + (bytesByte(3n) + bytesByte(4n)));
    const exts = (buildSniExt(sni) + (tlsExt(43n, svBody) + (tlsExt(10n, groupsBody) + (tlsExt(51n, ksBody) + (ckExt + (buildSigalgsExt() + buildAlpnExt(alpn)))))));
    const sb: Strbuf = strbufNew(al_wrap((64n + al_len(exts)))); // !unique
    const sb_2: Strbuf = strbufPushByteBang(sb, 3n); // !unique
    const sb_3: Strbuf = strbufPushByteBang(sb_2, 3n); // !unique
    const sb_4: Strbuf = strbufPushStrBang(sb_3, chRand); // !unique
    const sb_5: Strbuf = strbufPushByteBang(sb_4, 0n); // !unique
    const sb_6: Strbuf = pushU16Be(sb_5, 6n); // !unique
    const sb_7: Strbuf = pushU16Be(sb_6, sansioCsAes128Gcm()); // !unique
    const sb_8: Strbuf = pushU16Be(sb_7, sansioCsAes256Gcm()); // !unique
    const sb_9: Strbuf = pushU16Be(sb_8, sansioCsChacha20()); // !unique
    const sb_10: Strbuf = strbufPushByteBang(sb_9, 1n); // !unique
    const sb_11: Strbuf = strbufPushByteBang(sb_10, 0n); // !unique
    const sb_12: Strbuf = pushU16Be(sb_11, al_len(exts)); // !unique
    const sb_13: Strbuf = strbufPushStrBang(sb_12, exts); // !unique
    return hsMsg(1n, strbufToStr(sb_13));
  }

  /** Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed). */
  // local
  function buildClientHello(chRand: string, hybShare: string, xShare: string, kexPolicy: bigint, sni: string, alpn: string): string {
    return buildClientHelloOpts(chRand, hybShare, xShare, kexPolicy, sni, alpn, 0n, "");
  }

  /** Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation). */
  // local
  function parseExtsLoop(s: string, pos: bigint, end: bigint, acc: ReadonlyMap<bigint, string>): ReadonlyMap<bigint, string> | null {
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
        return parseExtsLoop(s, ve, end, mapPut(acc, et, al_sub(s, vs, ve)));
      }
    }
  }

  /** Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s). */
  // local
  function parseExtsExact(s: string, off: bigint): ReadonlyMap<bigint, string> | null {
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
        return parseExtsLoop(s, st, en, new Map());
      }
    }
  }

  /** RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel = SHA-256("HelloRetryRequest"). */
  // local
  function hrrMagicRandom(): string {
    return tc.tlsHash(32n, "HelloRetryRequest");
  }

  /** True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel. */
  // local
  function serverRandomBadP(rnd: string): boolean {
    return (
      al_bool((!(al_len(rnd) === 32n))) ||
      (
        al_equal(rnd, hrrMagicRandom()) ||
        (
          al_equal(al_sub(rnd, 24n, 31n), "DOWNGRD") &&
          (al_bool((al_at(rnd, 31n) === 0n)) || al_bool((al_at(rnd, 31n) === 1n)))
        )
      )
    );
  }

  /** Parsed HelloRetryRequest fields (cipher, optional selected-group or 0, optional cookie or ""). */
  export interface ParsedHrr {
    readonly cipher: bigint;
    readonly group: bigint;
    readonly cookie: string;
  }

  /** Parse and validate an RFC 8446 Section 4.1.4 HelloRetryRequest against kex-policy, or nil. */
  // local
  function parseHrr(msg: string, kexPolicy: bigint): ParsedHrr | null {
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
      if (((!(al_equal(rnd, hrrMagicRandom()))) || (!(sidLen === 0n)) || (al_wrap((csOff + 3n)) > n))) {
        return null;
      } else {
        const cipher = tc.u16BeAt(msg, csOff);
        const comp = al_at(msg, al_wrap((csOff + 2n)));
        const exts = parseExtsExact(msg, al_wrap((csOff + 3n)));
        if (((!(comp === 0n)) || (cipherToCtag(cipher) === 0n) || (exts === null) || (!exts.has(43n)))) {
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
              (al_bool((!(kexPolicy === 2n))) && al_bool((grp === grpX25519Mlkem768()))) ||
              (al_bool((!(kexPolicy === 1n))) && al_bool((grp === grpX25519())))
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
            return makeParsedhrr(cipher, grp, ck);
          }
        }
      }
    }
  }

  /** Parse RFC 8446 Section 4.3.2 CertificateRequest (msg_type = 13), returning (ctx . offers-ed25519) or nil. */
  // local
  function parseCertReq(msg: string): [string, boolean] | null {
    const n = al_len(msg);
    if (((n < 7n) || (!(al_at(msg, 0n) === 13n)) || (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)))) {
      return null;
    } else {
      const clen = al_at(msg, 4n);
      const eoff = al_wrap((5n + clen));
      if ((al_wrap((eoff + 2n)) > n)) {
        return null;
      } else {
        const exts = parseExtsExact(msg, eoff);
        if (((exts === null) || (!exts.has(13n)))) {
          return null;
        } else {
          const sa = (exts.get(13n) ?? null);
          const sal = al_len(sa);
          if (((sal < 4n) || (!(al_wrap((2n + tc.u16BeAt(sa, 0n))) === sal)) || (!((sal & 1n) === 0n)))) {
            return null;
          } else {
            return cons(al_sub(msg, 5n, eoff), u16ListHasP(sa, 2n, sal, 2055n));
          }
        }
      }
    }
  }

  /** True iff big-endian u16 array s[i..end) contains target. */
  // local
  function u16ListHasP(s: string, i: bigint, end: bigint, target: bigint): boolean {
    if ((i >= end)) {
      return null;
    } else if ((tc.u16BeAt(s, i) === target)) {
      return true;
    } else {
      return u16ListHasP(s, al_wrap((i + 2n)), end, target);
    }
  }

  /** Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes). */
  export interface ParsedSH {
    readonly cipher: bigint;
    readonly group: bigint;
    readonly share: string;
  }

  /** Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy. */
  // local
  function parseServerHello(msg: string, kexPolicy: bigint): ParsedSH | null {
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
      if ((al_truthy(serverRandomBadP(rnd)) || (!(sidLen === 0n)) || (al_wrap((csOff + 3n)) > n))) {
        return null;
      } else {
        const cipher = tc.u16BeAt(msg, csOff);
        const comp = al_at(msg, al_wrap((csOff + 2n)));
        const exts = parseExtsExact(msg, al_wrap((csOff + 3n)));
        if (((!(comp === 0n)) ||
          (cipherToCtag(cipher) === 0n) ||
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
              (grp === grpX25519Mlkem768()) &&
              (klen === 1120n) &&
              (al_len(share) === 1120n))) {
              return makeParsedsh(cipher, grp, share);
            } else if (((!(kexPolicy === 1n)) && (grp === grpX25519()) && (klen === 32n) && (al_len(share) === 32n))) {
              return makeParsedsh(cipher, grp, share);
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
  function parseEncryptedExts(msg: string, offeredAlpn: string): string | null {
    const n = al_len(msg);
    if (((n < 6n) || (!(al_at(msg, 0n) === 8n)) || (!(al_wrap((4n + tc.u24BeAt(msg, 1n))) === n)))) {
      return null;
    } else {
      const exts = parseExtsExact(msg, 4n);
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
  function parseCertEntries(s: string, pos: bigint, end: bigint, cnt: bigint, tot: bigint, acc: readonly string[]): readonly string[] | null {
    if ((pos === end)) {
      if ((acc === null)) {
        return null;
      } else {
        return reverse(acc);
      }
    } else if (((cnt >= maxClassicalCerts()) || (al_wrap((pos + 3n)) > end))) {
      return null;
    } else {
      const clen = tc.u24BeAt(s, pos);
      const cs = al_wrap((pos + 3n));
      const ce = al_wrap((cs + clen));
      if (((clen <= 0n) || (al_wrap((ce + 2n)) > end) || (al_wrap((tot + clen)) > maxCertChainBytes()))) {
        return null;
      } else {
        const extLen = tc.u16BeAt(s, ce);
        if ((!(extLen === 0n))) {
          return null;
        } else {
          return parseCertEntries(s, al_wrap((ce + 2n)), end, al_wrap((cnt + 1n)), al_wrap((tot + clen)), cons(al_sub(s, cs, ce), acc));
        }
      }
    }
  }

  /** Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil. */
  // local
  function parseCertMsg(msg: string): readonly string[] | null {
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
        return parseCertEntries(msg, 8n, n, 0n, 0n, null);
      }
    }
  }

  /** Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil. */
  // local
  function parseCertVerifyMsg(msg: string): [bigint, string] | null {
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
  function rsaModulusBytes(n: bigint, bits: bigint): string | null {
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
  function spkiPinTuple(pub: xext.X509publickey): [string, string, bigint] | null {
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
        const nb = rsaModulusBytes(n, bits);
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
        const nb = rsaModulusBytes(n, bits);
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
  export function sansioX509PubkeyPin(pub: xext.X509publickey): r.Result<string, string> {
    const tup = spkiPinTuple(pub);
    if ((tup === null)) {
      return r.err("ERR_ARG");
    } else {
      const ks = al_at(tup, 0n);
      const kb = al_at(tup, 1n);
      const exp = al_at(tup, 2n);
      const sb: Strbuf = strbufNew(al_wrap((23n + al_wrap((al_len(ks) + al_len(kb)))))); // !unique
      const sb_2: Strbuf = strbufPushStrBang(sb, "AOSN1-PK-V1"); // !unique
      const sb_3: Strbuf = pushU16Le(sb_2, al_len(ks)); // !unique
      const sb_4: Strbuf = strbufPushStrBang(sb_3, ks); // !unique
      const sb_5: Strbuf = pushU16Le(sb_4, al_len(kb)); // !unique
      const sb_6: Strbuf = strbufPushStrBang(sb_5, kb); // !unique
      const sb_7: Strbuf = pushU64Le(sb_6, exp); // !unique
      return r.ok(sha256(strbufToStr(sb_7)));
    }
  }

  /** Return non-empty canonical leaf public key bytes for K15 consistency checks. */
  // local
  function spkiCanonicalBytes(pub: xext.X509publickey): string {
    const __xar_m = pub;
    if (false) {
      return k;
    }
    if (false) {
      return pt;
    }
    if (false) {
      const nb = rsaModulusBytes(n, bits);
      if ((nb === null)) {
        return "";
      } else {
        return nb;
      }
    }
    if (false) {
      const nb = rsaModulusBytes(n, bits);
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
  function pinMatchesAnyP(pin: string, pins: readonly string[]): boolean {
    if ((pins === null)) {
      return null;
    } else if (((al_len(pin) === 32n) &&
      (al_len(head(pins)) === 32n) &&
      al_truthy(tc.bytesCtEq(pin, head(pins))))) {
      return true;
    } else {
      return pinMatchesAnyP(pin, tail(pins));
    }
  }

  /** Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding. */
  // local
  function verifyServerCv(scheme: bigint, sig: string, pub: xext.X509publickey, thCert: string): boolean {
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
  /** @ensures al_truthy([xext.x509cert]) */
  function parseDerCertsLoop(ders: readonly string[], acc: readonly xext.X509cert[]): P {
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
          return parseDerCertsLoop(tail(ders), cons(cert, acc));
        }
      }
      return null;
    }
  }

  /** True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap). */
  // local
  function anyMldsaCertP(cs: readonly xext.X509cert[]): boolean {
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
        return anyMldsaCertP(tail(cs));
      }
    }
  }

  /** Sum raw DER byte lengths across a list of DER strings. */
  // local
  function sumDerBytes(ders: readonly string[], acc: bigint): bigint {
    if ((ders === null)) {
      return acc;
    } else {
      return sumDerBytes(tail(ders), al_wrap((acc + al_len(head(ders)))));
    }
  }

  /** Project (not-before-ms . not-after-ms) bounds for every certificate in a list. */
  // local
  function certsToBoundsMs(cs: readonly xext.X509cert[], acc: readonly [bigint, bigint][]): readonly [bigint, bigint][] {
    if ((cs === null)) {
      return reverse(acc);
    } else {
      const c0 = head(cs);
      const nb = al_wrap((xext.x509certNotBeforeUnix(c0) * 1000n));
      const na = al_wrap((xext.x509certNotAfterUnix(c0) * 1000n));
      return certsToBoundsMs(tail(cs), cons(cons(nb, na), acc));
    }
  }

  /** Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds. */
  // local
  function boundsCoverIntervalP(bounds: readonly [bigint, bigint][], loMs: bigint, hiMs: bigint): boolean {
    if ((bounds === null)) {
      return true;
    } else if (((loMs < head(bounds)[0]) || (hiMs > head(bounds)[1]))) {
      return null;
    } else {
      return boundsCoverIntervalP(tail(bounds), loMs, hiMs);
    }
  }

  /** Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification. */
  // local
  function evaluatePeerInfo(cfg: SansIoCfg, hs: HsState, cipher: bigint, tq: bigint, loMs: bigint, hiMs: bigint): r.Result<SansIoPeerInfo, string> {
    const ders = hsstateCertDers(hs);
    const certs = parseDerCertsLoop(ders, null);
    if (((certs === null) || (al_truthy(anyMldsaCertP(certs)) && (al_len(certs) > maxPqcCerts())))) {
      return r.err("ERR_NET_PROTO");
    } else {
      const leaf = head(certs);
      const inters = tail(certs);
      const pub = xext.x509certSpki(leaf);
      const leafPk = spkiCanonicalBytes(pub);
      const cvPk = hsstateCvPubkey(hs);
      const san = xext.x509extensionsSan(xext.x509certExtensions(leaf));
      const sni = sansiocfgSni(cfg);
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
        const __xar_m = sansioX509PubkeyPin(pub);
        if (false) {
          return pinMatchesAnyP(lpin, sansiocfgPins(cfg));
        }
        if (false) {
          return null;
        }
        return null;
      })();
      const mode = sansiocfgTlsMode(cfg);
      const totBytes = sumDerBytes(ders, 0n);
      const aeadLim = cipherToAeadLimit(cipher);
      if (((al_len(leafPk) === 0n) || (!(al_equal(leafPk, cvPk))))) {
        return r.err("ERR_NET_PROTO");
      } else if ((mode === 3n)) {
        if ((!al_truthy(pinOk))) {
          return r.err("ERR_NET_PROTO");
        } else {
          const cbounds = certsToBoundsMs(certs, null);
          return r.ok(
            makeSansiopeerinfo(
              leafPk,
              cvPk,
              xext.subjectaltnameDnsNames(san),
              xext.subjectaltnameIpStrings(san),
              sanOk,
              null,
              true,
              hsstateKexHybrid(hs),
              hsstateAlpn(hs),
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
          const roots = parseDerCertsLoop(sansiocfgCaDers(cfg), null);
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
              const vbounds = certsToBoundsMs(vchain, null);
              if ((!(al_truthy(boundsCoverIntervalP(vbounds, loMs, hiMs))))) {
                return r.err("ERR_STATE");
              } else if (((mode === 2n) && (!al_truthy(pinOk)))) {
                return r.err("ERR_NET_PROTO");
              } else if ((!al_truthy(sanOk))) {
                return r.err("ERR_NET_PROTO");
              } else {
                return r.ok(
                  makeSansiopeerinfo(
                    leafPk,
                    cvPk,
                    xext.subjectaltnameDnsNames(san),
                    xext.subjectaltnameIpStrings(san),
                    true,
                    true,
                    pinOk,
                    hsstateKexHybrid(hs),
                    hsstateAlpn(hs),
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
  function ephWrapNonce(): string {
    return "AOS-EPH-N12!";
  }

  /** Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot. */
  // local
  function ephWrapAad(): string {
    return "AOS-TLS13-EPH-SEED-V1";
  }

  /** Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot. */
  // local
  function cfWrapNonce(): string {
    return "AOS-CFW-N12!";
  }

  /** Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot. */
  // local
  function cfWrapAad(): string {
    return "AOS-TLS13-CF-WRAP-V1";
  }

  /** Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32. */
  // local
  function deriveEphMaterials(seed32: string): [string, string, string] {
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
  export function sansioInitCh(cfg: SansIoCfg, seed32: string, outCap: bigint): r.Result<[SansIoCoreCtx, string], string> {
    if ((!(al_len(seed32) === 32n))) {
      return r.err("ERR_ENTROPY");
    } else {
      const mats = deriveEphMaterials(seed32);
      const xSk = al_at(mats, 0n);
      const mlSeed = al_at(mats, 1n);
      const chRand = al_at(mats, 2n);
      const kexPol = sansiocfgKexPolicy(cfg);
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
        const chMsg = buildClientHello(chRand, head(sp), tail(sp), kexPol, sansiocfgSni(cfg), sansiocfgAlpn(cfg));
        const chRec = sansioBuildRecord(22n, 1n, chMsg);
        if ((outCap < al_len(chRec))) {
          return r.err("ERR_SIZE");
        } else {
          const wrapKey = sha256(("AOS-TLS13-SANSIO-EPH-WRAP-V1" + seed32));
          const ephSlot = secretSlotFromBytes(wrapKey);
          const wrapped = ((ephSlot > 0n) ? secretSlotAeadSeal(3n, ephSlot, ephWrapNonce(), ephWrapAad(), seed32) : "");
          if (((ephSlot <= 0n) || (!(al_len(wrapped) === 48n)))) {
            if ((ephSlot > 0n)) {
              secretSlotWipeBang(ephSlot);
            }
            return r.err("ERR_STATE");
          } else {
            const cid = seedToCtxId(seed32);
            const bag0 = makeSlotbag(0n, ephSlot, 0n, 0n, 0n);
            const hs0 = makeHsstate(sansioStageChSent(), null, 0n, wrapped, chMsg, null, 0n, "", null, "", "");
            const ctx0 = makeSansiocorectx(
              cid,
              0n,
              0n,
              0n,
              sansioLimitGcm(),
              sansioSuiteGcm(),
              null,
              ephSlot,
              encodeHsBlob(bag0, hs0),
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
  function computeKexShared(seed32: string, grp: bigint, peerShare: string): r.Result<string, string> {
    {
      // with-arena
      const mats = deriveEphMaterials(seed32);
      const xSk = al_at(mats, 0n);
      const mlSeed = al_at(mats, 1n);
      if ((grp === grpX25519Mlkem768())) {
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
  function stepHrr(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, shMsg: string, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const ephSlot = slotbagS0(bag0);
    const ph = (
      al_truthy(sansioHrrStageOkP(hsstateStage(hs)))
        ? parseHrr(shMsg, sansiocfgKexPolicy(cfg))
        : null
    );
    if ((ph === null)) {
      wipeSlotBagBang(bag0);
      return SansStepFatal(cid, "ERR_NET_PROTO");
    } else {
      const seedOpt = secretSlotAeadOpen(3n, ephSlot, ephWrapNonce(), ephWrapAad(), hsstateWrappedSec(hs));
      if (((seedOpt === null) || (!(al_len(seedOpt) === 32n)))) {
        wipeSlotBagBang(bag0);
        return SansStepFatal(cid, "ERR_STATE");
      } else {
        const mats = deriveEphMaterials(seedOpt);
        const xSk = al_at(mats, 0n);
        const mlSeed = al_at(mats, 1n);
        const chRand = al_at(mats, 2n);
        const cipher = parsedhrrCipher(ph);
        const grp = parsedhrrGroup(ph);
        const sharesR = (
          ((grp === grpX25519()) || (sansiocfgKexPolicy(cfg) === 2n))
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
          wipeSlotBagBang(bag0);
          return SansStepFatal(cid, "ERR_STATE");
        }
        if (false) {
          const hl = tc.tlsCipherHashLen(cipher);
          const ch2Msg = buildClientHelloOpts(chRand, head(sp), tail(sp), sansiocfgKexPolicy(cfg), sansiocfgSni(cfg), sansiocfgAlpn(cfg), grp, parsedhrrCookie(ph));
          const ch2Rec = sansioBuildRecord(22n, 3n, ch2Msg);
          if ((outCap < al_len(ch2Rec))) {
            return SansStepRetry(ctx, "ERR_SIZE");
          } else {
            const mhMsg = hsMsg(254n, tc.tlsHash(hl, hsstateTranscript(hs)));
            const trHrr = (mhMsg + (shMsg + ch2Msg));
            const hrrPin = (al_wrap((cipher << 16n)) | grp);
            const hs1 = makeHsstate(
              sansioStageHrrSent(),
              null,
              hrrPin,
              hsstateWrappedSec(hs),
              trHrr,
              null,
              0n,
              "",
              null,
              "",
              ""
            );
            const ctx1 = makeSansiocorectx(
              cid,
              0n,
              0n,
              0n,
              cipherToAeadLimit(cipher),
              cipherToSuiteId(cipher),
              null,
              ephSlot,
              encodeHsBlob(bag0, hs1),
              null,
              0n
            );
            return SansStepOk(ctx1, ch2Rec, SansEvNone());
          }
        }
        return null;
      }
    }
  }

  /** Process a plaintext ServerHello (or HelloRetryRequest) record (type 22) in stage CH_SENT or HRR_SENT. */
  // local
  function stepServerHello(ctx: SansIoCoreCtx, cfg: SansIoCfg, bag0: SlotBag, hs: HsState, rec: string, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const ephSlot = slotbagS0(bag0);
    const failBang = ((code: string): SansIoStep => {
      wipeSlotBagBang(bag0);
      return SansStepFatal(cid, code);
    });
    if (((al_len(rec) < 5n) ||
      (!(al_at(rec, 0n) === 22n)) ||
      (!(al_at(rec, 1n) === 3n)) ||
      (!(al_at(rec, 2n) === 3n)) ||
      (!(al_wrap((5n + tc.u16BeAt(rec, 3n))) === al_len(rec))) ||
      (ephSlot <= 0n) ||
      (!al_truthy(secretSlotLiveP(ephSlot))) ||
      (!(al_len(hsstateWrappedSec(hs)) === 48n)))) {
      return failBang("ERR_NET_PROTO");
    } else {
      const shMsg = al_sub(rec, 5n, al_len(rec));
      if (((al_len(shMsg) >= 38n) && al_equal(al_sub(shMsg, 6n, 38n), hrrMagicRandom()))) {
        return stepHrr(ctx, cfg, bag0, hs, shMsg, outCap);
      } else {
        const psh = parseServerHello(shMsg, sansiocfgKexPolicy(cfg));
        if (((psh === null) ||
          ((hsstateStage(hs) === sansioStageHrrSent()) &&
            al_truthy((() => {
              const hc = (hsstateHsRxSeq(hs) >> 16n);
              const hg = (hsstateHsRxSeq(hs) & 65535n);
              return (
                al_bool((!(parsedshCipher(psh) === hc))) ||
                (al_bool((hg > 0n)) && al_bool((!(parsedshGroup(psh) === hg))))
              );
            })())))) {
          return failBang("ERR_NET_PROTO");
        } else {
          const seedOpt = secretSlotAeadOpen(3n, ephSlot, ephWrapNonce(), ephWrapAad(), hsstateWrappedSec(hs));
          secretSlotWipeBang(ephSlot);
          if (((seedOpt === null) || (!(al_len(seedOpt) === 32n)))) {
            return SansStepFatal(cid, "ERR_STATE");
          } else {
            const __xar_m = computeKexShared(seedOpt, parsedshGroup(psh), parsedshShare(psh));
            if (false) {
              return SansStepFatal(cid, "ERR_NET_PROTO");
            }
            if (false) {
              const cipher = parsedshCipher(psh);
              const ctag = cipherToCtag(cipher);
              const hl = tc.tlsCipherHashLen(cipher);
              const halg = cipherToHalg(cipher);
              const kl = ((cipher === sansioCsAes128Gcm()) ? 16n : 32n);
              const tr1 = (hsstateTranscript(hs) + shMsg);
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
                const sShk = ((sShs > 0n) ? secretSlotHkdfExpand(halg, sShs, sansioHkdfLabel(kl, "key", ""), kl) : 0n);
                const wchs = ((sCfw > 0n) ? secretSlotAeadSeal(3n, sCfw, cfWrapNonce(), cfWrapAad(), cHs) : "");
                return cons(makeSlotbag(ctag, sMaster, sCfw, sShs, sShk), wchs);
              })();
              const bag1 = head(slotsAndWrap);
              const wrappedChs = tail(slotsAndWrap);
              if (((slotbagS0(bag1) <= 0n) ||
                (slotbagS1(bag1) <= 0n) ||
                (slotbagS2(bag1) <= 0n) ||
                (slotbagS3(bag1) <= 0n) ||
                (!(al_len(wrappedChs) === al_wrap((hl + 16n)))))) {
                wipeSlotBagBang(bag1);
                return SansStepFatal(cid, "ERR_STATE");
              } else {
                const hs1 = makeHsstate(
                  sansioStageShDone(),
                  al_bool((parsedshGroup(psh) === grpX25519Mlkem768())),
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
                const ctx1 = makeSansiocorectx(
                  cid,
                  0n,
                  0n,
                  0n,
                  cipherToAeadLimit(cipher),
                  cipherToSuiteId(cipher),
                  null,
                  slotbagS3(bag1),
                  encodeHsBlob(bag1, hs1),
                  null,
                  0n
                );
                return SansStepOk(ctx1, "", SansEvNone());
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
  function verifyServerFinishedSlot(cipher: bigint, sShs: bigint, thCv: string, verifyData: string): boolean {
    const hl = tc.tlsCipherHashLen(cipher);
    const halg = cipherToHalg(cipher);
    if (((!(al_len(verifyData) === hl)) || (sShs <= 0n) || (!al_truthy(secretSlotLiveP(sShs))))) {
      return null;
    } else {
      const fkSl = secretSlotHkdfExpand(halg, sShs, sansioHkdfLabel(hl, "finished", ""), hl);
      const macSl = ((fkSl > 0n) ? secretSlotHmacInto(halg, fkSl, thCv) : 0n);
      const gotSl = ((macSl > 0n) ? secretSlotFromBytes(verifyData) : 0n);
      const ok = ((gotSl > 0n) ? secretSlotCtEq(macSl, gotSl) : null);
      const _w = pqc.tlsSlotWipeAllBang(fkSl, macSl, gotSl, 0n);
      return ok;
    }
  }

  /** Build encrypted Client flight record (optional mTLS Certificate + CertificateVerify, plus Client Finished). */
  // local
  function buildClientFlightRec(cipher: bigint, cHs: string, trSf: string, crCtx: string, cred: SansIoClientCred | null): string | null {
    if (((!(cred === null)) &&
      ((al_len(sansioclientcredCertDer(cred)) <= 0n) ||
        (!(al_len(sansioclientcredEd25519Seed(cred)) === 32n))))) {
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
                  const d = sansioclientcredCertDer(cred);
                  const sb: Strbuf = strbufNew(al_wrap((5n + al_len(d)))); // !unique
                  const sb_2: Strbuf = pushU24Be(sb, al_len(d)); // !unique
                  const sb_3: Strbuf = strbufPushStrBang(sb_2, d); // !unique
                  const sb_4: Strbuf = pushU16Be(sb_3, 0n); // !unique
                  return strbufToStr(sb_4);
                })()
            );
            const sb: Strbuf = strbufNew(al_wrap((4n + al_wrap((al_len(rawCtx) + al_len(entries)))))); // !unique
            const sb_2: Strbuf = strbufPushByteBang(sb, al_len(rawCtx)); // !unique
            const sb_3: Strbuf = strbufPushStrBang(sb_2, rawCtx); // !unique
            const sb_4: Strbuf = pushU24Be(sb_3, al_len(entries)); // !unique
            const sb_5: Strbuf = strbufPushStrBang(sb_4, entries); // !unique
            return hsMsg(11n, strbufToStr(sb_5));
          })()
      );
      const trCc = (trSf + ccMsg);
      const ccvMsg = (
        ((!al_truthy(mtlsP)) || (cred === null))
          ? ""
          : (() => {
            const cvIn = ("                                                                " + "TLS 1.3, client CertificateVerify" + bytesByte(0n) + tc.tlsHash(hl, trCc));
            const __xar_m = c.ed25519Sign(sansioclientcredEd25519Seed(cred), cvIn);
            if (false) {
              return "ERR";
            }
            if (false) {
              const sb: Strbuf = strbufNew(al_wrap((4n + al_len(sig)))); // !unique
              const sb_2: Strbuf = pushU16Be(sb, 2055n); // !unique
              const sb_3: Strbuf = pushU16Be(sb_2, al_len(sig)); // !unique
              const sb_4: Strbuf = strbufPushStrBang(sb_3, sig); // !unique
              return hsMsg(15n, strbufToStr(sb_4));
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
        const flight = (ccMsg + (ccvMsg + hsMsg(20n, vd)));
        const inner = (flight + bytesByte(22n));
        const ckeySl = pqc.tlsSlotFromKey(tc.tlsTrafficKey(cipher, cHs));
        const civ = tc.tlsTrafficIv(cipher, cHs);
        const hdr = sansioBuildRecord(23n, 3n, tc.zeroBytes(0n));
        const aad = (al_sub(hdr, 0n, 3n) + tc.bytesU16Be(al_wrap((al_len(inner) + 16n))));
        if (((ckeySl <= 0n) || (!(al_len(civ) === 12n)) || (al_len(flight) > maxPlaintext()))) {
          if ((ckeySl > 0n)) {
            secretSlotWipeBang(ckeySl);
          }
          return null;
        } else {
          const ct = pqc.tlsSlotSeal(cipher, ckeySl, sansioTlsNonce(civ, 0n), aad, inner);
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
  function finishHandshake(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, bag0: SlotBag, hs: HsState, finMsg: string, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const sMaster = slotbagS0(bag0);
    const sCfw = slotbagS1(bag0);
    const sShs = slotbagS2(bag0);
    const ctag = slotbagCtag(bag0);
    const cipher = ctagToCipher(ctag);
    const hl = tc.tlsCipherHashLen(cipher);
    const halg = cipherToHalg(cipher);
    const failBang = ((code: string): SansIoStep => {
      wipeSlotBagBang(bag0);
      return SansStepFatal(cid, code);
    });
    if (((!(al_len(finMsg) === al_wrap((4n + hl)))) ||
      (!(al_at(finMsg, 0n) === 20n)) ||
      (!(tc.u24BeAt(finMsg, 1n) === hl)))) {
      return failBang("ERR_NET_PROTO");
    } else {
      const thCv = tc.tlsHash(hl, hsstateTranscript(hs));
      const vd = al_sub(finMsg, 4n, al_wrap((4n + hl)));
      if ((!(al_truthy(verifyServerFinishedSlot(cipher, sShs, thCv, vd))))) {
        return failBang("ERR_TLS_BAD_RECORD_MAC");
      } else {
        const __xar_m = evaluatePeerInfo(cfg, hs, cipher, tq, loMs, hiMs);
        if (false) {
          return failBang(e);
        }
        if (false) {
          const crCtx = hsstateCrCtx(hs);
          const extra = (
            (al_len(crCtx) === 0n)
              ? 0n
              : al_wrap((16n + al_wrap((al_len(crCtx) + ((cred === null) ? 0n : al_wrap((76n + al_len(sansioclientcredCertDer(cred)))))))))
          );
          const needOut = al_wrap((al_wrap((26n + hl)) + extra));
          if ((outCap < needOut)) {
            return SansStepRetry(ctx, "ERR_SIZE");
          } else {
            const trSf = (hsstateTranscript(hs) + finMsg);
            const thSf = tc.tlsHash(hl, trSf);
            const chsOpt = secretSlotAeadOpen(3n, sCfw, cfWrapNonce(), cfWrapAad(), hsstateWrappedSec(hs));
            const cfinRec = (
              ((!(chsOpt === null)) && (al_len(chsOpt) === hl))
                ? buildClientFlightRec(cipher, chsOpt, trSf, crCtx, cred)
                : null
            );
            if ((cfinRec === null)) {
              return failBang("ERR_STATE");
            } else {
              const cApSec = secretSlotHkdfExpand(halg, sMaster, sansioHkdfLabel(hl, "c ap traffic", thSf), hl);
              const sApSec = (
                (cApSec > 0n)
                  ? secretSlotHkdfExpand(halg, sMaster, sansioHkdfLabel(hl, "s ap traffic", thSf), hl)
                  : 0n
              );
              const pairSl = (((cApSec > 0n) && (sApSec > 0n)) ? secretSlotConcat(cApSec, sApSec) : 0n);
              const _wt = pqc.tlsSlotWipeAllBang(cApSec, sApSec, 0n, 0n);
              wipeSlotBagBang(bag0);
              if ((pairSl <= 0n)) {
                return SansStepFatal(cid, "ERR_STATE");
              } else {
                const ctxRdy = makeSansiocorectx(
                  cid,
                  1n,
                  0n,
                  0n,
                  cipherToAeadLimit(cipher),
                  cipherToSuiteId(cipher),
                  null,
                  pairSl,
                  "",
                  null,
                  0n
                );
                return SansStepDone(ctxRdy, cfinRec, pinfo);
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
  function fragPiecePush(pieces: readonly string[], s: string): readonly string[] {
    if (((!(pieces === null)) && (al_len(head(pieces)) < al_wrap((2n * al_len(s)))))) {
      return fragPiecePush(tail(pieces), (head(pieces) + s));
    } else {
      return cons(s, pieces);
    }
  }

  /** Sum byte lengths across piece stack (O(log N) <= 14 pieces) to validate hs-frag-len integrity. */
  // local
  function fragPiecesSum(ps: readonly string[], acc: bigint): bigint {
    if ((ps === null)) {
      return acc;
    } else {
      return fragPiecesSum(tail(ps), al_wrap((acc + al_len(head(ps)))));
    }
  }

  /** Collect the first need (<= 4) bytes from oldest-first piece list into sb without flattening large fragments. */
  // local
  /** @unique sb: !strbuf */
  function fragHead4(ps: readonly string[], need: bigint, sb: Strbuf): string {
    if (((need <= 0n) || (ps === null))) {
      return strbufToStr(sb);
    } else {
      const p = head(ps);
      const pl = al_len(p);
      const k = ((pl < need) ? pl : need);
      return fragHead4(tail(ps), al_wrap((need - k)), strbufPushStrBang(sb, ((k === pl) ? p : al_sub(p, 0n, k))));
    }
  }

  /** Read 4 + u24_be(frag[1..4]) from reversed piece stack (requires frag-len >= 4) without joining the full buffer. */
  // local
  function fragPeekMlen(pieces: readonly string[]): bigint {
    const rev = reverse(pieces);
    const h = ((al_len(head(rev)) >= 4n) ? head(rev) : fragHead4(rev, 4n, strbufNew(4n)));
    return al_wrap((4n + tc.u24BeAt(h, 1n)));
  }

  /** Flatten reversed piece stack into one contiguous string (O(1) for 0/1 pieces, single bytes-concat otherwise). */
  // local
  function fragJoin(pieces: readonly string[]): string {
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
  function encHsStageP(st: bigint): boolean {
    return (
      al_bool((st === sansioStageShDone())) ||
      (
        al_bool((st === sansioStageEeDone())) ||
        (
          al_bool((st === sansioStageCertDone())) ||
          (al_bool((st === sansioStageCvDone())) || al_bool((st === sansioStageCrDone())))
        )
      )
    );
  }

  /** Advance past one u32-be length-prefixed field in s[off..lim), returning next offset or -1 on error. */
  // local
  function skipLv32(s: string, off: bigint, lim: bigint): bigint {
    if (((off < 0n) || (al_wrap((off + 4n)) > lim))) {
      return -1n;
    } else {
      const l = u32BeAt(s, off);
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
  function derListValidLoop(s: string, off: bigint, lim: bigint, rem: bigint): boolean {
    if ((rem <= 0n)) {
      return al_bool((off === lim));
    } else {
      const nxt = skipLv32(s, off, lim);
      if ((nxt < 0n)) {
        return null;
      } else {
        return derListValidLoop(s, nxt, lim, al_wrap((rem - 1n)));
      }
    }
  }

  /** True iff ctx's structured hs-frag-pieces/hs-frag-len invariants hold (checked before CCS and HS fast paths). */
  // local
  function ctxFragsValidP(ctx: SansIoCoreCtx): boolean {
    const ps = sansiocorectxHsFragPieces(ctx);
    const fl = sansiocorectxHsFragLen(ctx);
    return (
      al_bool((fl >= 0n)) &&
      (al_bool((fl <= maxHsFrag())) && al_bool((fragPiecesSum(ps, 0n) === fl)))
    );
  }

  /**
   * O(1) zero-alloc probe: validate full HsState framing (p1..p7 + DER list + exact end) in an encrypted HS stage
   * with empty embedded frag-buf; return blob rx-seq, or -1 if malformed/non-fast.
   */
  // local
  function encHsFastSeq(s: string): bigint {
    const n = al_len(s);
    if (((n < 44n) || (!(al_truthy(encHsStageP(al_at(s, 34n))))))) {
      return -1n;
    } else {
      const o1 = skipLv32(s, 40n, n);
      const o2 = ((o1 < 0n) ? -1n : skipLv32(s, o1, n));
      const o3 = (
        ((o2 >= 0n) && (al_wrap((o2 + 4n)) <= n) && (u32BeAt(s, o2) === 0n))
          ? al_wrap((o2 + 4n))
          : -1n
      );
      const o4 = ((o3 < 0n) ? -1n : skipLv32(s, o3, n));
      const o5 = ((o4 < 0n) ? -1n : skipLv32(s, o4, n));
      const o6 = ((o5 < 0n) ? -1n : skipLv32(s, o5, n));
      const o7 = ((o6 < 0n) ? -1n : skipLv32(s, o6, n));
      const d5s = al_wrap((o4 + 4n));
      if (((o7 === n) &&
        (al_wrap((o5 - d5s)) >= 2n) &&
        al_truthy(derListValidLoop(s, al_wrap((d5s + 2n)), o5, tc.u16BeAt(s, d5s))))) {
        return u32BeAt(s, 36n);
      } else {
        return -1n;
      }
    }
  }

  /** Decode (bag . hs) from ctx, merging live structured hs-frag-pieces/rx-seq or honoring an embedded frag-buf. */
  // local
  function decodeCtxHs(ctx: SansIoCoreCtx): [SlotBag, HsState] | null {
    const cur = decodeHsBlob(sansiocorectxHsState(ctx));
    if ((cur === null)) {
      return null;
    } else {
      const bag = head(cur);
      const hs = tail(cur);
      const st = hsstateStage(hs);
      const cseq = sansiocorectxRxSeq(ctx);
      const bseq = hsstateHsRxSeq(hs);
      const cps = sansiocorectxHsFragPieces(ctx);
      const cfl = sansiocorectxHsFragLen(ctx);
      const hasLive = (al_bool((!(cps === null))) || al_bool((!(cfl === 0n))));
      if (((cseq < 0n) || (cfl < 0n) || (cfl > maxHsFrag()))) {
        return null;
      } else if ((!al_truthy(encHsStageP(st)))) {
        if (al_truthy(hasLive)) {
          return null;
        } else {
          return cur;
        }
      } else if (((al_truthy(hasLive) || (cseq > 0n)) && (cseq < bseq))) {
        return null;
      } else if ((al_truthy(hasLive) && ((hsstateFragLen(hs) > 0n) || (!(fragPiecesSum(cps, 0n) === cfl))))) {
        return null;
      } else {
        return cons(
          bag,
          makeHsstate(
            st,
            hsstateKexHybrid(hs),
            ((cseq > bseq) ? cseq : bseq),
            hsstateWrappedSec(hs),
            hsstateTranscript(hs),
            (al_truthy(hasLive) ? cps : hsstateFragPieces(hs)),
            (al_truthy(hasLive) ? cfl : hsstateFragLen(hs)),
            hsstateAlpn(hs),
            hsstateCertDers(hs),
            hsstateCvPubkey(hs),
            hsstateCrCtx(hs)
          )
        );
      }
    }
  }

  /** Return ctx updated with serialized (bag, hs) metadata (empty embedded frag-buf) + structured hs-frag-pieces. */
  // local
  function ctxWithHs(ctx: SansIoCoreCtx, bag: SlotBag, hs: HsState): SansIoCoreCtx {
    return makeSansiocorectx(
      sansiocorectxCtxId(ctx),
      0n,
      0n,
      hsstateHsRxSeq(hs),
      sansiocorectxAeadLimit(ctx),
      sansiocorectxSuiteId(ctx),
      null,
      sansiocorectxSlotHandle(ctx),
      encodeHsBlob(bag, hs),
      hsstateFragPieces(hs),
      hsstateFragLen(hs)
    );
  }

  /** Advance only rx-seq + structured hs-frag-pieces/hs-frag-len on partial HS records, reusing hs-state by pointer. */
  // local
  function ctxWithFrags(ctx: SansIoCoreCtx, rxSeq: bigint, ps: readonly string[], fl: bigint): SansIoCoreCtx {
    return makeSansiocorectx(
      sansiocorectxCtxId(ctx),
      0n,
      0n,
      rxSeq,
      sansiocorectxAeadLimit(ctx),
      sansiocorectxSuiteId(ctx),
      null,
      sansiocorectxSlotHandle(ctx),
      sansiocorectxHsState(ctx),
      ps,
      fl
    );
  }

  /** Wipe all live SecretSlots on ctx and return a terminal SansStepFatal with zero hot-path closure allocation. */
  // local
  function failStep(ctx: SansIoCoreCtx, code: string): SansIoStep {
    sansioWipeCtxSlotsBang(ctx);
    return SansStepFatal(sansiocorectxCtxId(ctx), code);
  }

  /** Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order (incl. optional CR). */
  // local
  function applyEncHsMsg(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, bag0: SlotBag, hs: HsState, msg: string, restPs: readonly string[], restLen: bigint, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): r.Result<[HsState, r.Option<SansIoStep>], string> {
    const stage = hsstateStage(hs);
    const typ = al_at(msg, 0n);
    const tr0 = hsstateTranscript(hs);
    const tr1 = (tr0 + msg);
    if ((al_len(tr1) > maxTranscript())) {
      return r.err("ERR_SIZE");
    } else if (((stage === sansioStageShDone()) && (typ === 8n))) {
      const alpn = parseEncryptedExts(msg, sansiocfgAlpn(cfg));
      if ((alpn === null)) {
        return r.err("ERR_NET_PROTO");
      } else {
        return r.ok(
          cons(
            makeHsstate(
              sansioStageEeDone(),
              hsstateKexHybrid(hs),
              hsstateHsRxSeq(hs),
              hsstateWrappedSec(hs),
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
    } else if (((stage === sansioStageEeDone()) && (typ === 13n))) {
      const cr = parseCertReq(msg);
      if (((cr === null) || ((!(cred === null)) && (!al_truthy(tail(cr)))))) {
        return r.err("ERR_NET_PROTO");
      } else {
        return r.ok(
          cons(
            makeHsstate(
              sansioStageCrDone(),
              hsstateKexHybrid(hs),
              hsstateHsRxSeq(hs),
              hsstateWrappedSec(hs),
              tr1,
              restPs,
              restLen,
              hsstateAlpn(hs),
              null,
              "",
              ("1" + head(cr))
            ),
            r.none()
          )
        );
      }
    } else if ((((stage === sansioStageEeDone()) || (stage === sansioStageCrDone())) && (typ === 11n))) {
      const ders = parseCertMsg(msg);
      if ((ders === null)) {
        return r.err("ERR_NET_PROTO");
      } else {
        return r.ok(
          cons(
            makeHsstate(
              sansioStageCertDone(),
              hsstateKexHybrid(hs),
              hsstateHsRxSeq(hs),
              hsstateWrappedSec(hs),
              tr1,
              restPs,
              restLen,
              hsstateAlpn(hs),
              ders,
              "",
              hsstateCrCtx(hs)
            ),
            r.none()
          )
        );
      }
    } else if (((stage === sansioStageCertDone()) && (typ === 15n))) {
      const cv = parseCertVerifyMsg(msg);
      const ders = hsstateCertDers(hs);
      const hl = tc.tlsCipherHashLen(ctagToCipher(slotbagCtag(bag0)));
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
          if ((!(al_truthy(verifyServerCv(head(cv), tail(cv), pub, thCert))))) {
            return r.err("ERR_NET_PROTO");
          } else {
            return r.ok(
              cons(
                makeHsstate(
                  sansioStageCvDone(),
                  hsstateKexHybrid(hs),
                  hsstateHsRxSeq(hs),
                  hsstateWrappedSec(hs),
                  tr1,
                  restPs,
                  restLen,
                  hsstateAlpn(hs),
                  ders,
                  spkiCanonicalBytes(pub),
                  hsstateCrCtx(hs)
                ),
                r.none()
              )
            );
          }
        }
        return null;
      }
    } else if (((stage === sansioStageCvDone()) && (typ === 20n))) {
      if ((restLen > 0n)) {
        return r.err("ERR_NET_PROTO");
      } else {
        return r.ok(cons(hs, r.some(finishHandshake(ctx, cfg, cred, bag0, hs, msg, tq, loMs, hiMs, outCap))));
      }
    } else {
      return r.err("ERR_NET_PROTO");
    }
  }

  /** Drain all complete 4-byte-framed handshake messages buffered in hs.frag-pieces, joining only once ready. */
  // local
  function drainEncHsMsgs(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, bag0: SlotBag, hs: HsState, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): r.Result<[HsState, r.Option<SansIoStep>], string> {
    const fl = hsstateFragLen(hs);
    if ((fl < 4n)) {
      return r.ok(cons(hs, r.none()));
    } else {
      const mlen = fragPeekMlen(hsstateFragPieces(hs));
      if ((mlen > maxHsFrag())) {
        return r.err("ERR_SIZE");
      } else if ((fl < mlen)) {
        return r.ok(cons(hs, r.none()));
      } else {
        const fb = fragJoin(hsstateFragPieces(hs));
        const msg = al_sub(fb, 0n, mlen);
        const rem = al_wrap((fl - mlen));
        const restPs = ((rem === 0n) ? null : [al_sub(fb, mlen, fl)]);
        const __xar_m = applyEncHsMsg(ctx, cfg, cred, bag0, hs, msg, restPs, rem, tq, loMs, hiMs, outCap);
        if (false) {
          return r.err(e);
        }
        if (false) {
          const __xar_m_2 = tail(pr);
          if (false) {
            return r.ok(pr);
          }
          if (false) {
            return drainEncHsMsgs(ctx, cfg, cred, bag0, head(pr), tq, loMs, hiMs, outCap);
          }
          return null;
        }
        return null;
      }
    }
  }

  /** Decrypt and validate one encrypted server handshake record (type 23), returning its non-empty HS fragment. */
  // local
  function decryptHsFrag(bag0: SlotBag, seq: bigint, fl: bigint, rec: string): r.Result<string, string> {
    const cipher = ctagToCipher(slotbagCtag(bag0));
    const halg = cipherToHalg(cipher);
    const sShs = slotbagS2(bag0);
    const sShk = slotbagS3(bag0);
    if (((al_len(rec) < 22n) ||
      (!(al_at(rec, 0n) === 23n)) ||
      (!(al_at(rec, 1n) === 3n)) ||
      (!(al_at(rec, 2n) === 3n)) ||
      (!(al_wrap((5n + tc.u16BeAt(rec, 3n))) === al_len(rec))) ||
      (tc.u16BeAt(rec, 3n) > maxCiphertext()) ||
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
      const iv = secretSlotHkdfIv12(halg, sShs, sansioHkdfLabel(12n, "iv", ""));
      const inner = ((al_len(iv) === 12n) ? pqc.tlsSlotOpen(cipher, sShk, sansioTlsNonce(iv, seq), hdr, ct) : null);
      if ((inner === null)) {
        return r.err("ERR_TLS_BAD_RECORD_MAC");
      } else {
        const sp = stripInner(inner);
        if (((sp === null) || (!(head(sp) === 22n)))) {
          return r.err("ERR_NET_PROTO");
        } else if (((al_len(tail(sp)) === 0n) || (al_len(tail(sp)) > maxPlaintext()))) {
          return r.err("ERR_NET_PROTO");
        } else if ((al_wrap((fl + al_len(tail(sp)))) > maxHsFrag())) {
          return r.err("ERR_SIZE");
        } else {
          return r.ok(tail(sp));
        }
      }
    }
  }

  /** Decrypt one encrypted server handshake record (type 23) and push its inner HS fragment onto the piece stack. */
  // local
  function stepEncHsRecord(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, bag0: SlotBag, hs: HsState, rec: string, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): r.Result<[HsState, r.Option<SansIoStep>], string> {
    const seq = hsstateHsRxSeq(hs);
    const fl = hsstateFragLen(hs);
    const __xar_m = decryptHsFrag(bag0, seq, fl, rec);
    if (false) {
      return r.err(e);
    }
    if (false) {
      return drainEncHsMsgs(ctx, cfg, cred, bag0, makeHsstate(
        hsstateStage(hs),
        hsstateKexHybrid(hs),
        al_wrap((seq + 1n)),
        hsstateWrappedSec(hs),
        hsstateTranscript(hs),
        fragPiecePush(hsstateFragPieces(hs), frag),
        al_wrap((fl + al_len(frag))),
        hsstateAlpn(hs),
        hsstateCertDers(hs),
        hsstateCvPubkey(hs),
        hsstateCrCtx(hs)
      ), tq, loMs, hiMs, outCap);
    }
    return null;
  }

  /**
   * Zero-reencode fast path for encrypted HS records when dec is nil and hs-state has empty embedded frag-buf:
   * partial fragments update only ctx.(rx-seq, hs-frag-pieces, hs-frag-len) in O(log N); decodes hs-state only once ready.
   */
  // local
  function stepEncHsFast(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, bag0: SlotBag, cseq: bigint, ps0: readonly string[], fl0: bigint, rec: string, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): r.Result<[SansIoCoreCtx, r.Option<[HsState, r.Option<SansIoStep>]>], string> {
    if ((!al_truthy(ctxFragsValidP(ctx)))) {
      return r.err("ERR_STATE");
    } else {
      const __xar_m = decryptHsFrag(bag0, cseq, fl0, rec);
      if (false) {
        return r.err(e);
      }
      if (false) {
        const ps1 = fragPiecePush(ps0, frag);
        const fl1 = al_wrap((fl0 + al_len(frag)));
        const nseq = al_wrap((cseq + 1n));
        if ((fl1 < 4n)) {
          return r.ok(cons(ctxWithFrags(ctx, nseq, ps1, fl1), r.none()));
        } else {
          const mlen = fragPeekMlen(ps1);
          if ((mlen > maxHsFrag())) {
            return r.err("ERR_SIZE");
          } else if ((fl1 < mlen)) {
            return r.ok(cons(ctxWithFrags(ctx, nseq, ps1, fl1), r.none()));
          } else {
            const blob = sansiocorectxHsState(ctx);
            const hs0 = decodeHsState(al_sub(blob, 34n, al_len(blob)));
            if ((hs0 === null)) {
              return r.err("ERR_STATE");
            } else {
              const __xar_m_2 = drainEncHsMsgs(ctx, cfg, cred, bag0, makeHsstate(
    hsstateStage(hs0),
    hsstateKexHybrid(hs0),
    nseq,
    hsstateWrappedSec(hs0),
    hsstateTranscript(hs0),
    ps1,
    fl1,
    hsstateAlpn(hs0),
    hsstateCertDers(hs0),
    hsstateCvPubkey(hs0),
    hsstateCrCtx(hs0)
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
  function ccsRecordP(rec: string): boolean {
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
  function finishEncStep(step: SansIoStep, ctx: SansIoCoreCtx, dec: [SlotBag, HsState] | null, bag0: SlotBag, hs0: HsState | null, cid: bigint, end: bigint, n: bigint, outAcc: string): SansIoStep {
    const __xar_m = step;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepDone")) {
      const ctxRdy = __xar_m.ctx;
      const cfin = __xar_m.outBytes;
      const pinfo = __xar_m.peer;
      if (((end === n) && (al_len(outAcc) === 0n))) {
        return SansStepDone(ctxRdy, cfin, pinfo);
      } else {
        return failStep(ctxRdy, "ERR_NET_PROTO");
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepRetry")) {
      const code = __xar_m.code;
      return SansStepRetry((((dec === null) || (hs0 === null)) ? ctx : ctxWithHs(ctx, bag0, hs0)), code);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepFatal")) {
      const code = __xar_m.code;
      return failStep(ctx, code);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepOk")) {
      const ctx1 = __xar_m.ctx;
      const out1 = __xar_m.outBytes;
      if ((end === n)) {
        return SansStepOk(ctx1, out1, SansEvNone());
      } else {
        return failStep(ctx1, "ERR_NET_PROTO");
      }
    }
    return null;
  }

  /**
   * Loop over one or more concatenated 5-byte-framed handshake records, retaining structured fragments across
   * both batched records and single-record provider calls with zero per-record closure or hs-state re-encoding.
   */
  // local
  function onHsRecordsLoop(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, buf: string, off: bigint, outAcc: string, dec: [SlotBag, HsState] | null, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): SansIoStep {
    const n = al_len(buf);
    const cid = sansiocorectxCtxId(ctx);
    if ((off === n)) {
      return SansStepOk(((dec === null) ? ctx : ctxWithHs(ctx, head(dec), tail(dec))), outAcc, SansEvNone());
    } else if ((al_wrap((off + 5n)) > n)) {
      return failStep(ctx, "ERR_NET_PROTO");
    } else {
      const plen = tc.u16BeAt(buf, al_wrap((off + 3n)));
      const end = al_wrap((al_wrap((off + 5n)) + plen));
      if (((plen > maxCiphertext()) || (end > n))) {
        return failStep(ctx, "ERR_NET_PROTO");
      } else if ((al_truthy(sansiocorectxWiped(ctx)) ||
        (sansiocorectxEpoch(ctx) > 0n) ||
        (sansiocorectxSlotHandle(ctx) <= 0n))) {
        return failStep(ctx, "ERR_STATE");
      } else {
        const rec = al_sub(buf, off, end);
        if (((al_len(outAcc) > 0n) && (!al_truthy(ccsRecordP(rec))))) {
          return failStep(ctx, "ERR_NET_PROTO");
        } else if (al_truthy(ccsRecordP(rec))) {
          if (((dec === null) && (!al_truthy(ctxFragsValidP(ctx))))) {
            return failStep(ctx, "ERR_STATE");
          } else {
            return onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, dec, tq, loMs, hiMs, outCap);
          }
        } else {
          const hsBlob = sansiocorectxHsState(ctx);
          const bagF = ((dec === null) ? decodeSlotBag(hsBlob, 72n) : null);
          const bseq = ((bagF === null) ? -1n : encHsFastSeq(hsBlob));
          const cseq = sansiocorectxRxSeq(ctx);
          if (((dec === null) && (!(bagF === null)) && (bseq >= 0n) && (cseq >= bseq))) {
            const __xar_m = stepEncHsFast(ctx, cfg, cred, bagF, cseq, sansiocorectxHsFragPieces(ctx), sansiocorectxHsFragLen(ctx), rec, tq, loMs, hiMs, outCap);
            if (false) {
              wipeSlotBagBang(bagF);
              return failStep(ctx, e);
            }
            if (false) {
              const __xar_m_2 = tail(fr);
              if (false) {
                return onHsRecordsLoop(head(fr), cfg, cred, buf, end, outAcc, null, tq, loMs, hiMs, outCap);
              }
              if (false) {
                const __xar_m_3 = tail(pr);
                if (false) {
                  return onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, cons(bagF, head(pr)), tq, loMs, hiMs, outCap);
                }
                if (false) {
                  return finishEncStep(step, ctx, null, bagF, null, cid, end, n, outAcc);
                }
                return null;
              }
              return null;
            }
            return null;
          } else {
            const cur = ((dec === null) ? decodeCtxHs(ctx) : dec);
            if ((cur === null)) {
              return failStep(ctx, "ERR_STATE");
            } else {
              const bag0 = head(cur);
              const hs = tail(cur);
              if (((hsstateStage(hs) === sansioStageChSent()) || (hsstateStage(hs) === sansioStageHrrSent()))) {
                const __xar_m = stepServerHello(ctx, cfg, bag0, hs, rec, outCap);
                if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepOk")) {
                  const ctx1 = __xar_m.ctx;
                  const out1 = __xar_m.outBytes;
                  return onHsRecordsLoop(ctx1, cfg, cred, buf, end, ((al_len(out1) === 0n) ? outAcc : (outAcc + out1)), null, tq, loMs, hiMs, outCap);
                }
                if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepDone")) {
                  const ctxRdy = __xar_m.ctx;
                  return failStep(ctxRdy, "ERR_NET_PROTO");
                }
                if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepRetry")) {
                  const ctxR = __xar_m.ctx;
                  const code = __xar_m.code;
                  return SansStepRetry(ctxR, code);
                }
                if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepFatal")) {
                  const fid = __xar_m.ctxId;
                  const code = __xar_m.code;
                  return SansStepFatal(fid, code);
                }
                return null;
              } else {
                const __xar_m = stepEncHsRecord(ctx, cfg, cred, bag0, hs, rec, tq, loMs, hiMs, outCap);
                if (false) {
                  wipeSlotBagBang(bag0);
                  return failStep(ctx, e);
                }
                if (false) {
                  const __xar_m_2 = tail(pr);
                  if (false) {
                    return onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, cons(bag0, head(pr)), tq, loMs, hiMs, outCap);
                  }
                  if (false) {
                    return finishEncStep(step, ctx, dec, bag0, hs, cid, end, n, outAcc);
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
  export function sansioOnHsRecordMtls(ctx: SansIoCoreCtx, cfg: SansIoCfg, cred: SansIoClientCred | null, recBytes: string, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): SansIoStep {
    if ((al_len(recBytes) <= 0n)) {
      sansioWipeCtxSlotsBang(ctx);
      return SansStepFatal(sansiocorectxCtxId(ctx), "ERR_NET_PROTO");
    } else {
      const multi = (
        al_bool((al_len(recBytes) >= 5n)) &&
        al_bool((al_wrap((5n + tc.u16BeAt(recBytes, 3n))) < al_len(recBytes)))
      );
      const minCap = ((cred === null) ? 352n : al_wrap((432n + al_len(sansioclientcredCertDer(cred)))));
      if ((al_truthy(multi) && (outCap < minCap))) {
        return SansStepRetry(ctx, "ERR_SIZE");
      } else {
        return onHsRecordsLoop(ctx, cfg, cred, recBytes, 0n, "", null, tq, loMs, hiMs, outCap);
      }
    }
  }

  /** Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight). */
  export function sansioOnHsRecord(ctx: SansIoCoreCtx, cfg: SansIoCfg, recBytes: string, tq: bigint, loMs: bigint, hiMs: bigint, outCap: bigint): SansIoStep {
    return sansioOnHsRecordMtls(ctx, cfg, null, recBytes, tq, loMs, hiMs, outCap);
  }

  /** Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body. */
  // local
  function validNstLoop(body: string, off: bigint, n: bigint, cnt: bigint): boolean {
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
          if (((tlen <= 0n) || (parseExtsExact(msg, al_wrap((al_wrap((tOff + 2n)) + tlen))) === null))) {
            return null;
          } else {
            return validNstLoop(body, end, n, al_wrap((cnt + 1n)));
          }
        }
      }
    }
  }

  /** True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly). */
  // local
  function validNstP(body: string): boolean {
    return validNstLoop(body, 0n, al_len(body), 0n);
  }

  /**
   * Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
   * Uses cached epoch RX key/IV/AES-GCM schedule with zero-copy in-place RFC 8446 §5.4 padding strip inside
   * secret-slot-tls13-open; advances rx-seq (or rotates RX half on KeyUpdate); wipes on fatal error/alert.
   */
  export function sansioOpenApp(ctx: SansIoCoreCtx, recBytes: string, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const pairSl = sansiocorectxSlotHandle(ctx);
    const stag = readySlotStag(ctx);
    if ((stag <= 0n)) {
      return failStep(ctx, "ERR_STATE");
    } else if (((sansiocorectxRxSeq(ctx) < 0n) || (sansiocorectxRxSeq(ctx) >= sansiocorectxAeadLimit(ctx)))) {
      return failStep(ctx, "ERR_LIMIT");
    } else if (((al_len(recBytes) < 22n) ||
      (!(al_at(recBytes, 0n) === 23n)) ||
      (!(al_at(recBytes, 1n) === 3n)) ||
      (!(al_at(recBytes, 2n) === 3n)) ||
      (!(al_wrap((5n + tc.u16BeAt(recBytes, 3n))) === al_len(recBytes))) ||
      (tc.u16BeAt(recBytes, 3n) > maxCiphertext()))) {
      return failStep(ctx, "ERR_NET_PROTO");
    } else {
      const sp = secretSlotTls13Open(stag, pairSl, sansiocorectxRxSeq(ctx), recBytes);
      if ((sp === null)) {
        return failStep(ctx, "ERR_TLS_BAD_RECORD_MAC");
      } else {
        const ict = head(sp);
        const body = tail(sp);
        if ((ict === 0n)) {
          return failStep(ctx, "ERR_NET_PROTO");
        } else {
          const ctxNext = makeSansiocorectx(
            cid,
            sansiocorectxEpoch(ctx),
            sansiocorectxTxSeq(ctx),
            al_wrap((sansiocorectxRxSeq(ctx) + 1n)),
            sansiocorectxAeadLimit(ctx),
            sansiocorectxSuiteId(ctx),
            null,
            pairSl,
            "",
            null,
            0n
          );
          if ((ict === 23n)) {
            if ((al_len(body) > maxPlaintext())) {
              return failStep(ctx, "ERR_NET_PROTO");
            } else if ((al_len(body) > outCap)) {
              return SansStepRetry(ctx, "ERR_SIZE");
            } else {
              return SansStepOk(ctxNext, body, SansEvPlaintext(body));
            }
          } else if ((ict === 21n)) {
            if ((!(al_len(body) === 2n))) {
              return failStep(ctx, "ERR_NET_PROTO");
            } else {
              const lvl = al_at(body, 0n);
              const desc = al_at(body, 1n);
              if ((!((lvl === 1n) || (lvl === 2n)))) {
                return failStep(ctx, "ERR_NET_PROTO");
              } else if ((desc === 0n)) {
                return SansStepOk(ctxNext, "", SansEvCloseNotify());
              } else if (((lvl === 1n) && (desc === 90n))) {
                return SansStepOk(ctxNext, "", SansEvNone());
              } else {
                const ctxW = sansioScrubCtxBang(ctxNext);
                return SansStepOk(ctxW, "", SansEvFatalAlert(desc));
              }
            }
          } else if ((ict === 22n)) {
            if (((al_len(body) === 5n) &&
              (al_at(body, 0n) === 24n) &&
              (tc.u24BeAt(body, 1n) === 1n) &&
              (al_at(body, 4n) <= 1n))) {
              const req = al_bool((al_at(body, 4n) === 1n));
              const cipher = ctagToCipher(stag);
              const hl = tc.tlsCipherHashLen(cipher);
              const halg = cipherToHalg(cipher);
              const txSec = secretSlotSlice(pairSl, 0n, hl);
              const rxSec = secretSlotSlice(pairSl, hl, hl);
              const nrxSec = (
                (rxSec > 0n)
                  ? secretSlotHkdfExpand(halg, rxSec, sansioHkdfLabel(hl, "traffic upd", ""), hl)
                  : 0n
              );
              const newPair = (((txSec > 0n) && (nrxSec > 0n)) ? secretSlotConcat(txSec, nrxSec) : 0n);
              const _w = pqc.tlsSlotWipeAllBang(txSec, rxSec, nrxSec, 0n);
              if ((newPair <= 0n)) {
                return failStep(ctx, "ERR_STATE");
              } else {
                secretSlotWipeBang(pairSl);
                const ctxKu = makeSansiocorectx(
                  cid,
                  al_wrap((sansiocorectxEpoch(ctx) + 1n)),
                  sansiocorectxTxSeq(ctx),
                  0n,
                  sansiocorectxAeadLimit(ctx),
                  sansiocorectxSuiteId(ctx),
                  null,
                  newPair,
                  "",
                  null,
                  0n
                );
                return SansStepOk(ctxKu, "", SansEvKeyUpdate(req));
              }
            } else if (al_truthy(validNstP(body))) {
              return SansStepOk(ctxNext, "", SansEvNone());
            } else {
              return failStep(ctx, "ERR_NET_PROTO");
            }
          } else {
            return failStep(ctx, "ERR_NET_PROTO");
          }
        }
      }
    }
  }

  /** Seal an inner plaintext with content type ict using cached TX key/IV/AES-GCM schedule for pair-slot at tx-seq. */
  // local
  function sealInnerRecord(ctx: SansIoCoreCtx, ict: bigint, body: string, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const pairSl = sansiocorectxSlotHandle(ctx);
    const need = al_wrap((22n + al_len(body)));
    if ((al_truthy(sansiocorectxWiped(ctx)) || (pairSl <= 0n))) {
      return failStep(ctx, "ERR_STATE");
    } else if ((sansiocorectxEpoch(ctx) < 1n)) {
      return SansStepRetry(ctx, "ERR_STATE");
    } else {
      const stag = readySlotStag(ctx);
      if ((stag <= 0n)) {
        return failStep(ctx, "ERR_STATE");
      } else if (((sansiocorectxTxSeq(ctx) < 0n) || (sansiocorectxTxSeq(ctx) >= sansiocorectxAeadLimit(ctx)))) {
        return failStep(ctx, "ERR_LIMIT");
      } else if ((al_len(body) > maxPlaintext())) {
        return failStep(ctx, "ERR_SIZE");
      } else if ((outCap < need)) {
        return SansStepRetry(ctx, "ERR_SIZE");
      } else {
        const wire = secretSlotTls13Seal(stag, pairSl, sansiocorectxTxSeq(ctx), ict, body);
        if ((!(al_len(wire) === need))) {
          return failStep(ctx, "ERR_STATE");
        } else {
          return SansStepOk(
            makeSansiocorectx(
              cid,
              sansiocorectxEpoch(ctx),
              al_wrap((sansiocorectxTxSeq(ctx) + 1n)),
              sansiocorectxRxSeq(ctx),
              sansiocorectxAeadLimit(ctx),
              sansiocorectxSuiteId(ctx),
              null,
              pairSl,
              "",
              null,
              0n
            ),
            wire,
            SansEvNone()
          );
        }
      }
    }
  }

  /** Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap. */
  export function sansioSealApp(ctx: SansIoCoreCtx, pt: string, outCap: bigint): SansIoStep {
    return sealInnerRecord(ctx, 23n, pt, outCap);
  }

  /** Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing. */
  export function sansioSealKeyUpdate(ctx: SansIoCoreCtx, updateReq: boolean, outCap: bigint): SansIoStep {
    const cid = sansiocorectxCtxId(ctx);
    const pairSl = sansiocorectxSlotHandle(ctx);
    const kuBody = hsMsg(24n, bytesByte((al_truthy(updateReq) ? 1n : 0n)));
    if ((!al_truthy(sansioCtxSlotsLiveP(ctx)))) {
      return failStep(ctx, "ERR_STATE");
    } else if ((outCap < 27n)) {
      return SansStepRetry(ctx, "ERR_SIZE");
    } else {
      const __xar_m = sealInnerRecord(ctx, 22n, kuBody, outCap);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepOk")) {
        const wire = __xar_m.outBytes;
        const cipher = readySlotCipher(sansiocorectxSuiteId(ctx), secretSlotLen(pairSl));
        const hl = tc.tlsCipherHashLen(cipher);
        const halg = cipherToHalg(cipher);
        const txSec = secretSlotSlice(pairSl, 0n, hl);
        const rxSec = secretSlotSlice(pairSl, hl, hl);
        const ntxSec = (
          (txSec > 0n)
            ? secretSlotHkdfExpand(halg, txSec, sansioHkdfLabel(hl, "traffic upd", ""), hl)
            : 0n
        );
        const newPair = (((ntxSec > 0n) && (rxSec > 0n)) ? secretSlotConcat(ntxSec, rxSec) : 0n);
        const _w = pqc.tlsSlotWipeAllBang(txSec, rxSec, ntxSec, 0n);
        if ((newPair <= 0n)) {
          return failStep(ctx, "ERR_STATE");
        } else {
          secretSlotWipeBang(pairSl);
          return SansStepOk(
            makeSansiocorectx(
              cid,
              al_wrap((sansiocorectxEpoch(ctx) + 1n)),
              0n,
              sansiocorectxRxSeq(ctx),
              sansiocorectxAeadLimit(ctx),
              sansiocorectxSuiteId(ctx),
              null,
              newPair,
              "",
              null,
              0n
            ),
            wire,
            SansEvNone()
          );
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepRetry")) {
        const ctxR = __xar_m.ctx;
        const code = __xar_m.code;
        return SansStepRetry(ctxR, code);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepFatal")) {
        const fid = __xar_m.ctxId;
        const code = __xar_m.code;
        return SansStepFatal(fid, code);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SansStepDone")) {
        return failStep(ctx, "ERR_STATE");
      }
      return null;
    }
  }

  /** Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key. */
  export function sansioSealCloseNotify(ctx: SansIoCoreCtx, outCap: bigint): SansIoStep {
    if ((!al_truthy(sansioCtxSlotsLiveP(ctx)))) {
      return failStep(ctx, "ERR_STATE");
    } else {
      return sealInnerRecord(ctx, 21n, (bytesByte(1n) + bytesByte(0n)), outCap);
    }
  }

  /** Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx. */
  export function sansioScrubCtxBang(ctx: SansIoCoreCtx): SansIoCoreCtx {
    const _w = sansioWipeCtxSlotsBang(ctx);
    return makeSansiocorectx(
      sansiocorectxCtxId(ctx),
      sansiocorectxEpoch(ctx),
      sansiocorectxTxSeq(ctx),
      sansiocorectxRxSeq(ctx),
      sansiocorectxAeadLimit(ctx),
      sansiocorectxSuiteId(ctx),
      true,
      0n,
      "",
      null,
      0n
    );
  }

  /** Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share). */
  // local
  function buildServerHelloMsg(shRand: string, cipher: bigint, grp: bigint, share: string): string {
    const exts = (tlsExt(43n, (bytesByte(3n) + bytesByte(4n))) + tlsExt(51n, encodeKeyShareEntry(grp, share)));
    const sb: Strbuf = strbufNew(al_wrap((48n + al_len(exts)))); // !unique
    const sb_2: Strbuf = strbufPushByteBang(strbufPushByteBang(sb, 3n), 3n); // !unique
    const sb_3: Strbuf = strbufPushByteBang(strbufPushStrBang(sb_2, shRand), 0n); // !unique
    const sb_4: Strbuf = strbufPushByteBang(pushU16Be(sb_3, cipher), 0n); // !unique
    const sb_5: Strbuf = strbufPushStrBang(pushU16Be(sb_4, al_len(exts)), exts); // !unique
    return hsMsg(2n, strbufToStr(sb_5));
  }

  /** Build an RFC 8446 Certificate handshake message from DER cert list. */
  // local
  /** @unique sb: !strbuf */
  function buildCertEntriesLoop(ders: readonly string[], sb: Strbuf): string {
    if ((ders === null)) {
      return strbufToStr(sb);
    } else {
      const d = head(ders);
      const s1: Strbuf = pushU16Be(strbufPushStrBang(pushU24Be(sb, al_len(d)), d), 0n); // !unique
      return buildCertEntriesLoop(tail(ders), s1);
    }
  }

  /** Encode an RFC 8446 Certificate handshake message with empty context. */
  // local
  function buildCertMsg(ders: readonly string[]): string {
    const entries = buildCertEntriesLoop(ders, strbufNew(256n));
    const sb: Strbuf = strbufPushStrBang(
      pushU24Be(strbufPushByteBang(strbufNew(al_wrap((4n + al_len(entries)))), 0n), al_len(entries)),
      entries
    ); // !unique
    return hsMsg(11n, strbufToStr(sb));
  }

  /** Parse ClientHello record header & first key_share entry with full bounds checks. */
  // local
  function extractChFirstKex(chRec: string): r.Result<[string, bigint, string], string> {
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
              const exts = parseExtsExact(chMsg, extOff);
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
  export function sansioBuildServerFlight(chRec: string, cipher: bigint, alpn: string, certDers: readonly string[], ed25519Seed32: string, srvSeed32: string): r.Result<[string, [string, string]], string> {
    if (((!(al_len(ed25519Seed32) === 32n)) || (!(al_len(srvSeed32) === 32n)) || (certDers === null))) {
      return r.err("ERR_ARG");
    } else {
      const __xar_m = extractChFirstKex(chRec);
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
          (grp === grpX25519Mlkem768())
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
          const shMsg = buildServerHelloMsg(shRand, cipher, grp, sShare);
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
          const eeExts = buildAlpnExt(alpn);
          const eeMsg = hsMsg(8n, (tc.bytesU16Be(al_len(eeExts)) + eeExts));
          const certMsg = buildCertMsg(certDers);
          const trCert = (trSh + (eeMsg + certMsg));
          const thCert = tc.tlsHash(hl, trCert);
          const cvInput = ("                                                                " + ("TLS 1.3, server CertificateVerify" + (bytesByte(0n) + thCert)));
          const __xar_m_3 = c.ed25519Sign(ed25519Seed32, cvInput);
          if (false) {
            return r.err("ERR_STATE");
          }
          if (false) {
            const cvMsg = hsMsg(15n, (tc.bytesU16Be(2055n) + (tc.bytesU16Be(al_len(cvSig)) + cvSig)));
            const trCv = (trCert + cvMsg);
            const thCv = tc.tlsHash(hl, trCv);
            const sfk = tc.hkdfExpandLabelH(hl, sHs, "finished", "", hl);
            const sfinMsg = hsMsg(20n, tc.tlsHmac(hl, sfk, thCv));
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
              const ct = pqc.tlsSlotSeal(cipher, skeySl, sansioTlsNonce(siv, 0n), aad, inner);
              const _w = secretSlotWipeBang(skeySl);
              if ((!(al_len(ct) === al_wrap((al_len(inner) + 16n))))) {
                return r.err("ERR_STATE");
              } else {
                return r.ok(cons((sansioBuildRecord(22n, 3n, shMsg) + (aad + ct)), cons(sAp, cAp)));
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
  export function sansioSelfTestFixture(): [string, string] {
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
      const __xar_m = sansioX509PubkeyPin(xext.pked25519(edPub));
      if (false) {
        return p;
      }
      if (false) {
        return "";
      }
      return null;
    })();
    const cfg = makeSansiocfg(3n, 1n, "selftest.lan", "http/1.1", null, [pin32], 100n);
    const __xar_m = sansioInitCh(cfg, cliSeed32, 4096n);
    if (false) {
      return cons("", "");
    }
    if (false) {
      const _w = sansioScrubCtxBang(head(initPr));
      const __xar_m_2 = sansioBuildServerFlight(tail(initPr), sansioCsAes128Gcm(), "http/1.1", [certDer], srvEdSeed, srvKexSeed);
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

}


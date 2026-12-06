// [Alien pure view (ts) | 293 fns, 25 structs | 46 effectful]
// effects: spawn=5
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
function al_equal(a: any, b: any): any { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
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
function al_len(v: any): any { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

import * as acr_net from "./acr_net";

import * as tls from "./acr_tls";

import * as sup from "./acr_supervisor";

export namespace acr_quic {
  // export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-connect, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

  /** Encode the low 8 bits of v as one byte. */
  // local
  function b1(v: bigint): string {
    return bytesByte((v & 255n));
  }

  /** Encode the low 16 bits of v big-endian. */
  // local
  function be16(v: bigint): string {
    return (b1((v >> 8n)) + b1(v));
  }

  /** Encode the low 24 bits of v big-endian (handshake message lengths). */
  // local
  function be24(v: bigint): string {
    return (b1((v >> 16n)) + b1((v >> 8n)) + b1(v));
  }

  /** Encode the low 32 bits of v big-endian. */
  // local
  function be32(v: bigint): string {
    return (be16((v >> 16n)) + be16(v));
  }

  /** Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number). */
  // local
  function be64(v: bigint): string {
    return (be32((v >> 32n)) + be32(v));
  }

  /** Read a big-endian 24-bit integer at offset i. */
  // local
  function rd24(s: string, i: bigint): bigint {
    return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
  }

  /** Read a big-endian 32-bit integer at offset i. */
  // local
  function rd32(s: string, i: bigint): bigint {
    return (al_wrap((rd24(s, i) << 8n)) | al_at(s, al_wrap((i + 3n))));
  }

  /** Fold a bounded big-endian byte span into an integer for packet numbers and varints. */
  // local
  function beInt(s: string, i: bigint, end: bigint, acc: bigint): bigint {
    if ((i >= end)) {
      return acc;
    } else {
      return beInt(s, al_wrap((i + 1n)), end, (al_wrap((acc << 8n)) | al_at(s, i)));
    }
  }

  /** Accumulate n copies of byte b into chunk list acc. */
  // local
  function repLoop(n: bigint, b: string, acc: readonly string[]): string {
    if ((n <= 0n)) {
      return bytesConcat(acc);
    } else {
      return repLoop(al_wrap((n - 1n)), b, cons(b, acc));
    }
  }

  /** Build n zero bytes for padding, nonces and HKDF inputs. */
  // local
  function zeros(n: bigint): string {
    if ((n <= 0n)) {
      return "";
    } else {
      return zerosPos(n);
    }
  }

  /** n > 0 zero bytes built from 8-byte chunks. */
  // local
  function zerosPos(n: bigint): string {
    return repLoop((n >> 3n), bytesU64(0n), [al_sub(bytesU64(0n), 0n, (n & 7n))]);
  }

  /** XOR two byte strings over the length of a, building the result back to front. */
  // local
  function xorLoop(a: string, b: string, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      return xorLoop(a, b, al_wrap((i - 1n)), cons(b1((al_at(a, i) ^ al_at(b, i))), acc));
    }
  }

  /** XOR equal-length byte strings (nonce construction and header protection masks). */
  // local
  function xorBytes(a: string, b: string): string {
    return xorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
  }

  /** Accumulate byte differences so the comparison time depends only on the length. */
  // local
  function ctEqLoop(a: string, b: string, i: bigint, d: bigint): boolean {
    if ((i >= al_len(a))) {
      return al_bool((d === 0n));
    } else {
      return ctEqLoop(a, b, al_wrap((i + 1n)), (d | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time equality for Finished verification. */
  // local
  function ctEq(a: string, b: string): boolean {
    return ((al_len(a) === al_len(b)) ? ctEqLoop(a, b, 0n, 0n) : null);
  }

  /** Smaller of two fixnums. */
  // local
  function imin(a: bigint, b: bigint): bigint {
    if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Larger of two fixnums. */
  // local
  function imax(a: bigint, b: bigint): bigint {
    if ((a > b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Lowercase hex digit for a nibble. */
  // local
  function hexNib(v: bigint): string {
    return bytesByte(((v < 10n) ? al_wrap((48n + v)) : al_wrap((87n + v))));
  }

  /** Hex-encode s from the end so the chunk list comes out in order. */
  // local
  function hexLoop(s: string, i: bigint, acc: readonly string[]): string {
    if ((i < 0n)) {
      return bytesConcat(acc);
    } else {
      return hexLoop(s, al_wrap((i - 1n)), cons(hexNib((al_at(s, i) >> 4n)), cons(hexNib((al_at(s, i) & 15n)), acc)));
    }
  }

  /** Lowercase hex encoding of a byte string, used by tests and diagnostics. */
  export function quicHex(s: string): string {
    return hexLoop(s, al_wrap((al_len(s) - 1n)), null);
  }

  /** Decode one hex digit to 0..15, or -1 when invalid. */
  // local
  function unhexVal(c: bigint): bigint {
    if (((c >= 48n) && (c <= 57n))) {
      return al_wrap((c - 48n));
    } else if (((c >= 97n) && (c <= 102n))) {
      return al_wrap((c - 87n));
    } else if (((c >= 65n) && (c <= 70n))) {
      return al_wrap((c - 55n));
    } else {
      return -1n;
    }
  }

  /** Decode hex pairs from offset i, failing on any invalid digit. */
  // local
  function unhexLoop(s: string, i: bigint, acc: readonly string[]): string | null {
    if ((i >= al_len(s))) {
      return bytesConcat(reverse(acc));
    } else {
      const h = unhexVal(al_at(s, i));
      const l = unhexVal(al_at(s, al_wrap((i + 1n))));
      if (((h < 0n) || (l < 0n))) {
        return null;
      } else {
        return unhexLoop(s, al_wrap((i + 2n)), cons(b1((al_wrap((h << 4n)) | l)), acc));
      }
    }
  }

  /** Decode a hex string to bytes, or nil for odd length or invalid digits. */
  export function quicUnhex(s: string): string | null {
    if (((al_len(s) & 1n) === 1n)) {
      return null;
    } else {
      return unhexLoop(s, 0n, null);
    }
  }

  /** Decode a trusted constant hex string, failing loudly on a typo. */
  // local
  function hexc(s: string): string {
    const r = quicUnhex(s);
    if ((r === null)) {
      throw new Error("acr_quic: bad hex constant");
    } else {
      return r;
    }
  }

  /** Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1). */
  // local
  function vlqCeiling(): bigint {
    return 1152921504606846975n;
  }

  /** Minimal encoded size of v in bytes (1, 2, 4 or 8). */
  export function quicVlqLen(v: bigint): bigint {
    if ((v < 64n)) {
      return 1n;
    } else if ((v < 16384n)) {
      return 2n;
    } else if ((v < 1073741824n)) {
      return 4n;
    } else {
      return 8n;
    }
  }

  /** Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling. */
  export function quicVlqEncode(v: bigint): string | null {
    if (((v < 0n) || (v > vlqCeiling()))) {
      return null;
    } else if ((v < 64n)) {
      return b1(v);
    } else if ((v < 16384n)) {
      return be16((v | 16384n));
    } else if ((v < 1073741824n)) {
      return be32((v | 2147483648n));
    } else {
      return (be32(((v >> 32n) | 3221225472n)) + be32(v));
    }
  }

  /** Encode a varint the implementation produced itself; an out-of-range value is a bug. */
  // local
  function vlq(v: bigint): string {
    const e = quicVlqEncode(v);
    if ((e === null)) {
      throw new Error("acr_quic: varint out of range");
    } else {
      return e;
    }
  }

  /** Encoded size announced by the two high bits of the first byte. */
  // local
  function vlqSizeAt(s: string, off: bigint): bigint {
    return al_wrap((1n << ((al_at(s, off) >> 6n) & 63n)));
  }

  /** True when a complete varint fits before end and its value stays within the fixnum ceiling. */
  // local
  function vlqOk(s: string, off: bigint, end: bigint): boolean {
    return (
      al_bool((off >= 0n)) &&
      (
        al_bool((off < end)) &&
        (
          al_bool((al_wrap((off + vlqSizeAt(s, off))) <= end)) &&
          (al_bool((al_at(s, off) < 192n)) || al_bool(((al_at(s, off) & 63n) < 16n)))
        )
      )
    );
  }

  /** Value of the varint at off (caller has checked vlq-ok). */
  // local
  function vlqAt(s: string, off: bigint): bigint {
    return beInt(s, al_wrap((off + 1n)), al_wrap((off + vlqSizeAt(s, off))), (al_at(s, off) & 63n));
  }

  /** Decode a varint at off as (value . next-offset), or nil when truncated or overflowing. */
  export function quicVlqDecode(s: string, off: bigint): [bigint, bigint] | null {
    if (al_truthy(vlqOk(s, off, al_len(s)))) {
      return cons(vlqAt(s, off), al_wrap((off + vlqSizeAt(s, off))));
    } else {
      return null;
    }
  }

  /** Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types). */
  export function quicVlqDecodeMin(s: string, off: bigint): [bigint, bigint] | null {
    if ((al_truthy(vlqOk(s, off, al_len(s))) && (vlqSizeAt(s, off) === quicVlqLen(vlqAt(s, off))))) {
      return cons(vlqAt(s, off), al_wrap((off + vlqSizeAt(s, off))));
    } else {
      return null;
    }
  }

  /** Read n consecutive varints before end as (values . next-offset), or nil when malformed. */
  // local
  function vlqs(s: string, off: bigint, end: bigint, n: bigint, acc: readonly bigint[]): [readonly bigint[], bigint] | null {
    if ((n <= 0n)) {
      return cons(reverse(acc), off);
    } else if (al_truthy(vlqOk(s, off, end))) {
      return vlqs(s, al_wrap((off + vlqSizeAt(s, off))), end, al_wrap((n - 1n)), cons(vlqAt(s, off), acc));
    } else {
      return null;
    }
  }

  /** Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet. */
  export function quicPnEncodeLen(pn: bigint, largestAcked: bigint): bigint {
    const num = ((largestAcked < 0n) ? al_wrap((pn + 1n)) : al_wrap((pn - largestAcked)));
    if ((num < 128n)) {
      return 1n;
    } else if ((num < 32768n)) {
      return 2n;
    } else if ((num < 8388608n)) {
      return 3n;
    } else {
      return 4n;
    }
  }

  /** Recover a full packet number from its truncated nbits encoding (RFC 9000 Appendix A.3). */
  export function quicPnDecode(largest: bigint, truncated: bigint, nbits: bigint): bigint {
    const expected = ((largest < 0n) ? 0n : ((largest >= vlqCeiling()) ? vlqCeiling() : al_wrap((largest + 1n))));
    const win = al_wrap((1n << (imax(1n, imin(32n, nbits)) & 63n)));
    const hwin = (win >> 1n);
    const mask = al_wrap((win - 1n));
    const cand = (al_wrap((expected - (expected & mask))) | truncated);
    if (((cand <= al_wrap((expected - hwin))) && (cand < al_wrap((vlqCeiling() - win))))) {
      return al_wrap((cand + win));
    } else if (((al_wrap((cand - hwin)) > expected) && (cand >= win))) {
      return al_wrap((cand - win));
    } else {
      return cand;
    }
  }

  /** Low n bytes of pn, big-endian. */
  // local
  function pnBytes(pn: bigint, n: bigint): string {
    return al_sub(be32(pn), al_wrap((4n - n)), 4n);
  }

  /**
   * QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
   * wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
   */
  export type QFrame = { tag: "FPadding"; n: bigint } | { tag: "FPing" } | { tag: "FAck"; delay: bigint; ranges: readonly [bigint, bigint][] } | { tag: "FResetStream"; sid: bigint; code: bigint; final: bigint } | { tag: "FStopSending"; sid: bigint; code: bigint } | { tag: "FCrypto"; off: bigint; data: string } | { tag: "FNewToken"; token: string } | { tag: "FStream"; sid: bigint; off: bigint; data: string; fin: boolean } | { tag: "FMaxData"; limit: bigint } | { tag: "FMaxStreamData"; sid: bigint; limit: bigint } | { tag: "FMaxStreams"; bidi: boolean; limit: bigint } | { tag: "FBlocked"; kind: bigint; sid: bigint; limit: bigint } | { tag: "FPathChallenge"; data: string } | { tag: "FPathResponse"; data: string } | { tag: "FConnClose"; app: boolean; code: bigint; ftype: bigint; reason: string } | { tag: "FHandshakeDone" };
  export function FPadding(n: bigint): QFrame { return { tag: "FPadding", n }; }
  export function FPing(): QFrame { return { tag: "FPing" }; }
  export function FAck(delay: bigint, ranges: readonly [bigint, bigint][]): QFrame { return { tag: "FAck", delay, ranges }; }
  export function FResetStream(sid: bigint, code: bigint, final: bigint): QFrame { return { tag: "FResetStream", sid, code, final }; }
  export function FStopSending(sid: bigint, code: bigint): QFrame { return { tag: "FStopSending", sid, code }; }
  export function FCrypto(off: bigint, data: string): QFrame { return { tag: "FCrypto", off, data }; }
  export function FNewToken(token: string): QFrame { return { tag: "FNewToken", token }; }
  export function FStream(sid: bigint, off: bigint, data: string, fin: boolean): QFrame { return { tag: "FStream", sid, off, data, fin }; }
  export function FMaxData(limit: bigint): QFrame { return { tag: "FMaxData", limit }; }
  export function FMaxStreamData(sid: bigint, limit: bigint): QFrame { return { tag: "FMaxStreamData", sid, limit }; }
  export function FMaxStreams(bidi: boolean, limit: bigint): QFrame { return { tag: "FMaxStreams", bidi, limit }; }
  export function FBlocked(kind: bigint, sid: bigint, limit: bigint): QFrame { return { tag: "FBlocked", kind, sid, limit }; }
  export function FPathChallenge(data: string): QFrame { return { tag: "FPathChallenge", data }; }
  export function FPathResponse(data: string): QFrame { return { tag: "FPathResponse", data }; }
  export function FConnClose(app: boolean, code: bigint, ftype: bigint, reason: string): QFrame { return { tag: "FConnClose", app, code, ftype, reason }; }
  export function FHandshakeDone(): QFrame { return { tag: "FHandshakeDone" }; }

  /** Encode the additional ACK ranges as gap/length varint pairs after the first range. */
  // local
  function encAckRanges(prevLo: bigint, rs: readonly [bigint, bigint][], acc: readonly string[]): string {
    if ((rs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      const hi = head(head(rs));
      const lo = tail(head(rs));
      return encAckRanges(lo, tail(rs), cons((vlq(al_wrap((al_wrap((prevLo - hi)) - 2n))) + vlq(al_wrap((hi - lo)))), acc));
    }
  }

  /** Encode an ACK frame (type 0x02) from descending ranges. */
  // local
  function encAck(delay: bigint, rs: readonly [bigint, bigint][]): string {
    const hi = head(head(rs));
    const lo = tail(head(rs));
    return (b1(2n) + vlq(hi) + vlq(delay) + vlq(al_wrap((al_len(rs) - 1n))) + vlq(al_wrap((hi - lo))) + encAckRanges(lo, tail(rs), null));
  }

  /** Wire encoding of one frame; STREAM frames always carry an explicit length. */
  export function quicEncodeFrame(f: QFrame): string {
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPadding")) {
      const n = __xar_m.n;
      return zeros(n);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPing")) {
      return b1(1n);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FAck")) {
      const delay = __xar_m.delay;
      const rs = __xar_m.ranges;
      return encAck(delay, rs);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FResetStream")) {
      const sid = __xar_m.sid;
      const code = __xar_m.code;
      const fin = __xar_m.final;
      return (b1(4n) + vlq(sid) + vlq(code) + vlq(fin));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FStopSending")) {
      const sid = __xar_m.sid;
      const code = __xar_m.code;
      return (b1(5n) + vlq(sid) + vlq(code));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FCrypto")) {
      const off = __xar_m.off;
      const d = __xar_m.data;
      return (b1(6n) + vlq(off) + vlq(al_len(d)) + d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FNewToken")) {
      const tk = __xar_m.token;
      return (b1(7n) + vlq(al_len(tk)) + tk);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FStream")) {
      const sid = __xar_m.sid;
      const off = __xar_m.off;
      const d = __xar_m.data;
      const fin = __xar_m.fin;
      return (b1((10n | (((off > 0n) ? 4n : 0n) | (al_truthy(fin) ? 1n : 0n)))) + vlq(sid) + ((off > 0n) ? vlq(off) : "") + vlq(al_len(d)) + d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxData")) {
      const n = __xar_m.limit;
      return (b1(16n) + vlq(n));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxStreamData")) {
      const sid = __xar_m.sid;
      const n = __xar_m.limit;
      return (b1(17n) + vlq(sid) + vlq(n));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxStreams")) {
      const bidi = __xar_m.bidi;
      const n = __xar_m.limit;
      return (b1((al_truthy(bidi) ? 18n : 19n)) + vlq(n));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FBlocked")) {
      const kind = __xar_m.kind;
      const sid = __xar_m.sid;
      const n = __xar_m.limit;
      if ((kind === 21n)) {
        return (b1(21n) + vlq(sid) + vlq(n));
      } else {
        return (b1(kind) + vlq(n));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPathChallenge")) {
      const d = __xar_m.data;
      return (b1(26n) + d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPathResponse")) {
      const d = __xar_m.data;
      return (b1(27n) + d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FConnClose")) {
      const app = __xar_m.app;
      const code = __xar_m.code;
      const ft = __xar_m.ftype;
      const reason = __xar_m.reason;
      if (al_truthy(app)) {
        return (b1(29n) + vlq(code) + vlq(al_len(reason)) + reason);
      } else {
        return (b1(28n) + vlq(code) + vlq(ft) + vlq(al_len(reason)) + reason);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FHandshakeDone")) {
      return b1(30n);
    }
    return null;
  }

  /** Encode frames into chunks, preserving order. */
  // local
  function encFramesLoop(fs: readonly QFrame[], acc: readonly string[]): string {
    if ((fs === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return encFramesLoop(tail(fs), cons(quicEncodeFrame(head(fs)), acc));
    }
  }

  /** Concatenated wire encoding of a frame list (a packet payload). */
  export function quicEncodeFrames(fs: readonly QFrame[]): string {
    return encFramesLoop(fs, null);
  }

  /**
   * Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
   * received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
   */
  // local
  function maxStreamCount(): bigint {
    return 288230376151711744n;
  }

  /** Count a run of zero bytes (consecutive PADDING frames). */
  // local
  function zeroRun(s: string, i: bigint, end: bigint): bigint {
    if (((i < end) && (al_at(s, i) === 0n))) {
      return zeroRun(s, al_wrap((i + 1n)), end);
    } else {
      return i;
    }
  }

  /**
   * Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
   * 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
   */
  // local
  function streamCountAt(s: string, off: bigint, end: bigint): [bigint, bigint] | null {
    if (al_truthy(vlqOk(s, off, end))) {
      return cons(vlqAt(s, off), al_wrap((off + vlqSizeAt(s, off))));
    } else if (((off >= 0n) &&
      (al_wrap((off + 8n)) <= end) &&
      (al_at(s, off) === 208n) &&
      (zeroRun(s, al_wrap((off + 1n)), al_wrap((off + 8n))) === al_wrap((off + 8n))))) {
      return cons(vlqCeiling(), al_wrap((off + 8n)));
    } else {
      return null;
    }
  }

  /** Decode additional ACK ranges, rejecting any that would go below packet number zero. */
  // local
  function decAckRanges(s: string, p: bigint, end: bigint, n: bigint, prevLo: bigint, acc: readonly [bigint, bigint][]): [readonly [bigint, bigint][], bigint] | null {
    if ((n <= 0n)) {
      return cons(reverse(acc), p);
    } else {
      const r = vlqs(s, p, end, 2n, null);
      if ((r === null)) {
        return null;
      } else {
        const gap = nth(0n, head(r));
        const rl = nth(1n, head(r));
        if (((gap < 0n) || (prevLo < 2n) || (gap > al_wrap((prevLo - 2n))))) {
          return null;
        } else {
          const hi = al_wrap((al_wrap((prevLo - gap)) - 2n));
          if (((rl < 0n) || (rl > hi))) {
            return null;
          } else {
            return decAckRanges(s, tail(r), end, al_wrap((n - 1n)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc));
          }
        }
      }
    }
  }

  /** Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03). */
  // local
  function decAck(s: string, p: bigint, end: bigint, ecn: boolean): [QFrame, bigint] | null {
    const r = vlqs(s, p, end, 4n, null);
    if ((r === null)) {
      return null;
    } else {
      const vs = head(r);
      const largest = nth(0n, vs);
      const delay = nth(1n, vs);
      const cnt = nth(2n, vs);
      const first = nth(3n, vs);
      if (((first > largest) || (cnt > 256n))) {
        return null;
      } else {
        const rr = decAckRanges(s, tail(r), end, cnt, al_wrap((largest - first)), null);
        if ((rr === null)) {
          return null;
        } else {
          const after = (al_truthy(ecn) ? vlqs(s, tail(rr), end, 3n, null) : cons(null, tail(rr)));
          if ((after === null)) {
            return null;
          } else {
            return cons(FAck(delay, cons(cons(largest, al_wrap((largest - first))), head(rr))), tail(after));
          }
        }
      }
    }
  }

  /** Decode a varint length followed by that many bytes as (bytes . next), or nil. */
  // local
  function decLenbytes(s: string, p: bigint, end: bigint): [string, bigint] | null {
    if ((!(al_truthy(vlqOk(s, p, end))))) {
      return null;
    } else {
      const n = vlqAt(s, p);
      const q = al_wrap((p + vlqSizeAt(s, p)));
      if (((n < 0n) || (n > al_wrap((end - q))))) {
        return null;
      } else {
        return cons(al_sub(s, q, al_wrap((q + n))), al_wrap((q + n)));
      }
    }
  }

  /** Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte. */
  // local
  function decStream(s: string, p: bigint, end: bigint, ft: bigint): [QFrame, bigint] | null {
    if ((!(al_truthy(vlqOk(s, p, end))))) {
      return null;
    } else {
      const sid = vlqAt(s, p);
      const p1 = al_wrap((p + vlqSizeAt(s, p)));
      const hasOff = al_bool(((ft & 4n) === 4n));
      const hasLen = al_bool(((ft & 2n) === 2n));
      if ((al_truthy(hasOff) && (!(al_truthy(vlqOk(s, p1, end)))))) {
        return null;
      } else {
        const off = (al_truthy(hasOff) ? vlqAt(s, p1) : 0n);
        const p2 = (al_truthy(hasOff) ? al_wrap((p1 + vlqSizeAt(s, p1))) : p1);
        if ((al_truthy(hasLen) && (!(al_truthy(vlqOk(s, p2, end)))))) {
          return null;
        } else {
          const n = (al_truthy(hasLen) ? vlqAt(s, p2) : al_wrap((end - p2)));
          const p3 = (al_truthy(hasLen) ? al_wrap((p2 + vlqSizeAt(s, p2))) : p2);
          if (((n < 0n) || (n > al_wrap((end - p3))) || (off > al_wrap((vlqCeiling() - n))))) {
            return null;
          } else {
            return cons(
              FStream(sid, off, al_sub(s, p3, al_wrap((p3 + n))), al_bool(((ft & 1n) === 1n))),
              al_wrap((p3 + n))
            );
          }
        }
      }
    }
  }

  /** Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type). */
  // local
  function decClose(s: string, p: bigint, end: bigint, app: boolean): [QFrame, bigint] | null {
    const r = vlqs(s, p, end, (al_truthy(app) ? 1n : 2n), null);
    if ((r === null)) {
      return null;
    } else {
      const rs = decLenbytes(s, tail(r), end);
      if ((rs === null)) {
        return null;
      } else {
        return cons(
          FConnClose(app, nth(0n, head(r)), (al_truthy(app) ? 0n : nth(1n, head(r))), head(rs)),
          tail(rs)
        );
      }
    }
  }

  /** Decode a frame whose body is n varints, building it with mk. */
  // local
  function decInts(s: string, p: bigint, end: bigint, n: bigint, mk: ((a0: readonly bigint[]) => QFrame)): [QFrame, bigint] | null {
    const r = vlqs(s, p, end, n, null);
    if ((r === null)) {
      return null;
    } else {
      return cons(mk(head(r)), tail(r));
    }
  }

  /** Decode the body of a non-PADDING frame of wire type ft starting at p. */
  // local
  function decFrame(s: string, p: bigint, end: bigint, ft: bigint): [QFrame, bigint] | null {
    if ((ft === 1n)) {
      return cons(FPing(), p);
    } else if (((ft === 2n) || (ft === 3n))) {
      return decAck(s, p, end, al_bool((ft === 3n)));
    } else if ((ft === 4n)) {
      return decInts(s, p, end, 3n, ((v: readonly bigint[]): QFrame => {
        return FResetStream(nth(0n, v), nth(1n, v), nth(2n, v));
      }));
    } else if ((ft === 5n)) {
      return decInts(s, p, end, 2n, ((v: readonly bigint[]): QFrame => {
        return FStopSending(nth(0n, v), nth(1n, v));
      }));
    } else if ((ft === 6n)) {
      if ((!(al_truthy(vlqOk(s, p, end))))) {
        return null;
      } else {
        const rs = decLenbytes(s, al_wrap((p + vlqSizeAt(s, p))), end);
        if (((rs === null) || (vlqAt(s, p) > al_wrap((vlqCeiling() - al_len(head(rs))))))) {
          return null;
        } else {
          return cons(FCrypto(vlqAt(s, p), head(rs)), tail(rs));
        }
      }
    } else if ((ft === 7n)) {
      const rs = decLenbytes(s, p, end);
      if (((rs === null) || (al_len(head(rs)) === 0n))) {
        return null;
      } else {
        return cons(FNewToken(head(rs)), tail(rs));
      }
    } else if (((ft >= 8n) && (ft <= 15n))) {
      return decStream(s, p, end, ft);
    } else if ((ft === 16n)) {
      return decInts(s, p, end, 1n, ((v: readonly bigint[]): QFrame => {
        return FMaxData(nth(0n, v));
      }));
    } else if ((ft === 17n)) {
      return decInts(s, p, end, 2n, ((v: readonly bigint[]): QFrame => {
        return FMaxStreamData(nth(0n, v), nth(1n, v));
      }));
    } else if (((ft === 18n) || (ft === 19n))) {
      const r = streamCountAt(s, p, end);
      if ((r === null)) {
        return null;
      } else {
        return cons(FMaxStreams(al_bool((ft === 18n)), head(r)), tail(r));
      }
    } else if ((ft === 21n)) {
      return decInts(s, p, end, 2n, ((v: readonly bigint[]): QFrame => {
        return FBlocked(21n, nth(0n, v), nth(1n, v));
      }));
    } else if ((ft === 20n)) {
      return decInts(s, p, end, 1n, ((v: readonly bigint[]): QFrame => {
        return FBlocked(20n, 0n, nth(0n, v));
      }));
    } else if (((ft === 22n) || (ft === 23n))) {
      const r = streamCountAt(s, p, end);
      if ((r === null)) {
        return null;
      } else {
        return cons(FBlocked(ft, 0n, head(r)), tail(r));
      }
    } else if (((ft === 26n) || (ft === 27n))) {
      if ((al_wrap((p + 8n)) > end)) {
        return null;
      } else {
        return cons(
          (
            (ft === 26n)
              ? FPathChallenge(al_sub(s, p, al_wrap((p + 8n))))
              : FPathResponse(al_sub(s, p, al_wrap((p + 8n))))
          ),
          al_wrap((p + 8n))
        );
      }
    } else if (((ft === 28n) || (ft === 29n))) {
      return decClose(s, p, end, al_bool((ft === 29n)));
    } else if ((ft === 30n)) {
      return cons(FHandshakeDone(), p);
    } else {
      return null;
    }
  }

  /** Decode frames until end; frame types must be minimally encoded and fully present. */
  // local
  function decFramesLoop(s: string, off: bigint, end: bigint, acc: readonly QFrame[]): readonly QFrame[] | null {
    if ((off >= end)) {
      return reverse(acc);
    } else if ((!(al_truthy(vlqOk(s, off, end))))) {
      return null;
    } else {
      const ft = vlqAt(s, off);
      const sz = vlqSizeAt(s, off);
      if ((!(sz === quicVlqLen(ft)))) {
        return null;
      } else if ((ft === 0n)) {
        const stop = zeroRun(s, off, end);
        return decFramesLoop(s, stop, end, cons(FPadding(al_wrap((stop - off))), acc));
      } else {
        const r = decFrame(s, al_wrap((off + sz)), end, ft);
        if ((r === null)) {
          return null;
        } else {
          return decFramesLoop(s, tail(r), end, cons(head(r), acc));
        }
      }
    }
  }

  /** Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR). */
  export function quicDecodeFrames(payload: string): readonly QFrame[] | null {
    if ((al_len(payload) === 0n)) {
      return null;
    } else {
      return decFramesLoop(payload, 0n, al_len(payload), null);
    }
  }

  /** True when a frame obliges the peer to acknowledge its packet. */
  // local
  function frameEliciting(f: QFrame): boolean {
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPadding")) {
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FAck")) {
      return null;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FConnClose")) {
      return null;
    }
    return true;
  }

  /** True when any frame in fs is ack-eliciting. */
  // local
  function framesEliciting(fs: readonly QFrame[]): boolean {
    if ((fs === null)) {
      return null;
    } else if (al_truthy(frameEliciting(head(fs)))) {
      return true;
    } else {
      return framesEliciting(tail(fs));
    }
  }

  /** Packet protection material for one direction of one packet number space ("" key = absent). */
  export interface QKeys {
    readonly key: string;
    readonly iv: string;
    readonly hp: string;
  }

  /** Parsed but still protected packet header; pnoff and end are offsets into the packet bytes. */
  export interface QHdr {
    readonly long: boolean;
    readonly ptype: bigint;
    readonly dcid: string;
    readonly scid: string;
    readonly token: string;
    readonly pnoff: bigint;
    readonly end: bigint;
  }

  /** Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte. */
  export interface QPacket {
    readonly pn: bigint;
    readonly payload: string;
    readonly first: bigint;
  }

  /** Absent key material for spaces whose keys are not yet derived or already discarded. */
  // local
  function noKeys(): QKeys {
    return makeQkeys("", "", "");
  }

  /** True when the keys can protect packets. */
  // local
  function keysOk(k: QKeys): boolean {
    return al_bool((al_len(qkeysKey(k)) === 32n));
  }

  /** Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels. */
  export function quicDeriveKeys(secret: string): QKeys {
    return makeQkeys(
      tls.hkdfExpandLabel(secret, "quic key", "", 32n),
      tls.hkdfExpandLabel(secret, "quic iv", "", 12n),
      tls.hkdfExpandLabel(secret, "quic hp", "", 32n)
    );
  }

  /** RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID. */
  export function quicInitialSecrets(odcid: string): [string, string] {
    const init = tls.hkdfExtract(hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid);
    return cons(
      tls.hkdfExpandLabel(init, "client in", "", 32n),
      tls.hkdfExpandLabel(init, "server in", "", 32n)
    );
  }

  /** Per-packet AEAD nonce: the IV XORed with the left-padded packet number. */
  // local
  function pnNonce(iv: string, pn: bigint): string {
    return xorBytes(iv, (zeros(4n) + be64(pn)));
  }

  /** ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample. */
  // local
  function hpMask(hp: string, sample: string): string {
    return al_sub((tls.chacha20Block(hp, bytesU32At(sample, 0n), al_sub(sample, 4n, 16n))), 0n, 5n);
  }

  /** Append zero bytes (PADDING frames) until payload has at least n bytes. */
  // local
  function padMin(payload: string, n: bigint): string {
    if ((al_len(payload) >= n)) {
      return payload;
    } else {
      return (payload + zeros(al_wrap((n - al_len(payload)))));
    }
  }

  /** Encrypt payload under hdr (ending with the packet number) and apply header protection. */
  // local
  function protect(hdr: string, pnoff: bigint, pnlen: bigint, pn: bigint, payload: string, k: QKeys, long: boolean): string {
    const ct = tls.aeadEncrypt(qkeysKey(k), pnNonce(qkeysIv(k), pn), hdr, payload);
    const soff = al_wrap((4n - pnlen));
    const mask = hpMask(qkeysHp(k), al_sub(ct, soff, al_wrap((soff + 16n))));
    const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnm = xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    return (b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
  }

  /** Build a protected 1-RTT short header packet (spin and key phase bits zero). */
  export function quicProtectShort(dcid: string, pn: bigint, largestAcked: bigint, payload: string, k: QKeys): string {
    const pnlen = quicPnEncodeLen(pn, largestAcked);
    const hdr = (b1((64n | al_wrap((pnlen - 1n)))) + dcid + pnBytes(pn, pnlen));
    return protect(hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, padMin(payload, al_wrap((4n - pnlen))), k, null);
  }

  /** Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake. */
  export function quicProtectLong(ptype: bigint, dcid: string, scid: string, token: string, pn: bigint, largestAcked: bigint, payload: string, k: QKeys): string {
    const pnlen = quicPnEncodeLen(pn, largestAcked);
    const pl = padMin(payload, al_wrap((4n - pnlen)));
    const h0 = (b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + be32(1n) + b1(al_len(dcid)) + dcid + b1(al_len(scid)) + scid + ((ptype === 0n) ? (vlq(al_len(token)) + token) : ""));
    const lenv = vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
    const hdr = (h0 + lenv + pnBytes(pn, pnlen));
    return protect(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, k, true);
  }

  /**
   * Parse the invariant and version 1 header fields of the first packet in s; short headers use
   * short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
   */
  export function quicParseHeader(s: string, shortDcidLen: bigint): QHdr | null {
    const n = al_len(s);
    if ((n < 1n)) {
      return null;
    } else if (((al_at(s, 0n) & 64n) === 0n)) {
      return null;
    } else if (((al_at(s, 0n) & 128n) === 0n)) {
      if (((shortDcidLen < 0n) || (shortDcidLen > 20n) || (n < al_wrap((1n + shortDcidLen))))) {
        return null;
      } else {
        return makeQhdr(
          null,
          3n,
          al_sub(s, 1n, al_wrap((1n + shortDcidLen))),
          "",
          "",
          al_wrap((1n + shortDcidLen)),
          n
        );
      }
    } else if (((n < 7n) || (!(rd32(s, 1n) === 1n)))) {
      return null;
    } else {
      const ptype = ((al_at(s, 0n) >> 4n) & 3n);
      const dl = al_at(s, 5n);
      const p1 = al_wrap((6n + dl));
      if (((dl > 20n) || (p1 >= n) || (ptype === 3n))) {
        return null;
      } else {
        const sl = al_at(s, p1);
        const p2 = al_wrap((al_wrap((p1 + 1n)) + sl));
        if (((sl > 20n) || (p2 > n))) {
          return null;
        } else {
          const tk = ((ptype === 0n) ? decLenbytes(s, p2, n) : cons("", p2));
          if (((tk === null) || (!(al_truthy(vlqOk(s, tail(tk), n)))))) {
            return null;
          } else {
            const plen = vlqAt(s, tail(tk));
            const pnoff = al_wrap((tail(tk) + vlqSizeAt(s, tail(tk))));
            if (((plen < 0n) || (plen > al_wrap((n - pnoff))))) {
              return null;
            } else {
              return makeQhdr(
                true,
                ptype,
                al_sub(s, 6n, p1),
                al_sub(s, al_wrap((p1 + 1n)), p2),
                head(tk),
                pnoff,
                al_wrap((pnoff + plen))
              );
            }
          }
        }
      }
    }
  }

  /** True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18). */
  // local
  function reservedSet(long: boolean, b0: bigint): boolean {
    return al_bool((!((b0 & (al_truthy(long) ? 12n : 24n)) === 0n)));
  }

  /**
   * Remove header protection and authenticate the packet; nil on any failure, including nonzero
   * reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
   */
  export function quicUnprotect(pkt: string, h: QHdr, k: QKeys, largest: bigint): QPacket | null {
    const up = unprotectAny(pkt, h, k, largest);
    if (((up === null) || al_truthy(reservedSet(qhdrLong(h), qpacketFirst(up))))) {
      return null;
    } else {
      return up;
    }
  }

  /**
   * Header protection removal and AEAD authentication leaving the reserved bits to the caller, which
   * must close with PROTOCOL_VIOLATION when they are set (RFC 9000 Section 17.2); a short header with
   * Key Phase 1 is dropped before decryption since this endpoint never holds next-phase keys.
   */
  // local
  function unprotectAny(pkt: string, h: QHdr, k: QKeys, largest: bigint): QPacket | null {
    const pnoff = qhdrPnoff(h);
    const end = qhdrEnd(h);
    const long = qhdrLong(h);
    if (((!al_truthy(keysOk(k))) || (al_wrap((pnoff + 20n)) > end) || (end > al_len(pkt)))) {
      return null;
    } else {
      const mask = hpMask(qkeysHp(k), al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
      const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
      const pnlen = al_wrap(((b0 & 3n) + 1n));
      const pnraw = xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
      const pn = quicPnDecode(largest, beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
      if (((!al_truthy(long)) && ((b0 & 4n) === 4n))) {
        return null;
      } else {
        const hdr = (b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
        const pt = tls.aeadDecrypt(
          qkeysKey(k),
          pnNonce(qkeysIv(k), pn),
          hdr,
          al_sub(pkt, al_wrap((pnoff + pnlen)), end)
        );
        if ((pt === null)) {
          return null;
        } else {
          return makeQpacket(pn, pt, b0);
        }
      }
    }
  }

  /**
   * Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
   * "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
   * ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
   */
  export interface QuicConfig {
    readonly seed: string;
    readonly pub: string;
    readonly alpn: string;
    readonly dropEvery: bigint;
    readonly idleMs: bigint;
    readonly maxData: bigint;
    readonly maxStreamData: bigint;
    readonly maxStreams: bigint;
  }

  /** Server Ed25519 identity: 32-byte private seed and raw public key. */
  export interface QuicIdentity {
    readonly seed: string;
    readonly pub: string;
  }

  /**
   * Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
   * close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
   */
  export interface QuicStats {
    readonly state: bigint;
    readonly cwnd: bigint;
    readonly ssthresh: bigint;
    readonly bif: bigint;
    readonly sent: bigint;
    readonly recv: bigint;
    readonly lost: bigint;
    readonly retx: bigint;
    readonly dropped: bigint;
    readonly srttUs: bigint;
    readonly peerCode: bigint;
    readonly localCode: bigint;
    readonly streams: bigint;
  }

  /** Mailbox protocol of the QUIC endpoint (listener) and connection actors. */
  export type QMsg = { _tag: "QDgram"; data: string; ip: string; port: bigint } | { _tag: "QOpen"; reply: Pid<QReply>; tag: bigint; bidi: boolean } | { _tag: "QSend"; reply: Pid<QReply>; tag: bigint; sid: bigint; data: string; fin: boolean } | { _tag: "QRecv"; reply: Pid<QReply>; tag: bigint; sid: bigint; tmo: bigint } | { _tag: "QReset"; reply: Pid<QReply>; tag: bigint; sid: bigint; code: bigint } | { _tag: "QAcceptStream"; reply: Pid<QReply>; tag: bigint; tmo: bigint } | { _tag: "QWaitReady"; reply: Pid<QReply>; tag: bigint; tmo: bigint } | { _tag: "QClose"; reply: Pid<QReply>; tag: bigint; code: bigint; reason: string } | { _tag: "QInfo"; reply: Pid<QReply>; tag: bigint } | { _tag: "QConnUp"; conn: Pid<QMsg> } | { _tag: "QConnDown"; cids: readonly string[] } | { _tag: "QAccept"; reply: Pid<QReply>; tag: bigint; tmo: bigint } | { _tag: "QStop"; reply: Pid<QReply>; tag: bigint };
  export function QDgram(data: string, ip: string, port: bigint): QMsg { return { _tag: "QDgram", data, ip, port }; }
  export function QOpen(reply: Pid<QReply>, tag: bigint, bidi: boolean): QMsg { return { _tag: "QOpen", reply, tag, bidi }; }
  export function QSend(reply: Pid<QReply>, tag: bigint, sid: bigint, data: string, fin: boolean): QMsg { return { _tag: "QSend", reply, tag, sid, data, fin }; }
  export function QRecv(reply: Pid<QReply>, tag: bigint, sid: bigint, tmo: bigint): QMsg { return { _tag: "QRecv", reply, tag, sid, tmo }; }
  export function QReset(reply: Pid<QReply>, tag: bigint, sid: bigint, code: bigint): QMsg { return { _tag: "QReset", reply, tag, sid, code }; }
  export function QAcceptStream(reply: Pid<QReply>, tag: bigint, tmo: bigint): QMsg { return { _tag: "QAcceptStream", reply, tag, tmo }; }
  export function QWaitReady(reply: Pid<QReply>, tag: bigint, tmo: bigint): QMsg { return { _tag: "QWaitReady", reply, tag, tmo }; }
  export function QClose(reply: Pid<QReply>, tag: bigint, code: bigint, reason: string): QMsg { return { _tag: "QClose", reply, tag, code, reason }; }
  export function QInfo(reply: Pid<QReply>, tag: bigint): QMsg { return { _tag: "QInfo", reply, tag }; }
  export function QConnUp(conn: Pid<QMsg>): QMsg { return { _tag: "QConnUp", conn }; }
  export function QConnDown(cids: readonly string[]): QMsg { return { _tag: "QConnDown", cids }; }
  export function QAccept(reply: Pid<QReply>, tag: bigint, tmo: bigint): QMsg { return { _tag: "QAccept", reply, tag, tmo }; }
  export function QStop(reply: Pid<QReply>, tag: bigint): QMsg { return { _tag: "QStop", reply, tag }; }

  /**
   * Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
   * ok t with empty data and fin nil means the receive timed out.
   */
  export type QReply = { _tag: "QRBool"; tag: bigint; ok: boolean } | { _tag: "QRInt"; tag: bigint; v: bigint } | { _tag: "QRData"; tag: bigint; data: string; fin: boolean; ok: boolean } | { _tag: "QRConn"; tag: bigint; conn: Pid<QMsg> | null } | { _tag: "QRInfo"; tag: bigint; info: QuicStats };
  export function QRBool(tag: bigint, ok: boolean): QReply { return { _tag: "QRBool", tag, ok }; }
  export function QRInt(tag: bigint, v: bigint): QReply { return { _tag: "QRInt", tag, v }; }
  export function QRData(tag: bigint, data: string, fin: boolean, ok: boolean): QReply { return { _tag: "QRData", tag, data, fin, ok }; }
  export function QRConn(tag: bigint, conn: Pid<QMsg> | null): QReply { return { _tag: "QRConn", tag, conn }; }
  export function QRInfo(tag: bigint, info: QuicStats): QReply { return { _tag: "QRInfo", tag, info }; }

  /** Handle to a QUIC connection actor. */
  export interface QuicConn {
    readonly pid: Pid<QMsg>;
    readonly client: boolean;
  }

  /** Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle). */
  export interface QuicListener {
    readonly pid: Pid<QMsg>;
    readonly port: bigint;
    readonly fd: bigint;
  }

  /** Create a fresh server identity from the kernel CSPRNG. */
  /** @caps !fs-ro */
  export function quicNewIdentity(): QuicIdentity {
    const cert = tls.acrTlsSelfSignedCert();
    const pub = tls.acrTlsCertPubkey(head(cert));
    if ((pub === null)) {
      throw new Error("acr_quic: identity generation failed");
    } else {
      return makeQuicidentity(tail(cert), pub);
    }
  }

  /** Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows). */
  export function quicServerConfig(id: QuicIdentity, alpn: string): QuicConfig {
    return makeQuicconfig(quicidentitySeed(id), quicidentityPub(id), alpn, 0n, 30000n, 1048576n, 262144n, 100n);
  }

  /** Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key). */
  export function quicClientConfig(pin: string, alpn: string): QuicConfig {
    return makeQuicconfig("", pin, alpn, 0n, 30000n, 1048576n, 262144n, 100n);
  }

  /** Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet. */
  export function quicConfigWithDrop(c: QuicConfig, n: bigint): QuicConfig {
    return quicconfigWithDropEvery(c, n);
  }

  /** Override the advertised connection and per-stream receive windows. */
  export function quicConfigWithWindows(c: QuicConfig, maxData: bigint, maxStreamData: bigint): QuicConfig {
    return quicconfigWithMaxStreamData(quicconfigWithMaxData(c, maxData), maxStreamData);
  }

  /** One sent ack-eliciting packet awaiting acknowledgement. */
  export interface QSent {
    readonly pn: bigint;
    readonly time: bigint;
    readonly size: bigint;
    readonly frames: readonly QFrame[];
  }

  /**
   * Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
   * tree whose nodes cache their height and chunk count (CkTip is the empty tree).
   */
  export type ChunkTree = { tag: "CkTip" } | { tag: "CkNode"; l: ChunkTree; k: bigint; v: string; r: ChunkTree; h: bigint; n: bigint };
  export function CkTip(): ChunkTree { return { tag: "CkTip" }; }
  export function CkNode(l: ChunkTree, k: bigint, v: string, r: ChunkTree, h: bigint, n: bigint): ChunkTree { return { tag: "CkNode", l, k, v, r, h, n }; }

  /**
   * In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
   * their height, packet count and latest send time (SnTip is the empty tree).
   */
  export type SentTree = { tag: "SnTip" } | { tag: "SnNode"; l: SentTree; p: QSent; r: SentTree; h: bigint; n: bigint; tmax: bigint };
  export function SnTip(): SentTree { return { tag: "SnTip" }; }
  export function SnNode(l: SentTree, p: QSent, r: SentTree, h: bigint, n: bigint, tmax: bigint): SentTree { return { tag: "SnNode", l, p, r, h, n, tmax }; }

  /**
   * One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
   * stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
   */
  export interface QSpace {
    readonly nextPn: bigint;
    readonly largestRx: bigint;
    readonly rxRanges: readonly [bigint, bigint][];
    readonly rxFloor: bigint;
    readonly ackPending: boolean;
    readonly largestAcked: bigint;
    readonly sent: SentTree;
    readonly pending: readonly QFrame[];
    readonly cryptoTx: bigint;
    readonly cryptoRx: ChunkTree;
    readonly cryptoRxOff: bigint;
    readonly cryptoBuf: string;
    readonly tx: QKeys;
    readonly rx: QKeys;
  }

  /**
   * One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
   * (reversed), final size, highest offset, advertised limit, bytes read and reset code.
   */
  export interface QStream {
    readonly id: bigint;
    readonly txBuf: string;
    readonly txOff: bigint;
    readonly txFin: boolean;
    readonly txFinSent: boolean;
    readonly txMax: bigint;
    readonly txReset: boolean;
    readonly rxChunks: ChunkTree;
    readonly rxOff: bigint;
    readonly rxReady: readonly string[];
    readonly rxReadyLen: bigint;
    readonly rxFin: bigint;
    readonly rxHigh: bigint;
    readonly rxMax: bigint;
    readonly rxRead: bigint;
    readonly rxReset: bigint;
    readonly finDelivered: boolean;
  }

  /** RFC 9002 congestion and RTT state (nanoseconds). */
  export interface QCong {
    readonly cwnd: bigint;
    readonly ssthresh: bigint;
    readonly bif: bigint;
    readonly recovery: bigint;
    readonly srtt: bigint;
    readonly rttvar: bigint;
    readonly latest: bigint;
    readonly ptoCount: bigint;
    readonly probes: bigint;
  }

  /** Connection flow control and stream accounting. */
  export interface QFlow {
    readonly peerMaxData: bigint;
    readonly txData: bigint;
    readonly rxMaxData: bigint;
    readonly rxData: bigint;
    readonly rxRead: bigint;
    readonly peerSdBl: bigint;
    readonly peerSdBr: bigint;
    readonly peerSdUni: bigint;
    readonly peerMaxBidi: bigint;
    readonly peerMaxUni: bigint;
    readonly nextBidi: bigint;
    readonly nextUni: bigint;
    readonly peerBidiCount: bigint;
    readonly peerUniCount: bigint;
    readonly ourMaxBidi: bigint;
    readonly ourMaxUni: bigint;
    readonly peerBidiClosed: bigint;
    readonly peerUniClosed: bigint;
  }

  /** Packet counters. */
  export interface QCnt {
    readonly sent: bigint;
    readonly recv: bigint;
    readonly lost: bigint;
    readonly retx: bigint;
    readonly dropped: bigint;
    readonly appElic: bigint;
  }

  /** Handshake secrets and progress (client steps 0..5, server steps 10..12). */
  export interface QHs {
    readonly priv: string;
    readonly pub: string;
    readonly random: string;
    readonly transcript: string;
    readonly hsSecret: string;
    readonly cHs: string;
    readonly sHs: string;
    readonly peerKey: string;
    readonly step: bigint;
  }

  /** A blocked API call waiting for data, a peer stream or handshake completion. */
  export interface QPend {
    readonly reply: Pid<QReply>;
    readonly tag: bigint;
    readonly sid: bigint;
    readonly deadline: bigint;
  }

  /**
   * Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
   * handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
   * queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
   */
  export interface QConn {
    readonly client: boolean;
    readonly fd: bigint;
    readonly ip: string;
    readonly port: bigint;
    readonly dcid: string;
    readonly scid: string;
    readonly odcid: string;
    readonly cfg: QuicConfig;
    readonly state: bigint;
    readonly sp0: QSpace;
    readonly sp1: QSpace;
    readonly sp2: QSpace;
    readonly streams: ReadonlyMap<bigint, QStream>;
    readonly sendq: readonly bigint[];
    readonly newStreams: readonly bigint[];
    readonly flow: QFlow;
    readonly cc: QCong;
    readonly cnt: QCnt;
    readonly hs: QHs;
    readonly reads: readonly QPend[];
    readonly accepts: readonly QPend[];
    readonly readys: readonly QPend[];
    readonly endpoint: Pid<QMsg> | null;
    readonly early: readonly string[];
    readonly lastRx: bigint;
    readonly errCode: bigint;
    readonly errReason: string;
    readonly peerCode: bigint;
    readonly localCode: bigint;
    readonly closeReq: QPend | null;
    readonly closeCode: bigint;
    readonly closeReason: string;
    readonly closeDgram: string;
    readonly closeResends: bigint;
    readonly closeDue: boolean;
    readonly linger: bigint;
    readonly discard: bigint;
    readonly announced: boolean;
    readonly born: bigint;
    readonly rxBytes: bigint;
    readonly txBytes: bigint;
    readonly validated: boolean;
    readonly pathResps: bigint;
  }

  /** Fresh packet number space with the given keys. */
  // local
  function newSpace(tx: QKeys, rx: QKeys): QSpace {
    return makeQspace(0n, -1n, null, 0n, null, -1n, SnTip(), null, 0n, CkTip(), 0n, "", tx, rx);
  }

  /** Fresh stream with the given send and receive limits. */
  // local
  function newStream(sid: bigint, txMax: bigint, rxMax: bigint): QStream {
    return makeQstream(
      sid,
      "",
      0n,
      null,
      null,
      txMax,
      null,
      CkTip(),
      0n,
      null,
      0n,
      -1n,
      0n,
      rxMax,
      0n,
      -1n,
      null
    );
  }

  /** Derive 32 independent bytes for purpose label from a connection seed. */
  // local
  function seedBytes(seed: string, label: string): string {
    return hmacSha256(seed, label);
  }

  /** 32-byte seed from three kernel CSPRNG UUIDs. */
  // local
  /** @caps !fs-ro */
  function randomSeed(): string {
    return sha256((readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid")));
  }

  /** Build connection state; Initial keys come from the client's original DCID. */
  // local
  function newConn(client: boolean, fd: bigint, ip: string, port: bigint, dcid: string, scid: string, odcid: string, cfg: QuicConfig, seed: string, now: bigint, endpoint: Pid<QMsg> | null): QConn {
    const secs = quicInitialSecrets(odcid);
    const ck = quicDeriveKeys(head(secs));
    const sk = quicDeriveKeys(tail(secs));
    const priv = seedBytes(seed, "x25519");
    const ms = quicconfigMaxStreams(cfg);
    const flow = makeQflow(
      0n,
      0n,
      quicconfigMaxData(cfg),
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      0n,
      ms,
      ms,
      0n,
      0n
    );
    const hs = makeQhs(
      priv,
      tls.x25519Base(priv),
      seedBytes(seed, "random"),
      "",
      "",
      "",
      "",
      "",
      (al_truthy(client) ? 0n : 10n)
    );
    return makeQconn(
      client,
      fd,
      ip,
      port,
      dcid,
      scid,
      odcid,
      cfg,
      0n,
      (al_truthy(client) ? newSpace(ck, sk) : newSpace(sk, ck)),
      newSpace(noKeys(), noKeys()),
      newSpace(noKeys(), noKeys()),
      new Map(),
      null,
      null,
      flow,
      makeQcong(12000n, 1000000000000n, 0n, 0n, 333000000n, 166000000n, 0n, 0n, 0n),
      makeQcnt(0n, 0n, 0n, 0n, 0n, 0n),
      hs,
      null,
      null,
      null,
      endpoint,
      null,
      now,
      -1n,
      "",
      -1n,
      -1n,
      null,
      0n,
      "",
      "",
      0n,
      null,
      0n,
      0n,
      null,
      now,
      0n,
      0n,
      client,
      0n
    );
  }

  /** Space i of the connection (0 Initial, 1 Handshake, 2 application). */
  // local
  function cspace(c: QConn, i: bigint): QSpace {
    if ((i === 0n)) {
      return qconnSp0(c);
    } else if ((i === 1n)) {
      return qconnSp1(c);
    } else {
      return qconnSp2(c);
    }
  }

  /** Replace space i. */
  // local
  function cset(c: QConn, i: bigint, sp: QSpace): QConn {
    if ((i === 0n)) {
      return qconnWithSp0(c, sp);
    } else if ((i === 1n)) {
      return qconnWithSp1(c, sp);
    } else {
      return qconnWithSp2(c, sp);
    }
  }

  /** Record the first fatal error; the connection step closes with this transport error code. */
  // local
  function fail(c: QConn, code: bigint, reason: string): QConn {
    if ((qconnErrCode(c) >= 0n)) {
      return c;
    } else {
      return qconnWithErrReason(qconnWithErrCode(c, code), reason);
    }
  }

  /** True once the connection stopped processing packets. */
  // local
  function connDone(c: QConn): boolean {
    return (al_bool((qconnErrCode(c) >= 0n)) || al_bool((qconnState(c) >= 2n)));
  }

  /**
   * True when n more bytes may be sent: a server whose client address is not yet validated may send
   * at most three times the bytes it received (RFC 9000 Section 8.1).
   */
  // local
  function ampOk(c: QConn, n: bigint): boolean {
    return al_or(
      qconnValidated(c),
      () => al_bool((al_wrap((qconnTxBytes(c) + n)) <= al_wrap((3n * qconnRxBytes(c)))))
    );
  }

  /** Account n transmitted bytes against the anti-amplification budget. */
  // local
  function addTx(c: QConn, n: bigint): QConn {
    return qconnWithTxBytes(c, al_wrap((qconnTxBytes(c) + n)));
  }

  /**
   * Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
   * timeout when shorter) so unauthenticated Initials cannot pin connection slots.
   */
  // local
  function hsTimeoutNs(c: QConn): bigint {
    return al_wrap((imin(5000n, quicconfigIdleMs(qconnCfg(c))) * 1000000n));
  }

  /** Append a control frame to space i. */
  // local
  function queueFrame(c: QConn, i: bigint, f: QFrame): QConn {
    const sp = cspace(c, i);
    return cset(c, i, qspaceWithPending(sp, append(qspacePending(sp), [f])));
  }

  /** Split handshake bytes into CRYPTO frames of at most 900 bytes. */
  // local
  function cryptoFrames(data: string, off: bigint, pos: bigint, acc: readonly QFrame[]): readonly QFrame[] {
    if ((pos >= al_len(data))) {
      return reverse(acc);
    } else {
      const n = imin(900n, al_wrap((al_len(data) - pos)));
      return cryptoFrames(data, off, al_wrap((pos + n)), cons(FCrypto(al_wrap((off + pos)), al_sub(data, pos, al_wrap((pos + n)))), acc));
    }
  }

  /** Queue handshake bytes on the CRYPTO stream of space i. */
  // local
  function queueCrypto(c: QConn, i: bigint, data: string): QConn {
    const sp = cspace(c, i);
    const fs = cryptoFrames(data, qspaceCryptoTx(sp), 0n, null);
    return cset(c, i, qspaceWithCryptoTx(
      qspaceWithPending(sp, append(qspacePending(sp), fs)),
      al_wrap((qspaceCryptoTx(sp) + al_len(data)))
    ));
  }

  /** Install traffic keys for space i. */
  // local
  function installKeys(c: QConn, i: bigint, tx: QKeys, rx: QKeys): QConn {
    return cset(c, i, qspaceWithRx(qspaceWithTx(cspace(c, i), tx), rx));
  }

  /** Sum the in-flight bytes of sent packets. */
  // local
  function sentBytes(ps: readonly QSent[], acc: bigint): bigint {
    if ((ps === null)) {
      return acc;
    } else {
      return sentBytes(tail(ps), al_wrap((acc + qsentSize(head(ps)))));
    }
  }

  /** Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting. */
  // local
  function discardSpace(c: QConn, i: bigint): QConn {
    const sp = cspace(c, i);
    const sent = qspaceSent(sp);
    const cc = qconnCc(c);
    const freed = sentBytes(snAll(sent, null), 0n);
    return qconnWithCc(
      cset(c, i, qspaceWithAckPending(
        qspaceWithPending(qspaceWithSent(qspaceWithRx(qspaceWithTx(sp, noKeys()), noKeys()), SnTip()), null),
        null
      )),
      qcongWithBif(cc, imax(0n, al_wrap((qcongBif(cc) - freed))))
    );
  }

  /** Keep at most n leading ranges. */
  // local
  function takeRanges(rs: readonly [bigint, bigint][], n: bigint, acc: readonly [bigint, bigint][]): readonly [bigint, bigint][] {
    if (((rs === null) || (n <= 0n))) {
      return reverse(acc);
    } else {
      return takeRanges(tail(rs), al_wrap((n - 1n)), cons(head(rs), acc));
    }
  }

  /** Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed. */
  // local
  function rangesAddLoop(rs: readonly [bigint, bigint][], pn: bigint, prefix: readonly [bigint, bigint][]): readonly [bigint, bigint][] {
    if ((rs === null)) {
      return append(reverse(prefix), [cons(pn, pn)]);
    } else {
      const hi = head(head(rs));
      const lo = tail(head(rs));
      if ((pn > al_wrap((hi + 1n)))) {
        return append(reverse(prefix), cons(cons(pn, pn), rs));
      } else if ((pn === al_wrap((hi + 1n)))) {
        return append(reverse(prefix), cons(cons(pn, lo), tail(rs)));
      } else if ((pn >= lo)) {
        return append(reverse(prefix), rs);
      } else if ((pn === al_wrap((lo - 1n)))) {
        const rest = tail(rs);
        if (((!(rest === null)) && (head(head(rest)) === al_wrap((pn - 1n))))) {
          return append(reverse(prefix), cons(cons(hi, tail(head(rest))), tail(rest)));
        } else {
          return append(reverse(prefix), cons(cons(hi, pn), rest));
        }
      } else {
        return rangesAddLoop(tail(rs), pn, cons(head(rs), prefix));
      }
    }
  }

  /** Ranges after the first n (the ones take-ranges drops). */
  // local
  function dropRanges(rs: readonly [bigint, bigint][], n: bigint): readonly [bigint, bigint][] {
    if (((rs === null) || (n <= 0n))) {
      return rs;
    } else {
      return dropRanges(tail(rs), al_wrap((n - 1n)));
    }
  }

  /**
   * Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past every
   * evicted range so an evicted packet can never be processed again; returns (ranges . floor).
   */
  export function quicPnWindowAdd(rs: readonly [bigint, bigint][], floor: bigint, pn: bigint): [readonly [bigint, bigint][], bigint] {
    const all = rangesAddLoop(rs, pn, null);
    const gone = dropRanges(all, 32n);
    return cons(
      takeRanges(all, 32n, null),
      ((gone === null) ? floor : imax(floor, al_wrap((head(head(gone)) + 1n))))
    );
  }

  /** True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3). */
  export function quicPnWindowDup(rs: readonly [bigint, bigint][], floor: bigint, pn: bigint): boolean {
    return ((pn < floor) ? true : rangesHas(rs, pn));
  }

  /** True when pn was already received (duplicate suppression). */
  // local
  function rangesHas(rs: readonly [bigint, bigint][], pn: bigint): boolean {
    if ((rs === null)) {
      return null;
    } else if (((pn <= head(head(rs))) && (pn >= tail(head(rs))))) {
      return true;
    } else {
      return rangesHas(tail(rs), pn);
    }
  }

  /** True when pn lies in one of the acknowledged ranges. */
  // local
  function inRanges(rs: readonly [bigint, bigint][], pn: bigint): boolean {
    return rangesHas(rs, pn);
  }

  /**
   * Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
   * newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
   */
  export interface RxIns {
    readonly chunks: ChunkTree;
    readonly off: bigint;
    readonly data: readonly string[];
    readonly ok: boolean;
  }

  /**
   * Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
   * needs about 262).
   */
  // local
  function streamChunkCap(): bigint {
    return 1024n;
  }

  /**
   * Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
   * frames needs about 73).
   */
  // local
  function cryptoChunkCap(): bigint {
    return 256n;
  }

  /** Height of a chunk tree (0 when empty). */
  // local
  function ckHeight(ck: ChunkTree): bigint {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const h = __xar_m.h;
      return h;
    }
    return 0n;
  }

  /** Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1). */
  // local
  function ckCount(ck: ChunkTree): bigint {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const n = __xar_m.n;
      return n;
    }
    return 0n;
  }

  /** Node over two subtrees with its cached height and chunk count. */
  // local
  function ckNode(l: ChunkTree, k: bigint, v: string, r: ChunkTree): ChunkTree {
    return CkNode(
      l,
      k,
      v,
      r,
      al_wrap((1n + imax(ckHeight(l), ckHeight(r)))),
      al_wrap((1n + al_wrap((ckCount(l) + ckCount(r)))))
    );
  }

  /** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
  // local
  function ckBalance(l: ChunkTree, k: bigint, v: string, r: ChunkTree): ChunkTree {
    const hl = ckHeight(l);
    const hr = ckHeight(r);
    if ((hl > al_wrap((hr + 1n)))) {
      const __xar_m = l;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
        const ll = __xar_m.l;
        const lk = __xar_m.k;
        const lv = __xar_m.v;
        const lr = __xar_m.r;
        if ((ckHeight(ll) >= ckHeight(lr))) {
          return ckNode(ll, lk, lv, ckNode(lr, k, v, r));
        } else {
          const __xar_m_2 = lr;
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "CkNode")) {
            const ml = __xar_m_2.l;
            const mk = __xar_m_2.k;
            const mv = __xar_m_2.v;
            const mr = __xar_m_2.r;
            return ckNode(ckNode(ll, lk, lv, ml), mk, mv, ckNode(mr, k, v, r));
          }
          return ckNode(l, k, v, r);
        }
      }
      return ckNode(l, k, v, r);
    } else if ((hr > al_wrap((hl + 1n)))) {
      const __xar_m = r;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
        const rl = __xar_m.l;
        const rk = __xar_m.k;
        const rv = __xar_m.v;
        const rr = __xar_m.r;
        if ((ckHeight(rr) >= ckHeight(rl))) {
          return ckNode(ckNode(l, k, v, rl), rk, rv, rr);
        } else {
          const __xar_m_2 = rl;
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "CkNode")) {
            const ml = __xar_m_2.l;
            const mk = __xar_m_2.k;
            const mv = __xar_m_2.v;
            const mr = __xar_m_2.r;
            return ckNode(ckNode(l, k, v, ml), mk, mv, ckNode(mr, rk, rv, rr));
          }
          return ckNode(l, k, v, r);
        }
      }
      return ckNode(l, k, v, r);
    } else {
      return ckNode(l, k, v, r);
    }
  }

  /** Insert the chunk v starting at k (replacing a chunk with an equal start). */
  // local
  function ckPut(ck: ChunkTree, k: bigint, v: string): ChunkTree {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const k0 = __xar_m.k;
      const v0 = __xar_m.v;
      const r = __xar_m.r;
      if ((k < k0)) {
        return ckBalance(ckPut(l, k, v), k0, v0, r);
      } else if ((k > k0)) {
        return ckBalance(l, k0, v0, ckPut(r, k, v));
      } else {
        return ckNode(l, k, v, r);
      }
    }
    return ckNode(CkTip(), k, v, CkTip());
  }

  /** Lowest chunk as (start . data), or nil when the tree is empty. */
  // local
  function ckMin(ck: ChunkTree): [bigint, string] | null {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const k = __xar_m.k;
      const v = __xar_m.v;
      if ((ckCount(l) === 0n)) {
        return cons(k, v);
      } else {
        return ckMin(l);
      }
    }
    return null;
  }

  /** Tree without its lowest chunk. */
  // local
  function ckDropMin(ck: ChunkTree): ChunkTree {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const k = __xar_m.k;
      const v = __xar_m.v;
      const r = __xar_m.r;
      if ((ckCount(l) === 0n)) {
        return r;
      } else {
        return ckBalance(ckDropMin(l), k, v, r);
      }
    }
    return ck;
  }

  /** Chunk with the greatest start at or below x as (start . data), else best. */
  // local
  function ckFloor(ck: ChunkTree, x: bigint, best: [bigint, string] | null): [bigint, string] | null {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const k = __xar_m.k;
      const v = __xar_m.v;
      const r = __xar_m.r;
      if ((k === x)) {
        return cons(k, v);
      } else if ((k < x)) {
        return ckFloor(r, x, cons(k, v));
      } else {
        return ckFloor(l, x, best);
      }
    }
    return best;
  }

  /** Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc. */
  // local
  function ckRange(ck: ChunkTree, lo: bigint, hi: bigint, acc: readonly [bigint, string][]): readonly [bigint, string][] {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const k = __xar_m.k;
      const v = __xar_m.v;
      const r = __xar_m.r;
      const acc1 = ((al_wrap((k + 1n)) < hi) ? ckRange(r, lo, hi, acc) : acc);
      const acc2 = (((k >= lo) && (k < hi)) ? cons(cons(k, v), acc1) : acc1);
      if ((k > lo)) {
        return ckRange(l, lo, hi, acc2);
      } else {
        return acc2;
      }
    }
    return acc;
  }

  /** Total bytes buffered in a chunk tree. */
  // local
  function ckBytes(ck: ChunkTree): bigint {
    const __xar_m = ck;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "CkNode")) {
      const l = __xar_m.l;
      const v = __xar_m.v;
      const r = __xar_m.r;
      return al_wrap((al_len(v) + al_wrap((ckBytes(l) + ckBytes(r)))));
    }
    return 0n;
  }

  /**
   * Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
   * uncovered from a onward, prepended to acc.
   */
  // local
  function gapPieces(d: string, off: bigint, end: bigint, a: bigint, cs: readonly [bigint, string][], acc: readonly [bigint, string][]): readonly [bigint, string][] {
    if ((cs === null)) {
      if ((a < end)) {
        return cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((end - off)))), acc);
      } else {
        return acc;
      }
    } else {
      const k = head(head(cs));
      const acc1 = ((a < k) ? cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((k - off)))), acc) : acc);
      return gapPieces(d, off, end, imax(a, al_wrap((k + al_len(tail(head(cs)))))), tail(cs), acc1);
    }
  }

  /**
   * Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
   * chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
   */
  // local
  function uncoveredPieces(ck: ChunkTree, off: bigint, d: string): readonly [bigint, string][] {
    const end = al_wrap((off + al_len(d)));
    const p = ckFloor(ck, off, null);
    const a = ((p === null) ? off : imax(off, al_wrap((head(p) + al_len(tail(p))))));
    return gapPieces(d, off, end, a, ckRange(ck, al_wrap((off + 1n)), end, null), null);
  }

  /** Store disjoint pieces in the chunk tree. */
  // local
  function putPieces(ck: ChunkTree, ps: readonly [bigint, string][]): ChunkTree {
    if ((ps === null)) {
      return ck;
    } else {
      return putPieces(ckPut(ck, head(head(ps)), tail(head(ps))), tail(ps));
    }
  }

  /**
   * Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
   * (chunks . tail) where tail is the part of the one chunk that may straddle end.
   */
  // local
  function absorb(ck: ChunkTree, end: bigint, tail_2: string): [ChunkTree, string] {
    const m = ckMin(ck);
    if ((m === null)) {
      return cons(ck, tail_2);
    } else {
      const k = head(m);
      const x = tail(m);
      if ((k >= end)) {
        return cons(ck, tail_2);
      } else {
        return absorb(ckDropMin(ck), end, ((al_wrap((k + al_len(x))) > end) ? al_sub(x, al_wrap((end - k)), al_len(x)) : tail_2));
      }
    }
  }

  /** Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo). */
  // local
  function reasmDrain(ck: ChunkTree, rxo: bigint, acc: readonly string[]): RxIns {
    const m = ckMin(ck);
    if ((m === null)) {
      return makeRxins(ck, rxo, reverse(acc), true);
    } else if ((!(head(m) === rxo))) {
      return makeRxins(ck, rxo, reverse(acc), true);
    } else {
      return reasmDrain(ckDropMin(ck), al_wrap((rxo + al_len(tail(m)))), cons(tail(m), acc));
    }
  }

  /**
   * Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
   * trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
   * held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
   * buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
   * included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
   */
  // local
  function reasmInsert(chunks: ChunkTree, rxo: bigint, off: bigint, d: string, cap: bigint): RxIns {
    const end = al_wrap((off + al_len(d)));
    if (((al_len(d) === 0n) || (end <= rxo))) {
      return makeRxins(chunks, rxo, null, true);
    } else if ((off <= rxo)) {
      const head_2 = al_sub(d, al_wrap((rxo - off)), al_len(d));
      const ab = absorb(chunks, end, "");
      const first = ((al_len(tail(ab)) === 0n) ? [head_2] : [tail(ab), head_2]);
      return reasmDrain(head(ab), al_wrap((end + al_len(tail(ab)))), first);
    } else {
      const ps = uncoveredPieces(chunks, off, d);
      if ((ps === null)) {
        return makeRxins(chunks, rxo, null, true);
      } else if ((al_wrap((ckCount(chunks) + al_len(ps))) > cap)) {
        return makeRxins(chunks, rxo, null, null);
      } else {
        return makeRxins(putPieces(chunks, ps), rxo, null, true);
      }
    }
  }

  /** Total length of byte chunks. */
  // local
  function chunksLen(xs: readonly string[], acc: bigint): bigint {
    if ((xs === null)) {
      return acc;
    } else {
      return chunksLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
    }
  }

  /** Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue). */
  // local
  function revOnto(xs: readonly string[], acc: readonly string[]): readonly string[] {
    if ((xs === null)) {
      return acc;
    } else {
      return revOnto(tail(xs), cons(head(xs), acc));
    }
  }

  /** Encode one integer transport parameter. */
  // local
  function tpInt(id: bigint, v: bigint): string {
    const e = vlq(v);
    return (vlq(id) + vlq(al_len(e)) + e);
  }

  /** Encode one byte-string transport parameter. */
  // local
  function tpBytes(id: bigint, b: string): string {
    return (vlq(id) + vlq(al_len(b)) + b);
  }

  /** Our transport parameters (the server also echoes original_destination_connection_id). */
  // local
  function encodeTp(c: QConn): string {
    const cfg = qconnCfg(c);
    const msd = quicconfigMaxStreamData(cfg);
    const ms = quicconfigMaxStreams(cfg);
    return ((al_truthy(qconnClient(c)) ? "" : tpBytes(0n, qconnOdcid(c))) + tpInt(1n, quicconfigIdleMs(cfg)) + tpInt(3n, 1452n) + tpInt(4n, quicconfigMaxData(cfg)) + tpInt(5n, msd) + tpInt(6n, msd) + tpInt(7n, msd) + tpInt(8n, ms) + tpInt(9n, ms) + tpInt(11n, 5n) + tpBytes(15n, qconnScid(c)));
  }

  /** Decode transport parameters into id -> raw value, rejecting duplicates and truncation. */
  // local
  function decodeTp(s: string, off: bigint, acc: ReadonlyMap<bigint, string>): ReadonlyMap<bigint, string> | null {
    if ((off >= al_len(s))) {
      return acc;
    } else if ((!(al_truthy(vlqOk(s, off, al_len(s)))))) {
      return null;
    } else {
      const id = vlqAt(s, off);
      const rs = decLenbytes(s, al_wrap((off + vlqSizeAt(s, off))), al_len(s));
      if (((rs === null) || acc.has(id))) {
        return null;
      } else {
        return decodeTp(s, tail(rs), mapPut(acc, id, head(rs)));
      }
    }
  }

  /** Integer transport parameter id, dflt when absent, or -1 when malformed. */
  // local
  function tpGet(m: ReadonlyMap<bigint, string>, id: bigint, dflt: bigint): bigint {
    if ((!m.has(id))) {
      return dflt;
    } else {
      const raw = m.get(id);
      const r = quicVlqDecode(raw, 0n);
      if (((!(r === null)) && (tail(r) === al_len(raw)))) {
        return head(r);
      } else {
        return -1n;
      }
    }
  }

  /**
   * Stream-count transport parameter (initial_max_streams_bidi/uni) clamped to max-stream-count, dflt when
   * absent, or -1 when malformed or above the RFC 9000 Section 18.2 maximum 2^60.
   */
  // local
  function tpStreamCount(m: ReadonlyMap<bigint, string>, id: bigint, dflt: bigint): bigint {
    if ((!m.has(id))) {
      return dflt;
    } else {
      const raw = m.get(id);
      const r = streamCountAt(raw, 0n, al_len(raw));
      if (((!(r === null)) && (tail(r) === al_len(raw)))) {
        return imin(head(r), maxStreamCount());
      } else {
        return -1n;
      }
    }
  }

  /**
   * Apply and authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2): a client must
   * not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and, without Retry, neither side sends 0x10.
   */
  // local
  function applyPeerTp(c: QConn, m: ReadonlyMap<bigint, string>): QConn {
    const fl = qconnFlow(c);
    const idle = tpGet(m, 1n, 0n);
    const udp = tpGet(m, 3n, 65527n);
    const md = tpGet(m, 4n, 0n);
    const bl = tpGet(m, 5n, 0n);
    const br = tpGet(m, 6n, 0n);
    const uni = tpGet(m, 7n, 0n);
    const mb = tpStreamCount(m, 8n, 0n);
    const mu = tpStreamCount(m, 9n, 0n);
    const ade = tpGet(m, 10n, 3n);
    const mad = tpGet(m, 11n, 25n);
    const acl = tpGet(m, 14n, 2n);
    const migBad = (al_bool(m.has(12n)) && al_bool((!(al_len(m.get(12n)) === 0n))));
    const cidOk = (al_bool(m.has(15n)) && al_equal(m.get(15n), qconnDcid(c)));
    const odcidOk = (
      al_bool((!al_truthy(qconnClient(c)))) ||
      (al_bool(m.has(0n)) && al_equal(m.get(0n), qconnOdcid(c)))
    );
    const roleOk = (
      al_truthy(qconnClient(c))
        ? al_bool((!m.has(16n)))
        : al_bool((!(m.has(0n) || m.has(2n) || m.has(13n) || m.has(16n))))
    );
    const bad = (
      al_truthy(migBad)
        ? migBad
        : (
          al_bool((idle < 0n)) ||
          (
            al_bool((udp < 1200n)) ||
            (
              al_bool((md < 0n)) ||
              (
                al_bool((bl < 0n)) ||
                (
                  al_bool((br < 0n)) ||
                  (
                    al_bool((uni < 0n)) ||
                    (
                      al_bool((mb < 0n)) ||
                      (
                        al_bool((mu < 0n)) ||
                        (
                          al_bool((ade < 0n)) ||
                          (
                            al_bool((ade > 20n)) ||
                            (al_bool((mad < 0n)) || (al_bool((mad >= 16384n)) || al_bool((acl < 2n))))
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
          )
        )
    );
    if ((al_truthy(bad) || (!al_truthy(cidOk)) || (!al_truthy(odcidOk)) || (!al_truthy(roleOk)))) {
      return fail(c, 8n, "transport parameter error");
    } else {
      return qconnWithFlow(
        c,
        qflowWithPeerMaxUni(
          qflowWithPeerMaxBidi(
            qflowWithPeerSdUni(qflowWithPeerSdBr(qflowWithPeerSdBl(qflowWithPeerMaxData(fl, md), bl), br), uni),
            mb
          ),
          mu
        )
      );
    }
  }

  /** Frame one handshake message as type, 24-bit length and body. */
  // local
  function hsWrap(mt: bigint, body: string): string {
    return (b1(mt) + be24(al_len(body)) + body);
  }

  /** TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash. */
  // local
  function hsSecrets(shared: string, th: string): readonly string[] {
    const z = zeros(32n);
    const early = tls.hkdfExtract(z, z);
    const hs = tls.hkdfExtract(tls.deriveSecret(early, "derived", ""), shared);
    return [
      hs,
      tls.hkdfExpandLabel(hs, "c hs traffic", th, 32n),
      tls.hkdfExpandLabel(hs, "s hs traffic", th, 32n)
    ];
  }

  /** TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash. */
  // local
  function apSecrets(hs: string, th: string): [string, string] {
    const master = tls.hkdfExtract(tls.deriveSecret(hs, "derived", ""), zeros(32n));
    return cons(
      tls.hkdfExpandLabel(master, "c ap traffic", th, 32n),
      tls.hkdfExpandLabel(master, "s ap traffic", th, 32n)
    );
  }

  /** Finished verify_data: HMAC of the transcript hash under the finished key of base. */
  // local
  function finishedMac(base: string, th: string): string {
    return hmacSha256(tls.hkdfExpandLabel(base, "finished", "", 32n), th);
  }

  /** TLS 1.3 CertificateVerify signed content for the server. */
  // local
  function cvContent(th: string): string {
    return (repLoop(64n, " ", null) + "TLS 1.3, server CertificateVerify" + b1(0n) + th);
  }

  /** Encode ALPN as a one-byte length prefix and the protocol name. */
  // local
  function alpnBytes(alpn: string): string {
    return (b1(al_len(alpn)) + alpn);
  }

  /** Start the client handshake by queueing the ClientHello in the Initial space. */
  // local
  function clientStart(c: QConn): QConn {
    const hs = qconnHs(c);
    const ch = hsWrap(1n, (qhsRandom(hs) + qhsPub(hs) + alpnBytes(quicconfigAlpn(qconnCfg(c))) + encodeTp(c)));
    return queueCrypto(qconnWithHs(c, qhsWithTranscript(hs, ch)), 0n, ch);
  }

  /** Client: ServerHello -> X25519 secret, handshake keys. */
  // local
  function cliOnSh(c: QConn, body: string, raw: string): QConn {
    if ((!(al_len(body) === 64n))) {
      return fail(c, 306n, "bad ServerHello");
    } else {
      const hs = qconnHs(c);
      const shared = tls.x25519Scalarmult(qhsPriv(hs), al_sub(body, 32n, 64n));
      if (al_equal(shared, zeros(32n))) {
        return fail(c, 303n, "degenerate X25519 share");
      } else {
        const tr = (qhsTranscript(hs) + raw);
        const sec = hsSecrets(shared, sha256(tr));
        const hs2 = qhsWithStep(
          qhsWithSHs(
            qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr), nth(0n, sec)), nth(1n, sec)),
            nth(2n, sec)
          ),
          1n
        );
        return installKeys(qconnWithHs(c, hs2), 1n, quicDeriveKeys(nth(1n, sec)), quicDeriveKeys(nth(2n, sec)));
      }
    }
  }

  /** Client: EncryptedExtensions -> ALPN check and peer transport parameters. */
  // local
  function cliOnEe(c: QConn, body: string, raw: string): QConn {
    if (((al_len(body) < 1n) || (al_wrap((1n + al_at(body, 0n))) > al_len(body)))) {
      return fail(c, 306n, "bad EncryptedExtensions");
    } else {
      const al = al_at(body, 0n);
      const alpn = al_sub(body, 1n, al_wrap((1n + al)));
      const tpm = decodeTp(body, al_wrap((1n + al)), new Map());
      const hs = qconnHs(c);
      if ((!(al_equal(alpn, quicconfigAlpn(qconnCfg(c)))))) {
        return fail(c, 376n, "ALPN mismatch");
      } else if ((tpm === null)) {
        return fail(c, 8n, "malformed transport parameters");
      } else {
        return qconnWithHs(applyPeerTp(c, tpm), qhsWithStep(qhsWithTranscript(hs, (qhsTranscript(hs) + raw)), 2n));
      }
    }
  }

  /** Client: Certificate (raw Ed25519 key) -> pin check. */
  // local
  function cliOnCert(c: QConn, body: string, raw: string): QConn {
    const pin = quicconfigPub(qconnCfg(c));
    const hs = qconnHs(c);
    if ((!(al_len(body) === 32n))) {
      return fail(c, 298n, "bad certificate");
    } else if (((al_len(pin) > 0n) && (!(al_equal(pin, body))))) {
      return fail(c, 298n, "server key does not match pin");
    } else {
      return qconnWithHs(
        c,
        qhsWithStep(qhsWithPeerKey(qhsWithTranscript(hs, (qhsTranscript(hs) + raw)), body), 3n)
      );
    }
  }

  /** Client: CertificateVerify -> Ed25519 proof of possession over the transcript. */
  // local
  function cliOnCv(c: QConn, body: string, raw: string): QConn {
    const hs = qconnHs(c);
    const th = sha256(qhsTranscript(hs));
    if (((!(al_len(body) === 64n)) ||
      (!(al_truthy(tls.ed25519Verify(qhsPeerKey(hs), cvContent(th), body)))))) {
      return fail(c, 307n, "CertificateVerify failed");
    } else {
      return qconnWithHs(c, qhsWithStep(qhsWithTranscript(hs, (qhsTranscript(hs) + raw)), 4n));
    }
  }

  /** Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush. */
  // local
  function cliOnFin(c: QConn, body: string, raw: string): QConn {
    const hs = qconnHs(c);
    const expect = finishedMac(qhsSHs(hs), sha256(qhsTranscript(hs)));
    if ((!(al_truthy(ctEq(body, expect))))) {
      return fail(c, 307n, "server Finished mismatch");
    } else {
      const tr = (qhsTranscript(hs) + raw);
      const th = sha256(tr);
      const aps = apSecrets(qhsHsSecret(hs), th);
      const cfin = hsWrap(20n, finishedMac(qhsCHs(hs), th));
      const c1 = queueCrypto(qconnWithHs(c, qhsWithStep(qhsWithTranscript(hs, tr), 5n)), 1n, cfin);
      const c2 = installKeys(c1, 2n, quicDeriveKeys(head(aps)), quicDeriveKeys(tail(aps)));
      return qconnWithDiscard(qconnWithState(c2, 1n), (qconnDiscard(c2) | 1n));
    }
  }

  /** Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys. */
  // local
  function srvOnCh(c: QConn, body: string, raw: string): QConn {
    if (((al_len(body) < 65n) || (al_wrap((65n + al_at(body, 64n))) > al_len(body)))) {
      return fail(c, 306n, "bad ClientHello");
    } else {
      const al = al_at(body, 64n);
      const alpn = al_sub(body, 65n, al_wrap((65n + al)));
      const tpm = decodeTp(body, al_wrap((65n + al)), new Map());
      const cfg = qconnCfg(c);
      const hs = qconnHs(c);
      const shared = tls.x25519Scalarmult(qhsPriv(hs), al_sub(body, 32n, 64n));
      if ((!(al_equal(alpn, quicconfigAlpn(cfg))))) {
        return fail(c, 376n, "ALPN mismatch");
      } else if ((tpm === null)) {
        return fail(c, 8n, "malformed transport parameters");
      } else if (al_equal(shared, zeros(32n))) {
        return fail(c, 303n, "degenerate X25519 share");
      } else {
        return srvFlight(applyPeerTp(c, tpm), hs, shared, alpn, raw);
      }
    }
  }

  /**
   * Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
   * CertificateVerify and Finished with handshake and 1-RTT keys. A connection that already failed
   * (rejected transport parameters) is returned untouched so its close goes out in the Initial space.
   */
  // local
  function srvFlight(c0: QConn, hs: QHs, shared: string, alpn: string, raw: string): QConn {
    if (al_truthy(connDone(c0))) {
      return c0;
    } else {
      const cfg = qconnCfg(c0);
      const sh = hsWrap(2n, (qhsRandom(hs) + qhsPub(hs)));
      const tr1 = (raw + sh);
      const sec = hsSecrets(shared, sha256(tr1));
      const ee = hsWrap(8n, (alpnBytes(alpn) + encodeTp(c0)));
      const cert = hsWrap(11n, quicconfigPub(cfg));
      const tr2 = (tr1 + ee + cert);
      const cv = hsWrap(15n, tls.ed25519Sign(quicconfigSeed(cfg), cvContent(sha256(tr2))));
      const tr3 = (tr2 + cv);
      const sfin = hsWrap(20n, finishedMac(nth(2n, sec), sha256(tr3)));
      const tr4 = (tr3 + sfin);
      const aps = apSecrets(nth(0n, sec), sha256(tr4));
      const hs2 = qhsWithStep(
        qhsWithSHs(
          qhsWithCHs(qhsWithHsSecret(qhsWithTranscript(hs, tr4), nth(0n, sec)), nth(1n, sec)),
          nth(2n, sec)
        ),
        11n
      );
      const c1 = queueCrypto(qconnWithHs(c0, hs2), 0n, sh);
      const c2 = installKeys(c1, 1n, quicDeriveKeys(nth(2n, sec)), quicDeriveKeys(nth(1n, sec)));
      const c3 = queueCrypto(c2, 1n, (ee + cert + cv + sfin));
      return installKeys(c3, 2n, quicDeriveKeys(tail(aps)), quicDeriveKeys(head(aps)));
    }
  }

  /** Server: client Finished -> established; HANDSHAKE_DONE queued, Handshake keys discarded after the flush. */
  // local
  function srvOnFin(c: QConn, body: string, raw: string): QConn {
    const hs = qconnHs(c);
    const expect = finishedMac(qhsCHs(hs), sha256(qhsTranscript(hs)));
    if ((!(al_truthy(ctEq(body, expect))))) {
      return fail(c, 307n, "client Finished mismatch");
    } else {
      const c1 = queueFrame(qconnWithHs(c, qhsWithStep(hs, 12n)), 2n, FHandshakeDone());
      return qconnWithDiscard(qconnWithState(c1, 1n), (qconnDiscard(c1) | 2n));
    }
  }

  /** Dispatch one complete handshake message by role, space and expected step. */
  // local
  function hsMsg(c: QConn, i: bigint, mt: bigint, body: string, raw: string): QConn {
    const step = qhsStep(qconnHs(c));
    const cl = qconnClient(c);
    if ((al_truthy(cl) && (i === 0n) && (mt === 2n) && (step === 0n))) {
      return cliOnSh(c, body, raw);
    } else if ((al_truthy(cl) && (i === 1n) && (mt === 8n) && (step === 1n))) {
      return cliOnEe(c, body, raw);
    } else if ((al_truthy(cl) && (i === 1n) && (mt === 11n) && (step === 2n))) {
      return cliOnCert(c, body, raw);
    } else if ((al_truthy(cl) && (i === 1n) && (mt === 15n) && (step === 3n))) {
      return cliOnCv(c, body, raw);
    } else if ((al_truthy(cl) && (i === 1n) && (mt === 20n) && (step === 4n))) {
      return cliOnFin(c, body, raw);
    } else if (((!al_truthy(cl)) && (i === 0n) && (mt === 1n) && (step === 10n))) {
      return srvOnCh(c, body, raw);
    } else if (((!al_truthy(cl)) && (i === 1n) && (mt === 20n) && (step === 11n))) {
      return srvOnFin(c, body, raw);
    } else {
      return fail(c, 266n, "unexpected handshake message");
    }
  }

  /** Parse and dispatch every complete handshake message buffered in space i. */
  // local
  function hsDrive(c: QConn, i: bigint): QConn {
    const sp = cspace(c, i);
    const buf = qspaceCryptoBuf(sp);
    if (((al_len(buf) < 4n) || al_truthy(connDone(c)))) {
      return c;
    } else {
      const mlen = rd24(buf, 1n);
      if ((mlen > 16384n)) {
        return fail(c, 306n, "handshake message too large");
      } else if ((al_wrap((4n + mlen)) > al_len(buf))) {
        return c;
      } else {
        const raw = al_sub(buf, 0n, al_wrap((4n + mlen)));
        const c1 = cset(c, i, qspaceWithCryptoBuf(sp, al_sub(buf, al_wrap((4n + mlen)), al_len(buf))));
        return hsDrive(hsMsg(c1, i, al_at(raw, 0n), al_sub(raw, 4n, al_len(raw)), raw), i);
      }
    }
  }

  /** Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes. */
  // local
  function onCrypto(c: QConn, i: bigint, off: bigint, d: string): QConn {
    const sp = cspace(c, i);
    const rxo = qspaceCryptoRxOff(sp);
    if ((off < 0n)) {
      return fail(c, 7n, "negative CRYPTO offset");
    } else if ((off > al_wrap((al_wrap((rxo + 65536n)) - al_len(d))))) {
      return fail(c, 13n, "CRYPTO buffer exceeded");
    } else if ((off <= al_wrap((rxo - al_len(d))))) {
      return c;
    } else {
      const ins = reasmInsert(qspaceCryptoRx(sp), rxo, off, d, cryptoChunkCap());
      if ((!al_truthy(rxinsOk(ins)))) {
        return fail(c, 13n, "too many CRYPTO fragments");
      } else {
        const sp2 = qspaceWithCryptoBuf(
          qspaceWithCryptoRxOff(qspaceWithCryptoRx(sp, rxinsChunks(ins)), rxinsOff(ins)),
          bytesConcat(cons(qspaceCryptoBuf(sp), rxinsData(ins)))
        );
        return hsDrive(cset(c, i, sp2), i);
      }
    }
  }

  /** Height of a sent-packet tree (0 when empty). */
  // local
  function snHeight(st: SentTree): bigint {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const h = __xar_m.h;
      return h;
    }
    return 0n;
  }

  /** Number of in-flight packets in a sent-packet tree, cached in every node. */
  // local
  function snCount(st: SentTree): bigint {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const n = __xar_m.n;
      return n;
    }
    return 0n;
  }

  /** Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value. */
  // local
  function snTmax(st: SentTree): bigint {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const tm = __xar_m.tmax;
      return tm;
    }
    return -1n;
  }

  /** Node over two subtrees with its cached height, packet count and latest send time. */
  // local
  function snNode(l: SentTree, p: QSent, r: SentTree): SentTree {
    return SnNode(
      l,
      p,
      r,
      al_wrap((1n + imax(snHeight(l), snHeight(r)))),
      al_wrap((1n + al_wrap((snCount(l) + snCount(r))))),
      imax(qsentTime(p), imax(snTmax(l), snTmax(r)))
    );
  }

  /** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
  // local
  function snBalance(l: SentTree, p: QSent, r: SentTree): SentTree {
    const hl = snHeight(l);
    const hr = snHeight(r);
    if ((hl > al_wrap((hr + 1n)))) {
      const __xar_m = l;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
        const ll = __xar_m.l;
        const lp = __xar_m.p;
        const lr = __xar_m.r;
        if ((snHeight(ll) >= snHeight(lr))) {
          return snNode(ll, lp, snNode(lr, p, r));
        } else {
          const __xar_m_2 = lr;
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "SnNode")) {
            const ml = __xar_m_2.l;
            const mp = __xar_m_2.p;
            const mr = __xar_m_2.r;
            return snNode(snNode(ll, lp, ml), mp, snNode(mr, p, r));
          }
          return snNode(l, p, r);
        }
      }
      return snNode(l, p, r);
    } else if ((hr > al_wrap((hl + 1n)))) {
      const __xar_m = r;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
        const rl = __xar_m.l;
        const rp = __xar_m.p;
        const rr = __xar_m.r;
        if ((snHeight(rr) >= snHeight(rl))) {
          return snNode(snNode(l, p, rl), rp, rr);
        } else {
          const __xar_m_2 = rl;
          if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "SnNode")) {
            const ml = __xar_m_2.l;
            const mp = __xar_m_2.p;
            const mr = __xar_m_2.r;
            return snNode(snNode(l, p, ml), mp, snNode(mr, rp, rr));
          }
          return snNode(l, p, r);
        }
      }
      return snNode(l, p, r);
    } else {
      return snNode(l, p, r);
    }
  }

  /** Insert packet p (replacing an entry with the same packet number). */
  // local
  function snPut(st: SentTree, p: QSent): SentTree {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      if ((qsentPn(p) < qsentPn(q))) {
        return snBalance(snPut(l, p), q, r);
      } else if ((qsentPn(p) > qsentPn(q))) {
        return snBalance(l, q, snPut(r, p));
      } else {
        return snNode(l, p, r);
      }
    }
    return snNode(SnTip(), p, SnTip());
  }

  /** In-flight packet pn, or nil. */
  // local
  function snGet(st: SentTree, pn: bigint): QSent | null {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      if ((pn < qsentPn(q))) {
        return snGet(l, pn);
      } else if ((pn > qsentPn(q))) {
        return snGet(r, pn);
      } else {
        return q;
      }
    }
    return null;
  }

  /** Oldest (lowest numbered) in-flight packet, or nil when the tree is empty. */
  // local
  function snMin(st: SentTree): QSent | null {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      if ((snCount(l) === 0n)) {
        return q;
      } else {
        return snMin(l);
      }
    }
    return null;
  }

  /** Tree without its lowest numbered packet. */
  // local
  function snDropMin(st: SentTree): SentTree {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      if ((snCount(l) === 0n)) {
        return r;
      } else {
        return snBalance(snDropMin(l), q, r);
      }
    }
    return st;
  }

  /** Tree without packet pn (unchanged when pn is not in flight). */
  // local
  function snDel(st: SentTree, pn: bigint): SentTree {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      if ((pn < qsentPn(q))) {
        return snBalance(snDel(l, pn), q, r);
      } else if ((pn > qsentPn(q))) {
        return snBalance(l, q, snDel(r, pn));
      } else {
        const m = snMin(r);
        if ((m === null)) {
          return l;
        } else {
          return snBalance(l, m, snDropMin(r));
        }
      }
    }
    return st;
  }

  /**
   * Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
   * packets returned.
   */
  // local
  function snRangeDesc(st: SentTree, lo: bigint, hi: bigint, acc: readonly QSent[]): readonly QSent[] {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      const k = qsentPn(q);
      const acc1 = ((k > lo) ? snRangeDesc(l, lo, hi, acc) : acc);
      const acc2 = (((k >= lo) && (k <= hi)) ? cons(q, acc1) : acc1);
      if ((k < hi)) {
        return snRangeDesc(r, lo, hi, acc2);
      } else {
        return acc2;
      }
    }
    return acc;
  }

  /** Every in-flight packet in descending packet number order, prepended to acc. */
  // local
  function snAll(st: SentTree, acc: readonly QSent[]): readonly QSent[] {
    const __xar_m = st;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "SnNode")) {
      const l = __xar_m.l;
      const q = __xar_m.p;
      const r = __xar_m.r;
      return snAll(r, cons(q, snAll(l, acc)));
    }
    return acc;
  }

  /** Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms. */
  // local
  function lossDelay(c: QConn): bigint {
    const cc = qconnCc(c);
    return imax(1000000n, al_wrap(al_div(al_wrap((9n * imax(qcongSrtt(cc), qcongLatest(cc)))), 8n)));
  }

  /** Probe timeout period for space i, before exponential backoff. */
  // local
  function ptoPeriod(c: QConn, i: bigint): bigint {
    const cc = qconnCc(c);
    return al_wrap((qcongSrtt(cc) + al_wrap((imax(al_wrap((4n * qcongRttvar(cc))), 1000000n) + ((i === 2n) ? 5000000n : 0n)))));
  }

  /** Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3). */
  // local
  function rttUpdate(c: QConn, sample: bigint): QConn {
    const cc = qconnCc(c);
    const s = imax(sample, 1000n);
    return qconnWithCc(
      c,
      (
        (qcongLatest(cc) === 0n)
          ? qcongWithLatest(qcongWithRttvar(qcongWithSrtt(cc, s), al_wrap(al_div(s, 2n))), s)
          : (() => {
            const var_ = al_wrap((al_wrap(al_div(al_wrap((3n * qcongRttvar(cc))), 4n)) + al_wrap(al_div(imax(al_wrap((qcongSrtt(cc) - s)), al_wrap((s - qcongSrtt(cc)))), 4n))));
            return qcongWithLatest(
              qcongWithRttvar(
                qcongWithSrtt(
                  cc,
                  al_wrap((al_wrap(al_div(al_wrap((7n * qcongSrtt(cc))), 8n)) + al_wrap(al_div(s, 8n))))
                ),
                var_
              ),
              s
            );
          })()
      )
    );
  }

  /** NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance. */
  // local
  function ccOnAck(cc: QCong, p: QSent): QCong {
    const bif = qcongWithBif(cc, imax(0n, al_wrap((qcongBif(cc) - qsentSize(p)))));
    if ((qsentTime(p) <= qcongRecovery(cc))) {
      return bif;
    } else if ((qcongCwnd(cc) < qcongSsthresh(cc))) {
      return qcongWithCwnd(bif, al_wrap((qcongCwnd(cc) + qsentSize(p))));
    } else {
      return qcongWithCwnd(
        bif,
        al_wrap((qcongCwnd(cc) + imax(1n, al_wrap(al_div(al_wrap((1200n * qsentSize(p))), qcongCwnd(cc))))))
      );
    }
  }

  /** NewReno congestion event: halve the window once per recovery period. */
  // local
  function ccOnLoss(cc: QCong, sentTime: bigint, now: bigint): QCong {
    if ((sentTime <= qcongRecovery(cc))) {
      return cc;
    } else {
      const half = imax(2400n, al_wrap(al_div(qcongCwnd(cc), 2n)));
      return qcongWithCwnd(qcongWithSsthresh(qcongWithRecovery(cc, now), half), half);
    }
  }

  /** Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated). */
  // local
  function retxFrames(fs: readonly QFrame[], acc: readonly QFrame[]): readonly QFrame[] {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      const f = head(fs);
      const __xar_m = f;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FAck")) {
        return retxFrames(tail(fs), acc);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPadding")) {
        return retxFrames(tail(fs), acc);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FConnClose")) {
        return retxFrames(tail(fs), acc);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPathResponse")) {
        return retxFrames(tail(fs), acc);
      }
      return retxFrames(tail(fs), cons(f, acc));
    }
  }

  /** Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN. */
  // local
  function liveFrames(c: QConn, fs: readonly QFrame[], acc: readonly QFrame[]): readonly QFrame[] {
    if ((fs === null)) {
      return reverse(acc);
    } else {
      const f = head(fs);
      const __xar_m = f;
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FStream")) {
        const sid = __xar_m.sid;
        if ((qconnStreams(c).has(sid) && al_truthy(qstreamTxReset(qconnStreams(c).get(sid))))) {
          return liveFrames(c, tail(fs), acc);
        } else {
          return liveFrames(c, tail(fs), cons(f, acc));
        }
      }
      return liveFrames(c, tail(fs), cons(f, acc));
    }
  }

  /** Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i. */
  // local
  function requeue(c: QConn, i: bigint, p: QSent): QConn {
    const fs = liveFrames(c, retxFrames(qsentFrames(p), null), null);
    const sp = cspace(c, i);
    const cnt = qconnCnt(c);
    return qconnWithCnt(
      cset(c, i, qspaceWithPending(sp, append(fs, qspacePending(sp)))),
      qcntWithRetx(cnt, al_wrap((qcntRetx(cnt) + al_len(fs))))
    );
  }

  /** Process each newly acknowledged packet of space i, in descending packet number order. */
  // local
  function ackEach(c: QConn, i: bigint, ps: readonly QSent[]): QConn {
    if ((ps === null)) {
      return c;
    } else {
      const sp = cspace(c, i);
      const p = head(ps);
      const c1 = cset(c, i, qspaceWithSent(sp, snDel(qspaceSent(sp), qsentPn(p))));
      return ackEach(qconnWithCc(c1, ccOnAck(qconnCc(c1), p)), i, tail(ps));
    }
  }

  /**
   * True when every range of rs is non-empty and lies strictly below the range before it, as in every
   * decoded ACK frame, so no packet number falls in two ranges.
   */
  // local
  function rangesDescending(rs: readonly [bigint, bigint][]): boolean {
    if ((rs === null)) {
      return true;
    } else {
      return rangesDescLoop(tail(rs), head(rs));
    }
  }

  /** ranges-descending step: prev is the range before rs. */
  // local
  function rangesDescLoop(rs: readonly [bigint, bigint][], prev: [bigint, bigint]): boolean {
    if ((tail(prev) > head(prev))) {
      return null;
    } else if ((rs === null)) {
      return true;
    } else if ((head(head(rs)) >= tail(prev))) {
      return null;
    } else {
      return rangesDescLoop(tail(rs), head(rs));
    }
  }

  /** In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order). */
  // local
  function ackedScan(ps: readonly QSent[], rs: readonly [bigint, bigint][], acc: readonly QSent[]): readonly QSent[] {
    if ((ps === null)) {
      return acc;
    } else {
      return ackedScan(tail(ps), rs, (al_truthy(inRanges(rs, qsentPn(head(ps)))) ? cons(head(ps), acc) : acc));
    }
  }

  /** In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order. */
  // local
  function ackedRangesLoop(sent: SentTree, rs: readonly [bigint, bigint][], acc: readonly QSent[]): readonly QSent[] {
    if ((rs === null)) {
      return acc;
    } else {
      return ackedRangesLoop(sent, tail(rs), snRangeDesc(sent, tail(head(rs)), head(head(rs)), acc));
    }
  }

  /**
   * In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
   * and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
   * over every packet in flight; any other range list (built only by local callers) is scanned in full.
   */
  // local
  function ackedPackets(sent: SentTree, rs: readonly [bigint, bigint][]): readonly QSent[] {
    if (al_truthy(rangesDescending(rs))) {
      return ackedRangesLoop(sent, reverse(rs), null);
    } else {
      return ackedScan(reverse(snAll(sent, null)), rs, null);
    }
  }

  /**
   * Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
   * the same order.
   */
  // local
  function lostPackets(ps: readonly QSent[], la: bigint, cutoff: bigint, acc: readonly QSent[]): readonly QSent[] {
    if ((ps === null)) {
      return reverse(acc);
    } else {
      const p = head(ps);
      return lostPackets(tail(ps), la, cutoff, (((al_wrap((la - qsentPn(p))) >= 3n) || (qsentTime(p) <= cutoff)) ? cons(p, acc) : acc));
    }
  }

  /** Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion. */
  // local
  function declareLost(c: QConn, i: bigint, ps: readonly QSent[], latest: bigint, now: bigint): QConn {
    if ((ps === null)) {
      return qconnWithCc(c, ccOnLoss(qconnCc(c), latest, now));
    } else {
      const sp = cspace(c, i);
      const p = head(ps);
      const c1 = cset(c, i, qspaceWithSent(sp, snDel(qspaceSent(sp), qsentPn(p))));
      const cc = qconnCc(c1);
      const cnt = qconnCnt(c1);
      const c2 = qconnWithCnt(
        qconnWithCc(c1, qcongWithBif(cc, imax(0n, al_wrap((qcongBif(cc) - qsentSize(p)))))),
        qcntWithLost(cnt, al_wrap((qcntLost(cnt) + 1n)))
      );
      return declareLost(requeue(c2, i, p), i, tail(ps), imax(latest, qsentTime(p)), now);
    }
  }

  /**
   * In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
   * candidates for loss and time-threshold deadlines.
   */
  // local
  function belowLargestAcked(sp: QSpace): readonly QSent[] {
    return snRangeDesc(qspaceSent(sp), -1n, al_wrap((qspaceLargestAcked(sp) - 1n)), null);
  }

  /** Run packet- and time-threshold loss detection on space i. */
  // local
  function detectLoss(c: QConn, i: bigint, now: bigint): QConn {
    const sp = cspace(c, i);
    const la = qspaceLargestAcked(sp);
    if ((la < 0n)) {
      return c;
    } else {
      const lost = lostPackets(belowLargestAcked(sp), la, al_wrap((now - lossDelay(c))), null);
      if ((lost === null)) {
        return c;
      } else {
        return declareLost(c, i, lost, 0n, now);
      }
    }
  }

  /** Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses. */
  // local
  function onAck(c: QConn, i: bigint, rs: readonly [bigint, bigint][], now: bigint): QConn {
    if ((rs === null)) {
      return fail(c, 7n, "empty ACK ranges");
    } else {
      return onAckNe(c, i, rs, now);
    }
  }

  /** on-ack body for a non-empty range list. */
  // local
  function onAckNe(c: QConn, i: bigint, rs: readonly [bigint, bigint][], now: bigint): QConn {
    const sp = cspace(c, i);
    const largest = head(head(rs));
    if ((largest >= qspaceNextPn(sp))) {
      return fail(c, 10n, "ACK of unsent packet");
    } else {
      const sent = qspaceSent(sp);
      const acked = ackedPackets(sent, rs);
      if ((acked === null)) {
        return c;
      } else {
        const c1 = ackEach(c, i, acked);
        const lp = snGet(sent, largest);
        const c2 = ((lp === null) ? c1 : rttUpdate(c1, al_wrap((now - qsentTime(lp)))));
        const sp2 = cspace(c2, i);
        const c3 = cset(c2, i, qspaceWithLargestAcked(sp2, imax(largest, qspaceLargestAcked(sp2))));
        const c4 = qconnWithCc(c3, qcongWithPtoCount(qconnCc(c3), 0n));
        return detectLoss(c4, i, now);
      }
    }
  }

  /** Earliest non-negative deadline of ps (send time plus delay), else best. */
  // local
  function lossDeadlineLoop(ps: readonly QSent[], delay: bigint, best: bigint): bigint {
    if ((ps === null)) {
      return best;
    } else {
      const dl = al_wrap((qsentTime(head(ps)) + delay));
      return lossDeadlineLoop(tail(ps), delay, (((dl >= 0n) && ((best < 0n) || (dl < best))) ? dl : best));
    }
  }

  /** Earliest time-threshold loss deadline for space i, or -1. */
  // local
  function lossDeadline(c: QConn, i: bigint): bigint {
    return lossDeadlineLoop(belowLargestAcked(cspace(c, i)), lossDelay(c), -1n);
  }

  /** PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight. */
  // local
  function ptoDeadline(c: QConn, i: bigint): bigint {
    const sp = cspace(c, i);
    const ls = snTmax(qspaceSent(sp));
    if (((ls < 0n) || (!al_truthy(keysOk(qspaceTx(sp)))))) {
      return -1n;
    } else {
      return al_wrap((ls + al_wrap((ptoPeriod(c, i) * al_wrap((1n << (imin(10n, qcongPtoCount(qconnCc(c))) & 63n)))))));
    }
  }

  /** Minimum of two deadlines where -1 means none. */
  // local
  function dlMin(a: bigint, b: bigint): bigint {
    if ((a < 0n)) {
      return b;
    } else if ((b < 0n)) {
      return a;
    } else if ((a < b)) {
      return a;
    } else {
      return b;
    }
  }

  /** Earliest PTO deadline across spaces. */
  // local
  function ptoAny(c: QConn): bigint {
    return dlMin(ptoDeadline(c, 0n), dlMin(ptoDeadline(c, 1n), ptoDeadline(c, 2n)));
  }

  /** Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut). */
  // local
  function probeSpace(c: QConn, i: bigint): QConn {
    const sp = cspace(c, i);
    const p = snMin(qspaceSent(sp));
    if (((p === null) || (!al_truthy(keysOk(qspaceTx(sp)))))) {
      return c;
    } else {
      const c1 = cset(c, i, qspaceWithSent(sp, snDropMin(qspaceSent(sp))));
      const cc = qconnCc(c1);
      return requeue(qconnWithCc(c1, qcongWithBif(cc, imax(0n, al_wrap((qcongBif(cc) - qsentSize(p)))))), i, p);
    }
  }

  /** PTO expiry: back off and send up to two probe packets that bypass the congestion window. */
  // local
  function onPto(c: QConn): QConn {
    const c1 = probeSpace(probeSpace(probeSpace(c, 0n), 1n), 2n);
    const cc = qconnCc(c1);
    return qconnWithCc(c1, qcongWithProbes(qcongWithPtoCount(cc, al_wrap((qcongPtoCount(cc) + 1n))), 2n));
  }

  /** True when sid was initiated by this endpoint. */
  // local
  function localSid(c: QConn, sid: bigint): boolean {
    return al_bool(((sid & 1n) === (al_truthy(qconnClient(c)) ? 0n : 1n)));
  }

  /** True for unidirectional stream ids. */
  // local
  function uniSid(sid: bigint): boolean {
    return al_bool(((sid & 2n) === 2n));
  }

  /** Replace stream sid. */
  // local
  function putStream(c: QConn, st: QStream): QConn {
    return qconnWithStreams(c, mapPut(qconnStreams(c), qstreamId(st), st));
  }

  /** Append sid to the round-robin send queue unless already present. */
  // local
  function enqueueSend(c: QConn, sid: bigint): QConn {
    if (al_truthy(member(sid, qconnSendq(c)))) {
      return c;
    } else {
      return qconnWithSendq(c, append(qconnSendq(c), [sid]));
    }
  }

  /** True when a stream has bytes or a FIN waiting to be sent. */
  // local
  function streamSendable(st: QStream): boolean {
    return (
      (!al_truthy(qstreamTxReset(st)))
        ? (
          (al_len(qstreamTxBuf(st)) > 0n)
            ? true
            : (al_truthy(qstreamTxFin(st)) ? al_bool((!al_truthy(qstreamTxFinSent(st)))) : null)
        )
        : null
    );
  }

  /** Re-enqueue every stream with pending data (after a MAX_DATA credit increase). */
  // local
  function enqueueAll(c: QConn, ks: readonly bigint[]): QConn {
    if ((ks === null)) {
      return c;
    } else {
      return enqueueAll((al_truthy(streamSendable(qconnStreams(c).get(head(ks)))) ? enqueueSend(c, head(ks)) : c), tail(ks));
    }
  }

  /** Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2). */
  // local
  function openPeerStreams(c: QConn, uni: boolean, from: bigint, to_2: bigint): QConn {
    if ((from > to_2)) {
      const fl = qconnFlow(c);
      return qconnWithFlow(
        c,
        (
          al_truthy(uni)
            ? qflowWithPeerUniCount(fl, al_wrap((to_2 + 1n)))
            : qflowWithPeerBidiCount(fl, al_wrap((to_2 + 1n)))
        )
      );
    } else {
      const fl = qconnFlow(c);
      const sid = al_wrap((al_wrap((from * 4n)) + al_wrap(((al_truthy(qconnClient(c)) ? 1n : 0n) + (al_truthy(uni) ? 2n : 0n)))));
      const st = newStream(sid, (al_truthy(uni) ? 0n : qflowPeerSdBl(fl)), quicconfigMaxStreamData(qconnCfg(c)));
      return openPeerStreams(qconnWithNewStreams(putStream(c, st), append(qconnNewStreams(c), [sid])), uni, al_wrap((from + 1n)), to_2);
    }
  }

  /** Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit. */
  // local
  function maybeGc(c: QConn, sid: bigint): QConn {
    if ((!qconnStreams(c).has(sid))) {
      return c;
    } else {
      const st = qconnStreams(c).get(sid);
      const local = localSid(c, sid);
      const uni = uniSid(sid);
      const rxDone = al_or(
        (al_truthy(uni) ? local : null),
        () => al_or(qstreamFinDelivered(st), () => al_bool((qstreamRxReset(st) >= 0n)))
      );
      const txDone = al_or(
        (al_truthy(uni) ? al_bool((!al_truthy(local))) : null),
        () => al_or(
          qstreamTxReset(st),
          () => (al_truthy(qstreamTxFinSent(st)) ? al_bool((al_len(qstreamTxBuf(st)) === 0n)) : null)
        )
      );
      if ((!(al_truthy(rxDone) && al_truthy(txDone)))) {
        return c;
      } else {
        const c1 = qconnWithNewStreams(
          qconnWithStreams(c, mapDel(qconnStreams(c), sid)),
          dropSid(qconnNewStreams(c), sid, null)
        );
        if (al_truthy(local)) {
          return c1;
        } else {
          return creditStreams(c1, uni);
        }
      }
    }
  }

  /**
   * Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
   * stays bounded by the live stream map (itself bounded by MAX_STREAMS).
   */
  // local
  function dropSid(xs: readonly bigint[], sid: bigint, acc: readonly bigint[]): readonly bigint[] {
    if ((xs === null)) {
      return reverse(acc);
    } else if ((head(xs) === sid)) {
      return dropSid(tail(xs), sid, acc);
    } else {
      return dropSid(tail(xs), sid, cons(head(xs), acc));
    }
  }

  /** Count a closed peer stream and raise MAX_STREAMS when half the window has been used. */
  // local
  function creditStreams(c: QConn, uni: boolean): QConn {
    const fl = qconnFlow(c);
    const w = quicconfigMaxStreams(qconnCfg(c));
    const closed = al_wrap((1n + (al_truthy(uni) ? qflowPeerUniClosed(fl) : qflowPeerBidiClosed(fl))));
    const lim = (al_truthy(uni) ? qflowOurMaxUni(fl) : qflowOurMaxBidi(fl));
    const fl1 = (al_truthy(uni) ? qflowWithPeerUniClosed(fl, closed) : qflowWithPeerBidiClosed(fl, closed));
    if ((al_wrap((lim - closed)) >= imax(1n, al_wrap(al_div(w, 2n))))) {
      return qconnWithFlow(c, fl1);
    } else {
      const nl = al_wrap((closed + w));
      return queueFrame(qconnWithFlow(c, (al_truthy(uni) ? qflowWithOurMaxUni(fl1, nl) : qflowWithOurMaxBidi(fl1, nl))), 2n, FMaxStreams(al_bool((!al_truthy(uni))), nl));
    }
  }

  /** Accept STREAM data for an existing stream with flow control and final size checks. */
  // local
  function streamRx(c: QConn, sid: bigint, off: bigint, d: string, fin: boolean): QConn {
    const st = qconnStreams(c).get(sid);
    const rxfin = qstreamRxFin(st);
    const high = qstreamRxHigh(st);
    const fl = qconnFlow(c);
    const end = (
      ((off < 0n) || (off > al_wrap((qstreamRxMax(st) - al_len(d)))))
        ? -1n
        : al_wrap((off + al_len(d)))
    );
    if ((off < 0n)) {
      return fail(c, 7n, "negative STREAM offset");
    } else if (((qstreamRxReset(st) >= 0n) && (off > al_wrap((rxfin - al_len(d)))))) {
      return fail(c, 6n, "data beyond reset final size");
    } else if (((qstreamRxReset(st) >= 0n) && al_truthy(fin) && (!(al_wrap((off + al_len(d))) === rxfin)))) {
      return fail(c, 6n, "final size changed after reset");
    } else if ((qstreamRxReset(st) >= 0n)) {
      return c;
    } else if ((end < 0n)) {
      return fail(c, 3n, "stream flow control exceeded");
    } else if (((rxfin >= 0n) && (end > rxfin))) {
      return fail(c, 6n, "data beyond final size");
    } else if ((al_truthy(fin) && (rxfin >= 0n) && (!(end === rxfin)))) {
      return fail(c, 6n, "final size changed");
    } else if ((al_truthy(fin) && (end < high))) {
      return fail(c, 6n, "final size below received data");
    } else {
      const delta = imax(0n, al_wrap((end - high)));
      if ((delta > al_wrap((qflowRxMaxData(fl) - qflowRxData(fl))))) {
        return fail(c, 3n, "connection flow control exceeded");
      } else {
        const ins = reasmInsert(qstreamRxChunks(st), qstreamRxOff(st), off, d, streamChunkCap());
        if ((!al_truthy(rxinsOk(ins)))) {
          return fail(c, 10n, "too many out-of-order stream fragments");
        } else {
          const new_ = rxinsData(ins);
          const st2 = makeQstream(
            sid,
            qstreamTxBuf(st),
            qstreamTxOff(st),
            qstreamTxFin(st),
            qstreamTxFinSent(st),
            qstreamTxMax(st),
            qstreamTxReset(st),
            rxinsChunks(ins),
            rxinsOff(ins),
            revOnto(new_, qstreamRxReady(st)),
            al_wrap((qstreamRxReadyLen(st) + chunksLen(new_, 0n))),
            (al_truthy(fin) ? end : rxfin),
            imax(high, end),
            qstreamRxMax(st),
            qstreamRxRead(st),
            -1n,
            qstreamFinDelivered(st)
          );
          return qconnWithFlow(putStream(c, st2), qflowWithRxData(fl, al_wrap((qflowRxData(fl) + delta))));
        }
      }
    }
  }

  /** Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits. */
  // local
  function onStream(c: QConn, sid: bigint, off: bigint, d: string, fin: boolean): QConn {
    const local = localSid(c, sid);
    const uni = uniSid(sid);
    const fl = qconnFlow(c);
    const idx = (sid >> 2n);
    if ((al_truthy(local) && al_truthy(uni))) {
      return fail(c, 5n, "STREAM on local unidirectional stream");
    } else if (qconnStreams(c).has(sid)) {
      return streamRx(c, sid, off, d, fin);
    } else if (al_truthy(local)) {
      if ((idx < (al_truthy(uni) ? qflowNextUni(fl) : qflowNextBidi(fl)))) {
        return c;
      } else {
        return fail(c, 5n, "STREAM on unopened stream");
      }
    } else {
      const cnt = (al_truthy(uni) ? qflowPeerUniCount(fl) : qflowPeerBidiCount(fl));
      const lim = (al_truthy(uni) ? qflowOurMaxUni(fl) : qflowOurMaxBidi(fl));
      if ((idx < cnt)) {
        return c;
      } else if ((idx >= lim)) {
        return fail(c, 4n, "stream limit exceeded");
      } else {
        return streamRx(openPeerStreams(c, uni, cnt, idx), sid, off, d, fin);
      }
    }
  }

  /**
   * RESET_STREAM from the peer: validate the final size against the final-size rules and both flow
   * control limits (RFC 9000 Sections 4.5, 19.4), drop buffered data, return the discarded bytes as
   * connection credit, record the code and collect the stream once both directions are done.
   */
  // local
  function onReset(c: QConn, sid: bigint, code: bigint, final: bigint): QConn {
    if ((al_truthy(localSid(c, sid)) && al_truthy(uniSid(sid)))) {
      return fail(c, 5n, "RESET_STREAM on local unidirectional stream");
    } else if ((!qconnStreams(c).has(sid))) {
      const uni = uniSid(sid);
      const fl = qconnFlow(c);
      const idx = (sid >> 2n);
      const cnt = (al_truthy(uni) ? qflowPeerUniCount(fl) : qflowPeerBidiCount(fl));
      const lim = (al_truthy(uni) ? qflowOurMaxUni(fl) : qflowOurMaxBidi(fl));
      if (al_truthy(localSid(c, sid))) {
        if ((idx < qflowNextBidi(fl))) {
          return c;
        } else {
          return fail(c, 5n, "RESET_STREAM on unopened stream");
        }
      } else if ((idx < cnt)) {
        return c;
      } else if ((idx >= lim)) {
        return fail(c, 4n, "stream limit exceeded");
      } else {
        return onReset(openPeerStreams(c, uni, cnt, idx), sid, code, final);
      }
    } else {
      const st = qconnStreams(c).get(sid);
      const fl = qconnFlow(c);
      const delta = imax(0n, al_wrap((final - qstreamRxHigh(st))));
      if ((qstreamRxReset(st) >= 0n)) {
        if ((final === qstreamRxFin(st))) {
          return c;
        } else {
          return fail(c, 6n, "reset final size changed");
        }
      } else if ((final < qstreamRxHigh(st))) {
        return fail(c, 6n, "reset final size below received data");
      } else if (((qstreamRxFin(st) >= 0n) && (!(final === qstreamRxFin(st))))) {
        return fail(c, 6n, "reset final size changed");
      } else if ((final > qstreamRxMax(st))) {
        return fail(c, 3n, "reset final size exceeds stream flow control");
      } else if ((delta > al_wrap((qflowRxMaxData(fl) - qflowRxData(fl))))) {
        return fail(c, 3n, "reset final size exceeds connection flow control");
      } else {
        const st2 = qstreamWithRxChunks(
          qstreamWithRxReadyLen(
            qstreamWithRxReady(qstreamWithRxFin(qstreamWithRxReset(st, code), final), null),
            0n
          ),
          CkTip()
        );
        const c1 = qconnWithFlow(putStream(c, st2), qflowWithRxData(fl, al_wrap((qflowRxData(fl) + delta))));
        const c2 = consumeCredit(c1, st2, imax(0n, al_wrap((final - qstreamRxRead(st)))));
        return maybeGc(c2, sid);
      }
    }
  }

  /** Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size. */
  // local
  function resetLocal(c: QConn, sid: bigint, code: bigint): QConn {
    if ((!qconnStreams(c).has(sid))) {
      return c;
    } else {
      const st = qconnStreams(c).get(sid);
      if ((al_truthy(qstreamTxReset(st)) || (al_truthy(uniSid(sid)) && (!(al_truthy(localSid(c, sid))))))) {
        return c;
      } else {
        return maybeGc(queueFrame(putStream(c, qstreamWithTxBuf(qstreamWithTxReset(st, true), "")), 2n, FResetStream(sid, code, qstreamTxOff(st))), sid);
      }
    }
  }

  /** Apply a MAX_STREAM_DATA credit and wake the stream's sender. */
  // local
  function onMaxStreamData(c: QConn, sid: bigint, n: bigint): QConn {
    if ((!qconnStreams(c).has(sid))) {
      return c;
    } else {
      const st = qconnStreams(c).get(sid);
      if ((n <= qstreamTxMax(st))) {
        return c;
      } else {
        const c1 = putStream(c, qstreamWithTxMax(st, n));
        if (al_truthy(streamSendable(st))) {
          return enqueueSend(c1, sid);
        } else {
          return c1;
        }
      }
    }
  }

  /**
   * Validate a STOP_SENDING or MAX_STREAM_DATA frame, both about our sending part of sid: a receive-only
   * (peer unidirectional) stream or an unopened local stream is STREAM_STATE_ERROR (RFC 9000 Sections
   * 19.5 and 19.10), and an unopened peer bidirectional stream is opened implicitly (Section 3.2).
   */
  // local
  function sendPartFrame(c: QConn, sid: bigint, what: string): QConn {
    const local = localSid(c, sid);
    const uni = uniSid(sid);
    const fl = qconnFlow(c);
    const idx = (sid >> 2n);
    if ((al_truthy(uni) && (!al_truthy(local)))) {
      return fail(c, 5n, (what + " on receive-only stream"));
    } else if (qconnStreams(c).has(sid)) {
      return c;
    } else if (al_truthy(local)) {
      if ((idx < (al_truthy(uni) ? qflowNextUni(fl) : qflowNextBidi(fl)))) {
        return c;
      } else {
        return fail(c, 5n, (what + " on unopened stream"));
      }
    } else if ((idx < qflowPeerBidiCount(fl))) {
      return c;
    } else if ((idx >= qflowOurMaxBidi(fl))) {
      return fail(c, 4n, "stream limit exceeded");
    } else {
      return openPeerStreams(c, null, qflowPeerBidiCount(fl), idx);
    }
  }

  /** Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent. */
  // local
  function maxPathResps(): bigint {
    return 8n;
  }

  /**
   * Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
   * max-path-resps responses are queued.
   */
  // local
  function onPathChallenge(c: QConn, d: string): QConn {
    if ((qconnPathResps(c) >= maxPathResps())) {
      return c;
    } else {
      const sp = cspace(c, 2n);
      return qconnWithPathResps(
        cset(c, 2n, qspaceWithPending(sp, cons(FPathResponse(d), qspacePending(sp)))),
        al_wrap((qconnPathResps(c) + 1n))
      );
    }
  }

  /** Number of PATH_RESPONSE frames among fs. */
  // local
  function countPathResps(fs: readonly QFrame[], acc: bigint): bigint {
    if ((fs === null)) {
      return acc;
    } else {
      return countPathResps(tail(fs), (() => {
        const __xar_m = head(fs);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPathResponse")) {
          return al_wrap((acc + 1n));
        }
        return acc;
      })());
    }
  }

  /**
   * Validate DATA_BLOCKED, STREAM_DATA_BLOCKED and STREAMS_BLOCKED (RFC 9000 Sections 19.12..19.14); only the
   * stream states of STREAM_DATA_BLOCKED can fail, as STREAMS_BLOCKED counts above 2^60 already fail decoding.
   */
  // local
  function onBlocked(c: QConn, kind: bigint, sid: bigint): QConn {
    if (((kind === 20n) || (kind === 22n) || (kind === 23n))) {
      return c;
    } else if ((kind === 21n)) {
      const local = localSid(c, sid);
      const uni = uniSid(sid);
      const fl = qconnFlow(c);
      const idx = (sid >> 2n);
      if ((al_truthy(local) && al_truthy(uni))) {
        return fail(c, 5n, "STREAM_DATA_BLOCKED on send-only stream");
      } else if (qconnStreams(c).has(sid)) {
        return c;
      } else if (al_truthy(local)) {
        if ((idx < qflowNextBidi(fl))) {
          return c;
        } else {
          return fail(c, 5n, "STREAM_DATA_BLOCKED on unopened stream");
        }
      } else {
        const cnt = (al_truthy(uni) ? qflowPeerUniCount(fl) : qflowPeerBidiCount(fl));
        const mlim = (al_truthy(uni) ? qflowOurMaxUni(fl) : qflowOurMaxBidi(fl));
        if ((idx < cnt)) {
          return c;
        } else if ((idx >= mlim)) {
          return fail(c, 4n, "stream limit exceeded");
        } else {
          return openPeerStreams(c, uni, cnt, idx);
        }
      }
    } else {
      return c;
    }
  }

  /** Process an application-space-only frame. */
  // local
  function onAppFrame(c: QConn, f: QFrame): QConn {
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FStream")) {
      const sid = __xar_m.sid;
      const off = __xar_m.off;
      const d = __xar_m.data;
      const fin = __xar_m.fin;
      return onStream(c, sid, off, d, fin);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FResetStream")) {
      const sid = __xar_m.sid;
      const code = __xar_m.code;
      const final = __xar_m.final;
      return onReset(c, sid, code, final);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FStopSending")) {
      const sid = __xar_m.sid;
      const code = __xar_m.code;
      const c1 = sendPartFrame(c, sid, "STOP_SENDING");
      if (al_truthy(connDone(c1))) {
        return c1;
      } else {
        return resetLocal(c1, sid, code);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxData")) {
      const n = __xar_m.limit;
      const fl = qconnFlow(c);
      if ((n <= qflowPeerMaxData(fl))) {
        return c;
      } else {
        return enqueueAll(qconnWithFlow(c, qflowWithPeerMaxData(fl, n)), mapKeys(qconnStreams(c)));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxStreamData")) {
      const sid = __xar_m.sid;
      const n = __xar_m.limit;
      const c1 = sendPartFrame(c, sid, "MAX_STREAM_DATA");
      if (al_truthy(connDone(c1))) {
        return c1;
      } else {
        return onMaxStreamData(c1, sid, n);
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxStreams")) {
      const bidi = __xar_m.bidi;
      const n = __xar_m.limit;
      const fl = qconnFlow(c);
      const lim = imin(n, maxStreamCount());
      return qconnWithFlow(
        c,
        (
          al_truthy(bidi)
            ? qflowWithPeerMaxBidi(fl, imax(lim, qflowPeerMaxBidi(fl)))
            : qflowWithPeerMaxUni(fl, imax(lim, qflowPeerMaxUni(fl)))
        )
      );
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FBlocked")) {
      const kind = __xar_m.kind;
      const sid = __xar_m.sid;
      return onBlocked(c, kind, sid);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPathChallenge")) {
      const d = __xar_m.data;
      return onPathChallenge(c, d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FNewToken")) {
      if (al_truthy(qconnClient(c))) {
        return c;
      } else {
        return fail(c, 10n, "NEW_TOKEN from client");
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FHandshakeDone")) {
      if (al_truthy(qconnClient(c))) {
        return qconnWithDiscard(c, (qconnDiscard(c) | 2n));
      } else {
        return fail(c, 10n, "HANDSHAKE_DONE from client");
      }
    }
    return c;
  }

  /** Process one frame from space i. */
  // local
  function onFrame(c: QConn, i: bigint, f: QFrame, now: bigint): QConn {
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPadding")) {
      return c;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FPing")) {
      return c;
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FAck")) {
      const rs = __xar_m.ranges;
      return onAck(c, i, rs, now);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FCrypto")) {
      const off = __xar_m.off;
      const d = __xar_m.data;
      return onCrypto(c, i, off, d);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FConnClose")) {
      const app = __xar_m.app;
      const code = __xar_m.code;
      if ((al_truthy(app) && (i < 2n))) {
        return fail(c, 10n, "application CONNECTION_CLOSE in handshake space");
      } else {
        return qconnWithPeerCode(qconnWithState(c, 3n), code);
      }
    }
    if ((i < 2n)) {
      return fail(c, 10n, "frame not permitted in handshake space");
    } else {
      return onAppFrame(c, f);
    }
  }

  /** Process frames in order until an error or close. */
  // local
  function framesLoop(c: QConn, i: bigint, fs: readonly QFrame[], now: bigint): QConn {
    if (((fs === null) || al_truthy(connDone(c)))) {
      return c;
    } else {
      return framesLoop(onFrame(c, i, head(fs), now), i, tail(fs), now);
    }
  }

  /**
   * Record an authenticated packet and process its frames; a server treats an authenticated Handshake
   * packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
   * and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
   */
  // local
  function acceptPacket(c: QConn, i: bigint, h: QHdr, up: QPacket, now: bigint): QConn {
    const sp = cspace(c, i);
    const pn = qpacketPn(up);
    const fs = quicDecodeFrames(qpacketPayload(up));
    if (al_truthy(reservedSet(qhdrLong(h), qpacketFirst(up)))) {
      return fail(c, 10n, "reserved header bits set");
    } else if (al_truthy(quicPnWindowDup(qspaceRxRanges(sp), qspaceRxFloor(sp), pn))) {
      if (((pn >= qspaceRxFloor(sp)) && (!(fs === null)) && al_truthy(framesEliciting(fs)))) {
        return cset(c, i, qspaceWithAckPending(sp, true));
      } else {
        return c;
      }
    } else if ((fs === null)) {
      return fail(c, 7n, "frame encoding error");
    } else {
      const win = quicPnWindowAdd(qspaceRxRanges(sp), qspaceRxFloor(sp), pn);
      const sp2 = qspaceWithAckPending(
        qspaceWithLargestRx(
          qspaceWithRxFloor(qspaceWithRxRanges(sp, head(win)), tail(win)),
          imax(pn, qspaceLargestRx(sp))
        ),
        al_or(qspaceAckPending(sp), () => framesEliciting(fs))
      );
      const c1 = cset(c, i, sp2);
      const c2 = (
        (al_truthy(qconnClient(c1)) && (i < 2n) && al_equal(qconnDcid(c1), qconnOdcid(c1)))
          ? qconnWithDcid(c1, qhdrScid(h))
          : c1
      );
      const cnt = qconnCnt(c2);
      const c3 = qconnWithLastRx(qconnWithCnt(c2, qcntWithRecv(cnt, al_wrap((qcntRecv(cnt) + 1n)))), now);
      const c3v = ((i === 1n) ? qconnWithValidated(c3, true) : c3);
      const c4 = framesLoop(c3v, i, fs, now);
      if (((!al_truthy(qconnClient(c4))) && (i === 1n) && al_truthy(keysOk(qspaceTx(qconnSp0(c4)))))) {
        return discardSpace(c4, 0n);
      } else {
        return c4;
      }
    }
  }

  /**
   * Decrypt and process one packet (pkt starts at the packet; h parsed from it); a client drops server
   * Initials with a non-empty token (RFC 9000 Section 17.2.2).
   */
  // local
  function onPacket(c: QConn, pkt: string, h: QHdr, now: bigint): QConn {
    const i = ((!al_truthy(qhdrLong(h))) ? 2n : ((qhdrPtype(h) === 0n) ? 0n : ((qhdrPtype(h) === 2n) ? 1n : -1n)));
    const dcid = qhdrDcid(h);
    const dcidOk = (
      al_equal(dcid, qconnScid(c)) ||
      (al_bool((!al_truthy(qconnClient(c)))) && (al_bool((i < 2n)) && al_equal(dcid, qconnOdcid(c))))
    );
    if (((i < 0n) ||
      (!al_truthy(dcidOk)) ||
      (al_truthy(qconnClient(c)) && (i === 0n) && (al_len(qhdrToken(h)) > 0n)))) {
      return c;
    } else {
      const sp = cspace(c, i);
      if (((i === 2n) && (!al_truthy(qconnClient(c))) && (qconnState(c) === 0n))) {
        if ((al_len(qconnEarly(c)) < 16n)) {
          return qconnWithEarly(c, append(qconnEarly(c), [pkt]));
        } else {
          return c;
        }
      } else if (al_truthy(keysOk(qspaceRx(sp)))) {
        const up = unprotectAny(pkt, h, qspaceRx(sp), qspaceLargestRx(sp));
        if ((up === null)) {
          return c;
        } else {
          return acceptPacket(c, i, h, up, now);
        }
      } else {
        return c;
      }
    }
  }

  /** Server: 1-RTT packets that arrived before the handshake completed. */
  // local
  function replayEarly(c: QConn, xs: readonly string[], now: bigint): QConn {
    if (((xs === null) || al_truthy(connDone(c)))) {
      return c;
    } else {
      const h = quicParseHeader(head(xs), 8n);
      return replayEarly(((h === null) ? c : onPacket(c, head(xs), h, now)), tail(xs), now);
    }
  }

  /**
   * Process every coalesced packet in a datagram; a packet that would not advance strictly past its
   * packet number offset (or past the datagram) ends processing, so the loop always terminates.
   */
  // local
  function pktLoop(c: QConn, d: string, now: bigint): QConn {
    if (((al_len(d) === 0n) || al_truthy(connDone(c)))) {
      return c;
    } else {
      const h = quicParseHeader(d, 8n);
      if ((h === null)) {
        return c;
      } else {
        const end = qhdrEnd(h);
        if (((end <= qhdrPnoff(h)) || (end <= 0n) || (end > al_len(d)))) {
          return c;
        } else {
          return pktLoop(onPacket(c, al_sub(d, 0n, end), h, now), al_sub(d, end, al_len(d)), now);
        }
      }
    }
  }

  /** Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE. */
  // local
  function onDgram(c: QConn, d: string, ip: string, port: bigint, now: bigint): QConn {
    if ((!(al_equal(ip, qconnIp(c)) && (port === qconnPort(c))))) {
      return c;
    } else if ((qconnState(c) === 2n)) {
      const c1 = qconnWithRxBytes(c, al_wrap((qconnRxBytes(c) + al_len(d))));
      if ((qconnCloseResends(c1) < 3n)) {
        return qconnWithCloseDue(c1, true);
      } else {
        return c1;
      }
    } else if ((qconnState(c) === 3n)) {
      return c;
    } else {
      const c1 = pktLoop(qconnWithRxBytes(c, al_wrap((qconnRxBytes(c) + al_len(d)))), d, now);
      if (((qconnState(c1) === 1n) && (!al_truthy(qconnClient(c1))) && (!(qconnEarly(c1) === null)))) {
        return replayEarly(qconnWithEarly(c1, null), qconnEarly(c1), now);
      } else {
        return c1;
      }
    }
  }

  /** Sum (buffered-bytes chunk-count contiguous-offset) over the streams in ks. */
  // local
  function streamTotals(c: QConn, ks: readonly bigint[], b: bigint, n: bigint, off: bigint): readonly bigint[] {
    if ((ks === null)) {
      return [b, n, off];
    } else {
      const st = qconnStreams(c).get(head(ks));
      const ch = qstreamRxChunks(st);
      return streamTotals(c, tail(ks), al_wrap((b + ckBytes(ch))), al_wrap((n + ckCount(ch))), al_wrap((off + qstreamRxOff(st))));
    }
  }

  /**
   * Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
   * starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
   * contiguous-offset accept-queue app-pending rx-max-data), the buffered/chunk/offset fields totalled over every
   * stream plus the CRYPTO buffer of space i; accept-queue is the number of peer streams awaiting accept,
   * app-pending the number of frames queued in the application space and rx-max-data the connection receive limit.
   */
  export function quicDebugFrames(cfg: QuicConfig, client: boolean, i: bigint, fs: readonly QFrame[]): readonly bigint[] {
    const c0 = newConn(client, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null);
    const c = framesLoop(((i === 2n) ? qconnWithState(c0, 1n) : c0), i, fs, 0n);
    const sp = cspace(c, i);
    const cr = qspaceCryptoRx(sp);
    const tot = streamTotals(c, mapKeys(qconnStreams(c)), 0n, 0n, 0n);
    return [
      qconnErrCode(c),
      closeSpace(c),
      al_len(qconnStreams(c)),
      qflowRxData(qconnFlow(c)),
      al_wrap((nth(0n, tot) + ckBytes(cr))),
      al_wrap((nth(1n, tot) + ckCount(cr))),
      al_wrap((nth(2n, tot) + qspaceCryptoRxOff(sp))),
      al_len(qconnNewStreams(c)),
      al_len(qspacePending(qconnSp2(c))),
      qflowRxMaxData(qconnFlow(c))
    ];
  }

  /**
   * Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
   * after each and clearing ack-pending as a flush would.
   */
  // local
  function debugDgramsLoop(c: QConn, i: bigint, ds: readonly string[], acc: readonly (readonly bigint[])[]): readonly (readonly bigint[])[] {
    if ((ds === null)) {
      return reverse(acc);
    } else {
      const c1 = onDgram(c, head(ds), qconnIp(c), qconnPort(c), 0n);
      const sp = cspace(c1, i);
      return debugDgramsLoop(cset(c1, i, qspaceWithAckPending(sp, null)), i, tail(ds), cons([qconnErrCode(c1), (al_truthy(qspaceAckPending(sp)) ? 1n : 0n), qcntRecv(qconnCnt(c1))], acc));
    }
  }

  /**
   * Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
   * original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
   * after each datagram.
   */
  export function quicDebugDgrams(cfg: QuicConfig, client: boolean, i: bigint, ds: readonly string[]): readonly (readonly bigint[])[] {
    return debugDgramsLoop(newConn(client, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null), i, ds, null);
  }

  /**
   * Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
   * time 10 + pn and carries MAX_DATA pn.
   */
  // local
  function debugSent(pn: bigint, hi: bigint, step: bigint, st: SentTree): SentTree {
    if ((pn >= hi)) {
      return st;
    } else {
      return debugSent(al_wrap((pn + step)), hi, step, snPut(st, makeQsent(
        pn,
        al_wrap((10n + pn)),
        al_wrap((1000n + al_wrap((50n * al_mod(pn, 5n))))),
        [FMaxData(pn)]
      )));
    }
  }

  /** Sum of the packet numbers of ps. */
  // local
  function pnSum(ps: readonly QSent[], acc: bigint): bigint {
    if ((ps === null)) {
      return acc;
    } else {
      return pnSum(tail(ps), al_wrap((acc + qsentPn(head(ps)))));
    }
  }

  /** Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit. */
  // local
  function pendingDigest(fs: readonly QFrame[], i: bigint, acc: bigint): bigint {
    if ((fs === null)) {
      return acc;
    } else {
      return pendingDigest(tail(fs), al_wrap((i + 1n)), (() => {
        const __xar_m = head(fs);
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FMaxData")) {
          const v = __xar_m.limit;
          return al_wrap((acc + al_wrap((al_wrap((i + 1n)) * v))));
        }
        return acc;
      })());
    }
  }

  /** Run k PTO expiries. */
  // local
  function debugPtos(c: QConn, k: bigint): QConn {
    if ((k <= 0n)) {
      return c;
    } else {
      return debugPtos(onPto(c), al_wrap((k - 1n)));
    }
  }

  /**
   * Test hook: an established connection with application keys whose application space has packets 0,
   * step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
   * the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
   * bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
   * of that space, pn-sum being the sum of the packet numbers still in flight.
   */
  export function quicDebugAcks(cfg: QuicConfig, n: bigint, step: bigint, fs: readonly QFrame[], now: bigint, ptos: bigint): readonly bigint[] {
    const k = quicDeriveKeys(sha256("acr_quic debug acks"));
    const c0 = installKeys(qconnWithState(
      newConn(null, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null),
      1n
    ), 2n, k, k);
    const sp = cspace(c0, 2n);
    const sent = debugSent(0n, n, imax(step, 1n), SnTip());
    const c1 = qconnWithCc(
      cset(c0, 2n, qspaceWithNextPn(qspaceWithSent(sp, sent), n)),
      qcongWithBif(qconnCc(c0), sentBytes(snAll(sent, null), 0n))
    );
    const c = debugPtos(framesLoop(c1, 2n, fs, now), ptos);
    const sp2 = cspace(c, 2n);
    const left = snAll(qspaceSent(sp2), null);
    return [
      qconnErrCode(c),
      al_len(left),
      qcongBif(qconnCc(c)),
      qspaceLargestAcked(sp2),
      qcongCwnd(qconnCc(c)),
      qcntLost(qconnCnt(c)),
      al_len(qspacePending(sp2)),
      pnSum(left, 0n),
      lossDeadline(c, 2n),
      ptoDeadline(c, 2n),
      pendingDigest(qspacePending(sp2), 0n, 0n)
    ];
  }

  /** ACK frame for the received ranges of a space. */
  // local
  function makeAck(sp: QSpace): QFrame {
    return FAck(0n, takeRanges(qspaceRxRanges(sp), 16n, null));
  }

  /** Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest). */
  // local
  function takePending(fs: readonly QFrame[], room: bigint, acc: readonly QFrame[]): [readonly QFrame[], readonly QFrame[]] {
    if ((fs === null)) {
      return cons(acc, null);
    } else {
      const n = al_len(quicEncodeFrame(head(fs)));
      if ((n > room)) {
        return cons(acc, fs);
      } else {
        return takePending(tail(fs), al_wrap((room - n)), cons(head(fs), acc));
      }
    }
  }

  /**
   * Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
   * credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
   */
  // local
  function fillStreams(c: QConn, room: bigint, acc: readonly QFrame[], tries: bigint): [QConn, readonly QFrame[]] {
    const q = qconnSendq(c);
    if (((q === null) || (room < 48n) || (tries > 64n))) {
      return cons(c, acc);
    } else {
      const sid = head(q);
      const rest = tail(q);
      if ((!qconnStreams(c).has(sid))) {
        return fillStreams(qconnWithSendq(c, rest), room, acc, tries);
      } else {
        const st = qconnStreams(c).get(sid);
        const fl = qconnFlow(c);
        const buf = qstreamTxBuf(st);
        const blen = al_len(buf);
        const off = qstreamTxOff(st);
        const hdr = al_wrap((3n + al_wrap((quicVlqLen(sid) + quicVlqLen(off)))));
        const credit = imin(al_wrap((qstreamTxMax(st) - off)), al_wrap((qflowPeerMaxData(fl) - qflowTxData(fl))));
        const n = imax(0n, imin(imin(blen, credit), imin(1000n, al_wrap((room - hdr)))));
        const finNow = (
          al_truthy(qstreamTxFin(st))
            ? (al_bool((!al_truthy(qstreamTxFinSent(st)))) && al_bool((n === blen)))
            : null
        );
        if ((al_truthy(qstreamTxReset(st)) || ((n === 0n) && (!al_truthy(finNow))))) {
          return fillStreams(qconnWithSendq(c, rest), room, acc, al_wrap((tries + 1n)));
        } else {
          const st2 = qstreamWithTxFinSent(
            qstreamWithTxOff(qstreamWithTxBuf(st, al_sub(buf, n, blen)), al_wrap((off + n))),
            al_or(qstreamTxFinSent(st), () => finNow)
          );
          const more = streamSendable(st2);
          const c1 = qconnWithFlow(
            qconnWithSendq(putStream(c, st2), (al_truthy(more) ? append(rest, [sid]) : rest)),
            qflowWithTxData(fl, al_wrap((qflowTxData(fl) + n)))
          );
          const c2 = (al_truthy(finNow) ? maybeGc(c1, sid) : c1);
          return fillStreams(c2, al_wrap((room - al_wrap((hdr + n)))), cons(FStream(sid, off, al_sub(buf, 0n, n), finNow), acc), tries);
        }
      }
    }
  }

  /**
   * Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
   * with ack-eliciting content limited by the congestion window unless PTO probes are owed.
   */
  // local
  function nextPacket(c: QConn, i: bigint): [QConn, readonly QFrame[]] {
    const sp = cspace(c, i);
    const cc = qconnCc(c);
    const ack = (al_truthy(qspaceAckPending(sp)) ? [makeAck(sp)] : null);
    const room = al_wrap((((i === 2n) ? 1140n : 1080n) - ((ack === null) ? 0n : al_len(quicEncodeFrame(head(ack))))));
    const can = (al_bool((qcongProbes(cc) > 0n)) || al_bool((al_wrap((qcongBif(cc) + 1200n)) <= qcongCwnd(cc))));
    const sp1 = qspaceWithAckPending(sp, null);
    if ((!al_truthy(can))) {
      return cons(cset(c, i, sp1), ack);
    } else {
      const tp = takePending(qspacePending(sp1), room, null);
      const taken = head(tp);
      const used = al_len(quicEncodeFrames(taken));
      const c0 = cset(c, i, qspaceWithPending(sp1, tail(tp)));
      const c1 = qconnWithPathResps(c0, imax(0n, al_wrap((qconnPathResps(c0) - countPathResps(taken, 0n)))));
      if (((i === 2n) && (qconnState(c) === 1n))) {
        const fr = fillStreams(c1, al_wrap((room - used)), null, 0n);
        return cons(head(fr), append(ack, reverse(taken), reverse(tail(fr))));
      } else {
        return cons(c1, append(ack, reverse(taken)));
      }
    }
  }

  /** Protect frames as the next packet of space i and transmit it (unless simulated loss drops it). */
  // local
  /** @caps !io */
  function sendPacket(c: QConn, i: bigint, fs: readonly QFrame[], now: bigint): QConn {
    const sp = cspace(c, i);
    const pn = qspaceNextPn(sp);
    const la = qspaceLargestAcked(sp);
    const elic = framesEliciting(fs);
    const raw = quicEncodeFrames(fs);
    const payload = ((i === 0n) ? padMin(raw, 1162n) : raw);
    const pkt = (
      (i === 2n)
        ? quicProtectShort(qconnDcid(c), pn, la, payload, qspaceTx(sp))
        : quicProtectLong(((i === 0n) ? 0n : 2n), qconnDcid(c), qconnScid(c), "", pn, la, payload, qspaceTx(sp))
    );
    const cnt = qconnCnt(c);
    const app = ((i === 2n) ? elic : null);
    const every = quicconfigDropEvery(qconnCfg(c));
    const drop = (
      al_truthy(app)
        ? (al_bool((every > 0n)) && al_bool((al_mod(qcntAppElic(cnt), every) === al_wrap((every - 1n)))))
        : null
    );
    const _s = (
      al_truthy(drop)
        ? null
        : acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), pkt, 0n)
    );
    const cc = qconnCc(c);
    const sp2 = qspaceWithNextPn(
      (
        al_truthy(elic)
          ? qspaceWithSent(sp, snPut(qspaceSent(sp), makeQsent(pn, now, al_len(pkt), fs)))
          : sp
      ),
      al_wrap((pn + 1n))
    );
    const cc2 = (
      al_truthy(elic)
        ? qcongWithProbes(
          qcongWithBif(cc, al_wrap((qcongBif(cc) + al_len(pkt)))),
          imax(0n, al_wrap((qcongProbes(cc) - 1n)))
        )
        : cc
    );
    const cnt2 = qcntWithDropped(
      qcntWithAppElic(
        qcntWithSent(cnt, al_wrap((qcntSent(cnt) + 1n))),
        al_wrap((qcntAppElic(cnt) + (al_truthy(app) ? 1n : 0n)))
      ),
      al_wrap((qcntDropped(cnt) + (al_truthy(drop) ? 1n : 0n)))
    );
    return addTx(qconnWithCnt(qconnWithCc(cset(c, i, sp2), cc2), cnt2), al_len(pkt));
  }

  /**
   * Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
   * the anti-amplification check conservative.
   */
  // local
  function maxPkt(): bigint {
    return 1300n;
  }

  /**
   * Send packets in space i until nothing remains, the congestion window is full or the
   * anti-amplification budget could be exceeded by one more packet.
   */
  // local
  /** @caps !io */
  function flushSpace(c: QConn, i: bigint, now: bigint, n: bigint): QConn {
    if (((n >= 256n) ||
      (!(al_truthy(keysOk(qspaceTx(cspace(c, i)))))) ||
      (!(al_truthy(ampOk(c, maxPkt())))))) {
      return c;
    } else {
      const r = nextPacket(c, i);
      const fs = tail(r);
      if ((fs === null)) {
        return head(r);
      } else {
        return flushSpace(sendPacket(head(r), i, fs, now), i, now, al_wrap((n + 1n)));
      }
    }
  }

  /** Discard the spaces flagged by the handshake once their final ACKs went out. */
  // local
  function applyDiscards(c: QConn): QConn {
    const d = qconnDiscard(c);
    const c1 = (((d & 1n) === 1n) ? discardSpace(c, 0n) : c);
    const c2 = (((d & 2n) === 2n) ? discardSpace(c1, 1n) : c1);
    return qconnWithDiscard(c2, 0n);
  }

  /** Transmit everything that is ready in all spaces; closing connections only repeat their close. */
  // local
  /** @caps !io */
  function flush(c: QConn, now: bigint): QConn {
    if ((qconnState(c) === 3n)) {
      return c;
    } else if ((qconnState(c) === 2n)) {
      if ((!al_truthy(qconnCloseDue(c)))) {
        return c;
      } else if ((!(al_truthy(ampOk(c, al_len(qconnCloseDgram(c))))))) {
        return qconnWithCloseDue(c, null);
      } else {
        acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), qconnCloseDgram(c), 0n);
        return addTx(qconnWithCloseResends(qconnWithCloseDue(c, null), al_wrap((qconnCloseResends(c) + 1n))), al_len(qconnCloseDgram(c)));
      }
    } else {
      return applyDiscards(flushSpace(flushSpace(flushSpace(c, 0n, now, 0n), 1n, now, 0n), 2n, now, 0n));
    }
  }

  /** Highest space with send keys, preferring 1-RTT for application closes. */
  // local
  function closeSpace(c: QConn): bigint {
    if (al_truthy(keysOk(qspaceTx(qconnSp2(c))))) {
      if ((qconnState(c) === 1n)) {
        return 2n;
      } else if (al_truthy(keysOk(qspaceTx(qconnSp1(c))))) {
        return 1n;
      } else {
        return 2n;
      }
    } else if (al_truthy(keysOk(qspaceTx(qconnSp1(c))))) {
      return 1n;
    } else if (al_truthy(keysOk(qspaceTx(qconnSp0(c))))) {
      return 0n;
    } else {
      return -1n;
    }
  }

  /**
   * Send CONNECTION_CLOSE immediately and enter the closing state; application errors are sent as
   * APPLICATION_ERROR (0x0c) outside 1-RTT (RFC 9000 Section 10.2.3).
   */
  // local
  /** @caps !io */
  function localClose(c: QConn, app: boolean, code: bigint, reason: string, now: bigint): QConn {
    const i = closeSpace(c);
    const f = (
      (al_truthy(app) && (i === 2n))
        ? FConnClose(true, code, 0n, reason)
        : FConnClose(null, (al_truthy(app) ? 12n : code), 0n, reason)
    );
    const sp = ((i < 0n) ? cspace(c, 0n) : cspace(c, i));
    const pn = qspaceNextPn(sp);
    const la = qspaceLargestAcked(sp);
    const payload = ((i === 0n) ? padMin(quicEncodeFrame(f), 1162n) : quicEncodeFrame(f));
    const pkt = ((i < 0n) ? "" : ((i === 2n) ? quicProtectShort(qconnDcid(c), pn, la, payload, qspaceTx(sp)) : quicProtectLong(((i === 0n) ? 0n : 2n), qconnDcid(c), qconnScid(c), "", pn, la, payload, qspaceTx(sp))));
    const sendable = ((al_len(pkt) > 0n) ? ampOk(c, al_len(pkt)) : null);
    const _s = (
      al_truthy(sendable)
        ? acr_net.acrUdpSendToOpt(qconnFd(c), qconnIp(c), qconnPort(c), pkt, 0n)
        : null
    );
    return addTx(qconnWithLocalCode(qconnWithCloseDgram(qconnWithState(c, 2n), pkt), code), (al_truthy(sendable) ? al_len(pkt) : 0n));
  }

  /** Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error. */
  export interface RdRes {
    readonly c: QConn;
    readonly status: bigint;
    readonly data: string;
    readonly fin: boolean;
  }

  /** Receive limit consumed + w, capped at the varint ceiling 2^60-1 instead of wrapping past it. */
  // local
  function windowEnd(consumed: bigint, w: bigint): bigint {
    if ((w > al_wrap((vlqCeiling() - consumed)))) {
      return vlqCeiling();
    } else {
      return al_wrap((consumed + w));
    }
  }

  /**
   * Raise the stream and connection receive windows after the application consumed n bytes; a window already at the
   * varint ceiling stays there without queueing another MAX_STREAM_DATA or MAX_DATA frame.
   */
  // local
  function consumeCredit(c: QConn, st: QStream, n: bigint): QConn {
    const w = quicconfigMaxStreamData(qconnCfg(c));
    const cw = quicconfigMaxData(qconnCfg(c));
    const read = al_wrap((qstreamRxRead(st) + n));
    const smax = windowEnd(read, w);
    const bump = (
      al_bool((qstreamRxFin(st) < 0n)) &&
      (
        al_bool((al_wrap((qstreamRxMax(st) - read)) < imax(1n, al_wrap(al_div(w, 2n))))) &&
        al_bool((smax > qstreamRxMax(st)))
      )
    );
    const st2 = qstreamWithRxMax(qstreamWithRxRead(st, read), (al_truthy(bump) ? smax : qstreamRxMax(st)));
    const c1 = (
      al_truthy(bump)
        ? queueFrame(putStream(c, st2), 2n, FMaxStreamData(qstreamId(st), smax))
        : putStream(c, st2)
    );
    const fl = qconnFlow(c1);
    const tot = al_wrap((qflowRxRead(fl) + n));
    const cmax = windowEnd(tot, cw);
    const cbump = (
      al_bool((al_wrap((qflowRxMaxData(fl) - tot)) < imax(1n, al_wrap(al_div(cw, 2n))))) &&
      al_bool((cmax > qflowRxMaxData(fl)))
    );
    const fl2 = qflowWithRxMaxData(qflowWithRxRead(fl, tot), (al_truthy(cbump) ? cmax : qflowRxMaxData(fl)));
    if (al_truthy(cbump)) {
      return queueFrame(qconnWithFlow(c1, fl2), 2n, FMaxData(cmax));
    } else {
      return qconnWithFlow(c1, fl2);
    }
  }

  /** Deliver everything readable on stream sid. */
  // local
  function readReady(c: QConn, sid: bigint): RdRes {
    if ((!qconnStreams(c).has(sid))) {
      return makeRdres(c, 2n, "", null);
    } else {
      const st = qconnStreams(c).get(sid);
      const fin = (al_bool((qstreamRxFin(st) >= 0n)) && al_bool((qstreamRxOff(st) === qstreamRxFin(st))));
      if ((qstreamRxReset(st) >= 0n)) {
        return makeRdres(c, 2n, "", null);
      } else if ((qstreamRxReadyLen(st) > 0n)) {
        const n = qstreamRxReadyLen(st);
        const data = bytesConcat(reverse(qstreamRxReady(st)));
        const st2 = qstreamWithFinDelivered(qstreamWithRxReadyLen(qstreamWithRxReady(st, null), 0n), fin);
        const c1 = consumeCredit(c, st2, n);
        return makeRdres((al_truthy(fin) ? maybeGc(c1, sid) : c1), 1n, data, fin);
      } else if (al_truthy(fin)) {
        return makeRdres(maybeGc(putStream(c, qstreamWithFinDelivered(st, true)), sid), 1n, "", true);
      } else if ((qconnState(c) >= 2n)) {
        return makeRdres(c, 2n, "", null);
      } else if ((al_truthy(localSid(c, sid)) && al_truthy(uniSid(sid)))) {
        return makeRdres(c, 2n, "", null);
      } else {
        return makeRdres(c, 0n, "", null);
      }
    }
  }

  /** Answer or keep pending stream reads. */
  // local
  /** @caps !actors */
  function serviceReads(c: QConn, ps: readonly QPend[], keep: readonly QPend[], now: bigint): QConn {
    if ((ps === null)) {
      return qconnWithReads(c, reverse(keep));
    } else {
      const p = head(ps);
      const r = readReady(c, qpendSid(p));
      const st = rdresStatus(r);
      if ((st === 1n)) {
        send(qpendReply(p), QRData(qpendTag(p), rdresData(r), rdresFin(r), true));
        return serviceReads(rdresC(r), tail(ps), keep, now);
      } else if ((st === 2n)) {
        send(qpendReply(p), QRData(qpendTag(p), "", null, null));
        return serviceReads(rdresC(r), tail(ps), keep, now);
      } else if ((qpendDeadline(p) <= now)) {
        send(qpendReply(p), QRData(qpendTag(p), "", null, true));
        return serviceReads(rdresC(r), tail(ps), keep, now);
      } else {
        return serviceReads(rdresC(r), tail(ps), cons(p, keep), now);
      }
    }
  }

  /** Hand newly opened peer streams to waiting accept-stream calls. */
  // local
  /** @caps !actors */
  function serviceAccepts(c: QConn, ps: readonly QPend[], keep: readonly QPend[], now: bigint): QConn {
    if ((ps === null)) {
      return qconnWithAccepts(c, reverse(keep));
    } else {
      const p = head(ps);
      const ns = qconnNewStreams(c);
      if ((!(ns === null))) {
        send(qpendReply(p), QRInt(qpendTag(p), head(ns)));
        return serviceAccepts(qconnWithNewStreams(c, tail(ns)), tail(ps), keep, now);
      } else if (((qconnState(c) >= 2n) || (qpendDeadline(p) <= now))) {
        send(qpendReply(p), QRInt(qpendTag(p), -1n));
        return serviceAccepts(c, tail(ps), keep, now);
      } else {
        return serviceAccepts(c, tail(ps), cons(p, keep), now);
      }
    }
  }

  /** Answer handshake completion waiters. */
  // local
  /** @caps !actors */
  function serviceReadys(c: QConn, ps: readonly QPend[], keep: readonly QPend[], now: bigint): QConn {
    if ((ps === null)) {
      return qconnWithReadys(c, reverse(keep));
    } else {
      const p = head(ps);
      if ((qconnState(c) === 1n)) {
        send(qpendReply(p), QRBool(qpendTag(p), true));
        return serviceReadys(c, tail(ps), keep, now);
      } else if (((qconnState(c) >= 2n) || (qpendDeadline(p) <= now))) {
        send(qpendReply(p), QRBool(qpendTag(p), null));
        return serviceReadys(c, tail(ps), keep, now);
      } else {
        return serviceReadys(c, tail(ps), cons(p, keep), now);
      }
    }
  }

  /** Answer every kind of pending call. */
  // local
  /** @caps !actors */
  function service(c: QConn, now: bigint): QConn {
    const c1 = serviceReads(c, qconnReads(c), null, now);
    const c2 = serviceAccepts(c1, qconnAccepts(c1), null, now);
    return serviceReadys(c2, qconnReadys(c2), null, now);
  }

  /** True when every byte queued on every stream was sent and acknowledged. */
  // local
  function allAcked(c: QConn): boolean {
    return (
      al_bool((qconnSendq(c) === null)) &&
      (
        al_bool((qspacePending(qconnSp2(c)) === null)) &&
        al_bool((snCount(qspaceSent(qconnSp2(c))) === 0n))
      )
    );
  }

  /** Number of open streams. */
  // local
  function streamCount(c: QConn): bigint {
    return al_len(mapKeys(qconnStreams(c)));
  }

  /** Snapshot connection statistics. */
  // local
  function statsOf(c: QConn): QuicStats {
    const cc = qconnCc(c);
    const cnt = qconnCnt(c);
    return makeQuicstats(
      qconnState(c),
      qcongCwnd(cc),
      imin(qcongSsthresh(cc), 1000000000n),
      qcongBif(cc),
      qcntSent(cnt),
      qcntRecv(cnt),
      qcntLost(cnt),
      qcntRetx(cnt),
      qcntDropped(cnt),
      al_wrap(al_div(qcongSrtt(cc), 1000n)),
      qconnPeerCode(c),
      qconnLocalCode(c),
      streamCount(c)
    );
  }

  /** Open a local stream if the peer's stream limit allows; returns (conn . sid or -1). */
  // local
  function apiOpen(c: QConn, bidi: boolean): [QConn, bigint] {
    const fl = qconnFlow(c);
    const n = (al_truthy(bidi) ? qflowNextBidi(fl) : qflowNextUni(fl));
    const lim = (al_truthy(bidi) ? qflowPeerMaxBidi(fl) : qflowPeerMaxUni(fl));
    const sid = al_wrap((al_wrap((n * 4n)) + al_wrap(((al_truthy(qconnClient(c)) ? 0n : 1n) + (al_truthy(bidi) ? 0n : 2n)))));
    if (((!(qconnState(c) === 1n)) || (n >= lim))) {
      return cons(c, -1n);
    } else {
      const st = newStream(sid, (al_truthy(bidi) ? qflowPeerSdBr(fl) : qflowPeerSdUni(fl)), (al_truthy(bidi) ? quicconfigMaxStreamData(qconnCfg(c)) : 0n));
      return cons(
        qconnWithFlow(
          putStream(c, st),
          (
            al_truthy(bidi)
              ? qflowWithNextBidi(fl, al_wrap((n + 1n)))
              : qflowWithNextUni(fl, al_wrap((n + 1n)))
          )
        ),
        sid
      );
    }
  }

  /** Buffer application data (and FIN) on a stream we may send on. */
  // local
  function apiSend(c: QConn, sid: bigint, data: string, fin: boolean): [QConn, boolean] {
    if (((!qconnStreams(c).has(sid)) || (!(qconnState(c) === 1n)))) {
      return cons(c, null);
    } else {
      const st = qconnStreams(c).get(sid);
      if ((al_truthy(qstreamTxFin(st)) ||
        al_truthy(qstreamTxReset(st)) ||
        (al_truthy(uniSid(sid)) && (!(al_truthy(localSid(c, sid))))))) {
        return cons(c, null);
      } else {
        return cons(
          enqueueSend(putStream(c, qstreamWithTxFin(qstreamWithTxBuf(st, (qstreamTxBuf(st) + data)), fin)), sid),
          true
        );
      }
    }
  }

  /** Absolute deadline tmo milliseconds after now. */
  // local
  function deadlineAfter(now: bigint, tmo: bigint): bigint {
    return al_wrap((now + al_wrap((imax(0n, tmo) * 1000000n))));
  }

  /** Earliest pending-call deadline. */
  // local
  function pendDeadline(ps: readonly QPend[], best: bigint): bigint {
    if ((ps === null)) {
      return best;
    } else {
      return pendDeadline(tail(ps), dlMin(best, qpendDeadline(head(ps))));
    }
  }

  /** Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger. */
  // local
  function nextDeadline(c: QConn): bigint {
    const calls = pendDeadline(qconnReads(c), pendDeadline(qconnAccepts(c), pendDeadline(qconnReadys(c), -1n)));
    const cr = qconnCloseReq(c);
    const crd = ((cr === null) ? -1n : qpendDeadline(cr));
    if ((qconnState(c) >= 2n)) {
      return dlMin(calls, qconnLinger(c));
    } else {
      return dlMin(dlMin(calls, crd), dlMin((
        (al_truthy(qconnClient(c)) || (!(qconnState(c) === 0n)))
          ? -1n
          : al_wrap((qconnBorn(c) + hsTimeoutNs(c)))
      ), dlMin(al_wrap((qconnLastRx(c) + al_wrap((quicconfigIdleMs(qconnCfg(c)) * 1000000n)))), dlMin(ptoAny(c), dlMin(lossDeadline(c, 0n), dlMin(lossDeadline(c, 1n), lossDeadline(c, 2n)))))));
    }
  }

  /** Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout. */
  // local
  function onTimer(c: QConn, now: bigint): QConn {
    if ((qconnState(c) >= 2n)) {
      return c;
    } else {
      const c1 = detectLoss(detectLoss(detectLoss(c, 0n, now), 1n, now), 2n, now);
      const pto = ptoAny(c1);
      const c2 = (((pto >= 0n) && (pto <= now)) ? onPto(c1) : c1);
      if (((al_wrap((now - qconnLastRx(c2))) >= al_wrap((quicconfigIdleMs(qconnCfg(c2)) * 1000000n))) ||
        ((!al_truthy(qconnClient(c2))) &&
          (qconnState(c2) === 0n) &&
          (al_wrap((now - qconnBorn(c2))) >= hsTimeoutNs(c2))))) {
        return qconnWithState(c2, 3n);
      } else {
        return c2;
      }
    }
  }

  /** Fail pending reads that can no longer complete and close requests once the connection closed. */
  // local
  /** @caps !actors */
  function finishCloseReq(c: QConn): QConn {
    const cr = qconnCloseReq(c);
    if ((cr === null)) {
      return c;
    } else {
      send(qpendReply(cr), QRBool(qpendTag(cr), true));
      return qconnWithCloseReq(c, null);
    }
  }

  /**
   * Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
   * (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
   */
  // local
  /** @caps (!io !actors) */
  function checkClose(c: QConn, now: bigint): QConn {
    const cr = qconnCloseReq(c);
    const c1 = (((qconnErrCode(c) >= 0n) && (qconnState(c) < 2n)) ? localClose(c, null, qconnErrCode(c), qconnErrReason(c), now) : (((!(cr === null)) &&
      (qconnState(c) < 2n) &&
      ((qconnState(c) === 0n) || al_truthy(allAcked(c)) || (qpendDeadline(cr) <= now))) ? localClose(c, true, qconnCloseCode(c), qconnCloseReason(c), now) : c));
    const done = al_bool((qconnState(c1) >= 2n));
    const c2 = (al_truthy(done) ? finishCloseReq(c1) : c1);
    const ep = qconnEndpoint(c2);
    if ((al_truthy(done) && (qconnLinger(c2) === 0n))) {
      if ((ep === null)) {
        null;
      } else {
        send(ep, QConnDown(((qconnState(c2) === 2n) ? [qconnOdcid(c2)] : [qconnScid(c2), qconnOdcid(c2)])));
      }
      return qconnWithLinger(c2, al_wrap((now + (al_truthy(qconnClient(c2)) ? 3000000000n : 1000000000n))));
    } else {
      return c2;
    }
  }

  /** Tell the endpoint a server connection is ready to be accepted (once). */
  // local
  /** @caps !actors */
  function announce(c: QConn): QConn {
    const ep = qconnEndpoint(c);
    if ((al_truthy(qconnAnnounced(c)) || (!(qconnState(c) === 1n)) || (ep === null))) {
      return c;
    } else {
      send(ep, QConnUp(self()));
      return qconnWithAnnounced(c, true);
    }
  }

  /** Absorb further queued datagrams before flushing so one flush acknowledges a burst. */
  // local
  /** @caps (!io !actors) */
  function drainDgrams(c: QConn, n: bigint): QConn {
    if ((n >= 32n)) {
      return c;
    } else {
      const __xar_msg = recvTimeout(0n); // recv-match
      if (__xar_msg === null) {
        return c;
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QDgram")) {
          const d = __xar_m.data;
          const ip = __xar_m.ip;
          const port = __xar_m.port;
          return drainDgrams(onDgram(c, d, ip, port, sysTimeNs()), al_wrap((n + 1n)));
        }
        return null;
      }
    }
  }

  /**
   * Answer every pending call before the connection actor exits (client sockets are closed by
   * client-actor once its reader has stopped).
   */
  // local
  /** @caps (!io !actors) */
  function connExit(c: QConn): string {
    service(c, al_wrap((sysTimeNs() + 1000000000000000n)));
    return sym("closed");
  }

  /** After any event: close handling, transmission, call servicing, then wait for the next event. */
  // local
  /** @caps (!io !actors) */
  function connStep(c: QConn): string {
    const now = sysTimeNs();
    const c1 = checkClose(c, now);
    const c2 = announce(flush(c1, now));
    const c3 = service(c2, now);
    if (((qconnState(c3) >= 2n) && (qconnLinger(c3) > 0n) && (now >= qconnLinger(c3)))) {
      return connExit(c3);
    } else {
      return connLoop(c3);
    }
  }

  /**
   * Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
   * reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
   */
  // local
  /** @caps (!io !actors) */
  function connLoop(c: QConn): string {
    const now = sysTimeNs();
    const dl = nextDeadline(c);
    const ms = (
      (dl < 0n)
        ? 60000n
        : imax(0n, imin(60000n, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999n)), 1000000n))))
    );
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return connStep(onTimer(c, sysTimeNs()));
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QDgram")) {
        const d = __xar_m.data;
        const ip = __xar_m.ip;
        const port = __xar_m.port;
        return connStep(drainDgrams(onDgram(c, d, ip, port, sysTimeNs()), 0n));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QOpen")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const bidi = __xar_m.bidi;
        const r = apiOpen(c, bidi);
        send(reply, QRInt(tag, tail(r)));
        return connStep(head(r));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QSend")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const sid = __xar_m.sid;
        const data = __xar_m.data;
        const fin = __xar_m.fin;
        const r = apiSend(c, sid, data, fin);
        send(reply, QRBool(tag, tail(r)));
        return connStep(head(r));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QRecv")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const sid = __xar_m.sid;
        const tmo = __xar_m.tmo;
        return connStep(qconnWithReads(
          c,
          append(qconnReads(c), [makeQpend(reply, tag, sid, deadlineAfter(sysTimeNs(), tmo))])
        ));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QReset")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const sid = __xar_m.sid;
        const code = __xar_m.code;
        const ok = (
          al_bool((qconnState(c) === 1n)) &&
          (
            al_bool(qconnStreams(c).has(sid)) &&
            al_bool((!(al_truthy(uniSid(sid)) && (!(al_truthy(localSid(c, sid)))))))
          )
        );
        send(reply, QRBool(tag, ok));
        return connStep((al_truthy(ok) ? resetLocal(c, sid, code) : c));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QAcceptStream")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const tmo = __xar_m.tmo;
        return connStep(qconnWithAccepts(
          c,
          append(qconnAccepts(c), [makeQpend(reply, tag, -1n, deadlineAfter(sysTimeNs(), tmo))])
        ));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QWaitReady")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const tmo = __xar_m.tmo;
        return connStep(qconnWithReadys(
          c,
          append(qconnReadys(c), [makeQpend(reply, tag, -1n, deadlineAfter(sysTimeNs(), tmo))])
        ));
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QClose")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const code = __xar_m.code;
        const reason = __xar_m.reason;
        if (((qconnState(c) >= 2n) || (!(qconnCloseReq(c) === null)))) {
          send(reply, QRBool(tag, true));
          return connStep(c);
        } else {
          return connStep(qconnWithCloseReason(
            qconnWithCloseCode(
              qconnWithCloseReq(c, makeQpend(reply, tag, -1n, deadlineAfter(sysTimeNs(), 2000n))),
              code
            ),
            reason
          ));
        }
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QInfo")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        send(reply, QRInfo(tag, statsOf(c)));
        return connLoop(c);
      }
      return connLoop(c);
    }
  }

  /** Forward datagrams from the UDP socket to target until the owner exits or kills the reader. */
  // local
  /** @caps (!io !actors) */
  function readerLoop(fd: bigint, target: Pid<QMsg>): string {
    const r = acr_net.acrUdpRecvFromOpt(fd, 4096n, 100n);
    if ((r === null)) {
      null;
    } else {
      send(target, QDgram(head(r), head(tail(r)), head(tail(tail(r)))));
    }
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return readerLoop(fd, target);
    } else {
      const __xar_m = __xar_msg[1];
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        return sym("owner-down");
      }
      return null;
    }
  }

  /** Reader actor entry: monitor the owner so the reader never outlives it. */
  // local
  /** @caps (!io !actors) */
  function readerStart(fd: bigint, target: Pid<QMsg>): string {
    monitor(target);
    return readerLoop(fd, target);
  }

  /**
   * Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
   * times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
   */
  // local
  /** @caps (!io !actors) */
  function stopReader(rd: Pid<QMsg>, tries: bigint): boolean {
    if ((tries <= 0n)) {
      return null;
    } else {
      sup.exitActor(rd, sym("kill"));
      const __xar_msg = recvTimeout(2000n); // recv-match
      if (__xar_msg === null) {
        return stopReader(rd, al_wrap((tries - 1n)));
      } else {
        const __xar_m = __xar_msg[1];
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          if (al_equal(p, rd)) {
            return true;
          }
        }
        return null;
      }
    }
  }

  /**
   * Close fd only after the reader's exit is confirmed; an unconfirmed reader leaks the socket
   * rather than risk it reading a reused descriptor.
   */
  // local
  /** @caps (!io !actors) */
  function closeAfterReader(rd: Pid<QMsg>, fd: bigint): boolean {
    if (al_truthy(stopReader(rd, 10n))) {
      acr_net.acrUdpClose(fd);
      return true;
    } else {
      return null;
    }
  }

  /**
   * Client connection actor: own the UDP socket and reader, run the connection, then stop the reader
   * before closing the socket.
   */
  // local
  /** @caps (!io !actors) */
  function clientActor(fd: bigint, ip: string, port: bigint, cfg: QuicConfig, seed: string): string {
    const me = self();
    const rd = spawn(
      (() => {
        return readerStart(fd, me);
      }),
      null
    );
    const _m = monitor(rd);
    const dcid = al_sub((seedBytes(seed, "dcid")), 0n, 8n);
    const scid = al_sub((seedBytes(seed, "scid")), 0n, 8n);
    const c = newConn(true, fd, ip, port, dcid, scid, dcid, cfg, seed, sysTimeNs(), null);
    const r = connStep(clientStart(c));
    closeAfterReader(rd, fd);
    return r;
  }

  /** Server connection actor: created by the endpoint for a new client Initial. */
  // local
  /** @caps (!io !actors) */
  function serverActor(fd: bigint, ip: string, port: bigint, peerScid: string, odcid: string, scid: string, cfg: QuicConfig, seed: string, ep: Pid<QMsg>): string {
    return connLoop(newConn(null, fd, ip, port, peerScid, scid, odcid, cfg, seed, sysTimeNs(), ep));
  }

  /**
   * Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
   * accept queue and waiters.
   */
  export interface QEp {
    readonly fd: bigint;
    readonly port: bigint;
    readonly cfg: QuicConfig;
    readonly conns: ReadonlyMap<string, Pid<QMsg>>;
    readonly live: ReadonlyMap<Pid<QMsg>, bigint>;
    readonly ready: readonly Pid<QMsg>[];
    readonly waiters: readonly QPend[];
    readonly stopping: QPend | null;
    readonly kills: bigint;
  }

  /** Most concurrently live server connections per listener. */
  // local
  function maxServerConns(): bigint {
    return 512n;
  }

  /** True when any frame is a CRYPTO frame. */
  // local
  function hasCrypto(fs: readonly QFrame[]): boolean {
    if ((fs === null)) {
      return null;
    } else {
      const __xar_m = head(fs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "FCrypto")) {
        return true;
      }
      return hasCrypto(tail(fs));
    }
  }

  /**
   * True when a new connection's first packet authenticates under the Initial keys of its DCID and
   * carries CRYPTO data; checked before any actor or routing entry exists for the connection.
   */
  // local
  function initialOk(d: string, h: QHdr): boolean {
    const k = quicDeriveKeys(head(quicInitialSecrets(qhdrDcid(h))));
    const up = quicUnprotect(d, h, k, -1n);
    const fs = ((up === null) ? null : quicDecodeFrames(qpacketPayload(up)));
    return ((!(fs === null)) ? hasCrypto(fs) : null);
  }

  /** Destination connection ID of a datagram's first packet, or "". */
  // local
  function dgramDcid(d: string): string {
    if ((al_len(d) < 9n)) {
      return "";
    } else if (((al_at(d, 0n) & 128n) === 0n)) {
      return al_sub(d, 1n, 9n);
    } else if ((al_wrap((6n + al_at(d, 5n))) > al_len(d))) {
      return "";
    } else {
      return al_sub(d, 6n, al_wrap((6n + al_at(d, 5n))));
    }
  }

  /**
   * Route a datagram to its connection, or create a server connection for a new Initial only after
   * the packet authenticated (junk never allocates an actor or a routing entry).
   */
  // local
  /** @caps (!io !actors !fs-ro) */
  function epRoute(ep: QEp, d: string, ip: string, port: bigint): QEp {
    const dcid = dgramDcid(d);
    const conns = qepConns(ep);
    if (conns.has(dcid)) {
      send(conns.get(dcid), QDgram(d, ip, port));
      return ep;
    } else if (((!(qepStopping(ep) === null)) ||
      (al_len(d) < 1200n) ||
      (al_len(qepLive(ep)) >= maxServerConns()))) {
      return ep;
    } else {
      const h = quicParseHeader(d, 8n);
      if (((h === null) ||
        (!al_truthy(qhdrLong(h))) ||
        (!(qhdrPtype(h) === 0n)) ||
        (al_len(qhdrDcid(h)) < 8n) ||
        (!(al_truthy(initialOk(d, h)))))) {
        return ep;
      } else {
        const seed = randomSeed();
        const scid = al_sub((seedBytes(seed, "scid")), 0n, 8n);
        const me = self();
        const fd = qepFd(ep);
        const cfg = qepCfg(ep);
        const pscid = qhdrScid(h);
        const pid = spawn(
          (() => {
            return serverActor(fd, ip, port, pscid, dcid, scid, cfg, seed, me);
          }),
          null
        );
        monitor(pid);
        send(pid, QDgram(d, ip, port));
        return qepWithLive(
          qepWithConns(ep, mapPut(mapPut(conns, dcid, pid), scid, pid)),
          mapPut(qepLive(ep), pid, 1n)
        );
      }
    }
  }

  /** Routing keys of the table that point at pid. */
  // local
  function keysOf(conns: ReadonlyMap<string, Pid<QMsg>>, ks: readonly string[], p: Pid<QMsg>, acc: readonly string[]): readonly string[] {
    if ((ks === null)) {
      return acc;
    } else if (al_equal(conns.get(head(ks)), p)) {
      return keysOf(conns, tail(ks), p, cons(head(ks), acc));
    } else {
      return keysOf(conns, tail(ks), p, acc);
    }
  }

  /** Remove a dead server connection pid from the pending accept queue. */
  // local
  function dropPid(ps: readonly Pid<QMsg>[], p: Pid<QMsg>, acc: readonly Pid<QMsg>[]): readonly Pid<QMsg>[] {
    if ((ps === null)) {
      return reverse(acc);
    } else if (al_equal(head(ps), p)) {
      return dropPid(tail(ps), p, acc);
    } else {
      return dropPid(tail(ps), p, cons(head(ps), acc));
    }
  }

  /** A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys. */
  // local
  function epDown(ep: QEp, p: Pid<QMsg>): QEp {
    const conns = qepConns(ep);
    const live = qepLive(ep);
    return qepWithReady(
      qepWithLive(
        qepWithConns(ep, epForget(conns, keysOf(conns, mapKeys(conns), p, null))),
        (live.has(p) ? mapDel(live, p) : live)
      ),
      dropPid(qepReady(ep), p, null)
    );
  }

  /** Remove routing entries of a closed connection. */
  // local
  function epForget(conns: ReadonlyMap<string, Pid<QMsg>>, cids: readonly string[]): ReadonlyMap<string, Pid<QMsg>> {
    if ((cids === null)) {
      return conns;
    } else {
      return epForget((conns.has(head(cids)) ? mapDel(conns, head(cids)) : conns), tail(cids));
    }
  }

  /** Match ready connections with accept waiters and expire waiters. */
  // local
  /** @caps !actors */
  function epService(ep: QEp, ws: readonly QPend[], keep: readonly QPend[], now: bigint): QEp {
    if ((ws === null)) {
      return qepWithWaiters(ep, reverse(keep));
    } else {
      const w = head(ws);
      const rd = qepReady(ep);
      if ((!(rd === null))) {
        send(qpendReply(w), QRConn(qpendTag(w), head(rd)));
        return epService(qepWithReady(ep, tail(rd)), tail(ws), keep, now);
      } else if ((qpendDeadline(w) <= now)) {
        send(qpendReply(w), QRConn(qpendTag(w), null));
        return epService(ep, tail(ws), keep, now);
      } else {
        return epService(ep, tail(ws), cons(w, keep), now);
      }
    }
  }

  /** Force-kill every still-live server connection actor (their :DOWN notices drain qep-live). */
  // local
  /** @caps !actors */
  function epKillAll(ps: readonly Pid<QMsg>[]): boolean {
    if ((ps === null)) {
      return true;
    } else {
      sup.exitActor(head(ps), sym("kill"));
      return epKillAll(tail(ps));
    }
  }

  /** Close every connection still routed by the endpoint. */
  // local
  /** @caps !actors */
  function epCloseAll(ps: readonly Pid<QMsg>[], seen: readonly Pid<QMsg>[]): boolean {
    if ((ps === null)) {
      return true;
    } else if (al_truthy(member(head(ps), seen))) {
      return epCloseAll(tail(ps), seen);
    } else {
      send(head(ps), QClose(self(), 0n, 0n, "listener closed"));
      return epCloseAll(tail(ps), cons(head(ps), seen));
    }
  }

  /**
   * Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
   * lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
   * once every connection actor and the reader confirmed their exit with :DOWN.
   */
  // local
  /** @caps (!io !actors !fs-ro) */
  function epLoop(ep: QEp, rd: Pid<QMsg>): string {
    const now = sysTimeNs();
    const st = qepStopping(ep);
    const dl = dlMin(pendDeadline(qepWaiters(ep), -1n), ((st === null) ? -1n : qpendDeadline(st)));
    const ms = (
      (dl < 0n)
        ? 60000n
        : imax(0n, imin(60000n, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999n)), 1000000n))))
    );
    if (((!(st === null)) &&
      ((al_len(qepLive(ep)) === 0n) || ((qpendDeadline(st) <= now) && (qepKills(ep) >= 10n))))) {
      const clean = ((al_len(qepLive(ep)) === 0n) ? stopReader(rd, 10n) : null);
      if (al_truthy(clean)) {
        acr_net.acrUdpClose(qepFd(ep));
      }
      epService(qepWithReady(ep, null), qepWaiters(ep), null, al_wrap((now + 1000000000000000n)));
      send(qpendReply(st), QRBool(qpendTag(st), clean));
      return sym("stopped");
    } else if (((!(st === null)) && (qpendDeadline(st) <= now))) {
      epKillAll(mapKeys(qepLive(ep)));
      return epLoop(qepWithKills(
        qepWithStopping(ep, makeQpend(qpendReply(st), qpendTag(st), -1n, deadlineAfter(now, 2000n))),
        al_wrap((qepKills(ep) + 1n))
      ), rd);
    } else {
      const __xar_msg = recvTimeout(ms); // recv-match
      if (__xar_msg === null) {
        return epLoop(epService(ep, qepWaiters(ep), null, sysTimeNs()), rd);
      } else {
        const __xar_m = __xar_msg[1];
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QDgram")) {
          const d = __xar_m.data;
          const ip = __xar_m.ip;
          const port = __xar_m.port;
          return epLoop(epRoute(ep, d, ip, port), rd);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QConnUp")) {
          const p = __xar_m.conn;
          return epLoop(epService(qepWithReady(ep, append(qepReady(ep), [p])), qepWaiters(ep), null, sysTimeNs()), rd);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QConnDown")) {
          const cids = __xar_m.cids;
          return epLoop(qepWithConns(ep, epForget(qepConns(ep), cids)), rd);
        }
        if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
          const p = head(tail(__xar_m));
          return epLoop(epDown(ep, p), rd);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QInfo")) {
          const reply = __xar_m.reply;
          const tag = __xar_m.tag;
          send(reply, QRInt(tag, al_len(qepLive(ep))));
          return epLoop(ep, rd);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QAccept")) {
          const reply = __xar_m.reply;
          const tag = __xar_m.tag;
          const tmo = __xar_m.tmo;
          const t1 = sysTimeNs();
          return epLoop(epService(ep, append(qepWaiters(ep), [makeQpend(reply, tag, -1n, deadlineAfter(t1, tmo))]), null, t1), rd);
        }
        if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "QStop")) {
          const reply = __xar_m.reply;
          const tag = __xar_m.tag;
          if ((!(qepStopping(ep) === null))) {
            send(reply, QRBool(tag, null));
            return epLoop(ep, rd);
          } else {
            epCloseAll(mapKeys(qepLive(ep)), null);
            return epLoop(qepWithStopping(ep, makeQpend(reply, tag, -1n, deadlineAfter(sysTimeNs(), 3000n))), rd);
          }
        }
        return epLoop(ep, rd);
      }
    }
  }

  /** Endpoint actor entry: spawn the socket reader, then serve. */
  // local
  /** @caps (!io !actors !fs-ro) */
  function epStart(fd: bigint, port: bigint, cfg: QuicConfig): string {
    const me = self();
    const rd = spawn(
      (() => {
        return readerStart(fd, me);
      }),
      null
    );
    monitor(rd);
    return epLoop(makeQep(fd, port, cfg, new Map(), new Map(), null, null, null, 0n), rd);
  }

  /** Unique tag for correlating one call with its reply. */
  // local
  /** @caps !io */
  function callTag(): bigint {
    return sysTimeNs();
  }

  /** Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener. */
  /** @caps (!io !actors !fs-ro) */
  export function quicListen(host: string, port: bigint, cfg: QuicConfig): QuicListener | null {
    const b = acr_net.acrUdpBindOpt(host, port);
    if ((b === null)) {
      return null;
    } else {
      const fd = head(b);
      const p = tail(b);
      const pid = spawn(
        (() => {
          return epStart(fd, p, cfg);
        }),
        null
      );
      return makeQuiclistener(pid, p, fd);
    }
  }

  /** Bound UDP port of a listener. */
  export function quicListenerPort(l: QuicListener): bigint {
    return quiclistenerPort(l);
  }

  /** Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil). */
  /** @caps !actors */
  export function quicAcceptAsync(l: QuicListener, tag: bigint, tmo: bigint): boolean {
    return send(quiclistenerPid(l), QAccept(self(), tag, tmo));
  }

  /** Wait for a reply whose first field matches the request tag, or use the timeout result. */
  // macro
  export function quicAwait(tag: unknown, wait: unknown, reply: unknown, result: unknown, timedOut: unknown): unknown {
    return [sym("recv-match"), [reply, sym(":when"), [sym("fx="), head(tail(reply)), tag], result], [[sym(":after"), wait], timedOut]];
  }

  /** Wait up to tmo ms for the next established server connection. */
  /** @caps (!io !actors) */
  export function quicAccept(l: QuicListener, tmo: bigint): QuicConn | null {
    const tag = callTag();
    quicAcceptAsync(l, tag, tmo);
    return quicAwait(tag, al_wrap((tmo + 5000n)), QRConn(tg, p), (al_truthy(pidp(p)) ? makeQuicconn(p, null) : null), null);
  }

  /**
   * Number of live server connection actors of a listener (handshaking, established or lingering),
   * or -1 when the listener does not answer.
   */
  /** @caps (!io !actors) */
  export function quicListenerConns(l: QuicListener): bigint {
    const tag = callTag();
    send(quiclistenerPid(l), QInfo(self(), tag));
    return quicAwait(tag, 5000n, QRInt(tg, v), v, -1n);
  }

  /**
   * Close every connection of the listener, stop it and release its socket; true only when every
   * connection actor and the reader confirmed their exit before the socket was closed.
   */
  /** @caps (!io !actors) */
  export function quicListenerClose(l: QuicListener): boolean {
    const tag = callTag();
    send(quiclistenerPid(l), QStop(self(), tag));
    return quicAwait(tag, 60000n, QRBool(tg, ok), ok, null);
  }

  /** Connect to host:port (IP literal or "localhost") and complete the authenticated handshake. */
  /** @caps (!io !actors !fs-ro) */
  export function quicConnect(host: string, port: bigint, cfg: QuicConfig, tmo: bigint): QuicConn | null {
    const ip = (al_equal(host, "localhost") ? "127.0.0.1" : host);
    const v6 = al_bool((bytesFindByte(ip, 0n, 58n) >= 0n));
    const b = acr_net.acrUdpBindOpt((al_truthy(v6) ? "::" : "0.0.0.0"), 0n);
    if ((b === null)) {
      return null;
    } else {
      const fd = head(b);
      const seed = randomSeed();
      const pid = spawn(
        (() => {
          return clientActor(fd, ip, port, cfg, seed);
        }),
        null
      );
      const tag = callTag();
      send(pid, QWaitReady(self(), tag, tmo));
      const ok = quicAwait(tag, al_wrap((tmo + 5000n)), QRBool(tg, ok), ok, null);
      if (al_truthy(ok)) {
        return makeQuicconn(pid, true);
      } else {
        const ctag = callTag();
        callBool(makeQuicconn(pid, true), QClose(self(), ctag, 0n, "connect failed"), ctag, 3000n);
        return null;
      }
    }
  }

  /** Send a request and wait for its QRInt reply. */
  // local
  /** @caps (!io !actors) */
  function callInt(c: QuicConn, msg: QMsg, tag: bigint, wait: bigint): bigint {
    send(quicconnPid(c), msg);
    return quicAwait(tag, wait, QRInt(tg, v), v, -1n);
  }

  /** Send a request and wait for its QRBool reply. */
  // local
  /** @caps (!io !actors) */
  function callBool(c: QuicConn, msg: QMsg, tag: bigint, wait: bigint): boolean {
    send(quicconnPid(c), msg);
    return quicAwait(tag, wait, QRBool(tg, v), v, null);
  }

  /** Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1. */
  /** @caps (!io !actors) */
  export function quicOpenStream(c: QuicConn, bidi: boolean): bigint {
    const tag = callTag();
    return callInt(c, QOpen(self(), tag, bidi), tag, 10000n);
  }

  /** Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send. */
  /** @caps (!io !actors) */
  export function quicStreamSend(c: QuicConn, sid: bigint, data: string, fin: boolean): boolean {
    const tag = callTag();
    return callBool(c, QSend(self(), tag, sid, data, fin), tag, 10000n);
  }

  /** Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error. */
  /** @caps (!io !actors) */
  export function quicStreamRecv(c: QuicConn, sid: bigint, tmo: bigint): [string, boolean] | null {
    const tag = callTag();
    send(quicconnPid(c), QRecv(self(), tag, sid, tmo));
    return quicAwait(tag, al_wrap((tmo + 5000n)), QRData(tg, d, fin, ok), (al_truthy(ok) ? cons(d, fin) : null), null);
  }

  /** Abort sending on a stream with RESET_STREAM and an application error code. */
  /** @caps (!io !actors) */
  export function quicStreamReset(c: QuicConn, sid: bigint, code: bigint): boolean {
    const tag = callTag();
    return callBool(c, QReset(self(), tag, sid, code), tag, 10000n);
  }

  /** Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1). */
  /** @caps !actors */
  export function quicAcceptStreamAsync(c: QuicConn, tag: bigint, tmo: bigint): boolean {
    return send(quicconnPid(c), QAcceptStream(self(), tag, tmo));
  }

  /** Wait up to tmo ms for the next peer-initiated stream id, or -1. */
  /** @caps (!io !actors) */
  export function quicAcceptStream(c: QuicConn, tmo: bigint): bigint {
    const tag = callTag();
    return callInt(c, QAcceptStream(self(), tag, tmo), tag, al_wrap((tmo + 5000n)));
  }

  /**
   * Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
   * application CONNECTION_CLOSE with code and reason.
   */
  /** @caps (!io !actors) */
  export function quicClose(c: QuicConn, code: bigint, reason: string): boolean {
    const tag = callTag();
    return callBool(c, QClose(self(), tag, code, reason), tag, 10000n);
  }

  /** Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone. */
  /** @caps (!io !actors) */
  export function quicStats(c: QuicConn): QuicStats | null {
    const tag = callTag();
    send(quicconnPid(c), QInfo(self(), tag));
    return quicAwait(tag, 5000n, QRInfo(tg, info), info, null);
  }

}


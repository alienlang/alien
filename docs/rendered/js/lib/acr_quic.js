// [Alien pure view (js) | 293 fns, 25 structs | 46 effectful]
// effects: spawn=5
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a, b) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
function al_equal(a, b) { // equal: structural; returns true or null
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
function al_len(v) { // len: strings are byte strings (UTF-8 byte count), vectors by element count (BigInt)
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
function al_mod(a, b) { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_quic

// export: quicconfig, quicidentity, quicconn, quiclistener, quicstats, qkeys, qhdr, qpacket, qframe, fpadding, fping, fack, fresetstream, fstopsending, fcrypto, fnewtoken, fstream, fmaxdata, fmaxstreamdata, fmaxstreams, fblocked, fpathchallenge, fpathresponse, fconnclose, fhandshakedone, qmsg, qreply, qrbool, qrint, qrdata, qrconn, qrinfo, make-quicconfig, quicconfig-alpn, quicconfig-drop-every, quicconfig-pub, quicidentity-seed, quicidentity-pub, make-qkeys, qkeys-key, qkeys-iv, qkeys-hp, qhdr-long, qhdr-ptype, qhdr-dcid, qhdr-scid, qhdr-token, qhdr-pnoff, qhdr-end, qpacket-pn, qpacket-payload, make-quicconn, quicconn-pid, quicconn-client, quiclistener-port, quicstats-state, quicstats-cwnd, quicstats-ssthresh, quicstats-bif, quicstats-sent, quicstats-recv, quicstats-lost, quicstats-retx, quicstats-dropped, quicstats-srtt-us, quicstats-peer-code, quicstats-local-code, quicstats-streams, quic-hex, quic-unhex, quic-vlq-len, quic-vlq-encode, quic-vlq-decode, quic-vlq-decode-min, quic-pn-encode-len, quic-pn-decode, quic-encode-frame, quic-encode-frames, quic-decode-frames, quic-initial-secrets, quic-derive-keys, quic-protect-long, quic-protect-short, quic-parse-header, quic-unprotect, quic-new-identity, quic-server-config, quic-client-config, quic-config-with-drop, quic-config-with-windows, quic-listen, quic-listener-port, quic-listener-conns, quic-accept, quic-accept-async, quic-listener-close, quic-pn-window-add, quic-pn-window-dup, quic-debug-frames, quic-debug-dgrams, quic-debug-acks, quic-connect, quic-open-stream, quic-stream-send, quic-stream-recv, quic-stream-reset, quic-accept-stream, quic-accept-stream-async, quic-close, quic-stats

// import acr_net

// import acr_tls as tls

// import acr_supervisor as sup

/** Encode the low 8 bits of v as one byte. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__b1(v) {
  return bytesByte((v & 255n));
}

/** Encode the low 16 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__be16(v) {
  return (acr_quic__b1((v >> 8n)) + acr_quic__b1(v));
}

/** Encode the low 24 bits of v big-endian (handshake message lengths). */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__be24(v) {
  return (acr_quic__b1((v >> 16n)) + acr_quic__b1((v >> 8n)) + acr_quic__b1(v));
}

/** Encode the low 32 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__be32(v) {
  return (acr_quic__be16((v >> 16n)) + acr_quic__be16(v));
}

/** Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number). */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__be64(v) {
  return (acr_quic__be32((v >> 32n)) + acr_quic__be32(v));
}

/** Read a big-endian 24-bit integer at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic__rd24(s, i) {
  return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
}

/** Read a big-endian 32-bit integer at offset i. */
// local
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic__rd32(s, i) {
  return (al_wrap((acr_quic__rd24(s, i) << 8n)) | al_at(s, al_wrap((i + 3n))));
}

/** Fold a bounded big-endian byte span into an integer for packet numbers and varints. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc @returns {bigint} */
function acr_quic__beInt(s, i, end, acc) {
  if ((i >= end)) {
    return acc;
  } else {
    return acr_quic__beInt(s, al_wrap((i + 1n)), end, (al_wrap((acc << 8n)) | al_at(s, i)));
  }
}

/** Accumulate n copies of byte b into chunk list acc. */
// local
/** @param {bigint} n @param {string} b @param {readonly string[]} acc @returns {string} */
function acr_quic__repLoop(n, b, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic__repLoop(al_wrap((n - 1n)), b, cons(b, acc));
  }
}

/** Build n zero bytes for padding, nonces and HKDF inputs. */
// local
/** @param {bigint} n @returns {string} */
function acr_quic__zeros(n) {
  if ((n <= 0n)) {
    return "";
  } else {
    return acr_quic__zerosPos(n);
  }
}

/** n > 0 zero bytes built from 8-byte chunks. */
// local
/** @param {bigint} n @returns {string} */
function acr_quic__zerosPos(n) {
  return acr_quic__repLoop((n >> 3n), bytesU64(0n), [al_sub(bytesU64(0n), 0n, (n & 7n))]);
}

/** XOR two byte strings over the length of a, building the result back to front. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_quic__xorLoop(a, b, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic__xorLoop(a, b, al_wrap((i - 1n)), cons(acr_quic__b1((al_at(a, i) ^ al_at(b, i))), acc));
  }
}

/** XOR equal-length byte strings (nonce construction and header protection masks). */
// local
/** @param {string} a @param {string} b @returns {string} */
function acr_quic__xorBytes(a, b) {
  return acr_quic__xorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
}

/** Accumulate byte differences so the comparison time depends only on the length. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} d @returns {boolean} */
function acr_quic__ctEqLoop(a, b, i, d) {
  if ((i >= al_len(a))) {
    return al_bool((d === 0n));
  } else {
    return acr_quic__ctEqLoop(a, b, al_wrap((i + 1n)), (d | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time equality for Finished verification. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_quic__ctEq(a, b) {
  return ((al_len(a) === al_len(b)) ? acr_quic__ctEqLoop(a, b, 0n, 0n) : null);
}

/** Smaller of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic__imin(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Larger of two fixnums. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic__imax(a, b) {
  if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/** Lowercase hex digit for a nibble. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__hexNib(v) {
  return bytesByte(((v < 10n) ? al_wrap((48n + v)) : al_wrap((87n + v))));
}

/** Hex-encode s from the end so the chunk list comes out in order. */
// local
/** @param {string} s @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_quic__hexLoop(s, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic__hexLoop(s, al_wrap((i - 1n)), cons(acr_quic__hexNib((al_at(s, i) >> 4n)), cons(acr_quic__hexNib((al_at(s, i) & 15n)), acc)));
  }
}

/** Lowercase hex encoding of a byte string, used by tests and diagnostics. */
/** @param {string} s @returns {string} */
function acr_quic__quicHex(s) {
  return acr_quic__hexLoop(s, al_wrap((al_len(s) - 1n)), null);
}

/** Decode one hex digit to 0..15, or -1 when invalid. */
// local
/** @param {bigint} c @returns {bigint} */
function acr_quic__unhexVal(c) {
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
/** @param {string} s @param {bigint} i @param {readonly string[]} acc @returns {(string | null)} */
function acr_quic__unhexLoop(s, i, acc) {
  if ((i >= al_len(s))) {
    return bytesConcat(reverse(acc));
  } else {
    const h = acr_quic__unhexVal(al_at(s, i));
    const l = acr_quic__unhexVal(al_at(s, al_wrap((i + 1n))));
    if (((h < 0n) || (l < 0n))) {
      return null;
    } else {
      return acr_quic__unhexLoop(s, al_wrap((i + 2n)), cons(acr_quic__b1((al_wrap((h << 4n)) | l)), acc));
    }
  }
}

/** Decode a hex string to bytes, or nil for odd length or invalid digits. */
/** @param {string} s @returns {(string | null)} */
function acr_quic__quicUnhex(s) {
  if (((al_len(s) & 1n) === 1n)) {
    return null;
  } else {
    return acr_quic__unhexLoop(s, 0n, null);
  }
}

/** Decode a trusted constant hex string, failing loudly on a typo. */
// local
/** @param {string} s @returns {string} */
function acr_quic__hexc(s) {
  const r = acr_quic__quicUnhex(s);
  if ((r === null)) {
    throw new Error("acr_quic: bad hex constant");
  } else {
    return r;
  }
}

/** Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1). */
// local
/** @returns {bigint} */
function acr_quic__vlqCeiling() {
  return 1152921504606846975n;
}

/** Minimal encoded size of v in bytes (1, 2, 4 or 8). */
/** @param {bigint} v @returns {bigint} */
function acr_quic__quicVlqLen(v) {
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
/** @param {bigint} v @returns {(string | null)} */
function acr_quic__quicVlqEncode(v) {
  if (((v < 0n) || (v > acr_quic__vlqCeiling()))) {
    return null;
  } else if ((v < 64n)) {
    return acr_quic__b1(v);
  } else if ((v < 16384n)) {
    return acr_quic__be16((v | 16384n));
  } else if ((v < 1073741824n)) {
    return acr_quic__be32((v | 2147483648n));
  } else {
    return (acr_quic__be32(((v >> 32n) | 3221225472n)) + acr_quic__be32(v));
  }
}

/** Encode a varint the implementation produced itself; an out-of-range value is a bug. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic__vlq(v) {
  const e = acr_quic__quicVlqEncode(v);
  if ((e === null)) {
    throw new Error("acr_quic: varint out of range");
  } else {
    return e;
  }
}

/** Encoded size announced by the two high bits of the first byte. */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_quic__vlqSizeAt(s, off) {
  return al_wrap((1n << ((al_at(s, off) >> 6n) & 63n)));
}

/** True when a complete varint fits before end and its value stays within the fixnum ceiling. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @returns {boolean} */
function acr_quic__vlqOk(s, off, end) {
  return (
    al_bool((off >= 0n)) &&
    (
      al_bool((off < end)) &&
      (
        al_bool((al_wrap((off + acr_quic__vlqSizeAt(s, off))) <= end)) &&
        (al_bool((al_at(s, off) < 192n)) || al_bool(((al_at(s, off) & 63n) < 16n)))
      )
    )
  );
}

/** Value of the varint at off (caller has checked vlq-ok). */
// local
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_quic__vlqAt(s, off) {
  return acr_quic__beInt(s, al_wrap((off + 1n)), al_wrap((off + acr_quic__vlqSizeAt(s, off))), (al_at(s, off) & 63n));
}

/** Decode a varint at off as (value . next-offset), or nil when truncated or overflowing. */
/** @param {string} s @param {bigint} off @returns {([bigint, bigint] | null)} */
function acr_quic__quicVlqDecode(s, off) {
  if (al_truthy(acr_quic__vlqOk(s, off, al_len(s)))) {
    return cons(acr_quic__vlqAt(s, off), al_wrap((off + acr_quic__vlqSizeAt(s, off))));
  } else {
    return null;
  }
}

/** Like quic-vlq-decode but also rejects non-minimal encodings (required for frame types). */
/** @param {string} s @param {bigint} off @returns {([bigint, bigint] | null)} */
function acr_quic__quicVlqDecodeMin(s, off) {
  if ((al_truthy(acr_quic__vlqOk(s, off, al_len(s))) &&
    (acr_quic__vlqSizeAt(s, off) === acr_quic__quicVlqLen(acr_quic__vlqAt(s, off))))) {
    return cons(acr_quic__vlqAt(s, off), al_wrap((off + acr_quic__vlqSizeAt(s, off))));
  } else {
    return null;
  }
}

/** Read n consecutive varints before end as (values . next-offset), or nil when malformed. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {bigint} n @param {readonly bigint[]} acc @returns {([readonly bigint[], bigint] | null)} */
function acr_quic__vlqs(s, off, end, n, acc) {
  if ((n <= 0n)) {
    return cons(reverse(acc), off);
  } else if (al_truthy(acr_quic__vlqOk(s, off, end))) {
    return acr_quic__vlqs(s, al_wrap((off + acr_quic__vlqSizeAt(s, off))), end, al_wrap((n - 1n)), cons(acr_quic__vlqAt(s, off), acc));
  } else {
    return null;
  }
}

/** Bytes needed to encode pn so the peer can recover it given our largest acknowledged packet. */
/** @param {bigint} pn @param {bigint} largestAcked @returns {bigint} */
function acr_quic__quicPnEncodeLen(pn, largestAcked) {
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
/** @param {bigint} largest @param {bigint} truncated @param {bigint} nbits @returns {bigint} */
function acr_quic__quicPnDecode(largest, truncated, nbits) {
  const expected = ((largest < 0n) ? 0n : ((largest >= acr_quic__vlqCeiling()) ? acr_quic__vlqCeiling() : al_wrap((largest + 1n))));
  const win = al_wrap((1n << (acr_quic__imax(1n, acr_quic__imin(32n, nbits)) & 63n)));
  const hwin = (win >> 1n);
  const mask = al_wrap((win - 1n));
  const cand = (al_wrap((expected - (expected & mask))) | truncated);
  if (((cand <= al_wrap((expected - hwin))) && (cand < al_wrap((acr_quic__vlqCeiling() - win))))) {
    return al_wrap((cand + win));
  } else if (((al_wrap((cand - hwin)) > expected) && (cand >= win))) {
    return al_wrap((cand - win));
  } else {
    return cand;
  }
}

/** Low n bytes of pn, big-endian. */
// local
/** @param {bigint} pn @param {bigint} n @returns {string} */
function acr_quic__pnBytes(pn, n) {
  return al_sub(acr_quic__be32(pn), al_wrap((4n - n)), 4n);
}

/**
 * QUIC frames; FAck ranges are descending (largest . smallest) pairs, FBlocked kind is the
 * wire type 0x14..0x17 (DATA_BLOCKED, STREAM_DATA_BLOCKED, STREAMS_BLOCKED bidi/uni).
 */
/** @typedef {{ tag: "AcrQuic__FPadding", n: bigint } | { tag: "AcrQuic__FPing" } | { tag: "AcrQuic__FAck", delay: bigint, ranges: readonly [bigint, bigint][] } | { tag: "AcrQuic__FResetStream", sid: bigint, code: bigint, final: bigint } | { tag: "AcrQuic__FStopSending", sid: bigint, code: bigint } | { tag: "AcrQuic__FCrypto", off: bigint, data: string } | { tag: "AcrQuic__FNewToken", token: string } | { tag: "AcrQuic__FStream", sid: bigint, off: bigint, data: string, fin: boolean } | { tag: "AcrQuic__FMaxData", limit: bigint } | { tag: "AcrQuic__FMaxStreamData", sid: bigint, limit: bigint } | { tag: "AcrQuic__FMaxStreams", bidi: boolean, limit: bigint } | { tag: "AcrQuic__FBlocked", kind: bigint, sid: bigint, limit: bigint } | { tag: "AcrQuic__FPathChallenge", data: string } | { tag: "AcrQuic__FPathResponse", data: string } | { tag: "AcrQuic__FConnClose", app: boolean, code: bigint, ftype: bigint, reason: string } | { tag: "AcrQuic__FHandshakeDone" }} AcrQuic__QFrame */
/** @param {bigint} n @returns {AcrQuic__QFrame} */
function AcrQuic__FPadding(n) { return { tag: "AcrQuic__FPadding", n }; }
/** @returns {AcrQuic__QFrame} */
function AcrQuic__FPing() { return { tag: "AcrQuic__FPing" }; }
/** @param {bigint} delay @param {readonly [bigint, bigint][]} ranges @returns {AcrQuic__QFrame} */
function AcrQuic__FAck(delay, ranges) { return { tag: "AcrQuic__FAck", delay, ranges }; }
/** @param {bigint} sid @param {bigint} code @param {bigint} final @returns {AcrQuic__QFrame} */
function AcrQuic__FResetStream(sid, code, final) { return { tag: "AcrQuic__FResetStream", sid, code, final }; }
/** @param {bigint} sid @param {bigint} code @returns {AcrQuic__QFrame} */
function AcrQuic__FStopSending(sid, code) { return { tag: "AcrQuic__FStopSending", sid, code }; }
/** @param {bigint} off @param {string} data @returns {AcrQuic__QFrame} */
function AcrQuic__FCrypto(off, data) { return { tag: "AcrQuic__FCrypto", off, data }; }
/** @param {string} token @returns {AcrQuic__QFrame} */
function AcrQuic__FNewToken(token) { return { tag: "AcrQuic__FNewToken", token }; }
/** @param {bigint} sid @param {bigint} off @param {string} data @param {boolean} fin @returns {AcrQuic__QFrame} */
function AcrQuic__FStream(sid, off, data, fin) { return { tag: "AcrQuic__FStream", sid, off, data, fin }; }
/** @param {bigint} limit @returns {AcrQuic__QFrame} */
function AcrQuic__FMaxData(limit) { return { tag: "AcrQuic__FMaxData", limit }; }
/** @param {bigint} sid @param {bigint} limit @returns {AcrQuic__QFrame} */
function AcrQuic__FMaxStreamData(sid, limit) { return { tag: "AcrQuic__FMaxStreamData", sid, limit }; }
/** @param {boolean} bidi @param {bigint} limit @returns {AcrQuic__QFrame} */
function AcrQuic__FMaxStreams(bidi, limit) { return { tag: "AcrQuic__FMaxStreams", bidi, limit }; }
/** @param {bigint} kind @param {bigint} sid @param {bigint} limit @returns {AcrQuic__QFrame} */
function AcrQuic__FBlocked(kind, sid, limit) { return { tag: "AcrQuic__FBlocked", kind, sid, limit }; }
/** @param {string} data @returns {AcrQuic__QFrame} */
function AcrQuic__FPathChallenge(data) { return { tag: "AcrQuic__FPathChallenge", data }; }
/** @param {string} data @returns {AcrQuic__QFrame} */
function AcrQuic__FPathResponse(data) { return { tag: "AcrQuic__FPathResponse", data }; }
/** @param {boolean} app @param {bigint} code @param {bigint} ftype @param {string} reason @returns {AcrQuic__QFrame} */
function AcrQuic__FConnClose(app, code, ftype, reason) { return { tag: "AcrQuic__FConnClose", app, code, ftype, reason }; }
/** @returns {AcrQuic__QFrame} */
function AcrQuic__FHandshakeDone() { return { tag: "AcrQuic__FHandshakeDone" }; }

/** Encode the additional ACK ranges as gap/length varint pairs after the first range. */
// local
/** @param {bigint} prevLo @param {readonly [bigint, bigint][]} rs @param {readonly string[]} acc @returns {string} */
function acr_quic__encAckRanges(prevLo, rs, acc) {
  if ((rs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const hi = head(head(rs));
    const lo = tail(head(rs));
    return acr_quic__encAckRanges(lo, tail(rs), cons(
      (acr_quic__vlq(al_wrap((al_wrap((prevLo - hi)) - 2n))) + acr_quic__vlq(al_wrap((hi - lo)))),
      acc
    ));
  }
}

/** Encode an ACK frame (type 0x02) from descending ranges. */
// local
/** @param {bigint} delay @param {readonly [bigint, bigint][]} rs @returns {string} */
function acr_quic__encAck(delay, rs) {
  const hi = head(head(rs));
  const lo = tail(head(rs));
  return (acr_quic__b1(2n) + acr_quic__vlq(hi) + acr_quic__vlq(delay) + acr_quic__vlq(al_wrap((al_len(rs) - 1n))) + acr_quic__vlq(al_wrap((hi - lo))) + acr_quic__encAckRanges(lo, tail(rs), null));
}

/** Wire encoding of one frame; STREAM frames always carry an explicit length. */
/** @param {AcrQuic__QFrame} f @returns {string} */
function acr_quic__quicEncodeFrame(f) {
  const __xar_m = f;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPadding")) {
    const n = __xar_m.n;
    return acr_quic__zeros(n);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPing")) {
    return acr_quic__b1(1n);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FAck")) {
    const delay = __xar_m.delay;
    const rs = __xar_m.ranges;
    return acr_quic__encAck(delay, rs);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FResetStream")) {
    const sid = __xar_m.sid;
    const code = __xar_m.code;
    const fin = __xar_m.final;
    return (acr_quic__b1(4n) + acr_quic__vlq(sid) + acr_quic__vlq(code) + acr_quic__vlq(fin));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FStopSending")) {
    const sid = __xar_m.sid;
    const code = __xar_m.code;
    return (acr_quic__b1(5n) + acr_quic__vlq(sid) + acr_quic__vlq(code));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FCrypto")) {
    const off = __xar_m.off;
    const d = __xar_m.data;
    return (acr_quic__b1(6n) + acr_quic__vlq(off) + acr_quic__vlq(al_len(d)) + d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FNewToken")) {
    const tk = __xar_m.token;
    return (acr_quic__b1(7n) + acr_quic__vlq(al_len(tk)) + tk);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FStream")) {
    const sid = __xar_m.sid;
    const off = __xar_m.off;
    const d = __xar_m.data;
    const fin = __xar_m.fin;
    return (acr_quic__b1((10n | (((off > 0n) ? 4n : 0n) | (al_truthy(fin) ? 1n : 0n)))) + acr_quic__vlq(sid) + ((off > 0n) ? acr_quic__vlq(off) : "") + acr_quic__vlq(al_len(d)) + d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxData")) {
    const n = __xar_m.limit;
    return (acr_quic__b1(16n) + acr_quic__vlq(n));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxStreamData")) {
    const sid = __xar_m.sid;
    const n = __xar_m.limit;
    return (acr_quic__b1(17n) + acr_quic__vlq(sid) + acr_quic__vlq(n));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxStreams")) {
    const bidi = __xar_m.bidi;
    const n = __xar_m.limit;
    return (acr_quic__b1((al_truthy(bidi) ? 18n : 19n)) + acr_quic__vlq(n));
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FBlocked")) {
    const kind = __xar_m.kind;
    const sid = __xar_m.sid;
    const n = __xar_m.limit;
    if ((kind === 21n)) {
      return (acr_quic__b1(21n) + acr_quic__vlq(sid) + acr_quic__vlq(n));
    } else {
      return (acr_quic__b1(kind) + acr_quic__vlq(n));
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPathChallenge")) {
    const d = __xar_m.data;
    return (acr_quic__b1(26n) + d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPathResponse")) {
    const d = __xar_m.data;
    return (acr_quic__b1(27n) + d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FConnClose")) {
    const app = __xar_m.app;
    const code = __xar_m.code;
    const ft = __xar_m.ftype;
    const reason = __xar_m.reason;
    if (al_truthy(app)) {
      return (acr_quic__b1(29n) + acr_quic__vlq(code) + acr_quic__vlq(al_len(reason)) + reason);
    } else {
      return (acr_quic__b1(28n) + acr_quic__vlq(code) + acr_quic__vlq(ft) + acr_quic__vlq(al_len(reason)) + reason);
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FHandshakeDone")) {
    return acr_quic__b1(30n);
  }
  return null;
}

/** Encode frames into chunks, preserving order. */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @param {readonly string[]} acc @returns {string} */
function acr_quic__encFramesLoop(fs, acc) {
  if ((fs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_quic__encFramesLoop(tail(fs), cons(acr_quic__quicEncodeFrame(head(fs)), acc));
  }
}

/** Concatenated wire encoding of a frame list (a packet payload). */
/** @param {readonly AcrQuic__QFrame[]} fs @returns {string} */
function acr_quic__quicEncodeFrames(fs) {
  return acr_quic__encFramesLoop(fs, null);
}

/**
 * Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
 * received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
 */
// local
/** @returns {bigint} */
function acr_quic__maxStreamCount() {
  return 288230376151711744n;
}

/** Count a run of zero bytes (consecutive PADDING frames). */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @returns {bigint} */
function acr_quic__zeroRun(s, i, end) {
  if (((i < end) && (al_at(s, i) === 0n))) {
    return acr_quic__zeroRun(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/**
 * Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
 * 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
 */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @returns {([bigint, bigint] | null)} */
function acr_quic__streamCountAt(s, off, end) {
  if (al_truthy(acr_quic__vlqOk(s, off, end))) {
    return cons(acr_quic__vlqAt(s, off), al_wrap((off + acr_quic__vlqSizeAt(s, off))));
  } else if (((off >= 0n) &&
    (al_wrap((off + 8n)) <= end) &&
    (al_at(s, off) === 208n) &&
    (acr_quic__zeroRun(s, al_wrap((off + 1n)), al_wrap((off + 8n))) === al_wrap((off + 8n))))) {
    return cons(acr_quic__vlqCeiling(), al_wrap((off + 8n)));
  } else {
    return null;
  }
}

/** Decode additional ACK ranges, rejecting any that would go below packet number zero. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} n @param {bigint} prevLo @param {readonly [bigint, bigint][]} acc @returns {([readonly [bigint, bigint][], bigint] | null)} */
function acr_quic__decAckRanges(s, p, end, n, prevLo, acc) {
  if ((n <= 0n)) {
    return cons(reverse(acc), p);
  } else {
    const r = acr_quic__vlqs(s, p, end, 2n, null);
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
          return acr_quic__decAckRanges(s, tail(r), end, al_wrap((n - 1n)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc));
        }
      }
    }
  }
}

/** Decode an ACK frame body (ECN counts are parsed and discarded for type 0x03). */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {boolean} ecn @returns {([AcrQuic__QFrame, bigint] | null)} */
function acr_quic__decAck(s, p, end, ecn) {
  const r = acr_quic__vlqs(s, p, end, 4n, null);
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
      const rr = acr_quic__decAckRanges(s, tail(r), end, cnt, al_wrap((largest - first)), null);
      if ((rr === null)) {
        return null;
      } else {
        const after = (al_truthy(ecn) ? acr_quic__vlqs(s, tail(rr), end, 3n, null) : cons(null, tail(rr)));
        if ((after === null)) {
          return null;
        } else {
          return cons(AcrQuic__FAck(delay, cons(cons(largest, al_wrap((largest - first))), head(rr))), tail(after));
        }
      }
    }
  }
}

/** Decode a varint length followed by that many bytes as (bytes . next), or nil. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @returns {([string, bigint] | null)} */
function acr_quic__decLenbytes(s, p, end) {
  if ((!(al_truthy(acr_quic__vlqOk(s, p, end))))) {
    return null;
  } else {
    const n = acr_quic__vlqAt(s, p);
    const q = al_wrap((p + acr_quic__vlqSizeAt(s, p)));
    if (((n < 0n) || (n > al_wrap((end - q))))) {
      return null;
    } else {
      return cons(al_sub(s, q, al_wrap((q + n))), al_wrap((q + n)));
    }
  }
}

/** Decode a STREAM frame body using the OFF/LEN/FIN bits of its type byte. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} ft @returns {([AcrQuic__QFrame, bigint] | null)} */
function acr_quic__decStream(s, p, end, ft) {
  if ((!(al_truthy(acr_quic__vlqOk(s, p, end))))) {
    return null;
  } else {
    const sid = acr_quic__vlqAt(s, p);
    const p1 = al_wrap((p + acr_quic__vlqSizeAt(s, p)));
    const hasOff = al_bool(((ft & 4n) === 4n));
    const hasLen = al_bool(((ft & 2n) === 2n));
    if ((al_truthy(hasOff) && (!(al_truthy(acr_quic__vlqOk(s, p1, end)))))) {
      return null;
    } else {
      const off = (al_truthy(hasOff) ? acr_quic__vlqAt(s, p1) : 0n);
      const p2 = (al_truthy(hasOff) ? al_wrap((p1 + acr_quic__vlqSizeAt(s, p1))) : p1);
      if ((al_truthy(hasLen) && (!(al_truthy(acr_quic__vlqOk(s, p2, end)))))) {
        return null;
      } else {
        const n = (al_truthy(hasLen) ? acr_quic__vlqAt(s, p2) : al_wrap((end - p2)));
        const p3 = (al_truthy(hasLen) ? al_wrap((p2 + acr_quic__vlqSizeAt(s, p2))) : p2);
        if (((n < 0n) || (n > al_wrap((end - p3))) || (off > al_wrap((acr_quic__vlqCeiling() - n))))) {
          return null;
        } else {
          return cons(
            AcrQuic__FStream(sid, off, al_sub(s, p3, al_wrap((p3 + n))), al_bool(((ft & 1n) === 1n))),
            al_wrap((p3 + n))
          );
        }
      }
    }
  }
}

/** Decode a CONNECTION_CLOSE body (transport 0x1c carries the offending frame type). */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {boolean} app @returns {([AcrQuic__QFrame, bigint] | null)} */
function acr_quic__decClose(s, p, end, app) {
  const r = acr_quic__vlqs(s, p, end, (al_truthy(app) ? 1n : 2n), null);
  if ((r === null)) {
    return null;
  } else {
    const rs = acr_quic__decLenbytes(s, tail(r), end);
    if ((rs === null)) {
      return null;
    } else {
      return cons(
        AcrQuic__FConnClose(app, nth(0n, head(r)), (al_truthy(app) ? 0n : nth(1n, head(r))), head(rs)),
        tail(rs)
      );
    }
  }
}

/** Decode a frame whose body is n varints, building it with mk. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} n @param {((a0: readonly bigint[]) => AcrQuic__QFrame)} mk @returns {([AcrQuic__QFrame, bigint] | null)} */
function acr_quic__decInts(s, p, end, n, mk) {
  const r = acr_quic__vlqs(s, p, end, n, null);
  if ((r === null)) {
    return null;
  } else {
    return cons(mk(head(r)), tail(r));
  }
}

/** Decode the body of a non-PADDING frame of wire type ft starting at p. */
// local
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} ft @returns {([AcrQuic__QFrame, bigint] | null)} */
function acr_quic__decFrame(s, p, end, ft) {
  if ((ft === 1n)) {
    return cons(AcrQuic__FPing(), p);
  } else if (((ft === 2n) || (ft === 3n))) {
    return acr_quic__decAck(s, p, end, al_bool((ft === 3n)));
  } else if ((ft === 4n)) {
    return acr_quic__decInts(s, p, end, 3n, ((v) => {
      return AcrQuic__FResetStream(nth(0n, v), nth(1n, v), nth(2n, v));
    }));
  } else if ((ft === 5n)) {
    return acr_quic__decInts(s, p, end, 2n, ((v) => {
      return AcrQuic__FStopSending(nth(0n, v), nth(1n, v));
    }));
  } else if ((ft === 6n)) {
    if ((!(al_truthy(acr_quic__vlqOk(s, p, end))))) {
      return null;
    } else {
      const rs = acr_quic__decLenbytes(s, al_wrap((p + acr_quic__vlqSizeAt(s, p))), end);
      if (((rs === null) ||
        (acr_quic__vlqAt(s, p) > al_wrap((acr_quic__vlqCeiling() - al_len(head(rs))))))) {
        return null;
      } else {
        return cons(AcrQuic__FCrypto(acr_quic__vlqAt(s, p), head(rs)), tail(rs));
      }
    }
  } else if ((ft === 7n)) {
    const rs = acr_quic__decLenbytes(s, p, end);
    if (((rs === null) || (al_len(head(rs)) === 0n))) {
      return null;
    } else {
      return cons(AcrQuic__FNewToken(head(rs)), tail(rs));
    }
  } else if (((ft >= 8n) && (ft <= 15n))) {
    return acr_quic__decStream(s, p, end, ft);
  } else if ((ft === 16n)) {
    return acr_quic__decInts(s, p, end, 1n, ((v) => {
      return AcrQuic__FMaxData(nth(0n, v));
    }));
  } else if ((ft === 17n)) {
    return acr_quic__decInts(s, p, end, 2n, ((v) => {
      return AcrQuic__FMaxStreamData(nth(0n, v), nth(1n, v));
    }));
  } else if (((ft === 18n) || (ft === 19n))) {
    const r = acr_quic__streamCountAt(s, p, end);
    if ((r === null)) {
      return null;
    } else {
      return cons(AcrQuic__FMaxStreams(al_bool((ft === 18n)), head(r)), tail(r));
    }
  } else if ((ft === 21n)) {
    return acr_quic__decInts(s, p, end, 2n, ((v) => {
      return AcrQuic__FBlocked(21n, nth(0n, v), nth(1n, v));
    }));
  } else if ((ft === 20n)) {
    return acr_quic__decInts(s, p, end, 1n, ((v) => {
      return AcrQuic__FBlocked(20n, 0n, nth(0n, v));
    }));
  } else if (((ft === 22n) || (ft === 23n))) {
    const r = acr_quic__streamCountAt(s, p, end);
    if ((r === null)) {
      return null;
    } else {
      return cons(AcrQuic__FBlocked(ft, 0n, head(r)), tail(r));
    }
  } else if (((ft === 26n) || (ft === 27n))) {
    if ((al_wrap((p + 8n)) > end)) {
      return null;
    } else {
      return cons(
        (
          (ft === 26n)
            ? AcrQuic__FPathChallenge(al_sub(s, p, al_wrap((p + 8n))))
            : AcrQuic__FPathResponse(al_sub(s, p, al_wrap((p + 8n))))
        ),
        al_wrap((p + 8n))
      );
    }
  } else if (((ft === 28n) || (ft === 29n))) {
    return acr_quic__decClose(s, p, end, al_bool((ft === 29n)));
  } else if ((ft === 30n)) {
    return cons(AcrQuic__FHandshakeDone(), p);
  } else {
    return null;
  }
}

/** Decode frames until end; frame types must be minimally encoded and fully present. */
// local
/** @param {string} s @param {bigint} off @param {bigint} end @param {readonly AcrQuic__QFrame[]} acc @returns {(readonly AcrQuic__QFrame[] | null)} */
function acr_quic__decFramesLoop(s, off, end, acc) {
  if ((off >= end)) {
    return reverse(acc);
  } else if ((!(al_truthy(acr_quic__vlqOk(s, off, end))))) {
    return null;
  } else {
    const ft = acr_quic__vlqAt(s, off);
    const sz = acr_quic__vlqSizeAt(s, off);
    if ((!(sz === acr_quic__quicVlqLen(ft)))) {
      return null;
    } else if ((ft === 0n)) {
      const stop = acr_quic__zeroRun(s, off, end);
      return acr_quic__decFramesLoop(s, stop, end, cons(AcrQuic__FPadding(al_wrap((stop - off))), acc));
    } else {
      const r = acr_quic__decFrame(s, al_wrap((off + sz)), end, ft);
      if ((r === null)) {
        return null;
      } else {
        return acr_quic__decFramesLoop(s, tail(r), end, cons(head(r), acc));
      }
    }
  }
}

/** Decode a packet payload into frames, or nil when empty or malformed (FRAME_ENCODING_ERROR). */
/** @param {string} payload @returns {(readonly AcrQuic__QFrame[] | null)} */
function acr_quic__quicDecodeFrames(payload) {
  if ((al_len(payload) === 0n)) {
    return null;
  } else {
    return acr_quic__decFramesLoop(payload, 0n, al_len(payload), null);
  }
}

/** True when a frame obliges the peer to acknowledge its packet. */
// local
/** @param {AcrQuic__QFrame} f @returns {boolean} */
function acr_quic__frameEliciting(f) {
  const __xar_m = f;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPadding")) {
    return null;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FAck")) {
    return null;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FConnClose")) {
    return null;
  }
  return true;
}

/** True when any frame in fs is ack-eliciting. */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @returns {boolean} */
function acr_quic__framesEliciting(fs) {
  if ((fs === null)) {
    return null;
  } else if (al_truthy(acr_quic__frameEliciting(head(fs)))) {
    return true;
  } else {
    return acr_quic__framesEliciting(tail(fs));
  }
}

/** Packet protection material for one direction of one packet number space ("" key = absent). */
class AcrQuic__QKeys {
  constructor(key, iv, hp) {
    this.key = key;
    this.iv = iv;
    this.hp = hp;
    Object.freeze(this);
  }
}

/** Parsed but still protected packet header; pnoff and end are offsets into the packet bytes. */
class AcrQuic__QHdr {
  constructor(long, ptype, dcid, scid, token, pnoff, end) {
    this.long = long;
    this.ptype = ptype;
    this.dcid = dcid;
    this.scid = scid;
    this.token = token;
    this.pnoff = pnoff;
    this.end = end;
    Object.freeze(this);
  }
}

/** Successfully authenticated packet: full packet number, plaintext payload, unmasked first byte. */
class AcrQuic__QPacket {
  constructor(pn, payload, first) {
    this.pn = pn;
    this.payload = payload;
    this.first = first;
    Object.freeze(this);
  }
}

/** Absent key material for spaces whose keys are not yet derived or already discarded. */
// local
/** @returns {AcrQuic__QKeys} */
function acr_quic__noKeys() {
  return acr_quic__makeQkeys("", "", "");
}

/** True when the keys can protect packets. */
// local
/** @param {AcrQuic__QKeys} k @returns {boolean} */
function acr_quic__keysOk(k) {
  return al_bool((al_len(acr_quic__qkeysKey(k)) === 32n));
}

/** Derive ChaCha20-Poly1305 packet keys from a traffic secret with the RFC 9001 labels. */
/** @param {string} secret @returns {AcrQuic__QKeys} */
function acr_quic__quicDeriveKeys(secret) {
  return acr_quic__makeQkeys(
    tls.hkdfExpandLabel(secret, "quic key", "", 32n),
    tls.hkdfExpandLabel(secret, "quic iv", "", 12n),
    tls.hkdfExpandLabel(secret, "quic hp", "", 32n)
  );
}

/** RFC 9001 Section 5.2 Initial secrets (client . server) for the client's original DCID. */
/** @param {string} odcid @returns {[string, string]} */
function acr_quic__quicInitialSecrets(odcid) {
  const init = tls.hkdfExtract(acr_quic__hexc("38762cf7f55934b34d179ae6a4c80cadccbb7f0a"), odcid);
  return cons(
    tls.hkdfExpandLabel(init, "client in", "", 32n),
    tls.hkdfExpandLabel(init, "server in", "", 32n)
  );
}

/** Per-packet AEAD nonce: the IV XORed with the left-padded packet number. */
// local
/** @param {string} iv @param {bigint} pn @returns {string} */
function acr_quic__pnNonce(iv, pn) {
  return acr_quic__xorBytes(iv, (acr_quic__zeros(4n) + acr_quic__be64(pn)));
}

/** ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample. */
// local
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic__hpMask(hp, sample) {
  return al_sub((tls.chacha20Block(hp, bytesU32At(sample, 0n), al_sub(sample, 4n, 16n))), 0n, 5n);
}

/** Append zero bytes (PADDING frames) until payload has at least n bytes. */
// local
/** @param {string} payload @param {bigint} n @returns {string} */
function acr_quic__padMin(payload, n) {
  if ((al_len(payload) >= n)) {
    return payload;
  } else {
    return (payload + acr_quic__zeros(al_wrap((n - al_len(payload)))));
  }
}

/** Encrypt payload under hdr (ending with the packet number) and apply header protection. */
// local
/** @param {string} hdr @param {bigint} pnoff @param {bigint} pnlen @param {bigint} pn @param {string} payload @param {AcrQuic__QKeys} k @param {boolean} long @returns {string} */
function acr_quic__protect(hdr, pnoff, pnlen, pn, payload, k, long) {
  const ct = tls.aeadEncrypt(acr_quic__qkeysKey(k), acr_quic__pnNonce(acr_quic__qkeysIv(k), pn), hdr, payload);
  const soff = al_wrap((4n - pnlen));
  const mask = acr_quic__hpMask(acr_quic__qkeysHp(k), al_sub(ct, soff, al_wrap((soff + 16n))));
  const b0 = (al_at(hdr, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
  const pnm = acr_quic__xorBytes(al_sub(hdr, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
  return (acr_quic__b1(b0) + al_sub(hdr, 1n, pnoff) + pnm + ct);
}

/** Build a protected 1-RTT short header packet (spin and key phase bits zero). */
/** @param {string} dcid @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {AcrQuic__QKeys} k @returns {string} */
function acr_quic__quicProtectShort(dcid, pn, largestAcked, payload, k) {
  const pnlen = acr_quic__quicPnEncodeLen(pn, largestAcked);
  const hdr = (acr_quic__b1((64n | al_wrap((pnlen - 1n)))) + dcid + acr_quic__pnBytes(pn, pnlen));
  return acr_quic__protect(hdr, al_wrap((1n + al_len(dcid))), pnlen, pn, acr_quic__padMin(payload, al_wrap((4n - pnlen))), k, null);
}

/** Build a protected long header packet; ptype 0 is Initial (with token) and 2 is Handshake. */
/** @param {bigint} ptype @param {string} dcid @param {string} scid @param {string} token @param {bigint} pn @param {bigint} largestAcked @param {string} payload @param {AcrQuic__QKeys} k @returns {string} */
function acr_quic__quicProtectLong(ptype, dcid, scid, token, pn, largestAcked, payload, k) {
  const pnlen = acr_quic__quicPnEncodeLen(pn, largestAcked);
  const pl = acr_quic__padMin(payload, al_wrap((4n - pnlen)));
  const h0 = (acr_quic__b1((192n | (al_wrap((ptype << 4n)) | al_wrap((pnlen - 1n))))) + acr_quic__be32(1n) + acr_quic__b1(al_len(dcid)) + dcid + acr_quic__b1(al_len(scid)) + scid + ((ptype === 0n) ? (acr_quic__vlq(al_len(token)) + token) : ""));
  const lenv = acr_quic__vlq(al_wrap((pnlen + al_wrap((al_len(pl) + 16n)))));
  const hdr = (h0 + lenv + acr_quic__pnBytes(pn, pnlen));
  return acr_quic__protect(hdr, al_wrap((al_len(h0) + al_len(lenv))), pnlen, pn, pl, k, true);
}

/**
 * Parse the invariant and version 1 header fields of the first packet in s; short headers use
 * short-dcid-len. Returns nil for malformed, Retry, 0-RTT-less version mismatches and truncation.
 */
/** @param {string} s @param {bigint} shortDcidLen @returns {(AcrQuic__QHdr | null)} */
function acr_quic__quicParseHeader(s, shortDcidLen) {
  const n = al_len(s);
  if ((n < 1n)) {
    return null;
  } else if (((al_at(s, 0n) & 64n) === 0n)) {
    return null;
  } else if (((al_at(s, 0n) & 128n) === 0n)) {
    if (((shortDcidLen < 0n) || (shortDcidLen > 20n) || (n < al_wrap((1n + shortDcidLen))))) {
      return null;
    } else {
      return acr_quic__makeQhdr(
        null,
        3n,
        al_sub(s, 1n, al_wrap((1n + shortDcidLen))),
        "",
        "",
        al_wrap((1n + shortDcidLen)),
        n
      );
    }
  } else if (((n < 7n) || (!(acr_quic__rd32(s, 1n) === 1n)))) {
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
        const tk = ((ptype === 0n) ? acr_quic__decLenbytes(s, p2, n) : cons("", p2));
        if (((tk === null) || (!(al_truthy(acr_quic__vlqOk(s, tail(tk), n)))))) {
          return null;
        } else {
          const plen = acr_quic__vlqAt(s, tail(tk));
          const pnoff = al_wrap((tail(tk) + acr_quic__vlqSizeAt(s, tail(tk))));
          if (((plen < 0n) || (plen > al_wrap((n - pnoff))))) {
            return null;
          } else {
            return acr_quic__makeQhdr(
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
/** @param {boolean} long @param {bigint} b0 @returns {boolean} */
function acr_quic__reservedSet(long, b0) {
  return al_bool((!((b0 & (al_truthy(long) ? 12n : 24n)) === 0n)));
}

/**
 * Remove header protection and authenticate the packet; nil on any failure, including nonzero
 * reserved bits after unmasking and a short header Key Phase of 1 (key updates are not implemented).
 */
/** @param {string} pkt @param {AcrQuic__QHdr} h @param {AcrQuic__QKeys} k @param {bigint} largest @returns {(AcrQuic__QPacket | null)} */
function acr_quic__quicUnprotect(pkt, h, k, largest) {
  const up = acr_quic__unprotectAny(pkt, h, k, largest);
  if (((up === null) ||
    al_truthy(acr_quic__reservedSet(acr_quic__qhdrLong(h), acr_quic__qpacketFirst(up))))) {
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
/** @param {string} pkt @param {AcrQuic__QHdr} h @param {AcrQuic__QKeys} k @param {bigint} largest @returns {(AcrQuic__QPacket | null)} */
function acr_quic__unprotectAny(pkt, h, k, largest) {
  const pnoff = acr_quic__qhdrPnoff(h);
  const end = acr_quic__qhdrEnd(h);
  const long = acr_quic__qhdrLong(h);
  if (((!al_truthy(acr_quic__keysOk(k))) || (al_wrap((pnoff + 20n)) > end) || (end > al_len(pkt)))) {
    return null;
  } else {
    const mask = acr_quic__hpMask(acr_quic__qkeysHp(k), al_sub(pkt, al_wrap((pnoff + 4n)), al_wrap((pnoff + 20n))));
    const b0 = (al_at(pkt, 0n) ^ (al_at(mask, 0n) & (al_truthy(long) ? 15n : 31n)));
    const pnlen = al_wrap(((b0 & 3n) + 1n));
    const pnraw = acr_quic__xorBytes(al_sub(pkt, pnoff, al_wrap((pnoff + pnlen))), al_sub(mask, 1n, al_wrap((1n + pnlen))));
    const pn = acr_quic__quicPnDecode(largest, acr_quic__beInt(pnraw, 0n, al_len(pnraw), 0n), al_wrap((8n * pnlen)));
    if (((!al_truthy(long)) && ((b0 & 4n) === 4n))) {
      return null;
    } else {
      const hdr = (acr_quic__b1(b0) + al_sub(pkt, 1n, pnoff) + pnraw);
      const pt = tls.aeadDecrypt(
        acr_quic__qkeysKey(k),
        acr_quic__pnNonce(acr_quic__qkeysIv(k), pn),
        hdr,
        al_sub(pkt, al_wrap((pnoff + pnlen)), end)
      );
      if ((pt === null)) {
        return null;
      } else {
        return acr_quic__makeQpacket(pn, pt, b0);
      }
    }
  }
}

/**
 * Endpoint configuration: Ed25519 seed (server), server public key (server) or pinned key (client,
 * "" accepts any key that proves possession), ALPN, simulated loss (drop every Nth outbound 1-RTT
 * ack-eliciting packet, 0 = off), idle timeout, flow control windows and the peer stream limit.
 */
class AcrQuic__QuicConfig {
  constructor(seed, pub, alpn, dropEvery, idleMs, maxData, maxStreamData, maxStreams) {
    this.seed = seed;
    this.pub = pub;
    this.alpn = alpn;
    this.dropEvery = dropEvery;
    this.idleMs = idleMs;
    this.maxData = maxData;
    this.maxStreamData = maxStreamData;
    this.maxStreams = maxStreams;
    Object.freeze(this);
  }
}

/** Server Ed25519 identity: 32-byte private seed and raw public key. */
class AcrQuic__QuicIdentity {
  constructor(seed, pub) {
    this.seed = seed;
    this.pub = pub;
    Object.freeze(this);
  }
}

/**
 * Snapshot of connection state: state 0 handshake, 1 established, 2 closing, 3 draining/closed;
 * close codes are -1 until a CONNECTION_CLOSE is received (peer) or sent (local).
 */
class AcrQuic__QuicStats {
  constructor(state, cwnd, ssthresh, bif, sent, recv, lost, retx, dropped, srttUs, peerCode, localCode, streams) {
    this.state = state;
    this.cwnd = cwnd;
    this.ssthresh = ssthresh;
    this.bif = bif;
    this.sent = sent;
    this.recv = recv;
    this.lost = lost;
    this.retx = retx;
    this.dropped = dropped;
    this.srttUs = srttUs;
    this.peerCode = peerCode;
    this.localCode = localCode;
    this.streams = streams;
    Object.freeze(this);
  }
}

/** Mailbox protocol of the QUIC endpoint (listener) and connection actors. */
/** @typedef {{ _tag: "AcrQuic__QDgram", data: string, ip: string, port: bigint } | { _tag: "AcrQuic__QOpen", reply: Pid<AcrQuic__QReply>, tag: bigint, bidi: boolean } | { _tag: "AcrQuic__QSend", reply: Pid<AcrQuic__QReply>, tag: bigint, sid: bigint, data: string, fin: boolean } | { _tag: "AcrQuic__QRecv", reply: Pid<AcrQuic__QReply>, tag: bigint, sid: bigint, tmo: bigint } | { _tag: "AcrQuic__QReset", reply: Pid<AcrQuic__QReply>, tag: bigint, sid: bigint, code: bigint } | { _tag: "AcrQuic__QAcceptStream", reply: Pid<AcrQuic__QReply>, tag: bigint, tmo: bigint } | { _tag: "AcrQuic__QWaitReady", reply: Pid<AcrQuic__QReply>, tag: bigint, tmo: bigint } | { _tag: "AcrQuic__QClose", reply: Pid<AcrQuic__QReply>, tag: bigint, code: bigint, reason: string } | { _tag: "AcrQuic__QInfo", reply: Pid<AcrQuic__QReply>, tag: bigint } | { _tag: "AcrQuic__QConnUp", conn: Pid<AcrQuic__QMsg> } | { _tag: "AcrQuic__QConnDown", cids: readonly string[] } | { _tag: "AcrQuic__QAccept", reply: Pid<AcrQuic__QReply>, tag: bigint, tmo: bigint } | { _tag: "AcrQuic__QStop", reply: Pid<AcrQuic__QReply>, tag: bigint }} AcrQuic__QMsg */
/** @param {string} data @param {string} ip @param {bigint} port @returns {AcrQuic__QMsg} */
function AcrQuic__QDgram(data, ip, port) { return { _tag: "AcrQuic__QDgram", data, ip, port }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {boolean} bidi @returns {AcrQuic__QMsg} */
function AcrQuic__QOpen(reply, tag, bidi) { return { _tag: "AcrQuic__QOpen", reply, tag, bidi }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} sid @param {string} data @param {boolean} fin @returns {AcrQuic__QMsg} */
function AcrQuic__QSend(reply, tag, sid, data, fin) { return { _tag: "AcrQuic__QSend", reply, tag, sid, data, fin }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} sid @param {bigint} tmo @returns {AcrQuic__QMsg} */
function AcrQuic__QRecv(reply, tag, sid, tmo) { return { _tag: "AcrQuic__QRecv", reply, tag, sid, tmo }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} sid @param {bigint} code @returns {AcrQuic__QMsg} */
function AcrQuic__QReset(reply, tag, sid, code) { return { _tag: "AcrQuic__QReset", reply, tag, sid, code }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} tmo @returns {AcrQuic__QMsg} */
function AcrQuic__QAcceptStream(reply, tag, tmo) { return { _tag: "AcrQuic__QAcceptStream", reply, tag, tmo }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} tmo @returns {AcrQuic__QMsg} */
function AcrQuic__QWaitReady(reply, tag, tmo) { return { _tag: "AcrQuic__QWaitReady", reply, tag, tmo }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} code @param {string} reason @returns {AcrQuic__QMsg} */
function AcrQuic__QClose(reply, tag, code, reason) { return { _tag: "AcrQuic__QClose", reply, tag, code, reason }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @returns {AcrQuic__QMsg} */
function AcrQuic__QInfo(reply, tag) { return { _tag: "AcrQuic__QInfo", reply, tag }; }
/** @param {Pid<AcrQuic__QMsg>} conn @returns {AcrQuic__QMsg} */
function AcrQuic__QConnUp(conn) { return { _tag: "AcrQuic__QConnUp", conn }; }
/** @param {readonly string[]} cids @returns {AcrQuic__QMsg} */
function AcrQuic__QConnDown(cids) { return { _tag: "AcrQuic__QConnDown", cids }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @param {bigint} tmo @returns {AcrQuic__QMsg} */
function AcrQuic__QAccept(reply, tag, tmo) { return { _tag: "AcrQuic__QAccept", reply, tag, tmo }; }
/** @param {Pid<AcrQuic__QReply>} reply @param {bigint} tag @returns {AcrQuic__QMsg} */
function AcrQuic__QStop(reply, tag) { return { _tag: "AcrQuic__QStop", reply, tag }; }

/**
 * Replies to API callers, correlated by the caller's tag. QRData: ok nil means error/reset/closed,
 * ok t with empty data and fin nil means the receive timed out.
 */
/** @typedef {{ _tag: "AcrQuic__QRBool", tag: bigint, ok: boolean } | { _tag: "AcrQuic__QRInt", tag: bigint, v: bigint } | { _tag: "AcrQuic__QRData", tag: bigint, data: string, fin: boolean, ok: boolean } | { _tag: "AcrQuic__QRConn", tag: bigint, conn: (Pid<AcrQuic__QMsg> | null) } | { _tag: "AcrQuic__QRInfo", tag: bigint, info: AcrQuic__QuicStats }} AcrQuic__QReply */
/** @param {bigint} tag @param {boolean} ok @returns {AcrQuic__QReply} */
function AcrQuic__QRBool(tag, ok) { return { _tag: "AcrQuic__QRBool", tag, ok }; }
/** @param {bigint} tag @param {bigint} v @returns {AcrQuic__QReply} */
function AcrQuic__QRInt(tag, v) { return { _tag: "AcrQuic__QRInt", tag, v }; }
/** @param {bigint} tag @param {string} data @param {boolean} fin @param {boolean} ok @returns {AcrQuic__QReply} */
function AcrQuic__QRData(tag, data, fin, ok) { return { _tag: "AcrQuic__QRData", tag, data, fin, ok }; }
/** @param {bigint} tag @param {(Pid<AcrQuic__QMsg> | null)} conn @returns {AcrQuic__QReply} */
function AcrQuic__QRConn(tag, conn) { return { _tag: "AcrQuic__QRConn", tag, conn }; }
/** @param {bigint} tag @param {AcrQuic__QuicStats} info @returns {AcrQuic__QReply} */
function AcrQuic__QRInfo(tag, info) { return { _tag: "AcrQuic__QRInfo", tag, info }; }

/** Handle to a QUIC connection actor. */
class AcrQuic__QuicConn {
  constructor(pid, client) {
    this.pid = pid;
    this.client = client;
    Object.freeze(this);
  }
}

/** Handle to a QUIC listener (endpoint actor, bound port and UDP socket handle). */
class AcrQuic__QuicListener {
  constructor(pid, port, fd) {
    this.pid = pid;
    this.port = port;
    this.fd = fd;
    Object.freeze(this);
  }
}

/** Create a fresh server identity from the kernel CSPRNG. */
/** @caps !fs-ro @returns {AcrQuic__QuicIdentity} */
function acr_quic__quicNewIdentity() {
  const cert = tls.acrTlsSelfSignedCert();
  const pub = tls.acrTlsCertPubkey(head(cert));
  if ((pub === null)) {
    throw new Error("acr_quic: identity generation failed");
  } else {
    return acr_quic__makeQuicidentity(tail(cert), pub);
  }
}

/** Server configuration with defaults (30 s idle, 1 MiB connection / 256 KiB stream windows). */
/** @param {AcrQuic__QuicIdentity} id @param {string} alpn @returns {AcrQuic__QuicConfig} */
function acr_quic__quicServerConfig(id, alpn) {
  return acr_quic__makeQuicconfig(
    acr_quic__quicidentitySeed(id),
    acr_quic__quicidentityPub(id),
    alpn,
    0n,
    30000n,
    1048576n,
    262144n,
    100n
  );
}

/** Client configuration pinning the server Ed25519 key (pin "" accepts any authenticated key). */
/** @param {string} pin @param {string} alpn @returns {AcrQuic__QuicConfig} */
function acr_quic__quicClientConfig(pin, alpn) {
  return acr_quic__makeQuicconfig("", pin, alpn, 0n, 30000n, 1048576n, 262144n, 100n);
}

/** Enable deterministic simulated loss of every nth outbound 1-RTT ack-eliciting packet. */
/** @param {AcrQuic__QuicConfig} c @param {bigint} n @returns {AcrQuic__QuicConfig} */
function acr_quic__quicConfigWithDrop(c, n) {
  return acr_quic__quicconfigWithDropEvery(c, n);
}

/** Override the advertised connection and per-stream receive windows. */
/** @param {AcrQuic__QuicConfig} c @param {bigint} maxData @param {bigint} maxStreamData @returns {AcrQuic__QuicConfig} */
function acr_quic__quicConfigWithWindows(c, maxData, maxStreamData) {
  return acr_quic__quicconfigWithMaxStreamData(acr_quic__quicconfigWithMaxData(c, maxData), maxStreamData);
}

/** One sent ack-eliciting packet awaiting acknowledgement. */
class AcrQuic__QSent {
  constructor(pn, time, size, frames) {
    this.pn = pn;
    this.time = time;
    this.size = size;
    this.frames = frames;
    Object.freeze(this);
  }
}

/**
 * Out-of-order reassembly chunks of one CRYPTO or STREAM receive side, ordered by start offset: an AVL
 * tree whose nodes cache their height and chunk count (CkTip is the empty tree).
 */
/** @typedef {{ tag: "AcrQuic__CkTip" } | { tag: "AcrQuic__CkNode", l: AcrQuic__ChunkTree, k: bigint, v: string, r: AcrQuic__ChunkTree, h: bigint, n: bigint }} AcrQuic__ChunkTree */
/** @returns {AcrQuic__ChunkTree} */
function AcrQuic__CkTip() { return { tag: "AcrQuic__CkTip" }; }
/** @param {AcrQuic__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuic__ChunkTree} r @param {bigint} h @param {bigint} n @returns {AcrQuic__ChunkTree} */
function AcrQuic__CkNode(l, k, v, r, h, n) { return { tag: "AcrQuic__CkNode", l, k, v, r, h, n }; }

/**
 * In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
 * their height, packet count and latest send time (SnTip is the empty tree).
 */
/** @typedef {{ tag: "AcrQuic__SnTip" } | { tag: "AcrQuic__SnNode", l: AcrQuic__SentTree, p: AcrQuic__QSent, r: AcrQuic__SentTree, h: bigint, n: bigint, tmax: bigint }} AcrQuic__SentTree */
/** @returns {AcrQuic__SentTree} */
function AcrQuic__SnTip() { return { tag: "AcrQuic__SnTip" }; }
/** @param {AcrQuic__SentTree} l @param {AcrQuic__QSent} p @param {AcrQuic__SentTree} r @param {bigint} h @param {bigint} n @param {bigint} tmax @returns {AcrQuic__SentTree} */
function AcrQuic__SnNode(l, p, r, h, n, tmax) { return { tag: "AcrQuic__SnNode", l, p, r, h, n, tmax }; }

/**
 * One packet number space: numbering, received ranges and replay floor, sent packets, queued frames, CRYPTO
 * stream state (reassembly chunks, contiguous offset, unparsed handshake bytes) and keys.
 */
class AcrQuic__QSpace {
  constructor(nextPn, largestRx, rxRanges, rxFloor, ackPending, largestAcked, sent, pending, cryptoTx, cryptoRx, cryptoRxOff, cryptoBuf, tx, rx) {
    this.nextPn = nextPn;
    this.largestRx = largestRx;
    this.rxRanges = rxRanges;
    this.rxFloor = rxFloor;
    this.ackPending = ackPending;
    this.largestAcked = largestAcked;
    this.sent = sent;
    this.pending = pending;
    this.cryptoTx = cryptoTx;
    this.cryptoRx = cryptoRx;
    this.cryptoRxOff = cryptoRxOff;
    this.cryptoBuf = cryptoBuf;
    this.tx = tx;
    this.rx = rx;
    Object.freeze(this);
  }
}

/**
 * One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
 * (reversed), final size, highest offset, advertised limit, bytes read and reset code.
 */
class AcrQuic__QStream {
  constructor(id, txBuf, txOff, txFin, txFinSent, txMax, txReset, rxChunks, rxOff, rxReady, rxReadyLen, rxFin, rxHigh, rxMax, rxRead, rxReset, finDelivered) {
    this.id = id;
    this.txBuf = txBuf;
    this.txOff = txOff;
    this.txFin = txFin;
    this.txFinSent = txFinSent;
    this.txMax = txMax;
    this.txReset = txReset;
    this.rxChunks = rxChunks;
    this.rxOff = rxOff;
    this.rxReady = rxReady;
    this.rxReadyLen = rxReadyLen;
    this.rxFin = rxFin;
    this.rxHigh = rxHigh;
    this.rxMax = rxMax;
    this.rxRead = rxRead;
    this.rxReset = rxReset;
    this.finDelivered = finDelivered;
    Object.freeze(this);
  }
}

/** RFC 9002 congestion and RTT state (nanoseconds). */
class AcrQuic__QCong {
  constructor(cwnd, ssthresh, bif, recovery, srtt, rttvar, latest, ptoCount, probes) {
    this.cwnd = cwnd;
    this.ssthresh = ssthresh;
    this.bif = bif;
    this.recovery = recovery;
    this.srtt = srtt;
    this.rttvar = rttvar;
    this.latest = latest;
    this.ptoCount = ptoCount;
    this.probes = probes;
    Object.freeze(this);
  }
}

/** Connection flow control and stream accounting. */
class AcrQuic__QFlow {
  constructor(peerMaxData, txData, rxMaxData, rxData, rxRead, peerSdBl, peerSdBr, peerSdUni, peerMaxBidi, peerMaxUni, nextBidi, nextUni, peerBidiCount, peerUniCount, ourMaxBidi, ourMaxUni, peerBidiClosed, peerUniClosed) {
    this.peerMaxData = peerMaxData;
    this.txData = txData;
    this.rxMaxData = rxMaxData;
    this.rxData = rxData;
    this.rxRead = rxRead;
    this.peerSdBl = peerSdBl;
    this.peerSdBr = peerSdBr;
    this.peerSdUni = peerSdUni;
    this.peerMaxBidi = peerMaxBidi;
    this.peerMaxUni = peerMaxUni;
    this.nextBidi = nextBidi;
    this.nextUni = nextUni;
    this.peerBidiCount = peerBidiCount;
    this.peerUniCount = peerUniCount;
    this.ourMaxBidi = ourMaxBidi;
    this.ourMaxUni = ourMaxUni;
    this.peerBidiClosed = peerBidiClosed;
    this.peerUniClosed = peerUniClosed;
    Object.freeze(this);
  }
}

/** Packet counters. */
class AcrQuic__QCnt {
  constructor(sent, recv, lost, retx, dropped, appElic) {
    this.sent = sent;
    this.recv = recv;
    this.lost = lost;
    this.retx = retx;
    this.dropped = dropped;
    this.appElic = appElic;
    Object.freeze(this);
  }
}

/** Handshake secrets and progress (client steps 0..5, server steps 10..12). */
class AcrQuic__QHs {
  constructor(priv, pub, random, transcript, hsSecret, cHs, sHs, peerKey, step) {
    this.priv = priv;
    this.pub = pub;
    this.random = random;
    this.transcript = transcript;
    this.hsSecret = hsSecret;
    this.cHs = cHs;
    this.sHs = sHs;
    this.peerKey = peerKey;
    this.step = step;
    Object.freeze(this);
  }
}

/** A blocked API call waiting for data, a peer stream or handshake completion. */
class AcrQuic__QPend {
  constructor(reply, tag, sid, deadline) {
    this.reply = reply;
    this.tag = tag;
    this.sid = sid;
    this.deadline = deadline;
    Object.freeze(this);
  }
}

/**
 * Complete connection actor state; born, rx-bytes, tx-bytes and validated drive the server
 * handshake timeout and the RFC 9000 Section 8.1 anti-amplification limit, and path-resps counts
 * queued PATH_RESPONSE frames so a PATH_CHALLENGE flood cannot grow the send queue.
 */
class AcrQuic__QConn {
  constructor(client, fd, ip, port, dcid, scid, odcid, cfg, state, sp0, sp1, sp2, streams, sendq, newStreams, flow, cc, cnt, hs, reads, accepts, readys, endpoint, early, lastRx, errCode, errReason, peerCode, localCode, closeReq, closeCode, closeReason, closeDgram, closeResends, closeDue, linger, discard, announced, born, rxBytes, txBytes, validated, pathResps) {
    this.client = client;
    this.fd = fd;
    this.ip = ip;
    this.port = port;
    this.dcid = dcid;
    this.scid = scid;
    this.odcid = odcid;
    this.cfg = cfg;
    this.state = state;
    this.sp0 = sp0;
    this.sp1 = sp1;
    this.sp2 = sp2;
    this.streams = streams;
    this.sendq = sendq;
    this.newStreams = newStreams;
    this.flow = flow;
    this.cc = cc;
    this.cnt = cnt;
    this.hs = hs;
    this.reads = reads;
    this.accepts = accepts;
    this.readys = readys;
    this.endpoint = endpoint;
    this.early = early;
    this.lastRx = lastRx;
    this.errCode = errCode;
    this.errReason = errReason;
    this.peerCode = peerCode;
    this.localCode = localCode;
    this.closeReq = closeReq;
    this.closeCode = closeCode;
    this.closeReason = closeReason;
    this.closeDgram = closeDgram;
    this.closeResends = closeResends;
    this.closeDue = closeDue;
    this.linger = linger;
    this.discard = discard;
    this.announced = announced;
    this.born = born;
    this.rxBytes = rxBytes;
    this.txBytes = txBytes;
    this.validated = validated;
    this.pathResps = pathResps;
    Object.freeze(this);
  }
}

/** Fresh packet number space with the given keys. */
// local
/** @param {AcrQuic__QKeys} tx @param {AcrQuic__QKeys} rx @returns {AcrQuic__QSpace} */
function acr_quic__newSpace(tx, rx) {
  return acr_quic__makeQspace(
    0n,
    -1n,
    null,
    0n,
    null,
    -1n,
    AcrQuic__SnTip(),
    null,
    0n,
    AcrQuic__CkTip(),
    0n,
    "",
    tx,
    rx
  );
}

/** Fresh stream with the given send and receive limits. */
// local
/** @param {bigint} sid @param {bigint} txMax @param {bigint} rxMax @returns {AcrQuic__QStream} */
function acr_quic__newStream(sid, txMax, rxMax) {
  return acr_quic__makeQstream(
    sid,
    "",
    0n,
    null,
    null,
    txMax,
    null,
    AcrQuic__CkTip(),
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
/** @param {string} seed @param {string} label @returns {string} */
function acr_quic__seedBytes(seed, label) {
  return hmacSha256(seed, label);
}

/** 32-byte seed from three kernel CSPRNG UUIDs. */
// local
/** @caps !fs-ro @returns {string} */
function acr_quic__randomSeed() {
  return sha256((readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid")));
}

/** Build connection state; Initial keys come from the client's original DCID. */
// local
/** @param {boolean} client @param {bigint} fd @param {string} ip @param {bigint} port @param {string} dcid @param {string} scid @param {string} odcid @param {AcrQuic__QuicConfig} cfg @param {string} seed @param {bigint} now @param {(Pid<AcrQuic__QMsg> | null)} endpoint @returns {AcrQuic__QConn} */
function acr_quic__newConn(client, fd, ip, port, dcid, scid, odcid, cfg, seed, now, endpoint) {
  const secs = acr_quic__quicInitialSecrets(odcid);
  const ck = acr_quic__quicDeriveKeys(head(secs));
  const sk = acr_quic__quicDeriveKeys(tail(secs));
  const priv = acr_quic__seedBytes(seed, "x25519");
  const ms = acr_quic__quicconfigMaxStreams(cfg);
  const flow = acr_quic__makeQflow(
    0n,
    0n,
    acr_quic__quicconfigMaxData(cfg),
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
  const hs = acr_quic__makeQhs(
    priv,
    tls.x25519Base(priv),
    acr_quic__seedBytes(seed, "random"),
    "",
    "",
    "",
    "",
    "",
    (al_truthy(client) ? 0n : 10n)
  );
  return acr_quic__makeQconn(
    client,
    fd,
    ip,
    port,
    dcid,
    scid,
    odcid,
    cfg,
    0n,
    (al_truthy(client) ? acr_quic__newSpace(ck, sk) : acr_quic__newSpace(sk, ck)),
    acr_quic__newSpace(acr_quic__noKeys(), acr_quic__noKeys()),
    acr_quic__newSpace(acr_quic__noKeys(), acr_quic__noKeys()),
    new Map(),
    null,
    null,
    flow,
    acr_quic__makeQcong(12000n, 1000000000000n, 0n, 0n, 333000000n, 166000000n, 0n, 0n, 0n),
    acr_quic__makeQcnt(0n, 0n, 0n, 0n, 0n, 0n),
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
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {AcrQuic__QSpace} */
function acr_quic__cspace(c, i) {
  if ((i === 0n)) {
    return acr_quic__qconnSp0(c);
  } else if ((i === 1n)) {
    return acr_quic__qconnSp1(c);
  } else {
    return acr_quic__qconnSp2(c);
  }
}

/** Replace space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QSpace} sp @returns {AcrQuic__QConn} */
function acr_quic__cset(c, i, sp) {
  if ((i === 0n)) {
    return acr_quic__qconnWithSp0(c, sp);
  } else if ((i === 1n)) {
    return acr_quic__qconnWithSp1(c, sp);
  } else {
    return acr_quic__qconnWithSp2(c, sp);
  }
}

/** Record the first fatal error; the connection step closes with this transport error code. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} code @param {string} reason @returns {AcrQuic__QConn} */
function acr_quic__fail(c, code, reason) {
  if ((acr_quic__qconnErrCode(c) >= 0n)) {
    return c;
  } else {
    return acr_quic__qconnWithErrReason(acr_quic__qconnWithErrCode(c, code), reason);
  }
}

/** True once the connection stopped processing packets. */
// local
/** @param {AcrQuic__QConn} c @returns {boolean} */
function acr_quic__connDone(c) {
  return (al_bool((acr_quic__qconnErrCode(c) >= 0n)) || al_bool((acr_quic__qconnState(c) >= 2n)));
}

/**
 * True when n more bytes may be sent: a server whose client address is not yet validated may send
 * at most three times the bytes it received (RFC 9000 Section 8.1).
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} n @returns {boolean} */
function acr_quic__ampOk(c, n) {
  return al_or(
    acr_quic__qconnValidated(c),
    () => al_bool((al_wrap((acr_quic__qconnTxBytes(c) + n)) <= al_wrap((3n * acr_quic__qconnRxBytes(c)))))
  );
}

/** Account n transmitted bytes against the anti-amplification budget. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} n @returns {AcrQuic__QConn} */
function acr_quic__addTx(c, n) {
  return acr_quic__qconnWithTxBytes(c, al_wrap((acr_quic__qconnTxBytes(c) + n)));
}

/**
 * Server handshake deadline: an unestablished server connection is dropped after 5 s (or the idle
 * timeout when shorter) so unauthenticated Initials cannot pin connection slots.
 */
// local
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__hsTimeoutNs(c) {
  return al_wrap((acr_quic__imin(5000n, acr_quic__quicconfigIdleMs(acr_quic__qconnCfg(c))) * 1000000n));
}

/** Append a control frame to space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QFrame} f @returns {AcrQuic__QConn} */
function acr_quic__queueFrame(c, i, f) {
  const sp = acr_quic__cspace(c, i);
  return acr_quic__cset(c, i, acr_quic__qspaceWithPending(sp, append(acr_quic__qspacePending(sp), [f])));
}

/** Split handshake bytes into CRYPTO frames of at most 900 bytes. */
// local
/** @param {string} data @param {bigint} off @param {bigint} pos @param {readonly AcrQuic__QFrame[]} acc @returns {readonly AcrQuic__QFrame[]} */
function acr_quic__cryptoFrames(data, off, pos, acc) {
  if ((pos >= al_len(data))) {
    return reverse(acc);
  } else {
    const n = acr_quic__imin(900n, al_wrap((al_len(data) - pos)));
    return acr_quic__cryptoFrames(data, off, al_wrap((pos + n)), cons(AcrQuic__FCrypto(al_wrap((off + pos)), al_sub(data, pos, al_wrap((pos + n)))), acc));
  }
}

/** Queue handshake bytes on the CRYPTO stream of space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {string} data @returns {AcrQuic__QConn} */
function acr_quic__queueCrypto(c, i, data) {
  const sp = acr_quic__cspace(c, i);
  const fs = acr_quic__cryptoFrames(data, acr_quic__qspaceCryptoTx(sp), 0n, null);
  return acr_quic__cset(c, i, acr_quic__qspaceWithCryptoTx(
    acr_quic__qspaceWithPending(sp, append(acr_quic__qspacePending(sp), fs)),
    al_wrap((acr_quic__qspaceCryptoTx(sp) + al_len(data)))
  ));
}

/** Install traffic keys for space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QKeys} tx @param {AcrQuic__QKeys} rx @returns {AcrQuic__QConn} */
function acr_quic__installKeys(c, i, tx, rx) {
  return acr_quic__cset(c, i, acr_quic__qspaceWithRx(acr_quic__qspaceWithTx(acr_quic__cspace(c, i), tx), rx));
}

/** Sum the in-flight bytes of sent packets. */
// local
/** @param {readonly AcrQuic__QSent[]} ps @param {bigint} acc @returns {bigint} */
function acr_quic__sentBytes(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic__sentBytes(tail(ps), al_wrap((acc + acr_quic__qsentSize(head(ps)))));
  }
}

/** Discard space i (RFC 9001 Section 4.9): drop keys, queued frames and in-flight accounting. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {AcrQuic__QConn} */
function acr_quic__discardSpace(c, i) {
  const sp = acr_quic__cspace(c, i);
  const sent = acr_quic__qspaceSent(sp);
  const cc = acr_quic__qconnCc(c);
  const freed = acr_quic__sentBytes(acr_quic__snAll(sent, null), 0n);
  return acr_quic__qconnWithCc(
    acr_quic__cset(c, i, acr_quic__qspaceWithAckPending(
      acr_quic__qspaceWithPending(
        acr_quic__qspaceWithSent(
          acr_quic__qspaceWithRx(acr_quic__qspaceWithTx(sp, acr_quic__noKeys()), acr_quic__noKeys()),
          AcrQuic__SnTip()
        ),
        null
      ),
      null
    )),
    acr_quic__qcongWithBif(cc, acr_quic__imax(0n, al_wrap((acr_quic__qcongBif(cc) - freed))))
  );
}

/** Keep at most n leading ranges. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} n @param {readonly [bigint, bigint][]} acc @returns {readonly [bigint, bigint][]} */
function acr_quic__takeRanges(rs, n, acc) {
  if (((rs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return acr_quic__takeRanges(tail(rs), al_wrap((n - 1n)), cons(head(rs), acc));
  }
}

/** Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @param {readonly [bigint, bigint][]} prefix @returns {readonly [bigint, bigint][]} */
function acr_quic__rangesAddLoop(rs, pn, prefix) {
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
      return acr_quic__rangesAddLoop(tail(rs), pn, cons(head(rs), prefix));
    }
  }
}

/** Ranges after the first n (the ones take-ranges drops). */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} n @returns {readonly [bigint, bigint][]} */
function acr_quic__dropRanges(rs, n) {
  if (((rs === null) || (n <= 0n))) {
    return rs;
  } else {
    return acr_quic__dropRanges(tail(rs), al_wrap((n - 1n)));
  }
}

/**
 * Record pn in the received ranges (keeping the 32 most recent) and raise the replay floor past every
 * evicted range so an evicted packet can never be processed again; returns (ranges . floor).
 */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} floor @param {bigint} pn @returns {[readonly [bigint, bigint][], bigint]} */
function acr_quic__quicPnWindowAdd(rs, floor, pn) {
  const all = acr_quic__rangesAddLoop(rs, pn, null);
  const gone = acr_quic__dropRanges(all, 32n);
  return cons(
    acr_quic__takeRanges(all, 32n, null),
    ((gone === null) ? floor : acr_quic__imax(floor, al_wrap((head(head(gone)) + 1n))))
  );
}

/** True when pn must be ignored: already received or below the replay floor (RFC 9000 Section 12.3). */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} floor @param {bigint} pn @returns {boolean} */
function acr_quic__quicPnWindowDup(rs, floor, pn) {
  return ((pn < floor) ? true : acr_quic__rangesHas(rs, pn));
}

/** True when pn was already received (duplicate suppression). */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @returns {boolean} */
function acr_quic__rangesHas(rs, pn) {
  if ((rs === null)) {
    return null;
  } else if (((pn <= head(head(rs))) && (pn >= tail(head(rs))))) {
    return true;
  } else {
    return acr_quic__rangesHas(tail(rs), pn);
  }
}

/** True when pn lies in one of the acknowledged ranges. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @returns {boolean} */
function acr_quic__inRanges(rs, pn) {
  return acr_quic__rangesHas(rs, pn);
}

/**
 * Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
 * newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
 */
class AcrQuic__RxIns {
  constructor(chunks, off, data, ok) {
    this.chunks = chunks;
    this.off = off;
    this.data = data;
    this.ok = ok;
    Object.freeze(this);
  }
}

/**
 * Most out-of-order chunks buffered per stream (legitimate 1000-byte framing of a 256 KiB window
 * needs about 262).
 */
// local
/** @returns {bigint} */
function acr_quic__streamChunkCap() {
  return 1024n;
}

/**
 * Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
 * frames needs about 73).
 */
// local
/** @returns {bigint} */
function acr_quic__cryptoChunkCap() {
  return 256n;
}

/** Height of a chunk tree (0 when empty). */
// local
/** @param {AcrQuic__ChunkTree} ck @returns {bigint} */
function acr_quic__ckHeight(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const h = __xar_m.h;
    return h;
  }
  return 0n;
}

/** Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1). */
// local
/** @param {AcrQuic__ChunkTree} ck @returns {bigint} */
function acr_quic__ckCount(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const n = __xar_m.n;
    return n;
  }
  return 0n;
}

/** Node over two subtrees with its cached height and chunk count. */
// local
/** @param {AcrQuic__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuic__ChunkTree} r @returns {AcrQuic__ChunkTree} */
function acr_quic__ckNode(l, k, v, r) {
  return AcrQuic__CkNode(
    l,
    k,
    v,
    r,
    al_wrap((1n + acr_quic__imax(acr_quic__ckHeight(l), acr_quic__ckHeight(r)))),
    al_wrap((1n + al_wrap((acr_quic__ckCount(l) + acr_quic__ckCount(r)))))
  );
}

/** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
// local
/** @param {AcrQuic__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuic__ChunkTree} r @returns {AcrQuic__ChunkTree} */
function acr_quic__ckBalance(l, k, v, r) {
  const hl = acr_quic__ckHeight(l);
  const hr = acr_quic__ckHeight(r);
  if ((hl > al_wrap((hr + 1n)))) {
    const __xar_m = l;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
      const ll = __xar_m.l;
      const lk = __xar_m.k;
      const lv = __xar_m.v;
      const lr = __xar_m.r;
      if ((acr_quic__ckHeight(ll) >= acr_quic__ckHeight(lr))) {
        return acr_quic__ckNode(ll, lk, lv, acr_quic__ckNode(lr, k, v, r));
      } else {
        const __xar_m_2 = lr;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuic__CkNode")) {
          const ml = __xar_m_2.l;
          const mk = __xar_m_2.k;
          const mv = __xar_m_2.v;
          const mr = __xar_m_2.r;
          return acr_quic__ckNode(acr_quic__ckNode(ll, lk, lv, ml), mk, mv, acr_quic__ckNode(mr, k, v, r));
        }
        return acr_quic__ckNode(l, k, v, r);
      }
    }
    return acr_quic__ckNode(l, k, v, r);
  } else if ((hr > al_wrap((hl + 1n)))) {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
      const rl = __xar_m.l;
      const rk = __xar_m.k;
      const rv = __xar_m.v;
      const rr = __xar_m.r;
      if ((acr_quic__ckHeight(rr) >= acr_quic__ckHeight(rl))) {
        return acr_quic__ckNode(acr_quic__ckNode(l, k, v, rl), rk, rv, rr);
      } else {
        const __xar_m_2 = rl;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuic__CkNode")) {
          const ml = __xar_m_2.l;
          const mk = __xar_m_2.k;
          const mv = __xar_m_2.v;
          const mr = __xar_m_2.r;
          return acr_quic__ckNode(acr_quic__ckNode(l, k, v, ml), mk, mv, acr_quic__ckNode(mr, rk, rv, rr));
        }
        return acr_quic__ckNode(l, k, v, r);
      }
    }
    return acr_quic__ckNode(l, k, v, r);
  } else {
    return acr_quic__ckNode(l, k, v, r);
  }
}

/** Insert the chunk v starting at k (replacing a chunk with an equal start). */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} k @param {string} v @returns {AcrQuic__ChunkTree} */
function acr_quic__ckPut(ck, k, v) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const k0 = __xar_m.k;
    const v0 = __xar_m.v;
    const r = __xar_m.r;
    if ((k < k0)) {
      return acr_quic__ckBalance(acr_quic__ckPut(l, k, v), k0, v0, r);
    } else if ((k > k0)) {
      return acr_quic__ckBalance(l, k0, v0, acr_quic__ckPut(r, k, v));
    } else {
      return acr_quic__ckNode(l, k, v, r);
    }
  }
  return acr_quic__ckNode(AcrQuic__CkTip(), k, v, AcrQuic__CkTip());
}

/** Lowest chunk as (start . data), or nil when the tree is empty. */
// local
/** @param {AcrQuic__ChunkTree} ck @returns {([bigint, string] | null)} */
function acr_quic__ckMin(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    if ((acr_quic__ckCount(l) === 0n)) {
      return cons(k, v);
    } else {
      return acr_quic__ckMin(l);
    }
  }
  return null;
}

/** Tree without its lowest chunk. */
// local
/** @param {AcrQuic__ChunkTree} ck @returns {AcrQuic__ChunkTree} */
function acr_quic__ckDropMin(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    if ((acr_quic__ckCount(l) === 0n)) {
      return r;
    } else {
      return acr_quic__ckBalance(acr_quic__ckDropMin(l), k, v, r);
    }
  }
  return ck;
}

/** Chunk with the greatest start at or below x as (start . data), else best. */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} x @param {([bigint, string] | null)} best @returns {([bigint, string] | null)} */
function acr_quic__ckFloor(ck, x, best) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    if ((k === x)) {
      return cons(k, v);
    } else if ((k < x)) {
      return acr_quic__ckFloor(r, x, cons(k, v));
    } else {
      return acr_quic__ckFloor(l, x, best);
    }
  }
  return best;
}

/** Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc. */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} lo @param {bigint} hi @param {readonly [bigint, string][]} acc @returns {readonly [bigint, string][]} */
function acr_quic__ckRange(ck, lo, hi, acc) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    const acc1 = ((al_wrap((k + 1n)) < hi) ? acr_quic__ckRange(r, lo, hi, acc) : acc);
    const acc2 = (((k >= lo) && (k < hi)) ? cons(cons(k, v), acc1) : acc1);
    if ((k > lo)) {
      return acr_quic__ckRange(l, lo, hi, acc2);
    } else {
      return acc2;
    }
  }
  return acc;
}

/** Total bytes buffered in a chunk tree. */
// local
/** @param {AcrQuic__ChunkTree} ck @returns {bigint} */
function acr_quic__ckBytes(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__CkNode")) {
    const l = __xar_m.l;
    const v = __xar_m.v;
    const r = __xar_m.r;
    return al_wrap((al_len(v) + al_wrap((acr_quic__ckBytes(l) + acr_quic__ckBytes(r)))));
  }
  return 0n;
}

/**
 * Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
 * uncovered from a onward, prepended to acc.
 */
// local
/** @param {string} d @param {bigint} off @param {bigint} end @param {bigint} a @param {readonly [bigint, string][]} cs @param {readonly [bigint, string][]} acc @returns {readonly [bigint, string][]} */
function acr_quic__gapPieces(d, off, end, a, cs, acc) {
  if ((cs === null)) {
    if ((a < end)) {
      return cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((end - off)))), acc);
    } else {
      return acc;
    }
  } else {
    const k = head(head(cs));
    const acc1 = ((a < k) ? cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((k - off)))), acc) : acc);
    return acr_quic__gapPieces(d, off, end, acr_quic__imax(a, al_wrap((k + al_len(tail(head(cs)))))), tail(cs), acc1);
  }
}

/**
 * Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
 * chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
 */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} off @param {string} d @returns {readonly [bigint, string][]} */
function acr_quic__uncoveredPieces(ck, off, d) {
  const end = al_wrap((off + al_len(d)));
  const p = acr_quic__ckFloor(ck, off, null);
  const a = ((p === null) ? off : acr_quic__imax(off, al_wrap((head(p) + al_len(tail(p))))));
  return acr_quic__gapPieces(d, off, end, a, acr_quic__ckRange(ck, al_wrap((off + 1n)), end, null), null);
}

/** Store disjoint pieces in the chunk tree. */
// local
/** @param {AcrQuic__ChunkTree} ck @param {readonly [bigint, string][]} ps @returns {AcrQuic__ChunkTree} */
function acr_quic__putPieces(ck, ps) {
  if ((ps === null)) {
    return ck;
  } else {
    return acr_quic__putPieces(acr_quic__ckPut(ck, head(head(ps)), tail(head(ps))), tail(ps));
  }
}

/**
 * Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
 * (chunks . tail) where tail is the part of the one chunk that may straddle end.
 */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} end @param {string} tail_2 @returns {[AcrQuic__ChunkTree, string]} */
function acr_quic__absorb(ck, end, tail_2) {
  const m = acr_quic__ckMin(ck);
  if ((m === null)) {
    return cons(ck, tail_2);
  } else {
    const k = head(m);
    const x = tail(m);
    if ((k >= end)) {
      return cons(ck, tail_2);
    } else {
      return acr_quic__absorb(acr_quic__ckDropMin(ck), end, ((al_wrap((k + al_len(x))) > end) ? al_sub(x, al_wrap((end - k)), al_len(x)) : tail_2));
    }
  }
}

/** Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo). */
// local
/** @param {AcrQuic__ChunkTree} ck @param {bigint} rxo @param {readonly string[]} acc @returns {AcrQuic__RxIns} */
function acr_quic__reasmDrain(ck, rxo, acc) {
  const m = acr_quic__ckMin(ck);
  if ((m === null)) {
    return acr_quic__makeRxins(ck, rxo, reverse(acc), true);
  } else if ((!(head(m) === rxo))) {
    return acr_quic__makeRxins(ck, rxo, reverse(acc), true);
  } else {
    return acr_quic__reasmDrain(acr_quic__ckDropMin(ck), al_wrap((rxo + al_len(tail(m)))), cons(tail(m), acc));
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
/** @param {AcrQuic__ChunkTree} chunks @param {bigint} rxo @param {bigint} off @param {string} d @param {bigint} cap @returns {AcrQuic__RxIns} */
function acr_quic__reasmInsert(chunks, rxo, off, d, cap) {
  const end = al_wrap((off + al_len(d)));
  if (((al_len(d) === 0n) || (end <= rxo))) {
    return acr_quic__makeRxins(chunks, rxo, null, true);
  } else if ((off <= rxo)) {
    const head_2 = al_sub(d, al_wrap((rxo - off)), al_len(d));
    const ab = acr_quic__absorb(chunks, end, "");
    const first = ((al_len(tail(ab)) === 0n) ? [head_2] : [tail(ab), head_2]);
    return acr_quic__reasmDrain(head(ab), al_wrap((end + al_len(tail(ab)))), first);
  } else {
    const ps = acr_quic__uncoveredPieces(chunks, off, d);
    if ((ps === null)) {
      return acr_quic__makeRxins(chunks, rxo, null, true);
    } else if ((al_wrap((acr_quic__ckCount(chunks) + al_len(ps))) > cap)) {
      return acr_quic__makeRxins(chunks, rxo, null, null);
    } else {
      return acr_quic__makeRxins(acr_quic__putPieces(chunks, ps), rxo, null, true);
    }
  }
}

/** Total length of byte chunks. */
// local
/** @param {readonly string[]} xs @param {bigint} acc @returns {bigint} */
function acr_quic__chunksLen(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_quic__chunksLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
  }
}

/** Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue). */
// local
/** @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function acr_quic__revOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_quic__revOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Encode one integer transport parameter. */
// local
/** @param {bigint} id @param {bigint} v @returns {string} */
function acr_quic__tpInt(id, v) {
  const e = acr_quic__vlq(v);
  return (acr_quic__vlq(id) + acr_quic__vlq(al_len(e)) + e);
}

/** Encode one byte-string transport parameter. */
// local
/** @param {bigint} id @param {string} b @returns {string} */
function acr_quic__tpBytes(id, b) {
  return (acr_quic__vlq(id) + acr_quic__vlq(al_len(b)) + b);
}

/** Our transport parameters (the server also echoes original_destination_connection_id). */
// local
/** @param {AcrQuic__QConn} c @returns {string} */
function acr_quic__encodeTp(c) {
  const cfg = acr_quic__qconnCfg(c);
  const msd = acr_quic__quicconfigMaxStreamData(cfg);
  const ms = acr_quic__quicconfigMaxStreams(cfg);
  return ((al_truthy(acr_quic__qconnClient(c)) ? "" : acr_quic__tpBytes(0n, acr_quic__qconnOdcid(c))) + acr_quic__tpInt(1n, acr_quic__quicconfigIdleMs(cfg)) + acr_quic__tpInt(3n, 1452n) + acr_quic__tpInt(4n, acr_quic__quicconfigMaxData(cfg)) + acr_quic__tpInt(5n, msd) + acr_quic__tpInt(6n, msd) + acr_quic__tpInt(7n, msd) + acr_quic__tpInt(8n, ms) + acr_quic__tpInt(9n, ms) + acr_quic__tpInt(11n, 5n) + acr_quic__tpBytes(15n, acr_quic__qconnScid(c)));
}

/** Decode transport parameters into id -> raw value, rejecting duplicates and truncation. */
// local
/** @param {string} s @param {bigint} off @param {ReadonlyMap<bigint, string>} acc @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_quic__decodeTp(s, off, acc) {
  if ((off >= al_len(s))) {
    return acc;
  } else if ((!(al_truthy(acr_quic__vlqOk(s, off, al_len(s)))))) {
    return null;
  } else {
    const id = acr_quic__vlqAt(s, off);
    const rs = acr_quic__decLenbytes(s, al_wrap((off + acr_quic__vlqSizeAt(s, off))), al_len(s));
    if (((rs === null) || acc.has(id))) {
      return null;
    } else {
      return acr_quic__decodeTp(s, tail(rs), mapPut(acc, id, head(rs)));
    }
  }
}

/** Integer transport parameter id, dflt when absent, or -1 when malformed. */
// local
/** @param {ReadonlyMap<bigint, string>} m @param {bigint} id @param {bigint} dflt @returns {bigint} */
function acr_quic__tpGet(m, id, dflt) {
  if ((!m.has(id))) {
    return dflt;
  } else {
    const raw = m.get(id);
    const r = acr_quic__quicVlqDecode(raw, 0n);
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
/** @param {ReadonlyMap<bigint, string>} m @param {bigint} id @param {bigint} dflt @returns {bigint} */
function acr_quic__tpStreamCount(m, id, dflt) {
  if ((!m.has(id))) {
    return dflt;
  } else {
    const raw = m.get(id);
    const r = acr_quic__streamCountAt(raw, 0n, al_len(raw));
    if (((!(r === null)) && (tail(r) === al_len(raw)))) {
      return acr_quic__imin(head(r), acr_quic__maxStreamCount());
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
/** @param {AcrQuic__QConn} c @param {ReadonlyMap<bigint, string>} m @returns {AcrQuic__QConn} */
function acr_quic__applyPeerTp(c, m) {
  const fl = acr_quic__qconnFlow(c);
  const idle = acr_quic__tpGet(m, 1n, 0n);
  const udp = acr_quic__tpGet(m, 3n, 65527n);
  const md = acr_quic__tpGet(m, 4n, 0n);
  const bl = acr_quic__tpGet(m, 5n, 0n);
  const br = acr_quic__tpGet(m, 6n, 0n);
  const uni = acr_quic__tpGet(m, 7n, 0n);
  const mb = acr_quic__tpStreamCount(m, 8n, 0n);
  const mu = acr_quic__tpStreamCount(m, 9n, 0n);
  const ade = acr_quic__tpGet(m, 10n, 3n);
  const mad = acr_quic__tpGet(m, 11n, 25n);
  const acl = acr_quic__tpGet(m, 14n, 2n);
  const migBad = (al_bool(m.has(12n)) && al_bool((!(al_len(m.get(12n)) === 0n))));
  const cidOk = (al_bool(m.has(15n)) && al_equal(m.get(15n), acr_quic__qconnDcid(c)));
  const odcidOk = (
    al_bool((!al_truthy(acr_quic__qconnClient(c)))) ||
    (al_bool(m.has(0n)) && al_equal(m.get(0n), acr_quic__qconnOdcid(c)))
  );
  const roleOk = (
    al_truthy(acr_quic__qconnClient(c))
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
    return acr_quic__fail(c, 8n, "transport parameter error");
  } else {
    return acr_quic__qconnWithFlow(
      c,
      acr_quic__qflowWithPeerMaxUni(
        acr_quic__qflowWithPeerMaxBidi(
          acr_quic__qflowWithPeerSdUni(
            acr_quic__qflowWithPeerSdBr(
              acr_quic__qflowWithPeerSdBl(acr_quic__qflowWithPeerMaxData(fl, md), bl),
              br
            ),
            uni
          ),
          mb
        ),
        mu
      )
    );
  }
}

/** Frame one handshake message as type, 24-bit length and body. */
// local
/** @param {bigint} mt @param {string} body @returns {string} */
function acr_quic__hsWrap(mt, body) {
  return (acr_quic__b1(mt) + acr_quic__be24(al_len(body)) + body);
}

/** TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash. */
// local
/** @param {string} shared @param {string} th @returns {readonly string[]} */
function acr_quic__hsSecrets(shared, th) {
  const z = acr_quic__zeros(32n);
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
/** @param {string} hs @param {string} th @returns {[string, string]} */
function acr_quic__apSecrets(hs, th) {
  const master = tls.hkdfExtract(tls.deriveSecret(hs, "derived", ""), acr_quic__zeros(32n));
  return cons(
    tls.hkdfExpandLabel(master, "c ap traffic", th, 32n),
    tls.hkdfExpandLabel(master, "s ap traffic", th, 32n)
  );
}

/** Finished verify_data: HMAC of the transcript hash under the finished key of base. */
// local
/** @param {string} base @param {string} th @returns {string} */
function acr_quic__finishedMac(base, th) {
  return hmacSha256(tls.hkdfExpandLabel(base, "finished", "", 32n), th);
}

/** TLS 1.3 CertificateVerify signed content for the server. */
// local
/** @param {string} th @returns {string} */
function acr_quic__cvContent(th) {
  return (acr_quic__repLoop(64n, " ", null) + "TLS 1.3, server CertificateVerify" + acr_quic__b1(0n) + th);
}

/** Encode ALPN as a one-byte length prefix and the protocol name. */
// local
/** @param {string} alpn @returns {string} */
function acr_quic__alpnBytes(alpn) {
  return (acr_quic__b1(al_len(alpn)) + alpn);
}

/** Start the client handshake by queueing the ClientHello in the Initial space. */
// local
/** @param {AcrQuic__QConn} c @returns {AcrQuic__QConn} */
function acr_quic__clientStart(c) {
  const hs = acr_quic__qconnHs(c);
  const ch = acr_quic__hsWrap(1n, (acr_quic__qhsRandom(hs) + acr_quic__qhsPub(hs) + acr_quic__alpnBytes(acr_quic__quicconfigAlpn(acr_quic__qconnCfg(c))) + acr_quic__encodeTp(c)));
  return acr_quic__queueCrypto(acr_quic__qconnWithHs(c, acr_quic__qhsWithTranscript(hs, ch)), 0n, ch);
}

/** Client: ServerHello -> X25519 secret, handshake keys. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__cliOnSh(c, body, raw) {
  if ((!(al_len(body) === 64n))) {
    return acr_quic__fail(c, 306n, "bad ServerHello");
  } else {
    const hs = acr_quic__qconnHs(c);
    const shared = tls.x25519Scalarmult(acr_quic__qhsPriv(hs), al_sub(body, 32n, 64n));
    if (al_equal(shared, acr_quic__zeros(32n))) {
      return acr_quic__fail(c, 303n, "degenerate X25519 share");
    } else {
      const tr = (acr_quic__qhsTranscript(hs) + raw);
      const sec = acr_quic__hsSecrets(shared, sha256(tr));
      const hs2 = acr_quic__qhsWithStep(
        acr_quic__qhsWithSHs(
          acr_quic__qhsWithCHs(
            acr_quic__qhsWithHsSecret(acr_quic__qhsWithTranscript(hs, tr), nth(0n, sec)),
            nth(1n, sec)
          ),
          nth(2n, sec)
        ),
        1n
      );
      return acr_quic__installKeys(acr_quic__qconnWithHs(c, hs2), 1n, acr_quic__quicDeriveKeys(nth(1n, sec)), acr_quic__quicDeriveKeys(nth(2n, sec)));
    }
  }
}

/** Client: EncryptedExtensions -> ALPN check and peer transport parameters. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__cliOnEe(c, body, raw) {
  if (((al_len(body) < 1n) || (al_wrap((1n + al_at(body, 0n))) > al_len(body)))) {
    return acr_quic__fail(c, 306n, "bad EncryptedExtensions");
  } else {
    const al = al_at(body, 0n);
    const alpn = al_sub(body, 1n, al_wrap((1n + al)));
    const tpm = acr_quic__decodeTp(body, al_wrap((1n + al)), new Map());
    const hs = acr_quic__qconnHs(c);
    if ((!(al_equal(alpn, acr_quic__quicconfigAlpn(acr_quic__qconnCfg(c)))))) {
      return acr_quic__fail(c, 376n, "ALPN mismatch");
    } else if ((tpm === null)) {
      return acr_quic__fail(c, 8n, "malformed transport parameters");
    } else {
      return acr_quic__qconnWithHs(
        acr_quic__applyPeerTp(c, tpm),
        acr_quic__qhsWithStep(acr_quic__qhsWithTranscript(hs, (acr_quic__qhsTranscript(hs) + raw)), 2n)
      );
    }
  }
}

/** Client: Certificate (raw Ed25519 key) -> pin check. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__cliOnCert(c, body, raw) {
  const pin = acr_quic__quicconfigPub(acr_quic__qconnCfg(c));
  const hs = acr_quic__qconnHs(c);
  if ((!(al_len(body) === 32n))) {
    return acr_quic__fail(c, 298n, "bad certificate");
  } else if (((al_len(pin) > 0n) && (!(al_equal(pin, body))))) {
    return acr_quic__fail(c, 298n, "server key does not match pin");
  } else {
    return acr_quic__qconnWithHs(
      c,
      acr_quic__qhsWithStep(
        acr_quic__qhsWithPeerKey(acr_quic__qhsWithTranscript(hs, (acr_quic__qhsTranscript(hs) + raw)), body),
        3n
      )
    );
  }
}

/** Client: CertificateVerify -> Ed25519 proof of possession over the transcript. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__cliOnCv(c, body, raw) {
  const hs = acr_quic__qconnHs(c);
  const th = sha256(acr_quic__qhsTranscript(hs));
  if (((!(al_len(body) === 64n)) ||
    (!(al_truthy(tls.ed25519Verify(acr_quic__qhsPeerKey(hs), acr_quic__cvContent(th), body)))))) {
    return acr_quic__fail(c, 307n, "CertificateVerify failed");
  } else {
    return acr_quic__qconnWithHs(
      c,
      acr_quic__qhsWithStep(acr_quic__qhsWithTranscript(hs, (acr_quic__qhsTranscript(hs) + raw)), 4n)
    );
  }
}

/** Client: server Finished -> 1-RTT keys, client Finished, Initial keys discarded after the flush. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__cliOnFin(c, body, raw) {
  const hs = acr_quic__qconnHs(c);
  const expect = acr_quic__finishedMac(acr_quic__qhsSHs(hs), sha256(acr_quic__qhsTranscript(hs)));
  if ((!(al_truthy(acr_quic__ctEq(body, expect))))) {
    return acr_quic__fail(c, 307n, "server Finished mismatch");
  } else {
    const tr = (acr_quic__qhsTranscript(hs) + raw);
    const th = sha256(tr);
    const aps = acr_quic__apSecrets(acr_quic__qhsHsSecret(hs), th);
    const cfin = acr_quic__hsWrap(20n, acr_quic__finishedMac(acr_quic__qhsCHs(hs), th));
    const c1 = acr_quic__queueCrypto(acr_quic__qconnWithHs(c, acr_quic__qhsWithStep(acr_quic__qhsWithTranscript(hs, tr), 5n)), 1n, cfin);
    const c2 = acr_quic__installKeys(c1, 2n, acr_quic__quicDeriveKeys(head(aps)), acr_quic__quicDeriveKeys(tail(aps)));
    return acr_quic__qconnWithDiscard(acr_quic__qconnWithState(c2, 1n), (acr_quic__qconnDiscard(c2) | 1n));
  }
}

/** Server: ClientHello -> ServerHello, full server flight, handshake and 1-RTT keys. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__srvOnCh(c, body, raw) {
  if (((al_len(body) < 65n) || (al_wrap((65n + al_at(body, 64n))) > al_len(body)))) {
    return acr_quic__fail(c, 306n, "bad ClientHello");
  } else {
    const al = al_at(body, 64n);
    const alpn = al_sub(body, 65n, al_wrap((65n + al)));
    const tpm = acr_quic__decodeTp(body, al_wrap((65n + al)), new Map());
    const cfg = acr_quic__qconnCfg(c);
    const hs = acr_quic__qconnHs(c);
    const shared = tls.x25519Scalarmult(acr_quic__qhsPriv(hs), al_sub(body, 32n, 64n));
    if ((!(al_equal(alpn, acr_quic__quicconfigAlpn(cfg))))) {
      return acr_quic__fail(c, 376n, "ALPN mismatch");
    } else if ((tpm === null)) {
      return acr_quic__fail(c, 8n, "malformed transport parameters");
    } else if (al_equal(shared, acr_quic__zeros(32n))) {
      return acr_quic__fail(c, 303n, "degenerate X25519 share");
    } else {
      return acr_quic__srvFlight(acr_quic__applyPeerTp(c, tpm), hs, shared, alpn, raw);
    }
  }
}

/**
 * Server flight after a valid ClientHello: ServerHello, EncryptedExtensions, Certificate,
 * CertificateVerify and Finished with handshake and 1-RTT keys. A connection that already failed
 * (rejected transport parameters) is returned untouched so its close goes out in the Initial space.
 */
// local
/** @param {AcrQuic__QConn} c0 @param {AcrQuic__QHs} hs @param {string} shared @param {string} alpn @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__srvFlight(c0, hs, shared, alpn, raw) {
  if (al_truthy(acr_quic__connDone(c0))) {
    return c0;
  } else {
    const cfg = acr_quic__qconnCfg(c0);
    const sh = acr_quic__hsWrap(2n, (acr_quic__qhsRandom(hs) + acr_quic__qhsPub(hs)));
    const tr1 = (raw + sh);
    const sec = acr_quic__hsSecrets(shared, sha256(tr1));
    const ee = acr_quic__hsWrap(8n, (acr_quic__alpnBytes(alpn) + acr_quic__encodeTp(c0)));
    const cert = acr_quic__hsWrap(11n, acr_quic__quicconfigPub(cfg));
    const tr2 = (tr1 + ee + cert);
    const cv = acr_quic__hsWrap(15n, tls.ed25519Sign(acr_quic__quicconfigSeed(cfg), acr_quic__cvContent(sha256(tr2))));
    const tr3 = (tr2 + cv);
    const sfin = acr_quic__hsWrap(20n, acr_quic__finishedMac(nth(2n, sec), sha256(tr3)));
    const tr4 = (tr3 + sfin);
    const aps = acr_quic__apSecrets(nth(0n, sec), sha256(tr4));
    const hs2 = acr_quic__qhsWithStep(
      acr_quic__qhsWithSHs(
        acr_quic__qhsWithCHs(
          acr_quic__qhsWithHsSecret(acr_quic__qhsWithTranscript(hs, tr4), nth(0n, sec)),
          nth(1n, sec)
        ),
        nth(2n, sec)
      ),
      11n
    );
    const c1 = acr_quic__queueCrypto(acr_quic__qconnWithHs(c0, hs2), 0n, sh);
    const c2 = acr_quic__installKeys(c1, 1n, acr_quic__quicDeriveKeys(nth(2n, sec)), acr_quic__quicDeriveKeys(nth(1n, sec)));
    const c3 = acr_quic__queueCrypto(c2, 1n, (ee + cert + cv + sfin));
    return acr_quic__installKeys(c3, 2n, acr_quic__quicDeriveKeys(tail(aps)), acr_quic__quicDeriveKeys(head(aps)));
  }
}

/** Server: client Finished -> established; HANDSHAKE_DONE queued, Handshake keys discarded after the flush. */
// local
/** @param {AcrQuic__QConn} c @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__srvOnFin(c, body, raw) {
  const hs = acr_quic__qconnHs(c);
  const expect = acr_quic__finishedMac(acr_quic__qhsCHs(hs), sha256(acr_quic__qhsTranscript(hs)));
  if ((!(al_truthy(acr_quic__ctEq(body, expect))))) {
    return acr_quic__fail(c, 307n, "client Finished mismatch");
  } else {
    const c1 = acr_quic__queueFrame(acr_quic__qconnWithHs(c, acr_quic__qhsWithStep(hs, 12n)), 2n, AcrQuic__FHandshakeDone());
    return acr_quic__qconnWithDiscard(acr_quic__qconnWithState(c1, 1n), (acr_quic__qconnDiscard(c1) | 2n));
  }
}

/** Dispatch one complete handshake message by role, space and expected step. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {bigint} mt @param {string} body @param {string} raw @returns {AcrQuic__QConn} */
function acr_quic__hsMsg(c, i, mt, body, raw) {
  const step = acr_quic__qhsStep(acr_quic__qconnHs(c));
  const cl = acr_quic__qconnClient(c);
  if ((al_truthy(cl) && (i === 0n) && (mt === 2n) && (step === 0n))) {
    return acr_quic__cliOnSh(c, body, raw);
  } else if ((al_truthy(cl) && (i === 1n) && (mt === 8n) && (step === 1n))) {
    return acr_quic__cliOnEe(c, body, raw);
  } else if ((al_truthy(cl) && (i === 1n) && (mt === 11n) && (step === 2n))) {
    return acr_quic__cliOnCert(c, body, raw);
  } else if ((al_truthy(cl) && (i === 1n) && (mt === 15n) && (step === 3n))) {
    return acr_quic__cliOnCv(c, body, raw);
  } else if ((al_truthy(cl) && (i === 1n) && (mt === 20n) && (step === 4n))) {
    return acr_quic__cliOnFin(c, body, raw);
  } else if (((!al_truthy(cl)) && (i === 0n) && (mt === 1n) && (step === 10n))) {
    return acr_quic__srvOnCh(c, body, raw);
  } else if (((!al_truthy(cl)) && (i === 1n) && (mt === 20n) && (step === 11n))) {
    return acr_quic__srvOnFin(c, body, raw);
  } else {
    return acr_quic__fail(c, 266n, "unexpected handshake message");
  }
}

/** Parse and dispatch every complete handshake message buffered in space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {AcrQuic__QConn} */
function acr_quic__hsDrive(c, i) {
  const sp = acr_quic__cspace(c, i);
  const buf = acr_quic__qspaceCryptoBuf(sp);
  if (((al_len(buf) < 4n) || al_truthy(acr_quic__connDone(c)))) {
    return c;
  } else {
    const mlen = acr_quic__rd24(buf, 1n);
    if ((mlen > 16384n)) {
      return acr_quic__fail(c, 306n, "handshake message too large");
    } else if ((al_wrap((4n + mlen)) > al_len(buf))) {
      return c;
    } else {
      const raw = al_sub(buf, 0n, al_wrap((4n + mlen)));
      const c1 = acr_quic__cset(c, i, acr_quic__qspaceWithCryptoBuf(sp, al_sub(buf, al_wrap((4n + mlen)), al_len(buf))));
      return acr_quic__hsDrive(acr_quic__hsMsg(c1, i, al_at(raw, 0n), al_sub(raw, 4n, al_len(raw)), raw), i);
    }
  }
}

/** Reassemble CRYPTO data in space i and run the handshake on any newly contiguous bytes. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {bigint} off @param {string} d @returns {AcrQuic__QConn} */
function acr_quic__onCrypto(c, i, off, d) {
  const sp = acr_quic__cspace(c, i);
  const rxo = acr_quic__qspaceCryptoRxOff(sp);
  if ((off < 0n)) {
    return acr_quic__fail(c, 7n, "negative CRYPTO offset");
  } else if ((off > al_wrap((al_wrap((rxo + 65536n)) - al_len(d))))) {
    return acr_quic__fail(c, 13n, "CRYPTO buffer exceeded");
  } else if ((off <= al_wrap((rxo - al_len(d))))) {
    return c;
  } else {
    const ins = acr_quic__reasmInsert(acr_quic__qspaceCryptoRx(sp), rxo, off, d, acr_quic__cryptoChunkCap());
    if ((!al_truthy(acr_quic__rxinsOk(ins)))) {
      return acr_quic__fail(c, 13n, "too many CRYPTO fragments");
    } else {
      const sp2 = acr_quic__qspaceWithCryptoBuf(
        acr_quic__qspaceWithCryptoRxOff(
          acr_quic__qspaceWithCryptoRx(sp, acr_quic__rxinsChunks(ins)),
          acr_quic__rxinsOff(ins)
        ),
        bytesConcat(cons(acr_quic__qspaceCryptoBuf(sp), acr_quic__rxinsData(ins)))
      );
      return acr_quic__hsDrive(acr_quic__cset(c, i, sp2), i);
    }
  }
}

/** Height of a sent-packet tree (0 when empty). */
// local
/** @param {AcrQuic__SentTree} st @returns {bigint} */
function acr_quic__snHeight(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const h = __xar_m.h;
    return h;
  }
  return 0n;
}

/** Number of in-flight packets in a sent-packet tree, cached in every node. */
// local
/** @param {AcrQuic__SentTree} st @returns {bigint} */
function acr_quic__snCount(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const n = __xar_m.n;
    return n;
  }
  return 0n;
}

/** Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value. */
// local
/** @param {AcrQuic__SentTree} st @returns {bigint} */
function acr_quic__snTmax(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const tm = __xar_m.tmax;
    return tm;
  }
  return -1n;
}

/** Node over two subtrees with its cached height, packet count and latest send time. */
// local
/** @param {AcrQuic__SentTree} l @param {AcrQuic__QSent} p @param {AcrQuic__SentTree} r @returns {AcrQuic__SentTree} */
function acr_quic__snNode(l, p, r) {
  return AcrQuic__SnNode(
    l,
    p,
    r,
    al_wrap((1n + acr_quic__imax(acr_quic__snHeight(l), acr_quic__snHeight(r)))),
    al_wrap((1n + al_wrap((acr_quic__snCount(l) + acr_quic__snCount(r))))),
    acr_quic__imax(acr_quic__qsentTime(p), acr_quic__imax(acr_quic__snTmax(l), acr_quic__snTmax(r)))
  );
}

/** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
// local
/** @param {AcrQuic__SentTree} l @param {AcrQuic__QSent} p @param {AcrQuic__SentTree} r @returns {AcrQuic__SentTree} */
function acr_quic__snBalance(l, p, r) {
  const hl = acr_quic__snHeight(l);
  const hr = acr_quic__snHeight(r);
  if ((hl > al_wrap((hr + 1n)))) {
    const __xar_m = l;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
      const ll = __xar_m.l;
      const lp = __xar_m.p;
      const lr = __xar_m.r;
      if ((acr_quic__snHeight(ll) >= acr_quic__snHeight(lr))) {
        return acr_quic__snNode(ll, lp, acr_quic__snNode(lr, p, r));
      } else {
        const __xar_m_2 = lr;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuic__SnNode")) {
          const ml = __xar_m_2.l;
          const mp = __xar_m_2.p;
          const mr = __xar_m_2.r;
          return acr_quic__snNode(acr_quic__snNode(ll, lp, ml), mp, acr_quic__snNode(mr, p, r));
        }
        return acr_quic__snNode(l, p, r);
      }
    }
    return acr_quic__snNode(l, p, r);
  } else if ((hr > al_wrap((hl + 1n)))) {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
      const rl = __xar_m.l;
      const rp = __xar_m.p;
      const rr = __xar_m.r;
      if ((acr_quic__snHeight(rr) >= acr_quic__snHeight(rl))) {
        return acr_quic__snNode(acr_quic__snNode(l, p, rl), rp, rr);
      } else {
        const __xar_m_2 = rl;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuic__SnNode")) {
          const ml = __xar_m_2.l;
          const mp = __xar_m_2.p;
          const mr = __xar_m_2.r;
          return acr_quic__snNode(acr_quic__snNode(l, p, ml), mp, acr_quic__snNode(mr, rp, rr));
        }
        return acr_quic__snNode(l, p, r);
      }
    }
    return acr_quic__snNode(l, p, r);
  } else {
    return acr_quic__snNode(l, p, r);
  }
}

/** Insert packet p (replacing an entry with the same packet number). */
// local
/** @param {AcrQuic__SentTree} st @param {AcrQuic__QSent} p @returns {AcrQuic__SentTree} */
function acr_quic__snPut(st, p) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((acr_quic__qsentPn(p) < acr_quic__qsentPn(q))) {
      return acr_quic__snBalance(acr_quic__snPut(l, p), q, r);
    } else if ((acr_quic__qsentPn(p) > acr_quic__qsentPn(q))) {
      return acr_quic__snBalance(l, q, acr_quic__snPut(r, p));
    } else {
      return acr_quic__snNode(l, p, r);
    }
  }
  return acr_quic__snNode(AcrQuic__SnTip(), p, AcrQuic__SnTip());
}

/** In-flight packet pn, or nil. */
// local
/** @param {AcrQuic__SentTree} st @param {bigint} pn @returns {(AcrQuic__QSent | null)} */
function acr_quic__snGet(st, pn) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((pn < acr_quic__qsentPn(q))) {
      return acr_quic__snGet(l, pn);
    } else if ((pn > acr_quic__qsentPn(q))) {
      return acr_quic__snGet(r, pn);
    } else {
      return q;
    }
  }
  return null;
}

/** Oldest (lowest numbered) in-flight packet, or nil when the tree is empty. */
// local
/** @param {AcrQuic__SentTree} st @returns {(AcrQuic__QSent | null)} */
function acr_quic__snMin(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    if ((acr_quic__snCount(l) === 0n)) {
      return q;
    } else {
      return acr_quic__snMin(l);
    }
  }
  return null;
}

/** Tree without its lowest numbered packet. */
// local
/** @param {AcrQuic__SentTree} st @returns {AcrQuic__SentTree} */
function acr_quic__snDropMin(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((acr_quic__snCount(l) === 0n)) {
      return r;
    } else {
      return acr_quic__snBalance(acr_quic__snDropMin(l), q, r);
    }
  }
  return st;
}

/** Tree without packet pn (unchanged when pn is not in flight). */
// local
/** @param {AcrQuic__SentTree} st @param {bigint} pn @returns {AcrQuic__SentTree} */
function acr_quic__snDel(st, pn) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((pn < acr_quic__qsentPn(q))) {
      return acr_quic__snBalance(acr_quic__snDel(l, pn), q, r);
    } else if ((pn > acr_quic__qsentPn(q))) {
      return acr_quic__snBalance(l, q, acr_quic__snDel(r, pn));
    } else {
      const m = acr_quic__snMin(r);
      if ((m === null)) {
        return l;
      } else {
        return acr_quic__snBalance(l, m, acr_quic__snDropMin(r));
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
/** @param {AcrQuic__SentTree} st @param {bigint} lo @param {bigint} hi @param {readonly AcrQuic__QSent[]} acc @returns {readonly AcrQuic__QSent[]} */
function acr_quic__snRangeDesc(st, lo, hi, acc) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    const k = acr_quic__qsentPn(q);
    const acc1 = ((k > lo) ? acr_quic__snRangeDesc(l, lo, hi, acc) : acc);
    const acc2 = (((k >= lo) && (k <= hi)) ? cons(q, acc1) : acc1);
    if ((k < hi)) {
      return acr_quic__snRangeDesc(r, lo, hi, acc2);
    } else {
      return acc2;
    }
  }
  return acc;
}

/** Every in-flight packet in descending packet number order, prepended to acc. */
// local
/** @param {AcrQuic__SentTree} st @param {readonly AcrQuic__QSent[]} acc @returns {readonly AcrQuic__QSent[]} */
function acr_quic__snAll(st, acc) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    return acr_quic__snAll(r, cons(q, acr_quic__snAll(l, acc)));
  }
  return acc;
}

/** Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms. */
// local
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__lossDelay(c) {
  const cc = acr_quic__qconnCc(c);
  return acr_quic__imax(1000000n, al_wrap(al_div(al_wrap((9n * acr_quic__imax(acr_quic__qcongSrtt(cc), acr_quic__qcongLatest(cc)))), 8n)));
}

/** Probe timeout period for space i, before exponential backoff. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {bigint} */
function acr_quic__ptoPeriod(c, i) {
  const cc = acr_quic__qconnCc(c);
  return al_wrap((acr_quic__qcongSrtt(cc) + al_wrap((acr_quic__imax(al_wrap((4n * acr_quic__qcongRttvar(cc))), 1000000n) + ((i === 2n) ? 5000000n : 0n)))));
}

/** Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3). */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sample @returns {AcrQuic__QConn} */
function acr_quic__rttUpdate(c, sample) {
  const cc = acr_quic__qconnCc(c);
  const s = acr_quic__imax(sample, 1000n);
  return acr_quic__qconnWithCc(
    c,
    (
      (acr_quic__qcongLatest(cc) === 0n)
        ? acr_quic__qcongWithLatest(
          acr_quic__qcongWithRttvar(acr_quic__qcongWithSrtt(cc, s), al_wrap(al_div(s, 2n))),
          s
        )
        : (() => {
          const var_ = al_wrap((al_wrap(al_div(al_wrap((3n * acr_quic__qcongRttvar(cc))), 4n)) + al_wrap(al_div(acr_quic__imax(al_wrap((acr_quic__qcongSrtt(cc) - s)), al_wrap((s - acr_quic__qcongSrtt(cc)))), 4n))));
          return acr_quic__qcongWithLatest(
            acr_quic__qcongWithRttvar(
              acr_quic__qcongWithSrtt(
                cc,
                al_wrap((al_wrap(al_div(al_wrap((7n * acr_quic__qcongSrtt(cc))), 8n)) + al_wrap(al_div(s, 8n))))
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
/** @param {AcrQuic__QCong} cc @param {AcrQuic__QSent} p @returns {AcrQuic__QCong} */
function acr_quic__ccOnAck(cc, p) {
  const bif = acr_quic__qcongWithBif(
    cc,
    acr_quic__imax(0n, al_wrap((acr_quic__qcongBif(cc) - acr_quic__qsentSize(p))))
  );
  if ((acr_quic__qsentTime(p) <= acr_quic__qcongRecovery(cc))) {
    return bif;
  } else if ((acr_quic__qcongCwnd(cc) < acr_quic__qcongSsthresh(cc))) {
    return acr_quic__qcongWithCwnd(bif, al_wrap((acr_quic__qcongCwnd(cc) + acr_quic__qsentSize(p))));
  } else {
    return acr_quic__qcongWithCwnd(
      bif,
      al_wrap((acr_quic__qcongCwnd(cc) + acr_quic__imax(1n, al_wrap(al_div(al_wrap((1200n * acr_quic__qsentSize(p))), acr_quic__qcongCwnd(cc))))))
    );
  }
}

/** NewReno congestion event: halve the window once per recovery period. */
// local
/** @param {AcrQuic__QCong} cc @param {bigint} sentTime @param {bigint} now @returns {AcrQuic__QCong} */
function acr_quic__ccOnLoss(cc, sentTime, now) {
  if ((sentTime <= acr_quic__qcongRecovery(cc))) {
    return cc;
  } else {
    const half = acr_quic__imax(2400n, al_wrap(al_div(acr_quic__qcongCwnd(cc), 2n)));
    return acr_quic__qcongWithCwnd(
      acr_quic__qcongWithSsthresh(acr_quic__qcongWithRecovery(cc, now), half),
      half
    );
  }
}

/** Keep only frames worth retransmitting (ACK, PADDING, CLOSE and PATH_RESPONSE are regenerated). */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @param {readonly AcrQuic__QFrame[]} acc @returns {readonly AcrQuic__QFrame[]} */
function acr_quic__retxFrames(fs, acc) {
  if ((fs === null)) {
    return reverse(acc);
  } else {
    const f = head(fs);
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FAck")) {
      return acr_quic__retxFrames(tail(fs), acc);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPadding")) {
      return acr_quic__retxFrames(tail(fs), acc);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FConnClose")) {
      return acr_quic__retxFrames(tail(fs), acc);
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPathResponse")) {
      return acr_quic__retxFrames(tail(fs), acc);
    }
    return acr_quic__retxFrames(tail(fs), cons(f, acc));
  }
}

/** Drop retransmissions of STREAM data for streams that were reset or garbage collected after FIN. */
// local
/** @param {AcrQuic__QConn} c @param {readonly AcrQuic__QFrame[]} fs @param {readonly AcrQuic__QFrame[]} acc @returns {readonly AcrQuic__QFrame[]} */
function acr_quic__liveFrames(c, fs, acc) {
  if ((fs === null)) {
    return reverse(acc);
  } else {
    const f = head(fs);
    const __xar_m = f;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FStream")) {
      const sid = __xar_m.sid;
      if ((acr_quic__qconnStreams(c).has(sid) &&
        al_truthy(acr_quic__qstreamTxReset(acr_quic__qconnStreams(c).get(sid))))) {
        return acr_quic__liveFrames(c, tail(fs), acc);
      } else {
        return acr_quic__liveFrames(c, tail(fs), cons(f, acc));
      }
    }
    return acr_quic__liveFrames(c, tail(fs), cons(f, acc));
  }
}

/** Requeue the retransmittable frames of a lost packet ahead of other queued frames in space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QSent} p @returns {AcrQuic__QConn} */
function acr_quic__requeue(c, i, p) {
  const fs = acr_quic__liveFrames(c, acr_quic__retxFrames(acr_quic__qsentFrames(p), null), null);
  const sp = acr_quic__cspace(c, i);
  const cnt = acr_quic__qconnCnt(c);
  return acr_quic__qconnWithCnt(
    acr_quic__cset(c, i, acr_quic__qspaceWithPending(sp, append(fs, acr_quic__qspacePending(sp)))),
    acr_quic__qcntWithRetx(cnt, al_wrap((acr_quic__qcntRetx(cnt) + al_len(fs))))
  );
}

/** Process each newly acknowledged packet of space i, in descending packet number order. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly AcrQuic__QSent[]} ps @returns {AcrQuic__QConn} */
function acr_quic__ackEach(c, i, ps) {
  if ((ps === null)) {
    return c;
  } else {
    const sp = acr_quic__cspace(c, i);
    const p = head(ps);
    const c1 = acr_quic__cset(c, i, acr_quic__qspaceWithSent(sp, acr_quic__snDel(acr_quic__qspaceSent(sp), acr_quic__qsentPn(p))));
    return acr_quic__ackEach(acr_quic__qconnWithCc(c1, acr_quic__ccOnAck(acr_quic__qconnCc(c1), p)), i, tail(ps));
  }
}

/**
 * True when every range of rs is non-empty and lies strictly below the range before it, as in every
 * decoded ACK frame, so no packet number falls in two ranges.
 */
// local
/** @param {readonly [bigint, bigint][]} rs @returns {boolean} */
function acr_quic__rangesDescending(rs) {
  if ((rs === null)) {
    return true;
  } else {
    return acr_quic__rangesDescLoop(tail(rs), head(rs));
  }
}

/** ranges-descending step: prev is the range before rs. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {[bigint, bigint]} prev @returns {boolean} */
function acr_quic__rangesDescLoop(rs, prev) {
  if ((tail(prev) > head(prev))) {
    return null;
  } else if ((rs === null)) {
    return true;
  } else if ((head(head(rs)) >= tail(prev))) {
    return null;
  } else {
    return acr_quic__rangesDescLoop(tail(rs), head(rs));
  }
}

/** In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order). */
// local
/** @param {readonly AcrQuic__QSent[]} ps @param {readonly [bigint, bigint][]} rs @param {readonly AcrQuic__QSent[]} acc @returns {readonly AcrQuic__QSent[]} */
function acr_quic__ackedScan(ps, rs, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic__ackedScan(tail(ps), rs, (al_truthy(acr_quic__inRanges(rs, acr_quic__qsentPn(head(ps)))) ? cons(head(ps), acc) : acc));
  }
}

/** In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order. */
// local
/** @param {AcrQuic__SentTree} sent @param {readonly [bigint, bigint][]} rs @param {readonly AcrQuic__QSent[]} acc @returns {readonly AcrQuic__QSent[]} */
function acr_quic__ackedRangesLoop(sent, rs, acc) {
  if ((rs === null)) {
    return acc;
  } else {
    return acr_quic__ackedRangesLoop(sent, tail(rs), acr_quic__snRangeDesc(sent, tail(head(rs)), head(head(rs)), acc));
  }
}

/**
 * In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
 * and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
 * over every packet in flight; any other range list (built only by local callers) is scanned in full.
 */
// local
/** @param {AcrQuic__SentTree} sent @param {readonly [bigint, bigint][]} rs @returns {readonly AcrQuic__QSent[]} */
function acr_quic__ackedPackets(sent, rs) {
  if (al_truthy(acr_quic__rangesDescending(rs))) {
    return acr_quic__ackedRangesLoop(sent, reverse(rs), null);
  } else {
    return acr_quic__ackedScan(reverse(acr_quic__snAll(sent, null)), rs, null);
  }
}

/**
 * Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
 * the same order.
 */
// local
/** @param {readonly AcrQuic__QSent[]} ps @param {bigint} la @param {bigint} cutoff @param {readonly AcrQuic__QSent[]} acc @returns {readonly AcrQuic__QSent[]} */
function acr_quic__lostPackets(ps, la, cutoff, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return acr_quic__lostPackets(tail(ps), la, cutoff, (
      ((al_wrap((la - acr_quic__qsentPn(p))) >= 3n) || (acr_quic__qsentTime(p) <= cutoff))
        ? cons(p, acc)
        : acc
    ));
  }
}

/** Declare packets lost: release in-flight bytes, requeue their frames and react once to congestion. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly AcrQuic__QSent[]} ps @param {bigint} latest @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__declareLost(c, i, ps, latest, now) {
  if ((ps === null)) {
    return acr_quic__qconnWithCc(c, acr_quic__ccOnLoss(acr_quic__qconnCc(c), latest, now));
  } else {
    const sp = acr_quic__cspace(c, i);
    const p = head(ps);
    const c1 = acr_quic__cset(c, i, acr_quic__qspaceWithSent(sp, acr_quic__snDel(acr_quic__qspaceSent(sp), acr_quic__qsentPn(p))));
    const cc = acr_quic__qconnCc(c1);
    const cnt = acr_quic__qconnCnt(c1);
    const c2 = acr_quic__qconnWithCnt(
      acr_quic__qconnWithCc(
        c1,
        acr_quic__qcongWithBif(
          cc,
          acr_quic__imax(0n, al_wrap((acr_quic__qcongBif(cc) - acr_quic__qsentSize(p))))
        )
      ),
      acr_quic__qcntWithLost(cnt, al_wrap((acr_quic__qcntLost(cnt) + 1n)))
    );
    return acr_quic__declareLost(acr_quic__requeue(c2, i, p), i, tail(ps), acr_quic__imax(latest, acr_quic__qsentTime(p)), now);
  }
}

/**
 * In-flight packets of space i numbered below its largest acknowledged packet, descending: the only
 * candidates for loss and time-threshold deadlines.
 */
// local
/** @param {AcrQuic__QSpace} sp @returns {readonly AcrQuic__QSent[]} */
function acr_quic__belowLargestAcked(sp) {
  return acr_quic__snRangeDesc(acr_quic__qspaceSent(sp), -1n, al_wrap((acr_quic__qspaceLargestAcked(sp) - 1n)), null);
}

/** Run packet- and time-threshold loss detection on space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__detectLoss(c, i, now) {
  const sp = acr_quic__cspace(c, i);
  const la = acr_quic__qspaceLargestAcked(sp);
  if ((la < 0n)) {
    return c;
  } else {
    const lost = acr_quic__lostPackets(acr_quic__belowLargestAcked(sp), la, al_wrap((now - acr_quic__lossDelay(c))), null);
    if ((lost === null)) {
      return c;
    } else {
      return acr_quic__declareLost(c, i, lost, 0n, now);
    }
  }
}

/** Handle an ACK frame for space i: release acked packets, sample RTT, then detect losses. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly [bigint, bigint][]} rs @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onAck(c, i, rs, now) {
  if ((rs === null)) {
    return acr_quic__fail(c, 7n, "empty ACK ranges");
  } else {
    return acr_quic__onAckNe(c, i, rs, now);
  }
}

/** on-ack body for a non-empty range list. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly [bigint, bigint][]} rs @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onAckNe(c, i, rs, now) {
  const sp = acr_quic__cspace(c, i);
  const largest = head(head(rs));
  if ((largest >= acr_quic__qspaceNextPn(sp))) {
    return acr_quic__fail(c, 10n, "ACK of unsent packet");
  } else {
    const sent = acr_quic__qspaceSent(sp);
    const acked = acr_quic__ackedPackets(sent, rs);
    if ((acked === null)) {
      return c;
    } else {
      const c1 = acr_quic__ackEach(c, i, acked);
      const lp = acr_quic__snGet(sent, largest);
      const c2 = ((lp === null) ? c1 : acr_quic__rttUpdate(c1, al_wrap((now - acr_quic__qsentTime(lp)))));
      const sp2 = acr_quic__cspace(c2, i);
      const c3 = acr_quic__cset(c2, i, acr_quic__qspaceWithLargestAcked(sp2, acr_quic__imax(largest, acr_quic__qspaceLargestAcked(sp2))));
      const c4 = acr_quic__qconnWithCc(c3, acr_quic__qcongWithPtoCount(acr_quic__qconnCc(c3), 0n));
      return acr_quic__detectLoss(c4, i, now);
    }
  }
}

/** Earliest non-negative deadline of ps (send time plus delay), else best. */
// local
/** @param {readonly AcrQuic__QSent[]} ps @param {bigint} delay @param {bigint} best @returns {bigint} */
function acr_quic__lossDeadlineLoop(ps, delay, best) {
  if ((ps === null)) {
    return best;
  } else {
    const dl = al_wrap((acr_quic__qsentTime(head(ps)) + delay));
    return acr_quic__lossDeadlineLoop(tail(ps), delay, (((dl >= 0n) && ((best < 0n) || (dl < best))) ? dl : best));
  }
}

/** Earliest time-threshold loss deadline for space i, or -1. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {bigint} */
function acr_quic__lossDeadline(c, i) {
  return acr_quic__lossDeadlineLoop(acr_quic__belowLargestAcked(acr_quic__cspace(c, i)), acr_quic__lossDelay(c), -1n);
}

/** PTO deadline for space i (backoff 2^pto-count), or -1 when nothing is in flight. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {bigint} */
function acr_quic__ptoDeadline(c, i) {
  const sp = acr_quic__cspace(c, i);
  const ls = acr_quic__snTmax(acr_quic__qspaceSent(sp));
  if (((ls < 0n) || (!al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(sp)))))) {
    return -1n;
  } else {
    return al_wrap((ls + al_wrap((acr_quic__ptoPeriod(c, i) * al_wrap((1n << (acr_quic__imin(10n, acr_quic__qcongPtoCount(acr_quic__qconnCc(c))) & 63n)))))));
  }
}

/** Minimum of two deadlines where -1 means none. */
// local
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic__dlMin(a, b) {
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
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__ptoAny(c) {
  return acr_quic__dlMin(acr_quic__ptoDeadline(c, 0n), acr_quic__dlMin(acr_quic__ptoDeadline(c, 1n), acr_quic__ptoDeadline(c, 2n)));
}

/** Requeue the oldest in-flight packet of space i as a probe (counted as lost, without a cwnd cut). */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {AcrQuic__QConn} */
function acr_quic__probeSpace(c, i) {
  const sp = acr_quic__cspace(c, i);
  const p = acr_quic__snMin(acr_quic__qspaceSent(sp));
  if (((p === null) || (!al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(sp)))))) {
    return c;
  } else {
    const c1 = acr_quic__cset(c, i, acr_quic__qspaceWithSent(sp, acr_quic__snDropMin(acr_quic__qspaceSent(sp))));
    const cc = acr_quic__qconnCc(c1);
    return acr_quic__requeue(acr_quic__qconnWithCc(
      c1,
      acr_quic__qcongWithBif(
        cc,
        acr_quic__imax(0n, al_wrap((acr_quic__qcongBif(cc) - acr_quic__qsentSize(p))))
      )
    ), i, p);
  }
}

/** PTO expiry: back off and send up to two probe packets that bypass the congestion window. */
// local
/** @param {AcrQuic__QConn} c @returns {AcrQuic__QConn} */
function acr_quic__onPto(c) {
  const c1 = acr_quic__probeSpace(acr_quic__probeSpace(acr_quic__probeSpace(c, 0n), 1n), 2n);
  const cc = acr_quic__qconnCc(c1);
  return acr_quic__qconnWithCc(
    c1,
    acr_quic__qcongWithProbes(
      acr_quic__qcongWithPtoCount(cc, al_wrap((acr_quic__qcongPtoCount(cc) + 1n))),
      2n
    )
  );
}

/** True when sid was initiated by this endpoint. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @returns {boolean} */
function acr_quic__localSid(c, sid) {
  return al_bool(((sid & 1n) === (al_truthy(acr_quic__qconnClient(c)) ? 0n : 1n)));
}

/** True for unidirectional stream ids. */
// local
/** @param {bigint} sid @returns {boolean} */
function acr_quic__uniSid(sid) {
  return al_bool(((sid & 2n) === 2n));
}

/** Replace stream sid. */
// local
/** @param {AcrQuic__QConn} c @param {AcrQuic__QStream} st @returns {AcrQuic__QConn} */
function acr_quic__putStream(c, st) {
  return acr_quic__qconnWithStreams(c, mapPut(acr_quic__qconnStreams(c), acr_quic__qstreamId(st), st));
}

/** Append sid to the round-robin send queue unless already present. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @returns {AcrQuic__QConn} */
function acr_quic__enqueueSend(c, sid) {
  if (al_truthy(member(sid, acr_quic__qconnSendq(c)))) {
    return c;
  } else {
    return acr_quic__qconnWithSendq(c, append(acr_quic__qconnSendq(c), [sid]));
  }
}

/** True when a stream has bytes or a FIN waiting to be sent. */
// local
/** @param {AcrQuic__QStream} st @returns {boolean} */
function acr_quic__streamSendable(st) {
  return (
    (!al_truthy(acr_quic__qstreamTxReset(st)))
      ? (
        (al_len(acr_quic__qstreamTxBuf(st)) > 0n)
          ? true
          : (
            al_truthy(acr_quic__qstreamTxFin(st))
              ? al_bool((!al_truthy(acr_quic__qstreamTxFinSent(st))))
              : null
          )
      )
      : null
  );
}

/** Re-enqueue every stream with pending data (after a MAX_DATA credit increase). */
// local
/** @param {AcrQuic__QConn} c @param {readonly bigint[]} ks @returns {AcrQuic__QConn} */
function acr_quic__enqueueAll(c, ks) {
  if ((ks === null)) {
    return c;
  } else {
    return acr_quic__enqueueAll((
      al_truthy(acr_quic__streamSendable(acr_quic__qconnStreams(c).get(head(ks))))
        ? acr_quic__enqueueSend(c, head(ks))
        : c
    ), tail(ks));
  }
}

/** Implicitly open peer streams of one type with indices from..to (RFC 9000 Section 3.2). */
// local
/** @param {AcrQuic__QConn} c @param {boolean} uni @param {bigint} from @param {bigint} to_2 @returns {AcrQuic__QConn} */
function acr_quic__openPeerStreams(c, uni, from, to_2) {
  if ((from > to_2)) {
    const fl = acr_quic__qconnFlow(c);
    return acr_quic__qconnWithFlow(
      c,
      (
        al_truthy(uni)
          ? acr_quic__qflowWithPeerUniCount(fl, al_wrap((to_2 + 1n)))
          : acr_quic__qflowWithPeerBidiCount(fl, al_wrap((to_2 + 1n)))
      )
    );
  } else {
    const fl = acr_quic__qconnFlow(c);
    const sid = al_wrap((al_wrap((from * 4n)) + al_wrap(((al_truthy(acr_quic__qconnClient(c)) ? 1n : 0n) + (al_truthy(uni) ? 2n : 0n)))));
    const st = acr_quic__newStream(sid, (al_truthy(uni) ? 0n : acr_quic__qflowPeerSdBl(fl)), acr_quic__quicconfigMaxStreamData(acr_quic__qconnCfg(c)));
    return acr_quic__openPeerStreams(acr_quic__qconnWithNewStreams(
      acr_quic__putStream(c, st),
      append(acr_quic__qconnNewStreams(c), [sid])
    ), uni, al_wrap((from + 1n)), to_2);
  }
}

/** Garbage collect a stream once both directions are finished; peer streams return MAX_STREAMS credit. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @returns {AcrQuic__QConn} */
function acr_quic__maybeGc(c, sid) {
  if ((!acr_quic__qconnStreams(c).has(sid))) {
    return c;
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    const local = acr_quic__localSid(c, sid);
    const uni = acr_quic__uniSid(sid);
    const rxDone = al_or(
      (al_truthy(uni) ? local : null),
      () => al_or(acr_quic__qstreamFinDelivered(st), () => al_bool((acr_quic__qstreamRxReset(st) >= 0n)))
    );
    const txDone = al_or(
      (al_truthy(uni) ? al_bool((!al_truthy(local))) : null),
      () => al_or(
        acr_quic__qstreamTxReset(st),
        () => (
          al_truthy(acr_quic__qstreamTxFinSent(st))
            ? al_bool((al_len(acr_quic__qstreamTxBuf(st)) === 0n))
            : null
        )
      )
    );
    if ((!(al_truthy(rxDone) && al_truthy(txDone)))) {
      return c;
    } else {
      const c1 = acr_quic__qconnWithNewStreams(
        acr_quic__qconnWithStreams(c, mapDel(acr_quic__qconnStreams(c), sid)),
        acr_quic__dropSid(acr_quic__qconnNewStreams(c), sid, null)
      );
      if (al_truthy(local)) {
        return c1;
      } else {
        return acr_quic__creditStreams(c1, uni);
      }
    }
  }
}

/**
 * Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
 * stays bounded by the live stream map (itself bounded by MAX_STREAMS).
 */
// local
/** @param {readonly bigint[]} xs @param {bigint} sid @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_quic__dropSid(xs, sid, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === sid)) {
    return acr_quic__dropSid(tail(xs), sid, acc);
  } else {
    return acr_quic__dropSid(tail(xs), sid, cons(head(xs), acc));
  }
}

/** Count a closed peer stream and raise MAX_STREAMS when half the window has been used. */
// local
/** @param {AcrQuic__QConn} c @param {boolean} uni @returns {AcrQuic__QConn} */
function acr_quic__creditStreams(c, uni) {
  const fl = acr_quic__qconnFlow(c);
  const w = acr_quic__quicconfigMaxStreams(acr_quic__qconnCfg(c));
  const closed = al_wrap((1n + (al_truthy(uni) ? acr_quic__qflowPeerUniClosed(fl) : acr_quic__qflowPeerBidiClosed(fl))));
  const lim = (al_truthy(uni) ? acr_quic__qflowOurMaxUni(fl) : acr_quic__qflowOurMaxBidi(fl));
  const fl1 = (
    al_truthy(uni)
      ? acr_quic__qflowWithPeerUniClosed(fl, closed)
      : acr_quic__qflowWithPeerBidiClosed(fl, closed)
  );
  if ((al_wrap((lim - closed)) >= acr_quic__imax(1n, al_wrap(al_div(w, 2n))))) {
    return acr_quic__qconnWithFlow(c, fl1);
  } else {
    const nl = al_wrap((closed + w));
    return acr_quic__queueFrame(acr_quic__qconnWithFlow(
      c,
      (
        al_truthy(uni)
          ? acr_quic__qflowWithOurMaxUni(fl1, nl)
          : acr_quic__qflowWithOurMaxBidi(fl1, nl)
      )
    ), 2n, AcrQuic__FMaxStreams(al_bool((!al_truthy(uni))), nl));
  }
}

/** Accept STREAM data for an existing stream with flow control and final size checks. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {bigint} off @param {string} d @param {boolean} fin @returns {AcrQuic__QConn} */
function acr_quic__streamRx(c, sid, off, d, fin) {
  const st = acr_quic__qconnStreams(c).get(sid);
  const rxfin = acr_quic__qstreamRxFin(st);
  const high = acr_quic__qstreamRxHigh(st);
  const fl = acr_quic__qconnFlow(c);
  const end = (
    ((off < 0n) || (off > al_wrap((acr_quic__qstreamRxMax(st) - al_len(d)))))
      ? -1n
      : al_wrap((off + al_len(d)))
  );
  if ((off < 0n)) {
    return acr_quic__fail(c, 7n, "negative STREAM offset");
  } else if (((acr_quic__qstreamRxReset(st) >= 0n) && (off > al_wrap((rxfin - al_len(d)))))) {
    return acr_quic__fail(c, 6n, "data beyond reset final size");
  } else if (((acr_quic__qstreamRxReset(st) >= 0n) &&
    al_truthy(fin) &&
    (!(al_wrap((off + al_len(d))) === rxfin)))) {
    return acr_quic__fail(c, 6n, "final size changed after reset");
  } else if ((acr_quic__qstreamRxReset(st) >= 0n)) {
    return c;
  } else if ((end < 0n)) {
    return acr_quic__fail(c, 3n, "stream flow control exceeded");
  } else if (((rxfin >= 0n) && (end > rxfin))) {
    return acr_quic__fail(c, 6n, "data beyond final size");
  } else if ((al_truthy(fin) && (rxfin >= 0n) && (!(end === rxfin)))) {
    return acr_quic__fail(c, 6n, "final size changed");
  } else if ((al_truthy(fin) && (end < high))) {
    return acr_quic__fail(c, 6n, "final size below received data");
  } else {
    const delta = acr_quic__imax(0n, al_wrap((end - high)));
    if ((delta > al_wrap((acr_quic__qflowRxMaxData(fl) - acr_quic__qflowRxData(fl))))) {
      return acr_quic__fail(c, 3n, "connection flow control exceeded");
    } else {
      const ins = acr_quic__reasmInsert(acr_quic__qstreamRxChunks(st), acr_quic__qstreamRxOff(st), off, d, acr_quic__streamChunkCap());
      if ((!al_truthy(acr_quic__rxinsOk(ins)))) {
        return acr_quic__fail(c, 10n, "too many out-of-order stream fragments");
      } else {
        const new_ = acr_quic__rxinsData(ins);
        const st2 = acr_quic__makeQstream(
          sid,
          acr_quic__qstreamTxBuf(st),
          acr_quic__qstreamTxOff(st),
          acr_quic__qstreamTxFin(st),
          acr_quic__qstreamTxFinSent(st),
          acr_quic__qstreamTxMax(st),
          acr_quic__qstreamTxReset(st),
          acr_quic__rxinsChunks(ins),
          acr_quic__rxinsOff(ins),
          acr_quic__revOnto(new_, acr_quic__qstreamRxReady(st)),
          al_wrap((acr_quic__qstreamRxReadyLen(st) + acr_quic__chunksLen(new_, 0n))),
          (al_truthy(fin) ? end : rxfin),
          acr_quic__imax(high, end),
          acr_quic__qstreamRxMax(st),
          acr_quic__qstreamRxRead(st),
          -1n,
          acr_quic__qstreamFinDelivered(st)
        );
        return acr_quic__qconnWithFlow(
          acr_quic__putStream(c, st2),
          acr_quic__qflowWithRxData(fl, al_wrap((acr_quic__qflowRxData(fl) + delta)))
        );
      }
    }
  }
}

/** Route a STREAM frame, opening peer streams implicitly and enforcing direction and limits. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {bigint} off @param {string} d @param {boolean} fin @returns {AcrQuic__QConn} */
function acr_quic__onStream(c, sid, off, d, fin) {
  const local = acr_quic__localSid(c, sid);
  const uni = acr_quic__uniSid(sid);
  const fl = acr_quic__qconnFlow(c);
  const idx = (sid >> 2n);
  if ((al_truthy(local) && al_truthy(uni))) {
    return acr_quic__fail(c, 5n, "STREAM on local unidirectional stream");
  } else if (acr_quic__qconnStreams(c).has(sid)) {
    return acr_quic__streamRx(c, sid, off, d, fin);
  } else if (al_truthy(local)) {
    if ((idx < (al_truthy(uni) ? acr_quic__qflowNextUni(fl) : acr_quic__qflowNextBidi(fl)))) {
      return c;
    } else {
      return acr_quic__fail(c, 5n, "STREAM on unopened stream");
    }
  } else {
    const cnt = (al_truthy(uni) ? acr_quic__qflowPeerUniCount(fl) : acr_quic__qflowPeerBidiCount(fl));
    const lim = (al_truthy(uni) ? acr_quic__qflowOurMaxUni(fl) : acr_quic__qflowOurMaxBidi(fl));
    if ((idx < cnt)) {
      return c;
    } else if ((idx >= lim)) {
      return acr_quic__fail(c, 4n, "stream limit exceeded");
    } else {
      return acr_quic__streamRx(acr_quic__openPeerStreams(c, uni, cnt, idx), sid, off, d, fin);
    }
  }
}

/**
 * RESET_STREAM from the peer: validate the final size against the final-size rules and both flow
 * control limits (RFC 9000 Sections 4.5, 19.4), drop buffered data, return the discarded bytes as
 * connection credit, record the code and collect the stream once both directions are done.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {bigint} code @param {bigint} final @returns {AcrQuic__QConn} */
function acr_quic__onReset(c, sid, code, final) {
  if ((al_truthy(acr_quic__localSid(c, sid)) && al_truthy(acr_quic__uniSid(sid)))) {
    return acr_quic__fail(c, 5n, "RESET_STREAM on local unidirectional stream");
  } else if ((!acr_quic__qconnStreams(c).has(sid))) {
    const uni = acr_quic__uniSid(sid);
    const fl = acr_quic__qconnFlow(c);
    const idx = (sid >> 2n);
    const cnt = (al_truthy(uni) ? acr_quic__qflowPeerUniCount(fl) : acr_quic__qflowPeerBidiCount(fl));
    const lim = (al_truthy(uni) ? acr_quic__qflowOurMaxUni(fl) : acr_quic__qflowOurMaxBidi(fl));
    if (al_truthy(acr_quic__localSid(c, sid))) {
      if ((idx < acr_quic__qflowNextBidi(fl))) {
        return c;
      } else {
        return acr_quic__fail(c, 5n, "RESET_STREAM on unopened stream");
      }
    } else if ((idx < cnt)) {
      return c;
    } else if ((idx >= lim)) {
      return acr_quic__fail(c, 4n, "stream limit exceeded");
    } else {
      return acr_quic__onReset(acr_quic__openPeerStreams(c, uni, cnt, idx), sid, code, final);
    }
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    const fl = acr_quic__qconnFlow(c);
    const delta = acr_quic__imax(0n, al_wrap((final - acr_quic__qstreamRxHigh(st))));
    if ((acr_quic__qstreamRxReset(st) >= 0n)) {
      if ((final === acr_quic__qstreamRxFin(st))) {
        return c;
      } else {
        return acr_quic__fail(c, 6n, "reset final size changed");
      }
    } else if ((final < acr_quic__qstreamRxHigh(st))) {
      return acr_quic__fail(c, 6n, "reset final size below received data");
    } else if (((acr_quic__qstreamRxFin(st) >= 0n) && (!(final === acr_quic__qstreamRxFin(st))))) {
      return acr_quic__fail(c, 6n, "reset final size changed");
    } else if ((final > acr_quic__qstreamRxMax(st))) {
      return acr_quic__fail(c, 3n, "reset final size exceeds stream flow control");
    } else if ((delta > al_wrap((acr_quic__qflowRxMaxData(fl) - acr_quic__qflowRxData(fl))))) {
      return acr_quic__fail(c, 3n, "reset final size exceeds connection flow control");
    } else {
      const st2 = acr_quic__qstreamWithRxChunks(
        acr_quic__qstreamWithRxReadyLen(
          acr_quic__qstreamWithRxReady(
            acr_quic__qstreamWithRxFin(acr_quic__qstreamWithRxReset(st, code), final),
            null
          ),
          0n
        ),
        AcrQuic__CkTip()
      );
      const c1 = acr_quic__qconnWithFlow(
        acr_quic__putStream(c, st2),
        acr_quic__qflowWithRxData(fl, al_wrap((acr_quic__qflowRxData(fl) + delta)))
      );
      const c2 = acr_quic__consumeCredit(c1, st2, acr_quic__imax(0n, al_wrap((final - acr_quic__qstreamRxRead(st)))));
      return acr_quic__maybeGc(c2, sid);
    }
  }
}

/** Abandon sending on a stream with RESET_STREAM carrying the bytes already sent as final size. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {bigint} code @returns {AcrQuic__QConn} */
function acr_quic__resetLocal(c, sid, code) {
  if ((!acr_quic__qconnStreams(c).has(sid))) {
    return c;
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    if ((al_truthy(acr_quic__qstreamTxReset(st)) ||
      (al_truthy(acr_quic__uniSid(sid)) && (!(al_truthy(acr_quic__localSid(c, sid))))))) {
      return c;
    } else {
      return acr_quic__maybeGc(acr_quic__queueFrame(acr_quic__putStream(c, acr_quic__qstreamWithTxBuf(acr_quic__qstreamWithTxReset(st, true), "")), 2n, AcrQuic__FResetStream(sid, code, acr_quic__qstreamTxOff(st))), sid);
    }
  }
}

/** Apply a MAX_STREAM_DATA credit and wake the stream's sender. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {bigint} n @returns {AcrQuic__QConn} */
function acr_quic__onMaxStreamData(c, sid, n) {
  if ((!acr_quic__qconnStreams(c).has(sid))) {
    return c;
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    if ((n <= acr_quic__qstreamTxMax(st))) {
      return c;
    } else {
      const c1 = acr_quic__putStream(c, acr_quic__qstreamWithTxMax(st, n));
      if (al_truthy(acr_quic__streamSendable(st))) {
        return acr_quic__enqueueSend(c1, sid);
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
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {string} what @returns {AcrQuic__QConn} */
function acr_quic__sendPartFrame(c, sid, what) {
  const local = acr_quic__localSid(c, sid);
  const uni = acr_quic__uniSid(sid);
  const fl = acr_quic__qconnFlow(c);
  const idx = (sid >> 2n);
  if ((al_truthy(uni) && (!al_truthy(local)))) {
    return acr_quic__fail(c, 5n, (what + " on receive-only stream"));
  } else if (acr_quic__qconnStreams(c).has(sid)) {
    return c;
  } else if (al_truthy(local)) {
    if ((idx < (al_truthy(uni) ? acr_quic__qflowNextUni(fl) : acr_quic__qflowNextBidi(fl)))) {
      return c;
    } else {
      return acr_quic__fail(c, 5n, (what + " on unopened stream"));
    }
  } else if ((idx < acr_quic__qflowPeerBidiCount(fl))) {
    return c;
  } else if ((idx >= acr_quic__qflowOurMaxBidi(fl))) {
    return acr_quic__fail(c, 4n, "stream limit exceeded");
  } else {
    return acr_quic__openPeerStreams(c, null, acr_quic__qflowPeerBidiCount(fl), idx);
  }
}

/** Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent. */
// local
/** @returns {bigint} */
function acr_quic__maxPathResps() {
  return 8n;
}

/**
 * Answer a PATH_CHALLENGE by prepending its PATH_RESPONSE (O(1), sent first) while fewer than
 * max-path-resps responses are queued.
 */
// local
/** @param {AcrQuic__QConn} c @param {string} d @returns {AcrQuic__QConn} */
function acr_quic__onPathChallenge(c, d) {
  if ((acr_quic__qconnPathResps(c) >= acr_quic__maxPathResps())) {
    return c;
  } else {
    const sp = acr_quic__cspace(c, 2n);
    return acr_quic__qconnWithPathResps(
      acr_quic__cset(c, 2n, acr_quic__qspaceWithPending(sp, cons(AcrQuic__FPathResponse(d), acr_quic__qspacePending(sp)))),
      al_wrap((acr_quic__qconnPathResps(c) + 1n))
    );
  }
}

/** Number of PATH_RESPONSE frames among fs. */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @param {bigint} acc @returns {bigint} */
function acr_quic__countPathResps(fs, acc) {
  if ((fs === null)) {
    return acc;
  } else {
    return acr_quic__countPathResps(tail(fs), (() => {
      const __xar_m = head(fs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPathResponse")) {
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
/** @param {AcrQuic__QConn} c @param {bigint} kind @param {bigint} sid @returns {AcrQuic__QConn} */
function acr_quic__onBlocked(c, kind, sid) {
  if (((kind === 20n) || (kind === 22n) || (kind === 23n))) {
    return c;
  } else if ((kind === 21n)) {
    const local = acr_quic__localSid(c, sid);
    const uni = acr_quic__uniSid(sid);
    const fl = acr_quic__qconnFlow(c);
    const idx = (sid >> 2n);
    if ((al_truthy(local) && al_truthy(uni))) {
      return acr_quic__fail(c, 5n, "STREAM_DATA_BLOCKED on send-only stream");
    } else if (acr_quic__qconnStreams(c).has(sid)) {
      return c;
    } else if (al_truthy(local)) {
      if ((idx < acr_quic__qflowNextBidi(fl))) {
        return c;
      } else {
        return acr_quic__fail(c, 5n, "STREAM_DATA_BLOCKED on unopened stream");
      }
    } else {
      const cnt = (al_truthy(uni) ? acr_quic__qflowPeerUniCount(fl) : acr_quic__qflowPeerBidiCount(fl));
      const mlim = (al_truthy(uni) ? acr_quic__qflowOurMaxUni(fl) : acr_quic__qflowOurMaxBidi(fl));
      if ((idx < cnt)) {
        return c;
      } else if ((idx >= mlim)) {
        return acr_quic__fail(c, 4n, "stream limit exceeded");
      } else {
        return acr_quic__openPeerStreams(c, uni, cnt, idx);
      }
    }
  } else {
    return c;
  }
}

/** Process an application-space-only frame. */
// local
/** @param {AcrQuic__QConn} c @param {AcrQuic__QFrame} f @returns {AcrQuic__QConn} */
function acr_quic__onAppFrame(c, f) {
  const __xar_m = f;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FStream")) {
    const sid = __xar_m.sid;
    const off = __xar_m.off;
    const d = __xar_m.data;
    const fin = __xar_m.fin;
    return acr_quic__onStream(c, sid, off, d, fin);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FResetStream")) {
    const sid = __xar_m.sid;
    const code = __xar_m.code;
    const final = __xar_m.final;
    return acr_quic__onReset(c, sid, code, final);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FStopSending")) {
    const sid = __xar_m.sid;
    const code = __xar_m.code;
    const c1 = acr_quic__sendPartFrame(c, sid, "STOP_SENDING");
    if (al_truthy(acr_quic__connDone(c1))) {
      return c1;
    } else {
      return acr_quic__resetLocal(c1, sid, code);
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxData")) {
    const n = __xar_m.limit;
    const fl = acr_quic__qconnFlow(c);
    if ((n <= acr_quic__qflowPeerMaxData(fl))) {
      return c;
    } else {
      return acr_quic__enqueueAll(acr_quic__qconnWithFlow(c, acr_quic__qflowWithPeerMaxData(fl, n)), mapKeys(acr_quic__qconnStreams(c)));
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxStreamData")) {
    const sid = __xar_m.sid;
    const n = __xar_m.limit;
    const c1 = acr_quic__sendPartFrame(c, sid, "MAX_STREAM_DATA");
    if (al_truthy(acr_quic__connDone(c1))) {
      return c1;
    } else {
      return acr_quic__onMaxStreamData(c1, sid, n);
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxStreams")) {
    const bidi = __xar_m.bidi;
    const n = __xar_m.limit;
    const fl = acr_quic__qconnFlow(c);
    const lim = acr_quic__imin(n, acr_quic__maxStreamCount());
    return acr_quic__qconnWithFlow(
      c,
      (
        al_truthy(bidi)
          ? acr_quic__qflowWithPeerMaxBidi(fl, acr_quic__imax(lim, acr_quic__qflowPeerMaxBidi(fl)))
          : acr_quic__qflowWithPeerMaxUni(fl, acr_quic__imax(lim, acr_quic__qflowPeerMaxUni(fl)))
      )
    );
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FBlocked")) {
    const kind = __xar_m.kind;
    const sid = __xar_m.sid;
    return acr_quic__onBlocked(c, kind, sid);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPathChallenge")) {
    const d = __xar_m.data;
    return acr_quic__onPathChallenge(c, d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FNewToken")) {
    if (al_truthy(acr_quic__qconnClient(c))) {
      return c;
    } else {
      return acr_quic__fail(c, 10n, "NEW_TOKEN from client");
    }
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FHandshakeDone")) {
    if (al_truthy(acr_quic__qconnClient(c))) {
      return acr_quic__qconnWithDiscard(c, (acr_quic__qconnDiscard(c) | 2n));
    } else {
      return acr_quic__fail(c, 10n, "HANDSHAKE_DONE from client");
    }
  }
  return c;
}

/** Process one frame from space i. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QFrame} f @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onFrame(c, i, f, now) {
  const __xar_m = f;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPadding")) {
    return c;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FPing")) {
    return c;
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FAck")) {
    const rs = __xar_m.ranges;
    return acr_quic__onAck(c, i, rs, now);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FCrypto")) {
    const off = __xar_m.off;
    const d = __xar_m.data;
    return acr_quic__onCrypto(c, i, off, d);
  }
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FConnClose")) {
    const app = __xar_m.app;
    const code = __xar_m.code;
    if ((al_truthy(app) && (i < 2n))) {
      return acr_quic__fail(c, 10n, "application CONNECTION_CLOSE in handshake space");
    } else {
      return acr_quic__qconnWithPeerCode(acr_quic__qconnWithState(c, 3n), code);
    }
  }
  if ((i < 2n)) {
    return acr_quic__fail(c, 10n, "frame not permitted in handshake space");
  } else {
    return acr_quic__onAppFrame(c, f);
  }
}

/** Process frames in order until an error or close. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly AcrQuic__QFrame[]} fs @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__framesLoop(c, i, fs, now) {
  if (((fs === null) || al_truthy(acr_quic__connDone(c)))) {
    return c;
  } else {
    return acr_quic__framesLoop(acr_quic__onFrame(c, i, head(fs), now), i, tail(fs), now);
  }
}

/**
 * Record an authenticated packet and process its frames; a server treats an authenticated Handshake
 * packet as client address validation (RFC 9000 Section 8.1). Set reserved bits are PROTOCOL_VIOLATION
 * and a duplicate is only re-acknowledged when it is ack-eliciting and not below the replay floor.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {AcrQuic__QHdr} h @param {AcrQuic__QPacket} up @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__acceptPacket(c, i, h, up, now) {
  const sp = acr_quic__cspace(c, i);
  const pn = acr_quic__qpacketPn(up);
  const fs = acr_quic__quicDecodeFrames(acr_quic__qpacketPayload(up));
  if (al_truthy(acr_quic__reservedSet(acr_quic__qhdrLong(h), acr_quic__qpacketFirst(up)))) {
    return acr_quic__fail(c, 10n, "reserved header bits set");
  } else if (al_truthy(acr_quic__quicPnWindowDup(acr_quic__qspaceRxRanges(sp), acr_quic__qspaceRxFloor(sp), pn))) {
    if (((pn >= acr_quic__qspaceRxFloor(sp)) &&
      (!(fs === null)) &&
      al_truthy(acr_quic__framesEliciting(fs)))) {
      return acr_quic__cset(c, i, acr_quic__qspaceWithAckPending(sp, true));
    } else {
      return c;
    }
  } else if ((fs === null)) {
    return acr_quic__fail(c, 7n, "frame encoding error");
  } else {
    const win = acr_quic__quicPnWindowAdd(acr_quic__qspaceRxRanges(sp), acr_quic__qspaceRxFloor(sp), pn);
    const sp2 = acr_quic__qspaceWithAckPending(
      acr_quic__qspaceWithLargestRx(
        acr_quic__qspaceWithRxFloor(acr_quic__qspaceWithRxRanges(sp, head(win)), tail(win)),
        acr_quic__imax(pn, acr_quic__qspaceLargestRx(sp))
      ),
      al_or(acr_quic__qspaceAckPending(sp), () => acr_quic__framesEliciting(fs))
    );
    const c1 = acr_quic__cset(c, i, sp2);
    const c2 = (
      (al_truthy(acr_quic__qconnClient(c1)) &&
        (i < 2n) &&
        al_equal(acr_quic__qconnDcid(c1), acr_quic__qconnOdcid(c1)))
        ? acr_quic__qconnWithDcid(c1, acr_quic__qhdrScid(h))
        : c1
    );
    const cnt = acr_quic__qconnCnt(c2);
    const c3 = acr_quic__qconnWithLastRx(
      acr_quic__qconnWithCnt(c2, acr_quic__qcntWithRecv(cnt, al_wrap((acr_quic__qcntRecv(cnt) + 1n)))),
      now
    );
    const c3v = ((i === 1n) ? acr_quic__qconnWithValidated(c3, true) : c3);
    const c4 = acr_quic__framesLoop(c3v, i, fs, now);
    if (((!al_truthy(acr_quic__qconnClient(c4))) &&
      (i === 1n) &&
      al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__qconnSp0(c4)))))) {
      return acr_quic__discardSpace(c4, 0n);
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
/** @param {AcrQuic__QConn} c @param {string} pkt @param {AcrQuic__QHdr} h @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onPacket(c, pkt, h, now) {
  const i = ((!al_truthy(acr_quic__qhdrLong(h))) ? 2n : ((acr_quic__qhdrPtype(h) === 0n) ? 0n : ((acr_quic__qhdrPtype(h) === 2n) ? 1n : -1n)));
  const dcid = acr_quic__qhdrDcid(h);
  const dcidOk = (
    al_equal(dcid, acr_quic__qconnScid(c)) ||
    (
      al_bool((!al_truthy(acr_quic__qconnClient(c)))) &&
      (al_bool((i < 2n)) && al_equal(dcid, acr_quic__qconnOdcid(c)))
    )
  );
  if (((i < 0n) ||
    (!al_truthy(dcidOk)) ||
    (al_truthy(acr_quic__qconnClient(c)) && (i === 0n) && (al_len(acr_quic__qhdrToken(h)) > 0n)))) {
    return c;
  } else {
    const sp = acr_quic__cspace(c, i);
    if (((i === 2n) && (!al_truthy(acr_quic__qconnClient(c))) && (acr_quic__qconnState(c) === 0n))) {
      if ((al_len(acr_quic__qconnEarly(c)) < 16n)) {
        return acr_quic__qconnWithEarly(c, append(acr_quic__qconnEarly(c), [pkt]));
      } else {
        return c;
      }
    } else if (al_truthy(acr_quic__keysOk(acr_quic__qspaceRx(sp)))) {
      const up = acr_quic__unprotectAny(pkt, h, acr_quic__qspaceRx(sp), acr_quic__qspaceLargestRx(sp));
      if ((up === null)) {
        return c;
      } else {
        return acr_quic__acceptPacket(c, i, h, up, now);
      }
    } else {
      return c;
    }
  }
}

/** Server: 1-RTT packets that arrived before the handshake completed. */
// local
/** @param {AcrQuic__QConn} c @param {readonly string[]} xs @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__replayEarly(c, xs, now) {
  if (((xs === null) || al_truthy(acr_quic__connDone(c)))) {
    return c;
  } else {
    const h = acr_quic__quicParseHeader(head(xs), 8n);
    return acr_quic__replayEarly(((h === null) ? c : acr_quic__onPacket(c, head(xs), h, now)), tail(xs), now);
  }
}

/**
 * Process every coalesced packet in a datagram; a packet that would not advance strictly past its
 * packet number offset (or past the datagram) ends processing, so the loop always terminates.
 */
// local
/** @param {AcrQuic__QConn} c @param {string} d @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__pktLoop(c, d, now) {
  if (((al_len(d) === 0n) || al_truthy(acr_quic__connDone(c)))) {
    return c;
  } else {
    const h = acr_quic__quicParseHeader(d, 8n);
    if ((h === null)) {
      return c;
    } else {
      const end = acr_quic__qhdrEnd(h);
      if (((end <= acr_quic__qhdrPnoff(h)) || (end <= 0n) || (end > al_len(d)))) {
        return c;
      } else {
        return acr_quic__pktLoop(acr_quic__onPacket(c, al_sub(d, 0n, end), h, now), al_sub(d, end, al_len(d)), now);
      }
    }
  }
}

/** Entry point for a datagram from the network; closing connections answer with CONNECTION_CLOSE. */
// local
/** @param {AcrQuic__QConn} c @param {string} d @param {string} ip @param {bigint} port @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onDgram(c, d, ip, port, now) {
  if ((!(al_equal(ip, acr_quic__qconnIp(c)) && (port === acr_quic__qconnPort(c))))) {
    return c;
  } else if ((acr_quic__qconnState(c) === 2n)) {
    const c1 = acr_quic__qconnWithRxBytes(c, al_wrap((acr_quic__qconnRxBytes(c) + al_len(d))));
    if ((acr_quic__qconnCloseResends(c1) < 3n)) {
      return acr_quic__qconnWithCloseDue(c1, true);
    } else {
      return c1;
    }
  } else if ((acr_quic__qconnState(c) === 3n)) {
    return c;
  } else {
    const c1 = acr_quic__pktLoop(acr_quic__qconnWithRxBytes(c, al_wrap((acr_quic__qconnRxBytes(c) + al_len(d)))), d, now);
    if (((acr_quic__qconnState(c1) === 1n) &&
      (!al_truthy(acr_quic__qconnClient(c1))) &&
      (!(acr_quic__qconnEarly(c1) === null)))) {
      return acr_quic__replayEarly(acr_quic__qconnWithEarly(c1, null), acr_quic__qconnEarly(c1), now);
    } else {
      return c1;
    }
  }
}

/** Sum (buffered-bytes chunk-count contiguous-offset) over the streams in ks. */
// local
/** @param {AcrQuic__QConn} c @param {readonly bigint[]} ks @param {bigint} b @param {bigint} n @param {bigint} off @returns {readonly bigint[]} */
function acr_quic__streamTotals(c, ks, b, n, off) {
  if ((ks === null)) {
    return [b, n, off];
  } else {
    const st = acr_quic__qconnStreams(c).get(head(ks));
    const ch = acr_quic__qstreamRxChunks(st);
    return acr_quic__streamTotals(c, tail(ks), al_wrap((b + acr_quic__ckBytes(ch))), al_wrap((n + acr_quic__ckCount(ch))), al_wrap((off + acr_quic__qstreamRxOff(st))));
  }
}

/**
 * Test hook: process frames as the payload of one packet in space i of a fresh connection (space 2
 * starts established) and report (err-code close-space streams rx-data buffered-bytes chunks
 * contiguous-offset accept-queue app-pending rx-max-data), the buffered/chunk/offset fields totalled over every
 * stream plus the CRYPTO buffer of space i; accept-queue is the number of peer streams awaiting accept,
 * app-pending the number of frames queued in the application space and rx-max-data the connection receive limit.
 */
/** @param {AcrQuic__QuicConfig} cfg @param {boolean} client @param {bigint} i @param {readonly AcrQuic__QFrame[]} fs @returns {readonly bigint[]} */
function acr_quic__quicDebugFrames(cfg, client, i, fs) {
  const c0 = acr_quic__newConn(client, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null);
  const c = acr_quic__framesLoop(((i === 2n) ? acr_quic__qconnWithState(c0, 1n) : c0), i, fs, 0n);
  const sp = acr_quic__cspace(c, i);
  const cr = acr_quic__qspaceCryptoRx(sp);
  const tot = acr_quic__streamTotals(c, mapKeys(acr_quic__qconnStreams(c)), 0n, 0n, 0n);
  return [
    acr_quic__qconnErrCode(c),
    acr_quic__closeSpace(c),
    al_len(acr_quic__qconnStreams(c)),
    acr_quic__qflowRxData(acr_quic__qconnFlow(c)),
    al_wrap((nth(0n, tot) + acr_quic__ckBytes(cr))),
    al_wrap((nth(1n, tot) + acr_quic__ckCount(cr))),
    al_wrap((nth(2n, tot) + acr_quic__qspaceCryptoRxOff(sp))),
    al_len(acr_quic__qconnNewStreams(c)),
    al_len(acr_quic__qspacePending(acr_quic__qconnSp2(c))),
    acr_quic__qflowRxMaxData(acr_quic__qconnFlow(c))
  ];
}

/**
 * Feed datagrams into conn (from its peer address) one at a time, recording (err-code ack-pending recv)
 * after each and clearing ack-pending as a flush would.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly string[]} ds @param {readonly (readonly bigint[])[]} acc @returns {readonly (readonly bigint[])[]} */
function acr_quic__debugDgramsLoop(c, i, ds, acc) {
  if ((ds === null)) {
    return reverse(acc);
  } else {
    const c1 = acr_quic__onDgram(c, head(ds), acr_quic__qconnIp(c), acr_quic__qconnPort(c), 0n);
    const sp = acr_quic__cspace(c1, i);
    return acr_quic__debugDgramsLoop(acr_quic__cset(c1, i, acr_quic__qspaceWithAckPending(sp, null)), i, tail(ds), cons(
      [
        acr_quic__qconnErrCode(c1),
        (al_truthy(acr_quic__qspaceAckPending(sp)) ? 1n : 0n),
        acr_quic__qcntRecv(acr_quic__qconnCnt(c1))
      ],
      acc
    ));
  }
}

/**
 * Test hook: run raw datagrams through the receive path of a fresh connection (scid "ourscid1",
 * original DCID "origdcid", Initial keys only) and report (err-code ack-pending recv-count) of space i
 * after each datagram.
 */
/** @param {AcrQuic__QuicConfig} cfg @param {boolean} client @param {bigint} i @param {readonly string[]} ds @returns {readonly (readonly bigint[])[]} */
function acr_quic__quicDebugDgrams(cfg, client, i, ds) {
  return acr_quic__debugDgramsLoop(acr_quic__newConn(client, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null), i, ds, null);
}

/**
 * Packets pn, pn+step, ... below hi added to st: packet pn has 1000 + 50 * (pn mod 5) bytes, was sent at
 * time 10 + pn and carries MAX_DATA pn.
 */
// local
/** @param {bigint} pn @param {bigint} hi @param {bigint} step @param {AcrQuic__SentTree} st @returns {AcrQuic__SentTree} */
function acr_quic__debugSent(pn, hi, step, st) {
  if ((pn >= hi)) {
    return st;
  } else {
    return acr_quic__debugSent(al_wrap((pn + step)), hi, step, acr_quic__snPut(st, acr_quic__makeQsent(
      pn,
      al_wrap((10n + pn)),
      al_wrap((1000n + al_wrap((50n * al_mod(pn, 5n))))),
      [AcrQuic__FMaxData(pn)]
    )));
  }
}

/** Sum of the packet numbers of ps. */
// local
/** @param {readonly AcrQuic__QSent[]} ps @param {bigint} acc @returns {bigint} */
function acr_quic__pnSum(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic__pnSum(tail(ps), al_wrap((acc + acr_quic__qsentPn(head(ps)))));
  }
}

/** Order-sensitive digest of queued MAX_DATA frames: the sum of (position + 1) * limit. */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @param {bigint} i @param {bigint} acc @returns {bigint} */
function acr_quic__pendingDigest(fs, i, acc) {
  if ((fs === null)) {
    return acc;
  } else {
    return acr_quic__pendingDigest(tail(fs), al_wrap((i + 1n)), (() => {
      const __xar_m = head(fs);
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FMaxData")) {
        const v = __xar_m.limit;
        return al_wrap((acc + al_wrap((al_wrap((i + 1n)) * v))));
      }
      return acc;
    })());
  }
}

/** Run k PTO expiries. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} k @returns {AcrQuic__QConn} */
function acr_quic__debugPtos(c, k) {
  if ((k <= 0n)) {
    return c;
  } else {
    return acr_quic__debugPtos(acr_quic__onPto(c), al_wrap((k - 1n)));
  }
}

/**
 * Test hook: an established connection with application keys whose application space has packets 0,
 * step, 2*step, ... below n in flight (see debug-sent; the next packet number is n) processes frames as
 * the payload of one packet at time now, then runs ptos PTO expiries. Reports (err-code in-flight
 * bytes-in-flight largest-acked cwnd lost queued-frames pn-sum loss-deadline pto-deadline queued-digest)
 * of that space, pn-sum being the sum of the packet numbers still in flight.
 */
/** @param {AcrQuic__QuicConfig} cfg @param {bigint} n @param {bigint} step @param {readonly AcrQuic__QFrame[]} fs @param {bigint} now @param {bigint} ptos @returns {readonly bigint[]} */
function acr_quic__quicDebugAcks(cfg, n, step, fs, now, ptos) {
  const k = acr_quic__quicDeriveKeys(sha256("acr_quic debug acks"));
  const c0 = acr_quic__installKeys(acr_quic__qconnWithState(
    acr_quic__newConn(null, -1n, "", 0n, "peerscid", "ourscid1", "origdcid", cfg, sha256("acr_quic debug"), 0n, null),
    1n
  ), 2n, k, k);
  const sp = acr_quic__cspace(c0, 2n);
  const sent = acr_quic__debugSent(0n, n, acr_quic__imax(step, 1n), AcrQuic__SnTip());
  const c1 = acr_quic__qconnWithCc(
    acr_quic__cset(c0, 2n, acr_quic__qspaceWithNextPn(acr_quic__qspaceWithSent(sp, sent), n)),
    acr_quic__qcongWithBif(acr_quic__qconnCc(c0), acr_quic__sentBytes(acr_quic__snAll(sent, null), 0n))
  );
  const c = acr_quic__debugPtos(acr_quic__framesLoop(c1, 2n, fs, now), ptos);
  const sp2 = acr_quic__cspace(c, 2n);
  const left = acr_quic__snAll(acr_quic__qspaceSent(sp2), null);
  return [
    acr_quic__qconnErrCode(c),
    al_len(left),
    acr_quic__qcongBif(acr_quic__qconnCc(c)),
    acr_quic__qspaceLargestAcked(sp2),
    acr_quic__qcongCwnd(acr_quic__qconnCc(c)),
    acr_quic__qcntLost(acr_quic__qconnCnt(c)),
    al_len(acr_quic__qspacePending(sp2)),
    acr_quic__pnSum(left, 0n),
    acr_quic__lossDeadline(c, 2n),
    acr_quic__ptoDeadline(c, 2n),
    acr_quic__pendingDigest(acr_quic__qspacePending(sp2), 0n, 0n)
  ];
}

/** ACK frame for the received ranges of a space. */
// local
/** @param {AcrQuic__QSpace} sp @returns {AcrQuic__QFrame} */
function acr_quic__makeAck(sp) {
  return AcrQuic__FAck(0n, acr_quic__takeRanges(acr_quic__qspaceRxRanges(sp), 16n, null));
}

/** Take queued frames in order while they fit in room bytes; returns (taken-reversed . rest). */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @param {bigint} room @param {readonly AcrQuic__QFrame[]} acc @returns {[readonly AcrQuic__QFrame[], readonly AcrQuic__QFrame[]]} */
function acr_quic__takePending(fs, room, acc) {
  if ((fs === null)) {
    return cons(acc, null);
  } else {
    const n = al_len(acr_quic__quicEncodeFrame(head(fs)));
    if ((n > room)) {
      return cons(acc, fs);
    } else {
      return acr_quic__takePending(tail(fs), al_wrap((room - n)), cons(head(fs), acc));
    }
  }
}

/**
 * Fill room bytes with STREAM frames round-robin across streams, honouring stream and connection
 * credit; flow-blocked streams leave the queue until a MAX_DATA or MAX_STREAM_DATA arrives.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} room @param {readonly AcrQuic__QFrame[]} acc @param {bigint} tries @returns {[AcrQuic__QConn, readonly AcrQuic__QFrame[]]} */
function acr_quic__fillStreams(c, room, acc, tries) {
  const q = acr_quic__qconnSendq(c);
  if (((q === null) || (room < 48n) || (tries > 64n))) {
    return cons(c, acc);
  } else {
    const sid = head(q);
    const rest = tail(q);
    if ((!acr_quic__qconnStreams(c).has(sid))) {
      return acr_quic__fillStreams(acr_quic__qconnWithSendq(c, rest), room, acc, tries);
    } else {
      const st = acr_quic__qconnStreams(c).get(sid);
      const fl = acr_quic__qconnFlow(c);
      const buf = acr_quic__qstreamTxBuf(st);
      const blen = al_len(buf);
      const off = acr_quic__qstreamTxOff(st);
      const hdr = al_wrap((3n + al_wrap((acr_quic__quicVlqLen(sid) + acr_quic__quicVlqLen(off)))));
      const credit = acr_quic__imin(al_wrap((acr_quic__qstreamTxMax(st) - off)), al_wrap((acr_quic__qflowPeerMaxData(fl) - acr_quic__qflowTxData(fl))));
      const n = acr_quic__imax(0n, acr_quic__imin(acr_quic__imin(blen, credit), acr_quic__imin(1000n, al_wrap((room - hdr)))));
      const finNow = (
        al_truthy(acr_quic__qstreamTxFin(st))
          ? (al_bool((!al_truthy(acr_quic__qstreamTxFinSent(st)))) && al_bool((n === blen)))
          : null
      );
      if ((al_truthy(acr_quic__qstreamTxReset(st)) || ((n === 0n) && (!al_truthy(finNow))))) {
        return acr_quic__fillStreams(acr_quic__qconnWithSendq(c, rest), room, acc, al_wrap((tries + 1n)));
      } else {
        const st2 = acr_quic__qstreamWithTxFinSent(
          acr_quic__qstreamWithTxOff(acr_quic__qstreamWithTxBuf(st, al_sub(buf, n, blen)), al_wrap((off + n))),
          al_or(acr_quic__qstreamTxFinSent(st), () => finNow)
        );
        const more = acr_quic__streamSendable(st2);
        const c1 = acr_quic__qconnWithFlow(
          acr_quic__qconnWithSendq(
            acr_quic__putStream(c, st2),
            (al_truthy(more) ? append(rest, [sid]) : rest)
          ),
          acr_quic__qflowWithTxData(fl, al_wrap((acr_quic__qflowTxData(fl) + n)))
        );
        const c2 = (al_truthy(finNow) ? acr_quic__maybeGc(c1, sid) : c1);
        return acr_quic__fillStreams(c2, al_wrap((room - al_wrap((hdr + n)))), cons(AcrQuic__FStream(sid, off, al_sub(buf, 0n, n), finNow), acc), tries);
      }
    }
  }
}

/**
 * Choose the frames of the next packet in space i: ACK first, then queued frames, then stream data,
 * with ack-eliciting content limited by the congestion window unless PTO probes are owed.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @returns {[AcrQuic__QConn, readonly AcrQuic__QFrame[]]} */
function acr_quic__nextPacket(c, i) {
  const sp = acr_quic__cspace(c, i);
  const cc = acr_quic__qconnCc(c);
  const ack = (al_truthy(acr_quic__qspaceAckPending(sp)) ? [acr_quic__makeAck(sp)] : null);
  const room = al_wrap((((i === 2n) ? 1140n : 1080n) - ((ack === null) ? 0n : al_len(acr_quic__quicEncodeFrame(head(ack))))));
  const can = (
    al_bool((acr_quic__qcongProbes(cc) > 0n)) ||
    al_bool((al_wrap((acr_quic__qcongBif(cc) + 1200n)) <= acr_quic__qcongCwnd(cc)))
  );
  const sp1 = acr_quic__qspaceWithAckPending(sp, null);
  if ((!al_truthy(can))) {
    return cons(acr_quic__cset(c, i, sp1), ack);
  } else {
    const tp = acr_quic__takePending(acr_quic__qspacePending(sp1), room, null);
    const taken = head(tp);
    const used = al_len(acr_quic__quicEncodeFrames(taken));
    const c0 = acr_quic__cset(c, i, acr_quic__qspaceWithPending(sp1, tail(tp)));
    const c1 = acr_quic__qconnWithPathResps(
      c0,
      acr_quic__imax(0n, al_wrap((acr_quic__qconnPathResps(c0) - acr_quic__countPathResps(taken, 0n))))
    );
    if (((i === 2n) && (acr_quic__qconnState(c) === 1n))) {
      const fr = acr_quic__fillStreams(c1, al_wrap((room - used)), null, 0n);
      return cons(head(fr), append(ack, reverse(taken), reverse(tail(fr))));
    } else {
      return cons(c1, append(ack, reverse(taken)));
    }
  }
}

/** Protect frames as the next packet of space i and transmit it (unless simulated loss drops it). */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {readonly AcrQuic__QFrame[]} fs @param {bigint} now @caps !io @returns {AcrQuic__QConn} */
function acr_quic__sendPacket(c, i, fs, now) {
  const sp = acr_quic__cspace(c, i);
  const pn = acr_quic__qspaceNextPn(sp);
  const la = acr_quic__qspaceLargestAcked(sp);
  const elic = acr_quic__framesEliciting(fs);
  const raw = acr_quic__quicEncodeFrames(fs);
  const payload = ((i === 0n) ? acr_quic__padMin(raw, 1162n) : raw);
  const pkt = (
    (i === 2n)
      ? acr_quic__quicProtectShort(acr_quic__qconnDcid(c), pn, la, payload, acr_quic__qspaceTx(sp))
      : acr_quic__quicProtectLong(((i === 0n) ? 0n : 2n), acr_quic__qconnDcid(c), acr_quic__qconnScid(c), "", pn, la, payload, acr_quic__qspaceTx(sp))
  );
  const cnt = acr_quic__qconnCnt(c);
  const app = ((i === 2n) ? elic : null);
  const every = acr_quic__quicconfigDropEvery(acr_quic__qconnCfg(c));
  const drop = (
    al_truthy(app)
      ? (
        al_bool((every > 0n)) &&
        al_bool((al_mod(acr_quic__qcntAppElic(cnt), every) === al_wrap((every - 1n))))
      )
      : null
  );
  const _s = (
    al_truthy(drop)
      ? null
      : acr_net.acrUdpSendToOpt(acr_quic__qconnFd(c), acr_quic__qconnIp(c), acr_quic__qconnPort(c), pkt, 0n)
  );
  const cc = acr_quic__qconnCc(c);
  const sp2 = acr_quic__qspaceWithNextPn(
    (
      al_truthy(elic)
        ? acr_quic__qspaceWithSent(
          sp,
          acr_quic__snPut(acr_quic__qspaceSent(sp), acr_quic__makeQsent(pn, now, al_len(pkt), fs))
        )
        : sp
    ),
    al_wrap((pn + 1n))
  );
  const cc2 = (
    al_truthy(elic)
      ? acr_quic__qcongWithProbes(
        acr_quic__qcongWithBif(cc, al_wrap((acr_quic__qcongBif(cc) + al_len(pkt)))),
        acr_quic__imax(0n, al_wrap((acr_quic__qcongProbes(cc) - 1n)))
      )
      : cc
  );
  const cnt2 = acr_quic__qcntWithDropped(
    acr_quic__qcntWithAppElic(
      acr_quic__qcntWithSent(cnt, al_wrap((acr_quic__qcntSent(cnt) + 1n))),
      al_wrap((acr_quic__qcntAppElic(cnt) + (al_truthy(app) ? 1n : 0n)))
    ),
    al_wrap((acr_quic__qcntDropped(cnt) + (al_truthy(drop) ? 1n : 0n)))
  );
  return acr_quic__addTx(acr_quic__qconnWithCnt(acr_quic__qconnWithCc(acr_quic__cset(c, i, sp2), cc2), cnt2), al_len(pkt));
}

/**
 * Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
 * the anti-amplification check conservative.
 */
// local
/** @returns {bigint} */
function acr_quic__maxPkt() {
  return 1300n;
}

/**
 * Send packets in space i until nothing remains, the congestion window is full or the
 * anti-amplification budget could be exceeded by one more packet.
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} i @param {bigint} now @param {bigint} n @caps !io @returns {AcrQuic__QConn} */
function acr_quic__flushSpace(c, i, now, n) {
  if (((n >= 256n) ||
    (!(al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__cspace(c, i)))))) ||
    (!(al_truthy(acr_quic__ampOk(c, acr_quic__maxPkt())))))) {
    return c;
  } else {
    const r = acr_quic__nextPacket(c, i);
    const fs = tail(r);
    if ((fs === null)) {
      return head(r);
    } else {
      return acr_quic__flushSpace(acr_quic__sendPacket(head(r), i, fs, now), i, now, al_wrap((n + 1n)));
    }
  }
}

/** Discard the spaces flagged by the handshake once their final ACKs went out. */
// local
/** @param {AcrQuic__QConn} c @returns {AcrQuic__QConn} */
function acr_quic__applyDiscards(c) {
  const d = acr_quic__qconnDiscard(c);
  const c1 = (((d & 1n) === 1n) ? acr_quic__discardSpace(c, 0n) : c);
  const c2 = (((d & 2n) === 2n) ? acr_quic__discardSpace(c1, 1n) : c1);
  return acr_quic__qconnWithDiscard(c2, 0n);
}

/** Transmit everything that is ready in all spaces; closing connections only repeat their close. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} now @caps !io @returns {AcrQuic__QConn} */
function acr_quic__flush(c, now) {
  if ((acr_quic__qconnState(c) === 3n)) {
    return c;
  } else if ((acr_quic__qconnState(c) === 2n)) {
    if ((!al_truthy(acr_quic__qconnCloseDue(c)))) {
      return c;
    } else if ((!(al_truthy(acr_quic__ampOk(c, al_len(acr_quic__qconnCloseDgram(c))))))) {
      return acr_quic__qconnWithCloseDue(c, null);
    } else {
      acr_net.acrUdpSendToOpt(
        acr_quic__qconnFd(c),
        acr_quic__qconnIp(c),
        acr_quic__qconnPort(c),
        acr_quic__qconnCloseDgram(c),
        0n
      );
      return acr_quic__addTx(acr_quic__qconnWithCloseResends(
        acr_quic__qconnWithCloseDue(c, null),
        al_wrap((acr_quic__qconnCloseResends(c) + 1n))
      ), al_len(acr_quic__qconnCloseDgram(c)));
    }
  } else {
    return acr_quic__applyDiscards(acr_quic__flushSpace(acr_quic__flushSpace(acr_quic__flushSpace(c, 0n, now, 0n), 1n, now, 0n), 2n, now, 0n));
  }
}

/** Highest space with send keys, preferring 1-RTT for application closes. */
// local
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__closeSpace(c) {
  if (al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__qconnSp2(c))))) {
    if ((acr_quic__qconnState(c) === 1n)) {
      return 2n;
    } else if (al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__qconnSp1(c))))) {
      return 1n;
    } else {
      return 2n;
    }
  } else if (al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__qconnSp1(c))))) {
    return 1n;
  } else if (al_truthy(acr_quic__keysOk(acr_quic__qspaceTx(acr_quic__qconnSp0(c))))) {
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
/** @param {AcrQuic__QConn} c @param {boolean} app @param {bigint} code @param {string} reason @param {bigint} now @caps !io @returns {AcrQuic__QConn} */
function acr_quic__localClose(c, app, code, reason, now) {
  const i = acr_quic__closeSpace(c);
  const f = (
    (al_truthy(app) && (i === 2n))
      ? AcrQuic__FConnClose(true, code, 0n, reason)
      : AcrQuic__FConnClose(null, (al_truthy(app) ? 12n : code), 0n, reason)
  );
  const sp = ((i < 0n) ? acr_quic__cspace(c, 0n) : acr_quic__cspace(c, i));
  const pn = acr_quic__qspaceNextPn(sp);
  const la = acr_quic__qspaceLargestAcked(sp);
  const payload = (
    (i === 0n)
      ? acr_quic__padMin(acr_quic__quicEncodeFrame(f), 1162n)
      : acr_quic__quicEncodeFrame(f)
  );
  const pkt = ((i < 0n) ? "" : ((i === 2n) ? acr_quic__quicProtectShort(acr_quic__qconnDcid(c), pn, la, payload, acr_quic__qspaceTx(sp)) : acr_quic__quicProtectLong(((i === 0n) ? 0n : 2n), acr_quic__qconnDcid(c), acr_quic__qconnScid(c), "", pn, la, payload, acr_quic__qspaceTx(sp))));
  const sendable = ((al_len(pkt) > 0n) ? acr_quic__ampOk(c, al_len(pkt)) : null);
  const _s = (
    al_truthy(sendable)
      ? acr_net.acrUdpSendToOpt(acr_quic__qconnFd(c), acr_quic__qconnIp(c), acr_quic__qconnPort(c), pkt, 0n)
      : null
  );
  return acr_quic__addTx(acr_quic__qconnWithLocalCode(
    acr_quic__qconnWithCloseDgram(acr_quic__qconnWithState(c, 2n), pkt),
    code
  ), (al_truthy(sendable) ? al_len(pkt) : 0n));
}

/** Result of a read attempt: status 0 nothing yet, 1 data/FIN delivered, 2 error. */
class AcrQuic__RdRes {
  constructor(c, status, data, fin) {
    this.c = c;
    this.status = status;
    this.data = data;
    this.fin = fin;
    Object.freeze(this);
  }
}

/** Receive limit consumed + w, capped at the varint ceiling 2^60-1 instead of wrapping past it. */
// local
/** @param {bigint} consumed @param {bigint} w @returns {bigint} */
function acr_quic__windowEnd(consumed, w) {
  if ((w > al_wrap((acr_quic__vlqCeiling() - consumed)))) {
    return acr_quic__vlqCeiling();
  } else {
    return al_wrap((consumed + w));
  }
}

/**
 * Raise the stream and connection receive windows after the application consumed n bytes; a window already at the
 * varint ceiling stays there without queueing another MAX_STREAM_DATA or MAX_DATA frame.
 */
// local
/** @param {AcrQuic__QConn} c @param {AcrQuic__QStream} st @param {bigint} n @returns {AcrQuic__QConn} */
function acr_quic__consumeCredit(c, st, n) {
  const w = acr_quic__quicconfigMaxStreamData(acr_quic__qconnCfg(c));
  const cw = acr_quic__quicconfigMaxData(acr_quic__qconnCfg(c));
  const read = al_wrap((acr_quic__qstreamRxRead(st) + n));
  const smax = acr_quic__windowEnd(read, w);
  const bump = (
    al_bool((acr_quic__qstreamRxFin(st) < 0n)) &&
    (
      al_bool((al_wrap((acr_quic__qstreamRxMax(st) - read)) < acr_quic__imax(1n, al_wrap(al_div(w, 2n))))) &&
      al_bool((smax > acr_quic__qstreamRxMax(st)))
    )
  );
  const st2 = acr_quic__qstreamWithRxMax(
    acr_quic__qstreamWithRxRead(st, read),
    (al_truthy(bump) ? smax : acr_quic__qstreamRxMax(st))
  );
  const c1 = (
    al_truthy(bump)
      ? acr_quic__queueFrame(acr_quic__putStream(c, st2), 2n, AcrQuic__FMaxStreamData(acr_quic__qstreamId(st), smax))
      : acr_quic__putStream(c, st2)
  );
  const fl = acr_quic__qconnFlow(c1);
  const tot = al_wrap((acr_quic__qflowRxRead(fl) + n));
  const cmax = acr_quic__windowEnd(tot, cw);
  const cbump = (
    al_bool((al_wrap((acr_quic__qflowRxMaxData(fl) - tot)) < acr_quic__imax(1n, al_wrap(al_div(cw, 2n))))) &&
    al_bool((cmax > acr_quic__qflowRxMaxData(fl)))
  );
  const fl2 = acr_quic__qflowWithRxMaxData(
    acr_quic__qflowWithRxRead(fl, tot),
    (al_truthy(cbump) ? cmax : acr_quic__qflowRxMaxData(fl))
  );
  if (al_truthy(cbump)) {
    return acr_quic__queueFrame(acr_quic__qconnWithFlow(c1, fl2), 2n, AcrQuic__FMaxData(cmax));
  } else {
    return acr_quic__qconnWithFlow(c1, fl2);
  }
}

/** Deliver everything readable on stream sid. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @returns {AcrQuic__RdRes} */
function acr_quic__readReady(c, sid) {
  if ((!acr_quic__qconnStreams(c).has(sid))) {
    return acr_quic__makeRdres(c, 2n, "", null);
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    const fin = (
      al_bool((acr_quic__qstreamRxFin(st) >= 0n)) &&
      al_bool((acr_quic__qstreamRxOff(st) === acr_quic__qstreamRxFin(st)))
    );
    if ((acr_quic__qstreamRxReset(st) >= 0n)) {
      return acr_quic__makeRdres(c, 2n, "", null);
    } else if ((acr_quic__qstreamRxReadyLen(st) > 0n)) {
      const n = acr_quic__qstreamRxReadyLen(st);
      const data = bytesConcat(reverse(acr_quic__qstreamRxReady(st)));
      const st2 = acr_quic__qstreamWithFinDelivered(
        acr_quic__qstreamWithRxReadyLen(acr_quic__qstreamWithRxReady(st, null), 0n),
        fin
      );
      const c1 = acr_quic__consumeCredit(c, st2, n);
      return acr_quic__makeRdres((al_truthy(fin) ? acr_quic__maybeGc(c1, sid) : c1), 1n, data, fin);
    } else if (al_truthy(fin)) {
      return acr_quic__makeRdres(
        acr_quic__maybeGc(acr_quic__putStream(c, acr_quic__qstreamWithFinDelivered(st, true)), sid),
        1n,
        "",
        true
      );
    } else if ((acr_quic__qconnState(c) >= 2n)) {
      return acr_quic__makeRdres(c, 2n, "", null);
    } else if ((al_truthy(acr_quic__localSid(c, sid)) && al_truthy(acr_quic__uniSid(sid)))) {
      return acr_quic__makeRdres(c, 2n, "", null);
    } else {
      return acr_quic__makeRdres(c, 0n, "", null);
    }
  }
}

/** Answer or keep pending stream reads. */
// local
/** @param {AcrQuic__QConn} c @param {readonly AcrQuic__QPend[]} ps @param {readonly AcrQuic__QPend[]} keep @param {bigint} now @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__serviceReads(c, ps, keep, now) {
  if ((ps === null)) {
    return acr_quic__qconnWithReads(c, reverse(keep));
  } else {
    const p = head(ps);
    const r = acr_quic__readReady(c, acr_quic__qpendSid(p));
    const st = acr_quic__rdresStatus(r);
    if ((st === 1n)) {
      send(
        acr_quic__qpendReply(p),
        AcrQuic__QRData(acr_quic__qpendTag(p), acr_quic__rdresData(r), acr_quic__rdresFin(r), true)
      );
      return acr_quic__serviceReads(acr_quic__rdresC(r), tail(ps), keep, now);
    } else if ((st === 2n)) {
      send(acr_quic__qpendReply(p), AcrQuic__QRData(acr_quic__qpendTag(p), "", null, null));
      return acr_quic__serviceReads(acr_quic__rdresC(r), tail(ps), keep, now);
    } else if ((acr_quic__qpendDeadline(p) <= now)) {
      send(acr_quic__qpendReply(p), AcrQuic__QRData(acr_quic__qpendTag(p), "", null, true));
      return acr_quic__serviceReads(acr_quic__rdresC(r), tail(ps), keep, now);
    } else {
      return acr_quic__serviceReads(acr_quic__rdresC(r), tail(ps), cons(p, keep), now);
    }
  }
}

/** Hand newly opened peer streams to waiting accept-stream calls. */
// local
/** @param {AcrQuic__QConn} c @param {readonly AcrQuic__QPend[]} ps @param {readonly AcrQuic__QPend[]} keep @param {bigint} now @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__serviceAccepts(c, ps, keep, now) {
  if ((ps === null)) {
    return acr_quic__qconnWithAccepts(c, reverse(keep));
  } else {
    const p = head(ps);
    const ns = acr_quic__qconnNewStreams(c);
    if ((!(ns === null))) {
      send(acr_quic__qpendReply(p), AcrQuic__QRInt(acr_quic__qpendTag(p), head(ns)));
      return acr_quic__serviceAccepts(acr_quic__qconnWithNewStreams(c, tail(ns)), tail(ps), keep, now);
    } else if (((acr_quic__qconnState(c) >= 2n) || (acr_quic__qpendDeadline(p) <= now))) {
      send(acr_quic__qpendReply(p), AcrQuic__QRInt(acr_quic__qpendTag(p), -1n));
      return acr_quic__serviceAccepts(c, tail(ps), keep, now);
    } else {
      return acr_quic__serviceAccepts(c, tail(ps), cons(p, keep), now);
    }
  }
}

/** Answer handshake completion waiters. */
// local
/** @param {AcrQuic__QConn} c @param {readonly AcrQuic__QPend[]} ps @param {readonly AcrQuic__QPend[]} keep @param {bigint} now @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__serviceReadys(c, ps, keep, now) {
  if ((ps === null)) {
    return acr_quic__qconnWithReadys(c, reverse(keep));
  } else {
    const p = head(ps);
    if ((acr_quic__qconnState(c) === 1n)) {
      send(acr_quic__qpendReply(p), AcrQuic__QRBool(acr_quic__qpendTag(p), true));
      return acr_quic__serviceReadys(c, tail(ps), keep, now);
    } else if (((acr_quic__qconnState(c) >= 2n) || (acr_quic__qpendDeadline(p) <= now))) {
      send(acr_quic__qpendReply(p), AcrQuic__QRBool(acr_quic__qpendTag(p), null));
      return acr_quic__serviceReadys(c, tail(ps), keep, now);
    } else {
      return acr_quic__serviceReadys(c, tail(ps), cons(p, keep), now);
    }
  }
}

/** Answer every kind of pending call. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} now @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__service(c, now) {
  const c1 = acr_quic__serviceReads(c, acr_quic__qconnReads(c), null, now);
  const c2 = acr_quic__serviceAccepts(c1, acr_quic__qconnAccepts(c1), null, now);
  return acr_quic__serviceReadys(c2, acr_quic__qconnReadys(c2), null, now);
}

/** True when every byte queued on every stream was sent and acknowledged. */
// local
/** @param {AcrQuic__QConn} c @returns {boolean} */
function acr_quic__allAcked(c) {
  return (
    al_bool((acr_quic__qconnSendq(c) === null)) &&
    (
      al_bool((acr_quic__qspacePending(acr_quic__qconnSp2(c)) === null)) &&
      al_bool((acr_quic__snCount(acr_quic__qspaceSent(acr_quic__qconnSp2(c))) === 0n))
    )
  );
}

/** Number of open streams. */
// local
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__streamCount(c) {
  return al_len(mapKeys(acr_quic__qconnStreams(c)));
}

/** Snapshot connection statistics. */
// local
/** @param {AcrQuic__QConn} c @returns {AcrQuic__QuicStats} */
function acr_quic__statsOf(c) {
  const cc = acr_quic__qconnCc(c);
  const cnt = acr_quic__qconnCnt(c);
  return acr_quic__makeQuicstats(
    acr_quic__qconnState(c),
    acr_quic__qcongCwnd(cc),
    acr_quic__imin(acr_quic__qcongSsthresh(cc), 1000000000n),
    acr_quic__qcongBif(cc),
    acr_quic__qcntSent(cnt),
    acr_quic__qcntRecv(cnt),
    acr_quic__qcntLost(cnt),
    acr_quic__qcntRetx(cnt),
    acr_quic__qcntDropped(cnt),
    al_wrap(al_div(acr_quic__qcongSrtt(cc), 1000n)),
    acr_quic__qconnPeerCode(c),
    acr_quic__qconnLocalCode(c),
    acr_quic__streamCount(c)
  );
}

/** Open a local stream if the peer's stream limit allows; returns (conn . sid or -1). */
// local
/** @param {AcrQuic__QConn} c @param {boolean} bidi @returns {[AcrQuic__QConn, bigint]} */
function acr_quic__apiOpen(c, bidi) {
  const fl = acr_quic__qconnFlow(c);
  const n = (al_truthy(bidi) ? acr_quic__qflowNextBidi(fl) : acr_quic__qflowNextUni(fl));
  const lim = (al_truthy(bidi) ? acr_quic__qflowPeerMaxBidi(fl) : acr_quic__qflowPeerMaxUni(fl));
  const sid = al_wrap((al_wrap((n * 4n)) + al_wrap(((al_truthy(acr_quic__qconnClient(c)) ? 0n : 1n) + (al_truthy(bidi) ? 0n : 2n)))));
  if (((!(acr_quic__qconnState(c) === 1n)) || (n >= lim))) {
    return cons(c, -1n);
  } else {
    const st = acr_quic__newStream(sid, (al_truthy(bidi) ? acr_quic__qflowPeerSdBr(fl) : acr_quic__qflowPeerSdUni(fl)), (al_truthy(bidi) ? acr_quic__quicconfigMaxStreamData(acr_quic__qconnCfg(c)) : 0n));
    return cons(
      acr_quic__qconnWithFlow(
        acr_quic__putStream(c, st),
        (
          al_truthy(bidi)
            ? acr_quic__qflowWithNextBidi(fl, al_wrap((n + 1n)))
            : acr_quic__qflowWithNextUni(fl, al_wrap((n + 1n)))
        )
      ),
      sid
    );
  }
}

/** Buffer application data (and FIN) on a stream we may send on. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} sid @param {string} data @param {boolean} fin @returns {[AcrQuic__QConn, boolean]} */
function acr_quic__apiSend(c, sid, data, fin) {
  if (((!acr_quic__qconnStreams(c).has(sid)) || (!(acr_quic__qconnState(c) === 1n)))) {
    return cons(c, null);
  } else {
    const st = acr_quic__qconnStreams(c).get(sid);
    if ((al_truthy(acr_quic__qstreamTxFin(st)) ||
      al_truthy(acr_quic__qstreamTxReset(st)) ||
      (al_truthy(acr_quic__uniSid(sid)) && (!(al_truthy(acr_quic__localSid(c, sid))))))) {
      return cons(c, null);
    } else {
      return cons(
        acr_quic__enqueueSend(acr_quic__putStream(c, acr_quic__qstreamWithTxFin(acr_quic__qstreamWithTxBuf(st, (acr_quic__qstreamTxBuf(st) + data)), fin)), sid),
        true
      );
    }
  }
}

/** Absolute deadline tmo milliseconds after now. */
// local
/** @param {bigint} now @param {bigint} tmo @returns {bigint} */
function acr_quic__deadlineAfter(now, tmo) {
  return al_wrap((now + al_wrap((acr_quic__imax(0n, tmo) * 1000000n))));
}

/** Earliest pending-call deadline. */
// local
/** @param {readonly AcrQuic__QPend[]} ps @param {bigint} best @returns {bigint} */
function acr_quic__pendDeadline(ps, best) {
  if ((ps === null)) {
    return best;
  } else {
    return acr_quic__pendDeadline(tail(ps), acr_quic__dlMin(best, acr_quic__qpendDeadline(head(ps))));
  }
}

/** Next timer deadline: loss, PTO, call deadlines, idle and handshake timeouts, close drain and linger. */
// local
/** @param {AcrQuic__QConn} c @returns {bigint} */
function acr_quic__nextDeadline(c) {
  const calls = acr_quic__pendDeadline(acr_quic__qconnReads(c), acr_quic__pendDeadline(acr_quic__qconnAccepts(c), acr_quic__pendDeadline(acr_quic__qconnReadys(c), -1n)));
  const cr = acr_quic__qconnCloseReq(c);
  const crd = ((cr === null) ? -1n : acr_quic__qpendDeadline(cr));
  if ((acr_quic__qconnState(c) >= 2n)) {
    return acr_quic__dlMin(calls, acr_quic__qconnLinger(c));
  } else {
    return acr_quic__dlMin(acr_quic__dlMin(calls, crd), acr_quic__dlMin((
      (al_truthy(acr_quic__qconnClient(c)) || (!(acr_quic__qconnState(c) === 0n)))
        ? -1n
        : al_wrap((acr_quic__qconnBorn(c) + acr_quic__hsTimeoutNs(c)))
    ), acr_quic__dlMin(al_wrap((acr_quic__qconnLastRx(c) + al_wrap((acr_quic__quicconfigIdleMs(acr_quic__qconnCfg(c)) * 1000000n)))), acr_quic__dlMin(acr_quic__ptoAny(c), acr_quic__dlMin(acr_quic__lossDeadline(c, 0n), acr_quic__dlMin(acr_quic__lossDeadline(c, 1n), acr_quic__lossDeadline(c, 2n)))))));
  }
}

/** Timer expiry: time-threshold losses, PTO probes, idle timeout and the server handshake timeout. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} now @returns {AcrQuic__QConn} */
function acr_quic__onTimer(c, now) {
  if ((acr_quic__qconnState(c) >= 2n)) {
    return c;
  } else {
    const c1 = acr_quic__detectLoss(acr_quic__detectLoss(acr_quic__detectLoss(c, 0n, now), 1n, now), 2n, now);
    const pto = acr_quic__ptoAny(c1);
    const c2 = (((pto >= 0n) && (pto <= now)) ? acr_quic__onPto(c1) : c1);
    if (((al_wrap((now - acr_quic__qconnLastRx(c2))) >= al_wrap((acr_quic__quicconfigIdleMs(acr_quic__qconnCfg(c2)) * 1000000n))) ||
      ((!al_truthy(acr_quic__qconnClient(c2))) &&
        (acr_quic__qconnState(c2) === 0n) &&
        (al_wrap((now - acr_quic__qconnBorn(c2))) >= acr_quic__hsTimeoutNs(c2))))) {
      return acr_quic__qconnWithState(c2, 3n);
    } else {
      return c2;
    }
  }
}

/** Fail pending reads that can no longer complete and close requests once the connection closed. */
// local
/** @param {AcrQuic__QConn} c @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__finishCloseReq(c) {
  const cr = acr_quic__qconnCloseReq(c);
  if ((cr === null)) {
    return c;
  } else {
    send(acr_quic__qpendReply(cr), AcrQuic__QRBool(acr_quic__qpendTag(cr), true));
    return acr_quic__qconnWithCloseReq(c, null);
  }
}

/**
 * Apply fatal errors and graceful close requests, notify the endpoint and set the linger deadline
 * (1 s for server connections sharing the listener socket, 3 s for clients owning their socket).
 */
// local
/** @param {AcrQuic__QConn} c @param {bigint} now @caps (!io !actors) @returns {AcrQuic__QConn} */
function acr_quic__checkClose(c, now) {
  const cr = acr_quic__qconnCloseReq(c);
  const c1 = (((acr_quic__qconnErrCode(c) >= 0n) && (acr_quic__qconnState(c) < 2n)) ? acr_quic__localClose(c, null, acr_quic__qconnErrCode(c), acr_quic__qconnErrReason(c), now) : (((!(cr === null)) &&
    (acr_quic__qconnState(c) < 2n) &&
    ((acr_quic__qconnState(c) === 0n) ||
      al_truthy(acr_quic__allAcked(c)) ||
      (acr_quic__qpendDeadline(cr) <= now))) ? acr_quic__localClose(c, true, acr_quic__qconnCloseCode(c), acr_quic__qconnCloseReason(c), now) : c));
  const done = al_bool((acr_quic__qconnState(c1) >= 2n));
  const c2 = (al_truthy(done) ? acr_quic__finishCloseReq(c1) : c1);
  const ep = acr_quic__qconnEndpoint(c2);
  if ((al_truthy(done) && (acr_quic__qconnLinger(c2) === 0n))) {
    if ((ep === null)) {
      null;
    } else {
      send(
        ep,
        AcrQuic__QConnDown(
          (
            (acr_quic__qconnState(c2) === 2n)
              ? [acr_quic__qconnOdcid(c2)]
              : [acr_quic__qconnScid(c2), acr_quic__qconnOdcid(c2)]
          )
        )
      );
    }
    return acr_quic__qconnWithLinger(
      c2,
      al_wrap((now + (al_truthy(acr_quic__qconnClient(c2)) ? 3000000000n : 1000000000n)))
    );
  } else {
    return c2;
  }
}

/** Tell the endpoint a server connection is ready to be accepted (once). */
// local
/** @param {AcrQuic__QConn} c @caps !actors @returns {AcrQuic__QConn} */
function acr_quic__announce(c) {
  const ep = acr_quic__qconnEndpoint(c);
  if ((al_truthy(acr_quic__qconnAnnounced(c)) || (!(acr_quic__qconnState(c) === 1n)) || (ep === null))) {
    return c;
  } else {
    send(ep, AcrQuic__QConnUp(self()));
    return acr_quic__qconnWithAnnounced(c, true);
  }
}

/** Absorb further queued datagrams before flushing so one flush acknowledges a burst. */
// local
/** @param {AcrQuic__QConn} c @param {bigint} n @caps (!io !actors) @returns {AcrQuic__QConn} */
function acr_quic__drainDgrams(c, n) {
  if ((n >= 32n)) {
    return c;
  } else {
    const __xar_msg = recvTimeout(0n); // recv-match
    if (__xar_msg === null) {
      return c;
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QDgram")) {
        const d = __xar_m.data;
        const ip = __xar_m.ip;
        const port = __xar_m.port;
        return acr_quic__drainDgrams(acr_quic__onDgram(c, d, ip, port, sysTimeNs()), al_wrap((n + 1n)));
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
/** @param {AcrQuic__QConn} c @caps (!io !actors) @returns {string} */
function acr_quic__connExit(c) {
  acr_quic__service(c, al_wrap((sysTimeNs() + 1000000000000000n)));
  return sym("closed");
}

/** After any event: close handling, transmission, call servicing, then wait for the next event. */
// local
/** @param {AcrQuic__QConn} c @caps (!io !actors) @returns {string} */
function acr_quic__connStep(c) {
  const now = sysTimeNs();
  const c1 = acr_quic__checkClose(c, now);
  const c2 = acr_quic__announce(acr_quic__flush(c1, now));
  const c3 = acr_quic__service(c2, now);
  if (((acr_quic__qconnState(c3) >= 2n) &&
    (acr_quic__qconnLinger(c3) > 0n) &&
    (now >= acr_quic__qconnLinger(c3)))) {
    return acr_quic__connExit(c3);
  } else {
    return acr_quic__connLoop(c3);
  }
}

/**
 * Connection actor event loop (tail-recursive recv-match); now only sizes the wait, and every arm
 * reads the clock again after waking so receive times, RTT samples and call deadlines stay live.
 */
// local
/** @param {AcrQuic__QConn} c @caps (!io !actors) @returns {string} */
function acr_quic__connLoop(c) {
  const now = sysTimeNs();
  const dl = acr_quic__nextDeadline(c);
  const ms = (
    (dl < 0n)
      ? 60000n
      : acr_quic__imax(0n, acr_quic__imin(60000n, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999n)), 1000000n))))
  );
  const __xar_msg = recvTimeout(ms); // recv-match
  if (__xar_msg === null) {
    return acr_quic__connStep(acr_quic__onTimer(c, sysTimeNs()));
  } else {
    const __xar_m = __xar_msg[1];
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QDgram")) {
      const d = __xar_m.data;
      const ip = __xar_m.ip;
      const port = __xar_m.port;
      return acr_quic__connStep(acr_quic__drainDgrams(acr_quic__onDgram(c, d, ip, port, sysTimeNs()), 0n));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QOpen")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const bidi = __xar_m.bidi;
      const r = acr_quic__apiOpen(c, bidi);
      send(reply, AcrQuic__QRInt(tag, tail(r)));
      return acr_quic__connStep(head(r));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QSend")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const sid = __xar_m.sid;
      const data = __xar_m.data;
      const fin = __xar_m.fin;
      const r = acr_quic__apiSend(c, sid, data, fin);
      send(reply, AcrQuic__QRBool(tag, tail(r)));
      return acr_quic__connStep(head(r));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QRecv")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const sid = __xar_m.sid;
      const tmo = __xar_m.tmo;
      return acr_quic__connStep(acr_quic__qconnWithReads(
        c,
        append(
          acr_quic__qconnReads(c),
          [acr_quic__makeQpend(reply, tag, sid, acr_quic__deadlineAfter(sysTimeNs(), tmo))]
        )
      ));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QReset")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const sid = __xar_m.sid;
      const code = __xar_m.code;
      const ok = (
        al_bool((acr_quic__qconnState(c) === 1n)) &&
        (
          al_bool(acr_quic__qconnStreams(c).has(sid)) &&
          al_bool((!(al_truthy(acr_quic__uniSid(sid)) && (!(al_truthy(acr_quic__localSid(c, sid)))))))
        )
      );
      send(reply, AcrQuic__QRBool(tag, ok));
      return acr_quic__connStep((al_truthy(ok) ? acr_quic__resetLocal(c, sid, code) : c));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QAcceptStream")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const tmo = __xar_m.tmo;
      return acr_quic__connStep(acr_quic__qconnWithAccepts(
        c,
        append(
          acr_quic__qconnAccepts(c),
          [acr_quic__makeQpend(reply, tag, -1n, acr_quic__deadlineAfter(sysTimeNs(), tmo))]
        )
      ));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QWaitReady")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const tmo = __xar_m.tmo;
      return acr_quic__connStep(acr_quic__qconnWithReadys(
        c,
        append(
          acr_quic__qconnReadys(c),
          [acr_quic__makeQpend(reply, tag, -1n, acr_quic__deadlineAfter(sysTimeNs(), tmo))]
        )
      ));
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QClose")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      const code = __xar_m.code;
      const reason = __xar_m.reason;
      if (((acr_quic__qconnState(c) >= 2n) || (!(acr_quic__qconnCloseReq(c) === null)))) {
        send(reply, AcrQuic__QRBool(tag, true));
        return acr_quic__connStep(c);
      } else {
        return acr_quic__connStep(acr_quic__qconnWithCloseReason(
          acr_quic__qconnWithCloseCode(
            acr_quic__qconnWithCloseReq(
              c,
              acr_quic__makeQpend(reply, tag, -1n, acr_quic__deadlineAfter(sysTimeNs(), 2000n))
            ),
            code
          ),
          reason
        ));
      }
    }
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QInfo")) {
      const reply = __xar_m.reply;
      const tag = __xar_m.tag;
      send(reply, AcrQuic__QRInfo(tag, acr_quic__statsOf(c)));
      return acr_quic__connLoop(c);
    }
    return acr_quic__connLoop(c);
  }
}

/** Forward datagrams from the UDP socket to target until the owner exits or kills the reader. */
// local
/** @param {bigint} fd @param {Pid<AcrQuic__QMsg>} target @caps (!io !actors) @returns {string} */
function acr_quic__readerLoop(fd, target) {
  const r = acr_net.acrUdpRecvFromOpt(fd, 4096n, 100n);
  if ((r === null)) {
    null;
  } else {
    send(target, AcrQuic__QDgram(head(r), head(tail(r)), head(tail(tail(r)))));
  }
  const __xar_msg = recvTimeout(0n); // recv-match
  if (__xar_msg === null) {
    return acr_quic__readerLoop(fd, target);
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
/** @param {bigint} fd @param {Pid<AcrQuic__QMsg>} target @caps (!io !actors) @returns {string} */
function acr_quic__readerStart(fd, target) {
  monitor(target);
  return acr_quic__readerLoop(fd, target);
}

/**
 * Kill a monitored socket reader and wait for its :DOWN notice, re-sending the kill up to tries
 * times (2 s each); true only once the exit is confirmed, so callers close the socket only then.
 */
// local
/** @param {Pid<AcrQuic__QMsg>} rd @param {bigint} tries @caps (!io !actors) @returns {boolean} */
function acr_quic__stopReader(rd, tries) {
  if ((tries <= 0n)) {
    return null;
  } else {
    sup.exitActor(rd, sym("kill"));
    const __xar_msg = recvTimeout(2000n); // recv-match
    if (__xar_msg === null) {
      return acr_quic__stopReader(rd, al_wrap((tries - 1n)));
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
/** @param {Pid<AcrQuic__QMsg>} rd @param {bigint} fd @caps (!io !actors) @returns {boolean} */
function acr_quic__closeAfterReader(rd, fd) {
  if (al_truthy(acr_quic__stopReader(rd, 10n))) {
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
/** @param {bigint} fd @param {string} ip @param {bigint} port @param {AcrQuic__QuicConfig} cfg @param {string} seed @caps (!io !actors) @returns {string} */
function acr_quic__clientActor(fd, ip, port, cfg, seed) {
  const me = self();
  const rd = spawn(
    (() => {
      return acr_quic__readerStart(fd, me);
    }),
    null
  );
  const _m = monitor(rd);
  const dcid = al_sub((acr_quic__seedBytes(seed, "dcid")), 0n, 8n);
  const scid = al_sub((acr_quic__seedBytes(seed, "scid")), 0n, 8n);
  const c = acr_quic__newConn(true, fd, ip, port, dcid, scid, dcid, cfg, seed, sysTimeNs(), null);
  const r = acr_quic__connStep(acr_quic__clientStart(c));
  acr_quic__closeAfterReader(rd, fd);
  return r;
}

/** Server connection actor: created by the endpoint for a new client Initial. */
// local
/** @param {bigint} fd @param {string} ip @param {bigint} port @param {string} peerScid @param {string} odcid @param {string} scid @param {AcrQuic__QuicConfig} cfg @param {string} seed @param {Pid<AcrQuic__QMsg>} ep @caps (!io !actors) @returns {string} */
function acr_quic__serverActor(fd, ip, port, peerScid, odcid, scid, cfg, seed, ep) {
  return acr_quic__connLoop(acr_quic__newConn(null, fd, ip, port, peerScid, scid, odcid, cfg, seed, sysTimeNs(), ep));
}

/**
 * Listener state: socket, routing table DCID -> connection, monitored live server connection actors,
 * accept queue and waiters.
 */
class AcrQuic__QEp {
  constructor(fd, port, cfg, conns, live, ready, waiters, stopping, kills) {
    this.fd = fd;
    this.port = port;
    this.cfg = cfg;
    this.conns = conns;
    this.live = live;
    this.ready = ready;
    this.waiters = waiters;
    this.stopping = stopping;
    this.kills = kills;
    Object.freeze(this);
  }
}

/** Most concurrently live server connections per listener. */
// local
/** @returns {bigint} */
function acr_quic__maxServerConns() {
  return 512n;
}

/** True when any frame is a CRYPTO frame. */
// local
/** @param {readonly AcrQuic__QFrame[]} fs @returns {boolean} */
function acr_quic__hasCrypto(fs) {
  if ((fs === null)) {
    return null;
  } else {
    const __xar_m = head(fs);
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuic__FCrypto")) {
      return true;
    }
    return acr_quic__hasCrypto(tail(fs));
  }
}

/**
 * True when a new connection's first packet authenticates under the Initial keys of its DCID and
 * carries CRYPTO data; checked before any actor or routing entry exists for the connection.
 */
// local
/** @param {string} d @param {AcrQuic__QHdr} h @returns {boolean} */
function acr_quic__initialOk(d, h) {
  const k = acr_quic__quicDeriveKeys(head(acr_quic__quicInitialSecrets(acr_quic__qhdrDcid(h))));
  const up = acr_quic__quicUnprotect(d, h, k, -1n);
  const fs = ((up === null) ? null : acr_quic__quicDecodeFrames(acr_quic__qpacketPayload(up)));
  return ((!(fs === null)) ? acr_quic__hasCrypto(fs) : null);
}

/** Destination connection ID of a datagram's first packet, or "". */
// local
/** @param {string} d @returns {string} */
function acr_quic__dgramDcid(d) {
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
/** @param {AcrQuic__QEp} ep @param {string} d @param {string} ip @param {bigint} port @caps (!io !actors !fs-ro) @returns {AcrQuic__QEp} */
function acr_quic__epRoute(ep, d, ip, port) {
  const dcid = acr_quic__dgramDcid(d);
  const conns = acr_quic__qepConns(ep);
  if (conns.has(dcid)) {
    send(conns.get(dcid), AcrQuic__QDgram(d, ip, port));
    return ep;
  } else if (((!(acr_quic__qepStopping(ep) === null)) ||
    (al_len(d) < 1200n) ||
    (al_len(acr_quic__qepLive(ep)) >= acr_quic__maxServerConns()))) {
    return ep;
  } else {
    const h = acr_quic__quicParseHeader(d, 8n);
    if (((h === null) ||
      (!al_truthy(acr_quic__qhdrLong(h))) ||
      (!(acr_quic__qhdrPtype(h) === 0n)) ||
      (al_len(acr_quic__qhdrDcid(h)) < 8n) ||
      (!(al_truthy(acr_quic__initialOk(d, h)))))) {
      return ep;
    } else {
      const seed = acr_quic__randomSeed();
      const scid = al_sub((acr_quic__seedBytes(seed, "scid")), 0n, 8n);
      const me = self();
      const fd = acr_quic__qepFd(ep);
      const cfg = acr_quic__qepCfg(ep);
      const pscid = acr_quic__qhdrScid(h);
      const pid = spawn(
        (() => {
          return acr_quic__serverActor(fd, ip, port, pscid, dcid, scid, cfg, seed, me);
        }),
        null
      );
      monitor(pid);
      send(pid, AcrQuic__QDgram(d, ip, port));
      return acr_quic__qepWithLive(
        acr_quic__qepWithConns(ep, mapPut(mapPut(conns, dcid, pid), scid, pid)),
        mapPut(acr_quic__qepLive(ep), pid, 1n)
      );
    }
  }
}

/** Routing keys of the table that point at pid. */
// local
/** @param {ReadonlyMap<string, Pid<AcrQuic__QMsg>>} conns @param {readonly string[]} ks @param {Pid<AcrQuic__QMsg>} p @param {readonly string[]} acc @returns {readonly string[]} */
function acr_quic__keysOf(conns, ks, p, acc) {
  if ((ks === null)) {
    return acc;
  } else if (al_equal(conns.get(head(ks)), p)) {
    return acr_quic__keysOf(conns, tail(ks), p, cons(head(ks), acc));
  } else {
    return acr_quic__keysOf(conns, tail(ks), p, acc);
  }
}

/** Remove a dead server connection pid from the pending accept queue. */
// local
/** @param {readonly Pid<AcrQuic__QMsg>[]} ps @param {Pid<AcrQuic__QMsg>} p @param {readonly Pid<AcrQuic__QMsg>[]} acc @returns {readonly Pid<AcrQuic__QMsg>[]} */
function acr_quic__dropPid(ps, p, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else if (al_equal(head(ps), p)) {
    return acr_quic__dropPid(tail(ps), p, acc);
  } else {
    return acr_quic__dropPid(tail(ps), p, cons(head(ps), acc));
  }
}

/** A server connection actor exited: forget it, remove it from the ready queue and drop its routing keys. */
// local
/** @param {AcrQuic__QEp} ep @param {Pid<AcrQuic__QMsg>} p @returns {AcrQuic__QEp} */
function acr_quic__epDown(ep, p) {
  const conns = acr_quic__qepConns(ep);
  const live = acr_quic__qepLive(ep);
  return acr_quic__qepWithReady(
    acr_quic__qepWithLive(
      acr_quic__qepWithConns(
        ep,
        acr_quic__epForget(conns, acr_quic__keysOf(conns, mapKeys(conns), p, null))
      ),
      (live.has(p) ? mapDel(live, p) : live)
    ),
    acr_quic__dropPid(acr_quic__qepReady(ep), p, null)
  );
}

/** Remove routing entries of a closed connection. */
// local
/** @param {ReadonlyMap<string, Pid<AcrQuic__QMsg>>} conns @param {readonly string[]} cids @returns {ReadonlyMap<string, Pid<AcrQuic__QMsg>>} */
function acr_quic__epForget(conns, cids) {
  if ((cids === null)) {
    return conns;
  } else {
    return acr_quic__epForget((conns.has(head(cids)) ? mapDel(conns, head(cids)) : conns), tail(cids));
  }
}

/** Match ready connections with accept waiters and expire waiters. */
// local
/** @param {AcrQuic__QEp} ep @param {readonly AcrQuic__QPend[]} ws @param {readonly AcrQuic__QPend[]} keep @param {bigint} now @caps !actors @returns {AcrQuic__QEp} */
function acr_quic__epService(ep, ws, keep, now) {
  if ((ws === null)) {
    return acr_quic__qepWithWaiters(ep, reverse(keep));
  } else {
    const w = head(ws);
    const rd = acr_quic__qepReady(ep);
    if ((!(rd === null))) {
      send(acr_quic__qpendReply(w), AcrQuic__QRConn(acr_quic__qpendTag(w), head(rd)));
      return acr_quic__epService(acr_quic__qepWithReady(ep, tail(rd)), tail(ws), keep, now);
    } else if ((acr_quic__qpendDeadline(w) <= now)) {
      send(acr_quic__qpendReply(w), AcrQuic__QRConn(acr_quic__qpendTag(w), null));
      return acr_quic__epService(ep, tail(ws), keep, now);
    } else {
      return acr_quic__epService(ep, tail(ws), cons(w, keep), now);
    }
  }
}

/** Force-kill every still-live server connection actor (their :DOWN notices drain qep-live). */
// local
/** @param {readonly Pid<AcrQuic__QMsg>[]} ps @caps !actors @returns {boolean} */
function acr_quic__epKillAll(ps) {
  if ((ps === null)) {
    return true;
  } else {
    sup.exitActor(head(ps), sym("kill"));
    return acr_quic__epKillAll(tail(ps));
  }
}

/** Close every connection still routed by the endpoint. */
// local
/** @param {readonly Pid<AcrQuic__QMsg>[]} ps @param {readonly Pid<AcrQuic__QMsg>[]} seen @caps !actors @returns {boolean} */
function acr_quic__epCloseAll(ps, seen) {
  if ((ps === null)) {
    return true;
  } else if (al_truthy(member(head(ps), seen))) {
    return acr_quic__epCloseAll(tail(ps), seen);
  } else {
    send(head(ps), AcrQuic__QClose(self(), 0n, 0n, "listener closed"));
    return acr_quic__epCloseAll(tail(ps), cons(head(ps), seen));
  }
}

/**
 * Endpoint event loop (message arms re-read the clock after waking); after QStop it waits for every server connection actor to exit, force-killing
 * lingering ones at each soft deadline (up to 10 rounds of 2 s), and closes the shared socket only
 * once every connection actor and the reader confirmed their exit with :DOWN.
 */
// local
/** @param {AcrQuic__QEp} ep @param {Pid<AcrQuic__QMsg>} rd @caps (!io !actors !fs-ro) @returns {string} */
function acr_quic__epLoop(ep, rd) {
  const now = sysTimeNs();
  const st = acr_quic__qepStopping(ep);
  const dl = acr_quic__dlMin(acr_quic__pendDeadline(acr_quic__qepWaiters(ep), -1n), ((st === null) ? -1n : acr_quic__qpendDeadline(st)));
  const ms = (
    (dl < 0n)
      ? 60000n
      : acr_quic__imax(0n, acr_quic__imin(60000n, al_wrap(al_div(al_wrap((al_wrap((dl - now)) + 999999n)), 1000000n))))
  );
  if (((!(st === null)) &&
    ((al_len(acr_quic__qepLive(ep)) === 0n) ||
      ((acr_quic__qpendDeadline(st) <= now) && (acr_quic__qepKills(ep) >= 10n))))) {
    const clean = ((al_len(acr_quic__qepLive(ep)) === 0n) ? acr_quic__stopReader(rd, 10n) : null);
    if (al_truthy(clean)) {
      acr_net.acrUdpClose(acr_quic__qepFd(ep));
    }
    acr_quic__epService(acr_quic__qepWithReady(ep, null), acr_quic__qepWaiters(ep), null, al_wrap((now + 1000000000000000n)));
    send(acr_quic__qpendReply(st), AcrQuic__QRBool(acr_quic__qpendTag(st), clean));
    return sym("stopped");
  } else if (((!(st === null)) && (acr_quic__qpendDeadline(st) <= now))) {
    acr_quic__epKillAll(mapKeys(acr_quic__qepLive(ep)));
    return acr_quic__epLoop(acr_quic__qepWithKills(
      acr_quic__qepWithStopping(
        ep,
        acr_quic__makeQpend(
          acr_quic__qpendReply(st),
          acr_quic__qpendTag(st),
          -1n,
          acr_quic__deadlineAfter(now, 2000n)
        )
      ),
      al_wrap((acr_quic__qepKills(ep) + 1n))
    ), rd);
  } else {
    const __xar_msg = recvTimeout(ms); // recv-match
    if (__xar_msg === null) {
      return acr_quic__epLoop(acr_quic__epService(ep, acr_quic__qepWaiters(ep), null, sysTimeNs()), rd);
    } else {
      const __xar_m = __xar_msg[1];
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QDgram")) {
        const d = __xar_m.data;
        const ip = __xar_m.ip;
        const port = __xar_m.port;
        return acr_quic__epLoop(acr_quic__epRoute(ep, d, ip, port), rd);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QConnUp")) {
        const p = __xar_m.conn;
        return acr_quic__epLoop(acr_quic__epService(acr_quic__qepWithReady(ep, append(acr_quic__qepReady(ep), [p])), acr_quic__qepWaiters(ep), null, sysTimeNs()), rd);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QConnDown")) {
        const cids = __xar_m.cids;
        return acr_quic__epLoop(acr_quic__qepWithConns(ep, acr_quic__epForget(acr_quic__qepConns(ep), cids)), rd);
      }
      if ((isPair(__xar_m) && (head(__xar_m) === sym("down")) && (isPair(tail(__xar_m)) && true && (isPair(tail(tail(__xar_m))) && true && (tail(tail(tail(__xar_m))) === null))))) {
        const p = head(tail(__xar_m));
        return acr_quic__epLoop(acr_quic__epDown(ep, p), rd);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QInfo")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        send(reply, AcrQuic__QRInt(tag, al_len(acr_quic__qepLive(ep))));
        return acr_quic__epLoop(ep, rd);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QAccept")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        const tmo = __xar_m.tmo;
        const t1 = sysTimeNs();
        return acr_quic__epLoop(acr_quic__epService(ep, append(
          acr_quic__qepWaiters(ep),
          [acr_quic__makeQpend(reply, tag, -1n, acr_quic__deadlineAfter(t1, tmo))]
        ), null, t1), rd);
      }
      if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m._tag === "AcrQuic__QStop")) {
        const reply = __xar_m.reply;
        const tag = __xar_m.tag;
        if ((!(acr_quic__qepStopping(ep) === null))) {
          send(reply, AcrQuic__QRBool(tag, null));
          return acr_quic__epLoop(ep, rd);
        } else {
          acr_quic__epCloseAll(mapKeys(acr_quic__qepLive(ep)), null);
          return acr_quic__epLoop(acr_quic__qepWithStopping(
            ep,
            acr_quic__makeQpend(reply, tag, -1n, acr_quic__deadlineAfter(sysTimeNs(), 3000n))
          ), rd);
        }
      }
      return acr_quic__epLoop(ep, rd);
    }
  }
}

/** Endpoint actor entry: spawn the socket reader, then serve. */
// local
/** @param {bigint} fd @param {bigint} port @param {AcrQuic__QuicConfig} cfg @caps (!io !actors !fs-ro) @returns {string} */
function acr_quic__epStart(fd, port, cfg) {
  const me = self();
  const rd = spawn(
    (() => {
      return acr_quic__readerStart(fd, me);
    }),
    null
  );
  monitor(rd);
  return acr_quic__epLoop(acr_quic__makeQep(fd, port, cfg, new Map(), new Map(), null, null, null, 0n), rd);
}

/** Unique tag for correlating one call with its reply. */
// local
/** @caps !io @returns {bigint} */
function acr_quic__callTag() {
  return sysTimeNs();
}

/** Bind a UDP socket on host:port (port 0 picks an ephemeral port) and start a QUIC listener. */
/** @param {string} host @param {bigint} port @param {AcrQuic__QuicConfig} cfg @caps (!io !actors !fs-ro) @returns {(AcrQuic__QuicListener | null)} */
function acr_quic__quicListen(host, port, cfg) {
  const b = acr_net.acrUdpBindOpt(host, port);
  if ((b === null)) {
    return null;
  } else {
    const fd = head(b);
    const p = tail(b);
    const pid = spawn(
      (() => {
        return acr_quic__epStart(fd, p, cfg);
      }),
      null
    );
    return acr_quic__makeQuiclistener(pid, p, fd);
  }
}

/** Bound UDP port of a listener. */
/** @param {AcrQuic__QuicListener} l @returns {bigint} */
function acr_quic__quicListenerPort(l) {
  return acr_quic__quiclistenerPort(l);
}

/** Ask the listener for the next established connection; the reply is (QRConn tag conn-or-nil). */
/** @param {AcrQuic__QuicListener} l @param {bigint} tag @param {bigint} tmo @caps !actors @returns {boolean} */
function acr_quic__quicAcceptAsync(l, tag, tmo) {
  return send(acr_quic__quiclistenerPid(l), AcrQuic__QAccept(self(), tag, tmo));
}

/** Wait for a reply whose first field matches the request tag, or use the timeout result. */
// macro
function acr_quic__quicAwait(tag, wait, reply, result, timedOut) {
  return [sym("recv-match"), [reply, sym(":when"), [sym("fx="), head(tail(reply)), tag], result], [[sym(":after"), wait], timedOut]];
}

/** Wait up to tmo ms for the next established server connection. */
/** @param {AcrQuic__QuicListener} l @param {bigint} tmo @caps (!io !actors) @returns {(AcrQuic__QuicConn | null)} */
function acr_quic__quicAccept(l, tmo) {
  const tag = acr_quic__callTag();
  acr_quic__quicAcceptAsync(l, tag, tmo);
  return acr_quic__quicAwait(tag, al_wrap((tmo + 5000n)), AcrQuic__QRConn(tg, p), (al_truthy(pidp(p)) ? acr_quic__makeQuicconn(p, null) : null), null);
}

/**
 * Number of live server connection actors of a listener (handshaking, established or lingering),
 * or -1 when the listener does not answer.
 */
/** @param {AcrQuic__QuicListener} l @caps (!io !actors) @returns {bigint} */
function acr_quic__quicListenerConns(l) {
  const tag = acr_quic__callTag();
  send(acr_quic__quiclistenerPid(l), AcrQuic__QInfo(self(), tag));
  return acr_quic__quicAwait(tag, 5000n, AcrQuic__QRInt(tg, v), v, -1n);
}

/**
 * Close every connection of the listener, stop it and release its socket; true only when every
 * connection actor and the reader confirmed their exit before the socket was closed.
 */
/** @param {AcrQuic__QuicListener} l @caps (!io !actors) @returns {boolean} */
function acr_quic__quicListenerClose(l) {
  const tag = acr_quic__callTag();
  send(acr_quic__quiclistenerPid(l), AcrQuic__QStop(self(), tag));
  return acr_quic__quicAwait(tag, 60000n, AcrQuic__QRBool(tg, ok), ok, null);
}

/** Connect to host:port (IP literal or "localhost") and complete the authenticated handshake. */
/** @param {string} host @param {bigint} port @param {AcrQuic__QuicConfig} cfg @param {bigint} tmo @caps (!io !actors !fs-ro) @returns {(AcrQuic__QuicConn | null)} */
function acr_quic__quicConnect(host, port, cfg, tmo) {
  const ip = (al_equal(host, "localhost") ? "127.0.0.1" : host);
  const v6 = al_bool((bytesFindByte(ip, 0n, 58n) >= 0n));
  const b = acr_net.acrUdpBindOpt((al_truthy(v6) ? "::" : "0.0.0.0"), 0n);
  if ((b === null)) {
    return null;
  } else {
    const fd = head(b);
    const seed = acr_quic__randomSeed();
    const pid = spawn(
      (() => {
        return acr_quic__clientActor(fd, ip, port, cfg, seed);
      }),
      null
    );
    const tag = acr_quic__callTag();
    send(pid, AcrQuic__QWaitReady(self(), tag, tmo));
    const ok = acr_quic__quicAwait(tag, al_wrap((tmo + 5000n)), AcrQuic__QRBool(tg, ok), ok, null);
    if (al_truthy(ok)) {
      return acr_quic__makeQuicconn(pid, true);
    } else {
      const ctag = acr_quic__callTag();
      acr_quic__callBool(acr_quic__makeQuicconn(pid, true), AcrQuic__QClose(self(), ctag, 0n, "connect failed"), ctag, 3000n);
      return null;
    }
  }
}

/** Send a request and wait for its QRInt reply. */
// local
/** @param {AcrQuic__QuicConn} c @param {AcrQuic__QMsg} msg @param {bigint} tag @param {bigint} wait @caps (!io !actors) @returns {bigint} */
function acr_quic__callInt(c, msg, tag, wait) {
  send(acr_quic__quicconnPid(c), msg);
  return acr_quic__quicAwait(tag, wait, AcrQuic__QRInt(tg, v), v, -1n);
}

/** Send a request and wait for its QRBool reply. */
// local
/** @param {AcrQuic__QuicConn} c @param {AcrQuic__QMsg} msg @param {bigint} tag @param {bigint} wait @caps (!io !actors) @returns {boolean} */
function acr_quic__callBool(c, msg, tag, wait) {
  send(acr_quic__quicconnPid(c), msg);
  return acr_quic__quicAwait(tag, wait, AcrQuic__QRBool(tg, v), v, null);
}

/** Open a bidirectional (bidi t) or unidirectional stream; returns its id or -1. */
/** @param {AcrQuic__QuicConn} c @param {boolean} bidi @caps (!io !actors) @returns {bigint} */
function acr_quic__quicOpenStream(c, bidi) {
  const tag = acr_quic__callTag();
  return acr_quic__callInt(c, AcrQuic__QOpen(self(), tag, bidi), tag, 10000n);
}

/** Queue data (and optionally FIN) on a stream; returns nil if the stream cannot send. */
/** @param {AcrQuic__QuicConn} c @param {bigint} sid @param {string} data @param {boolean} fin @caps (!io !actors) @returns {boolean} */
function acr_quic__quicStreamSend(c, sid, data, fin) {
  const tag = acr_quic__callTag();
  return acr_quic__callBool(c, AcrQuic__QSend(self(), tag, sid, data, fin), tag, 10000n);
}

/** Receive available stream data: (data . fin), ("" . nil) on timeout, nil on reset/close/error. */
/** @param {AcrQuic__QuicConn} c @param {bigint} sid @param {bigint} tmo @caps (!io !actors) @returns {([string, boolean] | null)} */
function acr_quic__quicStreamRecv(c, sid, tmo) {
  const tag = acr_quic__callTag();
  send(acr_quic__quicconnPid(c), AcrQuic__QRecv(self(), tag, sid, tmo));
  return acr_quic__quicAwait(tag, al_wrap((tmo + 5000n)), AcrQuic__QRData(tg, d, fin, ok), (al_truthy(ok) ? cons(d, fin) : null), null);
}

/** Abort sending on a stream with RESET_STREAM and an application error code. */
/** @param {AcrQuic__QuicConn} c @param {bigint} sid @param {bigint} code @caps (!io !actors) @returns {boolean} */
function acr_quic__quicStreamReset(c, sid, code) {
  const tag = acr_quic__callTag();
  return acr_quic__callBool(c, AcrQuic__QReset(self(), tag, sid, code), tag, 10000n);
}

/** Ask for the next peer-initiated stream; the reply is (QRInt tag sid-or--1). */
/** @param {AcrQuic__QuicConn} c @param {bigint} tag @param {bigint} tmo @caps !actors @returns {boolean} */
function acr_quic__quicAcceptStreamAsync(c, tag, tmo) {
  return send(acr_quic__quicconnPid(c), AcrQuic__QAcceptStream(self(), tag, tmo));
}

/** Wait up to tmo ms for the next peer-initiated stream id, or -1. */
/** @param {AcrQuic__QuicConn} c @param {bigint} tmo @caps (!io !actors) @returns {bigint} */
function acr_quic__quicAcceptStream(c, tmo) {
  const tag = acr_quic__callTag();
  return acr_quic__callInt(c, AcrQuic__QAcceptStream(self(), tag, tmo), tag, al_wrap((tmo + 5000n)));
}

/**
 * Gracefully close: wait (up to 2 s) for queued stream data to be acknowledged, then send an
 * application CONNECTION_CLOSE with code and reason.
 */
/** @param {AcrQuic__QuicConn} c @param {bigint} code @param {string} reason @caps (!io !actors) @returns {boolean} */
function acr_quic__quicClose(c, code, reason) {
  const tag = acr_quic__callTag();
  return acr_quic__callBool(c, AcrQuic__QClose(self(), tag, code, reason), tag, 10000n);
}

/** Snapshot of congestion, loss and close statistics, or nil if the connection actor is gone. */
/** @param {AcrQuic__QuicConn} c @caps (!io !actors) @returns {(AcrQuic__QuicStats | null)} */
function acr_quic__quicStats(c) {
  const tag = acr_quic__callTag();
  send(acr_quic__quicconnPid(c), AcrQuic__QInfo(self(), tag));
  return acr_quic__quicAwait(tag, 5000n, AcrQuic__QRInfo(tg, info), info, null);
}


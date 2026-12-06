// [Alien pure view (js) | 119 fns, 9 structs | 2 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

// module acr_quic_wire

// export: b1, be32, rd24, rd32, be-int, zeros, xor-bytes, ct-eq, imin, imax, hex-loop, unhex, hexc, vlq-ceiling, vlq-encode, vlq, vlq-size-at, vlq-ok, vlq-at, vlq-decode, vlqs, pn-bytes, enc-ack, max-stream-count, zero-run, stream-count-at, dec-ack-ranges, dec-lenbytes, pn-nonce, hp-mask, pad-min, reserved-set, qsent, make-qsent, qsent-pn, qsent-time, qsent-size, qsent-frames, chunktree, cktip, senttree, sntip, qstream, make-qstream, qstream-id, qstream-tx-buf, qstream-tx-off, qstream-tx-fin, qstream-tx-fin-sent, qstream-tx-max, qstream-tx-reset, qstream-rx-chunks, qstream-rx-off, qstream-rx-ready, qstream-rx-ready-len, qstream-rx-fin, qstream-rx-high, qstream-rx-max, qstream-rx-read, qstream-rx-reset, qstream-fin-delivered, qstream-with-tx-buf, qstream-with-tx-off, qstream-with-tx-fin, qstream-with-tx-fin-sent, qstream-with-tx-max, qstream-with-tx-reset, qstream-with-rx-chunks, qstream-with-rx-ready, qstream-with-rx-ready-len, qstream-with-rx-fin, qstream-with-rx-max, qstream-with-rx-read, qstream-with-rx-reset, qstream-with-fin-delivered, qcong, make-qcong, qcong-cwnd, qcong-ssthresh, qcong-bif, qcong-srtt, qcong-pto-count, qcong-probes, qcong-with-bif, qcong-with-pto-count, qcong-with-probes, qflow, make-qflow, qflow-peer-max-data, qflow-tx-data, qflow-rx-max-data, qflow-rx-data, qflow-rx-read, qflow-peer-sd-bl, qflow-peer-sd-br, qflow-peer-sd-uni, qflow-peer-max-bidi, qflow-peer-max-uni, qflow-next-bidi, qflow-next-uni, qflow-peer-bidi-count, qflow-peer-uni-count, qflow-our-max-bidi, qflow-our-max-uni, qflow-peer-bidi-closed, qflow-peer-uni-closed, qflow-with-peer-max-data, qflow-with-tx-data, qflow-with-rx-max-data, qflow-with-rx-data, qflow-with-rx-read, qflow-with-peer-max-bidi, qflow-with-peer-max-uni, qflow-with-next-bidi, qflow-with-next-uni, qflow-with-peer-bidi-count, qflow-with-peer-uni-count, qflow-with-our-max-bidi, qflow-with-our-max-uni, qflow-with-peer-bidi-closed, qflow-with-peer-uni-closed, qcnt, make-qcnt, qcnt-sent, qcnt-recv, qcnt-lost, qcnt-retx, qcnt-dropped, qcnt-app-elic, qcnt-with-sent, qcnt-with-recv, qcnt-with-lost, qcnt-with-retx, qcnt-with-dropped, qcnt-with-app-elic, qhs, make-qhs, qhs-priv, qhs-pub, qhs-random, qhs-transcript, qhs-hs-secret, qhs-c-hs, qhs-s-hs, qhs-peer-key, qhs-step, qhs-with-transcript, qhs-with-hs-secret, qhs-with-c-hs, qhs-with-s-hs, qhs-with-peer-key, qhs-with-step, new-stream, seed-bytes, random-seed, sent-bytes, take-ranges, ranges-add-loop, drop-ranges, ranges-has, rxins, rxins-chunks, rxins-off, rxins-data, rxins-ok, stream-chunk-cap, crypto-chunk-cap, ck-count, ck-bytes, reasm-insert, chunks-len, rev-onto, tp-int, tp-bytes, decode-tp, peer-tp-flow, hs-wrap, hs-secrets, ap-secrets, finished-mac, cv-content, alpn-bytes, sn-count, sn-tmax, sn-put, sn-get, sn-min, sn-drop-min, sn-del, sn-range-desc, sn-all, loss-delay, pto-period, rtt-update, cc-on-ack, cc-on-loss, acked-packets, lost-packets, loss-deadline-loop, dl-min, uni-sid, stream-sendable, drop-sid, max-path-resps, pn-sum, max-pkt, deadline-after, max-server-conns, dgram-dcid, call-tag

// import acr_tls as tls

/** Encode the low 8 bits of v as one byte. */
/** @param {bigint} v @returns {string} */
function acr_quic_wire__b1(v) {
  return bytesByte((v & 255n));
}

/** Encode the low 16 bits of v big-endian. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_wire__be16(v) {
  return (acr_quic_wire__b1((v >> 8n)) + acr_quic_wire__b1(v));
}

/** Encode the low 24 bits of v big-endian (handshake message lengths). */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_wire__be24(v) {
  return (acr_quic_wire__b1((v >> 16n)) + acr_quic_wire__b1((v >> 8n)) + acr_quic_wire__b1(v));
}

/** Encode the low 32 bits of v big-endian. */
/** @param {bigint} v @returns {string} */
function acr_quic_wire__be32(v) {
  return (acr_quic_wire__be16((v >> 16n)) + acr_quic_wire__be16(v));
}

/** Encode a non-negative fixnum as 8 big-endian bytes (AEAD nonce packet number). */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_wire__be64(v) {
  return (acr_quic_wire__be32((v >> 32n)) + acr_quic_wire__be32(v));
}

/** Read a big-endian 24-bit integer at offset i. */
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic_wire__rd24(s, i) {
  return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
}

/** Read a big-endian 32-bit integer at offset i. */
/** @param {string} s @param {bigint} i @returns {bigint} */
function acr_quic_wire__rd32(s, i) {
  return (al_wrap((acr_quic_wire__rd24(s, i) << 8n)) | al_at(s, al_wrap((i + 3n))));
}

/** Fold a bounded big-endian byte span into an integer for packet numbers and varints. */
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc @returns {bigint} */
function acr_quic_wire__beInt(s, i, end, acc) {
  if ((i >= end)) {
    return acc;
  } else {
    return acr_quic_wire__beInt(s, al_wrap((i + 1n)), end, (al_wrap((acc << 8n)) | al_at(s, i)));
  }
}

/** Accumulate n copies of byte b into chunk list acc. */
// local
/** @param {bigint} n @param {string} b @param {readonly string[]} acc @returns {string} */
function acr_quic_wire__repLoop(n, b, acc) {
  if ((n <= 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic_wire__repLoop(al_wrap((n - 1n)), b, cons(b, acc));
  }
}

/** Build n zero bytes for padding, nonces and HKDF inputs. */
/** @param {bigint} n @returns {string} */
function acr_quic_wire__zeros(n) {
  if ((n <= 0n)) {
    return "";
  } else {
    return acr_quic_wire__zerosPos(n);
  }
}

/** n > 0 zero bytes built from 8-byte chunks. */
// local
/** @param {bigint} n @returns {string} */
function acr_quic_wire__zerosPos(n) {
  return acr_quic_wire__repLoop((n >> 3n), bytesU64(0n), [al_sub(bytesU64(0n), 0n, (n & 7n))]);
}

/** XOR two byte strings over the length of a, building the result back to front. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_quic_wire__xorLoop(a, b, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic_wire__xorLoop(a, b, al_wrap((i - 1n)), cons(acr_quic_wire__b1((al_at(a, i) ^ al_at(b, i))), acc));
  }
}

/** XOR equal-length byte strings (nonce construction and header protection masks). */
/** @param {string} a @param {string} b @returns {string} */
function acr_quic_wire__xorBytes(a, b) {
  return acr_quic_wire__xorLoop(a, b, al_wrap((al_len(a) - 1n)), null);
}

/** Accumulate byte differences so the comparison time depends only on the length. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} d @returns {boolean} */
function acr_quic_wire__ctEqLoop(a, b, i, d) {
  if ((i >= al_len(a))) {
    return al_bool((d === 0n));
  } else {
    return acr_quic_wire__ctEqLoop(a, b, al_wrap((i + 1n)), (d | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time equality for Finished verification. */
/** @param {string} a @param {string} b @returns {boolean} */
function acr_quic_wire__ctEq(a, b) {
  return ((al_len(a) === al_len(b)) ? acr_quic_wire__ctEqLoop(a, b, 0n, 0n) : null);
}

/** Smaller of two fixnums. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic_wire__imin(a, b) {
  if ((a < b)) {
    return a;
  } else {
    return b;
  }
}

/** Larger of two fixnums. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic_wire__imax(a, b) {
  if ((a > b)) {
    return a;
  } else {
    return b;
  }
}

/** Lowercase hex digit for a nibble. */
// local
/** @param {bigint} v @returns {string} */
function acr_quic_wire__hexNib(v) {
  return bytesByte(((v < 10n) ? al_wrap((48n + v)) : al_wrap((87n + v))));
}

/** Hex-encode s from the end so the chunk list comes out in order. */
/** @param {string} s @param {bigint} i @param {readonly string[]} acc @returns {string} */
function acr_quic_wire__hexLoop(s, i, acc) {
  if ((i < 0n)) {
    return bytesConcat(acc);
  } else {
    return acr_quic_wire__hexLoop(s, al_wrap((i - 1n)), cons(
      acr_quic_wire__hexNib((al_at(s, i) >> 4n)),
      cons(acr_quic_wire__hexNib((al_at(s, i) & 15n)), acc)
    ));
  }
}

/** Decode one hex digit to 0..15, or -1 when invalid. */
// local
/** @param {bigint} c @returns {bigint} */
function acr_quic_wire__unhexVal(c) {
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
function acr_quic_wire__unhexLoop(s, i, acc) {
  if ((i >= al_len(s))) {
    return bytesConcat(reverse(acc));
  } else {
    const h = acr_quic_wire__unhexVal(al_at(s, i));
    const l = acr_quic_wire__unhexVal(al_at(s, al_wrap((i + 1n))));
    if (((h < 0n) || (l < 0n))) {
      return null;
    } else {
      return acr_quic_wire__unhexLoop(s, al_wrap((i + 2n)), cons(acr_quic_wire__b1((al_wrap((h << 4n)) | l)), acc));
    }
  }
}

/** Decode a hex string to bytes, or nil for odd length or invalid digits. */
/** @param {string} s @returns {(string | null)} */
function acr_quic_wire__unhex(s) {
  if (((al_len(s) & 1n) === 1n)) {
    return null;
  } else {
    return acr_quic_wire__unhexLoop(s, 0n, null);
  }
}

/** Decode a trusted constant hex string, failing loudly on a typo. */
/** @param {string} s @returns {string} */
function acr_quic_wire__hexc(s) {
  const r = acr_quic_wire__unhex(s);
  if ((r === null)) {
    throw new Error("acr_quic: bad hex constant");
  } else {
    return r;
  }
}

/** Largest varint this implementation represents (fixnum ceiling 2^60-1, below the RFC's 2^62-1). */
/** @returns {bigint} */
function acr_quic_wire__vlqCeiling() {
  return 1152921504606846975n;
}

/** Minimal varint encoding of v, or nil when v is negative or above the fixnum ceiling. */
/** @param {bigint} v @returns {(string | null)} */
function acr_quic_wire__vlqEncode(v) {
  if (((v < 0n) || (v > acr_quic_wire__vlqCeiling()))) {
    return null;
  } else if ((v < 64n)) {
    return acr_quic_wire__b1(v);
  } else if ((v < 16384n)) {
    return acr_quic_wire__be16((v | 16384n));
  } else if ((v < 1073741824n)) {
    return acr_quic_wire__be32((v | 2147483648n));
  } else {
    return (acr_quic_wire__be32(((v >> 32n) | 3221225472n)) + acr_quic_wire__be32(v));
  }
}

/** Encode a varint the implementation produced itself; an out-of-range value is a bug. */
/** @param {bigint} v @returns {string} */
function acr_quic_wire__vlq(v) {
  const e = acr_quic_wire__vlqEncode(v);
  if ((e === null)) {
    throw new Error("acr_quic: varint out of range");
  } else {
    return e;
  }
}

/** Encoded size announced by the two high bits of the first byte. */
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_quic_wire__vlqSizeAt(s, off) {
  return al_wrap((1n << ((al_at(s, off) >> 6n) & 63n)));
}

/** True when a complete varint fits before end and its value stays within the fixnum ceiling. */
/** @param {string} s @param {bigint} off @param {bigint} end @returns {boolean} */
function acr_quic_wire__vlqOk(s, off, end) {
  return (
    al_bool((off >= 0n)) &&
    (
      al_bool((off < end)) &&
      (
        al_bool((al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))) <= end)) &&
        (al_bool((al_at(s, off) < 192n)) || al_bool(((al_at(s, off) & 63n) < 16n)))
      )
    )
  );
}

/** Value of the varint at off (caller has checked vlq-ok). */
/** @param {string} s @param {bigint} off @returns {bigint} */
function acr_quic_wire__vlqAt(s, off) {
  return acr_quic_wire__beInt(s, al_wrap((off + 1n)), al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))), (al_at(s, off) & 63n));
}

/** Decode a varint at off as (value . next-offset), or nil when truncated or overflowing. */
/** @param {string} s @param {bigint} off @returns {([bigint, bigint] | null)} */
function acr_quic_wire__vlqDecode(s, off) {
  if (al_truthy(acr_quic_wire__vlqOk(s, off, al_len(s)))) {
    return cons(acr_quic_wire__vlqAt(s, off), al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))));
  } else {
    return null;
  }
}

/** Read n consecutive varints before end as (values . next-offset), or nil when malformed. */
/** @param {string} s @param {bigint} off @param {bigint} end @param {bigint} n @param {readonly bigint[]} acc @returns {([readonly bigint[], bigint] | null)} */
function acr_quic_wire__vlqs(s, off, end, n, acc) {
  if ((n <= 0n)) {
    return cons(reverse(acc), off);
  } else if (al_truthy(acr_quic_wire__vlqOk(s, off, end))) {
    return acr_quic_wire__vlqs(s, al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))), end, al_wrap((n - 1n)), cons(acr_quic_wire__vlqAt(s, off), acc));
  } else {
    return null;
  }
}

/** Low n bytes of pn, big-endian. */
/** @param {bigint} pn @param {bigint} n @returns {string} */
function acr_quic_wire__pnBytes(pn, n) {
  return al_sub(acr_quic_wire__be32(pn), al_wrap((4n - n)), 4n);
}

/** Encode the additional ACK ranges as gap/length varint pairs after the first range. */
// local
/** @param {bigint} prevLo @param {readonly [bigint, bigint][]} rs @param {readonly string[]} acc @returns {string} */
function acr_quic_wire__encAckRanges(prevLo, rs, acc) {
  if ((rs === null)) {
    return bytesConcat(reverse(acc));
  } else {
    const hi = head(head(rs));
    const lo = tail(head(rs));
    return acr_quic_wire__encAckRanges(lo, tail(rs), cons(
      (acr_quic_wire__vlq(al_wrap((al_wrap((prevLo - hi)) - 2n))) + acr_quic_wire__vlq(al_wrap((hi - lo)))),
      acc
    ));
  }
}

/** Encode an ACK frame (type 0x02) from descending ranges. */
/** @param {bigint} delay @param {readonly [bigint, bigint][]} rs @returns {string} */
function acr_quic_wire__encAck(delay, rs) {
  const hi = head(head(rs));
  const lo = tail(head(rs));
  return (acr_quic_wire__b1(2n) + acr_quic_wire__vlq(hi) + acr_quic_wire__vlq(delay) + acr_quic_wire__vlq(al_wrap((al_len(rs) - 1n))) + acr_quic_wire__vlq(al_wrap((hi - lo))) + acr_quic_wire__encAckRanges(lo, tail(rs), null));
}

/**
 * Largest stream count we open or grant (index n has ID 4n+3, so more would pass the fixnum ceiling 2^60-1);
 * received counts up to the RFC 9000 maximum 2^60 are legal and are clamped to it.
 */
/** @returns {bigint} */
function acr_quic_wire__maxStreamCount() {
  return 288230376151711744n;
}

/** Count a run of zero bytes (consecutive PADDING frames). */
/** @param {string} s @param {bigint} i @param {bigint} end @returns {bigint} */
function acr_quic_wire__zeroRun(s, i, end) {
  if (((i < end) && (al_at(s, i) === 0n))) {
    return acr_quic_wire__zeroRun(s, al_wrap((i + 1n)), end);
  } else {
    return i;
  }
}

/**
 * Stream count at off as (count . next-offset), nil when truncated or above the RFC 9000 maximum 2^60 (Sections
 * 4.6, 18.2, 19.11, 19.14); 2^60's only encoding (d0 00 .. 00) exceeds the fixnum ceiling and reads as 2^60-1.
 */
/** @param {string} s @param {bigint} off @param {bigint} end @returns {([bigint, bigint] | null)} */
function acr_quic_wire__streamCountAt(s, off, end) {
  if (al_truthy(acr_quic_wire__vlqOk(s, off, end))) {
    return cons(acr_quic_wire__vlqAt(s, off), al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))));
  } else if (((off >= 0n) &&
    (al_wrap((off + 8n)) <= end) &&
    (al_at(s, off) === 208n) &&
    (acr_quic_wire__zeroRun(s, al_wrap((off + 1n)), al_wrap((off + 8n))) === al_wrap((off + 8n))))) {
    return cons(acr_quic_wire__vlqCeiling(), al_wrap((off + 8n)));
  } else {
    return null;
  }
}

/** Decode additional ACK ranges, rejecting any that would go below packet number zero. */
/** @param {string} s @param {bigint} p @param {bigint} end @param {bigint} n @param {bigint} prevLo @param {readonly [bigint, bigint][]} acc @returns {([readonly [bigint, bigint][], bigint] | null)} */
function acr_quic_wire__decAckRanges(s, p, end, n, prevLo, acc) {
  if ((n <= 0n)) {
    return cons(reverse(acc), p);
  } else {
    const r = acr_quic_wire__vlqs(s, p, end, 2n, null);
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
          return acr_quic_wire__decAckRanges(s, tail(r), end, al_wrap((n - 1n)), al_wrap((hi - rl)), cons(cons(hi, al_wrap((hi - rl))), acc));
        }
      }
    }
  }
}

/** Decode a varint length followed by that many bytes as (bytes . next), or nil. */
/** @param {string} s @param {bigint} p @param {bigint} end @returns {([string, bigint] | null)} */
function acr_quic_wire__decLenbytes(s, p, end) {
  if ((!(al_truthy(acr_quic_wire__vlqOk(s, p, end))))) {
    return null;
  } else {
    const n = acr_quic_wire__vlqAt(s, p);
    const q = al_wrap((p + acr_quic_wire__vlqSizeAt(s, p)));
    if (((n < 0n) || (n > al_wrap((end - q))))) {
      return null;
    } else {
      return cons(al_sub(s, q, al_wrap((q + n))), al_wrap((q + n)));
    }
  }
}

/** Per-packet AEAD nonce: the IV XORed with the left-padded packet number. */
/** @param {string} iv @param {bigint} pn @returns {string} */
function acr_quic_wire__pnNonce(iv, pn) {
  return acr_quic_wire__xorBytes(iv, (acr_quic_wire__zeros(4n) + acr_quic_wire__be64(pn)));
}

/** ChaCha20 header protection mask (RFC 9001 Section 5.4.4): counter and nonce come from the sample. */
/** @param {string} hp @param {string} sample @returns {string} */
function acr_quic_wire__hpMask(hp, sample) {
  return al_sub((tls.chacha20Block(hp, bytesU32At(sample, 0n), al_sub(sample, 4n, 16n))), 0n, 5n);
}

/** Append zero bytes (PADDING frames) until payload has at least n bytes. */
/** @param {string} payload @param {bigint} n @returns {string} */
function acr_quic_wire__padMin(payload, n) {
  if ((al_len(payload) >= n)) {
    return payload;
  } else {
    return (payload + acr_quic_wire__zeros(al_wrap((n - al_len(payload)))));
  }
}

/** True when the reserved bits of an unmasked first byte are set (long 0x0c, short 0x18). */
/** @param {boolean} long @param {bigint} b0 @returns {boolean} */
function acr_quic_wire__reservedSet(long, b0) {
  return al_bool((!((b0 & (al_truthy(long) ? 12n : 24n)) === 0n)));
}

/** One sent ack-eliciting packet awaiting acknowledgement. */
/** @template F */
class AcrQuicWire__QSent {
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
/** @typedef {{ tag: "AcrQuicWire__CkTip" } | { tag: "AcrQuicWire__CkNode", l: AcrQuicWire__ChunkTree, k: bigint, v: string, r: AcrQuicWire__ChunkTree, h: bigint, n: bigint }} AcrQuicWire__ChunkTree */
/** @returns {AcrQuicWire__ChunkTree} */
function AcrQuicWire__CkTip() { return { tag: "AcrQuicWire__CkTip" }; }
/** @param {AcrQuicWire__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuicWire__ChunkTree} r @param {bigint} h @param {bigint} n @returns {AcrQuicWire__ChunkTree} */
function AcrQuicWire__CkNode(l, k, v, r, h, n) { return { tag: "AcrQuicWire__CkNode", l, k, v, r, h, n }; }

/**
 * In-flight packets of one packet number space, ordered by packet number: an AVL tree whose nodes cache
 * their height, packet count and latest send time (SnTip is the empty tree).
 */
/** @template F @typedef {{ tag: "AcrQuicWire__SnTip" } | { tag: "AcrQuicWire__SnNode", l: AcrQuicWire__SentTree<F>, p: AcrQuicWire__QSent<F>, r: AcrQuicWire__SentTree<F>, h: bigint, n: bigint, tmax: bigint }} AcrQuicWire__SentTree */
/** @template F @returns {AcrQuicWire__SentTree<F>} */
function AcrQuicWire__SnTip() { return { tag: "AcrQuicWire__SnTip" }; }
/** @param {AcrQuicWire__SentTree<F>} l @param {AcrQuicWire__QSent<F>} p @param {AcrQuicWire__SentTree<F>} r @param {bigint} h @param {bigint} n @param {bigint} tmax @template F @returns {AcrQuicWire__SentTree<F>} */
function AcrQuicWire__SnNode(l, p, r, h, n, tmax) { return { tag: "AcrQuicWire__SnNode", l, p, r, h, n, tmax }; }

/**
 * One stream: send buffer/offset/FIN/peer limit/reset, and receive reassembly, readable queue
 * (reversed), final size, highest offset, advertised limit, bytes read and reset code.
 */
class AcrQuicWire__QStream {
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
class AcrQuicWire__QCong {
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
class AcrQuicWire__QFlow {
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
class AcrQuicWire__QCnt {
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
class AcrQuicWire__QHs {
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

/** Fresh stream with the given send and receive limits. */
/** @param {bigint} sid @param {bigint} txMax @param {bigint} rxMax @returns {AcrQuicWire__QStream} */
function acr_quic_wire__newStream(sid, txMax, rxMax) {
  return acr_quic_wire__makeQstream(
    sid,
    "",
    0n,
    null,
    null,
    txMax,
    null,
    AcrQuicWire__CkTip(),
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
/** @param {string} seed @param {string} label @returns {string} */
function acr_quic_wire__seedBytes(seed, label) {
  return hmacSha256(seed, label);
}

/** 32-byte seed from three kernel CSPRNG UUIDs. */
/** @caps !fs-ro @returns {string} */
function acr_quic_wire__randomSeed() {
  return sha256((readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid") + readFile("/proc/sys/kernel/random/uuid")));
}

/** Sum the in-flight bytes of sent packets. */
/** @template F @param {readonly AcrQuicWire__QSent<F>[]} ps @param {bigint} acc @returns {bigint} */
function acr_quic_wire__sentBytes(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic_wire__sentBytes(tail(ps), al_wrap((acc + acr_quic_wire__qsentSize(head(ps)))));
  }
}

/** Keep at most n leading ranges. */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} n @param {readonly [bigint, bigint][]} acc @returns {readonly [bigint, bigint][]} */
function acr_quic_wire__takeRanges(rs, n, acc) {
  if (((rs === null) || (n <= 0n))) {
    return reverse(acc);
  } else {
    return acr_quic_wire__takeRanges(tail(rs), al_wrap((n - 1n)), cons(head(rs), acc));
  }
}

/** Insert pn into descending disjoint ranges, merging neighbours; prefix holds ranges already passed. */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @param {readonly [bigint, bigint][]} prefix @returns {readonly [bigint, bigint][]} */
function acr_quic_wire__rangesAddLoop(rs, pn, prefix) {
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
      return acr_quic_wire__rangesAddLoop(tail(rs), pn, cons(head(rs), prefix));
    }
  }
}

/** Ranges after the first n (the ones take-ranges drops). */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} n @returns {readonly [bigint, bigint][]} */
function acr_quic_wire__dropRanges(rs, n) {
  if (((rs === null) || (n <= 0n))) {
    return rs;
  } else {
    return acr_quic_wire__dropRanges(tail(rs), al_wrap((n - 1n)));
  }
}

/** True when pn was already received (duplicate suppression). */
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @returns {boolean} */
function acr_quic_wire__rangesHas(rs, pn) {
  if ((rs === null)) {
    return null;
  } else if (((pn <= head(head(rs))) && (pn >= tail(head(rs))))) {
    return true;
  } else {
    return acr_quic_wire__rangesHas(tail(rs), pn);
  }
}

/** True when pn lies in one of the acknowledged ranges. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {bigint} pn @returns {boolean} */
function acr_quic_wire__inRanges(rs, pn) {
  return acr_quic_wire__rangesHas(rs, pn);
}

/**
 * Reassembly outcome: remaining out-of-order chunks (disjoint, all above off), new contiguous offset,
 * newly contiguous data, and ok nil when the insert would exceed the chunk-count cap.
 */
class AcrQuicWire__RxIns {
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
/** @returns {bigint} */
function acr_quic_wire__streamChunkCap() {
  return 1024n;
}

/**
 * Most out-of-order CRYPTO chunks buffered per packet number space (a 64 KiB window of 900-byte
 * frames needs about 73).
 */
/** @returns {bigint} */
function acr_quic_wire__cryptoChunkCap() {
  return 256n;
}

/** Height of a chunk tree (0 when empty). */
// local
/** @param {AcrQuicWire__ChunkTree} ck @returns {bigint} */
function acr_quic_wire__ckHeight(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const h = __xar_m.h;
    return h;
  }
  return 0n;
}

/** Number of chunks in a chunk tree, cached in every node so the chunk-cap check is O(1). */
/** @param {AcrQuicWire__ChunkTree} ck @returns {bigint} */
function acr_quic_wire__ckCount(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const n = __xar_m.n;
    return n;
  }
  return 0n;
}

/** Node over two subtrees with its cached height and chunk count. */
// local
/** @param {AcrQuicWire__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuicWire__ChunkTree} r @returns {AcrQuicWire__ChunkTree} */
function acr_quic_wire__ckNode(l, k, v, r) {
  return AcrQuicWire__CkNode(
    l,
    k,
    v,
    r,
    al_wrap((1n + acr_quic_wire__imax(acr_quic_wire__ckHeight(l), acr_quic_wire__ckHeight(r)))),
    al_wrap((1n + al_wrap((acr_quic_wire__ckCount(l) + acr_quic_wire__ckCount(r)))))
  );
}

/** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
// local
/** @param {AcrQuicWire__ChunkTree} l @param {bigint} k @param {string} v @param {AcrQuicWire__ChunkTree} r @returns {AcrQuicWire__ChunkTree} */
function acr_quic_wire__ckBalance(l, k, v, r) {
  const hl = acr_quic_wire__ckHeight(l);
  const hr = acr_quic_wire__ckHeight(r);
  if ((hl > al_wrap((hr + 1n)))) {
    const __xar_m = l;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
      const ll = __xar_m.l;
      const lk = __xar_m.k;
      const lv = __xar_m.v;
      const lr = __xar_m.r;
      if ((acr_quic_wire__ckHeight(ll) >= acr_quic_wire__ckHeight(lr))) {
        return acr_quic_wire__ckNode(ll, lk, lv, acr_quic_wire__ckNode(lr, k, v, r));
      } else {
        const __xar_m_2 = lr;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuicWire__CkNode")) {
          const ml = __xar_m_2.l;
          const mk = __xar_m_2.k;
          const mv = __xar_m_2.v;
          const mr = __xar_m_2.r;
          return acr_quic_wire__ckNode(acr_quic_wire__ckNode(ll, lk, lv, ml), mk, mv, acr_quic_wire__ckNode(mr, k, v, r));
        }
        return acr_quic_wire__ckNode(l, k, v, r);
      }
    }
    return acr_quic_wire__ckNode(l, k, v, r);
  } else if ((hr > al_wrap((hl + 1n)))) {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
      const rl = __xar_m.l;
      const rk = __xar_m.k;
      const rv = __xar_m.v;
      const rr = __xar_m.r;
      if ((acr_quic_wire__ckHeight(rr) >= acr_quic_wire__ckHeight(rl))) {
        return acr_quic_wire__ckNode(acr_quic_wire__ckNode(l, k, v, rl), rk, rv, rr);
      } else {
        const __xar_m_2 = rl;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuicWire__CkNode")) {
          const ml = __xar_m_2.l;
          const mk = __xar_m_2.k;
          const mv = __xar_m_2.v;
          const mr = __xar_m_2.r;
          return acr_quic_wire__ckNode(acr_quic_wire__ckNode(l, k, v, ml), mk, mv, acr_quic_wire__ckNode(mr, rk, rv, rr));
        }
        return acr_quic_wire__ckNode(l, k, v, r);
      }
    }
    return acr_quic_wire__ckNode(l, k, v, r);
  } else {
    return acr_quic_wire__ckNode(l, k, v, r);
  }
}

/** Insert the chunk v starting at k (replacing a chunk with an equal start). */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} k @param {string} v @returns {AcrQuicWire__ChunkTree} */
function acr_quic_wire__ckPut(ck, k, v) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const k0 = __xar_m.k;
    const v0 = __xar_m.v;
    const r = __xar_m.r;
    if ((k < k0)) {
      return acr_quic_wire__ckBalance(acr_quic_wire__ckPut(l, k, v), k0, v0, r);
    } else if ((k > k0)) {
      return acr_quic_wire__ckBalance(l, k0, v0, acr_quic_wire__ckPut(r, k, v));
    } else {
      return acr_quic_wire__ckNode(l, k, v, r);
    }
  }
  return acr_quic_wire__ckNode(AcrQuicWire__CkTip(), k, v, AcrQuicWire__CkTip());
}

/** Lowest chunk as (start . data), or nil when the tree is empty. */
// local
/** @param {AcrQuicWire__ChunkTree} ck @returns {([bigint, string] | null)} */
function acr_quic_wire__ckMin(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    if ((acr_quic_wire__ckCount(l) === 0n)) {
      return cons(k, v);
    } else {
      return acr_quic_wire__ckMin(l);
    }
  }
  return null;
}

/** Tree without its lowest chunk. */
// local
/** @param {AcrQuicWire__ChunkTree} ck @returns {AcrQuicWire__ChunkTree} */
function acr_quic_wire__ckDropMin(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    if ((acr_quic_wire__ckCount(l) === 0n)) {
      return r;
    } else {
      return acr_quic_wire__ckBalance(acr_quic_wire__ckDropMin(l), k, v, r);
    }
  }
  return ck;
}

/** Chunk with the greatest start at or below x as (start . data), else best. */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} x @param {([bigint, string] | null)} best @returns {([bigint, string] | null)} */
function acr_quic_wire__ckFloor(ck, x, best) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    if ((k === x)) {
      return cons(k, v);
    } else if ((k < x)) {
      return acr_quic_wire__ckFloor(r, x, cons(k, v));
    } else {
      return acr_quic_wire__ckFloor(l, x, best);
    }
  }
  return best;
}

/** Chunks starting in [lo, hi) as (start . data) in ascending start order, prepended to acc. */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} lo @param {bigint} hi @param {readonly [bigint, string][]} acc @returns {readonly [bigint, string][]} */
function acr_quic_wire__ckRange(ck, lo, hi, acc) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const k = __xar_m.k;
    const v = __xar_m.v;
    const r = __xar_m.r;
    const acc1 = ((al_wrap((k + 1n)) < hi) ? acr_quic_wire__ckRange(r, lo, hi, acc) : acc);
    const acc2 = (((k >= lo) && (k < hi)) ? cons(cons(k, v), acc1) : acc1);
    if ((k > lo)) {
      return acr_quic_wire__ckRange(l, lo, hi, acc2);
    } else {
      return acc2;
    }
  }
  return acc;
}

/** Total bytes buffered in a chunk tree. */
/** @param {AcrQuicWire__ChunkTree} ck @returns {bigint} */
function acr_quic_wire__ckBytes(ck) {
  const __xar_m = ck;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__CkNode")) {
    const l = __xar_m.l;
    const v = __xar_m.v;
    const r = __xar_m.r;
    return al_wrap((al_len(v) + al_wrap((acr_quic_wire__ckBytes(l) + acr_quic_wire__ckBytes(r)))));
  }
  return 0n;
}

/**
 * Maximal sub-ranges of d (placed at off, ending at end) that the ascending buffered chunks cs leave
 * uncovered from a onward, prepended to acc.
 */
// local
/** @param {string} d @param {bigint} off @param {bigint} end @param {bigint} a @param {readonly [bigint, string][]} cs @param {readonly [bigint, string][]} acc @returns {readonly [bigint, string][]} */
function acr_quic_wire__gapPieces(d, off, end, a, cs, acc) {
  if ((cs === null)) {
    if ((a < end)) {
      return cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((end - off)))), acc);
    } else {
      return acc;
    }
  } else {
    const k = head(head(cs));
    const acc1 = ((a < k) ? cons(cons(a, al_sub(d, al_wrap((a - off)), al_wrap((k - off)))), acc) : acc);
    return acr_quic_wire__gapPieces(d, off, end, acr_quic_wire__imax(a, al_wrap((k + al_len(tail(head(cs)))))), tail(cs), acc1);
  }
}

/**
 * Pieces of d at off that no buffered chunk covers yet. Only the chunk starting at or below off and the
 * chunks starting inside the frame can overlap it, so this costs O(log n) plus the overlapped chunks.
 */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} off @param {string} d @returns {readonly [bigint, string][]} */
function acr_quic_wire__uncoveredPieces(ck, off, d) {
  const end = al_wrap((off + al_len(d)));
  const p = acr_quic_wire__ckFloor(ck, off, null);
  const a = ((p === null) ? off : acr_quic_wire__imax(off, al_wrap((head(p) + al_len(tail(p))))));
  return acr_quic_wire__gapPieces(d, off, end, a, acr_quic_wire__ckRange(ck, al_wrap((off + 1n)), end, null), null);
}

/** Store disjoint pieces in the chunk tree. */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {readonly [bigint, string][]} ps @returns {AcrQuicWire__ChunkTree} */
function acr_quic_wire__putPieces(ck, ps) {
  if ((ps === null)) {
    return ck;
  } else {
    return acr_quic_wire__putPieces(acr_quic_wire__ckPut(ck, head(head(ps)), tail(head(ps))), tail(ps));
  }
}

/**
 * Drop buffered chunks that start below end (newly covered by contiguous data), lowest first, returning
 * (chunks . tail) where tail is the part of the one chunk that may straddle end.
 */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} end @param {string} tail_2 @returns {[AcrQuicWire__ChunkTree, string]} */
function acr_quic_wire__absorb(ck, end, tail_2) {
  const m = acr_quic_wire__ckMin(ck);
  if ((m === null)) {
    return cons(ck, tail_2);
  } else {
    const k = head(m);
    const x = tail(m);
    if ((k >= end)) {
      return cons(ck, tail_2);
    } else {
      return acr_quic_wire__absorb(acr_quic_wire__ckDropMin(ck), end, ((al_wrap((k + al_len(x))) > end) ? al_sub(x, al_wrap((end - k)), al_len(x)) : tail_2));
    }
  }
}

/** Pull buffered chunks that start exactly at the contiguous offset rxo (chunks are disjoint and above rxo). */
// local
/** @param {AcrQuicWire__ChunkTree} ck @param {bigint} rxo @param {readonly string[]} acc @returns {AcrQuicWire__RxIns} */
function acr_quic_wire__reasmDrain(ck, rxo, acc) {
  const m = acr_quic_wire__ckMin(ck);
  if ((m === null)) {
    return acr_quic_wire__makeRxins(ck, rxo, reverse(acc), true);
  } else if ((!(head(m) === rxo))) {
    return acr_quic_wire__makeRxins(ck, rxo, reverse(acc), true);
  } else {
    return acr_quic_wire__reasmDrain(acr_quic_wire__ckDropMin(ck), al_wrap((rxo + al_len(tail(m)))), cons(tail(m), acc));
  }
}

/**
 * Insert data at off into a reassembly buffer whose contiguous prefix ends at rxo. Overlaps are
 * trimmed on insert so buffered bytes never exceed the receive window, and at most cap chunks are
 * held (ok nil when an insert would exceed it); empty data is a no-op so it never replaces a
 * buffered chunk or spends the chunk cap. The ordered chunk tree keeps every frame, duplicates
 * included, at O(log n) plus the chunks it overlaps, never a pass over every buffered chunk.
 */
/** @param {AcrQuicWire__ChunkTree} chunks @param {bigint} rxo @param {bigint} off @param {string} d @param {bigint} cap @returns {AcrQuicWire__RxIns} */
function acr_quic_wire__reasmInsert(chunks, rxo, off, d, cap) {
  const end = al_wrap((off + al_len(d)));
  if (((al_len(d) === 0n) || (end <= rxo))) {
    return acr_quic_wire__makeRxins(chunks, rxo, null, true);
  } else if ((off <= rxo)) {
    const head_2 = al_sub(d, al_wrap((rxo - off)), al_len(d));
    const ab = acr_quic_wire__absorb(chunks, end, "");
    const first = ((al_len(tail(ab)) === 0n) ? [head_2] : [tail(ab), head_2]);
    return acr_quic_wire__reasmDrain(head(ab), al_wrap((end + al_len(tail(ab)))), first);
  } else {
    const ps = acr_quic_wire__uncoveredPieces(chunks, off, d);
    if ((ps === null)) {
      return acr_quic_wire__makeRxins(chunks, rxo, null, true);
    } else if ((al_wrap((acr_quic_wire__ckCount(chunks) + al_len(ps))) > cap)) {
      return acr_quic_wire__makeRxins(chunks, rxo, null, null);
    } else {
      return acr_quic_wire__makeRxins(acr_quic_wire__putPieces(chunks, ps), rxo, null, true);
    }
  }
}

/** Total length of byte chunks. */
/** @param {readonly string[]} xs @param {bigint} acc @returns {bigint} */
function acr_quic_wire__chunksLen(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_quic_wire__chunksLen(tail(xs), al_wrap((acc + al_len(head(xs)))));
  }
}

/** Prepend xs onto acc in reverse (pushes in-order chunks onto a reversed queue). */
/** @param {readonly string[]} xs @param {readonly string[]} acc @returns {readonly string[]} */
function acr_quic_wire__revOnto(xs, acc) {
  if ((xs === null)) {
    return acc;
  } else {
    return acr_quic_wire__revOnto(tail(xs), cons(head(xs), acc));
  }
}

/** Encode one integer transport parameter. */
/** @param {bigint} id @param {bigint} v @returns {string} */
function acr_quic_wire__tpInt(id, v) {
  const e = acr_quic_wire__vlq(v);
  return (acr_quic_wire__vlq(id) + acr_quic_wire__vlq(al_len(e)) + e);
}

/** Encode one byte-string transport parameter. */
/** @param {bigint} id @param {string} b @returns {string} */
function acr_quic_wire__tpBytes(id, b) {
  return (acr_quic_wire__vlq(id) + acr_quic_wire__vlq(al_len(b)) + b);
}

/** Decode transport parameters into id -> raw value, rejecting duplicates and truncation. */
/** @param {string} s @param {bigint} off @param {ReadonlyMap<bigint, string>} acc @returns {(ReadonlyMap<bigint, string> | null)} */
function acr_quic_wire__decodeTp(s, off, acc) {
  if ((off >= al_len(s))) {
    return acc;
  } else if ((!(al_truthy(acr_quic_wire__vlqOk(s, off, al_len(s)))))) {
    return null;
  } else {
    const id = acr_quic_wire__vlqAt(s, off);
    const rs = acr_quic_wire__decLenbytes(s, al_wrap((off + acr_quic_wire__vlqSizeAt(s, off))), al_len(s));
    if (((rs === null) || acc.has(id))) {
      return null;
    } else {
      return acr_quic_wire__decodeTp(s, tail(rs), mapPut(acc, id, head(rs)));
    }
  }
}

/** Integer transport parameter id, dflt when absent, or -1 when malformed. */
// local
/** @param {ReadonlyMap<bigint, string>} m @param {bigint} id @param {bigint} dflt @returns {bigint} */
function acr_quic_wire__tpGet(m, id, dflt) {
  if ((!m.has(id))) {
    return dflt;
  } else {
    const raw = m.get(id);
    const r = acr_quic_wire__vlqDecode(raw, 0n);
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
function acr_quic_wire__tpStreamCount(m, id, dflt) {
  if ((!m.has(id))) {
    return dflt;
  } else {
    const raw = m.get(id);
    const r = acr_quic_wire__streamCountAt(raw, 0n, al_len(raw));
    if (((!(r === null)) && (tail(r) === al_len(raw)))) {
      return acr_quic_wire__imin(head(r), acr_quic_wire__maxStreamCount());
    } else {
      return -1n;
    }
  }
}

/**
 * Authenticate the peer's transport parameters (RFC 9000 Sections 7.3, 18.2) and fold its limits into fl,
 * or nil on any violation: a client must not send server-only parameters (0x00, 0x02, 0x0d, 0x10) and,
 * without Retry, neither side sends 0x10.
 */
/** @param {ReadonlyMap<bigint, string>} m @param {AcrQuicWire__QFlow} fl @param {boolean} client @param {string} dcid @param {string} odcid @returns {(AcrQuicWire__QFlow | null)} */
function acr_quic_wire__peerTpFlow(m, fl, client, dcid, odcid) {
  const idle = acr_quic_wire__tpGet(m, 1n, 0n);
  const udp = acr_quic_wire__tpGet(m, 3n, 65527n);
  const md = acr_quic_wire__tpGet(m, 4n, 0n);
  const bl = acr_quic_wire__tpGet(m, 5n, 0n);
  const br = acr_quic_wire__tpGet(m, 6n, 0n);
  const uni = acr_quic_wire__tpGet(m, 7n, 0n);
  const mb = acr_quic_wire__tpStreamCount(m, 8n, 0n);
  const mu = acr_quic_wire__tpStreamCount(m, 9n, 0n);
  const ade = acr_quic_wire__tpGet(m, 10n, 3n);
  const mad = acr_quic_wire__tpGet(m, 11n, 25n);
  const acl = acr_quic_wire__tpGet(m, 14n, 2n);
  const migBad = (al_bool(m.has(12n)) && al_bool((!(al_len(m.get(12n)) === 0n))));
  const cidOk = (al_bool(m.has(15n)) && al_equal(m.get(15n), dcid));
  const odcidOk = (al_bool((!al_truthy(client))) || (al_bool(m.has(0n)) && al_equal(m.get(0n), odcid)));
  const roleOk = (
    al_truthy(client)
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
    return null;
  } else {
    return acr_quic_wire__qflowWithPeerMaxUni(
      acr_quic_wire__qflowWithPeerMaxBidi(
        acr_quic_wire__qflowWithPeerSdUni(
          acr_quic_wire__qflowWithPeerSdBr(
            acr_quic_wire__qflowWithPeerSdBl(acr_quic_wire__qflowWithPeerMaxData(fl, md), bl),
            br
          ),
          uni
        ),
        mb
      ),
      mu
    );
  }
}

/** Frame one handshake message as type, 24-bit length and body. */
/** @param {bigint} mt @param {string} body @returns {string} */
function acr_quic_wire__hsWrap(mt, body) {
  return (acr_quic_wire__b1(mt) + acr_quic_wire__be24(al_len(body)) + body);
}

/** TLS 1.3 handshake secrets (hs-secret c-hs s-hs) from the X25519 secret and hello transcript hash. */
/** @param {string} shared @param {string} th @returns {readonly string[]} */
function acr_quic_wire__hsSecrets(shared, th) {
  const z = acr_quic_wire__zeros(32n);
  const early = tls.hkdfExtract(z, z);
  const hs = tls.hkdfExtract(tls.deriveSecret(early, "derived", ""), shared);
  return [
    hs,
    tls.hkdfExpandLabel(hs, "c hs traffic", th, 32n),
    tls.hkdfExpandLabel(hs, "s hs traffic", th, 32n)
  ];
}

/** TLS 1.3 application secrets (c-ap . s-ap) from the handshake secret and full transcript hash. */
/** @param {string} hs @param {string} th @returns {[string, string]} */
function acr_quic_wire__apSecrets(hs, th) {
  const master = tls.hkdfExtract(tls.deriveSecret(hs, "derived", ""), acr_quic_wire__zeros(32n));
  return cons(
    tls.hkdfExpandLabel(master, "c ap traffic", th, 32n),
    tls.hkdfExpandLabel(master, "s ap traffic", th, 32n)
  );
}

/** Finished verify_data: HMAC of the transcript hash under the finished key of base. */
/** @param {string} base @param {string} th @returns {string} */
function acr_quic_wire__finishedMac(base, th) {
  return hmacSha256(tls.hkdfExpandLabel(base, "finished", "", 32n), th);
}

/** TLS 1.3 CertificateVerify signed content for the server. */
/** @param {string} th @returns {string} */
function acr_quic_wire__cvContent(th) {
  return (acr_quic_wire__repLoop(64n, " ", null) + "TLS 1.3, server CertificateVerify" + acr_quic_wire__b1(0n) + th);
}

/** Encode ALPN as a one-byte length prefix and the protocol name. */
/** @param {string} alpn @returns {string} */
function acr_quic_wire__alpnBytes(alpn) {
  return (acr_quic_wire__b1(al_len(alpn)) + alpn);
}

/** Height of a sent-packet tree (0 when empty). */
// local
/** @template F @param {AcrQuicWire__SentTree<F>} st @returns {bigint} */
function acr_quic_wire__snHeight(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const h = __xar_m.h;
    return h;
  }
  return 0n;
}

/** Number of in-flight packets in a sent-packet tree, cached in every node. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @returns {bigint} */
function acr_quic_wire__snCount(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const n = __xar_m.n;
    return n;
  }
  return 0n;
}

/** Latest send time in a sent-packet tree, cached in every node; never below -1, the empty tree's value. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @returns {bigint} */
function acr_quic_wire__snTmax(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const tm = __xar_m.tmax;
    return tm;
  }
  return -1n;
}

/** Node over two subtrees with its cached height, packet count and latest send time. */
// local
/** @template F @param {AcrQuicWire__SentTree<F>} l @param {AcrQuicWire__QSent<F>} p @param {AcrQuicWire__SentTree<F>} r @returns {AcrQuicWire__SentTree<F>} */
function acr_quic_wire__snNode(l, p, r) {
  return AcrQuicWire__SnNode(
    l,
    p,
    r,
    al_wrap((1n + acr_quic_wire__imax(acr_quic_wire__snHeight(l), acr_quic_wire__snHeight(r)))),
    al_wrap((1n + al_wrap((acr_quic_wire__snCount(l) + acr_quic_wire__snCount(r))))),
    acr_quic_wire__imax(acr_quic_wire__qsentTime(p), acr_quic_wire__imax(acr_quic_wire__snTmax(l), acr_quic_wire__snTmax(r)))
  );
}

/** Node over subtrees whose heights differ by at most 2, rotated back into AVL balance. */
// local
/** @template F @param {AcrQuicWire__SentTree<F>} l @param {AcrQuicWire__QSent<F>} p @param {AcrQuicWire__SentTree<F>} r @returns {AcrQuicWire__SentTree<F>} */
function acr_quic_wire__snBalance(l, p, r) {
  const hl = acr_quic_wire__snHeight(l);
  const hr = acr_quic_wire__snHeight(r);
  if ((hl > al_wrap((hr + 1n)))) {
    const __xar_m = l;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
      const ll = __xar_m.l;
      const lp = __xar_m.p;
      const lr = __xar_m.r;
      if ((acr_quic_wire__snHeight(ll) >= acr_quic_wire__snHeight(lr))) {
        return acr_quic_wire__snNode(ll, lp, acr_quic_wire__snNode(lr, p, r));
      } else {
        const __xar_m_2 = lr;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuicWire__SnNode")) {
          const ml = __xar_m_2.l;
          const mp = __xar_m_2.p;
          const mr = __xar_m_2.r;
          return acr_quic_wire__snNode(acr_quic_wire__snNode(ll, lp, ml), mp, acr_quic_wire__snNode(mr, p, r));
        }
        return acr_quic_wire__snNode(l, p, r);
      }
    }
    return acr_quic_wire__snNode(l, p, r);
  } else if ((hr > al_wrap((hl + 1n)))) {
    const __xar_m = r;
    if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
      const rl = __xar_m.l;
      const rp = __xar_m.p;
      const rr = __xar_m.r;
      if ((acr_quic_wire__snHeight(rr) >= acr_quic_wire__snHeight(rl))) {
        return acr_quic_wire__snNode(acr_quic_wire__snNode(l, p, rl), rp, rr);
      } else {
        const __xar_m_2 = rl;
        if ((__xar_m_2 !== null && typeof __xar_m_2 === "object" && __xar_m_2.tag === "AcrQuicWire__SnNode")) {
          const ml = __xar_m_2.l;
          const mp = __xar_m_2.p;
          const mr = __xar_m_2.r;
          return acr_quic_wire__snNode(acr_quic_wire__snNode(l, p, ml), mp, acr_quic_wire__snNode(mr, rp, rr));
        }
        return acr_quic_wire__snNode(l, p, r);
      }
    }
    return acr_quic_wire__snNode(l, p, r);
  } else {
    return acr_quic_wire__snNode(l, p, r);
  }
}

/** Insert packet p (replacing an entry with the same packet number). */
/** @template F @param {AcrQuicWire__SentTree<F>} st @param {AcrQuicWire__QSent<F>} p @returns {AcrQuicWire__SentTree<F>} */
function acr_quic_wire__snPut(st, p) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((acr_quic_wire__qsentPn(p) < acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snBalance(acr_quic_wire__snPut(l, p), q, r);
    } else if ((acr_quic_wire__qsentPn(p) > acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snBalance(l, q, acr_quic_wire__snPut(r, p));
    } else {
      return acr_quic_wire__snNode(l, p, r);
    }
  }
  return acr_quic_wire__snNode(AcrQuicWire__SnTip(), p, AcrQuicWire__SnTip());
}

/** In-flight packet pn, or nil. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @param {bigint} pn @returns {(AcrQuicWire__QSent<F> | null)} */
function acr_quic_wire__snGet(st, pn) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((pn < acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snGet(l, pn);
    } else if ((pn > acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snGet(r, pn);
    } else {
      return q;
    }
  }
  return null;
}

/** Oldest (lowest numbered) in-flight packet, or nil when the tree is empty. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @returns {(AcrQuicWire__QSent<F> | null)} */
function acr_quic_wire__snMin(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    if ((acr_quic_wire__snCount(l) === 0n)) {
      return q;
    } else {
      return acr_quic_wire__snMin(l);
    }
  }
  return null;
}

/** Tree without its lowest numbered packet. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @returns {AcrQuicWire__SentTree<F>} */
function acr_quic_wire__snDropMin(st) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((acr_quic_wire__snCount(l) === 0n)) {
      return r;
    } else {
      return acr_quic_wire__snBalance(acr_quic_wire__snDropMin(l), q, r);
    }
  }
  return st;
}

/** Tree without packet pn (unchanged when pn is not in flight). */
/** @template F @param {AcrQuicWire__SentTree<F>} st @param {bigint} pn @returns {AcrQuicWire__SentTree<F>} */
function acr_quic_wire__snDel(st, pn) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    if ((pn < acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snBalance(acr_quic_wire__snDel(l, pn), q, r);
    } else if ((pn > acr_quic_wire__qsentPn(q))) {
      return acr_quic_wire__snBalance(l, q, acr_quic_wire__snDel(r, pn));
    } else {
      const m = acr_quic_wire__snMin(r);
      if ((m === null)) {
        return l;
      } else {
        return acr_quic_wire__snBalance(l, m, acr_quic_wire__snDropMin(r));
      }
    }
  }
  return st;
}

/**
 * Packets numbered in [lo, hi] in descending packet number order, prepended to acc: O(log n) plus the
 * packets returned.
 */
/** @template F @param {AcrQuicWire__SentTree<F>} st @param {bigint} lo @param {bigint} hi @param {readonly AcrQuicWire__QSent<F>[]} acc @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__snRangeDesc(st, lo, hi, acc) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    const k = acr_quic_wire__qsentPn(q);
    const acc1 = ((k > lo) ? acr_quic_wire__snRangeDesc(l, lo, hi, acc) : acc);
    const acc2 = (((k >= lo) && (k <= hi)) ? cons(q, acc1) : acc1);
    if ((k < hi)) {
      return acr_quic_wire__snRangeDesc(r, lo, hi, acc2);
    } else {
      return acc2;
    }
  }
  return acc;
}

/** Every in-flight packet in descending packet number order, prepended to acc. */
/** @template F @param {AcrQuicWire__SentTree<F>} st @param {readonly AcrQuicWire__QSent<F>[]} acc @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__snAll(st, acc) {
  const __xar_m = st;
  if ((__xar_m !== null && typeof __xar_m === "object" && __xar_m.tag === "AcrQuicWire__SnNode")) {
    const l = __xar_m.l;
    const q = __xar_m.p;
    const r = __xar_m.r;
    return acr_quic_wire__snAll(r, cons(q, acr_quic_wire__snAll(l, acc)));
  }
  return acc;
}

/** Time-threshold loss delay: 9/8 of the larger RTT estimate, at least 1 ms. */
/** @param {AcrQuicWire__QCong} cc @returns {bigint} */
function acr_quic_wire__lossDelay(cc) {
  return acr_quic_wire__imax(1000000n, al_wrap(al_div(al_wrap((9n * acr_quic_wire__imax(acr_quic_wire__qcongSrtt(cc), acr_quic_wire__qcongLatest(cc)))), 8n)));
}

/** Probe timeout period for space i, before exponential backoff. */
/** @param {AcrQuicWire__QCong} cc @param {bigint} i @returns {bigint} */
function acr_quic_wire__ptoPeriod(cc, i) {
  return al_wrap((acr_quic_wire__qcongSrtt(cc) + al_wrap((acr_quic_wire__imax(al_wrap((4n * acr_quic_wire__qcongRttvar(cc))), 1000000n) + ((i === 2n) ? 5000000n : 0n)))));
}

/** Fold an RTT sample into the smoothed estimates (RFC 9002 Section 5.3). */
/** @param {AcrQuicWire__QCong} cc @param {bigint} sample @returns {AcrQuicWire__QCong} */
function acr_quic_wire__rttUpdate(cc, sample) {
  const s = acr_quic_wire__imax(sample, 1000n);
  if ((acr_quic_wire__qcongLatest(cc) === 0n)) {
    return acr_quic_wire__qcongWithLatest(
      acr_quic_wire__qcongWithRttvar(acr_quic_wire__qcongWithSrtt(cc, s), al_wrap(al_div(s, 2n))),
      s
    );
  } else {
    const var_ = al_wrap((al_wrap(al_div(al_wrap((3n * acr_quic_wire__qcongRttvar(cc))), 4n)) + al_wrap(al_div(acr_quic_wire__imax(al_wrap((acr_quic_wire__qcongSrtt(cc) - s)), al_wrap((s - acr_quic_wire__qcongSrtt(cc)))), 4n))));
    return acr_quic_wire__qcongWithLatest(
      acr_quic_wire__qcongWithRttvar(
        acr_quic_wire__qcongWithSrtt(
          cc,
          al_wrap((al_wrap(al_div(al_wrap((7n * acr_quic_wire__qcongSrtt(cc))), 8n)) + al_wrap(al_div(s, 8n))))
        ),
        var_
      ),
      s
    );
  }
}

/** NewReno growth for one acknowledged packet: slow start below ssthresh, else congestion avoidance. */
/** @template F @param {AcrQuicWire__QCong} cc @param {AcrQuicWire__QSent<F>} p @returns {AcrQuicWire__QCong} */
function acr_quic_wire__ccOnAck(cc, p) {
  const bif = acr_quic_wire__qcongWithBif(
    cc,
    acr_quic_wire__imax(0n, al_wrap((acr_quic_wire__qcongBif(cc) - acr_quic_wire__qsentSize(p))))
  );
  if ((acr_quic_wire__qsentTime(p) <= acr_quic_wire__qcongRecovery(cc))) {
    return bif;
  } else if ((acr_quic_wire__qcongCwnd(cc) < acr_quic_wire__qcongSsthresh(cc))) {
    return acr_quic_wire__qcongWithCwnd(
      bif,
      al_wrap((acr_quic_wire__qcongCwnd(cc) + acr_quic_wire__qsentSize(p)))
    );
  } else {
    return acr_quic_wire__qcongWithCwnd(
      bif,
      al_wrap((acr_quic_wire__qcongCwnd(cc) + acr_quic_wire__imax(1n, al_wrap(al_div(al_wrap((1200n * acr_quic_wire__qsentSize(p))), acr_quic_wire__qcongCwnd(cc))))))
    );
  }
}

/** NewReno congestion event: halve the window once per recovery period. */
/** @param {AcrQuicWire__QCong} cc @param {bigint} sentTime @param {bigint} now @returns {AcrQuicWire__QCong} */
function acr_quic_wire__ccOnLoss(cc, sentTime, now) {
  if ((sentTime <= acr_quic_wire__qcongRecovery(cc))) {
    return cc;
  } else {
    const half = acr_quic_wire__imax(2400n, al_wrap(al_div(acr_quic_wire__qcongCwnd(cc), 2n)));
    return acr_quic_wire__qcongWithCwnd(
      acr_quic_wire__qcongWithSsthresh(acr_quic_wire__qcongWithRecovery(cc, now), half),
      half
    );
  }
}

/**
 * True when every range of rs is non-empty and lies strictly below the range before it, as in every
 * decoded ACK frame, so no packet number falls in two ranges.
 */
// local
/** @param {readonly [bigint, bigint][]} rs @returns {boolean} */
function acr_quic_wire__rangesDescending(rs) {
  if ((rs === null)) {
    return true;
  } else {
    return acr_quic_wire__rangesDescLoop(tail(rs), head(rs));
  }
}

/** ranges-descending step: prev is the range before rs. */
// local
/** @param {readonly [bigint, bigint][]} rs @param {[bigint, bigint]} prev @returns {boolean} */
function acr_quic_wire__rangesDescLoop(rs, prev) {
  if ((tail(prev) > head(prev))) {
    return null;
  } else if ((rs === null)) {
    return true;
  } else if ((head(head(rs)) >= tail(prev))) {
    return null;
  } else {
    return acr_quic_wire__rangesDescLoop(tail(rs), head(rs));
  }
}

/** In-flight packets of ps (ascending) inside any range of rs, prepended to acc (so in descending order). */
// local
/** @template F @param {readonly AcrQuicWire__QSent<F>[]} ps @param {readonly [bigint, bigint][]} rs @param {readonly AcrQuicWire__QSent<F>[]} acc @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__ackedScan(ps, rs, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic_wire__ackedScan(tail(ps), rs, (
      al_truthy(acr_quic_wire__inRanges(rs, acr_quic_wire__qsentPn(head(ps))))
        ? cons(head(ps), acc)
        : acc
    ));
  }
}

/** In-flight packets of the ascending disjoint ranges rs, each range prepended to acc in descending order. */
// local
/** @template F @param {AcrQuicWire__SentTree<F>} sent @param {readonly [bigint, bigint][]} rs @param {readonly AcrQuicWire__QSent<F>[]} acc @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__ackedRangesLoop(sent, rs, acc) {
  if ((rs === null)) {
    return acc;
  } else {
    return acr_quic_wire__ackedRangesLoop(sent, tail(rs), acr_quic_wire__snRangeDesc(sent, tail(head(rs)), head(head(rs)), acc));
  }
}

/**
 * In-flight packets the ACK ranges cover, in descending packet number order. Decoded ranges are disjoint
 * and descending, so each costs one O(log n) range query plus the packets it acknowledges, never a pass
 * over every packet in flight; any other range list (built only by local callers) is scanned in full.
 */
/** @template F @param {AcrQuicWire__SentTree<F>} sent @param {readonly [bigint, bigint][]} rs @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__ackedPackets(sent, rs) {
  if (al_truthy(acr_quic_wire__rangesDescending(rs))) {
    return acr_quic_wire__ackedRangesLoop(sent, reverse(rs), null);
  } else {
    return acr_quic_wire__ackedScan(reverse(acr_quic_wire__snAll(sent, null)), rs, null);
  }
}

/**
 * Packets of ps (in flight, numbered below la, descending) that cross the packet or time threshold, in
 * the same order.
 */
/** @template F @param {readonly AcrQuicWire__QSent<F>[]} ps @param {bigint} la @param {bigint} cutoff @param {readonly AcrQuicWire__QSent<F>[]} acc @returns {readonly AcrQuicWire__QSent<F>[]} */
function acr_quic_wire__lostPackets(ps, la, cutoff, acc) {
  if ((ps === null)) {
    return reverse(acc);
  } else {
    const p = head(ps);
    return acr_quic_wire__lostPackets(tail(ps), la, cutoff, (
      ((al_wrap((la - acr_quic_wire__qsentPn(p))) >= 3n) || (acr_quic_wire__qsentTime(p) <= cutoff))
        ? cons(p, acc)
        : acc
    ));
  }
}

/** Earliest non-negative deadline of ps (send time plus delay), else best. */
/** @template F @param {readonly AcrQuicWire__QSent<F>[]} ps @param {bigint} delay @param {bigint} best @returns {bigint} */
function acr_quic_wire__lossDeadlineLoop(ps, delay, best) {
  if ((ps === null)) {
    return best;
  } else {
    const dl = al_wrap((acr_quic_wire__qsentTime(head(ps)) + delay));
    return acr_quic_wire__lossDeadlineLoop(tail(ps), delay, (((dl >= 0n) && ((best < 0n) || (dl < best))) ? dl : best));
  }
}

/** Minimum of two deadlines where -1 means none. */
/** @param {bigint} a @param {bigint} b @returns {bigint} */
function acr_quic_wire__dlMin(a, b) {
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

/** True for unidirectional stream ids. */
/** @param {bigint} sid @returns {boolean} */
function acr_quic_wire__uniSid(sid) {
  return al_bool(((sid & 2n) === 2n));
}

/** True when a stream has bytes or a FIN waiting to be sent. */
/** @param {AcrQuicWire__QStream} st @returns {boolean} */
function acr_quic_wire__streamSendable(st) {
  return (
    (!al_truthy(acr_quic_wire__qstreamTxReset(st)))
      ? (
        (al_len(acr_quic_wire__qstreamTxBuf(st)) > 0n)
          ? true
          : (
            al_truthy(acr_quic_wire__qstreamTxFin(st))
              ? al_bool((!al_truthy(acr_quic_wire__qstreamTxFinSent(st))))
              : null
          )
      )
      : null
  );
}

/**
 * Remove sid from a pending accept queue, so a collected stream never stays queued and the queue
 * stays bounded by the live stream map (itself bounded by MAX_STREAMS).
 */
/** @param {readonly bigint[]} xs @param {bigint} sid @param {readonly bigint[]} acc @returns {readonly bigint[]} */
function acr_quic_wire__dropSid(xs, sid, acc) {
  if ((xs === null)) {
    return reverse(acc);
  } else if ((head(xs) === sid)) {
    return acr_quic_wire__dropSid(tail(xs), sid, acc);
  } else {
    return acr_quic_wire__dropSid(tail(xs), sid, cons(head(xs), acc));
  }
}

/** Most PATH_RESPONSE frames queued at once; further PATH_CHALLENGEs are dropped until one is sent. */
/** @returns {bigint} */
function acr_quic_wire__maxPathResps() {
  return 8n;
}

/** Sum of the packet numbers of ps. */
/** @template F @param {readonly AcrQuicWire__QSent<F>[]} ps @param {bigint} acc @returns {bigint} */
function acr_quic_wire__pnSum(ps, acc) {
  if ((ps === null)) {
    return acc;
  } else {
    return acr_quic_wire__pnSum(tail(ps), al_wrap((acc + acr_quic_wire__qsentPn(head(ps)))));
  }
}

/**
 * Largest protected packet the send path builds (padded Initial with a 20-byte DCID), used to keep
 * the anti-amplification check conservative.
 */
/** @returns {bigint} */
function acr_quic_wire__maxPkt() {
  return 1300n;
}

/** Absolute deadline tmo milliseconds after now. */
/** @param {bigint} now @param {bigint} tmo @returns {bigint} */
function acr_quic_wire__deadlineAfter(now, tmo) {
  return al_wrap((now + al_wrap((acr_quic_wire__imax(0n, tmo) * 1000000n))));
}

/** Most concurrently live server connections per listener. */
/** @returns {bigint} */
function acr_quic_wire__maxServerConns() {
  return 512n;
}

/** Destination connection ID of a datagram's first packet, or "". */
/** @param {string} d @returns {string} */
function acr_quic_wire__dgramDcid(d) {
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

/** Unique tag for correlating one call with its reply. */
/** @caps !io @returns {bigint} */
function acr_quic_wire__callTag() {
  return sysTimeNs();
}


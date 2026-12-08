// [Alien pure view (js) | 7 fns, 0 structs | 5 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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

// module acr_http_tls_buf

// export: tls-read-chunk, tls-tail, tls-gather-delim

// import acr_tls as tls

/** Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely). */
// local
/** @param {bigint} timeoutMs @caps !io @returns {bigint} */
function acr_http_tls_buf__tlsChunkDeadline(timeoutMs) {
  if ((timeoutMs < 0n)) {
    return -1n;
  } else {
    return al_wrap((sysTimeNs() + al_wrap((((timeoutMs > 86400000n) ? 86400000n : timeoutMs) * 1000000n))));
  }
}

/** Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired. */
// local
/** @param {bigint} deadlineNs @caps !io @returns {bigint} */
function acr_http_tls_buf__tlsChunkMsLeft(deadlineNs) {
  if ((deadlineNs < 0n)) {
    return -1n;
  } else {
    const left = al_wrap((deadlineNs - sysTimeNs()));
    if ((left <= 0n)) {
      return 0n;
    } else {
      return al_wrap((al_wrap(al_div(left, 1000000n)) + 1n));
    }
  }
}

/**
 * Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
 * inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
 * stream, so it must keep the reader going rather than close the request like an authenticated
 * close_notify would.
 */
// local
/** @param {tls.Tlsconnection} conn @param {bigint} deadlineNs @param {bigint} remEmpty @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_http_tls_buf__tlsReadChunkLoop(conn, deadlineNs, remEmpty) {
  const rd = tls.acrTlsRead(conn, acr_http_tls_buf__tlsChunkMsLeft(deadlineNs));
  if ((rd === null)) {
    return null;
  } else if (al_eq(tail(rd), sym("eof"))) {
    return cons(head(rd), "");
  } else if ((!stringp(tail(rd)))) {
    return null;
  } else if ((al_len(tail(rd)) === 0n)) {
    if ((remEmpty <= 0n)) {
      const _ = tls.acrTlsClose(head(rd));
      return null;
    } else {
      return acr_http_tls_buf__tlsReadChunkLoop(head(rd), deadlineNs, al_wrap((remEmpty - 1n)));
    }
  } else {
    return cons(head(rd), tail(rd));
  }
}

/**
 * Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
 * means authenticated close_notify EOF (never an empty record).
 */
/** @param {tls.Tlsconnection} conn @param {bigint} timeoutMs @caps !io @ensures al_truthy(pair(tls.tlsconnection, str)) @returns {P} */
function acr_http_tls_buf__tlsReadChunk(conn, timeoutMs) {
  return acr_http_tls_buf__tlsReadChunkLoop(conn, acr_http_tls_buf__tlsChunkDeadline(timeoutMs), 16n);
}

/** The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start. */
/** @param {string} s @param {bigint} n @returns {string} */
function acr_http_tls_buf__tlsTail(s, n) {
  const m = al_len(s);
  if ((m <= n)) {
    return s;
  } else {
    return al_sub(s, al_wrap((m - n)), m);
  }
}

/**
 * Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
 * top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
 */
// local
/** @param {readonly string[]} pieces @param {string} s @returns {readonly string[]} */
function acr_http_tls_buf__tlsPiecePush(pieces, s) {
  if (((!(pieces === null)) && (al_len(head(pieces)) < al_wrap((2n * al_len(s)))))) {
    return acr_http_tls_buf__tlsPiecePush(tail(pieces), (head(pieces) + s));
  } else {
    return cons(s, pieces);
  }
}

/**
 * Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
 * and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
 * byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
 * 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
 */
/** @param {tls.Tlsconnection} conn @param {readonly string[]} pieces @param {bigint} total @param {string} tail_2 @param {string} delim @param {bigint} cap @param {bigint} timeoutMs @caps !io @returns {[string, tls.Tlsconnection, string, bigint]} */
function acr_http_tls_buf__tlsGatherDelim(conn, pieces, total, tail_2, delim, cap, timeoutMs) {
  const rd = acr_http_tls_buf__tlsReadChunk(conn, timeoutMs);
  if ((rd === null)) {
    return [sym("timeout"), conn, "", total];
  } else if ((al_len(tail(rd)) === 0n)) {
    return [sym("eof"), head(rd), "", total];
  } else {
    const data = tail(rd);
    const probe = ((al_len(tail_2) === 0n) ? data : (tail_2 + data));
    const k = stringFind(probe, delim, 0n);
    const n = al_wrap((total + al_len(data)));
    if ((k >= 0n)) {
      return [
        sym("ok"),
        head(rd),
        ((pieces === null) ? data : bytesConcat(reverse(cons(data, pieces)))),
        al_wrap((al_wrap((total - al_len(tail_2))) + k))
      ];
    } else if ((n >= cap)) {
      return [sym("cap"), head(rd), "", n];
    } else {
      return acr_http_tls_buf__tlsGatherDelim(head(rd), acr_http_tls_buf__tlsPiecePush(pieces, data), n, acr_http_tls_buf__tlsTail(probe, al_wrap((al_len(delim) - 1n))), delim, cap, timeoutMs);
    }
  }
}


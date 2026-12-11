// [Alien pure view (js) | 8 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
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
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
 * depends only on the public length.
 * ct-declassify
 */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function bytesCtEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else {
    return bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/**
 * Constant-time byte-string equality: lengths are public, contents are compared without early exit.
 * ct-check: 0s,1s
 */
/** @param {string} a @param {string} b @returns {boolean} */
function bytesCtEq(a, b) {
  return ((al_len(a) === al_len(b)) ? bytesCtEqLoop(a, b, 0n, al_len(a), 0n) : null);
}

/**
 * Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
 * ct-check: 0s,1s,2s
 */
/** @param {string} key @param {string} body @param {string} tag @returns {boolean} */
function verifyApiHmac(key, body, tag) {
  return bytesCtEq(hmacSha256(key, body), tag);
}

/** Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask. */
// local
/** @param {bigint} mask @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {Strbuf} sb @unique sb: !strbuf, -> !strbuf @returns {Strbuf} */
function selectLoop(mask, a, b, i, n, sb) {
  if ((i >= n)) {
    return sb;
  } else {
    const xb = al_at(b, i);
    return selectLoop(mask, a, b, al_wrap((i + 1n)), n, strbufPushByteBang(sb, (xb ^ (mask & (al_at(a, i) ^ xb)))));
  }
}

/**
 * Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
 * the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
 * ct-check: 0x,1s,2s
 */
/** @param {bigint} usePrimary @param {string} primary @param {string} fallback @returns {string} */
function selectFallbackKey(usePrimary, primary, fallback) {
  const n = al_len(fallback);
  if ((al_len(primary) === n)) {
    return strbufToStr(selectLoop(al_wrap((0n - (usePrimary & 1n))), primary, fallback, 0n, n, strbufNew(n)));
  } else {
    throw new Error("select-fallback-key: key length mismatch");
  }
}

/**
 * INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
 * byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
 * insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
 * flags) on both targets. Do not annotate it with `ct-check:`.
 */
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @returns {boolean} */
function insecureEarlyExitEq(a, b, i, n) {
  if ((i >= n)) {
    return true;
  } else if ((!(al_at(a, i) === al_at(b, i)))) {
    return null;
  } else {
    return insecureEarlyExitEq(a, b, al_wrap((i + 1n)), n);
  }
}

/** One "name=ok" line, or "name=FAIL" when a self-check does not hold. */
// local
/** @param {string} name @param {boolean} ok @returns {string} */
function check(name, ok) {
  return (name + (al_truthy(ok) ? "=ok" : "=FAIL"));
}

/** Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare. */
/** @returns {string} */
function main() {
  const key = "Jefe";
  const body = "what do ya want for nothing?";
  const tag = hmacSha256(key, body);
  const forged = (al_sub(tag, 0n, 31n) + al_sub(tag, 0n, 1n));
  const k1 = "primary-key-0123456789abcdef0123";
  const k2 = "fallback-key-0123456789abcdef012";
  return stringJoin(
    [
      check("rfc4231-tc2", (al_bool((al_len(tag) === 32n)) && al_bool((bytesU32beAt(tag, 0n) === 1541194054n)))),
      check("verify-good", verifyApiHmac(key, body, tag)),
      check("reject-forged", al_bool((!(al_truthy(verifyApiHmac(key, body, forged)))))),
      check("select-primary", al_equal(selectFallbackKey(1n, k1, k2), k1)),
      check("select-fallback", al_equal(selectFallbackKey(0n, k1, k2), k2)),
      check("leaky-same-answer", al_equal(insecureEarlyExitEq(tag, forged, 0n, 32n), bytesCtEq(tag, forged)))
    ],
    " "
  );
}


// [Alien pure view (js) | 150 fns, 0 structs | 34 effectful]
// effects: spawn=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a, b) => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_int(x) { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

// module acr_tls

// export: x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-request, acr-https-request-pinned

// import acr_net

/** Tail-recursive constant-time byte-string comparison helper. */
// local
/** @param {string} a @param {string} b @param {bigint} i @param {bigint} n @param {bigint} diff @returns {boolean} */
function acr_tls__bytesCtEqLoop(a, b, i, n, diff) {
  if ((i >= n)) {
    return al_bool((diff === 0n));
  } else {
    return acr_tls__bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
  }
}

/** Constant-time byte-string equality comparison for MAC/Finished verification. */
// local
/** @param {string} a @param {string} b @returns {boolean} */
function acr_tls__bytesCtEq(a, b) {
  const na = al_len(a);
  const nb = al_len(b);
  if ((!(na === nb))) {
    return null;
  } else {
    return acr_tls__bytesCtEqLoop(a, b, 0n, na, 0n);
  }
}

/** Convert integer to decimal string. */
// local
function acr_tls__numberToString(n) {
  return String(n);
}

/** Tail-recursive binary exponentiation helper (BigInt-safe). */
// local
function acr_tls__exptLoop(b, e, acc) {
  if ((e === 0n)) {
    return acc;
  } else {
    return acr_tls__exptLoop((b * b), al_div(e, 2n), ((al_mod(e, 2n) === 1n) ? (acc * b) : acc));
  }
}

/** Compute integer power b^e (BigInt-safe). */
// local
function acr_tls__expt(b, e) {
  return acr_tls__exptLoop(b, e, 1n);
}

/** Tail-recursive helper converting a list of byte ints into single-byte strings. */
// local
function acr_tls__bytesFromListLoop(lst, acc) {
  if ((lst === null)) {
    return bytesConcat(reverse(acc));
  } else {
    return acr_tls__bytesFromListLoop(tail(lst), cons(bytesByte(head(lst)), acc));
  }
}

/** Build a byte string from a list of byte integers. */
// local
function acr_tls__bytesFromList(lst) {
  return acr_tls__bytesFromListLoop(lst, null);
}

/** Tail-recursive helper gathering random bytes from kernel CSPRNG. */
// local
/** @param {bigint} n @param {bigint} ctr @param {string} acc @caps !fs-ro */
function acr_tls__randomBytesLoop(n, ctr, acc) {
  if ((al_len(acc) >= n)) {
    return al_sub(acc, 0n, n);
  } else {
    const u = readFile("/proc/sys/kernel/random/uuid");
    const chunk = sha256((u + ":" + String(ctr)));
    return acr_tls__randomBytesLoop(n, al_wrap((ctr + 1n)), (acc + chunk));
  }
}

/** Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks. */
// local
/** @param {bigint} n @caps !fs-ro */
function acr_tls__randomBytes(n) {
  return acr_tls__randomBytesLoop(n, 0n, "");
}

/** XOR two equal-length byte strings. */
// local
/** @param {string} a @param {string} b */
function acr_tls__bytesXor(a, b) {
  const n = al_len(a);
  return acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, acc) => {
      if ((i >= n)) {
        return reverse(acc);
      } else {
        return __nl(__nl, al_wrap((i + 1n)), cons((al_at(a, i) ^ al_at(b, i)), acc));
      }
    });
    return __nl(__nl, 0n, null);
  })());
}

/** Encode 16-bit big-endian. */
// local
/** @param {bigint} v */
function acr_tls__bytesU16Be(v) {
  return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Encode 24-bit big-endian. */
// local
/** @param {bigint} v */
function acr_tls__bytesU24Be(v) {
  return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Encode 64-bit big-endian. */
// local
/** @param {bigint} v */
function acr_tls__bytesU64Be(v) {
  return (bytesByte(((v >> 56n) & 255n)) + bytesByte(((v >> 48n) & 255n)) + bytesByte(((v >> 40n) & 255n)) + bytesByte(((v >> 32n) & 255n)) + bytesByte(((v >> 24n) & 255n)) + bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
}

/** Read 16-bit big-endian from string. */
// local
/** @param {string} s @param {bigint} i */
function acr_tls__u16BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
}

/** Read 24-bit big-endian from string. */
// local
/** @param {string} s @param {bigint} i */
function acr_tls__u24BeAt(s, i) {
  return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
}

/** Encode BigInt as 32-byte little-endian string. */
// local
function acr_tls__bigintToBytes32(n) {
  return acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, v, acc) => {
      if ((i >= 32n)) {
        return reverse(acc);
      } else {
        return __nl(__nl, al_wrap((i + 1n)), al_div(v, 256n), cons(al_int(al_mod(v, 256n)), acc));
      }
    });
    return __nl(__nl, 0n, n, null);
  })());
}

/** Decode 32-byte little-endian string to BigInt. */
// local
/** @param {string} s */
function acr_tls__bytes32ToBigint(s) {
  const __nl = ((__nl, i, acc) => {
    if ((i < 0n)) {
      return acc;
    } else {
      return __nl(__nl, al_wrap((i - 1n)), ((acc * 256n) + al_at(s, i)));
    }
  });
  return __nl(__nl, 31n, 0n);
}

/** Mask to 32 bits. */
// local
function acr_tls__u32(x) {
  return (x & 4294967295n);
}

/** Wrapping 32-bit add. */
// local
function acr_tls__u32Plus(a, b) {
  return acr_tls__u32(al_wrap((a + b)));
}

/** 32-bit left rotate. */
// local
/** @param {bigint} v @param {bigint} n */
function acr_tls__u32Rotl(v, n) {
  return acr_tls__u32((al_wrap((v << (n & 63n))) | ((v & 4294967295n) >> (al_wrap((32n - n)) & 63n))));
}

/** Make n zero bytes. */
// local
/** @param {bigint} n */
function acr_tls__zeroBytes(n) {
  return acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, acc) => {
      if ((i >= n)) {
        return reverse(acc);
      } else {
        return __nl(__nl, al_wrap((i + 1n)), cons(0n, acc));
      }
    });
    return __nl(__nl, 0n, null);
  })());
}

/** Curve25519 prime p = 2^255 - 19. */
// local
function acr_tls__x25519P() {
  return 57896044618658097711785492504343953926634992332820282019728792003956564819949n;
}

/** Montgomery ladder constant a24 = 121665. */
// local
function acr_tls__x25519A24() {
  return 121665n;
}

/** Modular add mod p. */
// local
function acr_tls__fpAdd(a, b) {
  return al_mod((a + b), acr_tls__x25519P());
}

/** Modular sub mod p. */
// local
function acr_tls__fpSub(a, b) {
  return al_mod(((a - b) + acr_tls__x25519P()), acr_tls__x25519P());
}

/** Modular mul mod p. */
// local
function acr_tls__fpMul(a, b) {
  return al_mod((a * b), acr_tls__x25519P());
}

/** Modular exponentiation (square-and-multiply). */
// local
function acr_tls__fpPow(base, expVal) {
  const __nl = ((__nl, b, e, acc) => {
    if ((e === 0n)) {
      return acc;
    } else {
      return __nl(__nl, acr_tls__fpMul(b, b), al_div(e, 2n), ((al_mod(e, 2n) === 1n) ? acr_tls__fpMul(acc, b) : acc));
    }
  });
  return __nl(__nl, al_mod(base, acr_tls__x25519P()), expVal, 1n);
}

/** Modular inverse via Fermat (z^(p-2) mod p). */
// local
function acr_tls__fpInv(z) {
  return acr_tls__fpPow(z, (acr_tls__x25519P() - 2n));
}

/** Clamp X25519 scalar per RFC 7748. */
// local
/** @param {string} k */
function acr_tls__x25519ClampScalar(k) {
  const b0 = (al_at(k, 0n) & 248n);
  const b31 = ((al_at(k, 31n) & 127n) | 64n);
  const clamped = (bytesByte(b0) + al_sub(k, 1n, 31n) + bytesByte(b31));
  return acr_tls__bytes32ToBigint(clamped);
}

/** X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u). */
/** @param {string} k @param {string} u */
function acr_tls__x25519Scalarmult(k, u) {
  const scalar = acr_tls__x25519ClampScalar(k);
  const uMasked = (al_sub(u, 0n, 31n) + bytesByte((al_at(u, 31n) & 127n)));
  const uVal = al_mod(acr_tls__bytes32ToBigint(uMasked), acr_tls__x25519P());
  const __nl = ((__nl, i, x2, z2, x3, z3, swap) => {
    if ((i < 0n)) {
      const rx2 = ((swap === 1n) ? x3 : x2);
      const rz2 = ((swap === 1n) ? z3 : z2);
      return acr_tls__bigintToBytes32(acr_tls__fpMul(rx2, acr_tls__fpInv(rz2)));
    } else {
      const bit = al_int(al_mod(al_div(scalar, acr_tls__expt(2n, i)), 2n));
      const s = (swap ^ bit);
      const nx2 = ((s === 1n) ? x3 : x2);
      const nz2 = ((s === 1n) ? z3 : z2);
      const nx3 = ((s === 1n) ? x2 : x3);
      const nz3 = ((s === 1n) ? z2 : z3);
      const a = acr_tls__fpAdd(nx2, nz2);
      const aa = acr_tls__fpMul(a, a);
      const b = acr_tls__fpSub(nx2, nz2);
      const bb = acr_tls__fpMul(b, b);
      const e = acr_tls__fpSub(aa, bb);
      const c = acr_tls__fpAdd(nx3, nz3);
      const d = acr_tls__fpSub(nx3, nz3);
      const da = acr_tls__fpMul(d, a);
      const cb = acr_tls__fpMul(c, b);
      const rx3 = acr_tls__fpMul(acr_tls__fpAdd(da, cb), acr_tls__fpAdd(da, cb));
      const rz3 = acr_tls__fpMul(uVal, acr_tls__fpMul(acr_tls__fpSub(da, cb), acr_tls__fpSub(da, cb)));
      const rx2 = acr_tls__fpMul(aa, bb);
      const rz2 = acr_tls__fpMul(e, acr_tls__fpAdd(aa, acr_tls__fpMul(acr_tls__x25519A24(), e)));
      return __nl(__nl, al_wrap((i - 1n)), rx2, rz2, rx3, rz3, bit);
    }
  });
  return __nl(__nl, 254n, 1n, 0n, uVal, 1n, 0n);
}

/** X25519 base-point multiplication (u = 9). */
/** @param {string} k */
function acr_tls__x25519Base(k) {
  const base9 = (bytesByte(9n) + acr_tls__zeroBytes(31n));
  return acr_tls__x25519Scalarmult(k, base9);
}

/** ChaCha20 quarter-round on 4 state words. */
// local
/** @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d */
function acr_tls__qr(a, b, c, d) {
  const a_2 = acr_tls__u32Plus(a, b);
  const d_2 = acr_tls__u32Rotl((d ^ a_2), 16n);
  const c_2 = acr_tls__u32Plus(c, d_2);
  const b_2 = acr_tls__u32Rotl((b ^ c_2), 12n);
  const a_3 = acr_tls__u32Plus(a_2, b_2);
  const d_3 = acr_tls__u32Rotl((d_2 ^ a_3), 8n);
  const c_3 = acr_tls__u32Plus(c_2, d_3);
  const b_3 = acr_tls__u32Rotl((b_2 ^ c_3), 7n);
  return [a_3, b_3, c_3, d_3];
}

/** Initialize ChaCha20 state from key(32), nonce(12), counter. */
// local
/** @param {string} key @param {bigint} counter @param {string} nonce */
function acr_tls__chacha20InitState(key, counter, nonce) {
  return [
    1634760805n,
    857760878n,
    2036477234n,
    1797285236n,
    bytesU32At(key, 0n),
    bytesU32At(key, 4n),
    bytesU32At(key, 8n),
    bytesU32At(key, 12n),
    bytesU32At(key, 16n),
    bytesU32At(key, 20n),
    bytesU32At(key, 24n),
    bytesU32At(key, 28n),
    counter,
    bytesU32At(nonce, 0n),
    bytesU32At(nonce, 4n),
    bytesU32At(nonce, 8n)
  ];
}

/** Apply a quarter-round to 4 positions in a 16-word state vec. */
// local
/** @param {readonly unknown[]} s @param {bigint} a @param {bigint} b @param {bigint} c @param {bigint} d */
function acr_tls__qrState(s, a, b, c, d) {
  const q = acr_tls__qr(al_at(s, a), al_at(s, b), al_at(s, c), al_at(s, d));
  return mapPut(mapPut(mapPut(mapPut(s, a, nth(0n, q)), b, nth(1n, q)), c, nth(2n, q)), d, nth(3n, q));
}

/** Apply 20 rounds (10 double-rounds) of ChaCha20. */
// local
/** @param {readonly unknown[]} st */
function acr_tls__chacha20Rounds(st) {
  const __nl = ((__nl, r, s) => {
    if ((r >= 10n)) {
      return s;
    } else {
      const s_2 = acr_tls__qrState(s, 0n, 4n, 8n, 12n);
      const s_3 = acr_tls__qrState(s_2, 1n, 5n, 9n, 13n);
      const s_4 = acr_tls__qrState(s_3, 2n, 6n, 10n, 14n);
      const s_5 = acr_tls__qrState(s_4, 3n, 7n, 11n, 15n);
      const s_6 = acr_tls__qrState(s_5, 0n, 5n, 10n, 15n);
      const s_7 = acr_tls__qrState(s_6, 1n, 6n, 11n, 12n);
      const s_8 = acr_tls__qrState(s_7, 2n, 7n, 8n, 13n);
      const s_9 = acr_tls__qrState(s_8, 3n, 4n, 9n, 14n);
      return __nl(__nl, al_wrap((r + 1n)), s_9);
    }
  });
  return __nl(__nl, 0n, st);
}

/** Produce 64-byte ChaCha20 block. */
/** @param {string} key @param {bigint} counter @param {string} nonce */
function acr_tls__chacha20Block(key, counter, nonce) {
  const init = acr_tls__chacha20InitState(key, counter, nonce);
  const mixed = acr_tls__chacha20Rounds(init);
  return bytesConcat(
    (() => {
      const __nl = ((__nl, i, acc) => {
        if ((i >= 16n)) {
          return reverse(acc);
        } else {
          return __nl(__nl, al_wrap((i + 1n)), cons(bytesU32(acr_tls__u32Plus(al_at(init, i), al_at(mixed, i))), acc));
        }
      });
      return __nl(__nl, 0n, null);
    })()
  );
}

/** Encrypt/decrypt with ChaCha20 stream cipher. */
/** @param {string} key @param {bigint} counter @param {string} nonce @param {string} plaintext */
function acr_tls__chacha20Encrypt(key, counter, nonce, plaintext) {
  const n = al_len(plaintext);
  const __nl = ((__nl, i, ctr, acc) => {
    if ((i >= n)) {
      return bytesConcat(reverse(acc));
    } else {
      const block = acr_tls__chacha20Block(key, ctr, nonce);
      const remaining = al_wrap((n - i));
      const chunkLen = ((remaining > 64n) ? 64n : remaining);
      const ptChunk = al_sub(plaintext, i, al_wrap((i + chunkLen)));
      const ksChunk = al_sub(block, 0n, chunkLen);
      const ctChunk = acr_tls__bytesXor(ptChunk, ksChunk);
      return __nl(__nl, al_wrap((i + 64n)), al_wrap((ctr + 1n)), cons(ctChunk, acc));
    }
  });
  return __nl(__nl, 0n, counter, null);
}

/** Poly1305 prime p = 2^130 - 5. */
// local
function acr_tls__poly1305P() {
  return 1361129467683753853853498429727072845819n;
}

/** Clamp Poly1305 r value per RFC 8439. */
// local
/** @param {string} rBytes */
function acr_tls__poly1305Clamp(rBytes) {
  const b0 = al_at(rBytes, 0n);
  const b1 = al_at(rBytes, 1n);
  const b2 = al_at(rBytes, 2n);
  const b3 = (al_at(rBytes, 3n) & 15n);
  const b4 = (al_at(rBytes, 4n) & 252n);
  const b5 = al_at(rBytes, 5n);
  const b6 = al_at(rBytes, 6n);
  const b7 = (al_at(rBytes, 7n) & 15n);
  const b8 = (al_at(rBytes, 8n) & 252n);
  const b9 = al_at(rBytes, 9n);
  const b10 = al_at(rBytes, 10n);
  const b11 = (al_at(rBytes, 11n) & 15n);
  const b12 = (al_at(rBytes, 12n) & 252n);
  const b13 = al_at(rBytes, 13n);
  const b14 = al_at(rBytes, 14n);
  const b15 = (al_at(rBytes, 15n) & 15n);
  const clamped = (bytesByte(b0) + bytesByte(b1) + bytesByte(b2) + bytesByte(b3) + bytesByte(b4) + bytesByte(b5) + bytesByte(b6) + bytesByte(b7) + bytesByte(b8) + bytesByte(b9) + bytesByte(b10) + bytesByte(b11) + bytesByte(b12) + bytesByte(b13) + bytesByte(b14) + bytesByte(b15));
  return acr_tls__bytes32ToBigint((clamped + acr_tls__zeroBytes(16n)));
}

/** Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes). */
/** @param {string} key @param {string} msg */
function acr_tls__poly1305Mac(key, msg) {
  const r = acr_tls__poly1305Clamp(al_sub(key, 0n, 16n));
  const s = acr_tls__bytes32ToBigint((al_sub(key, 16n, 32n) + acr_tls__zeroBytes(16n)));
  const n = al_len(msg);
  const __nl = ((__nl, i, acc) => {
    if ((i >= n)) {
      const final = al_mod((acc + s), acr_tls__expt(2n, 128n));
      return al_sub(acr_tls__bigintToBytes32(final), 0n, 16n);
    } else {
      const remaining = al_wrap((n - i));
      const chunkLen = ((remaining > 16n) ? 16n : remaining);
      const chunk = al_sub(msg, i, al_wrap((i + chunkLen)));
      const blockBytes = (chunk + bytesByte(1n));
      const blockVal = acr_tls__bytes32ToBigint((blockBytes + acr_tls__zeroBytes(al_wrap((31n - chunkLen)))));
      const acc_2 = al_mod(((acc + blockVal) * r), acr_tls__poly1305P());
      return __nl(__nl, al_wrap((i + 16n)), acc_2);
    }
  });
  return __nl(__nl, 0n, 0n);
}

/** Pad to 16-byte boundary. */
// local
/** @param {string} data */
function acr_tls__aeadPad16(data) {
  const rem = al_mod(al_len(data), 16n);
  if ((rem === 0n)) {
    return "";
  } else {
    return acr_tls__zeroBytes(al_wrap((16n - al_int(rem))));
  }
}

/** Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct). */
// local
/** @param {string} aad @param {string} ct */
function acr_tls__aeadConstruct(aad, ct) {
  return (aad + acr_tls__aeadPad16(aad) + ct + acr_tls__aeadPad16(ct) + bytesU64(al_len(aad)) + bytesU64(al_len(ct)));
}

/** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} plaintext */
function acr_tls__aeadEncrypt(key, nonce, aad, plaintext) {
  const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
  const ct = acr_tls__chacha20Encrypt(key, 1n, nonce, plaintext);
  const __th_1 = ct;
  const __th_2 = acr_tls__aeadConstruct(aad, __th_1);
  const __th_3 = acr_tls__poly1305Mac(polyKey, __th_2);
  return (ct + __th_3);
}

/** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. */
/** @param {string} key @param {string} nonce @param {string} aad @param {string} ciphertextTag */
function acr_tls__aeadDecrypt(key, nonce, aad, ciphertextTag) {
  const total = al_len(ciphertextTag);
  if ((total < 16n)) {
    return null;
  } else {
    const ctLen = al_wrap((total - 16n));
    const ct = al_sub(ciphertextTag, 0n, ctLen);
    const tag = al_sub(ciphertextTag, ctLen, total);
    const polyKey = al_sub((acr_tls__chacha20Block(key, 0n, nonce)), 0n, 32n);
    const macData = acr_tls__aeadConstruct(aad, ct);
    const expected = acr_tls__poly1305Mac(polyKey, macData);
    if (al_truthy(acr_tls__bytesCtEq(tag, expected))) {
      return acr_tls__chacha20Encrypt(key, 1n, nonce, ct);
    } else {
      return null;
    }
  }
}

/** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
/** @param {string} salt @param {string} ikm */
function acr_tls__hkdfExtract(salt, ikm) {
  return hmacSha256(salt, ikm);
}

/** HKDF-Expand(prk, info, length). */
/** @param {string} prk @param {string} info @param {bigint} length */
function acr_tls__hkdfExpand(prk, info, length) {
  const __nl = ((__nl, i, prev, acc) => {
    if ((al_len(acc) >= length)) {
      return al_sub(acc, 0n, length);
    } else {
      const block = hmacSha256(prk, (prev + info + bytesByte(i)));
      return __nl(__nl, al_wrap((i + 1n)), block, (acc + block));
    }
  });
  return __nl(__nl, 1n, "", "");
}

/** TLS 1.3 HKDF-Expand-Label. */
/** @param {string} secret @param {string} label @param {string} context @param {bigint} length */
function acr_tls__hkdfExpandLabel(secret, label, context, length) {
  const tlsLabel = ("tls13 " + label);
  const hkdfLabel = (acr_tls__bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context);
  return acr_tls__hkdfExpand(secret, hkdfLabel, length);
}

/** Derive-Secret for TLS 1.3 key schedule. */
/** @param {string} secret @param {string} label @param {string} messages */
function acr_tls__deriveSecret(secret, label, messages) {
  return acr_tls__hkdfExpandLabel(secret, label, sha256(messages), 32n);
}

/** 32 zero bytes for HKDF inputs. */
// local
function acr_tls__zeroKey() {
  return acr_tls__zeroBytes(32n);
}

/** Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash. */
// local
/** @param {string} sharedSecret @param {string} helloHash */
function acr_tls__tls13DeriveHsSecrets(sharedSecret, helloHash) {
  const earlySecret = acr_tls__hkdfExtract(acr_tls__zeroKey(), acr_tls__zeroKey());
  const derived = acr_tls__deriveSecret(earlySecret, "derived", "");
  const hsSecret = acr_tls__hkdfExtract(derived, sharedSecret);
  const cHs = acr_tls__hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32n);
  const sHs = acr_tls__hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32n);
  const cKey = acr_tls__hkdfExpandLabel(cHs, "key", "", 32n);
  const cIv = acr_tls__hkdfExpandLabel(cHs, "iv", "", 12n);
  const sKey = acr_tls__hkdfExpandLabel(sHs, "key", "", 32n);
  const sIv = acr_tls__hkdfExpandLabel(sHs, "iv", "", 12n);
  return new Map([
    [sym("hs-secret"), hsSecret],
    [sym("c-hs"), cHs],
    [sym("s-hs"), sHs],
    [sym("c-key"), cKey],
    [sym("c-iv"), cIv],
    [sym("s-key"), sKey],
    [sym("s-iv"), sIv]
  ]);
}

/** Derive TLS 1.3 application secrets. */
// local
/** @param {string} hsSecret @param {string} fullHash */
function acr_tls__tls13DeriveAppSecrets(hsSecret, fullHash) {
  const derived = acr_tls__deriveSecret(hsSecret, "derived", "");
  const master = acr_tls__hkdfExtract(derived, acr_tls__zeroKey());
  const cAp = acr_tls__hkdfExpandLabel(master, "c ap traffic", fullHash, 32n);
  const sAp = acr_tls__hkdfExpandLabel(master, "s ap traffic", fullHash, 32n);
  const cKey = acr_tls__hkdfExpandLabel(cAp, "key", "", 32n);
  const cIv = acr_tls__hkdfExpandLabel(cAp, "iv", "", 12n);
  const sKey = acr_tls__hkdfExpandLabel(sAp, "key", "", 32n);
  const sIv = acr_tls__hkdfExpandLabel(sAp, "iv", "", 12n);
  return new Map([
    [sym("c-key"), cKey],
    [sym("c-iv"), cIv],
    [sym("s-key"), sKey],
    [sym("s-iv"), sIv],
    [sym("c-ap"), cAp],
    [sym("s-ap"), sAp]
  ]);
}

/** Compute finished verify data. */
// local
/** @param {string} baseKey @param {string} th */
function acr_tls__tls13FinishedVerify(baseKey, th) {
  const fk = acr_tls__hkdfExpandLabel(baseKey, "finished", "", 32n);
  return hmacSha256(fk, th);
}

/** XOR two BigInts as 64-bit values. */
// local
function acr_tls__bigXor64(a, b) {
  const a_2 = al_mod(a, acr_tls__expt(2n, 64n));
  const b_2 = al_mod(b, acr_tls__expt(2n, 64n));
  const __nl = ((__nl, i, acc) => {
    if ((i >= 64n)) {
      return acc;
    } else {
      const ba = al_int(al_mod(al_div(a_2, acr_tls__expt(2n, i)), 2n));
      const bb = al_int(al_mod(al_div(b_2, acr_tls__expt(2n, i)), 2n));
      const bx = (ba ^ bb);
      return __nl(__nl, al_wrap((i + 1n)), ((bx === 1n) ? (acc + acr_tls__expt(2n, i)) : acc));
    }
  });
  return __nl(__nl, 0n, 0n);
}

/** BigInt right-rotate for 64-bit values. */
// local
function acr_tls__bigRotr64(v, n) {
  return (al_div(al_mod(v, acr_tls__expt(2n, 64n)), acr_tls__expt(2n, n)) + (al_mod(v, acr_tls__expt(2n, n)) * acr_tls__expt(2n, (64n - n))));
}

/** BigInt right-shift for 64-bit values. */
// local
function acr_tls__bigShr64(v, n) {
  return al_div(al_mod(v, acr_tls__expt(2n, 64n)), acr_tls__expt(2n, n));
}

/** BigInt 64-bit mask. */
// local
function acr_tls__bigMask64(v) {
  return al_mod(v, acr_tls__expt(2n, 64n));
}

/** XOR three 64-bit BigInts. */
// local
function acr_tls__xor364(a, b, c) {
  return acr_tls__bigXor64(acr_tls__bigXor64(a, b), c);
}

/** SHA-512 Ch(x,y,z) bitwise. */
// local
function acr_tls__sha512Ch(x, y, z) {
  const x_2 = al_mod(x, acr_tls__expt(2n, 64n));
  const y_2 = al_mod(y, acr_tls__expt(2n, 64n));
  const z_2 = al_mod(z, acr_tls__expt(2n, 64n));
  const __nl = ((__nl, i, acc) => {
    if ((i >= 64n)) {
      return acc;
    } else {
      const bx = al_int(al_mod(al_div(x_2, acr_tls__expt(2n, i)), 2n));
      const by = al_int(al_mod(al_div(y_2, acr_tls__expt(2n, i)), 2n));
      const bz = al_int(al_mod(al_div(z_2, acr_tls__expt(2n, i)), 2n));
      const bit = ((bx & by) ^ ((bx ^ 1n) & bz));
      return __nl(__nl, al_wrap((i + 1n)), ((bit === 1n) ? (acc + acr_tls__expt(2n, i)) : acc));
    }
  });
  return __nl(__nl, 0n, 0n);
}

/** SHA-512 Maj(x,y,z) bitwise. */
// local
function acr_tls__sha512Maj(x, y, z) {
  const x_2 = al_mod(x, acr_tls__expt(2n, 64n));
  const y_2 = al_mod(y, acr_tls__expt(2n, 64n));
  const z_2 = al_mod(z, acr_tls__expt(2n, 64n));
  const __nl = ((__nl, i, acc) => {
    if ((i >= 64n)) {
      return acc;
    } else {
      const bx = al_int(al_mod(al_div(x_2, acr_tls__expt(2n, i)), 2n));
      const by = al_int(al_mod(al_div(y_2, acr_tls__expt(2n, i)), 2n));
      const bz = al_int(al_mod(al_div(z_2, acr_tls__expt(2n, i)), 2n));
      const bit = (((bx & by) ^ (bx & bz)) ^ (by & bz));
      return __nl(__nl, al_wrap((i + 1n)), ((bit === 1n) ? (acc + acr_tls__expt(2n, i)) : acc));
    }
  });
  return __nl(__nl, 0n, 0n);
}

/** SHA-512 lowercase sigma0. */
// local
function acr_tls__sha512S0(x) {
  return acr_tls__xor364(acr_tls__bigRotr64(x, 1n), acr_tls__bigRotr64(x, 8n), acr_tls__bigShr64(x, 7n));
}

/** SHA-512 lowercase sigma1. */
// local
function acr_tls__sha512S1(x) {
  return acr_tls__xor364(acr_tls__bigRotr64(x, 19n), acr_tls__bigRotr64(x, 61n), acr_tls__bigShr64(x, 6n));
}

/** SHA-512 uppercase Sigma0. */
// local
function acr_tls__sha512CapS0(x) {
  return acr_tls__xor364(acr_tls__bigRotr64(x, 28n), acr_tls__bigRotr64(x, 34n), acr_tls__bigRotr64(x, 39n));
}

/** SHA-512 uppercase Sigma1. */
// local
function acr_tls__sha512CapS1(x) {
  return acr_tls__xor364(acr_tls__bigRotr64(x, 14n), acr_tls__bigRotr64(x, 18n), acr_tls__bigRotr64(x, 41n));
}

/** Read 64-bit big-endian from byte string. */
// local
/** @param {string} s @param {bigint} i */
function acr_tls__getU64Be(s, i) {
  const __nl = ((__nl, j, acc) => {
    if ((j >= 8n)) {
      return acc;
    } else {
      return __nl(__nl, al_wrap((j + 1n)), ((acc * 256n) + al_at(s, al_wrap((i + j)))));
    }
  });
  return __nl(__nl, 0n, 0n);
}

/** Encode 64-bit BigInt as 8 big-endian bytes. */
// local
function acr_tls__putU64Be(v) {
  return acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, acc) => {
      if ((i >= 8n)) {
        return acc;
      } else {
        return __nl(__nl, al_wrap((i + 1n)), cons(al_int(al_mod(al_div(v, acr_tls__expt(2n, al_wrap((i * 8n)))), 256n)), acc));
      }
    });
    return __nl(__nl, 0n, null);
  })());
}

/** SHA-512 round constants. */
// local
function acr_tls__sha512K() {
  return [
    4794697086780616226n,
    8158064640168781261n,
    13096744586834688815n,
    16840607885511220156n,
    4131703408338449720n,
    6480981068601479193n,
    10538285296894168987n,
    12329834152419229976n,
    15566598209576043074n,
    1334009975649890238n,
    2608012711638119052n,
    6128411473006802146n,
    8268148722764581231n,
    9286055187155687089n,
    11230858885718282805n,
    13951009754708518548n,
    16472876342353939154n,
    17275323862435702243n,
    1135362057144423861n,
    2597628984639134821n,
    3308224258029322869n,
    5365058923640841347n,
    6679025012923562964n,
    8573033837759648693n,
    10970295158949994411n,
    12119686244451234320n,
    12683024718118986047n,
    13788192230050041572n,
    14330467153632333762n,
    15395433587784984357n,
    489312712824947311n,
    1452737877330783856n,
    2861767655752347644n,
    3322285676063803686n,
    5560940570517711597n,
    5996557281743188959n,
    7280758554555802590n,
    8532644243296465576n,
    9350256976987008742n,
    10552545826968843579n,
    11727347734174303076n,
    12113106623233404929n,
    14000437183269869457n,
    14369950271660146224n,
    15101387698204529176n,
    15463397548674623760n,
    17586052441742319658n,
    1182934255886127544n,
    1847814050463011016n,
    2177327727835720531n,
    2830643537854262169n,
    3796741975233480872n,
    4115178125766777443n,
    5681478168544905931n,
    6601373596472566643n,
    7507060721942968483n,
    8399075790359081724n,
    8693463985226723168n,
    9568029438360202098n,
    10144078919501101548n,
    10430055236837252648n,
    11840083180663258601n,
    13761210420658862357n,
    14299343276471374635n,
    14566680578165727644n,
    15097957966210449927n,
    16922976911328602910n,
    17689382322260857208n,
    500013540394364858n,
    748580250866718886n,
    1242879168328830382n,
    1977374033974150939n,
    2944078676154940804n,
    3659926193048069267n,
    4368137639120453308n,
    4836135668995329356n,
    5532061633213252278n,
    6448918945643986474n,
    6902733635092675308n,
    7801388544844847127n
  ];
}

/** SHA-512 initial hash values. */
// local
function acr_tls__sha512H0() {
  return [
    7640891576956012808n,
    13503953896175478587n,
    4354685564936845355n,
    11912009170470909681n,
    5840696475078001361n,
    11170449401992604703n,
    2270897969802886507n,
    6620516959819538809n
  ];
}

/** Pad message for SHA-512. */
// local
/** @param {string} msg */
function acr_tls__sha512Pad(msg) {
  const ml = al_len(msg);
  const mlBits = (ml * 8n);
  const padded = (msg + bytesByte(128n));
  const pl = al_len(padded);
  const rem = al_mod(pl, 128n);
  const zerosNeeded = ((al_int(rem) > 112n) ? al_wrap((240n - al_int(rem))) : al_wrap((112n - al_int(rem))));
  const padded_2 = (padded + acr_tls__zeroBytes(zerosNeeded));
  const padded_3 = (padded_2 + acr_tls__putU64Be(0n) + acr_tls__putU64Be(mlBits));
  return padded_3;
}

/** Process one SHA-512 block (128 bytes). */
// local
/** @param {string} blk @param {readonly unknown[]} h */
function acr_tls__sha512Block(blk, h) {
  const k = acr_tls__sha512K();
  const w = (() => {
    const __nl = ((__nl, i, wv) => {
      if ((i >= 80n)) {
        return wv;
      } else if ((i < 16n)) {
        return __nl(__nl, al_wrap((i + 1n)), mapPut(wv, i, acr_tls__getU64Be(blk, al_wrap((i * 8n)))));
      } else {
        const w2 = al_at(wv, al_wrap((i - 2n)));
        const w7 = al_at(wv, al_wrap((i - 7n)));
        const w15 = al_at(wv, al_wrap((i - 15n)));
        const w16 = al_at(wv, al_wrap((i - 16n)));
        const val = acr_tls__bigMask64((acr_tls__sha512S1(w2) + (w7 + (acr_tls__sha512S0(w15) + w16))));
        return __nl(__nl, al_wrap((i + 1n)), mapPut(wv, i, val));
      }
    });
    return __nl(__nl, 0n, [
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
      0n,
      0n,
      0n
    ]);
  })();
  const __nl = ((__nl, i, a, b, c, d, e, f, g, hh) => {
    if ((i >= 80n)) {
      return [
        acr_tls__bigMask64((al_at(h, 0n) + a)),
        acr_tls__bigMask64((al_at(h, 1n) + b)),
        acr_tls__bigMask64((al_at(h, 2n) + c)),
        acr_tls__bigMask64((al_at(h, 3n) + d)),
        acr_tls__bigMask64((al_at(h, 4n) + e)),
        acr_tls__bigMask64((al_at(h, 5n) + f)),
        acr_tls__bigMask64((al_at(h, 6n) + g)),
        acr_tls__bigMask64((al_at(h, 7n) + hh))
      ];
    } else {
      const t1 = acr_tls__bigMask64((hh + (acr_tls__sha512CapS1(e) + (acr_tls__sha512Ch(e, f, g) + (al_at(k, i) + al_at(w, i))))));
      const t2 = acr_tls__bigMask64((acr_tls__sha512CapS0(a) + acr_tls__sha512Maj(a, b, c)));
      return __nl(__nl, al_wrap((i + 1n)), acr_tls__bigMask64((t1 + t2)), a, b, c, acr_tls__bigMask64((d + t1)), e, f, g);
    }
  });
  return __nl(__nl, 0n, al_at(h, 0n), al_at(h, 1n), al_at(h, 2n), al_at(h, 3n), al_at(h, 4n), al_at(h, 5n), al_at(h, 6n), al_at(h, 7n));
}

/** Compute SHA-512 hash (64-byte raw digest). */
/** @param {string} msg */
function acr_tls__sha512(msg) {
  const padded = acr_tls__sha512Pad(msg);
  const nblocks = al_div(al_len(padded), 128n);
  const __nl = ((__nl, i, h) => {
    if ((i >= nblocks)) {
      return bytesConcat(
        (() => {
          const __nl_2 = ((__nl_2, j, acc) => {
            if ((j >= 8n)) {
              return reverse(acc);
            } else {
              return __nl_2(__nl_2, al_wrap((j + 1n)), cons(acr_tls__putU64Be(al_at(h, j)), acc));
            }
          });
          return __nl_2(__nl_2, 0n, null);
        })()
      );
    } else {
      return __nl(__nl, al_wrap((i + 1n)), acr_tls__sha512Block(al_sub(padded, al_wrap((i * 128n)), al_wrap((al_wrap((i + 1n)) * 128n))), h));
    }
  });
  return __nl(__nl, 0n, acr_tls__sha512H0());
}

/** Ed25519 prime (same as X25519). */
// local
function acr_tls__edP() {
  return acr_tls__x25519P();
}

/** Ed25519 curve constant d = -121665 / 121666 mod p. */
// local
function acr_tls__edD() {
  return 37095705934669439343138083508754565189542113879843219016388785533085940283555n;
}

/** Ed25519 group order L. */
// local
function acr_tls__edL() {
  return 7237005577332262213973186563042994240857116359379907606001950938285454250989n;
}

/** Ed25519 base point y coordinate (4/5 mod p). */
// local
function acr_tls__edBy() {
  return 46316835694926478169428394003475163141307993866256225615783033603165251855960n;
}

/** Recover x from y for Ed25519. */
// local
function acr_tls__edRecoverX(y) {
  const y2 = acr_tls__fpMul(y, y);
  const num = acr_tls__fpSub(y2, 1n);
  const den = acr_tls__fpAdd(acr_tls__fpMul(acr_tls__edD(), y2), 1n);
  const x2 = acr_tls__fpMul(num, acr_tls__fpInv(den));
  const x = acr_tls__fpPow(x2, al_div((acr_tls__edP() + 3n), 8n));
  const x_2 = (
    (!(acr_tls__fpMul(x, x) === x2))
      ? acr_tls__fpMul(x, acr_tls__fpPow(2n, al_div((acr_tls__edP() - 1n), 4n)))
      : x
  );
  const x_3 = ((al_mod(x_2, 2n) === 1n) ? acr_tls__fpSub(acr_tls__edP(), x_2) : x_2);
  return x_3;
}

/** Ed25519 base point x coordinate. */
// local
function acr_tls__edBx() {
  return 15112221349535400772501151409588531511454012693041857206046113283949847762202n;
}

/** Ed25519 base point in extended coordinates (x, y, z, t). */
// local
function acr_tls__edB() {
  return [acr_tls__edBx(), acr_tls__edBy(), 1n, acr_tls__fpMul(acr_tls__edBx(), acr_tls__edBy())];
}

/** Ed25519 identity point. */
// local
function acr_tls__edIdentity() {
  return [0n, 1n, 1n, 0n];
}

/** Ed25519 extended point addition. */
// local
function acr_tls__edPointAdd(p1, p2) {
  const x1 = nth(0n, p1);
  const y1 = nth(1n, p1);
  const z1 = nth(2n, p1);
  const t1 = nth(3n, p1);
  const x2 = nth(0n, p2);
  const y2 = nth(1n, p2);
  const z2 = nth(2n, p2);
  const t2 = nth(3n, p2);
  const a = acr_tls__fpMul(acr_tls__fpSub(y1, x1), acr_tls__fpSub(y2, x2));
  const b = acr_tls__fpMul(acr_tls__fpAdd(y1, x1), acr_tls__fpAdd(y2, x2));
  const c = acr_tls__fpMul(acr_tls__fpMul(2n, acr_tls__fpMul(acr_tls__edD(), t1)), t2);
  const dd = acr_tls__fpMul(2n, acr_tls__fpMul(z1, z2));
  const e = acr_tls__fpSub(b, a);
  const f = acr_tls__fpSub(dd, c);
  const g = acr_tls__fpAdd(dd, c);
  const hv = acr_tls__fpAdd(b, a);
  const x3 = acr_tls__fpMul(e, f);
  const y3 = acr_tls__fpMul(g, hv);
  const t3 = acr_tls__fpMul(e, hv);
  const z3 = acr_tls__fpMul(f, g);
  return [x3, y3, z3, t3];
}

/** Ed25519 scalar multiplication via double-and-add. */
// local
function acr_tls__edScalarmult(scalar, point) {
  const __nl = ((__nl, i, acc) => {
    if ((i < 0n)) {
      return acc;
    } else {
      const acc2 = acr_tls__edPointAdd(acc, acc);
      const bit = al_int(al_mod(al_div(scalar, acr_tls__expt(2n, i)), 2n));
      const acc2_2 = ((bit === 1n) ? acr_tls__edPointAdd(acc2, point) : acc2);
      return __nl(__nl, al_wrap((i - 1n)), acc2_2);
    }
  });
  return __nl(__nl, 255n, acr_tls__edIdentity());
}

/** Encode Ed25519 point to 32 bytes. */
// local
function acr_tls__edEncodePoint(pt) {
  const x = nth(0n, pt);
  const y = nth(1n, pt);
  const z = nth(2n, pt);
  const zi = acr_tls__fpInv(z);
  const xn = acr_tls__fpMul(x, zi);
  const yn = acr_tls__fpMul(y, zi);
  const enc = acr_tls__bigintToBytes32(yn);
  if ((al_mod(xn, 2n) === 1n)) {
    return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | 128n)));
  } else {
    return enc;
  }
}

/** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
// local
/** @param {string} s */
function acr_tls__edDecodePoint(s) {
  const y = acr_tls__bytes32ToBigint((al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n))));
  const xSign = (al_at(s, 31n) & 128n);
  if ((y >= acr_tls__edP())) {
    return null;
  } else {
    const y2 = acr_tls__fpMul(y, y);
    const num = acr_tls__fpSub(y2, 1n);
    const den = acr_tls__fpAdd(acr_tls__fpMul(acr_tls__edD(), y2), 1n);
    const x2 = acr_tls__fpMul(num, acr_tls__fpInv(den));
    const x = acr_tls__fpPow(x2, al_div((acr_tls__edP() + 3n), 8n));
    const x_2 = (
      (!(acr_tls__fpMul(x, x) === x2))
        ? acr_tls__fpMul(x, acr_tls__fpPow(2n, al_div((acr_tls__edP() - 1n), 4n)))
        : x
    );
    if ((!(acr_tls__fpMul(x_2, x_2) === x2))) {
      return null;
    } else if (((x_2 === 0n) && (!(xSign === 0n)))) {
      return null;
    } else {
      const x_3 = (((al_mod(x_2, 2n) === 0n) && (!(xSign === 0n))) ? acr_tls__fpSub(acr_tls__edP(), x_2) : (((al_mod(x_2, 2n) === 1n) && (xSign === 0n)) ? acr_tls__fpSub(acr_tls__edP(), x_2) : x_2));
      return [x_3, y, 1n, acr_tls__fpMul(x_3, y)];
    }
  }
}

/** Expand Ed25519 secret: returns (cons scalar prefix). */
// local
/** @param {string} seed */
function acr_tls__edExpandSecret(seed) {
  const h = acr_tls__sha512(seed);
  const aBytes = al_sub(h, 0n, 32n);
  const b0 = (al_at(aBytes, 0n) & 248n);
  const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
  const a = acr_tls__bytes32ToBigint((bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31)));
  return cons(a, al_sub(h, 32n, 64n));
}

/** Compute Ed25519 public key from seed. */
// local
/** @param {string} seed */
function acr_tls__ed25519Pubkey(seed) {
  const expanded = acr_tls__edExpandSecret(seed);
  const a = head(expanded);
  return acr_tls__edEncodePoint(acr_tls__edScalarmult(a, acr_tls__edB()));
}

/** Reduce 64-byte hash mod L. */
// local
/** @param {string} h */
function acr_tls__edHashToScalar(h) {
  const __nl = ((__nl, i, acc) => {
    if ((i < 0n)) {
      return al_mod(acc, acr_tls__edL());
    } else {
      return __nl(__nl, al_wrap((i - 1n)), ((acc * 256n) + al_at(h, i)));
    }
  });
  return __nl(__nl, 63n, 0n);
}

/** Sign a message with Ed25519 (returns 64-byte signature). */
/** @param {string} seed @param {string} msg */
function acr_tls__ed25519Sign(seed, msg) {
  const expanded = acr_tls__edExpandSecret(seed);
  const a = head(expanded);
  const prefix = tail(expanded);
  const pub = acr_tls__edEncodePoint(acr_tls__edScalarmult(a, acr_tls__edB()));
  const rHash = acr_tls__sha512((prefix + msg));
  const rSc = acr_tls__edHashToScalar(rHash);
  const rEnc = acr_tls__edEncodePoint(acr_tls__edScalarmult(rSc, acr_tls__edB()));
  const kHash = acr_tls__sha512((rEnc + pub + msg));
  const k = acr_tls__edHashToScalar(kHash);
  const sv = al_mod((rSc + (k * a)), acr_tls__edL());
  return (rEnc + acr_tls__bigintToBytes32(sv));
}

/** Verify Ed25519 signature with strict validation. */
/** @param {string} pub @param {string} msg @param {string} sig */
function acr_tls__ed25519Verify(pub, msg, sig) {
  if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
    return null;
  } else {
    const rBytes = al_sub(sig, 0n, 32n);
    const sv = acr_tls__bytes32ToBigint(al_sub(sig, 32n, 64n));
    if (((sv < 0n) || (sv >= acr_tls__edL()))) {
      return null;
    } else {
      const rPt = acr_tls__edDecodePoint(rBytes);
      const aPt = acr_tls__edDecodePoint(pub);
      if (((rPt === null) || (aPt === null))) {
        return null;
      } else if (((nth(0n, aPt) === 0n) && (nth(1n, aPt) === 1n))) {
        return null;
      } else {
        const cofactorEnc = acr_tls__edEncodePoint(acr_tls__edScalarmult(8n, aPt));
        if (al_equal(cofactorEnc, acr_tls__edEncodePoint(acr_tls__edIdentity()))) {
          return null;
        } else {
          const kHash = acr_tls__sha512((rBytes + pub + msg));
          const k = acr_tls__edHashToScalar(kHash);
          const sb = acr_tls__edScalarmult(sv, acr_tls__edB());
          const ka = acr_tls__edScalarmult(k, aPt);
          const rka = acr_tls__edPointAdd(rPt, ka);
          const lhs = acr_tls__edEncodePoint(sb);
          const rhs = acr_tls__edEncodePoint(rka);
          return al_equal(lhs, rhs);
        }
      }
    }
  }
}

/** DER encode length. */
// local
/** @param {bigint} n */
function acr_tls__derLength(n) {
  if ((n < 128n)) {
    return bytesByte(n);
  } else if ((n < 256n)) {
    return (bytesByte(129n) + bytesByte(n));
  } else {
    return (bytesByte(130n) + acr_tls__bytesU16Be(n));
  }
}

/** DER wrap content with tag. */
// local
/** @param {bigint} tag @param {string} content */
function acr_tls__derWrap(tag, content) {
  return (bytesByte(tag) + acr_tls__derLength(al_len(content)) + content);
}

/** DER SEQUENCE. */
// local
function acr_tls__derSeq(content) {
  return acr_tls__derWrap(48n, content);
}

/** DER BIT STRING with 0 unused bits. */
// local
/** @param {string} content */
function acr_tls__derBitstring(content) {
  return acr_tls__derWrap(3n, (bytesByte(0n) + content));
}

/** Ed25519 OID: 1.3.101.112. */
// local
function acr_tls__ed25519Oid() {
  return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
}

/** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
/** @caps !fs-ro */
function acr_tls__acrTlsSelfSignedCert() {
  const seed = acr_tls__randomBytes(32n);
  const pub = acr_tls__ed25519Pubkey(seed);
  const version = acr_tls__derWrap(160n, acr_tls__derWrap(2n, bytesByte(2n)));
  const serial = acr_tls__derWrap(2n, bytesByte(1n));
  const sigAlg = acr_tls__derSeq(acr_tls__ed25519Oid());
  const cnOid = (bytesByte(85n) + bytesByte(4n) + bytesByte(3n));
  const issuer = acr_tls__derSeq(acr_tls__derWrap(49n, acr_tls__derSeq((acr_tls__derWrap(6n, cnOid) + acr_tls__derWrap(12n, "alien")))));
  const validity = acr_tls__derSeq((acr_tls__derWrap(23n, "240101000000Z") + acr_tls__derWrap(23n, "340101000000Z")));
  const spki = acr_tls__derSeq((acr_tls__derSeq(acr_tls__ed25519Oid()) + acr_tls__derBitstring(pub)));
  const tbs = acr_tls__derSeq((version + serial + sigAlg + issuer + validity + issuer + spki));
  const sig = acr_tls__ed25519Sign(seed, tbs);
  const cert = acr_tls__derSeq((tbs + sigAlg + acr_tls__derBitstring(sig)));
  return cons(cert, seed);
}

/** Write a TLS plaintext record to fd. */
// local
/** @param {bigint} fd @param {bigint} ct @param {string} body @caps !io */
function acr_tls__tlsWriteRecord(fd, ct, body) {
  const hdr = (bytesByte(ct) + bytesByte(3n) + bytesByte(3n) + acr_tls__bytesU16Be(al_len(body)));
  return acrTcpWrite(fd, (hdr + body), 10000n);
}

/** Build nonce by XORing IV with sequence number. */
// local
/** @param {string} iv @param {bigint} seq */
function acr_tls__tlsNonce(iv, seq) {
  const seqBytes = (acr_tls__zeroBytes(4n) + acr_tls__bytesU64Be(seq));
  return acr_tls__bytesXor(iv, seqBytes);
}

/** Write an encrypted TLS 1.3 record. */
// local
/** @param {bigint} fd @param {string} key @param {string} iv @param {bigint} seq @param {bigint} ct @param {string} body @caps !io */
function acr_tls__tlsWriteEnc(fd, key, iv, seq, ct, body) {
  const inner = (body + bytesByte(ct));
  const nonce = acr_tls__tlsNonce(iv, seq);
  const encLen = al_wrap((al_len(inner) + 16n));
  const aad = (bytesByte(23n) + bytesByte(3n) + bytesByte(3n) + acr_tls__bytesU16Be(encLen));
  const encrypted = acr_tls__aeadEncrypt(key, nonce, aad, inner);
  return acrTcpWrite(fd, (aad + encrypted), 10000n);
}

/** Tail-recursive helper reading exact remaining bytes from fd. */
// local
/** @param {bigint} fd @param {bigint} remaining @param {bigint} timeoutMs @param {string} acc @caps !io */
function acr_tls__tcpReadExactLoop(fd, remaining, timeoutMs, acc) {
  if ((remaining <= 0n)) {
    return acc;
  } else {
    const chunk = acrTcpRead(fd, remaining, timeoutMs);
    if (((chunk === null) || al_equal(chunk, ""))) {
      return null;
    } else {
      return acr_tls__tcpReadExactLoop(fd, al_wrap((remaining - al_len(chunk))), timeoutMs, (acc + chunk));
    }
  }
}

/** Read exactly n bytes from fd. */
// local
/** @param {bigint} fd @param {bigint} n @param {bigint} timeoutMs @caps !io */
function acr_tls__tcpReadExact(fd, n, timeoutMs) {
  return acr_tls__tcpReadExactLoop(fd, n, timeoutMs, "");
}

/** Read one TLS record. Returns (cons content-type body) or nil. */
// local
/** @param {bigint} fd @param {bigint} timeoutMs @caps !io */
function acr_tls__tlsReadRecord(fd, timeoutMs) {
  const hdr = acr_tls__tcpReadExact(fd, 5n, timeoutMs);
  if ((hdr === null)) {
    return null;
  } else {
    const ct = al_at(hdr, 0n);
    const recLen = acr_tls__u16BeAt(hdr, 3n);
    const body = acr_tls__tcpReadExact(fd, recLen, timeoutMs);
    if ((body === null)) {
      return null;
    } else {
      return cons(ct, body);
    }
  }
}

/** Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil. */
// local
/** @param {string} body @param {string} key @param {string} iv @param {bigint} seq */
function acr_tls__tlsDecryptRecord(body, key, iv, seq) {
  const nonce = acr_tls__tlsNonce(iv, seq);
  const aad = (bytesByte(23n) + bytesByte(3n) + bytesByte(3n) + acr_tls__bytesU16Be(al_len(body)));
  const inner = acr_tls__aeadDecrypt(key, nonce, aad, body);
  if ((inner === null)) {
    return null;
  } else {
    const __nl = ((__nl, i) => {
      if ((i < 0n)) {
        return null;
      } else {
        const b = al_at(inner, i);
        if ((b === 0n)) {
          return __nl(__nl, al_wrap((i - 1n)));
        } else {
          return cons(b, al_sub(inner, 0n, i));
        }
      }
    });
    return __nl(__nl, al_wrap((al_len(inner) - 1n)));
  }
}

/** Build ClientHello handshake message. */
// local
/** @param {string} random @param {string} pubKey */
function acr_tls__tlsBuildClientHello(random, pubKey) {
  const ciphers = (acr_tls__bytesU16Be(2n) + bytesByte(19n) + bytesByte(3n));
  const comp = (bytesByte(1n) + bytesByte(0n));
  const extVer = (acr_tls__bytesU16Be(43n) + acr_tls__bytesU16Be(3n) + bytesByte(2n) + bytesByte(3n) + bytesByte(4n));
  const extGrp = (acr_tls__bytesU16Be(10n) + acr_tls__bytesU16Be(4n) + acr_tls__bytesU16Be(2n) + acr_tls__bytesU16Be(29n));
  const extSig = (acr_tls__bytesU16Be(13n) + acr_tls__bytesU16Be(4n) + acr_tls__bytesU16Be(2n) + bytesByte(8n) + bytesByte(7n));
  const ke = (acr_tls__bytesU16Be(29n) + acr_tls__bytesU16Be(32n) + pubKey);
  const extKs = (acr_tls__bytesU16Be(51n) + acr_tls__bytesU16Be(al_wrap((2n + al_len(ke)))) + acr_tls__bytesU16Be(al_len(ke)) + ke);
  const sniHost = "localhost";
  const sniE = (bytesByte(0n) + acr_tls__bytesU16Be(al_len(sniHost)) + sniHost);
  const extSni = (acr_tls__bytesU16Be(0n) + acr_tls__bytesU16Be(al_wrap((2n + al_len(sniE)))) + acr_tls__bytesU16Be(al_len(sniE)) + sniE);
  const exts = (extSni + extVer + extGrp + extSig + extKs);
  const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + acr_tls__bytesU16Be(al_len(exts)) + exts);
  return (bytesByte(1n) + acr_tls__bytesU24Be(al_len(chBody)) + chBody);
}

/** Build ServerHello handshake message. */
// local
/** @param {string} random @param {string} pubKey @param {string} sessionId */
function acr_tls__tlsBuildServerHello(random, pubKey, sessionId) {
  const extVer = (acr_tls__bytesU16Be(43n) + acr_tls__bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
  const extKs = (acr_tls__bytesU16Be(51n) + acr_tls__bytesU16Be(36n) + acr_tls__bytesU16Be(29n) + acr_tls__bytesU16Be(32n) + pubKey);
  const exts = (extVer + extKs);
  const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesByte(19n) + bytesByte(3n) + bytesByte(0n) + acr_tls__bytesU16Be(al_len(exts)) + exts);
  return (bytesByte(2n) + acr_tls__bytesU24Be(al_len(shBody)) + shBody);
}

/** Parse ServerHello to extract X25519 public key (fully bounds-checked). */
// local
/** @param {string} sh */
function acr_tls__tlsParseServerHello(sh) {
  const slen = al_len(sh);
  if (((slen < 4n) || (!(al_at(sh, 0n) === 2n)))) {
    return null;
  } else {
    const blen = acr_tls__u24BeAt(sh, 1n);
    if ((al_wrap((4n + blen)) > slen)) {
      return null;
    } else {
      const b = al_sub(sh, 4n, al_wrap((4n + blen)));
      const bn = al_len(b);
      if ((bn < 40n)) {
        return null;
      } else {
        const sidLen = al_at(b, 34n);
        const off = al_wrap((38n + sidLen));
        if ((al_wrap((off + 2n)) > bn)) {
          return null;
        } else {
          const extLen = acr_tls__u16BeAt(b, off);
          const estart = al_wrap((off + 2n));
          const eend = al_wrap((estart + extLen));
          if ((eend > bn)) {
            return null;
          } else {
            const __nl = ((__nl, i) => {
              if ((i >= eend)) {
                return null;
              } else if ((al_wrap((i + 4n)) > eend)) {
                return null;
              } else {
                const etype = acr_tls__u16BeAt(b, i);
                const elen = acr_tls__u16BeAt(b, al_wrap((i + 2n)));
                const eoff = al_wrap((i + 4n));
                if ((al_wrap((eoff + elen)) > eend)) {
                  return null;
                } else if ((etype === 51n)) {
                  if ((elen < 4n)) {
                    return null;
                  } else {
                    const klen = acr_tls__u16BeAt(b, al_wrap((eoff + 2n)));
                    if ((al_wrap((al_wrap((eoff + 4n)) + klen)) > al_wrap((eoff + elen)))) {
                      return null;
                    } else {
                      return al_sub(b, al_wrap((eoff + 4n)), al_wrap((al_wrap((eoff + 4n)) + klen)));
                    }
                  }
                } else {
                  return __nl(__nl, al_wrap((eoff + elen)));
                }
              }
            });
            return __nl(__nl, estart);
          }
        }
      }
    }
  }
}

/** Parse ClientHello to extract X25519 public key (bounds-checked). */
// local
/** @param {string} ch */
function acr_tls__tlsParseClientHello(ch) {
  const clen = al_len(ch);
  if (((clen < 4n) || (!(al_at(ch, 0n) === 1n)))) {
    return null;
  } else {
    const blen = acr_tls__u24BeAt(ch, 1n);
    if ((al_wrap((4n + blen)) > clen)) {
      return null;
    } else {
      const b = al_sub(ch, 4n, al_wrap((4n + blen)));
      const bn = al_len(b);
      if ((bn < 38n)) {
        return null;
      } else {
        const sidLen = al_at(b, 34n);
        const off = al_wrap((35n + sidLen));
        if ((al_wrap((off + 2n)) > bn)) {
          return null;
        } else {
          const csLen = acr_tls__u16BeAt(b, off);
          const off_2 = al_wrap((al_wrap((off + 2n)) + csLen));
          if ((al_wrap((off_2 + 1n)) > bn)) {
            return null;
          } else {
            const cmLen = al_at(b, off_2);
            const off_3 = al_wrap((al_wrap((off_2 + 1n)) + cmLen));
            if ((al_wrap((off_3 + 2n)) > bn)) {
              return null;
            } else {
              const extLen = acr_tls__u16BeAt(b, off_3);
              const estart = al_wrap((off_3 + 2n));
              const eend = al_wrap((estart + extLen));
              if ((eend > bn)) {
                return null;
              } else {
                const __nl = ((__nl, i) => {
                  if ((i >= eend)) {
                    return null;
                  } else if ((al_wrap((i + 4n)) > eend)) {
                    return null;
                  } else {
                    const etype = acr_tls__u16BeAt(b, i);
                    const elen = acr_tls__u16BeAt(b, al_wrap((i + 2n)));
                    const eoff = al_wrap((i + 4n));
                    if ((al_wrap((eoff + elen)) > eend)) {
                      return null;
                    } else if ((etype === 51n)) {
                      const si = al_wrap((eoff + 2n));
                      const __nl_2 = ((__nl_2, j) => {
                        if ((j >= al_wrap((eoff + elen)))) {
                          return null;
                        } else if ((al_wrap((j + 4n)) > eend)) {
                          return null;
                        } else {
                          const grp = acr_tls__u16BeAt(b, j);
                          const klen = acr_tls__u16BeAt(b, al_wrap((j + 2n)));
                          if ((al_wrap((al_wrap((j + 4n)) + klen)) > eend)) {
                            return null;
                          } else if ((grp === 29n)) {
                            return al_sub(b, al_wrap((j + 4n)), al_wrap((al_wrap((j + 4n)) + klen)));
                          } else {
                            return __nl_2(__nl_2, al_wrap((al_wrap((j + 4n)) + klen)));
                          }
                        }
                      });
                      return __nl_2(__nl_2, si);
                    } else {
                      return __nl(__nl, al_wrap((eoff + elen)));
                    }
                  }
                });
                return __nl(__nl, estart);
              }
            }
          }
        }
      }
    }
  }
}

/** Extract session ID from ClientHello (bounds-checked). */
// local
/** @param {string} ch */
function acr_tls__tlsParseChSessionId(ch) {
  if ((al_len(ch) < 39n)) {
    return "";
  } else {
    const b = al_sub(ch, 4n, al_len(ch));
    const sidLen = al_at(b, 34n);
    if (((sidLen === 0n) || (al_wrap((35n + sidLen)) > al_len(b)))) {
      return "";
    } else {
      return al_sub(b, 35n, al_wrap((35n + sidLen)));
    }
  }
}

/** Build EncryptedExtensions (empty). */
// local
function acr_tls__tlsBuildEe() {
  const body = acr_tls__bytesU16Be(0n);
  return (bytesByte(8n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** Build Certificate message. */
// local
/** @param {string} certDer */
function acr_tls__tlsBuildCert(certDer) {
  const entry = (acr_tls__bytesU24Be(al_len(certDer)) + certDer + acr_tls__bytesU16Be(0n));
  const clist = (bytesByte(0n) + acr_tls__bytesU24Be(al_len(entry)) + entry);
  return (bytesByte(11n) + acr_tls__bytesU24Be(al_len(clist)) + clist);
}

/** Build CertificateVerify message. */
// local
/** @param {string} seed @param {string} th */
function acr_tls__tlsBuildCv(seed, th) {
  const ctx = (acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, acc) => {
      if ((i >= 64n)) {
        return reverse(acc);
      } else {
        return __nl(__nl, al_wrap((i + 1n)), cons(32n, acc));
      }
    });
    return __nl(__nl, 0n, null);
  })()) + "TLS 1.3, server CertificateVerify" + bytesByte(0n) + th);
  const sig = acr_tls__ed25519Sign(seed, ctx);
  const body = (bytesByte(8n) + bytesByte(7n) + acr_tls__bytesU16Be(al_len(sig)) + sig);
  return (bytesByte(15n) + acr_tls__bytesU24Be(al_len(body)) + body);
}

/** Build Finished message. */
// local
/** @param {string} baseKey @param {string} th */
function acr_tls__tlsBuildFinished(baseKey, th) {
  const verify = acr_tls__tls13FinishedVerify(baseKey, th);
  return (bytesByte(20n) + acr_tls__bytesU24Be(al_len(verify)) + verify);
}

/** Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin). */
// local
/** @param {string} host @param {bigint} port @param {string} pinPub @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__tlsConnectImpl(host, port, pinPub, timeoutMs) {
  const fd = acrTcpConnect(host, port, timeoutMs);
  if ((fd === null)) {
    return null;
  } else {
    const priv = acr_tls__randomBytes(32n);
    const pub = acr_tls__x25519Base(priv);
    const cr = acr_tls__randomBytes(32n);
    const ch = acr_tls__tlsBuildClientHello(cr, pub);
    const wr = acr_tls__tlsWriteRecord(fd, 22n, ch);
    const rec = acr_tls__tlsReadRecord(fd, timeoutMs);
    if ((rec === null)) {
      const _ = acrTcpClose(fd);
      return null;
    } else {
      const sh = tail(rec);
      const spub = acr_tls__tlsParseServerHello(sh);
      if (((spub === null) || (!(al_len(spub) === 32n)))) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const shared = acr_tls__x25519Scalarmult(priv, spub);
        if (al_truthy(acr_tls__bytesCtEq(shared, acr_tls__zeroBytes(32n)))) {
          const _ = acrTcpClose(fd);
          return null;
        } else {
          const hh = sha256((ch + sh));
          const hk = acr_tls__tls13DeriveHsSecrets(shared, hh);
          return acr_tls__tlsClientProcessHs(fd, hk, ch, sh, pinPub, timeoutMs);
        }
      }
    }
  }
}

/**
 * Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
 * Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
 */
/** @param {string} host @param {bigint} port @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrTlsConnectPinned(host, port, expectedPub, timeoutMs) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__tlsConnectImpl(host, port, expectedPub, timeoutMs);
  }
}

/**
 * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
 * Use acr-tls-connect-pinned when authenticating a specific server identity.
 */
/** @param {string} host @param {bigint} port @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrTlsConnect(host, port, timeoutMs) {
  return acr_tls__tlsConnectImpl(host, port, "", timeoutMs);
}

/** Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end */
function acr_tls__derReadTlv(buf, off, end) {
  if ((al_wrap((off + 2n)) > end)) {
    return null;
  } else {
    const tag = al_at(buf, off);
    const l0 = al_at(buf, al_wrap((off + 1n)));
    if ((l0 < 128n)) {
      const vstart = al_wrap((off + 2n));
      const vend = al_wrap((al_wrap((off + 2n)) + l0));
      if ((vend > end)) {
        return null;
      } else {
        return [tag, vstart, vend, vend];
      }
    } else if ((l0 === 129n)) {
      if ((al_wrap((off + 3n)) > end)) {
        return null;
      } else {
        const vlen = al_at(buf, al_wrap((off + 2n)));
        const vstart = al_wrap((off + 3n));
        const vend = al_wrap((vstart + vlen));
        if ((vend > end)) {
          return null;
        } else {
          return [tag, vstart, vend, vend];
        }
      }
    } else if ((l0 === 130n)) {
      if ((al_wrap((off + 4n)) > end)) {
        return null;
      } else {
        const vlen = (al_wrap((al_at(buf, al_wrap((off + 2n))) << 8n)) | al_at(buf, al_wrap((off + 3n))));
        const vstart = al_wrap((off + 4n));
        const vend = al_wrap((vstart + vlen));
        if ((vend > end)) {
          return null;
        } else {
          return [tag, vstart, vend, vend];
        }
      }
    } else {
      return null;
    }
  }
}

/** Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER. */
// local
/** @param {string} buf @param {bigint} off @param {bigint} end @param {bigint} n @returns {bigint} */
function acr_tls__derSkipN(buf, off, end, n) {
  if ((n <= 0n)) {
    return off;
  } else {
    const tlv = acr_tls__derReadTlv(buf, off, end);
    if ((tlv === null)) {
      return -1n;
    } else {
      return acr_tls__derSkipN(buf, nth(3n, tlv), end, al_wrap((n - 1n)));
    }
  }
}

/** Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo. */
// local
/** @param {string} certDer */
function acr_tls__tlsExtractCertEd25519Pub(certDer) {
  const n = al_len(certDer);
  const cTlv = acr_tls__derReadTlv(certDer, 0n, n);
  if (((cTlv === null) || (!(nth(0n, cTlv) === 48n)))) {
    return null;
  } else {
    const tbs = acr_tls__derReadTlv(certDer, nth(1n, cTlv), nth(2n, cTlv));
    if (((tbs === null) || (!(nth(0n, tbs) === 48n)))) {
      return null;
    } else {
      const tstart = nth(1n, tbs);
      const tend = nth(2n, tbs);
      const first = acr_tls__derReadTlv(certDer, tstart, tend);
      if ((first === null)) {
        return null;
      } else {
        const afterVer = ((nth(0n, first) === 160n) ? nth(3n, first) : tstart);
        const spkiOff = acr_tls__derSkipN(certDer, afterVer, tend, 5n);
        if ((spkiOff < 0n)) {
          return null;
        } else {
          const spki = acr_tls__derReadTlv(certDer, spkiOff, tend);
          if (((spki === null) || (!(nth(0n, spki) === 48n)))) {
            return null;
          } else {
            const alg = acr_tls__derReadTlv(certDer, nth(1n, spki), nth(2n, spki));
            const bs = ((alg === null) ? null : acr_tls__derReadTlv(certDer, nth(3n, alg), nth(2n, spki)));
            if (((alg === null) || (!(nth(0n, alg) === 48n)) || (bs === null) || (!(nth(0n, bs) === 3n)))) {
              return null;
            } else {
              const oidTlv = acr_tls__derReadTlv(certDer, nth(1n, alg), nth(2n, alg));
              const bsStart = nth(1n, bs);
              const bsEnd = nth(2n, bs);
              if (((oidTlv === null) ||
                (!(nth(0n, oidTlv) === 6n)) ||
                (!(al_equal(al_sub(certDer, nth(1n, oidTlv), nth(2n, oidTlv)), bytesConcat([bytesByte(43n), bytesByte(101n), bytesByte(112n)])))) ||
                (!(al_wrap((bsEnd - bsStart)) === 33n)) ||
                (!(al_at(certDer, bsStart) === 0n)))) {
                return null;
              } else {
                return al_sub(certDer, al_wrap((bsStart + 1n)), bsEnd);
              }
            }
          }
        }
      }
    }
  }
}

/** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
/** @param {string} certDer */
function acr_tls__acrTlsCertPubkey(certDer) {
  return acr_tls__tlsExtractCertEd25519Pub(certDer);
}

/** Extract leaf certificate DER bytes from a TLS Certificate handshake message. */
// local
/** @param {string} msg */
function acr_tls__tlsExtractLeafCert(msg) {
  const n = al_len(msg);
  if ((n < 11n)) {
    return null;
  } else {
    const certLen = acr_tls__u24BeAt(msg, 8n);
    if ((al_wrap((11n + certLen)) > n)) {
      return null;
    } else {
      return al_sub(msg, 11n, al_wrap((11n + certLen)));
    }
  }
}

/** Build CertificateVerify context bytes for signature verification. */
// local
/** @param {string} thHash */
function acr_tls__tlsCvContext(thHash) {
  return (acr_tls__bytesFromList((() => {
    const __nl = ((__nl, i, acc) => {
      if ((i >= 64n)) {
        return reverse(acc);
      } else {
        return __nl(__nl, al_wrap((i + 1n)), cons(32n, acc));
      }
    });
    return __nl(__nl, 0n, null);
  })()) + "TLS 1.3, server CertificateVerify" + bytesByte(0n) + thHash);
}

/** Parse and verify CertificateVerify message; returns t if valid, nil otherwise. */
// local
/** @param {string} msg @param {string} certPub @param {string} transcript */
function acr_tls__tlsVerifyCv(msg, certPub, transcript) {
  if ((al_len(msg) < 8n)) {
    return null;
  } else {
    const schemeHi = al_at(msg, 4n);
    const schemeLo = al_at(msg, 5n);
    const sigLen = acr_tls__u16BeAt(msg, 6n);
    if (((!(schemeHi === 8n)) || (!(schemeLo === 7n)))) {
      return null;
    } else if ((!(sigLen === 64n))) {
      return null;
    } else if ((al_len(msg) < al_wrap((8n + sigLen)))) {
      return null;
    } else {
      const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
      const ctx = acr_tls__tlsCvContext(sha256(transcript));
      return acr_tls__ed25519Verify(certPub, ctx, sig);
    }
  }
}

/**
 * Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
 * Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
 */
// local
/** @param {string} buf @param {bigint} off @param {string} tr @param {string} sHs @param {string} pinPub @param {boolean} seenCert @param {boolean} seenCv @param {string} certPub */
function acr_tls__tlsClientConsumeHs(buf, off, tr, sHs, pinPub, seenCert, seenCv, certPub) {
  const n = al_len(buf);
  if ((off >= n)) {
    return [sym("more"), tr, "", seenCert, seenCv, certPub];
  } else if ((al_wrap((off + 4n)) > n)) {
    return [sym("more"), tr, al_sub(buf, off, n), seenCert, seenCv, certPub];
  } else {
    const ht = al_at(buf, off);
    const mlen = al_wrap((al_wrap((al_at(buf, al_wrap((off + 1n))) << 16n)) + al_wrap((al_wrap((al_at(buf, al_wrap((off + 2n))) << 8n)) + al_at(buf, al_wrap((off + 3n)))))));
    const end = al_wrap((al_wrap((off + 4n)) + mlen));
    if ((end > n)) {
      return [sym("more"), tr, al_sub(buf, off, n), seenCert, seenCv, certPub];
    } else {
      const msg = al_sub(buf, off, end);
      if ((ht === 11n)) {
        const leaf = acr_tls__tlsExtractLeafCert(msg);
        const pub = ((leaf === null) ? null : acr_tls__tlsExtractCertEd25519Pub(leaf));
        if (((pub === null) || ((al_len(pinPub) > 0n) && (!(al_truthy(acr_tls__bytesCtEq(pub, pinPub))))))) {
          return sym("err");
        } else {
          return acr_tls__tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, true, seenCv, pub);
        }
      } else if ((ht === 15n)) {
        if ((!al_truthy(seenCert))) {
          return sym("err");
        } else if ((!(al_truthy(acr_tls__tlsVerifyCv(msg, certPub, tr))))) {
          return sym("err");
        } else {
          return acr_tls__tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, seenCert, true, certPub);
        }
      } else if ((ht === 20n)) {
        if (((!al_truthy(seenCert)) || (!al_truthy(seenCv)))) {
          return sym("err");
        } else {
          const expected = acr_tls__tls13FinishedVerify(sHs, sha256(tr));
          const got = al_sub(msg, 4n, al_len(msg));
          if (al_truthy(acr_tls__bytesCtEq(got, expected))) {
            return [sym("done"), (tr + msg)];
          } else {
            return sym("err");
          }
        }
      } else {
        return acr_tls__tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, seenCert, seenCv, certPub);
      }
    }
  }
}

/** Tail-recursive client handshake record reader with server authentication state. */
// local
/** @param {bigint} fd @param {ReadonlyMap<unknown, unknown>} hk @param {string} sk @param {string} siv @param {string} sHs @param {string} pinPub @param {bigint} seq @param {string} tr @param {string} hsBuf @param {bigint} timeoutMs @param {boolean} seenCert @param {boolean} seenCv @param {string} certPub @caps !io */
function acr_tls__tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, seq, tr, hsBuf, timeoutMs, seenCert, seenCv, certPub) {
  const rec = acr_tls__tlsReadRecord(fd, timeoutMs);
  if ((rec === null)) {
    const _ = acrTcpClose(fd);
    return null;
  } else {
    const ct = head(rec);
    const body = tail(rec);
    if ((ct === 20n)) {
      return acr_tls__tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, seq, tr, hsBuf, timeoutMs, seenCert, seenCv, certPub);
    } else if ((ct === 23n)) {
      const dec = acr_tls__tlsDecryptRecord(body, sk, siv, seq);
      if ((dec === null)) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const ict = head(dec);
        const ibody = tail(dec);
        if ((!(ict === 22n))) {
          return acr_tls__tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, al_wrap((seq + 1n)), tr, hsBuf, timeoutMs, seenCert, seenCv, certPub);
        } else {
          const combined = (hsBuf + ibody);
          const st = acr_tls__tlsClientConsumeHs(combined, 0n, tr, sHs, pinPub, seenCert, seenCv, certPub);
          if (al_eq(st, sym("err"))) {
            const _ = acrTcpClose(fd);
            return null;
          } else if (al_eq(head(st), sym("done"))) {
            return acr_tls__tlsClientSendFinished(fd, hk, nth(1n, st), timeoutMs);
          } else {
            return acr_tls__tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, al_wrap((seq + 1n)), nth(1n, st), nth(2n, st), timeoutMs, nth(3n, st), nth(4n, st), nth(5n, st));
          }
        }
      }
    } else {
      const _ = acrTcpClose(fd);
      return null;
    }
  }
}

/** Process server handshake (EncryptedExtensions, Certificate, CertVerify, Finished). */
// local
/** @param {bigint} fd @param {ReadonlyMap<unknown, unknown>} hk @param {string} ch @param {string} sh @param {string} pinPub @param {bigint} timeoutMs @caps !io */
function acr_tls__tlsClientProcessHs(fd, hk, ch, sh, pinPub, timeoutMs) {
  const sk = hk.get(sym("s-key"));
  const siv = hk.get(sym("s-iv"));
  const sHs = hk.get(sym("s-hs"));
  return acr_tls__tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, 0n, (ch + sh), "", timeoutMs, null, null, "");
}

/** Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished). */
// local
/** @param {bigint} fd @param {ReadonlyMap<unknown, unknown>} hk @param {string} transcript @param {bigint} timeoutMs @caps !io */
function acr_tls__tlsClientSendFinished(fd, hk, transcript, timeoutMs) {
  const cHs = hk.get(sym("c-hs"));
  const cKey = hk.get(sym("c-key"));
  const cIv = hk.get(sym("c-iv"));
  const hsSecret = hk.get(sym("hs-secret"));
  const wr1 = acr_tls__tlsWriteRecord(fd, 20n, bytesByte(1n));
  const fh = sha256(transcript);
  const cFin = acr_tls__tlsBuildFinished(cHs, fh);
  const wr2 = acr_tls__tlsWriteEnc(fd, cKey, cIv, 0n, 22n, cFin);
  const ak = acr_tls__tls13DeriveAppSecrets(hsSecret, fh);
  return new Map([
    [sym("fd"), fd],
    [sym("c-key"), ak.get(sym("c-key"))],
    [sym("c-iv"), ak.get(sym("c-iv"))],
    [sym("s-key"), ak.get(sym("s-key"))],
    [sym("s-iv"), ak.get(sym("s-iv"))],
    [sym("c-seq"), 0n],
    [sym("s-seq"), 0n],
    [sym("role"), sym("client")]
  ]);
}

/** Accept TLS 1.3 connection as server. Returns conn map or nil. */
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrTlsAccept(lfd, certDer, privSeed, timeoutMs) {
  const fd = acrTcpAccept(lfd, timeoutMs);
  if ((fd === null)) {
    return null;
  } else {
    return acr_tls__tlsServerHs(fd, certDer, privSeed, timeoutMs);
  }
}

/** Perform server-side TLS 1.3 handshake on accepted fd. */
// local
/** @param {bigint} fd @param {string} certDer @param {string} privSeed @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__tlsServerHs(fd, certDer, privSeed, timeoutMs) {
  const rec = acr_tls__tlsReadRecord(fd, timeoutMs);
  if ((rec === null)) {
    const _ = acrTcpClose(fd);
    return null;
  } else {
    const ch = tail(rec);
    const cpub = acr_tls__tlsParseClientHello(ch);
    if (((cpub === null) || (!(al_len(cpub) === 32n)))) {
      const _ = acrTcpClose(fd);
      return null;
    } else {
      const sid = acr_tls__tlsParseChSessionId(ch);
      const priv = acr_tls__randomBytes(32n);
      const pub = acr_tls__x25519Base(priv);
      const sr = acr_tls__randomBytes(32n);
      const sh = acr_tls__tlsBuildServerHello(sr, pub, sid);
      const wr1 = acr_tls__tlsWriteRecord(fd, 22n, sh);
      const wr2 = acr_tls__tlsWriteRecord(fd, 20n, bytesByte(1n));
      const shared = acr_tls__x25519Scalarmult(priv, cpub);
      if (al_truthy(acr_tls__bytesCtEq(shared, acr_tls__zeroBytes(32n)))) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const hh = sha256((ch + sh));
        const hk = acr_tls__tls13DeriveHsSecrets(shared, hh);
        const sk = hk.get(sym("s-key"));
        const siv = hk.get(sym("s-iv"));
        const sHs = hk.get(sym("s-hs"));
        const cHs = hk.get(sym("c-hs"));
        const ck = hk.get(sym("c-key"));
        const civ = hk.get(sym("c-iv"));
        const hsSecret = hk.get(sym("hs-secret"));
        const tr = (ch + sh);
        const ee = acr_tls__tlsBuildEe();
        const wr3 = acr_tls__tlsWriteEnc(fd, sk, siv, 0n, 22n, ee);
        const tr_2 = (tr + ee);
        const certMsg = acr_tls__tlsBuildCert(certDer);
        const wr4 = acr_tls__tlsWriteEnc(fd, sk, siv, 1n, 22n, certMsg);
        const tr_3 = (tr_2 + certMsg);
        const cv = acr_tls__tlsBuildCv(privSeed, sha256(tr_3));
        const wr5 = acr_tls__tlsWriteEnc(fd, sk, siv, 2n, 22n, cv);
        const tr_4 = (tr_3 + cv);
        const fh = sha256(tr_4);
        const sFin = acr_tls__tlsBuildFinished(sHs, fh);
        const wr6 = acr_tls__tlsWriteEnc(fd, sk, siv, 3n, 22n, sFin);
        const tr_5 = (tr_4 + sFin);
        return acr_tls__tlsServerReadFin(fd, ck, civ, cHs, hsSecret, tr_5, timeoutMs);
      }
    }
  }
}

/** Tail-recursive helper reading client Finished record. */
// local
/** @param {bigint} fd @param {string} ck @param {string} civ @param {string} cHs @param {string} hsSecret @param {string} tr @param {bigint} timeoutMs @param {bigint} seq @caps !io */
function acr_tls__tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, seq) {
  const rec = acr_tls__tlsReadRecord(fd, timeoutMs);
  if ((rec === null)) {
    const _ = acrTcpClose(fd);
    return null;
  } else {
    const ct = head(rec);
    const body = tail(rec);
    if ((ct === 20n)) {
      return acr_tls__tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, seq);
    } else if ((ct === 23n)) {
      const dec = acr_tls__tlsDecryptRecord(body, ck, civ, seq);
      if ((dec === null)) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const ict = head(dec);
        const ibody = tail(dec);
        if (((ict === 22n) && (al_at(ibody, 0n) === 20n))) {
          const fh = sha256(tr);
          const expected = acr_tls__tls13FinishedVerify(cHs, fh);
          const got = al_sub(ibody, 4n, al_len(ibody));
          if (al_truthy(acr_tls__bytesCtEq(got, expected))) {
            const ak = acr_tls__tls13DeriveAppSecrets(hsSecret, fh);
            return new Map([
              [sym("fd"), fd],
              [sym("c-key"), ak.get(sym("c-key"))],
              [sym("c-iv"), ak.get(sym("c-iv"))],
              [sym("s-key"), ak.get(sym("s-key"))],
              [sym("s-iv"), ak.get(sym("s-iv"))],
              [sym("c-seq"), 0n],
              [sym("s-seq"), 0n],
              [sym("role"), sym("server")]
            ]);
          } else {
            const _ = acrTcpClose(fd);
            return null;
          }
        } else {
          return acr_tls__tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, al_wrap((seq + 1n)));
        }
      }
    } else {
      const _ = acrTcpClose(fd);
      return null;
    }
  }
}

/** Read client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished). */
// local
/** @param {bigint} fd @param {string} ck @param {string} civ @param {string} cHs @param {string} hsSecret @param {string} tr @param {bigint} timeoutMs @caps !io */
function acr_tls__tlsServerReadFin(fd, ck, civ, cHs, hsSecret, tr, timeoutMs) {
  return acr_tls__tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, 0n);
}

/** Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse). */
// local
/** @param {bigint} fd @param {string} role @param {string} key @param {string} iv @param {string} data @param {bigint} off @param {bigint} s @param {ReadonlyMap<unknown, unknown>} conn @caps !io */
function acr_tls__tlsWriteLoop(fd, role, key, iv, data, off, s, conn) {
  if ((off >= al_len(data))) {
    if (al_eq(role, sym("client"))) {
      return mapPut(conn, sym("c-seq"), s);
    } else {
      return mapPut(conn, sym("s-seq"), s);
    }
  } else if ((s >= 1125899906842624n)) {
    acrTcpClose(fd);
    return null;
  } else {
    const rem = al_wrap((al_len(data) - off));
    const chunkLen = ((rem > 16384n) ? 16384n : rem);
    const chunk = al_sub(data, off, al_wrap((off + chunkLen)));
    const wr = acr_tls__tlsWriteEnc(fd, key, iv, s, 23n, chunk);
    if ((wr === null)) {
      acrTcpClose(fd);
      return null;
    } else {
      return acr_tls__tlsWriteLoop(fd, role, key, iv, data, al_wrap((off + chunkLen)), al_wrap((s + 1n)), conn);
    }
  }
}

/** Write application data over TLS. */
/** @param {ReadonlyMap<unknown, unknown>} conn @param {string} data @caps !io */
function acr_tls__acrTlsWrite(conn, data) {
  const role = conn.get(sym("role"));
  const key = (al_eq(role, sym("client")) ? conn.get(sym("c-key")) : conn.get(sym("s-key")));
  const iv = (al_eq(role, sym("client")) ? conn.get(sym("c-iv")) : conn.get(sym("s-iv")));
  const seq = (al_eq(role, sym("client")) ? conn.get(sym("c-seq")) : conn.get(sym("s-seq")));
  const fd = conn.get(sym("fd"));
  return acr_tls__tlsWriteLoop(fd, role, key, iv, data, 0n, seq, conn);
}

/** Tail-recursive TLS application record reader. */
// local
/** @param {bigint} fd @param {string} role @param {string} key @param {string} iv @param {ReadonlyMap<unknown, unknown>} conn @param {bigint} timeoutMs @param {bigint} s @caps !io */
function acr_tls__tlsReadLoop(fd, role, key, iv, conn, timeoutMs, s) {
  const rec = acr_tls__tlsReadRecord(fd, timeoutMs);
  if ((rec === null)) {
    return null;
  } else {
    const ct = head(rec);
    const body = tail(rec);
    if ((ct === 20n)) {
      return acr_tls__tlsReadLoop(fd, role, key, iv, conn, timeoutMs, s);
    } else if ((ct === 23n)) {
      const dec = acr_tls__tlsDecryptRecord(body, key, iv, s);
      if ((dec === null)) {
        return null;
      } else {
        const ict = head(dec);
        const ibody = tail(dec);
        if ((ict === 23n)) {
          const c = (
            al_eq(role, sym("client"))
              ? mapPut(conn, sym("s-seq"), al_wrap((s + 1n)))
              : mapPut(conn, sym("c-seq"), al_wrap((s + 1n)))
          );
          return cons(c, ibody);
        } else if ((ict === 22n)) {
          return acr_tls__tlsReadLoop(fd, role, key, iv, conn, timeoutMs, al_wrap((s + 1n)));
        } else if ((ict === 21n)) {
          if (((al_len(ibody) >= 2n) && (al_at(ibody, 1n) === 0n))) {
            const c = (
              al_eq(role, sym("client"))
                ? mapPut(conn, sym("s-seq"), al_wrap((s + 1n)))
                : mapPut(conn, sym("c-seq"), al_wrap((s + 1n)))
            );
            return cons(c, sym("eof"));
          } else {
            return null;
          }
        } else {
          return acr_tls__tlsReadLoop(fd, role, key, iv, conn, timeoutMs, al_wrap((s + 1n)));
        }
      }
    } else {
      return null;
    }
  }
}

/**
 * Read application data from TLS. Returns (cons updated-conn str), (cons updated-conn 'eof) on
 * authenticated close_notify, or nil on transport/timeout/AEAD error.
 */
/** @param {ReadonlyMap<unknown, unknown>} conn @param {bigint} timeoutMs @caps !io */
function acr_tls__acrTlsRead(conn, timeoutMs) {
  const role = conn.get(sym("role"));
  const key = (al_eq(role, sym("client")) ? conn.get(sym("s-key")) : conn.get(sym("c-key")));
  const iv = (al_eq(role, sym("client")) ? conn.get(sym("s-iv")) : conn.get(sym("c-iv")));
  const seq = (al_eq(role, sym("client")) ? conn.get(sym("s-seq")) : conn.get(sym("c-seq")));
  const fd = conn.get(sym("fd"));
  return acr_tls__tlsReadLoop(fd, role, key, iv, conn, timeoutMs, seq);
}

/** Close TLS connection with close_notify. */
/** @param {ReadonlyMap<unknown, unknown>} conn @caps !io */
function acr_tls__acrTlsClose(conn) {
  const fd = conn.get(sym("fd"));
  const role = conn.get(sym("role"));
  const key = (al_eq(role, sym("client")) ? conn.get(sym("c-key")) : conn.get(sym("s-key")));
  const iv = (al_eq(role, sym("client")) ? conn.get(sym("c-iv")) : conn.get(sym("s-iv")));
  const seq = (al_eq(role, sym("client")) ? conn.get(sym("c-seq")) : conn.get(sym("s-seq")));
  acr_tls__tlsWriteEnc(fd, key, iv, seq, 21n, (bytesByte(1n) + bytesByte(0n)));
  return acrTcpClose(fd);
}

/** Tail-recursive HTTPS accept loop. */
// local
/** @param {bigint} lfd @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) */
function acr_tls__acrHttpsAcceptLoop(lfd, certDer, privSeed, handler) {
  const fd = acrTcpAccept(lfd, 60000n);
  if ((!(fd === null))) {
    spawn(
      (() => {
        return acr_tls__acrHttpsHandleConn(fd, certDer, privSeed, handler);
      }),
      null
    );
    return acr_tls__acrHttpsAcceptLoop(lfd, certDer, privSeed, handler);
  } else {
    return null;
  }
}

/** Start HTTPS server. Returns handle map. */
/** @param {bigint} port @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) */
function acr_tls__acrHttpsStart(port, handler, certDer, privSeed) {
  const lr = acrTcpListen(port);
  const lfd = head(lr);
  const actualPort = tail(lr);
  const parent = self();
  const srvPid = spawn(
    (() => {
      send(parent, [sym("ready"), actualPort]);
      return acr_tls__acrHttpsAcceptLoop(lfd, certDer, privSeed, handler);
    }),
    null
  );
  const __xar_msg = recvTimeout(5000n); // recv-match
  if (__xar_msg === null) {
    throw new Error("acr-https-start timeout");
  } else {
    const __xar_m = __xar_msg[1];
    if ((isPair(__xar_m) && (head(__xar_m) === sym("ready")) && (isPair(tail(__xar_m)) && true && (tail(tail(__xar_m)) === null)))) {
      const p = head(tail(__xar_m));
      return new Map([[sym("lfd"), lfd], [sym("port"), p], [sym("pid"), srvPid]]);
    }
    return null;
  }
}

/** Get HTTPS server port. */
/** @param {ReadonlyMap<unknown, unknown>} handle @returns {bigint} */
function acr_tls__acrHttpsPort(handle) {
  return handle.get(sym("port"));
}

/** Stop HTTPS server. */
/** @param {ReadonlyMap<unknown, unknown>} handle @caps (!io !actors) */
function acr_tls__acrHttpsStop(handle) {
  acrTcpClose(handle.get(sym("lfd")));
  return true;
}

/** Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch. */
// local
/** @param {ReadonlyMap<unknown, unknown>} conn @param {bigint} timeoutMs @param {string} acc @param {bigint} maxLen @caps !io */
function acr_tls__acrHttpsReadReqLoop(conn, timeoutMs, acc, maxLen) {
  if ((al_len(acc) >= maxLen)) {
    return null;
  } else {
    const bs = acr_tls__findHttpBodyStart(acc, 0n);
    if ((bs >= 0n)) {
      const cl = acr_tls__parseHttpContentLength(acc, 0n, bs, -2n);
      if ((cl === -1n)) {
        return null;
      } else if ((cl === -2n)) {
        return cons(conn, acc);
      } else if ((al_wrap((al_len(acc) - bs)) >= cl)) {
        return cons(conn, al_sub(acc, 0n, al_wrap((bs + cl))));
      } else {
        const rd = acr_tls__acrTlsRead(conn, timeoutMs);
        if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
          return null;
        } else {
          return acr_tls__acrHttpsReadReqLoop(head(rd), timeoutMs, (acc + tail(rd)), maxLen);
        }
      }
    } else {
      const rd = acr_tls__acrTlsRead(conn, timeoutMs);
      if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
        return null;
      } else {
        return acr_tls__acrHttpsReadReqLoop(head(rd), timeoutMs, (acc + tail(rd)), maxLen);
      }
    }
  }
}

/** Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces). */
// local
/** @param {bigint} fd @param {string} certDer @param {string} privSeed @caps (!io !fs-ro !actors !dyn) */
function acr_tls__acrHttpsHandleConn(fd, certDer, privSeed, handler) {
  const conn = acr_tls__tlsServerHs(fd, certDer, privSeed, 10000n);
  if ((conn === null)) {
    return acrTcpClose(fd);
  } else {
    const rd = acr_tls__acrHttpsReadReqLoop(conn, 10000n, "", 4194304n);
    if ((rd === null)) {
      return acrTcpClose(conn.get(sym("fd")));
    } else {
      const conn2 = head(rd);
      const respWire = acr_tls__buildHttpResp(handler(acr_tls__parseHttpReq(tail(rd))));
      const conn3 = acr_tls__acrTlsWrite(conn2, respWire);
      if ((conn3 === null)) {
        return null;
      } else {
        return acr_tls__acrTlsClose(conn3);
      }
    }
  }
}

/** Parse simple HTTP request. */
// local
/** @param {string} data */
function acr_tls__parseHttpReq(data) {
  const nl = (() => {
    const __nl = ((__nl, i) => {
      if ((i >= al_len(data))) {
        return al_len(data);
      } else if (((al_at(data, i) === 13n) &&
        (al_wrap((i + 1n)) < al_len(data)) &&
        (al_at(data, al_wrap((i + 1n))) === 10n))) {
        return i;
      } else {
        return __nl(__nl, al_wrap((i + 1n)));
      }
    });
    return __nl(__nl, 0n);
  })();
  const rl = al_sub(data, 0n, nl);
  const sp1 = (() => {
    const __nl = ((__nl, i) => {
      if ((i >= al_len(rl))) {
        return 0n;
      } else if ((al_at(rl, i) === 32n)) {
        return i;
      } else {
        return __nl(__nl, al_wrap((i + 1n)));
      }
    });
    return __nl(__nl, 0n);
  })();
  const method = al_sub(rl, 0n, sp1);
  const rest = al_sub(rl, al_wrap((sp1 + 1n)), al_len(rl));
  const sp2 = (() => {
    const __nl = ((__nl, i) => {
      if ((i >= al_len(rest))) {
        return al_len(rest);
      } else if ((al_at(rest, i) === 32n)) {
        return i;
      } else {
        return __nl(__nl, al_wrap((i + 1n)));
      }
    });
    return __nl(__nl, 0n);
  })();
  const fpath = al_sub(rest, 0n, sp2);
  const qpos = (() => {
    const __nl = ((__nl, i) => {
      if ((i >= al_len(fpath))) {
        return al_len(fpath);
      } else if ((al_at(fpath, i) === 63n)) {
        return i;
      } else {
        return __nl(__nl, al_wrap((i + 1n)));
      }
    });
    return __nl(__nl, 0n);
  })();
  const path = al_sub(fpath, 0n, qpos);
  const query = ((qpos < al_len(fpath)) ? al_sub(fpath, al_wrap((qpos + 1n)), al_len(fpath)) : "");
  const bstart = (() => {
    const __nl = ((__nl, i) => {
      if ((al_wrap((i + 3n)) >= al_len(data))) {
        return al_len(data);
      } else if (((al_at(data, i) === 13n) &&
        (al_at(data, al_wrap((i + 1n))) === 10n) &&
        (al_at(data, al_wrap((i + 2n))) === 13n) &&
        (al_at(data, al_wrap((i + 3n))) === 10n))) {
        return al_wrap((i + 4n));
      } else {
        return __nl(__nl, al_wrap((i + 1n)));
      }
    });
    return __nl(__nl, 0n);
  })();
  const body = ((bstart < al_len(data)) ? al_sub(data, bstart, al_len(data)) : "");
  return new Map([
    [sym(":method"), method],
    [sym(":path"), path],
    [sym(":query"), query],
    [sym(":body"), body],
    [sym(":headers"), new Map()]
  ]);
}

/** Build simple HTTP response. */
// local
/** @param {ReadonlyMap<unknown, unknown>} resp */
function acr_tls__buildHttpResp(resp) {
  const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
  const body = (resp.has(sym(":body")) ? resp.get(sym(":body")) : "");
  const ct = (resp.has(sym(":content-type")) ? resp.get(sym(":content-type")) : "text/plain");
  return ("HTTP/1.1 " + acr_tls__numberToString(status) + " OK\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls__numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
}

/** Make HTTPS GET request (unpinned). */
/** @param {string} host @param {bigint} port @param {string} path @caps (!io !fs-ro) */
function acr_tls__acrHttpsGet(host, port, path) {
  return acr_tls__acrHttpsRequest(host, port, "GET", path, "", 10000n);
}

/** Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
/** @param {string} host @param {bigint} port @param {string} path @param {string} expectedPub @caps (!io !fs-ro) */
function acr_tls__acrHttpsGetPinned(host, port, path, expectedPub) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000n);
  }
}

/** Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete). */
// local
/** @param {string} resp @param {bigint} i @returns {bigint} */
function acr_tls__findHttpBodyStart(resp, i) {
  if ((al_wrap((i + 3n)) >= al_len(resp))) {
    return -1n;
  } else if (((al_at(resp, i) === 13n) &&
    (al_at(resp, al_wrap((i + 1n))) === 10n) &&
    (al_at(resp, al_wrap((i + 2n))) === 13n) &&
    (al_at(resp, al_wrap((i + 3n))) === 10n))) {
    return al_wrap((i + 4n));
  } else {
    return acr_tls__findHttpBodyStart(resp, al_wrap((i + 1n)));
  }
}

/** Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid. */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {bigint} acc @param {bigint} nd @returns {bigint} */
function acr_tls__parseClDigits(s, i, end, acc, nd) {
  if ((i >= end)) {
    if ((nd > 0n)) {
      return acc;
    } else {
      return -1n;
    }
  } else {
    const c = al_at(s, i);
    if (((nd === 0n) && ((c === 32n) || (c === 9n)))) {
      return acr_tls__parseClDigits(s, al_wrap((i + 1n)), end, acc, 0n);
    } else if (((c >= 48n) && (c <= 57n))) {
      return acr_tls__parseClDigits(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))), al_wrap((nd + 1n)));
    } else if (((c === 13n) || (c === 10n) || (c === 32n) || (c === 9n))) {
      if ((nd > 0n)) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      return -1n;
    }
  }
}

/** Case-insensitive prefix check for "content-length:" at s[i..end). */
// local
/** @param {string} s @param {bigint} i @param {bigint} end @param {string} pat @param {bigint} j @returns {boolean} */
function acr_tls__isClHeaderAt(s, i, end, pat, j) {
  if ((j >= al_len(pat))) {
    return true;
  } else if ((al_wrap((i + j)) >= end)) {
    return null;
  } else {
    const c = al_at(s, al_wrap((i + j)));
    const lc = (((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c);
    if ((lc === al_at(pat, j))) {
      return acr_tls__isClHeaderAt(s, i, end, pat, al_wrap((j + 1n)));
    } else {
      return null;
    }
  }
}

/**
 * Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
 * Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
 */
// local
/** @param {string} hdrs @param {bigint} i @param {bigint} end @param {bigint} found @returns {bigint} */
function acr_tls__parseHttpContentLength(hdrs, i, end, found) {
  if ((i >= end)) {
    return found;
  } else {
    const nl0 = bytesFindByte(hdrs, i, 10n);
    const nextI = (((nl0 < 0n) || (nl0 >= end)) ? end : al_wrap((nl0 + 1n)));
    if (al_truthy(acr_tls__isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0n))) {
      return -1n;
    } else if (al_truthy(acr_tls__isClHeaderAt(hdrs, i, end, "content-length:", 0n))) {
      if ((!(found === -2n))) {
        return -1n;
      } else {
        const v = acr_tls__parseClDigits(hdrs, al_wrap((i + 15n)), end, 0n, 0n);
        if ((v < 0n)) {
          return -1n;
        } else {
          return acr_tls__parseHttpContentLength(hdrs, nextI, end, v);
        }
      }
    } else {
      return acr_tls__parseHttpContentLength(hdrs, nextI, end, found);
    }
  }
}

/** Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads. */
// local
/** @param {ReadonlyMap<unknown, unknown>} conn @param {bigint} timeoutMs @param {string} acc @param {bigint} maxLen @caps !io */
function acr_tls__acrHttpsReadLoop(conn, timeoutMs, acc, maxLen) {
  if ((al_len(acc) >= maxLen)) {
    return null;
  } else {
    const rd = acr_tls__acrTlsRead(conn, timeoutMs);
    if ((rd === null)) {
      return null;
    } else if (al_eq(tail(rd), sym("eof"))) {
      return cons(head(rd), acc);
    } else {
      const conn2 = head(rd);
      const data = tail(rd);
      const acc2 = (acc + data);
      const bs = acr_tls__findHttpBodyStart(acc2, 0n);
      if ((bs >= 0n)) {
        const cl = acr_tls__parseHttpContentLength(acc2, 0n, bs, -2n);
        if ((cl === -1n)) {
          return null;
        } else if (((cl >= 0n) && (al_wrap((al_len(acc2) - bs)) >= cl))) {
          return cons(conn2, acc2);
        } else {
          return acr_tls__acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen);
        }
      } else {
        return acr_tls__acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen);
      }
    }
  }
}

/** Internal HTTPS request implementation with optional Ed25519 pubkey pinning. */
// local
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {string} pinPub @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrHttpsRequestImpl(host, port, method, path, body, pinPub, timeoutMs) {
  const conn = (
    (al_len(pinPub) > 0n)
      ? acr_tls__acrTlsConnectPinned(host, port, pinPub, timeoutMs)
      : acr_tls__acrTlsConnect(host, port, timeoutMs)
  );
  if ((conn === null)) {
    return null;
  } else {
    const req = (method + " " + path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + acr_tls__numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
    const conn2 = acr_tls__acrTlsWrite(conn, req);
    if ((conn2 === null)) {
      return null;
    } else {
      const rdResult = acr_tls__acrHttpsReadLoop(conn2, timeoutMs, "", 4194304n);
      if ((rdResult === null)) {
        const _ = acrTcpClose(conn2.get(sym("fd")));
        return null;
      } else {
        const conn3 = head(rdResult);
        const resp = tail(rdResult);
        acr_tls__acrTlsClose(conn3);
        const bs = acr_tls__findHttpBodyStart(resp, 0n);
        if ((bs < 0n)) {
          return null;
        } else {
          const cl = acr_tls__parseHttpContentLength(resp, 0n, bs, -2n);
          const gotBody = al_sub(resp, bs, al_len(resp));
          if ((cl === -1n)) {
            return null;
          } else if (((cl >= 0n) && (!(al_len(gotBody) === cl)))) {
            return null;
          } else {
            return gotBody;
          }
        }
      }
    }
  }
}

/** Make HTTPS request (unpinned). Returns verified response body or nil. */
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrHttpsRequest(host, port, method, path, body, timeoutMs) {
  return acr_tls__acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs);
}

/** Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
/** @param {string} host @param {bigint} port @param {string} method @param {string} path @param {string} body @param {string} expectedPub @param {bigint} timeoutMs @caps (!io !fs-ro) */
function acr_tls__acrHttpsRequestPinned(host, port, method, path, body, expectedPub, timeoutMs) {
  if ((!(al_len(expectedPub) === 32n))) {
    return null;
  } else {
    return acr_tls__acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs);
  }
}


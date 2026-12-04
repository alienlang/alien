// [Alien pure view (ts) | 150 fns, 0 structs | 34 effectful]
// effects: spawn=2
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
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
function al_int(x: any): any { // int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
  if (typeof x === "bigint") return x;
  if (typeof x === "number") { if (!Number.isFinite(x)) throw new RangeError("int of a non-finite float"); return BigInt(Math.trunc(x)); }
  if (typeof x === "string") { const m = /^[ \t\n\r]*([+-]?[0-9]+)/.exec(x); return m ? BigInt(m[1]) : 0n; }
  throw new TypeError("int: unsupported operand");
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

export namespace acr_tls {
  // export: x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-request, acr-https-request-pinned

  /** Tail-recursive constant-time byte-string comparison helper. */
  // local
  function bytesCtEqLoop(a: string, b: string, i: bigint, n: bigint, diff: bigint): boolean {
    if ((i >= n)) {
      return al_bool((diff === 0n));
    } else {
      return bytesCtEqLoop(a, b, al_wrap((i + 1n)), n, (diff | (al_at(a, i) ^ al_at(b, i))));
    }
  }

  /** Constant-time byte-string equality comparison for MAC/Finished verification. */
  // local
  function bytesCtEq(a: string, b: string): boolean {
    const na = al_len(a);
    const nb = al_len(b);
    if ((!(na === nb))) {
      return null;
    } else {
      return bytesCtEqLoop(a, b, 0n, na, 0n);
    }
  }

  /** Convert integer to decimal string. */
  // local
  function numberToString(n: unknown): unknown {
    return String(n);
  }

  /** Tail-recursive binary exponentiation helper (BigInt-safe). */
  // local
  function exptLoop(b: unknown, e: unknown, acc: unknown): unknown {
    if ((e === 0n)) {
      return acc;
    } else {
      return exptLoop((b * b), al_div(e, 2n), ((al_mod(e, 2n) === 1n) ? (acc * b) : acc));
    }
  }

  /** Compute integer power b^e (BigInt-safe). */
  // local
  function expt(b: unknown, e: unknown): unknown {
    return exptLoop(b, e, 1n);
  }

  /** Tail-recursive helper converting a list of byte ints into single-byte strings. */
  // local
  function bytesFromListLoop(lst: unknown, acc: unknown): unknown {
    if ((lst === null)) {
      return bytesConcat(reverse(acc));
    } else {
      return bytesFromListLoop(tail(lst), cons(bytesByte(head(lst)), acc));
    }
  }

  /** Build a byte string from a list of byte integers. */
  // local
  function bytesFromList(lst: unknown): unknown {
    return bytesFromListLoop(lst, null);
  }

  /** Tail-recursive helper gathering random bytes from kernel CSPRNG. */
  // local
  /** @caps !fs-ro */
  function randomBytesLoop(n: bigint, ctr: bigint, acc: string): unknown {
    if ((al_len(acc) >= n)) {
      return al_sub(acc, 0n, n);
    } else {
      const u = readFile("/proc/sys/kernel/random/uuid");
      const chunk = sha256((u + ":" + String(ctr)));
      return randomBytesLoop(n, al_wrap((ctr + 1n)), (acc + chunk));
    }
  }

  /** Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks. */
  // local
  /** @caps !fs-ro */
  function randomBytes(n: bigint): unknown {
    return randomBytesLoop(n, 0n, "");
  }

  /** XOR two equal-length byte strings. */
  // local
  function bytesXor(a: string, b: string): unknown {
    const n = al_len(a);
    return bytesFromList((() => {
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
  function bytesU16Be(v: bigint): unknown {
    return (bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Encode 24-bit big-endian. */
  // local
  function bytesU24Be(v: bigint): unknown {
    return (bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Encode 64-bit big-endian. */
  // local
  function bytesU64Be(v: bigint): unknown {
    return (bytesByte(((v >> 56n) & 255n)) + bytesByte(((v >> 48n) & 255n)) + bytesByte(((v >> 40n) & 255n)) + bytesByte(((v >> 32n) & 255n)) + bytesByte(((v >> 24n) & 255n)) + bytesByte(((v >> 16n) & 255n)) + bytesByte(((v >> 8n) & 255n)) + bytesByte((v & 255n)));
  }

  /** Read 16-bit big-endian from string. */
  // local
  function u16BeAt(s: string, i: bigint): unknown {
    return (al_wrap((al_at(s, i) << 8n)) | al_at(s, al_wrap((i + 1n))));
  }

  /** Read 24-bit big-endian from string. */
  // local
  function u24BeAt(s: string, i: bigint): unknown {
    return (al_wrap((al_at(s, i) << 16n)) | (al_wrap((al_at(s, al_wrap((i + 1n))) << 8n)) | al_at(s, al_wrap((i + 2n)))));
  }

  /** Encode BigInt as 32-byte little-endian string. */
  // local
  function bigintToBytes32(n: unknown): unknown {
    return bytesFromList((() => {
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
  function bytes32ToBigint(s: string): unknown {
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
  function u32(x: unknown): unknown {
    return (x & 4294967295n);
  }

  /** Wrapping 32-bit add. */
  // local
  function u32Plus(a: unknown, b: unknown): unknown {
    return u32(al_wrap((a + b)));
  }

  /** 32-bit left rotate. */
  // local
  function u32Rotl(v: bigint, n: bigint): unknown {
    return u32((al_wrap((v << (n & 63n))) | ((v & 4294967295n) >> (al_wrap((32n - n)) & 63n))));
  }

  /** Make n zero bytes. */
  // local
  function zeroBytes(n: bigint): unknown {
    return bytesFromList((() => {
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
  function x25519P(): unknown {
    return 57896044618658097711785492504343953926634992332820282019728792003956564819949n;
  }

  /** Montgomery ladder constant a24 = 121665. */
  // local
  function x25519A24(): unknown {
    return 121665n;
  }

  /** Modular add mod p. */
  // local
  function fpAdd(a: unknown, b: unknown): unknown {
    return al_mod((a + b), x25519P());
  }

  /** Modular sub mod p. */
  // local
  function fpSub(a: unknown, b: unknown): unknown {
    return al_mod(((a - b) + x25519P()), x25519P());
  }

  /** Modular mul mod p. */
  // local
  function fpMul(a: unknown, b: unknown): unknown {
    return al_mod((a * b), x25519P());
  }

  /** Modular exponentiation (square-and-multiply). */
  // local
  function fpPow(base: unknown, expVal: unknown): unknown {
    const __nl = ((__nl, b, e, acc) => {
      if ((e === 0n)) {
        return acc;
      } else {
        return __nl(__nl, fpMul(b, b), al_div(e, 2n), ((al_mod(e, 2n) === 1n) ? fpMul(acc, b) : acc));
      }
    });
    return __nl(__nl, al_mod(base, x25519P()), expVal, 1n);
  }

  /** Modular inverse via Fermat (z^(p-2) mod p). */
  // local
  function fpInv(z: unknown): unknown {
    return fpPow(z, (x25519P() - 2n));
  }

  /** Clamp X25519 scalar per RFC 7748. */
  // local
  function x25519ClampScalar(k: string): unknown {
    const b0 = (al_at(k, 0n) & 248n);
    const b31 = ((al_at(k, 31n) & 127n) | 64n);
    const clamped = (bytesByte(b0) + al_sub(k, 1n, 31n) + bytesByte(b31));
    return bytes32ToBigint(clamped);
  }

  /** X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u). */
  export function x25519Scalarmult(k: string, u: string): unknown {
    const scalar = x25519ClampScalar(k);
    const uMasked = (al_sub(u, 0n, 31n) + bytesByte((al_at(u, 31n) & 127n)));
    const uVal = al_mod(bytes32ToBigint(uMasked), x25519P());
    const __nl = ((__nl, i, x2, z2, x3, z3, swap) => {
      if ((i < 0n)) {
        const rx2 = ((swap === 1n) ? x3 : x2);
        const rz2 = ((swap === 1n) ? z3 : z2);
        return bigintToBytes32(fpMul(rx2, fpInv(rz2)));
      } else {
        const bit = al_int(al_mod(al_div(scalar, expt(2n, i)), 2n));
        const s = (swap ^ bit);
        const nx2 = ((s === 1n) ? x3 : x2);
        const nz2 = ((s === 1n) ? z3 : z2);
        const nx3 = ((s === 1n) ? x2 : x3);
        const nz3 = ((s === 1n) ? z2 : z3);
        const a = fpAdd(nx2, nz2);
        const aa = fpMul(a, a);
        const b = fpSub(nx2, nz2);
        const bb = fpMul(b, b);
        const e = fpSub(aa, bb);
        const c = fpAdd(nx3, nz3);
        const d = fpSub(nx3, nz3);
        const da = fpMul(d, a);
        const cb = fpMul(c, b);
        const rx3 = fpMul(fpAdd(da, cb), fpAdd(da, cb));
        const rz3 = fpMul(uVal, fpMul(fpSub(da, cb), fpSub(da, cb)));
        const rx2 = fpMul(aa, bb);
        const rz2 = fpMul(e, fpAdd(aa, fpMul(x25519A24(), e)));
        return __nl(__nl, al_wrap((i - 1n)), rx2, rz2, rx3, rz3, bit);
      }
    });
    return __nl(__nl, 254n, 1n, 0n, uVal, 1n, 0n);
  }

  /** X25519 base-point multiplication (u = 9). */
  export function x25519Base(k: string): unknown {
    const base9 = (bytesByte(9n) + zeroBytes(31n));
    return x25519Scalarmult(k, base9);
  }

  /** ChaCha20 quarter-round on 4 state words. */
  // local
  function qr(a: bigint, b: bigint, c: bigint, d: bigint): unknown {
    const a_2 = u32Plus(a, b);
    const d_2 = u32Rotl((d ^ a_2), 16n);
    const c_2 = u32Plus(c, d_2);
    const b_2 = u32Rotl((b ^ c_2), 12n);
    const a_3 = u32Plus(a_2, b_2);
    const d_3 = u32Rotl((d_2 ^ a_3), 8n);
    const c_3 = u32Plus(c_2, d_3);
    const b_3 = u32Rotl((b_2 ^ c_3), 7n);
    return [a_3, b_3, c_3, d_3];
  }

  /** Initialize ChaCha20 state from key(32), nonce(12), counter. */
  // local
  function chacha20InitState(key: string, counter: bigint, nonce: string): unknown {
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
  function qrState(s: readonly unknown[], a: bigint, b: bigint, c: bigint, d: bigint): unknown {
    const q = qr(al_at(s, a), al_at(s, b), al_at(s, c), al_at(s, d));
    return mapPut(mapPut(mapPut(mapPut(s, a, nth(0n, q)), b, nth(1n, q)), c, nth(2n, q)), d, nth(3n, q));
  }

  /** Apply 20 rounds (10 double-rounds) of ChaCha20. */
  // local
  function chacha20Rounds(st: readonly unknown[]): unknown {
    const __nl = ((__nl, r, s) => {
      if ((r >= 10n)) {
        return s;
      } else {
        const s_2 = qrState(s, 0n, 4n, 8n, 12n);
        const s_3 = qrState(s_2, 1n, 5n, 9n, 13n);
        const s_4 = qrState(s_3, 2n, 6n, 10n, 14n);
        const s_5 = qrState(s_4, 3n, 7n, 11n, 15n);
        const s_6 = qrState(s_5, 0n, 5n, 10n, 15n);
        const s_7 = qrState(s_6, 1n, 6n, 11n, 12n);
        const s_8 = qrState(s_7, 2n, 7n, 8n, 13n);
        const s_9 = qrState(s_8, 3n, 4n, 9n, 14n);
        return __nl(__nl, al_wrap((r + 1n)), s_9);
      }
    });
    return __nl(__nl, 0n, st);
  }

  /** Produce 64-byte ChaCha20 block. */
  export function chacha20Block(key: string, counter: bigint, nonce: string): unknown {
    const init = chacha20InitState(key, counter, nonce);
    const mixed = chacha20Rounds(init);
    return bytesConcat(
      (() => {
        const __nl = ((__nl, i, acc) => {
          if ((i >= 16n)) {
            return reverse(acc);
          } else {
            return __nl(__nl, al_wrap((i + 1n)), cons(bytesU32(u32Plus(al_at(init, i), al_at(mixed, i))), acc));
          }
        });
        return __nl(__nl, 0n, null);
      })()
    );
  }

  /** Encrypt/decrypt with ChaCha20 stream cipher. */
  export function chacha20Encrypt(key: string, counter: bigint, nonce: string, plaintext: string): unknown {
    const n = al_len(plaintext);
    const __nl = ((__nl, i, ctr, acc) => {
      if ((i >= n)) {
        return bytesConcat(reverse(acc));
      } else {
        const block = chacha20Block(key, ctr, nonce);
        const remaining = al_wrap((n - i));
        const chunkLen = ((remaining > 64n) ? 64n : remaining);
        const ptChunk = al_sub(plaintext, i, al_wrap((i + chunkLen)));
        const ksChunk = al_sub(block, 0n, chunkLen);
        const ctChunk = bytesXor(ptChunk, ksChunk);
        return __nl(__nl, al_wrap((i + 64n)), al_wrap((ctr + 1n)), cons(ctChunk, acc));
      }
    });
    return __nl(__nl, 0n, counter, null);
  }

  /** Poly1305 prime p = 2^130 - 5. */
  // local
  function poly1305P(): unknown {
    return 1361129467683753853853498429727072845819n;
  }

  /** Clamp Poly1305 r value per RFC 8439. */
  // local
  function poly1305Clamp(rBytes: string): unknown {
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
    return bytes32ToBigint((clamped + zeroBytes(16n)));
  }

  /** Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes). */
  export function poly1305Mac(key: string, msg: string): unknown {
    const r = poly1305Clamp(al_sub(key, 0n, 16n));
    const s = bytes32ToBigint((al_sub(key, 16n, 32n) + zeroBytes(16n)));
    const n = al_len(msg);
    const __nl = ((__nl, i, acc) => {
      if ((i >= n)) {
        const final = al_mod((acc + s), expt(2n, 128n));
        return al_sub(bigintToBytes32(final), 0n, 16n);
      } else {
        const remaining = al_wrap((n - i));
        const chunkLen = ((remaining > 16n) ? 16n : remaining);
        const chunk = al_sub(msg, i, al_wrap((i + chunkLen)));
        const blockBytes = (chunk + bytesByte(1n));
        const blockVal = bytes32ToBigint((blockBytes + zeroBytes(al_wrap((31n - chunkLen)))));
        const acc_2 = al_mod(((acc + blockVal) * r), poly1305P());
        return __nl(__nl, al_wrap((i + 16n)), acc_2);
      }
    });
    return __nl(__nl, 0n, 0n);
  }

  /** Pad to 16-byte boundary. */
  // local
  function aeadPad16(data: string): unknown {
    const rem = al_mod(al_len(data), 16n);
    if ((rem === 0n)) {
      return "";
    } else {
      return zeroBytes(al_wrap((16n - al_int(rem))));
    }
  }

  /** Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct). */
  // local
  function aeadConstruct(aad: string, ct: string): unknown {
    return (aad + aeadPad16(aad) + ct + aeadPad16(ct) + bytesU64(al_len(aad)) + bytesU64(al_len(ct)));
  }

  /** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag. */
  export function aeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): unknown {
    const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
    const ct = chacha20Encrypt(key, 1n, nonce, plaintext);
    const __th_1 = ct;
    const __th_2 = aeadConstruct(aad, __th_1);
    const __th_3 = poly1305Mac(polyKey, __th_2);
    return (ct + __th_3);
  }

  /** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. */
  export function aeadDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): unknown {
    const total = al_len(ciphertextTag);
    if ((total < 16n)) {
      return null;
    } else {
      const ctLen = al_wrap((total - 16n));
      const ct = al_sub(ciphertextTag, 0n, ctLen);
      const tag = al_sub(ciphertextTag, ctLen, total);
      const polyKey = al_sub((chacha20Block(key, 0n, nonce)), 0n, 32n);
      const macData = aeadConstruct(aad, ct);
      const expected = poly1305Mac(polyKey, macData);
      if (al_truthy(bytesCtEq(tag, expected))) {
        return chacha20Encrypt(key, 1n, nonce, ct);
      } else {
        return null;
      }
    }
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtract(salt: string, ikm: string): unknown {
    return hmacSha256(salt, ikm);
  }

  /** HKDF-Expand(prk, info, length). */
  export function hkdfExpand(prk: string, info: string, length: bigint): unknown {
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
  export function hkdfExpandLabel(secret: string, label: string, context: string, length: bigint): unknown {
    const tlsLabel = ("tls13 " + label);
    const hkdfLabel = (bytesU16Be(length) + bytesByte(al_len(tlsLabel)) + tlsLabel + bytesByte(al_len(context)) + context);
    return hkdfExpand(secret, hkdfLabel, length);
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecret(secret: string, label: string, messages: string): unknown {
    return hkdfExpandLabel(secret, label, sha256(messages), 32n);
  }

  /** 32 zero bytes for HKDF inputs. */
  // local
  function zeroKey(): unknown {
    return zeroBytes(32n);
  }

  /** Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash. */
  // local
  function tls13DeriveHsSecrets(sharedSecret: string, helloHash: string): unknown {
    const earlySecret = hkdfExtract(zeroKey(), zeroKey());
    const derived = deriveSecret(earlySecret, "derived", "");
    const hsSecret = hkdfExtract(derived, sharedSecret);
    const cHs = hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32n);
    const sHs = hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32n);
    const cKey = hkdfExpandLabel(cHs, "key", "", 32n);
    const cIv = hkdfExpandLabel(cHs, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sHs, "key", "", 32n);
    const sIv = hkdfExpandLabel(sHs, "iv", "", 12n);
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
  function tls13DeriveAppSecrets(hsSecret: string, fullHash: string): unknown {
    const derived = deriveSecret(hsSecret, "derived", "");
    const master = hkdfExtract(derived, zeroKey());
    const cAp = hkdfExpandLabel(master, "c ap traffic", fullHash, 32n);
    const sAp = hkdfExpandLabel(master, "s ap traffic", fullHash, 32n);
    const cKey = hkdfExpandLabel(cAp, "key", "", 32n);
    const cIv = hkdfExpandLabel(cAp, "iv", "", 12n);
    const sKey = hkdfExpandLabel(sAp, "key", "", 32n);
    const sIv = hkdfExpandLabel(sAp, "iv", "", 12n);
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
  function tls13FinishedVerify(baseKey: string, th: string): unknown {
    const fk = hkdfExpandLabel(baseKey, "finished", "", 32n);
    return hmacSha256(fk, th);
  }

  /** XOR two BigInts as 64-bit values. */
  // local
  function bigXor64(a: unknown, b: unknown): unknown {
    const a_2 = al_mod(a, expt(2n, 64n));
    const b_2 = al_mod(b, expt(2n, 64n));
    const __nl = ((__nl, i, acc) => {
      if ((i >= 64n)) {
        return acc;
      } else {
        const ba = al_int(al_mod(al_div(a_2, expt(2n, i)), 2n));
        const bb = al_int(al_mod(al_div(b_2, expt(2n, i)), 2n));
        const bx = (ba ^ bb);
        return __nl(__nl, al_wrap((i + 1n)), ((bx === 1n) ? (acc + expt(2n, i)) : acc));
      }
    });
    return __nl(__nl, 0n, 0n);
  }

  /** BigInt right-rotate for 64-bit values. */
  // local
  function bigRotr64(v: unknown, n: unknown): unknown {
    return (al_div(al_mod(v, expt(2n, 64n)), expt(2n, n)) + (al_mod(v, expt(2n, n)) * expt(2n, (64n - n))));
  }

  /** BigInt right-shift for 64-bit values. */
  // local
  function bigShr64(v: unknown, n: unknown): unknown {
    return al_div(al_mod(v, expt(2n, 64n)), expt(2n, n));
  }

  /** BigInt 64-bit mask. */
  // local
  function bigMask64(v: unknown): unknown {
    return al_mod(v, expt(2n, 64n));
  }

  /** XOR three 64-bit BigInts. */
  // local
  function xor364(a: unknown, b: unknown, c: unknown): unknown {
    return bigXor64(bigXor64(a, b), c);
  }

  /** SHA-512 Ch(x,y,z) bitwise. */
  // local
  function sha512Ch(x: unknown, y: unknown, z: unknown): unknown {
    const x_2 = al_mod(x, expt(2n, 64n));
    const y_2 = al_mod(y, expt(2n, 64n));
    const z_2 = al_mod(z, expt(2n, 64n));
    const __nl = ((__nl, i, acc) => {
      if ((i >= 64n)) {
        return acc;
      } else {
        const bx = al_int(al_mod(al_div(x_2, expt(2n, i)), 2n));
        const by = al_int(al_mod(al_div(y_2, expt(2n, i)), 2n));
        const bz = al_int(al_mod(al_div(z_2, expt(2n, i)), 2n));
        const bit = ((bx & by) ^ ((bx ^ 1n) & bz));
        return __nl(__nl, al_wrap((i + 1n)), ((bit === 1n) ? (acc + expt(2n, i)) : acc));
      }
    });
    return __nl(__nl, 0n, 0n);
  }

  /** SHA-512 Maj(x,y,z) bitwise. */
  // local
  function sha512Maj(x: unknown, y: unknown, z: unknown): unknown {
    const x_2 = al_mod(x, expt(2n, 64n));
    const y_2 = al_mod(y, expt(2n, 64n));
    const z_2 = al_mod(z, expt(2n, 64n));
    const __nl = ((__nl, i, acc) => {
      if ((i >= 64n)) {
        return acc;
      } else {
        const bx = al_int(al_mod(al_div(x_2, expt(2n, i)), 2n));
        const by = al_int(al_mod(al_div(y_2, expt(2n, i)), 2n));
        const bz = al_int(al_mod(al_div(z_2, expt(2n, i)), 2n));
        const bit = (((bx & by) ^ (bx & bz)) ^ (by & bz));
        return __nl(__nl, al_wrap((i + 1n)), ((bit === 1n) ? (acc + expt(2n, i)) : acc));
      }
    });
    return __nl(__nl, 0n, 0n);
  }

  /** SHA-512 lowercase sigma0. */
  // local
  function sha512S0(x: unknown): unknown {
    return xor364(bigRotr64(x, 1n), bigRotr64(x, 8n), bigShr64(x, 7n));
  }

  /** SHA-512 lowercase sigma1. */
  // local
  function sha512S1(x: unknown): unknown {
    return xor364(bigRotr64(x, 19n), bigRotr64(x, 61n), bigShr64(x, 6n));
  }

  /** SHA-512 uppercase Sigma0. */
  // local
  function sha512CapS0(x: unknown): unknown {
    return xor364(bigRotr64(x, 28n), bigRotr64(x, 34n), bigRotr64(x, 39n));
  }

  /** SHA-512 uppercase Sigma1. */
  // local
  function sha512CapS1(x: unknown): unknown {
    return xor364(bigRotr64(x, 14n), bigRotr64(x, 18n), bigRotr64(x, 41n));
  }

  /** Read 64-bit big-endian from byte string. */
  // local
  function getU64Be(s: string, i: bigint): unknown {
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
  function putU64Be(v: unknown): unknown {
    return bytesFromList((() => {
      const __nl = ((__nl, i, acc) => {
        if ((i >= 8n)) {
          return acc;
        } else {
          return __nl(__nl, al_wrap((i + 1n)), cons(al_int(al_mod(al_div(v, expt(2n, al_wrap((i * 8n)))), 256n)), acc));
        }
      });
      return __nl(__nl, 0n, null);
    })());
  }

  /** SHA-512 round constants. */
  // local
  function sha512K(): unknown {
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
  function sha512H0(): unknown {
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
  function sha512Pad(msg: string): unknown {
    const ml = al_len(msg);
    const mlBits = (ml * 8n);
    const padded = (msg + bytesByte(128n));
    const pl = al_len(padded);
    const rem = al_mod(pl, 128n);
    const zerosNeeded = ((al_int(rem) > 112n) ? al_wrap((240n - al_int(rem))) : al_wrap((112n - al_int(rem))));
    const padded_2 = (padded + zeroBytes(zerosNeeded));
    const padded_3 = (padded_2 + putU64Be(0n) + putU64Be(mlBits));
    return padded_3;
  }

  /** Process one SHA-512 block (128 bytes). */
  // local
  function sha512Block(blk: string, h: readonly unknown[]): unknown {
    const k = sha512K();
    const w = (() => {
      const __nl = ((__nl, i, wv) => {
        if ((i >= 80n)) {
          return wv;
        } else if ((i < 16n)) {
          return __nl(__nl, al_wrap((i + 1n)), mapPut(wv, i, getU64Be(blk, al_wrap((i * 8n)))));
        } else {
          const w2 = al_at(wv, al_wrap((i - 2n)));
          const w7 = al_at(wv, al_wrap((i - 7n)));
          const w15 = al_at(wv, al_wrap((i - 15n)));
          const w16 = al_at(wv, al_wrap((i - 16n)));
          const val = bigMask64((sha512S1(w2) + (w7 + (sha512S0(w15) + w16))));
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
          bigMask64((al_at(h, 0n) + a)),
          bigMask64((al_at(h, 1n) + b)),
          bigMask64((al_at(h, 2n) + c)),
          bigMask64((al_at(h, 3n) + d)),
          bigMask64((al_at(h, 4n) + e)),
          bigMask64((al_at(h, 5n) + f)),
          bigMask64((al_at(h, 6n) + g)),
          bigMask64((al_at(h, 7n) + hh))
        ];
      } else {
        const t1 = bigMask64((hh + (sha512CapS1(e) + (sha512Ch(e, f, g) + (al_at(k, i) + al_at(w, i))))));
        const t2 = bigMask64((sha512CapS0(a) + sha512Maj(a, b, c)));
        return __nl(__nl, al_wrap((i + 1n)), bigMask64((t1 + t2)), a, b, c, bigMask64((d + t1)), e, f, g);
      }
    });
    return __nl(__nl, 0n, al_at(h, 0n), al_at(h, 1n), al_at(h, 2n), al_at(h, 3n), al_at(h, 4n), al_at(h, 5n), al_at(h, 6n), al_at(h, 7n));
  }

  /** Compute SHA-512 hash (64-byte raw digest). */
  export function sha512(msg: string): unknown {
    const padded = sha512Pad(msg);
    const nblocks = al_div(al_len(padded), 128n);
    const __nl = ((__nl, i, h) => {
      if ((i >= nblocks)) {
        return bytesConcat(
          (() => {
            const __nl_2 = ((__nl_2, j, acc) => {
              if ((j >= 8n)) {
                return reverse(acc);
              } else {
                return __nl_2(__nl_2, al_wrap((j + 1n)), cons(putU64Be(al_at(h, j)), acc));
              }
            });
            return __nl_2(__nl_2, 0n, null);
          })()
        );
      } else {
        return __nl(__nl, al_wrap((i + 1n)), sha512Block(al_sub(padded, al_wrap((i * 128n)), al_wrap((al_wrap((i + 1n)) * 128n))), h));
      }
    });
    return __nl(__nl, 0n, sha512H0());
  }

  /** Ed25519 prime (same as X25519). */
  // local
  function edP(): unknown {
    return x25519P();
  }

  /** Ed25519 curve constant d = -121665 / 121666 mod p. */
  // local
  function edD(): unknown {
    return 37095705934669439343138083508754565189542113879843219016388785533085940283555n;
  }

  /** Ed25519 group order L. */
  // local
  function edL(): unknown {
    return 7237005577332262213973186563042994240857116359379907606001950938285454250989n;
  }

  /** Ed25519 base point y coordinate (4/5 mod p). */
  // local
  function edBy(): unknown {
    return 46316835694926478169428394003475163141307993866256225615783033603165251855960n;
  }

  /** Recover x from y for Ed25519. */
  // local
  function edRecoverX(y: unknown): unknown {
    const y2 = fpMul(y, y);
    const num = fpSub(y2, 1n);
    const den = fpAdd(fpMul(edD(), y2), 1n);
    const x2 = fpMul(num, fpInv(den));
    const x = fpPow(x2, al_div((edP() + 3n), 8n));
    const x_2 = ((!(fpMul(x, x) === x2)) ? fpMul(x, fpPow(2n, al_div((edP() - 1n), 4n))) : x);
    const x_3 = ((al_mod(x_2, 2n) === 1n) ? fpSub(edP(), x_2) : x_2);
    return x_3;
  }

  /** Ed25519 base point x coordinate. */
  // local
  function edBx(): unknown {
    return 15112221349535400772501151409588531511454012693041857206046113283949847762202n;
  }

  /** Ed25519 base point in extended coordinates (x, y, z, t). */
  // local
  function edB(): unknown {
    return [edBx(), edBy(), 1n, fpMul(edBx(), edBy())];
  }

  /** Ed25519 identity point. */
  // local
  function edIdentity(): unknown {
    return [0n, 1n, 1n, 0n];
  }

  /** Ed25519 extended point addition. */
  // local
  function edPointAdd(p1: unknown, p2: unknown): unknown {
    const x1 = nth(0n, p1);
    const y1 = nth(1n, p1);
    const z1 = nth(2n, p1);
    const t1 = nth(3n, p1);
    const x2 = nth(0n, p2);
    const y2 = nth(1n, p2);
    const z2 = nth(2n, p2);
    const t2 = nth(3n, p2);
    const a = fpMul(fpSub(y1, x1), fpSub(y2, x2));
    const b = fpMul(fpAdd(y1, x1), fpAdd(y2, x2));
    const c = fpMul(fpMul(2n, fpMul(edD(), t1)), t2);
    const dd = fpMul(2n, fpMul(z1, z2));
    const e = fpSub(b, a);
    const f = fpSub(dd, c);
    const g = fpAdd(dd, c);
    const hv = fpAdd(b, a);
    const x3 = fpMul(e, f);
    const y3 = fpMul(g, hv);
    const t3 = fpMul(e, hv);
    const z3 = fpMul(f, g);
    return [x3, y3, z3, t3];
  }

  /** Ed25519 scalar multiplication via double-and-add. */
  // local
  function edScalarmult(scalar: unknown, point: unknown): unknown {
    const __nl = ((__nl, i, acc) => {
      if ((i < 0n)) {
        return acc;
      } else {
        const acc2 = edPointAdd(acc, acc);
        const bit = al_int(al_mod(al_div(scalar, expt(2n, i)), 2n));
        const acc2_2 = ((bit === 1n) ? edPointAdd(acc2, point) : acc2);
        return __nl(__nl, al_wrap((i - 1n)), acc2_2);
      }
    });
    return __nl(__nl, 255n, edIdentity());
  }

  /** Encode Ed25519 point to 32 bytes. */
  // local
  function edEncodePoint(pt: unknown): unknown {
    const x = nth(0n, pt);
    const y = nth(1n, pt);
    const z = nth(2n, pt);
    const zi = fpInv(z);
    const xn = fpMul(x, zi);
    const yn = fpMul(y, zi);
    const enc = bigintToBytes32(yn);
    if ((al_mod(xn, 2n) === 1n)) {
      return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | 128n)));
    } else {
      return enc;
    }
  }

  /** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
  // local
  function edDecodePoint(s: string): unknown {
    const y = bytes32ToBigint((al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n))));
    const xSign = (al_at(s, 31n) & 128n);
    if ((y >= edP())) {
      return null;
    } else {
      const y2 = fpMul(y, y);
      const num = fpSub(y2, 1n);
      const den = fpAdd(fpMul(edD(), y2), 1n);
      const x2 = fpMul(num, fpInv(den));
      const x = fpPow(x2, al_div((edP() + 3n), 8n));
      const x_2 = ((!(fpMul(x, x) === x2)) ? fpMul(x, fpPow(2n, al_div((edP() - 1n), 4n))) : x);
      if ((!(fpMul(x_2, x_2) === x2))) {
        return null;
      } else if (((x_2 === 0n) && (!(xSign === 0n)))) {
        return null;
      } else {
        const x_3 = (((al_mod(x_2, 2n) === 0n) && (!(xSign === 0n))) ? fpSub(edP(), x_2) : (((al_mod(x_2, 2n) === 1n) && (xSign === 0n)) ? fpSub(edP(), x_2) : x_2));
        return [x_3, y, 1n, fpMul(x_3, y)];
      }
    }
  }

  /** Expand Ed25519 secret: returns (cons scalar prefix). */
  // local
  function edExpandSecret(seed: string): unknown {
    const h = sha512(seed);
    const aBytes = al_sub(h, 0n, 32n);
    const b0 = (al_at(aBytes, 0n) & 248n);
    const b31 = ((al_at(aBytes, 31n) & 63n) | 64n);
    const a = bytes32ToBigint((bytesByte(b0) + al_sub(aBytes, 1n, 31n) + bytesByte(b31)));
    return cons(a, al_sub(h, 32n, 64n));
  }

  /** Compute Ed25519 public key from seed. */
  // local
  function ed25519Pubkey(seed: string): unknown {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    return edEncodePoint(edScalarmult(a, edB()));
  }

  /** Reduce 64-byte hash mod L. */
  // local
  function edHashToScalar(h: string): unknown {
    const __nl = ((__nl, i, acc) => {
      if ((i < 0n)) {
        return al_mod(acc, edL());
      } else {
        return __nl(__nl, al_wrap((i - 1n)), ((acc * 256n) + al_at(h, i)));
      }
    });
    return __nl(__nl, 63n, 0n);
  }

  /** Sign a message with Ed25519 (returns 64-byte signature). */
  export function ed25519Sign(seed: string, msg: string): unknown {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    const prefix = tail(expanded);
    const pub = edEncodePoint(edScalarmult(a, edB()));
    const rHash = sha512((prefix + msg));
    const rSc = edHashToScalar(rHash);
    const rEnc = edEncodePoint(edScalarmult(rSc, edB()));
    const kHash = sha512((rEnc + pub + msg));
    const k = edHashToScalar(kHash);
    const sv = al_mod((rSc + (k * a)), edL());
    return (rEnc + bigintToBytes32(sv));
  }

  /** Verify Ed25519 signature with strict validation. */
  export function ed25519Verify(pub: string, msg: string, sig: string): unknown {
    if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
      return null;
    } else {
      const rBytes = al_sub(sig, 0n, 32n);
      const sv = bytes32ToBigint(al_sub(sig, 32n, 64n));
      if (((sv < 0n) || (sv >= edL()))) {
        return null;
      } else {
        const rPt = edDecodePoint(rBytes);
        const aPt = edDecodePoint(pub);
        if (((rPt === null) || (aPt === null))) {
          return null;
        } else if (((nth(0n, aPt) === 0n) && (nth(1n, aPt) === 1n))) {
          return null;
        } else {
          const cofactorEnc = edEncodePoint(edScalarmult(8n, aPt));
          if (al_equal(cofactorEnc, edEncodePoint(edIdentity()))) {
            return null;
          } else {
            const kHash = sha512((rBytes + pub + msg));
            const k = edHashToScalar(kHash);
            const sb = edScalarmult(sv, edB());
            const ka = edScalarmult(k, aPt);
            const rka = edPointAdd(rPt, ka);
            const lhs = edEncodePoint(sb);
            const rhs = edEncodePoint(rka);
            return al_equal(lhs, rhs);
          }
        }
      }
    }
  }

  /** DER encode length. */
  // local
  function derLength(n: bigint): unknown {
    if ((n < 128n)) {
      return bytesByte(n);
    } else if ((n < 256n)) {
      return (bytesByte(129n) + bytesByte(n));
    } else {
      return (bytesByte(130n) + bytesU16Be(n));
    }
  }

  /** DER wrap content with tag. */
  // local
  function derWrap(tag: bigint, content: string): unknown {
    return (bytesByte(tag) + derLength(al_len(content)) + content);
  }

  /** DER SEQUENCE. */
  // local
  function derSeq(content: unknown): unknown {
    return derWrap(48n, content);
  }

  /** DER BIT STRING with 0 unused bits. */
  // local
  function derBitstring(content: string): unknown {
    return derWrap(3n, (bytesByte(0n) + content));
  }

  /** Ed25519 OID: 1.3.101.112. */
  // local
  function ed25519Oid(): unknown {
    return (bytesByte(6n) + bytesByte(3n) + bytesByte(43n) + bytesByte(101n) + bytesByte(112n));
  }

  /** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
  /** @caps !fs-ro */
  export function acrTlsSelfSignedCert(): unknown {
    const seed = randomBytes(32n);
    const pub = ed25519Pubkey(seed);
    const version = derWrap(160n, derWrap(2n, bytesByte(2n)));
    const serial = derWrap(2n, bytesByte(1n));
    const sigAlg = derSeq(ed25519Oid());
    const cnOid = (bytesByte(85n) + bytesByte(4n) + bytesByte(3n));
    const issuer = derSeq(derWrap(49n, derSeq((derWrap(6n, cnOid) + derWrap(12n, "alien")))));
    const validity = derSeq((derWrap(23n, "240101000000Z") + derWrap(23n, "340101000000Z")));
    const spki = derSeq((derSeq(ed25519Oid()) + derBitstring(pub)));
    const tbs = derSeq((version + serial + sigAlg + issuer + validity + issuer + spki));
    const sig = ed25519Sign(seed, tbs);
    const cert = derSeq((tbs + sigAlg + derBitstring(sig)));
    return cons(cert, seed);
  }

  /** Write a TLS plaintext record to fd. */
  // local
  /** @caps !io */
  function tlsWriteRecord(fd: bigint, ct: bigint, body: string): unknown {
    const hdr = (bytesByte(ct) + bytesByte(3n) + bytesByte(3n) + bytesU16Be(al_len(body)));
    return acrTcpWrite(fd, (hdr + body), 10000n);
  }

  /** Build nonce by XORing IV with sequence number. */
  // local
  function tlsNonce(iv: string, seq: bigint): unknown {
    const seqBytes = (zeroBytes(4n) + bytesU64Be(seq));
    return bytesXor(iv, seqBytes);
  }

  /** Write an encrypted TLS 1.3 record. */
  // local
  /** @caps !io */
  function tlsWriteEnc(fd: bigint, key: string, iv: string, seq: bigint, ct: bigint, body: string): unknown {
    const inner = (body + bytesByte(ct));
    const nonce = tlsNonce(iv, seq);
    const encLen = al_wrap((al_len(inner) + 16n));
    const aad = (bytesByte(23n) + bytesByte(3n) + bytesByte(3n) + bytesU16Be(encLen));
    const encrypted = aeadEncrypt(key, nonce, aad, inner);
    return acrTcpWrite(fd, (aad + encrypted), 10000n);
  }

  /** Tail-recursive helper reading exact remaining bytes from fd. */
  // local
  /** @caps !io */
  function tcpReadExactLoop(fd: bigint, remaining: bigint, timeoutMs: bigint, acc: string): unknown {
    if ((remaining <= 0n)) {
      return acc;
    } else {
      const chunk = acrTcpRead(fd, remaining, timeoutMs);
      if (((chunk === null) || al_equal(chunk, ""))) {
        return null;
      } else {
        return tcpReadExactLoop(fd, al_wrap((remaining - al_len(chunk))), timeoutMs, (acc + chunk));
      }
    }
  }

  /** Read exactly n bytes from fd. */
  // local
  /** @caps !io */
  function tcpReadExact(fd: bigint, n: bigint, timeoutMs: bigint): unknown {
    return tcpReadExactLoop(fd, n, timeoutMs, "");
  }

  /** Read one TLS record. Returns (cons content-type body) or nil. */
  // local
  /** @caps !io */
  function tlsReadRecord(fd: bigint, timeoutMs: bigint): unknown {
    const hdr = tcpReadExact(fd, 5n, timeoutMs);
    if ((hdr === null)) {
      return null;
    } else {
      const ct = al_at(hdr, 0n);
      const recLen = u16BeAt(hdr, 3n);
      const body = tcpReadExact(fd, recLen, timeoutMs);
      if ((body === null)) {
        return null;
      } else {
        return cons(ct, body);
      }
    }
  }

  /** Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil. */
  // local
  function tlsDecryptRecord(body: string, key: string, iv: string, seq: bigint): unknown {
    const nonce = tlsNonce(iv, seq);
    const aad = (bytesByte(23n) + bytesByte(3n) + bytesByte(3n) + bytesU16Be(al_len(body)));
    const inner = aeadDecrypt(key, nonce, aad, body);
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
  function tlsBuildClientHello(random: string, pubKey: string): unknown {
    const ciphers = (bytesU16Be(2n) + bytesByte(19n) + bytesByte(3n));
    const comp = (bytesByte(1n) + bytesByte(0n));
    const extVer = (bytesU16Be(43n) + bytesU16Be(3n) + bytesByte(2n) + bytesByte(3n) + bytesByte(4n));
    const extGrp = (bytesU16Be(10n) + bytesU16Be(4n) + bytesU16Be(2n) + bytesU16Be(29n));
    const extSig = (bytesU16Be(13n) + bytesU16Be(4n) + bytesU16Be(2n) + bytesByte(8n) + bytesByte(7n));
    const ke = (bytesU16Be(29n) + bytesU16Be(32n) + pubKey);
    const extKs = (bytesU16Be(51n) + bytesU16Be(al_wrap((2n + al_len(ke)))) + bytesU16Be(al_len(ke)) + ke);
    const sniHost = "localhost";
    const sniE = (bytesByte(0n) + bytesU16Be(al_len(sniHost)) + sniHost);
    const extSni = (bytesU16Be(0n) + bytesU16Be(al_wrap((2n + al_len(sniE)))) + bytesU16Be(al_len(sniE)) + sniE);
    const exts = (extSni + extVer + extGrp + extSig + extKs);
    const chBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(0n) + ciphers + comp + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(1n) + bytesU24Be(al_len(chBody)) + chBody);
  }

  /** Build ServerHello handshake message. */
  // local
  function tlsBuildServerHello(random: string, pubKey: string, sessionId: string): unknown {
    const extVer = (bytesU16Be(43n) + bytesU16Be(2n) + bytesByte(3n) + bytesByte(4n));
    const extKs = (bytesU16Be(51n) + bytesU16Be(36n) + bytesU16Be(29n) + bytesU16Be(32n) + pubKey);
    const exts = (extVer + extKs);
    const shBody = (bytesByte(3n) + bytesByte(3n) + random + bytesByte(al_len(sessionId)) + sessionId + bytesByte(19n) + bytesByte(3n) + bytesByte(0n) + bytesU16Be(al_len(exts)) + exts);
    return (bytesByte(2n) + bytesU24Be(al_len(shBody)) + shBody);
  }

  /** Parse ServerHello to extract X25519 public key (fully bounds-checked). */
  // local
  function tlsParseServerHello(sh: string): unknown {
    const slen = al_len(sh);
    if (((slen < 4n) || (!(al_at(sh, 0n) === 2n)))) {
      return null;
    } else {
      const blen = u24BeAt(sh, 1n);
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
            const extLen = u16BeAt(b, off);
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
                  const etype = u16BeAt(b, i);
                  const elen = u16BeAt(b, al_wrap((i + 2n)));
                  const eoff = al_wrap((i + 4n));
                  if ((al_wrap((eoff + elen)) > eend)) {
                    return null;
                  } else if ((etype === 51n)) {
                    if ((elen < 4n)) {
                      return null;
                    } else {
                      const klen = u16BeAt(b, al_wrap((eoff + 2n)));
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
  function tlsParseClientHello(ch: string): unknown {
    const clen = al_len(ch);
    if (((clen < 4n) || (!(al_at(ch, 0n) === 1n)))) {
      return null;
    } else {
      const blen = u24BeAt(ch, 1n);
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
            const csLen = u16BeAt(b, off);
            const off_2 = al_wrap((al_wrap((off + 2n)) + csLen));
            if ((al_wrap((off_2 + 1n)) > bn)) {
              return null;
            } else {
              const cmLen = al_at(b, off_2);
              const off_3 = al_wrap((al_wrap((off_2 + 1n)) + cmLen));
              if ((al_wrap((off_3 + 2n)) > bn)) {
                return null;
              } else {
                const extLen = u16BeAt(b, off_3);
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
                      const etype = u16BeAt(b, i);
                      const elen = u16BeAt(b, al_wrap((i + 2n)));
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
                            const grp = u16BeAt(b, j);
                            const klen = u16BeAt(b, al_wrap((j + 2n)));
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
  function tlsParseChSessionId(ch: string): unknown {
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
  function tlsBuildEe(): unknown {
    const body = bytesU16Be(0n);
    return (bytesByte(8n) + bytesU24Be(al_len(body)) + body);
  }

  /** Build Certificate message. */
  // local
  function tlsBuildCert(certDer: string): unknown {
    const entry = (bytesU24Be(al_len(certDer)) + certDer + bytesU16Be(0n));
    const clist = (bytesByte(0n) + bytesU24Be(al_len(entry)) + entry);
    return (bytesByte(11n) + bytesU24Be(al_len(clist)) + clist);
  }

  /** Build CertificateVerify message. */
  // local
  function tlsBuildCv(seed: string, th: string): unknown {
    const ctx = (bytesFromList((() => {
      const __nl = ((__nl, i, acc) => {
        if ((i >= 64n)) {
          return reverse(acc);
        } else {
          return __nl(__nl, al_wrap((i + 1n)), cons(32n, acc));
        }
      });
      return __nl(__nl, 0n, null);
    })()) + "TLS 1.3, server CertificateVerify" + bytesByte(0n) + th);
    const sig = ed25519Sign(seed, ctx);
    const body = (bytesByte(8n) + bytesByte(7n) + bytesU16Be(al_len(sig)) + sig);
    return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
  }

  /** Build Finished message. */
  // local
  function tlsBuildFinished(baseKey: string, th: string): unknown {
    const verify = tls13FinishedVerify(baseKey, th);
    return (bytesByte(20n) + bytesU24Be(al_len(verify)) + verify);
  }

  /** Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin). */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectImpl(host: string, port: bigint, pinPub: string, timeoutMs: bigint): unknown {
    const fd = acrTcpConnect(host, port, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      const priv = randomBytes(32n);
      const pub = x25519Base(priv);
      const cr = randomBytes(32n);
      const ch = tlsBuildClientHello(cr, pub);
      const wr = tlsWriteRecord(fd, 22n, ch);
      const rec = tlsReadRecord(fd, timeoutMs);
      if ((rec === null)) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const sh = tail(rec);
        const spub = tlsParseServerHello(sh);
        if (((spub === null) || (!(al_len(spub) === 32n)))) {
          const _ = acrTcpClose(fd);
          return null;
        } else {
          const shared = x25519Scalarmult(priv, spub);
          if (al_truthy(bytesCtEq(shared, zeroBytes(32n)))) {
            const _ = acrTcpClose(fd);
            return null;
          } else {
            const hh = sha256((ch + sh));
            const hk = tls13DeriveHsSecrets(shared, hh);
            return tlsClientProcessHs(fd, hk, ch, sh, pinPub, timeoutMs);
          }
        }
      }
    }
  }

  /**
   * Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
   * Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectPinned(host: string, port: bigint, expectedPub: string, timeoutMs: bigint): unknown {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return tlsConnectImpl(host, port, expectedPub, timeoutMs);
    }
  }

  /**
   * Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
   * Use acr-tls-connect-pinned when authenticating a specific server identity.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnect(host: string, port: bigint, timeoutMs: bigint): unknown {
    return tlsConnectImpl(host, port, "", timeoutMs);
  }

  /** Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil. */
  // local
  function derReadTlv(buf: string, off: bigint, end: bigint): unknown {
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
  function derSkipN(buf: string, off: bigint, end: bigint, n: bigint): bigint {
    if ((n <= 0n)) {
      return off;
    } else {
      const tlv = derReadTlv(buf, off, end);
      if ((tlv === null)) {
        return -1n;
      } else {
        return derSkipN(buf, nth(3n, tlv), end, al_wrap((n - 1n)));
      }
    }
  }

  /** Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo. */
  // local
  function tlsExtractCertEd25519Pub(certDer: string): unknown {
    const n = al_len(certDer);
    const cTlv = derReadTlv(certDer, 0n, n);
    if (((cTlv === null) || (!(nth(0n, cTlv) === 48n)))) {
      return null;
    } else {
      const tbs = derReadTlv(certDer, nth(1n, cTlv), nth(2n, cTlv));
      if (((tbs === null) || (!(nth(0n, tbs) === 48n)))) {
        return null;
      } else {
        const tstart = nth(1n, tbs);
        const tend = nth(2n, tbs);
        const first = derReadTlv(certDer, tstart, tend);
        if ((first === null)) {
          return null;
        } else {
          const afterVer = ((nth(0n, first) === 160n) ? nth(3n, first) : tstart);
          const spkiOff = derSkipN(certDer, afterVer, tend, 5n);
          if ((spkiOff < 0n)) {
            return null;
          } else {
            const spki = derReadTlv(certDer, spkiOff, tend);
            if (((spki === null) || (!(nth(0n, spki) === 48n)))) {
              return null;
            } else {
              const alg = derReadTlv(certDer, nth(1n, spki), nth(2n, spki));
              const bs = ((alg === null) ? null : derReadTlv(certDer, nth(3n, alg), nth(2n, spki)));
              if (((alg === null) || (!(nth(0n, alg) === 48n)) || (bs === null) || (!(nth(0n, bs) === 3n)))) {
                return null;
              } else {
                const oidTlv = derReadTlv(certDer, nth(1n, alg), nth(2n, alg));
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
  export function acrTlsCertPubkey(certDer: string): unknown {
    return tlsExtractCertEd25519Pub(certDer);
  }

  /** Extract leaf certificate DER bytes from a TLS Certificate handshake message. */
  // local
  function tlsExtractLeafCert(msg: string): unknown {
    const n = al_len(msg);
    if ((n < 11n)) {
      return null;
    } else {
      const certLen = u24BeAt(msg, 8n);
      if ((al_wrap((11n + certLen)) > n)) {
        return null;
      } else {
        return al_sub(msg, 11n, al_wrap((11n + certLen)));
      }
    }
  }

  /** Build CertificateVerify context bytes for signature verification. */
  // local
  function tlsCvContext(thHash: string): unknown {
    return (bytesFromList((() => {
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
  function tlsVerifyCv(msg: string, certPub: string, transcript: string): unknown {
    if ((al_len(msg) < 8n)) {
      return null;
    } else {
      const schemeHi = al_at(msg, 4n);
      const schemeLo = al_at(msg, 5n);
      const sigLen = u16BeAt(msg, 6n);
      if (((!(schemeHi === 8n)) || (!(schemeLo === 7n)))) {
        return null;
      } else if ((!(sigLen === 64n))) {
        return null;
      } else if ((al_len(msg) < al_wrap((8n + sigLen)))) {
        return null;
      } else {
        const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
        const ctx = tlsCvContext(sha256(transcript));
        return ed25519Verify(certPub, ctx, sig);
      }
    }
  }

  /**
   * Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
   * Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
   */
  // local
  function tlsClientConsumeHs(buf: string, off: bigint, tr: string, sHs: string, pinPub: string, seenCert: boolean, seenCv: boolean, certPub: string): unknown {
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
          const leaf = tlsExtractLeafCert(msg);
          const pub = ((leaf === null) ? null : tlsExtractCertEd25519Pub(leaf));
          if (((pub === null) || ((al_len(pinPub) > 0n) && (!(al_truthy(bytesCtEq(pub, pinPub))))))) {
            return sym("err");
          } else {
            return tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, true, seenCv, pub);
          }
        } else if ((ht === 15n)) {
          if ((!al_truthy(seenCert))) {
            return sym("err");
          } else if ((!(al_truthy(tlsVerifyCv(msg, certPub, tr))))) {
            return sym("err");
          } else {
            return tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, seenCert, true, certPub);
          }
        } else if ((ht === 20n)) {
          if (((!al_truthy(seenCert)) || (!al_truthy(seenCv)))) {
            return sym("err");
          } else {
            const expected = tls13FinishedVerify(sHs, sha256(tr));
            const got = al_sub(msg, 4n, al_len(msg));
            if (al_truthy(bytesCtEq(got, expected))) {
              return [sym("done"), (tr + msg)];
            } else {
              return sym("err");
            }
          }
        } else {
          return tlsClientConsumeHs(buf, end, (tr + msg), sHs, pinPub, seenCert, seenCv, certPub);
        }
      }
    }
  }

  /** Tail-recursive client handshake record reader with server authentication state. */
  // local
  /** @caps !io */
  function tlsClientHsLoop(fd: bigint, hk: ReadonlyMap<unknown, unknown>, sk: string, siv: string, sHs: string, pinPub: string, seq: bigint, tr: string, hsBuf: string, timeoutMs: bigint, seenCert: boolean, seenCv: boolean, certPub: string): unknown {
    const rec = tlsReadRecord(fd, timeoutMs);
    if ((rec === null)) {
      const _ = acrTcpClose(fd);
      return null;
    } else {
      const ct = head(rec);
      const body = tail(rec);
      if ((ct === 20n)) {
        return tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, seq, tr, hsBuf, timeoutMs, seenCert, seenCv, certPub);
      } else if ((ct === 23n)) {
        const dec = tlsDecryptRecord(body, sk, siv, seq);
        if ((dec === null)) {
          const _ = acrTcpClose(fd);
          return null;
        } else {
          const ict = head(dec);
          const ibody = tail(dec);
          if ((!(ict === 22n))) {
            return tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, al_wrap((seq + 1n)), tr, hsBuf, timeoutMs, seenCert, seenCv, certPub);
          } else {
            const combined = (hsBuf + ibody);
            const st = tlsClientConsumeHs(combined, 0n, tr, sHs, pinPub, seenCert, seenCv, certPub);
            if (al_eq(st, sym("err"))) {
              const _ = acrTcpClose(fd);
              return null;
            } else if (al_eq(head(st), sym("done"))) {
              return tlsClientSendFinished(fd, hk, nth(1n, st), timeoutMs);
            } else {
              return tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, al_wrap((seq + 1n)), nth(1n, st), nth(2n, st), timeoutMs, nth(3n, st), nth(4n, st), nth(5n, st));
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
  /** @caps !io */
  function tlsClientProcessHs(fd: bigint, hk: ReadonlyMap<unknown, unknown>, ch: string, sh: string, pinPub: string, timeoutMs: bigint): unknown {
    const sk = hk.get(sym("s-key"));
    const siv = hk.get(sym("s-iv"));
    const sHs = hk.get(sym("s-hs"));
    return tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, 0n, (ch + sh), "", timeoutMs, null, null, "");
  }

  /** Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished). */
  // local
  /** @caps !io */
  function tlsClientSendFinished(fd: bigint, hk: ReadonlyMap<unknown, unknown>, transcript: string, timeoutMs: bigint): unknown {
    const cHs = hk.get(sym("c-hs"));
    const cKey = hk.get(sym("c-key"));
    const cIv = hk.get(sym("c-iv"));
    const hsSecret = hk.get(sym("hs-secret"));
    const wr1 = tlsWriteRecord(fd, 20n, bytesByte(1n));
    const fh = sha256(transcript);
    const cFin = tlsBuildFinished(cHs, fh);
    const wr2 = tlsWriteEnc(fd, cKey, cIv, 0n, 22n, cFin);
    const ak = tls13DeriveAppSecrets(hsSecret, fh);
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
  /** @caps (!io !fs-ro) */
  export function acrTlsAccept(lfd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): unknown {
    const fd = acrTcpAccept(lfd, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      return tlsServerHs(fd, certDer, privSeed, timeoutMs);
    }
  }

  /** Perform server-side TLS 1.3 handshake on accepted fd. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHs(fd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): unknown {
    const rec = tlsReadRecord(fd, timeoutMs);
    if ((rec === null)) {
      const _ = acrTcpClose(fd);
      return null;
    } else {
      const ch = tail(rec);
      const cpub = tlsParseClientHello(ch);
      if (((cpub === null) || (!(al_len(cpub) === 32n)))) {
        const _ = acrTcpClose(fd);
        return null;
      } else {
        const sid = tlsParseChSessionId(ch);
        const priv = randomBytes(32n);
        const pub = x25519Base(priv);
        const sr = randomBytes(32n);
        const sh = tlsBuildServerHello(sr, pub, sid);
        const wr1 = tlsWriteRecord(fd, 22n, sh);
        const wr2 = tlsWriteRecord(fd, 20n, bytesByte(1n));
        const shared = x25519Scalarmult(priv, cpub);
        if (al_truthy(bytesCtEq(shared, zeroBytes(32n)))) {
          const _ = acrTcpClose(fd);
          return null;
        } else {
          const hh = sha256((ch + sh));
          const hk = tls13DeriveHsSecrets(shared, hh);
          const sk = hk.get(sym("s-key"));
          const siv = hk.get(sym("s-iv"));
          const sHs = hk.get(sym("s-hs"));
          const cHs = hk.get(sym("c-hs"));
          const ck = hk.get(sym("c-key"));
          const civ = hk.get(sym("c-iv"));
          const hsSecret = hk.get(sym("hs-secret"));
          const tr = (ch + sh);
          const ee = tlsBuildEe();
          const wr3 = tlsWriteEnc(fd, sk, siv, 0n, 22n, ee);
          const tr_2 = (tr + ee);
          const certMsg = tlsBuildCert(certDer);
          const wr4 = tlsWriteEnc(fd, sk, siv, 1n, 22n, certMsg);
          const tr_3 = (tr_2 + certMsg);
          const cv = tlsBuildCv(privSeed, sha256(tr_3));
          const wr5 = tlsWriteEnc(fd, sk, siv, 2n, 22n, cv);
          const tr_4 = (tr_3 + cv);
          const fh = sha256(tr_4);
          const sFin = tlsBuildFinished(sHs, fh);
          const wr6 = tlsWriteEnc(fd, sk, siv, 3n, 22n, sFin);
          const tr_5 = (tr_4 + sFin);
          return tlsServerReadFin(fd, ck, civ, cHs, hsSecret, tr_5, timeoutMs);
        }
      }
    }
  }

  /** Tail-recursive helper reading client Finished record. */
  // local
  /** @caps !io */
  function tlsServerReadFinLoop(fd: bigint, ck: string, civ: string, cHs: string, hsSecret: string, tr: string, timeoutMs: bigint, seq: bigint): unknown {
    const rec = tlsReadRecord(fd, timeoutMs);
    if ((rec === null)) {
      const _ = acrTcpClose(fd);
      return null;
    } else {
      const ct = head(rec);
      const body = tail(rec);
      if ((ct === 20n)) {
        return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, seq);
      } else if ((ct === 23n)) {
        const dec = tlsDecryptRecord(body, ck, civ, seq);
        if ((dec === null)) {
          const _ = acrTcpClose(fd);
          return null;
        } else {
          const ict = head(dec);
          const ibody = tail(dec);
          if (((ict === 22n) && (al_at(ibody, 0n) === 20n))) {
            const fh = sha256(tr);
            const expected = tls13FinishedVerify(cHs, fh);
            const got = al_sub(ibody, 4n, al_len(ibody));
            if (al_truthy(bytesCtEq(got, expected))) {
              const ak = tls13DeriveAppSecrets(hsSecret, fh);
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
            return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, al_wrap((seq + 1n)));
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
  /** @caps !io */
  function tlsServerReadFin(fd: bigint, ck: string, civ: string, cHs: string, hsSecret: string, tr: string, timeoutMs: bigint): unknown {
    return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, 0n);
  }

  /** Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse). */
  // local
  /** @caps !io */
  function tlsWriteLoop(fd: bigint, role: string, key: string, iv: string, data: string, off: bigint, s: bigint, conn: ReadonlyMap<unknown, unknown>): unknown {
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
      const wr = tlsWriteEnc(fd, key, iv, s, 23n, chunk);
      if ((wr === null)) {
        acrTcpClose(fd);
        return null;
      } else {
        return tlsWriteLoop(fd, role, key, iv, data, al_wrap((off + chunkLen)), al_wrap((s + 1n)), conn);
      }
    }
  }

  /** Write application data over TLS. */
  /** @caps !io */
  export function acrTlsWrite(conn: ReadonlyMap<unknown, unknown>, data: string): unknown {
    const role = conn.get(sym("role"));
    const key = (al_eq(role, sym("client")) ? conn.get(sym("c-key")) : conn.get(sym("s-key")));
    const iv = (al_eq(role, sym("client")) ? conn.get(sym("c-iv")) : conn.get(sym("s-iv")));
    const seq = (al_eq(role, sym("client")) ? conn.get(sym("c-seq")) : conn.get(sym("s-seq")));
    const fd = conn.get(sym("fd"));
    return tlsWriteLoop(fd, role, key, iv, data, 0n, seq, conn);
  }

  /** Tail-recursive TLS application record reader. */
  // local
  /** @caps !io */
  function tlsReadLoop(fd: bigint, role: string, key: string, iv: string, conn: ReadonlyMap<unknown, unknown>, timeoutMs: bigint, s: bigint): unknown {
    const rec = tlsReadRecord(fd, timeoutMs);
    if ((rec === null)) {
      return null;
    } else {
      const ct = head(rec);
      const body = tail(rec);
      if ((ct === 20n)) {
        return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, s);
      } else if ((ct === 23n)) {
        const dec = tlsDecryptRecord(body, key, iv, s);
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
            return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, al_wrap((s + 1n)));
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
            return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, al_wrap((s + 1n)));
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
  /** @caps !io */
  export function acrTlsRead(conn: ReadonlyMap<unknown, unknown>, timeoutMs: bigint): unknown {
    const role = conn.get(sym("role"));
    const key = (al_eq(role, sym("client")) ? conn.get(sym("s-key")) : conn.get(sym("c-key")));
    const iv = (al_eq(role, sym("client")) ? conn.get(sym("s-iv")) : conn.get(sym("c-iv")));
    const seq = (al_eq(role, sym("client")) ? conn.get(sym("s-seq")) : conn.get(sym("c-seq")));
    const fd = conn.get(sym("fd"));
    return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, seq);
  }

  /** Close TLS connection with close_notify. */
  /** @caps !io */
  export function acrTlsClose(conn: ReadonlyMap<unknown, unknown>): unknown {
    const fd = conn.get(sym("fd"));
    const role = conn.get(sym("role"));
    const key = (al_eq(role, sym("client")) ? conn.get(sym("c-key")) : conn.get(sym("s-key")));
    const iv = (al_eq(role, sym("client")) ? conn.get(sym("c-iv")) : conn.get(sym("s-iv")));
    const seq = (al_eq(role, sym("client")) ? conn.get(sym("c-seq")) : conn.get(sym("s-seq")));
    tlsWriteEnc(fd, key, iv, seq, 21n, (bytesByte(1n) + bytesByte(0n)));
    return acrTcpClose(fd);
  }

  /** Tail-recursive HTTPS accept loop. */
  // local
  /** @caps (!io !fs-ro !actors !dyn) */
  function acrHttpsAcceptLoop(lfd: bigint, certDer: string, privSeed: string, handler: unknown): unknown {
    const fd = acrTcpAccept(lfd, 60000n);
    if ((!(fd === null))) {
      spawn(
        (() => {
          return acrHttpsHandleConn(fd, certDer, privSeed, handler);
        }),
        null
      );
      return acrHttpsAcceptLoop(lfd, certDer, privSeed, handler);
    } else {
      return null;
    }
  }

  /** Start HTTPS server. Returns handle map. */
  /** @caps (!io !fs-ro !actors !dyn) */
  export function acrHttpsStart(port: bigint, handler: unknown, certDer: string, privSeed: string): unknown {
    const lr = acrTcpListen(port);
    const lfd = head(lr);
    const actualPort = tail(lr);
    const parent = self();
    const srvPid = spawn(
      (() => {
        send(parent, [sym("ready"), actualPort]);
        return acrHttpsAcceptLoop(lfd, certDer, privSeed, handler);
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
  export function acrHttpsPort(handle: ReadonlyMap<unknown, unknown>): bigint {
    return handle.get(sym("port"));
  }

  /** Stop HTTPS server. */
  /** @caps (!io !actors) */
  export function acrHttpsStop(handle: ReadonlyMap<unknown, unknown>): unknown {
    acrTcpClose(handle.get(sym("lfd")));
    return true;
  }

  /** Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch. */
  // local
  /** @caps !io */
  function acrHttpsReadReqLoop(conn: ReadonlyMap<unknown, unknown>, timeoutMs: bigint, acc: string, maxLen: bigint): unknown {
    if ((al_len(acc) >= maxLen)) {
      return null;
    } else {
      const bs = findHttpBodyStart(acc, 0n);
      if ((bs >= 0n)) {
        const cl = parseHttpContentLength(acc, 0n, bs, -2n);
        if ((cl === -1n)) {
          return null;
        } else if ((cl === -2n)) {
          return cons(conn, acc);
        } else if ((al_wrap((al_len(acc) - bs)) >= cl)) {
          return cons(conn, al_sub(acc, 0n, al_wrap((bs + cl))));
        } else {
          const rd = acrTlsRead(conn, timeoutMs);
          if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
            return null;
          } else {
            return acrHttpsReadReqLoop(head(rd), timeoutMs, (acc + tail(rd)), maxLen);
          }
        }
      } else {
        const rd = acrTlsRead(conn, timeoutMs);
        if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
          return null;
        } else {
          return acrHttpsReadReqLoop(head(rd), timeoutMs, (acc + tail(rd)), maxLen);
        }
      }
    }
  }

  /** Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces). */
  // local
  /** @caps (!io !fs-ro !actors !dyn) */
  function acrHttpsHandleConn(fd: bigint, certDer: string, privSeed: string, handler: unknown): unknown {
    const conn = tlsServerHs(fd, certDer, privSeed, 10000n);
    if ((conn === null)) {
      return acrTcpClose(fd);
    } else {
      const rd = acrHttpsReadReqLoop(conn, 10000n, "", 4194304n);
      if ((rd === null)) {
        return acrTcpClose(conn.get(sym("fd")));
      } else {
        const conn2 = head(rd);
        const respWire = buildHttpResp(handler(parseHttpReq(tail(rd))));
        const conn3 = acrTlsWrite(conn2, respWire);
        if ((conn3 === null)) {
          return null;
        } else {
          return acrTlsClose(conn3);
        }
      }
    }
  }

  /** Parse simple HTTP request. */
  // local
  function parseHttpReq(data: string): unknown {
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
  function buildHttpResp(resp: ReadonlyMap<unknown, unknown>): unknown {
    const status = (resp.has(sym(":status")) ? resp.get(sym(":status")) : 200n);
    const body = (resp.has(sym(":body")) ? resp.get(sym(":body")) : "");
    const ct = (resp.has(sym(":content-type")) ? resp.get(sym(":content-type")) : "text/plain");
    return ("HTTP/1.1 " + numberToString(status) + " OK\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
  }

  /** Make HTTPS GET request (unpinned). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGet(host: string, port: bigint, path: string): unknown {
    return acrHttpsRequest(host, port, "GET", path, "", 10000n);
  }

  /** Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGetPinned(host: string, port: bigint, path: string, expectedPub: string): unknown {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000n);
    }
  }

  /** Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete). */
  // local
  function findHttpBodyStart(resp: string, i: bigint): bigint {
    if ((al_wrap((i + 3n)) >= al_len(resp))) {
      return -1n;
    } else if (((al_at(resp, i) === 13n) &&
      (al_at(resp, al_wrap((i + 1n))) === 10n) &&
      (al_at(resp, al_wrap((i + 2n))) === 13n) &&
      (al_at(resp, al_wrap((i + 3n))) === 10n))) {
      return al_wrap((i + 4n));
    } else {
      return findHttpBodyStart(resp, al_wrap((i + 1n)));
    }
  }

  /** Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid. */
  // local
  function parseClDigits(s: string, i: bigint, end: bigint, acc: bigint, nd: bigint): bigint {
    if ((i >= end)) {
      if ((nd > 0n)) {
        return acc;
      } else {
        return -1n;
      }
    } else {
      const c = al_at(s, i);
      if (((nd === 0n) && ((c === 32n) || (c === 9n)))) {
        return parseClDigits(s, al_wrap((i + 1n)), end, acc, 0n);
      } else if (((c >= 48n) && (c <= 57n))) {
        return parseClDigits(s, al_wrap((i + 1n)), end, al_wrap((al_wrap((acc * 10n)) + al_wrap((c - 48n)))), al_wrap((nd + 1n)));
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
  function isClHeaderAt(s: string, i: bigint, end: bigint, pat: string, j: bigint): boolean {
    if ((j >= al_len(pat))) {
      return true;
    } else if ((al_wrap((i + j)) >= end)) {
      return null;
    } else {
      const c = al_at(s, al_wrap((i + j)));
      const lc = (((c >= 65n) && (c <= 90n)) ? al_wrap((c + 32n)) : c);
      if ((lc === al_at(pat, j))) {
        return isClHeaderAt(s, i, end, pat, al_wrap((j + 1n)));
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
  function parseHttpContentLength(hdrs: string, i: bigint, end: bigint, found: bigint): bigint {
    if ((i >= end)) {
      return found;
    } else {
      const nl0 = bytesFindByte(hdrs, i, 10n);
      const nextI = (((nl0 < 0n) || (nl0 >= end)) ? end : al_wrap((nl0 + 1n)));
      if (al_truthy(isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0n))) {
        return -1n;
      } else if (al_truthy(isClHeaderAt(hdrs, i, end, "content-length:", 0n))) {
        if ((!(found === -2n))) {
          return -1n;
        } else {
          const v = parseClDigits(hdrs, al_wrap((i + 15n)), end, 0n, 0n);
          if ((v < 0n)) {
            return -1n;
          } else {
            return parseHttpContentLength(hdrs, nextI, end, v);
          }
        }
      } else {
        return parseHttpContentLength(hdrs, nextI, end, found);
      }
    }
  }

  /** Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads. */
  // local
  /** @caps !io */
  function acrHttpsReadLoop(conn: ReadonlyMap<unknown, unknown>, timeoutMs: bigint, acc: string, maxLen: bigint): unknown {
    if ((al_len(acc) >= maxLen)) {
      return null;
    } else {
      const rd = acrTlsRead(conn, timeoutMs);
      if ((rd === null)) {
        return null;
      } else if (al_eq(tail(rd), sym("eof"))) {
        return cons(head(rd), acc);
      } else {
        const conn2 = head(rd);
        const data = tail(rd);
        const acc2 = (acc + data);
        const bs = findHttpBodyStart(acc2, 0n);
        if ((bs >= 0n)) {
          const cl = parseHttpContentLength(acc2, 0n, bs, -2n);
          if ((cl === -1n)) {
            return null;
          } else if (((cl >= 0n) && (al_wrap((al_len(acc2) - bs)) >= cl))) {
            return cons(conn2, acc2);
          } else {
            return acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen);
          }
        } else {
          return acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen);
        }
      }
    }
  }

  /** Internal HTTPS request implementation with optional Ed25519 pubkey pinning. */
  // local
  /** @caps (!io !fs-ro) */
  function acrHttpsRequestImpl(host: string, port: bigint, method: string, path: string, body: string, pinPub: string, timeoutMs: bigint): unknown {
    const conn = (
      (al_len(pinPub) > 0n)
        ? acrTlsConnectPinned(host, port, pinPub, timeoutMs)
        : acrTlsConnect(host, port, timeoutMs)
    );
    if ((conn === null)) {
      return null;
    } else {
      const req = (method + " " + path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
      const conn2 = acrTlsWrite(conn, req);
      if ((conn2 === null)) {
        return null;
      } else {
        const rdResult = acrHttpsReadLoop(conn2, timeoutMs, "", 4194304n);
        if ((rdResult === null)) {
          const _ = acrTcpClose(conn2.get(sym("fd")));
          return null;
        } else {
          const conn3 = head(rdResult);
          const resp = tail(rdResult);
          acrTlsClose(conn3);
          const bs = findHttpBodyStart(resp, 0n);
          if ((bs < 0n)) {
            return null;
          } else {
            const cl = parseHttpContentLength(resp, 0n, bs, -2n);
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
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequest(host: string, port: bigint, method: string, path: string, body: string, timeoutMs: bigint): unknown {
    return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs);
  }

  /** Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequestPinned(host: string, port: bigint, method: string, path: string, body: string, expectedPub: string, timeoutMs: bigint): unknown {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs);
    }
  }

}


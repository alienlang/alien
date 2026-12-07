// [Alien pure view (ts) | 179 fns, 3 structs | 70 effectful]
// effects: spawn=3
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
const al_or = (a: any, b: any) => (al_truthy(a) ? a : b()); // Alien `or`: first non-nil operand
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
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
function al_map_get_or(m: any, k: any, d: any): any { // preserves nil values when key is present
  if (!(m instanceof Map)) throw new TypeError("map-get-or: expected map");
  return m.has(k) ? m.get(k) : d;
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

import * as acr_net from "./acr_net";

import * as acr_tls_crypto from "./acr_tls_crypto";

import * as expDotcrypto_field25519 from "./exp/crypto_field25519";

import * as expDotcrypto_scalar25519 from "./exp/crypto_scalar25519";

import * as acr_tls_asn1 from "./acr_tls_asn1";

import * as acr_tls_msg from "./acr_tls_msg";

import * as acr_tls_psk from "./acr_tls_psk";

import * as acr_tls_pqc from "./acr_tls_pqc";

export namespace acr_tls {
  // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

  /** Match a host against SAN identities, falling back to CN only when SAN is absent. */
  export function acrTlsHostnameMatch(host: string, sanNames: readonly string[], commonName: string, sanPresent: boolean): boolean {
    return x509HostnameMatch(host, sanNames, commonName, sanPresent);
  }

  /** Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body. */
  export function acrTlsParsePem(pem: string): readonly string[] {
    return pemParseCerts(pem);
  }

  /** Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths. */
  /** @caps (!fs-ro !try) */
  export function acrTlsLoadSystemCa(): string {
    return pemLoadSystemCa();
  }

  /**
   * 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
   * with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
   */
  // local
  /** @caps !fs-ro */
  function random32(): string {
    const r = sysRandomBytes(32n);
    if ((al_len(r) === 32n)) {
      return r;
    } else {
      throw new Error("acr_tls: OS CSPRNG returned short output");
    }
  }

  /**
   * Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
   * 32-byte single-use acr_tls_vault seed): an ephemeral X25519 key, a hello random, 64 bytes of ML-KEM randomness.
   */
  // local
  /** @caps !fs-ro */
  function tlsRandSet(eseed: string): [string, string, string] {
    const seed = ((al_len(eseed) === 32n) ? eseed : random32());
    return [
      hkdfExpandLabelImpl(seed, "alien key share", "", 32n),
      hkdfExpandLabelImpl(seed, "alien hello random", "", 32n),
      hkdfExpandLabelImpl(seed, "alien mlkem seed", "", 64n)
    ];
  }

  /** Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys. */
  export function x25519Scalarmult(k: string, u: string): string {
    if (((!(al_len(k) === 32n)) || (!(al_len(u) === 32n)))) {
      throw new Error("X25519 requires 32-byte inputs");
    } else {
      return x25519Raw(k, u);
    }
  }

  /**
   * X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the fixed-base
   * comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
   */
  export function x25519Base(k: string): string {
    if ((!(al_len(k) === 32n))) {
      throw new Error("X25519 requires 32-byte inputs");
    } else {
      const pt = edScalarmultBase(x25519ClampScalar(k));
      const y = nth(1n, pt);
      const z = nth(2n, pt);
      return fpToBytes(fpMul(fpAdd(z, y), fpInv(fpSub(z, y))));
    }
  }

  /** Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers. */
  // macro
  export function chacha20UnrolledXor64(key: unknown, ctr: unknown, nonce: unknown, data: unknown, off: unknown): unknown {
    const xsym = ((i) => {
      return stringToSymbol(("x" + al_str(i)));
    });
    const rot32 = ((v, l, r) => {
      return [sym("fxand"), [sym("fxor"), [sym("fxshl"), v, l], [sym("fxshr"), v, r]], 4294967295n];
    });
    const qrStep = ((a, b, d, l, r, acc) => {
      return cons(
        [d, rot32(d, l, r)],
        cons([d, [sym("fxxor"), d, a]], cons([a, [sym("fxand"), [sym("fx+"), a, b], 4294967295n]], acc))
      );
    });
    const qr = ((ia, ib, ic, id, acc) => {
      const a = xsym(ia);
      const b = xsym(ib);
      const c = xsym(ic);
      const d = xsym(id);
      return qrStep(c, d, b, 7n, 25n, qrStep(a, b, d, 8n, 24n, qrStep(c, d, b, 12n, 20n, qrStep(a, b, d, 16n, 16n, acc))));
    });
    const dr = ((acc) => {
      return qr(3n, 4n, 9n, 14n, qr(2n, 7n, 8n, 13n, qr(1n, 6n, 11n, 12n, qr(0n, 5n, 10n, 15n, qr(3n, 7n, 11n, 15n, qr(2n, 6n, 10n, 14n, qr(1n, 5n, 9n, 13n, qr(0n, 4n, 8n, 12n, acc))))))));
    });
    const rounds = ((self, n, acc) => {
      if ((n <= 0n)) {
        return acc;
      } else {
        return self(self, (n - 1n), dr(acc));
      }
    });
    const initBnds = [
      [sym("k0"), [sym("bytes-u32-at"), key, 0n]],
      [sym("k1"), [sym("bytes-u32-at"), key, 4n]],
      [sym("k2"), [sym("bytes-u32-at"), key, 8n]],
      [sym("k3"), [sym("bytes-u32-at"), key, 12n]],
      [sym("k4"), [sym("bytes-u32-at"), key, 16n]],
      [sym("k5"), [sym("bytes-u32-at"), key, 20n]],
      [sym("k6"), [sym("bytes-u32-at"), key, 24n]],
      [sym("k7"), [sym("bytes-u32-at"), key, 28n]],
      [sym("n0"), [sym("bytes-u32-at"), nonce, 0n]],
      [sym("n1"), [sym("bytes-u32-at"), nonce, 4n]],
      [sym("n2"), [sym("bytes-u32-at"), nonce, 8n]],
      [sym("x0"), 1634760805n],
      [sym("x1"), 857760878n],
      [sym("x2"), 2036477234n],
      [sym("x3"), 1797285236n],
      [sym("x4"), sym("k0")],
      [sym("x5"), sym("k1")],
      [sym("x6"), sym("k2")],
      [sym("x7"), sym("k3")],
      [sym("x8"), sym("k4")],
      [sym("x9"), sym("k5")],
      [sym("x10"), sym("k6")],
      [sym("x11"), sym("k7")],
      [sym("x12"), ctr],
      [sym("x13"), sym("n0")],
      [sym("x14"), sym("n1")],
      [sym("x15"), sym("n2")]
    ];
    const inits = [
      1634760805n,
      857760878n,
      2036477234n,
      1797285236n,
      sym("k0"),
      sym("k1"),
      sym("k2"),
      sym("k3"),
      sym("k4"),
      sym("k5"),
      sym("k6"),
      sym("k7"),
      ctr,
      sym("n0"),
      sym("n1"),
      sym("n2")
    ];
    const outWords = ((self, i, ys, acc) => {
      if ((ys === null)) {
        return [sym("let*"), reverse(acc), [sym("strbuf-to-str"), sym("buf")]];
      } else {
        const pos = ((i === 0n) ? off : [sym("fx+"), off, (i * 4n)]);
        const word = [sym("fxxor"), [sym("fx+"), xsym(i), head(ys)], [sym("bytes-u32-at"), data, pos]];
        return self(self, (i + 1n), tail(ys), cons([[sym("buf"), sym("!strbuf")], [sym("strbuf-push-u32!"), sym("buf"), word]], acc));
      }
    });
    const allBnds = reverse(rounds(rounds, 10n, reverse(initBnds)));
    return [
      sym("let*"),
      allBnds,
      outWords(outWords, 0n, inits, [[[sym("buf"), sym("!strbuf")], [sym("strbuf-new"), 64n]]])
    ];
  }

  /**
   * XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
   * are unrolled at compile time into flat locals so the state stays in registers/frame.
   */
  // local
  function chacha20Xor64(key: string, ctr: bigint, nonce: string, data: string, off: bigint): string {
    return chacha20UnrolledXor64(key, ctr, nonce, data, off);
  }

  /** Produce a block after the caller has checked key, nonce and counter bounds. */
  // local
  function chacha20BlockCore(key: string, counter: bigint, nonce: string): string {
    return chacha20Xor64(key, counter, nonce, zeroBytes(64n), 0n);
  }

  /** Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter. */
  // local
  function chacha20InputsOk(key: string, ctr: bigint, nonce: string, n: bigint): boolean {
    return (
      al_bool((al_len(key) === 32n)) &&
      (
        al_bool((al_len(nonce) === 12n)) &&
        (
          al_bool((ctr >= 0n)) &&
          (al_bool((ctr <= 4294967295n)) && al_bool((n <= ((4294967296n - ctr) * 64n))))
        )
      )
    );
  }

  /** Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic. */
  export function chacha20Block(key: string, counter: bigint, nonce: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, 64n))) {
      return chacha20BlockCore(key, counter, nonce);
    } else {
      throw new Error("Invalid ChaCha20 key, nonce or counter");
    }
  }

  /**
   * Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
   * Only a final partial block slices its input and keystream.
   */
  // local
  function chacha20Stream(key: string, ctr: bigint, nonce: string, data: string, off: bigint, end: bigint, acc: readonly string[]): string {
    const rem = al_wrap((end - off));
    if ((rem <= 0n)) {
      return bytesConcat(reverse(acc));
    } else if ((rem >= 64n)) {
      return chacha20Stream(key, al_wrap((ctr + 1n)), nonce, data, al_wrap((off + 64n)), end, cons(chacha20Xor64(key, ctr, nonce, data, off), acc));
    } else {
      return bytesConcat(reverse(cons(bytesXor(al_sub(data, off, end), al_sub((chacha20BlockCore(key, ctr, nonce)), 0n, rem)), acc)));
    }
  }

  /** Encrypt/decrypt a stream without ever reusing block counter zero on overflow. */
  export function chacha20Encrypt(key: string, counter: bigint, nonce: string, plaintext: string): string {
    if (al_truthy(chacha20InputsOk(key, counter, nonce, al_len(plaintext)))) {
      return chacha20Stream(key, counter, nonce, plaintext, 0n, al_len(plaintext), null);
    } else {
      throw new Error("Invalid ChaCha20 key, nonce or counter range");
    }
  }

  /** Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s. */
  // local
  function poly1305Finish(key: string, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    const mask = 67108863n;
    const h2_2 = al_wrap((h2 + (h1 >> 26n)));
    const h1_2 = (h1 & mask);
    const h3_2 = al_wrap((h3 + (h2_2 >> 26n)));
    const h2_3 = (h2_2 & mask);
    const h4_2 = al_wrap((h4 + (h3_2 >> 26n)));
    const h3_3 = (h3_2 & mask);
    const h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26n) * 5n))));
    const h4_3 = (h4_2 & mask);
    const h1_3 = al_wrap((h1_2 + (h0_2 >> 26n)));
    const h0_3 = (h0_2 & mask);
    const g0 = al_wrap((h0_3 + 5n));
    const g1 = al_wrap((h1_3 + (g0 >> 26n)));
    const g2 = al_wrap((h2_3 + (g1 >> 26n)));
    const g3 = al_wrap((h3_3 + (g2 >> 26n)));
    const g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26n))) - 67108864n));
    const keep = (g4 >> 26n);
    const reduce = (keep ^ -1n);
    const h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
    const h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
    const h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
    const h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
    const h4_4 = ((h4_3 & keep) | (g4 & reduce));
    const f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26n)))) + bytesU32At(key, 16n)));
    const f1 = al_wrap((al_wrap((u32(((h1_4 >> 6n) | al_wrap((h2_4 << 20n)))) + bytesU32At(key, 20n))) + (f0 >> 32n)));
    const f2 = al_wrap((al_wrap((u32(((h2_4 >> 12n) | al_wrap((h3_4 << 14n)))) + bytesU32At(key, 24n))) + (f1 >> 32n)));
    const f3 = al_wrap((al_wrap((u32(((h3_4 >> 18n) | al_wrap((h4_4 << 8n)))) + bytesU32At(key, 28n))) + (f2 >> 32n)));
    return (bytesU32(f0) + bytesU32(f1) + bytesU32(f2) + bytesU32(f3));
  }

  /**
   * Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
   * then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
   * terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
   */
  // local
  function poly1305Loop(key: string, msg: string, i: bigint, n: bigint, segs: readonly [string, bigint][], padded: boolean, r0: bigint, r1: bigint, r2: bigint, r3: bigint, r4: bigint, h0: bigint, h1: bigint, h2: bigint, h3: bigint, h4: bigint): string {
    const remaining = al_wrap((n - i));
    if ((remaining > 0n)) {
      const mask = 67108863n;
      const full = (al_truthy(padded) ? padded : al_bool((remaining >= 16n)));
      const block = ((remaining >= 16n) ? msg : (al_truthy(padded) ? (al_sub(msg, i, n) + zeroBytes(16n)) : (al_sub(msg, i, n) + bytesU64(1n) + bytesU64(0n))));
      const off = ((remaining >= 16n) ? i : 0n);
      const hibit = (al_truthy(full) ? 16777216n : 0n);
      const h0_2 = al_wrap((h0 + (bytesU32At(block, off) & mask)));
      const h1_2 = al_wrap((h1 + ((bytesU32At(block, al_wrap((off + 3n))) >> 2n) & mask)));
      const h2_2 = al_wrap((h2 + ((bytesU32At(block, al_wrap((off + 6n))) >> 4n) & mask)));
      const h3_2 = al_wrap((h3 + ((bytesU32At(block, al_wrap((off + 9n))) >> 6n) & mask)));
      const h4_2 = al_wrap((h4 + al_wrap(((bytesU32At(block, al_wrap((off + 12n))) >> 8n) + hibit))));
      const s1 = al_wrap((r1 * 5n));
      const s2 = al_wrap((r2 * 5n));
      const s3 = al_wrap((r3 * 5n));
      const s4 = al_wrap((r4 * 5n));
      const d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))));
      const d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))));
      const d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))));
      const d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))));
      const d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))));
      const d1_2 = al_wrap((d1 + (d0 >> 26n)));
      const d2_2 = al_wrap((d2 + (d1_2 >> 26n)));
      const d3_2 = al_wrap((d3 + (d2_2 >> 26n)));
      const d4_2 = al_wrap((d4 + (d3_2 >> 26n)));
      const a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26n) * 5n))));
      return poly1305Loop(key, msg, al_wrap((i + 16n)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26n))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask));
    } else if ((segs === null)) {
      return poly1305Finish(key, h0, h1, h2, h3, h4);
    } else {
      const seg = head(segs);
      return poly1305Loop(key, seg[0], 0n, seg[1], tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4);
    }
  }

  /** Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs. */
  // local
  function poly1305Run(key: string, msg: string, n: bigint, segs: readonly [string, bigint][], padded: boolean): string {
    return poly1305Loop(key, msg, 0n, n, segs, padded, (bytesU32At(key, 0n) & 67108863n), ((bytesU32At(key, 3n) >> 2n) & 67108611n), ((bytesU32At(key, 6n) >> 4n) & 67092735n), ((bytesU32At(key, 9n) >> 6n) & 66076671n), ((bytesU32At(key, 12n) >> 8n) & 1048575n), 0n, 0n, 0n, 0n, 0n);
  }

  /** Clamp r as five limbs and authenticate msg with a 32-byte one-time key. */
  export function poly1305Mac(key: string, msg: string): string {
    if ((!(al_len(key) === 32n))) {
      throw new Error("Poly1305 requires a 32-byte key");
    } else {
      return poly1305Run(key, msg, al_len(msg), null, null);
    }
  }

  /** AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305). */
  export function aeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_len(plaintext)))))) {
      throw new Error("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce");
    } else {
      return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext);
    }
  }

  /** AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch. */
  export function aeadDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(chacha20InputsOk(key, 1n, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      return bytesChacha20Poly1305Open(key, nonce, aad, ciphertextTag);
    }
  }

  /** Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks. */
  // local
  function aesGcmInputsOk(key: string, nonce: string, n: bigint): boolean {
    return (
      al_bool((al_len(key) === 16n)) &&
      (al_bool((al_len(nonce) === 12n)) && (al_bool((n >= 0n)) && al_bool((n <= 68719476704n))))
    );
  }

  /** FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection). */
  export function aes128EcbBlock(key: string, block: string): string {
    if (((!(al_len(key) === 16n)) || (!(al_len(block) === 16n)))) {
      throw new Error("AES-128-ECB requires 16-byte key and block");
    } else {
      return bytesAes128EcbBlock(key, block);
    }
  }

  /** AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available). */
  export function aes128GcmEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    if ((!(al_truthy(aesGcmInputsOk(key, nonce, al_len(plaintext)))))) {
      throw new Error("AES-128-GCM requires a 16-byte key and a 12-byte nonce");
    } else {
      return bytesAes128GcmSeal(key, nonce, aad, plaintext);
    }
  }

  /** AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch. */
  export function aes128GcmDecrypt(key: string, nonce: string, aad: string, ciphertextTag: string): string | null {
    const total = al_len(ciphertextTag);
    if (((total < 16n) || (!(al_truthy(aesGcmInputsOk(key, nonce, al_wrap((total - 16n)))))))) {
      return null;
    } else {
      return bytesAes128GcmOpen(key, nonce, aad, ciphertextTag);
    }
  }

  /**
   * Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
   * 33-byte (suite-tagged) keys AES-256-GCM.
   */
  // local
  function tlsAeadEncrypt(key: string, nonce: string, aad: string, plaintext: string): string {
    return tlsRecordSeal(key, nonce, aad, plaintext);
  }

  /** Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure. */
  // local
  function tlsAeadDecrypt(key: string, nonce: string, aad: string, ct: string): string | null {
    return tlsRecordOpen(key, nonce, aad, ct);
  }

  /** HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm). */
  export function hkdfExtract(salt: string, ikm: string): string {
    return hkdfExtractImpl(salt, ikm);
  }

  /** Expand up to 255 SHA-256 blocks as required by RFC 5869. */
  export function hkdfExpand(prk: string, info: string, length: bigint): string {
    return hkdfExpandImpl(prk, info, length);
  }

  /** Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding. */
  export function hkdfExpandLabel(secret: string, label: string, context: string, length: bigint): string {
    return hkdfExpandLabelImpl(secret, label, context, length);
  }

  /** Derive-Secret for TLS 1.3 key schedule. */
  export function deriveSecret(secret: string, label: string, messages: string): string {
    return deriveSecretImpl(secret, label, messages);
  }

  /** Compute the raw, 64-byte SHA-512 digest. */
  export function sha512(msg: string): string {
    return sha512Impl(msg);
  }

  /** Compute v^((p-5)/8) using 251 squares and 11 general products. */
  // local
  function edPow22523(v: Field): Field {
    return fpMul(fpSquares(head(fpChain250(v)), 2n), v);
  }

  /** Ed25519 base point in extended coordinates (x, y, z, t). */
  // local
  function edB(): readonly Field[] {
    return [edBx(), edBy(), fpSmall(1n), fpMul(edBx(), edBy())];
  }

  /** Ed25519 extended point addition. */
  // local
  function edPointAdd(p1: readonly Field[], p2: readonly Field[]): readonly Field[] {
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
    const c = fpMul(edD2(), fpMul(t1, t2));
    const zz = fpMul(z1, z2);
    const dd = fpAdd(zz, zz);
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

  /** Double an extended Edwards point (a = -1) using four squares and four products. */
  // local
  function edPointDouble(p: readonly Field[]): readonly Field[] {
    const x = nth(0n, p);
    const y = nth(1n, p);
    const z = nth(2n, p);
    const a = fpSquare(x);
    const b = fpSquare(y);
    const z2 = fpSquare(z);
    const c = fpAdd(z2, z2);
    const d = fpSub(fpSmall(0n), a);
    const e = fpSub(fpSub(fpSquare(fpAdd(x, y)), a), b);
    const g = fpAdd(d, b);
    const f = fpSub(g, c);
    const h = fpSub(d, b);
    return [fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)];
  }

  /** Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry. */
  // local
  function edTableFill(tbl: bigint[] /* len=320 */, p: readonly Field[], prev: readonly Field[], j: bigint): bigint[] /* len=320 */ {
    if ((j === 16n)) {
      return tbl;
    } else {
      const cur = ((j === 2n) ? edPointDouble(p) : edPointAdd(prev, p));
      const tbl_2: bigint[] /* len=320 */ = edTableStore(tbl, cur, al_wrap((j * 20n)));
      return edTableFill(tbl_2, p, cur, al_wrap((j + 1n)));
    }
  }

  /** Precompute [0]P..[15]P as one 320-limb table for the radix-16 fixed-window multiplication. */
  // local
  function edTable(p: readonly Field[]): bigint[] /* len=320 */ {
    const tbl: bigint[] /* len=320 */ = edTableStore(new Array(al_idx(320n)).fill(0n), edIdentity(), 0n);
    const tbl_2: bigint[] /* len=320 */ = edTableStore(tbl, p, 20n);
    return edTableFill(tbl_2, p, p, 2n);
  }

  /** Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar. */
  // local
  function edWindowLoop(scalar: string, tbl: bigint[] /* len=320 */, secret: boolean, w: bigint, acc: readonly Field[]): readonly Field[] {
    if ((w < 0n)) {
      return acc;
    } else {
      const d = ((al_at(scalar, (w >> 1n)) >> (al_wrap(((w & 1n) << 2n)) & 63n)) & 15n);
      const acc_2 = edPointDouble(edPointDouble(edPointDouble(edPointDouble(acc))));
      return edWindowLoop(scalar, tbl, secret, al_wrap((w - 1n)), edPointAdd(acc_2, edTableEntry(tbl, d, secret)));
    }
  }

  /** Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value. */
  // local
  function edScalarmult(scalar: string, tbl: bigint[] /* len=320 */, secret: boolean): readonly Field[] {
    return edWindowLoop(scalar, tbl, secret, 63n, edIdentity());
  }

  /**
   * Add a comb entry (Niels y+x, y-x, 2dxy with z = 1) to an extended point in seven products. A negative digit
   * swaps y+x with y-x and negates 2dxy under masks, so the sign never selects a branch.
   */
  // local
  function edCombMadd(p: readonly Field[], entry: [readonly Field[], bigint]): readonly Field[] {
    const n = entry[0];
    const neg = entry[1];
    const ypx = nth(0n, n);
    const ymx = nth(1n, n);
    const t2d = nth(2n, n);
    const qp = fpSelect(ypx, ymx, neg);
    const qm = fpSelect(ymx, ypx, neg);
    const qt = fpSelect(t2d, fpSub(fpSmall(0n), t2d), neg);
    const x1 = nth(0n, p);
    const y1 = nth(1n, p);
    const z1 = nth(2n, p);
    const a = fpMul(fpSub(y1, x1), qm);
    const b = fpMul(fpAdd(y1, x1), qp);
    const c = fpMul(nth(3n, p), qt);
    const dd = fpAdd(z1, z1);
    const e = fpSub(b, a);
    const f = fpSub(dd, c);
    const g = fpAdd(dd, c);
    const h = fpAdd(b, a);
    return [fpMul(e, f), fpMul(g, h), fpMul(f, g), fpMul(e, h)];
  }

  /** Add the comb entries of digits i, i+2, .. 63 (row i/2 each) to acc. */
  // local
  function edCombLoop(e: bigint[] /* len=64 */, i: bigint, acc: readonly Field[]): readonly Field[] {
    if ((i > 63n)) {
      return acc;
    } else {
      return edCombLoop(e, al_wrap((i + 2n)), edCombMadd(acc, edCombEntry((i >> 1n), al_vec_ref(e, i))));
    }
  }

  /**
   * Fixed-base [s]B for a 32-byte scalar below 2^255 from the precomputed comb: the odd digits, four doublings,
   * then the even digits (64 masked lookups and mixed additions, no secret-dependent branch or index).
   */
  // local
  function edScalarmultBase(s: string): readonly Field[] {
    const e = edCombDigits(s);
    const odd = edCombLoop(e, 1n, edIdentity());
    return edCombLoop(e, 0n, edPointDouble(edPointDouble(edPointDouble(edPointDouble(odd)))));
  }

  /**
   * The masked and direct table walks and the fixed-base comb must agree, including the all-ones digit and
   * [L]B = identity.
   */
  // local
  function edWindowSelfCheck(): boolean {
    const tbl = edTable(edB());
    const k = (bytesU64(-1n) + bytesU64(81985529216486895n) + zeroBytes(15n) + bytesByte(15n));
    const k2 = (bytesU64(-1n) + bytesU64(-1n) + bytesU64(-1n) + bytesU64(9223372036854775807n));
    const lb = decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
    const kb = edEncodePoint(edScalarmult(k, tbl, true));
    return (
      al_equal(kb, edEncodePoint(edScalarmult(k, tbl, null))) &&
      (
        al_equal(kb, edEncodePoint(edScalarmultBase(k))) &&
        (
          al_equal(edEncodePoint(edScalarmult(k2, tbl, null)), edEncodePoint(edScalarmultBase(k2))) &&
          (
            al_equal(edEncodePoint(edScalarmult(lb, tbl, true)), edEncodePoint(edIdentity())) &&
            al_equal(edEncodePoint(edScalarmultBase(lb)), edEncodePoint(edIdentity()))
          )
        )
      )
    );
  }

  /**
   * ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
   * y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
   * or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
   */
  // local
  function edDecodeSelfCheck(): boolean {
    return (
      al_bool((!(edDecodePoint((bytesByte(3n) + zeroBytes(31n))) === null))) &&
      al_bool((edDecodePoint(decimalToLe32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) === null))
    );
  }

  /** Encode Ed25519 point to 32 bytes. */
  // local
  function edEncodePoint(pt: readonly Field[]): string {
    const x = nth(0n, pt);
    const y = nth(1n, pt);
    const z = nth(2n, pt);
    const zi = fpInv(z);
    const xn = fpToBytes(fpMul(x, zi));
    const yn = fpMul(y, zi);
    const enc = fpToBytes(yn);
    return (al_sub(enc, 0n, 31n) + bytesByte((al_at(enc, 31n) | al_wrap(((al_at(xn, 0n) & 1n) << 7n)))));
  }

  /** Only public point validation uses this field equality helper. */
  // local
  function fpEq(a: Field, b: Field): boolean {
    return al_equal(fpToBytes(a), fpToBytes(b));
  }

  /** Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding. */
  // local
  /** @ensures al_truthy([field]) */
  function edDecodePoint(s: string): P {
    const rawY = (al_sub(s, 0n, 31n) + bytesByte((al_at(s, 31n) & 127n)));
    const y = fpLoad(rawY);
    const xSign = (al_at(s, 31n) & 128n);
    if ((!(al_equal(rawY, fpToBytes(y))))) {
      return null;
    } else {
      const y2 = fpMul(y, y);
      const num = fpSub(y2, fpSmall(1n));
      const den = fpAdd(fpMul(edD(), y2), fpSmall(1n));
      const v2 = fpMul(den, den);
      const v3 = fpMul(v2, den);
      const v7 = fpMul(fpMul(v3, v3), den);
      const x = fpMul(fpMul(num, v3), edPow22523(fpMul(num, v7)));
      const check = fpMul(den, fpMul(x, x));
      const x_2 = (al_truthy(fpEq(check, num)) ? x : (al_truthy(fpEq(check, fpSub(fpSmall(0n), num))) ? fpMul(x, edSqrtMinusOne()) : null));
      if ((x_2 === null)) {
        return null;
      } else if ((al_truthy(fpEq(x_2, fpSmall(0n))) && (!(xSign === 0n)))) {
        return null;
      } else {
        const x_3 = ((((al_at(fpToBytes(x_2), 0n) & 1n) === 0n) && (!(xSign === 0n))) ? fpSub(fpSmall(0n), x_2) : ((((al_at(fpToBytes(x_2), 0n) & 1n) === 1n) && (xSign === 0n)) ? fpSub(fpSmall(0n), x_2) : x_2));
        return [x_3, y, fpSmall(1n), fpMul(x_3, y)];
      }
    }
  }

  /** Compute Ed25519 public key from seed with the constant-time base-point multiplication. */
  // local
  function ed25519Pubkey(seed: string): string {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    return edEncodePoint(edScalarmultBase(a));
  }

  /** Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed. */
  export function ed25519Sign(seed: string, msg: string): string {
    if ((!(al_len(seed) === 32n))) {
      throw new Error("Ed25519 requires a 32-byte seed");
    } else {
      return edSignCore(seed, null, msg);
    }
  }

  /**
   * Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
   * (pub given), which saves one of the two secret scalar multiplications per signature. Both use one base-point
   * table and the masked fixed-window lookup, so no table read depends on a key bit; S = r + k*a mod L uses the
   * constant-time fixed-limb exp.crypto_scalar25519 arithmetic (no BigInt, no secret branches).
   */
  // local
  function edSignCore(seed: string, pub: string | null, msg: string): string {
    const expanded = edExpandSecret(seed);
    const a = head(expanded);
    const prefix = tail(expanded);
    const pub_2 = ((pub === null) ? edEncodePoint(edScalarmultBase(a)) : pub);
    const rHash = sha512((prefix + msg));
    const rSc = edHashToScalar(rHash);
    const rEnc = edEncodePoint(edScalarmultBase(rSc));
    const kHash = sha512((rEnc + pub_2 + msg));
    const k = edHashToScalar(kHash);
    const sv = edScalarMuladdCt(rSc, k, a);
    return (rEnc + sv);
  }

  /** Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding. */
  // local
  function edSmallOrder(p: readonly Field[]): boolean {
    const q = edPointDouble(p);
    const q_2 = edPointDouble(q);
    const q_3 = edPointDouble(q_2);
    return (al_truthy(fpEq(nth(0n, q_3), fpSmall(0n))) ? fpEq(nth(1n, q_3), nth(2n, q_3)) : null);
  }

  /** Compare two extended points projectively without computing two field inverses. */
  // local
  function edPointEq(a: readonly Field[], b: readonly Field[]): boolean {
    const az = nth(2n, a);
    const bz = nth(2n, b);
    return (
      al_truthy(fpEq(fpMul(nth(0n, a), bz), fpMul(nth(0n, b), az)))
        ? fpEq(fpMul(nth(1n, a), bz), fpMul(nth(1n, b), az))
        : null
    );
  }

  /** Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points. */
  export function ed25519Verify(pub: string, msg: string, sig: string): boolean {
    if (((!(al_len(pub) === 32n)) || (!(al_len(sig) === 64n)))) {
      return null;
    } else {
      const sv = al_sub(sig, 32n, 64n);
      if ((!al_truthy(edScalarLtLCt(sv)))) {
        return null;
      } else {
        const rBytes = al_sub(sig, 0n, 32n);
        const r = edDecodePoint(rBytes);
        const a = edDecodePoint(pub);
        if (((r === null) || (a === null) || al_truthy(edSmallOrder(r)) || al_truthy(edSmallOrder(a)))) {
          return null;
        } else {
          const k = edHashToScalar(sha512((rBytes + pub + msg)));
          const sb = edScalarmultBase(sv);
          const ka = edScalarmult(k, edTable(a), null);
          return edPointEq(sb, edPointAdd(r, ka));
        }
      }
    }
  }

  /** Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order). */
  export function ecdsaP256Verify(publicKey: string, msg: string, signature: string): boolean {
    return ecdsaP256VerifyImpl(publicKey, msg, signature);
  }

  /** Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range. */
  export function ecdsaP256PublicKey(privateKey: string): string | null {
    return ecdsaP256PublicKeyImpl(privateKey);
  }

  /**
   * Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
   * outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
   */
  export function ecdsaP256Sign(privateKey: string, msg: string): string | null {
    return ecdsaP256SignImpl(privateKey, msg);
  }

  /**
   * Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
   * (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
   */
  export function acrTlsParseEcKey(pem: string): [string, string] | null {
    return pemParseEcKey(pem);
  }

  /** Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt. */
  export function rsaPssSha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    return rsaPssSha256VerifyImpl(modulus, exponent, msg, signature);
  }

  /** Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block. */
  export function rsaPkcs1Sha256Verify(modulus: string, exponent: bigint, msg: string, signature: string): boolean {
    return rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature);
  }

  /** Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed). */
  /** @caps !fs-ro */
  export function acrTlsSelfSignedCert(): [string, string] {
    const seed = random32();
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

  /**
   * Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
   * single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
   * scope, and anchored wall-clock second + monotonic nanosecond base).
   */
  export interface TLSConnMeta {
    readonly updateOwed: boolean;
    readonly cipher: bigint;
    readonly alpn: string;
    readonly peerCert: string;
    readonly rbuf: string;
    readonly roff: bigint;
    readonly epoch: bigint;
    readonly lane: bigint;
    readonly resumed: boolean;
    readonly resSecret: string;
    readonly ticket: string;
    readonly ticketScope: string;
    readonly ticketEpoch: bigint;
    readonly ticketBaseNs: bigint;
  }

  /**
   * Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
   * both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
   * interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
   * The handshake reads exact records, so a fresh connection holds no read-ahead; acr-tls-read keeps what it reads
   * ahead in the metadata. lib/acr_grpc_tls.aln splits a connection only through the one-shot acr-tls-handoff and
   * carries acr-tls-read-ahead into its reader.
   */
  export interface TLSConnection {
    readonly fd: bigint;
    readonly client: boolean;
    readonly cKey: string;
    readonly cIv: string;
    readonly sKey: string;
    readonly sIv: string;
    readonly cSeq: Word64;
    readonly sSeq: Word64;
    readonly cSecret: string;
    readonly sSecret: string;
    readonly meta: TLSConnMeta;
  }

  /**
   * Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
   * server preference order, client trust anchors (non-empty requests a client certificate), whether a
   * client certificate is mandatory, optional single permitted suite, enabled key exchange groups
   * (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
   * The private constructor pre-encodes the Certificate (the only stored chain representation)
   * and ALPN messages. Callers cannot install or mutate individual cache entries.
   */
  export interface TLSServerCfg {
    readonly certMsg: string;
    readonly key: string;
    readonly keyKind: string;
    readonly alpn: readonly string[];
    readonly clientRoots: readonly X509certificate[];
    readonly requireClient: boolean;
    readonly cipherPref: bigint;
    readonly groups: readonly bigint[];
    readonly ticketKey: string;
    readonly ticketLifetime: bigint;
    readonly certRequestMsg: string;
    readonly eeCache: readonly [string, string][];
  }

  /**
   * Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
   * is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
   */
  // local
  function tlsSeal(key: string, iv: string, seq: Word64, ct: bigint, body: string): string | null {
    if (((!al_truthy(tlsSeqOk(seq))) || (al_len(body) > 16384n))) {
      return null;
    } else {
      const inner = (body + bytesByte(ct));
      const aad = tlsHeader(23n, al_wrap((al_len(inner) + 16n)));
      return (aad + tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner));
    }
  }

  /** Seal and write one handshake-epoch record. */
  // local
  /** @caps !io */
  function tlsWriteEnc(fd: bigint, key: string, iv: string, seq: Word64, ct: bigint, body: string): bigint | null {
    const rec = tlsSeal(key, iv, seq, ct, body);
    if ((rec === null)) {
      return null;
    } else {
      return acrTcpWrite(fd, rec, 10000n);
    }
  }

  /**
   * Authenticate and decode one encrypted record, including its exact wire header.
   * Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
   * tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
   */
  // local
  function tlsDecryptRecord(rec: Tlsrecord, key: string, iv: string, seq: Word64): [bigint, string] | null {
    if (((!(al_at(rec, 0n) === 23n)) || (!al_truthy(tlsSeqOk(seq))))) {
      return null;
    } else {
      const inner = tlsAeadDecrypt(key, tlsNonce(iv, seq), al_at(rec, 1n), al_at(rec, 2n));
      if (((inner === null) || (al_len(inner) > 16624n))) {
        return null;
      } else {
        return tlsStripInner(inner, al_wrap((al_len(inner) - 1n)));
      }
    }
  }

  /**
   * Read one handshake fragment under the current traffic keys (empty key means plaintext).
   * When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
   */
  // local
  /** @caps !io @ensures al_truthy(pair(word64, str)) */
  function tlsReadHsFragment(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, allowCcs: boolean): P {
    const rec = tlsReadRecord(fd, deadline);
    if ((rec === null)) {
      return null;
    } else if ((al_truthy(allowCcs) && al_truthy(tlsDummyCcs(rec)))) {
      return tlsReadHsFragment(fd, deadline, key, iv, seq, null);
    } else if (al_equal(key, "")) {
      if ((al_at(rec, 0n) === 22n)) {
        return cons(seq, al_at(rec, 2n));
      } else {
        return null;
      }
    } else {
      const dec = tlsDecryptRecord(rec, key, iv, seq);
      if (((!(dec === null)) && (head(dec) === 22n))) {
        return cons(tlsSeqNext(seq), tail(dec));
      } else {
        return null;
      }
    }
  }

  /**
   * Gather a known-length handshake body, copying all fragments only once at completion.
   * Disallows interleaved CCS records mid-message.
   */
  // local
  /** @caps !io */
  function tlsGatherHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, want: bigint, acc: readonly string[]): Tlshandshake | null {
    const part = tlsReadHsFragment(fd, deadline, key, iv, seq, null);
    if ((part === null)) {
      return null;
    } else {
      const seq_2 = head(part);
      const body = tail(part);
      const n = al_len(body);
      if ((n < want)) {
        return tlsGatherHs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc));
      } else {
        return [bytesConcat(reverse(cons(al_sub(body, 0n, want), acc))), al_sub(body, want, n), seq_2];
      }
    }
  }

  /**
   * Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
   * Only allows a single dummy CCS before the first byte of the expected message.
   */
  // local
  /** @caps !io */
  function tlsReadHs(fd: bigint, deadline: bigint, key: string, iv: string, seq: Word64, buf: string, expectedType: bigint, allowCcs: boolean): Tlshandshake | null {
    const n = al_len(buf);
    if (((n > 0n) && (!(al_truthy(tlsHsTypeOk(al_at(buf, 0n), expectedType)))))) {
      return null;
    } else if ((n < 4n)) {
      const part = tlsReadHsFragment(fd, deadline, key, iv, seq, (al_truthy(allowCcs) ? al_bool((n === 0n)) : null));
      if ((part === null)) {
        return null;
      } else {
        return tlsReadHs(fd, deadline, key, iv, head(part), (buf + tail(part)), expectedType, null);
      }
    } else {
      const end = al_wrap((4n + u24BeAt(buf, 1n)));
      if ((end > 262144n)) {
        return null;
      } else if ((n >= end)) {
        return [al_sub(buf, 0n, end), al_sub(buf, end, n), seq];
      } else {
        return tlsGatherHs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf]);
      }
    }
  }

  /** Send a handshake message in one or more encrypted TLS records, returning the next sequence. */
  // local
  /** @caps !io */
  function tlsWriteHs(fd: bigint, key: string, iv: string, seq: Word64, msg: string, off: bigint): Word64 | null {
    if ((off === al_len(msg))) {
      return seq;
    } else {
      const end = tlsChunkEnd(msg, off);
      if ((tlsWriteEnc(fd, key, iv, seq, 22n, al_sub(msg, off, end)) === null)) {
        return null;
      } else {
        return tlsWriteHs(fd, key, iv, tlsSeqNext(seq), msg, end);
      }
    }
  }

  /**
   * Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
   * Start before transcript end so nil means sealing failed, never an empty flight.
   */
  // local
  function tlsSealHsChunks(key: string, iv: string, seq: Word64, tr: string, off: bigint, acc: readonly string[]): readonly string[] {
    const end = tlsChunkEnd(tr, off);
    const rec = tlsSeal(key, iv, seq, 22n, al_sub(tr, off, end));
    if ((rec === null)) {
      return null;
    } else if ((end === al_len(tr))) {
      return cons(rec, acc);
    } else {
      return tlsSealHsChunks(key, iv, tlsSeqNext(seq), tr, end, cons(rec, acc));
    }
  }

  /**
   * RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
   * Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
   * Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
   */
  // local
  function tlsSealServerFlight(hk: ReadonlyMap<string, string>, tr: string, start: bigint): string | null {
    if ((start >= al_len(tr))) {
      return null;
    } else {
      const rev = tlsSealHsChunks((hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), tlsSeqZero(), tr, start, null);
      if ((rev === null)) {
        return null;
      } else if ((tail(rev) === null)) {
        return head(rev);
      } else {
        return bytesConcat(reverse(rev));
      }
    }
  }

  /**
   * Send preframed handshake bytes within the remaining deadline (10 s if none is set).
   * A short write must abort; resending an already transmitted prefix corrupts the stream.
   */
  // local
  /** @caps !io */
  function tlsWriteServerFlight(fd: bigint, deadline: bigint, wire: string): boolean {
    const left = tlsMsLeft(deadline);
    return (
      al_bool((!(left === 0n))) &&
      al_equal(acrTcpWriteOpt(fd, wire, ((left < 0n) ? 10000n : left)), al_len(wire))
    );
  }

  /** Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write. */
  // local
  /** @caps !io */
  function tlsWriteServerPlain(fd: bigint, deadline: bigint, hello: string, sendCcs: boolean): boolean {
    const sh = tlsPlainRecord(22n, hello);
    return (
      (!(sh === null))
        ? tlsWriteServerFlight(fd, deadline, (al_truthy(sendCcs) ? (sh + tlsHeader(20n, 1n) + bytesByte(1n)) : sh))
        : null
    );
  }

  /** Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes. */
  // local
  function tlsSharedSecret(priv: string, peer: string): string | null {
    const shared = x25519Scalarmult(priv, peer);
    if (al_truthy(bytesCtEq(shared, zeroKey()))) {
      return null;
    } else {
      return shared;
    }
  }

  /** Check coalescing across a record boundary: exclude the prefix and use consecutive nonces. */
  // local
  function tlsServerFlightSelfCheck(): boolean {
    const key = zeroKey();
    const iv = zeroBytes(12n);
    const hk = new Map<any, any>([[sym("s-key"), key], [sym("s-iv"), iv]]);
    const first = zeroBytes(16384n);
    const tr = ("prefix" + first + "end");
    const wire = tlsSealServerFlight(hk, tr, 6n);
    const split = 16406n;
    const seq = tlsSeqZero();
    return (
      al_bool((tlsPlainRecord(22n, "") === null)) &&
      (
        al_bool((tlsPlainRecord(22n, (first + "x")) === null)) &&
        (
          al_equal(tlsPlainRecord(22n, first), (tlsHeader(22n, 16384n) + first)) &&
          (
            al_bool((tlsSealServerFlight(hk, tr, al_len(tr)) === null)) &&
            (
              al_bool((!(wire === null))) &&
              (
                al_bool((al_len(wire) === al_wrap((split + 25n)))) &&
                (
                  al_equal(tlsDecryptRecord([23n, al_sub(wire, 0n, 5n), al_sub(wire, 5n, split)], key, iv, seq), cons(22n, first)) &&
                  al_equal(tlsDecryptRecord([23n, al_sub(wire, split, al_wrap((split + 5n))), al_sub(wire, al_wrap((split + 5n)), al_len(wire))], key, iv, tlsSeqNext(seq)), cons(22n, "end"))
                )
              )
            )
          )
        )
      )
    );
  }

  /**
   * Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
   * Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
   * post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
   * X.509 extension DER, identity matching and the certificate validity window.
   */
  export function acrTlsSelfCheck(): boolean {
    const last = makeWord64(4294967295n, 4294967294n);
    const spent = tlsSeqNext(last);
    const carry = tlsSeqNext(makeWord64(0n, 4294967295n));
    const pad = (bytesByte(0n) + "abc" + bytesByte(23n) + zeroBytes(5n));
    const inner = tlsStripInner(pad, al_wrap((al_len(pad) - 1n)));
    const full = tlsStripInner((zeroBytes(16384n) + bytesByte(23n) + zeroBytes(239n)), 16623n);
    const priv = ("abcd" + zeroBytes(28n));
    return (
      al_truthy(tlsRecordHeaderOk(tlsHeader(22n, 16384n)))
        ? (
          (!(al_truthy(tlsRecordHeaderOk(tlsHeader(22n, 16385n)))))
            ? (
              al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16640n)))
                ? (
                  (!(al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16641n)))))
                    ? (
                      (!(al_truthy(tlsRecordHeaderOk(tlsHeader(23n, 16n)))))
                        ? (
                          al_truthy(tlsSeqOk(last))
                            ? (
                              (!al_truthy(tlsSeqOk(spent)))
                                ? (
                                  al_equal(word64Be(carry), (bytesU32Be(1n) + bytesU32Be(0n)))
                                    ? (
                                      (!(inner === null))
                                        ? (
                                          (head(inner) === 23n)
                                            ? (
                                              al_equal(tail(inner), (bytesByte(0n) + "abc"))
                                                ? (
                                                  (tlsStripInner(zeroBytes(16n), 15n) === null)
                                                    ? (
                                                      (tlsStripInner(bytesByte(20n), 0n) === null)
                                                        ? (
                                                          (!(full === null))
                                                            ? (
                                                              (head(full) === 23n)
                                                                ? (
                                                                  (al_len(tail(full)) === 16384n)
                                                                    ? (
                                                                      (tlsStripInner((zeroBytes(16385n) + bytesByte(23n)), 16385n) === null)
                                                                        ? (
                                                                          (tlsSharedSecret(priv, zeroKey()) === null)
                                                                            ? (
                                                                              (tlsSharedSecret(priv, (bytesByte(1n) + zeroBytes(31n))) === null)
                                                                                ? (
                                                                                  al_equal(tlsHrrRandom(), sha256("HelloRetryRequest"))
                                                                                    ? (
                                                                                      al_truthy(edWindowSelfCheck())
                                                                                        ? (
                                                                                          al_truthy(edDecodeSelfCheck())
                                                                                            ? (
                                                                                              al_truthy(tlsPostHsSelfCheck())
                                                                                                ? (
                                                                                                  al_truthy(httpsSelfCheck())
                                                                                                    ? (
                                                                                                      al_truthy(tlsCertMsgSelfCheck())
                                                                                                        ? (
                                                                                                          al_truthy(tlsAesAlpnSelfCheck())
                                                                                                            ? (
                                                                                                              al_truthy(x509SelfCheck())
                                                                                                                ? (
                                                                                                                  al_truthy(tlsKexSelfCheck())
                                                                                                                    ? (
                                                                                                                      al_truthy(tlsLimitSelfCheck())
                                                                                                                        ? (al_truthy(tlsServerFlightSelfCheck()) ? tlsPqcSelfCheck() : null)
                                                                                                                        : null
                                                                                                                    )
                                                                                                                    : null
                                                                                                                )
                                                                                                                : null
                                                                                                            )
                                                                                                            : null
                                                                                                        )
                                                                                                        : null
                                                                                                    )
                                                                                                    : null
                                                                                                )
                                                                                                : null
                                                                                            )
                                                                                            : null
                                                                                        )
                                                                                        : null
                                                                                    )
                                                                                    : null
                                                                                )
                                                                                : null
                                                                            )
                                                                            : null
                                                                        )
                                                                        : null
                                                                    )
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules. */
  // local
  function tlsAesAlpnSelfCheck(): boolean {
    const k = zeroBytes(16n);
    const iv = zeroBytes(12n);
    const tc1 = aes128GcmEncrypt(k, iv, "", "");
    const tc2 = aes128GcmEncrypt(k, iv, "", zeroBytes(16n));
    const bad = (al_sub(tc2, 0n, 31n) + bytesByte((al_at(tc2, 31n) ^ 1n)));
    const wire = tlsAlpnWire(["h2", "http/1.1"], null);
    return (
      al_equal(tc1, beWords(1491270862n, 4202573921n, 914300247n, 2766619994n))
        ? (
          al_equal(tc2, (beWords(59300558n, 1622582162n, 4079534777n, 1907555960n) + beWords(2876131284n, 753669053n, 4114245554n, 307740127n)))
            ? (
              al_equal(aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16n))
                ? (
                  (aes128GcmDecrypt(k, iv, "", bad) === null)
                    ? (
                      (aes128GcmDecrypt(k, iv, "x", tc2) === null)
                        ? (
                          al_truthy(tlsAlpnCsvOk("", 0n))
                            ? (
                              al_truthy(tlsAlpnCsvOk("h2,http/1.1", 0n))
                                ? (
                                  (!(al_truthy(tlsAlpnCsvOk(",h2", 0n))))
                                    ? (
                                      (!(al_truthy(tlsAlpnCsvOk("h2,", 0n))))
                                        ? (
                                          (!(al_truthy(tlsAlpnCsvOk("a,,b", 0n))))
                                            ? (
                                              al_equal(tlsAlpnCsv("h2,http/1.1", 0n, null), ["h2", "http/1.1"])
                                                ? (
                                                  al_equal(tlsAlpnParse((bytesU16Be(al_len(wire)) + wire)), ["h2", "http/1.1"])
                                                    ? (
                                                      (tlsAlpnParse((bytesU16Be(3n) + bytesByte(0n) + "h2")) === null)
                                                        ? (
                                                          (tlsAlpnParse((bytesU16Be(3n) + bytesByte(3n) + "h2")) === null)
                                                            ? (
                                                              (tlsAlpnParse(bytesU16Be(0n)) === null)
                                                                ? (
                                                                  al_equal(tlsAlpnSelect(["h2", "http/1.1"], ["http/1.1", "h2"]), "h2")
                                                                    ? (al_equal(tlsAlpnSelect(["h2"], ["http/1.1"]), "") ? tlsNegotiationSelfCheck() : null)
                                                                    : null
                                                                )
                                                                : null
                                                            )
                                                            : null
                                                        )
                                                        : null
                                                    )
                                                    : null
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
   * or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
   */
  // local
  function tlsBuildCv(key: string, kind: string, th: string, client: boolean, rnd: string): string | null {
    const ctx = tlsCvContext(th, client);
    const sig = (al_eq(kind, sym("p256")) ? ecdsaP256Sign(key, ctx) : ((tlsMldsaLevel(kind) > 0n) ? tlsMldsaSign(kind, key, ctx, rnd) : ((al_len(key) === 32n) ? ed25519Sign(key, ctx) : ((al_len(key) === 64n) ? edSignCore(al_sub(key, 0n, 32n), al_sub(key, 32n, 64n), ctx) : null))));
    if ((sig === null)) {
      return null;
    } else {
      const body = (bytesU16Be(tlsKeyScheme(kind)) + bytesU16Be(al_len(sig)) + sig);
      return (bytesByte(15n) + bytesU24Be(al_len(body)) + body);
    }
  }

  /** Bind cached tickets to the endpoint, reference identity, groups, and credentials. */
  // local
  function tlsClientTicketScope(host: string, port: bigint, cfg: Tlsclientcfg): string {
    return sha256(("alien-tls13-client-scope-v1" + sha256(host) + sha256(al_str(port)) + sha256(tlsclientcfgSni(cfg)) + sha256(tlsclientcfgPin(cfg)) + sha256(tlsclientcfgCaPem(cfg)) + sha256(tlsclientcfgKey(cfg)) + sha256(tlsAlpnWire(tlsclientcfgAlpn(cfg), null)) + sha256(tlsBuildCert(tlsclientcfgCertChain(cfg))) + sha256((al_truthy(tlsclientcfgInsecure(cfg)) ? "1" : "0")) + sha256(formatSexp(tlsclientcfgGroups(cfg)))));
  }

  /**
   * Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
   * floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
   */
  // local
  function tlsAnchoredNowSec(baseSec: bigint, baseNs: bigint, nowNs: bigint): bigint {
    if ((baseSec <= 0n)) {
      return 0n;
    } else {
      const dt = al_wrap((nowNs - baseNs));
      return al_wrap((baseSec + ((dt < 0n) ? 0n : al_wrap(al_div(dt, 1000000000n)))));
    }
  }

  /** Install the wall-clock anchor once, leaving application reads in the !io capability. */
  // local
  function tlsClientInstallTicketContext(c: TLSConnection, scope: string, baseSec: bigint, baseNs: bigint): TLSConnection {
    const m1 = tlsconnmetaWithTicketScope(tlsconnectionMeta(c), scope);
    const m2 = tlsconnmetaWithTicketEpoch(m1, baseSec);
    return tlsconnectionWithMeta(c, tlsconnmetaWithTicketBaseNs(m2, baseNs));
  }

  /** One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails. */
  // local
  function tlsClientShares(groups: readonly bigint[], priv: string, kseed: string, acc: readonly [bigint, string][]): readonly [bigint, string][] | null {
    if ((groups === null)) {
      return reverse(acc);
    } else {
      const share = ((head(groups) === tlsGroupHybrid()) ? tlsKemClientShare(kseed, priv) : x25519Base(priv));
      if ((share === null)) {
        return null;
      } else {
        return tlsClientShares(tail(groups), priv, kseed, cons(cons(head(groups), share), acc));
      }
    }
  }

  /** Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct). */
  // local
  function tlsClientShared(group: bigint, priv: string, kseed: string, share: string): string | null {
    if ((group === tlsGroupHybrid())) {
      return tlsKemClientDecaps(kseed, priv, share);
    } else {
      return tlsSharedSecret(priv, share);
    }
  }

  /**
   * Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
   * Fails closed before connecting unless tls-client-trust-ok holds.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectPskImpl(host: string, port: bigint, cfg: Tlsclientcfg, timeoutMs: bigint, tkt: Tlsclientticket | null, scope: string, baseSec: bigint, baseNs: bigint, eseed: string): TLSConnection | null {
    if ((!al_truthy(tlsClientTrustOk(cfg)))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const fd = acrTcpConnect(host, port, timeoutMs);
      if ((fd === null)) {
        return null;
      } else {
        const rnd = tlsRandSet(eseed);
        const priv = al_at(rnd, 0n);
        const kseed = al_at(rnd, 2n);
        const shares = tlsClientShares(tlsclientcfgGroups(cfg), priv, kseed, null);
        const ch0 = (
          (shares === null)
            ? ""
            : tlsBuildClientHello(
              al_at(rnd, 1n),
              shares,
              tlsclientcfgSni(cfg),
              tlsclientcfgCiphers(cfg),
              tlsclientcfgAlpn(cfg)
            )
        );
        const now = tlsAnchoredNowSec(baseSec, baseNs, sysTimeNs());
        const ch = (
          ((!(shares === null)) &&
            (!(tkt === null)) &&
            (now > 0n) &&
            al_truthy(tlsPskClientFreshP(tkt, now)) &&
            al_truthy(i64Member(tlsclientticketCipher(tkt), tlsclientcfgCiphers(cfg))))
            ? tlsPskAppendChExt(ch0, tkt, now, "")
            : ch0
        );
        const useTkt = al_bool((al_len(ch) > al_len(ch0)));
        const wr = ((shares === null) ? null : tlsWriteRecord(fd, 22n, ch));
        const rec = ((wr === null) ? null : tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2n, null));
        if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
          return tlsAbort(fd);
        } else {
          const sh = al_at(rec, 0n);
          const parsed = tlsParseServerHelloPsk(sh, tlsclientcfgCiphers(cfg), tlsclientcfgGroups(cfg), useTkt);
          const shared = ((parsed === null) ? null : tlsClientShared(al_at(parsed, 1n), priv, kseed, al_at(parsed, 2n)));
          if (((parsed === null) || (shared === null))) {
            return tlsAbort(fd);
          } else {
            const cipher = al_at(parsed, 0n);
            const resumed = (al_truthy(al_at(parsed, 3n)) ? al_bool((!(tkt === null))) : null);
            const tktCipher = ((tkt === null) ? 0n : tlsclientticketCipher(tkt));
            const tktPsk = ((tkt === null) ? "" : tlsclientticketPsk(tkt));
            const tktPeer = ((tkt === null) ? "" : tlsclientticketPeerCert(tkt));
            const tktAlpn = ((tkt === null) ? "" : tlsclientticketAlpn(tkt));
            if ((al_truthy(resumed) && (!(cipher === tktCipher)))) {
              return tlsAbort(fd);
            } else {
              const tr = (ch + sh);
              const psk = (al_truthy(resumed) ? tktPsk : "");
              const hk = tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher);
              const peer0 = (al_truthy(resumed) ? tktPeer : "");
              const conn = tlsClientProcessHs(fd, hk, tr, cfg, deadline, cipher, resumed, peer0, tktAlpn);
              if ((conn === null)) {
                return null;
              } else {
                return tlsClientInstallTicketContext(conn, scope, baseSec, baseNs);
              }
            }
          }
        }
      }
    }
  }

  /** Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsConnectImpl(host: string, port: bigint, cfg: Tlsclientcfg, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectPskImpl(host, port, cfg, timeoutMs, null, "", 0n, 0n, "");
  }

  /**
   * Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
   * Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectPinned(host: string, port: bigint, expectedPub: string, timeoutMs: bigint): TLSConnection | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return tlsConnectImpl(host, port, tlsClientCfg(host, expectedPub, "", null), timeoutMs);
    }
  }

  /**
   * Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
   * identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnect(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    if ((!al_truthy(httpsWireAtomP(host)))) {
      return null;
    } else {
      return tlsConnectImpl(host, port, tlsClientCfg(host, "", tlsSystemCaPem(), true), timeoutMs);
    }
  }

  /**
   * Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
   * presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectInsecure(host: string, port: bigint, timeoutMs: bigint): TLSConnection | null {
    return tlsConnectImpl(host, port, tlsclientcfgWithInsecure(tlsClientCfg(host, "", "", null), true), timeoutMs);
  }

  /**
   * Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
   * Always fails closed when the CA bundle is empty or contains no usable trust anchors.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectCa(host: string, port: bigint, sni: string, caPemOrPath: string): TLSConnection | null {
    if ((!al_truthy(httpsWireAtomP(sni)))) {
      return null;
    } else {
      const pem = x509LoadCaArgument(caPemOrPath);
      return tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), 15000n);
    }
  }

  /**
   * Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
   * and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
   * ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
   * default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
   * 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
   * 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
   * Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsConnectOpts(host: string, port: bigint, sni: string, opts: ReadonlyMap<string, string>): TLSConnection | null {
    const caArg = al_map_get_or(opts, sym("ca-pem"), "");
    const pin = al_map_get_or(opts, sym("pin"), "");
    const alpnS = al_map_get_or(opts, sym("alpn"), "");
    const suites = tlsClientSuites(al_map_get_or(opts, sym("cipher-pref"), ""));
    const groups = tlsGroupsOpt(al_map_get_or(opts, sym("groups"), ""), tlsClientGroupsDefault());
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 15000n);
    const verifyOpt = al_map_get_or(opts, sym("insecure-skip-verify"), "false");
    const insecure = al_equal(verifyOpt, "true");
    const ident = tlsClientIdentity(opts);
    const idName = ((!(al_equal(sni, ""))) ? sni : (al_truthy(httpsWireAtomP(host)) ? host : ""));
    if (((suites === null) ||
      (groups === null) ||
      (ident === null) ||
      (timeout < 0n) ||
      (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
      (!(al_equal(pin, "") || (al_len(pin) === 32n))) ||
      (!(al_truthy(member(al_len(al_map_get_or(opts, sym("ephemeral-seed"), "")), [0n, 32n])))) ||
      (!(al_truthy(insecure) || al_equal(verifyOpt, "false"))) ||
      (al_equal(caArg, "") && al_equal(pin, "") && (!al_truthy(insecure))) ||
      ((!(al_equal(caArg, ""))) && (!al_truthy(httpsWireAtomP(idName)))))) {
      return null;
    } else {
      const pem = (al_equal(caArg, "") ? "" : x509LoadCaArgument(caArg));
      const hasId = al_bool((!(al_eq(head(head(ident)), sym("none")))));
      const tktRaw = al_map_get_or(opts, sym("session-ticket"), "");
      const cfg = makeTlsclientcfg(
        idName,
        pin,
        pem,
        al_bool((!(al_equal(caArg, "")))),
        suites,
        tlsAlpnCsv(alpnS, 0n, null),
        (al_truthy(hasId) ? tail(ident) : null),
        (al_truthy(hasId) ? tail(head(ident)) : ""),
        (al_truthy(hasId) ? head(head(ident)) : sym("none")),
        groups,
        insecure
      );
      const scope = tlsClientTicketScope(host, port, cfg);
      const now = x509NowSeconds();
      const baseNs = sysTimeNs();
      const baseSec = ((now > 0n) ? now : 0n);
      const tkt = (
        ((baseSec > 0n) &&
          (al_len(tktRaw) > 32n) &&
          al_truthy(bytesCtEq(al_sub(tktRaw, 0n, 32n), scope)))
          ? tlsPskDecodeClientTicket(al_sub(tktRaw, 32n, al_len(tktRaw)), baseSec)
          : null
      );
      return tlsConnectPskImpl(host, port, cfg, timeout, tkt, scope, baseSec, baseNs, al_map_get_or(opts, sym("ephemeral-seed"), ""));
    }
  }

  /** Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil). */
  export function acrTlsCertPubkey(certDer: string): string | null {
    return x509CertPubkey(certDer);
  }

  /** Verify one certificate signature with the issuer public key. */
  // local
  function x509VerifySignature(cert: X509certificate, issuer: X509certificate): boolean {
    const key = x509certificatePublicKey(issuer);
    const kind = x509certificateSigAlg(cert);
    const msg = x509certificateTbs(cert);
    const sig = x509certificateSignature(cert);
    if ((al_eq(kind, sym("ed25519")) && al_eq(x509publickeyKind(key), sym("ed25519")))) {
      return ed25519Verify(x509publickeyKey(key), msg, sig);
    } else if ((al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickeyKind(key), sym("p256")))) {
      return ecdsaP256Verify(x509publickeyKey(key), msg, sig);
    } else if ((al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
      return rsaPkcs1Sha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
    } else if ((al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickeyKind(key), sym("rsa")))) {
      return rsaPssSha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig);
    } else if (((tlsMldsaLevel(kind) > 0n) && al_eq(x509publickeyKind(key), kind))) {
      return tlsMldsaVerify(kind, x509publickeyKey(key), msg, sig);
    } else {
      return null;
    }
  }

  /**
   * Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
   * enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
   */
  // local
  function x509TryRoots(cert: X509certificate, roots: readonly X509certificate[], now: bigint, caBelow: bigint, clientAuth: boolean, budget: bigint): X509pathres {
    if ((roots === null)) {
      return makeX509pathres(null, budget);
    } else if ((budget <= 0n)) {
      return makeX509pathres(null, 0n);
    } else if (((!(al_truthy(x509EkuPermits(head(roots), clientAuth)))) ||
      (!(al_truthy(x509IssuerEligible(cert, head(roots), now, caBelow)))))) {
      return x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, budget);
    } else if (al_truthy(x509VerifySignature(cert, head(roots)))) {
      return makeX509pathres(true, al_wrap((budget - 1n)));
    } else {
      return x509TryRoots(cert, tail(roots), now, caBelow, clientAuth, al_wrap((budget - 1n)));
    }
  }

  /**
   * Try every matching intermediate candidate in cands and continue path building toward roots; each
   * intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
   * from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
   * is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
   * rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
   * or renewed intermediate sharing a subject and key with a rejected one is still tried.
   */
  // local
  function x509TryIntermediates(cert: X509certificate, cands: readonly X509certificate[], allInter: readonly X509certificate[], roots: readonly X509certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509pathres {
    if ((cands === null)) {
      return makeX509pathres(null, budget);
    } else if ((budget <= 0n)) {
      return makeX509pathres(null, 0n);
    } else {
      const cand = head(cands);
      if (((!(al_truthy(x509EkuPermits(cand, clientAuth)))) ||
        (!(al_truthy(x509IssuerEligible(cert, cand, now, caBelow)))))) {
        return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, budget);
      } else if ((!(al_truthy(x509VerifySignature(cert, cand))))) {
        return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, al_wrap((budget - 1n)));
      } else {
        const deeper = x509ValidatePathLoop(cand, x509Without(allInter, cand, null), roots, now, al_wrap((caBelow + 1n)), al_wrap((depth + 1n)), clientAuth, al_wrap((budget - 1n)));
        if (al_truthy(x509pathresOk(deeper))) {
          return deeper;
        } else {
          return x509TryIntermediates(cert, tail(cands), allInter, roots, now, caBelow, depth, clientAuth, x509pathresBudget(deeper));
        }
      }
    }
  }

  /**
   * Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
   * constraints, bounded by the depth limit and the shared signature-verification budget.
   */
  // local
  function x509ValidatePathLoop(cert: X509certificate, intermediates: readonly X509certificate[], roots: readonly X509certificate[], now: bigint, caBelow: bigint, depth: bigint, clientAuth: boolean, budget: bigint): X509pathres {
    if (((depth > 16n) || (budget <= 0n))) {
      return makeX509pathres(null, ((budget <= 0n) ? 0n : budget));
    } else {
      const r = x509TryRoots(cert, roots, now, caBelow, clientAuth, budget);
      if (al_truthy(x509pathresOk(r))) {
        return r;
      } else {
        return x509TryIntermediates(cert, intermediates, intermediates, roots, now, caBelow, depth, clientAuth, x509pathresBudget(r));
      }
    }
  }

  /**
   * Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
   * spending at most x509-max-sig-checks signature verifications on the whole search.
   */
  // local
  function x509ValidateChain(chain: readonly X509certificate[], roots: readonly X509certificate[], hostname: string, now: bigint): boolean {
    return (
      (!(chain === null))
        ? (
          (!(roots === null))
            ? (
              (now >= 0n)
                ? (
                  (al_len(chain) <= tlsMaxPeerChain())
                    ? (() => {
                      const leaf = head(chain);
                      return (
                        al_truthy(x509TimeValid(leaf, now))
                          ? (
                            al_truthy(x509LeafUsageOk(leaf, null))
                              ? (
                                al_truthy(x509certificateSanPresent(leaf))
                                  ? (
                                    al_truthy(x509EndpointMatch(
                                      hostname,
                                      x509certificateSanDnsNames(leaf),
                                      x509certificateSanIpNames(leaf),
                                      "",
                                      true
                                    ))
                                      ? x509pathresOk(x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, null, x509MaxSigChecks()))
                                      : null
                                  )
                                  : null
                              )
                              : null
                          )
                          : null
                      );
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
   * and a path to one client trust anchor whose intermediates also permit clientAuth.
   */
  // local
  function x509ValidateClientChain(chain: readonly X509certificate[], roots: readonly X509certificate[], now: bigint): boolean {
    return (
      (!(chain === null))
        ? (
          (!(roots === null))
            ? (
              (now >= 0n)
                ? (
                  (al_len(chain) <= tlsMaxPeerChain())
                    ? (() => {
                      const leaf = head(chain);
                      return (
                        al_truthy(x509TimeValid(leaf, now))
                          ? (
                            al_truthy(x509LeafUsageOk(leaf, true))
                              ? x509pathresOk(x509ValidatePathLoop(leaf, tail(chain), roots, now, 0n, 0n, true, x509MaxSigChecks()))
                              : null
                          )
                          : null
                      );
                    })()
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /**
   * Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
   * the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
   * the certificate's parameter set exactly.
   */
  // local
  function tlsVerifyCv(msg: string, certPub: X509publickey, transcript: string, client: boolean, cipher: bigint): boolean {
    if ((al_len(msg) < 8n)) {
      return null;
    } else {
      const scheme = u16BeAt(msg, 4n);
      const sigLen = u16BeAt(msg, 6n);
      if ((!(al_len(msg) === al_wrap((8n + sigLen))))) {
        return null;
      } else {
        const sig = al_sub(msg, 8n, al_wrap((8n + sigLen)));
        const ctx = tlsCvContext(tlsTh(cipher, transcript), client);
        const mk = tlsMldsaSchemeKind(scheme);
        if ((!(al_eq(mk, sym("none"))))) {
          return (
            al_eq(x509publickeyKind(certPub), mk)
              ? tlsMldsaVerify(mk, x509publickeyKey(certPub), ctx, sig)
              : null
          );
        } else if (((scheme === 2055n) && al_eq(x509publickeyKind(certPub), sym("ed25519")) && (sigLen === 64n))) {
          return ed25519Verify(x509publickeyKey(certPub), ctx, sig);
        } else if (((scheme === 1027n) && al_eq(x509publickeyKind(certPub), sym("p256")))) {
          return ecdsaP256Verify(x509publickeyKey(certPub), ctx, sig);
        } else if (((scheme === 2052n) && al_eq(x509publickeyKind(certPub), sym("rsa")))) {
          return rsaPssSha256Verify(x509publickeyKey(certPub), x509publickeyExponent(certPub), ctx, sig);
        } else {
          return null;
        }
      }
    }
  }

  /**
   * Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
   * in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
   * Each complete message is hashed once, regardless of where records split or coalesce it.
   * Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
   * alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
   * and peer the server leaf DER.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientFlight(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: Tlsclientcfg, deadline: bigint, expected: bigint, seq: Word64, buf: string, pub: X509publickey, cipher: bigint, alpn: string, creq: string, peer: string, resumed: boolean): TLSConnection | null {
    const allowCcs = (
      al_bool((expected === 8n)) &&
      (al_bool((word64Hi(seq) === 0n)) && (al_bool((word64Lo(seq) === 0n)) && al_equal(buf, "")))
    );
    const part = tlsReadHs(fd, deadline, (hk.get(sym("s-key")) ?? null), (hk.get(sym("s-iv")) ?? null), seq, buf, expected, allowCcs);
    if ((part === null)) {
      return tlsAbort(fd);
    } else {
      const msg = al_at(part, 0n);
      const rest = al_at(part, 1n);
      const next = al_at(part, 2n);
      if ((expected === 8n)) {
        const ext = tlsExtAt(msg, 4n);
        const sel = ((ext === null) ? null : tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)));
        if (((sel === null) || (al_truthy(resumed) && (!(al_equal(sel, alpn)))))) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, (al_truthy(resumed) ? 20n : 1311n), next, rest, pub, cipher, sel, creq, peer, resumed);
        }
      } else if ((al_at(msg, 0n) === 13n)) {
        const algs = tlsParseCertRequest(msg);
        if ((algs === null)) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 11n, next, rest, pub, cipher, alpn, algs, peer, resumed);
        }
      } else if ((al_at(msg, 0n) === 11n)) {
        const requireCa = tlsclientcfgRequireCa(cfg);
        const pin = tlsclientcfgPin(cfg);
        const ders0 = tlsExtractCertChain(msg);
        const ders = (((ders0 === null) || (al_len(ders0) > tlsMaxPeerChain())) ? null : ders0);
        const edKey = ((ders === null) ? null : tlsExtractCertEd25519Pub(head(ders)));
        const fastKey = ((edKey === null) ? null : makeX509publickey(sym("ed25519"), edKey, 0n));
        const chain = (
          (al_truthy(requireCa) || (fastKey === null))
            ? ((ders === null) ? null : x509ParseList(ders, null))
            : null
        );
        const leaf = ((chain === null) ? null : head(chain));
        const key = ((fastKey === null) ? ((leaf === null) ? null : x509certificatePublicKey(leaf)) : fastKey);
        const roots = ((!al_truthy(requireCa)) ? null : x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), null));
        const trusted = (
          (!al_truthy(requireCa))
            ? true
            : (
              (!(roots === null))
                ? x509ValidateChain(chain, roots, tlsclientcfgSni(cfg), x509NowSeconds())
                : null
            )
        );
        const pinned = (
          al_equal(pin, "")
            ? true
            : (
              (!(key === null))
                ? (al_eq(x509publickeyKind(key), sym("ed25519")) ? bytesCtEq(x509publickeyKey(key), pin) : null)
                : null
            )
        );
        if (((key === null) || (!al_truthy(trusted)) || (!al_truthy(pinned)))) {
          return tlsAbort(fd);
        } else {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 15n, next, rest, key, cipher, alpn, creq, head(ders), resumed);
        }
      } else if ((expected === 15n)) {
        if (al_truthy(tlsVerifyCv(msg, pub, tr, null, cipher))) {
          return tlsClientFlight(fd, hk, (tr + msg), cfg, deadline, 20n, next, rest, pub, cipher, alpn, creq, peer, resumed);
        } else {
          return tlsAbort(fd);
        }
      } else if ((expected === 20n)) {
        if ((al_equal(rest, "") &&
          al_truthy(tlsFinishedOk(msg, (hk.get(sym("s-hs")) ?? null), tlsTh(cipher, tr))))) {
          return tlsClientSendFinished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer, resumed);
        } else {
          return tlsAbort(fd);
        }
      } else {
        return tlsAbort(fd);
      }
    }
  }

  /** Start the authenticated server flight with EncryptedExtensions, before accepting any certificate. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientProcessHs(fd: bigint, hk: ReadonlyMap<string, string>, tr: string, cfg: Tlsclientcfg, deadline: bigint, cipher: bigint, resumed: boolean, peer: string, ticketAlpn: string): TLSConnection | null {
    return tlsClientFlight(fd, hk, tr, cfg, deadline, 8n, tlsSeqZero(), "", makeX509publickey(sym("none"), "", 0n), cipher, ticketAlpn, "", peer, resumed);
  }

  /** Install application traffic keys and secrets only after the expected Finished is verified. */
  // local
  function tlsAppConnection(fd: bigint, ak: ReadonlyMap<string, string>, client: boolean, cipher: bigint, alpn: string, peer: string, resumed: boolean, resSecret: string): TLSConnection {
    return makeTlsconnection(
      fd,
      client,
      (ak.get(sym("c-key")) ?? null),
      (ak.get(sym("c-iv")) ?? null),
      (ak.get(sym("s-key")) ?? null),
      (ak.get(sym("s-iv")) ?? null),
      tlsSeqZero(),
      tlsSeqZero(),
      (ak.get(sym("c-ap")) ?? null),
      (ak.get(sym("s-ap")) ?? null),
      makeTlsconnmeta(null, cipher, alpn, peer, "", 0n, 0n, 0n, resumed, resSecret, "", "", 0n, 0n)
    );
  }

  /**
   * Send the client's second flight, then install application keys derived from the transcript through
   * server Finished (tr) and resumption_master_secret through client Finished.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsClientSendFinished(fd: bigint, hk: ReadonlyMap<string, string>, cfg: Tlsclientcfg, tr: string, cipher: bigint, alpn: string, creq: string, peer: string, resumed: boolean): TLSConnection | null {
    const kind = tlsclientcfgKeyKind(cfg);
    const asked = al_bool((!(al_equal(creq, ""))));
    const useCert = (
      al_truthy(asked)
        ? ((!(tlsclientcfgCertChain(cfg) === null)) ? tlsIdOffered(creq, 2n, tlsKeyScheme(kind)) : null)
        : null
    );
    const certMsg = ((!al_truthy(asked)) ? "" : (al_truthy(useCert) ? tlsBuildCert(tlsclientcfgCertChain(cfg)) : tlsBuildCert(null)));
    const tr2 = (tr + certMsg);
    const cv = (
      al_truthy(useCert)
        ? tlsBuildCv(tlsclientcfgKey(cfg), kind, tlsTh(cipher, tr2), true, sysRandomBytes(32n))
        : ""
    );
    if ((cv === null)) {
      return tlsAbort(fd);
    } else {
      const ck = (hk.get(sym("c-key")) ?? null);
      const civ = (hk.get(sym("c-iv")) ?? null);
      const fin = tlsBuildFinished((hk.get(sym("c-hs")) ?? null), tlsTh(cipher, (tr2 + cv)));
      const s1 = tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0n);
      const s2 = ((s1 === null) ? null : tlsWriteHs(fd, ck, civ, s1, cv, 0n));
      const s3 = ((s2 === null) ? null : tlsWriteHs(fd, ck, civ, s2, fin, 0n));
      if ((s3 === null)) {
        return tlsAbort(fd);
      } else {
        const hs = (hk.get(sym("hs-secret")) ?? null);
        const ak = tls13DeriveAppSecrets(hs, tlsTh(cipher, tr), cipher);
        const rms = tlsPskResumptionMaster(hs, tlsTh(cipher, ((tr2 + cv) + fin)));
        return tlsAppConnection(fd, ak, true, cipher, alpn, peer, resumed, rms);
      }
    }
  }

  /** Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order. */
  // local
  function tlsServerCfg(certDer: string, seed: string): TLSServerCfg {
    return makeTlsservercfg(
      tlsBuildCert([certDer]),
      seed,
      sym("ed25519"),
      null,
      null,
      null,
      0n,
      tlsServerGroupsDefault(),
      "",
      0n,
      "",
      tlsEeCache(null)
    );
  }

  /** Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519. */
  // local
  function tlsServerGroupsDefault(): readonly bigint[] {
    return [tlsGroupHybrid(), tlsGroupX25519()];
  }

  /**
   * Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
   * timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAccept(lfd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): TLSConnection | null {
    const fd = acrTcpAccept(lfd, timeoutMs);
    if ((fd === null)) {
      return null;
    } else {
      return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
    }
  }

  /**
   * Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
   * scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
   * 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
   * only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
   * CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
   * clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
   * order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptOpts(lfd: bigint, certDer: string, key: string, opts: ReadonlyMap<string, string>): TLSConnection | null {
    const cfg = acrTlsServerCfgOpts(certDer, key, opts);
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
    if (((cfg === null) || (timeout < 0n))) {
      return null;
    } else {
      const fd = acrTcpAccept(lfd, timeout);
      if ((fd === null)) {
        return null;
      } else {
        return tlsServerHs(fd, cfg, tlsDeadline(timeout));
      }
    }
  }

  /**
   * Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
   * client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
   * for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsServerCfgOpts(certDer: string, key: string, opts: ReadonlyMap<string, string>): TLSServerCfg | null {
    const kind = tlsKeyKindOpt(al_map_get_or(opts, sym("key-kind"), "ed25519"));
    const alpnS = al_map_get_or(opts, sym("alpn"), "");
    const caArg = al_map_get_or(opts, sym("client-ca-pem"), "");
    const roots = (al_equal(caArg, "") ? null : x509ParseRoots(acrTlsParsePem(x509LoadCaArgument(caArg)), null));
    const required = tlsOptFlag(opts, sym("require-client-cert"));
    const pref = tlsServerSuite(al_map_get_or(opts, sym("cipher-pref"), ""));
    const groups = tlsGroupsOpt(al_map_get_or(opts, sym("groups"), ""), tlsServerGroupsDefault());
    const timeout = tlsOptMs(opts, sym("timeout-ms"), 10000n);
    const tkRaw = al_map_get_or(opts, sym("ticket-key"), "");
    const tkOn = ((!(al_equal(tkRaw, ""))) ? true : tlsOptFlag(opts, sym("session-tickets")));
    const tlife = tlsOptMs(opts, sym("ticket-lifetime"), 3600n);
    if ((al_eq(kind, sym("none")) ||
      (!(al_len(key) === 32n)) ||
      (al_eq(kind, sym("p256")) && (!al_truthy(p256ScalarOk(key)))) ||
      al_equal(certDer, "") ||
      (!(al_truthy(tlsAlpnCsvOk(alpnS, 0n)))) ||
      (pref < 0n) ||
      (timeout < 0n) ||
      (groups === null) ||
      ((!(al_equal(caArg, ""))) && (roots === null)) ||
      (al_truthy(required) && (roots === null)) ||
      (al_truthy(tkOn) && ((tlife <= 0n) || (tlife > 604800n))))) {
      return null;
    } else {
      const tkey = ((!al_truthy(tkOn)) ? "" : ((!(al_equal(tkRaw, ""))) ? hmacSha256(tlsPskTicketKey32(tkRaw), ("alien-tls13-server-scope-v1" + bytesU32Be(tlife) + certDer)) : sysRandomBytes(32n)));
      const alpnList = tlsAlpnCsv(alpnS, 0n, null);
      return makeTlsservercfg(
        tlsBuildCert([certDer]),
        (al_eq(kind, sym("ed25519")) ? (key + ed25519Pubkey(key)) : key),
        kind,
        alpnList,
        roots,
        required,
        pref,
        groups,
        tkey,
        tlife,
        ((roots === null) ? "" : tlsBuildCertRequest()),
        tlsEeCache(alpnList)
      );
    }
  }

  /**
   * A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
   * acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
   */
  // local
  function tlsServerKeyOk(cfg: TLSServerCfg): boolean {
    const n = al_len(tlsservercfgKey(cfg));
    return (
      al_bool((n === 32n)) ||
      (al_bool((n === 64n)) && al_eq(tlsservercfgKeyKind(cfg), sym("ed25519")))
    );
  }

  /**
   * Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
   * accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
   * A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
   * With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
   * On failure the socket is closed and nil returned.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptFdOpts(fd: bigint, cfg: TLSServerCfg, timeoutMs: bigint): TLSConnection | null {
    return tlsServerHs(fd, cfg, tlsDeadline(timeoutMs));
  }

  /**
   * Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
   * configured one if offered), provided it offers this key's signature scheme and, when both sides list
   * ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
   */
  // local
  function tlsServerPick(hello: Tlshello, cfg: TLSServerCfg): bigint {
    const suites = al_at(hello, 2n);
    const pref = tlsservercfgCipherPref(cfg);
    const cipher = ((pref === 0n) ? head(suites) : (al_truthy(i64Member(pref, suites)) ? pref : 0n));
    const salpn = tlsservercfgAlpn(cfg);
    const calpn = al_at(hello, 3n);
    if (((cipher === 0n) ||
      (!(al_truthy(tlsIdOffered(al_at(hello, 4n), 2n, tlsKeyScheme(tlsservercfgKeyKind(cfg)))))))) {
      return 0n;
    } else if (((!(salpn === null)) && (!(calpn === null)) && al_equal(tlsAlpnSelect(salpn, calpn), ""))) {
      return 0n;
    } else {
      return cipher;
    }
  }

  /**
   * Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
   * so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
   * the socket is closed and nil returned.
   */
  /** @caps (!io !fs-ro) */
  export function acrTlsAcceptFd(fd: bigint, certDer: string, privSeed: string, timeoutMs: bigint): TLSConnection | null {
    return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs));
  }

  /**
   * Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
   * enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHs(fd: bigint, cfg: TLSServerCfg, deadline: bigint): TLSConnection | null {
    const rec = tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, null);
    if (((rec === null) ||
      (!(al_equal(al_at(rec, 1n), ""))) ||
      (al_len(tlsservercfgCertMsg(cfg)) > 262144n) ||
      (!al_truthy(tlsServerKeyOk(cfg))))) {
      return tlsAbort(fd);
    } else {
      const ch = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else {
        const cipher = tlsServerPick(hello, cfg);
        const kx = tlsGroupWithShare(hello, tlsservercfgGroups(cfg));
        const retry = ((kx === null) ? tlsGroupSupported(hello, tlsservercfgGroups(cfg)) : null);
        const rgroup = ((retry === null) ? 0n : head(retry));
        if (((cipher === 0n) || ((kx === null) && (rgroup === 0n)))) {
          return tlsAbort(fd);
        } else if ((kx === null)) {
          return tlsServerRetry(fd, cfg, deadline, ch, hello, cipher, rgroup);
        } else {
          return tlsServerHello(fd, cfg, deadline, "", ch, hello, cipher, null, kx);
        }
      }
    }
  }

  /** Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerRetry(fd: bigint, cfg: TLSServerCfg, deadline: bigint, ch1: string, hello1: Tlshello, cipher: bigint, group: bigint): TLSConnection | null {
    const sid = al_at(hello1, 1n);
    const hrr = tlsBuildHrr(sid, cipher, group);
    const sent = tlsWriteServerPlain(fd, deadline, hrr, al_bool((!(al_equal(sid, "")))));
    const rec = (al_truthy(sent) ? tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1n, true) : null);
    if (((rec === null) || (!(al_equal(al_at(rec, 1n), ""))))) {
      return tlsAbort(fd);
    } else {
      const ch2 = al_at(rec, 0n);
      const hello = tlsParseClientHello(ch2);
      if ((hello === null)) {
        return tlsAbort(fd);
      } else if ((al_equal(tlsHelloShare(hello, group), "") ||
        (!(al_equal(al_at(hello, 1n), sid))) ||
        (tlsServerPick(hello, cfg) === 0n) ||
        (!(al_truthy(i64Member(cipher, al_at(hello, 2n))))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerHello(fd, cfg, deadline, (bytesByte(254n) + bytesU24Be(tlsCipherHashLen(cipher)) + tlsTh(cipher, ch1) + hrr), ch2, hello, cipher, true, cons(group, tlsHelloShare(hello, group)));
      }
    }
  }

  /** Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share. */
  // local
  function tlsServerKex(kx: [bigint, string], priv: string, kemRnd: string): [string, string] | null {
    if ((kx[0] === tlsGroupHybrid())) {
      return tlsKemServerEncaps(kx[1], al_sub(kemRnd, 0n, 32n), priv);
    } else {
      const shared = tlsSharedSecret(priv, kx[1]);
      if ((shared === null)) {
        return null;
      } else {
        return cons(x25519Base(priv), shared);
      }
    }
  }

  /** Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder. */
  // local
  /** @caps !fs-ro @ensures al_truthy(pair(i64, tlsserverticket)) */
  function tlsServerTryPsk(cfg: TLSServerCfg, hrrPfx: string, ch: string, cipher: bigint, alpn: string): P {
    const tkey = tlsservercfgTicketKey(cfg);
    if (al_equal(tkey, "")) {
      return null;
    } else {
      const info = tlsChPskInfo(ch);
      if (((!al_truthy(head(info))) || al_equal(tail(info), ""))) {
        return null;
      } else {
        const chPsk = tlsPskParseChExt(ch, tail(info));
        if ((chPsk === null)) {
          return null;
        } else {
          return tlsPskSelectIdentity(
            chPsk,
            ch,
            hrrPfx,
            tkey,
            cipher,
            alpn,
            tlsservercfgRequireClient(cfg),
            x509NowSeconds()
          );
        }
      }
    }
  }

  /**
   * Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
   * Certificate and other static messages are cached in the profile. Nil when signing fails.
   */
  // local
  /** @caps !fs-ro */
  function tlsServerAuthTranscript(cfg: TLSServerCfg, tr: string, cipher: bigint, alpn: string, resumed: boolean): string | null {
    const ee = tlsEeCacheGet(tlsservercfgEeCache(cfg), alpn);
    if (al_truthy(resumed)) {
      return (tr + ee);
    } else {
      const tr1 = (tr + ee + tlsservercfgCertRequestMsg(cfg) + tlsservercfgCertMsg(cfg));
      const cv = tlsBuildCv(tlsservercfgKey(cfg), tlsservercfgKeyKind(cfg), tlsTh(cipher, tr1), null, sysRandomBytes(32n));
      if ((cv === null)) {
        return null;
      } else {
        return (tr1 + cv);
      }
    }
  }

  /**
   * Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
   * Write it before deriving handshake keys and signing so the client can do its key exchange in parallel.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerHello(fd: bigint, cfg: TLSServerCfg, deadline: bigint, hrrPfx: string, ch: string, hello: Tlshello, cipher: bigint, ccsSent: boolean, kx: [bigint, string]): TLSConnection | null {
    const rnd = tlsRandSet("");
    const ks = tlsServerKex(kx, al_at(rnd, 0n), al_at(rnd, 2n));
    const sid = al_at(hello, 1n);
    if ((ks === null)) {
      return tlsAbort(fd);
    } else {
      const alpn = tlsAlpnSelect(tlsservercfgAlpn(cfg), al_at(hello, 3n));
      const pskSel = tlsServerTryPsk(cfg, hrrPfx, ch, cipher, alpn);
      const pskIdx = ((pskSel === null) ? -1n : head(pskSel));
      if (((!(pskSel === null)) && (pskIdx < 0n))) {
        return tlsAbort(fd);
      } else {
        const sh = tlsBuildServerHelloPsk(al_at(rnd, 1n), kx[0], head(ks), sid, cipher, pskIdx);
        if ((!(al_truthy(tlsWriteServerPlain(fd, deadline, sh, (al_bool((!al_truthy(ccsSent))) && al_bool((!(al_equal(sid, "")))))))))) {
          return tlsAbort(fd);
        } else {
          return tlsServerEncryptedFlight(fd, cfg, deadline, (hrrPfx + ch + sh), tail(ks), cipher, alpn, pskSel);
        }
      }
    }
  }

  /**
   * Seal the full or resumed flight before the second write, then read the peer's handshake flight.
   * Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerEncryptedFlight(fd: bigint, cfg: TLSServerCfg, deadline: bigint, tr: string, shared: string, cipher: bigint, alpn: string, pskSel: [bigint, Tlsserverticket] | null): TLSConnection | null {
    const psk = ((pskSel === null) ? "" : tlsserverticketPsk(tail(pskSel)));
    const hk = tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher);
    const auth = tlsServerAuthTranscript(cfg, tr, cipher, alpn, al_bool((!(pskSel === null))));
    if ((auth === null)) {
      return tlsAbort(fd);
    } else {
      const trFin = (auth + tlsBuildFinished((hk.get(sym("s-hs")) ?? null), tlsTh(cipher, auth)));
      const wire = tlsSealServerFlight(hk, trFin, al_len(tr));
      if (((wire === null) || (!(al_truthy(tlsWriteServerFlight(fd, deadline, wire)))))) {
        return tlsAbort(fd);
      } else if ((pskSel === null)) {
        return tlsServerReadFin(fd, cfg, hk, trFin, deadline, cipher, alpn);
      } else {
        return tlsServerClientFin(fd, cfg, hk, trFin, trFin, deadline, tlsSeqZero(), "", true, cipher, alpn, tlsserverticketPeerCert(tail(pskSel)), true);
      }
    }
  }

  /**
   * Read the client's second flight. Without client authentication only Finished is expected; otherwise
   * Certificate comes first, and an empty one is accepted only when a client certificate is optional.
   * tr runs through server Finished and keys the application secrets.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerReadFin(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cipher: bigint, alpn: string): TLSConnection | null {
    if ((tlsservercfgClientRoots(cfg) === null)) {
      return tlsServerClientFin(fd, cfg, hk, tr, tr, deadline, tlsSeqZero(), "", true, cipher, alpn, "", null);
    } else {
      const cm = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), tlsSeqZero(), "", 11n, true);
      if ((cm === null)) {
        return tlsAbort(fd);
      } else if (al_truthy(tlsEmptyCertMsg(al_at(cm, 0n)))) {
        if (al_truthy(tlsservercfgRequireClient(cfg))) {
          return tlsAbort(fd);
        } else {
          return tlsServerClientFin(fd, cfg, hk, tr, (tr + al_at(cm, 0n)), deadline, al_at(cm, 2n), al_at(cm, 1n), null, cipher, alpn, "", null);
        }
      } else {
        return tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn);
      }
    }
  }

  /**
   * Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
   * CertificateVerify must sign the transcript through that Certificate with the client context.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerClientCert(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, deadline: bigint, cm: Tlshandshake, cipher: bigint, alpn: string): TLSConnection | null {
    const msg = al_at(cm, 0n);
    const ders = tlsExtractCertChain(msg);
    const chain = (((ders === null) || (al_len(ders) > tlsMaxClientChain())) ? null : x509ParseList(ders, null));
    const trusted = (
      (!(chain === null))
        ? x509ValidateClientChain(chain, tlsservercfgClientRoots(cfg), x509NowSeconds())
        : null
    );
    if ((!al_truthy(trusted))) {
      return tlsAbort(fd);
    } else {
      const tr2 = (tr + msg);
      const cv = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), al_at(cm, 2n), al_at(cm, 1n), 15n, null);
      if (((cv === null) ||
        (!(al_truthy(tlsVerifyCv(al_at(cv, 0n), x509certificatePublicKey(head(chain)), tr2, true, cipher)))))) {
        return tlsAbort(fd);
      } else {
        return tlsServerClientFin(fd, cfg, hk, tr, (tr2 + al_at(cv, 0n)), deadline, al_at(cv, 2n), al_at(cv, 1n), null, cipher, alpn, head(ders), null);
      }
    }
  }

  /** Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled. */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerEmitTicket(conn: TLSConnection, cfg: TLSServerCfg, rms: string, cipher: bigint, alpn: string, peer: string): TLSConnection | null {
    const tkey = tlsservercfgTicketKey(cfg);
    if (al_equal(tkey, "")) {
      return conn;
    } else {
      const rnd = sysRandomBytes(24n);
      const tnonce = al_sub(rnd, 0n, 8n);
      const ageAdd = bytesU32beAt(rnd, 8n);
      const nonce12 = al_sub(rnd, 12n, 24n);
      const life = tlsservercfgTicketLifetime(cfg);
      const psk = tlsPskFromNonce(rms, tnonce);
      const stkt = makeTlsserverticket(cipher, x509NowSeconds(), life, ageAdd, psk, alpn, peer);
      const blob = tlsPskSealServerTicket(tkey, nonce12, stkt);
      const nst = tlsPskBuildNst(life, ageAdd, tnonce, blob);
      const seq = tlsWriteHs(tlsconnectionFd(conn), tlsconnectionSKey(conn), tlsconnectionSIv(conn), tlsconnectionSSeq(conn), nst, 0n);
      if ((seq === null)) {
        return tlsAbort(tlsconnectionFd(conn));
      } else {
        return tlsUpdateSeq(conn, null, seq);
      }
    }
  }

  /**
   * Verify the reassembled client Finished over ftr (the transcript through the client's last message),
   * then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
   */
  // local
  /** @caps (!io !fs-ro) */
  function tlsServerClientFin(fd: bigint, cfg: TLSServerCfg, hk: ReadonlyMap<string, string>, tr: string, ftr: string, deadline: bigint, seq: Word64, buf: string, allowCcs: boolean, cipher: bigint, alpn: string, peer: string, resumed: boolean): TLSConnection | null {
    const fin = tlsReadHs(fd, deadline, (hk.get(sym("c-key")) ?? null), (hk.get(sym("c-iv")) ?? null), seq, buf, 20n, allowCcs);
    if (((fin === null) || (!(al_equal(al_at(fin, 1n), ""))))) {
      return tlsAbort(fd);
    } else {
      const finHash = tlsTh(cipher, ftr);
      if ((!(al_truthy(tlsFinishedOk(al_at(fin, 0n), (hk.get(sym("c-hs")) ?? null), finHash))))) {
        return tlsAbort(fd);
      } else {
        const hs = (hk.get(sym("hs-secret")) ?? null);
        const appHash = (al_eq(tr, ftr) ? finHash : tlsTh(cipher, tr));
        const ak = tls13DeriveAppSecrets(hs, appHash, cipher);
        const rms = tlsPskResumptionMaster(hs, tlsTh(cipher, (ftr + al_at(fin, 0n))));
        const conn = tlsAppConnection(fd, ak, null, cipher, alpn, peer, resumed, rms);
        return tlsServerEmitTicket(conn, cfg, rms, cipher, alpn, peer);
      }
    }
  }

  /** Whether this side still owes the peer its own KeyUpdate. */
  // local
  function tlsUpdateOwed(c: TLSConnection): boolean {
    return tlsconnmetaUpdateOwed(tlsconnectionMeta(c));
  }

  /** Copy the state with one direction's traffic secret, key, IV and sequence replaced. */
  // local
  function tlsSetDir(c: TLSConnection, clientDir: boolean, secret: string, key: string, iv: string, seq: Word64, owed: boolean): TLSConnection {
    return makeTlsconnection(
      tlsconnectionFd(c),
      tlsconnectionClient(c),
      (al_truthy(clientDir) ? key : tlsconnectionCKey(c)),
      (al_truthy(clientDir) ? iv : tlsconnectionCIv(c)),
      (al_truthy(clientDir) ? tlsconnectionSKey(c) : key),
      (al_truthy(clientDir) ? tlsconnectionSIv(c) : iv),
      (al_truthy(clientDir) ? seq : tlsconnectionCSeq(c)),
      (al_truthy(clientDir) ? tlsconnectionSSeq(c) : seq),
      (al_truthy(clientDir) ? secret : tlsconnectionCSecret(c)),
      (al_truthy(clientDir) ? tlsconnectionSSecret(c) : secret),
      tlsconnmetaWithUpdateOwed(tlsconnectionMeta(c), owed)
    );
  }

  /** Copy the state with one current direction's record sequence advanced. */
  // local
  function tlsUpdateSeq(c: TLSConnection, clientDir: boolean, seq: Word64): TLSConnection {
    return tlsSetDir(c, clientDir, (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)), (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c)), (al_truthy(clientDir) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, tlsUpdateOwed(c));
  }

  /**
   * RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
   * restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
   */
  // local
  function tlsRotate(c: TLSConnection, clientDir: boolean, owed: boolean): TLSConnection {
    const nx = tlsNextTraffic(
      (al_truthy(clientDir) ? tlsconnectionCSecret(c) : tlsconnectionSSecret(c)),
      (al_truthy(clientDir) ? tlsconnectionCKey(c) : tlsconnectionSKey(c))
    );
    return tlsSetDir(c, clientDir, al_at(nx, 0n), al_at(nx, 1n), al_at(nx, 2n), tlsSeqZero(), owed);
  }

  /** This endpoint's write sequence (the client direction for a client). */
  // local
  function tlsWriteSeq(c: TLSConnection): Word64 {
    if (al_truthy(tlsconnectionClient(c))) {
      return tlsconnectionCSeq(c);
    } else {
      return tlsconnectionSSeq(c);
    }
  }

  /**
   * Spend the complete original state before any key use, or the matching direction after duplex handoff.
   * No consumed epoch is rolled back, even if the operation does not return to its caller.
   */
  // local
  /** @caps !io */
  function tlsClaim(c: TLSConnection, dir: bigint, retire: boolean): TLSConnection | null {
    const m = tlsconnectionMeta(c);
    const e = tlsconnmetaEpoch(m);
    const lane = tlsconnmetaLane(m);
    const next = ((al_truthy(retire) || (e === 1152921504606846975n) || (e === -1152921504606846976n)) ? -1n : ((lane === 1n) ? al_wrap((e - 1n)) : al_wrap((e + 1n))));
    if ((((!(lane === 0n)) && (!(lane === dir))) ||
      (!(al_truthy(acrTcpOwnerCas(tlsconnectionFd(c), lane, e, next)))))) {
      return null;
    } else if (((!al_truthy(retire)) && (next === -1n))) {
      return tlsAbort(tlsconnectionFd(c));
    } else {
      return tlsconnectionWithMeta(c, tlsconnmetaWithEpoch(m, next));
    }
  }

  /** Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted). */
  // local
  function tlsSealTx(c: TLSConnection, ct: bigint, body: string): string | null {
    const client = tlsconnectionClient(c);
    const key = (al_truthy(client) ? tlsconnectionCKey(c) : tlsconnectionSKey(c));
    const seq = tlsWriteSeq(c);
    if ((tlsSeqCount(seq) >= tlsRecordLimit(al_len(key), null))) {
      return null;
    } else {
      return tlsSeal(key, (al_truthy(client) ? tlsconnectionCIv(c) : tlsconnectionSIv(c)), seq, ct, body);
    }
  }

  /** True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget. */
  // local
  function tlsTxAtLimit(c: TLSConnection): boolean {
    const key = (al_truthy(tlsconnectionClient(c)) ? tlsconnectionCKey(c) : tlsconnectionSKey(c));
    return al_bool((tlsSeqCount(tlsWriteSeq(c)) >= al_wrap((tlsRecordLimit(al_len(key), null) - 1n))));
  }

  /**
   * Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
   * returning (next state . sealed record); sending it settles any owed update.
   */
  // local
  function tlsSealKu(c: TLSConnection, request: boolean): [TLSConnection, string] | null {
    const rec = tlsSealTx(c, 22n, (bytesByte(24n) + bytesU24Be(1n) + bytesByte((al_truthy(request) ? 1n : 0n))));
    if ((rec === null)) {
      return null;
    } else {
      return cons(tlsRotate(c, tlsconnectionClient(c), null), rec);
    }
  }

  /**
   * Flush the already sealed pending batch. ACR resumes short sends from the exact offset in this string;
   * nil means the offset is no longer available to TLS and this batch must never be retried.
   */
  // local
  /** @caps !io */
  function tlsFlush(c: TLSConnection, acc: readonly string[]): boolean {
    return (
      (acc === null)
        ? true
        : (() => {
          const pending = bytesConcat(reverse(acc));
          return al_equal(acrTcpWriteOpt(tlsconnectionFd(c), pending, 10000n), al_len(pending));
        })()
    );
  }

  /**
   * Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
   * most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
   * exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
   */
  // local
  function tlsSealBatch(c: TLSConnection, data: string, off: bigint, acc: readonly string[], n: bigint): [TLSConnection, bigint, readonly string[]] | null {
    if ((n >= 4n)) {
      return [c, off, acc];
    } else if ((al_truthy(tlsUpdateOwed(c)) || ((off < al_len(data)) && al_truthy(tlsTxAtLimit(c))))) {
      const ku = tlsSealKu(c, null);
      if ((ku === null)) {
        return null;
      } else {
        return tlsSealBatch(head(ku), data, off, cons(tail(ku), acc), al_wrap((n + 1n)));
      }
    } else if ((off < al_len(data))) {
      const end = tlsChunkEnd(data, off);
      const rec = tlsSealTx(c, 23n, al_sub(data, off, end));
      if ((rec === null)) {
        return null;
      } else {
        return tlsSealBatch(tlsUpdateSeq(c, tlsconnectionClient(c), tlsSeqNext(tlsWriteSeq(c))), data, end, cons(rec, acc), al_wrap((n + 1n)));
      }
    } else {
      return [c, off, acc];
    }
  }

  /**
   * Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
   * these sequence numbers; a failed write is terminal (the socket closes), so a sealed sequence is never resealed.
   */
  // local
  /** @caps !io */
  function tlsWriteLoop(c: TLSConnection, data: string, off: bigint): TLSConnection | null {
    const b = tlsSealBatch(c, data, off, null, 0n);
    if (((b === null) || (!(al_truthy(tlsFlush(c, al_at(b, 2n))))))) {
      return tlsAbort(tlsconnectionFd(c));
    } else if ((al_at(b, 1n) >= al_len(data))) {
      return al_at(b, 0n);
    } else {
      return tlsWriteLoop(al_at(b, 0n), data, al_at(b, 1n));
    }
  }

  /**
   * Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
   * record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
   * handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
   */
  /** @caps !io */
  export function acrTlsWrite(conn: TLSConnection, data: string): TLSConnection | null {
    const c = tlsClaim(conn, 1n, null);
    if ((c === null)) {
      return null;
    } else {
      return tlsWriteLoop(c, data, 0n);
    }
  }

  /**
   * Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
   * Use only the returned state; nil as for acr-tls-write.
   */
  /** @caps !io */
  export function acrTlsKeyUpdate(conn: TLSConnection, requestPeer: boolean): TLSConnection | null {
    const c = tlsClaim(conn, 1n, null);
    if ((c === null)) {
      return null;
    } else {
      const ku = tlsSealKu(c, requestPeer);
      if (((!(ku === null)) && al_truthy(tlsFlush(c, [tail(ku)])))) {
        return head(ku);
      } else {
        return tlsAbort(tlsconnectionFd(conn));
      }
    }
  }

  /** Atomically retire both directions of the original socket owner. A stale handoff has no side effects. */
  /** @caps !io */
  export function acrTlsHandoff(conn: TLSConnection): TLSConnection | null {
    return tlsClaim(conn, 0n, true);
  }

  /**
   * Consume the original state and create write-only and read-only owners for the WSS actor pair.
   * One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
   */
  /** @caps !io */
  export function acrTlsHandoffDuplex(conn: TLSConnection): [TLSConnection, TLSConnection] | null {
    const m = tlsconnectionMeta(conn);
    if (((tlsconnmetaLane(m) === 0n) &&
      al_truthy(acrTcpOwnerCas(tlsconnectionFd(conn), 0n, tlsconnmetaEpoch(m), -2n)))) {
      return cons(
        tlsconnectionWithMeta(conn, tlsconnmetaWithEpoch(tlsconnmetaWithLane(m, 1n), -2n)),
        tlsconnectionWithMeta(
          conn,
          tlsconnmetaWithUpdateOwed(tlsconnmetaWithEpoch(tlsconnmetaWithLane(m, 2n), 0n), null)
        )
      );
    } else {
      return null;
    }
  }

  /** Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget). */
  // local
  function tlsRxBudgetOk(seq: Word64, rkey: string): boolean {
    return (
      al_truthy(tlsSeqOk(seq))
        ? al_bool((tlsSeqCount(seq) < tlsRecordLimit(al_len(rkey), true)))
        : null
    );
  }

  /**
   * One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
   * data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
   * and a receive sequence at its budget is refused.
   */
  // local
  function tlsLimitSelfCheck(): boolean {
    const k = zeroBytes(16n);
    const iv = zeroBytes(12n);
    const sec = zeroBytes(32n);
    const lim = tlsRecordLimit(16n, null);
    const seq = makeWord64(0n, al_wrap((lim - 1n)));
    const conn = makeTlsconnection(
      -1n,
      true,
      k,
      iv,
      k,
      iv,
      seq,
      tlsSeqZero(),
      sec,
      sec,
      makeTlsconnmeta(null, 4865n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
    );
    const b = tlsSealBatch(conn, "hi", 0n, null, 0n);
    const recs = ((b === null) ? null : reverse(al_at(b, 2n)));
    const ku = (
      (recs === null)
        ? null
        : tlsAeadDecrypt(k, tlsNonce(iv, seq), al_sub(head(recs), 0n, 5n), al_sub(head(recs), 5n, al_len(head(recs))))
    );
    const b2 = tlsSealBatch(tlsUpdateSeq(conn, true, makeWord64(0n, al_wrap((lim - 2n)))), "hi", 0n, null, 0n);
    const ck = zeroBytes(32n);
    const cc = makeTlsconnection(
      -1n,
      true,
      ck,
      iv,
      ck,
      iv,
      makeWord64(15n, 4294967294n),
      tlsSeqZero(),
      sec,
      sec,
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
    );
    return (
      (!(b === null))
        ? (
          (al_len(recs) === 2n)
            ? (
              al_equal(ku, (bytesByte(24n) + bytesU24Be(1n) + bytesByte(0n) + bytesByte(22n)))
                ? (
                  al_equal(tlsconnectionCSecret(al_at(b, 0n)), hkdfExpandLabel(sec, "traffic upd", "", 32n))
                    ? (
                      al_equal(word64Be(tlsconnectionCSeq(al_at(b, 0n))), word64Be(makeWord64(0n, 1n)))
                        ? (
                          (!(b2 === null))
                            ? (
                              (al_len(al_at(b2, 2n)) === 1n)
                                ? (
                                  al_truthy(tlsScrubbedP(acrTlsScrub(conn)))
                                    ? (
                                      (!al_truthy(tlsTxAtLimit(cc)))
                                        ? (
                                          al_truthy(tlsTxAtLimit(tlsUpdateSeq(cc, true, makeWord64(15n, 4294967295n))))
                                            ? (
                                              al_truthy(tlsRxBudgetOk(makeWord64(0n, al_wrap((tlsRecordLimit(16n, true) - 1n))), k))
                                                ? (
                                                  al_bool((!(al_truthy(tlsRxBudgetOk(makeWord64(0n, tlsRecordLimit(16n, true)), k))))) &&
                                                  al_bool((!(al_truthy(tlsRxBudgetOk(makeWord64(16n, 0n), ck)))))
                                                )
                                                : null
                                            )
                                            : null
                                        )
                                        : null
                                    )
                                    : null
                                )
                                : null
                            )
                            : null
                        )
                        : null
                    )
                    : null
                )
                : null
            )
            : null
        )
        : null
    );
  }

  /** Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff). */
  export function acrTlsReadAhead(conn: TLSConnection): string {
    const m = tlsconnectionMeta(conn);
    const b = tlsconnmetaRbuf(m);
    return al_sub(b, tlsconnmetaRoff(m), al_len(b));
  }

  /**
   * RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
   * receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
   */
  export function acrTlsRecordLimit(keyLen: bigint, rx: boolean): bigint {
    return tlsRecordLimit(keyLen, rx);
  }

  /** Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800). */
  // local
  function tlsPhCaptureTicket(c: TLSConnection, m: string, nowNs: bigint): TLSConnection | null {
    if ((!al_truthy(tlsTicketOk(m)))) {
      return null;
    } else {
      const life = bytesU32beAt(m, 4n);
      if ((life > tlsPskMaxLifetime())) {
        return null;
      } else {
        const meta = tlsconnectionMeta(c);
        const rms = tlsconnmetaResSecret(meta);
        const recvSec = tlsAnchoredNowSec(tlsconnmetaTicketEpoch(meta), tlsconnmetaTicketBaseNs(meta), nowNs);
        if ((al_equal(rms, "") || (recvSec <= 0n))) {
          return c;
        } else {
          const tkt = tlsPskParseNst(
            m,
            rms,
            tlsconnmetaCipher(meta),
            tlsconnmetaAlpn(meta),
            tlsconnmetaPeerCert(meta),
            recvSec
          );
          if ((tkt === null)) {
            return c;
          } else {
            return tlsconnectionWithMeta(
              c,
              tlsconnmetaWithTicket(meta, (tlsconnmetaTicketScope(meta) + tlsPskEncodeClientTicket(tkt)))
            );
          }
        }
      }
    }
  }

  /**
   * Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
   * with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
   */
  // local
  function tlsPhApply(c: TLSConnection, msgs: readonly string[], aligned: boolean, nowNs: bigint): TLSConnection | null {
    if ((msgs === null)) {
      return c;
    } else {
      const m = head(msgs);
      if ((al_at(m, 0n) === 4n)) {
        const c1 = tlsPhCaptureTicket(c, m, nowNs);
        if ((c1 === null)) {
          return null;
        } else {
          return tlsPhApply(c1, tail(msgs), aligned, nowNs);
        }
      } else if (((al_at(m, 0n) === 24n) && al_truthy(aligned) && (tail(msgs) === null) && (al_at(m, 4n) <= 1n))) {
        return tlsRotate(c, al_bool((!al_truthy(tlsconnectionClient(c)))), al_or(tlsUpdateOwed(c), () => al_bool((al_at(m, 4n) === 1n))));
      } else {
        return null;
      }
    }
  }

  /**
   * Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
   * reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
   * budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
   */
  // local
  /** @caps (!io !e) */
  function tlsReadLoop<R>(conn: TLSConnection, deadline: bigint, pend: readonly string[], have: bigint, want: bigint, budget: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    const client = tlsconnectionClient(conn);
    const seq = (al_truthy(client) ? tlsconnectionSSeq(conn) : tlsconnectionCSeq(conn));
    const rkey = (al_truthy(client) ? tlsconnectionSKey(conn) : tlsconnectionCKey(conn));
    if (((budget <= 0n) || (!(al_truthy(tlsRxBudgetOk(seq, rkey)))))) {
      return null;
    } else {
      const m = tlsconnectionMeta(conn);
      const rr = tlsBufRecord(tlsconnectionFd(conn), tlsconnmetaRbuf(m), tlsconnmetaRoff(m), deadline);
      const rec = ((rr === null) ? null : al_at(rr, 0n));
      const dec = (
        (rec === null)
          ? null
          : tlsDecryptRecord(rec, rkey, (al_truthy(client) ? tlsconnectionSIv(conn) : tlsconnectionCIv(conn)), seq)
      );
      if ((dec === null)) {
        return null;
      } else {
        const ct = head(dec);
        const body = tail(dec);
        const c1 = tlsUpdateSeq(conn, al_bool((!al_truthy(client))), tlsSeqNext(seq));
        const m1 = tlsconnmetaWithRbuf(tlsconnectionMeta(c1), ((rr === null) ? "" : al_at(rr, 1n)));
        const next = tlsconnectionWithMeta(c1, tlsconnmetaWithRoff(m1, ((rr === null) ? 0n : al_at(rr, 2n))));
        if ((ct === 22n)) {
          const sp = tlsPhSplit(body, 0n, pend, have, want, null, client);
          if ((sp === null)) {
            return null;
          } else {
            const c2 = tlsPhApply(next, al_at(sp, 0n), al_bool((al_at(sp, 2n) === 0n)), sysTimeNs());
            if ((c2 === null)) {
              return null;
            } else {
              const m2 = tlsconnectionMeta(c2);
              const signal = ((tlsconnmetaLane(m2) === 2n) ? tlsconnmetaUpdateOwed(m2) : null);
              const ready = (al_truthy(signal) ? tlsconnectionWithMeta(c2, tlsconnmetaWithUpdateOwed(m2, null)) : c2);
              if ((al_truthy(signal) && (!al_truthy(notify())))) {
                return null;
              } else {
                return tlsReadLoop(ready, deadline, al_at(sp, 1n), al_at(sp, 2n), al_at(sp, 3n), al_wrap((budget - 1n)), notify);
              }
            }
          }
        } else if ((!(have === 0n))) {
          return null;
        } else if (((ct === 23n) ||
          ((ct === 21n) && (al_len(body) === 2n) && (al_at(body, 0n) === 1n) && (al_at(body, 1n) === 0n)))) {
          return cons(next, ((ct === 23n) ? body : sym("eof")));
        } else {
          return null;
        }
      }
    }
  }

  /**
   * Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
   * timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
   * A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
   */
  // local
  /** @caps !io */
  function tlsFillLoop(fd: bigint, have: bigint, need: bigint, deadline: bigint, acc: readonly string[]): string | null {
    if ((have >= need)) {
      if ((tail(acc) === null)) {
        return head(acc);
      } else {
        return bytesConcat(reverse(acc));
      }
    } else {
      const miss = al_wrap((need - have));
      const c = acrTcpReadOpt(fd, ((miss > 4096n) ? al_wrap((miss + 4096n)) : 4096n), tlsMsLeft(deadline));
      if (((c === null) || (al_len(c) === 0n))) {
        return null;
      } else {
        return tlsFillLoop(fd, al_wrap((have + al_len(c))), need, deadline, cons(c, acc));
      }
    }
  }

  /** Read-ahead buffer buf extended to at least need bytes. */
  // local
  /** @caps !io */
  function tlsFill(fd: bigint, buf: string, need: bigint, deadline: bigint): string | null {
    if ((al_len(buf) >= need)) {
      return buf;
    } else if ((al_len(buf) === 0n)) {
      return tlsFillLoop(fd, 0n, need, deadline, null);
    } else {
      return tlsFillLoop(fd, al_len(buf), need, deadline, [buf]);
    }
  }

  /** The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read). */
  // local
  /** @caps !io */
  function tlsFillAt(fd: bigint, buf: string, off: bigint, need: bigint, deadline: bigint): string | null {
    return tlsFill(fd, ((off === 0n) ? buf : al_sub(buf, off, al_len(buf))), need, deadline);
  }

  /**
   * Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
   * the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
   * two per record, and slicing never copies the unread tail.
   */
  // local
  /** @caps !io @ensures al_truthy(tuple(tlsrecord, str, i64)) */
  function tlsBufRecord(fd: bigint, buf: string, off: bigint, deadline: bigint): P {
    const ok5 = al_bool((al_wrap((al_len(buf) - off)) >= 5n));
    const b0 = (al_truthy(ok5) ? buf : tlsFillAt(fd, buf, off, 5n, deadline));
    const b: string = ((b0 === null) ? "" : b0);
    const o = (al_truthy(ok5) ? off : 0n);
    const hdr = ((b0 === null) ? "" : al_sub(b, o, al_wrap((o + 5n))));
    if ((!al_truthy(tlsRecordHeaderOk(hdr)))) {
      return null;
    } else {
      const n = al_wrap((5n + u16BeAt(hdr, 3n)));
      const okb = al_bool((al_wrap((al_len(b) - o)) >= n));
      const all = (al_truthy(okb) ? b : tlsFillAt(fd, b, o, n, deadline));
      const o2 = (al_truthy(okb) ? o : 0n);
      const end = al_wrap((o2 + n));
      if ((all === null)) {
        return null;
      } else if ((end === al_len(all))) {
        return [[al_at(hdr, 0n), hdr, al_sub(all, al_wrap((o2 + 5n)), end)], "", 0n];
      } else {
        return [[al_at(hdr, 0n), hdr, al_sub(all, al_wrap((o2 + 5n)), end)], all, end];
      }
    }
  }

  /**
   * Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
   * its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
   */
  // local
  function tlsPostHsSelfCheck(): boolean {
    const sec = zeroBytes(32n);
    const iv = zeroBytes(12n);
    const conn = makeTlsconnection(
      -1n,
      true,
      sec,
      iv,
      sec,
      iv,
      tlsSeqZero(),
      makeWord64(0n, 7n),
      sec,
      sec,
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, "", "", "", 0n, 0n)
    );
    const ku = (bytesByte(24n) + bytesU24Be(1n) + bytesByte(1n));
    const nst = (bytesByte(4n) + bytesU24Be(15n) + bytesU32Be(3600n) + bytesU32Be(0n) + bytesByte(1n) + "a" + bytesU16Be(1n) + "b" + bytesU16Be(0n));
    const both = tlsPhSplit((nst + ku), 0n, null, 0n, -1n, null, true);
    const rot = (
      (both === null)
        ? null
        : tlsPhApply(conn, al_at(both, 0n), al_bool((al_at(both, 2n) === 0n)), 0n)
    );
    const half = tlsPhSplit(al_sub(ku, 0n, 2n), 0n, null, 0n, -1n, null, true);
    const rest = (
      (half === null)
        ? null
        : tlsPhSplit(al_sub(ku, 2n, 5n), 0n, al_at(half, 1n), al_at(half, 2n), al_at(half, 3n), null, true)
    );
    const late = tlsPhSplit((ku + nst), 0n, null, 0n, -1n, null, true);
    const anc = tlsClientInstallTicketContext(makeTlsconnection(
      -1n,
      true,
      sec,
      iv,
      sec,
      iv,
      tlsSeqZero(),
      tlsSeqZero(),
      sec,
      sec,
      makeTlsconnmeta(null, 4867n, "", "", "", 0n, 0n, 0n, null, sec, "", "", 0n, 0n)
    ), sec, 1796577727n, 27842997000000n);
    const cap0 = tlsPhApply(anc, [nst], true, 27843017000000n);
    const tkt0 = ((cap0 === null) ? "" : acrTlsTakeTicket(cap0));
    const cap1 = tlsPhApply(anc, [nst], true, 27844017000000n);
    const tkt1 = ((cap1 === null) ? "" : acrTlsTakeTicket(cap1));
    return (
      (!(rot === null))
        ? (
          al_truthy(tlsUpdateOwed(rot))
            ? (
              al_equal(tlsconnectionSSecret(rot), hkdfExpandLabel(sec, "traffic upd", "", 32n)) &&
              (
                al_equal(word64Be(tlsconnectionSSeq(rot)), word64Be(tlsSeqZero())) &&
                (
                  al_equal(tlsconnectionCSecret(rot), sec) &&
                  (
                    al_bool((al_len(tkt0) > 32n)) &&
                    (
                      al_bool((!(tlsPskDecodeClientTicket(al_sub(tkt0, 32n, al_len(tkt0)), 1796577727n) === null))) &&
                      (
                        al_bool((al_len(tkt1) > 32n)) &&
                        (
                          al_bool((tlsPskDecodeClientTicket(al_sub(tkt1, 32n, al_len(tkt1)), 1796577727n) === null)) &&
                          (
                            al_bool((!(tlsPskDecodeClientTicket(al_sub(tkt1, 32n, al_len(tkt1)), 1796577728n) === null))) &&
                            (
                              al_bool((!(half === null))) &&
                              (
                                al_bool((al_at(half, 0n) === null)) &&
                                (
                                  al_bool((al_at(half, 2n) === 2n)) &&
                                  (
                                    al_bool((!(rest === null))) &&
                                    (
                                      al_bool((al_len(al_at(rest, 0n)) === 1n)) &&
                                      (
                                        al_bool((al_at(rest, 2n) === 0n)) &&
                                        (
                                          al_bool((!(late === null))) &&
                                          (
                                            al_bool((tlsPhApply(conn, al_at(late, 0n), true, 0n) === null)) &&
                                            (
                                              al_bool((tlsPhApply(conn, [(bytesByte(24n) + bytesU24Be(1n) + bytesByte(2n))], true, 0n) === null)) &&
                                              (
                                                al_bool((tlsPhSplit(nst, 0n, null, 0n, -1n, null, null) === null)) &&
                                                (
                                                  al_bool((tlsPhSplit((bytesByte(13n) + bytesU24Be(1n) + bytesByte(0n)), 0n, null, 0n, -1n, null, true) === null)) &&
                                                  al_bool((tlsPhSplit((bytesByte(24n) + bytesU24Be(2n) + bytesU16Be(0n)), 0n, null, 0n, -1n, null, true) === null))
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
                            )
                          )
                        )
                      )
                    )
                  )
                )
              )
            )
            : null
        )
        : null
    );
  }

  /** Spend the RX state before opening records. Failed claimed reads close; rejected claims leave the socket alone. */
  // local
  /** @caps (!io !e) */
  function tlsReadOwned<R>(conn: TLSConnection, timeoutMs: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    const c = tlsClaim(conn, 2n, null);
    if ((c === null)) {
      return null;
    } else {
      const result = tlsReadLoop(c, tlsDeadline(timeoutMs), null, 0n, -1n, 32n, notify);
      if ((result === null)) {
        return tlsAbort(tlsconnectionFd(c));
      } else {
        return result;
      }
    }
  }

  /**
   * Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
   * Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
   */
  /** @caps !io */
  export function acrTlsRead<R>(conn: TLSConnection, timeoutMs: bigint): [TLSConnection, R] | null {
    if ((tlsconnmetaLane(tlsconnectionMeta(conn)) === 0n)) {
      return tlsReadOwned(conn, timeoutMs, (() => {
        return true;
      }));
    } else {
      return null;
    }
  }

  /** Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested. */
  /** @caps (!io !e) */
  export function acrTlsReadDuplex<R>(conn: TLSConnection, timeoutMs: bigint, notify: (() => boolean)): [TLSConnection, R] | null {
    if ((tlsconnmetaLane(tlsconnectionMeta(conn)) === 2n)) {
      return tlsReadOwned(conn, timeoutMs, notify);
    } else {
      return null;
    }
  }

  /** Seal and flush the terminal alert from a state whose epoch has already been retired. */
  // local
  /** @caps !io */
  function tlsSendClose(c: TLSConnection): boolean {
    const rec = tlsSealTx(c, 21n, bytesU16Be(256n));
    return ((!(rec === null)) ? tlsFlush(c, [rec]) : null);
  }

  /**
   * Consume TLS state and send close_notify. On success the socket owner must drain/close the raw fd;
   * on failure close immediately because the last write's offset may be unknown.
   */
  /** @caps !io */
  export function acrTlsCloseNotify(conn: TLSConnection): boolean {
    const c = tlsClaim(conn, 1n, true);
    if (((c === null) || al_truthy(tlsSendClose(c)))) {
      return al_bool((!(c === null)));
    } else {
      tlsAbort(tlsconnectionFd(c));
      return null;
    }
  }

  /** Consume the live state, send close_notify when possible and release the socket once. */
  /** @caps !io */
  export function acrTlsClose(conn: TLSConnection): boolean {
    const c = tlsClaim(conn, 1n, true);
    if ((c === null)) {
      return null;
    } else {
      tlsSendClose(c);
      return acrTcpClose(tlsconnectionFd(c));
    }
  }

  /**
   * Copy of conn with every traffic key, IV, traffic and resumption secret, ticket and read-ahead dropped and the
   * fd and epoch retired, so rebinding the caller's handle releases the last references to the session secrets.
   */
  export function acrTlsScrub(conn: TLSConnection): TLSConnection {
    const m = tlsconnectionMeta(conn);
    return makeTlsconnection(
      -1n,
      tlsconnectionClient(conn),
      "",
      "",
      "",
      "",
      tlsSeqZero(),
      tlsSeqZero(),
      "",
      "",
      makeTlsconnmeta(
        null,
        tlsconnmetaCipher(m),
        tlsconnmetaAlpn(m),
        tlsconnmetaPeerCert(m),
        "",
        0n,
        -1n,
        0n,
        tlsconnmetaResumed(m),
        "",
        "",
        "",
        0n,
        0n
      )
    );
  }

  /** True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch. */
  // local
  function tlsScrubbedP(c: TLSConnection): boolean {
    const m = tlsconnectionMeta(c);
    return (
      al_bool((tlsconnectionFd(c) === -1n)) &&
      (
        al_bool((tlsconnmetaEpoch(m) === -1n)) &&
        al_equal((tlsconnectionCKey(c) + tlsconnectionCIv(c) + tlsconnectionSKey(c) + tlsconnectionSIv(c) + tlsconnectionCSecret(c) + tlsconnectionSSecret(c) + tlsconnmetaResSecret(m) + tlsconnmetaTicket(m) + tlsconnmetaRbuf(m)), "")
      )
    );
  }

  /** Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults). */
  export function acrTlsSessionSecrets(conn: TLSConnection): string {
    return (tlsconnectionCSecret(conn) + tlsconnectionSSecret(conn) + tlsconnmetaResSecret(tlsconnectionMeta(conn)));
  }

  /** acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept). */
  /** @caps !io */
  export function acrTlsCloseScrub(conn: TLSConnection): TLSConnection {
    const _c = acrTlsClose(conn);
    return acrTlsScrub(conn);
  }

  /**
   * Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
   * 4867 (TLS_CHACHA20_POLY1305_SHA256).
   */
  export function acrTlsCipher(conn: TLSConnection): bigint {
    return tlsconnmetaCipher(tlsconnectionMeta(conn));
  }

  /** Negotiated ALPN protocol, or "" when none was agreed. */
  export function acrTlsAlpn(conn: TLSConnection): string {
    return tlsconnmetaAlpn(tlsconnectionMeta(conn));
  }

  /** Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response. */
  export function acrTlsUpdateOwed(conn: TLSConnection): boolean {
    return tlsUpdateOwed(conn);
  }

  /**
   * DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
   * verified client certificate on an mTLS server connection, or "" when the peer sent none.
   */
  export function acrTlsPeerCert(conn: TLSConnection): string {
    return tlsconnmetaPeerCert(tlsconnectionMeta(conn));
  }

  /** Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke). */
  export function acrTlsResumed(conn: TLSConnection): boolean {
    return tlsconnmetaResumed(tlsconnectionMeta(conn));
  }

  /**
   * Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
   * Keep it in trusted confidential storage and reuse only via 'session-ticket.
   */
  export function acrTlsTakeTicket(conn: TLSConnection): string {
    return tlsconnmetaTicket(tlsconnectionMeta(conn));
  }

  /** Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsConnActor<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), reaper: Pid<Tlshttpsreapermsg>): boolean {
    acrHttpsHandleConn(fd, certDer, privSeed, handler);
    {
      const me: Pid<Httpsworkermsg> = self();
      send(reaper, cons(sym("closed"), cons(me, null)));
    }
    return true;
  }

  /**
   * Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
   * killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
   * After 'stop it exits once every worker has finished.
   */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function httpsReaper<R>(certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), active: ReadonlyMap<Pid<Httpsworkermsg>, bigint>, stopping: boolean): boolean {
    if ((al_truthy(stopping) && (al_len(active) === 0n))) {
      return true;
    } else {
      const msg = recv();
      if ((pairp(msg) && al_eq(head(msg), sym("accept")))) {
        const fd = nth(1n, msg);
        const me: Pid<Tlshttpsreapermsg> = self();
        const w: Pid<Httpsworkermsg> = spawn(
          (() => {
            return httpsConnActor(fd, certDer, privSeed, handler, me);
          }),
          null
        );
        monitor(w);
        return httpsReaper(certDer, privSeed, handler, mapPut(active, w, fd), stopping);
      } else if ((pairp(msg) &&
        (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
        active.has(nth(1n, msg)))) {
        if (al_eq(head(msg), sym("down"))) {
          acrTcpClose((active.get(nth(1n, msg)) ?? null));
        }
        return httpsReaper(certDer, privSeed, handler, mapDel(active, nth(1n, msg)), stopping);
      } else if (al_eq(msg, sym("stop"))) {
        return httpsReaper(certDer, privSeed, handler, active, true);
      } else {
        return httpsReaper(certDer, privSeed, handler, active, stopping);
      }
    }
  }

  /**
   * Start HTTPS with a handler receiving :method, :path, :query and :body strings.
   * The returned listener handle supplies the bound port and supports stop.
   */
  /** @caps (!io !fs-ro !actors !e) */
  export function acrHttpsStart<R>(port: bigint, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>), certDer: string, privSeed: string): ReadonlyMap<string, bigint> {
    const lr = acrTcpListen(port);
    if ((lr === null)) {
      throw new Error("acr-https-start: cannot listen");
    } else {
      const lfd = head(lr);
      const actualPort = tail(lr);
      const parent = self();
      const reaper = spawn(
        (() => {
          return httpsReaper(certDer, privSeed, handler, new Map(), null);
        }),
        null
      );
      const srvPid = spawn(
        (() => {
          send(parent, [sym("ready"), actualPort]);
          return acrHttpsAcceptLoop(lfd, reaper);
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
          return new Map<any, any>([[sym("lfd"), lfd], [sym("port"), p]]);
        }
        return null;
      }
    }
  }

  /** Get HTTPS server port. */
  export function acrHttpsPort(handle: ReadonlyMap<string, bigint>): bigint {
    return (handle.get(sym("port")) ?? null);
  }

  /** Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper. */
  /** @caps (!io !actors) */
  export function acrHttpsStop(handle: ReadonlyMap<string, bigint>): boolean {
    acrTcpClose((handle.get(sym("lfd")) ?? null));
    return true;
  }

  /**
   * Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
   * Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
   * Application Data records are tolerated, so an empty-record peer fails fast.
   */
  // local
  /** @caps !io */
  function acrHttpsReadReqLoop(conn: TLSConnection, deadline: bigint, acc: Httpacc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
    if ((httpaccWant(acc) === -2n)) {
      return cons(conn, httpAccBytes(acc));
    } else if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
      return cons(conn, al_sub(httpAccBytes(acc), 0n, httpaccWant(acc)));
    } else {
      const rd = acrTlsRead(conn, tlsMsLeft(deadline));
      if (((rd === null) || al_eq(tail(rd), sym("eof")))) {
        return null;
      } else if ((al_len(tail(rd)) === 0n)) {
        if ((remEmpty <= 0n)) {
          return null;
        } else {
          return acrHttpsReadReqLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
        }
      } else {
        const next = httpAccPush(acc, tail(rd), maxLen);
        if ((next === null)) {
          return null;
        } else {
          return acrHttpsReadReqLoop(head(rd), deadline, next, maxLen, 16n);
        }
      }
    }
  }

  /** Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response. */
  // local
  /** @caps (!io !fs-ro !actors !e) */
  function acrHttpsHandleConn<R>(fd: bigint, certDer: string, privSeed: string, handler: ((a0: ReadonlyMap<string, string>) => ReadonlyMap<string, R>)): boolean {
    const conn = tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(10000n));
    if ((conn === null)) {
      return null;
    } else {
      const rd = acrHttpsReadReqLoop(conn, tlsDeadline(30000n), httpAccNew(), 4194304n, 16n);
      if ((rd === null)) {
        return acrTcpClose(tlsconnectionFd(conn));
      } else {
        const conn2 = head(rd);
        const respWire = buildHttpResp(callHttpHandler(handler, tail(rd)));
        const conn3 = acrTlsWrite(conn2, respWire);
        if ((conn3 === null)) {
          return null;
        } else {
          return acrTlsClose(conn3);
        }
      }
    }
  }

  /** Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGet(host: string, port: bigint, path: string): string | null {
    return acrHttpsRequest(host, port, "GET", path, "", 10000n);
  }

  /** Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGetPinned(host: string, port: bigint, path: string, expectedPub: string): string | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000n);
    }
  }

  /** Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity. */
  /** @caps (!io !fs-ro) */
  export function acrHttpsGetCa(host: string, port: bigint, path: string, caPemOrPath: string): string | null {
    return acrHttpsRequestCa(host, port, host, "GET", path, "", caPemOrPath, 10000n);
  }

  /**
   * Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
   * linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
   */
  // local
  /** @caps !io */
  function acrHttpsReadLoop(conn: TLSConnection, deadline: bigint, acc: Httpacc, maxLen: bigint, remEmpty: bigint): [TLSConnection, string] | null {
    if (((httpaccWant(acc) >= 0n) && (httpaccTotal(acc) >= httpaccWant(acc)))) {
      return cons(conn, httpAccBytes(acc));
    } else {
      const rd = acrTlsRead(conn, tlsMsLeft(deadline));
      if ((rd === null)) {
        return null;
      } else if (al_eq(tail(rd), sym("eof"))) {
        return cons(head(rd), httpAccBytes(acc));
      } else if ((al_len(tail(rd)) === 0n)) {
        if ((remEmpty <= 0n)) {
          return null;
        } else {
          return acrHttpsReadLoop(head(rd), deadline, acc, maxLen, al_wrap((remEmpty - 1n)));
        }
      } else {
        const next = httpAccPush(acc, tail(rd), maxLen);
        if ((next === null)) {
          return null;
        } else {
          return acrHttpsReadLoop(head(rd), deadline, next, maxLen, 16n);
        }
      }
    }
  }

  /**
   * Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
   * whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
   */
  // local
  /** @caps (!io !fs-ro) */
  function acrHttpsRequestImpl(host: string, port: bigint, method: string, path: string, body: string, pinPub: string, timeoutMs: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(httpsWireAtomP(host)) &&
      al_truthy(httpsWireAtomP(method)) &&
      al_truthy(httpsWireAtomP(reqPath))))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const conn = (
        (al_len(pinPub) > 0n)
          ? acrTlsConnectPinned(host, port, pinPub, timeoutMs)
          : acrTlsConnect(host, port, timeoutMs)
      );
      return acrHttpsRequestConnection(conn, host, method, reqPath, body, deadline);
    }
  }

  /** Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline. */
  // local
  /** @caps !io */
  function acrHttpsRequestConnection(conn: TLSConnection | null, host: string, method: string, path: string, body: string, deadline: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if (((conn === null) ||
      (!(al_truthy(httpsWireAtomP(host)) &&
        al_truthy(httpsWireAtomP(method)) &&
        al_truthy(httpsWireAtomP(reqPath)))))) {
      if ((conn === null)) {
        return null;
      } else {
        const _ = acrTcpClose(tlsconnectionFd(conn));
        return null;
      }
    } else {
      const req = (method + " " + reqPath + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + numberToString(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body);
      const conn2 = acrTlsWrite(conn, req);
      if ((conn2 === null)) {
        return null;
      } else {
        const rdResult = acrHttpsReadLoop(conn2, deadline, httpAccNew(), 4194304n, 16n);
        if ((rdResult === null)) {
          const _ = acrTcpClose(tlsconnectionFd(conn2));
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

  /**
   * Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
   * Returns the verified response body or nil.
   */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequest(host: string, port: bigint, method: string, path: string, body: string, timeoutMs: bigint): string | null {
    return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs);
  }

  /** Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins). */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequestPinned(host: string, port: bigint, method: string, path: string, body: string, expectedPub: string, timeoutMs: bigint): string | null {
    if ((!(al_len(expectedPub) === 32n))) {
      return null;
    } else {
      return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs);
    }
  }

  /**
   * Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
   * Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
   */
  /** @caps (!io !fs-ro) */
  export function acrHttpsRequestCa(host: string, port: bigint, sni: string, method: string, path: string, body: string, caPemOrPath: string, timeoutMs: bigint): string | null {
    const reqPath = ((al_len(path) > 0n) ? path : "/");
    if ((!(al_truthy(httpsWireAtomP(host)) &&
      al_truthy(httpsWireAtomP(sni)) &&
      al_truthy(httpsWireAtomP(method)) &&
      al_truthy(httpsWireAtomP(reqPath))))) {
      return null;
    } else {
      const deadline = tlsDeadline(timeoutMs);
      const pem = x509LoadCaArgument(caPemOrPath);
      return acrHttpsRequestConnection(tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), timeoutMs), httpsHostHeader(sni), method, reqPath, body, deadline);
    }
  }

}


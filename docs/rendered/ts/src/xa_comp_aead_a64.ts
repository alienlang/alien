// [Alien pure view (ts) | 31 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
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

/**
 * Emit `dst = SubWord(src)` for a 32-bit word: broadcast it to all four columns so ShiftRows is the identity, then
 * AESE against the zero key in v6 (clobbers v7).
 */
// local
function xaA64aeSubword(acc: unknown, dst: unknown, src: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-dup-gpr"), sym("s4"), 7n, src], __th_1);
  const __th_3 = cons([sym("v-aese"), 7n, 6n], __th_2);
  return cons([sym("v-umov-s"), dst, 7n, 0n], __th_3);
}

/** Store 32-bit words from registers `regs` to consecutive `[sp + off]` slots. */
// local
function xaA64aeStoreWords(acc: unknown, regs: unknown, off: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaA64aeStoreWords(cons([sym("str-w"), head(regs), 31n, off], acc), tail(regs), (off + 4n));
  }
}

/** Load 32-bit words from `[base + off]` into registers `regs`. */
// local
function xaA64aeLoadWords(acc: unknown, regs: unknown, base: unknown, off: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaA64aeLoadWords(cons([sym("ldr-w"), head(regs), base, off], acc), tail(regs), base, (off + 4n));
  }
}

/** Apply the FIPS 197 prefix chain `w[0] ^= t; w[i] ^= w[i-1]` over registers `regs`. */
// local
function xaA64aeChain(acc: unknown, prev: unknown, regs: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaA64aeChain(cons([sym("eor-r"), head(regs), head(regs), prev], acc), head(regs), tail(regs));
  }
}

/**
 * Emit one expansion step: `t` = SubWord(`src`) (rotated with rcon when `rcon` > 0), chain over `regs`, store at
 * `[sp + off]` (uses x9, x10).
 */
// local
function xaA64aeExpStep(acc: unknown, src: unknown, rcon: unknown, regs: unknown, off: unknown): unknown {
  const a0 = xaA64aeSubword(acc, 9n, src);
  const a1 = (
    (rcon > 0n)
      ? (() => {
        const __th_1 = a0;
        const __th_2 = cons([sym("ror-i32"), 9n, 9n, 8n], __th_1);
        const __th_3 = cons([sym("movz"), 10n, rcon, 0n], __th_2);
        return cons([sym("eor-r"), 9n, 9n, 10n], __th_3);
      })()
      : a0
  );
  return xaA64aeStoreWords(xaA64aeChain(a1, 9n, regs), regs, off);
}

/** AES-128 schedule rounds from words x1..x4 into `[sp + off]`. */
// local
function xaA64aeExp128Loop(acc: unknown, rcons: unknown, off: unknown): unknown {
  if ((rcons === null)) {
    return acc;
  } else {
    return xaA64aeExp128Loop(xaA64aeExpStep(acc, 4n, head(rcons), [1n, 2n, 3n, 4n], off), tail(rcons), (off + 16n));
  }
}

/** AES-256 schedule rounds from words x1..x8: even keys from SubWord(RotWord(w7)) + rcon, odd keys from SubWord(w3). */
// local
function xaA64aeExp256Loop(acc: unknown, rcons: unknown, off: unknown): unknown {
  const a1 = xaA64aeExpStep(acc, 8n, head(rcons), [1n, 2n, 3n, 4n], off);
  if ((tail(rcons) === null)) {
    return a1;
  } else {
    return xaA64aeExp256Loop(xaA64aeExpStep(a1, 4n, 0n, [5n, 6n, 7n, 8n], (off + 16n)), tail(rcons), (off + 32n));
  }
}

/** Load round keys rk[i..nr] from `[sp + 16 * i]` into v(16 + i). */
// local
function xaA64aeLoadKeys(acc: unknown, i: unknown, nr: unknown): unknown {
  if ((i > nr)) {
    return acc;
  } else {
    return xaA64aeLoadKeys(cons([sym("ldr-q"), (16n + i), 31n, (16n * i)], acc), (i + 1n), nr);
  }
}

/**
 * Expand the AES key at `[x11]` (`nr` = 10: 16 bytes, 14: 32 bytes) into `[sp + 0..]` and v16..v(16 + nr).
 * Clobbers x1..x10, v6 and v7.
 */
// local
function xaA64aeExpand(acc: unknown, nr: unknown): unknown {
  const a0 = cons([sym("v-movi0"), 6n], acc);
  return xaA64aeLoadKeys((
    (nr === 14n)
      ? xaA64aeExp256Loop(xaA64aeStoreWords(xaA64aeLoadWords(a0, [1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n], 11n, 0n), [1n, 2n, 3n, 4n, 5n, 6n, 7n, 8n], 0n), [1n, 2n, 4n, 8n, 16n, 32n, 64n], 32n)
      : xaA64aeExp128Loop(xaA64aeStoreWords(xaA64aeLoadWords(a0, [1n, 2n, 3n, 4n], 11n, 0n), [1n, 2n, 3n, 4n], 0n), [1n, 2n, 4n, 8n, 16n, 32n, 64n, 128n, 27n, 54n], 16n)
  ), 0n, nr);
}

/** Apply AES rounds r..nr to block register `b` (AESE + AESMC pairs, final AESE + EOR with rk[nr]). */
// local
function xaA64aeEnc1Loop(acc: unknown, b: unknown, r: unknown, nr: unknown): unknown {
  if ((r === (nr - 1n))) {
    return cons([sym("v-eor"), b, b, (16n + nr)], cons([sym("v-aese"), b, (16n + r)], acc));
  } else {
    return xaA64aeEnc1Loop(cons([sym("v-aesmc"), b, b], cons([sym("v-aese"), b, (16n + r)], acc)), b, (r + 1n), nr);
  }
}

/** Encrypt block register `b` in place with `nr` rounds. */
// local
function xaA64aeEnc1(acc: unknown, b: unknown, nr: unknown): unknown {
  return xaA64aeEnc1Loop(acc, b, 0n, nr);
}

/** Apply AES rounds r..nr to the 4 independent blocks v0..v3, keeping fusible AESE/AESMC pairs adjacent. */
// local
function xaA64aeEnc4Loop(acc: unknown, r: unknown, nr: unknown): unknown {
  if ((r === (nr - 1n))) {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-aese"), 0n, (16n + r)], __th_1);
    const __th_3 = cons([sym("v-aese"), 1n, (16n + r)], __th_2);
    const __th_4 = cons([sym("v-aese"), 2n, (16n + r)], __th_3);
    const __th_5 = cons([sym("v-aese"), 3n, (16n + r)], __th_4);
    const __th_6 = cons([sym("v-eor"), 0n, 0n, (16n + nr)], __th_5);
    const __th_7 = cons([sym("v-eor"), 1n, 1n, (16n + nr)], __th_6);
    const __th_8 = cons([sym("v-eor"), 2n, 2n, (16n + nr)], __th_7);
    return cons([sym("v-eor"), 3n, 3n, (16n + nr)], __th_8);
  } else {
    return xaA64aeEnc4Loop((() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("v-aese"), 0n, (16n + r)], __th_1);
      const __th_3 = cons([sym("v-aesmc"), 0n, 0n], __th_2);
      const __th_4 = cons([sym("v-aese"), 1n, (16n + r)], __th_3);
      const __th_5 = cons([sym("v-aesmc"), 1n, 1n], __th_4);
      const __th_6 = cons([sym("v-aese"), 2n, (16n + r)], __th_5);
      const __th_7 = cons([sym("v-aesmc"), 2n, 2n], __th_6);
      const __th_8 = cons([sym("v-aese"), 3n, (16n + r)], __th_7);
      return cons([sym("v-aesmc"), 3n, 3n], __th_8);
    })(), (r + 1n), nr);
  }
}

/**
 * Start a 128x128 product of block register `a` by H power `h`: v4 = a.lo*h.lo, v5 = a.hi*h.hi,
 * v6 = a.hi*h.lo ^ a.lo*h.hi (clobbers `a` and v7).
 */
// local
function xaA64aeMulFirst(acc: unknown, a: unknown, h: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-pmull"), 4n, a, h], __th_1);
  const __th_3 = cons([sym("v-pmull2"), 5n, a, h], __th_2);
  const __th_4 = cons([sym("v-ext"), a, a, a, 8n], __th_3);
  const __th_5 = cons([sym("v-pmull"), 6n, a, h], __th_4);
  const __th_6 = cons([sym("v-pmull2"), 7n, a, h], __th_5);
  return cons([sym("v-eor"), 6n, 6n, 7n], __th_6);
}

/** Accumulate a further product `a * h` into v4/v5/v6 (clobbers `a` and v7). */
// local
function xaA64aeMulAcc(acc: unknown, a: unknown, h: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-pmull"), 7n, a, h], __th_1);
  const __th_3 = cons([sym("v-eor"), 4n, 4n, 7n], __th_2);
  const __th_4 = cons([sym("v-pmull2"), 7n, a, h], __th_3);
  const __th_5 = cons([sym("v-eor"), 5n, 5n, 7n], __th_4);
  const __th_6 = cons([sym("v-ext"), a, a, a, 8n], __th_5);
  const __th_7 = cons([sym("v-pmull"), 7n, a, h], __th_6);
  const __th_8 = cons([sym("v-eor"), 6n, 6n, 7n], __th_7);
  const __th_9 = cons([sym("v-pmull2"), 7n, a, h], __th_8);
  return cons([sym("v-eor"), 6n, 6n, 7n], __th_9);
}

/** Reduce the 256-bit product (lo v4, hi v5, middle v6) into `out`: fold word 3 then word 2 by 0x87 (v15). */
// local
function xaA64aeReduce(acc: unknown, out: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-ext"), 7n, 4n, 5n, 8n], __th_1);
  const __th_3 = cons([sym("v-eor"), 6n, 6n, 7n], __th_2);
  const __th_4 = cons([sym("v-pmull2"), 7n, 5n, 15n], __th_3);
  const __th_5 = cons([sym("v-eor"), 6n, 6n, 7n], __th_4);
  const __th_6 = cons([sym("v-pmull2"), 7n, 6n, 15n], __th_5);
  const __th_7 = cons([sym("v-zip1-d"), out, 4n, 6n], __th_6);
  return cons([sym("v-eor"), out, out, 7n], __th_7);
}

/** GHASH one raw block in v0 into X (v8): X = (X ^ rbit(v0)) * H. */
// local
function xaA64aeHash1(acc: unknown): unknown {
  return xaA64aeReduce(xaA64aeMulFirst((() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-rbit"), 0n, 0n], __th_1);
    return cons([sym("v-eor"), 0n, 0n, 8n], __th_2);
  })(), 0n, 11n), 8n);
}

/** GHASH 4 raw blocks v0..v3 with one reduction: X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H. */
// local
function xaA64aeHash4(acc: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-rbit"), 0n, 0n], __th_1);
    const __th_3 = cons([sym("v-rbit"), 1n, 1n], __th_2);
    const __th_4 = cons([sym("v-rbit"), 2n, 2n], __th_3);
    const __th_5 = cons([sym("v-rbit"), 3n, 3n], __th_4);
    return cons([sym("v-eor"), 0n, 0n, 8n], __th_5);
  })();
  const a1 = xaA64aeMulAcc(xaA64aeMulFirst(a0, 0n, 14n), 1n, 13n);
  return xaA64aeReduce(xaA64aeMulAcc(xaA64aeMulAcc(a1, 2n, 12n), 3n, 11n), 8n);
}

/**
 * Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0 (advances `src`,
 * consumes `cnt`, uses x16 and x17).
 */
// local
function xaA64aePartial(acc: unknown, lbl: unknown, src: unknown, cnt: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("str-x"), 31n, 31n, 240n], __th_1);
  const __th_3 = cons([sym("str-x"), 31n, 31n, 248n], __th_2);
  const __th_4 = cons([sym("add-i"), 16n, 31n, 240n], __th_3);
  const __th_5 = cons([sym("lbl"), lbl], __th_4);
  const __th_6 = cons([sym("ldr-b"), 17n, src, 0n], __th_5);
  const __th_7 = cons([sym("str-b"), 17n, 16n, 0n], __th_6);
  const __th_8 = cons([sym("add-i"), src, src, 1n], __th_7);
  const __th_9 = cons([sym("add-i"), 16n, 16n, 1n], __th_8);
  const __th_10 = cons([sym("sub-i"), cnt, cnt, 1n], __th_9);
  const __th_11 = cons([sym("cbnz"), cnt, lbl], __th_10);
  return cons([sym("ldr-q"), 0n, 31n, 240n], __th_11);
}

/**
 * GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
 * `p` must be unique per call site (advances `ptr`, consumes `len`).
 */
// local
function xaA64aeHashBuf(acc: unknown, p: unknown, ptr: unknown, len_2: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("lbl"), (p + "4")], __th_1);
    const __th_3 = cons([sym("cmp-i"), len_2, 64n], __th_2);
    const __th_4 = cons([sym("bcond"), "lo", (p + "1")], __th_3);
    const __th_5 = cons([sym("ldr-q"), 0n, ptr, 0n], __th_4);
    const __th_6 = cons([sym("ldr-q"), 1n, ptr, 16n], __th_5);
    const __th_7 = cons([sym("ldr-q"), 2n, ptr, 32n], __th_6);
    const __th_8 = cons([sym("ldr-q"), 3n, ptr, 48n], __th_7);
    const __th_9 = cons([sym("add-i"), ptr, ptr, 64n], __th_8);
    return cons([sym("sub-i"), len_2, len_2, 64n], __th_9);
  })();
  const a1 = (() => {
    const __th_1 = xaA64aeHash4(a0);
    const __th_2 = cons([sym("b"), (p + "4")], __th_1);
    const __th_3 = cons([sym("lbl"), (p + "1")], __th_2);
    const __th_4 = cons([sym("cmp-i"), len_2, 16n], __th_3);
    const __th_5 = cons([sym("bcond"), "lo", (p + "r")], __th_4);
    const __th_6 = cons([sym("ldr-q"), 0n, ptr, 0n], __th_5);
    const __th_7 = cons([sym("add-i"), ptr, ptr, 16n], __th_6);
    return cons([sym("sub-i"), len_2, len_2, 16n], __th_7);
  })();
  const a2 = (() => {
    const __th_1 = xaA64aeHash1(a1);
    const __th_2 = cons([sym("b"), (p + "1")], __th_1);
    const __th_3 = cons([sym("lbl"), (p + "r")], __th_2);
    return cons([sym("cbz"), len_2, (p + "d")], __th_3);
  })();
  return cons([sym("lbl"), (p + "d")], xaA64aeHash1(xaA64aePartial(a2, (p + "c"), ptr, len_2)));
}

/** Advance the CTR state and write the next big-endian counter block into `b`. */
// local
function xaA64aeCtrNext(acc: unknown, b: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-add"), sym("s4"), 9n, 9n, 10n], __th_1);
  return cons([sym("v-rev32"), b, 9n], __th_2);
}

/** Emit the leaf prologue: frame, d8..d15 saves, ctx in x15, key schedule for `nr` rounds. */
// local
function xaA64aeGcmPrologue(acc: unknown, nr: unknown): unknown {
  return xaA64aeExpand((() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("sub-i"), 31n, 31n, 352n], __th_1);
    const __th_3 = cons([sym("stp-d-off"), 8n, 9n, 31n, 36n], __th_2);
    const __th_4 = cons([sym("stp-d-off"), 10n, 11n, 31n, 38n], __th_3);
    const __th_5 = cons([sym("stp-d-off"), 12n, 13n, 31n, 40n], __th_4);
    const __th_6 = cons([sym("stp-d-off"), 14n, 15n, 31n, 42n], __th_5);
    const __th_7 = cons([sym("mov-rr"), 15n, 0n], __th_6);
    return cons([sym("ldr-x"), 11n, 15n, 0n], __th_7);
  })(), nr);
}

/** Emit GCM setup: G, H^1..H^4, J0, E(K, J0) at `[sp + 256]`, CTR state, increment, zero X, ctx fields in x2..x9. */
// local
function xaA64aeGcmSetup(acc: unknown, nr: unknown): unknown {
  const a0 = (() => {
    const __th_1 = xaA64aeEnc1((() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("movz"), 9n, 135n, 0n], __th_1);
      const __th_3 = cons([sym("v-dup-gpr"), sym("d2"), 15n, 9n], __th_2);
      return cons([sym("v-movi0"), 0n], __th_3);
    })(), 0n, nr);
    const __th_2 = cons([sym("v-rbit"), 11n, 0n], __th_1);
    return cons([sym("v-mov"), 0n, 11n], __th_2);
  })();
  const a1 = xaA64aeReduce(xaA64aeMulFirst(a0, 0n, 11n), 12n);
  const a2 = xaA64aeReduce(xaA64aeMulFirst(cons([sym("v-mov"), 0n, 12n], a1), 0n, 11n), 13n);
  const a3 = xaA64aeReduce(xaA64aeMulFirst(cons([sym("v-mov"), 0n, 13n], a2), 0n, 11n), 14n);
  const a4 = (() => {
    const __th_1 = a3;
    const __th_2 = cons([sym("ldr-x"), 2n, 15n, 8n], __th_1);
    const __th_3 = cons([sym("ldr-x"), 10n, 2n, 0n], __th_2);
    const __th_4 = cons([sym("ldr-w"), 11n, 2n, 8n], __th_3);
    const __th_5 = cons([sym("str-x"), 10n, 31n, 240n], __th_4);
    const __th_6 = cons([sym("str-w"), 11n, 31n, 248n], __th_5);
    const __th_7 = cons([sym("movz"), 12n, 256n, 1n], __th_6);
    const __th_8 = cons([sym("str-w"), 12n, 31n, 252n], __th_7);
    const __th_9 = cons([sym("ldr-q"), 9n, 31n, 240n], __th_8);
    return cons([sym("v-mov"), 0n, 9n], __th_9);
  })();
  const __th_1 = xaA64aeEnc1(a4, 0n, nr);
  const __th_2 = cons([sym("str-q"), 0n, 31n, 256n], __th_1);
  const __th_3 = cons([sym("v-rev32"), 9n, 9n], __th_2);
  const __th_4 = cons([sym("v-movi0"), 10n], __th_3);
  const __th_5 = cons([sym("movz"), 12n, 1n, 0n], __th_4);
  const __th_6 = cons([sym("v-ins-s"), 10n, 12n, 3n], __th_5);
  const __th_7 = cons([sym("v-movi0"), 8n], __th_6);
  const __th_8 = cons([sym("ldr-x"), 3n, 15n, 16n], __th_7);
  const __th_9 = cons([sym("ldr-x"), 4n, 15n, 24n], __th_8);
  const __th_10 = cons([sym("ldr-x"), 5n, 15n, 32n], __th_9);
  const __th_11 = cons([sym("ldr-x"), 6n, 15n, 40n], __th_10);
  const __th_12 = cons([sym("ldr-x"), 7n, 15n, 48n], __th_11);
  const __th_13 = cons([sym("ldr-x"), 8n, 15n, 56n], __th_12);
  return cons([sym("ldr-x"), 9n, 15n, 64n], __th_13);
}

/** Emit the 4-block and 1-block CTR loops (x10 = in, x11 = remaining, x12 = out); seal hashes each ciphertext group. */
// local
function xaA64aeGcmCtrBulk(acc: unknown, nr: unknown, p: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("lbl"), (p + "_ctr")], __th_1);
    const __th_3 = cons([sym("mov-rr"), 10n, 5n], __th_2);
    const __th_4 = cons([sym("mov-rr"), 11n, 6n], __th_3);
    const __th_5 = cons([sym("mov-rr"), 12n, 7n], __th_4);
    const __th_6 = cons([sym("lbl"), (p + "_b4")], __th_5);
    const __th_7 = cons([sym("cmp-i"), 11n, 64n], __th_6);
    return cons([sym("bcond"), "lo", (p + "_b1")], __th_7);
  })();
  const a1 = xaA64aeCtrNext(xaA64aeCtrNext(xaA64aeCtrNext(xaA64aeCtrNext(a0, 0n), 1n), 2n), 3n);
  const a2 = (() => {
    const __th_1 = xaA64aeEnc4Loop(a1, 0n, nr);
    const __th_2 = cons([sym("ldr-q"), 4n, 10n, 0n], __th_1);
    const __th_3 = cons([sym("ldr-q"), 5n, 10n, 16n], __th_2);
    const __th_4 = cons([sym("ldr-q"), 6n, 10n, 32n], __th_3);
    const __th_5 = cons([sym("ldr-q"), 7n, 10n, 48n], __th_4);
    const __th_6 = cons([sym("v-eor"), 0n, 0n, 4n], __th_5);
    const __th_7 = cons([sym("v-eor"), 1n, 1n, 5n], __th_6);
    const __th_8 = cons([sym("v-eor"), 2n, 2n, 6n], __th_7);
    const __th_9 = cons([sym("v-eor"), 3n, 3n, 7n], __th_8);
    const __th_10 = cons([sym("str-q"), 0n, 12n, 0n], __th_9);
    const __th_11 = cons([sym("str-q"), 1n, 12n, 16n], __th_10);
    const __th_12 = cons([sym("str-q"), 2n, 12n, 32n], __th_11);
    const __th_13 = cons([sym("str-q"), 3n, 12n, 48n], __th_12);
    const __th_14 = cons([sym("add-i"), 10n, 10n, 64n], __th_13);
    const __th_15 = cons([sym("add-i"), 12n, 12n, 64n], __th_14);
    const __th_16 = cons([sym("sub-i"), 11n, 11n, 64n], __th_15);
    return cons([sym("cbnz"), 9n, (p + "_b4")], __th_16);
  })();
  const a3 = (() => {
    const __th_1 = xaA64aeHash4(a2);
    const __th_2 = cons([sym("b"), (p + "_b4")], __th_1);
    const __th_3 = cons([sym("lbl"), (p + "_b1")], __th_2);
    const __th_4 = cons([sym("cmp-i"), 11n, 16n], __th_3);
    return cons([sym("bcond"), "lo", (p + "_rem")], __th_4);
  })();
  const a4 = (() => {
    const __th_1 = xaA64aeEnc1(xaA64aeCtrNext(a3, 0n), 0n, nr);
    const __th_2 = cons([sym("ldr-q"), 4n, 10n, 0n], __th_1);
    const __th_3 = cons([sym("v-eor"), 0n, 0n, 4n], __th_2);
    const __th_4 = cons([sym("str-q"), 0n, 12n, 0n], __th_3);
    const __th_5 = cons([sym("add-i"), 10n, 10n, 16n], __th_4);
    const __th_6 = cons([sym("add-i"), 12n, 12n, 16n], __th_5);
    const __th_7 = cons([sym("sub-i"), 11n, 11n, 16n], __th_6);
    return cons([sym("cbnz"), 9n, (p + "_b1")], __th_7);
  })();
  return cons([sym("b"), (p + "_b1")], xaA64aeHash1(a4));
}

/** Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. */
// local
function xaA64aeGcmCtrTail(acc: unknown, nr: unknown, p: unknown): unknown {
  const a0 = (() => {
    const __th_1 = xaA64aeEnc1(xaA64aeCtrNext((() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("lbl"), (p + "_rem")], __th_1);
      return cons([sym("cbz"), 11n, (p + "_pdone")], __th_2);
    })(), 0n), 0n, nr);
    const __th_2 = cons([sym("str-q"), 0n, 31n, 240n], __th_1);
    const __th_3 = cons([sym("str-x"), 31n, 31n, 272n], __th_2);
    const __th_4 = cons([sym("str-x"), 31n, 31n, 280n], __th_3);
    const __th_5 = cons([sym("add-i"), 16n, 31n, 240n], __th_4);
    const __th_6 = cons([sym("add-i"), 17n, 31n, 272n], __th_5);
    const __th_7 = cons([sym("lbl"), (p + "_rlp")], __th_6);
    const __th_8 = cons([sym("ldr-b"), 13n, 10n, 0n], __th_7);
    const __th_9 = cons([sym("ldr-b"), 14n, 16n, 0n], __th_8);
    const __th_10 = cons([sym("eor-r"), 13n, 13n, 14n], __th_9);
    const __th_11 = cons([sym("str-b"), 13n, 12n, 0n], __th_10);
    const __th_12 = cons([sym("str-b"), 13n, 17n, 0n], __th_11);
    const __th_13 = cons([sym("add-i"), 10n, 10n, 1n], __th_12);
    const __th_14 = cons([sym("add-i"), 12n, 12n, 1n], __th_13);
    const __th_15 = cons([sym("add-i"), 16n, 16n, 1n], __th_14);
    const __th_16 = cons([sym("add-i"), 17n, 17n, 1n], __th_15);
    const __th_17 = cons([sym("sub-i"), 11n, 11n, 1n], __th_16);
    const __th_18 = cons([sym("cbnz"), 11n, (p + "_rlp")], __th_17);
    const __th_19 = cons([sym("cbnz"), 9n, (p + "_ok")], __th_18);
    return cons([sym("ldr-q"), 0n, 31n, 272n], __th_19);
  })();
  const __th_1 = xaA64aeHash1(a0);
  const __th_2 = cons([sym("lbl"), (p + "_pdone")], __th_1);
  return cons([sym("cbnz"), 9n, (p + "_ok")], __th_2);
}

/** Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue. */
// local
function xaA64aeGcmFinal(acc: unknown, p: unknown): unknown {
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("lbl"), (p + "_len")], __th_1);
    const __th_3 = cons([sym("ldr-x"), 13n, 15n, 24n], __th_2);
    const __th_4 = cons([sym("ldr-x"), 14n, 15n, 40n], __th_3);
    const __th_5 = cons([sym("ubfm"), 13n, 13n, 61n, 60n], __th_4);
    const __th_6 = cons([sym("ubfm"), 14n, 14n, 61n, 60n], __th_5);
    const __th_7 = cons([sym("rev"), 13n, 13n], __th_6);
    const __th_8 = cons([sym("rev"), 14n, 14n], __th_7);
    const __th_9 = cons([sym("str-x"), 13n, 31n, 240n], __th_8);
    const __th_10 = cons([sym("str-x"), 14n, 31n, 248n], __th_9);
    return cons([sym("ldr-q"), 0n, 31n, 240n], __th_10);
  })();
  const __th_1 = xaA64aeHash1(a0);
  const __th_2 = cons([sym("v-rbit"), 0n, 8n], __th_1);
  const __th_3 = cons([sym("ldr-q"), 1n, 31n, 256n], __th_2);
  const __th_4 = cons([sym("v-eor"), 0n, 0n, 1n], __th_3);
  const __th_5 = cons([sym("cbz"), 9n, (p + "_st")], __th_4);
  const __th_6 = cons([sym("ldr-q"), 1n, 8n, 0n], __th_5);
  const __th_7 = cons([sym("v-eor"), 0n, 0n, 1n], __th_6);
  const __th_8 = cons([sym("v-umov-d"), 13n, 0n, 0n], __th_7);
  const __th_9 = cons([sym("v-umov-d"), 14n, 0n, 1n], __th_8);
  const __th_10 = cons([sym("orr-r"), 13n, 13n, 14n], __th_9);
  const __th_11 = cons([sym("cbz"), 13n, (p + "_ctr")], __th_10);
  const __th_12 = cons([sym("movz"), 0n, 0n, 0n], __th_11);
  const __th_13 = cons([sym("b"), (p + "_ret")], __th_12);
  const __th_14 = cons([sym("lbl"), (p + "_st")], __th_13);
  const __th_15 = cons([sym("str-q"), 0n, 8n, 0n], __th_14);
  const __th_16 = cons([sym("lbl"), (p + "_ok")], __th_15);
  const __th_17 = cons([sym("movz"), 0n, 1n, 0n], __th_16);
  const __th_18 = cons([sym("lbl"), (p + "_ret")], __th_17);
  const __th_19 = cons([sym("ldp-d-off"), 8n, 9n, 31n, 36n], __th_18);
  const __th_20 = cons([sym("ldp-d-off"), 10n, 11n, 31n, 38n], __th_19);
  const __th_21 = cons([sym("ldp-d-off"), 12n, 13n, 31n, 40n], __th_20);
  const __th_22 = cons([sym("ldp-d-off"), 14n, 15n, 31n, 42n], __th_21);
  const __th_23 = cons([sym("add-i"), 31n, 31n, 352n], __th_22);
  const __th_24 = cons([sym("str-x"), 31n, 28n, 224n], __th_23);
  return cons([sym("ret")], __th_24);
}

/**
 * Emit a complete AES-GCM leaf at label `lbl` for `nr` rounds with local label prefix `p`.
 * Flow: AAD hash; open hashes the ciphertext, verifies, then runs CTR; seal runs CTR + hash, then the tag.
 */
// local
function xaA64aeGcmIr(lbl: unknown, nr: unknown, p: unknown): unknown {
  const a0 = xaA64aeGcmSetup(xaA64aeGcmPrologue([[sym("lbl"), lbl]], nr), nr);
  const a1 = cons([sym("cbz"), 9n, (p + "_ctr")], xaA64aeHashBuf(a0, (p + "_aad"), 3n, 4n));
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("mov-rr"), 10n, 5n], __th_1);
    return cons([sym("mov-rr"), 11n, 6n], __th_2);
  })();
  const a3 = cons([sym("b"), (p + "_len")], xaA64aeHashBuf(a2, (p + "_auth"), 10n, 11n));
  const a4 = xaA64aeGcmCtrTail(xaA64aeGcmCtrBulk(a3, nr, p), nr, p);
  return reverse(xaA64aeGcmFinal(a4, p));
}

/** Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only). */
// local
function xaA64aeEcbIr(lbl: unknown): unknown {
  const a0 = xaA64aeExpand((() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("sub-i"), 31n, 31n, 176n], __th_1);
    return cons([sym("ldr-x"), 11n, 0n, 0n], __th_2);
  })(), 10n);
  return reverse(
    (() => {
      const __th_1 = xaA64aeEnc1((() => {
        const __th_1 = a0;
        const __th_2 = cons([sym("ldr-x"), 12n, 0n, 8n], __th_1);
        return cons([sym("ldr-q"), 0n, 12n, 0n], __th_2);
      })(), 0n, 10n);
      const __th_2 = cons([sym("ldr-x"), 13n, 0n, 16n], __th_1);
      const __th_3 = cons([sym("str-q"), 0n, 13n, 0n], __th_2);
      const __th_4 = cons([sym("add-i"), 31n, 31n, 176n], __th_3);
      const __th_5 = cons([sym("movz"), 0n, 0n, 0n], __th_4);
      const __th_6 = cons([sym("str-x"), 31n, 28n, 224n], __th_5);
      return cons([sym("ret")], __th_6);
    })()
  );
}

/** Little-endian 32-bit word of the bytes of `s` at `off..off+3`, zero past the end. */
// local
function xaA64aeStrU32(s: unknown, off: unknown): unknown {
  const b0 = ((off < al_len(s)) ? al_at(s, off) : 0n);
  const b1 = (((off + 1n) < al_len(s)) ? al_at(s, (off + 1n)) : 0n);
  const b2 = (((off + 2n) < al_len(s)) ? al_at(s, (off + 2n)) : 0n);
  const b3 = (((off + 3n) < al_len(s)) ? al_at(s, (off + 3n)) : 0n);
  return (b0 + (256n * (b1 + (256n * (b2 + (256n * b3))))));
}

/** Materialize the NUL-terminated string `s` at `[sp + off..]` with movz/movk + str-w (uses x12). */
// local
function xaA64aeStackStr(acc: unknown, s: unknown, off: unknown): unknown {
  if ((off > al_len(s))) {
    return acc;
  } else {
    return xaA64aeStackStr(cons([sym("str-w"), 12n, 31n, off], xaBeA64EmitImm64Onto(12n, xaA64aeStrU32(s, off), acc)), s, (off + 4n));
  }
}

/**
 * Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = AESE + PMULL usable. Walks the saved
 * envp (an exact `ALIEN_NO_HW_AEAD=1` forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and
 * 4 (PMULL). A zero `rt_cli_envp` (C-main embeddings) reports the portable path.
 */
// local
function xaA64aeProbeIr(lbl: unknown): unknown {
  const a0 = xaA64aeStackStr(cons([sym("sub-i"), 31n, 31n, 32n], [[sym("lbl"), lbl]]), "ALIEN_NO_HW_AEAD=1", 0n);
  return reverse(
    (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("adr-lbl"), 9n, "rt_cli_envp"], __th_1);
      const __th_3 = cons([sym("ldr-x"), 9n, 9n, 0n], __th_2);
      const __th_4 = cons([sym("movz"), 0n, 1n, 0n], __th_3);
      const __th_5 = cons([sym("cbz"), 9n, ".La_aeadp_ret"], __th_4);
      const __th_6 = cons([sym("lbl"), ".La_aeadp_env"], __th_5);
      const __th_7 = cons([sym("ldr-x"), 10n, 9n, 0n], __th_6);
      const __th_8 = cons([sym("add-i"), 9n, 9n, 8n], __th_7);
      const __th_9 = cons([sym("cbz"), 10n, ".La_aeadp_aux"], __th_8);
      const __th_10 = cons([sym("add-i"), 11n, 31n, 0n], __th_9);
      const __th_11 = cons([sym("lbl"), ".La_aeadp_cmp"], __th_10);
      const __th_12 = cons([sym("ldr-b"), 12n, 10n, 0n], __th_11);
      const __th_13 = cons([sym("ldr-b"), 13n, 11n, 0n], __th_12);
      const __th_14 = cons([sym("cmp-r"), 12n, 13n], __th_13);
      const __th_15 = cons([sym("bcond"), "ne", ".La_aeadp_env"], __th_14);
      const __th_16 = cons([sym("cbz"), 13n, ".La_aeadp_ret"], __th_15);
      const __th_17 = cons([sym("add-i"), 10n, 10n, 1n], __th_16);
      const __th_18 = cons([sym("add-i"), 11n, 11n, 1n], __th_17);
      const __th_19 = cons([sym("b"), ".La_aeadp_cmp"], __th_18);
      const __th_20 = cons([sym("lbl"), ".La_aeadp_aux"], __th_19);
      const __th_21 = cons([sym("ldr-x"), 10n, 9n, 0n], __th_20);
      const __th_22 = cons([sym("ldr-x"), 11n, 9n, 8n], __th_21);
      const __th_23 = cons([sym("add-i"), 9n, 9n, 16n], __th_22);
      const __th_24 = cons([sym("cbz"), 10n, ".La_aeadp_ret"], __th_23);
      const __th_25 = cons([sym("cmp-i"), 10n, 16n], __th_24);
      const __th_26 = cons([sym("bcond"), "ne", ".La_aeadp_aux"], __th_25);
      const __th_27 = cons([sym("tbz"), 11n, 3n, ".La_aeadp_ret"], __th_26);
      const __th_28 = cons([sym("tbz"), 11n, 4n, ".La_aeadp_ret"], __th_27);
      const __th_29 = cons([sym("movz"), 0n, 3n, 0n], __th_28);
      const __th_30 = cons([sym("lbl"), ".La_aeadp_ret"], __th_29);
      const __th_31 = cons([sym("add-i"), 31n, 31n, 32n], __th_30);
      const __th_32 = cons([sym("str-x"), 31n, 28n, 224n], __th_31);
      return cons([sym("ret")], __th_32);
    })()
  );
}

/** Hand-written AArch64 IR for the `a64-aead-hw` runtime stub `fname`, labelled `lbl`; raises for unknown names. */
export function xaA64AeadLeafIr(fname: unknown, lbl: unknown): unknown {
  if (al_equal(fname, "rt_aead_hw_probe")) {
    return xaA64aeProbeIr(lbl);
  } else if (al_equal(fname, "rt_aead_aes128_ecb_hw")) {
    return xaA64aeEcbIr(lbl);
  } else if (al_equal(fname, "rt_aead_aes128_gcm_hw")) {
    return xaA64aeGcmIr(lbl, 10n, ".La_g128");
  } else if (al_equal(fname, "rt_aead_aes256_gcm_hw")) {
    return xaA64aeGcmIr(lbl, 14n, ".La_g256");
  } else {
    throw new Error(("xa-a64-aead-leaf-ir: unknown AEAD leaf " + fname));
  }
}


// [Alien pure view (ts) | 57 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x: any): any => (x ? true : null); // Alien predicates return true or null (nil)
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
function al_mod(a: any, b: any): any { // integer floored modulo: result has the sign of b
  if (typeof a !== "bigint" || typeof b !== "bigint") throw new TypeError("mod expects integer operands");
  if (b === 0n) throw new Error("division by zero");
  const m = a % b;
  return (m !== 0n && (m < 0n) !== (b < 0n)) ? m + b : m;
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
 * Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0. The up-counting
 * frame index x16 = 240 + i < 240 + cnt bounds every stack store to the block (clobbers `src`, `cnt`, x16, x17).
 */
// local
function xaA64aePartial(acc: unknown, lbl: unknown, src: unknown, cnt: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("str-x"), 31n, 31n, 240n], __th_1);
  const __th_3 = cons([sym("str-x"), 31n, 31n, 248n], __th_2);
  const __th_4 = cons([sym("movz"), 16n, 240n, 0n], __th_3);
  const __th_5 = cons([sym("sub-i"), src, src, 240n], __th_4);
  const __th_6 = cons([sym("add-i"), cnt, cnt, 240n], __th_5);
  const __th_7 = cons([sym("lbl"), lbl], __th_6);
  const __th_8 = cons([sym("ldr-rb"), 17n, src, 16n, 0n], __th_7);
  const __th_9 = cons([sym("str-rb"), 17n, 31n, 16n, 0n], __th_8);
  const __th_10 = cons([sym("add-i"), 16n, 16n, 1n], __th_9);
  const __th_11 = cons([sym("cmp-r"), 16n, cnt], __th_10);
  const __th_12 = cons([sym("bcond"), "lo", lbl], __th_11);
  return cons([sym("ldr-q"), 0n, 31n, 240n], __th_12);
}

/**
 * GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
 * `p` must be unique per call site. Clobbers `ptr` and `len` (the partial-block copy leaves them biased, not at
 * the buffer end), so callers reload them before reuse.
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

/**
 * Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. The
 * up-counting frame index x16 = 240 + i < 240 + x11 (x17 = x16 + 32) bounds every stack access to those blocks.
 */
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
    const __th_5 = cons([sym("movz"), 16n, 240n, 0n], __th_4);
    const __th_6 = cons([sym("sub-i"), 10n, 10n, 240n], __th_5);
    const __th_7 = cons([sym("sub-i"), 12n, 12n, 240n], __th_6);
    const __th_8 = cons([sym("add-i"), 11n, 11n, 240n], __th_7);
    const __th_9 = cons([sym("lbl"), (p + "_rlp")], __th_8);
    const __th_10 = cons([sym("ldr-rb"), 13n, 10n, 16n, 0n], __th_9);
    const __th_11 = cons([sym("ldr-rb"), 14n, 31n, 16n, 0n], __th_10);
    const __th_12 = cons([sym("eor-r"), 13n, 13n, 14n], __th_11);
    const __th_13 = cons([sym("str-rb"), 13n, 12n, 16n, 0n], __th_12);
    const __th_14 = cons([sym("add-i"), 17n, 16n, 32n], __th_13);
    const __th_15 = cons([sym("str-rb"), 13n, 31n, 17n, 0n], __th_14);
    const __th_16 = cons([sym("add-i"), 16n, 16n, 1n], __th_15);
    const __th_17 = cons([sym("cmp-r"), 16n, 11n], __th_16);
    const __th_18 = cons([sym("bcond"), "lo", (p + "_rlp")], __th_17);
    const __th_19 = cons([sym("cbnz"), 9n, (p + "_ok")], __th_18);
    return cons([sym("ldr-q"), 0n, 31n, 272n], __th_19);
  })();
  const __th_1 = xaA64aeHash1(a0);
  const __th_2 = cons([sym("lbl"), (p + "_pdone")], __th_1);
  return cons([sym("cbnz"), 9n, (p + "_ok")], __th_2);
}

/**
 * Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue, which
 * restores d8..d15 and then zeroes v0..v7, v16..v31 and the key schedule / scratch frame [sp + 0, 288).
 */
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
  const __th_23 = xaA64aeWipeTail(288n, __th_22);
  const __th_24 = cons([sym("add-i"), 31n, 31n, 352n], __th_23);
  const __th_25 = cons([sym("str-x"), 31n, 28n, 224n], __th_24);
  return cons([sym("ret")], __th_25);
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

/**
 * Zero v0..v7 and v16..v31, then store v0 over the frame `[sp + 0, n)` (round keys and scratch blocks), so no key
 * schedule, keystream or GHASH state survives a leaf's return.
 */
// local
function xaA64aeWipeTail(n: unknown, acc: unknown): unknown {
  return xaA64aeWipeFrame(xaA64aeZeroVregs(acc, [
    0n,
    1n,
    2n,
    3n,
    4n,
    5n,
    6n,
    7n,
    16n,
    17n,
    18n,
    19n,
    20n,
    21n,
    22n,
    23n,
    24n,
    25n,
    26n,
    27n,
    28n,
    29n,
    30n,
    31n
  ]), 0n, n);
}

/** Emit zero stores of v0 over `[sp + off, n)` in 16-byte steps. */
// local
function xaA64aeWipeFrame(acc: unknown, off: unknown, n: unknown): unknown {
  if ((off >= n)) {
    return acc;
  } else {
    return xaA64aeWipeFrame(cons([sym("str-q"), 0n, 31n, off], acc), (off + 16n), n);
  }
}

/**
 * Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only; the
 * registers and the 176-byte key schedule frame are zeroed before return).
 */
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
      const __th_4 = xaA64aeWipeTail(176n, __th_3);
      const __th_5 = cons([sym("add-i"), 31n, 31n, 176n], __th_4);
      const __th_6 = cons([sym("movz"), 0n, 0n, 0n], __th_5);
      const __th_7 = cons([sym("str-x"), 31n, 28n, 224n], __th_6);
      return cons([sym("ret")], __th_7);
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
 * Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, bit 5 (32) = NEON ChaCha20 keystream leaf
 * (baseline Advanced SIMD), bit 1 (2) = AESE + PMULL usable. Walks the saved envp (an exact `ALIEN_NO_HW_AEAD=1`
 * forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and 4 (PMULL). A zero `rt_cli_envp` (C-main
 * embeddings) reports the portable path.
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
      const __th_9 = cons([sym("cbz"), 10n, ".La_aeadp_aux0"], __th_8);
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
      const __th_20 = cons([sym("lbl"), ".La_aeadp_aux0"], __th_19);
      const __th_21 = cons([sym("movz"), 0n, 33n, 0n], __th_20);
      const __th_22 = cons([sym("lbl"), ".La_aeadp_aux"], __th_21);
      const __th_23 = cons([sym("ldr-x"), 10n, 9n, 0n], __th_22);
      const __th_24 = cons([sym("ldr-x"), 11n, 9n, 8n], __th_23);
      const __th_25 = cons([sym("add-i"), 9n, 9n, 16n], __th_24);
      const __th_26 = cons([sym("cbz"), 10n, ".La_aeadp_ret"], __th_25);
      const __th_27 = cons([sym("cmp-i"), 10n, 16n], __th_26);
      const __th_28 = cons([sym("bcond"), "ne", ".La_aeadp_aux"], __th_27);
      const __th_29 = cons([sym("tbz"), 11n, 3n, ".La_aeadp_ret"], __th_28);
      const __th_30 = cons([sym("tbz"), 11n, 4n, ".La_aeadp_ret"], __th_29);
      const __th_31 = cons([sym("movz"), 0n, 35n, 0n], __th_30);
      const __th_32 = cons([sym("lbl"), ".La_aeadp_ret"], __th_31);
      const __th_33 = cons([sym("add-i"), 31n, 31n, 32n], __th_32);
      const __th_34 = cons([sym("str-x"), 31n, 28n, 224n], __th_33);
      return cons([sym("ret")], __th_34);
    })()
  );
}

/** Emit `x = rotl(x, n)` on 4 lanes through the temporary `t` (rotate by 16 is one REV32 on halfwords). */
// local
function xaA64ccRot(acc: unknown, x: unknown, t: unknown, n: unknown): unknown {
  if ((n === 16n)) {
    return cons([sym("v-rev32-h"), x, x], acc);
  } else {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-shl-s4"), t, x, n], __th_1);
    const __th_3 = cons([sym("v-sri-s4"), t, x, (32n - n)], __th_2);
    return cons([sym("v-mov"), x, t], __th_3);
  }
}

/** Emit `w[x] += w[y]` (4 lanes) for every quarter round in `qs`. */
// local
function xaA64ccAdds(acc: unknown, qs: unknown, x: unknown, y: unknown): unknown {
  if ((qs === null)) {
    return acc;
  } else {
    return xaA64ccAdds(cons([sym("v-add"), sym("s4"), nth(x, head(qs)), nth(x, head(qs)), nth(y, head(qs))], acc), tail(qs), x, y);
  }
}

/** Emit `w[z] ^= w[x]` for every quarter round in `qs`. */
// local
function xaA64ccEors(acc: unknown, qs: unknown, z: unknown, x: unknown): unknown {
  if ((qs === null)) {
    return acc;
  } else {
    return xaA64ccEors(cons([sym("v-eor"), nth(z, head(qs)), nth(z, head(qs)), nth(x, head(qs))], acc), tail(qs), z, x);
  }
}

/** Rotate word `z` of every quarter round in `qs` by `n`, each through its own temporary from v`t`. */
// local
function xaA64ccRots(acc: unknown, qs: unknown, z: unknown, n: unknown, t: unknown): unknown {
  if ((qs === null)) {
    return acc;
  } else {
    return xaA64ccRots(xaA64ccRot(acc, nth(z, head(qs)), t, n), tail(qs), z, n, (t + 1n));
  }
}

/**
 * Emit one ChaCha20 step `w[x] += w[y]; w[z] ^= w[x]; w[z] <<<= n` for every quarter round in `qs` (temporaries
 * v16..v19).
 */
// local
function xaA64ccStep(acc: unknown, qs: unknown, x: unknown, y: unknown, z: unknown, n: unknown): unknown {
  return xaA64ccRots(xaA64ccEors(xaA64ccAdds(acc, qs, x, y), qs, z, x), qs, z, n, 16n);
}

/** Emit the 4 quarter rounds `qs` (each (a b c d) word registers) interleaved step by step. */
// local
function xaA64ccQr4(acc: unknown, qs: unknown): unknown {
  const a0 = xaA64ccStep(acc, qs, 0n, 1n, 3n, 16n);
  const a1 = xaA64ccStep(a0, qs, 2n, 3n, 1n, 12n);
  const a2 = xaA64ccStep(a1, qs, 0n, 1n, 3n, 8n);
  return xaA64ccStep(a2, qs, 2n, 3n, 1n, 7n);
}

/** Emit one double round: 4 column quarter rounds, then 4 diagonal ones. */
// local
function xaA64ccDround(acc: unknown): unknown {
  return xaA64ccQr4(xaA64ccQr4(acc, [[0n, 4n, 8n, 12n], [1n, 5n, 9n, 13n], [2n, 6n, 10n, 14n], [3n, 7n, 11n, 15n]]), [[0n, 5n, 10n, 15n], [1n, 6n, 11n, 12n], [2n, 7n, 8n, 13n], [3n, 4n, 9n, 14n]]);
}

/** Emit `[sp + off] = splat(w9)` through v16. */
// local
function xaA64ccSplat(acc: unknown, off: unknown): unknown {
  const __th_1 = acc;
  const __th_2 = cons([sym("v-dup-gpr"), sym("s4"), 16n, 9n], __th_1);
  return cons([sym("str-q"), 16n, 31n, off], __th_2);
}

/** Emit the splats of the 32-bit words at `[base + 4 i]`, i = 0.., into frame slots from `off`. */
// local
function xaA64ccSplatWords(acc: unknown, base: unknown, i: unknown, n: unknown, off: unknown): unknown {
  if ((i >= n)) {
    return acc;
  } else {
    return xaA64ccSplatWords(xaA64ccSplat(cons([sym("ldr-w"), 9n, base, (4n * i)], acc), (off + (16n * i))), base, (i + 1n), n, off);
  }
}

/** Emit the sigma constant splats into frame slots 0..3. */
// local
function xaA64ccSigma(acc: unknown, ws: unknown, i: unknown): unknown {
  if ((ws === null)) {
    return acc;
  } else {
    return xaA64ccSigma(xaA64ccSplat(xaBeA64EmitImm64Onto(9n, head(ws), acc), (16n * i)), tail(ws), (i + 1n));
  }
}

/** Emit the frame setup: sigma, key, counter lanes (c, c + 1, c + 2, c + 3), nonce and the counter step (x15 = ctx). */
// local
function xaA64ccSetup(acc: unknown): unknown {
  const a0 = xaA64ccSigma(acc, [1634760805n, 857760878n, 2036477234n, 1797285236n], 0n);
  const a1 = xaA64ccSplatWords(cons([sym("ldr-x"), 10n, 15n, 0n], a0), 10n, 0n, 8n, 64n);
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("ldr-w"), 9n, 15n, 16n], __th_1);
    const __th_3 = cons([sym("v-dup-gpr"), sym("s4"), 16n, 9n], __th_2);
    const __th_4 = cons([sym("v-movi0"), 17n], __th_3);
    const __th_5 = cons([sym("movz"), 10n, 1n, 0n], __th_4);
    const __th_6 = cons([sym("v-ins-s"), 17n, 10n, 1n], __th_5);
    const __th_7 = cons([sym("movz"), 10n, 2n, 0n], __th_6);
    const __th_8 = cons([sym("v-ins-s"), 17n, 10n, 2n], __th_7);
    const __th_9 = cons([sym("movz"), 10n, 3n, 0n], __th_8);
    const __th_10 = cons([sym("v-ins-s"), 17n, 10n, 3n], __th_9);
    const __th_11 = cons([sym("v-add"), sym("s4"), 16n, 16n, 17n], __th_10);
    return cons([sym("str-q"), 16n, 31n, 192n], __th_11);
  })();
  const a3 = xaA64ccSplatWords(cons([sym("ldr-x"), 10n, 15n, 8n], a2), 10n, 0n, 3n, 208n);
  return xaA64ccSplat(cons([sym("movz"), 9n, 4n, 0n], a3), 256n);
}

/** Emit `v_i (+)= [sp + 16 i]` for words i..15: a load when `add` is nil, else a feed-forward add through v16. */
// local
function xaA64ccWords(acc: unknown, i: unknown, add: unknown): unknown {
  if ((i > 15n)) {
    return acc;
  } else {
    return xaA64ccWords((
      al_truthy(add)
        ? (() => {
          const __th_1 = acc;
          const __th_2 = cons([sym("ldr-q"), 16n, 31n, (16n * i)], __th_1);
          return cons([sym("v-add"), sym("s4"), i, i, 16n], __th_2);
        })()
        : cons([sym("ldr-q"), i, 31n, (16n * i)], acc)
    ), (i + 1n), add);
  }
}

/** Emit the XOR + store of block rows v(20 + b), b = 0..3, at byte offset `64 b + off`. */
// local
function xaA64ccOutRows(acc: unknown, off: unknown, b: unknown): unknown {
  if ((b > 3n)) {
    return acc;
  } else {
    return xaA64ccOutRows((() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("ldr-q"), 24n, 10n, (off + (64n * b))], __th_1);
      const __th_3 = cons([sym("v-eor"), 24n, 24n, (20n + b)], __th_2);
      return cons([sym("str-q"), 24n, 11n, (off + (64n * b))], __th_3);
    })(), off, (b + 1n));
  }
}

/** Emit the transpose of words 4g..4g+3 into 4 block rows and their XOR into `[x11 + 64 b + 16 g]` from `[x10 ..]`. */
// local
function xaA64ccOutGroup(acc: unknown, g: unknown): unknown {
  const w = (4n * g);
  const off = (16n * g);
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("v-zip1-s4"), 16n, w, (w + 1n)], __th_1);
    const __th_3 = cons([sym("v-zip2-s4"), 17n, w, (w + 1n)], __th_2);
    const __th_4 = cons([sym("v-zip1-s4"), 18n, (w + 2n), (w + 3n)], __th_3);
    const __th_5 = cons([sym("v-zip2-s4"), 19n, (w + 2n), (w + 3n)], __th_4);
    const __th_6 = cons([sym("v-zip1-d"), 20n, 16n, 18n], __th_5);
    const __th_7 = cons([sym("v-zip2-d"), 21n, 16n, 18n], __th_6);
    const __th_8 = cons([sym("v-zip1-d"), 22n, 17n, 19n], __th_7);
    return cons([sym("v-zip2-d"), 23n, 17n, 19n], __th_8);
  })();
  return xaA64ccOutRows(a0, off, 0n);
}

/** Emit zero stores of v16 over the 288-byte frame from `[sp + off]`. */
// local
function xaA64ccWipe(acc: unknown, off: unknown): unknown {
  if ((off >= 288n)) {
    return acc;
  } else {
    return xaA64ccWipe(cons([sym("str-q"), 16n, 31n, off], acc), (off + 16n));
  }
}

/** Emit `rt_aead_chacha20_avx2` (AArch64 NEON keystream contract) at label `lbl`. */
// local
function xaA64ccIr(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("ldr-x"), 12n, 0n, 32n], __th_1);
    const __th_3 = cons([sym("cmp-i"), 12n, 256n], __th_2);
    const __th_4 = cons([sym("bcond"), "lo", ".La_cc_zero"], __th_3);
    const __th_5 = cons([sym("ldr-x"), 9n, 0n, 16n], __th_4);
    const __th_6 = cons([sym("movz"), 10n, 1n, 2n], __th_5);
    const __th_7 = cons([sym("cmp-r"), 9n, 10n], __th_6);
    const __th_8 = cons([sym("bcond"), "hs", ".La_cc_zero"], __th_7);
    const __th_9 = cons([sym("sub-r"), 10n, 10n, 9n], __th_8);
    const __th_10 = cons([sym("ubfm"), 10n, 10n, 58n, 57n], __th_9);
    const __th_11 = cons([sym("cmp-r"), 12n, 10n], __th_10);
    const __th_12 = cons([sym("bcond"), "hi", ".La_cc_zero"], __th_11);
    const __th_13 = cons([sym("sub-i"), 31n, 31n, 352n], __th_12);
    const __th_14 = cons([sym("stp-d-off"), 8n, 9n, 31n, 36n], __th_13);
    const __th_15 = cons([sym("stp-d-off"), 10n, 11n, 31n, 38n], __th_14);
    const __th_16 = cons([sym("stp-d-off"), 12n, 13n, 31n, 40n], __th_15);
    const __th_17 = cons([sym("stp-d-off"), 14n, 15n, 31n, 42n], __th_16);
    return cons([sym("mov-rr"), 15n, 0n], __th_17);
  })();
  const a1 = (() => {
    const __th_1 = xaA64ccSetup(a0);
    const __th_2 = cons([sym("ldr-x"), 10n, 15n, 24n], __th_1);
    const __th_3 = cons([sym("ldr-x"), 11n, 15n, 40n], __th_2);
    const __th_4 = cons([sym("movz"), 13n, 0n, 0n], __th_3);
    const __th_5 = cons([sym("lbl"), ".La_cc_lp"], __th_4);
    const __th_6 = cons([sym("cmp-i"), 12n, 256n], __th_5);
    return cons([sym("bcond"), "lo", ".La_cc_done"], __th_6);
  })();
  const a2 = (() => {
    const __th_1 = xaA64ccDround((() => {
      const __th_1 = xaA64ccWords(a1, 0n, null);
      const __th_2 = cons([sym("movz"), 14n, 10n, 0n], __th_1);
      return cons([sym("lbl"), ".La_cc_rnd"], __th_2);
    })());
    const __th_2 = cons([sym("sub-i"), 14n, 14n, 1n], __th_1);
    return cons([sym("cbnz"), 14n, ".La_cc_rnd"], __th_2);
  })();
  const a3 = xaA64ccOutGroup(xaA64ccOutGroup(xaA64ccOutGroup(xaA64ccOutGroup(xaA64ccWords(a2, 0n, true), 0n), 1n), 2n), 3n);
  const a4 = (() => {
    const __th_1 = a3;
    const __th_2 = cons([sym("ldr-q"), 16n, 31n, 192n], __th_1);
    const __th_3 = cons([sym("ldr-q"), 17n, 31n, 256n], __th_2);
    const __th_4 = cons([sym("v-add"), sym("s4"), 16n, 16n, 17n], __th_3);
    const __th_5 = cons([sym("str-q"), 16n, 31n, 192n], __th_4);
    const __th_6 = cons([sym("add-i"), 10n, 10n, 256n], __th_5);
    const __th_7 = cons([sym("add-i"), 11n, 11n, 256n], __th_6);
    const __th_8 = cons([sym("sub-i"), 12n, 12n, 256n], __th_7);
    const __th_9 = cons([sym("add-i"), 13n, 13n, 256n], __th_8);
    const __th_10 = cons([sym("b"), ".La_cc_lp"], __th_9);
    const __th_11 = cons([sym("lbl"), ".La_cc_done"], __th_10);
    return cons([sym("v-movi0"), 16n], __th_11);
  })();
  return reverse(
    (() => {
      const __th_1 = xaA64aeZeroVregs(xaA64ccWipe(a4, 0n), [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 17n, 18n, 19n, 20n, 21n, 22n, 23n, 24n]);
      const __th_2 = cons([sym("ldp-d-off"), 8n, 9n, 31n, 36n], __th_1);
      const __th_3 = cons([sym("ldp-d-off"), 10n, 11n, 31n, 38n], __th_2);
      const __th_4 = cons([sym("ldp-d-off"), 12n, 13n, 31n, 40n], __th_3);
      const __th_5 = cons([sym("ldp-d-off"), 14n, 15n, 31n, 42n], __th_4);
      const __th_6 = cons([sym("add-i"), 31n, 31n, 352n], __th_5);
      const __th_7 = cons([sym("mov-rr"), 0n, 13n], __th_6);
      const __th_8 = cons([sym("str-x"), 31n, 28n, 224n], __th_7);
      const __th_9 = cons([sym("ret")], __th_8);
      const __th_10 = cons([sym("lbl"), ".La_cc_zero"], __th_9);
      const __th_11 = cons([sym("movz"), 0n, 0n, 0n], __th_10);
      const __th_12 = cons([sym("str-x"), 31n, 28n, 224n], __th_11);
      return cons([sym("ret")], __th_12);
    })()
  );
}

/** Rotating working-state register roles (i0 i1 i2 i3 i4) of double round `d` (period 5). */
// local
function xaA64aeSha512Roles(d: unknown): unknown {
  return nth(
    al_mod(d, 5n),
    [
      [0n, 1n, 2n, 3n, 4n],
      [3n, 0n, 4n, 2n, 1n],
      [2n, 3n, 1n, 4n, 0n],
      [4n, 2n, 0n, 1n, 3n],
      [1n, 4n, 3n, 0n, 2n]
    ]
  );
}

/** Message register holding words 2(d + k) and 2(d + k) + 1. */
// local
function xaA64aeSha512Wreg(d: unknown, k: unknown): unknown {
  return (24n + al_mod((d + k), 8n));
}

/**
 * Emit double round `d` (rounds 2d, 2d + 1): add K + W, SHA512H / SHA512H2, and for d < 32 the SHA512SU0 / SHA512SU1
 * expansion of the message pair used 8 double rounds later (K table base in x4).
 */
// local
function xaA64aeSha512Dround(acc: unknown, d: unknown): unknown {
  const r = xaA64aeSha512Roles(d);
  const i0 = nth(0n, r);
  const i1 = nth(1n, r);
  const i2 = nth(2n, r);
  const i3 = nth(3n, r);
  const i4 = nth(4n, r);
  const w0 = xaA64aeSha512Wreg(d, 0n);
  const w1 = xaA64aeSha512Wreg(d, 1n);
  const w2 = xaA64aeSha512Wreg(d, 7n);
  const w3 = xaA64aeSha512Wreg(d, 4n);
  const w4 = xaA64aeSha512Wreg(d, 5n);
  const su = al_bool((d < 32n));
  const a0 = (() => {
    const __th_1 = acc;
    const __th_2 = cons([sym("ldr-q"), 16n, 4n, (16n * d)], __th_1);
    const __th_3 = cons([sym("v-add"), sym("d2"), 5n, 16n, w0], __th_2);
    const __th_4 = cons([sym("v-ext"), 6n, i2, i3, 8n], __th_3);
    const __th_5 = cons([sym("v-ext"), 5n, 5n, 5n, 8n], __th_4);
    const __th_6 = cons([sym("v-ext"), 7n, i1, i2, 8n], __th_5);
    return cons([sym("v-add"), sym("d2"), i3, i3, 5n], __th_6);
  })();
  const a1 = (
    al_truthy(su)
      ? (() => {
        const __th_1 = a0;
        const __th_2 = cons([sym("v-ext"), 5n, w3, w4, 8n], __th_1);
        return cons([sym("v-sha512su0"), w0, w1], __th_2);
      })()
      : a0
  );
  const a2 = cons([sym("v-sha512h"), i3, 6n, 7n], a1);
  const a3 = (al_truthy(su) ? cons([sym("v-sha512su1"), w0, w2, 5n], a2) : a2);
  const __th_1 = a3;
  const __th_2 = cons([sym("v-add"), sym("d2"), i4, i1, i3], __th_1);
  return cons([sym("v-sha512h2"), i3, i1, i0], __th_2);
}

/** Emit double rounds d..39. */
// local
function xaA64aeSha512Drounds(acc: unknown, d: unknown): unknown {
  if ((d > 39n)) {
    return acc;
  } else {
    return xaA64aeSha512Drounds(xaA64aeSha512Dround(acc, d), (d + 1n));
  }
}

/** Load message pair i..7 from `[x1 + 16 i]` into v(24 + i) and byte-reverse each 64-bit word. */
// local
function xaA64aeLoadWq(acc: unknown, i: unknown): unknown {
  if ((i > 7n)) {
    return acc;
  } else {
    return xaA64aeLoadWq((() => {
      const __th_1 = acc;
      const __th_2 = cons([sym("ldr-q"), (24n + i), 1n, (16n * i)], __th_1);
      return cons([sym("v-rev64"), (24n + i), (24n + i)], __th_2);
    })(), (i + 1n));
  }
}

/** Emit `movi vN.2d, #0` for each register in `regs`. */
// local
function xaA64aeZeroVregs(acc: unknown, regs: unknown): unknown {
  if ((regs === null)) {
    return acc;
  } else {
    return xaA64aeZeroVregs(cons([sym("v-movi0"), head(regs)], acc), tail(regs));
  }
}

/** Emit `rt_sha512_blocks_hw` at label `lbl`; the scratch vector registers are zeroed before return. */
// local
function xaA64aeSha512Ir(lbl: unknown): unknown {
  const a0 = (() => {
    const __th_1 = [[sym("lbl"), lbl]];
    const __th_2 = cons([sym("ldr-q"), 20n, 0n, 0n], __th_1);
    const __th_3 = cons([sym("ldr-q"), 21n, 0n, 16n], __th_2);
    const __th_4 = cons([sym("ldr-q"), 22n, 0n, 32n], __th_3);
    const __th_5 = cons([sym("ldr-q"), 23n, 0n, 48n], __th_4);
    const __th_6 = cons([sym("mov-rr"), 4n, 3n], __th_5);
    return cons([sym("lbl"), ".La_sha512_blk"], __th_6);
  })();
  const a1 = xaA64aeLoadWq(a0, 0n);
  const a2 = (() => {
    const __th_1 = a1;
    const __th_2 = cons([sym("add-i"), 1n, 1n, 128n], __th_1);
    const __th_3 = cons([sym("v-mov"), 0n, 20n], __th_2);
    const __th_4 = cons([sym("v-mov"), 1n, 21n], __th_3);
    const __th_5 = cons([sym("v-mov"), 2n, 22n], __th_4);
    return cons([sym("v-mov"), 3n, 23n], __th_5);
  })();
  const a3 = (() => {
    const __th_1 = xaA64aeSha512Drounds(a2, 0n);
    const __th_2 = cons([sym("v-add"), sym("d2"), 20n, 20n, 0n], __th_1);
    const __th_3 = cons([sym("v-add"), sym("d2"), 21n, 21n, 1n], __th_2);
    const __th_4 = cons([sym("v-add"), sym("d2"), 22n, 22n, 2n], __th_3);
    const __th_5 = cons([sym("v-add"), sym("d2"), 23n, 23n, 3n], __th_4);
    const __th_6 = cons([sym("sub-i"), 2n, 2n, 1n], __th_5);
    const __th_7 = cons([sym("cbnz"), 2n, ".La_sha512_blk"], __th_6);
    const __th_8 = cons([sym("str-q"), 20n, 0n, 0n], __th_7);
    const __th_9 = cons([sym("str-q"), 21n, 0n, 16n], __th_8);
    const __th_10 = cons([sym("str-q"), 22n, 0n, 32n], __th_9);
    return cons([sym("str-q"), 23n, 0n, 48n], __th_10);
  })();
  return reverse(
    (() => {
      const __th_1 = xaA64aeZeroVregs(a3, [0n, 1n, 2n, 3n, 4n, 5n, 6n, 7n, 16n, 20n, 21n, 22n, 23n, 24n, 25n, 26n, 27n, 28n, 29n, 30n, 31n]);
      const __th_2 = cons([sym("movz"), 0n, 1n, 0n], __th_1);
      const __th_3 = cons([sym("str-x"), 31n, 28n, 224n], __th_2);
      return cons([sym("ret")], __th_3);
    })()
  );
}

/**
 * Emit `rt_sha512_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = SHA512H usable. Walks the saved envp (an
 * exact `ALIEN_NO_HW_SHA=1` forces 1) and then the auxv after it for AT_HWCAP (16) bit 21 (SHA512).
 */
// local
function xaA64aeShaProbeIr(lbl: unknown): unknown {
  const a0 = xaA64aeStackStr(cons([sym("sub-i"), 31n, 31n, 32n], [[sym("lbl"), lbl]]), "ALIEN_NO_HW_SHA=1", 0n);
  return reverse(
    (() => {
      const __th_1 = a0;
      const __th_2 = cons([sym("adr-lbl"), 9n, "rt_cli_envp"], __th_1);
      const __th_3 = cons([sym("ldr-x"), 9n, 9n, 0n], __th_2);
      const __th_4 = cons([sym("movz"), 0n, 1n, 0n], __th_3);
      const __th_5 = cons([sym("cbz"), 9n, ".La_shap_ret"], __th_4);
      const __th_6 = cons([sym("lbl"), ".La_shap_env"], __th_5);
      const __th_7 = cons([sym("ldr-x"), 10n, 9n, 0n], __th_6);
      const __th_8 = cons([sym("add-i"), 9n, 9n, 8n], __th_7);
      const __th_9 = cons([sym("cbz"), 10n, ".La_shap_aux"], __th_8);
      const __th_10 = cons([sym("add-i"), 11n, 31n, 0n], __th_9);
      const __th_11 = cons([sym("lbl"), ".La_shap_cmp"], __th_10);
      const __th_12 = cons([sym("ldr-b"), 12n, 10n, 0n], __th_11);
      const __th_13 = cons([sym("ldr-b"), 13n, 11n, 0n], __th_12);
      const __th_14 = cons([sym("cmp-r"), 12n, 13n], __th_13);
      const __th_15 = cons([sym("bcond"), "ne", ".La_shap_env"], __th_14);
      const __th_16 = cons([sym("cbz"), 13n, ".La_shap_ret"], __th_15);
      const __th_17 = cons([sym("add-i"), 10n, 10n, 1n], __th_16);
      const __th_18 = cons([sym("add-i"), 11n, 11n, 1n], __th_17);
      const __th_19 = cons([sym("b"), ".La_shap_cmp"], __th_18);
      const __th_20 = cons([sym("lbl"), ".La_shap_aux"], __th_19);
      const __th_21 = cons([sym("ldr-x"), 10n, 9n, 0n], __th_20);
      const __th_22 = cons([sym("ldr-x"), 11n, 9n, 8n], __th_21);
      const __th_23 = cons([sym("add-i"), 9n, 9n, 16n], __th_22);
      const __th_24 = cons([sym("cbz"), 10n, ".La_shap_ret"], __th_23);
      const __th_25 = cons([sym("cmp-i"), 10n, 16n], __th_24);
      const __th_26 = cons([sym("bcond"), "ne", ".La_shap_aux"], __th_25);
      const __th_27 = cons([sym("tbz"), 11n, 21n, ".La_shap_ret"], __th_26);
      const __th_28 = cons([sym("movz"), 0n, 3n, 0n], __th_27);
      const __th_29 = cons([sym("lbl"), ".La_shap_ret"], __th_28);
      const __th_30 = cons([sym("add-i"), 31n, 31n, 32n], __th_29);
      const __th_31 = cons([sym("str-x"), 31n, 28n, 224n], __th_30);
      return cons([sym("ret")], __th_31);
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
  } else if (al_equal(fname, "rt_aead_chacha20_avx2")) {
    return xaA64ccIr(lbl);
  } else if (al_equal(fname, "rt_sha512_hw_probe")) {
    return xaA64aeShaProbeIr(lbl);
  } else if (al_equal(fname, "rt_sha512_blocks_hw")) {
    return xaA64aeSha512Ir(lbl);
  } else {
    throw new Error(("xa-a64-aead-leaf-ir: unknown AEAD leaf " + fname));
  }
}


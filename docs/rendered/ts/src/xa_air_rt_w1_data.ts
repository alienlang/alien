// [Alien pure view (ts) | 87 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s: string): symbol => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_str = (x: any): string => (typeof x === "symbol" ? (Symbol.keyFor(x) ?? x.description ?? "") : (x === null ? "nil" : (x === true ? "t" : (x === false ? "nil" : String(x))))); // str: symbols by name, nil/bool as nil/t, integers without n
const al_truthy = (x: any) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_eq = (a: any, b: any): any => (a === b ? true : null); // eq: identity (numbers by value; returns true or null)
function al_equal(a: any, b: any): any { // equal: structural (NaN != NaN even in shared containers); returns true or null
  if (a === null || typeof a !== "object") return a === b ? true : null;
  if (b === null || typeof b !== "object") return null;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(k, k) === true && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a.constructor !== b.constructor) return null;
  const ka = Object.keys(a), kb = Object.keys(b);
  return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
}
function al_idx(i: any): number { // integer index (BigInt) -> JS Number for array/string access; a float index is an error as in Alien
  if (typeof i !== "bigint") throw new TypeError("index must be an integer");
  return Number(i);
}
function al_vec_ref(v: any, i: any): any { // negative i counts from the end; out of range is an error
  const k = i < 0 ? v.length + al_idx(i) : al_idx(i);
  if (k < 0 || k >= v.length) throw new Error("Index out of bounds");
  return (v instanceof Uint8Array || v instanceof Int32Array) ? BigInt(v[k]) : v[k]; // integer-typed arrays hold Numbers: widen to BigInt
}
const al_wrap = (x: any): any => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/** Look up `key` in parallel lists `keys`/`vals`, returning `(t . val)` or `nil`. */
// local
function xaAirRtTmplLookup(key: unknown, keys: unknown, vals: unknown): unknown {
  if (((keys === null) || (vals === null))) {
    return null;
  } else if (al_eq(head(keys), key)) {
    return cons(true, head(vals));
  } else {
    return xaAirRtTmplLookup(key, tail(keys), tail(vals));
  }
}

/** Prepend reversed elements of `xs` onto `acc`. */
// local
function xaAirRtTmplRevPush(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    return xaAirRtTmplRevPush(tail(xs), cons(head(xs), acc));
  }
}

/**
 * Explicit-stack tail-recursive walker for `xa-air-rt-tmpl-subst`.
 * `mode == 0`: walk list spine `xs`, accumulating reversed results in `acc`.
 * `mode == 1`: resume parent frame on `stk` with completed child value `xs`.
 */
// local
function xaAirRtTmplSubstLoop(mode: unknown, xs: unknown, keys: unknown, vals: unknown, acc: unknown, stk: unknown): unknown {
  if (al_eq(mode, 1n)) {
    if ((stk === null)) {
      return xs;
    } else {
      const fr = head(stk);
      return xaAirRtTmplSubstLoop(0n, head(fr), keys, vals, cons(xs, tail(fr)), tail(stk));
    }
  } else {
    if ((xs === null)) {
      return xaAirRtTmplSubstLoop(1n, reverse(acc), keys, vals, null, stk);
    } else if ((!pairp(xs))) {
      const hit = (symbolp(xs) ? xaAirRtTmplLookup(xs, keys, vals) : null);
      const tail_2 = ((hit === null) ? xs : tail(hit));
      return xaAirRtTmplSubstLoop(1n, xaAirRtTmplRevPush(acc, tail_2), keys, vals, null, stk);
    } else {
      const h = head(xs);
      const tl = tail(xs);
      if ((pairp(h) && al_eq(head(h), sym("$@")) && pairp(tail(h)) && (tail(tail(h)) === null))) {
        const hit = xaAirRtTmplLookup(head(tail(h)), keys, vals);
        if ((hit === null)) {
          return xaAirRtTmplSubstLoop(0n, tl, keys, vals, cons(h, acc), stk);
        } else {
          return xaAirRtTmplSubstLoop(0n, tl, keys, vals, xaAirRtTmplRevPush(tail(hit), acc), stk);
        }
      } else if (pairp(h)) {
        return xaAirRtTmplSubstLoop(0n, h, keys, vals, null, cons(cons(tl, acc), stk));
      } else if (symbolp(h)) {
        const hit = xaAirRtTmplLookup(h, keys, vals);
        return xaAirRtTmplSubstLoop(0n, tl, keys, vals, cons(((hit === null) ? h : tail(hit)), acc), stk);
      } else {
        return xaAirRtTmplSubstLoop(0n, tl, keys, vals, cons(h, acc), stk);
      }
    }
  }
}

/**
 * Instantiate static quoted S-expression template `tmpl` by replacing symbols in `keys` with corresponding
 * values in `vals` and splicing lists at `($@ key)` markers.
 */
export function xaAirRtTmplSubst(tmpl: unknown, keys: unknown, vals: unknown): unknown {
  if (pairp(tmpl)) {
    return xaAirRtTmplSubstLoop(0n, tmpl, keys, vals, null, null);
  } else if (symbolp(tmpl)) {
    const hit = xaAirRtTmplLookup(tmpl, keys, vals);
    if ((hit === null)) {
      return tmpl;
    } else {
      return tail(hit);
    }
  } else {
    return tmpl;
  }
}

/** Direct 1-hole template substitution avoiding `(list ...)` allocation at the call site. */
export function xaAirRtTmplS1(tmpl: unknown, k0: unknown, v0: unknown): unknown {
  return xaAirRtTmplSubst(tmpl, cons(k0, null), cons(v0, null));
}

/** Direct 2-hole template substitution avoiding `(list ...)` allocation at the call site. */
export function xaAirRtTmplS2(tmpl: unknown, keys: unknown, v0: unknown, v1: unknown): unknown {
  return xaAirRtTmplSubst(tmpl, keys, [v0, v1]);
}

/** Direct 3-hole template substitution avoiding `(list ...)` allocation at the call site. */
export function xaAirRtTmplS3(tmpl: unknown, keys: unknown, v0: unknown, v1: unknown, v2: unknown): unknown {
  return xaAirRtTmplSubst(tmpl, keys, [v0, v1, v2]);
}

/** Direct 4-hole template substitution avoiding `(list ...)` allocation at the call site. */
export function xaAirRtTmplS4(tmpl: unknown, keys: unknown, v0: unknown, v1: unknown, v2: unknown, v3: unknown): unknown {
  return xaAirRtTmplSubst(tmpl, keys, [v0, v1, v2, v3]);
}

/**
 * Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
 * so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
 */
export function xaAirRtW1dByteStrsRev(b: unknown, acc: unknown): unknown {
  if ((b < 0n)) {
    return acc;
  } else {
    return xaAirRtW1dByteStrsRev((b - 1n), cons(
      16n,
      cons(
        24n,
        xaAirRtW1dRepRev(0n, 6n, cons(1n, xaAirRtW1dRepRev(0n, 7n, cons(b, xaAirRtW1dRepRev(0n, 7n, acc)))))
      )
    ));
  }
}

/** Tail-recursively encodes 32-bit unsigned integers into reversed little-endian bytes for static tables. */
export function xaAirRtW1dU32sToLeRev(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const w = head(xs);
    const b0 = (w & 255n);
    const b1 = ((w >> 8n) & 255n);
    const b2 = ((w >> 16n) & 255n);
    const b3 = ((w >> 24n) & 255n);
    return xaAirRtW1dU32sToLeRev(tail(xs), cons(b3, cons(b2, cons(b1, cons(b0, acc)))));
  }
}

/** Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes. */
export function xaAirRtW1dU32sToLe(xs: unknown): unknown {
  return reverse(xaAirRtW1dU32sToLeRev(xs, null));
}

/** Single bit-loop computing one entry of the Castagnoli CRC32C (0x82F63B78) lookup table. */
// local
function xaAirRtW1dCrc32cBits(c: unknown, k: unknown): unknown {
  if ((k <= 0n)) {
    return c;
  } else {
    return xaAirRtW1dCrc32cBits((((c & 1n) === 1n) ? ((c >> 1n) ^ 2197175160n) : (c >> 1n)), al_wrap((k - 1n)));
  }
}

/** Builds the base 256-entry Castagnoli CRC32C table T0 in a fresh mutable i64-vec. */
// local
function xaAirRtW1dCrc32cT0(i: unknown, v: unknown): unknown {
  if ((i >= 256n)) {
    return v;
  } else {
    return xaAirRtW1dCrc32cT0(al_wrap((i + 1n)), i64VecSet(v, i, xaAirRtW1dCrc32cBits(i, 8n)));
  }
}

/** Derives slicing-by-8 table T_k from T0 and T_{k-1}. */
// local
function xaAirRtW1dCrc32cNext(t0: unknown, prev: unknown, i: unknown, out: unknown): unknown {
  if ((i >= 256n)) {
    return out;
  } else {
    const p = al_vec_ref(prev, i);
    const nx = (al_vec_ref(t0, (p & 255n)) ^ (p >> 8n));
    return xaAirRtW1dCrc32cNext(t0, prev, al_wrap((i + 1n)), i64VecSet(out, i, nx));
  }
}

/** Appends 256 u32 entries of one CRC32C table in little-endian order onto reversed byte list acc. */
// local
function xaAirRtW1dCrc32cSer(tbl: unknown, i: unknown, acc: unknown): unknown {
  if ((i >= 256n)) {
    return acc;
  } else {
    const w = al_vec_ref(tbl, i);
    const b0 = (w & 255n);
    const b1 = ((w >> 8n) & 255n);
    const b2 = ((w >> 16n) & 255n);
    const b3 = ((w >> 24n) & 255n);
    return xaAirRtW1dCrc32cSer(tbl, al_wrap((i + 1n)), cons(b3, cons(b2, cons(b1, cons(b0, acc)))));
  }
}

/** Builds all 8 slicing-by-8 Castagnoli CRC32C tables (T0..T7, 8192 bytes) for static .rodata. */
// local
function xaAirRtW1dCrc32cS8Loop(t0: unknown, cur: unknown, k: unknown, acc: unknown): unknown {
  const acc1 = xaAirRtW1dCrc32cSer(cur, 0n, acc);
  if ((k >= 7n)) {
    return reverse(acc1);
  } else {
    const nxt = xaAirRtW1dCrc32cNext(t0, cur, 0n, new Array(al_idx(256n)).fill(0n));
    return xaAirRtW1dCrc32cS8Loop(t0, nxt, al_wrap((k + 1n)), acc1);
  }
}

/** Returns the 8192-byte little-endian slicing-by-8 Castagnoli CRC32C table (T0..T7). */
export function xaAirRtW1dCrc32cS8Bytes(): unknown {
  const t0 = xaAirRtW1dCrc32cT0(0n, new Array(al_idx(256n)).fill(0n));
  return xaAirRtW1dCrc32cS8Loop(t0, t0, 0n, null);
}

/** Builds one 8-byte row of rt_d_mask8_idx for 8-bit mask m: set bit positions 0..7 packed first, padded with 0. */
// local
function xaAirRtW1dMask8Row(m: unknown, bit: unknown, cnt: unknown, acc: unknown): unknown {
  if ((bit >= 8n)) {
    return xaAirRtW1dMask8Pad(cnt, acc);
  } else if ((!(((m >> (bit & 63n)) & 1n) === 0n))) {
    return xaAirRtW1dMask8Row(m, al_wrap((bit + 1n)), al_wrap((cnt + 1n)), cons(bit, acc));
  } else {
    return xaAirRtW1dMask8Row(m, al_wrap((bit + 1n)), cnt, acc);
  }
}

/** Pads a reversed mask8 row to 8 bytes with trailing 0s. */
// local
function xaAirRtW1dMask8Pad(cnt: unknown, acc: unknown): unknown {
  if ((cnt >= 8n)) {
    return acc;
  } else {
    return xaAirRtW1dMask8Pad(al_wrap((cnt + 1n)), cons(0n, acc));
  }
}

/** Builds the 2048-byte static LUT rt_d_mask8_idx (256 x 8 bytes) for branchless AVX2 mask unpacking. */
// local
function xaAirRtW1dMask8BytesLoop(m: unknown, acc: unknown): unknown {
  if ((m >= 256n)) {
    return reverse(acc);
  } else {
    return xaAirRtW1dMask8BytesLoop(al_wrap((m + 1n)), xaAirRtW1dMask8Row(m, 0n, 0n, acc));
  }
}

/** Returns the 2048-byte static LUT rt_d_mask8_idx mapping each 8-bit mask to 8 packed lane indices. */
export function xaAirRtW1dMask8Bytes(): unknown {
  return xaAirRtW1dMask8BytesLoop(0n, null);
}

/** Tail-recursively zero-extends 32-bit constants to 64-bit little-endian bytes in reverse order. */
export function xaAirRtW1dU32sToU64LeRev(xs: unknown, acc: unknown): unknown {
  if ((xs === null)) {
    return acc;
  } else {
    const w = head(xs);
    const b0 = (w & 255n);
    const b1 = ((w >> 8n) & 255n);
    const b2 = ((w >> 16n) & 255n);
    const b3 = ((w >> 24n) & 255n);
    return xaAirRtW1dU32sToU64LeRev(tail(xs), cons(0n, cons(0n, cons(0n, cons(0n, cons(b3, cons(b2, cons(b1, cons(b0, acc)))))))));
  }
}

/** Zero-extends SHA-256 round constants to 64-bit little-endian slots for unextended i64 loads. */
export function xaAirRtW1dU32sToU64Le(xs: unknown): unknown {
  return reverse(xaAirRtW1dU32sToU64LeRev(xs, null));
}

/**
 * Generates one unrolled Alien-S v2 SHA-256 compression round, reading bswapped input pairs
 * for rounds 0..15 or expanding the message schedule W[t] on the fly for rounds 16..63.
 */
export function xaAirRtW1dShaRoundForm(idx: unknown, isSched: unknown, stvars: unknown): unknown {
  const va = nth(0n, stvars);
  const vb = nth(1n, stvars);
  const vc = nth(2n, stvars);
  const vd = nth(3n, stvars);
  const ve = nth(4n, stvars);
  const vf = nth(5n, stvars);
  const vg = nth(6n, stvars);
  const vh = nth(7n, stvars);
  const koff = (idx * 8n);
  const wbind = (
    al_truthy(isSched)
      ? (() => {
        const m15 = (-60n + (idx * 4n));
        const m2 = (-8n + (idx * 4n));
        const m16 = (-64n + (idx * 4n));
        const m7 = (-28n + (idx * 4n));
        return xaAirRtTmplSubst([
          [
            sym("x15"),
            sym("i64"),
            [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), sym("$x0")]]
          ],
          [sym("x2"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), sym("$x1")]]],
          [
            sym("w0"),
            sym("i64"),
            [
              sym("+"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), sym("$x2")]],
              [
                sym("xor"),
                [sym("rotr32"), sym("x15"), 7n],
                [sym("rotr32"), sym("x15"), 18n],
                [sym("shr"), sym("x15"), 3n]
              ],
              [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("wp"), sym("$x3")]],
              [
                sym("xor"),
                [sym("rotr32"), sym("x2"), 17n],
                [sym("rotr32"), sym("x2"), 19n],
                [sym("shr"), sym("x2"), 10n]
              ]
            ]
          ],
          [
            sym("t1"),
            sym("i64"),
            [
              sym("+"),
              sym("$x4"),
              [
                sym("xor"),
                [sym("rotr32"), sym("$x5"), 6n],
                [sym("rotr32"), sym("$x5"), 11n],
                [sym("rotr32"), sym("$x5"), 25n]
              ]
            ]
          ]
        ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5")], [m15, m2, m16, m7, vh, ve]);
      })()
      : (() => {
        const wexpr = (al_equal(idx, 0n) ? [sym("shr"), sym("q01"), 32n] : (al_equal(idx, 1n) ? sym("q01") : (al_equal(idx, 2n) ? [sym("shr"), sym("q23"), 32n] : sym("q23"))));
        return xaAirRtTmplS3([
          [sym("w0"), sym("i64"), sym("$x0")],
          [
            sym("t1"),
            sym("i64"),
            [
              sym("+"),
              sym("$x1"),
              [
                sym("xor"),
                [sym("rotr32"), sym("$x2"), 6n],
                [sym("rotr32"), sym("$x2"), 11n],
                [sym("rotr32"), sym("$x2"), 25n]
              ]
            ]
          ]
        ], [sym("$x0"), sym("$x1"), sym("$x2")], wexpr, vh, ve);
      })()
  );
  return xaAirRtTmplSubst([
    sym("let*"),
    sym("$x0"),
    [sym("store"), sym("i32"), sym("wp"), sym("$x1"), [sym("trunc"), sym("i32"), sym("w0")]],
    [
      sym("set!"),
      sym("t1"),
      [
        sym("+"),
        sym("t1"),
        [sym("xor"), sym("$x2"), [sym("and"), sym("$x3"), [sym("xor"), sym("$x4"), sym("$x2")]]]
      ]
    ],
    [
      sym("set!"),
      sym("t1"),
      [sym("+"), sym("t1"), [sym("load"), sym("i64"), sym("kptr"), sym("$x5")], sym("w0")]
    ],
    [sym("set!"), sym("$x6"), [sym("+"), sym("$x6"), sym("t1")]],
    [
      sym("set!"),
      sym("t1"),
      [
        sym("+"),
        sym("t1"),
        [
          sym("xor"),
          [sym("rotr32"), sym("$x7"), 2n],
          [sym("rotr32"), sym("$x7"), 13n],
          [sym("rotr32"), sym("$x7"), 22n]
        ]
      ]
    ],
    [
      sym("set!"),
      sym("$x8"),
      [
        sym("+"),
        sym("t1"),
        [
          sym("or"),
          [sym("and"), sym("$x7"), sym("$x9")],
          [sym("and"), sym("$x10"), [sym("or"), sym("$x7"), sym("$x9")]]
        ]
      ]
    ]
  ], [
    sym("$x0"),
    sym("$x1"),
    sym("$x2"),
    sym("$x3"),
    sym("$x4"),
    sym("$x5"),
    sym("$x6"),
    sym("$x7"),
    sym("$x8"),
    sym("$x9"),
    sym("$x10")
  ], [wbind, (idx * 4n), vg, ve, vf, koff, vd, va, vh, vb, vc]);
}

/** Emits consecutive unrolled SHA-256 round forms while rotating the 8 state variable names each step. */
export function xaAirRtW1dShaRoundsLoop(idx: unknown, n: unknown, isSched: unknown, stvars: unknown, acc: unknown): unknown {
  if ((idx >= n)) {
    return reverse(acc);
  } else {
    const frm = xaAirRtW1dShaRoundForm(idx, isSched, stvars);
    const nst = [
      nth(7n, stvars),
      nth(0n, stvars),
      nth(1n, stvars),
      nth(2n, stvars),
      nth(3n, stvars),
      nth(4n, stvars),
      nth(5n, stvars),
      nth(6n, stvars)
    ];
    return xaAirRtW1dShaRoundsLoop((idx + 1n), n, isSched, nst, cons(frm, acc));
  }
}

/**
 * Constructs the noguard multi-block rt_w1d_sha256_blocks_scalar(st, blk, nblks) routine with 8x-unrolled
 * 64-round compression over a stack-allocated 264-byte message schedule scratch buffer wiped once on exit.
 */
export function xaAirRtW1dSha256BlockRoutine(): unknown {
  const stvars = [sym("a"), sym("b"), sym("c"), sym("d"), sym("e"), sym("f"), sym("g"), sym("h")];
  const stvars4 = [sym("e"), sym("f"), sym("g"), sym("h"), sym("a"), sym("b"), sym("c"), sym("d")];
  const r0_3 = xaAirRtW1dShaRoundsLoop(0n, 4n, null, stvars, null);
  const r4_7 = xaAirRtW1dShaRoundsLoop(0n, 4n, null, stvars4, null);
  const r_sched8 = xaAirRtW1dShaRoundsLoop(0n, 8n, true, stvars, null);
  return xaAirRtTmplS3([
    sym("routine"),
    "rt_w1d_sha256_blocks_scalar",
    [[sym("st"), sym("ptr")], [sym("blk"), sym("i64")], [sym("nblks"), sym("i64")]],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard"), sym("no-tc")],
    [sym("if"), [sym("<="), sym("nblks"), 0n], [sym("ret")]],
    [
      sym("let"),
      [
        [sym("wbuf"), sym("ptr"), [sym("alloca"), 256n]],
        [sym("stslot"), sym("ptr"), [sym("alloca"), 8n]],
        [sym("bp"), sym("ptr"), [sym("i64->ptr"), sym("blk")]],
        [sym("nrem"), sym("i64"), sym("nblks")]
      ],
      [sym("store"), sym("i64"), sym("stslot"), 0n, [sym("ptr->i64"), sym("st")]],
      [
        sym("while"),
        [sym(">"), sym("nrem"), 0n],
        [
          sym("let*"),
          [
            [sym("stp0"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stslot"), 0n]]],
            [sym("kptr"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_sha_k64"]]]],
            [sym("wp"), sym("ptr"), sym("wbuf")],
            [sym("a"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 0n]]],
            [sym("b"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 4n]]],
            [sym("c"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 8n]]],
            [sym("d"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 12n]]],
            [sym("e"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 16n]]],
            [sym("f"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 20n]]],
            [sym("g"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 24n]]],
            [sym("h"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp0"), 28n]]],
            [sym("woff"), sym("i64"), 0n]
          ],
          [
            sym("progn"),
            [
              sym("while"),
              [sym("<"), sym("woff"), 64n],
              [
                sym("progn"),
                [sym("set!"), sym("wp"), [sym("ptr+"), sym("wbuf"), sym("woff")]],
                cons(sym("let"), sym("$x0")),
                [sym("set!"), sym("wp"), [sym("ptr+"), sym("wbuf"), [sym("+"), sym("woff"), 16n]]],
                [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 32n]],
                cons(sym("let"), sym("$x1")),
                [sym("set!"), sym("bp"), [sym("ptr+"), sym("bp"), 32n]],
                [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 32n]],
                [sym("set!"), sym("woff"), [sym("+"), sym("woff"), 32n]]
              ]
            ],
            [sym("set!"), sym("woff"), 64n],
            [
              sym("while"),
              [sym("<"), sym("woff"), 256n],
              [
                sym("progn"),
                [sym("set!"), sym("wp"), [sym("ptr+"), sym("wbuf"), sym("woff")]],
                [sym("$@"), sym("$x2")],
                [sym("set!"), sym("kptr"), [sym("ptr+"), sym("kptr"), 64n]],
                [sym("set!"), sym("woff"), [sym("+"), sym("woff"), 32n]]
              ]
            ],
            [
              sym("let"),
              [[sym("stp"), sym("ptr"), [sym("i64->ptr"), [sym("load"), sym("i64"), sym("stslot"), 0n]]]],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                0n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 0n]], sym("a")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                4n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 4n]], sym("b")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                8n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 8n]], sym("c")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                12n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 12n]], sym("d")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                16n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 16n]], sym("e")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                20n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 20n]], sym("f")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                24n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 24n]], sym("g")]
                ]
              ],
              [
                sym("store"),
                sym("i32"),
                sym("stp"),
                28n,
                [
                  sym("trunc"),
                  sym("i32"),
                  [sym("+"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("stp"), 28n]], sym("h")]
                ]
              ]
            ],
            [sym("set!"), sym("nrem"), [sym("-"), sym("nrem"), 1n]]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("wbase"), sym("i64"), [sym("ptr->i64"), sym("wbuf")]], [sym("wi"), sym("i64"), 0n]],
        [
          sym("while"),
          [sym("<"), sym("wi"), 256n],
          [sym("store-rel"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("wbase"), sym("wi")]], 0n, 0n],
          [sym("set!"), sym("wi"), [sym("+"), sym("wi"), 8n]]
        ]
      ],
      [sym("fence")]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], cons(
    [
      [sym("q01"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 0n]]],
      [sym("q23"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 8n]]]
    ],
    r0_3
  ), cons(
    [
      [sym("q01"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 16n]]],
      [sym("q23"), sym("i64"), [sym("bswap64"), [sym("load"), sym("i64"), sym("bp"), 24n]]]
    ],
    r4_7
  ), r_sched8);
}

/** Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order. */
export function xaAirRtW1dLut256Rev(i: unknown, vals: unknown, acc: unknown): unknown {
  if ((i < 0n)) {
    return acc;
  } else {
    const v = (al_truthy(xaAirDualStrMemP(i, vals)) ? 1n : 0n);
    return xaAirRtW1dLut256Rev((i - 1n), vals, cons(v, acc));
  }
}

/**
 * Builds 32-byte splat rows (one per byte value, in the order of the reversed list `rvals`) for the AVX2 byte
 * classifiers (rt_w1x_skip_ws_avx / rt_w1x_scan_atom_avx).
 */
export function xaAirRtW1dSplats32Rev(rvals: unknown, acc: unknown): unknown {
  if ((rvals === null)) {
    return acc;
  } else {
    return xaAirRtW1dSplats32Rev(tail(rvals), xaAirRtW1dRepRev(head(rvals), 32n, acc));
  }
}

/**
 * Builds the little-endian u64 table hmask[k] = 2^32 - 2^k (bits k..31), k = 0..32: ANDing a byte-match bitmask of
 * an overlapping final block with hmask[k] drops its first k (already scanned) bytes with no variable shift.
 */
export function xaAirRtW1dHmaskRev(k: unknown, acc: unknown): unknown {
  if ((k < 0n)) {
    return acc;
  } else {
    const w = (4294967296n - al_wrap((1n << (k & 63n))));
    const b0 = (w & 255n);
    const b1 = ((w >> 8n) & 255n);
    const b2 = ((w >> 16n) & 255n);
    const b3 = ((w >> 24n) & 255n);
    return xaAirRtW1dHmaskRev((k - 1n), cons(b0, cons(b1, cons(b2, cons(b3, cons(0n, cons(0n, cons(0n, cons(0n, acc)))))))));
  }
}

/** Prepends n copies of byte b onto acc. */
export function xaAirRtW1dRepRev(b: unknown, n: unknown, acc: unknown): unknown {
  if ((n <= 0n)) {
    return acc;
  } else {
    return xaAirRtW1dRepRev(b, (n - 1n), cons(b, acc));
  }
}

/**
 * Concatenates a list of routine-form lists in order; every shard aggregator uses it to splice its
 * per-part `def-` helpers back into one bundle `equal` to the original single quoted list.
 */
export function xaAirRtW1dConcat(parts: unknown): unknown {
  return xaAirRtW1dConcatRev(reverse(parts), null);
}

/** Tail-recursive worker for xa-air-rt-w1d-concat: prepends each part, last to first, onto acc. */
export function xaAirRtW1dConcatRev(rparts: unknown, acc: unknown): unknown {
  if ((rparts === null)) {
    return acc;
  } else {
    return xaAirRtW1dConcatRev(tail(rparts), xaAppendFast(head(rparts), acc));
  }
}

/**
 * Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
 * SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
 */
export function xaAirRtW1dData(): unknown {
  const shaKVals = [
    1116352408n,
    1899447441n,
    3049323471n,
    3921009573n,
    961987163n,
    1508970993n,
    2453635748n,
    2870763221n,
    3624381080n,
    310598401n,
    607225278n,
    1426881987n,
    1925078388n,
    2162078206n,
    2614888103n,
    3248222580n,
    3835390401n,
    4022224774n,
    264347078n,
    604807628n,
    770255983n,
    1249150122n,
    1555081692n,
    1996064986n,
    2554220882n,
    2821834349n,
    2952996808n,
    3210313671n,
    3336571891n,
    3584528711n,
    113926993n,
    338241895n,
    666307205n,
    773529912n,
    1294757372n,
    1396182291n,
    1695183700n,
    1986661051n,
    2177026350n,
    2456956037n,
    2730485921n,
    2820302411n,
    3259730800n,
    3345764771n,
    3516065817n,
    3600352804n,
    4094571909n,
    275423344n,
    430227734n,
    506948616n,
    659060556n,
    883997877n,
    958139571n,
    1322822218n,
    1537002063n,
    1747873779n,
    1955562222n,
    2024104815n,
    2227730452n,
    2361852424n,
    2428436474n,
    2756734187n,
    3204031479n,
    3329325298n
  ];
  const rawTables = xaAirRtTmplSubst([
    [
      sym("data"),
      "rt_d_empty_map_raw",
      "raw",
      [168n, 24n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 0n, 7n, 0n, 0n, 0n, 0n, 0n, 0n, 0n]
    ],
    [sym("data"), "rt_d_byte_strs", "raw", sym("$x0")],
    [sym("data"), "rt_d_sha_h0", "raw", sym("$x1")],
    [sym("data"), "rt_d_sha_k", "raw", sym("$x2")],
    [sym("data"), "rt_d_sha_k64", "raw", sym("$x3")],
    [sym("data"), "rt_d_lut_ws", "raw", sym("$x4")],
    [sym("data"), "rt_d_lut_delim", "raw", sym("$x5")],
    [sym("data"), "rt_d_simd_ws", "raw", sym("$x6")],
    [sym("data"), "rt_d_simd_hmask", "raw", sym("$x7")],
    [sym("data"), "rt_d_simd_atom_k", "raw", sym("$x8")],
    [sym("data"), "rt_d_bit32", "raw", sym("$x9")],
    [sym("data"), "rt_d_hmac_consts", "raw", sym("$x10")],
    [sym("data"), "rt_d_crc32c_s8", "raw", sym("$x11")],
    [sym("data"), "rt_d_mask8_idx", "raw", sym("$x12")]
  ], [
    sym("$x0"),
    sym("$x1"),
    sym("$x2"),
    sym("$x3"),
    sym("$x4"),
    sym("$x5"),
    sym("$x6"),
    sym("$x7"),
    sym("$x8"),
    sym("$x9"),
    sym("$x10"),
    sym("$x11"),
    sym("$x12")
  ], [
    xaAirRtW1dByteStrsRev(255n, null),
    xaAirRtW1dU32sToLe([
      1779033703n,
      3144134277n,
      1013904242n,
      2773480762n,
      1359893119n,
      2600822924n,
      528734635n,
      1541459225n
    ]),
    xaAirRtW1dU32sToLe(shaKVals),
    xaAirRtW1dU32sToU64Le(shaKVals),
    xaAirRtW1dLut256Rev(255n, [9n, 10n, 13n, 32n], null),
    xaAirRtW1dLut256Rev(255n, [9n, 10n, 13n, 32n, 34n, 39n, 40n, 41n, 44n, 59n, 96n], null),
    xaAirRtW1dSplats32Rev(reverse([9n, 10n, 13n, 32n]), null),
    xaAirRtW1dHmaskRev(32n, null),
    xaAirRtW1dSplats32Rev(reverse([211n, 59n, 96n]), null),
    xaAirRtW1dU32sToLe([
      1n,
      2n,
      4n,
      8n,
      16n,
      32n,
      64n,
      128n,
      256n,
      512n,
      1024n,
      2048n,
      4096n,
      8192n,
      16384n,
      32768n,
      65536n,
      131072n,
      262144n,
      524288n,
      1048576n,
      2097152n,
      4194304n,
      8388608n,
      16777216n,
      33554432n,
      67108864n,
      134217728n,
      268435456n,
      536870912n,
      1073741824n,
      2147483648n
    ]),
    xaAirRtW1dRepRev(54n, 16n, xaAirRtW1dRepRev(92n, 16n, cons(128n, xaAirRtW1dRepRev(0n, 29n, [3n, 0n])))),
    xaAirRtW1dCrc32cS8Bytes(),
    xaAirRtW1dMask8Bytes()
  ]);
  const strs = [
    [sym("data"), "rt_d_msg_not_map", "string", "Expected map\n"],
    [sym("data"), "rt_d_msg_not_slice", "string", "Expected slice\n"],
    [sym("data"), "rt_d_msg_depth", "string", "Maximum recursion depth exceeded\n"],
    [
      sym("data"),
      "rt_d_msg_i32_rng",
      "string",
      "i32 element out of range (expected -2147483648..2147483647)\n"
    ],
    [sym("data"), "rt_d_msg_u8_rng", "string", "u8 element out of range (expected 0..255)\n"],
    [sym("data"), "rt_d_msg_f32add_len", "string", "f32-vec-add length mismatch\n"],
    [sym("data"), "rt_d_msg_i32add_len", "string", "i32-vec-add length mismatch\n"],
    [sym("data"), "rt_d_msg_nul", "string", "Path contains interior NUL byte\n"],
    [sym("data"), "rt_d_msg_map_odd", "string", "map expects even number of key/value arguments\n"],
    [sym("data"), "rt_d_fmt_map_pfx", "string", "#<map:"],
    [sym("data"), "rt_d_fmt_pid_pfx", "string", "#<pid:"],
    [sym("data"), "rt_d_fmt_fut", "string", "#<future>"],
    [sym("data"), "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"],
    [sym("data"), "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"],
    [sym("data"), "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"],
    [sym("data"), "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"],
    [sym("data"), "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"],
    [sym("data"), "rt_d_fmt_eb_pfx", "string", "#<ext-bytes len="],
    [sym("data"), "rt_d_fmt_mb", "string", "#<mut-bytes>"],
    [sym("data"), "rt_d_msg_eb_nothash", "string", "ext-bytes: not-hashable\n"],
    [sym("data"), "rt_d_ef_strbuf", "string", "strbuf: expected builder, got "],
    [sym("data"), "rt_d_fmt_gt", "string", ">"],
    [sym("data"), "rt_d_fmt_squote", "string", "'"],
    [sym("data"), "rt_d_fmt_dotch", "string", "."],
    [sym("data"), "rt_d_fmt_bar", "string", "|"],
    [sym("data"), "rt_d_fmt_esc_nl", "string", "\\n"],
    [sym("data"), "rt_d_fmt_esc_tab", "string", "\\t"],
    [sym("data"), "rt_d_fmt_esc_cr", "string", "\\r"],
    [sym("data"), "rt_d_w1d_io", "string", "File I/O error\n"]
  ];
  return xaAirRtW1dConcat([
    rawTables,
    strs,
    xaAirRtW1dHtmlData(),
    xaAirRtW1dAeadData(),
    xaAirRtW1dBlake2bData(),
    xaAirRtW1dSha1Data(),
    xaAirRtW1dHmacData(),
    xaAirRtW1dModexpData(),
    xaAirRtW1dSivData()
  ]);
}

/** Table-driven builder for Group A error traps and val-returning noreturn error trampolines. */
// local
function xaAirRtW1dErrBuildLoop(specs: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const sp = head(specs);
    const tag = nth(0n, sp);
    const form = (al_eq(tag, sym("fatal")) ? xaAirRtTmplS2([
      sym("routine"),
      sym("$x0"),
      null,
      sym("->"),
      null,
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      [sym("tailcall"), "rt_fatal_str", [sym("data"), sym("$x1")]]
    ], [sym("$x0"), sym("$x1")], nth(1n, sp), nth(2n, sp)) : (al_eq(tag, sym("expects")) ? xaAirRtTmplS2([
      sym("routine"),
      sym("$x0"),
      [[sym("w"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noreturn")],
      [sym("tailcall"), "rt_err_expects", [sym("data"), sym("$x1")], sym("w")]
    ], [sym("$x0"), sym("$x1")], nth(1n, sp), nth(2n, sp)) : (al_eq(tag, sym("val")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      sym("$x1"),
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard"), sym("noreturn")],
      cons(sym("call-void"), sym("$x2")),
      [sym("ret"), [null]]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nth(1n, sp), nth(2n, sp), cons(nth(3n, sp), nth(4n, sp))) : nth(1n, sp))));
    return xaAirRtW1dErrBuildLoop(tail(specs), cons(form, acc));
  }
}

/** Part 1 of the Group A helper routine bundle: error traps and val-returning noreturn error trampolines (30 routines). */
// local
function xaAirRtW1dHelperPart01(): unknown {
  return xaAirRtW1dErrBuildLoop([
    [sym("fatal"), "rt_err_not_map", "rt_d_msg_not_map"],
    [sym("fatal"), "rt_err_not_slice", "rt_d_msg_not_slice"],
    [sym("fatal"), "rt_err_depth", "rt_d_msg_depth"],
    [sym("fatal"), "rt_err_i32_rng", "rt_d_msg_i32_rng"],
    [sym("fatal"), "rt_err_u8_rng", "rt_d_msg_u8_rng"],
    [
      sym("raw"),
      [
        sym("routine"),
        "rt_err_vsz",
        [[sym("mx"), sym("i64")]],
        sym("->"),
        null,
        [sym("attrs"), sym("noguard"), sym("noreturn")],
        [sym("call-void"), "rt_restore_heap_regs"],
        [
          sym("if"),
          [sym("=="), sym("mx"), 33554432n],
          [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_ef_vsz_33m"]]
        ],
        [
          sym("if"),
          [sym("=="), sym("mx"), 134217724n],
          [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_ef_vsz_134m"]]
        ],
        [
          sym("if"),
          [sym("=="), sym("mx"), 268435456n],
          [sym("tailcall"), "rt_fatal_str", [sym("data"), "rt_d_ef_vsz_268m"]]
        ],
        [sym("tailcall"), "rt_prim_oob"]
      ]
    ],
    [sym("expects"), "rt_err_not_f64", "rt_d_ef_f64"],
    [sym("expects"), "rt_err_not_i64v", "rt_d_ef_i64v"],
    [sym("expects"), "rt_err_not_f64v", "rt_d_ef_f64v"],
    [sym("expects"), "rt_err_not_f32v", "rt_d_ef_f32v"],
    [sym("expects"), "rt_err_not_i32v", "rt_d_ef_i32v"],
    [sym("expects"), "rt_err_not_u8v", "rt_d_ef_u8v"],
    [sym("fatal"), "rt_err_f32add_len", "rt_d_msg_f32add_len"],
    [sym("fatal"), "rt_err_i32add_len", "rt_d_msg_i32add_len"],
    [sym("fatal"), "rt_err_nul", "rt_d_msg_nul"],
    [sym("fatal"), "rt_err_io", "rt_d_w1d_io"],
    [sym("val"), "rt_w1d_err_not_map_val", null, "rt_err_not_map", null],
    [sym("val"), "rt_w1d_err_not_slice_val", null, "rt_err_not_slice", null],
    [sym("val"), "rt_w1d_err_not_str_val", null, "rt_err_not_str", null],
    [sym("val"), "rt_w1d_err_not_num_val", null, "rt_err_not_num", null],
    [sym("val"), "rt_w1d_err_not_i64v_val", [[sym("w"), sym("i64")]], "rt_err_not_i64v", [sym("w")]],
    [sym("val"), "rt_w1d_err_not_f64v_val", [[sym("w"), sym("i64")]], "rt_err_not_f64v", [sym("w")]],
    [sym("val"), "rt_w1d_err_not_f32v_val", [[sym("w"), sym("i64")]], "rt_err_not_f32v", [sym("w")]],
    [sym("val"), "rt_w1d_err_not_i32v_val", [[sym("w"), sym("i64")]], "rt_err_not_i32v", [sym("w")]],
    [sym("val"), "rt_w1d_err_not_u8v_val", [[sym("w"), sym("i64")]], "rt_err_not_u8v", [sym("w")]],
    [sym("val"), "rt_w1d_err_i32_rng_val", null, "rt_err_i32_rng", null],
    [sym("val"), "rt_w1d_err_u8_rng_val", null, "rt_err_u8_rng", null],
    [sym("val"), "rt_w1d_err_len_type_val", [[sym("v"), sym("val")]], "rt_err_len_type", [sym("v")]],
    [
      sym("val"),
      "rt_w1d_err_expects_val",
      [[sym("pfx"), sym("val")], [sym("w"), sym("i64")]],
      "rt_err_expects",
      [sym("pfx"), sym("w")]
    ],
    [sym("val"), "rt_w1d_err_vsz_val", [[sym("mx"), sym("i64")]], "rt_err_vsz", [sym("mx")]]
  ], null);
}

/** Builds a range-checked integer lane unboxing routine (`rt_w1d_val_to_i32` / `rt_w1d_val_to_u8`). */
// local
function xaAirRtW1dValToRngRoutine(rname: unknown, err: unknown, lo: unknown, hi: unknown): unknown {
  return xaAirRtTmplS4([
    sym("routine"),
    sym("$x0"),
    [[sym("x"), sym("val")]],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("let"),
      [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
      [
        sym("if"),
        [sym("!="), [sym("and"), sym("w"), 7n], 0n],
        [
          sym("progn"),
          [
            sym("if"),
            [sym("=="), [sym("and"), sym("w"), 7n], 6n],
            [sym("call-void"), sym("$x1")],
            [sym("call-void"), "rt_err_not_num"]
          ],
          [sym("ret"), 0n]
        ]
      ],
      [
        sym("let"),
        [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("v"), sym("$x2")], [sym(">"), sym("v"), sym("$x3")]],
          [sym("progn"), [sym("call-void"), sym("$x1")], [sym("ret"), 0n]]
        ],
        [sym("ret"), sym("v")]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, err, lo, hi);
}

/** Builds the shared exact single-rounding RNE BigInt -> IEEE float bit extraction block for f64 and f32. */
// local
function xaAirRtW1dBigNormRne(objExpr: unknown, zret: unknown, remSym: unknown, msh: unknown, rmask: unknown, rsh: unknown, smask: unknown, csh: unknown, bias: unknown, emax: unknown, infb: unknown, esh: unknown, mmask: unknown, negForm: unknown, retForm: unknown): unknown {
  return xaAirRtTmplSubst([
    sym("let*"),
    [
      [sym("obj"), sym("i64"), sym("$x0")],
      [sym("sign"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 8n]],
      [sym("nl"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 16n]],
      [sym("lbase"), sym("i64"), [sym("+"), sym("obj"), 24n]]
    ],
    [
      sym("while"),
      [sym(">"), sym("nl"), 0n],
      [
        sym("if"),
        [
          sym("!="),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load"),
              sym("i32"),
              [sym("i64->ptr"), sym("lbase")],
              [sym("*"), [sym("-"), sym("nl"), 1n], 4n]
            ]
          ],
          0n
        ],
        [sym("break")],
        [sym("set!"), sym("nl"), [sym("-"), sym("nl"), 1n]]
      ]
    ],
    [sym("if"), [sym("<="), sym("nl"), 0n], sym("$x1")],
    [
      sym("let*"),
      [
        [sym("top_idx"), sym("i64"), [sym("-"), sym("nl"), 1n]],
        [
          sym("l0"),
          sym("i64"),
          [
            sym("zext"),
            sym("i64"),
            [sym("load"), sym("i32"), [sym("i64->ptr"), sym("lbase")], [sym("*"), sym("top_idx"), 4n]]
          ]
        ],
        [sym("hi64"), sym("i64"), [sym("shl"), sym("l0"), 32n]],
        [sym("lo32"), sym("i64"), 0n],
        [sym("sticky"), sym("i64"), 0n]
      ],
      [
        sym("if"),
        [sym(">="), sym("top_idx"), 1n],
        [
          sym("set!"),
          sym("hi64"),
          [
            sym("or"),
            sym("hi64"),
            [
              sym("zext"),
              sym("i64"),
              [
                sym("load"),
                sym("i32"),
                [sym("i64->ptr"), sym("lbase")],
                [sym("*"), [sym("-"), sym("top_idx"), 1n], 4n]
              ]
            ]
          ]
        ]
      ],
      [
        sym("if"),
        [sym(">="), sym("top_idx"), 2n],
        [
          sym("set!"),
          sym("lo32"),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load"),
              sym("i32"),
              [sym("i64->ptr"), sym("lbase")],
              [sym("*"), [sym("-"), sym("top_idx"), 2n], 4n]
            ]
          ]
        ]
      ],
      [
        sym("let"),
        [[sym("si"), sym("i64"), [sym("-"), sym("top_idx"), 2n]]],
        [
          sym("while"),
          [sym(">"), sym("si"), 0n],
          [sym("set!"), sym("si"), [sym("-"), sym("si"), 1n]],
          [
            sym("set!"),
            sym("sticky"),
            [
              sym("or"),
              sym("sticky"),
              [
                sym("zext"),
                sym("i64"),
                [sym("load"), sym("i32"), [sym("i64->ptr"), sym("lbase")], [sym("*"), sym("si"), 4n]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("let*"),
        [
          [sym("lz"), sym("i64"), [sym("clz"), sym("hi64")]],
          [
            sym("norm64"),
            sym("i64"),
            [
              sym("if"),
              [sym(">"), sym("lz"), 0n],
              [
                sym("or"),
                [sym("shl"), sym("hi64"), sym("lz")],
                [sym("shr"), sym("lo32"), [sym("-"), 32n, sym("lz")]]
              ],
              sym("hi64")
            ]
          ],
          [
            sym("rem_lo32"),
            sym("i64"),
            [
              sym("if"),
              [sym(">"), sym("lz"), 0n],
              [sym("and"), [sym("shl"), sym("lo32"), sym("lz")], 4294967295n],
              sym("lo32")
            ]
          ],
          [sym("exp"), sym("i64"), [sym("-"), [sym("+"), [sym("shl"), sym("top_idx"), 5n], 31n], sym("lz")]],
          [sym("mant"), sym("i64"), [sym("shr"), sym("norm64"), sym("$x2")]],
          [sym("$x3"), sym("i64"), [sym("and"), sym("norm64"), sym("$x4")]],
          [sym("rnd"), sym("i64"), [sym("shr"), sym("$x3"), sym("$x5")]],
          [
            sym("stk"),
            sym("i64"),
            [sym("or"), [sym("and"), sym("$x3"), sym("$x6")], [sym("or"), sym("rem_lo32"), sym("sticky")]]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("rnd"), 0n],
          [
            sym("if"),
            [sym("or"), [sym("!="), sym("stk"), 0n], [sym("!="), [sym("and"), sym("mant"), 1n], 0n]],
            [
              sym("progn"),
              [sym("set!"), sym("mant"), [sym("+"), sym("mant"), 1n]],
              [
                sym("if"),
                [sym("!="), [sym("shr"), sym("mant"), sym("$x7")], 0n],
                [
                  sym("progn"),
                  [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1n]],
                  [sym("set!"), sym("exp"), [sym("+"), sym("exp"), 1n]]
                ]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [sym("bexp"), sym("i64"), [sym("+"), sym("exp"), sym("$x8")]],
            [
              sym("fbits"),
              sym("i64"),
              [
                sym("if"),
                [sym(">="), sym("bexp"), sym("$x9")],
                sym("$x10"),
                [sym("or"), [sym("shl"), sym("bexp"), sym("$x11")], [sym("and"), sym("mant"), sym("$x12")]]
              ]
            ]
          ],
          [sym("if"), [sym("<"), sym("sign"), 0n], sym("$x13")],
          sym("$x14")
        ]
      ]
    ]
  ], [
    sym("$x0"),
    sym("$x1"),
    sym("$x2"),
    sym("$x3"),
    sym("$x4"),
    sym("$x5"),
    sym("$x6"),
    sym("$x7"),
    sym("$x8"),
    sym("$x9"),
    sym("$x10"),
    sym("$x11"),
    sym("$x12"),
    sym("$x13"),
    sym("$x14")
  ], [objExpr, zret, msh, remSym, rmask, rsh, smask, csh, bias, emax, infb, esh, mmask, negForm, retForm]);
}

/** Part 2 of the Group A helper routine bundle: sandbox charge, writability, BigInt/numeric conversions (10 routines). */
// local
function xaAirRtW1dHelperPart02(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_sb_charge",
      [[sym("cost"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("tc"), sym("i64"), [sym("tc-load"), sym("base")]]],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 320n]], 0n], 2n],
          [
            sym("let"),
            [
              [
                sym("cur"),
                sym("i64"),
                [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("cur"), sym("cost")],
              [
                sym("progn"),
                [sym("store"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]], 0n, -1n],
                [sym("call-void"), "rt_sandbox_fuel_err"],
                [sym("ret")]
              ]
            ],
            [
              sym("store"),
              sym("i64"),
              [sym("i64->ptr"), [sym("+"), sym("tc"), 328n]],
              0n,
              [sym("-"), sym("cur"), sym("cost")]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_in_nursery",
      [[sym("obj"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
          [sym("lo"), sym("i64"), [sym("if"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
        ],
        [
          sym("ret"),
          [
            sym("if"),
            [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("ne")]],
            1n,
            0n
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_vec_writable",
      [[sym("obj"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ns"), sym("i64"), [sym("tc-load"), sym("nursery-start")]],
          [sym("ab"), sym("i64"), [sym("tc-load"), sym("arena-base")]],
          [sym("lo"), sym("i64"), [sym("if"), [sym("u<"), sym("ns"), sym("ab")], sym("ab"), sym("ns")]],
          [sym("ne"), sym("i64"), [sym("tc-load"), sym("nursery-end")]]
        ],
        [
          sym("if"),
          [sym("and"), [sym("u>="), sym("obj"), sym("lo")], [sym("u<"), sym("obj"), sym("ne")]],
          [sym("ret"), 1n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("!="), sym("ab"), 0n], [sym("!="), [sym("tc-load"), sym("arena-depth")], 0n]],
          [sym("ret"), 0n]
        ],
        [
          sym("let"),
          [[sym("sb"), sym("i64"), [sym("tc-load"), sym("sandbox")]]],
          [sym("if"), [sym("and"), [sym("!="), sym("sb"), 0n], [sym("!="), sym("sb"), 3n]], [sym("ret"), 0n]],
          [
            sym("if"),
            [
              sym("and"),
              [sym("u>="), sym("obj"), [sym("tc-load"), sym("old-start")]],
              [sym("u<"), sym("obj"), [sym("tc-load"), sym("old-bump")]]
            ],
            [sym("ret"), 1n]
          ],
          [sym("if"), [sym("!="), [sym("and"), sym("obj"), 4095n], 16n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("obj")], 0n]]],
            [
              sym("ret"),
              [
                sym("if"),
                [
                  sym("and"),
                  [sym("!="), [sym("and"), sym("hdr"), 4n], 0n],
                  [sym("=="), [sym("load-acq"), sym("i64"), [sym("i64->ptr"), sym("obj")], -8n], 1n],
                  [
                    sym("=="),
                    [
                      sym("load"),
                      sym("i64"),
                      [sym("i64->ptr"), [sym("+"), sym("obj"), [sym("shr"), sym("hdr"), 8n]]],
                      0n
                    ],
                    0n
                  ]
                ],
                1n,
                0n
              ]
            ]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_alloc_big2",
      [[sym("sign"), sym("i64")], [sym("lo"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", 32n]],
          [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
        ],
        [sym("store"), sym("i64"), sym("pp"), 0n, 8240n],
        [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
        [sym("store"), sym("i64"), sym("pp"), 16n, 2n],
        [sym("store"), sym("i32"), sym("pp"), 24n, [sym("trunc"), sym("i32"), sym("lo")]],
        [sym("store"), sym("i32"), sym("pp"), 28n, [sym("trunc"), sym("i32"), [sym("shr"), sym("lo"), 32n]]],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_u64_to_val",
      [[sym("u"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("if"),
        [sym("=="), [sym("shr"), sym("u"), 60n], 0n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), sym("u"), 3n]]]
      ],
      [sym("tailcall"), "rt_w1d_alloc_big2", 1n, sym("u")]
    ],
    [
      sym("routine"),
      "rt_w1d_i64_to_val",
      [[sym("x"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("sx"), sym("i64"), [sym("shl"), sym("x"), 3n]]],
        [
          sym("if"),
          [sym("=="), [sym("sar"), sym("sx"), 3n], sym("x")],
          [sym("ret"), [sym("fix-word"), sym("sx")]]
        ]
      ],
      [
        sym("if"),
        [sym(">"), sym("x"), 0n],
        [sym("tailcall"), "rt_w1d_alloc_big2", 1n, sym("x")],
        [sym("tailcall"), "rt_w1d_alloc_big2", -1n, [sym("-"), 0n, sym("x")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_i128_to_val",
      [[sym("lo"), sym("i64")], [sym("hi"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("if"),
        [sym("=="), sym("hi"), [sym("sar"), sym("lo"), 63n]],
        [sym("tailcall"), "rt_w1d_i64_to_val", sym("lo")]
      ],
      [
        sym("let"),
        [
          [sym("sign"), sym("i64"), 1n],
          [sym("mlo"), sym("i64"), sym("lo")],
          [sym("mhi"), sym("i64"), sym("hi")]
        ],
        [
          sym("if"),
          [sym("<"), sym("hi"), 0n],
          [
            sym("progn"),
            [sym("set!"), sym("sign"), -1n],
            [
              sym("let"),
              [
                [sym("nlo"), sym("i64"), [sym("xor"), sym("lo"), -1n]],
                [sym("nhi"), sym("i64"), [sym("xor"), sym("hi"), -1n]]
              ],
              [sym("set!"), sym("mlo"), [sym("+"), sym("nlo"), 1n]],
              [
                sym("set!"),
                sym("mhi"),
                [sym("+"), sym("nhi"), [sym("if"), [sym("u<"), sym("mlo"), sym("nlo")], 1n, 0n]]
              ]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("nl"),
              sym("i64"),
              [
                sym("if"),
                [sym("=="), sym("mhi"), 0n],
                2n,
                [sym("if"), [sym("=="), [sym("shr"), sym("mhi"), 32n], 0n], 3n, 4n]
              ]
            ],
            [sym("totb"), sym("i64"), [sym("and"), [sym("+"), 24n, [sym("*"), sym("nl"), 4n], 7n], -8n]],
            [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]],
            [sym("pp"), sym("ptr"), [sym("i64->ptr"), sym("p")]]
          ],
          [sym("store"), sym("i64"), sym("pp"), 0n, [sym("or"), [sym("shl"), sym("totb"), 8n], 48n]],
          [sym("store"), sym("i64"), sym("pp"), 8n, sym("sign")],
          [sym("store"), sym("i64"), sym("pp"), 16n, sym("nl")],
          [sym("store"), sym("i32"), sym("pp"), 24n, [sym("trunc"), sym("i32"), sym("mlo")]],
          [
            sym("store"),
            sym("i32"),
            sym("pp"),
            28n,
            [sym("trunc"), sym("i32"), [sym("shr"), sym("mlo"), 32n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("nl"), 2n],
            [sym("store"), sym("i32"), sym("pp"), 32n, [sym("trunc"), sym("i32"), sym("mhi")]]
          ],
          [
            sym("if"),
            [sym(">"), sym("nl"), 3n],
            [
              sym("store"),
              sym("i32"),
              sym("pp"),
              36n,
              [sym("trunc"), sym("i32"), [sym("shr"), sym("mhi"), 32n]]
            ]
          ],
          [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 6n]]]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_low_u64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), [sym("sar"), sym("w"), 3n]]],
        [
          sym("if"),
          [sym("!="), sym("tg"), 6n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("let*"),
          [
            [sym("op"), sym("ptr"), [sym("i64->ptr"), [sym("-"), sym("w"), 6n]]],
            [sym("sign"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 8n]],
            [sym("nl"), sym("i64"), [sym("load"), sym("i64"), sym("op"), 16n]]
          ],
          [sym("if"), [sym("<="), sym("nl"), 0n], [sym("ret"), 0n]],
          [
            sym("let"),
            [[sym("mag"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("op"), 24n]]]],
            [
              sym("if"),
              [sym(">"), sym("nl"), 1n],
              [
                sym("set!"),
                sym("mag"),
                [
                  sym("or"),
                  sym("mag"),
                  [sym("shl"), [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("op"), 28n]], 32n]
                ]
              ]
            ],
            [sym("ret"), [sym("if"), [sym("<"), sym("sign"), 0n], [sym("-"), 0n, sym("mag")], sym("mag")]]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_i64_slow",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let-mv"),
        [[sym("lane"), sym("i64")], [sym("ok"), sym("i64")]],
        [sym("call"), "rt_try_unbox_i64", sym("x")],
        [
          sym("if"),
          [sym("=="), sym("ok"), 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [sym("ret"), sym("lane")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_i64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("w"), sym("i64"), [sym("val->i64"), sym("x")]]],
        [sym("if"), [sym("=="), [sym("and"), sym("w"), 7n], 0n], [sym("ret"), [sym("sar"), sym("w"), 3n]]],
        [sym("tailcall"), "rt_w1d_val_to_i64_slow", [sym("i64->val"), sym("w")]]
      ]
    ]
  ];
}

/**
 * Part 3 of the Group A helper routine bundle: range-checked i32/u8 unboxers, exact f64/f32 RNE converters,
 * index bounds and u64 decimal formatter (8 routines).
 */
// local
function xaAirRtW1dHelperPart03(): unknown {
  return xaAirRtTmplS4([
    sym("$x0"),
    sym("$x1"),
    [
      sym("routine"),
      "rt_w1d_big_to_f64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      sym("$x2")
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_f64",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("f64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [sym("if"), [sym("=="), sym("tg"), 0n], [sym("ret"), [sym("i64->f64"), [sym("sar"), sym("w"), 3n]]]],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("hdr"), 248n], 216n],
              [sym("ret"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("tg"), 6n], [sym("tailcall"), "rt_w1d_big_to_f64", sym("x")]],
        [sym("call-void"), "rt_err_not_f64", sym("w")],
        [sym("ret"), [sym("f"), 0.0]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64_box",
      [[sym("x"), sym("f64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), "rt_f64_box", sym("x")]
    ],
    [
      sym("routine"),
      "rt_w1d_val_to_f32_bits",
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("i32")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("w"), sym("i64"), [sym("val->i64"), sym("x")]],
          [sym("tg"), sym("i64"), [sym("and"), sym("w"), 7n]]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 0n],
          [
            sym("let"),
            [[sym("v"), sym("i64"), [sym("sar"), sym("w"), 3n]]],
            [sym("if"), [sym("=="), sym("v"), 0n], [sym("ret"), [sym("trunc"), sym("i32"), 0n]]],
            [
              sym("let*"),
              [
                [sym("neg"), sym("i64"), [sym("if"), [sym("<"), sym("v"), 0n], 1n, 0n]],
                [
                  sym("mag"),
                  sym("i64"),
                  [sym("if"), [sym("!="), sym("neg"), 0n], [sym("-"), 0n, sym("v")], sym("v")]
                ],
                [sym("lz"), sym("i64"), [sym("clz"), sym("mag")]],
                [sym("norm64"), sym("i64"), [sym("shl"), sym("mag"), sym("lz")]],
                [sym("exp"), sym("i64"), [sym("-"), 63n, sym("lz")]],
                [sym("mant"), sym("i64"), [sym("shr"), sym("norm64"), 40n]],
                [sym("rem40"), sym("i64"), [sym("and"), sym("norm64"), 1099511627775n]],
                [sym("rnd"), sym("i64"), [sym("shr"), sym("rem40"), 39n]],
                [sym("stk"), sym("i64"), [sym("and"), sym("rem40"), 549755813887n]]
              ],
              [
                sym("if"),
                [sym("!="), sym("rnd"), 0n],
                [
                  sym("if"),
                  [sym("or"), [sym("!="), sym("stk"), 0n], [sym("!="), [sym("and"), sym("mant"), 1n], 0n]],
                  [
                    sym("progn"),
                    [sym("set!"), sym("mant"), [sym("+"), sym("mant"), 1n]],
                    [
                      sym("if"),
                      [sym("!="), [sym("shr"), sym("mant"), 24n], 0n],
                      [
                        sym("progn"),
                        [sym("set!"), sym("mant"), [sym("shr"), sym("mant"), 1n]],
                        [sym("set!"), sym("exp"), [sym("+"), sym("exp"), 1n]]
                      ]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [
                  [
                    sym("fbits"),
                    sym("i64"),
                    [sym("or"), [sym("shl"), [sym("+"), sym("exp"), 127n], 23n], [sym("and"), sym("mant"), 8388607n]]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("neg"), 0n],
                  [sym("set!"), sym("fbits"), [sym("or"), sym("fbits"), 2147483648n]]
                ],
                [sym("ret"), [sym("trunc"), sym("i32"), sym("fbits")]]
              ]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("=="), sym("tg"), 5n],
          [
            sym("let"),
            [[sym("hdr"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 0n]]],
            [
              sym("if"),
              [sym("=="), [sym("and"), sym("hdr"), 248n], 216n],
              [
                sym("ret"),
                [
                  sym("f32->bits"),
                  [sym("f64->f32"), [sym("load"), sym("f64"), [sym("i64->ptr"), [sym("-"), sym("w"), 5n]], 8n]]
                ]
              ]
            ]
          ]
        ],
        [sym("if"), [sym("=="), sym("tg"), 6n], sym("$x3")],
        [sym("call-void"), "rt_err_not_num"],
        [sym("ret"), [sym("trunc"), sym("i32"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_idx_bounds",
      [[sym("idx"), sym("val")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("wi"), sym("i64"), [sym("val->i64"), sym("idx")]]],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wi"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [[sym("i"), sym("i64"), [sym("sar"), sym("wi"), 3n]]],
          [sym("if"), [sym("<"), sym("i"), 0n], [sym("set!"), sym("i"), [sym("+"), sym("i"), sym("n")]]],
          [
            sym("if"),
            [sym("or"), [sym("<"), sym("i"), 0n], [sym(">="), sym("i"), sym("n")]],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [sym("ret"), sym("i")]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_u64_to_str",
      [[sym("u"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [
        sym("let"),
        [[sym("tmp"), sym("i64"), sym("u")], [sym("nd"), sym("i64"), 1n]],
        [
          sym("while"),
          [sym("u>="), sym("tmp"), 10n],
          [sym("set!"), sym("nd"), [sym("+"), sym("nd"), 1n]],
          [sym("set!"), sym("tmp"), [sym("udiv"), sym("tmp"), 10n]]
        ],
        [
          sym("let*"),
          [
            [sym("out"), sym("val"), [sym("call"), "rt_str_alloc", sym("nd")]],
            [sym("oo"), sym("i64"), [sym("-"), [sym("val->i64"), sym("out")], 2n]],
            [sym("rem"), sym("i64"), sym("u")],
            [sym("idx"), sym("i64"), [sym("-"), sym("nd"), 1n]]
          ],
          [
            sym("while"),
            [sym("u>="), sym("rem"), 10n],
            [
              sym("store"),
              sym("i8"),
              [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
              sym("idx"),
              [sym("trunc"), sym("i8"), [sym("+"), [sym("urem"), sym("rem"), 10n], 48n]]
            ],
            [sym("set!"), sym("rem"), [sym("udiv"), sym("rem"), 10n]],
            [sym("set!"), sym("idx"), [sym("-"), sym("idx"), 1n]]
          ],
          [
            sym("store"),
            sym("i8"),
            [sym("i64->ptr"), [sym("+"), sym("oo"), 16n]],
            sym("idx"),
            [sym("trunc"), sym("i8"), [sym("+"), sym("rem"), 48n]]
          ],
          [sym("ret"), sym("out")]
        ]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xaAirRtW1dValToRngRoutine("rt_w1d_val_to_i32", "rt_err_i32_rng", -2147483648n, 2147483647n), xaAirRtW1dValToRngRoutine("rt_w1d_val_to_u8", "rt_err_u8_rng", 0n, 255n), xaAirRtW1dBigNormRne([sym("-"), [sym("val->i64"), sym("x")], 6n], [
    sym("let"),
    [[sym("zbits"), sym("i64"), [sym("if"), [sym("<"), sym("sign"), 0n], -9223372036854775808n, 0n]]],
    [sym("ret"), [sym("bits->f64"), sym("zbits")]]
  ], sym("rem11"), 11n, 2047n, 10n, 1023n, 53n, 1023n, 2047n, 9218868437227405312n, 52n, 4503599627370495n, [sym("set!"), sym("fbits"), [sym("xor"), sym("fbits"), -9223372036854775808n]], [sym("ret"), [sym("bits->f64"), sym("fbits")]]), xaAirRtW1dBigNormRne([sym("-"), sym("w"), 6n], [sym("ret"), [sym("trunc"), sym("i32"), [sym("if"), [sym("<"), sym("sign"), 0n], -2147483648n, 0n]]], sym("rem40"), 40n, 1099511627775n, 39n, 549755813887n, 24n, 127n, 255n, 2139095040n, 23n, 8388607n, [sym("set!"), sym("fbits"), [sym("or"), sym("fbits"), 2147483648n]], [sym("ret"), [sym("trunc"), sym("i32"), sym("fbits")]]));
}

/** Table-driven builder for all 25 native wrapping 64-bit u64 ALU runtime fallback routines. */
// local
function xaAirRtW1dU64BuildLoop(specs: unknown, acc: unknown): unknown {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    const sp = tail(head(specs));
    const nm = nth(0n, sp);
    const kind = nth(1n, sp);
    const binBinds = [
      [sym("ua"), sym("i64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("a")]],
      [sym("ub"), sym("i64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("b")]]
    ];
    const form = (al_eq(kind, sym("un")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("x"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [sym("tailcall"), sym("$x1"), sym("$x2")]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, nth(2n, sp), nth(3n, sp)) : (al_eq(kind, sym("bin")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        sym("$x1"),
        [sym("tailcall"), "rt_w1d_u64_to_val", [sym("$x2"), sym("ua"), sym("ub")]]
      ]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, binBinds, nth(2n, sp)) : (al_eq(kind, sym("div")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        sym("$x1"),
        [
          sym("if"),
          [sym("=="), sym("ub"), 0n],
          [sym("progn"), [sym("call-void"), "rt_div_zero"], [sym("ret"), [null]]]
        ],
        [sym("tailcall"), "rt_w1d_u64_to_val", [sym("$x2"), sym("ua"), sym("ub")]]
      ]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, binBinds, nth(2n, sp)) : (al_eq(kind, sym("flag")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        sym("$x1"),
        [sym("ret"), [sym("if"), sym("$x2"), [sym("fix-word"), 8n], [sym("fix-word"), 0n]]]
      ]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, binBinds, nth(2n, sp)) : (al_eq(kind, sym("rot")) ? xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("ua"), sym("i64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("a")]],
          [sym("k"), sym("i64"), [sym("and"), [sym("call"), "rt_w1d_val_to_low_u64", sym("b")], 63n]]
        ],
        [
          sym("tailcall"),
          "rt_w1d_u64_to_val",
          [sym("or"), [sym("$x1"), sym("ua"), sym("k")], [sym("$x2"), sym("ua"), [sym("-"), 0n, sym("k")]]]
        ]
      ]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, nth(2n, sp), nth(3n, sp)) : xaAirRtTmplS3([
      sym("routine"),
      sym("$x0"),
      [[sym("a"), sym("val")], [sym("b"), sym("val")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        sym("$x1"),
        [sym("ret"), [sym("if"), [sym("$x2"), sym("ua"), sym("ub")], [sym("true")], [null]]]
      ]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], nm, binBinds, nth(2n, sp)))))));
    return xaAirRtW1dU64BuildLoop(tail(specs), cons(form, acc));
  }
}

/** Part 4 of the Group A helper routine bundle: all 25 wrapping 64-bit u64 ALU/compare runtime fallbacks. */
// local
function xaAirRtW1dHelperPart04(): unknown {
  return xaAirRtW1dU64BuildLoop([
    [
      sym("routine"),
      "rt_b_u64",
      sym("un"),
      "rt_w1d_u64_to_val",
      [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
    ],
    [
      sym("routine"),
      "rt_b_u64_to_i64",
      sym("un"),
      "rt_w1d_i64_to_val",
      [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]
    ],
    [
      sym("routine"),
      "rt_b_u64_not",
      sym("un"),
      "rt_w1d_u64_to_val",
      [sym("xor"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")], -1n]
    ],
    [
      sym("routine"),
      "rt_b_u64_bswap",
      sym("un"),
      "rt_w1d_u64_to_val",
      [sym("bswap64"), [sym("call"), "rt_w1d_val_to_low_u64", sym("x")]]
    ],
    [sym("routine"), "rt_b_u64_add", sym("bin"), sym("+")],
    [sym("routine"), "rt_b_u64_sub", sym("bin"), sym("-")],
    [sym("routine"), "rt_b_u64_mul", sym("bin"), sym("*")],
    [sym("routine"), "rt_b_u64_mulhi", sym("bin"), sym("umulh")],
    [sym("routine"), "rt_b_u64_div", sym("div"), sym("udiv")],
    [sym("routine"), "rt_b_u64_rem", sym("div"), sym("urem")],
    [
      sym("routine"),
      "rt_b_u64_add_carry",
      sym("flag"),
      [sym("u<"), [sym("+"), sym("ua"), sym("ub")], sym("ua")]
    ],
    [sym("routine"), "rt_b_u64_sub_borrow", sym("flag"), [sym("u<"), sym("ua"), sym("ub")]],
    [sym("routine"), "rt_b_u64_and", sym("bin"), sym("and")],
    [sym("routine"), "rt_b_u64_or", sym("bin"), sym("or")],
    [sym("routine"), "rt_b_u64_xor", sym("bin"), sym("xor")],
    [sym("routine"), "rt_b_u64_shl", sym("bin"), sym("shl")],
    [sym("routine"), "rt_b_u64_shr", sym("bin"), sym("shr")],
    [sym("routine"), "rt_b_u64_sar", sym("bin"), sym("sar")],
    [sym("routine"), "rt_b_u64_rotl", sym("rot"), sym("shl"), sym("shr")],
    [sym("routine"), "rt_b_u64_rotr", sym("rot"), sym("shr"), sym("shl")],
    [sym("routine"), "rt_b_u64_eq", sym("cmp"), sym("==")],
    [sym("routine"), "rt_b_u64_lt", sym("cmp"), sym("u<")],
    [sym("routine"), "rt_b_u64_le", sym("cmp"), sym("u<=")],
    [sym("routine"), "rt_b_u64_gt", sym("cmp"), sym("u>")],
    [sym("routine"), "rt_b_u64_ge", sym("cmp"), sym("u>=")]
  ], null);
}

/**
 * Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
 * and numeric/BigInt/f64/f32 value conversion helper routines.
 */
export function xaAirRtW1dHelperRoutines(): unknown {
  return xaAirRtW1dConcat([
    xaAirRtW1dHelperPart01(),
    xaAirRtW1dHelperPart02(),
    xaAirRtW1dHelperPart03(),
    xaAirRtW1dHelperPart04()
  ]);
}

/**
 * Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
 * the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
 * `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); when `ret-res` is true, carries and returns `res` for
 * frameless tail-call dispatch. The 16-byte body is also the AArch64 arm (NEON).
 */
export function xaAirRtW1dX64EwRoutine(rname: unknown, vop: unknown, vt: unknown, w: unknown, shGrp: unknown, shVec: unknown, msk: unknown, esz: unknown, bcast: unknown, tail_2: unknown, retRes: unknown): unknown {
  const step = (
    al_truthy(bcast)
      ? xaAirRtTmplS2([
        sym("vstore"),
        sym("$x0"),
        sym("d"),
        sym("off"),
        [sym("$x1"), [sym("vload"), sym("$x0"), sym("x"), sym("off")], sym("vs")]
      ], [sym("$x0"), sym("$x1")], vt, vop)
      : xaAirRtTmplS2([
        sym("vstore"),
        sym("$x0"),
        sym("d"),
        sym("off"),
        [
          sym("$x1"),
          [sym("vload"), sym("$x0"), sym("x"), sym("off")],
          [sym("vload"), sym("$x0"), sym("y"), sym("off")]
        ]
      ], [sym("$x0"), sym("$x1")], vt, vop)
  );
  const s0 = xaAirRtW1dX64SubstOff(step, 0n);
  const s1 = xaAirRtW1dX64SubstOff(step, w);
  const s2 = xaAirRtW1dX64SubstOff(step, (2n * w));
  const s3 = xaAirRtW1dX64SubstOff(step, (3n * w));
  const adv4 = (
    al_truthy(bcast)
      ? [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("grp")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("grp")]]
      ]
      : [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("grp")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("grp")]],
        [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), sym("grp")]]
      ]
  );
  const adv1 = (
    al_truthy(bcast)
      ? [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("vw")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("vw")]]
      ]
      : [
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("vw")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("vw")]],
        [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), sym("vw")]]
      ]
  );
  const adve = (
    al_truthy(bcast)
      ? xaAirRtTmplS1([
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("$x0")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("$x0")]]
      ], sym("$x0"), esz)
      : xaAirRtTmplS1([
        [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), sym("$x0")]],
        [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), sym("$x0")]],
        [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), sym("$x0")]]
      ], sym("$x0"), esz)
  );
  const grpLoop = xaAirRtTmplSubst([
    sym("while"),
    [sym(">"), sym("k"), 0n],
    sym("$x0"),
    sym("$x1"),
    sym("$x2"),
    sym("$x3"),
    [sym("$@"), sym("$x4")],
    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], [s0, s1, s2, s3, xaAirRtW1dX64SubstSymList(adv4, sym("grp"), (4n * w))]);
  const vecLoop = xaAirRtTmplS2([
    sym("while"),
    [sym(">"), sym("k"), 0n],
    sym("$x0"),
    [sym("$@"), sym("$x1")],
    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
  ], [sym("$x0"), sym("$x1")], s0, xaAirRtW1dX64SubstSymList(adv1, sym("vw"), w));
  const tailLoop = xaAirRtTmplS2([
    sym("while"),
    [sym(">"), sym("k"), 0n],
    sym("$x0"),
    [sym("$@"), sym("$x1")],
    [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
  ], [sym("$x0"), sym("$x1")], tail_2, adve);
  const vsBind = (
    al_truthy(bcast)
      ? xaAirRtTmplS2([[sym("vs"), sym("$x0"), [sym("vbcast"), sym("$x0"), sym("$x1")]]], [sym("$x0"), sym("$x1")], vt, bcast)
      : null
  );
  const retForm = (al_truthy(retRes) ? [sym("ret"), sym("res")] : [sym("ret")]);
  const rets = (al_truthy(retRes) ? [sym("val")] : null);
  const body = xaAirRtTmplSubst([
    [sym("set!"), sym("k"), [sym("shr"), sym("n"), sym("$x0")]],
    sym("$x1"),
    [sym("set!"), sym("k"), [sym("and"), [sym("shr"), sym("n"), sym("$x2")], 3n]],
    sym("$x3"),
    [sym("$@"), sym("$x4")],
    [sym("set!"), sym("k"), [sym("and"), sym("n"), sym("$x5")]],
    sym("$x6"),
    sym("$x7")
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6"), sym("$x7")], [
    shGrp,
    grpLoop,
    shVec,
    vecLoop,
    ((w === 32n) ? [[sym("vzeroupper")]] : null),
    msk,
    tailLoop,
    retForm
  ]);
  const baseParams = (
    al_truthy(bcast)
      ? [[sym("dp"), sym("i64")], [sym("xp"), sym("i64")], [sym("n"), sym("i64")], [sym("sc"), sym("f64")]]
      : [[sym("dp"), sym("i64")], [sym("xp"), sym("i64")], [sym("yp"), sym("i64")], [sym("n"), sym("i64")]]
  );
  const params = (al_truthy(retRes) ? append(baseParams, [[sym("res"), sym("val")]]) : baseParams);
  const binds = xaAirRtTmplS2([
    [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
    [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("xp")]],
    [sym("$@"), sym("$x0")],
    [sym("k"), sym("i64"), 0n],
    [sym("$@"), sym("$x1")]
  ], [sym("$x0"), sym("$x1")], (al_truthy(bcast) ? null : [[sym("y"), sym("ptr"), [sym("i64->ptr"), sym("yp")]]]), vsBind);
  return xaAirRtTmplS4([
    sym("routine"),
    sym("$x0"),
    sym("$x1"),
    sym("->"),
    sym("$x2"),
    [sym("attrs"), sym("noguard")],
    cons(sym("impl"), sym("$x3"))
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, params, rets, xaAirRtTmplS2(cons([sym("x86-64"), cons(sym("let"), sym("$x0"))], sym("$x1")), [sym("$x0"), sym("$x1")], cons(binds, body), (
    (w === 16n)
      ? xaAirRtTmplS2([[sym("aarch64"), cons(sym("let"), sym("$x0"))], [sym("portable"), sym("$x1")]], [sym("$x0"), sym("$x1")], cons(binds, body), retForm)
      : [[sym("portable"), retForm]]
  )));
}

/** Replaces the OFF placeholder of a vector step template with a byte offset. */
export function xaAirRtW1dX64SubstOff(step: unknown, off: unknown): unknown {
  return xaAirRtW1dX64SubstSym(step, sym("off"), off);
}

/** Replaces symbol `from` with `to` throughout a nested statement template (explicit-stack tree walk). */
export function xaAirRtW1dX64SubstSym(form: unknown, from: unknown, to_2: unknown): unknown {
  return head(xaAirRtW1dX64SubstSymList([form], from, to_2));
}

/** Replaces symbol `from` with `to` in every form of a list of templates, rebuilding nested lists iteratively. */
export function xaAirRtW1dX64SubstSymList(forms: unknown, from: unknown, to_2: unknown): unknown {
  return xaAirRtW1dX64SubstWalk([cons(forms, null)], from, to_2);
}

/** Explicit-stack tree rebuild for `xa-air-rt-w1d-x64-subst-sym-list`: each frame is (pending . done-reversed). */
export function xaAirRtW1dX64SubstWalk(stk: unknown, from: unknown, to_2: unknown): unknown {
  const fr = head(stk);
  const pending = head(fr);
  const done = tail(fr);
  if ((pending === null)) {
    const built = reverse(done);
    if ((tail(stk) === null)) {
      return built;
    } else {
      const up = head(tail(stk));
      return xaAirRtW1dX64SubstWalk(cons(cons(head(up), cons(built, tail(up))), tail(tail(stk))), from, to_2);
    }
  } else if (pairp(head(pending))) {
    return xaAirRtW1dX64SubstWalk(cons(cons(head(pending), null), cons(cons(tail(pending), done), tail(stk))), from, to_2);
  } else {
    const x = head(pending);
    return xaAirRtW1dX64SubstWalk(cons(cons(tail(pending), cons((al_eq(x, from) ? to_2 : x), done)), tail(stk)), from, to_2);
  }
}

/**
 * Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) behind the f64/f32/i32 vector add/mul/
 * scale lane routines.
 */
export function xaAirRtW1dX64EwRoutines(): unknown {
  return [
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_add_avx", sym("vadd"), [sym("vec"), sym("f64"), 4n], 32n, 4n, 2n, 3n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_add_sse", sym("vadd"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fadd"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_avx", sym("vmul"), [sym("vec"), sym("f64"), 4n], 32n, 4n, 2n, 3n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_sse", sym("vmul"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, null, [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], [sym("load"), sym("f64"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_avx", sym("vmul"), [sym("vec"), sym("f64"), 4n], 32n, 4n, 2n, 3n, 8n, sym("sc"), [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
    ], null),
    xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_sse", sym("vmul"), [sym("vec"), sym("f64"), 2n], 16n, 3n, 1n, 1n, 8n, sym("sc"), [
      sym("store"),
      sym("f64"),
      sym("d"),
      0n,
      [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")]
    ], null),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_avx", sym("vadd"), [sym("vec"), sym("f32"), 8n], 32n, 5n, 3n, 7n, 4n, null, [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_sse", sym("vadd"), [sym("vec"), sym("f32"), 4n], 16n, 4n, 2n, 3n, 4n, null, [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-add"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("load"), sym("f32"), sym("y"), 0n]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_avx", sym("vmul"), [sym("vec"), sym("f32"), 8n], 32n, 5n, 3n, 7n, 4n, [sym("f64->f32"), sym("sc")], [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("f64->f32"), sym("sc")]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_sse", sym("vmul"), [sym("vec"), sym("f32"), 4n], 16n, 4n, 2n, 3n, 4n, [sym("f64->f32"), sym("sc")], [
      sym("store"),
      sym("f32"),
      sym("d"),
      0n,
      [sym("f32-mul"), [sym("load"), sym("f32"), sym("x"), 0n], [sym("f64->f32"), sym("sc")]]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_i32_add_avx", sym("vadd"), [sym("vec"), sym("i32"), 8n], 32n, 5n, 3n, 7n, 4n, null, [
      sym("store"),
      sym("i32"),
      sym("d"),
      0n,
      [
        sym("trunc"),
        sym("i32"),
        [
          sym("+"),
          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("x"), 0n]],
          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("y"), 0n]]
        ]
      ]
    ], true),
    xaAirRtW1dX64EwRoutine("rt_w1x_i32_add_sse", sym("vadd"), [sym("vec"), sym("i32"), 4n], 16n, 4n, 2n, 3n, 4n, null, [
      sym("store"),
      sym("i32"),
      sym("d"),
      0n,
      [
        sym("trunc"),
        sym("i32"),
        [
          sym("+"),
          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("x"), 0n]],
          [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("y"), 0n]]
        ]
      ]
    ], true)
  ];
}

/** Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged. */
export function xaAirRtW1dA64Shared(): unknown {
  return ["rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse", "rt_w1x_f64_mul_add1_sse"];
}

/**
 * Gives each routine form named in `names` an aarch64 `impl` arm equal to its x86-64 arm; others pass through. Raises
 * unless every name matched exactly one routine, so a rename cannot leave a kernel on its portable stub.
 */
export function xaAirRtW1dShareX64Arms(names: unknown, forms: unknown, acc: unknown): unknown {
  if ((forms === null)) {
    if (al_truthy(xaAirRtW1dAllOnceP(names, acc))) {
      return reverse(acc);
    } else {
      throw new Error("xa-air-rt-w1d: a shared x86-64 kernel name matches no routine or several");
    }
  } else {
    const f = head(forms);
    return xaAirRtW1dShareX64Arms(names, tail(forms), cons((al_truthy(xaAirDualStrMemP(nth(1n, f), names)) ? xaAirRtW1dAddA64Arm(f) : f), acc));
  }
}

/** Number of routine forms in `forms` named `name`. */
export function xaAirRtW1dNameCount(forms: unknown, name: unknown, n: unknown): unknown {
  if ((forms === null)) {
    return n;
  } else {
    return xaAirRtW1dNameCount(tail(forms), name, (al_equal(nth(1n, head(forms)), name) ? al_wrap((n + 1n)) : n));
  }
}

/** Whether every name in `names` names exactly one routine form in `forms`. */
export function xaAirRtW1dAllOnceP(names: unknown, forms: unknown): unknown {
  if ((names === null)) {
    return true;
  } else if ((!(xaAirRtW1dNameCount(forms, head(names), 0n) === 1n))) {
    return null;
  } else {
    return xaAirRtW1dAllOnceP(tail(names), forms);
  }
}

/** Whether an `impl` arm list already has an arm for target symbol `tgt`. */
export function xaAirRtW1dHasArmP(arms: unknown, tgt: unknown): unknown {
  if ((arms === null)) {
    return null;
  } else if ((pairp(head(arms)) && al_eq(head(head(arms)), tgt))) {
    return true;
  } else {
    return xaAirRtW1dHasArmP(tail(arms), tgt);
  }
}

/**
 * Inserts `(aarch64 . S)` right after the `(x86-64 . S)` arm of a `(routine name params -> rets (attrs ...) (impl ...))`
 * form, raising if the form does not have that shape or already has an aarch64 arm.
 */
export function xaAirRtW1dAddA64Arm(f: unknown): unknown {
  const impl = nth(6n, f);
  const x86 = ((pairp(impl) && al_eq(head(impl), sym("impl"))) ? nth(1n, impl) : null);
  if ((!(pairp(x86) &&
    al_eq(head(x86), sym("x86-64")) &&
    (xaListLen(f) === 7n) &&
    (!(al_truthy(xaAirRtW1dHasArmP(tail(impl), sym("aarch64")))))))) {
    throw new Error(("xa-air-rt-w1d: cannot share the x86-64 arm of " + al_str(nth(1n, f))));
  } else {
    return [
      nth(0n, f),
      nth(1n, f),
      nth(2n, f),
      nth(3n, f),
      nth(4n, f),
      nth(5n, f),
      cons(sym("impl"), cons(x86, cons(cons(sym("aarch64"), tail(x86)), tail(tail(impl)))))
    ];
  }
}

/** Builds one loaded/widened f64 vector operand for AVX2 (w=4) or NEON (w=2) reduction kernels. */
// local
function xaAirRtW1dSimdRedLoad(p: unknown, off: unknown, f32P: unknown, w: unknown): unknown {
  if (al_truthy(f32P)) {
    return xaAirRtTmplS3([
      sym("vwiden"),
      [sym("vec"), sym("f64"), sym("$x0")],
      [sym("vload"), [sym("vec"), sym("f32"), sym("$x0")], sym("$x1"), sym("$x2")]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], w, p, off);
  } else {
    return xaAirRtTmplS3([sym("vload"), [sym("vec"), sym("f64"), sym("$x0")], sym("$x1"), sym("$x2")], [sym("$x0"), sym("$x1"), sym("$x2")], w, p, off);
  }
}

/** Emits one reduction step `(set! acc ...)` per accumulator in `accs`, advancing byte offset by `stride`. */
// local
function xaAirRtW1dSimdRedSteps(accs: unknown, off: unknown, stride: unknown, dotP: unknown, f32P: unknown, w: unknown, r: unknown): unknown {
  if ((accs === null)) {
    return reverse(r);
  } else {
    const a = head(accs);
    const rhs = (
      al_truthy(dotP)
        ? [
          sym("vfma"),
          xaAirRtW1dSimdRedLoad(sym("ca"), off, f32P, w),
          xaAirRtW1dSimdRedLoad(sym("cb"), off, f32P, w),
          a
        ]
        : [sym("vadd"), a, xaAirRtW1dSimdRedLoad(sym("cur"), off, f32P, w)]
    );
    return xaAirRtW1dSimdRedSteps(tail(accs), al_wrap((off + stride)), stride, dotP, f32P, w, xaAirRtTmplS3(cons([sym("set!"), sym("$x0"), sym("$x1")], sym("$x2")), [sym("$x0"), sym("$x1"), sym("$x2")], a, rhs, r));
  }
}

/** Emits pointer-advance statement(s) for 1-pointer (sum) or 2-pointer (dot) reduction loops. */
// local
function xaAirRtW1dSimdRedAdv(dotP: unknown, delta: unknown): unknown {
  if (al_truthy(dotP)) {
    return xaAirRtTmplS1([
      [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), sym("$x0")]],
      [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), sym("$x0")]]
    ], sym("$x0"), delta);
  } else {
    return xaAirRtTmplS1([[sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), sym("$x0")]]], sym("$x0"), delta);
  }
}

/** Emits `(acc (vec f64 w) (vzero (vec f64 w)))` bindings for every accumulator name in `names`. */
// local
function xaAirRtW1dSimdVzeroBinds(names: unknown, w: unknown, r: unknown): unknown {
  if ((names === null)) {
    return reverse(r);
  } else {
    const vt = [sym("vec"), sym("f64"), w];
    return xaAirRtW1dSimdVzeroBinds(tail(names), w, xaAirRtTmplS3(cons([sym("$x0"), sym("$x1"), [sym("vzero"), sym("$x1")]], sym("$x2")), [sym("$x0"), sym("$x1"), sym("$x2")], head(names), vt, r));
  }
}

/** Builds the horizontal-reduction and scalar tail for f64 (16B step + pair sum + 1 scalar) or f32 (hsum + scalar loop). */
// local
function xaAirRtW1dSimdRedTail(dotP: unknown, f32P: unknown, x86P: unknown): unknown {
  if (al_truthy(f32P)) {
    const hsum = (
      al_truthy(x86P)
        ? [
          sym("let*"),
          [
            [
              sym("hi"),
              [sym("vec"), sym("f64"), 2n],
              [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 1n]
            ],
            [
              sym("lo"),
              [sym("vec"), sym("f64"), 2n],
              [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 0n]
            ]
          ],
          [sym("vzeroupper")],
          [
            sym("set!"),
            sym("acc"),
            [
              sym("fadd"),
              [
                sym("fadd"),
                [
                  sym("fadd"),
                  [sym("fadd"), sym("acc"), [sym("vget"), sym("f64"), sym("lo"), 0n]],
                  [sym("vget"), sym("f64"), sym("lo"), 1n]
                ],
                [sym("vget"), sym("f64"), sym("hi"), 0n]
              ],
              [sym("vget"), sym("f64"), sym("hi"), 1n]
            ]
          ]
        ]
        : [
          sym("set!"),
          sym("acc"),
          [
            sym("fadd"),
            [
              sym("fadd"),
              [
                sym("fadd"),
                [sym("fadd"), sym("acc"), [sym("vget"), sym("f64"), sym("a0"), 0n]],
                [sym("vget"), sym("f64"), sym("a0"), 1n]
              ],
              [sym("vget"), sym("f64"), sym("b0"), 0n]
            ],
            [sym("vget"), sym("f64"), sym("b0"), 1n]
          ]
        ]
    );
    const scStep = (
      al_truthy(dotP)
        ? [
          sym("set!"),
          sym("acc"),
          [
            sym("fadd"),
            sym("acc"),
            [
              sym("fmul"),
              [sym("f32->f64"), [sym("load"), sym("f32"), sym("ca"), 0n]],
              [sym("f32->f64"), [sym("load"), sym("f32"), sym("cb"), 0n]]
            ]
          ]
        ]
        : [
          sym("set!"),
          sym("acc"),
          [sym("fadd"), sym("acc"), [sym("f32->f64"), [sym("load"), sym("f32"), sym("cur"), 0n]]]
        ]
    );
    return xaAirRtTmplS3([
      sym("$x0"),
      [
        sym("while"),
        [sym("<"), sym("k"), sym("m")],
        sym("$x1"),
        [sym("$@"), sym("$x2")],
        [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
      ],
      [sym("ret"), sym("acc")]
    ], [sym("$x0"), sym("$x1"), sym("$x2")], hsum, scStep, xaAirRtW1dSimdRedAdv(dotP, 4n));
  } else {
    const v2Step = (
      al_truthy(dotP)
        ? [
          sym("set!"),
          sym("x"),
          [
            sym("vadd"),
            sym("x"),
            [
              sym("vmul"),
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n],
              [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
            ]
          ]
        ]
        : [
          sym("set!"),
          sym("x"),
          [sym("vadd"), sym("x"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), 0n]]
        ]
    );
    const scStep = (
      al_truthy(dotP)
        ? [
          sym("if"),
          [sym("<"), sym("k"), sym("m")],
          [
            sym("set!"),
            sym("res"),
            [
              sym("fadd"),
              sym("res"),
              [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
            ]
          ]
        ]
        : [
          sym("if"),
          [sym("<"), sym("k"), sym("m")],
          [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
        ]
    );
    const xLet = xaAirRtTmplS4([
      sym("let"),
      [[sym("x"), [sym("vec"), sym("f64"), 2n], sym("$x0")]],
      [
        sym("if"),
        [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
        [
          sym("progn"),
          sym("$x1"),
          [sym("$@"), sym("$x2")],
          [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
        ]
      ],
      [
        sym("set!"),
        sym("res"),
        [sym("fadd"), [sym("vget"), sym("f64"), sym("x"), 0n], [sym("vget"), sym("f64"), sym("x"), 1n]]
      ],
      sym("$x3")
    ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], (al_truthy(x86P) ? [sym("vadd"), sym("lo"), sym("hi")] : [sym("vadd"), sym("a0"), sym("b0")]), v2Step, xaAirRtW1dSimdRedAdv(dotP, 16n), scStep);
    return [
      (
        al_truthy(x86P)
          ? [
            sym("let*"),
            [
              [
                sym("hi"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 1n]
              ],
              [
                sym("lo"),
                [sym("vec"), sym("f64"), 2n],
                [sym("vget"), [sym("vec"), sym("f64"), 2n], sym("y0"), 0n]
              ]
            ],
            [sym("vzeroupper")],
            xLet
          ]
          : xLet
      ),
      [sym("ret"), sym("res")]
    ];
  }
}

/**
 * Parameterized builder for all four AVX2+FMA / NEON 4-accumulator reduction kernels
 * (`rt_w1x_f64_sum_avx`, `rt_w1x_f64_dot_avx`, `rt_w1x_f32_sum_avx`, `rt_w1x_f32_dot_avx`).
 */
// local
function xaAirRtW1dSimdRedAvx(rname: unknown, dotP: unknown, f32P: unknown): unknown {
  const pt = (al_truthy(f32P) ? sym("i64") : sym("ptr"));
  const params = (
    al_truthy(dotP)
      ? xaAirRtTmplS1([[sym("pa"), sym("$x0")], [sym("pb"), sym("$x0")], [sym("m"), sym("i64")]], sym("$x0"), pt)
      : xaAirRtTmplS1([[sym("p"), sym("$x0")], [sym("m"), sym("i64")]], sym("$x0"), pt)
  );
  const pBinds = (
    al_truthy(dotP)
      ? (
        al_truthy(f32P)
          ? [
            [sym("ca"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
            [sym("cb"), sym("ptr"), [sym("i64->ptr"), sym("pb")]]
          ]
          : [[sym("ca"), sym("ptr"), sym("pa")], [sym("cb"), sym("ptr"), sym("pb")]]
      )
      : (
        al_truthy(f32P)
          ? [[sym("cur"), sym("ptr"), [sym("i64->ptr"), sym("p")]]]
          : [[sym("cur"), sym("ptr"), sym("p")]]
      )
  );
  const rBind = [
    (
      al_truthy(f32P)
        ? [sym("acc"), sym("f64"), [sym("f"), 0.0]]
        : [sym("res"), sym("f64"), [sym("f"), 0.0]]
    )
  ];
  const st86 = (al_truthy(f32P) ? 16n : 32n);
  const sta64 = (al_truthy(f32P) ? 8n : 16n);
  const x86Binds = xaAirRtTmplS3([
    [sym("$@"), sym("$x0")],
    [sym("$@"), sym("$x1")],
    [sym("k"), sym("i64"), 0n],
    [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
    [sym("lim32"), sym("i64"), [sym("and"), sym("m"), -32n]],
    [sym("$@"), sym("$x2")]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], xaAirRtW1dSimdVzeroBinds([sym("y0"), sym("y1"), sym("y2"), sym("y3")], 4n, null), pBinds, rBind);
  const x86Body = xaAirRtTmplSubst([
    [
      sym("while"),
      [sym("<"), sym("k"), sym("lim32")],
      [sym("$@"), sym("$x0")],
      [sym("$@"), sym("$x1")],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 32n]]
    ],
    [
      sym("if"),
      [sym("<"), sym("k"), sym("lim16")],
      [
        sym("progn"),
        [sym("$@"), sym("$x2")],
        [sym("$@"), sym("$x3")],
        [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
      ]
    ],
    [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y1")]],
    [sym("set!"), sym("y2"), [sym("vadd"), sym("y2"), sym("y3")]],
    [sym("set!"), sym("y0"), [sym("vadd"), sym("y0"), sym("y2")]],
    [
      sym("while"),
      [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
      [sym("$@"), sym("$x4")],
      [sym("$@"), sym("$x5")],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
    ],
    [sym("$@"), sym("$x6")]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6")], [
    xaAirRtW1dSimdRedSteps([sym("y0"), sym("y1"), sym("y2"), sym("y3"), sym("y0"), sym("y1"), sym("y2"), sym("y3")], 0n, st86, dotP, f32P, 4n, null),
    xaAirRtW1dSimdRedAdv(dotP, al_wrap((8n * st86))),
    xaAirRtW1dSimdRedSteps([sym("y0"), sym("y1"), sym("y2"), sym("y3")], 0n, st86, dotP, f32P, 4n, null),
    xaAirRtW1dSimdRedAdv(dotP, al_wrap((4n * st86))),
    xaAirRtW1dSimdRedSteps([sym("y0")], 0n, st86, dotP, f32P, 4n, null),
    xaAirRtW1dSimdRedAdv(dotP, st86),
    xaAirRtW1dSimdRedTail(dotP, f32P, true)
  ]);
  const a64Binds = xaAirRtTmplS3([
    [sym("$@"), sym("$x0")],
    [sym("$@"), sym("$x1")],
    [sym("k"), sym("i64"), 0n],
    [sym("lim16"), sym("i64"), [sym("and"), sym("m"), -16n]],
    [sym("$@"), sym("$x2")]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], xaAirRtW1dSimdVzeroBinds([sym("a0"), sym("b0"), sym("a1"), sym("b1"), sym("a2"), sym("b2"), sym("a3"), sym("b3")], 2n, null), pBinds, rBind);
  const a64Body = xaAirRtTmplSubst([
    [
      sym("while"),
      [sym("<"), sym("k"), sym("lim16")],
      [sym("$@"), sym("$x0")],
      [sym("$@"), sym("$x1")],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 16n]]
    ],
    [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a1")]],
    [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b1")]],
    [sym("set!"), sym("a2"), [sym("vadd"), sym("a2"), sym("a3")]],
    [sym("set!"), sym("b2"), [sym("vadd"), sym("b2"), sym("b3")]],
    [sym("set!"), sym("a0"), [sym("vadd"), sym("a0"), sym("a2")]],
    [sym("set!"), sym("b0"), [sym("vadd"), sym("b0"), sym("b2")]],
    [
      sym("while"),
      [sym("<="), [sym("+"), sym("k"), 4n], sym("m")],
      [sym("$@"), sym("$x2")],
      [sym("$@"), sym("$x3")],
      [sym("set!"), sym("k"), [sym("+"), sym("k"), 4n]]
    ],
    [sym("$@"), sym("$x4")]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], [
    xaAirRtW1dSimdRedSteps([sym("a0"), sym("b0"), sym("a1"), sym("b1"), sym("a2"), sym("b2"), sym("a3"), sym("b3")], 0n, sta64, dotP, f32P, 2n, null),
    xaAirRtW1dSimdRedAdv(dotP, al_wrap((8n * sta64))),
    xaAirRtW1dSimdRedSteps([sym("a0"), sym("b0")], 0n, sta64, dotP, f32P, 2n, null),
    xaAirRtW1dSimdRedAdv(dotP, al_wrap((2n * sta64))),
    xaAirRtW1dSimdRedTail(dotP, f32P, null)
  ]);
  return xaAirRtTmplS4([
    sym("routine"),
    sym("$x0"),
    sym("$x1"),
    sym("->"),
    [sym("f64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [sym("x86-64"), cons(sym("let"), sym("$x2"))],
      [sym("aarch64"), cons(sym("let"), sym("$x3"))],
      [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], rname, params, cons(x86Binds, x86Body), cons(a64Binds, a64Body));
}

/** Emits SSE2 2-lane reduction step(s) for `rt_w1x_f64_sum_sse` and `rt_w1x_f64_dot_sse`. */
// local
function xaAirRtW1dSimdSseSteps(accs: unknown, off: unknown, dotP: unknown, r: unknown): unknown {
  if ((accs === null)) {
    return reverse(r);
  } else {
    const a = head(accs);
    const rhs = (
      al_truthy(dotP)
        ? xaAirRtTmplS2([
          sym("vadd"),
          sym("$x0"),
          [
            sym("vmul"),
            [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), sym("$x1")],
            [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), sym("$x1")]
          ]
        ], [sym("$x0"), sym("$x1")], a, off)
        : xaAirRtTmplS2([sym("vadd"), sym("$x0"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cur"), sym("$x1")]], [sym("$x0"), sym("$x1")], a, off)
    );
    return xaAirRtW1dSimdSseSteps(tail(accs), al_wrap((off + 16n)), dotP, xaAirRtTmplS3(cons([sym("set!"), sym("$x0"), sym("$x1")], sym("$x2")), [sym("$x0"), sym("$x1"), sym("$x2")], a, rhs, r));
  }
}

/** Parameterized builder for SSE2 4-accumulator f64 reduction kernels (`rt_w1x_f64_sum_sse` / `rt_w1x_f64_dot_sse`). */
// local
function xaAirRtW1dSimdRedSse(rname: unknown, dotP: unknown): unknown {
  const params = (
    al_truthy(dotP)
      ? [[sym("pa"), sym("ptr")], [sym("pb"), sym("ptr")], [sym("m"), sym("i64")]]
      : [[sym("p"), sym("ptr")], [sym("m"), sym("i64")]]
  );
  const pBinds = (
    al_truthy(dotP)
      ? [[sym("ca"), sym("ptr"), sym("pa")], [sym("cb"), sym("ptr"), sym("pb")]]
      : [[sym("cur"), sym("ptr"), sym("p")]]
  );
  const binds = xaAirRtTmplS2([
    [sym("$@"), sym("$x0")],
    [sym("$@"), sym("$x1")],
    [sym("k"), sym("i64"), 0n],
    [sym("lim8"), sym("i64"), [sym("and"), sym("m"), -8n]],
    [sym("res"), sym("f64"), [sym("f"), 0.0]]
  ], [sym("$x0"), sym("$x1")], xaAirRtW1dSimdVzeroBinds([sym("x0"), sym("x1"), sym("x2"), sym("x3")], 2n, null), pBinds);
  const scStep = (
    al_truthy(dotP)
      ? [
        sym("if"),
        [sym("<"), sym("k"), sym("m")],
        [
          sym("set!"),
          sym("res"),
          [
            sym("fadd"),
            sym("res"),
            [sym("fmul"), [sym("load"), sym("f64"), sym("ca"), 0n], [sym("load"), sym("f64"), sym("cb"), 0n]]
          ]
        ]
      ]
      : [
        sym("if"),
        [sym("<"), sym("k"), sym("m")],
        [sym("set!"), sym("res"), [sym("fadd"), sym("res"), [sym("load"), sym("f64"), sym("cur"), 0n]]]
      ]
  );
  return xaAirRtTmplSubst([
    sym("routine"),
    sym("$x0"),
    sym("$x1"),
    sym("->"),
    [sym("f64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          sym("$x2"),
          [
            sym("while"),
            [sym("<"), sym("k"), sym("lim8")],
            [sym("$@"), sym("$x3")],
            [sym("$@"), sym("$x4")],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 8n]]
          ],
          [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x1")]],
          [sym("set!"), sym("x2"), [sym("vadd"), sym("x2"), sym("x3")]],
          [sym("set!"), sym("x0"), [sym("vadd"), sym("x0"), sym("x2")]],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("k"), 2n], sym("m")],
            [sym("$@"), sym("$x5")],
            [sym("$@"), sym("$x6")],
            [sym("set!"), sym("k"), [sym("+"), sym("k"), 2n]]
          ],
          [
            sym("set!"),
            sym("res"),
            [sym("fadd"), [sym("vget"), sym("f64"), sym("x0"), 0n], [sym("vget"), sym("f64"), sym("x0"), 1n]]
          ],
          sym("$x7"),
          [sym("ret"), sym("res")]
        ]
      ],
      [sym("portable"), [sym("ret"), [sym("f"), 0.0]]]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5"), sym("$x6"), sym("$x7")], [
    rname,
    params,
    binds,
    xaAirRtW1dSimdSseSteps([sym("x0"), sym("x1"), sym("x2"), sym("x3")], 0n, dotP, null),
    xaAirRtW1dSimdRedAdv(dotP, 64n),
    xaAirRtW1dSimdSseSteps([sym("x0")], 0n, dotP, null),
    xaAirRtW1dSimdRedAdv(dotP, 16n),
    scStep
  ]);
}

/** Parts 1-6 of the register-resident SIMD kernel bundle: f64/f32 sum/dot (AVX2+NEON and SSE2) and f64 axpy. */
// local
function xaAirRtW1dSimdPart0106(): unknown {
  return [
    xaAirRtW1dSimdRedAvx("rt_w1x_f64_sum_avx", null, null),
    xaAirRtW1dSimdRedSse("rt_w1x_f64_sum_sse", null),
    xaAirRtW1dSimdRedAvx("rt_w1x_f64_dot_avx", true, null),
    xaAirRtW1dSimdRedSse("rt_w1x_f64_dot_sse", true),
    [
      sym("routine"),
      "rt_w1x_f64_axpy_avx",
      [
        [sym("dp"), sym("i64")],
        [sym("px"), sym("i64")],
        [sym("py"), sym("i64")],
        [sym("nf"), sym("i64")],
        [sym("nu"), sym("i64")],
        [sym("sc"), sym("f64")],
        [sym("res"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
              [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("px")]],
              [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("py")]],
              [sym("vs"), [sym("vec"), sym("f64"), 4n], [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("sc")]],
              [sym("k"), sym("i64"), [sym("shr"), sym("nf"), 2n]]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("d"),
                0n,
                [
                  sym("vfma"),
                  sym("vs"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("x"), 0n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("y"), 0n]
                ]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("d"),
                32n,
                [
                  sym("vfma"),
                  sym("vs"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("x"), 32n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("y"), 32n]
                ]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("d"),
                64n,
                [
                  sym("vfma"),
                  sym("vs"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("x"), 64n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("y"), 64n]
                ]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("d"),
                96n,
                [
                  sym("vfma"),
                  sym("vs"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("x"), 96n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("y"), 96n]
                ]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 128n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 128n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 128n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("set!"), sym("k"), [sym("and"), sym("nf"), 3n]],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("d"),
                0n,
                [
                  sym("vfma"),
                  sym("vs"),
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("x"), 0n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("y"), 0n]
                ]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 32n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 32n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("vzeroupper")],
            [sym("set!"), sym("k"), sym("nu")],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("store"),
                sym("f64"),
                sym("d"),
                0n,
                [
                  sym("fadd"),
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")],
                  [sym("load"), sym("f64"), sym("y"), 0n]
                ]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 8n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 8n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 8n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("res")]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("let"),
            [
              [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
              [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("px")]],
              [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("py")]],
              [sym("vs"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("sc")]],
              [sym("k"), sym("i64"), sym("nf")]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("let*"),
                [
                  [
                    sym("y0"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("y"), 0n]
                  ],
                  [
                    sym("y1"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("y"), 16n]
                  ],
                  [
                    sym("x0"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("x"), 0n]
                  ],
                  [
                    sym("x1"),
                    [sym("vec"), sym("f64"), 2n],
                    [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("x"), 16n]
                  ],
                  [sym("r0"), [sym("vec"), sym("f64"), 2n], [sym("vfma"), sym("vs"), sym("x0"), sym("y0")]],
                  [sym("r1"), [sym("vec"), sym("f64"), 2n], [sym("vfma"), sym("vs"), sym("x1"), sym("y1")]]
                ],
                [sym("vstore"), [sym("vec"), sym("f64"), 2n], sym("d"), 0n, sym("r0")],
                [sym("vstore"), [sym("vec"), sym("f64"), 2n], sym("d"), 16n, sym("r1")]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 32n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 32n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("set!"), sym("k"), sym("nu")],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("store"),
                sym("f64"),
                sym("d"),
                0n,
                [
                  sym("fadd"),
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")],
                  [sym("load"), sym("f64"), sym("y"), 0n]
                ]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 8n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 8n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 8n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("res")]
          ]
        ],
        [sym("portable"), [sym("ret"), sym("res")]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_f64_axpy_sse",
      [
        [sym("dp"), sym("i64")],
        [sym("px"), sym("i64")],
        [sym("py"), sym("i64")],
        [sym("nu"), sym("i64")],
        [sym("sc"), sym("f64")],
        [sym("res"), sym("val")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [sym("d"), sym("ptr"), [sym("i64->ptr"), sym("dp")]],
              [sym("x"), sym("ptr"), [sym("i64->ptr"), sym("px")]],
              [sym("y"), sym("ptr"), [sym("i64->ptr"), sym("py")]],
              [sym("vs"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("sc")]],
              [sym("k"), sym("i64"), [sym("shr"), sym("nu"), 1n]]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 2n],
                sym("d"),
                0n,
                [
                  sym("vadd"),
                  [sym("vmul"), [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("x"), 0n], sym("vs")],
                  [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("y"), 0n]
                ]
              ],
              [sym("set!"), sym("d"), [sym("ptr+"), sym("d"), 16n]],
              [sym("set!"), sym("x"), [sym("ptr+"), sym("x"), 16n]],
              [sym("set!"), sym("y"), [sym("ptr+"), sym("y"), 16n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [
              sym("if"),
              [sym("!="), [sym("and"), sym("nu"), 1n], 0n],
              [
                sym("store"),
                sym("f64"),
                sym("d"),
                0n,
                [
                  sym("fadd"),
                  [sym("fmul"), [sym("load"), sym("f64"), sym("x"), 0n], sym("sc")],
                  [sym("load"), sym("f64"), sym("y"), 0n]
                ]
              ]
            ],
            [sym("ret"), sym("res")]
          ]
        ],
        [sym("portable"), [sym("ret"), sym("res")]]
      ]
    ],
    xaAirRtW1dSimdRedAvx("rt_w1x_f32_sum_avx", null, true),
    xaAirRtW1dSimdRedAvx("rt_w1x_f32_dot_avx", true, true)
  ];
}

/**
 * Part 7 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
 * `rt_w1x_i32_sum_avx` .. `rt_w1x_find_byte_avx` (3 routines), verbatim in template order.
 */
// local
function xaAirRtW1dSimdPart07(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1x_i32_sum_avx",
      [[sym("p"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [
              [sym("s0"), [sym("vec"), sym("i64"), 4n], [sym("vzero"), [sym("vec"), sym("i64"), 4n]]],
              [sym("s1"), [sym("vec"), sym("i64"), 4n], [sym("vzero"), [sym("vec"), sym("i64"), 4n]]],
              [sym("s2"), [sym("vec"), sym("i64"), 4n], [sym("vzero"), [sym("vec"), sym("i64"), 4n]]],
              [sym("s3"), [sym("vec"), sym("i64"), 4n], [sym("vzero"), [sym("vec"), sym("i64"), 4n]]],
              [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("k"), sym("i64"), [sym("shr"), sym("n"), 4n]],
              [sym("buf"), sym("ptr"), [sym("alloca"), 32n]],
              [sym("s"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("set!"),
                sym("s0"),
                [
                  sym("vadd"),
                  sym("s0"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 4n],
                    [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("c"), 0n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s1"),
                [
                  sym("vadd"),
                  sym("s1"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 4n],
                    [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("c"), 16n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s2"),
                [
                  sym("vadd"),
                  sym("s2"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 4n],
                    [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("c"), 32n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s3"),
                [
                  sym("vadd"),
                  sym("s3"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 4n],
                    [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("c"), 48n]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 64n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("set!"), sym("k"), [sym("and"), [sym("shr"), sym("n"), 2n], 3n]],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("set!"),
                sym("s0"),
                [
                  sym("vadd"),
                  sym("s0"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 4n],
                    [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("c"), 0n]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 16n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [
              sym("vstore"),
              [sym("vec"), sym("i64"), 4n],
              sym("buf"),
              0n,
              [sym("vadd"), [sym("vadd"), sym("s0"), sym("s1")], [sym("vadd"), sym("s2"), sym("s3")]]
            ],
            [sym("vzeroupper")],
            [
              sym("set!"),
              sym("s"),
              [
                sym("+"),
                [sym("+"), [sym("load"), sym("i64"), sym("buf"), 0n], [sym("load"), sym("i64"), sym("buf"), 8n]],
                [sym("+"), [sym("load"), sym("i64"), sym("buf"), 16n], [sym("load"), sym("i64"), sym("buf"), 24n]]
              ]
            ],
            [sym("set!"), sym("k"), [sym("and"), sym("n"), 3n]],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("set!"),
                sym("s"),
                [sym("+"), sym("s"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 0n]]]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 4n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("s")]
          ]
        ],
        [
          sym("aarch64"),
          [
            sym("let"),
            [
              [sym("s0"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]],
              [sym("s1"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]],
              [sym("s2"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]],
              [sym("s3"), [sym("vec"), sym("i64"), 2n], [sym("vzero"), [sym("vec"), sym("i64"), 2n]]],
              [sym("c"), sym("ptr"), [sym("i64->ptr"), sym("p")]],
              [sym("k"), sym("i64"), [sym("shr"), sym("n"), 3n]],
              [sym("s"), sym("i64"), 0n]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("set!"),
                sym("s0"),
                [
                  sym("vadd"),
                  sym("s0"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 2n],
                    [sym("vload"), [sym("vec"), sym("i32"), 2n], sym("c"), 0n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s1"),
                [
                  sym("vadd"),
                  sym("s1"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 2n],
                    [sym("vload"), [sym("vec"), sym("i32"), 2n], sym("c"), 8n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s2"),
                [
                  sym("vadd"),
                  sym("s2"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 2n],
                    [sym("vload"), [sym("vec"), sym("i32"), 2n], sym("c"), 16n]
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("s3"),
                [
                  sym("vadd"),
                  sym("s3"),
                  [
                    sym("vwiden"),
                    [sym("vec"), sym("i64"), 2n],
                    [sym("vload"), [sym("vec"), sym("i32"), 2n], sym("c"), 24n]
                  ]
                ]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [
              sym("set!"),
              sym("s"),
              [
                sym("vred"),
                sym("add"),
                [sym("vadd"), [sym("vadd"), sym("s0"), sym("s1")], [sym("vadd"), sym("s2"), sym("s3")]]
              ]
            ],
            [sym("set!"), sym("k"), [sym("and"), sym("n"), 7n]],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("set!"),
                sym("s"),
                [sym("+"), sym("s"), [sym("sext"), sym("i64"), [sym("load"), sym("i32"), sym("c"), 0n]]]
              ],
              [sym("set!"), sym("c"), [sym("ptr+"), sym("c"), 4n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("ret"), sym("s")]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_eq_bytes",
      [[sym("pa"), sym("i64")], [sym("n"), sym("i64")], [sym("pb"), sym("i64")], [sym("lb"), sym("i64")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [sym("if"), [sym("!="), sym("n"), sym("lb")], [sym("ret"), 0n]],
          [sym("if"), [sym("=="), sym("pa"), sym("pb")], [sym("ret"), 1n]],
          [
            sym("if"),
            [sym(">="), sym("n"), 16n],
            [
              sym("let"),
              [
                [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
                [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("pb")]]
              ],
              [
                sym("if"),
                [sym("<="), sym("n"), 32n],
                [
                  sym("ret"),
                  [
                    sym("select"),
                    [
                      sym("=="),
                      [
                        sym("and"),
                        [
                          sym("vmask"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                          ]
                        ],
                        [
                          sym("vmask"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                          ]
                        ]
                      ],
                      65535n
                    ],
                    1n,
                    0n
                  ]
                ]
              ],
              [
                sym("if"),
                [
                  sym("and"),
                  [sym(">="), sym("n"), 64n],
                  [
                    sym("!="),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("sym-addr"), "rt_has_avx2_fma"]], 0n],
                    0n
                  ]
                ],
                [sym("tailcall"), "rt_w1x_eq_bytes_avx", sym("pa"), sym("pb"), sym("n")]
              ],
              [
                sym("let"),
                [
                  [sym("a0"), sym("ptr"), sym("a")],
                  [sym("b0"), sym("ptr"), sym("b")],
                  [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("n"), 1n], 5n]]
                ],
                [
                  sym("if"),
                  [
                    sym("!="),
                    [
                      sym("and"),
                      [
                        sym("vmask"),
                        [
                          sym("veq"),
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 32n]],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 32n]]
                        ]
                      ],
                      [
                        sym("vmask"),
                        [
                          sym("veq"),
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), [sym("-"), sym("n"), 16n]],
                          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), [sym("-"), sym("n"), 16n]]
                        ]
                      ]
                    ],
                    65535n
                  ],
                  [sym("ret"), 0n]
                ],
                [
                  sym("while"),
                  [sym(">"), sym("k"), 0n],
                  [
                    sym("if"),
                    [
                      sym("!="),
                      [
                        sym("and"),
                        [
                          sym("vmask"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 0n],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 0n]
                          ]
                        ],
                        [
                          sym("vmask"),
                          [
                            sym("veq"),
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("a"), 16n],
                            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("b"), 16n]
                          ]
                        ]
                      ],
                      65535n
                    ],
                    [sym("ret"), 0n]
                  ],
                  [sym("set!"), sym("a"), [sym("ptr+"), sym("a"), 32n]],
                  [sym("set!"), sym("b"), [sym("ptr+"), sym("b"), 32n]],
                  [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
                ],
                [sym("ret"), 1n]
              ]
            ]
          ],
          [
            sym("let"),
            [
              [sym("a"), sym("ptr"), [sym("i64->ptr"), sym("pa")]],
              [sym("b"), sym("ptr"), [sym("i64->ptr"), sym("pb")]]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 8n],
              [
                sym("ret"),
                [
                  sym("select"),
                  [
                    sym("=="),
                    [
                      sym("or"),
                      [sym("xor"), [sym("load"), sym("i64"), sym("a"), 0n], [sym("load"), sym("i64"), sym("b"), 0n]],
                      [
                        sym("xor"),
                        [sym("load"), sym("i64"), sym("a"), [sym("-"), sym("n"), 8n]],
                        [sym("load"), sym("i64"), sym("b"), [sym("-"), sym("n"), 8n]]
                      ]
                    ],
                    0n
                  ],
                  1n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 4n],
              [
                sym("ret"),
                [
                  sym("select"),
                  [
                    sym("=="),
                    [
                      sym("or"),
                      [
                        sym("xor"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), 0n]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), 0n]]
                      ],
                      [
                        sym("xor"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("a"), [sym("-"), sym("n"), 4n]]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i32"), sym("b"), [sym("-"), sym("n"), 4n]]]
                      ]
                    ],
                    0n
                  ],
                  1n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym(">="), sym("n"), 2n],
              [
                sym("ret"),
                [
                  sym("select"),
                  [
                    sym("=="),
                    [
                      sym("or"),
                      [
                        sym("xor"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), 0n]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), 0n]]
                      ],
                      [
                        sym("xor"),
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("a"), [sym("-"), sym("n"), 2n]]],
                        [sym("zext"), sym("i64"), [sym("load"), sym("i16"), sym("b"), [sym("-"), sym("n"), 2n]]]
                      ]
                    ],
                    0n
                  ],
                  1n,
                  0n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("=="), sym("n"), 1n],
              [
                sym("ret"),
                [
                  sym("select"),
                  [
                    sym("=="),
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("a"), 0n]],
                    [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("b"), 0n]]
                  ],
                  1n,
                  0n
                ]
              ]
            ],
            [sym("ret"), 1n]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ]
  ];
}

/**
 * Part 7b of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
 * `rt_w1x_find_byte_avx`, verbatim in template order.
 */
// local
function xaAirRtW1dSimdPart07b(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1x_find_byte_avx",
      [
        [sym("sp"), sym("ptr")],
        [sym("start"), sym("i64")],
        [sym("slen"), sym("i64")],
        [sym("target"), sym("i64")]
      ],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [
                sym("tv"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vbcast"), [sym("vec"), sym("i8"), 32n], sym("target")]
              ],
              [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("start")]],
              [
                sym("m0"),
                sym("i64"),
                [
                  sym("vmask"),
                  [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n], sym("tv")]
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("m0"), 0n],
              [
                sym("progn"),
                [sym("vzeroupper")],
                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("start"), [sym("ctz"), sym("m0")]], 3n]]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("m1"),
                  sym("i64"),
                  [
                    sym("vmask"),
                    [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 32n], sym("tv")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("m1"), 0n],
                [
                  sym("progn"),
                  [sym("vzeroupper")],
                  [
                    sym("ret"),
                    [
                      sym("fix-word"),
                      [sym("shl"), [sym("+"), [sym("+"), sym("start"), 32n], [sym("ctz"), sym("m1")]], 3n]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("start"), 96n], sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("m2"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n], sym("tv")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m2"), 0n],
                  [
                    sym("progn"),
                    [sym("vzeroupper")],
                    [
                      sym("ret"),
                      [
                        sym("fix-word"),
                        [sym("shl"), [sym("+"), [sym("+"), sym("start"), 64n], [sym("ctz"), sym("m2")]], 3n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]]
              ]
            ],
            [
              sym("let"),
              [
                [
                  sym("k"),
                  sym("i64"),
                  [
                    sym("shr"),
                    [sym("-"), sym("slen"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]],
                    7n
                  ]
                ]
              ],
              [
                sym("while"),
                [sym(">"), sym("k"), 0n],
                [
                  sym("let*"),
                  [
                    [
                      sym("e01"),
                      [sym("vec"), sym("i8"), 32n],
                      [
                        sym("vor"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n], sym("tv")],
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 32n], sym("tv")]
                      ]
                    ],
                    [
                      sym("e23"),
                      [sym("vec"), sym("i8"), 32n],
                      [
                        sym("vor"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 64n], sym("tv")],
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 96n], sym("tv")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), [sym("vmask"), [sym("vor"), sym("e01"), sym("e23")]], 0n],
                    [
                      sym("progn"),
                      [
                        sym("if"),
                        [sym("=="), [sym("vmask"), sym("e01")], 0n],
                        [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]]
                      ],
                      [sym("break")]
                    ]
                  ]
                ],
                [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 128n]],
                [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
              ]
            ],
            [
              sym("let"),
              [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]]],
              [
                sym("while"),
                [sym("<="), [sym("+"), sym("pos"), 32n], sym("slen")],
                [
                  sym("let"),
                  [
                    [
                      sym("m"),
                      sym("i64"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("pos")], sym("tv")]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("m"), 0n],
                    [
                      sym("progn"),
                      [sym("vzeroupper")],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
              ],
              [
                sym("if"),
                [sym("<"), sym("pos"), sym("slen")],
                [
                  sym("let*"),
                  [
                    [sym("last"), sym("i64"), [sym("-"), sym("slen"), 32n]],
                    [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                    [
                      sym("m"),
                      sym("i64"),
                      [
                        sym("and"),
                        [
                          sym("vmask"),
                          [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")], sym("tv")]
                        ],
                        [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
                      ]
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("!="), sym("m"), 0n],
                    [
                      sym("progn"),
                      [sym("vzeroupper")],
                      [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("last"), [sym("ctz"), sym("m")]], 3n]]]
                    ]
                  ]
                ]
              ],
              [sym("vzeroupper")],
              [sym("ret"), [sym("i64->val"), -8n]]
            ]
          ]
        ],
        [sym("portable"), [sym("ret"), [sym("i64->val"), -8n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1x_find_non_ascii_avx",
      [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("pos"), 128n], sym("n")],
            [
              sym("let*"),
              [
                [
                  sym("v01"),
                  [sym("vec"), sym("i8"), 32n],
                  [
                    sym("vor"),
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("pos")],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), [sym("+"), sym("pos"), 32n]]
                  ]
                ],
                [
                  sym("v23"),
                  [sym("vec"), sym("i8"), 32n],
                  [
                    sym("vor"),
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), [sym("+"), sym("pos"), 64n]],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), [sym("+"), sym("pos"), 96n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("vmask"), [sym("vor"), sym("v01"), sym("v23")]], 0n],
                [
                  sym("progn"),
                  [
                    sym("if"),
                    [sym("=="), [sym("vmask"), sym("v01")], 0n],
                    [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
                  ],
                  [sym("break")]
                ]
              ]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 128n]]
          ],
          [
            sym("while"),
            [sym("<="), [sym("+"), sym("pos"), 32n], sym("n")],
            [
              sym("let"),
              [
                [
                  sym("m"),
                  sym("i64"),
                  [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("pos")]]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("m"), 0n],
                [
                  sym("progn"),
                  [sym("vzeroupper")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                ]
              ]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
          ],
          [
            sym("if"),
            [sym("<"), sym("pos"), sym("n")],
            [
              sym("let*"),
              [
                [sym("last"), sym("i64"), [sym("-"), sym("n"), 32n]],
                [
                  sym("m"),
                  sym("i64"),
                  [
                    sym("shr"),
                    [sym("vmask"), [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")]],
                    [sym("-"), sym("pos"), sym("last")]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("m"), 0n],
                [
                  sym("progn"),
                  [sym("vzeroupper")],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                ]
              ]
            ]
          ],
          [sym("vzeroupper")],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ],
        [
          sym("portable"),
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("n")],
            [
              sym("if"),
              [sym("u>="), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]], 128n],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
          ],
          [sym("ret"), [sym("fix-word"), [sym("shl"), sym("n"), 3n]]]
        ]
      ]
    ]
  ];
}

/**
 * Part 8 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
 * `rt_w1x_find_byte_sse`, verbatim in template order.
 */
// local
function xaAirRtW1dSimdPart08(): unknown {
  return [[sym("routine"), "rt_w1x_find_byte_sse", [
    [sym("sp"), sym("ptr")],
    [sym("start"), sym("i64")],
    [sym("slen"), sym("i64")],
    [sym("target"), sym("i64")]
  ], sym("->"), [sym("val")], [sym("attrs"), sym("noguard")], [
    sym("impl"),
    [
      sym("x86-64"),
      [
        sym("let"),
        [[sym("rem"), sym("i64"), [sym("-"), sym("slen"), sym("start")]]],
        [
          sym("if"),
          [sym("<"), sym("rem"), 8n],
          [
            sym("let"),
            [[sym("pos"), sym("i64"), sym("start")]],
            [
              sym("while"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("if"),
                [
                  sym("=="),
                  [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                  sym("target")
                ],
                [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
            ],
            [sym("ret"), [sym("i64->val"), -8n]]
          ]
        ],
        [
          sym("if"),
          [sym("<"), sym("rem"), 16n],
          [
            sym("let*"),
            [
              [sym("ones"), sym("i64"), 72340172838076673n],
              [sym("highs"), sym("i64"), -9187201950435737472n],
              [sym("pat"), sym("i64"), [sym("*"), sym("target"), sym("ones")]],
              [
                sym("x0"),
                sym("i64"),
                [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("start")], sym("pat")]
              ],
              [
                sym("hz0"),
                sym("i64"),
                [
                  sym("and"),
                  [sym("and"), [sym("-"), sym("x0"), sym("ones")], [sym("xor"), sym("x0"), -1n]],
                  sym("highs")
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("hz0"), 0n],
              [
                sym("ret"),
                [
                  sym("fix-word"),
                  [sym("shl"), [sym("+"), sym("start"), [sym("shr"), [sym("ctz"), sym("hz0")], 3n]], 3n]
                ]
              ]
            ],
            [
              sym("let*"),
              [
                [sym("last8"), sym("i64"), [sym("-"), sym("slen"), 8n]],
                [
                  sym("x1"),
                  sym("i64"),
                  [sym("xor"), [sym("load"), sym("i64"), sym("sp"), sym("last8")], sym("pat")]
                ],
                [
                  sym("hz1"),
                  sym("i64"),
                  [
                    sym("and"),
                    [sym("and"), [sym("-"), sym("x1"), sym("ones")], [sym("xor"), sym("x1"), -1n]],
                    sym("highs")
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("hz1"), 0n],
                [
                  sym("ret"),
                  [
                    sym("fix-word"),
                    [sym("shl"), [sym("+"), sym("last8"), [sym("shr"), [sym("ctz"), sym("hz1")], 3n]], 3n]
                  ]
                ]
              ],
              [sym("ret"), [sym("i64->val"), -8n]]
            ]
          ]
        ],
        [
          sym("let*"),
          [
            [
              sym("tv"),
              [sym("vec"), sym("i8"), 16n],
              [sym("vbcast"), [sym("vec"), sym("i8"), 16n], sym("target")]
            ],
            [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("start")]],
            [sym("k"), sym("i64"), [sym("shr"), sym("rem"), 5n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("k"), 0n],
            [
              sym("while"),
              [sym("=="), 0n, 0n],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("or"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n], sym("tv")]
                      ],
                      [
                        sym("shl"),
                        [
                          sym("vmask"),
                          [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 16n], sym("tv")]
                        ],
                        16n
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [
                    sym("ret"),
                    [
                      sym("fix-word"),
                      [
                        sym("shl"),
                        [
                          sym("+"),
                          [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]],
                          [sym("ctz"), sym("m")]
                        ],
                        3n
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]],
              [sym("if"), [sym("=="), sym("k"), 0n], [sym("break")]]
            ]
          ],
          [
            sym("let"),
            [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n], sym("tv")]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let*"),
                [
                  [sym("last"), sym("i64"), [sym("-"), sym("slen"), 16n]],
                  [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("and"),
                      [
                        sym("vmask"),
                        [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")], sym("tv")]
                      ],
                      [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("last"), [sym("ctz"), sym("m")]], 3n]]]
                ]
              ]
            ],
            [sym("ret"), [sym("i64->val"), -8n]]
          ]
        ]
      ]
    ],
    [
      sym("aarch64"),
      [
        sym("if"),
        [sym(">"), [sym("+"), sym("start"), 16n], sym("slen")],
        [
          sym("let"),
          [[sym("pos"), sym("i64"), sym("start")]],
          [
            sym("while"),
            [sym("<"), sym("pos"), sym("slen")],
            [
              sym("if"),
              [
                sym("=="),
                [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("pos")]],
                sym("target")
              ],
              [sym("ret"), [sym("fix-word"), [sym("shl"), sym("pos"), 3n]]]
            ],
            [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 1n]]
          ],
          [sym("ret"), [sym("i64->val"), -8n]]
        ]
      ],
      [
        sym("let*"),
        [
          [
            sym("tv"),
            [sym("vec"), sym("i8"), 16n],
            [sym("vbcast"), [sym("vec"), sym("i8"), 16n], sym("target")]
          ],
          [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("start")]],
          [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("slen"), sym("start")], 5n]]
        ],
        [
          sym("while"),
          [sym(">"), sym("k"), 0n],
          [
            sym("let"),
            [
              [
                sym("e0"),
                [sym("vec"), sym("i8"), 16n],
                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n], sym("tv")]
              ],
              [
                sym("e1"),
                [sym("vec"), sym("i8"), 16n],
                [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 16n], sym("tv")]
              ]
            ],
            [
              sym("if"),
              [sym("!="), [sym("vred"), sym("min"), [sym("vor"), sym("e0"), sym("e1")]], 0n],
              [
                sym("let"),
                [
                  [sym("at"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]],
                  [sym("m0"), sym("i64"), [sym("vmask"), sym("e0")]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m0"), 0n],
                  [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("at"), [sym("ctz"), sym("m0")]], 3n]]]
                ],
                [
                  sym("ret"),
                  [
                    sym("fix-word"),
                    [sym("shl"), [sym("+"), [sym("+"), sym("at"), 16n], [sym("ctz"), [sym("vmask"), sym("e1")]]], 3n]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
          [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
        ],
        [
          sym("let"),
          [[sym("pos"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]]],
          [
            sym("if"),
            [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
            [
              sym("let"),
              [
                [
                  sym("e"),
                  [sym("vec"), sym("i8"), 16n],
                  [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n], sym("tv")]
                ]
              ],
              [
                sym("if"),
                [sym("!="), [sym("vred"), sym("min"), sym("e")], 0n],
                [
                  sym("ret"),
                  [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("vmask"), sym("e")]]], 3n]]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
            ]
          ],
          [
            sym("if"),
            [sym("<"), sym("pos"), sym("slen")],
            [
              sym("let*"),
              [
                [sym("last"), sym("i64"), [sym("-"), sym("slen"), 16n]],
                [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                [
                  sym("m"),
                  sym("i64"),
                  [
                    sym("and"),
                    [
                      sym("vmask"),
                      [sym("veq"), [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")], sym("tv")]
                    ],
                    [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
                  ]
                ]
              ],
              [
                sym("if"),
                [sym("!="), sym("m"), 0n],
                [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("last"), [sym("ctz"), sym("m")]], 3n]]]
              ]
            ]
          ],
          [sym("ret"), [sym("i64->val"), -8n]]
        ]
      ]
    ],
    [sym("portable"), [sym("ret"), [sym("i64->val"), -8n]]]
  ]]];
}

/** Builds the 4-splat whitespace classifier expression `(vor (vor (veq v k0) (veq v k1)) (vor (veq v k2) (veq v k3)))`. */
// local
function xaAirRtW1dWsPred(v: unknown): unknown {
  return xaAirRtTmplS1([
    sym("vor"),
    [sym("vor"), [sym("veq"), sym("$x0"), sym("k0")], [sym("veq"), sym("$x0"), sym("k1")]],
    [sym("vor"), [sym("veq"), sym("$x0"), sym("k2")], [sym("veq"), sym("$x0"), sym("k3")]]
  ], sym("$x0"), v);
}

/** Builds the shared 16-byte loop + masked overlapping tail arm of `rt_w1x_skip_ws_avx` for Windows SSE2 and AArch64 NEON. */
// local
function xaAirRtW1dSkipWs16bArm(loopCheck: unknown): unknown {
  const wp = xaAirRtW1dWsPred(sym("v"));
  return xaAirRtTmplS2([
    sym("let*"),
    [
      [sym("tb"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]]],
      [
        sym("k0"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 0n]
      ],
      [
        sym("k1"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 32n]
      ],
      [
        sym("k2"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 64n]
      ],
      [
        sym("k3"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("tb"), 96n]
      ],
      [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("pos")]]
    ],
    [
      sym("while"),
      [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
      sym("$x0"),
      [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 16n]],
      [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
    ],
    [
      sym("if"),
      [sym("<"), sym("pos"), sym("slen")],
      [
        sym("let*"),
        [
          [sym("last"), sym("i64"), [sym("-"), sym("slen"), 16n]],
          [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
          [
            sym("v"),
            [sym("vec"), sym("i8"), 16n],
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")]
          ],
          [
            sym("m"),
            sym("i64"),
            [
              sym("and"),
              [sym("xor"), [sym("vmask"), sym("$x1")], 65535n],
              [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
            ]
          ]
        ],
        [
          sym("if"),
          [sym("!="), sym("m"), 0n],
          [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("last"), [sym("ctz"), sym("m")]], 3n]]]
        ]
      ]
    ],
    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
  ], [sym("$x0"), sym("$x1")], loopCheck, wp);
}

/** Part 8b of the register-resident SIMD kernel bundle: `rt_w1x_skip_ws_avx`. */
// local
function xaAirRtW1dSimdPart08b(): unknown {
  const wp = xaAirRtW1dWsPred(sym("v"));
  return xaAirRtTmplSubst([
    [
      sym("routine"),
      "rt_w1x_skip_ws_avx",
      [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("tb"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_ws"]]]],
              [
                sym("k0"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 0n]
              ],
              [
                sym("k1"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 32n]
              ],
              [
                sym("k2"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 64n]
              ],
              [
                sym("k3"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("tb"), 96n]
              ],
              [sym("all"), sym("i64"), 4294967295n],
              [sym("cur"), sym("ptr"), [sym("ptr+"), sym("sp"), sym("pos")]],
              [sym("k"), sym("i64"), [sym("shr"), [sym("-"), sym("slen"), sym("pos")], 6n]]
            ],
            [
              sym("while"),
              [sym(">"), sym("k"), 0n],
              [
                sym("let*"),
                [
                  [
                    sym("v0"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n]
                  ],
                  [
                    sym("v1"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 32n]
                  ],
                  [sym("m0"), sym("i64"), [sym("vmask"), sym("$x0")]],
                  [sym("m1"), sym("i64"), [sym("vmask"), sym("$x1")]]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("and"), sym("m0"), sym("m1")], sym("all")],
                  [
                    sym("let"),
                    [[sym("at"), sym("i64"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]]],
                    [sym("vzeroupper")],
                    [
                      sym("if"),
                      [sym("!="), sym("m0"), sym("all")],
                      [
                        sym("ret"),
                        [
                          sym("fix-word"),
                          [sym("shl"), [sym("+"), sym("at"), [sym("ctz"), [sym("xor"), sym("m0"), sym("all")]]], 3n]
                        ]
                      ]
                    ],
                    [
                      sym("ret"),
                      [
                        sym("fix-word"),
                        [
                          sym("shl"),
                          [sym("+"), [sym("+"), sym("at"), 32n], [sym("ctz"), [sym("xor"), sym("m1"), sym("all")]]],
                          3n
                        ]
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ],
            [sym("set!"), sym("pos"), [sym("-"), [sym("ptr->i64"), sym("cur")], [sym("ptr->i64"), sym("sp")]]],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 32n], sym("slen")],
              [
                sym("let*"),
                [
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("cur"), 0n]
                  ],
                  [sym("m"), sym("i64"), [sym("vmask"), sym("$x2")]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), sym("all")],
                  [
                    sym("progn"),
                    [sym("vzeroupper")],
                    [
                      sym("ret"),
                      [
                        sym("fix-word"),
                        [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), [sym("xor"), sym("m"), sym("all")]]], 3n]
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let*"),
                [
                  [sym("last"), sym("i64"), [sym("-"), sym("slen"), 32n]],
                  [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")]
                  ],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("and"),
                      [sym("xor"), [sym("vmask"), sym("$x2")], sym("all")],
                      [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 0n],
                  [
                    sym("progn"),
                    [sym("vzeroupper")],
                    [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("last"), [sym("ctz"), sym("m")]], 3n]]]
                  ]
                ]
              ]
            ],
            [sym("vzeroupper")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ]
        ],
        [sym("windows"), sym("$x3")],
        [sym("aarch64"), sym("$x4")],
        [sym("portable"), [sym("ret"), [null]]]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4")], [
    xaAirRtW1dWsPred(sym("v0")),
    xaAirRtW1dWsPred(sym("v1")),
    wp,
    xaAirRtW1dSkipWs16bArm(xaAirRtTmplS1([
      sym("let*"),
      [
        [
          sym("v"),
          [sym("vec"), sym("i8"), 16n],
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n]
        ],
        [sym("m"), sym("i64"), [sym("xor"), [sym("vmask"), sym("$x0")], 65535n]]
      ],
      [
        sym("if"),
        [sym("!="), sym("m"), 0n],
        [sym("ret"), [sym("fix-word"), [sym("shl"), [sym("+"), sym("pos"), [sym("ctz"), sym("m")]], 3n]]]
      ]
    ], sym("$x0"), wp)),
    xaAirRtW1dSkipWs16bArm(xaAirRtTmplS1([
      sym("let*"),
      [
        [
          sym("v"),
          [sym("vec"), sym("i8"), 16n],
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("cur"), 0n]
        ],
        [sym("w"), [sym("vec"), sym("i8"), 16n], sym("$x0")]
      ],
      [
        sym("if"),
        [sym("=="), [sym("vred"), sym("max"), sym("w")], 0n],
        [
          sym("ret"),
          [
            sym("fix-word"),
            [
              sym("shl"),
              [sym("+"), sym("pos"), [sym("ctz"), [sym("xor"), [sym("vmask"), sym("w")], 65535n]]],
              3n
            ]
          ]
        ]
      ]
    ], sym("$x0"), wp))
  ]);
}

/** Builds the candidate bitmask LUT confirmation loop for `rt_w1x_scan_atom_avx`. */
// local
function xaAirRtW1dAtomConfirm(mvar: unknown, baseExpr: unknown, vzP: unknown): unknown {
  return xaAirRtTmplS3([
    sym("while"),
    [sym("!="), sym("$x0"), 0n],
    [
      sym("let"),
      [[sym("idx"), sym("i64"), [sym("+"), sym("$x1"), [sym("ctz"), sym("$x0")]]]],
      [
        sym("if"),
        [
          sym("!="),
          [
            sym("zext"),
            sym("i64"),
            [
              sym("load"),
              sym("i8"),
              sym("lut"),
              [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("sp"), sym("idx")]]
            ]
          ],
          0n
        ],
        sym("$x2")
      ],
      [sym("set!"), sym("$x0"), [sym("and"), sym("$x0"), [sym("-"), sym("$x0"), 1n]]]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], mvar, baseExpr, (
    al_truthy(vzP)
      ? [sym("progn"), [sym("vzeroupper")], [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]]
      : [sym("ret"), [sym("fix-word"), [sym("shl"), sym("idx"), 3n]]]
  ));
}

/** Builds the shared 16-byte Windows SSE2 / AArch64 NEON arm of `rt_w1x_scan_atom_avx`. */
// local
function xaAirRtW1dScanAtom16bArm(loopBody: unknown): unknown {
  const cls = [
    sym("vor"),
    [sym("vor"), [sym("vadd"), sym("v"), sym("k211")], sym("v")],
    [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
  ];
  return xaAirRtTmplS3([
    sym("let*"),
    [
      [sym("ak"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_atom_k"]]]],
      [
        sym("k211"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("ak"), 0n]
      ],
      [
        sym("k59"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("ak"), 32n]
      ],
      [
        sym("k96"),
        [sym("vec"), sym("i8"), 16n],
        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("ak"), 64n]
      ],
      [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
    ],
    [
      sym("while"),
      [sym("<="), [sym("+"), sym("pos"), 16n], sym("slen")],
      sym("$x0"),
      [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 16n]]
    ],
    [
      sym("if"),
      [sym("<"), sym("pos"), sym("slen")],
      [
        sym("let*"),
        [
          [sym("last"), sym("i64"), [sym("-"), sym("slen"), 16n]],
          [
            sym("v"),
            [sym("vec"), sym("i8"), 16n],
            [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("last")]
          ],
          [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
          [
            sym("m"),
            sym("i64"),
            [
              sym("and"),
              [sym("vmask"), sym("$x1")],
              [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
            ]
          ]
        ],
        sym("$x2")
      ]
    ],
    [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], loopBody, cls, xaAirRtW1dAtomConfirm(sym("m"), sym("last"), null));
}

/** Part 9 of the register-resident SIMD kernel bundle: `rt_w1x_scan_atom_avx`. */
// local
function xaAirRtW1dSimdPart09(): unknown {
  const cls16 = [
    sym("vor"),
    [sym("vor"), [sym("vadd"), sym("v"), sym("k211")], sym("v")],
    [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
  ];
  return xaAirRtTmplSubst([
    [
      sym("routine"),
      "rt_w1x_scan_atom_avx",
      [[sym("sp"), sym("ptr")], [sym("pos"), sym("i64")], [sym("slen"), sym("i64")]],
      sym("->"),
      [sym("val")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let*"),
            [
              [sym("ak"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_atom_k"]]]],
              [sym("c45"), sym("i64"), [sym("or"), 45n, [sym("and"), sym("pos"), 0n]]],
              [
                sym("k45"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vbcast"), [sym("vec"), sym("i8"), 32n], sym("c45")]
              ],
              [
                sym("k59"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("ak"), 32n]
              ],
              [
                sym("k96"),
                [sym("vec"), sym("i8"), 32n],
                [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("ak"), 64n]
              ],
              [sym("lut"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_lut_delim"]]]]
            ],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("pos"), 64n], sym("slen")],
              [
                sym("let*"),
                [
                  [
                    sym("v0"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("pos")]
                  ],
                  [
                    sym("v1"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), [sym("+"), sym("pos"), 32n]]
                  ],
                  [
                    sym("a0"),
                    [sym("vec"), sym("i8"), 32n],
                    [
                      sym("vor"),
                      [sym("vgt"), sym("k45"), sym("v0")],
                      [sym("vor"), [sym("veq"), sym("v0"), sym("k59")], [sym("veq"), sym("v0"), sym("k96")]]
                    ]
                  ],
                  [
                    sym("a1"),
                    [sym("vec"), sym("i8"), 32n],
                    [
                      sym("vor"),
                      [sym("vgt"), sym("k45"), sym("v1")],
                      [sym("vor"), [sym("veq"), sym("v1"), sym("k59")], [sym("veq"), sym("v1"), sym("k96")]]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), [sym("vmask"), [sym("vor"), sym("a0"), sym("a1")]], 0n],
                  [
                    sym("let"),
                    [[sym("m0"), sym("i64"), [sym("vmask"), sym("a0")]]],
                    sym("$x0"),
                    [sym("let"), [[sym("m1"), sym("i64"), [sym("vmask"), sym("a1")]]], sym("$x1")]
                  ]
                ]
              ],
              [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 64n]]
            ],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("pos"), 32n], sym("slen")],
              [
                sym("let*"),
                [
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("pos")]
                  ],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("vor"),
                        [sym("vgt"), sym("k45"), sym("v")],
                        [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
                      ]
                    ]
                  ]
                ],
                sym("$x2"),
                [sym("set!"), sym("pos"), [sym("+"), sym("pos"), 32n]]
              ]
            ],
            [
              sym("if"),
              [sym("<"), sym("pos"), sym("slen")],
              [
                sym("let*"),
                [
                  [sym("last"), sym("i64"), [sym("-"), sym("slen"), 32n]],
                  [
                    sym("v"),
                    [sym("vec"), sym("i8"), 32n],
                    [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("sp"), sym("last")]
                  ],
                  [sym("hm"), sym("ptr"), [sym("i64->ptr"), [sym("val->i64"), [sym("data"), "rt_d_simd_hmask"]]]],
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("and"),
                      [
                        sym("vmask"),
                        [
                          sym("vor"),
                          [sym("vgt"), sym("k45"), sym("v")],
                          [sym("vor"), [sym("veq"), sym("v"), sym("k59")], [sym("veq"), sym("v"), sym("k96")]]
                        ]
                      ],
                      [sym("load"), sym("i64"), sym("hm"), [sym("shl"), [sym("-"), sym("pos"), sym("last")], 3n]]
                    ]
                  ]
                ],
                sym("$x3")
              ]
            ],
            [sym("vzeroupper")],
            [sym("ret"), [sym("fix-word"), [sym("shl"), sym("slen"), 3n]]]
          ]
        ],
        [sym("windows"), sym("$x4")],
        [sym("aarch64"), sym("$x5")],
        [sym("portable"), [sym("ret"), [null]]]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3"), sym("$x4"), sym("$x5")], [
    xaAirRtW1dAtomConfirm(sym("m0"), sym("pos"), true),
    xaAirRtW1dAtomConfirm(sym("m1"), [sym("+"), sym("pos"), 32n], true),
    xaAirRtW1dAtomConfirm(sym("m"), sym("pos"), true),
    xaAirRtW1dAtomConfirm(sym("m"), sym("last"), true),
    xaAirRtW1dScanAtom16bArm(xaAirRtTmplS2([
      sym("let*"),
      [
        [
          sym("v"),
          [sym("vec"), sym("i8"), 16n],
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
        ],
        [sym("m"), sym("i64"), [sym("vmask"), sym("$x0")]]
      ],
      sym("$x1")
    ], [sym("$x0"), sym("$x1")], cls16, xaAirRtW1dAtomConfirm(sym("m"), sym("pos"), null))),
    xaAirRtW1dScanAtom16bArm(xaAirRtTmplS2([
      sym("let*"),
      [
        [
          sym("v"),
          [sym("vec"), sym("i8"), 16n],
          [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("sp"), sym("pos")]
        ],
        [sym("acc"), [sym("vec"), sym("i8"), 16n], sym("$x0")]
      ],
      [
        sym("if"),
        [sym("<"), [sym("vred"), sym("min"), sym("acc")], 0n],
        [sym("let"), [[sym("m"), sym("i64"), [sym("vmask"), sym("acc")]]], sym("$x1")]
      ]
    ], [sym("$x0"), sym("$x1")], cls16, xaAirRtW1dAtomConfirm(sym("m"), sym("pos"), null)))
  ]);
}

/**
 * Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
 * exact lane grouping and reduction order of its portable caller, so results are
 * bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
 * (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
 * double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
 * them, so their portable arms are unreachable stubs.
 * AVX2 range-filter count & write kernels for i32-vec (8/16 lanes per iter via vpcmpgtd + vmovmskps).
 */
// local
function xaAirRtW1dSimdFilterI32(): unknown {
  return [[
    sym("routine"),
    "rt_w1x_i32_filter_count_avx",
    [
      [sym("vp"), sym("ptr")],
      [sym("lo"), sym("i64")],
      [sym("hi"), sym("i64")],
      [sym("mn"), sym("i64")],
      [sym("mx"), sym("i64")]
    ],
    sym("->"),
    [sym("i64")],
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [sym("vmn"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mn")]],
            [sym("vmx"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mx")]],
            [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
            [sym("i"), sym("i64"), sym("lo")],
            [sym("lim16"), sym("i64"), [sym("-"), sym("hi"), 15n]],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("lim16")],
            [
              sym("let*"),
              [
                [
                  sym("x0"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("cur"), 0n]
                ],
                [
                  sym("x1"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("cur"), 32n]
                ],
                [
                  sym("m0"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                    ],
                    255n
                  ]
                ],
                [
                  sym("m1"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x1")], [sym("vgt"), sym("x1"), sym("vmx")]]
                    ],
                    255n
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("k"),
                [sym("+"), sym("k"), [sym("popcnt"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 8n]]]]
              ],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 16n]]
            ]
          ],
          [sym("vzeroupper")],
          [
            sym("let"),
            [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("hi")],
              [
                sym("set!"),
                sym("k"),
                [
                  sym("+"),
                  sym("k"),
                  [
                    sym("select"),
                    [
                      sym("u<="),
                      [
                        sym("-"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4n, 0n]],
                        sym("mn")
                      ],
                      sym("span")
                    ],
                    1n,
                    0n
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret"), sym("k")]
        ]
      ],
      [
        sym("aarch64"),
        [
          sym("let"),
          [
            [sym("vmn"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mn")]],
            [sym("vmx"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mx")]],
            [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
            [sym("i"), sym("i64"), sym("lo")],
            [sym("lim8"), sym("i64"), [sym("-"), sym("hi"), 7n]],
            [sym("k"), sym("i64"), 0n]
          ],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("lim8")],
            [
              sym("let*"),
              [
                [
                  sym("x0"),
                  [sym("vec"), sym("i32"), 4n],
                  [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 0n]
                ],
                [
                  sym("x1"),
                  [sym("vec"), sym("i32"), 4n],
                  [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 16n]
                ],
                [
                  sym("m0"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                    ],
                    15n
                  ]
                ],
                [
                  sym("m1"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x1")], [sym("vgt"), sym("x1"), sym("vmx")]]
                    ],
                    15n
                  ]
                ]
              ],
              [
                sym("set!"),
                sym("k"),
                [sym("+"), sym("k"), [sym("popcnt"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 4n]]]]
              ],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ]
          ],
          [
            sym("let"),
            [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("hi")],
              [
                sym("set!"),
                sym("k"),
                [
                  sym("+"),
                  sym("k"),
                  [
                    sym("select"),
                    [
                      sym("u<="),
                      [
                        sym("-"),
                        [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4n, 0n]],
                        sym("mn")
                      ],
                      sym("span")
                    ],
                    1n,
                    0n
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [sym("ret"), sym("k")]
        ]
      ],
      [sym("portable"), [sym("ret"), 0n]]
    ]
  ], [sym("routine"), "rt_w1x_i32_filter_write_avx", [
    [sym("vp"), sym("ptr")],
    [sym("dst"), sym("ptr")],
    [sym("lo"), sym("i64")],
    [sym("hi"), sym("i64")],
    [sym("mn"), sym("i64")],
    [sym("mx"), sym("i64")],
    [sym("k_lim"), sym("i64")]
  ], sym("->"), [sym("i64")], [sym("attrs"), sym("noguard")], [
    sym("impl"),
    [
      sym("x86-64"),
      [
        sym("let"),
        [
          [sym("vmn"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mn")]],
          [sym("vmx"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mx")]],
          [sym("lut"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_mask8_idx"]]],
          [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
          [sym("i"), sym("i64"), sym("lo")],
          [sym("lim8"), sym("i64"), [sym("-"), sym("hi"), 7n]],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("lim8")],
          [
            sym("let*"),
            [
              [
                sym("x0"),
                [sym("vec"), sym("i32"), 8n],
                [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("cur"), 0n]
              ],
              [
                sym("m"),
                sym("i64"),
                [
                  sym("xor"),
                  [
                    sym("vmask"),
                    [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                  ],
                  255n
                ]
              ]
            ],
            [
              sym("if"),
              [sym("!="), sym("m"), 0n],
              [
                sym("let"),
                [
                  [sym("cnt"), sym("i64"), [sym("popcnt"), sym("m")]],
                  [
                    sym("w"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("lut"), [sym("shl"), sym("m"), 3n]]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("+"), sym("k"), 8n], sym("k_lim")],
                  [
                    sym("progn"),
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      0n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), sym("w"), 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      4n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 8n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      8n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 16n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      12n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 24n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      16n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 32n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      20n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 40n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      24n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 48n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      28n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 56n], 7n]]]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), sym("cnt")]]
                  ],
                  [
                    sym("let"),
                    [[sym("rem"), sym("i64"), sym("cnt")]],
                    [
                      sym("while"),
                      [sym(">"), sym("rem"), 0n],
                      [
                        sym("storex"),
                        sym("i32"),
                        sym("dst"),
                        sym("k"),
                        4n,
                        0n,
                        [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), sym("w"), 7n]]]
                      ],
                      [sym("set!"), sym("w"), [sym("shr"), sym("w"), 8n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]],
                      [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ]
        ],
        [sym("vzeroupper")],
        [
          sym("let"),
          [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("hi")],
            [
              sym("if"),
              [
                sym("u<="),
                [
                  sym("-"),
                  [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4n, 0n]],
                  sym("mn")
                ],
                sym("span")
              ],
              [
                sym("progn"),
                [sym("storex"), sym("i32"), sym("dst"), sym("k"), 4n, 0n, [sym("trunc"), sym("i32"), sym("i")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("k")]
      ]
    ],
    [
      sym("aarch64"),
      [
        sym("let"),
        [
          [sym("vmn"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mn")]],
          [sym("vmx"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mx")]],
          [sym("lut"), sym("i64"), [sym("val->i64"), [sym("data"), "rt_d_mask8_idx"]]],
          [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
          [sym("i"), sym("i64"), sym("lo")],
          [sym("lim8"), sym("i64"), [sym("-"), sym("hi"), 7n]],
          [sym("k"), sym("i64"), 0n]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("lim8")],
          [
            sym("let*"),
            [
              [
                sym("x0"),
                [sym("vec"), sym("i32"), 4n],
                [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 0n]
              ],
              [
                sym("x1"),
                [sym("vec"), sym("i32"), 4n],
                [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 16n]
              ],
              [
                sym("m0"),
                sym("i64"),
                [
                  sym("xor"),
                  [
                    sym("vmask"),
                    [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                  ],
                  15n
                ]
              ],
              [
                sym("m1"),
                sym("i64"),
                [
                  sym("xor"),
                  [
                    sym("vmask"),
                    [sym("vor"), [sym("vgt"), sym("vmn"), sym("x1")], [sym("vgt"), sym("x1"), sym("vmx")]]
                  ],
                  15n
                ]
              ],
              [sym("m"), sym("i64"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 4n]]]
            ],
            [
              sym("if"),
              [sym("!="), sym("m"), 0n],
              [
                sym("let"),
                [
                  [sym("cnt"), sym("i64"), [sym("popcnt"), sym("m")]],
                  [
                    sym("w"),
                    sym("i64"),
                    [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("+"), sym("lut"), [sym("shl"), sym("m"), 3n]]], 0n]
                  ]
                ],
                [
                  sym("if"),
                  [sym("u<="), [sym("+"), sym("k"), 8n], sym("k_lim")],
                  [
                    sym("progn"),
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      0n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), sym("w"), 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      4n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 8n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      8n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 16n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      12n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 24n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      16n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 32n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      20n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 40n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      24n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 48n], 7n]]]
                    ],
                    [
                      sym("storex"),
                      sym("i32"),
                      sym("dst"),
                      sym("k"),
                      4n,
                      28n,
                      [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), [sym("shr"), sym("w"), 56n], 7n]]]
                    ],
                    [sym("set!"), sym("k"), [sym("+"), sym("k"), sym("cnt")]]
                  ],
                  [
                    sym("let"),
                    [[sym("rem"), sym("i64"), sym("cnt")]],
                    [
                      sym("while"),
                      [sym(">"), sym("rem"), 0n],
                      [
                        sym("storex"),
                        sym("i32"),
                        sym("dst"),
                        sym("k"),
                        4n,
                        0n,
                        [sym("trunc"), sym("i32"), [sym("+"), sym("i"), [sym("and"), sym("w"), 7n]]]
                      ],
                      [sym("set!"), sym("w"), [sym("shr"), sym("w"), 8n]],
                      [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]],
                      [sym("set!"), sym("rem"), [sym("-"), sym("rem"), 1n]]
                    ]
                  ]
                ]
              ]
            ],
            [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
          ]
        ],
        [
          sym("let"),
          [[sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]],
          [
            sym("while"),
            [sym("<"), sym("i"), sym("hi")],
            [
              sym("if"),
              [
                sym("u<="),
                [
                  sym("-"),
                  [sym("sext"), sym("i64"), [sym("loadx"), sym("i32"), sym("vp"), sym("i"), 4n, 0n]],
                  sym("mn")
                ],
                sym("span")
              ],
              [
                sym("progn"),
                [sym("storex"), sym("i32"), sym("dst"), sym("k"), 4n, 0n, [sym("trunc"), sym("i32"), sym("i")]],
                [sym("set!"), sym("k"), [sym("+"), sym("k"), 1n]]
              ]
            ],
            [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
          ]
        ],
        [sym("ret"), sym("k")]
      ]
    ],
    [sym("portable"), [sym("ret"), 0n]]
  ]]];
}

/** AVX2 32B/iter unsigned lexicographic byte comparator kernel for rt_w1d_cmp_bytes (returns -1/0/1). */
// local
function xaAirRtW1dSimdCmpBytes(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1x_cmp_bytes_avx",
      [
        [sym("pa"), sym("ptr")],
        [sym("pb"), sym("ptr")],
        [sym("lim"), sym("i64")],
        [sym("tie"), sym("i64")]
      ],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("impl"),
        [
          sym("x86-64"),
          [
            sym("let"),
            [[sym("i"), sym("i64"), 0n]],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("i"), 32n], sym("lim")],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("veq"),
                        [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("pa"), sym("i")],
                        [sym("vload"), [sym("vec"), sym("i8"), 32n], sym("pb"), sym("i")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 4294967295n],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), [sym("+"), sym("i"), [sym("ctz"), [sym("xor"), sym("m"), 4294967295n]]]]],
                    [sym("vzeroupper")],
                    [
                      sym("ret"),
                      [
                        sym("select"),
                        [
                          sym("<"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("k")]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("k")]]
                        ],
                        -1n,
                        1n
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 32n]]
            ],
            [sym("vzeroupper")],
            [
              sym("if"),
              [sym("<="), [sym("+"), sym("i"), 16n], sym("lim")],
              [
                sym("let"),
                [
                  [
                    sym("m"),
                    sym("i64"),
                    [
                      sym("vmask"),
                      [
                        sym("veq"),
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("pa"), sym("i")],
                        [sym("vload"), [sym("vec"), sym("i8"), 16n], sym("pb"), sym("i")]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("m"), 65535n],
                  [
                    sym("let"),
                    [[sym("k"), sym("i64"), [sym("+"), sym("i"), [sym("ctz"), [sym("xor"), sym("m"), 65535n]]]]],
                    [
                      sym("ret"),
                      [
                        sym("select"),
                        [
                          sym("<"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("k")]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("k")]]
                        ],
                        -1n,
                        1n
                      ]
                    ]
                  ]
                ],
                [sym("set!"), sym("i"), [sym("+"), sym("i"), 16n]]
              ]
            ],
            [
              sym("while"),
              [sym("<="), [sym("+"), sym("i"), 8n], sym("lim")],
              [
                sym("let"),
                [
                  [sym("wa"), sym("i64"), [sym("load"), sym("i64"), sym("pa"), sym("i")]],
                  [sym("wb"), sym("i64"), [sym("load"), sym("i64"), sym("pb"), sym("i")]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("wa"), sym("wb")],
                  [
                    sym("let"),
                    [
                      [
                        sym("k"),
                        sym("i64"),
                        [sym("+"), sym("i"), [sym("shr"), [sym("ctz"), [sym("xor"), sym("wa"), sym("wb")]], 3n]]
                      ]
                    ],
                    [
                      sym("ret"),
                      [
                        sym("select"),
                        [
                          sym("<"),
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("k")]],
                          [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("k")]]
                        ],
                        -1n,
                        1n
                      ]
                    ]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 8n]]
            ],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("lim")],
              [
                sym("let"),
                [
                  [sym("ca"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pa"), sym("i")]]],
                  [sym("cb"), sym("i64"), [sym("zext"), sym("i64"), [sym("load"), sym("i8"), sym("pb"), sym("i")]]]
                ],
                [
                  sym("if"),
                  [sym("!="), sym("ca"), sym("cb")],
                  [sym("ret"), [sym("select"), [sym("<"), sym("ca"), sym("cb")], -1n, 1n]]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ],
            [sym("ret"), sym("tie")]
          ]
        ],
        [sym("portable"), [sym("ret"), 0n]]
      ]
    ]
  ];
}

/** Packed i32 range bitmask & f64 mul-add1 SIMD kernels (AVX2 + AArch64 NEON + x86-64 SSE2). */
// local
function xaAirRtW1dSimdFilterI32b(): unknown {
  return [[
    sym("routine"),
    "rt_w1x_i32_mask_range_avx",
    [
      [sym("vp"), sym("ptr")],
      [sym("dst"), sym("ptr")],
      [sym("lo"), sym("i64")],
      [sym("hi"), sym("i64")],
      [sym("mn"), sym("i64")],
      [sym("mx"), sym("i64")]
    ],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let*"),
          [
            [sym("vmn"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mn")]],
            [sym("vmx"), [sym("vec"), sym("i32"), 8n], [sym("vbcast"), [sym("vec"), sym("i32"), 8n], sym("mx")]],
            [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
            [sym("dp"), sym("ptr"), sym("dst")],
            [sym("n"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
            [sym("k"), sym("i64"), [sym("shr"), sym("n"), 4n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("x0"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("cur"), 0n]
                ],
                [
                  sym("x1"),
                  [sym("vec"), sym("i32"), 8n],
                  [sym("vload"), [sym("vec"), sym("i32"), 8n], sym("cur"), 32n]
                ],
                [
                  sym("m0"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                    ],
                    255n
                  ]
                ],
                [
                  sym("m1"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x1")], [sym("vgt"), sym("x1"), sym("vmx")]]
                    ],
                    255n
                  ]
                ]
              ],
              [sym("store"), sym("i8"), sym("dp"), 0n, [sym("trunc"), sym("i8"), sym("m0")]],
              [sym("store"), sym("i8"), sym("dp"), 1n, [sym("trunc"), sym("i8"), sym("m1")]],
              [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 2n]],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 64n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ]
          ],
          [sym("vzeroupper")],
          [
            sym("let"),
            [
              [sym("rem_b"), sym("i64"), [sym("and"), sym("n"), -16n]],
              [sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]
            ],
            [
              sym("while"),
              [sym("<"), sym("rem_b"), sym("n")],
              [
                sym("let"),
                [
                  [sym("b"), sym("i64"), 0n],
                  [sym("bit"), sym("i64"), 0n],
                  [
                    sym("lim"),
                    sym("i64"),
                    [
                      sym("select"),
                      [sym("<"), [sym("+"), sym("rem_b"), 8n], sym("n")],
                      [sym("+"), sym("rem_b"), 8n],
                      sym("n")
                    ]
                  ]
                ],
                [
                  sym("while"),
                  [sym("<"), [sym("+"), sym("rem_b"), sym("bit")], sym("lim")],
                  [
                    sym("if"),
                    [
                      sym("u<="),
                      [
                        sym("-"),
                        [
                          sym("sext"),
                          sym("i64"),
                          [
                            sym("loadx"),
                            sym("i32"),
                            sym("vp"),
                            [sym("+"), sym("lo"), [sym("+"), sym("rem_b"), sym("bit")]],
                            4n,
                            0n
                          ]
                        ],
                        sym("mn")
                      ],
                      sym("span")
                    ],
                    [sym("set!"), sym("b"), [sym("or"), sym("b"), [sym("shl"), 1n, sym("bit")]]]
                  ],
                  [sym("set!"), sym("bit"), [sym("+"), sym("bit"), 1n]]
                ],
                [sym("store"), sym("i8"), sym("dp"), 0n, [sym("trunc"), sym("i8"), sym("b")]],
                [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 1n]],
                [sym("set!"), sym("rem_b"), [sym("+"), sym("rem_b"), 8n]]
              ]
            ]
          ]
        ]
      ],
      [
        sym("aarch64"),
        [
          sym("let*"),
          [
            [sym("vmn"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mn")]],
            [sym("vmx"), [sym("vec"), sym("i32"), 4n], [sym("vbcast"), [sym("vec"), sym("i32"), 4n], sym("mx")]],
            [sym("cur"), sym("ptr"), [sym("ptr+"), sym("vp"), [sym("shl"), sym("lo"), 2n]]],
            [sym("dp"), sym("ptr"), sym("dst")],
            [sym("n"), sym("i64"), [sym("-"), sym("hi"), sym("lo")]],
            [sym("k"), sym("i64"), [sym("shr"), sym("n"), 3n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let*"),
              [
                [
                  sym("x0"),
                  [sym("vec"), sym("i32"), 4n],
                  [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 0n]
                ],
                [
                  sym("x1"),
                  [sym("vec"), sym("i32"), 4n],
                  [sym("vload"), [sym("vec"), sym("i32"), 4n], sym("cur"), 16n]
                ],
                [
                  sym("m0"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x0")], [sym("vgt"), sym("x0"), sym("vmx")]]
                    ],
                    15n
                  ]
                ],
                [
                  sym("m1"),
                  sym("i64"),
                  [
                    sym("xor"),
                    [
                      sym("vmask"),
                      [sym("vor"), [sym("vgt"), sym("vmn"), sym("x1")], [sym("vgt"), sym("x1"), sym("vmx")]]
                    ],
                    15n
                  ]
                ]
              ],
              [
                sym("store"),
                sym("i8"),
                sym("dp"),
                0n,
                [sym("trunc"), sym("i8"), [sym("or"), sym("m0"), [sym("shl"), sym("m1"), 4n]]]
              ],
              [sym("set!"), sym("dp"), [sym("ptr+"), sym("dp"), 1n]],
              [sym("set!"), sym("cur"), [sym("ptr+"), sym("cur"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ]
          ],
          [
            sym("let"),
            [
              [sym("rem"), sym("i64"), [sym("and"), sym("n"), -8n]],
              [sym("span"), sym("i64"), [sym("-"), sym("mx"), sym("mn")]]
            ],
            [
              sym("if"),
              [sym("<"), sym("rem"), sym("n")],
              [
                sym("let"),
                [[sym("b"), sym("i64"), 0n], [sym("bit"), sym("i64"), 0n]],
                [
                  sym("while"),
                  [sym("<"), [sym("+"), sym("rem"), sym("bit")], sym("n")],
                  [
                    sym("if"),
                    [
                      sym("u<="),
                      [
                        sym("-"),
                        [
                          sym("sext"),
                          sym("i64"),
                          [
                            sym("loadx"),
                            sym("i32"),
                            sym("vp"),
                            [sym("+"), sym("lo"), [sym("+"), sym("rem"), sym("bit")]],
                            4n,
                            0n
                          ]
                        ],
                        sym("mn")
                      ],
                      sym("span")
                    ],
                    [sym("set!"), sym("b"), [sym("or"), sym("b"), [sym("shl"), 1n, sym("bit")]]]
                  ],
                  [sym("set!"), sym("bit"), [sym("+"), sym("bit"), 1n]]
                ],
                [sym("store"), sym("i8"), sym("dp"), 0n, [sym("trunc"), sym("i8"), sym("b")]]
              ]
            ]
          ]
        ]
      ],
      [sym("portable"), [sym("ret")]]
    ]
  ], [
    sym("routine"),
    "rt_w1x_f64_mul_add1_avx",
    [
      [sym("pa"), sym("ptr")],
      [sym("pb"), sym("ptr")],
      [sym("pd"), sym("ptr")],
      [sym("n"), sym("i64")],
      [sym("alpha"), sym("f64")],
      [sym("one"), sym("f64")]
    ],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [
              sym("va"),
              [sym("vec"), sym("f64"), 4n],
              [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("alpha")]
            ],
            [sym("v1"), [sym("vec"), sym("f64"), 4n], [sym("vbcast"), [sym("vec"), sym("f64"), 4n], sym("one")]],
            [sym("ca"), sym("ptr"), sym("pa")],
            [sym("cb"), sym("ptr"), sym("pb")],
            [sym("cd"), sym("ptr"), sym("pd")],
            [sym("k"), sym("i64"), [sym("shr"), sym("n"), 3n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let"),
              [
                [
                  sym("a0"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 0n]
                ],
                [
                  sym("a1"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("ca"), 32n]
                ],
                [
                  sym("b0"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 0n]
                ],
                [
                  sym("b1"),
                  [sym("vec"), sym("f64"), 4n],
                  [sym("vload"), [sym("vec"), sym("f64"), 4n], sym("cb"), 32n]
                ]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("cd"),
                0n,
                [sym("vmul"), sym("a0"), [sym("vadd"), sym("v1"), [sym("vmul"), sym("va"), sym("b0")]]]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 4n],
                sym("cd"),
                32n,
                [sym("vmul"), sym("a1"), [sym("vadd"), sym("v1"), [sym("vmul"), sym("va"), sym("b1")]]]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 64n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 64n]],
              [sym("set!"), sym("cd"), [sym("ptr+"), sym("cd"), 64n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ]
          ],
          [sym("vzeroupper")],
          [
            sym("let"),
            [[sym("i"), sym("i64"), [sym("and"), sym("n"), -8n]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("storex"),
                sym("f64"),
                sym("pd"),
                sym("i"),
                8n,
                0n,
                [
                  sym("fmul"),
                  [sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8n, 0n],
                  [
                    sym("fadd"),
                    1.0,
                    [sym("fmul"), sym("alpha"), [sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8n, 0n]]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ]
      ],
      [sym("portable"), [sym("ret")]]
    ]
  ], [
    sym("routine"),
    "rt_w1x_f64_mul_add1_sse",
    [
      [sym("pa"), sym("ptr")],
      [sym("pb"), sym("ptr")],
      [sym("pd"), sym("ptr")],
      [sym("n"), sym("i64")],
      [sym("alpha"), sym("f64")],
      [sym("one"), sym("f64")]
    ],
    sym("->"),
    null,
    [sym("attrs"), sym("noguard")],
    [
      sym("impl"),
      [
        sym("x86-64"),
        [
          sym("let"),
          [
            [
              sym("va"),
              [sym("vec"), sym("f64"), 2n],
              [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("alpha")]
            ],
            [sym("v1"), [sym("vec"), sym("f64"), 2n], [sym("vbcast"), [sym("vec"), sym("f64"), 2n], sym("one")]],
            [sym("ca"), sym("ptr"), sym("pa")],
            [sym("cb"), sym("ptr"), sym("pb")],
            [sym("cd"), sym("ptr"), sym("pd")],
            [sym("k"), sym("i64"), [sym("shr"), sym("n"), 2n]]
          ],
          [
            sym("while"),
            [sym(">"), sym("k"), 0n],
            [
              sym("let"),
              [
                [
                  sym("a0"),
                  [sym("vec"), sym("f64"), 2n],
                  [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 0n]
                ],
                [
                  sym("a1"),
                  [sym("vec"), sym("f64"), 2n],
                  [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("ca"), 16n]
                ],
                [
                  sym("b0"),
                  [sym("vec"), sym("f64"), 2n],
                  [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 0n]
                ],
                [
                  sym("b1"),
                  [sym("vec"), sym("f64"), 2n],
                  [sym("vload"), [sym("vec"), sym("f64"), 2n], sym("cb"), 16n]
                ]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 2n],
                sym("cd"),
                0n,
                [sym("vmul"), sym("a0"), [sym("vadd"), sym("v1"), [sym("vmul"), sym("va"), sym("b0")]]]
              ],
              [
                sym("vstore"),
                [sym("vec"), sym("f64"), 2n],
                sym("cd"),
                16n,
                [sym("vmul"), sym("a1"), [sym("vadd"), sym("v1"), [sym("vmul"), sym("va"), sym("b1")]]]
              ],
              [sym("set!"), sym("ca"), [sym("ptr+"), sym("ca"), 32n]],
              [sym("set!"), sym("cb"), [sym("ptr+"), sym("cb"), 32n]],
              [sym("set!"), sym("cd"), [sym("ptr+"), sym("cd"), 32n]],
              [sym("set!"), sym("k"), [sym("-"), sym("k"), 1n]]
            ]
          ],
          [
            sym("let"),
            [[sym("i"), sym("i64"), [sym("and"), sym("n"), -4n]]],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("n")],
              [
                sym("storex"),
                sym("f64"),
                sym("pd"),
                sym("i"),
                8n,
                0n,
                [
                  sym("fmul"),
                  [sym("loadx"), sym("f64"), sym("pa"), sym("i"), 8n, 0n],
                  [
                    sym("fadd"),
                    1.0,
                    [sym("fmul"), sym("alpha"), [sym("loadx"), sym("f64"), sym("pb"), sym("i"), 8n, 0n]]
                  ]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ]
        ]
      ],
      [sym("portable"), [sym("ret")]]
    ]
  ]];
}

/** Assembles all register-resident SIMD kernels behind the vector, equality, fill, and byte-scan primitives. */
export function xaAirRtW1dX64SimdRoutines(): unknown {
  return xaAppendFast(
    xaAirRtW1dX64EwRoutines(),
    xaAirRtW1dShareX64Arms(xaAirRtW1dA64Shared(), xaAirRtW1dConcat([
      xaAirRtW1dSimdPart0106(),
      xaAirRtW1dSimdPart07(),
      xaAirRtW1dSimdPart07b(),
      xaAirRtW1dSimdPart08(),
      xaAirRtW1dSimdPart08b(),
      xaAirRtW1dSimdPart09(),
      xaAirRtW1dSimdFilterI32(),
      xaAirRtW1dSimdCmpBytes(),
      xaAirRtW1dSimdFilterI32b(),
      xaAirRtW1dSimdMaskF64(),
      xaAirRtW1dSimdExtraA(),
      xaAirRtW1dSimdExtraB()
    ]), null)
  );
}

/** Maps f64 symbol `v` to its signed-orderable raw bit representation (NaN last). */
// local
function xaAirRtW1dF64Ord(v: unknown): unknown {
  return xaAirRtTmplS1([
    sym("select"),
    [sym("f-ord"), sym("$x0"), sym("$x0")],
    [sym("f64->bits"), sym("$x0")],
    9223372036854775807n
  ], sym("$x0"), v);
}

/** Builds the exact IEEE total-order tie-breaker on `(k1, p1)` vs `(k2, p2)` for `rt_w1d_heap_down_max`. */
// local
function xaAirRtW1dF64PairTie(k1: unknown, p1: unknown, k2: unknown, p2: unknown, extraBinds: unknown, tailForms: unknown): unknown {
  const cmp = [
    [sym("set!"), sym("ta"), [sym("xor"), sym("ta"), [sym("shr"), [sym("sar"), sym("ta"), 63n], 1n]]],
    [sym("set!"), sym("tb"), [sym("xor"), sym("tb"), [sym("shr"), [sym("sar"), sym("tb"), 63n], 1n]]],
    [sym("set!"), sym("d"), [sym("select"), [sym("=="), sym("ta"), sym("tb")], 0n, 1n]],
    [sym("if"), [sym("<"), sym("ta"), sym("tb")], [sym("set!"), sym("d"), -1n]]
  ];
  return xaAirRtTmplSubst([
    sym("let"),
    [[sym("ta"), sym("i64"), sym("$x0")], [sym("tb"), sym("i64"), sym("$x1")], [sym("$@"), sym("$x2")]],
    [sym("$@"), sym("$x3")],
    [sym("if"), [sym("=="), sym("d"), 0n], cons(sym("progn"), sym("$x4"))],
    [
      sym("if"),
      [sym("=="), sym("d"), 0n],
      [
        sym("progn"),
        [sym("set!"), sym("ta"), [sym("f64->bits"), sym("$x5")]],
        [sym("set!"), sym("tb"), [sym("f64->bits"), sym("$x6")]],
        [sym("set!"), sym("d"), [sym("select"), [sym("=="), sym("ta"), sym("tb")], 0n, 1n]],
        [sym("if"), [sym("<"), sym("ta"), sym("tb")], [sym("set!"), sym("d"), -1n]]
      ]
    ],
    [
      sym("if"),
      [
        sym("and"),
        [sym("=="), sym("d"), 0n],
        [sym("<"), [sym("f64->bits"), sym("$x7")], [sym("f64->bits"), sym("$x8")]]
      ],
      [sym("set!"), sym("d"), -1n]
    ],
    [sym("$@"), sym("$x9")]
  ], [
    sym("$x0"),
    sym("$x1"),
    sym("$x2"),
    sym("$x3"),
    sym("$x4"),
    sym("$x5"),
    sym("$x6"),
    sym("$x7"),
    sym("$x8"),
    sym("$x9")
  ], [
    xaAirRtW1dF64Ord(k1),
    xaAirRtW1dF64Ord(k2),
    extraBinds,
    cmp,
    xaAirRtTmplS2(cons([sym("set!"), sym("ta"), sym("$x0")], sym("$x1")), [sym("$x0"), sym("$x1")], xaAirRtW1dF64Ord(p1), xaAirRtTmplS2(cons([sym("set!"), sym("tb"), sym("$x0")], sym("$x1")), [sym("$x0"), sym("$x1")], xaAirRtW1dF64Ord(p2), cmp)),
    k1,
    k2,
    p1,
    p2,
    tailForms
  ]);
}

/** Beam-block checks and the pair kernels (reversal and the result max-heap sift) shared by the beam builtins. */
// local
function xaAirRtW1dBeamCore(): unknown {
  return xaAirRtTmplS2([
    [
      sym("routine"),
      "rt_w1d_beam_chk",
      [[sym("s"), sym("val")], [sym("beam_v"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("beam_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5n], 248n], 56n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("ws")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), sym("wb"), 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3n]],
            [sym("b"), sym("i64"), [sym("sar"), sym("wb"), 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("b"), 0n],
              [sym(">"), sym("b"), sym("n")],
              [sym(">"), [sym("+"), sym("b"), 4n], sym("n")]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [
            sym("let*"),
            [
              [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11n]]],
              [sym("kf"), sym("f64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 0n]],
              [sym("cf"), sym("f64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 8n]],
              [sym("af"), sym("f64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 16n]],
              [sym("k"), sym("i64"), [sym("f64->i64"), sym("kf")]],
              [sym("c"), sym("i64"), [sym("f64->i64"), sym("cf")]],
              [sym("a"), sym("i64"), [sym("f64->i64"), sym("af")]]
            ],
            [
              sym("if"),
              [
                sym("or"),
                [sym("!="), [sym("f64->bits"), [sym("i64->f64"), sym("k")]], [sym("f64->bits"), sym("kf")]],
                [sym("!="), [sym("f64->bits"), [sym("i64->f64"), sym("c")]], [sym("f64->bits"), sym("cf")]],
                [sym("!="), [sym("f64->bits"), [sym("i64->f64"), sym("a")]], [sym("f64->bits"), sym("af")]],
                [sym("<"), sym("k"), 0n],
                [sym("<"), sym("c"), 0n],
                [sym("<"), sym("a"), 0n],
                [sym(">"), sym("c"), sym("a")],
                [sym(">"), sym("k"), sym("n")],
                [sym(">"), sym("a"), sym("n")],
                [
                  sym(">"),
                  [sym("+"), [sym("+"), sym("b"), 4n], [sym("shl"), [sym("+"), sym("k"), sym("a")], 1n]],
                  sym("n")
                ]
              ],
              [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
            ],
            [sym("ret"), 1n]
          ]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_pairs_reverse",
      [[sym("h"), sym("i64")], [sym("n"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
          [sym("i"), sym("i64"), 0n],
          [sym("j"), sym("i64"), [sym("-"), sym("n"), 1n]]
        ],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("j")],
          [
            sym("let"),
            [
              [sym("ka"), sym("f64"), [sym("loadx"), sym("f64"), sym("hp"), sym("i"), 16n, 0n]],
              [sym("pa"), sym("f64"), [sym("loadx"), sym("f64"), sym("hp"), sym("i"), 16n, 8n]]
            ],
            [
              sym("storex"),
              sym("f64"),
              sym("hp"),
              sym("i"),
              16n,
              0n,
              [sym("loadx"), sym("f64"), sym("hp"), sym("j"), 16n, 0n]
            ],
            [
              sym("storex"),
              sym("f64"),
              sym("hp"),
              sym("i"),
              16n,
              8n,
              [sym("loadx"), sym("f64"), sym("hp"), sym("j"), 16n, 8n]
            ],
            [sym("storex"), sym("f64"), sym("hp"), sym("j"), 16n, 0n, sym("ka")],
            [sym("storex"), sym("f64"), sym("hp"), sym("j"), 16n, 8n, sym("pa")]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]],
          [sym("set!"), sym("j"), [sym("-"), sym("j"), 1n]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_heap_down_max",
      [
        [sym("h"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("i"), sym("i64")],
        [sym("key"), sym("f64")],
        [sym("pay"), sym("f64")],
        [sym("e"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("pe"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("n"), 4n]]],
          [sym("dh"), sym("i64"), [sym("-"), 16n, sym("h")]],
          [sym("pj"), sym("i64"), [sym("+"), sym("h"), [sym("shl"), sym("i"), 4n]]],
          [sym("pl"), sym("i64"), [sym("+"), [sym("+"), sym("pj"), sym("pj")], sym("dh")]],
          [sym("x"), sym("f64"), sym("key")],
          [sym("y"), sym("f64"), sym("pay")],
          [sym("left"), sym("i64"), sym("e")]
        ],
        [
          sym("while"),
          [sym(">="), sym("left"), 0n],
          [
            sym("while"),
            [sym("u<"), sym("pl"), sym("pe")],
            [
              sym("let"),
              [[sym("pc"), sym("i64"), sym("pl")], [sym("tie"), sym("i64"), 0n]],
              [
                sym("if"),
                [sym("<"), [sym("+"), sym("pl"), 16n], sym("pe")],
                [
                  sym("let"),
                  [
                    [sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 0n]],
                    [sym("rk"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 16n]]
                  ],
                  [
                    sym("set!"),
                    sym("tie"),
                    [
                      sym("select"),
                      [sym("f<"), sym("ck"), sym("rk")],
                      0n,
                      [sym("select"), [sym("f<"), sym("rk"), sym("ck")], 0n, 1n]
                    ]
                  ],
                  [
                    sym("set!"),
                    sym("pc"),
                    [sym("select"), [sym("f<"), sym("ck"), sym("rk")], [sym("+"), sym("pl"), 16n], sym("pl")]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 0n]]],
                [
                  sym("if"),
                  [sym("and"), [sym("=="), sym("tie"), 0n], [sym("f<"), sym("x"), sym("ck")]],
                  [
                    sym("progn"),
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n, sym("ck")],
                    [
                      sym("store"),
                      sym("f64"),
                      [sym("i64->ptr"), sym("pj")],
                      8n,
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 8n]
                    ],
                    [sym("set!"), sym("pj"), sym("pc")],
                    [sym("set!"), sym("pl"), [sym("+"), [sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                  ],
                  [
                    sym("set!"),
                    sym("pl"),
                    [
                      sym("select"),
                      [sym("and"), [sym("=="), sym("tie"), 0n], [sym("f<"), sym("ck"), sym("x")]],
                      sym("pe"),
                      [sym("-"), 0n, sym("pl")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("if"), [sym("<"), sym("pl"), 0n], [sym("set!"), sym("pl"), [sym("-"), 0n, sym("pl")]]],
          [
            sym("while"),
            [sym("<"), sym("pl"), sym("pe")],
            [
              sym("let"),
              [[sym("pc"), sym("i64"), sym("pl")], [sym("d"), sym("i64"), 1n]],
              [
                sym("if"),
                [sym("<"), [sym("+"), sym("pl"), 16n], sym("pe")],
                [
                  sym("let"),
                  [
                    [sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 0n]],
                    [sym("rk"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 16n]]
                  ],
                  [
                    sym("if"),
                    [
                      sym("=="),
                      [
                        sym("or"),
                        [sym("select"), [sym("f<"), sym("ck"), sym("rk")], 1n, 0n],
                        [sym("select"), [sym("f<"), sym("rk"), sym("ck")], 1n, 0n]
                      ],
                      0n
                    ],
                    sym("$x0"),
                    [
                      sym("set!"),
                      sym("pc"),
                      [sym("select"), [sym("f<"), sym("ck"), sym("rk")], [sym("+"), sym("pl"), 16n], sym("pl")]
                    ]
                  ]
                ]
              ],
              [
                sym("let"),
                [[sym("ck"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 0n]]],
                [sym("set!"), sym("d"), 1n],
                [
                  sym("if"),
                  [sym("f<"), sym("x"), sym("ck")],
                  [sym("set!"), sym("d"), -1n],
                  [sym("if"), [sym("not"), [sym("f<"), sym("ck"), sym("x")]], sym("$x1")]
                ],
                [
                  sym("if"),
                  [sym("<"), sym("d"), 0n],
                  [
                    sym("progn"),
                    [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n, sym("ck")],
                    [
                      sym("store"),
                      sym("f64"),
                      [sym("i64->ptr"), sym("pj")],
                      8n,
                      [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 8n]
                    ],
                    [sym("set!"), sym("pj"), sym("pc")],
                    [sym("set!"), sym("pl"), [sym("+"), [sym("+"), sym("pc"), sym("pc")], sym("dh")]]
                  ],
                  [sym("set!"), sym("pl"), sym("pe")]
                ]
              ]
            ]
          ],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n, sym("x")],
          [sym("store"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8n, sym("y")],
          [sym("set!"), sym("left"), [sym("-"), sym("left"), 1n]],
          [
            sym("if"),
            [sym(">="), sym("left"), 0n],
            [
              sym("progn"),
              [sym("set!"), sym("pe"), [sym("-"), sym("pe"), 16n]],
              [sym("set!"), sym("pj"), [sym("-"), 16n, sym("dh")]],
              [sym("set!"), sym("x"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 0n]],
              [sym("set!"), sym("y"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pe")], 8n]],
              [
                sym("store"),
                sym("f64"),
                [sym("i64->ptr"), sym("pe")],
                0n,
                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 0n]
              ],
              [
                sym("store"),
                sym("f64"),
                [sym("i64->ptr"), sym("pe")],
                8n,
                [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pj")], 8n]
              ],
              [sym("set!"), sym("pl"), [sym("+"), sym("pj"), 16n]]
            ]
          ]
        ],
        [sym("ret")]
      ]
    ]
  ], [sym("$x0"), sym("$x1")], xaAirRtW1dF64PairTie(sym("ck"), sym("cp"), sym("rk"), sym("rp"), [
    [sym("cp"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 8n]],
    [sym("rp"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pl")], 24n]]
  ], [
    [
      sym("set!"),
      sym("pc"),
      [sym("select"), [sym("<"), sym("d"), 0n], [sym("+"), sym("pl"), 16n], sym("pl")]
    ]
  ]), xaAirRtW1dF64PairTie(sym("x"), sym("y"), sym("ck"), sym("cp"), [[sym("cp"), sym("f64"), [sym("load"), sym("f64"), [sym("i64->ptr"), sym("pc")], 8n]]], null));
}

/** Builds a pair-heap sift-up insertion block for candidate min-heap (`cp`, `f>`, `cn`) or result max-heap (`rp`, `f<`, `rn`). */
// local
function xaAirRtW1dHeapSiftUp(ptrSym: unknown, cmpOp: unknown, cntSym: unknown): unknown {
  return xaAirRtTmplS3([
    sym("let"),
    [[sym("j"), sym("i64"), sym("$x0")], [sym("go"), sym("i64"), 1n]],
    [
      sym("while"),
      [sym("and"), [sym("!="), sym("go"), 0n], [sym(">"), sym("j"), 0n]],
      [
        sym("let"),
        [[sym("pj"), sym("i64"), [sym("shr"), [sym("-"), sym("j"), 1n], 1n]]],
        [
          sym("if"),
          [sym("$x1"), [sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16n, 0n], sym("key")],
          [
            sym("progn"),
            [
              sym("storex"),
              sym("f64"),
              sym("$x2"),
              sym("j"),
              16n,
              0n,
              [sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16n, 0n]
            ],
            [
              sym("storex"),
              sym("f64"),
              sym("$x2"),
              sym("j"),
              16n,
              8n,
              [sym("loadx"), sym("f64"), sym("$x2"), sym("pj"), 16n, 8n]
            ],
            [sym("set!"), sym("j"), sym("pj")]
          ],
          [sym("set!"), sym("go"), 0n]
        ]
      ]
    ],
    [sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16n, 0n, sym("key")],
    [sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16n, 8n, sym("pf")],
    [sym("set!"), sym("$x0"), [sym("+"), sym("$x0"), 1n]]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], cntSym, cmpOp, ptrSym);
}

/** Builds a pair-heap sift-down loop for result max-heap (`rp`, `f>`, `k`) or candidate min-heap (`hp`, `f<`, `n`). */
// local
function xaAirRtW1dHeapSiftDownLoop(ptrSym: unknown, cmpOp: unknown, limSym: unknown): unknown {
  return xaAirRtTmplS3([
    sym("while"),
    [sym("!="), sym("go"), 0n],
    [
      sym("let"),
      [[sym("l"), sym("i64"), [sym("+"), [sym("shl"), sym("j"), 1n], 1n]]],
      [
        sym("if"),
        [sym(">="), sym("l"), sym("$x0")],
        [sym("set!"), sym("go"), 0n],
        [
          sym("let*"),
          [
            [
              sym("c"),
              sym("i64"),
              [
                sym("if"),
                [sym("<"), [sym("+"), sym("l"), 1n], sym("$x0")],
                [
                  sym("select"),
                  [
                    sym("$x1"),
                    [sym("loadx"), sym("f64"), sym("$x2"), [sym("+"), sym("l"), 1n], 16n, 0n],
                    [sym("loadx"), sym("f64"), sym("$x2"), sym("l"), 16n, 0n]
                  ],
                  [sym("+"), sym("l"), 1n],
                  sym("l")
                ],
                sym("l")
              ]
            ],
            [sym("ck"), sym("f64"), [sym("loadx"), sym("f64"), sym("$x2"), sym("c"), 16n, 0n]]
          ],
          [
            sym("if"),
            [sym("$x1"), sym("ck"), sym("key")],
            [
              sym("progn"),
              [sym("storex"), sym("f64"), sym("$x2"), sym("j"), 16n, 0n, sym("ck")],
              [
                sym("storex"),
                sym("f64"),
                sym("$x2"),
                sym("j"),
                16n,
                8n,
                [sym("loadx"), sym("f64"), sym("$x2"), sym("c"), 16n, 8n]
              ],
              [sym("set!"), sym("j"), sym("c")]
            ],
            [sym("set!"), sym("go"), 0n]
          ]
        ]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2")], limSym, cmpOp, ptrSym);
}

/** Beam merge kernels: keys and payloads into a beam block's result heap and candidate heap (min-heap sift). */
// local
function xaAirRtW1dBeamMerge(): unknown {
  return xaAirRtTmplS4([
    [
      sym("routine"),
      "rt_w1d_beam_merge_run",
      [
        [sym("ws"), sym("i64")],
        [sym("ko"), sym("i64")],
        [sym("wi"), sym("i64")],
        [sym("io"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("b"), sym("i64")],
        [sym("wk"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("call-void"),
        "rt_w1d_beam_merge_core",
        sym("ws"),
        [sym("+"), [sym("+"), sym("ws"), 11n], [sym("shl"), sym("ko"), 3n]],
        [
          sym("if"),
          [sym("=="), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3n], 0n],
          0n,
          [sym("+"), [sym("+"), sym("wi"), 11n], [sym("shl"), sym("io"), 2n]]
        ],
        sym("io"),
        sym("cnt"),
        sym("b"),
        sym("wk")
      ],
      [sym("ret")]
    ],
    [
      sym("routine"),
      "rt_w1d_beam_merge_core",
      [
        [sym("ws"), sym("i64")],
        [sym("kp"), sym("i64")],
        [sym("ip"), sym("i64")],
        [sym("io"), sym("i64")],
        [sym("cnt"), sym("i64")],
        [sym("b"), sym("i64")],
        [sym("wk"), sym("i64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11n]]],
          [sym("k"), sym("i64"), [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 0n]]],
          [sym("cn"), sym("i64"), [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 8n]]],
          [
            sym("ccap"),
            sym("i64"),
            [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 16n]]
          ],
          [sym("rn"), sym("i64"), [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 24n]]],
          [
            sym("rb"),
            sym("i64"),
            [sym("+"), [sym("+"), sym("ws"), 11n], [sym("shl"), [sym("+"), sym("b"), 4n], 3n]]
          ],
          [sym("rp"), sym("ptr"), [sym("i64->ptr"), sym("rb")]],
          [sym("cp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("rb"), [sym("shl"), sym("k"), 4n]]]],
          [sym("nk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wk")], 3n]],
          [sym("i"), sym("i64"), 0n]
        ],
        [
          sym("if"),
          [sym("or"), [sym("<"), sym("rn"), 0n], [sym(">"), sym("rn"), sym("k")]],
          [sym("set!"), sym("rn"), sym("k")]
        ],
        [sym("if"), [sym("<="), sym("k"), 0n], [sym("set!"), sym("i"), sym("cnt")]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("cnt")],
          [
            sym("let"),
            [[sym("kr"), sym("f64"), [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("kp")], sym("i"), 8n, 0n]]],
            [
              sym("if"),
              [
                sym("or"),
                [sym("<"), sym("rn"), sym("k")],
                [sym("f<"), sym("kr"), [sym("load"), sym("f64"), sym("rp"), 0n]]
              ],
              [
                sym("let*"),
                [
                  [
                    sym("key"),
                    sym("f64"),
                    [sym("if"), [sym("f=="), sym("kr"), sym("kr")], sym("kr"), [sym("bits->f64"), 9218868437227405312n]]
                  ],
                  [
                    sym("p"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("ip"), 0n],
                      [sym("+"), sym("io"), sym("i")],
                      [
                        sym("sext"),
                        sym("i64"),
                        [sym("loadx"), sym("i32"), [sym("i64->ptr"), sym("ip")], sym("i"), 4n, 0n]
                      ]
                    ]
                  ],
                  [sym("pf"), sym("f64"), [sym("i64->f64"), sym("p")]]
                ],
                [sym("if"), [sym("<"), sym("cn"), sym("ccap")], sym("$x0")],
                [
                  sym("if"),
                  [
                    sym("or"),
                    [sym("=="), sym("nk"), 0n],
                    [
                      sym("=="),
                      [
                        sym("zext"),
                        sym("i64"),
                        [sym("loadx"), sym("i8"), [sym("i64->ptr"), [sym("+"), sym("wk"), 11n]], sym("p"), 1n, 0n]
                      ],
                      0n
                    ]
                  ],
                  [
                    sym("if"),
                    [sym("<"), sym("rn"), sym("k")],
                    sym("$x1"),
                    [
                      sym("let"),
                      [[sym("j"), sym("i64"), 0n], [sym("go"), sym("i64"), 1n]],
                      sym("$x2"),
                      [sym("storex"), sym("f64"), sym("rp"), sym("j"), 16n, 0n, sym("key")],
                      [sym("storex"), sym("f64"), sym("rp"), sym("j"), 16n, 8n, sym("pf")]
                    ]
                  ]
                ]
              ]
            ]
          ],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 8n, [sym("i64->f64"), sym("cn")]],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 24n, [sym("i64->f64"), sym("rn")]],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_heap_down_min",
      [
        [sym("h"), sym("i64")],
        [sym("n"), sym("i64")],
        [sym("i"), sym("i64")],
        [sym("key"), sym("f64")],
        [sym("pay"), sym("f64")]
      ],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("hp"), sym("ptr"), [sym("i64->ptr"), sym("h")]],
          [sym("j"), sym("i64"), sym("i")],
          [sym("go"), sym("i64"), 1n]
        ],
        sym("$x3"),
        [sym("storex"), sym("f64"), sym("hp"), sym("j"), 16n, 0n, sym("key")],
        [sym("storex"), sym("f64"), sym("hp"), sym("j"), 16n, 8n, sym("pay")],
        [sym("ret")]
      ]
    ]
  ], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xaAirRtW1dHeapSiftUp(sym("cp"), sym("f>"), sym("cn")), xaAirRtW1dHeapSiftUp(sym("rp"), sym("f<"), sym("rn")), xaAirRtW1dHeapSiftDownLoop(sym("rp"), sym("f>"), sym("k")), xaAirRtW1dHeapSiftDownLoop(sym("hp"), sym("f<"), sym("n")));
}

/** Beam-block argument checks and in-place runners. */
// local
function xaAirRtW1dBeamRun(): unknown {
  return [
    [
      sym("routine"),
      "rt_w1d_f64v_copy",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("val")],
      [
        sym("let*"),
        [
          [
            sym("n"),
            sym("i64"),
            [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 3n]
          ],
          [sym("totb"), sym("i64"), [sym("+"), 16n, [sym("shl"), sym("n"), 3n]]],
          [sym("p"), sym("i64"), [sym("call"), "rt_alloc", sym("totb")]]
        ],
        [
          sym("memcpy"),
          [sym("i64->ptr"), sym("p")],
          [sym("i64->ptr"), [sym("-"), [sym("val->i64"), sym("s")], 5n]],
          sym("totb")
        ],
        [
          sym("store"),
          sym("i64"),
          [sym("i64->ptr"), sym("p")],
          0n,
          [sym("or"), [sym("shl"), sym("totb"), 8n], 56n]
        ],
        [sym("ret"), [sym("i64->val"), [sym("or"), sym("p"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_f64v_inplace",
      [[sym("s"), sym("val")]],
      sym("->"),
      [sym("i64")],
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [[sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]]],
        [
          sym("if"),
          [
            sym("or"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5n], 248n], 56n]
          ],
          [sym("ret"), 0n]
        ],
        [sym("ret"), [sym("call"), "rt_w1d_vec_writable", [sym("-"), sym("ws"), 5n]]]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_beam_reset_chk",
      [
        [sym("s"), sym("val")],
        [sym("beam_v"), sym("val")],
        [sym("k_v"), sym("val")],
        [sym("a_v"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("let"),
        [
          [sym("ws"), sym("i64"), [sym("val->i64"), sym("s")]],
          [sym("wb"), sym("i64"), [sym("val->i64"), sym("beam_v")]],
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("k_v")]],
          [sym("wa"), sym("i64"), [sym("val->i64"), sym("a_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("ws"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], -5n], 248n], 56n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_f64v", sym("ws")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wb"), [sym("or"), sym("wk"), sym("wa")]], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [sym("n"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("ws")], 3n]],
            [sym("b"), sym("i64"), [sym("sar"), sym("wb"), 3n]],
            [sym("k"), sym("i64"), [sym("sar"), sym("wk"), 3n]],
            [sym("a"), sym("i64"), [sym("sar"), sym("wa"), 3n]]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("b"), 0n],
              [sym("<"), sym("k"), 0n],
              [sym("<"), sym("a"), 0n],
              [sym(">"), sym("b"), sym("n")],
              [sym(">"), sym("k"), sym("n")],
              [sym(">"), sym("a"), sym("n")],
              [
                sym(">"),
                [sym("+"), [sym("+"), sym("b"), 4n], [sym("shl"), [sym("+"), sym("k"), sym("a")], 1n]],
                sym("n")
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("k"), 1n]]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_beam_reset_run",
      [[sym("ws"), sym("i64")], [sym("b"), sym("i64")], [sym("k"), sym("i64")], [sym("a"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11n]]],
          [
            sym("p"),
            sym("ptr"),
            [
              sym("i64->ptr"),
              [sym("+"), [sym("+"), sym("ws"), 11n], [sym("shl"), [sym("+"), sym("b"), 4n], 3n]]
            ]
          ],
          [sym("big"), sym("f64"), [sym("f"), 1.0e+300]],
          [sym("neg"), sym("f64"), [sym("f"), -1.0]],
          [sym("i"), sym("i64"), 0n]
        ],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 0n, [sym("i64->f64"), sym("k")]],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 8n, [sym("f"), 0.0]],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 16n, [sym("i64->f64"), sym("a")]],
        [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 24n, [sym("f"), 0.0]],
        [
          sym("while"),
          [sym("<"), sym("i"), sym("k")],
          [sym("store"), sym("f64"), sym("p"), 0n, sym("big")],
          [sym("store"), sym("f64"), sym("p"), 8n, sym("neg")],
          [sym("set!"), sym("p"), [sym("ptr+"), sym("p"), 16n]],
          [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
        ],
        [sym("ret")]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_beam_merge_chk",
      [
        [sym("s"), sym("val")],
        [sym("ko_v"), sym("val")],
        [sym("ids"), sym("val")],
        [sym("io_v"), sym("val")],
        [sym("cnt_v"), sym("val")],
        [sym("beam_v"), sym("val")],
        [sym("skip"), sym("val")]
      ],
      sym("->"),
      [sym("i64")],
      [
        sym("if"),
        [sym("=="), [sym("call"), "rt_w1d_beam_chk", sym("s"), sym("beam_v")], 0n],
        [sym("ret"), 0n]
      ],
      [
        sym("let"),
        [
          [sym("wi"), sym("i64"), [sym("val->i64"), sym("ids")]],
          [sym("wk"), sym("i64"), [sym("val->i64"), sym("skip")]],
          [sym("wo"), sym("i64"), [sym("val->i64"), sym("ko_v")]],
          [sym("wio"), sym("i64"), [sym("val->i64"), sym("io_v")]],
          [sym("wc"), sym("i64"), [sym("val->i64"), sym("cnt_v")]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wi"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], -5n], 248n], 184n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_i32v", sym("wi")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [
            sym("or"),
            [sym("!="), [sym("and"), sym("wk"), 7n], 5n],
            [sym("!="), [sym("and"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wk")], -5n], 248n], 248n]
          ],
          [sym("progn"), [sym("call-void"), "rt_err_not_u8v", sym("wk")], [sym("ret"), 0n]]
        ],
        [
          sym("if"),
          [sym("!="), [sym("and"), [sym("or"), sym("wo"), [sym("or"), sym("wio"), sym("wc")]], 7n], 0n],
          [sym("progn"), [sym("call-void"), "rt_err_not_num"], [sym("ret"), 0n]]
        ],
        [
          sym("let"),
          [
            [
              sym("n"),
              sym("i64"),
              [sym("load"), sym("i64"), [sym("i64->ptr"), [sym("val->i64"), sym("s")]], 3n]
            ],
            [sym("ni"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wi")], 3n]],
            [sym("nk"), sym("i64"), [sym("load"), sym("i64"), [sym("i64->ptr"), sym("wk")], 3n]],
            [sym("ko"), sym("i64"), [sym("sar"), sym("wo"), 3n]],
            [sym("io"), sym("i64"), [sym("sar"), sym("wio"), 3n]],
            [sym("cnt"), sym("i64"), [sym("sar"), sym("wc"), 3n]],
            [sym("i"), sym("i64"), 0n]
          ],
          [
            sym("if"),
            [
              sym("or"),
              [sym("<"), sym("ko"), 0n],
              [sym("<"), sym("io"), 0n],
              [sym("<"), sym("cnt"), 0n],
              [sym(">"), sym("ko"), sym("n")],
              [sym(">"), sym("cnt"), sym("n")],
              [sym(">"), [sym("+"), sym("ko"), sym("cnt")], sym("n")],
              [
                sym("and"),
                [sym(">"), sym("ni"), 0n],
                [
                  sym("or"),
                  [sym(">"), sym("io"), sym("ni")],
                  [sym(">"), [sym("+"), sym("io"), sym("cnt")], sym("ni")]
                ]
              ],
              [
                sym("and"),
                [sym("=="), sym("ni"), 0n],
                [
                  sym("or"),
                  [sym(">"), sym("io"), 4503599627370496n],
                  [sym(">"), [sym("+"), sym("io"), sym("cnt")], 4503599627370496n]
                ]
              ]
            ],
            [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
          ],
          [
            sym("if"),
            [sym(">"), sym("nk"), 0n],
            [
              sym("while"),
              [sym("<"), sym("i"), sym("cnt")],
              [
                sym("let"),
                [
                  [
                    sym("p"),
                    sym("i64"),
                    [
                      sym("if"),
                      [sym("=="), sym("ni"), 0n],
                      [sym("+"), sym("io"), sym("i")],
                      [
                        sym("sext"),
                        sym("i64"),
                        [
                          sym("loadx"),
                          sym("i32"),
                          [sym("i64->ptr"), [sym("+"), sym("wi"), 11n]],
                          [sym("+"), sym("io"), sym("i")],
                          4n,
                          0n
                        ]
                      ]
                    ]
                  ]
                ],
                [
                  sym("if"),
                  [sym("or"), [sym("<"), sym("p"), 0n], [sym(">="), sym("p"), sym("nk")]],
                  [sym("progn"), [sym("call-void"), "rt_prim_oob"], [sym("ret"), 0n]]
                ]
              ],
              [sym("set!"), sym("i"), [sym("+"), sym("i"), 1n]]
            ]
          ],
          [
            sym("if"),
            [sym("=="), [sym("tc-load"), sym("sandbox")], 2n],
            [sym("call-void"), "rt_w1d_sb_charge", [sym("+"), sym("cnt"), 1n]]
          ],
          [sym("ret"), 1n]
        ]
      ]
    ],
    [
      sym("routine"),
      "rt_w1d_beam_pop_run",
      [[sym("ws"), sym("i64")], [sym("b"), sym("i64")]],
      sym("->"),
      null,
      [sym("attrs"), sym("noguard")],
      [
        sym("let*"),
        [
          [sym("sp"), sym("ptr"), [sym("i64->ptr"), [sym("+"), sym("ws"), 11n]]],
          [sym("k"), sym("i64"), [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 0n]]],
          [sym("cn"), sym("i64"), [sym("f64->i64"), [sym("loadx"), sym("f64"), sym("sp"), sym("b"), 8n, 8n]]],
          [
            sym("cb"),
            sym("i64"),
            [
              sym("+"),
              [sym("+"), sym("ws"), 11n],
              [sym("shl"), [sym("+"), [sym("+"), sym("b"), 4n], [sym("shl"), sym("k"), 1n]], 3n]
            ]
          ]
        ],
        [
          sym("if"),
          [sym(">"), sym("cn"), 0n],
          [
            sym("let"),
            [[sym("m"), sym("i64"), [sym("-"), sym("cn"), 1n]]],
            [sym("storex"), sym("f64"), sym("sp"), sym("b"), 8n, 8n, [sym("i64->f64"), sym("m")]],
            [
              sym("call-void"),
              "rt_w1d_heap_down_min",
              sym("cb"),
              sym("m"),
              0n,
              [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("cb")], sym("m"), 16n, 0n],
              [sym("loadx"), sym("f64"), [sym("i64->ptr"), sym("cb")], sym("m"), 16n, 8n]
            ]
          ]
        ],
        [sym("ret")]
      ]
    ]
  ];
}

/** The f64 beam-block routine bundle with caller-supplied beam-search and code-scan groups (eager or lazy). */
// local
function xaAirRtW1dBeamWith(bsRs: unknown, csRs: unknown): unknown {
  return xaAirRtW1dConcat([
    xaAirRtW1dBeamCore(),
    xaAirRtW1dBeamMerge(),
    xaAirRtW1dBeamRun(),
    xaAirRtW1dBeamSort(),
    xaAirRtW1dBeamPub(),
    xaAirRtW1dBeamStep(),
    bsRs,
    csRs
  ]);
}

/** Internal helper assembling Wave 1 Data routines with caller-supplied eager or lazy groups. */
// local
function xaAirRtW1dRoutinesWith(mapRs: unknown, sliceRs: unknown, vecRs: unknown, u82dRs: unknown, bytesRs: unknown, beamRs: unknown, cryptoRs: unknown, aeadRs: unknown): unknown {
  const __th_1 = xaAirRtW1dHelperRoutines();
  const __th_2 = xaAppendFast(mapRs, __th_1);
  const __th_3 = xaAppendFast(sliceRs, __th_2);
  const __th_4 = xaAppendFast(vecRs, __th_3);
  const __th_5 = xaAppendFast(xaAirRtW1dStrbufFreezeRoutines(), __th_4);
  const __th_6 = xaAppendFast(xaAirRtW1dPvecRoutines(), __th_5);
  const __th_7 = xaAppendFast(u82dRs, __th_6);
  const __th_8 = xaAppendFast(xaAirRtW1dX64SimdRoutines(), __th_7);
  const __th_9 = xaAppendFast(bytesRs, __th_8);
  const __th_10 = xaAppendFast(xaAirRtW1dHtmlScanRoutines(), __th_9);
  const __th_11 = xaAppendFast(beamRs, __th_10);
  const __th_12 = xaAppendFast(xaAirRtW1dRng(), __th_11);
  const __th_13 = xaAppendFast(cryptoRs, __th_12);
  const __th_14 = xaAppendFast(xaAirRtW1dPolyRoutines(), __th_13);
  const __th_15 = xaAppendFast(aeadRs, __th_14);
  return xaAppendFast(
    xaAppendFast(
      xaAirRtW1dBlake2bRoutines(),
      xaAppendFast(
        xaAirRtTmplS4([[sym("$@"), sym("$x0")], [sym("$@"), sym("$x1")], [sym("$@"), sym("$x2")], [sym("$@"), sym("$x3")]], [sym("$x0"), sym("$x1"), sym("$x2"), sym("$x3")], xaAirRtW1dHmacRoutines(), xaAirRtW1dSha1Routines(), xaAirRtW1dModexpRoutines(), xaAirRtW1dSivRoutines()),
        xaAirRtW1dZcCryptoRoutines()
      )
    ),
    __th_15
  );
}

/** Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering. */
export function xaAirRtW1dRoutines(): unknown {
  return xaAirRtW1dRoutinesWith(xaAirRtW1dMapRoutines(), xaAirRtW1dSliceRoutines(), xaAirRtW1dVecMakeRoutines(), xaAirRtW1dU82dRoutines(), xaAirRtW1dBytesRoutines(), xaAirRtW1dBeamWith(xaAirRtW1dBeamSearchRoutines(), xaAirRtW1dCodeScanRoutines()), xaAirRtW1dCryptoRoutines(), xaAirRtW1dAeadRoutines());
}

/** Lazy Wave 1 Data routines keeping compacted routine bodies unexpanded until actually reachable. */
export function xaAirRtW1dRoutinesLazy(): unknown {
  return xaAirRtW1dRoutinesWith(xaAirRtW1dMapRoutinesLazy(), xaAirRtW1dSliceRoutinesLazy(), xaAirRtW1dVecMakeRoutinesLazy(), xaAirRtW1dU82dRoutinesLazy(), xaAirRtW1dBytesRoutinesLazy(), xaAirRtW1dBeamWith(xaAirRtW1dBeamSearchRoutinesLazy(), xaAirRtW1dCodeScanRoutinesLazy()), xaAirRtW1dCryptoRoutinesLazy(), xaAirRtW1dAeadRoutinesLazy());
}

